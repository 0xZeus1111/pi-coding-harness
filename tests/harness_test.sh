#!/usr/bin/env bash
# harness 小测试 —— 在临时工程跑通 verify/baseline/memory/compliance，断言退出码。
# 用法：bash tests/harness_test.sh
# cache 前提约定（真仓 checks.tsv 把本套件标了 mode=cache）：新增用例禁止引入对 gitignored
#   输入的行为依赖——缓存键只覆盖 git 可见内容，漏依赖 = 假绿方向。
set -eu
ROOT="${HARNESS_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# 套件文件绝对路径锚点：沙箱 cd 后 cwd 变 ${T}，过滤子代理再调用必须按原始文件解析（相对路径会落空）
SUITE_SELF="${HARNESS_SUITE:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")}"

# 契约：组边界=组头行 ^echo "== T<号> 到下一组头前；首组前序言恒执行（全局函数/沙箱定义跨组共用）；
# 组级过滤（HARNESS_TEST_GROUPS=ERE，匹配组号 T<number>，整号精确）：置值时只提取「序言 + 匹配组」另跑。
# 动机：装机探针在消费者仓形态重跑全套件，嵌套自递归占套件墙钟近半（实测 2026-12-13：单组 48s / 全套 101s）；
# 探针只需钉扫描域判定组，无需重跑全套——执行面收窄，断言语义不变。
# 契约：组边界=组头行 ^echo "== T<号> 到下一组头前；首组前 preamble 恒执行（全局函数/沙箱定义跨组共用）；
# 零命中=非零退出 + 点名（防组号打错假绿）；退出码=过滤脚本退出码；子进程守卫 HARNESS_GROUPS_CHILD
# 防提取脚本再提取；无过滤时引擎自身仍串行全量（原语义不变，T48 钉机制本身）。
if [ -z "${HARNESS_GROUPS_CHILD:-}" ] && [ -n "${HARNESS_TEST_GROUPS:-}" ]; then
  GCHUNK=$(awk -v re="$HARNESS_TEST_GROUPS" '
    /^echo "== T[0-9]+/ { n=$0; sub(/^echo "== T/,"",n); sub(/[^0-9].*/,"",n); cur=(n ~ "^("re")$"); seen=1 }
    cur || !seen { print }
  ' "${BASH_SOURCE[0]}")
  GN=$(printf '%s\n' "$GCHUNK" | grep -cE '^echo "== T[0-9]+' || true)
  if [ "${GN:-0}" -eq 0 ]; then
    echo "❌ HARNESS_TEST_GROUPS='${HARNESS_TEST_GROUPS}' 未命中任何组（组号打错？）——零命中 fatal，不放行假绿" >&2
    exit 1
  fi
  GF=$(mktemp)
  printf '%s\n' "$GCHUNK" > "$GF"
  grc=0
  HARNESS_GROUPS_CHILD=1 HARNESS_ROOT="$ROOT" HARNESS_SUITE="$SUITE_SELF" bash "$GF" || grc=$?
  rm -f "$GF"
  exit "$grc"
fi

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

cp -R "$ROOT/scripts" "$ROOT/.harness" "$T/"
mkdir -p "$T/tests" "$T/tools" "$T/.pi/extensions"   # 内置回退域集（hygiene.tsv 缺失/全注释时引擎默认扫描面）
# 声明域对齐：ROOT hygiene.tsv 显式声明且 ROOT 实际存在的目录，沙箱必须预建——消费者仓声明域
#   （如 src/ config/）不在沙箱时，T8+ deliver 的 hygiene 闸门必吃 E_HYGIENE_CONFIG 假红
#   （fail-visible 设计意图无误，是沙箱失真）。ROOT 缺目录不建：保留 T42 缺目录报错契约，
#   不在沙箱里把消费仓的 typo 声明调瞎。`*` 行是词表不是域；`#` 行/空行跳过；`./` 归一为仓根。
if [ -f "$ROOT/.harness/hygiene.tsv" ]; then
  while IFS=$'\t' read -r hdir _; do
    case "$hdir" in ''|'#'*|'*') continue ;; esac
    hdir="${hdir#./}"
    [ -d "$ROOT/$hdir" ] && mkdir -p "$T/$hdir"
  done < "$ROOT/.harness/hygiene.tsv"
fi
cd "$T"
# 封闭性：清掉项目真配置（required-files/memory/current.md 是部署时填的，测试不依赖它们）
: > .harness/required-files.txt
: > .harness/memory.tsv
rm -f .harness/tasks/current.md
rm -rf "$T/.harness/checkpoints"   # 真仓 turn_end 自动快照产物会随 cp 入沙箱并被 git add -A tracked（T15 同坑教训）——套件级隔离，非测试逻辑修改

# 配置面释放（deliver 配置面对账为 HEAD 口径：考卷须在 HEAD 诞生前排除，且 checkpoint restore 按
# sidecar 连索引找回+定点 commit 会把它们带回基线——故按段重申「摘除并 commit 固化」；只提交摘除，
# 不 add -A（T22 残骸嵌套仓会让 add 全量 fatal）。tracked 改动拦截强度由 T33 自仓实测）
release_gate_configs() {
  git rm -r --cached -q --ignore-unmatch -- .harness/checks.tsv .harness/required-files.txt .harness/forbidden.txt .harness/append-only.txt .harness/memory.tsv >/dev/null 2>&1 || true
  # || true 钉：非 git 仓（T5 首调用序）/index 锁竞争下 git rm fatal=128，set -eu 会静默终止整套件
  #   ——「T1 段首输出后无声死亡」形态；本函数语义是无匹配即 no-op，失败面本就该由后续 commit/断言暴露
  git commit -qm harness-release-gate-configs >/dev/null 2>&1 || true
  # 红线：本函数用全 index 提交，新调用点必须保证入口无无关 staged 残留（现有三处均段首调用，成立）
  return 0
}

echo "== T1: verify 全绿 =="
printf 'smoke\ttrue\n' > .harness/checks.tsv
bash scripts/verify.sh --quiet && echo "  ✅ PASS verify-ok"

echo "== T2: baseline 新增失败阻塞 =="
bash scripts/baseline.sh snap >/dev/null
printf 'smoke\tfalse\n' > .harness/checks.tsv
if bash scripts/baseline.sh check >/dev/null 2>&1; then
  echo "  ❌ FAIL baseline 未阻塞"; exit 1
else
  echo "  ✅ PASS baseline-blocks-new-failure"
fi

echo "== T3: 踩坑记忆 → Guardrail 自动进 verify =="
printf 'smoke\ttrue\n' > .harness/checks.tsv
bash scripts/memory.sh add --symptom 症状 --root-cause 根因 --fix 修复 --guardrail 防复发 --detection true >/dev/null
out=$(bash scripts/verify.sh)
echo "$out" | grep -q "guardrail:M000" || { echo "  ❌ FAIL guardrail 未注册（应为 guardrail:M000）"; exit 1; }
echo "$out" | grep -q "通过 / 0 失败" || { echo "  ❌ FAIL verify 未全绿"; exit 1; }
echo "  ✅ PASS memory-guardrail-registered"

echo "== T4: memory 五段缺段报错 =="
if bash scripts/memory.sh add --symptom only >/dev/null 2>&1; then
  echo "  ❌ FAIL 缺段未拦截"; exit 1
else
  echo "  ✅ PASS memory-requires-five-segments"
fi

echo "== T5: compliance 拦截删除 =="
git init -q . && git config user.email t@t && git config user.name t
seq 1 6 > app.md && git add app.md && git commit -qm init
COMPLIANCE_DELETE_THRESHOLD=0 bash scripts/compliance.sh app.md >/dev/null || { echo "  ❌ FAIL 无删除应通过"; exit 1; }
echo "  ✅ PASS compliance-append-ok"
tail -n 2 app.md > app2.md && mv app2.md app.md   # 删除 4 行（可移植，不依赖 BSD/GNU sed）
if COMPLIANCE_DELETE_THRESHOLD=0 bash scripts/compliance.sh app.md >/dev/null 2>&1; then
  echo "  ❌ FAIL compliance 未拦截删除"; exit 1
else
  echo "  ✅ PASS compliance-blocks-deletion"
fi

echo "== T6: TDD 闸门——required-files 缺验收测试即阻塞 =="
printf 'smoke\ttrue\n' > .harness/checks.tsv
printf 'acceptance/run.sh\n' > .harness/required-files.txt
if bash scripts/verify.sh --quiet >/dev/null 2>&1; then
  echo "  ❌ FAIL 缺验收测试应阻塞"; exit 1
else
  echo "  ✅ PASS tdd-gate-blocks-missing-acceptance-test"
fi
printf 'acceptance/run.sh\n' > .harness/required-files.txt
mkdir -p acceptance && touch acceptance/run.sh
bash scripts/verify.sh --quiet >/dev/null 2>&1 || { echo "  ❌ FAIL 测试就位后应放行"; exit 1; }
echo "  ✅ PASS tdd-gate-passes-when-test-exists"

echo "== T7: 空矩阵防空转（未配置检查项应阻塞）=="
: > .harness/checks.tsv
: > .harness/required-files.txt
: > .harness/memory.tsv
if bash scripts/verify.sh --quiet >/dev/null 2>&1; then
  echo "  ❌ FAIL 空矩阵应阻塞"; exit 1
else
  echo "  ✅ PASS empty-matrix-blocks"
fi

echo "== T8: deliver 一条命令收尾 =="
printf 'smoke\ttrue\n' > .harness/checks.tsv
bash scripts/baseline.sh snap >/dev/null
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 健康状态 deliver 应通过"; exit 1; }
echo "  ✅ PASS deliver-ok"
printf 'smoke\tfalse\n' > .harness/checks.tsv
if bash scripts/deliver.sh >/dev/null 2>&1; then
  echo "  ❌ FAIL 引入失败后 deliver 应阻塞"; exit 1
else
  echo "  ✅ PASS deliver-blocks-on-failure"
fi

echo "== T9: 空命令假绿防护（空格分隔 / 空命令应 FAIL 而非假绿）=="
printf 'smoke false\n' > .harness/checks.tsv
if bash scripts/verify.sh --quiet >/dev/null 2>&1; then
  echo "  ❌ FAIL 空格分隔应阻塞（bash -c \"\" 恒 0 假绿，验证从未真跑）"; exit 1
else
  echo "  ✅ PASS space-separated-blocks"
fi
printf 'smoke\t\n' > .harness/checks.tsv
if bash scripts/verify.sh --quiet >/dev/null 2>&1; then
  echo "  ❌ FAIL 空命令应阻塞"; exit 1
else
  echo "  ✅ PASS empty-command-blocks"
fi
printf 'smoke\ttrue\n' > .harness/checks.tsv
bash scripts/verify.sh --quiet >/dev/null 2>&1 || { echo "  ❌ FAIL 正常 TAB 行应放行"; exit 1; }
echo "  ✅ PASS valid-tab-passes"
printf 'a\ttrue\nbroken\t\nc\ttrue\n' > .harness/checks.tsv
out=$(bash scripts/verify.sh) || true
printf '%s\n' "$out" | grep -qx '✅ c' || { echo "  ❌ FAIL 空命令行后续检查仍须被执行（旧版 set -u 崩溃中断路径回归钉）"; exit 1; }
printf 'M000\tsym\troot\tfix\tgr\t\n' > .harness/memory.tsv
if bash scripts/verify.sh --quiet >/dev/null 2>&1; then
  echo "  ❌ FAIL memory Detection 为空应阻塞"; exit 1
else
  echo "  ✅ PASS memory-empty-detection-blocks"
fi

echo "== T10: silent 模式（退出 0 但有输出 = 假绿，应阻塞）=="
: > .harness/memory.tsv
printf 'noisy\techo issue\tsilent\n' > .harness/checks.tsv
if bash scripts/verify.sh --quiet >/dev/null 2>&1; then
  echo "  ❌ FAIL silent 模式有输出应阻塞"; exit 1
else
  echo "  ✅ PASS silent-output-blocks"
fi
printf 'clean\ttrue\tsilent\n' > .harness/checks.tsv
bash scripts/verify.sh --quiet >/dev/null 2>&1 || { echo "  ❌ FAIL silent 模式无输出应放行"; exit 1; }
echo "  ✅ PASS silent-clean-passes"
printf 'gofmt-style\tprintf "bad.go"\tsilent\n' > .harness/checks.tsv
if bash scripts/verify.sh --quiet >/dev/null 2>&1; then
  echo "  ❌ FAIL 模拟 gofmt -l 输出应阻塞"; exit 1
else
  echo "  ✅ PASS silent-gofmt-style-blocks"
fi

echo "== T11: Human Confirmation 机械校验（deliver 硬闸门）=="
: > .harness/memory.tsv
printf 'smoke\ttrue\n' > .harness/checks.tsv
bash scripts/baseline.sh snap >/dev/null
mkdir -p .harness/tasks
printf '# Human Confirmation\n- [ ] 假设 1 未确认\n' > .harness/tasks/current.md
if bash scripts/deliver.sh >/dev/null 2>&1; then
  echo "  ❌ FAIL 未勾选 HC 应阻塞 deliver"; exit 1
else
  echo "  ✅ PASS deliver-blocks-unchecked-hc"
fi
printf '# Human Confirmation\n- [x] 假设 1 | 用户回复：同意\n' > .harness/tasks/current.md
if bash scripts/deliver.sh >/dev/null 2>&1; then
  echo "  ❌ FAIL 空壳 current.md 应阻塞（已勾选但无任务规格正文，弱点③）"; exit 1
else
  echo "  ✅ PASS deliver-blocks-empty-shell-hc"
fi
printf '# Task\nGET user by id\n# Scope\n只改 handler\n# Human Confirmation\n- [x] 假设 1 已确认（无回复证据）\n' > .harness/tasks/current.md
if bash scripts/deliver.sh >/dev/null 2>&1; then
  echo "  ❌ FAIL 无痕自勾应阻塞（- [x] 无「用户回复：」证据 = 不算审批）"; exit 1
else
  echo "  ✅ PASS deliver-blocks-traceless-selfcheck"
fi
printf '# Task\nGET user by id\n# Scope\n只改 handler\n# Diagnostics\n- 复现命令：bash tests/harness_test.sh\n# Human Confirmation\n- [x] 假设 1 | 用户回复：同意按此实现\n' > .harness/tasks/current.md
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 完整审批应放行 deliver"; exit 1; }
echo "  ✅ PASS deliver-passes-complete-hc"
rm -f .harness/tasks/current.md

echo "== T12: deliver 集成 append-only 合规 =="
printf 'smoke\ttrue\n' > .harness/checks.tsv
bash scripts/baseline.sh snap >/dev/null
seq 1 6 > app2.md && git add app2.md && git commit -qm add-app2
printf 'app2.md\n' > .harness/append-only.txt
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 合规声明（无删除）下 deliver 应通过"; exit 1; }
echo "  ✅ PASS deliver-with-append-ok"
tail -n 2 app2.md > app3.md && mv app3.md app2.md   # 删除 4 行 = 整页重写信号
if bash scripts/deliver.sh >/dev/null 2>&1; then
  echo "  ❌ FAIL 声明文件被重写应阻塞 deliver"; exit 1
else
  echo "  ✅ PASS deliver-blocks-append-violation"
fi
rm -f .harness/append-only.txt

echo "== T13: deliver 写验证指纹缓存（供 harness-stop 去重；缓存不绕闸门）=="
printf 'smoke\ttrue\n' > .harness/checks.tsv
bash scripts/baseline.sh snap >/dev/null
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 健康状态 deliver 应通过"; exit 1; }
[ -s .harness/verify-cache ] || { echo "  ❌ FAIL deliver 全绿后应写 .harness/verify-cache（工作区内容指纹）"; exit 1; }
FP1=$(cat .harness/verify-cache)
printf 'smoke\tfalse\n' > .harness/checks.tsv
if bash scripts/deliver.sh >/dev/null 2>&1; then
  echo "  ❌ FAIL 缓存不应让失败闸门假绿"; exit 1
fi
[ "$(cat .harness/verify-cache)" = "$FP1" ] || { echo "  ❌ FAIL deliver 失败时不得刷新缓存"; exit 1; }
echo "  ✅ PASS deliver-writes-verify-cache"
printf 'smoke2\ttrue\n' > .harness/checks.tsv   # 真实内容变更（非同名恢复），指纹必须跟随
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 修复后 deliver 应通过"; exit 1; }
[ "$(cat .harness/verify-cache)" != "$FP1" ] || { echo "  ❌ FAIL 工作区内容变更后指纹应变化（防假绿复用）"; exit 1; }
echo "  ✅ PASS verify-cache-fingerprint-tracks-content"
FP2=$(cat .harness/verify-cache)
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 重复 deliver 应通过"; exit 1; }
# v2 格式：at= 每次写入必变（审计戳），稳定性判据落在参与短路的 fp 键上（格式裁决见 CHANGELOG 2026-12-13）
[ "$(grep '^fp=' .harness/verify-cache)" = "$(grep '^fp=' <<< "$FP2")" ] || { echo "  ❌ FAIL 工作区未变时 fp 键应稳定（才能命中）"; exit 1; }
echo "  ✅ PASS verify-cache-stable-when-unchanged"
# fingerprint.sh 存在性敏感：先提交基线使 tracked 半边干净，再验证空文件增删/tracked 变更
git add -A >/dev/null 2>&1 && git commit -qm t13-base >/dev/null 2>&1
release_gate_configs   # 基线含考卷时立即摘除固化；不含则 no-op
FPA=$(bash scripts/fingerprint.sh)
touch empty_scratch.rs
[ "$(bash scripts/fingerprint.sh)" != "$FPA" ] || { echo "  ❌ FAIL 新增空文件指纹未变（存在性盲区→缓存假绿）"; exit 1; }
rm -f empty_scratch.rs
[ "$(bash scripts/fingerprint.sh)" = "$FPA" ] || { echo "  ❌ FAIL 删除后指纹应回到原值（可重现性）"; exit 1; }
echo x >> app2.md   # tracked 文件（git diff 半边，基线已干净→checkout 可精确复原）
[ "$(bash scripts/fingerprint.sh)" != "$FPA" ] || { echo "  ❌ FAIL tracked 变更指纹应变化（diff 半边盲区）"; exit 1; }
git checkout -- app2.md
[ "$(bash scripts/fingerprint.sh)" = "$FPA" ] || { echo "  ❌ FAIL 还原 tracked 变更后指纹应复原"; exit 1; }
echo "  ✅ PASS fingerprint-sensitive-to-existence-and-tracked-diff"
# 缓存失效根本钉：指纹域含 HEAD 自身——提交新内容后工作区仍干净，指纹必须变（缓存不得假命中）
FP_BEFORE=$(bash scripts/fingerprint.sh)
echo new_content > fresh_committed.rs && git add fresh_committed.rs && git commit -qm t13-head-domain >/dev/null 2>&1
[ "$(bash scripts/fingerprint.sh)" != "$FP_BEFORE" ] || { echo "  ❌ FAIL commit 后干净树指纹未变（HEAD 不在键内 → 提交内容绕过验证假命中）"; exit 1; }
echo "  ✅ PASS fingerprint-includes-head-domain"

echo "== T14: HC 机械闸门与收口去重防线存在性（防被静默移除）=="
grep -q 'HC-GATE' "$ROOT/.pi/extensions/harness-guard.ts" || { echo "  ❌ FAIL harness-guard 缺 HC-GATE（未确认禁止改源码）"; exit 1; }
grep -q 'VERIFY-CACHE' "$ROOT/.pi/extensions/harness-stop.ts" || { echo "  ❌ FAIL harness-stop 缺 VERIFY-CACHE（settle 前重复全量）"; exit 1; }
grep -q 'deliver.sh' "$ROOT/.pi/skills/implement-feature/SKILL.md" || { echo "  ❌ FAIL implement-feature 收口未指向 deliver 单命令"; exit 1; }
[ -s "$ROOT/scripts/fingerprint.sh" ] || { echo "  ❌ FAIL 指纹缺单一实现脚本"; exit 1; }
grep -q 'fingerprint.sh' "$ROOT/scripts/deliver.sh" && grep -q 'fingerprint.sh' "$ROOT/.pi/extensions/harness-stop.ts" || { echo "  ❌ FAIL deliver/stop 未共用 fingerprint.sh（双实现=漂移源）"; exit 1; }
grep -q '用户回复' "$ROOT/.pi/extensions/harness-guard.ts" || { echo "  ❌ FAIL HC-GATE 缺勾选回复证据校验（无痕自勾可绕）"; exit 1; }
grep -q '用户回复' "$ROOT/scripts/deliver.sh" || { echo "  ❌ FAIL deliver 缺 HC 回复证据校验"; exit 1; }
grep -q 'tasklist.sh' "$ROOT/.pi/extensions/harness-stop.ts" || { echo "  ❌ FAIL harness-stop 待人工判定未复用 tasklist.sh 单源（内联重实现=漂移源，同 fingerprint 教训）"; exit 1; }
! grep -q '用户回复' "$ROOT/.pi/extensions/harness-stop.ts" || { echo "  ❌ FAIL harness-stop 仍自含 HC 伪勾选解析（判定口径单源在 tasklist.sh）"; exit 1; }
grep -q '探针' "$ROOT/AGENTS.md" || { echo "  ❌ FAIL AGENTS 缺数值断言探针先行规则"; exit 1; }
echo "  ✅ PASS hc-gate-and-cache-defense-present"

echo "== T15: mode=cache 逐项内容指纹缓存（命中/FAIL不缓存/失效/绕过）=="
printf '.harness/verify-cache*\n.runs\n.harness/baseline/\n.harness/checkpoints/\n' > .gitignore   # 缓存产物/哨兵文件不进指纹域（真实项目同理，模板 .gitignore 已带；checkpoints=快照产物不入指纹域的套件级预防）
# 逐路径摘除：git rm 多 pathspec 全有或全无（任一路径不在索引即整条 fatal，其余不摘）；
# tracked 的缓存产物改写必进指纹域 → 缓存永不命中（2026-12-03 跨仓对齐日实测病发）
for _p in .harness/verify-cache .harness/verify-cache.checks .harness/baseline; do git rm -r --cached --quiet "$_p" >/dev/null 2>&1 || true; done
rm -f .runs
printf 'slow\tprintf x >> .runs\tcache\n' > .harness/checks.tsv
bash scripts/verify.sh --quiet || { echo "  ❌ FAIL cache 首跑应通过"; exit 1; }
[ "$(wc -c < .runs | tr -d ' ')" = 1 ] || { echo "  ❌ FAIL 首跑应执行命令一次"; exit 1; }
out=$(bash scripts/verify.sh)
case "$out" in *♻️*) ;; *) echo "  ❌ FAIL 内容未变再跑应命中缓存并标注"; exit 1;; esac
[ "$(wc -c < .runs | tr -d ' ')" = 1 ] || { echo "  ❌ FAIL 命中时不得重复执行命令"; exit 1; }
echo x > scratch.txt
bash scripts/verify.sh --quiet || true
[ "$(wc -c < .runs | tr -d ' ')" = 2 ] || { echo "  ❌ FAIL 工作区内容变化应使缓存失效重跑"; exit 1; }
rm -f scratch.txt
printf 'slow\tprintf x >> .runs; false\tcache\n' > .harness/checks.tsv
bash scripts/verify.sh --quiet >/dev/null 2>&1 && { echo "  ❌ FAIL cache 行 FAIL 应阻塞"; exit 1; }
n=$(wc -c < .runs | tr -d ' ')
bash scripts/verify.sh --quiet >/dev/null 2>&1 || true
[ "$(wc -c < .runs | tr -d ' ')" = "$((n+1))" ] || { echo "  ❌ FAIL FAIL 永不缓存：相同内容必须重跑"; exit 1; }
printf 'slow\tprintf x >> .runs\tcache\n' > .harness/checks.tsv
n=$(wc -c < .runs | tr -d ' ')
bash scripts/verify.sh --quiet --no-cache || true
[ "$(wc -c < .runs | tr -d ' ')" = "$((n+1))" ] || { echo "  ❌ FAIL --no-cache 应强制重跑"; exit 1; }
n=$(wc -c < .runs | tr -d ' ')
bash scripts/verify.sh --quiet --test slow || true
[ "$(wc -c < .runs | tr -d ' ')" = "$((n+1))" ] || { echo "  ❌ FAIL --test 聚焦模式应绕过缓存重跑"; exit 1; }
bash scripts/verify.sh --test nosuch --quiet >/dev/null 2>&1 && { echo "  ❌ FAIL --test 无匹配项应 exit 1（防名字打错假绿）"; exit 1; }
bash scripts/verify.sh --quiet >/dev/null   # 当前内容普通跑：落盘 PASS（为 --state 命中创造真实前提，防恒真断言）
n=$(wc -c < .runs | tr -d ' ')
state=$(bash scripts/verify.sh --state)
printf '%s\n' "$state" | grep -qx $'slow\tPASS' || { echo "  ❌ FAIL --state 下缓存命中应报 PASS"; exit 1; }
[ "$(wc -c < .runs | tr -d ' ')" = "$n" ] || { echo "  ❌ FAIL --state 命中不得执行命令（baseline 消费路径零副作用）"; exit 1; }
bash scripts/baseline.sh snap >/dev/null
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 全 cache 行 deliver 应通过"; exit 1; }
n=$(wc -c < .runs | tr -d ' ')
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 重复 deliver 应通过"; exit 1; }
[ "$(wc -c < .runs | tr -d ' ')" = "$n" ] || { echo "  ❌ FAIL 工作区未变时 deliver 收口应经 cache 零执行（提速主场景回归钉）"; exit 1; }
[ -e .harness/verify-cache.checks ] || { echo "  ❌ FAIL deliver 内 verify 应逐项落盘 cache"; exit 1; }
echo "  ✅ PASS verify-mode-cache"

echo "== T16: VERIFY_TIMING=1 逐项计时不改判定语义 =="
printf 'a\ttrue\nb\tfalse\n' > .harness/checks.tsv
rc=0; out=$(VERIFY_TIMING=1 bash scripts/verify.sh 2>&1) || rc=$?
[ "$rc" = 1 ] || { echo "  ❌ FAIL 计时模式退出码语义不变"; exit 1; }
printf '%s\n' "$out" | grep -qE '\[a\] [0-9]+s' || { echo "  ❌ FAIL VERIFY_TIMING 应输出每项耗时"; exit 1; }
out2=$(VERIFY_TIMING=1 bash scripts/verify.sh --quiet 2>&1) || true
printf '%s\n' "$out2" | grep -qE '\[a\]' && { echo "  ❌ FAIL --quiet 下不应输出计时（静默承诺）"; exit 1; }
echo "  ✅ PASS verify-timing"

echo "== T17: 语言中立性 + 防线存在性（防被静默移除）=="
grep -q 'mode=cache' "$ROOT/scripts/verify.sh" || { echo "  ❌ FAIL verify.sh 缺 cache 模式实现"; exit 1; }
grep -q 'fingerprint.sh' "$ROOT/scripts/verify.sh" || { echo "  ❌ FAIL 逐项缓存未共用 fingerprint.sh 单一实现（双实现=漂移源）"; exit 1; }
# 语言中立判定面 = 引擎脚本，不是 scripts/ 目录全量：消费者在 scripts/ 放自有语言脚本属正当
#（该仓考卷取舍归用户），glob 全扫在消费者仓必假红并中断后续全部用例。
# 装机标记存在（消费者形态）→ 只判标记登记的引擎清单；不存在（模板仓）→ scripts/ 全量即引擎。
if [ -f "$ROOT/.harness/harness.lock" ]; then
  ln_list="$(awk -F'\t' -v r="$ROOT" '$1 ~ /^scripts\// {print r"/"$1}' "$ROOT/.harness/harness.lock")"
  # 标记半损坏（版本行完好但无 scripts 条目）→ 判定面不得静默清零，回退全量扫
  if [ -z "$ln_list" ]; then
    echo "  ⚠️ 装机标记无 scripts/ 引擎条目（标记半损坏？），语言中立回退全量判定"
    ln_list="$(for f in "$ROOT"/scripts/*.sh; do printf '%s\n' "$f"; done)"
  fi
else
  ln_list="$(for f in "$ROOT"/scripts/*.sh; do printf '%s\n' "$f"; done)"
fi
ln_hit=""
while IFS= read -r lnf; do
  if [ -n "$lnf" ] && [ -f "$lnf" ] && grep -qiE 'cargo|npm |npx|pytest|go test|mvn|gradle' "$lnf"; then
    ln_hit="$ln_hit ${lnf##*/}"
  fi
done < <(printf '%s\n' "$ln_list")
[ -z "$ln_hit" ] || { echo "  ❌ FAIL 引擎脚本出现语言专属命令字样:$ln_hit"; exit 1; }
grep -q 'cache' "$ROOT/.harness/checks.tsv" || { echo "  ❌ FAIL checks.tsv 注释未声明 cache 模式用法"; exit 1; }
echo "  ✅ PASS lang-neutral-and-defense"

echo "== T18: tasklist 未勾项提取 + harness-status 同源注入（进度锚点）=="
mkdir -p .harness/tasks
cat > .harness/tasks/current.md <<'EOF'
# Task
demo
# Acceptance Criteria
- [ ] AC1-未做
- [x] AC2-非HC节无证据不计数
# Human Confirmation
- [ ] 假设A-未确认
- [x] 假设B | 用户回复：同意
- [x] 假设C-无痕自勾
# Verification
- [x] verify-跑过（非HC节自勾）
EOF
out=$(bash scripts/tasklist.sh) || { echo "  ❌ FAIL 有未勾项时 tasklist 应 exit 0"; exit 1; }
printf '%s\n' "$out" | grep -qx 'pending=3' || { echo "  ❌ FAIL 未勾项计数应为3（2×[ ] + HC节内无证据[x]）实际: $(echo "$out" | head -1)"; exit 1; }
for want in 'AC1-未做' '假设A-未确认' '假设C-无痕自勾'; do
  printf '%s\n' "$out" | grep -q "$want" || { echo "  ❌ FAIL 未勾项应显示: $want"; exit 1; }
done
for ban in 'AC2-非HC节' '假设B' 'verify-跑过'; do
  printf '%s\n' "$out" | grep -q "$ban" && { echo "  ❌ FAIL 不应出现（已确认/非HC节勾选）: $ban"; exit 1; } || true
done
rm -f .harness/tasks/current.md
out2=$(bash scripts/tasklist.sh) || { echo "  ❌ FAIL 无 current.md 应 exit 0"; exit 1; }
[ -z "$out2" ] || { echo "  ❌ FAIL 无 current.md 应零输出（Direct 模式零噪音）"; exit 1; }
printf '# Human Confirmation\n- [x] 全部已确认 | 用户回复：同意\n' > .harness/tasks/current.md
printf '%s\n' "$(bash scripts/tasklist.sh)" | grep -qx 'pending=0' || { echo "  ❌ FAIL 无未勾项应报 pending=0（扩展据此注一行）"; exit 1; }
n=0
{ for i in 1 2 3 4 5; do printf -- '- [ ] 条目%d\n' "$i"; done; } > .harness/tasks/current.md
out3=$(TASKLIST_MAX=3 bash scripts/tasklist.sh)
cnt=$(printf '%s\n' "$out3" | grep -c '^- \[ \]') || true
[ "$cnt" = 3 ] || { echo "  ❌ FAIL 上限截断应只剩3条，实际 $cnt"; exit 1; }
printf '%s\n' "$out3" | grep -q 'omitted=2' || { echo "  ❌ FAIL 截断后应标注剩余计数 omitted=2（长度有界契约）"; exit 1; }
printf '%s\n' "$out3" | grep -qx 'pending=5' || { echo "  ❌ FAIL 计数应为截断前全量5"; exit 1; }
[ -s "$ROOT/scripts/tasklist.sh" ] || { echo "  ❌ FAIL 提取逻辑缺单一实现脚本"; exit 1; }
grep -q 'tasklist.sh' "$ROOT/.pi/extensions/harness-status.ts" || { echo "  ❌ FAIL harness-status 未引用 tasklist.sh（解析双实现=漂移源，T14 同款）"; exit 1; }
rm -f .harness/tasks/current.md
echo "  ✅ PASS tasklist-progress-injection"

