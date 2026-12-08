# pi Coding Harness

简体中文 | **[English](README.en.md)**

> ⚠️ 面向 pi 编码 agent 的非官方社区 harness 模板——与 earendil-works 无隶属、无背书关系。

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#特色和在相近做法差在哪)

**拷进任意编码项目，pi 写的代码从此"能不能算完成"由机器判定，不由它自己说。** 质量下限靠流程兜底，不靠模型自觉——`bash scripts/verify.sh` 退出码为 0 才算交付。

> 🧭 完整新手手册见 [`USAGE.md`](USAGE.md)（安装 → 配置 → 日常流程 → FAQ）。本文只讲到你能跑起来、并看懂它凭什么可信。

![真实 pi agent 会话实录：提需求 → agent 复现红 → HC 证据 → 修复 → deliver 拦截自愈 → 全绿 → commit+归档 → 证据化汇报（实测 31s，模型真实调用）](assets/demo.gif)

> GIF 由 `tools/record-demo.sh` 实录生成（真实模型调用、真实闸门拦截；重录内容随 agent 行为变化——诚实性纪律见脚本头注释）。

## 它防的是什么

你大概遇到过这种场景：Agent 读完 8 个文件、跑完测试，自信宣布"问题已修复"——`git diff` 一看，bug 还在，lint 被它改松了，还顺手润色了 README。这不是偶发，是四个**结构性缺陷**：

| 缺陷 | 现象 | 兜底层 | 载体 |
|---|---|---|---|
| 规则遗忘 | 上下文一长，中间规则失效 | 软规则 | `AGENTS.md` + `.pi/skills/`（8 个） |
| 约束规避 | 觉得 B 更快就绕过 A | 时序拦截 | `harness-guard` 扩展（deny 矩阵 + forbidden.txt） |
| 自审失效 | 自己写码自己判合格 | 独立验收 | `qa` / `code-reviewer` 子代理 |
| 虚报完成 | 没跑测试就说"测试通过" | 退出码硬判 | `verify.sh` + `harness-stop` 扩展 |

## 10 秒看效果

agent 收口时自动跑一条命令，六个环节依次过闸（全绿才能交付，任何一步红就阻塞；你可随时亲手复跑对账）：

```console
$ bash scripts/deliver.sh
== 1/6 审批与合规预检（秒级；不过则不浪费任何构建/测试时间）==
  ✅ 无 current.md（Direct 模式或无需审批）
  ✅ 无 append-only 声明（.harness/append-only.txt 空或全注释）

== 2/6 构建面（可选：.harness/build-step.sh 填入命令即启用，失败=阻塞）==
  （未声明构建面：跳过——按需填 .harness/build-step.sh，纯注释=未启用）

== 3/6 验证闸门（单次全量，状态文件复用给 4/6 回归对比）==
  ✅ verify：4 项通过 / 0 失败（含 required 检查）

== 4/6 回归对比（baseline check，复用 3/6 状态文件）==
当前失败项：
==> 无新增回归，交付放行（exit 0）

== 5/6 变更摘要与验证指纹缓存 ==
  ✅ 验证指纹已缓存（.harness/verify-cache，harness-stop 据此去重）

== 6/6 结论 ==
==> deliver 通过：可交付（exit 0）
```

以上为示例项目（3 列 checks.tsv）内 agent 收口时的实跑输出（非你要敲的命令，但可独立复跑验证），仅省略 git 文件列表行。顺序本身就是优化：审批/合规是纯文本判定，秒级前置——旧版先烧分钟级全量闸门才被审批拦下，回灌后不过预检不浪费任何构建/测试时间（2026-12-04 消费者项目实测依据，2026-12-08 回灌上模）。第 1 步是这套 harness 的性格：Agent 在规格里勾了 `[x]` 但拿不出「用户回复：」证据 → **判自勾，阻塞交付**。拦截靠的是机械校验，不是叮嘱。

上一节的 console 输出即收口环节的文字兜底；会话实录不设单独文字版——agent 行为每次录制都不同，钉死「文字版」反而是假兜底。

## 安装（3 步，clone 即跑）

> 快速预览（仅扩展+skills，非完整模板）：`pi install npm:pi-coding-harness`。闸门/审批/记忆的完整闭环需按下面拷入安装（模板价值在整套流程层，不只是扩展）。

```bash
git clone https://github.com/0xZeus1111/pi-coding-harness.git
cd <你的项目>
cp -r pi-coding-harness/. .      # 已有 AGENTS.md / .pi/ 请先备份合并，勿覆盖
```

