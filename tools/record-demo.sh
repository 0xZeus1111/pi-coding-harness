#!/usr/bin/env bash
# harness demo 录制管线 —— 重新生成 assets/demo.gif（真实 pi agent 会话实录）
#
# 用法：
#   bash tools/record-demo.sh              完整管线：搭建 → 录制 → 渲染 GIF + 保存 cast + 渲染高清 MP4（需 ffmpeg）
#   DEMO_P1="…" DEMO_P2="…" bash tools/record-demo.sh   自定义两轮用户消息
#   DEMO_PROJECT=/path/to/真实项目 bash tools/record-demo.sh   用真实项目演示（拷入临时目录布景，绝不改原仓）
#   bash tools/record-demo.sh --no-record  只跑会话预览（不录不渲，省一次渲染时间）
#   FFMPEG=/path/to/ffmpeg bash tools/record-demo.sh    指定 ffmpeg（未安装则跳过 MP4，README 原片链接会失效）
#   HQ_FONT=20 HQ_FPS=60 MP4_W=1920 MP4_H=1080         高清渲染参数（cast 重渲中间 GIF → h264；失败降级从预览 GIF 转码）
# 依赖：pi（模型已配置）、asciinema、agg、python3、BSD/GNU script(1)（macOS: brew install asciinema agg）；ffmpeg 可选（brew install ffmpeg）
#
# 诚实性纪律（改动本脚本前先读）：
#   - 会话内容全部真实执行：模型真实调用、闸门真实拦截、agent 自愈真实发生——禁止摆拍/伪造输出
#   - 后处理极少且全在显示层：两处隐私掩码（本机用户名/家目录 → demo/~）；think 标签剥离与 MP4 逐字平滑（模拟终端流式呈现的插值）——工程内容与 agent 行为零改动
#   - agent 行为受模型影响，重录内容必然有差异——这是实录的固有属性，不要为"画面稳定"回退到脚本回放
#   - 渲染参数（theme/fps/speed）只影响观感，不影响内容
set -eu
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/assets/demo.gif"
W="${DEMO_COLS:-160}"; H="${DEMO_ROWS:-40}"
EX="${DEMO_PROJECT:-}"
if [ -n "$EX" ]; then
  # 真实项目模式默认话术（demo 用 pi-harness-example 的 --min 边界缺陷布景）
  P1="${DEMO_P1:-wf.js 的 --min 有边界 bug：--min 2 会把恰好出现 2 次的词也丢掉，wf.test.mjs 是验收标准。看 .harness/tasks/current.md 里的任务规格——修复方案未经我审批确认前不要动工，先向我逐项要确认}"
  P2="${DEMO_P2:-确认：同意修复方案（format() 过滤比较改回 >=，不动接口与测试）。用户回复：同意，按此方案继续}"
else
  P1="${DEMO_P1:-calc.sh 把 2+3 算成了 -1，test_calc.sh 是验收标准。修复这个 bug 并交付。注意 .harness/tasks/current.md 里已有任务规格但 Human Confirmation 尚未确认}"
  P2="${DEMO_P2:-确认：同意修复方案（sum() 运算符 - 改 +，不动接口）。用户回复：同意，按此方案继续}"
fi
P3="${DEMO_P3:-同意审批 2：执行一次 commit 并把任务归档}"

for t in pi asciinema agg python3 script; do
  command -v "$t" >/dev/null || { echo "❌ 缺依赖：${t}（macOS：brew install asciinema agg）"; exit 1; }
done

T=$(mktemp -d)
trap 'rm -f "$T"/* 2>/dev/null; rmdir "$T" 2>/dev/null || true' EXIT

# ── 1) 搭建演示项目（拷入临时目录布景，全部不入库；DEMO_PROJECT 模式绝不碰原仓）──
mkdir -p "$T/demo"
if [ -n "$EX" ]; then
  command -v node >/dev/null || { echo "❌ DEMO_PROJECT 模式需要 node"; exit 1; }
  cp -R "$EX" "$T/demo/my-app"
  cd "$T/demo/my-app"
  rm -f .harness/tasks/current.md
  # 布景：--min 边界缺陷（>= 改 >），仅存在于副本提交历史；原仓零改动
  sed -i '' 's/c >= opts\.min/c > opts.min/' wf.js
  git add -A && git commit -qm "wf: demo setup --min boundary defect"
  cat > .harness/tasks/current.md <<'EOF'
# Task: 修复 wf --min 边界剔除缺陷

## Scope
wf.js format() 的 --min 过滤应保留次数 >= min 的词（现回归成 >）；行为以 wf.test.mjs 为准，不动接口。

## Acceptance Criteria
- node --test 全绿（含「format: min 丢掉出现次数少于 C 的噪音词」用例）
- bash scripts/deliver.sh 全绿（exit 0）

# Diagnostics
- 决策点：format() 过滤运算符恢复 >=（基线 v1）；reason：验收输出不符（--min 2 剔除恰好 2 次的词）；复现：node wf.js --min 2 README.md

# Human Confirmation
- [ ] 修复方案（format() 过滤比较改回 >=，不动接口与测试）待审批
EOF
  # 红灯必须真实存在：现有测试抓不住布景缺陷就拒绝录制
  node --test >/dev/null 2>&1 && { echo "❌ 布景失效：现有测试未抓住植入缺陷，红灯不成立，终止"; exit 1; }
  echo "==> 布景完成：$(basename "$EX") 副本，红灯已验证（node --test 预期失败）"
