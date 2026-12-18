class_name Glitch
extends RefCounted
## 故障房（策划案 26，D94）：1% 的故障门、故障体变形、Boss 复制我方技能、回声。纯规则，不碰画面。
##
## 故障体（units.json props 带 shift）：每次行动前，在"现在的形态 + 按种子抽的几种敌人"里，
## 逐个把种类换过去跑一遍正常的敌人 AI，取打分最高的那个形态（AI 会用元素反应，故障体就会挑最能打出反应的形态）。
## 复制者（props 带 mimic）：用这一场我方怪物带的技能，在副本上试放，挑我方掉血最多的一下，扮成那只怪物当场放出来（40：不预告）。

const ROOM := "glitch"
## 测试 / 给店主看：启动参数 --glitch（每局都出）、--glitch=0（永远不出）；-1 = 按概率
static var force: int = _arg()

static func _arg() -> int:
	for a in OS.get_cmdline_user_args():
		if a == "--glitch": return 1
		if a.begins_with("--glitch="): return int(a.substr(9))
	return -1

static func cfg() -> Dictionary:
	return Expedition.LAYOUT.get("glitch", {})

# ================================================================ 出现（26 §1）
## 这一局的故障门在第几个房间的选门里（房间序号，0 起）；-1 = 这一局没有。整局掷一次，键 glitch
static func room_for(run: RunState) -> int:
	if run.first_run or force == 0 or not Expedition.ROOMS.has(ROOM): return -1
	var c := cfg()
	var rooms: Array = c.get("rooms", [2, 3])
	if rooms.is_empty(): return -1
	var r := RunSeed.rng(run.seed_value, "glitch")
	var roll := r.randf()
	var at := int(rooms[r.randi_range(0, rooms.size() - 1)]) - 1
	if force != 1 and roll >= float(c.get("chance", 0.01)): return -1
	return at

## 选门时调用：中了的那一次，最后一扇门换成故障门
static func patch_doors(run: RunState, ri: int) -> void:
	if run.door_offer.is_empty() or room_for(run) != ri: return
	if Progression.DB.get("secret_after_all", false) and Progression.locked(run).size(): return     # 渐进解锁（34）：阶梯走完才有故障房
	var bias: String = run.door_offer[-1].get("bias", "")
	run.door_offer[-1] = {"type": ROOM, "mod": "", "bias": bias, "boss": Expedition.pick_boss(run, ROOM, ri), "glitch": true}

static func in_room(run: RunState) -> bool:
	return run != null and run.room_index >= 0 and str(run.room().get("type", "")) == ROOM

# ================================================================ 形态
static var _pool: Array = []
## 形态池：所有房子敌人名单的并集（不含故障房自己、没有技能配置的种类）
static func form_pool() -> Array:
	if not _pool.is_empty(): return _pool
	var out := []
	for t in Expedition.ROOMS:
		if t == ROOM: continue
		for k in Expedition.ROOMS[t].get("enemies", []):
			if not out.has(k) and not Data.unit_def(k).is_empty() and EnemyAI.skill_of(k) != "": out.append(k)
	out.sort()
	_pool = out
	return out

static func shifts(e) -> bool:
	return e.glitch != "" and Rules.unit_has_prop(e.glitch, "shift")

static func mimics(e) -> bool:
	return e.side == "enemy" and Rules.unit_has_prop(e, "mimic")

static func _conf(e) -> Dictionary:
	return EnemyAI.DB.get("units", {}).get(e.glitch if e.glitch != "" else e.kind, {})

## 这一轮试哪些形态：现在的 + 按种子抽 forms_per_turn 种（键 glitch/<uid>/<回合>）
static func forms_to_try(s: GState, e) -> Array:
	var pool := form_pool().duplicate()
	var r := RunSeed.rng(s.battle_seed, "glitch/%d/%d" % [e.uid, s.turn_no])
	RunSeed.shuffle(r, pool)
	var out := [e.kind]
	for k in pool:
		if out.size() > int(_conf(e).get("forms_per_turn", 4)): break
		if not out.has(k): out.append(k)
	return out

## 变成 k：种类、移动跟着换；血、状态、词缀不变
static func become(e, k: String) -> void:
	e.kind = k
	e.move = int(Data.unit_def(k).get("move", 3))
	e.intent = {}

