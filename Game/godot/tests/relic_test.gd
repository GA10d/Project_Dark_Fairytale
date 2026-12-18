extends Node
## 遗物回归测试：每件遗物一个小棋盘，对比"不带 / 带"的结算差异；外加数据完整性和抽取算法的测试。
## 运行：Godot --headless --path Game/godot res://tests/relic_test.tscn

var fails := 0
var passes := 0
var tested := {}      # 被测试覆盖到的遗物 id

func _ready() -> void:
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_"):
			call(n)
	# 每件遗物都要有测试
	for id in Relics.all_ids():
		ok(tested.has(id), "遗物 %s（%s）没有测试" % [id, Relics.def(id)["name"]])
	print("RELIC_TEST pass=%d fail=%d relics=%d/%d" % [passes, fails, tested.size(), Relics.all_ids().size()])
	print("RELIC_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func ok(cond: bool, what: String) -> void:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)

## 带遗物的小棋盘
func rb(ids := [], w := 8, h := 8) -> GState:
	for id in ids: tested[id] = true
	var s := GState.new()
	Relics.apply(s, ids)
	s.w = w; s.h = h
	s.heart = 6
	return s

func sk(kind: String, name: String) -> Dictionary:
	return Data.skill(kind, name)

func tough(s: GState, kind: String, side: String, c: Vector2i, hp := 10) -> GState.GUnit:
	var u := s.add_unit(kind, side, c)
	u.hp = hp; u.max_hp = hp
	return u

func has_ev(ev: Array, t: String, key := "", val = null) -> bool:
	for e in ev:
		if e["t"] == t and (key == "" or e.get(key) == val): return true
	return false

# ---------------------------------------------------------------- 数据
func test_data_complete() -> void:
	var ids := Relics.all_ids()
	ok(ids.size() == 181, "遗物池应为 181 件（20 的专属 40 件 + 通用新元素 8 件 + 22 屋顶 8 件 + 门外的路 8 件 + 26 故障 10 件 + 27 地下室 8 件 + 29 阁楼主卧 6 件 + 31 客厅 8 件 + 32 长夜奖励 6 件进池以后），实际 %d" % ids.size())
	var want := {"common": 53, "rare": 47, "legendary": 17, "contract": 6, "resonance": 4, "exclusive": 40, "event": 4, "glitch": 10}
	var got := {}
	for id in ids:
		var d := Relics.def(id)
		got[d["rarity"]] = got.get(d["rarity"], 0) + 1
		ok(str(d.get("name", "")) != "" and str(d.get("text", "")) != "", "%s 缺名字或说明" % id)
		ok(Relics.RARITY_NAME.has(d["rarity"]), "%s 稀有度未知" % id)
		ok(d.get("ops", []).size() > 0, "%s 没有 op" % id)
		ok(Icons.tex(str(d.get("icon", ""))) != null, "%s 的图标 %s 不存在" % [id, d.get("icon")])
		for el in d.get("element", []): ok(Relics.ELEM_COL.has(el), "%s 的元素 %s 没有颜色" % [id, el])
	for k in want: ok(got.get(k, 0) == want[k], "%s 应为 %d 件，实际 %d" % [k, want[k], got.get(k, 0)])

func test_no_relic_rules_untouched() -> void:
	var s := rb([])
	ok(s.rs == Rules.BASE_RS, "不带遗物时直接用默认规则表")
	var s2 := rb(["r_wick"])
	ok(s2.rs != Rules.BASE_RS and Rules.BASE_RS["ground_reactions"].size() == Rules.DB["ground_reactions"].size(), "带遗物只改副本，不改默认表")
	ok(s2.clone().rs == s2.rs, "预览副本共用同一份规则表")

# ---------------------------------------------------------------- 普通
func test_c_durations() -> void:
	for pair in [["r_ember", "火焰", 3], ["r_raincloud", "乌云", 3], ["r_thick_fog", "雾", 5], ["r_thick_fog", "毒雾", 5]]:
		var s := rb([pair[0]])
		Rules.new(s).set_ground(Vector2i(3, 3), pair[1])
		ok(int(s.gtime[Vector2i(3, 3)]) == pair[2], "%s：%s 应持续 %d，实际 %s" % [pair[0], pair[1], pair[2], s.gtime[Vector2i(3, 3)]])
	var b := rb([])
	Rules.new(b).set_ground(Vector2i(3, 3), "火焰")
	ok(int(b.gtime[Vector2i(3, 3)]) == 2, "不带遗物火焰持续 2")

func test_c_matchbox() -> void:
	for pair in [[[], 1], [["r_matchbox"], 2]]:
		var s := rb(pair[0])
		var f := s.add_unit("fire01", "hero", Vector2i(1, 1))
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
		var r := Rules.new(s); r.actor = f
		r.element_unit(e, "火")
		ok(e.burn == pair[1], "火柴盒 %s：燃烧应为 %d，实际 %d" % [pair[0], pair[1], e.burn])
	# 敌人的火攻不受影响
	var s2 := rb(["r_matchbox"])
	var e2 := s2.add_unit("lamplighter", "enemy", Vector2i(1, 1))
	var h := tough(s2, "water01", "hero", Vector2i(3, 3))
	var r2 := Rules.new(s2); r2.actor = e2
	r2.element_unit(h, "火")
	ok(h.wet, "敌人的火攻不吃火柴盒（水01 被火打变潮湿）")

func test_c_wet_finger() -> void:
	for pair in [[[], 2], [["r_wet_finger"], 3]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3)); e.wet = true
		Rules.new(s).elec_at(e.pos, 1)
		ok(10 - e.hp == pair[1], "湿手指 %s：潮湿受电 %d，实际 %d" % [pair[0], pair[1], 10 - e.hp])

func test_c_poison_params() -> void:
	var s := rb(["r_bitter_almond"])
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
	var r := Rules.new(s)
	r.add_poison(e, 4)
	ok(has_ev(r.ev, "burst") and e.poison == 1, "苦杏仁：4 层就毒爆")
	var s2 := rb(["r_black_potion"])
	var e2 := tough(s2, "crawler", "enemy", Vector2i(3, 3))
	Rules.new(s2).add_poison(e2, 5)
	ok(10 - e2.hp == 4, "黑药水：毒爆伤害 4，实际 %d" % (10 - e2.hp))

func test_c_powder_jar() -> void:
	var s := rb(["r_powder_jar"])
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
	s.ground[e.pos] = "毒池"
	Rules.new(s).explode(e.pos)
	ok(10 - e.hp == 3, "火药罐：爆炸伤害 3，实际 %d" % (10 - e.hp))

func test_c_hard_skull() -> void:
	var s := rb(["r_hard_skull"])
	var e := tough(s, "crawler", "enemy", Vector2i(0, 3))
	Rules.new(s).push(e, Vector2i(-1, 0))
	ok(10 - e.hp == 2, "硬脑壳：撞击伤害 2，实际 %d" % (10 - e.hp))

func test_c_spiky_socks() -> void:
	var s := rb(["r_spiky_socks"])
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
	s.ground[e.pos] = "荆棘"
	Rules.new(s).walk(e, [Vector2i(4, 3)])
	ok(10 - e.hp == 2, "带刺的袜子：离开荆棘受 2，实际 %d" % (10 - e.hp))

func test_c_hearts() -> void:
	var s := rb(["r_thump", "r_breakfast"])
	var r := Rules.new(s)
	r.start_player_turn()
	ok(s.heart == 3, "早饭：第 1 回合心力 3，实际 %d" % s.heart)
	for i in 3: r.start_player_turn()
	ok(s.heart == 7, "怦怦跳：心力上限 7，实际 %d" % s.heart)
	var s2 := rb(["r_echo"])
	s2.heart = 0
	var h := s2.add_unit("fire01", "hero", Vector2i(1, 1))
	var r2 := Rules.new(s2); r2.actor = h
	for k in ["a", "b", "c", "d", "e"]: r2.react(k)
	ok(s2.heart_gain == 4, "回声：每回合靠反应最多回 4，实际 %d" % s2.heart_gain)

func test_c_thick_blanket() -> void:
	tested["r_thick_blanket"] = true
	var gi := -1
	for i in Levels.LIST.size():
		if Levels.LIST[i]["goal"] == "guard": gi = i
	ok(gi >= 0, "需要一张守护关")
	if gi < 0: return
	var s := Levels.build(gi, ["fire01", "water01", "elec01"], ["r_thick_blanket"])
	var g := s.alive_units("target")
	ok(g.size() == 1 and g[0].hp == 7 and g[0].max_hp == 7, "厚毛毯：守护目标血量 7")

# ---------------------------------------------------------------- 稀有
func test_r_wick() -> void:
	for pair in [[[], "低草"], [["r_wick"], "火焰"]]:
		var s := rb(pair[0])
		s.ground[Vector2i(3, 3)] = "低草"
		Rules.new(s).elec_at(Vector2i(3, 3), 1)
		ok(s.g(Vector2i(3, 3)) == pair[1], "灯芯 %s：电打低草应变 %s" % [pair[0], pair[1]])

func test_r_reaction_rows() -> void:
	for t in [["r_poison_rain", "毒雾", "水", "毒池"], ["r_dew", "雾", "水", "水洼"]]:
		var b := rb([])
		b.ground[Vector2i(3, 3)] = t[1]
		Rules.new(b).element_ground(Vector2i(3, 3), t[2])
		var s := rb([t[0]])
		s.ground[Vector2i(3, 3)] = t[1]
		var r := Rules.new(s)
		r.element_ground(Vector2i(3, 3), t[2])
		ok(b.g(Vector2i(3, 3)) == t[1] and s.g(Vector2i(3, 3)) == t[3], "%s：%s 被 %s 打应变 %s" % [t[0], t[1], t[2], t[3]])
		ok(has_ev(r.ev, "relic", "id", t[0]), "%s 生效时应发遗物事件" % t[0])

func test_r_spring_grass() -> void:
	var s := rb(["r_spring_grass"])
	s.ground[Vector2i(3, 3)] = "火焰"; s.gtime[Vector2i(3, 3)] = 1
	Rules.new(s).scene_phase()
	ok(s.g(Vector2i(3, 3)) == "低草", "春草：火焰燃尽变低草，实际 %s" % s.g(Vector2i(3, 3)))

func test_r_contagion() -> void:
	var s := rb(["r_contagion"])
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
	var n := tough(s, "crawler", "enemy", Vector2i(4, 3))
	Rules.new(s).add_poison(e, 5)
	ok(e.poison == 0 and n.poison == 2, "传染：毒爆后归 0（%d），相邻叠 2（%d）" % [e.poison, n.poison])

func test_r_fuse() -> void:
	for pair in [[[], false], [["r_fuse"], true]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3)); e.burn = 1
		s.ground[Vector2i(4, 3)] = "毒池"
		var r := Rules.new(s)
		r.walk(e, [Vector2i(4, 3)])
		ok(has_ev(r.ev, "explode") == pair[1], "引信 %s：燃烧单位走进毒池爆炸=%s" % [pair[0], pair[1]])

func test_r_scorched() -> void:
	var s := rb(["r_scorched"])
	s.ground[Vector2i(3, 3)] = "毒雾"; s.ground[Vector2i(4, 3)] = "毒雾"
	Rules.new(s).explode(Vector2i(3, 3))
	ok(s.g(Vector2i(3, 3)) == "火焰" and s.g(Vector2i(4, 3)) == "火焰", "焦土：爆炸后变火焰")
	ok(int(s.gtime[Vector2i(3, 3)]) == 2, "焦土留下的火焰有持续时间")

func test_r_shockwave() -> void:
	var s := rb(["r_shockwave"])
	s.ground[Vector2i(3, 3)] = "毒池"
	var a := tough(s, "crawler", "enemy", Vector2i(3, 2))   # 爆心上方
	var b := tough(s, "crawler", "enemy", Vector2i(3, 3))   # 爆心本格：不推
	Rules.new(s).explode(Vector2i(3, 3))
	ok(a.pos == Vector2i(3, 1), "冲击波：爆心旁的单位被推离 1 格，实际 %s" % a.pos)
	ok(b.pos == Vector2i(3, 3), "冲击波：爆心上的单位不推")
	var s2 := rb([])
	s2.ground[Vector2i(3, 3)] = "毒池"
	var a2 := tough(s2, "crawler", "enemy", Vector2i(3, 2))
	Rules.new(s2).explode(Vector2i(3, 3))
	ok(a2.pos == Vector2i(3, 2), "不带冲击波不推")

func test_r_overgrowth() -> void:
	for pair in [[[], 5], [["r_overgrowth"], 13]]:
		var s := rb(pair[0], 9, 9)
		s.ground[Vector2i(4, 4)] = "荆棘"
		Rules.new(s).element_ground(Vector2i(4, 4), "水")
		var n := s.ground.values().filter(func(g): return g == "荆棘").size()
		ok(n == pair[1], "蔓生 %s：荆棘应有 %d 格，实际 %d" % [pair[0], pair[1], n])

func test_r_scald() -> void:
	var s := rb(["r_scald"])
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3)); e.wet = true
	Rules.new(s).element_unit(e, "火")
	ok(not e.wet and e.burn == 0 and e.hp == 9, "烫水：去掉潮湿、不叠燃烧、受 1 点（hp=%d）" % e.hp)

