class_name Expedition
extends RefCounted
## 一局的结构（文本/策划案/14_一局结构与经济.md）：选门 → 房间里的节点（任务卡二选一的战斗、噩梦战、Boss）
## → 下一扇门 …… 4 个房间 → 结算。纯规则，不碰画面：走廊界面（scripts/run/run_screen.gd）、战斗（main.gd）
## 和无画面的整局测试（tests/run_test.gd）都走这里。
##
## 随机全部用 RunSeed.derive(种子, 键)，键见 14 §6.3：结果只取决于种子和键，读档、刷新都不会改变后面的结果。
## 数据：data/run/*.json（节点序列、房间、修正、难度、经济、附加目标）和 data/maps/*.json（schema 2 的地图模板）。

const DIR := "res://data/run/"
const MAP_DIR := "res://data/maps/"
const DANGER := ["火焰", "毒雾", "乌云"]
const GOAL_NAME := {"sweep": "全歼", "survive": "撑过 %d 回合", "guard": "守护玻璃球 %d 回合", "terraform": "%s", "boss": "击败首领",
	"destroy": "摧毁 %d 个%s（%d 回合）", "assassinate": "在它逃出去之前击杀逃跑者（%d 回合）"}
const GOAL_ICON := {"sweep": "skull", "survive": "hourglass", "guard": "globe", "terraform": "grass", "boss": "crown",
	"destroy": "chrysalis", "assassinate": "move"}
const BIAS := {
	"gold": {"name": "金币", "icon": "coin", "text": "常规战基础金 +5"},
	"calm": {"name": "安稳度", "icon": "calm", "text": "多 1 个安稳度附加目标"},
	"relic": {"name": "遗物", "icon": "chest", "text": "商店多 1 个遗物格"},
}

static var LAYOUT: Dictionary = _read(DIR + "layout.json")
static var ROOMS: Dictionary = _index(_read(DIR + "rooms.json").get("rooms", []))
static var ROOM_DATA: Dictionary = _read(DIR + "rooms.json")
static var MODS: Dictionary = _read(DIR + "room_mods.json")
static var DIFF: Dictionary = _read(DIR + "difficulty.json")
static var ECON: Dictionary = _read(DIR + "economy.json")
static var BONUS: Dictionary = _read(DIR + "bonus.json").get("bonus", {})
static var VARIETY: Dictionary = _read(DIR + "variety.json")
static var TEMPLATES: Dictionary = _load_templates()
## 账号第一局的写死流程（策划案 36）：data/run/first_run.json
static var FIRST: Dictionary = _read(DIR + "first_run.json")

static func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("读不到 " + path)
		return {}
	var v = JSON.parse_string(f.get_as_text())
	return Rules._ints(v) if v is Dictionary else {}

static func _index(list: Array) -> Dictionary:
	var out := {}
	for r in list: out[r["id"]] = r
	return out

## 读全部地图模板；schema 1 的按 14 §3.6 的默认值补齐
static func _load_templates() -> Dictionary:
	var out := {}
	var names := []
	for f in DirAccess.get_files_at(MAP_DIR):
		var fn := f.trim_suffix(".remap")
		if fn.ends_with(".json"): names.append(fn)
	names.sort()
	var legacy: Dictionary = ROOM_DATA.get("legacy_room", {})
	for fn in names:
		var m := _read(MAP_DIR + fn)
		if m.is_empty(): continue
		if int(m.get("schema", 1)) < 2:
			m["room_type"] = legacy.get(str(m.get("room", "")), "any")
			m["kind"] = "battle"
			m["tiers"] = [1, 4]
			m["goals"] = [{"type": m.get("goal", "sweep"), "rounds": int(m.get("rounds", 0))}]
			m["scaling"] = "fixed"
		out[m["id"]] = m
	return out

static func layout_nodes(run: RunState) -> Array:
	return LAYOUT.get("layouts", {}).get(run.layout, ["battle", "battle", "battle_nm", "boss"])

static func rooms_per_run() -> int:
	return int(LAYOUT.get("rooms_per_run", 4))

# ================================================================ 开局
## 出发：team = 这一局带来的怪物；first_run = 账号第一局（教学例外）
## meta_info = 出发时的局外信息 {spare: 名册里没带来的怪物, last_run: win / lose}（事件条件用）
static func begin(run: RunState, team: Array, first_run := false, meta_info := {}) -> void:
	run.expedition = true
	run.meta_info = meta_info.duplicate(true)
	run.layout = str(LAYOUT.get("active", "A0"))
	run.team = team.duplicate()
	run.first_run = first_run
	run.ascension = clampi(int(meta_info.get("ascension", 0)), 0, Ascension.max_level())    # 长夜（32）
	run.gold = int(ECON.get("gold_start", 30))
	run.calm_base_max = maxi(1, int(ECON.get("calm_max", 7)) + Ascension.of(run, "calm_max_add"))
	run.calm = mini(maxi(1, calm_start(meta_info) + Ascension.of(run, "calm_start_add")), run.calm_max())
	run.room_index = -1
	run.rooms = []
	offer_doors(run)

## 开局安稳度（局外成长，难度第二轮）：economy.json calm_start 是第一局的起点，
## 每有一个房子的 Boss 打败过（任意一个，局外存档 Profile.beaten），之后每局开局 +calm_meta.per_house，最多 +calm_meta.max。
## meta_info.houses_beaten 由 Meta.start_run 给；测试、旧存档没有 = 0
static func calm_start(meta_info := {}) -> int:
	var cm: Dictionary = ECON.get("calm_meta", {})
	var bonus := mini(int(meta_info.get("houses_beaten", 0)) * int(cm.get("per_house", 0)), int(cm.get("max", 0)))
	return int(ECON.get("calm_start", 5)) + bonus

## 账号第一局写死的第 ri 个房间（下标从 0 起，默认当前房间）；不是第一局、没写、关掉了 = {}
static func script_room(run: RunState, ri := -99) -> Dictionary:
	if not run.first_run or not bool(FIRST.get("enabled", false)): return {}
	if ri == -99: ri = run.room_index
	var rooms: Array = FIRST.get("rooms", [])
	if ri < 0 or ri >= rooms.size(): return {}
	var sr: Dictionary = rooms[ri]
	if not ROOMS.has(str(sr.get("type", ""))): return {}
	# 已经进了这个房间、却不是写死的那栋（更新前开始的第一局存档）：这个房间照常随机
	if ri < run.rooms.size() and str(run.rooms[ri].get("type", "")) != str(sr["type"]): return {}
	return sr

# ================================================================ 选门（14 §2.1、§2.2）
static func offer_doors(run: RunState) -> void:
	var ri := run.room_index + 1
	var sr := script_room(run, ri)
	if not sr.is_empty():
		# 第一局写死的房间（36）：只开这一扇门
		var bid := str(sr.get("boss", ""))
		if boss_of(str(sr["type"]), bid).is_empty(): bid = pick_boss(run, str(sr["type"]), ri)
		run.door_offer = [{"type": str(sr["type"]), "mod": str(sr.get("mod", "")), "bias": str(sr.get("bias", "calm")), "boss": bid, "script": true}]
		if str(sr.get("line", "")) != "": run.door_offer[0]["line"] = str(sr["line"])
		run.phase = "doors"
		return
	var r := RunSeed.rng(run.seed_value, "doors/%d" % ri)
	var used := run.rooms.map(func(x): return x["type"])
	# 终局池（final，22 §1，D90）：离开家的地方（后院、屋顶、门外的路……）。前三个房间的门里不出现；
	# 最后一个房间只从终局池里抽 doors_final 扇门
	var finals := ROOMS.keys().filter(func(t): return ROOMS[t].get("mvp", false) and ROOMS[t].get("final", false))
	var last := ri == rooms_per_run() - 1 and finals.size() > 0
	var types := ROOMS.keys().filter(func(t): return ROOMS[t].get("mvp", false) and not used.has(t) and bool(ROOMS[t].get("final", false)) == last)
	types.sort()
	types = Progression.keep(types, func(t): return Progression.house_ok(run, t))     # 渐进解锁（34）：还没出现在梦里的房子不开门
	RunSeed.shuffle(r, types)
	var n := int(LAYOUT.get("doors_first", 2)) if ri == 0 else int(LAYOUT.get("doors", 3))
	if last: n = int(LAYOUT.get("doors_final", 2))
	var biases := BIAS.keys()
	biases.sort()
	RunSeed.shuffle(r, biases)
	run.door_offer = []
	for i in mini(n, types.size()):
		var t: String = types[i]
		var mods: Array = ROOMS[t].get("mods", []).filter(func(m): return MODS["room"].get(m, {}).get("ready", false) and Progression.mod_ok(run, MODS["room"].get(m, {})))
		var mod: String = mods[r.randi_range(0, mods.size() - 1)] if mods.size() else ""
		run.door_offer.append({"type": t, "mod": mod, "bias": biases[i % biases.size()], "boss": pick_boss(run, t, ri)})
	Glitch.patch_doors(run, ri)      # 故障房（26 §1）：1% 的局在第 2 / 3 个房间换掉最后一扇门
	run.phase = "doors"

## 这扇门后面是哪个 Boss（19 §1，D86）：选门时就抽好，门上写名字。键 boss/<房间序号>/<房子>，不动别的随机
static func pick_boss(run: RunState, t: String, ri: int) -> String:
	var pool: Array = ROOMS.get(t, {}).get("bosses", []).filter(func(b): return int(b.get("from_room", 1)) <= ri + 1)
	if pool.is_empty(): return ""
	pool = Progression.keep(pool, func(b): return Progression.boss_ok(run, b))
	var r := RunSeed.rng(run.seed_value, "boss/%d/%s" % [ri, t])
	return str(pool[r.randi_range(0, pool.size() - 1)]["id"])

