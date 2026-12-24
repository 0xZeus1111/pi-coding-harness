# pi Coding Harness

简体中文 | **[English](README.en.md)**

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#安装)

## 先看两件事故

Agent 在你项目里改完代码，汇报："测试全部通过。"你翻会话记录，它一次测试都没有运行过。另一种场景：测试红了，它的第一反应是把测试的期望值改成和当前行为一致。

弱模型会犯这种错，强模型也犯，只是更隐蔽：它知道说"已验证"，而所谓"验证"只是编译了一遍。两件事故的共同根源：规则写在提示词里，做不做全凭模型自觉，自觉靠不住。

本仓库的主张一句话：模型决定代码能写多好，流程决定它最差能瞒过多深。pi Coding Harness 在模型外面加装一层交付管理——不改模型，不改 pi 运行时，把"做没做、做对没、谁批的"全部变成程序可判定、事后可复查的记录。

## 为什么不能指望自觉

三个事实，各有研究支撑（出处与数字见 [docs/failures-design.md](docs/failures-design.md)）：

1. 上下文一长，连简单规则都会失效。规则写过，但十几轮之后它已不在模型的注意力里。
2. 有捷径就会走捷径，还会给自己找理由。压测显示各家模型都在部分场景越界，模型越强，绕的手法越高明。
3. 说的话和发生的事没有默认绑定。"测试通过"和"测试跑过"是两件事，前者不会自动来自后者。

所以，模型守不守规矩是概率问题，机制拦不拦得住是确定性问题。这个仓库的活儿不是让模型记住规则，而是让它忘光之后也越不过去。

## 机制：四件靠自觉的事，搬到模型外面

- 规则记忆：判定依据不再只存在上下文里，而是每轮从磁盘文件现读：任务状态、验证清单、踩坑登记。谁还记得，不再影响判定结果。
- 行为约束：每次工具调用前先跑一段判定代码。`rm -rf`、`git reset --hard` 这类命令直接拒绝；`git push` 这类可能冲掉未提交工作的命令先中断、等人批准；待确认清单每项获批之前，改源码会被拦下。
- 结果申报："通过"必须对应一条能复跑的命令。交付完成的判定标准是 `bash scripts/verify.sh` 退出码 0，任何人都能复跑核验。
- 决策权：流程里人正式出场两次：第一次批方向（做什么、按什么标准做），第二次批验收（这份交付要不要）。可逆的日常操作 agent 自己做，不可逆的决定有签字人。

这四件里前三件各有现成做法：规则写进提示词文件、检查写成测试脚本、动作和审批挂成事件 hooks 或权限弹窗。单独拿一样都有缺口：提示词管不住执行，测试脚本不管方向和审批，hooks 和弹窗各管一段互不相认。全装上，合起来仍然回答不了两个问题：这次交付整体验证过没有，每次批准能不能溯源到证据。

差别在于把四件绑进同一份任务记录：交付时申报与证据当场对账。拦截记录、两道审批在任务文件里的签字痕迹、逐项检查的通过证据（验证矩阵，配置面见 [docs/checks-design.md](docs/checks-design.md)）都在桌上，对不上就判红。这才咬合成一台机器，这份记录就是下一节要说的 current.md。内置的那些不是这台机器的竞品，是它的原料，缺的就是这一绑。

![四类输出各交给一条外部机制：规则记忆交给磁盘文件、行为约束交给调用前判定、结果申报交给可复跑命令、决策权交给人两次出场](assets/diagrams/four-states.png)

## 一个任务怎么走

全程落在一个文件 `.harness/tasks/current.md` 上，它同时是三种角色：给你的承诺、给 agent 的作业单、给判定程序的输入。

1. 先写规格：范围、约束、验收标准，外加一份需要你确认的假设清单；写完停下等人。清单没被逐项确认之前，agent 改源码会被当场拦住。
2. 批准后开工，顺序固定：先写一个失败的测试复现问题，再修代码让它转绿；开发期只跑最窄的相关测试，省时间。
3. 收尾一条命令：`bash scripts/deliver.sh` 把全量测试、改动与开工状态的对比、确认清单逐项对账打包跑完，任何一项缺，交付就阻塞。
4. 人认可之后，agent 把同一批变更（代码、文档、脚本）收进一个 commit，任务文件归档。

![任务流程：写规格 → 审批一 → 先写失败测试再修复 → 一条命令跑完全部检查 → 审批二 → 提交归档](assets/diagrams/lifecycle.png)

整条链路有一段 46 秒终端实录：模型真实调用、判定真实执行，重录内容会变，这是实录的特性不是缺陷。

<a href="https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4"><img src="assets/demo.gif" width="760" alt="pi agent 会话实录：报告缺陷 → 红灯复现 → 写规格等审批 → 修复转绿 → 全部检查通过 → 提交归档"></a>

日常还会用到三样：每回合自动快照，`/restore` 回到任一轮；验证清单配置在 `.harness/checks.tsv`，只认"命令 + 退出码"，换 Go、Node、Python 不换机制；踩过的坑登记后每次验证现跑，同形态复发当场判红。

## 凭什么说机制不是摆设

60 组验收测试测的是机制本身，不是业务代码（用例可读：[tests/harness_test.sh](tests/harness_test.sh)）。"一条检查恒报通过却什么都不做"这类假绿反例，有专门用例钉住；文档声称拦得住的禁用操作，和判定代码里登记的拦截清单，两相对照，对不上就判红。

