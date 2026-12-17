extends Node
## 局内存档（14 §6、S8）：局状态读写不丢东西、读档后的结果和不读档一样、战斗操作日志回放、.bak 兜底、
## 读档回到战斗场景（main.gd 的 _resume_battle）。
## 运行：Godot --headless --path Game/godot res://tests/run_save_test.tscn

const HEROES := ["fire01", "poison01", "water01", "elec01"]
const PROFILE := "user://save_test_profile.json"
var fails := 0

func check(cond: bool, msg: String) -> bool:
	if not cond:
		fails += 1
		push_error("RUN_SAVE_TEST FAIL: " + msg)
		print("  FAIL ", msg)
	return cond

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	go.call_deferred()

func go() -> void:
	RunSave.path = "user://save_test_run.json"
	RunSave.clear()
	test_roundtrip()
	test_same_future()
	test_replay()
	test_files()
	await test_resume_scene()
	await test_resume_deploy()
	RunSave.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))
	print("RUN_SAVE_RESULT ", "FAIL %d" % fails if fails else "PASS")
	get_tree().quit(1 if fails else 0)

## 走一段：每个节点用 rng 做一个决定（战斗结果随机给）
func _step(run: RunState, rng: RandomNumberGenerator) -> void:
	match run.phase:
		"doors": Expedition.choose_door(run, rng.randi_range(0, run.door_offer.size() - 1))
		"cards": Expedition.choose_card(run, rng.randi_range(0, run.card_offer.size() - 1))
		"event":
			var ok: Array = RunEvents.def(run.event)["options"].filter(func(o): return RunEvents.option_ok(run, o))
			var o: Dictionary = ok[rng.randi_range(0, ok.size() - 1)]
			var ch := RunEvents.pick_choices(run, o)
			RunEvents.choose(run, run.event, o["id"], ch[0] if ch.size() else "")
		"shop":
			RunShop.buy(run, rng.randi_range(0, run.shop["slots"].size() - 1))
			RunShop.refresh(run)
			RunShop.leave(run)
		"node":
			Expedition.battle_done(run, {"win": rng.randf() < 0.9, "all_down": false, "stats": {"hero_downs": 0, "hero_dmg": rng.randi_range(0, 5)}, "turn_no": 4})
	while run.pending.size() and run.phase != "end":
		var p: Dictionary = run.pending[0]
		Expedition.take_pending(run, p["ids"][0] if p["kind"] != "recruit" else "")

func _json(run: RunState) -> String:
	return JSON.stringify(RunSave.encode(run.to_dict()), "", true)

## 存档 → 读回来 → 再存，两次内容一样
func test_roundtrip() -> void:
	for sd in [11, 12, 13, 4000000000]:
		var run := RunState.start(sd)
		Expedition.begin(run, HEROES, false, {"spare": [], "last_run": "lose"})
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		for i in 14:
			if run.phase == "end": break
			_step(run, rng)
		RunSave.save(run.to_dict(), {"team": HEROES})
		var d := RunSave.load_save()
		if not check(not d.is_empty(), "读得回来（种子 %d）" % sd): continue
		var back: RunState = d["run"]
		check(_json(back) == _json(run), "存档前后局状态一样（种子 %d，%s）" % [sd, run.phase])
		check(back.seed_value == sd, "64 位种子不丢精度（%d）" % sd)

## 读档后接着走，和不读档走出来的结果一样（随机全部无状态派生，遗物流的计数也存了）
func test_same_future() -> void:
	for sd in [21, 22, 23]:
		var a := RunState.start(sd)
		Expedition.begin(a, HEROES)
		var ra := RandomNumberGenerator.new()
		ra.seed = sd
		for i in 8:
			if a.phase != "end": _step(a, ra)
		RunSave.save(a.to_dict(), {"team": HEROES})
		var b: RunState = RunSave.load_save()["run"]
		var rb := RandomNumberGenerator.new()
		rb.state = ra.state
		for i in 30:
			if a.phase != "end": _step(a, ra)
			if b.phase != "end": _step(b, rb)
		check(_json(a) == _json(b), "读档后走完一局，结果和不读档一样（种子 %d）" % sd)