## 打赢最后一站以后的结局（22 §1）：Boss 自己写了 ending 用 Boss 的，没写用房子的 {title, sub}
static func ending(run: RunState) -> Dictionary:
	var out := {"title": "黎明", "sub": ""}
	if run.rooms.is_empty(): return out
	var last: Dictionary = run.rooms[-1]
	out.merge(ROOMS.get(str(last.get("type", "")), {}).get("ending", {}), true)
	out.merge(boss_of(str(last.get("type", "")), str(last.get("boss", ""))).get("ending", {}), true)
	return out

## 一个房子的 Boss 定义：按 id 找，找不到用池子里第一个（旧存档、测试）
static func boss_of(t: String, id: String) -> Dictionary:
	var pool: Array = ROOMS.get(t, {}).get("bosses", [])
	for b in pool:
		if str(b.get("id", "")) == id: return b
	return pool[0] if pool.size() else {}

## 这一局当前房间的 Boss
static func boss_def(run: RunState) -> Dictionary:
	return boss_of(str(run.room().get("type", "")), str(run.room().get("boss", "")))

# ================================================================ 串门的首领（16 §7，事件 ev_guest_boss）
## 能来别人 Boss 图串门的首领：[[房子, Boss 定义]]，按房子、Boss 的顺序。
## 不来的：rooms.json 里 guest = false（机制靠自己的图或者要照亮）、两只一起上的（partners）、逃跑者、故障房
static func guest_pool() -> Array:
	var out := []
	for t in ROOMS:
		if ROOMS[t].get("secret", false): continue
		for b in ROOMS[t].get("bosses", []):
			if not b.get("guest", true) or b.get("partners", []).size() or b.get("flee", false): continue
			out.append([str(t), b])
	return out

## 抽一只串门的首领（键 boss_guest/<房间序号>，不动别的随机）：不和本房间的 Boss 重样。{} = 没得抽
static func pick_guest(run: RunState) -> Dictionary:
	var host := boss_def(run)
	var pool := guest_pool().filter(func(p): return str(p[1].get("id", "")) != str(host.get("id", "")) and str(p[1].get("kind", "")) != str(host.get("kind", "")))
	if pool.is_empty(): return {}
	pool = Progression.keep(pool, func(p): return Progression.house_ok(run, p[0]) and Progression.boss_ok(run, p[1]))     # 渐进解锁（34）：还没出现在梦里的房子的首领不来串门
	var r := RunSeed.rng(run.seed_value, "boss_guest/%d" % run.room_index)
	var p: Array = pool[r.randi_range(0, pool.size() - 1)]
	return {"id": str(p[1]["id"]), "house": p[0], "name": str(p[1].get("name", "首领")), "kind": str(p[1].get("kind", "crawler"))}

## 把串门的首领放上 Boss 卡：血量、精英和本房间的 Boss 一样算（boss_hp），再加 md.hp；
## 站在离本房间 Boss 最近、隔开至少 2 格、离部署区至少 3 格的空地上
static func _mod_boss_guest(run: RunState, card: Dictionary, m: Dictionary, md: Dictionary) -> void:
	if not card.get("boss", false) or str(md.get("id", "")) == "": return
	var b := boss_of(str(md.get("house", "")), str(md["id"]))
	if b.is_empty(): return
	var bp: Array = m.get("boss_pos", [3, 1])
	var host := Vector2i(int(bp[0]), int(bp[1]))
	var deploy := _deploy(m)
	var taken := _taken(card, m)
	var best := Vector2i(-1, -1)
	var bd := 999
	for y in m["map"].size():
		for x in str(m["map"][y]).length():
			var c := Vector2i(x, y)
			if taken.has("%d,%d" % [x, y]) or not _is_floor(card, m, c) or _dist(c, deploy) < 3: continue
			var d := maxi(absi(c.x - host.x), absi(c.y - host.y))
			if d < 2: continue
			if d < bd: bd = d; best = c
	if best == Vector2i(-1, -1): return
	card["enemies"].append({"kind": str(b.get("kind", "crawler")), "pos": [best.x, best.y], "boss": true, "hp": boss_hp(run, b) + int(md.get("hp", 0)),
		"name": str(b.get("name", "首领")), "elite": boss_elite(run), "guest": true})
	var gs: Array = card.get("guests", [])
	gs.append({"house": str(md["house"]), "boss": str(md["id"])})
	card["guests"] = gs

static func choose_door(run: RunState, i: int) -> void:
	var d: Dictionary = run.door_offer[i].duplicate(true)
	run.room_index += 1
	d["downs"] = 0
	d["result"] = ""
	d["icon_plan"] = _icon_plan(run, d)
	run.rooms.append(d)
	run.door_offer = []
	run.node_index = 0
	enter_node(run)

## 一个房间里每张常规卡的附加目标图标（14 §3.3 第 1~3 条）：恰好 2 个节点（倾向"安稳度"时 3 个）各有一张卡带安稳度
static func _icon_plan(run: RunState, d: Dictionary) -> Dictionary:
	var r := RunSeed.rng(run.seed_value, "bonus/%d" % run.room_index)
	var battle_nodes := []
	var nodes := layout_nodes(run)
	for i in nodes.size():
		if str(nodes[i]).begins_with("battle"): battle_nodes.append(i)
	var calm_n := int(ECON.get("calm_icons_bias", 3)) if d["bias"] == "calm" else int(ECON.get("calm_icons_per_room", 2))
	var order := battle_nodes.duplicate()
	RunSeed.shuffle(r, order)
	var calm_nodes := order.slice(0, mini(calm_n, order.size()))
	var icons: Dictionary = ECON.get("bonus_icons", {"gold": 1})
	var names := icons.keys()
	names.sort()
	var plan := {}
	for ni in battle_nodes:
		var calm_slot := r.randi_range(0, 1) if calm_nodes.has(ni) else -1
		for slot in 2:
			var list := []
			for k in 2:
				if k == 0 and slot == calm_slot: list.append("calm")
				else: list.append(names[RunSeed.pick_weighted(r, names.map(func(x): return icons[x]))])
			plan["%d/%d" % [ni, slot]] = list
	return plan

# ================================================================ 节点
static func node_type(run: RunState) -> String:
	var nodes := layout_nodes(run)
	return str(nodes[run.node_index]) if run.node_index < nodes.size() else ""

## 进入当前节点：战斗节点抽两张卡，Boss 节点直接定好那一张
static func enter_node(run: RunState) -> void:
	run.card = {}
	run.card_offer = []
	match node_type(run):
		"battle", "battle_nm":
			run.card_offer = draw_cards(run)
			run.phase = "cards"
		"boss":
			_unbench(run, ["before_boss"])
			run.card = boss_card(run)
			run.phase = "node"
		"event":
			var se := str(script_room(run).get("event", ""))
			run.event = se if RunEvents.DB.has(se) else RunEvents.draw(run)     # 第一局写死的事件（36）
			if run.event == "":
				advance(run)       # 池子空了（不该发生）：跳过这个节点
				return
			run.events_seen.append(run.event)
			run.phase = "event"
		"shop":
			RunShop.open(run)
		_:
			run.phase = "node"

static func choose_card(run: RunState, i: int) -> void:
	run.card = run.card_offer[i]
	_note_seen(run, str(run.card.get("map", "")), str(run.card.get("goal", {}).get("type", "")))
	run.card_offer = []
	run.phase = "node"

## 往前走一个节点；房间走完了就结算房间（完美房间 +1 安稳度），再出门或者结束
static func advance(run: RunState) -> void:
	run.node_index += 1
	if run.node_index < layout_nodes(run).size():
		enter_node(run)
		return
	var rm := run.room()
	rm["result"] = "clear"
	# 房间结束：本房间的首领修正、不能上场都过期
	run.mods_boss = []
	run.chains = run.chains.filter(func(c): return int(c.get("room", 0)) > run.room_index)
	_unbench(run, ["before_boss", "room_end"])
	if int(rm.get("downs", 0)) == 0:
		var pc := maxi(0, int(ECON.get("calm_perfect_room", 1)) + Ascension.of(run, "perfect_calm_add"))     # 长夜 8：完美房间不回安稳度
		if pc > 0: gain_calm(run, pc)
		run.last_report["perfect"] = true
	if run.room_index + 1 >= rooms_per_run():
		finish(run, "clear")
	else:
		offer_doors(run)

static func finish(run: RunState, res: String) -> void:
	run.result = res
	run.phase = "end"
	run.card = {}
	run.card_offer = []
	run.door_offer = []

# ================================================================ 安稳度与金钱（14 §5.1、§5.3）
## 加安稳度；满了的部分每点换 15 金（溢出，14 §5.3；"下一场护盾"那一种等经验系统一起做）
static func gain_calm(run: RunState, n: int) -> Dictionary:
	var room_left := run.calm_max() - run.calm
	var add := clampi(n, 0, maxi(0, room_left))
	run.calm += add
	run.stats["calm_gained"] += add
	var over := n - add
	var g := over * int(ECON.get("calm_overflow_gold", 15))
	if g > 0: add_gold(run, g)
	return {"calm": add, "overflow_gold": g}

## 扣安稳度；归零立即 BE（D11、D70）。返回是否 BE
static func lose_calm(run: RunState, n: int) -> bool:
	run.calm = maxi(0, run.calm - n)
	run.stats["calm_lost"] += n
	if run.calm <= 0:
		finish(run, "be")
		return true
	return false

