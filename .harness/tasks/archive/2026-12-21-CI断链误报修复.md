# Task

修复 CI 红灯：`arch-doc-refs-exist` 断链检查在全新 clone 下误报 `.harness/gate-log.tsv` 断链（GitHub Actions run 50486635310，job harness / step "verify (the gate itself)" exit 1）。

驱动：USAGE.md 引用了闸门拦截账本的本地路径 `.harness/gate-log.tsv`；该文件按设计是本地遥测、写入 .gitignore 不入库（.gitignore:7-8）。本机文件存在所以本地 verify 全绿，CI 全新 clone 无此文件 → 断链报红。测试侧早已认定其与 verify-cache 同豁免口径（tests/harness_test.sh:945 注释），是断链检查的豁免清单在 0.2.10 引入 gate-log 时漏更。

# Scope

允许修改：
- `.harness/checks.tsv`：仅 `arch-doc-refs-exist` 行的 case 豁免清单，新增一个模式 `.harness/gate-log.tsv`
- `CHANGELOG.md`：Unreleased 节追加一条修复记录（append-only）
- `.harness/tasks/current.md`：本规格

不允许修改：
- 任何判定逻辑/其他检查行（只扩既有豁免名单，不新建豁免机制——check-ignore 单源方案已被否：豁免面过宽，笔误路径可能静默放过）
- USAGE.md / README / 脚本 / 测试（账本路径是产品真实行为，文档该写）

# Context / Inputs

- 项目路径：/Users/shouhewu/Downloads/pi-harness（HEAD 8b4a930）
- 相关文件：`.harness/checks.tsv:50`、`.gitignore:7-8`、`USAGE.md:69`、`scripts/gate-log.sh`
- 相关文档：CHANGELOG.md 0.2.10 节（gate-log 定位为本地遥测不入库）
- 错误日志：CI 日志 `arch-doc-refs-exist ❌ 断链: .harness/gate-log.tsv`，其余 28 项全绿

# Constraints

- 豁免必须窄：逐文件名精确匹配（非通配、非规则替换），笔误路径仍应被断链检查抓出
- 改 `.harness/checks.tsv` 属禁区 3，已经用户批复（见 HC）
- 不引入新 reason code、不动 required-files / forbidden / append-only 等其他配置面

# Acceptance Criteria

- Given 全新 clone（无 `.harness/gate-log.tsv` 文件），When 运行 `bash scripts/verify.sh`，Then `arch-doc-refs-exist` 通过、整体 exit 0
- Given 文档引用了一个既不存在、又不在豁免名单内的路径（探针临时改 USAGE.md 模拟），When 运行该项检查，Then 仍报「断链」退出 1（证明豁免面没扩大化）
- CHANGELOG Unreleased 含本次修复条目，deliver 全绿

# Diagnostics（诊断面）

- 豁免：无行为变更：仅扩既有断链检查的豁免清单一个精确文件名，无新增判定逻辑、无新增 reason code；修复效果由验收标准 1（CI 复跑）与验收标准 2（豁免窄度探针）直接验证

# Verification（验证）

- bash scripts/deliver.sh（内含全量 verify + baseline check + HC 机械校验 + Diagnostics 校验）
- 豁免窄度探针：临时在 USAGE.md 加一行引用不存在路径 `.harness/definitely-missing-file` → 单跑该检查应红 → 撤掉恢复

# Final Response Format

按 AGENTS.md 交付格式模板输出（已完成 / 修改文件 / 验证（真实执行）/ 未能完成验证）。

# Human Confirmation（HC）

- [x] 需求我理解为：CI 上断链检查把 USAGE.md 对本地遥测账本 `.harness/gate-log.tsv` 的引用误报为断链，要给 `.harness/checks.tsv` 的 `arch-doc-refs-exist` 行豁免清单补上这个文件名（点名：修改 `.harness/checks.tsv`），并加 CHANGELOG 记录 | 用户回复：质疑豁免不检查会不会有问题，听取风险分析后答复「可以」
- [x] 假设 1：走窄豁免（精确文件名单点加列），不用 git check-ignore 动态豁免（后者豁免面过宽，笔误路径可能静默放过） | 用户回复：可以
- [x] 不确定项：无 | 用户回复：可以
