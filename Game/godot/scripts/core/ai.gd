class_name EnemyAI
extends RefCounted
## 敌人 AI（06 第 5 节）：枚举"移动到哪 × 宣告什么攻击"打分，完全确定。

## 敌人的攻击 = 技能配置里它的普攻（P3）。打分权重和行为标签读 data/enemy_ai.json
static var DB: Dictionary = Rules._load_json("res://data/enemy_ai.json")
static var _skill_cache := {}

## 这种敌人宣告用的技能名：enemy_ai.json 里写了 skill 就用它，否则取技能配置里它的第一个普攻
static func skill_of(kind: String) -> String:
	if _skill_cache.has(kind): return _skill_cache[kind]
	var nm: String = str(DB.get("units", {}).get(kind, {}).get("skill", ""))
	if nm == "":
		for sk in Data.skills_of(kind):
			if sk.get("kind") == "普攻": nm = sk["name"]; break
	_skill_cache[kind] = nm
	return nm

## 技能名 -> 技能配置（敌人技能名在所有单位里唯一）
static var _data_cache := {}
static func skill_data(skill: String) -> Dictionary:
	if not _data_cache.has(skill):
		var found := {}
		for kind in Data.units:     # 先全表找同名（「拍」不能找成别人的「拍打」），再退回前缀
			var d: Dictionary = Data.skill(kind, skill, true)
			if not d.is_empty(): found = d; break
		if found.is_empty():
			for kind in Data.units:
				var d: Dictionary = Data.skill(kind, skill)
				if not d.is_empty(): found = d; break
		_data_cache[skill] = found
	return _data_cache[skill]

## 敌人攻击伤害只有一份：读技能配置里的 damage / hits（B3）。execute_intent、AI 打分、HUD 预告都走 dmg()
## st 给了的话加上规则参数 enemy_dmg_bonus（难度表按房间写，难度第二轮）：本来就有伤害的攻击 +N，0 伤害的（熄灯、产卵）不变
static var _dmg_cache := {}
static func dmg(skill: String, st: GState = null) -> int:
	if not _dmg_cache.has(skill):
		var v := 1
		var data := skill_data(skill)
		if data.is_empty(): push_error("技能配置里找不到敌人技能：%s" % skill)
		else: v = int(Data.hits_of(data)[0])
		_dmg_cache[skill] = v
	var base: int = _dmg_cache[skill]
	if st != null and base > 0: base += int(st.params.get("enemy_dmg_bonus", 0))
	return base

static func is_skill(skill: String) -> bool:
	return skill != "" and Rules.FX.get(skill, {}).has("intent")

## 宣告的形状：cell / line / roll（data/skill_fx.json 的 intent）
static func intent_shape(skill: String) -> String:
	return str(Rules.FX.get(skill, {}).get("intent", "cell"))

## 敌人攻击的元素（技能配置的 tag）
static func elem(skill: String) -> String:
	return Data.elem_of(skill_data(skill).get("tag", ""))

## 射击 / 抛射：受致盲、隐匿影响（D32）
static func ranged(skill: String) -> bool:
	return skill_data(skill).get("type", "") in ["射击", "抛射"]

## 这种敌人的打分权重：默认权重 + 行为标签覆盖
static var _w_cache := {}
static func weights(kind: String) -> Dictionary:
	if _w_cache.has(kind): return _w_cache[kind]
	var w: Dictionary = DB.get("weights", {}).duplicate(true)
	for tag in DB.get("units", {}).get(kind, {}).get("tags", []):
		var td: Dictionary = DB.get("tags", {}).get(tag, {})
		for k in td:
			if k == "prefer":
				var pr: Dictionary = w.get("prefer", {}).duplicate()
				for c in td[k]: pr[c] = int(pr.get(c, 0)) + int(td[k][c])
				w["prefer"] = pr
			elif not k.begins_with("_"): w[k] = td[k]
	_w_cache[kind] = w
	return w

## 这一下对 t 实际能造成多少伤害（算免疫）
static func dmg_on(t, skill: String, st: GState = null) -> int:
	if t.side == "target" or t.side == "enemy": return dmg(skill, st)
	var el := elem(skill)
	if el != "" and Rules.unit_immune(t, el): return 0
	return dmg(skill, st)

