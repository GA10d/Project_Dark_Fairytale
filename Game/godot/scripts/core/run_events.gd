class_name RunEvents
extends RefCounted
## 事件节点（14 §4）：抽事件、判断选项条件、执行效果。纯规则，界面在 scripts/run/run_screen.gd。
##
## 数据：data/events/*.json，一个事件一个文件（格式见 14 §4.2）。ready = false 的事件不进池（等它用到的系统做完）。
## 结果全部写在选项上（preview），具体抽到哪件遗物由种子决定（键 event/…），读档不变（14 §4.3 第 4 条）。
## "下一场战斗"一类修正只记进 RunState（mods_next / mods_boss / chains），真正生效在 Expedition 生成任务卡时，
## 所以卡面上的地图和敌人已经把修正算进去了。

const DIR := "res://data/events/"
const COND_TEXT := {
	"gold": "金币 %s %d", "calm": "安稳度 %s %d", "calm_max": "安稳度上限 %s %d", "room_index": "第 %s %d 个房间",
	"fieldable": "能上场的怪物 %s %d 只", "relic_count": "遗物 %s %d 件", "roster_spare": "名册里没带来的怪物 %s %d 只",
	"relic_tradeable": "能交换的遗物 %s %d 件",
}
const STATUS_NAME := {"shield": "护盾", "burn": "燃烧", "wet": "潮湿", "poison": "中毒", "chill": "冰冷", "frozen": "冻结", "rooted": "定身"}
## 可以拿去交换、可以卖的遗物档位（契约、专属、事件给的不行）
const TRADEABLE := ["common", "rare", "legendary", "resonance"]
const TIER_UP := {"common": "rare", "rare": "legendary", "legendary": "legendary", "resonance": "legendary"}

static var DB: Dictionary = _load()

static func _load() -> Dictionary:
	var out := {}
	var names := []
	for f in DirAccess.get_files_at(DIR):
		var fn := f.trim_suffix(".remap")
		if fn.ends_with(".json"): names.append(fn)
	names.sort()
	for fn in names:
		var e := Expedition._read(DIR + fn)
		if e.has("id"): out[e["id"]] = e
	return out

static func def(id: String) -> Dictionary:
	return DB.get(id, {})

static func option(ev_id: String, opt_id: String) -> Dictionary:
	for o in def(ev_id).get("options", []):
		if o["id"] == opt_id: return o
	return {}

# ================================================================ 状态读取
static func elem_of(kind: String) -> String:
	return Relics.UNIT_ELEM.get(kind, "")

## 能上场的怪物（扣掉暂时不能上场的）
static func fieldable(run: RunState) -> Array:
	return run.team.filter(func(k): return not run.bench.has(k))

static func relic_has_tag(id: String, tag: String) -> bool:
	var d := Relics.def(id)
	return d.get("element", []).has(tag) or d.get("keywords", []).has(tag)

static func tradeable(run: RunState) -> Array:
	return run.relics.filter(func(id): return TRADEABLE.has(Relics.def(id).get("rarity", "")))

static func _cmp(x: int, op: String, v: int) -> bool:
	match op:
		">=": return x >= v
		"<=": return x <= v
		">": return x > v
		"<": return x < v
		"==": return x == v
		"!=": return x != v
	return false

