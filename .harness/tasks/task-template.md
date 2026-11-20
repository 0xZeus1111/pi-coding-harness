# AI Engineering Task Harness（阶段 1 ①）

把模糊任务变成可执行规格。**Acceptance Criteria 与 Verification 两段绝不能省**。

```markdown
# Role
你是当前项目的工程执行 Agent。目标不是只给建议，而是完成可验证的工程结果。

# Task
描述要完成的任务。

# Scope
允许修改：
- 

不允许修改：
- 

# Context / Inputs
- 项目路径：
- 相关文件：
- 相关文档：
- 错误日志：

# Constraints
- 
- 

# Acceptance Criteria
- 
- 

# Requirement Quality（需求质量，propose 段强制）
- 需求描述**禁止携带实现层信息**：写业务意图（"系统 SHALL 缓存用户会话"），不写实现（"用 Redis 缓存"）
- 验收标准**必须可验证**，倾向 GWT（Given-When-Then），可直接转测试，零翻译成本

# Required Workflow（三段式：propose → apply → archive）
0. **propose**：写清本规格，与用户确认需求与验收标准（**人工审批 1 通过前禁止碰源码**）
1. 检查项目结构（.harness/checks.tsv 验证矩阵、.harness/architecture.md 架构规约、AGENTS/README、相关文件）
2. 改代码前：bash scripts/baseline.sh snap
3. **TDD 红→绿→重构**：行为变更先写失败测试，验收测试路径加入 .harness/required-files.txt
4. 小步修改
5. 运行验证命令（见下）
6. 修复失败项；发现需求级缺陷时**停下来打回 propose**，不在 apply 内偷偷修
7. 输出最终总结（交付格式，见 AGENTS.md）

# Verification
必须实际执行并报告真实结果（bash scripts/verify.sh 全绿 = exit 0）：
- bash scripts/verify.sh
- bash scripts/baseline.sh check（无新增失败）

# Final Response Format（单源无漂移：四段正文见 AGENTS.md「交付格式模板」，此处不另立）
按 AGENTS.md 交付格式模板输出（已完成 / 修改文件 / 验证（真实执行）/ 未能完成验证），并附：
5. 已知限制
6. 建议下一步
```