func _fp(s: GState) -> String:
	var us := []
	for u in s.units: us.append([u.uid, u.kind, u.alive, u.pos, u.hp, u.max_hp, u.shield, u.burn, u.poison, u.wet, u.rage, u.intent])
	var g := []
	for c in s.ground: g.append([c, s.ground[c], s.gtime.get(c, -1)])
	g.sort()
	return JSON.stringify([s.turn_no, s.heart, us, g, s.pending_spawns.size(), s.stats])

## 操作日志：自动玩家打几回合并记下操作；经过 JSON 以后在新的一场里回放，状态完全一样
func test_replay() -> void:
	var n := 0
	for sd in [31, 32, 33, 34, 35, 36]:
		var run := RunState.start(sd)
		Expedition.begin(run, HEROES)
		Expedition.choose_door(run, 0)
		Expedition.choose_card(run, 0)
		var L := Expedition.level_of(run.card, run)
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var party: Array = ["fire01", "water01", "elec01"] if sd % 2 else ["poison01", "fire01", "water01"]
		var a := BattleSim.new(L, party, run.relics, 77 + sd, {}, 1)
		a.recording = true
		a.open()
		var turns: int = 2 + sd % 3
		for t in turns:
			if a.result != "": break
			a.bot_turn(1.0, rng)
			if t < turns - 1: a.end_turn()
		# 最后一回合只走了一半（没结束回合）：读档要回到这里
		var txt := JSON.stringify(RunSave.encode({"log": a.actions}))
		var log: Array = RunSave.decode(Rules._ints(JSON.parse_string(txt)))["log"]
		var b := BattleSim.new(L, party, run.relics, 77 + sd, {}, 1)
		b.open()
		var ok := true
		for act in log: ok = ok and b.apply(act)
		check(ok, "回放每一条都能执行（种子 %d）" % sd)
		check(_fp(a.s) == _fp(b.s), "回放后的战斗状态和当时一样（种子 %d，%d 条操作）" % [sd, log.size()])
		n += log.size()
	check(n > 10, "回放测试里真的有操作（%d 条）" % n)

## 写文件：主文件坏了读 .bak；clear 删干净
func test_files() -> void:
	var run := RunState.start(41)
	Expedition.begin(run, HEROES)
	RunSave.save(run.to_dict(), {"team": HEROES})
	Expedition.choose_door(run, 0)
	RunSave.save(run.to_dict(), {"team": HEROES})
	check(FileAccess.file_exists(RunSave.path + ".bak"), "第二次写时留下 .bak")
	var f := FileAccess.open(RunSave.path, FileAccess.WRITE)
	f.store_string("{坏掉的")
	f.close()
	var d := RunSave.load_save()
	check(not d.is_empty() and d["run"].phase == "doors", "主文件坏了，读 .bak（上一份）")
	RunSave.clear()
	check(not RunSave.exists(), "clear 以后没有存档")

