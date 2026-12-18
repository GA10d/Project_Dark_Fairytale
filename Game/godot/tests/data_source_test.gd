extends Node
## 技能配置/元素矩阵的两份数据（工具目录 vs res://data 副本）：
## 1) 仓库里两份必须一模一样（改了一份忘了另一份会让游戏读到旧说明）；
## 2) 本地工具目录没更新（rev 旧、缺新怪物和新技能）时，游戏用自带的那份，不缺技能（画本里不出现"?"）；
## 3) 工具那份更新但缺某个技能时，从副本按 id 补上；
## 4) 每个技能池里的技能 id 在 Data 里都找得到。
## 运行：Godot --headless --path Game/godot res://tests/data_source_test.tscn

var fails := 0
var passes := 0

func _ready() -> void:
	run.call_deferred()

func ok(cond: bool, what: String) -> bool:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)
	return cond

func run() -> void:
	test_repo_copies_match()
	test_stale_tool()
	test_fill()
	test_pools_resolve()
	print("DATA_SOURCE_TEST pass=%d fail=%d" % [passes, fails])
	print("DATA_SOURCE_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

func _tool(rel: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join(rel).simplify_path()

func test_repo_copies_match() -> void:
	for pair in [[Data.TOOL_SKILLS, "res://data/skills.json"], [Data.TOOL_MATRIX, "res://data/matrix.json"]]:
		var t := _read(_tool(pair[0]))
		var p := _read(pair[1])
		if t.is_empty():
			print("SKIP 没有工具目录：", pair[0])
			continue
		ok(t == p, "%s 和 %s 不一样（rev %d / %d）：改技能/矩阵时两份要一起改、一起 rev+1" % [pair[0], pair[1], int(t.get("rev", 0)), int(p.get("rev", 0))])

func _ids(d: Dictionary, uid: String) -> Array:
	for u in d.get("units", []):
		if u["id"] == uid:
			return u["skills"].map(func(s): return s["id"])
	return []

func test_stale_tool() -> void:
	var packed := _read("res://data/skills.json")
	# 模拟 12-16 的旧工具表：rev 旧，发条兔只有 6 个技能，少了后来的怪物
	var stale: Dictionary = packed.duplicate(true)
	stale["rev"] = int(packed["rev"]) - 20
	stale["units"] = stale["units"].slice(0, 8)
	for u in stale["units"]:
		if u["id"] == "u_elec01":
			u["skills"] = u["skills"].filter(func(s): return not str(s["id"]).begins_with("n_"))
	ok(not Data.tool_is_newer(stale, packed), "旧 rev 的工具表不该被选中")
	ok(Data.tool_is_newer(packed.duplicate(true), packed), "rev 一样时用工具表（工具里改完就生效）")
	var newer: Dictionary = stale.duplicate(true)
	newer["rev"] = int(packed["rev"]) + 1
	ok(Data.tool_is_newer(newer, packed), "rev 新的工具表应该被选中")
	ok(Data.tool_is_newer(stale, {}), "没有副本时用工具表")
	ok(not Data.tool_is_newer({}, packed), "没有工具表时用副本")

func test_fill() -> void:
	var packed := _read("res://data/skills.json")
	var tool: Dictionary = packed.duplicate(true)
	tool["rev"] = int(packed["rev"]) + 1
	tool["units"] = tool["units"].slice(0, 8)
	for u in tool["units"]:
		if u["id"] == "u_elec01":
			u["skills"] = u["skills"].filter(func(s): return not str(s["id"]).begins_with("n_"))
			u["skills"][0]["effect"] = "工具里改过的说明"
	var want := _ids(packed, "u_elec01")
	var added := Data.fill_missing_skills(tool, packed)
	ok(added > 0, "应该补了东西")
	ok(tool["units"].size() == packed["units"].size(), "单位补齐：%d / %d" % [tool["units"].size(), packed["units"].size()])
	var got := _ids(tool, "u_elec01")
	for id in want:
		ok(id in got, "发条兔补回技能 " + id)
	for u in tool["units"]:
		if u["id"] == "u_elec01":
			ok(u["skills"][0]["effect"] == "工具里改过的说明", "工具里改过的技能不被副本覆盖")
	ok(Data.fill_missing_skills(tool, packed) == 0, "补过一次后再补是 0")

func test_pools_resolve() -> void:
	var pools := _read("res://data/skill_pools.json")
	for kind in pools.get("units", {}):
		for e in pools["units"][kind].get("skills", []):
			var found := false
			for s in Data.skills_of(kind):
				if s["id"] == e["id"]:
					found = true
			ok(found, "技能池 %s 的 %s 在技能配置里找不到" % [kind, e["id"]])
	ok(Data.source.begins_with("工具") or Data.source.begins_with("副本"), "source=" + Data.source)