## 一条条件（appear 和 requires 共用，14 §4.2）。room_index 从 0 数
static func cond(run: RunState, c: Dictionary) -> bool:
	var op: String = c.get("op", ">=")
	match c["k"]:
		"gold": return _cmp(run.gold, op, int(c["v"]))
		"calm": return _cmp(run.calm, op, int(c["v"]))
		"calm_max": return _cmp(run.calm_max(), op, int(c["v"]))
		"room_index": return _cmp(run.room_index, op, int(c["v"]))
		"team_has_element": return run.team.any(func(k): return elem_of(k) == str(c["v"]))
		"team_has_unit": return run.team.has(str(c["v"]))
		"fieldable": return _cmp(fieldable(run).size(), op, int(c["v"]))
		"relic_count": return _cmp(run.relics.size(), op, int(c["v"]))
		"relic_tag": return _cmp(run.relics.filter(func(id): return relic_has_tag(id, str(c["v"]))).size(), op, int(c.get("n", 1)))
		"relic_tradeable": return _cmp(tradeable(run).size(), op, int(c["v"]))
		"scar_any": return not run.scars.is_empty()
		"flag": return bool(run.flags.get(str(c["v"]), false)) == bool(c.get("is", true))
		"meta_last_run": return str(run.meta_info.get("last_run", "")) == str(c["v"])
		"roster_spare": return _cmp(run.meta_info.get("spare", []).size(), op, int(c["v"]))
		"bondable": return _cmp(Bonds.free_kinds(run).size(), op, int(c["v"]))     # 还没有羁绊的怪物（21）
		"bond_any": return not Bonds.existing_pair(run, c.get("types", [])).is_empty()
		"spare_has": return run.meta_info.get("spare", []).has(str(c["v"])) and not run.team.has(str(c["v"]))
		"real_hour":
			# 系统时间（26 §7）：小时在 [v, to] 里（故障房的"现在是凌晨"）
			var hr := int(Time.get_time_dict_from_system()["hour"])
			return hr >= int(c["v"]) and hr <= int(c.get("to", c["v"]))
	push_warning("未知的事件条件：%s" % c["k"])
	return false

static func conds(run: RunState, list: Array) -> bool:
	return list.all(func(c): return cond(run, c))

## 条件的一句话（变灰的蓝色选项上写明，14 §4.3 第 2 条）
static func cond_text(c: Dictionary) -> String:
	var op: String = c.get("op", ">=")
	var opn: String = {">=": "≥", "<=": "≤", ">": ">", "<": "<", "==": "=", "!=": "≠"}.get(op, op)
	match c["k"]:
		"team_has_element": return "队伍里有%s属性的怪物" % c["v"]
		"team_has_unit": return "队伍里有%s" % HUD.HERO_NAME.get(str(c["v"]), str(c["v"]))
		"relic_tag": return "持有%s类遗物 %s %d 件" % [c["v"], opn, int(c.get("n", 1))]
		"scar_any": return "有怪物带伤痕"
		"spare_has": return "名册里有%s、这一局没带它" % HUD.HERO_NAME.get(str(c["v"]), str(c["v"]))
		"meta_last_run": return "上一局%s" % ("失败" if c["v"] == "lose" else "通关")
		"bondable": return "还没有羁绊的怪物 %s %d 只" % [opn, int(c["v"])]
		"bond_any": return "队伍里有%s" % ("、".join(c.get("types", []).map(func(t): return Bonds.bond_def(t).get("name", t))) if c.get("types", []).size() else "羁绊")
		"flag": return "本局没做过某件事" if not c.get("is", true) else "本局做过某件事"
		"room_index": return "第 %s %d 个房间" % [opn, int(c["v"]) + 1]
		"real_hour": return "只在 %d 点到 %d 点之间" % [int(c["v"]), int(c.get("to", c["v"])) + 1]
	var fmt: String = COND_TEXT.get(c["k"], c["k"] + " %s %d")
	return fmt % [opn, int(c["v"])]

static func option_ok(run: RunState, opt: Dictionary) -> bool:
	return conds(run, opt.get("requires", []))

## 选项要玩家先选什么：hero（选 1 只怪物）/ relic（选 1 件遗物）/ ""
static func pick_kind(opt: Dictionary) -> String:
	return str(opt.get("pick", ""))

## 选项可选的对象
static func pick_choices(run: RunState, opt: Dictionary) -> Array:
	match pick_kind(opt):
		"hero":
			var benches: bool = opt.get("effects", []).any(func(e): return e["op"] == "bench")
			return fieldable(run) if benches else run.team.duplicate()
		"relic":
			return tradeable(run)
	return []

# ================================================================ 抽事件（14 §4.1）
static func candidates(run: RunState) -> Array:
	var rt: String = run.room().get("type", "")
	var out := []
	for id in DB:
		var e: Dictionary = DB[id]
		if not e.get("ready", true) or run.events_seen.has(id): continue
		var rooms: Array = e.get("rooms", ["any"])
		if not (rooms.has("any") or rooms.has(rt)): continue
		if rt == Glitch.ROOM and not rooms.has(rt): continue     # 故障房只抽自己的事件（26 §7）
		if not conds(run, e.get("appear", [])): continue
		if not Progression.event_ok(run, e): continue     # 渐进解锁（34）：用到还没出现的机制的事件先不来
		out.append(id)
	out.sort()
	return out

