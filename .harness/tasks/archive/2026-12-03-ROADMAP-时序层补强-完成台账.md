# ROADMAP：时序层补强（G1 编辑诊断回路 / G3 回合级回滚 / G2 进度锚点注入）

> 来源：2026-12-03 缺口分析（对齐 pi 1.7.0 原生能力 + 本 harness 三层不信任模型）。
> 裁决：G1/G3 为真缺口（时序层兜底，零工具税）；G2 为既有 harness-status 的增强（不新建 tasklist 工具，计划锚点单源仍是 `.harness/tasks/current.md`）；G4 后台进程 / G5 浏览器自动化不立项。
> 共同约束（引 architecture.md / AGENTS.md，不重复条文）：单源无漂移（不变式 5）；扩展优先事件钩子，不新增可调用工具（工具税）；生成/本地产物不入库。
> 每个任务 apply 前再走一次默认 propose 产出 current.md（本 ROADMAP 审批 = 人工审批 1 的"分解对不对"；各任务 HC 假设归位见下）。

---

## T-G1 编辑后诊断回路（edit/write → 增量检查注入）

**职责**：编辑类工具命中源文件后，自动跑该文件对应的**最窄增量检查**，把报错注入工具返回值；通过则静默。目标：把反馈环从 settle 级（harness-stop）收窄到 edit 级，压每一轮的编辑错误率。

**Scope 边界**
- 允许：新建 `.pi/extensions/harness-diag.ts`；诊断命令逻辑的独立可测载体（脚本或纯函数，apply 时定）；`tests/` 新增回归测试；`.harness/checks.tsv` 新增本任务闸门行（→ 假设 A5，禁区 3 需确认）。
- 不允许：修改 harness-guard / harness-status / harness-stop 现有行为；在扩展内新写一套语言判定表（必须复用 checks.tsv 单源）；修改现有 checks.tsv 行语义。

**Acceptance Criteria**（GWT，无实现层信息）
1. Given 一次编辑使某受检文件进入"检查失败"状态，When 该编辑工具返回，Then 返回值中包含该文件对应检查的诊断输出（无需模型另行发起验证即可看到错误）。
2. Given 一次编辑后检查全部通过，When 工具返回，Then 不追加任何诊断文本（不污染上下文）。
3. Given 编辑的文件不属于任何受检类型，Then 行为与现状完全一致（零开销路径不误触发）。
4. Given 诊断执行超时或工具链缺失，Then 明确标注"诊断未完成"，禁止把"没跑成"呈现为"通过"（fail-visible，非 fail-closed 阻塞编辑）。
5. 性能预算：命中缓存/小文件的单次注入延迟以实测为准，预算数值进 HC（A4）。
6. 上述 1–4 有自动化回归测试且注册进 verify（红→绿）。

**关联假设**（apply 前逐条确认）
- A1：诊断命令**单源复用 checks.tsv**（本仓库即 syntax-bash / extensions 的 tsc 类检查），不在扩展里维护第二套映射。
- A2：本任务范围 = **本仓库通用上模**（.sh + .ts 两类触发），非通用多语言框架（ruff/go vet 等留后续任务）。
- A3：write 工具与 edit 同等覆盖；bash 内改文件不在本期范围（时序层拦不住，属已知限制）。
- A4：单次诊断延迟预算暂定 ≤5s（待实测校准），超时策略按 AC4。
- A5：需在 checks.tsv 追加闸门行 + .gitignore 可能追加诊断缓存目录——**禁区 3 需用户显式确认**。
- A6：pi 1.7.0 `tool_result` 事件可改写返回值（docs/extensions.md 已核实存在该事件；若实现时发现语义不符 → 打回 propose）。

**依赖**：无（与 T-G2/T-G3 写集不相交，checks.tsv 除外，见全局依赖说明）。

---

## T-G3 回合级 checkpoint / 回滚（大重构保险丝）

**职责**：按回合自动快照工作区未提交变更，改坏时可回到任一历史回合的文件内容态；给"撤销未提交改动"提供安全出口，替代 `git checkout <file>`（实证教训：onchain-mev 2026-11-23 误伤 40 分钟工作，bm lessons 在案）。

**Scope 边界**
- 允许：新建 checkpoint 扩展（事件钩子）+ 配套脚本（如 `scripts/checkpoint.sh`，形态 apply 时定）；`tests/` 新增回归测试；`.gitignore` 追加 `.harness/checkpoints/`；`.harness/checks.tsv` 新增闸门行（→ B5）。
- 不允许：修改 baseline.sh 语义（状态快照与内容快照共存，不合并）；任何对用户已提交历史的改写（reset/rebase/amend）；快照产物入库。