## Boss 时钟（15 §7）：enemy_ai.json 的 units.<种类>.clock = {every, skill}；没有 = {}
static func clock_of(kind: String) -> Dictionary:
	return DB.get("units", {}).get(kind, {}).get("clock", {})

## 多阶段 Boss 的下一阶段（18 §6）：enemy_ai.json 的 units.<种类>.phase = {at, to, name, text}；没有 = {}
static func phase_of(kind: String) -> Dictionary:
	return DB.get("units", {}).get(kind, {}).get("phase", {})

## 换形态（19 §3）：enemy_ai.json 的 units.<种类>.cycle = {every, to, name}；没有 = {}
static func cycle_of(kind: String) -> Dictionary:
	return DB.get("units", {}).get(kind, {}).get("cycle", {})

## 这一次宣告该用的技能：时钟到 1 就是大招，否则是普攻
static func skill_now(e) -> String:
	var ck := clock_of(e.kind)
	if not ck.is_empty() and e.clock == 1: return str(ck.get("skill", ""))
	return skill_of(e.kind)

## 场景机制给站位加分的钩子（25 §4）：Callable(s: GState, e, cell: Vector2i) -> int。房间代码（客厅的电视……）往里加
static var cell_bonus: Array = []

# ---------------------------------------------------------------- 出手顺序（38 §3）
## 这只敌人这一轮排第几档：数字小的先规划、先出手（同档按 uid）。enemy_ai.json 的 units.<种类>.prio 直接给；
## 否则看这一轮要放的技能：引爆的（order.payoff_elems：电、火）排后面，打底的（order.setup_elems：水、霜、蜡、毒、草，
## 或者会推、会拽、会留地形、会定身）排前面，其余是 order.default。这样「先泼湿再电」「先倒油再点火」不靠 uid 碰运气
static func prio(e) -> int:
	var ud: Dictionary = DB.get("units", {}).get(e.kind, {})
	if ud.has("prio"): return int(ud["prio"])
	var od: Dictionary = DB.get("order", {})
	var sk := skill_now(e)
	if sk == "": return int(od.get("default", 5))
	var el := elem(sk)
	if el != "" and el in od.get("payoff_elems", []): return int(od.get("payoff", 7))
	var fx: Dictionary = Rules.FX.get(sk, {})
	if (el != "" and el in od.get("setup_elems", [])) or intent_shape(sk) in ["hook", "gust"] or fx.has("ground") or fx.has("push") or fx.has("root"):
		return int(od.get("setup", 3))
	return int(od.get("default", 5))

## a 在 b 之前出手吗：order 小的先（0 = 还没排，放最后），同样按 uid
static func acts_before(a, b) -> bool:
	var oa: int = a.order if a.order > 0 else 1 << 20
	var ob: int = b.order if b.order > 0 else 1 << 20
	return oa < ob or (oa == ob and a.uid < b.uid)

## 头上标的出手顺序：有宣告的敌人按出手先后编 1、2、3……（中间有被打死、被冻住取消的就往前补）。{uid: 第几个}
static func ranks(s: GState) -> Dictionary:
	var es: Array = s.alive_units("enemy").filter(func(o): return not o.intent.is_empty())
	es.sort_custom(acts_before)
	var out := {}
	for i in es.size(): out[es[i].uid] = i + 1
	return out

# ---------------------------------------------------------------- 封走位（38 §2）
## 宣告的攻击打的是格子，我方下回合先动，能走开就躲掉了。所以几只敌人要一起把人围住：
## 每个我方下回合能走到、又没被已宣告的攻击和危险格盖住的格子 = 它的退路。{uid: {pos, free: {格: true}, hit: 脚下是不是已经被瞄准}}
## 冻住的不算（冰会挡掉下一下）；定身的退路只有原地
static func escapes(s: GState, claimed: Dictionary, danger: Dictionary) -> Dictionary:
	var out := {}
	var r := Rules.new(s)
	for h in s.alive_units("hero"):
		if h.frozen > 0: continue
		var free := {}
		for c in r.reachable(h):
			if c == h.pos or claimed.has(c) or danger.has(c): continue
			var o = s.unit_at(c)
			if o != null and o != h: continue
			free[c] = true
		out[h.uid] = {"pos": h.pos, "free": free, "hit": claimed.has(h.pos)}
	return out

