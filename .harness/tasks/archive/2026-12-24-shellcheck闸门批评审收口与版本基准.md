# Task
shellcheck 闸门批次的评审收口补票：独立评审已确认上批变更（新增 shellcheck 静态闸门 + cd/豁免注释/测试语义修复 + README 中英新增节）后，修复新版 shellcheck 判红的遗留命中、钉基准版本口径，并补齐本批六件配置面（checks.tsv 新增闸门）的审批记录。

# Scope
允许修改：
- .harness/checks.tsv（仅注释行钉基准版本，闸门命令与判据文本零改动）
- CHANGELOG.md（Unreleased 节插入复验补修记录，纯插入）
- tools/record-demo.sh、tests/harness_test.sh（cp -r → cp -R，等价递归复制）
- .harness/tasks/current.md（本规格与 HC 记录）

不允许修改：
- 六件配置面的其余文件与 checks.tsv 任何判定内容
- scripts/ 下判定逻辑（deliver/verify/confgate 等）
- 既有测试断言（禁删禁改适配）

# Context / Inputs
- 项目路径：/Users/shouhewu/Downloads/pi-harness
- 相关文件：.harness/checks.tsv、CHANGELOG.md、tools/record-demo.sh、tests/harness_test.sh、README.md、README.en.md
- 相关文档：docs/deliver-design.md（30 项/13 项计数已同步）、.harness/tasks/task-template.md
- 错误日志：shellcheck 0.12.0 `-S warning` 命中 SC2336 三处（tools/record-demo.sh:72、:102，tests/harness_test.sh:39）；0.10.0 无此检

# Constraints
- `cp -R` 在 BSD/GNU 语义等价于 `cp -r`（递归复制），无跟随符号链接差异依赖（本批三处均为普通目录树复制）
- checks.tsv 属禁区 3 六件：增删改须经用户确认——本批已获确认（见 HC）
- CHANGELOG 已入 append-only 名单：只做节内插入
- 评审发现的 README「当场对账」失实句由同批 apply 修复，本票不重复改

# Acceptance Criteria
- Given 本机已装 shellcheck 0.12.0，When 运行 bash scripts/verify.sh，Then 30 项全绿、exit 0
- Given 三处 cp -R 改动，When 运行 bash scripts/verify.sh（含 harness-test 60 组），Then 套件全过（布景行为等价由套件兜底）
- Given 本规格 HC 全部勾选且点名 checks.tsv 附用户回复，When 运行 bash scripts/deliver.sh，Then 审批面与配置面对账通过、全绿退出

# Diagnostics
- 决策点：shellcheck 闸门失败两形态各有点名——①未安装：输出「shellcheck 未安装：macOS 用 brew install shellcheck，ubuntu CI runner 自带」并 exit 1；②warning+ 命中：shellcheck 原生输出 文件:行 + SC 码。版本口径：0.12.0 判绿为准（检集随版本变，SC2336 为 0.12 新增；工具链滚代后 verify --no-cache 强制跑一次，版本不进缓存键）。
- Reason code：无新增失败路径——复用 verify 既有「检查名 FAIL 行」聚合形态（闸门名 shellcheck），不新增注册码。
- 期望/实际对比点：cp -R 等价性由套件既有布景断言兜底（T21/T22/T52 等组沙箱复制路径），无新增偏差记录面。
- 复现命令：shellcheck -S warning scripts/*.sh tools/*.sh tests/*.sh .harness/build-step.sh（输入=本提交工作树文件，版本钉 0.12.0）。
- 上线信号：verify 输出「30 通过 / 0 失败」；gate-log 绿批零新增行。
- 关联键：闸门名 shellcheck 为聚合键。

# Human Confirmation
- [x] 需求我理解为：给上批 shellcheck 闸门变更补审批记录并收口——修掉新版 shellcheck 命中、钉基准版本、交付走 deliver | 用户回复：「1、2 都确认」（2026-12-24，指①checks.tsv 注释钉 shellcheck 基准版本 ②补 current.md/HC 审批记录）
- [x] 假设 1：.harness/checks.tsv 仅新增一行基准版本注释（0.12.0 判绿为准），闸门命令与 silent 模式零改动，判定面新增仍只有上批的 shellcheck 闸门一行 | 用户回复：「1、2 都确认」
- [x] 假设 2：tools/record-demo.sh 与 tests/harness_test.sh 的 cp -r → cp -R 为等价行为修复（SC2336 消解），归入本批交付 | 用户回复：「1、2 都确认」
- [x] 不确定项：无——README 中英「当场对账」失实句已由同批 apply 会话改写为代码真实语义（申报与证据对账、账本列入证据面），本票复核通过不再触碰 | 用户回复：「1、2 都确认」

# Verification（验证）
- bash scripts/verify.sh（全量 30 项全绿，exit 0）
- bash scripts/deliver.sh（含 baseline check 与配置面对账，全绿退出）
