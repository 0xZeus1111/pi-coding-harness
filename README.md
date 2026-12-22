# pi Coding Harness

简体中文 | **[English](README.en.md)**

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#安装)

**LLM 给能力，Harness 给下限。** 给 pi Coding Agent 加装一层项目级工程交付控制系统。

Agent 负责理解需求和编写代码；Harness 负责约束执行行为、验证交付结果，并把关键决策留给人。

"完成"不能由 agent 自己宣布：没跑测试就报"通过"、测试红了先想改测试文件——这是它最常犯的两个错。更强的模型不是不犯错，只是错得更隐蔽。所以规则是：先通过交付验证，再交人工验收。

一行命令装进你的 git 项目（[直达安装](#安装)）· 60 组验收测试只验一件事：闸门真的拦得住该拦的行为 · 本仓库每天用这套机制交付自己 · 本体零第三方依赖（可选的独立验收层除外）

**[▶ 观看终端会话实录 · MP4, 46 秒](https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4)** —— GIF 预览自动播放，点击打开 1080p 原片。

<a href="https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4"><img src="assets/demo.gif" width="760" alt="真实 pi agent 会话实录（基于装了 harness 的真实 Node 项目）：报 --min 边界 bug → 红灯复现且未动工、列方案要审批 → 用户确认 → 附证据勾选 → 修复转绿 → deliver 全绿 → 一次 commit + 归档闭环（实测 46 秒，模型真实调用）"></a>

模型真实调用、闸门真实执行，重录内容会变，这是实录的特性不是缺陷。复录管线见 `tools/record-demo.sh` 头注释。

## 它是什么，不是什么

**agent = model + harness** 是一个流行的工程抽象（不是严格定义）：harness 指模型之外的一切——跑循环的程序、喂给模型的上下文、提供的工具、状态与安全控制（[arXiv 对 11 个编码代理的源码研究](https://arxiv.org/abs/2609.00006)用的就是这个说法）。

harness 分两层：**内层由产品内置**，决定 agent 能不能干活；**外层由用户为自己的场景加装**（[Martin Fowler 站](https://martinfowler.com/articles/harness-engineering.html)称 outer harness）。**本仓库就是外层这一种**：不改模型、不改 pi 运行时，只管另一件事——把 agent 干的活"做没做、做对没、谁批的"全部变成机器可判、事后可查的东西。

一句人话版：**pi 负责运行 agent，本仓库负责管理 agent 在具体项目中的工作过程和交付质量。**

三个澄清，防误读：

- **不是沙箱**：它拦无心之失，抬高明知故犯的代价，但防不住恶意对抗——是减速带，不是墙。
- **退出码只证流程**：它证明闸门都过了；需求本身对不对，要你在审批环节定。
- **模型再强也要过审批**：这不是模型可靠性问题——签字权本来就不该归执行者。

那为什么不自己拼一套？单独的规则文件管不住执行，单独的测试脚本管不了方向和审批，单独的事件 hooks 各管一点、互不相认。外层 harness 的价值不在多一个检查命令，而在把规则、拦截、检查、审批装进同一个完整回路：

| 方案 | 能解决 | 缺的是 |
|---|---|---|
| 只写 AGENTS.md | 告诉 agent 该遵守什么 | 遵守与否全凭模型自觉 |
| 只写测试脚本 | 代码过没过已有检查 | 不管方向、拦截与审批 |
| 只挂事件 hooks | 指定时机执行一段动作 | 各管一点，规则/拦截/验证互不相认 |
| pi Coding Harness | 把上面三样绑在同一份任务状态（`.harness/tasks/current.md`）上，全程可追溯 | 覆盖外的通道仍不保证（见「诚实的边界」） |

## 机制总览：把四类"自觉"搬到模型外面

模型守不守规矩是概率问题，机制拦不拦得住是确定性问题。三条研究线索指向同一个结论：不能押模型的自觉——上下文一长，连简单任务都做得更差；压测下各家模型都在部分场景越过界，更糟的是模型越强，绕开限制的手法越高明；agent 汇报的内容和实际发生的事没有天然绑定。出处与数字见 [docs/failures-design.md](docs/failures-design.md)（遗忘与虚报两条线）和 [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md)（压测越界一条线）。整套系统只做一件事：把四类原本靠模型自觉的东西搬到模型外面，就是下面这张四类自觉表：

![把模型的自觉变成外部工程机制：Agent 的四类输出各被一条外置机制接管——规则记忆→磁盘工件每轮现读、行为约束→DENY/ASK/HC-GATE、结果判定→verify/deliver 退出码、决策审批→人工两次审批+独立评审——汇入可验证的工程交付：做没做、做对没、谁批的、如何复查](assets/diagrams/four-states.png)

| 不再交给模型自觉的东西 | 外置成 | 外置后得到什么 |
|---|---|---|
| 它记得的规则 | 磁盘文件，每轮现读 | 遗忘失去着力点：判定不依赖"谁还记得" |
| 它自觉守的边界 | 每次工具调用前执行的判定代码 | 覆盖范围内的越界操作，从"不该做"变成"执行时会被拦截" |
| 它说出的话 | 机器可复跑的证据（退出码、文件、每次拦截的账本） | 虚报不再零成本：覆盖范围内的说法，复跑一次 `deliver.sh` 就能核验 |
| 它做的决定 | 人的两次正式出场 | 不可逆决定有了签字人 |

一句解码：**工件管记不记得，约束管做什么，判定管说什么，审批管谁说了算。** 六类翻车逐条详讲（是什么 → 为什么会发生 → harness 怎么接）：[docs/failures-design.md](docs/failures-design.md)；这四类靶子的原理与拦不住的残余面：[docs/targets-design.md](docs/targets-design.md) · [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md)。

再把这四类机制沿任务生命周期串起来。人正式出场只有两次，都在判断最贵的点上：第一次定"做什么"，第二次定"这份交付接受不接受"。日常讨论、需求澄清、高风险命令的逐次确认照旧找你。整条链路如图：

![任务交付生命周期：1 Propose 写规格 → 审批 1 裁方向（未勾齐 HC-GATE 拦源码）→ 2 Apply 红灯复现转绿 → 3 Deliver 一条命令收口 → 审批 2 裁验收 → 4 Archive 归档；失败回退：审批 1 拒绝回炉改规格、deliver 不绿窄重跑再收口、审批 2 不认可退回实现或退回需求](assets/diagrams/lifecycle.png)

**propose（写规格）→ ✋审批 1 → apply（红灯复现→转绿，只跑最窄聚焦验证）→ deliver（一条命令收口）→ ✋审批 2 → 归档。** 全程的载体是一个文件 `.harness/tasks/current.md`：它同时是给你的承诺、给 agent 的作业单、给闸门的输入。作业单里有一张待人工确认清单（HC，Human Confirmation）：没逐项获批前，agent 用 edit/write 改源码会被 HC-GATE 当场拦下——闸门名就来自这张清单。绕过 edit/write 改文件（比如借 bash）不会当场被拦，但交付时会留下痕迹：gate-log 账本、真实 diff 和基线对比，都会把它送到评审和独立验收眼前（见「诚实的边界」）。页首那段 46 秒实录走的就是这条线。每段规格喂给哪道闸门、为什么是这个形状：[docs/spec-design.md](docs/spec-design.md)。

日常用得上的三样：每回合自动快照，`/restore` 回到已记录的任一轮；验证矩阵（`.harness/checks.tsv`）只认"命令 + 退出码"（silent/cache 等模式的判定细则以该文件头注释为单源），换 Go / Node / Python 不换机制；踩过的坑登记后每轮 verify 现跑，同形态复发当场判红。

## 安装

前提：目标项目是 git 仓库；pi ≥1.5.2；node ≥22.6（`npx` 安装命令本身要跑 node，`.ts` 语法检查也需要它）。

```bash
npx -y pi-coding-harness@latest /path/to/你的项目
```

- 一行命令、幂等；升级 = 重跑同一条命令。
- 本体零第三方依赖；可选的独立验收层（qa / code-reviewer 只读交叉评审）另需 `pi install npm:pi-subagents`（全局生效），不装则其余闸门照常。
- 你自己的文件不会被覆盖：验证命令清单 `.harness/checks.tsv`、AGENTS.md 等原样保留（.gitignore 只追加缺失的行）。
- 它装入的机制文件按"你有没有改过"区别处理：没改过的自动同步新版；改过的保留你的版本，把新版另存一份对照副本供你手动合并。跨版本升级会打印 CHANGELOG 里的行为断点。唯一例外：验收套件 `tests/harness_test.sh` 属于 harness 自带的核心件，升级时强制同步（本地改动要从 git 历史找回）。
- 更多用法见 [USAGE.md](USAGE.md)。

### Quick Start

装完重启 pi 会话：不必先吃透全部机制，直接丢一个真实小缺陷就能走完整闭环：

> 修复 ××× 接口在空参数时崩溃的 bug，先写能复现的失败测试，修完交付。

更大的变更从 propose 开始：agent 写好规格与待人工确认清单后**停下等你审批**，批准前不碰源码：

> propose：我想给订单服务加重试与指数退避，写方案和我需要确认的清单。

**首跑通过标准（三步）**：① 每轮开头出现状态块（检查项数、基线时间、任务未勾数）→ ② agent 先复现红灯、不碰源码，停下等你审批 → ③ 批准后走到收口 `bash scripts/deliver.sh` 全绿、退出码 0。任何一步不符预期，到[使用反馈帖](https://github.com/0xZeus1111/pi-coding-harness/issues/6)回帖，安装类摩擦最高优先。

## 凭什么信这套闸门不是摆设

- **60 组验收测试测的是闸门本身，不是你的业务代码**（用例可直接读：[tests/harness_test.sh](tests/harness_test.sh)）："一个检查恒报通过却什么都不做"这类假绿反例，有专门用例钉住；文档声称禁止的操作形态和拦截代码里登记的形态双向对账，两边对不上就判红。但闸门全绿只说明流程走对了，不等于业务正确——需求对不对，靠你把验收标准转成测试，加上审批 2 把关。
- **本仓库自己就跑在这套机制上**：机制启用以来的每次提交都走两道审批、deliver 全绿，文档承诺的行为就是这个仓库每天执行的行为。
- 想彻底弄明白"凭什么"：配套免费在线书籍[《AI 编码的真相：不是模型不够强，是流程缺了位》](https://gcc2ge.gitbook.io/ai-bian-ma-de-zhen-xiang-bu-shi-mo-xing-bu-gou-qiang-shi-liu-cheng-que-le-wei)，用一条真实的交易机器人主线讲透同一套机制，第 13 章诚实交代保证不了什么。

## 诚实的边界

三层分工：**机器保证**覆盖范围内的闸门执行与复跑；**人工保证**需求方向、真实 diff、验收认可；**不保证**对抗性绕行和没覆盖的操作通道。另有几件事明说不做机械保护，逐条列在 [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6，每条有指定的兜底位置：你说的口头要求没有脚本能理解；"该先写规格"这个动作本身不硬判；写进规格的内容真假脚本不管；刻意找闸门边界的绕法拦不完。本节的承诺不是"没有洞"，而是每个洞都有名字、有人认领。文中的数值类阈值（版本线、超时之类）是经验值，不是定律。`npx` 入口意味着信任 npm registry 的发布完整性；更重的供应链场景走 clone 备用路径，详见 [SECURITY.md](SECURITY.md)。

## 文档导航

| 想知道什么 | 看哪里 |
|---|---|
| 我怎么装、怎么用？ | [USAGE.md](USAGE.md) |
| 为什么要这样设计？缺陷 → 防线总图 | [docs/harness-design.md](docs/harness-design.md) |
| 每条机制修模型的哪个部件？ | [docs/targets-design.md](docs/targets-design.md) |
| 它拦什么、拦不住什么？ | [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6 |
| Agent 会有哪些翻车方式？ | [docs/failures-design.md](docs/failures-design.md) |
| 规格为什么是这六段？ | [docs/spec-design.md](docs/spec-design.md) |
| 退出码凭什么叫"完成"？ | [docs/checks-design.md](docs/checks-design.md) · [docs/deliver-design.md](docs/deliver-design.md) |
| 怎么定制基线 / TDD 闸门 / 踩坑沉淀 / 诊断声明？ | [baseline](docs/baseline-design.md) · [required-files](docs/required-files-design.md) · [memory](docs/memory-design.md) · [diagnostics](docs/diagnostics-design.md) |

## 项目状态 / 贡献

Roadmap：go / node / python 三套起点模板、会话内自动 onboarding，进度见 [ROADMAP](.harness/tasks/ROADMAP.md) 与 good-first issues。参与方式与合入标准见 [CONTRIBUTING.md](CONTRIBUTING.md)；反馈入口：[使用反馈帖](https://github.com/0xZeus1111/pi-coding-harness/issues/6)。

## License

MIT