## 被瞄准、还剩 n 格退路的我方值多少分：退路少于 pin_k 格，每少一格 +pin；一格都没有（躲不掉）再 +trap
static func _pin_val(n: int, hit: bool, w: Dictionary) -> int:
	if not hit: return 0
	var v: int = int(w.get("pin", 0)) * maxi(0, int(w.get("pin_k", 3)) - n)
	if n == 0: v += int(w.get("trap", 0))
	return v

## 这一下（打 cells 这些格子）让我方「被瞄准 + 退路少」多了多少分：打中人 = 它被瞄准了；打空格 = 堵掉它的退路
static func pin_gain(esc: Dictionary, cells: Array, w: Dictionary) -> int:
	var g := 0
	for uid in esc:
		var x: Dictionary = esc[uid]
		var hit_after: bool = x["hit"] or cells.has(x["pos"])
		if not hit_after: continue
		var n0: int = x["free"].size()
		var n1 := n0
		var seen := {}
		for c in cells:
			if x["free"].has(c) and not seen.has(c):
				seen[c] = true; n1 -= 1
		g += _pin_val(n1, true, w) - _pin_val(n0, x["hit"], w)
	return g

# ---------------------------------------------------------------- 模拟结算打分（25 §3）
## 把这一轮已经宣告、会在 e 之前执行的攻击（出手顺序在 e 前面的敌人，38 §3）先在克隆棋盘上结算掉：
## 「先泼湿再电」「先倒油再点火」这种配合，后面的敌人就看得见。返回克隆，不改 s
static func project(s: GState, e) -> GState:
	var p := s.clone()
	var r := Rules.new(p)
	r.preview = true
	# 出手在 e 之前的（38 §3）；e 自己还没排上号（正在规划）时，已经宣告的都在它前面
	var es: Array = p.units.filter(func(o): return o.alive and o.side == "enemy" and o.uid != e.uid and not o.intent.is_empty() and (e.order <= 0 or acts_before(o, e)))
	es.sort_custom(acts_before)
	for o in es:
		if o.alive and not o.intent.is_empty(): r.execute_intent(o)
	return p

## 敌人眼里的「我方」：我方怪物 + 守护目标 + 替身布偶（敌人会去打的东西）
static func _foe_side(u) -> bool:
	return u.side == "hero" or (u.side == "target" and Rules.obj_role(u) in ["guard", "decoy"])

## 两个棋盘之间对敌人来说发生了什么（before 结算前、after 结算后，同一批 uid）：
## hero_loss 我方掉的血 + 护盾（倒下按剩余血量算）、hero_down 倒下几个、ally_loss / ally_down 敌人自己的、
## status 我方新挂上的状态（燃烧、中毒、潮湿、冰冷、冻结、定身各算 1）、wet_new 新变潮湿的我方、
## threat 结算后站在危险格（火、会烧过来的草、灾害落点）上、之前没站在上面的我方；loss = {uid: 掉了多少}
static func metrics(before: GState, after: GState, d0 = null) -> Dictionary:
	var m := {"hero_loss": 0, "hero_down": 0, "ally_loss": 0, "ally_down": 0, "status": 0, "wet_new": 0, "threat": 0, "loss": {}}
	var by_uid := {}
	for a in after.units: by_uid[a.uid] = a
	var d1 = null     # 结算后的危险格：有我方挪了位置、或者地面 / 灾害变了才要重算
	for b in before.units:
		if not b.alive: continue
		var a = by_uid.get(b.uid)
		if a == null: continue
		var foe := _foe_side(b)
		if not foe and b.side != "enemy": continue
		var lost: int = (b.hp + b.shield) - ((a.hp + a.shield) if a.alive else 0)
		if not a.alive: lost = maxi(lost, b.hp + b.shield)
		lost = maxi(0, lost)
		if foe:
			m["hero_loss"] += lost
			if lost > 0: m["loss"][b.uid] = lost
			if not a.alive:
				m["hero_down"] += 1
				continue
			if b.side != "hero": continue
			if a.burn > b.burn: m["status"] += 1
			if a.poison > b.poison: m["status"] += 1
			if a.wet and not b.wet: m["status"] += 1; m["wet_new"] += 1
			if a.chill > b.chill or a.frozen > b.frozen: m["status"] += 1
			if a.rooted > b.rooted: m["status"] += 1
			if d1 == null:
				if d0 == null: d0 = Rules.new(before).danger_cells()     # 同一张 before 要比很多次时，调用方先算好传进来
				d1 = d0 if after.ground == before.ground and after.hazards == before.hazards else Rules.new(after).danger_cells()
			if d1.has(a.pos) and not d0.has(b.pos): m["threat"] += 1
		else:
			m["ally_loss"] += lost
			if not a.alive: m["ally_down"] += 1
	return m

