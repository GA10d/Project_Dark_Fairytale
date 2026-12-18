extends Node
## 一局结构的测试（14）：数据完整、种子确定、状态机走得通、每张卡都能搭成战斗。
## 运行：Godot --headless --path Game/godot res://tests/run_test.tscn -- [局数=200] [模式]
##   模式 quick（默认）：战斗结果按随机数直接给（快），同时把每张卡真的搭成棋盘、随机打 2 轮，检查能不能开打
##   模式 bot：每一场都让自动玩家（Bot，只看一步）真打，输出整局的通关率、进第 4 个房间时的安稳度、金钱（慢，几分钟一局）
##     bot 后面可以跟：开局安稳度（-1 = 用 economy.json）、种子偏移（并行跑几个进程时错开）、自动玩家档位 novice / expert（默认）、长夜等级（32；给了就按老玩家算：打败过 5 个房子的 Boss，开局安稳度吃满局外成长；-1 = 不用）、
##     新存档第几夜（34：只开放那一夜开放的进阶机制；-1 = 全开）。怪物只带新手的 4 个技能（和第一局一样）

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
	test_events()
	test_guest_boss()
	test_shop()
	test_goals()
	if args.size() > 4: Bot.set_level(args[4])     # novice / expert（22 §2）
	if mode == "bot": sim_bot(runs, int(args[2]) if args.size() > 2 else -1, int(args[3]) if args.size() > 3 else 0, int(args[5]) if args.size() > 5 else -1, int(args[6]) if args.size() > 6 else -1)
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
		for bd in rd.get("bosses", []): check(T.has(bd.get("map", "")), "%s 的首领 %s 的地图存在" % [rt, bd.get("id", "")])
		if rd.get("mvp", false): check(rd.get("bosses", []).size() >= 3, "%s 有 ≥3 个 Boss（19）" % rt)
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
	check(f.door_offer.size() == (1 if not Expedition.script_room(f, 0).is_empty() else 2), "第一次选门：写死的流程 1 扇，否则 2 扇")
	Expedition.choose_door(f, 0)
	check(f.card_offer.size() == 1, "账号第一局的第一场只有 1 张卡")
	check(Expedition._has_any(Expedition.TEMPLATES[f.card_offer[0]["map"]], ["~", "%"]), "第一局的地图带水洼或雾")
	test_first_script()

## 账号第一局的写死流程（36）：门、任务卡、事件、首领战小怪都按 first_run.json；写死的地图不进随机池；房间 3 以后照常随机
func test_first_script() -> void:
	var F: Dictionary = Expedition.FIRST
	if not bool(F.get("enabled", false)): return
	var rooms: Array = F.get("rooms", [])
	check(rooms.size() >= 2, "第一局至少写死 2 个房间")
	for sr in rooms:
		check(Expedition.ROOMS.has(sr["type"]), "写死的房子 %s 存在" % sr["type"])
		check(not Expedition.boss_of(sr["type"], sr.get("boss", "")).is_empty(), "写死的首领 %s 存在" % sr.get("boss", ""))
		check(sr.get("mod", "") == "" or Expedition.MODS["room"].get(sr["mod"], {}).get("ready", false), "写死的房间修正 %s 能用" % sr.get("mod", ""))
		check(RunEvents.DB.has(sr.get("event", "")), "写死的事件 %s 存在" % sr.get("event", ""))
		for ni in sr.get("cards", {}):
			check(str(Expedition.LAYOUT["layouts"][Expedition.LAYOUT["active"]][int(ni)]).begins_with("battle"), "%s 节点 %s 是战斗节点" % [sr["type"], ni])
			for e in sr["cards"][ni]:
				var m: Dictionary = Expedition.TEMPLATES.get(e["map"], {})
				check(m.get("script", "") == "first_run" and m.get("room_type", "") == sr["type"], "写死的地图 %s 属于 %s、标了 script" % [e["map"], sr["type"]])
		for k in sr.get("boss_adds", []) + sr.get("boss_waves", {}).values().reduce(func(a, b): return a + b, []):
			check(not Data.unit_def(k).is_empty(), "首领战小怪 %s 有数据" % k)
	var hit := {}
	for sd in 20:
		var run := RunState.start(700 + sd)
		Expedition.begin(run, HEROES, true)
		var nodes := Expedition.layout_nodes(run)
		for ri in Expedition.rooms_per_run():
			if run.phase != "doors": break
			var sr := Expedition.script_room(run, ri)
			if sr.is_empty():
				check(run.door_offer.size() >= 2, "写死的房间之后照常有好几扇门")
				Expedition.choose_door(run, 0)
			else:
				check(run.door_offer.size() == 1 and run.door_offer[0]["type"] == sr["type"] and run.door_offer[0]["boss"] == sr["boss"], "第 %d 个房间只有写死的门" % (ri + 1))
				Expedition.choose_door(run, 0)
			for ni in nodes.size():
				match run.phase:
					"cards":
						var want: Array = sr.get("cards", {}).get(str(ni), [])
						if want.size(): check(run.card_offer.map(func(c): return c["map"]) == want.map(func(e): return e["map"]), "房间 %d 节点 %d 的卡是写死的" % [ri + 1, ni + 1])
						for c in run.card_offer: hit[c["map"]] = true
						Expedition.choose_card(run, 0)
						Expedition.battle_done(run, {"win": true, "stats": {}})
						while run.pending.size(): Expedition.take_pending(run, run.pending[0]["ids"][0])
					"event":
						if sr.has("event"): check(run.event == sr["event"], "房间 %d 的事件是写死的 %s（%s）" % [ri + 1, sr["event"], run.event])
						RunEvents.choose(run, run.event, RunEvents.def(run.event)["options"].filter(func(o): return RunEvents.option_ok(run, o))[0]["id"], "")
						while run.pending.size(): Expedition.take_pending(run, run.pending[0]["ids"][0])
						if run.phase == "event": Expedition.advance(run)
					"shop":
						RunShop.leave(run)
					"node":
						if run.card.get("boss", false) and sr.has("boss_adds"):
							var adds: Array = run.card["enemies"].filter(func(e): return not e.get("boss", false)).map(func(e): return e["kind"])
							check(adds == sr["boss_adds"].slice(0, adds.size()) and adds.size() > 0, "首领战开场小怪是写死的（%s）" % [adds])
							check(run.card["waves"]["1"].map(func(e): return e["kind"]) == sr["boss_waves"]["1"], "首领战增援是写死的")
						Expedition.battle_done(run, {"win": true, "stats": {}})
						while run.pending.size(): Expedition.take_pending(run, run.pending[0]["ids"][0])
	for sr in rooms:
		for ni in sr.get("cards", {}):
			for e in sr["cards"][ni]: check(hit.has(e["map"]), "写死的地图 %s 真的出现了" % e["map"])
	# 不是第一局：写死的地图永远不出现
	for sd in 30:
		var run := RunState.start(900 + sd)
		Expedition.begin(run, HEROES, false)
		check(run.door_offer.size() >= 2, "不是第一局：照常 2 扇门")
		Expedition.choose_door(run, 0)
		for c in run.card_offer: check(not Expedition.TEMPLATES[c["map"]].has("script"), "不是第一局不出写死的地图（%s）" % c["map"])

