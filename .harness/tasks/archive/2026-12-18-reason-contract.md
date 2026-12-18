# Task
把 reason 注册表条目的**最小契约**写进模板单源，堵住"每个项目注册表长得都不一样"的留白——驱动：用户在 diagnostics-demo-v2 评审时戳穿两件事：①harness 只规定"引用注册表码（封闭集合）"，从不规定注册表一行该有哪些字段，导致 onchain-mev 自设 `ReasonDef{code,meaning,site,action}` 四槽、demo 仓自设 码名+规则文本 两槽，互不兼容；②连 onchain-mev 自己设计的 site 锚也无执法（gen_reason_doc.py 只抄文本进文档，无人验证锚点文件/符号仍存在）——字段设计跑在闸门前面，文件改名即死锚。

变更（两处单源 + 发布载体）：
1. `.harness/tasks/task-template.md` Diagnostics 节 Reason code 行扩写：注册表条目最小契约（①码名 ②一句语义 ③产生处锚——定位格式由项目自定但必须机械可验 ④处置动作）+ 执法要求（项目注册了 reason code 必须同批在 checks.tsv 注册对账：**裸码即红 + 死锚即红**——锚点声明的 文件/符号 grep 不到即红）。
2. `.wiki/diagnostics.md` §4.1 要素表 Reason code 行同步一句话（契约指针，不复述条文——判据单源在 template）。
3. CHANGELOG `## 0.2.12` 条目（含消费者同步要点：纯规则文档面，无闸门逻辑/脚本变化，task-template 属装机下发文件自动到达）+ package.json 版本 0.2.11→0.2.12（载体发布形态，沿用 0.2.11 单 commit 先例）。

# Scope
允许修改：.harness/tasks/task-template.md、.wiki/diagnostics.md、CHANGELOG.md、package.json
不允许修改：scripts/（引擎件零改动——契约是规格填写判据，机械执法归各项目 check 脚本）、.pi/skills/（propose 已声明判据单源在 template，不复述）、tests/、docs/、README/USAGE

# Context / Inputs
- 现场证据：onchain-mev `src/domain/reason.rs:13` ReasonDef 四槽定义；其 `scripts/check_reasons.sh` + `gen_reason_doc.py`（site/action 仅抄录进文档、锚点存在性零执法）
- diagnostics-demo-v2 `lib/reason-registry.js`（两槽形态，本次契约的第二个实现样本）
- 上游讨论定稿：只钉"语义角色+可执法性"，不钉 struct 形状（钉形状=方言字典）

# Constraints
- template 行改动保持单行可 grep（deliver DIAGNOSTICS-CHECK 只判节存在性，不受影响）
- wiki 行只加指针句，禁止把判据条文复制进 wiki（不变式 5 单源无漂移；wiki 复述会造第二个漂移源）
- CHANGELOG append-only：新条目插入 `## 0.2.11` 之上成 `## 0.2.12` 节（纯插入行合规）
- 契约措辞用"必须/MUST"级（规约编写铁律：执法面强硬语气）

# Acceptance Criteria
- Given 消费者按新模板填 Diagnostics 节，When 项目注册 reason code，Then 条目四槽（码名/语义/可验锚/处置）有统一要求，且 checks.tsv 对账行（裸码+死锚）有落点——template 第 32 行文字可直接引用
- Given wiki §4.1 表 Reason code 行，Then 含契约指针句且不含条文复述
- Given package.json 0.2.12 + CHANGELOG 编号节（含消费者同步要点），Then 升级面自洽
- bash scripts/deliver.sh exit 0（52 套件对模板行的既有断言零破坏）

# Diagnostics（诊断面，行为变更必填）
- 决策点：无运行时代码变更（纯规则文档面）；判据变更本身记录于本档案
- Reason code：不涉及新码（本变更定义的是"条目契约"，非码集扩充）
- 对拍点：不适用（无行为实现）；验收以 grep 落点 + deliver 全量闸门为准
- 复现命令：`grep -n "产生处锚" .harness/tasks/task-template.md && grep -n "条目最小契约" .wiki/diagnostics.md`（两处引用位齐 = 契约到达单源）
- 上线信号：消费者项目升级模板时 CHANGELOG 0.2.12 节的同步要点可读；本仓 verify 全绿即载体就绪
- 关联键：本档案归档号 ↔ CHANGELOG `## 0.2.12` 节 ↔ git tag/commit（发布时）

# Requirement Quality（需求质量，propose 段强制）
- 验收均为可观察物（grep 命中、deliver 退出码、版本号字节），无实现层指令（struct 形状、脚本细节留给消费者）

# Required Workflow（三段式）
- propose：本规格经用户确认（HC 逐项获用户回复才勾选）
- apply：`bash scripts/baseline.sh snap` → 三文件改 + 版本号 → `bash scripts/deliver.sh` 全绿
- archive：deliver 通过 → 一次 commit（release: 0.2.11 → 0.2.12 形态）→ current.md 归档

# Human Confirmation（待人工确认）
- [x] 需求我理解为：模板 Diagnostics 的 Reason code 行写入注册表条目最小契约（码名/语义/可验锚/处置 + 裸码死锚双红执法要求），wiki 加指针句，随 0.2.12 载体发布 | 用户回复：两边都改（2026-12-18，批准上游定契约 + demo 仓做示范件的双仓方案）
- [x] 假设 1：契约只钉语义角色与可执法性，不钉 struct 形状/语言细节（Rust/JS 各自组织）——钉形状会退化成方言字典 | 用户回复：两边都改（批准时未见异议）
- [x] 假设 2：随本票做 0.2.12 载体发布（单 commit：契约 + 版本号 + CHANGELOG 编号节，沿用 0.2.11 先例）；push/tag 不自动执行，报告后停 | 用户回复：两边都改（载体发布形态未见异议，远程动作留用户指令）
- [x] 假设 3：tests/ 零改动——既有 52 套件无断言钉模板第 32 行文字（grep 已核实），契约属规则文档面 | 用户回复：两边都改（批准时未见异议）
