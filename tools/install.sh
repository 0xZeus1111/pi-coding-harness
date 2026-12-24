#!/usr/bin/env bash
# tools/install.sh —— 消费者项目白名单安装器
# 用法：bash pi-coding-harness/tools/install.sh /path/to/你的项目
# 背景：旧安装法 cp -r 全拷有两类事故——
#   ① 覆盖同名文件：消费者 README.md/LICENSE/package.json/.gitignore 直接没了；
#   ② 泄入模板私有物：assets(GIF)、CHANGELOG/.github/tools/LICENSE/README.en、
#      本仓踩坑记忆 memory.tsv（M000 检测本仓考卷结构，消费者开箱必红）。
# 本脚本只装 harness 机制文件（scripts/.pi/.harness 起步配置/USAGE/AGENTS 模板）：
#   首次安装：白名单合拷，既有文件一律不动；生成装机标记 .harness/harness.lock
#     （版本 + 逐引擎文件指纹），标记应随仓提交。
#   重跑升级（目标已有标记，自动检测）：引擎文件三态判定——缺失→装；指纹与标记一致
#     （可证明未改）→同步覆盖；改过→不覆盖，新版落 .harness/merge/<路径>.new 对照并点名。
#     （tests/harness_test.sh 例外：引擎验收件、消费者无正当改动面，升级一律强制同步不落对照副本，
#     本地不一致时输出可见提示；旧版依赖消费者 git 历史找回）。
#     用户文件（考卷/规约/AGENTS/.gitignore）维持永不覆盖语义。机制域脏→E_DIRTY_TREE 中止；
#     标记损坏→E_LOCK_MALFORMED 拒升（不猜基线）；安装器版本低于已装版本→E_DOWNGRADE 拒降；
#     版本相同且非采纳态→已是最新，零改动。
#   存量装机（无标记）：保守采纳——本轮不覆盖既有引擎文件，仅以现文件指纹建基线
#     （adopted: 1）；下次重跑起未改文件即自动同步。
# 背景：旧安装法 cp -r 全拷有两类事故——覆盖用户同名文件 / 泄入模板私有物。
set -eu

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TGT="${1:-}"
[ -n "$TGT" ] || { echo "用法: bash tools/install.sh /path/to/你的项目（git 仓库）"; exit 1; }
[ -d "$TGT" ] || { echo "❌ 目标目录不存在: ${TGT}（E_NO_TARGET）" >&2; exit 1; }
TGT="$(cd "$TGT" && pwd)"
[ "$TGT" != "$SRC" ] || { echo "❌ 目标不能是模板仓自身"; exit 1; }
git -C "$TGT" rev-parse --git-dir >/dev/null 2>&1 || { echo "❌ 目标不是 git 仓库（harness 的 baseline/cache/checkpoint 基于 git）"; exit 1; }

echo "== 安装 pi-coding-harness → $TGT =="

