extends Node
## 房间平衡报告（15 §11）：按一局里真实生成的任务卡打——房间敌人池、精英词缀、目标、Boss 都和游戏一样。
## 每个房子 × 第几个房间（层）× 每张模板 × 每个目标，各打 n 局（阵容轮换），统计胜率、我方倒地、回合。
##
## 运行：Godot --headless --path Game/godot res://tests/room_balance.tscn -- [每组局数=3] [房子=nursery,bathroom] [层=1,2] [输出路径|-] [legacy|bosses]
## bosses = 只打 Boss 卡（房子的整个 Boss 池）
## 第 6 个参数：阵容池（逗号分隔，默认四只初始怪物，- = 默认），例如 frost01,wax01,fire01,water01 看新怪物（策划案 20）
## 第 7 个参数：配装 starter（默认：每只只带新手的 4 个技能，和第一局一样）/ all（全部技能，旧报告的打法）
## 第 8 个参数：自动玩家档位 expert（默认）/ novice
## 默认输出：文本/PM案/平衡报告_房间.md。legacy = 用旧的自动玩家打分（对比用）。

var HEROES: Array = ["fire01", "poison01", "water01", "elec01"]
var only_boss := false
var loadouts := {}       # 怪物 -> 配装（Profile.expand 过的技能 id）；空 = 全部技能
var by_goal := {}        # 目标类型 -> {games, win, downs, turns}

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 3
	var houses: Array = Array(args[1].split(",")) if args.size() > 1 else ["nursery", "bathroom"]
	var tiers: Array = Array(args[2].split(",")).map(func(x): return int(x)) if args.size() > 2 else [1, 2]
	var out_path: String = args[3] if args.size() > 3 and args[3] != "-" else ProjectSettings.globalize_path("res://").path_join("../../文本/PM案/平衡报告_房间.md")
	Bot.legacy = args.size() > 4 and args[4] == "legacy"
	only_boss = args.size() > 4 and args[4] == "bosses"
	if args.size() > 5 and args[5] != "-": HEROES = Array(args[5].split(","))
	var lo_mode: String = args[6] if args.size() > 6 else "starter"
	if args.size() > 7: Bot.set_level(args[7])      # 第 8 个参数：自动玩家档位 expert（默认）/ novice（30 §2）
	if lo_mode == "starter":
		for k in HEROES: loadouts[k] = Profile.expand(k, Profile.starter_ids(k))
	var t0 := Time.get_ticks_msec()
	var lines := ["# 房间平衡报告（自动生成）", "",
		"> `tests/room_balance.gd`，%s。按一局里真实生成的任务卡打（房间敌人池、精英、目标、Boss）。每组 %d 局，阵容轮换，自动玩家%s。不要手改，重跑覆盖。" % [Time.get_datetime_string_from_system(false, true), n, "（旧打分）" if Bot.legacy else "（只看一步 + 躲攻击）"],
		"> 目标（15 §11）：每张图胜率 70~95%%；倒地是安稳度的主要消耗，平均每场倒地 < 1。", ""]
	var tot := {"games": 0, "win": 0, "downs": 0, "hurt": 0}
	for house in houses:
		for tier in tiers:
			lines.append("## %s · 第 %d 个房间" % [Expedition.ROOMS.get(house, {}).get("name", house), tier])
			lines.append("")
			lines.append("| 地图 | 目标 | 胜 | 局 | 胜率 | 平均倒地 | 平均回合 | 平均掉血 |")
			lines.append("|---|---|---|---|---|---|---|---|")
			var sub := {"games": 0, "win": 0, "downs": 0, "hurt": 0}
			for row in _cards(house, tier):
				var st := _play(row["card"], row["run"], n)
				sub["games"] += n; sub["win"] += st["win"]; sub["downs"] += st["downs"]; sub["hurt"] += st["hurt"]
				var bg: Dictionary = by_goal.get(row["goal"], {"games": 0, "win": 0, "downs": 0, "turns": 0})
				bg["games"] += n; bg["win"] += st["win"]; bg["downs"] += st["downs"]; bg["turns"] += st["turns"]
				by_goal[row["goal"]] = bg
				var flag := "" if st["win"] * 100 / n <= 95 and st["win"] * 100 / n >= 70 else " ⚠"
				lines.append("| %s `%s` | %s | %d | %d | **%d%%**%s | %.1f | %.1f | %.1f |" % [row["card"]["title"], row["card"]["map"], row["goal"], st["win"], n, 100 * st["win"] / n, flag, st["downs"] / float(n), st["turns"] / float(n), st["hurt"] / float(n)])
				print("ROW ", lines[-1])
			lines.append("")
			lines.append("小计：胜率 **%d%%**，平均每场倒地 **%.2f**，平均每场我方掉血 **%.1f**（%d 场）。" % [100 * sub["win"] / maxi(1, sub["games"]), sub["downs"] / float(maxi(1, sub["games"])), sub["hurt"] / float(maxi(1, sub["games"])), sub["games"]])
			lines.append("")
			for k in tot: tot[k] += sub[k]
	lines.append("按目标：")
	lines.append("")
	lines.append("| 目标 | 局 | 胜率 | 平均倒地 | 平均回合 |")
	lines.append("|---|---|---|---|---|")
	for g in by_goal:
		var b: Dictionary = by_goal[g]
		lines.append("| %s | %d | %d%% | %.2f | %.1f |" % [g, b["games"], 100 * b["win"] / maxi(1, b["games"]), b["downs"] / float(maxi(1, b["games"])), b["turns"] / float(maxi(1, b["games"]))])
	lines.append("")
	lines.append("**总计**：胜率 %d%%，平均每场倒地 %.2f，平均每场我方掉血 %.1f（%d 场），耗时 %.0f 秒。" % [100 * tot["win"] / maxi(1, tot["games"]), tot["downs"] / float(maxi(1, tot["games"])), tot["hurt"] / float(maxi(1, tot["games"])), tot["games"], (Time.get_ticks_msec() - t0) / 1000.0])
	var text := "\n".join(lines) + "\n"
	if out_path == "-" or args.size() > 3 and args[3] == "-": print(text)
	else:
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f: f.store_string(text); f.close()
		print(text)
	print("ROOM_BALANCE win=%d games=%d downs=%d hurt=%d" % [tot["win"], tot["games"], tot["downs"], tot["hurt"]])
	get_tree().quit()

