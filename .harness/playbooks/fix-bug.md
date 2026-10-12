# Playbook: fix-bug（阶段 1 ②）

## 触发条件
- 用户要求修复 bug / 测试失败 / 接口异常返回

## 步骤
1. 读错误日志，定位复现方式（不猜测，围绕证据）
2. **先添加回归测试**（先写测试，红）
3. 复现问题，确认测试确实失败
4. 找根因，修改实现（绿）
5. 跑验证：`bash scripts/verify.sh` + `bash scripts/baseline.sh check`
6. 输出：根因 + 改动文件 + 测试结果（CLAUDE.md 交付格式）

## 验证
- `bash scripts/verify.sh` 全绿（exit 0）
- 根因在行为层时，先补验收测试再修

## 禁忌
- 禁止直接删除失败测试
- 禁止修改测试来绕开问题
- 禁止需求不明确时改公共 API
