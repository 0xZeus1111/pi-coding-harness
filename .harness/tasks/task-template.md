# AI Engineering Task Harness（阶段 1 ①）

把模糊任务变成可执行规格。**Acceptance Criteria 与 Verification 两段绝不能省**。

```markdown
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

# Required Workflow（三段式：propose → apply → archive；流程见 implement-feature skill / AGENTS.md，此处不重复细节）
- **propose**：本规格经用户确认（人工审批 1 通过前禁止碰源码；HC 逐项获用户回复才勾选）
- **apply**：改前 `baseline.sh snap` → TDD 红→绿（开发期只跑最窄聚焦验证）→ `deliver.sh` 全绿（内含 verify + baseline check，不手工叠加全量）；发现需求级缺陷**打回 propose**，不在 apply 内偷偷修
- **archive**：`deliver.sh` 通过 → 一次 commit → current.md 归档

# Human Confirmation（待人工确认，必填；不确定项暴露给人，不假装全懂）
- [ ] 需求我理解为：<一句话复述用户需求>
- [ ] 假设 1：<按此假设继续写的>
- [ ] 不确定项：<无证据支持、需用户确认的>

勾选格式（HC-GATE / deliver 机械校验）：`- [x] 假设 1 | 用户回复：<摘要>`；无「用户回复：」的勾选视同未确认。

# Verification
必须实际执行并报告真实结果（bash scripts/verify.sh 全绿 = exit 0）：
- bash scripts/verify.sh
- bash scripts/baseline.sh check（无新增失败）

# Final Response Format（单源无漂移：四段正文见 AGENTS.md「交付格式模板」，此处不另立）
按 AGENTS.md 交付格式模板输出（已完成 / 修改文件 / 验证（真实执行）/ 未能完成验证），并附：
5. 已知限制
6. 建议下一步
```
