# Task

吸收 onchain-mev 两轮提速实战（11-27 doctest 黑洞案、11-30 缓存改造、12-02 冷跑 184s 实测）中**与语言无关**的机制，上模到本 harness 模板：verify.sh 支持逐项内容指纹缓存（`mode=cache`）与逐项计时（`VERIFY_TIMING=1`），并把"慢检查先量化、测试墙钟先看并行化、缓存只给确定性检查"写成通用验证纪律。**不改任何语言专属工具**。

# Scope

允许修改：
- `scripts/fingerprint.sh` —— 仅将 `git rev-parse HEAD` 并入域1（F1 修复，2026-12-02 人工裁决 B）；哈希结构/其余域/排除逻辑不动
- `scripts/verify.sh` —— 新增 mode=cache 处理、VERIFY_TIMING 计时输出；指纹**必须调用 `scripts/fingerprint.sh` 单一实现**（不变式 5，禁止内嵌第二套指纹算法）
- `scripts/deliver.sh` —— 仅当需要兼容逐项缓存的读写（现有整体指纹缓存文件与之的关系梳理）
- `tests/harness_test.sh` —— 新增缓存/计时行为用例（先红后绿）
- `.harness/checks.tsv` —— 仅**注释**增补 cache 模式说明与"慢检查纪律"，并可新增一条语言中立性闸门；不增删改现有检查项（禁区 3，以本 propose 审批为确认载体）
- `AGENTS.md` —— 「验证阶梯」节补通用纪律（≤5 行，索引级，不展开流程细节）
- `.gitignore` —— 缓存产物不入库
- `README.md` / `USAGE.md` —— 若引用 verify.sh 能力则同步一句

不允许修改：
- `scripts/fingerprint.sh` 算法本体其余部分（单一实现只被调用；例外：F1 修复仅允许并入 HEAD 哈希一行，经人工裁决 B）
- `.pi/extensions/*`（harness-guard/stop/status 时序层不动）
- 任何语言专属内容进 scripts/（cargo / npm / go / pytest 字样不得出现在模板脚本）
- onchain-mev 项目文件（本次只改模板；项目侧应用是后续动作）

# Context / Inputs

- 实测数据：`bm` 笔记《onchain-mev 收口耗时实测与二次提速方案（nextest + clippy cache，待批）》——rust-test 串行冷跑 184s、动 lib 收口 15–20min、无改动重跑 ~7s
- 既有实现参考：`/Users/shouhewu/Downloads/onchain-mev/scripts/verify.sh`（mode=cache / VERIFY_TIMING / --no-cache 已实战两月）
- **反向教训**：onchain-mev 头部注释——2026-11-19 曾做 verify 检查项**并行引擎**，因并发互抢工具链全局锁、失败详情被 "Blocking waiting for file lock" 噪音污染，11-20 用户裁决回滚为串行，结论"可诊断性优先于 wall 提速"。模板保持逐项串行，并行化只发生在**单条检查命令内部**（由项目自选工具链 runner），这是本方案与教训的一致性所在
- 已知缺陷参考：onchain-mev 版 `fp_cached_state "$name"` 在 `run_one` 内引用了外层变量（函数签名只有 cmd/mode）——模板实现须无此类残留，参数显式传递
- 本仓库现状：`scripts/verify.sh` 只有 exit/silent 两模式；`scripts/deliver.sh` 全绿后写整体指纹到 `.harness/verify-cache`（单行文件）；`scripts/fingerprint.sh` 为指纹单一实现（HEAD + tracked diff + untracked 内容，已处理改名/空文件/自指问题）
- `.harness/architecture.md` §1 判据（依赖方向/技术隔离——模板脚本保持中立即符合 1.3 精神）

# Constraints

- **向后兼容**：不带 mode=cache 的项目行为逐字节不变（退出码、✅/❌ 输出、--state、--quiet、空矩阵防空转、guard_empty）
- **fail-safe**：非 git 仓库 / fingerprint.sh 失败 → 一律按"未命中"重跑，绝不因缓存基础设施坏而放行
- **FAIL 永不缓存**；`--no-cache` 与 `--test` 聚焦模式整体绕过缓存（聚焦跑的输入集与全量不同）
- 缓存命中须在 --state 模式下报 PASS（与 baseline.sh 消费语义一致）
- 缓存键 = 工作区内容指纹（fingerprint.sh）+ 检查项定义文件自身（改 checks.tsv 命令 = 键须失效）
- 模板不引入任何新依赖（纯 bash + git + 标准工具）
- TDD：行为变更先写失败测试（不变式 2），新用例进 tests/harness_test.sh 并锁入 required-files 语义

# Acceptance Criteria

