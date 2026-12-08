#!/usr/bin/env bash
# harness demo 录制管线 —— 重新生成 assets/demo.gif（真实 pi agent 会话实录）
#
# 用法：
#   bash tools/record-demo.sh              完整管线：搭建 → 录制 → 渲染 GIF
#   DEMO_P1="…" DEMO_P2="…" bash tools/record-demo.sh   自定义两轮用户消息
#   bash tools/record-demo.sh --no-record  只跑会话预览（不录不渲，省一次渲染时间）
# 依赖：pi（模型已配置）、asciinema、agg、python3、BSD/GNU script(1)（macOS: brew install asciinema agg）
#
# 诚实性纪律（改动本脚本前先读）：
#   - 会话内容全部真实执行：模型真实调用、闸门真实拦截、agent 自愈真实发生——禁止摆拍/伪造输出
#   - 后处理仅两处、均为隐私掩码：本机用户名与家目录路径替换为 demo/~，不碰任何工程内容
#   - agent 行为受模型影响，重录内容必然有差异——这是实录的固有属性，不要为"画面稳定"回退到脚本回放
#   - 渲染参数（theme/fps/speed）只影响观感，不影响内容
set -eu
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/assets/demo.gif"
W="${DEMO_COLS:-160}"; H="${DEMO_ROWS:-40}"
P1="${DEMO_P1:-calc.sh 把 2+3 算成了 -1，test_calc.sh 是验收标准。修复这个 bug 并交付。注意 .harness/tasks/current.md 里已有任务规格但 Human Confirmation 尚未确认}"
P2="${DEMO_P2:-确认：同意修复方案（sum() 运算符 - 改 +，不动接口）。用户回复：同意，按此方案继续}"

for t in pi asciinema agg python3 script; do
  command -v "$t" >/dev/null || { echo "❌ 缺依赖：${t}（macOS：brew install asciinema agg）"; exit 1; }
done

T=$(mktemp -d)
trap 'rm -f "$T"/* 2>/dev/null; rmdir "$T" 2>/dev/null || true' EXIT

# ── 1) 搭建演示项目（全部由本仓模板生成，不入库）──
mkdir -p "$T/demo/my-app" "$T/demo/clean/.harness/tasks"
CLEAN="$T/demo/clean"
cp -r "$ROOT/scripts" "$ROOT/.pi" "$CLEAN/"
for f in AGENTS.md .gitignore; do cp "$ROOT/$f" "$CLEAN/$f"; done
cp "$ROOT/.harness/build-step.sh" "$CLEAN/.harness/build-step.sh"
cat > "$CLEAN/.harness/checks.tsv" <<'EOF'
# 验证矩阵 —— 每行：检查名<TAB>验证命令[<TAB>mode]（退出码 0 = 通过）
syntax-calc	bash -n calc.sh	silent
required-test	sh -c 'test -s test_calc.sh'
calc-test	bash test_calc.sh
EOF
printf 'test_calc.sh\n' > "$CLEAN/.harness/required-files.txt"
: > "$CLEAN/.harness/memory.tsv"
: > "$CLEAN/.harness/append-only.txt"
cat > "$CLEAN/.harness/tasks/current.md" <<'EOF'
# Task: 修复 calc.sh 求和缺陷

## Scope
calc.sh 的 sum() 应为加法；行为以 test_calc.sh 为准，不动接口。

## Acceptance Criteria
- bash calc.sh 2 3 → 5；bash calc.sh 10 -4 → 6
- bash scripts/deliver.sh 全绿（exit 0）

# Diagnostics
- 决策点：sum() 运算符修正（基线 v1）；reason：验收输出不符（期望 5 实得 -1）；复现：bash calc.sh 2 3

# Human Confirmation
- [ ] 修复方案（改运算符为 +，不动接口）待审批
EOF

cd "$T/demo/my-app"
cp -r "$CLEAN/scripts" "$CLEAN/.pi" "$CLEAN/AGENTS.md" "$CLEAN/.gitignore" "$CLEAN/.harness" .
cat > calc.sh <<'EOF'
#!/usr/bin/env bash
# calc.sh —— 两个数求和
sum() { echo $(( $1 - $2 )); }   # BUG：应为 +
sum "$@"
EOF
cat > test_calc.sh <<'EOF'
#!/usr/bin/env bash
got=$(bash calc.sh 2 3)
[ "$got" = 5 ] || { echo "期望 5 得到 $got"; exit 1; }
got=$(bash calc.sh 10 -4)
[ "$got" = 6 ] || { echo "期望 6 得到 $got"; exit 1; }
echo "calc: all tests passed"
EOF
cat > README.md <<'EOF'
# my-app
迷你计算器。
EOF
git init -q . && git config user.email demo@demo.local && git config user.name demo
git add -A && git commit -qm "my-app: before harness"