# ---------------------------------------------------------------- 规则点
func test_rules() -> void:
	# 安稳度：溢出换金、归零 BE
	var run := RunState.start(5)
	Expedition.begin(run, HEROES)
	check(run.calm == Expedition.calm_start() and Expedition.calm_start() == int(Expedition.ECON["calm_start"]) and run.calm_max() == 7 and run.gold == 30, "开局安稳度 = economy.json 的 calm_start（第一局），上限 7、30 金")
	# 局外成长（难度第二轮）：每个打败过 Boss 的房子 +1，最多 +calm_meta.max
	var cm: Dictionary = Expedition.ECON["calm_meta"]
	check(Expedition.calm_start({"houses_beaten": 2}) == Expedition.calm_start() + 2 * int(cm["per_house"]), "打败过 2 个房子的 Boss：开局多 2 × per_house")
	check(Expedition.calm_start({"houses_beaten": 99}) == Expedition.calm_start() + int(cm["max"]), "局外成长有上限")
	var rb := RunState.start(5)
	Expedition.begin(rb, HEROES, false, {"houses_beaten": 2})
	check(rb.calm == mini(Expedition.calm_start({"houses_beaten": 2}), rb.calm_max()), "begin 读 meta_info.houses_beaten")
	run.calm = 5      # 下面的数按开局 5 写
	Expedition.gain_calm(run, 4)
	check(run.calm == 7 and run.gold == 30 + 2 * 15, "满 7 以后每点换 15 金")
	run.add("r_insomnia")
	check(run.calm_max() == 6 and run.calm == 6, "失眠：上限 −1，超出的削掉")
	check(not Expedition.lose_calm(run, 5) and run.calm == 1, "扣到 1 还活着")
	check(Expedition.lose_calm(run, 1) and run.phase == "end" and run.result == "be", "归零立即 BE")
	# 主目标失败：额外 −1、没有奖励、继续；Boss 失败重打
	run = RunState.start(6)
	Expedition.begin(run, HEROES)
	run.calm = 5
	Expedition.choose_door(run, 0)
	Expedition.choose_card(run, 0)
	var g0 := run.gold
	var rep := Expedition.battle_done(run, {"win": false, "all_down": false, "stats": {}, "turn_no": 5})
	check(run.calm == 4 and run.gold == g0 and run.node_index == 1, "主目标失败：−1 安稳度、没有金、往前走")
	check(not rep["be"] and run.phase == "cards", "失败后进下一个节点的选卡")
	Expedition.choose_card(run, 0)
	Expedition.battle_done(run, {"win": false, "all_down": true, "stats": {"hero_downs": 3}, "turn_no": 2})
	check(run.calm == 4, "全部倒地的失败不额外扣（倒地已在战斗里扣过）")
	check(run.phase == "event" and run.event != "", "第 3 个节点是事件")
	_take_any_option(run, RandomNumberGenerator.new())
	run.pending = []
	run.mods_next = []
	run.mods_boss = []
	run.chains = []
	run.bench = {}
	run.calm = 4
	Expedition.enter_node(run)      # 事件可能改了下一场：去掉修正重抽，后面的数字才对得上
	check(run.card_offer.size() == 2 and not run.card_offer[0]["nightmare"] and run.card_offer[1]["nightmare"], "第 3 场：一张常规卡 + 一张噩梦卡")
	Expedition.choose_card(run, 1)
	var gn := run.gold
	Expedition.battle_done(run, {"win": true, "stats": {}, "turn_no": 5})
	check(run.gold >= gn + 30 and run.pending.size() == 1 and run.pending[0]["kind"] == "relic", "噩梦战赢了：30 金 + 遗物三选一")
	check(run.pending[0]["ids"].all(func(id): return Relics.def(id)["rarity"] != "common"), "噩梦的遗物是稀有或以上")
	run.pending = []
	check(run.phase == "shop" and run.shop["slots"].size() >= 3, "噩梦战之后是商店")
	RunShop.leave(run)
	check(Expedition.node_type(run) == "boss" and run.card.get("boss", false), "商店之后是 Boss")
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
	# 找一个单只、没有阶段 / 逃跑 / 防护机制的首领（打倒就赢）
	var bc: RunState
	for sd in range(3, 200):
		bc = RunState.start(sd)
		Expedition.begin(bc, HEROES)
		Expedition.choose_door(bc, 0)
		var bd := Expedition.boss_def(bc)
		var ku := str(bd.get("kind", ""))
		if bd.get("partners", []).is_empty() and not bd.get("flee", false) and not EnemyAI.DB.get("units", {}).get(ku, {}).has("phase") and not Rules.UDB.get(ku, {}).has("warded_by") and not Rules.UDB.get(ku, {}).has("immune_on") and not Rules.UDB.get(ku, {}).has("hurt_only") and Rules.UDB.get(ku, {}).get("on_death", {}).is_empty(): break
	bc.node_index = Expedition.layout_nodes(bc).find("boss")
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
	var evs := {}
	var final_seen := {}
	var shops := 0
	var gold_shop := []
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
					# 最后一个房间只从终局池里抽门（22 §1）；前面的门里没有终局
					var last := run.room_index + 1 == Expedition.rooms_per_run() - 1
					var left := Expedition.ROOMS.keys().filter(func(t): return Expedition.ROOMS[t].get("mvp", false) and not Expedition.ROOMS[t].get("final", false)).size() - run.rooms.filter(func(r): return r["type"] != Glitch.ROOM).size()     # 故障房（26）不占普通房子
					var finals := Expedition.ROOMS.keys().filter(func(t): return Expedition.ROOMS[t].get("mvp", false) and Expedition.ROOMS[t].get("final", false)).size()
					var want_n := mini(finals, int(Expedition.LAYOUT.get("doors_final", 2))) if last else mini(left, 2 if run.room_index < 0 else 3)
					if not Expedition.script_room(run, run.room_index + 1).is_empty(): want_n = 1     # 第一局写死的房间（36）只有 1 扇门
					check(run.door_offer.size() == want_n, "门的数量（%d）" % run.door_offer.size())
					check(run.door_offer.all(func(d): return bool(Expedition.ROOMS[d["type"]].get("final", false)) == last), "最后一个房间只有终局池里的房子，前面没有")
					if last: final_seen[run.door_offer.map(func(d): return d["type"])] = true
					Expedition.choose_door(run, rng.randi_range(0, run.door_offer.size() - 1))
					mods[run.room()["mod"]] = mods.get(run.room()["mod"], 0) + 1
				"cards":
					if not check(run.card_offer.size() >= 1, "有任务卡"): break
					if run.card_offer.size() == 2:
						check(run.card_offer[0]["map"] != run.card_offer[1]["map"], "两张卡地图不同")
						if Expedition.node_type(run) == "battle_nm": check(run.card_offer[1]["nightmare"], "噩梦节点的第二张是噩梦卡")
					Expedition.choose_card(run, rng.randi_range(0, run.card_offer.size() - 1))
				"event":
					evs[run.event] = evs.get(run.event, 0) + 1
					_take_any_option(run, rng)
					while run.pending.size():
						var p: Dictionary = run.pending[0]
						Expedition.take_pending(run, p["ids"][0] if rng.randf() < 0.7 else "")
				"shop":
					_shop_random(run, rng)
					shops += 1
				"node":
					var c := run.card
					goals[c["goal"]["type"]] = goals.get(c["goal"]["type"], 0) + 1
					maps[c["map"]] = true
					if i < 25 or c.get("event_mods", []).size():
						built += 1
						_try_battle(c, rng, run)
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
		check(run.gold >= 0, "金币不为负")
		gold_shop.append(int(run.stats.get("gold_spent", 0)))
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
	# 终局池（22 §1）：每个终局都在最后一个房间的门上出现过
	var finals_shown := {}
	for k in final_seen:
		for t in k: finals_shown[t] = true
	print("  最后一站的门：%s" % [final_seen.keys()])
	for t in Expedition.ROOMS:
		if Expedition.ROOMS[t].get("mvp", false) and Expedition.ROOMS[t].get("final", false) and runs >= 50:
			check(finals_shown.has(t), "终局 %s 在最后一个房间的门上出现过" % t)
	print("  房间修正：", mods)
	print("  事件出现次数：", evs)
	print("  商店 %d 家，每局平均花 %.0f 金" % [shops, gold_shop.reduce(func(a, b): return a + b, 0) / float(maxi(1, runs))])
	print("  模板不够、放开重复的次数：%d（平均每局 %.1f；M3 铺地图后应该归零）" % [repeats, repeats / float(maxi(1, runs))])

