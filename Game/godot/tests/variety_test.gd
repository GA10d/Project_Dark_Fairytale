extends Node
## "同一个房子每次不一样"的统计（15 §10.5、14 §3.5"最近 2 局见过"）：不打仗，只走一局的结构
## （选门 → 每个战斗节点抽两张卡、随机接一张 → 事件 / 商店 / Boss 直接跳过），一个存档连打很多局，
## 局与局之间按 Meta 的做法把这一局见过的地图记进"最近几局"，下一局出发时带上。
## 输出每个房子：一场仗的图 + 目标和上一次到访撞上的比例（battle_prev）、和前 4 次到访撞上的比例（battle_win5，15 §10.5 的验收线 < 20%）。
## 另外检查：没有局外记录时抽法和以前一模一样；记录只留 visits_remembered 次到访 / runs_remembered 局；存档读写；
## 降权确实压低了刚打过的图；带记录时 battle_win5 < 20%（不带记录不检查，只打印）。
## 运行：Godot --headless --path Game/godot res://tests/variety_test.tscn [-- 存档数=60 每个存档的局数=12 off]
##   off = 不带局外记录（等于 D108 之前的抽法），用来对比

var profiles := 60
var runs := 12
var use_recent := true
var fails := 0
var passes := 0
const TMP := "user://variety_test_profile.json"

