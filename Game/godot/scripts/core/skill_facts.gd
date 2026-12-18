class_name SkillFacts
extends RefCounted
## 技能的要点（配技能的对比行、升级卡的前后对比用，12 §2.3）：类型、消耗、选点、射程、范围、伤害、元素、推拉、生成地面、会引发的反应。
## sk 可以是 Rules.mod_skill 改过的技能（强化 / 升级以后），数字跟着变。

## [键, 显示名]
const ROWS := [["kind", "类型"], ["cost", "消耗"], ["select", "选点"], ["reach", "射程"], ["area", "范围"], ["dmg", "伤害"],
	["el", "元素"], ["push", "推拉"], ["ground", "生成"], ["react", "会引发"]]
## 数字越大越好的键（↑ 绿色）；消耗越小越好
const MORE_IS_BETTER := ["reach", "area", "dmg", "push"]

static func of(kind: String, sk: Dictionary) -> Dictionary:
	if sk.is_empty(): return {}
	var o := {"kind": str(sk.get("kind", ""))}
	if sk.get("kind") == "被动":
		o["cost"] = "常驻"
		return o
	o["cost"] = 0 if SortieCheck.is_free(sk) else int(sk.get("costAmount", 0))
	var mode: String = sk.get("target", {}).get("mode", "格子")
	var tp := str(sk.get("type", ""))
	o["select"] = tp if tp not in ["", "无"] else mode
	if mode == "格子":
		var r := 0
		for p in sk.get("target", {}).get("cells", []): r = maxi(r, absi(int(p[0])) + absi(int(p[1])))
		if r > 0: o["reach"] = r
	var cells: Array = sk.get("area", {}).get("cells", [])
	if cells.size() > 0: o["area"] = cells.size()
	var hits: Array = Data.hits_of(sk)
	var total := 0
	for h in hits: total += int(h)
	if total > 0: o["dmg"] = total if hits.size() <= 1 else "+".join(hits.filter(func(x): return int(x) > 0).map(func(x): return str(int(x))))
	var el := Data.elem_of(sk.get("tag", ""))
	if el != "": o["el"] = el
	var push := 0
	var pull := false
	for c in cells:
		var mv := str(c.get("move", ""))
		if mv == "": continue
		push = maxi(push, int(c.get("dist", 1)))
		if mv in ["后", "向中心", "拉"]: pull = true
	if push > 0: o["push"] = ("拉 %d" if pull else "推 %d") % push
	var g := Data.tag(sk.get("ground", ""))
	if g != "": o["ground"] = g
	var rs := SortieCheck.reactions_of(kind, sk)
	if not rs.is_empty(): o["react"] = "、".join(rs)
	return o

static func show(key: String, v) -> String:
	if v == null or str(v) == "—": return "—"
	match key:
		"cost":
			if v is String: return v
			return "免费" if int(v) == 0 else "%d♥" % int(v)
		"reach": return "%d 格" % int(v)
		"area": return "%d 格" % int(v)
	return str(v)

## 变化的箭头和颜色：[" ↑", 绿] / [" ↓", 红]；不是数字就没有箭头，用亮色
static func arrow(key: String, a, b) -> Array:
	var na = _num(a)
	var nb = _num(b)
	if na == null or nb == null or na == nb: return ["", Color(1.0, 0.9, 0.6)]
	var up: bool = nb > na
	var good := up if key in MORE_IS_BETTER else (not up if key == "cost" else up)
	return [" ↑" if up else " ↓", Color(0.55, 1.0, 0.65) if good else Color(1.0, 0.55, 0.5)]

static func _num(v):
	if v is int or v is float: return float(v)
	var s := str(v)
	if s == "免费": return 0.0
	if s.begins_with("推 ") or s.begins_with("拉 "): return float(s.substr(2))
	if "+" in s:
		var t := 0.0
		for p in s.split("+"): t += float(p)
		return t
	return null
