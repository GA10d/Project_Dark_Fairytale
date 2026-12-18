class_name Relics
extends RefCounted
## 遗物：数据读 res://data/relics.json。每件遗物是一组对规则表的操作（op）。
## 开战时按获得顺序把 op 应用到 GState（参数 params、规则表 rs、触发器），规则代码只读这两份，所以预览自动正确。
## 抽取用一局的种子，结果确定。说明见 文本/策划案/13_遗物系统.md。

const PATH := "res://data/relics.json"

const RARITY_NAME := {"common": "普通", "rare": "稀有", "legendary": "传说", "contract": "契约",
	"resonance": "共鸣", "exclusive": "专属", "event": "事件", "glitch": "故障"}
const RARITY_COL := {"common": Color("e6e1d8"), "rare": Color("6fb3ff"), "legendary": Color("ffc456"),
	"contract": Color("c27cff"), "resonance": Color("7ff0c8"), "exclusive": Color("ff8f6b"), "event": Color("a2a2ad"), "glitch": Color("ff2bd6")}
const ELEM_COL := {"火": Color(1, 0.5, 0.15), "水": Color(0.4, 0.72, 1), "毒": Color(0.6, 0.95, 0.2),
	"电": Color(1, 0.9, 0.3), "草": Color(0.45, 0.85, 0.4), "雾": Color(0.75, 0.78, 0.88),
	"风": Color(0.78, 0.93, 0.9), "霜": Color(0.7, 0.9, 1.0), "蜡": Color(1.0, 0.82, 0.55)}
## 怪物的元素（抽取时按队伍元素加权）
const UNIT_ELEM := {"fire01": "火", "poison01": "毒", "water01": "水", "elec01": "电", "frost01": "霜", "wax01": "蜡", "grass01": "草", "wind01": "风", "bubble01": "水"}
## 掷稀有度：房间序号 1~4（超过 4 按 4），普通 / 稀有 / 传说
const RARITY_ROLL := [[70, 27, 3], [60, 32, 8], [50, 38, 12], [45, 40, 15]]
const GENERAL := ["common", "rare", "legendary"]

static var DB: Dictionary = Rules._load_json(PATH)
static var BY_ID: Dictionary = _index()

static func _index() -> Dictionary:
	var out := {}
	for r in DB.get("relics", []): out[r["id"]] = r
	return out

static func def(id: String) -> Dictionary:
	return BY_ID.get(id, {})

static func all_ids() -> Array:
	return BY_ID.keys()

static func price(id: String) -> int:
	return int(DB.get("prices", {}).get(def(id).get("rarity", ""), 0))

static func color(id: String) -> Color:
	return RARITY_COL.get(def(id).get("rarity", ""), Color.WHITE)

# ---------------------------------------------------------------- 应用到一场战斗
## 开战：把遗物逐件应用到 s。要在读地图、放单位之前调用（守护目标血量、敌人血量、地形持续时间要用改过的值）。
## extra_ops：[[来源, op], ...]，房间修正、事件这类"世界规则"（14 §2.4），和遗物 op 同一种格式，在遗物之前应用
static func apply(s: GState, ids: Array, extra_ops := []) -> void:
	s.relics = ids.duplicate()
	if ids.is_empty() and extra_ops.is_empty(): return
	var rs: Dictionary = s.rs.duplicate(true)
	for pair in extra_ops:
		_op(s, rs, pair[1], str(pair[0]))
	for id in ids:
		for op in def(id).get("ops", []):
			_op(s, rs, op, id)
	rs["tprops"] = Rules._index_props(rs["terrain"])
	s.rs = rs