**Acceptance Criteria**
1. Given agent 连续多回合修改多个文件，When 用户请求恢复到第 N 回合，Then 工作区未提交文件内容与第 N 回合快照一致，且 commit 历史不受影响。
2. Given 无任何修改的回合，Then 不产生新快照（增量、无空转）。
3. Given 大工作区（脏文件多/文件大），Then 每回合快照开销有界——具体阈值实测后定（→ B3）。
4. Given 快照目录缺失/损坏，When 请求恢复，Then 明确报错并列出可用回合，禁止静默部分恢复。
5. 恢复入口对用户可用（形态见 B2），且在 AGENTS.md 禁区 1 处形成呼应（文档更新随任务 commit）。
6. AC1–4 有自动化回归测试且注册进 verify（红→绿）。

**关联假设**
- B1：触发粒度 = **回合结束**（模型一次应答后），非"每次工具调用"（后者快照过碎、开销失控）。
- B2：恢复入口形态：斜杠命令（如 `/restore`）+ 脚本双入口？还是仅脚本？——本仓库有 /deliver 类先例可循，倾向斜杠命令，待确认。
- B3：保留策略：每会话保留最近 N 回合（N 待定）或 session 结束清理——防磁盘膨胀，待确认。
- B4：仅覆盖 git 仓库内工作区；非 git 项目本任务不适用（本仓库是 git，OK）。
- B5：checks.tsv 追加闸门 + .gitignore 修改——禁区 3 / 本地产物约定，需用户确认。

**依赖**：无。与 T-G1 互补（G3 管"改坏了退回去"，G1 管"改错当轮知道"）。

---

## T-G2 harness-status 进度锚点增强（防长任务/compaction 后漂移）

**职责**：每轮状态注入中带上 `.harness/tasks/current.md` 的**未勾选验收/HC 项摘要**，使"做到哪了"在 compaction 后仍不丢失；不新建任务清单工具（计划锚点单源不变）。

**Scope 边界**
- 允许：修改 `.pi/extensions/harness-status.ts`；`tests/` 新增/扩展该扩展的行为测试。
- 不允许：新建独立 tasklist 工具（工具税裁决）；修改 deliver.sh 的 HC 机械校验逻辑（闸门归属不变）；AGENTS.md 流程条文改动（如需，另立 propose）。

**Acceptance Criteria**
1. Given current.md 存在且有未勾选 `- [ ]` 项，When 新一轮状态注入，Then 注入内容含这些未勾项（条数上限内，全文不注入）。
2. Given current.md 不存在或全部已勾选，Then 注入显示"无进行中任务/已全部勾选"或按现状静默（形态二选一，apply 时定，不影响 AC1）。
3. Given 未勾项很多（如 >20 项），Then 注入总长度有界（截断并标注剩余条数），不显著挤占上下文。
4. AC1–3 有自动化回归测试（红→绿）；若需注册闸门同 B5 流程确认。

**关联假设**
- C1：注入 = 未勾项**列表**（原样行文本，含「用户回复：」证据行过滤后的真实未确认项），非任务全文摘要。
- C2：本增强不改变 deliver.sh 判定——status 注入是可见性，闸门仍是硬判。

**依赖**：无。三任务中最小，可作首个交付热身。

---

## T-G4 多语言诊断映射表（diag 项目侧可配置，2026-12-03 追加提案）

**职责**：让诊断覆盖面由消费项目自声明——`.harness/diag.tsv` 映射表（glob → 检查命令），补齐 go/rust/python 等语言接入点；模板保持语言中立（lang-neutral 闸门不破），内置 .sh/.ts 规则零回归。与 checks.tsv 同哲学：「检查什么」是项目配置，不是框架代码。

**Scope 边界**
- 允许：修改 `scripts/diag.sh`（读表与优先级逻辑，含「是否受检」判定出口）；修改 `.pi/extensions/harness-diag.ts` 的受检门（仅改为同源引用，rc 语义/注入格式/零开销早退约束不变）；`tests/harness_test.sh` 新增 T20；USAGE.md/README.md 新增表用法节；`.harness/diag.tsv` 模板侧不存在或空表 = 合法态。
- 不允许：引入任何真实语言工具链作为测试依赖或模板默认规则（测试一律用伪检查命令 fixture）；改 harness-guard/stop；改 checks.tsv 既有行（追加 syntax-* 闸门行需再走禁区 3 确认 → 归入 HC）。

