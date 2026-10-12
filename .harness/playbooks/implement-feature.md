# Playbook: implement-feature（阶段 1 ②）

## 触发条件
- 用户要求新增功能 / 新模块 / 新命令

## 步骤
1. 用 `.harness/tasks/task-template.md` 写任务规格（Scope/Constraints/Acceptance Criteria 必填）
2. 读 `.harness/architecture.md` 架构规约，检查项目结构与验证矩阵（`.harness/checks.tsv`）
3. **TDD 红→绿→重构**：先写失败测试（红）→ 实现（绿）→ 重构；行为变更把验收测试路径加入 `.harness/required-files.txt`
4. `bash scripts/baseline.sh snap`（改代码前快照）
5. 实现 → `bash scripts/verify.sh` → `bash scripts/baseline.sh check`
6. 踩了坑（尤其同坑第二次）→ `bash scripts/memory.sh add` 五段式

## 验证
- `bash scripts/verify.sh` 全绿（exit 0）；`baseline check` 无新增失败

## 禁忌
- 禁止未经确认修改公共 API / 对外接口
- 禁止跳过验收测试直接实现行为
- 禁止引入新依赖而不锁版本、不说明理由