## 花钱（商店）：金币够不够由调用方先查
static func spend(run: RunState, n: int) -> void:
	run.gold = maxi(0, run.gold - n)
	run.stats["gold_spent"] = int(run.stats.get("gold_spent", 0)) + n

static func _unbench(run: RunState, untils: Array) -> void:
	for k in run.bench.keys():
		if untils.has(run.bench[k]): run.bench.erase(k)

static func add_gold(run: RunState, n: int) -> void:
	run.gold = maxi(0, run.gold + n)
	if n > 0: run.stats["gold_earned"] += n

# ================================================================ 任务卡（14 §3）
static func room_def(run: RunState) -> Dictionary:
	return ROOMS.get(run.room().get("type", ""), {})

## 这个房间的敌人名单（登场顺序）；渐进解锁（34）：还没出现在梦里的元素的敌人先不来，筛空了不筛
static func room_enemies(run: RunState) -> Array:
	return Progression.keep(room_def(run).get("enemies", ["crawler"]), func(k): return Progression.kind_ok(run, k))

## 这个房间精英的词缀池（同上）
static func room_affixes(run: RunState) -> Array:
	return Progression.keep(room_def(run).get("elite_affixes", []), func(a): return Progression.affix_ok(run, a))

static func mod_def(id: String) -> Dictionary:
	return MODS["room"].get(id, {})

## 这个节点的两张卡（14 §3.5 draw_cards）
static func draw_cards(run: RunState) -> Array:
	var ri := run.room_index
	var ni := run.node_index
	var r := RunSeed.rng(run.seed_value, "cards/%d/%d" % [ri, ni])
	var nightmare := node_type(run) == "battle_nm"
	var scripted := _script_cards(run)
	if scripted.size(): return scripted
	var single := run.first_run and ri == 0 and ni == 0 and bool(LAYOUT.get("tutorial_single_card", true))
	var cards := []
	var prev_goal := ""
	for h in run.rooms[ri].get("history", []): prev_goal = h
	var goal_a := ""
	for slot in (1 if single else 2):
		var nm := nightmare and slot == 1
		var pool := _pool(run, cards, nm)
		if pool.is_empty():
			# 模板不够（14 §3.5 兜底 ①）：放开"本局用过"，记一笔，测试里统计（M3 铺地图后应该归零）
			run.stats["map_repeats"] = int(run.stats.get("map_repeats", 0)) + 1
			pool = _pool(run, cards, nm, true)
		if pool.is_empty(): pool = _pool(run, cards, nm, true, false)     # 渐进解锁（34）把池子筛空了：不筛
		if pool.is_empty(): break
		var ws := pool.map(func(id): return float(TEMPLATES[id].get("weight", 1)) * (3.0 if TEMPLATES[id]["room_type"] == run.room()["type"] else 1.0) * recent_map_weight(run, id))
		var tid: String = pool[RunSeed.pick_weighted(r, ws)]
		var goals: Array = TEMPLATES[tid].get("goals", [])
		var played := _played_goals(run, tid)
		var gw := goals.map(func(g): return 0.0 if (slot == 1 and g["type"] == goal_a and goals.size() > 1) else (0.3 if g["type"] == prev_goal else 1.0) * recent_goal_weight(run, tid, g["type"]))
		# 兜底 ① 放开了"本局用过"（14 §3.5）：同一张图不配本局已经打过的目标（做不到时才允许）
		if played.size() and goals.size() > 1:
			var gw2 := []
			for i in goals.size(): gw2.append(0.0 if played.has(goals[i]["type"]) else float(gw[i]))
			if gw2.any(func(x): return x > 0.0): gw = gw2
		var gi := RunSeed.pick_weighted(r, gw)
		var goal: Dictionary = goals[maxi(0, gi)]
		if slot == 0: goal_a = goal["type"]
		run.used_maps.append(tid)
		_note_seen(run, tid, "")
		cards.append(build_card(run, tid, goal, slot, nm))
	return cards

## 第一局写死的任务卡（36）：first_run.json 的 cards[节点序号]；没写 = []（照常随机）
static func _script_cards(run: RunState) -> Array:
	var list: Array = script_room(run).get("cards", {}).get(str(run.node_index), [])
	var cards := []
	for e in list:
		var tid := str(e.get("map", ""))
		if not TEMPLATES.has(tid): continue
		var goals: Array = TEMPLATES[tid].get("goals", [])
		if goals.is_empty(): continue
		run.used_maps.append(tid)
		_note_seen(run, tid, "")
		cards.append(build_card(run, tid, goals[clampi(int(e.get("goal", 0)), 0, goals.size() - 1)], cards.size(), bool(e.get("nightmare", false))))
	return cards

# ================================================================ 最近见过的地图（14 §3.5、15 §10.5，D108）
## 这个房间里见过的地图记在 rooms[i].seen：{地图 id: 打了的目标类型（没选 = ""）}；
## 一局结束后 note_recent 把它并进局外记录 recent = {maps: {房子: [最近一次到访的 seen, 再往前一次……]}, events: [[上一局的事件], …]}，
## 出发时 Meta 把 recent 放进 meta_info.recent；没有（测试、bot、老存档）= 不降权，抽法和以前完全一样
static func _note_seen(run: RunState, tid: String, goal: String) -> void:
	if tid == "" or run.room_index < 0 or run.room_index >= run.rooms.size(): return
	var seen: Dictionary = run.rooms[run.room_index].get("seen", {})
	if goal != "" or not seen.has(tid): seen[tid] = goal
	run.rooms[run.room_index]["seen"] = seen

## 本局（任何房间）在这张图上已经打过的目标类型
static func _played_goals(run: RunState, tid: String) -> Array:
	var out := []
	for rm in run.rooms:
		var g := str(rm.get("seen", {}).get(tid, ""))
		if g != "": out.append(g)
	return out

static func _vcfg(key: String, i: int) -> float:
	var row: Array = VARIETY.get(key, [])
	return float(row[i]) if i < row.size() else 1.0

static func _recent_visits(run: RunState) -> Array:
	var t: String = run.room().get("type", "") if run.room_index >= 0 else ""
	return run.meta_info.get("recent", {}).get("maps", {}).get(t, [])

## 地图权重系数：这个房子最近几次到访打过 / 见过这张图（variety.json map_played / map_shown，按到访先后取，几次都有就相乘）
static func recent_map_weight(run: RunState, tid: String) -> float:
	var w := 1.0
	var visits := _recent_visits(run)
	for i in visits.size():
		var v: Dictionary = visits[i]
		if not v.has(tid): continue
		w *= _vcfg("map_played", i) if str(v[tid]) != "" else _vcfg("map_shown", i)
	return w

## 目标权重系数：这张图最近几次到访打的就是这个目标（goal_played）
static func recent_goal_weight(run: RunState, tid: String, goal: String) -> float:
	var w := 1.0
	var visits := _recent_visits(run)
	for i in visits.size():
		if str(visits[i].get(tid, "")) == goal: w *= _vcfg("goal_played", i)
	return w

## 一局结束（打完、梦碎、放弃）：把这一局每个房间见过的地图、遇到的事件并进局外记录，返回新的记录（不改传进来的）
static func note_recent(recent: Dictionary, run: RunState) -> Dictionary:
	var out := recent.duplicate(true)
	var maps: Dictionary = out.get("maps", {})
	var keep := int(VARIETY.get("visits_remembered", 3))
	for rm in run.rooms:
		var seen: Dictionary = rm.get("seen", {})
		if seen.is_empty(): continue
		var t := str(rm.get("type", ""))
		var list: Array = maps.get(t, [])
		list.push_front(seen.duplicate())
		maps[t] = list.slice(0, keep)
	out["maps"] = maps
	var evs: Array = out.get("events", [])
	evs.push_front(run.events_seen.duplicate())
	out["events"] = evs.slice(0, int(VARIETY.get("runs_remembered", 2)))
	return out

static func _pool(run: RunState, cards: Array, nightmare: bool, allow_used := false, gate := true) -> Array:
	var ri := run.room_index
	var rt: String = run.room()["type"]
	var taken := cards.map(func(c): return c["map"])
	var out := []
	for id in TEMPLATES:
		var m: Dictionary = TEMPLATES[id]
		if m.get("kind", "battle") != "battle" or m.has("script"): continue     # 写死流程的地图（36）不进随机池
		if m["room_type"] != rt and (m["room_type"] != "any" or rt == Glitch.ROOM): continue     # 故障房只用自己的测试关卡
		var tiers: Array = m.get("tiers", [1, 4])
		if ri + 1 < int(tiers[0]) or ri + 1 > int(tiers[1]): continue
		if taken.has(id) or (not allow_used and run.used_maps.has(id)): continue
		if nightmare and not m.get("nightmare_ok", false): continue
		out.append(id)
	out.sort()
	if gate: out = out.filter(func(id): return Progression.map_ok(run, TEMPLATES[id]))     # 渐进解锁（34）：用到还没开放的机制的地图先不用
	# 账号第一局的房间 1：只用带水洼或雾的模板（D69），没有就不限
	if run.first_run and ri == 0:
		var wet := out.filter(func(id): return _has_any(TEMPLATES[id], ["~", "%"]))
		if wet.size(): return wet
	return out

static func _has_any(m: Dictionary, chars: Array) -> bool:
	for row in m["map"]:
		for ch in chars:
			if ch in str(row): return true
	return false

