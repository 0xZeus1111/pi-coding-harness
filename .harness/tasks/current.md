# Task
删除 `.harness/checks.tsv` 中的 `arch-no-claude-residue` 闸门行（用户裁决：该规则没有必要存在）。

# Scope
允许修改：
- `.harness/checks.tsv`（删除该行及其注释半句）
- `docs/deliver-design.md`（验证项计数同步）
- `CHANGELOG.md`（Unreleased 新增条目，纯插入）

不允许修改：
- 其余六件配置（checks.tsv 其他行、required-files.txt、forbidden.txt、append-only.txt、memory.tsv、hygiene.tsv）
- 被评审的未提交变更（install.sh/README×2/USAGE/harness-design.md 的 P1 修复另行处理）

# Context / Inputs
- 触发：变更集「评审层依赖声明式自动装」使 pi 必然把第三方包装入目标仓 `.pi/npm/`，vendor 包自带文档含模型名 → 该闸门在每个消费者仓结构性假红（本仓 verify 已实测复现）
- 排除方案（`--exclude-dir=npm`）已提出，用户裁决为整行删除

# Constraints
- append-only：CHANGELOG 只插行
- 单源无漂移：计数只在 deliver-design.md 一处钉，本票同步

# Acceptance Criteria
- Given checks.tsv 删除该行，When `bash scripts/verify.sh`，Then exit 0（29 项全绿）
- Given 同批变更，When `bash scripts/confgate.sh`，Then exit 0（HC 证据点名该文件）
- docs/deliver-design.md 计数与实际矩阵一致（13→12、30→29）

# Diagnostics（诊断面）
- 豁免：无行为变更——纯闸门删除（判定面收窄一项），无新增决策点/失败路径；红→绿本身由 verify 退出码即可定位

# Human Confirmation
- [x] 删除 `.harness/checks.tsv` 的 arch-no-claude-residue 闸门行 | 用户回复：「arch-no-claude-residue 这个规则没有必要存在」（2026-12-24 本会话，人工介入轮）

# Verification
- bash scripts/verify.sh → exit 0
- bash scripts/baseline.sh check → 无新增 FAIL
