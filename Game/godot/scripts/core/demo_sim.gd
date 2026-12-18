class_name DemoSim
extends RefCounted
## 技能演示 / 前后对比（12 §2.3 "5×5 演示"、13 §7 遗物悬停、策划案 39）。
## 在一个 5×5 的临时局面上跑规则层的真实结算（Rules.cast / dot_phase / scene_phase / start_player_turn），
## 记下每一步前后的快照，画面（SkillDemo）只负责把快照之间的变化播出来：演示结果 = 实战结果。
##
## 场景不手摆：把技能的可点格 × 几种目标摆法（普通敌人、受伤的队友、燃烧 / 中毒 / 潮湿的敌人、脚下有地形……）
## 都结算一遍，按"看得出变化"打分挑最好的；普通摆法优先，只有它什么都看不出来时才用带前提的摆法。
## 被动 / 遗物 / 技能强化：同一个场景结算两遍（不带 / 带），挑两边差别最大的场景。
## 搜场景比较慢（遗物要试几千个场景），所以离线烤好写进 data/demo_scenes.json（tests/demo_bake.tscn），
## 游戏里只按烤好的场景结算两遍；表里没有的（新加的内容）才现场搜，搜的范围小一些。
## 手摆的场景写在 data/skill_demos.json（键 "种类/技能名"，格式同 12 §4.2 的 demo 字段），有就不搜。
##
## 时间线（timeline）：{w, h, caster, steps: [{label, before, after, pick, targets, area, dir, ev}], sc}
## 快照（snap）：{units: [{uid, kind, side, pos, hp, max_hp, alive, burn, poison, wet, shield, chill, frozen, rooted, rage, bubbled}],
##               ground: {cell: 名}, gtime: {cell: 剩余轮数}, props: {cell: 名}, heart}

const W := 5
const H := 5
const CASTER := Vector2i(2, 4)
const UP := Vector2i(0, -1)
const DUMMY := "crawler"          # 白模敌人：普通近战、没有被动
const DUMMY_HP := 5               # 血多一点，前后对比时两边不会都直接打死
const ALLY := "tooth01"           # 白模队友（治疗、护盾类技能的目标）
## 目标的摆法：[名字, 罚分]。罚分让"普通敌人"优先，只有它看不出变化时才用后面的
const VARIANTS := [["enemy", 0.0], ["near", 0.5], ["ally", 0.6], ["none", 0.8], ["intent", 1.0], ["burn", 1.2], ["poison", 1.2], ["wet", 1.2], ["water", 1.6],
	["grass", 1.8], ["oil", 1.8], ["thorn", 2.0], ["fog", 2.0], ["poisonfog", 2.0], ["pair", 2.2], ["frozen", 2.4], ["cloud", 2.4], ["poison3", 2.4], ["ice", 2.4],
	["crack", 1.4], ["track", 1.4], ["decoy", 1.4], ["intent_pair", 1.6]]
const VARIANT_GROUND := {"water": "水洼", "grass": "高草", "oil": "油渍", "thorn": "荆棘", "fog": "雾", "poisonfog": "毒雾", "cloud": "乌云", "ice": "冰面",
	"crack": "裂地板", "track": "玩具轨道↑"}
## 被动、遗物找场景时让我方站上去、过一轮看看的地形
const STAND := ["火焰", "水洼", "毒池", "毒雾", "雾", "乌云", "冰面", "熔蜡", "荆棘", "高草", "低草", "油渍", "泥", "积雪", "电线"]
const HIT_ELEMS := ["火", "水", "毒", "电", "霜", "蜡", "草", "风"]
const DIRS := {"上": Vector2i(0, -1), "下": Vector2i(0, 1), "左": Vector2i(-1, 0), "右": Vector2i(1, 0)}

static var _cache := {}
static var _manual := {}
static var _baked := {}

static func clear_cache() -> void:
	_cache.clear()
	_baked.clear()

static func manual(kind: String, sname: String) -> Dictionary:
	if _manual.is_empty():
		_manual = {"_": true}
		var d = _load("res://data/skill_demos.json")
		if d is Dictionary: _manual.merge(d.get("demos", {}), true)
	return _manual.get(kind + "/" + sname, {})

static func _load(path: String):
	if not FileAccess.file_exists(path): return null
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text()) if f else null

## 烤好的场景：section = skills / passives / relics / ups；返回场景、null（烤过但没有演示）或 false（没烤过）
static func baked(section: String, key: String):
	if _baked.is_empty():
		_baked = {"_": true}
		var d = _load("res://data/demo_scenes.json")
		if d is Dictionary: _baked.merge(d, true)
	var sec: Dictionary = _baked.get(section, {})
	if not sec.has(key): return false
	return sec[key]

