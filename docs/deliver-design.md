# deliver.sh 凭什么代表"完成"

> 配套文件：`scripts/deliver.sh`（引擎本体）、各闸门与回归对比机制专文（[checks](checks-design.md) · [required-files](required-files-design.md) · [memory](memory-design.md) · [diagnostics](diagnostics-design.md) · [baseline 回归对比](baseline-design.md) · [任务规格全解](spec-design.md)）、[failures-design](failures-design.md)（为什么需要这些闸门）、[harness-design](harness-design.md)（总图）。**六段环节的顺序与判定契约，单源（唯一权威定义处）是 `scripts/deliver.sh` 头注释**，本文不复述环节定义，只回答那个没展开的问题：**一条 shell 脚本的返回值，凭什么有资格替人说"做完了"。**

## 结论先行

`deliver.sh` 退出码 0 不是形容词，是一张凭证：**此刻这个工作目录上，仓库内全部能机械判定的检查都真实执行过，且无一失败**。注意它证明的范围——"没有漏掉任何一道闸门"，不是"需求做得完美"。这两者之间的缺口由人补（见 §它没资格代表什么）。

## 退出码凭什么可信：三个设计性质

1. **每一项都是命令的真实退出码，不是谁的转述。** 全量 verify 逐条执行 29 项：`.harness/checks.tsv` 12 项配置检查 + `.harness/memory.tsv` 16 条踩坑防复发防线 + `.harness/required-files.txt` 1 条必交文件存在性；其中 harness-test 项跑的是整套 60 组验收测试。模型对命令返回值没有编辑权——它只能看见，不能改写。
2. **失败只有一条出口。** 六个环节的阻塞路径全部汇入同一个 `gate_block` 函数（`scripts/deliver.sh:18-21`）：先把"门名 + reason code + 涉及对象"写入拦截账本 `.harness/gate-log.tsv`，再 `exit 1`。不存在"某项失败后继续往下跑、最后汇总说通过"的路径；也不存在无痕放行——放行与阻塞在账本里各留各的痕迹。
3. **同工作树必复现。** 任何人 `clone` 后跑同一条 `bash scripts/deliver.sh`，结论必须复现；本仓库的 CI 就一条命令，跑的是同一个入口。这个命题的完整推演在 [checks-design](checks-design.md) 末节，本文不重复展开。

## "绿"可能是装的——六种形态与对应判法

| 作弊形态 | 谁拦 | 怎么拦 |
|---|---|---|
| 检查本身恒退 0、不干活（假装有闸门） | verify | `silent` 模式要求"退出 0 且零输出"才算通过；一个不执行任何判定的假检查，会被 60 组验收测试自己判红 |
| 以前好的被这次改坏 | deliver 第 4 段 | 与 `baseline.sh` 快照逐项对比，出现**新增**失败项即阻塞（对照组机制与绕过分工：[baseline-design](baseline-design.md)） |
| 压根没写验收测试 | deliver（required-files 面） | 本次任务声明的测试文件缺失，收口直接阻塞——"测试没存在"比"测试没通过"更早被抓住 |
| 拿旧的绿冒充新的绿 | deliver 第 5 段 | 通过结果按工作区**内容指纹**缓存，改一个字节即失效；只缓存 PASS，FAIL 永不缓存——缓存只能加速已绿的复用，不能伪造绿 |
| 未批完的旧任务被覆盖、新规格自带伪造的批准记录 | deliver 1/6 段 | 三条同时满足才拦（且）：HEAD 有未勾项、任务描述行被替换或缺失、本批 archive/ 零新增（E_OVERWRITE_UNARCHIVED，git 面判定）——勾选证据只验格式查不出伪造，但审批链被无声销毁必留归档缺口（T60）。此闸拦无意非安全边界——编辑期不拦、交付判定拦；口径同配置面对账闸（判定单源 `scripts/confgate.sh`） |
| 不可逆决策未经拍板自称已定 | deliver 1/6 段 + HC-GATE | Settled Decisions 节条目按「用户回复：」同格式证据判定（tasklist --audit settled 计数，E_SETTLED_NOREPLY）——无证据不得标 Settled，降为显式假设走 HC（T59） |

六种形态的共同前提：凭证绑定的是**这一次工作树的字节状态**，不是历史上某个时刻的好消息。汇报与事实的核对成本被压到一条命令，虚报因此过不了这同一条命令。

## 它没资格代表什么

- **考卷本身出错了。** deliver 保证"每张卷子及格"，不保证"卷子覆盖了需求"。断言被改松这件事，目前没有机械判定拦得住（已在 ROADMAP 登记为待立项并拍板延后，口径同 [failures-design §边界](failures-design.md)）。
- **恶意对抗。** 铁了心用 bash 手改脚本造假，属软约束面——配置面对账拦"改考卷而无审批证据"，拦不了蓄意破坏。README「诚实的边界」的表述适用于此：拦截是减速带，不是沙箱。
- 完整口径是阶梯，不是单点：**deliver 0 = 机械面无漏项 → 人工审批 2 = 人对"做对了"背书 → 高风险再叠独立子代理对账**（AGENTS.md 不变式 3）。把 exit 0 直接读成"完美交付"，是对这张凭证的超额使用——本文与 README 把"完成"的判定交给退出码时，指的是**机器可判的那一半**有了唯一口径，另一半的判权始终留在人手里。

## 与相邻专文的分工

- 每道闸门是什么、怎么配：上面顶部的各机制专文（含 baseline）；
- 为什么需要这些闸门（问题面与外部实证）：[failures-design](failures-design.md)；
- 六段流程在分层防御里的位置：[harness-design](harness-design.md)；
- 本文只占一个位置：**收口聚合语义**（收口：交付前用一条命令跑完全部检查、给出最终结论的收尾环节）——这些闸门一条不落全部通过，合起来凭什么配得上"完成"两个字，以及配不上的部分归谁。