echo "== T19: diag 单文件诊断 + harness-diag 扩展接线（编辑诊断回路）=="
printf '#!/usr/bin/env bash\necho ok\n' > clean.sh
printf 'if true\n' > broken.sh
echo x > f.md
rc=0; out=$(bash scripts/diag.sh clean.sh 2>&1) || rc=$?
[ "$rc" = 0 ] && [ -z "$out" ] || { echo "  ❌ FAIL 干净 .sh 应 rc0 零输出，实际 rc=$rc out=$out"; exit 1; }
rc=0; out=$(bash scripts/diag.sh broken.sh 2>&1) || rc=$?
[ "$rc" = 1 ] && [ -n "$out" ] || { echo "  ❌ FAIL 坏 .sh 应 rc1 带报错，实际 rc=$rc"; exit 1; }
rc=0; out=$(bash scripts/diag.sh f.md 2>&1) || rc=$?
[ "$rc" = 0 ] && [ -z "$out" ] || { echo "  ❌ FAIL 不受检扩展名应零开销 rc0 静默"; exit 1; }
mkdir -p fakebin && ln -sf "$(command -v bash)" fakebin/bash
printf 'const q: number = 7\nbad(((\n' > broken.ts
rc=0; out=$(PATH="$T/fakebin" bash scripts/diag.sh broken.ts 2>&1) || rc=$?
[ "$rc" = 2 ] && printf '%s' "$out" | grep -q '诊断未完成' || { echo "  ❌ FAIL 无 node 检 .ts 应 rc2 fail-visible（诊断未完成≠通过），实际 rc=$rc out=$out"; exit 1; }
if command -v node >/dev/null 2>&1; then
  printf 'const x: number = 1\n' > good_ts.ts
  rc=0; out=$(bash scripts/diag.sh good_ts.ts 2>&1) || rc=$?
  [ "$rc" = 0 ] && [ -z "$out" ] || { echo "  ❌ FAIL 干净 .ts 应 rc0 零输出，实际 rc=$rc out=$out"; exit 1; }
  rc=0; out=$(bash scripts/diag.sh broken.ts 2>&1) || rc=$?
  [ "$rc" = 1 ] && [ -n "$out" ] || { echo "  ❌ FAIL 坏 .ts 应 rc1 带报错，实际 rc=$rc"; exit 1; }
  printf '%s' "$out" | grep -q 'broken.ts' || { echo "  ❌ FAIL 报错应含文件名（syntax-ts 全量路径可诊断性）"; exit 1; }
  printf 'enum E { A, B }\nconst v: E = E.A\n' > enum_ts.ts
  rc=0; out=$(bash scripts/diag.sh enum_ts.ts 2>&1) || rc=$?
  [ "$rc" = 0 ] && [ -z "$out" ] || { echo "  ❌ FAIL 合法 enum（strip-only 不支持）应 transform 回退后通过，实际 rc=$rc out=$out"; exit 1; }
  rm -f enum_ts.ts
  # 功能断言：加载真扩展，模拟 tool_result 事件（非仅 grep 存在性）
  cat > ext_probe.mjs <<EOF
const m = await import("file://$ROOT/.pi/extensions/harness-diag.ts")
let h
m.default({ on: (ev, fn) => { if (ev === "tool_result") h = fn } })
const ev = (o) => ({ type: "tool_result", toolCallId: "t1", isError: false, content: [{ type: "text", text: "ok" }], ...o })
const bad = await h(ev({ toolName: "edit", input: { path: "broken.sh" } }), {})
if (!(Array.isArray(bad?.content) && bad.content.length === 2 && String(bad.content[1].text).includes("harness-diag"))) { console.error("FAIL 坏文件编辑应注入诊断"); process.exit(1) }
if (String(bad.content[1].text).includes("broken.sh") === false) { console.error("FAIL 注入应含文件名"); process.exit(1) }
const good = await h(ev({ toolName: "write", input: { path: "clean.sh" } }), {})
if (good !== undefined) { console.error("FAIL 检查通过应零注入"); process.exit(1) }
const md = await h(ev({ toolName: "edit", input: { path: "f.md" } }), {})
if (md !== undefined) { console.error("FAIL 不受检扩展名应零开销返回"); process.exit(1) }
const errc = await h({ ...ev({ toolName: "edit", input: { path: "broken.sh" } }), isError: true }, {})
if (errc !== undefined) { console.error("FAIL isError 应跳过诊断"); process.exit(1) }
const nofile = await h(ev({ toolName: "edit", input: { path: "gone.ts" } }), {})
if (nofile === undefined) { console.error("FAIL 不存在文件应注入未完成而非假绿"); process.exit(1) }
console.log("ext-ok")
EOF
  node --experimental-strip-types --no-warnings ext_probe.mjs >/dev/null 2>&1 || { echo "  ❌ FAIL 扩展功能断言未通过（可先手跑 node ext_probe.mjs 看详情）"; exit 1; }
  # 超时半支回归钉（验收阻塞项）：临时慢 diag 载体（仅 $T 副本）→ 5s 预算内应 SIGTERM → 注入未完成
  cat > ext_probe2.mjs <<EOF
const m = await import("file://$ROOT/.pi/extensions/harness-diag.ts")
let h
m.default({ on: (ev, fn) => { if (ev === "tool_result") h = fn } })
const r = await h({ type: "tool_result", toolCallId: "t2", toolName: "edit", isError: false, input: { path: "clean.sh" }, content: [{ type: "text", text: "ok" }] }, {})
const t = String(r?.content?.[1]?.text ?? "")
if (!(t.includes("诊断未完成") && t.includes("超时"))) { console.error("FAIL 超时分支应注入诊断未完成+超时标注，实际: " + t); process.exit(1) }
console.log("timeout-ok")
EOF
  DIAG_KEEP=$(mktemp)   # 不用固定 /tmp 路径：并发会话互踩 + 残留文件让首行 cp 语义不可靠
  cp "$ROOT/scripts/diag.sh" "$DIAG_KEEP" && printf '#!/usr/bin/env bash\nsleep 8\n' > scripts/diag.sh
  node --experimental-strip-types --no-warnings ext_probe2.mjs >/dev/null 2>&1 || { echo "  ❌ FAIL 超时回归断言未通过"; cp "$DIAG_KEEP" scripts/diag.sh; exit 1; }
  cp "$DIAG_KEEP" scripts/diag.sh && rm -f "$DIAG_KEEP" ext_probe2.mjs
else
  echo "  （无 node 环境：跳过 .ts 正向与扩展功能断言，rc2 契约已验）"
fi
[ -s "$ROOT/.pi/extensions/harness-diag.ts" ] || { echo "  ❌ FAIL 缺 harness-diag.ts"; exit 1; }
grep -q 'tool_result' "$ROOT/.pi/extensions/harness-diag.ts" || { echo "  ❌ FAIL 未接 tool_result 事件"; exit 1; }
grep -q 'diag.sh' "$ROOT/.pi/extensions/harness-diag.ts" || { echo "  ❌ FAIL 扩展未引用 diag.sh（命令双实现=漂移源）"; exit 1; }
grep -q 'diag.sh' "$ROOT/.harness/checks.tsv" || { echo "  ❌ FAIL checks.tsv 未追加复用 diag.sh 的闸门行"; exit 1; }
rm -f ext_probe.mjs broken.ts good_ts.ts broken.sh clean.sh f.md
echo "  ✅ PASS diag-edit-feedback-loop"

echo "== T20: diag.tsv 多语言映射表（项目侧声明式接入）=="
mkdir -p .harness
# 无表 = 内置零回归（T19 同断言再钉一次关键路径）
rm -f .harness/diag.tsv
printf '#!/usr/bin/env bash\necho ok\n' > g2_clean.sh
rc=0; out=$(bash scripts/diag.sh g2_clean.sh 2>&1) || rc=$?
[ "$rc" = 0 ] && [ -z "$out" ] || { echo "  ❌ FAIL 无表时内置路径应同 9b8905c（rc0 零输出）"; exit 1; }
# 表行命令被执行；检查器缺失 rc2 fail-visible
printf '*.okx\ttrue\n*.missx\tnosuch-checker-xyz\n' > .harness/diag.tsv
touch q.okx q.missx
rc=0; out=$(bash scripts/diag.sh q.okx 2>&1) || rc=$?
[ "$rc" = 0 ] && [ -z "$out" ] || { echo "  ❌ FAIL 表行通过应 rc0，实际 rc=$rc out=$out"; exit 1; }
rc=0; out=$(bash scripts/diag.sh q.missx 2>&1) || rc=$?
[ "$rc" = 2 ] && printf '%s' "$out" | grep -q '诊断未完成' || { echo "  ❌ FAIL 检查器缺失应 rc2 诊断未完成，实际 rc=$rc out=$out"; exit 1; }
# 表命令 rc0 但输出非空 → FAIL（gofmt -l 类假绿防线)
printf '*.noisy\tprintf oops\n' > .harness/diag.tsv
touch q.noisy
rc=0; out=$(bash scripts/diag.sh q.noisy 2>&1) || rc=$?
[ "$rc" = 1 ] && printf '%s' "$out" | grep -q 'oops' || { echo "  ❌ FAIL 输出即失败语义应 rc1 带输出，实际 rc=$rc out=$out"; exit 1; }
# 表覆盖内置（坏 .sh 被表 true 放行 = 内置 bash -n 未执行）
printf '*.sh\ttrue\n' > .harness/diag.tsv
printf 'if true\n' > g2_broken.sh
rc=0; out=$(bash scripts/diag.sh g2_broken.sh 2>&1) || rc=$?
[ "$rc" = 0 ] || { echo "  ❌ FAIL 表同 glob 应优先覆盖内置，实际 rc=$rc out=$out"; exit 1; }
# 多 glob 命中取表序首行（次行不执行）
printf '*.dupx\ttrue\n*.dupx\tprintf second-wins\n' > .harness/diag.tsv
touch q.dupx
rc=0; out=$(bash scripts/diag.sh q.dupx 2>&1) || rc=$?
[ "$rc" = 0 ] && ! printf '%s' "$out" | grep -q second-wins || { echo "  ❌ FAIL 应首行生效次行不执行，实际 rc=$rc out=$out"; exit 1; }
# 坏行 = 本轮 rc2 带行号；底层失败时 rc1 与行号提示并存；内置不被击穿
printf '*.bad \nbroken-no-tab\n*.goodx\ttrue\n' > .harness/diag.tsv
touch q.goodx
rc=0; out=$(bash scripts/diag.sh q.goodx 2>&1) || rc=$?
[ "$rc" = 2 ] && printf '%s' "$out" | grep -q 'diag.tsv' || { echo "  ❌ FAIL 坏行应降 rc2 并提示表文件，实际 rc=$rc out=$out"; exit 1; }
printf '%s' "$out" | grep -qE '第[ 0-9,]+行|line' || { echo "  ❌ FAIL 坏行提示应含行号，实际: $out"; exit 1; }
# 后半支：底层失败 rc1 与坏行提示并存；内置规则不被坏行击穿
printf '*.sh\tfalse\nbroken-no-tab\n' > .harness/diag.tsv
rc=0; out=$(bash scripts/diag.sh g2_clean.sh 2>&1) || rc=$?
[ "$rc" = 1 ] && printf '%s' "$out" | grep -q '坏行' || { echo "  ❌ FAIL rc1 应与坏行提示并存（表覆盖内置+坏行共存），实际 rc=$rc out=$out"; exit 1; }
printf 'broken-no-tab\n' > .harness/diag.tsv
rc=0; out=$(bash scripts/diag.sh g2_broken.sh 2>&1) || rc=$?
[ "$rc" = 1 ] && printf '%s' "$out" | grep -q '坏行' || { echo "  ❌ FAIL 坏行表下内置仍照常 FAIL（rc1+提示），实际 rc=$rc out=$out"; exit 1; }
printf '# comment only\n' > .harness/diag.tsv
rc=0; out=$(bash scripts/diag.sh g2_clean.sh 2>&1) || rc=$?
[ "$rc" = 0 ] && [ -z "$out" ] || { echo "  ❌ FAIL 全注释表应等同无表（内置路径）"; exit 1; }
# 文件名带空格：经 $FILE 尾参传递不破（test -f 伪命令验证引用完整性）
printf '*.spacex\ttest -f\n' > .harness/diag.tsv
touch "a b.spacex"
rc=0; out=$(bash scripts/diag.sh "a b.spacex" 2>&1) || rc=$?
[ "$rc" = 0 ] || { echo "  ❌ FAIL 空格文件名尾参传递应 rc0，实际 rc=$rc out=$out"; exit 1; }
rm -f "a b.spacex"
# 功能级：真扩展——无表匹配且非内置→零注入零执行；表命中→执行
echo ok > plain.md
printf '*.probex\ttouch .probe-ran\n' > .harness/diag.tsv
touch v.probex
rm -f .probe-ran
if command -v node >/dev/null 2>&1; then
cat > ext_probe4.mjs <<EOF
const fs = await import("node:fs")
const m = await import("file://$ROOT/.pi/extensions/harness-diag.ts")
let h
m.default({ on: (ev, fn) => { if (ev === "tool_result") h = fn } })
const ev = (p) => ({ type: "tool_result", toolCallId: "t4", toolName: "edit", isError: false, input: { path: p }, content: [{ type: "text", text: "ok" }] })
const md = await h(ev("plain.md"), {})
if (md !== undefined) { console.error("FAIL 不受检文件应零注入"); process.exit(1) }
if (fs.existsSync(".probe-ran")) { console.error("FAIL 不受检文件不得执行表命令（marker 缺席断言）"); process.exit(1) }
const px = await h(ev("v.probex"), {})
if (px !== undefined) { console.error("FAIL 表行通过应零注入，实际: " + JSON.stringify(px)); process.exit(1) }
if (!fs.existsSync(".probe-ran")) { console.error("FAIL 表命中应执行声明命令（marker 未生成）"); process.exit(1) }
console.log("table-ok")
EOF
node --experimental-strip-types --no-warnings ext_probe4.mjs >/dev/null 2>&1 || { echo "  ❌ FAIL 表功能断言未通过（可手跑 node ext_probe4.mjs）"; exit 1; }
else
  echo "  （无 node 环境：跳过表功能探针，sh 层断言已覆盖表语义）"
fi
# 防线：受检判定单源——扩展内禁止再现扩展名清单
[ -s "$ROOT/scripts/diag.sh" ]
grep -q 'diag.tsv' "$ROOT/scripts/diag.sh" || { echo "  ❌ FAIL diag.sh 未读 diag.tsv（表入口缺失）"; exit 1; }
grep -q 'diag.sh' "$ROOT/.pi/extensions/harness-diag.ts" || { echo "  ❌ FAIL 扩展未接 diag.sh"; exit 1; }
grep -qE '\(sh\|bash\|ts\)' "$ROOT/.pi/extensions/harness-diag.ts" && { echo "  ❌ FAIL 扩展残留扩展名清单（受检判定应单源在 diag.sh）"; exit 1; } || true
grep -q 'diag.tsv' "$ROOT/USAGE.md" || { echo "  ❌ FAIL USAGE.md 缺表用法节"; exit 1; }
rm -f .harness/diag.tsv ext_probe4.mjs g2_clean.sh g2_broken.sh plain.md v.probex q.okx q.missx q.noisy q.dupx q.goodx .probe-ran
echo "  ✅ PASS diag-tsv-multilang-table"

echo "== T21: checkpoint 回合快照/恢复（大重构保险丝）=="
mkdir -p .harness/checkpoints
grep -qx '.harness/checkpoints/' .gitignore 2>/dev/null || echo '.harness/checkpoints/' >> .gitignore   # 快照产物自身不得入树（否则每次 snap 都改树→增量永假；且 tracked 后触发 restore P0 链）
[ -e .git ] || { echo "  ❌ FAIL T21 依赖测试仓 git（T5 已建）"; exit 1; }
echo v1 > rfile.txt && echo gone > gone.txt && git add rfile.txt gone.txt && git commit -qm ck-base
# snap 首次：产生 revs 行 + ref
out=$(bash scripts/checkpoint.sh snap tA) || { echo "  ❌ FAIL 首 snap 应成功: $out"; exit 1; }
T1N=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
[ -s .harness/checkpoints/revs.tsv ] || { echo "  ❌ FAIL snap 应写 revs.tsv"; exit 1; }
git for-each-ref refs/harness-checkpoint | grep -q "checkpoint/$T1N$" || { echo "  ❌ FAIL snap 应建 refs/harness-checkpoint/${T1N}（GC 安全）"; exit 1; }
# 增量：无变化再 snap → 零新行零新 ref
n0=$(wc -l < .harness/checkpoints/revs.tsv | tr -d ' ')
bash scripts/checkpoint.sh snap tA2 >/dev/null || { echo "  ❌ FAIL 无变化 snap 应 rc0(skip)"; exit 1; }
[ "$(wc -l < .harness/checkpoints/revs.tsv | tr -d ' ')" = "$n0" ] || { echo "  ❌ FAIL 无变化不得产生新快照（增量）"; exit 1; }
# 变化后 snap tB：含新建未跟踪文件
printf 'v2\n' > rfile.txt && rm gone.txt && echo brand > created_after.txt
out=$(bash scripts/checkpoint.sh snap tB) || { echo "  ❌ FAIL 第二 snap 应成功"; exit 1; }
T2N=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
[ "$T2N" != "$T1N" ] || { echo "  ❌ FAIL 变化后应新回合号"; exit 1; }
SNAP2_TREE=$(git rev-parse "refs/harness-checkpoint/$T2N^{tree}")
git ls-tree -r --name-only "$SNAP2_TREE" | grep -qx created_after.txt || { echo "  ❌ FAIL 快照必须含未跟踪新建文件（stash create 盲区——机制关键点）"; exit 1; }
# 预览：无 --yes 零落改动 + 报影响面（含快照外文件清单）
printf 'v3\n' > rfile.txt
out=$(bash scripts/checkpoint.sh restore "$T1N") || { echo "  ❌ FAIL 预览应 rc0: $out"; exit 1; }
grep -q v3 rfile.txt || { echo "  ❌ FAIL 无 --yes 不得改动工作区"; exit 1; }
printf '%s' "$out" | grep -q 'created_after.txt' || { echo "  ❌ FAIL 预览应列快照外新建文件（保守语义）: $out"; exit 1; }
# 真恢复：tA 内容还原+删失文件找回；快照后新建不删；历史/refs 零变化
ncommit=$(git rev-list --count HEAD)
bash scripts/checkpoint.sh restore "$T1N" --yes >/dev/null 2>&1 || { echo "  ❌ FAIL 恢复应成功"; exit 1; }
grep -qx v1 rfile.txt || { echo "  ❌ FAIL 恢复后 rfile 应为 tA 内容 v1"; exit 1; }
[ -f gone.txt ] || { echo "  ❌ FAIL 删失文件 gone.txt 应被找回"; exit 1; }
[ -f created_after.txt ] || { echo "  ❌ FAIL 快照后新建文件应保留（只列不删）"; exit 1; }
[ "$(git rev-list --count HEAD)" = "$ncommit" ] || { echo "  ❌ FAIL 恢复不得改写 commit 历史"; exit 1; }
# 错回合：明确报错+列可用回合，零部分恢复
if out=$(bash scripts/checkpoint.sh restore 999 2>&1); then echo "  ❌ FAIL 不存在回合应 rc1"; exit 1; fi
printf '%s' "$out" | grep -qE "$T1N|$T2N" || { echo "  ❌ FAIL 报错应列可用回合: $out"; exit 1; }
# 保留上限：KEEP=3 连造 5 快照→ ref≤3 行≤3（内联 env，不污染后续用例）
for i in 1 2 3 4 5; do echo "k$i" > keepfile.txt; CHECKPOINT_KEEP=3 bash scripts/checkpoint.sh snap "keep$i" >/dev/null || { echo "  ❌ FAIL keep snap 应成功"; exit 1; }; done
refc=$(git for-each-ref refs/harness-checkpoint | wc -l | tr -d ' ')
revc=$(wc -l < .harness/checkpoints/revs.tsv | tr -d ' ')
[ "$refc" -le 3 ] && [ "$revc" -le 3 ] || { echo "  ❌ FAIL 保留上限应裁 refs+索引至≤3，实际 ref=$refc rev=$revc"; exit 1; }
rm -f .harness/checkpoints/revs.tsv
# mark-fail → status fail-visible
bash scripts/checkpoint.sh mark-fail "boom-probe" >/dev/null
bash scripts/checkpoint.sh status 2>&1 | grep -q 'boom-probe' || { echo "  ❌ FAIL status 应暴露上次失败（不冒充正常）"; exit 1; }
bash scripts/checkpoint.sh snap tC >/dev/null && bash scripts/checkpoint.sh status 2>&1 | grep -q '无失败' || { echo "  ❌ FAIL 成功 snap 后应清失败态"; exit 1; }
rm -f .harness/checkpoints/revs.tsv
# 非 git 目录明确报错（须仓库外独立目录：$T 内子目录仍属 $T worktree，rev-parse 会命中父仓）
NG=$(mktemp -d)
rc=0; (cd "$NG" && bash "$T/scripts/checkpoint.sh" snap >/dev/null 2>&1) || rc=$?
rmdir "$NG"
[ "$rc" = 1 ] || { echo "  ❌ FAIL 非 git 仓库 snap 应 rc1 报错，实际 rc=$rc"; exit 1; }
# QA P2-N1 钉：临时去掉 .gitignore 的 checkpoints 行后 snap，快照树仍不得含 .harness/checkpoints（exclude pathspec 双保险）
sed -i.bak '\|.harness/checkpoints/|d' .gitignore && printf 'x\n' > selfpollute.txt
bash scripts/checkpoint.sh snap n1-guard >/dev/null
git ls-tree -r --name-only "$(git for-each-ref --count=1 --sort=-creatordate --format='%(refname)' refs/harness-checkpoint)" | grep -q '.harness/checkpoints' && { echo "  ❌ FAIL 快照树含自身产物（无 ignore 时自污染→增量永假）"; exit 1; }
mv .gitignore.bak .gitignore
rm -f selfpollute.txt
# QA P0/P2 回归钉：①快照后新建且已 git add 的文件 restore 不得删（含索引保留）；②git rm 双删的文件须连索引找回
printf 's1\n' > p0.txt && git add p0.txt && git commit -qm p0-base
out=$(bash scripts/checkpoint.sh snap p0A); P0T=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
printf 'precious\n' > added_after.txt && git add added_after.txt
printf 'changed\n' > p0.txt
prev=$(bash scripts/checkpoint.sh restore "$P0T")
printf '%s' "$prev" | grep -q 'added_after.txt' || { echo "  ❌ FAIL 预览应列已跟踪的快照后新建文件"; exit 1; }
bash scripts/checkpoint.sh restore "$P0T" --yes >/dev/null 2>&1 || { echo "  ❌ FAIL P0 场景 restore 应成功"; exit 1; }
grep -qx precious added_after.txt || { echo "  ❌ FAIL P0：快照后新建且已 staged 的文件被 restore 删除（树驱动机制必须杜绝）"; exit 1; }
git ls-files | grep -qx added_after.txt || { echo "  ❌ FAIL 已 staged 新文件的索引态应保持"; exit 1; }
grep -qx s1 p0.txt || { echo "  ❌ FAIL P0 场景 p0.txt 应还原 s1"; exit 1; }
printf 'gem\n' > grrm.txt && git add grrm.txt && git commit -qm grrm-base
out=$(bash scripts/checkpoint.sh snap gA); GT=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
git rm -q grrm.txt
bash scripts/checkpoint.sh restore "$GT" --yes >/dev/null 2>&1 || { echo "  ❌ FAIL git rm 场景 restore 应成功"; exit 1; }
[ -f grrm.txt ] || { echo "  ❌ FAIL P2：git rm 双删的文件未被找回"; exit 1; }
git ls-files | grep -qx grrm.txt || { echo "  ❌ FAIL P2：找回的文件应重新登记索引（恢复到删除前态）"; exit 1; }
rm -f .harness/checkpoints/revs.tsv
# 功能级：真扩展 turn_end → 自动 snap（单源验证，无内联）
if command -v node >/dev/null 2>&1 && node --experimental-strip-types -e "" >/dev/null 2>&1; then
  rm -f .harness/checkpoints/revs.tsv
  git rm -q -r --cached .harness/checkpoints >/dev/null 2>&1 || true
  cat > ck_probe.mjs <<EOF
const fs = await import("node:fs")
const m = await import("file://$ROOT/.pi/extensions/harness-checkpoint.ts")
let cmd, te
m.default({
  on: (ev, fn) => { if (ev === "turn_end") te = fn },
  registerCommand: (name, def) => { if (name === "restore") cmd = def },
  exec: async () => ({ stdout: "", code: 0 }),
})
if (!te || !cmd) { console.error("FAIL 未接 turn_end/未注册 /restore（双入口）"); process.exit(1) }
await te({ type: "turn_end", turnIndex: 41, message: {}, toolResults: [], messageEntryId: "e", toolResultEntryIds: [] }, { cwd: "$(pwd)" })
if (!fs.existsSync(".harness/checkpoints/revs.tsv")) { console.error("FAIL turn_end 应自动 snap"); process.exit(1) }
const revs1 = fs.readFileSync(".harness/checkpoints/revs.tsv", "utf8")
revs1.includes("prompt turn 41") || (console.error("FAIL turnIndex 应进 label"), process.exit(1))
// 回归钉：下一 prompt 的 turnIndex 归零/重复不得覆盖既有快照（键=脚本单调序）
fs.writeFileSync("p1_seed.txt", "next prompt\n")
await te({ type: "turn_end", turnIndex: 41, message: {}, toolResults: [], messageEntryId: "f", toolResultEntryIds: [] }, { cwd: "$(pwd)" })
const lines = fs.readFileSync(".harness/checkpoints/revs.tsv", "utf8").trim().split("\n")
if (lines.length !== 2) { console.error("FAIL 同 turnIndex 新改动应新增快照行而非覆盖，实际行数 " + lines.length); process.exit(1) }
const keys = lines.map((l) => l.split("\t")[0])
if (keys[0] === keys[1]) { console.error("FAIL 单调序号重复：" + keys); process.exit(1) }
fs.unlinkSync("p1_seed.txt")
console.log("ckpt-ok")
EOF
  node --experimental-strip-types --no-warnings ck_probe.mjs >/dev/null 2>&1 || { echo "  ❌ FAIL 扩展 turn_end/restore 功能断言未通过（可手跑 node ck_probe.mjs）"; exit 1; }
  rm -f ck_probe.mjs
else
  echo "  （无 node 环境：跳过扩展功能探针，脚本层断言已覆盖机制）"
fi
# 防线：单源+入口+文档+.gitignore
[ -s "$ROOT/.pi/extensions/harness-checkpoint.ts" ] || { echo "  ❌ FAIL 缺 harness-checkpoint.ts"; exit 1; }
grep -q 'checkpoint.sh' "$ROOT/.pi/extensions/harness-checkpoint.ts" || { echo "  ❌ FAIL 扩展未引用 checkpoint.sh（命令双实现=漂移源）"; exit 1; }
grep -qE 'commit-tree|update-ref' "$ROOT/.pi/extensions/harness-checkpoint.ts" && { echo "  ❌ FAIL 扩展内联快照命令（应单源脚本）"; exit 1; } || true
grep -q '.harness/checkpoints' "$ROOT/.gitignore" || { echo "  ❌ FAIL .gitignore 未追加快照目录"; exit 1; }
git -C "$ROOT" check-ignore -q .harness/checkpoints/revs.tsv || { echo "  ❌ FAIL 真实仓 check-ignore 未生效"; exit 1; }
grep -q 'restore' "$ROOT/USAGE.md" || { echo "  ❌ FAIL USAGE 缺 /restore 用法"; exit 1; }
rm -f rfile.txt gone.txt created_after.txt keepfile.txt
echo "  ✅ PASS checkpoint-turn-rollback"

echo
echo "== T22: checkpoint 边角修复——tracked sidecar/撞号避让/报数对账/子目录锚定=="
mkdir -p .harness/checkpoints
grep -qx '.harness/checkpoints/' .gitignore 2>/dev/null || echo '.harness/checkpoints/' >> .gitignore
# T21 探针遗留的 refs 故意不清——撞号探针需要存活旧 ref（revs 已被 T21 末尾删除，从空索引重建正是撞号现场）

# sidecar 钉：快照时未跟踪文件被删→找回后仍不得入索引（未跟踪收窄语义；已跟踪 git rm 连索引找回由 T21 grrm 钉保持）
printf 't22\n' > nrm.txt && git add nrm.txt && git commit -qm t22-base
printf 'wild\n' > wildfile.txt            # 故意留白的工作垃圾（未跟踪）
printf 'keepme\n' > link_target.txt && ln -s link_target.txt linkfile.txt   # 未跟踪符号链接：找回禁穿写（重定向跟链接会改到目标，T21 暴露的真实危害）
out=$(bash scripts/checkpoint.sh snap s-untr); SU=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
SU_TREE=$(git rev-parse "refs/harness-checkpoint/$SU^{tree}")   # 撞号块用：最早 ref 的树指纹（覆盖事故直接露馅）
rm -f wildfile.txt linkfile.txt && printf 'dirty\n' >> nrm.txt
prev=$(bash scripts/checkpoint.sh restore "$SU")
printf '%s' "$prev" | grep -q '未跟踪' || { echo "  ❌ FAIL 预览应披露按未跟踪找回语义: $prev"; exit 1; }
bash scripts/checkpoint.sh restore "$SU" --yes >/dev/null 2>&1 || { echo "  ❌ FAIL sidecar 场景 restore 应成功"; exit 1; }
grep -qx wild wildfile.txt || { echo "  ❌ FAIL 快照时未跟踪文件应找回内容"; exit 1; }
if git ls-files | grep -qx wildfile.txt; then echo "  ❌ FAIL P2-N2：快照时未跟踪文件被找回后进索引（sidecar 收窄失效，git commit -a 会被带垃圾）"; exit 1; fi
git status --porcelain | grep -q '^?? wildfile.txt' || { echo "  ❌ FAIL 找回文件应保持未跟踪态"; exit 1; }
grep -qx t22 nrm.txt || { echo "  ❌ FAIL 已跟踪文件应照常还原"; exit 1; }
[ -L linkfile.txt ] || { echo "  ❌ FAIL 未跟踪符号链接应找回为链接（非普通文件）"; exit 1; }
grep -qx keepme link_target.txt || { echo "  ❌ FAIL 穿写事故钉：链接目标内容不得被找回过程篡改"; exit 1; }

# 降级：跟踪清单缺失（老快照）restore 不得报错，且须声明降级（旧行为=全连索引）
rm -f .harness/checkpoints/tracked.*.lst
printf 'gem2\n' > wildfile.txt
out=$(bash scripts/checkpoint.sh snap s-old); SO=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
rm -f .harness/checkpoints/tracked.*.lst
printf 'gone2\n' > needback.txt && bash scripts/checkpoint.sh snap s-old2 >/dev/null
rm -f needback.txt
out=$(bash scripts/checkpoint.sh restore "$SO" --yes 2>/dev/null) || { echo "  ❌ FAIL 清单缺失时应降级成功而非报错"; exit 1; }
printf '%s' "$out" | grep -q '降级' || { echo "  ❌ FAIL 降级路径必须声明（不静默沿用旧行为）: $out"; exit 1; }

# AC② 撞号自增避让：revs 手删后重 snap 不得覆盖旧 ref（合法恢复动作→保旧让新）
printf 'x1\n' > col.txt
out=$(bash scripts/checkpoint.sh snap c1); C1T=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
C1TREE=$(git rev-parse "refs/harness-checkpoint/$C1T^{tree}") || { echo "  ❌ FAIL c1 快照 ref 应可解析（撞号避让的前提是旧 ref 存活）"; exit 1; }
[ -n "$C1TREE" ] || { echo "  ❌ FAIL c1 快照 tree 哈希为空"; exit 1; }
printf 'x2\n' > col.txt
out=$(bash scripts/checkpoint.sh snap c2); C2T=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
rm -f .harness/checkpoints/revs.tsv
printf 'x3\n' > col.txt
out=$(bash scripts/checkpoint.sh snap c3); C3T=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
if [ "$C3T" = "$C1T" ] || [ "$C3T" = "$C2T" ] || [ "$C3T" = "$SU" ]; then echo "  ❌ FAIL 撞号应自增避让，实际重复编号 $C3T"; exit 1; fi
[ "$(git rev-parse "refs/harness-checkpoint/$SU^{tree}")" = "$SU_TREE" ] || { echo "  ❌ FAIL 撞号不得覆盖旧快照（revs 手删后首号 ref 被静默改写，历史丢失）"; exit 1; }
bash scripts/checkpoint.sh restore "$C1T" >/dev/null || { echo "  ❌ FAIL 被撞旧快照应仍可预览"; exit 1; }
# 钉：撞号同树=复用分支（确定性构造：revs 末行+1 的位置埋一个与 C1 同 commit 的 ref）→ 走统一尾部（revs append + ref 零新增）
LAST=$(awk -F'\t' 'END{print $1}' .harness/checkpoints/revs.tsv)
TARGET=$((LAST + 1))
bash scripts/checkpoint.sh restore "$C1T" --yes >/dev/null 2>&1
git update-ref "refs/harness-checkpoint/$TARGET" "$(git rev-parse "refs/harness-checkpoint/$C1T")"
refs_before=$(git for-each-ref refs/harness-checkpoint | wc -l | tr -d ' ')
out=$(bash scripts/checkpoint.sh snap c-reuse) || { echo "  ❌ FAIL 同树复用 snap 应成功: $out"; exit 1; }
printf '%s' "$out" | grep -q '撞号同树' || { echo "  ❌ FAIL 同树撞号应命中复用分支: $out"; exit 1; }
[ "$(git for-each-ref refs/harness-checkpoint | wc -l | tr -d ' ')" = "$refs_before" ] || { echo "  ❌ FAIL 复用路径零新 ref"; exit 1; }
grep -q 'c-reuse' .harness/checkpoints/revs.tsv || { echo "  ❌ FAIL 复用应 append revs 行（索引自愈非静默）"; exit 1; }
git update-ref -d "refs/harness-checkpoint/$TARGET"