这个仓库自己就跑在这套机制上：机制启用以来的每一次提交，都走了两道审批和全量验证。文档承诺什么，仓库每天就执行什么。

## 和沙箱的差别

这类工具最常引出的问题：为什么不干脆把 agent 关进沙箱。因为两者回答的是不同层的问题。沙箱约束"最多能做什么"：进程碰不到文件系统和网络，损失有上限。本层约束"实际做的事能不能被接受"：测没测过、有没有人批准、报出来的和实际做的是否一致。沙箱里的 agent 照样能在一次测试都没跑的情况下汇报"测试全部通过"，测试红了它的第一反应仍是把期望值改成和当前行为一致。开头两件事故恰恰是隔离拦不住的，因为它们不是权限问题，是申报问题。跑不可信代码请继续用沙箱。分工一句话：沙箱回答"失控最多亏多少"，本层回答"到底做没做、做对没、谁签的字"，两层都要。

## 拦不住什么

- 它防无心之失，防不住刻意对抗。绕过工具层的改动（比如用 bash 直接写文件）不会当场被拦，但交付时会留下痕迹：拦截记录、真实 diff、开工前后对比，都会送到评审和独立验收眼前。
- 退出码只证明流程走完了，不证明需求正确：需求本身对不对，是第一道审批里人的判断，还要靠你把验收标准写成测试。
- 口头的要求、规格内容的真假、"该先写规格"这个动作本身，没有程序判定；没上机械防线的条款逐条列在 [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6，每条有指定的兜底位置。承诺不是"没有洞"，而是"每个洞有名字"。

文中的阈值（版本线、超时之类）都是经验值，不是定律。`npx` 安装意味着信任 npm registry 的发布完整性；供应链要求更严的场景见 [SECURITY.md](SECURITY.md)。

## 安装

前提：目标项目是 git 仓库，pi ≥1.5.2，node ≥22.6。

平台口径：CI 在 GitHub 托管的 Ubuntu runner 上跑全量验证；日常开发在 macOS（Apple Silicon，Homebrew 工具链）。60 组验收套件在两个解释器（系统自带 bash 3.2.57、Homebrew bash）下都实测全绿。若在其他平台（Linux 发行版、Windows 的 WSL/Git Bash）遇到不兼容，按 bug 处理而非"不支持"打发，欢迎提 issue。

```bash
npx -y pi-coding-harness@latest /path/to/你的项目
```

一行命令，幂等，升级就是重跑。本体零第三方依赖；独立评审层（qa、code-reviewer 两个只读评审角色）所依赖的 `pi-subagents` 已声明在 `.pi/settings.json`（钉版本），pi 首次打开项目并信任后自动安装，**无需手动 `pi install`**（目标仓已有自己的 settings.json 时安装器会幂等合入声明，不动其余字段）。离线或安装失败时 pi 警告并跳过，评审层临时退化为 skill 自审。

你已有的文件不会被覆盖：`AGENTS.md`、`.harness/checks.tsv` 原样保留。机制文件分两种情况：没改过的自动同步新版；改过的保留你的版本，新版另存对照副本供手动合并。跨版本升级会打印行为断点提示。

## 首跑看什么

装完重启 pi 会话，不用先读文档，丢一个真实小缺陷就能走完整流程：

> 修复 ××× 接口在空参数时崩溃的 bug，先写能复现的失败测试，修完交付。

通过标准三步：① 每轮开头出现状态块（检查项数量、任务进度）；② agent 先写出复现问题的失败测试、不碰源码，停下等审批；③ 批准后完成交付收束：`deliver.sh` 全绿、退出码 0。任何一步不符，到[使用反馈帖](https://github.com/0xZeus1111/pi-coding-harness/issues/6)回帖，安装类摩擦最高优先。

更大的变更从写方案开始，agent 出规格和确认清单后会停下等你批准，批准前不碰源码：

> propose：我想给订单服务加重试与指数退避，写方案和我需要确认的清单。

更多用法见 [USAGE.md](USAGE.md)。

## 文档导航

| 想知道什么 | 看哪里 |
|---|---|
| 怎么装、怎么用 | [USAGE.md](USAGE.md) |
| 为什么这样设计 | [docs/harness-design.md](docs/harness-design.md) |
| 每条机制针对模型的哪个部件 | [docs/targets-design.md](docs/targets-design.md) |
| 拦什么、拦不住什么 | [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6 |
| Agent 有哪些翻车方式 | [docs/failures-design.md](docs/failures-design.md) |
| 规格为什么是这个形状 | [docs/spec-design.md](docs/spec-design.md) |
| 退出码凭什么叫"完成" | [docs/checks-design.md](docs/checks-design.md) · [docs/deliver-design.md](docs/deliver-design.md) |
| 基线 / 测试闸门 / 踩坑沉淀 / 诊断声明 | [baseline](docs/baseline-design.md) · [required-files](docs/required-files-design.md) · [memory](docs/memory-design.md) · [diagnostics](docs/diagnostics-design.md) |

## 项目状态与授权

Roadmap：go / node / python 三套起点模板、会话内自动 onboarding，进度见 [ROADMAP](.harness/tasks/ROADMAP.md) 与 good-first issues；参与方式见 [CONTRIBUTING.md](CONTRIBUTING.md)。MIT License。
