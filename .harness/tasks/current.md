# Task
修复评审变更集的三处 P1：① `.pi/settings.json` 模板纳入 git；② T27 补 settings.json 合并逻辑回归断言；③ 撤销随包的 `.pi/npm/.gitignore` hack，改为安装器向目标 `.gitignore` 追加 `.pi/npm/` 运行态 ignore 行（本仓根 `.gitignore` 同步加行）。搭车：install.sh 注释错字「兑底」→「兜底」。

# Scope
允许修改：
- tests/harness_test.sh（T27 块内新增断言）
- tools/install.sh（运行态 ignore 行 + 注释错字）
- .gitignore（本仓根，加 `.pi/npm/`）
- .pi/npm/.gitignore（删除）；.pi/settings.json（git add 纳入版本控制）
- CHANGELOG.md（Unreleased 纯插入）

不允许修改：
- 六件 `.harness/` 配置；README×2/USAGE/docs/harness-design.md 本次评审文本（无口径变化）

# Context / Inputs
- 来源：2026-12-24 code review 结论（P1×3），用户在列出三处 P1 后回复「修」
- 相关文件：tools/install.sh（ensure_subagent_decl、运行态 ignore 循环）、tests/harness_test.sh（T27）

# Constraints
- TDD：先加断言跑红（`.pi/npm/` ignore 行断言对现行 install.sh 必红），再实现转绿
- append-only：CHANGELOG 只插行
- 消费者既有 `.pi/npm/.gitignore`（若有手放）不删除、只停止随包分发；追加行与旧 hack 共存无害

# Acceptance Criteria
- Given 目标仓 `.gitignore` 无 `.pi/npm/`，When 安装器运行两次，Then 该行恰出现一次（幂等）
- Given 消费者既有 `.pi/settings.json` 含自定义字段而无 pi-subagents，When 安装，Then 自定义字段保留且 packages 含钉版条目
- Given 既有 packages 已含 `@gotgenes/pi-subagents`，When 安装，Then 文件字节不变（不重复追加）
- Given 既有 settings.json 非法 JSON，When 安装，Then 文件未被改写、rc=0、输出含 E_SETTINGS_MALFORMED
- Given fresh 消费者无 settings.json，When 安装，Then 模板副本落位且含 npm:pi-subagents 钉版
- `bash scripts/deliver.sh` → exit 0；`.pi/settings.json` 在 git index 中

# Diagnostics（诊断面）
- 豁免：无行为变更——②为纯测试补位；①为版本控制入册；③的判定语义与旧 hack 等价（目标都是 .pi/npm 不进 git），失败路径输出沿用既有 reason code（E_SETTINGS_MALFORMED/E_NO_NODE/E_TEMPLATE_MISSING），无新增决策点

# Human Confirmation
- [x] 本票范围=评审 P1×3 + 注释错字搭车，不含 P2/P3 余项 | 用户回复：「修」（2026-12-24，对三处 P1 明细清单的批复）
- [x] 假设：`.pi/npm/` 处理采用推荐方案（安装器追加运行态 ignore 行 + 停发随包 hack），而非保留模板 hack 文件 | 用户回复：「按建议」「修」（2026-12-24，建议原文明确含该推荐）

# Verification
- bash tests/harness_test.sh → exit 0（开发期聚焦）
- bash scripts/deliver.sh → exit 0（收口单命令）