static func _op(s: GState, rs: Dictionary, op: Dictionary, id: String) -> void:
	match op["op"]:
		"set_param":
			s.params[op["key"]] = op["value"]
		"add_param":
			s.params[op["key"]] = int(s.params.get(op["key"], 0)) + int(op["value"])
		"set_rule":
			var keys: Array = str(op["path"]).split(".")
			var d: Dictionary = rs
			for k in keys.slice(0, -1):
				if not d.has(k): d[k] = {}
				d = d[k]
			var v = op["value"]
			d[keys[-1]] = v.duplicate(true) if (v is Array or v is Dictionary) else v
		"add_reaction":
			var row: Dictionary = op["row"].duplicate(true)
			if not row.has("relic"): row["relic"] = id
			var table: Array = rs[op["table"]]
			var at := int(op.get("at", -1))
			if at < 0 or at > table.size(): table.append(row)
			else: table.insert(at, row)
		"patch_reaction":
			for row in rs[op["table"]]:
				var hit := true
				for k in op["match"]:
					if row.get(k) != op["match"][k]: hit = false; break
				if hit:
					row.merge(op["set"].duplicate(true), true)
					row["relic"] = id
		"add_prop", "remove_prop":
			var tg: String = op["target"]
			var nm := tg.substr(tg.find(":") + 1)
			if tg.begins_with("terrain:"):
				var td: Dictionary = rs["terrain"].get(nm, {})
				var ps: Array = td.get("props", []).duplicate()
				if op["op"] == "add_prop" and not ps.has(op["prop"]): ps.append(op["prop"])
				if op["op"] == "remove_prop": ps.erase(op["prop"])
				td["props"] = ps
				rs["terrain"][nm] = td
			elif tg.begins_with("status:"):
				var sp: Dictionary = rs["status_props"].get(nm, {})
				if op["op"] == "add_prop": sp[op["prop"]] = true
				else: sp.erase(op["prop"])
				rs["status_props"][nm] = sp
		"faction_filter":
			var cur: Array = rs["filters"].get(op["rule"], [])
			for side in op["sides"]:
				if not cur.has(side): cur.append(side)
			rs["filters"][op["rule"]] = cur
		"patch_skill":
			var m: Dictionary = rs["skill_mods"].get(op["skill"], {})
			m[op["mod"]] = int(m.get(op["mod"], 0)) + int(op["value"])
			rs["skill_mods"][op["skill"]] = m
		"add_trigger":
			rs["triggers"].append({"on": op["on"], "do": op["do"], "relic": id})
		"run_param":
			pass   # 一局层面的参数（安稳度、遗物选项数……），RunState 读
		var x:
			push_error("未知的遗物 op：%s（%s）" % [x, id])

## 只看参数：一组遗物把 params 改成什么样（选人界面、HUD 搭界面这些还没有 GState 的地方用）
static func preview_params(ids: Array) -> Dictionary:
	var s := GState.new()
	apply(s, ids)
	return s.params

# ---------------------------------------------------------------- 触发器
## 开战时的触发器（雨夜、漏气的瓶子、碎镜子）。读完地图、放好单位之后、第一个我方回合之前调用。
static func battle_start(s: GState) -> Array:
	var r := Rules.new(s)
	for t in s.rs["triggers"]:
		if t["on"] != "battle_start": continue
		var d: Dictionary = t["do"]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([s.battle_seed, t["relic"]])
		r.relic_ev(t["relic"])
		if d.get("status", "") == "wet":
			for u in s.alive_units(d.get("side", "enemy")):
				if u.wet: continue
				u.wet = true
				r.status_ev(u, "wet")
		if d.has("convert"):
			# 冻住的水管：场上某些地形全部换成另一种
			for c in s.ground.keys():
				if s.g(c) in d["convert"].get("from", []): r.set_ground(c, str(d["convert"].get("to", "")), "遗物")
		if d.has("ground") and d.has("around"):
			# 种子袋（20 §4.3）：某只我方怪物周围 8 格的空地长出地形
			for h in s.alive_units("hero"):
				if h.kind != str(d["around"]): continue
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var c: Vector2i = h.pos + Vector2i(dx, dy)
						if (dx != 0 or dy != 0) and s.in_bounds(c) and not s.blocked(c) and s.g(c) == "": r.set_ground(c, d["ground"], "遗物")
		elif d.has("ground"):
			var cand := []
			for y in s.h:
				for x in s.w:
					var c := Vector2i(x, y)
					if s.blocked(c) or s.g(c) != "" or s.unit_at(c) != null or c in s.spawn_points: continue
					cand.append(c)
			for i in mini(int(d.get("count", 1)), cand.size()):
				var k := rng.randi_range(0, cand.size() - 1)
				r.set_ground(cand[k], d["ground"], "遗物")
				cand.remove_at(k)
		if d.has("bounty"):
			var es := s.alive_units("enemy")
			es.sort_custom(func(a, b): return a.uid < b.uid)
			if es.size():
				var e = es[rng.randi_range(0, es.size() - 1)]
				s.bounty_uid = e.uid
				s.bounty_gold = int(d["bounty"])
				r.ev.append({"t": "bounty", "uid": e.uid, "gold": s.bounty_gold})
	return r.ev