static func weight(run: RunState, id: String) -> float:
	var e := def(id)
	var rt: String = run.room().get("type", "")
	var w := float(e.get("weight", 1))
	if e.get("rooms", []).has(rt): w *= 2.0
	w *= float(e.get("room_weight", {}).get(rt, 1))
	# 最近几局遇到过（14 §4.1，D108）：variety.json event_seen，按局先后取，几局都有就相乘；没有局外记录 = 不管
	var evs: Array = run.meta_info.get("recent", {}).get("events", [])
	for i in evs.size():
		if Array(evs[i]).has(id): w *= Expedition._vcfg("event_seen", i)
	return w

## 这个事件节点的事件（种子 event/{房间序号}）；池子空了返回 ""
static func draw(run: RunState) -> String:
	var pool := candidates(run)
	if pool.is_empty(): return ""
	var r := RunSeed.rng(run.seed_value, "event/%d" % run.room_index)
	return pool[RunSeed.pick_weighted(r, pool.map(func(id): return weight(run, id)))]

# ================================================================ 执行选项
## 玩家选了 opt_id（pick = 先选的怪物或遗物）。返回 {lines: [[图标, 文字, 颜色名]], be}；
## 遗物多选一放进 run.pending，走廊先处理它们
static func choose(run: RunState, ev_id: String, opt_id: String, pick := "") -> Dictionary:
	var ev := def(ev_id)
	var opt := option(ev_id, opt_id)
	cur_pair = Bonds.pair_for_event(run, ev)      # 羁绊事件的那一对（$a $b），效果改动羁绊之前先定下来
	var rep := {"event": ev_id, "title": ev.get("title", ""), "option": fill(run, ev_id, opt.get("text", "")), "lines": [], "be": false}
	var k := 0
	for e in opt.get("effects", []):
		_effect(run, ev, e, pick, rep, "event_relic/%d/%d" % [run.room_index, k])
		k += 1
		if run.phase == "end":
			rep["be"] = true
			break
	run.last_report = rep
	run.event = ""
	if not rep["be"]: Expedition.advance(run)
	return rep

## 正在执行的羁绊事件说的那一对（choose 里定下来）
static var cur_pair: Array = []

static func _targets(run: RunState, target: String, pick: String) -> Array:
	if target == "pick" or target == "$picked": return [pick] if pick != "" else []
	if target == "$a" or target == "$b":
		var i := 0 if target == "$a" else 1
		return [cur_pair[i]] if cur_pair.size() > i and run.team.has(cur_pair[i]) else []
	if target == "$pair": return cur_pair.filter(func(x): return run.team.has(x))
	if target == "all": return run.team.duplicate()
	if target.begins_with("$elem:"):
		var el := target.substr(6)
		return run.team.filter(func(x): return elem_of(x) == el)
	return [target] if run.team.has(target) else []

static func _name(kind: String) -> String:
	return HUD.HERO_NAME.get(kind, kind)