## 把一张卡真的搭成棋盘，随机打两轮：检查卡上的东西都能放上去、规则不报错
func _try_battle(c: Dictionary, rng: RandomNumberGenerator, run: RunState = null) -> void:
	var L := Expedition.level_of(c, run)
	var bs := BattleSim.new(L, ["fire01", "poison01", "water01"], [], rng.randi())
	check(bs.s.alive_units("hero").size() == 3, "%s：三只上场" % c["map"])
	check(bs.s.alive_units("enemy").size() == c["enemies"].size(), "%s：开局敌人都放上了" % c["map"])
	for k in c.get("start_ground", {}):
		var p: PackedStringArray = str(k).split(",")
		var cell := Vector2i(int(p[0]), int(p[1]))
		check(bs.s.g(cell) == c["start_ground"][k] and bs.s.props.get(cell, "") == "", "%s：生成的地形在空地上（%s）" % [c["map"], k])
	var objs := bs.s.alive_units("target").filter(func(o): return Rules.obj_role(o) != "device")     # 客厅的电视、落地扇是场景，不算目标物
	if c["goal"]["type"] == "guard": check(objs.size() == 1, "%s：守护卡有玻璃球" % c["map"])
	elif c["goal"]["type"] == "destroy": check(objs.size() >= int(c["goal"]["need"]), "%s：摧毁卡的目标物够数" % c["map"])
	elif c["goal"]["type"] == "boss": check(objs.size() == Expedition.TEMPLATES[c["map"]].get("objects", []).size(), "%s：Boss 图的目标物都放上了" % c["map"])
	else: check(objs.is_empty(), "%s：其他卡没有目标物" % c["map"])
	if c["goal"]["type"] == "assassinate":
		check(bs.s.units.filter(func(u): return u.flee).size() == 1 and L["exit_cells"].size() >= 2, "%s：有逃跑者和出口" % c["map"])
	bs.open()
	for r in 2:
		bs.end_turn()
		if bs.result != "": break

