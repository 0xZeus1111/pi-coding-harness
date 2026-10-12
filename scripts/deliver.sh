#!/usr/bin/env bash
# harness deliver —— 一条命令收尾（对标 wiki 的 finish-cycle.py）
#
# 顺序：verify 全绿 → baseline check 无新增失败 → 变更摘要 → 退出码
#   0 = 可交付；1 = 阻塞（不声称完成）
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

echo "== 1/3 验证闸门 =="
bash "$ROOT/scripts/verify.sh" || exit 1
echo

echo "== 2/3 回归对比（baseline check）=="
bash "$ROOT/scripts/baseline.sh" check || exit 1
echo

echo "== 3/3 变更摘要 =="
git status --porcelain 2>/dev/null | head -20 || true
echo

echo "==> deliver 通过：可交付（exit 0）"
echo "    提交纪律：同一批变更一次 commit（代码 + rules + 脚本 + 文档一起，不悬空）"
echo "    高风险变更建议先用 qa agent 交叉验证（产出者 ≠ 验收者）"
exit 0
