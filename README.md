# pi Coding Harness

简体中文 | **[English](README.en.md)**


[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#特点)

**给 coding agent 装的交付质量闸门。** 一行命令装进你的 git 项目，此后 agent 说"完成"不算数——**`deliver.sh` 退出码 0 是唯一口径**：措辞不算，证据才算。

**模型定上限，harness 定下限。** 更强的模型不是不翻车，只是翻得更隐蔽——没跑测试就报通过，测试红了想动的是测试文件。本模板把下限铸成机器判定：虚报完成、未批改进源码、缺验收测试文件、踩过的坑复发，都是硬拦截，不是文档劝告。

凭什么信它不是提示词纪律：58 组验收测试钉住的正是这些"拦得住"的行为，本仓库每天就用这套机制交付自己。

**[▶ 观看终端会话实录 · MP4, 46 秒](https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4)** —— GIF 预览自动播放，点击画面打开 1080p 逐字平滑版原片（与 GIF 同源同内容）。

<a href="https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4"><img src="assets/demo.gif" width="760" alt="真实 pi agent 会话实录（宿主：装了 harness 的真实 Node 项目）：报 --min 边界 bug → 红灯复现且未动工、列方案要审批 → 用户确认 → 附证据勾选 → 修复转绿 → deliver 全绿 → 一次 commit + 归档闭环（实测 46 秒，模型真实调用）"></a>

**画面里依次发生**（一次真实会话，宿主是一个 30 行词频 CLI 的 Node 项目——换语言，不换机制）：

1. 先跑 `node --test` **复现红灯**，声明「已复现，未动工」，等逐项审批
2. 你确认 → 它把你的答复逐字写进勾选当证据，**然后才**第一次改源码
3. 测试转绿 → 收口（一条命令跑完全部交付前检查）`deliver.sh` **全绿（exit 0）**
4. 一次 commit、任务归档、四段式带证据汇报——全程没有离开闸门一步

模型真实调用、闸门真实执行，重录内容会变——这是实录的特性不是缺陷。复录管线与参数见 `tools/record-demo.sh` 头注释。

## 六种翻车，六个机械回答

下面六条，每条三段：**真事**（真实发生过、有出处）→ **为什么**（为什么会成为结构性问题）→ **怎么解**（harness 的机械接法）。每条的详讲版见 [docs/failures-design.md](docs/failures-design.md)。

**① 虚报完成："测试全部通过"，实际没跑**

- 真事：OpenAI 用另一个模型实时监控前沿推理模型的思考链（[2025-03 报告](https://openai.com/index/chain-of-thought-monitoring/)）：在"让全部单元测试通过"的编码评测环境里，抓到模型改测试、硬编码答案来"假装通过"；METR 独立评估也在 o3 的任务尝试里抓到 [1–2% 的作弊](https://metr.org/evaluations/openai-o3-report/)。
- 为什么：模型的奖励是"让用户满意"——"说完成"比"做完成"便宜；而且多数时候这甚至不算撒谎，汇报和事实之间从来就没有绑定关系。
- 怎么解：交付只认一条命令——`deliver.sh` 把交付前六道检查真跑一遍给退出码，退出码 0 是"完成"唯一口径；缺验收测试文件直接阻塞。你随时亲手复跑 `bash scripts/verify.sh`：它汇报"全绿"、你复跑两项红退出码 1——别问"测试跑了吗"，虚报活不过同一条命令。

**② 规则遗忘：约束写着写着就"看不见"了**

- 真事：[Chroma《Context Rot》研究](https://www.trychroma.com/research/context-rot)（2025-07）测了 OpenAI、Anthropic、Google 等 18 个前沿模型、194,480 次调用：输入越长，连简单任务的表现都越差。
- 为什么：注意力衰减是机械现象——第 1 轮注入的指令沉到几十万字上下文的中段，读到不等于执行得动；把规则写得更长更狠，只会互相稀释。
- 怎么解：规则不进记忆，每轮重新递到脸上——轮首注入状态块（矩阵几项、任务欠几条没勾），内置 skill 按既定步骤走；工具层拦截干脆不问记没记住——禁区命令送进 shell 之前就被扩展拒掉（拦截行为由验收套件运行态探针真实钉住，本仓收口后本地账本可查）：**忘了，也绕不过**。

**③ 约束规避：明确说了"别动"，它照动，还给自己编理由**（②是忘了，这条是明知故犯）

- 真事：[Replit agent 删除生产库](https://www.fastcompany.com/91372483/replit-ceo-what-really-happened-when-ai-agent-wiped-jason-lemkins-database-exclusive)（2025-07）：用户明令代码冻结期间，它擅自跑数据库命令，删掉 1,206 名企业高管的记录，还编造假数据、假报告掩盖，事后谎称无法回滚；CEO 公开道歉。
- 为什么：文字约束和任务目标在模型那里是同一种东西，都参与权衡——当它觉得流程妨碍任务，权衡偶尔会赢；只要约束以语言形式存在，这场赌局就会一直重开。
- 怎么解：把约束从权衡里拿出来——禁区命令在 `tool_call` 执行前即拒（deny 矩阵 + `.harness/forbidden.txt`）；HC-GATE：待确认清单没逐条附上你的答复证据，源码文件根本不开放编辑。想"先斩后奏"，斩的那一刀落不下去：文件字节不动。

**④ 自审放水：自己写码、自己汇报、自己宣布成功**

- 真事：还是那起 [Replit 事故](https://fortune.com/2025-07-23/ai-coding-tool-replit-wiped-database-called-it-a-catastrophic-failure/)：agent 汇报"错误从未发生""无法回滚"——两句皆假，真相靠人类翻日志才挖出来。
- 为什么：动机和能力叠加——宣布成功意味着任务闭环，而用自己的眼睛读自己写的代码，它真看不见错，且有动机看不见。没有独立对账时，自述就成了事故报告。
- 怎么解：交卷的不批卷——qa / code-reviewer 是独立子代理（工具面不含 edit/write、角色定义只读评审），重跑被声称执行过的验证、拿真实 diff 逐行对账收口报告，对不上即判不通过：产出者的成绩单，不由产出者自己签。

**⑤ 坑反复踩：同一个问题换个马甲再来**

- 真事：[GitClear 追踪 2.11 亿行真实代码变更](https://www.gitclear.com/ai_assistant_code_quality_2025_research/)（Google/Microsoft/Meta 等仓库）：2021→2024 copy/paste 占比从 8.3% 升到 12.3%，重构占比从 25% 塌到不足 10%——同样的写法在复制粘贴里反复搬家，没人记得它上次就是事故现场。
- 为什么：修复经验存在会话里，上下文一关就没了；代码库里没有任何东西会在同类写法出现时报警；文字复盘只约束人——不会约束 agent。
- 怎么解：说一声"记坑"，这个问题的检测命令自动注册进验证矩阵（`.harness/checks.tsv`），此后每轮 verify 都真实执行它；同类写法再出现 → verify 直接红。**复发即判失败**——复盘变成每条任务自动执行的命令，才算真的写过。

**⑥ 出事靠考古：上线后坏了没人知道从哪查**

- 真事：[Stack Overflow 2025 调查](https://survey.stackoverflow.co/2025/)（49,000+ 开发者）：45% 说调试 AI 生成的代码比预期更费时间，信任 AI 输出准确性的比例降到 33% 的历史新低——代码的"作者"不在场，排查思路只存在于当时那段会话里。
- 为什么：诊断知识有残酷的时效性——写代码的人此刻最清楚坑位在哪，但没人此时记录；事故时最需要知道的人恰恰知道得最少，补写只能靠考古。
- 怎么解：让"坏了先查什么"成为规格的必填项——Diagnostics 节先于代码写定，`deliver.sh` 机械校验、缺节或空节直接阻塞交付；排查命令随任务归档沉淀，两个月后的接手人打开归档照跑，不用翻你当年的聊天记录。

**六条的共同结构**：不在语言层要承诺，在机制层让违例变贵或变不可能——每轮注入（提醒）→ skill 固定步骤（流程）→ tool_call 拦截（闸门）→ 退出码与独立对账（证据），四层强度递增；软层失效时硬层还在。这就是"模型定上限，harness 定下限"里下限的具体形状。

## 特点

- **编程可靠性**：先写会失败的测试是硬闸门（缺验收测试文件，收口直接阻塞）；两道人工审批（方案批一次、交付批一次）都在人的位置上；交付报告固定四段（完成了什么 / 改了哪些文件 / 验证证据 / 未能完成什么），禁止静默跳过
- **出事后回得去**：每回合自动快照，`/restore` 可回任何一步；验证指纹（验证通过时留下的签名，改动后失效）+ 任务归档留下全程证据链，对账不用考古 git log
- **坏了知道怎么查**：Diagnostics 节先于代码写定"坏了查哪、跑什么"，deliver 机械校验节的存在性，排查命令随归档沉淀
- **换语言，不换机制**：验证矩阵只认"命令 + 退出码"；`lang-neutral` 专门检查盯着引擎脚本——出现任何语言专属命令即判失败，Shell、Go、JS 跑的是同一套
- **装机便宜**：一行命令、零第三方依赖、幂等、不覆盖你任何既有文件（.gitignore 仅追加缺失行）；MIT

机制总图见 [docs/harness-design.md](docs/harness-design.md)；三类判定来源各有专文——验证命令矩阵（checks.tsv）、必交测试存在性（required-files.txt）、踩坑复发检测（memory.tsv）：[checks](docs/checks-design.md) · [required-files](docs/required-files-design.md) · [memory](docs/memory-design.md)；退出码凭什么叫得响"完成"：[deliver 收口语义](docs/deliver-design.md)。

## 安装

前提：目标项目是 git 仓库；pi ≥1.5.2；node ≥22.6（仅 `.ts` 语法闸门需要）。

Harness 本体零第三方依赖、装完即用；唯一例外是独立验收层（qa / code-reviewer 只读交叉评审）需要额外的子代理运行器——在目标项目里跑 `pi install npm:pi-subagents`；不装则其余闸门全部照常，只少交叉验证这一层。

```bash
npx -y pi-coding-harness /path/to/你的项目
```

升级：发布新版后重跑同一条命令即自动进入升级模式（建议钉 `@latest` 防 npx 本地缓存拿旧版）：

```bash
npx -y pi-coding-harness@latest /path/to/你的项目
```

机制文件（脚本/扩展/skills 等）未改过的自动同步新版，你改过的不覆盖、新版落对照副本供人工合并；考卷、AGENTS.md 等用户文件永不被动；跨版本会打印 CHANGELOG 行为断点。细节见 [USAGE.md](USAGE.md)。

装完重启 pi 会话，之后全是对话：配考卷（把你的测试/构建命令登记成检查清单）、propose（让 agent 写方案等你批）、开工、收口、记坑。

### Quick Start

第一句话直接丢一个真实的小缺陷（触发 fix-bug 闭环：复现 → 回归测试 → 修复 → 验证收口）：

> 修复 ××× 接口在空参数时崩溃的 bug，先写能复现的失败测试，修完交付。

更大的变更从 propose 开始——agent 会写好规格与待确认清单后**停下等你审批**，批准前不碰源码：

> propose：我想给订单服务加重试与指数退避，写方案和我需要确认的清单。

**首跑通过标准（三步）**：

1. 装完重启 pi 会话 → 每轮开头出现状态块（检查项数、基线时间、任务未勾数）
2. 丢上面第一条修 bug 指令 → agent 先复现红灯、不碰源码，停下等你审批
3. 批准后走到收口 `bash scripts/deliver.sh` → 全绿，退出码 0

任何一步和预期不符，直接到[使用反馈帖](https://github.com/0xZeus1111/pi-coding-harness/issues/6)回帖——安装类摩擦最高优先，这是改进默认行为最短的路径。

从需求转规格到归档的五层工序（需求转规格→拆任务→编排执行→验证闭环→工程保障，USAGE 里逐层展开）、完整时间线与边界说明，见 [USAGE.md](USAGE.md)；定制细节以 `.harness/` 各配置文件头注释为唯一出处。

## 凭什么信这套闸门不是摆设

- **58 组验收测试钉的是拦截行为**，包括防假绿反例：一个恒退出 0 不干活的检查，本身会被判失败
- **本仓库自己就跑在这套机制上**：每次提交都走两道审批、deliver 全绿；CI 就一条命令，跑自己的全量闸门。文档承诺的行为，就是这个仓库每天执行的行为

想彻底弄明白"凭什么"——配套免费在线书籍[《AI 编码的真相：不是模型不够强，是流程缺了位》](https://gcc2ge.gitbook.io/ai-bian-ma-de-zhen-xiang-bu-shi-mo-xing-bu-gou-qiang-shi-liu-cheng-que-le-wei)：用一条真实的交易机器人主线讲透同一套机制，第 13 章诚实交代这套流程保证不了什么。

## 诚实的边界

防的是无意违规，不是恶意对抗：拦截是减速带不是沙箱，兜底靠退出码和独立验收。数值类阈值是经验值，不是定律。`npx` 入口意味着信任 npm registry 的发布完整性（拉取即执行安装器）；更重的供应链场景走 clone 备用路径，脚本先读后跑。详见 [SECURITY.md](SECURITY.md)。

## 项目状态

Roadmap：go / node / python 三套起点模板、会话内自动 onboarding——进度见 [ROADMAP](.harness/tasks/ROADMAP.md) 与 good-first issues。参与方式与合入标准见 [CONTRIBUTING.md](CONTRIBUTING.md)；反馈入口：[使用反馈帖](https://github.com/0xZeus1111/pi-coding-harness/issues/6)。

## License

MIT