## 生成一张卡：敌人和增援（14 §2.5）、房间修正生成的地形（§2.4.1）、附加目标（§3.3）、奖励
static func build_card(run: RunState, tid: String, goal: Dictionary, slot: int, nightmare: bool) -> Dictionary:
	var ri := run.room_index
	var ni := run.node_index
	var m: Dictionary = TEMPLATES[tid]
	var rm := run.room()
	var mod := mod_def(rm.get("mod", ""))
	var key := "%d/%d/%s" % [ri, ni, "AB"[slot]]
	var card := {"slot": slot, "map": tid, "title": m.get("title", tid), "goal": goal.duplicate(true), "nightmare": nightmare,
		"boss": false, "room_type": rm["type"], "mods_applied": [], "ops": [], "bonus": [], "start_ground": {}}
	if goal.get("type", "") == "destroy":     # 越往后要拆的越多（difficulty.json destroy_need_add），不超过地图上的目标物数
		card["goal"]["need"] = mini(int(goal.get("need", 1)) + _per_room("destroy_need_add", ri), m.get("objects", []).size())
	if rm.get("mod", "") != "": card["mods_applied"].append("room:" + rm["mod"])
	_diff_ops(card, ri, run)
	for op in mod.get("ops", []): card["ops"].append(["room:" + rm["mod"], op])
	var nm_mod := ""
	if nightmare:
		var r_nm := RunSeed.rng(run.seed_value, "nightmare/" + key)
		var nms: Array = MODS["nightmare"].keys().filter(func(k): return MODS["nightmare"][k].get("ready", false) \
			and (k != "nm_eyes" or m.get("nightmare_spawns", []).size() > 0) and Progression.mod_ok(run, MODS["nightmare"][k]))
		nms.sort()
		nm_mod = nms[r_nm.randi_range(0, nms.size() - 1)] if nms.size() else ""
		card["nm_mod"] = nm_mod
		if nm_mod != "": card["mods_applied"].append("nightmare:" + nm_mod)
		var nmf := str(MODS["nightmare"].get(nm_mod, {}).get("formation", ""))
		if nmf != "": card["formation"] = nmf
	_gen_enemies(run, card, m, key, nm_mod)
	card["start_ground"] = _gen_ground(run, m, mod, "battle_mods/" + key, card)
	_gen_bonus(run, card, m, key)
	_map_hazards(card, m)
	apply_mods(run, card, m, run.mods_next, "event_mods/" + key)
	var gold := int(ECON.get("gold_nightmare", 30)) if nightmare else int(ECON.get("gold_battle", 15))
	if not nightmare:
		gold += int(mod.get("gold_base_add", 0))
		if rm.get("bias", "") == "gold": gold += int(ECON.get("bias_gold_add", 5))
	card["base_gold"] = asc_gold(run, maxi(0, gold))
	card["relic"] = nightmare
	return card

## 地图自带的灾害（22 §2：屋顶烟囱的火星、门外的路的车道）：格式同事件的 hazard 修正 {id, n, from, every}，卡面上照样列出来
static func _map_hazards(card: Dictionary, m: Dictionary) -> void:
	if m.get("hazards", []).is_empty(): return
	var hz: Array = card.get("hazards", [])
	for h in m["hazards"]:
		var d: Dictionary = h.duplicate(true)
		d["src"] = str(m.get("title", ""))
		hz.append(d)
	card["hazards"] = hz

## 敌人：scaling auto 按房间序号生成，fixed（Demo 地图）用模板里写死的
static func _gen_enemies(run: RunState, card: Dictionary, m: Dictionary, key: String, nm_mod: String) -> void:
	var ri := run.room_index
	var goal: String = card["goal"]["type"]
	var big: bool = m["map"].size() * str(m["map"][0]).length() > 64
	var spawn_max := _per_room_row(DIFF.get("spawn_max", 2), ri) + int(mod_def(run.room().get("mod", "")).get("spawn_max_add", 0))
	card["spawn_max"] = spawn_max
	if m.get("scaling", "fixed") != "auto":
		card["enemies"] = m.get("enemies", []).duplicate(true)
		card["waves"] = m.get("waves", {}).duplicate(true)
		if m.has("target_count"): card["target_count"] = m["target_count"].duplicate(true)
		if m.has("script"):
			# 第一局写死的地图（36）：敌人是写死的，血量照样吃这个房间的 enemy_hp_add（增援也算）
			for w in card["waves"]: card["waves"][w] = card["waves"][w].map(func(k): return k if k is Dictionary else {"kind": str(k)})
			_room_hp(card["enemies"], card["waves"], ri, Ascension.of(run, "enemy_hp_add"))
		return
	var r := RunSeed.rng(run.seed_value, "enemies/" + key)
	var pool: Array = room_enemies(run).slice(0, int(DIFF["enemy_pool_size"][ri]))
	var late: Array = ROOM_DATA.get("intro_late", [])
	var start_pool := pool.filter(func(k): return not (ri == 0 and late.has(k)))
	if start_pool.is_empty(): start_pool = ["crawler"]
	var n := int(DIFF["start_enemies"][ri]) + (1 if big else 0)
	var slots: Array = m.get("enemy_slots", [])
	var enemies := []
	var cap := {}
	for i in mini(n, slots.size()):
		enemies.append({"kind": _pick_kind(r, start_pool, cap), "pos": slots[i]["pos"]})
	if goal == "assassinate" and m.has("runner"):
		# 逃跑者（14 §3.2.2）：本房间第一种敌人，精英血量，不攻击、往出口跑
		enemies.append({"kind": pool[0], "pos": m["runner"], "flee": true, "elite": true, "hp_add": _per_room("runner_hp_add", ri, 2)})   # 逃跑者：精英 +2 再按房间加（15 §11：一回合就被打死太容易）
	var waves := {}
	if goal == "sweep":
		var counts: Array = DIFF["sweep_waves"][ri]
		for w in counts.size():
			var list := []
			for j in int(counts[w]) + Ascension.of(run, "target_add"): list.append({"kind": _pick_kind(r, pool, cap)})
			waves[str(w + 1)] = list
	else:
		var last := int(DIFF["wave_last_round"][ri]) + int(MODS["nightmare"].get(nm_mod, {}).get("wave_add", 0))
		for w in range(1, last + 1):
			var list := []
			for j in spawn_max + 1: list.append({"kind": _pick_kind(r, pool, cap)})
			waves[str(w)] = list
		var tc := {}
		var row: Array = DIFF["target_count"][ri]
		for w in range(1, last + 1):
			var v := int(row[mini(w, row.size()) - 1]) + (1 if big else 0)
			if card["nightmare"] and w >= 2: v += int(DIFF.get("nightmare_target_add", 1))
			tc[str(w)] = v + Ascension.of(run, "target_add")
		card["target_count"] = tc
	# 精英：第 1 只放第 1 波，第 2 只放开局，第 3 只放第 2 波（14 §2.5）
	var battle_no := layout_nodes(run).slice(0, run.node_index).filter(func(t): return str(t).begins_with("battle")).size()
	var elites := int(DIFF["nightmare_elites"][ri]) if card["nightmare"] else int(DIFF["elites"][ri][mini(battle_no, 2)])
	elites += int(mod_def(run.room().get("mod", "")).get("elite_add", 0))
	for e in elites:
		match e % 3:
			0:
				if waves.has("1") and waves["1"].size(): waves["1"][0]["elite"] = true
				elif enemies.size(): enemies[0]["elite"] = true
			1:
				if enemies.size(): enemies[mini(1, enemies.size() - 1)]["elite"] = true
			2:
				if waves.has("2") and waves["2"].size(): waves["2"][0]["elite"] = true
	_extra_elites(enemies, waves, Ascension.of(run, "elites_add"))
	_give_affixes(run, enemies, waves, "affix/" + key)
	_room_hp(enemies, waves, ri, Ascension.of(run, "enemy_hp_add"))
	var hp_add := int(MODS["nightmare"].get(nm_mod, {}).get("hp_add", 0))
	if hp_add > 0:
		for e in enemies:
			if not e.get("elite", false): e["hp_add"] = int(e.get("hp_add", 0)) + hp_add
		for w in waves:
			for e in waves[w]:
				if not e.get("elite", false): e["hp_add"] = int(e.get("hp_add", 0)) + hp_add
	if MODS["nightmare"].get(nm_mod, {}).get("extra_spawns", false):
		card["extra_spawns"] = m.get("nightmare_spawns", []).slice(0, 1)
	card["enemies"] = enemies
	card["waves"] = waves

## 长夜 1（32）：再多 n 只精英，一定是还不是精英的敌人（按增援波次的顺序，再到开局），不和上面的固定位置重叠
static func _extra_elites(enemies: Array, waves: Dictionary, n: int) -> void:
	if n <= 0: return
	var order := []
	var wk := waves.keys()
	wk.sort_custom(func(a, b): return int(a) < int(b))
	for w in wk: order.append_array(waves[w])
	order.append_array(enemies)
	for e in order:
		if n <= 0: return
		if e is Dictionary and not e.get("elite", false) and not e.get("flee", false) and not e.get("boss", false):
			e["elite"] = true
			n -= 1

## 难度表里按房间写的数（下标 = 第几个房间 − 1，写短了取最后一个）；没写 = default
static func _per_room(key: String, ri: int, default := 0) -> int:
	var row = DIFF.get(key, null)
	if row is Array and row.size(): return int(row[mini(ri, row.size() - 1)])
	return default

## 越往后的房间小怪越肉（difficulty.json enemy_hp_add，难度第二轮）：开局和增援里的普通敌人（逃跑者自己有 runner_hp_add）
static func _room_hp(enemies: Array, waves: Dictionary, ri: int, extra := 0) -> void:
	var add := _per_room("enemy_hp_add", ri) + extra
	if add <= 0: return
	var all := enemies.duplicate()
	for w in waves: all.append_array(waves[w])
	for e in all:
		if e is Dictionary and not e.get("flee", false) and not e.get("boss", false): e["hp_add"] = int(e.get("hp_add", 0)) + add