## 有没有别的活着的敌人会用这种元素打人（潮湿的我方对电系敌人才有用）
static func _allies_with(s: GState, e, el: String) -> bool:
	for o in s.units:
		if o.alive and o.side == "enemy" and o != e and elem(skill_of(o.kind)) == el: return true
	return false

## 把 metrics 折成分数（enemy_ai.json 的 react_* 权重）。direct = 普通打分已经算过的直接伤害 {uid: 点数}，这部分不重复加
static func judge(before: GState, after: GState, w: Dictionary, direct := {}, e = null) -> int:
	var m := metrics(before, after)
	return _judge_m(m, w, direct, before, e)

static func _judge_m(m: Dictionary, w: Dictionary, direct: Dictionary, before: GState, e) -> int:
	var extra := 0
	for uid in m["loss"]: extra += maxi(0, int(m["loss"][uid]) - int(direct.get(uid, 0)))
	var v := int(w.get("react_dmg", 0)) * extra
	v += int(w.get("react_status", 0)) * int(m["status"])
	if e != null and int(m["wet_new"]) > 0 and _allies_with(before, e, "电"): v += int(w.get("react_setup", 0)) * int(m["wet_new"])
	v += int(w.get("react_threat", 0)) * int(m["threat"])
	v += int(w.get("react_friendly", 0)) * int(m["ally_loss"])
	return v

## 这次攻击值不值得模拟：带元素、会推拉、会留地形、打到的格子或旁边有地形 / 灾害，或者场上有要模拟才看得懂的东西（ai_sim）
## 不值得模拟的（返回 false）：落点和四周都是空地、没有灾害，打到的单位身上什么状态都没有、也不导电，
## 攻击不推不拉不留地形 —— 这时结果就是「直接伤害 + 给这个单位上一个元素」，用 _plain_status 估
static func _wants_sim(s: GState, sk: String, cells: Array, always: bool) -> bool:
	if always: return true
	var fx: Dictionary = Rules.FX.get(sk, {})
	if fx.has("push") or fx.has("ground") or fx.has("splash") or fx.has("root") or fx.has("self_damage") or intent_shape(sk) in ["hook", "roll", "gust"]: return true
	if not s.marks.is_empty() and elem(sk) != "": return true
	for c in cells:
		if s.g(c) != "" or not s.hazard_at(c).is_empty(): return true
		var u = s.unit_at(c)
		if u != null and (u.wet or u.burn > 0 or u.poison > 0 or u.chill > 0 or u.frozen > 0 or u.rooted > 0 or u.bubbled or Rules.unit_has_prop(u, "conductor")): return true
		for d in Rules.D4:
			if s.g(c + d) != "": return true
			var n = s.unit_at(c + d)
			if n != null and elem(sk) == "电" and (n.wet or n.poison > 0 or Rules.unit_has_prop(n, "conductor")): return true
	return false

## 没模拟时的估计：元素打在一个干干净净的单位上，会给它挂几个状态（同一种单位、元素只真结算一次，记下来）
static var _status_memo := {}
static func _plain_status(base: GState, t, sk: String) -> Dictionary:
	var el := elem(sk)
	if el == "" or t.side != "hero": return {}
	var k := "%s|%s|%s" % [el, t.kind, t.affix]
	if not _status_memo.has(k):
		var mini := GState.new()
		mini.w = base.w; mini.h = base.h; mini.params = base.params; mini.rs = base.rs
		var u = t.clone()
		u.hp = 99; u.max_hp = 99; u.shield = 0
		mini.units = [u]
		var r := Rules.new(mini)
		r.preview = true
		r.element_unit(u, el)
		_status_memo[k] = {"status": int(u.burn > 0) + int(u.poison > 0) + int(u.wet) + int(u.chill > 0 or u.frozen > 0) + int(u.rooted > 0), "wet": u.wet}
	return _status_memo[k]

