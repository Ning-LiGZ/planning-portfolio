# 模块拆分（19999 · 龙脊石窟）

> 🟡 占位：待 S1 评审后按域拆分。总 spec（`../spec.md`）是唯一业务事实源，模块文档只补数据所有权、相关配置、独立验收与跨模块依赖。
> 拆分阈值（constitution §四）：功能域 ≥ 6 或 `spec.md` > 1500 行。当前 `spec.md` **696 行**、功能域 **6 个** → **已达阈值（按功能域判定），S1 建议强制拆分**。下列为建议方案。

建议拆分为六个模块：

| 模块 | 范围 | 数据所有权 | 依赖 |
|---|---|---|---|
| `modules/skill-tree/` | 客栈：4 层级 29 技能、4 档客栈等级、前置与多前置、重置返还与失效 | `ConfigRoguelikeSkill` / `ConfigRoguelikeSkillLevel` | 龙脊石产出（经济）、家将等级资质覆写（战斗底层） |
| `modules/dex/` | 图鉴：6 页签 56 增益、档位进度、B 值、最高档不叠加 | `ConfigRoguelikeBuff` / `ConfigRoguelikeDex` | 增益产出计数（run 内）、局外加成生效点（战斗底层） |
| `modules/run-flow/` | 单局流程：15 房间、选项概率、4 档难度、结算、中断恢复 | `ConfigRoguelikeRoom` / `ConfigRoguelikeRoomOption` / `ConfigRoguelikeMap` / `ConfigRoguelikeDifficulty` | **中断存档（服务端）**、战斗入口（副本框架） |
| `modules/story-branch/` | 6 条结局、阵营 4 房间、祭坛分流、少女存活优先级 | `ConfigRoguelikeStory` | run-flow（节点判定）、对话系统、多语言 |
| `modules/buff-shop/` | 56 增益效果、品质权重、神隐判定、局内商店与治疗 | `ConfigRoguelikeBuff` / `ConfigRoguelikeBuffWeight` / `ConfigRoguelikeShop` | **战斗底层能力（雷霆/护盾/燃烧/解异常）** |
| `modules/meta-reward/` | 战令、任务、局外商店、跨服排行 | `ConfigRoguelikeBattlePass` / `ConfigRoguelikeTask` / `ConfigExchangeShop` / `ConfigRoguelikeRankReward` | 战令框架、任务框架、排行框架、御龙令产出 |

## 拆分前需先确认

1. **中断存档粒度**（`run-flow`）：房间级还是战斗内逐回合？决定该模块 70% 的工作量，也是唯一需要服务端独立存储的模块。
2. **56 个增益的底层能力清单**（`buff-shop`）：雷霆链、护盾、燃烧、解异常、闪避修正、最大生命值伤害——现网缺哪些？缺一个就要评估一次工作量，**不可静默降级为近似效果**。
3. **剧情状态机的承载位置**（`story-branch`）：走对话系统扩展，还是独立状态机？决定 `ConfigRoguelikeStory` 的字段设计。
4. **图鉴加成的生效点**（`dex`）：局外加成是在进副本前一次性结算到属性，还是战斗中动态读取？决定是否每回合查表。

## 不建议拆的部分

`run-flow` 与 `story-branch` 耦合极深（房间选项直接决定剧情分支，剧情结果又反过来锁定结局房）。若强行拆成两个独立模块，会引入大量跨模块状态同步。**建议 S1 时先合并为一个 `run` 模块，待实现稳定后再内部拆层。**
