# Task
去掉 0.2.13 软判据行里的会话绰号——"（案卷）/（哨兵）"是 2026-12-18 对话中产生的比喻，第一次拿模板的提案人没有上下文托底，读不读得懂全凭运气。模板行改为全实名（六要素条目/上线信号直接指向下方清单），绰号只保留在 wiki 概念层（§4.4 接力段有定义处，合法）。

# Scope
允许修改：.harness/tasks/task-template.md（仅三问分流行措辞）、CHANGELOG.md、package.json
不允许修改：判据语义（三问与"无人认领=噪音"不变）、scripts/、tests/、docs/、.pi/、.wiki/（绰号在概念层有据可查，不动）

# Context / Inputs
- 用户评审原文："这个模型能理解吗, 什么六要素, 之类的"——暴露绰号对外来者的理解成本；本票方案获用户"开工"批准
- 现状行：`- 能重建决策？→进六要素（案卷）；只能报异常说不出原因？→进上线信号（哨兵）；都不沾？→留给 log 兜底或不加——无人认领的观测=噪音。`

# Constraints
- 行数不增、只减信息噪声：实名指向本节内已有条目（"见下"可解析），不引入新词
- 0.2.14 载体发布（装机下发文件必须有版本号才能到达消费者）；CHANGELOG 0.2.13 历史条目禁改（append-only）

# Acceptance Criteria
- Given 新提案人零上下文读模板 Diagnostics 节，Then 三问每问的去向都能在本节文字内定位（无未定义绰号）
- Given 三问语义与"无人认领=噪音"判据，Then 与 0.2.13 逐字等价（纯措辞票）
- bash scripts/deliver.sh exit 0；版本/CHANGELOG 自洽

# Diagnostics（诊断面，行为变更必填）
- 决策点：无运行时变更（规则文档措辞票）；变更记录于本档案
- Reason code：不涉及
- 对拍点：不适用
- 复现命令：`grep -n "案卷\|哨兵" .harness/tasks/task-template.md`（应零命中；wiki 内命中属合法保留）
- 上线信号：消费者仓 CHANGELOG 0.2.14 节可读即到达
- 关联键：本档案 ↔ CHANGELOG `## 0.2.14` ↔ 上游 commit

# Requirement Quality（需求质量，propose 段强制）
- 验收可观察（grep 命中集、语义等价比对、退出码），无实现层指令

# Required Workflow（三段式）
- propose：本规格经用户确认（HC 逐项获用户回复才勾选）
- apply：`bash scripts/baseline.sh snap` → 改行 + 0.2.14 → `bash scripts/deliver.sh` 全绿
- archive：deliver 通过 → 一次 commit → current.md 归档

# Human Confirmation（待人工确认）
- [x] 需求我理解为：模板三问行去绰号改实名（指向本节内条目），wiki 概念层绰号保留（有定义处），随 0.2.14 载体到达消费者；判据语义逐字不变 | 用户回复：开工（2026-12-18，对"微调票"方案的直接批准）
- [x] 假设 1：单独发 0.2.14 而非改写 0.2.13 的 CHANGELOG（append-only 纪律，历史条目不可动）| 用户回复：开工（批准时未见异议）
