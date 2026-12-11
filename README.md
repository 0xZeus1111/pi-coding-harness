# pi Coding Harness

简体中文 | **[English](README.en.md)**

*面向 pi coding agent 的非官方社区模板，与 earendil-works 无隶属、无背书关系。*

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#和相近做法差在哪)

Agent 汇报"测试通过"时可能根本没跑测试。这套模板把"算不算完成"变成机器判定：退出码、独立评审、两道人工审批，不由 agent 的措辞决定。装好之后，你日常只需要跟 pi 对话。

![真实 pi agent 会话实录：提需求 → 先写会失败的测试 → 收口被拦 → 自愈 → 全绿 → 提交归档 → 证据化汇报（实测 31 秒，模型真实调用）](assets/demo.gif)

GIF 是一次真实会话的实录，不是演示脚本：模型真实调用、闸门真实拦截，重录内容会变——这是特性不是缺陷。复录方法见 `tools/record-demo.sh`。

## 你会得到什么

- **虚报完成直接拦住**：收口是一条命令按 fail-fast 顺序过六道闸，任何一步红即阻塞（环节与真实输出见 [USAGE.md](USAGE.md) §2.3 走查）；agent 忘了收口，停下前还会被自动补验。报告里每个命令你都能亲手复跑对账。
- **规则遗忘、抄近路变难**：每轮对话注入验证状态，8 个 skill 按固定步骤走，禁区命令在 `tool_call` 当场拦截；确认清单没答完，源码编辑直接被拦（HC-GATE）。
- **踩坑变成闸门**：说一声"记坑"，五段式入库（字段定义单源在 `scripts/memory.sh` 头注释），Detection 命令自动注册进验证矩阵——同一个坑第二次出现是流程事故，不再是加班事故。
- **高风险交付有独立验收**：qa / code-reviewer 两个只读子代理交叉验证"自述 vs 证据"，产出者不等于验收者。

四条防线兜的是 coding agent 的四个结构性缺陷（规则遗忘 / 约束规避 / 自审失效 / 虚报完成）。完整机制见 [docs/design.md](docs/design.md)，逐句走查见 [USAGE.md](USAGE.md)。

## 三分钟跑起来

前提：目标项目是 git 仓库；pi ≥1.5.2；node ≥22.6（仅 `.ts` 语法闸门需要）。

```bash
npx -y pi-coding-harness /path/to/你的项目
```

一行命令从 npm 拉完整安装包并装入你的项目，无需 clone（离线/内网备用行：clone 本仓后 `bash pi-coding-harness/tools/install.sh /path/to/你的项目`，与 npx 入口同源同语义）。安装器只拷 harness 机构，**不动你任何既有文件**（你自有的 AGENTS.md 会并存为 `AGENTS.harness.md` 供人工合并），幂等可重跑，非 git 仓库直接拒绝。别用 `cp -r` 全拷——它会覆盖你的 README 和 package.json。

之后全是对话（重启 pi 会话）：

1. **配考卷**："读我项目的技术栈和测试命令，把 `.harness/checks.tsv` 填好。" 它起草，你逐项确认——验证矩阵必须你点头。
2. **提需求**："propose：\<你的需求\>"。六段式规格 + 待确认清单，你逐条回复后才开工（**审批 1**）。
3. **干活**："开工"。自动拍基线、先写会失败的测试、收口跑六道闸门，交来固定四段报告。
4. **验收**：报告可信的凭据是你能亲手复跑 `bash scripts/deliver.sh` 看退出码。确认即"通过，提交并归档"（**审批 2**）。

安装保证逐条明细、第一个任务完整走查、卡住排障：[USAGE.md](USAGE.md)。

## 凭什么信这套闸门不是摆设

- **32 组验收测试钉的是行为**：每个闸门的拦截与判定都有断言，包括防假绿反例（恒 0 不干活的检查判失败、HC 缺证据判阻塞）。HC 判定单源在 `scripts/tasklist.sh --audit`，deliver 与 harness-guard 均为调用方；口径契约在其头注释，等价矩阵（旧三实现逐格采样钉住）由测试钉住。
- **本仓库自己就跑在这套机构上**：每次提交都走 propose、两道审批、deliver 全绿；CI 只有三行——跑自己的全量闸门。文档承诺的行为，就是这个仓库每天执行的行为。

收口时的真实输出长什么样，走查在 [USAGE.md](USAGE.md) §2。

## 和相近做法差在哪