## 怪物的元素（遗物挑演示用的怪物）
static func hero_elem(kind: String) -> String:
	return str(UIKit.HERO_ELEM.get(kind, ""))

# ================================================================ 对外
## 一个主动技能 / 普攻的演示。sk 可以是改过的技能；ops = 世界规则 [[来源, op]]（技能强化的 patch_skill）
static func skill(kind: String, sk: Dictionary, loadout := [], relics := [], ops := []) -> Dictionary:
	if sk.is_empty() or sk.get("planned", false) or sk.get("kind") == "被动": return {}
	var key := "skill|%s|%s|%s|%s|%s" % [kind, sk.get("name", ""), ",".join(loadout), ",".join(relics), str(ops)]
	if _cache.has(key): return _cache[key]
	var base := {"kind": kind, "loadout": loadout, "relics": relics, "ops": ops, "skill": sk}
	var tl := {}
	var b = baked("skills", kind + "/" + str(sk.get("name", "")))
	if b is Dictionary:
		var sc := decode(b)
		sc.erase("skill")
		tl = run_scene(_with(base, sc))
	if tl.is_empty():
		tl = search_skill(kind, sk, loadout, relics, ops).get("tl", {})
	_cache[key] = tl
	return tl

## 被动：同一个场景，左边不带、右边带：{without, with, score}。没有能看出差别的场景就返回 {}
static func passive(kind: String, sid: String, loadout := []) -> Dictionary:
	var key := "passive|%s|%s|%s" % [kind, sid, ",".join(loadout)]
	if _cache.has(key): return _cache[key]
	var lr := passive_sides(kind, sid, loadout)
	var out := {}
	var b = baked("passives", kind + "/" + sid)
	if b is Dictionary:
		out = pair_of(_with(decode(b), {"kind": kind}), lr[0], lr[1])
	elif b is bool:      # 没烤过：现场搜（范围小）
		out = search_pair(_scenes_for_hero(kind, lr[1]["loadout"], true, false), lr[0], lr[1])
	_cache[key] = out
	return out

## 被动的左右两边改法（配装：不带 / 带）
static func passive_sides(kind: String, sid: String, loadout: Array) -> Array:
	var lo: Array = loadout if not loadout.is_empty() else Profile.slot_ids(kind)
	var without: Array = lo.filter(func(x): return x != sid)
	var with_it: Array = without + [sid]
	if without.is_empty(): without = ["_none"]     # 空配装 = 全部被动都生效：塞一个占位 id
	return [{"loadout": without}, {"loadout": with_it}]

## 遗物：同一个场景，左边不带、右边带。party = [{kind, loadout}]（这一局的队伍；空 = 4 只初始怪物）
static func relic(id: String, party := [], owned := []) -> Dictionary:
	var d := Relics.def(id)
	if d.is_empty() or relic_offline(id): return {}
	var key := "relic|%s|%s|%s" % [id, str(party), ",".join(owned)]
	if _cache.has(key): return _cache[key]
	var base: Array = owned.filter(func(x): return x != id)
	var lr := [{"relics": base}, {"relics": base + [id]}]
	var out := {}
	var b = baked("relics", id)
	if b is Dictionary:
		var sc := decode(b)
		# 烤的时候用的是哪只怪物写在场景里；队里有这只就用队里的配装
		for h in party:
			if h["kind"] == sc["kind"] and not h.get("loadout", []).is_empty(): sc["loadout"] = h["loadout"]
		out = pair_of(sc, lr[0], lr[1])
	elif b is bool:
		var scenes := []
		for h in relic_heroes(id, party).slice(0, 2): scenes.append_array(_scenes_for_hero(h["kind"], h["loadout"], false, false))
		out = search_pair(scenes, lr[0], lr[1])
	_cache[key] = out
	return out

## 只改一局层面参数的遗物（金钱、安稳度……）：战斗里看不出来，不演示
static func relic_offline(id: String) -> bool:
	for op in Relics.def(id).get("ops", []):
		if op.get("op") != "run_param": return false
	return true

