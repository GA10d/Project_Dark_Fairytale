# 血月房间

stage.gd 按三关的棋盘宽度载入 nursery、bath 或 orbit。四面墙随相机位置显示。eclipse.gdshader 绘制西窗月面，floor.gdshader 控制近窗红光，stage.gd 的局部光影响窗帘、地板和角色。缩短红光在地板上的距离可调 floor.gdshader 中 reflected 的 smoothstep 上限。

props.gd 负责把既有障碍格映射为儿童房家具、浴室用具和天文玩具。guardians.png 是选角与战斗 UI 共用的四格肖像。角色与基础家具位于 ../assets/models，技能图符位于 ../assets/icons，元素材质位于 ../shaders。

清水与清水、毒池与毒池按四邻域连接。同类共享边缘使用世界坐标采样，异类之间各自收岸。BoardView 在地形事件落地时更新相邻材质的 sides 和 corners。视图沿用现有战斗事件。

项目根目录下的 Art 保存模型制作源、概念图、文件清单及回退入口。

## 其他房子（厨房、阁楼、地下室、主卧、后院、花园、树屋）

模型源在 `Art/source/houses.py`，用 `python build_houses.py [名字]`（bpy）生成到这里。每栋房子的布景写在 `data/scenery.json`：墙的 GLB、`floor.gdshader` 的地面花纹编号（3 厨房、4 阁楼、5 地下室、6 主卧、7 后院、8 花园、9 树屋）、环境光、点光源和闪烁方式（fire、bulb、storm、breath）、北墙门缝光和西窗红光的开关。障碍格的家具池在 `map_legend.json` 的 `props_by_room`。地图可以写 `"scene": "treehouse"` 用另一栋房子的布景（后院的 Boss 在树屋里打）。

自测：`--map=<地图> --house=<房子>` 换布景截图；`tests/prop_shots.tscn -- <房子>` 拍家具排排站；`tests/door_art.tscn` 在每栋房子里对着门重拍选门卡片的门画（`assets/doors/`）。

## 战斗可读性

`data/scenery.json` 的 `readability`（调研见 `文本/research_notes/R19_战斗画面可读性/notes.md`）：棋盘里提亮、棋盘外压暗去饱和、格线和格缝、厨房/浴室的砖一块一格、棋盘上方一盏只照棋盘的柔光、曝光和环境光倍数，以及单位的阵营色边光和脚下圈。`default` 是底，按房子名覆盖；`on: false` 回到旧画面。安全屋和门画不用（BoardView.readable / stage.readable = false）。

地形底座（`readability.default.terrain`，`shaders/terrain_base.gdshader`）：每种地形在地板上垫一块自己颜色 + 花纹的底，同种地形连成一片只描外圈。颜色表按地形本名写（水流↑ 等算 水流），没写的用 rules.json 的 ui.col。
