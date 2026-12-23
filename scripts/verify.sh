#!/usr/bin/env bash
# harness verify —— 确定性交付闸门（阶段 2 的 Scripts 层）
#
# 读三个来源的检查项，逐一串行执行（行序 = 失败暴露速度序：快检查在前、慢检查垫底，
# 见 .harness/checks.tsv 顺序纪律注释），退出码硬判：
#   1. .harness/required-files.txt  必选文件/目录（E2E 强制先写用例）
#   2. .harness/checks.tsv          验证矩阵（每行：检查名<TAB>命令[<TAB>mode[<TAB>scope]]）
#   3. .harness/memory.tsv          踩坑记忆的 Detection 命令（阶段 3 自动防复发）
#
# 用法：
#   bash scripts/verify.sh           正常输出 + 退出码（0=全绿可交付 / 1=阻塞）
#   bash scripts/verify.sh --fast    快档：跳过 checks.tsv 第五列声明为 slow 的项（供回合结束自动校验；
#     被跳项在汇总行点名——不得静默丢条目，对账恒等式仍成立。快档绿≠全量绿：慢检查由无参全量/deliver 兜底，
#     两套结论不互用（缓存档位见 scripts/verify-cache.sh）；无慢声明的仓快档=全量逐字节一致（零破坏）
#   bash scripts/verify.sh --quiet   静默（供扩展调用：全静默，只留退出码）
#   bash scripts/verify.sh --state   只输出 name<TAB>PASS|FAIL（供 baseline 消费）
#   bash scripts/verify.sh --no-cache  强制重跑所有 mode=cache 项
#   bash scripts/verify.sh --test NAME 开聚焦：只跑该检查项，绕过缓存；无匹配 = exit 1
#     NAME 带 guardrail: 前缀 → 只在踩坑记忆段找该编号单跑（矩阵其余行计入跳过，对账仍成立）；
#     该段无此编号 = E_TEST_GUARDRAIL_NOT_FOUND 显式失败（指向 memory.tsv，不误导向 checks.tsv）
#   汇总尾行「矩阵对账」：实跑+复用+跳过 ≡ checks.tsv 矩阵行数，不成立当轮 FAIL（计数面自检）
#   VERIFY_TIMING=1 …               逐项计时输出 stderr（慢要先量化，不要猜）
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

QUIET=0; STATE=0; NOCACHE=0; TEST=""; FAST=0
GUARD_FOCUS=""   # --test guardrail:ID 聚焦模式：非空=只在踩坑记忆段找该编号（窄重跑通道）
while [ $# -gt 0 ]; do
  case "$1" in
    --quiet) QUIET=1 ;;
    --state) STATE=1 ;;
    --no-cache) NOCACHE=1 ;;
    --fast) FAST=1 ;;
    --test) shift; case "${1:-}" in ''|-*) echo "❌ --test 需要检查名参数（或写 --test=NAME）" >&2; exit 1 ;; *) TEST="$1" ;; esac ;;
    --test=*) TEST="${1#--test=}" ;;
  esac
  shift
done
# 解析 guardrail 聚焦前缀（不带前缀的矩阵名匹配逻辑零变化）
case "$TEST" in guardrail:*) GUARD_FOCUS="${TEST#guardrail:}" ;; esac

pass=0; fail=0; total=0; failed_names=""; test_hit=0
slow_skipped=""   # --fast 被跳的慢声明项（汇总点名用，空=无声明）
# 矩阵对账四键（残差键）：域=checks.tsv 矩阵行（required/memory 不在对账域，三段序另源单管）——
#   实跑=真执行或产出判定（含 guard_empty / scope 非法）；复用=cache 命中；跳过=聚焦豁免的矩阵行
mat_total=0; exec_cnt=0; reuse_cnt=0; skip_cnt=0

# rep name status [suffix] —— 结果呈报统一出口（normal/--state/required/guard_empty 四分支归并；
#   --state 只落状态行不动计数=旧口径；suffix 原样拼接含所需空格，输出文案逐字节不变）
rep() {
  if [ "$STATE" -eq 1 ]; then printf '%s\t%s\n' "$1" "$2"; return; fi
  if [ "$2" = "PASS" ]; then
    pass=$((pass+1)); [ "$QUIET" -eq 0 ] && echo "✅ $1"
  else
    fail=$((fail+1)); failed_names="$failed_names $1"
    [ "$QUIET" -eq 0 ] && echo "❌ $1${3:-}"
  fi
}