# ---------------------------------------------------------------- 整局（自动玩家真打）
func sim_bot(runs: int, calm_start := -1, seed_off := 0, asc := -1, nights := -1) -> void:
	var res := {}
	var los := {}
	for k in HEROES: los[k] = Profile.expand(k, Profile.starter_ids(k))
	var room_calm := []      # 每局：[进房间 1、2、3、4 时的安稳度]
	var calm4 := []
	var rooms_reached := []
	var gold_end := []
	var relic_n := []
	var losses := {}
	for i in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5000 + seed_off + i
		var run := RunState.start(5000 + seed_off + i)
		var info := {} if asc < 0 else {"ascension": asc, "houses_beaten": 5, "asc_top": Ascension.max_level()}
		if nights >= 0: info["mechs"] = Progression.open_for(nights, HEROES)     # 渐进解锁（34）：按新存档第 nights 夜开放的机制
		Expedition.begin(run, HEROES, nights == 0, info)     # 新存档第 0 夜 = 账号第一局（教学例外：第一场一张卡等）
		if calm_start >= 0: run.calm = mini(calm_start, run.calm_max())
		var rc := []
		var turn := 0
		while run.phase != "end":
			match run.phase:
				"doors":
					Expedition.choose_door(run, 0)
					rc.append(run.calm)
					if run.room_index == 3: calm4.append(run.calm)
				"cards":
					Expedition.choose_card(run, rng.randi_range(0, run.card_offer.size() - 1))
				"event":
					_take_any_option(run, rng)
					while run.pending.size():
						Expedition.take_pending(run, run.pending[0]["ids"][0])
				"shop":
					_shop_random(run, rng)
				"node":
					var c := run.card
					turn += 1
					var field := RunEvents.fieldable(run)
					var party: Array = field.slice(turn % 2, turn % 2 + 3) if field.size() > 3 else field
					var bs := BattleSim.new(Expedition.level_of(c, run), party, run.relics, rng.randi(), los)
					var r := bs.bot_play(2.0, rng, 20)     # 真游戏里清场、首领战没有回合上限；敌人血量翻倍以后 12 轮常常打不完
					var downs := int(bs.s.stats.get("hero_downs", 0))
					if r == "lose": losses[c["goal"]["type"]] = losses.get(c["goal"]["type"], 0) + 1
					print("    房间 %d 节点 %d %s%s：%s，倒地 %d，轮 %d" % [run.room_index + 1, run.node_index + 1, c["goal"]["type"], "（噩梦）" if c.get("nightmare", false) else "", r, downs, bs.s.turn_no])
					if Expedition.lose_calm(run, downs):
						Expedition.battle_done(run, {"win": false, "stats": bs.s.stats})
						break
					Expedition.battle_done(run, {"win": r == "win", "all_down": bs.s.alive_units("hero").is_empty(), "stats": bs.s.stats, "turn_no": bs.s.turn_no, "party": party, "kills_by": bs.s.kills_by})
					while run.pending.size():
						Expedition.take_pending(run, run.pending[0]["ids"][0])
		res[run.result] = res.get(run.result, 0) + 1
		rooms_reached.append(run.room_index + 1)
		room_calm.append(rc)
		gold_end.append(run.gold)
		relic_n.append(run.relics.size())
		print("  局 %d：%s，走到房间 %d，安稳度 %d（共得 %d、共失 %d），金 %d，遗物 %d，等级 %s，经验 %s" % [i, run.result, run.room_index + 1, run.calm, int(run.stats.get("calm_gained", 0)), int(run.stats.get("calm_lost", 0)), run.gold, run.relics.size(), run.level, run.xp])
	print("RUN_SIM bot runs=%d %s" % [runs, res])
	print("  进第 4 个房间时的安稳度：", calm4)
	print("  走到第几个房间：", rooms_reached, "  剩余金：", gold_end, "  遗物数：", relic_n)
	print("  输掉的主目标：", losses)
	print("  进每个房间时的安稳度：", room_calm)
	var sorted_r := rooms_reached.duplicate()
	sorted_r.sort()
	print("RUN_SIM_ROOMS ", sorted_r, " 中位数 ", sorted_r[sorted_r.size() / 2] if sorted_r.size() else 0)

# ---------------------------------------------------------------- 事件（14 §4）
const OPS := ["gold", "calm", "calm_set", "relic", "relic_trade", "scar", "heal_scars", "bench", "next_battle", "boss_battle", "chain", "bond", "bond_change", "xp",
	"shop_mod", "story", "flag", "recruit"]
const MOD_OPS := ["hazard", "enemy_add", "enemy_status", "ground_add", "ground_convert", "track_loop", "hero_status", "hero_hp", "param", "no_bonus", "bonus_mult", "boss_boost", "formation", "boss_guest"]

