class_name Progression
## 新存档的渐进解锁（策划案 34，D103）：新存档只有初始 4 只怪物的元素，
## 每攒几夜（算出征的局），梦里多出 1~2 个进阶机制（风、草、霜、蜡、被包围……）。数据在 data/run/progression.json。
##
## 局外：Profile.nights + 名册 → open_for() = 开放的机制 id 列表，出发时写进 run.meta_info.mechs。
## 局内：locked(run) = 这一局还没开放的机制；meta_info 里没有 mechs（测试、bot、老存档、阶梯全开）= 全开，
## 所以不碰任何已有的随机流和指纹。各个抽取的地方（门、地图、敌人、Boss、词缀、修正、事件、遗物）调 *_ok 过滤，
## 筛空了退回不筛（不重画地图，D103）。

const PATH := "res://data/run/progression.json"
static var DB: Dictionary = _read(PATH)
## 开发 / 截图：--unlock=all 时一切全开
static var force_all := false

static func _read(p: String) -> Dictionary:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null: return {}
	var v = JSON.parse_string(f.get_as_text())
	return v if v is Dictionary else {}

# ================================================================ 阶梯（局外）
## 机制 id，按阶梯顺序
static func mech_ids() -> Array:
	var out := []
	for st in DB.get("ladder", []):
		for m in st.get("mechs", []):
			if not out.has(m): out.append(m)
	for m in DB.get("mechs", {}):
		if not out.has(m): out.append(m)
	return out

static func mech(id: String) -> Dictionary:
	return DB.get("mechs", {}).get(id, {})

static func mech_name(id: String) -> String:
	return str(mech(id).get("name", id))

## 第几夜起开放（不在阶梯里 = 0）
static func after_of(id: String) -> int:
	for st in DB.get("ladder", []):
		if st.get("mechs", []).has(id): return int(st.get("after", 0))
	return 0

## 阶梯走完要几夜
static func full_nights() -> int:
	var n := 0
	for st in DB.get("ladder", []): n = maxi(n, int(st.get("after", 0)))
	return n

## 这个元素归哪个机制管（基础元素 / 没人管 = ""）
static func mech_of_element(el: String) -> String:
	if el == "": return ""
	for id in DB.get("mechs", {}):
		if str(mech(id).get("element", "")) == el: return id
	return ""

## 攒了 nights 夜、名册是 roster 时开放的机制（按阶梯顺序）
static func open_for(nights: int, roster: Array) -> Array:
	var have := {}
	for id in mech_ids():
		if after_of(id) <= nights: have[id] = true
	if DB.get("monster_brings_element", true):
		for k in roster:
			var m := mech_of_element(Relics.UNIT_ELEM.get(k, ""))
			if m != "": have[m] = true
	return mech_ids().filter(func(id): return have.has(id))

static func complete(open: Array) -> bool:
	return mech_ids().all(func(id): return open.has(id))

## 下一步：{after, mechs: [还没开放的]}；走完了 = {}
static func next_step(nights: int, open: Array) -> Dictionary:
	var best := {}
	for st in DB.get("ladder", []):
		var a := int(st.get("after", 0))
		if a <= nights: continue
		var rest: Array = st.get("mechs", []).filter(func(m): return not open.has(m))
		if rest.is_empty(): continue
		if best.is_empty() or a < int(best["after"]): best = {"after": a, "mechs": rest}
	return best

## 房子要哪些机制（element / element2 里的进阶元素）
static func house_needs(t: String) -> Array:
	var r: Dictionary = Expedition.ROOMS.get(t, {})
	var out := []
	for key in ["element", "element2"]:
		var m := mech_of_element(str(r.get(key, "")))
		if m != "" and not out.has(m): out.append(m)
	return out

## 新开放的机制带来的房子名（结算栏："阁楼、客厅的门开了"）
static func houses_opened(before: Array, after: Array) -> Array:
	var out := []
	var types: Array = Expedition.ROOMS.keys()
	types.sort()
	for t in types:
		var r: Dictionary = Expedition.ROOMS[t]
		if not r.get("mvp", false) or r.get("secret", false): continue
		var need := house_needs(t)
		if need.all(func(m): return after.has(m)) and not need.all(func(m): return before.has(m)):
			out.append(str(r.get("name", t)))
	return out

