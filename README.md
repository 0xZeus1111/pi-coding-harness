# pi Coding Harness

一套**语言无关**、拷进任意编码项目即生效的 pi 约束体系：让 pi 在写代码时稳定交付可维护的结果——质量下限靠流程，不靠模型自觉。

> 🧭 **第一次用？先读 [`USAGE.md`](USAGE.md)** —— 从安装到日常开发流程，写给新手的分步手册。

## 它解决什么

Agent 写代码的四个结构性缺陷：**规则遗忘 / 约束规避 / 自审失效 / 虚报完成**。用 pi 原生机制逐层兜底：

| 缺陷 | 兜底层 | 本套件里的载体 |
|---|---|---|
| 规则遗忘 | Rules + Skills | `AGENTS.md` + `.pi/skills/`（8 个 skill，触发表见 USAGE.md 第 4 节） |
| 约束规避 | 扩展拦截 | `.pi/extensions/harness-guard.ts`（deny 矩阵 + forbidden.txt + ask 类需人工批准） |
| 自审失效 | 独立验收 | `.pi/agents/qa.md` + `review` skill + 测试 |
| 虚报完成 | 退出码硬判 + 时序兜底 | `scripts/verify.sh` + `harness-stop.ts`（agent_before_settle 自动续跑） |

## 安装（3 步）

1. 把本目录所有文件拷到**任意项目根目录**（不覆盖同名文件时请手工合并）：
   ```bash
   cp -r pi-harness/. <你的项目>/
   ```
2. 配置 `.harness/checks.tsv`——每行一条验证命令（`检查名<TAB>命令`），这是你的验证矩阵：
   ```
   go-test	go test ./...
   go-vet	go vet ./...
   lint	npm run lint
   ```
3. 按项目调整 `.harness/required-files.txt`（验收测试路径）与 `.harness/forbidden.txt`（禁区命令）。重启 pi 会话，扩展自动生效。

## 日常用法

命令速查与 skill 触发表见 [`USAGE.md`](USAGE.md) 第 4 节。核心闭环：

```bash
bash scripts/verify.sh          # 交付闸门：全绿 exit 0
bash scripts/baseline.sh snap   # 改代码前拍快照
bash scripts/baseline.sh check  # 改完后对比：新增 FAIL 阻塞交付
bash scripts/deliver.sh         # 一条命令收尾：verify + 回归 + HC 校验 + append-only 合规
```

## 四阶段 → 落点映射

- **阶段 0 基线**：`AGENTS.md` + `.harness/checks.tsv`（验证矩阵）+ 交付格式章节
- **阶段 1 模板**：`.pi/skills/`（**Skills 层**——8 个：propose 起草方案 / grill-me 设计访谈 / review + code-review-expert 评审 / fix-bug / implement-feature / plan-execute / improve-codebase-architecture，说关键词即触发，触发表见 USAGE.md 第 4 节）+ `.harness/tasks/task-template.md`（格式权威）
- **阶段 2 闸门**：`verify.sh`（退出码硬判，含 required-files 的 **TDD 闸门** + 空矩阵防空转）/ `baseline.sh`（快照对比）/ `compliance.sh` / `deliver.sh`（一条命令收尾，含 **append-only 合规** + HC 机械校验）/ 扩展（harness-guard 禁区拦截 + harness-diag 编辑后诊断 + harness-stop 自动验证） / `.harness/architecture.md` 架构规约
- **阶段 3 记忆**：`memory.sh` 五段式踩坑记录，Detection 命令自动注册进 verify

另有**三段式流程**（propose → apply → archive，两道人工审批）+ **风险分层权限表**（低/中/高）写入 AGENTS.md——这是"人在关键卡点说'不'"的控制权设计。

## 扩展说明

`.pi/extensions/` 五个扩展：
- **harness-status.ts**：每轮把 harness 状态注入系统提示（验证项数 / 记忆条数 / 基线 / 最近提交 / current.md 未勾项进度锚点，sections diff 保缓存）
- **harness-guard.ts**：tool_call 拦截——deny 矩阵 + `.harness/forbidden.txt` 命中即拒；ask 类（psql/mysql/terraform apply/git push）用 **pi 原生确认弹窗**（`ctx.ui.confirm`），批准放行、拒绝/超时/无界面 = 拦截
- **harness-diag.ts**：tool_result 回路——edit/write 落盘后经 scripts/diag.sh 单源裁决受检范围（内置 .sh/.bash/.ts + 项目 `.harness/diag.tsv` 多语言表，见 USAGE 2.6），报错注入工具返回值；通过零注入，检查器缺失/超时/坏表行 fail-visible「诊断未完成」不假绿
- **harness-checkpoint.ts**：turn_end 自动快照工作区未提交态（含新建文件，scripts/checkpoint.sh 单源，refs/harness-checkpoint/* 零侵入，子目录启动自动锚仓库根）；`/restore` 列回合、`/restore N` 确认后回到第 N 回合——撤销未提交改动的安全出口，代 `git checkout <文件>`；找回分级：快照时已跟踪连索引登记，未跟踪保持未跟踪
- **harness-stop.ts**：有未提交变更且 verify 非全绿时，向最终消息注入警告（agent_before_settle）

> `.pi/agents/qa.md` / `code-reviewer.md` 是**只读独立验收 agent**，由 **pi-subagents** 扩展以子代理形式调用（pi 原生机制）：`pi install npm:pi-subagents` 后，对 pi 说"用 code-reviewer 评审这次变更 / 用 qa 交叉验证"即可。未安装时它们只是文档，"用 qa/code-reviewer agent"的指令无法执行。

> ⚠️ 扩展拦截依赖 pi ≥1.5.2 的 `tool_call` / `agent_before_settle` 事件契约；行为不符时参考官方 extensions 文档。**第一道防线始终是 `AGENTS.md` 规则 + harness-guard 的 deny 矩阵**——扩展是字节/时序级的补强。

## 测试

```bash
bash tests/harness_test.sh     # 临时工程里跑通 verify/baseline/memory/compliance 全链路
```

## 设计渊源

本套件把工程实践经验落成 pi 原生机制：**四层防线**（Rules → Skills → Agents → Scripts）+ **三段式流程**（propose → apply → archive，两道人工审批）+ **三层不信任**（软规则 / 字节级硬判 / 时序级扩展），核心命题是"**能力上限取决于模型，质量下限取决于流程**"。
