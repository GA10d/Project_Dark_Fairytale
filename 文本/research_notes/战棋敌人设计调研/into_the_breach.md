# Into the Breach（陷阵之志，Subset Games 2018 / Advanced Edition 2022）敌人设计调研

> 调研说明：Fandom wiki（intothebreach.fandom.com，旧 gamepedia 已 301 跳转到这里）本次抓取均返回 HTTP 402，Steam 攻略返回 429，所以数值主要来自第三方攻略 ludo.guide，并用搜索摘要交叉核对。最有价值的一手资料是游戏唯一程序员（Matthew Davis）写的 AI 设计文档（Google Docs），以及 Game Developer（原 Gamasutra）对 Justin Ma / Matthew Davis 的采访。凡是标了"未验证/凭对游戏的一般了解"的条目，本次都没有找到可引用的来源，用之前要在游戏里或 wiki 上核实。

---

## Q1. 敌人名单与定位（近战 / 远程炮击 / 冲锋 / 钻地 / 召唤 / 自爆 / Psion 辅助 / Boss），以及各自 HP、伤害、移动、攻击方式

### Takeaway
ITB 的敌人数值非常小（普通 Vek HP 1–4、伤害 1，Alpha 版本 HP 约 +2、伤害通常升到 3），种类靠**攻击形状**区分：近战单格、直线冲锋、直线投射物、抛物线炮击、延迟攻击（蛛网/Blob/蛋）、钻地。另外有一层“光环型”辅助单位 Psion，它不攻击，只给全场 Vek 加被动。Boss（Leader）一律带 Massive（被推进水里不会死），数值约为 HP 6–7、伤害 2–4。