## 选一个能选的选项（随机），要选对象的随机选一个
func _take_any_option(run: RunState, rng: RandomNumberGenerator) -> Dictionary:
	var ev := RunEvents.def(run.event)
	var ok: Array = ev["options"].filter(func(o): return RunEvents.option_ok(run, o))
	check(ok.size() >= 1, "%s 至少有一个能选的选项" % run.event)
	var o: Dictionary = ok[rng.randi_range(0, ok.size() - 1)]
	var pick := ""
	if RunEvents.pick_kind(o) != "":
		var ch := RunEvents.pick_choices(run, o)
		if check(ch.size() > 0, "%s/%s 有可选对象" % [run.event, o["id"]]): pick = ch[rng.randi_range(0, ch.size() - 1)]
	return RunEvents.choose(run, run.event, o["id"], pick)

func test_events() -> void:
	var ready := RunEvents.DB.keys().filter(func(id): return RunEvents.DB[id].get("ready", true))
	check(ready.size() >= 11, "能用的事件至少 11 个（%d）" % ready.size())
	for id in RunEvents.DB:
		var e: Dictionary = RunEvents.DB[id]
		if not e.get("ready", true): continue
		var opts: Array = e.get("options", [])
		check(opts.size() >= 3, "%s 至少 3 个选项" % id)
		check(opts.any(func(o): return o.get("blue", false)), "%s 至少一个蓝色选项" % id)
		check(opts.any(func(o): return o.get("requires", []).is_empty()), "%s 至少一个无条件选项" % id)
		for o in opts:
			check(str(o.get("preview", "")) != "", "%s/%s 写了结果" % [id, o["id"]])
			for c in o.get("requires", []): check(RunEvents.cond_text(c) != "", "%s 条件有文字" % id)
			for ef in o.get("effects", []):
				check(OPS.has(ef["op"]), "%s/%s 效果 %s 有实现" % [id, o["id"], ef["op"]])
				for m in ef.get("mods", []): check(MOD_OPS.has(m["op"]), "%s 修正 %s 有实现" % [id, m["op"]])
				if ef["op"] == "relic" and ef.has("id"): check(not Relics.def(ef["id"]).is_empty(), "%s 的遗物 %s 存在" % [id, ef["id"]])
				if ef.get("target", "") == "pick": check(RunEvents.pick_kind(o) == "hero", "%s/%s 要选怪物" % [id, o["id"]])
	# 每个事件的每个选项都真的执行一次，后面的卡都能搭成战斗
	var n := 0
	for id in ready:
		for o in RunEvents.def(id)["options"]:
			var run := RunState.start(300 + n)
			n += 1
			Expedition.begin(run, HEROES, false, {"spare": ["extra01"], "last_run": "lose"})
			var rt: String = RunEvents.def(id)["rooms"][0]
			var di := run.door_offer.map(func(d): return d["type"]).find(rt)
			Expedition.choose_door(run, maxi(0, di))
			run.gold = 100
			run.calm = 2
			run.add("r_ember")
			run.event = id
			run.node_index = Expedition.layout_nodes(run).find("event")
			run.phase = "event"
			if not RunEvents.option_ok(run, o): continue
			var pick := ""
			if RunEvents.pick_kind(o) != "": pick = RunEvents.pick_choices(run, o)[0]
			var g0 := run.gold
			RunEvents.choose(run, id, o["id"], pick)
			check(run.phase in ["cards", "end"], "%s/%s 之后进下一场战斗的选卡（%s）" % [id, o["id"], run.phase])
			for c in run.card_offer: _try_battle(c, RandomNumberGenerator.new(), run)
			if o["effects"].any(func(e): return e["op"] == "next_battle"):
				check(run.card_offer.all(func(c): return c.get("event_mods", []).size() > 0), "%s/%s 的修正写在两张卡上" % [id, o["id"]])
			if o["effects"].any(func(e): return e["op"] == "gold" and int(e.get("v", 1)) > 0): check(run.gold > g0, "%s/%s 加了金" % [id, o["id"]])
	# 具体规则点
	var run := RunState.start(77)
	Expedition.begin(run, HEROES)
	Expedition.choose_door(run, 0)
	run.event = "ev_tooth_fairy"
	run.calm = 5      # 开局安稳度随局外成长变（30），这里按 5 测
	check(not RunEvents.option_ok(run, RunEvents.option("ev_tooth_fairy", "C")), "蓝色选项条件不满足时不能选（安稳度 5 > 2）")
	check(RunEvents.cond_text({"k": "calm", "op": "<=", "v": 2}) == "安稳度 ≤ 2", "条件文字")
	run.node_index = 2
	RunEvents.choose(run, "ev_tooth_fairy", "B")
	check(run.relics.has("r_tooth_coin") and run.chains.size() == 1 and int(run.chains[0]["room"]) == 1, "赊账：牙仙硬币 + 下一个房间的首领战")
	# 伤痕：最大血量 −1，最多 2 道；包扎去掉
	var c: Dictionary = run.card_offer[0]
	run.scars = {"fire01": 3}
	var L := Expedition.level_of(c, run)
	var bs := BattleSim.new(L, ["fire01", "water01", "elec01"])
	var f = bs.s.alive_units("hero").filter(func(u): return u.kind == "fire01")[0]
	check(f.max_hp == Data.unit_def("fire01")["hp"] - 3 or f.max_hp == 1, "伤痕扣最大血量")
	# 不能上场：下一场之后恢复
	run.bench = {"elec01": "next_battle", "water01": "before_boss"}
	check(RunEvents.fieldable(run).size() == 2, "两只暂时不能上场")
	Expedition.choose_card(run, 0)
	Expedition.battle_done(run, {"win": true, "stats": {}, "turn_no": 4})
	check(not run.bench.has("elec01") and run.bench.has("water01"), "下一场之后回来；首领战之前的还在")
	# 下一个房间的首领战带上牙仙的精英
	var r2 := RunState.start(78)
	Expedition.begin(r2, HEROES)
	Expedition.choose_door(r2, 0)
	r2.chains = [{"at": "next_room_boss", "room": 0, "mods": [{"op": "enemy_add", "kind": "crawler", "elite": true, "when": "start", "src": "牙仙"}, {"op": "boss_boost", "hp": 2, "src": "照片"}]}]
	r2.node_index = Expedition.layout_nodes(r2).find("boss")
	Expedition.enter_node(r2)
	var ref := RunState.start(78)
	Expedition.begin(ref, HEROES)
	Expedition.choose_door(ref, 0)
	ref.node_index = r2.node_index
	Expedition.enter_node(ref)
	check(r2.card["enemies"].size() == ref.card["enemies"].size() + 1 and r2.card["enemies"][-1].get("elite", false), "连锁：首领战多 1 只精英")
	check(int(r2.card["enemies"][0]["hp"]) == int(ref.card["enemies"][0]["hp"]) + 2, "连锁：首领血量 +2")

