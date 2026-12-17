# R24 调研：阁楼专属敌人、主卧做满

> 2026-12-17，路线图第 2 项"补齐半成品"：阁楼只有 3 张图、敌人全是通用的；主卧有场景美术但一直 `mvp: false`。
> 问题：一个房子靠什么"和别的房子打起来不一样"；以"睡着的大人、雾、香水"为主题的区域，机制从哪里来；机制 Boss 怎么做到"一看就懂"。

## 1. 杀戮尖塔：每一幕自己的怪物池和精英

来源：[Slay the Spire Wiki: Monsters](https://slaythespire.wiki.gg/wiki/Monsters)、[Slay the Spire 2 精英介绍](https://sts2.untapped.gg/en/guides/elites-intro)、[STS2 平行幕](https://mobalytics.gg/slay-the-spire-2/guides/alternate-acts)

- 每一幕有自己的普通怪池（前几场"弱池"、后面"强池"）、3 种精英、3 个 Boss；共用怪很少。
- 尖塔 2 的"平行幕"：同一幕位换一套怪和场地，让"第 2 幕"本身有两种打法。
- **启发**：房子的辨识度主要来自**它自己的敌人**，不是地图。阁楼至少 3 只、主卧至少 3 只专属敌人，剩下的用通用怪填满 7 种；主卧就是"终局池以外的另一扇门"，和阁楼 / 厨房同层轮换。

## 2. 陷阵之志：烟雾格

来源：[Into the Breach 战斗指南](https://www.gamepressure.com/into-the-breach/combat/z1aa78)、[Ludo guide: game mechanics](https://www.ludo.guide/guide/into-the-breach/game-mechanics)

- 站在烟里的单位不能攻击（敌人的攻击也会被取消），烟本身不伤人。玩家主动放烟来"关掉"一个敌人的攻击，是最清楚的一种防守。
- **启发**：我们的雾已经有 blind（站在雾里的远程攻击落空）。主卧把雾做成**双刃**：敌人会往雾里钻（新 AI 标签 `fog_lover`）、Boss 衣帽架站在雾里不受伤；玩家的解法是吹散 / 点着 / 冻住 / 推出去，全是已有的元素反应。

## 3. 小小梦魇：睡着的巨人

来源：[Little Nightmares 关卡与谜题设计](https://web.cs.dal.ca/~marzlin/tabea/blog/level-puzzle-design-little-nightmares/index.html)、[PC Gamer: Little Nightmares 2 评测](https://pcgamer.com/au/little-nightmares-2-review)

- 大人是巨大的、慢的、会醒的；紧张感来自"有一个计时器在走"，不是来自打斗。
- **启发**：主卧数值 Boss "被子里的大人"用**时钟**（每 3 轮打鼾，全场雾 + 推开周围），玩家看得见倒数；"数羊"会催眠（定身 1 轮）。不做潜行系统（成本高、和战棋节奏不合）。

## 4. 本项目自己的经验

- 19（Boss 池）：机制怪要"一句话说清怎么打"，并写在 `trait.text` 里；双子 / 免疫 / 拖尾都已有积木。
- 15 §11 的验收线：每个房子 ≥8 张专属图、每张 2~3 种目标、7 种敌人、≥2 种精英词缀、房间修正、3 个 Boss 含 ≥1 机制。

## 落地

策划案 29、D97：阁楼 + 旧电扇（推 2 格）/ 灯串（钩过来、导电）/ 旧收音机（杂音 + 倒下留乌云），5 张新图（加布阵线程的 2 张包围图共 10），词缀积灰；主卧 + 香水瓶 / 数羊 / 毛绒拖鞋，9 张图，3 个 Boss（被子里的大人 = 时钟数值 Boss；镜子里的妈妈 = 双子；衣帽架 = 雾中无敌），词缀香喷喷 / 积灰，8 个事件、6 件遗物。
