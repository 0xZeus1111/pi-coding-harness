#!/usr/bin/env bash
# SessionStart hook —— 打印 harness 状态（阶段 0 基线一瞥）。
set -u
echo "=== harness status ==="
echo "验证矩阵: $(grep -cvE '^#|^$' .harness/checks.tsv 2>/dev/null || echo 0) 项检查"
echo "必选文件: $(grep -cvE '^#|^$' .harness/required-files.txt 2>/dev/null || echo 0) 项"
echo "踩坑记忆: $(wc -l < .harness/memory.tsv 2>/dev/null || echo 0) 条"
if [ -f .harness/baseline/state.tsv ]; then
  echo "基线快照: $(date -r .harness/baseline/state.tsv '+%Y-%m-%d %H:%M' 2>/dev/null)（$(wc -l < .harness/baseline/state.tsv) 项检查）"
else
  echo "基线快照: 未建立（建议先 baseline snap）"
fi
echo "最近提交: $(git log -1 --format='%h %s' 2>/dev/null || echo '无 git')"
echo "=== 交付判据：bash scripts/verify.sh 全绿（exit 0）==="
