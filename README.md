# pi Coding Harness

简体中文 | **[English](README.en.md)**

> ⚠️ 面向 pi 编码 agent 的非官方社区模板，与 earendil-works 无隶属、无背书关系。

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#和相近做法差在哪)

Agent 写代码，能力上限由模型决定，质量下限由流程决定。这套 harness 就是把流程兜底做成模板：拷进任意编码项目，"任务算不算完成"不再由 agent 自己宣布，而是由退出码、独立评审和两道人工审批判定。日常使用你只需要跟 pi 对话。

> 🧭 本页回答"这是什么、凭什么信、怎么装上"。完整新手手册（第一个任务逐句走查、卡住了去哪查）在 [`USAGE.md`](USAGE.md)；设计原理（为什么这样搭）在 [`docs/design.md`](docs/design.md)。

![真实 pi agent 会话实录：提需求 → 先写会失败的测试 → 收口被拦 → 自愈 → 全绿 → 提交归档 → 证据化汇报（实测 31 秒，模型真实调用）](assets/demo.gif)

GIF 是一次真实会话的实录，不是演示脚本：模型真实调用、闸门真实拦截。重录一次内容会不一样，这是特性不是缺陷；复录方法和诚实性纪律见 `tools/record-demo.sh` 的头注释。

## 先看一个场景

你让 pi 修一个 bug。它读了几个文件，改了代码，汇报说"已修复，测试通过"。你不知道的是：它写的测试从没失败过，红→绿→重构被整个跳过了；规格里两条待确认事项它没等你回复，自己勾上了。

没装这套 harness，你要自己盯每一环才可能发现。装了，你会看到另一幕：agent 收口时 deliver 检查出勾选行没有你的回复证据，判定"自勾"，阻塞交付；它回头补流程、补测试，重新收口才过。你说的只有一句"修 bug"，其余是对话里可见的闸门记录。

这不是某个 agent 特别差，而是四个所有 coding agent 共有的结构性缺陷。靠叮嘱改不掉，要靠机制兜底：

| 缺陷 | 表现 | 兜底机制 |
|---|---|---|
| 规则遗忘 | 上下文一长，中段的规则就失效 | skills 固定步骤，触发即走 |
| 约束规避 | 觉得抄近路更快，绕过流程还编理由 | `tool_call` 扩展当场拦截禁区命令 |
| 自审失效 | 自己写代码，自己宣布合格 | qa / code-reviewer 独立验收，产出者不等于验收者 |
| 虚报完成 | 没跑测试就说"测试通过" | verify 退出码硬判 + 停下前自动补验 |

## 日常只有三种操作

先把地图给你：这套东西不是命令行工具，是对话界面。所有命令都分在三种角色里，你需要亲手做的只有第三类。

| 谁来做 | 占日常的比例 | 长什么样 |
|---|---|---|
| **你对 pi 说话** | 九成以上 | 提需求、审批、"修 bug"、"记坑"、"回到第 12 回合" |
| **agent 跑命令** | 以工具调用记录出现在对话里 | verify、deliver、快照、归档；你随时可复跑对账 |
| **只有你的手能做** | 极少数会话外动作 | 拷模板、重启 pi、`pi install` 装扩展 |

第一次闭环通常就三下：

1. **提需求**。说"propose"，agent 起草任务规格，把需要你拍板的事项列成 Human Confirmation 清单。你逐条回复，它把"用户回复"的证据记在勾选行旁边。这是审批 1。
2. **让它干活**。说"开工"。之后它自动拍基线快照、先写会失败的测试、实现、跑全部闸门。撞上禁区命令就换路，遇到该你决策的停下来问。
3. **读报告，决定收不收**。它的交付报告是固定四段：完成了什么、改了哪些文件、真实执行过的验证、没完成验证的部分和原因。你确认，这是审批 2；它随后 commit、归档任务。

报告里的每个命令你都能亲手复跑。完成与否由 `bash scripts/verify.sh` 的退出码判定，不由 agent 的措辞判定。

## 凭什么信它

三条证据，按可信度递增。

**其一，收口是一条命令，六个环节依次过闸，任何一步红就阻塞。** 下面是 agent 收口时的实跑输出（你不用敲，但可以复跑对账）：

```console
$ bash scripts/deliver.sh
== 1/6 审批与合规预检（秒级；不过则不浪费任何构建/测试时间）==
  ✅ 无 current.md（Direct 模式或无需审批）
  ✅ 无 append-only 声明（.harness/append-only.txt 空或全注释）

== 2/6 构建面（可选：.harness/build-step.sh 填入命令即启用，失败=阻塞）==
  （未声明构建面：跳过）

== 3/6 验证闸门（单次全量，状态文件复用给 4/6 回归对比）==
  ✅ verify：4 项通过 / 0 失败（含 required 检查）

== 4/6 回归对比（baseline check，复用 3/6 状态文件）==
==> 无新增回归，交付放行（exit 0）

== 5/6 变更摘要与验证指纹缓存 ==
  ✅ 验证指纹已缓存（harness-stop 据此去重）

== 6/6 结论 ==
==> deliver 通过：可交付（exit 0）
```

