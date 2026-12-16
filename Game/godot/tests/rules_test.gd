extends Node
## 规则回归测试：每条规则一个小棋盘，断言结算结果。
## 运行：Godot --headless --path Game/godot res://tests/rules_test.tscn

var fails := 0
var passes := 0

func _ready() -> void:
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_"):
			call(n)
	print("RULES_TEST pass=%d fail=%d" % [passes, fails])
	print("RULES_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func ok(cond: bool, what: String) -> void:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)

func board(w := 8, h := 8) -> GState:
	var s := GState.new()
	s.w = w; s.h = h
	s.heart = 6
	return s

func sk(kind: String, name: String) -> Dictionary:
	return Data.skill(kind, name)

# ---------------------------------------------------------------- AI 记账（审计 #1）
func test_ai_counts_planned_damage_once() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 3))      # 3 血
	var e := s.add_unit("roller", "enemy", Vector2i(3, 6))     # 滚撞 2 点
	var planned := {}; var lethal := {}
	var res := EnemyAI.plan(s, e, planned, lethal, {}, false)
	EnemyAI.commit(s, planned, lethal, res)
	ok(res["victim"] == h.uid, "滚撞者应该瞄准电01")
	ok(int(planned.get(h.uid, 0)) == 2, "已计划伤害应为 2，实际 %s" % planned.get(h.uid))
	ok(not lethal.has(h.uid), "2 点伤害打 3 血不该标成致死")

# ---------------------------------------------------------------- 乌云（审计 #2）
func test_cloud_cluster_hits_once() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	for c in [Vector2i(3, 3), Vector2i(2, 3), Vector2i(4, 3), Vector2i(3, 2), Vector2i(3, 4)]:
		s.ground[c] = "乌云"; s.gtime[c] = 2
	var hp0 := e.hp
	Rules.new(s).scene_phase()
	ok(hp0 - e.hp == 1, "一片乌云一个场景回合只电 1 次，实际扣了 %d" % (hp0 - e.hp))

# ---------------------------------------------------------------- 水弹贴着障碍（审计 #3）
func test_shot_blocked_at_muzzle() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 4))
	s.props[Vector2i(3, 3)] = "box"
	var ts := Rules.new(s).targets(w, sk("water01", "水弹"))
	var bad := ts.filter(func(t): return t["cell"].x == 3 and t["cell"].y < 3)
	ok(bad.is_empty(), "障碍贴脸时不该还能往那个方向射")

# ---------------------------------------------------------------- 方向技能推动顺序（审计 #4）
func test_directional_push_independent_of_clicked_cell() -> void:
	var dumps := {}
	var base := board()
	base.add_unit("water01", "hero", Vector2i(3, 6))
	base.add_unit("crawler", "enemy", Vector2i(3, 5))
	base.add_unit("crawler", "enemy", Vector2i(3, 4))
	var w := base.unit(1)
	var s0 := Rules.new(base).targets(w, sk("water01", "泼洒")).filter(func(t): return t["dir"] == Vector2i(0, -1))
	ok(s0.size() >= 2, "泼洒朝上应该有多个可点格")
	for t in s0:
		var s := base.clone()
		Rules.new(s).cast(s.unit(1), sk("water01", "泼洒"), t["cell"], t["dir"])
		dumps[_units(s)] = true
	ok(dumps.size() == 1, "同一方向点不同格，结果应该一样（从远到近推）")

# ---------------------------------------------------------------- 狂怒移动（审计 #5）
func test_rage_move_bonus() -> void:
	var s := board()
	var f := s.add_unit("fire01", "hero", Vector2i(3, 3))
	ok(f.move_range() == 3, "火01 平时移动 3")
	f.rage = 2
	ok(f.move_range() == 4, "狂怒时移动 4")

# ---------------------------------------------------------------- 水体（审计 #6）
func test_wet_water01_stays_wet_on_fire() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 3))
	w.wet = true
	Rules.new(s).add_burn(w, 1)
	ok(w.wet and w.burn == 0, "潮湿的水01 被火打：保持潮湿，不叠燃烧")

