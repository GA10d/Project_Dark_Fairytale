# R31 调研：战棋 / 肉鸽游戏里的界面和弹窗怎么做出"游戏感"

> 2026-12-17，店主看完 35 以后说："除了这个，游戏里所有内容都应该要有游戏设计的美感，去调研一下游戏内的这些 UI / 弹窗，看看别的游戏怎么做的。可以做得有创意一点。"

## 1. 杀戮尖塔 2：事件从弹窗变成整页插画

来源：[PCGamesN：Slay the Spire 2 events get an overhaul](https://www.pcgamesn.com/slay-the-spire-2/events-redesign)

- 一代的事件是"一个框 + 一张图 + 几个按钮"；二代改成整屏插画和动画，选项写成取舍，没有白拿的。
- **启发**：事件页不要外面的大框，插画是主角；选项先让人看见"得什么、丢什么"（图标），再看文字。

## 2. 杀戮尖塔：图标认得出来，说明靠悬停

来源：[Slay the Spire 视觉设计分析](https://halabaojia.pages.dev/collection/20260112-slay-the-spire-visual-design-analysis)

- 200 多件遗物每件一个独特图标，玩几局就记住；清楚的视觉层级、统一的颜色编码，不用花哨特效抢信息。
- **启发**：遗物、服务、结果都做成"圆章 + 图标"，颜色固定表示稀有度 / 元素；全文在悬停里。

## 3. 哈迪斯：祝福三选一是"卡"，不是列表（凭经验）

- 每个祝福一张竖卡：神的头像圆章、稀有度用边框颜色、一句效果；卡片依次飞进来，悬停时抬起发光。
- **启发**：遗物 / 契约三选一、升级三选一都做成竖卡，发牌动画、悬停摆正抬起。

## 4. 陷阵之志：清楚优先

来源：[Game Developer：Into the Breach dev on UI design](https://gamedeveloper.com/design/-i-into-the-breach-i-dev-on-ui-design-sacrifice-cool-ideas-for-the-sake-of-clarity-every-time-)（R30 已引用）

- 任务卡正面只放图标和数字；说明在悬停里；战斗 HUD 很克制。
- **启发**：任务卡把增援 / 站位 / 修正收成小药丸；战斗 HUD 只换皮，不加东西。

## 5. 暗黑地牢、邪恶冥刻：界面是世界的一部分（凭经验 + 资料）

来源：[The Diegetic Dilemma](https://indieklem.substack.com/p/19-the-diegetic-dilemma-benefits)、[Wayline：diegetic interfaces](https://www.wayline.io/blog/diegetic-interfaces-game-design)

- 暗黑地牢的面板是羊皮纸、铁框、手写字，城镇建筑就是菜单；邪恶冥刻的商店是桌上的东西、商人是一个角色。
- 叙事型界面（diegetic）沉浸感强，但会伤可读性，要留出看清楚的余地。
- **启发**：我们的世界是"孩子的卧室、剪纸插画的梦"，界面就做成床头那本剪纸故事书：纸片叠两层、缝线、缎带标题、胶带贴住的插画；商店是货架 + 价签 + 店主一句话。数字和图标照样清楚。

## 6. 结论

1. 统一一套材料：剪纸（两层纸 + 缝线）、缎带标题、圆章图标、胶带、价签。
2. 卡片歪一点（手工感），悬停摆正、抬起；一组卡像发牌一样落下；圆章轻轻浮。
3. 一页的主角是画或卡，不是框；说明收进悬停 / 小药丸 / 旁边的说明纸条。
4. 战斗 HUD 保持克制，只统一材质。
