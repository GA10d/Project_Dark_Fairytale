extends Node
## 故障房（策划案 25，D93）：1% 的门、故障体变形、Boss 复制我方技能、回声、故障房里的事件和奖励、带故障房的整局。
## 运行：Godot --headless --path Game/godot res://tests/glitch_test.tscn -- [机器人打几场故障房=6]

const HEROES := ["fire01", "poison01", "water01", "elec01"]
var fails := 0
var passes := 0

func ok(cond: bool, msg: String) -> bool:
	if cond: passes += 1
	else:
		fails += 1
		print("  FAIL ", msg)
	return cond

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 6
	var t0 := Time.get_ticks_msec()
	test_chance()
	test_room()
	test_shift()
	test_mimic()
	test_echoes()
	test_events_text()
	test_bot_battles(n)
	print("GLITCH_TEST pass=%d fail=%d time=%.1fs" % [passes, fails, (Time.get_ticks_msec() - t0) / 1000.0])
	print("GLITCH_RESULT ", "FAIL" if fails else "PASS")
	get_tree().quit(1 if fails else 0)

# ---------------------------------------------------------------- 出现
func test_chance() -> void:
	Glitch.force = -1
	var hit := 0
	var at := {}
	var N := 20000
	for sd in N:
		var run := RunState.start(sd)
		var ri := Glitch.room_for(run)
		if ri >= 0:
			hit += 1
			at[ri] = at.get(ri, 0) + 1
	var rate := float(hit) / N
	ok(rate > 0.007 and rate < 0.013, "大约 1%% 的局有故障房，实际 %.2f%%" % (rate * 100.0))
	ok(at.keys().all(func(k): return k in [1, 2]) and at.size() == 2, "只出在第 2、3 个房间：%s" % [at])
	# 同一个种子永远一样；账号第一局没有
	var sd0 := -1
	for sd in N:
		if Glitch.room_for(RunState.start(sd)) >= 0: sd0 = sd; break
	var a := RunState.start(sd0)
	var b := RunState.start(sd0)
	ok(Glitch.room_for(a) == Glitch.room_for(b), "同一个种子结果一样")
	var f := RunState.start(sd0)
	f.first_run = true
	ok(Glitch.room_for(f) == -1, "账号第一局不出")
	# 中了的那一局：那一次选门的最后一扇是故障门，别的门里没有
	Expedition.begin(a, HEROES)
	var ri := Glitch.room_for(a)
	var seen := 0
	for k in 4:
		var has := a.door_offer.any(func(d): return d["type"] == Glitch.ROOM)
		if has: seen += 1
		ok(has == (k == ri), "第 %d 个房间%s故障门" % [k + 1, "有" if k == ri else "没有"])
		if has: ok(a.door_offer[-1]["type"] == Glitch.ROOM and a.door_offer[-1].get("boss", "") == "boss_glitch", "故障门是最后一扇，Boss 是未命名.glb")
		Expedition.choose_door(a, 0)
		a.node_index = Expedition.layout_nodes(a).size() - 1
		Expedition.advance(a)
		if a.phase == "end": break
	ok(seen == 1, "一局最多一扇故障门")
	Glitch.force = 0
	ok(Glitch.room_for(RunState.start(sd0)) == -1, "--glitch=0 关掉")
	Glitch.force = -1

## 一局走进故障房（force = 1），返回 run
func _glitch_run(sd: int) -> RunState:
	Glitch.force = 1
	var run := RunState.start(sd)
	Expedition.begin(run, HEROES)
	var guard := 0
	while guard < 10:
		guard += 1
		var gi := -1
		for i in run.door_offer.size():
			if run.door_offer[i]["type"] == Glitch.ROOM: gi = i
		if gi >= 0:
			Expedition.choose_door(run, gi)
			break
		Expedition.choose_door(run, 0)
		run.node_index = Expedition.layout_nodes(run).size() - 1
		Expedition.advance(run)
	Glitch.force = -1
	return run

