class_name Flow
extends RefCounted
## 回合流程里的规则部分（纯数据，不碰画面）：敌方回合（不预告，轮到谁谁走过去当场打，策划案 40）、增援、场景回合、胜负判定。
## main.gd 和自动测试都走这里，保证游戏里跑的和测试测的是同一套逻辑。

var s: GState
var L: Dictionary
# 这一个敌方回合的登记：planned["n<uid>"] 守护目标挨了几个敌人打，planned["h<uid>"] 这只我方挨了几下；lethal 已经被打倒的我方（致死上限，40 §5）；
# claimed 旧的「已被瞄准的格子」（不预告以后一直是空的，留着给故障房的接口）
var planned := {}
var lethal := {}
var claimed := {}
var next_order := 1

func _init(state: GState, level: Dictionary) -> void:
	s = state
	L = level

# ---------------------------------------------------------------- 开战
## 遗物的开战触发器（雨夜、漏气的瓶子、碎镜子）。放好单位以后、第一个我方回合之前调用。
func battle_start() -> Array:
	var ev := Relics.battle_start(s)
	if int(s.params.get("console_hp1", 0)) > 0:
		# ~控制台（26 §6）：set hp 1 —— 开场所有不是首领的敌人血量变成 1
		var r := Rules.new(s)
		var any := false
		for e in s.alive_units("enemy"):
			if e.boss or e.hp <= 1: continue
			e.hp = 1; any = true      # 单位的画面开场才建，直接读到 1 血
		if any: r.relic_ev("r_gl_console")
		ev.append_array(r.ev)
	if s.hazard_rules.size(): ev.append_array(Rules.new(s).drop_hazards(1))     # 第 1 轮的灾害开战就落下（16 §3）
	return ev

## 断线木偶：每场第 1 个敌方回合，敌人只移动、不攻击（40：没有开场宣告了，改在敌人行动时判断）
func no_attack_now() -> bool:
	return s.turn_no <= 1 and int(s.params.get("opening_no_attack", 0)) > 0

## 生存 / 守护关要撑的回合数（旧怀表 −1，至少 1）
func rounds() -> int:
	return maxi(1, int(L.get("rounds", 0)) + int(s.params.get("goal_rounds_delta", 0)))

# ---------------------------------------------------------------- 敌方回合（40：不预告，轮到谁谁就走过去当场打）
## 敌方回合开始前清空登记：这一轮已经打倒了哪些我方（致死上限）、守护目标挨了几个敌人打
func begin_plan() -> void:
	planned = {}
	lethal = {}
	claimed = {}
	next_order = 1
	var q := plan_queue()
	for i in q.size(): q[i].order = i + 1

## 这一轮按什么顺序行动：EnemyAI.prio 小的先（打底的先、引爆的后，38 §3），同档按 uid。
## 我方回合里看到的行动顺序（Ctrl 总览、右键看敌人）也是它
func plan_queue() -> Array:
	var es := s.alive_units("enemy")
	var pr := {}
	for e in es: pr[e.uid] = EnemyAI.prio(e)
	es.sort_custom(func(a, b): return pr[a.uid] < pr[b.uid] or (pr[a.uid] == pr[b.uid] and a.uid < b.uid))
	return es

## 兼容旧接口：按行动顺序排好的、还活着的敌人
func enemies_in_order() -> Array:
	return plan_queue()

## 一只敌人轮到了：（能动就）走过去，然后当场出手。返回这一下的全部事件（走路、变形、攻击）
## 冻结的跳过；逃跑者往出口跑；恐惧的只逃不打；傀儡原地打离它最近的另一个敌人（40 §4）
func act_one(e) -> Array:
	if not e.alive: return []
	e.intent = {}
	if e.frozen > 0: return []      # 冻结：这一轮什么也不做
	var can_move: bool = e.rooted <= 0
	if e.flee: return _flee(e, can_move)
	if e.charmed > 0:
		e.charmed -= 1
		return _puppet_act(e)
	if e.scared > 0:
		e.scared -= 1
		return _run_away(e, can_move)
	var ev := []
	if can_move and s.gprop(s.g(e.pos), "snare"):
		can_move = false      # 缠足：站在荆棘上的敌人不能移动，只能原地出手
		var rr := Rules.new(s); rr.relic_ev("r_bound_feet", e.pos)
		ev.append_array(rr.ev)
	var pl := _plan(e, can_move)
	var res: Dictionary = pl["res"]
	ev.append_array(pl["ev"])     # 变形在前、走路在后（故障体先变再走）
	if can_move and res["path"].size() > 0:
		var r := Rules.new(s)
		r.actor = e
		r.walk(e, res["path"])
		ev.append_array(r.ev)
	if not e.alive: return ev
	if no_attack_now(): return ev
	if res["intent"].is_empty():
		ev.append_array(_lash(e))     # 首领谁都打不到：隔空打最近的一只
		return ev
	if Glitch.mimics(e): ev.append_array(Glitch.wear(e, res))
	e.intent = res["intent"]
	if e.intent.get("dir", Vector2i.ZERO) != Vector2i.ZERO: e.facing = e.intent["dir"]
	_count_guard(res)
	ev.append_array(execute(e))
	return ev