# mode=cache —— 确定性检查按内容指纹复用上次 PASS（语言无关，与 silent/exit 正交）：
#   键 = scripts/fingerprint.sh 单一实现；第四字段（可选，仅 cache 生效）声明该项输入面路径集
#   （空格分隔，尾 /=目录条目）：有作用域时键=域内树哈希+域内 diff+域内 untracked，失效面跟随声明域
#   ——域外改动/域外提交不误伤重跑；无第四字段=全局工作区指纹，旧行语义逐字不变（向后兼容）。
#   声明非法（目录不存在）= 该项 FAIL 点名 E_SCOPE_PATHS_INVALID：考卷写错必须暴露，禁静默按空作用域假命中。
#   cache 只能标给不读 gitignored 产物（dist/生成物）的确定性检查，
#   且 .gitignore 必须排除 .harness/verify-cache*（缓存产物自身不得进指纹域，否则永不命中）。
#   FAIL 永不缓存；--no-cache / --test 聚焦 / 非 git 仓（指纹空）一律绕过（fail-safe = 重跑，绝不静默放行）。
#   局限：工具链版本不进键——升级编译器/linter 后应 --no-cache 强制跑一次；
#   全局键含 HEAD 哈希：提交/切分支后指纹必变 → 首轮设意失效重跑，非缺陷；作用域键不含全局 HEAD 号，
#   防「提交内容绕过验证」的 F1 职责由域内树哈希等价承接（套件 T49 A4b/A7b 对拍钉）。
CACHE_F="$ROOT/.harness/verify-cache.checks"
# scope_fp $1=scope（''=全工作区）→ 置 FP_VAL/FP_RC：0=可用 1=非 git/指纹异常（绕过缓存）2=目录声明非法（FAIL 该项）
#   同 scope 相邻行只算一次；惰性：仅当真出现 cache 行才付指纹成本（baseline --state 在大仓不该白跑 diff）
LAST_SC='@@unset'; FP_VAL=""; FP_RC=1
scope_fp() {
  local sc="$1"
  [ "$sc" = "$LAST_SC" ] && return 0
  LAST_SC="$sc"
  FP_RC=0
  FP_VAL=$( set -f; bash "$ROOT/scripts/fingerprint.sh" $sc 2>/dev/null ) || FP_RC=$?
  if [ "$FP_RC" -eq 0 ] && [ "${#FP_VAL}" -lt 40 ]; then FP_RC=1; fi
  [ "$FP_RC" -ne 0 ] && FP_VAL=""
  return 0
}
fp_cached_state() { # $1=fp $2=name → 命中的 PASS，否则空（miss）
  [ -n "$1" ] && [ -f "$CACHE_F" ] || return 0
  awk -F'\t' -v fp="$1" -v n="$2" '$1==fp && $2==n && $3=="PASS"{print "PASS"; exit}' "$CACHE_F" 2>/dev/null
}
fp_store() { # $1=fp $2=name $3=state —— 先清同名旧条目（awk 字段精确匹配，防名含 ./* 误删邻居行）；仅 PASS 落盘
  [ -n "$1" ] || return 0
  touch "$CACHE_F"
  awk -F'\t' -v n="$2" '$2!=n' "$CACHE_F" > "$CACHE_F.tmp" 2>/dev/null || : > "$CACHE_F.tmp"
  mv "$CACHE_F.tmp" "$CACHE_F"
  if [ "$3" = "PASS" ]; then printf '%s\t%s\tPASS\n' "$1" "$2" >> "$CACHE_F"; fi
  return 0
}

