// .pi/extensions/harness-guard.ts — PreToolUse hook + settings.json permissions 的 pi native 等价
//
// 原 Claude Code 机制（均已迁出）：
//   1. settings.json permissions.deny —— rm -rf / git push --force / git reset --hard
//   2. permissions.ask —— psql / mysql / terraform apply / git push（执行前需用户批准）
//   3. scripts/hooks/pretool.sh —— .harness/forbidden.txt 逐行命中即 deny
// pi 无权限弹窗系统，三道防线统一为 tool_call 事件拦截：
//   deny 类直接 block；ask 类 block 并要求模型先向用户展示命令、获明确同意后再执行。
// forbidden.txt 保留为用户可编辑矩阵（加行即生效，无需改代码）。

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { isToolCallEventType } from "@earendil-works/pi-coding-agent";
import { readFileSync } from "node:fs";

// 原 settings.json deny（词边界匹配，防 echo psql-doc 之类误伤）
const DENY: RegExp[] = [
  /\brm -rf\b/,
  /\bgit push --force\b/,
  /\bgit reset --hard\b/,
];

// 原 settings.json ask（deny 优先；git push --force 已被上面拦走）
const ASK: RegExp[] = [/\bpsql\b/, /\bmysql\b/, /\bterraform apply\b/, /\bgit push\b/];

function forbiddenPatterns(): string[] {
  try {
    return readFileSync(".harness/forbidden.txt", "utf8")
      .split("\n")
      .map((l) => l.trim())
      .filter((l) => l !== "" && !l.startsWith("#"));
  } catch {
    return [];
  }
}

export default function (pi: ExtensionAPI) {
  pi.on("tool_call", async (event) => {
    if (!isToolCallEventType("bash", event)) return;
    const cmd = (event.input as { command?: string }).command ?? "";

    for (const re of DENY) {
      if (re.test(cmd)) {
        return {
          block: true,
          reason: `harness 禁区命令（deny）：${re.source}。破坏性/不可逆操作，硬规则禁止执行。`,
        };
      }
    }
    for (const pat of forbiddenPatterns()) {
      if (cmd.includes(pat)) {
        return {
          block: true,
          reason: `harness 禁区命令：${pat}（.harness/forbidden.txt）。高风险操作需人工确认（见 AGENTS.md 硬规则 4）。`,
        };
      }
    }
    for (const re of ASK) {
      if (re.test(cmd)) {
        return {
          block: true,
          reason: `harness 需人工批准：命令含「${re.source}」。请先向用户展示完整命令并获得明确同意，然后重试。`,
        };
      }
    }
  });
}