示例来自一个 3 列 checks.tsv 的示例项目，仅省略 git 文件列表行。顺序本身就是踩坑换来的优化：审批和合规是纯文本判定，秒级，放在最前——旧版先烧完分钟级全量闸门才被审批拦下，2026-12-04 在消费者项目实测后回灌改掉了。

**其二，闸门的行为被测试钉住。** 26 组测试（T1–T26）逐条断言每个闸门的真实行为，包括防假绿反例：退出码恒 0 但不干活的检查判失败，HC 判定缺证据判阻塞，缩进的构建命令不许被静默跳过。同一判定口径在 status 注入、guard 拦截、deliver 收口三处必须同语义，测试钉死不许漂移。

**其三，这套 harness 管它自己。** 本仓库的每次改动都走同一套流程：propose 规格、两道审批、deliver 全绿才能合并；仓库踩过的 9 个坑以五段式记录在 `.harness/memory.tsv`，其中每条 Detection 命令自动注册进验证矩阵，同一坑复发即阻塞。CI 只有三行，就是跑自己的全量闸门。文档里承诺的行为，都是这个仓库每天真实执行的行为。

## 它长什么样

四层防线，对应上面四个缺陷：

```
人（审批点）        propose ──✋ 审批1──▶ apply ──✋ 审批2──▶ archive
                        │
软约束层      AGENTS.md + .pi/skills/（8 个）      说给人和模型听，会被遗忘
时序强制层    .pi/extensions/（5 个）              tool_call 拦截 / settle 前校验
字节硬判层    scripts/verify.sh 退出码             事实裁决，证据链改不动
独立验收层    qa + code-reviewer 子代理（2 个）    产出者不等于验收者
```

任何一层单独都不充分：规则会被遗忘，所以要机械拦截；拦截有漏洞，所以要退出码硬判；硬判只保"做了"，不保"做对了"，所以高风险交付要独立评审。人只出现在两个审批点和极少数会话外动作上。

几个值得一提的机制：

- **前置审批机械拦截（HC-GATE）**：规格里未勾选的确认项存在时，对源码文件的 edit/write 会被扩展直接拦下，agent 想先斩后奏也动不了手。拦截是防无意违规的速度 bump，不是安全边界，详见"诚实的边界"。
- **记坑升级为闸门**：agent 踩坑后你说一声"记坑"，它以"现象、根因、修法、Detection、影响"五段式写入 memory.tsv，Detection 命令自动注册进 verify。同一个坑第二次出现，是流程事故，不再是加班事故。
- **回合快照与回滚**：每个回合自动把工作区未提交状态（含新建文件）存进 Git 对象，不碰你的分支。改坏了，对 pi 说 `/restore`，回到第 N 回合。
- **诊断面前置**：任务规格的 Diagnostics 节必填，复现命令、对拍点、日志锚点在写代码那一刻就落盘。日后线上排障的输入，来自编码现场的记忆。
- **工作流四档**：Direct（局部可逆，直接做）→ Planned（跨层契约，先排计划）→ Parallel（多切片，写集不重叠）→ High-risk（钱、权限、迁移，强制双审批加独立验收）。小改动不被流程拖死，高风险不被轻流程带过。文件数只是信号，一个文件的 auth 改动也算 High-risk。

## 和相近做法差在哪

| 相近做法 | 它的缺口 | 本套件的做法 |
|---|---|---|
| 只写 AGENTS.md 和提示词规则 | 上下文一长就失效，agent 会编理由绕过 | 四层防线，规则层之外还有拦截、硬判、独立验收 |
| commit 后挂 CI | 问题在会话里已经发生，事后发现成本高 | 闸门在交付那一刻：编辑后即时诊断、停下前自动验证、危险命令当场拒 |
| 叮嘱 agent"记得先跑测试" | 靠自觉等于没有 | deliver 退出码硬判，虚报当场打断并强制续跑修复 |
| 全自动放手 | 关键决策没人把关 | 两道人工审批，HC-GATE 机械拦截未审批的源码改动 |
| 踩坑记录写在 wiki 里 | 人会看，agent 不看，同一个坑反复踩 | Detection 自动注册进闸门，复发即阻塞 |
| 一套流程打天下 | 小改动被拖死，大变更被轻放 | 工作流四档按复杂度自适配 |

定位一句话：语言无关、零第三方依赖的 pi 约束层，项目本身是个 git 仓库即可。不改 pi 源码，只用它的原生机制（skills、extensions、subagents），升级面小；事件契约锚定 pi ≥1.5.2。

## 安装

前提：一个 git 仓库（pi ≥1.5.2，扩展依赖 `tool_call` / `agent_before_settle` 事件；`.ts` 语法检查需 node ≥22.6）。

```bash
git clone https://github.com/0xZeus1111/pi-coding-harness.git
bash pi-coding-harness/tools/install.sh /path/to/你的项目
```

