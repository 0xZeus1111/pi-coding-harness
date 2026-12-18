---
name: improve-codebase-architecture
description: 架构评估与改进建议（带明确改进方向的架构审查，非中性调研）。仅人触发——防模型自发启动大改。
disable-model-invocation: true
---

# Skill: improve-codebase-architecture（架构评估与改进建议）

**仅人触发**（`disable-model-invocation: true`）：这类带改进方向的架构评估只能人发起，防止模型在普通任务中自发启动大改。模型不得自行调用本 skill。

## 用途

- 用户要求评估代码库架构、提出改进建议
- 用户要求审视分层/依赖方向/领域纯净度的系统性改进

## 边界

- 产出是**评估与建议**，不直接实施
- 建议必须落到 `.harness/architecture.md` 规约或 checks.tsv 架构检查候选（待加的闸门），而非一次性大改
- 重大重构须走 propose → apply，两道人工审批

## 何时使用

- 仅用户显式要求（"评估下架构 / 怎么改进分层 / 这个库该不该重构"）
