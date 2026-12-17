class_name BattleSim
extends RefCounted
## 一场战斗的无画面推进，顺序和 main.gd 的演出完全一样（开场 → 我方回合 → 敌方回合 → 场景回合 → 轮末判定）。
## 整局测试用它让自动玩家打完一整局；局内存档（S8）读档时也用它回放操作日志。

var s: GState
var flow: Flow
var L: Dictionary
var result := ""          # win / lose / ""（还在打）

func _init(level: Dictionary, heroes: Array, relics := [], battle_seed := 0, loadouts := {}) -> void:
	L = level
	s = Levels.build_from(L, heroes, 0, relics, battle_seed)
	for u in s.alive_units("hero"):
		if loadouts.has(u.kind): u.loadout = loadouts[u.kind]
	flow = Flow.new(s, L)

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
	_check()

func cast(h, sk: Dictionary, t: Dictionary) -> void:
	if result != "": return
	Rules.new(s).cast(h, sk, t["cell"], t["dir"], Bot.extra_for(sk, t))
	_check()

## 结束我方回合：DoT → 执行宣告 → 移动并宣告 → 增援 → 新敌人宣告 → 场景回合 → 轮末判定 → 排增援 → 下一个我方回合
func end_turn() -> void:
	if result != "": return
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

## 自动玩家打一个我方回合（Bot.best_plan，和平衡报告一样只看一步）
func bot_turn(noise := 0.0, rng: RandomNumberGenerator = null) -> void:
	var hs := s.alive_units("hero")
	for h in hs:
		if result != "": return
		if not h.alive or h.acted: continue
		var plan := Bot.best_plan(s, h, noise, rng)
		if plan.is_empty(): continue
		move(h, plan["path"])
		if result != "" or not h.alive: continue
		var sk: Dictionary = plan["sk"]
		var t = null
		for tt in Rules.new(s).targets(h, sk):
			if tt["cell"] == plan["t"]["cell"] and tt["dir"] == plan["t"]["dir"]: t = tt
		if t == null or not Rules.new(s).skill_usable(h, sk): continue
		cast(h, sk, t)

## 自动打完一整场（最多 max_rounds 轮，超时算输）
func bot_play(noise := 0.0, rng: RandomNumberGenerator = null, max_rounds := 12) -> String:
	open()
	for i in max_rounds:
		if result != "": break
		bot_turn(noise, rng)
		end_turn()
	if result == "": result = "lose"
	return result