# ---------------------------------------------------------------- 串门的首领（16 §7，ev_guest_boss）
func _guest_run(sd: int, house: String, host_id: String) -> RunState:
	var run := RunState.start(sd)
	Expedition.begin(run, HEROES)
	Expedition.choose_door(run, 0)
	run.room()["type"] = house
	run.room()["boss"] = host_id
	run.room()["mod"] = ""
	return run

func test_guest_boss() -> void:
	var pool := Expedition.guest_pool()
	check(pool.size() >= 12, "能串门的首领至少 12 只（%d）" % pool.size())
	var bad_props := ["warded_by", "lit_only", "dark_only", "hurt_only"]
	for p in pool:
		var b: Dictionary = p[1]
		var k := str(b["kind"])
		var guard := 0
		while k != "" and guard < 8:      # 换阶段以后的种类也不能靠自己的图
			guard += 1
			for bp in bad_props: check(not Rules.UDB.get(k, {}).has(bp), "串门的 %s（%s）没有 %s" % [b["id"], k, bp])
			k = str(EnemyAI.phase_of(k).get("to", ""))
		var hm: Dictionary = Expedition.TEMPLATES.get(str(b["map"]), {})
		# devices（电视）只是场景，沙发没有也能打；靠电视的（深夜电视）在 rooms.json 里 guest = false
		for mk in ["objects", "zones", "boss_adds"]: check(not hm.has(mk), "串门的 %s 不靠自己图上的 %s" % [b["id"], mk])
		check(not Expedition.ROOMS[p[0]].get("secret", false) and b.get("partners", []).is_empty() and not b.get("flee", false), "串门的 %s 不是故障房、双首领、逃跑者" % b["id"])
	# 每个房子的每只 Boss 当主人，每只串门的首领都放得上去，不和主人重样
	var placed := 0
	var total := 0
	for house in Expedition.ROOMS:
		for hb in Expedition.ROOMS[house].get("bosses", []):
			for ri in [1, 3]:
				var run := _guest_run(900 + total, house, str(hb["id"]))
				while run.rooms.size() <= ri: run.rooms.append(run.room().duplicate(true))
				run.room_index = ri
				var gb := Expedition.pick_guest(run)
				check(not gb.is_empty() and gb["id"] != hb["id"] and gb["kind"] != hb["kind"], "%s 的首领战抽到别的首领（%s）" % [hb["id"], gb.get("id", "")])
				for p in pool:
					if str(p[1]["id"]) == str(hb["id"]): continue
					total += 1
					run.mods_boss = [{"op": "boss_guest", "id": str(p[1]["id"]), "house": p[0], "name": str(p[1]["name"]), "kind": str(p[1]["kind"]), "hp": 0, "src": "测试"}]
					var c := Expedition.boss_card(run)
					var gs: Array = c["enemies"].filter(func(e): return e.get("guest", false))
					if not check(gs.size() == 1 and str(gs[0]["kind"]) == str(p[1]["kind"]), "%s 的 Boss 图放得下 %s" % [hb["id"], p[1]["id"]]): continue
					placed += 1
					check(int(gs[0]["hp"]) == Expedition.boss_hp(run, p[1]) and gs[0]["elite"] == Expedition.boss_elite(run), "%s 的血量按这个房间的首领成长算" % p[1]["id"])
					if ri == 3 and (total % 7 == 0 or str(hb["id"]) == "boss_bed"):
						var bs := BattleSim.new(Expedition.level_of(c, run), ["fire01", "water01", "elec01"])
						var gu = bs.s.units.filter(func(u): return u.boss and u.kind == str(p[1]["kind"]))
						check(gu.size() >= 1 and gu[0].pos == Vector2i(int(gs[0]["pos"][0]), int(gs[0]["pos"][1])), "%s 里的 %s 真的站在棋盘上" % [hb["id"], p[1]["id"]])
	check(placed == total, "所有主人 × 客人都放得上（%d / %d）" % [placed, total])
	# 选 A：金币、3 件遗物、修正写名字；首领战两只都要打倒；赢了两只都算打败过
	var run := _guest_run(4242, "nursery", "boss_bed")
	run.rooms.append(run.room().duplicate(true))
	run.room_index = 1
	run.event = "ev_guest_boss"
	run.node_index = Expedition.layout_nodes(run).find("event")
	run.phase = "event"
	var g0 := run.gold
	var r0 := run.relics.size()
	var rep := RunEvents.choose(run, "ev_guest_boss", "A")
	check(run.gold == g0 + 150 and run.relics.size() == r0 + 3, "串门的礼物：+150 金、3 件遗物（%d 金，%d 件）" % [run.gold - g0, run.relics.size() - r0])
	var gm: Array = run.mods_boss.filter(func(m): return m["op"] == "boss_guest")
	check(gm.size() == 1 and str(gm[0].get("id", "")) != "" and str(gm[0]["id"]) != "boss_bed", "选的时候就抽好串门的首领")
	check(rep["lines"].any(func(l): return str(l[1]).contains(str(gm[0].get("name", "?")))), "报告里写了是谁要来")
	var again := _guest_run(4242, "nursery", "boss_bed")
	again.rooms.append(again.room().duplicate(true))
	again.room_index = 1
	check(Expedition.pick_guest(again)["id"] == gm[0]["id"], "同一个种子抽到同一只")
	run.mods_boss = [{"op": "boss_guest", "id": "boss_trunk", "house": "attic", "name": "旧行李箱", "kind": "trunk", "hp": 0, "src": "串门的礼物"}]
	run.node_index = Expedition.layout_nodes(run).find("boss")
	Expedition.enter_node(run)
	check(run.card.get("boss", false) and run.card["enemies"].filter(func(e): return e.get("boss", false)).size() == 2, "首领战有两只首领")
	check(run.card.get("event_mods", []).any(func(t): return str(t).contains("旧行李箱")), "Boss 卡上写着串门的首领")
	var bsim := BattleSim.new(Expedition.level_of(run.card, run), ["fire01", "water01", "elec01"])
	bsim.open()
	var bosses = bsim.s.units.filter(func(u): return u.boss)
	check(bosses.size() == 2, "棋盘上两只首领")
	var host = bosses.filter(func(u): return u.kind == "bedbeast")
	var guest = bosses.filter(func(u): return u.kind == "trunk")
	if check(host.size() == 1 and guest.size() == 1, "主人和客人都在"):
		Rules.new(bsim.s).kill(host[0])
		check(bsim.flow.result() == "", "只打倒一只还没赢")
		Rules.new(bsim.s).kill(guest[0])
		check(bsim.flow.result() == "win", "两只都打倒才赢")
	var nb := run.beaten.size()
	Expedition.battle_done(run, {"win": true, "stats": {}, "turn_no": 5})
	check(run.beaten.size() == nb + 2 and run.beaten.any(func(b): return b["boss"] == "boss_trunk" and b["house"] == "attic"), "串门的首领也算打败过")

