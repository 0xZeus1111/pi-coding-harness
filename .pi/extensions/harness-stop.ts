// .pi/extensions/harness-stop.ts — 停下前自动校验（时序级兜底：防"忘了跑验证/虚报完成"）
//
// agent_before_settle 是 final actionable boundary——
//   1. 工作区有未提交变更 且 verify.sh 非全绿 → 注入"不要声称完成"警告
//   2. .harness/tasks/current.md 有未勾选的 Human Confirmation → 注入提醒
// 返回 custom_message（进 LLM 上下文）+ continue: true 请求一轮续跑，模型据此继续修复而非虚报完成。
//
// 警告分两类，续跑策略不同（2026-11-21 修订）：
//   - 模型可修（verify 未绿）→ continue 续跑，MAX_REMINDERS 防死循环烧 token；
//   - 需人工（确认项未勾选）→ **只提醒一次、不续跑**——模型无法勾选，续跑只会重复摆清单。
// 超限（verify 长期不绿）只注入警告不再 continue（模块级计数器，/reload 重置）。
// verify 全绿或工作区干净时不打扰，自然收敛。
//
// VERIFY-CACHE（2026-11-30 复盘提速）：deliver/上次 verify 全绿后记录工作区内容指纹
//   （单一实现 scripts/fingerprint.sh，本扩展同调该脚本——双实现靠人肉纪律对齐 = 漂移源）。
//   settle 时指纹命中缓存 = 工作区未变且上次全绿，跳过重复全量 verify（T3b 教训：同一套测试
//   一个下午跑 3 遍，~20% 时间耗在重复全量）。缓存只在真实全绿时写入/刷新；失败不写，不会假绿。
//   前提（评审 P2-2）：verify 只依赖 git 可见文件；若某闸门读 gitignored 产物（dist/、生成物），
//   先重新生成（生成使指纹变→缓存自然失效），否则该项目不适用本缓存。

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync, writeFileSync } from "node:fs";

const CACHE_FILE = ".harness/verify-cache";

// 工作区内容指纹：委托 scripts/fingerprint.sh（非 git 仓库/算不出 → null → 不走缓存，老实跑全量）
function worktreeFingerprint(): string | null {
  try {
    const fp = execFileSync("bash", ["scripts/fingerprint.sh"], { encoding: "utf8" }).trim();
    return /^[0-9a-f]{64}$/.test(fp) ? fp : null;
  } catch {
    return null;
  }
}

function cacheValid(fp: string | null): boolean {
  if (!fp) return false;
  try {
    return readFileSync(CACHE_FILE, "utf8").trim() === fp;
  } catch {
    return false;
  }
}

function cacheStore(fp: string | null): void {
  if (!fp) return;
  try {
    writeFileSync(CACHE_FILE, fp + "\n");
  } catch {
    /* 写不了就算了，下次多跑一次全量 */
  }
}

const MAX_REMINDERS = 3;
let reminders = 0;
let human_warned = false; // 会话内：需人工项只提醒一次，不再重复打扰

export default function (pi: ExtensionAPI) {
  pi.on("agent_before_settle", async (event) => {
    let status = "";
    try {
      status = execFileSync("git", ["status", "--porcelain"], {
        encoding: "utf8",
      });
    } catch {
      return; // 无 git 环境不打扰
    }
    if (status.trim() === "") return; // 工作区干净，无变更不打扰

    let verify_unclean = false; // 模型可修（续跑）
    let human_pending = false; // 需人工（只提醒）

    // verify 硬判（--quiet 静默模式；非零退出 = 未全绿）。VERIFY-CACHE：指纹命中 = 工作区未变且上次全绿，跳过重跑。
    const fp = worktreeFingerprint();
    if (!cacheValid(fp)) {
      try {
        execFileSync("bash", ["scripts/verify.sh", "--quiet"], { stdio: "pipe" });
        cacheStore(fp); // 真实全绿才写缓存
      } catch {
        verify_unclean = true;
      }
    }

    if (existsSync(".harness/tasks/current.md")) {
      try {
        if (/^- \[ \]/m.test(readFileSync(".harness/tasks/current.md", "utf8"))) {
          human_pending = true;
        }
      } catch {
        /* 读不了当没有 */
      }
    }

    // 需人工项已提醒过且 verify 绿 → 不再打扰（等人工，不重复刷屏）
    if (!verify_unclean && (!human_pending || human_warned)) return;

    const warnings: string[] = [];
    if (verify_unclean) {
      warnings.push(
        "⚠️ harness 验证未全绿：不要声称任务完成。请先运行 bash scripts/verify.sh 查看失败闸门并修复，或按 AGENTS.md 交付格式明确列出『未能完成验证』项（命令/原因/已尝试补救）。"
      );
    }
    if (human_pending && !human_warned) {
      warnings.push(
        "⚠️ 待人工确认：.harness/tasks/current.md 存在未勾选的确认项——交付前需与用户确认并勾选。"
      );
    }
    const content = warnings.join("\n");

    // 仅需人工：提醒一次、不续跑（模型无法勾选，续跑无意义；human_warned 防重复打扰）
    if (!verify_unclean) {
      human_warned = true;
      return {
        entries: [
          ...(event.entries ?? []),
          {
            type: "custom_message" as const,
            customType: "harness-stop-warning",
            content,
            display: false,
          },
        ],
      };
    }

    // verify 未绿（模型可修）→ 续跑，防死循环上限保护
    if (reminders >= MAX_REMINDERS) {
      return {
        entries: [
          ...(event.entries ?? []),
          {
            type: "custom_message" as const,
            customType: "harness-stop-warning",
            content: content + "\n（自动续跑已达上限，本轮不再继续——请人工介入。）",
            display: false,
          },
        ],
      };
    }
    reminders++;
    return {
      entries: [
        ...(event.entries ?? []),
        {
          type: "custom_message" as const,
          customType: "harness-stop-warning",
          content,
          display: false,
        },
      ],
      continue: true,
    };
  });
}