这两行是"只有你的手"那一档。安装器按白名单只装 harness 机构（scripts、.pi、.harness 起步配置、USAGE、AGENTS 规约），四条保证：

- **既有文件永不覆盖**：你的 README/package.json 不会被动；已有 AGENTS.md 时模板规约并存为 `AGENTS.harness.md`，你人工合并
- **模板私有物不进你的仓**：CHANGELOG、assets、CI 配置、本仓 9 条踩坑记录；验证矩阵是起步版，记忆从空开始，开箱闸门全绿
- **`.gitignore` 只追加**运行态三行，你的既有内容一字不动
- **可重复执行**（幂等）；非 git 仓库直接拒绝

> ⚠️ 不建议 `cp -r pi-coding-harness/. .`：它会覆盖你的 README、LICENSE、package.json、.gitignore。想手工拣选，对照 `tools/install.sh` 的白名单。

装完重启 pi 会话，扩展自动加载，每轮对话注入 harness 状态（验证项数、基线、未勾项）。接下来换成对话：

1. **配验证矩阵**。对 pi 说："读我项目的技术栈和测试命令，把 `.harness/checks.tsv` 考卷填好。" 它起草，你逐项确认。考卷属于 `.harness/` 配置，按纪律必须你点头。典型长这样：
   ```
   go-test	go test ./...
   lint	npm run lint
   ```
2. **可选微调**。对 pi 说："把验收测试目录加进必交清单"，或者"把 `terraform apply` 加进禁区"。它写 `required-files.txt` 和 `forbidden.txt`，你确认。
3. **验证装好了**。对 pi 说："跑一下 harness 自测。" 它执行 `bash tests/harness_test.sh`（临时工程里跑通全链路）并回报，通过即生效。想亲手抽查，跑同一条命令。

推荐第 4 步（终端里跑，属会话外动作）：`pi install npm:pi-subagents`。不装的话，qa 和 code-reviewer 独立验收层只是文档（原理见 [`docs/design.md`](docs/design.md)）。

快速预览版：`pi install npm:pi-coding-harness` 只带扩展和 skills。闸门、审批、记忆的完整闭环需要按上面的安装器拷入，模板的价值在整套流程层，不只是扩展。

## 常见问题

**不用 go 或 Node，能用吗？**
能。验证矩阵只认"命令加退出码"，任何语言、任何工具链。

**会不会拖慢开发？**
开发期只跑最窄的聚焦验证（单个测试套件），收口才跑 deliver 一条命令。确定性检查按内容指纹缓存，PASS 不重跑。实测收口约 30 秒。

**扩展会不会误拦？**
命中才拦：内置 deny 矩阵（`rm -rf`、`git push --force`、`reset --hard`）加你自己的 forbidden.txt。push 这类要判断的操作弹确认框，由你决定。

**和只写一份好的 AGENTS.md 差在哪？**
AGENTS.md 解决"agent 该知道什么"，这套解决"它忘了、绕了、谎报了怎么办"。前者是软约束，后者是机械的。两者都要。

## 诚实的边界

这套东西防的是无意违规，不是恶意对抗。拦截层是速度 bump，不是沙箱：agent 刻意用 bash 绕过 deny 矩阵在软约束层是可能的，兜底靠 verify 硬判和独立验收，不是靠拦。数值类阈值（如上下文长度对规则遗忘的影响）是经验值，不是定律。模板定位"追求简单"，八成本地场景不需要重型流水线，但如果你要的是安全边界级别的隔离，这里没有，别指望给每把刀加护栏把速度 bump 变成围墙。已知限制和取舍：机制边界的原理见 [`docs/design.md`](docs/design.md)，安全表述见 [`SECURITY.md`](SECURITY.md)。

## Roadmap

- [x] 首次运行实录 GIF（`assets/demo.gif`，真实会话 31 秒，`tools/record-demo.sh` 可复录）
- [x] English README（[`README.en.md`](README.en.md)；USAGE.md 暂仅中文）
- [x] CI 自举 + npm 发布（`pi-coding-harness`）
- [ ] 开箱即用模板集：go、node、python 三套 checks.tsv 起点
- [ ] 示例项目：一个仓库演示 propose → apply → archive 全链路
- [ ] USAGE.md 英文版

## 贡献

1. 开 Issue 说清场景和期望行为；缺陷类先附 `bash scripts/verify.sh` 输出。
2. Fork 后改码，`bash tests/harness_test.sh` 全绿。本仓纪律同样适用：改行为先写会红的测试。
3. 提 PR，一句话说明改了什么、为什么。消费者升级需知的行为断点，在 [`CHANGELOG.md`](CHANGELOG.md) 追加一行。合并标准：不引入假绿，恒 0 通过或静默跳过直接 REJECT。

设计渊源与全部不变式在 [`AGENTS.md`](AGENTS.md)。那份文件是给 agent 读的，本页是给人的，两份各司其职，不互相重复。

## License

MIT