## 技能强化 / 升级（24）：同一个场景，左边改之前、右边改之后。ops_* = [[来源, patch_skill op], ...]；bake_key = "boost" / "up"
static func skill_change(kind: String, sname: String, ops_before: Array, ops_after: Array, loadout := [], bake_key := "") -> Dictionary:
	var key := "change|%s|%s|%s|%s|%s" % [kind, sname, str(ops_before), str(ops_after), ",".join(loadout)]
	if _cache.has(key): return _cache[key]
	var sk: Dictionary = Data.skill(kind, sname, true)
	var out := {}
	if not sk.is_empty() and sk.get("kind") != "被动":
		var lr := [{"ops": ops_before}, {"ops": ops_after}]
		var b = baked("ups", "%s/%s/%s" % [kind, sname, bake_key]) if bake_key != "" else false
		if b is Dictionary:
			out = pair_of(_with(decode(b), {"kind": kind, "skill": sk, "loadout": loadout}), lr[0], lr[1])
		if out.is_empty() and typeof(b) != TYPE_NIL:
			out = search_pair(_cast_scenes(kind, sk, loadout, [], ops_after, 2, VARIANTS.slice(0, 8)), lr[0], lr[1])
		if out.is_empty():
			# 两边一样（只改了画面上看不出来的东西，比如出手后还能走）：两边各放一遍
			var tl := skill(kind, sk, loadout, [], ops_after)
			if not tl.is_empty(): out = {"without": skill(kind, sk, loadout, [], ops_before), "with": tl, "score": 0.0}
	_cache[key] = out
	return out

## 同一个场景按左右两种改法各跑一遍
static func pair_of(sc: Dictionary, left: Dictionary, right: Dictionary) -> Dictionary:
	var a := run_scene(_with(sc, left))
	var b := run_scene(_with(sc, right))
	if b.is_empty(): return {}
	if a.is_empty(): a = b     # 改之前放不了（比如射程变远才够得着）：左边先放空
	_flags(a, b)
	return {"without": a, "with": b, "score": diff(a, b)}

## 两边只差移动力 / 心力时，棋盘上要把这两个数写出来（平时不写，免得乱）
static func _flags(a: Dictionary, b: Dictionary) -> void:
	var sa: Array = a.get("steps", [])
	var sb: Array = b.get("steps", [])
	for i in mini(sa.size(), sb.size()):
		for key in ["before", "after"]:
			if int(sa[i][key]["heart"]) != int(sb[i][key]["heart"]): a["show_heart"] = true; b["show_heart"] = true
			var mv := {}
			for u in sa[i][key]["units"]: mv[u["uid"]] = int(u.get("move", 0))
			for u in sb[i][key]["units"]:
				if mv.has(u["uid"]) and mv[u["uid"]] != int(u.get("move", 0)): a["show_move"] = true; b["show_move"] = true

# ================================================================ 场景
## 场景（scene）：{kind, loadout, relics, ops, skill, variant, target, cell, dir, round, stand, bite, start, turn, hero_*, manual}
## round = 之后再过几轮（DoT + 场景回合）；start = 开战触发器；turn = 1 / 2：开始第几回合（看心力）
static func _with(sc: Dictionary, over: Dictionary) -> Dictionary:
	var o := sc.duplicate()
	o.merge(over, true)
	return o

static func _build(sc: Dictionary) -> Dictionary:
	var s := GState.new()
	s.w = W; s.h = H
	s.heart = 6
	s.battle_seed = 7
	Relics.apply(s, sc.get("relics", []), sc.get("ops", []))
	var hero := s.add_unit(str(sc["kind"]), "hero", CASTER)
	hero.loadout = sc.get("loadout", [])
	if sc.get("hero_burn", false): hero.burn = 2
	if sc.get("hero_poison", false): hero.poison = 2
	if sc.get("hero_wet", false): hero.wet = true
	if sc.get("die", false):
		# 我方只剩 1 血、旁边站着一个队友（倒下时生效的被动：传灯、替身……）
		hero.hp = 1
		s.add_unit(ALLY, "hero", CASTER + Vector2i(-1, 0))
	var stand: String = sc.get("stand", "")
	if stand != "": _ground(s, CASTER, stand)
	var man: Dictionary = sc.get("manual", {})
	if not man.is_empty(): _place_manual(s, man)
	else: _place_variant(s, str(sc.get("variant", "enemy")), sc.get("target", CASTER + UP))
	if sc.get("start", false): Relics.battle_start(s)
	return {"s": s, "hero": hero}

static func _ground(s: GState, c: Vector2i, gname: String) -> void:
	if Rules.terrain(gname).is_empty(): return
	s.ground[c] = gname
	if s.has_dur(gname): s.gtime[c] = s.dur(gname)

static func _enemy(s: GState, c: Vector2i):
	var e := s.add_unit(DUMMY, "enemy", c)
	e.max_hp = maxi(e.max_hp, DUMMY_HP + int(s.params.get("enemy_hp_bonus", 0)))
	e.hp = e.max_hp
	return e

