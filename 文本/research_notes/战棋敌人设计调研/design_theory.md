# 回合制战棋 / Roguelike 敌人设计理论与从业者经验调研（design_theory）

> 范围：通用设计理论 + 从业者建议，重点为预警（telegraph）、公平性、敌人“动词/提问”、敌人与元素/环境系统的互动。
> 应用对象：ITB-like 确定性 8x8 战棋（敌人预告意图、不可撤销、火焰蔓延 / 毒雾爆炸 / 电在湿润单位间传导），首批 4 种敌人（近战爬行者、直线射手、带火抛射者、直线冲锋滚动者）及后续 Boss。
> 说明：每条“Cited Findings”均附来源；“Inferences”为基于来源的推论/本项目建议（非既定行业事实）；无可靠来源的内容放入“Gaps”。多数 GDC 原始演讲（ITB 设计复盘、Doom 2016 战斗设计、StS 数据平衡、BotW 化学引擎）在 GDC Vault 有登录墙，本调研依据的是二手报道/采访，已在各处注明。

## 1. 敌人设计框架：动词/角色、“敌人即提问”、一次引入一个机制、敌人组合、威胁可读性

### Takeaway
从业者共识是：先定义“这个敌人向玩家提出什么问题、玩家需要什么工具来回答”，再定数值；敌人类型之间要在少数几个正交轴上拉开差异（如“远离 vs 冲锋”“抛射 vs 即时命中”），并且价值主要来自组合——同一套对付单一敌人的打法，面对组合时应该变得不那么有效。

