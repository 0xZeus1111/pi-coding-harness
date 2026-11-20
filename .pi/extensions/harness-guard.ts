// .pi/extensions/harness-guard.ts — 副作用边界护栏（tool_call 拦截）
//
// 三道防线：
//   1. DENY 矩阵 —— rm -rf / git push --force / git reset --hard
//   2. ASK 矩阵 —— psql / mysql / terraform apply / git push / DB DROP-DELETE（要求先获用户批准）
//   3. .harness/forbidden.txt —— 用户可编辑禁区矩阵，逐行命中即拒
// pi 无权限弹窗系统：deny 类直接 block；ask 类 block 并要求模型先向用户展示命令、
// 获明确同意后再执行。forbidden.txt 加行即生效，无需改代码。

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { isToolCallEventType } from "@earendil-works/pi-coding-agent";
import { readFileSync } from "node:fs";

// DENY 矩阵（词边界匹配，防 echo psql-doc 之类误伤）
const DENY: RegExp[] = [
  /\brm -rf\b/,
  /\bgit push --force\b/,
  /\bgit reset --hard\b/,
];

// ASK 矩阵（deny 优先；git push --force 已被上面拦走）
// DB 高危操作（DROP/DELETE）在 ASK：AGENTS.md 硬规则 4 语义是"未经用户确认禁止"
// （确认后可做），直接 deny 会挡住用户明确要求的合法操作；先问后做与风险分层表一致。
const ASK: RegExp[] = [
  /\bpsql\b/,
  /\bmysql\b/,
  /\bterraform apply\b/,
  /\bgit push\b/,
  /\bDROP TABLE\b/,
  /\bDELETE FROM\b/,
];

// forbidden.txt 每行转词边界正则（与 DENY 矩阵一致，防误伤：注释/文档里提到禁区词不应拦截）
function forbiddenPatterns(): RegExp[] {
  try {
    return readFileSync(".harness/forbidden.txt", "utf8")
      .split("\n")
      .map((l) => l.trim())
      .filter((l) => l !== "" && !l.startsWith("#"))
      .map((l) => new RegExp("\\b" + l + "\\b"));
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
    for (const re of forbiddenPatterns()) {
      if (re.test(cmd)) {
        return {
          block: true,
          reason: `harness 禁区命令：${re.source}（.harness/forbidden.txt）。高风险操作需人工确认（见 AGENTS.md 硬规则 4）。`,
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
