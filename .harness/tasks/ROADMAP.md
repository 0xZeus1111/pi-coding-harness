# ROADMAP：开项清单（Open）

> 本文件只放**未完成**任务；完结台账随批归档（上一批 → `archive/2026-12-03-ROADMAP-时序层补强-完成台账.md`）。
> 新一批立项由 propose 任务分解模式（design.md → ROADMAP.md）重新生成，不往本文件回填历史。

# 批次：观测面补强（2026-12-15 立项，MEV「先观测后找根因」方法论移植）

> 方法论来源：知识库 onchain-mev 判据族（观察驱动闭环 / AI 排查视角 / 削峰填谷七步作业程序）。三条移植纪律：
> ① **仪表先行**——归因前先设计「哪个键亮 = 哪个假设成立」再装键（emit 解剖：10 分钟计时证伪直觉归因）；
> ② **恒等式一票否决**——观测键带求和/分桶语义时先验「桶和≡总量」，防跨层双计与漏计（probe lump 教训）；
> ③ **代码绿≠效果成立**——规则类变更（改 prompt/改考卷）验收写成「哪个键呈什么形状」，不看测试清单（AC4 live 形状验收教训）。
>
> 讨论识别的四个缺口 → 四票（审批 1 拍板：原 T-O1 拆为 T-O1a 恒等式键 / T-O1b 拦截账本两票，同属装键设备面）。
> **Wave 纪律**：W1 = T-O1a ∥ T-O1b ∥ T-O3（写集两两不重叠）；W2 = T-O2（消费 T-O1b 落盘的观测账本）。
>
> **Human Confirmation（审批 1 已过，2026-12-15）**
> - [x] 需求理解为：把 onchain-mev「先观测后找根因」判据移植进本 harness，补闸门观测键/可达性审计/规则类验收三块缺口 | 用户回复：按建议（批准整批分解）
> - [x] H-O-A：新观测账本按 append-only 登记治理（属禁区 3 配置面修改） | 用户回复：按建议，采纳 append-only 治理
> - [x] H-O-B：账本写入失败不影响闸门裁决（观测 fail-open / 判定 fail-closed 分离） | 用户回复：按建议
> - [x] T-O2 初版只报告不阻塞，是否升级为闸门待第一批审计报告后再议 | 用户回复：按建议
> - [x] H-O-E：规则类验收判据单源在 task-template，skills/AGENTS.md 只留引用位；不在 deliver 新增机械判定 | 用户回复：按建议
> - [x] 粒度：T-O1 拆为「verify 恒等式键」与「拦截账本」两票 | 用户回复：按建议，拆两票执行
> - [x] 既有两张待立项票（Show HN / 自动 onboarding）保留不动 | 用户回复：按建议

## 已完成（2026-12-15）：T-O1a verify 轮次恒等式键（实跑+复用+跳过 ≡ 矩阵行数）

- **职责**：给 verify 每轮装「拆得干净」的残差键：汇总行报 {实跑, 缓存复用, 聚焦跳过, 矩阵总数}，恒等式不成立该轮判 FAIL（治跨层双计/漏计；probe lump 教训的直接移植）。
- **Scope 边界**：允许改 `scripts/verify.sh`、`tests/`、USAGE/CHANGELOG；不允许改 `scripts/deliver.sh`、`.pi/extensions/`、`.harness/` 配置面六件。
- **Acceptance Criteria**（GWT）：
  - Given 一轮完整 verify When 读汇总输出 Then 含 {实跑数, 复用数, 跳过数, 矩阵总数} 四键且 实跑+复用+跳过 ≡ 总数；不成立（重复计或漏计）该轮退出码非 0 并给 reason code。
  - Given `--test NAME` 聚焦或 `--no-cache` 强制路径 When 汇总 Then 同样过恒等式（豁免项计入跳过桶，不得静默丢行）。
- **关联假设**：恒等式口径 = checks.tsv 矩阵行，required/memory 两段不在内（段序契约单源另在，逐票 propose 时 HC 确认）；H-O-D（新增 T 组→README 两处计数同步）。
- **依赖**：无（W1，与 T-O1b / T-O3 写集不重叠）。

## 已完成（2026-12-15）：T-O1b 闸门拦截账本（谁拦的、拦为什么，事后可重建）

- **职责**：deliver 各闸与 harness-guard deny/ask 命中时落自包含记录 {时间, 门名, reason code, 涉及对象}，可聚合可 join；写失败不影响闸门裁决。
- **Scope 边界**：允许改 `scripts/deliver.sh`、`.pi/extensions/harness-guard.ts`、`.harness/append-only.txt`（登记账本，配置面，已获 HC 点名）、`tests/`、文档；不允许改 `scripts/verify.sh`（T-O1a 写集）、规则判定语义。
- **Acceptance Criteria**（GWT）：
  - Given 任一闸门（HC 机械校验 / 配置面对账 / required / append-only / hygiene / guard deny-ask）阻塞 When 事后回看 Then 存在含 {时间, 门名, reason code, 涉及对象} 的记录，同门不同原因可区分；reason code 为封闭集合。
  - Given 账本路径不可写 When 闸门命中 Then 裁决与无账本时完全一致（观测 fail-open），且有测试钉住两容错方向分离。
  - Given 连续多轮同门拦截 When 读账本 Then 可按门名/码聚合计数（T-O2 审计的消费面）。