# ---------------------------------------------------------------- 传说
func test_l_metallic() -> void:
	for pair in [[[], 9], [["r_metallic"], 8]]:
		var s := rb(pair[0])
		var a := tough(s, "crawler", "enemy", Vector2i(3, 3)); a.poison = 1
		var b := tough(s, "crawler", "enemy", Vector2i(4, 3)); b.poison = 1
		Rules.new(s).elec_at(a.pos, 1)
		ok(a.hp + b.hp == 10 + pair[1], "金属味 %s：中毒单位导电，两只合计 hp %d" % [pair[0], a.hp + b.hp])

func test_l_wildfire() -> void:
	for pair in [[[], 1], [["r_wildfire"], 2]]:
		var s := rb(pair[0])
		s.ground[Vector2i(0, 3)] = "火焰"; s.gtime[Vector2i(0, 3)] = 2
		for x in range(1, 6): s.ground[Vector2i(x, 3)] = "低草"
		Rules.new(s).scene_phase()
		var lit := range(1, 6).filter(func(x): return s.g(Vector2i(x, 3)) == "火焰").size()
		ok(lit == pair[1], "燎原 %s：一个场景回合蔓延 %d 格，实际 %d" % [pair[0], pair[1], lit])
		ok(int(s.gtime.get(Vector2i(pair[1], 3), 0)) == 2, "蔓延出来的火持续时间是满的")

func test_l_rubber_boots() -> void:
	var s := rb(["r_rubber_boots"])
	var h := tough(s, "water01", "hero", Vector2i(3, 3)); h.wet = true
	var e := tough(s, "crawler", "enemy", Vector2i(4, 3)); e.wet = true
	Rules.new(s).elec_at(h.pos, 1)
	ok(h.hp == 10 and e.hp == 8, "橡胶鞋：我方潮湿不受电（%d），电照样传给敌人（%d）" % [h.hp, e.hp])

func test_l_fireproof_pjs() -> void:
	var s := rb(["r_fireproof_pjs"])
	var h := tough(s, "water01", "hero", Vector2i(3, 3))
	var e := tough(s, "crawler", "enemy", Vector2i(3, 5))
	s.ground[Vector2i(4, 3)] = "火焰"; s.ground[Vector2i(4, 5)] = "火焰"
	var r := Rules.new(s)
	r.walk(h, [Vector2i(4, 3)])
	r.walk(e, [Vector2i(4, 5)])
	ok(not h.wet and h.burn == 0, "防火睡衣：我方走进火焰不吃火")
	ok(e.burn == 1, "敌人照常叠燃烧")
	r.scene_phase()
	ok(h.burn == 0 and not h.wet, "防火睡衣：站在火焰上也不吃火")

func test_l_bound_feet() -> void:
	for pair in [[[], true], [["r_bound_feet"], false]]:
		var s := rb(pair[0])
		s.add_unit("fire01", "hero", Vector2i(0, 7))
		var e := s.add_unit("crawler", "enemy", Vector2i(6, 0))
		s.ground[e.pos] = "荆棘"
		var fl := Flow.new(s, {"goal": "sweep"})
		fl.begin_plan()
		fl.plan_one(e, true)
		ok((e.pos != Vector2i(6, 0)) == pair[1], "缠足 %s：站荆棘的敌人移动=%s" % [pair[0], pair[1]])

# ---------------------------------------------------------------- 契约
func test_p_heart_income() -> void:
	for id in Relics.all_ids().filter(func(x): return Relics.def(x)["rarity"] == "contract"):
		var s := rb([id])
		ok(int(s.params["heart_per_turn"]) == 3, "%s：每回合心力 3" % id)

func test_p_rainy_night() -> void:
	var s := Levels.build(0, ["fire01", "water01", "elec01"], ["r_rainy_night"], 5)
	tested["r_rainy_night"] = true
	var ev := Flow.new(s, Levels.LIST[0]).battle_start()
	ok(s.alive_units("enemy").all(func(e): return e.wet), "雨夜：开战所有敌人潮湿")
	ok(s.alive_units("hero").all(func(h): return not h.wet), "雨夜：我方不潮湿")
	ok(has_ev(ev, "relic", "id", "r_rainy_night"), "雨夜：发遗物事件")

func test_p_run_params() -> void:
	tested["r_insomnia"] = true; tested["r_empty_pocket"] = true; tested["r_tooth_coin"] = true
	var run := RunState.new()
	ok(run.reward_slots().size() == 3, "默认遗物奖励 3 选 1")
	run.add("r_empty_pocket")
	ok(run.reward_slots().size() == 2, "空口袋：少 1 个选项")
	run.add("r_insomnia"); run.add("r_tooth_coin")
	ok(run.run_params["calm_cap"] == -1 and run.run_params["bonus_goal_gold"] == 5, "失眠 / 牙仙硬币记进一局的参数")

func test_p_leaky_bottle() -> void:
	tested["r_leaky_bottle"] = true
	var cells := []
	for i in 2:
		var s := Levels.build(0, ["fire01", "water01", "elec01"], ["r_leaky_bottle"], 77)
		var before := s.ground.duplicate()
		Flow.new(s, Levels.LIST[0]).battle_start()
		var new := s.ground.keys().filter(func(c): return not before.has(c) and s.g(c) == "毒雾")
		new.sort()
		ok(new.size() == 3, "漏气的瓶子：3 格毒雾，实际 %d" % new.size())
		ok(new.all(func(c): return s.unit_at(c) == null and not s.spawn_points.has(c)), "毒雾不长在单位和出生点上")
		cells.append(new)
	ok(cells[0] == cells[1], "同一个种子，毒雾位置相同")

func test_p_grown_up() -> void:
	var s := rb(["r_grown_up"])
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	var h := s.add_unit("fire01", "hero", Vector2i(1, 1))
	ok(e.hp == 4 and e.max_hp == 4 and h.hp == 5, "长大了：敌人血量 +1，我方不变")

func test_p_night_terror() -> void:
	var s := rb(["r_night_terror"])
	s.add_unit("fire01", "hero", Vector2i(3, 2))
	s.add_unit("crawler", "enemy", Vector2i(3, 3))
	s.turn_no = 1
	ok(EnemyAI.zone_hidden(s), "夜惊：第 1 回合看不到敌人能打到哪")
	s.turn_no = 2
	ok(not EnemyAI.zone_hidden(s), "夜惊：第 2 回合起正常显示")
	ok(not EnemyAI.zone_hidden(rb([])), "没有夜惊：照常显示")

# ---------------------------------------------------------------- 共鸣
func test_x_phosphor() -> void:
	var s := rb(["r_phosphor"])
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3)); e.poison = 2
	var r := Rules.new(s)
	r.element_unit(e, "火")
	ok(has_ev(r.ev, "burst"), "磷火：火打中毒单位立刻毒爆")
	ok(e.poison == 1 and e.burn == 1, "磷火：毒爆后回到 1 层，并且照常叠燃烧（p=%d b=%d）" % [e.poison, e.burn])
	var e2 := tough(s, "crawler", "enemy", Vector2i(5, 5))
	var r2 := Rules.new(s)
	r2.element_unit(e2, "火")
	ok(not has_ev(r2.ev, "burst") and e2.burn == 1, "没中毒的单位不毒爆")

func test_x_thunder_rain() -> void:
	var s := rb(["r_thunder_rain"])
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
	s.ground[e.pos] = "乌云"; s.gtime[e.pos] = 2
	var r := Rules.new(s)
	r.element_unit(e, "水")
	r.element_ground(e.pos, "水")
	ok(has_ev(r.ev, "lightning") and e.hp == 8, "雷雨：水打乌云放电，潮湿翻倍受 2（hp=%d）" % e.hp)

func test_x_steamer() -> void:
	var s := rb(["r_steamer"])
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
	s.ground[e.pos] = "雾"; s.gtime[e.pos] = 3
	Rules.new(s).scene_phase()
	ok(e.hp == 9, "蒸笼：站在雾里的单位场景回合受 1")

func test_x_neurotoxin() -> void:
	var s := rb(["r_neurotoxin"])
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3)); e.poison = 1
	Rules.new(s).elec_at(e.pos, 1)
	ok(e.hp == 8, "神经毒：中毒单位受电 +1（hp=%d）" % e.hp)

func test_x_requires_elements() -> void:
	ok(not Relics.eligible("r_phosphor", [], ["fire01", "poison01"]), "共鸣：没有火、毒遗物时不进池")
	ok(not Relics.eligible("r_phosphor", ["r_ember"], ["fire01"]), "共鸣：只有火遗物也不进池")
	ok(Relics.eligible("r_phosphor", ["r_ember", "r_black_potion"], []), "共鸣：火、毒遗物各 1 件就进池")

# ---------------------------------------------------------------- 专属
func test_e_fire01() -> void:
	var s := rb(["r_lampshade", "r_moth_to_flame"])
	var f := s.add_unit("fire01", "hero", Vector2i(0, 0))
	var a := tough(s, "crawler", "enemy", Vector2i(3, 3)); a.burn = 2
	var b := tough(s, "crawler", "enemy", Vector2i(3, 4)); b.burn = 3
	var c := Vector2i(2, 3)
	var r := Rules.new(s)
	r.cast(f, sk("fire01", "吸火"), c, Vector2i(1, 0), {"victim": a.uid})
	ok(f.rage == 3, "灯罩：狂怒 3 回合")
	ok(b.hp == 7 and a.hp == 8, "扑灯蛾：相邻敌人的燃烧也吸走并受伤（a=%d b=%d）" % [a.hp, b.hp])
	ok(f.shield == 5, "扑灯蛾：护盾 = 总层数 5，实际 %d" % f.shield)
	ok(has_ev(r.ev, "relic", "id", "r_moth_to_flame"), "扑灯蛾发遗物事件")

func test_e_poison01() -> void:
	var s := rb(["r_three_mouths", "r_bitter_medicine"])
	var p := s.add_unit("poison01", "hero", Vector2i(3, 3))
	Rules.new(s).cast(p, sk("poison01", "众口"), Vector2i(1, 1), Vector2i.ZERO, {"cells": [Vector2i(1, 1), Vector2i(5, 5), Vector2i(6, 1)]})
	ok(s.marks.size() == 3, "三张嘴：众口标记 3 格，实际 %d" % s.marks.size())
	p.hp = 2
	Rules.new(s).add_poison(p, 5)
	ok(p.hp == 4, "苦药：毒爆回 2，实际 hp %d" % p.hp)
	var s2 := rb([])
	var p2 := s2.add_unit("poison01", "hero", Vector2i(3, 3))
	Rules.new(s2).cast(p2, sk("poison01", "众口"), Vector2i(1, 1), Vector2i.ZERO, {"cells": [Vector2i(1, 1), Vector2i(5, 5), Vector2i(6, 1)]})
	ok(s2.marks.size() == 2, "不带三张嘴最多 2 格")

func test_e_water01() -> void:
	var s := rb(["r_ripple"])
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	var e := tough(s, "crawler", "enemy", Vector2i(3, 4))
	Rules.new(s).cast(w, sk("water01", "水弹"), e.pos, Vector2i(0, -1))
	ok(e.pos == Vector2i(3, 2), "涟漪：水弹推 2 格，实际到 %s" % e.pos)
	ok(Data.skill("water01", "水弹")["area"]["cells"][0].get("dist", 1) == 1, "改的是副本，技能数据本身不变")
	for pair in [[[], Vector2i(3, 3)], [["r_big_wave"], Vector2i(3, 2)]]:
		var s2 := rb(pair[0])
		var w2 := s2.add_unit("water01", "hero", Vector2i(3, 7))
		Rules.new(s2).cast(w2, sk("water01", "冲浪"), Vector2i(3, 6), Vector2i(0, -1))
		ok(w2.pos == pair[1], "大浪 %s：冲浪落在 %s，实际 %s" % [pair[0], pair[1], w2.pos])

func test_e_tripped() -> void:
	for pair in [[[], 8], [["r_tripped"], 6]]:
		var s := rb(pair[0])
		var el := s.add_unit("elec01", "hero", Vector2i(3, 4))
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3)); e.wet = true
		Rules.new(s).cast(el, sk("elec01", "触电"), e.pos, Vector2i(0, -1))
		ok(e.hp == pair[1], "跳闸 %s：触电打潮湿敌人后 hp 应为 %d，实际 %d" % [pair[0], pair[1], e.hp])

func test_e_lightning_rod() -> void:
	# 连着 3 格乌云：每格各落一次雷（店主 2026-12-18），所以挨 3 次
	for pair in [[[], 7], [["r_lightning_rod"], 10]]:
		var s := rb(pair[0])
		var el := tough(s, "elec01", "hero", Vector2i(3, 3))
		var h := tough(s, "fire01", "hero", Vector2i(4, 3))
		var e := tough(s, "crawler", "enemy", Vector2i(2, 3))
		for c in [el.pos, h.pos, e.pos]:
			s.ground[c] = "乌云"; s.gtime[c] = 2
		Rules.new(s).scene_phase()
		ok(h.hp == pair[1] and e.hp == 7, "避雷针 %s：队友 hp %d（应 %d），敌人照样挨电 %d" % [pair[0], h.hp, pair[1], e.hp])

