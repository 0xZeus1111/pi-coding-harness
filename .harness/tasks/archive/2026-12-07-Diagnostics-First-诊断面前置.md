# Task

**诊断面前置（Diagnostics-First）**：把"为将来排查留证据"变成编码阶段的强制交付物。现状缺口：propose / implement-feature / code-review-expert / task-template 均无此要求——harness 观测全是闸门视角（拦坏改动），无证据视角（改完怎么查）。本任务交付：

1. task-template 新增 `# Diagnostics` 节（五要素：决策点记录（含版本标识） / reason code 引用 / 对拍点 / 复现命令（含输入捕获面） / 上线信号；外加贯穿五要素的关联键约定；或显式"无行为变更"声明）——规范唯一来源
2. 三个 skill 补流程挂钩（propose 声明、implement 落地、review 评审轴）——只引用不重复条文（不变式 5）
3. deliver.sh 增机械校验：current.md 有规格正文而 Diagnostics 节缺失/为空/无豁免声明 → 阻塞（与 HC 校验同状态流）
4. 回归测试 T23+（红→绿），经现有 harness-test 闸门覆盖

知识库依据（判据与价值推演的单源）：pi-llmwiki `concepts/诊断面前置：编码期为上线排查留证（harness 优化设计）`（含外部佐证全文：ODD / Last9 / Microsoft SFI / Clink ADR-006 / SaaS Canon / Observability-as-Code）。

外部调研净落入本批条文的三点：上线信号要素（ODD）、关联键约定（Last9 correlated signals）、决策记录含版本标识（Microsoft SFI/Fullsend）；复现命令绑定输入捕获面（Clink）。其余论据属 W3/W4，只留知识库指针。

5. 本规格 current.md 自身补 Diagnostics 节（真实五要素内容，非豁免——本批改 deliver 行为语义，自家闸门必须过得了自家验收，评审 P1-1）

# Scope

允许修改：
- `.harness/tasks/task-template.md`（新增 Diagnostics 节）
- `.pi/skills/propose/SKILL.md`、`.pi/skills/implement-feature/SKILL.md`、`.pi/skills/code-review-expert/SKILL.md`（挂钩，引用单源）
- `scripts/deliver.sh`（Diagnostics 非空校验）
- `tests/harness_test.sh`（新增 T23+ 回归测试；既有 deliver 正路径夹具——T11 `deliver-passes-complete-hc`（L159-161）及同型用例——的 current.md 夹具补 Diagnostics 节属**测试数据更新非断言修改**，允许且必须，评审 P0-1）
- `AGENTS.md`（deliver 能力枚举实际存在两处：三段式 apply 步骤 L44 与不变式 7 L69——**两处同短语各改一处**，避免文档内漂移，评审 P2-1）
- `.pi/agents/code-reviewer.md`（仅加一行挂钩引用新评审轴，条文仍单源在 skill；不重构该文件既有节，评审 P1-4）
- `.harness/tasks/current.md`（本规格自身补 Diagnostics 节，见 Task-5）

不允许修改：
- `scripts/verify.sh` / `.harness/checks.tsv` 任何行语义 / `.harness/required-files.txt` / `.harness/forbidden.txt`（不新增闸门行）
- `.pi/extensions/*`（harness-guard HC-GATE 同步属后续任务，见 HC-A5）
- reason code 注册表 lint（W3）与失败证据卡（W4）——另立任务，本批不做
- 既有归档任务文件（archive/ 只读）

# Context / Inputs

- 项目路径：/Users/shouhewu/Downloads/pi-harness
- 相关文件：`scripts/deliver.sh` L33-57（HC 校验状态流挂载点）；`tests/harness_test.sh`（现 T1-T22 编号，沙箱 mktemp 模式）；`.pi/skills/review/SKILL.md`（与 code-review-expert 的分层：评审轴细则放 expert，review 只挂钩）
- 相关文档：AGENTS.md 不变式 5/7/8、禁区 3；`.harness/architecture.md` §5 编码规约（注释原则相容，不改）
- 知识库：上述三篇 concepts 笔记（价值排序、五要素判据、端到端推演）；本评审整改基线：code-reviewer 独立评审（2026-12-07，ACCEPT-WITH-FIXES：P0-1/P1-1..4/P2-1..4 已全部吸收进上文）