## 难度表的 params（按房间写的规则参数，比如敌人 AI 的致死上限）变成卡上的 set_param，开打时和房间修正一起生效
## 长夜（32）的 params 加在按房间的值上；表里没有的键从规则默认值（Rules.DB params）往上加
static func _diff_ops(card: Dictionary, ri: int, run: RunState = null) -> void:
	var ps: Dictionary = DIFF.get("params", {})
	var lv := run.ascension if run != null else 0
	var keys := ps.keys().filter(func(k): return not str(k).begins_with("_")).map(func(k): return str(k))
	for k in Ascension.param_keys(lv):
		if not keys.has(k): keys.append(k)
	keys.sort()
	var sr := script_room(run, ri) if run != null else {}
	for k in keys:
		var base := _per_room_row(ps[k], ri) if ps.has(k) else int(Rules.DB.get("params", {}).get(k, 0))
		if sr.has(k): base = int(sr[k])     # 账号第一局的写死房间可以单独给（first_run.json rooms[i].enemy_hp_pct：教学房间不翻倍）
		card["ops"].append(["difficulty", {"op": "set_param", "key": k, "value": base + Ascension.param(lv, k)}])

## 长夜 10：战斗得到的金币按百分比打折（向下取到 5 的倍数，至少 5）
static func asc_gold(run: RunState, g: int) -> int:
	var pct := Ascension.of(run, "gold_pct")
	if pct == 0 or g <= 0: return g
	return maxi(5, int(g * (100 + pct) / 100.0) / 5 * 5)

static func _per_room_row(row, ri: int) -> int:
	if row is Array and row.size(): return int(row[mini(ri, row.size() - 1)])
	return int(row)

## 精英词缀（15 §6）：给开局和增援里的精英（逃跑者除外）从房间的 elite_affixes 里抽一个
static func _give_affixes(run: RunState, enemies: Array, waves: Dictionary, key: String) -> void:
	var pool := room_affixes(run)
	if pool.is_empty(): return
	var r := RunSeed.rng(run.seed_value, key)
	var all := enemies.duplicate()
	var wk := waves.keys()
	wk.sort()
	for w in wk: all.append_array(waves[w])
	for e in all:
		if e is Dictionary and e.get("elite", false) and not e.get("flee", false) and not e.has("affix"):
			e["affix"] = str(pool[r.randi_range(0, pool.size() - 1)])

## 从池子里抽一种敌人；enemy_ai.json 写了 max 的（光环敌人）一场里超过上限就换成池子里第一种没有上限的（15 §4）
static func _pick_kind(r: RandomNumberGenerator, pool: Array, cap: Dictionary) -> String:
	var k: String = pool[r.randi_range(0, pool.size() - 1)]
	var mx := int(EnemyAI.DB.get("units", {}).get(k, {}).get("max", 0))
	if mx > 0:
		if int(cap.get(k, 0)) >= mx:
			for alt in pool:
				if int(EnemyAI.DB.get("units", {}).get(alt, {}).get("max", 0)) == 0: return alt
		cap[k] = int(cap.get(k, 0)) + 1
	return k

## 开局生成地形（14 §2.4.1）：候选 = 空地，不是部署格、出生点、守护物、开局敌人的位置；危险地形离部署格至少 2 格
static func _gen_ground(run: RunState, m: Dictionary, mod: Dictionary, key: String, card: Dictionary) -> Dictionary:
	var out := {}
	var spec: Dictionary = mod.get("start_ground", {})
	if spec.is_empty(): return out
	var gname: String = spec["ground"]
	var rows: Array = m["map"]
	var deploy := []
	var taken := {}
	for e in card.get("enemies", []): taken["%d,%d" % [int(e["pos"][0]), int(e["pos"][1])]] = true
	for p in card.get("extra_spawns", []): taken["%d,%d" % [int(p[0]), int(p[1])]] = true
	for p in _object_cells(card, m): taken[p] = true
	for y in rows.size():
		for x in str(rows[y]).length():
			if str(rows[y])[x] == "P": deploy.append(Vector2i(x, y))
	var cand := []
	for y in rows.size():
		for x in str(rows[y]).length():
			if str(rows[y])[x] != "." or taken.has("%d,%d" % [x, y]): continue
			if DANGER.has(gname) and deploy.any(func(d): return maxi(absi(d.x - x), absi(d.y - y)) < 2): continue
			cand.append("%d,%d" % [x, y])
	var r := RunSeed.rng(run.seed_value, key)
	for i in mini(int(spec.get("n", 1)), cand.size()):
		var j := r.randi_range(0, cand.size() - 1)
		out[cand[j]] = gname
		cand.remove_at(j)
	return out

## 附加目标：房间 1~2 每张 1 个，房间 3~4 每张 2 个；图标按房间的分配表
static func _gen_bonus(run: RunState, card: Dictionary, m: Dictionary, key: String) -> void:
	var ri := run.room_index
	var r := RunSeed.rng(run.seed_value, "bonus_pick/" + key)
	var n := int(DIFF["bonus_count"][ri])
	var goal: String = card["goal"]["type"]
	var explosive: bool = _has_any(m, ["=", "n"]) or card["start_ground"].values().any(func(g): return g in ["毒池", "毒雾"])
	var fire: bool = run.team.has("fire01") or room_def(run).get("element", "") == "火"
	var ids := BONUS.keys()
	ids.sort()
	ids = ids.filter(func(id):
		for need in BONUS[id].get("needs", []):
			match need:
				"waves": if card["waves"].is_empty(): return false
				"fast_goal": if not goal in ["sweep", "terraform", "destroy"]: return false
				"explosive": if not explosive: return false
				"fire": if not fire: return false
		return true)
	var icons: Array = run.room().get("icon_plan", {}).get("%d/%d" % [run.node_index, int(card["slot"])], ["gold", "gold"])
	var picked := []
	for k in n:
		var left := ids.filter(func(id): return not picked.has(id) and not picked.any(func(p): return BONUS[p].get("excl", []).has(id)))
		if left.is_empty(): break
		var id: String = left[r.randi_range(0, left.size() - 1)]
		picked.append(id)
		var nv := int(BONUS[id]["n"][0 if ri < 2 else 1])
		card["bonus"].append({"id": id, "n": nv, "icon": icons[mini(k, icons.size() - 1)]})

# ================================================================ 事件给的战斗修正（14 §4.2）
## 把事件修正（RunState.mods_next / mods_boss / chains）作用到一张卡上。生成卡时调用，卡面上已经算进去了
static func apply_mods(run: RunState, card: Dictionary, m: Dictionary, mods: Array, key: String) -> void:
	if mods.is_empty(): return
	var r := RunSeed.rng(run.seed_value, key)
	var notes: Array = card.get("event_mods", [])
	for md in mods:
		match md["op"]:
			"enemy_add":
				_mod_enemy_add(run, card, m, md, r)
			"enemy_status":
				var es: Dictionary = card.get("enemy_status", {})
				es[md["status"]] = int(es.get(md["status"], 0)) + int(md.get("n", 1))
				card["enemy_status"] = es
			"ground_add":
				_mod_ground_add(card, m, md, r)
			"ground_convert":
				_mod_ground_convert(card, m, md, r)
			"track_loop":
				_mod_track_loop(card, m)
			"hero_status", "hero_hp":
				var hm: Array = card.get("hero_mods", [])
				hm.append(md.duplicate(true))
				card["hero_mods"] = hm
			"param":
				card["ops"].append(["event", {"op": "add_param", "key": md["key"], "value": int(md.get("add", 0))}])
			"hazard":
				var hz: Array = card.get("hazards", [])
				hz.append({"id": str(md["id"]), "n": int(md.get("n", 1)), "from": int(md.get("from", 1)), "every": int(md.get("every", 1))})
				card["hazards"] = hz
			"no_bonus":
				card["bonus"] = []
			"bonus_mult":
				card["bonus_mult"] = int(card.get("bonus_mult", 1)) * int(md.get("v", 2))
			"formation":
				card["formation"] = str(md.get("v", "line"))
			"boss_boost":
				for e in card["enemies"]:
					if e.get("boss", false): e["hp"] = maxi(1, int(e.get("hp", 5)) + int(md.get("hp", 1)))
			"boss_guest":
				_mod_boss_guest(run, card, m, md)
			var x:
				push_warning("未知的战斗修正：%s" % x)
		notes.append("%s：%s" % [md.get("src", "事件"), RunEvents.mod_text(md)])
	card["event_mods"] = notes

static func _deploy(m: Dictionary) -> Array:
	var out := []
	for y in m["map"].size():
		var row := str(m["map"][y])
		for x in row.length():
			if row[x] == "P": out.append(Vector2i(x, y))
	return out

static func _dist(c: Vector2i, cells: Array) -> int:
	var d := 99
	for p in cells: d = mini(d, maxi(absi(p.x - c.x), absi(p.y - c.y)))
	return d

## 这张卡的开局站位（28）：事件 / 噩梦修正写在卡上的优先，其次地图模板，默认列阵
static func formation_of(card: Dictionary) -> String:
	var f := str(card.get("formation", ""))
	if f == "": f = str(TEMPLATES.get(card.get("map", ""), {}).get("formation", "line"))
	return f

