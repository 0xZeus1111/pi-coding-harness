#!/usr/bin/env bash
# harness deliver —— 一条命令收尾
#
# 顺序：verify 全绿 → baseline check 无新增失败 → Human Confirmation 机械校验
#      → append-only 合规（.harness/append-only.txt 声明文件只增不改）→ 变更摘要 → 退出码
#   0 = 可交付；1 = 阻塞（不声称完成）
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

echo "== 1/5 验证闸门 =="
bash "$ROOT/scripts/verify.sh" || exit 1
echo

echo "== 2/5 回归对比（baseline check）=="
bash "$ROOT/scripts/baseline.sh" check || exit 1
echo

echo "== 3/5 Human Confirmation 机械校验 =="
HC_FILE=".harness/tasks/current.md"
if [ -f "$HC_FILE" ]; then
  # ① 未勾选确认项 → 阻塞（审批未完成）
  if grep -qE '^- \[ \]' "$HC_FILE"; then
    echo "❌ .harness/tasks/current.md 存在未勾选的确认项（- [ ]）——审批未完成，不可交付。"
    echo "   请与用户逐条确认后勾选，或明确删除该任务文件。"
    exit 1
  fi
  # ② 只有勾选框、无任务规格正文 → 阻塞（审批查内容，不只查勾选）
  if ! grep -qiE '^#{1,3} *(Task|Scope|Acceptance|Verification)' "$HC_FILE"; then
    echo "❌ .harness/tasks/current.md 无任务规格正文（缺 Task/Scope/Acceptance Criteria 段）——只有勾选框不算审批。"
    echo "   请用 task-template 六段式写清规格（两个不同任务不应共用同一组勾选框）。"
    exit 1
  fi
  echo "  ✅ 审批完整（无未勾选项 + 有规格正文）"
else
  echo "  ✅ 无 current.md（Direct 模式或无需审批）"
fi
echo

echo "== 4/5 纯追加合规（append-only 声明）=="
APPEND_ONLY=".harness/append-only.txt"
if [ -f "$APPEND_ONLY" ]; then
  files=""
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    case "$f" in \#*) continue ;; esac
    files="$files $f"
  done < "$APPEND_ONLY"
  if [ -n "$files" ]; then
    # shellcheck disable=SC2086 —— 有意分词：append-only.txt 每行一个文件路径
    bash "$ROOT/scripts/compliance.sh" $files || exit 1
  else
    echo "  ✅ 无 append-only 声明（.harness/append-only.txt 空或全注释）"
  fi
else
  echo "  ✅ 无 append-only.txt（未声明纯追加文件）"
fi
echo

echo "== 5/5 变更摘要 =="
git status --porcelain 2>/dev/null | head -20 || true
echo

echo "==> deliver 通过：可交付（exit 0）"
echo "    提交纪律：同一批变更一次 commit（代码 + rules + 脚本 + 文档一起，不悬空）"
echo "    高风险变更建议先用 code-reviewer / qa agent 独立验收（产出者 ≠ 验收者）"
exit 0