## 兼容旧接口（测试、故障房）：can_move = false 时原地出手
func plan_one(e, can_move: bool) -> Array:
	if can_move: return act_one(e)
	var keep: int = e.rooted
	e.rooted = maxi(e.rooted, 1)
	var ev := act_one(e)
	e.rooted = keep
	return ev

## 守护目标每轮最多被 guard_attackers_max 个敌人打（AI 用 planned["n<uid>"] 计数）
func _count_guard(res: Dictionary) -> void:
	for v in res.get("victims", [res.get("victim", -1)]):
		var t := s.unit(int(v)) if int(v) >= 0 else null
		if t != null and t.side == "target" and Rules.obj_role(t) == "guard": planned["n%d" % t.uid] = int(planned.get("n%d" % t.uid, 0)) + 1

## 一个敌人这一轮的选择：{res, ev}。故障体先挑形态（ev = 变形），复制者在副本上试放我方的技能（26）
func _plan(e, can_move: bool) -> Dictionary:
	if Glitch.mimics(e): return {"res": Glitch.plan_mimic(self, e, can_move), "ev": []}
	if Glitch.shifts(e): return Glitch.plan_shift(self, e, can_move)
	return {"res": EnemyAI.plan(s, e, planned, lethal, claimed, can_move), "ev": []}

## 恐惧（40 §4，喵喵的结合的「恐惧 → Stay Far」）：走到离我方最远的格子，不攻击
func _run_away(e, can_move: bool) -> Array:
	var r := Rules.new(s)
	r.ev.append({"t": "fear", "uid": e.uid})
	if not can_move: return r.ev
	var reach := r.reachable(e)
	var danger := r.danger_cells()
	var best: Vector2i = e.pos
	var best_v := _far_score(e.pos)
	var cells: Array = reach.keys()
	cells.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c in cells:
		if danger.has(c) or s.spawn_points.has(c): continue
		var v := _far_score(c)
		if v > best_v: best = c; best_v = v
	if best != e.pos:
		r.actor = e
		r.walk(e, reach[best])
	return r.ev

## 离最近的我方有多远（恐惧的敌人挑最大的）
func _far_score(c: Vector2i) -> int:
	var near := 99
	for h in s.alive_units("hero"): near = mini(near, Rules.manhattan(c, h.pos))
	return near

## 傀儡（40 §4）：不走，用它这一轮的攻击打离它最近的另一个敌人（不管射程）
func _puppet_act(e) -> Array:
	var sk := EnemyAI.skill_now(e)
	if sk == "" or EnemyAI.intent_shape(sk) == "self": return []
	var best = null
	for o in s.alive_units("enemy"):
		if o == e: continue
		if best == null or Rules.manhattan(o.pos, e.pos) < Rules.manhattan(best.pos, e.pos): best = o
	if best == null: return []
	var d := Rules.dominant(best.pos - e.pos)
	e.intent = {"skill": sk, "dir": d, "offset": d, "puppet": best.uid}
	if d != Vector2i.ZERO: e.facing = d
	var ev := [{"t": "fear", "uid": e.uid}]
	ev.append_array(execute(e))
	return ev