- **关联假设**：H-O-A（账本入 append-only，已批）；H-O-B（fail-open，已批）；账本文件格式/路径/轮转策略在逐票 propose 的 Diagnostics 节定。
- **依赖**：无（W1）；T-O2 依赖本票。

## T-O2 规则可达性审计（治死键/摆设规则）

- **职责**：审计面——哪些 forbidden.txt 行、哪些检查项、哪条 HC 规则在观测窗口内零触发、哪些根本「判不了」；把「恒 0 = 无现象」和「恒 0 = 盲区/摆设」区分开（dead-key 审计 + 判据可达性教训的镜像）。
- **Scope 边界**：允许改/新增审计脚本（`scripts/` 语言中立约束照守）、`tests/`、`.harness/checks.tsv`（新增审计行属配置面，走 HC）；不允许自动删除/改写任何规则行——审计只报告，裁决权在人。
- **Acceptance Criteria**（GWT）：
  - Given 观测账本已积累 When 审计运行 Then 输出三桶 {零触发, 有触发, 数据不足不可判}，三桶之和恒等于应审规则条数；数据不足显式进第三桶，禁止读作「全部可达」。
  - Given 一条预防性规则零触发（预期行为）When 报告 Then 呈非阻塞提醒而非 FAIL——初版只报告；「犯两次才上闸」纪律同样适用于审计本身。
- **关联假设**：H-O-C（初版 report-only，是否升级为闸门看第一批审计报告后另议）；已知盲区须留痕：bash 直改属软约束面，guard 账本覆盖不到，审计口径声明只覆盖「有设备的拦截面」。
- **依赖**：T-O1b（消费其账本）。

## T-O3 规则类变更的形状验收判据（改 prompt 也要看实读）

- **职责**：把「代码绿≠效果成立」推广到规则/文档变更——propose 规格中判定为规则类的任务（改 AGENTS.md / skills / checks.tsv / forbidden.txt 等措辞），其验收标准必须含「哪个观测键呈什么形状 + 观察窗口 + 后续触发阈值」一条，否则视为验收缺失。
- **Scope 边界**：允许改 `.harness/tasks/task-template.md`（判据条文单源）、`.pi/skills/propose/SKILL.md`（引用位）、AGENTS.md 单源引用行；不允许在 deliver 新增机械判定——形态判定语义长尾走评审轴（声明覆盖面 ≤ 实现覆盖面，防假绿式过度承诺）。
- **Acceptance Criteria**（GWT）：
  - Given 一个规则类任务的规格 When 起草完成 Then Acceptance Criteria 节含「键 × 形状 × 窗口」三要素条目（纯模板判据，评审轴引用）；纯代码任务不受影响，豁免写法存在且单源。
  - Given 后续任务引用该判据 When 在 skills/AGENTS.md 出现 Then 只有引用位无副本（不变式 5 单源）。
- **关联假设**：H-O-E（判据正文住 task-template，其余两处只写引用位）；本票同时消化讨论中「规则变更无效果观测」缺口，与 T-O1a/T-O1b 互补：O1 供键，O3 要求 AC 引用键。
- **依赖**：无（与 T-O1a/T-O1b 并 wave，写集不重叠）。

## 待立项：Show HN 发布票（前置就绪中，2026-12-11 更新）

- 已完成：CI 假红根因修复（taskid-leak quotePath 跨环境误报，T32 双向钉）；v0.1.4 tag + GitHub Release 已发；npm 0.1.4 已发布（registry 实测 2026-12-11T14:43Z）；示例仓已公开并幂等升级至 0.1.4（新增 hygiene.sh，verify 13 项全绿），本仓 README Roadmap 实例链接已替换；social preview / Show-and-tell 帖（issue #1，待网页转 Discussion 置顶）/ good-first issues #2–#5 / 推广文案包（~/Downloads/pi-harness-promo/）就绪。
- 刷新依赖：已销——示例装的是 v0.1.3，npm 0.1.4 发布后示例已重跑 `npx -y pi-coding-harness .` 幂等升级（2026-12-11）；~~tasklist/deliver/guard 三件同步属既定同步票范畴~~——同步票已由装机标记+升级同步机制落地销账（未改引擎文件自动同步，三件同代由升级单次收敛；存量无标记仓首轮保守采纳、二轮同步）。
- 端到端实证（2026-12-13 已销）：npm 0.2.0 发布后，公开示例仓真实走通两轮升级——首轮 `npx -y pi-coding-harness@latest .` 保守采纳（登记 31 基线不覆盖，用户自改 AGENTS.md 正确并生 AGENTS.harness.md 对照）；首轮产物未提交直接二轮→E_DIRTY_TREE 按设计拦截；提交后二轮同步 31 引擎文件、adopted 清除，git diff 零用户文件被动，开箱 verify 13/0 全绿（示例仓 commit 97e9e30）。
- 观察登记（非缺陷）：装机链路实测零摩擦；消费者侧唯一坎是自己填考卷时用了 `node --test .`（node 24 不接受该形态，属用户手册范畴）。