# run_check name cmd mode scope domain —— 执行命令，记录状态，按模式输出。
#   domain=1 仅 checks.tsv 矩阵调用方传入：三桶计数只在域内动（guardrail 段同走本函数但不在
#   对账域，混计即本轮 E_VERIFY_IDENTITY_SUM 实锤形态：实跑 27 ≠ 总 12）。
#   mode 缺省/"exit"：退出码 0 = 通过（原语义）
#   mode = "silent"：退出码 0 且 无任何输出 = 通过——治"退出 0 但没做判断"的假绿
#     （gofmt -l . 恒 exit 0、只打印待格式化文件名；这类检查应声明 silent：有输出即失败）
#   scope（第四字段，仅 cache 生效）：该项输入面声明，键计算与非法判定见 fingerprint.sh/上段注释
run_check() {
  local name="$1" cmd="$2" mode="${3:-}" scope="${4:-}" dm="${5:-}"
  local ok=0 fprc=1
  # cache 命中：跳过执行直接复用上次 PASS（--state 下同样报 PASS；键为作用域内容指纹）
  if [ "$mode" = "cache" ] && [ "$NOCACHE" -eq 0 ] && [ -z "$TEST" ]; then
    scope_fp "$scope"; fprc="$FP_RC"
    if [ "$fprc" -eq 2 ]; then
      total=$((total+1)); [ "$dm" = 1 ] && exec_cnt=$((exec_cnt+1))
      rep "$name" FAIL " （E_SCOPE_PATHS_INVALID：第四字段声明的目录不存在——先修考卷再交付，禁静默按空作用域假命中）"
      return 0
    fi
    if [ "$fprc" -eq 0 ] && [ "$(fp_cached_state "$FP_VAL" "$name")" = "PASS" ]; then
      total=$((total+1)); pass=$((pass+1)); [ "$dm" = 1 ] && reuse_cnt=$((reuse_cnt+1))
      if [ "$STATE" -eq 1 ]; then printf '%s\tPASS\n' "$name"; else [ "$QUIET" -eq 0 ] && echo "♻️ ${name} （cache：内容指纹命中上次 PASS）"; fi
      return 0
    fi
  fi
  total=$((total+1)); [ "$dm" = 1 ] && exec_cnt=$((exec_cnt+1))
  local t0=$SECONDS
  # 首轮捕获输出写临时文件（失败详情零重跑，故不用命令替换）：
  #   out=$(cmd 2>&1) 是管道，须等所有持写端 fd 的进程关闭才返回——闸门命令若泄漏
  #   不自行重定向的后台进程，verify 永久挂起；文件变体 bash -c 一退即取 rc，
  #   孤儿持 fd 不影响返回，失败详情仍零重跑（T24 leaky 用例钉）。
  local outf="" rc
  outf=$(mktemp "${TMPDIR:-/tmp}/harness-verify.XXXXXX" 2>/dev/null) || outf=""
  if [ -n "$outf" ]; then
    bash -c "$cmd" >"$outf" 2>&1; rc=$?
  else
    bash -c "$cmd" >/dev/null 2>&1; rc=$?
    # mktemp 失败（极端环境）：silent 判不了输出为空 → fail-safe 不放行，宁可假红不可假绿
    if [ "$mode" = "silent" ] && [ "$rc" -eq 0 ]; then rc=1; fi
  fi
  if [ "$rc" -eq 0 ] && { [ "$mode" != "silent" ] || [ ! -s "$outf" ]; }; then ok=1; fi
  [ "${VERIFY_TIMING:-0}" = 1 ] && [ "$QUIET" -eq 0 ] && [ "$STATE" -eq 0 ] && echo "   [$name] $((SECONDS-t0))s" >&2
  # 结果落盘：cache 项且在可用指纹下才记 PASS/FAIL。--state 路径同样落盘——deliver 的"单次 verify --state
  # + baseline check --from"依赖此预热逐项缓存，否则交付主路径永不填缓存
  if [ "$NOCACHE" -eq 0 ] && [ -z "$TEST" ] && [ "$mode" = "cache" ] && [ "$fprc" -eq 0 ]; then
    if [ "$ok" -eq 1 ]; then fp_store "$FP_VAL" "$name" PASS; else fp_store "$FP_VAL" "$name" FAIL; fi
  fi
  if [ "$ok" -eq 1 ]; then rep "$name" PASS; else rep "$name" FAIL; fi
  # 失败详情首轮捕获零重跑（文件已含 stdout+stderr；exit 与 silent 同路径；--state 不呈报详情=旧口径）
  if [ "$STATE" -eq 0 ] && [ "$ok" -ne 1 ] && [ "$QUIET" -eq 0 ] && [ -n "$outf" ] && [ -s "$outf" ]; then
    sed 's/^/   /' "$outf" | head -3
  fi
  [ -n "$outf" ] && rm -f "$outf"
}

