# R19 战斗画面可读性：场景太暗、格子糊在一起

店主反馈（2026-12-17）：整个场景非常暗，地块经常糊在一起，影响体验。

## 现状诊断（改前截图，forward+）

- **整体太暗**：10 个战斗场景画面平均亮度只有 34~44（满分 255）。儿童房地面的反照率只有 0.045，几乎是黑的。
- **棋盘和棋盘外没有区别**：棋盘内外是同一块地板、同样的亮度，视线没有落点。
- **格线几乎看不见**：格线是深蓝色、半宽 0.002 格的发光线，远处半边基本消失。
- **地面花纹和格子打架**：厨房黑白砖是一格 2×2 块、浴室瓷砖也是半格一块，主卧的菱形地毯、花园的垄沟都比格线显眼，眼睛分不清哪条线是格子。
- **敌我分不清**：敌人脚下的圈是灰色（敌人不在元素色表里，按白色 ×0.4），暗红色的蜘蛛压在暗色地板上。

## 同类游戏怎么做

| 游戏 | 做法 | 我们借什么 |
|---|---|---|
| Into the Breach | 每一格是一块独立的"砖"，砖之间有清楚的缝；棋盘是画面里最亮、最干净的一块，背景只是一圈暗色边；设计上"为了清楚，酷点子都可以砍"（[Game Developer 采访](https://gamedeveloper.com/design/-i-into-the-breach-i-dev-on-ui-design-sacrifice-cool-ideas-for-the-sake-of-clarity-every-time-)） | 格缝、棋盘最亮、背景压暗 |
| Sunderfolk | 美术总监说"明暗对比是可读性最好的朋友"；每个单位脚下一个圈，怪物是尖刺圈、英雄是圆滑圈、颜色也不同，一眼分敌我（[But Why Tho 采访](https://butwhytho.net/2025/04/sunderfolk-daren-bader-visual-design)） | 敌人统一红圈、我方元素色圈 |
| Icewyrm《减少画面混乱》 | 把截图去色看明暗：主角和单位最亮、对比最高，地面是暗而低对比的灰；背景压暗、可走的地面和角色提亮；"什么都抢眼就什么都不抢眼"（[原文](https://icewyrmgames.github.io/research/reducing-visual-confusion-in-your-game)） | 去色检查、单位 > 棋盘 > 背景的明暗层级、别过度 |
| XCOM 2 / 战术奥伽 重生 | 夜间任务也给棋盘一层清楚的格子覆盖；重生版把格子显示做成可开关的选项 | 格线在任何地面上都要看得见（亮线 + 暗缝） |
| 三角战略（HD-2D） | 地图要从各个角度都好看，花了大量精力处理"地图边缘"（[The Outer Haven](https://theouterhaven.net/2022/05/triangle-strategy-had-challenges-in-making-hd-2d-art-style-work)） | 棋盘外的边缘压暗、去饱和，不和棋盘抢 |
| Fae Tactics | 站在水里、高低差、要隐身这些状态一眼看得出（[Game Developer](https://gamedeveloper.com/design/making-the-tactics-genre-more-accessible-less-intimidating-in-i-fae-tactics-i-)） | 地形本身要读得出（后续） |

## 落地（本次）

参数全部在 `data/scenery.json` 的 `readability`：`default` 是底，按房子覆盖几项，`on: false` 回到旧画面。

1. **地面**（`night/floor.gdshader`）：棋盘里提亮（board_lift）、棋盘外压暗并去饱和（surround_dim）；格线加宽加亮（grid_width、grid_strength、grid_color）；格线两侧压一道暗缝（gutter），暗地面靠亮线、亮地面靠暗缝；隔格 ±6% 明暗（checker）方便数格子。
2. **花纹对齐格子**（pattern_damp > 0）：厨房黑白砖、浴室瓷砖改成一块 = 一格；主卧菱形、花园垄沟在棋盘里压淡。
3. **舞台光**（`night/stage.gd` stage_light）：棋盘上方偏镜头一侧一盏柔光，只照棋盘，不投影、不打高光（水面高光 + 辉光会把格子烧白）。墙和远处留在暗里，夜晚氛围不丢。
4. **画面**：曝光 ×1.08，环境光 ×1.15。
5. **单位**（`unit_view.gd` + readability.units）：每个单位一圈很淡的阵营色边光（我方冷白、敌方暖红）；敌人脚下统一红圈，我方元素色圈加亮。
6. **高亮**：移动范围的底色 0.107 → 0.2，地面亮了以后蓝色范围依然看得见。

调参时踩过的坑：第一轮（棋盘 ×1.7、舞台光 1.6）太亮，主卧像粉色浴垫，蓝色移动范围被冲没了；退到棋盘 ×1.35、舞台光 0.9，并给厨房、主卧、阁楼、地下室、屋顶、后院单独压低。

## 以后可以做

- 地形读不出：后院的草地上种"低草"是绿上加绿。可以给地形加按种类着色的底板（ITB 每种地块一个颜色）。
- 设置里加"网格强度"滑杆（战术奥伽 重生）。
- 去色截图检查加进美术自测。