## 首领隔空出手（2026-12-18：店主说关底首领都不怎么攻击）：轮到首领时走完了还是谁都打不到，
## 就隔空打离它最近的一只我方（或诱饵），伤害 = EnemyAI.lash_dmg（enemy_ai.json boss.lash）。不管射程、不看朝向；
## 同样守致死上限（这一轮已经打倒够多了，就不挑一下会被打倒的）
func _lash(e) -> Array:
	var n := EnemyAI.lash_dmg(e, s)
	var sk := EnemyAI.skill_of(e.kind)
	if n <= 0 or e.flee or sk == "": return []
	var rng := int(EnemyAI.DB.get("boss", {}).get("lash_range", 0))
	var cap := maxi(1, int(s.params.get("ai_lethal_cap", 1)))
	var pool: Array = s.alive_units("hero") + s.alive_units("target").filter(func(t): return Rules.obj_role(t) == "decoy")
	var best = null
	var best_k := []
	for t in pool:
		var dist := Rules.manhattan(t.pos, e.pos)
		if rng > 0 and dist > rng: continue
		if lethal.size() >= cap and n >= t.hp + t.shield: continue
		var k := [dist, t.hp + t.shield, t.uid]
		if best == null or k < best_k: best = t; best_k = k
	if best == null: return []
	var off: Vector2i = best.pos - e.pos
	var d := Rules.dominant(off)
	e.intent = {"skill": sk, "dir": d, "offset": off, "lash": best.uid}
	if d != Vector2i.ZERO: e.facing = d
	var ev := [{"t": "lash", "uid": e.uid, "cell": best.pos}]
	ev.append_array(execute(e))
	return ev

## 逃跑者（14 §3.2.2 击杀逃跑者）：不攻击，沿最短路往出口走；走到出口就逃掉了（这一场输）
func _flee(e, can_move: bool) -> Array:
	if not can_move or s.gprop(s.g(e.pos), "snare"): return []
	var dist := exit_dist()
	var r := Rules.new(s)
	var reach := r.reachable(e)
	var danger := r.danger_cells()
	var best: Vector2i = e.pos
	var best_d: int = dist.get(e.pos, 999)
	var cells: Array = reach.keys()
	cells.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c in cells:
		var d: int = dist.get(c, 999)
		if danger.has(c) and d > 0: continue
		if d < best_d:
			best = c; best_d = d
	if best == e.pos: return []
	r.actor = e
	r.walk(e, reach[best])
	if e.alive and exit_cells().has(e.pos):
		s.bump("escaped")
		e.alive = false
		r.ev.append({"t": "escape", "uid": e.uid, "cell": e.pos})
	return r.ev

func exit_cells() -> Array:
	return L.get("exit_cells", [])

## 每格离出口几步（绕开障碍，不管单位）
func exit_dist() -> Dictionary:
	var dist := {}
	var q: Array = []
	for c in exit_cells():
		dist[c] = 0; q.append(c)
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		for d in Rules.D4:
			var n: Vector2i = c + d
			if not s.in_bounds(n) or s.blocked(n) or dist.has(n): continue
			dist[n] = dist[c] + 1
			q.append(n)
	return dist

## 逃跑者离出口还有几步（HUD 用；没有逃跑者返回 -1）
func flee_left() -> int:
	var f := s.units.filter(func(u): return u.flee and u.alive)
	if f.is_empty(): return -1
	return int(exit_dist().get(f[0].pos, 99))

## 兼容旧接口：以前新钻出来 / 换了形态的敌人要原地补一次宣告；现在不预告（40），什么也不做
func plan_new() -> void:
	pass

## 当场放出敌人选好的攻击（e.intent），放完清掉；打倒了几个我方记进 lethal（致死上限：一轮最多打倒几个，40 §5）
func execute(e) -> Array:
	if not e.alive or e.intent.is_empty(): return []
	var up := {}
	for h in s.alive_units("hero"): up[h.uid] = h.hp + h.shield
	var was: String = str(e.intent.get("skill", ""))
	var miss := _glitch_miss(e)
	if miss.size():
		e.intent = {}
		return miss
	var ev := Rules.new(s).execute_intent(e)
	if was != "" and was == str(EnemyAI.clock_of(e.kind).get("skill", "")) and e.alive:
		e.clock = int(EnemyAI.clock_of(e.kind).get("every", 3)) + 1    # 放完大招，时钟重新开始（+1：这一轮末还会倒数一次，40 §6）
	e.intent = {}
	for uid in up:
		var h := s.unit(uid)
		if h == null or not h.alive: lethal[uid] = true
		elif h.hp + h.shield < int(up[uid]): planned["h%d" % uid] = int(planned.get("h%d" % uid, 0)) + 1    # 这一轮挨过打：后面的敌人少想打它（hit_again，40 §5）
	return ev