static func _place_variant(s: GState, v: String, c: Vector2i) -> void:
	if v == "none" or c == CASTER or not s.in_bounds(c): return
	if v == "ally":
		var a := s.add_unit(ALLY, "hero", c)
		a.hp = maxi(1, a.max_hp - 2)
		return
	if VARIANT_GROUND.has(v): _ground(s, c, VARIANT_GROUND[v])
	if v == "decoy":
		# 场上已经有一个替身布偶（缝线布偶的爆棉），敌人挨着它
		var dk := s.add_unit("decoy", "target", c)
		dk.hp = 2; dk.max_hp = 2; dk.move = 0
		var c3: Vector2i = c + UP if s.in_bounds(c + UP) else c + Vector2i(1, 0)
		if s.in_bounds(c3) and s.is_free(c3): _enemy(s, c3)
		return
	var e = _enemy(s, c)
	match v:
		"burn": e.burn = 2
		"poison": e.poison = 2
		"poison3": e.poison = 3
		"wet": e.wet = true
		"frozen": e.frozen = 2
		"intent", "intent_pair":
			# 敌人已经宣告了攻击（朝我方咬一口）：恐惧这类改意图的技能要它；傀儡还要场上有别的敌人
			var bites: Array = Data.skills_of(DUMMY)
			var d := Rules.dominant(CASTER - c)
			if bites.size(): e.intent = {"skill": str(bites[0]["name"]), "dir": d, "offset": d}
			if v == "intent_pair":
				var c4: Vector2i = c + Vector2i(1, 0) if s.in_bounds(c + Vector2i(1, 0)) else c + Vector2i(-1, 0)
				if s.is_free(c4): _enemy(s, c4)
		"pair":
			var c2: Vector2i = c + UP
			if not s.in_bounds(c2) or not s.is_free(c2): c2 = c + Vector2i(1, 0)
			if s.in_bounds(c2) and s.is_free(c2): _enemy(s, c2)

## data/skill_demos.json 的手摆场景（12 §4.2 的 demo 字段）
static func _place_manual(s: GState, m: Dictionary) -> void:
	for g in m.get("ground", []):
		_ground(s, Vector2i(int(g["pos"][0]), int(g["pos"][1])), str(g["type"]))
	for u in m.get("units", []):
		var side := "enemy" if str(u.get("side", "敌")) in ["敌", "enemy"] else "hero"
		var at := Vector2i(int(u["pos"][0]), int(u["pos"][1]))
		var nu = _enemy(s, at) if side == "enemy" and not u.has("kind") else s.add_unit(str(u.get("kind", ALLY)), side, at)
		for k in ["burn", "poison", "frozen", "chill", "rooted", "shield", "hp"]:
			if u.has(k): nu.set(k, int(u[k]))
		if u.has("wet"): nu.wet = bool(u["wet"])