# ── 升级面基础设施：引擎/用户二分 + 装机标记 ──
# 引擎域 = 机制本体（升级可同步）；其余一律用户域（永不覆盖，只补缺）
engine_files() {
  (
    cd "$SRC"
    [ -d scripts ] && find scripts -type f -name '*.sh'
    [ -d .pi/extensions ] && find .pi/extensions -type f -name 'harness-*.ts'
    [ -d .pi/skills ] && find .pi/skills -type f -not -name '.*'
    [ -d .pi/agents ] && find .pi/agents -type f -not -name '.*'
    for f in .harness/tasks/task-template.md USAGE.md docs/harness-design.md tests/harness_test.sh; do
      [ -f "$f" ] && echo "$f"
    done
  ) | sort
}
fhash() { cksum "$1" | awk '{print $1"_"$2}'; }
ver_le() { [ "$1" = "$2" ] || [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -1)" = "$1" ]; }
# 合法语义版本形（两端共用：发布物版本与标记声明版本）
ver_ok() { case "$1" in [0-9]*.[0-9]*.[0-9]*) return 0 ;; *) return 1 ;; esac; }
LOCK="$TGT/.harness/harness.lock"
PKG_VER="$(sed -nE 's/^[[:space:]]*"version": *"([^"]+)".*/\1/p' "$SRC/package.json" 2>/dev/null | head -1)"
if ! ver_ok "$PKG_VER"; then
  # 发布物残缺面：版本单源不可得时禁止写残缺基线进消费者仓
  echo "❌ 发布包 version 缺失或非语义版本形（E_ENTRY_FILES_MISSING）——拒绝安装" >&2
  exit 1
fi

MODE=fresh
if [ -f "$TGT/scripts/verify.sh" ]; then MODE=adopt; fi
LOCK_VER=""
ADOPTED=0
if [ -f "$LOCK" ]; then
  MODE=upgrade
  LOCK_VER="$(sed -nE 's/^harness-version: (.*)$/\1/p' "$LOCK" | head -1)"
  if [ -z "$LOCK_VER" ]; then
    # 基线不可信时禁止猜：拒绝升级而非重建标记（fail-visible）
    echo "❌ 装机标记损坏（缺 harness-version 行，E_LOCK_MALFORMED）——拒绝升级；请人工核对该仓引擎文件来源后修复或删除 $LOCK 重试" >&2
    exit 1
  fi
  if ! ver_ok "$LOCK_VER"; then
    echo "❌ 装机标记版本值非法（${LOCK_VER}，E_LOCK_MALFORMED）——拒绝升级，同理解：不猜基线" >&2
    exit 1
  fi
  # 降级设防：旧版安装器（如 npx 本地缓存命中）拿旧包覆盖新装机 = 闸门静默倒退，拒之
  if ver_le "$PKG_VER" "$LOCK_VER" && [ "$LOCK_VER" != "$PKG_VER" ]; then
    echo "❌ 已装版本 ${LOCK_VER} 高于本安装器版本 ${PKG_VER}（E_DOWNGRADE）——拒绝降级同步；若因包管理器缓存命中旧版，请用带版本钉的升级命令（见 README）" >&2
    exit 1
  fi
  if grep -q '^adopted: 1$' "$LOCK"; then ADOPTED=1; fi
fi

# 断点提示：只打印 (LOCK_VER, PKG_VER] 区间的编号节（Unreleased 属未来版本，不刷屏）；
# 区间内无编号节时打印兜底句——空标题不刷屏，但"无条目"必须可见，禁止误读为"无行为变化"
print_breakpoints() {
  local cl="$SRC/CHANGELOG.md" ln hdr v found=0
  [ -f "$cl" ] || return 0
  echo ""
  echo "📋 行为断点（$LOCK_VER → ${PKG_VER}，摘自 CHANGELOG.md）："
  while IFS=: read -r ln hdr; do
    v="$(printf '%s' "$hdr" | sed -E 's/^## ([0-9]+\.[0-9]+\.[0-9]+).*/\1/')"
    case "$v" in ''|*[!0-9.]*) continue ;; esac
    if [ "$v" != "$LOCK_VER" ] && ver_le "$LOCK_VER" "$v" && ver_le "$v" "$PKG_VER"; then
      found=1
      awk -v s="$ln" 'NR>=s{ if (NR>s && /^## /) exit; print }' "$cl"
    fi
  done < <(grep -nE '^## [0-9]+\.' "$cl")
  if [ "$found" = 0 ]; then
    echo "  （区间内无编号断点节——请通读 CHANGELOG.md 确认无遗漏迁移注意）"
  fi
}

# 升级同步：引擎文件三态判定（缺失→装 / 指纹一致→覆盖 / 不符或无基线→对照副本；
# tests/harness_test.sh 例外强制同步不落对照，见循环内注释）
# 对照副本统一落 .harness/merge/ 目录（镜像原路径）：与主文件判定域分离，残留强制可见可清
SYNC_N=0; NEW_N=0; KEEP_N=0; MERGE_LIST=""
# 验收套件强制同步单源（跨版本与同版缺条目两形态共用）：
#   与装机基线指纹一致（可证明未改）→静默同步计数；改过→可见提示后覆盖；与新版一致→不动。
#   未提交改动销毁防护：跨版本形态由 E_DIRTY_TREE 前置中止；同版形态无全量脏判（维持幂等），
#   此处按该文件收窄脏判跳过覆盖（harness 不代做 commit/stash）
suite_sync() {
  local rel="$1" lh silent
  silent=0
  lh="$(awk -v p="$rel" '$1==p{print $2; exit}' "$LOCK")"
  if [ -n "$lh" ] && [ "$(fhash "$TGT/$rel")" = "$lh" ]; then silent=1; fi
  cmp -s "$SRC/$rel" "$TGT/$rel" && return 0
  if [ "$silent" = 0 ] && [ -n "$(git -C "$TGT" status --porcelain -- "$rel" 2>/dev/null)" ]; then
    echo "  ⚠️ $rel 存在未提交改动：跳过本次覆盖（harness 不代做 commit/stash；提交后重跑即同步）"
    return 1
  fi
  if [ "$silent" = 0 ]; then
    echo "  ⟳ $rel 随引擎强制覆盖（本地版与上轮基线不一致；旧版见 git 历史找回）"
  fi
  cp "$SRC/$rel" "$TGT/$rel"
  if [ "$silent" = 1 ]; then SYNC_N=$((SYNC_N+1)); fi
  return 0
}
engine_sync() {
  local rel lh
  while IFS= read -r rel; do
    if [ ! -e "$TGT/$rel" ]; then
      mkdir -p "$TGT/$(dirname "$rel")"
      cp "$SRC/$rel" "$TGT/$rel"
      NEW_N=$((NEW_N+1)); continue
    fi
    if [ "$rel" = tests/harness_test.sh ]; then
      # 验收套件＝引擎的验收件（项目自有测试另文件存放，模板专属格在消费者仓自跳过），
      # 消费者无正当改动面：一律强制同步不落对照副本——消除"改过/无基线→每轮人工采纳"的持续摩擦；
      # 已提交旧版在消费者 git 历史可回溯（不留副本，经人工裁决）
      suite_sync "$rel" || :; continue
    fi
    lh="$(awk -v p="$rel" '$1==p{print $2; exit}' "$LOCK")"
    if [ -n "$lh" ] && [ "$(fhash "$TGT/$rel")" = "$lh" ]; then
      cp "$SRC/$rel" "$TGT/$rel"
      SYNC_N=$((SYNC_N+1))
    else
      # 可证明改过，或无基线指纹可对照——两者都进对照路径，禁止静默覆盖
      mkdir -p "$TGT/.harness/merge/$(dirname "$rel")"
      cp "$SRC/$rel" "$TGT/.harness/merge/$rel.new"
      KEEP_N=$((KEEP_N+1)); MERGE_LIST="$MERGE_LIST$rel"$'\n'
    fi
  done < <(engine_files)
}

if [ "$MODE" = upgrade ] && { [ "$LOCK_VER" != "$PKG_VER" ] || [ "$ADOPTED" = 1 ]; }; then
  # 工作区硬判：机制域任何未提交变更（含未跟踪新增与上轮对照副本）= 中止，不自动 commit/stash，不留半升级
  if [ -n "$(git -C "$TGT" status --porcelain -- scripts .pi USAGE.md docs/harness-design.md .harness/tasks/task-template.md tests/harness_test.sh .harness/harness.lock .harness/merge)" ]; then
    echo "❌ 机制文件域存在未提交变更（E_DIRTY_TREE）——升级中止。请先自行提交/暂存这些路径后重跑（harness 不代做 commit/stash）" >&2
    exit 1
  fi
  if [ "$LOCK_VER" != "$PKG_VER" ]; then print_breakpoints; fi
  if [ "$ADOPTED" = 1 ]; then
    echo "  ↻ 采纳基线首轮同步（上轮保守采纳建立指纹基线，本轮消费；行为断点见 CHANGELOG 全文）"
  fi
  engine_sync
  echo "  ⇧ 同步 ${SYNC_N} 个未改引擎文件 · ↧ 补装 ${NEW_N} 个缺失文件"
  if [ "$KEEP_N" -gt 0 ]; then
    echo "  ⚠️ ${KEEP_N} 个引擎文件已被改动或无基线，未覆盖，新版落对照副本："
    while IFS= read -r rel; do
      [ -n "$rel" ] || continue
      echo "     - $rel → .harness/merge/${rel}.new（人工合并后删除副本）"
    done <<EOF
$MERGE_LIST
EOF
  fi
fi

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

# 独立评审层依赖声明：.pi/settings.json 属用户域（目标仓常已有自己的模型配置），
# copy_merge 对既有文件不动 → 此处幂等合入 packages 声明。只在缺 pi-subagents 条目时
# 追加（含 @gotgenes 同名作用域，尊重用户自钉）；已有条目与模板钉版不一致时只提示 E_PIN_MISMATCH
# 不改写；解析失败不重写只点名（fail-visible，人工裁决）。node 由安装入口（npx/pi）保证存在，缺失只降级为手动提示。
ensure_subagent_decl() {
  local sf="$TGT/.pi/settings.json" pin out
  pin="$(sed -nE 's/.*"(npm:pi-subagents@[^"]*)".*/\1/p' "$SRC/.pi/settings.json" 2>/dev/null | head -1)"
  [ -n "$pin" ] || { echo "  ⚠️ 模板 .pi/settings.json 缺 pi-subagents 声明（E_TEMPLATE_MISSING）——评审层不会自动安装，请检查发布包完整性" >&2; return 0; }
  if [ ! -e "$sf" ]; then
    # copy_merge 对模板存在的情况已补全；此分支为兜底（异常形态：如模板后续被改名而旧装机标记未刷新）
    cp "$SRC/.pi/settings.json" "$sf"
    echo "  ⇧ 首写 .pi/settings.json（含 ${pin} 声明，pi 信任项目后自动安装）"
    return 0
  fi
  if ! command -v node >/dev/null 2>&1; then
    echo "  ⚠️ 未找到 node（E_NO_NODE）——请手动把 \"${pin}\" 加入 .pi/settings.json 的 packages[]"
    return 0
  fi
  out="$(MERGE_SF="$sf" MERGE_PIN="$pin" node --input-type=commonjs -e '
const fs = require("fs");
const sf = process.env.MERGE_SF, pin = process.env.MERGE_PIN;
let d;
try { d = JSON.parse(fs.readFileSync(sf, "utf8")); } catch { console.log("malformed"); process.exit(1); }
if (!d || typeof d !== "object" || Array.isArray(d)) { console.log("malformed"); process.exit(1); }
if (d.packages === undefined) d.packages = [pin];
else if (!Array.isArray(d.packages)) { console.log("malformed"); process.exit(1); }
else {
const hit = d.packages.find((p) => typeof p === "string" && /(^|\/)pi-subagents(@|$)/.test(p.replace(/^npm:/, "")));
if (hit !== undefined) { console.log(hit === pin ? "declared" : "mismatch:" + hit); process.exit(0); }
d.packages.push(pin);
}
fs.writeFileSync(sf, JSON.stringify(d, null, 2) + "\n");
console.log("added");
' 2>/dev/null)" || out="malformed"
  case "$out" in
    declared) : ;;
    mismatch:*) echo "  ⚠️ .pi/settings.json 已有「${out#mismatch:}」与模板钉版 ${pin} 不一致（E_PIN_MISMATCH）——尊重你的声明不自动升级；如需随模板请手动改为 \"${pin}\"" ;;
    added) echo "  ⇧ 已把 ${pin} 合入既有 .pi/settings.json 的 packages[]（评审层依赖，请随装机标记一并提交）" ;;
    *) echo "  ⚠️ .pi/settings.json 解析失败或结构非法（E_SETTINGS_MALFORMED）——未改写；需为严格 JSON（注释/尾逗号不收），处理后把 \"${pin}\" 手动加入 packages[]" >&2 ;;
  esac
}
ensure_subagent_decl
copy_merge "$SRC/scripts" "$TGT/scripts"
# 验收套件属引擎域（升级随引擎强制同步，消除新引擎+旧套件代差与每轮人工采纳）：首装经此行直装；
# 升级由 engine_sync 与同版补登路径强制覆盖不落对照；tests/ 其余文件仍用户域不动
[ -e "$TGT/tests/harness_test.sh" ] || cp "$SRC/tests/harness_test.sh" "$TGT/tests/"