func ok(cond: bool, what: String) -> void:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].is_valid_int(): profiles = int(args[0])
	if args.size() > 1 and args[1].is_valid_int(): runs = int(args[1])
	if args.has("off"): use_recent = false
	var t0 := Time.get_ticks_msec()
	_unit_checks()
	var visits := {}       # 房子 -> [[{map|goal: true}…] 一个存档里按顺序的到访]（每个存档单独一串）
	var stat := {}         # 房子 -> {n, prev, n5, win5}
	var in_run_repeats := 0
	for p in profiles:
		var recent: Dictionary = {}
		var seq := {}      # 房子 -> 到访列表（这个存档）
		for k in runs:
			var sd := hash("variety/%d/%d" % [p, k])
			var run := RunState.start(sd)
			var info := {"spare": [], "last_run": "", "runs_done": k + 1, "houses_beaten": 0}
			if use_recent: info["recent"] = recent.duplicate(true)
			Expedition.begin(run, ["fire01", "poison01", "water01", "elec01"], false, info)
			var r := RunSeed.rng(sd, "variety_test")
			var guard := 0
			while run.phase != "end" and guard < 200:
				guard += 1
				match run.phase:
					"doors":
						Expedition.choose_door(run, r.randi_range(0, run.door_offer.size() - 1))
					"cards":
						var house: String = run.room()["type"]
						var c: Dictionary = run.card_offer[r.randi_range(0, run.card_offer.size() - 1)] if run.card_offer.size() else {}
						Expedition.choose_card(run, run.card_offer.find(c))
						if not seq.has(house) or seq[house].is_empty() or seq[house][-1]["run"] != k:
							if not seq.has(house): seq[house] = []
							seq[house].append({"run": k, "played": {}})
						seq[house][-1]["played"]["%s|%s" % [c.get("map", ""), c.get("goal", {}).get("type", "")]] = true
						Expedition._note_history(run)
						Expedition._after_battle(run)
						Expedition.advance(run)
					"event":
						run.event = ""
						Expedition.advance(run)
					_:
						Expedition.advance(run)
			in_run_repeats += int(run.stats.get("map_repeats", 0))
			if use_recent: recent = Expedition.note_recent(recent, run)
		for h in seq:
			var list: Array = seq[h]
			if not stat.has(h): stat[h] = {"n": 0, "prev": 0, "b": 0, "bprev": 0, "b5": 0}
			for i in range(1, list.size()):
				var cur: Dictionary = list[i]["played"]
				stat[h]["n"] += 1
				if _hits(cur, list[i - 1]["played"]): stat[h]["prev"] += 1
				for key in cur:
					stat[h]["b"] += 1
					if list[i - 1]["played"].has(key): stat[h]["bprev"] += 1
					for j in range(maxi(0, i - 4), i):
						if list[j]["played"].has(key):
							stat[h]["b5"] += 1
							break
	var houses := stat.keys()
	houses.sort()
	var tot := {"n": 0, "prev": 0, "b": 0, "bprev": 0, "b5": 0}
	print("VARIETY recent=%s profiles=%d runs=%d" % [use_recent, profiles, runs])
	print("  (battle_prev = 一场仗的图+目标和这个房子上一次到访打过的某一场一样；battle_win5 = 和前 4 次到访里的某一场一样；visit_prev = 一次到访里至少有一场和上一次撞上)")
	for h in houses + ["ALL"]:
		var s: Dictionary = tot if h == "ALL" else stat[h]
		if h != "ALL":
			for key in tot: tot[key] += s[key]
		if s["n"] == 0: continue
		print("  %-10s visits=%4d  battle_prev=%5.1f%%  battle_win5=%5.1f%%  visit_prev=%5.1f%%" % [h, s["n"], 100.0 * s["bprev"] / s["b"], 100.0 * s["b5"] / s["b"], 100.0 * s["prev"] / s["n"]])
	print("  in-run fallback=%d" % in_run_repeats)
	print("VARIETY_ALL battle_prev=%.1f battle_win5=%.1f visit_prev=%.1f" % [100.0 * tot["bprev"] / maxi(tot["b"], 1), 100.0 * tot["b5"] / maxi(tot["b"], 1), 100.0 * tot["prev"] / maxi(tot["n"], 1)])
	if use_recent: ok(tot["b5"] * 5 < tot["b"], "带局外记录时 battle_win5 < 20%")
	print("VARIETY_TIME %.1fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("VARIETY_TEST pass=%d fail=%d" % [passes, fails])
	print("VARIETY_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

## 走到第一个战斗节点（选第 0 扇门）
static func _to_cards(sd: int, info: Dictionary) -> RunState:
	var run := RunState.start(sd)
	Expedition.begin(run, ["fire01", "poison01", "water01", "elec01"], false, info)
	Expedition.choose_door(run, 0)
	return run

static func _sig(run: RunState) -> String:
	return ",".join(run.card_offer.map(func(c): return "%s|%s" % [c["map"], c["goal"]["type"]]))

func _unit_checks() -> void:
	# 1. 没有记录 / 空记录 = 和以前一样
	var same := true
	for i in 40:
		var a := _to_cards(1000 + i, {})
		var b := _to_cards(1000 + i, {"recent": {}})
		if _sig(a) != _sig(b): same = false
	ok(same, "空的局外记录不改变抽卡")
	# 2. 见过的记进 rooms[].seen：两张卡都记、选中的那张记目标
	var run := _to_cards(7, {})
	var seen: Dictionary = run.room().get("seen", {})
	ok(seen.size() == 2 and seen.values().all(func(g): return g == ""), "两张卡都记成见过（没选）")
	var c0: Dictionary = run.card_offer[0]
	Expedition.choose_card(run, 0)
	ok(str(run.room()["seen"].get(c0["map"], "")) == c0["goal"]["type"], "选中的那张记下目标")
	# 3. note_recent：按房子记到访，只留 visits_remembered 次；事件按局只留 runs_remembered 局
	run.events_seen = ["ev_x"]
	var rec := {}
	var keep := int(Expedition.VARIETY.get("visits_remembered", 3))
	for k in keep + 2: rec = Expedition.note_recent(rec, run)
	var t: String = run.room()["type"]
	ok(rec["maps"][t].size() == keep, "每个房子只记最近 %d 次到访" % keep)
	ok(rec["events"].size() == int(Expedition.VARIETY.get("runs_remembered", 2)), "事件只记最近几局")
	ok(Expedition.note_recent({}, run) != rec and rec["maps"][t][0].has(c0["map"]), "note_recent 不改传进来的记录、最新的在最前")
	# 4. 降权：上一次到访打过的图，权重是 map_played[0] 倍；同目标再乘 goal_played[0]
	var r2 := _to_cards(7, {"recent": rec})
	ok(is_equal_approx(Expedition.recent_map_weight(r2, c0["map"]), _prod("map_played", keep)), "打过的图按到访次数连乘降权")
	ok(Expedition.recent_map_weight(r2, "no_such_map") == 1.0, "没见过的图不降权")
	ok(Expedition.recent_goal_weight(r2, c0["map"], c0["goal"]["type"]) < 1.0 and Expedition.recent_goal_weight(r2, c0["map"], "no_goal") == 1.0, "同一张图的同一个目标降权，别的目标不降")
	var any_ev: String = RunEvents.DB.keys()[0]
	var r3 := _to_cards(7, {"recent": {"events": [[any_ev]]}})
	ok(is_equal_approx(RunEvents.weight(r3, any_ev), RunEvents.weight(_to_cards(7, {}), any_ev) * Expedition._vcfg("event_seen", 0)), "上一局遇到过的事件权重 × event_seen[0]")
	# 5. 刚打过的图真的少出现：同一个种子范围内，带记录时第一个节点抽到上一次打过的图的次数要少很多
	var hit_off := 0; var hit_on := 0
	for i in 200:
		var a := _to_cards(5000 + i, {})
		var prev := {}
		for c in a.card_offer: prev[c["map"]] = c["goal"]["type"]
		var memo := {"maps": {str(a.room()["type"]): [prev]}}
		var b := _to_cards(5000 + i, {"recent": memo})
		for c in b.card_offer: if prev.has(c["map"]): hit_on += 1
		hit_off += a.card_offer.size()
	ok(hit_on * 3 < hit_off, "上一次到访打过的图再抽到的少得多（%d / %d）" % [hit_on, hit_off])
	# 6. 存档读写
	var p := Profile.create(TMP)
	p.recent = rec
	p.save()
	var q := Profile.load_or_create(TMP)
	ok(JSON.stringify(q.recent) == JSON.stringify(JSON.parse_string(JSON.stringify(rec))), "局外记录存档读写")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	ok(Profile.create(TMP).recent.is_empty(), "新存档没有记录")

static func _prod(key: String, n: int) -> float:
	var w := 1.0
	for i in n: w *= Expedition._vcfg(key, i)
	return w

static func _hits(a: Dictionary, b: Dictionary) -> bool:
	for k in a:
		if b.has(k): return true
	return false