# guard_empty name —— 结构性假绿防护：检查名存在但命令为空 = FAIL
# 原因：bash -c "" 恒 exit 0。空格/TAB 错位（要求 name<TAB>cmd，手写常写成空格分隔）会把整行读进 name、
#       命令为空 → 每项都"通过"，验证从未真正执行（假绿）。空命令必须显式 FAIL，不能静默放行。
guard_empty() {
  local name="$1" dm="${2:-}"
  total=$((total+1)); [ "$dm" = 1 ] && exec_cnt=$((exec_cnt+1))
  rep "$name" FAIL " （命令为空——结构性假绿：bash -c \"\" 恒 exit 0。检查 checks.tsv / memory.tsv 是否 TAB 分隔、命令非空）"
}

# 1) 必选文件/目录（--test 聚焦时跳过：目标是单项检查）
if [ -z "$TEST" ] && [ -f .harness/required-files.txt ]; then
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    case "$f" in \#*) continue ;; esac
    name="required:$f"
    total=$((total+1))
    if [ -e "$f" ]; then rep "$name" PASS; else rep "$name" FAIL "（先写用例再实现）"; fi
  done < .harness/required-files.txt
fi

# tab_field <row> <n> —— 按 TAB 保空位取第 n 字段置入 TF（超尾字段=整段余文，cmd 含空格安垒）
# 为何不用 IFS=$'\t' read：TAB 属 IFS 空白字符，连续 TAB 被折叠成一个分隔符——带空占位列的行
# 会串位（如 name\tcmd\t\t\tslow 的 slow 落进 mode）；第五列 tier 必须按位取列，故引擎换保空解析。
# 行为差异仅在旧格式非法行（空 mode 直接声明 scope）：旧解析串位本就是 bug（scope 被当 mode），新解析归位。
tab_field() {
  local s="$1" i=1 f
  while :; do
    f="${s%%$'\t'*}"
    if [ "$i" -eq "$2" ]; then TF="$f"; return 0; fi
    case "$s" in
      *$'\t'*) s="${s#*$'\t'}" ;;
      *) TF=""; return 0 ;;
    esac
    i=$((i+1))
  done
}

# 2) 验证矩阵（第三列 mode 可选：silent / cache；第四列 scope 可选：仅 cache 行的输入面路径集；第五列 tier 可选：slow=快档跳过）
if [ -f .harness/checks.tsv ]; then
  while IFS= read -r row; do
    [ -z "$row" ] && continue
    case "$row" in \#*) continue ;; esac
    tab_field "$row" 1; name="$TF"
    tab_field "$row" 2; cmd="$TF"
    tab_field "$row" 3; mode="$TF"
    tab_field "$row" 4; scope="$TF"
    tab_field "$row" 5; tier="$TF"
    [ -z "$name" ] && continue
    mat_total=$((mat_total+1))
    # 第五列档位声明：空=快项（一切模式都跑）；slow=仅全量跑；其它值=拼错的防线，直接判红不静默降级
    if [ -n "$tier" ] && [ "$tier" != "slow" ]; then
      total=$((total+1)); exec_cnt=$((exec_cnt+1))
      rep "$name" FAIL " （E_TIER_DECL_INVALID：checks.tsv 第五列只允许空或 slow，实际='$tier'——拼错的慢声明会静默失效，此处显式阻塞）"
      continue
    fi
    if [ "$FAST" -eq 1 ] && [ "$tier" = "slow" ]; then
      skip_cnt=$((skip_cnt+1)); slow_skipped="$slow_skipped $name"
      continue
    fi
    if [ -n "$TEST" ]; then
      [ "$name" = "$TEST" ] || { skip_cnt=$((skip_cnt+1)); continue; }
      test_hit=1
    fi
    [ -z "$cmd" ] && { guard_empty "$name" 1; continue; }
    run_check "$name" "$cmd" "$mode" "$scope" 1
  done < .harness/checks.tsv
fi

# --test 无匹配 = 名字打错，显式失败（防聚焦跑绿造成"已验证"假象）；
# guardrail: 前缀的匹配在记忆段裁决，此处不拦（否则单跑永远被误导向 checks.tsv"名字打错"）
if [ -n "$TEST" ] && [ -z "$GUARD_FOCUS" ] && [ "$test_hit" -eq 0 ]; then
  [ "$QUIET" -eq 0 ] && echo "❌ --test ${TEST} ：checks.tsv 无匹配检查项（名字打错？）"
  exit 1
fi

