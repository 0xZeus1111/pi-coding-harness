# Changelog —— 模板变更记录（append-only，最新在前）

> 用途：记录消费者项目升级模板时**需要知道的行为断点**（判定语义变化 / 新增闸门 / 新增文件），一行一条；过程性改动留在 git log。
> 纪律：新条目追加在上方（按日期倒序），禁止改写/删除历史条目——本文件已入 `.harness/append-only.txt`，deliver 1/6 机械判定。
> 切节纪律（升级断点提示消费本文件编号节）：发布 commit 时 MUST 把对应 `## Unreleased` 条目改切为 `## x.y.z` 编号节（纯插入行不违 append-only）；编号节缺失时安装器升级会提示"区间内无编号节请通读"而非静默空转。

## Unreleased
- 评审遗留 P2/P3 收口：① 既有 settings.json 里 pi-subagents 条目与模板钉版不一致时（含异版自钉、@gotgenes 作用域）装机不再静默跳过，打印 E_PIN_MISMATCH 提示（携带已声明条目与模板钉版，仍尊重自钉不改写、同版重跑零噪声）——堵住模板升钉版后既有消费者永不跟进且无人知晓的版本碎片化；② E_SETTINGS_MALFORMED 处置提示补「需为严格 JSON」，带注释文件的主人能直接照做；③ 模板钉版提取正则收紧为必须带 `@版本`（裸名与 npm:pi-subagents-* 前缀不再误提，误配模板转 E_TEMPLATE_MISSING 可见失败）；④ 本地 wiki 独立验收层旧口径（手动 pi install）更新为自动装事实。另核实：前条「该包要求 Pi ≥1.2.0」属实（pi-subagents README 原文 needs Pi 1.2.0 or newer）。T27 补对应四组断言（异版/作用域提示、同版静默、条目数不变、裸名不误提）。判定面变化：仅新增测试断言，闸门与既有产品行为语义零变化（新增的是一条只读提示）。
- 评审层自动装的配套收口（评审 P1×3 修复）：① 模板 `.pi/settings.json` 纳入版本控制——此前只在工作区，npm 渠道碰巧能发（pack 看工作目录），git 渠道装机必命中 E_TEMPLATE_MISSING，声明式自动装整体失效；② 安装器运行态 ignore 行追加 `.pi/npm/`（T27 断言幂等恰一条），同时停发早先进入发布包的 `.pi/npm/.gitignore` 自忽略 hack——该 hack 的 `!.gitignore` 重纳入行会让消费者 `.pi` 域常脏、跨版本升级被既有 E_DIRTY_TREE 语义误拦；本仓根 `.gitignore` 同步加行，不再依赖未提交的本地产物；③ T27 新增四组装机场景钉住 settings.json 合并语义：fresh 装机模板落位含钉版、既有自定义字段保留且钉版合入、已声明同名作用域（@gotgenes/pi-subagents）文件字节不变、非法 JSON 不改写且点名 E_SETTINGS_MALFORMED 后装机继续（此前合并逻辑四种行为零回归断言，而它直接改写用户域配置文件）。搭车：install.sh 注释错字「兑底」→「兜底」。判定面变化：仅新增测试断言，闸门与产品行为零变化。
- 删除 `arch-no-claude-residue` 闸门（checks.tsv 13→12 行，全量 verify 30→29 项，`docs/deliver-design.md` 钉数同步；用户裁决整行删除，HC 证据见 current.md）：上条「信任项目后自动安装评审层依赖」意味着 pi 必然把第三方包装入目标仓 `.pi/npm/`，而 vendor 包自带文档必然含模型名（实测 pi-subagents 的 CHANGELOG 多处出现 Claude）——该闸门全目录递归 grep `.pi/` 且不区分自写内容与第三方产物，在每个消费者仓结构性假红：评审层装得越成功，闸门越红。曾评估给 grep 加 `--exclude-dir=npm` 的收窄方案，用户裁决为规则整体不必要。消费者升级无感：未改过的 checks.tsv 随引擎同步自动失去该行，改过的按既有对照副本语义人工合并。其余判定逻辑零变化。
- 评审层依赖从手动装改为声明式自动装（消费者可见断点）：新增模板 `.pi/settings.json`（声明 `npm:pi-subagents@0.91.0`，钉版；该包要求 Pi ≥1.2.0，本仓前置 pi ≥1.5.2 已覆盖）——首次信任项目后 pi 自动安装 qa/code-reviewer 运行所依赖的 subagent 扩展，不再需要 `pi install npm:pi-subagents`。目标仓已有自己的 .pi/settings.json 时安装器幂等合入 packages 声明（保留其余字段；packages 里已有任意 pi-subagents 条目含 @gotgenes 作用域则视为已声明不重复追加；解析失败不改写只点名 E_SETTINGS_MALFORMED）。文档四处口径同步（README 中英/USAGE/harness-design）。注意：装机会对目标 `.pi` 域新增一次文件写入，需随装机标记一并 commit，否则下次升级按既有语义 E_DIRTY_TREE 中止；评审层仍非硬依赖，装不上时退化 skill 自审的诚实披露保留。
- 新增 `shellcheck` 配置闸门（checks.tsv 12→13 行，全量 verify 29→30 项，`docs/deliver-design.md` 钉数同步）：判据取 warning 及以上；未安装 shellcheck = 点名判红（fail-visible，不静默豁免）。warning+ 命中 18 处全部清零：8 处 `cd` 缺 `|| exit`；deliver.sh 一条失效指令注释（directive 后同行自由文本触发 SC1125，改为说明与 directive 分行，此坑同型于本次新写的三处豁免注释）；SC2034/SC2053 两处误报改带因豁免（memory.tsv schema 占位列；diag.tsv glob 列右侧加引号会破坏表语义）。验收套件两处语义修正：A0 的 gate-log 目标字段样例未加引号被 IFS 拆成三参，「字段含 TAB/换行被清洗」路径从未被真实执行（断言恰而测试面错位，壳内假绿形态），加引号后断言不变语义还原；T21 场景 C1TREE 赋值后从未消费（set -eu 下失败会无名牌退出），补真实断言。信息层（SC2015/SC2016/SC2086/SC2094/SC2295）未入本期判据，逐项归因留待后续票。另：README 中英新增 Tested-on 声明（CI ubuntu-latest 全量 / macOS 本地日常 / Windows 未测列已知缺口）与「和沙箱/隔离/内置 hooks 的差别」对比节；`.harness/build-step.sh` 首行补 `# shellcheck shell=bash` 指令（纯注释，启用条件「任何非注释行」零变化，消费者升级无感）。判定面零变化。
- shellcheck 0.12.0 复验补修（评审轮发现，HC 经用户确认「1、2 都确认」2026-12-24）：上条「18 处清零」口径为 0.10.0 warning 级计数（另有 error 级 4 处同轮清零）；0.12 新增命中 SC2336（`cp -r` 行为 implementation-defined）三处——tools/record-demo.sh 两处、tests/harness_test.sh 布景一处，统一改 `cp -R`（等价递归复制，行为零变化）；checks.tsv 注释钉基准版本（0.12.0 判绿为准，滚代后 --no-cache 强制跑一次）。另修 README 中英「拦截账本与验证矩阵当场对账」失实句为代码真实语义（申报与证据对账、账本供事后审计）。判定面零变化。