**Acceptance Criteria**
1. Given 消费项目声明了某文件类型的诊断规则，When 该类型文件被 edit/write 落盘，Then 自动执行声明的命令并沿用既有 rc0/1/2 注入契约（模板不依赖目标工具链存在，行为由测试伪命令 fixture 验证）。
2. Given 无 diag.tsv（或空/全注释），Then 行为与 9b8905c 逐字节一致（内置 .sh/.ts 规则零回归）。
3. Given 表条目声明的检查器在运行环境缺失，Then rc2 fail-visible「诊断未完成」，禁止假绿或静默跳过。
4. Given 表行格式非法（缺列/空命令/非法 glob），Then 该行跳过且注入「诊断未完成」+行号提示，**内置规则不得因坏行失效**（fail-safe）。
5. Given 表内同 glob 规则与内置重叠，Then 表优先覆盖内置（项目可用 tsc 级检查替换语法级），单源仲裁规则显式定义且有测试钉住。
6. 「是否受检」判定与诊断命令同源（同一载体提供，禁止扩展内维护第二份 glob 清单），T14/T18 同款防线断言。
7. lang-neutral 与 syntax-bash 既行闸门对新代码全绿（模板侧零专属命令字样）；AC1–6 测试红→绿。

**关联假设**（编号续全局）
- D1：表格式对齐 checks.tsv（TAB 分隔、`#` 注释、第三列 mode 暂不引入——命令自带输出语义，rc 沿用 0/1/2 契约）。
- D2：命令模板中文件名以固定尾参传入（非任意字符串插值）；diag.tsv 信任级 = checks.tsv（项目配置文件，非不可信输入），不另加转义层——如需更严请指出。
- D3：延迟预算 5s 不变；重命令（cargo check 类）项目侧自决是否入表（超预算自然 rc2 fail-visible，框架不预判）。
- D4：多 glob 命中同文件时取首个匹配行（表序即优先级）。
- D5：需向 checks.tsv 追加 diag 表回归闸门行的部分 → 禁区 3 逐次确认，不单次授权。

**依赖**：前置 T-G1（已入库 9b8905c）。与 T-G3 无冲突面（G3 写 checkpoint 扩展/脚本；G4 写 diag.sh/扩展受检门/测试尾段），可并行但共享 tests 尾段需串行 commit。

---

## 全局：执行顺序与冲突面

- **顺序建议**：G2（最小热身，约 0.5h）→ G1（价值最高）→ G3（工作量最大）。若并行：G1/G2/G3 写集两两不相交，**唯一冲突面是 checks.tsv 与 tests/harness_test.sh**——并行时各自新增行须分属不同 commit 顺序合入（append-only 纪律，compliance.sh 可验）。
- **禁区 3 汇总确认**：三个任务都可能向 checks.tsv 追加行、G3 需改 .gitignore——一次性在此请用户确认"允许本 ROADMAP 内任务追加（不修改既有条）"。
- **收官（2026-12-03）**：G2 ✅（5ce0844）、G1 ✅（9b8905c）、G4 ✅（本次 commit）、G3 ✅（本次 commit，双独立验证首轮双 FAIL→修复后 APPROVE/PASS）。四任务全部入库，时序层缺口闭环（进度锚点/编辑诊断/多语言表/回合回滚）；G3 遗留 P2-N2+P3 已开上方跟进票。
- 每任务完成走全三段式：baseline snap → TDD 红绿 → deliver.sh 全绿 → 一次 commit → current.md 归档。
- **跟进（G1 评审 P3-3，待禁区 3 确认）**：checks.tsv `extensions-present` 行未含 harness-diag.ts（本任务禁改既有行，守界）——后续小任务追加，或 G3 一并处理时授权。
- **跟进（G3 复检 P2-N2/P3，待立项）**：①snap 未记录 tracked/untracked 集合，restore 对"快照时本就未跟踪且缺失"的路径会连索引登记（找回副效应，建议 sidecar 记 git ls-files）；②revs 手删后编号重起同撞静默覆盖（撞号先 rev-parse 比对报错）；③nres 不计 C 行/git mv 新路径报数欠准；④扩展脚本路径可加 --show-toplevel 兑底；⑤G1/G3 交付后建议一次 memory.sh 五段式沉淀（M003 全角变量名坑三度重现、快照产物自污染链、-- . pathspec 按索引解析）。
- 已关（T-G3F 2026-12-03，用户"按 ROADMAP 跟进票开工"）：①②③④全部交付（HC 四项已确认：①收窄到仅快照时已跟踪连索引、②自增避让、④静默锚仓库根；sidecar=tracked.N.lst，无清单老快照降级声明；另修 cat-file 穿写符号链接危害——T21 fakebin 真实暴露，T22 钉目标内容不变+链接以链接形找回）；⑤已关（M005）。tsc 类检查由 diag.tsv 示例行覆盖不写代码。
- **新跟进（T-G3F 评审 P3 残余）**：①ref 存在但对象损坏时撞号循环判"空号"静默覆盖坏 ref（可 cat-file -e 区分）；②外部手删 ref 不删 sidecar → tracked.N.lst 泄漏（量级小）；③分流循环逐路径子进程 O(n×m)，大仓可集合化（code-judo，性能非正确性）；④嵌套回退布局（工程目录≠git 根）refs 落外层仓、revs 落工程目录——分离面自愈于撞号避让，待扩展注释披露；⑤预扫后 UNTR 循环对已存在非冲突路径仍重做 cat-file/ln 一轮（评审 code-judo，可跳过优化）。另：**M003 死闸门待授权**——存量 Detection 嵌套引号使 `\$` 塌缩为行首裸 $，BSD grep 当锚永不命中（评审实证，恒绿假象）；修法已验证：模式改 `[$]` 类；触禁区 3，待用户点头后改 memory.tsv 该行并重扫全仓。
- 已关（2026-12-03 用户授权的闸门/记忆收尾）：G1 跟进的 extensions-present 追加 diag/checkpoint 两扩展 ✅；⑤沉淀 ✅——M005（pathspec/索引陷阱，Detection=沙箱行为级探针含 KEEP 裁剪断言，兼捕自污染回归）入库即绿；M003 三度重现系其既有全仓闸门捕获自修，不重复建票（单源）。附带发现：harness-guard 对命令字符串内嵌的 rm -rf 变体（-r -f/-fr）也归一化拦截——Detection 类命令需避开该词形（改用 find -delete）。
- **披露（G1 审批 2）**：ROADMAP A1「单源复用 checks.tsv」在实现层反转为「单源在 scripts/diag.sh、checks.tsv/扩展复用同源」——反漂移语义等价且更强（可测原语）；另 G1 Scope 补录 README.md 文档同步（扩展清单不更即漂移），QA/评审均已披露。高风险判据：G1/G3 触碰工具链时序层（影响每轮行为）→ 各任务交付时按不变式 3 走一次 code-reviewer 只读评审。