func test_e_requires_unit() -> void:
	ok(not Relics.eligible("r_ripple", [], ["fire01", "poison01", "elec01"]), "专属：怪物不在队伍里不出现")
	ok(Relics.eligible("r_ripple", [], ["water01"]), "专属：怪物在队伍里才出现")

# ---------------------------------------------------------------- 事件
func test_v_old_watch() -> void:
	tested["r_old_watch"] = true
	var s := Levels.build(1, ["fire01", "water01", "elec01"], ["r_old_watch"])
	var fl := Flow.new(s, Levels.LIST[1])
	ok(fl.rounds() == int(Levels.LIST[1]["rounds"]) - 1, "旧怀表：生存回合数 −1")
	s.turn_no = fl.rounds()
	ok(fl.rounds_done(), "旧怀表：少撑一回合就赢")

func test_v_broken_puppet() -> void:
	tested["r_broken_puppet"] = true
	var s := Levels.build(0, ["fire01", "water01", "elec01"], ["r_broken_puppet"])
	var fl := Flow.new(s, Levels.LIST[0])
	var hp0: int = s.alive_units("hero").reduce(func(a, h): return a + h.hp + h.shield, 0)
	Rules.new(s).start_player_turn()
	fl.begin_plan()
	ok(fl.no_attack_now(), "断线木偶：第 1 个敌方回合不攻击")
	for e in fl.plan_queue(): fl.act_one(e)
	var hp1: int = s.alive_units("hero").reduce(func(a, h): return a + h.hp + h.shield, 0)
	ok(hp1 == hp0, "断线木偶：第 1 回合敌人只走不打（%d → %d）" % [hp0, hp1])
	Rules.new(s).start_player_turn()
	ok(not fl.no_attack_now(), "第 2 回合起照常")

func test_v_broken_mirror() -> void:
	tested["r_broken_mirror"] = true
	var s := Levels.build(0, ["fire01", "water01", "elec01"], ["r_broken_mirror"], 3)
	Flow.new(s, Levels.LIST[0]).battle_start()
	var e := s.unit(s.bounty_uid)
	ok(e != null and e.side == "enemy", "碎镜子：开战标记一个敌人")
	if e == null: return
	var r := Rules.new(s)
	r.damage(e, 99, "物理")
	ok(s.gold == 10 and has_ev(r.ev, "gold"), "碎镜子：击杀被标记的敌人 +10 金")

# ---------------------------------------------------------------- 抽取
func test_offer_deterministic() -> void:
	var a := RunState.new(); a.seed_value = 42
	var b := RunState.new(); b.seed_value = 42
	var party := ["fire01", "poison01", "water01"]
	for room in [1, 2, 3]:
		var oa := Relics.offer(a, room, party, a.reward_slots())
		var ob := Relics.offer(b, room, party, b.reward_slots())
		ok(oa == ob, "同一个种子，抽到的一样：%s vs %s" % [oa, ob])
		ok(oa.size() == 3, "三选一应有 3 件，实际 %d" % oa.size())
		var uniq := {}
		for id in oa: uniq[id] = true
		ok(uniq.size() == oa.size(), "一次提供里不重复")
		a.add(oa[0]); b.add(ob[0])

func test_offer_rules() -> void:
	var party := ["fire01", "water01"]
	var party_el := Relics.party_elems(party)
	for sd in 60:
		var run := RunState.new(); run.seed_value = sd
		var o := Relics.offer(run, 1, party, run.reward_slots())
		for id in o:
			ok(Relics.eligible(id, [], party), "种子 %d：抽到了不该出现的 %s" % [sd, id])
			ok(Relics.def(id)["rarity"] != "contract" and Relics.def(id)["rarity"] != "event", "契约和事件遗物不进普通奖励")
		ok(o.any(func(id): return not Relics._related(id, party_el)), "房间 1：至少 1 件和队伍元素无关（种子 %d：%s）" % [sd, o])
		for el in ["火", "水", "毒", "电"]:
			ok(o.filter(func(id): return Relics.elems(id).has(el)).size() <= 2, "同一元素最多 2 件")
	# 拿走所有普通、稀有、传说之后：池子空了也不出错
	var full := RunState.new()
	for id in Relics.all_ids(): full.relics.append(id)
	ok(Relics.offer(full, 1, party, full.reward_slots()).is_empty(), "池子空了返回空列表")

func test_offer_pity() -> void:
	var run := RunState.new(); run.seed_value = 9
	var party := ["fire01", "poison01", "water01"]
	var saw := false
	for i in 12:
		var o := Relics.offer(run, 1, party, run.reward_slots())
		if o.any(func(id): return Relics.def(id)["rarity"] == "legendary"): saw = true
		ok(run.no_legend <= 12, "保底计数正常")
	ok(saw, "12 次房间 1 的提供里应该出现过传说（保底）")

func test_contract_offer() -> void:
	var run := RunState.new(); run.seed_value = 3
	var o := Relics.offer_contracts(run)
	ok(o.size() == 3 and o.all(func(id): return Relics.def(id)["rarity"] == "contract"), "Boss：契约三选一")

# ---------------------------------------------------------------- 15 §10：儿童房、浴室的 10 件
func test_room_haystack() -> void:
	for pair in [[[], 2], [["r_haystack"], 3]]:
		var s := rb(pair[0])
		s.ground[Vector2i(3, 3)] = "高草"
		Rules.new(s).element_ground(Vector2i(3, 3), "火")
		ok(s.g(Vector2i(3, 3)) == "火焰" and int(s.gtime[Vector2i(3, 3)]) == pair[1], "干草堆 %s：草烧成的火持续 %d，实际 %s" % [pair[0], pair[1], s.gtime.get(Vector2i(3, 3))])

func test_room_pressed_flower() -> void:
	var s := rb(["r_pressed_flower"])
	var h := tough(s, "water01", "hero", Vector2i(3, 3))
	var h2 := tough(s, "fire01", "hero", Vector2i(5, 5))
	var e := tough(s, "crawler", "enemy", Vector2i(1, 1))
	s.ground[Vector2i(3, 3)] = "高草"; s.ground[Vector2i(1, 1)] = "高草"
	var r := Rules.new(s)
	r.damage(h, 2, "物理"); r.damage(h2, 2, "物理"); r.damage(e, 2, "物理")
	ok(h.hp == 9 and h2.hp == 8 and e.hp == 8, "压花：只有站在高草里的我方 −1（%d %d %d）" % [h.hp, h2.hp, e.hp])
	r.damage(h, 1, "物理")
	ok(h.hp == 9, "压花：1 点伤害被完全挡掉")
	r.damage(h, 1, "中毒")
	ok(h.hp == 8, "压花：中毒不算")

func test_room_weedkiller() -> void:
	for pair in [[[], "荆棘"], [["r_weedkiller"], "毒池"]]:
		var s := rb(pair[0])
		s.ground[Vector2i(3, 3)] = "低草"
		Rules.new(s).element_ground(Vector2i(3, 3), "毒")
		ok(s.g(Vector2i(3, 3)) == pair[1], "除草剂 %s：毒打草应变 %s，实际 %s" % [pair[0], pair[1], s.g(Vector2i(3, 3))])

func test_room_pinwheel() -> void:
	for pair in [[[], Vector2i(3, 2)], [["r_pinwheel"], Vector2i(3, 3)]]:
		var s := rb(pair[0])
		var h := tough(s, "elec01", "hero", Vector2i(3, 3))
		var e := s.add_unit("windup", "enemy", Vector2i(3, 4))
		e.intent = {"skill": "上弦拳", "dir": Vector2i(0, -1), "offset": Vector2i(0, -1)}
		Rules.new(s).execute_intent(e)
		ok(h.pos == pair[1] and h.hp == 9, "纸风车 %s：被风攻打中后在 %s，实际 %s" % [pair[0], pair[1], h.pos])

func test_room_open_window() -> void:
	for pair in [[[], "雾"], [["r_open_window"], ""]]:
		var s := rb(pair[0])
		var h := s.add_unit("elec01", "hero", Vector2i(1, 1))
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
		s.ground[Vector2i(4, 3)] = "雾"; s.gtime[Vector2i(4, 3)] = 3
		var r := Rules.new(s); r.actor = h
		r.push(e, Vector2i(1, 0), 2)
		ok(e.pos == Vector2i(5, 3) and s.g(Vector2i(4, 3)) == pair[1], "开着的窗 %s：推过去的雾应为「%s」，实际「%s」" % [pair[0], pair[1], s.g(Vector2i(4, 3))])

func test_room_shower_cap() -> void:
	var s := rb(["r_shower_cap"])
	var h := tough(s, "fire01", "hero", Vector2i(3, 3))
	var e := tough(s, "crawler", "enemy", Vector2i(3, 5))
	s.ground[Vector2i(4, 3)] = "水洼"; s.ground[Vector2i(4, 5)] = "水洼"
	var r := Rules.new(s)
	r.walk(h, [Vector2i(4, 3)]); r.walk(e, [Vector2i(4, 5)])
	ok(not h.wet and e.wet, "浴帽：我方进水洼不潮湿，敌人照常")

func test_room_soap() -> void:
	for pair in [[[], "水洼", 0], [["r_soap"], "泡沫", 5]]:
		var s := rb(pair[0])
		s.ground[Vector2i(3, 3)] = "水洼"
		Rules.new(s).element_ground(Vector2i(3, 3), "水")
		ok(s.g(Vector2i(3, 3)) == pair[1], "肥皂 %s：水打水洼应为 %s，实际 %s" % [pair[0], pair[1], s.g(Vector2i(3, 3))])
		if pair[2] > 0: ok(int(s.gtime.get(Vector2i(3, 3), 0)) == pair[2], "肥皂：泡沫持续 5 轮")

func test_room_fuse_wire() -> void:
	var s := rb(["r_fuse_wire"])
	var h := tough(s, "fire01", "hero", Vector2i(3, 3)); h.wet = true
	var e := tough(s, "crawler", "enemy", Vector2i(4, 3)); e.wet = true
	Rules.new(s).elec_at(e.pos, 1)
	ok(h.hp == 10 and e.hp == 8, "保险丝：第一次导电我方不受伤（%d），敌人照常（%d）" % [h.hp, e.hp])
	Rules.new(s).elec_at(e.pos, 1)
	ok(h.hp == 8, "保险丝只管第一次（%d）" % h.hp)

func test_room_rcd() -> void:
	for pair in [[[], 9], [["r_rcd"], 10]]:
		var s := rb(pair[0])
		var h := tough(s, "fire01", "hero", Vector2i(3, 3))
		var e := s.add_unit("sparker", "enemy", Vector2i(3, 4))
		var r := Rules.new(s); r.actor = e
		r.elec_at(h.pos, 1)
		ok(h.hp == pair[1], "漏电保护 %s：敌人的电打我方剩 %d，实际 %d" % [pair[0], pair[1], h.hp])
	var s2 := rb(["r_rcd"])
	var e2 := tough(s2, "crawler", "enemy", Vector2i(3, 3))
	var h2 := s2.add_unit("elec01", "hero", Vector2i(1, 1))
	var r2 := Rules.new(s2); r2.actor = h2
	r2.elec_at(e2.pos, 1)
	ok(e2.hp == 9, "漏电保护不减我方打敌人")

func test_room_bath_heater() -> void:
	for pair in [[[], 10], [["r_bath_heater"], 8]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3)); e.wet = true
		s.ground[Vector2i(3, 3)] = "泡沫"; s.gtime[Vector2i(3, 3)] = 3
		Rules.new(s).scene_phase()
		ok(e.hp == pair[1], "浴霸 %s：站在泡沫上的潮湿敌人剩 %d，实际 %d" % [pair[0], pair[1], e.hp])

# ---------------------------------------------------------------- 17 §9：厨房遗物
func test_kitchen_spatula() -> void:
	for pair in [[[], 2], [["r_spatula"], 3]]:
		var s := rb(pair[0])
		s.ground[Vector2i(4, 3)] = "火炉"
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
		Rules.new(s).push(e, Vector2i(1, 0), 1)
		ok(e.burn == pair[1], "锅铲 %s：撞火炉烧 %d 层，实际 %d" % [pair[0], pair[1], e.burn])

func test_kitchen_oven_mitt_and_god() -> void:
	for id in ["r_oven_mitt", "r_kitchen_god"]:
		var s := rb([id])
		var h := tough(s, "water01", "hero", Vector2i(2, 3))
		var e := tough(s, "crawler", "enemy", Vector2i(2, 5))
		s.ground[Vector2i(3, 3)] = "灶火"; s.gtime[Vector2i(3, 3)] = 2
		s.ground[Vector2i(3, 5)] = "灶火"; s.gtime[Vector2i(3, 5)] = 2
		var r := Rules.new(s)
		r.walk(h, [Vector2i(3, 3)]); r.walk(e, [Vector2i(3, 5)])
		ok(h.burn == 0 and e.burn > 0, "%s：我方走进灶火不叠燃烧（%d），敌人照常（%d）" % [id, h.burn, e.burn])
	var s2 := rb(["r_kitchen_god"])
	s2.ground[Vector2i(3, 3)] = "火炉"
	Rules.new(s2).scene_phase()
	var lit := 0
	for d in Rules.D4:
		if s2.g(Vector2i(3, 3) + d) == "灶火": lit += 1
	ok(lit == 2, "灶王爷的画像：火炉每次点 2 格，实际 %d" % lit)
	ok(Relics.def("r_kitchen_god")["excludes"].has("r_oven_mitt"), "灶王爷的画像和隔热手套互斥")

