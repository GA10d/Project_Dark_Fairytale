class_name RunShop
extends RefCounted
## 商店节点（14 §5.2）：遗物格（2 个通用、1 个房间主题、1 个队伍专属，倾向"遗物"时多 1 个通用）、特价、
## 服务（买安稳度、包扎）、卖遗物、刷新。纯规则，界面在 scripts/run/run_screen.gd。
##
## 随机是无状态的：第 n 次刷新用键 shop/{房间}/{n}，读档、反复打开都是同一批货（14 §6.3）。
## 价格修正（房间修正"吝啬的房东"、事件）相乘以后向上取整到 5。

static func cfg() -> Dictionary:
	return Expedition.ECON.get("shop", {})

static func _ceil5(x: float) -> int:
	return int(ceil(x / 5.0 - 0.0001)) * 5

## 价格倍率：房间修正 × 本房间事件 × 本局事件
static func mult(run: RunState) -> float:
	var m := float(Expedition.mod_def(run.room().get("mod", "")).get("shop_mult", 1.0))
	m *= float(run.shop_mods["room"].get(str(run.room_index), {}).get("price_mult", 1.0))
	m *= float(run.shop_mods["run"].get("price_mult", 1.0))
	m *= maxf(0.05, 1.0 + float(run.run_params.get("price_pct", 0)) / 100.0)     # 价格没填（26 §6）
	m *= maxf(0.05, 1.0 + float(Ascension.of(run, "price_pct")) / 100.0)      # 长夜 5：夜市涨价（32）
	return m

static func service_add(run: RunState) -> int:
	return int(run.shop_mods["room"].get(str(run.room_index), {}).get("service_add", 0)) + int(run.shop_mods["run"].get("service_add", 0))

static func slot_types(run: RunState) -> Array:
	var slots: Array = cfg().get("slots", ["general", "general", "theme", "special"]).duplicate()
	if run.room().get("bias", "") == "relic": slots.append("general")
	var rm := int(run.shop_mods["room"].get(str(run.room_index), {}).get("slot_remove", 0)) + int(run.shop_mods["run"].get("slot_remove", 0))
	for i in mini(rm, slots.size() - 1): slots.pop_back()
	return slots

static func relic_price(run: RunState, id: String, sale: bool) -> int:
	return _ceil5(Relics.price(id) * mult(run) * (float(cfg().get("sale", 0.5)) if sale else 1.0))

# ================================================================ 开店、刷新
static func open(run: RunState) -> void:
	var ri := run.room_index
	var types := slot_types(run)
	var r := RunSeed.rng(run.seed_value, "shop/%d/0" % ri)
	var ids := Relics.offer(run, ri + 1, run.team, types, str(Expedition.room_def(run).get("element", "")), false, r)
	var slots := []
	for i in types.size():
		slots.append({"type": types[i], "id": ids[i] if i < ids.size() else "", "sale": false, "sold": false})
	# 特价：通用格里随机 1 件半价
	var gen := []
	for i in slots.size():
		if slots[i]["type"] == "general" and slots[i]["id"] != "" and i < 2: gen.append(i)
	if gen.size(): slots[gen[r.randi_range(0, gen.size() - 1)]]["sale"] = true
	run.shop = {"room": ri, "slots": slots, "refreshes": 0, "calm_bought": 0, "bandaged": []}
	run.phase = "shop"

static func refresh_price(run: RunState) -> int:
	return _ceil5((int(cfg().get("refresh_price", 15)) + int(cfg().get("refresh_step", 10)) * int(run.shop.get("refreshes", 0))) * mult(run))

## 刷新：只换没卖掉的遗物格，买走的格子不补
static func can_refresh(run: RunState) -> bool:
	return run.gold >= refresh_price(run) and run.shop["slots"].any(func(s): return not s["sold"])

