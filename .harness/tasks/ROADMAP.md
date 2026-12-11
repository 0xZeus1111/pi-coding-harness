# ROADMAP：开项清单（Open）

> 本文件只放**未完成**任务；完结台账随批归档（上一批 → `archive/2026-12-03-ROADMAP-时序层补强-完成台账.md`）。
> 新一批立项由 propose 任务分解模式（design.md → ROADMAP.md）重新生成，不往本文件回填历史。

## 待立项：存量注释流程坐标清理（hygiene 闸升级前置，2026-12-11 记）

- 现状：tests/ 旧组注释约 15 处「评审 P1-1/P2-1 钉」+ scripts/diag.sh 头「（D4）」类历史决策号——hygiene 闸按增量口径不误伤存量，清理后天然升级全域有效。
- 动作：逐处改写为自包含理由（§5.3 自查问句），保留信息不保留坐标；T31 夹具行带 hygiene-ignore 标记属合法钉形态，不动。

## 待立项：会话内自动 onboarding（npm 一行收敛后续，2026-12-11 审批拍板另立一票）

- 目标：`pi install npm:pi-coding-harness` 用户进入未装机构的项目时，扩展（如 harness-status）检测到缺 scripts/.harness 机构，提示用户一行 `npx -y pi-coding-harness .` 完成完整安装。
- 风险层：涉 `.pi/extensions/`（时序强制层，高风险）；检测不得拖慢每轮注入；提示文案需与 HC-GATE 语义一致（预览态禁碰源码闸门文件）。
- 前置契约：本票（npm 入口）发布后，以真实 `pi install npm:` + 新会话验证 bin/入口可用，再拆本票规格。

## 待立项：T-G3F 评审 P3 残余（checkpoint 边角，2026-12-03 记）

- ① ref 存在但对象损坏时，撞号循环判"空号"静默覆盖坏 ref（可用 `cat-file -e` 区分损坏/空号）
- ② 外部手删 ref 不删 sidecar → `tracked.N.lst` 泄漏（量级小）
- ③ 分流循环逐路径子进程 O(n×m)，大仓可集合化（code-judo，性能非正确性）
- ④ 嵌套回退布局（工程目录 ≠ git 根）refs 落外层仓、revs 落工程目录——分离面自愈于撞号避让，待扩展注释披露
- ⑤ 预扫后 UNTR 循环对已存在非冲突路径仍重做 cat-file/ln 一轮（可跳过优化）

**优先级判断**：①②正确性边角（低频高后果），③⑤纯性能，④文档披露——立项时按此分层裁剪。