func test_kitchen_dish_soap() -> void:
	for pair in [[[], "油渍"], [["r_dish_soap"], ""]]:
		var s := rb(pair[0])
		s.ground[Vector2i(3, 3)] = "油渍"
		Rules.new(s).element_ground(Vector2i(3, 3), "水")
		ok(s.g(Vector2i(3, 3)) == pair[1], "洗洁精 %s：水打油渍应为「%s」，实际「%s」" % [pair[0], pair[1], s.g(Vector2i(3, 3))])

func test_kitchen_pot_lid() -> void:
	for pair in [[[], "灶火", "灶火", "灶火"], [["r_pot_lid"], "", "", "水洼"]]:
		var s := rb(pair[0])
		var r := Rules.new(s)
		var i := 1
		for el in ["水", "风", "霜"]:
			var c := Vector2i(i, 3)
			s.ground[c] = "灶火"; s.gtime[c] = 2
			r.element_ground(c, el)
			ok(s.g(c) == pair[i], "锅盖 %s：%s 打灶火应为「%s」，实际「%s」" % [pair[0], el, pair[i], s.g(c)])
			i += 1

func test_kitchen_fryer() -> void:
	for pair in [[[], 3], [["r_fryer"], 5]]:
		var s := rb(pair[0])
		s.ground[Vector2i(3, 3)] = "油渍"
		Rules.new(s).element_ground(Vector2i(3, 3), "火")
		ok(s.g(Vector2i(3, 3)) == "火焰" and int(s.gtime[Vector2i(3, 3)]) == pair[1], "炸锅 %s：油火 %d 轮，实际 %s" % [pair[0], pair[1], s.gtime.get(Vector2i(3, 3))])

func test_kitchen_pressure_cooker() -> void:
	for pair in [[[], "雾", 10], [["r_pressure_cooker"], "", 8]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
		s.ground[Vector2i(3, 3)] = "雾"; s.gtime[Vector2i(3, 3)] = 3
		Rules.new(s).element_ground(Vector2i(3, 3), "火")
		ok(s.g(Vector2i(3, 3)) == pair[1] and e.hp == pair[2], "高压锅 %s：火打雾 →「%s」、敌人剩 %d，实际「%s」%d" % [pair[0], pair[1], pair[2], s.g(Vector2i(3, 3)), e.hp])

func test_kitchen_timer() -> void:
	for pair in [[[], 2], [["r_kitchen_timer"], 1]]:
		var s := rb(pair[0])
		s.ground[Vector2i(3, 3)] = "火炉"
		var lit := 0
		for t in [1, 2]:
			s.turn_no = t
			Rules.new(s).scene_phase()
		for c in s.ground.keys():
			if s.g(c) == "灶火": lit += 1
		ok(lit == pair[1], "厨房定时器 %s：两轮点 %d 次，实际 %d" % [pair[0], pair[1], lit])

# ---------------------------------------------------------------- 后院（18 §9）
func test_backyard_watering_can_and_fertilizer() -> void:
	for pair in [[[], "", "低草"], [["r_watering_can"], "低草", "低草"], [["r_fertilizer"], "", "高草"]]:
		var s := rb(pair[0])
		var r := Rules.new(s)
		r.element_ground(Vector2i(2, 2), "水")
		r.element_ground(Vector2i(4, 4), "草")
		ok(s.g(Vector2i(2, 2)) == pair[1] and s.g(Vector2i(4, 4)) == pair[2], "%s：水打空地「%s」、草打空地「%s」，实际「%s」「%s」" % [pair[0], pair[1], pair[2], s.g(Vector2i(2, 2)), s.g(Vector2i(4, 4))])

func test_backyard_straw_hat() -> void:
	for pair in [[[], false], [["r_straw_hat"], true]]:
		var s := rb(pair[0])
		var h := tough(s, "water01", "hero", Vector2i(3, 3))
		s.ground[Vector2i(3, 3)] = "低草"
		ok(Rules.new(s).hidden(h) == pair[1], "稻草帽 %s：低草上藏身 %s" % [pair[0], pair[1]])

func test_backyard_shears() -> void:
	for pair in [[[], 2], [["r_shears"], 0]]:
		var s := rb(pair[0])
		var h := tough(s, "water01", "hero", Vector2i(3, 1))
		var v := s.add_unit("vine", "enemy", Vector2i(3, 4))
		v.intent = {"skill": "缠", "dir": Vector2i(0, -1), "offset": Vector2i(0, -1)}
		Rules.new(s).execute_intent(v)
		ok(h.pos == Vector2i(3, 3) and h.rooted == pair[1], "园艺剪 %s：照样被拉过来，定身 %d，实际 %d" % [pair[0], pair[1], h.rooted])

func test_backyard_rope_ladder() -> void:
	for pair in [[[], false], [["r_rope_ladder"], true]]:
		var s := rb(pair[0])
		var h := tough(s, "water01", "hero", Vector2i(3, 3))
		s.ground[Vector2i(4, 3)] = "坑洞"
		Rules.new(s).push(h, Vector2i(1, 0), 1)
		ok(h.alive == pair[1], "绳梯 %s：推进坑里还在场上 %s" % [pair[0], pair[1]])
		if pair[1]: ok(h.pos == Vector2i(3, 3) and h.hp == 7, "绳梯：退回原处、受 3 点，实际 %s %d" % [h.pos, h.hp])

func test_backyard_picnic_basket() -> void:
	var s := rb(["r_picnic_basket"])
	Relics.battle_start(s)
	var n := s.ground.values().filter(func(g): return g == "高草").size()
	ok(n == 4, "野餐篮：开局 4 格高草，实际 %d" % n)

func test_backyard_cicada_shell() -> void:
	for pair in [[[], 5], [["r_cicada_shell"], 7]]:
		var s := rb(pair[0])
		s.phase = "enemy"
		var h := tough(s, "water01", "hero", Vector2i(6, 6))
		h.hp = 5
		var o := Flow.place_enemy(s, "oak", Vector2i(3, 3), {"boss": true})
		Rules.new(s).damage(o, 8, "物理")
		Flow.new(s, {"goal": "boss"}).resolve_phases()
		ok(o.kind == "oak2" and h.hp == pair[1], "蝉蜕 %s：Boss 换阶段我方回到 %d 血，实际 %d" % [pair[0], pair[1], h.hp])

func test_backyard_treehouse_key() -> void:
	for pair in [[[], 5], [["r_treehouse_key"], 6]]:
		var s := rb(pair[0])
		var h := tough(s, "water01", "hero", Vector2i(3, 3))
		h.hp = 5
		var h2 := tough(s, "fire01", "hero", Vector2i(5, 5))
		h2.hp = 5
		s.ground[Vector2i(3, 3)] = "高草"
		Rules.new(s).dot_phase()
		ok(h.hp == pair[1] and h2.hp == 5, "树屋的钥匙 %s：高草里回到 %d，草外不回，实际 %d / %d" % [pair[0], pair[1], h.hp, h2.hp])

# ---------------------------------------------------------------- 通用属性遗物（13 §6.9）
func test_stat_hp_move_shield() -> void:
	for t in [[[], 0, 0, 0], [["r_warm_milk"], 1, 0, 0], [["r_birthday_cake"], 2, 0, 0], [["r_warm_milk", "r_birthday_cake"], 3, 0, 0],
			[["r_roller_skates"], 0, 1, 0], [["r_bandaid"], 0, 0, 1]]:
		for id in t[0]: tested[id] = true
		var s := Levels.build(0, ["fire01", "water01", "elec01"], t[0], 5)
		for h in s.alive_units("hero"):
			var d := Data.unit_def(h.kind)
			ok(h.max_hp == int(d["hp"]) + t[1] and h.hp == h.max_hp, "%s：%s 血量 %d/%d，应为 %d" % [t[0], h.kind, h.hp, h.max_hp, int(d["hp"]) + t[1]])
			ok(h.move == int(d["move"]) + t[2], "%s：%s 移动 %d，应为 %d" % [t[0], h.kind, h.move, int(d["move"]) + t[2]])
			ok(h.shield == t[3], "%s：%s 开场护盾 %d，应为 %d" % [t[0], h.kind, h.shield, t[3]])
		for e in s.alive_units("enemy"):
			ok(e.max_hp == int(Data.unit_def(e.kind)["hp"]) or e.elite or e.boss, "%s：敌人血量不变" % [t[0]])
			ok(e.shield == 0, "%s：敌人没有护盾" % [t[0]])

func test_stat_new_shoes() -> void:
	var s := rb(["r_new_shoes"])
	var h := s.add_unit("water01", "hero", Vector2i(3, 3))
	var e := s.add_unit("crawler", "enemy", Vector2i(6, 6))
	var r := Rules.new(s)
	var ev := r.start_player_turn()
	ok(h.move_range() == 6 and e.move_range() == 3, "新鞋子：第 1 回合我方移动 4+2，敌人不变（%d / %d）" % [h.move_range(), e.move_range()])
	ok(has_ev(ev, "relic", "id", "r_new_shoes"), "新鞋子发遗物事件")
	ok(h.clone().move_range() == 6, "预览克隆也带着这回合的移动")
	r.start_player_turn()
	ok(h.move_range() == 4, "新鞋子：第 2 回合恢复 4，实际 %d" % h.move_range())

func test_stat_wool_sweater() -> void:
	var s := rb(["r_wool_sweater"])
	var h := s.add_unit("water01", "hero", Vector2i(3, 3))
	var e := s.add_unit("crawler", "enemy", Vector2i(6, 6))
	var r := Rules.new(s)
	r.start_player_turn()
	ok(h.shield == 0, "毛衣：第 1 回合还没有护盾")
	var ev := r.start_player_turn()
	ok(h.shield == 2 and e.shield == 0, "毛衣：第 2 回合我方各得 2 护盾，敌人不得（%d / %d）" % [h.shield, e.shield])
	ok(has_ev(ev, "relic", "id", "r_wool_sweater"), "毛衣发遗物事件")
	r.start_player_turn()
	ok(h.shield == 2, "毛衣：第 3 回合不再给")

## 水弹 1 点打 10 血的敌人：不带 9，带遗物 8
func _hit_with(ids: Array, turn := 0, elite := false, target_side := "enemy") -> GState.GUnit:
	var s := rb(ids)
	s.turn_no = turn; s.phase = "player"
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	var e := tough(s, "crawler", target_side, Vector2i(3, 4))
	e.elite = elite
	Rules.new(s).cast(w, sk("water01", "水弹"), e.pos, Vector2i(0, -1))
	return e

func test_stat_damage() -> void:
	ok(_hit_with([]).hp == 9, "基线：水弹 1 点")
	ok(_hit_with(["r_wooden_sword"]).hp == 8, "木剑：水弹 1+1")
	ok(_hit_with(["r_wooden_sword"], 0, false, "hero").hp == 9, "木剑：打到队友不加")
	ok(_hit_with(["r_grumpy"], 1).hp == 8, "起床气：第 1 回合 +1")
	ok(_hit_with(["r_grumpy"], 2).hp == 9, "起床气：第 2 回合不加")
	ok(_hit_with(["r_tin_soldier"]).hp == 9, "锡兵：普通敌人不加")
	ok(_hit_with(["r_tin_soldier"], 0, true).hp == 8, "锡兵：精英 +1")
	ok(_hit_with(["r_wooden_sword", "r_grumpy", "r_tin_soldier"], 1, true).hp == 6, "三件叠加：1+3")
	# 电：加在潮湿翻倍之前，只加给敌人，导电到队友不加
	for pair in [[[], 8, 9], [["r_wooden_sword"], 6, 9]]:
		var s := rb(pair[0])
		var el := s.add_unit("elec01", "hero", Vector2i(3, 5))
		var e := tough(s, "crawler", "enemy", Vector2i(3, 4)); e.wet = true
		var h := tough(s, "fire01", "hero", Vector2i(3, 3))
		s.ground[Vector2i(3, 4)] = "水洼"; s.ground[Vector2i(3, 3)] = "水洼"
		var r := Rules.new(s)
		var ev := r.cast(el, sk("elec01", "触电"), e.pos, Vector2i(0, -1))
		ok(e.hp == pair[1] and h.hp == pair[2], "木剑 %s：触电打潮湿敌人 hp %d（应 %d），导电到队友 hp %d（应 %d）" % [pair[0], e.hp, pair[1], h.hp, pair[2]])
		if pair[0].size(): ok(has_ev(ev, "relic", "id", "r_wooden_sword"), "木剑发遗物事件")
	# 0 伤害的技能不加
	var s2 := rb(["r_wooden_sword", "r_grumpy"])
	s2.turn_no = 1; s2.phase = "player"
	var p := s2.add_unit("poison01", "hero", Vector2i(3, 6))
	var e2 := tough(s2, "crawler", "enemy", Vector2i(3, 5))
	Rules.new(s2).cast(p, sk("poison01", "吐息"), e2.pos, Vector2i(0, -1))
	ok(e2.hp == 10, "木剑 / 起床气：没有伤害的技能不加（hp %d）" % e2.hp)

func test_stat_old_teddy() -> void:
	var s := rb(["r_old_teddy"])
	var a := s.add_unit("water01", "hero", Vector2i(3, 3))
	var b := s.add_unit("fire01", "hero", Vector2i(5, 5))
	var r := Rules.new(s)
	r.damage(a, 99, "物理")
	ok(a.alive and a.hp == 1, "旧玩偶熊：第一次倒下留 1 血（hp %d）" % a.hp)
	ok(has_ev(r.ev, "relic", "id", "r_old_teddy"), "旧玩偶熊发遗物事件")
	r.damage(b, 99, "物理")
	ok(not b.alive, "旧玩偶熊：每场只救一次")
	var s2 := rb([])
	var c := s2.add_unit("water01", "hero", Vector2i(3, 3))
	Rules.new(s2).damage(c, 99, "物理")
	ok(not c.alive, "不带遗物照常倒下")
	var s3 := rb(["r_old_teddy"])
	var e := s3.add_unit("crawler", "enemy", Vector2i(3, 3))
	Rules.new(s3).damage(e, 99, "物理")
	ok(not e.alive, "旧玩偶熊不救敌人")

# ---------------------------------------------------------------- 门外的路（22 §4.6）
func _car_lane(s: GState) -> void:
	s.battle_seed = 3
	s.hazard_rules = [{"id": "car", "n": 1, "from": 1, "every": 1, "lanes": [{"row": 3, "side": -1}]}]

func test_street_kneepads_bumper() -> void:
	for ids in [[], ["r_kneepads", "r_bumper"]]:
		var s := rb(ids)
		var h := tough(s, "water01", "hero", Vector2i(2, 3))
		var e := tough(s, "crawler", "enemy", Vector2i(6, 3))
		var r := Rules.new(s)
		r.push(h, Vector2i(-1, 0), 3)
		r.push(e, Vector2i(1, 0), 3)
		var on: bool = ids.size() > 0
		ok(10 - h.hp == (0 if on else 1) and 10 - e.hp == (2 if on else 1), "护膝 / 保险杠 %s：我方撞墙 %d，敌人撞墙 %d" % [ids, 10 - h.hp, 10 - e.hp])
		if on: ok(has_ev(r.ev, "relic", "id", "r_kneepads") and has_ev(r.ev, "relic", "id", "r_bumper"), "护膝、保险杠发遗物事件")

func test_street_flashlight_blackout() -> void:
	var s := rb(["r_flashlight"])
	var m := tough(s, "streetman", "enemy", Vector2i(3, 3))
	tough(s, "water01", "hero", Vector2i(3, 4))
	ok(Rules.new(s).guard_why(m) == "lit", "手电筒：我方提着灯，照亮了等车的人")
	var s2 := rb(["r_blackout"])
	var m2 := tough(s2, "streetman", "enemy", Vector2i(3, 3))
	tough(s2, "lamppost", "enemy", Vector2i(3, 4))
	ok(Rules.new(s2).guard_why(m2) == "", "停电通知：敌方的路灯不亮")

func test_street_coin_jar() -> void:
	var s := rb(["r_coin_jar"])
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3), 1)
	s.phase = "scene"
	var r := Rules.new(s)
	r.damage(e, 1, "燃烧")
	ok(s.gold == 3 and has_ev(r.ev, "relic", "id", "r_coin_jar"), "零钱罐：烧死的敌人 +3 金，实际 %d" % s.gold)

