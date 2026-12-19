![天亮以前 · Before the Light，天蛾人提着灯，隔着卧室望向发条兔](docs/images/banner.jpg)

# 天亮以前 · Before the Light

**孩子睡着以后，守着他的怪物们出门了。**

《天亮以前》是一款以元素连锁反应为核心的回合制战棋 Roguelite。你带领一群从童年记忆里走出来的怪物，穿过梦里的四个房间。每当一个同伴倒下，梦就少一分安稳。安稳度归零，所有人都会回到床边。

*Before the Light is a turn-based tactics roguelite about the monsters who guard a sleeping child. Flood the floor, call down lightning, and make sure your friends have moved out of the water first. The Windows demo is in Simplified Chinese.*

[运行试玩版](#运行试玩版) · [实机截图](#实机截图) · [操作](#操作) · [从源码运行](#从源码运行)

![儿童房战斗。血月照进窗户，守护者在积木、草丛和雾气之间迎敌](docs/images/nursery.jpg)

## 引雷之前，先看看脚下

浴室里，两只敌人隔着几格地砖。让溺水童灵用「冲浪」从它们身边穿过，沿途留下一片相连的水洼。发条兔只要瞄准其中一格，电就会沿着水面传开。要是天蛾人也站在水里，记得先把它挪走。

同一片水洼，还能打出另外几种结果。

| 在棋盘上做什么 | 接下来会发生什么 |
| --- | --- |
| 用火攻击水洼，再对雾放电 | 水洼变成雾，雾又变成会落雷的乌云。 |
| 用霜攻击水洼 | 水面结冰，切断导电路线。冰面很滑，被推开的单位会滑得更远。 |
| 用毒攻击水洼，再点火 | 水洼变成毒池，遇火爆炸。 |
| 点燃一格草地 | 火向相邻的草地蔓延。先想好下一回合从哪儿撤。 |

出手前可以预览伤害、位移和地形变化。按住 **Ctrl**，还能看见敌人的攻击范围与行动顺序。

## 今晚带谁出门？

最先入住的是天蛾人、噤声婆、溺水童灵和发条兔。每次出发挑选 **4 至 5 只**同伴，每只带 **4 个**技能。一路上，你会遇到新的守护者，也会捡到改变战斗规则的遗物。

| 试玩版内容 | 在梦里能遇到什么 |
| --- | --- |
| **12 只**可操作怪物 | 4 只初始伙伴，另有 8 只会在击败特定首领后入住。 |
| **122 个**可装备技能 | 主动与被动技能共用槽位。回家后，翻开书桌上的画本重新搭配。 |
| **181 件**遗物 | 「湿手指」让潮湿目标受到的电伤害从两倍变为三倍。「余烬」让火多烧一轮。 |
| **31 场**首领战 | 包含一场隐藏遭遇。碰到窗帘后的影子，先想办法照亮它。 |
| **12 级**长夜难度 | 首次通关后逐级解锁。每熬过一级，床头的墙上就会多一颗星。 |

以上数字来自 Windows 试玩版 `2026-12-18d`（`a942279`），包含随进度解锁的内容。

## 实机截图

| 浴室 · 连通的水洼 | 后院 · 荆棘和草地 |
| :---: | :---: |
| ![浴室棋盘上的水洼、毒池与发条兔](docs/images/bathroom.jpg) | ![纸风车和种子娃娃在后院迎战](docs/images/garden.jpg) |
| **屋顶 · 堆了一冬的雪人** | **回家 · 孩子还睡着** |
| ![月光下积雪覆盖的屋顶首领战](docs/images/rooftop.jpg) | ![守护者们聚在熟睡的孩子身旁](docs/images/home.jpg) |

## 运行试玩版

**Windows 64 位 · 简体中文 · 单人 · 键盘和鼠标**

拿到 Windows 试玩包后，完整解压 ZIP，双击 `BeforeTheLight.exe` 即可游玩。试玩包已包含运行游戏所需的引擎。

在标题画面选择「进入梦境」。点击**房门**出征，打开**书桌上的画本**搭配技能，或翻看**床头柜里的日记**，了解每只怪物为什么留在这里。

游戏提供三个存档位，存档目录为 `%APPDATA%\BeforeTheLight`。变身演出含短暂闪光和高对比度画面。

## 操作

| 按键 | 功能 |
| --- | --- |
| 鼠标左键 | 选择怪物、移动、施放技能 |
| 鼠标右键 | 查看敌人移动与攻击范围，或取消瞄准 |
| 按住 `Ctrl` | 查看全场威胁和敌方行动顺序 |
| `Tab` | 切换到下一只还能行动的怪物 |
| `1` – `9` | 选择技能 |
| `Q` / `E`、滚轮 | 旋转、缩放镜头 |
| 空格 / 回车 | 结束回合 |
| `Esc` | 取消瞄准或打开暂停菜单 |

## 从源码运行

准备好 **Godot 4.8** 和 **Git LFS**。项目中的模型、贴图和音频通过 Git LFS 管理。

```sh
git lfs install
git clone --branch main https://github.com/GA10d/Project_Dark_Fairytale.git
cd Project_Dark_Fairytale
git lfs pull
```

在 Godot 项目管理器中导入 [Game/godot/project.godot](Game/godot/project.godot)，等待首次资源导入完成，按 **F5** 运行项目。

| 目录 | 内容 |
| --- | --- |
| [Game/godot](Game/godot/) | 游戏工程与 Windows 导出说明 |
| [Game/godot/data](Game/godot/data/) | 技能、遗物、地图和战斗规则数据 |
| [Game/godot/scripts](Game/godot/scripts/) | 战斗逻辑、画面表现与界面交互 |
| [Game/godot/tests](Game/godot/tests/) | 规则测试和战斗模拟 |
| [Art/source](Art/source/) | 模型构建与美术资源制作脚本 |
| [工具](工具/) | 游戏数据配置工具 |

## 制作

由 [GA10d](https://github.com/GA10d) 制作，使用 Godot 和 Blender。开发过程中使用了 Claude 和 Codex 辅助策划、编程、美术制作与测试。部分角色头像和宣传图使用图像生成模型制作，战斗截图来自游戏实机。

如果你打出了一次意想不到的连锁反应，欢迎在 [Issues](https://github.com/GA10d/Project_Dark_Fairytale/issues) 里分享。遇到问题时，请附上试玩版版本、房间名称和出手前后的截图，方便复现。