# ---------------------------------------------------------------- AI 不留在危险格（审计 #7）
func test_ai_leaves_danger_cell() -> void:
	var s := board()
	s.add_unit("fire01", "hero", Vector2i(3, 2))
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	s.ground[Vector2i(3, 3)] = "毒池"
	var res := EnemyAI.plan(s, e, {}, {}, {}, true)
	ok(res["cell"] != Vector2i(3, 3), "站在毒池上、有路可走时应该离开")

# ---------------------------------------------------------------- 致盲 / 隐匿（审计 #8）
func test_blind_enemy_no_ranged() -> void:
	var s := board()
	s.add_unit("elec01", "hero", Vector2i(3, 1))
	var e := s.add_unit("spitter", "enemy", Vector2i(3, 5))
	s.ground[Vector2i(3, 5)] = "雾"
	var res := EnemyAI.plan(s, e, {}, {}, {}, false)
	ok(res["intent"].is_empty(), "站在雾里的吐丝者不该宣告远程攻击")
	# 宣告之后才被推进雾里：攻击落空
	var s2 := board()
	var h := s2.add_unit("elec01", "hero", Vector2i(3, 1))
	var e2 := s2.add_unit("spitter", "enemy", Vector2i(3, 5))
	e2.intent = {"skill": "吐丝", "dir": Vector2i(0, -1), "offset": Vector2i(0, -1)}
	s2.ground[Vector2i(3, 5)] = "毒雾"
	var hp0 := h.hp
	Rules.new(s2).execute_intent(e2)
	ok(h.hp == hp0, "被致盲后宣告的远程攻击应该落空")

func test_hidden_hero_not_ranged_target() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 1))
	s.ground[h.pos] = "高草"
	var e := s.add_unit("spitter", "enemy", Vector2i(3, 5))
	var res := EnemyAI.plan(s, e, {}, {}, {}, false)
	ok(res["victim"] != h.uid, "吐丝者不该瞄准高草里隐匿的英雄")

# ---------------------------------------------------------------- 火焰蔓延持续时间（审计 #9）
func test_spread_fire_full_duration() -> void:
	var s := board()
	s.ground[Vector2i(3, 3)] = "火焰"; s.gtime[Vector2i(3, 3)] = 2
	s.ground[Vector2i(4, 3)] = "低草"
	Rules.new(s).scene_phase()
	ok(s.g(Vector2i(4, 3)) == "火焰", "火应该蔓延到低草")
	ok(int(s.gtime.get(Vector2i(4, 3), 0)) == Rules.duration_of("火焰"), "刚蔓延的火持续时间应是满的 %d，实际 %s" % [Rules.duration_of("火焰"), s.gtime.get(Vector2i(4, 3))])

# ---------------------------------------------------------------- 吸火（审计 #10 #11）
func test_absorb_cost_and_victim() -> void:
	var s := board()
	var f := s.add_unit("fire01", "hero", Vector2i(0, 0))
	var a := s.add_unit("crawler", "enemy", Vector2i(3, 3)); a.burn = 3
	var b := s.add_unit("crawler", "enemy", Vector2i(5, 3)); b.burn = 1
	s.ground[Vector2i(4, 3)] = "毒池"
	s.heart = 6
	var r := Rules.new(s)
	var ts := r.targets(f, sk("fire01", "吸火")).filter(func(t): return t["cell"] == Vector2i(4, 3) and t["victim"] == b.uid)
	ok(ts.size() == 1, "两个敌人共用一个落点时，两个都应该能选")
	if ts.is_empty(): return
	Rules.new(s).cast(f, sk("fire01", "吸火"), ts[0]["cell"], ts[0]["dir"], {"victim": b.uid})
	# 吸走 b 的 1 层，火翼再给身边两个敌人各点 1 层（D57）
	ok(b.burn == 1 and a.burn == 4, "应该吸选中的那个敌人：b=%d a=%d" % [b.burn, a.burn])
	ok(f.shield == 1, "护盾 = 吸到的层数 1")
	ok(f.poison == 1, "传送落到毒池上应该中毒（算走进）")
	ok(s.heart == 3, "吸火花 3 心力、本身不算反应，心力应为 3，实际 %d" % s.heart)