# AC③ 报数对账：git mv 的 R 行计入还原数、新路径进保留清单（固定场景探钉精确值）
printf 'm1\n' > mvA.txt && git add mvA.txt && git commit -qm mv-base
out=$(bash scripts/checkpoint.sh snap mv0); MV0=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
git mv mvA.txt mvB.txt
prev=$(bash scripts/checkpoint.sh restore "$MV0")
printf '%s' "$prev" | grep -q 'mvB.txt' || { echo "  ❌ FAIL R 行新路径应进保留清单（改名产物不得消失）"; exit 1; }
NREAL=$(git diff --name-status "refs/harness-checkpoint/$MV0" | grep -cE '^(M|D|T|R|C)' || true)
printf '%s' "$prev" | grep -qE "(^|[^0-9])${NREAL} 处改动/删失" || { echo "  ❌ FAIL 报数与清单不对账（实测 ${NREAL}，R 行漏计？）: $prev"; exit 1; }
git diff --name-status "refs/harness-checkpoint/$MV0" | grep -q '^R' || { echo "  ❌ FAIL git mv 未产生 R 行（场景前提失效）"; exit 1; }
bash scripts/checkpoint.sh restore "$MV0" --yes >/dev/null 2>&1 || { echo "  ❌ FAIL mv 场景 restore 应成功"; exit 1; }
[ -f mvA.txt ] || { echo "  ❌ FAIL 改名前的快照路径应被找回"; exit 1; }
[ -f mvB.txt ] || { echo "  ❌ FAIL 改名产物应保留（只列不删红线）"; exit 1; }

# 钉：非 ASCII 路径在默认 git 配置下的找回链（本机 quotePath=false 会掩盖失配，故另加脚本层 quotePath 防线 grep）
printf '汉\n' > 中文文件.txt && git add 中文文件.txt && git commit -qm cjk
out=$(bash scripts/checkpoint.sh snap cjk); CJKT=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
git rm -q 中文文件.txt
bash scripts/checkpoint.sh restore "$CJKT" --yes >/dev/null 2>&1 || { echo "  ❌ FAIL CJK 路径 restore 应成功"; exit 1; }
grep -qx 汉 中文文件.txt || { echo "  ❌ FAIL CJK 文件内容应找回"; exit 1; }
git -c core.quotePath=false ls-files | grep -qx 中文文件.txt || { echo "  ❌ FAIL CJK 已跟踪文件应连索引找回"; exit 1; }
grep -q 'core.quotePath=false' scripts/checkpoint.sh || { echo "  ❌ FAIL quotePath 防线缺失（默认配置机器上非 ASCII 分类/找回全失配）"; exit 1; }
rm -f 中文文件.txt

# 复检 P0 钉：快照内文件路径、工作区变为非空目录（未跟踪内容在内）→ restore 必须预扫中止零改动，目录内容不得被删换
printf 'doc\n' > clash && out=$(bash scripts/checkpoint.sh snap clash)
CLT=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
rm -f clash && mkdir clash && printf 'precious\n' > clash/inner.txt
prev=$(bash scripts/checkpoint.sh restore "$CLT")
printf '%s' "$prev" | grep -q '类型冲突' || { echo "  ❌ FAIL 预览应披露文件↔目录类型冲突: $prev"; exit 1; }
rc=0; bash scripts/checkpoint.sh restore "$CLT" --yes >/dev/null 2>&1 || rc=$?
[ "$rc" != 0 ] || { echo "  ❌ FAIL P0：文件-目录冲突未中止（git restore 会静默删目录换文件，销毁未跟踪内容）"; exit 1; }
grep -qx precious clash/inner.txt || { echo "  ❌ FAIL 中止必须零改动：目录内未跟踪内容不得丢失"; exit 1; }
rm -r clash
# 终检 P2 钉：含双引号的病态文件名——预扫必须与销毁侧同用 NUL 清单（行读会被 C-引号化名骗过→目录销毁 P0 复活）
printf 'x\n' > 'we"ird.txt' && git add 'we"ird.txt' && git commit -qm wt && out=$(bash scripts/checkpoint.sh snap wt)
WT=$(printf '%s' "$out" | sed -n 's/.*turn=\([0-9]*\).*/\1/p')
rm 'we"ird.txt' && mkdir 'we"ird.txt' && printf 'keep\n' > 'we"ird.txt/in'
rc=0; bash scripts/checkpoint.sh restore "$WT" --yes >/dev/null 2>&1 || rc=$?
[ "$rc" != 0 ] || { echo "  ❌ FAIL 引号文件名+同名目录未拦：预扫行读被 C-引号化名欺骗，销毁 P0 在此路径复活"; exit 1; }
grep -qx keep 'we"ird.txt/in' || { echo "  ❌ FAIL 病态名场景目录内容必须幸存"; exit 1; }
rmdir 'we"ird.txt/in' && rmdir 'we"ird.txt'

# AC④ 子目录锚定：真扩展在仓库子目录触 turn_end → 快照必须落仓库根（禁静默建在子目录）
if command -v node >/dev/null 2>&1 && node --experimental-strip-types -e "" >/dev/null 2>&1; then
  rm -f .harness/checkpoints/revs.tsv
  mkdir -p sub22
  cat > ck22_probe.mjs <<EOF
const fs = await import("node:fs")
const m = await import("file://$ROOT/.pi/extensions/harness-checkpoint.ts")
let te
m.default({ on: (ev, fn) => { if (ev === "turn_end") te = fn }, registerCommand: () => {}, exec: async () => ({ stdout: "", code: 0 }) })
await te({ type: "turn_end", turnIndex: 3, message: {}, toolResults: [], messageEntryId: "a", toolResultEntryIds: [] }, { cwd: "$(pwd)/sub22" })
if (!fs.existsSync(".harness/checkpoints/revs.tsv")) { console.error("FAIL 子目录启动时快照未锚定仓库根（静默失效）"); process.exit(1) }
if (fs.existsSync("sub22/.harness")) { console.error("FAIL 快照产物错建到子目录"); process.exit(1) }
// 钉：工程目录≠git 根（git 根无脚本）→ 回退工作目录而非静默失效
const cp = await import("node:child_process")
fs.mkdirSync("outer/proj/scripts", { recursive: true })
cp.execSync("git init -q .", { cwd: "outer", stdio: "ignore" })
fs.copyFileSync("$(pwd)/scripts/checkpoint.sh", "outer/proj/scripts/checkpoint.sh")
await te({ type: "turn_end", turnIndex: 7, message: {}, toolResults: [], messageEntryId: "b", toolResultEntryIds: [] }, { cwd: "$(pwd)/outer/proj" })
if (!fs.existsSync("outer/proj/.harness/checkpoints/revs.tsv")) { console.error("FAIL git 根无脚本时应回退工作目录执行（嵌套布局回归性静默失效）"); process.exit(1) }
if (fs.existsSync("outer/.harness")) { console.error("FAIL 回退后仍错写 git 根"); process.exit(1) }
console.log("anchor-ok")
EOF
  node --experimental-strip-types --no-warnings ck22_probe.mjs >/dev/null 2>&1 || { echo "  ❌ FAIL 子目录锚定探针未通过（可手跑 node ck22_probe.mjs）"; exit 1; }
  rm -f ck22_probe.mjs
else
  echo "  （无 node 环境：跳过子目录锚定探针）"
fi
# 产物清理（沙箱内自洽，不碍真仓）
rm -f wildfile.txt nrm.txt col.txt mvB.txt needback.txt linkfile.txt link_target.txt
rm -f .harness/checkpoints/tracked.*.lst
echo "  ✅ PASS g3-followup-tickets"

echo "== T23: deliver Diagnostics 声明校验（诊断面闸门，节内口径）=="
release_gate_configs
printf 'smoke\ttrue\n' > .harness/checks.tsv
bash scripts/baseline.sh snap >/dev/null
mkdir -p .harness/tasks
cat > .harness/tasks/current.md <<'EOF'
# Task
demo 行为变更
# Scope
demo
# Acceptance Criteria
- AC1 demo
# Human Confirmation
- [x] 假设 1 | 用户回复：同意
EOF
rc=0; out=$(bash scripts/deliver.sh 2>&1) || rc=$?
[ "$rc" != 0 ] || { echo "  ❌ FAIL 缺 Diagnostics 节应阻塞"; exit 1; }
printf '%s' "$out" | grep -q 'Diagnostics' || { echo "  ❌ FAIL 阻塞提示应指明 Diagnostics 与修复指引: $out"; exit 1; }
cat > .harness/tasks/current.md <<'EOF'
# Task
demo 行为变更
# Diagnostics
# Human Confirmation
- [x] 假设 1 | 用户回复：同意
EOF
rc=0; out=$(bash scripts/deliver.sh 2>&1) || rc=$?
[ "$rc" != 0 ] || { echo "  ❌ FAIL Diagnostics 节空应阻塞"; exit 1; }
printf '%s' "$out" | grep -q 'Diagnostics 节为空' || { echo "  ❌ FAIL 空节阻塞提示应可辨识（消息断言加固）: $out"; exit 1; }
cat > .harness/tasks/current.md <<'EOF'
# Task
demo 行为变更
# Verification
- 豁免：无行为变更（节外字样，反例不得放行）
# Diagnostics
# Human Confirmation
- [x] 假设 1 | 用户回复：同意
EOF
rc=0; out=$(bash scripts/deliver.sh 2>&1) || rc=$?
[ "$rc" != 0 ] || { echo "  ❌ FAIL 节空+豁免字样在节外必须阻塞（限节内判定=防假绿）"; exit 1; }
printf '%s' "$out" | grep -q 'Diagnostics 节为空' || { echo "  ❌ FAIL 反例应走空节阻塞分支（归因可辨识）: $out"; exit 1; }
cat > .harness/tasks/current.md <<'EOF'
# Task
demo 行为变更
# Diagnostics
- 决策点：{输入,判定,依据,版本} demo
- 复现命令：bash tests/harness_test.sh
# Human Confirmation
- [x] 假设 1 | 用户回复：同意
EOF
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 节有内容应放行"; exit 1; }
cat > .harness/tasks/current.md <<'EOF'
# Task
demo 纯文档变更
# Diagnostics
- 豁免：无行为变更：纯文档
# Human Confirmation
- [x] 假设 1 | 用户回复：同意
EOF
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 节内合规豁免行应放行"; exit 1; }
rm -f .harness/tasks/current.md
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 无 current.md（Direct）路径行为不变应放行"; exit 1; }
# 防线存在性（仿 T14：防被静默移除 / 单源挂钩齐全）
grep -q 'DIAGNOSTICS-CHECK' scripts/deliver.sh || { echo "  ❌ FAIL deliver.sh 缺 DIAGNOSTICS-CHECK 防线标记"; exit 1; }
grep -q 'Diagnostics' .harness/tasks/task-template.md || { echo "  ❌ FAIL task-template 缺 Diagnostics 节（规范单源缺失）"; exit 1; }
grep -q '证据可定位性' "$ROOT/.pi/skills/code-review-expert/SKILL.md" || { echo "  ❌ FAIL code-review-expert 缺证据可定位性轴"; exit 1; }
grep -qE 'Diagnostics|证据可定位性' "$ROOT/.pi/agents/code-reviewer.md" || { echo "  ❌ FAIL code-reviewer agent 未挂钩新评审轴（运行时角色不自知）"; exit 1; }
[ "$(grep -c 'Diagnostics' "$ROOT/AGENTS.md")" -ge 2 ] || { echo "  ❌ FAIL AGENTS.md deliver 枚举两处（三段式 apply + 不变式 7）须同短语，遗漏=文档内漂移"; exit 1; }
echo "  ✅ PASS deliver-diagnostics-gate"

echo "== T24: 失败详情首轮捕获零重跑 + --quiet 全静默（引擎行为钉）=="
# 失败命令若为分钟级（如全量测试），旧引擎「判定丢弃输出 + 失败重跑取详情」= 双倍墙钟；
# 首轮捕获后详情零重跑。--quiet 承诺静默：汇总行/失败行/告警全抑制，只留退出码。
rm -f .runs2
printf 'boom\tprintf oops >&2; printf x >> .runs2; false\n' > .harness/checks.tsv
rc=0; out=$(bash scripts/verify.sh 2>&1) || rc=$?
[ "$rc" = 1 ] || { echo "  ❌ FAIL 失败项应 exit 1"; exit 1; }
echo "$out" | grep -q 'oops' || { echo "  ❌ FAIL 失败详情应来自首轮捕获（stderr 可见）"; exit 1; }
[ "$(wc -c < .runs2 | tr -d ' ')" = 1 ] || { echo "  ❌ FAIL 失败命令不得重跑取详情（应恰好执行 1 次）"; exit 1; }
outq=$(bash scripts/verify.sh --quiet 2>&1) || true
[ -z "$outq" ] || { echo "  ❌ FAIL --quiet 应全静默（含汇总/失败行）: $outq"; exit 1; }
rc=0; bash scripts/verify.sh --quiet >/dev/null 2>&1 || rc=$?
[ "$rc" = 1 ] || { echo "  ❌ FAIL --quiet 仅静默，不得绕退出码"; exit 1; }
# --quiet 全称承诺的反例（实证两处击穿）：空命令告警 / 空矩阵告警也必须静默，退出码不变
printf 'broken\n' > .harness/checks.tsv
rc=0; outg=$(bash scripts/verify.sh --quiet 2>&1) || rc=$?
[ "$rc" = 1 ] || { echo "  ❌ FAIL 空命令 --quiet 下仍应 exit 1"; exit 1; }
[ -z "$outg" ] || { echo "  ❌ FAIL --quiet 下空命令告警应静默: $outg"; exit 1; }
: > .harness/checks.tsv
rc=0; oute=$(bash scripts/verify.sh --quiet 2>&1) || rc=$?
[ "$rc" = 1 ] || { echo "  ❌ FAIL 空矩阵 --quiet 下仍应 exit 1"; exit 1; }
[ -z "$oute" ] || { echo "  ❌ FAIL --quiet 下空矩阵告警应静默: $oute"; exit 1; }
# 后台进程泄漏 stdout fd 不得挂死判定（命令替换管道要等所有写端关闭才返回）：
# 文件捕获路径 bash -c 一退即取 rc，泄漏的孤儿持有 fd 不影响返回，秒级收敛
printf 'leaky\t(sleep 30 & printf x); true\n' > .harness/checks.tsv
rc=0; t0=$SECONDS; outl=$(bash scripts/verify.sh 2>&1) || rc=$?
[ "$rc" = 0 ] && [ "$((SECONDS-t0))" -lt 5 ] || { echo "  ❌ FAIL 泄漏后台 fd 不应阻塞判定（rc=$rc 用时$((SECONDS-t0))s）: $outl"; exit 1; }
# 顺序纪律防线存在性（仿 T14：防被静默移除）——真仓 checks.tsv 须声明按失败暴露速度排序
grep -q '失败暴露速度' "$ROOT/.harness/checks.tsv" || { echo "  ❌ FAIL checks.tsv 缺顺序纪律声明（快检查在前、慢检查垫底）"; exit 1; }
echo "  ✅ PASS fail-detail-zero-rerun"

echo "== T25: deliver 顺序优化——合规/构建面 fail-fast 前置（消费侧实测钉）=="
release_gate_configs
# 探针检查记录 verify 是否被执行；旧版 verify 排 1/5——审批不全时先烧全量闸门才被阻塞。
# 新语义：HC 未齐 → 1/6 就阻塞，verify 探针不得落盘（纯文本判定零成本前置）。
printf 't25probe\ttouch .t25-ran\n' > .harness/checks.tsv
printf '# Task\ndemo\n# Human Confirmation\n- [ ] 待确认 | 用户回复：无\n' > .harness/tasks/current.md
rm -f .t25-ran
rc=0; bash scripts/deliver.sh >/dev/null 2>&1 || rc=$?
[ "$rc" = 1 ] || { echo "  ❌ FAIL 未勾选 HC 应阻塞 deliver"; exit 1; }
[ ! -e .t25-ran ] || { echo "  ❌ FAIL HC 预检应先于 verify 阻塞（fail-fast：探针不应被执行）"; exit 1; }
rm -f .harness/tasks/current.md
# 可选构建面 .harness/build-step.sh（语言中立钩子，消费者项目自填重构建命令）：失败=阻塞且不再跑 verify
printf 'exit 7\n' > .harness/build-step.sh
rc=0; out=$(bash scripts/deliver.sh 2>&1) || rc=$?
[ "$rc" = 1 ] || { echo "  ❌ FAIL 构建面失败应阻塞 deliver"; exit 1; }
echo "$out" | grep -q '构建面失败' || { echo "  ❌ FAIL 应打印构建面失败末尾详情: $out"; exit 1; }
[ ! -e .t25-ran ] || { echo "  ❌ FAIL 构建面失败时不得再跑 verify（重步骤前廉价失败）"; exit 1; }
printf 'touch .t25-built\n' > .harness/build-step.sh
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 构建面通过时 deliver 应放行"; exit 1; }
[ -e .t25-built ] || { echo "  ❌ FAIL 构建面钩子应被执行"; exit 1; }
[ -e .t25-ran ] || { echo "  ❌ FAIL 构建面过后应继续 verify 全量闸门"; exit 1; }
# 启用判定须容忍缩进（旧判定只认行首非空白，缩进命令被静默跳过 = 假绿面）
printf '  touch .t25-indent\n' > .harness/build-step.sh
rm -f .t25-ran
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 缩进命令构建面应启用且通过"; exit 1; }
[ -e .t25-indent ] || { echo "  ❌ FAIL 缩进命令也应启用构建面（静默跳过=假绿面）"; exit 1; }
rm -f .harness/build-step.sh .t25-built .t25-ran .t25-indent
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 无 build-step.sh 应跳过构建面（存量消费者零改动兼容）"; exit 1; }
echo "  ✅ PASS deliver-fail-fast-order"

echo "== T26: npm 发布白名单覆盖全部 .harness 配置（发布物卫生钉）=="
# files 白名单对 ignore 规则优先（.npmignore 实测无效），显式枚举是唯一可信源；
# 新增配置文件忘进白名单 = 消费者拿不到整套闸门配置且无任何报错。
is_template_repo() { command -v node >/dev/null 2>&1 && [ "$(node -p "require('$ROOT/package.json').name" 2>/dev/null)" = "pi-coding-harness" ]; }
if is_template_repo; then
  node -e '
  const fs=require("fs"),path=require("path");
  const root=process.argv[1];
  const files=JSON.parse(fs.readFileSync(path.join(root,"package.json"))).files||[];
  const skip=/^(baseline|checkpoints|verify-cache.*|gate-log\.tsv|current\.md|archive)$/;   // gate-log=本地遥测（gitignored），与 verify-cache 同豁免口径
  let missing=[];
  for(const d of [".harness",".harness/tasks"]){
    for(const f of fs.readdirSync(path.join(root,d),{withFileTypes:true})){
      if(!f.isFile()||skip.test(f.name))continue;
      if(!files.includes(d+"/"+f.name))missing.push(d+"/"+f.name);
    }
  }
  if(missing.length){console.error("  白名单缺失: "+missing.join(", "));process.exit(1)}
  ' "$ROOT" || { echo "  ❌ FAIL .harness 配置未全覆盖进 package.json files（新增配置必须同步白名单）"; exit 1; }
  # 反向钉：运行时态不得在 files 枚举里（防白名单退回整目录 ".harness"）
  node -e '
  const fs=require("fs"),path=require("path");
  const files=JSON.parse(fs.readFileSync(path.join(process.argv[1],"package.json"))).files||[];
  if(files.includes(".harness")){console.error("  files 退回整目录 .harness：本地态会随发布物漏出");process.exit(1)}
  ' "$ROOT" || { echo "  ❌ FAIL files 禁止整目录收录 .harness"; exit 1; }
  echo "  ✅ PASS npm-files-harness-coverage"
else
  echo "  （非模板仓：跳过发布白名单覆盖探针）"
fi

echo "== T27: tools/install.sh 消费者白名单安装（永不覆盖既有文件 + 不发模板私有物 + 开箱全绿）=="
# 背景：旧安装法 cp -r 全拷会覆盖消费者 README/LICENSE/package.json，并泄入模板私有物
# （assets 648K、CHANGELOG/.github/tools）与本仓踩坑记忆（M000 检测本仓考卷结构，消费者必红）。
# 模板专属探针：消费者仓不发 tools/（这本身就是白名单断言的一部分），缺失即跳过。
if [ ! -f "$ROOT/tools/install.sh" ]; then
  echo "  （非模板仓：无 tools/install.sh，跳过安装器探针）"
else
FAKE=$(mktemp -d)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
echo 'my-project README DO-NOT-TOUCH' > "$FAKE/README.md"
echo 'my own AGENTS KEEP-ME' > "$FAKE/AGENTS.md"
echo 'custom-ignore' > "$FAKE/.gitignore"
mkdir -p "$FAKE/.pi/extensions" && echo 'keep-custom' > "$FAKE/.pi/extensions/mine.ts"
bash "$ROOT/tools/install.sh" "$FAKE" >/dev/null || { echo "  ❌ FAIL 合法 git 仓应安装成功"; rm -rf "$FAKE"; exit 1; }
grep -q DO-NOT-TOUCH "$FAKE/README.md" || { echo "  ❌ FAIL 不得覆盖消费者既有 README"; rm -rf "$FAKE"; exit 1; }
grep -q KEEP-ME "$FAKE/AGENTS.md" || { echo "  ❌ FAIL 既有 AGENTS.md 应跳过保原文件"; rm -rf "$FAKE"; exit 1; }
grep -q keep-custom "$FAKE/.pi/extensions/mine.ts" || { echo "  ❌ FAIL 既有扩展文件不得被动"; rm -rf "$FAKE"; exit 1; }
for f in scripts/verify.sh scripts/taskid-leak.sh .pi/extensions/harness-guard.ts .harness/checks.tsv .harness/memory.tsv .harness/tasks/task-template.md USAGE.md; do
  [ -e "$FAKE/$f" ] || { echo "  ❌ FAIL 安装缺少 $f"; rm -rf "$FAKE"; exit 1; }
done
[ -e "$FAKE/docs/harness-design.md" ] || { echo "  ❌ FAIL 安装缺少 docs/harness-design.md（USAGE 原理外指目标）"; rm -rf "$FAKE"; exit 1; }
for junk in CHANGELOG.md package.json assets .github tools README.en.md .harness/tasks/archive LICENSE SECURITY.md; do
  [ -e "$FAKE/$junk" ] && { echo "  ❌ FAIL 模板私有物 $junk 不应进消费者仓"; rm -rf "$FAKE"; exit 1; }
done
# 开箱考卷：模板耦合项不得预置为启用（README.md 引用、本仓踩坑记忆）；harness-test 套件默认启用（模板专属格自跳过）
grep '^arch-no-claude-residue' "$FAKE/.harness/checks.tsv" | grep -q 'README.md' && { echo "  ❌ FAIL 开箱考卷的残留检查不该扫消费者 README.md"; rm -rf "$FAKE"; exit 1; }
grep -qE '^harness-test[[:space:]]+bash tests/harness_test\.sh' "$FAKE/.harness/checks.tsv" || { echo "  ❌ FAIL harness-test 在消费者仓应默认启用（套件随引擎同步，模板格自跳过）"; rm -rf "$FAKE"; exit 1; }
[ -s "$FAKE/.harness/memory.tsv" ] && { echo "  ❌ FAIL 消费者 memory 应从空开始（既有条目是本仓历史）"; rm -rf "$FAKE"; exit 1; }
# .gitignore 追加而非替换：既有内容在 + 运行态行恰一条
grep -q custom-ignore "$FAKE/.gitignore" || { echo "  ❌ FAIL .gitignore 不得被覆盖"; rm -rf "$FAKE"; exit 1; }
[ "$(grep -c 'verify-cache' "$FAKE/.gitignore")" = 1 ] || { echo "  ❌ FAIL 运行态 ignore 行应恰一条"; rm -rf "$FAKE"; exit 1; }
# 非 git 目标拒绝
NG=$(mktemp -d)
bash "$ROOT/tools/install.sh" "$NG" >/dev/null 2>&1 && { echo "  ❌ FAIL 非 git 仓应拒绝安装"; rm -rf "$FAKE" "$NG"; exit 1; }
# 幂等重跑：rc 0 且 ignore 行不翻倍
bash "$ROOT/tools/install.sh" "$FAKE" >/dev/null || { echo "  ❌ FAIL 重跑应幂等成功"; rm -rf "$FAKE" "$NG"; exit 1; }
# 同版钉幂等重跑：零提示噪声（E_PIN_MISMATCH 只在版本不一致时出）
FAKE2_OUT=$(bash "$ROOT/tools/install.sh" "$FAKE" 2>&1)
echo "$FAKE2_OUT" | grep -q E_PIN_MISMATCH && { echo "  ❌ FAIL 同版钉重跑不应提示 E_PIN_MISMATCH"; rm -rf "$FAKE" "$NG"; exit 1; }
[ "$(grep -c 'verify-cache' "$FAKE/.gitignore")" = 1 ] || { echo "  ❌ FAIL 重跑不得重复追加"; rm -rf "$FAKE" "$NG"; exit 1; }
# 评审层依赖随包声明：fresh 装机模板 settings.json 落位且含钉版；重跑后恰一条（已声明不重复追加）
[ -f "$FAKE/.pi/settings.json" ] || { echo "  ❌ FAIL 装机缺 .pi/settings.json（评审层依赖声明模板）"; rm -rf "$FAKE" "$NG"; exit 1; }
grep -q '"npm:pi-subagents@' "$FAKE/.pi/settings.json" || { echo "  ❌ FAIL settings.json 缺 npm:pi-subagents 钉版条目"; rm -rf "$FAKE" "$NG"; exit 1; }
[ "$(grep -c 'pi-subagents@' "$FAKE/.pi/settings.json")" = 1 ] || { echo "  ❌ FAIL 重跑不得重复追加 packages 条目"; rm -rf "$FAKE" "$NG"; exit 1; }
# 第三方包自动装落目标 .pi/npm/，必为未跟踪噪声 → 运行态 ignore 行恰一条（幂等，同上口径）
[ "$(grep -cxF '.pi/npm/' "$FAKE/.gitignore")" = 1 ] || { echo "  ❌ FAIL .gitignore 应含且仅含一行 .pi/npm/ 运行态 ignore"; rm -rf "$FAKE" "$NG"; exit 1; }
# 既有自定义 settings.json：合入钉版且其余字段原样保留（用户域文件禁毁字段）
SM=$(mktemp -d); git -C "$SM" init -q
mkdir -p "$SM/.pi" && printf '{\n  "model": "KEEP-MODEL",\n  "packages": ["npm:other-pkg"]\n}\n' > "$SM/.pi/settings.json"
bash "$ROOT/tools/install.sh" "$SM" >/dev/null || { echo "  ❌ FAIL 既有 settings.json 消费者应安装成功"; rm -rf "$FAKE" "$NG" "$SM"; exit 1; }
grep -q KEEP-MODEL "$SM/.pi/settings.json" || { echo "  ❌ FAIL 合并不得丢自定义字段"; rm -rf "$FAKE" "$NG" "$SM"; exit 1; }
grep -q 'npm:other-pkg' "$SM/.pi/settings.json" || { echo "  ❌ FAIL 既有 packages 条目应保留"; rm -rf "$FAKE" "$NG" "$SM"; exit 1; }
grep -q '"npm:pi-subagents@' "$SM/.pi/settings.json" || { echo "  ❌ FAIL 钉版声明应合入既有 packages"; rm -rf "$FAKE" "$NG" "$SM"; exit 1; }
# 已声明同名作用域（@gotgenes/pi-subagents）：视同已声明，文件字节不变（尊重用户自钉）
GD=$(mktemp -d); git -C "$GD" init -q
mkdir -p "$GD/.pi" && printf '{"packages": ["@gotgenes/pi-subagents"]}\n' > "$GD/.pi/settings.json"
cp "$GD/.pi/settings.json" "$GD/.orig.json"
GD_OUT=$(bash "$ROOT/tools/install.sh" "$GD" 2>&1) || { echo "  ❌ FAIL 已声明作用域消费者应安装成功"; rm -rf "$FAKE" "$NG" "$SM" "$GD"; exit 1; }
cmp -s "$GD/.pi/settings.json" "$GD/.orig.json" || { echo "  ❌ FAIL 已声明条目应跳过改写（不重复追加）"; rm -rf "$FAKE" "$NG" "$SM" "$GD"; exit 1; }
echo "$GD_OUT" | grep -q E_PIN_MISMATCH || { echo "  ❌ FAIL 作用域条目与模板钉版不一致应点名 E_PIN_MISMATCH"; rm -rf "$FAKE" "$NG" "$SM" "$GD"; exit 1; }
# 异版自钉（npm:pi-subagents@0.80.0 ≠ 模板 0.91.0）：提示不静默、不改写、条目数不变
MP=$(mktemp -d); git -C "$MP" init -q
mkdir -p "$MP/.pi" && printf '{"packages": ["npm:pi-subagents@0.80.0"]}\n' > "$MP/.pi/settings.json"
cp "$MP/.pi/settings.json" "$MP/.orig.json"
MP_OUT=$(bash "$ROOT/tools/install.sh" "$MP" 2>&1) || { echo "  ❌ FAIL 异版自钉消费者应安装成功"; rm -rf "$FAKE" "$NG" "$SM" "$GD" "$MP"; exit 1; }
cmp -s "$MP/.pi/settings.json" "$MP/.orig.json" || { echo "  ❌ FAIL 异版自钉应尊重用户不改写"; rm -rf "$FAKE" "$NG" "$SM" "$GD" "$MP"; exit 1; }
[ "$(grep -c 'pi-subagents@' "$MP/.pi/settings.json")" = 1 ] || { echo "  ❌ FAIL 异版自钉不得追加第二条"; rm -rf "$FAKE" "$NG" "$SM" "$GD" "$MP"; exit 1; }
echo "$MP_OUT" | grep -q E_PIN_MISMATCH || { echo "  ❌ FAIL 异版自钉应点名 E_PIN_MISMATCH"; rm -rf "$FAKE" "$NG" "$SM" "$GD" "$MP"; exit 1; }
# 钉版提取正则收紧：无版本裸名不得被提取（防 npm:pi-subagents-* 前缀误中）
PIN_PROBE=$(printf '{"packages": ["npm:pi-subagents-extra@1.0", "npm:pi-subagents"]}\n' | sed -nE 's/.*"(npm:pi-subagents@[^"]*)".*/\1/p' | head -1)
[ -z "$PIN_PROBE" ] || { echo "  ❌ FAIL 钉版提取应仅匹配带 @版本 条目（误提取: ${PIN_PROBE}）"; rm -rf "$FAKE" "$NG" "$SM" "$GD" "$MP"; exit 1; }
# 非法 JSON：不改写不毁文件，装机成功但点名 E_SETTINGS_MALFORMED（fail-visible，人工裁决）
BD=$(mktemp -d); git -C "$BD" init -q
mkdir -p "$BD/.pi" && printf '{ oops not json\n' > "$BD/.pi/settings.json"
cp "$BD/.pi/settings.json" "$BD/.orig.json"
BD_OUT=$(bash "$ROOT/tools/install.sh" "$BD" 2>&1) || { echo "  ❌ FAIL 非法 settings.json 应降级提示而非阻断装机"; rm -rf "$FAKE" "$NG" "$SM" "$GD" "$BD" "$MP"; exit 1; }
echo "$BD_OUT" | grep -q E_SETTINGS_MALFORMED || { echo "  ❌ FAIL 非法 settings.json 应点名 E_SETTINGS_MALFORMED"; rm -rf "$FAKE" "$NG" "$SM" "$GD" "$BD" "$MP"; exit 1; }
echo "$BD_OUT" | grep -q '严格 JSON' || { echo "  ❌ FAIL E_SETTINGS_MALFORMED 提示应说明需严格 JSON（处置可照做）"; rm -rf "$FAKE" "$NG" "$SM" "$GD" "$BD" "$MP"; exit 1; }
cmp -s "$BD/.pi/settings.json" "$BD/.orig.json" || { echo "  ❌ FAIL 非法 settings.json 禁止改写"; rm -rf "$FAKE" "$NG" "$SM" "$GD" "$BD"; exit 1; }
rm -rf "$SM" "$GD" "$MP" "$BD"
# 装完开箱 verify 全绿（通用闸门+空 memory，零红起步；套件自身全绿由显式格另钉，
# 此处临时注释 harness-test 避免每组装机场景嵌套全量——考卷默认启用面由 T37 钉）
( cd "$FAKE" && sed -E -i.bak 's/^harness-test/# harness-test/' .harness/checks.tsv && rm -f .harness/checks.tsv.bak )
( cd "$FAKE" && bash scripts/verify.sh --quiet ) || { echo "  ❌ FAIL 消费者开箱 verify 应全绿"; rm -rf "$FAKE" "$NG"; exit 1; }
rm -rf "$FAKE" "$NG"
echo "  ✅ PASS installer-whitelist"
fi

