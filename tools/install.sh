#!/usr/bin/env bash
# tools/install.sh —— 消费者项目白名单安装器
# 用法：bash pi-coding-harness/tools/install.sh /path/to/你的项目
# 背景：旧安装法 cp -r 全拷有两类事故——
#   ① 覆盖同名文件：消费者 README.md/LICENSE/package.json/.gitignore 直接没了；
#   ② 泄入模板私有物：assets(GIF)、CHANGELOG/.github/tools/LICENSE/README.en、
#      本仓踩坑记忆 memory.tsv（M000 检测本仓考卷结构，消费者开箱必红）。
# 本脚本只装 harness 机制文件（scripts/.pi/.harness 起步配置/USAGE/AGENTS 模板），
# 永不覆盖既有文件（cp -n + 存在性判定），.gitignore 只追加，可重复执行（幂等）。
set -eu

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TGT="${1:-}"
[ -n "$TGT" ] || { echo "用法: bash tools/install.sh /path/to/你的项目（git 仓库）"; exit 1; }
[ -d "$TGT" ] || { echo "❌ 目标目录不存在: $TGT"; exit 1; }
TGT="$(cd "$TGT" && pwd)"
[ "$TGT" != "$SRC" ] || { echo "❌ 目标不能是模板仓自身"; exit 1; }
git -C "$TGT" rev-parse --git-dir >/dev/null 2>&1 || { echo "❌ 目标不是 git 仓库（harness 的 baseline/cache/checkpoint 基于 git）"; exit 1; }

echo "== 安装 pi-coding-harness → $TGT =="

# 确定性合并复制（cp -n 在 BSD/GNU 下跳过时退出码不一致，set -e 环境不可依赖）
copy_merge() {
  local s="$1" d="$2" rel
  ( cd "$s" && find . -type f ) | while IFS= read -r rel; do
    mkdir -p "$d/$(dirname "$rel")"
    [ -e "$d/$rel" ] || cp "$s/$rel" "$d/$rel"
  done
}

# 目录类：合并复制，既有文件不动
mkdir -p "$TGT/.pi" "$TGT/scripts" "$TGT/tests" "$TGT/.harness/tasks"
copy_merge "$SRC/.pi" "$TGT/.pi"
copy_merge "$SRC/scripts" "$TGT/scripts"
[ -e "$TGT/tests/harness_test.sh" ] || cp "$SRC/tests/harness_test.sh" "$TGT/tests/"

# .harness 起步配置（消费者通用）
for f in required-files.txt forbidden.txt append-only.txt diag.tsv build-step.sh architecture.md; do
  [ -f "$TGT/.harness/$f" ] || cp "$SRC/.harness/$f" "$TGT/.harness/$f"
done
[ -f "$TGT/.harness/tasks/task-template.md" ] || cp "$SRC/.harness/tasks/task-template.md" "$TGT/.harness/tasks/"

# 文档：USAGE/docs 直装；AGENTS.md 有则并存为 AGENTS.harness.md 供人工合并（规则是你的考卷的一部分）
[ -f "$TGT/USAGE.md" ] || cp "$SRC/USAGE.md" "$TGT/USAGE.md"
mkdir -p "$TGT/docs"
[ -f "$TGT/docs/harness-design.md" ] || cp "$SRC/docs/harness-design.md" "$TGT/docs/harness-design.md"
if [ -f "$TGT/AGENTS.md" ]; then
  if cmp -s "$SRC/AGENTS.md" "$TGT/AGENTS.md"; then
    :	# 内容已是本安装器所装（首次安装产物）：不再并生 AGENTS.harness.md，否则重跑不自洽（T29 实钉）
  else
    [ -f "$TGT/AGENTS.harness.md" ] || cp "$SRC/AGENTS.md" "$TGT/AGENTS.harness.md"
    echo "  ℹ️ 已有 AGENTS.md：模板规约放至 AGENTS.harness.md，请人工合并"
  fi
else
  cp "$SRC/AGENTS.md" "$TGT/AGENTS.md"
fi

# 起步考卷：与模板自检矩阵有意不同——
#   消费者 README.md 不扫（模板残留检查针对模板文档）；harness-test 注释（套件断言模板资产，
#   裁剪后再启用）；syntax-ts 只扫 harness-*.ts（不拿消费者自加扩展的开箱红）；
#   memory 从空开始（本仓 9 条坑是本仓历史，消费者的坑由"记坑"自己长出来）。
if [ ! -f "$TGT/.harness/checks.tsv" ]; then
  printf '%s\n' \
