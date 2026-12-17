extends Node
## 一局结构的测试（14）：数据完整、种子确定、状态机走得通、每张卡都能搭成战斗。
## 运行：Godot --headless --path Game/godot res://tests/run_test.tscn -- [局数=200] [模式]
##   模式 quick（默认）：战斗结果按随机数直接给（快），同时把每张卡真的搭成棋盘、随机打 2 轮，检查能不能开打
##   模式 bot：每一场都让自动玩家（Bot，只看一步）真打，输出整局的通关率、进第 4 个房间时的安稳度、金钱（慢，几分钟一局）

const HEROES := ["fire01", "poison01", "water01", "elec01"]
var fails := 0

func check(cond: bool, msg: String) -> bool:
	if not cond:
		fails += 1
		push_error("RUN_TEST FAIL: " + msg)
		print("  FAIL ", msg)
	return cond

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 200
	var mode: String = args[1] if args.size() > 1 else "quick"
	var t0 := Time.get_ticks_msec()
	test_data()
	test_seed()
	test_rules()
	if mode == "bot": sim_bot(runs)
	else: sim_quick(runs)
	print("RUN_TEST time=%.1fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("RUN_TEST_RESULT ", "FAIL %d" % fails if fails else "PASS")
	get_tree().quit(1 if fails else 0)

# ---------------------------------------------------------------- 数据
func test_data() -> void:
	var T := Expedition.TEMPLATES
	check(T.size() >= 20, "地图模板至少 20 张（现在 %d）" % T.size())
	for rt in Expedition.ROOMS:
		var rd: Dictionary = Expedition.ROOMS[rt]
		if not rd.get("mvp", false): continue
		var n := T.keys().filter(func(id): return T[id].get("kind", "battle") == "battle" and T[id]["room_type"] == rt).size()
		var nm := T.keys().filter(func(id): return T[id].get("kind", "battle") == "battle" and T[id]["room_type"] in [rt, "any"] and T[id].get("nightmare_ok", false)).size()
		check(n >= 3, "%s 至少 3 张专属模板（%d）" % [rt, n])
		check(nm >= 2, "%s 至少 2 张能当噩梦卡的模板（%d）" % [rt, nm])
		check(T.has(rd["boss"].get("map", "")), "%s 的首领地图存在" % rt)
		for m in rd.get("mods", []): check(Expedition.MODS["room"].has(m), "%s 的修正 %s 有定义" % [rt, m])
		for k in rd.get("enemies", []): check(not Data.unit_def(k).is_empty(), "%s 的敌人 %s 有数据" % [rt, k])
	for id in T:
		var m: Dictionary = T[id]
		var rows: Array = m["map"]
		for row in rows: check(str(row).length() == str(rows[0]).length(), "%s 每行一样长" % id)
		for g in m.get("goals", []):
			check(Expedition.GOAL_NAME.has(g["type"]), "%s 的目标 %s 引擎支持" % [id, g["type"]])
			if g["type"] == "guard": check(Expedition._has_any(m, ["G"]), "%s 守护目标要有玻璃球" % id)
			if g["type"] == "terraform": check(g.has("ground") and g.get("mode", "") in ["clear", "cover"], "%s 地形改造参数" % id)
		for sl in m.get("enemy_slots", []):
			var p: Array = sl["pos"]
			check(not str(rows[p[1]])[p[0]] in ["#", "S", "P", "G"], "%s 敌人位置 %s 是空地" % [id, p])
	for id in Expedition.BONUS: check(Expedition.BONUS[id].has("stat"), "附加目标 %s 有判定" % id)

# ---------------------------------------------------------------- 种子
func _walk_cards(sd: int, first := false) -> String:
	var run := RunState.start(sd)
	Expedition.begin(run, HEROES, first)
	var out := [JSON.stringify(run.door_offer)]
	Expedition.choose_door(run, 0)
	out.append(JSON.stringify(run.card_offer))
	return "\n".join(out)

func test_seed() -> void:
	check(RunSeed.fnv1a64("") == -3750763034362895579, "FNV-1a 空串 = 偏移基数")
	check(RunSeed.fnv1a64("a") == -5808556873153909620, "FNV-1a('a') = 0xaf63dc4c8601ec8c")
	check(_walk_cards(42) == _walk_cards(42), "同一个种子，门和任务卡一样")
	check(_walk_cards(42) != _walk_cards(43), "不同种子，门或任务卡不一样")
	# 无状态派生：中途多抽几次遗物，不改变后面的任务卡
	var a := RunState.start(7)
	Expedition.begin(a, HEROES)
	Expedition.choose_door(a, 0)
	var b := RunState.start(7)
	Expedition.begin(b, HEROES)
	for i in 5: Relics.offer(b, 1, HEROES, ["general"])
	Expedition.choose_door(b, 0)
	check(JSON.stringify(a.card_offer) == JSON.stringify(b.card_offer), "抽遗物不改变任务卡（无状态派生）")
	# 第一局：房间 1 战斗 1 只有一张卡，地图带水洼或雾
	var f := RunState.start(11)
	Expedition.begin(f, HEROES, true)
	check(f.door_offer.size() == 2, "第一次选门 2 扇")
	Expedition.choose_door(f, 0)
	check(f.card_offer.size() == 1, "账号第一局的第一场只有 1 张卡")
	check(Expedition._has_any(Expedition.TEMPLATES[f.card_offer[0]["map"]], ["~", "%"]), "第一局的地图带水洼或雾")

# ---------------------------------------------------------------- 规则点
func test_rules() -> void:
	# 安稳度：溢出换金、归零 BE
	var run := RunState.start(5)
	Expedition.begin(run, HEROES)
	check(run.calm == 5 and run.calm_max() == 7 and run.gold == 30, "开局 5 / 7 安稳度、30 金")
	Expedition.gain_calm(run, 4)
	check(run.calm == 7 and run.gold == 30 + 2 * 15, "满 7 以后每点换 15 金")
	run.add("r_insomnia")
	check(run.calm_max() == 6 and run.calm == 6, "失眠：上限 −1，超出的削掉")
	check(not Expedition.lose_calm(run, 5) and run.calm == 1, "扣到 1 还活着")
	check(Expedition.lose_calm(run, 1) and run.phase == "end" and run.result == "be", "归零立即 BE")
	# 主目标失败：额外 −1、没有奖励、继续；Boss 失败重打
	run = RunState.start(6)
	Expedition.begin(run, HEROES)
	Expedition.choose_door(run, 0)
	Expedition.choose_card(run, 0)
	var g0 := run.gold
	var rep := Expedition.battle_done(run, {"win": false, "all_down": false, "stats": {}, "turn_no": 5})
	check(run.calm == 4 and run.gold == g0 and run.node_index == 1, "主目标失败：−1 安稳度、没有金、往前走")
	check(not rep["be"] and run.phase == "cards", "失败后进下一个节点的选卡")
	Expedition.choose_card(run, 0)
	Expedition.battle_done(run, {"win": false, "all_down": true, "stats": {"hero_downs": 3}, "turn_no": 2})
	check(run.calm == 4, "全部倒地的失败不额外扣（倒地已在战斗里扣过）")
	check(run.card_offer.size() == 2 and not run.card_offer[0]["nightmare"] and run.card_offer[1]["nightmare"], "第 3 场：一张常规卡 + 一张噩梦卡")
	Expedition.choose_card(run, 1)
	var gn := run.gold
	Expedition.battle_done(run, {"win": true, "stats": {}, "turn_no": 5})
	check(run.gold >= gn + 30 and run.pending.size() == 1 and run.pending[0]["kind"] == "relic", "噩梦战赢了：30 金 + 遗物三选一")
	check(run.pending[0]["ids"].all(func(id): return Relics.def(id)["rarity"] != "common"), "噩梦的遗物是稀有或以上")
	run.pending = []
	check(Expedition.node_type(run) == "boss" and run.card.get("boss", false), "第 4 个节点是 Boss")
	var gb := run.gold
	rep = Expedition.battle_done(run, {"win": false, "stats": {}, "turn_no": 3})
	check(rep["retry"] and Expedition.node_type(run) == "boss" and run.calm == 3, "Boss 输了：−1 安稳度，重打")
	rep = Expedition.battle_done(run, {"win": true, "stats": {}, "turn_no": 6})
	check(run.gold == gb + 45, "Boss 45 金")
	check(run.pending.size() == 2 and run.pending[1]["kind"] == "contract", "Boss 之后遗物三选一 + 契约三选一")
	check(run.phase == "doors" and run.door_offer.size() == 3 and run.room_index == 0, "第二次选门 3 扇")
	check(not run.door_offer.any(func(d): return d["type"] == run.rooms[0]["type"]), "进过的房间类型不再出")
	Expedition.take_pending(run, "")
	var gc := run.gold
	Expedition.take_pending(run, "")
	check(run.gold == gc + 30, "跳过契约得 30 金")
	# 附加目标判定
	check(Expedition.bonus_done({"id": "b_no_down", "n": 0}, {"hero_downs": 0}, 5), "无人倒地 ✓")
	check(not Expedition.bonus_done({"id": "b_no_down", "n": 0}, {"hero_downs": 1}, 5), "有人倒地 ✗")
	check(Expedition.bonus_done({"id": "b_low_dmg", "n": 3}, {"hero_dmg": 3}, 5), "掉血 3 ≤ 3 ✓")
	check(Expedition.bonus_done({"id": "b_fast", "n": 3}, {}, 3) and not Expedition.bonus_done({"id": "b_fast", "n": 3}, {}, 4), "天亮前按结束轮数")
	# 计数：亲手 / 环境击杀、堵门、我方掉血
	var L := Expedition.level_of(_any_card())
	var bs := BattleSim.new(L, ["fire01", "water01", "elec01"])
	bs.open()
	var e = bs.s.alive_units("enemy")[0]
	Rules.new(bs.s).damage(e, 99, "测试")
	check(int(bs.s.stats.get("hand_kills", 0)) == 1, "我方回合里死亡 = 亲手击杀")
	bs.s.phase = "scene"
	var e2 = bs.s.alive_units("enemy")[0]
	Rules.new(bs.s).damage(e2, 99, "测试")
	check(int(bs.s.stats.get("env_kills", 0)) == 1, "场景回合里死亡 = 环境击杀")
	var h = bs.s.alive_units("hero")[0]
	h.shield = 1
	Rules.new(bs.s).damage(h, 2, "测试")
	check(int(bs.s.stats.get("hero_dmg", 0)) == 1, "我方掉血不算护盾挡掉的")
	# 精英、首领
	var bc := RunState.start(3)
	Expedition.begin(bc, HEROES)
	Expedition.choose_door(bc, 0)
	bc.node_index = 3
	Expedition.enter_node(bc)
	var BL := Expedition.level_of(bc.card)
	var bsim := BattleSim.new(BL, ["fire01", "water01", "elec01"])
	var boss = bsim.s.units.filter(func(u): return u.boss)
	check(boss.size() == 1 and boss[0].max_hp > Data.unit_def(boss[0].kind)["hp"], "首领血量加成")
	bsim.open()
	Rules.new(bsim.s).damage(boss[0], 99, "测试")
	check(bsim.result == "" and bsim.flow.result() == "win", "首领倒下 = 赢")

func _any_card() -> Dictionary:
	var run := RunState.start(9)
	Expedition.begin(run, HEROES)
	Expedition.choose_door(run, 0)
	return run.card_offer[0]

# ---------------------------------------------------------------- 整局（快）
func sim_quick(runs: int) -> void:
	var res := {"clear": 0, "be": 0}
	var built := 0
	var goals := {}
	var maps := {}
	var mods := {}
	var repeats := 0
	for i in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + i
		var run := RunState.start(1000 + i)
		Expedition.begin(run, HEROES, i % 10 == 0)
		var guard := 0
		while run.phase != "end" and guard < 200:
			guard += 1
			match run.phase:
				"doors":
					var left := Expedition.ROOMS.keys().filter(func(t): return Expedition.ROOMS[t].get("mvp", false)).size() - run.rooms.size()
					check(run.door_offer.size() == mini(left, 2 if run.room_index < 0 else 3), "门的数量")
					Expedition.choose_door(run, rng.randi_range(0, run.door_offer.size() - 1))
					mods[run.room()["mod"]] = mods.get(run.room()["mod"], 0) + 1
				"cards":
					if not check(run.card_offer.size() >= 1, "有任务卡"): break
					if run.card_offer.size() == 2:
						check(run.card_offer[0]["map"] != run.card_offer[1]["map"], "两张卡地图不同")
						if Expedition.node_type(run) == "battle_nm": check(run.card_offer[1]["nightmare"], "噩梦节点的第二张是噩梦卡")
					Expedition.choose_card(run, rng.randi_range(0, run.card_offer.size() - 1))
				"node":
					var c := run.card
					goals[c["goal"]["type"]] = goals.get(c["goal"]["type"], 0) + 1
					maps[c["map"]] = true
					if i < 25:
						built += 1
						_try_battle(c, rng)
					# 随机给结果：倒地 0~2 次，赢的概率 85%
					var downs := rng.randi_range(0, 2) if rng.randf() < 0.5 else 0
					if Expedition.lose_calm(run, downs):
						Expedition.battle_done(run, {"win": false, "stats": {"hero_downs": downs}})
						break
					var st := {"hero_downs": downs, "hero_dmg": rng.randi_range(0, 6), "env_kills": rng.randi_range(0, 4), "blocks": rng.randi_range(0, 3), "explosions": rng.randi_range(0, 2), "burning_kills": rng.randi_range(0, 2)}
					Expedition.battle_done(run, {"win": rng.randf() < 0.85, "all_down": false, "stats": st, "turn_no": rng.randi_range(2, 5)})
					while run.pending.size():
						var p: Dictionary = run.pending[0]
						Expedition.take_pending(run, p["ids"][0] if rng.randf() < 0.7 else "")
		check(guard < 200, "整局在 200 步内结束")
		check(run.calm >= 0 and run.calm <= run.calm_max(), "安稳度在 0~上限")
		res[run.result] = res.get(run.result, 0) + 1
		repeats += int(run.stats.get("map_repeats", 0))
		if run.result == "clear":
			check(run.rooms.size() == 4, "通关走过 4 个房间")
			var types := run.rooms.map(func(r): return r["type"])
			var uniq := {}
			for t in types: uniq[t] = true
			check(uniq.size() == 4, "4 个房间类型不重复")
	print("RUN_SIM quick runs=%d %s 搭建并试打的卡=%d" % [runs, res, built])
	print("  主目标分布：", goals)
	print("  用到的地图：%d / %d" % [maps.size(), Expedition.TEMPLATES.size()])
	print("  房间修正：", mods)
	print("  模板不够、放开重复的次数：%d（平均每局 %.1f；M3 铺地图后应该归零）" % [repeats, repeats / float(maxi(1, runs))])

## 把一张卡真的搭成棋盘，随机打两轮：检查卡上的东西都能放上去、规则不报错
func _try_battle(c: Dictionary, rng: RandomNumberGenerator) -> void:
	var L := Expedition.level_of(c)
	var bs := BattleSim.new(L, ["fire01", "poison01", "water01"], [], rng.randi())
	check(bs.s.alive_units("hero").size() == 3, "%s：三只上场" % c["map"])
	check(bs.s.alive_units("enemy").size() == c["enemies"].size(), "%s：开局敌人都放上了" % c["map"])
	for k in c.get("start_ground", {}):
		var p: PackedStringArray = str(k).split(",")
		var cell := Vector2i(int(p[0]), int(p[1]))
		check(bs.s.g(cell) == c["start_ground"][k] and not bs.s.blocked(cell), "%s：生成的地形在空地上" % c["map"])
	if c["goal"]["type"] == "guard": check(bs.s.alive_units("target").size() == 1, "%s：守护卡有玻璃球" % c["map"])
	else: check(bs.s.alive_units("target").is_empty(), "%s：非守护卡没有玻璃球" % c["map"])
	bs.open()
	for r in 2:
		bs.end_turn()
		if bs.result != "": break

# ---------------------------------------------------------------- 整局（自动玩家真打）
func sim_bot(runs: int) -> void:
	var res := {}
	var calm4 := []
	var rooms_reached := []
	var gold_end := []
	var relic_n := []
	var losses := {}
	for i in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5000 + i
		var run := RunState.start(5000 + i)
		Expedition.begin(run, HEROES)
		var turn := 0
		while run.phase != "end":
			match run.phase:
				"doors":
					Expedition.choose_door(run, 0)
					if run.room_index == 3: calm4.append(run.calm)
				"cards":
					Expedition.choose_card(run, rng.randi_range(0, run.card_offer.size() - 1))
				"node":
					var c := run.card
					turn += 1
					var party: Array = run.team.slice(turn % 2, turn % 2 + 3)
					var bs := BattleSim.new(Expedition.level_of(c), party, run.relics, rng.randi())
					var r := bs.bot_play(2.0, rng)
					var downs := int(bs.s.stats.get("hero_downs", 0))
					if r == "lose": losses[c["goal"]["type"]] = losses.get(c["goal"]["type"], 0) + 1
					print("    房间 %d 节点 %d %s%s：%s，倒地 %d，轮 %d" % [run.room_index + 1, run.node_index + 1, c["goal"]["type"], "（噩梦）" if c.get("nightmare", false) else "", r, downs, bs.s.turn_no])
					if Expedition.lose_calm(run, downs):
						Expedition.battle_done(run, {"win": false, "stats": bs.s.stats})
						break
					Expedition.battle_done(run, {"win": r == "win", "all_down": bs.s.alive_units("hero").is_empty(), "stats": bs.s.stats, "turn_no": bs.s.turn_no, "party": party})
					while run.pending.size():
						Expedition.take_pending(run, run.pending[0]["ids"][0])
		res[run.result] = res.get(run.result, 0) + 1
		rooms_reached.append(run.room_index + 1)
		gold_end.append(run.gold)
		relic_n.append(run.relics.size())
		print("  局 %d：%s，走到房间 %d，安稳度 %d，金 %d，遗物 %d" % [i, run.result, run.room_index + 1, run.calm, run.gold, run.relics.size()])
	print("RUN_SIM bot runs=%d %s" % [runs, res])
	print("  进第 4 个房间时的安稳度：", calm4)
	print("  走到第几个房间：", rooms_reached, "  剩余金：", gold_end, "  遗物数：", relic_n)
	print("  输掉的主目标：", losses)
