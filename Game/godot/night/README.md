# 血月房间

stage.gd 按三关的棋盘宽度载入 nursery、bath 或 orbit。四面墙随相机位置显示。eclipse.gdshader 绘制西窗月面，floor.gdshader 控制近窗红光，stage.gd 的局部光影响窗帘、地板和角色。缩短红光在地板上的距离可调 floor.gdshader 中 reflected 的 smoothstep 上限。

props.gd 负责把既有障碍格映射为儿童房家具、浴室用具和天文玩具。guardians.png 是选角与战斗 UI 共用的四格肖像。角色与基础家具位于 ../assets/models，技能图符位于 ../assets/icons，元素材质位于 ../shaders。

清水与清水、毒池与毒池按四邻域连接。同类共享边缘使用世界坐标采样，异类之间各自收岸。BoardView 在地形事件落地时更新相邻材质的 sides 和 corners。视图沿用现有战斗事件。

项目根目录下的 Art 保存模型制作源、概念图、文件清单及回退入口。
