# Claude Code Coding Harness

一套**语言无关**、拷进任意编码项目即生效的 Claude Code 约束体系：让 Claude Code 在写代码时稳定交付可维护的结果——质量下限靠流程，不靠模型自觉。

> 🧭 **第一次用？先读 [`USAGE.md`](USAGE.md)** —— 从安装到日常开发流程，写给新手的分步手册。

## 它解决什么

Agent 写代码的四个结构性缺陷：**规则遗忘 / 约束规避 / 自审失效 / 虚报完成**。用 Claude Code 原生机制逐层兜底：

| 缺陷 | 兜底层 | 本套件里的载体 |
|---|---|---|
| 规则遗忘 | Rules + Skills | `CLAUDE.md` + `.claude/skills/`（propose / review / fix-bug / implement-feature） |
| 约束规避 | 权限 + Hook 拦截 | `.claude/settings.json` deny + PreToolUse hook |
| 自审失效 | 独立验收 | `.claude/agents/qa.md` + `review` skill + 测试 |
| 虚报完成 | 退出码硬判 + 时序兜底 | `scripts/verify.sh` + Stop hook |

## 安装（3 步）

1. 把本目录所有文件拷到**任意项目根目录**（不覆盖同名文件时请手工合并）：
   ```bash
   cp -r claude-code-harness/. <你的项目>/
   ```
2. 配置 `.harness/checks.tsv`——每行一条验证命令（`检查名<TAB>命令`），这是你的验证矩阵：
   ```
   go-test	go test ./...
   go-vet	go vet ./...
   lint	npm run lint
   ```
3. 按项目调整 `.harness/required-files.txt`（验收测试路径）与 `.harness/forbidden.txt`（禁区命令）。重启 Claude Code 会话，hooks 自动生效。

## 日常用法

```bash
bash scripts/verify.sh          # 交付闸门：全绿 exit 0，任一失败 exit 1
bash scripts/baseline.sh snap   # 改代码前拍快照
bash scripts/baseline.sh check  # 改完后对比：新增 FAIL 阻塞交付
bash scripts/deliver.sh         # 一条命令收尾：verify + baseline check + 变更摘要
bash scripts/memory.sh add --symptom .. --root-cause .. --fix .. --guardrail .. --detection ..
bash scripts/memory.sh list
bash scripts/compliance.sh <files...>   # 校验声明的纯追加文件只增不改
```

对 Claude 说这些词，自动触发对应 skill（固定步骤，不靠自觉）：

| 你说 | Skill | 它做什么 |
|---|---|---|
| `propose` / "写方案" / "规划" | propose | AI 起草任务规格 + 待人工确认清单，停等人工审批 1，不碰源码 |
| `review` / "审查一下" | review | 代码评审：只 REJECT 不改码，结构化输出（CR 角色） |
| "修 bug" / "测试挂了" | fix-bug | 先复现 → 先写回归测试 → 修 → 验证（Dev 角色） |
| "实现" / "加个功能" | implement-feature | 方案已批 → 读规约 → TDD 红绿重构 → verify（Dev 角色） |

## 四阶段 → 落点映射

- **阶段 0 基线**：`CLAUDE.md` + `.harness/checks.tsv`（验证矩阵）+ 交付格式章节
- **阶段 1 模板**：`.claude/skills/`（**Skills 层**——propose 起草方案 / review 评审 / fix-bug / implement-feature，说关键词即触发）+ `.harness/tasks/task-template.md`（格式权威）
- **阶段 2 闸门**：`verify.sh`（退出码硬判，含 required-files 的 **TDD 闸门** + 空矩阵防空转）/ `baseline.sh`（快照对比）/ `compliance.sh` / `deliver.sh`（一条命令收尾）/ hooks（PreToolUse 禁区 + Stop 自动验证）/ settings 权限 deny / `.harness/architecture.md` 架构规约
- **阶段 3 记忆**：`memory.sh` 五段式踩坑记录，Detection 命令自动注册进 verify

另有**三段式流程**（propose → apply → archive，两道人工审批）+ **风险分层权限表**（低/中/高）写入 CLAUDE.md——这是"人在关键卡点说'不'"的控制权设计。

## Hooks 说明

`.claude/settings.json` 接了三个 hook：
- **SessionStart**：打印 harness 状态（验证项数 / 记忆条数 / 基线 / 最近提交）
- **PreToolUse(Bash)**：命中 `.harness/forbidden.txt` 的命令直接 deny
- **Stop**：有未提交变更且 verify 非全绿时，向最终消息注入警告

> ⚠️ Claude Code 的 hook JSON 协议随版本演进，`permissionDecision` / `hookSpecificOutput` 字段名若与你版本不符，参考官方 hooks 文档微调。**第一道防线始终是 `CLAUDE.md` 规则 + settings 权限 deny**——hook 是字节/时序级的补强。

## 测试

```bash
bash tests/harness_test.sh     # 临时工程里跑通 verify/baseline/memory/compliance 全链路
```

## 设计渊源

本套件把工程实践经验落成 Claude Code 原生机制：**四层防线**（Rules → Skills → Agents → Scripts）+ **三段式流程**（propose → apply → archive，两道人工审批）+ **三层不信任**（软规则 / 字节级硬判 / 时序级 hook），核心命题是"**能力上限取决于模型，质量下限取决于流程**"。