## 跑一个场景，返回时间线（技能不能放就返回 {}）
static func run_scene(sc: Dictionary) -> Dictionary:
	var b := _build(sc)
	var s: GState = b["s"]
	var hero = b["hero"]
	var steps := []
	if sc.get("start", false) and not s.rs["triggers"].is_empty():
		var b0 := _build(_with(sc, {"start": false}))
		var st0 := {"label": "开战", "before": snap(b0["s"]), "after": snap(s), "ev": []}
		if snap_diff(st0["before"], st0["after"]) > 0.0: steps.append(st0)
	var r := Rules.new(s)
	var t_no := int(sc.get("turn", 0))
	if t_no > 0:
		s.turn_no = t_no - 1
		var bt := snap(s)
		r.start_player_turn()
		steps.append({"label": "第 %d 回合开始" % t_no, "before": bt, "after": snap(s), "ev": []})
	var sk: Dictionary = sc.get("skill", {})
	if not sk.is_empty():
		sk = r.mod_skill(sk)
		if sk.get("cost") == "心力" and int(sk.get("costAmount", 0)) > s.heart: return {}
		var ts := r.targets(hero, sk)
		var pick := {}
		for t in ts:
			if t["cell"] == sc.get("cell") and (not sc.has("dir") or t["dir"] == sc["dir"]):
				pick = t; break
		if pick.is_empty(): return {}
		var before := snap(s)
		var area_cells := []
		for a in r.area(hero, sk, pick["cell"], pick["dir"]): area_cells.append(a["cell"])
		var ev := r.cast(hero, sk, pick["cell"], pick["dir"])
		steps.append({"label": str(sk.get("name", "")), "before": before, "after": snap(s), "pick": r.impact(hero, sk, pick["cell"]) if sk.get("type") == "射击" else pick["cell"],
			"targets": ts.map(func(t): return t["cell"]), "area": area_cells, "ev": _brief(ev), "dir": pick["dir"], "el": Data.elem_of(sk.get("tag", ""))})
	elif str(sc.get("hit", "")) != "":
		# 敌人的元素攻击打中我方（雪身、蜡身这类"挨了某种元素"的被动）
		var es3 := s.alive_units("enemy")
		if es3.is_empty(): return {}
		var el := str(sc["hit"])
		var before4 := snap(s)
		r.actor = es3[0]; r.ev = []
		r._area_attack(es3[0], {"name": el + "攻"}, [{"cell": hero.pos, "hits": [1], "el": el, "ground": "", "mv": Vector2i.ZERO, "dist": 1, "off": Vector2i.ZERO}], hero.pos)
		steps.append({"label": "挨了%s攻" % el, "before": before4, "after": snap(s), "pick": hero.pos, "area": [hero.pos], "ev": _brief(r.ev), "foe": es3[0].uid})
	elif sc.get("bite", false):
		# 敌人咬我方一口（被动、遗物看"挨打"的场景）
		var es := s.alive_units("enemy")
		var bites: Array = Data.skills_of(DUMMY)
		if es.is_empty() or bites.is_empty(): return {}
		var e = es[0]
		var before2 := snap(s)
		var ev2 := r.cast(e, bites[0], hero.pos, Rules.dominant(hero.pos - e.pos))
		steps.append({"label": "挨打", "before": before2, "after": snap(s), "pick": hero.pos, "area": [hero.pos], "ev": _brief(ev2), "foe": e.uid})
	if str(sc.get("variant", "")) in ["intent", "intent_pair"]:
		var acts := s.alive_units("enemy").filter(func(e): return not e.intent.is_empty())
		if acts.size():
			var before5 := snap(s)
			var ev5 := []
			var aim := []
			for e in acts:
				aim.append(e.pos + e.intent["offset"])
				ev5.append_array(r.execute_intent(e))
				e.intent = {}
			steps.append({"label": "敌人出手", "before": before5, "after": snap(s), "pick": aim[0], "area": aim, "ev": _brief(ev5), "foe": acts[0].uid})
	for i in int(sc.get("round", 0)):
		var before3 := snap(s)
		var ev3 := r.dot_phase()
		ev3.append_array(r.scene_phase())
		r.end_enemy_round()
		steps.append({"label": "过了一轮", "before": before3, "after": snap(s), "ev": _brief(ev3)})
	if steps.is_empty():
		var s0 := snap(s)
		steps.append({"label": "开战", "before": s0, "after": s0, "ev": []})
	return {"w": W, "h": H, "caster": hero.uid, "steps": steps, "sc": sc}

## 事件里画面要用的：反应 / 爆炸 / 被动、遗物提示的名字和格子，推拉的路线
static func _brief(ev: Array) -> Array:
	var out := []
	for e in ev:
		match str(e.get("t", "")):
			"explode": out.append({"t": "boom", "cell": e.get("cell", Vector2i.ZERO), "txt": "爆炸"})
			"heart":
				if e.has("kind"): out.append({"t": "react", "cell": e.get("cell", Vector2i(-99, -99)), "txt": str(e["kind"])})
			"passive": out.append({"t": "passive", "cell": e.get("cell", Vector2i(-99, -99)), "txt": str(e.get("name", ""))})
			"relic": out.append({"t": "relic", "cell": e.get("cell", Vector2i(-99, -99)), "txt": str(Relics.def(str(e.get("id", ""))).get("name", ""))})
			"lightning": out.append({"t": "zap", "cell": e.get("cell", Vector2i(-99, -99)), "txt": ""})
			"zap":
				for c in e.get("cells", []): out.append({"t": "zap", "cell": c, "txt": ""})
			"push", "jump", "teleport":
				if e.has("from") and e.has("to"): out.append({"t": "path", "uid": int(e.get("uid", -1)), "path": [e["from"], e["to"]]})
			"move":
				out.append({"t": "path", "uid": int(e.get("uid", -1)), "path": e.get("path", [])})
	return out

