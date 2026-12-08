# 使用手册：怎么用这套 harness 开发代码

> 写给第一次用的人。先读懂"它是什么"，再按 §1→§3 走一遍就能开工。
> **界面是对话**：本文出现的命令是为了让你**看懂 agent 在干什么、以及随时可亲手复跑对账**，不是要你背下来——日常你只说话。

---

## 0. 一句话：这套 harness 是什么

**它是你的"代码考场"。** 你（或 pi）写完代码，它负责**自动判定：这代码能不能算"完成"**。

判定标准很硬：`bash scripts/verify.sh` 退出码是 0，才叫完成；你说"我完成了"不算。

### 本手册里的三种操作（先分清你在哪一档）

| 档 | 占比 | 长什么样 |
|---|---|---|
| **你对 pi 说话** | 日常九成以上 | 提需求、审批、"跑自测"、"记坑"、"回到第 12 回合" |
| **agent 跑命令** | 以工具调用形式出现在对话里 | verify / deliver / snap / memory.sh——文档里的命令是帮你**理解和事后对账**的，不是让你背 |
| **只有你的手能做** | 极少数会话外动作 | 拷模板、重启 pi、`pi install`、npm 发布 |

> 为什么不相信"我说完成了"？因为 AI 会**虚报完成**——没跑测试就说测试通过。harness 就是把"完成"从口头判断变成机器判断。

### 用考驾照来类比

| harness 组件 | 类比 | 作用 |
|---|---|---|
| `AGENTS.md` | 教练教的规矩 | 告诉 Agent 该守什么纪律 |
| `verify.sh` | 考场自动判分 | 不合格不许出考场（交付） |
| `baseline.sh` | 考前拍照 + 考后对比 | 防止"改 A 弄坏 B" |
| `memory.sh` | 错题本 | 踩过的坑记下来，下次自动拦 |
| harness-guard 扩展 | 教练的副刹车 | 危险动作（rm -rf）直接拦下 |
| harness-diag 扩展 | 改完就回头的后视镜 | 代码改坏（语法错）当轮就在工具返回里告诉你 |
| harness-checkpoint 扩展 | 行车记录仪 | 每回合自动录像，改崩了 `/restore N` 回到第 N 回合 |
| harness-status 扩展 | 仪表盘 | 每轮开工先告诉你车况（验证项数/基线/未勾项） |
| harness-stop 扩展 | 监考员 | 你准备交卷时，帮你复查一遍 |

---

## 1. 安装（一次性）

把模板目录里的**所有内容**拷到你的项目根目录——这是少数没法外包的动作之一（此时还没有加载 harness 的 pi 会话）；不想敲命令，让任意已有 pi 会话帮你拷也行：

```bash
git clone https://github.com/0xZeus1111/pi-coding-harness.git   # 或直接下载模板 zip
cd <你的项目>
cp -r pi-coding-harness/. .
```

> 🧹 拷入后 `.harness/tasks/archive/` 里是模板自身的开发台账（历史规格），可删——你的任务只写 `.harness/tasks/current.md`，别把归档误认成自己的工作流状态（npm 包已不含 archive）。

然后**重启 pi 会话**（关掉重开，需 pi ≥1.5.2）——AGENTS.md 和扩展才会加载。

> ⚠️ 前提：目标项目需为 **git 仓库**（checkpoint/restore、cache 指纹、deliver 变更摘要基于 git；baseline 快照在非 git 下也能用但不记 HEAD）。

> ⚠️ 如果项目里已经有 `AGENTS.md` 或 `.pi/`，先备份再合并，别覆盖掉你自己的配置。

---

## 2. 第一次配置（5 分钟，一次性）——也是对话

harness 拷进去、pi 重启后，**你不需要亲手编辑任何配置文件**。标准开场白一句话：

> **"读一下我项目的技术栈和测试命令，帮我把 `.harness/` 配好：先填 checks.tsv 验证矩阵，然后跑一遍 harness 自测。"**

