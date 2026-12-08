# Changelog —— 模板变更记录（append-only，最新在前）

> 用途：记录消费者项目升级模板时**需要知道的行为断点**（判定语义变化 / 新增闸门 / 新增文件），一行一条；过程性改动留在 git log。
> 纪律：新条目追加在上方（按日期倒序），禁止改写/删除历史条目——本文件已入 `.harness/append-only.txt`，deliver 1/6 机械判定。

## Unreleased - 2026-12-08
- 新增本仓自检闸门 `doc-test-count`（不进消费者起步考卷，install.sh 单源生成不受影响）：README×2 的测试计数须等于 harness_test.sh 套件实际 T 组数——计数漂移已三处实锤（CI 注释 25→27、USAGE 计数页、CONTRIBUTING T1–T25 残留），第三次上考卷。
- 文档纠偏：README×2 六道闸环节的枚举改为 USAGE §2.3 指针（环节顺序 2026-12-04 曾被 fail-fast 重写翻转过，枚举=第二份真相）；CI 注释去计数；CONTRIBUTING 计数去化；README×2 贡献节补 CONTRIBUTING.md 链接（merge bar 单源在那边）。

## 0.1.2 - 2026-12-08
- README/README.en 按开源首屏纪律重构：GIF 前置、"你会得到什么"四条卖点先行、安装收敛为两行命令+四步对话；deliver 控制台走查移入 USAGE §2，测试计数同步 27 组。
- USAGE 瘦身为纯操作手册（245→约 160 行）：设计理念全部迁出至 `docs/design.md`（四层防线对四缺陷 + 七个为什么）；安装器与 npm 发布物同步携带 docs/（T27 新增安装断言）；README×2 与扩展内提示的节号引用同步更新。
- 新增 `tools/install.sh` 白名单安装器，替代旧 `cp -r` 全拷（评审发现：全拷会覆盖消费者 README/LICENSE/package.json/.gitignore，且泄入模板私有物与本仓 9 条踩坑记忆——M000 检测在消费者仓开箱必红）。契约：既有文件永不覆盖（已有 AGENTS.md 并存为 AGENTS.harness.md 供人工合并）；.gitignore 只追加运行态三行；验证矩阵下发起步版（机构自检项，harness-test 注释位）；memory 从空开始；非 git 目标拒绝；重跑幂等。新增 T27 钉住该契约（非模板仓自动跳过）；T26/T27 同步改为模板专属探针，消费者仓开箱全绿。README/README.en/USAGE 安装节同步。

## 0.1.1 - 2026-12-08
- **0.1.0 发布物携带已知红测试，本版为首个含修复的发布**（独立审计 P0）：0.1.0 tarball/tag 快照早于 CI 可移植性修复——干净 Linux（默认 quotePath）或无全局 git user 的机器上跑文档承诺的验收命令必红。请 0.1.0 用户升级。
- 发布物卫生：package.json files 白名单对 .harness 改为显式枚举（npm 实测 files 优先于 .npmignore，整目录收录时本地态 baseline/checkpoints/verify-cache 随包漏出）；新增 T26 双向钉防漂移（新配置必进白名单 + 禁退回整目录）
- engines：node `>=18` → `>=22.6`（diag.sh .ts 检查真实下限，与 pi 运行环境要求一致）
- README/README.en：GIF 时长修正为实测 31s；删除无物可兑的"文字版 transcript 已保留"承诺（如实改为：收口环节文字兜底=console 输出，会话实录不设钉死文字版）；安装节补 `git clone` 步；配置第 1 步改对话口径（与 USAGE §2 对齐）
- CONTRIBUTING：question 入口改指 Discussions（issue 模板无 question 标签且 blank issues 已禁，原路径走不通）
- CI 首跑抓到两处"我机器上能跑"类环境依赖并修复：
  T22 CJK 断言显式 `-c core.quotePath=false`（此前依赖宿主机 git 配置）；
  M005/M006 Detection 沙箱补 repo 级 git identity（干净机器 Author identity unknown 必红）；
  diag.sh 对 node<22.6 给明确提示（rc 语义不变）。ubuntu24.04+git+node22 容器全量 20/20 复验。

## 0.1.0 - 2026-12-08

### Changed（升级迁移注意）
- verify：失败详情改为首轮捕获（输出 → 临时文件，零重跑）——闸门命令泄漏后台 fd 不再挂死 verify；非幂等命令不再被双跑污染
- verify：silent 判定改为**零字节口径**——成功时打印空行的闸门升级后翻 PASS→FAIL（方向更严：假红非假绿）
- verify：`--quiet` 全静默（汇总/失败/空命令/空矩阵告警均抑制，只留退出码；harness-stop 只依赖退出码，向后兼容）
- deliver：HC 机械校验与 append-only 合规前置至 1/6（fail-fast：审批不全不再先烧全量 verify/baseline）
- checks.tsv：harness-test 移末行并标 `mode=cache`——指纹命中收口秒级；缓存键含 HEAD 哈希，工具链升级后 `--no-cache` 强制跑一次
- harness-stop：待人工判定复用 scripts/tasklist.sh 单一实现（删内联第四处 HC 解析，提醒语义不变）；README 同步修正 HC 三实现口径声明

### Added
- deliver 2/6 可选构建面：`.harness/build-step.sh` 钩子（纯注释=未启用；消费者项目自填重构建/预热命令；失败=阻塞并打印末尾 5 行；缩进命令同样算启用）
- checks.tsv 顺序纪律声明（快检查在前、慢检查垫底，2026-11-20 裁决）
- 测试 T24（失败详情零重跑 / `--quiet` 全静默 / 泄漏 fd 不挂死）、T25（deliver fail-fast 顺序 / 构建面钩子含缩进启用）
- CHANGELOG.md 本体入 append-only 声明；M008 guardrail：测试用例禁止依赖 gitignored 真仓状态与机器侧时间/网络输入（mode=cache 缓存键对这两类全盲，假绿方向）

## 2026-12-07 Diagnostics-First（c08908e）
- deliver 新增 Diagnostics 声明校验（有规格正文但缺节/空节即阻塞）——消费项目存量 current.md 升级后需补一次 Diagnostics 节或「豁免」声明行（迁移成本已裁决接受，不加版本开关）

## 2026-12-03 跨仓对齐回灌（6f5cb97）
- verify 逐项 `mode=cache` 内容指纹缓存、`VERIFY_TIMING=1` 逐项计时、`--test NAME` 聚焦（无匹配=exit 1）；deliver 单状态流（verify `--state` 复用给 baseline 对比）；baseline `--from` 对拍
