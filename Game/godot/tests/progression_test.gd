extends Node
## 新存档的渐进解锁（策划案 34，D103）的测试：数据、阶梯、怪物带来元素、夜数结算、老存档、
## 新存档的一局里不出现没开放的东西（门、地图、敌人、Boss、词缀、修正、事件、遗物、故障房）、全开 = 和不写 mechs 完全一样、技能候选往后排。
## 运行：Godot --headless --path Game/godot res://tests/progression_test.tscn [-- 局数=120]

const HEROES := ["fire01", "poison01", "water01", "elec01"]
const TMP := "user://progression_test_profile.json"

var fails := 0
var passes := 0
var runs := 120

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].is_valid_int(): runs = int(args[0])
	var t0 := Time.get_ticks_msec()
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_"): call(n)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	print("PROG_TEST pass=%d fail=%d time=%.1fs" % [passes, fails, (Time.get_ticks_msec() - t0) / 1000.0])
	print("PROG_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func ok(cond: bool, what: String) -> void:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)

func _json(p: String) -> Dictionary:
	var f := FileAccess.open(p, FileAccess.READ)
	var v = JSON.parse_string(f.get_as_text()) if f else {}
	return v if v is Dictionary else {}

func start(sd: int, mechs) -> RunState:
	var run := RunState.start(sd)
	var info := {}
	if mechs is Array: info["mechs"] = mechs
	Expedition.begin(run, HEROES, false, info)
	return run

# ---------------------------------------------------------------- 数据
func test_data() -> void:
	var D := Progression.DB
	var mx := _json("res://data/matrix.json")
	var elems := {}
	var tags := {}
	for e in mx.get("elements", []):
		elems[str(e["name"])] = true
		for t in e.get("tags", []): tags[str(t["name"])] = true
	var legend: Dictionary = Levels.legend.get("ground", {})
	var grounds := {}
	for ch in legend: grounds[str(legend[ch])] = true
	var hazards: Dictionary = _json("res://data/battle_mods.json").get("hazards", {})
	var forms: Dictionary = _json("res://data/run/formations.json").get("formations", {})
	for el in D.get("base", []): ok(elems.has(el), "基础元素 %s 在矩阵里" % el)
	var ids := Progression.mech_ids()
	ok(ids.size() >= 4, "至少 4 个进阶机制（%d）" % ids.size())
	var last := -1
	for st in D.get("ladder", []):
		ok(int(st["after"]) > last, "阶梯夜数递增（%d）" % int(st["after"]))
		last = int(st["after"])
		ok(st.get("mechs", []).size() >= 1 and st.get("mechs", []).size() <= 2, "每一步 1~2 个机制")
	ok(int(D["ladder"][0]["after"]) >= 1, "第一局什么都不加")
	for id in ids:
		var m := Progression.mech(id)
		ok(not m.is_empty(), "%s 有定义" % id)
		ok(Progression.after_of(id) > 0, "%s 在阶梯里" % id)
		ok(str(m.get("name", "")) != "" and str(m.get("line", "")) != "", "%s 有名字和一句话" % id)
		ok(Icons.tex(str(m.get("icon", ""))) != null, "%s 的图标存在" % id)
		var el := str(m.get("element", ""))
		if el != "":
			ok(elems.has(el), "%s 的元素在矩阵里" % id)
			ok(not D.get("base", []).has(el), "%s 不是基础元素" % id)
		for g in m.get("ground", []): ok(grounds.has(g) or tags.has(g), "%s 的地形 %s 存在" % [id, g])
		for h in m.get("hazards", []): ok(hazards.has(h), "%s 的灾害 %s 存在" % [id, h])
		for f in m.get("formations", []): ok(forms.has(f) and f != "line", "%s 的站位 %s 存在（不能是 line）" % [id, f])
	# 每个房子要的机制都有人管；新存档至少 3 个前三站的房子 + 1 个终局房子
	var lk := start(1, [])
	var early := Expedition.ROOMS.keys().filter(func(t): return Expedition.ROOMS[t].get("mvp", false) and not Expedition.ROOMS[t].get("final", false) and Progression.house_ok(lk, t))
	var final := Expedition.ROOMS.keys().filter(func(t): return Expedition.ROOMS[t].get("mvp", false) and Expedition.ROOMS[t].get("final", false) and Progression.house_ok(lk, t))
	ok(early.size() >= Expedition.rooms_per_run() - 1, "新存档前三站够 3 个房子（%s）" % [early])
	ok(final.size() >= 1, "新存档至少 1 个终局房子（%s）" % [final])

# ---------------------------------------------------------------- 阶梯
func test_ladder() -> void:
	ok(Progression.open_for(0, HEROES).is_empty(), "第 0 夜：只有基础元素")
	var full := Progression.full_nights()
	ok(Progression.complete(Progression.open_for(full, HEROES)), "第 %d 夜：全开" % full)
	ok(not Progression.complete(Progression.open_for(full - 1, HEROES)), "差一夜不全开")
	var prev := 0
	for n in range(0, full + 1):
		var c := Progression.open_for(n, HEROES).size()
		ok(c >= prev and c - prev <= 2, "第 %d 夜：一次最多多 2 个（%d → %d）" % [n, prev, c])
		prev = c
	ok(Progression.open_for(1, HEROES).is_empty(), "第 1 夜还没有新机制（每 2~3 夜一次）")
	var first := Progression.open_for(int(Progression.DB["ladder"][0]["after"]), HEROES)
	ok(first == Progression.DB["ladder"][0]["mechs"], "第一步按阶梯开放（%s）" % [first])
	# 怪物带来自己的元素
	ok(Progression.open_for(0, HEROES + ["frost01"]).has("霜"), "冰柜雪人入住：霜马上开放")
	ok(Progression.open_for(0, HEROES + ["wax01", "tooth01"]) == ["蜡"], "烛泪入住：只开蜡（牙仙没有元素）")
	var nx := Progression.next_step(0, [])
	ok(int(nx.get("after", 0)) == int(Progression.DB["ladder"][0]["after"]), "下一步 = 阶梯第一行")
	ok(Progression.next_step(full, Progression.open_for(full, HEROES)).is_empty(), "走完了没有下一步")
	ok(Progression.next_step(0, ["风"]).get("mechs", []) != ["风"], "已经被怪物带来的不再算下一步")
	var info := Progression.settle_info([], ["风"], 2)
	ok(info["new"] == ["风"], "结算：新出现 风")
	ok(info["houses"].has("阁楼") and info["houses"].has("客厅"), "结算：风打开阁楼和客厅（%s）" % [info["houses"]])
	ok(not info["houses"].has("屋顶"), "屋顶还要霜")
	var all := Progression.mech_ids()
	ok(Progression.settle_info(all.slice(0, all.size() - 1), all, full)["secret"], "阶梯走完：故障房开放")

# ---------------------------------------------------------------- 局外存档
func test_profile_nights() -> void:
	var p := Profile.create(TMP)
	ok(p.nights == 0 and p.open_mechs().is_empty() and not p.mechs_complete(), "新存档 0 夜、只有基础元素")
	var run := {"members": {"fire01": {"battles": 2}}, "room1_cleared": false}
	p.settle(run, "abandon")
	ok(p.nights == 0 and p.runs_done == 1, "没打完第 1 个房间就放弃：不算一夜")
	p.settle(run, "be")
	p.settle(run, "be")
	ok(p.nights == 2 and p.open_mechs() == ["风"], "梦碎也算：两夜后风开放（%s）" % [p.open_mechs()])
	run["room1_cleared"] = true
	p.settle(run, "abandon")
	ok(p.nights == 3, "打完第 1 个房间再放弃：算一夜")
	p.save()
	var q := Profile.load_or_create(TMP)
	ok(q.nights == 3, "存档往返保留夜数")
	var legacy := Profile.new()
	legacy.from_dict({"runs_done": 3})
	ok(legacy.nights == Progression.full_nights() and legacy.mechs_complete(), "老存档（打过局、没有 nights）直接全开")
	var fresh := Profile.new()
	fresh.from_dict({"runs_done": 0})
	ok(fresh.nights == 0, "空存档 0 夜")
	p.add_member("frost01", p.runs_done, false)
	ok(p.open_mechs().has("霜"), "名册里有冰柜雪人：霜开放")

# ---------------------------------------------------------------- 新存档的一局
func _check_card(run: RunState, c: Dictionary, what: String) -> void:
	var lk := Progression.locked(run)
	var m: Dictionary = Expedition.TEMPLATES.get(str(c.get("map", "")), {})
	if not m.is_empty() and str(m.get("kind", "battle")) == "battle":
		ok(Progression.map_ok(run, m) or _only_choice(run, m), "%s：地图 %s 没用到没开放的机制" % [what, c["map"]])
	for e in c.get("enemies", []) + _wave_list(c):
		if e is String: e = {"kind": e}
		ok(Progression.kind_ok(run, str(e["kind"])) or _forced(run, e), "%s：敌人 %s 的元素开放了" % [what, e["kind"]])
		if e.has("affix"): ok(Progression.affix_ok(run, str(e["affix"])), "%s：词缀 %s 开放了" % [what, e["affix"]])
	ok(Progression.formation_ok(run, Expedition.formation_of(c)), "%s：站位 %s 开放了" % [what, Expedition.formation_of(c)])
	for h in c.get("hazards", []): ok(Progression.hazard_ok(run, str(h.get("id", ""))), "%s：灾害 %s 开放了" % [what, h.get("id", "")])
	for g in c.get("start_ground", {}).values(): ok(Progression.ground_ok(run, str(g)), "%s：开局地形 %s 开放了" % [what, g])
	if lk.is_empty(): return

## 一个房子里所有地图都用到没开放的机制时，允许退回（不重画地图）
func _only_choice(run: RunState, m: Dictionary) -> bool:
	var rt := str(m.get("room_type", ""))
	for id in Expedition.TEMPLATES:
		var t: Dictionary = Expedition.TEMPLATES[id]
		if str(t.get("room_type", "")) == rt and str(t.get("kind", "battle")) == "battle" and Progression.map_ok(run, t): return false
	return true

## Boss 卡里的 Boss 本身：门上已经定了，按 boss_ok 查过
func _forced(_run: RunState, e: Dictionary) -> bool:
	return e.get("boss", false)

func _wave_list(c: Dictionary) -> Array:
	var out := []
	for w in c.get("waves", {}): out.append_array(c["waves"][w])
	return out

func _walk_run(run: RunState, sd: int, stats: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	for ri in Expedition.rooms_per_run():
		if ri > 0: Expedition.offer_doors(run)
		for d in run.door_offer:
			ok(Progression.house_ok(run, str(d["type"])), "种子 %d 房间 %d：门 %s 开放了" % [sd, ri + 1, d["type"]])
			ok(not d.get("glitch", false) or Progression.locked(run).is_empty(), "种子 %d：没走完阶梯不出故障房" % sd)
			if str(d.get("mod", "")) != "": ok(Progression.mod_ok(run, Expedition.mod_def(str(d["mod"]))), "种子 %d：房间修正 %s 开放了" % [sd, d["mod"]])
			var b := Expedition.boss_of(str(d["type"]), str(d.get("boss", "")))
			ok(Progression.boss_ok(run, b), "种子 %d：Boss %s 开放了" % [sd, d.get("boss", "")])
			stats["houses"][d["type"]] = true
		if run.door_offer.is_empty(): return
		Expedition.choose_door(run, r.randi_range(0, run.door_offer.size() - 1))
		var nodes := Expedition.layout_nodes(run)
		for ni in nodes.size():
			run.node_index = ni
			Expedition.enter_node(run)
			var what := "种子 %d 房间 %d 节点 %d" % [sd, ri + 1, ni]
			for c in run.card_offer: _check_card(run, c, what)
			if not run.card.is_empty(): _check_card(run, run.card, what + "（Boss）")
			if run.event != "":
				ok(Progression.event_ok(run, RunEvents.def(run.event)), "%s：事件 %s 开放了" % [what, run.event])
				stats["events"][run.event] = true
			var offer := Relics.offer(run, ri + 1, run.team, ["general", "general", "theme"], str(run.room().get("type", "")))
			for id in offer: ok(Progression.relic_ok(id, run), "%s：遗物 %s 开放了" % [what, id])

func test_fresh_runs() -> void:
	var stats := {"houses": {}, "events": {}}
	Glitch.force = 1      # 故障房每局都想来：没走完阶梯也不能来
	for i in runs:
		_walk_run(start(9000 + i, []), 9000 + i, stats)
	Glitch.force = -1
	var hs: Array = stats["houses"].keys()
	hs.sort()
	ok(not hs.has("basement") and not hs.has("roof") and not hs.has("nursery") and not hs.has("backyard"), "新存档没见到地下室 / 屋顶 / 儿童房 / 后院（%s）" % [hs])
	ok(hs.has("bathroom") and hs.has("master") and hs.has("kitchen") and hs.has("street"), "新存档见到了浴室 / 主卧 / 厨房 / 门外的路")
	ok(stats["events"].size() >= 10, "新存档事件池够用（见到 %d 个）" % stats["events"].size())
	var s2 := {"houses": {}, "events": {}}
	for i in runs / 2:
		_walk_run(start(9500 + i, ["风"]), 9500 + i, s2)
	ok(s2["houses"].has("attic") and s2["houses"].has("living"), "风开放后：阁楼、客厅出现（%s）" % [s2["houses"].keys()])

## 全开 = 不写 mechs：门、卡、事件、遗物一模一样（不动任何已有的随机流）
func test_full_is_noop() -> void:
	for i in 20:
		var a := start(700 + i, null)
		var b := start(700 + i, Progression.mech_ids())
		ok(JSON.stringify(a.door_offer) == JSON.stringify(b.door_offer), "种子 %d：全开的门和不写一样" % (700 + i))
		Expedition.choose_door(a, 0)
		Expedition.choose_door(b, 0)
		ok(JSON.stringify(a.card_offer) == JSON.stringify(b.card_offer), "种子 %d：全开的任务卡和不写一样" % (700 + i))
		ok(Relics.offer(a, 1, HEROES, ["general", "general", "general"]) == Relics.offer(b, 1, HEROES, ["general", "general", "general"]), "种子 %d：遗物一样" % (700 + i))

func test_relics_and_events() -> void:
	var run := start(5, [])
	var frost := Relics.all_ids().filter(func(id): return Relics.elems(id).has("霜") and Relics.def(id)["rarity"] in ["common", "rare", "legendary"])
	ok(frost.size() > 0 and frost.all(func(id): return not Relics.eligible(id, [], HEROES, run)), "新存档：霜遗物不进池（%d 件）" % frost.size())
	var fire := Relics.all_ids().filter(func(id): return Relics.elems(id) == ["火"] and Relics.def(id)["rarity"] == "common")
	ok(fire.any(func(id): return Relics.eligible(id, [], HEROES, run)), "新存档：火遗物照常")
	ok(Progression.event_needs(RunEvents.def("ev_frosted_window")).has("霜"), "结霜的窗户要霜")
	ok(Progression.event_needs(RunEvents.def("ev_footsteps")).has("包围"), "脚步声要被包围")
	ok(Progression.event_needs(RunEvents.def("ev_air_raid")).is_empty(), "纸箱司令部（炸弹雨）不要进阶机制")
	for i in 40:
		var gr := start(300 + i, [])
		Expedition.choose_door(gr, 0)
		var g := Expedition.pick_guest(gr)
		ok(g.is_empty() or (Progression.house_ok(gr, str(g["house"])) and Progression.kind_ok(gr, str(g["kind"]))), "新存档：串门的首领 %s 来自开放的房子" % g.get("id", ""))
	var open := 0
	for id in RunEvents.DB:
		if Progression.event_ok(run, RunEvents.DB[id]): open += 1
	ok(open >= RunEvents.DB.size() * 0.6, "新存档能抽到的事件 ≥ 六成（%d / %d）" % [open, RunEvents.DB.size()])

# ---------------------------------------------------------------- 技能候选
func test_skill_defer() -> void:
	var p := Profile.create(TMP)
	ok(Progression.skill_needs("poison01", "n_poison01_seal") == ["蜡"], "封口 = 蜡")
	ok(Progression.skill_needs("water01", "n_water01_sleet") == ["霜"], "冻雨 = 霜")
	ok(Progression.skill_needs("fire01", "s_001").is_empty(), "火蛾不要进阶机制")
	var m := p.member("poison01")
	var rest := p.remaining("poison01")
	# 解锁到只剩 封口 和另一个
	var other := ""
	for sid in rest:
		if sid != "n_poison01_seal": other = sid
	m["unlocked"] = m["unlocked"] + rest.filter(func(s): return s != "n_poison01_seal" and s != other)
	var c := p.candidates("poison01")
	ok(c.size() == 2 and c[0] == other and c[1] == "n_poison01_seal", "蜡没开放：封口排在后面（%s）" % [c])
	m["unlocked"] = m["unlocked"] + [other]
	ok(p.candidates("poison01") == ["n_poison01_seal"], "只剩它的时候照样能解锁")