agent 会起草配置、报给你逐项确认——`.harness/` 下的改动按规矩都必须经你点头（这是 harness 自己的禁区纪律：验证矩阵的增删改 = 调考试卷，决策权留给人）。下面每个文件写的是：**agent 填什么、你审什么**。

### 2.1 `.harness/checks.tsv`（最重要！）

这是**验证矩阵**——你的"考卷"。每行一条：`检查名<TAB>命令`。agent 会读你的项目（package.json / Makefile / CI 配置）自动起草，**你审三样**：命令是不是项目真实的验证手段（测试/lint/类型检查）、行内分隔符是不是 Tab、有没有"恒 0 假检查"混进来。**Go 项目**的典型考卷：

```text
go-test	go test ./...
go-vet	go vet ./...
gofmt	gofmt -l .
```

**Node 项目**：

```text
unit	npm test
lint	npx eslint .
type	npx tsc --noEmit
```

> ⚠️ 注意中间是 **Tab**（制表符），不是空格。且**不要用 `#` 开头**的检查名（`#` 是注释）。

> 🔑 **这条文件是你的核心投资**：harness 能保证"你配置的检查不会出事"。配置得越贴你的项目，保护越强。

### 2.2 `.harness/required-files.txt`（可选，但强烈建议）

放"**必须先存在**的文件"，每行一个路径。对 pi 说"把验收测试目录加进必交清单"即可。典型用法——**验收测试强制先写**：

```text
e2e/
```

这样如果项目里没有 `e2e/` 目录，`verify` 直接失败——**逼 agent 先把测试写了再写代码**（TDD）。

### 2.3 `.harness/forbidden.txt`（一般不用改）

用户自定义禁区，harness-guard 扩展命中就拦截。**内置禁区**（`rm -rf`、`git push --force`、`git reset --hard`）在 `harness-guard.ts` 的 DENY 矩阵（代码层，删不掉）；想追加自己的禁区，对 pi 说"把 `terraform apply` 加进 forbidden.txt"——它写条目，你确认。

### 2.4 `.harness/architecture.md`（可选，但值得填）

项目架构规约——"代码应该长什么样"。已预置一套整洁架构参考骨架，对 pi 说"按我的项目裁剪 architecture.md"即可，你审删改。

#### 2.4.1 把架构判据变成 lint（最高价值）

`architecture.md` 的五条判据是"软约束"——AI 上下文一长就会忘记（规则遗忘缺陷）。把它变成**机器闸门**才管用："判据写成 lint 后，AI 想违规都违规不了"。按技术栈选一个工具，把命令加进 `checks.tsv`：

| 技术栈 | 工具 | 用途 |
|---|---|---|
| Go | `depguard`（或手写 grep） | 禁 domain import adapter/usecase |
| JS/TS | `dependency-cruiser` / `importlinter` | 禁内层依赖外层 |
| 通用 | 手写 grep（见 checks.tsv「架构闸门最小集」） | 黑名单/白名单模式 |

做法：对 pi 说"把 checks.tsv 注释区的架构闸门最小集激活，每完成一层解锁一条"——渐进开启，别一次全开。

### 2.5 `.harness/append-only.txt`（可选）

声明"只增不改"的文件列表（历史日志、changelog、append-only 记录），对 pi 说"log/audit.md 是追加式日志，声明进 append-only.txt"。声明后 `deliver.sh` 会自动对这些文件跑 `compliance.sh`——删除行数超过阈值（默认 3）= 整页重写信号，**阻塞交付**。防 Agent 把"追加更新"静默做成整页重写。

### 2.6 `.harness/diag.tsv`（可选，多语言诊断表）

编辑诊断回路（harness-diag）的**项目侧语言接入点**：声明「哪类文件改完后自动跑什么检查」，一行一语言。对 pi 说"我们项目还有 .py 和 .rs 文件，把 diag.tsv 补上"即可。格式对齐 checks.tsv（TAB 分隔，`#` 注释）：