# ---------------------------------------------------------------- 冲锋经过的格（审计 #12）
func test_roller_passes_thorns() -> void:
	var s := board()
	var h := s.add_unit("poison01", "hero", Vector2i(3, 0))
	var e := s.add_unit("roller", "enemy", Vector2i(3, 5))
	s.ground[Vector2i(3, 3)] = "荆棘"
	e.intent = {"skill": "滚撞", "dir": Vector2i(0, -1), "offset": Vector2i(0, -1)}
	var hp0 := e.hp
	Rules.new(s).execute_intent(e)
	ok(hp0 - e.hp == 1, "滚过荆棘应该受 1 点，实际 %d" % (hp0 - e.hp))
	ok(e.pos == Vector2i(3, 1), "滚撞者停在英雄前一格")

func test_surf_wets_on_puddle_path() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	s.ground[Vector2i(3, 5)] = "荆棘"
	var hp0 := w.hp
	Rules.new(s).cast(w, sk("water01", "冲浪"), Vector2i(3, 5), Vector2i(0, -1))
	ok(w.alive and w.pos != Vector2i(3, 6), "冲浪应该冲出去")
	ok(hp0 - w.hp <= 1, "冲浪路过荆棘最多受 1 点")

## 现有冲浪会先把格子改成水洼，B1 只在不铺地形的冲浪（遗物、以后的技能）上暴露，所以测试用去掉 ground 的副本
func _surf_no_ground() -> Dictionary:
	var d: Dictionary = sk("water01", "冲浪").duplicate(true)
	d["ground"] = ""
	return d

# B1：冲浪途中走进的格子结算时，单位应该已经在那一格（毒爆传给那一格的邻居，事件格也是那一格）
func test_surf_poison_burst_at_path_cell() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	var near_start := s.add_unit("crawler", "enemy", Vector2i(2, 6))   # 起点的邻居
	var near_pool := s.add_unit("crawler", "enemy", Vector2i(2, 4))    # 毒池格的邻居
	s.ground[Vector2i(3, 4)] = "毒池"
	w.poison = Rules.param("poison_burst_at") - 1
	var r := Rules.new(s)
	r.cast(w, _surf_no_ground(), Vector2i(3, 5), Vector2i(0, -1))
	var burst_cell = null
	for e in r.ev:
		if e["t"] == "burst" and e["uid"] == w.uid: burst_cell = e["cell"]
	ok(burst_cell == Vector2i(3, 4), "毒爆事件应该在毒池格 (3,4)，实际 %s" % [burst_cell])
	ok(near_start.poison == 0, "起点的邻居不该被传毒，实际 %d" % near_start.poison)
	ok(near_pool.poison > 0, "毒池格的邻居应该被传毒")

# B1：着火的冲浪者冲进毒雾，爆炸要炸到冲浪者自己
func test_surf_burning_into_fog_explodes_self() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	w.burn = 1
	s.ground[Vector2i(3, 5)] = "毒雾"
	var hp0 := w.hp
	var r := Rules.new(s)
	r.cast(w, _surf_no_ground(), Vector2i(3, 5), Vector2i(0, -1))
	var hit_self := false
	for e in r.ev:
		if e["t"] == "damage" and e.get("uid", -1) == w.uid and e.get("kind", "") == "爆炸": hit_self = true
	ok(hit_self or hp0 - w.hp >= Rules.param("explode_dmg"), "冲浪者在毒雾里引爆，应该被炸到")