## 敌人一侧 = 地图上离部署区远的那一半；中间布阵（被包围）的图 = 离部署区 3 格以外
static func _enemy_half(m: Dictionary, deploy: Array, c: Vector2i) -> bool:
	if str(m.get("formation", "")) == "center": return _dist(c, deploy) >= 3
	var h: int = m["map"].size()
	var avg := 0.0
	for p in deploy: avg += p.y
	avg = avg / maxf(1.0, deploy.size())
	return c.y < h / 2.0 if avg >= h / 2.0 else c.y >= h / 2.0

## 敌方半场、离我方出生格 3 格以外、没人占的空地（"."）里随机挑一格 [x, y]；没有 = null
static func _free_enemy_cell(r: RandomNumberGenerator, m: Dictionary, taken: Dictionary):
	var deploy := _deploy(m)
	var cand := []
	for y in m["map"].size():
		for x in str(m["map"][y]).length():
			var c := Vector2i(x, y)
			if taken.has("%d,%d" % [x, y]) or str(m["map"][y])[x] != ".": continue
			if _enemy_half(m, deploy, c) and _dist(c, deploy) >= 3: cand.append(c)
	var got := _pick_cells(r, cand, 1)
	return null if got.is_empty() else [got[0].x, got[0].y]

static func _taken(card: Dictionary, m := {}) -> Dictionary:
	var out := {}
	for e in card.get("enemies", []): out["%d,%d" % [int(e["pos"][0]), int(e["pos"][1])]] = true
	for p in _object_cells(card, m): out[p] = true
	return out

## 这张卡上目标物占的格子（摧毁目标）
static func _object_cells(card: Dictionary, m: Dictionary) -> Array:
	if card.get("goal", {}).get("type", "") != "destroy": return []
	var out := []
	for o in m.get("objects", []): out.append("%d,%d" % [int(o["pos"][0]), int(o["pos"][1])])
	return out

## 一格现在是什么地面（地图字符 + 已经生成的开局地形）
static func _ground_at(card: Dictionary, m: Dictionary, c: Vector2i) -> String:
	var k := "%d,%d" % [c.x, c.y]
	if card["start_ground"].has(k): return str(card["start_ground"][k])
	return str(Levels.legend.get("ground", {}).get(str(m["map"][c.y])[c.x], ""))

static func _is_floor(card: Dictionary, m: Dictionary, c: Vector2i) -> bool:
	var ch := str(m["map"][c.y])[c.x]
	if ch == "." or (ch == "G" and card["goal"]["type"] != "guard"): return _ground_at(card, m, c) == ""
	return card["start_ground"].get("%d,%d" % [c.x, c.y], "x") == ""      # 地面被事件清掉了

static func _danger(g: String) -> bool:
	return Rules.TPROPS.get(g, {}).has("danger")

## where 过滤：empty（任何空地）/ enemy_half / near_deploy（离部署格 1~2 格）。危险地形离部署格至少 2 格（§2.4.1）
static func _where_ok(m: Dictionary, deploy: Array, c: Vector2i, where: String, danger: bool) -> bool:
	var d := _dist(c, deploy)
	if d == 0: return false
	if danger and d < 2: return false
	match where:
		"enemy_half": return _enemy_half(m, deploy, c)
		"near_deploy": return d <= 2
	return true

static func _pick_cells(r: RandomNumberGenerator, cand: Array, n: int) -> Array:
	cand.sort()
	var out := []
	for i in mini(n, cand.size()):
		var j := r.randi_range(0, cand.size() - 1)
		out.append(cand[j])
		cand.remove_at(j)
	return out

static func _mod_ground_add(card: Dictionary, m: Dictionary, md: Dictionary, r: RandomNumberGenerator) -> void:
	var g: String = md["ground"]
	var deploy := _deploy(m)
	var taken := _taken(card, m)
	var where: String = md.get("where", "empty")
	var cand := []
	if where == "spawns":
		for y in m["map"].size():
			var row := str(m["map"][y])
			for x in row.length():
				if row[x] == "S": cand.append(Vector2i(x, y))
		for p in card.get("extra_spawns", []): cand.append(Vector2i(int(p[0]), int(p[1])))
	else:
		for y in m["map"].size():
			for x in str(m["map"][y]).length():
				var c := Vector2i(x, y)
				if taken.has("%d,%d" % [x, y]) or not _is_floor(card, m, c): continue
				if _where_ok(m, deploy, c, where, _danger(g)): cand.append(c)
	var n := int(md.get("n", cand.size()))
	for c in _pick_cells(r, cand, n): card["start_ground"]["%d,%d" % [c.x, c.y]] = g

## 轨道玩具套装（20 §4.5）：地图中间一圈 4×4 的玩具轨道，顺时针；只铺在空地上（部署格、障碍、别的地形跳过）
static func _mod_track_loop(card: Dictionary, m: Dictionary) -> void:
	var h: int = m["map"].size()
	var w: int = str(m["map"][0]).length()
	var x0 := w / 2 - 2
	var y0 := h / 2 - 2
	for i in 4:
		for j in 4:
			if i != 0 and i != 3 and j != 0 and j != 3: continue
			var c := Vector2i(x0 + i, y0 + j)
			var g := "玩具轨道→"
			if j == 0 and i < 3: g = "玩具轨道→"
			elif i == 3 and j < 3: g = "玩具轨道↓"
			elif j == 3 and i > 0: g = "玩具轨道←"
			else: g = "玩具轨道↑"
			if c.y < h and c.x < str(m["map"][c.y]).length() and _is_floor(card, m, c):
				card["start_ground"]["%d,%d" % [c.x, c.y]] = g

## from 里可以写 "[可燃]"（带 flammable 的地形）；to 为空 = 变回空地；n 不写 = 全部
static func _mod_ground_convert(card: Dictionary, m: Dictionary, md: Dictionary, r: RandomNumberGenerator) -> void:
	var from: Array = md.get("from", [])
	var to: String = md.get("to", "")
	var deploy := _deploy(m)
	var cand := []
	for y in m["map"].size():
		for x in str(m["map"][y]).length():
			var c := Vector2i(x, y)
			var g := _ground_at(card, m, c)
			if g == "": continue
			var hit: bool = from.has(g) or (from.has("[可燃]") and Rules.TPROPS.get(g, {}).has("flammable"))
			if hit and _where_ok(m, deploy, c, md.get("where", "empty"), _danger(to)): cand.append(c)
	var n := int(md.get("n", cand.size()))
	for c in _pick_cells(r, cand, n): card["start_ground"]["%d,%d" % [c.x, c.y]] = to

## 多一只敌人：开局放在没用到的敌人位，没有就放敌人一侧的空地；第 1 波就加进增援（场上上限也 +1）
static func _mod_enemy_add(run: RunState, card: Dictionary, m: Dictionary, md: Dictionary, r: RandomNumberGenerator) -> void:
	var kind: String = md.get("kind", "crawler")
	if kind == "$room":
		var pool: Array = room_enemies(run).slice(0, int(DIFF["enemy_pool_size"][clampi(run.room_index, 0, 3)]))
		kind = pool[r.randi_range(0, pool.size() - 1)]
	var e := {"kind": kind}
	if md.get("elite", false):
		e["elite"] = true
		var ap := room_affixes(run)
		if ap.size(): e["affix"] = str(ap[r.randi_range(0, ap.size() - 1)])
	if md.get("when", "start") == "wave1":
		var waves: Dictionary = card.get("waves", {})
		var w: Array = waves.get("1", [])
		w.append(e)
		waves["1"] = w
		card["waves"] = waves
		if card.has("target_count"): card["target_count"]["1"] = int(card["target_count"].get("1", 0)) + 1
		return
	var taken := _taken(card, m)
	var pos = null
	for sl in m.get("enemy_slots", []):
		if not taken.has("%d,%d" % [int(sl["pos"][0]), int(sl["pos"][1])]):
			pos = [int(sl["pos"][0]), int(sl["pos"][1])]
			break
	if pos == null:
		var deploy := _deploy(m)
		var cand := []
		for y in m["map"].size():
			for x in str(m["map"][y]).length():
				var c := Vector2i(x, y)
				if taken.has("%d,%d" % [x, y]) or str(m["map"][y])[x] != ".": continue
				if _enemy_half(m, deploy, c) and _dist(c, deploy) >= 3: cand.append(c)
		var got := _pick_cells(r, cand, 1)
		if got.is_empty(): return
		pos = [got[0].x, got[0].y]
	e["pos"] = pos
	card["enemies"].append(e)

## 这个房间的首领血量加成：Boss 自己的加成 + 每个房间的成长 + 长夜（串门的首领也这么算）
static func boss_hp(run: RunState, b: Dictionary) -> int:
	var ri := run.room_index
	var hp := int(b.get("hp", 5)) + int(DIFF.get("boss_hp_per_room", 1)) * ri + Ascension.of(run, "boss_hp_add")
	if ri + 1 >= rooms_per_run(): hp += Ascension.of(run, "final_boss_hp_add")      # 长夜 12：最后一站的首领
	return hp

static func boss_elite(run: RunState) -> bool:
	return run.room_index + 1 >= int(DIFF.get("boss_elite_from_room", 3)) or Ascension.of(run, "boss_elite") > 0

