# Task
修复评审遗留 P2×1 + P3×3：① P2——settings.json 已有 pi-subagents 条目但版本≠模板钉版时，装机打印 E_PIN_MISMATCH 提示（尊重自钉不改写，但不再静默）；② P3——E_SETTINGS_MALFORMED 提示补"需严格 JSON"使处置可照做；③ P3——钉版提取 sed 收紧为必须带 `@版本`（防 `npm:pi-subagents-*` 前缀误提）；④ P3——`.wiki/pi-coding-harness.md` 旧口径更新为自动装事实。另：CHANGELOG「该包要求 Pi ≥1.2.0」经核实为真（pi-subagents README:21），免改。

# Scope
允许修改：
- tools/install.sh（③④对应两处措辞/正则 + ①通知逻辑）
- tests/harness_test.sh（T27 补 E_PIN_MISMATCH 断言）
- CHANGELOG.md（Unreleased 纯插入）
- .wiki/pi-coding-harness.md（本地 wiki 产物，不入 git）

不允许修改：
- 六件 `.harness/` 配置；README×2/USAGE/harness-design.md（对外口径无变化——合并仍幂等、仍尊重自钉）

# Context / Inputs
- 来源：2026-12-24 code review 报告的 P2/P3 清单；用户回复「p2,p3 全修」
- 相关文件：tools/install.sh ensure_subagent_decl、tests/harness_test.sh T27

# Constraints
- E_PIN_MISMATCH 属信息提示非失败路径：装机 rc 仍 0、文件仍不改写；reason code 登记口径与 E_SETTINGS_MALFORMED 先例一致（current.md 列出 + 测试断言存在性，不新增对账闸门）
- 钉版恰等时保持静默（幂等重跑零噪声）
- TDD：先加断言跑红再实现

# Acceptance Criteria
- Given 既有 packages 含 "npm:pi-subagents@0.80.0"，When 装机，Then 输出含 E_PIN_MISMATCH、文件字节不变、pi-subagents 条目数仍为 1
- Given 既有 packages 含模板同版钉条目，When 装机（幂等重跑），Then 输出不含 E_PIN_MISMATCH、文件不变
- Given 既有 packages 含 @gotgenes/pi-subagents，When 装机，Then 输出含 E_PIN_MISMATCH（同口径提示）、文件不变
- Given 模板钉版行写成无版本形态（如 "npm:pi-subagents"），When 装机，Then 走 E_TEMPLATE_MISSING（收紧后不再误提取）
- bash scripts/deliver.sh → exit 0

# Diagnostics（诊断面）
- 决策点：ensure_subagent_decl 对既有 pi-subagents 条目按「恰等模板钉版→静默 declared / 不等→E_PIN_MISMATCH 提示（携带已声明条目与实际钉版）」自包含记录，输出行即证据，随装机日志可查
- Reason code：E_PIN_MISMATCH（既有条目与模板钉版不一致，只提示不改写）——处置：用户自行决定是否把 packages 条目改成模板版
- 复现命令：bash tests/harness_test.sh（T27 场景钉住三形态）；输入为测试内联样例，固定
- 上线信号/关联键：不适用（装机期一次性输出，无运行时面）

# Human Confirmation
- [x] 本票范围=P2×1（E_PIN_MISMATCH 提示）+ P3×3（提示措辞/sed 收紧/wiki 口径），Pi≥1.2.0 经核实为真免改 | 用户回复：「p2,p3 全修」（2026-12-24，对上一条交付已知限制清单的批复）
- [x] 假设：钉版不一致时仅提示不改写（尊重用户自钉语义不变，对外承诺零变化） | 用户回复：「p2,p3 全修」（推荐方案原文为"打一行 info 提示"）

# Verification
- bash tests/harness_test.sh → exit 0（开发期聚焦）
- bash scripts/deliver.sh → exit 0
