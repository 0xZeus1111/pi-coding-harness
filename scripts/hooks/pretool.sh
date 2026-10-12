#!/usr/bin/env bash
# PreToolUse(Bash) hook —— 拦截 .harness/forbidden.txt 里的禁区命令（阶段 2 字节级兜底）。
#
# Claude Code 调用时向 stdin 传 JSON（含 tool_name 与 tool_input.command）。
# 命中禁区 → 输出 deny 决策 JSON。stdin 由 input=$(cat) 读入，处理走 argv（避免 heredoc 抢 stdin）。
set -u
[ -f .harness/forbidden.txt ] || exit 0

input=$(cat)

tool=$(printf '%s' "$input" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_name",""))' 2>/dev/null || echo "")
[ "$tool" != "Bash" ] && exit 0

cmd=$(printf '%s' "$input" | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
    ti = d.get("tool_input") or {}
    print(ti.get("command", "") if isinstance(ti, dict) else "")
except Exception:
    print("")
' 2>/dev/null || echo "")

while IFS= read -r pat; do
  [ -z "$pat" ] && continue
  case "$pat" in \#*) continue ;; esac
  if printf '%s' "$cmd" | grep -qF "$pat"; then
    python3 -c '
import json, sys
data = json.loads(sys.argv[2])
pat = sys.argv[1]
print(json.dumps({
  "hookSpecificOutput": {
    "hook_event_name": "PreToolUse",
    "permission_decision": "deny",
    "permission_decision_reason": "harness 禁区命令：%s。高风险操作需人工确认（见 CLAUDE.md 硬规则 4）" % pat
  }
}))
' "$pat" "$input"
    exit 0
  fi
done < .harness/forbidden.txt

exit 0
