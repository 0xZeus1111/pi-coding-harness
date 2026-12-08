# Changelog —— 模板变更记录（append-only，最新在前）

> 用途：记录消费者项目升级模板时**需要知道的行为断点**（判定语义变化 / 新增闸门 / 新增文件），一行一条；过程性改动留在 git log。
> 纪律：新条目追加在上方（按日期倒序），禁止改写/删除历史条目——本文件已入 `.harness/append-only.txt`，deliver 1/6 机械判定。

## Unreleased
- CI 首跑抓到两处"我机器上能跑"类环境依赖并修复（消费项目零影响，模板自洽性）：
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