### Cited Findings
**普通 Vek / Alpha Vek（格式：HP / 移动）**，均来自 [ludo.guide Veks](https://www.ludo.guide/guide/into-the-breach/veks)：
- Beetle 4/2：向前直线冲锋，造成 1 伤害并推动目标；Alpha Beetle 5/2，3 伤害并推动。定位：冲锋。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Firefly 3/2：直线发射一团“volatile goo”，1 伤害；Alpha Firefly 5/2，3 伤害。定位：直线投射物（远程）。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
  - 补充：Firefly 的投射物沿直线飞，攻击方式类似 Taurus Cannon 但不推动；wiki 提示 Alpha Firefly 如果攻击顺序靠前，可以推动它，让投射物去打其他敌人。 — 搜索摘要引自 [Fandom: Alpha Firefly](https://intothebreach.fandom.com/wiki/Alpha_Firefly)、[旧 gamepedia: Firefly](https://intothebreach.gamepedia.com/Firefly?oldid=3464)
- Scarab 2/3：炮击单格，1 伤害（射程 5）；Alpha Scarab 4/3，3 伤害。定位：抛物线炮击。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Crab 3/3：炮击 2 格，各 1 伤害（射程 5）；Alpha Crab 5/3，各 3 伤害。定位：多格炮击。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Hornet 2/5，飞行（可以越过任何地形），刺 1 个目标造成 1 伤害；Alpha Hornet 4/5，刺前方 2 格，各 2 伤害。定位：高机动近战。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Leaper 1/4：先吐网定住目标，下回合刺 3 伤害；Alpha Leaper 3/4，下回合刺 5 伤害。定位：高爆发、低血量的延迟近战。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Scorpion 3/3：给相邻目标上网，下回合刺 1 伤害；Alpha Scorpion 5/3，3 伤害。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Blobber 3/2：发射一个 Blob（1 HP），Blob 下回合爆炸，对相邻格造成 1 伤害；Alpha Blobber 4/2，Alpha Blob 爆炸 3 伤害。定位：召唤“炸弹物体”（自爆物）。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Spider 2/2：扔一个蛋（1 HP、0 XP），蛋下回合孵出 Spiderling（1/3，攻击 1 伤害）；Alpha Spider 4/2。定位：召唤者。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Burrower 3/4：攻击一排 3 格各 1 伤害；受伤后钻回地下；**不能被推动**。Alpha Burrower 5/4，3 格各 2 伤害。定位：钻地 / 不可操控。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
  - 补充：Burrower 钻入地下时会熄灭自身着的火。 — [Gameranx](https://gameranx.com/features/id/142114/article/into-the-breach-all-the-weird-things-the-game-doesnt-tell-you/)
- Centipede 3/2：goo 投射物 1 伤害，并给相邻格施加 Acid（A.C.I.D.）；Alpha Centipede 5/2，2 伤害。定位：远程加 debuff。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Digger 2/3：先造一堵岩墙，再攻击相邻格 1 伤害；Alpha Digger 5/3，2 伤害。定位：改地形的近战。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- 总体规律：Alpha 版本 HP 和伤害都比普通版高。 — 搜索摘要引自 [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)

**Psion（光环 / 辅助型 Leader）**：全部 2 HP、2 移动、飞行，自身不攻击 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Blast Psion：其他 Vek 死亡时对相邻格爆炸，1 伤害。
- Blood Psion：其他 Vek 在自己回合开始时回 1 HP。
- Shell Psion：其他 Vek 受到的武器伤害 -1。
- Soldier Psion：只要它活着，其他 Vek +1 HP。
  - 社区补充：击杀 Soldier Psion 会让所有敌人失去这 1 HP，原本只剩 1 HP 的敌人当场死亡；Shell Psion 的减伤对 acid 无效。 — [Gameranx](https://gameranx.com/features/id/142114/article/into-the-breach-all-the-weird-things-the-game-doesnt-tell-you/)（原文写作 "Green/Purple Scion"，对应 Soldier / Shell Psion，对应关系是我的推断）
- Psion Tyrant（仅最终关 Volcanic Hive）：每回合结束时对玩家单位造成 1 伤害。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- AE 新增 Psion（3 个）：Arachnid Psion（其他 Vek 被杀时留下一个 Spiderling 蛋）、Smoldering Psion（其他 Vek 免疫燃烧伤害）、Raging Psion（其他 Vek 伤害提升）。 — 搜索摘要引自 [Fandom Vek 页](https://intothebreach.fandom.com/wiki/Vek)；数量“3 个新 Psion”见 [PC Gamer](https://www.pcgamer.com/into-the-breach-launches-free-advanced-edition-update)、[GamingOnLinux](https://www.gamingonlinux.com/2022/07/into-the-breach-advanced-edition-update-is-out-now)

**Vek Leader（Boss）**：全部是 Massive，被推进水里不会死，但在水里不能攻击 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Beetle Leader 6/3：冲锋 3 伤害，路径上的格子着火。
- Firefly Leader 6/3：同时向两个方向吐 goo，各 4 伤害。
- Hornet Leader 6/3，飞行：刺一排 3 格，各 2 伤害。
- Scorpion Leader 7/3：给所有相邻目标上网，然后对相邻格造成 2 伤害。
- Spider Leader 6/2：扔 2–3 个蛋，下回合孵出 Spiderling。
- Psion Abomination 5/3：无攻击；给其他 Vek +1 HP、再生，并让它们死亡时爆炸（相当于把多个 Psion 的效果叠在一起）。
- Large Goo 3/3：攻击方式是“占据目标格”，摧毁该格上的东西；死亡时分裂成 2 个 Medium Goo（2/3），Medium 再分裂成 2 个 Small Goo（1/3）。
  - 社区补充：Goo 的攻击是移动进目标格、秒杀格上的单位或物体；多个 Goo 攻击同一格时会互相杀死。 — [Gameranx](https://gameranx.com/features/id/142114/article/into-the-breach-all-the-weird-things-the-game-doesnt-tell-you/)
  - 社区补充：Boss Beetle 冲锋穿过水和岩浆时不受伤，普通 Beetle 冲进水或岩浆会直接死。 — [Gameranx](https://gameranx.com/features/id/142114/article/into-the-breach-all-the-weird-things-the-game-doesnt-tell-you/)

**机器人（Pinnacle 岛，Sentient Weapons）**：除 Bot-Leader 外全部 1 HP / 3 移动 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Artillery-Bot：火箭打 3 格，各 1 伤害（升级版 Artillery-Mech 各 3 伤害）。
- Cannon-Bot：投射物 1 伤害，目标着火（Cannon-Mech 3 伤害）。
- Laser-Bot：穿透激光 2 伤害，伤害随距离递减（Laser-Mech 4 伤害）。
- Mine-Bot：布 1 个冰冻地雷，自身免疫地雷和烟。
- Bot-Leader Mk III：5 HP / 3 移动，火箭 3 格，各 2 伤害。

**AE 新 Vek**：AE 一共加入 7 种新 Vek、3 个新 Psion、10 场新 Boss 战，敌人内容可以在开新时间线时选择关闭。 — [PC Gamer](https://www.pcgamer.com/into-the-breach-launches-free-advanced-edition-update)、[GamingOnLinux](https://www.gamingonlinux.com/2022/07/into-the-breach-advanced-edition-update-is-out-now)
- Bouncer（3 HP）：攻击正前方 1 格，然后自己被反弹后退，可能引发连锁碰撞；wiki 认为在开阔地上很好处理。 — 搜索摘要引自 [Fandom: Bouncer](https://intothebreach.fandom.com/wiki/Bouncer)
- Mosquito（2 HP，飞行）：弱近战，移动力比 Hornet 少 1，给目标格施放 Smoke；和吐网的敌人放在一起时，Smoke 位置不对会很危险。 — 搜索摘要引自 [Fandom: Mosquito](https://intothebreach.fandom.com/wiki/Mosquito)
- Moth（3 HP，飞行，炮击）：命中后把目标和 Moth 自己一起击退。wiki 称它是“最危险的普通飞行 Vek”，因为它能把你的单位推进建筑。 — 搜索摘要引自 [Fandom: Moth](https://intothebreach.fandom.com/wiki/Moth)
- Gastropod（3 HP）：钩爪，把目标拉向自己并造成 1 伤害；也可以被玩家利用，把其他 Vek 从目标处拉走。 — 搜索摘要引自 [Fandom: Gastropod](https://intothebreach.fandom.com/wiki/Gastropod)

### Inferences
- 角色分化的核心是**攻击几何**，不是数值：同样是 1 伤害，“冲锋到底”“直线飞到第一个障碍”“抛物线越过障碍”“3 格横扫”“占格秒杀”给玩家出的推箱子题完全不同。我们 8x8 的元素战棋可以同样用“攻击 tag + 形状”组合出怪（这和用户“元素攻击只是 tag、数值和覆盖格数看角色设计”的思路一致）。
- 数值档位：普通 HP 1–4、Alpha HP 3–5、Boss HP 5–7；伤害 1 / 3 / 4–5 三档。Leaper（1 HP、3 伤害、延迟）和 Burrower（不可推）是两种“规则破坏者”，用来打破“推开就完事”的单一解法。
- Psion 是一种低成本的“难度旋钮 + 优先击杀目标”：本体 2 HP、不攻击，却改变全场规则，逼玩家在“救建筑”和“先杀 Psion”之间取舍。
- 延迟攻击（网 → 下回合刺、Blob/蛋下回合爆/孵化）让一回合的题目跨越两回合，同时信息仍然完全透明。

### Gaps
- 没能拿到 Fandom 的完整数值表（HTTP 402）：Alpha Spider 的蛋 / Alpha Spiderling 数值、Blobber 的确切射程、Hive Leader（最终 Boss）的数值、AE 新 Vek 中另外约 3 种（凭记忆可能是 Burnbug、Plasmodia、Starfish、Tumblebug 中的几种，**未验证**；AE 官方说是 7 种新 Vek，凭记忆列出的已超过 7 个，说明至少有一个记错）的完整数值、AE 新 Boss 的名单与数值，都缺。
- Bouncer、Mosquito、Moth、Gastropod 的移动力和伤害数值也缺。
- ludo.guide 的攻击描述是改写过的，个别数值（如 Burrower 的移动力）没有和官方 wiki 对照。

---

## Q2. 意图 / 预告（telegraph）系统：显示什么、攻击是否相对攻击者、推动如何改变攻击、目标离开会怎样、开发者为什么这样设计

### Takeaway
ITB 在玩家回合开始前把每个敌人**这回合要打的格子和效果**全部显示出来；攻击记录的是“相对攻击者的方向/偏移”，所以推动、冻结、烟雾、击杀都能改写或取消攻击。开发者的出发点是“玩家必须在任何情况下都看懂发生了什么”，为此宁可砍掉很酷的武器和攻击形状。

### Cited Findings
- 游戏在单位行动前把它要做的事展示给玩家，这是规划和站位玩法的核心。 — [Game Developer：UI 设计采访（Justin Ma）](https://www.gamedeveloper.com/design/-i-into-the-breach-i-dev-on-ui-design-sacrifice-cool-ideas-for-the-sake-of-clarity-every-time-)
- Justin Ma：团队自己内测时知道每个敌人会干什么，外部玩家却看不懂，所以“需要非常清楚地表明谁在做什么”（"we needed to make it very clear who was doing what"）。 — [Game Developer](https://www.gamedeveloper.com/design/-i-into-the-breach-i-dev-on-ui-design-sacrifice-cool-ideas-for-the-sake-of-clarity-every-time-)
- 核心约束是“玩家必须在任何情况下理解发生了什么”（"Our requirement that the player has to understand what's going on in any situation"），这“极大限制了我们的设计选项”。 — [Game Developer](https://www.gamedeveloper.com/design/-i-into-the-breach-i-dev-on-ui-design-sacrifice-cool-ideas-for-the-sake-of-clarity-every-time-)
- 设计原则：“为了清晰，我们每次都会牺牲很酷的点子”（"we would sacrifice cool ideas for the sake of clarity every time"）。有些独特的武器和射击形状因为测试者看不懂而被砍掉；满地伤害指示器对开发者没问题，对新玩家不行；用文字描述武器行不通，改成动画 tooltip，Ma 说“效果好一千倍”。 — [Game Developer](https://www.gamedeveloper.com/design/-i-into-the-breach-i-dev-on-ui-design-sacrifice-cool-ideas-for-the-sake-of-clarity-every-time-)
- 敌人攻击会随敌人被推动而移动：社区把它称为 “attacks that move when pushed”，也是复刻 ITB 时的关键规则。 — [Godot 论坛：ITB 风格战术实现帖（标题）](https://forum.godotengine.org/t/into-the-breach-style-tactics-in-gdscript-rules-as-events-previews-on-a-cloned-board-and-attacks-that-move-when-pushed/146380)
- 推动 Alpha Firefly 可以让它的投射物改打其他敌人（前提是它在攻击顺序里靠前）。 — 搜索摘要引自 [Fandom: Alpha Firefly](https://intothebreach.fandom.com/wiki/Alpha_Firefly)
- 取消攻击的手段：Smoke 一定会打断敌人当回合的攻击，即使敌人已经移出烟雾；冰冻会打断攻击，即使同回合内解冻也一样。 — [Gameranx](https://gameranx.com/features/id/142114/article/into-the-breach-all-the-weird-things-the-game-doesnt-tell-you/)
- 冰冻的飞行单位视为落地（冻住的 Hornet 会失去飞行）。 — [Gameranx](https://gameranx.com/features/id/142114/article/into-the-breach-all-the-weird-things-the-game-doesnt-tell-you/)
- GDC 2019 有一场 Matthew Davis 的 “'Into the Breach' Design Postmortem”，讨论了砍内容、“偷”其他游戏的设计和如何确定难度；二手报道提出的问题是“当老玩家能读懂每一步时，怎么保持挑战”。 — [80.lv](https://80.lv/articles/gdc-2019-an-inside-look-at-into-the-breach)、[GDC Vault](https://www.gdcvault.com/play/1025772/)
- GDC 会议总结：用非常“桌游化”的设计，数字保持小、易懂、有意义。 — 搜索摘要引自 [stevelilleyschool 博客对 GDC 2019 的总结](https://stevelilleyschool.blogspot.com/2019/04/gdc-2019-talks-into-breach-and-dead.html)

### Inferences
- 对我们（“敌人先宣告意图、不可撤销”）的直接启示：意图要存为**相对向量**（方向 + 距离 + 形状），不要存成绝对坐标。这样推动、拉拽、元素地形（冰冻、烟雾）才天然成为“改写意图”的工具；这正是 ITB 谜题感的来源。
- “清晰度优先”应该成为怪物设计的一票否决条件：一个攻击形状如果用 1 个格子高亮加 1 个箭头讲不清楚，就砍掉或简化。
- 延迟攻击（网、Blob、蛋）和“当回合攻击”要在 UI 上明确区分，否则玩家会误判哪些威胁在本回合结算。

### Gaps
- 以下机制凭对游戏的一般了解，本次**没有找到可引用来源**，需核实：
  - 敌人回合的结算顺序大致是：环境效果（火焰伤害、潮汐 / 岩浆等事件）→ Vek 按编号的 Attack Order 依次攻击 → 新 Vek 从地下钻出。攻击顺序编号显示在 UI 上。
  - 近战 / 冲锋 / 投射物的攻击记录为“相对攻击者的方向”，敌人被推动后攻击跟着平移；炮击记录相对偏移。目标单位离开后攻击仍落在原（相对）格上，只是可能打空或打中别的东西。投射物命中直线上第一个物体，所以中途插入单位会挡下攻击。
  - 击杀敌人即取消攻击。
- GDC Vault 演讲视频本身没有抓到原始内容，开发者对 telegraph 设计的原话只拿到 UI 采访这一篇。

---

## Q3. 敌人 AI 如何选择目标和位置（建筑 vs 机甲、打分、随机性、规避危险、友伤），以及如何做到可预测又有威胁

### Takeaway
ITB 的 AI 是一个刻意“够用就好”的**单步贪心打分器**：枚举“移动格 × 攻击目标格”，目标分数基本是“玩家单位 +5、建筑 +5、己方 Vek −2”，位置分为负就直接丢弃；然后在最高分的若干选项里随机挑，难度越高越常选最优。它不协同、不预判、不看玩家武器、不保证局面有解。“公平”主要靠手工地图设计和刷怪数量控制，而不是靠 AI 变聪明。

### Cited Findings
所有条目出自游戏唯一程序员写的 AI 说明文档 [Google Docs（ITB AI 设计说明）](https://docs.google.com/document/d/1OPRNzAVQNgPtP35HzhV2ZzEqE1eCdXbWA7lEZXDdMHQ/mobilebasic)（文档自称作者是“the sole programmer”，即 Matthew Davis；摘录中未直接署名）：
- 流程分三步：1）编译行动：列出单位能移动到的每一格，以及从每格出发武器能打到的每个目标格；2）给每个组合打“目标分”；3）按分数排序，在最好的几个里随机选。
- 权重：“95% of them just use 5 pts, 5 pts, and -2 pts”，即敌方单位（玩家机甲等）+5、建筑 +5、友方单位 −2。也就是说 AI **不区分建筑和机甲**，只比总分。
- 友伤只通过 −2 惩罚处理（不是禁止，所以 Vek 有时会误伤队友）。
- AI 不会“try to distribute their attacks”，即不会刻意分散攻击。
- 位置分（Location score）单独计算，不是和目标分简单相加。“If the location score is negative for any reason, the game will immediately drop that choice.”
- “If the target scores are all 0 … fall back on ranking via the location score”，打不到任何东西时，按位置分选站位；近战单位会向敌人靠近。
- 地图边缘的位置分有很大的负权重，但为了躲危险仍可能站上去。
- 火、坑（pit）、敌方攻击覆盖的格子都算“危险”，给负权重。同一回合内，先行动的敌人瞄准的格子对后行动的敌人也算危险，所以它们会避开彼此的攻击格。
- 重复的位置和目标有负权重，防止 AI“拆掉”玩家布置的局面，比如被网住后又冲回机甲。
- 随机性：AI 可能选“second best”；难度越高越常选最优解。
- AI 不做的事：不和其他敌人协同、不区分建筑和机甲、无视玩家的武器和 mod、不检查局面是否有解、不规划未来回合。
- 程序员的原话：确实有更复杂、甚至可能让游戏“更好”的 AI 方案，但作为唯一的程序员，他的目标通常是“good enough”。（该句出自搜索摘要对同一文档的引用）
- Justin Ma 的另一种表述：AI 从“伤害最高”的选项列表顶部随机挑一个；敌人不知道其他敌人在做什么，也不知道你的能力。 — 搜索摘要引自 [Kicktraq 转载：The making of Into the Breach](https://kicktraq.com/articles/redirect/35147)
- 社区评价：TV Tropes 认为 AI“相当好”，唯一弱点是目标优先级，所以会出现把攻击浪费在玩家能走开的精准攻击上的情况；有评论抱怨某些回合 AI 无视机甲、集火建筑，让人感觉无解。 — 搜索摘要引自 [TV Tropes](https://tvtropes.org/pmwiki/pmwiki.php/Videogame/IntoTheBreach) 及 [Alienware Arena 评测转载](https://www.alienwarearena.com/ucf/show/1856178/boards/gaming-news/News/into-the-breach-review)
- 冲突说明：itch.io 上有一条非官方用户评论称 AI“总是先检查能否打到你，再去打你的盟友”，这与程序员文档“机甲和建筑同为 5 分、不区分”相矛盾，应以开发者文档为准。 — [itch.io 评论](https://itch.io/post/9242195) vs [开发者文档](https://docs.google.com/document/d/1OPRNzAVQNgPtP35HzhV2ZzEqE1eCdXbWA7lEZXDdMHQ/mobilebasic)

### Inferences
- **可预测**来自两点：一是规则简单（看得到的格子、少量固定权重），二是意图先宣告、再给玩家一整回合去处理。所以 AI 不需要“可预测”，只需要“宣告后不变”。**有威胁**来自刷怪数量和地图，不是 AI 本身。
- 我们可以几乎照搬：`score = Σ(命中玩家单位 +5, 命中保护目标 +5, 命中友军 −2)`；位置分为负一票否决；危险格（火、毒池、别的怪已宣告的攻击格）给负权重；在 Top-N 里随机，难度越高越偏向 Top-1。用户的 demo 失败条件是“怪物都死了就寄”。如果“怪物”指我方需要保护的单位，那么对 AI 来说，它和 ITB 的建筑地位相同，应该与主角同分，避免专门集火。
- “后行动的敌人避开先行动敌人的攻击格”是非常便宜的“伪协同”，能避免怪物互相误伤得太蠢。

### Gaps
- 位置分（Location score）的具体公式在原文档里是一张图片，文字版里没有，确切权重未知。
- 各难度下“选次优”的具体概率没有找到。
- 那 5% 不用 5/5/−2 权重的特殊武器是哪些、用什么权重，文档摘录里没有列出。

---

## Q4. 刷怪 / 增援：出土格、阻挡出土、每回合与每岛 / 每难度的刷怪数、回合上限、场上同时敌人数

### Takeaway
新 Vek 会在**下回合**从带标记的地块钻出，玩家看得到位置。任何单位站在出土格上都会挡住出土，代价是该单位受 1 伤害（挡得太多会让后面的回合更难）。刷怪数量和种类是开发者口中最重要的平衡杠杆，而且是动态的：杀得多刷得多。

### Cited Findings
- 出土格（Spawn Tile）：“Vek will emerge here next turn. Any unit blocking this space will take one damage”。 — 搜索摘要引自 [Into the Breach Wiki 地块列表](https://intothebreach.gamepedia.com/File:Icon_Lava.png)（同类页面）及 [GameSpot 用户评测](https://www.gamespot.com/into-the-breach/user-reviews/2200-12834712/)
- 机甲站上去，或把敌人推上去，都能阻止 Vek 钻出，代价是阻挡单位受 1 伤害；不要挡太多，否则后续回合更难。 — 搜索摘要引自 [GameSpot 用户评测](https://www.gamespot.com/into-the-breach/user-reviews/2200-12834712/)
- 攻略对同一机制的描述：“带红色箭头的裂开地面”标出下一个出土位置，把敌人放上去可以阻止新敌人并让它受 1 伤害。 — [Gamepressure 战斗指南](https://www.gamepressure.com/into-the-breach/combat/z1aa78)
- 岩石（boulder）能挡出土格；被摧毁的机甲残骸不能移除，所以能永久挡住出土格；出土格上可以施加 acid，acid 水洼会留在出土格上。 — [Gameranx](https://gameranx.com/features/id/142114/article/into-the-breach-all-the-weird-things-the-game-doesnt-tell-you/)
- 开发者：刷怪数量和种类是最重要的平衡杠杆；游戏处于“knife edge”，多一个单位就可能让谜题无解；刷怪是动态的，“kill a lot of units and spawns will increase to replace them”。 — [开发者 AI 文档](https://docs.google.com/document/d/1OPRNzAVQNgPtP35HzhV2ZzEqE1eCdXbWA7lEZXDdMHQ/mobilebasic)
- Matthew Davis：早期版本唯一的加难度办法是“flood the board with enemies and danger zones”，结果棋盘太复杂、看不懂；Justin Ma 说这种做法是“the antithesis of what we were trying to do”。 — [Game Developer：Reimagining failure](https://www.gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)

### Inferences
- 出土预告是“延迟威胁”的另一种形式，它把“下回合会多一个敌人”变成这回合就能处理的格子题（用身体挡、推怪上去、放障碍），并且有明确代价（1 伤害）。我们可以把它和元素地形结合：比如出土格是毒池时，钻出的怪直接上毒。
- 动态刷怪（杀得越多补得越多）让场上敌人数大致恒定，等于给玩家设了“信息量上限”，防止棋盘被淹没（这正是开发者早期踩过的坑）。8x8 棋盘上同屏敌人数应该保守设置。

### Gaps
- 每回合 / 每岛 / 每难度的确切刷怪数、场上最大敌人数（modding 脚本里可能有 `SpawnStart`、`MaxEnemy` 一类字段，但本次没找到文档或源码确认）。
- 任务回合数：凭印象大多数任务是 4–5 回合（“Survive N turns”），**未找到来源**。
- 出土的 Vek 是否在出土当回合立刻攻击：凭印象是出土后在下一轮玩家回合前才宣告意图，**未验证**。

---

## Q5. 敌人和环境 / 地形的交互（水、火、烟、酸、冰、深渊、山、传送带、岩浆），以及敌人之间的交互（阻挡、互推）

### Takeaway
地形主要通过两条规则作用在敌人身上：一是**推入即死**（水、深渊、岩浆对非飞行、非 Massive 单位），二是**状态改写攻击**（烟雾取消攻击、冰冻取消攻击、酸让受伤翻倍、火每回合扣血）。敌人自身的攻击也会触发这些规则（Beetle 冲进水里会死、Goo 互相秒杀），所以“用敌人杀敌人”是标准解法。

### Cited Findings
- 水：把敌人推进水里直接死；对 Massive、飞行单位和机甲无效。机甲在水、A.C.I.D.、岩浆里不能攻击。 — [Gamepressure](https://www.gamepressure.com/into-the-breach/combat/z1aa78)
- Vek Leader（Massive）被推进水里不会死，但在水中不能攻击。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- 森林：受攻击会着火；站在着火森林上的单位每回合受 1 伤害。沙地：受攻击产生烟雾；烟雾中的单位不能攻击或修理。 — [Gamepressure](https://www.gamepressure.com/into-the-breach/combat/z1aa78)
- 烟雾总是打断敌人当回合的攻击，即使敌人移出烟雾；烟雾会扑灭燃烧的单位和地块。 — [Gameranx](https://gameranx.com/features/id/142114/article/into-the-breach-all-the-weird-things-the-game-doesnt-tell-you/)
- Electric Smoke（Rusting Hulks 小队）：对其中的单位额外造成 1 伤害，不影响机甲。 — [Gamepressure](https://www.gamepressure.com/into-the-breach/combat/z1aa78)
- A.C.I.D.：进入酸池或被酸命中的单位受到 x2 伤害。 — [Gamepressure](https://www.gamepressure.com/into-the-breach/combat/z1aa78)
- 酸地块不能穿透护甲，直接施加在敌人身上的酸可以；带酸的单位死后留下酸地块；酸会无效化 Psion 给的护甲加成。 — [Gameranx](https://gameranx.com/features/id/142114/article/into-the-breach-all-the-weird-things-the-game-doesnt-tell-you/)
- 山：阻挡移动和攻击，需要两次攻击才能摧毁。冰：被攻击两次变成水。传送带：单位按箭头方向移动。 — [Gamepressure](https://www.gamepressure.com/into-the-breach/combat/z1aa78)
- 冰会扑灭着火的单位；冰冻打断攻击；冰冻的飞行单位落地。 — [Gameranx](https://gameranx.com/features/id/142114/article/into-the-breach-all-the-weird-things-the-game-doesnt-tell-you/)
- 环境事件：潮汐（每个敌方回合开始时部分区域变成水）、火山（区域变成岩浆，效果同水，幸存者着火）、冰暴（3x3 冰冻）、落石、闪电、空袭、旧地球地雷（进入即死）。 — [Gamepressure](https://www.gamepressure.com/into-the-breach/combat/z1aa78)
- 敌人之间：把敌人推向另一个敌人或山，伤害不高，但能为后续行动创造机会；堵住敌人移动路径能拖延它，但只是暂时的。 — [Gamepressure](https://www.gamepressure.com/into-the-breach/combat/z1aa78)
- Beetle 冲锋路径进入水或岩浆时立即死亡；Boss Beetle 不受影响。多个 Goo 攻击同一格会互相杀死。 — [Gameranx](https://gameranx.com/features/id/142114/article/into-the-breach-all-the-weird-things-the-game-doesnt-tell-you/)
- AI 会把火、坑、其他敌人的攻击格视为危险并回避。 — [开发者 AI 文档](https://docs.google.com/document/d/1OPRNzAVQNgPtP35HzhV2ZzEqE1eCdXbWA7lEZXDdMHQ/mobilebasic)
- Smoldering Psion 让其他 Vek 免疫燃烧，即直接“关掉”一种地形威胁。 — 搜索摘要引自 [Fandom Vek 页](https://intothebreach.fandom.com/wiki/Vek)

### Inferences
- ITB 的环境交互规则很少，但每条都和“推 / 拉”耦合：水、深渊、岩浆 = 推入即死；烟、冰 = 取消意图；酸 = 伤害翻倍；火 = 持续伤害。我们的元素系统（火蔓延到毒池爆炸、中毒层数等）应该同样让每个元素反应**改写意图、伤害或位移**之一，并且对敌我一视同仁，这样敌人才会成为玩家的“弹药”。
- “Massive / 飞行 / 不可推动”是给特定敌人豁免地形秒杀的标签，属于稀缺资源，只给 Boss 或少数怪；否则推入秒杀的爽感会消失。
- 敌人自己的移动 / 攻击也走地形规则（Beetle 冲进水），这是让 AI 犯错可被利用、又不显得“AI 作弊”的关键。

### Gaps
- 深渊（chasm）对敌人的规则（推入即死、飞行免疫）凭对游戏的一般了解应与水类似，本次未找到明确来源。
- AI 是否会主动避免冲锋路径经过水或岩浆：开发者文档只提到火、坑和攻击格是危险，未提到攻击路径。

---

## Q6. 电网 / 建筑作为保护目标：如何避免“AI 不公平集火目标”的感受（Grid Defense % 等）

### Takeaway
建筑在 AI 打分里和机甲同为 +5，AI 本身并没有偏袒或回避建筑。防“不公平”的手段是：攻击全部提前宣告、玩家有工具能改写攻击、建筑有 Grid Defense 概率抵挡伤害，以及手工设计地图，避免出现无法操控敌人的死角。开发者有意把“建筑受损”设计成比“机甲受损”更痛的失败条件。

### Cited Findings
- Grid Defense 是建筑完全无视一次攻击的概率；电网（Power Grid）槽满之后，每多一格电力都提高这个概率。 — 搜索摘要引自 [PC Gamer：6 essential tips](https://www.pcgamer.com/into-the-breach-tips/)
- AI 不区分建筑和机甲（都是 +5），也不会刻意分散攻击。 — [开发者 AI 文档](https://docs.google.com/document/d/1OPRNzAVQNgPtP35HzhV2ZzEqE1eCdXbWA7lEZXDdMHQ/mobilebasic)
- Matthew Davis：“Collateral damage to the buildings was always an important part of the game.”城市必须和核心机制绑定，单纯靠氛围是“shallow”的。 — [Game Developer：Reimagining failure](https://www.gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)
- Matthew Davis：电网条做得更长后，“it doesn't have as much value as killing the monster”，玩家就不在乎建筑了。所以电网保持短，每一格都要有分量。 — [Game Developer：Reimagining failure](https://www.gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)
- Justin Ma：游戏要让玩家“unlearn”其他策略游戏教的东西，即损失机甲不是最糟的结果；机甲战后自动修复，机甲阵亡的惩罚是驾驶员死亡。 — [Game Developer：Reimagining failure](https://www.gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)
- 攻略共识：优先保护建筑，用机甲去挨打。 — 搜索摘要引自 [Kotaku：four key tips](https://kotaku.com/four-key-tips-to-get-good-at-into-the-breach-1823399316)
- 早期设计是保护一座会进化的城市，Justin Ma 评价“That didn't feel very good”。 — [Game Developer：Reimagining failure](https://www.gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)
- 一部分民用建筑在某些任务开局带护盾，护盾能吸收一次任意伤害。 — [Gamepressure](https://www.gamepressure.com/into-the-breach/combat/z1aa78)
- 玩家抱怨过“AI 无视机甲集火建筑导致回合无解”的感受。 — 搜索摘要引自 [Alienware Arena 评测转载](https://www.alienwarearena.com/ucf/show/1856178/boards/gaming-news/News/into-the-breach-review)

### Inferences
- ITB 处理“集火保护目标”的方式不是让 AI 手软，而是：1）保护目标和玩家单位等权，AI 自然会把攻击分到二者身上；2）所有攻击提前可见，可以用推、挡、烟、冻去改写；3）用一个小概率（Grid Defense）做“运气缓冲”。这个缓冲在完全确定性的游戏里是唯一的随机元素之一，而且只对玩家有利。
- 用户的 demo 条件是“怪物都死了就寄”。如果我方怪物是保护目标，建议采用同等权重，再加一个“不可撤销但可抵挡”的小缓冲（例如护盾一次或低概率格挡），避免因 AI 集火而产生不公平感。“玩家受伤 < 保护目标受伤”的痛感排序值得照搬。

### Gaps
- Grid Defense 的基础百分比和每格电力的增量（凭印象基础约 15%，**未验证**）；电网起始值和上限（凭印象上限 7，**未验证**）。
- 一回合内建筑最多受损多少，有没有“建筑伤害上限”之类的保护规则：未找到任何来源，凭印象没有这种硬上限。

---

## Q7. Boss / Leader 设计（Hive Leader、岛屿 Boss、最终关）与难度分级（Easy / Normal / Hard / Unfair）

### Takeaway
岛屿 Boss 是“放大版的普通 Vek”：同一攻击形状，数值放大、范围扩展（单格变 3 格、单向变双向、附加火焰或网），再加上 Massive，让最省事的“推进水里”失效。最终关在 Volcanic Hive，有 Psion Tyrant 的全场每回合 1 伤害光环。难度主要通过刷怪数量 / 种类，以及 AI 选最优解的频率来调节；AE 加了 Unfair 难度。

### Cited Findings
- 各 Leader 的数值和攻击形状见 Q1（Beetle Leader 冲锋 3 伤害并点燃路径；Firefly Leader 双向各 4 伤害；Hornet Leader 3 格各 2 伤害；Scorpion Leader 网住全部相邻目标并造成 2 伤害；Spider Leader 扔 2–3 个蛋；Large Goo 分裂；Psion Abomination 叠加多种 Psion 光环）。全部 Massive。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Bot-Leader Mk III（5 HP，3 格火箭各 2 伤害）是 Pinnacle 机器人岛的 Boss。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Psion Tyrant 只在 Volcanic Hive 出现，每回合结束对玩家单位造成 1 伤害。 — [ludo.guide](https://www.ludo.guide/guide/into-the-breach/veks)
- Spider、Beetle、Large Goo、Firefly、Hornet Leader 都因 Massive 而不能被推进水里杀死。 — [Gamepressure](https://www.gamepressure.com/into-the-breach/combat/z1aa78)
- AE 新增 10 场 Boss 战，以及“Even more challenging difficulty mode, Unfair Mode!”。 — [GamingOnLinux](https://www.gamingonlinux.com/2022/07/into-the-breach-advanced-edition-update-is-out-now)、[PC Gamer](https://www.pcgamer.com/into-the-breach-launches-free-advanced-edition-update)
- 难度对 AI 的影响：高难度下 AI 更常选最优解，低难度下更常选次优。刷怪数量是主要平衡杠杆。 — [开发者 AI 文档](https://docs.google.com/document/d/1OPRNzAVQNgPtP35HzhV2ZzEqE1eCdXbWA7lEZXDdMHQ/mobilebasic)
- Matthew Davis：“You need to always be able to manipulate them … If the enemy is in a position where you can't move it, then it becomes this unstoppable force and it's not fun at all.” — [Game Developer：Reimagining failure](https://www.gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)

### Inferences
- Boss = 普通怪攻击形状 × 范围扩展 + 一个附加元素（火、网、分裂、光环）+ 免疫最廉价的解法（Massive）。Boss 仍然可以推动，符合 Davis“必须始终能操控敌人”的原则。我们的 Boss 可以沿用：保留推动，只免疫“推入即死”。
- Psion Abomination 和 Psion Tyrant 说明，Boss 可以完全不攻击，只改全场规则；这比堆数值更适合 8x8 小棋盘。

### Gaps
- Hive Leader（最终 Boss）的 HP、攻击和阶段设计，以及最终任务“保护炸弹”的回合数：没有找到来源。
- AE 的 10 个新 Boss 名单和数值：Fandom 抓取失败。
- 各难度的具体差异（Easy 少刷多少、Hard 何时出现 Alpha、Unfair 改了什么）：没有找到定量来源。

---

## Q8. 开发者对敌人设计哲学的论述（GDC 演讲、采访、复盘）

### Takeaway
三条一手原则贯穿始终：**清晰度压倒一切**（宁可砍掉酷点子）；**敌人必须始终可被操控**（不可推、卡死角的敌人“不好玩”）；**难度来自地图和刷怪数量，不来自 AI 智商或堆怪**。AI 刻意做成单步贪心、“够用就好”。

### Cited Findings
- “As a game design principle, we would sacrifice cool ideas for the sake of clarity every time.”（Justin Ma） — [Game Developer：UI 采访](https://www.gamedeveloper.com/design/-i-into-the-breach-i-dev-on-ui-design-sacrifice-cool-ideas-for-the-sake-of-clarity-every-time-)
- “It was important to control the map design in a way that it didn't generate maps that aren't fun to play on.”（Matthew Davis）地图是手工设计的。 — [Game Developer：Reimagining failure](https://www.gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)
- “The most frustrating thing that can happen is to have situation where you have no options whatsoever to resolve.”（Justin Ma） — [Game Developer：Reimagining failure](https://www.gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)
- 地图手工制作，只有少量随机元素（如森林位置）；设计时避开封闭角落和难以操控的地形：“It's easier to design the maps not to have those than to teach an AI to avoid them.” — [开发者 AI 文档](https://docs.google.com/document/d/1OPRNzAVQNgPtP35HzhV2ZzEqE1eCdXbWA7lEZXDdMHQ/mobilebasic)
- Justin Ma 对 Gamasutra 说，游戏不显得“不可能”，主要靠地图设计而非 AI。 — 搜索摘要引自 [Game Developer：Road to the IGF](https://gamedeveloper.com/game-platforms/road-to-the-igf-subset-games-i-into-the-breach-i-)
- 用“flood the board”加难度被否定（Davis、Ma 均有表态，见 Q4）。 — [Game Developer：Reimagining failure](https://www.gamedeveloper.com/design/reimagining-failure-in-strategy-game-design-in-i-into-the-breach-i-)
- GDC 2019 “'Into the Breach' Design Postmortem”（Matthew Davis）：讲早期草稿到最终平衡、多年的砍内容与迭代、如何选择难度；开发历时约 4 年。 — [GDC Vault](https://www.gdcvault.com/play/1025772/)、[80.lv](https://80.lv/articles/gdc-2019-an-inside-look-at-into-the-breach)、搜索摘要引自 [gdconf.com](https://www.gdconf.com/news/get-inside-look-making-breach-gdc-2019)
- 早期原型有城市建造和科技树，后来砍掉。 — 搜索摘要引自 [PC Gamer](https://pcgamer.com/into-the-breach-originally-had-city-building-and-tech-trees-creators-reveal)

### Inferences
- 对我们的直接借鉴清单：
  1. 每个怪物的攻击能用“高亮格 + 方向箭头 + 伤害数字”讲清楚，讲不清就砍。
  2. 每个怪物都至少要有一种被玩家操控（推、拉、冻、烟、地形）的手段，“完全不可操控”只给极少数特殊怪，并且要有其他弱点（如 Burrower 受伤后钻地）。
  3. AI 用简单打分（+5 / +5 / −2）加 Top-N 随机，难度通过 N 的大小和刷怪数调节。
  4. 关卡手工制作，避免死角。用户选了白模 demo，可以先手摆 2–3 张 8x8 图，不急着做程序化生成。
  5. 同屏敌人数量宁少勿多，每多一个单位都可能让谜题无解。

### Gaps
- GDC 2019 演讲的视频和逐字稿没有抓到，演讲中关于敌人设计的具体内容（例如被砍掉的敌人）未知。
- Kicktraq 转载的 Justin Ma 原话来自搜索摘要，原文没有完整读取。
