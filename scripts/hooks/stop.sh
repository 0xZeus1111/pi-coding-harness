#!/usr/bin/env bash
# Stop hook —— 停下前自动校验（时序级兜底：防"忘了跑验证/虚报完成"）。
#
# 仅当工作区有未提交变更（git status --porcelain 含未跟踪文件）时注入警告：
#   - verify 非全绿 → 不要声称完成
#   - .harness/tasks/current.md 存在未勾选的 Human Confirmation → 交付前需确认
set -u
input=$(cat)

event=$(printf '%s' "$input" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("hook_event_name",""))' 2>/dev/null || echo "")
[ "$event" != "Stop" ] && exit 0

# 工作区无任何变更（含未跟踪）时不打扰
if [ -z "$(git status --porcelain 2>/dev/null)" ]; then
  exit 0
fi

warnings=""
if ! bash scripts/verify.sh --quiet >/dev/null 2>&1; then
  warnings="${warnings}⚠️ harness 验证未全绿：不要声称任务完成。请先运行 bash scripts/verify.sh 查看失败闸门并修复，或按 CLAUDE.md 交付格式明确列出『未能完成验证』项（命令/原因/已尝试补救）。"
fi
if [ -f .harness/tasks/current.md ] && grep -qE '^- \[ \]' .harness/tasks/current.md; then
  warnings="${warnings}
⚠️ 待人工确认：.harness/tasks/current.md 存在未勾选的确认项——交付前需与用户确认并勾选。"
fi

if [ -z "$warnings" ]; then
  exit 0
fi

python3 -c '
import json, sys
data = json.loads(sys.argv[1])
msg = sys.argv[2]
print(json.dumps({
  "hookSpecificOutput": {
    "hook_event_name": "Stop",
    "stop_hook_active": True,
    "partial_message": msg
  }
}))
' "$input" "$warnings"
exit 0