## 场上有没有标了 ai_sim 的地形或单位（房间机制：一律模拟）
static func _board_sim(s: GState) -> bool:
	for c in s.ground:
		if s.gprop(s.g(c), "ai_sim"): return true
	for u in s.units:
		if u.alive and Rules.unit_has_prop(u, "ai_sim"): return true
	return false

## 模拟结果什么时候和攻击者站哪无关：单格攻击（不推、不往回拉）、攻击者站在空地上、身上不潮湿（不导电）。
## 这时按 [技能, 落点] 记一次就够了；返回 [] = 不能共用
static func _sim_key(s: GState, e, c: Vector2i, opt: Dictionary, cells: Array) -> Array:
	var sk: String = opt["skill"]
	if intent_shape(sk) != "cell" or e.wet or s.g(c) != "": return []
	var fx: Dictionary = Rules.FX.get(sk, {})
	if fx.has("push") or fx.has("self_damage"): return []
	if skill_data(sk).get("type", "") == "抛射" and not s.in_bounds(cells[0]): return []
	return [sk, cells[0]]

## 在 base 上把 e 放到 c、宣告 opt，结算一次，返回 {v: 分数, m: metrics}
static func _simulate(base: GState, e, c: Vector2i, opt: Dictionary, w: Dictionary, direct: Dictionary, d0: Dictionary) -> Dictionary:
	var sim := base.clone()
	var se = sim.unit(e.uid)
	if se == null: return {"v": 0, "m": {}}
	se.pos = c
	se.intent = opt.duplicate(true)
	var r := Rules.new(sim)
	r.preview = true
	r.execute_intent(se)
	var m := metrics(base, sim, d0)
	var selfd := int(Rules.FX.get(opt["skill"], {}).get("self_damage", 0))
	if selfd > 0: m["ally_loss"] = maxi(0, int(m["ally_loss"]) - selfd)     # 爆锅自己掉的血是设计好的，不算误伤
	return {"v": _judge_m(m, w, direct, base, e), "m": m}

static func options(e, r: Rules = null) -> Array:
	var sk := skill_now(e)
	var out := []
	if sk == "": return out
	match intent_shape(sk):
		"line", "roll", "hook", "gust":
			for d in Rules.D4: out.append({"skill": sk, "dir": d, "offset": d})
		"self":
			out.append({"skill": sk, "dir": Vector2i.ZERO, "offset": Vector2i.ZERO})
		"burst":
			out.append({"skill": sk, "dir": Vector2i.ZERO, "offset": Vector2i.ZERO})
		"ground":
			# 宣告时就锁定格子（17 §4）：之后地形再变，打的还是宣告时标出来的格子
			if r != null: out.append({"skill": sk, "dir": Vector2i.ZERO, "offset": Vector2i.ZERO, "cells": r.ground_cells(sk)})
		_:
			var cells: Array = skill_data(sk).get("target", {}).get("cells", [])
			if cells.is_empty(): cells = [[0, -1], [1, 0], [0, 1], [-1, 0]]
			for p in cells:
				var off := Vector2i(int(p[0]), int(p[1]))
				out.append({"skill": sk, "dir": Rules.dominant(off), "offset": off})
	return out

## 行为标签的目标偏好：prefer = {wet / burning / poisoned / chilled / low_hp / alone / grudge: 加分}
## alone = 身边 2 格内没有别的我方（包抄，38 §4）；grudge = 上一次打中这只敌人的就是它（记仇）
static func _prefer_bonus(w: Dictionary, t, e = null, st: GState = null) -> int:
	var pr: Dictionary = w.get("prefer", {})
	if pr.is_empty(): return 0
	var b := 0
	for c in pr:
		match c:
			"wet": if t.wet: b += int(pr[c])
			"burning": if t.burn > 0: b += int(pr[c])
			"poisoned": if t.poison > 0: b += int(pr[c])
			"chilled": if t.chill > 0 or t.frozen > 0: b += int(pr[c])
			"low_hp": b += int(pr[c]) * maxi(0, t.max_hp - t.hp)
			"grudge": if e != null and e.grudge == t.uid: b += int(pr[c])
			"alone":
				if st != null and t.side == "hero" and not st.alive_units("hero").any(func(o): return o != t and Rules.manhattan(o.pos, t.pos) <= 2): b += int(pr[c])
	return b

