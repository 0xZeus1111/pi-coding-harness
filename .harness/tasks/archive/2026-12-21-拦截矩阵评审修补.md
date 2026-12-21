# Task

落实本轮拦截设计评审的修补（评审对象：harness-guard 四道防线 + confgate + AGENTS.md 禁区表述）：消除两处"文字声称的防线在工件层不存在"的失配（P1），补四处 fail-open（出错时静默放行）/误伤点（P2），全部新行为进验收套件。

具体对应评审发现：
- P1-①：AGENTS.md 禁区 1 点名 `git checkout <path>` / `git restore <path>` 并称"deny + forbidden.txt 双重兜底"，实际矩阵无此形态、forbidden.txt 无生效行——按本仓 rules-lifecycle 文档的术语，这是"漏转写"：文字声称有硬保护，工件层没有。
- P1-②：AGENTS.md 风险分层表称"部署生产/修改密钥"有"ask 类拦截兜底"，矩阵无法判定这两类形态，措辞超出机制覆盖面。
- P2-③：forbidden.txt 某行含非法正则字符会让整层静默失效（一个 try 包全部行的构造），违反本仓"静默零命中=调瞎闸门要 fail-visible（说不出话也算异常，要喊出来）"的既有原则（hygiene.tsv 头注释同款问题已有判例）。
- P2-④：`git push --force-with-lease`（Git 官方推荐的安全替代）被 `\bgit push --force\b` 词边界误伤、deny 级全拒且无确认通道，命中"误伤→用户绕路"失效模式。
- P2-⑤：guard 的判定依赖进程工作目录=项目根，目录不同时整条拦截链静默失效且无任何提示（代码注释已自认，缺呈报面）。
- P2-⑥：`git clean -f` 类删除形态不在矩阵（取舍项，见 HC4）。
- 连带：confgate 补救文案教用户跑"git checkout -- <文件>"回滚——若 checkout 进确认面，该文案会教用户撞自家闸门（措辞耦合点，deliver.sh:78 有同类"提取式耦合"先例注释）。

# Scope

允许修改：
- `.pi/extensions/harness-guard.ts`（矩阵与 forbidden 构造）
- `.pi/extensions/harness-status.ts`（未锚定告警行的落位候选）
- `scripts/confgate.sh`（补救文案措辞，不改判定逻辑）
- `tests/harness_test.sh`（新增验收测试组）
- `AGENTS.md`（禁区 1 落位标注、风险分层表措辞收缩）
- `README.md` / `README.en.md` / `USAGE.md`（测试组计数同步，doc-test-count 闸门强制）
- `CHANGELOG.md`（纯追加：消费者可见的行为断点一行）

不允许修改：
- `.harness/` 六件配置（checks.tsv / required-files.txt / forbidden.txt / append-only.txt / memory.tsv / hygiene.tsv）——改动即触发 confgate 审批对账，本任务默认绕开；确需改（见 HC4）须回炉补 HC 点名条目
- `scripts/verify.sh` / `scripts/deliver.sh` / `scripts/tasklist.sh`（判定面与拦截面分离，本任务只动拦截层）
- `docs/` 各专文（本任务只改代码与 AGENTS 表述；文档同步另议，不混批）

# Context / Inputs

- 评审全文：本次会话（2026-12-21），已逐条对照源码行号
- `.pi/extensions/harness-guard.ts`（DENY :23-30、ASK :36-43、forbiddenPatterns :47-57、hcAudit :72-84、isProtectedSource :96-102）
- `.harness/architecture.md` §5（追求简单/注释原则/编号不出域）
- `docs/rules-lifecycle-design.md`（落位分层判据：动作形态→拦截点、代价×可判×误伤三重门——本方案的理论口径单源）
- AGENTS.md 禁区 1 与风险分层表、`.harness/hygiene.tsv` 头注释（fail-visible 先例）
- `tests/harness_test.sh` 既有 guard 行为测试组（写法样板）
- 探针实测结论：子代理会话的 tool_call 同样被 guard 覆盖（无需补面）

# Constraints

- **语言中立**：新增测试不依赖任何语言工具链命令（引擎脚本域有 lang-neutral 闸门盯防，测试夹具用 git/文本级操作）
- **单次 tool_call 同步开销保持毫秒级**：判定挂在每次工具调用上（tasklist 审计有 220ms→<50ms 的提速先例注释），forbidden 逐行隔离不得引入分钟级 IO
- **判定单源不破**：HC 判定继续委托 tasklist.sh，不在 TS 复刻；reason code 新增值先在本规格 Diagnostics 节列出
- **不新增假绿/假红**：未锚定告警是呈报面（喊出来），不得升级为误伤性阻塞；坏行隔离后其余行必须照常可拦
- **编号不出域**：交付物（代码/测试/CHANGELOG）不引用评审过程坐标（architecture.md §5.3）
- **计数单源**：测试组新增数与三处文档同步由 doc-test-count 闸门钉住，禁止手改数字不跑闸门

# Acceptance Criteria