## 结算栏用：这一局出发时开放的 before → 回家后开放的 after。{new: [机制 id], houses: [房子名], next: next_step, secret: 故障房刚开放}
static func settle_info(before: Array, after: Array, nights: int) -> Dictionary:
	var new := after.filter(func(m): return not before.has(m))
	return {"new": new, "houses": houses_opened(before, after), "next": next_step(nights, after),
		"secret": DB.get("secret_after_all", false) and complete(after) and not complete(before)}

# ================================================================ 这一局（局内）
## 这一局还没开放的机制；空 = 全开
static func locked(run: RunState) -> Array:
	if force_all or run == null or not run.meta_info.has("mechs"): return []
	var have: Array = run.meta_info["mechs"]
	return mech_ids().filter(func(m): return not have.has(m))

## 机制表里任一个字段命中
static func _hit(lk: Array, field: String, v: String) -> String:
	if v == "": return ""
	for id in lk:
		var x = mech(id).get(field, [])
		if (x is Array and x.has(v)) or (x is String and x == v): return id
	return ""

static func element_ok(run: RunState, el: String) -> bool:
	return _hit(locked(run), "element", el) == ""

static func ground_ok(run: RunState, g: String) -> bool:
	return _hit(locked(run), "ground", g) == ""

static func hazard_ok(run: RunState, id: String) -> bool:
	return _hit(locked(run), "hazards", id) == ""

static func formation_ok(run: RunState, f: String) -> bool:
	return _hit(locked(run), "formations", f) == ""

static func house_ok(run: RunState, t: String) -> bool:
	var lk := locked(run)
	return lk.is_empty() or not house_needs(t).any(func(m): return lk.has(m))

## 敌人：看它自己的元素（技能配置里单位的 element）
static func kind_ok(run: RunState, kind: String) -> bool:
	return element_ok(run, str(Data.unit_def(kind).get("element", "")))

static func boss_ok(run: RunState, b: Dictionary) -> bool:
	if not kind_ok(run, str(b.get("kind", ""))): return false
	for p in b.get("partners", []):
		if not kind_ok(run, str(p)): return false
	return true

static var _legend := {}
static func _ground_of(ch: String) -> String:
	if _legend.is_empty(): _legend = Levels.legend.get("ground", {})
	return str(_legend.get(ch, ""))

## 地图模板：地形字符、自带的灾害、开局站位
static func map_ok(run: RunState, m: Dictionary) -> bool:
	var lk := locked(run)
	if lk.is_empty(): return true
	if _hit(lk, "formations", str(m.get("formation", "line"))) != "": return false
	for h in m.get("hazards", []):
		if _hit(lk, "hazards", str(h.get("id", ""))) != "": return false
	var seen := {}
	for row in m.get("map", []):
		for ch in str(row):
			if seen.has(ch): continue
			seen[ch] = true
			if _hit(lk, "ground", _ground_of(ch)) != "": return false
	return true

## 精英词缀：留下的地形、死后的地形、免疫的元素
static func affix_ok(run: RunState, id: String) -> bool:
	var lk := locked(run)
	if lk.is_empty(): return true
	var a: Dictionary = Rules.AFFIX.get(id, {})
	for g in a.get("trail", []):
		if _hit(lk, "ground", str(g)) != "": return false
	if _hit(lk, "ground", str(a.get("on_death", {}).get("ground", ""))) != "": return false
	for el in a.get("immune", []):
		if _hit(lk, "element", str(el)) != "": return false
	return true

## 房间修正 / 噩梦修正
static func mod_ok(run: RunState, md: Dictionary) -> bool:
	var lk := locked(run)
	if lk.is_empty(): return true
	if _hit(lk, "ground", str(md.get("start_ground", {}).get("ground", ""))) != "": return false
	if _hit(lk, "formations", str(md.get("formation", ""))) != "": return false
	return needs_of(md.get("ops", [])).all(func(m): return not lk.has(m))

