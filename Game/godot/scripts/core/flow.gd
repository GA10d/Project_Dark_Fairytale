class_name Flow
extends RefCounted
## 回合流程里的规则部分（纯数据，不碰画面）：敌人行动与宣告、增援、场景回合、胜负判定。
## main.gd 和自动测试都走这里，保证游戏里跑的和测试测的是同一套逻辑。

var s: GState
var L: Dictionary
# 本轮宣告用的登记（06 §5：已计划伤害、致死上限、已被瞄准的格子）
var planned := {}
var lethal := {}
var claimed := {}

func _init(state: GState, level: Dictionary) -> void:
	s = state
	L = level

# ---------------------------------------------------------------- 开战
## 遗物的开战触发器（雨夜、漏气的瓶子、碎镜子）。放好单位以后、敌人第一次宣告之前调用。
func battle_start() -> Array:
	return Relics.battle_start(s)

## 开场宣告之后：断线木偶让第 1 回合的敌人只移动、不攻击（清掉开场宣告）
func after_opening() -> Array:
	if int(s.params.get("opening_no_attack", 0)) <= 0: return []
	var r := Rules.new(s)
	var any := false
	for e in s.alive_units("enemy"):
		if not e.intent.is_empty():
			e.intent = {}; any = true
	if any: r.relic_ev("r_broken_puppet")
	return r.ev

## 生存 / 守护关要撑的回合数（旧怀表 −1，至少 1）
func rounds() -> int:
	return maxi(1, int(L.get("rounds", 0)) + int(s.params.get("goal_rounds_delta", 0)))

# ---------------------------------------------------------------- 敌人宣告
## 新一轮宣告前清空登记
func begin_plan() -> void:
	planned = {}
	lethal = {}
	claimed = {}

## 按 uid 顺序排好的、还活着的敌人
func enemies_in_order() -> Array:
	var es := s.alive_units("enemy")
	es.sort_custom(func(a, b): return a.uid < b.uid)
	return es

## 一个敌人：（可选）移动，然后宣告下回合的攻击。返回移动产生的事件。
func plan_one(e, can_move: bool) -> Array:
	if not e.alive: return []
	e.intent = {}
	if can_move and s.gprop(s.g(e.pos), "snare"):
		can_move = false      # 缠足：站在荆棘上的敌人不能移动，只能原地宣告
		var rr := Rules.new(s); rr.relic_ev("r_bound_feet", e.pos)
		_declare(e, EnemyAI.plan(s, e, planned, lethal, claimed, false))
		return rr.ev
	var res := EnemyAI.plan(s, e, planned, lethal, claimed, can_move)
	var ev := []
	if can_move and res["path"].size() > 0:
		var r := Rules.new(s)
		r.actor = e
		r.walk(e, res["path"])
		ev = r.ev
	if not e.alive: return ev
	_declare(e, res)
	return ev

func _declare(e, res: Dictionary) -> void:
	e.intent = res["intent"]
	if s.turn_no == 0 and not e.intent.is_empty() and int(s.params.get("hide_intent_dmg_turn1", 0)) > 0:
		e.intent["masked"] = true     # 夜惊：第 1 回合的意图不显示伤害
	EnemyAI.commit(s, planned, lethal, res)
	if not e.intent.is_empty():
		if e.intent["dir"] != Vector2i.ZERO: e.facing = e.intent["dir"]
		for c in Rules.new(s).intent_cells(e): claimed[c] = true

## 刚钻出来的敌人：原地宣告。先把老敌人的宣告登记进来，避免重复瞄准。
func plan_new() -> void:
	begin_plan()
	var r := Rules.new(s)
	for e in enemies_in_order():
		if e.intent.is_empty(): continue
		var hc := r.intent_cells(e)
		for c in hc: claimed[c] = true
		var t0 = s.unit_at(hc[0]) if hc.size() else null
		if t0 and t0.side != "enemy":
			EnemyAI.commit(s, planned, lethal, {"victim": t0.uid, "intent": e.intent})
	for e in enemies_in_order():
		if e.intent.is_empty():
			_declare(e, EnemyAI.plan(s, e, planned, lethal, claimed, false))

## 执行一个敌人宣告的攻击，执行后清掉意图
func execute(e) -> Array:
	if not e.alive or e.intent.is_empty(): return []
	var ev := Rules.new(s).execute_intent(e)
	e.intent = {}
	return ev

# ---------------------------------------------------------------- 增援（06 §6）
## 场景回合结束后，排好下一轮的增援，出生点会提前一回合显示。
## 波次里的一项可以是种类名，也可以是 {"kind", "elite"}（精英）。
func schedule_spawns() -> void:
	s.pending_spawns = []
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
		if k is Dictionary: s.pending_spawns.append({"cell": c, "kind": str(k["kind"]), "elite": bool(k.get("elite", false))})
		else: s.pending_spawns.append({"cell": c, "kind": str(k)})

## 一个出生点钻出敌人。被堵住时：这只取消，站着的单位受 1 点伤害。
## 返回 {ev, unit}，unit 为 null 表示被堵住。
func emerge_one(sp: Dictionary) -> Dictionary:
	var r := Rules.new(s)
	var c: Vector2i = sp["cell"]
	var blocker := s.unit_at(c)
	if blocker:
		s.bump("blocks")
		r.damage(blocker, r.prm("spawn_block_dmg"), "堵门")
		return {"ev": r.ev, "unit": null}
	var u := place_enemy(s, sp["kind"], c, sp)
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
	if bonus != 0:
		u.max_hp = maxi(1, u.max_hp + bonus); u.hp = u.max_hp
	return u

const ELITE_HP := 2

# ---------------------------------------------------------------- 场景回合
## 火焰蔓延、乌云落雷、站在危险地形上的效果、持续时间；然后狂怒倒计时
func scene_round() -> Array:
	var sc := Rules.new(s)
	var ev := sc.scene_phase()
	sc.ev = []
	sc.end_enemy_round()
	ev.append_array(sc.ev)
	return ev

# ---------------------------------------------------------------- 胜负
## 随时可以检查的胜负（14 §3.2.1 的"即时"）："win" / "lose" / ""
func result() -> String:
	if s.alive_units("hero").is_empty(): return "lose"
	var goal: String = L.get("goal", "")
	if goal == "guard" and s.alive_units("target").is_empty(): return "lose"
	if goal == "sweep" and s.alive_units("enemy").is_empty() and s.pending_spawns.is_empty():
		for r in L.get("waves", {}):
			if r > s.turn_no: return ""
		return "win"
	if goal == "boss" and not s.units.any(func(u): return u.boss and u.alive): return "win"
	return ""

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