# ---------------------------------------------------------------- 抽取（13 §3.2）
## 遗物的元素集合
static func elems(id: String) -> Array:
	return def(id).get("element", [])

static func party_elems(party: Array) -> Array:
	var out := []
	for k in party:
		if UNIT_ELEM.has(k) and not out.has(UNIT_ELEM[k]): out.append(UNIT_ELEM[k])
	return out

## 能不能进这一次的候选：没拿过、满足前置、不和已有的互斥
## run：这一局（长夜奖励遗物看出发时的最高通关等级，32 §4）；不给用 RunState.current
static func eligible(id: String, owned: Array, party: Array, run: RunState = null) -> bool:
	if owned.has(id): return false
	if not Ascension.relic_open(id, run if run != null else RunState.current): return false
	if not Progression.relic_ok(id, run if run != null else RunState.current): return false     # 渐进解锁（34）
	var d := def(id)
	var req: Dictionary = d.get("requires", {})
	if req.has("unit") and not party.has(req["unit"]): return false
	if req.has("elements"):
		for el in req["elements"]:
			if not owned.any(func(o): return elems(o).has(el)): return false
	for o in owned:
		if d.get("excludes", []).has(o) or def(o).get("excludes", []).has(id): return false
	return true

## 档内权重：和队伍元素、已有遗物元素重合越多越重；展示过没拿的减半；主题格同元素加成
static func weight(id: String, run: RunState, party: Array, theme := "") -> float:
	var mine := party_elems(party)
	for o in run.relics:
		for el in elems(o):
			if not mine.has(el): mine.append(el)
	var overlap := 0
	for el in elems(id):
		if mine.has(el): overlap += 1
	var w := 1.0 + 0.4 * mini(3, overlap)
	if run.seen.has(id): w *= 0.5
	if theme != "" and elems(id).has(theme): w *= 1.5
	return w

static func _pick(rng: RandomNumberGenerator, ids: Array, ws: Array) -> String:
	var total := 0.0
	for w in ws: total += w
	if ids.is_empty() or total <= 0.0: return ""
	var x := rng.randf() * total
	for i in ids.size():
		x -= ws[i]
		if x < 0.0: return ids[i]
	return ids[-1]

## 掷稀有度。legend_bonus：传说保底加的百分点（从普通里扣）
static func roll_rarity(rng: RandomNumberGenerator, room: int, legend_bonus := 0) -> String:
	var row: Array = RARITY_ROLL[clampi(room, 1, RARITY_ROLL.size()) - 1].duplicate()
	row[2] += legend_bonus; row[0] = maxi(0, row[0] - legend_bonus)
	var x := rng.randi_range(1, row[0] + row[1] + row[2])
	if x <= row[0]: return "common"
	if x <= row[0] + row[1]: return "rare"
	return "legendary"

