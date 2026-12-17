extends Node
## 读取技能配置和元素矩阵。优先读工具目录里的最新数据（在工具里改完，重开游戏就生效），找不到时用 res://data 里的副本。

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
	var matrix := _load_json(TOOL_MATRIX, "res://data/matrix.json")
	for e in matrix.get("elements", []):
		for t in e.get("tags", []):
			tag_names[t["id"]] = t["name"]
	for u in skills.get("units", []):
		var kind: String = kind_of_id(u["id"])
		if kind != "":
			units[kind] = u

func _load_json(tool_rel: String, fallback: String) -> Dictionary:
	var p := ProjectSettings.globalize_path("res://").path_join(tool_rel).simplify_path()
	var path := p if FileAccess.file_exists(p) else fallback
	source = "工具" if path == p else "副本"
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("读不到数据：" + path)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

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
