extends Node
## 把技能演示 / 被动 / 遗物 / 技能强化的演示场景离线搜好，写进 data/demo_scenes.json（策划案 39 §2）。
## 改了规则、技能、遗物以后重跑；demo_test 会检查表是不是过期了。
## 运行：Godot --headless --path Game/godot res://tests/demo_bake.tscn [-- skills passives relics ups]（不写 = 全部）

const OUT := "res://data/demo_scenes.json"

func _ready() -> void:
	var only: Array = OS.get_cmdline_user_args()
	var old = DemoSim._load(OUT)
	var out: Dictionary = old if old is Dictionary else {}
	out["_doc"] = "技能演示的场景表（策划案 39）。tests/demo_bake.tscn 生成，别手改；手摆的场景写在 skill_demos.json。null = 找不到看得出差别的场景，界面只显示文字。"
	DemoSim.clear_cache()
	DemoSim._baked = {"_": true}     # 烤的时候不读旧表
	var t0 := Time.get_ticks_msec()
	if only.is_empty() or "skills" in only: out["skills"] = _skills()
	if only.is_empty() or "passives" in only: out["passives"] = _passives()
	if only.is_empty() or "relics" in only: out["relics"] = _relics()
	if only.is_empty() or "ups" in only: out["ups"] = _ups()
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t", true))
	f.close()
	print("DEMO_BAKE done in %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	get_tree().quit()

func kinds() -> Array:
	var ks: Array = Profile.DB.get("units", {}).keys()
	ks.sort()
	return ks

func _skills() -> Dictionary:
	var out := {}
	for k in kinds():
		for sid in Profile.slot_ids(k):
			var s := Profile.skill_info(k, sid)
			if s.is_empty() or s.get("planned", false) or s.get("kind") == "被动": continue
			var best := DemoSim.search_skill(k, s, Profile.slot_ids(k), [], [])
			out[k + "/" + str(s["name"])] = DemoSim.encode(best["sc"]) if not best.is_empty() else null
	print("技能 %d 个" % out.size())
	return out

func _passives() -> Dictionary:
	var out := {}
	var none := []
	for k in kinds():
		for sid in Profile.slot_ids(k):
			var s := Profile.skill_info(k, sid)
			if s.get("kind") != "被动" or s.get("planned", false): continue
			var lr := DemoSim.passive_sides(k, sid, [])
			var p := DemoSim.search_pair(DemoSim._scenes_for_hero(k, lr[1]["loadout"], true, true), lr[0], lr[1], 8.0)
			out[k + "/" + sid] = DemoSim.encode(p["with"]["sc"]) if not p.is_empty() else null
			if p.is_empty(): none.append("%s/%s" % [k, s["name"]])
	print("被动 %d 个，没有演示 %d 个：%s" % [out.size(), none.size(), "、".join(none)])
	return out

func _relics() -> Dictionary:
	var out := {}
	var none := []
	var hero_scenes := {}
	for id in Relics.all_ids():
		if DemoSim.relic_offline(id):
			out[id] = null
			continue
		var lr := [{"relics": []}, {"relics": [id]}]
		var p := {}
		for h in DemoSim.relic_heroes(id).slice(0, 4):
			if not hero_scenes.has(h["kind"]): hero_scenes[h["kind"]] = DemoSim._scenes_for_hero(h["kind"], [], true, true)
			var q := DemoSim.search_pair(hero_scenes[h["kind"]], lr[0], lr[1], 8.0)
			if not q.is_empty() and (p.is_empty() or float(q["score"]) > float(p["score"])): p = q
			if not p.is_empty() and float(p["score"]) >= 3.0: break
		out[id] = DemoSim.encode(p["with"]["sc"]) if not p.is_empty() else null
		if p.is_empty(): none.append(str(Relics.def(id).get("name", id)))
	print("遗物 %d 件，没有演示 %d 件：%s" % [out.size(), none.size(), "、".join(none)])
	return out

## 技能强化（boost，按一次算）和升级（up）
func _ups() -> Dictionary:
	var out := {}
	var flat := []
	for k in kinds():
		for sid in Profile.slot_ids(k):
			var s := Profile.skill_info(k, sid)
			if s.is_empty() or s.get("planned", false) or s.get("kind") == "被动": continue
			for what in ["boost", "up"]:
				var ops := change_ops(s, what)
				if ops.is_empty(): continue
				var p := DemoSim.search_pair(DemoSim._cast_scenes(k, s, Profile.slot_ids(k), [], ops, 3), {"ops": []}, {"ops": ops}, 8.0)
				out["%s/%s/%s" % [k, s["name"], what]] = DemoSim.encode(p["with"]["sc"]) if not p.is_empty() else null
				if p.is_empty(): flat.append("%s/%s/%s" % [k, s["name"], what])
	print("强化 / 升级 %d 个，前后看不出差别的 %d 个：%s" % [out.size(), flat.size(), "、".join(flat)])
	return out

## 一张强化 / 升级卡对应的世界规则（和 SkillUps.ops 同一种写法）
static func change_ops(s: Dictionary, what: String) -> Array:
	var out := []
	if what == "boost":
		var b := SkillUps.boost_of(s)
		if not b.is_empty(): out.append(["skill_up", {"op": "patch_skill", "skill": s["name"], "mod": b["mod"], "value": int(b["n"])}])
	else:
		var u := SkillUps.up_of(s)
		for m in u.get("mods", {}): out.append(["skill_up", {"op": "patch_skill", "skill": s["name"], "mod": m, "value": int(u["mods"][m])}])
	return out
