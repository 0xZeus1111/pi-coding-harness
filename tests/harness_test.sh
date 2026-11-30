#!/usr/bin/env bash
# harness 小测试 —— 在临时工程跑通 verify/baseline/memory/compliance，断言退出码。
# 用法：bash tests/harness_test.sh
set -eu
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

cp -r "$ROOT/scripts" "$ROOT/.harness" "$T/"
cd "$T"
# 封闭性：清掉项目真配置（required-files/memory/current.md 是部署时填的，测试不依赖它们）
: > .harness/required-files.txt
: > .harness/memory.tsv
rm -f .harness/tasks/current.md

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
  echo "  ❌ FAIL 无痕自勾应阻塞（- [x] 无「用户回复：」证据 = 不算审批，P1-2）"; exit 1
else
  echo "  ✅ PASS deliver-blocks-traceless-selfcheck"
fi
printf '# Task\nGET user by id\n# Scope\n只改 handler\n# Human Confirmation\n- [x] 假设 1 | 用户回复：同意按此实现\n' > .harness/tasks/current.md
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
[ "$(cat .harness/verify-cache)" = "$FP2" ] || { echo "  ❌ FAIL 工作区未变时指纹应稳定（才能命中）"; exit 1; }
echo "  ✅ PASS verify-cache-stable-when-unchanged"
# fingerprint.sh 存在性敏感（P1-1）：先提交基线使 tracked 半边干净，再验证空文件增删/tracked 变更
 git add -A >/dev/null 2>&1 && git commit -qm t13-base >/dev/null 2>&1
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

echo "== T14: HC 机械闸门与收口去重防线存在性（防被静默移除）=="
grep -q 'HC-GATE' "$ROOT/.pi/extensions/harness-guard.ts" || { echo "  ❌ FAIL harness-guard 缺 HC-GATE（未确认禁止改源码）"; exit 1; }
grep -q 'VERIFY-CACHE' "$ROOT/.pi/extensions/harness-stop.ts" || { echo "  ❌ FAIL harness-stop 缺 VERIFY-CACHE（settle 前重复全量）"; exit 1; }
grep -q 'deliver.sh' "$ROOT/.pi/skills/implement-feature/SKILL.md" || { echo "  ❌ FAIL implement-feature 收口未指向 deliver 单命令"; exit 1; }
[ -s "$ROOT/scripts/fingerprint.sh" ] || { echo "  ❌ FAIL 指纹缺单一实现脚本"; exit 1; }
grep -q 'fingerprint.sh' "$ROOT/scripts/deliver.sh" && grep -q 'fingerprint.sh' "$ROOT/.pi/extensions/harness-stop.ts" || { echo "  ❌ FAIL deliver/stop 未共用 fingerprint.sh（双实现=漂移源）"; exit 1; }
grep -q '用户回复' "$ROOT/.pi/extensions/harness-guard.ts" || { echo "  ❌ FAIL HC-GATE 缺勾选回复证据校验（无痕自勾可绕）"; exit 1; }
echo "  ✅ PASS hc-gate-and-cache-defense-present"

echo
echo "== 全部测试通过 =="