## 读档回到战斗场景：开一局、进战斗、存一份带操作日志的存档，再从安全屋"继续"
func test_resume_scene() -> void:
	var tree := get_tree()
	Meta.profile = Profile.create(PROFILE)
	Meta.profile.runs_done = 2
	var team: Array = Meta.profile.kinds()
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	Meta.start_run(team, lo)
	var run := RunState.current
	run.calm = 5      # 下面按 5 算倒地扣了多少（开局值随局外成长变）
	Expedition.choose_door(run, 0)
	Expedition.choose_card(run, 0)
	var party: Array = team.slice(0, 3)
	var los := {}
	for k in party: los[k] = Meta.battle_loadout(k)
	var bseed := run.battle_seed(run.room_index * 16 + run.node_index)
	var L := Expedition.level_of(run.card, run)
	var sim := BattleSim.new(L, party, run.relics, bseed, los, run.room_index)
	sim.recording = true
	check(sim.deploy(Deploy.bot_plan(sim.s, L)), "开打前布阵（28）")
	sim.open()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	sim.bot_turn(0.0, rng)
	sim.end_turn()
	sim.bot_turn(0.0, rng)
	run.party = party
	Meta.note_battle(party)
	RunSave.save(run.to_dict(), Meta.run, {"heroes": party, "loadouts": los, "seed": bseed, "seed_i": run.room_index, "deploy": sim.placed, "log": sim.actions})
	# 退出游戏
	Meta.run = {}
	RunState.current = null
	check(Meta.can_resume(), "安全屋看得到没走完的一局")
	tree.current_scene = null
	check(Meta.resume(), "读档成功")
	await tree.scene_changed
	await tree.create_timer(0.5).timeout
	var game = tree.current_scene
	check(game.s != null and _fp(game.s) == _fp(sim.s), "战斗场景回放到最后一次操作之后")
	check(game.phase == "player" or game.over, "回到我方回合（%s）" % game.phase)
	# 这一场在回放里已经打完的（赢了 / 全倒），结算会再动安稳度，不比
	check(sim.result != "" or RunState.current.calm == 5 - int(sim.s.stats.get("hero_downs", 0)), "倒地的安稳度回放时重新扣（不多扣）")
	# 自动玩家可能在这两回合里就赢了（地图 / 敌人池换过以后），赢了以后的操作不再回放，日志会短一截
	check(game.battle_log.size() == sim.actions.size() or sim.result != "", "继续记日志（%d / %d）" % [game.battle_log.size(), sim.actions.size()])
	# 放弃：结算，删存档
	Meta.end_run("abandon")
	await tree.scene_changed
	check(not RunSave.exists(), "放弃以后删掉局内存档")

## 布阵摆到一半退出（存档里有这一场、没有站位、没有操作）：读档回到布阵；点开战以后站位存进存档（28）
func test_resume_deploy() -> void:
	var tree := get_tree()
	Meta.profile = Profile.create(PROFILE)
	Meta.profile.runs_done = 2
	var team: Array = Meta.profile.kinds()
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	Meta.start_run(team, lo)
	var run := RunState.current
	Expedition.choose_door(run, 0)
	Expedition.choose_card(run, 0)
	var party: Array = team.slice(0, 3)
	var los := {}
	for k in party: los[k] = Meta.battle_loadout(k)
	var bseed := run.battle_seed(run.room_index * 16 + run.node_index)
	run.party = party
	Meta.note_battle(party)
	RunSave.save(run.to_dict(), Meta.run, {"heroes": party, "loadouts": los, "seed": bseed, "seed_i": run.room_index, "log": []})
	Meta.run = {}
	RunState.current = null
	tree.current_scene = null
	check(Meta.resume(), "读档成功（布阵中）")
	await tree.scene_changed
	var game = tree.current_scene
	for i in 120:
		if game.phase == "deploy": break
		await tree.create_timer(0.1).timeout
	check(game.phase == "deploy", "回到布阵（%s）" % game.phase)
	check(Meta.run["members"][party[0]]["battles"] == 1, "回到布阵不重复记出场")
	var h = game.s.alive_units("hero")[0]
	var z: Array = game.deploy_zone
	var dest: Vector2i = z.filter(func(c): return game.s.unit_at(c) == null)[0]
	game._deploy_move(h, dest)
	game._end_turn()
	for i in 120:
		if game.phase == "player" or game.over: break
		await tree.create_timer(0.1).timeout
	check(game.phase == "player", "开战以后到我方回合")
	var d := RunSave.load_save()
	var dep: Dictionary = d.get("battle", {}).get("deploy", {})
	check(dep.get(h.kind, Vector2i(-1, -1)) == dest, "站位存进了存档：%s" % [dep])
	Meta.end_run("abandon")
	await tree.scene_changed
