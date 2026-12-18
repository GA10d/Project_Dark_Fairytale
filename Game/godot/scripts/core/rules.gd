class_name Rules
extends RefCounted
## 结算引擎：在 GState 上执行一个行动，产出事件列表（画面按事件播放演出）。
## 结算顺序：伤害 → 元素 → 推动（05、07）。数值和范围读技能配置（Data）。

## 规则数据读 res://data/rules.json（参数、地形、地面反应、单位反应）和 res://data/units.json（免疫、被动）。
## 字段说明见 文本/策划案/11_规则数据层.md 第 5 节。

const D4 := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const D8 := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
const DG := [Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
const RULES_PATH := "res://data/rules.json"
const UNITS_PATH := "res://data/units.json"

static var DB: Dictionary = _load_db()
static var TPROPS: Dictionary = _index_props(DB.get("terrain", {}))   # 地形名 -> {prop: true}
static var UDB: Dictionary = _load_json(UNITS_PATH).get("units", {})
## 精英词缀（15 §6）：units.json 的 affixes，字段和单位规则属性一样，生效时合并进 unit_rule
static var AFFIX: Dictionary = _load_json(UNITS_PATH).get("affixes", {})
## 默认规则表（没有遗物时每场都直接引用这一份；遗物改的是 Relics.apply 复制出来的副本）
static var BASE_RS: Dictionary = make_rs(DB)
## 目标物（14 §3.2.4）：玻璃球、蛛丝茧……
static var OBJ: Dictionary = _load_json("res://data/objects.json")
## 事件、房间给一场战斗加的全场规则（16 §2、§3）：params 的说明文字、灾害定义
static var MODS: Dictionary = _load_json("res://data/battle_mods.json")

static func hazard_def(id: String) -> Dictionary:
	return MODS.get("hazards", {}).get(id, {})

## 目标物的作用：guard（守护）/ destroy（摧毁）/ ""（不是目标物）
## 技能效果积木（P2，data/skill_fx.json）：按技能名查。没写的技能 = 默认选点 + [{op: attack}]
static var FX: Dictionary = _load_json("res://data/skill_fx.json").get("skills", {})
const DEFAULT_EFFECTS := [{"op": "attack"}]
## 技能强化 fx_n（24）：效果积木里这些数值字段 +n
const FX_N_KEYS := ["n", "poison", "rooted", "burn", "chill"]

static func fx_of(sk: Dictionary) -> Dictionary:
	return FX.get(sk.get("name", ""), {})

static func obj_role(u) -> String:
	if u == null or u.side != "target": return ""
	return str(OBJ.get(u.kind, {}).get("role", "guard"))

## 目标物吃不吃这个元素（D58：守护目标什么都不吃；蛛丝茧会被点燃）
static func obj_accepts(u, el: String) -> bool:
	return OBJ.get(u.kind, {}).get("accept", []).has(el)

## 规则表：GState.rs 的形状。terrain / 反应两张表来自 rules.json，其余是遗物用的扩展点（默认都是空）。
static func make_rs(db: Dictionary) -> Dictionary:
	return {
		"terrain": db.get("terrain", {}),
		"tprops": _index_props(db.get("terrain", {})),
		"ground_reactions": db.get("ground_reactions", []),
		"unit_reactions": db.get("unit_reactions", []),
		"explode": db.get("explode", {"to": ""}),   # 爆炸后格子变成什么
		"status_props": {},                         # 状态 -> {属性: true}，例如 poison -> conductor（金属味）
		"filters": {},                              # 规则名 -> 不受影响的阵营
		"skill_mods": {},                           # 技能名 -> {push_dist / extend / conductor_bonus: n}
		"triggers": [],                             # [{on, do, relic}]
	}

static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("读不到规则数据 " + path)
		return {}
	var v = JSON.parse_string(f.get_as_text())
	if typeof(v) != TYPE_DICTIONARY:
		push_error("规则数据 JSON 格式不对：" + path)
		return {}
	return _ints(v)

## JSON 的数字都是浮点；规则里全是整数，读进来统一转成 int，免得事件里出现 2.0
static func _ints(v):
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if v == floorf(v) else v
		TYPE_ARRAY:
			var a := []
			for x in v: a.append(_ints(x))
			return a
		TYPE_DICTIONARY:
			var d := {}
			for k in v: d[k] = _ints(v[k])
			return d
	return v

static func _load_db() -> Dictionary:
	var db := _load_json(RULES_PATH)
	db["terrain"] = _resolve_like(db.get("terrain", {}))
	return db

## 地形继承：{"like": "水流", "conveyor": [1, 0]} = 复制水流的定义，再盖上自己写的字段（方向变体用）
static func _resolve_like(terrain: Dictionary) -> Dictionary:
	var out := {}
	for gname in terrain:
		var d: Dictionary = terrain[gname]
		if d.has("like"):
			var base: Dictionary = terrain.get(d["like"], {}).duplicate(true)
			for k in d:
				if k != "like": base[k] = d[k]
			base["base"] = d["like"]
			d = base
		out[gname] = d
	return out

## 地形的显示名 / 种类名：方向变体（水流→）归到本体（水流）
static func base_name(gname: String) -> String:
	return str(terrain(gname).get("base", gname))

static func _index_props(terrain: Dictionary) -> Dictionary:
	var out := {}
	for gname in terrain:
		var pset := {}
		for pr in terrain[gname].get("props", []): pset[pr] = true
		out[gname] = pset
	return out

## 新开一局用的参数副本（GState.params；遗物以后在一局里改它）
static func new_params() -> Dictionary:
	return DB.get("params", {}).duplicate(true)

## 默认参数（没有 GState 的地方用，例如 HUD 搭界面）
static func param(key: String) -> int:
	return int(DB.get("params", {}).get(key, 0))

static func terrain(gname: String) -> Dictionary:
	return DB.get("terrain", {}).get(gname, {})

static func has_prop(gname: String, prop: String) -> bool:
	return TPROPS.has(gname) and TPROPS[gname].has(prop)

## 地形有没有某个场景回合效果（spread_fire / zap）
static func has_scene(gname: String, special: String) -> bool:
	return special in terrain(gname).get("scene", [])

static func duration_of(gname: String) -> int:
	return int(terrain(gname).get("duration", 0))

static func has_duration(gname: String) -> bool:
	return terrain(gname).has("duration")

## 一个单位实际生效的规则属性：天生的 + 带上的被动给的（units.json 的 skills 段）。
## u 可以是 GUnit，也可以是单位种类名（字符串 = 全部被动都带上）。按"种类 + 配装"缓存。
static var _rule_cache := {}
static func unit_rule(u) -> Dictionary:
	var kind: String = u if u is String else u.kind
	var lo: Array = [] if u is String else u.loadout
	var afx: String = "" if u is String else u.affix
	var key := kind + "|" + ",".join(lo) + "|" + afx
	if _rule_cache.has(key): return _rule_cache[key]
	var base: Dictionary = UDB.get(kind, {})
	var out := {}
	for k in base:
		if k != "skills": out[k] = base[k].duplicate() if base[k] is Array else base[k]
	var by_skill: Dictionary = base.get("skills", {})
	for sid in by_skill:
		var grp: Dictionary = by_skill[sid]
		if lo.is_empty():
			if grp.get("opt_in", false): continue   # 改规则的新被动：只有配装里明确带上才生效
		elif not lo.has(sid): continue
		for k in grp:
			if k == "opt_in": continue
			var arr: Array = out.get(k, [])
			for x in grp[k]:
				if not arr.has(x): arr.append(x)
			out[k] = arr
	if afx != "":
		var ad: Dictionary = AFFIX.get(afx, {})
		for k in ad:
			if k.begins_with("_") or k in ["name", "text", "icon"]: continue
			if ad[k] is Array:
				var arr: Array = out.get(k, [])
				for x in ad[k]:
					if not arr.has(x): arr.append(x)
				out[k] = arr
			else: out[k] = ad[k]
	_rule_cache[key] = out
	return out

static func unit_immune(u, dmg_kind: String) -> bool:
	return dmg_kind in unit_rule(u).get("immune", [])

static func unit_has_passive(u, passive: String) -> bool:
	return passive in unit_rule(u).get("passives", [])

static func unit_has_prop(u, prop: String) -> bool:
	return prop in unit_rule(u).get("props", [])

var s: GState
var ev: Array = []
var elec_hit := {}
var reacted := {}
var actor: GState.GUnit = null
var preview := false
var conducted := false     # 这次行动引发过导电（发条）
var scaled := {}           # 鳞粉：这次行动已经给过护盾的队友 uid
var skill_push := false    # 正在结算施法者技能本身的推拉（涟漪只认这个）
var rippling := false      # 涟漪：正在传的那一下，不再继续传
var pushed_any := false    # 这次施法的技能推动过单位（回旋）
var soft_push := false     # 顺风：这一推撞上东西不受伤
var conveying := false     # 正在被推送地形送（铁皮推不动，但能坐轨道）
var pop_depth := 0         # 破冰 / 破泡的连锁深度（冰棱打破相邻的冰）
var pop_seen := {}         # 这一串连锁里已经破过泡的敌人：连泡不再把它们困回去（防止两只敌人互相困、互相打破）

func _init(state: GState) -> void:
	s = state

## 这一局的参数（GState.params）
func prm(key: String) -> int:
	return int(s.params[key])

## 数据里的数值：整数直接用，字符串当成 params 的键
func num(v) -> int:
	if v is String: return prm(v)
	return int(v)

## 这一场的地形属性 / 场景效果（遗物可以改，所以规则代码里一律走这里，不走静态的 has_prop）
func gprop(gname: String, prop: String) -> bool:
	return s.gprop(gname, prop)

func gscene(gname: String, special: String) -> bool:
	return special in s.tdef(gname).get("scene", [])

## 遗物生效的提示事件（HUD 上对应的遗物图标闪一下）
func relic_ev(id: String, cell := Vector2i(-99, -99)) -> void:
	if id == "" or not (id in s.relics): return
	ev.append({"t": "relic", "id": id, "cell": cell})

## 遗物修改过的技能（涟漪、大浪、跳闸）。改过的副本带 _mod 标记，重复调用不会叠加。
func mod_skill(sk: Dictionary) -> Dictionary:
	if sk.is_empty() or sk.has("_mod"): return sk
	var mods: Dictionary = s.rs["skill_mods"].get(sk.get("name", ""), {})
	if mods.is_empty(): return sk
	var out := sk.duplicate(true)
	out["_mod"] = mods
	var cells: Array = out.get("area", {}).get("cells", [])
	if mods.has("push_dist"):
		for c in cells:
			if str(c.get("move", "")) != "": c["dist"] = int(c.get("dist", 1)) + int(mods["push_dist"])
	if mods.has("widen"):
		# 横向加宽（蜡笔：蜡墙两头各多 n 格）
		var wmax := 0
		for c in cells:
			if int(c["y"]) == 0: wmax = maxi(wmax, absi(int(c["x"])))
		for i in int(mods["widen"]):
			cells.append({"x": wmax + i + 1, "y": 0}); cells.append({"x": -(wmax + i + 1), "y": 0})
	if mods.has("square"):
		# 方块（玫瑰刺：荆棘丛变成 3×3）
		cells.clear()
		for y in range(-1, 2):
			for x in range(-1, 2): cells.append({"x": x, "y": y})
	if mods.has("cross") and cells.size() == 1:
		# 十字（泡泡枪：泡泡水落点四周也算）
		for d in D4: cells.append({"x": int(cells[0]["x"]) + d.x, "y": int(cells[0]["y"]) + d.y})
	if mods.has("extend") and cells.size() >= 2:
		# 冲锋类：普通格沿直线往前多 n 格，末尾的推动格跟着往外挪
		var plain := cells.filter(func(c): return str(c.get("move", "")) == "")
		var last: Dictionary = plain[-1]
		var step := Vector2i(int(last["x"]), int(last["y"])) - (Vector2i(int(plain[-2]["x"]), int(plain[-2]["y"])) if plain.size() > 1 else Vector2i.ZERO)
		var n := int(mods["extend"])
		var add := []
		for i in n:
			var p := Vector2i(int(last["x"]), int(last["y"])) + step * (i + 1)
			add.append({"x": p.x, "y": p.y})
		for c in cells:
			if str(c.get("move", "")) != "":
				c["x"] = int(c["x"]) + step.x * n; c["y"] = int(c["y"]) + step.y * n
		var idx := cells.find(last) + 1
		for i in add.size(): cells.insert(idx + i, add[i])
	# ---- 技能强化 / 升级（24，SkillUps）
	if mods.has("cross") and cells.size() == 1:
		# 落点变成十字：中心 + 上下左右
		var c0: Dictionary = cells[0]
		for d in D4:
			var nc := c0.duplicate()
			nc["x"] = int(c0["x"]) + d.x; nc["y"] = int(c0["y"]) + d.y
			cells.append(nc)
	if mods.has("broad"):
		# 直线变 3 格宽：每格左右各加一格（推动方向不变）
		for c in cells.duplicate():
			if int(c["x"]) != 0: continue
			for sx in [-1, 1]:
				var nc: Dictionary = c.duplicate()
				nc["x"] = sx
				cells.append(nc)
	if int(mods.get("dmg", 0)) != 0 or int(mods.get("hits", 0)) > 0:
		var hits: Array = Data.hits_of(out).duplicate()
		if int(mods.get("dmg", 0)) != 0 and hits.size() and int(hits[0]) > 0:
			hits[0] = maxi(1, int(hits[0]) + int(mods["dmg"]))
			out["damage"] = hits[0]
		for i in int(mods.get("hits", 0)): hits.append(0)
		out["hits"] = hits
	if int(mods.get("cost", 0)) > 0 and out.get("cost") == "心力":
		out["costAmount"] = maxi(0, int(out.get("costAmount", 0)) - int(mods["cost"]))
	if int(mods.get("range", 0)) > 0 and out.get("target", {}).get("mode", "格子") == "格子":
		var tc: Array = out["target"].get("cells", [])
		var seen := {}
		for p in tc: seen[Vector2i(int(p[0]), int(p[1]))] = true
		for r in int(mods["range"]):
			for v in seen.keys():
				var nv: Vector2i = v + Vector2i(signi(v.x), signi(v.y))
				if not seen.has(nv): seen[nv] = true; tc.append([nv.x, nv.y])
	return out

# ---------------------------------------------------------------- 几何
static func rot(v: Vector2i, d: Vector2i) -> Vector2i:
	if d == Vector2i(1, 0): return Vector2i(-v.y, v.x)
	if d == Vector2i(0, 1): return Vector2i(-v.x, -v.y)
	if d == Vector2i(-1, 0): return Vector2i(v.y, -v.x)
	return v

static func diag_base(d: Vector2i) -> Vector2i:
	# 斜向：范围按"朝右上"画，右上→上 右下→右 左下→下 左上→左
	match d:
		Vector2i(1, 1): return Vector2i(1, 0)
		Vector2i(-1, 1): return Vector2i(0, 1)
		Vector2i(-1, -1): return Vector2i(-1, 0)
	return Vector2i(0, -1)

static func dominant(v: Vector2i) -> Vector2i:
	if v == Vector2i.ZERO: return Vector2i(0, -1)
	if abs(v.x) >= abs(v.y): return Vector2i(sign(v.x), 0)
	return Vector2i(0, sign(v.y))

static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return abs(a.x - b.x) + abs(a.y - b.y)

static func move_vec(m: String, cx: int, cy: int, diag: bool) -> Vector2i:
	if diag:
		match m:
			"前": return Vector2i(1, -1)
			"后": return Vector2i(-1, 1)
			"左": return Vector2i(-1, -1)
			"右": return Vector2i(1, 1)
	match m:
		"前": return Vector2i(0, -1)
		"后": return Vector2i(0, 1)
		"左": return Vector2i(-1, 0)
		"右": return Vector2i(1, 0)
		"离中心": return Vector2i(sign(cx), sign(cy))
		"向中心": return Vector2i(-sign(cx), -sign(cy))
	return Vector2i.ZERO

# ---------------------------------------------------------------- 地面与状态
func hidden(u) -> bool:
	return gprop(s.g(u.pos), "hide")

func blind(u) -> bool:
	return gprop(s.g(u.pos), "blind") and not skirted(u)

## 场上带着某个被动、还没倒地的我方单位（12 第 3.7 节的被动都是"它在场时生效"）
func holder(passive: String):
	for u in s.units:
		if u.alive and u.side == "hero" and unit_has_passive(u, passive): return u
	return null

## 被动提示事件（画面上飘字）
func passive_ev(name: String, uid: int, cell: Vector2i) -> void:
	ev.append({"t": "passive", "name": name, "uid": uid, "cell": cell})

## 裙下：带裙下的单位自己和它周围 8 格的队友，在雾里不致盲
func skirted(u) -> bool:
	if u.side != "hero": return false
	for p in s.units:
		if p.alive and p.side == "hero" and unit_has_passive(p, "skirt") and maxi(abs(p.pos.x - u.pos.x), abs(p.pos.y - u.pos.y)) <= 1:
			return true
	return false

## 裙下：队友（不含带裙下的那只）站进致盲地面时不吃那块地面的中毒
func _skirt_rows(u, gname: String, rows: Array) -> Array:
	if rows.is_empty() or not gprop(gname, "blind") or unit_has_passive(u, "skirt") or not skirted(u): return rows
	var out := []
	for r in rows:
		if r.get("apply", "") == "毒" or r.get("special", "") == "add_poison": continue
		if r.has("else"):
			r = r.duplicate()
			r["else"] = _skirt_rows(u, gname, r["else"])
		out.append(r)
	return out

## dur > 0：这次生成的持续时间（熔蜡被点燃 = 长燃 4 轮），不写用地形默认值
func set_ground(c: Vector2i, gname: String, why := "", dur := 0) -> void:
	if s.solid(c): return
	var old := s.g(c)
	# 阻挡地形（蜡块）不会长在单位身上：有人站着时改成 occupied_to（熔蜡凝固不了，保持熔蜡）
	if gname != "" and s.gprop(gname, "block") and s.unit_at(c) != null:
		var encase: Array = s.tdef(gname).get("encase", [])    # 熔蜡凝固时把站着的单位封住（定身）
		gname = str(s.tdef(gname).get("occupied_to", old))
		for u in s.units_at(c):
			if u.side != "target": run_fx(u, encase, c)
	# 油渍（17 §2）：点着以后烧得更久（burn_dur），不管是被火攻点着、蔓延过来还是燃烧的单位走进来
	if gname != "" and old != "" and s.tdef(old).has("burn_dur") and gscene(gname, "spread_fire"):
		dur = maxi(dur if dur > 0 else s.dur(gname), int(s.tdef(old)["burn_dur"]))
	if old == "荆棘" and gname != "" and gscene(gname, "spread_fire") and holder("thorn_crown") != null:
		dur = (dur if dur > 0 else s.dur(gname)) + 1     # 荆冠（20 §4.3）：荆棘烧起来多烧 1 轮
		passive_ev("荆冠", holder("thorn_crown").uid, c)
	if gname == "低草" and why == "播种" and prm("wild_seed") > 0:
		gname = "高草"      # 野花种：草攻打中空地直接长高草
		relic_ev("r_wildflower", c)
	if gname == "熔蜡" and prm("wax_melt_bonus") > 0:
		dur = (dur if dur > 0 else s.dur(gname)) + prm("wax_melt_bonus")     # 蜡笔盒：熔蜡多 1 轮
	if old == gname:
		if s.has_dur(gname): s.gtime[c] = dur if dur > 0 else s.dur(gname)
		return
	if gname == "":
		s.ground.erase(c); s.gtime.erase(c)
	else:
		s.ground[c] = gname
		if s.has_dur(gname) or dur > 0: s.gtime[c] = dur if dur > 0 else s.dur(gname)
		else: s.gtime.erase(c)
	ev.append({"t": "ground", "cell": c, "from": old, "to": gname, "why": why})

func react(kind: String, cell := Vector2i(-99, -99)) -> void:
	if actor == null or actor.side != "hero": return
	if reacted.has(kind): return
	reacted[kind] = true
	if s.heart_gain < prm("heart_gain_per_turn") and s.heart < prm("heart_cap"):
		s.heart += 1; s.heart_gain += 1
		ev.append({"t": "heart", "value": s.heart, "gain": 1, "cell": cell, "kind": kind})

func status_ev(u, what: String) -> void:
	var e := {"t": "status", "uid": u.uid, "what": what, "burn": u.burn, "poison": u.poison, "wet": u.wet, "shield": u.shield, "rage": u.rage}
	# 霜、蜡的状态只在有的时候写进事件（没有霜、蜡的对局事件逐字不变，方便核对指纹）
	if u.chill > 0 or u.frozen > 0 or u.rooted > 0 or what in ["warm", "thaw", "unroot"]:
		e["chill"] = u.chill; e["frozen"] = u.frozen; e["rooted"] = u.rooted
		if u.bubbled: e["bubbled"] = true     # 困泡：画面画泡泡不画冰
	ev.append(e)

# ---------------------------------------------------------------- 伤害
func immune(u, kind: String) -> bool:
	return unit_immune(u, kind)

## 通用属性遗物（13 §6.9）：我方攻击直接打中敌人时多打的伤害。src = 出手的单位；只算这一下本来就有伤害的
## 木剑：一律 +1；起床气：每场第 1 回合 +1；锡兵：打精英、首领 +1
func atk_bonus(src, t, base: int) -> int:
	if src == null or t == null or base <= 0 or src.side != "hero" or t.side != "enemy": return 0
	var b := 0
	if prm("hero_dmg_bonus") > 0:
		b += prm("hero_dmg_bonus"); relic_ev("r_wooden_sword", t.pos); relic_ev("r_gl_overflow", t.pos)
	if prm("first_turn_dmg") > 0 and s.turn_no == 1 and s.phase == "player":
		b += prm("first_turn_dmg"); relic_ev("r_grumpy", t.pos)
	if prm("big_foe_dmg") > 0 and (t.elite or t.boss):
		b += prm("big_foe_dmg"); relic_ev("r_tin_soldier", t.pos); relic_ev("r_first_light", t.pos)
	if prm("seal_dmg") > 0 and t.rooted > 0:
		b += prm("seal_dmg"); relic_ev("r_wax_seal", t.pos)     # 火漆印章：打定身的敌人 +1
	b += src.dmg_up      # 恋人同时上场、请战"憋着一口气"（21）
	if unit_has_passive(src, "tooth_collect") and prm("teeth") >= 2:
		b += prm("teeth") / 2      # 收牙（20 §4.7）：每 2 颗牙 +1
	return b

func damage(u, amount: int, kind: String) -> void:
	if u == null or not u.alive or amount <= 0: return
	if obj_role(u) == "device": return      # 客厅的电器（电视、落地扇）：打不坏，电从它身上过
	if actor != null and actor.side == "hero" and u.side == "enemy": u.grudge = actor.uid     # 记仇（38 §4）
	# 仇人（21）：记下这回合谁打过这个敌人
	if not s.rivals.is_empty() and actor != null and actor.side == "hero" and s.phase == "player" and u.side == "enemy":
		var who: Array = s.hit_turn.get(u.uid, [])
		if not who.has(actor.kind): who.append(actor.kind)
		s.hit_turn[u.uid] = who
	if kind == "撞击":
		if u.side == "hero" and prm("hero_bump_guard") > 0:
			amount -= prm("hero_bump_guard"); relic_ev("r_kneepads", u.pos)     # 护膝：我方受撞击 −1
			if amount <= 0: return
		elif u.side == "enemy" and prm("foe_bump_dmg") > 0:
			amount += prm("foe_bump_dmg"); relic_ev("r_bumper", u.pos)          # 保险杠：敌人受撞击 +1
	if u.shifting or immune(u, kind):     # 换阶段中（18 §6）：这次行动剩下的伤害都免疫
		ev.append({"t": "immune", "uid": u.uid, "kind": kind})
		return
	var ho: Array = unit_rule(u).get("hurt_only", [])
	if ho.size() and not kind in ho:
		# 屋顶上的黑猫（22 §3）：打不疼它，只有撞上东西、掉下屋檐才受伤
		ev.append({"t": "immune", "uid": u.uid, "kind": kind, "why": "fur", "cell": u.pos})
		return
	if u.side == "hero" and s.turn_no >= 1 and s.turn_no <= prm("god_turns"):
		# 上帝模式（26 §6）：每场前几轮我方不受伤害
		relic_ev("r_gl_god", u.pos)
		ev.append({"t": "immune", "uid": u.uid, "kind": kind, "why": "god", "cell": u.pos})
		return
	var why := guard_why(u)
	if why != "":
		# 机制 Boss（19 §3）：有护符 / 太暗了 / 站在草上 —— 这一下打不动
		ev.append({"t": "immune", "uid": u.uid, "kind": kind, "why": why, "cell": u.pos})
		return
	if u.frozen > 0:
		# 冻结：这一下被冰挡掉，解冻（R5 §3.1）；困泡的泡泡同样挡一下再破
		u.frozen = 0
		ev.append({"t": "thaw", "uid": u.uid, "cell": u.pos, "kind": kind})
		status_ev(u, "thaw")
		_break_ice(u)
		return
	if unit_has_passive(u, "tin_body") and u.tin < 1 + prm("tin_bonus") and not kind in ["燃烧", "中毒"]:
		# 铁皮（20 §4.5）：每轮第一次受到的伤害 −1（旧铁皮：前两次）
		u.tin += 1
		amount -= 1
		passive_ev("铁皮", u.uid, u.pos)
		if u.tin > 1: relic_ev("r_old_tin", u.pos)
		if amount <= 0:
			ev.append({"t": "immune", "uid": u.uid, "kind": kind})
			return
	if u.rooted > 0 and kind == "爆炸":
		u.rooted = 0; status_ev(u, "unroot")
	var a := amount
	if kind == "火" and unit_has_passive(u, "snow_body") and prm("snow_scarf") <= 0:
		a += 1      # 雪身（20 §4.1）：火攻打中冰柜雪人多 1 点（旧围巾去掉这个代价）
	if u.side == "hero" and prm("grass_armor") > 0 and s.g(u.pos) == "高草" and not kind in ["燃烧", "中毒"]:
		a = maxi(0, a - prm("grass_armor"))     # 压花：站在高草里受伤 −1（燃烧、中毒不算）
		relic_ev("r_pressed_flower", u.pos)
		if a <= 0:
			ev.append({"t": "immune", "uid": u.uid, "kind": kind})
			return
	if kind == "爆炸" and unit_has_passive(u, "cotton"):
		a -= 1      # 棉花（20 §4.8）：爆炸 −1
		passive_ev("棉花", u.uid, u.pos)
	if actor != null and actor.side == "enemy" and actor.rooted > 0 and s.phase == "enemy" and prm("rooted_weak") > 0 and u.side != "enemy":
		a -= prm("rooted_weak")     # 蜡耳塞：定身的敌人宣告的攻击 −1
		relic_ev("r_wax_earplug", u.pos)
	if a <= 0:
		ev.append({"t": "immune", "uid": u.uid, "kind": kind})
		return
	if s.thread.has(u.uid) and a >= 2:
		var dl = s.unit(int(s.thread[u.uid]))
		if dl != null and dl.alive and dl != u:
			var half := a / 2      # 线连（20 §4.8）：一半（向下取整）转给缝线布偶
			a -= half
			passive_ev("线连", dl.uid, u.pos)
			damage(dl, half, "线连")
	var absorbed := mini(u.shield, a)
	u.shield -= absorbed; a -= absorbed
	if kind == "燃烧" and a > 0:
		u.max_hp = maxi(0, u.max_hp - a)   # 燃烧烧掉的是血量上限
	u.hp -= a
	if u.hp > u.max_hp: u.hp = u.max_hp
	if u.side == "hero" and a > 0: s.bump("hero_dmg", a)
	var gate: int = u.next_gate()
	if gate > 0 and u.hp <= gate:
		# 多阶段 Boss 的血量关卡（18 §6）：卡在关卡上，多出来的伤害作废；换阶段在这次行动结算完以后（Flow.resolve_phases）
		u.hp = mini(gate, maxi(1, u.max_hp))
		u.phase += 1
		u.shifting = true
		s.phase_queue.append(u.uid)
	ev.append({"t": "damage", "uid": u.uid, "amount": amount, "absorbed": absorbed, "kind": kind, "hp": u.hp, "max_hp": u.max_hp, "shield": u.shield})
	if u.shifting: ev.append({"t": "phase_gate", "uid": u.uid, "cell": u.pos, "phase": u.phase})
	if u.hp <= 0 and u.side == "hero" and u.kind == "doll01" and prm("doll_revive") > 0:
		var dc: Array = s.units.filter(func(o): return o.alive and o.kind == "decoy")
		if dc.size():
			# 补丁（20 §4.8）：换到一个替身的位置，1 血站起来，那个替身消失
			s.params["doll_revive"] = prm("doll_revive") - 1
			var d0 = dc[0]
			var to: Vector2i = d0.pos
			d0.alive = false; d0.hp = 0
			ev.append({"t": "death", "uid": d0.uid, "kind": d0.kind, "side": d0.side, "cell": to})
			ev.append({"t": "jump", "uid": u.uid, "from": u.pos, "to": to})
			u.pos = to
			u.max_hp = maxi(1, u.max_hp); u.hp = 1
			ev.append({"t": "heal", "uid": u.uid, "amount": 1, "hp": u.hp, "max_hp": u.max_hp, "cell": u.pos})
			relic_ev("r_patch", to)
			return
	if u.hp <= 0 and u.side == "hero" and prm("revive") > 0:
		# 旧玩偶熊：每场一次，我方第一个被打倒的单位留 1 血
		s.params["revive"] = prm("revive") - 1
		u.max_hp = maxi(1, u.max_hp); u.hp = 1
		ev.append({"t": "heal", "uid": u.uid, "amount": 1, "hp": u.hp, "max_hp": u.max_hp, "cell": u.pos})
		relic_ev("r_old_teddy", u.pos)
		relic_ev("r_old_quilt", u.pos)
		relic_ev("r_gl_undo", u.pos)
		return
	if u.hp <= 0: kill(u)

## 机制 Boss 这一下为什么打不动（19 §3，units.json）："" = 打得动
## warded_by：这些种类的单位（敌人或目标物）还有活着的 → "ward"；lit_only：没被照亮 → "dark"；immune_on：脚下是这些地形 → "ground"
func guard_why(u) -> String:
	var ur := unit_rule(u)
	var wb: Array = ur.get("warded_by", [])
	if wb.size() and wards_of(u).size() > 0: return "ward"
	if ur.get("lit_only", false) and not lit(u): return "dark"
	if ur.get("dark_only", false) and lit(u): return "lit"      # 路灯下等车的人（22 §4）：站在灯底下打不动
	var io: Array = ur.get("immune_on", [])
	if io.size() and s.g(u.pos) in io: return "ground"
	return ""

## 还活着的护符单位（按 uid）
func wards_of(u) -> Array:
	var wb: Array = unit_rule(u).get("warded_by", [])
	return s.units.filter(func(o): return o.alive and o != u and o.kind in wb)

## 被照亮（窗帘后的影子，19 §2）：自己在燃烧，或者周围 8 格（含脚下）有火、有燃烧的单位、有提灯的单位（天蛾人、点灯者）
func lit(u) -> bool:
	if u.burn > 0: return true
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var c: Vector2i = u.pos + Vector2i(dx, dy)
			if not s.in_bounds(c): continue
			if gscene(s.g(c), "spread_fire"): return true
			var o = s.unit_at(c)
			if o != null and o != u and (o.burn > 0 or _lamp(o)): return true
	return false

## 提着灯：天蛾人、点灯者、歪脖子路灯；手电筒（遗物）让我方都提灯；停电通知（遗物）让敌方的灯都不亮
func _lamp(o) -> bool:
	if o.side == "hero" and prm("hero_lantern") > 0: return true
	if o.side == "enemy" and prm("foe_lamp_off") > 0: return false
	return unit_has_prop(o, "lantern")

func heal(u, amount: int) -> void:
	var before = u.hp
	u.hp = mini(u.max_hp, u.hp + amount)
	if u.hp != before: ev.append({"t": "heal", "uid": u.uid, "amount": u.hp - before, "hp": u.hp})

func kill(u) -> void:
	if not u.alive: return
	u.alive = false; u.hp = 0
	var xp := {}      # 这次击杀给谁经验（画面上在怪物身上弹 +经验）：by = 亲手击杀的怪物；env = 环境击杀，上场的都有
	if u.side == "enemy":
		s.bump("hand_kills" if s.phase == "player" else "env_kills")
		if s.phase != "player": xp = {"xp_env": true}
		if s.phase != "player" and prm("env_gold") > 0:
			s.gold += prm("env_gold"); relic_ev("r_coin_jar", u.pos)     # 零钱罐：环境击杀（车、坑、火、爆炸……）+金
		if s.phase == "player" and actor != null and actor.side == "hero":
			s.kills_by[actor.kind] = int(s.kills_by.get(actor.kind, 0)) + 1     # 经验：亲手击杀记在出手的怪物上（14 §5.5）
			xp = {"xp_by": actor.kind}
			if unit_has_passive(actor, "tooth_collect"):
				s.params["teeth"] = prm("teeth") + 1      # 收牙（20 §4.7）
				passive_ev("收牙", actor.uid, u.pos)
			if unit_has_passive(actor, "tooth_coin"):
				var g := 5 + prm("coin_bonus")         # 硬币（20 §4.7；金牙 +5）
				s.gold += g
				ev.append({"t": "gold", "value": g, "cell": u.pos})
				passive_ev("硬币", actor.uid, u.pos)
				if prm("coin_bonus") > 0: relic_ev("r_gold_tooth", u.pos)
		if u.burn > 0: s.bump("burning_kills")
	elif u.side == "hero":
		s.bump("hero_downs")
		if s.phase == "player": s.bump("hero_downs_self")     # 我方回合倒下的（多半是自己人的连锁、爆炸误伤），调难度时分开看
	var de := {"t": "death", "uid": u.uid, "kind": u.kind, "side": u.side, "cell": u.pos}
	de.merge(xp)
	ev.append(de)
	# 死亡效果（units.json / 词缀的 on_death，15 §6）：毒囊死后原地变毒池
	var od: Dictionary = unit_rule(u).get("on_death", {})
	if od.has("ground") and not s.solid(u.pos): set_ground(u.pos, str(od["ground"]), "死亡")
	if od.has("split") and u.side == "enemy": _split(u, od["split"])
	if u.burn > 0 and unit_rule(u).get("kindling", {}).get("on_death", false): kindle(u)   # 草身：烧着死掉，原地剩一堆火
	if u.side == "enemy" and u.burn > 0: _pass_lamp(u)
	if u.side == "hero" and u.kind == "wax01" and prm("wax_tears") > 0: _wax_tears(u)
	if u.kind == "decoy" and holder("stuffing") != null and s.g(u.pos) == "" and not s.solid(u.pos):
		set_ground(u.pos, "低草", "棉絮")     # 填充物（20 §4.8）：替身倒下留一片低草
	if unit_has_passive(u, "foam_body") and s.g(u.pos) == "" and not s.solid(u.pos):
		set_ground(u.pos, "泡沫", "泡身")      # 泡身（20 §4.6）：倒下时原地留一片泡沫
	if u.uid == s.bounty_uid and s.bounty_gold > 0:
		# 碎镜子：击杀被标记的敌人得金钱
		s.gold += s.bounty_gold
		ev.append({"t": "gold", "value": s.bounty_gold, "cell": u.pos})
		relic_ev("r_broken_mirror", u.pos)
		s.bounty_uid = -1

## 蜡泪瓶（20 §4.2）：烛泪倒下时全场熔蜡凝成蜡块（有人站着的不凝），相邻的敌人定身 2 轮
func _wax_tears(u) -> void:
	relic_ev("r_tear_bottle", u.pos)
	for c in s.ground.keys():
		if s.g(c) == "熔蜡" and s.unit_at(c) == null: set_ground(c, "蜡块", "凝固")
	for d in D4 + DG:
		var e = s.unit_at(u.pos + d)
		if e and e.alive and e.side == "enemy" and not "蜡" in unit_rule(e).get("reaction_immune", []):
			e.rooted = maxi(e.rooted, 2); status_ev(e, "rooted")

## 冰棱（20 §4.1）：冻结的敌人破冰，相邻的其他敌人各受 1 点
func _shards(u) -> void:
	if u.side != "enemy": return
	var h = holder("shards")
	if h == null: return
	passive_ev("冰棱", h.uid, u.pos)
	for d in D4 + DG:
		var e = s.unit_at(u.pos + d)
		if e and e.alive and e.side == "enemy": damage(e, 1, "霜")

## 冰封（20 §4.1）：敌人被冻结时脚下变冰面（坑洞、障碍、液体上不变）
func _frost_floor(u) -> void:
	if u.side != "enemy": return
	var h = holder("frost_floor")
	if h == null: return
	var g := s.g(u.pos)
	if g == "冰面" or gprop(g, "fall") or gprop(g, "block") or gprop(g, "liquid") or s.solid(u.pos): return
	set_ground(u.pos, "冰面", "冰封")
	passive_ev("冰封", h.uid, u.pos)

## 分裂（泡泡浴的大泡泡，19 §2）：死后在原地和四周的空地放 n 只 kind，继承首领 / 精英标记
func _split(u, sp: Dictionary) -> void:
	var n := int(sp.get("n", 2))
	var cells := [u.pos]
	for d in D4 + DG: cells.append(u.pos + d)
	for c in cells:
		if n <= 0: break
		if not s.in_bounds(c) or s.blocked(c) or s.unit_at(c) != null or gprop(s.g(c), "fall"): continue
		var k := Flow.place_enemy(s, str(sp.get("kind", "crawler")), c, {"boss": u.boss, "elite": u.elite})
		ev.append({"t": "summon", "uid": k.uid, "cell": c, "kind": k.kind, "from": u.uid, "why": "split"})
		enter(k, c)
		n -= 1

## 传灯：燃烧的敌人死了，层数全部转给相邻的一个敌人（层数最少 → 离天蛾人最近 → 北东南西）
func _pass_lamp(dead) -> void:
	var f = holder("pass_lamp")
	if f == null: return
	var best = null
	var best_key := []
	for i in D4.size():
		var o = s.unit_at(dead.pos + D4[i])
		if o == null or o == dead or o.side != "enemy" or "火" in unit_rule(o).get("reaction_immune", []): continue
		var key := [o.burn, manhattan(o.pos, f.pos), i]
		if best == null or key < best_key: best = o; best_key = key
	var x: int = dead.burn
	dead.burn = 0
	if best == null: return
	best.burn += x
	passive_ev("传灯", f.uid, best.pos)
	ev.append({"t": "lob", "from": dead.pos, "to": best.pos, "uid": f.uid})
	status_ev(best, "burn")

# ---------------------------------------------------------------- 效果行（单位反应、地形进入/离开/站立共用）
## 条件：when = burning / wet / dry；passive = 单位被动名
func _fx_match(u, row: Dictionary) -> bool:
	match row.get("when", ""):
		"burning": if u.burn <= 0: return false
		"wet": if not u.wet: return false
		"dry": if u.wet: return false
		"poisoned": if u.poison <= 0: return false
		"chilled": if u.chill <= 0: return false
		"frozen": if u.frozen <= 0: return false
		"rooted": if u.rooted <= 0: return false
	if row.has("passive") and not unit_has_passive(u, row["passive"]): return false
	return true

## 执行一行效果。顺序固定：event → set → add → damage → react → status → apply → special
func _fx_apply(u, row: Dictionary, c: Vector2i, n: int) -> void:
	if row.has("relic"): relic_ev(row["relic"], c)
	if row.has("event"): ev.append({"t": row["event"], "uid": u.uid, "cell": c})
	var st: Dictionary = row.get("set", {})
	for k in st: u.set(k, st[k])
	if row.has("add"): u.set(row["add"], u.get(row["add"]) + n)
	if row.has("damage"): damage(u, num(row["damage"]), row.get("kind", "物理"))
	if row.has("heal"): heal(u, num(row["heal"]))
	if row.has("react"): react(row["react"], c)
	if row.get("status", "") == "chill" and prm("chill_bonus") > 0 and u.chill > 0:
		u.chill += prm("chill_bonus")      # 冰箱贴：冰冷多 1 轮
		relic_ev("r_fridge_magnet", u.pos)
	if row.has("status"): status_ev(u, row["status"])
	if row.has("apply"): unit_react(u, row["apply"], num(row.get("n", 1)))
	if row.has("ground_to"): set_ground(c, row["ground_to"], row.get("why", row.get("react", "")))
	match row.get("special", ""):
		"": pass
		"explode": explode(c)
		"add_poison": add_poison(u, n)
		"poison_burst": if u.alive: poison_burst(u)
		"zap":
			# 在这一格放一次电（浴霸：泡沫上的单位每个场景回合挨电，顺导体传）
			ev.append({"t": "lightning", "cell": c})
			elec_at(c, n)
		"freeze":
			# 冻结：n 轮；宣告的攻击取消（R5 §3.1）
			u.frozen = maxi(u.frozen, n + prm("freeze_bonus"))
			u.bubbled = false
			if prm("freeze_bonus") > 0: relic_ev("r_ice_tray", u.pos)
			u.chill = 0
			if not u.intent.is_empty():
				u.intent = {}
				ev.append({"t": "intent_cancel", "uid": u.uid})
			status_ev(u, "frozen")
			_frost_floor(u)
		var sp: push_error("未知的效果 special：" + str(sp))

## 地形效果：逐行执行（不是只取第一条）；条件不满足时执行 else
func run_fx(u, rows: Array, c: Vector2i) -> void:
	for row in rows:
		if _fx_match(u, row): _fx_apply(u, row, c, num(row.get("n", 1)))
		elif row.has("else"): run_fx(u, row["else"], c)

## 单位反应：元素 el 打到单位，按 unit_reactions 的顺序取第一条匹配的。n < 0 时用表里的 n
## 带 pass: true 的行执行完继续往下找（遗物加的"附带效果"行，例如磷火）
func unit_react(u, el: String, n := -1) -> void:
	if u.side == "target" and not obj_accepts(u, el): return   # D58：守护目标不吃状态（目标物另有 accept）
	if el in unit_rule(u).get("reaction_immune", []): return
	var b0: int = u.burn
	for row in s.rs["unit_reactions"]:
		if row["el"] != el or not _fx_match(u, row): continue
		_fx_apply(u, row, u.pos, n if n >= 0 else num(row.get("n", 1)))
		if not row.get("pass", false) or not u.alive: break
	if el == "火" and u.alive and u.burn > b0: kindle(u)

## 草身（units.json 的 kindling）：草系敌人像草一样，被点着（燃烧层数变多）时脚下也烧起来。
## 只烧空地和可燃地形（草、荆棘、油渍、熔蜡按各自的点燃规则）；水、冰、坑这些不着。脚下已经是火焰就不续时，
## 免得站着不动的敌人（稻草人）被自己的火一直续下去。
func kindle(u) -> void:
	if not unit_rule(u).has("kindling") or s.solid(u.pos): return
	var gn := s.g(u.pos)
	if gscene(gn, "spread_fire"): return
	if gn == "":
		set_ground(u.pos, str(unit_rule(u)["kindling"].get("ground", "火焰")), "草身")
		react("点燃", u.pos)
	elif gprop(gn, "flammable"):
		element_ground(u.pos, "火")
	else: return
	ev.append({"t": "kindle", "uid": u.uid, "cell": u.pos})

# ---------------------------------------------------------------- 元素
func add_burn(u, n: int) -> void:
	unit_react(u, "火", n)

func add_poison(u, n: int, depth := 0) -> void:
	if not u.alive or u.side == "target": return
	u.poison += n
	status_ev(u, "poison")
	if u.poison >= prm("poison_burst_at"):
		poison_burst(u, depth)

func poison_burst(u, depth := 0) -> void:
	u.poison = prm("poison_burst_reset")
	ev.append({"t": "burst", "uid": u.uid, "cell": u.pos})
	react("毒爆", u.pos)
	if unit_has_passive(u, "burst_heal"): heal(u, prm("poison_burst_heal"))
	else: damage(u, prm("poison_burst_dmg"), "毒爆")
	status_ev(u, "poison")
	if depth > prm("poison_burst_depth"): return
	for d in D4:
		var o = s.unit_at(u.pos + d)
		if o: add_poison(o, prm("poison_burst_spread"), depth + 1)

func element_unit(u, el: String) -> void:
	if u == null or not u.alive or (u.side == "target" and not obj_accepts(u, el)): return
	var n := -1
	if el == "火" and actor != null and actor.side == "hero" and prm("hero_burn_bonus") > 0:
		n = 1 + prm("hero_burn_bonus")     # 火柴盒：我方火攻多叠燃烧
	var was_rooted: int = u.rooted
	var burn0: int = u.burn
	unit_react(u, el, n)
	if el == "火" and u.alive and u.burn > burn0 and unit_has_passive(u, "paper_body") and prm("paper_star") <= 0:
		u.burn += 1     # 纸身（20 §4.4）：纸一点就着，多 1 层燃烧
		passive_ev("纸身", u.uid, u.pos)
		status_ev(u, "burn")
	if u.alive and el in unit_rule(u).get("cool", []): _cool(u)
	# 凝固（20 §4.2）：烛泪的蜡攻定身的单位多定 1 轮
	if el == "蜡" and u.alive and u.rooted > was_rooted and actor != null and unit_has_passive(actor, "set_harder"):
		u.rooted += 1
		passive_ev("凝固", actor.uid, u.pos)
		status_ev(u, "rooted")

## 泄压（高压锅，19 §2）：被 cool 里的元素打中，时钟 +1；正在蓄力（这一轮就要放大招，时钟 1）就直接哑火，时钟回到 2（40）
func _cool(u) -> void:
	var ck: Dictionary = EnemyAI.clock_of(u.kind)
	if ck.is_empty() or u.clock <= 0: return
	if u.clock == 1:
		u.intent = {}
		u.clock = 2
		ev.append({"t": "defuse", "uid": u.uid, "cell": u.pos, "clock": u.clock})
	elif u.clock < int(ck.get("every", 3)):
		u.clock += 1
		ev.append({"t": "cool", "uid": u.uid, "cell": u.pos, "clock": u.clock})

## 地面反应：按 ground_reactions 的顺序取第一条匹配的
func element_ground(c: Vector2i, el: String) -> void:
	if s.hazards.size():
		var hz := s.hazard_at(c)
		if hz.size() and hazard_def(hz["id"]).get("detonate", []).has(el): resolve_hazard(hz)    # 火攻引爆炸弹
	var gn := s.g(c)
	# 余水：溺水童灵的水攻浇灭的火焰、打中的雾都变成水洼
	if el == "水" and actor != null and unit_has_passive(actor, "leftover") and gn in ["火焰", "雾"]:
		set_ground(c, "水洼", "余水")
		if gn == "火焰": react("浇灭", c)
		passive_ev("余水", actor.uid, c)
		return
	for row in s.rs["ground_reactions"]:
		if row["el"] != el: continue
		if row.has("ground"):
			var g = row["ground"]
			if not ((gn in g) if g is Array else (gn == g)): continue
		if row.has("ground_prop") and not gprop(gn, row["ground_prop"]): continue
		if row.has("relic"): relic_ev(row["relic"], c)
		match row.get("special", ""):
			"":
				var dur := int(row.get("dur", 0))
				if gn == "熔蜡" and row["to"] == "火焰" and dur > 0:
					# 长明（20 §4.2）/ 生日蜡烛：熔蜡点着的火多烧几轮
					var w = holder("wax_fire")
					if w != null: dur += 2; passive_ev("长明", w.uid, c)
					if prm("wax_fire_dur") > 0: dur += prm("wax_fire_dur"); relic_ev("r_birthday_candle", c)
				set_ground(c, row["to"], row.get("why", ""), dur)
				if row.has("react"): react(row["react"], c)
			"explode": explode(c)
			"extend":
				# 添柴：地形持续时间 +n（蜡攻打火焰）
				if row.has("react"): react(row["react"], c)
				if s.gtime.has(c): s.gtime[c] = int(s.gtime[c]) + num(row.get("n", 1))
				ev.append({"t": "ground", "cell": c, "from": gn, "to": gn, "why": row.get("why", "添柴")})
			"thorn_spread":
				# 一圈一圈往外蔓延（rings 默认 1；遗物"蔓生"改成 2）
				if row.has("react"): react(row["react"], c)
				var front := [c]
				for ring in int(row.get("rings", 1)):
					var nxt := []
					for f in front:
						for d in D4:
							var n: Vector2i = f + d
							if not s.blocked(n) and s.g(n) in row["onto"]:
								set_ground(n, row["to"], row.get("why", ""))
								nxt.append(n)
					front = nxt
			"blow":
				# 风攻：气体（雾、毒雾、乌云）顺着风向整格挪 1 格；落点不是空地（或出界、障碍）就散掉（15 §2）
				if row.has("react"): react(row["react"], c)
				var left := int(s.gtime.get(c, 0))
				set_ground(c, "", "吹散")
				var to: Vector2i = c + wind_dir
				if wind_dir != Vector2i.ZERO and s.in_bounds(to) and not s.solid(to) and not s.blocked(to) and s.g(to) == "":
					set_ground(to, gn, "吹来", left)
			"zap":
				# 雷雨：乌云被水打中，立刻对这一格放一次电
				if row.has("react"): react(row["react"], c)
				ev.append({"t": "lightning", "cell": c})
				elec_at(c, prm("cloud_zap_dmg"))
			var sp: push_error("未知的地面反应 special：" + str(sp))
		return

func explode(c: Vector2i) -> void:
	s.bump("explosions")
	var todo := [c]
	var seen := {c: true}
	var cells := []
	react("爆炸", c)
	while todo.size() > 0:
		var x: Vector2i = todo.pop_front()
		cells.append(x)
		for d in D4:
			var n: Vector2i = x + d
			if not seen.has(n) and gprop(s.g(n), "explosive"):
				seen[n] = true; todo.append(n)
	var after: String = s.rs["explode"].get("to", "")
	if after != "": relic_ev("r_scorched", c)
	for x in cells:
		set_ground(x, after, "爆炸")
		ev.append({"t": "explode", "cell": x})
		# 冲浪穿过别人时同一格可能站着两个单位，都要炸到
		for u in s.units_at(x):
			if prm("explode_heal") > 0: _explode_heal(u)
			else: damage(u, prm("explode_dmg"), "爆炸")
	for x in cells:
		for d in D4: _crack(x + d)     # 爆炸震塌相邻的裂地板
	if prm("explode_push") > 0: _shockwave(c, cells)
	if s.hazards.size():
		# 连环炸：爆炸范围里、旁边落着的炸弹跟着提前爆（16 §3）
		for x in cells:
			for d in [Vector2i.ZERO] + D4:
				var hz := s.hazard_at(x + d)
				if hz.size() and bool(hazard_def(hz["id"]).get("chain", false)): resolve_hazard(hz)

## 爆炸回血（事件规则 explode_heal，16 §2）：爆炸不伤人，回 explode_dmg 点血；定身照样被炸开
func _explode_heal(u) -> void:
	if not u.alive or u.side == "target": return
	if u.rooted > 0:
		u.rooted = 0; status_ev(u, "unroot")
	heal(u, prm("explode_dmg"))

## 冲击波：爆心四周、以及爆炸范围里（爆心以外）的单位，推离爆心。从远到近推。
func _shockwave(c: Vector2i, cells: Array) -> void:
	var hit := {}
	var who := []
	for x in cells + D4.map(func(d): return c + d):
		if x == c or hit.has(x): continue
		hit[x] = true
		var u = s.unit_at(x)
		if u and u.alive and u.side != "target": who.append(u)
	if who.is_empty(): return
	relic_ev("r_shockwave", c)
	who.sort_custom(func(a, b): return manhattan(a.pos, c) > manhattan(b.pos, c))
	for u in who:
		if u.alive: push(u, dominant(u.pos - c), prm("explode_push"))

# ---------------------------------------------------------------- 导电
func is_conductor(c: Vector2i) -> bool:
	if gprop(s.g(c), "conductor"): return true
	var u = s.unit_at(c)
	if u == null: return false
	if u.frozen > 0 or u.rooted > 0: return false      # 冰、蜡绝缘
	if u.wet or unit_has_prop(u, "conductor"): return true
	# 金属味：中毒的单位也导电
	return u.poison > 0 and s.rs["status_props"].get("poison", {}).has("conductor")

func links(c: Vector2i) -> Array:
	var out := []
	for d in D4: out.append(c + d)
	var tv = s.unit_at(c)
	if tv != null and tv.kind == "tv":
		var mate = tv_mate(tv)          # 雪花电视：一对电视是通的，电从这台进、那台出
		if mate != null: out.append(mate.pos)
	# 众口：标记格彼此相邻，并且和毒01 相邻（只用于导电和中毒传递）
	var p = _poison01_pos()
	if s.marks.has(c):
		for m in s.marks:
			if m != c: out.append(m)
		if p != null: out.append(p)
	if p != null and c == p:
		out.append_array(s.marks)
	return out

func _poison01_pos():
	for u in s.units:
		if u.alive and unit_has_prop(u, "marks_anchor"): return u.pos     # 众口的标记和谁相连（噤声婆）
	return null

func conductor_net(c: Vector2i) -> Array:
	var net := [c]
	var seen := {c: true}
	var i := 0
	while i < net.size():
		for n in links(net[i]):
			if not seen.has(n) and s.in_bounds(n) and is_conductor(n):
				seen[n] = true; net.append(n)
		i += 1
	return net

var spare_side := ""   # 避雷针：这一次放电不伤这个阵营
var spare_relic := "r_lightning_rod"   # 那时候亮哪件遗物（绝缘胶带借用同一个口子）
var wind_dir := Vector2i.ZERO   # 风攻的方向（吹走气体用）：结算风攻的人先设好

func elec_at(c: Vector2i, dmg: int) -> void:
	var net := conductor_net(c) if is_conductor(c) else [c]
	if net.size() > 1:
		if actor != null: conducted = true
		react("导电", c)
		if s.rs["status_props"].get("poison", {}).has("conductor") and net.any(func(x): var o = s.unit_at(x); return o != null and o.poison > 0 and not o.wet):
			relic_ev("r_metallic", c)
	ev.append({"t": "zap", "cells": net, "origin": c})
	# 接地：带接地的单位自己是导体、在这张网里时，网里的我方单位不挨电
	# 保险丝：每场第一次导电（网 > 1 格），我方单位不挨电
	var fuse: bool = net.size() > 1 and prm("fuse") > 0
	if fuse: s.params["fuse"] = 0
	var ground_by = null
	for x in net:
		var p = s.unit_at(x)
		if p and p.alive and p.side == "hero" and unit_has_passive(p, "grounding") and is_conductor(x): ground_by = p
	for x in net:
		var u = s.unit_at(x)
		if u and u.alive and not elec_hit.has(u.uid):
			elec_hit[u.uid] = true
			if dmg > 0 and ground_by != null and u.side == "hero":
				ev.append({"t": "immune", "uid": u.uid, "kind": "电"})
				passive_ev("接地", ground_by.uid, x)
				continue
			if dmg > 0 and u.side == spare_side:
				ev.append({"t": "immune", "uid": u.uid, "kind": "电"})
				relic_ev(spare_relic, x)
				continue
			if dmg > 0 and fuse and u.side == "hero":
				ev.append({"t": "immune", "uid": u.uid, "kind": "电"})
				relic_ev("r_fuse_wire", x)
				continue
			if dmg > 0 and u.wet and s.filtered("wet_elec", u.side):
				ev.append({"t": "immune", "uid": u.uid, "kind": "电"})
				relic_ev("r_rubber_boots", x)
				continue
			var wm := prm("wet_elec_mult") if u.wet else 1
			if wm > 1 and u.side == "hero" and prm("hero_wet_guard") > 0:
				wm = 1; relic_ev("r_tape", u.pos)       # 电工胶带：潮湿的我方被电不翻倍
			var bonus := 0
			if dmg > 0 and actor != null and actor.side == "hero" and u.side == "enemy" and s.g(x) == "电线" and prm("wire_bonus") > 0:
				bonus = prm("wire_bonus")      # 延长线（客厅）：我方放的电打到站在电线上的敌人 +1
				relic_ev("r_extension_cord", x)
			var d := (dmg + bonus + atk_bonus(actor, u, dmg)) * wm
			if u.wet and dmg > 0: react("潮湿翻倍", x)
			if u.poison > 0 and dmg > 0 and prm("poison_elec_bonus") > 0:
				d += prm("poison_elec_bonus")      # 神经毒
				relic_ev("r_neurotoxin", x)
			if dmg > 0 and u.side == "enemy" and s.g(x) == "泡沫" and holder("static_foam") != null:
				d += 1      # 静电（20 §4.6）：泡沫上的敌人挨电 +1
				passive_ev("静电", holder("static_foam").uid, x)
			if actor != null and actor.side == "enemy" and u.side == "hero" and prm("elec_guard") > 0 and d > 0:
				d = maxi(0, d - prm("elec_guard"))     # 漏电保护：敌人放的电对我方 −1
				relic_ev("r_rcd", x)
				if d <= 0:
					ev.append({"t": "immune", "uid": u.uid, "kind": "电"})
					continue
			damage(u, d, "电")
	element_ground(c, "电")

# ---------------------------------------------------------------- 客厅的电器
## 雪花电视（客厅，店主要求）：一对电视，从一台的屏幕那面进去（走、被推、被拉、射线），
## 从另一台屏幕正对的格子出来，接着往那台屏幕朝的方向走。出口被挡住（出界、家具、阻挡地形、有单位）= 卡死在里面。
## 电视是 side target、objects.json role = device 的单位：打不坏、推不动、不挡电（一对电视之间导电）

## 配对的另一台（没有 = null）
func tv_mate(o):
	if o == null or o.link < 0: return null
	var m = s.unit(o.link)
	return m if m != null and m.alive else null

## 往 dir 方向走进 o 的这一格，是不是正好钻进它的屏幕
func tv_screen(o, dir: Vector2i) -> bool:
	return o != null and o.alive and o.kind == "tv" and o.facing == -dir and tv_mate(o) != null

## 从 o 钻进去以后出来的格子
func tv_exit(o) -> Vector2i:
	var m = tv_mate(o)
	return m.pos + m.facing if m != null else Vector2i(-99, -99)

## 出口能不能出来：棋盘内、不挡路、没有单位（坑洞算能出来：出来就掉下去）
func tv_open(c: Vector2i) -> bool:
	return s.in_bounds(c) and not s.blocked(c) and s.unit_at(c) == null

## 一段路从 a 断到 b：a 前面那台、出口是 b 的电视
func tv_at_front(a: Vector2i, b: Vector2i):
	for d in D4:
		var o = s.unit_at(a + d)
		if tv_screen(o, d) and tv_exit(o) == b: return o
	return null

## 钻进电视、那边出不来：普通单位直接没了；精英、首领、目标物被吐回来，受 fall_big_dmg
func _tv_jam(u, tv, ex: Vector2i) -> void:
	ev.append({"t": "tv_jam", "uid": u.uid, "cell": tv.pos, "exit": ex, "tv": tv.uid, "out": tv.link})
	var crush: bool = u.side == "enemy" and prm("tv_crush") > 0     # 万能遥控器：敌方精英也卡没了，首领受双倍
	if crush: relic_ev("r_universal_remote", tv.pos)
	if u.boss or u.side == "target" or (u.elite and not crush):
		damage(u, prm("fall_big_dmg") * (2 if crush and u.boss else 1), "撞击")
		return
	kill(u)

## 刚钻过电视出来：雪花屏电一下敌人，旧录像带给我方 1 点护盾
func _tv_out(u) -> void:
	if not u.alive: return
	if u.side == "enemy" and prm("tv_zap") > 0:
		relic_ev("r_static_snow", u.pos)
		damage(u, prm("tv_zap"), "电")
	elif u.side == "hero" and prm("tv_shield") > 0:
		u.shield += prm("tv_shield")
		relic_ev("r_old_tape", u.pos)

## 一条射线（直线攻击、宣告的直线）：从 from 往 d 走 rng 步，钻过电视。
## 返回 {cell: 打中的单位格 / 最后一格空地（没有 = from），dir: 最后的方向，steps: 走了几步，hit: 有没有打中单位，legs: [[起点, 终点], ...]}
func ray(from: Vector2i, d: Vector2i, rng: int) -> Dictionary:
	var last := from
	var c := from + d
	var hops := 0
	var legs := []
	var leg0 := from
	var steps := 0
	for i in rng:
		var o = s.unit_at(c)
		if o != null and hops < 4 and tv_screen(o, d):
			legs.append([leg0, c])
			var m = tv_mate(o)
			hops += 1
			d = m.facing
			leg0 = m.pos
			c = m.pos + d
			steps += 1
			continue
		if s.blocked(c):
			legs.append([leg0, last])
			return {"cell": last, "dir": d, "steps": steps, "hops": hops, "hit": false, "legs": legs}
		steps += 1
		if o != null:
			legs.append([leg0, c])
			return {"cell": c, "dir": d, "steps": steps, "hops": hops, "hit": true, "legs": legs}
		last = c
		c += d
	legs.append([leg0, last])
	return {"cell": last, "dir": d, "steps": steps, "hops": hops, "hit": false, "legs": legs}

## 有没有电视（没有就走老的结算，结果和以前完全一样）
func has_tv() -> bool:
	for u in s.units:
		if u.alive and u.kind == "tv": return true
	return false

## 电器的场景回合：电视顺着 drift 挪 1 格（挡住就掉头；两头都挡住不动）；落地扇往脸朝的方向吹 blow 格
func device_phase() -> void:
	var devs := s.units.filter(func(o): return o.alive and obj_role(o) == "device")
	devs.sort_custom(func(a, b): return a.uid < b.uid)
	for o in devs:
		match o.kind:
			"tv":
				if o.drift == Vector2i.ZERO: continue
				if prm("tv_still") > 0:
					relic_ev("r_tv_cabinet", o.pos)     # 电视柜：电视不自己挪
					continue
				var to: Vector2i = o.pos + o.drift
				if not _device_can(to):
					o.drift = -o.drift
					to = o.pos + o.drift
					if not _device_can(to): continue
				ev.append({"t": "push", "uid": o.uid, "from": o.pos, "to": to, "dir": o.drift, "why": "tv"})
				o.pos = to
			"floorfan":
				_fan_blow(o)
				if o.drift != Vector2i.ZERO:
					var f: Vector2i = o.facing      # 摇头：和 drift 轮流
					o.facing = o.drift
					o.drift = f
					ev.append({"t": "turn", "uid": o.uid, "dir": o.facing})

func _device_can(c: Vector2i) -> bool:
	return s.in_bounds(c) and not s.blocked(c) and s.unit_at(c) == null and not gprop(s.g(c), "fall")

## 落地扇（客厅）：脸朝的方向一条线 fan_reach 格，吹散雾、吹灭火（风），线上第一个单位顺风推 1 格（不伤人）
func _fan_blow(o) -> void:
	var d: Vector2i = o.facing
	ev.append({"t": "gust", "uid": o.uid, "dir": d, "name": "落地扇", "cells": _fan_cells(o)})
	wind_dir = d
	var victim = null
	for c in _fan_cells(o):
		if victim == null:
			var u = s.unit_at(c)
			if u != null and u.side != "target": victim = u
		element_ground(c, "风")
	wind_dir = Vector2i.ZERO
	if victim != null and victim.alive:
		if victim.side == "hero" and prm("fan_guard") > 0:
			relic_ev("r_mute_button", victim.pos)
			return
		var n := 1
		if victim.side == "enemy" and prm("fan_push") > 0:
			n += prm("fan_push")      # 大号扇叶：敌人被吹得更远（撞上东西照样撞）
			relic_ev("r_big_blades", victim.pos)
		push(victim, d, n)

## 落地扇吹得到的格子：从扇子前面一格起，直到撞上挡路的东西（单位不挡风，推的是第一个）
func _fan_cells(o) -> Array:
	var out := []
	var c: Vector2i = o.pos + o.facing
	for i in prm("fan_reach"):
		if s.blocked(c): break
		out.append(c)
		c += o.facing
	return out

## 插线板（客厅）：通着电的格子 = 每个插线板连着的导体网（电线、水、潮湿的单位）。AI 当危险格
func mains_cells() -> Array:
	var out := []
	for c in s.ground.keys():
		if not gscene(s.g(c), "mains"): continue
		for x in conductor_net(c):
			if not out.has(x): out.append(x)
	return out

# ---------------------------------------------------------------- 移动 / 推动
## 离开一格：地形的 leave 效果（荆棘扣血）
func leave(u, c: Vector2i) -> void:
	var rows: Array = s.tdef(s.g(c)).get("leave", [])
	if rows.size() and not _exempt(u, s.g(c)):
		run_fx(u, rows, c)
		var tc = holder("thorn_crown") if s.g(c) == "荆棘" and u.side == "enemy" else null
		if tc != null and u.alive:
			passive_ev("荆冠", tc.uid, c)     # 荆冠（20 §4.3）：敌人离开荆棘多受 1 点
			damage(u, 1, "荆棘")
	_trail(u, c)

## 痕迹（units.json 的 trail，15 §5）：单位离开的格子是空地，就变成这种地形（肥皂虫留泡沫、生苔留低草）
func _trail(u, c: Vector2i) -> void:
	if not u.alive or u.side == "target": return
	var tr: Array = unit_rule(u).get("trail", [])
	if tr.is_empty() or s.g(c) != "" or s.solid(c): return
	set_ground(c, str(tr[0]), "痕迹")

## 阵营过滤 "terrain:地形名"：这种地形的进入 / 离开 / 站立效果对这个阵营不生效（防火睡衣）
func _exempt(u, gname: String) -> bool:
	if gname != "" and unit_has_passive(u, "paper_body"): return true     # 纸身（20 §4.4）：飘在地面上
	if s.filtered("terrain:" + gname, u.side):
		relic_ev({"火焰": "r_fireproof_pjs", "水洼": "r_shower_cap", "灶火": "r_oven_mitt"}.get(gname, ""), u.pos)
		if gname == "灶火": relic_ev("r_kitchen_god", u.pos)
		return true
	return false

## 走进一格：地形的 enter 效果
func enter(u, c: Vector2i) -> void:
	if not u.alive or u.side == "target": return   # D58：守护目标不吃地形带来的状态
	var rows: Array = _skirt_rows(u, s.g(c), s.tdef(s.g(c)).get("enter", []))
	if rows.size() and not _exempt(u, s.g(c)): run_fx(u, rows, c)

## 推动逐格结算（D66，R5 §4.3）。每推一格依次检查：
##   1 撞击：目标格阻挡 / 有单位 → 双方各受 bump_dmg，阻挡地形按 bump_to 碎裂，推动结束
##   2 进入：离开原格（leave），挪进目标格
##   3 坠落：坑洞（fall）→ 掉出战斗（精英 / 首领受 fall_big_dmg 并退回上一格）；裂地板（crack）先塌成坑洞
##   4 途经伤害：还要继续走时，只结算地形的 pass 效果行
##   5 停步：stop（泥、冰刺）→ 结束
##   6 滑行：slide（冰面）或单位自己会滑（slides()）→ 不消耗格数继续推
## 走完以后只在终点格结算一次完整的 enter（相遇反应）。
func push(u, dir: Vector2i, dist := 1) -> void:
	if u == null or not u.alive or dir == Vector2i.ZERO: return
	if u.rooted > 0 and u.side == "enemy" and holder("set_harder") != null:
		# 凝固（20 §4.2）：定身的敌人推不动；推的方向上有东西照样双方各撞 1 点，定身不解除
		passive_ev("凝固", holder("set_harder").uid, u.pos)
		var o0 = s.unit_at(u.pos + dir)
		if s.blocked(u.pos + dir) or o0 != null: _bump(u, dir, u.pos + dir, o0)
		return
	if unit_has_passive(u, "tin_body") and not conveying:
		# 铁皮（20 §4.5）：太重推不动；推的方向上有东西照样双方各撞一下（坐轨道照样走）
		passive_ev("铁皮", u.uid, u.pos)
		var o1 = s.unit_at(u.pos + dir)
		if s.blocked(u.pos + dir) or o1 != null: _bump(u, dir, u.pos + dir, o1)
		return
	if u.rooted > 0 and u.side != "target":
		u.rooted = 0; status_ev(u, "unroot")     # 被推动解除定身
	var left := dist
	var moved := false
	var guard := 0
	while guard < prm("slide_max") + dist:
		guard += 1
		var to: Vector2i = u.pos + dir
		var o = s.unit_at(to)
		var warp = null
		if o != null and u.side != "target" and tv_screen(o, dir):
			# 雪花电视（客厅）：从屏幕那面推进去，从另一台的屏幕前面出来，接着往那边推；那边被挡住 = 卡死在电视里
			var ex: Vector2i = tv_exit(o)
			if not tv_open(ex):
				_tv_jam(u, o, ex)
				return
			warp = o; to = ex; o = null
		if s.blocked(to) or o != null or u.side == "target":
			_bump(u, dir, to, o, moved and left <= 0)
			break
		if u.side == "hero" and gprop(s.g(to), "fall") and not unit_has_prop(u, "flying") and holder("kite_string") != null:
			passive_ev("风筝线", holder("kite_string").uid, u.pos)    # 风筝线（20 §4.4）：停在坑边
			break
		var from: Vector2i = u.pos
		leave(u, from)
		if not u.alive: return
		u.pos = to
		if skill_push: pushed_any = true
		if warp != null:
			dir = tv_mate(warp).facing
			ev.append({"t": "teleport", "uid": u.uid, "from": from, "to": to, "tv": warp.uid, "out": warp.link})
			_tv_out(u)
			if not u.alive: return
		else:
			ev.append({"t": "push", "uid": u.uid, "from": from, "to": to, "dir": dir})
		moved = true
		left -= 1
		if _land_check(u, from): return
		if actor != null and actor.side == "hero" and prm("push_clears_gas") > 0 and s.g(to) in ["雾", "毒雾"]:
			set_ground(to, "", "吹散")         # 开着的窗：我方推着单位穿过雾、毒雾，把它们吹散
			relic_ev("r_open_window", to)
		var gn := s.g(to)
		var grip: bool = gn == "冰面" and u.side == "hero" and prm("ice_grip") > 0     # 冰爪：我方在冰面上不滑
		if grip and gprop(gn, "slide"): relic_ev("r_ice_cleats", to)
		var sliding: bool = (gprop(gn, "slide") and not grip and not unit_has_passive(u, "snow_body") and not (gn == "泡沫" and unit_has_passive(u, "foam_body"))) or slides(u)
		if gprop(gn, "stop") or (left <= 0 and not sliding): break
		if sliding and left <= 0: ev.append({"t": "slide", "uid": u.uid, "cell": to, "dir": dir})
		var rows: Array = s.tdef(gn).get("pass", [])
		if rows.size() and not _exempt(u, gn): run_fx(u, rows, to)
		if not u.alive: return
	if moved and u.alive: enter(u, u.pos)

## 单位自己被推时会不会滑：冰冷、冻结（R5 §3.1）
func slides(u) -> bool:
	return u.chill > 0 or u.frozen > 0

func _bump(u, dir: Vector2i, to: Vector2i, o, slid := false) -> void:
	ev.append({"t": "bump", "uid": u.uid, "dir": dir, "cell": u.pos, "other": o.uid if o else -1})
	var extra := 0
	var av = holder("avalanche") if slid else null
	if av != null:
		extra += 1      # 雪崩（20 §4.1）：滑行撞停，双方各多 1 点（冰柜雪人自己不受）
		passive_ev("雪崩", av.uid, u.pos)
	if skill_push and actor != null and unit_has_passive(actor, "wind_eye"):
		extra += 1      # 风眼（20 §4.4）：纸风车推的单位撞上东西，双方各多 1 点
		passive_ev("风眼", actor.uid, u.pos)
	var self_extra := 0 if unit_has_passive(u, "avalanche") else extra
	if o == null and s.in_bounds(to) and s.g(to) in ["蜡块", "裂蜡块"] and holder("wax_bump") != null:
		self_extra += 1     # 加固（20 §4.2）：撞上蜡块多 1 点
		passive_ev("加固", holder("wax_bump").uid, to)
	if o == null and s.in_bounds(to) and s.g(to) in ["蜡块", "裂蜡块"] and u.side == "enemy" and prm("wax_hat") > 0:
		self_extra += prm("wax_hat")     # 生日帽：敌人撞碎蜡块再受 1 点
		relic_ev("r_party_hat", to)
	var kite = holder("kite_string") if u.side == "hero" else null
	if soft_push or kite != null:
		if kite != null: passive_ev("风筝线", kite.uid, u.pos)   # 风筝线 / 顺风：我方被推不受撞击伤害
	else: damage(u, prm("bump_dmg") + self_extra, "撞击")
	if o == null and s.in_bounds(to) and u.alive:
		var brows: Array = s.tdef(s.g(to)).get("bump", [])     # 撞上火炉：多烧 2 层
		if brows.size(): run_fx(u, brows, u.pos)
	if u.alive and u.side == "enemy" and u.chill > 0 and prm("chill_bump") > 0:
		relic_ev("r_chilblain", u.pos)       # 冻疮：冰冷的敌人撞上东西多受伤
		damage(u, prm("chill_bump"), "撞击")
	if o: damage(o, prm("bump_dmg") + (extra if not unit_has_passive(o, "avalanche") else 0), "撞击")
	elif s.in_bounds(to) and not s.props.has(to) and s.tdef(s.g(to)).has("bump_to"):
		set_ground(to, str(s.tdef(s.g(to))["bump_to"]), "撞碎")    # 蜡块耐久 −1
	# 涟漪：溺水童灵的技能把单位撞上另一个单位，被撞的再沿同一方向推 1 格（只传一次）
	if o and o.alive and o.side != "target" and skill_push and not rippling and actor != null and unit_has_passive(actor, "ripple"):
		rippling = true
		passive_ev("涟漪", actor.uid, o.pos)
		push(o, dir, 1)
		rippling = false
	# 连环撞（20 §4.5）：小火车的技能把单位撞上另一个单位，被撞的也被推 1 格（只传一次）
	if o and o.alive and o.side != "target" and skill_push and not rippling and actor != null and unit_has_passive(actor, "chain_crash"):
		rippling = true
		passive_ev("连环撞", actor.uid, o.pos)
		push(o, dir, 1)
		rippling = false

## 单位被挪进一格后（推、滑、滚、冲浪路过）：裂地板塌陷、坑洞坠落。返回 true = 掉下去了 / 退回了，移动到此为止
func _land_check(u, from: Vector2i) -> bool:
	var c: Vector2i = u.pos
	if gprop(s.g(c), "crack") and not unit_has_passive(u, "tooth_wings"): _crack(c)     # 小翅膀（20 §4.7）：落上裂地板不塌
	if gprop(s.g(c), "fall") and not unit_has_prop(u, "flying"):
		_fall(u, from)
		return true
	return false

## 裂地板塌成坑洞（受伤害、爆炸、有单位被推上来）；上面站着的单位跟着掉下去
func _crack(c: Vector2i) -> void:
	if not gprop(s.g(c), "crack"): return
	set_ground(c, str(s.tdef(s.g(c)).get("crack_to", "坑洞")), "塌陷")
	for u in s.units_at(c):
		if gprop(s.g(c), "fall") and not unit_has_prop(u, "flying"): _fall(u, c)

## 坠落：普通单位掉出战斗（ITB 的深渊）；精英 / 首领 / 守护目标受 fall_big_dmg，退回上一格
func _fall(u, from: Vector2i) -> void:
	if not u.alive: return
	ev.append({"t": "fall", "uid": u.uid, "cell": u.pos})
	var sk_h = holder("sinkhole") if u.side == "enemy" else null
	if sk_h != null:
		# 地陷（20 §4.7）：敌人掉进坑，周围 8 格的空地变裂地板
		passive_ev("地陷", sk_h.uid, u.pos)
		for d in D4 + DG:
			var n: Vector2i = u.pos + d
			if s.in_bounds(n) and s.g(n) == "" and not s.solid(n) and not s.blocked(n): set_ground(n, "裂地板", "地陷")
	var guard: bool = u.side == "hero" and prm("pit_guard") > 0     # 绳梯：我方掉坑和精英一样退回、受伤
	if guard: relic_ev("r_rope_ladder", u.pos)
	if u.elite or u.boss or u.side == "target" or guard:
		var back: Vector2i = from if s.is_free(from) or from == u.pos else u.pos
		if guard and back == u.pos:
			# 绳梯：脚下原地塌了（踩塌、20 §4.7），爬到旁边一格能站的地方
			for d in D4:
				var n: Vector2i = u.pos + d
				if s.in_bounds(n) and s.is_free(n) and not gprop(s.g(n), "fall"):
					back = n
					break
		if back != u.pos:
			ev.append({"t": "push", "uid": u.uid, "from": u.pos, "to": back, "dir": back - u.pos})
			u.pos = back
		damage(u, prm("fall_big_dmg"), "坠落")
		if guard and u.alive and gprop(s.g(u.pos), "fall"): kill(u)     # 四面都没地方爬：还是掉下去了
		return
	kill(u)

func walk(u, path: Array) -> void:
	if path.is_empty(): return
	var from: Vector2i = u.pos
	leave(u, from)
	if not u.alive: return
	if unit_rule(u).has("trail"):
		for i in path.size() - 1: _trail(u, path[i])    # 走过的格子都留痕迹（终点格不留）
	u.pos = path[-1]
	# 路上钻过雪花电视（客厅）：路径在这里断开，分成几段走，中间是一次传送
	var segs := [[from]]
	var tv_outs := 0
	for c in path:
		if manhattan(c, segs[-1][-1]) > 1: segs.append([c])
		else: segs[-1].append(c)
	for i in segs.size():
		var sg: Array = segs[i]
		if i > 0:
			var tv = tv_at_front(segs[i - 1][-1], sg[0])
			ev.append({"t": "teleport", "uid": u.uid, "from": segs[i - 1][-1], "to": sg[0], "tv": tv.uid if tv != null else -1, "out": tv.link if tv != null else -1})
			if tv != null: tv_outs += 1
		if sg.size() > 1: ev.append({"t": "move", "uid": u.uid, "path": sg})
	var last: Array = segs[-1]
	if last.size() > 1: u.facing = dominant(last[-1] - last[-2])
	elif segs.size() > 1:
		var tv = tv_at_front(segs[-2][-1], last[0])
		if tv != null: u.facing = tv_mate(tv).facing
	for k in tv_outs: _tv_out(u)
	if not u.alive: return
	enter(u, u.pos)

## BFS 可走范围：友军可穿过，敌人挡路，不能停在有人的格子
func reachable(u) -> Dictionary:
	if u.frozen > 0 or u.rooted > 0: return {}     # 冻结、定身：不能移动
	var res := {u.pos: [u.pos]}
	var frontier := [u.pos]
	var steps := 0
	var rng: int = u.move_range()
	var parent := {u.pos: null}
	var noclip: bool = u.side == "hero" and prm("noclip") > 0     # 穿模（26 §6）：穿过单位、家具和墙，不能停在上面
	while frontier.size() > 0 and steps < rng:
		var nxt := []
		for c in frontier:
			for d in D4:
				var n: Vector2i = c + d
				if parent.has(n) or not s.in_bounds(n): continue
				if noclip:
					if gprop(s.g(n), "fall") and not unit_has_prop(u, "flying"): continue
					parent[n] = c
					nxt.append(n)
					continue
				if s.blocked(n): continue
				if gprop(s.g(n), "fall") and not unit_has_prop(u, "flying"): continue   # 不会自己走进坑
				var o = s.unit_at(n)
				if o != null and obj_role(o) == "device":
					# 雪花电视（客厅）：从屏幕那面走进去，从另一台的屏幕前面出来（算一步）；那边站着人、被挡住就不能走
					if tv_screen(o, d):
						var ex: Vector2i = tv_exit(o)
						if not parent.has(ex) and tv_open(ex) and (not gprop(s.g(ex), "fall") or unit_has_prop(u, "flying")):
							parent[ex] = c
							nxt.append(ex)
					continue
				if o and o.side != u.side and not (u.side == "hero" and o.side == "target"): continue
				if o and o.side == "target" and u.side != "hero": continue
				parent[n] = c
				nxt.append(n)
		frontier = nxt
		steps += 1
	var out := {}
	for c in parent.keys():
		if c != u.pos and s.unit_at(c) != null: continue
		if noclip and c != u.pos and s.blocked(c): continue
		var path := []
		var x = c
		while x != null and x != u.pos:
			path.push_front(x); x = parent[x]
		out[c] = path
	return out

# ---------------------------------------------------------------- 技能：选点
func skill_usable(u, sk: Dictionary) -> bool:
	if sk.is_empty() or sk.get("kind") == "被动": return false
	if u.frozen > 0: return false                  # 冻结：不能行动
	sk = mod_skill(sk)
	match fx_of(sk).get("usable", ""):
		"rage": if u.rage <= 0: return false          # 扑火：只有狂怒形态能用
		"no_rage": if u.rage > 0: return false        # 火蛾：狂怒形态换成扑火
	if sk.get("cost") == "心力" and int(sk.get("costAmount", 0)) > s.heart: return false
	if sk.get("type") in ["射击", "抛射"] and blind(u): return false
	return targets(u, sk).size() > 0

## 返回可点的格子：[{cell, dir, info}]
func targets(u, sk: Dictionary) -> Array:
	sk = mod_skill(sk)
	var out := []
	var t: Dictionary = sk.get("target", {})
	var mode: String = t.get("mode", "格子")
	var fx := fx_of(sk)
	if fx.has("target"): return _rival_filter(u, sk, _targeter(u, sk, str(fx["target"])))
	match mode:
		"自身", "全场":
			out.append({"cell": u.pos, "dir": u.facing})
		"方向", "斜向":
			var dirs: Array = D4 if mode == "方向" else DG
			for d in dirs:
				var base: Vector2i = d if mode == "方向" else diag_base(d)
				for c in sk.get("area", {}).get("cells", []):
					var cell: Vector2i = u.pos + rot(Vector2i(int(c["x"]), int(c["y"])), base)
					if s.in_bounds(cell): out.append({"cell": cell, "dir": d})
		_:
			for p in t.get("cells", []):
				var cell: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				if not s.in_bounds(cell): continue
				var tp: String = sk.get("type", "")
				var tu = s.unit_at(cell)
				if tp in ["射击", "抛射"] and tu and tu.side != u.side and hidden(tu): continue
				if fx.get("target_free", false) and not s.is_free(cell): continue   # 拍打：跳过去，只能点能落脚的格子
				if tp == "射击" and s.blocked(cell): continue
				if tp == "射击" and impact(u, sk, cell) == u.pos: continue   # 贴脸就是障碍：打不出去
				out.append({"cell": cell, "dir": dominant(cell - u.pos)})
	return _rival_filter(u, sk, out)

## 仇人（21）：对方这回合已经打过的敌人，不能再瞄准它（点在它身上；射击按实际命中点算）
func _rival_filter(u, sk: Dictionary, out: Array) -> Array:
	if s.rivals.is_empty() or u == null or u.side != "hero" or s.hit_turn.is_empty(): return out
	var banned := Bonds.banned_targets(s, u.kind)
	if banned.is_empty(): return out
	return out.filter(func(t):
		var tu = s.unit_at(impact(u, sk, t["cell"]))
		return tu == null or tu.side != "enemy" or not banned.has(tu.uid))

## 实际命中点：射击会被路上第一个单位或障碍挡住
func impact(u, sk: Dictionary, cell: Vector2i) -> Vector2i:
	if sk.get("type") != "射击": return cell
	var d := dominant(cell - u.pos)
	var c: Vector2i = u.pos + d
	while c != cell:
		if s.blocked(c): return c - d
		if s.unit_at(c): return c
		c += d
	return cell

## 范围格（含逐格效果）：[{cell, hits, el, ground, mv}]
func area(u, sk: Dictionary, cell: Vector2i, dir: Vector2i) -> Array:
	sk = mod_skill(sk)
	var mode: String = sk.get("target", {}).get("mode", "格子")
	var a: Dictionary = sk.get("area", {})
	var origin := cell
	var base := dir
	var diag := mode == "斜向"
	if mode in ["方向", "斜向", "自身"]: origin = u.pos
	if diag: base = diag_base(dir)
	if mode == "自身" or not a.get("rotate", true): base = Vector2i(0, -1)
	var hits: Array = Data.hits_of(sk)
	var out := []
	for c in a.get("cells", []):
		var off := Vector2i(int(c["x"]), int(c["y"]))
		var at: Vector2i = origin + rot(off, base)
		if not s.in_bounds(at): continue
		var hh: Array = hits
		if c.get("dmg") != null: hh = hits.map(func(_x): return int(c["dmg"]))
		var tg = c.get("tag") if c.has("tag") and c.get("tag") != "default" else sk.get("tag", "")
		var gr = c.get("ground") if c.has("ground") and c.get("ground") != "default" else sk.get("ground", "")
		var mv := Vector2i.ZERO
		if c.get("move", "") != "":
			mv = rot(move_vec(c["move"], off.x, off.y, diag), base) * 1
		out.append({"cell": at, "hits": hh, "el": Data.elem_of(tg), "ground": Data.tag(gr), "mv": mv, "dist": int(c.get("dist", 1)), "off": off})
	return out

# ---------------------------------------------------------------- 技能：结算
func cast(u, sk: Dictionary, cell: Vector2i, dir: Vector2i, extra := {}) -> Array:
	sk = mod_skill(sk)
	actor = u
	ev = []
	elec_hit = {}
	reacted = {}
	conducted = false
	scaled = {}
	var nm: String = sk["name"]
	if sk.get("cost") == "心力":
		s.heart -= int(sk.get("costAmount", 0))
		if int(sk.get("costAmount", 0)) > 0: ev.append({"t": "heart", "value": s.heart, "gain": -int(sk["costAmount"])})
	if cell != u.pos: u.facing = dominant(cell - u.pos) if dir == Vector2i.ZERO else dir
	ev.append({"t": "cast", "uid": u.uid, "skill": nm, "cell": cell, "dir": dir, "kind": u.kind})
	pushed_any = false
	var lvm: Dictionary = sk.get("_mod", {})
	for op in fx_of(sk).get("effects", DEFAULT_EFFECTS):
		if int(lvm.get("fx_n", 0)) > 0:
			op = op.duplicate()
			for k in FX_N_KEYS:
				if op.get(k) is float or op.get(k) is int: op[k] = int(op[k]) + int(lvm["fx_n"])
		run_op(u, sk, op, cell, dir, extra)
	# 技能升级（24）：出手后自己加护盾 / 还能再走
	if int(lvm.get("shield_self", 0)) > 0 and u.alive:
		u.shield += int(lvm["shield_self"])
		status_ev(u, "shield")
		passive_ev(sk["name"] + "★", u.uid, u.pos)
	var walk_again: bool = int(lvm.get("move_after", 0)) > 0 and u.alive and u.moved
	u.acted = true
	# 回旋（20 §4.4）：纸风车的技能推动了单位，本回合还能再走 2 格（每回合 1 次）
	if pushed_any and u.alive and not u.clock_used and unit_has_passive(u, "swirl"):
		u.clock_used = true
		u.moved = false
		u.move_cap = 2 + prm("swirl_bonus")
		passive_ev("回旋", u.uid, u.pos)
		if prm("swirl_bonus") > 0: relic_ev("r_paper_plane", u.pos)
	# 枕套（20 §4.7）：钻洞以后本回合还能出手一次
	if nm == "钻洞" and prm("burrow_act") > 0 and u.alive and not u.clock_used:
		u.clock_used = true
		u.acted = false
		relic_ev("r_pillowcase", u.pos)
	# 请战"抢着上"（21）：第一次出手以后还能再出手一次（不能再走）
	if u.extra_acts > 0 and u.alive:
		u.extra_acts -= 1
		u.acted = false
		u.moved = true
		passive_ev("抢着上", u.uid, u.pos)
	# 发条：这次攻击引发了导电，本回合还能再走一次（最多 2 格），之后不能再行动
	if conducted and u.alive and not u.clock_used and unit_has_passive(u, "clockwork"):
		u.clock_used = true
		u.moved = false
		u.move_cap = 2
		passive_ev("发条", u.uid, u.pos)
	# 技能升级"出手后还能再走"（24）：先走后打的，打完还能再走 n 格
	if walk_again and u.moved and u.alive:
		u.moved = false
		u.move_cap = int(lvm["move_after"])
		passive_ev(nm + "★", u.uid, u.pos)
	ev.append({"t": "end"})
	return ev

func _area_attack(u, sk: Dictionary, cells: Array, center: Vector2i, push_from := Vector2i(-99, -99), pull_first := false) -> void:
	if push_from == Vector2i(-99, -99): push_from = center
	# 先记下每格原来站的单位（推动针对它们）
	var victims := {}
	for a in cells:
		var t = s.unit_at(a["cell"])
		if t: victims[a["cell"]] = t
	ev.append({"t": "area", "cells": cells.map(func(a): return a["cell"]), "el": cells[0]["el"] if cells.size() else "", "center": center, "skill": sk["name"], "uid": u.uid})
	# pull_first（漩涡）：先拉，再对被拉的单位结算伤害（单位跟着伤害走，不是格子）
	if pull_first:
		_do_pushes(cells, victims, push_from)
	for a in cells:
		var c: Vector2i = a["cell"]
		if pull_first and victims.has(c):
			var vt = victims[c]
			if not vt.alive: continue
			c = vt.pos
		var el: String = a["el"]
		var hits: Array = a["hits"]
		if el == "风" and u.side == "hero": wind_dir = a["mv"] if a["mv"] != Vector2i.ZERO else dominant(c - u.pos)   # 我方风攻：气体顺着推的方向挪
		for i in hits.size():
			var dmg := int(hits[i])
			if el == "电":
				var cb := int(sk.get("_mod", {}).get("conductor_bonus", 0))
				if cb > 0 and dmg > 0 and is_conductor(c):
					dmg += cb                        # 跳闸：触电打中导体伤害 +1
					relic_ev("r_tripped", c)
				elec_at(c, dmg)
				continue
			var t = s.unit_at(c)
			if el == "火" and t and t != u and t.side == u.side and unit_has_passive(u, "scales"):
				# 鳞粉：火攻打中队友 = 给护盾，不伤害、不叠燃烧；烘干照常
				if i == 0:
					_scale_ally(u, t)
					element_ground(c, el)
				continue
			if t and dmg > 0:
				ev.append({"t": "hit", "uid": t.uid, "cell": c, "el": el, "by": u.uid})
				damage(t, dmg + atk_bonus(u, t, dmg), el if el != "" else "物理")
			if dmg > 0 and i == 0: _crack(c)     # 裂地板：带伤害的攻击打塌
			if el != "":
				if t and t.alive: element_unit(t, el)
				if i == 0: element_ground(c, el)
		if a["ground"] != "":
			var gname: String = a["ground"]
			set_ground(c, gname, "生成")
			var t2 = s.unit_at(c)
			if t2: enter(t2, c)
	if not pull_first:
		_do_pushes(cells, victims, push_from)

## 推动：从远到近
func _do_pushes(cells: Array, victims: Dictionary, center: Vector2i) -> void:
	var pushes := cells.filter(func(a): return a["mv"] != Vector2i.ZERO and victims.has(a["cell"]))
	pushes.sort_custom(func(a, b): return manhattan(a["cell"], center) > manhattan(b["cell"], center))
	skill_push = true
	for a in pushes:
		var t = victims[a["cell"]]
		var extra := 0
		if a["el"] == "风" and actor != null and actor.side == "hero" and prm("wind_chime") > 0:
			extra = prm("wind_chime")      # 风铃：我方风攻推远 1 格
			relic_ev("r_wind_chime", a["cell"])
		if t.alive: push(t, a["mv"], a["dist"] + extra)
	skill_push = false

## 鳞粉：给队友 1 点护盾（每次行动每人一次，鳞粉的护盾最多存到 2 点）；潮湿的照常烘干
func _scale_ally(src, t) -> void:
	if t.wet: element_unit(t, "火")
	if scaled.has(t.uid) or t.shield >= 2: return
	scaled[t.uid] = true
	t.shield += 1
	passive_ev("鳞粉", src.uid, t.pos)
	status_ev(t, "shield")

func _absorb(u, cell: Vector2i, victim := -1) -> void:
	var best = null
	for d in D4:
		var e = s.unit_at(cell + d)
		if e and e.side == "enemy" and e.burn > 0:
			if e.uid == victim: best = e; break        # 玩家选中的那个敌人
			if best == null or e.burn > best.burn: best = e
	if best == null: return
	var x: int = best.burn
	# 扑灯蛾：被吸敌人相邻的敌人，身上的燃烧也一起吸走（各自受伤，全部算进护盾）
	var also := []
	if prm("absorb_adjacent") > 0:
		for d in D4:
			var o = s.unit_at(best.pos + d)
			if o and o.side == "enemy" and o.burn > 0 and o != best: also.append(o)
	var from: Vector2i = u.pos
	ev.append({"t": "absorb_start", "uid": u.uid, "victim": best.uid, "stacks": x, "from": from, "to": cell})
	leave(u, from)
	u.pos = cell
	u.facing = best.pos - cell
	ev.append({"t": "teleport", "uid": u.uid, "from": from, "to": cell})
	enter(u, cell)
	best.burn = 0
	status_ev(best, "absorbed")
	damage(best, x, "吸火")
	if also.size(): relic_ev("r_moth_to_flame", cell)
	for o in also:
		var ox: int = o.burn
		o.burn = 0
		status_ev(o, "absorbed")
		damage(o, ox, "吸火")
		x += ox
	u.shield += x
	u.rage = prm("rage_turns")
	status_ev(u, "shield")
	ev.append({"t": "transform", "uid": u.uid, "stacks": x})
	fire_wings(u)

func _surf(u, sk: Dictionary, dir: Vector2i) -> void:
	var cells := area(u, sk, u.pos, dir)
	var path := []    # 真正冲过的格子
	var last_free: Vector2i = u.pos
	var final_cell = null
	for a in cells:
		var c: Vector2i = a["cell"]
		if a["mv"] != Vector2i.ZERO:
			final_cell = a
			break
		if s.blocked(c) or (gprop(s.g(c), "fall") and not unit_has_prop(u, "flying")): break
		path.append(a)
		if s.unit_at(c) == null: last_free = c
	var start: Vector2i = u.pos
	leave(u, start)
	ev.append({"t": "surf", "uid": u.uid, "from": start, "cells": path.map(func(a): return a["cell"]), "dir": dir})
	var gname: String = Data.tag(sk.get("ground", ""))
	var prev = null
	for a in path:
		var c: Vector2i = a["cell"]
		var t = s.unit_at(c)
		if t and t != u and int(a["hits"][0]) > 0:
			ev.append({"t": "hit", "uid": t.uid, "cell": c, "el": "水", "by": u.uid})
			damage(t, int(a["hits"][0]) + atk_bonus(u, t, int(a["hits"][0])), "物理")
		if gname != "": set_ground(c, gname, "冲浪")
		if t and t.alive and t != u: enter(t, c)
		# D39：冲过的每一格都算"走进"；走进下一格时离开上一格
		if prev != null:
			leave(u, prev)
			if not u.alive: break
		u.pos = c   # B1：结算这一格时单位已经在这一格（毒爆传给这一格的邻居、事件格指向这一格）
		enter(u, c)
		prev = c
		if not u.alive: break
	var land: Vector2i = last_free
	if final_cell != null and path.size() == cells.size() - 1:
		var fc: Vector2i = final_cell["cell"]
		if s.in_bounds(fc) and not s.blocked(fc):
			var t = s.unit_at(fc)
			if t:
				skill_push = true
				push(t, final_cell["mv"], final_cell["dist"])
				skill_push = false
				if s.unit_at(fc) == null: land = fc
			else:
				land = fc
	if not u.alive: return   # 死在哪一格就留在哪一格
	ev.append({"t": "surf_land", "uid": u.uid, "to": land})
	if land != prev:
		if prev != null: leave(u, prev)
		u.pos = land
		if _land_check(u, prev if prev != null else start): return    # 冲到最后一格是坑洞 / 裂地板：照常掉下去
		if u.alive: enter(u, land)
	u.pos = land

# ---------------------------------------------------------------- 积木：选点规则（skill_fx 的 target）
func _targeter(u, sk: Dictionary, kind: String) -> Array:
	var out := []
	var t: Dictionary = sk.get("target", {})
	match kind:
		"beside_burning_enemy":
			# 吸火：燃烧的敌人旁边能落脚的格子（victim = 选中的敌人）
			var seen := {}
			for e in s.alive_units("enemy"):
				if e.burn <= 0: continue
				for d in D4:
					var c: Vector2i = e.pos + d
					if s.is_free(c) and not seen.has([c, e.uid]):
						seen[[c, e.uid]] = true
						out.append({"cell": c, "dir": d * -1, "victim": e.uid})
		"enemy_with_intent":
			# 恐惧：场上任意一个还会行动的敌人（40：不预告以后不再看意图）
			for e in s.alive_units("enemy"):
				if e.frozen <= 0 and e.scared <= 0 and not e.flee: out.append({"cell": e.pos, "dir": Vector2i.ZERO})
		"any_open_cell":
			for y in s.h:
				for x in s.w:
					var c := Vector2i(x, y)
					if not s.blocked(c): out.append({"cell": c, "dir": Vector2i.ZERO})
		"self_if_enemy_poisoned":
			if s.alive_units("enemy").any(func(e): return e.poison > 0):
				out.append({"cell": u.pos, "dir": Vector2i.ZERO})
		"fire_or_burning":
			# 趋光：中心必须是火焰格，或者站着燃烧的单位
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				if not s.in_bounds(c) or s.blocked(c): continue
				var o = s.unit_at(c)
				if gscene(s.g(c), "spread_fire") or (o and o.burn > 0): out.append({"cell": c, "dir": Vector2i.ZERO})
		"poisoned_to_unit":
			# 传话：两段选点。src = 菱形 4 以内中毒的单位（可以是自己），cell = 离来源菱形 3 以内的另一个单位
			for a in s.units:
				if not a.alive or a.side == "target" or a.poison <= 0 or manhattan(a.pos, u.pos) > 4: continue
				for b in s.units:
					if b == a or not b.alive or b.side == "target" or manhattan(a.pos, b.pos) > 3: continue
					out.append({"cell": b.pos, "dir": Vector2i.ZERO, "src": a.pos})
		"cloud_drag":
			# 牵云：两段选点。src = 一格乌云，cell = 它要挪到的格子（方向 × 1 或 2 格）
			for c in s.ground.keys():
				if not gprop(s.g(c), "cloud"): continue
				for d in D4:
					for k in [1, 2]:
						var to: Vector2i = c + d * k
						if s.in_bounds(to): out.append({"cell": to, "dir": d, "src": c, "dist": k})
		"ally_other":
			# 顺风：范围内的一个队友（不含自己）
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				var o = s.unit_at(c)
				if o and o != u and o.alive and o.side == u.side: out.append({"cell": c, "dir": dominant(c - u.pos)})
		"grass":
			# 结籽：范围内的一格草（低草、高草、荆棘）
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				if s.in_bounds(c) and s.g(c) in GRASS: out.append({"cell": c, "dir": Vector2i.ZERO})
		"enemy_on_grass":
			# 缠根：范围内站在草上的敌人
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				var o = s.unit_at(c)
				if o and o.alive and o.side == "enemy" and s.g(c) in GRASS: out.append({"cell": c, "dir": Vector2i.ZERO})
		"gas":
			# 吹散：范围内的一格雾、毒雾、乌云
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				if s.in_bounds(c) and s.g(c) in GAS: out.append({"cell": c, "dir": dominant(c - u.pos)})
		"burrow":
			# 钻洞：范围内挨着坑洞 / 裂地板的空格
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				if not s.is_free(c) or gprop(s.g(c), "fall"): continue
				if D4.any(func(d): return s.in_bounds(c + d) and (gprop(s.g(c + d), "fall") or gprop(s.g(c + d), "crack"))):
					out.append({"cell": c, "dir": Vector2i.ZERO})
		"crack":
			# 踩塌：范围内的一格裂地板
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				if s.in_bounds(c) and gprop(s.g(c), "crack"): out.append({"cell": c, "dir": Vector2i.ZERO})
		"unit_other":
			# 换位：范围内的另一个单位（敌我都行，目标物不行）
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				var o = s.unit_at(c)
				if o and o != u and o.alive and o.side != "target": out.append({"cell": c, "dir": Vector2i.ZERO})
		"adjacent_free":
			# 替身：范围内能放东西的空格（场上替身没满时）
			if s.units.filter(func(o): return o.alive and o.kind == "decoy").size() < prm("decoy_max"):
				for p in t.get("cells", []):
					var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
					if s.is_free(c) and not gprop(s.g(c), "fall"): out.append({"cell": c, "dir": Vector2i.ZERO})
		"decoy":
			# 爆棉：范围内的一个替身布偶
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				var o = s.unit_at(c)
				if o and o.alive and o.kind == "decoy": out.append({"cell": c, "dir": Vector2i.ZERO})
		"enemy_intent":
			# 傀儡：范围内会攻击的敌人（场上还得有别的敌人可打；对自己放的大招、逃跑者不行）
			if s.alive_units("enemy").size() >= 2:
				for p in t.get("cells", []):
					var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
					var o = s.unit_at(c)
					var osk := EnemyAI.skill_now(o) if o and o.alive and o.side == "enemy" else ""
					if osk != "" and not o.flee and o.charmed <= 0 and EnemyAI.intent_shape(osk) != "self":
						out.append({"cell": c, "dir": Vector2i.ZERO})
		"enemy":
			# 困泡：范围内的一个敌人
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				var o = s.unit_at(c)
				if o and o.alive and o.side == "enemy": out.append({"cell": c, "dir": Vector2i.ZERO})
		"track":
			# 调头、脱轨：范围内的一格玩具轨道
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				if s.in_bounds(c) and s.g(c).begins_with("玩具轨道"): out.append({"cell": c, "dir": Vector2i.ZERO})
		"dash":
			# 冲刺：四个方向各一个落点（撞上单位 = 点那个单位；一步都走不了、前面也没人的方向不能选）
			for d in D4:
				var r := _dash_path(u, d)
				if r["hit"] != null: out.append({"cell": r["hit"].pos, "dir": d})
				elif r["path"].size() > 0: out.append({"cell": r["path"][-1], "dir": d})
		"ally":
			# 护蜡：范围内的一个队友（target.cells 含 [0,0] 就能选自己）
			for p in t.get("cells", []):
				var c: Vector2i = u.pos + Vector2i(int(p[0]), int(p[1]))
				var o = s.unit_at(c)
				if o and o.alive and o.side == u.side: out.append({"cell": c, "dir": Vector2i.ZERO})
		var bad: push_error("未知的选点规则：" + str(bad))
	return out

# ---------------------------------------------------------------- 积木：效果（skill_fx 的 effects，按顺序执行）
func run_op(u, sk: Dictionary, op: Dictionary, cell: Vector2i, dir: Vector2i, extra: Dictionary) -> void:
	match str(op.get("op", "attack")):
		"attack":
			# 默认的范围攻击：射击 / 抛射先发弹道，再对范围格逐格结算伤害、元素、地面、推动
			if op.get("at", "impact") == "target":
				var c2: Vector2i = cell
				_area_attack(u, sk, area(u, sk, c2, dir), c2, c2 if op.get("push_from", "") == "target" else Vector2i(-99, -99), bool(op.get("pull_first", false)))
				return
			var at := impact(u, sk, cell)
			if sk.get("type") == "射击": ev.append({"t": "projectile", "from": u.pos, "to": at, "uid": u.uid})
			elif sk.get("type") == "抛射": ev.append({"t": "lob", "from": u.pos, "to": at, "uid": u.uid})
			var cells := area(u, sk, at, dir if sk.get("target", {}).get("mode") in ["方向", "斜向"] else dominant(at - u.pos))
			# 方向类技能：推动"从远到近"以施法者为准，和点了哪一格无关
			var mode: String = sk.get("target", {}).get("mode", "格子")
			_area_attack(u, sk, cells, at, u.pos if mode in ["方向", "斜向", "自身"] else at, bool(op.get("pull_first", false)))
		"jump":
			# 跳到目标格（拍打）
			var from: Vector2i = u.pos
			leave(u, from)
			u.pos = cell
			ev.append({"t": "jump", "uid": u.uid, "from": from, "to": cell})
			enter(u, cell)
		"absorb": _absorb(u, cell, int(extra.get("victim", -1)))
		"reverse_intent":
			# 恐惧（40 §4）：目标下一次轮到时只逃离我方、不攻击
			var e = s.unit_at(cell)
			if e and e.alive and e.side == "enemy":
				e.scared = maxi(e.scared, 1)
				ev.append({"t": "fear", "uid": e.uid})
		"multiply_status":
			# 爆燃：范围里的单位某个状态 ×n
			var st: String = op.get("status", "burn")
			for a in area(u, sk, cell, dir):
				var t = s.unit_at(a["cell"])
				if t and int(t.get(st)) > 0:
					t.set(st, int(t.get(st)) * int(op.get("n", 2))); status_ev(t, st)
			if op.has("event"): ev.append({"t": op["event"], "cells": area(u, sk, cell, dir).map(func(a): return a["cell"])})
		"set_marks":
			# 众口：一次标记几格（extra.cells）
			var cells: Array = extra.get("cells", [cell])
			var uniq := []
			for c in cells:
				if c != null and not uniq.has(c): uniq.append(c)
			s.marks = uniq.slice(0, prm("marks_max"))
			ev.append({"t": "marks", "cells": s.marks})
		"status_all":
			# 众口同声：某阵营里满足条件的单位全部加状态
			for e in s.alive_units(str(op.get("side", "enemy"))):
				if op.get("when", "") != "" and not _fx_match(e, {"when": op["when"]}): continue
				if op.has("poison"): add_poison(e, int(op["poison"]))
		"surf": _surf(u, sk, dir)
		"ignite_or_place": _drop_lamp(u, cell, str(op.get("el", "火")), str(op.get("ground", "火焰")), sk["name"])
		"push_units": _push_units(u, sk, op, cell)
		"place_ground": _place_ground(u, sk, op, cell, dir)
		"transfer_poison": _pass_poison(u, extra.get("src", cell), cell)
		"swallow": _swallow(u)
		"hook": _tentacle(u, sk, cell, str(op.get("el", "水")))
		"drag_cloud": _drag_cloud(u, extra.get("src", cell), dir, int(extra.get("dist", 1)))
		"shatter": _shatter(u, sk, cell, dir, extra)
		"status": _op_status(u, op, cell)
		"shield": _op_shield(u, op, cell)
		"overgrow": _overgrow(u)
		"entangle": _entangle(u, op, cell)
		"harvest": _harvest(u, cell)
		"tailwind": _tailwind(u, op, cell)
		"sweep_gas": _sweep_gas(u, cell, dir, int(op.get("n", 2)))
		"scatter": _scatter(u, cell, int(op.get("n", 2)))
		"dash": _dash(u, sk, dir)
		"lay_track": _lay_track(u, sk, cell, dir)
		"flip_track": _flip_track(u, cell)
		"derail": _derail(u, cell, int(op.get("n", 2)))
		"reverse_area":
			# 汽笛（40 §4）：范围里的敌人全部恐惧——下一次轮到时只逃离我方、不攻击
			var cells := area(u, sk, cell, dir).map(func(a): return a["cell"])
			ev.append({"t": "area", "cells": cells, "el": "", "center": u.pos, "skill": sk["name"], "uid": u.uid})
			for c in cells:
				var e = s.unit_at(c)
				if e and e.alive and e.side == "enemy":
					e.scared = maxi(e.scared, 1)
					ev.append({"t": "fear", "uid": e.uid})
		"bubble_trap": _bubble_trap(u, cell, 1 + prm("trap_bonus"))
		"bubble_shield": _bubble_shield(u, sk, cell)
		"team_shield":
			# 大泡泡：全队 +1 护盾，每人最多存 cap 点
			var cap := int(op.get("cap", 2))
			var cells := []
			for a in s.alive_units(u.side):
				if a.shield >= cap: continue
				a.shield += 1
				status_ev(a, "shield")
				cells.append(a.pos)
			ev.append({"t": "area", "cells": cells, "el": "水", "center": u.pos, "skill": sk["name"], "uid": u.uid})
		"soap": _soap(u, sk, cell, dir)
		"pry": _pry(u, sk, cell, dir)
		"collapse":
			ev.append({"t": "area", "cells": [cell], "el": "", "center": cell, "skill": sk["name"], "uid": u.uid})
			_crack(cell)
		"swap": _swap(u, cell)
		"pillow":
			var t = s.unit_at(cell)
			if t and t.alive and t.side != "target":
				var dmg := int(Data.hits_of(sk)[0]) + (1 if t.poison > 0 or t.burn > 0 or t.chill > 0 or t.frozen > 0 else 0)
				ev.append({"t": "area", "cells": [cell], "el": "", "center": cell, "skill": sk["name"], "uid": u.uid})
				ev.append({"t": "hit", "uid": t.uid, "cell": cell, "el": "", "by": u.uid})
				damage(t, dmg + atk_bonus(u, t, dmg), "物理")
		"decoy": _decoy(u, sk, cell)
		"burst_decoy":
			var t = s.unit_at(cell)
			if t and t.alive and t.kind == "decoy": _burst_decoy(u, t)
		"mend": _mend(u, sk, cell)
		"link":
			var t = s.unit_at(cell)
			if t and t.alive and t.side == u.side and t != u:
				for k in s.thread.keys():
					if int(s.thread[k]) == u.uid: s.thread.erase(k)     # 同时只连一个
				s.thread[t.uid] = u.uid
				ev.append({"t": "area", "cells": [cell, u.pos], "el": "", "center": cell, "skill": sk["name"], "uid": u.uid})
				passive_ev("线连", u.uid, cell)
		"puppet":
			# 傀儡（40 §4）：目标下一次轮到时不走，用它的攻击打离它最近的另一个敌人
			var e = s.unit_at(cell)
			if e and e.alive and e.side == "enemy":
				var best = null
				for o in s.alive_units("enemy"):
					if o == e: continue
					if best == null or manhattan(o.pos, e.pos) < manhattan(best.pos, e.pos): best = o
				if best != null:
					e.charmed = maxi(e.charmed, 1)
					ev.append({"t": "area", "cells": [cell, best.pos], "el": "", "center": cell, "skill": sk["name"], "uid": u.uid})
					ev.append({"t": "fear", "uid": e.uid})
		var bad: push_error("未知的效果积木：" + str(bad))

# ---------------------------------------------------------------- 20 的新怪物
## 碎冰（冰柜雪人）：目标冻结时打碎冰（这一下不被冰挡掉）+ shatter_bonus；否则就是普通的近战
func _shatter(u, sk: Dictionary, cell: Vector2i, dir: Vector2i, extra: Dictionary) -> void:
	var t = s.unit_at(cell)
	if t == null or not t.alive or t.frozen <= 0:
		run_op(u, sk, {"op": "attack"}, cell, dir, extra)
		return
	ev.append({"t": "area", "cells": [cell], "el": "霜", "center": cell, "skill": sk["name"], "uid": u.uid})
	t.frozen = 0
	ev.append({"t": "thaw", "uid": t.uid, "cell": cell, "kind": "碎冰"})
	status_ev(t, "thaw")
	passive_ev("碎冰", u.uid, cell)
	if prm("shatter_bonus") > 2: relic_ev("r_ice_hammer", cell)
	_break_ice(t)
	var dmg := int(Data.hits_of(sk)[0]) + prm("shatter_bonus")
	ev.append({"t": "hit", "uid": t.uid, "cell": cell, "el": "", "by": u.uid})
	damage(t, dmg + atk_bonus(u, t, dmg), "物理")
	_crack(cell)

## status：给选中格的单位上状态（rooted = 定身几轮；凝固再 +1）。蜡对它不触发反应的单位不受定身
func _op_status(u, op: Dictionary, cell: Vector2i) -> void:
	var t = s.unit_at(cell)
	if t == null or not t.alive or t.side == "target": return
	if op.has("rooted") and not "蜡" in unit_rule(t).get("reaction_immune", []):
		var n := int(op["rooted"]) + (1 if unit_has_passive(u, "set_harder") else 0)
		t.rooted = maxi(t.rooted, n)
		status_ev(t, "rooted")

## shield：选中格的队友 +n 护盾，可以顺带定身（护蜡）
func _op_shield(u, op: Dictionary, cell: Vector2i) -> void:
	var t = s.unit_at(cell)
	if t == null or not t.alive or t.side != u.side: return
	ev.append({"t": "area", "cells": [cell], "el": "蜡", "center": cell, "skill": "护蜡", "uid": u.uid})
	t.shield += int(op.get("n", 1))
	status_ev(t, "shield")
	if int(op.get("rooted", 0)) > 0 and not "蜡" in unit_rule(t).get("reaction_immune", []):
		t.rooted = maxi(t.rooted, int(op["rooted"]))
		status_ev(t, "rooted")

# ---------------------------------------------------------------- 策划案 20 第 2 批：种子娃娃、纸风车
const GRASS := ["低草", "高草", "荆棘"]
const GAS := ["雾", "毒雾", "乌云"]

## 疯长：全场低草 → 高草；每片荆棘向上下左右的空地、低草、高草蔓延一次（同时生效）
func _overgrow(u) -> void:
	var grow := []
	var spread := {}
	for c in s.ground.keys():
		match s.g(c):
			"低草": grow.append(c)
			"荆棘":
				for d in D4:
					var n: Vector2i = c + d
					if s.in_bounds(n) and not s.solid(n) and not s.blocked(n) and s.g(n) in ["", "低草", "高草"]: spread[n] = true
	ev.append({"t": "area", "cells": grow + spread.keys(), "el": "草", "center": u.pos, "skill": "疯长", "uid": u.uid})
	for c in grow: set_ground(c, "高草", "疯长")
	for c in spread.keys(): set_ground(c, "荆棘", "疯长")

## 缠根：选中的敌人和与它相连（上下左右、都站在草上）的敌人全部定身 n 轮（牵牛花 +1）
func _entangle(u, op: Dictionary, cell: Vector2i) -> void:
	var t = s.unit_at(cell)
	if t == null or t.side != "enemy" or not s.g(cell) in GRASS: return
	var n := int(op.get("n", 2)) + prm("entangle_bonus")
	if prm("entangle_bonus") > 0: relic_ev("r_morning_glory", cell)
	var todo := [t]
	var seen := {t.uid: true}
	var cells := []
	while todo.size():
		var e = todo.pop_front()
		cells.append(e.pos)
		for d in D4:
			var o = s.unit_at(e.pos + d)
			if o and o.alive and o.side == "enemy" and not seen.has(o.uid) and s.g(o.pos) in GRASS:
				seen[o.uid] = true; todo.append(o)
	ev.append({"t": "area", "cells": cells, "el": "草", "center": cell, "skill": "缠根", "uid": u.uid})
	for c in cells:
		var e = s.unit_at(c)
		if e:
			e.rooted = maxi(e.rooted, n)
			status_ev(e, "rooted")

## 结籽：收割一格草，种子娃娃和相邻的队友各回 1 血
func _harvest(u, cell: Vector2i) -> void:
	if not s.g(cell) in GRASS: return
	set_ground(cell, "", "结籽")
	var hs := [u]
	for d in D4:
		var o = s.unit_at(u.pos + d)
		if o and o.alive and o.side == u.side: hs.append(o)
	for h in hs: heal(h, 1)

## 顺风：把队友顺着施法者 → 它的方向推 n 格，撞上东西不受伤
func _tailwind(u, op: Dictionary, cell: Vector2i) -> void:
	var t = s.unit_at(cell)
	if t == null or t == u or t.side != u.side: return
	ev.append({"t": "area", "cells": [cell], "el": "风", "center": cell, "skill": "顺风", "uid": u.uid})
	soft_push = true
	skill_push = true
	push(t, dominant(cell - u.pos), int(op.get("n", 2)))
	skill_push = false
	soft_push = false

## 把一格气体（雾、毒雾、乌云）顺着 d 挪 n 格：挡住就停在障碍前；落点不是空地就散掉。返回落点（散掉 = (-1,-1)）
func _move_gas(c: Vector2i, d: Vector2i, n: int, why: String) -> Vector2i:
	var gname := s.g(c)
	var left := int(s.gtime.get(c, s.dur(gname)))
	set_ground(c, "", why)
	var at := c
	for i in n:
		var to := at + d
		if not s.in_bounds(to) or s.solid(to) or s.blocked(to): break
		at = to
	if at == c or s.g(at) == "" or s.g(at) in GAS:
		set_ground(at, gname, why, left)
		return at
	return Vector2i(-1, -1)

## 卷走：方向上相邻格起 3 格里的气体顺风挪 n 格（晴天娃娃 +1），从下风处先挪
func _sweep_gas(u, cell: Vector2i, dir: Vector2i, n: int) -> void:
	if dir == Vector2i.ZERO: return
	n += prm("sweep_bonus")
	if prm("sweep_bonus") > 0: relic_ev("r_teru_teru", u.pos)
	var cells := []
	for k in range(1, 4):
		var c: Vector2i = u.pos + dir * k
		if s.in_bounds(c) and s.g(c) in GAS: cells.append(c)
	cells.reverse()
	ev.append({"t": "area", "cells": cells.duplicate(), "el": "风", "center": cell, "skill": "卷走", "uid": u.uid})
	for c in cells: _move_gas(c, dir, n, "卷走")

## 吹散：一格气体往远离施法者的方向吹 n 格；毒雾落到单位头上，它立刻中毒 1 层
func _scatter(u, cell: Vector2i, n: int) -> void:
	if not s.g(cell) in GAS: return
	var gname := s.g(cell)
	var d := dominant(cell - u.pos)
	ev.append({"t": "area", "cells": [cell], "el": "风", "center": cell, "skill": "吹散", "uid": u.uid})
	var at := _move_gas(cell, d, n, "吹散")
	if at != Vector2i(-1, -1) and gname == "毒雾":
		var o = s.unit_at(at)
		if o and o.alive and o.side != "target": add_poison(o, 1)

## 敌方回合开始（dot_phase 开头）：光合、落地生根
func grass_phase() -> void:
	var ph = holder("photosynth")
	if ph != null:
		var amt := 1 + prm("photo_bonus")
		for h in s.alive_units("hero"):
			if h != ph and s.g(h.pos) in GRASS and h.hp < h.max_hp:
				passive_ev("光合", ph.uid, h.pos)
				heal(h, amt)
				if prm("photo_bonus") > 0: relic_ev("r_shower_head", h.pos)
	for g in s.alive_units("hero"):
		if not unit_has_passive(g, "settle") or g.moved: continue
		passive_ev("落地生根", g.uid, g.pos)
		var cells := []
		for d in D4 + DG:
			var c: Vector2i = g.pos + d
			if s.in_bounds(c) and not s.solid(c) and not s.blocked(c) and s.g(c) == "": cells.append(c)
		for c in cells: set_ground(c, "低草", "落地生根")
		for d in D4:
			var o = s.unit_at(g.pos + d)
			if o and o.alive and o.side == "enemy" and o.rooted < 1:
				o.rooted = 1
				status_ev(o, "rooted")

## 我方回合开始：根须（站在草上回 1 血）
func root_heal() -> void:
	for h in s.alive_units("hero"):
		if unit_has_passive(h, "grass_root") and s.g(h.pos) in GRASS and h.hp < h.max_hp:
			passive_ev("根须", h.uid, h.pos)
			heal(h, 1)

# ---------------------------------------------------------------- 策划案 20 第 3 批：铁皮小火车、泡泡
## 冲刺的路线：从相邻格起一直走，直到下一格出界 / 挡住 / 有单位 / 是坑。返回 {path: 走过的格子, hit: 撞上的单位或 null}
func _dash_path(u, d: Vector2i) -> Dictionary:
	var path := []
	var c: Vector2i = u.pos
	for i in s.w + s.h:
		var to: Vector2i = c + d
		if not s.in_bounds(to) or s.blocked(to): break
		var o = s.unit_at(to)
		if o != null: return {"path": path, "hit": o}
		if gprop(s.g(to), "fall") and not unit_has_prop(u, "flying"): break
		path.append(to)
		c = to
	return {"path": path, "hit": null}

## 冲刺（20 §4.5）：一直开到撞上东西。路过的格子不结算，只在终点走进；撞上单位 2 伤害（发条钥匙 +1）并推 1 格。
## 车厢：出发前相邻的队友（先北后东南西，锡兵乘客 2 个）跟到终点旁边的空格
func _dash(u, sk: Dictionary, d: Vector2i) -> void:
	if d == Vector2i.ZERO: return
	var r := _dash_path(u, d)
	var riders := []
	if unit_has_passive(u, "carriage"):
		for dd in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			var o = s.unit_at(u.pos + dd)
			if o and o.alive and o.side == u.side and o != r["hit"] and riders.size() < 1 + prm("carriage_bonus"): riders.append(o)
	var path: Array = r["path"]
	if path.size():
		var from: Vector2i = u.pos
		leave(u, from)
		if not u.alive: return
		u.pos = path[-1]
		u.facing = d
		ev.append({"t": "move", "uid": u.uid, "path": [from] + path})
		enter(u, u.pos)
		if not u.alive: return
		# 车厢：乘客落到小火车身后 / 两边的空格
		var spots := [u.pos - d, u.pos + Vector2i(d.y, -d.x), u.pos + Vector2i(-d.y, d.x)]
		for a in riders:
			if not a.alive: continue
			for c in spots:
				if not s.is_free(c) or gprop(s.g(c), "fall"): continue
				var af: Vector2i = a.pos
				leave(a, af)
				if not a.alive: break
				a.pos = c
				ev.append({"t": "jump", "uid": a.uid, "from": af, "to": c})
				enter(a, c)
				passive_ev("车厢", u.uid, c)
				spots.erase(c)
				break
		if riders.size() > 1: relic_ev("r_tin_passengers", u.pos)
	var t = r["hit"]
	if t == null or not t.alive: return
	var dmg := int(Data.hits_of(sk)[0]) + prm("dash_bonus")
	if prm("dash_bonus") > 0: relic_ev("r_windup_key", t.pos)
	ev.append({"t": "area", "cells": [t.pos], "el": "", "center": t.pos, "skill": sk["name"], "uid": u.uid})
	ev.append({"t": "hit", "uid": t.uid, "cell": t.pos, "el": "", "by": u.uid})
	damage(t, dmg + atk_bonus(u, t, dmg), "物理")
	if t.alive:
		skill_push = true
		push(t, d, 1)
		skill_push = false

## 箭头方向的玩具轨道名
static func track_name(d: Vector2i) -> String:
	if d == Vector2i(0, -1): return "玩具轨道↑"
	if d == Vector2i(1, 0): return "玩具轨道→"
	if d == Vector2i(-1, 0): return "玩具轨道←"
	return "玩具轨道↓"

## 玩具轨道的方向（没箭头的老轨道 = 往下）
func track_dir(c: Vector2i) -> Vector2i:
	var d = s.tdef(s.g(c)).get("conveyor", [0, 1])
	return Vector2i(int(d[0]), int(d[1]))

## 铺轨：范围里的空地铺上朝施法方向的玩具轨道（道岔：多 1 格）
func _lay_track(u, sk: Dictionary, cell: Vector2i, dir: Vector2i) -> void:
	if dir == Vector2i.ZERO: dir = dominant(cell - u.pos)
	var cells := []
	for a in area(u, sk, cell, dir):
		var c: Vector2i = a["cell"]
		if s.g(c) == "" and not s.solid(c) and not s.blocked(c): cells.append(c)
	ev.append({"t": "area", "cells": cells, "el": "", "center": u.pos, "skill": sk["name"], "uid": u.uid})
	if sk.get("_mod", {}).has("extend"): relic_ev("r_switch_track", u.pos)
	for c in cells: set_ground(c, track_name(dir), sk["name"])

## 和 c 相连（上下左右）的一整段轨道；same_dir = 只要同方向的
func _track_run(c: Vector2i, same_dir: bool) -> Array:
	var gname := s.g(c)
	var out := [c]
	var todo := [c]
	var seen := {c: true}
	while todo.size():
		var x: Vector2i = todo.pop_front()
		for d in D4:
			var n: Vector2i = x + d
			if seen.has(n) or not s.in_bounds(n): continue
			var g := s.g(n)
			if not g.begins_with("玩具轨道") or (same_dir and track_dir(n) != track_dir(c)): continue
			seen[n] = true
			out.append(n); todo.append(n)
	return out

## 调头：相连的同方向轨道全部掉头
func _flip_track(u, cell: Vector2i) -> void:
	if not s.g(cell).begins_with("玩具轨道"): return
	var run := _track_run(cell, true)
	var nd := track_dir(cell) * -1
	ev.append({"t": "area", "cells": run, "el": "", "center": cell, "skill": "调头", "uid": u.uid})
	for c in run: set_ground(c, track_name(nd), "调头")

## 脱轨：相连的整段轨道收掉，上面的单位各受 n 点，被推向轨道方向的右手边
func _derail(u, cell: Vector2i, n: int) -> void:
	if not s.g(cell).begins_with("玩具轨道"): return
	var run := _track_run(cell, false)
	var hits := []
	for c in run:
		var t = s.unit_at(c)
		var d := track_dir(c)
		if t and t.side != "target": hits.append([t, Vector2i(-d.y, d.x)])
	ev.append({"t": "area", "cells": run, "el": "", "center": cell, "skill": "脱轨", "uid": u.uid})
	for c in run: set_ground(c, "", "脱轨")
	for h in hits:
		var t = h[0]
		if not t.alive: continue
		ev.append({"t": "hit", "uid": t.uid, "cell": t.pos, "el": "", "by": u.uid})
		damage(t, n + atk_bonus(u, t, n), "物理")
		if t.alive:
			skill_push = true
			push(t, h[1], 1)
			skill_push = false

## 困泡（20 §4.6）：把敌人困进泡泡 n 轮，规则同冻结（不能动、不能行动、意图取消、下一次受伤挡掉）
func _bubble_trap(u, cell: Vector2i, n: int) -> void:
	var t = s.unit_at(cell)
	if t == null or not t.alive or t.side != "enemy": return
	ev.append({"t": "area", "cells": [cell], "el": "水", "center": cell, "skill": "困泡", "uid": u.uid})
	if n > 1: relic_ev("r_rainbow_film", cell)
	t.frozen = maxi(t.frozen, n)
	t.bubbled = true
	t.chill = 0
	if not t.intent.is_empty():
		t.intent = {}
		ev.append({"t": "intent_cancel", "uid": t.uid})
	status_ev(t, "frozen")

## 冰 / 泡泡被打破以后：困泡的破泡效果、冰棱。连锁里破过泡的敌人不会再被连泡困回去
func _break_ice(u) -> void:
	pop_depth += 1
	_pop(u)
	_shards(u)
	pop_depth -= 1
	if pop_depth == 0: pop_seen.clear()

## 泡泡破了（困泡的敌人受伤）：浮起 = 它变潮湿、四周空地变泡沫；连泡 = 相邻另一个敌人被困 1 轮
func _pop(u) -> void:
	if not u.bubbled: return
	u.bubbled = false
	pop_seen[u.uid] = true
	if u.side != "enemy" or not u.alive: return
	var fl = holder("float_bubble")
	if fl != null:
		passive_ev("浮起", fl.uid, u.pos)
		if not u.wet:
			u.wet = true; status_ev(u, "wet")
		for d in D4:
			var c: Vector2i = u.pos + d
			if s.in_bounds(c) and s.g(c) == "" and s.is_free(c): set_ground(c, "泡沫", "浮起")
	var ch = holder("chain_bubble")
	if ch != null:
		for d in D4 + DG:
			var e = s.unit_at(u.pos + d)
			if e and e.alive and e.side == "enemy" and e.frozen <= 0 and not pop_seen.has(e.uid):
				passive_ev("连泡", ch.uid, e.pos)
				_bubble_trap(ch, e.pos, 1)
				break

## 泡泡盾：队友 +1 护盾（肥皂盒 +2），四周没人的空地变泡沫
func _bubble_shield(u, sk: Dictionary, cell: Vector2i) -> void:
	var t = s.unit_at(cell)
	if t == null or not t.alive or t.side != u.side: return
	var cells := [cell]
	for d in D4:
		var c: Vector2i = cell + d
		if s.in_bounds(c) and s.g(c) == "" and s.is_free(c): cells.append(c)
	ev.append({"t": "area", "cells": cells, "el": "水", "center": cell, "skill": sk["name"], "uid": u.uid})
	t.shield += 1 + prm("bubble_shield_bonus")
	if prm("bubble_shield_bonus") > 0: relic_ev("r_soap_dish", cell)
	status_ev(t, "shield")
	for c in cells.slice(1): set_ground(c, "泡沫", sk["name"])

## 肥皂水：周围 8 格站在泡沫上的敌人各被推离 1 格（在泡沫上会一路滑），潮湿。斜角上的往左右推
func _soap(u, sk: Dictionary, cell: Vector2i, dir: Vector2i) -> void:
	var cells := area(u, sk, cell, dir).map(func(a): return a["cell"])
	ev.append({"t": "area", "cells": cells, "el": "水", "center": u.pos, "skill": sk["name"], "uid": u.uid})
	var who := []
	for c in cells:
		var e = s.unit_at(c)
		if e and e.alive and e.side == "enemy" and s.g(c) == "泡沫": who.append(e)
	who.sort_custom(func(a, b): return manhattan(a.pos, u.pos) > manhattan(b.pos, u.pos))
	for e in who:
		if not e.alive: continue
		element_unit(e, "水")
		if not e.alive: continue
		skill_push = true
		push(e, dominant(e.pos - u.pos), 1)
		skill_push = false

# ---------------------------------------------------------------- 策划案 20 第 4 批：牙仙、缝线布偶
## 撬地板：范围里空地变裂地板，已经是裂地板的塌成坑洞（牙线：3×3）
func _pry(u, sk: Dictionary, cell: Vector2i, dir: Vector2i) -> void:
	var cells := area(u, sk, cell, dir).map(func(a): return a["cell"])
	ev.append({"t": "area", "cells": cells, "el": "", "center": cell, "skill": sk["name"], "uid": u.uid})
	if sk.get("_mod", {}).has("square"): relic_ev("r_floss", cell)
	for c in cells:
		if gprop(s.g(c), "crack"): _crack(c)
		elif s.g(c) == "" and not s.solid(c) and not s.blocked(c): set_ground(c, "裂地板", sk["name"])

## 换位：和另一个单位交换位置；换过去的格子按落地结算（裂地板塌、坑洞掉）
func _swap(u, cell: Vector2i) -> void:
	var t = s.unit_at(cell)
	if t == null or t == u or not t.alive or t.side == "target": return
	var a: Vector2i = u.pos
	leave(u, a); leave(t, cell)
	if not u.alive or not t.alive: return
	u.pos = cell; t.pos = a
	ev.append({"t": "jump", "uid": u.uid, "from": a, "to": cell})
	ev.append({"t": "jump", "uid": t.uid, "from": cell, "to": a})
	for p in [[t, cell], [u, a]]:
		var w = p[0]
		if not w.alive: continue
		if _land_check(w, p[1]): continue
		enter(w, w.pos)

## 替身：相邻空格放一个替身布偶（填充物 3 血）
func _decoy(u, sk: Dictionary, cell: Vector2i) -> void:
	if not s.is_free(cell): return
	if s.units.filter(func(o): return o.alive and o.kind == "decoy").size() >= prm("decoy_max"): return
	var k := s.add_unit("decoy", "target", cell)
	k.hp = 3 if unit_has_passive(u, "stuffing") else int(OBJ.get("decoy", {}).get("hp", 2))
	k.max_hp = k.hp; k.move = 0
	if prm("decoy_max") > 2: relic_ev("r_button_eyes", cell)
	ev.append({"t": "summon", "uid": k.uid, "cell": cell, "kind": "decoy", "from": u.uid, "why": "object"})

## 爆棉：替身炸开，周围 8 格各 burst_dmg 点爆炸（火药棉 +1），可燃的地形点燃
func _burst_decoy(u, d) -> void:
	var c: Vector2i = d.pos
	var cells := []
	for dd in D4 + DG:
		if s.in_bounds(c + dd): cells.append(c + dd)
	ev.append({"t": "explode", "cell": c, "cells": cells})
	kill(d)
	if prm("burst_dmg") > 2: relic_ev("r_gunpowder_cotton", c)
	for x in cells:
		var t = s.unit_at(x)
		if t and t.alive: damage(t, prm("burst_dmg"), "爆炸")
		if gprop(s.g(x), "flammable"): element_ground(x, "火")

## 缝补：相邻队友回 1 血（每场每人 mend_max 次；针脚再给 1 护盾）
func _mend(u, sk: Dictionary, cell: Vector2i) -> void:
	var t = s.unit_at(cell)
	if t == null or not t.alive or t.side != u.side or t == u: return
	var n := int(s.mends.get(t.uid, 0))
	if n >= prm("mend_max"):
		ev.append({"t": "immune", "uid": t.uid, "kind": "缝补"})
		return
	s.mends[t.uid] = n + 1
	if prm("mend_max") > 3: relic_ev("r_rainbow_thread", cell)
	ev.append({"t": "area", "cells": [cell], "el": "", "center": cell, "skill": sk["name"], "uid": u.uid})
	heal(t, 1)
	if unit_has_passive(u, "stitch"):
		t.shield += 1
		passive_ev("针脚", u.uid, cell)
		status_ev(t, "shield")

# ---------------------------------------------------------------- 12 第 3.7 节的新技能
## ignite_or_place（垂灯）：选中格先按元素 el 结算地面反应（毒雾 / 毒池爆炸、水洼变雾、草点燃）；没有反应的地面直接换成 ground。
## 格上有单位而且最后是 ground，按走进结算（叠燃烧）
func _drop_lamp(u, c: Vector2i, el := "火", gname := "火焰", why := "垂灯") -> void:
	ev.append({"t": "lob", "from": u.pos, "to": c, "uid": u.uid})
	ev.append({"t": "area", "cells": [c], "el": el, "center": c, "skill": why, "uid": u.uid})
	var before := s.g(c)
	var n0 := ev.size()
	element_ground(c, el)
	var changed := ev.slice(n0).any(func(e): return e["t"] in ["ground", "explode"])
	if not changed: set_ground(c, gname, why)
	elif before != gname and s.g(c) != gname: return
	var t = s.unit_at(c)
	if t and s.g(c) == gname: enter(t, c)

## push_units：推一批单位 1 格。cells = area（技能范围，方向读范围格的 move；趋光）/ adjacent（上下左右，方向向外；啸叫）。
## skill_push = 算不算施法者技能本身的推拉（涟漪只认这个）
func _push_units(u, sk: Dictionary, op: Dictionary, c: Vector2i) -> void:
	var who := []
	var shown := []
	var center := c
	if op.get("cells", "area") == "adjacent":
		center = u.pos
		for d in D4:
			var t = s.unit_at(u.pos + d)
			if t and t.side != "target": who.append([t, d])
		shown = D4.map(func(d): return u.pos + d).filter(func(x): return s.in_bounds(x))
	else:
		var cells := area(u, sk, c, Vector2i(0, -1))
		shown = cells.map(func(a): return a["cell"])
		for a in cells:
			var t = s.unit_at(a["cell"])
			if t and t.side != "target": who.append([t, a["mv"]])
	ev.append({"t": "area", "cells": shown, "el": op.get("el", ""), "center": center, "skill": sk["name"], "uid": u.uid})
	var sp: bool = op.get("skill_push", false)
	if sp: skill_push = true
	for w in who:
		if w[0].alive: push(w[0], w[1], int(op.get("dist", 1)))
	if sp: skill_push = false

## place_ground：生成地形（不是元素攻击）。cells = target（选中的一格；吐息）/ area（技能范围；雨幕）。
## only_on = 只在这些地面上生成；explode_on = 落在带这个场景效果的格子上（火焰）时直接爆炸
func _place_ground(u, sk: Dictionary, op: Dictionary, c: Vector2i, dir: Vector2i) -> void:
	var gname: String = op["ground"]
	var cells: Array
	var center := c
	if op.get("cells", "target") == "area":
		cells = area(u, sk, c, dir).map(func(a): return a["cell"])
		center = u.pos
	else:
		cells = [c]
	ev.append({"t": "area", "cells": cells, "el": op.get("el", ""), "center": center, "skill": sk["name"], "uid": u.uid})
	for x in cells:
		if op.has("explode_on") and gscene(s.g(x), str(op["explode_on"])):
			explode(x)
			continue
		if op.has("only_on") and (s.blocked(x) or not (s.g(x) in op["only_on"])): continue
		if op.get("free_only", false) and (s.unit_at(x) != null or s.blocked(x)): continue
		set_ground(x, gname, sk["name"])
		var t = s.unit_at(x)
		if t: enter(t, x)

## 传话：来源的中毒全部挪给去向；加到 5 层立刻毒爆一次（回到 1 层），多出来的作废
func _pass_poison(u, from: Vector2i, to: Vector2i) -> void:
	var a = s.unit_at(from)
	var b = s.unit_at(to)
	if a == null or b == null or a == b or a.poison <= 0: return
	var n: int = a.poison
	ev.append({"t": "lob", "from": from, "to": to, "uid": u.uid})
	a.poison = 0
	status_ev(a, "poison")
	if b.side == "target": return
	b.poison += n
	status_ev(b, "poison")
	if b.poison >= prm("poison_burst_at"): poison_burst(b)

## 咽下：周围 3×3 的毒雾 → 空地、毒池 → 水洼，队友的中毒清掉；每吸一份，自己中毒 +1（逐层加，到 5 层就毒爆）
func _swallow(u) -> void:
	var cells := []
	for d in [Vector2i.ZERO] + D4 + DG:
		var c: Vector2i = u.pos + d
		if s.in_bounds(c): cells.append(c)
	ev.append({"t": "area", "cells": cells, "el": "毒", "center": u.pos, "skill": "咽下", "uid": u.uid})
	var n := 0
	for c in cells:
		match s.g(c):
			"毒雾": set_ground(c, "", "咽下"); n += 1
			"毒池": set_ground(c, "水洼", "咽下"); n += 1
		var t = s.unit_at(c)
		if t and t != u and t.side == u.side and t.poison > 0:
			t.poison = 0
			status_ev(t, "poison")
			n += 1
	for i in n:
		if u.alive: add_poison(u, 1)

## 触须：打中路上第一个单位，先吃一次水攻，再沿直线拉向施法者（P4-B 之前最多拉 pull_max 格）
func _tentacle(u, sk: Dictionary, cell: Vector2i, el := "水") -> void:
	var at := impact(u, sk, cell)
	ev.append({"t": "projectile", "from": u.pos, "to": at, "uid": u.uid})
	ev.append({"t": "area", "cells": [at], "el": el, "center": at, "skill": sk["name"], "uid": u.uid})
	var t = s.unit_at(at)
	if t:
		ev.append({"t": "hit", "uid": t.uid, "cell": at, "el": el, "by": u.uid})
		element_unit(t, el)
	element_ground(at, el)
	if t and t.alive and t.side != "target":
		var n := mini(manhattan(t.pos, u.pos) - 1, prm("pull_max"))
		if n > 0:
			skill_push = true
			push(t, dominant(u.pos - t.pos), n)
			skill_push = false

## 牵云：整片相连的乌云沿一个方向逐格平移 1~2 格。挪过去的格子原来的地面被盖掉；出界或撞上障碍的那部分消失。
## 乌云保留剩余持续时间；移到单位头上不立刻放电（等场景回合）。
func _drag_cloud(u, src: Vector2i, dir: Vector2i, dist: int) -> void:
	if not gprop(s.g(src), "cloud") or dir == Vector2i.ZERO: return
	var region := [src]
	var seen := {src: true}
	var i := 0
	while i < region.size():
		for d in D4:
			var n: Vector2i = region[i] + d
			if not seen.has(n) and gprop(s.g(n), "cloud"):
				seen[n] = true; region.append(n)
		i += 1
	ev.append({"t": "area", "cells": region.duplicate(), "el": "电", "center": src, "skill": "牵云", "uid": u.uid})
	for step in clampi(dist, 1, 2):
		# 从最前面的格子开始挪，后面的格子挪进前面腾出来的位置
		region.sort_custom(func(a, b): return a.x * dir.x + a.y * dir.y > b.x * dir.x + b.y * dir.y)
		var moved := []
		for c in region:
			var gname := s.g(c)
			var left := int(s.gtime.get(c, s.dur(gname)))
			set_ground(c, "", "牵云")
			var to: Vector2i = c + dir
			if s.blocked(to): continue
			set_ground(to, gname, "牵云")
			if s.has_dur(gname): s.gtime[to] = left
			moved.append(to)
		region = moved

# ---------------------------------------------------------------- 回合
func dot_phase() -> Array:
	actor = null; ev = []
	s.phase = "enemy"
	grass_phase()
	aura_phase()
	for u in s.units.duplicate():
		if not u.alive: continue
		if u.burn > 0 and u.kind == "decoy" and holder("tinder") != null:
			passive_ev("火绒", holder("tinder").uid, u.pos)     # 火绒（20 §4.8）：燃烧的替身不扣血，直接自爆
			_burst_decoy(holder("tinder"), u)
			continue
		if u.burn > 0:
			ev.append({"t": "burn_tick", "uid": u.uid})
			damage(u, prm("burn_tick_dmg"), "燃烧")
			u.burn -= prm("burn_decay")
			if u.alive: status_ev(u, "burn")
	var spread := []
	var family = holder("family")   # 家事：只传给敌人，每次 2 层
	for u in s.units:
		if not u.alive or u.poison <= 0 or u.frozen > 0: continue    # 冻结：中毒不结算、不传染
		ev.append({"t": "poison_tick", "uid": u.uid})
		damage(u, prm("poison_tick_dmg"), "中毒")
		var got := {}
		for n in links(u.pos):
			var o = s.unit_at(n)
			if o and o != u and not got.has(o.uid):
				if family != null and o.side != "enemy": continue
				got[o.uid] = true
				spread.append(o)
	if family != null and spread.size(): passive_ev("家事", family.uid, family.pos)
	for o in spread:
		if o.alive: add_poison(o, prm("poison_spread") * (2 if family != null else 1))
	return ev

## 光环（units.json 的 aura，15 §5）：敌方回合开始、DoT 之前结算。
## aura = {heal: n, on: [地形]}：站在这些地形上的其他同阵营单位回 n 血（霉熊的霉菌）
## aura = {stoke: n, on: [地形]}：场上所有这些地形持续时间 +n（风箱的旺火）
func aura_phase() -> void:
	# 一直潮湿（湿身词缀、排水口里的东西）：每个敌方回合开始重新变潮湿
	for u in s.units:
		if u.alive and not u.wet and unit_has_prop(u, "always_wet"):
			u.wet = true; status_ev(u, "wet")
	if prm("foe_chill") > 0:
		# 北风（22 §3）：每个敌方回合开始所有敌人冰冷（撑过场景回合，我方回合里推它们会一路滑）
		var chilled := false
		for u in s.alive_units("enemy"):
			if u.frozen > 0 or u.chill >= prm("foe_chill") + 1: continue
			u.chill = prm("foe_chill") + 1; status_ev(u, "chill"); chilled = true
		if chilled: relic_ev("r_north_wind")
	if prm("grass_regen") > 0:
		# 树屋的钥匙：站在高草里的我方单位回血
		for u in s.alive_units("hero"):
			if s.g(u.pos) == "高草" and u.hp < u.max_hp:
				relic_ev("r_treehouse_key", u.pos)
				heal(u, prm("grass_regen"))
	if prm("enemy_regen") > 0:
		for u in s.alive_units("enemy"): heal(u, prm("enemy_regen"))     # 事件规则：敌人每轮回血（16 §2）
	for a in s.units.duplicate():
		if not a.alive: continue
		var au: Dictionary = unit_rule(a).get("aura", {})
		if au.is_empty(): continue
		if au.has("stoke"):
			# 旺火（风箱，17 §3）：场上所有 on 地形持续时间 +stoke
			var fed := false
			var cells: Array = s.gtime.keys()
			cells.sort()
			for c in cells:
				if s.g(c) in au.get("on", []):
					s.gtime[c] += int(au["stoke"]); fed = true
			if fed: passive_ev(str(au.get("name", "光环")), a.uid, a.pos)
		if au.has("grow"):
			# 光合（向日葵，18 §3）：场上所有「从」地形变成「到」
			var gw: Dictionary = au["grow"]
			var gcells: Array = s.ground.keys().filter(func(c): return gw.has(s.g(c)))
			gcells.sort()
			for c in gcells: set_ground(c, str(gw[s.g(c)]), str(au.get("name", "光合")))
			if gcells.size(): passive_ev(str(au.get("name", "光环")), a.uid, a.pos)
		if not au.has("heal"): continue
		var healed := false
		for o in s.units:
			if o == a or not o.alive or o.side != a.side or o.hp >= o.max_hp: continue
			if not (s.g(o.pos) in au.get("on", [])): continue
			if not healed: passive_ev(str(au.get("name", "光环")), a.uid, a.pos); healed = true
			heal(o, int(au.get("heal", 1)))

## 敌人宣告的攻击格（相对它当前的位置）。形状读 skill_fx 的 intent（P3）
func intent_cells(e) -> Array:
	if e.intent.is_empty() or not e.alive: return []
	if e.intent.has("puppet"):
		var pt = s.unit(int(e.intent["puppet"]))     # 傀儡（20 §4.8）：改打另一个敌人
		return [pt.pos] if pt != null and pt.alive else []
	if e.intent.has("lash"):
		var lt = s.unit(int(e.intent["lash"]))       # 首领隔空出手（Flow._lash）
		return [lt.pos] if lt != null and lt.alive else []
	if e.intent.get("mimic", false): return Glitch.intent_cells(self, e)     # 复制我方的技能（26 §4）
	var d: Vector2i = e.intent["dir"]
	match EnemyAI.intent_shape(e.intent["skill"]):
		"self":
			return []      # 对自己放（19 §3）：不打格子
		"gust":
			# 全场顺风推（风筝的大风，19 §2）：标出会被吹到的我方
			return s.alive_units("hero").map(func(h): return h.pos)
		"ground":
			# 宣告时锁定的格子（开大火，17 §4）
			return e.intent.get("cells", []).filter(func(c): return s.in_bounds(c) and not s.solid(c))
		"burst":
			# 同时打技能配置里所有可点格（相对自己，15 §5）
			var out := []
			for p in EnemyAI.skill_data(e.intent["skill"]).get("target", {}).get("cells", []):
				var c: Vector2i = e.pos + Vector2i(int(p[0]), int(p[1]))
				if s.in_bounds(c) and not s.solid(c): out.append(c)
			return out
		"line", "hook":
			# 沿直线打第一个单位；射程 = 技能配置里最远的可点格
			var rng := _intent_range(e.intent["skill"])
			if has_tv():
				# 客厅：射线钻过电视（遥控器对着电视按，打出来的是另一台）
				var ry := ray(e.pos, d, rng)
				return [] if ry["cell"] == e.pos else [ry["cell"]]
			var c: Vector2i = e.pos + d
			for i in rng:
				if s.blocked(c): return [c - d] if i > 0 else []
				if s.unit_at(c): return [c]
				c += d
			return [c - d]
		"roll":
			if has_tv():
				var rp := roll_path(e.pos, d)
				return [rp["bump"]] if s.in_bounds(rp["bump"]) else []
			var c: Vector2i = e.pos
			while not s.blocked(c + d) and s.unit_at(c + d) == null: c += d
			return [c + d] if s.in_bounds(c + d) else []
		_:
			return [e.pos + e.intent["offset"]]

## 宣告形状 ground 的格子：场上所有 on 地形；stove = 再加每个火炉四周能点火的空位（17 §4）
func ground_cells(skill: String) -> Array:
	var fx: Dictionary = Rules.FX.get(skill, {})
	var on: Array = fx.get("on", [])
	var out := []
	var keys: Array = s.ground.keys()
	keys.sort()
	if fx.get("tv_front", false):
		# 全频道（客厅的老电视）：每台电视屏幕前面 2 格
		for o in s.units:
			if not o.alive or o.kind != "tv": continue
			for k in [1, 2]:
				var n: Vector2i = o.pos + o.facing * k
				if s.in_bounds(n) and not s.solid(n) and not out.has(n): out.append(n)
	for c in keys:
		if s.g(c) in on and not s.solid(c): out.append(c)
		if fx.get("stove", false) and gscene(s.g(c), "stove"):
			for d in D4:
				var n: Vector2i = c + d
				if not s.in_bounds(n) or s.blocked(n) or out.has(n): continue
				if s.g(n) == "" or gprop(s.g(n), "flammable"): out.append(n)
	return out

static var _range_cache := {}
func _intent_range(skill: String) -> int:
	if not _range_cache.has(skill):
		var r := 1
		for p in EnemyAI.skill_data(skill).get("target", {}).get("cells", []):
			r = maxi(r, absi(int(p[0])) + absi(int(p[1])))
		_range_cache[skill] = r
	return _range_cache[skill]

## 滚的路线（客厅：钻过电视接着滚）：{path: 经过的格子, dir: 最后的方向, bump: 撞上的那一格}。
## 出口被堵住的电视当墙撞（滚动的敌人不会自己钻进去卡死）
func roll_path(from: Vector2i, d: Vector2i) -> Dictionary:
	var out := []
	var c := from
	var hops := 0
	while true:
		var n: Vector2i = c + d
		var o = s.unit_at(n)
		if o != null and hops < 4 and tv_screen(o, d) and tv_open(tv_exit(o)):
			hops += 1
			c = tv_exit(o)
			d = tv_mate(o).facing
			out.append(c)
			continue
		if s.blocked(n) or o != null: return {"path": out, "dir": d, "bump": n}
		c = n
		out.append(c)
	return {}

func intent_path(e) -> Array:
	if e.intent.is_empty() or EnemyAI.intent_shape(e.intent["skill"]) != "roll": return []
	var d: Vector2i = e.intent["dir"]
	if has_tv(): return roll_path(e.pos, d)["path"]
	var out := []
	var c: Vector2i = e.pos
	while not s.blocked(c + d) and s.unit_at(c + d) == null:
		c += d; out.append(c)
	return out

## 执行敌人宣告的攻击。伤害、元素、类型读技能配置，形状读 skill_fx 的 intent（P3）
func execute_intent(e) -> Array:
	actor = e; ev = []; elec_hit = {}; reacted = {}
	if e.intent.is_empty() or not e.alive: return ev
	if e.intent.get("mimic", false): return Glitch.execute(self, e)     # 复制我方的技能（26 §4）：照我方的放法放
	var sk: String = e.intent["skill"]
	var d: Vector2i = e.intent["dir"]
	e.facing = d if d != Vector2i.ZERO else e.facing
	ev.append({"t": "cast", "uid": e.uid, "skill": sk, "cell": e.pos + e.intent["offset"], "dir": d, "kind": e.kind})
	if e.intent.has("puppet"):
		var pt = s.unit(int(e.intent["puppet"]))
		if pt != null and pt.alive:
			ev.append({"t": "area", "cells": [pt.pos], "el": "", "center": pt.pos, "skill": sk, "uid": e.uid})
			ev.append({"t": "hit", "uid": pt.uid, "cell": pt.pos, "el": "", "by": e.uid})
			damage(pt, EnemyAI.dmg(sk, s), "物理")
		ev.append({"t": "end"})
		return ev
	if e.intent.has("lash"):
		# 首领隔空出手（Flow._lash）：不管射程，直接打那一只；物理伤害，不带元素
		var lt = s.unit(int(e.intent["lash"]))
		if lt != null and lt.alive:
			ev.append({"t": "area", "cells": [lt.pos], "el": "", "center": lt.pos, "skill": sk, "uid": e.uid})
			ev.append({"t": "hit", "uid": lt.uid, "cell": lt.pos, "el": "", "by": e.uid})
			damage(lt, EnemyAI.lash_dmg(e, s), "物理")
		ev.append({"t": "end"})
		return ev
	if EnemyAI.ranged(sk) and blind(e):
		# D32/D59：远程攻击被致盲（站在雾、毒雾里）就打不出去
		ev.append({"t": "fizzle", "uid": e.uid})
		ev.append({"t": "end"})
		return ev
	if str(Rules.FX.get(sk, {}).get("fizzle_if", "")) == "wet" and e.wet:
		# 潮湿时哑火（老妈子的开大火，17 §6）
		ev.append({"t": "fizzle", "uid": e.uid, "why": "wet"})
		ev.append({"t": "end"})
		return ev
	var el := EnemyAI.elem(sk)
	var tp: String = EnemyAI.skill_data(sk).get("type", "")
	wind_dir = d
	match EnemyAI.intent_shape(sk):
		"self":
			ev.append({"t": "self_cast", "uid": e.uid, "skill": sk, "cell": e.pos})
			for op in Rules.FX.get(sk, {}).get("ops", []): _self_op(e, op)
		"gust":
			_gust(e, sk, d)
		"line", "hook":
			var cells := intent_cells(e)
			var c: Vector2i = cells[0] if cells.size() else e.pos + d
			var ry := ray(e.pos, d, _intent_range(sk)) if has_tv() else {}
			if ry.get("legs", []).size() > 1:
				# 客厅：射线钻过电视，分几段画；推、拉顺着最后那一段的方向
				for leg in ry["legs"]:
					ev.append({"t": "projectile", "from": leg[0], "to": leg[1], "uid": e.uid})
				d = ry["dir"]
			else:
				ev.append({"t": "projectile", "from": e.pos, "to": c, "uid": e.uid})
			var t = s.unit_at(c)
			_intent_hit(e, sk, c, el, false)
			if EnemyAI.intent_shape(sk) == "hook" and t != null and t.alive and t.side != "target":
				# 钩：把打中的单位拉到自己面前（逐格推动，路上照常结算地形；钻过电视的就顺着原路拉回来）
				# 钻过电视：拉的格数 = 中间能站的格子数（进电视那一下直接到出口，不单算）
				var dist := (int(ry["steps"]) - int(ry["hops"]) if ry.get("legs", []).size() > 1 and t.pos == c else manhattan(t.pos, e.pos)) - 1
				if dist > 0: push(t, -d, dist)
			else: _intent_push(e, sk, t, d)
			_intent_root(sk, t)
		"burst", "ground":
			var cells := intent_cells(e)
			ev.append({"t": "area", "cells": cells, "el": el, "center": e.pos, "skill": sk, "uid": e.uid})
			var hit := []
			for c in cells:
				var t = s.unit_at(c)
				_intent_hit(e, sk, c, el, true)
				if t != null and t.alive: hit.append(t)
			# 推开：从远到近推，免得近的先撞上远的
			hit.sort_custom(func(a, b): return manhattan(a.pos, e.pos) > manhattan(b.pos, e.pos))
			for t in hit:
				if t.alive: _intent_push(e, sk, t, dominant(t.pos - e.pos))
			for t in hit: _intent_root(sk, t)
		"roll":
			var path := intent_path(e)
			var from: Vector2i = e.pos
			if has_tv(): d = roll_path(e.pos, d)["dir"]     # 钻过电视以后撞的是新方向上的那一格
			ev.append({"t": "roll", "uid": e.uid, "path": [from] + path, "dir": d})
			leave(e, from)
			var clean: Array = Rules.FX.get(sk, {}).get("clean", [])
			for i in path.size():
				var c: Vector2i = path[i]
				var prev_c: Vector2i = path[i - 1] if i > 0 else from
				e.pos = c
				if _land_check(e, prev_c): break
				if s.g(c) in clean: set_ground(c, "", "吸尘")     # 扫地机器人：滚过的水、油、泡沫、雾都吸干净
				enter(e, c)
				if not e.alive: break
				if i < path.size() - 1:
					leave(e, c)       # D39：滚过的每一格都算走进、离开
					if not e.alive: break
			if e.alive:
				var t = s.unit_at(e.pos + d)
				if t:
					ev.append({"t": "hit", "uid": t.uid, "cell": t.pos, "el": el, "by": e.uid})
					damage(t, EnemyAI.dmg(sk, s), el if el != "" else "物理")
		_:
			var off: Vector2i = e.intent["offset"]      # 先记下：打中以后攻击者自己可能被困泡（连泡），意图会被清掉
			var c: Vector2i = e.pos + off
			if tp == "抛射":
				ev.append({"t": "lob", "from": e.pos, "to": c, "uid": e.uid})
				if not s.in_bounds(c):
					ev.append({"t": "end"})
					return ev
			ev.append({"t": "area", "cells": [c], "el": el, "center": c, "skill": sk, "uid": e.uid})
			var t = s.unit_at(c)
			_intent_hit(e, sk, c, el, true)
			_intent_push(e, sk, t, dominant(off))
			_intent_root(sk, t)
			# 溅射（老妈子的倒油，17 §4）：落点四周的空地也放地形
			var spl := str(Rules.FX.get(sk, {}).get("splash", ""))
			if spl != "":
				for dd in D4:
					var n: Vector2i = c + dd
					if s.in_bounds(n) and not s.blocked(n) and s.g(n) == "": set_ground(n, spl, sk)
	wind_dir = Vector2i.ZERO
	var selfd := int(Rules.FX.get(sk, {}).get("self_damage", 0))
	if selfd > 0 and e.alive:
		damage(e, selfd, "反噬")      # 高压锅的爆锅：自己也掉血（19 §2）
	ev.append({"t": "end"})
	return ev

## 对自己放的技能的积木（19 §3）：spawn 叫来小怪 / object 放目标物 / douse 熄灭全场的火 / fog 四周变雾
func _self_op(e, op: Dictionary) -> void:
	match str(op.get("op", "")):
		"spawn", "object":
			var kind := str(op.get("kind", "crawler"))
			var side := "target" if op["op"] == "object" else "enemy"
			var have := s.units.filter(func(o): return o.alive and o.kind == kind).size()
			var n := mini(int(op.get("n", 1)), int(op.get("max", 99)) - have)
			for c in _cells_near(e.pos):
				if n <= 0: break
				var k
				if side == "target":
					k = s.add_unit(kind, "target", c)
					k.hp = int(OBJ.get(kind, {}).get("hp", 2)); k.max_hp = k.hp; k.move = 0
				else:
					k = Flow.place_enemy(s, kind, c, {})
				ev.append({"t": "summon", "uid": k.uid, "cell": c, "kind": kind, "from": e.uid, "why": str(op["op"])})
				if side == "enemy": enter(k, c)
				n -= 1
		"douse":
			var keys: Array = s.ground.keys()
			keys.sort()
			for c in keys:
				if gscene(s.g(c), "spread_fire"):
					set_ground(c, "", "熄灯")
					ev.append({"t": "douse", "cell": c})
			for o in s.units:
				if o.alive and o.burn > 0:
					o.burn = 0
					status_ev(o, "extinguish")
		"cars":
			# 红绿灯放行（22 §4）：这一场所有车道一起亮车灯，下一轮场景回合来车
			for rule in s.hazard_rules:
				if hazard_def(str(rule["id"])).get("on", "") == "lane": _drop_lanes(str(rule["id"]), rule.get("lanes", []))
		"fog":
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var c: Vector2i = e.pos + Vector2i(dx, dy)
					if (dx != 0 or dy != 0) and s.in_bounds(c) and not s.blocked(c) and s.g(c) == "": set_ground(c, str(op.get("ground", "雾")), "熄灯")

## 离 c 由近到远的空地（能站人、不是坑、没有单位、不是出生点），先近后远、同距离按北东南西再斜角
func _cells_near(c: Vector2i) -> Array:
	var out := []
	for r in range(1, 4):
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				var n := Vector2i(x, y)
				if maxi(absi(x - c.x), absi(y - c.y)) != r: continue
				if s.is_free(n) and not s.spawn_points.has(n): out.append(n)
	return out

## 大风（断线的风筝，19 §2）：场上所有单位（自己和目标物除外）顺风推 push_dist 格，先推下风处的；我方各吃一下风攻
func _gust(e, sk: String, d: Vector2i) -> void:
	var dist := int(Rules.FX.get(sk, {}).get("push_dist", 2)) + prm("wind_push_add")
	ev.append({"t": "gust", "uid": e.uid, "dir": d})
	var us := s.units.filter(func(o): return o.alive and o != e and o.side != "target")
	us.sort_custom(func(a, b): return a.pos.x * d.x + a.pos.y * d.y > b.pos.x * d.x + b.pos.y * d.y or (a.pos.x * d.x + a.pos.y * d.y == b.pos.x * d.x + b.pos.y * d.y and a.uid < b.uid))
	for o in us:
		if not o.alive: continue
		if o.side == "hero":
			ev.append({"t": "hit", "uid": o.uid, "cell": o.pos, "el": "风", "by": e.uid})
			damage(o, EnemyAI.dmg(sk, s), "风")
			if not o.alive: continue
			if prm("wind_anchor") > 0:
				relic_ev("r_pinwheel", o.pos)       # 纸风车：敌人的风攻推不动我方
				continue
		push(o, d, dist)

## 穿堂风（事件，20 §4.4）：每轮场景阶段，场上所有单位顺着这一场固定的风向推 1 格（下风处先推），不伤人
func _draft() -> void:
	var d: Vector2i = D4[absi(hash([s.battle_seed, "draft"])) % 4]
	ev.append({"t": "gust", "uid": -1, "dir": d, "name": "穿堂风"})
	var us := s.units.filter(func(o): return o.alive and o.side != "target")
	us.sort_custom(func(a, b): return a.pos.x * d.x + a.pos.y * d.y > b.pos.x * d.x + b.pos.y * d.y or (a.pos.x * d.x + a.pos.y * d.y == b.pos.x * d.x + b.pos.y * d.y and a.uid < b.uid))
	for o in us:
		if o.alive: push(o, d, prm("draft"))

## 敌人攻击带推（skill_fx 的 push：forward = 顺着攻击方向 / away = 背离攻击者；push_dist 格数，默认 1）
func _intent_push(e, sk: String, t, d: Vector2i) -> void:
	var mode := str(Rules.FX.get(sk, {}).get("push", ""))
	if mode == "" or t == null or not t.alive or t.side == "target": return
	var dir: Vector2i = d if mode == "forward" else dominant(t.pos - e.pos)
	if dir == Vector2i.ZERO: return
	if EnemyAI.elem(sk) == "风" and t.side == "hero" and prm("wind_anchor") > 0:
		relic_ev("r_pinwheel", t.pos)       # 纸风车：敌人的风攻推不动我方
		return
	push(t, dir, int(Rules.FX.get(sk, {}).get("push_dist", 1)) + (prm("wind_push_add") if EnemyAI.elem(sk) == "风" else 0))

## 敌人攻击带定身（skill_fx 的 root，18 §4）：推、拉都结算完以后再上，免得被推动解除
func _intent_root(sk: String, t) -> void:
	var n := int(Rules.FX.get(sk, {}).get("root", 0))
	if n <= 0 or t == null or not t.alive or t.side == "target": return
	if t.side == "hero" and prm("root_guard") > 0:
		relic_ev("r_shears", t.pos)      # 园艺剪：敌人的攻击不会让我方定身
		return
	if t.rooted < n:
		t.rooted = n
		status_ev(t, "rooted")

## 敌人攻击打中一格：伤害（类型 = 元素，没有元素 = 物理），再上元素；with_ground = 也对地面结算元素
func _intent_hit(e, sk: String, c: Vector2i, el: String, with_ground: bool) -> void:
	var t = s.unit_at(c)
	if el == "电":
		# 电攻和我方的一样顺着导体传（潮湿 ×2），elec_at 自己会对地面结算电
		if t: ev.append({"t": "hit", "uid": t.uid, "cell": c, "el": el, "by": e.uid})
		elec_at(c, EnemyAI.dmg(sk, s))
	else:
		if t:
			ev.append({"t": "hit", "uid": t.uid, "cell": c, "el": el, "by": e.uid})
			damage(t, EnemyAI.dmg(sk, s), el if el != "" else "物理")
			if el != "" and t.alive: element_unit(t, el)
		if el != "" and with_ground: element_ground(c, el)
	# 落点生成地形（skill_fx 的 ground，空地才放）
	var gnd := str(Rules.FX.get(sk, {}).get("ground", ""))
	if gnd != "" and s.g(c) == "": set_ground(c, gnd, sk)

## 火炉（厨房，店主要求）：每个场景回合在旁边一格空位点上灶火（灭不掉，2 轮）。
## 空位 = 棋盘内、不挡路、没有单位、地面是空地或可燃；按 battle_seed 挑，和存档回放一致
func _stove_phase(spread: Dictionary) -> void:
	var stoves: Array = s.ground.keys().filter(func(c): return gscene(s.g(c), "stove"))
	stoves.sort()
	if prm("stove_every") > 1 and s.turn_no % prm("stove_every") != 0: return   # 厨房定时器：隔几轮才点一次
	for c in stoves:
		var free := []
		for d in D4:
			var n: Vector2i = c + d
			if not s.in_bounds(n) or s.blocked(n) or s.unit_at(n) != null: continue
			var g := s.g(n)
			if g == "" or gprop(g, "flammable"): free.append(n)
		var r := RunSeed.rng(s.battle_seed, "stove/%d,%d/%d" % [c.x, c.y, s.turn_no])
		for k in 1 + prm("stove_extra"):       # 灶王爷的画像：每次多点一格
			if free.is_empty(): break
			var n: Vector2i = free[r.randi_range(0, free.size() - 1)]
			free.erase(n)
			ev.append({"t": "stove", "cell": c, "to": n})
			set_ground(n, "灶火", "灶火")
			spread[n] = "灶火"      # 持续时间从下一轮开始算

## 锅炉（地下室，27 §2）：每个场景回合把四周 8 格的冰、雪融回水（毒冰融成毒池）
const THAW := {"冰面": "水洼", "冰刺": "水洼", "积雪": "水洼", "毒冰": "毒池"}
func _thaw_phase() -> void:
	var src: Array = s.ground.keys().filter(func(c): return gscene(s.g(c), "thaw"))
	src.sort()
	for c in src:
		for d in _warm_ring():
			var n: Vector2i = c + d
			if THAW.has(s.g(n)): set_ground(n, THAW[s.g(n)], "融化")

## 锅炉暖得到的范围：四周 8 格；锅炉房钥匙（warm_range）每级再往外一圈
func _warm_ring() -> Array:
	var r := 1 + prm("warm_range")
	var out := []
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x != 0 or y != 0: out.append(Vector2i(x, y))
	return out

## 寒潮落得到的格子（27 §1）：水洼、水流、泡沫，并且四周 8 格没有 warm 地形（锅炉）
func cold_cell(c: Vector2i) -> bool:
	if not Rules.base_name(s.g(c)) in ["水洼", "水流", "泡沫"]: return false
	for d in _warm_ring():
		if gprop(s.g(c + d), "warm"): return false
	return true

## 场景回合：spread_fire（火焰蔓延和引爆）→ zap（乌云放电）→ 站立效果（stand）→ 持续时间（duration / expire_to）
func scene_phase() -> Array:
	actor = null; ev = []; elec_hit = {}
	s.phase = "scene"
	if prm("draft") > 0: _draft()
	var spread := {}      # 本轮蔓延出来的格子 -> 地形（持续时间从下一轮开始算）
	for pass_i in prm("fire_spread_times"):    # 燎原：蔓延 2 次
		var fires := s.ground.keys().filter(func(c): return gscene(s.g(c), "spread_fire"))
		var to_ignite := {}   # 格子 -> 蔓延成的地形（就是火源本身的地形）
		var to_explode := []
		for c in fires:
			for d in D4:
				var n: Vector2i = c + d
				if gprop(s.g(n), "flammable"): to_ignite[n] = str(s.tdef(s.g(c)).get("spread_as", s.g(c)))   # 灶火蔓延出去是普通火焰
				elif gprop(s.g(n), "explosive"): to_explode.append(n)
		if pass_i > 0 and to_ignite.size(): relic_ev("r_wildfire")
		for n in to_explode:
			if gprop(s.g(n), "explosive"): explode(n)
		for n in to_ignite.keys():
			if gprop(s.g(n), "flammable"):
				set_ground(n, to_ignite[n], "蔓延")
				spread[n] = to_ignite[n]
	_stove_phase(spread)
	_thaw_phase()
	# 避雷针：发条兔站在乌云里时，乌云放电不伤我方
	if s.rs["filters"].has("cloud_zap_if_elec01"):
		for u in s.alive_units("hero"):
			if unit_has_prop(u, "lightning_rod") and gscene(s.g(u.pos), "zap"): spare_side = "hero"
	for c in s.ground.keys().filter(func(c): return gscene(s.g(c), "zap")):
		elec_hit = {}   # 每格乌云各落一次雷、各自导电：连着几格乌云就挨几次（店主 2026-12-18：不设每轮一次的上限）
		ev.append({"t": "lightning", "cell": c})
		elec_at(c, prm("cloud_zap_dmg"))
	spare_side = ""
	# 插线板（客厅）：每个场景回合往连着的导体网里放一次电（电线、水洼、潮湿的单位）
	var strips: Array = s.ground.keys().filter(func(c): return gscene(s.g(c), "mains"))
	strips.sort()
	for c in strips:
		if prm("mains_guard") > 0:
			spare_side = "hero"; spare_relic = "r_insulating_tape"    # 绝缘胶带：插线板的电不伤我方
		ev.append({"t": "mains", "cell": c})
		elec_at(c, prm("mains_dmg"))
		spare_side = ""; spare_relic = "r_lightning_rod"
	for u in s.units:
		if not u.alive: continue
		var rows: Array = _skirt_rows(u, s.g(u.pos), s.tdef(s.g(u.pos)).get("stand", []))
		if rows.size() and not _exempt(u, s.g(u.pos)): run_fx(u, rows, u.pos)
	conveyor_phase()
	device_phase()
	status_countdown()
	for c in s.gtime.keys():
		if not s.ground.has(c): continue
		if spread.has(c) and s.g(c) == spread[c]: continue   # 本轮刚蔓延过来的火：持续时间从下一轮开始算
		s.gtime[c] -= 1
		if s.gtime[c] <= 0:
			set_ground(c, str(s.tdef(s.g(c)).get("expire_to", "")), "消散")
	return ev

## 冰冷、冻结、定身：每个场景回合减 1 轮
func status_countdown() -> void:
	for u in s.units:
		if not u.alive: continue
		for k in ["chill", "frozen", "rooted"]:
			if int(u.get(k)) > 0:
				u.set(k, int(u.get(k)) - 1)
				if k == "frozen" and u.frozen == 0: u.bubbled = false
				if int(u.get(k)) == 0: status_ev(u, {"chill": "warm", "frozen": "thaw", "rooted": "unroot"}[k])

## 推送地形（水流、玩具轨道）：把上面的单位按箭头推 1 格。先记下谁站在推送格上，同一回合不接力（R5 §A.8②）
func conveyor_phase() -> void:
	var movers := []
	for u in s.units:
		if not u.alive or u.side == "target" or not gprop(s.g(u.pos), "conveyor"): continue
		if u.side == "hero" and prm("slope_guard") > 0 and Rules.base_name(s.g(u.pos)) == "瓦坡":
			relic_ev("r_snow_boots", u.pos)      # 雪地靴：我方站在瓦坡上不会被带着往下滑
			continue
		var d = s.tdef(s.g(u.pos)).get("conveyor", [0, 1])
		movers.append([u, Vector2i(int(d[0]), int(d[1]))])
	var fast = holder("track_speed")
	for m in movers:
		if m[0].alive:
			var n := 1
			if fast != null and s.g(m[0].pos).begins_with("玩具轨道"):
				n = 2      # 加速（20 §4.5）：玩具轨道送 2 格
				passive_ev("加速", fast.uid, m[0].pos)
			ev.append({"t": "conveyor", "uid": m[0].uid, "cell": m[0].pos, "dir": m[1]})
			conveying = true
			push(m[0], m[1], n)
			conveying = false

## 本轮场景回合会变成危险地形的格子（AI 避开）
func danger_cells() -> Dictionary:
	var out := {}
	for hz in s.hazards:
		if not hazard_def(hz["id"]).get("resolve", []).all(func(o): return o.get("do", "") == "heal"): out[hz["cell"]] = true
	for c in s.ground.keys():
		if gprop(s.g(c), "danger"): out[c] = true
		if gscene(s.g(c), "spread_fire"):
			for d in D4:
				if gprop(s.g(c + d), "flammable"): out[c + d] = true
	for c in mains_cells(): out[c] = true
	return out

func start_player_turn() -> Array:
	actor = null; ev = []
	s.phase = "player"
	s.turn_no += 1
	s.heart = prm("heart_start") if s.turn_no == 1 else mini(prm("heart_cap"), s.heart + prm("heart_per_turn"))
	s.heart_gain = 0
	s.hit_turn = {}
	ev.append({"t": "heart", "value": s.heart, "gain": 0})
	for u in s.units:
		u.moved = false; u.acted = false
		u.clock_used = false; u.move_cap = -1
		u.boost = 0; u.tin = 0
	# 通用属性遗物（13 §6.9）：新鞋子 第 1 回合多走；毛衣 第 2 回合给护盾
	if s.turn_no == 1 and prm("first_turn_move") > 0:
		for u in s.alive_units("hero"): u.boost = prm("first_turn_move")
		relic_ev("r_new_shoes")
		relic_ev("r_glow_star")
	if s.turn_no == 2 and prm("turn2_shield") > 0:
		for u in s.alive_units("hero"):
			u.shield += prm("turn2_shield")
			status_ev(u, "shield")
		relic_ev("r_wool_sweater")
		relic_ev("r_midnight_snack")
	if s.turn_no == 1:
		for u in s.alive_units("hero"):
			if unit_has_passive(u, "cotton"):
				u.max_hp += 1; u.hp += 1      # 棉花（20 §4.8）：血量上限 +1
				ev.append({"t": "heal", "uid": u.uid, "amount": 1, "hp": u.hp, "max_hp": u.max_hp, "cell": u.pos})
	if s.turn_no > 1: root_heal()
	if prm("hero_regen") > 0 and s.turn_no > 1:
		for u in s.alive_units("hero"): heal(u, prm("hero_regen"))     # 事件规则：我方每回合回血（16 §2）
	# 火翼：狂怒形态下，每个我方回合开始时再烧一次
	for u in s.alive_units("hero"):
		if u.rage > 0:     # 狂怒只有吸火给（天蛾人）
			actor = u; reacted = {}; scaled = {}
			fire_wings(u)
			actor = null
	return ev

## 火翼：周围 8 格各一次 0 伤害的火攻。敌人叠燃烧，可燃地形点燃，毒池/毒雾爆炸；队友不叠燃烧。
## 变身破蛹的瞬间立刻烧一次（D57），之后每个我方回合开始时再烧。
func fire_wings(u) -> void:
	var cells := []
	for d in D4 + DG:
		var c: Vector2i = u.pos + d
		if s.in_bounds(c) and not s.blocked(c): cells.append(c)
	ev.append({"t": "wings", "uid": u.uid, "cells": cells})
	for c in cells:
		var t = s.unit_at(c)
		if t and t.side == "enemy": element_unit(t, "火")
		elif t and t.side == "hero" and unit_has_passive(u, "scales"): _scale_ally(u, t)
		element_ground(c, "火")

# ---------------------------------------------------------------- 灾害（16 §3，陷阵之志的环境效果）
## 场景回合一开始：落着的灾害按落下的顺序结算
func hazard_phase() -> Array:
	actor = null; ev = []; elec_hit = {}
	s.phase = "scene"
	var cold := false
	for hz in s.hazards.duplicate():
		if s.hazards.has(hz):
			cold = cold or hazard_def(str(hz["id"])).get("cold", false)
			resolve_hazard(hz)
	if cold and prm("deep_freeze") > 0:
		# 速冻（27 §6）：寒潮来的时候，场上所有潮湿的敌人一起冻住（不在水里也算）
		for e in s.alive_units("enemy"):
			if e.wet and e.frozen <= 0:
				element_unit(e, "霜")
				relic_ev("r_deep_freeze", e.pos)
	return ev

## 结算一格灾害（到时间了、被火攻引爆、被旁边的爆炸带着）。先从列表里拿掉，连环炸不会重复
func resolve_hazard(hz: Dictionary) -> void:
	var i := s.hazards.find(hz)
	if i < 0: return
	s.hazards.remove_at(i)
	var c: Vector2i = hz["cell"]
	var d := hazard_def(str(hz["id"]))
	ev.append({"t": "hazard_hit", "cell": c, "id": hz["id"]})
	for o in d.get("resolve", []):
		var u = s.unit_at(c)
		match str(o.get("do", "")):
			"explode": explode(c)
			"hit":
				var el: String = o.get("el", "")
				if u and u.side != "target" and int(o.get("dmg", 0)) > 0: damage(u, int(o["dmg"]), el)
				u = s.unit_at(c)
				if u and d.get("cold", false):
					if u.side == "hero" and prm("cold_guard") > 0:
						relic_ev("r_hot_water_bottle", c)       # 热水袋：寒潮不冻我方
						u = null
					elif u.side == "enemy" and prm("cold_snap_dmg") > 0 and (u.wet or u.chill > 0) and u.frozen <= 0:
						relic_ev("r_frostbite", c)              # 冻裂：寒潮冻住的敌人先挨几点
						damage(u, prm("cold_snap_dmg"), el)
						u = s.unit_at(c)
				if u: element_unit(u, el)
				element_ground(c, el)
			"zap":
				ev.append({"t": "lightning", "cell": c})
				elec_at(c, int(o.get("dmg", 1)))
			"damage":
				if u and u.side != "target": damage(u, int(o.get("dmg", 1)), str(o.get("kind", "砸")))
			"car":
				# 来车（22 §4）：车道上的单位被撞，往路边撞开；敌我都撞
				ev.append({"t": "car", "cell": c, "dir": hz.get("dir", Vector2i.ZERO)})
				if u and u.side != "target": _car_hit(u, c, hz.get("dir", Vector2i.ZERO), int(o.get("dmg", 2)))
			"heal":
				if u and u.side != "target": heal(u, int(o.get("n", 1)))
			"status":
				if u and u.side != "target" and str(o.get("add", "")) == "burn": add_burn(u, int(o.get("n", 1)))
			"ground":
				if not s.blocked(c) and s.g(c) in o.get("only_on", [""]):
					set_ground(c, str(o["to"]), str(d.get("name", "")))
					if u: enter(u, c)
			var x: push_error("未知的灾害结算：" + str(x))

## 落下下一轮的灾害（开战时落第 1 轮的，每个场景回合末落下一轮的）。格子由战斗种子 + 轮数 + 灾害 id 决定，读档重放不变
func drop_hazards(round_no: int) -> Array:
	ev = []
	for rule in s.hazard_rules:
		var from := int(rule.get("from", 1))
		var every := 1 if prm("rush_hour") > 0 and hazard_def(str(rule["id"])).get("on", "") == "lane" else maxi(1, int(rule.get("every", 1)))
		if hazard_def(str(rule["id"])).get("cold", false): every += prm("cold_slow")     # 门缝条：寒潮隔得更久
		if round_no < from or (round_no - from) % every != 0: continue
		var id: String = rule["id"]
		var d := hazard_def(id)
		if d.is_empty(): continue
		if d.get("on", "open") == "lane":
			# 车道（22 §4）：整条车道一起亮车灯，按种子抽 n 条（晚高峰多一条）
			var lanes: Array = rule.get("lanes", []).duplicate()
			var rl := RunSeed.rng(s.battle_seed, "hazard/%s/%d" % [id, round_no])
			RunSeed.shuffle(rl, lanes)
			var nl := int(rule.get("n", 1)) + prm("rush_hour")
			if nl > 0 and prm("rush_hour") > 0: relic_ev("r_rush_hour")
			_drop_lanes(id, lanes.slice(0, nl))
			continue
		var cand := []
		for y in s.h:
			for x in s.w:
				var c := Vector2i(x, y)
				if s.blocked(c) or gprop(s.g(c), "fall") or c in s.spawn_points or s.hazard_at(c).size(): continue
				if d.get("on", "open") == "floor" and (s.g(c) != "" or s.unit_at(c) != null): continue
				if d.get("on", "open") == "water" and not cold_cell(c): continue     # 寒潮：只落在水上
				cand.append(c)
		var r := RunSeed.rng(s.battle_seed, "hazard/%s/%d" % [id, round_no])
		RunSeed.shuffle(r, cand)
		var cells := cand.slice(0, int(rule.get("n", 1)))
		if cells.is_empty(): continue
		for c in cells: s.hazards.append({"cell": c, "id": id})
		ev.append({"t": "hazard", "cells": cells, "id": id})
	return ev

## 一条车道 {row, side} 或 {col, side} 的格子（整行 / 整列）和被撞开的方向（side：+1 往下 / 右，−1 往上 / 左）
func lane_cells(ln: Dictionary) -> Array:
	var out := []
	if ln.has("row"):
		for x in s.w: out.append(Vector2i(x, int(ln["row"])))
	else:
		for y in s.h: out.append(Vector2i(int(ln["col"]), y))
	return out

func lane_dir(ln: Dictionary) -> Vector2i:
	var sd := 1 if int(ln.get("side", 1)) >= 0 else -1
	return Vector2i(0, sd) if ln.has("row") else Vector2i(sd, 0)

## 车灯照亮这几条车道：下一轮场景回合车开过去（障碍、坑洞上不落）
func _drop_lanes(id: String, lanes: Array) -> void:
	var cells := []
	for ln in lanes:
		for c in lane_cells(ln):
			if s.blocked(c) or gprop(s.g(c), "fall") or s.hazard_at(c).size(): continue
			s.hazards.append({"cell": c, "id": id, "dir": lane_dir(ln)})
			cells.append(c)
	if cells.size(): ev.append({"t": "hazard", "cells": cells, "id": id})

## 被车撞：伤害按撞击算（护膝、保险杠也算进去），反光背心的我方不受伤也不被撞开；没倒下就往路边撞开
func _car_hit(u, c: Vector2i, dir: Vector2i, dmg: int) -> void:
	if u.side == "hero" and prm("car_guard") > 0:
		relic_ev("r_hi_vis", c)
		return
	damage(u, dmg + prm("bump_dmg") - 1, "撞击")       # 撞击伤害的加成（晚高峰）也算在车上
	if u.alive and dir != Vector2i.ZERO: push(u, dir, 1)

func end_enemy_round() -> void:
	# Boss 时钟（15 §7）：每轮末倒数 1，最少到 1（到 1 的那次宣告就是大招，放完由 Flow.execute 重置）
	for e in s.alive_units("enemy"):
		if e.clock > 1: e.clock -= 1
	for u in s.alive_units("hero"):
		if u.rage > 0:
			u.rage -= 1
			if u.rage == 0:
				ev.append({"t": "rage_end", "uid": u.uid})
