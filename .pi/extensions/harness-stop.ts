// .pi/extensions/harness-stop.ts — Stop hook 的 pi native 等价
//
// 原 Claude Code Stop hook（scripts/hooks/stop.sh，已迁出）在停下前校验：
//   1. 工作区有未提交变更 且 verify.sh 非全绿 → 注入"不要声称完成"警告
//   2. .harness/tasks/current.md 有未勾选的 Human Confirmation → 注入提醒
// pi 语义：agent_before_settle 是 final actionable boundary——返回 custom_message
// （进 LLM 上下文）+ continue: true 请求一轮续跑，模型据此继续修复而非虚报完成。
//
// 防死循环：verify 长期不绿时无限续跑会烧 token——每会话最多自动续跑 MAX_REMINDERS
// 次，超限只注入警告不再 continue（模块级计数器，/reload 重置）。
// verify 全绿或工作区干净时不打扰，自然收敛。

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";

const MAX_REMINDERS = 3;
let reminders = 0;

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

    const warnings: string[] = [];

    // verify 硬判（--quiet 供 hook 使用；非零退出 = 未全绿）
    try {
      execFileSync("bash", ["scripts/verify.sh", "--quiet"], { stdio: "pipe" });
    } catch {
      warnings.push(
        "⚠️ harness 验证未全绿：不要声称任务完成。请先运行 bash scripts/verify.sh 查看失败闸门并修复，或按 AGENTS.md 交付格式明确列出『未能完成验证』项（命令/原因/已尝试补救）。"
      );
    }

    if (existsSync(".harness/tasks/current.md")) {
      try {
        if (/^- \[ \]/m.test(readFileSync(".harness/tasks/current.md", "utf8"))) {
          warnings.push(
            "⚠️ 待人工确认：.harness/tasks/current.md 存在未勾选的确认项——交付前需与用户确认并勾选。"
          );
        }
      } catch {
        /* 读不了当没有 */
      }
    }

    if (warnings.length === 0) return;
    const content = warnings.join("\n");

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
