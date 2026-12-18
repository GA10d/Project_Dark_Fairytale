extends Node
## 读取技能配置和元素矩阵。工具目录里的数据和 res://data 里的副本谁的 rev 新就用谁（一样新时用工具的：
## 在工具里改完、存盘 rev +1，重开游戏就生效）。本地工具目录没 git pull 时 rev 旧，就不会把新技能盖掉；
## 选中的那份缺了另一份里有的单位/技能，按 id 补上，所以技能表里永远不会少技能（画本里就不会出现"?"）。

const TOOL_SKILLS := "../../工具/怪物技能配置/data/技能配置.json"
const TOOL_MATRIX := "../../工具/元素反应矩阵/data/元素反应.json"

## 单位 id "u_xxx" -> 种类名 "xxx"（技能配置里加新单位不用改代码）
static func kind_of_id(id: String) -> String:
	return id.substr(2) if id.begins_with("u_") else ""


var units := {}        # kind -> unit dict（含 skills）
var tag_names := {}    # tag id -> 名字
var source := ""

func _ready() -> void:
	var skills := _load_json(TOOL_SKILLS, "res://data/skills.json")
	var matrix := _load_json(TOOL_MATRIX, "res://data/matrix.json", false)
	for e in matrix.get("elements", []):
		for t in e.get("tags", []):
			tag_names[t["id"]] = t["name"]
	for u in skills.get("units", []):
		var kind: String = kind_of_id(u["id"])
		if kind != "":
			units[kind] = u

## 读两份数据，挑 rev 新的那份（一样新用工具的），再把缺的单位/技能从另一份按 id 补上。
## fill=false 只挑不补（元素矩阵）。source：用的是哪份，后面带"+补"表示补过。
func _load_json(tool_rel: String, fallback: String, fill := true) -> Dictionary:
	var p := ProjectSettings.globalize_path("res://").path_join(tool_rel).simplify_path()
	var packed := _read_json(fallback)
	var tool := _read_json(p) if FileAccess.file_exists(p) else {}
	var use_tool := tool_is_newer(tool, packed)
	var picked := tool if use_tool else packed
	var src := "工具" if use_tool else "副本"
	if not tool.is_empty() and not use_tool:
		push_warning("工具目录里的数据比游戏自带的旧（rev %d < %d），用自带的：%s" % [int(tool.get("rev", 0)), int(packed.get("rev", 0)), p])
	if fill and not tool.is_empty():
		var added := fill_missing_skills(picked, packed if use_tool else tool)
		if added > 0:
			src += "+补"
			push_warning("技能配置缺 %d 个单位/技能，已从另一份补上" % added)
	if fill:
		source = src
	if picked.is_empty():
		push_error("读不到数据：" + fallback)
	return picked

func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

## 用不用工具那份：工具有数据，且 rev 不比自带的旧（一样新算工具的）。
static func tool_is_newer(tool: Dictionary, packed: Dictionary) -> bool:
	if tool.is_empty(): return false
	if packed.is_empty(): return true
	return int(tool.get("rev", 0)) >= int(packed.get("rev", 0))

## 把 other 里有、base 里没有的单位（按 id）和技能（按单位 + 技能 id）补进 base。返回补了几个。
static func fill_missing_skills(base: Dictionary, other: Dictionary) -> int:
	if other.is_empty():
		return 0
	if not base.get("units") is Array:
		base["units"] = []
	var by_id := {}
	for u in base["units"]:
		by_id[str(u.get("id", ""))] = u
	var added := 0
	for ou in other.get("units", []):
		var uid := str(ou.get("id", ""))
		if not by_id.has(uid):
			var nu: Dictionary = ou.duplicate(true)
			base["units"].append(nu)
			by_id[uid] = nu
			added += 1
			continue
		var bu: Dictionary = by_id[uid]
		if not bu.get("skills") is Array:
			bu["skills"] = []
		var have := {}
		for sk in bu["skills"]:
			have[str(sk.get("id", ""))] = true
		for sk in ou.get("skills", []):
			if not have.has(str(sk.get("id", ""))):
				bu["skills"].append(sk.duplicate(true))
				added += 1
	return added

func tag(id) -> String:
	if id == null or str(id) == "":
		return ""
	return tag_names.get(str(id), "")

## 元素攻击 tag -> 元素字
func elem_of(id) -> String:
	match tag(id):
		"火攻": return "火"
		"水攻": return "水"
		"毒攻": return "毒"
		"电攻": return "电"
		"风攻": return "风"
		"草攻": return "草"
		"霜攻": return "霜"
		"蜡攻": return "蜡"
	return ""

func unit_def(kind: String) -> Dictionary:
	return units.get(kind, {})

func skills_of(kind: String) -> Array:
	return unit_def(kind).get("skills", [])

## 先找同名技能，没有再按前缀找（旧调用写的是简称）
func skill(kind: String, sname: String, exact := false) -> Dictionary:
	for s in skills_of(kind):
		if s["name"] == sname: return s
	if exact: return {}
	for s in skills_of(kind):
		if str(s["name"]).begins_with(sname): return s
	return {}

func hits_of(s: Dictionary) -> Array:
	var h = s.get("hits", [])
	if h is Array and h.size() > 0:
		return h
	return [int(s.get("damage", 0))]
