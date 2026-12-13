#!/usr/bin/env bash
# harness hygiene —— 流程坐标增量卫生闸（architecture.md §5.3 的未机械覆盖带：非任务编号的
# 决策号/评审对话号/任务域指针渗入新增注释）
#
# 判据（自查问句，§5.3）：删掉编号这条注释还剩什么？注释必须自包含领域语言，追溯放
#   commit message / 任务文档 / CHANGELOG（记录域，不在扫描面）。
# 口径：只扫**本次变更新增行**（git diff vs HEAD 的 + 行；未跟踪新文件全量），存量债不误伤——
#   存量清理走后续票，清完后本闸天然升级为全域有效。
# 扫描域：由 `.harness/hygiene.tsv` 声明（行格式 目录<TAB>PAT(ERE，空=继承链 `*` 行>引擎内置)<TAB>说明；
#   行首 # 与空行忽略；目录前缀匹配含子目录；`.` 或 `./` 声明=仓根顶层文件域（非递归：git 路径无 ./ 前缀，
#   普通目录前缀匹不到仓根文件，故单列语义；仓根记录域 CHANGELOG* 按头注判据不入扫描面）；文件命中多行取行序第一个匹配行的词表；
#   PAT 非空 = 按域完全覆写（用于剔除领域义误触词）；`*` 特殊行=全局默认词表，不是域）。
#   文件缺失或无有效域行 → 回退内置默认域（scripts/ tests/ tools/ .pi/extensions/），行为与
#   历史硬编码逐字一致——已装机消费仓零破坏是配置面成立的前提。
#   本文件属配置面（禁区 3 六件之一，confgate 对账）。声明行配置错误（目录不存在/整行无 TAB/非法 ERE）
#   报 E_HYGIENE_CONFIG 退出码 2（fail-visible，区别于违例拦截的 1）——静默零命中=typo 调瞎闸门；
#   内置回退域不做目录存在性检查（消费仓普遍缺 tools/.pi 子项，检查即开箱假红）。
# 未跟踪全量面仅模板仓自身启用（package.json name 判定）：安装器/测试沙箱拷出的机构副本
#   未 commit 前会整批落进未跟踪域——那不是本批新增，扫了必撞存量债（消费者沙箱假红实锤）。
#   边界：消费者仓的新建文件不在未跟踪面（tracked 文件 diff 面照常守），依赖本仓纪律 + 评审轴。
# 豁免：行含 `hygiene-ignore` 标记的行跳过（钉这些形态的测试必须能写出违例样本，属测试资产）。
# 已知边界：高置信字面形态才报（语义化转述如"评审结论是…"不判）——治无意渗漏，不防刻意绕路。
# --full：扫域内全部行（存量清零后由测试钉升级为全局有效；非 git 也可跑），扫描域与增量同源。
# 非 git 仓 / 无变更 → 静默 exit 0（silent 口径：输出即失败）。
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

PAT='评审[[:space:]]*P[0-9]|审批裁决|裁决格|见规格|规格 [A-Z]{1,2}[0-9]|验收 [A-Z]{1,2}[0-9]|回灌'
HYGIENE_TSV='.harness/hygiene.tsv'
DEFAULT_DOMAINS=$'scripts/\t\ntests/\t\ntools/\t\n.pi/extensions/\t'
SELF="scripts/hygiene.sh"

