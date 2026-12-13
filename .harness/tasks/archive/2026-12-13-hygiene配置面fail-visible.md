# Task

hygiene 配置面错误 fail-visible（0.2.5 载体）：`.harness/hygiene.tsv` 中**用户声明**的域目录不存在、或有效行整行无 TAB 时，hygiene.sh 报错并非零退出——消除"手填配置 typo = 闸门静默失明 → --full 假绿"带内缺陷（0.2.4 发布后消费者侧实锤）。

# Scope

允许修改：
- `scripts/hygiene.sh`（配置校验 + 非法 ERE 措辞统一到 reason code 前缀）
- `scripts/deliver.sh`（hygiene 段区分「配置面错误」与「流程坐标渗漏」两种红的文案，防误导排查方向）
- `tests/harness_test.sh`（新 T 组钉双向行为）
- `.harness/hygiene.tsv` / `tools/install.sh` 起步示例（头注释补一句校验语义）、USAGE.md §6.2 同步
- `CHANGELOG.md`（Unreleased 新节）、README×2 计数同步

不允许修改：
- 回退语义：内置默认域（scripts/ tests/ tools/ .pi/extensions/）**不做**目录存在性检查——消费仓普遍无 tools/，检查即开箱假红
- 增量/未跟踪面/--full/silent 既有口径、PAT 覆写与 first-match-wins 语义

# Context / Inputs

- 复现实锤（2026-12-13 沙箱）：tsv=`src-typo/<TAB><TAB>手滑目录名` → `--full` rc 0 静默；tsv=`src 空格代替TAB说明`（无 TAB）→ rc 0 静默；同夹具含正确 `src/` 行时违例正常拦截
- 同题先例：非法 ERE 已 fail-visible（上一票 P3 修复），本票补齐其余静默形态
- registry 现状：0.2.4 已发布 → 本修复载体 0.2.5

# Constraints

- 报错必须可定位：逐条输出 `{reason code, 行内容/域名, 输入引用(tsv 路径)}`（§5.2 注释原则，无任务编号出域）
- 一次报全所有配置错误（非首错即停），修一处跑一轮是实测成本
- 非 git 仓静默 exit 0 口径不变；tsv 缺失/全注释回退路径不新增任何红
- 对已装 0.2.4 消费仓：行为断点 = 手填过含 typo 的 hygiene.tsv 的仓，升级后 deliver/hygiene 首次运行会红并点名——这是 fail-visible 的设计意图，CHANGELOG 记同步要点

# Acceptance Criteria

1. Given tsv 声明的域目录不存在，When 跑 hygiene.sh（增量或 --full 任一模式），Then 输出含 reason code 与域名、退出码非 0（同题不再静默）
2. Given tsv 有效行整行无 TAB（空格代分列），Then 同样报配置错误并非零退出（防"列错位静默漂移"——首列被当成拼了说明文字的目录名永不命中）
3. Given 多条配置错误并存，Then 一次全部列出
4. Given 回退路径（无 tsv/全注释），Then 行为与 0.2.4 逐字一致，默认域缺 tools/ 等不得报错
5. Given deliver 遇 hygiene 配置错误，Then 文案指向「配置面错误，修 hygiene.tsv」而非误报「新增行携带流程坐标」（排查方向不误导）
6. 既有 41 组测试全过 + 新组双向钉（红=静默形态消除，绿=合法配置零新增红）；doc-test-count 同步

# Diagnostics（诊断面）

- 决策点 1：校验时机=DOM_ROWS 装载后、模式分支前（两模式同源），依据=配置错误与扫描模式无关；版本标识=本 commit SHA
- 决策点 2：错误面选择=仅用户声明行（回退域不检），依据=消费仓开箱假红反例（tools/ 普遍缺失）——对拍点=沙箱缺 tools/ 回退态必须 rc 0
- Reason code：`E_HYGIENE_CONFIG`（封闭集合，与 CONFIG-UNAPPROVED 同族命名；非法 ERE 报错并入该码）
- 复现命令：上述沙箱夹具（新 T 组固化）；确定性=mktemp + git init 无外部输入
- 上线信号：消费仓升级后若曾手填 typo 配置，首次 deliver 红且点名行；无 typo 仓全绿即正常
- 关联键：报错行含 `.harness/hygiene.tsv:` 前缀 + 原始行内容，join 用户修改会话

# Human Confirmation（待人工确认）

- [x] 需求我理解为：hygiene.tsv 声明的目录不存在、或有效行无 TAB 分列时报 E_HYGIENE_CONFIG 并非零退出（默认回退域不检查），deliver 文案区分配置错误与渗漏，载体 0.2.5 | 用户回复：确认后进入 apply（2026-12-13 逐项批量确认，采纳建议值）
- [x] 假设 1：内置回退域不做存在性检查（消费仓普遍无 tools/.pi/extensions，检查即开箱假红）——只判用户显式声明行 | 用户回复：确认后进入 apply（2026-12-13 逐项批量确认，采纳建议值）
- [x] 假设 2：配置错误用专属 reason code `E_HYGIENE_CONFIG` + 退出码 2（区别于违例拦截的 1），deliver 按码分支文案；非法 ERE 报错并入同码 | 用户回复：确认后进入 apply（2026-12-13 逐项批量确认，采纳建议值）
- [x] 假设 3：0.2.5 发布节奏=修复 commit → release commit（切节+版本号）→ tag+push+npm 一次走完（与 0.2.4 同批惯例）；示例/onchain-mev 侧自然升级复验留后 | 用户回复：确认后进入 apply（2026-12-13 逐项批量确认，采纳建议值）

# Verification

- bash scripts/verify.sh 全绿（exit 0）+ bash scripts/deliver.sh 全绿 + baseline check 无新增失败
- 复现夹具改后重跑：两形态均 E_HYGIENE_CONFIG 非零；回退态与 0.2.4 输出 diff 为空

# Final Response Format

按 AGENTS.md 交付格式模板输出 + 已知限制 + 建议下一步。