## Boss 节点的卡（选门时就定了 Boss，14 §2.1）。临时首领 = 房间敌人的首领版（R6 §4）
static func boss_card(run: RunState) -> Dictionary:
	var ri := run.room_index
	var rd := room_def(run)
	var b: Dictionary = boss_def(run)
	var tid: String = b.get("map", "")
	if not TEMPLATES.has(tid):
		for id in TEMPLATES:
			if TEMPLATES[id].get("kind", "") == "boss": tid = id; break
	var m: Dictionary = TEMPLATES[tid]
	var r := RunSeed.rng(run.seed_value, "enemies/%d/boss" % ri)
	var pool: Array = room_enemies(run).slice(0, int(DIFF["enemy_pool_size"][ri]))
	var bp: Array = m.get("boss_pos", [3, 1])
	var hp := boss_hp(run, b) + int(script_room(run).get("boss_hp_add", 0))     # 第一局写死的首领加血（36）
	var elite := boss_elite(run)
	var enemies := [{"kind": b.get("kind", "crawler"), "pos": bp, "boss": true, "hp": hp, "name": b.get("name", "首领"), "elite": elite}]
	if b.get("flee", false): enemies[0]["flee"] = true      # Boss 本身是逃跑者（阁楼鼠王，19 §2）
	var partners: Array = b.get("partners", [])
	for i in partners.size():      # 同时上场的另一只 Boss（盐罐和胡椒罐，19 §2）：放在地图的 boss_pos2
		var p2: Array = m.get("boss_pos%d" % (i + 2), [bp[0] + 2 * (i + 1), bp[1]])
		enemies.append({"kind": str(partners[i]), "pos": p2, "boss": true, "hp": hp, "elite": elite})
	for a in m.get("boss_adds", []): enemies.append({"kind": str(a["kind"]), "pos": a["pos"]})   # Boss 图自带的小怪（稻草人的乌鸦）
	var slots: Array = m.get("enemy_slots", [])
	var cap := {}
	var sr := script_room(run)      # 第一局写死的首领战小怪（36）
	var s_adds: Array = sr.get("boss_adds", [])
	var s_waves: Dictionary = sr.get("boss_waves", {})
	var n_adds := s_adds.size() if s_adds.size() else int(DIFF["boss_start_adds"][ri]) + Ascension.of(run, "boss_adds_add")
	for i in mini(n_adds, slots.size()):
		enemies.append({"kind": str(s_adds[i]) if s_adds.size() else _pick_kind(r, pool, cap), "pos": slots[i]["pos"]})
	for i in range(slots.size(), n_adds):
		# 小怪比地图的敌人位多（每关多几只、长夜加小怪）：放在敌方半场离我方 3 格以外的空地
		var fc = _free_enemy_cell(r, m, _taken({"enemies": enemies}))
		if fc == null: break
		enemies.append({"kind": str(s_adds[i]) if i < s_adds.size() else _pick_kind(r, pool, cap), "pos": fc})
	var waves := {}
	var tc := {}
	var row: Array = DIFF["boss_target_count"][ri]
	for w in range(1, 5):
		var list := []
		if s_waves.size():
			for k in s_waves.get(str(w), []): list.append({"kind": str(k)})
		else:
			for j in _per_room_row(DIFF.get("spawn_max", 2), ri): list.append({"kind": _pick_kind(r, pool, cap)})
		waves[str(w)] = list
		tc[str(w)] = maxi(1, int(row[w - 1]) + int(m.get("boss_target_add", 0)) + int(sr.get("boss_target_add", 0)) + Ascension.of(run, "target_add"))   # 多阶段 Boss 换阶段自己带援兵，地图可以少补一只（18 §11）
	_room_hp(enemies, waves, ri, Ascension.of(run, "enemy_hp_add"))
	var mod := mod_def(run.room().get("mod", ""))
	var card := {"slot": 0, "map": tid, "title": b.get("name", m.get("title", "")), "goal": {"type": "boss"}, "nightmare": false, "boss": true, "boss_id": str(b.get("id", "")),
		"room_type": run.room()["type"], "mods_applied": [], "ops": [], "bonus": [], "enemies": enemies, "waves": waves, "target_count": tc,
		"spawn_max": _per_room_row(DIFF.get("spawn_max", 2), ri) + int(mod.get("spawn_max_add", 0)),
		"base_gold": asc_gold(run, int(ECON.get("gold_boss", 45))) if ri + 1 < rooms_per_run() else 0, "relic": ri + 1 < rooms_per_run()}
	if run.room().get("mod", "") != "": card["mods_applied"].append("room:" + run.room()["mod"])
	_diff_ops(card, ri, run)
	for op in mod.get("ops", []): card["ops"].append(["room:" + run.room()["mod"], op])
	card["start_ground"] = _gen_ground(run, m, mod, "battle_mods/%d/boss" % ri, card)
	_map_hazards(card, m)
	var mods := run.mods_boss.duplicate(true)
	for c in run.chains:
		if c.get("at", "") == "next_room_boss" and int(c.get("room", -1)) == ri: mods.append_array(c["mods"])
	apply_mods(run, card, m, mods, "event_mods/%d/boss" % ri)
	return card

# ================================================================ 卡 → 战斗
## 一张卡变成 Levels.build_from 能读的关卡（形状同 Levels.load_map）
## run 给了的话，把伤痕（最大血量 −1/道）和事件给怪物的开局状态也写进去（hero_mods）
static func level_of(card: Dictionary, run: RunState = null) -> Dictionary:
	var m: Dictionary = TEMPLATES[card["map"]]
	var goal: Dictionary = card["goal"]
	var rows := []
	for y in m["map"].size():
		var row := str(m["map"][y])
		if goal["type"] != "guard": row = row.replace("G", ".")
		for p in card.get("extra_spawns", []):
			if int(p[1]) == y: row = row.substr(0, int(p[0])) + "S" + row.substr(int(p[0]) + 1)
		rows.append(row)
	var L := {"id": card["map"], "title": card["title"], "sub": ROOMS.get(card["room_type"], {}).get("name", ""), "map": rows,
		"goal": goal["type"], "rounds": int(goal.get("rounds", 0)), "music_base": int(m.get("music_base", 1)) + (1 if card.get("nightmare", false) else 0),
		"spawn_max": int(card.get("spawn_max", 2)), "ops": card.get("ops", []), "props": m.get("props", {}), "card": card, "room_type": str(card.get("room_type", "")), "scene": str(m.get("scene", "")),
		"phases": m.get("phases", {}), "devices": m.get("devices", {}), "formation": formation_of(card)}
	if m.has("deploy_zone"): L["deploy_zone"] = m["deploy_zone"].duplicate(true)
	match goal["type"]:
		"sweep": L["motto"] = "PURGE"; L["motto_sub"] = "消灭所有敌人"
		"survive": L["motto"] = "SURVIVE"; L["motto_sub"] = "撑过 %d 回合" % L["rounds"]
		"guard": L["motto"] = "PROTECT"; L["motto_sub"] = "别让玻璃球被打碎"
		"terraform": L["motto"] = "CHANGE"; L["motto_sub"] = str(goal.get("label", "改造地形"))
		"boss": L["motto"] = "NIGHTMARE"; L["motto_sub"] = "击败%s" % card["title"]
		"destroy": L["motto"] = "BREAK"; L["motto_sub"] = "摧毁 %d 个%s" % [int(goal.get("need", 1)), Rules.OBJ.get(str(goal.get("object", "cocoon")), {}).get("name", "目标物")]
		"assassinate": L["motto"] = "HUNT"; L["motto_sub"] = "别让它逃出去"
	if goal["type"] == "boss":
		# Boss 图上的目标物（蛛后的卵囊，19 §2）和出口（鼠王）
		var bobjs := []
		for o in m.get("objects", []): bobjs.append([str(o["kind"]), Vector2i(int(o["pos"][0]), int(o["pos"][1]))])
		L["objects"] = bobjs
		var bex := []
		for p in m.get("zones", {}).get("exit", []): bex.append(Vector2i(int(p[0]), int(p[1])))
		L["exit_cells"] = bex
	if goal["type"] == "destroy":
		L["need"] = int(goal.get("need", 1))
		var objs := []
		for o in m.get("objects", []): objs.append([str(o["kind"]), Vector2i(int(o["pos"][0]), int(o["pos"][1]))])
		L["objects"] = objs
	if goal["type"] == "assassinate":
		var ex := []
		for p in m.get("zones", {}).get("exit", []): ex.append(Vector2i(int(p[0]), int(p[1])))
		L["exit_cells"] = ex
	if goal["type"] == "terraform":
		L["mode"] = goal.get("mode", "clear")
		L["ground"] = goal.get("ground", [])
		L["need"] = int(goal.get("need", 1))
		var zc := []
		for p in m.get("zones", {}).get(str(goal.get("zone", "")), []): zc.append(Vector2i(int(p[0]), int(p[1])))
		L["zone_cells"] = zc
	var es := []
	for e in card.get("enemies", []):
		var ex := {}
		for k in ["elite", "boss", "hp", "hp_add", "flee", "affix"]:
			if e.has(k): ex[k] = e[k]
		if ex.is_empty(): es.append([str(e["kind"]), Vector2i(int(e["pos"][0]), int(e["pos"][1]))])
		else: es.append([str(e["kind"]), Vector2i(int(e["pos"][0]), int(e["pos"][1])), ex])
	L["enemies"] = es
	var waves := {}
	for k in card.get("waves", {}): waves[int(k)] = Array(card["waves"][k])
	L["waves"] = waves
	if card.has("target_count"):
		var tc := {}
		for k in card["target_count"]: tc[int(k)] = int(card["target_count"][k])
		L["target_count"] = tc
	var sg := {}
	for k in card.get("start_ground", {}):
		var p: PackedStringArray = str(k).split(",")
		sg[Vector2i(int(p[0]), int(p[1]))] = card["start_ground"][k]
	L["start_ground"] = sg
	if card.has("enemy_status"): L["enemy_status"] = card["enemy_status"].duplicate()
	if card.has("hazards"): L["hazards"] = card["hazards"].duplicate(true)
	L["hero_mods"] = hero_mods(card, run)
	if run != null:
		L["bonds"] = run.bonds.duplicate(true)       # 羁绊、请战（21）：上场的怪物定了以后在 Levels.build_from 里生效
		L["volunteer"] = Bonds.volunteer(run)
		# 技能强化和升级（24）：和遗物改技能同一条路（patch_skill）
		var ups := SkillUps.ops(run)
		if ups.size():
			var ops: Array = L["ops"].duplicate()
			for op in ups: ops.append(["skill_up", op])
			L["ops"] = ops
	return L