# Constraints

- 单源无漂移：Diagnostics **五要素+关联键**与验收判据**只在 task-template 定义一处**，skills/AGENTS.md/agent 文件只引用不复制。
- 判定锚点预钉死（deliver 实现、T23 断言、模板条文三方共用同一口径，同构于既有 HC 校验 `scripts/deliver.sh:33-57`，评审 P1-2）：
  ① 节标题 = awk 状态机匹配 `^#{1,3}[[:space:]]*Diagnostics`，节尾以下一个 `^#` 为界（判定**限节内**，全文 grep 会让任何讨论豁免机制的规格误放行）；
  ② 豁免锚点 = 节内列表行以 `- 豁免：无行为变更` 开头（列表符前缀降低叙述性误命中）；
  ③ "空" = 节内无非空白字符行。模板骨架占位行视同已填写（见下条已知限制）。
- 闸门只判**声明存在性**，不判内容质量（bash 无法可靠判"日志好不好"）；质量由评审轴兜底。措辞不得夸大为质量保证边界（同 HC-GATE 口径：拦无意，不覆盖刻意绕过）。
- 已知限制显式承认（设计选择非漏洞，评审 P2-3）：闸门**不识别模板占位符骨架**——照抄未填可过存在性检查，此类未填写由评审轴 P1 项兜底；禁止为此临时加行数/关键词阈值（诱发刷字数）。
- 防反向规避：规范须明确"少而自包含、可聚合"为验收判据，禁止以刷 println 凑节；AC1 中"三个月后能否重建决策"类**软判据仅供评审轴引用，不进 deliver 判定**。
- 向后兼容：无 current.md（Direct 模式）路径**零改动**；新校验挂在既有 current.md 存在分支内、append-only 检查之前，不新增步骤编号（评审 P2-4）。不得让历史格式任务在新校验下大面积误拦（判定口径见 HC-A3）。
- TDD：deliver 校验先写失败测试（红）再实现（绿）；**既有测试的断言**不修改（正路径夹具数据补全不算改断言，见 Scope），交付时 deliver.sh 内留 `# DIAGNOSTICS-CHECK` 注释锚供防线存在性测试 grep（仿 T14 惯例，评审 P2-2）。
- 输出卫生：小步改动，不重构无关代码。

# Acceptance Criteria

- AC1 Given 使用者按 task-template 起草新规格，When 查看模板，Then 存在 Diagnostics 节，含五要素（决策点记录须带版本标识；复现命令须说明输入来源与确定性边界；上线信号须给出"确认后不再坏"的可查询数据）、关联键约定（同一案例的五要素证据可用一个键串起）、豁免行标准写法示例（可直接照抄，降低消费项目迁移成本）、软判据走查提示（供评审轴引用，不进 deliver 判定）。
- AC2 Given current.md 含规格正文但 Diagnostics 节缺失、节内为空、或豁免字样出现在节外（反例），When 运行 deliver.sh，Then 阻塞（exit 非 0）并指明原因与修复指引（判定口径 = Constraints 锚点 ①②③）。
- AC3 Given Diagnostics 节有实质内容，或节内含合规豁免行（含纯文档任务照抄豁免行的场景，原 AC4 并入），When 运行 deliver.sh，Then 不因该项阻塞，其余检查行为不变；无 current.md 时 deliver 行为与改前字节级一致。
- AC5 Given code-review-expert 执行评审，Then 存在"证据可定位性"轴：半年后 AI 只凭变更留下的数据 + 失败现场能否定位；诊断面缺失或无上线信号记 P1、内容不可聚合/不自包含/决策记录缺版本标识记 P2。
- AC6 Given propose/implement-feature 流程走查，Then 各自含诊断面步骤（propose=逐决策点填写；implement=声明随实现落地且评审轴核对一致性），条文引用 task-template 单源。
- AC7 上述 deliver 闸门行为（AC2/AC3，含节外豁免反例）有自动化回归测试覆盖（红→绿），另含防线存在性断言（grep deliver.sh 的 `# DIAGNOSTICS-CHECK` 锚）；既有正路径夹具同步补全后全绿；verify.sh exit 0，baseline check 无新增失败。
- AC8 Given 消费项目查 task-template 的 Diagnostics 节，Then 能读到"观测资产是代码"提示（注册表/上线信号查询须入库存审，不在控制台手建）——仅指引性文字，不产生本批硬判。

