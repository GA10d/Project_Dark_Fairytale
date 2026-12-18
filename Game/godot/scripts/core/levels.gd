class_name Levels
extends RefCounted
## 关卡（地图模板）从 res://data/maps/*.json 读取；地图编辑工具（工具/地图编辑）读写同一批文件。
## 地图字符见 res://data/map_legend.json。目标：sweep 消灭全部敌人；survive 撑过 N 回合；guard 守护目标撑过 N 回合。
##
## 对外仍是原来的形状：LIST[i] = {title, sub, goal, rounds, motto, motto_sub, music_base,
##   map: [行字符串], enemies: [[kind, Vector2i]], waves: {int: [kind]}, target_count: {int: int}, id, room}

const MAP_DIR := "res://data/maps/"
const CAMPAIGN := "res://data/campaign.json"
const LEGEND := "res://data/map_legend.json"

static var LIST: Array = load_campaign("demo")
## 每个房间打赢后的奖励（data/rewards.json，按地图 id；不写 = 遗物三选一）
static var REWARDS: Dictionary = _read_json("res://data/rewards.json").get("rooms", {})
static var legend: Dictionary = _read_json(LEGEND)

static func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("读不到 " + path)
		return {}
	var v = JSON.parse_string(f.get_as_text())
	if typeof(v) != TYPE_DICTIONARY:
		push_error("JSON 格式不对：" + path)
		return {}
	return v

static func load_campaign(name: String) -> Array:
	var c := _read_json(CAMPAIGN)
	var out := []
	for id in c.get(name, []):
		out.append(load_map(str(id)))
	return out

## 读一张地图，换成规则层用的形状（Vector2i、整数键）
static func load_map(id: String) -> Dictionary:
	var m := _read_json(MAP_DIR + id + ".json")
	var L := m.duplicate(true)
	L["rounds"] = int(m.get("rounds", 0))
	L["music_base"] = int(m.get("music_base", 1))
	var es := []
	for e in m.get("enemies", []):
		es.append([str(e["kind"]), Vector2i(int(e["pos"][0]), int(e["pos"][1]))])
	L["enemies"] = es
	var waves := {}
	var raw_w: Dictionary = m.get("waves", {})
	for k in raw_w: waves[int(k)] = Array(raw_w[k])
	L["waves"] = waves
	if m.has("target_count"):
		var tc := {}
		var raw_t: Dictionary = m["target_count"]
		for k in raw_t: tc[int(k)] = int(raw_t[k])
		L["target_count"] = tc
	var obs := []     # 模板里的目标物是 {kind, pos}；build_from 要 [种类, 格子]
	for o in m.get("objects", []):
		obs.append([str(o["kind"]), Vector2i(int(o["pos"][0]), int(o["pos"][1]))] if o is Dictionary else o)
	L["objects"] = obs
	return L

static func rewards_of(L: Dictionary) -> Array:
	return Array(REWARDS.get(str(L.get("id", "")), ["relic"]))

## relics：这一场生效的遗物（按获得顺序），在读地图之前应用；battle_seed：遗物触发器用的种子
static func build(index: int, heroes: Array, relics := [], battle_seed := 0) -> GState:
	return build_from(LIST[index], heroes, index, relics, battle_seed)