## 为一个敌人决定终点和意图。planned: uid -> 已被宣告的伤害；lethal: 已处于致死威胁的 uid 集合；claimed: 已被宣告攻击的格子
static func plan(s: GState, e, planned: Dictionary, lethal: Dictionary, claimed: Dictionary, can_move := true) -> Dictionary:
	var r := Rules.new(s)
	var danger := r.danger_cells()
	var reach := r.reachable(e) if can_move else {}
	var cells: Array = [e.pos] + reach.keys()
	cells.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	var targets: Array = s.alive_units("hero") + s.alive_units("target").filter(func(t): return Rules.obj_role(t) in ["guard", "decoy"])
	var best := {}
	var best_key := []
	var home: Vector2i = e.pos
	var home_intent: Dictionary = e.intent
	var w := weights(e.kind)
	var special: bool = not clock_of(e.kind).is_empty() and e.clock == 1
	# 模拟结算（25 §3）：先把前面敌人已宣告的攻击结算掉，再在这张棋盘上试每个选项
	var sim_on: bool = int(w.get("react_dmg", 0)) != 0 or int(w.get("react_status", 0)) != 0
	var base: GState = project(s, e) if sim_on else null
	var always: bool = sim_on and _board_sim(s)
	var d0: Dictionary = Rules.new(base).danger_cells() if sim_on else {}
	var memo := {}     # 结果和站位无关的模拟（单格攻击、站在空地上）按落点记下来，不重复算
	var esc: Dictionary = escapes(s, claimed, danger) if int(w.get("pin", 0)) != 0 or int(w.get("trap", 0)) != 0 else {}   # 封走位（38 §2）
	_status_memo = {}  # 遗物会改规则表，每次打分重新记
	for c in cells:
		# 06 §5：危险格、会被友军打到的格、出生点直接排除。原地也一样，只有无处可去时才留在原地
		var vetoed: bool = (danger.has(c) and int(w["avoid_danger"]) > 0) or claimed.has(c) or s.spawn_points.has(c)
		if vetoed and c != home: continue
		if not can_move: vetoed = false   # 刚钻出来、不能动：原地就是唯一选择
		var blind_here: bool = Rules.has_prop(s.g(c), "blind")
		var pos_score := 0
		if c.x == 0 or c.y == 0 or c.x == s.w - 1 or c.y == s.h - 1: pos_score += int(w["edge"])
		if c == home and can_move: pos_score += int(w.get("stay", 0))     # 闲不住（38 §4）：原地不动扣分
		if not esc.is_empty() and c != home and int(w.get("block", 0)) != 0:
			pos_score += int(w.get("block", 0)) * pin_gain(esc, [c], w)     # 堵路（38 §2）：站进被瞄准的我方的退路
		var near := 999
		for t in targets: near = mini(near, Rules.manhattan(c, t.pos))
		for hook in cell_bonus: pos_score += int(hook.call(s, e, c))    # 房间机制给站位加分
		e.pos = c
		for opt in options(e, r) + ([] if special else [{}]):
			var score := 0
			var victim = null
			var vids := []     # 范围攻击打中的我方单位（登记已计划伤害用）
			var direct := {}   # 普通打分已经算过的直接伤害 {uid: 点数}（模拟时不重复加）
			var extra_hits := {}
			var aim = null     # 只打地形时，模拟里受伤的那个我方（只用来算站位距离）
			if not opt.is_empty() and intent_shape(opt["skill"]) == "self":
				score = 0     # 对自己放（19 §3）：时钟到了就放，不看打到谁
			elif not opt.is_empty() and intent_shape(opt["skill"]) == "gust":
				e.intent = opt
				for h in s.alive_units("hero"):
					var sc = _score_hit(w, h, opt["skill"], planned, lethal, r, e)
					if sc != null: score += int(sc) + _gust_bonus(s, h, opt["dir"], int(Rules.FX.get(opt["skill"], {}).get("push_dist", 2)))
			elif not opt.is_empty():
				e.intent = opt
				if blind_here and ranged(opt["skill"]): continue
				if r.intent_path(e).any(func(pc): return s.gprop(s.g(pc), "fall")): continue   # 不滚进坑
				var hit_cells := r.intent_cells(e)
				if hit_cells.is_empty() or not s.in_bounds(hit_cells[0]): continue
				var burst := intent_shape(opt["skill"]) in ["burst", "ground"]
				var sim_it: bool = sim_on and _wants_sim(base, opt["skill"], hit_cells, always)
				var pin: int = pin_gain(esc, hit_cells, w) if not esc.is_empty() else 0     # 封走位：这一下让被打的我方还剩几格能躲
				var ts := []
				if burst:
					for hc in hit_cells:
						var u = s.unit_at(hc)
						if u != null and u != e: ts.append(u)
				else:
					var t0 = s.unit_at(hit_cells[0])
					if t0 == e: continue
					if t0 == null and not sim_it and pin <= 0: continue
					if t0 != null: ts = [t0]     # 没人的格子：只打地形（点油、电水洼），全看模拟；或者堵住被围的我方最后几格退路
				var skip := false
				for t in ts:
					var sc = _score_hit(w, t, opt["skill"], planned, lethal, r, e)
					if sc == null:
						if burst: continue       # 范围攻击：这一格不算分，别的格照算
						skip = true; break
					score += int(sc)
					if t.side != "enemy" and victim == null: victim = t
					if burst and t.side != "enemy": vids.append(t.uid)
					if t.side != "enemy":
						direct[t.uid] = mini(dmg_on(t, opt["skill"], s), maxi(0, t.hp + t.shield - int(planned.get(t.uid, 0))))
				if skip: continue
				score += pin
				if sim_it:
					var mk := _sim_key(s, e, c, opt, hit_cells)
					var sr: Dictionary = memo.get(mk, {}) if mk.size() else {}
					if sr.is_empty():
						sr = _simulate(base, e, c, opt, w, {}, d0)
						if mk.size(): memo[mk] = sr
					sr = {"m": sr["m"], "v": _judge_m(sr["m"], w, direct, base, e) if not sr["m"].is_empty() else 0}
					var m: Dictionary = sr["m"]
					if not m.is_empty():
						# 致死上限照样管模拟出来的击杀：已经有人要被打死了，就不再靠连锁多打死一个
						var over := false
						for uid in m["loss"]:
							var u = s.unit(uid)
							if u == null: continue
							var ex := maxi(0, int(m["loss"][uid]) - int(direct.get(uid, 0)))
							if ex <= 0: continue
							extra_hits[uid] = ex
							if int(planned.get(uid, 0)) + int(direct.get(uid, 0)) + ex >= u.hp + u.shield and lethal.size() >= maxi(1, int(s.params.get("ai_lethal_cap", 1))) and not lethal.has(uid): over = true
						if over and not special: continue
						score += int(sr["v"])
						if victim == null:
							for uid in extra_hits:
								aim = s.unit(uid); break
				elif sim_on:
					for t in ts:
						if t.side != "hero" or not direct.has(t.uid) or direct[t.uid] >= t.hp + t.shield: continue
						var ps := _plain_status(base, t, opt["skill"])
						if ps.is_empty(): continue
						score += int(w.get("react_status", 0)) * int(ps["status"])
						if ps["wet"] and _allies_with(s, e, "电"): score += int(w.get("react_setup", 0))
				if score <= 0 and not special: continue     # 大招没打到人也照样宣告（时钟到了）
			else:
				score = 0
			var focus = victim if victim else aim
			var dist_to_victim := Rules.manhattan(c, focus.pos) if focus else 0
			var stand: Dictionary = w.get("stand_on", {})
			if stand.size() and s.g(c) in stand.get("ground", []): score += int(stand.get("w", 0))   # 蘑菇王：更想站在草上（19 §2）
			var key := [0 if vetoed else 1, score, pos_score if score > 0 else pos_score + int(w["approach"]) * near, int(w["dist"]) * dist_to_victim]
			if best_key.is_empty() or _better(key, best_key):
				best_key = key
				best = {"cell": c, "intent": opt, "victim": victim.uid if victim else -1, "path": reach.get(c, []), "key": key}
				if vids.size() > 1: best["victims"] = vids
				if not extra_hits.is_empty(): best["extra_hits"] = extra_hits
	e.pos = home
	e.intent = home_intent
	if best.is_empty():
		best = {"cell": home, "intent": {}, "victim": -1, "path": [], "key": []}
	# 记账交给 commit()：宣告真正落定之后再登记一次
	return best