### Cited Findings
- **“敌人由它提出的问题定义”**：Mike Stout 主张设计敌人时先决定“敌人问玩家什么问题”，再决定玩家需要哪些“工具”来回答；他把问题分为“玩家能否躲开敌人的伤害”和“玩家能否打中敌人”两类。— [Mike Stout, "Enemy Attacks and Telegraphing", Game Developer, 2015](https://www.gamedeveloper.com/design/enemy-attacks-and-telegraphing)
- **Stout 的四原型（Skylanders, GDC 2012）**：Near（近）、Far（远）、Swarmer（群）、Heavy（重）；原话 "Far Enemies are super simple, they're just dudes that shoot at you."；远程敌人使环境（高度/掩体）变得重要，因为近战敌人可以被地形克制。— [Level Design Book: Enemy design（引 Mike Stout GDC 2012）](https://book.leveldesignbook.com/process/combat/enemy)；原演讲 [GDC Vault: Reaching Into the Toy-Chest](https://www.gdcvault.com/play/1015838/Reaching-Into-the-Toy-Chest)
- **正交差异化（Doom 2 矩阵）**：Matthias Worch（GDC 2014）把 Doom 2 怪物放在两条轴上：横轴“保持距离 vs 冲锋”，纵轴“抛射物 vs 即时命中”；不同怪物要求玩家以不同的“频率与节奏”应对（imp / shotgunner / chaingunner）。— [Level Design Book（引 Worch GDC 2014）](https://book.leveldesignbook.com/process/combat/enemy)；[Worch 幻灯片](http://www.worch.com/2014/03/23/decisions-that-matter/)
- **角色名册示例**：Grunt（近战、直接）、Squad（中远程、轮流攻击）、Leader（高生存、增益友军）、Tank（高生存、慢、大）、Swarm（小快脆、近身高伤）、Sniper（慢、脆、远程、无掩护时非常脆弱）。建议用 速度/生命/射程/DPS 矩阵找空缺，但“不要让表格限制思考”。— [Level Design Book](https://book.leveldesignbook.com/process/combat/enemy)
- **行业共识的六条原则**（Level Design Book 汇总）：多样性（每种打起来感觉不同）、层级（强弱排序清晰）、长寿（早期弱敌后期仍有趣）、涌现（“不同组合应制造不同情境；单独对付每种敌人时有效的战术，面对组合时应更低效”）、智能（“聪明”的敌人需要高血量，否则“死得太快来不及展示有多聪明”）、一致性（行为可预测，模式可识别和利用）。— [Level Design Book](https://book.leveldesignbook.com/process/combat/enemy)
- **核心四参数**：生命（玩家需投入多少资源使其失能，含护甲/护盾/硬直变体）、速度、伤害、射程/行为；早期用“低/中/高”估算即可。调参时“做大改动而不是小改动”（例：100 血太弱就试 200 而不是 115）。— [Level Design Book](https://book.leveldesignbook.com/process/combat/enemy)
- **Doom 的“战斗象棋”（combat chess）**：Doom 2016 的竞技场战斗被称为 combat chess——玩家的工作是“想清楚先砸哪只恶魔、怎么最好地过去”；远程恶魔（imp、cacodemon、mancubus）“会尽可能主动与玩家保持距离”，其他恶魔则站位准备冲锋；“重点是让恶魔一眼可辨、行为一致”，“没有时间做花哨复杂的行为”。— [Tommy Thompson, "Cyber Demons: The AI of DOOM (2016)", Game Developer](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-)
- **id 官方表述**：Marty Stratton："It's a hallmark of DOOM to have enemies that are effectively like chess pieces." — [Bethesda.net: Inside DOOM's brutally fast single player campaign](https://bethesda.net/en-EU/news/inside-doom's-brutally-fast-single-player-campaign)
- **ITB：多用途武器最有趣**：Justin Ma 称最有趣的武器是有多种用途的，例如把敌人推进水里杀死、把己方单位拉近、同时伤害并推动多个单位。— 转述自 [Rock Paper Shotgun 采访，经 Game Developer 报道](https://www.gamedeveloper.com/design/-i-into-the-breach-i-dev-on-ui-design-sacrifice-cool-ideas-for-the-sake-of-clarity-every-time-)（推动相关内容为搜索摘要转述，未读到原文全文）
- **ITB：敌人必须可被操纵**：Matthew Davis："You need to always be able to manipulate them."（敌人必须总能被位移/操纵）。— [Game Developer: Reimagining failure in strategy game design in Into the Breach](https://gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)

### Inferences
- 对本项目首批 4 敌人，可按 Stout 的“提问”法写一句话定义（推论，非来源原文）：
  - 近战爬行者 = “你能否在它贴脸前挡住/推开它？”（Grunt / Near）
  - 直线射手 = “你能否离开或阻断这条线？”（Far；首个让“站位/阻挡物”有意义的敌人）
  - 带火抛射者 = “你能否不让火落在湿地/毒池/友军旁边？”（Far + 环境改造者；首个与元素系统交互的敌人）
  - 直线冲锋滚动者 = “你能否让它的冲锋路径撞到对它不利的东西？”（Charger；位移本身是威胁，也是玩家可利用的武器）
- 4 种敌人可以放在 Worch 式两条轴上检查正交性：轴 A“贴近 vs 远离”（爬行者、滚动者贴近；射手、抛射者远离），轴 B“伤害直接 vs 改造场地”（爬行者、射手、滚动者直接；抛射者改造场地）。目前“远离 + 改造场地”只有抛射者，“贴近 + 改造场地”空缺——可留给后续（例如死亡时留下毒池的敌人）。
- “智能敌人需要高血量”这条在战棋中的对应：机制越复杂（如带火抛射者），越应保证它至少能活过一回合展示其机制，否则玩家永远看不到其威胁。
- 对 Davis “敌人必须总能被操纵”的推论：如果本作大多数攻击没有推动（用户决定推动是特殊效果），那么“操纵敌人”的手段需要来自别处——阻挡（站位挡线）、元素反应（点燃/导电）、诱导目标选择——否则会失去 ITB 式“用敌人打敌人”的谜题感。

### Gaps
- 未找到明确以“enemy verbs”为框架的权威设计文章；“动词”框架在社区中常用，但本次未找到可引用的一手来源。
- Hades（Supergiant / Greg Kasavin）与 Darkest Dungeon 的敌人设计一手资料本次未检索到。
- Doom 2016 GDC 2018 演讲（Kurt Loudy & Jake Campbell, "Embracing Push Forward Combat in DOOM"）原始内容未能直接读到，仅有二手报道。

## 2. 预警与完美信息：可读性、信息过载、“谜题型 vs 模拟型”战棋、如何避免确定性游戏被轻易解出

### Takeaway
ITB 开发者的立场非常明确：清晰度优先于“酷点子”，宁可砍掉无法一眼说清的机制；预警 + 低随机性让战斗变成“谜题”，而谜题的新鲜度来自地图、目标优先级的变化与敌人组合，而非隐藏信息。新玩家面对满屏伤害指示器会过载，需要清楚表达“谁在做什么”。

### Cited Findings
- **清晰度高于酷点子**：Justin Ma："As a game design principle, we would sacrifice cool ideas for the sake of clarity every time." 以及 "If it can be shown in a clear way, [then] yes, we can have that." — [Game Developer: ITB dev on UI design](https://gamedeveloper.com/design/-i-into-the-breach-i-dev-on-ui-design-sacrifice-cool-ideas-for-the-sake-of-clarity-every-time-)
- **这条原则显著限制了设计空间**：Ma 称“玩家必须理解每个局面”的规则 "restricted our game design options considerably"；团队砍掉了难以向测试者传达的独特武器与射击模式；有的武器测试者读了三句说明仍不理解。— 同上
- **信息过载**：Ma："You could just see all these damage indicators all over the map." 开发团队自己熟悉每个敌人所以能接受，但新玩家不行；外部玩家介入后必须讲清楚 "who was doing what"。— 同上
- **演示胜于文字**：Ma："showing that little animation of them moving is a thousand times more effective."（ITB 用动画 tooltip 演示武器效果）。— 同上
- **预警源于 FTL、是核心机制**：Ma："This lead us to use of telegraphed enemy attacks as a core mechanic." — [Game Developer: Road to the IGF: Into the Breach](https://www.gamedeveloper.com/game-platforms/road-to-the-igf-subset-games-i-into-the-breach-i-)
- **低随机 → 掌控感 → 谜题感**：Ma："We prefer games with clear rulesets, and were interested in pursuing something with less randomness than FTL."；"the limited reliance on random chance in Into the Breach helps make the player feel in control."；"the game starts to feel like a puzzle."；"even an experienced player can still appreciate solving fresh puzzles every time they play the game." — 同上
- **防止“唯一最优解”**：Ma 认为一个“同样的选择总是赢”的游戏给玩家的能动性很少；ITB 用每回合变化的目标优先级制造 "effectively endless puzzles"。— [Game Developer: Reimagining failure in ITB](https://gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)
- **多重竞争优先级**：保城市、赚声望、给机甲充能、保驾驶员存活等相互竞争的优先级产生有意义的决策，Ma："it empowers interesting decision-making." — 同上
- **生存 > 歼灭**：Ma："Just surviving, with minimal damage, until the end of the battle is often more important than eliminating the enemy." — [Road to the IGF](https://www.gamedeveloper.com/game-platforms/road-to-the-igf-subset-games-i-into-the-breach-i-)
- **网格上只用正交方向便于阅读**：一篇第三方分析指出 ITB 敌人攻击只沿正交（cardinal）方向，使动作易读。— 搜索结果摘要，[sleepingbagworm 博客：What can we learn from Into the Breach?](https://sleepingbagworm.blogspot.com/2024/01/what-can-we-learn-from-into-breach.html)（低权威来源，仅作参考）
- **预警使伤害“公平”**：Stout："We want to communicate exactly what the enemy is going to do so the player knows exactly what to do to avoid it." 若玩家仍受伤，"it's not because they didn't know what they were being asked to do. It becomes fair." 多层线索（动画、音效、语音、特效、震动）叠加；"The effects don't have to be over the top and cartoony to work." — [Mike Stout, Game Developer](https://www.gamedeveloper.com/design/enemy-attacks-and-telegraphing)
- **视觉语言一致性**：若“红光=不可格挡”，那么所有红光攻击都应不可格挡，无论哪个敌人使用。— [Unity Blog: How enemy AI works](https://unity.com/blog/how-enemy-ai-works-video-games)（搜索摘要转述）
- **Slay the Spire 的“意图”被视为核心创新**：每回合可见每个敌人计划做什么。— [LessWrong: Review: Slay the Spire](https://www.lesswrong.com/posts/MEimkSwwuRgiPaZaY/review-slay-the-spire)（评论文章，非开发者一手来源）；PC Gamer 年度最佳设计称其信息与意图的透明度为每次洗牌“叠加了确定性”。— [PC Gamer: Best Design 2019: Slay the Spire](https://pcgamer.com/best-design-2019-slay-the-spire)（搜索摘要）

### Inferences
- 本项目的元素连锁（火蔓延→毒池爆炸、电沿湿润单位传导）天然是“信息过载”高危区：ITB 已经在仅有推动/伤害的情况下遇到过载。建议预警 UI 不只显示“敌人攻击格”，还要显示“这次攻击会触发的连锁结果”（如：这一格着火后会蔓延到毒池→爆炸范围），否则确定性对玩家并不“可见”，公平感会崩塌。这是 Ma “谁在做什么”问题的延伸。
- 遵循 Ma 的“清晰度否决权”：任何敌人技能若无法用一个格子高亮 + 一个箭头/图标说清，首批白模 demo 中就不要做。直线射手、直线冲锋、单格近战都满足；“抛射+落点起火+蔓延”需要在 UI 上额外表达“起火格”与“可能蔓延格”。
- 推荐尽量只用正交方向（上下左右直线）作为首批敌人的攻击/冲锋方向——与 ITB 一致，8x8 上最易读。
- 避免确定性导致“一眼解出”的手段（源自 ITB 的做法）：变化的目标优先级（保护目标、副目标）、多个竞争资源，而不是引入隐藏信息或随机性。
- “谜题型 vs 模拟型”：ITB 选择了谜题型（全信息、低随机、手工设计地图避免无解）。本项目用户已决定“不能撤销”、“玩家自由决定谁先动”、敌人预告意图——与谜题型一致；故敌人 AI 的目标选择也应可预测（玩家能推断下回合谁会被盯上），而不是追求模拟真实。

### Gaps
- ITB GDC 2019 设计复盘（Matthew Davis）原始内容未能读到（GDC Vault 需登录）；关于其难度决策与砍掉内容的具体细节仍缺。
- 未找到关于“每屏最多同时显示多少个预警才不过载”的量化研究。
- 未找到 Game Maker's Toolkit 关于 ITB 的一手视频内容（搜索未命中）。

## 3. 公平性：避免集火受保护目标/单一单位、限制敌人每回合伤害、错开威胁、“威胁预算”

### Takeaway
最有据可查的两种做法：(1) ITB 把“受保护目标”（城市/电网）设为真正的失败条件，同时让机甲满血恢复、把机甲生命当作“可消耗资源”，从而让玩家愿意用身体挡刀；(2) Doom 2016 的“攻击令牌”系统直接限制同一时间能发动攻击的敌人数量，并随难度调整令牌数。ITB 开发者还指出：多一个敌人就可能让战斗从“有趣挑战”变成“完全不可能”，所以敌人数量是最敏感的难度旋钮。

### Cited Findings
- **敌人数量是最敏感的旋钮**：Ma："A single additional enemy turns a battle from 'a fun challenge' to 'completely impossible'."；并称平衡是 "a numbers game"。— [Road to the IGF: Into the Breach](https://www.gamedeveloper.com/game-platforms/road-to-the-igf-subset-games-i-into-the-breach-i-)
- **受保护目标必须与机制挂钩**：团队从“城市建造”概念转为“城市是目标”，因为这把威胁与玩法连接起来；Davis："any amount of atmosphere you can put over the top of something is going to be shallow." — [Game Developer: Reimagining failure in ITB](https://gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)
- **只打玩家单位时威胁太弱**：当机甲是唯一目标时，威胁很容易化解，因为机甲可以直接走开；所以敌人攻击城市，机甲是阻止手段。— 同上
- **失败条件的设计**：在 ITB 中失去机甲不应是最糟结果，电网（城市）才是真正的失败状态；Ma 说这要求玩家 "unlearn something that's been taught by almost every other strategy game"。— 同上
- **电网条不能太长**：放大电网数值适得其反——条太长玩家就不在乎伤害了；保持低值才能维持取舍。— 同上
- **单位生命作为战术资源**：每场战斗后完全回血让玩家把生命当战术资源；曾尝试的“修理费用”系统让玩家过度保护机甲、不愿挡在城市前。— 同上
- **手工地图避免无解**：ITB 地图手工设计以避免无解局面，Ma 称“毫无选择”是 "the most frustrating thing that can happen"；避免斜向或 L 形的建筑对，因为敌人会卡进去形成玩家无法处理的角落。— 同上
- **攻击令牌（Doom 2016）**：每种攻击类型（近战、远程、蓄力等）有有限令牌；"A demon needs to request a token to make their attack, then release the token back to the system after use."；"Each difficulty level has a different set of token counts for each attack type."；恶魔之间可以互相“偷”令牌。原文未给具体数量。— [Tommy Thompson, Game Developer: Cyber Demons](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-)
- **无令牌时的行为**：拿不到令牌的单位通过机动、推进、找掩体持续施压而不攻击（注：此为 UE5 工具包博客对 Doom 系统的解读，示例数值“近战1/远程2/重型1”是该博客自己的默认值，非 id 数据）。— [StraySpark: Attack token system](https://www.strayspark.studio/blog/attack-token-system-ue5-group-combat-that-feels-fair)
- **玩家无法响应时不攻击**：Doom 2016 中玩家处于处决（glory kill）动画时，AI "is not permitted to start a new attack behaviour until it is completed"；玩家快速移动时恶魔命中率被刻意降低。— [Game Developer: Cyber Demons](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-)
- **AI 刻意不利用某些系统**：Doom 2016 恶魔不会射击玩家附近的爆炸桶，以免剥夺玩家利用它们的机会。— 同上

### Inferences
- 用户已决定 demo 的失败条件为“所有怪物（玩家方）死亡即失败”，并担心“怪物 AI 集火主角”。可直接借鉴 Doom 令牌思想，做一个**回合级威胁预算**（推论，非来源）：例如每回合“对同一个玩家单位的致死级攻击数 ≤ 1”，或“每回合敌方总预告伤害 ≤ 玩家方剩余总生命的某比例”；超出预算的敌人改为移动/站位/铺设场地效果（对应“拿不到令牌就施压”）。
- 用户决定“玩家单位全灭才失败”，因此不存在 ITB 那种第三方受保护目标。参照 ITB“只打玩家单位时威胁太弱（可以走开）”的教训：若敌人只攻击玩家单位，8x8 地图上玩家可能靠走位轻松规避。抵消方法可能是：攻击范围覆盖、场地危害逐回合扩张（火蔓延/毒雾）压缩安全区、冲锋/直线攻击封路——让“走开”本身付出代价。
- 若后续加入 ITB 式受保护目标（如需要守护的物件），应保持其“生命条”很短（ITB 经验：条太长玩家就不在乎）。
- 地图设计应做“不可解检测”：避免出现敌人站位后玩家所有单位都无法阻断的死角（ITB 的 L 形建筑对教训）。在 8x8 上更应注意墙角与狭道。
- Doom “不让 AI 抢走玩家的环境道具” 对本作的启示：可以考虑敌人 AI **不主动去引爆玩家可利用的毒池/导电水洼**（至少早期敌人如此），把元素连锁的主动权留给玩家；后期精英/Boss 再“学会”利用元素以提升难度（见第 4 节 DOS2）。

### Gaps
- 未找到 ITB 敌人目标选择权重（AI 为何选这个格子）的官方说明；社区普遍认为 Vek 偏好攻击建筑，但本次没有一手来源，需要另查。
- 未找到 ITB 关于“每回合最多新生敌人数”“刷怪口”的开发者一手解释（仅有玩家攻略提到占据出生点可阻止生成并造成伤害：[Kotaku 技巧文](https://kotaku.com/four-key-tips-to-get-good-at-into-the-breach-1823399316)，未逐字核实）。
- 未找到 XCOM 2 pod（小队）规模/激活规则的官方设计说明；搜索只有第三方分析（发现 pod 立即进入掩体，在回合末激活 pod 惩罚很重）：[Unity 论坛：Breaking down XCOM's Tactical Combat](https://discussions.unity.com/t/breaking-down-xcoms-tactical-combat/657935)。

## 4. 敌人与元素/环境系统：敌人利用或畏惧危害、玩家利用危害对付敌人、AI 规避 vs 被推入

### Takeaway
DOS2 的经验是：AI 能确定性地预测元素反应（如火球打油桶），并且敌人使用元素本身就是教学——玩家通过看敌人电水、冻水、引爆油/毒池来学会系统；但 AI 太聪明也会成为问题。BotW 的“化学引擎”提供了把元素做成“规则驱动的状态计算器”的通用架构（元素 vs 材质）。Doom 则示范了相反方向：故意让 AI 不利用某些环境物，留给玩家。

### Cited Findings
- **DOS2 AI 是计算型而非脚本型**：与初代 Original Sin 的脚本化 NPC 不同，DOS2 的 AI 持续计算“击杀玩家的最佳方式”；AI 总知道火球打到油桶会发生什么（确定性预测）。— [PC Gamer: The making of Divinity: Original Sin 2](https://www.pcgamer.com/the-making-of-divinity-original-sin-2)（经搜索摘要获取；直接抓取页面失败，未逐字核对）
- **敌人作为元素系统的老师**：Larian 开发者称玩家通过观察敌人使用表面交互来学会系统——AI 会给水通电、冻结水面、引爆油和毒的水洼；同一文章也提到 AI 有时“太聪明”。— 同上（搜索摘要）
- **DOS2 AI 改进补丁**：Larian 在 Kickstarter Update #33 / Patch #3 中专门改进了 AI。— [RPG Codex: Kickstarter Update #33: Patch #3 - Improved AI](https://rpgcodex.net/article.php?id=10526)（仅标题级信息，未读正文）
- **BotW 化学引擎**：开发者把它描述为管理“物体如何改变彼此状态”的系统，区别于管理运动的物理引擎；火、水、冰等被视作“元素”，树、岩石、玩家等被视作“材质”；被称为“基于规则的状态计算器”；“乘法式玩法”由导演藤林秀麿提出——物体不仅响应玩家也相互响应。— [Thumbsticks: GDC 17 Breath of the Wild](https://www.thumbsticks.com/gdc-17-breath-of-the-wild-science-lies)；[GamesBeat: BotW makes chemistry just as important as physics](https://gamesbeat.com/the-legend-of-zelda-breath-of-the-wild-makes-chemistry-just-as-important-as-physics/)。注：不同来源对元素清单说法不一（有的列 5 种：火、水、冰、风、电），需以 GDC 2017 原演讲 "Change and Constant" 为准。
- **Doom：AI 不射玩家附近的爆炸桶**（留给玩家利用）。— [Game Developer: Cyber Demons](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-)
- **ITB：推敌人入水/入危害是核心玩法**：Ma 举例最有趣的武器能“把敌人推进水里杀死”；Davis 指出把敌人推进建筑是设计上的隐患（hazard）。— [Game Developer: ITB UI design](https://gamedeveloper.com/design/-i-into-the-breach-i-dev-on-ui-design-sacrifice-cool-ideas-for-the-sake-of-clarity-every-time-)（推水为搜索摘要转述）；[Game Developer: Reimagining failure](https://gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)
- **ITB：敌人可以互相伤害、阻挡彼此出生**（玩家攻略层面观察）。— [Kotaku: Four key tips for Into the Breach](https://kotaku.com/four-key-tips-to-get-good-at-into-the-breach-1823399316)（搜索摘要）
- **环境让远程敌人更有意义**：Stout 指出远程敌人让高度/掩体等环境要素变重要，近战敌人则可被地形克制。— [Level Design Book](https://book.leveldesignbook.com/process/combat/enemy)
- **派系内斗作为系统**：Doom 2016 中恶魔之间存在派系关系，被附身的 UAC 人员常常最先在内斗中被消灭。— [Game Developer: Cyber Demons](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-)

### Inferences
- **敌人分为“元素携带者”与“元素受害者”**：首批 4 敌人中，只有带火抛射者是“携带者”（主动改造场地）；另外三个应是“受害者”，其价值在于能被玩家用元素反应处理（例如滚动者冲进火区、射手站在水里被导电）。这符合 DOS2 的“敌人教学”思路：带火抛射者第一次出现时，它点燃的火格蔓延到毒池并爆炸，就是在向玩家演示“火+毒=爆炸”，玩家随后学会反过来利用。
- **AI 的危害处理建议分级**（推论）：
  - 普通敌人主动移动时**规避**会立即伤害自己的格子（火、毒雾），否则 AI 看起来很蠢、玩家也无法“设陷阱→诱导”；但**被推动/冲锋惯性**时不做规避——这正是玩家利用危害的窗口（ITB 推入水中的同类乐趣）。
  - 带火抛射者的目标选择应可预测（例如优先瞄准最近的玩家单位，或优先能产生连锁的格子——二选一并固定），以便玩家能推断“它会把火丢到哪里”。
  - 精英/Boss 可升级为“利用元素”的 AI（DOS2 式），作为后期难度来源；早期敌人参照 Doom 不主动引爆玩家可利用的场地物。
- **直线冲锋滚动者 × 元素**：冲锋是“自带位移”的敌人，正好补足用户“大多数攻击没有推动”带来的操纵手段缺失——玩家可以通过站位让它的冲锋路径穿过火/毒/水，或撞上其他敌人。冲锋终点与路径必须在预警中完整显示，包括穿越危害格的后果。
- **元素规则做成状态计算器**：参照 BotW“元素 vs 材质”的分离，敌人只需要声明自身“材质标签”（湿润、易燃、导电、免疫火等），元素系统统一结算。这与用户“元素攻击只是攻击 tag，具体数值和覆盖格数看具体角色设计”的决定一致：敌人技能 = 形状（格子模式）+ 元素 tag + 数值。
- **连锁结算顺序必须确定且可预告**：用户已确认“火焰蔓延到毒池也要爆炸”。若敌人攻击会触发火→毒爆→再引燃，预警 UI 需展示完整连锁的最终结果，否则违反“完美信息”承诺（与第 2 节的推论相同）。

### Gaps
- 未取得 DOS2 / BG3 AI 对表面（surface）评分与规避的具体实现说明（是否有 archetype 评分系统、是否有 GDC 演讲）——搜索未找到。
- Mewgenics、Noita、Magicka 的敌人-元素互动设计一手资料本次未检索。
- 未找到“AI 主动规避危害 vs 被推入危害”这一取舍的权威设计论述；第 4 节相关建议均为推论。

## 5. 遭遇设计与节奏：小地图敌人数量、增援波次、回合上限、跨局难度曲线、精英与 Boss 模式

### Takeaway
可引用的一手材料较少。最可靠的结论：ITB 的胜利条件以“撑过若干回合、最小化损失”为主而非歼灭；敌人数量极其敏感（+1 敌人即可能变成不可能）；Slay the Spire 用数据（每张卡面对某个敌人时玩家平均承受伤害）调平衡，并以“降低成长速度 + 提高基础伤害”修正 Boss。Boss 可以是“现有敌人 + 特殊脚本”或围绕 NPC 的谜题。

### Cited Findings
- **生存回合制胜**：ITB 中“最小损失地撑到战斗结束”往往比消灭敌人更重要（Ma）。— [Road to the IGF](https://www.gamedeveloper.com/game-platforms/road-to-the-igf-subset-games-i-into-the-breach-i-)
- **敌人数量敏感度**："A single additional enemy turns a battle from 'a fun challenge' to 'completely impossible'."（Ma）；ITB 提供多档难度覆盖不同水平；Ma 认为游戏“偏简单一点也依然有趣”，因为创造性本身就是乐趣。— 同上
- **StS 数据驱动敌人平衡**：Mega Crit 追踪“使用某张卡的玩家平均从某个敌人处承受多少伤害”；敌人与卡牌一样迭代：改→看玩家反应→继续调；"The numbers are really useful but they're not telling us how things feel"。— [Game Developer: How Slay the Spire's devs use data to balance](https://gamedeveloper.com/design/how-i-slay-the-spire-i-s-devs-use-data-to-balance-their-roguelike-deck-builder)
- **StS Boss 调整案例（Awakened One）**：该 Boss 在玩家打出能力牌时获得力量；数据显示能力牌多的玩家打不过它，于是降低其力量增长速度、同时提高整体伤害作为补偿；Yano："This is the first boss players fight when they get to the end, so we didn't want it to be weak." — 同上
- **StS 早期就以指标驱动开发**：Giovannetti 表示团队“没有一群人来平衡这么多卡，所以采取数据驱动方法”，并自建分析工具记录测试者每局细节。— [GDC Vault: 'Slay the Spire': Metrics Driven Design and Balance (GDC 2019)](https://gdcvault.com/play/1025731/contactUs)（摘要级信息）；[Game Developer: Road to the IGF: Slay the Spire](https://www.gamedeveloper.com/disciplines/road-to-the-igf-mega-crit-games-i-slay-the-spire-i-)
- **Boss 设计流程**：Boss 与普通敌人流程相同但作为大型 setpiece；原型阶段要持续迭代 Boss 场地白模；Boss 可以是“现有敌人 + 特殊脚本”或“围绕一个 NPC 的谜题”；敌人在开发中可能被砍、被降级（如 Boss→中 Boss）。— [Level Design Book](https://book.leveldesignbook.com/process/combat/enemy)
- **白模测试场**：先做一个大方盒房间，加入台阶、缺口、掩体变体测试远程敌人，“别花超过几分钟”；用占位形状或换色资源原型；可加调试刷怪。— 同上
- **难度随令牌数缩放**（Doom 2016：每个难度有不同的各攻击类型令牌数）。— [Game Developer: Cyber Demons](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-)
- **ITB 开发流程**：持续试玩，追求“快速有趣”，以小块可玩单位推进；Ma 提到团队发现游戏某部分可行另一部分不行时，把除可行部分外的全砍掉。— [Game Developer: ITB designers on follow-up](https://gamedeveloper.com/design/-i-into-the-breach-s-i-designers-explain-how-to-follow-up-from-a-hit-game)；[Kotaku: The creators of ITB came very close to giving up on it](https://kotaku.com/the-creators-of-into-the-breach-came-very-close-to-givi-1833498295)（搜索摘要）
- **XCOM 2 的“隐蔽开局”**：多数地图可选择隐蔽开局以便玩家先布置。— [Game Developer: A deep dive into XCOM and XCOM 2](https://www.gamedeveloper.com/design/a-deep-dive-into-xcom-and-xcom-2)（搜索摘要）

### Inferences
- **白模 demo 的敌人数量**：基于 Ma“+1 敌人即不可能”的敏感度，8x8 首个测试关卡建议从“玩家单位数 = 敌人数”或略少开始，每次只增减 1 个敌人测试（遵循 Level Design Book“大改动而不是小改动”的调参原则在“数量”上反而要小步——因为数量是离散且极敏感的；数值类参数则大步调）。
- **一次引入一个新机制**：首批 4 敌人可按以下顺序在 demo 关卡中依次出场——爬行者（只教“挡/打”）→ 射手（教“线”与阻挡）→ 滚动者（教“路径”与位移利用）→ 带火抛射者（教元素连锁）。最后一个才引入元素，因为它的信息量最大（第 2 节清晰度原则）。这是推论，非来源直接给出的顺序。
- **数据驱动**：仿照 StS 做最小埋点——每场记录“每种敌人对玩家造成的伤害、存活回合、被元素连锁击杀的比例、玩家单位阵亡原因”。即使只有内部试玩，也能尽早发现“集火主角”类问题。
- **Boss 设计**：参照 Level Design Book 的“现有敌人 + 特殊脚本”，首个 Boss 可以是首批敌人之一的放大版（例如巨型滚动者，冲锋路径更长、撞墙产生地形变化），保持已教过的可读语言，只叠加一个新规则；StS 的 Awakened One 案例提醒：Boss 的“对抗某种打法”机制不能让特定构筑几乎无解，必要时用“放慢成长 + 提高基础威胁”的方式修正。
- **回合上限与胜利条件**：ITB 以“撑过 N 回合”为主要胜利条件，配合场地危害扩张（火蔓延、毒雾），能防止玩家龟缩，也自然与“生存>歼灭”逻辑吻合。用户当前 demo 失败条件为玩家怪物全灭；胜利条件可考虑“撑过 N 回合或全歼”双轨。

### Gaps
- 未找到关于 8x8 小地图“推荐敌人数/增援频率”的一手量化资料（ITB 具体数字如每场回合数、每回合出生数，本次未从开发者来源证实）。
- 未找到 ITB Boss（如 Hive Leader 等）设计思路的开发者访谈；Boss 阶段（phases）、召唤小兵、大招预警等模式本次只有通用来源（Level Design Book），缺少战棋专门资料。
- Hades、Darkest Dungeon、Mewgenics 关于精英/Boss 的资料本次未检索到。
- 多个关键 GDC 演讲（ITB 设计复盘 2019、Doom 战斗设计 2018、StS 指标驱动 2019、BotW 化学引擎 2017）均因 GDC Vault 登录墙未读到原文，建议有条件时直接观看。