```text
# <glob><TAB><命令模板>（文件名以尾参追加，也可用 $FILE 引用；表序即优先级，首个匹配行生效）
*.go	gofmt -l
*.rs	rustfmt --check --edition 2021
*.py	python3 -m py_compile
*.ts	tsc --noEmit -p .   # 表行会静默关闭同 glob 内置——命令须真实有效，勿用 true 类恒过占位
```

注意两点：行内 `#` 不是注释（会吞掉尾参 "$FILE"，与 checks.tsv 同哲学——注释只认整行）；匹配按 bash 模式语义，`*` 可跨 `/`（`src/*.go` 含全部子目录，非仅直接子层）。

选型规律：每门语言都有"**格式化器即解析器**"的免费语法闸（gofmt/rustfmt/py_compile，毫秒级）；类型/编译级（cargo check、tsc -p）慢且需项目上下文，适合放 checks.tsv 收口级而非本表。语义与 verify 一致：命令 rc0 但**有输出也算失败**（治 gofmt -l 类"退出码恒 0 假绿"）；检查器没装 = 注入"诊断未完成"提醒，不冒充通过也不拦编辑。不建表（或全注释）= 行为同 T-G1（仅内置 .sh/.bash/.ts）。

### 2.7 验证安装成功

对 pi 说 **"跑一下 harness 自测"**，agent 执行 `bash tests/harness_test.sh` 并回报。看到 `== 全部测试通过 ==` 就说明 harness 本体是好的。（想亲手抽查，跑同一条命令即可——这是本文少数"你自己跑"合理的时刻：验收安装本身。）

---

## 3. 日常开发：你做什么，agent 做什么

**日常界面是对话，不是命令行。** verify/deliver/snap 这些命令是 agent 按 AGENTS.md 纪律自动执行的——你基本不会、甚至根本不需要亲手敲。你真正要做的只有三个动作：**提需求、审批、读报告**。

### 3.1 你做的三件事

1. **提需求**（自然语言）：复杂任务先说 `propose` 起草规格；小修直接说（"calc.sh 把 2+3 算成了 -1，修掉并交付"）。
2. **两道审批**：
   - **审批 1（开工前）**：agent 停在规格末尾的 Human Confirmation 清单——你逐条回复（"同意 / 改成…"），它才会把勾选附上「用户回复：…」证据。**没你回复，它改源码会被 HC-GATE 拦下**。
   - **审批 2（交付时）**：读 agent 的交付汇报（四段结构：已完成 / 修改文件 / 真实执行的验证 / 未能完成项），验收或打回。
3. **存疑时抽查**：所有闸门命令独立可复跑——你自己跑一条 `bash scripts/deliver.sh`，看输出和 agent 汇报是否一致。**汇报能被字节级对账，这才是"不用信 agent"的底气。**

### 3.2 agent 内部做什么（流程走查——你不用做任何事）

下面仍以"给一个 Go 项目加一个登录接口"为例。每一步都是 **agent 的动作** + 你会在对话里看到什么。看懂这些，你才能读报告、知道该盯哪。

**① propose——起草规格，停等审批 1**

**让 AI 起草，你审核**——你说 **"propose"**（或"写方案/规划一下"），agent 自动用 `propose` skill 起草任务规格，写到 `.harness/tasks/current.md`，并停在 propose 段等你审批（审批 1 = 3.1 里的"逐条回复"）。

**你审核时不用通读全文**，只盯规格末尾的 **Human Confirmation（待人工确认）** 区 + Scope 的"不允许改什么"，以及行为变更必填的 **Diagnostics（诊断面）** 节：

- [ ] 需求我理解为：……（AI 复述，你看对不对）
- [ ] 假设 1 / 假设 2：……（AI 不确定但按此继续写的，你逐条确认）
- [ ] 不确定项：……（需要你拍板的）

> 🔑 为什么不是人写？AI 起草快、格式不会漏；人只确认"假设"就等于确认了需求——**审核从通读降维成确认清单**。

**② 拍基线快照（改代码前，agent 自己跑）**