## 大风把 h 推 n 格：中途撞上东西 +2，掉进坑 +4（风筝挑方向用）
static func _gust_bonus(s: GState, h, d: Vector2i, n: int) -> int:
	var c: Vector2i = h.pos
	for i in n:
		var nx: Vector2i = c + d
		if not s.in_bounds(nx) or s.blocked(nx) or s.unit_at(nx) != null: return 2
		if s.gprop(s.g(nx), "fall"): return 4
		c = nx
	return 0

## 打中 t 值多少分；null = 这个选项不该选（单体攻击）/ 这一格不算（范围攻击）
static func _score_hit(w: Dictionary, t, skill: String, planned: Dictionary, lethal: Dictionary, r: Rules, e = null):
	if ranged(skill) and t.side == "hero" and r.hidden(t): return null   # 高草里隐匿
	if t.side == "enemy": return int(w["friendly_fire"])
	if t.side == "target" and Rules.obj_role(t) == "decoy": return int(w["hit_new"]) + 40   # 替身布偶（20 §4.8）：敌人优先打它
	if t.side == "target" and Rules.obj_role(t) != "guard": return null  # 摧毁目标：敌人不瞄准（误伤照算）
	if t.side == "target" and int(planned.get("n%d" % t.uid, 0)) >= int(w["guard_attackers_max"]): return null  # 守护目标每轮最多被 2 个敌人瞄准
	var dmg: int = dmg_on(t, skill, r.s)
	if dmg <= 0: return null   # 打不动（免疫）
	var before: int = planned.get(t.uid, 0)
	var remain: int = t.hp + t.shield - before
	if remain <= 0: return 0
	var score: int = int(w["hit_again"]) if before > 0 else int(w["hit_new"])
	if dmg >= remain:
		# 致死上限：同一轮最多几个我方单位处在致死威胁下（默认 1）；ai_lethal_add = 能打死时多加的分（越大越爱围殴）。
		# 两个都是规则参数，难度表按第几个房间写（difficulty.json params，难度第二轮）
		if lethal.size() >= maxi(1, int(r.s.params.get("ai_lethal_cap", 1))) and not lethal.has(t.uid): return null
		score += int(w["lethal"]) + int(r.s.params.get("ai_lethal_add", 0))
	return score + _prefer_bonus(w, t, e, r.s)

static func _better(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] != b[i]: return a[i] > b[i]
	return false


## 宣告后登记：已计划伤害、攻击者数量、致死目标
static func commit(s: GState, planned: Dictionary, lethal: Dictionary, res: Dictionary) -> void:
	if res["intent"].is_empty(): return
	for v in res.get("victims", [res.get("victim", -1)]):
		if v < 0: continue
		var t = s.unit(v)
		if t == null: continue
		var dmg: int = dmg_on(t, res["intent"]["skill"], s)
		planned[v] = int(planned.get(v, 0)) + dmg
		planned["n%d" % v] = int(planned.get("n%d" % v, 0)) + 1
		if planned[v] >= t.hp + t.shield: lethal[v] = true
	# 模拟出来的额外伤害（连锁、点燃、推进坑……，25 §3）也登记，后面的敌人别重复补刀
	var ex: Dictionary = res.get("extra_hits", {})
	for v in ex:
		var t = s.unit(v)
		if t == null: continue
		planned[v] = int(planned.get(v, 0)) + int(ex[v])
		if planned[v] >= t.hp + t.shield: lethal[v] = true