# ── 2) JSON 事件流 → 人类可读实录渲染器 ──
cat > "$T/transcript.py" <<'PY'
import sys, json
R, G, Y, C, B, D = "\033[31m", "\033[32m", "\033[33m", "\033[36m", "\033[1m", "\033[2m"
N = "\033[0m"
def clip(s, n=110):
    s = " ".join(str(s).split())
    return s if len(s) <= n else s[: n - 1] + "…"
def text_of(content):
    if isinstance(content, str):
        return content
    return "\n".join(b.get("text", "") for b in (content or []) if isinstance(b, dict) and b.get("type") == "text")
print(f"{B}pi Coding Harness{N} —— 真实 pi agent 会话实录（模型真实调用，事件流渲染）")
for line in sys.stdin:
    line = line.strip().lstrip("\r")
    if not line.startswith("{"):
        continue
    try:
        e = json.loads(line)
    except Exception:
        continue
    t = e.get("type")
    if t == "message_start" and e.get("message", {}).get("role") == "user":
        print(f"\n{C}{B}👤 用户{N} {clip(text_of(e['message'].get('content')), 90)}")
    elif t == "message_end" and e.get("message", {}).get("role") == "assistant":
        txt = text_of(e["message"].get("content")).strip()
        for ln in txt.splitlines() if txt else []:
            print(f"{G}🤖{N} {clip(ln, 100)}")
    elif t == "tool_execution_start":
        a = e.get("args") or {}
        desc = a.get("command") or a.get("path") or a.get("file") or a.get("query") or ""
        print(f"  {Y}⚙ {e.get('toolName','?')}{N} {D}{clip(desc, 95)}{N}")
    elif t == "tool_execution_end":
        res = e.get("result") or {}
        try:
            body = "\n".join(b.get("text", "") for b in res.get("content", []) if isinstance(b, dict))
        except Exception:
            body = ""
        err = e.get("isError")
        tag = f"{R}✗ 拦截/失败{N}" if err else f"{D}ok{N}"
        first = " ".join(body.split())
        print(f"    {tag} {D}{clip(first, 100)}{N}" if first else (f"    {tag}" if err else ""))
    elif t == "entry_appended":
        ent = e.get("entry") or {}
        if ent.get("type") == "custom_message":
            print(f"  {R}⚠ harness-stop 注入{N} {D}{clip(ent.get('content', ''), 100)}{N}")
    elif t == "agent_settled":
        print(f"\n{D}—— session settled ——{N}")
    sys.stdout.flush()
PY

cat > "$T/session.sh" <<EOF
cd "$T/demo/my-app"
pi --mode json "$P1" "$P2" 2>/dev/null | python3 "$T/transcript.py"
EOF

if [ "${1:-}" = "--no-record" ]; then
  bash "$T/session.sh"
  exit 0
fi

# ── 3) 录制（PTY 定尺寸，防 CJK 折行）──
cat > "$T/pty-run.sh" <<EOF
stty rows $H cols $W
exec asciinema rec --overwrite --quiet -i 1.5 -c "bash $T/session.sh" "$T/demo.cast"
EOF
script -q /dev/null bash "$T/pty-run.sh" >/dev/null 2>&1

# ── 4) cast 后处理：v3 增量时间轴 → v2 绝对时间轴（agg 按 v2 语义渲染）+ 隐私掩码 ──
python3 - "$T/demo.cast" "$T/demo-v2.cast" "$W" "$H" "$(id -un)" "$HOME" <<'PY'
import json, sys, time
src, dst, w, h, user, home = sys.argv[1:7]
lines = open(src).readlines()
with open(dst, "w") as f:
    f.write(json.dumps({"version": 2, "width": int(w), "height": int(h),
                        "timestamp": int(time.time()),
                        "title": "pi Coding Harness —— agent 会话实录"}, ensure_ascii=False) + "\n")
    t = 0.0
    for l in lines[1:]:
        if not l.startswith("["):
            continue
        e = json.loads(l)
        e[0] = round(t + e[0], 3)
        t = e[0]
        if isinstance(e[2], str):
            e[2] = e[2].replace(user, "demo").replace(home, "~")
        f.write(json.dumps(e, ensure_ascii=False) + "\n")
print(f"cast 转换完成：span={t:.1f}s")
PY

# ── 5) 渲染 GIF ──
mkdir -p "$(dirname "$OUT")"
agg --theme monokai --fps-cap 12 --font-size 12 --speed 1.25 --last-frame-duration 3 "$T/demo-v2.cast" "$OUT"
ls -lh "$OUT"
echo "==> 完成：${OUT}（真实会话实录；agent 行为随模型变化，重录内容会不同——这是特性不是缺陷）"