echo "== T28: taskid-leak 闸门——任务编号不出任务文档域（architecture.md §5.3，消费者项目实锤）=="
FAKE=$(mktemp -d)
OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/.harness/tasks" "$FAKE/src" "$FAKE/examples" "$FAKE/scripts"
cp "$ROOT/scripts/taskid-leak.sh" "$FAKE/scripts/"
printf '# ZQ9 重启快进\n\n## ZQ9b 分型\n' > "$FAKE/.harness/tasks/ROADMAP.md"
# 红1：标识符泄漏（去分隔小写形）
printf 'fn zq9_helper() {}\n' > "$FAKE/src/lib.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 标识符含任务编号应被抓"; exit 1; }
grep -q 'src/lib.rs' "$OUT" || { echo "  ❌ FAIL 命中未定位到文件"; exit 1; }
# 红2：文件名泄漏
: > "$FAKE/examples/chain_zq9b_probe.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 文件名含任务编号应被抓"; exit 1; }
grep -q 'chain_zq9b_probe' "$OUT" || { echo "  ❌ FAIL 文件名命中未列出"; exit 1; }
unlink "$FAKE/examples/chain_zq9b_probe.rs"
# 红3：注释前缀泄漏（大写原形）
printf '/// ZQ9（观测）：链头心跳累计\nfn hb() {}\n' > "$FAKE/src/lib.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 注释前缀任务编号应被抓"; exit 1; }
grep -q 'ZQ9' "$OUT" || { echo "  ❌ FAIL 注释命中未列出"; exit 1; }
# 红4：噪声前置不挤掉真泄漏（head 先于过滤的时序洞）
{ for i in 1 2 3 4 5 6 7 8; do echo "var ZQ9X${i} = 1;"; done; echo 'metrics["zq9_latency"]'; } > "$FAKE/src/noise.rs"
printf 'fn restart_fastforward() {}\n' > "$FAKE/src/lib.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 噪声上下文不得掩盖词边界命中"; exit 1; }
grep -q 'zq9_latency' "$OUT" || { echo "  ❌ FAIL 真泄漏行未列出（噪声挤占）"; exit 1; }
unlink "$FAKE/src/noise.rs"
# 红5：边界拼接形（S4FastForward 式）
printf 'fn ZQ9Probe() {}\n' > "$FAKE/src/camel.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 拼接形任务编号应被抓"; exit 1; }
grep -q 'ZQ9Probe' "$OUT" || { echo "  ❌ FAIL 拼接形命中未列出"; exit 1; }
# 绿0：纯数字延续不是拼接形（A12/U128 型数值/类型名不误报；字母延续 ZQ9Probe 上面红5已钉）
printf 'let v = zq9123 + ZQ900;\n' > "$FAKE/src/num.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 纯数字延续不应按拼接形报：$(head -3 "$OUT")"; exit 1; }
unlink "$FAKE/src/num.rs"
# 绿1：领域语言命名
printf '/// 链头心跳累计（重启快进后仍单调）\nfn heartbeat_from_chain_head() {}\n' > "$FAKE/src/lib.rs"
unlink "$FAKE/src/camel.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 领域命名应全绿：$(head -3 "$OUT")"; exit 1; }
# 绿2：路径限定豁免——历史文件放行，同 ID 新文件仍红
printf 'fn zq9_legacy() {}\n' > "$FAKE/src/legacy.rs"
printf '# 历史资产\nZQ9\tsrc/legacy.rs\nZQ9b\tsrc/legacy.rs\n' > "$FAKE/.harness/taskid-allow.txt"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 历史文件豁免应放行：$(head -3 "$OUT")"; exit 1; }
printf 'fn zq9_modern() {}\n' > "$FAKE/src/modern.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 豁免路径不得外溢到新文件"; exit 1; }
grep -q 'modern.rs' "$OUT" || { echo "  ❌ FAIL 新文件命中未列出"; exit 1; }
unlink "$FAKE/src/legacy.rs"
# 绿3：裸 ID 全域豁免 + 内置 P0–P3 跳过 + 非首 token 不进注册表（契约边界，声明与实现对齐）
printf '## P0 阻塞清单\n\n## 待办 ZQ9c 非首token\n' > "$FAKE/.harness/tasks/EXTRA.md"
printf 'int P0_flag;\nfn zq9c_offregistry() {}\n' > "$FAKE/src/prio.rs"
printf '# 全域撞名\nZQ9\nZQ9b\n' > "$FAKE/.harness/taskid-allow.txt"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 全域豁免+P0跳过应绿：$(head -3 "$OUT")"; exit 1; }
# 绿4：注册表空（新仓零起步；防假绿靠上面五组红例）
unlink "$FAKE/.harness/tasks/ROADMAP.md"
unlink "$FAKE/.harness/tasks/EXTRA.md"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 注册表空应静默过"; exit 1; }
[ -s "$OUT" ] && { echo "  ❌ FAIL 静默过不得有输出（silent 口径）"; exit 1; }
unlink "$OUT"
rm -rf "$FAKE"
echo "  ✅ PASS taskid-leak（标识符/文件名/注释/噪声前置/拼接形五红 + 领域命名/路径豁免/全域豁免/空注册表四绿）"

echo "== T29: npm 一行入口——发布薄壳装出完整闭环（bin 声明/包内就位/失败语义/幂等不覆盖/开箱全绿）=="
# 背景：npm 路径此前只到"预览版"，完整闭环要求另开终端 git clone——安装转化断点。
# 本组钉：bin 声明与包名同名（npx 自动解析）；tarball 内含入口；从解包目录执行入口
# = install.sh 同语义（薄壳不吞错）；失败路径非 0；重跑幂等不覆盖既有文件。
if ! is_template_repo || ! command -v npm >/dev/null 2>&1; then
  echo "  （非模板仓或无 npm：跳过一行入口探针）"
else
  ENTRY=$(node -p "const b=require('$ROOT/package.json').bin; (typeof b==='object'? b['pi-coding-harness'] : b) || ''" 2>/dev/null || echo '')
  [ -n "$ENTRY" ] && [ -f "$ROOT/$ENTRY" ] || { echo "  ❌ FAIL package.json 未声明与包名同名的 bin 或入口文件不存在（npx -y pi-coding-harness 无法自动解析）"; exit 1; }
  head -1 "$ROOT/$ENTRY" | grep -q '^#!/usr/bin/env bash' || { echo "  ❌ FAIL 入口缺 bash shebang（npx 直接 exec 需 shebang）"; exit 1; }
  # 发布物卫生——入口与 install.sh 真实进包（dry-run 清单，不依赖发布动作）
  PACK=$(cd "$ROOT" && npm pack --dry-run 2>&1 || true)   # npm notice 行走 stderr，合并捕获
  echo "$PACK" | grep -q 'install\.sh' || { echo "  ❌ FAIL npm pack 清单缺 tools/install.sh（files 白名单漂移）"; exit 1; }
  echo "$PACK" | grep -q 'install-entry\.sh' || { echo "  ❌ FAIL npm pack 清单缺入口脚本"; exit 1; }
  # 模拟 npm 安装布局：真打包→解包→从包目录执行入口（不读仓库路径，钉"发布后可用"）
  PKGTGZ=$( (cd "$ROOT" && npm pack --pack-destination "$T") 2>/dev/null | tail -1)
  [ -f "$T/$PKGTGZ" ] || { echo "  ❌ FAIL npm pack 本地产包失败"; exit 1; }
  mkdir -p "$T/pkg" && tar -xzf "$T/$PKGTGZ" -C "$T/pkg"
  PKG_ENTRY="$T/pkg/package/$ENTRY"
  [ -f "$PKG_ENTRY" ] || { echo "  ❌ FAIL 解包后入口不在 $ENTRY"; exit 1; }
  # npm 安装将 bin 链入 node_modules/.bin/包名：经符号链接调用时 shebang 解析路径不变——
  # 入口必须自行解链定位 install.sh（实测：不解链则误进缺文件分支报错）
  BINDIR="$T/pkg/node_modules/.bin"
  mkdir -p "$BINDIR" && ln -sf "../../package/$ENTRY" "$BINDIR/pi-coding-harness"
  BRCT=0; "$BINDIR/pi-coding-harness" >/dev/null 2>&1 || BRCT=$?
  [ "$BRCT" -eq 1 ] || { echo "  ❌ FAIL 经 .bin 符号链接无参调用应报用法退 1，实 rc=${BRCT}（解链失败会退进缺文件分支）"; exit 1; }
  "$BINDIR/pi-coding-harness" 2>&1 | grep -q '用法' || { echo "  ❌ FAIL 符号链接调用未进用法分支（入口未解链，install.sh 定位失败）"; exit 1; }
  # 合法 git 目标，入口一行装出完整闭环（机构清单含五扩展/八 skill/两子代理）
  FAKE=$(mktemp -d)
  git -C "$FAKE" init -q
  git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
  echo 'entry DO-NOT-TOUCH' > "$FAKE/README.md"
  ( cd "$FAKE" && git add README.md && git commit -qm init ) >/dev/null
  bash "$PKG_ENTRY" "$FAKE" >/dev/null || { echo "  ❌ FAIL 入口对合法 git 仓应安装成功"; rm -rf "$FAKE"; exit 1; }
  for f in scripts/verify.sh scripts/deliver.sh .pi/extensions/harness-guard.ts .pi/extensions/harness-stop.ts .pi/skills/propose/SKILL.md .pi/agents/qa.md .harness/checks.tsv .harness/tasks/task-template.md AGENTS.md USAGE.md docs/harness-design.md; do
    [ -e "$FAKE/$f" ] || { echo "  ❌ FAIL 入口安装缺少 ${f}（闭环机构不完整）"; rm -rf "$FAKE"; exit 1; }
  done
  grep -q DO-NOT-TOUCH "$FAKE/README.md" || { echo "  ❌ FAIL 入口安装不得覆盖既有 README"; rm -rf "$FAKE"; exit 1; }
  # 失败路径非 0 + 薄壳不吞错（与直调 install.sh 退出码对拍一致）
  NG=$(mktemp -d)
  RC_ENTRY=0; RC_DIRECT=0
  bash "$PKG_ENTRY" "$NG" >/dev/null 2>&1 || RC_ENTRY=$?
  bash "$T/pkg/package/tools/install.sh" "$NG" >/dev/null 2>&1 || RC_DIRECT=$?
  [ "$RC_ENTRY" -ne 0 ] || { echo "  ❌ FAIL 非 git 目标入口应非 0 退出"; rm -rf "$FAKE" "$NG"; exit 1; }
  [ "$RC_ENTRY" = "$RC_DIRECT" ] || { echo "  ❌ FAIL 薄壳吞/改错：入口 rc=${RC_ENTRY} ≠ 直调 rc=${RC_DIRECT}（对拍偏差）"; rm -rf "$FAKE" "$NG"; exit 1; }
  # 目录不存在路径也对拍：规格复现命令钉了双失败路径（不存在目录/非 git），测试不得缺半
  RC_ENTRY=0; RC_DIRECT=0
  bash "$PKG_ENTRY" "$T/nope-not-here" >/dev/null 2>&1 || RC_ENTRY=$?
  bash "$T/pkg/package/tools/install.sh" "$T/nope-not-here" >/dev/null 2>&1 || RC_DIRECT=$?
  [ "$RC_ENTRY" -ne 0 ] || { echo "  ❌ FAIL 不存在目录入口应非 0 退出"; rm -rf "$FAKE" "$NG"; exit 1; }
  [ "$RC_ENTRY" = "$RC_DIRECT" ] || { echo "  ❌ FAIL 不存在目录路径薄壳吞/改错：rc=${RC_ENTRY} ≠ 直调 rc=${RC_DIRECT}"; rm -rf "$FAKE" "$NG"; exit 1; }
  ( bash "$PKG_ENTRY" >/dev/null 2>&1 ) && { echo "  ❌ FAIL 无参应非 0 并给用法"; rm -rf "$FAKE" "$NG"; exit 1; }
  # 幂等重跑 rc 0 且已装文件字节不变（cksum 而非 md5：BSD/GNU 双可移植）
  SUM1=$( cd "$FAKE" && find . -type f ! -path './.git/*' -exec cksum {} \; | sort | cksum | awk '{print $1"_"$2}' )
  bash "$PKG_ENTRY" "$FAKE" >/dev/null || { echo "  ❌ FAIL 入口重跑应幂等成功"; rm -rf "$FAKE" "$NG"; exit 1; }
  SUM2=$( cd "$FAKE" && find . -type f ! -path './.git/*' -exec cksum {} \; | sort | cksum | awk '{print $1"_"$2}' )
  [ "$SUM1" = "$SUM2" ] || { echo "  ❌ FAIL 入口重跑改动已装文件（非幂等）"; rm -rf "$FAKE" "$NG"; exit 1; }
  # 开箱全绿：入口装出的项目内 verify 直接绿（等价 clone+install.sh 的硬证据；套件嵌套同上规避）
  ( cd "$FAKE" && sed -E -i.bak 's/^harness-test/# harness-test/' .harness/checks.tsv && rm -f .harness/checks.tsv.bak )
  ( cd "$FAKE" && bash scripts/verify.sh --quiet ) || { echo "  ❌ FAIL 入口安装后开箱 verify 应全绿"; rm -rf "$FAKE" "$NG"; exit 1; }
  rm -rf "$FAKE" "$NG"
  echo "  ✅ PASS npm-one-line-entry"
fi

echo "== T30: HC 判定单源——audit 等价矩阵 + 调用方接线 + 展示侧口径同步 =="
release_gate_configs
mkdir -p .harness/tasks
# 等价矩阵基准：2026-12-11 判定逻辑收敛单源前，对当时各实现逐格采样钉住；
# 分叉格（实现间结论不同的样本）一律按更严侧留档——闸门只收紧不放松。
audit_case() { # $1样本名 $2内容(printf %b，NOFILE=不建文件) $3期望pending $4期望noreply $5期望rc
  local nm="$1" body="$2" ep="$3" en="$4" er="$5" rc=0 out
  if [ "$body" = "NOFILE" ]; then rm -f .harness/tasks/current.md; else printf '%b' "$body" > .harness/tasks/current.md; fi
  out=$(bash scripts/tasklist.sh --audit) || rc=$?
  [ "$rc" = "$er" ] || { echo "  ❌ FAIL audit ${nm} rc=${rc} ≠ 期望 ${er}：$(printf '%s' "$out" | head -2)"; exit 1; }
  printf '%s\n' "$out" | grep -qx "pending=$ep" || { echo "  ❌ FAIL audit ${nm} 未勾选计数≠${ep}：$(printf '%s' "$out" | head -2)"; exit 1; }
  printf '%s\n' "$out" | grep -qx "noreply=$en" || { echo "  ❌ FAIL audit ${nm} 无证据计数≠${en}：$(printf '%s' "$out" | head -2)"; exit 1; }
}
audit_case s1 '# Human Confirmation\n- [ ] a 未勾\n' 1 0 1
audit_case s2 '# Human Confirmation\n- [x] a | 用户回复：同意\n' 0 0 0
audit_case s3 '# Human Confirmation\n- [x] a | 用户回复：   \n' 0 1 1
audit_case s4 '# Human Confirmation\n- [x] a | 用户回复: ok\n' 0 0 0
audit_case s6 '# Task\nx\n# Human Confirmation\n- [x] a | 用户回复：同意\n# Verification\n- [x] 执行自勾无证据\n' 0 0 0
audit_case s7 '# Human Confirmation\n## 小节\n- [x] a 无证据但小节标题复位\n' 0 0 0
audit_case s8 '# Human Confirmation\n- [ ]x畸形无空格\n' 1 0 1
audit_case s9 '# Human Confirmation\r\n- [x] a | 用户回复：同意\r\n' 0 0 0
audit_case s10 'NOFILE' 0 0 0
audit_case s11 '' 0 0 0
audit_case s12 '# Human Confirmation\n- [X] a 大写无证据\n' 0 1 1
# 分叉格（历史实现间结论不同，统一取更严侧）：
audit_case s13 '# human confirmation\n- [x] a 节名小写无证据\n' 0 1 1   # 节名大小写不敏感：小写标题同样进 HC 节判定
audit_case s14 '# Human Confirmation\n- [x] a | 用户回复: ok 以及 用户回复：\n' 0 1 1   # 同行混用半/全角冒号：按首个全角冒号后的内容判证据
audit_case s15 '# Human Confirmation\n- [x] a | 用户回复：\n' 0 1 1   # 证据完全缺失=无证据
audit_case s16 '# Human Confirmation\n- [x]a 勾选侧无空格\n' 0 1 1   # 勾选行匹配不要求行内空格（与未勾侧同口径）
# 混合格：违规原行随 audit 输出原样附带（供调用方直接呈报）
audit_case sm '# Human Confirmation\n- [ ] u 未勾\n- [x] v 无证据\n' 1 1 1
printf '%s\n' "$(bash scripts/tasklist.sh --audit)" | grep -qxF -- '- [x] v 无证据' || { echo "  ❌ FAIL audit 应原样附无证据行"; exit 1; }
# 展示侧口径同步（统一后畸形行也进注入清单——旧行为漏计）
printf '%b' '- [ ]x畸形\n' > .harness/tasks/current.md
printf '%s\n' "$(bash scripts/tasklist.sh)" | grep -qx 'pending=1' || { echo "  ❌ FAIL 展示侧应同步统一后口径"; exit 1; }
# 调用方接线：引用单源，不再复刻判定（提示文案中的「用户回复」字面串保留，存在钉由 T14 守）
grep -q -- '--audit' "$ROOT/scripts/deliver.sh" || { echo "  ❌ FAIL deliver 未调用单源 audit"; exit 1; }
grep -q 'NO_REPLY=' "$ROOT/scripts/deliver.sh" && { echo "  ❌ FAIL deliver 残留第二份判定 awk"; exit 1; } || true
grep -q -- '--audit' "$ROOT/.pi/extensions/harness-guard.ts" || { echo "  ❌ FAIL harness-guard 未调用单源 audit"; exit 1; }
grep -q 'inHC' "$ROOT/.pi/extensions/harness-guard.ts" && { echo "  ❌ FAIL harness-guard 残留第三份判定循环"; exit 1; } || true
# used-then-imported 静态钉：被使用的 node API 标识符必须同现于 import 行——漏 import 抛出的
#   ReferenceError 会被 try/catch 静默吞掉，strip-types 语法检查与存在性 grep 均不报
for fn in readFileSync statSync execFileSync; do
  if grep -q "${fn}(" "$ROOT/.pi/extensions/harness-guard.ts"; then
    grep -E '^[[:space:]]*import' "$ROOT/.pi/extensions/harness-guard.ts" | grep -q "${fn}" || { echo "  ❌ FAIL ${fn} 被使用但未导入（运行时 ReferenceError 会被 try/catch 静默吞）"; exit 1; }
  fi
done
# deliver 端到端：无证据勾选阻塞且原因可定位；畸形行阻塞（统一后）；完整审批放行
printf '# Task\nGET user\n# Diagnostics\n- 复现：tests\n# Human Confirmation\n- [x] a | 用户回复：   \n' > .harness/tasks/current.md
if bash scripts/deliver.sh >/dev/null 2>&1; then echo "  ❌ FAIL 无证据勾选应阻塞 deliver"; exit 1; fi
bash scripts/deliver.sh 2>&1 | grep -q '无用户回复证据' || { echo "  ❌ FAIL 阻塞文案缺可定位原因"; exit 1; }
printf '# Task\nGET user\n# Diagnostics\n- 复现：tests\n# Human Confirmation\n- [ ]x畸形\n' > .harness/tasks/current.md
bash scripts/deliver.sh >/dev/null 2>&1 && { echo "  ❌ FAIL 畸形未勾行应阻塞 deliver（统一后口径）"; exit 1; }
printf '# Task\nGET user\n# Diagnostics\n- 复现：tests\n# Human Confirmation\n- [x] a | 用户回复：同意\n' > .harness/tasks/current.md
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 完整审批应放行 deliver"; exit 1; }
rm -f .harness/tasks/current.md
# guard 运行态五态钉：静态 grep 全绿 ≠ 运行时可用——最小桩包剥 pi 依赖后加载真扩展执行 handler（T19 同款桩法）
if command -v node >/dev/null 2>&1; then
  mkdir -p ext-stub/node_modules/@earendil-works/pi-coding-agent
  printf '{"name":"@earendil-works/pi-coding-agent","version":"0.0.0","type":"module","main":"index.js"}' > ext-stub/node_modules/@earendil-works/pi-coding-agent/package.json
  printf 'export const isToolCallEventType = (n, e) => !!e && (e.name === n || e.toolName === n);\nexport default {};\n' > ext-stub/node_modules/@earendil-works/pi-coding-agent/index.js
  cp "$ROOT/.pi/extensions/harness-guard.ts" ext-stub/harness-guard.ts
  cat > ext-stub/probe.mjs <<'EOF'
import { writeFileSync, unlinkSync, renameSync } from "node:fs"
const m = await import("./harness-guard.ts")
let h
m.default({ on: (ev, fn) => { if (ev === "tool_call") h = fn } })
const ev = { toolName: "edit", input: { path: "src/app.ts" } }
const HC = "# Task\nx\n# Human Confirmation\n"
const fail = (msg) => { console.error(msg); process.exit(1) }
try {
  writeFileSync(".harness/tasks/current.md", HC + "- [ ] a 未勾\n")
  const r1 = await h(ev, {})
  if (r1?.block !== true || !r1.reason.includes("HC-GATE")) fail("FAIL 未勾选应拦截")
  writeFileSync(".harness/tasks/current.md", HC + "- [x] a 无证据\n")
  const r1b = await h(ev, {})
  if (r1b?.block !== true || !r1b.reason.includes("未通过条目") || !r1b.reason.includes("无证据")) fail("FAIL 无证据勾选应拦截并附违规原行")
  writeFileSync(".harness/tasks/current.md", HC + "- [x] a | 用户回复：同意\n")
  if ((await h(ev, {})) !== undefined) fail("FAIL 完整审批应放行源码编辑")
  unlinkSync(".harness/tasks/current.md")
  if ((await h(ev, {})) !== undefined) fail("FAIL 无 current.md（Direct）应放行")
  writeFileSync(".harness/tasks/current.md", HC + "- [x] a | 用户回复：同意\n")
  renameSync("scripts/tasklist.sh", "scripts/tasklist.sh.gone")
  const r4 = await h(ev, {})
  if (!(r4?.block === true && r4.reason.includes("HC_AUDIT_UNAVAILABLE"))) fail("FAIL 判定面不可用应 fail-closed 并给修复码")
  renameSync("scripts/tasklist.sh.gone", "scripts/tasklist.sh")
  writeFileSync(".harness/tasks/current.md", HC + "- [ ] a 未勾\n")
  if ((await h({ toolName: "edit", input: { path: "f.md" } }, {})) !== undefined) fail("FAIL 文档路径不应触发判定/拦截")
  console.log("guard-runtime-ok")
} finally {
  try { renameSync("scripts/tasklist.sh.gone", "scripts/tasklist.sh") } catch {}
}
EOF
  node --experimental-strip-types --no-warnings ext-stub/probe.mjs >/dev/null 2>&1 || { echo "  ❌ FAIL guard 运行态五态断言未通过（可先手跑 node ext-stub/probe.mjs 看详情）"; exit 1; }
  rm -f .harness/tasks/current.md
else
  echo "  （无 node 环境：跳过 guard 运行态探针——静态钉与 deliver 端到端仍判）"
fi
echo "  ✅ PASS hc-audit-single-source"

echo "== T31: hygiene 增量卫生闸——本批新增行的流程坐标渗漏拦截（deliver 挂钩）=="
# 背景：§5.3 只机械扫任务编号首 token；决策号/评审对话号渗注释同属流程坐标，同一坑第二次后上闸
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/tests" "$FAKE/.harness/tasks"
cp "$ROOT/scripts/hygiene.sh" "$FAKE/scripts/"
printf '{"name":"pi-coding-harness"}\n' > "$FAKE/package.json"   # 模板仓标记：未跟踪全量面仅在模板仓启用
printf '#!/usr/bin/env bash\necho ok\n' > "$FAKE/scripts/clean.sh"
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# 红1：tracked 新增行带形态（评审对话号）
printf '# 修了个报错 评审 P1 回灌\n' >> "$FAKE/scripts/clean.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL tracked 新增行含流程坐标应 FAIL"; exit 1; }
grep -q 'scripts/clean.sh' "$OUT" || { echo "  ❌ FAIL 命中未定位到文件"; exit 1; }
git -C "$FAKE" checkout -- scripts/clean.sh
# 绿1：干净新增放行
printf '# 报错文本包含文件名以便定位\n' >> "$FAKE/scripts/clean.sh"
( cd "$FAKE" && bash scripts/hygiene.sh ) || { echo "  ❌ FAIL 自包含注释应放行：$(cat "$OUT")"; exit 1; }
# 红2：未跟踪新文件全量扫描
printf '# 实现见规格 AC2 口径\n' > "$FAKE/scripts/fresh.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >/dev/null 2>&1 ) && { echo "  ❌ FAIL 未跟踪新文件含流程坐标应 FAIL"; exit 1; }
# 绿5：消费者态（无模板仓标记）未跟踪面跳过——安装器拷出的机构副本不得当本批新增误拦
mv "$FAKE/package.json" "$FAKE/package.json.hold"
( cd "$FAKE" && bash scripts/hygiene.sh ) || { echo "  ❌ FAIL 非模板仓未跟踪面应静默跳过"; exit 1; }
mv "$FAKE/package.json.hold" "$FAKE/package.json"
rm -f "$FAKE/scripts/fresh.sh"
# 绿2：hygiene-ignore 豁免标记（钉这些形态的测试夹具自身必须能写出违例样本）
printf '# 钉形态示例 评审 P2 回灌  # hygiene-ignore\n' > "$FAKE/tests/fixture.sh"
( cd "$FAKE" && bash scripts/hygiene.sh ) || { echo "  ❌ FAIL hygiene-ignore 标记行应豁免"; exit 1; }
rm -f "$FAKE/tests/fixture.sh"
# 绿3：记录域不在扫描面（任务文档/变更日志携同样字样应放行）
printf '# 裁决 D2 回灌记录\n' > "$FAKE/.harness/tasks/note.md"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh ) || { echo "  ❌ FAIL 记录域不应被扫"; exit 1; }
rm -f "$FAKE/.harness/tasks/note.md"
# 绿4：非 git 目录静默通过（silent 口径：无 diff 概念即过，不假红不假绿）
NG=$(mktemp -d)
( cd "$NG" && bash "$ROOT/scripts/hygiene.sh" ) || { echo "  ❌ FAIL 非 git 仓应静默通过"; exit 1; }
# 钩子存在钉：deliver 调用单源（防被静默移除，T14 同款）
grep -q 'hygiene.sh' "$ROOT/scripts/deliver.sh" || { echo "  ❌ FAIL deliver 未挂钩 hygiene 闸"; exit 1; }
# 全域升级钉：存量已清零，--full 扫代码域全部行必须绿（新渗漏注释即红——增量闸之外的全局兜底）
bash "$ROOT/scripts/hygiene.sh" --full || { echo "  ❌ FAIL 代码域存量流程坐标未清零（--full）"; exit 1; }
rm -f "$OUT"; RMW="rm"; $RMW -r -f "$FAKE" "$NG"
echo "  ✅ PASS comment-hygiene-gate"

echo "== T32: taskid-leak 跨环境一致性——core.quotePath=true（CI runner 默认语境）下任务文档域不得误判，真泄漏仍须被抓 =="
FAKE=$(mktemp -d)
OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
git -C "$FAKE" config core.quotePath true   # 复现 CI 语境：git 把非 ASCII 路径加引号八进制转义，曾使排除前缀失配
[ "$(git -C "$FAKE" config --local --get core.quotePath)" = true ] || { echo "  ❌ FAIL 夹具 quotePath 设置未生效"; exit 1; }
mkdir -p "$FAKE/.harness/tasks/archive" "$FAKE/src" "$FAKE/scripts"
cp "$ROOT/scripts/taskid-leak.sh" "$FAKE/scripts/"
printf '# XR7 示例仓库实证\n' > "$FAKE/.harness/tasks/ROADMAP.md"
# 绿：任务文档域归档文件名含在册编号 + 非 ASCII 文件名（.harness/ 本就是排除域，合法命名不得外溢进扫描）
: > "$FAKE/.harness/tasks/archive/2026-12-11-XR7-示例仓库全流程实证.md"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 转义语境下任务文档域文件名不得误报: $(head -3 "$OUT")"; exit 1; }
[ -s "$OUT" ] && { echo "  ❌ FAIL 静默过不得有输出（silent 口径）"; exit 1; }
# 红：同语境下扫描域真实泄漏仍须被抓（修复只治误报，不得降拦截强度）
printf 'fn xr7_helper() {}\n' > "$FAKE/src/lib.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 转义语境下真泄漏应被抓"; exit 1; }
grep -q 'src/lib.rs' "$OUT" || { echo "  ❌ FAIL 真泄漏命中未定位到文件"; exit 1; }
rm -f "$OUT"; rm -rf "$FAKE"
echo "  ✅ PASS taskid-leak 跨环境一致（quotePath 转义误报回归 + 拦截强度双向钉）"

