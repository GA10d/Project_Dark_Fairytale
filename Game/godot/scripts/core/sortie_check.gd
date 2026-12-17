class_name SortieCheck
extends RefCounted
## 出征第 ③ 步"全队检查"的计算（策划案 12 第 2.4、4.5 节）：心力曲线、反应覆盖、警告。纯数据。
## team = {kind: [占槽技能 id]}（按出发顺序的字典）

const ATTACK_STATUS := {"火": "燃烧", "水": "潮湿", "毒": "中毒"}

static func name_of(kind: String) -> String:
	return Profile.DB.get("names", {}).get(kind, kind)

static func _skills(kind: String, ids: Array) -> Array:
	var out := []
	for sid in Profile.expand(kind, ids):
		var s := Profile.skill_info(kind, sid)
		if not s.is_empty(): out.append(s)
	return out

static func is_free(s: Dictionary) -> bool:
	if s.get("kind") == "被动": return false
	return s.get("kind") == "普攻" or s.get("cost") != "心力" or int(s.get("costAmount", 0)) == 0

## {"free": n, 1: n, 2: n, 3: n}（只算占槽技能，被动不算）
static func heart_curve(team: Dictionary) -> Dictionary:
	var out := {"free": 0, 1: 0, 2: 0, 3: 0}
	for k in team:
		for sid in team[k]:
			var s := Profile.skill_info(k, sid)
			if s.is_empty() or s.get("kind") == "被动": continue
			if is_free(s): out["free"] += 1
			else:
				var c := clampi(int(s.get("costAmount", 0)), 1, 3)
				out[c] += 1
	return out

## 队伍能打出的攻击元素、能造出的地面和状态
static func _supply(team: Dictionary) -> Dictionary:
	var els := {}
	var grounds := {}
	var states := {}
	for k in team:
		if Rules.unit_has_prop(_probe(k, team[k]), "conductor"): states["导体"] = true
		for s in _skills(k, team[k]):
			var el := Data.elem_of(s.get("tag", ""))
			if el != "": els[el] = true
			var g := Data.tag(s.get("ground", ""))
			if g != "": grounds[g] = true
	for el in els:
		if ATTACK_STATUS.has(el): states[ATTACK_STATUS[el]] = true
	# 转化产物只推一层（攻击 × 已有地面），避免组合爆炸
	var extra := {}
	for row in Rules.DB.get("ground_reactions", []):
		if not els.has(row["el"]) or str(row.get("to", "")) == "": continue
		for g in _row_grounds(row):
			if grounds.has(g): extra[row["to"]] = true
	for g in extra: grounds[g] = true
	return {"els": els, "grounds": grounds, "states": states}

## 一个带着这套配装的假单位（只用来查被动给的属性）
static func _probe(kind: String, ids: Array) -> GState.GUnit:
	var u := GState.GUnit.new()
	u.kind = kind
	u.loadout = Profile.expand(kind, ids)
	return u

static func _row_grounds(row: Dictionary) -> Array:
	if row.has("ground"):
		return row["ground"] if row["ground"] is Array else [row["ground"]]
	var out := []
	if row.has("ground_prop"):
		for g in Rules.TPROPS:
			if Rules.TPROPS[g].has(row["ground_prop"]): out.append(g)
	return out

## 反应覆盖：[{name, el, mark}]，mark 2 = ●（两边都齐）、1 = ◐（只有攻击这边）、0 = ○；按 ● ◐ ○ 排序
static func coverage(team: Dictionary) -> Array:
	var sup := _supply(team)
	var els: Dictionary = sup["els"]
	var grounds: Dictionary = sup["grounds"]
	var states: Dictionary = sup["states"]
	var rows := []
	var seen := {}
	for row in Rules.DB.get("ground_reactions", []):
		var nm: String = "爆炸" if row.get("special", "") == "explode" else str(row.get("react", ""))
		if nm == "" or seen.has(nm): continue
		seen[nm] = true
		var mark := 0
		if els.has(row["el"]):
			mark = 1
			for g in _row_grounds(row):
				if grounds.has(g): mark = 2
		rows.append({"name": nm, "el": row["el"], "mark": mark})
	# 单位反应：攻击打到带状态的单位
	for u in [["灭火", "水", "燃烧"], ["蒸发", "火", "潮湿"], ["导电", "电", "潮湿"], ["毒爆", "毒", "中毒"]]:
		var mark := 0
		if els.has(u[1]):
			mark = 2 if states.has(u[2]) or (u[0] == "导电" and (states.has("导体") or grounds.has("水洼"))) else 1
		rows.append({"name": u[0], "el": u[1], "mark": mark})
	var order := []
	for i in rows.size(): order.append(i)
	order.sort_custom(func(a, b):
		if rows[a]["mark"] != rows[b]["mark"]: return rows[a]["mark"] > rows[b]["mark"]
		return a < b)
	return order.map(func(i): return rows[i])

## 警告文字（不阻止出发）
static func warnings(team: Dictionary, prof: Profile = null) -> Array:
	var out := []
	var big := 0
	for k in team:
		var nm := name_of(k)
		var ids: Array = team[k]
		var passives := 0
		var free := false
		for sid in ids:
			var s := Profile.skill_info(k, sid)
			if s.get("kind") == "被动": passives += 1
			elif is_free(s): free = true
			if s.get("cost") == "心力" and int(s.get("costAmount", 0)) >= 3: big += 1
		if not free and passives < ids.size(): out.append("%s没有免费技能：心力不够时可能没事做" % nm)
		if passives == ids.size() and ids.size() > 0: out.append("%s没有能主动用的技能" % nm)
		elif passives == ids.size() - 1 and ids.size() > 1: out.append("%s只有 1 个能主动用的技能" % nm)
		for e in Profile.pool(k):
			var w: String = e.get("missing_warn", "")
			if w == "" or ids.has(e["id"]): continue
			if prof and not prof.unlocked(k).has(e["id"]): continue
			out.append(w)
	if big >= 4: out.append("大招很多：每轮只回 %d 点心力" % Rules.param("heart_per_turn"))
	if not coverage(team).any(func(r): return r["mark"] == 2): out.append("这支队伍自己做不出连锁反应")
	return out

## 一个技能会引发的反应名（按它的攻击元素和生成的地面）
static func reactions_of(kind: String, s: Dictionary) -> Array:
	var out := []
	if s.is_empty(): return out
	var team := {kind: [s.get("id", "")]}
	for r in coverage(team):
		if r["mark"] == 2 or (r["mark"] == 1 and r["el"] == Data.elem_of(s.get("tag", ""))):
			if not out.has(r["name"]): out.append(r["name"])
	return out