## 每只怪物开局的改动：{kind 或 "*": {max_hp, hp, shield, burn, wet, poison}}
static func hero_mods(card: Dictionary, run: RunState) -> Dictionary:
	var out := {}
	var team: Array = run.team if run != null else []
	if run != null:
		for k in run.scars:
			if int(run.scars[k]) > 0: out[k] = {"max_hp": -int(run.scars[k])}
		Bonds.level_mods(run, out)       # 升级选的属性、请战的加成（21）
	for md in card.get("hero_mods", []):
		var t: String = str(md.get("target", ""))
		var kinds := []
		if t == "all": kinds = ["*"]
		elif t.begins_with("$elem:"): kinds = team.filter(func(k): return Relics.UNIT_ELEM.get(k, "") == t.substr(6))
		elif t != "": kinds = [t]
		for k in kinds:
			var d: Dictionary = out.get(k, {})
			if md["op"] == "hero_hp": d["hp"] = int(d.get("hp", 0)) + int(md.get("v", -1))
			else: d[md["status"]] = int(d.get(md["status"], 0)) + int(md.get("n", 1))
			out[k] = d
	return out

## 卡上一句话的主目标
static func goal_text(goal: Dictionary) -> String:
	var t: String = goal["type"]
	var fmt: String = GOAL_NAME.get(t, t)
	match t:
		"survive", "guard", "assassinate": return fmt % int(goal.get("rounds", 5))
		"destroy": return fmt % [int(goal.get("need", 1)), Rules.OBJ.get(str(goal.get("object", "cocoon")), {}).get("name", "目标物"), int(goal.get("rounds", 5))]
		"terraform": return "%s（%d 回合）" % [goal.get("label", "改造地形"), int(goal.get("rounds", 5))]
	return fmt

static func bonus_text(b: Dictionary) -> String:
	var d: Dictionary = BONUS.get(b["id"], {})
	var t: String = d.get("text", b["id"])
	return t % int(b["n"]) if "%d" in t else t

# ================================================================ 战斗结束（14 §1.4、§3.3、§5.1）
## 附加目标完成了没有（战斗结束时按 GState.stats 判定，只在主目标成功时结算）
static func bonus_done(b: Dictionary, stats: Dictionary, turn_no: int) -> bool:
	var d: Dictionary = BONUS.get(b["id"], {})
	var v := turn_no if d.get("stat", "") == "turn_no" else int(stats.get(d.get("stat", ""), 0))
	match d.get("cmp", "ge"):
		"ge": return v >= int(b["n"])
		"le": return v <= int(b["n"])
		"eq0": return v == 0
	return false

## 一场打完：outcome = {win, all_down, stats, turn_no}。阵亡扣的安稳度在战斗里已经实时扣过（main.gd）。
## 返回结算报告 {lines: [[图标, 文字, 颜色名]], be}，并把奖励（遗物三选一）放进 run.pending
static func battle_done(run: RunState, outcome: Dictionary) -> Dictionary:
	var card := run.card
	var win: bool = outcome.get("win", false)
	var st: Dictionary = outcome.get("stats", {})
	var rep := {"win": win, "lines": [], "be": false, "boss": card.get("boss", false), "retry": false, "title": card.get("title", "")}
	run.last_report = rep
	# 请战、经验（21、14 §5.5）：赢输都结算，倒地扣安稳度之前算好（局状态还是这一场开打时的样子）
	var party0: Array = outcome.get("party", run.team)
	var vol := Bonds.volunteer(run)
	var xl := Bonds.award_xp(run, party0, outcome.get("kills_by", {}), int(st.get("env_kills", 0)))
	xl.append_array(Bonds.after_battle(run, party0, win, outcome.get("downed", []), vol))
	run.stats["battles"] += 1
	run.stats["downs"] += int(st.get("hero_downs", 0))
	run.stats["hand_kills"] += int(st.get("hand_kills", 0))
	# 一夜回顾（23 §6）：每只怪物亲手击杀了几只
	var kb: Dictionary = run.stats.get("kills_by", {})
	var kb_in: Dictionary = outcome.get("kills_by", {})
	for k in kb_in: kb[k] = int(kb.get(k, 0)) + int(kb_in[k])
	run.stats["kills_by"] = kb
	run.stats["env_kills"] += int(st.get("env_kills", 0))
	run.rooms[run.room_index]["downs"] = int(run.room().get("downs", 0)) + int(st.get("hero_downs", 0))
	if int(st.get("hero_downs", 0)) > 0:
		rep["lines"].append(["calm", "倒地 %d 次：安稳度 −%d" % [st["hero_downs"], st["hero_downs"]], "bad"])
	rep["lines"].append_array(xl)
	if run.phase == "end":     # 战斗中安稳度已经归零
		rep["be"] = true
		return rep
	if not win:
		if not outcome.get("all_down", false):
			rep["lines"].append(["calm", "主目标失败：安稳度 −1", "bad"])
			if lose_calm(run, 1):
				rep["be"] = true
				return rep
		if card.get("boss", false):
			rep["retry"] = true
			rep["lines"].append(["crown", "%s还在：重打这一场" % card["title"], "bad"])
			run.phase = "node"
			return rep
		rep["lines"].append(["skull", "没有奖励，继续往前走", "dim"])
		_after_battle(run)
		_note_history(run)
		advance(run)
		return rep
	run.stats["wins"] += 1
	if card.get("boss", false):
		run.beaten.append({"house": str(run.room().get("type", "")), "boss": str(card.get("boss_id", "")), "noted": false})
		for gb in card.get("guests", []):     # 串门的首领也算打败过（新怪物的解锁、一夜回顾）
			run.beaten.append({"house": str(gb["house"]), "boss": str(gb["boss"]), "noted": false})
	var g := int(card.get("base_gold", 0))
	if g > 0:
		add_gold(run, g)
		rep["lines"].append(["coin", "%s +%d 金" % ["噩梦战" if card.get("nightmare", false) else ("首领" if card.get("boss", false) else "主目标"), g], "gold"])
	for b in card.get("bonus", []):
		var ok := bonus_done(b, st, int(outcome.get("turn_no", 0)))
		var txt := bonus_text(b)
		if not ok:
			rep["lines"].append(["act", "附加：%s ✗" % txt, "dim"])
			continue
		var extra := int(run.run_params.get("bonus_goal_gold", 0))
		var mul := int(card.get("bonus_mult", 1))
		match b["icon"]:
			"calm":
				var res := gain_calm(run, mul)
				var t := "附加：%s ✓ 安稳度 +%d" % [txt, res["calm"]]
				if res["overflow_gold"] > 0: t = "附加：%s ✓ 安稳度已满，换 %d 金" % [txt, res["overflow_gold"]]
				rep["lines"].append(["calm", t, "good"])
			_:
				var bg := asc_gold(run, int(ECON.get("gold_bonus", 10)) + int(mod_def(run.room().get("mod", "")).get("bonus_gold_add", 0))) * mul
				add_gold(run, bg)
				rep["lines"].append(["coin", "附加：%s ✓ +%d 金" % [txt, bg], "gold"])
		if extra > 0:
			add_gold(run, extra)
			rep["lines"].append(["moon", "牙仙硬币 +%d 金" % extra, "gold"])
	var party: Array = outcome.get("party", run.team)
	if card.get("relic", false):
		var ids := Relics.offer(run, run.room_index + 1, party, run.reward_slots(), "", card.get("nightmare", false))
		if ids.size():
			run.pending.append({"kind": "relic", "ids": ids, "title": "噩梦的战利品" if card.get("nightmare", false) else "战利品",
				"sub": "选一件遗物带走，也可以跳过"})
	if card.get("boss", false) and run.room_index + 1 < rooms_per_run():
		var cids := Relics.offer_contracts(run)
		if cids.size():
			run.pending.append({"kind": "contract", "ids": cids, "title": "契约", "sub": "每回合心力 +1，各带一个代价；跳过得 30 金", "skip_gold": 30})
	_after_battle(run)
	_note_history(run)
	advance(run)
	return rep

## 常规战打完（赢输都算）：事件给"下一场"的修正和不能上场都用掉了
static func _after_battle(run: RunState) -> void:
	if run.card.get("boss", false): return
	run.mods_next = []
	_unbench(run, ["next_battle"])

static func _note_history(run: RunState) -> void:
	var h: Array = run.rooms[run.room_index].get("history", [])
	h.append(run.card.get("goal", {}).get("type", ""))
	run.rooms[run.room_index]["history"] = h

## 战后奖励处理：拿走一件（id 为空 = 跳过）
static func take_pending(run: RunState, id: String) -> void:
	if run.pending.is_empty(): return
	var p: Dictionary = run.pending.pop_front()
	if p.get("kind", "") == "levelup":
		Bonds.take_levelup(run, p, id)
		return
	if p.get("kind", "") == "recruit":
		if id != "" and not run.team.has(id): run.team.append(id)
		return
	if id != "": run.add(id)
	elif p.has("skip_gold"): add_gold(run, int(p["skip_gold"]))