echo "== T33: confgate 配置面证据对账——禁区 3 文件被改而 current.md 无用户回复证据勾选点名，交付阻塞 =="
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/.harness/tasks"
cp "$ROOT/scripts/confgate.sh" "$ROOT/scripts/tasklist.sh" "$FAKE/scripts/"
printf 'smoke\ttrue\n' > "$FAKE/.harness/checks.tsv"
printf 'DROP TABLE\n' > "$FAKE/.harness/forbidden.txt"
printf 'M000\t坑\t因\t修\t防\ttrue\n' > "$FAKE/.harness/memory.tsv"
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# 绿1：干净仓静默放行（exit 0 且无输出，silent 口径同 hygiene）
( cd "$FAKE" && bash scripts/confgate.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 无改动应放行：$(cat "$OUT")"; exit 1; }
[ -s "$OUT" ] && { echo "  ❌ FAIL 干净放行不应有输出（silent 口径）"; exit 1; }
# 红1：forbidden.txt 被改且无 current.md → 阻塞且输出点名文件 + reason code
printf 'rm -rf /\n' >> "$FAKE/.harness/forbidden.txt"
( cd "$FAKE" && bash scripts/confgate.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 配置面改动无证据应阻塞"; exit 1; }
grep -q 'forbidden.txt' "$OUT" || { echo "  ❌ FAIL 输出未点名被改文件（不可定位=验收失败）"; exit 1; }
grep -q 'CONFIG-UNAPPROVED' "$OUT" || { echo "  ❌ FAIL 缺 reason code CONFIG-UNAPPROVED"; exit 1; }
# 红2：HC 条目存在但未勾选 → 仍阻塞
printf '# Task\n\n# Human Confirmation\n- [ ] 同意 forbidden.txt 加一行 | 用户回复：同意\n' > "$FAKE/.harness/tasks/current.md"
( cd "$FAKE" && bash scripts/confgate.sh >/dev/null 2>&1 ) && { echo "  ❌ FAIL 未勾选不算批准"; exit 1; }
# 红3：已勾选但无「用户回复：」证据 → 仍阻塞（同 HC-GATE 无痕自勾口径）
printf '# Task\n\n# Human Confirmation\n- [x] 同意 forbidden.txt 加一行\n' > "$FAKE/.harness/tasks/current.md"
( cd "$FAKE" && bash scripts/confgate.sh >/dev/null 2>&1 ) && { echo "  ❌ FAIL 无回复证据的勾选不算批准"; exit 1; }
# 绿2：勾选 + 证据 + 点名文件 → 放行
printf '# Task\n\n# Human Confirmation\n- [x] 同意 forbidden.txt 加一行 | 用户回复：同意\n' > "$FAKE/.harness/tasks/current.md"
( cd "$FAKE" && bash scripts/confgate.sh >/dev/null 2>&1 ) || { echo "  ❌ FAIL 有证据点名应放行"; exit 1; }
# 红4：双文件改动只确认其一 → 仍阻塞且点名漏网件（逐文件对账，非一票通行）
printf 'extra-check\ttrue\n' >> "$FAKE/.harness/checks.tsv"
( cd "$FAKE" && bash scripts/confgate.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 未被点名的改动文件应仍阻塞"; exit 1; }
grep -q 'checks.tsv' "$OUT" || { echo "  ❌ FAIL 未点名漏网的 checks.tsv"; exit 1; }
grep -q 'forbidden.txt' "$OUT" && { echo "  ❌ FAIL 已确认文件不得重复报（逐文件差集非全量重报）"; exit 1; }
# 红5：git rm 删除形（含已 staged）须拦——删考卷是最强篡改，旧版按 index 口径判存在会漏此形
git -C "$FAKE" rm -q --cached .harness/memory.tsv
( cd "$FAKE" && bash scripts/confgate.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 暂存删除考卷应阻塞（index 口径盲区回归钉）"; exit 1; }
grep -q 'memory.tsv' "$OUT" || { echo "  ❌ FAIL 删除形未点名被删文件"; exit 1; }
# 绿4：补点名证据后删除形也放行（证据链同一条，不区分改写/删除）
printf '# Task\n\n# Human Confirmation\n- [x] 同意 forbidden.txt 加一行 | 用户回复：同意\n- [x] 同意摘除 memory.tsv | 用户回复：同意\n- [x] 同意 checks.tsv 加行 | 用户回复：同意\n' > "$FAKE/.harness/tasks/current.md"
( cd "$FAKE" && bash scripts/confgate.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 删除形有证据应放行: $(cat "$OUT")"; exit 1; }
# tasklist --confirm 单源单元：证据齐全/无证据/非 HC 节三态
printf '# Human Confirmation\n- [x] 改动 memory.tsv | 用户回复：ok\n# Verification\n- [x] 改动 memory.tsv | 用户回复：假证据在别的节\n' > "$FAKE/.harness/tasks/tl.md"
( cd "$FAKE" && bash scripts/tasklist.sh --confirm memory.tsv "$FAKE/.harness/tasks/tl.md" >/dev/null 2>&1 ) || { echo "  ❌ FAIL --confirm 有证据应 exit 0"; exit 1; }
( cd "$FAKE" && bash scripts/tasklist.sh --confirm checks.tsv "$FAKE/.harness/tasks/tl.md" >/dev/null 2>&1 ) && { echo "  ❌ FAIL --confirm 无此证据应 exit 1"; exit 1; }
printf '# Verification\n- [x] 改动 tlneedle | 用户回复：ok\n' > "$FAKE/.harness/tasks/tl2.md"
( cd "$FAKE" && bash scripts/tasklist.sh --confirm tlneedle "$FAKE/.harness/tasks/tl2.md" >/dev/null 2>&1 ) && { echo "  ❌ FAIL --confirm 非 HC 节勾选不算证据"; exit 1; }
# 非 git 目录静默通过（无 diff 概念即过，同 hygiene 口径）
NG=$(mktemp -d); mkdir -p "$NG/scripts" "$NG/.harness"
cp "$ROOT/scripts/confgate.sh" "$ROOT/scripts/tasklist.sh" "$NG/scripts/"
printf 'x\n' > "$NG/.harness/forbidden.txt"
( cd "$NG" && bash scripts/confgate.sh >/dev/null 2>&1 ) || { echo "  ❌ FAIL 非 git 仓应静默通过"; exit 1; }
# 钩子存在钉：deliver 调用单源（防被静默移除，T31 同款）
grep -q 'confgate.sh' "$ROOT/scripts/deliver.sh" || { echo "  ❌ FAIL deliver 未挂钩配置面对账"; exit 1; }
# deliver 端到端（接线有效性）：存在钉只证“调了”，本段证“真阻塞”——无证据时 rc≠0 且文案可达，
# 有证据时同批越过配置面进入后续段（以构建面/验证段标题为前进标志）
E2E=$(mktemp -d)
mkdir -p "$E2E/scripts" "$E2E/.harness/tasks"
for _s in deliver confgate hygiene tasklist verify baseline fingerprint compliance memory; do cp "$ROOT/scripts/$_s.sh" "$E2E/scripts/"; done
printf 'smoke\ttrue\n' > "$E2E/.harness/checks.tsv"
printf 'DROP TABLE\n' > "$E2E/.harness/forbidden.txt"
: > "$E2E/.harness/required-files.txt"
git -C "$E2E" init -q && git -C "$E2E" config user.email t@t && git -C "$E2E" config user.name t
git -C "$E2E" add -A && git -C "$E2E" commit -qm e2e-base
printf 'rm -rf /\n' >> "$E2E/.harness/forbidden.txt"
bash "$E2E/scripts/baseline.sh" snap >/dev/null 2>&1
if ( cd "$E2E" && bash scripts/deliver.sh >"$OUT" 2>&1 ); then echo "  ❌ FAIL 无证据的考卷改动应使 deliver 非 0"; exit 1; fi
grep -q 'CONFIG-UNAPPROVED' "$OUT" || { echo "  ❌ FAIL deliver 未透出 CONFIG-UNAPPROVED（闸门接了没通电）"; exit 1; }
cat > "$E2E/.harness/tasks/current.md" <<'EOF'
# Task
e2e 对账端到端
# Diagnostics
- 豁免：无行为变更：夹具
# Human Confirmation
- [x] 同意 forbidden.txt 加行 | 用户回复：同意
EOF
grep -q '^# Human Confirmation' "$E2E/.harness/tasks/current.md" || { echo "  ❌ FAIL 夹具 HC 节写入失败"; exit 1; }
( cd "$E2E" && bash scripts/deliver.sh >"$OUT" 2>&1 ) || true
grep -q 'CONFIG-UNAPPROVED' "$OUT" && { echo "  ❌ FAIL 有证据后 deliver 仍报 CONFIG-UNAPPROVED（未消费点名证据）"; exit 1; }
grep -q '2/6' "$OUT" || { echo "  ❌ FAIL 有证据后应越过配置面进入后续段（未前进=接线断）: $(tail -3 "$OUT")"; exit 1; }
rm -f "$OUT"; rm -rf "$FAKE" "$NG" "$E2E"
echo "  ✅ PASS confgate-config-tamper-block"

# 本组钉模板仓自身规约接线（architecture §5.4/skill/AGENTS/清单对账）——消费者仓的规约文件属用户域、
# 形态由消费者决定，整格为模板资产自检：非模板仓自跳过（消费者升级后套件启用即绿的守卫面）
if is_template_repo; then
echo "== T34: 反 flaky 测试条款——规约单源 + 评审轴/索引接线 + 收口纪律措辞 =="
grep -qE '^### 5\.4' "$ROOT/.harness/architecture.md" || { echo "  ❌ FAIL architecture.md 缺 §5.4 节（反 flaky 条款单源）"; exit 1; }
SEC=$(awk '/^### 5\.4/{f=1; next} /^#{1,3} /{f=0} f' "$ROOT/.harness/architecture.md")
for kw in sleep retry skip 超时; do
  printf '%s' "$SEC" | grep -qi -- "$kw" || { echo "  ❌ FAIL §5.4 未覆盖禁止手段：$kw"; exit 1; }
done
grep -qiE '完成信号|事件|回调' <<< "$SEC" || { echo "  ❌ FAIL §5.4 缺正向替代（先注册等待→再触发→等真实完成信号）"; exit 1; }
# 单源纪律：其余位置只引用编号不复刻条文（§5.4 字样接线即可）
grep -q '5\.4' "$ROOT/.pi/skills/code-review-expert/SKILL.md" || { echo "  ❌ FAIL 评审轴未引用 §5.4"; exit 1; }
grep -q '5\.4' "$ROOT/AGENTS.md" || { echo "  ❌ FAIL AGENTS.md 索引词未加 §5.4"; exit 1; }
# 收口纪律：报告后停/禁轮询 一行 + 禁区 3 机械化同步（措辞指向同一闸门）
grep -qE '禁止轮询|报告后停' "$ROOT/AGENTS.md" || { echo "  ❌ FAIL AGENTS.md 缺「报告后停/禁止轮询」收口纪律"; exit 1; }
grep -q 'confgate' "$ROOT/AGENTS.md" || { echo "  ❌ FAIL 禁区 3 措辞未与新机械闸门同步（提及 confgate）"; exit 1; }
# 清单双处同步钉（不变式 5：声明面与判定面不得漂移）——confgate 的文件集须与 AGENTS.md 禁区 3 列举逐件相等
CONF_SET=$(grep -A3 '^CONFIG_FILES=' "$ROOT/scripts/confgate.sh" | grep -oE '\.harness/[a-z-]+\.(tsv|txt|md)' | sed 's|^.harness/||' | LC_ALL=C sort | tr '\n' ' ')
DOC_SET=$(awk '/^3\. \*\*禁止静默修改/,/必须经用户确认/' "$ROOT/AGENTS.md" | grep -oE '`[a-z-]+\.(tsv|txt)`' | tr -d '`' | LC_ALL=C sort | tr '\n' ' ')
[ -n "$CONF_SET" ] || { echo "  ❌ FAIL confgate 清单解析为空（改动格式须同步本钉）"; exit 1; }
[ "$CONF_SET" = "$DOC_SET" ] || { echo "  ❌ FAIL 清单漂移：confgate=[$CONF_SET] vs AGENTS.md 禁区3=[$DOC_SET]"; exit 1; }
echo "  ✅ PASS anti-flaky-clause-wired"
else
  echo "  （非模板仓：跳过规约接线自检格）"
fi

echo "== T35: verify-cache 格式契约（fp/head/at/tier 四键 · 旧格式视为无缓存 · 单源接线）=="
FAKE=$(mktemp -d)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/.harness"
cp "$ROOT/scripts/fingerprint.sh" "$ROOT/scripts/verify-cache.sh" "$FAKE/scripts/"
printf 'hello\n' > "$FAKE/app.sh" && git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# write：三要素齐全，head 绑定当时提交（审计对账锚点）
( cd "$FAKE" && bash scripts/verify-cache.sh write ) || { echo "  ❌ FAIL write 应成功"; exit 1; }
grep -qE '^fp=[0-9a-f]{64}$' "$FAKE/.harness/verify-cache" || { echo "  ❌ FAIL 缺 fp= 键（64hex）"; exit 1; }
grep -q "^head=$(git -C "$FAKE" rev-parse HEAD)$" "$FAKE/.harness/verify-cache" || { echo "  ❌ FAIL head= 未绑定当前提交"; exit 1; }
grep -qE '^at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$FAKE/.harness/verify-cache" || { echo "  ❌ FAIL at= 非 UTC ISO 戳"; exit 1; }
# match：仅 fp 键参与判定；改动后旧结论失效，重写后恢复
fp0=$( cd "$FAKE" && bash scripts/fingerprint.sh )
( cd "$FAKE" && bash scripts/verify-cache.sh match "$fp0" ) || { echo "  ❌ FAIL 指纹匹配应短路"; exit 1; }
printf 'more\n' >> "$FAKE/app.sh"
fp1=$( cd "$FAKE" && bash scripts/fingerprint.sh )
( cd "$FAKE" && bash scripts/verify-cache.sh match "$fp1" ) && { echo "  ❌ FAIL 内容已变旧指纹应不短路"; exit 1; }
( cd "$FAKE" && bash scripts/verify-cache.sh write "$fp1" ) || { echo "  ❌ FAIL 外部传入 fp 的 write 应成功（harness-stop 路径）"; exit 1; }
( cd "$FAKE" && bash scripts/verify-cache.sh match "$fp1" ) || { echo "  ❌ FAIL 重写后应短路"; exit 1; }
# 旧格式（单行裸指纹）= 无缓存：不短路不报错（存量作废为用户裁决，不做双格式兼容解析）
printf '%s\n' "$fp1" > "$FAKE/.harness/verify-cache"
( cd "$FAKE" && bash scripts/verify-cache.sh match "$fp1" ) && { echo "  ❌ FAIL 旧格式应视为无缓存（不得短路）"; exit 1; }
rm -f "$FAKE/.harness/verify-cache"
( cd "$FAKE" && bash scripts/verify-cache.sh match "$fp1" >/dev/null 2>&1 ) && { echo "  ❌ FAIL 无缓存文件应 exit 1"; exit 1; }
# 三要素不全拒写（非 git 仓 head 不可得）：fail-visible 不写残缺文件，下次老实全量
NG=$(mktemp -d); mkdir -p "$NG/scripts" "$NG/.harness"
cp "$ROOT/scripts/fingerprint.sh" "$ROOT/scripts/verify-cache.sh" "$NG/scripts/"
( cd "$NG" && bash scripts/verify-cache.sh write >/dev/null 2>&1 ) && { echo "  ❌ FAIL 非 git 仓 write 应拒写 exit 非 0"; exit 1; }
[ ! -f "$NG/.harness/verify-cache" ] || { echo "  ❌ FAIL 拒写不得留下残缺文件"; exit 1; }
# 钩子存在钉：deliver/harness-stop 均走单源，不内联格式解析（防漂移源复活）
grep -q 'verify-cache.sh.*write' "$ROOT/scripts/deliver.sh" || { echo "  ❌ FAIL deliver 未改走 verify-cache.sh write（内联写=第二实现）"; exit 1; }
grep -q 'verify-cache.sh' "$ROOT/.pi/extensions/harness-stop.ts" || { echo "  ❌ FAIL harness-stop 未改走 verify-cache.sh（内联解析=第二实现）"; exit 1; }
rm -rf "$FAKE" "$NG"
echo "  ✅ PASS verify-cache-v2"

echo "== T36: 装机标记与升级同步——三态判定/保守采纳/脏仓中止/断点提示/标记损坏拒升 =="
# 背景：安装器旧语义“永不覆盖”使重跑拿不到新版机制文件（三件同代问题挂账）。
# 本组钉升级契约：标记文件版本+指纹→未改引擎文件同步覆盖/已改落 .new 对照/缺失补装；
# 无标记存量装机保守采纳（本轮只建基线不覆盖，下次起同步）；机制域脏→E_DIRTY_TREE 中止；
# 标记损坏→E_LOCK_MALFORMED 拒升；版本相同重跑零改动（幂等）；跨版本升级打印 CHANGELOG 断点区间。
if ! is_template_repo || ! [ -f "$ROOT/tools/install.sh" ]; then
  echo "  （非模板仓或无安装器：跳过升级探针）"
else
  PV=$(grep -oE '"version": *"[^"]+"' "$ROOT/package.json" | head -1 | sed -E 's/.*: *"([^"]+)".*/\1/')
  [ -n "$PV" ] || { echo "  ❌ FAIL 模板 package.json 无 version 字段（升级标记的版本单源）"; exit 1; }

  # mk_fake：装好当前模板并提交，输出目录路径（调用方自行清理）
  mk_fake() {
    local d
    d=$(mktemp -d)
    git -C "$d" init -q
    git -C "$d" config user.email t@t && git -C "$d" config user.name t
    echo 'user DO-NOT-TOUCH' > "$d/README.md"
    ( cd "$d" && git add -A && git commit -qm init ) >/dev/null
    bash "$ROOT/tools/install.sh" "$d" >/dev/null || { echo "  ❌ FAIL mk_fake 安装失败"; exit 1; }
    ( cd "$d" && git add -A && git commit -qm installed ) >/dev/null
    echo "$d"
  }
  # lock_set_ver / lock_set_hash：夹具改造工具（模拟旧版装机基线），与实现同格式：path<TAB>checksum_bytes
  lock_set_ver() {
    local d="$1" v="$2" l="$1/.harness/harness.lock"
    if grep -q '^harness-version: ' "$l"; then
      sed -E "s|^harness-version: .*|harness-version: $v|" "$l" > "$l.tmp" && mv "$l.tmp" "$l"
    else
      { cat "$l"; echo "harness-version: $v"; } > "$l.tmp" && mv "$l.tmp" "$l"
    fi
  }
  lock_set_hash() {
    local d="$1" p="$2" h l="$1/.harness/harness.lock"
    h=$( cd "$d" && cksum "$p" | awk '{print $1"_"$2}' )
    awk -v p="$p" -v h="$h" '$1==p{$2=h} {print}' "$l" > "$l.tmp" && mv "$l.tmp" "$l"
  }

  # ── 红1：首次安装生成装机标记（版本单源 package.json + 逐引擎文件指纹）──
  D=$(mk_fake)
  [ -f "$D/.harness/harness.lock" ] || { echo "  ❌ FAIL 安装未生成 .harness/harness.lock 装机标记"; exit 1; }
  grep -qE "^harness-version: $PV$" "$D/.harness/harness.lock" || { echo "  ❌ FAIL 标记版本≠模板 package.json version（${PV}）"; exit 1; }
  grep -qE '^scripts/verify\.sh\s[0-9]+_[0-9]+$' "$D/.harness/harness.lock" || { echo "  ❌ FAIL 标记缺引擎文件指纹行（格式 path<TAB>checksum_bytes）"; exit 1; }

  # ── 红2：版本落后升级——未改→同步覆盖 / 已改→.new 对照 / 缺失→补装；用户文件与自定义扩展不动 ──
  printf 'OLD-VERIFY-v1\n' > "$D/scripts/verify.sh"; lock_set_hash "$D" scripts/verify.sh; lock_set_ver "$D" 0.1.1
  printf 'MY CUSTOM TEXT\n' >> "$D/docs/harness-design.md"
  echo 'keep-me' > "$D/.pi/extensions/mine.ts"
  rm "$D/.pi/extensions/harness-diag.ts"
  mkdir -p "$D/tests"; [ -f "$D/tests/harness_test.sh" ] || echo placeholder > "$D/tests/harness_test.sh"
  ( cd "$D" && git add -A && git commit -qm downgrade-baseline ) >/dev/null
  OUT=$(mktemp)
  bash "$ROOT/tools/install.sh" "$D" >"$OUT" 2>&1 || { echo "  ❌ FAIL 升级应成功 rc0：$(tail -3 "$OUT")"; exit 1; }
  cmp -s "$ROOT/scripts/verify.sh" "$D/scripts/verify.sh" || { echo "  ❌ FAIL 未改引擎文件应同步为新版内容"; exit 1; }
  grep -q 'MY CUSTOM TEXT' "$D/docs/harness-design.md" || { echo "  ❌ FAIL 已改引擎文件不得覆盖（应保用户内容）"; exit 1; }
  [ -f "$D/.harness/merge/docs/harness-design.md.new" ] || { echo "  ❌ FAIL 已改引擎文件新版应落 .harness/merge/ 对照副本"; exit 1; }
  [ ! -f "$D/docs/harness-design.md.new" ] && grep -q 'harness-design.md.new' "$OUT" || { echo "  ❌ FAIL 升级输出应点名待合并副本"; exit 1; }
  [ -f "$D/.pi/extensions/harness-diag.ts" ] || { echo "  ❌ FAIL 缺失引擎文件应补装"; exit 1; }
  grep -q keep-me "$D/.pi/extensions/mine.ts" || { echo "  ❌ FAIL 用户自定义扩展不得被动"; exit 1; }
  grep -q DO-NOT-TOUCH "$D/README.md" || { echo "  ❌ FAIL 用户文件 README 不得动"; exit 1; }
  grep -qE "^harness-version: $PV$" "$D/.harness/harness.lock" || { echo "  ❌ FAIL 升级后标记版本应更新为 $PV"; exit 1; }
  # 断点提示：锁版 0.1.1 → 只打印 (0.1.1, $PV] 区间编号节；Unreleased 与区间外节不得刷屏
  grep -q '^## 0\.1\.2' "$OUT" || { echo "  ❌ FAIL 升级应打印区间内 CHANGELOG 行为断点（## 0.1.2）"; exit 1; }
  grep -q '^## 0\.1\.0' "$OUT" && { echo "  ❌ FAIL 断点提示不得全量刷屏（区间外节 ## 0.1.0 不应出现）"; exit 1; }
  grep -q '^## Unreleased' "$OUT" && { echo "  ❌ FAIL 断点提示不得包含未发布节（Unreleased）"; exit 1; }

  # ── 红3：机制文件域脏→ E_DIRTY_TREE 硬中止，零改动 ──
  lock_set_ver "$D" 0.1.1
  echo 'uncommitted' > "$D/scripts/zz-local.sh"
  ( cd "$D" && git add .harness/harness.lock && git commit -qm dirty-setup ) >/dev/null
  OUTD=$(mktemp)
  bash "$ROOT/tools/install.sh" "$D" >"$OUTD" 2>&1 && { echo "  ❌ FAIL 机制域未提交变更应中止升级"; exit 1; }
  grep -q 'E_DIRTY_TREE' "$OUTD" || { echo "  ❌ FAIL 脏仓中止应报 reason code E_DIRTY_TREE"; exit 1; }
  grep -q '^harness-version: 0\.1\.1$' "$D/.harness/harness.lock" || { echo "  ❌ FAIL 中止后标记版本不得被半更新"; exit 1; }
  rm "$D/scripts/zz-local.sh"
  # 套件脏变体：tests/harness_test.sh 属引擎域，未提交改动同样中止（脏判域随引擎清单扩展）
  printf 'DIRTY-SUITE\n' >> "$D/tests/harness_test.sh"
  OUTDS=$(mktemp)
  bash "$ROOT/tools/install.sh" "$D" >"$OUTDS" 2>&1 && { echo "  ❌ FAIL 套件未提交改动应被脏判拦截（引擎域对账）"; exit 1; }
  grep -q 'E_DIRTY_TREE' "$OUTDS" || { echo "  ❌ FAIL 套件脏变体应报 E_DIRTY_TREE"; exit 1; }
  git -C "$D" checkout -- tests/harness_test.sh
  rm -f "$OUTDS"

  # ── 红4：标记损坏→ E_LOCK_MALFORMED 拒升（fail-visible，不猜基线不静默重建）──
  grep -v '^harness-version: ' "$D/.harness/harness.lock" > "$D/.harness/harness.lock.tmp" && mv "$D/.harness/harness.lock.tmp" "$D/.harness/harness.lock"
  ( cd "$D" && git add -A && git commit -qm malformed ) >/dev/null
  OUTM=$(mktemp)
  bash "$ROOT/tools/install.sh" "$D" >"$OUTM" 2>&1 && { echo "  ❌ FAIL 无版本行的标记应拒绝升级而非重建"; exit 1; }
  grep -q 'E_LOCK_MALFORMED' "$OUTM" || { echo "  ❌ FAIL 标记损坏应报 reason code E_LOCK_MALFORMED"; exit 1; }
  # 垃圾版本值同拒：非法语义版本不得进区间比较/断点端点（收紧侧，与缺行同码）
  lock_set_ver "$D" garbage-v1
  ( cd "$D" && git add -A && git commit -qm garbage ) >/dev/null
  bash "$ROOT/tools/install.sh" "$D" 2>&1 | grep -q 'E_LOCK_MALFORMED' || { echo "  ❌ FAIL 非语义版本值应报 E_LOCK_MALFORMED 拒升"; exit 1; }

  # ── 红5：降级设防——已装版本高于安装器版本 → E_DOWNGRADE 拒降，零改动 ──
  lock_set_ver "$D" "$PV"
  ( cd "$D" && git add -A && git commit -qm restore-ver ) >/dev/null
  lock_set_ver "$D" 9.9.9
  ( cd "$D" && git add -A && git commit -qm ahead ) >/dev/null
  OUTG=$(mktemp)
  bash "$ROOT/tools/install.sh" "$D" >"$OUTG" 2>&1 && { echo "  ❌ FAIL 旧安装器对已装新版应拒绝降级"; exit 1; }
  grep -q 'E_DOWNGRADE' "$OUTG" || { echo "  ❌ FAIL 降级拒绝应报 reason code E_DOWNGRADE"; exit 1; }
  grep -q '^harness-version: 9\.9\.9$' "$D/.harness/harness.lock" || { echo "  ❌ FAIL 拒绝降级不得改动标记"; exit 1; }

  # ── 红6：目标目录不存在 → E_NO_TARGET 字面可 grep（reason code 封闭集合无缺口）──
  bash "$ROOT/tools/install.sh" "$T/nope-absent-path" 2>&1 | grep -q 'E_NO_TARGET' || { echo "  ❌ FAIL 不存在目标应报 E_NO_TARGET（不依赖 locale 的变量展开形）"; exit 1; }

  # ── 红7：版本相同重跑——已是最新，零改动（幂等，不产生对照副本噪声）──
  lock_set_ver "$D" "$PV"
  printf 'LOCAL EDIT SAME VER\n' >> "$D/scripts/compliance.sh"
  ( cd "$D" && git add -A && git commit -qm samever ) >/dev/null
  SUM1=$( cd "$D" && find . -type f ! -path './.git/*' -exec cksum {} \; | sort | cksum | awk '{print $1"_"$2}' )
  OUTI=$(mktemp)
  bash "$ROOT/tools/install.sh" "$D" >"$OUTI" 2>&1 || { echo "  ❌ FAIL 版本相同重跑应 rc0"; exit 1; }
  grep -q '已是最新' "$OUTI" || { echo "  ❌ FAIL 版本相同应明确报告已是最新"; exit 1; }
  SUM2=$( cd "$D" && find . -type f ! -path './.git/*' -exec cksum {} \; | sort | cksum | awk '{print $1"_"$2}' )
  [ "$SUM1" = "$SUM2" ] || { echo "  ❌ FAIL 版本相同重跑不得改动任何文件（含 .new 噪声）"; exit 1; }

  # ── 红8a：发版切节后区间真实命中——(旧版, PV] 应打印 PV 编号节，不再落入兜底分支 ──
  lock_set_ver "$D" 0.1.3
  ( cd "$D" && git add -A && git commit -qm range-hit ) >/dev/null
  OUTE=$(mktemp)
  bash "$ROOT/tools/install.sh" "$D" >"$OUTE" 2>&1 || { echo "  ❌ FAIL 断点区间升级应成功 rc0"; exit 1; }
  grep -q "^## $PV" "$OUTE" || { echo "  ❌ FAIL 切节后的当前版本断点节应被打印（发版切节纪律的消费端）"; exit 1; }
  grep -q '请通读' "$OUTE" && { echo "  ❌ FAIL 区间命中时不得误报兜底句"; exit 1; }

  # ── 红8b：区间内无编号节（发版未切节形）→ 兜底句可见，禁止静默空标题；同步仍执行 ──
  # 真实 CHANGELOG 随发布演化，不可用作空区间数据源——自造最小假包（安装器取 HEAD 版=本逻辑）
  P2=$(mktemp -d)
  ( cd "$ROOT" && git archive HEAD ) | tar -x -C "$P2"
  printf '{\n  "name": "pi-coding-harness",\n  "version": "0.0.2"\n}\n' > "$P2/package.json"
  printf '%s\n' '# Changelog' '> 用途：消费者升级行为断点。' '' '## Unreleased - x' '- future-entry' '## 0.0.1 - d' '- old-entry（区间外旧节，不得打印）' > "$P2/CHANGELOG.md"
  F2=$(mktemp -d)
  git -C "$F2" init -q
  git -C "$F2" config user.email t@t && git -C "$F2" config user.name t
  echo x > "$F2/README.md"; ( cd "$F2" && git add -A && git commit -qm i ) >/dev/null
  bash "$P2/tools/install.sh" "$F2" >/dev/null 2>&1 || { echo "  ❌ FAIL 假包首次安装应成功"; exit 1; }
  ( cd "$F2" && git add -A && git commit -qm inst ) >/dev/null
  lock_set_ver "$F2" 0.0.1
  ( cd "$F2" && git add -A && git commit -qm back-001 ) >/dev/null
  OUTX=$(mktemp)
  bash "$P2/tools/install.sh" "$F2" >"$OUTX" 2>&1 || { echo "  ❌ FAIL 空断点区间升级应成功 rc0：$(tail -3 "$OUTX")"; exit 1; }
  grep -q '请通读' "$OUTX" || { echo "  ❌ FAIL 区间无编号节时应打印兜底提示而非静默空标题"; exit 1; }
  grep -q '^## Unreleased' "$OUTX" && { echo "  ❌ FAIL 兜底格不得泄入 Unreleased 节内容"; exit 1; }
  grep -q '区间外旧节' "$OUTX" && { echo "  ❌ FAIL 区间下界旧节内容不得打印"; exit 1; }
  rm -rf "$P2" "$F2"

  # ── 红9：无标记存量装机→保守采纳（本轮不覆盖仅建基线，提交后下轮未改文件自动同步）──
  E=$(mk_fake)
  rm -f "$E/.harness/harness.lock"
  printf 'LEGACY-013\n' > "$E/scripts/verify.sh"
  ( cd "$E" && git add -A && git commit -qm legacy ) >/dev/null
  OUTL=$(mktemp)
  bash "$ROOT/tools/install.sh" "$E" >"$OUTL" 2>&1 || { echo "  ❌ FAIL 存量装机重跑应成功（保守采纳）"; exit 1; }
  grep -q 'LEGACY-013' "$E/scripts/verify.sh" || { echo "  ❌ FAIL 无标记首轮不得覆盖既有引擎文件（无基线可证未改）"; exit 1; }
  [ -f "$E/.harness/harness.lock" ] || { echo "  ❌ FAIL 存量采纳应生成标记基线"; exit 1; }
  grep -q '^adopted: 1$' "$E/.harness/harness.lock" || { echo "  ❌ FAIL 采纳基线应标 adopted: 1（版本声明不可信，下次强制同步）"; exit 1; }
  ( cd "$E" && git add -A && git commit -qm adopted ) >/dev/null
  bash "$ROOT/tools/install.sh" "$E" >/dev/null 2>&1 || { echo "  ❌ FAIL 采纳后第二轮升级应成功"; exit 1; }
  cmp -s "$ROOT/scripts/verify.sh" "$E/scripts/verify.sh" || { echo "  ❌ FAIL 采纳后下一轮未改引擎文件应同步（保守采纳两轮语义）"; exit 1; }
  grep -q '^adopted: 1$' "$E/.harness/harness.lock" && { echo "  ❌ FAIL 完成同步后 adopted 标记应消失（信任重建）"; exit 1; }

  # ── 绿：升级后目标仓开箱全绿（同步不得装坏机制：考卷绿由套件格覆盖、验收套件绿显式钉）──
  ( cd "$D" && git add -A && git commit -qm final >/dev/null ) || true
  ( cd "$E" && sed -E -i.bak 's/^harness-test/# harness-test/' .harness/checks.tsv && rm -f .harness/checks.tsv.bak )
  ( cd "$E" && bash scripts/verify.sh --quiet ) || { echo "  ❌ FAIL 升级后消费者开箱 verify 应全绿"; exit 1; }
  # 语言中立探针：消费者在 scripts/ 放自有语言脚本属正当（装机标记未登记该文件），
  # 引擎套件不得全量扫目录假红拦死收口——本格必须在插脚本后仍 exit 0
  printf '%s\n' '#!/bin/sh' 'cargo nextest run' > "$E/scripts/user_lang_helper.sh"
  # 执行面收窄：断言对象是套件扫描域判定——全套件唯一以 $ROOT/scripts/*.sh 目录面为输入的判定在语言中立组
  #（锁清单定向 vs glob 全扫假红）；嵌套全量重跑只是对其余无关组的冗余保险，实测占本组墙钟一半（见组过滤块注释）。
  # 附带最小冒烟组验证装机后套件在新仓形态可独立运行；过滤机制本身另组钉死。
  ( cd "$E" && HARNESS_TEST_GROUPS='1|17' bash tests/harness_test.sh >/dev/null 2>&1 ) || { echo "  ❌ FAIL 消费者仓 scripts/ 含语言字样用户脚本时套件应仍 exit 0（引擎件定向判定）"; exit 1; }
  rm -f "$E/scripts/user_lang_helper.sh"

  rm -f "$OUT" "$OUTD" "$OUTM" "$OUTG" "$OUTI" "$OUTL" "$OUTE" "$OUTX"
  rm -rf "$D" "$E"
  echo "  ✅ PASS installer-upgrade-sync（首轮标记/三态同步/脏仓中止/损坏拒升/降级拒绝/区间命中+空区间兜底/同版幂等/保守采纳两轮）"
fi

echo "== T37: 机制套件引擎域化——升级随引擎强制同步（无对照副本）/ tests 其余文件仍用户域 =="
# 背景：套件旧属用户域，消费者升级后新引擎配旧套件（新机制零覆盖 + 旧格对新形态假红，示例仓实锤）。
# 套件属引擎域且消费者无正当改动面（项目自有测试另文件存放，模板专属格自跳过），且旧落 .new 对照
# 使改过/无基线两态每轮都要人工采纳，摩擦持续（示例仓复验实锤）。本组钉：套件入引擎清单且升级一律
# 强制同步不落对照副本（本地版与新版不一致时输出可见提示，旧版依赖消费者 git 历史找回，经人工确认不留副本）；
# 新装起步考卷 harness-test 默认启用；tests/ 其余文件永不被动。
if ! is_template_repo || ! [ -f "$ROOT/tools/install.sh" ]; then
  echo "  （非模板仓或无安装器：跳过套件同步探针）"
else
  SUITE=tests/harness_test.sh
  # 绿1：首次安装——套件入装机标记清单且内容一致
  S=$(mk_fake)
  grep -qE "^tests/harness_test\.sh\s[0-9]+_[0-9]+$" "$S/.harness/harness.lock" || { echo "  ❌ FAIL 套件应在装机标记引擎清单内"; exit 1; }
  cmp -s "$ROOT/$SUITE" "$S/$SUITE" || { echo "  ❌ FAIL 首装套件应与模板一致"; exit 1; }
  # 新装起步考卷：harness-test 默认启用（非注释行），且落在解析器三字段契约内（mode 精确等于 cache——行尾注释会污染 mode 使缓存永不生效）
  grep -qE '^harness-test[[:space:]]+bash tests/harness_test\.sh' "$S/.harness/checks.tsv" || { echo "  ❌ FAIL 新装起步考卷 harness-test 应默认启用"; exit 1; }
  awk -F'\t' '$1=="harness-test"{if ((NF==3 || NF==4) && $3=="cache") ok=1} END{exit !ok}' "$S/.harness/checks.tsv" || { echo "  ❌ FAIL harness-test 行须为 名称/命令/mode[<TAB>scope] 三/四字段（mode 精确 cache 才能命中缓存，第四列 scope 可选）"; exit 1; }

  # 绿1b：同版本但标记缺 tests 条目（旧标记形态×新安装器）——直接强制同步补登基线，不落对照副本
  awk -F'\t' -v p='tests/harness_test.sh' '$1!=p' "$S/.harness/harness.lock" > "$S/.harness/harness.lock.tmp" && mv "$S/.harness/harness.lock.tmp" "$S/.harness/harness.lock"
  ( cd "$S" && git add -A && git commit -qm drop-entry ) >/dev/null
  OUTB=$(mktemp)
  bash "$ROOT/tools/install.sh" "$S" >"$OUTB" 2>&1 || { echo "  ❌ FAIL 同版缺条目重跑应成功 rc0"; exit 1; }
  cmp -s "$ROOT/$SUITE" "$S/$SUITE" || { echo "  ❌ FAIL 同版缺条目的套件应直接同步为新版而非静默记旧基线"; exit 1; }
  [ ! -f "$S/.harness/merge/tests/harness_test.sh.new" ] || { echo "  ❌ FAIL 套件不再产生对照副本"; exit 1; }
  grep -qE "^tests/harness_test\.sh\s[0-9]+_[0-9]+$" "$S/.harness/harness.lock" || { echo "  ❌ FAIL 缺条目重跑后应补登 tests 基线条目"; exit 1; }
  rm -f "$OUTB"

  # 绿1c：同版缺条目且本地套件有未提交改动——跳过覆盖不得销毁未提交工作（收窄脏判，非静默）
  awk -F'\t' -v p='tests/harness_test.sh' '$1!=p' "$S/.harness/harness.lock" > "$S/.harness/harness.lock.tmp" && mv "$S/.harness/harness.lock.tmp" "$S/.harness/harness.lock"
  printf 'UNCOMMITTED-SUITE-WORK\n' >> "$S/$SUITE"
  OUTBD=$(mktemp)
  bash "$ROOT/tools/install.sh" "$S" >"$OUTBD" 2>&1 || { echo "  ❌ FAIL 同版缺条目遇未提交套件改动应可见跳过而非中止 rc0"; exit 1; }
  grep -q 'UNCOMMITTED-SUITE-WORK' "$S/$SUITE" || { echo "  ❌ FAIL 未提交套件改动不得被强制覆盖销毁"; exit 1; }
  grep -q '⚠️ tests/harness_test.sh 存在未提交改动' "$OUTBD" || { echo "  ❌ FAIL 跳过覆盖必须可见（专属提示行点名未提交改动）"; exit 1; }
  ( cd "$S" && git checkout -- tests/harness_test.sh ) >/dev/null
  rm -f "$OUTBD"

  # 绿2：tests/ 其余文件用户域——消费者项目测试在升级中不动
  echo 'PROJECT OWN TEST' > "$S/tests/project_custom_test.sh"
  ( cd "$S" && git add -A && git commit -qm user-test ) >/dev/null

  # 红1：存量旧代字节（本地套件被改过 + lock 无 tests 条目）——升级直接强制覆盖 + 可见提示，不落对照
  printf 'OLD-SUITE-GEN1\n' > "$S/$SUITE"
  awk -F'\t' -v p='tests/harness_test.sh' '$1!=p' "$S/.harness/harness.lock" > "$S/.harness/harness.lock.tmp" && mv "$S/.harness/harness.lock.tmp" "$S/.harness/harness.lock"
  lock_set_ver "$S" 0.1.1
  ( cd "$S" && git add -A && git commit -qm legacy-suite ) >/dev/null
  OUTS=$(mktemp)
  bash "$ROOT/tools/install.sh" "$S" >"$OUTS" 2>&1 || { echo "  ❌ FAIL 存量迁移升级应成功 rc0：$(tail -3 "$OUTS")"; exit 1; }
  cmp -s "$ROOT/$SUITE" "$S/$SUITE" || { echo "  ❌ FAIL 改过/无基线的套件应被强制同步为新版（不再每轮人工采纳）"; exit 1; }
  [ ! -f "$S/.harness/merge/tests/harness_test.sh.new" ] || { echo "  ❌ FAIL 强制覆盖路径不得产生对照副本"; exit 1; }
  grep -q '⟳ tests/harness_test.sh' "$OUTS" || { echo "  ❌ FAIL 本地版与上轮基线不一致时覆盖必须可见（专属提示行）"; exit 1; }
  grep -qE "^tests/harness_test\.sh\s[0-9]+_[0-9]+$" "$S/.harness/harness.lock" || { echo "  ❌ FAIL 强制同步后标记应补登 tests 条目（新代基线）"; exit 1; }
  grep -q 'PROJECT OWN TEST' "$S/tests/project_custom_test.sh" || { echo "  ❌ FAIL tests/ 其余文件属用户域不得被动"; exit 1; }

  # 绿3：强制覆盖后的下一轮升级按未改路径静默同步（无覆盖提示噪声、无对照副本残留）
  ( cd "$S" && git add -A && git commit -qm forced ) >/dev/null
  lock_set_ver "$S" 0.1.1
  ( cd "$S" && git add -A && git commit -qm retrigger ) >/dev/null
  OUTS2=$(mktemp)
  bash "$ROOT/tools/install.sh" "$S" >"$OUTS2" 2>&1 || { echo "  ❌ FAIL 强制覆盖后二轮升级应成功"; exit 1; }
  cmp -s "$ROOT/$SUITE" "$S/$SUITE" || { echo "  ❌ FAIL 二轮套件应仍与新版一致"; exit 1; }
  grep -q '⟳ tests/harness_test.sh' "$OUTS2" && { echo "  ❌ FAIL 套件已与新版一致时不应再报强制覆盖提示行（断言锁专属前缀，不依赖 CHANGELOG 节内容）"; exit 1; }
  [ ! -f "$S/.harness/merge/tests/harness_test.sh.new" ] || { echo "  ❌ FAIL 二轮仍不得产生套件对照副本"; exit 1; }

  # 绿4：同步后消费者仓套件可跑（自跳过契约不破：套件能装进临时仓并 exit 0——重量验证由 T36 绿格承担，此处钉新代套件可执行入口存在）
  [ -s "$S/$SUITE" ] && bash -n "$S/$SUITE" || { echo "  ❌ FAIL 同步后套件应完整可解析"; exit 1; }

  rm -f "$OUTS" "$OUTS2"
  rm -r "$S"
  echo "  ✅ PASS suite-engine-domain（首装入册/改过与缺条目强制覆盖/覆盖提示可见/二轮静默/用户文件隔离）"
fi

echo "== T38: hygiene.tsv 配置面回退——无文件或全注释时扫描域/词表与内置默认完全一致（零破坏前提）=="
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/src" "$FAKE/.harness"
cp "$ROOT/scripts/hygiene.sh" "$FAKE/scripts/"
printf '{"name":"pi-coding-harness"}\n' > "$FAKE/package.json"
printf '#!/usr/bin/env bash\n' > "$FAKE/scripts/a.sh"
printf 'x\n' > "$FAKE/src/b.sh"
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# 无 tsv：默认域违例拦（回退 DOMAIN 生效）
printf '# 裁决 D1 见规格口径\n' >> "$FAKE/scripts/a.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 回退：默认域违例应拦截"; exit 1; }
git -C "$FAKE" checkout -- scripts/a.sh
# 无 tsv：非默认域 src/ 违例放行（回退面=历史四域，不多扫）
printf '# 裁决 D1 见规格口径\n' >> "$FAKE/src/b.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 回退：非默认域应放行：$(cat "$OUT")"; exit 1; }
git -C "$FAKE" checkout -- src/b.sh
# 全注释 tsv → 与无文件同语义（回退触发条件之"读后有效域行数为 0"）
printf '# 头注释\n\n#\t带tab的注释行\n' > "$FAKE/.harness/hygiene.tsv"
printf '# 裁决 D1 见规格口径\n' >> "$FAKE/scripts/a.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 全注释应回退并拦截默认域"; exit 1; }
git -C "$FAKE" checkout -- scripts/a.sh
printf '# 裁决 D1 见规格口径\n' >> "$FAKE/src/b.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 全注释回退：src 应仍放行：$(cat "$OUT")"; exit 1; }
git -C "$FAKE" checkout -- src/b.sh
rm -f "$OUT"; rm -rf "$FAKE"
# 模板仓自带示例面：启用 `*` 词表行 + 本票登记域行（四代码域与内置同集 + 仓根顶层域）——模板资产格，消费者仓自跳过（T34 判例）
if is_template_repo; then
  [ -f "$ROOT/.harness/hygiene.tsv" ] || { echo "  ❌ FAIL 模板仓缺 .harness/hygiene.tsv（配置分发载体）"; exit 1; }
  ACTIVE=$(grep -vE '^(#|$)' "$ROOT/.harness/hygiene.tsv" || true)
  printf '%s' "$ACTIVE" | grep -qE '^\*' || { echo "  ❌ FAIL 模板 hygiene.tsv 应启用星号(*)词表行（加词零发版的本仓自证）: [$ACTIVE]"; exit 1; }
  # 域行为启用态（旧策略「不得有域行」属本票 HC 推翻；分发件剥域由 T41 首装探针守）：
  # 四代码域显式保留（防替换语义下静默丢覆盖）+ 仓根顶层域（对外文档渗漏面，T47 钉语义）
  for d in 'scripts/' 'tests/' 'tools/' '.pi/extensions/' '.'; do
    printf '%s\n' "$ACTIVE" | grep -qF "${d}"$'\t' || { echo "  ❌ FAIL 模板 hygiene.tsv 缺启用域行: $d"; exit 1; }
  done
else
  echo "  （非模板仓：跳过示例面自检格）"
fi
echo "  ✅ PASS hygiene-tsv-fallback"

echo "== T39: hygiene.tsv 生效面——配置即替换默认域集（不误带），PAT 空=默认词表、非空=按域完全覆写 =="
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/src" "$FAKE/docs" "$FAKE/.harness"
cp "$ROOT/scripts/hygiene.sh" "$FAKE/scripts/"
printf '{"name":"pi-coding-harness"}\n' > "$FAKE/package.json"
printf '#!/usr/bin/env bash\n' > "$FAKE/scripts/a.sh"
printf 'x\n' > "$FAKE/src/b.sh"
printf 'y\n' > "$FAKE/docs/d.md"
printf 'src/\t\t默认词表：本仓源码域\n' > "$FAKE/.harness/hygiene.tsv"
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# 红1：自定义域 src/ 用默认词表命中（PAT 空列=引擎默认词表）
printf '# 实现见规格口径\n' >> "$FAKE/src/b.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 自定义域违例应拦截"; exit 1; }
grep -q 'src/b.sh' "$OUT" || { echo "  ❌ FAIL 命中未定位到 src/b.sh"; exit 1; }
git -C "$FAKE" checkout -- src/b.sh
# 绿1：默认域 scripts/ 不在配置域集 → 违例放行（tsv 生效时扫描域以配置为准，默认域不误带）
printf '# 裁决 D1 见规格口径\n' >> "$FAKE/scripts/a.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 非配置域应放行（域集被替换）：$(cat "$OUT")"; exit 1; }
git -C "$FAKE" checkout -- scripts/a.sh
# 绿2：docs/ 配自定义 PAT（不含默认词「回灌」→默认词放行，覆写语义=替换非叠加）  # hygiene-ignore
printf 'docs/\tTODO-FLOW\t领域词表示例\n' >> "$FAKE/.harness/hygiene.tsv"
printf '# 数据回灌说明\n' >> "$FAKE/docs/d.md"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 自定义 PAT 应剔除默认词误触：$(cat "$OUT")"; exit 1; }
# 红2：同域自定义 PAT 违例须拦
printf '# TODO-FLOW 占位\n' >> "$FAKE/docs/d.md"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 自定义 PAT 违例应拦截"; exit 1; }
grep -q 'docs/d.md' "$OUT" || { echo "  ❌ FAIL 自定义 PAT 命中未定位到 docs/d.md"; exit 1; }
rm -f "$OUT"; rm -rf "$FAKE"
echo "  ✅ PASS hygiene-tsv-domains（替换域集/PAT空=默认/覆写=替换）"