1. **配验证矩阵**——对 pi 说："读我项目的技术栈和测试命令，把 `.harness/checks.tsv` 考卷填好"（agent 起草、你逐项确认：考卷属 `.harness/` 配置，按纪律必须你点头）。典型行：
   ```
   go-test	go test ./...
   lint	npm run lint
   ```
2. **可选微调**——对 pi 说："把验收测试目录加进必交清单" / "把 `terraform apply` 加进禁区"（agent 写 `.harness/required-files.txt` / `.harness/forbidden.txt`，你确认）。
3. **重启 pi 会话**（需 pi ≥1.5.2 的 `tool_call` / `agent_before_settle` 事件契约）——扩展自动加载，每轮注入 harness 状态（验证项数 / 基线 / 未勾项）。

推荐第 4 步（终端里跑，属 pi 会话外动作）：`pi install npm:pi-subagents`——不装则 qa / code-reviewer 独立验收层只是文档（见 USAGE 5.5）。

验证装好了——对 pi 说："跑一下 harness 自测"（agent 执行 `bash tests/harness_test.sh` 并回报）→ 通过即生效；想亲手抽查，跑同一条命令即可。

## 第一次闭环（日常就这三下）

```text
① 提需求："propose" 起草规格 → 逐条回复 Human Confirmation 清单（审批 1）
② 让 pi 干活：它自动拍快照、先写测试、跑闸门、被拦自愈
③ 读报告：四段结构+真实执行证据（审批 2）；存疑就自己跑 bash scripts/deliver.sh 对账
```

报告里的闸门命令全部可独立复跑——agent 说"完成"由退出码判定，不由它说了算，你随时可验证。完整流程走查见 [`USAGE.md`](USAGE.md) 第 3 节，照着打勾的清单在第 7 节。

## 特色：和"相近做法"差在哪

| 对比对象 | 它的问题 | 本套件的做法 |
|---|---|---|
| 只写 AGENTS.md / 提示词规则 | 规则是软约束，上下文一长就忘，agent 会"编理由绕过" | 三层不信任：软规则 + 字节级硬判（退出码）+ 时序级拦截（tool_call 事件），任何一层单独不充分 |
| 只在 commit 后挂 CI | 问题在会话里已经发生，事后发现成本高 | 闸门在**交付那一刻**：编辑后即时诊断（harness-diag）、停下前自动 verify（harness-stop）、危险命令当场拒（harness-guard） |
| 让 Agent"记得先跑测试" | 靠自觉 = 没有 | deliver.sh 退出码硬判 + agent_before_settle 当场打断虚报并强制续跑修复 |
| 全自动放手 | 关键决策没人把关 | 三段式流程（propose → apply → archive）**两道人工审批**，HC-GATE 机械拦截未审批的源码改动——人在卡点说"不" |
| 踩坑记录写在 wiki 里 | 人会看，agent 不会——同一个坑反复踩 | memory.sh 五段式，Detection 命令**自动注册进 verify**，坑变成硬闸门，复发即阻塞 |
| 线上排 bug 靠老师傅记忆 | 上线时编码现场的记忆已经丢了，日志全是 "success" 也定位不了静默偏差 | **诊断面前置**：每个行为变更在任务规格里必填 Diagnostics 节（要素单源见 `.harness/tasks/task-template.md`，deliver 缺节或空节即阻塞）——bug 修复的输入在写代码那一刻就已落盘 |
| 放手前不敢回头看 | 改坏了只能手工 `git checkout` 单文件救，新建文件找不回 | 每个回合自动快照工作区（含新建文件，零侵入 refs），`/restore N` 一条命令回到第 N 回合 |
| 架构规约写在文档里就完事 | 判据靠 prompt 自觉，上下文一长照样忘 | `.harness/architecture.md` 的判据可一键升级成 lint 闸门进 checks.tsv（去 `#` 激活，每完成一层解锁一条）——判据变硬拦，想违规都违规不了 |
| 一套流程打天下 | 小改动被重流程拖死，大变更被轻流程带过 | 工作流四档按复杂度自适配：Direct（局部可逆直接做）→ Planned → Parallel（多 wave 并行）→ High-risk（钱/权限/迁移强制双审批+独立验收）；文件数只是信号，一个文件的 auth 改动也算 High-risk |

一句话定位：**语言无关、零第三方包依赖（项目本身需为 git 仓库）的 pi 约束层**——不改 pi 源码，只用它的原生机制（skills / extensions / subagents），升级面小（事件契约锚定 pi ≥1.5.2，版本变动后先跑自测）。

