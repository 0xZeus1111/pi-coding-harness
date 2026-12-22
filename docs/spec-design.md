# 任务规格全解：每段管什么、谁在执行、缺了会漏什么

> 配套文件：`.harness/tasks/task-template.md`（段落结构与 Diagnostics 判据的**唯一权威来源**）、`.pi/skills/propose/SKILL.md`（起草纪律与任务分解模式的单源）、[deliver-design](deliver-design.md) · [required-files-design](required-files-design.md) · [diagnostics-design](diagnostics-design.md) · [baseline-design](baseline-design.md)（各闸门的消费机制）、[rules-lifecycle-design](rules-lifecycle-design.md)（软规则如何获得/得不到硬保护）。本文不复述模板字段与写作条文，补的是此前只散落在各文件注释里的三件事：**六段各自的设计理由、规格从生到归档的生命周期、每段映射到哪个机械判（能用脚本硬判的检查）**。

## 1. 规格是什么：一个文件的三重身份

写到 `.harness/tasks/current.md` 的这份规格同时是：

1. **给人的承诺**——"要做什么、边界在哪、哪些点我拿不准需要你拍板"，审批 1 读的就是它；
2. **给 agent 的作业单**——改哪些文件、跑哪些命令算完，之后每一轮的状态块都从这里数出来；
3. **给闸门的输入**——不是"写完给人看的散文"：其中 AC 会被脚本逐条执行，HC 的勾选与回复证据、Diagnostics 节的存在非空会被脚本机械校验（六段分工以 §6 总表为准，此处不复述）。

看不懂第三层身份，就会觉得"写规格 = 走形式"；看懂它，每段的存在理由都自动清楚。

## 2. 逐段拆解

六段结构（Task/Scope、Context、Constraints、AC、Diagnostics、HC）+ 三段 harness 固定区（Requirement Quality、Required Workflow、Verification）。每段一行：

| 段 | 回答的问题 | 谁执行它 | 缺了这段会漏什么 |
|---|---|---|---|
| **Task / Scope** | 允许改什么、**禁止改什么** | 评审轴拿真实 diff 对账（无机械判，不许冒充） | "顺手修了个别的"——范围漂移无人对账 |
| **Context / Inputs** | 从哪些文件/日志/文档进入状况 | 执行者与接手人（无机械判） | 换人接手先考古半天 |
| **Constraints** | 哪些红线不能碰（预算/兼容/性能） | 评审轴 | 实现完才发现撞依赖、破坏兼容 |
| **Acceptance Criteria** | **什么叫做完** | 每条转成验收测试，路径钉进 required-files.txt，verify 跑退出码 | 做的人自己定及格线（挪门柱） |
| **Diagnostics** | 上线坏了先查哪 | deliver 判存在性/非空（判据唯一来源在 task-template，本文不复制）；内容质量走评审轴 | 事故时排查思路只存在于当时的会话里（[diagnostics-design](diagnostics-design.md)） |
| **Human Confirmation（HC）** | 哪些决定必须由人拍板 | `tasklist.sh --audit` 统一判定：未勾、或勾选无「用户回复：」证据 → guard 拦开工、deliver 拦收口（收口＝交付前一条命令跑完全部验证） | 方向没人定就开工（见 §3） |
| Verification（固定区） | 用什么命令证明 | deliver 全量执行 + baseline 对比（[deliver-design](deliver-design.md)） | 虚报——"通过"没有可复跑凭证 |

三段固定区不进任务编号、不随任务改写：它们是**机制**不是任务内容（写作纪律归 propose skill 与 AGENTS.md 单源）。

## 3. 核心论证：HC 与 AC 各防一种"做完了"的错

任务交付的失败只有两类，正好对应两段条款——这是六段里唯一必须互相配合才成立的一对：

- **方向错**：东西做出来了、测试全绿，但不是你要的。**质量错**：方向对了、行为不符合说好的标准。

