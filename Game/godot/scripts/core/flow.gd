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
## 场景回合结束后，排好下一轮的增援，出生点会提前一回合显示
func schedule_spawns() -> void:
	s.pending_spawns = []
	var nxt := s.turn_no + 1
	var waves: Dictionary = L.get("waves", {})
	if not waves.has(nxt): return
	var kinds: Array = waves[nxt]
	if L.has("target_count"):
		# 生存 / 守护关：补到目标数量，每轮最多 2 只
		var want: int = L["target_count"].get(nxt, 4)
		var n := clampi(want - s.alive_units("enemy").size(), 0, 2)
		kinds = kinds.slice(0, n)
	var pts: Array = s.spawn_points.duplicate()
	if pts.is_empty(): return
	var used := {}
	for i in kinds.size():
		if i >= pts.size(): break
		var c: Vector2i = pts[(i + s.turn_no) % pts.size()]
		if used.has(c): continue
		used[c] = true
		s.pending_spawns.append({"cell": c, "kind": kinds[i]})

## 一个出生点钻出敌人。被堵住时：这只取消，站着的单位受 1 点伤害。
## 返回 {ev, unit}，unit 为 null 表示被堵住。
func emerge_one(sp: Dictionary) -> Dictionary:
	var r := Rules.new(s)
	var c: Vector2i = sp["cell"]
	var blocker := s.unit_at(c)
	if blocker:
		r.damage(blocker, r.prm("spawn_block_dmg"), "堵门")
		return {"ev": r.ev, "unit": null}
	var u := s.add_unit(sp["kind"], "enemy", c)
	r.enter(u, c)
	return {"ev": r.ev, "unit": u}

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
## 随时可以检查的胜负："win" / "lose" / ""
func result() -> String:
	if s.alive_units("hero").is_empty(): return "lose"
	if L.get("goal") == "guard" and s.alive_units("target").is_empty(): return "lose"
	if L.get("goal") == "sweep" and s.alive_units("enemy").is_empty() and s.pending_spawns.is_empty():
		for r in L.get("waves", {}):
			if r > s.turn_no: return ""
		return "win"
	return ""

## 一轮（敌方 + 场景回合）结束后：生存 / 守护关撑满回合就赢
func rounds_done() -> bool:
	return L.get("goal") in ["survive", "guard"] and s.turn_no >= rounds()