# .harness 起步配置（消费者通用）
# hygiene.tsv 例外：模板仓启用面（星号行外的域行，含仓根顶层域）属本仓自配，直拷会让
# 缺目录的消费仓开箱即 E_HYGIENE_CONFIG 假红（T41 钉：分发件不得含启用域行）——
# 只透传注释/空行/星号行，域行剥除；用户版不覆盖既有纪律不变。
for f in required-files.txt forbidden.txt append-only.txt diag.tsv build-step.sh architecture.md; do
  [ -f "$TGT/.harness/$f" ] || cp "$SRC/.harness/$f" "$TGT/.harness/$f"
done
[ -f "$TGT/.harness/hygiene.tsv" ] || { mkdir -p "$TGT/.harness"; grep -E '^[[:space:]]*(#|$|\*)' "$SRC/.harness/hygiene.tsv" > "$TGT/.harness/hygiene.tsv" || true; }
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
#   消费者 README.md 不扫（模板残留检查针对模板文档）；harness-test 默认启用（套件模板专属格
#   自跳过，消费者仓可直接全绿；项目自有测试写 tests/<项目>_test.sh，引擎同步永不触碰）；
#   syntax-ts 只扫 harness-*.ts（不拿消费者自加扩展的开箱红）；
#   memory 从空开始（本仓坑是本仓历史，消费者的坑由"记坑"自己长出来）。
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
'# harness-test：默认启用——套件随引擎同步，模板专属格在消费者仓自跳过；项目自有测试另写 tests/*.sh' \
'# 第四列 scope=套件输入面（域外改动/提交不重跑套件，如只改 README）；目录条目缺失会 fatal E_SCOPE_PATHS_INVALID，目录被删/改名后需同步改本行；嫌长可整段删第四列退回全局指纹旧语义（慢但零声明负担）' \
'harness-test	bash tests/harness_test.sh	cache	scripts/ tests/ docs/ .pi/ package.json AGENTS.md USAGE.md CHANGELOG.md .gitignore .harness/checks.tsv .harness/hygiene.tsv .harness/memory.tsv' \
> "$TGT/.harness/checks.tsv"
fi
[ -f "$TGT/.harness/memory.tsv" ] || : > "$TGT/.harness/memory.tsv"