AC 防不了方向错，因为**测试是照着需求写的，需求无法被自己的产物验证**：HC 问题没人回，agent 猜一个参数、再写一套配套测试，绿得毫无意义——全绿恰是方向错最危险的伪装。真实消费者项目实测（记录在本仓 `.harness/memory.tsv` M001）：agent 未等回复按 HC"建议值"自勾开工，方向被推翻，回滚 25 文件、约 40 分钟作废。

HC 也管不了质量——拍板了方向不保证实现正确，那是 AC→测试的活。

所以两条防线是硬序而非并列：**HC 没勾齐，源码编辑根本不被放行（HC-GATE 在工具调用层拦，见 §4）**——机制上直接堵死"先写错再靠测试收尾"这条路；开工之后，"做对没"全部交给 AC 的机械化。**谁也不替代谁，谁也不越界管谁。**

## 4. 生命周期：current.md 是状态机，不是文档

```
propose 起草 ──→ ✋审批1：HC逐条人回+附回复摘要 ──→ apply：红→绿→勾选执行项
     │                                                      │
     │        每轮：状态块现数 `- [ ]`（tasklist 单源）        │
     └── 新任务进来：先归档旧档，绝不静默覆盖 ←── deliver 用同一 --audit 复核 ──✋审批2：复跑+归档
```

三个状态迁移都有机械含义：

- **起草前必须先归档旧档**（propose 流程 0）：current.md 有未勾项时静默覆盖 = 把没走完的审批记录抹掉 = 绕过 HC 闸门，所以"先问人、再落笔"写死在 skill，并自 2026-12-22 起由 deliver 1/6 段机械对账（HEAD 未勾项 + 任务描述行被替换或缺失 + 本批 archive/ 无新增 = 阻塞，E_OVERWRITE_UNARCHIVED，T60 钉）——拦无意非安全边界，口径同 confgate；
- **勾选本身是判定输入**：`- [ ]` 计数进每轮状态块（进度不是模型自述），HC 节的勾选必须带「用户回复：」证据才算数——防"无痕自勾开工"；
- **deliver 通过后同批 commit、归档进 `.harness/tasks/archive/`**：规格连同它的审批链一起留档，事后追责/复盘有原件可查。

## 5. 两种产出模式与编号纪律

| | 默认模式 | 任务分解模式 |
|---|---|---|
| 触发 | 单任务直接 propose | 有设计文档 / 多模块（"拆任务"） |
| 产出 | current.md 六段式 | `.harness/tasks/ROADMAP.md` N 任务清单（每任务 5 字段），再逐任务走默认 propose |
| 执行约束 | — | 边界两两不重叠、验收可转测试、纵向切片（细节单源：propose skill 与 plan-execute skill） |

**编号不出任务文档域**：任务票号与踩坑编号（如 `M001`）这类流程坐标，登记范围只在 `.harness/tasks/` 与 `.harness/memory.tsv`——一旦写进代码域产物（文件名、标识符、指标或下游验收措辞），就被 `task-id-leak` 检查判红；文档正文里随文标注出处是指认来源，不算泄漏（禁列形态全集见 `.harness/architecture.md` §5.3）。理由：任务编号是流程内部坐标，泄漏进代码后，任务归档了标识符还挂在产物里，后来者无从查起。

## 6. 三段式判定来源总表（本文的索引面）

按"谁说了算"给六段分类——**这套设计的诚实之处正在于承认每一段各自的判官不是全能的**：

| 类别 | 段 | 判官 |
|---|---|---|
| 机器直接判 | AC、Verification | 测试与命令的退出码 |
| 机器判格式、人判内容 | HC、Diagnostics | 按段判点见 §2 表：HC 是勾选与「用户回复：」证据格式，Diagnostics 是节存在且非空——形态归脚本（tasklist / deliver 1/6），是否属实归审批人 |
| 只有评审轴和人 | Task/Scope、Context、Constraints | diff 对账、独立评审、审批 2——**没有**机械判替它背书 |

## 一句话

规格 = 开工前把"人要拍的板、命令能跑的判、评审要对的账"三类问题分工写进同一个文件；每段的价值就是它绑定的那个执行者——写规格不是在写作文，是在给闸门配置输入。
