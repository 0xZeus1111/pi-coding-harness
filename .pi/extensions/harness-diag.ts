// .pi/extensions/harness-diag.ts — 编辑后诊断回路（T-G1）
//
// edit/write 成功落盘 .sh/.bash/.ts 后，对该单文件跑 scripts/diag.sh（检查命令单一实现，
// 与 checks.tsv syntax-ts 同源），把报错经 tool_result 补丁注入工具返回值——模型无需"记得去跑"。
// 通过 = 零注入；检查器缺失/超时 = fail-visible「诊断未完成」，禁止假绿；已落盘事实不改写（非 fail-closed）。
// 已知限制：bash 命令内改文件不经本钩子（时序层拦不住，ROADMAP A3 裁决）；.ts 仅语法级（类型级 tsc 后续再议）。
// 依赖不变式：pi 运行环境必有 node（pi 自身加载 .ts 扩展即依赖它）。

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { execFileSync } from "node:child_process";

const DIAG_TIMEOUT_MS = 5000; // A4 延迟预算：超时注入「未完成」，不阻塞编辑
const CHECKED = /\.(sh|bash|ts)$/;

export default function (pi: ExtensionAPI) {
  pi.on("tool_result", async (event) => {
    if (event.isError) return; // 失败调用未落盘，无诊断对象
    if (event.toolName !== "edit" && event.toolName !== "write") return;
    const path = (event.input as Record<string, unknown> | undefined)?.path;
    if (typeof path !== "string" || !CHECKED.test(path)) return; // 零开销路径

    let text: string;
    try {
      execFileSync("bash", ["scripts/diag.sh", path], {
        encoding: "utf8",
        stdio: ["ignore", "pipe", "pipe"],
        timeout: DIAG_TIMEOUT_MS,
      });
      return; // 通过 → 零注入（不污染上下文）
    } catch (e) {
      const err = e as { status?: number; stdout?: string; stderr?: string; message?: string; signal?: string };
      const out = String((err.stdout ?? "") + "\n" + (err.stderr ?? "")).trim();
      if (err.status === 1) {
        text = `[harness-diag] 编辑后检查未通过 ${path}：\n${out}`;
      } else if (err.signal) {
        // 近似分类：任何信号杀都报超时（正常路径仅 timeout 会发 SIGTERM；评审 P3 接受）
        text = `[harness-diag] 诊断未完成（>${DIAG_TIMEOUT_MS / 1000}s 超时）：本次编辑未验证，非"通过"`;
      } else {
        const first = out.split("\n")[0] || String(err.message ?? "diag.sh 异常");
        // diag.sh rc2 首行已自带「诊断未完成」，透传不叠加前缀（评审 P3-1 防重复）
        text = first.includes("诊断未完成")
          ? `[harness-diag] ${first}——本次编辑未验证，非"通过"`
          : `[harness-diag] 诊断未完成：${first.slice(0, 160)}——本次编辑未验证，非"通过"`;
      }
    }
    return { content: [...event.content, { type: "text" as const, text }] };
  });
}