static func refresh(run: RunState) -> bool:
	if not can_refresh(run): return false
	Expedition.spend(run, refresh_price(run))
	run.shop["refreshes"] = int(run.shop["refreshes"]) + 1
	var open_i := []
	for i in run.shop["slots"].size():
		if not run.shop["slots"][i]["sold"]: open_i.append(i)
	var types := open_i.map(func(i): return run.shop["slots"][i]["type"])
	var r := RunSeed.rng(run.seed_value, "shop/%d/%d" % [run.room_index, run.shop["refreshes"]])
	var ids := Relics.offer(run, run.room_index + 1, run.team, types, str(Expedition.room_def(run).get("element", "")), false, r)
	for k in open_i.size():
		run.shop["slots"][open_i[k]]["id"] = ids[k] if k < ids.size() else ""
	return true

# ================================================================ 买卖
static func slot_price(run: RunState, i: int) -> int:
	var s: Dictionary = run.shop["slots"][i]
	return relic_price(run, s["id"], s["sale"])

static func can_buy(run: RunState, i: int) -> bool:
	var s: Dictionary = run.shop["slots"][i]
	return s["id"] != "" and not s["sold"] and run.gold >= slot_price(run, i)

static func buy(run: RunState, i: int) -> bool:
	if not can_buy(run, i): return false
	Expedition.spend(run, slot_price(run, i))
	run.add(run.shop["slots"][i]["id"])
	run.shop["slots"][i]["sold"] = true
	run.stats["relics_bought"] = int(run.stats.get("relics_bought", 0)) + 1
	return true

## 买安稳度：40 起，本局每买一次 +20；每家店最多 2 次；满了不能买
static func calm_price(run: RunState) -> int:
	return _ceil5((int(cfg().get("calm_price", 40)) + int(cfg().get("calm_step", 20)) * run.calm_buys + service_add(run)) * mult(run))

static func calm_why(run: RunState) -> String:
	if int(run.shop.get("calm_bought", 0)) >= int(cfg().get("calm_per_shop", 2)): return "这家店卖完了"
	if run.calm >= run.calm_max(): return "安稳度已满"
	if run.gold < calm_price(run): return "金币不够"
	return ""

static func buy_calm(run: RunState) -> bool:
	if calm_why(run) != "": return false
	Expedition.spend(run, calm_price(run))
	run.calm_buys += 1
	run.shop["calm_bought"] = int(run.shop["calm_bought"]) + 1
	Expedition.gain_calm(run, 1)
	return true

## 包扎：去掉 1 只怪物的全部伤痕；每家店每只 1 次
static func bandage_price(run: RunState) -> int:
	return _ceil5((int(cfg().get("bandage_price", 25)) + service_add(run)) * mult(run))

static func bandage_why(run: RunState, kind: String) -> String:
	if int(run.scars.get(kind, 0)) <= 0: return "没有伤痕"
	if run.shop.get("bandaged", []).has(kind): return "这家店已经包扎过它"
	if run.gold < bandage_price(run): return "金币不够"
	return ""

static func bandage(run: RunState, kind: String) -> bool:
	if bandage_why(run, kind) != "": return false
	Expedition.spend(run, bandage_price(run))
	run.scars.erase(kind)
	run.shop["bandaged"].append(kind)
	return true

## 卖遗物：约买价的 1/3；契约和事件给的不能卖
## 重修（14 §5.5、24）：撤销最近一次升级，用同一组三张卡重选。每家店 1 次
static func respec_price(run: RunState) -> int:
	return _ceil5((int(cfg().get("respec_price", 30)) + service_add(run)) * mult(run))

static func respec_why(run: RunState) -> String:
	if run.lv_hist.is_empty(): return "这一局还没有升过级"
	if run.shop.get("respec", false): return "这家店已经重修过"
	if run.gold < respec_price(run): return "金币不够"
	return ""

static func respec(run: RunState) -> bool:
	if respec_why(run) != "": return false
	Expedition.spend(run, respec_price(run))
	run.shop["respec"] = true
	return Bonds.respec(run)

static func sell_price(id: String) -> int:
	return int(cfg().get("sell", {}).get(Relics.def(id).get("rarity", ""), 0))

static func sellable(run: RunState) -> Array:
	return run.relics.filter(func(id): return sell_price(id) > 0)

static func sell(run: RunState, id: String) -> bool:
	if not run.relics.has(id) or sell_price(id) <= 0: return false
	run.remove(id)
	Expedition.add_gold(run, sell_price(id))
	return true

static func leave(run: RunState) -> void:
	run.shop = {}
	Expedition.advance(run)