# ---------------------------------------------------------------- 商店（14 §5.2）
func _shop_random(run: RunState, rng: RandomNumberGenerator) -> void:
	for t in 4:
		match rng.randi_range(0, 4):
			0, 1:
				var i := rng.randi_range(0, run.shop["slots"].size() - 1)
				RunShop.buy(run, i)
			2: RunShop.buy_calm(run)
			3: RunShop.refresh(run)
			4:
				for k in run.scars.keys(): RunShop.bandage(run, k)
	check(run.gold >= 0, "商店里金币不为负")
	RunShop.leave(run)

func test_shop() -> void:
	var run := RunState.start(55)
	Expedition.begin(run, HEROES)
	Expedition.choose_door(run, 0)
	run.room()["mod"] = ""
	run.room()["bias"] = "gold"
	run.node_index = Expedition.layout_nodes(run).find("shop")
	run.gold = 1000
	Expedition.enter_node(run)
	var slots: Array = run.shop["slots"]
	check(run.phase == "shop" and slots.size() == 4, "商店 4 个遗物格")
	check(slots.filter(func(x): return x["sale"]).size() == 1, "1 件特价")
	var a := JSON.stringify(slots)
	var again := RunState.start(55)
	Expedition.begin(again, HEROES)
	Expedition.choose_door(again, 0)
	again.room()["mod"] = ""
	again.room()["bias"] = "gold"
	again.node_index = run.node_index
	for i in 3: Relics.offer(again, 1, HEROES, ["general"])
	again.seen.clear()      # 展示过的遗物权重减半是规则本身；这里只查"抽过别的遗物不会推进共用的随机数"
	Expedition.enter_node(again)
	check(JSON.stringify(again.shop["slots"]) == a, "商店的货只取决于种子（无状态）")
	for i in slots.size():
		var base := Relics.price(slots[i]["id"])
		var want := int(ceil(base * 0.5 / 5.0)) * 5 if slots[i]["sale"] else base
		check(RunShop.slot_price(run, i) == want, "价格：%s %d" % [slots[i]["id"], want])
	var el: String = Expedition.room_def(run).get("element", "")
	if Relics.all_ids().any(func(id): return Relics.elems(id).has(el)):
		check(Relics.elems(slots[2]["id"]).has(el), "第 3 格是房间主题（%s）" % el)
	# 买
	var g := run.gold
	check(RunShop.buy(run, 0) and run.relics.has(slots[0]["id"]) and run.gold == g - RunShop.slot_price(run, 0), "买遗物")
	check(not RunShop.buy(run, 0), "卖掉的格子不能再买")
	# 买安稳度：40、60；每家店 2 次；满了不能买
	run.calm = 3
	check(RunShop.calm_price(run) == 40, "安稳度 40 起")
	RunShop.buy_calm(run)
	check(run.calm == 4 and RunShop.calm_price(run) == 60, "第二次 60")
	RunShop.buy_calm(run)
	check(run.calm == 5 and RunShop.calm_why(run) != "", "每家店最多 2 次")
	# 刷新：15、25，只换没卖的
	g = run.gold
	var sold_id: String = slots[0]["id"]
	check(RunShop.refresh_price(run) == 15, "刷新 15")
	RunShop.refresh(run)
	check(run.gold == g - 15 and RunShop.refresh_price(run) == 25 and run.shop["slots"][0]["id"] == sold_id, "刷新 +10，卖掉的格子不补")
	# 包扎
	run.scars = {"fire01": 2}
	check(RunShop.bandage(run, "fire01") and not run.scars.has("fire01"), "包扎去掉伤痕")
	check(RunShop.bandage_why(run, "water01") != "", "没伤痕不能包扎")
	# 卖遗物
	run.add("r_insomnia")
	check(not RunShop.sellable(run).has("r_insomnia"), "契约不能卖")
	g = run.gold
	check(RunShop.sell(run, sold_id) and run.gold == g + RunShop.sell_price(sold_id) and not run.relics.has(sold_id), "卖遗物")
	# 倍率：吝啬的房东 ×1.2、事件 ×1.25，向上取整到 5；事件"少 1 格"
	run.room()["mod"] = "stingy"
	run.shop_mods["room"][str(run.room_index)] = {"price_mult": 1.25, "slot_remove": 1}
	check(RunShop.bandage_price(run) == 40, "25 × 1.2 × 1.25 = 37.5 → 40")
	check(RunShop.slot_types(run).size() == 3, "事件让商店少 1 格")
	run.room()["bias"] = "relic"
	check(RunShop.slot_types(run).size() == 4, "倾向遗物多 1 格")
	RunShop.leave(run)
	check(Expedition.node_type(run) == "boss" and run.shop.is_empty(), "离开商店去首领")