## 故障体这一轮的选择：返回 {res, ev}。ev = 变形事件（画面换模型）
static func plan_shift(flow: Flow, e, can_move: bool) -> Dictionary:
	var s := flow.s
	var home: String = e.kind
	var best_res := {}
	var best_key := []
	var best_kind := home
	for k in forms_to_try(s, e):
		become(e, k)
		var res := EnemyAI.plan(s, e, flow.planned, flow.lethal, flow.claimed, can_move)
		var key: Array = res.get("key", [])
		if best_res.is_empty() or (not key.is_empty() and (best_key.is_empty() or EnemyAI._better(key, best_key))):
			best_res = res; best_key = key; best_kind = k
	become(e, best_kind)
	var ev := []
	if best_kind != home:
		var r := Rules.new(s)
		ev.append({"t": "morph", "uid": e.uid, "from": home, "to": best_kind, "cell": e.pos})
		flow._shed(r, e)
		ev.append_array(r.ev)
	return {"res": best_res, "ev": ev}

# ================================================================ 复制我方技能（26 §4）
## 复制用的技能：不花心力，名字不变（skill_fx、图标、伤害预告都按名字查）
static func mimic_skill(hero_kind: String, name: String) -> Dictionary:
	var sk: Dictionary = Data.skill(hero_kind, name, true).duplicate(true)
	if sk.is_empty(): return sk
	sk["cost"] = "无"; sk["costAmount"] = 0
	return sk

## 能复制的技能：主动 / 普攻、普通选点（没有 skill_fx 的 target / multi / confirm / usable）
static func copyable(sk: Dictionary) -> bool:
	if sk.is_empty() or not (sk.get("kind", "") in ["主动", "普攻"]): return false
	var fx: Dictionary = Rules.FX.get(str(sk.get("name", "")), {})
	for k in ["target", "multi", "confirm", "usable"]:
		if fx.has(k): return false
	return true

## 这一场能被复制的 [我方种类, 技能名]：回声只复制自己扮的那只；Boss 复制所有上过场的（倒下的也算）
static func mimic_pool(s: GState, e) -> Array:
	var out := []
	var heroes := s.units.filter(func(u): return u.side == "hero")
	heroes.sort_custom(func(a, b): return a.uid < b.uid)
	for h in heroes:
		if Rules.unit_has_prop(e, "echo") and h.kind != e.mask: continue
		for sk in Bot.skills_of(h):
			if copyable(sk): out.append([h.kind, str(sk["name"])])
	return out

## 试哪些技能：按种子抽 mimic_skills 个（键 mimic/<uid>/<回合>）；keep_mask = 只用现在扮的那只的（原地重新宣告时，画面不换模型）
static func skills_to_try(s: GState, e, keep_mask: bool) -> Array:
	var pool := mimic_pool(s, e)
	if keep_mask: pool = pool.filter(func(p): return p[0] == e.mask)
	var r := RunSeed.rng(s.battle_seed, "mimic/%d/%d" % [e.uid, s.turn_no])
	RunSeed.shuffle(r, pool)
	return pool.slice(0, int(_conf(e).get("mimic_skills", 6)))

## 副本上放一下，值多少分：我方（含守护目标）掉的血和倒下的、身上多的状态，减去敌方自己掉的
static func judge(before: GState, after: GState) -> int:
	var score := 0
	for u in before.units:
		if not u.alive: continue
		var a := after.unit(u.uid)
		var left: int = (a.hp + a.shield) if a != null and a.alive else 0
		var lost: int = u.hp + u.shield - left
		var down: int = 1 if a == null or not a.alive else 0
		var foe: bool = u.side == "hero" or (u.side == "target" and Rules.obj_role(u) in ["guard", "decoy"])
		if foe:
			score += 10 * lost + 40 * down
			if a != null and a.alive:
				score += 2 * (int(a.burn > u.burn) + int(a.poison > u.poison) + int(a.wet and not u.wet) + int(a.chill > u.chill) + int(a.frozen > u.frozen) + int(a.rooted > u.rooted))
		elif u.side == "enemy":
			score -= 6 * lost + 25 * down
	return score