# ================================================================ 搜场景
## 技能能放的所有场景：每种摆法 × 每个能落子的格子（目标摆在命中点）。limit = 每种摆法最多几个格子（按偏好排）
static func _cast_scenes(kind: String, sk: Dictionary, loadout: Array, relics: Array, ops: Array, limit := 99, variants := VARIANTS) -> Array:
	var base := {"kind": kind, "loadout": loadout, "relics": relics, "ops": ops, "skill": sk}
	var out := []
	var man := manual(kind, str(sk.get("name", "")))
	if not man.is_empty():
		var t: Array = man.get("target", [2, 2])
		var sc0 := _with(base, {"manual": man, "cell": Vector2i(int(t[0]), int(t[1])), "_pen": -5.0})
		if DIRS.has(str(man.get("dir", ""))): sc0["dir"] = DIRS[str(man["dir"])]
		out.append(sc0)
	var cells := []
	for y in H:
		for x in W:
			if Vector2i(x, y) != CASTER: cells.append(Vector2i(x, y))
	for v in variants:
		var found := []
		for c in (cells if v[0] != "none" else [CASTER + UP]):
			var b := _build(_with(base, {"variant": v[0], "target": c}))
			var r := Rules.new(b["s"])
			var msk := r.mod_skill(sk)
			var mode: String = msk.get("target", {}).get("mode", "格子")
			var custom := Rules.fx_of(msk).has("target")     # 自己挑格子的技能（吸火、钻洞……）：点的格子不一定是目标站的格子
			for t in r.targets(b["hero"], msk):
				if mode in ["方向", "斜向"] and t["dir"] != UP and t["dir"] != Vector2i(-1, -1): continue
				if v[0] == "near":
					# 敌人站在落点旁边（跳到空格子、往空地上放东西的技能）
					var dd: Vector2i = t["cell"] - c
					if t["cell"] == c or maxi(absi(dd.x), absi(dd.y)) != 1: continue
				elif v[0] != "none" and not custom and _main_cell(r, b["hero"], msk, t) != c: continue
				found.append(_with(base, {"variant": v[0], "target": c, "cell": t["cell"], "dir": t["dir"], "_pen": float(v[1]) + _tie(t["cell"], t["dir"])}))
		found.sort_custom(func(a, b): return a["_pen"] < b["_pen"])
		out.append_array(found.slice(0, limit))
	return out

## 一个技能最好看的那一次施放：{sc, tl, score}
static func search_skill(kind: String, sk: Dictionary, loadout: Array, relics: Array, ops: Array) -> Dictionary:
	var best := {}
	var best_score := -INF
	var fallback := {}
	for sc in _cast_scenes(kind, sk, loadout, relics, ops):
		var tl := run_scene(sc)
		if tl.is_empty(): continue
		if fallback.is_empty() or float(sc["_pen"]) < float(fallback["sc"]["_pen"]): fallback = {"sc": sc, "tl": tl, "score": 0.0}
		var it := interest(tl)
		if it <= 0.0: continue
		# 普通摆法看得出东西（打中、上状态）就用它；带前提的摆法要多出很多才换（2 倍罚分）
		var score: float = minf(it, 4.0) - 2.0 * float(sc["_pen"]) + 0.01 * minf(it, 12.0)
		if score > best_score:
			best_score = score
			best = {"sc": sc, "tl": tl, "score": it}
	return best if not best.is_empty() else fallback

## 打分的小偏好：正上方、离得近（12 §2.3：目标格 = 离施法者最近的合法格；方向类朝上）
static func _tie(c: Vector2i, d: Vector2i) -> float:
	var off := c - CASTER
	return 0.05 * absf(off.x) + 0.03 * maxf(0.0, absf(off.y) - 2.0) + (0.0 if d == UP or d == Vector2i.ZERO else 0.1)

## 敌人摆在哪：射击 = 命中点；方向、自身类 = 范围里第一个有伤害的格（没有就第一格）；其他 = 点的那一格
static func _main_cell(r: Rules, u, sk: Dictionary, t: Dictionary) -> Vector2i:
	var mode: String = sk.get("target", {}).get("mode", "格子")
	if sk.get("type") == "射击": return r.impact(u, sk, t["cell"])
	if mode in ["方向", "斜向", "自身", "全场"]:
		var first := Vector2i(-99, -99)
		for a in r.area(u, sk, t["cell"], t["dir"]):
			if a["cell"] == CASTER: continue
			if first == Vector2i(-99, -99): first = a["cell"]
			if a["hits"].any(func(x): return int(x) > 0): return a["cell"]
		if first != Vector2i(-99, -99): return first
		return CASTER + UP
	return t["cell"]

