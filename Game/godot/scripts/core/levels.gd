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
	return L

static func build(index: int, heroes: Array) -> GState:
	return build_from(LIST[index], heroes, index)

static func build_from(L: Dictionary, heroes: Array, seed_i := 0) -> GState:
	var rows: Array = L["map"]
	var lg: Dictionary = legend
	var ground: Dictionary = lg.get("ground", {})
	var props: Array = lg.get("props", ["prop_wardrobe"])
	var s := GState.new()
	s.h = rows.size(); s.w = str(rows[0]).length()
	var deploy := []
	var prop_i := seed_i * 2
	var fixed_props: Dictionary = L.get("props", {})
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
				if Rules.has_duration(gname): s.gtime[c] = Rules.duration_of(gname)
			elif ch == lg.get("spawn", "S"):
				s.spawn_points.append(c)
			elif ch == lg.get("deploy", "P"):
				deploy.append(c)
			elif ch == lg.get("guard", "G"):
				var g := s.add_unit("globe", "target", c)
				var ghp := int(s.params["guard_hp"])
				g.hp = ghp; g.max_hp = ghp; g.move = 0
	# 我方从中间的部署格开始放
	deploy.sort_custom(func(a, b): return abs(a.x - s.w / 2.0) < abs(b.x - s.w / 2.0))
	var placed := deploy.slice(0, heroes.size())
	placed.sort_custom(func(a, b): return a.x < b.x)
	for i in heroes.size():
		s.add_unit(heroes[i], "hero", placed[i])
	for e in L["enemies"]:
		s.add_unit(e[0], "enemy", e[1])
	return s