## 这个房子、这一层能出的所有 (模板, 目标) 卡，外加 Boss 卡
func _cards(house: String, tier: int) -> Array:
	var out := []
	var ids: Array = Expedition.TEMPLATES.keys()
	ids.sort()
	for tid in ids:
		var m: Dictionary = Expedition.TEMPLATES[tid]
		if only_boss or m.get("kind", "battle") != "battle" or m.get("room_type", "") != house: continue
		var tr: Array = m.get("tiers", [1, 4])
		if tier < int(tr[0]) or tier > int(tr[1]): continue
		for g in m.get("goals", []):
			var run := _run(house, tier, hash([tid, g["type"]]))
			out.append({"card": Expedition.build_card(run, tid, g, 0, false), "run": run, "goal": g["type"]})
	for b in Expedition.ROOMS.get(house, {}).get("bosses", []):    # Boss 池里每一个（19）
		var br := _run(house, tier, 77)
		br.rooms[-1]["boss"] = str(b["id"])
		out.append({"card": Expedition.boss_card(br), "run": br, "goal": "boss"})
	return out

func _run(house: String, tier: int, sd: int) -> RunState:
	var run := RunState.start(absi(sd) % 100000)
	Expedition.begin(run, HEROES)
	Expedition.choose_door(run, 0)
	var r0: Dictionary = run.room().duplicate(true)
	r0["type"] = house
	r0["mod"] = ""
	run.rooms = []
	for i in tier: run.rooms.append(r0.duplicate(true))
	run.room_index = tier - 1
	return run

func _play(card: Dictionary, run: RunState, n: int) -> Dictionary:
	var st := {"win": 0, "downs": 0, "turns": 0, "hurt": 0}
	for i in n:
		var party: Array = HEROES.slice(i % HEROES.size(), i % HEROES.size() + 3)
		if party.size() < 3: party += HEROES.slice(0, 3 - party.size())
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([card["map"], card["goal"]["type"], i])
		var bs := BattleSim.new(Expedition.level_of(card, run), party, [], rng.randi(), loadouts)
		var r := bs.bot_play(1.0, rng, 16 if card["goal"]["type"] == "boss" else 12)   # 三阶段的最终 Boss 打得久
		if r == "win": st["win"] += 1
		st["downs"] += int(bs.s.stats.get("hero_downs", 0))
		st["turns"] += bs.s.turn_no
		st["hurt"] += int(bs.s.stats.get("hero_dmg", 0))
	return st
