extends Node
## 长夜（通关后的进阶难度，策划案 32）的测试：数据、累计、开局、任务卡 / Boss 卡 / 商店 / 金币 / 完美房间、
## 局外进度（解锁、贴纸、存档往返）、局内存档带着等级。
## 运行：Godot --headless --path Game/godot res://tests/ascension_test.tscn

const HEROES := ["fire01", "poison01", "water01", "elec01"]
const TMP := "user://ascension_test_profile.json"
const KNOWN := ["elites_add", "boss_hp_add", "final_boss_hp_add", "boss_adds_add", "boss_elite", "target_add", "enemy_hp_add",
	"calm_start_add", "calm_max_add", "perfect_calm_add", "price_pct", "gold_pct", "params"]

var fails := 0
var passes := 0

func _ready() -> void:
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_"): call(n)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	print("ASC_TEST pass=%d fail=%d" % [passes, fails])
	print("ASC_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func ok(cond: bool, what: String) -> void:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)

## 同一个种子、同一扇门，按长夜 lv 开一局，走到第一个战斗节点
func run_at(lv: int, sd := 77, houses := 0) -> RunState:
	var run := RunState.start(sd)
	Expedition.begin(run, HEROES, false, {"ascension": lv, "houses_beaten": houses})
	Expedition.choose_door(run, 0)
	return run

func all_enemies(card: Dictionary) -> Array:
	var out: Array = card.get("enemies", []).duplicate()
	var wk: Array = card.get("waves", {}).keys()
	wk.sort()
	for w in wk: out.append_array(card["waves"][w])
	return out

func elites(card: Dictionary) -> int:
	return all_enemies(card).filter(func(e): return e.get("elite", false) and not e.get("flee", false)).size()

func op_value(card: Dictionary, key: String) -> int:
	for pair in card.get("ops", []):
		if pair[0] == "difficulty" and pair[1].get("key", "") == key: return int(pair[1]["value"])
	return -999

# ---------------------------------------------------------------- 数据
func test_data() -> void:
	var lv: Array = Ascension.DB.get("levels", [])
	ok(lv.size() == Ascension.max_level() and Ascension.max_level() >= 10, "等级数 = max（%d / %d）" % [lv.size(), Ascension.max_level()])
	var names := {}
	for i in lv.size():
		var d: Dictionary = lv[i]
		ok(int(d.get("level", 0)) == i + 1, "第 %d 条的 level 连续" % (i + 1))
		ok(str(d.get("name", "")) != "" and str(d.get("text", "")) != "", "第 %d 级有名字和说明" % (i + 1))
		ok(not names.has(d.get("name", "")), "第 %d 级名字不重复" % (i + 1))
		names[d.get("name", "")] = true
		ok(d.get("mods", {}).size() > 0, "第 %d 级有效果" % (i + 1))
		for k in d.get("mods", {}): ok(KNOWN.has(k), "第 %d 级的键 %s 引擎认识" % [i + 1, k])
	ok(Ascension.sum(0, "elites_add") == 0 and Ascension.sum(1, "elites_add") == 1 and Ascension.sum(12, "elites_add") == 1, "累计：精英只在第 1 级加 1")
	ok(Ascension.param(8, "enemy_dmg_bonus") == 0 and Ascension.param(9, "enemy_dmg_bonus") == 1, "累计：伤害从第 9 级起 +1")
	ok(Ascension.lines(5).size() == 5 and Ascension.lines(0).is_empty(), "说明条目数 = 等级")
	ok(Icons.tex("nightsky") != null, "长夜图标存在")

# ---------------------------------------------------------------- 开局
func test_begin_calm() -> void:
	var base := run_at(0)
	ok(base.ascension == 0 and base.calm == Expedition.calm_start({}), "普通：开局安稳度照旧（%d）" % base.calm)
	var a3 := run_at(3, 77, 3)
	ok(a3.calm == Expedition.calm_start({"houses_beaten": 3}) - 1, "长夜 3：开局安稳度 −1（%d）" % a3.calm)
	var a3low := run_at(3, 77, 0)
	ok(a3low.calm >= 1, "长夜 3：最少 1（%d）" % a3low.calm)
	var a12 := run_at(12, 77, 5)
	ok(a12.calm_max() == int(Expedition.ECON.get("calm_max", 7)) - 1, "长夜 12：安稳度上限 −1（%d）" % a12.calm_max())
	ok(a12.calm <= a12.calm_max(), "开局不超过上限")
	var over := run_at(99)
	ok(over.ascension == Ascension.max_level(), "等级超过上限时截断")

# ---------------------------------------------------------------- 任务卡
func test_cards() -> void:
	var c0: Dictionary = run_at(0).card_offer[0]
	var plain := RunState.start(77)
	Expedition.begin(plain, HEROES)
	Expedition.choose_door(plain, 0)
	ok(JSON.stringify(plain.card_offer) == JSON.stringify(run_at(0).card_offer), "长夜 0 的卡和不传等级一模一样")
	var c1: Dictionary = run_at(1).card_offer[0]
	ok(elites(c1) == elites(c0) + 1, "长夜 1：多 1 只精英（%d → %d）" % [elites(c0), elites(c1)])
	var es := [{"kind": "a", "elite": true}, {"kind": "b"}, {"kind": "c", "flee": true}]
	var ws := {"1": [{"kind": "d", "elite": true}], "2": [{"kind": "e", "elite": true}]}
	Expedition._extra_elites(es, ws, 1)
	ok(es[1].get("elite", false) and not es[2].get("elite", false), "长夜 1：固定位置的精英满了，也会再找一只普通敌人当精英（逃跑者不算）")
	var c4: Dictionary = run_at(4).card_offer[0]
	if c0.has("target_count"):
		for w in c0["target_count"]:
			ok(int(c4["target_count"][w]) == int(c0["target_count"][w]) + 1, "长夜 4：第 %s 轮目标数 +1" % w)
	else:
		ok(all_enemies(c4).size() > all_enemies(c0).size(), "长夜 4：全歼关每波多 1 只")
	var c6: Dictionary = run_at(6).card_offer[1]
	var c5: Dictionary = run_at(5).card_offer[1]
	var plain_hp := all_enemies(c5).filter(func(e): return not e.get("elite", false) and not e.get("flee", false)).map(func(e): return int(e.get("hp_add", 0)))
	var more_hp := all_enemies(c6).filter(func(e): return not e.get("elite", false) and not e.get("flee", false)).map(func(e): return int(e.get("hp_add", 0)))
	ok(plain_hp.size() > 0 and plain_hp.size() == more_hp.size(), "长夜 5 / 6 同样的敌人")
	var all_plus := true
	for i in mini(plain_hp.size(), more_hp.size()):
		if more_hp[i] != plain_hp[i] + 1: all_plus = false
	ok(all_plus, "长夜 6：普通小怪血量 +1（%s → %s）" % [plain_hp, more_hp])
	ok(op_value(run_at(7).card_offer[0], "ai_lethal_cap") == op_value(c0, "ai_lethal_cap") + 1, "长夜 7：致死上限 +1")
	ok(op_value(run_at(7).card_offer[0], "ai_lethal_add") == op_value(c0, "ai_lethal_add") + 4, "长夜 7：补刀分 +4")
	ok(op_value(run_at(9).card_offer[0], "enemy_dmg_bonus") == op_value(c0, "enemy_dmg_bonus") + 1, "长夜 9：敌人伤害 +1")
	ok(op_value(run_at(8).card_offer[0], "enemy_dmg_bonus") == op_value(c0, "enemy_dmg_bonus"), "长夜 8：伤害还没加")
	var g0 := int(c0["base_gold"])
	var g10 := int(run_at(10).card_offer[0]["base_gold"])
	ok(g10 < g0 and g10 >= 5 and g10 % 5 == 0, "长夜 10：战斗金币打折（%d → %d）" % [g0, g10])
	var lvl := Expedition.level_of(run_at(12).card_offer[0], run_at(12))
	ok(lvl.has("map") and lvl["enemies"].size() > 0, "长夜 12 的卡能搭成关卡")

# ---------------------------------------------------------------- 首领
func boss_at(lv: int, room := 0) -> Dictionary:
	var run := RunState.start(91)
	Expedition.begin(run, HEROES, false, {"ascension": lv})
	var t := "backyard" if room == 3 else "nursery"
	run.rooms = []
	for i in room + 1: run.rooms.append({"type": t, "mod": "", "bias": "gold", "boss": "", "downs": 0, "result": ""})
	run.room_index = room
	return Expedition.boss_card(run)

func boss_unit(card: Dictionary) -> Dictionary:
	for e in card["enemies"]:
		if e.get("boss", false): return e
	return {}

func test_boss() -> void:
	var b0 := boss_at(0)
	ok(int(boss_unit(boss_at(2))["hp"]) == int(boss_unit(b0)["hp"]) + 3, "长夜 2：首领血量 +3")
	ok(not boss_unit(b0).get("elite", false) and boss_unit(boss_at(11)).get("elite", false), "长夜 11：房间 1 的首领也是精英")
	ok(boss_at(11)["enemies"].size() >= b0["enemies"].size() + 2, "长夜 11：开场多 2 只小怪（%d → %d）" % [b0["enemies"].size(), boss_at(11)["enemies"].size()])
	ok(int(boss_at(4)["target_count"]["1"]) == int(b0["target_count"]["1"]) + 1, "长夜 4：首领战目标数 +1")
	var f11 := int(boss_unit(boss_at(11, 3))["hp"])
	var f12 := int(boss_unit(boss_at(12, 3))["hp"])
	ok(f12 == f11 + 5, "长夜 12：最后一站的首领血量再 +5（%d → %d）" % [f11, f12])
	ok(int(boss_unit(boss_at(12, 0))["hp"]) == int(boss_unit(boss_at(11, 0))["hp"]), "长夜 12：前面的首领不加")
	ok(int(boss_at(10)["base_gold"]) < int(b0["base_gold"]), "长夜 10：首领金币打折")

# ---------------------------------------------------------------- 商店、完美房间
func test_shop_and_perfect() -> void:
	var r0 := run_at(0)
	var r5 := run_at(5)
	ok(RunShop.calm_price(r5) > RunShop.calm_price(r0), "长夜 5：买安稳度更贵（%d → %d）" % [RunShop.calm_price(r0), RunShop.calm_price(r5)])
	ok(RunShop.relic_price(r5, "r_ember", false) > RunShop.relic_price(r0, "r_ember", false), "长夜 5：遗物更贵")
	for pair in [[7, 1], [8, 0]]:
		var run := run_at(pair[0], 77, 5)
		run.calm = 2
		run.node_index = Expedition.layout_nodes(run).size() - 1
		run.rooms[run.room_index]["downs"] = 0
		Expedition.advance(run)
		ok(run.calm == 2 + pair[1], "长夜 %d：完美房间回 %d 安稳度（%d）" % [pair[0], pair[1], run.calm])

# ---------------------------------------------------------------- 局外进度
func test_profile() -> void:
	var p := Profile.create(TMP)
	ok(p.asc_top == -1 and p.asc_unlocked() == 0, "新存档：长夜没开放")
	var r := p.clear_ascension(0, ["fire01", "water01"])
	ok(r["first"] and r["unlocked"] == 1 and p.asc_unlocked() == 1, "第一次通关：开放长夜 1")
	ok(r["rewards"].size() >= 2 and str(r["rewards"]).contains("夜光星星"), "第一次通关的奖励写着夜光星星（%s）" % [r["rewards"]])
	ok(p.asc_pick == 1, "下一次默认选刚开放的一级")
	ok(p.asc_best_of("fire01") == 0 and p.asc_best_of("elec01") == -1, "贴纸：带去的怪物记 0，没带的 -1")
	var again := p.clear_ascension(0, ["elec01"])
	ok(not again["first"] and again["unlocked"] == -1 and again["rewards"].is_empty() and again["best"] == ["elec01"], "再通关普通：不重复奖励，只补贴纸")
	p.clear_ascension(1, ["fire01"])
	ok(p.asc_unlocked() == 2 and p.asc_best_of("fire01") == 1, "通关长夜 1：开放 2")
	p.asc_pick = 0
	p.save()
	var q := Profile.load_or_create(TMP)
	ok(q.asc_top == 1 and q.asc_unlocked() == 2 and q.asc_pick == 0 and q.asc_best_of("fire01") == 1 and q.asc_best_of("elec01") == 0, "存档往返")
	for i in range(2, 20): q.clear_ascension(i, ["fire01"])
	ok(q.asc_top == Ascension.max_level() and q.asc_unlocked() == Ascension.max_level(), "最高到 max")
	var top := q.clear_ascension(Ascension.max_level(), ["poison01"])
	ok(top["unlocked"] == -1, "最高一级再通关不开放新的")
	var old := Profile.new()
	old.from_dict({"roster": {}})
	ok(old.asc_top == -1 and old.asc_pick == 0, "旧存档没有长夜字段：没开放")

func test_run_save_keeps_level() -> void:
	var run := run_at(6)
	var back := RunState.from_dict(JSON.parse_string(JSON.stringify(run.to_dict())))
	ok(back.ascension == 6, "局内存档带着长夜等级")