```bash
bash scripts/baseline.sh snap
```

**作用**：给当前代码"拍一张照"，记录每个检查项现在的通过状态。之后改坏了它能对比出来。

> 输出类似：`==> baseline 快照已保存：3 项检查（HEAD: abc1234）`

**③ 写代码（TDD：先红 → 实现 → 绿）**

让 agent 按任务规格开发。**关键要求**（AGENTS.md 会约束它）：

- 先写测试（TDD：先红 → 实现 → 绿）
- 改完跑验证，报**真实执行结果**，不报口头总结
- 遵守 `.harness/architecture.md` 的架构规约

**④ 验证闸门（"完成"的判定）**

```bash
bash scripts/verify.sh
```

**这是"完成"的判定**。看到这个就是过了：

```
✅ go-test
✅ go-vet
✅ gofmt
==> verify：3 通过 / 0 失败
```

看到 `❌` 就是没过，输出会告诉你哪项挂了、为什么。**修到全绿为止。**

> agent 同样不能拿口头总结冒充完成——没全绿就想收尾，harness-stop 会当场注入警告强制它继续修（见第 5 节）。

**⑤ 回归对比（防"改 A 弄坏 B"）**

```bash
bash scripts/baseline.sh check
```

对比第 2 步的快照。看到：

```
==> 无新增回归，交付放行（exit 0）
```

就安全。如果看到 `==> 新增 FAIL 项，阻塞交付`——说明你把之前能过的检查弄挂了，回去修。

**⑥ 一条命令收尾（deliver = agent 的"完成判据"）**

```bash
bash scripts/deliver.sh
```

它会依次做 1/6 审批与合规预检（Human Confirmation 机械校验含勾选的「用户回复」证据与 **Diagnostics 声明存在性**，缺节/空节即阻塞；含 append-only 合规——纯文本判定秒级前置，不过则不浪费后续构建/测试时间）、2/6 构建面（可选：消费者项目把重构建/预热命令填进 `.harness/build-step.sh`，失败=阻塞，纯注释/缺省=跳过）、3/6 验证闸门、4/6 回归对比、5/6 变更摘要，全过后写验证指纹缓存（harness-stop 据此免重复全量）。全过就是真的可以交付了。

**⑦ 提交（agent 执行，审批 2 通过后）**

```bash
git add -A
git commit -m "feat: 实现登录接口"
```

> 纪律：**同一批变更一次 commit**（代码 + 文档 + 配置一起），别让变更悬空。

**⑧ 记错题本（踩了坑才有这步）**

agent 踩了坑（尤其**同一个坑第二次**踩到）时，你说一句"记坑"，它执行：

```bash
bash scripts/memory.sh add \
  --symptom "登录接口错误密码返回 500" \
  --root-cause "错误密码路径没处理" \
  --fix "加 401 分支" \
  --guardrail "错误密码必须返回 401" \
  --detection "go test ./internal/auth"
```

**关键**：`--detection` 写一条能检查这个坑有没有复发的命令。之后每次 `verify`，这条命令会自动变成一道闸门（`guardrail:...`）——**坑变成自动防线**。

看所有坑：

```bash
bash scripts/memory.sh list
```

---

## 4. 速查表：对 pi 说什么，agent 做什么

### 对 pi 说的（触发 skill，固定步骤）

| 你说 | Skill | 干什么 |
|---|---|---|
| `propose` / "写方案" | propose | AI 起草规格 + 待人工确认清单，停等审批 1 |
| "拷问我的方案" / "这有个大决策" | grill-me | 设计访谈（设计树 + 前沿裁剪），产出 Handover Artifact 喂给 plan |
| `review` / "审查" | review → code-review-expert | Iron Law（Symptom→Consequence→Remedy）/ P0–P3 / code-judo，只 REJECT 不改码 |
| "修 bug" / "测试挂了" | fix-bug | 先复现 → 先写回归测试 → 修 → 验证 |
| "实现" / "加个功能" | implement-feature | 方案已批后走 TDD 红绿重构；High-risk 自动加 code-reviewer 评审 |
| 并行 / 高风险 / 跨会话 | plan-execute | 纵向切片 + wave 纪律（写集不重叠 / 检查实际 diff，不信任代理报告） |
| 架构深化评估 | improve-codebase-architecture | **仅人触发**（disable-model-invocation），产出评估不实施 |

