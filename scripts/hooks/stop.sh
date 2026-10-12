#!/usr/bin/env bash
# Stop hook —— 停下前自动跑 verify（时序级兜底：防"忘了跑验证/虚报完成"）。
#
# 仅当工作区有未提交变更（git status --porcelain 含未跟踪文件）且 verify 非全绿时，
# 向最终消息注入 partial_message 警告。
set -u
input=$(cat)

event=$(printf '%s' "$input" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("hook_event_name",""))' 2>/dev/null || echo "")
[ "$event" != "Stop" ] && exit 0

# 工作区无任何变更（含未跟踪）时不打扰
if [ -z "$(git status --porcelain 2>/dev/null)" ]; then
  exit 0
fi

# verify 全绿则安静通过
if bash scripts/verify.sh --quiet >/dev/null 2>&1; then
  exit 0
fi

# 非绿 → 注入警告
python3 -c '
import json, sys
data = json.loads(sys.argv[1])
msg = (
    "⚠️ harness 验证未全绿：不要声称任务完成。\n"
    "请先运行 bash scripts/verify.sh 查看失败闸门并修复，"
    "或按 CLAUDE.md 交付格式明确列出『未能完成验证』项（命令/原因/已尝试补救）。"
)
print(json.dumps({
  "hookSpecificOutput": {
    "hook_event_name": "Stop",
    "stop_hook_active": True,
    "partial_message": msg
  }
}))
' "$input"
exit 0
