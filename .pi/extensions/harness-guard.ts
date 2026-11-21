// .pi/extensions/harness-guard.ts — 副作用边界护栏（tool_call 拦截）
//
// 三道防线：
//   1. DENY 矩阵 —— rm -rf / git push --force / git reset --hard（直接拒）
//   2. ASK 矩阵 —— psql / mysql / terraform apply / git push / DB DROP-DELETE
//      （pi 原生 ctx.ui.confirm 弹确认框：批准放行，拒绝/超时 = 拦截）
//   3. .harness/forbidden.txt —— 用户可编辑禁区矩阵，逐行命中即拒
// 无 UI（print/json 模式）时 ASK 类 fail-closed：无法弹窗确认 = 拦截。
// forbidden.txt 加行即生效，无需改代码。

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { isToolCallEventType } from "@earendil-works/pi-coding-agent";
import { readFileSync } from "node:fs";

// 确认框超时（毫秒）：超时视为拒绝（fail-closed，不让 agent 无限等待）
const CONFIRM_TIMEOUT_MS = 120_000;

// DENY 矩阵（词边界匹配，防 echo psql-doc 之类误伤）
// 覆盖绕过变体：空格拆分（rm -r -f）、附加 flag（rm -rfv）、顺序反转（rm -fr / rm -f -r）、GNU 长选项（rm --recursive）
const DENY: RegExp[] = [
  /\brm -rf\b/,
  /\brm -r -f\b/,
  /\brm -rf[a-z]*\b/,
  /\brm -fr\b/,
  /\brm -f -r\b/,
  /\brm --recursive\b/,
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

// 第一个命中的模式；无命中返回 undefined
function firstMatch(patterns: RegExp[], cmd: string): RegExp | undefined {
  for (const re of patterns) {
    if (re.test(cmd)) return re;
  }
  return undefined;
}

export default function (pi: ExtensionAPI) {
  pi.on("tool_call", async (event, ctx) => {
    if (!isToolCallEventType("bash", event)) return;
    const cmd = (event.input as { command?: string }).command ?? "";

    const deny = firstMatch(DENY, cmd);
    if (deny) {
      return {
        block: true,
        reason: `harness 禁区命令（deny）：${deny.source}。破坏性/不可逆操作，硬规则禁止执行。`,
      };
    }

    const forb = firstMatch(forbiddenPatterns(), cmd);
    if (forb) {
      return {
        block: true,
        reason: `harness 禁区命令：${forb.source}（.harness/forbidden.txt）。高风险操作需人工确认（见 AGENTS.md 硬规则 4）。`,
      };
    }

    const ask = firstMatch(ASK, cmd);
    if (!ask) return;

    // ASK 类走 pi 原生权限弹窗：批准放行；拒绝/超时 = 拦截。
    if (ctx.hasUI) {
      const ok = await ctx.ui.confirm(
        "harness：高风险操作需人工批准",
        `命令命中 ASK 矩阵（${ask.source}）：\n\n${cmd}\n\n批准后才会执行；拒绝将阻止执行。`,
        { timeout: CONFIRM_TIMEOUT_MS },
      );
      if (ok) return; // 用户批准，放行
      return {
        block: true,
        reason: `harness：用户拒绝了高风险命令（${ask.source}）——已拦截。若确需执行，请让用户重新批准。`,
      };
    }
    // 无交互界面（print/json 模式）：无法弹窗确认，fail-closed 拦截。
    return {
      block: true,
      reason: `harness 需人工批准：命令含「${ask.source}」。当前 ${ctx.mode} 模式无弹窗界面——请先向用户展示完整命令并获得明确同意，然后重试。`,
    };
  });
}