（触发表 7 行 = 8 个 skill：review 行含 review + code-review-expert 两个。）

### agent 跑的（shell 命令——你可随时亲手复跑抽查）

| 命令 | 什么时候用 | 做什么 |
|---|---|---|
| `bash scripts/verify.sh` | 每次改完代码 | 全部检查项判定，exit 0 才叫完成；`--test NAME` 聚焦单项窄重跑，`VERIFY_TIMING=1` 逐项计时（慢要先量化不要猜） |
| `bash scripts/baseline.sh snap` | **改代码前** | 拍快照 |
| `bash scripts/baseline.sh check` | 改完代码 | 对比快照，新增失败 = 阻塞；`--from <statefile>` 复用已算好的 verify --state，不重跑全量 |
| `bash scripts/deliver.sh` | 准备交付 | verify + 回归 + HC 机械校验（含 Diagnostics 声明）+ append-only 合规 + 变更摘要，一条命令 |
| `bash scripts/memory.sh add ...` | 踩了坑 | 记五段式踩坑记录 |
| `bash scripts/memory.sh list` | 随时 | 看坑 |
| `bash scripts/compliance.sh <文件>` | 声明"只追加不改"的更新 | 校验没被整页重写 |
| `bash tests/harness_test.sh` | 怀疑 harness 坏了 | 自测 |

---

## 5. 你会自动获得的安全网（不用你做任何事）

装好之后，**这几个保护是自动的**：

