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
static var _dmg_cache := {}
static func dmg(skill: String) -> int:
	if not _dmg_cache.has(skill):
		var v := 1
		var data := skill_data(skill)
		if data.is_empty(): push_error("技能配置里找不到敌人技能：%s" % skill)
		else: v = int(Data.hits_of(data)[0])
		_dmg_cache[skill] = v
	return _dmg_cache[skill]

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
static func dmg_on(t, skill: String) -> int:
	if t.side == "target" or t.side == "enemy": return dmg(skill)
	var el := elem(skill)
	if el != "" and Rules.unit_immune(t, el): return 0
	return dmg(skill)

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

## 行为标签的目标偏好：prefer = {wet / burning / poisoned / chilled / low_hp: 加分}
static func _prefer_bonus(w: Dictionary, t) -> int:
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
	for c in cells:
		# 06 §5：危险格、会被友军打到的格、出生点直接排除。原地也一样，只有无处可去时才留在原地
		var vetoed: bool = (danger.has(c) and int(w["avoid_danger"]) > 0) or claimed.has(c) or s.spawn_points.has(c)
		if vetoed and c != home: continue
		if not can_move: vetoed = false   # 刚钻出来、不能动：原地就是唯一选择
		var blind_here: bool = Rules.has_prop(s.g(c), "blind")
		var pos_score := 0
		if c.x == 0 or c.y == 0 or c.x == s.w - 1 or c.y == s.h - 1: pos_score += int(w["edge"])
		var near := 999
		for t in targets: near = mini(near, Rules.manhattan(c, t.pos))
		e.pos = c
		for opt in options(e, r) + ([] if special else [{}]):
			var score := 0
			var victim = null
			var vids := []     # 范围攻击打中的我方单位（登记已计划伤害用）
			if not opt.is_empty() and intent_shape(opt["skill"]) == "self":
				score = 0     # 对自己放（19 §3）：时钟到了就放，不看打到谁
			elif not opt.is_empty() and intent_shape(opt["skill"]) == "gust":
				e.intent = opt
				for h in s.alive_units("hero"):
					var sc = _score_hit(w, h, opt["skill"], planned, lethal, r)
					if sc != null: score += int(sc) + _gust_bonus(s, h, opt["dir"], int(Rules.FX.get(opt["skill"], {}).get("push_dist", 2)))
			elif not opt.is_empty():
				e.intent = opt
				if blind_here and ranged(opt["skill"]): continue
				if r.intent_path(e).any(func(pc): return s.gprop(s.g(pc), "fall")): continue   # 不滚进坑
				var hit_cells := r.intent_cells(e)
				if hit_cells.is_empty() or not s.in_bounds(hit_cells[0]): continue
				var burst := intent_shape(opt["skill"]) in ["burst", "ground"]
				var ts := []
				if burst:
					for hc in hit_cells:
						var u = s.unit_at(hc)
						if u != null and u != e: ts.append(u)
				else:
					var t0 = s.unit_at(hit_cells[0])
					if t0 == null or t0 == e: continue
					ts = [t0]
				var skip := false
				for t in ts:
					var sc = _score_hit(w, t, opt["skill"], planned, lethal, r)
					if sc == null:
						if burst: continue       # 范围攻击：这一格不算分，别的格照算
						skip = true; break
					score += int(sc)
					if t.side != "enemy" and victim == null: victim = t
					if burst and t.side != "enemy": vids.append(t.uid)
				if skip: continue
				if score <= 0 and not special: continue     # 大招没打到人也照样宣告（时钟到了）
			else:
				score = 0
			var dist_to_victim := Rules.manhattan(c, victim.pos) if victim else 0
			var stand: Dictionary = w.get("stand_on", {})
			if stand.size() and s.g(c) in stand.get("ground", []): score += int(stand.get("w", 0))   # 蘑菇王：更想站在草上（19 §2）
			var key := [0 if vetoed else 1, score, pos_score if score > 0 else pos_score + int(w["approach"]) * near, int(w["dist"]) * dist_to_victim]
			if best_key.is_empty() or _better(key, best_key):
				best_key = key
				best = {"cell": c, "intent": opt, "victim": victim.uid if victim else -1, "path": reach.get(c, [])}
				if vids.size() > 1: best["victims"] = vids
	e.pos = home
	e.intent = home_intent
	if best.is_empty():
		best = {"cell": home, "intent": {}, "victim": -1, "path": []}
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
static func _score_hit(w: Dictionary, t, skill: String, planned: Dictionary, lethal: Dictionary, r: Rules):
	if ranged(skill) and t.side == "hero" and r.hidden(t): return null   # 高草里隐匿
	if t.side == "enemy": return int(w["friendly_fire"])
	if t.side == "target" and Rules.obj_role(t) == "decoy": return int(w["hit_new"]) + 40   # 替身布偶（20 §4.8）：敌人优先打它
	if t.side == "target" and Rules.obj_role(t) != "guard": return null  # 摧毁目标：敌人不瞄准（误伤照算）
	if t.side == "target" and int(planned.get("n%d" % t.uid, 0)) >= int(w["guard_attackers_max"]): return null  # 守护目标每轮最多被 2 个敌人瞄准
	var dmg: int = dmg_on(t, skill)
	if dmg <= 0: return null   # 打不动（免疫）
	var before: int = planned.get(t.uid, 0)
	var remain: int = t.hp + t.shield - before
	if remain <= 0: return 0
	var score: int = int(w["hit_again"]) if before > 0 else int(w["hit_new"])
	if dmg >= remain:
		if not lethal.is_empty() and not lethal.has(t.uid): return null  # 致死上限
		score += int(w["lethal"])
	return score + _prefer_bonus(w, t)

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
		var dmg: int = dmg_on(t, res["intent"]["skill"])
		planned[v] = int(planned.get(v, 0)) + dmg
		planned["n%d" % v] = int(planned.get("n%d" % v, 0)) + 1
		if planned[v] >= t.hp + t.shield: lethal[v] = true