## 复制者这一轮的选择（和 EnemyAI.plan 返回的格式一样）。keep_mask：只用现在扮的那只的技能、不换模型
static func plan_mimic(flow: Flow, e, can_move: bool, keep_mask := false) -> Dictionary:
	var s := flow.s
	var tries := skills_to_try(s, e, keep_mask)
	if tries.is_empty(): return EnemyAI.plan(s, e, flow.planned, flow.lethal, flow.claimed, can_move)
	var r := Rules.new(s)
	var reach := r.reachable(e) if can_move else {}
	var danger := r.danger_cells()
	var home: Vector2i = e.pos
	var heroes := s.alive_units("hero")
	var cells: Array = [home]
	for c in reach.keys():
		if c == home or danger.has(c) or flow.claimed.has(c) or s.spawn_points.has(c): continue
		cells.append(c)
	# 只试离我方最近的几格（每格要在副本上放一遍）
	var near := func(c: Vector2i) -> int:
		var d := 999
		for h in heroes: d = mini(d, Rules.manhattan(c, h.pos))
		return d
	cells.sort_custom(func(a, b):
		var da: int = near.call(a)
		var db: int = near.call(b)
		return da < db or (da == db and (a.y < b.y or (a.y == b.y and a.x < b.x))))
	cells = cells.slice(0, int(_conf(e).get("mimic_cells", 6)))
	if not cells.has(home): cells.append(home)
	var best := {}
	var best_key := []
	var cap := int(EnemyAI.weights(e.kind).get("guard_attackers_max", 2))
	# 先把排在前面的敌人已经选好的招在副本上放掉（敌人 AI 25 的 project）：别人先泼了水，它就会抄一招电
	var base := EnemyAI.project(s, e)
	for c in cells:
		e.pos = c
		for p in tries:
			var sk := mimic_skill(p[0], p[1])
			if sk.is_empty(): continue
			for t in r.targets(e, sk):
				# 守护目标每轮最多被 guard_attackers_max 个敌人瞄准（和别的敌人一样）
				var vids := []
				var capped := false
				for a in r.area(e, sk, t["cell"], t["dir"]):
					var o := s.unit_at(a["cell"])
					if o == null or o.side == "enemy" or vids.has(o.uid): continue
					if o.side == "target" and int(flow.planned.get("n%d" % o.uid, 0)) >= cap: capped = true
					vids.append(o.uid)
				if capped: continue
				var after := base.clone()
				var u2 := after.unit(e.uid)
				u2.pos = c
				Rules.new(after).cast(u2, sk, t["cell"], t["dir"])
				var sc := judge(base, after)
				var key := [sc, -int(near.call(c)), -Rules.manhattan(c, home)]
				if best_key.is_empty() or EnemyAI._better(key, best_key):
					best_key = key
					best = {"cell": c, "intent": {"skill": p[1], "mimic": true, "as": p[0], "cell": t["cell"], "dir": t["dir"],
						"offset": t["cell"] - c}, "victim": vids[0] if vids.size() else -1, "victims": vids, "path": reach.get(c, []), "key": key}
	e.pos = home
	if best.is_empty() or int(best_key[0]) <= 0:
		# 什么都打不到：往我方走近，用原形的攻击
		var res := EnemyAI.plan(s, e, flow.planned, flow.lethal, flow.claimed, can_move)
		if not best.is_empty() and res.get("intent", {}).is_empty(): return best
		return res
	return best

## 复制者选好以后：扮成那只怪物（画面换模型）。返回变形事件
static func wear(e, res: Dictionary) -> Array:
	var it: Dictionary = res.get("intent", {})
	var to: String = e.mask
	if it.get("mimic", false): to = str(it.get("as", ""))
	elif not Rules.unit_has_prop(e, "echo"): to = ""       # Boss 用原形攻击：变回白模
	if to == e.mask: return []
	var from: String = e.mask
	e.mask = to
	return [{"t": "morph", "uid": e.uid, "from": from, "to": to, "cell": e.pos, "mask": true}]

## 宣告的格子：那个技能在锁定的格子和方向上的范围
static func intent_cells(r: Rules, e) -> Array:
	var sk := mimic_skill(str(e.intent.get("as", "")), str(e.intent["skill"]))
	if sk.is_empty(): return []
	var out := []
	for a in r.area(e, sk, e.intent["cell"], e.intent["dir"]):
		if not out.has(a["cell"]): out.append(a["cell"])
	return out

## 执行：照我方的放法放一遍
static func execute(r: Rules, e) -> Array:
	var sk := mimic_skill(str(e.intent.get("as", "")), str(e.intent["skill"]))
	if sk.is_empty(): return []
	# 宣告到现在局面变了（要跳去的格子被占了之类）：我方这时候点不了的，它也放不出来
	var c: Vector2i = e.intent["cell"]
	var d: Vector2i = e.intent["dir"]
	if not r.targets(e, sk).any(func(t): return t["cell"] == c and t["dir"] == d):
		return [{"t": "fizzle", "uid": e.uid}]
	return r.cast(e, sk, c, d)

# ================================================================ 回声（26 §4 阶段 2）
## Boss 换到带 echoes 的阶段：每只站着的我方怪物旁边出现一个回声，长相和技能都是它的
static func spawn_echoes(flow: Flow, boss) -> Array:
	var s := flow.s
	var r := Rules.new(s)
	var kind := str(_conf(boss).get("echo", "glitch_echo"))
	var heroes := s.alive_units("hero")
	heroes.sort_custom(func(a, b): return a.uid < b.uid)
	for h in heroes:
		var c := flow._free_near(h.pos)
		if c == Vector2i(-1, -1): continue
		var u := Flow.place_enemy(s, kind, c)
		u.mask = h.kind
		u.facing = h.facing
		r.ev.append({"t": "phase_spawn", "uid": u.uid, "cell": c, "kind": u.kind})
		r.enter(u, c)
	return r.ev