# Requirement Quality（需求质量，propose 段强制）

- 本规格 AC 均写可观察行为（deliver 退出码/输出、模板与 skill 条文存在性、评审轴条目）；判定锚点是验收口径定义非实现细节（同 HC 校验先例）。
- 验收标准可验证：AC2/AC3（含节外豁免反例）直接转 harness_test 沙箱用例，AC7 含防线存在性断言；AC1/AC5/AC6/AC8 以条文走查验证（grep 可判的锚点词已列）。

# Required Workflow（三段式：propose → apply → archive）

- **propose**：本规格经用户确认（人工审批 1 通过前禁止碰源码；HC 逐项获用户回复才勾选）
- **apply**：改前 `baseline.sh snap` → 先写 T23 失败测试（红）→ 实现 deliver 校验与模板/skills（绿）→ `deliver.sh` 全绿；发现需求级缺陷打回本段，不偷偷修
- **archive**：deliver 通过 → 同一批变更一次 commit → current.md 归档

# Diagnostics（诊断面，本任务行为变更适用）

- 决策点：deliver.sh Diagnostics 校验分支——输入=current.md 全文；判定=放行/阻塞；依据=节存在性+节内豁免行（awk 状态机，锚点见 Constraints）；版本标识=deliver.sh 内容指纹（既有 verify-cache 机制自然钉住）
- Reason code：阻塞输出按三因区分——节缺失 / 节内空 / 豁免在节外（测试可逐个断言，后续接注册表 W3）
- 对拍点：既有 HC 校验状态流——新校验前后其余检查项退出码/输出应零差异（T23 断言"其余检查行为不变"）
- 复现命令：`bash tests/harness_test.sh`（沙箱 mktemp 构造三态+反例夹具，输入即夹具文本、确定性无外部依赖）
- 上线信号：消费项目（onchain-mev）首次带行为变更交付时，deliver 在无 Diagnostics 节场景实际拦截一次（拦截日志=功能生效证据）；后续任务规格中 Diagnostics 节非空率可人工抽查
- 关联键：T23 用例名 `deliver-diagnostics-*` 串起夹具→断言→阻塞输出三处证据

# Human Confirmation（待人工确认，必填）

