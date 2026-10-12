#!/usr/bin/env bash
# harness 小测试 —— 在临时工程跑通 verify/baseline/memory/compliance，断言退出码。
# 用法：bash tests/harness_test.sh
set -eu
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

cp -r "$ROOT/scripts" "$ROOT/.harness" "$T/"
cd "$T"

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
echo "$out" | grep -q "guardrail:true" || { echo "  ❌ FAIL guardrail 未注册"; exit 1; }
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

echo
echo "== 全部测试通过 =="