func test_street_hi_vis() -> void:
	for pair in [[[], 8], [["r_hi_vis"], 10]]:
		var s := rb(pair[0])
		_car_lane(s)
		var h := tough(s, "water01", "hero", Vector2i(2, 3))
		Rules.new(s).drop_hazards(1)
		Rules.new(s).hazard_phase()
		ok(h.hp == pair[1], "反光背心 %s：被车撞后 %d 血，实际 %d" % [pair[0], pair[1], h.hp])

func test_street_tape() -> void:
	for pair in [[[], 2], [["r_tape"], 1]]:
		var s := rb(pair[0])
		var h := tough(s, "fire01", "hero", Vector2i(3, 3))
		h.wet = true
		Rules.new(s).elec_at(Vector2i(3, 3), 1)
		ok(10 - h.hp == pair[1], "电工胶带 %s：潮湿被电 %d 点，实际 %d" % [pair[0], pair[1], 10 - h.hp])

func test_street_rush_hour() -> void:
	var s := rb(["r_rush_hour"])
	_car_lane(s)
	s.hazard_rules[0]["every"] = 3
	s.hazard_rules[0]["lanes"].append({"row": 5, "side": 1})
	var r := Rules.new(s)
	r.drop_hazards(2)
	ok(s.hazards.size() == 16 and has_ev(r.ev, "relic", "id", "r_rush_hour"), "晚高峰：每轮都来车，多一条车道，实际 %d 格" % s.hazards.size())
	var e := tough(s, "crawler", "enemy", Vector2i(3, 5))
	Rules.new(s).hazard_phase()
	ok(10 - e.hp == 3, "晚高峰：车撞 2 + 撞击加成 1，实际 %d" % (10 - e.hp))

# ---------------------------------------------------------------- 屋顶（22 §3.6）
func test_roof_mittens() -> void:
	for pair in [[[], 1], [["r_mittens"], 0]]:
		var s := rb(pair[0])
		var h := tough(s, "water01", "hero", Vector2i(2, 3))
		s.ground[Vector2i(3, 3)] = "积雪"
		Rules.new(s).push(h, Vector2i(1, 0), 1)
		ok(h.chill == pair[1], "连指手套 %s：进积雪冰冷 %d，实际 %d" % [pair[0], pair[1], h.chill])

func test_roof_crampons() -> void:
	for pair in [[[], Vector2i(7, 3)], [["r_crampons"], Vector2i(3, 3)]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(2, 3))
		for x in range(3, 8): s.ground[Vector2i(x, 3)] = "冰面"
		Rules.new(s).push(e, Vector2i(1, 0), 1)
		ok(e.pos == pair[1], "防滑钉 %s：冰面上停在 %s，实际 %s" % [pair[0], pair[1], e.pos])

func test_roof_snow_boots() -> void:
	for pair in [[[], Vector2i(2, 4)], [["r_snow_boots"], Vector2i(2, 3)]]:
		var s := rb(pair[0])
		var h := tough(s, "water01", "hero", Vector2i(2, 3))
		var e := tough(s, "crawler", "enemy", Vector2i(5, 3))
		s.ground[Vector2i(2, 3)] = "瓦坡↓"
		s.ground[Vector2i(5, 3)] = "瓦坡↓"
		var r := Rules.new(s)
		r.conveyor_phase()
		ok(h.pos == pair[1] and e.pos == Vector2i(5, 4), "雪地靴 %s：我方停在 %s，敌人照样滑，实际 %s" % [pair[0], pair[1], h.pos])
		if pair[0].size(): ok(has_ev(r.ev, "relic", "id", "r_snow_boots"), "雪地靴发遗物事件")

func test_roof_snowglobe() -> void:
	var s := rb(["r_snowglobe"])
	Relics.battle_start(s)
	var n := s.ground.values().filter(func(g): return g == "积雪").size()
	ok(n == 4, "雪景球：开局 4 格积雪，实际 %d" % n)