- Given checks.tsv 某行标 `mode=cache` 且上轮 PASS，When 工作区内容不变再次运行 verify，Then 该行显示 cache 命中标记、其命令体**实际未执行**（用例以哨兵文件 mtime 证明），总退出码不变
- Given 标 cache 的检查失败，When 再次运行 verify，Then 不复用任何历史结果、命令重跑（FAIL 永不缓存）
- Given 存在 cache PASS 记录，When 工作区任一文件内容变化（含改名/增删空文件），Then 指纹失效、该检查重跑
- Given 缓存存在，When 使用 `--no-cache` 或 `--test X`，Then 所有 cache 行强制重跑
- Given 上轮 cache PASS 存在，When 仅修改 checks.tsv 中该行的命令文本，Then 缓存失效重跑（定义文件在键内）
- When `VERIFY_TIMING=1` 运行 verify，Then 每项输出一行"检查名 + 秒数"，且 PASS/FAIL 判定与退出码与不带该变量时完全一致
- Given 非 git 仓库或指纹计算失败，When 运行 verify，Then cache 行按无缓存执行（fail-safe，无静默放行）
- `verify.sh --state` 输出在缓存命中/未命中两态下语义等价（PASS/FAIL 行格式不变），baseline.sh check 无误报
- Given 全部检查为 cache 行且工作区未变，When 连续两次运行 deliver.sh，Then 第二次 verify 段零命令执行（行为断言，不断言性能数字）
- 现有 harness_test 用例全部保持通过；模板脚本中 grep 不到任何语言专属命令字样（cargo/npm/pytest/go test），且此约束有一条 silent 闸门防回归
- AGENTS.md 验证阶梯节新增通用纪律：慢检查先 `VERIFY_TIMING` 量化再动手；测试行墙钟大头若是串行跑 N 个套件，优先换工具链自带的并行 runner 于**命令内部**（verify 引擎保持串行——可诊断性优先）；cache 只标确定性、只读工作区可见文件的检查
- 指纹域含 HEAD 自身（F1 根治）：Given 干净树且上轮 PASS 已缓存，When 提交新内容（工作区仍干净）后再跑 verify，Then 缓存必失效重跑；连带效果：commit 后 harness-stop 不再复用旧 PASS，属设计性失效非回归

# Human Confirmation（待人工确认，必填）

- [x] F1 裁决（qa 发现：指纹域不含 HEAD，提交后干净树会假命中）| 用户回复：「B」→ 打回补规格，fingerprint.sh 并入 HEAD 哈希后重新收口

- [x] 需求我理解为：把 onchain-mev 实战验证过的"逐项缓存 + 逐项计时 + 慢检查纪律"通用化上模，语言无关、向后兼容、FAIL 不缓存 | 用户回复：「按建议确认」
- [x] 假设 1：缓存键 = 工作区内容指纹 + 检查定义文件指纹，**不含工具链版本**（rustc/go/node 升级后需手动 `--no-cache` 跑一次）。onchain-mev 版把 `rustc -V` 塞进了键，那是语言专属做法；通用化选择"不锁版本 + 文档声明局限"。若你希望版本也进键，需要新增一个"版本命令"声明位（checks.tsv 第四列），复杂度上升 | 用户回复：「按建议确认」→ 选 A：键不含工具链版本，文档声明局限
- [x] 假设 2：`.harness/verify-cache` 从 deliver 专用单行文件**升级为多条目格式**（每检查一行 + 全局一行），deliver.sh 与 harness-stop 的既有读取须同步适配。等价替代：另起目录 `.harness/verify-cache/`，与 deliver 单行文件彻底分离，改动面更小 | 用户回复：「按建议确认」→ 选分离方案（实现注意：与既有单行文件同名冲突，用独立文件名，经 .gitignore 排除出指纹域）
- [x] 假设 3：`--state`（baseline 消费路径）下缓存命中报 PASS 视为"本轮已验证"。若你认为 baseline check 应只认真实执行，则 --state 下禁用 cache | 用户回复：「按建议确认」→ 选 A：命中即报 PASS
- [x] 不确定项：memory.tsv 的 guardrail 是否也允许标 cache？（倾向**不允许**——guardrail 应恒为毫秒级快查，标缓存反而掩盖检测失效）| 用户回复：「按建议确认」→ 不允许
- [x] 不确定项：本仓库 checks.tsv 是否顺手加一条 cache 示例行（如 harness-test 标 cache）用于 dogfood，还是只写注释、保持现有 8 项不动 | 用户回复：「按建议确认」→ 只写注释，8 项不动

# Verification

必须实际执行并报告真实结果（bash scripts/verify.sh 全绿 = exit 0）：
- 新用例先红（TDD 红阶段留执行记录）后绿：bash tests/harness_test.sh
- bash scripts/verify.sh → exit 0（含现有 8 项 + 新语言中立性闸门）
- bash scripts/deliver.sh → 全绿（内含 verify + baseline check + HC 机械校验）
- 连续两次 deliver 冒烟：第二次 cache 行零执行（哨兵断言已在用例内）
- 高风险交付项自查：verify.sh 属硬判闸门层 → 交付前一次 code-reviewer 只读评审 + qa 交叉验证（不变式 3）

# Final Response Format

按 AGENTS.md 交付格式模板输出（已完成 / 修改文件 / 验证（真实执行）/ 未能完成验证），并附：
5. 已知限制（工具链版本不进键；gitignored 输入的指纹盲区声明；缓存产物若被误提交为 tracked 则永不命中——fail-safe 方向，非假绿。**F1 已根治（裁决 B）**：HEAD 哈希并入指纹域，提交/切分支后缓存设意失效重跑；连带 harness-stop 在 commit 后会重验一次，属设计性成本）
6. 建议下一步（onchain-mev 侧应用：rust-test/clippy 行标 cache + nextest 改造，另行确认）
