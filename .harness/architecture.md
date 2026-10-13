# 项目架构规约（阶段 2 ④）

> 让模型"言出法随"。开工/改动前**先读本文件**；违反 = 代码评审 REJECT。
> 只写本项目的强约束，不写通用常识——每条约束都是"违反会坏什么"的纪律。

---

## 整洁架构参考骨架（zhu327《整洁架构落地实践》）

适用分层/领域驱动的项目（尤其 Go）。按项目裁剪后作为本文件主体；语言无关的原则可保留。

### 四层与每层职责

| 层 | 职责 | 依赖 |
|---|---|---|
| 🔵 **Domain**（最内） | 纯粹业务实体 + 领域规则；建模现实世界问题 | **不依赖任何其他层** |
| 🟣 **Use Case** | 编排业务工作流；定义业务所需的**接口**与 DTO | 只依赖 Domain + 自己定义的接口 |
| 🟠 **Adapter** | 实现 Use Case 定义的接口：repository（DB）/ gateway（外部服务）/ delivery（HTTP·gRPC） | 依赖 Use Case 接口 + 基础设施 |
| 🟢 **External**（最外） | 数据库、外部 API、Web 客户端等外部系统 | — |

### 核心原则

1. **依赖方向全指向内**：所有依赖都必须指向内部，Domain 位于中心；内层绝不依赖外层。这是依赖倒置的核心。
2. **接口由消费者定义**：Use Case 是接口的**使用者**、Adapter 是**提供者**。usecase 说"我需要 `UserRepository` 的能力"，不管数据来自 MySQL、Redis 还是文件。
3. **分层隔离**：每层只与相邻层交互，保持职责分离。

### 顿悟规则（最锋利的几条，来源页的核心结论）

- **在使用者包中定义接口，而不是提供者的包中**——这是对依赖倒置最精准、最通俗的诠释。
- **Domain 必须纯粹**：禁止在 domain 放 HTTP 请求/响应结构体、分页或 API 特定概念、任何基础设施细节（如 JSON 标签）。
- **DTO 归 usecase 不归 domain**：业务 DTO（`CreateUserRequest` 等）放 `usecase/dto`，禁止塞进 domain；delivery 与 usecase 各有各的 DTO 是层间解耦的代价，不是冗余。
- **禁止在 usecase 里 `new` 基础设施对象**（DB client / gRPC client）：必须在 usecase 定义接口，由 adapter 实现，最后编译时注入。
- **依赖注入选编译时而非反射**（Go: Google Wire 代码生成）：一切依赖关系明确可读，无"魔法"。

### 参考目录结构（Go，go-clean-arch）

```
internal/
├── domain/          # 纯业务实体与规则
├── usecase/         # 业务逻辑 + 接口定义 + DTO
│   └── dto/
├── adapter/
│   ├── delivery/    # HTTP/gRPC handlers
│   ├── repository/  # DB 访问实现
│   └── gateway/     # 外部服务客户端
└── di/              # 编译时依赖注入（Wire）
```

---

## 分层与依赖方向（本项目）

- 依赖只准单向：外层 → 内层。禁止反向依赖、禁止绕过分层直接调用底层。
- 每层只与相邻层交互。
- （示例：`cmd/ → internal/ → domain/`；`controller → service → repository`）

## 禁止模式（本项目）

"代码 clean" = 消灭 zhu327 总结的四大硬伤，逐条对应禁止：

1. **禁止代码逻辑不内聚**——同一功能不得散落多个文件/目录；改一处要满项目跳 = "在雷区里跳舞"
2. **禁止分层混乱**——不得"为分层而分层"；新增层必须说得出职责，否则打回
3. **禁止依赖离散**——DB/缓存/外部 API 调用必须有统一规范入口，禁止"百宝箱"式随处封装
4. **禁止 domain 掺杂基础设施**（JSON 标签 / API 概念 / 分页）
5. **禁止 usecase 直接 new 基础设施对象**
6. 禁止全局可变状态（package-level var 做跨模块缓存）

## 模块边界

- 公共 API 变更必须同步文档并说明影响面
- 新增依赖必须锁定版本 + 说明理由，禁止随手引入

## 版本锁定

- 依赖一律显式版本（`axios@1.6.0` 不是 `axios`）；版本不确定性 = 行为不确定性

## 自检（把规约变成闸门）

- 每条规约应有对应验证命令，加入 `.harness/checks.tsv`（把软约束升级成退出码硬判）
- 依赖方向示例（Go：验证 usecase 不得 import adapter）：
  ```
  no-import-adapter-from-usecase	sh -c 'go list -deps ./internal/usecase/... | grep -q internal/adapter && exit 1 || exit 0'
  ```
- 通用示例：`gofmt -l .`（格式）、`go vet ./...`（静态）、`npm run lint`（规范）

---

## 编写铁律（给 Agent / 维护者）

1. **犯两次才写**：只有重复出现的问题才值得占规约篇幅
2. **强硬语气分级**：禁止 > 必须 > 应当 > 可以——强硬语气才能引起注意
3. **引用路径，不复制代码**：规约是约束文档，不是代码仓库
4. **锁定版本号**：版本不确定性等于行为不确定性
5. **包含自检步骤**：让 Agent 能验证自己是否遵守

## 参考

- zhu327《整洁架构落地实践》——四层 / 核心原则 / 顿悟规则的完整来源（wiki 源页 `wiki/sources/整洁架构落地实践.md`）
- go-clean-arch（zhu327 开源 Go 模板）
