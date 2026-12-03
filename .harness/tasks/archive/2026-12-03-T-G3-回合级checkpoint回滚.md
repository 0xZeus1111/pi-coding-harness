# Task

T-G3（ROADMAP 时序层补强之 3/3，大重构保险丝）：回合级 checkpoint——每回合结束自动快照工作区未提交状态（含新增未跟踪文件），可恢复到任一历史回合；为"撤销未提交改动"提供安全出口，替代 `git checkout <file>`（实证教训：onchain-mev 2026-11-23 误伤 40 分钟，bm lessons 在案）。

机制裁决（apply 设计，供审批 2 知情）：不采用官方 git-checkpoint.ts 样例的 `git stash create`——**不含未跟踪文件**，agent 新建的测试文件会漏快照；改用临时索引 `git add -A` + `commit-tree` + `update-ref refs/harness-checkpoint/<turn>`（全量、GC 安全、零 HEAD/工作区侵入）。快照点 = `turn_end`（B1"回合结束"粒度，pi TurnEndEvent 自带 turnIndex）。

# Scope

允许修改：
- 新建 `scripts/checkpoint.sh`（snap/list/restore/status 的单一实现，快照机制全在此）
- 新建 `.pi/extensions/harness-checkpoint.ts`（turn_end 自动 snap + `/restore` 斜杠命令，薄封装引用脚本——T18/T19 同款单源形态）
- `.gitignore` 追加 `.harness/checkpoints/`（B5 已授权；快照索引/status 属本地产物不入库）
- `tests/harness_test.sh` 新增 T21（红→绿，含真扩展功能探针）
- AGENTS.md/README.md/USAGE.md 文档同步（扩展清单四→五 + 禁区 1 回滚出口呼应）

不允许修改：
- `baseline.sh`（状态快照 vs 内容快照，共存不合并，B4/ROADMAP 既定）
- harness-guard / harness-status / harness-diag / harness-stop
- 任何改写用户已提交历史的 git 操作（reset/rebase/amend——机制上不需要）
- `.harness/checks.tsv`（回归由 harness-test 覆盖，同 G4 判定；D5 式授权保留不用）

# Context / Inputs

- 相关文件：`examples/extensions/git-checkpoint.ts`（事件用法参照，机制不采纳原因见上）；docs/extensions.md registerCommand/TurnEndEvent
- 实测前提：pi 1.7.0 turn_end 带 `turnIndex`；ctx.ui.select/confirm 可用（harness-guard ASK 已在用）；本仓库为 git 仓库（B4 满足）

# Constraints

- 快照开销（AC3）：turn_end 同步 snap，≤5s 预算（execFileSync timeout，超时**下轮重试并 status 记 fail-visible**，禁止静默丢快照）；树与上次快照相同 → 零新 ref 零索引追加（AC2 增量）
- 保留（B3）：`refs/harness-checkpoint/*` 每会话目录保留最近 **20** 个（CHECKPOINT_KEEP 可调）；旧 ref `update-ref -d`，revs.tsv 同步截尾
- 恢复安全：`restore` 无 `--yes` 只输出影响面（恢复文件数 / 快照外新建文件清单）不落改动（agent 面先呈报后执行，人工经 /restore 确认弹窗）；恢复范围 = 快照树内文件（内容+删失恢复），**快照后新建文件列出但不删除**（保守裁决，杜绝静默删用户工作）；非 git 仓库明确报错（B4）
- 本地产物不入库：`.harness/checkpoints/` 进 .gitignore；refs 命名空间 `refs/harness-checkpoint/` 不触碰用户分支/tags
- 单源：快照/恢复命令只存在于 scripts/checkpoint.sh，扩展零内联（grep 防线）
- 语言中立 + bash 3.2 兼容（checkpoint.sh 属 scripts/，lang-neutral 闸门适用）

# Acceptance Criteria