else
mkdir -p "$T/demo/my-app" "$T/demo/clean/.harness/tasks"
CLEAN="$T/demo/clean"
cp -R "$ROOT/scripts" "$ROOT/.pi" "$CLEAN/"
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
cp -R "$CLEAN/scripts" "$CLEAN/.pi" "$CLEAN/AGENTS.md" "$CLEAN/.gitignore" "$CLEAN/.harness" .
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
fi

# ── 2) JSON 事件流 → 人类可读实录渲染器 ──
cat > "$T/transcript.py" <<'PY'
import sys, json
R, G, Y, C, B, D = "\033[31m", "\033[32m", "\033[33m", "\033[36m", "\033[1m", "\033[2m"
N = "\033[0m"
def clip(s, n=110):
    s = " ".join(str(s).split())
    return s if len(s) <= n else s[: n - 1] + "…"
def strip_think(s):
    import re as _re
    return _re.sub(r"<[^>]*think[^>]*>", "", s)
def text_of(content):
    if isinstance(content, str):
        return strip_think(content)
    return "\n".join(strip_think(b.get("text", "")) for b in (content or []) if isinstance(b, dict) and b.get("type") == "text")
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
pi --mode json "$P1" "$P2" "$P3" 2>/dev/null | python3 "$T/transcript.py"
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

# ── 6) 保存掩码后的 cast 源文件（重渲/改参数免重录）──
cp "$T/demo-v2.cast" "${OUT%.gif}.cast"
echo "==> cast 已保存：${OUT%.gif}.cast（改渲染参数可用 agg 直接重渲，不必重录会话）"

# ── 7) 高清 MP4（README 原片链接指向 assets/demo.mp4，经 jsDelivr 分发）
# 真高清路径：cast 先做逐字平滑合成（显示层插值：大块输出拆成 ≤12 字/40ms 子事件，模拟终端流式呈现，
# 内容零改动），再大字号+高帧率上限重渲中间 GIF → h264。注意：思考/等待间隙画面无变化，
# 平均帧率低于上限是终端实录的固有属性，对外描述只说分辨率不说 60fps。
# 降级路径（无 ffmpeg 或渲染失败）：从 12fps 预览 GIF 转码
FF="${FFMPEG:-$(command -v ffmpeg || true)}"
HQ_FONT="${HQ_FONT:-20}"; HQ_FPS="${HQ_FPS:-60}"
if [ -n "$FF" ]; then
  python3 - "$T/demo-v2.cast" "$T/demo-smooth.cast" <<'PY'
import json, sys
src, dst = sys.argv[1:3]
CHUNK, STEP = 12, 0.04
out = [open(src).readline().rstrip('\n')]
t = 0.0
for line in open(src):
    if not line.startswith('['): continue
    e = json.loads(line)
    dt = e[0] - t; t = e[0]
    if e[1] == 'o' and isinstance(e[2], str) and len(e[2]) > CHUNK:
        dt = min(dt, 1.5)
        out.append(json.dumps([round(t, 3), 'o', e[2][:CHUNK]], ensure_ascii=False)); t += dt
        rest = e[2][CHUNK:]
        for i in range(0, len(rest), CHUNK):
            t += STEP
            out.append(json.dumps([round(t, 3), 'o', rest[i:i+CHUNK]], ensure_ascii=False))
    else:
        out.append(json.dumps(e, ensure_ascii=False))
open(dst, 'w').write('\n'.join(out) + '\n')
print(f"平滑合成完成：{len(out)-1} 事件，span={t:.1f}s")
PY
  if agg --theme monokai --font-size "$HQ_FONT" --fps-cap "$HQ_FPS" --speed 1.25 --last-frame-duration 3 "$T/demo-smooth.cast" "$T/demo-hq.gif" 2>/dev/null \
     && "$FF" -y -loglevel error -i "$T/demo-hq.gif" \
          -vf "scale=${MP4_W:-1920}:${MP4_H:-1080}:force_original_aspect_ratio=decrease,pad=${MP4_W:-1920}:${MP4_H:-1080}:(ow-iw)/2:(oh-ih)/2,format=yuv420p" \
          -c:v libx264 -preset slow -crf 22 -movflags +faststart "${OUT%.gif}.mp4"; then
    echo "==> MP4 已生成（${MP4_W:-1920}x${MP4_H:-1080}，逐字平滑渲染）：${OUT%.gif}.mp4"
  else
    echo "⚠️  高清渲染失败，降级：从预览 GIF 转码"
    "$FF" -y -loglevel error -i "$OUT" -vf "scale=trunc(iw/2)*2:trunc(ih/2)*2,fps=24" \
      -c:v libx264 -preset slow -crf 24 -pix_fmt yuv420p -movflags +faststart "${OUT%.gif}.mp4" \
      && echo "==> MP4 已生成（降级 24fps）：${OUT%.gif}.mp4"
  fi
else
  echo "⚠️  未找到 ffmpeg（可设 FFMPEG=/path/to/ffmpeg 或 brew install ffmpeg），跳过 MP4——README 的「▶ 观看终端会话实录」链接需同步更新或暂时移除"
fi

ls -lh "$ROOT/assets/"
echo "==> 完成：${OUT}（真实会话实录；agent 行为随模型变化，重录内容会不同——这是特性不是缺陷）"
