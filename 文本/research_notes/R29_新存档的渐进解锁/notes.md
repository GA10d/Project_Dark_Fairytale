# R29 调研：新存档怎么一点点把机制交给玩家

> 2026-12-17，店主问：有没有递进式解锁内容的机制？新存档不要第一局就把所有机制塞给玩家，每打 2~3 把体验 1~2 个新机制（像蜡这样的进阶元素），一开始只给和初始怪物对应的 4 种元素。不用重排地图上的元素，数字只是个大意。
> 问题：成熟的肉鸽怎么做"局外解锁 = 渐进教学"；什么算一次进度；解锁的东西从哪些池子里拿掉；怎么告诉玩家。

## 1. 杀戮尖塔：分数攒解锁

来源：[Slay the Spire Wiki：Score](https://slaythespire.wiki.gg/wiki/Score)、[slaythespire.info：怎么解锁角色、卡牌、遗物](https://slaythespire.info/en/how-to-unlock-characters-cards-and-relics-spoiler-warning/)

- 每局结束（**输了也算**）按分数给经验，攒满一档给这个角色一组新卡 / 新遗物（每档 3 样），一共几档；新角色靠打第一个角色解锁。
- 一开始卡池故意小，新卡往池子里加，玩家先学会基础牌。
- **启发**：进度要按"局"算、输了也算，否则卡住的新手永远看不到新东西。每次给的量要小（几样），一共几档就走完。

## 2. 哈迪斯：失败也是进度，机制按顺序登场

来源：[Gameroom：Bad beginnings: solving roguelikes' early game issues](https://gameroom.substack.com/p/bad-beginnings-solving-roguelikes)、[Vice：How Hades made a genre known for being impossibly hard accessible](https://www.vice.com/en/article/how-hades-made-a-genre-known-for-being-impossibly-hard-accessible)

- 每次死亡回家都推进剧情、解锁东西；混沌门、契约、新武器都是打了几局以后才出现，第一局只有最基础的选择。
- **启发**：新机制在"回家"那一刻告诉玩家（结算 / 回家画面），下一局马上能遇到；不要在局中途突然塞。

## 3. 渐进教学型局外成长

来源：[hamatti：Meta progression with gradual tutorial in roguelike games](https://notes.hamatti.org/Gaming/Video-games/Meta-progression-with-gradual-tutorial-in-roguelike-games)

- 局外解锁最好的用处之一是"分批教学"：先只给少量规则，玩家熟悉了再一样一样加；每次新东西都有一句话说明。
- **启发**：把"解锁"当成教学顺序，每次 1~2 样、配一句说明。

## 4. 小丑牌：一开始锁住一部分小丑

来源：[dood.gg：Balatro Unlock Guide](https://dood.gg/pl/balatro/guides/unlock-guide)、[Prima：How to unlock everything in Balatro](https://primagames.com/gaming/how-to-unlock-everything-in-balatro-jokers-decks-vouchers-and-more)

- 新存档只有一部分小丑在池子里，复杂的、要特定玩法的小丑要先达成条件才进池；被锁的东西在图鉴里显示成问号。
- **启发**：锁的是"抽取池"，不是删内容；已经有的系统（我们的怪物靠 Boss 解锁、技能靠出征解锁）照旧。

## 5. 我们已经有的

- 怪物：初始 4 只（火 / 毒 / 水 / 电），其他 8 只打某个房子的 Boss 入住（20，D88）。
- 技能：每只一开始 4 个，每出征一次解锁一个（12）。
- 长夜：通关后才出现（32）。
- 账号第一局：房间 1 只用带水洼或雾的模板、只有一张任务卡（D69）。
- 缺的：**元素和房子**。第一局就会碰到霜、蜡、草、风的敌人、地形、遗物和事件。

## 6. 落地（34，D103）

- 进度 = "夜数"：算出征的局（打完、梦碎、打完第 1 个房间再放弃都算），和技能解锁同一条规则。
- 阶梯（`data/run/progression.json`）：0 夜 火 水 毒 电（+ 它们自己就会造出来的雾）；2 夜 风；4 夜 草；6 夜 霜；8 夜 蜡 + 被包围 / 突袭；走完以后故障房才可能出现。数值随便改。
- 新怪物入住时它的元素马上开放（像尖塔解锁新角色就带来新卡）。
- 锁的是抽取池：房子（门）、地图、敌人、Boss、精英词缀、房间 / 噩梦修正、事件、遗物、技能解锁顺序。池子筛空了就退回不筛，**不重画地图**（低草这类初始元素本来就会造出来的地形不算进阶）。
- 回家结算写"梦更深了：X —— 一句话；某某房子的门开了"，出征第 ③ 步写"再守 N 夜，梦里会出现 X"。
