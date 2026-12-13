# ROADMAP：开项清单（Open）

> 本文件只放**未完成**任务；完结台账随批归档（上一批 → `archive/2026-12-03-ROADMAP-时序层补强-完成台账.md`）。
> 新一批立项由 propose 任务分解模式（design.md → ROADMAP.md）重新生成，不往本文件回填历史。

## 待立项：Show HN 发布票（前置就绪中，2026-12-11 更新）

- 已完成：CI 假红根因修复（taskid-leak quotePath 跨环境误报，T32 双向钉）；v0.1.4 tag + GitHub Release 已发；npm 0.1.4 已发布（registry 实测 2026-12-11T14:43Z）；示例仓已公开并幂等升级至 0.1.4（新增 hygiene.sh，verify 13 项全绿），本仓 README Roadmap 实例链接已替换；social preview / Show-and-tell 帖（issue #1，待网页转 Discussion 置顶）/ good-first issues #2–#5 / 推广文案包（~/Downloads/pi-harness-promo/）就绪。
- 刷新依赖：已销——示例装的是 v0.1.3，npm 0.1.4 发布后示例已重跑 `npx -y pi-coding-harness .` 幂等升级（2026-12-11）；~~tasklist/deliver/guard 三件同步属既定同步票范畴~~——同步票已由装机标记+升级同步机制落地销账（未改引擎文件自动同步，三件同代由升级单次收敛；存量无标记仓首轮保守采纳、二轮同步）。
- 端到端实证（2026-12-13 已销）：npm 0.2.0 发布后，公开示例仓真实走通两轮升级——首轮 `npx -y pi-coding-harness@latest .` 保守采纳（登记 31 基线不覆盖，用户自改 AGENTS.md 正确并生 AGENTS.harness.md 对照）；首轮产物未提交直接二轮→E_DIRTY_TREE 按设计拦截；提交后二轮同步 31 引擎文件、adopted 清除，git diff 零用户文件被动，开箱 verify 13/0 全绿（示例仓 commit 97e9e30）。
- 观察登记（非缺陷）：装机链路实测零摩擦；消费者侧唯一坎是自己填考卷时用了 `node --test .`（node 24 不接受该形态，属用户手册范畴）。

## 已完成：存量注释流程坐标清理（2026-12-11 落地）

- 代码域约 50 处历史渗漏（评审 P-x/裁决 B/F1/G1/AC 引用/回灌）改写为自包含理由；hygiene.sh `--full` 全域模式 + T31 升级钉——此后任何一行新渗漏注释在套件即红。

## 待立项：会话内自动 onboarding（npm 一行收敛后续，2026-12-11 审批拍板另立一票）

- 目标：`pi install npm:pi-coding-harness` 用户进入未装机构的项目时，扩展（如 harness-status）检测到缺 scripts/.harness 机构，提示用户一行 `npx -y pi-coding-harness .` 完成完整安装。
- 风险层：涉 `.pi/extensions/`（时序强制层，高风险）；检测不得拖慢每轮注入；提示文案需与 HC-GATE 语义一致（预览态禁碰源码闸门文件）。
- 前置契约：本票（npm 入口）发布后，以真实 `pi install npm:` + 新会话验证 bin/入口可用，再拆本票规格。

## 已完成：套件引擎域化（T-UP2，2026-12-13 落地）

- tests/harness_test.sh 移入引擎域：升级随引擎三态同步（存量首轮 .new 迁移，采纳后自动）；起步考卷 harness-test 默认启用（模板格自跳过）；新增 T37，计数 37。背景：示例仓实锤新引擎+旧套件代差（T30~T36 零覆盖 + T9 假红）。发版载体 0.2.1 已发（npm registry + tag v0.2.1 实证）；示例仓迁移实证完成（2026-12-13，示例 24ff7de）：首轮 .new 迁移→采纳→二轮已是最新零改动→考卷 14/0 全绿、热跑 ♻️ 命中。实证拓出两处修正随 0.2.2 载体已发（2026-12-13）：T34 模板资产格漏守卫致消费者假红（已补）；存量考卷启用行需清洗行尾注释否则 cache 静默失效——示例仓待随 0.2.2 自然升级复验同步链路。

## 待立项：版本落后被动提醒（升级票 HC-6 后续，2026-12-13 登记）

- 目标：消费者 deliver 时提示"已装版本（读 .harness/harness.lock）+ 可重跑安装器升级"，让落后状态不靠用户主动查。
- 边界：scripts/deliver.sh 属引擎域，本票发布后老装机升级即获得；措辞避开 lang-neutral 禁词（不写 npm/npx，写"重跑安装器"）。
- 前置契约：升级票发布并示例仓实证后拆规格。

## 待立项：T-G3F 评审 P3 残余（checkpoint 边角，2026-12-03 记）

- ① ref 存在但对象损坏时，撞号循环判"空号"静默覆盖坏 ref（可用 `cat-file -e` 区分损坏/空号）
- ② 外部手删 ref 不删 sidecar → `tracked.N.lst` 泄漏（量级小）
- ③ 分流循环逐路径子进程 O(n×m)，大仓可集合化（code-judo，性能非正确性）
- ④ 嵌套回退布局（工程目录 ≠ git 根）refs 落外层仓、revs 落工程目录——分离面自愈于撞号避让，待扩展注释披露
- ⑤ 预扫后 UNTR 循环对已存在非冲突路径仍重做 cat-file/ln 一轮（可跳过优化）

**优先级判断**：①②正确性边角（低频高后果），③⑤纯性能，④文档披露——立项时按此分层裁剪。