## 0.2.18 - 2026-12-23
- 版本 0.2.17 → **0.2.18**：对外文档整体重写——README（中英）以文章体重写（事故开头→四件外移→任务流程→可信→边界→安装），docs/ 11 篇设计文档按同一口径重写（只动措辞层：压缩句改完整因果句、装饰性破折号清理、加粗轰炸清理），README 正文引用补超链接。判定逻辑、脚本、验收套件零变化（60 组不变）。消费者同步要点：`docs/harness-design.md`、`USAGE.md` 属装机同步文件——未定制过的仓升级自动到达新版，定制过的保留己版、新版落对照副本自行合并；其余 docs 为模板仓参考面，不下发；无判定面断点。

## 0.2.17 - 2026-12-22
- 版本 0.2.16 → **0.2.17**：审批链完整性下沉两道——deliver 覆盖归档对账（E_OVERWRITE_UNARCHIVED）+ Settled 决策回复证据判定（E_SETTLED_NOREPLY，tasklist/deliver/harness-guard 同源），验收套件 58→60。以下为明细条目（原 Unreleased 整段切节，逐条保留）。另：本轮评审修复反置节序误分类（Settled 节写在 HC 节之前时 HC 勾选被错计为 settled）与无 `# Task` 标题的覆盖旁路。
- 审批链完整性下沉两道（驱动：skills 跳步防治审计轮——skill 文本层「绝不静默覆盖」与「Settled 须有拍板痕迹」两条规则获得机械判定）：① deliver 1/6 新增覆盖归档对账——HEAD 的 current.md 有未勾项、任务描述行被替换或缺失、本批 `.harness/tasks/archive/` 零新增 → E_OVERWRITE_UNARCHIVED 阻塞（git 面判定不用 mtime；同任务续作/已完结豁免，拦无意非安全边界口径同 confgate）；② `tasklist.sh --audit` 新增 settled 计数 + deliver/harness-guard 消费 E_SETTLED_NOREPLY——Settled Decisions 节条目无「用户回复：」证据即拦（默认展示模式 pending 不变，T18 契约零破坏）。验收套件 +2 组（58→60，T59/T60）。消费者同步要点：老仓 current.md 无 Settled 节零影响；有该节且条目无证据的仓升级后交付会被拦（降为显式假设或补拍板痕迹即过）；伪造批准记录的覆盖形态现需真实归档痕迹，propose 流程 0 从软约束变硬闸。

## 0.2.16 - 2026-12-22
- 版本 0.2.15 → **0.2.16**：guard 拦截矩阵形态扩展（回滚类命令入 ASK 确认面、force-with-lease 摘出 DENY、forbidden.txt 坏行隔离、拦截链未锚定显式告警）+ CI 断链检查误报修复。以下为明细条目（原 Unreleased 整段切节，逐条保留）。另：本次发布一并补齐 0.2.11–0.2.15 断链标签（此前 release commit 未打标或未推送，按 tag 解析 @latest 的消费者此前实际取到 v0.2.10）。
- guard 拦截矩阵形态扩展（消费者可见行为断点，驱动：本轮拦截设计评审——文字声称与工件覆盖失配）：ASK 确认面新增 `git restore` / `git checkout -- <path>` / `git checkout .` / `git clean -f*`（回滚类命令人工批准后可执行，无确认环境 fail-closed；AGENTS.md 禁区 1 同步改为逐形态落位标注，不再声称未覆盖形态有拦截）；DENY 的 `git push --force` 不再误伤 `--force-with-lease`（降 ASK）；forbidden.txt 单行非法正则逐行隔离不再连坐整层静默失效，坏行由状态块呈报（E_GUARD_FORBIDDEN_BADLINE）；工作目录不含 .harness/ 时状态块告警拦截链未锚定（E_GUARD_ROOT_UNANCHORED，原先静默失效）。验收套件 +3 组（55→58）。消费者同步要点：日常依赖 force-with-lease 推送的仓需多按一次批准；回滚教学命令同样会弹确认；自定义禁区行含未转义正则元字符会收到告警而非静默失效。
- CI 断链检查误报修复（`arch-doc-refs-exist`，驱动：Actions run 50486635310 全新 clone 下报「断链: .harness/gate-log.tsv」exit 1，而本机文件存在导致本地 verify 恒绿——本地/CI 环境差异实锤第二次，前例为 core.quotePath）：`.harness/gate-log.tsv` 是闸门拦截账本，按设计 gitignored 不入库（0.2.10 引入，测试侧 tests/harness_test.sh 早已按「与 verify-cache 同豁免口径」处理，本行豁免清单漏更）。修法为窄豁免：case 清单加精确文件名，非通配、非规则替换——文档笔误引用不存在路径仍会被本检查抓出（豁免窄度已探针验证）。消费者同步要点：模板自用面——消费者装机得到的 checks.tsv 只含 harness-test 行，本行不下发，无同步义务。

