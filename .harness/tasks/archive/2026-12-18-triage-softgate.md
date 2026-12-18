# Task
把"记录时分流"判据写进 propose 阶段单源——驱动：用户在 diagnostics-demo-v2 会话中从 basis 一路推到"三方接力（dashboard 哨兵 / diag 案卷 / log 兜底）"模型后指出：**这套判断现在只存在于对话记忆里，应写入 harness，让 propose 阶段就为未来排查备好上下文**。现有模板只说"填六要素"，没给提案人分流公式——结果两类病：把一切塞进 diag（成本爆炸）或以为 diag 全够了（无决策处盲）。

变更（两处单源 + 载体发布 0.2.13）：
1. `.harness/tasks/task-template.md` Diagnostics 节的软判据行 → 三问分流判据（能重建决策→六要素 / 只能报异常→上线信号 / 都不沾→log 兜底或不加，无人认领=噪音）+ 边界声明（诊断面只覆盖有决策发生的点，无决策故障路径由 log 兜底、复现命令仍须填）；
2. `.wiki/diagnostics.md` §4.4 消费面加"三方接力动线"段（AI 排查 = 信号报案→码聚合定性→案卷取证→log 下钻→复现归零；概念层内容进 wiki 不进模板，守规则分层省 token）；
3. CHANGELOG `## 0.2.13` 编号节（消费者同步要点）+ package.json 0.2.12→0.2.13。

# Scope
允许修改：.harness/tasks/task-template.md、.wiki/diagnostics.md（本地件）、CHANGELOG.md、package.json
不允许修改：scripts/、tests/、docs/、.pi/skills/、README/USAGE

# Context / Inputs
- 会话来源（2026-12-18，diagnostics-demo-v2）：log vs diag vs dashboard 分工四轮讨论；demo 第 04 步六连查即动线可运行版
- 记忆锚：basic-memory「AI 排查视角：日志 vs 观测数据的价值排序（onchain-mev 经验沉淀）」（2026-12-07 软判据雏形，本票补全分流式）
- 模板现有软判据行（本次替换对象）："半年后 AI 只凭本次变更留下的数据 + 失败现场，能否重建决策 / 可聚合 / 可复现"

# Constraints
- 模板常驻每轮上下文——新增文字必须比被替换行信息密度更高且更短小，禁止长段论述进模板（论述归 wiki）
- 三问判据仍是软判据（不进 deliver 硬判——deliver 只判节存在性，既有口径不动）
- T23 对模板的 grep 断言（"Diagnostics" 字样存在）不受影响（已核 harness_test.sh:806-870 无其它钉串）
- CHANGELOG append-only：0.2.13 节纯插入

# Acceptance Criteria
- Given 新任务用模板写 Diagnostics 节，Then 提案人在动笔前即拿到三问分流公式与"log 兜底/噪音"去向，而非只有六要素清单
- Given 替换后模板，Then 原软判据语义保留（重建决策/可聚合/可复现仍可推出），行数不增（省 token 约束）
- Given wiki §4.4，Then 含接力动线且不复述模板判据条文（单源指针）
- bash scripts/deliver.sh exit 0（T23 及 52 套件零破坏）；版本/CHANGELOG 自洽

# Diagnostics（诊断面，行为变更必填）
- 决策点：无运行时代码变更（规则文档面）；本档案即变更记录
- Reason code：不涉及新码
- 对拍点：不适用；验收=文本落点 grep + deliver 全量
- 复现命令：`grep -n "无人认领\|噪音" .harness/tasks/task-template.md && grep -n "接力" .wiki/diagnostics.md`
- 上线信号：消费者仓升级时 CHANGELOG 0.2.13 同步要点可读；本仓 verify 全绿=载体就绪
- 关联键：档案归档号 ↔ CHANGELOG `## 0.2.13` ↔ 本仓 commit（发布形态单 commit，沿用 0.2.12 先例）

# Requirement Quality（需求质量，propose 段强制）
- 验收可观察（grep 命中/退出码/版本字节）；不含实现层指令

# Required Workflow（三段式）
- propose：本规格经用户确认（HC 逐项获用户回复才勾选）
- apply：`bash scripts/baseline.sh snap` → 模板+wiki 改 → CHANGELOG/版本 → `bash scripts/deliver.sh` 全绿
- archive：deliver 通过 → 一次 commit（release 0.2.12 → 0.2.13 形态）→ current.md 归档

# Human Confirmation（待人工确认）
- [x] 需求我理解为：把三方分流判据（重建决策→六要素 / 报异常→信号 / 都不沾→log 或不加）写进 task-template 软判据位，接力动线写进 wiki 消费面，随 0.2.13 载体发布 | 用户回复：开工（2026-12-18，对上轮"值得改+具体差三处"方案的直接批准）
- [x] 假设 1：三问判据仍为软判据不进 deliver 硬判（存在性口径不动，避免又一条"格式礼仪"闸门）| 用户回复：开工（批准时未见异议）
- [x] 假设 2：论述进 wiki、模板只留判据短句（规则分层/省 token 原则）；.wiki/ 为本地件不入库，发布面=template+CHANGELOG+package.json | 用户回复：开工（批准时未见异议）