'# 验证矩阵 —— 每行：检查名<TAB>验证命令[<TAB>mode]（退出码 0 = 通过）' \
'# mode: 缺省=exit0 过；silent=退出0且无输出才过（治恒0假绿）；cache=确定性检查按指纹复用 PASS。' \
'# 顺序纪律（失败暴露速度排序）：毫秒级快检查在前、慢检查垫底；改行序前先 VERIFY_TIMING=1 量化。' \
'# 本文件是你的考卷：按禁区纪律，增删改须经你确认。空矩阵 verify 直接 exit 1（防空转）。' \
'' \
'# ── harness 自检（保障这套机制自身完好，建议保留）──' \
'syntax-bash	sh -c '"'"'for f in scripts/*.sh tests/*.sh; do bash -n "$f" || exit 1; done'"'"'	silent' \
'skill-dir-layout	sh -c '"'"'test -z "$(ls .pi/skills/*.md 2>/dev/null)"'"'"'	silent' \
'skill-has-skillmd	sh -c '"'"'for d in .pi/skills/*/; do [ -f "$d/SKILL.md" ] || { echo "缺 $d/SKILL.md"; exit 1; }; done'"'"'	silent' \
'agents-nonempty	sh -c '"'"'for f in .pi/agents/*.md; do [ -s "$f" ] || { echo "空文件 $f"; exit 1; }; done'"'"'	silent' \
'extensions-present	sh -c '"'"'for f in .pi/extensions/harness-status.ts .pi/extensions/harness-guard.ts .pi/extensions/harness-stop.ts .pi/extensions/harness-diag.ts .pi/extensions/harness-checkpoint.ts; do [ -s "$f" ] || { echo "缺 $f"; exit 1; }; done'"'"'	silent' \
'syntax-ts	sh -c '"'"'for f in .pi/extensions/harness-*.ts; do bash scripts/diag.sh "$f" || exit 1; done'"'"'	silent' \
'lang-neutral	sh -c '"'"'! grep -iE "cargo|npm |npx|pytest|go test|mvn|gradle" scripts/*.sh'"'"'	silent' \
'' \
'# ── 流程卫生（harness 自带副作用防线）：任务编号不出任务文档域，见 architecture.md §5.3 ──' \
'# 注册表=任务标题首 token 编号（裸 P0–P3 内置跳过）；无任务文档/注册表空=静默过；撞名进 .harness/taskid-allow.txt 豁免（裸 ID=全域；ID+TAB+路径前缀=仅历史文件）' \
'task-id-leak	bash scripts/taskid-leak.sh	silent' \
'' \
'# ── 按项目启用（取消注释并按你的栈改写；空命令=直接 FAIL）──' \
'# go-test	go test ./...' \
'# lint	npm run lint' \
'# fmt	gofmt -l .	silent' \
'# harness-test	bash tests/harness_test.sh	cache   # 套件断言含模板资产，裁剪后启用' \
> "$TGT/.harness/checks.tsv"
fi
[ -f "$TGT/.harness/memory.tsv" ] || : > "$TGT/.harness/memory.tsv"

# .gitignore：只追加缺失行，既有内容一字不动（幂等）
[ -f "$TGT/.gitignore" ] || : > "$TGT/.gitignore"
grep -qxF '# pi-coding-harness runtime' "$TGT/.gitignore" || echo '# pi-coding-harness runtime' >> "$TGT/.gitignore"
for line in '.harness/baseline/' '.harness/verify-cache*' '.harness/checkpoints/'; do
  grep -qxF "$line" "$TGT/.gitignore" || echo "$line" >> "$TGT/.gitignore"
done

echo "  ✅ 机制就位：scripts/ .pi/ .harness/（起步考卷+空记忆）tests/ USAGE.md docs/"
echo "  ⏭️ 下一步：重启 pi 会话 → 对它说\"读我项目的技术栈和测试命令，把 .harness/checks.tsv 考卷填好\""
echo "     → 对 pi 说\"跑一下 harness 自测\"（bash tests/harness_test.sh）"