1. **回滚命令进确认面**：Given 一次 bash 工具调用包含 `git restore <path>` 或 `git checkout -- <path>`，When guard 判定时，Then 按"需人工批准"类处理（批准→放行；拒绝或超时→拦截并返回含 reason code 的提示）；套件新增测试组钉住该行为且全绿。
2. **安全强推不再被全拒**：Given bash 调用 `git push --force-with-lease ...`，When guard 判定时，Then 不再命中直接拒绝级，而是进入人工确认通道；同时 `git push --force` 保持直接拒绝。两组行为均有测试钉住。
3. **禁区表坏行不连坐**：Given forbidden.txt 含一行非法正则形态 + 若干正常行，When guard 加载禁区表，Then 正常行照常逐条命中拦截，坏行以可见方式呈报（拦截提示或每轮注入的告警行，二者之一，实现细节归 apply）；不再出现"一行坏、整层静默失效"。有测试钉住。
4. **未锚定可见**：Given agent 会话的工作目录不含 `.harness/`（非项目根），When 该轮对话开始，Then 注入给模型的上下文（或等效可见输出）包含一条"拦截链未锚定项目根、当前不生效"的告警，禁止静默放行。有测试钉住。
5. **文字与工件对账**：AGENTS.md 禁区 1 的每种形态标注实际落位（直接拒绝 / 确认后放行 / 无机械判归评审轴），风险分层表不再出现机制覆盖不到的"兜底"声称；对账可由套件测试或评审清单执行，结论进交付汇报。
6. **耦合文案同步**：confgate 阻塞提示不再建议会触发新确认拦截的回滚命令，改为中性表述。
7. **交付全绿**：`bash scripts/deliver.sh` 退出码 0（含 doc-test-count 对三处文档计数、CHANGELOG append-only 合规、全量回归）。

# Diagnostics

行为变更任务，六项按适用填写（判据本体见 task-template，此处为本次记录）：

1. **决策点**（各一条自包含记录）：
   - 输入：`git checkout/restore` 是否进拦截面、进哪级 → 判定：进"确认后放行"级 → 依据：用户明确要求回滚是合法操作，直接拒绝会挡掉正当需求（ASK 矩阵既有设计原则同此）→ 版本：本任务交付 commit。
   - 输入：`--force-with-lease` → 判定：从拒绝级降为确认级 → 依据：误伤安全替代触发"用户绕路"失效模式（rules-lifecycle §4 三重门之误伤可接受）。
   - 输入：forbidden 行解析异常 → 判定：逐行隔离 + 呈报，不整层静默降级 → 依据：hygiene 检查头注释已把"静默零命中"定红源。
   - 输入：cwd 非项目根 → 判定：告警呈报而非强行拦截 → 依据：呈报面不新增假红（Constraints）。
2. **Reason code（拟新增，本仓暂无集中注册表，先列清单）**：`E_GUARD_FORBIDDEN_BADLINE`（禁区表存在无法编译的行，位置：guard forbidden 加载函数）；`E_GUARD_ROOT_UNANCHORED`（工作目录未见 .harness/，位置：状态注入扩展）。既有 `E_GUARD_DENY/ASK/HC_GATE` 不变。处置动作：坏行→删行或改正则；未锚定→cd 回项目根重启会话。
3. **期望/实际对比点**：测试组对每类命令断言"被拦/被放行/弹确认"三态，工具返回值即偏差记录点。
4. **复现命令**：`bash tests/harness_test.sh`（新增组随套件跑；单组可按套件既有窄跑方式执行）；夹具内嵌（临时目录 + 文本文件），无网络无共享状态。
5. **上线信号**：后续会话的 `.harness/gate-log.tsv` 出现 checkout/restore 的 guard-ask 记录 = 防线接通；verify 汇总组数增加且 doc-test-count 绿 = 计数同步完成。
6. **关联键**：gate-log 的 gate 列（guard-ask / guard-forbidden）+ reason code 串起同一现场。

# Human Confirmation（2026-12-21 人工审批 1 通过：用户回复「全部同意」，按各项建议值落位）

- [x] HC1 需求我理解为：把本轮拦截评审的 6 项发现落成代码+文字双向对齐——机制变（4 项矩阵/呈报行为）+ 文字变（AGENTS 表述收缩），新行为全部进验收套件。 | 用户回复：全部同意
- [x] HC2 checkout/restore 落位：建议进"确认后放行"级（人工批准可执行，覆盖正当回滚场景）；还是进"直接拒绝"级（对齐 AGENTS.md"三次复发实锤"的强硬语气），还是先只收缩 AGENTS.md 文字、矩阵不动？ | 用户回复：全部同意（采纳建议=确认后放行级）
- [x] HC3 force-with-lease：建议降"确认后放行"级；还是完全放行（视为无害形态从拒绝级排除）？ | 用户回复：全部同意（采纳建议=降确认级）
- [x] HC4 `git clean -f` 是否一并纳入确认级（评审可选项）？若希望改为在 forbidden.txt 加注释行说明"长尾删除形态靠用户登记"，该文件属六件配置，请点名确认授权改注释。 | 用户回复：全部同意（纳入确认级；不动六件配置）
- [x] HC5 授权修改 AGENTS.md：禁区 1 逐项标注落位 + 风险分层表删去"部署/密钥有 ask 兜底"表述——这是全仓规范的入口文件，虽非六件配置，仍单列请你批。 | 用户回复：全部同意
- [x] HC6 套件加组后果确认：测试组数 55→新增后总数，README/README.en/USAGE 三处计数随之更新（doc-test-count 强制）；CHANGELOG 追加一行消费者可见行为断点（ASK 矩阵扩形态）。均按纪律执行，无需你额外动作，列出仅为透明。 | 用户回复：全部同意（知悉）
- [x] 假设：未锚定告警落在状态块（每轮可见）而非"首次拦截时顺带提示"（触发太晚）。apply 时若有更浅实现会说明后调整。 | 用户回复：全部同意（默认采纳该假设）