## 一次遗物提供（战后奖励 / 商店格）：返回遗物 id 列表，可能少于 slots（池子空了）。
## slots 里每一格是 "general"（掷稀有度）、"theme"（本房间元素加权）或 "special"（专属，没有就共鸣，再没有就当 general）。
## at_least_rare：噩梦战的"稀有或以上"（13 §3.1），掷出普通时改成稀有
## theme 格只从带 theme 元素的遗物里抽（商店的"房间主题"格，14 §5.2），抽空了当 general。
## rng：不给就用本局的"relic"流；商店这类要求无状态的传 RunSeed.rng(种子, 键)
static func offer(run: RunState, room: int, party: Array, slots: Array, theme := "", at_least_rare := false, rng: RandomNumberGenerator = null) -> Array:
	if rng == null: rng = run.next_rng("relic")
	var out := []
	var party_el := party_elems(party)
	for slot in slots:
		var pool := []
		if slot == "special":
			for rar in ["exclusive", "resonance"]:
				pool = all_ids().filter(func(id): return def(id)["rarity"] == rar and eligible(id, run.relics, party, run) and not out.has(id))
				if pool.size(): break
		if pool.is_empty():
			var bonus := 3 * maxi(0, run.no_legend - 2)
			var want := roll_rarity(rng, room, bonus)
			if at_least_rare and want == "common": want = "rare"
			var order := [want] + GENERAL.filter(func(x): return x != want and not (at_least_rare and x == "common"))
			if want == "legendary": order = ["legendary", "rare", "common"]
			if slot == "theme" and theme != "":
				for rar in order:
					pool = all_ids().filter(func(id): return def(id)["rarity"] == rar and elems(id).has(theme) \
						and eligible(id, run.relics, party, run) and not out.has(id))
					if pool.size(): break
			if pool.is_empty():
				for rar in order:
					pool = all_ids().filter(func(id): return def(id)["rarity"] == rar and eligible(id, run.relics, party, run) and not out.has(id) \
						and _elem_ok(id, out))
					if pool.size(): break
		pool.sort()
		var id := _pick(rng, pool, pool.map(func(x): return weight(x, run, party, theme if slot == "theme" else "")))
		if id != "": out.append(id)
	# 房间 1、2：至少 1 件和队伍元素无关（不过早锁死 build）
	if room <= 2 and out.size() >= 2 and out.all(func(id): return _related(id, party_el)):
		var pool := all_ids().filter(func(id): return def(id)["rarity"] in GENERAL and eligible(id, run.relics, party, run) \
			and not out.has(id) and not _related(id, party_el) and not (at_least_rare and def(id)["rarity"] == "common"))
		pool.sort()
		var id := _pick(rng, pool, pool.map(func(x): return weight(x, run, party)))
		if id != "": out[0] = id      # 第 1 格总是 general
	_glitch_slots(run, out, rng)
	for id in out: run.seen[id] = true
	run.no_legend = 0 if out.any(func(id): return def(id)["rarity"] == "legendary") else run.no_legend + 1
	return out

## 故障房（26 §6）：遗物三选一 / 商店的第一格换成故障遗物；故障房的 Boss 之后（下一个节点就出房间）三格都换
static func _glitch_slots(run: RunState, out: Array, rng: RandomNumberGenerator) -> void:
	if not Glitch.in_room(run) or out.is_empty(): return
	var pool := all_ids().filter(func(id): return def(id)["rarity"] == "glitch" and eligible(id, run.relics, run.team, run) and not out.has(id))
	pool.sort()
	var n := out.size() if Expedition.node_type(run) == "boss" else 1
	for i in mini(n, out.size()):
		if pool.is_empty(): return
		var id: String = pool[rng.randi_range(0, pool.size() - 1)]
		pool.erase(id)
		out[i] = id

static func _related(id: String, party_el: Array) -> bool:
	return elems(id).any(func(el): return party_el.has(el))

## 同一次提供：同一元素最多 2 件
static func _elem_ok(id: String, out: Array) -> bool:
	for el in elems(id):
		if out.filter(func(o): return elems(o).has(el)).size() >= 2: return false
	return true

## Boss 契约三选一
static func offer_contracts(run: RunState, n := 3) -> Array:
	var rng := run.next_rng("contract")
	var pool := all_ids().filter(func(id): return def(id)["rarity"] == "contract" and not run.relics.has(id))
	pool.sort()
	var out := []
	for i in n:
		var id := _pick(rng, pool, pool.map(func(x): return 0.5 if run.seen.has(x) else 1.0))
		if id == "": break
		out.append(id); pool.erase(id)
	for id in out: run.seen[id] = true
	return out
