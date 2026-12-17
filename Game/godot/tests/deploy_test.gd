extends Node
## 开局站位（策划案 28）的回归测试：布阵区、被包围的地图、突袭打散、自动玩家布阵、存档回放带站位、任务卡上的站位。
## 运行：Godot --headless --path Game/godot res://tests/deploy_test.tscn

const HEROES := ["fire01", "poison01", "water01", "elec01"]
const PARTY := ["fire01", "water01", "elec01"]
var fails := 0
var passes := 0

func _ready() -> void:
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_"):
			call(n)
	print("DEPLOY_TEST pass=%d fail=%d" % [passes, fails])
	print("DEPLOY_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func ok(cond: bool, what: String) -> bool:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)
	return cond

func _battle_maps() -> Array:
	var out := []
	for id in Expedition.TEMPLATES:
		if Expedition.TEMPLATES[id].get("kind", "battle") in ["battle", "boss"]: out.append(id)
	out.sort()
	return out

func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

func _fp(s: GState) -> String:
	var us := []
	for u in s.units: us.append([u.uid, u.kind, u.alive, u.pos, u.hp, u.shield, u.burn, u.poison, u.wet, u.intent])
	var g := []
	for c in s.ground: g.append([c, s.ground[c], s.gtime.get(c, -1)])
	g.sort()
	return JSON.stringify([s.turn_no, s.heart, us, g, s.pending_spawns.size(), s.stats])

# ---------------------------------------------------------------- 数据
func test_data() -> void:
	for f in ["line", "center", "scout", "ambush"]:
		var d := Deploy.info(f)
		ok(str(d.get("name", "")) != "" and str(d.get("text", "")) != "" and Icons.tex(str(d.get("icon", ""))) != null, "站位 %s 有名字、说明、图标" % f)
	ok(not Deploy.info("ambush").get("choose", true), "突袭不能布阵")
	ok(Expedition.MODS["nightmare"].get("nm_ambush", {}).get("formation", "") == "ambush", "噩梦修正被包抄 = 突袭")

## 每张战斗图：布阵区放得下 3 只，格子都能站；列阵 = 下面两排
func test_zones() -> void:
	var bad := []
	for id in _battle_maps():
		var L := Levels.load_map(id)
		var s := Levels.build_from(L, PARTY, 0, [], 1)
		var z := Deploy.zone(s, L)
		if not Deploy.can_choose(s, L) or z.size() < 3: bad.append(id); continue
		for c in z:
			if not Deploy.cell_ok(s, c): bad.append(id + "@%s" % c)
		for h in s.alive_units("hero"):
			if not z.has(h.pos): bad.append(id + " 默认站位不在布阵区")
		if Deploy.formation(L) == "line":
			var rows := {}
			for c in z: rows[c.y] = true
			if rows.keys().size() != 2: bad.append(id + " 列阵不是两排 %s" % [rows.keys()])
	ok(bad.is_empty(), "所有战斗图都能布阵：%s" % [bad])

## 被包围的图（每个房子至少 2 张）：布阵区在正中、出生点在四条边上
func test_center_maps() -> void:
	var per_house := {}
	for id in _battle_maps():
		var m: Dictionary = Expedition.TEMPLATES[id]
		if str(m.get("formation", "")) != "center": continue
		per_house[m["room_type"]] = int(per_house.get(m["room_type"], 0)) + 1
		var L := Levels.load_map(id)
		var s := Levels.build_from(L, PARTY, 0, [], 1)
		var z := Deploy.zone(s, L)
		var sides := {}
		for p in s.spawn_points:
			if p.y == 0: sides["T"] = true
			elif p.y == s.h - 1: sides["B"] = true
			elif p.x == 0: sides["L"] = true
			elif p.x == s.w - 1: sides["R"] = true
		ok(sides.size() == 4, "%s 出生点在四条边上 %s" % [id, sides.keys()])
		var mid := Vector2((s.w - 1) / 2.0, (s.h - 1) / 2.0)
		ok(z.all(func(c): return absf(c.x - mid.x) <= 1.5 and absf(c.y - mid.y) <= 1.5), "%s 布阵区在中间" % id)
		for sl in m.get("enemy_slots", []):
			var c := Vector2i(int(sl["pos"][0]), int(sl["pos"][1]))
			ok(z.all(func(q): return _cheb(q, c) >= 2), "%s 敌人位 %s 不贴着布阵区" % [id, c])
	for house in ["nursery", "bathroom", "kitchen", "attic", "backyard", "roof", "basement", "street", "master", "living"]:
		ok(int(per_house.get(house, 0)) >= 2, "%s 至少 2 张被包围的图（%d）" % [house, int(per_house.get(house, 0))])

## 摆位：布阵区里随便摆、换位；出了布阵区、两只叠在一起都不行（整组不动）
func test_apply() -> void:
	var L := Levels.load_map("nur_01")
	var s := Levels.build_from(L, PARTY, 0, [], 1)
	var z := Deploy.zone(s, L)
	var before := Deploy.placement_of(s)
	var top: Vector2i = z[0]
	ok(top.y == s.h - 2, "列阵的布阵区有倒数第二排")
	ok(Deploy.apply(s, L, {"fire01": top}), "摆到倒数第二排")
	ok(s.unit_at(top) != null and s.unit_at(top).kind == "fire01", "火01 站过去了")
	var w0: Vector2i = s.alive_units("hero").filter(func(u): return u.kind == "water01")[0].pos
	ok(Deploy.apply(s, L, {"fire01": w0, "water01": top}), "换位")
	ok(s.unit_at(top).kind == "water01" and s.unit_at(w0).kind == "fire01", "换位以后各在各的格子")
	var snap := Deploy.placement_of(s)
	ok(not Deploy.apply(s, L, {"fire01": Vector2i(3, 2)}), "布阵区外面不行")
	ok(not Deploy.apply(s, L, {"fire01": top}), "和别人叠在一起不行")
	ok(Deploy.placement_of(s) == snap, "不合法的整组不动")
	ok(before.size() == 3, "三只都有站位")

## 突袭：按这一场的种子打散，同一场每次一样；彼此隔开、不贴着敌人、站得住
func test_ambush() -> void:
	var spread := 0
	var n := 0
	for id in _battle_maps():
		var L := Levels.load_map(id)
		L["formation"] = "ambush"
		for sd in [3, 11]:
			var a := Levels.build_from(L, PARTY, 0, [], sd)
			var b := Levels.build_from(L, PARTY, 0, [], sd)
			ok(Deploy.placement_of(a) == Deploy.placement_of(b), "%s 突袭站位同一种子一样" % id)
			ok(not Deploy.can_choose(a, L), "%s 突袭不能布阵" % id)
			var hs := a.alive_units("hero")
			var others := a.units.filter(func(u): return u.alive and u.side != "hero")
			for h in hs:
				ok(a.is_free(h.pos) == false and not a.blocked(h.pos) and not a.gprop(a.g(h.pos), "fall") and not (h.pos in a.spawn_points), "%s 打散的格子站得住 %s" % [id, h.pos])
				ok(others.all(func(e): return e.pos != h.pos), "%s 不和敌人叠在一起" % id)
			var mind := 99
			for i in hs.size():
				for j in range(i + 1, hs.size()): mind = mini(mind, _cheb(hs[i].pos, hs[j].pos))
			n += 1
			if mind >= 3: spread += 1
	ok(spread * 10 >= n * 9, "九成以上的突袭三只彼此隔 3 格（%d/%d）" % [spread, n])

## 自动玩家布阵：在布阵区里、不重叠、不贴脸；同一场每次一样
func test_bot_plan() -> void:
	for id in ["nur_01", "nur_09", "kit_11", "roof_12", "bath_03"]:
		var L := Levels.load_map(id)
		var s := Levels.build_from(L, PARTY, 0, [], 5)
		var z := Deploy.zone(s, L)
		var p := Deploy.bot_plan(s, L)
		ok(p.size() == 3, "%s 三只都摆了" % id)
		var cells := {}
		for k in p:
			ok(z.has(p[k]), "%s %s 在布阵区里" % [id, k])
			cells[p[k]] = true
		ok(cells.size() == 3, "%s 不重叠" % id)
		ok(Deploy.bot_plan(s, L) == p, "%s 同一场每次一样" % id)

## 存档回放：自动玩家布阵后打几回合，站位和操作经过 JSON 以后在新的一场里回放，状态完全一样
func test_replay() -> void:
	for sd in [41, 42, 43, 44]:
		var run := RunState.start(sd)
		Expedition.begin(run, HEROES)
		Expedition.choose_door(run, 0)
		Expedition.choose_card(run, 0)
		var L := Expedition.level_of(run.card, run)
		if sd % 2 == 0:
			L = Levels.load_map("bath_09")      # 被包围的图也回放一次
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var a := BattleSim.new(L, PARTY, run.relics, 90 + sd, {}, 1)
		a.recording = true
		ok(a.deploy(Deploy.bot_plan(a.s, L)), "种子 %d 自动布阵" % sd)
		a.open()
		for t in 2:
			if a.result != "": break
			a.bot_turn(1.0, rng)
			a.end_turn()
		var txt := JSON.stringify(RunSave.encode({"deploy": a.placed, "log": a.actions}))
		var back: Dictionary = RunSave.decode(Rules._ints(JSON.parse_string(txt)))
		var b := BattleSim.new(L, PARTY, run.relics, 90 + sd, {}, 1)
		ok(b.deploy(back["deploy"]), "种子 %d 读档时站位合法" % sd)
		b.open()
		var all := true
		for act in back["log"]: all = all and b.apply(act)
		ok(all and _fp(a.s) == _fp(b.s), "种子 %d 带站位回放，状态一样" % sd)

## 事件和噩梦修正把下一场改成突袭：卡上写着，进了战斗就是打散的
func test_card_mods() -> void:
	var run := RunState.start(7)
	Expedition.begin(run, HEROES)
	Expedition.choose_door(run, 0)
	run.mods_next = [{"op": "formation", "v": "ambush", "src": "测试"}]
	var cards := Expedition.draw_cards(run)
	ok(cards.size() > 0 and Expedition.formation_of(cards[0]) == "ambush", "事件修正：下一场突袭")
	ok(str(cards[0].get("event_mods", [""])[0]).contains("遭到突袭"), "卡上写着遭到突袭：%s" % [cards[0].get("event_mods", [])])
	var L := Expedition.level_of(cards[0], run)
	var s := Levels.build_from(L, PARTY, 0, run.relics, 9)
	ok(not Deploy.can_choose(s, L) and Deploy.preview_zone(L).is_empty(), "突袭的卡不画布阵区、不能布阵")
	ok(RunEvents.mod_text({"op": "formation", "v": "scout"}).begins_with("抢占先机"), "抢占先机的说明")
	# 抢占先机：离敌人 3 格以外都能摆
	var L2 := Levels.load_map("kit_03")
	L2["formation"] = "scout"
	var s2 := Levels.build_from(L2, PARTY, 0, [], 1)
	var z2 := Deploy.zone(s2, L2)
	var es := s2.alive_units("enemy")
	ok(z2.size() >= 6 and z2.all(func(c): return es.all(func(e): return _cheb(e.pos, c) >= 3)), "抢占先机：离敌人 3 格以外都能摆（%d 格）" % z2.size())
	# 被包围的模板：卡的 formation 跟着模板走
	var card := {"map": "nur_09"}
	ok(Expedition.formation_of(card) == "center", "被包围的模板生成的卡也是被包围")

## 新事件：选项里有突袭 / 抢占先机，文字和数据都在
func test_events() -> void:
	var found := {}
	for id in RunEvents.DB:
		var ev: Dictionary = RunEvents.DB[id]
		if not ev.get("ready", true): continue
		for o in ev.get("options", []):
			for e in o.get("effects", []):
				if e.get("op", "") != "next_battle": continue
				for m in e.get("mods", []):
					if m.get("op", "") == "formation":
						found[str(m.get("v", ""))] = true
						ok(str(o.get("preview", "")).contains(str(Deploy.info(str(m["v"]))["name"])), "%s/%s 的预览写了站位" % [id, o.get("id", "")])
	ok(found.has("ambush") and found.has("scout"), "事件里有突袭和抢占先机（%s）" % [found.keys()])
