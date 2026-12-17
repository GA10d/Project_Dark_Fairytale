extends Node
## 平衡报告：每张地图 × 每种三人阵容，用自动玩家（Bot）跑若干局，统计胜率、回合、剩余人数、
## 技能使用和元素反应，写成 markdown。走的是和游戏一样的 Rules + Flow，不开画面。
##
## 运行：Godot --headless --path Game/godot res://tests/balance.tscn -- [每组局数=8] [扰动=3] [输出路径] [地图id,地图id...]
## 默认输出：文本/PM案/平衡报告.md

const HEROES := ["fire01", "poison01", "water01", "elec01"]
const MAX_ROUNDS := 12

var rng := RandomNumberGenerator.new()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 8
	var noise := float(args[1]) if args.size() > 1 else 3.0
	var out_path: String = args[2] if args.size() > 2 and args[2] != "-" else ProjectSettings.globalize_path("res://").path_join("../../文本/PM案/平衡报告.md")
	var maps: Array = []
	if args.size() > 3:
		for id in args[3].split(","): maps.append(Levels.load_map(id))
	else:
		maps = Levels.LIST
	var t0 := Time.get_ticks_msec()
	var report := []
	report.append("# 平衡报告（自动生成）")
	report.append("")
	report.append("> 由 `tests/balance.gd` 生成：%s。每张地图 × 每种三人阵容各跑 %d 局，自动玩家打分扰动 %.1f。不要手改，重跑覆盖。" % [Time.get_datetime_string_from_system(false, true), n, noise])
	report.append("> 自动玩家只看一步（不规划多回合），胜率是**下限**参考：真人通常打得更好。重点看相对差异和异常值。")
	report.append("")
	var teams := _teams()
	for L in maps:
		report.append_array(_run_map(L, teams, n, noise))
	report.append("")
	report.append("耗时 %.1f 秒。" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(report) + "\n")
		f.close()
		print("BALANCE_REPORT ", out_path)
	else:
		print("BALANCE_REPORT 写不进 ", out_path)
		print("\n".join(report))
	print("BALANCE_DONE %.1fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	get_tree().quit()

func _teams() -> Array:
	var out := []
	for i in HEROES.size():
		for j in range(i + 1, HEROES.size()):
			for k in range(j + 1, HEROES.size()):
				out.append([HEROES[i], HEROES[j], HEROES[k]])
	return out

# ---------------------------------------------------------------- 一张地图
func _run_map(L: Dictionary, teams: Array, n: int, noise: float) -> Array:
	var lines := []
	var goal_txt := {"sweep": "全歼", "survive": "撑过 %d 回合" % L["rounds"], "guard": "守护 %d 回合" % L["rounds"]}
	lines.append("## %s · %s（`%s`，%s）" % [L.get("title", ""), L.get("sub", ""), L.get("id", "?"), goal_txt.get(L["goal"], L["goal"])])
	lines.append("")
	lines.append("| 阵容 | 胜 | 负 | 超时 | 胜率 | 平均回合 | 平均剩余英雄 | 平均我方掉血 | 平均击杀 |")
	lines.append("|---|---|---|---|---|---|---|---|---|")
	var skill_use := {}       # "kind/技能" -> 次数
	var reactions := {}
	var all_wins := 0
	var all_games := 0
	for team in teams:
		var st := {"win": 0, "lose": 0, "timeout": 0, "turns": 0, "alive": 0, "hp_lost": 0, "kills": 0}
		for gi in n:
			rng.seed = hash([L.get("id", ""), team, gi])
			var res := _play(L, team, noise, skill_use, reactions)
			st[res["result"]] += 1
			st["turns"] += res["turns"]; st["alive"] += res["alive"]; st["hp_lost"] += res["hp_lost"]; st["kills"] += res["kills"]
		all_wins += st["win"]; all_games += n
		var names := "+".join(team.map(func(k): return _short(k)))
		lines.append("| %s | %d | %d | %d | **%d%%** | %.1f | %.1f | %.1f | %.1f |" % [names, st["win"], st["lose"], st["timeout"], 100 * st["win"] / n, st["turns"] / float(n), st["alive"] / float(n), st["hp_lost"] / float(n), st["kills"] / float(n)])
	lines.append("")
	lines.append("总胜率 **%d%%**（%d / %d）。" % [100 * all_wins / maxi(1, all_games), all_wins, all_games])
	lines.append("")
	# 技能使用
	var used := []
	var unused := []
	for k in HEROES:
		for sk in Data.skills_of(k):
			if sk.get("kind") == "被动": continue
			var key := "%s/%s" % [_short(k), sk["name"]]
			if skill_use.get(key, 0) > 0: used.append([key, skill_use[key]])
			else: unused.append(key)
	used.sort_custom(func(a, b): return a[1] > b[1])
	lines.append("**技能使用**：" + "、".join(used.map(func(x): return "%s×%d" % x)))
	lines.append("")
	lines.append("**从没被自动玩家用到**：" + ("、".join(unused) if unused.size() else "无"))
	lines.append("")
	var rk := reactions.keys()
	rk.sort_custom(func(a, b): return reactions[a] > reactions[b])
	lines.append("**触发的反应**（回心力的那种）：" + ("、".join(rk.map(func(x): return "%s×%d" % [x, reactions[x]])) if rk.size() else "无"))
	lines.append("")
	return lines

func _short(k: String) -> String:
	return {"fire01": "火", "poison01": "毒", "water01": "水", "elec01": "电"}.get(k, k)

# ---------------------------------------------------------------- 一局
func _play(L: Dictionary, team: Array, noise: float, skill_use: Dictionary, reactions: Dictionary) -> Dictionary:
	var s := Levels.build_from(L, team)
	var flow := Flow.new(s, L)
	var hp0 := 0
	for h in s.alive_units("hero"): hp0 += h.hp
	var tally := {"kills": 0}   # lambda 按值捕获局部变量，计数要放进字典
	var count_ev := func(ev: Array):
		for e in ev:
			if e["t"] == "heart" and e.has("kind"): reactions[e["kind"]] = reactions.get(e["kind"], 0) + 1
			if e["t"] == "death" and e.get("side", "") == "enemy": tally["kills"] += 1
	flow.begin_plan()
	for e in flow.enemies_in_order(): flow.plan_one(e, false)
	flow.schedule_spawns()
	var result := ""
	for round_i in MAX_ROUNDS:
		count_ev.call(Rules.new(s).start_player_turn())
		result = flow.result()
		if result != "": break
		var hs := s.alive_units("hero")
		if noise > 0.0: hs.shuffle()
		for h in hs:
			if not h.alive or h.acted: continue
			var plan := Bot.best_plan(s, h, noise, rng)
			if plan.is_empty(): continue
			if plan["path"].size() > 0:
				var r := Rules.new(s)
				r.actor = h
				r.walk(h, plan["path"])
				count_ev.call(r.ev)
				h.moved = true
				if not h.alive: continue
			var sk: Dictionary = plan["sk"]
			if sk.is_empty(): continue      # 只走位
			# 在真实状态上重新取目标（走完以后可能变了）
			var t = null
			for tt in Rules.new(s).targets(h, sk):
				if tt["cell"] == plan["t"]["cell"] and tt["dir"] == plan["t"]["dir"]: t = tt
			if t == null or not Rules.new(s).skill_usable(h, sk): continue
			count_ev.call(Rules.new(s).cast(h, sk, t["cell"], t["dir"], Bot.extra_for(sk, t)))
			var key := "%s/%s" % [_short(h.kind), sk["name"]]
			skill_use[key] = skill_use.get(key, 0) + 1
			result = flow.result()
			if result != "": break
		if result != "": break
		count_ev.call(Rules.new(s).dot_phase())
		result = flow.result()
		if result != "": break
		for e in flow.enemies_in_order():
			count_ev.call(flow.execute(e))
			result = flow.result()
			if result != "": break
		if result != "": break
		flow.begin_plan()
		for e in flow.enemies_in_order(): flow.plan_one(e, true)
		for sp in s.pending_spawns: count_ev.call(flow.emerge_one(sp)["ev"])
		s.pending_spawns = []
		flow.plan_new()
		result = flow.result()
		if result != "": break
		count_ev.call(flow.scene_round())
		result = flow.result()
		if result != "": break
		if flow.rounds_done():
			result = "win"; break
		flow.schedule_spawns()
	if result == "": result = "timeout"
	var hp1 := 0
	for h in s.alive_units("hero"): hp1 += h.hp
	return {"result": result, "turns": s.turn_no, "alive": s.alive_units("hero").size(), "hp_lost": hp0 - hp1, "kills": tally["kills"]}
