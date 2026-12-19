# 使用手册：pi Coding Harness

简体中文 | [README](README.md) | [English README](README.en.md) | [设计原理 docs/harness-design.md](docs/harness-design.md)

这本手册只管"怎么用"：装好、从设计一路走到归档、日常对话、排障、定制。设计原理（"凭什么这样搭"）全部在 [`docs/harness-design.md`](docs/harness-design.md)；想要书面的完整展开（含主线案例与边界讨论），读配套在线书籍[《AI 编码的真相：不是模型不够强，是流程缺了位》](https://gcc2ge.gitbook.io/ai-bian-ma-de-zhen-xiang-bu-shi-mo-xing-bu-gou-qiang-shi-liu-cheng-que-le-wei)。

## 1. 安装（终端，一次性）

前提：目标项目是 git 仓库；pi ≥1.5.2；node ≥22.6（仅 `.ts` 语法闸门需要）。

**终端执行：**

```bash
npx -y pi-coding-harness /path/to/你的项目
```

（离线/内网备选：clone 本仓后 `bash pi-coding-harness/tools/install.sh /path/to/你的项目`，与 npx 入口同源同语义。）

安装器按白名单只拷 harness 机制文件，保证四条：用户文件（考卷/AGENTS.md/自有脚本）永不覆盖（已有 AGENTS.md 则模板规约并存为 `AGENTS.harness.md` 供人工合并）；`.gitignore` 只追加运行态三行；考卷与记忆从零开始（起步版验证矩阵 + 空 memory.tsv，你的坑由"记坑"自己长出来）；非 git 仓库直接拒绝。

**升级**：发布新版后重跑同一条安装命令即自动进入升级模式——务必钉 `@latest`（`npx -y pi-coding-harness@latest ...`），防 npx 本地缓存命中旧安装器（旧版覆盖新版会被直接拒绝）。升级规则一句话：没改过的机制文件自动同步新版；你改过的不覆盖，新版镜像原路径落进装机标记旁的 merge 目录并点名（形如 merge 下的 scripts/verify.sh.new），人工合并后删除副本即可。判断依据是首装留下的装机标记 harness.lock（版本号 + 机制文件指纹，随仓提交）。跨版本时会打印两版之间的行为变更清单供通读。安全阀：机制文件域有未提交变更时升级中止（先自行提交）；升级产物就是一个 git diff，不满意 `git revert` 回滚。

两个已知坑：**①** 验收套件 `tests/harness_test.sh` 随引擎强制同步——裁剪过它的仓，升级会把定制盖回，自定义用例请写进 tests/ 下的其他文件（引擎同步只认这个文件名）；历史上按旧文档裁剪过套件的仓，自定义用例需要手工搬移。**②** 老版安装的仓（无 harness.lock 标记）首轮重跑只做保守采纳（建基线、不覆盖任何文件），提交装机标记后再重跑一次才完成同步；老仓的存量 checks.tsv 注释行若带说明文本，启用 cache 模式前先清洗为「名称TAB命令TABmode」三列——格式不合的 cache 行会静默失效。

**然后重启 pi 会话。** 五个扩展自动加载，生效后每轮对话开头出现一段 harness 状态块：验证矩阵几项、基线快照时间、当前任务还剩几个未勾选项。

可选一件（终端）：执行 `pi install npm:pi-subagents`——qa / code-reviewer 独立验收层靠它运行，不装则那一层只是文档，日常闭环不受影响。

## 2. 全链路走查：从想法到归档，全程对话

用一个稍大的需求（服务拆分）把机制完整走一遍，走完即全链路验证。以下是示例对话，轮次与输出按真实流程写：

### 2.1 配考卷与自测（第一件事）

```console
你 > 读我项目的技术栈和测试命令，把 .harness/checks.tsv 考卷填好
pi > 检测到 Go module + npm 前端，起草 4 项：
       go-test   go test ./...
       go-vet    go vet ./...
       fmt       gofmt -l .                     silent
       lint      npm run lint
     考卷属 .harness/ 配置，按纪律你点头才落笔。
你 > fmt 存量太吵先不启用，其余同意
pi > 已写 3 行（fmt 留作注释）。可以验证这套机制本身了：说"跑一下 harness 自测"。

你 > 跑一下 harness 自测
pi > bash tests/harness_test.sh → 54 组全绿：临时建仓、逐个触发闸门，
     连"拦截器自己坏了"都有反向用例。全绿说明这套真能拦、真能判。
```

行格式（`名称<TAB>命令[<TAB>模式[<TAB>作用域]]`）与 silent/cache/scope 语义见 [docs/checks-design.md](docs/checks-design.md)。可选两句："把验收测试目录加进必交清单"（TDD 硬闸门）、"把 `terraform apply` 加进禁区"。

### 2.2 设计访谈（可选：有悬而未决的关键决策时）

```console
你 > 我想把订单模块拆成独立服务，用 grill-me 拷问我
pi > 决策树第一层：拆的动机是流量隔离、团队并行，还是独立部署？
你 > 独立部署，发版窗口老撞车
pi > 下一层：数据边界怎么切？订单和用户现在同库，拆之后共库还是各持一份？
       共库 = 部署解耦但 schema 耦合；各持一份 = 要回答迁移和一致性……
     ...（逐个岔路一问一拍板，没定的挂"未决"，不纠缠可逆细节）
pi > 访谈完，交接物已写 docs/order-service-design.md：7 项决策+依据、
     2 个未决风险、明确排除 3 条。下一步喂给任务分解。
```

简单需求跳过本节；访谈产出的就是 §2.3 要喂的设计文档——propose 段禁止碰源码，结论以文本留痕。

### 2.3 任务分解：设计文档 → ROADMAP

```console
你 > 按 docs/order-service-design.md 做任务分解
pi > 拆出 5 张票，全文见 .harness/tasks/ROADMAP.md：
       O1  订单服务接口契约（无依赖）
       O2  写路径迁移（依赖 O1）
       O3  读路径双写切流（依赖 O2）
       O4  ...
     HC 待确认清单（Human Confirmation 节，下称 HC）：
       ① O1/O2 的 Scope 都不含 billing 模块——边界同意吗？
       ② O3 验收"切流灰度 diff=0 持续 3 天"——这个可转成测试吗？
       ③ 设计里 2 个待验证假设已分配进 O2/O4，无悬空
你 > ① 同意但 O2 要加 billing 冒烟联动 ② 改成"灰度 1% 且 diff=0" ③ 没问题
pi > ROADMAP 已更新。你批的是分解，不是代码——到此停在 propose 段。
     每张票开工前还会走自己的单任务确认清单，拦的是票层面的新发现，不重复拷问。
```

分解纪律（每票可独立验证、假设必须分配不许凭空新增）单源在 propose skill。

### 2.4 单任务闭环：propose → 开工 → 收口 → 归档

场景：领 O1。

```console
你 > propose：O1 订单服务接口契约
pi > 六段式规格已起草（.harness/tasks/current.md）：Task/Scope / Context /
     Constraints / Acceptance Criteria / Diagnostics / HC 清单。
     需求段只有 WHAT，无实现层信息；Diagnostics 节已填（要素清单唯一出处
     .harness/tasks/task-template.md）：功能坏了怎么查，先于代码落盘。
     需要你拍板 3 件事：
       1) 调用方兼容：旧调用点全迁移，还是留兼容层？
       2) 契约定义放仓内还是独立模块？
       3) 验收标准里的"超时 3 秒"依据是什么？
你 > 1) 全迁移不留兼容层 2) 放仓内 3) 改成 p95 < 500ms，依据上周网关数据
pi > HC 清单已全勾，每行都带"用户回复：……"证据。HC-GATE 解除（此前
     我对源码的任何编辑都会被 guard 拦下）。说"开工"。

你 > 开工
pi > 基线已拍（2 项本来就红，记账，不算本次新账）
pi > 先写会失败的测试 acceptance/o1_contract_test.sh
pi > bash scripts/verify.sh --test o1-contract → ❌ 红（预期内，这就是"红"）
pi > 实现中……期间只跑这一项（最窄验证），不碰全量
pi > 绿了。收口：bash scripts/deliver.sh
```

收口的六环节真实输出（示例项目实录，其 checks.tsv 用了第三列 mode；仅省略 git 文件列表行，数字与 O1 无关）：

```console
$ bash scripts/deliver.sh
== 1/6 审批与合规预检（秒级；不过则不浪费任何构建/测试时间）==
  ✅ HC 清单全勾且带回复证据
  ✅ 无 append-only 声明（.harness/append-only.txt 空或全注释）

== 2/6 构建面（可选：.harness/build-step.sh 填入命令即启用，失败=阻塞）==
  （未声明构建面：跳过——按需填 .harness/build-step.sh，纯注释=未启用）

== 3/6 验证闸门（单次全量，状态文件复用给 4/6 回归对比）==
  ✅ verify：4 项通过 / 0 失败

== 4/6 回归对比（baseline check，复用 3/6 状态文件）==
==> 无新增回归，交付放行（exit 0）

== 5/6 变更摘要与验证指纹缓存 ==
  ✅ 验证指纹已缓存（.harness/verify-cache，harness-stop 据此去重）

== 6/6 结论 ==
==> deliver 通过：可交付（exit 0）
```

```console
pi > 四段报告：✅ 完成 O1 契约与生成接线 / 改 6 文件 /
     验证 deliver exit 0、go-test 41 组、契约快照比对 /
     未完成：旧调用点 swagger 注释迁移，已列 O2。
$ bash scripts/deliver.sh → exit 0   # 你终端亲手复跑，对上了
pi > 这就是验收：报告是转述，退出码是事实。说"通过，提交并归档"即执行。
你 > 通过，提交并归档
pi > 已一次 commit（代码+测试+规格+文档同批）；
     current.md → .harness/tasks/archive/（文件名=日期+票名）。
```

两道审批的完整职责在 §5；这一节演示的硬口径：审批 2 = 亲手复跑 `deliver.sh` 看退出码。

### 2.5 闭环之后的两件小事

```console
你 > 用人话讲一遍这次改了什么、为什么、代价是什么
pi > ……（讲不顺的地方，就是下一个维护者读不懂的地方，值得回头补）

你 > 记坑：契约生成物没进 .gitignore，测试跑完 diff 全是噪音
pi > 五段式已入库 .harness/memory.tsv：Symptom / RootCause / Fix / Guardrail / Detection。
     Detection 命令已自动注册进验证矩阵——同类问题再出现，deliver 直接阻塞，
     不会再等到发版日才发现。
```

## 3. 日常：你会说的话

| 你说 | agent 触发 | 之后发生什么 |
|---|---|---|
| propose / 写方案 / 拆任务 | propose skill | 起草六段式规格 + 待确认清单，停等审批 1；复杂方案走 §2.3 分解 |
| 想被拷问 / 压力测试这个想法 | grill-me skill | 设计访谈，每个岔路问你，产出交接物喂给分解（§2.2） |
| 开工 / 实现 / 加个功能 | implement-feature skill | 走 §2.4 全流程：基线、红→绿、闸门、报告 |
| 修 bug / 测试挂了 / 报错了 | fix-bug skill | 先复现、先写会失败的回归测试、围绕证据修 |
| review / 审查 / 看看这个 diff | review + code-reviewer | Iron Law 评审（症状→后果→修法，P0–P3），只 REJECT 不改码 |
| 记坑 | memory.sh | 五段式入库，Detection 自动进验证矩阵 |
| 回到第 N 回合 / 撤销改动 | /restore（harness-checkpoint） | 列回合给你看，确认后恢复该回合快照（含新建文件） |
| 跑自测 / 跑 deliver / 抽查一下 | tests / deliver.sh | 真实执行并回报，你可亲手复跑对账 |
| 并行 / 高风险 / 跨会话多任务 | plan-execute skill | 纵向切片 + wave 纪律：写集不重叠，每波收口 |
| 架构深化评估 | improve-codebase-architecture skill | 产出评估不实施，**仅人触发** |

`/restore` 走斜杠菜单；其余为自然语言触发词。

## 4. 卡住了，查这里

先对号，再看对应条目：

```mermaid
flowchart TD
    Q{"卡在哪？"}
    Q -->|"编辑源码被拦"| S1["→ 条目 1：HC 未勾齐"]
    Q -->|"deliver 红在 1/6"| S2["→ 条目 2：审批证据缺失 / 纯追加违规"]
    Q -->|"deliver 红在 2/6"| S3["→ 条目 3：构建面钩子"]
    Q -->|"deliver 红在 3/6"| S4["→ 条目 5：verify 单项，--test 窄重跑"]
    Q -->|"deliver 红在 4/6"| S5["→ 条目 4：新增回归，修码或重拍基线"]
    Q -->|"弹了确认框"| S6["→ 条目 8：ask 禁区命中，放行是设计"]
    Q -->|"想撤销 / 回退"| S7["→ 条目 9：/restore"]
    Q -->|"CI 与本地不一致"| S8["→ 条目 6：git 环境差异"]
```

**1. "edit 被拦截 / 编辑源码需要确认"。** 先查：`cat .harness/tasks/current.md`，看 Human Confirmation 节有没有未勾项。解法：回会话逐条回复，让 agent 记录"用户回复"后勾选。文档编辑不受 HC-GATE 限制；若仍被拦，拦截提示第二行写明原因。guard 拦的就是绕闸行为，改它的源码解决不了你的问题。

**2. deliver 红在 1/6（审批与合规预检）。** 报审批证据缺失：HC 勾选行没带"用户回复："证据，按条目 1 补答。报纯追加违规：`.harness/append-only.txt` 声明的文件本批删除行超阈——信号是"追加面文件被整页重写"，把该文件恢复成纯追加；若声明本身错了，改声明属配置域动作，需你确认。

**3. deliver 红在构建面（2/6）。** 查 `cat .harness/build-step.sh`：这个钩子默认纯注释（未启用），启用后任何非注释命令失败都阻塞。把命令修对，或注释回去。

**4. deliver 红在回归对比（4/6）。** 报的是"基线原本通过、本次新增失败"。对报出的检查名单独跑一遍（`bash scripts/verify.sh --test <名>`）：真回归就修代码；环境波动（工具链升级之类）确认后重跑 `bash scripts/baseline.sh snap` 更新基线。别改 checks.tsv 放行：那是改考卷。

**5. verify 某项红了但你认为不该红。** `bash scripts/verify.sh --test <名>` 单项重跑定位；失败项是踩坑记忆闸门（名字形如 `guardrail:M012`）时同样支持单跑：`bash scripts/verify.sh --test guardrail:<编号>`，编号不在注册表会报 E_TEST_GUARDRAIL_NOT_FOUND 显式失败，不会静默假绿。确属误报，改 checks.tsv 对应行；这是考卷变更，需要你确认（§5）。

**6. 用例在 CI 红、本地绿（或相反）。** 典型根因是宿主机 git 配置差异（quotePath、仓库没配 `user.name/user.email`）。新仓库先配好 git identity；测试套件对已知环境依赖已自带显式处理。

**7. node 太老。** 低于 22.6 时 `.ts` 语法检查会报"node 版本过旧"，升级即可；该项红不影响 harness 主流程（独立闸门）。

**8. 被禁区弹了确认框。** ask 类规则（`git push`、`sudo`）命中时弹原生确认框，你同意就放行，这是设计不是 bug。加自己的禁区见 §6。

**9. 想回到几步之前。** 对 pi 说 `/restore`，选回合确认后恢复未提交改动（不碰提交历史）。restore 执行前会自动先存一次当前快照，防手滑。

**10. GIF 重录和文档截图不一致。** 正常的：真实模型调用，每次行为不同。要"每次都一样"只能脚本回放，那就成了假实录。

## 5. 你的责任边界

**两道审批是你的，不能外包。** 审批 1 = HC 清单逐条回复（给答案，不是点"同意"）；审批 2 = 读报告、抽查、决定收不收。"通过"这个词只能你说。

**`.harness/` 配置是考卷，改它要过你。** checks.tsv、required-files.txt、forbidden.txt、append-only.txt、memory.tsv、hygiene.tsv 的增删改未经确认属于禁区（harness-guard 有对应拦截，deliver 有 confgate 对账）。让 agent 自己改验证矩阵，等于让考生改答案。

**agent 何时必须先问你，由风险分层决定**：文件数是信号不是规则，一个文件的 auth 改动也是高风险：

```mermaid
flowchart LR
    OP["agent 要动手"] --> R{"风险？"}
    R -->|"低：读码/写文档/生成测试"| A["直接做"]
    R -->|"中：改业务代码/配置/装依赖"| B["做完在报告里说明"]
    R -->|"高：DB迁移/删文件/生产/密钥/钱/公开契约"| C["动手前必须问你<br/>guard ask/deny 兜底"]
```

**四条禁区**（未经你确认禁止）：破坏性动作（`rm -rf`、force push、reset --hard、动 secrets）；删失败测试或改测试迁就坏实现；静默改 `.harness/` 配置；把需求级缺陷藏在实现里顺手修（正确动作：打回 propose 重议）。

## 6. 深度定制

### 6.1 验证矩阵

每行 `名称<TAB>命令[<TAB>模式[<TAB>作用域]]`，`#` 行注释，命令以仓库根为工作目录。加新检查先"空跑看基线"：本来就红的进 baseline 记账，别让新闸门背旧账。silent/cache 模式、cache 第四列 scope（输入面声明，域外改动不重跑；目录声明不存在=fatal）的语义详见 [docs/checks-design.md](docs/checks-design.md) 与 checks.tsv 头注释。

### 6.2 必交文件与禁区清单

required-files.txt 一行一个 glob（deliver 先做存在性检查，缺即阻塞且不浪费构建）；forbidden.txt 一行一条正则，非法正则只跳过该行并告警。

hygiene.tsv 是注释卫生闸的配置：每行 `目录<TAB>PAT(ERE)<TAB>说明`，声明"扫哪个目录、抓什么措辞形态"（比如对外文档里不该出现的内部术语）。规则四条：

- **列格式**：目录写 `.` 或 `./` 表示仓根顶层文件（非递归，只扫 README 这类根目录文档）；你的项目目录结构不同（如源码在 src/）就在这里登记实际目录，不必改引擎脚本；PAT 留空则用星号行的词表。
- **星号(*)特殊行 = 本仓全局词表**：新发现的违规措辞形态追加在这里（改配置走确认流程，不用等发版）。注意它对引擎内置词表是**整体替换不是叠加**：写了星号行，引擎侧后续新收编的形态不会自动到达你，需自行补入。多条星号行取第一条，留空视为无。
- **配错即阻断（fail-visible，指错误配置会报错停下而非默默失效）**：声明的目录不存在、行缺 TAB 分列、PAT 不是合法 ERE，都报 E_HYGIENE_CONFIG 阻塞交付——防一个 typo 把闸门静默调瞎。内置回退域（文件缺失或全注释时生效）不做目录存在性检查，只判你显式声明的行。
- **词表定位是高置信样本集**：新形态第一次靠评审抓出，第二次进词表变机械防线（和"记坑"的犯两次才上考卷同原理）。

两个边界：仓内新建的 hygiene.tsv（git 里还没有）不在 deliver 的配置面对账范围内，首轮启用请人工确认一眼扫描域；模板仓把 CHANGELOG* 排除在扫描面外（追溯性文件豁免），首装只同步注释和星号行，模板自用域行不会灌进你的仓。

### 6.3 防复发检测

memory.tsv 的 Detection 列是可执行命令，写入即成为 verify 的一项检查。给项目加检测宁可窄而准：只扫本次变更触碰的文件，全仓 grep 容易撞上示例代码和历史误写。

### 6.4 多语言诊断

诊断覆盖单源在 `scripts/diag.sh` 头注释：内置 `.sh/.bash/.ts`；加新语言写 `.harness/diag.tsv`（`glob<TAB>命令模板`，表优先覆盖内置，go/rust/py/ts 示例在注释里），缺检查器时明确提示"诊断未完成"，不冒充通过。模板自带一行 `*.md → scripts/taskid-leak.sh --file`：任务编号写进 Markdown 落盘后当场报命中（防线前移，不等收口全量）；判定与 checks.tsv 的 task-id-leak 行同一脚本同一规则，无已注册编号的仓零输出零成本。

### 6.5 计时与开关

`VERIFY_TIMING=1 bash scripts/verify.sh` 逐项计时（慢先量化再优化，别猜）；`SYNC_REPO` 供跨仓同步场景，不设则跳过。

每轮 verify 输出末尾有一行「矩阵对账」：实跑数 + 缓存复用数 + 跳过数应等于 checks.tsv 的矩阵行数。三者对不上，说明有检查被重复计数或被静默漏掉——此时本轮直接报 E_VERIFY_IDENTITY_SUM 并阻塞，因为计数说谎时全绿结果不可信。

### 6.6 重录 demo（模板仓专用）

`bash tools/record-demo.sh` 重录整条管线；提示词用 `DEMO_P1` / `DEMO_P3` 可覆盖；`DEMO_PROJECT=/path` 用任意真实项目演示（当前 demo 素材 = pi-harness-example 副本：布景 --min 边界缺陷，布景红灯经 `node --test` 验证后才开机，原仓零改动）；只遮用户名和家目录，不遮 agent 行为。产物三件：`assets/demo.gif`（README 预览）、`assets/demo.cast`（掩码后源文件，改渲染参数可 agg 直接重渲免重录）、`assets/demo.mp4`（需 ffmpeg；逐字平滑渲染 1920×1080，平滑仅呈现层插值、内容零改动；README 原片链接经 jsDelivr 分发；缺 ffmpeg 跳过并提示）。注：终端实录的帧率真相——画面只在输出瞬间变化，平均帧率低于渲染上限是固有属性，对外描述只说分辨率不说 fps，细节见脚本头注释。

### 6.7 闸门拦截账本

deliver 各阻塞出口与 harness-guard 的 deny/ask/HC-GATE 命中，逐事件追加 `.harness/` 下的 `gate-log.tsv`（六列：UTC 时间/来源/门名/reason code/涉及对象/结果；格式与容错单源 `scripts/gate-log.sh`）。只记拦截不记 PASS——绿批零行，账本低频可长驻。观测面 fail-open：账本不可写时裁决与输出和正常态逐字节一致。账本定位=本地遥测：不入库（首装自动补 .gitignore 行）、默认 1000 行封顶轮转（GATE_LOG_MAX 可调，只保最新尾部——审计读近期形态而非全量史）。聚合一行：`cd .harness && cut -f3,4 gate-log.tsv | sort | uniq -c`。

## 7. 验收清单

**第一天（装完当场）：**
- [ ] 重启会话后，每轮开头能看到 harness 状态块
- [ ] "跑一下 harness 自测"全绿
- [ ] `.harness/checks.tsv` 已填，每一项单独跑过一遍
- [ ] 配了 `git config user.name/user.email`

**第一个任务（走 §2）：**
- [ ] 规格需求段没有实现层细节，Diagnostics 要素对齐 task-template
- [ ] HC 清单每条带"用户回复："，且你逐条回复过
- [ ] 有会红的测试先落盘，后实现
- [ ] deliver 全绿，且你**亲手复跑过一次**
- [ ] current.md 已归档，同批变更一次 commit

**第一周：**
- [ ] 说过一次"记坑"，新条目进了 `verify.sh` 输出
- [ ] 被 ask 类弹过至少一次确认（拦截活着）
- [ ] 试过 `/restore` 并取消
- [ ] 高风险变更走过一次 qa 或 code-reviewer

**一个月后：**
- [ ] required-files.txt / forbidden.txt 按项目实际改过
- [ ] AGENTS.md 已并入你的项目规约
- [ ] 需要独立验收层的话，pi-subagents 已装