static func _effect(run: RunState, ev: Dictionary, e: Dictionary, pick: String, rep: Dictionary, key: String) -> void:
	var lines: Array = rep["lines"]
	match e["op"]:
		"gold":
			var v := int(e.get("v", 0))
			if e.has("per_run"): v = run_gold(run, int(e["per_run"]), int(e.get("max", 100)))     # 每一局都记得（26 §7）
			if v < 0 and e.get("clamp", false): v = -mini(-v, run.gold)
			Expedition.add_gold(run, v)
			if v != 0: lines.append(["coin", "%+d 金" % v, "gold" if v > 0 else "bad"])
		"calm":
			var v := int(e["v"])
			if v > 0:
				var res := Expedition.gain_calm(run, v)
				lines.append(["calm", "安稳度 +%d" % res["calm"] if res["overflow_gold"] == 0 else "安稳度已满，换 %d 金" % res["overflow_gold"], "good"])
			elif v < 0:
				lines.append(["calm", "安稳度 %d" % v, "bad"])
				Expedition.lose_calm(run, -v)
		"calm_set":
			var v := mini(int(e["v"]), run.calm_max())
			if v > run.calm: run.stats["calm_gained"] += v - run.calm
			run.calm = v
			lines.append(["calm", "安稳度变成 %d" % v, "good"])
		"relic":
			_relic(run, e, pick, lines, key)
		"relic_trade":
			if pick == "" or not run.relics.has(pick): return
			var tier: String = TIER_UP.get(Relics.def(pick).get("rarity", "common"), "rare")
			lines.append(["chest", "交出「%s」" % Relics.def(pick).get("name", pick), "bad"])
			run.remove(pick)
			var ids := _draw_relics(run, tier, [], 3, key)
			if ids.size(): run.pending.append({"kind": "relic", "ids": ids, "title": ev.get("title", "交换"), "sub": "它给了你们这些。选一件"})
		"scar":
			for kd in _targets(run, str(e.get("target", "pick")), pick):
				var before := int(run.scars.get(kd, 0))
				run.scars[kd] = mini(2, before + int(e.get("v", 1)))
				lines.append(["act", "%s 得到 1 道伤痕（本局最大血量 −%d）" % [_name(kd), run.scars[kd]], "bad"])
		"heal_scars":
			if not run.scars.is_empty(): lines.append(["act", "所有伤痕都愈合了", "good"])
			run.scars.clear()
		"bench":
			var until: String = e.get("until", "next_battle")
			for kd in _targets(run, str(e.get("target", "pick")), pick):
				run.bench[kd] = until
				lines.append(["act", "%s %s不能上场" % [_name(kd), {"next_battle": "下一场", "before_boss": "首领战之前", "room_end": "这个房间里"}.get(until, "")], "bad"])
		"next_battle", "boss_battle":
			var mods := _resolve_mods(run, ev, e.get("mods", []), pick)
			if e["op"] == "next_battle": run.mods_next.append_array(mods)
			else: run.mods_boss.append_array(mods)
			for m in mods: lines.append(["claw", ("下一场：" if e["op"] == "next_battle" else "本房间首领战：") + mod_text(m), "dim"])
		"chain":
			var mods := _resolve_mods(run, ev, e.get("mods", []), pick)
			run.chains.append({"at": e.get("at", "next_room_boss"), "room": run.room_index + 1, "mods": mods})
			for m in mods: lines.append(["crown", "下一个房间的首领战：" + mod_text(m), "dim"])
		"shop_mod":
			var scope: String = e.get("scope", "room")
			var d: Dictionary = run.shop_mods["run"] if scope == "run" else run.shop_mods["room"].get(str(run.room_index), {})
			if e.has("price_mult"): d["price_mult"] = float(d.get("price_mult", 1.0)) * float(e["price_mult"])
			if e.has("service_add"): d["service_add"] = int(d.get("service_add", 0)) + int(e["service_add"])
			if e.has("slot_remove"): d["slot_remove"] = int(d.get("slot_remove", 0)) + int(e["slot_remove"])
			if scope != "run": run.shop_mods["room"][str(run.room_index)] = d
			lines.append(["shop", shop_mod_text(e), "dim"])
		"story":
			if not run.story.has(e["id"]): run.story.append(e["id"])
			lines.append(["moon", "记起了一段往事", "good"])
		"flag":
			run.flags[str(e["v"])] = true
		"bond":
			# 结成羁绊（21）：事件说的那一对
			if cur_pair.size() == 2 and Bonds.add_bond(run, cur_pair[0], cur_pair[1], str(e.get("type", "lovers"))):
				var bd := Bonds.bond_def(str(e.get("type", "lovers")))
				lines.append([str(bd.get("icon", "love")), "%s和%s成了%s：%s" % [_name(cur_pair[0]), _name(cur_pair[1]), bd.get("name", ""), Bonds.bond_text(run.bonds[-1]).split("：", true, 1)[-1]], "good"])
		"bond_change":
			# 改变 / 解除羁绊：to = 新的类型，"" = 解除
			if cur_pair.size() == 2:
				var old := Bonds.remove_bond(run, cur_pair[0], cur_pair[1])
				var to: String = str(e.get("to", ""))
				if to != "" and Bonds.add_bond(run, cur_pair[0], cur_pair[1], to):
					lines.append([str(Bonds.bond_def(to).get("icon", "rival")), "%s和%s从%s变成了%s" % [_name(cur_pair[0]), _name(cur_pair[1]), Bonds.bond_def(str(old.get("type", ""))).get("name", "朋友"), Bonds.bond_def(to).get("name", to)], "bad" if to == "rivals" else "good"])
				elif not old.is_empty():
					lines.append(["act", "%s和%s不再是%s了" % [_name(cur_pair[0]), _name(cur_pair[1]), Bonds.bond_def(str(old["type"])).get("name", "")], "dim"])
		"xp":
			for kd in _targets(run, str(e.get("target", "pick")), pick):
				lines.append(["star", "%s +%d 经验" % [_name(kd), int(e.get("v", 1))], "good"])
				lines.append_array(Bonds.add_xp(run, kd, int(e.get("v", 1))))
		"recruit":
			var spare: Array = run.meta_info.get("spare", []).filter(func(x): return not run.team.has(x))
			if e.has("kind"): spare = spare.filter(func(x): return x == str(e["kind"]))     # 指定招募（策划案 20 §5.3）
			var r := RunSeed.rng(run.seed_value, key)
			RunSeed.shuffle(r, spare)
			var ids := spare.slice(0, int(e.get("choices", 2)))
			if ids.size(): run.pending.append({"kind": "recruit", "ids": ids, "title": "谁跟你们走？", "sub": "选一只加入这一局"})
		var x:
			push_warning("未知的事件效果：%s" % x)