# 3) 踩坑记忆 Guardrail（Detection 自动注册为闸门；不允许 cache——guardrail 应恒为毫秒级快查）
#    --test 不带前缀仍整段跳过（旧语义）；带 guardrail: 前缀则只执行命中编号那一条
if { [ -z "$TEST" ] || [ -n "$GUARD_FOCUS" ]; } && [ -f .harness/memory.tsv ]; then
  # 中间三列是 memory.tsv 的 schema 占位（对齐到 det），非本段消费面
  # shellcheck disable=SC2034
  while IFS=$'\t' read -r id sym rc fx gr det; do
    [ -z "$id" ] && continue
    case "$id" in \#*) continue ;; esac
    if [ -n "$GUARD_FOCUS" ]; then
      [ "$id" = "$GUARD_FOCUS" ] || continue
      test_hit=1
    fi
    [ -z "$det" ] && { guard_empty "guardrail:$id"; continue; }
    run_check "guardrail:$id" "$det" ""
  done < .harness/memory.tsv
fi
if [ -n "$GUARD_FOCUS" ] && [ "$test_hit" -eq 0 ]; then
  [ "$QUIET" -eq 0 ] && echo "❌ --test guardrail:${GUARD_FOCUS} ：E_TEST_GUARDRAIL_NOT_FOUND——memory.tsv 注册表无该编号（跑 bash scripts/verify.sh 全量可列真实闸门名）"
  exit 1
fi

# 空矩阵防空转：无任何检查项 = 虚绿不可交付
if [ "$total" -eq 0 ]; then
  if [ "$STATE" -eq 0 ] && [ "$QUIET" -eq 0 ]; then
    echo "❌ 未配置任何检查项（checks.tsv / required-files / memory 均空）——空矩阵虚绿不可交付。请先配置 .harness/checks.tsv"
  fi
  exit 1
fi

# 矩阵恒等式对账（计数面自检）：实跑+复用+跳过 ≢ 总数 ⇒ 双计/漏计，本轮全绿证据链作废。
# fail-closed：计数说谎时全绿证据链作废，故非 state 路径计入退出码；state 路径守恒 exit 0 旧契约，破坏时落
# verify-identity FAIL 行供 deliver 的 FAIL 行判定机械阻塞（PASS 侧零新行，旧状态形状不变；
#   baseline 单跑只列当前失败项不硬拦——硬拦面=deliver，声明覆盖面不超出实现）。
ident_bad=0
[ "$((exec_cnt + reuse_cnt + skip_cnt))" -eq "$mat_total" ] || ident_bad=1
# 偏差方向：和<总=漏计（行被吞），和>总=双计（行被多层接账）——聚合面可分桶，不靠读者反推
ident_dir=''; ident_mode='full'
if [ "$ident_bad" -eq 1 ]; then
  if [ "$((exec_cnt + reuse_cnt + skip_cnt))" -lt "$mat_total" ]; then ident_dir=漏计; else ident_dir=双计; fi
  if [ -n "$TEST" ]; then ident_mode=focus; elif [ "$NOCACHE" -eq 1 ]; then ident_mode=no-cache; fi
fi
if [ "$STATE" -eq 1 ]; then
  [ "$ident_bad" -eq 1 ] && printf 'verify-identity\tFAIL\n'
  exit 0
fi

# --quiet 全静默（供扩展调用）：只留退出码，汇总/失败行均抑制（harness-stop 只依赖退出码）
if [ "$QUIET" -eq 0 ]; then
  echo "==> verify：$pass 通过 / $fail 失败"
  if [ "$fail" -gt 0 ]; then
    echo "失败闸门：$failed_names"
  fi
  if [ "$ident_bad" -eq 0 ]; then
    echo "==> 矩阵对账：总 $mat_total = 实跑 $exec_cnt + 复用 $reuse_cnt + 跳过 $skip_cnt"
  else
    echo "❌ E_VERIFY_IDENTITY_SUM：实跑 $exec_cnt + 复用 $reuse_cnt + 跳过 $skip_cnt ≠ 总 ${mat_total}｜偏差=${ident_dir} 模式=${ident_mode}（计数面说谎——本轮证据作废，先修引擎再交付）"
  fi
  if [ "$FAST" -eq 1 ]; then
    if [ -n "$slow_skipped" ]; then
      echo "==> 快档跳过（慢声明，全量/deliver 仍跑）：$slow_skipped"
    else
      echo "==> 快档跳过（慢声明）：无——本轮与全量执行集一致"
    fi
  fi
fi
exit "$(( fail > 0 || ident_bad > 0 ))"