## 遗物：带的元素都开放了
static func relic_ok(id: String, run: RunState) -> bool:
	var lk := locked(run)
	if lk.is_empty(): return true
	var d := Relics.def(id)
	for el in d.get("element", []):
		if _hit(lk, "element", str(el)) != "": return false
	for el in d.get("requires", {}).get("elements", []):
		if _hit(lk, "element", str(el)) != "": return false
	return true

## 事件：任一个普通选项（不要求带某只怪物的）用到没开放的机制，整个事件先不出现
static var _ev_needs := {}
static func event_needs(ev: Dictionary) -> Array:
	var id := str(ev.get("id", ""))
	if id != "" and _ev_needs.has(id): return _ev_needs[id]
	var out := []
	for o in ev.get("options", []):
		if o.get("requires", []).any(func(r): return str(r.get("k", "")) == "team_has_unit"): continue
		for m in needs_of(o.get("effects", [])):
			if not out.has(m): out.append(m)
	if id != "": _ev_needs[id] = out
	return out

static func event_ok(run: RunState, ev: Dictionary) -> bool:
	var lk := locked(run)
	return lk.is_empty() or not event_needs(ev).any(func(m): return lk.has(m))

## 一段效果 / 修正数据用到哪些机制：地形名、灾害 id、站位、遗物 tags 里的元素、加的敌人 / 招募的怪物的元素、$elem:X
static func needs_of(v) -> Array:
	var out := []
	_walk(v, out)
	return out

static func _add(out: Array, id: String) -> void:
	if id != "" and not out.has(id): out.append(id)

static func _walk(v, out: Array) -> void:
	var all := mech_ids()
	if v is Array:
		for x in v: _walk(x, out)
	elif v is Dictionary:
		match str(v.get("op", "")):
			"hazard": _add(out, _hit(all, "hazards", str(v.get("id", ""))))
			"formation": _add(out, _hit(all, "formations", str(v.get("v", ""))))
			"relic":
				for t in v.get("tags", []): _add(out, _hit(all, "element", str(t)))
			"enemy_add", "recruit":
				var k := str(v.get("kind", ""))
				if not k.begins_with("$"):
					_add(out, _hit(all, "element", str(Data.unit_def(k).get("element", ""))))
					_add(out, mech_of_element(Relics.UNIT_ELEM.get(k, "")))
		for key in v:
			if key in ["text", "preview", "_note", "name"]: continue
			_walk(v[key], out)
	elif v is String:
		var s: String = v
		if s.begins_with("$elem:"): _add(out, _hit(all, "element", s.substr(6)))
		else: _add(out, _hit(all, "ground", s))

## 池子过滤：筛空了退回原池（不重画地图、不让一局卡住）
static func keep(pool: Array, ok: Callable) -> Array:
	var out := pool.filter(ok)
	return out if out.size() else pool

# ================================================================ 技能（局外）
## 一个我方技能用到的进阶元素对应的机制（tag / ground 的元素）
static func skill_needs(kind: String, sid: String) -> Array:
	var out := []
	for s in Data.skills_of(kind):
		if str(s.get("id", "")) != sid: continue
		for key in ["tag", "ground"]:
			var t := Data.tag(s.get(key, ""))
			if t == "": t = str(s.get(key, ""))
			_add(out, _hit(mech_ids(), "ground", t))
			_add(out, mech_of_element(_elem_of_tag_name(t)))
	return out

static var _tag_elem := {}
static func _elem_of_tag_name(t: String) -> String:
	if _tag_elem.is_empty():
		var f := FileAccess.open("res://data/matrix.json", FileAccess.READ)
		var mx = JSON.parse_string(f.get_as_text()) if f else {}
		if mx is Dictionary:
			for e in mx.get("elements", []):
				for tg in e.get("tags", []): _tag_elem[str(tg.get("name", ""))] = str(e.get("name", ""))
	return str(_tag_elem.get(t, ""))