## 遗物效果：id（拿过了按 fallback 抽）/ pool exclusive（某只怪物的专属池）/ tier + tags / choices（几选一）
static func _relic(run: RunState, e: Dictionary, pick: String, lines: Array, key: String) -> void:
	var n := int(e.get("choices", 1))
	var ids := []
	if e.has("id"):
		var id: String = e["id"]
		if not Relics.def(id).is_empty() and not run.relics.has(id): ids = [id]
		elif e.has("fallback"): ids = _draw_relics(run, str(e["fallback"].get("tier", "")), e["fallback"].get("tags", []), 1, key)
	elif e.get("pool", "") == "exclusive":
		var unit: String = pick if str(e.get("unit", "")) == "$picked" else str(e.get("unit", ""))
		var pool := Relics.all_ids().filter(func(id): return Relics.def(id)["rarity"] == "exclusive" \
			and Relics.def(id).get("requires", {}).get("unit", "") == unit and Relics.eligible(id, run.relics, run.team, run))
		pool.sort()
		ids = pool.slice(0, n)
		if ids.is_empty(): ids = _draw_relics(run, "rare", [], n, key)
	elif e.has("tier") or e.has("tags"):
		ids = _draw_relics(run, str(e.get("tier", "")), e.get("tags", []), n, key)
	else:
		ids = Relics.offer(run, run.room_index + 1, run.team, ["general", "general", "special"].slice(0, n), "", false, RunSeed.rng(run.seed_value, key))
	if ids.is_empty(): return
	if n <= 1 or ids.size() == 1:
		run.add(ids[0])
		lines.append(["chest", "得到「%s」" % Relics.def(ids[0]).get("name", ids[0]), "good"])
	else:
		run.pending.append({"kind": "relic", "ids": ids, "title": "选一件遗物", "sub": "也可以跳过"})

## 从某一档、带某些标签（元素或关键词，任一）的遗物里抽 n 件；抽空了先去掉标签，再放宽档位
static func _draw_relics(run: RunState, tier: String, tags: Array, n: int, key: String) -> Array:
	var r := RunSeed.rng(run.seed_value, key)
	var tiers := [tier] if tier != "" else Relics.GENERAL.duplicate()
	var tries := [[tiers, tags], [tiers, []], [Relics.GENERAL, tags], [Relics.GENERAL, []]]
	for t in tries:
		var pool := Relics.all_ids().filter(func(id): return t[0].has(Relics.def(id).get("rarity", "")) \
			and Relics.eligible(id, run.relics, run.team, run) and (t[1].is_empty() or t[1].any(func(tg): return relic_has_tag(id, tg))))
		if pool.is_empty(): continue
		pool.sort()
		var out := []
		for i in n:
			if pool.is_empty(): break
			var ws := pool.map(func(id): return Relics.weight(id, run, run.team))
			var id: String = pool[RunSeed.pick_weighted(r, ws)]
			out.append(id)
			pool.erase(id)
		for id in out: run.seen[id] = true
		return out
	return []

