# R7 调研：内容管线（技能效果积木、敌人技能与 AI 标签、推动逐格结算）

> 2026-12-17，计划第 3 步（P4-B / P2 / P3）开工前。目标：加怪物、技能、敌人 = 填表，不改 `rules.gd`。
> 设计层面的元素、地形调研见 [R5](../R5_元素与地形/notes.md)；这里只看"同类游戏怎么把内容做成数据"。

## 1. 各游戏的做法

### 1.1 《陷阵之志》（Into the Breach）：技能 = 一串格子效果
- 武器是 Lua 表（继承 `Skill`），核心是 `GetSkillEffect(p1, p2)`：返回一个 `SkillEffect`，里面按顺序排 `SpaceDamage`（一格上的一次效果：伤害、推动方向、着火、酸、冰冻、改地形、烟……）。投射、跳跃、延迟、动画也是往同一个列表里追加的条目（`AddProjectile`、`AddLeap`、`AddDelay`、`AddQueued*`）。[ITB-ModLoader wiki: SkillEffect](https://github-wiki-see.page/m/itb-community/ITB-ModLoader/wiki/SkillEffect)
- **我方和敌人用同一套武器**：敌人（Vek）的攻击也是 `Skill`，只是放进 `Queued` 列表，下回合才结算；所以预告、预览、AI 打分都读同一份效果列表。单位（`Pawn`）是数据表：血量、移动、武器列表、是否飞行等。[Pawn](https://github-wiki-see.page/m/itb-community/ITB-ModLoader/wiki/Pawn)
- 推动是逐格的：`SpaceDamage` 只写方向，引擎负责撞击、落水、落深渊。

### 1.2 《Wildermyth》：效果 = 目标角色 + 结果
- 怪物能力是 JSON：`targets`（角色：`SELF`、`ADJACENT_ENEMY`、`TILE`……，带射程、视线、条件）+ `outcomes`（对这些角色做什么）。官方建议"拿一个能力的 targets 拼另一个能力的 outcomes"来做新能力。[Wildermyth wiki: Modding monster abilities](https://wildermyth.com/wiki/Modding_monster_abilities)
- 怪物通过 aspect 挂效果，AI 自动使用，不绑按键。

### 1.3 《怪物火车》/《Wildfrost》：效果类 + 参数
- 卡牌数据里是 `CardEffectData` 列表：效果类名 + 参数（数值、目标模式、状态名）；状态、特性（trait）也是独立数据，按名字引用。模组框架直接用 JSON 写新卡，只有新"效果类"才要写代码。[Trainworks: Custom Card Traits](https://github.com/Monster-Train-2-Modding-Group/Trainworks-Reloaded/wiki/Custom-Card-Traits)、[Custom Status Effects](https://github.com/Monster-Train-2-Modding-Group/Trainworks-Reloaded/wiki/Custom-Status-Effects)

### 1.4 《杀戮尖塔》：动作队列
- 卡牌的 `use()` 往全局动作队列里塞 `DamageAction`、`ApplyPowerAction`……，引擎按顺序执行。卡牌是代码，但"动作"是可复用的积木，所以新卡大多是几行积木拼装。

### 1.5 《暗黑地牢》：敌人技能 + 选择权重
- 敌人和英雄用同一种技能定义（位置、目标、伤害、附加效果）；敌人 AI 文件给每个技能权重和目标偏好（优先打低血、标记过的、某个站位），不写逻辑。
- 《Caves of Qud》反面例子：生物大部分行为在 C# 的 AI 部件里，XML 只能开关少数属性，新行为都要写代码。[Caves of Qud wiki: Creature AI](https://wiki.cavesofqud.com/wiki/Modding:Creature_AI)

## 2. 对本项目的结论

1. **技能效果 = 有序的积木列表**（ITB 的 `SkillEffect`、尖塔的动作队列）。积木只做一件事：选格子、投射、对格子打元素、改地面、推/拉、移动施法者、改状态、标记……技能数据写 `effects: [{op: ..., 参数}]`，结算器按顺序执行。只有新"积木种类"才改代码。
2. **我方和敌人共用一套技能和积木**（ITB）。敌人意图只是"下回合才执行的技能"；AI 打分、HUD 预告、预览都读同一份结算结果，不再各写一份伤害（现在 `execute_intent` 和 `ai.gd` 里各有一份）。
3. **AI 行为写成标签**（暗黑地牢的权重、ITB 的打分）：`melee / ranged / lob / roll / runner / support`、目标偏好 `prefer: lowest_hp / guard / wet`、`avoid: danger`。打分函数通用，标签只改权重。
4. **推动交给引擎逐格结算**（ITB）：效果只写方向和格数；撞击、坠落、滑行、停步由地形属性决定（R5 §4.3，D66）。
5. **积木数据放游戏侧**：技能配置工具（`工具/怪物技能配置`）的 JSON 仍由用户编辑、只管数值和范围；积木写在游戏侧的 `data/skill_fx.json`，按技能 id 对上（和 `units.json` 按技能 id 分组一致）。没写积木的技能走通用的"范围攻击"积木，等于今天的默认分支。
6. **验收**：积木化是纯重构，压力测试事件指纹逐字不变（11 §4 阶段 C）。