1. Given 会话连续多回合修改文件（含新建未跟踪文件与删除文件），When 恢复到第 N 回合，Then 工作区中第 N 回合快照树内的文件内容与该快照一致（新建文件被找回、后续删除的文件被还原），commit 历史与用户分支零变化。
2. Given 某回合结束但工作区较上次快照无变化，Then 不产生新快照对象与索引行（增量）。
3. Given 快照数超过保留上限（20，可配），Then 旧快照 ref 与索引行被清除，剩余 ≤ 上限。
4. Given 请求恢复到不存在的回合，Then 明确报错并列出可用回合，零部分恢复；Given 恢复目标存在，无 --yes，Then 仅呈报影响面（含快照外新建文件清单）不落任何改动。
5. Given 非 git 仓库，Then snap/restore 明确报错退出（不静默假成功）。
6. Given turn_end 触发 snap 失败/超时，Then status 记录 fail-visible（下次 status/list 可见"上次快照失败"），不冒充正常。
7. `/restore` 人工入口：列出回合（编号+时间+摘要）→ 选择 → 确认 → 执行恢复；脚本入口 `checkpoint.sh restore N [--yes]` 等价（B2 双入口）。
8. AC1–6 由 T21 自动回归（含加载真扩展触发 turn_end 的功能探针），红→绿；.gitignore 追加生效（check-ignore 验证）。

# Requirement Quality

- 恢复语义的保守裁决（快照外新建文件只列不删）是需求级安全决策，写入 HC 供否决
- 机制细节（临时索引/refs）为 Context 披露，验收全部走可观察行为（文件内容/git 状态/ref 计数）

# Required Workflow

- propose：继承 ROADMAP 2026-12-03 审批 1（B1–B5 已确认）；本文件 HC 含两处 apply 细化披露
- apply：baseline snap（已做，4961a65）→ T21 红 → checkpoint.sh → 扩展 → 文档 → deliver.sh 一条命令
- 高风险交付：deliver 后 code-reviewer + qa 双独立验证（ROADMAP 对 G3 预定，触及工作区改写=不可逆面）
- archive：审批 2 后一次 commit → 归档

# Human Confirmation（待人工确认）

- [x] 需求我理解为：回合级工作区快照 + /restore/脚本双入口恢复，堵 git checkout 误伤缺口 | 用户回复：确认（ROADMAP HC 第 1 条，2026-12-03）
- [x] B1 粒度=回合结束；B2 双入口 /restore + 脚本；B3 保留 20（可配）；B4 仅 git 仓库；B5 .gitignore 追加授权 | 用户回复：确认（ROADMAP HC 第 4/6 条，B2/B3 按建议值）
- [x] 细化披露 1：恢复范围保守裁决——快照树内文件精确还原；**快照后新建的文件列出但不删除**（防静默毁工作，代价是回退不完全等价于当时状态） | 用户回复：确认（ROADMAP B 组建议值整体批准，本条为细化）
- [x] 细化披露 2：不采纳官方 stash create（不含未跟踪文件），改 commit-tree+refs/harness-checkpoint（GC 安全、全量）；refs 属 .git 本地产物非入库面 | 用户回复：确认（机制属 apply 自由度，披露供否决）
- [x] 细化披露 3（QA+评审双实证后修复，审批 2 知情）：①restore 改**树驱动**（ls-tree 清单），杜绝 `-- .` 按索引解析误删快照后已 staged 新文件的 P0；被 git rm 双删的文件找回时连索引一并登记（语义=恢复到删除前态，属"删失找回"承诺的完整兑现非扩大）；②快照键=脚本自持单调序，pi turnIndex 每 prompt 归零只配当 label（评审 P1-1，"第 N 回合"实指 /restore 列表序号）；③套件开头删除随 cp 入沙箱的真仓快照产物（环境隔离，同 T15 tracked 污染先例） | 用户回复：确认（ROADMAP B 组批准范围内，本条为 QA/评审阻塞项修复的如实回填）

# Verification

- bash tests/harness_test.sh（T21 先红后绿实录；T14–T20 既行零改动全绿）
- bash scripts/deliver.sh → exit 0
- 手工烟测：本仓库真实跑一轮 snap/list（不动工作区）

# Final Response Format

AGENTS.md 四段 + code-reviewer/qa 摘要 + 已知限制 + 建议下一步（ROADMAP 收尾：记忆沉淀 + 总交付报告）。