func test_roof_eaves() -> void:
	for pair in [[[], 3], [["r_eaves"], 5]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
		e.elite = true
		s.ground[Vector2i(4, 3)] = "坑洞"
		Rules.new(s).push(e, Vector2i(1, 0), 1)
		ok(10 - e.hp == pair[1] and e.pos == Vector2i(3, 3), "屋檐 %s：精英掉坑 %d 点，实际 %d" % [pair[0], pair[1], 10 - e.hp])

func test_roof_chilblain() -> void:
	for pair in [[[], 1], [["r_chilblain"], 2]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(6, 3))
		e.chill = 1
		Rules.new(s).push(e, Vector2i(1, 0), 3)
		ok(10 - e.hp == pair[1], "冻疮 %s：冰冷的敌人撞墙 %d 点，实际 %d" % [pair[0], pair[1], 10 - e.hp])
	var s2 := rb(["r_chilblain"])
	var e2 := tough(s2, "crawler", "enemy", Vector2i(6, 3))
	Rules.new(s2).push(e2, Vector2i(1, 0), 3)
	ok(10 - e2.hp == 1, "冻疮：不冰冷的敌人照常 1 点")

func test_roof_icicle_charm() -> void:
	for pair in [[[], ""], [["r_icicle_charm"], "积雪"]]:
		var s := rb(pair[0])
		Rules.new(s).element_ground(Vector2i(4, 4), "霜")
		ok(s.g(Vector2i(4, 4)) == pair[1], "冰溜子挂坠 %s：霜攻打中空地变成「%s」，实际「%s」" % [pair[0], pair[1], s.g(Vector2i(4, 4))])

func test_roof_north_wind() -> void:
	for pair in [[[], Vector2i(4, 3)], [["r_north_wind"], Vector2i(7, 3)]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
		var r := Rules.new(s)
		r.aura_phase()
		r.status_countdown()
		r.push(e, Vector2i(1, 0), 1)
		ok(e.pos == pair[1], "北风 %s：敌方回合开始冰冷，我方回合推它滑到 %s，实际 %s" % [pair[0], pair[1], e.pos])

# ---------------------------------------------------------------- 策划案 20：冰柜雪人、烛泪的专属遗物
func test_frost01_relics() -> void:
	var s := rb(["r_ice_tray"])
	var f := s.add_unit("frost01", "hero", Vector2i(3, 6))
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
	e.wet = true
	Rules.new(s).cast(f, sk("frost01", "飘雪"), e.pos, Vector2i(0, -1))
	ok(e.frozen == 3, "冰格：冻结 3 轮，实际 %d" % e.frozen)
	var s2 := rb(["r_old_scarf"])
	var f2 := tough(s2, "frost01", "hero", Vector2i(3, 3))
	Rules.new(s2).damage(f2, 1, "火")
	ok(f2.hp == 9, "旧围巾：火攻不多 1 点")
	var s3 := rb(["r_ice_skates"])
	var f3 := s3.add_unit("frost01", "hero", Vector2i(1, 3))
	var e3 := tough(s3, "crawler", "enemy", Vector2i(3, 3))
	e3.wet = false
	var r3 := Rules.new(s3)
	var ic: Dictionary = r3.mod_skill(sk("frost01", "冰锥"))
	ok(int(ic["area"]["cells"][0]["dist"]) == 2, "冰刀鞋：冰锥推 2 格")
	var s4 := rb(["r_ice_hammer"])
	var f4 := s4.add_unit("frost01", "hero", Vector2i(3, 4))
	var e4 := tough(s4, "crawler", "enemy", Vector2i(3, 3))
	e4.frozen = 1
	var ev := Rules.new(s4).cast(f4, sk("frost01", "碎冰"), e4.pos, Vector2i(0, -1))
	ok(e4.hp == 10 - 4 and has_ev(ev, "relic", "id", "r_ice_hammer"), "冰锤：碎冰 4 点，实际 %d" % (10 - e4.hp))
	ok(not Relics.eligible("r_ice_tray", [], ["fire01", "poison01", "water01"]), "专属：没带冰柜雪人不出现")
	ok(Relics.eligible("r_ice_tray", [], ["fire01", "frost01", "water01"]), "专属：带了就出现")

func test_grass01_relics() -> void:
	var s := rb(["r_rose_thorn"])
	var g := s.add_unit("grass01", "hero", Vector2i(1, 1))
	Rules.new(s).cast(g, sk("grass01", "荆棘丛"), Vector2i(4, 3), Vector2i.ZERO)
	ok(s.g(Vector2i(5, 4)) == "低草" and s.g(Vector2i(3, 2)) == "低草", "玫瑰刺：荆棘丛 3×3")
	var s2 := rb(["r_shower_head"])
	var g2 := s2.add_unit("grass01", "hero", Vector2i(0, 0))
	g2.loadout = ["n_grass01_photo"]; Rules._rule_cache.clear()
	var w := tough(s2, "water01", "hero", Vector2i(4, 4))
	w.hp = 5; s2.ground[Vector2i(4, 4)] = "低草"
	var ev := Rules.new(s2).dot_phase()
	ok(w.hp == 7 and has_ev(ev, "relic", "id", "r_shower_head"), "花洒：光合回 2 血，实际 %d" % w.hp)
	var s3 := rb(["r_morning_glory"])
	var g3 := s3.add_unit("grass01", "hero", Vector2i(1, 3))
	var e := tough(s3, "crawler", "enemy", Vector2i(3, 3))
	s3.ground[Vector2i(3, 3)] = "低草"
	Rules.new(s3).cast(g3, sk("grass01", "缠根"), e.pos, Vector2i.ZERO)
	ok(e.rooted == 3, "牵牛花：缠根定身 3 轮，实际 %d" % e.rooted)
	var s4 := rb(["r_seed_bag"])
	var g4 := s4.add_unit("grass01", "hero", Vector2i(3, 3))
	Relics.battle_start(s4)
	ok(s4.g(Vector2i(2, 4)) == "低草" and s4.g(Vector2i(4, 2)) == "低草", "种子袋：开局周围长低草")
	ok(not Relics.eligible("r_seed_bag", [], ["fire01", "poison01", "water01"]), "专属：没带种子娃娃不出现")
	Rules._rule_cache.clear()

func test_wind01_relics() -> void:
	var s := rb(["r_big_pinwheel"])
	var f := s.add_unit("wind01", "hero", Vector2i(3, 3))
	var e := tough(s, "crawler", "enemy", Vector2i(4, 3))
	Rules.new(s).cast(f, sk("wind01", "旋风"), f.pos, Vector2i.ZERO)
	ok(e.pos == Vector2i(6, 3), "大风车：旋风推 2 格，实际 %s" % e.pos)
	var s2 := rb(["r_teru_teru"])
	var f2 := s2.add_unit("wind01", "hero", Vector2i(3, 7))
	s2.ground[Vector2i(3, 6)] = "雾"; s2.gtime[Vector2i(3, 6)] = 3
	Rules.new(s2).cast(f2, sk("wind01", "卷走"), Vector2i(3, 6), Vector2i(0, -1))
	ok(s2.g(Vector2i(3, 3)) == "雾", "晴天娃娃：卷走挪 3 格")
	var s3 := rb(["r_paper_plane"])
	var f3 := s3.add_unit("wind01", "hero", Vector2i(3, 6))
	f3.loadout = ["n_wind01_puff", "n_wind01_swirl"]; Rules._rule_cache.clear()
	tough(s3, "crawler", "enemy", Vector2i(3, 3))
	Rules.new(s3).cast(f3, sk("wind01", "一口气"), Vector2i(3, 3), Vector2i(0, -1))
	ok(f3.move_cap == 3, "纸飞机：回旋走 3 格，实际 %d" % f3.move_cap)
	var s4 := rb(["r_crayon_star"])
	var f4 := tough(s4, "wind01", "hero", Vector2i(3, 3))
	Rules.new(s4).element_unit(f4, "火")
	ok(f4.burn == 1, "蜡笔星星：纸身不多 1 层燃烧，实际 %d" % f4.burn)
	ok(Relics.eligible("r_crayon_star", [], ["wind01"]), "专属：带了纸风车就出现")
	Rules._rule_cache.clear()

func test_wax01_relics() -> void:
	var s := rb(["r_crayon"])
	var w := s.add_unit("wax01", "hero", Vector2i(3, 6))
	Rules.new(s).cast(w, sk("wax01", "蜡墙"), Vector2i(3, 4), Vector2i(0, -1))
	ok(s.g(Vector2i(1, 4)) == "蜡块" and s.g(Vector2i(5, 4)) == "蜡块", "蜡笔：蜡墙 5 格宽")
	var s2 := rb(["r_wax_seal"])
	var w2 := s2.add_unit("wax01", "hero", Vector2i(3, 4))
	var e2 := tough(s2, "crawler", "enemy", Vector2i(3, 3))
	e2.rooted = 2
	Rules.new(s2).cast(w2, sk("wax01", "蜡封"), e2.pos, Vector2i(0, -1))
	ok(e2.hp == 10 - 2, "火漆印章：打定身的敌人 +1，实际 %d" % (10 - e2.hp))
	var s3 := rb(["r_birthday_candle"])
	s3.add_unit("wax01", "hero", Vector2i(0, 0))
	s3.ground[Vector2i(4, 4)] = "熔蜡"
	Rules.new(s3).element_ground(Vector2i(4, 4), "火")
	ok(int(s3.gtime.get(Vector2i(4, 4), 0)) == 6, "生日蜡烛：熔蜡点着烧 6 轮")
	var s4 := rb(["r_tear_bottle"])
	var w4 := s4.add_unit("wax01", "hero", Vector2i(3, 3))
	var e4 := tough(s4, "crawler", "enemy", Vector2i(4, 3))
	s4.ground[Vector2i(6, 6)] = "熔蜡"
	Rules.new(s4).damage(w4, 99, "物理")
	ok(s4.g(Vector2i(6, 6)) == "蜡块" and e4.rooted == 2, "蜡泪瓶：倒下时熔蜡凝固、相邻敌人定身 2 轮")

func test_train01_relics() -> void:
	var s := rb(["r_windup_key"])
	var t := s.add_unit("train01", "hero", Vector2i(0, 3))
	var e := tough(s, "crawler", "enemy", Vector2i(4, 3))
	var ev := Rules.new(s).cast(t, sk("train01", "冲刺"), e.pos, Vector2i(1, 0))
	ok(e.hp == 10 - 3 and has_ev(ev, "relic", "id", "r_windup_key"), "发条钥匙：冲刺 3 点，实际 %d" % (10 - e.hp))
	var s2 := rb(["r_switch_track"])
	var t2 := s2.add_unit("train01", "hero", Vector2i(3, 7))
	Rules.new(s2).cast(t2, sk("train01", "铺轨"), Vector2i(3, 6), Vector2i(0, -1))
	ok(s2.g(Vector2i(3, 3)) == "玩具轨道↑" and s2.g(Vector2i(3, 2)) == "", "道岔：铺轨 4 格")
	var s3 := rb(["r_tin_passengers"])
	var t3 := s3.add_unit("train01", "hero", Vector2i(0, 3))
	t3.loadout = ["n_train01_dash", "n_train01_car"]; Rules._rule_cache.clear()
	var a := s3.add_unit("water01", "hero", Vector2i(0, 2))
	var b := s3.add_unit("elec01", "hero", Vector2i(0, 4))
	Rules.new(s3).cast(t3, sk("train01", "冲刺"), Vector2i(7, 3), Vector2i(1, 0))
	ok(t3.pos == Vector2i(7, 3) and a.pos.x >= 6 and b.pos.x >= 6, "锡兵乘客：车厢带 2 个队友，实际 %s %s" % [a.pos, b.pos])
	var s4 := rb(["r_old_tin"])
	var t4 := tough(s4, "train01", "hero", Vector2i(3, 3))
	var r := Rules.new(s4)
	r.damage(t4, 1, "物理"); r.damage(t4, 1, "物理")
	ok(t4.hp == 10 and has_ev(r.ev, "relic", "id", "r_old_tin"), "旧铁皮：每轮挡 2 次")
	ok(not Relics.eligible("r_old_tin", [], ["fire01", "poison01", "water01"]), "专属：没带小火车不出现")
	ok(Relics.eligible("r_old_tin", [], ["train01"]), "专属：带了小火车就出现")
	Rules._rule_cache.clear()

func test_bubble01_relics() -> void:
	var s := rb(["r_bubble_gun"])
	var b := s.add_unit("bubble01", "hero", Vector2i(3, 6))
	Rules.new(s).cast(b, sk("bubble01", "泡泡水"), Vector2i(3, 3), Vector2i.ZERO)
	ok(s.g(Vector2i(2, 3)) == "泡沫" and s.g(Vector2i(3, 2)) == "泡沫", "泡泡枪：十字 5 格变泡沫")
	var s2 := rb(["r_soap_dish"])
	var b2 := s2.add_unit("bubble01", "hero", Vector2i(3, 3))
	var ev := Rules.new(s2).cast(b2, sk("bubble01", "泡泡盾"), b2.pos, Vector2i.ZERO)
	ok(b2.shield == 2 and has_ev(ev, "relic", "id", "r_soap_dish"), "肥皂盒：泡泡盾 +2")
	var s3 := rb(["r_rainbow_film"])
	var b3 := s3.add_unit("bubble01", "hero", Vector2i(1, 3))
	var e := tough(s3, "crawler", "enemy", Vector2i(3, 3))
	Rules.new(s3).cast(b3, sk("bubble01", "困泡"), e.pos, Vector2i.ZERO)
	ok(e.frozen == 2, "彩虹膜：困泡 2 轮，实际 %d" % e.frozen)
	var s4 := rb(["r_bottle_cap"])
	s4.add_unit("bubble01", "hero", Vector2i(3, 3))
	s4.turn_no = 0
	Rules.new(s4).start_player_turn()
	ok(s4.heart == Rules.new(rb()).prm("heart_start") + 1, "瓶盖：第 1 回合心力 +1，实际 %d" % s4.heart)
	ok(Relics.eligible("r_bottle_cap", [], ["bubble01"]), "专属：带了泡泡就出现")
	Rules._rule_cache.clear()

func test_tooth01_relics() -> void:
	var s := rb(["r_floss"])
	var t := s.add_unit("tooth01", "hero", Vector2i(1, 1))
	Rules.new(s).cast(t, sk("tooth01", "撬地板"), Vector2i(4, 4), Vector2i.ZERO)
	ok(s.g(Vector2i(5, 5)) == "裂地板" and s.g(Vector2i(3, 3)) == "裂地板", "牙线：撬地板 3×3")
	var s2 := rb(["r_milk_tooth_jar"])
	var t2 := s2.add_unit("tooth01", "hero", Vector2i(3, 4))
	t2.loadout = ["n_tooth01_knock", "n_tooth01_collect"]; Rules._rule_cache.clear()
	var e := tough(s2, "crawler", "enemy", Vector2i(3, 3))
	Rules.new(s2).cast(t2, sk("tooth01", "敲牙"), e.pos, Vector2i.ZERO)
	ok(e.hp == 10 - 2, "乳牙罐：开局 2 颗牙，敲牙 2 点，实际 %d" % (10 - e.hp))
	var s3 := rb(["r_pillowcase"])
	var t3 := s3.add_unit("tooth01", "hero", Vector2i(2, 2))
	s3.ground[Vector2i(4, 4)] = "坑洞"
	var ev := Rules.new(s3).cast(t3, sk("tooth01", "钻洞"), Vector2i(3, 4), Vector2i.ZERO)
	ok(not t3.acted and has_ev(ev, "relic", "id", "r_pillowcase"), "枕套：钻洞后还能出手")
	var s4 := rb(["r_gold_tooth"])
	var t4 := s4.add_unit("tooth01", "hero", Vector2i(3, 4))
	t4.loadout = ["n_tooth01_knock", "n_tooth01_coin"]; Rules._rule_cache.clear()
	s4.phase = "player"
	var f := s4.add_unit("crawler", "enemy", Vector2i(3, 3)); f.hp = 1
	Rules.new(s4).cast(t4, sk("tooth01", "敲牙"), f.pos, Vector2i.ZERO)
	ok(s4.gold == 10, "金牙：硬币 +10 金，实际 %d" % s4.gold)
	ok(Relics.eligible("r_gold_tooth", [], ["tooth01"]) and not Relics.eligible("r_gold_tooth", [], ["fire01"]), "专属：只在带了牙仙时出现")
	Rules._rule_cache.clear()

func test_doll01_relics() -> void:
	var s := rb(["r_button_eyes"])
	var d := s.add_unit("doll01", "hero", Vector2i(3, 3))
	for c in [Vector2i(3, 2), Vector2i(4, 3), Vector2i(2, 3)]:
		d.acted = false
		Rules.new(s).cast(d, sk("doll01", "替身"), c, Vector2i.ZERO)
	ok(s.units.filter(func(o): return o.alive and o.kind == "decoy").size() == 3, "纽扣眼睛：最多 3 个替身")
	var s2 := rb(["r_gunpowder_cotton"])
	var d2 := s2.add_unit("doll01", "hero", Vector2i(0, 0))
	Rules.new(s2).cast(d2, sk("doll01", "替身"), Vector2i(1, 0), Vector2i.ZERO)
	var e := tough(s2, "crawler", "enemy", Vector2i(2, 1))
	d2.acted = false
	Rules.new(s2).cast(d2, sk("doll01", "爆棉"), Vector2i(1, 0), Vector2i.ZERO)
	ok(e.hp == 10 - 3, "火药棉：爆棉 3 点，实际 %d" % (10 - e.hp))
	var s3 := rb(["r_rainbow_thread"])
	var d3 := s3.add_unit("doll01", "hero", Vector2i(3, 3))
	var m := tough(s3, "water01", "hero", Vector2i(3, 4))
	m.hp = 1
	for i in 5:
		d3.acted = false
		Rules.new(s3).cast(d3, sk("doll01", "缝补"), m.pos, Vector2i.ZERO)
	ok(m.hp == 6, "彩线：缝补次数不限，实际 %d" % m.hp)
	var s4 := rb(["r_patch"])
	var d4 := s4.add_unit("doll01", "hero", Vector2i(3, 3))
	Rules.new(s4).cast(d4, sk("doll01", "替身"), Vector2i(3, 2), Vector2i.ZERO)
	var r := Rules.new(s4)
	r.damage(d4, 9, "物理")
	ok(d4.alive and d4.hp == 1 and d4.pos == Vector2i(3, 2) and has_ev(r.ev, "relic", "id", "r_patch"), "补丁：倒下时换到替身那里 1 血站起来")
	ok(s4.units.filter(func(o): return o.alive and o.kind == "decoy").is_empty(), "补丁：那个替身消失")
	Rules._rule_cache.clear()

func test_new_element_relics() -> void:
	var s := rb(["r_fridge_magnet"])
	var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
	Rules.new(s).element_unit(e, "霜")
	ok(e.chill == 2, "冰箱贴：冰冷 2 轮，实际 %d" % e.chill)
	var s2 := rb(["r_frozen_pipe"])
	s2.ground[Vector2i(2, 2)] = "水洼"
	Relics.battle_start(s2)
	ok(s2.g(Vector2i(2, 2)) == "冰面", "冻住的水管：开局水洼冻成冰面")
	var s3 := rb(["r_ice_cleats"])
	var h := tough(s3, "water01", "hero", Vector2i(1, 3))
	for x in [2, 3, 4]: s3.ground[Vector2i(x, 3)] = "冰面"
	Rules.new(s3).push(h, Vector2i(1, 0), 1)
	ok(h.pos == Vector2i(2, 3), "冰爪：我方在冰面上不滑，实际 %s" % h.pos)
	var s4 := rb(["r_crayon_box"])
	Rules.new(s4).set_ground(Vector2i(2, 2), "熔蜡", "测试")
	ok(int(s4.gtime[Vector2i(2, 2)]) == s4.dur("熔蜡") + 1, "蜡笔盒：熔蜡多 1 轮")
	var s5 := rb(["r_wax_earplug"])
	var x := tough(s5, "crawler", "enemy", Vector2i(3, 3))
	var w := tough(s5, "water01", "hero", Vector2i(3, 4))
	x.rooted = 1
	x.intent = {"skill": "撕咬", "dir": Vector2i(0, 1), "offset": Vector2i(0, 1)}
	s5.phase = "enemy"
	var hp0 := w.hp
	Rules.new(s5).execute_intent(x)
	ok(hp0 - w.hp == EnemyAI.dmg("撕咬") - 1, "蜡耳塞：定身的敌人打我方 −1，实际 -%d" % (hp0 - w.hp))
	var s6 := rb(["r_party_hat"])
	var y := tough(s6, "crawler", "enemy", Vector2i(3, 3))
	s6.ground[Vector2i(4, 3)] = "蜡块"
	Rules.new(s6).push(y, Vector2i(1, 0), 1)
	ok(y.hp == 10 - 2, "生日帽：敌人撞蜡块多 1 点，实际 -%d" % (10 - y.hp))
	var s7 := rb(["r_wildflower"])
	Rules.new(s7).element_ground(Vector2i(2, 2), "草")
	ok(s7.g(Vector2i(2, 2)) == "高草", "野花种：草攻打空地长高草")
	var s8 := rb(["r_wind_chime"])
	var f := s8.add_unit("wind01", "hero", Vector2i(3, 6))
	var z := tough(s8, "crawler", "enemy", Vector2i(3, 3))
	Rules.new(s8).cast(f, sk("wind01", "一口气"), z.pos, Vector2i(0, -1))
	ok(z.pos == Vector2i(3, 1), "风铃：风攻推 2 格，实际 %s" % z.pos)
	ok(Relics.eligible("r_wind_chime", [], ["wind01"]), "风铃：带了风系怪物进池")

# ---------------------------------------------------------------- 客厅（策划案 31 §9）
func _tv_pair(s: GState, a: Vector2i, fa: Vector2i, b: Vector2i, fb: Vector2i) -> Array:
	var t1 := s.add_unit("tv", "target", a); t1.facing = fa
	var t2 := s.add_unit("tv", "target", b); t2.facing = fb
	t1.link = t2.uid; t2.link = t1.uid
	t1.move = 0; t2.move = 0
	return [t1, t2]

func test_liv_mute_and_blades() -> void:
	for ids in [[], ["r_mute_button"], ["r_big_blades"]]:
		var s := rb(ids)
		var fan := s.add_unit("floorfan", "target", Vector2i(0, 3)); fan.facing = Vector2i(1, 0)
		var h := tough(s, "fire01", "hero", Vector2i(1, 3))
		var s2 := rb(ids)
		var fan2 := s2.add_unit("floorfan", "target", Vector2i(0, 3)); fan2.facing = Vector2i(1, 0)
		var e := tough(s2, "crawler", "enemy", Vector2i(1, 3))
		Rules.new(s).device_phase()
		Rules.new(s2).device_phase()
		var hw := Vector2i(1, 3) if ids == ["r_mute_button"] else Vector2i(2, 3)
		var ew := Vector2i(3, 3) if ids == ["r_big_blades"] else Vector2i(2, 3)
		ok(h.pos == hw and e.pos == ew, "%s：扇子吹我方到 %s、敌人到 %s，实际 %s / %s" % [ids, hw, ew, h.pos, e.pos])

func test_liv_insulating_tape() -> void:
	for pair in [[[], 9], [["r_insulating_tape"], 10]]:
		var s := rb(pair[0])
		s.ground[Vector2i(2, 2)] = "插线板"
		s.ground[Vector2i(3, 2)] = "电线"
		var h := tough(s, "fire01", "hero", Vector2i(3, 2))
		var r := Rules.new(s)
		r.scene_phase()
		ok(h.hp == pair[1], "绝缘胶带 %s：站在通电电线上剩 %d，实际 %d" % [pair[0], pair[1], h.hp])
		if pair[0].size(): ok(has_ev(r.ev, "relic", "id", "r_insulating_tape"), "绝缘胶带发遗物事件")
		ok(r.spare_relic == "r_lightning_rod", "放完电换回避雷针")

func test_liv_old_tape_and_static() -> void:
	for ids in [[], ["r_old_tape"], ["r_static_snow"]]:
		var s := rb(ids)
		_tv_pair(s, Vector2i(0, 2), Vector2i(1, 0), Vector2i(7, 5), Vector2i(-1, 0))
		var h := tough(s, "fire01", "hero", Vector2i(2, 2))
		var e := tough(s, "crawler", "enemy", Vector2i(1, 6))
		var r := Rules.new(s)
		r.walk(h, [Vector2i(2, 2), Vector2i(1, 2), Vector2i(6, 5), Vector2i(5, 5)])
		ok(h.pos == Vector2i(5, 5), "%s：走过电视到对面" % [ids])
		ok(h.shield == (1 if ids == ["r_old_tape"] else 0), "旧录像带 %s：我方钻电视出来护盾 %d" % [ids, h.shield])
		e.pos = Vector2i(1, 2)
		r.push(e, Vector2i(-1, 0), 1)
		ok(e.pos == Vector2i(6, 5) and e.hp == (9 if ids == ["r_static_snow"] else 10), "雪花屏 %s：敌人被推过电视，血 %d" % [ids, e.hp])
		ok(h.hp == 10, "雪花屏不电我方")

func test_liv_extension_cord() -> void:
	for pair in [[[], 9], [["r_extension_cord"], 8]]:
		var s := rb(pair[0])
		var h := tough(s, "elec01", "hero", Vector2i(6, 6))
		var e := tough(s, "crawler", "enemy", Vector2i(3, 2))
		var e2 := tough(s, "crawler", "enemy", Vector2i(3, 4))
		s.ground[Vector2i(3, 2)] = "电线"
		var r := Rules.new(s)
		r.actor = h
		r.elec_at(Vector2i(3, 2), 1)
		r.elec_hit = {}
		r.elec_at(Vector2i(3, 4), 1)
		ok(e.hp == pair[1] and e2.hp == 9, "延长线 %s：电线上的敌人剩 %d（不在电线上的不加），实际 %d / %d" % [pair[0], pair[1], e.hp, e2.hp])

func test_liv_tv_cabinet() -> void:
	for pair in [[[], Vector2i(0, 1)], [["r_tv_cabinet"], Vector2i(0, 2)]]:
		var s := rb(pair[0])
		var tv: Array = _tv_pair(s, Vector2i(0, 2), Vector2i(1, 0), Vector2i(7, 2), Vector2i(-1, 0))
		tv[0].drift = Vector2i(0, -1)
		Rules.new(s).device_phase()
		ok(tv[0].pos == pair[1], "电视柜 %s：电视停在 %s，实际 %s" % [pair[0], pair[1], tv[0].pos])

func test_liv_universal_remote() -> void:
	for ids in [[], ["r_universal_remote"]]:
		var s := rb(ids)
		_tv_pair(s, Vector2i(0, 2), Vector2i(1, 0), Vector2i(7, 5), Vector2i(-1, 0))
		tough(s, "crawler", "enemy", Vector2i(6, 5))      # 出口被堵
		var el := tough(s, "crawler", "enemy", Vector2i(1, 2)); el.elite = true
		var b := tough(s, "crawler", "enemy", Vector2i(1, 3)); b.boss = true
		var r := Rules.new(s)
		r.push(el, Vector2i(-1, 0), 1)
		if el.alive: el.pos = Vector2i(4, 0)
		b.pos = Vector2i(1, 2)
		r.push(b, Vector2i(-1, 0), 1)
		var big: int = Rules.DB["params"]["fall_big_dmg"]
		if ids.size():
			ok(not el.alive and b.hp == 10 - big * 2, "万能遥控器：精英卡没了，首领受双倍 %d，实际 %d" % [big * 2, 10 - b.hp])
		else:
			ok(el.alive and el.hp == 10 - big and b.hp == 10 - big, "没遥控器：精英、首领各受 %d" % big)
# ---------------------------------------------------------------- 故障遗物（26 §6）
func test_g_glitch_relics() -> void:
	# 上帝模式：第 1 轮我方不受伤害，第 2 轮照常
	var s := rb(["r_gl_god"])
	var h := tough(s, "fire01", "hero", Vector2i(3, 3))
	s.turn_no = 1
	var r := Rules.new(s)
	r.damage(h, 3, "物理")
	ok(h.hp == 10 and has_ev(r.ev, "relic", "id", "r_gl_god"), "上帝模式：第 1 轮不掉血，实际 %d" % h.hp)
	s.turn_no = 2
	r.damage(h, 3, "物理")
	ok(h.hp == 7, "上帝模式：第 2 轮照常掉血")
	# 穿模：一整列家具挡着，带了能穿过去（但不能停在家具上）
	for ids in [[], ["r_gl_noclip"]]:
		var s2 := rb(ids)
		var h2 := tough(s2, "fire01", "hero", Vector2i(1, 3))
		for y in 8: s2.props[Vector2i(2, y)] = "wb_cube"
		var reach := Rules.new(s2).reachable(h2)
		ok(reach.has(Vector2i(3, 3)) == (ids.size() > 0), "穿模：%s能穿过家具" % ("带了" if ids.size() else "没带不"))
		ok(not reach.has(Vector2i(2, 3)), "穿模：不能停在家具上")
	# 数值溢出：我方伤害 +2，敌人血量 +1
	var s3 := rb(["r_gl_overflow"])
	var c3 := s3.add_unit("crawler", "enemy", Vector2i(3, 3))
	ok(c3.max_hp == int(Data.unit_def("crawler")["hp"]) + 1, "数值溢出：敌人血量 +1")
	ok(int(s3.params["hero_dmg_bonus"]) == 2, "数值溢出：我方伤害 +2")
	# Ctrl+Z：前 2 次倒下撤销
	var s4 := rb(["r_gl_undo"])
	var h4 := tough(s4, "fire01", "hero", Vector2i(3, 3), 2)
	var r4 := Rules.new(s4)
	r4.damage(h4, 5, "物理")
	ok(h4.alive and h4.hp == 1, "Ctrl+Z：第 1 次倒下留 1 血")
	r4.damage(h4, 5, "物理")
	ok(h4.alive and h4.hp == 1, "Ctrl+Z：第 2 次倒下留 1 血")
	r4.damage(h4, 5, "物理")
	ok(not h4.alive, "Ctrl+Z：第 3 次倒下就倒下了")
	# 碰撞箱错位：敌人第 3 次攻击打空
	var s5 := rb(["r_gl_hitbox"])
	var h5 := tough(s5, "fire01", "hero", Vector2i(3, 4))
	var e5 := tough(s5, "crawler", "enemy", Vector2i(3, 3))
	var fl5 := Flow.new(s5, {})
	var hps := []
	for i in 3:
		e5.intent = {"skill": "撕咬", "dir": Vector2i(0, 1), "offset": Vector2i(0, 1)}
		var before := h5.hp
		var ev5 := fl5.execute(e5)
		hps.append(before - h5.hp)
		if i == 2: ok(has_ev(ev5, "fizzle", "why", "hitbox"), "碰撞箱错位：第 3 次打空的事件")
	ok(hps == [1, 1, 0], "碰撞箱错位：第 3 次打空，实际 %s" % [hps])
	# 控制台：开战时不是首领的敌人血量变成 1
	var s6 := rb(["r_gl_console"])
	var a6 := tough(s6, "crawler", "enemy", Vector2i(2, 2), 5)
	var b6 := tough(s6, "crawler", "enemy", Vector2i(4, 2), 5)
	b6.boss = true
	var ev6 := Flow.new(s6, {}).battle_start()
	ok(a6.hp == 1 and b6.hp == 5, "控制台：小怪 1 血、首领不变")
	ok(has_ev(ev6, "relic", "id", "r_gl_console"), "控制台：发遗物事件")
	# 多出来的存档槽：几选一多 1 个
	tested["r_gl_slot"] = true
	var run := RunState.new()
	run.add("r_gl_slot")
	ok(run.reward_slots().size() == 4, "多出来的存档槽：4 选 1")
	# 价格没填：商店 ×0.25
	tested["r_gl_price"] = true
	var run2 := RunState.start(5)
	Expedition.begin(run2, ["fire01", "water01", "elec01"])
	Expedition.choose_door(run2, 0)
	var m0 := RunShop.mult(run2)
	run2.add("r_gl_price")
	ok(is_equal_approx(RunShop.mult(run2), m0 * 0.25), "价格没填：价格 ×0.25")
	# 120 帧：我方移动 +2
	var s7 := rb(["r_gl_fps"])
	var h7 := s7.add_unit("fire01", "hero", Vector2i(3, 3))
	ok(h7.move == int(Data.unit_def("fire01")["move"]) + 2, "120 帧：移动 +2")
	# 卡顿：第 3 轮敌人的攻击不结算
	var s8 := rb(["r_gl_lag"])
	var h8 := tough(s8, "fire01", "hero", Vector2i(3, 4))
	var e8 := tough(s8, "crawler", "enemy", Vector2i(3, 3))
	var fl8 := Flow.new(s8, {})
	for tn in [2, 3]:
		s8.turn_no = tn
		e8.intent = {"skill": "撕咬", "dir": Vector2i(0, 1), "offset": Vector2i(0, 1)}
		var before := h8.hp
		var ev8 := fl8.execute(e8)
		ok((before - h8.hp == 0) == (tn == 3), "卡顿：第 %d 轮%s" % [tn, "卡住" if tn == 3 else "照常"])
		if tn == 3: ok(has_ev(ev8, "fizzle", "why", "lag"), "卡顿：哑火事件")
	# 故障遗物不进普通奖励
	var run3 := RunState.start(9)
	Expedition.begin(run3, ["fire01", "water01", "elec01"])
	Expedition.choose_door(run3, 0)
	for i in 30:
		for id in Relics.offer(run3, 2, run3.team, run3.reward_slots()):
			ok(Relics.def(id)["rarity"] != "glitch", "故障遗物不进普通房间的奖励")

# ---------------------------------------------------------------- 地下室（策划案 27 §6）
func _cold(s: GState) -> void:
	s.hazard_rules = [{"id": "cold_snap", "n": 99, "from": 1, "every": 3}]
	Rules.new(s).drop_hazards(1)

func test_basement_mop() -> void:
	for pair in [[[], "冰面"], [["r_mop"], "水洼"]]:
		var s := rb(pair[0])
		s.ground[Vector2i(3, 3)] = "冰面"
		Rules.new(s).element_ground(Vector2i(3, 3), "水")
		ok(s.g(Vector2i(3, 3)) == pair[1], "拖把 %s：水攻打冰面 → %s，实际 %s" % [pair[0], pair[1], s.g(Vector2i(3, 3))])

func test_basement_bucket() -> void:
	var s := rb(["r_bucket"])
	Relics.battle_start(s)
	var n := s.ground.values().filter(func(g): return g == "水洼").size()
	ok(n == 4, "水桶：开局 4 格水洼，实际 %d" % n)

func test_basement_hot_water_bottle() -> void:
	for pair in [[[], true], [["r_hot_water_bottle"], false]]:
		var s := rb(pair[0])
		var h := s.add_unit("elec01", "hero", Vector2i(2, 2))
		s.ground[Vector2i(2, 2)] = "水洼"; h.wet = true
		_cold(s)
		var r := Rules.new(s)
		r.hazard_phase()
		ok((h.frozen > 0) == pair[1] and s.g(Vector2i(2, 2)) == "冰面", "热水袋 %s：我方冻住 = %s，水照样结冰" % [pair[0], pair[1]])
		if pair[0].size(): ok(has_ev(r.ev, "relic", "id", "r_hot_water_bottle"), "热水袋发遗物事件")

func test_basement_draft_stopper() -> void:
	for pair in [[[], 4], [["r_draft_stopper"], 5]]:
		var s := rb(pair[0])
		s.ground[Vector2i(2, 2)] = "水洼"
		s.hazard_rules = [{"id": "cold_snap", "n": 99, "from": 1, "every": 3}]
		var hit := -1
		for rnd in range(2, 7):
			if Rules.new(s).drop_hazards(rnd).size(): hit = rnd; break
		ok(hit == pair[1], "门缝条 %s：下一次寒潮在第 %d 轮，实际 %d" % [pair[0], pair[1], hit])

func test_basement_ice_axe() -> void:
	for pair in [[[], 1], [["r_ice_axe"], 2]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
		s.ground[Vector2i(4, 3)] = "冰刺"
		Rules.new(s).push(e, Vector2i(1, 0), 1)
		ok(10 - e.hp == pair[1], "冰镐 %s：冰刺 %d 点，实际 %d" % [pair[0], pair[1], 10 - e.hp])

func test_basement_boiler_key() -> void:
	for pair in [[[], "冰面"], [["r_boiler_key"], "水洼"]]:
		var s := rb(pair[0])
		s.ground[Vector2i(3, 3)] = "锅炉"
		s.ground[Vector2i(5, 5)] = "冰面"
		Rules.new(s).scene_phase()
		ok(s.g(Vector2i(5, 5)) == pair[1], "锅炉房钥匙 %s：隔一格的冰 → %s，实际 %s" % [pair[0], pair[1], s.g(Vector2i(5, 5))])

func test_basement_frostbite() -> void:
	for pair in [[[], 0], [["r_frostbite"], 2]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(2, 2))
		s.ground[Vector2i(2, 2)] = "水洼"; e.wet = true
		_cold(s)
		Rules.new(s).hazard_phase()
		ok(e.frozen > 0 and 10 - e.hp == pair[1], "冻裂 %s：寒潮冻住、受 %d 点，实际 %d" % [pair[0], pair[1], 10 - e.hp])

func test_basement_deep_freeze() -> void:
	for pair in [[[], false], [["r_deep_freeze"], true]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(6, 6))
		e.wet = true
		s.ground[Vector2i(1, 1)] = "水洼"
		_cold(s)
		Rules.new(s).hazard_phase()
		ok((e.frozen > 0) == pair[1], "速冻 %s：干地上潮湿的敌人冻住 = %s" % [pair[0], pair[1]])

# ---------------------------------------------------------------- 主卧（策划案 29）
func test_master_eye_mask() -> void:
	var s := rb(["r_eye_mask"])
	var h := tough(s, "fire01", "hero", Vector2i(3, 3))
	var e := tough(s, "crawler", "enemy", Vector2i(3, 5))
	s.ground[Vector2i(4, 3)] = "毒雾"; s.ground[Vector2i(4, 5)] = "毒雾"
	var r := Rules.new(s)
	r.walk(h, [Vector2i(4, 3)]); r.walk(e, [Vector2i(4, 5)])
	ok(h.poison == 0 and e.poison == 1, "眼罩：我方进毒雾不中毒，敌人照常（%d / %d）" % [h.poison, e.poison])

func test_master_mothball() -> void:
	var s := rb(["r_mothball"])
	var h := tough(s, "fire01", "hero", Vector2i(3, 3))
	var e := tough(s, "crawler", "enemy", Vector2i(3, 5))
	s.ground[Vector2i(4, 3)] = "毒池"; s.ground[Vector2i(4, 5)] = "毒池"
	var r := Rules.new(s)
	r.walk(h, [Vector2i(4, 3)]); r.walk(e, [Vector2i(4, 5)])
	ok(h.poison == 0 and e.poison == 1, "樟脑丸：我方进毒池不中毒，敌人照常（%d / %d）" % [h.poison, e.poison])

func test_master_lavender_pillow() -> void:
	var s := rb(["r_lavender_pillow"])
	Relics.battle_start(s)
	var n := s.ground.values().filter(func(g): return g == "雾").size()
	ok(n == 4, "薰衣草枕：开局 4 格雾，实际 %d" % n)

func test_master_atomizer() -> void:
	var b := rb([])
	Rules.new(b).element_ground(Vector2i(3, 3), "毒")
	var s := rb(["r_atomizer"])
	var r := Rules.new(s)
	r.element_ground(Vector2i(3, 3), "毒")
	ok(b.g(Vector2i(3, 3)) != "毒雾" and s.g(Vector2i(3, 3)) == "毒雾", "香水喷头：毒打空地冒毒雾（没遗物时 %s，有 %s）" % [b.g(Vector2i(3, 3)), s.g(Vector2i(3, 3))])
	ok(has_ev(r.ev, "relic", "id", "r_atomizer"), "香水喷头生效时应发遗物事件")

func test_master_sheep_book() -> void:
	for pair in [[[], false], [["r_sheep_book"], true]]:
		for g in ["雾", "毒雾"]:
			var s := rb(pair[0])
			var h := tough(s, "water01", "hero", Vector2i(3, 3))
			s.ground[Vector2i(3, 3)] = g
			ok(Rules.new(s).hidden(h) == pair[1], "数羊本 %s：%s里藏身 %s" % [pair[0], g, pair[1]])

func test_master_strong_perfume() -> void:
	for pair in [[[], 1], [["r_strong_perfume"], 2]]:
		var s := rb(pair[0])
		var e := tough(s, "crawler", "enemy", Vector2i(3, 3))
		s.ground[e.pos] = "毒雾"; s.gtime[e.pos] = 3
		Rules.new(s).scene_phase()
		ok(e.poison == pair[1], "浓香水 %s：站在毒雾里叠 %d 层，实际 %d" % [pair[0], pair[1], e.poison])

# ---------------------------------------------------------------- 长夜奖励遗物（32 §4）
func test_asc_glow_star_snack_quilt() -> void:
	for t in [[["r_glow_star"], 0, 1], [["r_midnight_snack"], 1, 0], [["r_old_quilt"], 1, 0]]:
		for id in t[0]: tested[id] = true
		var s := Levels.build(0, ["fire01", "water01", "elec01"], t[0], 5)
		for h in s.alive_units("hero"):
			var d := Data.unit_def(h.kind)
			ok(h.max_hp == int(d["hp"]) + t[1] and h.shield == t[2], "%s：%s 血量上限 %d、开场护盾 %d" % [t[0], h.kind, h.max_hp, h.shield])
	var s := rb(["r_glow_star"])
	var h := s.add_unit("water01", "hero", Vector2i(3, 3))
	var r := Rules.new(s)
	var ev := r.start_player_turn()
	ok(h.move_range() == 5 and has_ev(ev, "relic", "id", "r_glow_star"), "夜光星星：第 1 回合移动 4+1（%d）" % h.move_range())
	var s2 := rb(["r_midnight_snack"])
	var h2 := s2.add_unit("water01", "hero", Vector2i(3, 3))
	var r2 := Rules.new(s2)
	r2.start_player_turn()
	var ev2 := r2.start_player_turn()
	ok(h2.shield == 1 and has_ev(ev2, "relic", "id", "r_midnight_snack"), "夜宵：第 2 回合护盾 1（%d）" % h2.shield)
	var s3 := rb(["r_old_quilt"])
	var a := s3.add_unit("water01", "hero", Vector2i(3, 3))
	var r3 := Rules.new(s3)
	r3.damage(a, 99, "物理")
	ok(a.alive and a.hp == 1 and has_ev(r3.ev, "relic", "id", "r_old_quilt"), "旧被窝：第一次倒下留 1 血")

func test_asc_alarm_music_light() -> void:
	ok(_hit_with(["r_alarm_clock"], 1).hp == 8 and _hit_with(["r_alarm_clock"], 2).hp == 9, "闹钟：第 1 回合伤害 +1，第 2 回合不加")
	ok(int(Relics.preview_params(["r_alarm_clock"]).get("goal_rounds_delta", 0)) == -1, "闹钟：撑过 / 守护的回合数 −1")
	ok(_hit_with(["r_first_light"]).hp == 9 and _hit_with(["r_first_light"], 0, true).hp == 7, "第一缕晨光：普通敌人不加、精英 +2")
	var hearts := []
	for ids in [[], ["r_music_box"]]:
		var s := rb(ids)
		s.add_unit("water01", "hero", Vector2i(3, 3))
		var r := Rules.new(s)
		r.start_player_turn()
		s.heart = 0
		r.start_player_turn()
		hearts.append(s.heart)
	ok(hearts[1] == hearts[0] + 1, "八音盒：每回合心力多 1（%s）" % [hearts])

func test_asc_relic_gate() -> void:
	var party := ["fire01", "poison01", "water01"]
	var gated := Relics.all_ids().filter(func(id): return Ascension.relic_need(id) >= 0)
	ok(gated.size() == 6, "长夜奖励遗物 6 件，实际 %d" % gated.size())
	var locked := RunState.new(); locked.meta_info = {"asc_top": -1}
	var some := RunState.new(); some.meta_info = {"asc_top": 4}
	for id in gated:
		ok(not Relics.eligible(id, [], party, locked), "%s：没通关过不进池" % id)
		ok(Relics.eligible(id, [], party, some) == (Ascension.relic_need(id) <= 4), "%s：通关长夜 4 以后按等级进池" % id)
	var seen := {}
	for sd in 80:
		var run := RunState.new(); run.seed_value = sd; run.meta_info = {"asc_top": -1}
		for id in Relics.offer(run, 3, party, run.reward_slots()): seen[id] = true
	ok(gated.all(func(id): return not seen.has(id)), "没通关过：80 次提供里一件长夜遗物也没有")
	seen = {}
	for sd in 200:
		var run := RunState.new(); run.seed_value = sd; run.meta_info = {"asc_top": 12}
		for id in Relics.offer(run, 3, party, run.reward_slots()): seen[id] = true
	ok(gated.filter(func(id): return seen.has(id)).size() >= 4, "全部通关：200 次提供里至少见到 4 件长夜遗物（%d）" % gated.filter(func(id): return seen.has(id)).size())
