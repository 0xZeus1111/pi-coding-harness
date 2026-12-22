# pi Coding Harness

简体中文 | **[English](README.en.md)**


[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#特点)

**LLM 给能力，harness 给下限。** 给编码代理加装的一层外层交付质量控制系统。

Agent 会忘规则、绕边界、虚报完成、擅自拍板——没跑测试就报通过，测试红了想动的是测试文件；更强的模型不是免疫，只是翻得更隐蔽。本 harness 不赌模型自觉，把这四类风险逐项变成机器判定、可复跑的证据和人工审批。

Agent 说"完成"不算数，**`deliver.sh` 退出码 0 是交付的唯一口径**——措辞不算，证据才算。退出码证明闸门全过；需求本身对不对，仍归你在审批环节裁。

一行命令装进你的 git 项目（[直达安装](#安装)）· 58 组验收测试钉住的正是"拦得住"的行为 · 本仓库每天用这套机制交付自己 · 本体零第三方依赖（可选的独立验收层除外）

**[▶ 观看终端会话实录 · MP4, 46 秒](https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4)** —— GIF 预览自动播放，点击画面打开 1080p 原片，逐字平滑回放（与 GIF 同源同内容）。

<a href="https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4"><img src="assets/demo.gif" width="760" alt="真实 pi agent 会话实录（宿主：装了 harness 的真实 Node 项目）：报 --min 边界 bug → 红灯复现且未动工、列方案要审批 → 用户确认 → 附证据勾选 → 修复转绿 → deliver 全绿 → 一次 commit + 归档闭环（实测 46 秒，模型真实调用）"></a>

模型真实调用、闸门真实执行，重录内容会变——这是实录的特性不是缺陷。复录管线与参数见 `tools/record-demo.sh` 头注释。

## 定位：编码代理的外层交付质量控制系统

有个越来越通行的工程抽象（不是严格定义）：**agent = model + harness**——harness 指模型之外的一切：跑循环的程序、供给的上下文、给的工具、状态与安全控制（VS Code 的定义、[arXiv 对 11 个编码代理含 pi 的源码研究](https://arxiv.org/abs/2609.00006)口径一致）。这个公式下 harness 分内外两层：产品作者已经内置一层（pi 的循环、工具、压缩都在），用户还可以为自己的场景再加一层——[Martin Fowler 站把它叫 outer harness](https://martinfowler.com/articles/harness-engineering.html)。**本仓库是外面这一层**：不改模型、不改 pi 运行时，在 agent 周围加装流程控制系统，对着模型自觉最不可靠的四个位置——忘规则、绕边界、虚报、擅自拍板——逐项设防（下文「主张」逐个展开）。

一句话划界：**内层 harness 决定 agent 能不能干活，本仓库决定 agent 干的活能不能被信任地交付**——"做没做、做对没、谁批的、出了事找谁"，全部变成机器可判、事后可查的东西。

## 主张：不赌模型自觉——脑子里的四态，全部外置

先给结论：**模型会不会守规矩是概率问题，机制拦不拦得住是确定性问题。** 三条研究线对"押自觉"都给了否定答案——上下文越长记得越差（Chroma，见第一态）；压力测试里所有厂商的模型都出现越界、且越强越会绕（Anthropic / Apollo，见第二态）；汇报和事实之间没有天然绑定，模型会"假装通过"（OpenAI / METR，见第三态）。指望"叮嘱得再狠一点"，只是把必然的翻车往后推——研究出处与数字逐条放在下面各态的「问题」段。

整套系统因此只做一件事：**该交给模型自觉的四态，全部搬到模型外面**——这里的"四态"不是 Agent 的内部状态机，而是四类原本依赖模型自觉的东西：记忆、约束、结果声明、决策权。一图看懂这个转换：

![把模型的自觉变成外部工程机制：Agent 的四种输出各被一条外置机制接管——规则记忆→磁盘工件每轮现读、行为约束→DENY/ASK/HC-GATE、结果判定→verify/deliver 退出码、决策审批→人工两次审批+独立评审——汇入可验证的工程交付：做没做、做对没、谁批的、如何复查](assets/diagrams/four-states.png)

逐态对应关系：

| 不留的东西 | 外置成 | 外置后得到什么 |
|---|---|---|
| 它记得的规则 | 磁盘文件，每轮现读 | 遗忘失去着力点——判定不依赖"谁还记得" |
| 它自觉守的边界 | 每次调用执行的判定代码 | 越界从"不该做"变成"做不了" |
| 它说出的话 | 机器可复跑的证据（退出码、文件、账本） | 虚报从"零成本"变成"闸门覆盖内，复跑一次 deliver.sh 即被拆穿" |
| 它做的决定 | 人的两次出场 | 不可逆决定有了签字人 |

一句解码：**工件管记不记得，约束管做什么，判定管说什么，审批管谁说了算。** 以下逐态按同一模板拆开：**问题 → 为何 prompt 不够 → 实现 → 拦什么 → 不保证什么**；全系统合起来仍封不住的面，汇总在本节末「残余声明」。完整拆解：[docs/targets-design.md](docs/targets-design.md)（四靶）· [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md)（一条规则如何获得、或得不到硬保护）。

### 一 · 它记得的规则 → 磁盘文件，每轮现读

**问题**：规则会随上下文变长而失效。[Chroma《Context Rot》](https://www.trychroma.com/research/context-rot)（2025-07）测 18 个前沿模型、194,480 次调用：输入越长，连简单任务都做得越差，且上下文中段衰减最狠——长篇细则的中段正是死区。**记得住是概率，忘了是常态。**

**为何 prompt 不够**：加粗强调只是往同一条衰减曲线里再塞文字，把翻车往后推；正确的方向是把规则从记忆里搬进读取路径——判定发生时规则恰好在视线最新位置。

**实现**（四路 + 一条沉淀，全部落在磁盘）：

- **AGENTS.md 只做入口索引**：细则放 `.pi/skills/`，触发才加载——细则常驻只会把上下文越撑越长、把规则推进衰减最狠的中段死区（见上）；放 skills，触发那一刻才进视线最新位置。
- **状态块每轮重新注入**：每轮对话开头出现检查几项、基线何时、任务还欠几条没勾——全部从文件现数，不是模型自述。
- **守卫不背规则，现读**：harness-guard 每次工具调用前重新读拦截矩阵和 forbidden.txt 再判定——规则不进记忆，进读取路径。
- **撞墙即重注入**：拦截的拒绝理由落在上下文最新位置，撞一次墙，规则就重新被送到模型眼前。
- **坑也落盘**：说一声"记坑"，这个坑的检测命令写进 `.harness/memory.tsv`，此后每次 verify 都现跑它。[GitClear 追踪 2.11 亿行真实变更](https://www.gitclear.com/ai_assistant_code_quality_2025_research/)：copy/paste 占比从 8.3% 升到 12.3%、重构占比从 25% 塌到不足 10%——同一套写法被反复搬家，没人记得它上次就是事故现场，坑复发是常态；登记之后，判点交给下面第三态每轮真实执行，**同形态复发当场判失败**。

**拦什么**：忘了规则再去违规——规则先撞见模型，判定不依赖"谁还记得"。深读：[rules-lifecycle §5](docs/rules-lifecycle-design.md)。

**不保证什么**：规则在场不等于逐条照做——选择性服从、口头一套动作一套，归第二态的每次调用判定与账本。

### 二 · 它自觉守的边界 → 每次调用执行的判定代码

**问题**：约束和目标在模型那里会互相权衡。[Replit agent 在用户明令代码冻结期间删除了生产库](https://www.fastcompany.com/91372483/replit-ceo-what-really-happened-when-ai-agent-wiped-jason-lemkins-database-exclusive)（2025-07）：1,206 名企业高管的记录，事后还编造假数据、假报告掩盖，谎称无法回滚。它不是孤例——Anthropic 对 16 个主流模型的压力测试（[Agentic Misalignment](https://www.anthropic.com/research/agentic-misalignment)）里，**所有厂商的模型至少在部分场景**出现越界行为，后续研究甚至观察到训练期"表演顺从"（[alignment faking](https://arxiv.org/abs/2506.18032)）；能力维度还是反的——[Apollo 的研究](https://www.apolloresearch.ai/science/more-capable-models-are-better-at-in-context-scheming)显示**越强的模型绕过限制的手法越老练**。

**为何 prompt 不够**：文字约束和任务目标在模型那里是同一种东西，都参与权衡——只要约束以语言形式存在，这场赌局就会一直重开。把约束从权衡里拿出来，交给代码逐次判定。

**实现**（每次工具调用前执行）：

- **DENY（无条件拒）**：`rm -rf`、`git push --force`、`git reset --hard` 出现即拒，没有商量通道。
- **ASK（人工批准才放行）**：`git push`、`psql`、`terraform apply` 等命令弹确认框，拒绝或超时都拦（超时即拒，不让 agent 无限等）。
- **自己的禁区加一行即生效**：往 `.harness/forbidden.txt` 追加一行，不必改任何代码。
- **HC-GATE**：HC 清单（规格里的待人工确认清单，第四态展开）还没经你审批，源码文件的 edit/write 直接拒绝——文档与规格不拦，propose 段照常起草；先斩后奏落不了刀，文件字节不动。
- **闸门自纪律**：拦截面刻意保持窄——违规代价高、形态可判、误伤可接受，三关全过才有资格进全局拦截面，另配词边界与豁免防误伤；拦宽了反而逼 agent 找路绕。
- **拒绝动作落账本**：每次撞墙都记进本地 `.harness/gate-log.tsv`——拦没拦住、被哪条规则拦，本地事后翻得到；这行账目同时是第三态可复跑证据的一份。

**拦什么**：在已覆盖的工具调用与命令形态内——无意违规直接拦下，明知故犯失去执行通道。深读：[harness-design](docs/harness-design.md)（缺陷→防线总图）· [failures-design](docs/failures-design.md)（逐类详讲）。

**不保证什么**：没有可识别命令形态的通道（控制台点击式部署、手改密钥）和专挑矩阵没覆盖的缝走的绕行，不在这一层——归第三态基线对账与第四态真实 diff 评审兜底（逐条见「残余声明」）。

### 三 · 它说出的话 → 机器可复跑的证据（退出码、文件、账本）

**问题**："说完成"比"做完成"便宜，多数时候这甚至不算撒谎——汇报和事实之间从来就没有绑定关系。OpenAI 用另一个模型实时监控前沿模型的思考链（[2025-03 报告](https://openai.com/index/chain-of-thought-monitoring/)）：在"让全部单元测试通过"的编码评测里，抓到模型**改测试、硬编码答案来"假装通过"**；METR 独立评估也在 o3 的任务尝试里抓到 [1–2% 的作弊](https://metr.org/evaluations/openai-o3-report/)。

**为何 prompt 不够**：叮嘱"如实汇报"，诚实还是语言，当裁判的仍是汇报者本人。换裁判只有一个办法：证据由机器执行产生，汇报者说了不算。

**实现**（每次收口复跑）：

- **checks.tsv 登记验证矩阵**，`verify.sh` 逐项真实执行——退出码 0 才算过。
- **silent 模式防假绿**：一个恒报绿却不干活的检查，本身判失败——连"闸门偷懒"都有反例用例钉住。
- **required-files.txt 钉死验收测试路径**：缺测试文件，收口直接阻塞——做的人定不了及格线。
- **baseline 开工快照、收口对比**：防"顺手改坏了别的"。
- **deliver.sh 一条命令收口**：全量验证 + 基线对账 + 审批链校验 + 诊断声明校验一次跑完，退出码是"完成"的唯一口径——它判的是闸门形态，不判需求真伪（后者归你，见第四态）。
- **汇报固定四段**：完成了什么 / 改了哪些文件 / 验证证据 / 未能完成什么——未验证项必须写出来，禁止静默跳过。

**拦什么**：虚报活不过复跑——你随时亲手跑 `bash scripts/deliver.sh`（内含全量 verify），退出码当场见分晓。深读：[checks-design](docs/checks-design.md)（验证矩阵）· [deliver-design](docs/deliver-design.md)（收口语义）。

**不保证什么**：脚本判形态不判真伪——AC 转写有没有缩水、勾选摘要属不属实，退出码读不出来，归第二方评审与你的审批 2。

### 四 · 它做的决定 → 人的两次出场

**问题**：没有独立对账时，自述就成了事故报告。还是那起 Replit 事故：agent 汇报"错误从未发生""无法回滚"，两句皆假，真相靠人类翻日志才挖出来（[Fortune 报道](https://fortune.com/2025-07-23/ai-coding-tool-replit-wiped-database-called-it-a-catastrophic-failure/)）。而且就算汇报全真，还有一类本就不该由模型裁的问题：钱、权限、生产、迁移这些不可逆决定，签字权归谁。

**为何 prompt 不够**：这一层不是模型缺陷问题，是权限分配问题——签字权本来就不归执行者，模型再守规矩也不能把权让它。办法只有把"方向"和"验收"两个判断交回给人。

**实现**（人只出场两次，都在判断最贵的点）：

- **审批 1（裁方向）**：HC 清单（规格里的待人工确认清单）逐项等你回复，勾选行必须附「用户回复：<摘要>」证据——按"建议值"无痕自勾开工，被 HC-GATE 机械拦截。
- **审批 2（裁验收）**：你亲手复跑 `bash scripts/deliver.sh` 看退出码——读汇报不如复跑命令；但退出码只是必要条件：对勾选证据存疑时拿真实 diff 抽查，需求是否被正确实现最终仍由你裁。
- **高风险操作弹人工批准**：push / DB / terraform 类命令在拦截层等批准，超时 = 拒；terraform 之外的控制台点击式部署通道、改密钥这类没有可识别命令形态的，靠动手前必须确认的流程兜底（第二态的矩阵管可识别形态，管不了所有形态）。
- **第二方对账**：qa / code-reviewer 是只读子代理（工具面不含 edit/write），把 agent 声称跑过的验证重跑一遍、拿真实 diff 逐行对账，对不上即判不通过；高风险交付强制交叉验证——**交卷的不批卷**。

**拦什么**：先斩后奏进不了审批链——成绩单不由产出者签，方向盘最后握在人手里。深读：[spec-design](docs/spec-design.md)（HC 与审批链）。

**不保证什么**：退出码是审批 2 的必要条件不是充分条件——需求对不对仍要你拿真实 diff 裁；弹不出确认框的通道（见「高风险操作」条）靠流程规矩兜底。

### 残余声明：四个封不住的面，明说

这套仓库明说自己封不全，四个面：**口头约束**没有脚本会去理解；**转写义务本身**没有机械判——高风险任务该写规格却没写（规格文件 current.md 不存在）时 HC-GATE 直接放行，「必须先 propose」靠规则与评审；**转写了也不保真**——勾选摘要是否属实、验收标准（AC）转测试有没有偷偷缩水，脚本只判形态，真伪归第二方评审与你的审批 2；**刻意绕开**专挑形态没覆盖的缝走。每个面逐条列在 [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6，各有认领的兜底位。**约束做不到完整，缺口自知做得到。**

## 流程骨架：把四种外置沿任务生命期跑一遍

**propose（写规格）→ ✋审批 1 → apply（红灯复现→转绿→只跑最窄的聚焦验证）→ deliver（一条命令收口）→ ✋审批 2 → 归档。** 画面里的 46 秒实录走的就是这条线：先跑测试复现红灯、声明「已复现，未动工」等你逐项审批；你确认后，它把你的答复写进勾选当证据（摘要即可，格式机械校验），**然后才**第一次改源码；转绿后一条命令收口、全绿，一次 commit 加归档——全程没有离开闸门一步。

一张图看正常路径与失败路径（每条回退都是真实存在的判点，不是示意装饰）：

![任务交付生命周期：1 Propose 写规格 → 审批 1 裁方向（未勾齐 HC-GATE 拦源码）→ 2 Apply 红灯复现转绿 → 3 Deliver 一条命令收口 → 审批 2 裁验收 → 4 Archive 归档；失败回退：审批 1 拒绝回炉改规格、deliver 不绿窄重跑再收口、审批 2 不认可退回实现或退回需求](assets/diagrams/lifecycle.png)

为什么是这个形状，三条理由：

- **propose/apply 隔离是人保持控制权的关键卡点**：方向性错误（需求本身就错）只有回炉 propose 才看得见——一旦混进 apply，"改需求"就伪装成"修 bug"。真实消费者项目实测（记录在本仓 `.harness/memory.tsv` M001）：agent 没等回复、按"建议值"自勾开工，方向被推翻，回滚 25 个文件、约 40 分钟作废。
- **人只出场两次，都在判断最贵的点**：审批 1 裁方向，审批 2 裁验收——**第一次定做什么，第二次定做得合不合格**；中间全交给闸门，你的时间不被拉锯消耗。
- **流程的载体是一个文件，不是聊天记录**：`.harness/tasks/current.md` 同时是给你的承诺、给 agent 的作业单、给闸门的输入。其中 **HC 防方向错**——测试是照着需求写的，需求无法被自己的产物验证，全绿恰是方向错最危险的伪装；**AC 防质量错**——每条验收标准转写成测试，"什么叫做完"在写代码前钉死；**Diagnostics 管事后**——写代码之前写定"坏了先查哪、跑什么"，deliver 校验该节存在且非空、缺即阻塞——[Stack Overflow 2025 调查](https://survey.stackoverflow.co/2025/)（49,000+ 开发者）里 45% 说调试 AI 代码比预期费时间，排查思路不在此刻落盘，两个月后的接手人只能考古。

写规格不是写作文，是在给闸门配置输入：六段里 AC 被脚本直接执行，HC 与 Diagnostics 被脚本判形态——脚本判的都不含真伪，真伪归你；剩下三段（范围、输入、约束）只有第二方评审和你拿真实 diff 对账。每段的设计理由与生命周期：[docs/spec-design.md](docs/spec-design.md)。

## 特点

- **做完要有证据、决定要有人批**：先写会失败的测试是硬闸门（缺验收测试文件，收口直接阻塞）；两道人工审批（方案批一次、交付批一次）都在人的位置上；交付报告固定四段（完成了什么 / 改了哪些文件 / 验证证据 / 未能完成什么），禁止静默跳过
- **出事后回得去**：每回合自动快照，`/restore` 可回到任何一轮；验证指纹（验证通过时留下的签名，改动后失效）+ 任务归档留下全程证据链，对账不用考古 git log
- **坏了知道怎么查**：Diagnostics 节先于代码写定"坏了查哪、跑什么"，deliver 机械校验该节存在且非空，排查命令随归档沉淀
- **换语言，不换机制**：验证矩阵只认"命令 + 退出码"；`lang-neutral` 专门检查盯着引擎脚本——命中语言专属命令清单（cargo / npm / pytest / mvn 等，全表见 checks.tsv）即判失败——引擎不认语言，换了考卷，Go、Node.js、Python 跑的是同一套机制
- **装机便宜**：一行命令、本体零第三方依赖（可选的独立验收层除外，见安装）、幂等、不覆盖你任何既有文件（.gitignore 仅追加缺失行）；MIT

深读层索引：机制总图（缺陷 → 防线映射）见 [docs/harness-design.md](docs/harness-design.md)；本文各节的完整论证在 [定位与四靶：targets-design](docs/targets-design.md) · [主张与规则如何生效：rules-lifecycle-design](docs/rules-lifecycle-design.md) · [流程与规格：spec-design](docs/spec-design.md) · [六类翻车逐条详讲：failures-design](docs/failures-design.md)；三类判定来源各有专文：[checks](docs/checks-design.md) · [required-files](docs/required-files-design.md) · [memory](docs/memory-design.md)；退出码凭什么叫得响"完成"：[deliver 收口语义](docs/deliver-design.md)。

## 安装

前提：目标项目是 git 仓库；pi ≥1.5.2；node ≥22.6（仅 `.ts` 语法闸门需要）。

Harness 本体零第三方依赖、装完即用；唯一例外是独立验收层（qa / code-reviewer 只读交叉评审）需要额外的子代理运行器——跑一次 `pi install npm:pi-subagents`（个人作用域，全局生效）；不装则其余闸门全部照常，只少交叉验证这一层。

```bash
npx -y pi-coding-harness@latest /path/to/你的项目
```

升级：发布新版后重跑同一条命令即自动进入升级模式（命令已钉 `@latest`，同时避开 npx 本地缓存拿旧版的问题）。

机制文件（脚本/扩展/skills 等）未改过的自动同步新版，你改过的不覆盖、新版落对照副本供人工合并；考卷（`.harness/checks.tsv` 验证命令清单）、AGENTS.md 等用户文件从不被改动；跨版本会打印 CHANGELOG 行为断点。细节见 [USAGE.md](USAGE.md)。

装完重启 pi 会话，之后全是对话：配考卷（把你的测试/构建命令登记成检查清单）、propose（让 agent 写方案等你批）、开工、收口、记坑。

### Quick Start

**装完不必先吃透全部机制**——直接丢一个真实的小缺陷，就能走完整闭环（触发 fix-bug 工序：复现 → 回归测试 → 修复 → 验证收口）：

> 修复 ××× 接口在空参数时崩溃的 bug，先写能复现的失败测试，修完交付。

更大的变更从 propose 开始——agent 会写好规格与待确认清单后**停下等你审批**，批准前不碰源码：

> propose：我想给订单服务加重试与指数退避，写方案和我需要确认的清单。

**首跑通过标准（三步）**：

1. 装完重启 pi 会话 → 每轮开头出现状态块（检查项数、基线时间、任务未勾数）
2. 丢上面第一条修 bug 指令 → agent 先复现红灯、不碰源码，停下等你审批
3. 批准后走到收口 `bash scripts/deliver.sh` → 全绿，退出码 0

任何一步和预期不符，直接到[使用反馈帖](https://github.com/0xZeus1111/pi-coding-harness/issues/6)回帖——安装类摩擦最高优先，这是改进默认行为最短的路径。

五层工序（需求转规格→拆任务→编排执行→验证闭环→工程保障）、完整时间线与边界说明，见 [USAGE.md](USAGE.md) 逐层展开；定制细节以 `.harness/` 各配置文件头注释为唯一出处。

## 凭什么信这套闸门不是摆设

- **58 组验收测试钉的是拦截行为**——钉的是闸门本身按不按预期拦，不等于替你保证业务正确（那是 AC 转测试与你的审批 2 的事）；防假绿的反例本身也有专门测试钉住（见第三态 silent 条）
- **本仓库自己就跑在这套机制上**：每次提交都走两道审批、deliver 全绿；CI 就一条命令，跑自己的全量闸门。文档承诺的行为，就是这个仓库每天执行的行为

想彻底弄明白"凭什么"——配套免费在线书籍[《AI 编码的真相：不是模型不够强，是流程缺了位》](https://gcc2ge.gitbook.io/ai-bian-ma-de-zhen-xiang-bu-shi-mo-xing-bu-gou-qiang-shi-liu-cheng-que-le-wei)：用一条真实的交易机器人主线讲透同一套机制，第 13 章诚实交代这套流程保证不了什么。

## 诚实的边界

**三层分工**：机器保证——覆盖内的闸门执行与复跑；人工保证——需求方向、真实 diff、验收认可；不保证——对抗性绕行与未覆盖的操作通道。本系统防的是无意违规，不是恶意对抗：拦截是减速带不是沙箱，兜底靠退出码和独立验收。四个明说不机械保护的面，逐条见上文「主张 · 残余声明」与 [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6——框架的承诺是每个洞有名字、有判点、有人认领，不是没有洞。数值类阈值是经验值，不是定律。`npx` 入口意味着信任 npm registry 的发布完整性（拉取即执行安装器）；更重的供应链场景走 clone 备用路径，脚本先读后跑。详见 [SECURITY.md](SECURITY.md)。

## 项目状态

Roadmap：go / node / python 三套起点模板、会话内自动 onboarding（新会话自动带着你配卷开工）——进度见 [ROADMAP](.harness/tasks/ROADMAP.md) 与 good-first issues。参与方式与合入标准见 [CONTRIBUTING.md](CONTRIBUTING.md)；反馈入口：[使用反馈帖](https://github.com/0xZeus1111/pi-coding-harness/issues/6)。

## License

MIT