## 故障遗物（26 §6）：卡顿（每第 n 轮敌人的攻击全部不结算）、碰撞箱错位（敌人每 n 次攻击打空 1 次）。返回哑火事件；[] = 照常打
func _glitch_miss(e) -> Array:
	var lag := int(s.params.get("lag_every", 0))
	var every := int(s.params.get("enemy_miss_every", 0))
	if lag <= 0 and every <= 0: return []
	if EnemyAI.intent_shape(str(e.intent.get("skill", ""))) == "self" and not e.intent.get("mimic", false): return []
	var r := Rules.new(s)
	if lag > 0 and s.turn_no % lag == 0:
		r.relic_ev("r_gl_lag", e.pos)
		r.ev.append({"t": "fizzle", "uid": e.uid, "why": "lag"})
		return r.ev
	if every > 0:
		s.bump("glitch_attacks")
		if int(s.stats["glitch_attacks"]) % every == 0:
			r.relic_ev("r_gl_hitbox", e.pos)
			r.ev.append({"t": "fizzle", "uid": e.uid, "why": "hitbox"})
			return r.ev
	return []

# ---------------------------------------------------------------- 增援（06 §6）
## 场景回合结束后，排好下一轮的增援，出生点会提前一回合显示。
## 波次里的一项可以是种类名，也可以是 {"kind", "elite"}（精英）。
func schedule_spawns() -> void:
	s.pending_spawns = []
	_schedule_waves()
	_schedule_hatch()

## 目标物孵化（蛛丝茧，14 §3.2.4）：下一轮是孵化轮时，排在茧旁边第一个空格
func _schedule_hatch() -> void:
	var nxt := s.turn_no + 1
	for o in s.alive_units("target"):
		var h: Dictionary = Rules.OBJ.get(o.kind, {}).get("hatch", {})
		if h.is_empty() or nxt % int(h.get("every", 2)) != 0: continue
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]:
			var c: Vector2i = o.pos + d
			if not s.in_bounds(c) or s.blocked(c) or s.unit_at(c) != null: continue
			if s.pending_spawns.any(func(p): return p["cell"] == c): continue
			s.pending_spawns.append({"cell": c, "kind": str(h.get("kind", "crawler")), "from": o.uid})
			break

func _schedule_waves() -> void:
	var nxt := s.turn_no + 1
	var waves: Dictionary = L.get("waves", {})
	if not waves.has(nxt): return
	var kinds: Array = waves[nxt]
	if L.has("target_count"):
		# 生存 / 守护关：补到目标数量，每轮最多 spawn_max 只（默认 2，房间修正"回声"+1）
		var want: int = L["target_count"].get(nxt, 4)
		var n := clampi(want - s.alive_units("enemy").size(), 0, int(L.get("spawn_max", 2)))
		kinds = kinds.slice(0, n)
	var pts: Array = s.spawn_points.duplicate()
	if pts.is_empty(): return
	var used := {}
	for i in kinds.size():
		if i >= pts.size(): break
		var c: Vector2i = pts[(i + s.turn_no) % pts.size()]
		if used.has(c): continue
		used[c] = true
		var k = kinds[i]
		if k is Dictionary:
			var sp := {"cell": c, "kind": str(k["kind"]), "elite": bool(k.get("elite", false))}
			if k.has("affix"): sp["affix"] = str(k["affix"])
			s.pending_spawns.append(sp)
		else: s.pending_spawns.append({"cell": c, "kind": str(k)})

## 一个出生点钻出敌人。被堵住时：这只取消，站着的单位受 1 点伤害。
## 返回 {ev, unit}，unit 为 null 表示被堵住。
func emerge_one(sp: Dictionary) -> Dictionary:
	var r := Rules.new(s)
	var c: Vector2i = sp["cell"]
	if sp.has("from"):
		var src := s.unit(int(sp["from"]))
		if src == null or not src.alive: return {"ev": [], "unit": null, "cancel": true}   # 茧已经被打掉了
	var blocker := s.unit_at(c)
	if blocker:
		s.bump("blocks")
		r.damage(blocker, r.prm("spawn_block_dmg"), "堵门")
		return {"ev": r.ev, "unit": null}
	if s.blocked(c):
		# 出生点被阻挡地形（蜡块）封住：这只出不来
		s.bump("blocks")
		r.ev.append({"t": "spawn_sealed", "cell": c})
		return {"ev": r.ev, "unit": null}
	var u := place_enemy(s, sp["kind"], c, sp)
	if r._land_check(u, c): return {"ev": r.ev, "unit": u}    # 出生点是坑：刚钻出来就掉下去
	r.enter(u, c)
	return {"ev": r.ev, "unit": u}