# ---------------------------------------------------------------- 中毒传递去重（审计 #14）
func test_poison_spread_dedup() -> void:
	var s := board()
	var p := s.add_unit("poison01", "hero", Vector2i(3, 3))
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 4))
	p.poison = 1
	s.marks = [Vector2i(3, 4)]     # 标记格同时也正交相邻
	Rules.new(s).dot_phase()
	ok(e.poison == 1, "同一来源一回合只传 1 层，实际 %d" % e.poison)

func test_marks_dedupe() -> void:
	var s := board()
	var p := s.add_unit("poison01", "hero", Vector2i(3, 3))
	Rules.new(s).cast(p, sk("poison01", "众口"), Vector2i(3, 1), Vector2i(0, -1), {"cells": [Vector2i(3, 1), Vector2i(3, 1)]})
	ok(s.marks.size() == 1, "同一格点两次只留 1 个标记")

# ---------------------------------------------------------------- D58 守护目标
func test_globe_ignores_status() -> void:
	var s := board()
	var g := s.add_unit("globe", "target", Vector2i(3, 3))
	var r := Rules.new(s)
	r.add_burn(g, 2); r.add_poison(g, 3); r.element_unit(g, "水")
	s.ground[Vector2i(3, 3)] = "毒池"; r.enter(g, g.pos)
	ok(g.burn == 0 and g.poison == 0 and not g.wet, "玻璃球不吃燃烧、中毒、潮湿")

# ---------------------------------------------------------------- 火翼（D57）
func test_fire_wings_on_transform() -> void:
	var s := board()
	var f := s.add_unit("fire01", "hero", Vector2i(0, 0))
	var a := s.add_unit("crawler", "enemy", Vector2i(3, 3)); a.burn = 2
	s.ground[Vector2i(4, 4)] = "低草"
	Rules.new(s).cast(f, sk("fire01", "吸火"), Vector2i(3, 4), Vector2i(0, -1), {"victim": a.uid})
	ok(f.rage > 0, "吸火后进入狂怒")
	ok(s.g(Vector2i(4, 4)) == "火焰", "破蛹瞬间火翼点燃身边的草（D57）")

func _units(s: GState) -> String:
	var out := []
	for u in s.units: out.append("%d:%s:%d:%s" % [u.uid, u.pos, u.hp, u.alive])
	return ",".join(out)

# ---------------------------------------------------------------- B2：HUD 心力格子跟随这一局的参数
func test_hud_heart_follows_params() -> void:
	var hud := HUD.new(); add_child(hud)
	var p := Rules.new_params()
	ok(hud.heart_gems.size() == int(p["heart_cap"]), "开局按默认上限画格子")
	p["heart_cap"] = int(p["heart_cap"]) + 2
	hud.set_heart_rules(p); hud.set_heart(int(p["heart_cap"]))
	ok(hud.heart_gems.size() == int(p["heart_cap"]), "遗物加上限后格子数跟着变，实际 %d" % hud.heart_gems.size())
	ok(str(p["heart_cap"]) in hud.heart_panel.tooltip_text, "提示里的上限也跟着变")
	p["heart_cap"] = 3
	hud.set_heart_rules(p)
	ok(hud.heart_gems.size() == 3 and hud.heart_value <= 3, "上限降低时格子减少、当前值不超过上限")
	hud.queue_free()

# ---------------------------------------------------------------- B3：敌人伤害只有一份（技能配置）
func test_enemy_damage_single_source() -> void:
	for kind in EnemyAI.SKILL:
		var name: String = EnemyAI.SKILL[kind]
		ok(EnemyAI.dmg(name) == int(Data.hits_of(Data.skill(kind, name))[0]), "%s 的伤害应该等于技能配置" % name)
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 3))
	var e := s.add_unit("roller", "enemy", Vector2i(3, 6))
	e.intent = {"skill": "滚撞", "dir": Vector2i(0, -1), "offset": Vector2i(0, -1)}
	var hp0 := h.hp
	Rules.new(s).execute_intent(e)
	ok(hp0 - h.hp == EnemyAI.dmg("滚撞"), "滚撞实际伤害 = 配置伤害，实际 %d" % (hp0 - h.hp))
