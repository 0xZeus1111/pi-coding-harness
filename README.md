# pi Coding Harness

简体中文 | **[English](README.en.md)**


[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#特点)

**模型定上限，harness 定下限。** 你控制不了前者，但造得出后者——更强的模型不会不翻车，只会把车翻得更隐蔽；而交付里真正值钱的信任，长在下限这一侧。本模板把下限铸成机器判定：`deliver.sh` 退出码 0 是"完成"的唯一口径，措辞不算，证据才算。

**[▶ 观看终端会话实录 · MP4, 46 秒](https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4)** —— GIF 预览自动播放，点击画面打开 1080p 逐字平滑版原片（与 GIF 同源同内容）。

<a href="https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4"><img src="assets/demo.gif" width="760" alt="真实 pi agent 会话实录（宿主：装了 harness 的真实 Node 项目）：报 --min 边界 bug → 红灯复现且未动工、列方案要审批 → 用户确认 → 附证据勾选 → 修复转绿 → deliver 全绿 → 一次 commit + 归档闭环（实测 46 秒，模型真实调用）"></a>

**你会在画面里看到**（全程一次真实会话，宿主是一个 30 行词频 CLI 的真实 Node 项目——换语言，不换机制）：

1. agent 先跑 `node --test` **复现红灯**，然后明确说「已复现，未动工」，给出单行修复方案逐项向你要审批
2. 你确认 → 它把「用户回复」证据写进 Human Confirmation 勾选，**然后才**第一次编辑 `wf.js`
3. 测试转绿（10/10）→ 收口（收尾时的验收检查，一条命令跑完）`deliver.sh` **全绿（exit 0，示例项目验证矩阵的 14 项检查全过）**
4. 一次 commit（代码 + 勾选 + 归档不悬空）→ 任务归档 → 四段格式证据化汇报；审批 2 复核确认无悬空变更

模型真实调用、闸门真实执行，重录内容会变——这是实录的特性不是缺陷。复录管线与参数见 `tools/record-demo.sh` 头注释。

## 六种翻车，六个机械回答

| Agent 怎么坏                                     | harness 怎么接                                                                                 |
| ------------------------------------------------ | ---------------------------------------------------------------------------------------------- |
| **虚报完成**："测试已通过"，实际没跑             | 任务收尾（收口）一条命令把交付前的六道检查全跑完（`deliver.sh`）；想不停机直接收工，停下前被强制补验；你随时亲手复跑同一条命令对账退出码 |
| **规则遗忘**：上下文一长，AGENTS.md 里的约束失效 | 每轮对话注入验证状态；8 个内置 skill（propose、修 bug、评审这类固定流程，放在 `.pi/skills/`）按固定步骤走，不靠自觉                                          |
| **约束规避**：嫌流程慢就绕过去，还编出理由       | 禁区命令在 `tool_call` 当场拦截；待确认清单没逐条给你答复，源码文件根本不让编辑（HC-GATE）     |
| **自审放水**：自己写码、自己评审、自己打勾       | qa / code-reviewer 只读子代理交叉验证"自述 vs 证据"，产出者不等于验收者                        |
| **坑反复踩**：上次修好的问题，这次换个马甲再来   | 说一声"记坑"，检测命令自动注册进验证矩阵（项目那份验收命令清单，`.harness/checks.tsv`）——同类问题复发即构建失败                               |
| **出事靠考古**：上线后功能坏了不知从哪查，排查步骤只存在于当初某段会话里 | 规格强制带 Diagnostics 节——"坏了查哪、跑什么命令"在代码落盘前钉死，缺节或空节 deliver 直接阻塞交付；排查命令随任务归档进文档，下一个人照着查 |

## 特点

- **编程可靠性**：先写会失败的测试是硬闸门（缺验收测试文件，收口直接阻塞）；两道人工审批（方案批一次、交付批一次）都在人的位置上；交付报告固定四段（完成了什么 / 改了哪些文件 / 验证证据 / 未能完成什么），禁止静默跳过
- **出事后回得去**：每回合自动快照，`/restore` 可回任何一步；验证指纹（验证通过时留下的内容签名，改动后失效）与任务归档留下全程证据链，收口对账不用考古 git log
- **坏了知道怎么查**：Diagnostics 节是规格的强制槽位——"这个功能上线后坏了查哪、跑什么命令"先于代码写定；deliver 机械校验节的存在性（缺失/空节=阻塞交付），排查命令随任务归档沉淀，后人接手不用考古
- **换语言，不换机制**：验证矩阵只认"命令 + 退出码"；引擎自己被一道专门检查盯着（名叫 `lang-neutral`）：引擎脚本里出现任何具体语言的命令就判失败——所以 Shell、Go、JS 项目跑的都是同一套
- **装机便宜**：一行命令、零第三方依赖、幂等、不动你任何既有文件；MIT

机制总图见 [docs/harness-design.md](docs/harness-design.md)；三类判定来源各有专文——验证命令矩阵（checks.tsv）、必交测试存在性（required-files.txt）、踩坑复发检测（memory.tsv）：[checks](docs/checks-design.md) · [required-files](docs/required-files-design.md) · [memory](docs/memory-design.md)。

**想弄明白"凭什么"——配套在线书籍**：[《AI 编码的真相：不是模型不够强，是流程缺了位》](https://gcc2ge.gitbook.io/ai-bian-ma-de-zhen-xiang-bu-shi-mo-xing-bu-gou-qiang-shi-liu-cheng-que-le-wei)。本书是这套 harness 的理论版，用一条「纸面网格交易机器人」主线把同一套机制讲透：第 1–2 章讲四个结构性缺陷与"换更强模型不是解药"（对应上文翻车表），第 3–9 章讲四段接力六步落地（知识库、grill-me、任务分解、三段式、契约先行、实证更新知识），Part 3 讲复利 / 控制权 / 退场三条弧线，第 13 章诚实交代这套流程保证不了什么。免费在线阅读，全书路径与术语表见[扉页](https://gcc2ge.gitbook.io/ai-bian-ma-de-zhen-xiang-bu-shi-mo-xing-bu-gou-qiang-shi-liu-cheng-que-le-wei/readme)。

## 安装

前提：目标项目是 git 仓库；pi ≥1.5.2；node ≥22.6（仅 `.ts` 语法闸门需要）。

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

从需求转规格到归档的五层工序（需求转规格→拆任务→编排执行→验证闭环→工程保障，USAGE 里逐层展开）、完整时间线与边界说明，见 [USAGE.md](USAGE.md)；定制细节以 `.harness/` 各配置文件头注释为唯一出处。

## 凭什么信这套闸门不是摆设

- **55 组验收测试钉的是拦截行为**，包括防假绿反例：一个恒退出 0 不干活的检查，本身会被判失败
- **本仓库自己就跑在这套机制上**：每次提交都走两道审批、deliver 全绿；CI 只有三行，跑自己的全量闸门。文档承诺的行为，就是这个仓库每天执行的行为

## 诚实的边界

防的是无意违规，不是恶意对抗：拦截是减速带不是沙箱，兜底靠退出码和独立验收。数值类阈值是经验值，不是定律。`npx` 入口意味着信任 npm registry 的发布完整性（拉取即执行安装器）；更重的供应链场景走 clone 备用路径，脚本先读后跑。详见 [SECURITY.md](SECURITY.md)。

## 项目状态

Roadmap：go / node / python 三套起点模板、会话内自动 onboarding——进度见 [ROADMAP](.harness/tasks/ROADMAP.md) 与 good-first issues。参与方式与合入标准见 [CONTRIBUTING.md](CONTRIBUTING.md)，提问用 Discussions / Issues。

## License

MIT