1. **禁区拦截**：pi 执行 `rm -rf`、`git push --force` → harness-guard 扩展直接拒绝，并告诉你"harness 禁区命令"
2. **权限确认**：DB 操作、`git push` 等高危操作 → harness-guard 扩展**弹确认框**问你（批准放行，拒绝拦截；print/json 等无界面模式直接拦截）
3. **停下自动复查**：pi 每次停下，harness-stop 扩展检查（未过则自动续跑提醒）——如果有未提交改动且 verify 非全绿，会往对话里注入警告："⚠️ harness 验证未全绿：不要声称任务完成"
4. **开工状态提示**：每次新会话开始，harness-status 扩展把状态注入系统提示（有几项检查、几条记忆、基线建没建、current.md 还有几条未勾）
5. **编辑后自动诊断**：pi 用 edit/write 改完源文件（内置 .sh/.bash/.ts，语言可经 `.harness/diag.tsv` 声明扩展），harness-diag 扩展立刻单文件检查，报错直接附在工具返回里（检查通过则完全安静；检查器缺失/超时会明说"诊断未完成"，不拿"没跑成"冒充"通过"）
6. **回合自动快照**：pi 每完成一个回合，harness-checkpoint 扩展把工作区未提交状态（含新建文件）存成 Git 对象（refs/harness-checkpoint/*，不碰你的分支和提交历史；pi 起于子目录时自动锚仓库根）。改坏了？**对 pi 说 `/restore` 看回合列表，`/restore <N>` 确认后回到第 N 回合**——这才是撤销未提交改动的安全出口，代替 `git checkout <文件>`（它会把该文件全部未提交工作抹到 HEAD，实测丢过 40 分钟）；也可 `bash scripts/checkpoint.sh list|restore N --yes` 手跑。找回语义分级：快照时**已跟踪**的被删文件连索引一并登记；快照时**未跟踪**的（工作垃圾）找回后保持未跟踪，不污染你的下一次 commit

### 5.5 独立验收 Agent（qa / code-reviewer）

`.pi/agents/` 预置了两个**只读独立验收** agent：`qa`（交叉验证交付自述与闸门）与 `code-reviewer`（独立代码评审）。它们由 **pi-subagents** 扩展调用（pi 原生子代理机制）：

```bash
pi install npm:pi-subagents   # 终端里跑（会话外动作，属"只有你的手"那一档）
```

装好后对 pi 说 "用 code-reviewer 评审这次变更" / "用 qa 交叉验证我的交付"，pi 会通过 `subagent` 工具拉起独立子会话执行。**未安装时这些 agent 文件只是文档**——AGENTS.md 里"用 qa/code-reviewer agent"的指令无法执行。

---

## 6. 新手常见问题

**Q: agent 改代码前没拍 baseline snap？**
→ deliver 4/6 会拦下提示先拍；但事后补拍的快照包含已改代码，对比意义就弱了——AGENTS 纪律要求 agent 改前先拍（阶段 2），没拍你指出即可。

**Q: verify 红了，但我觉得代码没错？**
→ 对 pi 说 **"verify 红了，修到绿"**，agent 会看失败项、修、窄重跑。下面只是帮你理解各项含义：`go-test` 红 = 有测试挂；`gofmt` 红 = 格式未跑；`required:xxx` 红 = 缺验收测试文件（TDD 闸门，不许绕）。

**Q: memory 的 --detection 填什么？**
→ agent 记坑时你审这个字段：它得是一条能抓住坑复发的命令（坑是"少了 401 分支"，detection 就填 `go test ./internal/auth`）。填 `true` 也能入库但没意义——你审批时把它拒回去。

**Q: 我还没配置 checks.tsv，verify 会怎样？**
→ 它会**拒绝放行**（空矩阵防空转），不会"0 通过 0 失败"虚绿放行。回到 §2 对 pi 说一句"读项目帮我填考卷"即可。

**Q: 扩展没生效怎么办？**
→ 确认 `.pi/extensions/` 在项目根、且重启了 pi（或 /reload）。若拦截不生效，检查 pi 版本 ≥1.5.2 与扩展加载日志——deny 矩阵同时硬编码在 harness-guard.ts，不依赖单独配置文件。

**Q: deliver 卡在 Diagnostics 检查，但我这次没改行为啊？**
→ 对 pi 说 **"这次是纯文档变更，在 Diagnostics 节声明豁免"**。格式：`- 豁免：无行为变更：<理由>`（留空才阻塞，格式权威见 `.harness/tasks/task-template.md`）。

**Q: 这套东西能用于非 Go 项目吗？**
→ 能。harness 本体是纯 shell + 通用规则，语言无关。对 pi 说"把考卷换成我们项目的验证命令"即可。

---

## 7. 新手行动清单（照着打勾）

**一次性**（只有拷贝需要你的手，其余都是对话）：
- [ ] 把模板拷进项目根目录（§1；或让任意已有 pi 会话代拷）
- [ ] 重启 pi
- [ ] 对 pi 说："读项目，帮我把 `.harness/` 配好" → 你逐项确认（配置改动必须你点头）
- [ ] 对 pi 说："跑 harness 自测" → 全部通过即就绪

**每次开发**（你只需这四下）：
- [ ] 对 pi 提需求（复杂任务先 `propose`）
- [ ] 审批 1：逐条回复 Human Confirmation 清单（确认前 agent 碰源码会被拦）
- [ ] 让 agent 干活——它自动拍快照、先写测试、跑闸门、被拦自愈
- [ ] 审批 2：读交付汇报（四段结构+真实执行证据）；存疑就自己跑 `bash scripts/deliver.sh` 对账
- [ ] 踩了坑说一声"记坑"，agent 会把五段式记忆入库成闸门

---

## 8. 记住这三句话

1. **完成 = verify 全绿（exit 0）**，不是"我说完成了"
2. **agent 改代码前先 snap、改完必须 check**——防"改 A 弄坏 B"（deliver 强制，没拍会被拦）
3. **踩过才记坑，记了坑就是防线**——`memory.sh add` 的 detection 命令会自动变成 verify 闸门