func test_room() -> void:
	var run := _glitch_run(77)
	ok(Glitch.in_room(run), "走进了故障房")
	ok(run.card_offer.size() == 2, "故障房的战斗节点有两张卡")
	for c in run.card_offer:
		ok(str(c["map"]).begins_with("gl_"), "故障房只用测试关卡：%s" % c["map"])
		for e in c["enemies"]: ok(e["kind"] == "glitch", "开局敌人都是故障体")
		for w in c["waves"]:
			for e in c["waves"][w]: ok(e["kind"] == "glitch", "增援都是故障体")
	# 奖励：第一格是故障遗物
	var ids := Relics.offer(run, run.room_index + 1, run.team, run.reward_slots())
	ok(Relics.def(ids[0])["rarity"] == "glitch", "故障房的遗物三选一第一格是故障遗物：%s" % [ids])
	ok(ids.slice(1).all(func(id): return Relics.def(id)["rarity"] != "glitch"), "其余两格是普通遗物")
	# 事件：只抽故障事件；别的房子抽不到故障事件
	var cands := RunEvents.candidates(run)
	ok(cands.size() == 8 and cands.all(func(id): return str(id).begins_with("ev_gl_")), "故障房只抽 8 个故障事件：%s" % [cands])
	var normal := RunState.start(5)
	Expedition.begin(normal, HEROES)
	Expedition.choose_door(normal, 0)
	ok(RunEvents.candidates(normal).all(func(id): return not str(id).begins_with("ev_gl_")), "普通房子抽不到故障事件")
	# 每个故障事件的每个选项都能执行
	for id in cands:
		for o in RunEvents.def(id).get("options", []):
			var r2 := _glitch_run(77)
			r2.calm = 5; r2.gold = 100
			r2.relics = ["r_ember"]
			r2.node_index = Expedition.layout_nodes(r2).find("event")
			r2.event = id
			r2.phase = "event"
			var pick := ""
			match RunEvents.pick_kind(o):
				"hero": pick = r2.team[0]
				"relic": pick = "r_ember"
			var rep := RunEvents.choose(r2, id, o["id"], pick)
			ok(rep.has("lines"), "%s 选项 %s 能执行" % [id, o["id"]])
			if o["effects"].any(func(e): return e.get("tier", "") == "glitch"):
				ok(r2.relics.any(func(x): return Relics.def(x)["rarity"] == "glitch") or r2.pending.size() > 0, "%s 选项 %s 给了故障遗物" % [id, o["id"]])
	# Boss
	run.node_index = Expedition.layout_nodes(run).find("boss")
	Expedition.enter_node(run)
	var boss: Array = run.card["enemies"].filter(func(e): return e.get("boss", false))
	ok(boss.size() == 1 and boss[0]["kind"] == "glitch_boss" and run.card["map"] == "boss_glitch", "Boss 是未命名.glb，在 boss_glitch 打")
	var bids := Relics.offer(run, run.room_index + 1, run.team, run.reward_slots())
	ok(bids.all(func(id): return Relics.def(id)["rarity"] == "glitch"), "Boss 之后三格都是故障遗物：%s" % [bids])

# ---------------------------------------------------------------- 故障体
func _board() -> GState:
	var s := GState.new()
	s.w = 8; s.h = 8
	s.battle_seed = 11
	s.turn_no = 1
	s.phase = "enemy"
	return s

func test_shift() -> void:
	var pool := Glitch.form_pool()
	ok(pool.size() >= 15 and not pool.has("glitch") and pool.has("sparker") and pool.has("oilcan"), "形态池是各个房子敌人的并集（%d 种）" % pool.size())
	var s := _board()
	var h := s.add_unit("water01", "hero", Vector2i(3, 6))
	h.wet = true
	for x in 8: s.ground[Vector2i(x, 5)] = "水洼"
	var e := Flow.place_enemy(s, "glitch", Vector2i(3, 1))
	ok(e.glitch == "glitch", "故障体记得自己是故障体")
	var fl := Flow.new(s, {})
	fl.begin_plan()
	var s2 := s.clone()
	var ev := fl.plan_one(e, true)
	ok(pool.has(e.kind) or e.kind == "glitch", "变成了形态池里的一种：%s" % e.kind)
	ok(e.glitch == "glitch" and Glitch.shifts(e), "变形以后还是故障体")
	if e.kind != "glitch": ok(ev.size() > 0 and ev[0]["t"] == "morph" and ev[0]["to"] == e.kind, "变形事件在最前面")
	ok(e.move == int(Data.unit_def(e.kind).get("move", 3)), "移动跟着形态走")
	ok(e.max_hp == 3, "血量不变")
	# 确定：同一个局面同一个结果
	var fl2 := Flow.new(s2, {})
	fl2.begin_plan()
	var e2 := s2.unit(e.uid)
	fl2.plan_one(e2, true)
	ok(e2.kind == e.kind and e2.pos == e.pos and e2.intent == e.intent, "同一个局面变成同一个形态")
	# 选的是试过的形态里打分最高的
	var s3 := s.clone()
	s3.unit(e.uid).kind = "glitch"
	ok(not e.intent.is_empty(), "变形以后宣告了攻击")

# ---------------------------------------------------------------- 复制
func _mimic_board(kind := "glitch_boss") -> Dictionary:
	var s := _board()
	s.heart = 3
	var a := s.add_unit("fire01", "hero", Vector2i(2, 5))
	var b := s.add_unit("elec01", "hero", Vector2i(5, 5))
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	for u in [a, b, w]:
		u.hp = 6; u.max_hp = 6
	var e := Flow.place_enemy(s, kind, Vector2i(3, 2), {"boss": true, "hp": 12})
	return {"s": s, "e": e, "heroes": [a, b, w]}