## 放一只敌人。extra：{"elite": true}（血量 +elite_hp）/ {"boss": true, "hp": n}（首领，血量 +n）
static func place_enemy(st: GState, kind: String, c: Vector2i, extra := {}) -> GState.GUnit:
	var u := st.add_unit(kind, "enemy", c)
	var bonus := 0
	if extra.get("elite", false):
		u.elite = true; bonus += ELITE_HP
	if extra.get("boss", false):
		u.boss = true; bonus += int(extra.get("hp", 0))
	if extra.has("hp_add"): bonus += int(extra["hp_add"])
	if extra.get("flee", false): u.flee = true
	var afx := str(extra.get("affix", ""))
	if afx != "" and Rules.AFFIX.has(afx): u.affix = afx
	if Rules.unit_has_prop(u, "always_wet"): u.wet = true
	if Rules.unit_has_prop(u, "glitch"): u.glitch = kind     # 故障房（26）：变形以后还认得出来
	var ck: Dictionary = EnemyAI.clock_of(kind)
	if not ck.is_empty(): u.clock = int(ck.get("every", 3))
	var cy: Dictionary = EnemyAI.cycle_of(kind)
	if not cy.is_empty(): u.cyc = int(cy.get("every", 2))
	if bonus != 0:
		u.max_hp = maxi(1, u.max_hp + bonus); u.hp = u.max_hp
	scale_hp(st, u)
	# 多阶段 Boss（18 §6）：按 phase 链算好每个血量关卡（开场血量 × at）
	var k := kind
	var guard := 0
	while guard < 8:
		guard += 1
		var ph: Dictionary = EnemyAI.phase_of(k)
		if ph.is_empty(): break
		u.gates.append(maxi(1, roundi(u.max_hp * float(ph.get("at", 0.5)))))
		k = str(ph.get("to", ""))
	return u

## 敌人血量倍率：难度表 params.enemy_hp_pct（百分比，默认 100）× 设置里的「敌人血量」（params.enemy_hp_setting = 1 时才乘，
## 一局里的战斗卡才有；账号第一局的教学房间是 0）。所有加成算完以后整体乘，四舍五入，至少 1。多阶段首领的血量关卡按乘过的血量算
static func scale_hp(st: GState, u) -> void:
	if u.side != "enemy": return
	var m := int(st.params.get("enemy_hp_pct", 100)) / 100.0
	if int(st.params.get("enemy_hp_setting", 0)) > 0: m *= Settings.enemy_hp_mult()
	if is_equal_approx(m, 1.0): return
	u.max_hp = maxi(1, roundi(u.max_hp * m)); u.hp = u.max_hp

const ELITE_HP := 2

