class_name BattleSim
extends RefCounted
## 一场战斗的无画面推进，顺序和 main.gd 的演出完全一样（开场 → 我方回合 → 敌方回合 → 场景回合 → 轮末判定）。
## 整局测试用它让自动玩家打完一整局；局内存档（S8）读档时也用它回放操作日志。

var s: GState
var flow: Flow
var L: Dictionary
var result := ""          # win / lose / ""（还在打）
var recording := false    # 记下操作（测试局内存档的回放用，格式同 main.gd 的 _log）
var actions: Array = []
var placed := {}          # 开打前摆好的站位 {种类: 格子}（28；空 = 地图默认 / 突袭打散）

## seed_i：Levels.build_from 的第 3 个参数（障碍外观），读档回放时要和当时一样
func _init(level: Dictionary, heroes: Array, relics := [], battle_seed := 0, loadouts := {}, seed_i := 0) -> void:
	L = level
	s = Levels.build_from(L, heroes, seed_i, relics, battle_seed)
	for u in s.alive_units("hero"):
		if loadouts.has(u.kind): u.loadout = loadouts[u.kind]
	flow = Flow.new(s, L)

## 开打前布阵（28）：按 {种类: 格子} 摆好；要在 open() 之前调用。不合法的整组不摆，返回 false
func deploy(placement: Dictionary) -> bool:
	if placement.is_empty(): return true
	var ok := Deploy.apply(s, L, placement)
	if ok: placed = Deploy.placement_of(s)
	return ok

## 开场：遗物开战触发器 → 敌人原地宣告 → 开场之后 → 排第一波增援 → 第一个我方回合
func open() -> void:
	flow.battle_start()
	flow.begin_plan()
	for e in flow.enemies_in_order(): flow.plan_one(e, false)
	flow.after_opening()
	flow.schedule_spawns()
	_player_turn()

func _check() -> bool:
	if result != "": return true
	if s.phase_queue.size(): flow.resolve_phases()     # 多阶段 Boss 换阶段（和 main._check_end 同一个点）
	result = flow.result()
	return result != ""

func _player_turn() -> void:
	Rules.new(s).start_player_turn()
	_check()

func move(h, path: Array) -> void:
	if result != "" or path.is_empty(): return
	var r := Rules.new(s)
	r.actor = h
	r.walk(h, path)
	h.moved = true
	if recording: actions.append({"t": "move", "u": h.uid, "path": path.duplicate()})
	_check()

func cast(h, sk: Dictionary, t: Dictionary) -> void:
	if result != "": return
	var ex := Bot.extra_for(sk, t)
	if recording: actions.append({"t": "cast", "u": h.uid, "skill": sk["id"], "cell": t["cell"], "dir": t["dir"], "extra": ex})
	Rules.new(s).cast(h, sk, t["cell"], t["dir"], ex)
	_check()

## 按存档里的一条操作推进（RunSave 的 log；格式见 main.gd 的 _log）。返回能不能执行
func apply(a: Dictionary) -> bool:
	if result != "": return false
	match a.get("t", ""):
		"move":
			var h := s.unit(int(a["u"]))
			if h == null or not h.alive or h.moved: return false
			move(h, a["path"])
		"cast":
			var h := s.unit(int(a["u"]))
			if h == null or not h.alive or h.acted: return false
			var sk := {}
			for x in Data.skills_of(h.kind):
				if x["id"] == a["skill"]: sk = x
			if sk.is_empty(): return false
			Rules.new(s).cast(h, sk, a["cell"], a["dir"], a.get("extra", {}))
			_check()
		"end":
			end_turn()
		_:
			return false
	return true

## 结束我方回合：DoT → 执行宣告 → 移动并宣告 → 增援 → 新敌人宣告 → 场景回合 → 轮末判定 → 排增援 → 下一个我方回合
func end_turn() -> void:
	if result != "": return
	if recording: actions.append({"t": "end"})
	Rules.new(s).dot_phase()
	if _check(): return
	for e in flow.enemies_in_order():
		if not e.alive or e.intent.is_empty(): continue
		flow.execute(e)
		if _check(): return
	flow.begin_plan()
	for e in flow.enemies_in_order(): flow.plan_one(e, true)
	for sp in s.pending_spawns: flow.emerge_one(sp)
	s.pending_spawns = []
	flow.plan_new()
	flow.scene_round()
	if _check(): return
	var re := flow.round_end()
	if re != "":
		result = re
		return
	flow.schedule_spawns()
	_player_turn()

## 自动玩家打一个我方回合（Bot.best_plan，只看一步）。
## 每一步给还没行动的每只怪物都算一个最好方案，先做分最高的那只（谁先动很重要：先推开再打、先灭火再走）；
## Bot.legacy 时按固定顺序（旧行为）
func bot_turn(noise := 0.0, rng: RandomNumberGenerator = null) -> void:
	var goal := _bot_goal()
	var done := {}
	while result == "":
		var h = null
		var plan := {}
		for u in s.alive_units("hero"):
			if u.acted or done.has(u.uid): continue
			var p := Bot.best_plan(s, u, noise, rng, goal)
			if p.is_empty(): continue
			if h == null or p["score"] > plan["score"]:
				h = u; plan = p
			if Bot.legacy or not Bot.pick_order: break
		if h == null: return
		done[h.uid] = true
		move(h, plan["path"])
		if result != "" or not h.alive: continue
		var sk: Dictionary = plan["sk"]
		if sk.is_empty(): continue      # 只走位
		var t = null
		for tt in Rules.new(s).targets(h, sk):
			if tt["cell"] == plan["t"]["cell"] and tt["dir"] == plan["t"]["dir"]: t = tt
		if t == null or not Rules.new(s).skill_usable(h, sk): continue
		cast(h, sk, t)

## 给自动玩家的目标信息：type、地形改造的 {mode, ground, need, zone_cells}、逃跑者的出口 exits
func _bot_goal() -> Dictionary:
	var g := {"type": str(L.get("goal", "")), "exits": L.get("exit_cells", [])}
	if g["type"] == "terraform":
		g.merge({"mode": L.get("mode", "clear"), "ground": L.get("ground", []), "need": L.get("need", 1), "zone_cells": L.get("zone_cells", [])})
	return g

## 自动打完一整场（最多 max_rounds 轮，超时算输）
## 能布阵的战斗先按 Deploy.bot_plan 摆好（auto_deploy = false 时用地图默认站位）
func bot_play(noise := 0.0, rng: RandomNumberGenerator = null, max_rounds := 12, auto_deploy := true) -> String:
	if auto_deploy: deploy(Deploy.bot_plan(s, L))
	open()
	for i in max_rounds:
		if result != "": break
		bot_turn(noise, rng)
		end_turn()
	if result == "": result = "lose"
	return result
