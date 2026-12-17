class_name EnemyAI
extends RefCounted
## 敌人 AI（06 第 5 节）：枚举"移动到哪 × 宣告什么攻击"打分，完全确定。

const SKILL := {"crawler": "撕咬", "spitter": "吐丝", "roller": "滚撞", "lamplighter": "抛灯"}
## 敌人攻击伤害只有一份：读技能配置里的 damage / hits（B3）。execute_intent、AI 打分、HUD 预告都走 dmg()
static var _dmg_cache := {}
static func dmg(skill: String) -> int:
	if not _dmg_cache.has(skill):
		var v := 1
		for kind in SKILL:
			if SKILL[kind] == skill:
				var data: Dictionary = Data.skill(kind, skill)
				if data.is_empty(): push_error("技能配置里找不到敌人技能：%s/%s" % [kind, skill])
				else: v = int(Data.hits_of(data)[0])
				break
		_dmg_cache[skill] = v
	return _dmg_cache[skill]

static func is_skill(skill: String) -> bool:
	return skill in SKILL.values()
const ELEM := {"抛灯": "火"}
const RANGED := ["吐丝", "抛灯"]   # 射击 / 抛射：受致盲、隐匿影响（D32）

## 这一下对 t 实际能造成多少伤害（算免疫）
static func dmg_on(t, skill: String) -> int:
	if t.side == "target" or t.side == "enemy": return dmg(skill)
	var el: String = ELEM.get(skill, "")
	if el != "" and Rules.unit_immune(t, el): return 0
	return dmg(skill)

static func options(e) -> Array:
	var sk: String = SKILL.get(e.kind, "")
	var out := []
	match sk:
		"吐丝", "滚撞":
			for d in Rules.D4: out.append({"skill": sk, "dir": d, "offset": d})
		_:
			var data: Dictionary = Data.skill(e.kind, sk)
			var cells: Array = data.get("target", {}).get("cells", [])
			if cells.is_empty(): cells = [[0, -1], [1, 0], [0, 1], [-1, 0]]
			for p in cells:
				var off := Vector2i(int(p[0]), int(p[1]))
				out.append({"skill": sk, "dir": Rules.dominant(off), "offset": off})
	return out

## 为一个敌人决定终点和意图。planned: uid -> 已被宣告的伤害；lethal: 已处于致死威胁的 uid 集合；claimed: 已被宣告攻击的格子
static func plan(s: GState, e, planned: Dictionary, lethal: Dictionary, claimed: Dictionary, can_move := true) -> Dictionary:
	var r := Rules.new(s)
	var danger := r.danger_cells()
	var reach := r.reachable(e) if can_move else {}
	var cells: Array = [e.pos] + reach.keys()
	cells.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	var targets: Array = s.alive_units("hero") + s.alive_units("target").filter(func(t): return Rules.obj_role(t) == "guard")
	var best := {}
	var best_key := []
	var home: Vector2i = e.pos
	var home_intent: Dictionary = e.intent
	for c in cells:
		# 06 §5：危险格、会被友军打到的格、出生点直接排除。原地也一样，只有无处可去时才留在原地
		var vetoed: bool = danger.has(c) or claimed.has(c) or s.spawn_points.has(c)
		if vetoed and c != home: continue
		if not can_move: vetoed = false   # 刚钻出来、不能动：原地就是唯一选择
		var blind_here: bool = Rules.has_prop(s.g(c), "blind")
		var pos_score := 0
		if c.x == 0 or c.y == 0 or c.x == s.w - 1 or c.y == s.h - 1: pos_score -= 2
		var near := 999
		for t in targets: near = mini(near, Rules.manhattan(c, t.pos))
		e.pos = c
		for opt in options(e) + [{}]:
			var score := 0
			var victim = null
			if not opt.is_empty():
				e.intent = opt
				if blind_here and opt["skill"] in RANGED: continue
				if r.intent_path(e).any(func(pc): return s.gprop(s.g(pc), "fall")): continue   # 不滚进坑
				var hit_cells := r.intent_cells(e)
				if hit_cells.is_empty() or not s.in_bounds(hit_cells[0]): continue
				var t = s.unit_at(hit_cells[0])
				if t == null or t == e: continue
				if opt["skill"] in RANGED and t.side == "hero" and r.hidden(t): continue   # 高草里隐匿
				if t.side == "enemy":
					score -= 4
				elif t.side == "target" and Rules.obj_role(t) != "guard":
					continue  # 摧毁目标：敌人不瞄准（误伤照算）
				elif t.side == "target" and int(planned.get("n%d" % t.uid, 0)) >= 2:
					continue  # 守护目标每轮最多被 2 个敌人瞄准
				else:
					var dmg: int = dmg_on(t, opt["skill"])
					if dmg <= 0: continue   # 打不动（免疫）
					var before: int = planned.get(t.uid, 0)
					var remain: int = t.hp + t.shield - before
					if remain <= 0: score += 0
					else:
						score += 4 if before > 0 else 10
						if dmg >= remain:
							if not lethal.is_empty() and not lethal.has(t.uid): continue  # 致死上限
							score += 3
					victim = t
				if score <= 0: continue
			else:
				score = 0
			var dist_to_victim := Rules.manhattan(c, victim.pos) if victim else 0
			var key := [0 if vetoed else 1, score, pos_score if score > 0 else pos_score - near, -dist_to_victim]
			if best_key.is_empty() or _better(key, best_key):
				best_key = key
				best = {"cell": c, "intent": opt, "victim": victim.uid if victim else -1, "path": reach.get(c, [])}
	e.pos = home
	e.intent = home_intent
	if best.is_empty():
		best = {"cell": home, "intent": {}, "victim": -1, "path": []}
	# 记账交给 commit()：宣告真正落定之后再登记一次
	return best

static func _better(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] != b[i]: return a[i] > b[i]
	return false


## 宣告后登记：已计划伤害、攻击者数量、致死目标
static func commit(s: GState, planned: Dictionary, lethal: Dictionary, res: Dictionary) -> void:
	var v: int = res.get("victim", -1)
	if v < 0 or res["intent"].is_empty(): return
	var t = s.unit(v)
	if t == null: return
	var dmg: int = dmg_on(t, res["intent"]["skill"])
	planned[v] = int(planned.get(v, 0)) + dmg
	planned["n%d" % v] = int(planned.get("n%d" % v, 0)) + 1
	if planned[v] >= t.hp + t.shield: lethal[v] = true