echo "== T40: hygiene.tsv 格式纪律——# 行与空行忽略、说明列不解析；--full 与增量扫描面同源 =="
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/src" "$FAKE/docs" "$FAKE/.harness"
cp "$ROOT/scripts/hygiene.sh" "$FAKE/scripts/"
printf '{"name":"pi-coding-harness"}\n' > "$FAKE/package.json"
printf 'x\n' > "$FAKE/src/clean.js"
printf 'y\n' > "$FAKE/docs/note.md"
cat > "$FAKE/.harness/hygiene.tsv" <<'TSVEOF'

# 注释头
#docs/	TODO-FLOW	被注释的域行不得生效
src/		生效域
TSVEOF
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# 绿1：注释行声明的 docs/ 不参与匹配（# 前缀优先于内容形态）
printf '# TODO-FLOW 在注释域\n' >> "$FAKE/docs/note.md"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 被注释的域行不应生效：$(cat "$OUT")"; exit 1; }
# 红1：未注释的 src/ 行正常生效（与注释行仅差一个 #）
printf '// 见规格 口径\n' >> "$FAKE/src/clean.js"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 有效域行应生效"; exit 1; }
git -C "$FAKE" checkout -- src/clean.js docs/note.md
# --full 同源：扫描面=配置目录集合（src 违例红、注释掉的 docs 违例不扫）
printf '// 见规格 口径\n' > "$FAKE/src/legacy.js"  # hygiene-ignore
printf '# TODO-FLOW 存量\n' > "$FAKE/docs/legacy.md"  # hygiene-ignore
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm with-violations
( cd "$FAKE" && bash scripts/hygiene.sh --full >"$OUT" 2>&1 ) && { echo "  ❌ FAIL --full 应扫配置域存量违例"; exit 1; }
grep -q 'src/legacy.js' "$OUT" || { echo "  ❌ FAIL --full 命中未定位到配置域文件"; exit 1; }
grep -q 'docs/legacy.md' "$OUT" && { echo "  ❌ FAIL --full 不得扫被注释的域目录"; exit 1; }
git -C "$FAKE" rm -q src/legacy.js && git -C "$FAKE" commit -qm cleanup
( cd "$FAKE" && bash scripts/hygiene.sh --full >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 配置域存量清零后 --full 应绿：$(cat "$OUT")"; exit 1; }
# 重叠域同源钉：同文件落两域行时，--full 与增量同走行序 first-match-wins（旧 --full 逐行叠加词表会多拦——两处真相回归钉）
printf 'src/util\tTODO-INNER\t内域（行序在前）\n' > "$FAKE/.harness/hygiene.tsv"
printf 'src/\tTODO-OUTER\t外域\n' >> "$FAKE/.harness/hygiene.tsv"
mkdir -p "$FAKE/src/util"
printf 'z\n' > "$FAKE/src/util/w.js" && git -C "$FAKE" add -A && git -C "$FAKE" commit -qm overlap
printf '// TODO-OUTER 在外域词表\n' >> "$FAKE/src/util/w.js"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 重叠域增量：内域词表应优先（外域词不误拦）：$(cat "$OUT")"; exit 1; }
git -C "$FAKE" commit -qam overlap-hit
( cd "$FAKE" && bash scripts/hygiene.sh --full >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 重叠域 --full 应与增量同源放行（不得逐行叠加词表多拦）：$(cat "$OUT")"; exit 1; }
printf '// TODO-INNER 命中内域词\n' >> "$FAKE/src/util/w.js"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh --full >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 重叠域：内域自身词表仍须拦"; exit 1; }
# 非法 ERE fail-visible（P3 钉）：坏词表不得静默零命中调瞎闸门
grep 'src/util' "$FAKE/.harness/hygiene.tsv" >/dev/null
printf 'src/bad\t(\t非法词表\n' >> "$FAKE/.harness/hygiene.tsv"
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 非法 ERE 应非零退出（fail-visible）"; exit 1; }
grep -q '非法 ERE' "$OUT" || { echo "  ❌ FAIL 非法 ERE 报错须可定位（含域名与词表）"; exit 1; }
rm -f "$OUT"; rm -rf "$FAKE"
echo "  ✅ PASS hygiene-tsv-format（注释/空行忽略 + --full 同源）"

echo "== T41: confgate 第六件——hygiene.tsv 证据对账 + 装机起步件（首装分发全注释示例，用户版不被覆盖）=="
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/.harness/tasks"
cp "$ROOT/scripts/confgate.sh" "$ROOT/scripts/tasklist.sh" "$FAKE/scripts/"
printf '# 起步示例\n' > "$FAKE/.harness/hygiene.tsv"
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# 红1：改 hygiene.tsv 无 HC 证据 → 阻塞且点名（第六件入账）
printf 'src/\t\t用户自配域\n' >> "$FAKE/.harness/hygiene.tsv"
( cd "$FAKE" && bash scripts/confgate.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL hygiene.tsv 改动无证据应阻塞"; exit 1; }
grep -q 'hygiene.tsv' "$OUT" || { echo "  ❌ FAIL 输出未点名 hygiene.tsv"; exit 1; }
grep -q 'CONFIG-UNAPPROVED' "$OUT" || { echo "  ❌ FAIL 缺 reason code CONFIG-UNAPPROVED"; exit 1; }
# 绿1：勾选+用户回复+点名 → 放行
printf '# Task\n\n# Human Confirmation\n- [x] 同意 hygiene.tsv 加域 | 用户回复：同意\n' > "$FAKE/.harness/tasks/current.md"
( cd "$FAKE" && bash scripts/confgate.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 有证据点名应放行：$(cat "$OUT")"; exit 1; }
rm -f "$OUT"; rm -rf "$FAKE"
if is_template_repo && [ -f "$ROOT/tools/install.sh" ]; then
  # 首装：起步 hygiene.tsv 落地且为全注释示例（回退安全：装机当天行为与旧版逐字一致）
  S=$(mktemp -d)
  git -C "$S" init -q && git -C "$S" config user.email t@t && git -C "$S" config user.name t
  echo 'keep' > "$S/README.md" && ( cd "$S" && git add -A && git commit -qm init ) >/dev/null
  bash "$ROOT/tools/install.sh" "$S" >/dev/null || { echo "  ❌ FAIL 首装应成功"; exit 1; }
  [ -f "$S/.harness/hygiene.tsv" ] || { echo "  ❌ FAIL 首装应分发 .harness/hygiene.tsv 起步示例"; exit 1; }
  # 分发件：不得携域行（域启用属消费者自主），词表行为模板默认副本（与内置同源=行为零变化）
  ACTIVE=$(grep -vE '^(#|$)' "$S/.harness/hygiene.tsv" || true)
  printf '%s' "$ACTIVE" | grep -vE '^\*' | grep -q . && { echo "  ❌ FAIL 分发件不得含启用域行: $ACTIVE"; exit 1; }
  # 用户改过该文件 → 重跑安装器不覆盖（用户域纪律，同 required-files.txt 等待遇；不入引擎同步清单）
  printf 'src/\t\t用户自配域\n' >> "$S/.harness/hygiene.tsv"
  ( cd "$S" && git add -A && git commit -qm user-tsv ) >/dev/null
  bash "$ROOT/tools/install.sh" "$S" >/dev/null || { echo "  ❌ FAIL 重跑安装器应成功"; exit 1; }
  grep -q '用户自配域' "$S/.harness/hygiene.tsv" || { echo "  ❌ FAIL 用户版 hygiene.tsv 不得被覆盖"; exit 1; }
  [ -f "$S/.harness/harness.lock" ] || { echo "  ❌ FAIL 装机标记应存在（本探针前置，防 grep 空转假绿）"; exit 1; }
  grep -qE '^\.harness/hygiene\.tsv\s' "$S/.harness/harness.lock" && { echo "  ❌ FAIL hygiene.tsv 属用户域，不得进引擎清单"; exit 1; }
  rm -rf "$S"
else
  echo "  （非模板仓或无安装器：跳过装机分发探针）"
fi
echo "  ✅ PASS hygiene-tsv-configface（confgate 六件 + 首装示例 + 用户版不覆盖）"

echo "== T42: hygiene.tsv 配置面错误 fail-visible——声明目录不存在/无TAB行报 E_HYGIENE_CONFIG 非零退出，deliver 区分配置错误与渗漏 =="
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/src" "$FAKE/.harness"
cp "$ROOT/scripts/hygiene.sh" "$FAKE/scripts/"
printf '{"name":"pi-coding-harness"}\n' > "$FAKE/package.json"
printf 'x\n' > "$FAKE/src/a.js"
printf 'y\n' > "$FAKE/scripts/b.sh"
printf 'src/\t\t正常声明\n' > "$FAKE/.harness/hygiene.tsv"
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# 绿0：合法配置零新增红（双向钉的绿轴：无 typo 仓升级不得被新校验误伤）
( cd "$FAKE" && bash scripts/hygiene.sh --full >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 合法配置应静默绿：$(cat "$OUT")"; exit 1; }
# 红1：声明目录不存在→ --full 非零 + reason code + 点名域名（旧行为：静默零命中假绿——本缺陷根因）
printf 'src-typo/\t\t手滑目录名\n' >> "$FAKE/.harness/hygiene.tsv"
( cd "$FAKE" && bash scripts/hygiene.sh --full >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 缺目录声明不得静默零命中"; exit 1; }
grep -q 'E_HYGIENE_CONFIG' "$OUT" || { echo "  ❌ FAIL 缺 reason code E_HYGIENE_CONFIG: $(cat "$OUT")"; exit 1; }
grep -q 'src-typo' "$OUT" || { echo "  ❌ FAIL 报错未点名缺失目录（不可定位=验收失败）"; exit 1; }
# 红2：同形态在增量面同样红（校验时机在模式分支前，两模式同源）
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 增量面同样不得静默"; exit 1; }
grep -q 'E_HYGIENE_CONFIG' "$OUT" || { echo "  ❌ FAIL 增量面缺 E_HYGIENE_CONFIG"; exit 1; }
# 红3：有效行整行无 TAB（空格代分列）→配置错误——首列会漂成拼了说明的死域
printf 'src/\t\t正常声明\nsrc 空格代替TAB说明\n' > "$FAKE/.harness/hygiene.tsv"
( cd "$FAKE" && bash scripts/hygiene.sh --full >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 无TAB行应报配置错误"; exit 1; }
grep -q 'E_HYGIENE_CONFIG' "$OUT" || { echo "  ❌ FAIL 无TAB行缺 reason code"; exit 1; }
# 红4：多错并存一次报全（修一处跑一轮是实测成本）
printf 'src-typo/\t\t缺目录\nsrc 无TAB行\nsrc/bad\t(\t非法ERE\n' > "$FAKE/.harness/hygiene.tsv"
( cd "$FAKE" && bash scripts/hygiene.sh --full >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 多重配置错误应非零"; exit 1; }
NCFG=$(grep -c 'E_HYGIENE_CONFIG' "$OUT" || true)
[ "$NCFG" -ge 3 ] || { echo "  ❌ FAIL 多错应一次报全（实际 $NCFG 条）：$(cat "$OUT")"; exit 1; }
# 绿2：回退路径不做存在性检查（消费仓普遍无 tools/.pi/extensions，检查即开箱假红）
rm -f "$FAKE/.harness/hygiene.tsv"
( cd "$FAKE" && bash scripts/hygiene.sh --full >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 回退态缺默认域不得报错：$(cat "$OUT")"; exit 1; }
# deliver 文案分支：配置错误报「修配置」而非误标「新增行携带流程坐标」（排查方向不误导）
if grep -q 'E_HYGIENE_CONFIG' "$ROOT/scripts/deliver.sh"; then
  E2E=$(mktemp -d)
  mkdir -p "$E2E/scripts" "$E2E/.harness/tasks" "$E2E/src"
  for _s in deliver confgate hygiene tasklist verify baseline fingerprint compliance memory; do cp "$ROOT/scripts/$_s.sh" "$E2E/scripts/"; done
  printf 'smoke\ttrue\n' > "$E2E/.harness/checks.tsv"
  : > "$E2E/.harness/required-files.txt"
  printf 'src-typo/\t\t手滑目录\n' > "$E2E/.harness/hygiene.tsv"
  git -C "$E2E" init -q && git -C "$E2E" config user.email t@t && git -C "$E2E" config user.name t
  git -C "$E2E" add -A && git -C "$E2E" commit -qm e2e-base
  bash "$E2E/scripts/baseline.sh" snap >/dev/null 2>&1
  ( cd "$E2E" && bash scripts/deliver.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 配置错误应阻 deliver"; exit 1; }
  grep -q 'E_HYGIENE_CONFIG' "$OUT" || { echo "  ❌ FAIL deliver 未透出配置错误码: $(tail -3 "$OUT")"; exit 1; }
  grep -q '流程坐标' "$OUT" && { echo "  ❌ FAIL 配置错误不得误标为流程坐标渗漏（误导排查方向）"; exit 1; }
  rm -rf "$E2E"
else
  echo "  ❌ FAIL deliver 未按配置错误码分支文案（接线断）"; exit 1
fi
rm -f "$OUT"; rm -rf "$FAKE"
echo "  ✅ PASS hygiene-config-fail-visible（缺目录/无TAB/非法ERE三形态 + 多错报全 + 回退免检 + deliver 分支）"

echo "== T43: hygiene 星号(*)默认词表行——域行空 PAT 继承、无域行时回退域继承、覆写内置、非法 ERE 同受校验 =="
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/src" "$FAKE/.harness"
cp "$ROOT/scripts/hygiene.sh" "$FAKE/scripts/"
printf '{"name":"pi-coding-harness"}\n' > "$FAKE/package.json"
printf '#!/usr/bin/env bash\n' > "$FAKE/scripts/a.sh"
printf 'x\n' > "$FAKE/src/b.sh"
# 形态1：* 词表 + 空 PAT 域行 → 域行继承 *，且对内置为覆写（旧词不再拦）
printf '*\tTODO-STAR\t本仓词表\nsrc/\t\t继承星号行\n' > "$FAKE/.harness/hygiene.tsv"
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
printf '// TODO-STAR 占位\n' >> "$FAKE/src/b.sh"
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 域行应继承星号词表"; exit 1; }
grep -q 'src/b.sh' "$OUT" || { echo "  ❌ FAIL 继承命中未定位文件"; exit 1; }
git -C "$FAKE" checkout -- src/b.sh
printf '// 见规格 旧内置词不在本仓词表\n' >> "$FAKE/src/b.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 星号行对内置为覆写非叠加：$(cat "$OUT")"; exit 1; }
git -C "$FAKE" checkout -- src/b.sh
# 形态2：仅 * 行无域行 → 回退域（默认四域）也继承星号词表
printf '*\tTODO-STAR\t本仓词表\n' > "$FAKE/.harness/hygiene.tsv"
printf '# TODO-STAR 注释\n' >> "$FAKE/scripts/a.sh"
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 无域行时回退域应继承星号词表"; exit 1; }
grep -q 'scripts/a.sh' "$OUT" || { echo "  ❌ FAIL 回退域继承命中未定位文件"; exit 1; }
git -C "$FAKE" checkout -- scripts/a.sh
# 形态3：* 行非法 ERE 同受配置校验（复用既有通道，不新增码）
printf '*\t(\t非法词表\n' > "$FAKE/.harness/hygiene.tsv"
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 星号行非法 ERE 应非零"; exit 1; }
grep -q 'E_HYGIENE_CONFIG' "$OUT" || { echo "  ❌ FAIL 星号行校验未走 E_HYGIENE_CONFIG 通道"; exit 1; }
# 形态4：无 * 行时空 PAT 域行仍回退引擎内置（既有契约不回归）
printf 'src/\t\t无星号行\n' > "$FAKE/.harness/hygiene.tsv"
printf '// 见规格 应回退内置\n' >> "$FAKE/src/b.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 无星号行时域行应回退内置词表"; exit 1; }
git -C "$FAKE" checkout -- src/b.sh
# 钉自排除面：tracked diff 平面上 hygiene.sh 自身携带形态字面量（改词表行）不得自噬（untracked 面既有口径延伸到 diff 面）
rm -f "$FAKE/.harness/hygiene.tsv"   # 回到默认域集（含 scripts/），使本钉非平凡：无自排除则必红
printf '# 本脚本词表含 回灌 形态字面量\n' >> "$FAKE/scripts/hygiene.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 自改词表行不得自噬：$(cat "$OUT")"; exit 1; }
git -C "$FAKE" checkout -- scripts/hygiene.sh
# 单源对账钉（不变式 5）：模板 tsv 星号行词表 == 引擎内置 PAT，两处漂移即红
STAR=$(grep -E $'^\*\t' "$ROOT/.harness/hygiene.tsv" | head -1 | cut -f2)  # $'' 引号：GNU grep 的 ERE 不把 \t 解释为 TAB（BSD 会），单引号写法在 Linux 恒不匹配（CI 首红实锤）
BUILTIN=$(grep -E "^PAT='" "$ROOT/scripts/hygiene.sh" | sed "s/^PAT='//; s/'$//")
[ -n "$STAR" ] && [ "$STAR" = "$BUILTIN" ] || { echo "  ❌ FAIL 模板星号行与引擎内置词表漂移：[$STAR] vs [$BUILTIN]"; exit 1; }
rm -f "$OUT"; rm -rf "$FAKE"
echo "  ✅ PASS hygiene-star-pattern（继承链 域>* >内置 / 覆写非叠加 / 配置校验复用 / 单源对账）"

echo "== T44: hygiene 内置词表形态收编——规格前缀双字母/非 A-D-H-C 字母类决策号不再从缝里漏 =="
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts"
cp "$ROOT/scripts/hygiene.sh" "$FAKE/scripts/"
printf '{"name":"pi-coding-harness"}\n' > "$FAKE/package.json"
printf '#!/usr/bin/env bash\n' > "$FAKE/scripts/a.sh"
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# 红：双字母 AC 前缀与非四字母类决策号（旧单字母位词表的实测漏网形）
printf '# 口径见下 规格 AC5 同款\n' >> "$FAKE/scripts/a.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 规格 AC5 形应收编拦截"; exit 1; }  # hygiene-ignore
git -C "$FAKE" checkout -- scripts/a.sh
printf '# 裁决格对齐 规格 B0 同款\n' >> "$FAKE/scripts/a.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 规格 B0 形应收编拦截"; exit 1; }  # hygiene-ignore
git -C "$FAKE" checkout -- scripts/a.sh
# 绿：非编号形态不得误伤（字母连拼/纯说明词/无空格粘连）
printf '# 规格 ABC123 不是编号引用\n' >> "$FAKE/scripts/a.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 三字母连拼不得误判：$(cat "$OUT")"; exit 1; }
git -C "$FAKE" checkout -- scripts/a.sh
printf '# 本函数按规格说明处理边界\n' >> "$FAKE/scripts/a.sh"
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 领域词「规格说明」不得误判：$(cat "$OUT")"; exit 1; }
git -C "$FAKE" checkout -- scripts/a.sh
rm -f "$OUT"; rm -rf "$FAKE"
echo "  ✅ PASS hygiene-pat-widening（双字母/非四字母类收编 + 连拼与领域词双绿）"

echo "== T45: taskid-leak 短编号降级——归一化 core ≤2 字符仅按大写注册形精判，多字符形不回归 =="
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/src" "$FAKE/.harness/tasks"
cp "$ROOT/scripts/taskid-leak.sh" "$FAKE/scripts/"
printf '## R1 短编号任务\n\n## XR7 三字符编号任务\n' > "$FAKE/.harness/tasks/ROADMAP.md"
printf 'fn main() {}\n' > "$FAKE/src/main.rs"
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# 绿：两字符编号的小写数学/协议记号整词不再误判（消费仓 ~26 处误报族的根因）
printf 'let r1 = load(); let t0 = now(); let r10 = 5;\n' >> "$FAKE/src/main.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 短编号小写形应放行：$(cat "$OUT")"; exit 1; }
# 红：大写注册形仍拦（降级只收形态不放宽正主）
printf '// R1 完成后接线\n' >> "$FAKE/src/main.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 短编号大写原形应拦截"; exit 1; }
grep -q 'main.rs' "$OUT" || { echo "  ❌ FAIL 大写原形命中未定位文件"; exit 1; }
git -C "$FAKE" checkout -- src/main.rs
printf 'let v = R100 + 1;\n' >> "$FAKE/src/main.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 大写短编号纯数字延续（R100 型）不得误判：$(cat "$OUT")"; exit 1; }
git -C "$FAKE" checkout -- src/main.rs
# 绿：多字符编号（core≥3）小写形照常拦截——既有能力不回归（T32 xr7 夹具同源）
printf 'fn xr7_helper() {}\n' >> "$FAKE/src/main.rs"
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 三字符 core 小写形应照常拦截"; exit 1; }
git -C "$FAKE" checkout -- src/main.rs
rm -f "$OUT"; rm -rf "$FAKE"
echo "  ✅ PASS taskid-short-id-cooldown（≤2 字符仅大写正主 / 纯数字延续不误伤 / 多字符不回归）"

echo "== T46: taskid-leak 引擎套件自排除——拼接形夹具在消费者仓不再不可改地报红，排除面精确到单文件 =="
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/src" "$FAKE/tests" "$FAKE/.harness/tasks"
cp "$ROOT/scripts/taskid-leak.sh" "$FAKE/scripts/"
printf '## S4 拼接形样本任务\n' > "$FAKE/.harness/tasks/ROADMAP.md"
printf '# 套件自身携带违例样本夹具 S4FastForward 属测试资产\n' > "$FAKE/tests/harness_test.sh"
printf 'x\n' > "$FAKE/src/other.rs"
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# 绿：套件引擎件强制同步不可改——其夹具串不得在消费仓永红阻断收口（与脚本 SELF 自排除同构）
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 套件夹具应被排除：$(cat "$OUT")"; exit 1; }
# 红：同形出现在其他文件照常拦（排除面精确到单文件，不是目录）
printf '// 实现见 S4FastForward 模式\n' >> "$FAKE/src/other.rs"  # hygiene-ignore
( cd "$FAKE" && bash scripts/taskid-leak.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 非套件文件同形应拦截"; exit 1; }
grep -q 'src/other.rs' "$OUT" || { echo "  ❌ FAIL 同形拦截未定位文件"; exit 1; }
rm -f "$OUT"; rm -rf "$FAKE"
echo "  ✅ PASS taskid-suite-selfexclude（夹具串套件零命中 / 同形他文件仍红）"

echo "== T47: hygiene 仓根顶层域（点号声明，非递归）与「验收 X<数字>」形态收编 =="
# 背景：USAGE.md 示例话术「验收 AC3」对外渗漏实锤（M010 同坑第三次）：旧词表无「验收」前缀形、仓根 *.md 不在任何扫描域  # hygiene-ignore
FAKE=$(mktemp -d); OUT=$(mktemp)
git -C "$FAKE" init -q
git -C "$FAKE" config user.email t@t && git -C "$FAKE" config user.name t
mkdir -p "$FAKE/scripts" "$FAKE/.harness" "$FAKE/docs"
cp "$ROOT/scripts/hygiene.sh" "$FAKE/scripts/"
printf '{"name":"pi-coding-harness"}\n' > "$FAKE/package.json"
printf 'placeholder\n' > "$FAKE/TOP.md"
printf 'placeholder\n' > "$FAKE/docs/nested.md"
printf '#!/usr/bin/env bash\necho ok\n' > "$FAKE/scripts/clean.sh"
printf '*\t验收 [A-Z]{1,2}[0-9]\t测试词表\n.\t\t仓根顶层域\n' > "$FAKE/.harness/hygiene.tsv"
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm base
# 形1：仓根顶层新增行命中双字母/单字母两形态并定位
printf '验收 AC3 与 验收 B0 的依据？\n' >> "$FAKE/TOP.md"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 仓根域应拦截「验收」形态"; exit 1; }
grep -q 'TOP.md' "$OUT" || { echo "  ❌ FAIL 仓根命中未定位文件"; exit 1; }
git -C "$FAKE" checkout -- TOP.md
# 形2：负形不命中（小写/无数字/无空格前缀词）
printf '验收 ac3 不算 / 验收标准里的不算 / 验收 A 不算\n' >> "$FAKE/TOP.md"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 负形不得命中：$(cat "$OUT")"; exit 1; }
git -C "$FAKE" checkout -- TOP.md
# 形3：仓根域非递归——子目录同形不因仓根域被扫（docs/ 未声明→不扫）
printf '验收 AC7\n' >> "$FAKE/docs/nested.md"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 仓根域不应递归覆盖子目录：$(cat "$OUT")"; exit 1; }
git -C "$FAKE" checkout -- docs/nested.md
# 形4："./" 声明与 "." 同义（旧行为：归一后成死域，fail-visible 报缺目录——收编为可用形）
printf './\t\t仓根写法归一\n' > "$FAKE/.harness/hygiene.tsv"
printf '验收 AC9\n' >> "$FAKE/TOP.md"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL ./ 声明应等效 . 域拦截"; exit 1; }
grep -q 'TOP.md' "$OUT" || { echo "  ❌ FAIL ./ 域命中未定位文件"; exit 1; }
git -C "$FAKE" checkout -- TOP.md
git -C "$FAKE" checkout -- .harness/hygiene.tsv
# 形5：--full 扫仓根顶层存量；子目录存量不因仓根域命中
printf '验收 AC4 存量\n' >> "$FAKE/TOP.md"  # hygiene-ignore
printf '验收 AC7 存量\n' >> "$FAKE/docs/nested.md"  # hygiene-ignore
git -C "$FAKE" add -A && git -C "$FAKE" commit -qm legacy
( cd "$FAKE" && bash scripts/hygiene.sh --full >"$OUT" 2>&1 ) && { echo "  ❌ FAIL --full 应扫仓根顶层存量"; exit 1; }
grep -q 'TOP.md' "$OUT" || { echo "  ❌ FAIL --full 仓根存量未定位"; exit 1; }
grep -q 'nested.md' "$OUT" && { echo "  ❌ FAIL --full 仓根域越界子目录"; exit 1; }
# 形6：零破坏——无 tsv（回退内置域集不含仓根）时仓根存量不报
rm -f "$FAKE/.harness/hygiene.tsv"
( cd "$FAKE" && bash scripts/hygiene.sh --full >"$OUT" 2>&1 ) || { echo "  ❌ FAIL 无 tsv 时仓根不在回退域（零破坏前提）：$(cat "$OUT")"; exit 1; }
# 形7：内置词表收编对账——无 tsv 时代码域（scripts/ 回退域）命中「验收」形
printf '# 注释引用 验收 AC1 旧编号\n' >> "$FAKE/scripts/clean.sh"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 内置词表应收编「验收」形（无 tsv 装机同步到达）"; exit 1; }
grep -q 'scripts/clean.sh' "$OUT" || { echo "  ❌ FAIL 内置收编命中未定位文件"; exit 1; }
git -C "$FAKE" checkout -- scripts/clean.sh
# 形8：记录域豁免——仓根记录件 CHANGELOG* 命中星号词表的追溯写法不入扫描面（无豁免则旧记录在新域下永红）；成对断言同形 TOP.md 仍拦（防豁免误吞整个仓根域）
printf '*\t验收 [A-Z]{1,2}[0-9]\t测试词表\n.\t\t仓根顶层域\n' > "$FAKE/.harness/hygiene.tsv"
printf '# Changelog\n- 历史条目：验收 AC3 依据见旧稿\n' > "$FAKE/CHANGELOG.md"  # hygiene-ignore
printf '验收 AC3 依据见旧稿\n' >> "$FAKE/TOP.md"  # hygiene-ignore
( cd "$FAKE" && bash scripts/hygiene.sh >"$OUT" 2>&1 ) && { echo "  ❌ FAIL 同形 TOP.md 应拦（豁免面误吞仓根域？）"; exit 1; }
grep -q 'TOP.md' "$OUT" || { echo "  ❌ FAIL 成对拦截未定位 TOP.md"; exit 1; }
grep -q 'CHANGELOG' "$OUT" && { echo "  ❌ FAIL 记录域 CHANGELOG 不应入仓根扫描面：$(cat "$OUT")"; exit 1; }
( cd "$FAKE" && git checkout -- TOP.md; bash scripts/hygiene.sh >"$OUT" 2>&1 ) || { echo "  ❌ FAIL TOP.md 回滚后仓根应仅剩记录件零命中：$(cat "$OUT")"; exit 1; }
rm -f "$OUT"; rm -rf "$FAKE"
echo "  ✅ PASS hygiene-root-domain（仓根顶层域非递归 / ./ 与 . 同义 / --full 同语义 / 零破坏回退 / 验收形内置收编）"

echo "== T48: 组级过滤 HARNESS_TEST_GROUPS——探针执行面收窄机制（子集提取/整号匹配/零命中 fatal/退出码传播）=="
# 背景：装机探针在消费者仓形态重跑全套件，嵌套自递归占套件墙钟近半（实测 2026-12-13：
# 单组 48s / 全套 101s）。过滤机制让外层探针只重跑关心的组而不丢断言语义；本格钉机制本身：
# 只执行匹配组、整号匹配（1 不误带 10+）、号打错零命中 fatal（防过滤器打错假绿）、
# 失败组退出码穿过滤层传播、子进程守卫防提取脚本再提取。
SELF48="$SUITE_SELF"   # 经沙箱 cd/过滤子进程两种语境下均锚定原始套件文件
OUT48=$(mktemp)
# 子集执行（注：组间存在沙箱状态衔接，合法过滤集须自洽——本探针用前缀组形；T36 装机探针同理 1|17）
env -u HARNESS_GROUPS_CHILD HARNESS_TEST_GROUPS='1|2' bash "$SELF48" >"$OUT48" 2>&1 || { echo "  ❌ FAIL 过滤子集执行应 exit 0：$(tail -3 "$OUT48")"; exit 1; }
grep -q '^== T2' "$OUT48" || { echo "  ❌ FAIL 匹配组应被执行"; exit 1; }
grep -q '^== T3' "$OUT48" && { echo "  ❌ FAIL 非匹配组不应被执行"; exit 1; }
grep -q '^== T48' "$OUT48" && { echo "  ❌ FAIL 本组不应被任何过滤拉入（自递归即死环）"; exit 1; }
grep -q '全部测试通过' "$OUT48" && { echo "  ❌ FAIL 过滤模式不得打出全量总结行"; exit 1; }
# 整号匹配：'1' 只命中 T1，不得前缀误带 T10–T19（探针集失控的根因）
env -u HARNESS_GROUPS_CHILD HARNESS_TEST_GROUPS='1' bash "$SELF48" >"$OUT48" 2>&1 || { echo "  ❌ FAIL 整号 1 匹配应成功"; exit 1; }
grep -q '^== T1:' "$OUT48" || { echo "  ❌ FAIL T1 应被执行"; exit 1; }
ng=$(grep -c '^== T' "$OUT48" || true)
[ "$ng" -eq 1 ] || { echo "  ❌ FAIL 过滤输出应恰含 1 个组头（实到 ${ng}）"; exit 1; }
# 零命中 fatal：不存在的组号必须非零退出 + 点名（假绿防护同 --test 口径）
env -u HARNESS_GROUPS_CHILD HARNESS_TEST_GROUPS='99999' bash "$SELF48" >"$OUT48" 2>&1 && { echo "  ❌ FAIL 组号打错应非零退出（禁过滤器打错假绿）"; exit 1; }
grep -q 'HARNESS_TEST_GROUPS' "$OUT48" || { echo "  ❌ FAIL 零命中应 fail-visible 点名过滤器值"; exit 1; }
# 退出码传播：被选组内失败须穿出过滤层（注入形：仅在被选组头后插失败行）
F48=$(mktemp -d)
awk '/^echo "== T1: /{print; print "false"; next} {print}' "$SELF48" > "$F48/s.sh"
env -u HARNESS_GROUPS_CHILD HARNESS_TEST_GROUPS='1' HARNESS_ROOT="$ROOT" bash "$F48/s.sh" >"$OUT48" 2>&1 && { echo "  ❌ FAIL 失败组退出码应穿过滤层传播"; exit 1; }
rm -f "$OUT48"; rm -rf "$F48"
echo "  ✅ PASS test-group-filter（子集执行/整号匹配/零命中 fatal/退出码传播）"

echo "== T49: 作用域输入面缓存（第四字段 scope）——失效面跟随检查项实际输入 =="
# 背景：缓存键=全工作区指纹 → 改一行文档也重跑全套件（实测 56s/次），效率工具收口成本与改动内容无关。
# 本组钉第四字段语义：域外改动/域外提交仍命中；域内改动/域内新增 untracked/域内提交必重跑；
# 声明不存在的目录=fatal（E_SCOPE_PATHS_INVALID，禁静默按空作用域放行）；文件条目不校验存在性
#（消费者删可选输入=自然失效，不得误伤清库）；旧三字段行保持全局工作区语义不变（向后兼容钉）。
SC49=$(mktemp -d)
(
  cd "$SC49"
  git init -q . && git config user.email t@t && git config user.name t
  mkdir -p scripts .harness
  cp "$ROOT/scripts/verify.sh" "$ROOT/scripts/fingerprint.sh" scripts/
  printf '.harness/verify-cache*\n.runs\n.r3\n' > .gitignore
  echo v1 > scripts/engine.sh && echo a > note.md
  git add -A && git commit -qm init >/dev/null
  printf 'slow\tprintf x >> .runs\tcache\tscripts/\n' > .harness/checks.tsv
  n49(){ wc -c < .runs | tr -d ' '; }
  bash scripts/verify.sh --quiet || { echo A0-首跑应通过; exit 11; }
  [ "$(n49)" = 1 ] || { echo A1-首跑应执行; exit 11; }
  bash scripts/verify.sh --quiet || { echo A2-未变应命中; exit 11; }
  [ "$(n49)" = 1 ] || { echo A2b-命中不得重复执行; exit 11; }
  echo b >> note.md
  bash scripts/verify.sh --quiet || { echo A3-域外改动仍应命中; exit 11; }
  [ "$(n49)" = 1 ] || { echo A3b-域外改动不得使作用域键失效; exit 11; }
  git add note.md && git commit -qm outside >/dev/null
  bash scripts/verify.sh --quiet || { echo A4-域外提交仍应命中; exit 11; }
  [ "$(n49)" = 1 ] || { echo A4b-键含全局HEAD号则域外提交必失效应改作用域内树哈希; exit 11; }
  echo v2 >> scripts/engine.sh
  bash scripts/verify.sh --quiet || { echo A5-域内改动应重跑; exit 11; }
  [ "$(n49)" = 2 ] || { echo A5b-域内改动必须失效重跑; exit 11; }
  echo n > scripts/new.sh
  bash scripts/verify.sh --quiet || { echo A6-域内新增应重跑; exit 11; }
  [ "$(n49)" = 3 ] || { echo A6b-作用域内新增untracked必须使键变化; exit 11; }
  rm -f scripts/new.sh
  git add -A && git commit -qm inside >/dev/null
  bash scripts/verify.sh --quiet || { echo A7-域内提交应重跑; exit 11; }
  [ "$(n49)" = 4 ] || { echo A7b-域内内容提交后树哈希必变; exit 11; }
  bash scripts/verify.sh --quiet || { echo A8-新状态应重命中; exit 11; }
  [ "$(n49)" = 4 ] || { echo A8b-提交后未再变应命中; exit 11; }
) || { echo "  ❌ FAIL scope-cache 主序列（探针码见 A* 行）"; rm -rf "$SC49"; exit 1; }
(
  cd "$SC49"
  printf 'bad\ttrue\tcache\ttoolz/\n' > .harness/checks.tsv
  out49=$(bash scripts/verify.sh 2>&1); rc49=$?
  [ "$rc49" -ne 0 ] || { echo B1-不存在目录声明应非零退出; exit 12; }
  printf '%s' "$out49" | grep -q 'E_SCOPE_PATHS_INVALID' || { echo B2-应点名 reason code; exit 12; }
  printf 'optfile\ttrue\tcache\tnope/never-existing-file.txt\n' > .harness/checks.tsv
  bash scripts/verify.sh --quiet || { echo B3-文件条目不校验存在性删可选输入应自然执行; exit 12; }
  printf 'old3\tprintf x >> .r3\tcache\nslow4\tprintf x >> .runs\tcache\tscripts/\n' > .harness/checks.tsv
  bash scripts/verify.sh --quiet >/dev/null
  m3=$(wc -c < .r3 | tr -d ' '); m4=$(wc -c < .runs | tr -d ' ')
  echo z > unscoped_root_file.txt
  bash scripts/verify.sh --quiet >/dev/null || true
  [ "$(wc -c < .r3 | tr -d ' ')" -gt "$m3" ] || { echo C1-旧三字段行应保持全局工作区语义域外也算输入面; exit 12; }
  [ "$(wc -c < .runs | tr -d ' ')" = "$m4" ] || { echo C2-带作用域行同批不受根文件影响; exit 12; }
  rm -f unscoped_root_file.txt
) || { echo "  ❌ FAIL scope-cache 边界（零命中 fatal/旧行兼容）"; rm -rf "$SC49"; exit 1; }
rm -rf "$SC49"
echo "  ✅ PASS scope-cache（域外改动/提交命中 · 域内改动/新增/提交重跑 · 缺目录 fatal · 旧行全局语义不变）"

echo "== T50: checkpoint 保留回放承接（自 guardrail 探针下沉）——快照超上限后 restore 不得删暂存新文件 =="
# 背景：该行为场景要 21 连 snap（每次 git commit），实测 4s，违背 guardrail 毫秒级纪律；
# 下沉进套件后随作用域缓存失效面走（scripts/ 改动才重跑），memory.tsv 只留毫秒级存在性断言。
# 本格是场景承接位：marker 字符串 checkpoint-retention-replay 同时是 memory.tsv 静态断言的靶子。
D50=$(mktemp -d)
( cd "$D50" && git init -q . && git config user.email t@t && git config user.name t \
  && echo a > a.txt && git add a.txt && git commit -qm i >/dev/null \
  && echo precious > staged.txt && git add staged.txt \
  && n=0; while [ $n -le 21 ]; do echo v$n >> a.txt; bash "$ROOT/scripts/checkpoint.sh" snap c$n >/dev/null; n=$((n+1)); done \
  && [ "$(grep -c . .harness/checkpoints/revs.tsv)" -le 20 ] \
  && ! git rev-parse -q --verify refs/harness-checkpoint/0 >/dev/null \
  && bash "$ROOT/scripts/checkpoint.sh" restore 21 --yes >/dev/null \
  && grep -qx precious staged.txt ) || { echo "  ❌ FAIL checkpoint 保留回放（超限裁剪后 restore 保暂存新件）"; rm -rf "$D50"; exit 1; }
rm -rf "$D50"
echo "  ✅ PASS checkpoint-retention-replay"

echo "== T51: verify 矩阵对账恒等式键（实跑+复用+跳过 ≡ 总数）——计数说谎当轮 FAIL =="
# 背景（onchain-mev probe lump 教训移植）：检查项跨层双计/漏计会让全绿信号静默说谎。
# 本组钉：冷/热/聚焦/no-cache 四形态汇总行守恒；破坏 fixture（改副本计数）当轮非零 + reason code；
# --state PASS 侧零新增行（旧状态形状逐字节不变），破坏时落 verify-identity FAIL 行供 deliver 机械阻塞；
# 空命令结构 FAIL 行计入实跑桶（守恒覆盖 guard_empty 形态）。
D51=$(mktemp -d)
(
  cd "$D51"
  git init -q . && git config user.email t@t && git config user.name t
  mkdir -p scripts .harness
  cp "$ROOT/scripts/verify.sh" "$ROOT/scripts/fingerprint.sh" scripts/
  printf '.harness/verify-cache*\n.cnt\n' > .gitignore
  echo v1 > scripts/eng.sh
  git add -A && git commit -qm init >/dev/null
  printf 'fast\ttrue\nslow\tprintf x >> .cnt\tcache\nlate\ttrue\n' > .harness/checks.tsv
  o=$(bash scripts/verify.sh) || { echo A0-全过轮应零退出; exit 11; }
  printf '%s\n' "$o" | grep -qx '==> 矩阵对账：总 3 = 实跑 3 + 复用 0 + 跳过 0' || { echo A1-冷跑四键应守恒; exit 11; }
  o=$(bash scripts/verify.sh) || { echo A2-热跑应零退出; exit 11; }
  printf '%s\n' "$o" | grep -qx '==> 矩阵对账：总 3 = 实跑 2 + 复用 1 + 跳过 0' || { echo A2b-命中行计回复用桶; exit 11; }
  o=$(bash scripts/verify.sh --test fast) || { echo A3-聚焦应零退出; exit 11; }
  printf '%s\n' "$o" | grep -qx '==> 矩阵对账：总 3 = 实跑 1 + 复用 0 + 跳过 2' || { echo A3b-豁免行必须进跳过桶不得静默丢行; exit 11; }
  o=$(bash scripts/verify.sh --no-cache) || { echo A4-no-cache应零退出; exit 11; }
  printf '%s\n' "$o" | grep -qx '==> 矩阵对账：总 3 = 实跑 3 + 复用 0 + 跳过 0' || { echo A4b-no-cache复用归零; exit 11; }
  bash scripts/verify.sh --state | grep -q 'verify-identity' && { echo A5-state正常态不应有新行; exit 11; }
  printf 'bad\t\t\n' > .harness/checks.tsv
  o=$(bash scripts/verify.sh); [ $? -ne 0 ] || { echo A6-空命令行应FAIL; exit 11; }
  printf '%s\n' "$o" | grep -qx '==> 矩阵对账：总 1 = 实跑 1 + 复用 0 + 跳过 0' || { echo A6b-空命令行计入实跑保守恒; exit 11; }
  # 跨域探针（开发期实锤形态）：memory.tsv guardrail 走 run_check 但不在对账域，不得污染三桶
  printf 'c1\ttrue\nc2\ttrue\n' > .harness/checks.tsv
  printf 'M900\ts\tr\tf\tg\ttrue\nM901\ts\tr\tf\tg\ttrue\n' > .harness/memory.tsv
  o=$(bash scripts/verify.sh) || { echo A7-guardrail全过应零退出; exit 11; }
  printf '%s\n' "$o" | grep -qx '==> 矩阵对账：总 2 = 实跑 2 + 复用 0 + 跳过 0' || { echo A7b-guardrail行禁入对账域实锤钉; exit 11; }
  rm -f .harness/memory.tsv
) || { echo "  ❌ FAIL matrix-identity 正常形态（A* 探针码见行尾）"; rm -rf "$D51"; exit 1; }
(
  cd "$D51"
  # 破坏 fixture：把矩阵行计数自增改为 +2（模拟漏计一行）——恒等式必须当轮揭穿。
  # 考卷重置为三行全过：破坏是唯一失败源，B1 的 rc≠0 才真归因恒等式而非残留 FAIL。
  printf 'fast\ttrue\nslow\ttrue\nlate\ttrue\n' > .harness/checks.tsv
  # 耦合声明：靶字符串属本套件自夹具，verify.sh 该行的守恒语义由 T51 钉住，重构时同步靶面。
  sed 's/mat_total=$((mat_total+1))/mat_total=$((mat_total+2))/' scripts/verify.sh > scripts/verify.sh.new
  mv scripts/verify.sh.new scripts/verify.sh
  o=$(bash scripts/verify.sh); rc=$?
  [ "$rc" -ne 0 ] || { echo B1-恒等破坏应非零退出（fail-closed）; exit 12; }
  printf '%s\n' "$o" | grep -q 'E_VERIFY_IDENTITY_SUM' || { echo B2-应点名 reason code; exit 12; }
  bash scripts/verify.sh --state > .st.txt; rc2=$?
  [ "$rc2" -eq 0 ] || { echo B3-state退出码旧契约不变（阻塞靠FAIL行非退出码）; exit 12; }
  grep -q "verify-identity$(printf '\t')FAIL" .st.txt || { echo B4-state路径应落FAIL行供deliver阻塞; exit 12; }
) || { echo "  ❌ FAIL matrix-identity 破坏形态（B* 探针码见行尾）"; rm -rf "$D51"; exit 1; }
rm -rf "$D51"
echo "  ✅ PASS matrix-identity（四形态守恒 · 破坏当轮非零+码 · state零新行/FAIL行承接 · guard_empty守恒）"

echo "== T52: 闸门拦截账本（deliver 各阻塞出口落行 · 六列封闭格式 · fail-open · append-only 治理 · guard 接线钉）=="
# 背景（onchain-mev「带因果结构的决策日志」移植）：拦截从屏幕一闪变成可聚合证据。
# 格式契约六列：时间<TAB>来源<TAB>门名<TAB>reason code<TAB>对象<TAB>结果；写失败不影响裁决（观测 fail-open）。
# guard 侧属时序层无沙箱运行面：静态钉接线（命中点调用原语、异常吞掉、不在 TS 复刻格式/路径）+ live 观察验收。
D52=$(mktemp -d)
(
  cd "$D52"
  git init -q . && git config user.email t@t && git config user.name t
  mkdir -p scripts .harness/tasks
  for s in deliver tasklist confgate hygiene compliance verify fingerprint verify-cache baseline gate-log; do
    cp "$ROOT/scripts/$s.sh" scripts/
  done
  printf '.harness/verify-cache*\n.harness/gate-log.tsv\n' > .gitignore
  printf '# Task\n\n# Scope\n\n# Acceptance Criteria\n\n# Diagnostics\nx\n\n# Verification\n\n' > .harness/tasks/current.md
  printf 'smoke\ttrue\n' > .harness/checks.tsv
  : > .harness/required-files.txt
  : > .harness/memory.tsv
  printf '# 历史\n- 旧条目一\n- 旧条目二\n- 旧条目三\n- 旧条目四\n- 旧条目五\n' > CHANGELOG.md
  printf 'CHANGELOG.md\n' > .harness/append-only.txt
  git add -A && git commit -qm base >/dev/null
  bash scripts/baseline.sh snap >/dev/null
  # A0 原语单元：五参落 6 列；对象字段含 TAB/换行被清洗（列数恒 6 是格式硬契约）
  # 钉：目标字段必须加引号整段入栈——不加引号会被 IFS 拆成三参，测的就不是「字段含 TAB/换行被清洗」而是普通入参（2026-12-23 shellcheck 轮发现）
  bash scripts/gate-log.sh deliver verify E_VERIFY_FAIL "$(printf 'x\ty\nz\n')" block
  last=$(tail -1 .harness/gate-log.tsv)
  [ "$(printf '%s' "$last" | awk -F'\t' '{print NF}')" = 6 ] || { echo A0b-列数必须恒为6; exit 11; }
  printf '%s\n' "$last" | grep -qE "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$(printf '\t')" || { echo A0c-UTC秒级时间戳; exit 11; }
  n0=$(grep -c "" .harness/gate-log.tsv)
  bash scripts/gate-log.sh only-two >/dev/null 2>&1 || { echo A0d-误用参数不得非零（判定面无感）; exit 11; }
  [ "$(grep -c "" .harness/gate-log.tsv)" = "$n0" ] || { echo A0e-误用不得落行; exit 11; }
  # A0i 零 stderr 硬钉：guard 经 execFileSync 默认 inherit stdio，原语泄漏直达宿主终端；
  # 非法 MAX（非数字回退默认）与正常写两态 stderr 都必须为空
  errA=$(GATE_LOG_MAX=abc bash scripts/gate-log.sh deliver g c t block 2>&1 >/dev/null)
  [ -z "$errA" ] || { echo "A0i-非法MAX泄漏stderr[$errA]"; exit 11; }
  # A0f 行数封顶轮转（本地遥测的历史约束=封顶非 append-only）：超限保留最新尾部
  for r in 1 2 3 4; do GATE_LOG_MAX=3 bash scripts/gate-log.sh deliver verify E_ROTATE_PROBE "r$r" block; done
  [ "$(grep -c "" .harness/gate-log.tsv)" = 3 ] || { echo A0f-封顶应恰留3行; exit 11; }
  tail -1 .harness/gate-log.tsv | grep -q 'r4' || { echo A0g-轮转后尾行必须最新; exit 11; }
  grep -q 'r1' .harness/gate-log.tsv && { echo A0h-旧行应被顶出; exit 11; }
  n0=$(grep -c '' .harness/gate-log.tsv)
  git add -A && git commit -qm seed-log >/dev/null
  # B1 hc-pending：未勾选 → 阻塞且恰追加 1 行
  printf '\n# Human Confirmation\n- [ ] 假设待确认\n' >> .harness/tasks/current.md
  out52=$(bash scripts/deliver.sh 2>&1); rc52=$?
  [ "$rc52" -ne 0 ] || { echo B1-hc未勾应阻塞; exit 11; }
  l52=$(tail -1 .harness/gate-log.tsv)
  [ "$(printf '%s' "$l52" | cut -f2)" = deliver ] || { echo B1b-来源列; exit 11; }
  [ "$(printf '%s' "$l52" | cut -f3)" = hc-pending ] || { echo B1c-门名实际为 [$l52]; exit 11; }
  [ "$(printf '%s' "$l52" | cut -f4)" = E_HC_PENDING ] || { echo B1d-reason code; exit 11; }
  [ "$(printf '%s' "$l52" | cut -f6)" = block ] || { echo B1e-结果列; exit 11; }
  [ "$(grep -c '' .harness/gate-log.tsv)" -eq $((n0+1)) ] || { echo B1f-每轮阻塞恰追加1行; exit 11; }
  # B2 append-only 违规：先过 HC 门再改声明件旧行 → 合规闸阻塞且点名文件
  sed -i.bak 's/- \[ \] 假设待确认/- [x] 假设待确认 | 用户回复：好/' .harness/tasks/current.md && rm -f .harness/tasks/current.md.bak
  git add -A && git commit -qm hc-log >/dev/null
  sed '2,6d' CHANGELOG.md > C.tmp && mv C.tmp CHANGELOG.md
  out52=$(bash scripts/deliver.sh 2>&1); rc52=$?
  [ "$rc52" -ne 0 ] || { echo B2-改写声明件应阻塞; exit 11; }
  l52=$(tail -1 .harness/gate-log.tsv)
  [ "$(printf '%s' "$l52" | cut -f4)" = E_APPEND_ONLY ] || { echo B2b-应报 E_APPEND_ONLY 实际[$l52]; exit 11; }
  printf '%s' "$l52" | grep -q 'CHANGELOG.md' || { echo B2c-对象列应点名涉事件; exit 11; }
  git checkout -- CHANGELOG.md
  # B3 verify 失败项：门=verify，对象列携带 FAIL 名单（考卷属配置面六件，HC 需点名放行 confgate）
  printf '\n- [x] .harness/checks.tsv 增 boom 探针 | 用户回复：好\n' >> .harness/tasks/current.md
  printf 'boom\tfalse\nsmoke\ttrue\n' > .harness/checks.tsv
  out52=$(bash scripts/deliver.sh 2>&1); rc52=$?
  [ "$rc52" -ne 0 ] || { echo B3-verify红应阻塞; exit 11; }
  l52=$(tail -1 .harness/gate-log.tsv)
  [ "$(printf '%s' "$l52" | cut -f3)" = verify ] || { echo B3b-门名实际[$l52]; exit 11; }
  [ "$(printf '%s' "$l52" | cut -f4)" = E_VERIFY_FAIL ] || { echo B3c-码; exit 11; }
  printf '%s' "$l52" | grep -q 'boom' || { echo B3d-对象列应含失败项名; exit 11; }
  printf 'smoke\ttrue\n' > .harness/checks.tsv
  git add -A && git commit -qm b3 >/dev/null
  # B4 绿批零行（AC6）：只记拦截不记 PASS
  nb=$(grep -c "" .harness/gate-log.tsv)
  out4=$(bash scripts/deliver.sh 2>&1) || { echo B4a-绿形应全过; exit 11; }
  # 判定零变更的绿态透传钉：baseline 成功输出曾被「仅失败分支回显」吞掉（对拍约束的盲区形态）
  printf '%s\n' "$out4" | grep -q '无新增回归' || { echo B4c-绿态回归对比输出必须透传; exit 11; }
  [ "$(grep -c "" .harness/gate-log.tsv)" = "$nb" ] || { echo B4b-绿批账本零新增; exit 11; }
  # B5 fail-open 真失效形：仅 chmod 555 目录不阻既有可写文件的 append（两侧都可写=对拍空转），
  # 必须「删账本 + 目录只读」使 open-create 真失败；形态断言用行数增量=0 而非尾行 grep 恒真
  printf '\n- [ ] 再挂一条\n' >> .harness/tasks/current.md
  out_pre=$(bash scripts/deliver.sh 2>&1); rc_pre=$?
  rm -f .harness/gate-log.tsv
  chmod 555 .harness
  out_ro=$(bash scripts/deliver.sh 2>&1); rc_ro=$?
  [ "$rc_pre" = "$rc_ro" ] || { echo B5a-写失败态退出码应一致; exit 11; }
  [ "$out_pre" = "$out_ro" ] || { echo B5b-写失败态输出应逐字节一致（写失败无感）; exit 11; }
  [ ! -e .harness/gate-log.tsv ] || { echo B5c-目录只读期不得建账本; exit 11; }
  err_ro=$(bash scripts/gate-log.sh deliver g c t block 2>&1 >/dev/null); roc=$?
  chmod 755 .harness
  [ -z "$err_ro" ] || { echo "B5d-建账本失败直调不得泄stderr[$err_ro]"; exit 11; }
  [ "$roc" -eq 0 ] || { echo B5e-建账本失败原语仍应零退出; exit 11; }
  # B6 identity 破坏经 verify 名单分坑：码升级 E_VERIFY_IDENTITY_SUM（恒等式键承接面）
  sed 's/mat_total=$((mat_total+1))/mat_total=$((mat_total+2))/' scripts/verify.sh > sv.new && mv sv.new scripts/verify.sh
  sed -i.bak '/- \[ \] 再挂一条/d' .harness/tasks/current.md && rm -f .harness/tasks/current.md.bak
  out52=$(bash scripts/deliver.sh 2>&1); rc52=$?
  [ "$rc52" -ne 0 ] || { echo B6a-恒等破坏应阻塞; exit 11; }
  l52=$(tail -1 .harness/gate-log.tsv)
  [ "$(printf '%s' "$l52" | cut -f4)" = E_VERIFY_IDENTITY_SUM ] || { echo B6b-应分坑为IDENTITY码实际[$l52]; exit 11; }
  # B7 confgate 红形对象列：改无点名证据的配置件 → 账本必须列出文件名（防「静默空列」——比指针串更糟）
  cp scripts/verify.sh scripts/verify.sh.b6 && cp "$ROOT/scripts/verify.sh" scripts/verify.sh
  printf 'b7-required\n' >> .harness/required-files.txt
  # 捕获即弃：防输出污染套件 stdout，断言走 rc52 与账本行
  # shellcheck disable=SC2034
  out52=$(bash scripts/deliver.sh 2>&1); rc52=$?
  [ "$rc52" -ne 0 ] || { echo B7a-无点名配置面改动应阻塞; exit 11; }
  l52=$(tail -1 .harness/gate-log.tsv)
  [ "$(printf '%s' "$l52" | cut -f3)" = confgate ] || { echo B7b-门名实际[$l52]; exit 11; }
  printf '%s' "$l52" | cut -f5 | grep -q 'required-files.txt' || { echo "B7c-对象列必须点名涉事件文件实际[$(printf '%s' "$l52" | cut -f5)]"; exit 11; }
  git checkout -- .harness/required-files.txt 2>/dev/null || printf '' > .harness/required-files.txt
) || { echo "  ❌ FAIL gate-log-accounts 运行面（探针码见行尾）"; chmod 755 "$D52/.harness" 2>/dev/null; rm -rf "$D52"; exit 1; }
rm -rf "$D52"
# C 组：guard 接线静态钉（时序层无沙箱运行面，live 观察验收）；格式/路径单源在 bash 原语
GUARD="$ROOT/.pi/extensions/harness-guard.ts"
[ -f "$GUARD" ] || { echo "  ❌ FAIL 缺 harness-guard.ts（接线靶不存在）"; exit 1; }
for tok in E_GUARD_DENY E_GUARD_ASK E_GUARD_HC_GATE; do
  grep -q "$tok" "$GUARD" || { echo "  ❌ FAIL guard 缺接线: $tok"; exit 1; }
done
NG52=$(grep -c 'logGate(' "$GUARD"); [ "$NG52" -ge 6 ] || { echo "  ❌ FAIL logGate 接线点不足（实到 ${NG52}，含定义）"; exit 1; }
grep -q 'gate-log.sh' "$GUARD" || { echo "  ❌ FAIL guard 应经原语写账本（格式单源）"; exit 1; }
grep -q 'gate-log.tsv' "$GUARD" && { echo "  ❌ FAIL guard 不得复刻账本路径（单源在脚本）"; exit 1; }
echo "  ✅ PASS gate-log-accounts（六列封闭 · 逐门落行 · 绿批零行 · fail-open 对拍 · 封顶轮转 · guard 接线）"

if [ -f "$ROOT/package.json" ] && grep -q '"name": *"pi-coding-harness"' "$ROOT/package.json" && [ -f "$ROOT/tools/install.sh" ]; then
  # D 组：新引擎件分发面——首装携带 gate-log.sh、入装机标记、append-only 声明随分发件到达
  # （内联模板仓判定：is_template_repo 定义在组中区，组级过滤子集不含——外联依赖会在窄跑形态静默跳过假绿）
  S52=$(mktemp -d)
  git -C "$S52" init -q && git -C "$S52" config user.email t@t && git -C "$S52" config user.name t
  echo keep > "$S52/README.md" && ( cd "$S52" && git add -A && git commit -qm init ) >/dev/null
  bash "$ROOT/tools/install.sh" "$S52" >/dev/null 2>&1 || { echo "  ❌ FAIL 首装应成功"; exit 1; }
  [ -s "$S52/scripts/gate-log.sh" ] || { echo "  ❌ FAIL 首装应分发 gate-log.sh（消费者缺件=拦截链路断）"; exit 1; }
  grep -qE '^scripts/gate-log\.sh\s' "$S52/.harness/harness.lock" || { echo "  ❌ FAIL gate-log.sh 应入引擎同步清单"; exit 1; }
  grep -qxF '.harness/gate-log.tsv' "$S52/.gitignore" || { echo "  ❌ FAIL 首装应补账本 ignore 行（本地遥测不入库）"; exit 1; }
  rm -rf "$S52"
  echo "  ✅ PASS gate-log-distribution（首装分发 · 强制同步登记 · ignore 行随件到达）"
fi

# ── T53/T54：防线前移 + 窄重跑通道（2026-12-19 立项，current.md 两件套）──
echo "== T53: verify --test 支持单跑踩坑记忆闸门（guardrail: 前缀；不存在显式失败；矩阵名旧语义不变）=="
S53=$(mktemp -d)
( cd "$S53" && git init -q . && git config user.email t@t && git config user.name t )
mkdir -p "$S53/scripts" "$S53/.harness"
cp "$ROOT/scripts/verify.sh" "$ROOT/scripts/fingerprint.sh" "$S53/scripts/"
printf 'fast\ttrue\nslow\ttrue\n' > "$S53/.harness/checks.tsv"
: > "$S53/.harness/required-files.txt"
printf 'M001\t症\t因\t修\t防\ttrue\nM002\t症\t因\t修\t防\tgrep -q no_such_token_zz /nonexistent_path_zz\n' > "$S53/.harness/memory.tsv"
O53=$(mktemp)
# 断1：单跑绿项——应只执行该条，矩阵行全部计入跳过，对账成立
( cd "$S53" && bash scripts/verify.sh --test guardrail:M001 ) >"$O53" 2>&1 && r53=0 || r53=$?
[ "$r53" -eq 0 ] || { echo "  ❌ FAIL 单跑存在的绿闸门应退出 0：$(cat "$O53")"; exit 1; }
grep -q '✅ guardrail:M001' "$O53" || { echo "  ❌ FAIL 应报告 guardrail:M001 通过"; exit 1; }
grep -qE '矩阵对账：总 2 = 实跑 0 \+ 复用 0 \+ 跳过 2' "$O53" || { echo "  ❌ FAIL 聚焦单跑 guardrail 时矩阵行应全计入跳过：$(tail -2 "$O53")"; exit 1; }
# 断2：单跑红项——退出码非 0，不得静默放行
( cd "$S53" && bash scripts/verify.sh --test guardrail:M002 ) >"$O53" 2>&1 && { echo "  ❌ FAIL 红闸门单跑应非 0 退出"; exit 1; }
grep -q '❌ guardrail:M002' "$O53" || { echo "  ❌ FAIL 应点名失败的 guardrail:M002"; exit 1; }
# 断3：不存在的编号——显式失败且指向踩坑注册表（非“名字打错？”误导向 checks.tsv）
( cd "$S53" && bash scripts/verify.sh --test guardrail:M999 ) >"$O53" 2>&1 && { echo "  ❌ FAIL 不存在的 guardrail 编号应显式失败"; exit 1; }
grep -q 'E_TEST_GUARDRAIL_NOT_FOUND' "$O53" || { echo "  ❌ FAIL 应报 E_TEST_GUARDRAIL_NOT_FOUND 并指向 memory.tsv：$(cat "$O53")"; exit 1; }
# 绿1：不带前缀——矩阵名聚焦旧语义不变；乱名仍报 checks.tsv 无匹配
( cd "$S53" && bash scripts/verify.sh --test fast ) >"$O53" 2>&1 || { echo "  ❌ FAIL 矩阵名单跑应绿"; exit 1; }
( cd "$S53" && bash scripts/verify.sh --test no_such_check ) >"$O53" 2>&1 && { echo "  ❌ FAIL 乱名应显式失败（防假绿）"; exit 1; }
grep -q 'checks.tsv 无匹配' "$O53" || { echo "  ❌ FAIL 非 guardrail 乱名保持旧文案"; exit 1; }
rm -f "$O53"; rm -rf "$S53"
echo "  ✅ PASS verify --test guardrail 单跑（绿/红/乱名三态 + 矩阵旧语义不变）"

echo "== T54: taskid-leak --file 单文件模式 + diag.tsv 接线（编号泄漏防线前移到编辑后当场）=="
F54=$(mktemp -d)
git -C "$F54" init -q && git -C "$F54" config user.email t@t && git -C "$F54" config user.name t
mkdir -p "$F54/.harness/tasks" "$F54/scripts" "$F54/docs"
cp "$ROOT/scripts/taskid-leak.sh" "$ROOT/scripts/diag.sh" "$F54/scripts/"
printf '# ZQ9 重启快进\n' > "$F54/.harness/tasks/ROADMAP.md"
O54=$(mktemp)
# 断1：域内文档含注册编号——--file 应报该文件命中行（与全量同格式），且全量模式同判红（两模式同源一致）
printf '参见 ZQ9 任务\n' > "$F54/docs/a.md"
( cd "$F54" && bash scripts/taskid-leak.sh --file docs/a.md ) >"$O54" 2>&1 && { echo "  ❌ FAIL --file 应抓出泄漏"; exit 1; }
grep -q 'docs/a.md:' "$O54" || { echo "  ❌ FAIL --file 应定位到文件+行号：$(cat "$O54")"; exit 1; }
( cd "$F54" && bash scripts/taskid-leak.sh ) >"$O54" 2>&1 && { echo "  ❌ FAIL 全量模式同内容应同样红（两模式同源一致性）"; exit 1; }
# 绿1：干净文件——silent 口径零输出退出 0
printf '领域语言描述，无编号\n' > "$F54/docs/ok.md"
( cd "$F54" && bash scripts/taskid-leak.sh --file docs/ok.md ) >"$O54" 2>&1 || { echo "  ❌ FAIL 干净文件 --file 应绿"; exit 1; }
[ -s "$O54" ] && { echo "  ❌ FAIL 绿路径不得有输出（silent 口径）"; exit 1; }
# 绿2：任务文档域/豁免域同样生效
( cd "$F54" && bash scripts/taskid-leak.sh --file .harness/tasks/ROADMAP.md ) >"$O54" 2>&1 || { echo "  ❌ FAIL 任务文档域 --file 应放行"; exit 1; }
printf 'ZQ9\n' > "$F54/.harness/taskid-allow.txt"
( cd "$F54" && bash scripts/taskid-leak.sh --file docs/a.md ) >"$O54" 2>&1 || { echo "  ❌ FAIL 裸 ID 全域豁免 --file 同样生效：$(cat "$O54")"; exit 1; }
unlink "$F54/.harness/taskid-allow.txt"
# 绿3：gitignored 文件不进判定（与全量扫描域一致：ls-files --exclude-standard 不可见的文件 --file 也不报）
printf 'ZQ9 入忽略产物\n' > "$F54/docs/gen.md"
printf 'docs/gen.md\n' >> "$F54/.gitignore"
( cd "$F54" && bash scripts/taskid-leak.sh --file docs/gen.md ) >"$O54" 2>&1 || { echo "  ❌ FAIL gitignored 文件 --file 应静默（两模式扫描域一致）"; exit 1; }
unlink "$F54/docs/gen.md"; unlink "$F54/.gitignore"
# 断2：路径不存在——fail-visible 显式报错（接线错不得静默假绿）
( cd "$F54" && bash scripts/taskid-leak.sh --file docs/nosuch.md ) >"$O54" 2>&1 && { echo "  ❌ FAIL 不存在的路径应显式报错"; exit 1; }
# 接线钉：模板 diag.tsv 登记行存在（分发件携带）+ 沙箱内经 diag.sh 走通编辑后检查回路
awk -F'\t' -v want='scripts/taskid-leak.sh --file' '$1=="*.md" && $2==want{f=1} END{exit !f}' "$ROOT/.harness/diag.tsv" || { echo "  ❌ FAIL 模板 .harness/diag.tsv 应登记 *.md → taskid-leak --file 行（防线前移接线）"; exit 1; }
printf '*.md\tscripts/taskid-leak.sh --file\n' > "$F54/.harness/diag.tsv"
( cd "$F54" && bash scripts/diag.sh docs/ok.md ) >"$O54" 2>&1 || { echo "  ❌ FAIL diag 干净文件应绿：$(cat "$O54")"; exit 1; }
( cd "$F54" && bash scripts/diag.sh docs/a.md ) >"$O54" 2>&1 && { echo "  ❌ FAIL diag 对泄漏文件应报非 0"; exit 1; }
grep -q 'ZQ9' "$O54" || { echo "  ❌ FAIL diag 报告应携带命中详情"; exit 1; }
rm -f "$O54"; rm -rf "$F54"
echo "  ✅ PASS taskid-leak --file（泄漏/干净/任务域/豁免/ignored/缺路径六态）+ diag 接线钉"

# ── T55：settle 快档分档（current.md 2026-12-19，HC 四项已批）──
echo "== T55: verify --fast 快档——慢声明项跳过并点名、未声明项目零破坏、快档绿不冒充全量绿、非法声明显式失败 =="
S55=$(mktemp -d)
( cd "$S55" && git init -q . && git config user.email t@t && git config user.name t )
mkdir -p "$S55/scripts" "$S55/.harness"
cp "$ROOT/scripts/verify.sh" "$ROOT/scripts/fingerprint.sh" "$ROOT/scripts/verify-cache.sh" "$S55/scripts/"
: > "$S55/.harness/required-files.txt"
: > "$S55/.harness/memory.tsv"
printf 'fastcheck\ttouch ok_fast\nslowcheck\ttouch ok_slow\t\t\tslow\n' > "$S55/.harness/checks.tsv"
O55=$(mktemp)
# 断1：全量（无档参数）——慢项照跑（向后兼容：既有调用方零变化）
( cd "$S55" && bash scripts/verify.sh ) >"$O55" 2>&1 || { echo "  ❌ FAIL 全量应绿：$(cat "$O55")"; exit 1; }
[ -f "$S55/ok_fast" ] && [ -f "$S55/ok_slow" ] || { echo "  ❌ FAIL 全量模式下两个检查都应实际执行"; exit 1; }
rm -f "$S55/ok_fast" "$S55/ok_slow"
# 断2：快档——慢声明项不执行、汇总点名被跳项、对账恒等式成立（实跑1+复用0+跳过1≡总2）
( cd "$S55" && bash scripts/verify.sh --fast ) >"$O55" 2>&1 || { echo "  ❌ FAIL 快档应绿：$(cat "$O55")"; exit 1; }
[ -f "$S55/ok_fast" ] || { echo "  ❌ FAIL 快档应执行秒级项"; exit 1; }
[ ! -f "$S55/ok_slow" ] || { echo "  ❌ FAIL 快档不得执行慢声明项"; exit 1; }
grep -q 'slowcheck' "$O55" || { echo "  ❌ FAIL 被跳过的慢项应在汇总点名（不得静默丢条目）：$(cat "$O55")"; exit 1; }
grep -qE '总 2 = 实跑 1 \+ 复用 0 \+ 跳过 1' "$O55" || { echo "  ❌ FAIL 快档对账恒等式不成立：$(tail -2 "$O55")"; exit 1; }
rm -f "$S55/ok_fast" "$S55/ok_slow"
# 断3：零破坏——无慢声明时，快档与全量逐项执行一致
printf 'fastcheck\ttouch ok_fast\nothercheck\ttouch ok_other\n' > "$S55/.harness/checks.tsv"
( cd "$S55" && bash scripts/verify.sh --fast ) >"$O55" 2>&1 || { echo "  ❌ FAIL 无慢声明快档应绿"; exit 1; }
[ -f "$S55/ok_fast" ] && [ -f "$S55/ok_other" ] || { echo "  ❌ FAIL 未声明慢=默认快项，快档须全执行（消费者零破坏）"; exit 1; }
rm -f "$S55/ok_fast" "$S55/ok_other"
# 断4：非法档位列声明——显式失败点名，不得静默降级为快项（拼写错的防线不得悄悄失效）
printf 'fastcheck\ttouch ok_fast\nbadcheck\ttrue\t\t\tsloow\n' > "$S55/.harness/checks.tsv"
( cd "$S55" && bash scripts/verify.sh ) >"$O55" 2>&1 && { echo "  ❌ FAIL 非法档位声明应阻塞"; exit 1; }
grep -q 'E_TIER_DECL_INVALID' "$O55" || { echo "  ❌ FAIL 应报 E_TIER_DECL_INVALID：$(cat "$O55")"; exit 1; }
# 结论隔离：先快档全绿（慢项未跑），再全量——慢项必须仍被实际执行（快档绿不构成全量证据）
printf 'fastcheck\ttouch ok_fast\nslowcheck\ttouch ok_slow\t\t\tslow\n' > "$S55/.harness/checks.tsv"
( cd "$S55" && bash scripts/verify.sh --quiet --fast ) >"$O55" 2>&1 || { echo "  ❌ FAIL 快档quiet应绿"; exit 1; }
[ ! -f "$S55/ok_slow" ] || { echo "  ❌ FAIL quiet快档也不得跑慢项"; exit 1; }
( cd "$S55" && bash scripts/verify.sh --quiet ) >"$O55" 2>&1 || { echo "  ❌ FAIL 后续全量应绿"; exit 1; }
[ -f "$S55/ok_slow" ] || { echo "  ❌ FAIL 快档全绿后全量仍须实跑慢项（结论隔离，防假绿）"; exit 1; }
# 缓存档位契约：verify-cache.sh 写读带 tier，旧调用方单参数兼容；stop 接线钉 --fast
FP55=$( cd "$S55" && bash scripts/fingerprint.sh )
bash "$S55/scripts/verify-cache.sh" write "$FP55" fast >/dev/null 2>&1 || { echo "  ❌ FAIL 缓存写入(fast档)应成功"; exit 1; }
grep -q 'fast' "$S55/.harness/verify-cache" || { echo "  ❌ FAIL 缓存文件应记录档位"; exit 1; }
bash "$S55/scripts/verify-cache.sh" match "$FP55" >/dev/null 2>&1 || { echo "  ❌ FAIL 同指纹 match 应命中（旧调用方单参数兼容）"; exit 1; }
grep -q -- '--fast' "$ROOT/.pi/extensions/harness-stop.ts" || { echo "  ❌ FAIL harness-stop 应接线 --fast（settle 换档）"; exit 1; }
rm -f "$O55"; rm -rf "$S55"
echo "  ✅ PASS settle 快档（全量兼容/跳慢点名/零破坏/非法声明显式红/结论隔离/缓存档位/stop接线）"

# ---------------------------------------------------------------------------
echo "== T56: guard bash 矩阵新形态运行态钉——回滚类命令进确认面、force-with-lease 不再被硬拒、force 维持硬拒、分支切换不误伤 =="
if command -v node >/dev/null 2>&1 && node --experimental-strip-types -e "" >/dev/null 2>&1; then
  S56=$(mktemp -d)
  mkdir -p "$S56/.harness/tasks" "$S56/scripts" "$S56/ext-stub/node_modules/@earendil-works/pi-coding-agent"
  printf '{"name":"@earendil-works/pi-coding-agent","version":"0.0.0","type":"module","main":"index.js"}' > "$S56/ext-stub/node_modules/@earendil-works/pi-coding-agent/package.json"
  printf 'export const isToolCallEventType = (n, e) => !!e && (e.name === n || e.toolName === n);\nexport default {};\n' > "$S56/ext-stub/node_modules/@earendil-works/pi-coding-agent/index.js"
  cp "$ROOT/.pi/extensions/harness-guard.ts" "$S56/ext-stub/harness-guard.ts"
  cat > "$S56/ext-stub/probe56.mjs" <<'EOF'
const m = await import("./harness-guard.ts")
let h
m.default({ on: (ev, fn) => { if (ev === "tool_call") h = fn } })
const fail = (msg) => { console.error(msg); process.exit(1) }
const bash = (command) => h({ toolName: "bash", input: { command } }, { mode: "print" })
// 确认面：print 模式无弹窗 → fail-closed 拦截，但文案必须是"人工批准"类（非 deny 硬禁），且不得回退成 deny
for (const c of ["git restore src/a.ts", "git checkout -- src/a.ts", "git checkout .", "git clean -fd", "git push --force-with-lease origin main"]) {
  const r = await bash(c)
  if (!(r?.block === true && r.reason.includes("人工批准") && !r.reason.includes("硬规则禁止"))) fail(`应进确认面被拦: ${c}`)
}
// deny 面不变
for (const c of ["git push --force origin main", "rm -rf /tmp/x", "git reset --hard"]) {
  const r = await bash(c)
  if (!(r?.block === true && r.reason.includes("硬规则禁止"))) fail(`应硬拒: ${c}`)
}
// 非禁区形态不误伤
for (const c of ["git checkout main", "git status", "echo ok"]) {
  const r = await bash(c)
  if (r !== undefined) fail(`不应被拦: ${c}`)
}
console.log("guard-ask-matrix-ok")
EOF
  ( cd "$S56" && node --experimental-strip-types --no-warnings ext-stub/probe56.mjs >/dev/null 2>&1 ) || { echo "  ❌ FAIL T56 guard 矩阵新形态运行态断言未通过（手跑 ext-stub/probe56.mjs 看详情）"; exit 1; }
  rm -rf "$S56"
  echo "  ✅ PASS T56 guard bash 矩阵新形态（回滚进确认/with-lease豁免/force硬拒/分支不误伤）"
else
  echo "  （无 node 或 node 不支持 strip-types（需 ≥22.6）：跳过 T56，不判假红）"
fi

# ---------------------------------------------------------------------------
echo "== T57: forbidden.txt 坏行隔离（单行非法正则不连坐整层）+ 注入面呈报（坏行 E_GUARD_FORBIDDEN_BADLINE / 未锚定 E_GUARD_ROOT_UNANCHORED）=="
if command -v node >/dev/null 2>&1 && node --experimental-strip-types -e "" >/dev/null 2>&1; then
  S57=$(mktemp -d)
  mkdir -p "$S57/.harness" "$S57/ext-stub/node_modules/@earendil-works/pi-coding-agent" "$S57/empty"
  printf '{"name":"@earendil-works/pi-coding-agent","version":"0.0.0","type":"module","main":"index.js"}' > "$S57/ext-stub/node_modules/@earendil-works/pi-coding-agent/package.json"
  printf 'export const isToolCallEventType = (n, e) => !!e && (e.name === n || e.toolName === n);\nexport default {};\n' > "$S57/ext-stub/node_modules/@earendil-works/pi-coding-agent/index.js"
  cp "$ROOT/.pi/extensions/harness-guard.ts" "$S57/ext-stub/harness-guard.ts"
  cp "$ROOT/.pi/extensions/harness-status.ts" "$S57/ext-stub/harness-status.ts"
  printf '# 注释\n\nDROP SCHEMA\nfoo ( bar\n' > "$S57/.harness/forbidden.txt"
  cat > "$S57/ext-stub/probe57.mjs" <<'EOF'
import { existsSync } from "node:fs"
const g = await import("./harness-guard.ts")
let h
g.default({ on: (ev, fn) => { if (ev === "tool_call") h = fn } })
const fail = (msg) => { console.error(msg); process.exit(1) }
const bash = (command) => h({ toolName: "bash", input: { command } }, { mode: "print" })
// 正常行仍生效
const r2 = await bash("DROP SCHEMA public")
if (!(r2?.block === true)) fail("正常禁区行在坏行存在时必须仍拦截")
const s = await import("./harness-status.ts")
let f
s.default({ on: (ev, fn) => { if (ev === "before_agent_start") f = fn } })
const ev1 = { systemPromptOptions: { sections: {} } }
await f(ev1, {})
const sec1 = ev1.systemPromptOptions.sections["harness-status"]
if (!sec1.includes("E_GUARD_FORBIDDEN_BADLINE")) fail("坏行必须在注入面呈报（不静默降级）")
process.chdir("empty")
const ev2 = { systemPromptOptions: { sections: {} } }
await f(ev2, {})
const sec2 = ev2.systemPromptOptions.sections["harness-status"]
if (!sec2.includes("E_GUARD_ROOT_UNANCHORED")) fail("未锚定目录必须显式告警，不得静默输出 0 项假健康")
console.log("status-alert-ok")
EOF
  ( cd "$S57" && node --experimental-strip-types --no-warnings ext-stub/probe57.mjs >/dev/null 2>&1 ) || { echo "  ❌ FAIL T57 坏行隔离/注入面呈报断言未通过（手跑 ext-stub/probe57.mjs 看详情）"; exit 1; }
  rm -rf "$S57"
  echo "  ✅ PASS T57 forbidden 坏行不连坐 + 两类告警注入可见"
else
  echo "  （无 node 或 node 不支持 strip-types（需 ≥22.6）：跳过 T57）"
fi

# ---------------------------------------------------------------------------
echo "== T58: 拦截形态双向同步——AGENTS 禁区 1 声称的形态必须在矩阵源码存在，矩阵新增形态必须落字面 =="
row58=$(grep -m1 "高风险破坏性动作" "$ROOT/AGENTS.md")
guard58="$ROOT/.pi/extensions/harness-guard.ts"
for form in "rm -rf" "git push --force" "git reset --hard" "git push" "git restore" "git checkout --" "git clean -f" "psql" "mysql" "terraform apply" "DROP TABLE" "DELETE FROM"; do
  grep -qF -- "$form" "$guard58" || { echo "  ❌ FAIL 禁区声称形态 '$form' 不在 guard 源码（文字超售工件=本任务立项病）"; exit 1; }
  echo "$row58" | grep -qF -- "$form" || { echo "  ❌ FAIL 矩阵形态 '$form' 未落 AGENTS 禁区 1 字面（下次加行忘同步即重蹈）"; exit 1; }
done
grep -qF "with-lease" "$guard58" && echo "$row58" | grep -qF "force-with-lease" || { echo "  ❌ FAIL force-with-lease 豁免未双向落字"; exit 1; }
echo "  ✅ PASS T58 AGENTS↔guard 形态清单双向对账"

echo "== T59: Settled Decisions 回复证据判定（tasklist --audit settled 计数，grill-me 交接工件）=="
cat > .harness/tasks/current.md <<'EOF'
# Task
demo
# Human Confirmation
- [x] 假设 | 用户回复：同意
## Handover Artifact
### Settled Decisions
- 用方案B | 用户回复：拍板B
- 孤儿决策无证据
### Non-Goals
- 不做X
EOF
rc=0; out=$(bash scripts/tasklist.sh --audit 2>&1) || rc=$?
[ "$rc" = 1 ] || { echo "  ❌ FAIL Settled 条目缺回复证据时 --audit 应 exit 1"; exit 1; }
printf '%s\n' "$out" | grep -qx 'settled=1' || { echo "  ❌ FAIL settled 计数应为1，实际: $(printf '%s\n' "$out" | tr '\n' '|')"; exit 1; }
printf '%s\n' "$out" | grep -q '孤儿决策无证据' || { echo "  ❌ FAIL 应逐条列出 Settled 违规行"; exit 1; }
rc2=0; out2=$(bash scripts/tasklist.sh 2>&1) || rc2=$?
printf '%s\n' "$out2" | grep -qx 'pending=0' || { echo "  ❌ FAIL 默认展示模式 pending 不计 settled（T18 契约不动），实际: $out2"; exit 1; }
printf '# Task\ndemo\n# Human Confirmation\n- [x] a | 用户回复：同意\n### settled decisions\n- 小写节名匹配 | 用户回复：拍板\n' > .harness/tasks/current.md
rc3=0; out3=$(bash scripts/tasklist.sh --audit 2>&1) || rc3=$?
[ "$rc3" = 0 ] && printf '%s\n' "$out3" | grep -qx 'settled=0' || { echo "  ❌ FAIL 节名大小写不敏感+证据齐全应放行（期望 exit 0/settled=0，实际 rc=${rc3}）"; exit 1; }
printf '# Task\ndemo\n# Human Confirmation\n- [x] a | 用户回复：同意\n' > .harness/tasks/current.md
bash scripts/tasklist.sh --audit | grep -qx 'settled=0' || { echo "  ❌ FAIL 无 Settled 节应输出 settled=0（存量消费方零破坏）"; exit 1; }
# 反置节序（Settled 在 HC 之前，grill-me 交接工件常见形态）：HC 节判定不得被上一节状态串染
cat > .harness/tasks/current.md <<'EOF'
# Task
demo
## Settled Decisions
- 用方案B | 用户回复：拍板
# Human Confirmation
- [x] 假设1 无回复证据
EOF
rc4=0; out4=$(bash scripts/tasklist.sh --audit 2>&1) || rc4=$?
[ "$rc4" = 1 ] || { echo "  ❌ FAIL 反置节序下 HC 无回复勾选仍应阻塞"; exit 1; }
printf '%s\n' "$out4" | grep -qx 'noreply=1' || { echo "  ❌ FAIL 反置节序 HC 勾选应计 noreply（不串 settled），实际: $(printf '%s\n' "$out4" | tr '\n' '|')"; exit 1; }
printf '%s\n' "$out4" | grep -qx 'settled=0' || { echo "  ❌ FAIL 反置节序证据齐全的 Settled 条目不应误计"; exit 1; }
rm -f .harness/tasks/current.md
echo "  ✅ PASS T59 Settled 回复证据判定（计数/违规行/展示面零渗透/存量兼容/反置节序不串染）"

echo "== T60: 覆盖归档对账（HEAD 未勾项 + 任务被替换 + 本批无归档痕迹 → deliver 阻塞）=="
git init -q . >/dev/null 2>&1 || true   # 组级过滤模式不含 T2 的仓根 init（line 100），自带仓保证独立可跑
git rev-parse --git-dir >/dev/null 2>&1 || { echo "  ❌ FAIL T60 沙箱 git 初始化失败"; exit 1; }
git config user.email t@t && git config user.name t
printf 'smoke\ttrue\n' > .harness/checks.tsv
: > .harness/append-only.txt   # 沙箱无 CHANGELOG.md 等声明面文件，清掉避免本组断言混入无关失败
bash scripts/baseline.sh snap >/dev/null
git add -A >/dev/null 2>&1 && git commit -qm t60-base >/dev/null 2>&1
printf '# Task\n任务甲：加闸门用例\n# Diagnostics\n- 复现命令：x\n# Human Confirmation\n- [ ] 假设1未确认\n' > .harness/tasks/current.md
git add .harness/tasks/current.md && git commit -qm t60-head >/dev/null 2>&1
# 攻击形态：换新任务且新规格自带完整回复证据（HC-GATE 查不出伪造的批准文字；归档缺失是可机验的缺口）
printf '# Task\n任务乙：改README\n# Diagnostics\n- 复现命令：x\n# Human Confirmation\n- [x] 假设1 | 用户回复：同意\n' > .harness/tasks/current.md
rc=0; out=$(bash scripts/deliver.sh 2>&1) || rc=$?
[ "$rc" = 1 ] || { echo "  ❌ FAIL 静默覆盖未完成任务应阻塞（rc=${rc}，末三行: $(printf '%s' "$out" | tail -3 | tr '\n' '|')）"; exit 1; }
printf '%s' "$out" | grep -q '覆盖未归档' || { echo "  ❌ FAIL 阻塞输出应点名覆盖未归档（E_OVERWRITE_UNARCHIVED）"; exit 1; }
grep -q 'E_OVERWRITE_UNARCHIVED' .harness/gate-log.tsv || { echo "  ❌ FAIL 拦截应落 gate-log 账本（观测面单源）"; exit 1; }
mkdir -p .harness/tasks/archive
printf '已归档\n' > .harness/tasks/archive/2026-12-22-t60-任务甲.md
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 补归档痕迹后应放行"; exit 1; }
rm -f .harness/tasks/archive/2026-12-22-t60-任务甲.md
# 同任务续作（描述行未变）：不触发对账
printf '# Task\n任务甲：加闸门用例\n# Diagnostics\n- 复现命令：x\n# Human Confirmation\n- [x] 假设1 | 用户回复：同意\n' > .harness/tasks/current.md
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL 同任务标题续作不应误伤（假设1）"; exit 1; }
# 新规格连 # Task 标题都没有（仅 # Scope 即可过规格正文判定）：与整行替换同判，堵标题旁路
printf '# Scope\n改文档\n# Diagnostics\n- 复现命令：x\n# Human Confirmation\n- [x] 假设1 | 用户回复：同意\n' > .harness/tasks/current.md
rc=0; out=$(bash scripts/deliver.sh 2>&1) || rc=$?
[ "$rc" = 1 ] || { echo "  ❌ FAIL 无 Task 标题的新规格覆盖未完成任务也应拦（rc=${rc}）"; exit 1; }
printf '%s' "$out" | grep -q '覆盖未归档' || { echo "  ❌ FAIL 无 Task 标题覆盖应点名覆盖未归档"; exit 1; }
printf '# Task\n任务甲：加闸门用例\n# Diagnostics\n- 复现命令：x\n# Human Confirmation\n- [x] 假设1 | 用户回复：同意\n' > .harness/tasks/current.md
# HEAD 全勾（已完结）后换任务：不对账（假设2，git 有原件损害低）
git add .harness/tasks/current.md && git commit -qm t60-checked >/dev/null 2>&1
printf '# Task\n任务丙：文档同步\n# Diagnostics\n- 复现命令：x\n# Human Confirmation\n- [x] 假设1 | 用户回复：同意\n' > .harness/tasks/current.md
rc=0; out=$(bash scripts/deliver.sh 2>&1) || rc=$?
[ "$rc" = 0 ] || { echo "  ❌ FAIL HEAD 全勾时不做覆盖对账（假设2），rc=${rc}"; exit 1; }
# deliver 1/6 消费 settled 计数（与 --audit 同源）：Settled 无证据 → E_SETTLED_NOREPLY 阻塞；补证据 → 放行
printf '# Task\n任务丁：settled 交付拦\n# Diagnostics\n- 复现命令：x\n# Human Confirmation\n- [x] 假设1 | 用户回复：同意\n## Settled Decisions\n- 孤儿决策无证据\n' > .harness/tasks/current.md
rc=0; out=$(bash scripts/deliver.sh 2>&1) || rc=$?
[ "$rc" = 1 ] || { echo "  ❌ FAIL Settled 无证据条目 deliver 应阻塞（rc=${rc}）"; exit 1; }
printf '%s' "$out" | grep -q 'Settled Decisions 节存在无用户回复证据' || { echo "  ❌ FAIL 阻塞输出应点名 Settled 证据缺失"; exit 1; }
grep -q 'E_SETTLED_NOREPLY' .harness/gate-log.tsv || { echo "  ❌ FAIL settled 拦截应落 gate-log 账本（观测面单源）"; exit 1; }
printf '# Task\n任务丁：settled 交付拦\n# Diagnostics\n- 复现命令：x\n# Human Confirmation\n- [x] 假设1 | 用户回复：同意\n## Settled Decisions\n- 孤儿决策无证据 | 用户回复：确认\n' > .harness/tasks/current.md
bash scripts/deliver.sh >/dev/null 2>&1 || { echo "  ❌ FAIL Settled 证据补齐后 deliver 应放行"; exit 1; }
rm -f .harness/tasks/current.md
echo "  ✅ PASS T60 覆盖归档对账（攻击拦/归档放/续作放/无标题拦/已完结豁免）+ settled 交付拦放"

echo
echo "== 全部测试通过 =="