# Human Confirmation（ROADMAP 级，待人工审批 1）

- [x] 需求我理解为：把缺口分析的 G1（编辑后自动诊断注入）、G3（回合级快照回滚）、G2（current.md 进度注入 status）立项为三个独立任务，按 ROADMAP 边界执行。 | 用户回复：确认（2026-12-03，对全部 6 条待确认项一次性确认，未提异议项按 ROADMAP 建议值）
- [x] 假设 A1/A2（诊断单源复用 checks.tsv；本期范围限本仓库 .sh+.ts，不做通用多语言框架）。 | 用户回复：确认
- [x] 假设 A3/A4（write 同等覆盖、bash 内改文件为已知限制；延迟预算 ≤5s 待实测）。 | 用户回复：确认
- [x] 假设 B1/B2/B3（回合结束粒度；恢复入口形态；保留策略）。 | 用户回复：确认（B2 按建议双入口 /restore + 脚本；B3 建议值默认每会话保留最近 20 回合，G3 propose 时若实测过大再调）
- [x] 假设 C1/C2（未勾项列表注入、长度有界；不动 deliver 闸门）。 | 用户回复：确认
- [x] 禁区 3 确认：允许三个任务向 checks.tsv **追加**闸门行（不修改/删除既有条）、G3 向 .gitignore 追加 checkpoints 目录。 | 用户回复：确认
- [x] 执行顺序确认：G2 → G1 → G3（还是并行 wave？）。 | 用户回复：确认（按推荐顺序串行；G2/G1 已交付入库）

**T-G4 追加待确认（2026-12-03，审批 1）**
- [x] G4 需求我理解为：新增 .harness/diag.tsv 项目侧映射表使 go/rust/python 等可声明式接入诊断回路，模板保持语言中立、内置规则零回归 | 用户回复：确认（2026-12-03，4 条一次性确认）
- [x] 假设 D1–D4（表格式对齐 checks.tsv；文件名尾参传递且 diag.tsv 信任级=checks.tsv 不加转义层；5s 预算不变、重命令项目自决；多命中取首行） | 用户回复：确认
- [x] 顺序裁决：G3（回滚保险丝）与 G4（多语言表）谁先？建议 G4 先行（小件、刚写完 diag 热区新鲜、风险面小），G3 收尾 | 用户回复：确认（按建议 G4 先、G3 收尾）
- [x] 禁区 3（D5）：G4 向 checks.tsv 追加闸门行的权限（仅追加既有红线不变） | 用户回复：确认（apply 判定：回归由 harness-test 覆盖，无需追加闸门行，授权保留不用）