| 相近做法 | 缺口 | 本套件 |
|---|---|---|
| 只写 AGENTS.md 和提示词规则 | 上下文一长就失效，agent 会编理由绕过 | 规则层之外还有拦截、硬判、独立验收 |
| commit 后挂 CI | 问题在会话里已发生，事后发现贵 | 编辑后即时诊断、停下前自动补验、危险命令当场拒 |
| 叮嘱"记得先跑测试" | 靠自觉等于没有 | deliver 退出码硬判，虚报强制续跑修复 |
| 全自动放手 | 关键决策没人把关 | 两道人工审批 + HC-GATE 机械拦截 |
| 踩坑记在 wiki 里 | 人会看，agent 不看，坑反复踩 | Detection 自动注册进闸门，复发即阻塞 |

定位一句话：语言无关、零第三方依赖的 pi 约束层。不改 pi 源码，只用它的原生机制（skills、extensions、subagents），升级面小。

## 它长什么样

```mermaid
flowchart TB
    P["propose"] -- "✋ 审批 1" --> A["apply"] -- "✋ 审批 2" --> R["archive"]
    subgraph defense["四层防线（全程关在笼子里，逐层兜底）"]
        direction LR
        L1["软约束层<br/>AGENTS.md + .pi/skills/（8 个）<br/>说给人和模型听，会被遗忘"]
        L2["时序强制层<br/>.pi/extensions/（5 个）<br/>tool_call 拦截 / 停下前补验"]
        L3["字节硬判层<br/>scripts/verify.sh 退出码<br/>事实裁决，证据链改不动"]
        L4["独立验收层<br/>qa + code-reviewer 子代理（2 个）<br/>产出者不等于验收者"]
    end
    A --- defense
```

此图是简版。完整总图（四层防线对四个缺陷、逐层兜底链）与"任何一层单独都不充分"的论证，以 [docs/design.md](docs/design.md) §2 为唯一出处。

## 常见问题

**不用 go/Node 能用吗？** 能。验证矩阵只认"命令 + 退出码"，任何语言、任何工具链。

**会不会拖慢开发？** 开发期只跑最窄的聚焦验证，收口才跑 deliver 一条命令，确定性检查按指纹缓存。实测收口约 30 秒。

**和装 `pi install npm:pi-coding-harness` 什么关系？** 那条命令只把扩展和 skills 挂进 pi 会话（快速预览）；完整闭环——把闸门、审批、记忆的机构文件装进你的项目——就是上面那一行 `npx`，同一个 npm 包，不用 clone。另推荐装 `pi install npm:pi-subagents`，不装则独立验收层只是文档。

## 诚实的边界

这套东西防的是无意违规，不是恶意对抗：拦截是速度 bump，不是沙箱，刻意绕路时兜底靠退出码和独立验收。数值类阈值是经验值，不是定律。`npx` 入口意味着信任 npm registry 对发布物的完整性（拉取即执行安装器脚本）；更重供应链可审计的场景走 clone 备用路径——脚本先读后跑。边界原理见 [docs/design.md](docs/design.md)，安全表述见 [SECURITY.md](SECURITY.md)。

## Roadmap

- [x] 首次运行实录 GIF + 可复录管线（`tools/record-demo.sh`）
- [x] English README + npm 发布 + CI 自举
- [x] 白名单安装器（v0.1.2，替代 `cp -r`）
- [x] npm 一行安装入口（npx 薄壳转发安装器，两条安装路径收敛为主路径一条；v0.1.3 已发布生效）
- [ ] 会话内自动 onboarding：扩展检测到项目未装机构时提示一行安装
- [ ] 开箱即用模板集：go、node、python 三套 checks.tsv 起点
- [x] 示例项目：一个仓库演示 propose → apply → archive 全链路（[pi-harness-example](https://github.com/0xZeus1111/pi-harness-example)：npx 一行装机 → 真实工单全程留痕，五锚点导览）
- [ ] USAGE.md 英文版

## 贡献

1. 开 Issue（或用 Discussions）说清场景和期望行为；缺陷类先附 `bash scripts/verify.sh` 输出。
2. Fork 改码，`bash tests/harness_test.sh` 全绿——本仓纪律同样适用：改行为先写会红的测试。
3. 提 PR，一句话说明改了什么、为什么；行为断点在 [CHANGELOG.md](CHANGELOG.md) 追加一行。

完整合入标准（merge bar）与提问渠道见 [CONTRIBUTING.md](CONTRIBUTING.md)。

设计渊源与全部不变式在 [AGENTS.md](AGENTS.md)——那份给 agent 读，本页给人读，各司其职。

## License

MIT
