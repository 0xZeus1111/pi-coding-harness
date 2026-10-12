#!/usr/bin/env bash
# harness verify —— 确定性交付闸门（阶段 2 的 Scripts 层）
#
# 读三个来源的检查项，逐一执行，退出码硬判：
#   1. .harness/required-files.txt  必选文件/目录（E2E 强制先写用例）
#   2. .harness/checks.tsv          验证矩阵（每行：检查名<TAB>命令）
#   3. .harness/memory.tsv          踩坑记忆的 Detection 命令（阶段 3 自动防复发）
#
# 用法：
#   bash scripts/verify.sh           正常输出 + 退出码（0=全绿可交付 / 1=阻塞）
#   bash scripts/verify.sh --quiet   静默（供 hook 使用）
#   bash scripts/verify.sh --state   只输出 name<TAB>PASS|FAIL（供 baseline 消费）
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

QUIET=0; STATE=0
for a in "$@"; do
  case "$a" in --quiet) QUIET=1 ;; --state) STATE=1 ;; esac
done

pass=0; fail=0; total=0; failed_names=""

# run_check name cmd —— 执行命令，记录状态，按模式输出
run_check() {
  local name="$1"; shift
  local ok=0
  total=$((total+1))
  if bash -c "$*" >/dev/null 2>&1; then ok=1; fi
  if [ "$STATE" -eq 1 ]; then
    [ "$ok" -eq 1 ] && printf '%s\tPASS\n' "$name" || printf '%s\tFAIL\n' "$name"
    return
  fi
  if [ "$ok" -eq 1 ]; then
    pass=$((pass+1)); [ "$QUIET" -eq 0 ] && echo "✅ $name"
  else
    fail=$((fail+1)); failed_names="$failed_names $name"
    if [ "$QUIET" -eq 0 ]; then
      echo "❌ $name"
      bash -c "$*" 2>&1 | sed 's/^/   /' | head -3
    fi
  fi
}

# 1) 必选文件/目录
if [ -f .harness/required-files.txt ]; then
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    case "$f" in \#*) continue ;; esac
    name="required:$f"
    total=$((total+1))
    if [ -e "$f" ]; then
      if [ "$STATE" -eq 1 ]; then printf '%s\tPASS\n' "$name"
      else pass=$((pass+1)); [ "$QUIET" -eq 0 ] && echo "✅ $name"; fi
    else
      if [ "$STATE" -eq 1 ]; then printf '%s\tFAIL\n' "$name"
      else fail=$((fail+1)); failed_names="$failed_names $name"; [ "$QUIET" -eq 0 ] && echo "❌ ${name}（先写用例再实现）"; fi
    fi
  done < .harness/required-files.txt
fi

# 2) 验证矩阵
if [ -f .harness/checks.tsv ]; then
  while IFS=$'\t' read -r name cmd; do
    [ -z "$name" ] && continue
    case "$name" in \#*) continue ;; esac
    run_check "$name" "$cmd"
  done < .harness/checks.tsv
fi

# 3) 踩坑记忆 Guardrail（Detection 自动注册为闸门）
if [ -f .harness/memory.tsv ]; then
  while IFS=$'\t' read -r id sym rc fx gr det; do
    [ -z "$id" ] && continue
    case "$id" in \#*) continue ;; esac
    run_check "guardrail:$det" "$det"
  done < .harness/memory.tsv
fi

# 空矩阵防空转：无任何检查项 = 虚绿不可交付
if [ "$total" -eq 0 ]; then
  if [ "$STATE" -eq 0 ]; then
    echo "❌ 未配置任何检查项（checks.tsv / required-files / memory 均空）——空矩阵虚绿不可交付。请先配置 .harness/checks.tsv"
  fi
  exit 1
fi

if [ "$STATE" -eq 1 ]; then exit 0; fi

echo "==> verify：$pass 通过 / $fail 失败"
if [ "$fail" -gt 0 ]; then
  echo "失败闸门：$failed_names"
  exit 1
fi
exit 0