# ---------------------------------------------------------------- 多阶段 Boss（18 §6）
## 卡在血量关卡上的 Boss 换阶段：换种类（技能、移动、时钟、免疫跟着换）、清掉宣告，
## 地图 phases.<新种类> 的地形和增援同时生效；我方回合里换的，Boss 和新来的敌人原地重新宣告（敌方回合里换的，等移动宣告那一步）。
## 每次行动结算完调用（main._check_end、BattleSim._check），两边的调用点一样，读档回放一致。
func resolve_phases() -> Array:
	var out := []
	while s.phase_queue.size():
		var u := s.unit(int(s.phase_queue.pop_front()))
		if u == null or not u.alive: continue
		var ph: Dictionary = EnemyAI.phase_of(u.kind)
		var to := str(ph.get("to", ""))
		u.shifting = false
		if to == "": continue
		var r := Rules.new(s)
		r.ev.append({"t": "phase", "uid": u.uid, "from": u.kind, "to": to, "phase": u.phase,
			"name": str(ph.get("name", "")), "text": str(ph.get("text", "")), "cell": u.pos})
		u.kind = to
		u.move = int(Data.unit_def(to).get("move", u.move))
		u.intent = {}
		_shed(r, u)
		var ck: Dictionary = EnemyAI.clock_of(to)
		u.clock = int(ck.get("every", 3)) if not ck.is_empty() else 0
		var ops: Dictionary = L.get("phases", {}).get(to, {})
		var gs: Dictionary = ops.get("ground", {})
		var gnames: Array = gs.keys()
		gnames.sort()
		for gname in gnames:
			for p in gs[gname]:
				var c := Vector2i(int(p[0]), int(p[1]))
				if not s.in_bounds(c) or s.solid(c) or s.unit_at(c) != null: continue   # 有人站着的格子不塌
				r.set_ground(c, str(gname), "阶段")
		if Rules.unit_has_prop(u, "echoes"): r.ev.append_array(Glitch.spawn_echoes(self, u))   # 复制粘贴（26 §4）
		for sp in ops.get("spawn", []):
			var c := _free_near(Vector2i(int(sp["pos"][0]), int(sp["pos"][1])))
			if c == Vector2i(-1, -1): continue
			var e := place_enemy(s, str(sp["kind"]), c, sp)
			r.ev.append({"t": "phase_spawn", "uid": e.uid, "cell": c, "kind": e.kind})
			r.enter(e, c)
		if int(s.params.get("phase_heal", 0)) > 0:
			# 蝉蜕：Boss 每换一次阶段，我方所有单位回血
			r.relic_ev("r_cicada_shell", u.pos)
			for h in s.alive_units("hero"): r.heal(h, int(s.params["phase_heal"]))
		for k in ["heal", "shield"]:
			if int(ops.get(k, 0)) > 0:
				if k == "heal": r.heal(u, int(ops[k]))
				else: u.shield += int(ops[k])
		out.append_array(r.ev)
	if out.size() and s.phase != "enemy": plan_new()
	return out