## 把修正里的 "pick" 目标换成选中的那只、"$room" 敌人留到生成卡时再定；记上来源（卡面上显示）
static func _resolve_mods(run: RunState, ev: Dictionary, mods: Array, pick: String) -> Array:
	var out := []
	for m in mods:
		var d: Dictionary = m.duplicate(true)
		if d.get("target", "") in ["pick", "$picked"]: d["target"] = pick
		if d.get("target", "") in ["$a", "$b"]:
			var who := _targets(run, str(d["target"]), pick)
			if who.is_empty(): continue
			d["target"] = who[0]
		if d["op"] == "boss_guest" and not d.has("id"):
			# 串门的首领（16 §7）：选的时候就抽好是谁，报告和 Boss 卡上写名字
			var gb := Expedition.pick_guest(run)
			if gb.is_empty(): continue
			d.merge(gb)
		d["src"] = ev.get("title", "")
		out.append(d)
	return out

# ================================================================ 文字
## 羁绊事件的文字：{a}{b} 换成那一对的名字（21）
static func fill(run: RunState, ev_id: String, text: String) -> String:
	if not text.contains("{"): return text
	text = _meta_fill(run, text)
	var pr := Bonds.pair_for_event(run, def(ev_id))
	if pr.size() < 2: return text
	return text.replace("{a}", _name(pr[0])).replace("{b}", _name(pr[1]))

## 故障房的事件（26 §7）知道一些"游戏外"的事：现在几点、这是第几局、上一局怎么样、带了谁。只读时间和局数，不读文件
static func _meta_fill(run: RunState, text: String) -> String:
	var tm := Time.get_time_dict_from_system()
	var last := str(run.meta_info.get("last_run", ""))
	return text.replace("{real_time}", "%02d:%02d" % [int(tm["hour"]), int(tm["minute"])]) \
		.replace("{run_no}", str(run_no(run))) \
		.replace("{run_gold}", str(run_gold(run, 5, 100))) \
		.replace("{last_run}", "你们走到了天亮" if last == "win" else ("你们没能走到天亮" if last == "lose" else "还没有上一局")) \
		.replace("{team}", "、".join(run.team.map(func(k): return _name(k))))

## 这是账号的第几局（1 起）
static func run_no(run: RunState) -> int:
	return int(run.meta_info.get("runs_done", 0)) + 1

static func run_gold(run: RunState, per: int, cap: int) -> int:
	return mini(cap, per * run_no(run))

static func mod_text(m: Dictionary) -> String:
	match m["op"]:
		"enemy_add":
			var kind: String = m.get("kind", "crawler")
			var nm: String = "一只本房间的敌人" if kind == "$room" else HUD.unit_name(kind)
			return "%s多 1 只%s%s" % ["开局" if m.get("when", "start") == "start" else "第 1 波增援", "精英" if m.get("elite", false) else "", nm]
		"enemy_status":
			return "开局敌人全部%s %d" % [STATUS_NAME.get(m["status"], m["status"]), int(m.get("n", 1))]
		"track_loop":
			return "地图中间铺一圈玩具轨道（顺时针）"
		"ground_add":
			if m.get("where", "empty") == "spawns": return "出生点变成%s" % m["ground"]
			var where: String = {"enemy_half": "敌人一侧", "near_deploy": "部署区附近"}.get(m.get("where", "empty"), "")
			return "%s %d 格空地变成%s" % [where, int(m.get("n", 1)), m["ground"]] if where != "" else "%d 格空地变成%s" % [int(m.get("n", 1)), m["ground"]]
		"ground_convert":
			var from: String = "、".join(m.get("from", []))
			var to: String = m.get("to", "")
			return "%s%s%s%s" % [{"enemy_half": "敌人一侧", "near_deploy": "部署区附近"}.get(m.get("where", ""), ""), ("%d 格" % int(m["n"])) if m.has("n") else "所有", from, ("变成" + to) if to != "" else "消失"]
		"hero_status":
			var who: String = m.get("target", "")
			var whon := "上场的怪物" if who == "all" else ("%s属性的怪物" % who.substr(6) if who.begins_with("$elem:") else _name(who))
			return "%s开局%s %d" % [whon, STATUS_NAME.get(m["status"], m["status"]), int(m.get("n", 1))]
		"hero_hp":
			return "%s开局血量 %d" % [_name(str(m.get("target", ""))), int(m.get("v", -1))]
		"param":
			return param_text(str(m["key"]), int(m.get("add", 0)))
		"hazard":
			return hazard_text(m)
		"no_bonus":
			return "没有附加目标"
		"bonus_mult":
			return "附加目标奖励 ×%d" % int(m.get("v", 2))
		"boss_boost":
			return "首领血量 +%d" % int(m.get("hp", 1))
		"boss_guest":
			if not m.has("id"): return "多来一只随机首领（从所有房子的首领里抽）"
			return "%s的「%s」也来了（两只首领都要打倒）" % [Expedition.ROOMS.get(str(m.get("house", "")), {}).get("name", "别的房子"), m.get("name", "首领")]
		"formation":
			return Deploy.text(str(m.get("v", "line")))
	return m["op"]

