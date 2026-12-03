#!/usr/bin/env bash
# diag —— 单文件诊断原语（检查命令的单一实现：harness-diag 扩展与 checks.tsv syntax-ts 共用）
#
# 契约（tests/harness_test.sh T19 钉住）：
#   exit 0 = 通过（零输出，调用方不得注入任何内容）
#   exit 1 = 检查失败（stderr 输出报错，≤20 行）
#   exit 2 = 诊断未完成（stderr 含「诊断未完成」：检查器缺失/文件不存在——fail-visible，禁止呈现为通过）
#   不受检扩展名 → exit 0 零输出（是否调用由调用方的扩展名门禁决定，双保险）
# 依赖不变式：仅 bash 与 node（pi 运行环境自带），不含任何语言专属命令（lang-neutral 闸门适用）
set -u
f="${1:?usage: diag.sh <file>}"

emit_limited() {  # 报错截断至 20 行（注入长度有界；纯 bash 内建，空 PATH 也可用）
  local i=0 l
  while IFS= read -r l || [ -n "$l" ]; do
    i=$((i + 1))
    [ "$i" -gt 20 ] && break
    printf '%s\n' "$l"
  done <<EOF
$1
EOF
}

case "$f" in
  *.sh|*.bash)
    if [ ! -f "$f" ]; then echo "诊断未完成：文件不存在 $f" >&2; exit 2; fi
    out=$(bash -n "$f" 2>&1) || { emit_limited "$out" >&2; exit 1; }
    exit 0 ;;
  *.ts)
    if [ ! -f "$f" ]; then echo "诊断未完成：文件不存在 $f" >&2; exit 2; fi
    if ! command -v node >/dev/null 2>&1; then
      echo "诊断未完成：缺检查器 node（.ts 语法检查依赖 pi 运行环境自带的 node）" >&2
      exit 2
    fi
    # 语法级检查（探针实测裁决）：stripTypeScriptTypes = swc 全量 TS 解析，可靠且 ~57ms；
    #   node --check 对 .ts 假绿/假红双坑已弃用；enum/namespace 为 strip-only 不支持 → transform 回退再判；
    #   类型级诊断（tsc）为已知限制（本模板无 node_modules，实测 TS2307 噪声）。
    out=$(node -e 'const {stripTypeScriptTypes}=require("node:module"),fs=require("node:fs");
const src=fs.readFileSync(process.argv[1],"utf8");
try{stripTypeScriptTypes(src,{mode:"strip"})}catch(e){
  if(/strip-only/.test(String(e.message))){try{stripTypeScriptTypes(src,{mode:"transform"})}catch(e2){console.error(String(e2.message));process.exit(1)};process.exit(0)}
  console.error(String(e.message));process.exit(1)}' "$f" 2>&1) || { echo "$f:" >&2; emit_limited "$out" >&2; exit 1; }
    exit 0 ;;
  *)
    exit 0 ;;
esac