## 离 c 最近的空地（能站人、不是坑、没有单位）；找不到返回 (-1, -1)
func _free_near(c: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := 999
	for y in s.h:
		for x in s.w:
			var n := Vector2i(x, y)
			if not s.is_free(n) or s.spawn_points.has(n): continue
			var d := Rules.manhattan(c, n)
			if d < bd: best = n; bd = d
	return best

# ---------------------------------------------------------------- 场景回合
## 火焰蔓延、乌云落雷、站在危险地形上的效果、持续时间；然后狂怒倒计时
## 有灾害时：一开始先结算落着的灾害，最后落下一轮的（16 §3）
func scene_round() -> Array:
	var sc := Rules.new(s)
	var ev := sc.hazard_phase() if s.hazards.size() else []
	ev.append_array(sc.scene_phase())
	sc.ev = []
	sc.end_enemy_round()
	ev.append_array(sc.ev)
	if s.hazard_rules.size(): ev.append_array(sc.drop_hazards(s.turn_no + 1))
	ev.append_array(boss_round())
	return ev

# ---------------------------------------------------------------- 机制 Boss 的轮末规则（19 §3）
## 换形态（cycle：每 every 轮换成 to）、双生（twin：倒下的一只被另一只救起来，一半血）。
## 换成的新种类不吃某种元素的状态（热水龙头不叠燃烧）：身上已有的那种状态清掉
func _shed(r: Rules, u) -> void:
	var ri: Array = Rules.unit_rule(u).get("reaction_immune", [])
	if ri.has("火") and u.burn > 0:
		u.burn = 0; r.status_ev(u, "extinguish")
	if ri.has("毒") and u.poison > 0:
		u.poison = 0; r.status_ev(u, "cure")
	if ri.has("霜") and u.chill > 0:
		u.chill = 0; r.status_ev(u, "warm")

## 换了形态 / 被救起来的单位原地重新宣告（照样先预告再打）
func boss_round() -> Array:
	var r := Rules.new(s)
	for e in enemies_in_order():
		var cy: Dictionary = EnemyAI.cycle_of(e.kind)
		if cy.is_empty() or e.cyc <= 0: continue
		e.cyc -= 1
		if e.cyc > 0: continue
		var to := str(cy.get("to", ""))
		if to == "" or Data.unit_def(to).is_empty(): continue
		r.ev.append({"t": "cycle", "uid": e.uid, "from": e.kind, "to": to, "name": str(cy.get("name", "")), "cell": e.pos})
		e.kind = to
		e.move = int(Data.unit_def(to).get("move", e.move))
		e.intent = {}
		e.cyc = int(EnemyAI.cycle_of(to).get("every", 2))
		_shed(r, e)
		for op in cy.get("ops", []): r._self_op(e, op)      # 红绿灯换灯时放车过去（22 §4）
		if Rules.unit_has_prop(e, "always_wet"): e.wet = true
		elif e.wet and str(cy.get("dry", "")) == "yes": e.wet = false
	var dead := s.units.filter(func(u): return not u.alive and u.side == "enemy" and str(Rules.unit_rule(u).get("twin", "")) != "")
	dead.sort_custom(func(a, b): return a.uid < b.uid)
	for u in dead:
		var tw := str(Rules.unit_rule(u).get("twin", ""))
		var mates := s.units.filter(func(o): return o.alive and o.kind == tw)
		if mates.is_empty() or int(s.stats.get("escaped", 0)) > 0: continue
		var c := _free_near(mates[0].pos)
		if c == Vector2i(-1, -1): continue
		u.alive = true
		u.pos = c
		u.hp = maxi(1, ceili(u.max_hp / 2.0))
		u.burn = 0; u.poison = 0; u.chill = 0; u.frozen = 0; u.rooted = 0; u.shield = 0
		u.intent = {}
		r.ev.append({"t": "revive", "uid": u.uid, "cell": c, "hp": u.hp, "by": mates[0].uid})
		r.enter(u, c)
	if r.ev.size(): plan_new()
	return r.ev

# ---------------------------------------------------------------- 胜负
## 随时可以检查的胜负（14 §3.2.1 的"即时"）："win" / "lose" / ""
func result() -> String:
	if s.alive_units("hero").is_empty(): return "lose"
	var goal: String = L.get("goal", "")
	if goal == "guard" and s.alive_units("target").filter(func(o): return Rules.obj_role(o) == "guard").is_empty(): return "lose"
	if goal == "sweep" and s.alive_units("enemy").is_empty() and s.pending_spawns.is_empty():
		for r in L.get("waves", {}):
			if r > s.turn_no: return ""
		return "win"
	if goal == "boss" and int(s.stats.get("escaped", 0)) > 0: return "lose"     # Boss 是逃跑者（阁楼鼠王，19 §2）：跑掉就输
	if goal == "boss" and not s.units.any(func(u): return u.boss and u.alive): return "win"
	if goal == "destroy" and destroyed() >= int(L.get("need", 1)): return "win"
	if goal == "assassinate":
		if int(s.stats.get("escaped", 0)) > 0: return "lose"
		if not s.units.any(func(u): return u.flee and u.alive): return "win"
	return ""

## 摧毁了几个目标物
func destroyed() -> int:
	return s.units.filter(func(u): return Rules.obj_role(u) == "destroy" and not u.alive).size()

## 一轮（敌方 + 场景回合）结束后的判定（14 §3.2.1 的"轮末"）："win" / "lose" / ""
func round_end() -> String:
	var goal: String = L.get("goal", "")
	var last := s.turn_no >= rounds()
	match goal:
		"survive", "guard":
			return "win" if last else ""
		"terraform":
			if terraform_done(): return "win"
			return "lose" if last else ""
		"sweep":
			return "lose" if int(L.get("rounds", 0)) > 0 and last else ""
		"destroy", "assassinate":
			return "lose" if last else ""
	return ""

## 生存 / 守护关撑满回合就赢（平衡报告用的旧接口）
func rounds_done() -> bool:
	return round_end() == "win"

## 地形改造（14 §3.2.2）：clear = 指定地面格数为 0；cover = zone 里指定地面 ≥ need
func terraform_done() -> bool:
	return terraform_count() == 0 if L.get("mode", "clear") == "clear" else terraform_count() >= int(L.get("need", 1))

func terraform_count() -> int:
	var grounds: Array = L.get("ground", [])
	var cells: Array = L.get("zone_cells", [])
	var n := 0
	if cells.is_empty():
		for c in s.ground:
			if s.ground[c] in grounds: n += 1
	else:
		for c in cells:
			if s.g(c) in grounds: n += 1
	return n