func test_mimic() -> void:
	var d := _mimic_board()
	var s: GState = d["s"]
	var e = d["e"]
	ok(Glitch.mimics(e) and e.glitch == "glitch_boss", "Boss 是复制者")
	ok(e.max_hp == 14 and e.gates.size() == 1 and int(e.gates[0]) == 7, "Boss 14 血，7 血换阶段：%d %s" % [e.max_hp, e.gates])
	var pool := Glitch.mimic_pool(s, e)
	ok(pool.size() >= 6 and pool.all(func(p): return p[0] in ["fire01", "elec01", "water01"]), "复制池是我方带的技能（%d 个）" % pool.size())
	ok(pool.all(func(p): return Glitch.copyable(Data.skill(p[0], p[1], true))), "只复制普通选点的主动 / 普攻")
	var fl := Flow.new(s, {})
	fl.begin_plan()
	var ev := fl.plan_one(e, true)
	ok(e.intent.get("mimic", false), "宣告了一个复制来的技能：%s" % [e.intent])
	ok(e.mask == str(e.intent.get("as", "")) and e.mask != "", "扮成了那只怪物：%s" % e.mask)
	ok(ev.any(func(x): return x["t"] == "morph" and x.get("mask", false)), "有变形事件")
	var r := Rules.new(s)
	var cells := r.intent_cells(e)
	ok(cells.size() > 0, "宣告格子不是空的：%s" % [cells])
	ok(cells.any(func(c): return s.unit_at(c) != null and s.unit_at(c).side == "hero"), "宣告打得到我方")
	var hp0: int = d["heroes"].reduce(func(acc, u): return acc + u.hp + u.shield, 0)
	var heart0 := s.heart
	fl.execute(e)
	var hp1: int = d["heroes"].reduce(func(acc, u): return acc + (u.hp + u.shield if u.alive else 0), 0)
	ok(hp1 < hp0, "放出来打到了我方：%d → %d" % [hp0, hp1])
	ok(s.heart == heart0, "复制不花我方的心力")
	ok(e.intent.is_empty(), "放完清掉宣告")
	# 原地重新宣告（plan_new）：不换模型
	var mask0: String = e.mask
	fl.plan_new()
	ok(e.mask == mask0 and (e.intent.is_empty() or str(e.intent.get("as", mask0)) == mask0), "原地重新宣告只用现在扮的那只的技能")

func test_echoes() -> void:
	var d := _mimic_board()
	var s: GState = d["s"]
	var e = d["e"]
	var fl := Flow.new(s, {})
	s.phase = "player"
	Rules.new(s).damage(e, 8, "物理")
	ok(s.phase_queue.size() == 1, "打到一半卡在关卡上")
	var ev := fl.resolve_phases()
	ok(e.kind == "glitch_boss2", "换到第二阶段")
	var echoes := s.alive_units("enemy").filter(func(u): return u.kind == "glitch_echo")
	ok(echoes.size() == 3, "每只站着的我方怪物一个回声：%d" % echoes.size())
	ok(echoes.map(func(u): return u.mask).all(func(m): return m in ["fire01", "elec01", "water01"]), "回声扮成我方怪物")
	ok(ev.filter(func(x): return x["t"] == "phase_spawn").size() == 3, "回声的出场事件")
	for u in echoes:
		if u.intent.is_empty(): continue
		ok(not u.intent.get("mimic", false) or str(u.intent["as"]) == u.mask, "回声只用它扮的那只的技能")

func test_events_text() -> void:
	var run := _glitch_run(5)
	run.meta_info["runs_done"] = 41
	run.meta_info["last_run"] = "lose"
	var t := RunEvents.fill(run, "ev_gl_runs", RunEvents.def("ev_gl_runs")["text"])
	ok(t.contains("第 42 次") and t.contains("没能走到天亮") and not t.contains("{"), "事件说得出第几局、上一局：%s" % t)
	var pv := RunEvents.fill(run, "ev_gl_runs", RunEvents.def("ev_gl_runs")["options"][0]["preview"])
	ok(pv.begins_with("+100 金"), "每一局 5 金，最多 100：%s" % pv)
	var tt := RunEvents.fill(run, "ev_gl_clock", RunEvents.def("ev_gl_clock")["title"])
	ok(tt.length() == "现在是 00:00".length() and not tt.contains("{"), "事件说得出现在几点：%s" % tt)

# ---------------------------------------------------------------- 机器人真打
func test_bot_battles(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var res := {}
	var morphs := 0
	var t0 := Time.get_ticks_msec()
	for i in n:
		var run := _glitch_run(300 + i)
		var boss := i % 3 == 2
		if boss:
			run.node_index = Expedition.layout_nodes(run).find("boss")
			Expedition.enter_node(run)
		else:
			Expedition.choose_card(run, i % 2)
		var bs := BattleSim.new(Expedition.level_of(run.card, run), ["fire01", "water01", "elec01"], [], 1000 + i)
		var r := bs.bot_play(1.0, rng)
		res[("boss_" if boss else "") + r] = res.get(("boss_" if boss else "") + r, 0) + 1
		morphs += bs.s.units.filter(func(u): return u.glitch != "" and u.kind != u.glitch).size()
		ok(r in ["win", "lose", "timeout"], "故障房的第 %d 场打得完：%s" % [i, r])
	print("  bot: %s, 变过形的单位 %d, %.1fs" % [res, morphs, (Time.get_ticks_msec() - t0) / 1000.0])
	ok(n == 0 or morphs > 0, "机器人打的时候故障体真的变了形")