## 0.2.15 - 2026-12-19
- 版本 0.2.14 → **0.2.15**：settle 快档分档（回合结束自动校验实测 ~100s→秒级）+ 编号泄漏防线前移（taskid-leak --file + diag.tsv 接线）+ 窄重跑通道（verify --test guardrail: 单跑）+ USAGE 手册收敛直达核心版（300→104 行→并入后约 90 行级）。以下为明细条目（原 Unreleased 整段切节，逐条保留）。
- settle 快档（新增 1 组验收测试,套件 54→55):`scripts/verify.sh` 增 `--fast`--跳过 `checks.tsv` 第五列声明 `slow` 的检查项并在汇总点名(对账恒等式仍成立,非法档位值 E_TIER_DECL_INVALID 判红);`harness-stop` 回合结束校验改用快档;`scripts/verify-cache.sh` 格式升 v3(新增 tier 键:快档绿只短路快档重验,全量要求 match 第二参数 full 机械拦截,存量 v2 缺 tier 行视为 full);驱动:连续文档轮次每 settle 被迫重跑分钟级套件(实测 ~100s,用户反馈"每次交互结束都卡"),改后 settle 实测 ~1.6s。连带修正引擎解析 bug:`IFS=$'\t' read` 会折叠连续 TAB(带空占位列的行串位,第五列因此不可用),矩阵行改用保空字段位解析。消费者同步要点:1 未声明 slow 的仓行为零变化(快档=全量逐字节一致);声明方法是在 checks.tsv 第五列填 slow;2 verify-cache 旧格式存量首遇新格式作废重跑一次(既有升级语义);3 deliver/无参 verify 永远全量,本档不改收口口径。
- 手册精简（覆盖上一条“方案A合并”的结构裁决:读者反馈合并版仍嫌啰嗦,直达核心版为准):USAGE.md 重写为五层教程+完整时间线+边界说明(约120 行)--旧安装详解/对话走查实录/排障表/深度定制/验收清单不再单列成册:安装归 README,排障归闸门自身输出(reason code+处置建议),定制归各配置文件头注释与 docs/*-design.md,走查实例归 README 首页终端实录。README×2 的 USAGE 指引措辞同步;与 checks.tsv 注释/设计文档的三处重复随内容单源化一并消除。消费者同步要点:USAGE.md 仅目标仓缺失时安装(既有行为),已装仓不受影响;引用旧节号的外部笔记自行对换,载体收敛、规则未变。
- 防线前移 + 窄重跑通道（两件，新增 2 组验收测试）：① `scripts/taskid-leak.sh` 新增 `--file PATH` 单文件模式（判定/排除域/豁免表/静默口径与全量同源，路径不存在报 E_TASKID_FILE_NOT_FOUND 显式失败），模板 `.harness/diag.tsv` 登记 `*.md → scripts/taskid-leak.sh --file`：任务编号写进 Markdown 在编辑落盘后当场报告，不等收口全量才红；驱动：本仓实锤——编号泄漏写入时无提示，收口才发现后回头定位 3 处改。② `scripts/verify.sh --test guardrail:<编号>` 支持单跑踩坑记忆闸门（此前聚焦模式整段跳过该段，报"checks.tsv 无匹配"误导向，窄重跑通道对这类失败项不通）；不带前缀的矩阵名旧语义零变化。消费者同步要点：两件均装机自动到达（diag.tsv 属装机下发表，未定制过的仓升级后生效；定制过的落对照副本自行合并）；taskid-leak.sh 文件位 644→755（diag 表行直接调用需可执行位）；无判定面收紧——新接线只是把既有全量规则提前报告，收口语义不变。
- 手册结构重构：USAGE.md 重写为「大型项目五层交付教程（含真实对话走查）+ 日常速查」两部分——教程先行讲每层防什么坑、你的动作、当场自测方法；原走查/排障/定制/验收内容保留，节号后移（旧 §2 走查→新 §2–§3，旧 §6 定制→新 §7，旧 §7 验收→新 §8；README 重录 demo 引用同步）。消费者同步要点：文件名不变、分发面与闸门扫描面不变；USAGE.md 仅在目标仓缺失时安装（既有行为），定制过手册的仓自行决定是否合并新版教程部分。

## 0.2.14 - 2026-12-18
- 版本 0.2.13 → **0.2.14**。0.2.13 三问判据去会话绰号（"案卷/哨兵"→实名"下述六要素 / 上线信号（可查询计数）"）——驱动：用户评审原话"这个模型能理解吗，什么六要素之类的"，绰号对外来提案人零上下文不可解；判据语义逐字不变（纯措辞票）。概念层绰号保留在 .wiki/diagnostics.md §4.4（该处有定义）。消费者同步要点：模板装机自动到达，无其余断点。

## 0.2.13 - 2026-12-18
- 版本 0.2.12 → **0.2.13**。**Diagnostics 软判据升级为三问分流**：每条拟新增观测动笔前先答——能重建决策→六要素；只能报异常说不出原因→上线信号；都不沾→留给 log 兜底或不加（无人认领的观测=噪音）；并加边界声明——诊断面只覆盖有决策发生的点，无决策故障路径（依赖挂/空输入）由 log 兜底、复现命令仍须填节。驱动：diagnostics-demo-v2 会话四轮 log/diag/dashboard 分工讨论定稿（用户指出该判断只存在于会话记忆，应进 propose 单源）。消费者同步要点：① 纯规则文档面——三问仍属软判据，deliver 存在性口径不变，无闸门/脚本/考卷变化；② task-template 装机下发自动到达；③ 已按旧软判据写的历史规格无需回填。

## 0.2.12 - 2026-12-18
- 版本 0.2.11 → **0.2.12**：**Reason 注册表条目最小契约入模板单源**：task-template Diagnostics 节 Reason code 行扩写——每码四槽（码名/一句语义/产生处锚[格式项目自定但必须机械可验]/处置动作）+ 执法要求（注册 code 的项目必须同批在 checks.tsv 注册对账：裸码即红、死锚即红——锚点文件/符号 grep 不到即红）。驱动：两仓实现分叉实锤（onchain-mev ReasonDef 四槽 vs diagnostics-demo-v2 两槽）且 onchain-mev 的 site 锚无执法（改名即死锚无人知）——harness 只钉语义角色与可执法性，不钉 struct 形状。消费者同步要点：① 纯规则文档面——无闸门逻辑/脚本/考卷变化；② task-template 属装机下发文件，未定制过的仓升级自动到达；定制过 AGENTS/template 的仓按既有机制落 *.harness.md 待人工合并；③ 已建 reason 注册表的仓：对照四槽自查缺槽（尤其产生处锚），补锚后在 checks 矩阵加"裸码+死锚"对账行即完成采纳，无强制时限。

## 0.2.11 - 2026-12-17
- 版本 0.2.10 → **0.2.11**：发布面 = 下条（大白话门禁引用位加固，纯规则文档）。消费者同步要点：AGENTS.md 属装机下发文件——未改过的仓升级自动到达；本地定制过的仓装机时模板落 AGENTS.harness.md 待人工合并（既有行为不变，自行决定采纳与否）；无闸门逻辑/脚本/考卷变化，无其余断点。
- **大白话门禁引用位加固（AGENTS.md 输出卫生节）**：引用位删除判据摘要，改为硬动作——含建议或结论的对话回复发出前、文档成稿交稿前，必须 read `.pi/skills/tech-plain-output/SKILL.md` 全文并逐项过其「三查」，凭 AGENTS.md 记忆作答 = 未执行。驱动：本仓实测——agent 凭旧引用位里的三判据摘要跳过读全文直接输出，自造词未注释被用户打回；摘要本身成了免读幌子，删除后执行与否变成可检查的二值（读过或没读过）。判据单源仍在该 skill，本票只改引用位的声明方式。属模板自用面规则文字，无消费者同步义务。

## 0.2.10 - 2026-12-17
- 版本 0.2.9 → **0.2.10**：发布面 = 下四条（verify 矩阵对账恒等式硬判 + 闸门拦截账本 + 大白话门禁 skill 两票）。消费者同步要点：① 套件计数 50→52（T51/T52，引擎件随升级自动到达，无考卷改动义务）；② deliver/guard 拦截事件起向 `.harness/gate-log.tsv` 追加六列本地遥测——首装自动补 .gitignore 行，不入库，轮转封顶默认 1000 行（GATE_LOG_MAX 可调）；③ verify 尾行新增「总 N = 实跑+复用+跳过」对账，不成立当轮 FAIL 报 E_VERIFY_IDENTITY_SUM（cache 行有 scope 的仓若删声明目录会在此显形，属 fail-visible 设计）；④ tech-plain-output 属模板仓输出措辞门禁，对输出风格有既有约定的仓可 adopt 后自改。README/USAGE 书籍链接与 .gitignore 补充属对外面。无其余断点。
- **tech-plain-output 适用范围扩至文档成稿**（接同批入库条目）：对话回复之外，本仓产出供人阅读的全部文档文字（规格/ROADMAP/评审报告/CHANGELOG 条目）交稿前同样过三查；措辞层与结构契约（六段式/GWT，归各自 skill 与 task-template）两轨并行。引用位落 propose / code-review-expert / fix-bug / implement-feature / plan-execute 的输出步骤与 AGENTS.md 输出卫生节（均只引用不复述）。
- **技术建议大白话门禁入库（新增 skill .pi/skills/tech-plain-output/）**：对话回复与交付说明的输出判据单源在该 skill（首句结论/黑话首现即注/转述测试；读者口径=开发者常识+本仓具体——通用编程词零注释、自造词首现必须带人话注）；AGENTS.md 输出卫生节只留引用位。本 skill 只管对话回复与交付说明文字，长稿写作工序不在其范围。消费者同步要点：无考卷改动义务；对输出风格有既有约定的仓可 adopt 后自改。
- **闸门拦截账本（新增引擎件 scripts/gate-log.sh）**：deliver 各阻塞出口与 harness-guard deny/ask/HC-GATE 命中时，向 `.harness/gate-log.tsv` 追加六列记录（时间/来源/门名/reason code/对象/结果，格式单源脚本头注）。只记拦截不记 PASS；写失败全链路无感（观测 fail-open）。账本定位=本地遥测：不入库（首装自动补 .gitignore 行），行数封顶轮转默认 1000（GATE_LOG_MAX 可调，旧事件被新事件顶出是设计行为）。消费者同步要点：拦截链路自证键上线，聚合读法 `cut -f3,4 .harness/gate-log.tsv | sort | uniq -c`；无考卷改动义务。套件新增 T52，计数 51→52。
- **verify 矩阵对账恒等式键（新汇总行 + 新 reason code）**：每轮尾行报「总 N = 实跑 a + 复用 b + 跳过 c」（域=checks.tsv 矩阵行，required/memory 不在内）；不成立（跨层双计/漏计）当轮 FAIL：非 state 路径退出码非 0 报 E_VERIFY_IDENTITY_SUM，--state 路径守恒 exit 0 旧契约但落 verify-identity FAIL 行，由 deliver 的 FAIL 行判定机械阻塞（baseline 侧报当前失败项不硬拦，硬拦面=deliver）。PASS 侧 stdout 仅增尾行、state 零新增行；--quiet 只透退出码不变。动机：移植 onchain-mev probe lump 教训——计数说谎时全绿证据链静默作废。套件新增 T51，计数 50→51。

## 0.2.9 - 2026-12-14
- 版本 0.2.8 → **0.2.9**：发布面 = 下条（验收套件消费者形态假红修复，单文件引擎件）。消费者同步要点：套件属强制同步引擎件（suite_sync）随升级自动到达，无需人工；自配 hygiene.tsv 声明域的仓升级后套件不再沙箱缺目录报红；无其余断点。
- **套件沙箱与消费仓声明域对齐（两形态假红修复）**：消费者仓实锤驱动——① `release_gate_configs` 的 git rm 行补 `|| true`：沙箱 git init 在 T5，首调用若先于 init（或非仓环境），git rm fatal=128 在 set -eu 下静默杀整套件（T1 段首输出后无声死亡，比显式红更隐蔽；函数语义本就是无匹配即 no-op，失败面由后续断言暴露）；② 沙箱预建目录从硬编码四域清单改为按 ROOT `.harness/hygiene.tsv` 声明域动态对账（`*`/`#`/空行跳过，`./` 归一，仅建 ROOT 实际存在者——保留 T42 缺目录 fail-visible，不把消费仓 typo 声明调瞎）：消费仓声明 src/、config/ 等自有域时旧清单缺建，T8+ deliver 的 hygiene 闸门必吃 E_HYGIENE_CONFIG 假红。模板仓与消费仓双形态套件实测 exit 0；本仓 memory 票 M014（自用面不下发）。

## 0.2.8 - 2026-12-13
- 版本 0.2.7 → **0.2.8**：发布面 = 下三条（套件嵌套自递归修复 + 输入面作用域缓存 + 画廊预览/禁区补充属过桥面）。消费者同步要点：① 起步卷 harness-test 行新带第四列 scope（新装生效；存量自填考卷保持三字段旧语义可直接用，要收口提速自行补声明域——套件冷跑实测 101s→56s→域外命中 0s）；② 带 scope 的仓：声明的目录被删/改名后 verify 会红报 E_SCOPE_PATHS_INVALID，同步改考卷行即可（有意 fail-visible）；③ 套件新增组级过滤 HARNESS_TEST_GROUPS（手动聚焦重跑指定组）与 T48–T50，计数 47→50；本仓 guardrail M005/M013 属模板自用 memory 面，不随装机下发。无其余断点。

- **verify 缓存键按输入面作用域失效（checks.tsv 第四列 scope）**：cache 行可选声明真实输入面（空格分隔路径，尾 /=目录）：域外改动/域外提交不再误伤重跑（模板仓实测：纯文档批次 harness-test 冷跑 56s → 命中 0s）；键含域内树哈希（F1 防提交绕过职责由域内树承接，不再靠全局 HEAD 号）；目录声明不存在=fatal `E_SCOPE_PATHS_INVALID`（考卷写错必须暴露）；文件条目不校验存在性（删可选输入=自然换键）。旧行零改动保持全局指纹语义；新装消费者起步卷 harness-test 行默认带 scope（嫌长/删目录后可整段删第四列退回旧语义）。本仓 guardrail M005 行为场景（实测 4s，违背毫秒级纪律）下沉套件承接位，memory.tsv 只留存在性断言——暖路径 deliver 再降约 4s。新增 T49/T50，计数 48→50。
- **套件组级过滤 `HARNESS_TEST_GROUPS`（冷跑提速）**：装机探针在消费者仓形态重跑套件改为只执行扫描域自洽组集（不再嵌套全量自递归，套件冷跑实测 101s→52s）；机制钉：子集执行/整号匹配/零命中 fatal/退出码传播，未置变量时全量串行原语义不变——消费者侧无判定行为变化，仅升级后套件墙钟缩短。新增 T48，计数 47→48。

## 0.2.7 - 2026-12-13
- 版本 0.2.6 → **0.2.7**：发布面 = 下条（hygiene 仓根顶层域 +「验收」形态收编 + 分发件剥域）。消费者同步要点：未填/全注释 tsv 的仓，升级后行为变化=内置词表新增「验收 XY<数字>」拦截一处，存量领域用法自查一次；域行启用属本仓配置不外灌（首装/重跑均剥），无其余断点。原预留 0.2.7 的回路层（写入时预检/后置对账/逃生阀/语义 judge 开关）顺延至 0.2.8 另票。

- **hygiene 仓根顶层域与「验收」决策号形态收编**：① 内置/星号词表同步新增 `验收 [A-Z]{1,2}[0-9]` 形（对外文档示例话术渗漏实锤驱动，同形态第三次上闸）——无 tsv 装机亦继承，属有意收紧，存量若有「验收 XY数字」字样领域用法需自查；② hygiene.tsv 域行新增仓根顶层文件语义：目录写 `.` 或 `./` = 只扫仓库根直接文件（非递归，`--full` 同义；普通目录前缀匹不到仓根路径故单列语义），模板仓自身已启用（USAGE/README/AGENTS 类对外文档渗漏面）——消费仓 opt-in，内置回退域集不含仓根、零行为变化；首装分发件剥除模板自用域行（只透传注释/星号行）。消费者动作两项：已自配星号行的仓，引擎侧新收编形态不会自动到达（覆写语义），同步词表需自行加进本仓星号行；旧版单独成行的 `./` 曾是死域，本版起按仓根顶层域解释。新增 T47，计数 46→47。

## 0.2.6 - 2026-12-13
- 版本 0.2.5 → **0.2.6**（npm 0.2.5 未发即跳版，registry 0.2.4 → 0.2.6 一次覆盖两票发布面；tag v0.2.5 保留可追溯）：发布面 = 下两条（词表下放星号行 + 短编号降级/套件自排除）。消费者同步要点：升级后未启用星号行/未填 tsv 的仓，行为变化=内置词表收编一处（「规格 XY1」类字样可能新增拦截，自查一次）；有 r1/t0 类数学记号被闸门误报的仓本版本起直接消失，无需加 allow（已加的旧过渡 allow 行可撤）；套件拼接形夹具不再在消费仓报红。回路层（写入时预检/后置对账/逃生阀/语义 judge 开关）属 0.2.7 另票，本批未含。

- **hygiene 词表下放配置面：星号(*)默认词表行**：`.harness/hygiene.tsv` 新增 `*` 特殊行（非域，不参与目录匹配）——词表继承链变为 域行 PAT > `*` 行 > 引擎内置；模板仓自身启用 `*` 行（与内置同源，套件单源对账钉防漂移），此后本仓加话术形态=改配置走 HC、零发版。行为断点：内置默认词表收编——无 tsv 装机与 tsv 空 PAT 域行（且无星号行）均继承新词表 `规格 [A-Z]{1,2}[0-9]`（双字母 AC 前缀/非 ADHC 类决策号从旧单字母位缝里漏出，消费者侧实锤）——属有意收紧，存量若有「规格 XY1」字样领域用法需自查；星号行非法 ERE 同受 E_HYGIENE_CONFIG 校验；无域行时回退域亦继承 `*` 词表。
- **taskid-leak 短编号降级与引擎套件自排除**：归一化 core ≤2 字符的在册编号（R1/T0 类）只按大写注册形精判——小写短形与数学/协议记号（r0/r1/t0、Uniswap V4 解构等）词法上不可区分（消费仓 ~26 处误报实锤）；多字符编号（XR7/T-UP1 类）小写 core 形不回归；短编号 snake/文件名残留由 §5.3 人工判据兜底（声明面同步收窄）。`tests/harness_test.sh` 进扫描排除清单（拼接形夹具属不可改的引擎自测资产，套件强制同步消费者无从改名，旧形在消费仓永红阻断收口）——排除面精确到单文件，同形他文件照常拦。新增 T43–T46，计数 42→46。
- 修复面：hygiene SELF 自排除从仅 untracked 面延伸到 tracked diff 面（改词表行自噬，实施本票时套件当场拓出）。

## 0.2.5 - 2026-12-13
- 版本 0.2.4 → **0.2.5**：发布面 = 下条（hygiene 配置面 fail-visible）。消费者同步要点：本票仅动 scripts/hygiene.sh + scripts/deliver.sh（均在装机标记引擎清单，随升级自动同步）；未手填过 hygiene.tsv 的仓零感知（回退域不新增任何校验红）；手填过含 typo 配置的仓升级后首次收口会红并报 E_HYGIENE_CONFIG 点名配置行——按报出项修声明即可，属设计意图非回归。
- **hygiene 配置面错误 fail-visible（E_HYGIENE_CONFIG）**：`.harness/hygiene.tsv` 声明的目录不存在、有效行整行无 TAB 分列、PAT 非法 ERE——三类配置错误现在一次报全并非零退出（退出码 2，deliver 按码分支专属文案，不再误标为流程坐标渗漏）——消除「手填配置 typo → 扫描域静默零命中 → --full 恒绿」的假绿带（消费者侧手填实锤）。内置回退域不做目录存在性检查（消费仓普遍缺 tools/.pi 子项，检查即开箱假红）。行为断点：已手填含 typo 配置的仓升级后首次 hygiene/deliver 会红并点名配置行——这是设计意图，按报出项修声明即可。新增 T42，计数 41→42。

## 0.2.4 - 2026-12-13
- 版本 0.2.3 → **0.2.4**：发布面 = 下条（hygiene 扫描域配置面化）。消费者同步要点：未启用 hygiene.tsv 前行为与旧版逐字一致（回退路径对拍实证）；目录结构与模板不同或需按域剔除误触词时写 .harness/hygiene.tsv 即可，改该文件同其余五件需过 HC 确认（confgate 六件）；存量装机重跑安装器会补落全注释示例文件（零行为变化）；新增 T38–T41，套件计数 41。
- **hygiene 扫描域配置面化（`.harness/hygiene.tsv`）**：注释卫生闸的扫描域与词表从脚本硬编码改为配置声明——每行 `目录<TAB>PAT(ERE，空=引擎默认词表)<TAB>说明`，行首 # 与空行忽略，文件命中多行取行序第一个匹配行；PAT 非空=按域完全覆写（消费仓可把领域义误触词从本域词表剔除，替代逐行 hygiene-ignore）；**文件缺失或无有效域行时回退内置默认域（scripts/ tests/ tools/ .pi/extensions/），已装机仓零破坏**；增量/未跟踪面/--full/silent 口径不变，仅扫描域来源替换。配置面同步扩为六件（confgate 对账 hygiene.tsv，AGENTS.md 禁区 3 同步）；新装分发全注释起步示例（首装有则不动，升级不覆盖用户版）。消费者同步要点：未启用该文件前行为与旧版逐字一致；目录结构与模板不同时在 hygiene.tsv 登记即可，不必改引擎脚本。新增 T38–T41，计数 37→41。

## 0.2.3 - 2026-12-13
- 版本 0.2.2 → **0.2.3**：发布面 = 下两条（套件升级强制同步 + T17 判定面收到引擎件）。消费者同步要点：升级不再产生 tests 套件对照副本，历史上按旧文档裁剪过套件的仓本版本起直接盖回引擎轨道（定制请移 tests/ 另文件），本地未提交改动不会被销毁（跳过+提示）；scripts/ 放自有语言脚本不再被套件假红拦死；套件内容变更后首次收口 verify 冷跑属预期。
- **验收套件升级强制同步（零人工）**：消费者升级时 `tests/harness_test.sh` 不再因"改过/无基线"两态落 `.harness/merge/tests/harness_test.sh.new` 对照副本，一律随引擎强制覆盖；本地版与上轮基线不一致时输出可见提示行，可证明未改者静默同步；未提交改动永不销毁——跨版本形态由 E_DIRTY_TREE 中止，同版缺条目形态按该文件收窄脏判跳过覆盖并提示；旧版依赖消费者自身 git 历史找回（经人工裁决不留 .local 副本）；同版本重跑遇旧标记缺该条目也直接强制同步补登，不再每轮投递副本。其余引擎文件（scripts/.pi/USAGE 等）维持三态对照语义不变。背景：套件即引擎验收件（项目自有测试约定 tests/ 另文件，模板专属格已自跳过），消费者无正当改动面；旧机制实测每轮需人工采纳（示例仓复验实锤）。
- **套件语言中立判定面收到引擎文件**：套件 T17 语言专属命令检查（cargo/npm/npx/pytest/go test/mvn/gradle）在消费者仓不再全量扫 `scripts/*.sh`——有装机标记时只判标记登记的引擎脚本清单，无标记（模板仓）仍判全量。语言中立是引擎件纪律非目录纪律：消费者在 scripts/ 放自有语言脚本属正当（该仓 lang-neutral 考卷行取舍归用户），此前 glob 全扫必假红且中断后续全部用例（消费者仓实锤）。

## 0.2.2 - 2026-12-13
- 版本 0.2.1 → **0.2.2**：发布面 = 下条（T34 守卫 + 考卷清洗措辞）。消费者同步要点：套件启用后曾因规约接线格假红的，升级即修复；考卷启用行已是三字段的无需动作；套件内容变更后首次收口 verify 冷跑属预期（指纹变化，cache 自然失效一轮）。
- **T34 规约接线格补模板仓自跳过守卫（发布后示例仓实证抓出）**：示例启用 harness-test 后 T34 假红——该组断言模板自有文档形态（architecture §5.4/AGENTS 索引/清单对账），消费者规约属用户域旧版本必红；套件引擎域化后"模板资产格必须自跳过"契约的漏网者，已补 is_template_repo 守卫（主仓钉不变，消费者跳格有提示不静默）。同时修正同步措辞：存量考卷启用 harness-test 时，旧注释行尾带说明文本——直接去注释会使 mode 被污染、cache 静默失效，需清洗为「名称TAB命令TABmode」三字段（示例仓已按此清洗）。

## 0.2.1 - 2026-12-13
- 版本 0.2.0 → **0.2.1**：发布面 = 验收套件引擎域化（本节唯一条目+其评审回修面）。消费者同步要点：升级首轮将收到套件迁移对照副本说明（旧标记无 tests 条目），**采纳副本**后回到自动轨道；新装的起步考卷 harness-test 默认启用（存量考卷属用户域，自行删注释启用）；套件定制请写 tests/ 下其他文件。
- **验收套件移入引擎域（消除升级后"新引擎+旧套件"代差）**：`tests/harness_test.sh` 从用户域改为随引擎三态同步——升级时未改套件自动同步新版，无基线/改过的落 `.harness/merge/tests/harness_test.sh.new` 对照并输出迁移说明（存量装机首轮必收一次：旧装机标记无 tests 条目，保守不覆盖；采纳副本后下轮起自动，仅删副本不采纳则每轮持续提示）；tests/ 其余文件仍用户域永不被动。背景实锤：示例仓 0.2.0 引擎配 0.1.4 旧套件，新机制零覆盖且旧格对 verify-cache v2 假红；套件模板专属格自跳过使"必须裁剪才能用"的前提不再成立。同步面：新装起步考卷 harness-test 行改为**默认启用**（mode=cache 兜收口成本；存量考卷属用户域不自动改，消费者自行删注释启用）；项目自有测试约定另写 `tests/<项目>_test.sh`。无标记存量仓采两轮采纳后套件同样回引擎轨道——历史上按旧措辞裁剪过的定制会被覆盖同步，定制请提前移到 tests/ 另文件（采纳契约同 0.2.0，爆炸半径随套件入域扩大，已评估接受）。新增 T37。消费者同步要点：升级首轮若收到 tests 套件迁移说明，采纳副本即可回到自动轨道。

## 0.2.0 - 2026-12-13
- 版本 0.1.4 → **0.2.0**：发布面 = 0.1.4 tag 后全部未发布变更（本文件 0.2.0 两节：无痛升级/配置面闸门/验证缓存 v2/反 flaky 规约 + 文档改名/原理专文）。消费者同步要点：旧装机无标记首轮重跑仅保守采纳，**提交装机标记后再跑一次**才完成同步；升级后首次收口 deliver 会触发一轮全量（新增 confgate 挂钩三件同代到位）；三件同代（tasklist/deliver/guard）问题由本批单次同步收敛，无需手动。
- **消费者无痛升级落地（销既有"同步票"挂账）**：安装器新增装机标记 `.harness/harness.lock`（版本单源 package.json + 逐机制文件 cksum 指纹，随仓提交），重跑安装命令自动检测进升级模式——未改机制文件同步覆盖、改过的不覆盖、新版落 `.harness/merge/<路径>.new` 对照副本并点名、缺的补装；用户文件（考卷/AGENTS/tests）维持永不覆盖语义。行为断点：①机制域有未提交变更→升级中止（E_DIRTY_TREE，不代做 commit/stash）；②标记损坏/版本值非法→拒绝升级（E_LOCK_MALFORMED，不猜基线）；③安装器版本低于已装版本→拒绝降级（E_DOWNGRADE，防包管理器缓存命中旧包静默回退闸门）；④无标记存量装机首轮保守采纳（建基线不覆盖，adopted: 1），**提交标记后再重跑一次**才同步——老消费者升级跑两次即回轨道；⑤跨版本升级打印 CHANGELOG (旧版,新版] 编号节，区间无节时提示通读而非静默空标题；⑥发版切节纪律入本文件头注释（编号节是断点提示的数据前提）。消费者同步面：本能力需新版安装器自身，旧装机首轮仅采纳属预期；此前挂账的 tasklist/deliver/guard 三件同代问题由同步单次收敛，同步票销账。新增 T36。
- 新增闸门 `scripts/confgate.sh`（禁区 3 机械化：配置面证据对账，挂 deliver 1/6 fail-fast 段）——checks.tsv / required-files.txt / forbidden.txt / append-only.txt / memory.tsv 相对 HEAD 有改动且 current.md HC 节无「勾选+用户回复+点名文件」证据即阻塞（CONFIG-UNAPPROVED，逐文件差集非一票通行）；证据判定委托 `tasklist.sh` 新增 `--confirm` 模式（HC 判定仍单源）；非 git 仓/无改动静默过；口径同 HC-GATE（拦无意非安全边界，仅交付时阻塞不拦编辑）。消费者同步面：deliver.sh + tasklist.sh + 新脚本 confgate.sh 三件同代（旧 deliver 无挂钩=无此闸，不报错不阻升级）。新增 T33。
- verify-cache 升级 v2 三要素（fp/head/at）：新增 `scripts/verify-cache.sh` 作缓存格式读写单源（deliver 调 write，harness-stop 调 match/write，替换两侧内联解析——第三处实现=漂移源同 tasklist 判例）；head=写入时 HEAD sha（验证↔提交审计绑定，**不参与短路判定**，判定仍只看 fp）；三要素不全拒写并报 CACHE-WRITE-DEGRADED（fail-visible 不写残缺）。**行为断点：旧格式单行裸指纹一律视为无缓存——升级后首次全量重跑一次再覆写 v2（用户裁决：单一格式保持干净，不做双格式兼容解析）**；旧版 harness-stop 读 v2 文件不匹配会回退重验并写回旧格式（安全但格式倒退，消费者同步三件升级即可）。新增 T35。
- 新增编码规约 **architecture.md §5.4（测试以真实完成信号通过，反 flaky）**：禁止用 sleep/retry/skip/调大超时让测试变绿；时间敏感验证按「先注册等待→再触发→等真实完成信号」；skip 不得盖本次验收的失败场景（与禁区 2 同源）。接线：code-review-expert 评审轴第 2 步 + AGENTS.md 索引词/§6 自检表，单源条文在 architecture.md。新增 T34（存在性+接线钉）。
- AGENTS.md 不变式 7 新增收口纪律：**报告后停**——push/打 tag/触发外部流水线后报告版本与完整 SHA 即结束本轮，禁止轮询 CI/watch 运行/后台定时监控（体例参考成熟 Pi 生态仓库运营纪律）；禁区 3 措辞同步指向 confgate 机械闸门。
- README×2 计数 32→35（doc-test-count 同步）。

## 0.2.0 - 2026-12-12（随 0.2.0 同版发布，日期区分批次）
- 模板机制文档改名 `docs/design.md` → `docs/harness-design.md`（消除与 propose 任务分解模式默认输入位的撞位——该位从此归还消费者设计产物，装机 AGENTS.md/USAGE/README×2/起步考卷注释/装机契约测试引用面已同步）。消费者升级迁移注意：重跑安装器只会新增新名文件，旧 `docs/design.md` 不覆盖不删除——无自定义则直接删旧文件，有改动则自行合并回内容。
- 判定面三来源设计原理专文新增（docs/checks-design.md / docs/required-files-design.md / docs/memory-design.md，仅仓内文档不随包安装）；README "三分钟跑起来"与安装说明重写（四步→五步对位三来源 + 装机影响面清单）；人可见面措辞统一："机构"改"机制"（含写入消费者起步 checks.tsv 的节标题注释行，纯文案零行为变更，旧文件不覆盖）。

## Unreleased - 2026-12-11
- 修复 taskid-leak 闸门跨环境误报（本仓 CI 假红实锤）：扫描域路径取用改为强制 `git -c core.quotePath=false`，不再受运行者 git 配置影响——此前 CI runner 默认 quotePath=true 把非 ASCII 路径输出为带引号转义串，排除前缀失配使任务文档域文件误入扫描（本地绿/CI 红的结构性差异面）；拦截强度不变（真泄漏在转义语境仍红，双向钉入 T32）；README×2 计数 31→32。消费者若已装旧版 taskid-leak.sh，重跑安装器不覆盖既有文件——需手动同步 scripts/taskid-leak.sh 或留待同步票（同 HC 单源三件同步面）。
- 版本 0.1.3 → **0.1.4**：随包发布 HC 判定单源（消费者同步要点：tasklist.sh + deliver.sh + harness-guard.ts 三件必须同代，重跑安装器不覆盖旧文件——见上条断点说明）与 hygiene 增量卫生闸（新增文件 scripts/hygiene.sh；消费者若无本文件，deliver 对缺失静默跳过属兼容态）。发布动作由维护者手动 `npm publish` 执行。
- 存量注释流程坐标清理（ROADMAP 待立项销账）：代码域（scripts/ tests/ tools/ .pi/extensions/）约 50 处「评审 P<x-y>/裁决 B<n>/F1/G1/QA 实证 P0/回灌/AC<n> 引用」历史渗漏注释全部改写为自包含领域语言（删编号、理由全保留；`裁决`作领域动词用法不动）；`scripts/hygiene.sh` 增 `--full` 全域模式并钉入 T31（存量清零后闸升级为全局有效——新增即红，不再只拦增量）。零行为变更（纯注释/文案），T1–T31 全绿兜底。
- 新增闸门 `scripts/hygiene.sh`（流程坐标增量卫生，silent 口径，挂在 deliver 1/6 fail-fast 段）：本批新增行（diff vs HEAD + 未跟踪，扫描域 scripts/ tests/ tools/ .pi/extensions/）命中「评审 P<数字>/审批裁决/裁决格/见规格/规格 X<数字>/回灌」类渗漏即阻塞；记录域（CHANGELOG/.harness/tasks）不扫，行含 `hygiene-ignore` 豁免（钉违例形态的测试夹具自解）；非 git 仓/无变更静默过。存量约 15 处历史渗漏注释不在增量面（清理另票，见 ROADMAP）；新增 T31（tracked/未跟踪双红 + 干净/豁免/记录域/非 git 四绿 + deliver 挂钩存在钉）；README×2 计数 30→31。
- HC 判定单源化（收敛三实现为漂移面的结构票）：判定逻辑全仓唯一实现 `scripts/tasklist.sh --audit`（exit 1=审批未完），`deliver.sh` 与 `harness-guard.ts` 改为调用方；口径统一（全部收紧侧，旧三实现逐格对比实测）：①畸形勾选行（`- [ ]x` / `- [x]y`）计入（旧 tasklist 展示侧漏计格）；②节名匹配统一大小写不敏感（旧 deliver awk 敏感=放行格）；③混用冒号行取首个全角（旧实现就近取冒号=放行格）；harness-guard 新增失败态：current.md 存在而判定面不可用（脚本缺失/异常 rc）= **fail-closed 拦截**并提示 HC_AUDIT_UNAVAILABLE（旧内联实现无此态）；**deliver 亦新增对单源脚本的依赖（缺失=阻塞非跳过）**——消费者需 tasklist.sh + deliver.sh + harness-guard.ts 三件同步升级（重跑安装器仍不覆盖旧文件，同步走同步票）。搭车：verify.sh PASS/FAIL 四分支呈报归一（零行为变化）；audit 热循环每行 fork grep 改仅标题行 fork（实测 220ms→30ms/次，tool_call 同步预算内）。新增 T30（旧三实现逐格采样的等价矩阵 12 格 + 调用方接线钉 + deliver 端到端）；README×2 计数 29→30（doc-test-count 同步）；README×2/design.md 「三实现同语义」句改为单源事实。
- 上线实录（本批发布信号）：v0.1.3 已于 2026-12-11 发布 npm（含 pending-release 网页确认）；真实环境实测通过——`npx -y pi-coding-harness <git仓>` 正例装出全机构、装后开箱 verify exit 0、不存在目录 rc=1 负例、`pi install npm:pi-coding-harness@0.1.3` 与 bin 字段共存无冲突（发布前标注已全部撤除，README×2/USAGE 主路径生效）。
- 版本 0.1.2 → **0.1.3**：npm 一行安装入口需随新版本发布才在 registry 生效（评审 P1 回灌：代码就位≠命令可用，README×2/USAGE 主路径已标注「需 v0.1.3 已发布」，发布前以 clone 备用行为主）。发布后按上线信号补实录。
- 新增 npm 一行安装入口：`npx -y pi-coding-harness /path/to/项目`（package.json bin → tools/install-entry.sh 薄壳，转发 tools/install.sh，安装语义单源不变；经 node_modules/.bin 符号链接调用自行解链）。消费者感知：主安装路径去 clone 化（README×2/USAGE 已改，clone 降为离线备用）；入口仅存于模板仓/发布包，**不下发到消费者项目**；新增失败码 E_ENTRY_FILES_MISSING（发布物残缺显式报错，禁止静默半装）。
- 修复 install.sh 幂等边角（入口重跑实测抓出）：首次安装的 AGENTS.md 在重跑时不再误判为用户自有、多生一份 AGENTS.harness.md；用户自有 AGENTS.md（内容异于模板）仍并存供合并。
- 文档新增供应链信任面声明（「诚实的边界」）：npx 即信任 registry 发布物完整性，重审计场景走 clone 先读后跑。
- 新增 T29 钉入口行为（bin 同名声明/shebang、npm pack 清单、解包+符号链接调用、失败 rc 与直调 install.sh 对拍含不存在目录双路径、重跑字节级幂等、开箱 verify 全绿）；README×2 计数 28→29（doc-test-count 同步）。

## Unreleased - 2026-12-08
- 新增编码规约 **architecture.md §5.3（任务编号不出任务文档域）**，实锤来自消费者项目 onchain-mev：propose 任务编号渗透文件名/标识符/注释前缀/指标标签千余处，ROADMAP 重编号与归档后引用失联。条文：命名用领域语言；追溯放 commit message + 任务文档交付映射；EIP/RFC 式稳定外部编号为允许例外（指针不腐）。
- 新增闸门 `task-id-leak`（scripts/taskid-leak.sh，silent 口径）：编号注册表 = .harness/tasks/ 标题**首 token** 编号（裸 P0–P3 内置跳过；propose 同步写入首 token 契约）；一次合并粗筛候选后逐编号精判三形态（大写原形抓注释前缀 / 去分隔小写形抓 snake 与文件名 / 边界拼接形抓 ZQ9Probe 式，拼接命中先过更长在册编号让位判定）；豁免 .harness/taskid-allow.txt 两档：裸 ID=全域（长期领域撞名），ID+TAB+路径前缀=仅历史文件（同 ID 新文件照常红；行内注释无效，理由写独立注释行）；非 git 仓/无任务文档/注册表空 = 静默过。已知覆盖边界（§5.3 声明，评审轴兑底）：非首 token 编号、AC/HC 条目号、字母直拼 camelCase。本仓考卷与 install.sh 起步考卷同步下发；本仓豁免初始条目=G 系列历史票号钉入的测试组标题/脚本/设计文档行。
- 挂钩（单源 §5.3，各处只引用）：AGENTS.md 架构规约索引行；propose 任务分解模式（首 token 注册表契约 + 编号=流程坐标作用域 + 禁忌：验收措辞不用「达成 SX ACY」式引用）；implement-feature 禁忌；code-review-expert 流程第 2 步；code-reviewer 评审轴 2。package.json files 白名单补 .harness/taskid-allow.txt（T26 钉住）；T27 分发断言清单补 scripts/taskid-leak.sh；新增 T28 钉闸门行为（标识符/文件名/注释/噪声前置/拼接形五红 + 领域命名/路径限定豁免/全域豁免/空注册表四绿，评审回灌后含假绿时序反例）；README×2 计数 27→28（doc-test-count 同步）。
- 新增本仓自检闸门 `doc-test-count`（不进消费者起步考卷，install.sh 单源生成不受影响）：README×2 的测试计数须等于 harness_test.sh 套件实际 T 组数——计数漂移已三处实锤（CI 注释 25→27、USAGE 计数页、CONTRIBUTING T1–T25 残留），第三次上考卷。
- 文档纠偏：README×2 六道闸环节的枚举改为 USAGE §2.3 指针（环节顺序 2026-12-04 曾被 fail-fast 重写翻转过，枚举=第二份真相）；CI 注释去计数；CONTRIBUTING 计数去化；README×2 贡献节补 CONTRIBUTING.md 链接（merge bar 单源在那边）。

## 0.1.2 - 2026-12-08
- README/README.en 按开源首屏纪律重构：GIF 前置、"你会得到什么"四条卖点先行、安装收敛为两行命令+四步对话；deliver 控制台走查移入 USAGE §2，测试计数同步 27 组。
- USAGE 瘦身为纯操作手册（245→约 160 行）：设计理念全部迁出至 `docs/design.md`（四层防线对四缺陷 + 七个为什么）；安装器与 npm 发布物同步携带 docs/（T27 新增安装断言）；README×2 与扩展内提示的节号引用同步更新。
- 新增 `tools/install.sh` 白名单安装器，替代旧 `cp -r` 全拷（评审发现：全拷会覆盖消费者 README/LICENSE/package.json/.gitignore，且泄入模板私有物与本仓 9 条踩坑记忆——M000 检测在消费者仓开箱必红）。契约：既有文件永不覆盖（已有 AGENTS.md 并存为 AGENTS.harness.md 供人工合并）；.gitignore 只追加运行态三行；验证矩阵下发起步版（机构自检项，harness-test 注释位）；memory 从空开始；非 git 目标拒绝；重跑幂等。新增 T27 钉住该契约（非模板仓自动跳过）；T26/T27 同步改为模板专属探针，消费者仓开箱全绿。README/README.en/USAGE 安装节同步。

## 0.1.1 - 2026-12-08
- **0.1.0 发布物携带已知红测试，本版为首个含修复的发布**（独立审计 P0）：0.1.0 tarball/tag 快照早于 CI 可移植性修复——干净 Linux（默认 quotePath）或无全局 git user 的机器上跑文档承诺的验收命令必红。请 0.1.0 用户升级。
- 发布物卫生：package.json files 白名单对 .harness 改为显式枚举（npm 实测 files 优先于 .npmignore，整目录收录时本地态 baseline/checkpoints/verify-cache 随包漏出）；新增 T26 双向钉防漂移（新配置必进白名单 + 禁退回整目录）
- engines：node `>=18` → `>=22.6`（diag.sh .ts 检查真实下限，与 pi 运行环境要求一致）
- README/README.en：GIF 时长修正为实测 31s；删除无物可兑的"文字版 transcript 已保留"承诺（如实改为：收口环节文字兜底=console 输出，会话实录不设钉死文字版）；安装节补 `git clone` 步；配置第 1 步改对话口径（与 USAGE §2 对齐）
- CONTRIBUTING：question 入口改指 Discussions（issue 模板无 question 标签且 blank issues 已禁，原路径走不通）
- CI 首跑抓到两处"我机器上能跑"类环境依赖并修复：
  T22 CJK 断言显式 `-c core.quotePath=false`（此前依赖宿主机 git 配置）；
  M005/M006 Detection 沙箱补 repo 级 git identity（干净机器 Author identity unknown 必红）；
  diag.sh 对 node<22.6 给明确提示（rc 语义不变）。ubuntu24.04+git+node22 容器全量 20/20 复验。

## 0.1.0 - 2026-12-08

### Changed（升级迁移注意）
- verify：失败详情改为首轮捕获（输出 → 临时文件，零重跑）——闸门命令泄漏后台 fd 不再挂死 verify；非幂等命令不再被双跑污染
- verify：silent 判定改为**零字节口径**——成功时打印空行的闸门升级后翻 PASS→FAIL（方向更严：假红非假绿）
- verify：`--quiet` 全静默（汇总/失败/空命令/空矩阵告警均抑制，只留退出码；harness-stop 只依赖退出码，向后兼容）
- deliver：HC 机械校验与 append-only 合规前置至 1/6（fail-fast：审批不全不再先烧全量 verify/baseline）
- checks.tsv：harness-test 移末行并标 `mode=cache`——指纹命中收口秒级；缓存键含 HEAD 哈希，工具链升级后 `--no-cache` 强制跑一次
- harness-stop：待人工判定复用 scripts/tasklist.sh 单一实现（删内联第四处 HC 解析，提醒语义不变）；README 同步修正 HC 三实现口径声明

### Added
- deliver 2/6 可选构建面：`.harness/build-step.sh` 钩子（纯注释=未启用；消费者项目自填重构建/预热命令；失败=阻塞并打印末尾 5 行；缩进命令同样算启用）
- checks.tsv 顺序纪律声明（快检查在前、慢检查垫底，2026-11-20 裁决）
- 测试 T24（失败详情零重跑 / `--quiet` 全静默 / 泄漏 fd 不挂死）、T25（deliver fail-fast 顺序 / 构建面钩子含缩进启用）
- CHANGELOG.md 本体入 append-only 声明；M008 guardrail：测试用例禁止依赖 gitignored 真仓状态与机器侧时间/网络输入（mode=cache 缓存键对这两类全盲，假绿方向）

## 2026-12-07 Diagnostics-First（c08908e）
- deliver 新增 Diagnostics 声明校验（有规格正文但缺节/空节即阻塞）——消费项目存量 current.md 升级后需补一次 Diagnostics 节或「豁免」声明行（迁移成本已裁决接受，不加版本开关）

## 2026-12-03 跨仓对齐回灌（6f5cb97）
- verify 逐项 `mode=cache` 内容指纹缓存、`VERIFY_TIMING=1` 逐项计时、`--test NAME` 聚焦（无匹配=exit 1）；deliver 单状态流（verify `--state` 复用给 baseline 对比）；baseline `--from` 对拍
