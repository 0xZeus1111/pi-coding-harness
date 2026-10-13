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

# run_check name cmd mode —— 执行命令，记录状态，按模式输出。
#   mode 缺省/"exit"：退出码 0 = 通过（原语义）
#   mode = "silent"：退出码 0 且 无任何输出 = 通过——治"退出 0 但没做判断"的假绿
#     （gofmt -l . 恒 exit 0、只打印待格式化文件名；这类检查应声明 silent：有输出即失败）
run_check() {
  local name="$1" cmd="$2" mode="${3:-}"
  local ok=0 out=""
  total=$((total+1))
  if [ "$mode" = "silent" ]; then
    out=$(bash -c "$cmd" 2>&1)
    if [ $? -eq 0 ] && [ -z "$out" ]; then ok=1; fi
  else
    bash -c "$cmd" >/dev/null 2>&1 && ok=1
  fi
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
      if [ "$mode" = "silent" ]; then
        printf '%s\n' "$out" | sed 's/^/   /' | head -3
      else
        bash -c "$cmd" 2>&1 | sed 's/^/   /' | head -3
      fi
    fi
  fi
}

# guard_empty name —— 结构性假绿防护：检查名存在但命令为空 = FAIL
# 原因：bash -c "" 恒 exit 0。空格/TAB 错位（要求 name<TAB>cmd，手写常写成空格分隔）会把整行读进 name、
#       命令为空 → 每项都"通过"，验证从未真正执行（假绿）。空命令必须显式 FAIL，不能静默放行。
guard_empty() {
  local name="$1"
  total=$((total+1))
  if [ "$STATE" -eq 1 ]; then
    printf '%s\tFAIL\n' "$name"
  else
    fail=$((fail+1)); failed_names="$failed_names $name"
    echo "❌ $name（命令为空——结构性假绿：bash -c \"\" 恒 exit 0。检查 checks.tsv / memory.tsv 是否 TAB 分隔、命令非空）"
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

# 2) 验证矩阵（第三列 mode 可选：silent = 退出码 0 且无输出才通过）
if [ -f .harness/checks.tsv ]; then
  while IFS=$'\t' read -r name cmd mode; do
    [ -z "$name" ] && continue
    case "$name" in \#*) continue ;; esac
    [ -z "$cmd" ] && { guard_empty "$name"; continue; }
    run_check "$name" "$cmd" "$mode"
  done < .harness/checks.tsv
fi

# 3) 踩坑记忆 Guardrail（Detection 自动注册为闸门）
if [ -f .harness/memory.tsv ]; then
  while IFS=$'\t' read -r id sym rc fx gr det; do
    [ -z "$id" ] && continue
    case "$id" in \#*) continue ;; esac
    [ -z "$det" ] && { guard_empty "guardrail:$id"; continue; }
    run_check "guardrail:$det" "$det" ""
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