# ---------------------------------------------------------------- 摧毁、击杀逃跑者（14 §3.2.2、§3.2.4）
func _goal_card(goal_type: String) -> Dictionary:
	var run := RunState.start(61)
	Expedition.begin(run, HEROES)
	# 固定在儿童房（门的顺序随房间表变，测试别跟着变）
	run.door_offer = [{"type": "nursery", "mod": "", "bias": "gold", "boss": "boss_bed"}]
	Expedition.choose_door(run, 0)
	for tid in Expedition.TEMPLATES:
		for g in Expedition.TEMPLATES[tid].get("goals", []):
			if g["type"] == goal_type: return Expedition.build_card(run, tid, g, 0, false)
	return {}

func test_goals() -> void:
	for gt in ["destroy", "assassinate"]:
		var n := 0
		for tid in Expedition.TEMPLATES:
			if Expedition.TEMPLATES[tid].get("goals", []).any(func(g): return g["type"] == gt): n += 1
		check(n >= 5, "至少 5 张模板能出%s（%d）" % [gt, n])
	# 摧毁：茧不被敌人瞄准、会被点燃、会孵化、打掉够数就赢
	var c := _goal_card("destroy")
	var L := Expedition.level_of(c)
	var bs := BattleSim.new(L, ["fire01", "water01", "elec01"])
	var cocoons: Array = bs.s.alive_units("target")
	check(cocoons.size() == 3 and cocoons.all(func(u): return Rules.obj_role(u) == "destroy" and u.hp == int(Rules.OBJ["cocoon"]["hp"])), "3 个蛛丝茧，血量按 objects.json")
	bs.open()
	var r := Rules.new(bs.s)
	for e in bs.s.alive_units("enemy"):
		var res := EnemyAI.plan(bs.s, e, {}, {}, {}, true)
		check(int(res.get("victim", -1)) < 0 or not cocoons.has(bs.s.unit(int(res["victim"]))), "敌人不瞄准茧")
	r.add_burn(cocoons[0], 1)
	check(cocoons[0].burn > 0, "茧会被点燃")
	cocoons[0].burn = 0
	bs.end_turn()
	check(bs.s.pending_spawns.any(func(p): return p.has("from")), "第 2 轮之前排好孵化（提前一轮显示）")
	r = Rules.new(bs.s)
	r.damage(cocoons[1], 99, "测试")
	check(bs.flow.result() == "", "打掉 1 个还不够")
	r.damage(cocoons[2], 99, "测试")
	check(bs.flow.result() == "win", "打掉 2 个就赢")
	# 孵化：茧被打掉以后，排好的孵化取消
	var bs2 := BattleSim.new(L, ["fire01", "water01", "elec01"])
	bs2.open()
	bs2.end_turn()
	var hatch: Array = bs2.s.pending_spawns.filter(func(p): return p.has("from"))
	if hatch.size():
		Rules.new(bs2.s).damage(bs2.s.unit(int(hatch[0]["from"])), 99, "测试")
		check(bs2.flow.emerge_one(hatch[0]).get("cancel", false), "茧没了，孵化取消")
	# 击杀逃跑者：它往出口跑，跑到就输；打倒就赢
	var a := _goal_card("assassinate")
	var LA := Expedition.level_of(a)
	var b3 := BattleSim.new(LA, ["fire01", "water01", "elec01"])
	b3.open()
	var d0 := b3.flow.flee_left()
	check(d0 >= 6, "逃跑者开局离出口至少 6 步（%d）" % d0)
	b3.end_turn()
	check(b3.flow.flee_left() < d0 or b3.result != "", "逃跑者往出口跑")
	for i in 6:
		if b3.result != "": break
		b3.end_turn()
	check(b3.result == "lose" and int(b3.s.stats.get("escaped", 0)) == 1, "不管它就跑掉了，输（%s，逃掉 %d，%s，房间 %s，我方 %d）" % [b3.result, int(b3.s.stats.get("escaped", 0)), a["map"], a["room_type"], b3.s.alive_units("hero").size()])
	var b4 := BattleSim.new(LA, ["fire01", "water01", "elec01"])
	b4.open()
	var f = b4.s.units.filter(func(u): return u.flee)[0]
	check(f.intent.is_empty(), "逃跑者不攻击")
	Rules.new(b4.s).damage(f, 99, "测试")
	check(b4.flow.result() == "win", "打倒逃跑者就赢")
