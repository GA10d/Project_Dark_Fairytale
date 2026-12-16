class_name Levels
extends RefCounted
## 三关。地图字符：# 家具  . 空地  , 低草  " 高草  ~ 水洼  = 毒池  % 雾  ^ 荆棘  S 出生点  P 我方部署  G 守护目标
## 目标：sweep 消灭全部敌人；survive 撑过 N 回合；guard 守护玻璃球撑过 N 回合

const LIST := [
	{
		"title": "第一夜", "sub": "儿童房", "goal": "sweep", "rounds": 0,
		"motto": "PURGE", "motto_sub": "消灭所有怪物",
		"map": [
			"##S..S##",
			"#......#",
			"..\"\"..,.",
			"..\",#...",
			".,..#,,.",
			"..\"...S.",
			"#......#",
			"##PPPP##",
		],
		"enemies": [["crawler", Vector2i(2, 1)], ["spitter", Vector2i(5, 1)], ["crawler", Vector2i(6, 4)]],
		# 第 n 轮敌方回合末从出生点钻出
		"waves": {1: ["crawler"], 2: ["spitter", "crawler"]},
		"music_base": 1,
	},
	{
		"title": "第二夜", "sub": "浴室", "goal": "survive", "rounds": 5,
		"motto": "SURVIVE", "motto_sub": "撑过 5 回合",
		"map": [
			"#.S...S.#",
			"....~....",
			".~~...#..",
			".~..#..~.",
			"......~~.",
			"#..~....#",
			"...~~.#.S",
			".........",
			"##PPPPP##",
		],
		"enemies": [["roller", Vector2i(2, 1)], ["lamplighter", Vector2i(6, 1)], ["roller", Vector2i(7, 5)]],
		"waves": {1: ["lamplighter"], 2: ["roller", "lamplighter"], 3: ["roller", "lamplighter"], 4: ["roller", "lamplighter"]},
		"target_count": {1: 4, 2: 4, 3: 5, 4: 5},
		"music_base": 1,
	},
	{
		"title": "第三夜", "sub": "梦的中心", "goal": "guard", "rounds": 5,
		"motto": "PROTECT", "motto_sub": "别让玻璃球被打碎",
		"map": [
			"##S....S##",
			"#..\"\"....#",
			"..\",.~~...",
			".,..#.~.=.",
			"S...#...=.",
			"..~....^.S",
			".=...%%...",
			"#....G...#",
			"#..PP.PP.#",
			"###....###",
		],
		"enemies": [["crawler", Vector2i(2, 1)], ["spitter", Vector2i(7, 1)], ["roller", Vector2i(1, 4)], ["lamplighter", Vector2i(8, 5)]],
		"waves": {1: ["crawler", "lamplighter"], 2: ["spitter", "roller"], 3: ["crawler", "lamplighter"], 4: ["roller", "spitter"]},
		"target_count": {1: 4, 2: 4, 3: 5, 4: 5},
		"music_base": 2,
	},
]

const GROUND := {",": "低草", "\"": "高草", "~": "水洼", "=": "毒池", "%": "雾", "^": "荆棘"}
const PROPS := ["prop_wardrobe", "prop_bed", "prop_desk", "prop_toybox", "prop_blocks", "prop_rocking_horse"]

static func build(index: int, heroes: Array) -> GState:
	var L: Dictionary = LIST[index]
	var rows: Array = L["map"]
	var s := GState.new()
	s.h = rows.size(); s.w = rows[0].length()
	var deploy := []
	var prop_i := index * 2
	for y in s.h:
		var row: String = rows[y]
		for x in s.w:
			var ch := row[x]
			var c := Vector2i(x, y)
			if ch == "#":
				s.props[c] = PROPS[(prop_i + x * 3 + y * 5) % PROPS.size()]
			elif GROUND.has(ch):
				s.ground[c] = GROUND[ch]
				if Rules.DURATION.has(GROUND[ch]): s.gtime[c] = Rules.DURATION[GROUND[ch]]
			elif ch == "S":
				s.spawn_points.append(c)
			elif ch == "P":
				deploy.append(c)
			elif ch == "G":
				var g := s.add_unit("globe", "target", c)
				g.hp = 5; g.max_hp = 5; g.move = 0
	# 我方从中间的部署格开始放
	deploy.sort_custom(func(a, b): return abs(a.x - s.w / 2.0) < abs(b.x - s.w / 2.0))
	var placed := deploy.slice(0, heroes.size())
	placed.sort_custom(func(a, b): return a.x < b.x)
	for i in heroes.size():
		s.add_unit(heroes[i], "hero", placed[i])
	for e in L["enemies"]:
		s.add_unit(e[0], "enemy", e[1])
	return s
