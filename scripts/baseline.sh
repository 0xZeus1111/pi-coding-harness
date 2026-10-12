#!/usr/bin/env bash
# harness baseline —— 开发前快照 / 开发后对比（阶段 2 防"改 A 弄坏 B"回归）
#
#   snap   改代码前拍快照：记录每条检查的通过态 + git HEAD
#   check  改完后对比：新增 FAIL 项（快照通过、现在失败）= 回归，阻塞交付
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
B=".harness/baseline"

case "${1:-}" in
  snap)
    mkdir -p "$B"
    if ! bash "$ROOT/scripts/verify.sh" --state > "$B/state.tsv"; then
      echo "❌ 状态异常（未配置检查项），未保存基线。请先配置 .harness/checks.tsv"
      rm -f "$B/state.tsv"
      exit 1
    fi
    git rev-parse --short HEAD > "$B/HEAD" 2>/dev/null || rm -f "$B/HEAD"
    echo "==> baseline 快照已保存：$(wc -l < "$B/state.tsv") 项检查（HEAD: $(cat "$B/HEAD" 2>/dev/null || echo 无)）"
    if grep -q $'\tFAIL' "$B/state.tsv"; then
      echo "    注意：快照含失败项（存量失败不阻塞，仅新增失败阻塞交付）"
    fi
    exit 0
    ;;
  check)
    [ -f "$B/state.tsv" ] || { echo "❌ 未找到基线，先运行：bash scripts/baseline.sh snap"; exit 1; }
    TMP=$(mktemp); trap 'rm -f "$TMP"' EXIT
    bash "$ROOT/scripts/verify.sh" --state > "$TMP"

    echo "当前失败项："
    awk -F'\t' '$2=="FAIL" {print "   ❌ "$1}' "$TMP" | sed 's/^/  /' || true
    [ -s "$TMP" ] || echo "  （无检查项？请先配置 .harness/checks.tsv）"

    new=""
    while IFS=$'\t' read -r name st; do
      [ -z "$name" ] && continue
      cur=$(awk -F'\t' -v n="$name" '$1==n {print $2}' "$TMP")
      if [ "$st" = "PASS" ] && [ "$cur" = "FAIL" ]; then
        new="$new $name"
      fi
    done < "$B/state.tsv"

    if [ -n "$new" ]; then
      echo "==> 新增 FAIL 项（之前通过、现在失败），阻塞交付：$new"
      echo "    防'改 A 弄坏 B'式回归。修复后重跑 baseline check。"
      exit 1
    fi
    echo "==> 无新增回归，交付放行（exit 0）"
    exit 0
    ;;
  *)
    echo "用法: baseline.sh snap|check"; exit 2 ;;
esac