static func build_from(L: Dictionary, heroes: Array, seed_i := 0, relics := [], battle_seed := 0) -> GState:
	var rows: Array = L["map"]
	var lg: Dictionary = legend
	var ground: Dictionary = lg.get("ground", {})
	var s := GState.new()
	# 场景：地图可以用 scene 指定另一套布景（例如后院的 Boss 在树屋里打），否则跟房子种类走
	s.room_type = str(L.get("scene", "")) if str(L.get("scene", "")) != "" else str(L.get("room_type", ""))
	# 障碍格放什么家具：按房子种类挑（map_legend 的 props_by_room），没有就用儿童房的
	var props: Array = lg.get("props_by_room", {}).get(s.room_type, lg.get("props", ["prop_wardrobe"]))
	s.battle_seed = battle_seed
	Relics.apply(s, relics, L.get("ops", []))
	s.h = rows.size(); s.w = str(rows[0]).length()
	var deploy := []
	var prop_i := seed_i * 2
	var fixed_props: Dictionary = L.get("props", {})
	var devs := []     # 客厅的电器：[种类, 格子]（读完地图再放，好配对）
	for y in s.h:
		var row: String = rows[y]
		for x in s.w:
			var ch := row[x]
			var c := Vector2i(x, y)
			if ch == lg.get("block", "#"):
				var key := "%d,%d" % [x, y]
				s.props[c] = fixed_props[key] if fixed_props.has(key) else props[(prop_i + x * 3 + y * 5) % props.size()]
			elif ground.has(ch):
				var gname: String = ground[ch]
				s.ground[c] = gname
				if s.has_dur(gname): s.gtime[c] = s.dur(gname)
			elif ch == lg.get("spawn", "S"):
				s.spawn_points.append(c)
			elif ch == lg.get("deploy", "P"):
				deploy.append(c)
			elif ch == lg.get("guard", "G"):
				var g := s.add_unit("globe", "target", c)
				var ghp := int(s.params["guard_hp"])
				g.hp = ghp; g.max_hp = ghp; g.move = 0
			elif lg.get("devices", {}).has(ch):
				devs.append([str(lg["devices"][ch]), c])
	_place_devices(s, devs, L.get("devices", {}))
	# 我方从中间的部署格开始放（开打前还能在布阵区里重新摆，见 Deploy）
	deploy.sort_custom(func(a, b): return abs(a.x - s.w / 2.0) < abs(b.x - s.w / 2.0))
	var placed := deploy.slice(0, heroes.size())
	placed.sort_custom(func(a, b): return a.x < b.x)
	for i in heroes.size():
		s.add_unit(heroes[i], "hero", placed[i])
	# 一局里生成的开局地形（房间修正、事件，14 §2.4.1）：盖在地图上
	for c in L.get("start_ground", {}):
		var gname: String = L["start_ground"][c]
		if gname == "": s.ground.erase(c); s.gtime.erase(c); continue
		s.ground[c] = gname
		if s.has_dur(gname): s.gtime[c] = s.dur(gname)
		else: s.gtime.erase(c)
	# 目标物（摧毁目标等，14 §3.2.4）
	for o in L.get("objects", []):
		var ob := s.add_unit(o[0], "target", o[1])
		var od: Dictionary = Rules.OBJ.get(o[0], {})
		ob.hp = int(od.get("hp", s.params.get("guard_hp", 3))); ob.max_hp = ob.hp; ob.move = 0
	for e in L["enemies"]:
		if e.size() > 2: Flow.place_enemy(s, e[0], e[1], e[2])
		else: Flow.scale_hp(s, s.add_unit(e[0], "enemy", e[1]))
	# 遭到突袭（28）：敌人放好以后把我方随机打散（按这一场的种子，读档回放一样）
	if Deploy.formation(L) == "ambush": Deploy.scatter(s, L)
	# 一局里的伤痕和事件给的开局状态（14 §4.2、§5.4）
	var hm: Dictionary = L.get("hero_mods", {})
	for u in s.alive_units("hero"):
		for key in ["*", u.kind]:
			var d: Dictionary = hm.get(key, {})
			if d.is_empty(): continue
			if d.has("max_hp"):
				var full: bool = u.hp >= u.max_hp
				u.max_hp = maxi(1, u.max_hp + int(d["max_hp"]))
				u.hp = u.max_hp if full else mini(u.hp, u.max_hp)     # 升级加的血量上限开场是满的
			if d.has("hp"): u.hp = clampi(u.hp + int(d["hp"]), 1, u.max_hp)
			for st in ["shield", "burn", "poison", "chill", "frozen", "rooted", "move", "dmg_up", "extra_acts"]:
				if d.has(st): u.set(st, int(u.get(st)) + int(d[st]))
			if int(d.get("wet", 0)) > 0: u.wet = true
	# 羁绊（21）：两只都上场才生效
	if L.has("bonds"): Bonds.apply_battle(s, L["bonds"])
	# 事件给的灾害（16 §3）：{id, n, from, every}
	for hz in L.get("hazards", []):
		if not Rules.hazard_def(str(hz.get("id", ""))).is_empty(): s.hazard_rules.append(hz)
	var es: Dictionary = L.get("enemy_status", {})
	if es.size():
		for u in s.alive_units("enemy"):
			for st in es:
				if st == "wet": u.wet = true
				else: u.set(st, int(u.get(st)) + int(es[st]))
	return s

## 客厅的电器（电视、落地扇）：side target、role device 的单位。meta = 地图的 devices 表 {"x,y": {face, pair, drift}}；
## 电视按 pair 字母两两配对，没写 pair 的按读图顺序两台一对
static func _place_devices(s: GState, devs: Array, meta: Dictionary) -> void:
	var by_pair := {}
	var loose := []
	for dv in devs:
		var c: Vector2i = dv[1]
		var m: Dictionary = meta.get("%d,%d" % [c.x, c.y], {})
		var u := s.add_unit(dv[0], "target", c)
		u.hp = 1; u.max_hp = 1; u.move = 0
		var f = m.get("face", [0, 1])
		u.facing = Vector2i(int(f[0]), int(f[1]))
		var dr = m.get("drift", [0, 0])
		u.drift = Vector2i(int(dr[0]), int(dr[1]))
		if dv[0] != "tv": continue
		if m.has("pair"):
			var k := str(m["pair"])
			if not by_pair.has(k): by_pair[k] = []
			by_pair[k].append(u)
		else: loose.append(u)
	var groups: Array = by_pair.values()
	for i in range(0, loose.size() - 1, 2): groups.append([loose[i], loose[i + 1]])
	for gp in groups:
		if gp.size() == 2:
			gp[0].link = gp[1].uid
			gp[1].link = gp[0].uid