# .gitignore：只追加缺失行，既有内容一字不动（幂等）
[ -f "$TGT/.gitignore" ] || : > "$TGT/.gitignore"
grep -qxF '# pi-coding-harness runtime' "$TGT/.gitignore" || echo '# pi-coding-harness runtime' >> "$TGT/.gitignore"
for line in '.harness/baseline/' '.harness/verify-cache*' '.harness/checkpoints/' '.harness/gate-log.tsv' '.pi/npm/'; do
  grep -qxF "$line" "$TGT/.gitignore" || echo "$line" >> "$TGT/.gitignore"
done

# 装机标记：fresh/upgrade 记录模板侧指纹；adopt 记录目标侧现有指纹（保守采纳基线）
write_lock() {
  local source="$1" rel
  {
    echo '# pi-coding-harness 装机标记 —— 安装器自动生成/更新，请勿手改（升级判定基线；建议随仓提交）'
    echo "harness-version: $PKG_VER"
    if [ "$source" = adopt ]; then echo 'adopted: 1'; fi
    while IFS= read -r rel; do
      if [ "$source" = adopt ] && [ -e "$TGT/$rel" ]; then
        printf '%s\t%s\n' "$rel" "$(fhash "$TGT/$rel")"
      else
        printf '%s\t%s\n' "$rel" "$(fhash "$SRC/$rel")"
      fi
    done < <(engine_files)
  } > "$LOCK"
}
case "$MODE" in
  upgrade)
    if [ "$LOCK_VER" != "$PKG_VER" ] || [ "$ADOPTED" = 1 ]; then
      write_lock template
      echo "  ✅ 升级完成：$LOCK_VER → ${PKG_VER}（装机标记已刷新）"
    else
      # 同版本且非采纳态：缺失文件由白名单合拷补齐；标记缺条目时——目标已有该文件的
      # 按"无基线"投对照副本（禁止静默记基线虚报补装），其余重算全量指纹基线；都无则零改动（幂等）
      added=0; nomig=""
      while IFS= read -r rel; do
        if ! awk -v p="$rel" '$1==p{f=1} END{exit !f}' "$LOCK"; then
          added=1
          if [ -e "$TGT/$rel" ]; then
            if [ "$rel" = tests/harness_test.sh ]; then
              # 同强制同步口径（单源）：缺基线条目（旧标记形态）可见提示后覆盖补登，不再每轮投对照；
              # 未提交改动则跳过覆盖（该形态无全量脏判前置，销毁防护在此收窄到该文件）
              suite_sync "$rel" || :
            else
              mkdir -p "$TGT/.harness/merge/$(dirname "$rel")"
              cp "$SRC/$rel" "$TGT/.harness/merge/$rel.new"
              nomig="$nomig $rel"
            fi
          fi
        fi
      done < <(engine_files)
      if [ "$added" = 1 ]; then
        write_lock template
        echo "  ℹ️ 已是最新（${PKG_VER}）：已补装缺失文件/为标记缺条目文件投递对照副本，并重算指纹基线"
        if [ -n "$nomig" ]; then
          echo "     - 无基线条目（旧标记形态）：$nomig → .harness/merge/ 对照副本"
        fi
      else
        echo "  ✅ 已是最新（${PKG_VER}）：未做任何改动（重跑幂等；如需重建标记请删除 $LOCK 后重跑）"
      fi
    fi
    ;;
  adopt)
    write_lock adopt
    ADOPT_N=$(engine_files | wc -l | tr -d ' ')
    echo "  ℹ️ 存量装机（无标记）：本轮保守采纳——既有引擎文件未覆盖（无基线可证未改），已按现文件指纹登记 ${ADOPT_N} 个基线；请提交装机标记后再次重跑，起未改文件自动同步"
    ;;
  *)
    write_lock template
    ;;
esac

echo "  ✅ 机制就位：scripts/ .pi/ .harness/（起步考卷+空记忆+装机标记）tests/ USAGE.md docs/"
echo "  ⏭️ 下一步：重启 pi 会话 → 对它说\"读我项目的技术栈和测试命令，把 .harness/checks.tsv 考卷填好\""
echo "     → 对 pi 说\"跑一下 harness 自测\"（bash tests/harness_test.sh）"