## 规则参数的一句话（data/battle_mods.json 的 params）
static func param_text(key: String, add: int) -> String:
	var t: String = Rules.MODS.get("params", {}).get(key, {}).get("text", key + " %+d")
	if t.contains("%+d"): return t % add
	if t.contains("%d"): return t % add
	return t

## 灾害的一句话：每轮 n 格炸弹雨（从第 2 轮起、每 2 轮）
static func hazard_text(m: Dictionary) -> String:
	var d := Rules.hazard_def(str(m.get("id", "")))
	var when := "每轮"
	var every := int(m.get("every", 1))
	if every > 1: when = "每 %d 轮" % every
	if int(m.get("from", 1)) > 1: when = "从第 %d 轮起%s" % [int(m["from"]), when]
	if str(d.get("on", "")) == "water":
		return "%s：%s冻住场上所有的水（锅炉旁边除外，提前一轮标出来）" % [d.get("name", m.get("id", "")), when]
	return "%s：%s落下 %d 处（提前一轮标出来）" % [d.get("name", m.get("id", "")), when, int(m.get("n", 1))]

static func shop_mod_text(e: Dictionary) -> String:
	var where := "本局之后每家商店" if e.get("scope", "room") == "run" else "本房间商店"
	if e.has("price_mult"): return "%s价格 ×%s" % [where, str(e["price_mult"])]
	if e.has("service_add"): return "%s服务价格 +%d" % [where, int(e["service_add"])]
	if e.has("slot_remove"): return "%s少 %d 个遗物格" % [where, int(e["slot_remove"])]
	return where

## 选项的结果符号（策划案 37 §3）：从效果积木推出一排小图标，给界面在文字之前先看到"得什么、丢什么"
## 返回 [[图标, 字, 色调], ...]，色调见 UIKit.GLYPH_COL
static func option_glyphs(o: Dictionary) -> Array:
	var out := []
	var seen := {}
	for e in o.get("effects", []):
		var g: Array = []
		match str(e.get("op", "")):
			"gold":
				if e.has("per_run"): g = ["coin", "？", "gold"]
				else:
					var v := int(e.get("v", 0))
					g = ["coin", "%+d" % v, "gold" if v > 0 else "bad"] if v != 0 else []
			"calm":
				var v := int(e.get("v", 0))
				g = ["calm", "%+d" % v, "good" if v > 0 else "bad"]
			"calm_set": g = ["calm", "=%d" % int(e.get("v", 0)), "good"]
			"relic":
				var tier := str(e.get("tier", ""))
				var t := str(Relics.RARITY_NAME.get(tier, "遗物")) if tier != "" else "遗物"
				if int(e.get("choices", 1)) > 1: t += " %d 选 1" % int(e["choices"])
				g = ["chest", t, "plum"]
			"relic_trade": g = ["chest", "以物换物", "plum"]
			"scar": g = ["crack", "伤痕", "bad"]
			"heal_scars": g = ["bandaid", "伤痕愈合", "good"]
			"bench": g = ["stop", "缺阵", "bad"]
			"next_battle": g = ["claw", "下一场有变", "dim"]
			"boss_battle", "chain": g = ["crown", "首领战有变", "dim"]
			"shop_mod": g = ["shop", "商店", "dim"]
			"story": g = ["moon", "往事", "good"]
			"bond": g = ["love", "羁绊", "good"]
			"bond_change": g = ["rival", "关系改变", "dim"]
			"xp": g = ["star", "+%d 经验" % int(e.get("v", 1)), "good"]
			"recruit": g = ["volunteer", "新伙伴", "good"]
		if g.is_empty() or seen.has(g[1]): continue
		seen[g[1]] = true
		out.append(g)
	return out