# DOM_ROWS：生效扫描域，每行 "目录/<TAB>PAT"（PAT 空 = 继承链：`*` 行 > 引擎内置）
# STAR_PAT：`*` 行词表——词表所有权下放：加话术形=改配置走 HC 不发版；对内置为完全覆写
# 非叠加（剔除语义全域成立）；无 `*` 行时链尾回退引擎内置；它不是域，不参与目录匹配。
DOM_ROWS=""
STAR_PAT=""
TSV_ACTIVE=""
if [ -f "$HYGIENE_TSV" ]; then
  TSV_ACTIVE=1
  STAR_PAT=$(awk -F'\t' '{
    d=$1; gsub(/\r/, "", d); gsub(/^[ \t]+|[ \t]+$/, "", d)
    if (d != "*") next
    p=$2; gsub(/\r/, "", p); gsub(/^[ \t]+|[ \t]+$/, "", p)
    print p; exit
  }' "$HYGIENE_TSV" 2>/dev/null)
  DOM_ROWS=$(awk -F'\t' '{
    d=$1; p=$2
    gsub(/\r/, "", d); gsub(/\r/, "", p)                       # CRLF 行尾归一（否则域/词表静默失效）
    gsub(/^[ \t]+|[ \t]+$/, "", d); gsub(/^[ \t]+|[ \t]+$/, "", p)
    if (d == "" || d ~ /^#/) next
    if (d == "*") next
    sub(/^\.\//, "", d)                                          # "./src/" 前缀归一（相对仓根匹配）
    if (d == "") d = "."                                          # "./" 归一为仓根顶层域（否则成死域：前缀永匹不中，fail-visible 也只报缺目录不报零命中）
    gsub(/\/+$/, "", d)                                          # 多重尾斜杠归一
    printf "%s\t%s\n", d "/", p
  }' "$HYGIENE_TSV" 2>/dev/null)
fi
BASE_PAT="$PAT"
[ -n "$STAR_PAT" ] && BASE_PAT="$STAR_PAT"

# 配置面校验（fail-visible，E_HYGIENE_CONFIG，退出码 2 区别于违例拦截的 1）——只判用户显式声明行：
# 内置回退域不做目录存在性检查（消费仓普遍无 tools/.pi/extensions，检查即开箱假红）。
# 无 TAB 分列行（首列会漂成拼了说明的死域）、声明目录不存在、非法 ERE 三类一次报全——
# 静默零命中=闸门被 typo 调瞎，与禁区 3 同题；deliver 按码分支文案防误导排查方向。
cfg_err=""
if [ -n "$TSV_ACTIVE" ]; then
  while IFS= read -r ln; do
    t="$ln"
    t="${t#"${t%%[![:space:]]*}"}"; t="${t%"${t##*[![:space:]]}"}"   # 首尾空白含 \r 归一（与 awk 口径一致）
    [ -n "$t" ] || continue
    case "$t" in \#*) continue ;; esac
    case "$t" in *$'\t'*) : ;; *) cfg_err="$cfg_err$HYGIENE_TSV: E_HYGIENE_CONFIG: 整行无 TAB 分列: $t
" ;; esac
  done < "$HYGIENE_TSV"
  while IFS=$'\t' read -r d p; do
    [ -n "$d" ] || continue
    dd="${d%/}"
    [ -d "$dd" ] || cfg_err="$cfg_err$HYGIENE_TSV: E_HYGIENE_CONFIG: 声明目录不存在: $dd
"
    [ -n "$p" ] || continue
    grep -E -- "$p" /dev/null >/dev/null 2>&1 || [ $? -ne 2 ] || cfg_err="$cfg_err$HYGIENE_TSV: E_HYGIENE_CONFIG: 非法 ERE（域 ${dd}）: $p
"
  done <<< "$DOM_ROWS"
  if [ -n "$STAR_PAT" ]; then
    grep -E -- "$STAR_PAT" /dev/null >/dev/null 2>&1 || [ $? -ne 2 ] || cfg_err="$cfg_err$HYGIENE_TSV: E_HYGIENE_CONFIG: 非法 ERE（星号行）: $STAR_PAT
"
  fi
  if [ -n "$cfg_err" ]; then
    printf '%s' "$cfg_err"
    exit 2
  fi
fi
[ -n "$DOM_ROWS" ] || DOM_ROWS="$DEFAULT_DOMAINS"

pat_for() { # $1=文件路径 → 输出该文件的 ERE（不在任何扫描域则无输出）；"./"=仓根顶层域（非递归，匹无目录分隔符的顶层文件）
  local d p f
  f="${1#./}"
  while IFS=$'\t' read -r d p; do
    [ -n "$d" ] || continue
    if [ "$d" = "./" ]; then
      # 记录域不入扫描面（本文件头判据）：仓根顶层唯一记录件 CHANGELOG* 豁免，否则仓根域把追溯记录当渗漏
      case "$f" in */*|CHANGELOG*) continue ;; esac
    else
      case "$f" in "$d"*) : ;; *) continue ;; esac
    fi
    if [ -n "$p" ]; then printf '%s' "$p"; else printf '%s' "$BASE_PAT"; fi; return 0
  done <<< "$DOM_ROWS"
}

added_lines() { # 输出 "file:line" 形态的候选新增行（按所属域词表过滤）
  git rev-parse --verify HEAD >/dev/null 2>&1 || return 0   # 无 HEAD（初始提交前）：tracked 域无从 diff，跳过
  git diff HEAD --name-only --diff-filter=ACMR 2>/dev/null | while IFS= read -r f; do
    [ "$f" = "$SELF" ] && continue   # 自排除两平面同口径：本脚本合法携带词表字面量，改 PAT 行不得自噬
    p="$(pat_for "$f")"
    [ -n "$p" ] || continue
    git diff HEAD -U0 -- "$f" 2>/dev/null | grep '^+' | grep -v '^+++' | sed "s|^|$f:|" | grep -E -- "$p" || true
  done
  is_template_repo() { grep -q '"name": *"pi-coding-harness"' package.json 2>/dev/null; }
  is_template_repo || return 0
  git ls-files --others --exclude-standard | while IFS= read -r f; do
    [ "$f" = "$SELF" ] && continue   # 自排除：本脚本携带形态字面量（taskid-leak 防自噬同款）
    p="$(pat_for "$f")"
    [ -n "$p" ] || continue
    grep -nE -- "$p" "$f" 2>/dev/null | sed "s|^|$f:|" || true
  done
}

if [ "${1:-}" = "--full" ]; then   # 全域模式：存量清零后升级用——扫声明域内所有文件全部行（非仅本批新增）
  # 域→词表解析单源 pat_for（与增量同源，重叠域 first-match-wins 语义一致）；文件集去重防双扫
  bad=$( {
    while IFS=$'\t' read -r d _p; do
      [ -n "$d" ] || continue
      dd="${d%/}"
      if [ "$dd" = "." ]; then
        find . -maxdepth 1 -type f 2>/dev/null   # 仓根顶层域与增量面同语义：非递归
      else
        [ -d "$dd" ] && find "$dd" -type f 2>/dev/null
      fi
    done <<< "$DOM_ROWS" | sort -u | grep -vxF "$SELF" | while IFS= read -r f; do
      f="${f#./}"   # find . 输出带 ./ 前缀，归一后与增量面 file:line 标签同形
      p="$(pat_for "$f")"
      [ -n "$p" ] || continue
      grep -nE -- "$p" "$f" 2>/dev/null | sed "s|^|$f:|"
    done
  } | grep -v 'hygiene-ignore' || true )
else
  bad=$(added_lines | { grep -v 'hygiene-ignore' || true; })
fi
if [ -n "$bad" ]; then
  printf '%s\n' "$bad"
  exit 1
fi
exit 0