- [x] 需求我理解为：把"上线后 AI 怎么排查"所需的证据（决策点/reason code/对拍点/复现命令）前置为编码期强制交付物，落进模板+skills+deliver 闸门+评审轴；知识库已沉淀，harness 按本规格优化。 | 用户回复：同意（2026-12-07，含 A1–A7 全部逐项同意）
- [x] 假设 A1：本批范围 = 模板+三 skills+deliver 校验+测试；reason code 注册表 lint（W3）与 verify 失败证据卡（W4，观测四则第 1 条）另立任务接续。建议值：拆（理由：lint 需机制设计，证据卡碰 verify 输出契约，各有独立红绿）。 | 用户回复：同意
- [x] 假设 A2：deliver 只判 Diagnostics **声明存在性**（节存在+非空或显式豁免），内容质量交给评审轴。建议值：是——bash 判不了质量，硬判行数/关键词会诱发刷日志应付闸门。 | 用户回复：同意
- [x] 假设 A3：触发口径 = current.md 存在规格正文即要求 Diagnostics 节（含豁免声明）；不做"按 diff 路径机械判定是否行为变更"。建议值：简单口径+评审兜底——路径判定误伤文档任务、且豁免声明本身就是要 AI 显式思考一次。 | 用户回复：同意
- [x] 假设 A4：AGENTS.md 只在不变式 7 的 deliver 描述里追加"（含 Diagnostics 声明校验）"短语，不新增条目。建议值：追加（不变式 7 是交付纪律索引，遗漏会让规则遗忘者绕过）。 | 用户回复：同意
- [x] 不确定项 A5：harness-guard（编辑期）是否本批同步校验 Diagnostics？AGENTS.md 有"与 HC-GATE 同口径"先例。建议值：本批不动扩展（碰扩展宿主=另一风险面），deliver 单点先行，guard 同步进 W3 评估。 | 用户回复：同意
- [x] 不确定项 A6：消费项目（如 onchain-mev）拿到模板更新后，旧 current.md 无 Diagnostics 节会被新 deliver 阻塞——接受"补一次豁免声明"的迁移成本即可，还是模板版本开关兼容？建议值：接受迁移（声明一次 30 秒），不加版本开关（复杂度不值）。 | 用户回复：同意
- [x] 新增确认 A7（外部调研后扩）：Diagnostics 由四要素扩为**五要素+关联键**（新增"上线信号"= 上线后用什么数据确认功能正常，源自 ODD；关联键 = 同一案例证据的 join key，源自 AI agent 观测栈实践；复现命令绑定输入捕获面）。deliver 仍只判节存在性，扩的是模板条文。建议值：纳入本批——上线信号是"发现静默不对"的线上闭环，缺它诊断面只盖排查不盖验收。 | 用户回复：同意

勾选格式（HC-GATE / deliver 机械校验）：`- [x] 假设 A1 | 用户回复：<摘要>`；无「用户回复：」的勾选视同未确认。

# Verification

必须实际执行并报告真实结果（bash scripts/verify.sh 全绿 = exit 0）：
- bash scripts/verify.sh（经 deliver 内含）
- bash scripts/baseline.sh check（无新增失败）
- 聚焦：tests/harness_test.sh T23+（deliver Diagnostics 闸门：缺失阻塞 / 有内容放行 / 合规豁免行放行 / 节外豁免反例阻塞 / `# DIAGNOSTICS-CHECK` 存在性）
- 走查：task-template 与三 skills + code-reviewer agent 文件条文单源性（引用无复制）
- 自查：本 current.md 补写 Diagnostics 节后须通过新闸门（Task-5，自家验收过自家门）

# Final Response Format

按 AGENTS.md 交付格式模板输出（已完成 / 修改文件 / 验证（真实执行）/ 未能完成验证），并附：
5. 已知限制（deliver 只判存在性、不识别占位符骨架；guard 未同步；W3/W4 未含）
6. 建议下一步（W3 reason 注册表机制、W4 失败证据卡合流）

# 归档备注（2026-12-07 交付）

- 审批 1：HC 8/8 逐项带「用户回复」证据；规格先经一次独立评审（1 P0 + 4 P1 开工前吸收）
- TDD：T23 首跑红（缺节应阻塞 FAIL）→ 实现 → 全绿（39 断言）
- 交付：deliver.sh exit 0（verify 18/18 + baseline 无新增回归 + 自家 Diagnostics 声明过自家闸门）
- 审批 2 前置独立验收：code-reviewer ACCEPT（无 P0/P1）+ qa ACCEPT（三态含控制组归因、红证据 git show HEAD 复现、零越 Scope）；双方 P3 观察已全部收敛（单源残留两处/头注释/节序/消息断言）
- 已知限制：deliver 只判存在性不识别占位骨架（A2）；guard 未同步（A5，W3 评估）；消费项目首跑需补声明（A6）