## 被动 / 遗物候选场景：我方把技能都放一遍（每个技能几个格子 × 各种摆法，之后再过 0~2 轮）、挨一口、
## 站在各种地形上过一轮、开战、回合开始。wide = 离线烤的时候用（范围大很多）
static func _scenes_for_hero(kind: String, loadout: Array, all_pool: bool, wide: bool) -> Array:
	var out := []
	var lo: Array = loadout if not loadout.is_empty() else Profile.slot_ids(kind)
	var ids: Array = Profile.slot_ids(kind) if all_pool else lo
	var plain := {"kind": kind, "loadout": lo, "variant": "enemy", "target": CASTER + UP}
	out.append(_with(plain, {"start": true, "_pen": 0.3}))
	out.append(_with(plain, {"turn": 1, "_pen": 0.3}))
	out.append(_with(plain, {"turn": 2, "_pen": 0.3}))
	out.append(_with(plain, {"bite": true, "_pen": 0.5}))
	for sid in ids:
		var sk := Profile.skill_info(kind, sid)
		if sk.is_empty() or sk.get("planned", false) or sk.get("kind") == "被动": continue
		for sc in _cast_scenes(kind, sk, lo, [], [], 2 if wide else 1, VARIANTS if wide else VARIANTS.slice(0, 6)):
			out.append(sc)
			out.append(_with(sc, {"round": 1, "_pen": float(sc["_pen"]) + 0.6}))
			if wide: out.append(_with(sc, {"round": 2, "_pen": float(sc["_pen"]) + 1.0}))
	for v in ["hero_burn", "hero_poison", "hero_wet"]:
		out.append(_with(plain, {"bite": true, v: true, "_pen": 1.0}))
	out.append(_with(plain, {"bite": true, "die": true, "_pen": 0.8}))
	for el in HIT_ELEMS:
		out.append(_with(plain, {"hit": el, "_pen": 0.8}))
	for g in STAND:
		out.append(_with(plain, {"target": Vector2i(2, 2), "stand": g, "round": 1, "_pen": 1.0}))
		if wide: out.append(_with(plain, {"target": Vector2i(2, 2), "stand": g, "round": 2, "_pen": 1.4}))
	return out

## 一批场景，左右两种改法，挑差别最大的：{without, with, score}。enough = 差到这个分就不再往下试
static func search_pair(scenes: Array, left: Dictionary, right: Dictionary, enough := 5.0) -> Dictionary:
	var best := {}
	var best_score := 0.0
	for sc in scenes:
		var a := run_scene(_with(sc, left))
		if a.is_empty(): continue
		var b := run_scene(_with(sc, right))
		if b.is_empty(): continue
		var d := diff(a, b)
		if d <= 0.0: continue
		var score := minf(d, 10.0) - float(sc.get("_pen", 0.0))
		if best.is_empty() or score > best_score:
			best_score = score
			_flags(a, b)
			best = {"without": a, "with": b, "score": d}
			if score >= enough: break
	return best

## 遗物演示用哪几只：专属遗物 = 那一只；有元素的 = 同元素的怪物（队里的优先）；其他 = 队伍（没有队伍 = 4 只初始怪物）
static func relic_heroes(id: String, party := []) -> Array:
	var d := Relics.def(id)
	var heroes: Array = party.duplicate()
	if heroes.is_empty():
		for k in ["fire01", "water01", "poison01", "elec01"]: heroes.append({"kind": k, "loadout": []})
	var req := str(d.get("requires", {}).get("unit", ""))
	if req != "":
		for h in heroes:
			if h["kind"] == req: return [h]
		return [{"kind": req, "loadout": []}]
	var els: Array = d.get("element", [])
	var first := []
	var rest := []
	for h in heroes:
		if hero_elem(h["kind"]) in els: first.append(h)
		else: rest.append(h)
	if first.is_empty() and els.size():
		for k in Profile.DB.get("units", {}).keys():
			if hero_elem(k) in els: first.append({"kind": k, "loadout": []})
	return first + rest

# ================================================================ 场景存表（data/demo_scenes.json）
## 场景 → 能写进 JSON 的样子（技能只存名字；改法 loadout / relics / ops 不存，用的时候现给）
static func encode(sc: Dictionary) -> Dictionary:
	var o := {}
	for k in ["kind", "variant", "round", "stand", "bite", "start", "turn", "hero_burn", "hero_poison", "hero_wet", "die", "hit"]:
		if sc.has(k) and sc[k] != null and str(sc[k]) not in ["", "false", "0"]: o[k] = sc[k]
	if sc.has("skill"): o["skill"] = str(sc["skill"].get("name", ""))
	for k in ["target", "cell", "dir"]:
		if sc.has(k): o[k] = [sc[k].x, sc[k].y]
	if sc.has("manual"): o["manual"] = true
	return o

