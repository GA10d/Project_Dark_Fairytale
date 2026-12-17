# R28 背景音乐：一个地方一首、跟着战况加层

> 为策划案 33（背景音乐）做的调研。问题：现在全游戏只有一首自适应配乐（儿童房的摇篮曲），安全屋、走廊、每个房子、Boss 都在放它；同类游戏怎么给地方配乐、怎么切换、Boss 和最后一战怎么处理。

## 看了什么

- **陷阵之志（Into the Breach，Ben Prunty）**：每个岛一首自己的曲子，最后的火山另有一首；作曲讲过要在"科幻 + 人味"之间找声音，每个地方的乐器和气质不同，但都是同一个世界。参考：[PC Gamer：How I made Into the Breach's soundtrack](https://www.pcgamer.com/how-i-made-into-the-breachs-soundtrack/)、[NME](https://www.nme.com/features/gaming-features/into-the-breach-rock-the-spacebar-3280988)。
- **超越光速（FTL，同一作曲）**：每个区域一首曲子，有"探索版"和"战斗版"两条，同步播放，遇敌时交叉淡入战斗版 —— 和我们的"分轨按强度淡入淡出"是同一个思路。
- **哈迪斯 1 / 2（Darren Korb）**：每个区域一首、每个 Boss 一首，区域曲在房间里按战况加减乐器（只剩里拉琴的安静版 → 全乐队）；最后的 Boss 有专门的曲子。参考：[PC Gamer：No soundtrack does it like Hades 2](https://www.pcgamer.com/games/roguelike/no-soundtrack-does-it-like-hades-2/)、[Laced Records：Rock Band 对配乐的影响](https://www.lacedrecords.com/blogs/blog/how-rock-band-influenced-hades-soundtrack)（分轨思路）。
- **杀戮尖塔（Clark Aboud）**：每幕一首地图 / 战斗曲，Boss 一首、最后的心脏一首；商店、休息点安静。参考：[Steam 原声带页](https://store.steampowered.com/app/877620)。
- **暗黑地牢**：每个区域有探索曲和战斗曲，营地（安全区）一首温暖的。

## 结论（落地到 33）

1. **一个地方一首**：标题、安全屋（温暖、大调）、走廊（踮脚、轻）、每个房子一首战斗曲（乐器和房间对上：浴室玻璃水滴、厨房锅碗、地下室锅炉水管、阁楼旧唱片……），Boss 一首共用、终局房间的 Boss 一首。
2. **曲内加层不换曲**：保留现有引擎的做法 —— 同一首曲子的所有分轨同步循环，按战况调音量（FTL / 哈迪斯）。新曲子沿用同样的 6 个强度角色 + 4 个英雄乐器层，英雄卡点在每个房子都能用。
3. **换地方才换曲**：交叉淡入淡出（旧的 2~3 秒淡出、新的从头淡入）；同一个地方再进不重新开始。
4. **Boss 一首共用 + 最后一战专门一首**（尖塔、哈迪斯都这样）；故障房的 Boss 留在故障房的曲子里（它本来就是"不该被看见"的房间）。
5. **都要能调**：哪里放哪首、每级强度各层多响，写在数据表里，给店主和朋友调。
