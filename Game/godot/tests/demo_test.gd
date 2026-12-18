extends Node
## 技能演示 / 前后对比（DemoSim，策划案 39）的回归测试：每个技能、被动、遗物都结算一遍，
## 检查不报错、主动技能都有演示、烤好的场景表（data/demo_scenes.json）没过期、有演示的比例不掉。
## 运行：Godot --headless --path Game/godot res://tests/demo_test.tscn [-- verbose]

var fails := 0
var passes := 0
var verbose := false

func _ready() -> void:
	verbose = "verbose" in OS.get_cmdline_user_args()
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_"):
			call(n)
	print("DEMO_TEST pass=%d fail=%d" % [passes, fails])
	print("DEMO_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func ok(cond: bool, what: String) -> bool:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)
	return cond

func kinds() -> Array:
	return Profile.DB.get("units", {}).keys()

func actives(k: String) -> Array:
	return Profile.slot_ids(k).map(func(sid): return Profile.skill_info(k, sid)).filter(func(s): return not s.is_empty() and not s.get("planned", false) and s.get("kind") != "被动")

func test_every_active_skill_has_a_demo() -> void:
	var t0 := Time.get_ticks_msec()
	var n := 0
	var flat := []
	for k in kinds():
		for s in actives(k):
			n += 1
			var tl := DemoSim.skill(k, s, Profile.slot_ids(k))
			if not ok(not tl.is_empty(), "%s/%s 没有演示" % [k, s.get("name")]): continue
			var st: Dictionary = tl["steps"][0] if tl["steps"][0].has("pick") else tl["steps"][-1]
			ok(st.has("pick") and st.has("area"), "%s/%s 演示缺选点或范围" % [k, s.get("name")])
			if DemoSim.interest(tl) <= 0.0: flat.append("%s/%s" % [k, s.get("name")])
	var ms := Time.get_ticks_msec() - t0
	print("主动技能 %d 个，用时 %d ms（平均 %.1f ms）；看不出变化的 %d 个：%s" % [n, ms, float(ms) / maxi(1, n), flat.size(), "、".join(flat)])
	ok(flat.size() <= n / 10, "看不出变化的技能太多（%d/%d）" % [flat.size(), n])
	ok(float(ms) / maxi(1, n) < 30.0, "按烤好的场景放一个技能应该很快（平均 %.1f ms）" % (float(ms) / maxi(1, n)))
	var t1 := Time.get_ticks_msec()
	for k in kinds():
		for s in actives(k): DemoSim.skill(k, s, Profile.slot_ids(k))
	ok(Time.get_ticks_msec() - t1 < 100, "缓存没起作用")

func test_demo_is_real_rules() -> void:
	# 演示结果 = 实战结果：火蛾打白模敌人，敌人掉的血和燃烧层数跟在规则层直接结算一样
	var s0 := Profile.skill_info("fire01", "s_001")
	var tl := DemoSim.skill("fire01", s0, Profile.slot_ids("fire01"))
	if not ok(not tl.is_empty(), "火蛾没有演示"): return
	var st: Dictionary = tl["steps"][0]
	var s := GState.new()
	s.w = 5; s.h = 5; s.heart = 6
	var h := s.add_unit("fire01", "hero", DemoSim.CASTER)
	h.loadout = Profile.slot_ids("fire01")
	var e = DemoSim._enemy(s, tl["sc"]["target"])
	Rules.new(s).cast(h, s0, tl["sc"]["cell"], st["dir"])
	var after: Dictionary = {}
	for u in st["after"]["units"]:
		if u["uid"] == e.uid: after = u
	ok(int(after.get("hp", -1)) == e.hp and int(after.get("burn", -1)) == e.burn, "演示和直接结算不一样：%s vs hp %d burn %d" % [after, e.hp, e.burn])
	ok(e.hp < e.max_hp and e.burn > 0, "火蛾演示应该打中敌人并点着它")
	ok(tl["sc"].get("variant") == "enemy", "普攻演示应该用普通敌人（实际 %s）" % tl["sc"].get("variant"))

## 烤好的表：每个技能 / 被动 / 遗物都有一条（null 也算），每条非空的都还能放出来
func test_baked_table_fresh() -> void:
	var missing := []
	var stale := []
	for k in kinds():
		for s in actives(k):
			var b = DemoSim.baked("skills", "%s/%s" % [k, s["name"]])
			if b is bool: missing.append("skills/%s/%s" % [k, s["name"]])
		for sid in Profile.slot_ids(k):
			var s2 := Profile.skill_info(k, sid)
			if s2.get("kind") != "被动" or s2.get("planned", false): continue
			var b2 = DemoSim.baked("passives", "%s/%s" % [k, sid])
			if b2 is bool: missing.append("passives/%s/%s" % [k, s2["name"]])
			elif b2 is Dictionary and DemoSim.passive(k, sid, []).is_empty(): stale.append("passives/%s/%s" % [k, s2["name"]])
	for id in Relics.all_ids():
		var b3 = DemoSim.baked("relics", id)
		if b3 is bool: missing.append("relics/" + id)
		elif b3 is Dictionary and DemoSim.relic(id).is_empty(): stale.append("relics/" + id)
	ok(missing.is_empty(), "演示场景表缺 %d 条（重跑 tests/demo_bake.tscn）：%s" % [missing.size(), "、".join(missing.slice(0, 12))])
	ok(stale.is_empty(), "演示场景表有 %d 条放不出来了（重跑 tests/demo_bake.tscn）：%s" % [stale.size(), "、".join(stale.slice(0, 12))])

func test_passives() -> void:
	var n := 0
	var none := []
	for k in kinds():
		for sid in Profile.slot_ids(k):
			var s := Profile.skill_info(k, sid)
			if s.get("kind") != "被动" or s.get("planned", false): continue
			n += 1
			var p := DemoSim.passive(k, sid, [])
			if p.is_empty(): none.append("%s/%s" % [k, s.get("name")])
			elif verbose: print("  被动 %s/%s 场景 %s 差 %.1f" % [k, s.get("name"), _sc_name(p["with"]["sc"]), p["score"]])
	print("被动 %d 个；没有演示的 %d 个：%s" % [n, none.size(), "、".join(none)])
	ok(none.size() <= n / 3, "三分之一以上的被动没有演示（%d/%d）" % [none.size(), n])

func test_relics() -> void:
	var t0 := Time.get_ticks_msec()
	var ids := Relics.all_ids()
	var none := []
	var off := 0
	for id in ids:
		if DemoSim.relic_offline(id): off += 1; continue
		var p := DemoSim.relic(id)
		if p.is_empty(): none.append(str(Relics.def(id).get("name", id)))
		elif verbose: print("  遗物 %s 场景 %s 差 %.1f" % [Relics.def(id).get("name"), _sc_name(p["with"]["sc"]), p["score"]])
	var ms := Time.get_ticks_msec() - t0
	var n := ids.size() - off
	print("遗物 %d 件（战斗外的 %d 件不演示），用时 %d ms；有演示 %d 件，没有的 %d 件：%s" % [ids.size(), off, ms, n - none.size(), none.size(), "、".join(none)])
	ok(none.size() <= n * 2 / 5, "五分之二以上的遗物没有演示（%d/%d）" % [none.size(), n])
	ok(float(ms) / ids.size() < 30.0, "按烤好的场景放一件遗物应该很快（平均 %.1f ms）" % (float(ms) / ids.size()))

func test_skill_change() -> void:
	# 技能强化：火蛾伤害 +1，右边应该比左边多掉血
	var sk := Data.skill("fire01", "火蛾", true)
	var b := SkillUps.boost_of(sk)
	if not ok(not b.is_empty(), "火蛾没有强化"): return
	var op := {"op": "patch_skill", "skill": "火蛾", "mod": b["mod"], "value": int(b["n"])}
	var p := DemoSim.skill_change("fire01", "火蛾", [], [["skill_up", op]], Profile.slot_ids("fire01"), "boost")
	ok(not p.is_empty() and float(p["score"]) > 0.0, "火蛾强化前后应该看得出差别")

func test_facts_arrows() -> void:
	# 对比行：伤害变大是绿色 ↑，消耗变大是红色 ↑
	var a: Array = SkillFacts.arrow("dmg", 1, 2)
	ok(a[0] == " ↑" and a[1].g > a[1].r, "伤害变大应该是绿色 ↑")
	var c: Array = SkillFacts.arrow("cost", 1, 3)
	ok(c[0] == " ↑" and c[1].r > c[1].g, "消耗变大应该是红色 ↑")
	var f := SkillFacts.of("water01", Data.skill("water01", "泼洒", true))
	ok(f.get("push") == "推 1" and int(f.get("area", 0)) == 3, "泼洒的要点：推 1、范围 3 格（实际 %s）" % f)

func _sc_name(sc: Dictionary) -> String:
	var t := []
	if sc.has("skill"): t.append(str(sc["skill"].get("name", "")))
	for k in ["bite", "die", "start"]:
		if sc.get(k, false): t.append(k)
	if str(sc.get("hit", "")) != "": t.append("挨" + str(sc["hit"]))
	if str(sc.get("stand", "")) != "": t.append("站在" + str(sc["stand"]))
	if int(sc.get("round", 0)) > 0: t.append("过%d轮" % int(sc["round"]))
	if int(sc.get("turn", 0)) > 0: t.append("第%d回合" % int(sc["turn"]))
	t.append(str(sc.get("variant", "")))
	return "+".join(t)