static func decode(o: Dictionary) -> Dictionary:
	var sc := {}
	for k in o:
		if k in ["target", "cell", "dir"]: sc[k] = Vector2i(int(o[k][0]), int(o[k][1]))
		elif k == "skill": sc["skill"] = Data.skill(str(o["kind"]), str(o["skill"]), true)
		elif k in ["round", "turn"]: sc[k] = int(o[k])
		else: sc[k] = o[k]
	if o.get("manual", false) and o.has("skill"): sc["manual"] = manual(str(o["kind"]), str(o["skill"]))
	return sc

# ================================================================ 快照和打分
static func snap(s: GState) -> Dictionary:
	var us := []
	for u in s.units:
		us.append({"uid": u.uid, "kind": u.kind, "side": u.side, "pos": u.pos, "hp": u.hp, "max_hp": u.max_hp, "alive": u.alive,
			"burn": u.burn, "poison": u.poison, "wet": u.wet, "shield": u.shield, "chill": u.chill, "frozen": u.frozen,
			"rooted": u.rooted, "rage": u.rage, "bubbled": u.bubbled, "move": u.move_range(),
			"aim": (u.pos + u.intent["offset"]) if u.alive and not u.intent.is_empty() and u.intent.has("offset") else null})
	return {"units": us, "ground": s.ground.duplicate(), "gtime": s.gtime.duplicate(), "props": s.props.duplicate(), "heart": s.heart}

const STATUS := ["burn", "poison", "shield", "chill", "frozen", "rooted", "rage"]

## 两个快照差多少（看得出来的变化越多分越高）
static func snap_diff(a: Dictionary, b: Dictionary) -> float:
	var score := 0.0
	var bu := {}
	for u in b["units"]: bu[u["uid"]] = u
	var au := {}
	for u in a["units"]:
		au[u["uid"]] = true
		var v = bu.get(u["uid"])
		if v == null: score += 3.0; continue
		if u["alive"] != v["alive"]: score += 4.0
		if not u["alive"] and not v["alive"]: continue
		score += 3.0 * absi(int(u["hp"]) - int(v["hp"]))
		score += 2.0 * absi(int(u["max_hp"]) - int(v["max_hp"]))
		if u["pos"] != v["pos"]: score += 2.0
		for k in STATUS:
			if int(u[k]) != int(v[k]): score += 1.0 + 0.3 * absi(int(u[k]) - int(v[k]))
		if u["wet"] != v["wet"]: score += 1.0
		if int(u.get("move", 0)) != int(v.get("move", 0)): score += 1.5
		if u.get("aim") != v.get("aim"): score += 2.0
	for u in b["units"]:
		if not au.has(u["uid"]): score += 3.0
	var cells := {}
	for c in a["ground"]: cells[c] = true
	for c in b["ground"]: cells[c] = true
	for c in cells:
		if a["ground"].get(c, "") != b["ground"].get(c, ""): score += 1.0
		elif int(a["gtime"].get(c, 0)) != int(b["gtime"].get(c, 0)): score += 0.4
	if a["props"].size() != b["props"].size(): score += 1.0
	score += 1.0 * absi(int(a["heart"]) - int(b["heart"]))
	return score

## 一条时间线里发生了多少事（技能演示挑场景用）
static func interest(tl: Dictionary) -> float:
	var n := 0.0
	for st in tl.get("steps", []):
		var bf: Dictionary = st["before"].duplicate()
		var af: Dictionary = st["after"].duplicate()
		bf["heart"] = 0; af["heart"] = 0      # 自己花的心力不算"看得出的效果"
		n += snap_diff(bf, af)
		n += 0.5 * st.get("ev", []).filter(func(e): return e["t"] in ["react", "boom", "passive", "relic"]).size()
	return n

## 两条时间线（同一个场景的两种改法）结果差多少：看每一步结束时的快照
static func diff(a: Dictionary, b: Dictionary) -> float:
	var sa: Array = a.get("steps", [])
	var sb: Array = b.get("steps", [])
	var n := 0.0
	for i in mini(sa.size(), sb.size()):
		n += snap_diff(sa[i]["after"], sb[i]["after"])
	if sa.size() and sb.size(): n += 0.5 * snap_diff(sa[0]["before"], sb[0]["before"])
	# 同样结果，但触发了被动 / 遗物提示（比如替你挡下的伤害）也算一点
	var ea := 0
	var eb := 0
	for st in sa: ea += st.get("ev", []).filter(func(e): return e["t"] in ["passive", "relic"]).size()
	for st in sb: eb += st.get("ev", []).filter(func(e): return e["t"] in ["passive", "relic"]).size()
	n += 0.5 * absi(ea - eb)
	n += 0.5 * absi(sa.size() - sb.size())
	return n