其他值得一提的细节：`checks.tsv` 支持 `silent` 模式（退出码恒 0 但没干活 = 判失败，治假绿）与 `cache` 模式（确定性检查按内容指纹复用 PASS，FAIL 永不缓存）；`VERIFY_TIMING=1` 逐项计时，优化前先量化；append-only 合规校验防 Agent 把"追加更新"静默做成整页重写；全套单源纪律（流程在 skills、角色在 agents、判据在模板，同一事实不允许两处副本，测试钉住多处判定同语义）。

## 一条链看全套能力：修一个 bug

上面不是清单陈列，它们在 bug 修复时是一条咬合的链（用户只需说"修 bug"，触发 `fix-bug` skill）：

1. **进现场**——历史变更的 Diagnostics 节里存着复现命令、对拍点等证据（要素见 task-template），拿来即用；不用从几千行 println 里猜"哪层漂了"。
2. **先红后修**——强制先写会失败的回归测试（真复现了才允许动手），断言数值先探针实测再钉，禁止推理预填。
3. **不陪猜循环**——黑盒失败（空响应/超时）猜 ≥2 轮即停，转 instrumentation 工具化取证。
4. **回滚有出口**——中途改崩了？`/restore` 列回合、确认即回退，不必手工抢救工作区。
5. **收口一条命令**——`deliver.sh`：verify + 回归对比 + 审批校验 + 本单 Diagnostics 声明，缺一阻塞。
6. **坑升级为闸门**——你说一声"记坑"，agent 把坑五段式入库 `memory.sh`，Detection 自动注册进 verify：**同一坑第二次踩，是流程事故**，不再是加班事故。

## 原理：四层防线一张图

```
人（审批点）        propose ──✋ 审批1──▶ apply ──✋ 审批2──▶ archive
                                                    │
软约束层      AGENTS.md + .pi/skills/（8）      说给人和模型听（会被遗忘）
时序强制层    .pi/extensions/（5）              tool_call 拦截 / settle 前校验（拦无意违规）
字节硬判层    scripts/verify.sh 退出码          事实裁决（改不了证据链就过不了闸）
独立验收层    qa + code-reviewer 子代理         产出者 ≠ 验收者（高风险交付强制）
```

五个扩展各管一个时序点（状态注入 / 禁区拦截 / 编辑后诊断 / 回合快照与 `/restore` 回滚 / 停下前验证），逐个说明见 [`USAGE.md`](USAGE.md) 对应节；8 个 skill 干什么见 [`USAGE.md`](USAGE.md) 第 4 节触发表。任务规格六段式（含 Diagnostics 节）的格式权威是 [`.harness/tasks/task-template.md`](.harness/tasks/task-template.md)。设计渊源与全部不变式见 [`AGENTS.md`](AGENTS.md)——注意那是**给 agent 看的**；README 给人看，两份各司其职，不互相重复。

## 常见问题

- **我不用 go/Node，能用吗？** 能。checks.tsv 只认"命令 + 退出码"，任何语言任何工具链。
- **会拖慢开发吗？** 开发期只跑最窄聚焦验证，收口只跑一条 deliver.sh；确定性检查按内容指纹缓存，PASS 不重跑。
- **扩展会不会误拦？** 内置 deny 矩阵（`rm -rf` / `git push --force` / `reset --hard`，代码层删不掉）+ 你自定义的 forbidden.txt 追加项，命中才拦；另有 ask 类（如 `git push`）弹原生确认框由你决定。更多见 [`USAGE.md`](USAGE.md) 第 6 节。

## Roadmap

- [x] 首次运行实录 GIF（`assets/demo.gif`：真实 agent 会话，实测 31s，`tools/record-demo.sh` 可复录；收口环节文字兜底见"10 秒看效果"）
- [x] English README（[`README.en.md`](README.en.md)；USAGE.md 暂仅中文）
- [ ] 开箱即用模板集：go / node / python 三套 checks.tsv 起点
- [ ] 示例项目：一个仓库演示 propose → apply → archive 全链路
- [ ] USAGE.md 英文版

## 贡献（3 步）

1. 提 Issue 说明场景与期望行为（缺陷类请先附 `bash scripts/verify.sh` 输出）。
2. Fork 后改码，跑 `bash tests/harness_test.sh` 全绿（本仓纪律同样适用：改行为先写会红的测试）。
3. 提 PR，一句话说明改了什么、为什么；消费者升级时需知的行为断点同步在 [`CHANGELOG.md`](CHANGELOG.md) 追加一行（append-only）。合并标准：不引入假绿（恒 0 通过 / 静默跳过 = REJECT）——本仓自己的门槛：26 组测试（T1–T26）钉住每个闸门的真实行为，含防假绿反例；HC 判定口径在 tasklist.sh（status/stop 共用单实现）/ guard / deliver 三处**同语义**，测试钉死禁止实现漂移。