## 已完成：存量注释流程坐标清理（2026-12-11 落地）

- 代码域约 50 处历史渗漏（评审 P-x/裁决 B/F1/G1/AC 引用/回灌）改写为自包含理由；hygiene.sh `--full` 全域模式 + T31 升级钉——此后任何一行新渗漏注释在套件即红。

## 待立项：会话内自动 onboarding（npm 一行收敛后续，2026-12-11 审批拍板另立一票）

- 目标：`pi install npm:pi-coding-harness` 用户进入未装机构的项目时，扩展（如 harness-status）检测到缺 scripts/.harness 机构，提示用户一行 `npx -y pi-coding-harness .` 完成完整安装。
- 风险层：涉 `.pi/extensions/`（时序强制层，高风险）；检测不得拖慢每轮注入；提示文案需与 HC-GATE 语义一致（预览态禁碰源码闸门文件）。
- 前置契约：本票（npm 入口）发布后，以真实 `pi install npm:` + 新会话验证 bin/入口可用，再拆本票规格。

## 已完成：套件引擎域化（T-UP2，2026-12-13 落地）

- tests/harness_test.sh 移入引擎域：升级随引擎三态同步（存量首轮 .new 迁移，采纳后自动）；起步考卷 harness-test 默认启用（模板格自跳过）；新增 T37，计数 37。背景：示例仓实锤新引擎+旧套件代差（T30~T36 零覆盖 + T9 假红）。发版载体 0.2.1 已发（npm registry + tag v0.2.1 实证）；示例仓迁移实证完成（2026-12-13，示例 24ff7de）：首轮 .new 迁移→采纳→二轮已是最新零改动→考卷 14/0 全绿、热跑 ♻️ 命中。实证拓出两处修正随 0.2.2 载体已发（2026-12-13）：T34 模板资产格漏守卫致消费者假红（已补）；存量考卷启用行需清洗行尾注释否则 cache 静默失效——示例仓已随 0.2.2 自然升级复验（示例 9bf439d）：断点节真实打印、31 文件同步、套件副本==本地（手动代同步等字节）删副本后基线归正、verify 14/0 冷绿→热跑 ♻️ 命中、消费者套件全过（T34 跳格有提示）。

## 已完成：套件升级强制同步与 T17 判定面收口（T-UP3，2026-12-13 落地）

- 接 T-UP2 实锤尾巴：套件落 .new 对照在"改过/无基线"两态每轮需人工采纳（示例仓复验）；消费者仓（如含 Rust 辅助脚本者）被 T17 全量扫 scripts/ 假红拦死收口——套件与考卷 lang-neutral 行的裁决口径（模板纪律不判用户件）本就不一致。方案：suite_sync 单源（静默同步/可见覆盖/未提交跳过三态，不投副本）；T17 有装机标记时只判标记登记的引擎清单。发版载体 0.2.3（npm + tag 待实证）；onchain-mev 示例侧待其自然升级复验（T17 修复在套件本体，随强制同步到位）。

## 待立项：版本落后被动提醒（升级票 HC-6 后续，2026-12-13 登记）

- 目标：消费者 deliver 时提示"已装版本（读 .harness/harness.lock）+ 可重跑安装器升级"，让落后状态不靠用户主动查。
- 边界：scripts/deliver.sh 属引擎域，本票发布后老装机升级即获得；措辞避开 lang-neutral 禁词（不写 npm/npx，写"重跑安装器"）。
- 前置契约：升级票发布并示例仓实证后拆规格。

## 待立项：T-G3F 评审 P3 残余（checkpoint 边角，2026-12-03 记）

- ① ref 存在但对象损坏时，撞号循环判"空号"静默覆盖坏 ref（可用 `cat-file -e` 区分损坏/空号）
- ② 外部手删 ref 不删 sidecar → `tracked.N.lst` 泄漏（量级小）
- ③ 分流循环逐路径子进程 O(n×m)，大仓可集合化（code-judo，性能非正确性）
- ④ 嵌套回退布局（工程目录 ≠ git 根）refs 落外层仓、revs 落工程目录——分离面自愈于撞号避让，待扩展注释披露
- ⑤ 预扫后 UNTR 循环对已存在非冲突路径仍重做 cat-file/ln 一轮（可跳过优化）

**优先级判断**：①②正确性边角（低频高后果），③⑤纯性能，④文档披露——立项时按此分层裁剪。
