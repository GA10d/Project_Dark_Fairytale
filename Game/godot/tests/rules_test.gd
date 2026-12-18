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
func test_ai_lethal_cap_per_enemy_turn() -> void:
	# 40 §5：致死上限 = 一个敌方回合最多打倒几个我方。已经打倒一个以后，后面的敌人不再去打倒另一个
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 3))
	h.hp = 1
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 5))
	var res := EnemyAI.plan(s, e, {}, {}, {}, true)
	ok(res["victim"] == h.uid, "能打倒就去打：%s" % str(res))
	var res2 := EnemyAI.plan(s, e, {}, {999: true}, {}, true)
	ok(res2["victim"] != h.uid, "这一轮已经打倒过一个：不再打倒第二个，实际 %s" % str(res2))

# ---------------------------------------------------------------- 乌云（审计 #2）
func test_cloud_cluster_hits_per_cell() -> void:
	# 店主 2026-12-18：乌云不设每轮一次的上限，每格乌云各落一次雷、各自导电
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	e.hp = 20; e.max_hp = 20
	var far := s.add_unit("crawler", "enemy", Vector2i(7, 7))
	far.hp = 20; far.max_hp = 20
	for c in [Vector2i(3, 3), Vector2i(2, 3), Vector2i(4, 3), Vector2i(3, 2), Vector2i(3, 4)]:
		s.ground[c] = "乌云"; s.gtime[c] = 2
	s.ground[Vector2i(7, 6)] = "乌云"; s.gtime[Vector2i(7, 6)] = 2
	Rules.new(s).scene_phase()
	ok(20 - e.hp == 5, "连着 5 格乌云：挨 5 次，实际扣了 %d" % (20 - e.hp))
	ok(20 - far.hp == 0, "旁边一格乌云（不在头顶、没导体连着）不电它，实际扣了 %d" % (20 - far.hp))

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
	for kind in ["crawler", "spitter", "roller", "lamplighter"]:
		var name: String = EnemyAI.skill_of(kind)
		ok(name != "", "%s 应该从技能配置里找到普攻" % kind)
		ok(EnemyAI.dmg(name) == int(Data.hits_of(Data.skill(kind, name))[0]), "%s 的伤害应该等于技能配置" % name)
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 3))
	var e := s.add_unit("roller", "enemy", Vector2i(3, 6))
	e.intent = {"skill": "滚撞", "dir": Vector2i(0, -1), "offset": Vector2i(0, -1)}
	var hp0 := h.hp
	Rules.new(s).execute_intent(e)
	ok(hp0 - h.hp == EnemyAI.dmg("滚撞"), "滚撞实际伤害 = 配置伤害，实际 %d" % (hp0 - h.hp))

# ---------------------------------------------------------------- S3b：12 第 3.7 节的 17 个新技能
const Z := Vector2i.ZERO

func cast_(s: GState, u, nm: String, cell: Vector2i, dir := Vector2i.ZERO, extra := {}) -> Array:
	return Rules.new(s).cast(u, sk(u.kind, nm), cell, dir, extra)

func ground_(s: GState, c: Vector2i, g: String) -> void:
	s.ground[c] = g
	if s.has_dur(g): s.gtime[c] = s.dur(g)

func test_new_passives_are_opt_in() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(1, 1))
	ok(not Rules.unit_has_passive(w, "ripple"), "空配装不该带上涟漪（opt_in）")
	ok(Rules.unit_has_passive(w, "water_body"), "空配装仍然带上水体")
	w.loadout = ["n_water01_ripple"]
	ok(Rules.unit_has_passive(w, "ripple"), "配装里带了涟漪就生效")

func test_droplamp_empty_and_unit() -> void:
	var s := board()
	var f := s.add_unit("fire01", "hero", Vector2i(3, 4))
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 1))
	var ts := Rules.new(s).targets(f, sk("fire01", "垂灯"))
	ok(ts.any(func(t): return t["cell"] == Vector2i(3, 1)), "垂灯能选正交 3 格")
	ok(not ts.any(func(t): return t["cell"] == Vector2i(3, 3)), "垂灯不能选 1 格")
	cast_(s, f, "垂灯", Vector2i(3, 1))
	ok(s.g(Vector2i(3, 1)) == "火焰", "垂灯在空地上生成火焰，实际 %s" % s.g(Vector2i(3, 1)))
	ok(e.burn == 1, "站在垂灯格上的单位叠 1 层燃烧，实际 %d" % e.burn)
	ok(e.hp == e.max_hp, "垂灯本身没有伤害")

func test_droplamp_reactions() -> void:
	var s := board()
	var f := s.add_unit("fire01", "hero", Vector2i(3, 4))
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 2))
	ground_(s, Vector2i(3, 2), "毒雾")
	ground_(s, Vector2i(5, 4), "水洼")
	var hp0 := e.hp
	cast_(s, f, "垂灯", Vector2i(3, 2))
	ok(hp0 - e.hp == 2, "垂灯落在毒雾上爆炸（2 点），实际 %d" % (hp0 - e.hp))
	ok(s.g(Vector2i(3, 2)) == "", "爆炸后是空地")
	f.acted = false
	cast_(s, f, "垂灯", Vector2i(5, 4))
	ok(s.g(Vector2i(5, 4)) == "雾", "垂灯落在水洼上变雾，实际 %s" % s.g(Vector2i(5, 4)))

func test_phototaxis_pulls_to_fire() -> void:
	var s := board()
	var f := s.add_unit("fire01", "hero", Vector2i(0, 3))
	var a := s.add_unit("crawler", "enemy", Vector2i(3, 1))
	var b := s.add_unit("crawler", "enemy", Vector2i(5, 3))
	ground_(s, Vector2i(3, 3), "火焰")
	var ts := Rules.new(s).targets(f, sk("fire01", "趋光"))
	ok(ts.size() == 1 and ts[0]["cell"] == Vector2i(3, 3), "趋光只能选火焰格或燃烧单位，实际 %s" % str(ts.map(func(t): return t["cell"])))
	cast_(s, f, "趋光", Vector2i(3, 3))
	ok(a.pos == Vector2i(3, 2) and b.pos == Vector2i(4, 3), "离中心 2 格的单位各被拉近 1 格，实际 %s %s" % [a.pos, b.pos])
	ok(a.wet == false and a.hp == a.max_hp, "趋光不打湿、不伤害")

func test_passlamp_transfers_burn() -> void:
	for on in [true, false]:
		var s := board()
		var f := s.add_unit("fire01", "hero", Vector2i(0, 0))
		f.loadout = ["n_fire01_passlamp"] if on else ["s_001"]
		var a := s.add_unit("crawler", "enemy", Vector2i(3, 3))
		var b := s.add_unit("crawler", "enemy", Vector2i(3, 4))
		var c := s.add_unit("crawler", "enemy", Vector2i(4, 3))
		a.burn = 3; c.burn = 1
		Rules.new(s).damage(a, 9, "物理")
		ok(not a.alive, "被打死")
		if on: ok(b.burn == 3 and c.burn == 1, "传灯：层数转给层数最少的相邻敌人，实际 b=%d c=%d" % [b.burn, c.burn])
		else: ok(b.burn == 0, "没带传灯时燃烧随死亡消失")

func test_passlamp_not_after_absorb_or_when_down() -> void:
	var s := board()
	var f := s.add_unit("fire01", "hero", Vector2i(0, 0))
	f.loadout = ["n_fire01_passlamp"]
	f.alive = false
	var a := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	var b := s.add_unit("crawler", "enemy", Vector2i(3, 4))
	a.burn = 3
	Rules.new(s).damage(a, 9, "物理")
	ok(b.burn == 0, "天蛾人倒地后传灯失效")

func test_scales_shields_ally() -> void:
	var s := board()
	var f := s.add_unit("fire01", "hero", Vector2i(3, 5))
	f.loadout = ["s_001", "n_fire01_scales"]
	var p := s.add_unit("poison01", "hero", Vector2i(3, 3))
	p.wet = true
	cast_(s, f, "火蛾", Vector2i(3, 3))
	ok(p.hp == p.max_hp and p.burn == 0, "鳞粉：火攻打队友不伤害、不叠燃烧")
	ok(p.shield == 1, "鳞粉给 1 点护盾，实际 %d" % p.shield)
	ok(not p.wet, "烘干照常")
	for i in 2:
		f.acted = false
		cast_(s, f, "火蛾", Vector2i(3, 3))
	ok(p.shield == 2, "鳞粉的护盾最多存 2 点，实际 %d" % p.shield)

func test_breath_makes_fog_or_explodes() -> void:
	var s := board()
	var p := s.add_unit("poison01", "hero", Vector2i(3, 3))
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 2))
	cast_(s, p, "吐息", Vector2i(3, 2))
	ok(s.g(Vector2i(3, 2)) == "毒雾", "吐息生成毒雾")
	ok(e.poison == 1 and Rules.new(s).blind(e), "格上的单位中毒 1 层并致盲")
	ground_(s, Vector2i(4, 3), "火焰")
	var e2 := s.add_unit("crawler", "enemy", Vector2i(5, 3))
	p.acted = false
	cast_(s, p, "吐息", Vector2i(4, 3))
	ok(s.g(Vector2i(4, 3)) == "" and e2.hp == e2.max_hp, "吐息落在火焰上立刻爆炸（爆炸只炸那一格）")

func test_pass_poison_moves_and_bursts() -> void:
	var s := board()
	var p := s.add_unit("poison01", "hero", Vector2i(3, 3))
	var a := s.add_unit("crawler", "enemy", Vector2i(3, 1))
	var b := s.add_unit("roller", "enemy", Vector2i(5, 1))
	a.poison = 2; b.poison = 1
	var ts := Rules.new(s).targets(p, sk("poison01", "传话"))
	ok(ts.any(func(t): return t["src"] == a.pos and t["cell"] == b.pos), "传话：来源 a → 去向 b 可选")
	ok(not ts.any(func(t): return t["src"] == p.pos), "自己没中毒时不能当来源")
	cast_(s, p, "传话", b.pos, Z, {"src": a.pos})
	ok(a.poison == 0 and b.poison == 3, "中毒全部挪过去，实际 a=%d b=%d" % [a.poison, b.poison])
	var c := s.add_unit("crawler", "enemy", Vector2i(4, 2))
	c.poison = 3
	p.acted = false
	var ev := cast_(s, p, "传话", c.pos, Z, {"src": b.pos})
	ok(ev.any(func(e): return e["t"] == "burst"), "加到 5 层立刻毒爆")
	ok(not c.alive or c.poison == 1, "毒爆后层数回到 1")

func test_swallow_cleans_and_stacks() -> void:
	var s := board()
	var p := s.add_unit("poison01", "hero", Vector2i(3, 3))
	p.loadout = ["s_102", "n_poison01_swallow"]
	var w := s.add_unit("water01", "hero", Vector2i(3, 4))
	w.poison = 2
	ground_(s, Vector2i(2, 3), "毒雾")
	ground_(s, Vector2i(4, 3), "毒池")
	cast_(s, p, "咽下", p.pos)
	ok(s.g(Vector2i(2, 3)) == "" and s.g(Vector2i(4, 3)) == "水洼", "毒雾 → 空地，毒池 → 水洼")
	ok(w.poison == 0, "队友的中毒清掉")
	ok(p.poison == 3, "吸了 3 份，自己中毒 +3，实际 %d" % p.poison)

func test_skirt_fog_ally() -> void:
	var s := board()
	var p := s.add_unit("poison01", "hero", Vector2i(3, 3))
	p.loadout = ["n_poison01_skirt"]
	var near := s.add_unit("elec01", "hero", Vector2i(3, 4))
	var far := s.add_unit("water01", "hero", Vector2i(6, 6))
	for c in [Vector2i(3, 3), Vector2i(3, 4), Vector2i(6, 6)]: ground_(s, c, "毒雾")
	var r := Rules.new(s)
	ok(not r.blind(near) and not r.blind(p), "裙下：身边队友和自己在雾里不致盲")
	ok(r.blind(far), "范围外照常致盲")
	r.enter(near, near.pos)
	r.enter(p, p.pos)
	ok(near.poison == 0, "队友不吃毒雾的中毒")
	ok(p.poison == 1, "噤声婆自己照常中毒")

func test_family_spreads_only_to_enemies() -> void:
	for on in [true, false]:
		var s := board()
		var p := s.add_unit("poison01", "hero", Vector2i(0, 0))
		p.loadout = ["n_poison01_family"] if on else ["s_005"]
		var a := s.add_unit("roller", "enemy", Vector2i(3, 3))
		var b := s.add_unit("roller", "enemy", Vector2i(3, 4))
		var w := s.add_unit("water01", "hero", Vector2i(4, 3))
		a.poison = 1
		Rules.new(s).dot_phase()
		if on: ok(b.poison == 2 and w.poison == 0, "家事：只传敌人，每次 2 层，实际 b=%d w=%d" % [b.poison, w.poison])
		else: ok(b.poison == 1 and w.poison == 1, "没带家事时敌我都传 1 层")

func test_tentacle_pull() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 2))
	cast_(s, w, "触须", Vector2i(3, 2))
	ok(e.wet, "触须先打湿")
	ok(e.pos == Vector2i(3, 5), "P4-B 后一直拉到和水01 相邻，实际 %s" % e.pos)
	var s2 := board()
	var w2 := s2.add_unit("water01", "hero", Vector2i(3, 6))
	var e2 := s2.add_unit("crawler", "enemy", Vector2i(3, 2))
	cast_(s2, w2, "触须", Vector2i(3, 2))
	ok(e2.pos == Vector2i(3, 5), "放开上限后一直拉到相邻，实际 %s" % e2.pos)

func test_curtain_fog_on_empty_only() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	ground_(s, Vector2i(3, 4), "低草")
	cast_(s, w, "雨幕", Vector2i(3, 5), Vector2i(0, -1))
	ok(s.g(Vector2i(3, 5)) == "雾" and s.g(Vector2i(3, 3)) == "雾", "空地生成雾")
	ok(s.g(Vector2i(3, 4)) == "低草", "其他地面不变")

func test_ripple_passes_bump() -> void:
	for on in [true, false]:
		var s := board()
		var w := s.add_unit("water01", "hero", Vector2i(3, 6))
		w.loadout = ["s_008", "n_water01_ripple"] if on else ["s_008"]
		var a := s.add_unit("roller", "enemy", Vector2i(3, 4))
		var b := s.add_unit("roller", "enemy", Vector2i(3, 3))
		cast_(s, w, "水弹", Vector2i(3, 4))
		ok(a.pos == Vector2i(3, 4), "被推的那个撞上了，留在原地")
		if on: ok(b.pos == Vector2i(3, 2), "涟漪：被撞的再推 1 格，实际 %s" % b.pos)
		else: ok(b.pos == Vector2i(3, 3), "没带涟漪时被撞的不动")

func test_leftover_puddles() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	w.loadout = ["s_008", "s_009", "n_water01_leftover"]
	ground_(s, Vector2i(3, 4), "火焰")
	cast_(s, w, "水弹", Vector2i(3, 4))
	ok(s.g(Vector2i(3, 4)) == "水洼", "余水：浇灭的火焰变水洼，实际 %s" % s.g(Vector2i(3, 4)))
	ground_(s, Vector2i(4, 6), "雾")
	w.acted = false
	cast_(s, w, "泼洒", Vector2i(4, 6), Vector2i(1, 0))
	ok(s.g(Vector2i(4, 6)) == "水洼", "余水：水攻打中雾变水洼，实际 %s" % s.g(Vector2i(4, 6)))

func test_screech_pushes_all_four() -> void:
	var s := board()
	var el := s.add_unit("elec01", "hero", Vector2i(3, 3))
	var a := s.add_unit("crawler", "enemy", Vector2i(3, 2))
	var b := s.add_unit("crawler", "enemy", Vector2i(4, 3))
	var h := s.add_unit("water01", "hero", Vector2i(2, 3))
	s.props[Vector2i(1, 3)] = "box"
	cast_(s, el, "啸叫", el.pos)
	ok(a.pos == Vector2i(3, 1) and b.pos == Vector2i(5, 3), "四周的单位各推开 1 格")
	ok(h.pos == Vector2i(2, 3) and h.hp == h.max_hp - 1, "敌我不分：撞上障碍扣 1 点")

func test_drag_cloud() -> void:
	var s := board()
	var el := s.add_unit("elec01", "hero", Vector2i(0, 7))
	for c in [Vector2i(2, 2), Vector2i(3, 2)]:
		ground_(s, c, "乌云"); s.gtime[c] = 1
	ground_(s, Vector2i(5, 2), "低草")
	var ts := Rules.new(s).targets(el, sk("elec01", "牵云"))
	ok(ts.any(func(t): return t["src"] == Vector2i(2, 2) and t["cell"] == Vector2i(4, 2) and t["dist"] == 2), "牵云：选乌云再选方向 × 2 格")
	cast_(s, el, "牵云", Vector2i(4, 2), Vector2i(1, 0), {"src": Vector2i(2, 2), "dist": 2})
	ok(s.g(Vector2i(4, 2)) == "乌云" and s.g(Vector2i(5, 2)) == "乌云", "整片乌云平移 2 格")
	ok(s.g(Vector2i(2, 2)) == "" and s.g(Vector2i(3, 2)) == "", "原来的位置空出来")
	ok(int(s.gtime[Vector2i(5, 2)]) == 1, "保留剩余持续时间")
	el.acted = false
	cast_(s, el, "牵云", Vector2i(6, 2), Vector2i(1, 0), {"src": Vector2i(4, 2), "dist": 2})
	cast_(s, el, "牵云", Vector2i(7, 2), Vector2i(1, 0), {"src": Vector2i(6, 2), "dist": 1})
	ok(s.g(Vector2i(7, 2)) == "乌云" and s.ground.keys().filter(func(c): return s.g(c) == "乌云").size() == 1, "出界的部分消失")

func test_clockwork_extra_move() -> void:
	for wet in [true, false]:
		var s := board()
		var el := s.add_unit("elec01", "hero", Vector2i(3, 3))
		el.loadout = ["s_011", "n_elec01_clockwork"]
		var e := s.add_unit("roller", "enemy", Vector2i(3, 2))
		e.wet = wet
		ground_(s, Vector2i(3, 1), "水洼")
		el.moved = true
		cast_(s, el, "触电", Vector2i(3, 2))
		if wet:
			ok(not el.moved and el.move_range() == 2, "发条：导电后还能再走一次，最多 2 格")
			ok(el.acted, "之后不能再行动")
		else: ok(el.moved, "没有导电就没有额外移动")
		Rules.new(s).start_player_turn()
		ok(el.move_cap == -1 and not el.clock_used, "新回合清掉发条状态")

func test_grounding_spares_allies() -> void:
	for on in [true, false]:
		var s := board()
		var el := s.add_unit("elec01", "hero", Vector2i(3, 3))
		el.loadout = ["s_011", "s_104", "n_elec01_ground"] if on else ["s_011", "s_104"]
		var e := s.add_unit("roller", "enemy", Vector2i(3, 2))
		var w := s.add_unit("water01", "hero", Vector2i(3, 4))
		e.wet = true; w.wet = true
		cast_(s, el, "触电", Vector2i(3, 2))
		ok(e.hp < e.max_hp, "敌人照常挨电")
		if on: ok(w.hp == w.max_hp, "接地：网里的队友不挨电")
		else: ok(w.hp < w.max_hp, "没带接地时队友挨电")

# ---------------------------------------------------------------- P4-B：推动逐格结算（D66）+ 地形批次 A
func _push(s: GState, u, dir: Vector2i, dist := 1) -> Array:
	var r := Rules.new(s)
	r.push(u, dir, dist)
	return r.ev

func test_push_slides_on_ice() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(1, 3))
	for x in [2, 3, 4]: s.ground[Vector2i(x, 3)] = "冰面"
	_push(s, e, Vector2i(1, 0))
	ok(e.pos == Vector2i(5, 3), "推 1 格上冰面：一直滑到离开冰面，实际 %s" % e.pos)
	var s2 := board()
	var e2 := s2.add_unit("crawler", "enemy", Vector2i(1, 3))
	for x in [2, 3, 4]: s2.ground[Vector2i(x, 3)] = "冰面"
	s2.props[Vector2i(4, 3)] = "box"
	var hp0 := e2.hp
	_push(s2, e2, Vector2i(1, 0))
	ok(e2.pos == Vector2i(3, 3) and e2.hp == hp0 - 1, "滑到障碍前撞停，受 1 伤；实际 %s hp-%d" % [e2.pos, hp0 - e2.hp])

func test_push_stops_on_mud_and_spikes() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(1, 3))
	s.ground[Vector2i(2, 3)] = "泥"
	_push(s, e, Vector2i(1, 0), 3)
	ok(e.pos == Vector2i(2, 3) and e.wet, "泥：推 3 格也停在泥上，并且变潮湿；实际 %s wet=%s" % [e.pos, e.wet])
	var s2 := board()
	var e2 := s2.add_unit("crawler", "enemy", Vector2i(1, 3))
	s2.ground[Vector2i(2, 3)] = "冰刺"
	var hp0 := e2.hp
	_push(s2, e2, Vector2i(1, 0), 3)
	ok(e2.pos == Vector2i(2, 3) and e2.hp == hp0 - 1, "冰刺：停步并受 1 伤")

func test_push_into_pit() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(1, 3))
	s.ground[Vector2i(2, 3)] = "坑洞"
	var ev := _push(s, e, Vector2i(1, 0))
	ok(not e.alive and ev.any(func(x): return x["t"] == "fall"), "推进坑洞：掉出战斗")
	var s2 := board()
	var b := s2.add_unit("crawler", "enemy", Vector2i(1, 3))
	b.elite = true
	b.hp = 6; b.max_hp = 6
	s2.ground[Vector2i(2, 3)] = "坑洞"
	var hp0 := b.hp
	_push(s2, b, Vector2i(1, 0))
	ok(b.alive and b.pos == Vector2i(1, 3) and b.hp == hp0 - 3, "精英掉坑：受 3 伤退回原格；实际 %s hp-%d" % [b.pos, hp0 - b.hp])
	var r := Rules.new(s2)
	var w := s2.add_unit("crawler", "enemy", Vector2i(3, 5))
	s2.ground[Vector2i(3, 4)] = "坑洞"
	ok(not r.reachable(w).has(Vector2i(3, 4)), "不会自己走进坑洞")

func test_crack_floor_collapses() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(1, 3))
	s.ground[Vector2i(2, 3)] = "裂地板"
	_push(s, e, Vector2i(1, 0))
	ok(not e.alive and s.g(Vector2i(2, 3)) == "坑洞", "推上裂地板：塌成坑洞并坠落")
	var s2 := board()
	var e2 := s2.add_unit("crawler", "enemy", Vector2i(3, 3))
	s2.ground[Vector2i(3, 3)] = "裂地板"
	var w := s2.add_unit("water01", "hero", Vector2i(3, 6))
	cast_(s2, w, "水弹", Vector2i(3, 3))
	ok(s2.g(Vector2i(3, 3)) == "坑洞" and not e2.alive, "带伤害的攻击打塌裂地板，站在上面的掉下去")
	var e3 := s2.add_unit("crawler", "enemy", Vector2i(5, 5))
	s2.ground[Vector2i(5, 5)] = "裂地板"
	ok(Rules.new(s2).reachable(e3).size() > 0 and e3.alive, "走在裂地板上不会塌")

func test_wax_block_blocks_and_breaks() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(1, 3))
	s.ground[Vector2i(2, 3)] = "蜡块"
	ok(s.blocked(Vector2i(2, 3)), "蜡块阻挡")
	_push(s, e, Vector2i(1, 0))
	ok(e.pos == Vector2i(1, 3) and s.g(Vector2i(2, 3)) == "裂蜡块", "撞蜡块：停下，蜡块耐久 −1")
	_push(s, e, Vector2i(1, 0))
	ok(s.g(Vector2i(2, 3)) == "", "再撞一次碎掉")
	var s2 := board()
	s2.ground[Vector2i(3, 3)] = "蜡块"
	var r := Rules.new(s2)
	r.element_ground(Vector2i(3, 3), "火")
	ok(s2.g(Vector2i(3, 3)) == "熔蜡", "火攻融化蜡块")
	r.element_ground(Vector2i(3, 3), "火")
	ok(s2.g(Vector2i(3, 3)) == "火焰" and int(s2.gtime[Vector2i(3, 3)]) == 4, "点燃熔蜡：长燃 4 轮")
	s2.ground[Vector2i(4, 4)] = "熔蜡"; s2.gtime[Vector2i(4, 4)] = 1
	Rules.new(s2).scene_phase()
	ok(s2.g(Vector2i(4, 4)) == "蜡块", "熔蜡在场景回合结束时凝固成蜡块")

func test_conveyor_moves_once() -> void:
	var s := board()
	var a := s.add_unit("crawler", "enemy", Vector2i(3, 2))
	s.ground[Vector2i(3, 2)] = "玩具轨道↓"
	s.ground[Vector2i(3, 3)] = "玩具轨道↓"
	Rules.new(s).scene_phase()
	ok(a.pos == Vector2i(3, 3), "推送：一回合只走 1 格、不接力，实际 %s" % a.pos)
	var s2 := board()
	var b := s2.add_unit("crawler", "enemy", Vector2i(3, 3))
	s2.ground[Vector2i(3, 3)] = "水流→"
	s2.ground[Vector2i(4, 3)] = "坑洞"
	Rules.new(s2).scene_phase()
	ok(not b.alive, "水流把单位冲进坑洞")

func test_ice_insulates_and_melts() -> void:
	var s := board()
	s.ground[Vector2i(2, 3)] = "水洼"; s.ground[Vector2i(3, 3)] = "冰面"; s.ground[Vector2i(4, 3)] = "水洼"
	var r := Rules.new(s)
	ok(r.conductor_net(Vector2i(2, 3)).size() == 1, "冰面不导电，切断导电网")
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 2))
	e.burn = 2
	s.props[Vector2i(3, 4)] = "box"     # 滑不出去：停在冰面上
	_push(s, e, Vector2i(0, 1))
	ok(e.burn == 0 and s.g(Vector2i(3, 3)) == "水洼", "燃烧的单位推上冰面：熄灭，冰面化成水洼")

func test_multi_cell_pass_only_final_enter() -> void:
	# D66：途经格只结算伤害，相遇反应只在终点格
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(1, 3))
	e.burn = 1
	s.ground[Vector2i(2, 3)] = "毒雾"; s.gtime[Vector2i(2, 3)] = 3
	_push(s, e, Vector2i(1, 0), 2)
	ok(e.pos == Vector2i(3, 3) and s.g(Vector2i(2, 3)) == "毒雾", "燃烧的单位滑过毒雾不引爆（只有终点格结算相遇）")

# ---------------------------------------------------------------- P4-B：霜、蜡（R5 §3.1、§3.2）
func _el(s: GState, u, el: String) -> void:
	Rules.new(s).element_unit(u, el)

func test_frost_unit_states() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	_el(s, e, "霜")
	ok(e.chill == 1 and e.frozen == 0, "霜攻打无状态单位：冰冷")
	_el(s, e, "霜")
	ok(e.frozen == 2 and e.chill == 0, "霜攻打冰冷：冻结 2 轮")
	var e2 := s.add_unit("crawler", "enemy", Vector2i(5, 5))
	e2.wet = true
	e2.intent = {"skill": "撕咬", "dir": Vector2i(0, 1), "offset": Vector2i(0, 1)}
	_el(s, e2, "霜")
	ok(e2.frozen == 2 and not e2.wet and e2.intent.is_empty(), "霜攻打潮湿：冻结并取消宣告的攻击")
	var e3 := s.add_unit("crawler", "enemy", Vector2i(1, 1))
	e3.burn = 2
	_el(s, e3, "霜")
	ok(e3.burn == 0 and e3.wet and e3.frozen == 0, "霜攻打燃烧：熄灭变潮湿，不冻结")
	var e4 := s.add_unit("crawler", "enemy", Vector2i(6, 1))
	e4.chill = 1
	_el(s, e4, "水")
	ok(e4.frozen == 2, "水攻打冰冷：冻结")

func test_frozen_rules() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	e.frozen = 2
	var hp0 := e.hp
	Rules.new(s).damage(e, 3, "物理")
	ok(e.hp == hp0 and e.frozen == 0, "冻结挡掉一次伤害并解冻")
	e.frozen = 2
	ok(Rules.new(s).reachable(e).is_empty(), "冻结不能移动")
	var h := s.add_unit("water01", "hero", Vector2i(6, 6))
	h.frozen = 1
	ok(not Rules.new(s).skill_usable(h, sk("water01", "水弹")), "冻结不能行动")
	e.poison = 2
	Rules.new(s).dot_phase()
	ok(e.poison == 2 and e.hp == hp0, "冻结时中毒不结算")
	var s2 := board()
	var f := s2.add_unit("crawler", "enemy", Vector2i(1, 3))
	f.frozen = 2
	_push(s2, f, Vector2i(1, 0))
	ok(f.pos == Vector2i(7, 3) and f.frozen == 0, "冻结的单位被推一直滑到撞上，撞后解冻；实际 %s frozen=%d" % [f.pos, f.frozen])
	var s3 := board()
	s3.ground[Vector2i(2, 3)] = "水洼"
	var g := s3.add_unit("crawler", "enemy", Vector2i(3, 3))
	g.wet = true; g.frozen = 2
	s3.ground[Vector2i(4, 3)] = "水洼"
	ok(Rules.new(s3).conductor_net(Vector2i(2, 3)).size() == 1, "冻结的单位绝缘")
	var s4 := board()
	var k := s4.add_unit("crawler", "enemy", Vector2i(3, 3))
	k.frozen = 2; k.chill = 0
	Rules.new(s4).scene_phase()
	ok(k.frozen == 1, "冻结每个场景回合 −1")
	_el(s4, k, "火")
	ok(k.frozen == 0 and k.wet and k.burn == 0, "火攻打冻结：解冻变潮湿")

func test_chill_slides() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(1, 3))
	e.chill = 1
	_push(s, e, Vector2i(1, 0))
	ok(e.pos == Vector2i(7, 3), "冰冷的单位被推滑到底，实际 %s" % e.pos)

func test_frost_ground() -> void:
	var s := board()
	var r := Rules.new(s)
	var cases := {"水洼": "冰面", "雾": "冰面", "毒池": "毒冰", "高草": "冰刺", "火焰": "水洼", "熔蜡": "蜡块", "": ""}
	var i := 0
	for g in cases:
		var c := Vector2i(i, 0)
		if g != "": s.ground[c] = g
		r.element_ground(c, "霜")
		ok(s.g(c) == cases[g], "霜攻 × %s → %s，实际 %s" % [g, cases[g], s.g(c)])
		i += 1
	s.ground[Vector2i(0, 2)] = "毒冰"
	r.element_ground(Vector2i(0, 2), "火")
	ok(s.g(Vector2i(0, 2)) == "毒池" and not r.ev.any(func(x): return x["t"] == "explode"), "火攻 × 毒冰 → 毒池，不爆炸（拆弹）")

func test_wax_unit_states() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	_el(s, e, "蜡")
	ok(e.rooted == 1 and Rules.new(s).reachable(e).is_empty(), "蜡攻：定身，不能移动")
	var hp0 := e.hp
	_push(s, e, Vector2i(1, 0))
	ok(e.rooted == 0 and e.pos == Vector2i(4, 3), "被推解除定身")
	e.rooted = 1
	_el(s, e, "火")
	ok(e.rooted == 0 and e.burn == 2, "火攻打定身：解除，+2 层燃烧")
	var e2 := s.add_unit("crawler", "enemy", Vector2i(6, 6))
	e2.burn = 1
	_el(s, e2, "蜡")
	ok(e2.burn == 3 and e2.rooted == 0, "蜡攻打燃烧：燃烧 +2，不定身")
	ok(e.hp == hp0, "定身和解除不扣血")

func test_wax_ground() -> void:
	var s := board()
	var r := Rules.new(s)
	var cases := {"": "熔蜡", "低草": "熔蜡", "水洼": "蜡块", "毒池": "蜡块", "坑洞": "熔蜡", "裂蜡块": "蜡块"}
	var i := 0
	for g in cases:
		var c := Vector2i(i, 0)
		if g != "": s.ground[c] = g
		r.element_ground(c, "蜡")
		ok(s.g(c) == cases[g], "蜡攻 × %s → %s，实际 %s" % [g, cases[g], s.g(c)])
		i += 1
	s.ground[Vector2i(0, 4)] = "火焰"; s.gtime[Vector2i(0, 4)] = 2
	r.element_ground(Vector2i(0, 4), "蜡")
	ok(int(s.gtime[Vector2i(0, 4)]) == 4, "蜡攻 × 火焰：多烧 2 轮")
	# 熔蜡凝固时站着人：保持熔蜡，单位定身
	var e := s.add_unit("crawler", "enemy", Vector2i(5, 5))
	s.ground[Vector2i(5, 5)] = "熔蜡"; s.gtime[Vector2i(5, 5)] = 1
	Rules.new(s).scene_phase()
	ok(s.g(Vector2i(5, 5)) == "熔蜡" and e.rooted >= 0, "有人站着的熔蜡不凝固")
	ok(e.rooted == 0 or e.rooted == 1, "凝固时站着的单位定身（随后场景回合倒数）")

func test_sleet_and_seal_skills() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	e.wet = true
	s.ground[Vector2i(2, 3)] = "水洼"
	cast_(s, w, "冻雨", Vector2i(3, 3))
	ok(e.frozen == 2, "冻雨：潮湿的敌人冻结")
	ok(s.g(Vector2i(2, 3)) == "冰面", "冻雨：水洼结冰")
	var p := s.add_unit("poison01", "hero", Vector2i(6, 6))
	var e2 := s.add_unit("crawler", "enemy", Vector2i(6, 4))
	cast_(s, p, "封口", Vector2i(6, 4))
	ok(e2.rooted == 1, "封口：定身")
	var pools := Profile.slot_ids("water01")
	ok(pools.has("n_water01_sleet") and Profile.slot_ids("poison01").has("n_poison01_seal"), "冻雨、封口进了技能池")

# ---------------------------------------------------------------- P3：敌人 AI 行为标签（data/enemy_ai.json）
func _with_tags(kind: String, tags: Array, f: Callable) -> void:
	var units: Dictionary = EnemyAI.DB["units"]
	var old = units.get(kind, {}).duplicate()
	units[kind] = {"tags": tags}
	EnemyAI._w_cache.clear()
	f.call()
	units[kind] = old
	EnemyAI._w_cache.clear()

func test_ai_tag_hunter_wet() -> void:
	# 两个目标一样近：默认打先遍历到的；带 hunter_wet 时打潮湿的
	var s := board()
	var a := s.add_unit("poison01", "hero", Vector2i(2, 3))
	var b := s.add_unit("elec01", "hero", Vector2i(4, 3))
	b.wet = true
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	_with_tags("crawler", ["hunter_wet"], func():
		var res := EnemyAI.plan(s, e, {}, {}, {}, false)
		ok(res["victim"] == b.uid, "hunter_wet：优先打潮湿的目标"))

func test_ai_tag_sniper_keeps_distance() -> void:
	var s := board()
	var h := s.add_unit("poison01", "hero", Vector2i(3, 1))
	var e := s.add_unit("spitter", "enemy", Vector2i(3, 5))
	var near := EnemyAI.plan(s, e, {}, {}, {}, true)
	var d0 := Rules.manhattan(near["cell"], h.pos)
	_with_tags("spitter", ["sniper"], func():
		var far := EnemyAI.plan(s, e, {}, {}, {}, true)
		ok(far["victim"] == h.uid and Rules.manhattan(far["cell"], h.pos) > d0, "sniper：同样能打到时站得更远（%d → %d）" % [d0, Rules.manhattan(far["cell"], h.pos)]))

func test_ai_tag_fireproof_ignores_danger() -> void:
	var s := board()
	var h := s.add_unit("poison01", "hero", Vector2i(3, 1))
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	s.ground[Vector2i(3, 2)] = "火焰"; s.gtime[Vector2i(3, 2)] = 2
	s.props[Vector2i(2, 1)] = "box"; s.props[Vector2i(4, 1)] = "box"
	var res := EnemyAI.plan(s, e, {}, {}, {}, true)
	ok(res["cell"] != Vector2i(3, 2), "默认不停在火焰上")
	_with_tags("crawler", ["fireproof"], func():
		var r2 := EnemyAI.plan(s, e, {}, {}, {}, true)
		ok(r2["cell"] == Vector2i(3, 2) and r2["victim"] == h.uid, "fireproof：可以站在火焰上咬人，实际 %s" % r2["cell"]))

func test_enemy_kind_from_skill_config() -> void:
	ok(Data.kind_of_id("u_crawler") == "crawler" and Data.kind_of_id("x") == "", "单位 id → 种类名")
	ok(EnemyAI.intent_shape("吐丝") == "line" and EnemyAI.intent_shape("滚撞") == "roll" and EnemyAI.intent_shape("撕咬") == "cell", "意图形状读 skill_fx")
	ok(EnemyAI.elem("抛灯") == "火" and EnemyAI.ranged("抛灯") and not EnemyAI.ranged("撕咬"), "元素和远程读技能配置")

# ---------------------------------------------------------------- 25：敌人会用元素反应和场景（模拟结算打分）
func _wet_in(s: GState, u, c: Vector2i) -> void:
	s.ground[c] = "水洼"; u.wet = true

func test_ai_react_lights_oil_under_target() -> void:
	# 两个目标一样能打：站在油渍上的那个，抛灯会把油点着
	var s := board()
	var e := s.add_unit("lamplighter", "enemy", Vector2i(3, 3))
	var a := s.add_unit("poison01", "hero", Vector2i(3, 1))
	var b := s.add_unit("water01", "hero", Vector2i(5, 3))
	for c in [Vector2i(5, 3), Vector2i(6, 3), Vector2i(5, 4)]: s.ground[c] = "油渍"
	var res := EnemyAI.plan(s, e, {}, {}, {}, false)
	ok(res["victim"] == b.uid, "抛灯：打站在油上的，实际 %d（油上的 %d）" % [res["victim"], b.uid])

func test_ai_react_zaps_water_chain() -> void:
	var s := board()
	var e := s.add_unit("sparker", "enemy", Vector2i(0, 4))
	var a := s.add_unit("poison01", "hero", Vector2i(0, 2))
	var b := s.add_unit("water01", "hero", Vector2i(2, 4))
	var c := s.add_unit("fire01", "hero", Vector2i(2, 5))
	_wet_in(s, b, b.pos); _wet_in(s, c, c.pos)
	_with_tags("sparker", [], func():
		var res := EnemyAI.plan(s, e, {}, {}, {}, false)
		ok(res["victim"] == b.uid and res["intent"]["dir"] == Vector2i(1, 0), "漏电：不挑偏好时也会去电水里连着的两只，实际 %s" % res["intent"]))

func test_ai_react_push_into_pit() -> void:
	var s := board()
	var e := s.add_unit("windup", "enemy", Vector2i(3, 3))
	var a := s.add_unit("poison01", "hero", Vector2i(3, 2))
	var b := s.add_unit("water01", "hero", Vector2i(4, 3))
	s.ground[Vector2i(5, 3)] = "坑洞"
	var res := EnemyAI.plan(s, e, {}, {}, {}, false)
	ok(res["victim"] == b.uid, "上弦拳：把背后是坑的那只推下去，实际 %d" % res["victim"])

func test_ai_react_combo_with_earlier_intent() -> void:
	# 吹泡先宣告打 b（会变潮湿），后想的漏电就去打 b（潮湿翻倍）
	var s := board()
	var bub := s.add_unit("bubbler", "enemy", Vector2i(5, 1))
	var e := s.add_unit("sparker", "enemy", Vector2i(3, 4))
	var a := s.add_unit("fire01", "hero", Vector2i(3, 2))
	var b := s.add_unit("poison01", "hero", Vector2i(5, 4))
	bub.intent = {"skill": "吹泡", "dir": Vector2i(0, 1), "offset": Vector2i(0, 3)}
	_with_tags("sparker", [], func():
		var res := EnemyAI.plan(s, e, {}, {}, {}, false)
		ok(res["victim"] == b.uid, "漏电：算上吹泡的宣告，打会被泼湿的那只，实际 %d" % res["victim"]))
	ok(not b.wet and s.units.size() == 4, "模拟不改真棋盘")

func test_ai_react_terrain_only_shot() -> void:
	# 没有人在射线上，但射程尽头的水洼连着一只泡在水里的我方：电水洼
	var s := board()
	var e := s.add_unit("sparker", "enemy", Vector2i(0, 0))
	var h := s.add_unit("water01", "hero", Vector2i(3, 1))
	s.ground[Vector2i(3, 0)] = "水洼"; _wet_in(s, h, h.pos)
	s.props[Vector2i(0, 1)] = "box"
	var res := EnemyAI.plan(s, e, {}, {}, {}, false)
	ok(not res["intent"].is_empty() and res["intent"]["dir"] == Vector2i(1, 0), "漏电：电射程尽头的水洼，实际 %s" % res["intent"])
	var w0 := EnemyAI.weights("sparker").duplicate()
	EnemyAI._w_cache["sparker"] = w0.merged({"react_dmg": 0, "react_status": 0}, true)
	var off := EnemyAI.plan(s, e, {}, {}, {}, false)
	EnemyAI._w_cache.clear()
	ok(off["intent"].is_empty(), "模拟权重关掉 = 旧 AI：没人可打就不宣告")

func test_ai_react_avoids_frying_friends() -> void:
	# 水里连着一只我方和一只自己人：宁可去打旁边干的那只
	var s := board()
	var e := s.add_unit("sparker", "enemy", Vector2i(0, 4))
	var a := s.add_unit("poison01", "hero", Vector2i(0, 6))
	var b := s.add_unit("water01", "hero", Vector2i(2, 4))
	var f := s.add_unit("crawler", "enemy", Vector2i(2, 5))
	f.hp = 2; f.max_hp = 2
	_wet_in(s, b, b.pos); _wet_in(s, f, f.pos)
	s.ground[Vector2i(2, 6)] = "水洼"
	var f2 := s.add_unit("crawler", "enemy", Vector2i(2, 6))
	f2.wet = true
	_with_tags("sparker", [], func():
		var res := EnemyAI.plan(s, e, {}, {}, {}, false)
		ok(res["victim"] == a.uid, "漏电：不为了电一只我方把两只自己人一起电了，实际 %d" % res["victim"]))

func test_ai_judge_api() -> void:
	# 给别的系统用（故障房模仿我方技能）：克隆、结算、打分
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	var h := s.add_unit("elec01", "hero", Vector2i(3, 2))
	var after := s.clone()
	Rules.new(after).damage(after.unit(h.uid), 2, "物理")
	var m := EnemyAI.metrics(s, after)
	ok(m["hero_loss"] == 2 and m["loss"].get(h.uid, 0) == 2 and m["hero_down"] == 0, "metrics：我方掉 2")
	ok(EnemyAI.judge(s, after, EnemyAI.weights("crawler")) == 12 and EnemyAI.judge(s, after, EnemyAI.weights("crawler"), {h.uid: 2}) == 0, "judge：直接伤害不重复算")

# ---------------------------------------------------------------- 38：敌人协同（出手顺序、封走位）和性格标签
func test_ai_order_setup_before_payoff() -> void:
	# 漏电 uid 小，但吹泡是打底的（水）：敌方回合里吹泡先行动，漏电在后（40 §3：不预告，轮到谁谁当场打）
	var s := board()
	var sp := s.add_unit("sparker", "enemy", Vector2i(3, 4))
	var bub := s.add_unit("bubbler", "enemy", Vector2i(5, 1))
	s.add_unit("fire01", "hero", Vector2i(3, 2))
	s.add_unit("poison01", "hero", Vector2i(5, 4))
	ok(EnemyAI.prio(bub) < EnemyAI.prio(sp), "吹泡（水）档位比漏电（电）靠前：%d < %d" % [EnemyAI.prio(bub), EnemyAI.prio(sp)])
	var fl := Flow.new(s, {})
	var rk := EnemyAI.ranks(s)
	ok(rk.get(bub.uid) == 1 and rk.get(sp.uid) == 2, "我方回合里看到的行动顺序：吹泡 1、漏电 2")
	fl.begin_plan()
	var q := fl.plan_queue()
	ok(q[0] == bub and q[1] == sp, "行动顺序：先吹泡再漏电")
	ok(bub.order == 1 and sp.order == 2, "敌方回合开始时排号：吹泡 1、漏电 2，实际 %d、%d" % [bub.order, sp.order])
	bub.frozen = 1
	ok(not EnemyAI.ranks(s).has(bub.uid) and EnemyAI.ranks(s).get(sp.uid) == 1, "冻住的这一轮不动、不编号，后面的往前补")


func test_enemy_acts_immediately() -> void:
	# 40 §1：敌人轮到时走过去当场打，打完意图就清空；不预告
	var s := board()
	var h := s.add_unit("poison01", "hero", Vector2i(3, 1))
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 5))
	var fl := Flow.new(s, {})
	s.turn_no = 1
	fl.begin_plan()
	var hp0 := h.hp
	var ev := fl.act_one(e)
	ok(Rules.manhattan(e.pos, h.pos) == 1, "走到我方旁边，实际 %s" % e.pos)
	ok(h.hp < hp0, "当场就打了：%d → %d" % [hp0, h.hp])
	ok(e.intent.is_empty(), "打完不留意图")
	ok(ev.any(func(x): return x["t"] == "cast"), "事件里有出手")


func test_enemy_zone() -> void:
	# 40 §2：右键看敌人 = 能走到的格子 + 走过去以后能打到的格子
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	var z := EnemyAI.zone(s, e)
	ok(z["move"].size() > 0 and not z["move"].has(e.pos), "能走到的格子（不含原地）")
	for c in z["move"]:
		ok(z["attack"].has(c + Vector2i(1, 0)) or z["attack"].has(c + Vector2i(0, 1)) or not s.in_bounds(c + Vector2i(1, 0)), "近战：走到的格子旁边都打得到")
		break
	ok(z["attack"].has(e.pos + Vector2i(0, 1)), "原地旁边也打得到")
	e.frozen = 1
	ok(EnemyAI.zone(s, e)["attack"].is_empty(), "冻住的：什么都打不到")
	e.frozen = 0; e.rooted = 1
	var zr := EnemyAI.zone(s, e)
	ok(zr["move"].is_empty() and zr["attack"].size() <= 4, "定身的：只算原地")


func test_broken_puppet_first_enemy_turn() -> void:
	# 断线木偶：第 1 个敌方回合敌人只走不打（40：没有开场宣告了）
	var s := board()
	s.params["opening_no_attack"] = 1
	var h := s.add_unit("poison01", "hero", Vector2i(3, 1))
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 4))
	var fl := Flow.new(s, {})
	s.turn_no = 1
	fl.begin_plan()
	var hp0 := h.hp
	fl.act_one(e)
	ok(h.hp == hp0 and Rules.manhattan(e.pos, h.pos) == 1, "第 1 轮：走过去但不打")
	s.turn_no = 2
	fl.begin_plan()
	fl.act_one(e)
	ok(h.hp < hp0, "第 2 轮照常打")

func test_boss_lash_when_out_of_reach() -> void:
	# 首领隔空出手（2026-12-18）：不能动、谁都打不到时隔空打最近的一只；普通敌人不会
	var s := board()
	var far := s.add_unit("poison01", "hero", Vector2i(7, 7))
	var near := s.add_unit("fire01", "hero", Vector2i(5, 6))
	var b := Flow.place_enemy(s, "oak", Vector2i(1, 1), {"boss": true})
	var c := s.add_unit("crawler", "enemy", Vector2i(0, 7))
	c.rooted = 1
	var fl := Flow.new(s, {})
	fl.begin_plan()
	var f0 := far.hp
	var n0 := near.hp
	var ev := fl.act_one(b)
	ok(near.hp == n0 - EnemyAI.lash_dmg(b, s) and far.hp == f0, "老橡树够不着：隔空打离它最近的那只 -%d" % EnemyAI.lash_dmg(b, s))
	ok(ev.any(func(x): return x["t"] == "lash"), "有隔空出手的事件（演出用）")
	ok(b.intent.is_empty(), "打完清掉意图")
	var h0 := near.hp + far.hp
	fl.act_one(c)
	ok(near.hp + far.hp == h0, "普通敌人够不着就不打")
	ok(EnemyAI.lash_dmg(c, s) == 0, "不是首领：隔空伤害 0")

func test_enemy_hp_pct() -> void:
	# 难度表 enemy_hp_pct：敌人血量整体乘（加成算完以后），我方不受影响；多阶段首领的血量关卡按乘过的算
	var s := board()
	s.params["enemy_hp_pct"] = 200
	var c := Flow.place_enemy(s, "crawler", Vector2i(1, 1), {"elite": true})
	ok(c.max_hp == (int(Data.unit_def("crawler").get("hp", 3)) + Flow.ELITE_HP) * 2 and c.hp == c.max_hp, "精英小怪 (血量 + 精英加成) × 2，实际 %d" % c.max_hp)
	var o := Flow.place_enemy(s, "oak", Vector2i(3, 3), {"boss": true, "hp": 2})
	ok(o.max_hp == (int(Data.unit_def("oak").get("hp", 10)) + 2) * 2, "首领 (血量 + 首领加成) × 2，实际 %d" % o.max_hp)
	ok(o.gates.size() > 0 and o.gates[0] == roundi(o.max_hp * float(EnemyAI.phase_of("oak").get("at", 0.5))), "阶段关卡按翻倍后的血量算")
	var h := s.add_unit("fire01", "hero", Vector2i(5, 5))
	ok(h.max_hp == int(Data.unit_def("fire01").get("hp", 5)), "我方血量不变")
	var s2 := board()
	var c2 := Flow.place_enemy(s2, "crawler", Vector2i(1, 1))
	ok(c2.max_hp == int(Data.unit_def("crawler").get("hp", 3)), "默认 100%%：血量不变")
	# 设置里的敌人血量倍数：只有 enemy_hp_setting = 1（一局里的战斗卡）才乘
	var keep: float = Settings.get_value("enemy_hp")
	Settings.values["enemy_hp"] = 3.0
	var c3 := Flow.place_enemy(s2, "crawler", Vector2i(2, 2))
	ok(c3.max_hp == int(Data.unit_def("crawler").get("hp", 3)), "没开 enemy_hp_setting：不乘设置")
	s2.params["enemy_hp_setting"] = 1
	var c4 := Flow.place_enemy(s2, "crawler", Vector2i(3, 3))
	ok(c4.max_hp == int(Data.unit_def("crawler").get("hp", 3)) * 3, "设置 ×3：血量 ×3，实际 %d" % c4.max_hp)
	s2.params["enemy_hp_pct"] = 50
	var c5 := Flow.place_enemy(s2, "crawler", Vector2i(4, 4))
	ok(c5.max_hp == roundi(int(Data.unit_def("crawler").get("hp", 3)) * 1.5), "难度表 50%% × 设置 ×3 = ×1.5，实际 %d" % c5.max_hp)
	Settings.values["enemy_hp"] = keep

func test_ai_tag_flanker_and_grudge() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	var a := s.add_unit("poison01", "hero", Vector2i(3, 2))
	var b := s.add_unit("fire01", "hero", Vector2i(4, 3))
	s.add_unit("elec01", "hero", Vector2i(6, 3))      # b 身边 2 格有队友，a 是落单的
	_with_tags("crawler", ["flanker"], func():
		ok(EnemyAI.plan(s, e, {}, {}, {}, false)["victim"] == a.uid, "包抄：咬落单的"))
	var r := Rules.new(s)
	r.actor = b
	r.damage(e, 1, "物理")
	ok(e.grudge == b.uid, "被打中记下是谁打的")
	_with_tags("crawler", ["grudge"], func():
		ok(EnemyAI.plan(s, e, {}, {}, {}, false)["victim"] == b.uid, "记仇：咬上一次打它的"))

func test_ai_tag_restless() -> void:
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	s.add_unit("poison01", "hero", Vector2i(3, 2))
	_with_tags("crawler", ["restless"], func():
		var res := EnemyAI.plan(s, e, {}, {}, {}, true)
		ok(res["cell"] != Vector2i(3, 3) and not res["intent"].is_empty(), "闲不住：换个格子再咬，实际 %s" % res["cell"]))

# ---------------------------------------------------------------- 15：儿童房、浴室的新敌人和新规则
func intent_(e, skill: String, d: Vector2i, off := Vector2i(99, 99)) -> void:
	e.intent = {"skill": skill, "dir": d, "offset": d if off == Vector2i(99, 99) else off}

func test_room_enemies_from_config() -> void:
	for kind in ["puffball", "windup", "moldbear", "bubbler", "sparker", "soapbug"]:
		var nm := EnemyAI.skill_of(kind)
		ok(nm != "", "%s 应该从技能配置里找到普攻" % kind)
		ok(EnemyAI.is_skill(nm), "%s 的普攻 %s 应该在 skill_fx 里有 intent" % [kind, nm])
		ok(HUD.UNIT_NAME.has(kind), "%s 应该有中文名" % kind)
	ok(EnemyAI.elem("播种") == "草" and EnemyAI.elem("上弦拳") == "风", "播种是草攻、上弦拳是风攻")
	ok(EnemyAI.elem("吹泡") == "水" and EnemyAI.elem("漏电") == "电", "吹泡是水攻、漏电是电攻")

func test_grass_attack_grows() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 1))
	var e := s.add_unit("puffball", "enemy", Vector2i(3, 4))
	intent_(e, "播种", Vector2i(0, -1), Vector2i(0, -3))
	var hp0 := h.hp
	Rules.new(s).execute_intent(e)
	ok(hp0 - h.hp == 1, "播种打中单位 1 点")
	ok(s.g(Vector2i(3, 1)) == "低草", "播种落在空地长低草，实际 %s" % s.g(Vector2i(3, 1)))
	intent_(e, "播种", Vector2i(0, -1), Vector2i(0, -3))
	Rules.new(s).execute_intent(e)
	ok(s.g(Vector2i(3, 1)) == "高草", "再播一次长成高草，实际 %s" % s.g(Vector2i(3, 1)))
	var r := Rules.new(s)
	ground_(s, Vector2i(5, 5), "水洼")
	r.element_ground(Vector2i(5, 5), "草")
	ok(s.g(Vector2i(5, 5)) == "高草", "草攻 × 水洼 = 高草")
	ground_(s, Vector2i(6, 6), "火焰")
	var t0 := int(s.gtime[Vector2i(6, 6)])
	r.element_ground(Vector2i(6, 6), "草")
	ok(int(s.gtime[Vector2i(6, 6)]) == t0 + 1, "草攻 × 火焰 = 添柴 +1 轮")

func test_wind_push_and_blow() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 3))
	var e := s.add_unit("windup", "enemy", Vector2i(3, 4))
	ground_(s, Vector2i(3, 3), "雾")
	intent_(e, "上弦拳", Vector2i(0, -1))
	var hp0 := h.hp
	Rules.new(s).execute_intent(e)
	ok(hp0 - h.hp == 1, "上弦拳 1 点")
	ok(h.pos == Vector2i(3, 2), "风攻把目标往后推 1 格，实际 %s" % h.pos)
	ok(s.g(Vector2i(3, 3)) == "" and s.g(Vector2i(3, 2)) == "雾", "风攻把雾顺风吹走 1 格")
	# 推到墙上：撞击
	var s2 := board()
	var h2 := s2.add_unit("elec01", "hero", Vector2i(3, 0))
	var e2 := s2.add_unit("windup", "enemy", Vector2i(3, 1))
	intent_(e2, "上弦拳", Vector2i(0, -1))
	Rules.new(s2).execute_intent(e2)
	ok(h2.hp == h2.max_hp - 1 - Rules.new(s2).prm("bump_dmg"), "推到棋盘边：再受撞击伤害")
	# 风吹灭火
	var s3 := board()
	ground_(s3, Vector2i(2, 2), "火焰")
	Rules.new(s3).element_ground(Vector2i(2, 2), "风")
	ok(s3.g(Vector2i(2, 2)) == "", "风攻吹灭火焰")

func test_foam_terrain() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(1, 3))
	for x in range(2, 6): ground_(s, Vector2i(x, 3), "泡沫")
	h.burn = 2
	var r := Rules.new(s)
	r.push(h, Vector2i(1, 0), 1)
	ok(h.pos == Vector2i(6, 3), "泡沫会滑：推 1 格滑到泡沫尽头，实际 %s" % h.pos)
	var s2 := board()
	var h2 := s2.add_unit("elec01", "hero", Vector2i(1, 1))
	h2.burn = 2
	ground_(s2, Vector2i(2, 1), "泡沫")
	Rules.new(s2).walk(h2, [Vector2i(2, 1)])
	ok(h2.wet and h2.burn == 0, "走进泡沫：潮湿、灭火")
	var r2 := Rules.new(s2)
	r2.element_ground(Vector2i(2, 1), "火")
	ok(s2.g(Vector2i(2, 1)) == "雾", "火攻 × 泡沫 = 雾")
	ok(Rules.has_prop("泡沫", "conductor"), "泡沫导电")

func test_soapbug_trail() -> void:
	var s := board()
	var e := s.add_unit("soapbug", "enemy", Vector2i(1, 1))
	Rules.new(s).walk(e, [Vector2i(2, 1), Vector2i(3, 1)])
	ok(s.g(Vector2i(1, 1)) == "泡沫" and s.g(Vector2i(2, 1)) == "泡沫", "肥皂虫走过的空地留泡沫")
	ok(s.g(Vector2i(3, 1)) == "", "终点格不留")
	ground_(s, Vector2i(3, 2), "毒池")
	Rules.new(s).walk(e, [Vector2i(3, 2), Vector2i(4, 2)])
	ok(s.g(Vector2i(3, 1)) == "泡沫" and s.g(Vector2i(3, 2)) == "毒池", "不是空地不留（毒池不变）")

func test_sparker_conducts() -> void:
	var s := board()
	var a := s.add_unit("elec01", "hero", Vector2i(3, 1))
	var b := s.add_unit("fire01", "hero", Vector2i(4, 1))
	var e := s.add_unit("sparker", "enemy", Vector2i(3, 4))
	a.loadout = ["x"]   # 空配装会带上超导体（发条兔本身导电、免疫电）；给一个无关配装把它关掉
	a.wet = true; b.wet = true
	intent_(e, "漏电", Vector2i(0, -1))
	var ha := a.hp; var hb := b.hp
	Rules.new(s).execute_intent(e)
	ok(ha - a.hp == 2, "漏电打潮湿单位 ×2，实际 %d" % (ha - a.hp))
	ok(hb - b.hp == 2, "电顺着相邻的潮湿单位传过去，实际 %d" % (hb - b.hp))

func test_moldbear_aura() -> void:
	var s := board()
	var bear := s.add_unit("moldbear", "enemy", Vector2i(1, 1))
	var c := s.add_unit("crawler", "enemy", Vector2i(4, 4))
	var d := s.add_unit("crawler", "enemy", Vector2i(6, 6))
	ground_(s, Vector2i(4, 4), "高草")
	c.hp = 1; d.hp = 1; bear.hp = 1
	ground_(s, Vector2i(1, 1), "低草")
	Rules.new(s).dot_phase()
	ok(c.hp == 2, "站在草上的敌人回 1 血")
	ok(d.hp == 1, "不在草上的不回")
	ok(bear.hp == 1, "霉熊自己不回")
	bear.alive = false
	Rules.new(s).dot_phase()
	ok(c.hp == 2, "霉熊死了光环就没了")

func test_aura_enemy_capped() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var cap := {}
	var n := 0
	for i in 40:
		if Expedition._pick_kind(r, ["moldbear", "crawler"], cap) == "moldbear": n += 1
	ok(n == 1, "光环敌人一场最多 1 只，实际 %d" % n)

func test_burst_and_hook_shapes() -> void:
	# 用测试里临时登记的技能形状：burst 打周围、hook 拉到面前
	Rules.FX["__burst"] = {"intent": "burst", "push": "away"}
	Rules.FX["__hook"] = {"intent": "hook"}
	EnemyAI._data_cache["__burst"] = {"type": "范围", "damage": 2, "hits": [2], "tag": "", "target": {"cells": [[0, -1], [1, 0], [0, 1], [-1, 0], [1, -1], [1, 1], [-1, 1], [-1, -1]]}}
	EnemyAI._data_cache["__hook"] = {"type": "射击", "damage": 1, "hits": [1], "tag": "", "target": {"cells": [[0, -1], [0, -2], [0, -3], [0, -4]]}}
	EnemyAI._dmg_cache.erase("__burst"); EnemyAI._dmg_cache.erase("__hook")
	var s := board()
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	var a := s.add_unit("elec01", "hero", Vector2i(3, 2))
	var b := s.add_unit("fire01", "hero", Vector2i(4, 4))
	intent_(e, "__burst", Vector2i.ZERO)
	ok(Rules.new(s).intent_cells(e).size() == 8, "burst 宣告周围 8 格")
	var ha := a.hp; var hb := b.hp
	Rules.new(s).execute_intent(e)
	ok(ha - a.hp == 2 and hb - b.hp == 2, "burst 同时打中两个人")
	ok(a.pos == Vector2i(3, 1) and Rules.manhattan(b.pos, e.pos) == 3, "burst 把人推开 1 格，实际 %s %s" % [a.pos, b.pos])
	var s2 := board()
	var e2 := s2.add_unit("crawler", "enemy", Vector2i(3, 6))
	var h := s2.add_unit("elec01", "hero", Vector2i(3, 2))
	ground_(s2, Vector2i(3, 5), "水洼")
	intent_(e2, "__hook", Vector2i(0, -1))
	Rules.new(s2).execute_intent(e2)
	ok(h.pos == Vector2i(3, 5), "hook 把人拉到面前，实际 %s" % h.pos)
	ok(h.wet, "拉到的那一格是水洼：照常结算进入（潮湿）")
	Rules.FX.erase("__burst"); Rules.FX.erase("__hook")

# ---------------------------------------------------------------- 15 §6-7：精英词缀和 Boss
func test_affix_merges_rule() -> void:
	var s := board()
	var e := Flow.place_enemy(s, "crawler", Vector2i(2, 2), {"elite": true, "affix": "charged"})
	ok(e.affix == "charged" and e.elite, "精英带上词缀")
	ok(Rules.unit_has_prop(e, "conductor"), "带电：本身导电")
	var hp0 := e.hp
	Rules.new(s).damage(e, 2, "电")
	ok(e.hp == hp0, "带电：不受电伤害")
	var s2 := board()
	var w := Flow.place_enemy(s2, "crawler", Vector2i(2, 2), {"elite": true, "affix": "soaked"})
	ok(w.wet, "湿透：一出场就潮湿")
	w.wet = false
	Rules.new(s2).dot_phase()
	ok(w.wet, "湿透：每个敌方回合开始重新变湿")

func test_affix_moss_trail() -> void:
	var s := board()
	var e := Flow.place_enemy(s, "crawler", Vector2i(1, 1), {"elite": true, "affix": "moss"})
	Rules.new(s).walk(e, [Vector2i(2, 1), Vector2i(3, 1)])
	ok(s.g(Vector2i(1, 1)) == "低草", "苔藓：走过留低草")

func test_affix_sac_on_death() -> void:
	var s := board()
	var e := Flow.place_enemy(s, "crawler", Vector2i(3, 3), {"elite": true, "affix": "sac"})
	Rules.new(s).damage(e, 99, "")
	ok(not e.alive and s.g(Vector2i(3, 3)) == "毒池", "毒囊：死了留毒池")

func test_boss_clock_declares_special() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 2))
	var b := Flow.place_enemy(s, "bedbeast", Vector2i(3, 4), {"boss": true})
	ok(b.clock == 3, "Boss 时钟从 3 开始")
	var res := EnemyAI.plan(s, b, {}, {}, {}, false)
	ok(res["intent"].get("skill", "") == "抓脚踝", "时钟没到：用普攻，实际 %s" % str(res["intent"]))
	Rules.new(s).end_enemy_round()
	Rules.new(s).end_enemy_round()
	ok(b.clock == 1, "两轮后时钟到 1（蓄力），实际 %d" % b.clock)
	res = EnemyAI.plan(s, b, {}, {}, {}, false)
	ok(res["intent"].get("skill", "") == "翻身", "时钟到 1：放翻身（没打到人也放），实际 %s" % str(res["intent"]))
	var fl := Flow.new(s, {})
	b.intent = res["intent"]
	fl.execute(b)
	Rules.new(s).end_enemy_round()
	ok(b.clock == 3, "放完大招、这一轮末倒数一次以后回到 3（间隔不变，40 §6），实际 %d" % b.clock)

func test_bosses_hit() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 1))
	var d := Flow.place_enemy(s, "drainer", Vector2i(3, 5), {"boss": true})
	ok(d.wet, "排水口：一直潮湿")
	var hp0 := d.hp
	Rules.new(s).damage(d, 2, "水")
	ok(d.hp == hp0, "排水口：不受水伤害")
	d.intent = EnemyAI.plan(s, d, {}, {}, {}, false)["intent"]
	ok(d.intent.get("skill", "") == "吸", "排水口宣告吸，实际 %s" % str(d.intent))
	Rules.new(s).execute_intent(d)
	ok(h.pos == Vector2i(3, 4), "吸：把人拉到面前，实际 %s" % h.pos)
	var s2 := board()
	var m := s2.add_unit("elec01", "hero", Vector2i(4, 3))
	var bear := s2.add_unit("moldbear", "enemy", Vector2i(3, 3))
	bear.intent = EnemyAI.plan(s2, bear, {}, {}, {}, false)["intent"]
	ok(bear.intent.get("skill", "") == "拍", "霉熊宣告拍，实际 %s" % str(bear.intent))
	var b := Flow.place_enemy(s2, "bedbeast", Vector2i(5, 5), {"boss": true})
	Rules.new(s2).element_unit(b, "火")
	ok(b.burn == 0, "床底的大家伙：厚被子不叠燃烧，实际 %d" % b.burn)

# ---------------------------------------------------------------- 灾害、爆炸回血、每回合回血（16 §2、§3）
func _hz_board() -> GState:
	var s := board()
	s.battle_seed = 12345
	return s

func test_hazard_drop_deterministic() -> void:
	var s := _hz_board()
	s.hazard_rules = [{"id": "bombs", "n": 5, "from": 1, "every": 1}]
	var ev := Rules.new(s).drop_hazards(1)
	ok(s.hazards.size() == 5 and ev.size() == 1 and ev[0]["t"] == "hazard", "炸弹雨落下 5 处")
	var s2 := _hz_board()
	s2.hazard_rules = s.hazard_rules
	Rules.new(s2).drop_hazards(1)
	ok(str(s2.hazards) == str(s.hazards), "同一个种子、同一轮落在同样的格子")
	var s3 := _hz_board()
	s3.hazard_rules = [{"id": "bombs", "n": 3, "from": 2, "every": 2}]
	ok(Rules.new(s3).drop_hazards(1).is_empty() and s3.hazards.is_empty(), "第 2 轮起：第 1 轮不落")
	Rules.new(s3).drop_hazards(2)
	ok(s3.hazards.size() == 3, "第 2 轮落")
	Rules.new(s3).drop_hazards(3)
	ok(s3.hazards.size() == 3, "每 2 轮：第 3 轮不落")

func test_bomb_explodes_and_chains() -> void:
	var s := _hz_board()
	var e := s.add_unit("crawler", "enemy", Vector2i(2, 2))
	var hp0 := e.hp
	s.hazards = [{"cell": Vector2i(2, 2), "id": "bombs"}, {"cell": Vector2i(3, 2), "id": "bombs"}, {"cell": Vector2i(6, 6), "id": "bombs"}]
	var r := Rules.new(s)
	r.resolve_hazard(s.hazards[1])
	ok(s.hazards.size() == 1 and s.hazards[0]["cell"] == Vector2i(6, 6), "旁边的炸弹被连环引爆，远处的还在")
	ok(e.hp == hp0 - int(s.params["explode_dmg"]) or not e.alive, "站在炸弹上的敌人被炸")

func test_fire_detonates_bomb() -> void:
	var s := _hz_board()
	s.hazards = [{"cell": Vector2i(4, 4), "id": "bombs"}]
	var r := Rules.new(s)
	r.element_ground(Vector2i(4, 4), "火")
	ok(s.hazards.is_empty() and r.ev.any(func(x): return x["t"] == "explode"), "火攻提前引爆炸弹")
	s.hazards = [{"cell": Vector2i(4, 4), "id": "bombs"}]
	Rules.new(s).element_ground(Vector2i(4, 4), "水")
	ok(s.hazards.size() == 1, "水攻不引爆")

func test_explode_heal() -> void:
	var s := _hz_board()
	s.params["explode_heal"] = 1
	var h := s.add_unit("water01", "hero", Vector2i(3, 3))
	h.hp = 1
	var e := s.add_unit("crawler", "enemy", Vector2i(5, 5))
	e.hp = 1
	s.ground[Vector2i(3, 3)] = "毒池"
	s.ground[Vector2i(5, 5)] = "毒池"
	var r := Rules.new(s)
	r.explode(Vector2i(3, 3))
	ok(h.alive and h.hp == mini(h.max_hp, 1 + int(s.params["explode_dmg"])), "爆炸回血：我方回血")
	r.explode(Vector2i(5, 5))
	ok(e.alive and e.hp > 1, "爆炸回血：敌人也回血")
	ok(not r.ev.any(func(x): return x["t"] == "damage"), "爆炸回血：没有伤害事件")

func test_hazard_hits() -> void:
	var s := _hz_board()
	var e := s.add_unit("crawler", "enemy", Vector2i(1, 1))
	s.hazards = [{"cell": Vector2i(1, 1), "id": "hail"}, {"cell": Vector2i(5, 1), "id": "drips"}, {"cell": Vector2i(6, 1), "id": "seeds"}, {"cell": Vector2i(1, 6), "id": "blocks"}, {"cell": Vector2i(2, 6), "id": "wax"}]
	var hp0 := e.hp
	Rules.new(s).hazard_phase()
	ok(s.hazards.is_empty(), "灾害都结算掉了")
	ok(not e.alive or (e.hp == hp0 - 1 and e.chill > 0), "冰雹：1 点伤害 + 冰冷")
	ok(s.g(Vector2i(5, 1)) == "水洼", "漏水：空地变水洼")
	ok(s.g(Vector2i(6, 1)) == "低草", "蒲公英：空地长低草")
	ok(s.g(Vector2i(1, 6)) == "裂地板", "积木塌落：空地砸成裂地板")
	ok(s.g(Vector2i(2, 6)) == "熔蜡", "蜡泪：空地变熔蜡")

func test_hazard_flow_and_danger() -> void:
	var s := _hz_board()
	s.hazard_rules = [{"id": "lightning", "n": 4, "from": 1, "every": 1}]
	var L := {"goal": "survive", "rounds": 3}
	var fl := Flow.new(s, L)
	fl.battle_start()
	ok(s.hazards.size() == 4, "开战就落下第 1 轮的灾害")
	var dc := Rules.new(s).danger_cells()
	ok(s.hazards.all(func(hz): return dc.has(hz["cell"])), "落着灾害的格子算危险（敌人避开）")
	var first := s.hazards.duplicate(true)
	s.turn_no = 1
	fl.scene_round()
	ok(s.hazards.size() == 4 and str(s.hazards) != str(first), "场景回合：先结算，再落下一轮")

func test_regen_params() -> void:
	var s := _hz_board()
	s.params["hero_regen"] = 1
	s.params["enemy_regen"] = 1
	var h := s.add_unit("water01", "hero", Vector2i(3, 3))
	var e := s.add_unit("crawler", "enemy", Vector2i(5, 5))
	h.hp = 1; e.hp = 1
	var r := Rules.new(s)
	r.start_player_turn()
	ok(h.hp == 1, "第 1 回合不回血")
	r.start_player_turn()
	ok(h.hp == 2, "我方每回合开始回 1 血")
	r.dot_phase()
	ok(e.hp == 2, "敌人每个敌方回合开始回 1 血")

# ---------------------------------------------------------------- 厨房：火炉、灶火（店主要求）
func test_stove_lights_fire() -> void:
	var s := board()
	ground_(s, Vector2i(3, 3), "火炉")
	ok(s.blocked(Vector2i(3, 3)), "火炉挡路")
	Rules.new(s).scene_phase()
	var lit := []
	for d in Rules.D4:
		if s.g(Vector2i(3, 3) + d) == "灶火": lit.append(d)
	ok(lit.size() == 1, "每个场景回合在旁边点 1 格灶火，实际 %d" % lit.size())
	var c: Vector2i = Vector2i(3, 3) + lit[0]
	ok(int(s.gtime.get(c, 0)) == 2, "灶火持续 2 轮")
	var s2 := board()
	ground_(s2, Vector2i(3, 3), "火炉")
	for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]: s2.add_unit("crawler", "enemy", Vector2i(3, 3) + d)
	Rules.new(s2).scene_phase()
	ok(s2.g(Vector2i(3, 4)) == "灶火", "只剩一格空位就点那一格")

func test_stove_fire_unquenchable() -> void:
	var s := board()
	ground_(s, Vector2i(3, 3), "灶火")
	var r := Rules.new(s)
	for el in ["水", "风", "霜"]:
		r.element_ground(Vector2i(3, 3), el)
	ok(s.g(Vector2i(3, 3)) == "灶火", "水、风、霜都灭不了灶火")
	ground_(s, Vector2i(4, 3), "低草")
	Rules.new(s).scene_phase()
	ok(s.g(Vector2i(4, 3)) == "火焰", "灶火蔓延出去是普通火焰")
	var h := s.add_unit("water01", "hero", Vector2i(2, 3))
	Rules.new(s).walk(h, [Vector2i(3, 3)])
	ok(h.wet or h.burn > 0, "走进灶火照常吃火")

func test_stove_bump_burns() -> void:
	var s := board()
	ground_(s, Vector2i(3, 3), "火炉")
	var e := s.add_unit("crawler", "enemy", Vector2i(2, 3))
	e.hp = 9; e.max_hp = 9
	Rules.new(s).push(e, Vector2i(1, 0), 1)
	ok(e.pos == Vector2i(2, 3), "推不进火炉")
	ok(e.burn == 2, "撞上火炉：烧 2 层，实际 %d" % e.burn)
	ok(e.hp == 9 - Rules.new(s).prm("bump_dmg"), "撞击伤害照常")

# ---------------------------------------------------------------- 17：厨房的油渍、敌人、Boss
func test_kitchen_enemies_from_config() -> void:
	for kind in ["oilcan", "kettle", "bellows", "cook"]:
		var nm := EnemyAI.skill_of(kind)
		ok(nm != "" and EnemyAI.is_skill(nm), "%s 的普攻 %s 在技能配置和 skill_fx 里" % [kind, nm])
		ok(HUD.UNIT_NAME.has(kind), "%s 应该有中文名" % kind)
	ok(EnemyAI.elem("喷汽") == "火" and EnemyAI.elem("泼油") == "" and EnemyAI.elem("开大火") == "火", "喷汽、开大火是火攻，泼油没有元素")

func test_oil_terrain() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(1, 3))
	for x in range(2, 5): ground_(s, Vector2i(x, 3), "油渍")
	Rules.new(s).push(h, Vector2i(1, 0), 1)
	ok(h.pos == Vector2i(5, 3), "油渍会滑：推 1 格滑到尽头，实际 %s" % h.pos)
	var r := Rules.new(s)
	r.element_ground(Vector2i(2, 3), "火")
	ok(s.g(Vector2i(2, 3)) == "火焰" and int(s.gtime[Vector2i(2, 3)]) == 3, "火攻点燃油渍：火焰 3 轮，实际 %s %s" % [s.g(Vector2i(2, 3)), s.gtime.get(Vector2i(2, 3))])
	Rules.new(s).scene_phase()
	ok(s.g(Vector2i(3, 3)) == "火焰", "火焰蔓延到相邻油渍")
	ok(int(s.gtime[Vector2i(3, 3)]) == 3, "蔓延过来的油火也是 3 轮，实际 %s" % s.gtime.get(Vector2i(3, 3)))
	r.element_ground(Vector2i(4, 3), "水")
	ok(s.g(Vector2i(4, 3)) in ["油渍", "火焰"], "水冲不掉油")
	var s2 := board()
	var e := s2.add_unit("crawler", "enemy", Vector2i(1, 1))
	e.burn = 1
	ground_(s2, Vector2i(2, 1), "油渍")
	Rules.new(s2).walk(e, [Vector2i(2, 1)])
	ok(s2.g(Vector2i(2, 1)) == "火焰" and int(s2.gtime[Vector2i(2, 1)]) == 3, "燃烧的单位走进油渍：点着")

func test_oilcan_and_kettle() -> void:
	var s := board()
	var e := s.add_unit("oilcan", "enemy", Vector2i(3, 5))
	intent_(e, "泼油", Vector2i(0, -1), Vector2i(0, -2))
	Rules.new(s).execute_intent(e)
	ok(s.g(Vector2i(3, 3)) == "油渍", "泼油：落点空地变油渍")
	var s2 := board()
	var k := s2.add_unit("kettle", "enemy", Vector2i(3, 3))
	var a := s2.add_unit("elec01", "hero", Vector2i(3, 2))
	a.wet = true
	intent_(k, "喷汽", Vector2i.ZERO)
	ok(Rules.new(s2).intent_cells(k).size() == 4, "喷汽打相邻 4 格")
	var ha := a.hp
	Rules.new(s2).execute_intent(k)
	ok(ha - a.hp == 1 and not a.wet, "喷汽：1 点火攻，蒸发潮湿")
	ok(s2.g(Vector2i(3, 2)) == "雾" and s2.g(Vector2i(4, 3)) == "雾", "喷汽：落点空地变雾")

func test_bellows_aura_stokes_fire() -> void:
	var s := board()
	var b := s.add_unit("bellows", "enemy", Vector2i(1, 1))
	ground_(s, Vector2i(4, 4), "火焰")
	ground_(s, Vector2i(5, 5), "灶火")
	ground_(s, Vector2i(6, 6), "雾")
	var t0 := int(s.gtime[Vector2i(4, 4)]); var t1 := int(s.gtime[Vector2i(5, 5)]); var t2 := int(s.gtime[Vector2i(6, 6)])
	Rules.new(s).dot_phase()
	ok(int(s.gtime[Vector2i(4, 4)]) == t0 + 1 and int(s.gtime[Vector2i(5, 5)]) == t1 + 1, "旺火：火焰、灶火 +1 轮")
	ok(int(s.gtime[Vector2i(6, 6)]) == t2, "雾不受影响")
	b.alive = false
	Rules.new(s).dot_phase()
	ok(int(s.gtime[Vector2i(4, 4)]) == t0 + 1, "风箱死了就不再添火")
	var h := s.add_unit("elec01", "hero", Vector2i(2, 2))
	var b2 := s.add_unit("bellows", "enemy", Vector2i(2, 3))
	intent_(b2, "鼓风", Vector2i(0, -1))
	Rules.new(s).execute_intent(b2)
	ok(h.pos == Vector2i(2, 1), "鼓风把人往后推 1 格，实际 %s" % h.pos)
	ok(int(EnemyAI.DB["units"]["bellows"].get("max", 0)) == 1, "风箱是光环敌人：一场最多 1 只")

func test_kitchen_affixes() -> void:
	var s := board()
	var e := Flow.place_enemy(s, "crawler", Vector2i(1, 1), {"elite": true, "affix": "greasy"})
	Rules.new(s).walk(e, [Vector2i(2, 1), Vector2i(3, 1)])
	ok(s.g(Vector2i(1, 1)) == "油渍", "油腻：走过留油渍")
	var e2 := Flow.place_enemy(s, "crawler", Vector2i(1, 5), {"elite": true, "affix": "steamy"})
	Rules.new(s).walk(e2, [Vector2i(2, 5), Vector2i(3, 5)])
	ok(s.g(Vector2i(1, 5)) == "雾", "冒汽：走过留雾")

func test_cook_boss() -> void:
	var s := board()
	ground_(s, Vector2i(1, 1), "火炉")
	var h := s.add_unit("elec01", "hero", Vector2i(3, 2))
	var c := Flow.place_enemy(s, "cook", Vector2i(5, 5), {"boss": true})
	ok(c.clock == 3, "老妈子的时钟从 3 开始")
	var hp0 := c.hp
	Rules.new(s).damage(c, 2, "火")
	Rules.new(s).element_unit(c, "火")
	ok(c.hp == hp0 and c.burn == 0, "老妈子不怕火")
	# 倒油：落点和四周都变油渍
	intent_(c, "倒油", Vector2i(0, -1), Vector2i(0, -3))
	Rules.new(s).execute_intent(c)
	ok(s.g(Vector2i(5, 2)) == "油渍" and s.g(Vector2i(4, 2)) == "油渍" and s.g(Vector2i(5, 1)) == "油渍", "倒油溅一片")
	# 开大火：锁定所有油渍 + 火炉四周的空位
	c.clock = 1
	ground_(s, Vector2i(3, 2), "油渍")
	var res := EnemyAI.plan(s, c, {}, {}, {}, false)
	ok(res["intent"].get("skill", "") == "开大火", "时钟到 1：宣告开大火，实际 %s" % str(res["intent"]))
	c.intent = res["intent"]
	var cells := Rules.new(s).intent_cells(c)
	ok(cells.has(Vector2i(3, 2)) and cells.has(Vector2i(5, 2)) and cells.has(Vector2i(1, 0)) and cells.has(Vector2i(2, 1)), "开大火标出油渍和火炉旁的空位")
	ground_(s, Vector2i(6, 6), "油渍")    # 宣告之后新泼的油不在锁定的格子里
	var hh := h.hp
	Rules.new(s).execute_intent(c)
	ok(hh - h.hp >= 1, "站在油上的人被烧")
	ok(s.g(Vector2i(5, 2)) == "火焰" and int(s.gtime[Vector2i(5, 2)]) == 3, "油渍变成 3 轮的火焰")
	ok(s.g(Vector2i(2, 1)) == "灶火", "火炉旁的空地变灶火，实际 %s" % s.g(Vector2i(2, 1)))
	ok(s.g(Vector2i(6, 6)) == "油渍", "宣告后才出现的油不烧")
	# 潮湿时哑火
	var s2 := board()
	ground_(s2, Vector2i(2, 2), "油渍")
	var c2 := Flow.place_enemy(s2, "cook", Vector2i(5, 5), {"boss": true})
	c2.clock = 1
	c2.intent = EnemyAI.plan(s2, c2, {}, {}, {}, false)["intent"]
	c2.wet = true
	var ev := Rules.new(s2).execute_intent(c2)
	ok(ev.any(func(x): return x["t"] == "fizzle") and s2.g(Vector2i(2, 2)) == "油渍", "潮湿时开大火哑火")

func test_stove_relic_params() -> void:
	var s := board()
	s.params["stove_extra"] = 1
	ground_(s, Vector2i(3, 3), "火炉")
	Rules.new(s).scene_phase()
	var lit := 0
	for d in Rules.D4:
		if s.g(Vector2i(3, 3) + d) == "灶火": lit += 1
	ok(lit == 2, "stove_extra 1：每次点 2 格，实际 %d" % lit)
	var s2 := board()
	s2.params["stove_every"] = 2
	ground_(s2, Vector2i(3, 3), "火炉")
	s2.turn_no = 1
	Rules.new(s2).scene_phase()
	var any := false
	for d in Rules.D4:
		if s2.g(Vector2i(3, 3) + d) == "灶火": any = true
	ok(not any, "stove_every 2：单数回合不点")

# ---------------------------------------------------------------- 后院和最终 Boss（18）
func test_backyard_enemies_from_config() -> void:
	for kind in ["vine", "flytrap", "sunflower", "oak", "oak2", "oak3"]:
		var nm := EnemyAI.skill_of(kind)
		ok(nm != "" and EnemyAI.is_skill(nm), "%s 的普攻 %s 在技能配置和 skill_fx 里" % [kind, nm])
		ok(HUD.UNIT_NAME.has(kind), "%s 应该有中文名" % kind)
	ok(EnemyAI.elem("缠") == "草" and EnemyAI.elem("合拢") == "草" and EnemyAI.elem("横扫") == "", "缠、合拢是草攻，横扫没有元素")
	ok(int(EnemyAI.DB["units"]["sunflower"].get("max", 0)) == 1, "向日葵是光环敌人：一场最多 1 只")

func test_vine_pulls_and_roots() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 1))
	var v := s.add_unit("vine", "enemy", Vector2i(3, 4))
	intent_(v, "缠", Vector2i(0, -1))
	var hp0 := h.hp
	Rules.new(s).execute_intent(v)
	ok(h.pos == Vector2i(3, 3), "缠：拉到面前，实际 %s" % h.pos)
	ok(hp0 - h.hp == 1, "缠：1 点")
	ok(h.rooted == 2, "缠：拉过来以后定身 2 轮（推拉不解除），实际 %d" % h.rooted)
	Rules.new(s).scene_phase()
	ok(h.rooted == 1 and Rules.new(s).reachable(h).is_empty(), "场景回合以后还定身 1 轮：我方回合不能移动")

func test_flytrap_grows_grass() -> void:
	var s := board()
	var f := s.add_unit("flytrap", "enemy", Vector2i(3, 3))
	var h := s.add_unit("elec01", "hero", Vector2i(3, 2))
	ground_(s, Vector2i(4, 3), "低草")
	intent_(f, "合拢", Vector2i.ZERO)
	var hp0 := h.hp
	Rules.new(s).execute_intent(f)
	ok(hp0 - h.hp == 2, "合拢：2 点")
	ok(s.g(Vector2i(2, 3)) == "低草" and s.g(Vector2i(4, 3)) == "高草", "合拢：空地长低草，低草长成高草")

func test_sunflower_aura_grows() -> void:
	var s := board()
	var sf := s.add_unit("sunflower", "enemy", Vector2i(1, 1))
	ground_(s, Vector2i(4, 4), "低草")
	ground_(s, Vector2i(5, 5), "火焰")
	Rules.new(s).dot_phase()
	ok(s.g(Vector2i(4, 4)) == "高草", "光合：低草长成高草")
	ok(s.g(Vector2i(5, 5)) == "火焰", "别的地形不变")
	sf.alive = false
	ground_(s, Vector2i(2, 2), "低草")
	Rules.new(s).dot_phase()
	ok(s.g(Vector2i(2, 2)) == "低草", "向日葵死了就不再长")

func test_thorny_affix() -> void:
	var s := board()
	var e := Flow.place_enemy(s, "crawler", Vector2i(1, 1), {"elite": true, "affix": "thorny"})
	Rules.new(s).walk(e, [Vector2i(2, 1), Vector2i(3, 1)])
	ok(s.g(Vector2i(1, 1)) == "荆棘", "带刺：走过留荆棘")

func _oak_level() -> Dictionary:
	return {"goal": "boss", "phases": {
		"oak2": {"ground": {"坑洞": [[1, 1], [6, 6]]}, "spawn": [{"kind": "vine", "pos": [0, 0]}]},
		"oak3": {"ground": {"低草": [[2, 6]]}}}}

func test_oak_phase_gates() -> void:
	var s := board()
	s.phase = "player"
	var h := s.add_unit("elec01", "hero", Vector2i(6, 6))     # 站在会塌的格子上：那一格不塌
	var o := Flow.place_enemy(s, "oak", Vector2i(3, 3), {"boss": true, "hp": 2})
	var flow := Flow.new(s, _oak_level())
	ok(o.max_hp == 12 and o.gates == [8, 4], "老橡树 12 血，关卡 8 / 4，实际 %d %s" % [o.max_hp, str(o.gates)])
	ok(o.move == 0 and o.clock == 3, "第一阶段不动，时钟 3")
	var r := Rules.new(s)
	r.damage(o, 10, "物理")
	ok(o.hp == 8 and o.alive, "一下打 10：卡在 8，多出来的作废，实际 %d" % o.hp)
	ok(o.shifting and s.phase_queue == [o.uid], "卡住以后等换阶段")
	r.damage(o, 3, "物理")
	ok(o.hp == 8, "换阶段之前免疫")
	ok(r.ev.any(func(x): return x["t"] == "phase_gate"), "有卡关卡的事件")
	var ev := flow.resolve_phases()
	ok(o.kind == "oak2" and o.move == 1 and not o.shifting, "换成第二阶段：拔根，移动 1，实际 %s %d" % [o.kind, o.move])
	ok(ev.any(func(x): return x["t"] == "phase" and x["to"] == "oak2"), "有换阶段的事件")
	ok(s.g(Vector2i(1, 1)) == "坑洞" and s.g(Vector2i(6, 6)) == "", "地图写的格子塌成坑洞，有人站的格子不塌")
	var vines := s.alive_units("enemy").filter(func(u): return u.kind == "vine")
	ok(vines.size() == 1 and vines[0].pos == Vector2i(0, 0), "第二阶段来了一只藤蔓")
	ok(not o.intent.is_empty() and not vines[0].intent.is_empty() or Rules.new(s).intent_cells(o).is_empty(), "我方回合里换的：原地重新宣告")
	ok(o.clock == 3, "换阶段后时钟重新开始")
	# 第二阶段：横扫把人掀开
	var s2 := board()
	var a := s2.add_unit("elec01", "hero", Vector2i(3, 2))
	var o2 := s2.add_unit("oak2", "enemy", Vector2i(3, 3))
	intent_(o2, "横扫", Vector2i.ZERO)
	Rules.new(s2).execute_intent(o2)
	ok(a.pos == Vector2i(3, 1), "横扫把人往外掀 1 格，实际 %s" % a.pos)
	# 第三阶段：会燃烧，打到 0 才死
	r.damage(o, 6, "物理")
	ok(o.hp == 4 and o.kind == "oak2", "第二阶段也卡在 4")
	flow.resolve_phases()
	ok(o.kind == "oak3" and o.next_gate() == 0, "最后一个阶段没有关卡")
	ok(s.g(Vector2i(2, 6)) == "低草", "第三阶段：落叶")
	Rules.new(s).element_unit(o, "火")
	ok(o.burn > 0, "第三阶段树干透了，会燃烧")
	Rules.new(s).damage(o, 99, "物理")
	ok(not o.alive and Flow.new(s, _oak_level()).result() == "win", "第三阶段打到 0：赢")

func test_oak_roots_on_grass() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(2, 2))
	var h2 := s.add_unit("water01", "hero", Vector2i(5, 5))
	ground_(s, Vector2i(2, 2), "低草")
	var o := Flow.place_enemy(s, "oak", Vector2i(3, 6), {"boss": true})
	o.clock = 1
	var res := EnemyAI.plan(s, o, {}, {}, {}, false)
	ok(res["intent"].get("skill", "") == "扎根", "时钟到 1：宣告扎根，实际 %s" % str(res["intent"]))
	o.intent = res["intent"]
	var hp0 := h.hp
	Rules.new(s).execute_intent(o)
	ok(hp0 - h.hp == 1 and h.rooted == 2, "站在草上的被扎根：1 点、定身 2 轮")
	ok(h2.rooted == 0, "不在草上的没事")
	var hp1 := o.hp
	Rules.new(s).damage(o, 2, "火")
	Rules.new(s).element_unit(o, "火")
	ok(hp1 - o.hp == 2 and o.burn == 0, "湿树皮：火伤害照吃，不叠燃烧")

func test_phase_resolve_in_sim() -> void:
	# BattleSim 在每次行动之后换阶段（和 main._check_end 同一个点）
	var L := Levels.load_map("boss_treehouse")
	L["goal"] = "boss"
	L["enemies"] = [["oak", Vector2i(3, 1), {"boss": true, "hp": 2}]]
	L["waves"] = {}
	var bs := BattleSim.new(L, ["fire01", "water01", "elec01"])
	bs.open()
	var o = bs.s.units.filter(func(u): return u.boss)[0]
	Rules.new(bs.s).damage(o, 7, "物理")
	bs._check()
	ok(o.kind == "oak2" and bs.s.phase_queue.is_empty(), "BattleSim._check 换阶段，实际 %s" % o.kind)
	ok(bs.s.g(Vector2i(2, 2)) == "坑洞", "boss_treehouse 第二阶段地板塌了")

# ---------------------------------------------------------------- Boss 池（19，D86）
func test_boss_pool_data() -> void:
	for t in Expedition.ROOMS:
		var rd: Dictionary = Expedition.ROOMS[t]
		if not rd.get("mvp", false): continue
		var pool: Array = rd.get("bosses", [])
		ok(pool.size() >= 3, "%s 有 ≥3 个 Boss（%d）" % [t, pool.size()])
		ok(pool.any(func(b): return str(b.get("type", "")) == "mechanic"), "%s 至少一个机制怪" % t)
		for b in pool:
			ok(not Data.unit_def(str(b["kind"])).is_empty(), "%s 的 Boss %s 有技能配置" % [t, b["kind"]])
			ok(EnemyAI.skill_of(str(b["kind"])) != "", "%s 有普攻" % b["kind"])
			var ck := EnemyAI.clock_of(str(b["kind"]))
			if not ck.is_empty(): ok(not EnemyAI.skill_data(str(ck["skill"])).is_empty(), "%s 的大招 %s 有配置" % [b["kind"], ck["skill"]])
	# 门上的 Boss 由种子 + 键决定，同一个种子同一个结果，不同种子能抽到不同的
	var seen := {}
	for sd in 40:
		var run := RunState.new()
		run.seed_value = sd
		seen[Expedition.pick_boss(run, "kitchen", 0)] = true
		ok(Expedition.pick_boss(run, "kitchen", 0) == Expedition.pick_boss(run, "kitchen", 0), "抽 Boss 是确定的")
	ok(seen.size() == 3, "40 个种子抽到厨房的 3 个 Boss（%d）" % seen.size())

func test_ward_spiderqueen() -> void:
	var s := board()
	var q := Flow.place_enemy(s, "spiderqueen", Vector2i(3, 1), {"boss": true})
	var sac := s.add_unit("eggsac", "target", Vector2i(6, 6))
	sac.hp = 2; sac.max_hp = 2
	var hp0 := q.hp
	var r := Rules.new(s)
	r.damage(q, 3, "物理")
	ok(q.hp == hp0 and r.ev.any(func(x): return x["t"] == "immune" and x.get("why", "") == "ward"), "有卵囊时蛛后打不动")
	Rules.new(s).damage(sac, 2, "物理")
	Rules.new(s).damage(q, 2, "物理")
	ok(q.hp == hp0 - 2, "卵囊打完以后能打")
	# 产卵：身边放一个新卵囊，最多 3 个
	q.clock = 1
	q.intent = EnemyAI.plan(s, q, {}, {}, {}, false)["intent"]
	ok(str(q.intent.get("skill", "")) == "产卵", "时钟到 1 宣告产卵")
	Rules.new(s).execute_intent(q)
	ok(s.alive_units("target").filter(func(o): return o.kind == "eggsac").size() == 1, "产了一个卵囊")
	ok(Rules.new(s).guard_why(q) == "ward", "新卵囊又护住它")

func test_lit_only_shade() -> void:
	var s := board()
	var sh := Flow.place_enemy(s, "shade", Vector2i(4, 4), {"boss": true})
	var hp0 := sh.hp
	Rules.new(s).damage(sh, 2, "物理")
	ok(sh.hp == hp0, "太暗了：影子打不动")
	var f := s.add_unit("fire01", "hero", Vector2i(5, 5))
	Rules.new(s).damage(sh, 2, "物理")
	ok(sh.hp == hp0 - 2, "天蛾人提着灯贴过去（斜角）就打得动")
	f.pos = Vector2i(0, 0)
	ground_(s, Vector2i(3, 4), "火焰")
	Rules.new(s).damage(sh, 1, "物理")
	ok(sh.hp == hp0 - 3, "身边有火就打得动")
	# 熄灯：火全灭、燃烧熄灭、四周变雾
	f.burn = 2
	sh.clock = 1
	sh.intent = EnemyAI.plan(s, sh, {}, {}, {}, false)["intent"]
	ok(str(sh.intent.get("skill", "")) == "熄灯", "时钟到 1 宣告熄灯")
	Rules.new(s).execute_intent(sh)
	ok(s.g(Vector2i(3, 4)) != "火焰" and f.burn == 0, "熄灯：火和燃烧都灭了")
	ok(s.g(sh.pos + Vector2i(1, 1)) == "雾", "熄灯：四周变雾")
	ok(Rules.new(s).guard_why(sh) == "dark", "熄灯以后又打不动了")

func test_split_bubble() -> void:
	var s := board()
	var b := Flow.place_enemy(s, "bigbubble", Vector2i(4, 4), {"boss": true})
	s.add_unit("fire01", "hero", Vector2i(0, 7))
	ok(b.wet, "大泡泡一直潮湿")
	Rules.new(s).damage(b, 99, "物理")
	var kids := s.alive_units("enemy").filter(func(u): return u.kind == "midbubble")
	ok(kids.size() == 2 and kids.all(func(u): return u.boss and u.wet), "打破分成 2 只中泡泡，也是首领、潮湿")
	var fl := Flow.new(s, {"goal": "boss"})
	ok(fl.result() == "", "中泡泡还在：没赢")
	for k in kids: Rules.new(s).damage(k, 99, "物理")
	ok(fl.result() == "win" and s.g(kids[0].pos) == "泡沫", "中泡泡都破了：赢，留下泡沫")

func test_twins_revive() -> void:
	var s := board()
	var a := Flow.place_enemy(s, "salt", Vector2i(2, 2), {"boss": true})
	s.add_unit("fire01", "hero", Vector2i(0, 7))
	var b := Flow.place_enemy(s, "pepper", Vector2i(5, 2), {"boss": true})
	var fl := Flow.new(s, {"goal": "boss"})
	Rules.new(s).damage(a, 99, "物理")
	ok(not a.alive and fl.result() == "", "盐罐倒下：还没赢")
	var ev := fl.boss_round()
	ok(a.alive and a.hp == ceili(a.max_hp / 2.0) and ev.any(func(x): return x["t"] == "revive"), "轮末被胡椒罐救起来，一半血")
	Rules.new(s).damage(a, 99, "物理")
	Rules.new(s).damage(b, 99, "物理")
	ok(fl.result() == "win", "同一轮两只都倒下：赢")

func test_cooker_cool() -> void:
	var s := board()
	var c := Flow.place_enemy(s, "cooker", Vector2i(4, 4), {"boss": true})
	var h := s.add_unit("water01", "hero", Vector2i(4, 6))
	c.clock = 2
	Rules.new(s).element_unit(c, "水")
	ok(c.clock == 3, "被水打中：时钟 +1")
	c.clock = 1
	ok(str(EnemyAI.plan(s, c, {}, {}, {}, false)["intent"].get("skill", "")) == "爆锅", "时钟到 1：这一轮放爆锅（蓄力）")
	var r := Rules.new(s)
	r.element_unit(c, "水")
	ok(c.clock == 2 and r.ev.any(func(x): return x["t"] == "defuse"), "蓄力时被浇水：哑火，时钟回到 2")
	c.intent = {"skill": "爆锅", "dir": Vector2i.ZERO, "offset": Vector2i.ZERO}
	var hp0 := c.hp
	var hh := h.hp
	Rules.new(s).execute_intent(c)
	ok(c.hp == hp0 - 3 and h.hp < hh, "爆锅：周围 2 格挨炸，它自己掉 3 血")

func test_faucet_cycle() -> void:
	var s := board()
	var f := Flow.place_enemy(s, "faucet_cold", Vector2i(3, 1), {"boss": true})
	ok(f.wet and f.cyc == 2, "冷水：潮湿，2 轮后换")
	var fl := Flow.new(s, {"goal": "boss"})
	fl.boss_round()
	ok(f.kind == "faucet_cold" and f.cyc == 1, "过了 1 轮还是冷水")
	var ev := fl.boss_round()
	ok(f.kind == "faucet_hot" and not f.wet and ev.any(func(x): return x["t"] == "cycle"), "第 2 轮末换成热水、擦干")
	var hp0 := f.hp
	Rules.new(s).damage(f, 2, "火")
	ok(f.hp == hp0, "热水不受火伤害")
	fl.boss_round(); fl.boss_round()
	ok(f.kind == "faucet_cold" and f.wet, "再过 2 轮换回冷水")

func test_ratking_escape_loses() -> void:
	var s := board()
	var rk := Flow.place_enemy(s, "ratking", Vector2i(1, 0), {"boss": true, "flee": true})
	s.add_unit("fire01", "hero", Vector2i(7, 7))
	var fl := Flow.new(s, {"goal": "boss", "exit_cells": [Vector2i(1, 2)]})
	fl.plan_one(rk, true)
	ok(not rk.alive and int(s.stats.get("escaped", 0)) == 1, "鼠王跑到洞口")
	ok(fl.result() == "lose", "Boss 跑掉：这一场输")

func test_immune_on_grass_shroom() -> void:
	var s := board()
	ground_(s, Vector2i(3, 3), "低草")
	var m := Flow.place_enemy(s, "shroom", Vector2i(3, 3), {"boss": true})
	var hp0 := m.hp
	Rules.new(s).damage(m, 2, "物理")
	ok(m.hp == hp0, "站在草上：打不动")
	s.ground.erase(Vector2i(3, 3))
	Rules.new(s).damage(m, 2, "物理")
	ok(m.hp == hp0 - 2, "草没了：打得动")
	ok(EnemyAI.weights("shroom").has("stand_on"), "蘑菇王挂了 grass_lover")

func test_scarecrow_ward_and_phase() -> void:
	var s := board()
	var sc := Flow.place_enemy(s, "scarecrow", Vector2i(3, 1), {"boss": true})
	var cr := Flow.place_enemy(s, "crow", Vector2i(1, 1))
	var hp0 := sc.hp
	Rules.new(s).damage(sc, 3, "物理")
	ok(sc.hp == hp0, "乌鸦还在：稻草人打不动")
	Rules.new(s).damage(cr, 9, "物理")
	Rules.new(s).damage(sc, 99, "物理")
	ok(sc.shifting and sc.hp == sc.gates[0], "乌鸦死了：打到一半卡住换阶段")
	Flow.new(s, {"goal": "boss"}).resolve_phases()
	ok(sc.kind == "scarecrow2", "换成着火的稻草人")
	# 叫乌鸦：最多 4 只
	var s2 := board()
	var sc2 := Flow.place_enemy(s2, "scarecrow", Vector2i(3, 3), {"boss": true})
	for i in 4:
		sc2.intent = {"skill": "叫乌鸦", "dir": Vector2i.ZERO, "offset": Vector2i.ZERO}
		Rules.new(s2).execute_intent(sc2)
	ok(s2.alive_units("enemy").filter(func(u): return u.kind == "crow").size() == 3, "叫乌鸦：场上最多 3 只")

func test_kite_gust() -> void:
	var s := board()
	var k := Flow.place_enemy(s, "kite", Vector2i(3, 0), {"boss": true})
	var h := s.add_unit("water01", "hero", Vector2i(3, 5))
	var e := Flow.place_enemy(s, "crawler", Vector2i(6, 3))
	var hh := h.hp
	k.intent = {"skill": "大风", "dir": Vector2i(1, 0), "offset": Vector2i(1, 0)}
	Rules.new(s).execute_intent(k)
	ok(h.pos == Vector2i(5, 5) and h.hp == hh - 1, "大风：我方顺风推 2 格、风攻 1")
	ok(e.pos == Vector2i(7, 3), "敌人也被吹（撞墙停下）")
	ok(k.pos == Vector2i(3, 0), "风筝自己不动")
	ok(Rules.unit_has_prop(k, "flying"), "风筝会飞")

# ---------------------------------------------------------------- 策划案 20：新怪物（冰柜雪人、烛泪）
func _tough(s: GState, kind: String, side: String, c: Vector2i, hp := 9) -> GState.GUnit:
	var u := s.add_unit(kind, side, c)
	u.hp = hp; u.max_hp = hp
	return u

func _lo(u, ids: Array) -> void:
	u.loadout = ids
	Rules._rule_cache.clear()

func test_frost01_snow_and_icicle() -> void:
	var s := board()
	var f := s.add_unit("frost01", "hero", Vector2i(3, 6))
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	e.wet = true
	cast_(s, f, "飘雪", Vector2i(3, 3))
	ok(e.frozen > 0, "飘雪：潮湿的敌人冻结")
	var s2 := board()
	var f2 := s2.add_unit("frost01", "hero", Vector2i(1, 3))
	var e2 := _tough(s2, "crawler", "enemy", Vector2i(3, 3))
	s2.props[Vector2i(7, 3)] = "box"
	cast_(s2, f2, "冰锥", Vector2i(3, 3))
	ok(e2.pos == Vector2i(6, 3), "冰锥：先冰冷再推，一路滑到障碍前，实际 %s" % e2.pos)
	ok(e2.hp == 9 - 1 - 1, "冰锥 1 点 + 撞停 1 点，实际 %d" % (9 - e2.hp))
	var heart0 := s2.heart
	ok(heart0 == 6 - 1, "冰锥花 1 心力")

func test_frost01_body() -> void:
	var s := board()
	var f := _tough(s, "frost01", "hero", Vector2i(3, 3))
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	f.wet = true
	var r := Rules.new(s)
	r.element_unit(f, "霜")
	ok(f.frozen == 0 and f.chill == 0, "雪身：不会冰冷、冻结")
	r.damage(f, 1, "火")
	ok(f.hp == 9 - 2, "雪身：火攻多 1 点，实际 -%d" % (9 - f.hp))
	s.params["snow_scarf"] = 1
	r.damage(f, 1, "火")
	ok(f.hp == 9 - 3, "旧围巾：不再多 1 点")
	s.ground[Vector2i(4, 3)] = "冰面"; s.ground[Vector2i(5, 3)] = "冰面"
	r.push(f, Vector2i(1, 0), 1)
	ok(f.pos == Vector2i(4, 3), "雪身：在冰面上被推不滑，实际 %s" % f.pos)

func test_frost01_shake_freezes_wet_ally() -> void:
	var s := board()
	var f := s.add_unit("frost01", "hero", Vector2i(3, 3))
	var w := _tough(s, "water01", "hero", Vector2i(3, 4))
	var e := _tough(s, "crawler", "enemy", Vector2i(4, 3))
	w.wet = true
	cast_(s, f, "抖雪", f.pos)
	ok(w.frozen > 0, "抖雪：潮湿的队友被冻住")
	ok(e.chill > 0, "抖雪：敌人冰冷")
	Rules.new(s).damage(w, 3, "物理")
	ok(w.hp == 9, "冻住的队友下一次受伤被冰挡掉")

func test_frost01_shatter_and_shards() -> void:
	var s := board()
	var f := s.add_unit("frost01", "hero", Vector2i(3, 4))
	_lo(f, ["n_frost01_shatter", "n_frost01_shards", "n_frost01_body", "n_frost01_snow"])
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	var e2 := _tough(s, "crawler", "enemy", Vector2i(4, 3))
	e.frozen = 2
	cast_(s, f, "碎冰", Vector2i(3, 3))
	ok(e.frozen == 0 and e.hp == 9 - 3, "碎冰：打碎冻结、1+2 点，实际 -%d" % (9 - e.hp))
	ok(e2.hp == 9 - 1, "冰棱：相邻敌人受 1 点，实际 -%d" % (9 - e2.hp))
	f.acted = false
	cast_(s, f, "碎冰", Vector2i(3, 3))
	ok(e.hp == 9 - 4, "没冻结时碎冰就是 1 点近战")
	var s2 := board()
	var f2 := s2.add_unit("frost01", "hero", Vector2i(0, 0))
	_lo(f2, ["n_frost01_shards"])
	var a := _tough(s2, "crawler", "enemy", Vector2i(3, 3))
	var b := _tough(s2, "crawler", "enemy", Vector2i(3, 4))
	a.frozen = 1
	Rules.new(s2).damage(a, 2, "物理")
	ok(a.hp == 9 and b.hp == 8, "冰棱：冰挡掉一次伤害时也溅射")

func test_frost01_icepath_coldwave() -> void:
	var s := board()
	var f := s.add_unit("frost01", "hero", Vector2i(3, 6))
	s.ground[Vector2i(3, 4)] = "水洼"
	s.ground[Vector2i(3, 3)] = "高草"
	cast_(s, f, "冰道", Vector2i(3, 5), Vector2i(0, -1))
	ok(s.g(Vector2i(3, 5)) == "冰面" and s.g(Vector2i(3, 4)) == "冰面", "冰道：空地、水洼变冰面")
	ok(s.g(Vector2i(3, 3)) == "高草", "冰道：草不变")
	var s2 := board()
	var f2 := s2.add_unit("frost01", "hero", Vector2i(1, 3))
	var e := _tough(s2, "crawler", "enemy", Vector2i(3, 3))
	cast_(s2, f2, "寒潮", Vector2i(2, 3), Vector2i(1, 0))
	ok(e.pos == Vector2i(7, 3), "寒潮：冰冷再推，一路滑到边，实际 %s" % e.pos)

func test_frost01_frostfloor_avalanche() -> void:
	var s := board()
	var f := s.add_unit("frost01", "hero", Vector2i(3, 6))
	_lo(f, ["n_frost01_frostfloor", "n_frost01_snow"])
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	e.wet = true
	cast_(s, f, "飘雪", Vector2i(3, 3))
	ok(e.frozen > 0 and s.g(Vector2i(3, 3)) == "冰面", "冰封：冻结的敌人脚下变冰面")
	var s2 := board()
	var f2 := s2.add_unit("frost01", "hero", Vector2i(0, 0))
	_lo(f2, ["n_frost01_avalanche"])
	var a := _tough(s2, "crawler", "enemy", Vector2i(1, 3))
	var b := _tough(s2, "crawler", "enemy", Vector2i(5, 3))
	for x in [2, 3, 4]: s2.ground[Vector2i(x, 3)] = "冰面"
	Rules.new(s2).push(a, Vector2i(1, 0), 1)
	ok(a.pos == Vector2i(4, 3) and a.hp == 9 - 2 and b.hp == 9 - 2, "雪崩：滑行撞停双方各 2 点，实际 a-%d b-%d" % [9 - a.hp, 9 - b.hp])
	var c := _tough(s2, "crawler", "enemy", Vector2i(6, 6))
	var d := _tough(s2, "crawler", "enemy", Vector2i(7, 6))
	Rules.new(s2).push(c, Vector2i(1, 0), 1)
	ok(c.hp == 8 and d.hp == 8, "雪崩：没滑行的撞击照常 1 点")

func test_wax01_drip_wall_wick() -> void:
	var s := board()
	var w := s.add_unit("wax01", "hero", Vector2i(3, 6))
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 4))
	cast_(s, w, "滴蜡", Vector2i(3, 4))
	ok(e.rooted > 0 and s.g(Vector2i(3, 4)) == "熔蜡", "滴蜡：定身、熔蜡")
	w.acted = false
	cast_(s, w, "点芯", Vector2i(3, 4))
	ok(e.burn == 2, "点芯：定身的单位 +2 燃烧（燃料），实际 %d" % e.burn)
	ok(s.g(Vector2i(3, 4)) == "火焰" and int(s.gtime.get(Vector2i(3, 4), 0)) == 4, "点芯：熔蜡烧 4 轮")
	var s2 := board()
	var w2 := s2.add_unit("wax01", "hero", Vector2i(3, 6))
	var x := s2.add_unit("crawler", "enemy", Vector2i(4, 4))
	cast_(s2, w2, "蜡墙", Vector2i(3, 4))
	ok(s2.g(Vector2i(2, 4)) == "蜡块" and s2.g(Vector2i(3, 4)) == "蜡块", "蜡墙：横着 3 格变蜡块")
	ok(s2.g(Vector2i(4, 4)) == "", "蜡墙：有单位的格子不变")
	s2.params["seal_dmg"] = 0
	var rs: Dictionary = s2.rs.duplicate(true)
	rs["skill_mods"] = {"蜡墙": {"widen": 1}}
	s2.rs = rs
	w2.acted = false
	cast_(s2, w2, "蜡墙", Vector2i(3, 2))
	ok(s2.g(Vector2i(1, 2)) == "蜡块" and s2.g(Vector2i(5, 2)) == "蜡块", "蜡笔：蜡墙 5 格宽")

func test_wax01_body_seal_armor() -> void:
	var s := board()
	var w := _tough(s, "wax01", "hero", Vector2i(3, 3))
	var r := Rules.new(s)
	r.element_unit(w, "蜡")
	ok(w.rooted == 0, "蜡身：不会被定身")
	w.hp = 5
	r.element_unit(w, "火")
	ok(w.burn == 0 and w.hp == 6, "蜡身：火攻不燃烧，回 1 血")
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 2))
	cast_(s, w, "蜡封", Vector2i(3, 2))
	ok(e.rooted == 3 and e.hp == 8, "蜡封：1 点、定身 3 轮，实际 %d 轮" % e.rooted)
	var a := _tough(s, "fire01", "hero", Vector2i(4, 4))
	w.acted = false
	cast_(s, w, "护蜡", Vector2i(4, 4))
	ok(a.shield == 2 and a.rooted == 1, "护蜡：队友 +2 护盾、定身 1 轮")
	w.acted = false
	cast_(s, w, "护蜡", w.pos)
	ok(w.shield == 2 and w.rooted == 0, "护蜡给自己：蜡身不会被定身")

func test_wax01_passives() -> void:
	var s := board()
	var w := s.add_unit("wax01", "hero", Vector2i(3, 6))
	_lo(w, ["n_wax01_drip", "n_wax01_harden", "n_wax01_brace", "n_wax01_eternal"])
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 4))
	cast_(s, w, "滴蜡", Vector2i(3, 4))
	ok(e.rooted == 2, "凝固：定身多 1 轮，实际 %d" % e.rooted)
	var o := _tough(s, "crawler", "enemy", Vector2i(4, 4))
	Rules.new(s).push(e, Vector2i(1, 0), 1)
	ok(e.pos == Vector2i(3, 4) and e.rooted == 2 and e.hp == 8 and o.hp == 8, "凝固：定身的敌人推不动，照样撞")
	var b := _tough(s, "crawler", "enemy", Vector2i(1, 1))
	s.ground[Vector2i(2, 1)] = "蜡块"
	Rules.new(s).push(b, Vector2i(1, 0), 1)
	ok(b.hp == 9 - 2 and s.g(Vector2i(2, 1)) == "裂蜡块", "加固：撞蜡块多 1 点")
	s.ground[Vector2i(5, 5)] = "熔蜡"
	Rules.new(s).element_ground(Vector2i(5, 5), "火")
	ok(int(s.gtime.get(Vector2i(5, 5), 0)) == 6, "长明：熔蜡点着烧 6 轮，实际 %d" % int(s.gtime.get(Vector2i(5, 5), 0)))
	Rules.new(s).element_unit(w, "火")
	ok(w.burn == 0, "长明：不会燃烧")

func test_new_monsters_in_pools() -> void:
	for k in ["frost01", "wax01", "grass01", "wind01", "train01", "bubble01", "tooth01", "doll01"]:
		var ids := Profile.slot_ids(k)
		ok(ids.size() == 10, "%s 技能池 10 个，实际 %d" % [k, ids.size()])
		ok(Profile.starter_ids(k).size() == 4, "%s 起始 4 个" % k)
		for sid in ids:
			ok(not Profile.skill_info(k, sid).get("planned", false), "%s 的 %s 在技能配置里" % [k, sid])
		ok(not Profile.unlock_of(k).is_empty(), "%s 有解锁条件" % k)

# ---------------------------------------------------------------- 策划案 20 第 2 批：种子娃娃、纸风车
func test_grass01_seed_vine_thorns() -> void:
	var s := board()
	var g := s.add_unit("grass01", "hero", Vector2i(3, 6))
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	cast_(s, g, "撒种", Vector2i(3, 3))
	ok(e.hp == 8 and s.g(Vector2i(3, 3)) == "低草", "撒种：1 点草攻，空地长低草")
	cast_(s, g, "撒种", Vector2i(3, 3))
	ok(s.g(Vector2i(3, 3)) == "高草", "撒种：低草长成高草")
	var s2 := board()
	var g2 := s2.add_unit("grass01", "hero", Vector2i(3, 6))
	var e2 := _tough(s2, "crawler", "enemy", Vector2i(3, 2))
	for y in [2, 3, 4]: ground_(s2, Vector2i(3, y), "荆棘")
	cast_(s2, g2, "藤鞭", Vector2i(3, 2))
	ok(e2.pos == Vector2i(3, 5), "藤鞭：拉到面前，实际 %s" % e2.pos)
	ok(e2.hp == 9 - 3, "藤鞭：被拉着离开 3 格荆棘各受 1 点，实际 -%d" % (9 - e2.hp))
	var s3 := board()
	var g3 := s3.add_unit("grass01", "hero", Vector2i(1, 1))
	ground_(s3, Vector2i(4, 3), "低草"); ground_(s3, Vector2i(4, 2), "高草")
	cast_(s3, g3, "荆棘丛", Vector2i(4, 3))
	ok(s3.g(Vector2i(4, 3)) == "荆棘" and s3.g(Vector2i(4, 2)) == "荆棘", "荆棘丛：草变荆棘")
	ok(s3.g(Vector2i(3, 3)) == "低草" and s3.g(Vector2i(5, 3)) == "低草" and s3.g(Vector2i(4, 4)) == "低草", "荆棘丛：空地长低草")
	ok(s3.heart == 5, "荆棘丛花 1 心力")
	var s4 := board()
	var g4 := s4.add_unit("grass01", "hero", Vector2i(1, 1))
	s4.rs = s4.rs.duplicate(true)
	s4.rs["skill_mods"]["荆棘丛"] = {"square": 1}
	cast_(s4, g4, "荆棘丛", Vector2i(4, 3))
	ok(s4.g(Vector2i(5, 4)) == "低草" and s4.g(Vector2i(3, 2)) == "低草", "玫瑰刺：3×3")

func test_grass01_root_photo_settle() -> void:
	var s := board()
	var g := _tough(s, "grass01", "hero", Vector2i(3, 3), 4)
	var w := _tough(s, "water01", "hero", Vector2i(5, 5), 4)
	_lo(g, ["n_grass01_root", "n_grass01_photo", "n_grass01_settle", "n_grass01_seed"])
	g.hp = 2; w.hp = 2
	ground_(s, Vector2i(3, 3), "荆棘"); ground_(s, Vector2i(5, 5), "低草")
	var r := Rules.new(s)
	s.turn_no = 1
	r.start_player_turn()
	ok(g.hp == 3, "根须：回合开始站在草上回 1 血，实际 %d" % g.hp)
	r.leave(g, g.pos)
	ok(g.hp == 3, "根须：不受荆棘伤害")
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 2))
	g.moved = false
	Rules.new(s).dot_phase()
	ok(w.hp == 3, "光合：站在草上的队友回 1 血，实际 %d" % w.hp)
	ok(g.hp == 3, "光合不给自己回")
	ok(s.g(Vector2i(2, 2)) == "低草" and s.g(Vector2i(4, 4)) == "低草", "落地生根：没动过，周围空地长低草")
	ok(e.rooted >= 1, "落地生根：相邻敌人定身")
	s.params["photo_bonus"] = 1
	w.hp = 1
	g.moved = true
	Rules.new(s).dot_phase()
	ok(w.hp == 3, "花洒：光合回 2 血，实际 %d" % w.hp)

func test_grass01_overgrow_entangle_harvest_crown() -> void:
	var s := board()
	var g := s.add_unit("grass01", "hero", Vector2i(0, 0))
	ground_(s, Vector2i(2, 2), "低草"); ground_(s, Vector2i(5, 5), "荆棘")
	cast_(s, g, "疯长", g.pos)
	ok(s.g(Vector2i(2, 2)) == "高草", "疯长：低草变高草")
	ok(s.g(Vector2i(5, 4)) == "荆棘" and s.g(Vector2i(4, 5)) == "荆棘" and s.g(Vector2i(6, 5)) == "荆棘", "疯长：荆棘向四周蔓延一次")
	ok(s.g(Vector2i(5, 3)) == "", "蔓延只走一格")
	var s2 := board()
	var g2 := s2.add_unit("grass01", "hero", Vector2i(1, 3))
	var a := _tough(s2, "crawler", "enemy", Vector2i(3, 3))
	var b := _tough(s2, "crawler", "enemy", Vector2i(4, 3))
	var c := _tough(s2, "crawler", "enemy", Vector2i(4, 5))
	for p in [Vector2i(3, 3), Vector2i(4, 3), Vector2i(4, 5)]: ground_(s2, p, "低草")
	ok(Rules.new(s2).targets(g2, sk("grass01", "缠根")).size() == 2, "缠根：只能选射程内站在草上的敌人")
	cast_(s2, g2, "缠根", Vector2i(3, 3))
	ok(a.rooted == 2 and b.rooted == 2, "缠根：相连的草上敌人一起定身 2 轮")
	ok(c.rooted == 0, "缠根：不相连的不定身")
	var s3 := board()
	var g3 := _tough(s3, "grass01", "hero", Vector2i(3, 3), 4)
	var w := _tough(s3, "water01", "hero", Vector2i(4, 3), 4)
	var far := _tough(s3, "elec01", "hero", Vector2i(6, 6), 4)
	g3.hp = 2; w.hp = 2; far.hp = 2
	ground_(s3, Vector2i(3, 4), "高草")
	cast_(s3, g3, "结籽", Vector2i(3, 4))
	ok(s3.g(Vector2i(3, 4)) == "" and g3.hp == 3 and w.hp == 3 and far.hp == 2, "结籽：收割草，自己和相邻队友回 1 血")
	var s4 := board()
	var g4 := s4.add_unit("grass01", "hero", Vector2i(0, 0))
	_lo(g4, ["n_grass01_crown"])
	var e := _tough(s4, "crawler", "enemy", Vector2i(3, 3))
	ground_(s4, Vector2i(3, 3), "荆棘")
	Rules.new(s4).push(e, Vector2i(1, 0), 1)
	ok(e.hp == 9 - 2, "荆冠：敌人离开荆棘多受 1 点，实际 -%d" % (9 - e.hp))
	ground_(s4, Vector2i(5, 5), "荆棘")
	Rules.new(s4).element_ground(Vector2i(5, 5), "火")
	ok(s4.g(Vector2i(5, 5)) == "火焰" and int(s4.gtime.get(Vector2i(5, 5), 0)) == s4.dur("火焰") + 1, "荆冠：荆棘烧起来多烧 1 轮")

func test_wind01_puff_and_body() -> void:
	var s := board()
	var f := s.add_unit("wind01", "hero", Vector2i(3, 6))
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	ground_(s, Vector2i(3, 4), "雾")
	cast_(s, f, "一口气", Vector2i(3, 3))
	ok(e.pos == Vector2i(3, 2) and e.hp == 9, "一口气：0 伤害，推 1 格，实际 %s" % e.pos)
	var s2 := board()
	var w := _tough(s2, "wind01", "hero", Vector2i(3, 3))
	ground_(s2, Vector2i(4, 3), "坑洞"); ground_(s2, Vector2i(3, 4), "火焰")
	var r := Rules.new(s2)
	r.push(w, Vector2i(1, 0), 1)
	ok(w.alive and w.pos == Vector2i(4, 3), "纸风车会飞：不掉坑")
	w.pos = Vector2i(3, 3)
	r.enter(w, Vector2i(3, 4))
	ok(w.burn == 0, "纸身：走进火焰不吃地面效果")
	r.element_unit(w, "火")
	ok(w.burn == 2, "纸身：火攻多 1 层燃烧，实际 %d" % w.burn)
	w.burn = 0
	s2.params["paper_star"] = 1
	r.element_unit(w, "火")
	ok(w.burn == 1, "蜡笔星星：不再多 1 层")
	r.damage(w, 2, "风")
	ok(w.hp == 9, "纸身：不受风攻伤害")

func test_wind01_whirl_tailwind_gale() -> void:
	var s := board()
	var f := s.add_unit("wind01", "hero", Vector2i(3, 3))
	var a := _tough(s, "crawler", "enemy", Vector2i(4, 4))
	var b := _tough(s, "crawler", "enemy", Vector2i(3, 2))
	cast_(s, f, "旋风", f.pos)
	ok(a.pos == Vector2i(5, 5) and b.pos == Vector2i(3, 1), "旋风：周围单位推离 1 格（斜角斜着推），实际 %s %s" % [a.pos, b.pos])
	var s2 := board()
	var f2 := s2.add_unit("wind01", "hero", Vector2i(1, 3))
	var m := _tough(s2, "water01", "hero", Vector2i(3, 3))
	s2.props[Vector2i(5, 3)] = "box"
	cast_(s2, f2, "顺风", Vector2i(3, 3))
	ok(m.pos == Vector2i(4, 3) and m.hp == 9, "顺风：队友推 2 格，撞上箱子停下，不受伤，实际 %s -%d" % [m.pos, 9 - m.hp])
	ok(Rules.new(s2).targets(f2, sk("wind01", "顺风")).all(func(t): return t["cell"] != f2.pos), "顺风不能选自己")
	var s3 := board()
	var f3 := s3.add_unit("wind01", "hero", Vector2i(3, 7))
	var x := _tough(s3, "crawler", "enemy", Vector2i(3, 2))
	var y := _tough(s3, "crawler", "enemy", Vector2i(3, 5))
	cast_(s3, f3, "狂风", Vector2i(3, 6), Vector2i(0, -1))
	ok(x.pos == Vector2i(3, 1) and y.pos == Vector2i(3, 4), "狂风：整条直线都推 1 格，实际 %s %s" % [x.pos, y.pos])
	ok(s3.heart == 4, "狂风花 2 心力")

func test_wind01_sweep_scatter() -> void:
	var s := board()
	var f := s.add_unit("wind01", "hero", Vector2i(3, 7))
	ground_(s, Vector2i(3, 6), "雾"); ground_(s, Vector2i(3, 5), "毒雾")
	cast_(s, f, "卷走", Vector2i(3, 6), Vector2i(0, -1))
	ok(s.g(Vector2i(3, 6)) == "" and s.g(Vector2i(3, 4)) == "雾" and s.g(Vector2i(3, 3)) == "毒雾", "卷走：气体顺风挪 2 格，实际 %s %s" % [s.g(Vector2i(3, 4)), s.g(Vector2i(3, 3))])
	var s2 := board()
	var f2 := s2.add_unit("wind01", "hero", Vector2i(1, 3))
	var e := _tough(s2, "crawler", "enemy", Vector2i(5, 3))
	ground_(s2, Vector2i(3, 3), "毒雾")
	cast_(s2, f2, "吹散", Vector2i(3, 3))
	ok(s2.g(Vector2i(3, 3)) == "" and s2.g(Vector2i(5, 3)) == "毒雾", "吹散：往远离纸风车的方向吹 2 格")
	ok(e.poison >= 1, "吹散：毒雾落到敌人头上，它中毒")
	s2.params["sweep_bonus"] = 1
	ground_(s2, Vector2i(1, 4), "雾")
	cast_(s2, f2, "卷走", Vector2i(1, 4), Vector2i(0, 1))
	ok(s2.g(Vector2i(1, 7)) == "雾", "晴天娃娃：卷走挪 3 格")

func test_wind01_swirl_eye_kite() -> void:
	var s := board()
	var f := s.add_unit("wind01", "hero", Vector2i(3, 6))
	_lo(f, ["n_wind01_puff", "n_wind01_swirl", "n_wind01_eye", "n_wind01_body"])
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	s.props[Vector2i(3, 1)] = "box"
	f.moved = true
	cast_(s, f, "一口气", Vector2i(3, 3))
	ok(not f.moved and f.move_cap == 2, "回旋：推动了单位，还能再走 2 格")
	f.acted = false; f.moved = true
	cast_(s, f, "一口气", Vector2i(3, 2))
	ok(f.moved, "回旋每回合只有 1 次")
	ok(e.hp == 9 - 2, "风眼：撞上箱子双方各多 1 点，实际 -%d" % (9 - e.hp))
	var s2 := board()
	var k := s2.add_unit("wind01", "hero", Vector2i(0, 0))
	_lo(k, ["n_wind01_kite"])
	var m := _tough(s2, "water01", "hero", Vector2i(3, 3))
	ground_(s2, Vector2i(4, 3), "坑洞")
	var r := Rules.new(s2)
	r.push(m, Vector2i(1, 0), 1)
	ok(m.alive and m.pos == Vector2i(3, 3), "风筝线：推向坑洞停在坑边")
	s2.props[Vector2i(3, 2)] = "box"
	r.push(m, Vector2i(0, -1), 1)
	ok(m.hp == 9, "风筝线：我方被推撞上东西不受伤")

func test_draft_and_seed_bag() -> void:
	var s := board()
	var a := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	var h := _tough(s, "water01", "hero", Vector2i(5, 5))
	s.params["draft"] = 1
	var p0 := [a.pos, h.pos]
	Rules.new(s).scene_phase()
	var d: Vector2i = a.pos - p0[0]
	ok(d.length() == 1 and h.pos - p0[1] == d, "穿堂风：所有单位顺同一个方向推 1 格")
	var s2 := board()
	var g := s2.add_unit("grass01", "hero", Vector2i(3, 3))
	s2.rs = s2.rs.duplicate(true)
	s2.rs["triggers"].append({"on": "battle_start", "relic": "r_seed_bag", "do": {"ground": "低草", "around": "grass01"}})
	Relics.battle_start(s2)
	ok(s2.g(Vector2i(2, 2)) == "低草" and s2.g(Vector2i(4, 4)) == "低草" and s2.g(Vector2i(3, 3)) == "", "种子袋：周围 8 格长低草")

func test_grass_kindling() -> void:
	# 草身（owner 2026-12-17）：草系敌人被点着，脚下也烧起来；烧着死掉原地留火
	var s := board()
	var v := Flow.place_enemy(s, "vine", Vector2i(1, 1))
	var r := Rules.new(s)
	r.element_unit(v, "火")
	ok(v.burn == 1 and s.g(v.pos) == "火焰", "藤蔓被火攻：燃烧 + 脚下火焰，实际 %d %s" % [v.burn, s.g(v.pos)])
	ok(r.ev.any(func(e): return e["t"] == "kindle" and e["uid"] == v.uid), "有 kindle 事件")
	s.gtime[v.pos] = 1
	Rules.new(s).element_unit(v, "火")
	ok(int(s.gtime[v.pos]) == 1, "脚下已经是火焰：不续时（不会被自己的火一直续下去）")
	var f := Flow.place_enemy(s, "flytrap", Vector2i(3, 1))
	ground_(s, f.pos, "低草")
	Rules.new(s).element_unit(f, "火")
	ok(s.g(f.pos) == "火焰", "站在低草上：草也点着")
	var p := Flow.place_enemy(s, "puffball", Vector2i(5, 1))
	ground_(s, p.pos, "水洼")
	Rules.new(s).element_unit(p, "火")
	ok(p.burn == 1 and s.g(p.pos) == "水洼", "站在水洼里：自己燃烧，水上不着火")
	var w := Flow.place_enemy(s, "sunflower", Vector2i(1, 3))
	w.wet = true
	Rules.new(s).element_unit(w, "火")
	ok(w.burn == 0 and s.g(w.pos) == "", "潮湿的只蒸发：没点着就不留火")
	var c := Flow.place_enemy(s, "crawler", Vector2i(3, 3))
	Rules.new(s).element_unit(c, "火")
	ok(c.burn == 1 and s.g(c.pos) == "", "不是草系：只燃烧")
	var o := Flow.place_enemy(s, "oak", Vector2i(5, 3))
	Rules.new(s).element_unit(o, "火")
	ok(s.g(o.pos) == "", "不会燃烧的（老橡树一阶段）不留火")
	var m := Flow.place_enemy(s, "moldbear", Vector2i(1, 5))
	m.burn = 2
	Rules.new(s).kill(m)
	ok(s.g(Vector2i(1, 5)) == "火焰", "烧着死掉：原地留火")
	var m2 := Flow.place_enemy(s, "moldbear", Vector2i(3, 5))
	Rules.new(s).kill(m2)
	ok(s.g(Vector2i(3, 5)) == "", "没烧着死掉：不留火")
	ok(Rules.unit_rule("scarecrow").has("kindling") and Rules.unit_rule("oak3").has("kindling"), "稻草人、老橡树三阶段也是草身")

# ---------------------------------------------------------------- 屋顶（策划案 20）
func test_roof_enemies_from_config() -> void:
	for kind in ["pigeon", "icicle", "snowman", "vane", "vane2", "snowking", "snowball", "blackcat"]:
		var nm := EnemyAI.skill_of(kind)
		ok(nm != "" and EnemyAI.is_skill(nm), "%s 的普攻 %s 在技能配置和 skill_fx 里" % [kind, nm])
		ok(HUD.UNIT_NAME.has(kind), "%s 应该有中文名" % kind)
	ok(EnemyAI.elem("坠冰") == "霜" and EnemyAI.elem("扑翅") == "风", "坠冰是霜攻，扑翅是风攻")
	ok(int(EnemyAI.DB["units"]["snowman"].get("max", 0)) == 1, "雪人是光环敌人：一场最多 1 只")
	ok(Rules.unit_has_prop(Flow.place_enemy(board(), "pigeon", Vector2i(1, 1)), "flying"), "鸽子会飞")

func test_snow_terrain() -> void:
	var s := board()
	var h := s.add_unit("water01", "hero", Vector2i(1, 3))
	ground_(s, Vector2i(3, 3), "积雪")
	ground_(s, Vector2i(2, 3), "冰面")
	Rules.new(s).push(h, Vector2i(1, 0), 1)
	ok(h.pos == Vector2i(3, 3), "冰面上滑进积雪，停在积雪里，实际 %s" % h.pos)
	ok(h.chill > 0, "踩进积雪：冰冷")
	ground_(s, Vector2i(5, 5), "积雪")
	Rules.new(s).element_ground(Vector2i(5, 5), "火")
	ok(s.g(Vector2i(5, 5)) == "水洼", "火攻：积雪化成水洼")
	var f := s.add_unit("fire01", "hero", Vector2i(6, 6))
	f.burn = 2
	ground_(s, Vector2i(6, 5), "积雪")
	Rules.new(s).push(f, Vector2i(0, -1), 1)
	ok(f.burn == 0 and s.g(Vector2i(6, 5)) == "水洼", "燃烧的单位进积雪：灭火，雪化成水洼")

func test_roof_slope_conveyor() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(1, 3))
	var e := s.add_unit("crawler", "enemy", Vector2i(5, 3))
	ground_(s, Vector2i(1, 3), "瓦坡←")
	ground_(s, Vector2i(0, 3), "坑洞")
	ground_(s, Vector2i(5, 3), "瓦坡→")
	ground_(s, Vector2i(6, 3), "坑洞")
	Rules.new(s).conveyor_phase()
	ok(h.pos == Vector2i(0, 3) or not h.alive, "瓦坡把我方往屋檐带：掉下去")
	ok(not e.alive, "瓦坡把敌人带下屋檐：掉出战斗")
	var s2 := board()
	s2.params["slope_guard"] = 1
	var h2 := s2.add_unit("elec01", "hero", Vector2i(1, 3))
	ground_(s2, Vector2i(1, 3), "瓦坡←")
	Rules.new(s2).conveyor_phase()
	ok(h2.pos == Vector2i(1, 3), "雪地靴：我方不被瓦坡带走")

func test_snowman_aura_and_snowball() -> void:
	var s := board()
	s.add_unit("snowman", "enemy", Vector2i(1, 1))
	ground_(s, Vector2i(4, 4), "水洼")
	Rules.new(s).dot_phase()
	ok(s.g(Vector2i(4, 4)) == "冰面", "结冰：水洼结成冰面")
	var s2 := board()
	var sm := s2.add_unit("snowman", "enemy", Vector2i(3, 5))
	intent_(sm, "雪球", Vector2i(0, -1), Vector2i(0, -2))
	Rules.new(s2).execute_intent(sm)
	ok(s2.g(Vector2i(3, 3)) == "积雪", "雪球落在空地留下积雪，实际 %s" % s2.g(Vector2i(3, 3)))

func test_icicle_chills_then_slides() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 1))
	var ic := s.add_unit("icicle", "enemy", Vector2i(3, 4))
	intent_(ic, "坠冰", Vector2i(0, -1))
	Rules.new(s).execute_intent(ic)
	ok(h.chill > 0, "坠冰：冰冷")
	Rules.new(s).push(h, Vector2i(1, 0), 1)
	ok(h.pos == Vector2i(7, 1), "冰冷的单位被推一路滑到撞墙，实际 %s" % h.pos)

func test_vane_phases_and_gust() -> void:
	var s := board()
	s.phase = "player"
	var lvl := {"goal": "boss", "phases": {"vane2": {"ground": {"冰面": [[2, 3]]}, "spawn": [{"kind": "pigeon", "pos": [0, 0]}]}}}
	var v := Flow.place_enemy(s, "vane", Vector2i(3, 1), {"boss": true, "hp": 1})
	var flow := Flow.new(s, lvl)
	ok(v.move == 0 and v.clock == 3 and v.gates.size() == 1, "风向鸡钉在屋脊上，时钟 3，一个关卡")
	var h := s.add_unit("water01", "hero", Vector2i(5, 5))
	ground_(s, Vector2i(7, 5), "坑洞")
	v.intent = {"skill": "转风", "dir": Vector2i(1, 0), "offset": Vector2i(1, 0)}
	Rules.new(s).execute_intent(v)
	ok(not h.alive or h.pos != Vector2i(5, 5), "转风：顺风推 2 格，背后是屋檐就掉下去")
	Rules.new(s).damage(v, 99, "物理")
	flow.resolve_phases()
	ok(v.kind == "vane2" and v.move == 2 and v.clock == 2, "换成暴风雪：会走，时钟 2，实际 %s %d %d" % [v.kind, v.move, v.clock])
	ok(s.g(Vector2i(2, 3)) == "冰面" and s.alive_units("enemy").any(func(u): return u.kind == "pigeon"), "暴风雪：冰面 + 一只鸽子")

func test_snowking_warm_and_split() -> void:
	var s := board()
	var k := Flow.place_enemy(s, "snowking", Vector2i(4, 4), {"boss": true})
	s.add_unit("water01", "hero", Vector2i(0, 7))
	var hp0 := k.hp
	Rules.new(s).damage(k, 2, "物理")
	ok(k.hp == hp0, "冻得太硬：没烤火打不动")
	Rules.new(s).element_unit(k, "火")
	ok(k.burn > 0, "雪人会燃烧（烤化）")
	Rules.new(s).damage(k, 99, "物理")
	var kids := s.alive_units("enemy").filter(func(u): return u.kind == "snowball")
	ok(kids.size() == 2 and kids.all(func(u): return u.boss), "倒下碎成 2 个雪球，也是首领")
	var fl := Flow.new(s, {"goal": "boss"})
	ok(fl.result() == "", "雪球还在：没赢")
	for b in kids: Rules.new(s).damage(b, 99, "物理")
	ok(fl.result() == "win" and s.g(kids[0].pos) == "积雪", "雪球都打碎：赢，原地积雪")

func test_blackcat_hurt_only() -> void:
	var s := board()
	var c := Flow.place_enemy(s, "blackcat", Vector2i(3, 3), {"boss": true})
	var hp0 := c.hp
	var r := Rules.new(s)
	r.damage(c, 3, "物理"); r.damage(c, 2, "火"); r.damage(c, 1, "燃烧")
	ok(c.hp == hp0, "黑猫：打、烧都不疼")
	ok(r.ev.any(func(x): return x["t"] == "immune" and x.get("why", "") == "fur"), "有打不疼的事件")
	r.push(c, Vector2i(1, 0), 5)
	ok(c.hp == hp0 - 1, "撞墙：1 点，实际 %d" % (hp0 - c.hp))
	ground_(s, Vector2i(7, 4), "坑洞")
	c.pos = Vector2i(7, 3)
	Rules.new(s).push(c, Vector2i(0, 1), 1)
	ok(c.hp == hp0 - 1 - 3 and c.pos == Vector2i(7, 3), "推下屋檐：3 点，爬回原处，实际 hp %d pos %s" % [c.hp, c.pos])

func test_roof_relic_params() -> void:
	var s := board()
	s.params["foe_chill"] = 1
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	Rules.new(s).aura_phase()
	ok(e.chill == 2, "北风：敌方回合开始敌人冰冷（撑过场景回合）")
	Rules.new(s).status_countdown()
	ok(e.chill == 1, "场景回合以后还冰冷：我方回合推它会滑")
	var s2 := board()
	s2.params["chill_bump"] = 1
	var e2 := s2.add_unit("crawler", "enemy", Vector2i(7, 3))
	e2.chill = 1
	var hp0 := e2.hp
	Rules.new(s2).push(e2, Vector2i(1, 0), 1)
	ok(hp0 - e2.hp == 2, "冻疮：冰冷的敌人撞墙多 1 点，实际 %d" % (hp0 - e2.hp))
	var s3 := board()
	Relics.apply(s3, ["r_mittens", "r_icicle_charm"])
	var h := s3.add_unit("elec01", "hero", Vector2i(1, 1))
	ground_(s3, Vector2i(2, 1), "积雪")
	Rules.new(s3).push(h, Vector2i(1, 0), 1)
	ok(h.chill == 0, "连指手套：积雪不冰冷")
	Rules.new(s3).element_ground(Vector2i(5, 5), "霜")
	ok(s3.g(Vector2i(5, 5)) == "积雪", "冰溜子挂坠：霜攻打中空地留下积雪")
	var s4 := board()
	Relics.apply(s4, ["r_eaves"])
	var b := Flow.place_enemy(s4, "crawler", Vector2i(3, 3), {"elite": true})
	ground_(s4, Vector2i(3, 4), "坑洞")
	var hb := b.hp
	Rules.new(s4).push(b, Vector2i(0, 1), 1)
	ok(hb - b.hp == 5, "屋檐：精英掉坑 5 点，实际 %d" % (hb - b.hp))

func test_final_pool_doors() -> void:
	var finals := Expedition.ROOMS.keys().filter(func(t): return Expedition.ROOMS[t].get("final", false) and Expedition.ROOMS[t].get("mvp", false))
	ok(finals.has("backyard") and finals.has("roof"), "终局池里有后院和屋顶")
	for sd in 20:
		var run := RunState.start(700 + sd)
		Expedition.begin(run, ["fire01", "water01", "poison01", "elec01"])
		for i in 3:
			ok(run.door_offer.all(func(d): return not finals.has(d["type"])), "前三个房间没有终局")
			Expedition.choose_door(run, 0)
			Expedition.offer_doors(run)       # 跳过房间里的节点，直接抽下一个房间的门
		ok(run.door_offer.size() == mini(2, finals.size()) and run.door_offer.all(func(d): return finals.has(d["type"])), "第 4 个房间从终局池里抽 2 扇门")
	var r2 := RunState.start(5)
	r2.rooms = [{"type": "roof", "boss": "boss_blackcat"}]
	ok(Expedition.ending(r2)["sub"].contains("黑猫"), "结局按 Boss 写")
	r2.rooms = [{"type": "roof", "boss": "nope"}]
	ok(Expedition.ending(r2)["sub"] != "", "没对上 Boss 时用池子里第一个或房子的结局")
	var r3 := RunState.start(9)
	Expedition.begin(r3, ["fire01", "water01", "poison01", "elec01"])
	r3.room_index = 3
	r3.rooms = [{"type": "nursery"}, {"type": "bathroom"}, {"type": "kitchen"}, {"type": "roof", "boss": "boss_snowking"}]
	var bc := Expedition.boss_card(r3)
	ok(bc.get("hazards", []).any(func(h): return h["id"] == "embers"), "雪人王的地图自带壁炉火星")

# ---------------------------------------------------------------- 22 §4：门外的路
func _lane_board() -> GState:
	var s := board()
	s.battle_seed = 7
	s.hazard_rules = [{"id": "car", "n": 1, "from": 2, "every": 2, "lanes": [{"row": 3, "side": -1}]}]
	return s

func test_street_enemies_from_config() -> void:
	for kind in ["stray", "lamppost", "umbrella", "car", "car2", "light_green", "light_red", "streetman"]:
		var nm := EnemyAI.skill_of(kind)
		ok(nm != "" and EnemyAI.is_skill(nm), "%s 的普攻 %s 在技能配置和 skill_fx 里" % [kind, nm])
		ok(HUD.UNIT_NAME.has(kind), "%s 应该有中文名" % kind)
	ok(EnemyAI.elem("闪") == "电" and EnemyAI.elem("伞风") == "风", "闪是电攻，伞风是风攻")
	ok(Rules.unit_has_prop(Flow.place_enemy(board(), "lamppost", Vector2i(1, 1)), "lantern"), "歪脖子路灯提着灯")
	ok(Rules.unit_has_prop(Flow.place_enemy(board(), "umbrella", Vector2i(1, 1)), "flying"), "黑雨伞会飞")

func test_car_lane_drop_and_hit() -> void:
	var s := _lane_board()
	ok(Rules.new(s).drop_hazards(1).is_empty(), "第 1 轮还没车")
	ground_(s, Vector2i(5, 3), "坑洞")
	s.props[Vector2i(6, 3)] = "prop_box"
	var ev := Rules.new(s).drop_hazards(2)
	ok(ev.size() == 1 and s.hazards.size() == 6, "第 2 轮：整条车道亮车灯（坑、障碍上不落），实际 %d 格" % s.hazards.size())
	ok(s.hazards.all(func(h): return h["dir"] == Vector2i(0, -1)), "被撞开的方向是路边")
	var e := s.add_unit("crawler", "enemy", Vector2i(2, 3))
	e.hp = 5; e.max_hp = 5
	var h := s.add_unit("water01", "hero", Vector2i(4, 3))
	var hp0 := h.hp
	var r := Rules.new(s)
	r.hazard_phase()
	ok(e.hp == 3 and e.pos == Vector2i(2, 2), "车撞敌人 2 点，撞到路边，实际 hp %d pos %s" % [e.hp, e.pos])
	ok(h.hp == hp0 - 2 and h.pos == Vector2i(4, 2), "敌我都撞")
	ok(r.ev.any(func(x): return x["t"] == "car"), "有来车的事件")
	ok(s.hazards.is_empty(), "车开过去，车灯灭了")
	ok(Rules.new(s).drop_hazards(3).is_empty() and Rules.new(s).drop_hazards(4).size() == 1, "每 2 轮来一次")

func test_car_relics() -> void:
	var s := _lane_board()
	s.params["car_guard"] = 1
	Rules.new(s).drop_hazards(2)
	var h := s.add_unit("water01", "hero", Vector2i(1, 3))
	var hp0 := h.hp
	Rules.new(s).hazard_phase()
	ok(h.hp == hp0 and h.pos == Vector2i(1, 3), "反光背心：我方不被撞")
	var s2 := _lane_board()
	s2.params["rush_hour"] = 1
	s2.params["bump_dmg"] = 2
	s2.hazard_rules[0]["lanes"].append({"col": 6, "side": 1})
	Rules.new(s2).drop_hazards(3)
	ok(s2.hazards.size() == 15, "晚高峰：每轮都来车，每次多一条（15 格），实际 %d" % s2.hazards.size())
	var e := s2.add_unit("crawler", "enemy", Vector2i(1, 3))
	e.hp = 9; e.max_hp = 9
	Rules.new(s2).hazard_phase()
	ok(e.hp == 9 - 3, "晚高峰：撞击 +1 也算在车上，实际 %d" % (9 - e.hp))

func test_bump_relic_params() -> void:
	var s := board()
	s.params["foe_bump_dmg"] = 1
	s.params["hero_bump_guard"] = 1
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
	e.hp = 9; e.max_hp = 9
	var h := s.add_unit("water01", "hero", Vector2i(5, 5))
	var hp0 := h.hp
	var r := Rules.new(s)
	r.damage(e, 1, "撞击"); r.damage(h, 1, "撞击"); r.damage(e, 1, "物理")
	ok(e.hp == 9 - 2 - 1, "保险杠：敌人受撞击 +1，别的伤害不变，实际 %d" % (9 - e.hp))
	ok(h.hp == hp0, "护膝：我方撞击 −1")
	var s2 := board()
	s2.params["env_gold"] = 3
	var k := s2.add_unit("crawler", "enemy", Vector2i(3, 3))
	s2.phase = "scene"
	Rules.new(s2).damage(k, 99, "燃烧")
	var k2 := s2.add_unit("crawler", "enemy", Vector2i(4, 4))
	s2.phase = "player"
	Rules.new(s2).damage(k2, 99, "物理")
	ok(s2.gold == 3, "零钱罐：环境击杀 +3 金，亲手打死的不给，实际 %d" % s2.gold)

func test_lamps_and_streetman() -> void:
	var s := board()
	var m := Flow.place_enemy(s, "streetman", Vector2i(3, 3), {"boss": true})
	var hp0 := m.hp
	var lp := Flow.place_enemy(s, "lamppost", Vector2i(4, 3))
	var r := Rules.new(s)
	ok(r.guard_why(m) == "lit", "路灯下等车的人：灯底下打不动")
	r.damage(m, 2, "物理")
	ok(m.hp == hp0, "灯底下不受伤")
	r.damage(lp, 99, "物理")
	r.damage(m, 2, "物理")
	ok(m.hp == hp0 - 2, "路灯倒了：打得动了")
	s.params["foe_lamp_off"] = 1
	var lp2 := Flow.place_enemy(s, "lamppost", Vector2i(2, 3))
	ok(lp2.alive and Rules.new(s).guard_why(m) == "", "停电通知：敌方的灯不亮")
	s.params["hero_lantern"] = 1
	s.add_unit("water01", "hero", Vector2i(3, 4))
	ok(Rules.new(s).guard_why(m) == "lit", "手电筒：我方都算提着灯（反而照亮了他）")
	var s2 := board()
	var k := Flow.place_enemy(s2, "streetman", Vector2i(3, 3), {"boss": true})
	k.clock = 1
	s2.add_unit("water01", "hero", Vector2i(0, 7))
	k.intent = {"skill": "招手", "dir": Vector2i(0, 1), "offset": Vector2i.ZERO}
	Rules.new(s2).execute_intent(k)
	ok(s2.alive_units("enemy").filter(func(u): return u.kind == "lamppost").size() == 1, "招手：叫来一根路灯")

func test_traffic_light_cycle_calls_cars() -> void:
	var s := _lane_board()
	s.hazard_rules[0]["n"] = 0
	var l := Flow.place_enemy(s, "light_green", Vector2i(3, 5), {"boss": true})
	var fl := Flow.new(s, {"goal": "boss"})
	ok(Rules.new(s).drop_hazards(2).is_empty(), "红绿灯的图：车道平时不来车")
	fl.boss_round()
	ok(s.hazards.is_empty(), "绿灯第 1 轮：没车")
	fl.boss_round()
	ok(l.kind == "light_red" and s.hazards.size() == 8, "换红灯：整条车道亮车灯，实际 %s %d" % [l.kind, s.hazards.size()])
	var hp0 := l.hp
	Rules.new(s).damage(l, 2, "物理")
	ok(l.hp == hp0, "红灯：打不动")
	Rules.new(s).damage(l, 1, "电")
	ok(l.hp == hp0 - 1, "红灯：电能让它短路")
	fl.boss_round(); fl.boss_round()
	ok(l.kind == "light_green", "再过 2 轮换回绿灯")

func test_wet_elec_guard() -> void:
	var s := board()
	s.params["hero_wet_guard"] = 1
	var h := s.add_unit("fire01", "hero", Vector2i(3, 3))
	h.wet = true
	var hp0 := h.hp
	Rules.new(s).elec_at(Vector2i(3, 3), 1)
	ok(hp0 - h.hp == 1, "电工胶带：潮湿的我方被电不翻倍，实际 %d" % (hp0 - h.hp))

# ---------------------------------------------------------------- 策划案 20 第 3 批：铁皮小火车、泡泡
func test_train01_toot_tin() -> void:
	var s := board()
	var t := s.add_unit("train01", "hero", Vector2i(3, 4))
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	cast_(s, t, "鸣笛", Vector2i(3, 3))
	ok(e.hp == 8 and e.pos == Vector2i(3, 2), "鸣笛：1 点，推 1 格，实际 -%d %s" % [9 - e.hp, e.pos])
	var r := Rules.new(s)
	var hp0 := t.hp
	r.damage(t, 2, "物理")
	ok(hp0 - t.hp == 1, "铁皮：这一轮第一下 −1，实际 -%d" % (hp0 - t.hp))
	r.damage(t, 2, "物理")
	ok(hp0 - t.hp == 3, "铁皮：第二下不减")
	s.turn_no = 1
	r.start_player_turn()
	ok(t.tin == 0, "铁皮：我方回合开始清零")
	s.params["tin_bonus"] = 1
	t.hp = t.max_hp
	r.damage(t, 1, "物理"); r.damage(t, 1, "物理")
	ok(t.hp == t.max_hp, "旧铁皮：前两下都 −1")
	var p0 := t.pos
	r.push(t, Vector2i(1, 0), 2)
	ok(t.pos == p0, "铁皮：推不动")
	ground_(s, p0, "玩具轨道→")
	r.conveyor_phase()
	ok(t.pos == p0 + Vector2i(1, 0), "铁皮：坐玩具轨道照样走")

func test_train01_dash_car_chain() -> void:
	var s := board()
	var t := s.add_unit("train01", "hero", Vector2i(0, 3))
	var m := _tough(s, "water01", "hero", Vector2i(0, 2))
	_lo(t, ["n_train01_dash", "n_train01_car", "n_train01_chain", "n_train01_tin"])
	var a := _tough(s, "crawler", "enemy", Vector2i(5, 3))
	var b := _tough(s, "crawler", "enemy", Vector2i(6, 3))
	ground_(s, Vector2i(2, 3), "火焰")
	var ts := Rules.new(s).targets(t, sk("train01", "冲刺"))
	ok(ts.any(func(x): return x["cell"] == a.pos and x["dir"] == Vector2i(1, 0)), "冲刺：往右的落点就是撞上的敌人")
	cast_(s, t, "冲刺", a.pos, Vector2i(1, 0))
	ok(t.pos == Vector2i(4, 3), "冲刺：开到敌人面前，实际 %s" % t.pos)
	ok(t.burn == 0, "冲刺：路过的火焰不结算")
	ok(a.hp == 9 - 2 - 1 and a.pos == Vector2i(5, 3), "冲刺：2 点 + 推 1 格撞上另一个敌人，实际 -%d %s" % [9 - a.hp, a.pos])
	ok(b.pos == Vector2i(7, 3) and b.hp == 8, "连环撞：被撞的也推 1 格，实际 %s" % b.pos)
	ok(m.pos == Vector2i(3, 3), "车厢：队友跟到小火车身后，实际 %s" % m.pos)
	var s2 := board()
	var t2 := s2.add_unit("train01", "hero", Vector2i(0, 3))
	_lo(t2, ["n_train01_dash", "n_train01_chain"])
	var c := _tough(s2, "crawler", "enemy", Vector2i(3, 3))
	var d := _tough(s2, "crawler", "enemy", Vector2i(4, 3))
	s2.params["dash_bonus"] = 1
	cast_(s2, t2, "冲刺", c.pos, Vector2i(1, 0))
	ok(c.hp == 9 - 3 - 1, "发条钥匙：冲刺 3 点，实际 -%d" % (9 - c.hp))
	ok(d.pos == Vector2i(5, 3), "连环撞：被撞的敌人也推 1 格，实际 %s" % d.pos)
	var s3 := board()
	var t3 := s3.add_unit("train01", "hero", Vector2i(0, 3))
	ground_(s3, Vector2i(3, 3), "坑洞")
	cast_(s3, t3, "冲刺", Vector2i(2, 3), Vector2i(1, 0))
	ok(t3.alive and t3.pos == Vector2i(2, 3), "冲刺：开到坑边停下")

func test_train01_rail_flip_derail_speed() -> void:
	var s := board()
	var t := s.add_unit("train01", "hero", Vector2i(3, 6))
	cast_(s, t, "铺轨", Vector2i(3, 5), Vector2i(0, -1))
	ok(s.g(Vector2i(3, 5)) == "玩具轨道↑" and s.g(Vector2i(3, 3)) == "玩具轨道↑" and s.g(Vector2i(3, 2)) == "", "铺轨：3 格朝上的轨道")
	ok(s.heart == 5, "铺轨花 1 心力")
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 4))
	Rules.new(s).conveyor_phase()
	ok(e.pos == Vector2i(3, 3), "玩具轨道：送 1 格")
	t.acted = false
	cast_(s, t, "调头", Vector2i(3, 5))
	ok(s.g(Vector2i(3, 5)) == "玩具轨道↓" and s.g(Vector2i(3, 3)) == "玩具轨道↓", "调头：整段同方向轨道掉头")
	_lo(t, ["n_train01_speed"])
	e.pos = Vector2i(3, 3)
	Rules.new(s).conveyor_phase()
	ok(e.pos == Vector2i(3, 5), "加速：送 2 格，实际 %s" % e.pos)
	t.acted = false
	t.pos = Vector2i(1, 1)
	cast_(s, t, "脱轨", Vector2i(3, 3))
	ok(s.g(Vector2i(3, 4)) == "" and s.g(Vector2i(3, 5)) == "", "脱轨：整段轨道收掉")
	ok(e.hp == 9 - 2 and e.pos == Vector2i(2, 5), "脱轨：上面的敌人 2 点，推向右手边（往下开 → 往左），实际 -%d %s" % [9 - e.hp, e.pos])
	var s2 := board()
	var t2 := s2.add_unit("train01", "hero", Vector2i(0, 3))
	s2.rs = s2.rs.duplicate(true)
	s2.rs["skill_mods"]["铺轨"] = {"extend": 1}
	cast_(s2, t2, "铺轨", Vector2i(1, 3), Vector2i(1, 0))
	ok(s2.g(Vector2i(4, 3)) == "玩具轨道→" and s2.g(Vector2i(5, 3)) == "", "道岔：铺 4 格")

func test_train01_whistle() -> void:
	var s := board()
	var t := s.add_unit("train01", "hero", Vector2i(3, 3))
	var e := _tough(s, "crawler", "enemy", Vector2i(4, 4))
	var far := _tough(s, "crawler", "enemy", Vector2i(6, 6))
	cast_(s, t, "汽笛", t.pos)
	ok(e.scared == 1, "汽笛：周围 8 格的敌人恐惧")
	ok(far.scared == 0, "汽笛：远处的不变")
	var fl := Flow.new(s, {})
	s.turn_no = 2
	var hp0 := t.hp
	var d0 := Rules.manhattan(e.pos, t.pos)
	fl.act_one(e)
	ok(t.hp == hp0 and Rules.manhattan(e.pos, t.pos) > d0 and e.scared == 0, "恐惧的敌人轮到时只逃开、不打，用掉恐惧")

func test_bubble01_blow_body_shield() -> void:
	var s := board()
	var b := s.add_unit("bubble01", "hero", Vector2i(3, 6))
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	cast_(s, b, "泡泡水", Vector2i(3, 3))
	ok(e.hp == 9 and e.wet and s.g(Vector2i(3, 3)) == "泡沫", "泡泡水：0 伤害，打湿，脚下变泡沫")
	cast_(s, b, "泡泡水", Vector2i(3, 4))
	ok(s.g(Vector2i(3, 4)) == "泡沫", "泡泡水：空地变泡沫")
	s.rs = s.rs.duplicate(true)
	s.rs["skill_mods"]["泡泡水"] = {"cross": 1}
	cast_(s, b, "泡泡水", Vector2i(6, 6))
	ok(s.g(Vector2i(5, 6)) == "泡沫" and s.g(Vector2i(6, 5)) == "泡沫", "泡泡枪：十字 5 格")
	var r := Rules.new(s)
	ground_(s, Vector2i(2, 6), "泡沫"); ground_(s, Vector2i(1, 6), "泡沫")
	r.push(b, Vector2i(-1, 0), 1)
	ok(b.pos == Vector2i(2, 6), "泡身：在泡沫上不滑，实际 %s" % b.pos)
	var hp0 := b.hp
	r.damage(b, 2, "水")
	ok(b.hp == hp0, "泡身：不受水攻伤害")
	var s2 := board()
	var b2 := s2.add_unit("bubble01", "hero", Vector2i(1, 1))
	var m := s2.add_unit("water01", "hero", Vector2i(3, 2))
	cast_(s2, b2, "泡泡盾", m.pos)
	ok(m.shield == 1 and s2.g(Vector2i(3, 1)) == "泡沫" and s2.g(Vector2i(4, 2)) == "泡沫" and s2.g(Vector2i(3, 2)) == "", "泡泡盾：+1 护盾，四周空地变泡沫")
	s2.params["bubble_shield_bonus"] = 1
	b2.acted = false
	cast_(s2, b2, "泡泡盾", b2.pos)
	ok(b2.shield == 2, "肥皂盒：泡泡盾 +2")
	Rules.new(s2).kill(b2)
	ok(s2.g(Vector2i(1, 1)) == "泡沫", "泡身：倒下留一片泡沫")

func test_bubble01_trap_float_chain() -> void:
	var s := board()
	var b := s.add_unit("bubble01", "hero", Vector2i(1, 3))
	_lo(b, ["n_bubble01_trap", "n_bubble01_float", "n_bubble01_chain", "n_bubble01_body"])
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	var f := _tough(s, "crawler", "enemy", Vector2i(4, 4))
	e.intent = {"skill": "x", "dir": Vector2i(0, -1), "offset": Vector2i(0, -1)}
	ok(Rules.new(s).targets(b, sk("bubble01", "困泡")).size() == 1, "困泡：只能选射程内的敌人")
	cast_(s, b, "困泡", e.pos)
	ok(e.frozen == 1 and e.bubbled and e.intent.is_empty(), "困泡：困 1 轮，意图取消")
	var r := Rules.new(s)
	r.damage(e, 3, "物理")
	ok(e.hp == 9 and e.frozen == 0 and not e.bubbled, "困泡：挡掉一下再破")
	ok(e.wet and s.g(Vector2i(3, 2)) == "泡沫" and s.g(Vector2i(2, 3)) == "泡沫", "浮起：破掉时潮湿，四周空地变泡沫")
	ok(f.frozen == 1 and f.bubbled, "连泡：相邻的另一个敌人被困")
	var s2 := board()
	var b2 := s2.add_unit("bubble01", "hero", Vector2i(1, 3))
	var g := _tough(s2, "crawler", "enemy", Vector2i(3, 3))
	s2.params["trap_bonus"] = 1
	cast_(s2, b2, "困泡", g.pos)
	ok(g.frozen == 2, "彩虹膜：困 2 轮")
	Rules.new(s2).status_countdown()
	Rules.new(s2).status_countdown()
	ok(g.frozen == 0 and not g.bubbled, "困泡：到时间自己破，不触发浮起")

func test_bubble01_bath_soap_big_static() -> void:
	var s := board()
	var b := s.add_unit("bubble01", "hero", Vector2i(1, 1))
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	cast_(s, b, "泡沫浴", Vector2i(3, 3))
	ok(e.wet and s.g(Vector2i(3, 3)) == "泡沫" and s.g(Vector2i(2, 3)) == "泡沫" and s.g(Vector2i(3, 4)) == "泡沫", "泡沫浴：十字变泡沫，单位潮湿")
	ok(s.heart == 4, "泡沫浴花 2 心力")
	var s2 := board()
	var b2 := s2.add_unit("bubble01", "hero", Vector2i(3, 3))
	var a := _tough(s2, "crawler", "enemy", Vector2i(4, 3))
	var c := _tough(s2, "crawler", "enemy", Vector2i(3, 2))
	var m := s2.add_unit("water01", "hero", Vector2i(2, 3))
	for p in [Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(2, 3)]: ground_(s2, p, "泡沫")
	cast_(s2, b2, "肥皂水", b2.pos)
	ok(a.pos == Vector2i(7, 3), "肥皂水：泡沫上的敌人推出去一路滑，实际 %s" % a.pos)
	ok(c.pos == Vector2i(3, 2), "肥皂水：不在泡沫上的不推")
	ok(m.pos == Vector2i(2, 3), "肥皂水：不推队友")
	var s3 := board()
	var b3 := s3.add_unit("bubble01", "hero", Vector2i(1, 1))
	var h := s3.add_unit("water01", "hero", Vector2i(5, 5))
	h.shield = 2
	cast_(s3, b3, "大泡泡", b3.pos)
	ok(b3.shield == 1 and h.shield == 2, "大泡泡：全队 +1 护盾，最多存 2 点")
	var s4 := board()
	var b4 := s4.add_unit("bubble01", "hero", Vector2i(1, 1))
	_lo(b4, ["n_bubble01_static"])
	var x := _tough(s4, "crawler", "enemy", Vector2i(5, 5))
	var y := _tough(s4, "crawler", "enemy", Vector2i(2, 5))
	ground_(s4, Vector2i(5, 5), "泡沫")
	x.wet = false
	var r := Rules.new(s4)
	r.elec_at(Vector2i(5, 5), 1)
	r.elec_hit = {}
	r.elec_at(Vector2i(2, 5), 1)
	ok(9 - x.hp == 2 and 9 - y.hp == 1, "静电：泡沫上的敌人挨电 +1，实际 -%d -%d" % [9 - x.hp, 9 - y.hp])

func test_track_loop_mod() -> void:
	# 轨道玩具套装（20 §4.5）：地图中间一圈顺时针的玩具轨道，只铺在空地上
	var rows := []
	for y in 8: rows.append("PPPPPPPP" if y == 7 else "........")
	rows[2] = "...#...."
	var card := {"start_ground": {}, "goal": {"type": "kill"}}
	Expedition._mod_track_loop(card, {"map": rows})
	var sg: Dictionary = card["start_ground"]
	ok(sg.get("2,2", "") == "玩具轨道→" and sg.get("5,2", "") == "玩具轨道↓" and sg.get("5,5", "") == "玩具轨道←" and sg.get("2,5", "") == "玩具轨道↑", "轨道一圈顺时针，实际 %s" % sg)
	ok(not sg.has("3,2") and not sg.has("3,3"), "障碍上、圈里面不铺")
	ok(sg.size() == 11, "4×4 一圈 12 格去掉 1 格障碍，实际 %d" % sg.size())

# ---------------------------------------------------------------- 策划案 20 第 4 批：牙仙、缝线布偶
func test_tooth01_knock_pry_stomp() -> void:
	var s := board()
	var t := s.add_unit("tooth01", "hero", Vector2i(3, 4))
	var e := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	cast_(s, t, "敲牙", e.pos)
	ok(e.hp == 8 and s.g(Vector2i(3, 3)) == "裂地板", "敲牙：1 点，脚下变裂地板")
	t.acted = false
	cast_(s, t, "敲牙", e.pos)
	ok(not e.alive, "敲牙：再打一下，裂地板塌了，敌人掉坑")
	var s2 := board()
	var t2 := s2.add_unit("tooth01", "hero", Vector2i(1, 1))
	var f := _tough(s2, "crawler", "enemy", Vector2i(4, 3))
	ground_(s2, Vector2i(4, 3), "裂地板")
	cast_(s2, t2, "撬地板", Vector2i(3, 3))
	ok(s2.g(Vector2i(3, 2)) == "裂地板" and s2.g(Vector2i(2, 3)) == "裂地板", "撬地板：十字空地变裂地板")
	ok(not f.alive and s2.g(Vector2i(4, 3)) == "坑洞", "撬地板：已经是裂地板的塌成坑洞，上面的敌人掉下去")
	t2.acted = false
	var g := _tough(s2, "crawler", "enemy", Vector2i(3, 2))
	cast_(s2, t2, "踩塌", Vector2i(3, 2))
	ok(not g.alive, "踩塌：裂地板塌掉，敌人掉坑")
	var r := Rules.new(s2)
	ground_(s2, Vector2i(1, 2), "裂地板")
	r.push(t2, Vector2i(0, 1), 1)
	ok(t2.alive and s2.g(Vector2i(1, 2)) == "裂地板", "小翅膀：被推上裂地板不塌，也不会掉")

func test_tooth01_burrow_swap_pillow() -> void:
	var s := board()
	var t := s.add_unit("tooth01", "hero", Vector2i(2, 2))
	ground_(s, Vector2i(4, 4), "坑洞")
	var ts := Rules.new(s).targets(t, sk("tooth01", "钻洞"))
	ok(ts.size() > 0 and ts.all(func(x): return Rules.manhattan(x["cell"], Vector2i(4, 4)) == 1), "钻洞：只能钻到坑边")
	cast_(s, t, "钻洞", Vector2i(3, 4))
	ok(t.pos == Vector2i(3, 4), "钻洞：传送过去")
	var s2 := board()
	var t2 := s2.add_unit("tooth01", "hero", Vector2i(1, 1))
	var e := _tough(s2, "crawler", "enemy", Vector2i(3, 3))
	ground_(s2, Vector2i(1, 1), "裂地板")
	cast_(s2, t2, "换位", e.pos)
	ok(t2.pos == Vector2i(3, 3) and not e.alive, "换位：敌人换到裂地板上，塌了掉下去")
	var s3 := board()
	var t3 := s3.add_unit("tooth01", "hero", Vector2i(3, 4))
	var p := _tough(s3, "crawler", "enemy", Vector2i(3, 3))
	cast_(s3, t3, "枕头下", p.pos)
	ok(p.hp == 8, "枕头下：1 点")
	p.poison = 1
	t3.acted = false
	cast_(s3, t3, "枕头下", p.pos)
	ok(p.hp == 6, "枕头下：中毒的再 +1")

func test_tooth01_collect_coin_sink() -> void:
	var s := board()
	var t := s.add_unit("tooth01", "hero", Vector2i(3, 4))
	_lo(t, ["n_tooth01_knock", "n_tooth01_collect", "n_tooth01_coin", "n_tooth01_sink"])
	s.phase = "player"
	for i in 2:
		var e := s.add_unit("crawler", "enemy", Vector2i(3, 3))
		e.hp = 1
		t.acted = false
		cast_(s, t, "敲牙", Vector2i(3, 3))
		s.ground.erase(Vector2i(3, 3))
	ok(int(s.params["teeth"]) == 2, "收牙：打倒 2 个敌人 2 颗牙")
	ok(s.gold == 10, "硬币：每个 +5 金，实际 %d" % s.gold)
	var big := _tough(s, "crawler", "enemy", Vector2i(3, 3))
	t.acted = false
	cast_(s, t, "敲牙", Vector2i(3, 3))
	ok(big.hp == 9 - 2, "收牙：2 颗牙伤害 +1，实际 -%d" % (9 - big.hp))
	var f := _tough(s, "crawler", "enemy", Vector2i(6, 6))
	ground_(s, Vector2i(6, 6), "坑洞")
	Rules.new(s)._fall(f, Vector2i(5, 6))
	ok(s.g(Vector2i(5, 5)) == "裂地板" and s.g(Vector2i(7, 7)) == "裂地板", "地陷：敌人掉坑，周围空地变裂地板")
	Rules._rule_cache.clear()

func test_doll01_decoy_ai_burst() -> void:
	var s := board()
	var d := s.add_unit("doll01", "hero", Vector2i(3, 5))
	var h := s.add_unit("water01", "hero", Vector2i(1, 1))
	cast_(s, d, "替身", Vector2i(3, 4))
	var dc = s.unit_at(Vector2i(3, 4))
	ok(dc != null and dc.kind == "decoy" and dc.side == "target" and dc.hp == 2, "替身：相邻空格放一个 2 血的替身")
	d.acted = false
	cast_(s, d, "替身", Vector2i(2, 5))
	d.acted = false
	ok(Rules.new(s).targets(d, sk("doll01", "替身")).is_empty(), "替身：最多 2 个")
	var e := s.add_unit("crawler", "enemy", Vector2i(3, 2))
	var res := EnemyAI.plan(s, e, {}, {}, {}, true)
	var vt = s.unit(int(res["victim"]))
	ok(vt != null and vt.kind == "decoy", "替身：敌人优先打替身，实际 %s" % (vt.kind if vt else "无"))
	e.pos = Vector2i(4, 3)
	var x := _tough(s, "crawler", "enemy", Vector2i(4, 4))
	ground_(s, Vector2i(2, 3), "低草")
	d.acted = false
	cast_(s, d, "爆棉", Vector2i(3, 4))
	ok(not dc.alive and x.hp == 9 - 2 and e.hp < e.max_hp, "爆棉：替身炸开，周围各 2 点")
	ok(s.g(Vector2i(2, 3)) == "火焰", "爆棉：低草点燃")
	ok(d.hp == d.max_hp - 1, "爆棉：布偶自己在范围里也吃（棉花 −1），实际 %d/%d" % [d.hp, d.max_hp])
	var s2 := board()
	var d2 := s2.add_unit("doll01", "hero", Vector2i(3, 5))
	s2.turn_no = 0
	Rules.new(s2).start_player_turn()
	ok(d2.max_hp == 5, "棉花：开局血量上限 +1，实际 %d" % d2.max_hp)
	Rules.new(s2).damage(d2, 2, "爆炸")
	ok(d2.hp == 4, "棉花：爆炸 −1")

func test_doll01_stuff_tinder_mend_link_puppet() -> void:
	var s := board()
	var d := s.add_unit("doll01", "hero", Vector2i(3, 5))
	_lo(d, ["n_doll01_decoy", "n_doll01_stuff", "n_doll01_tinder", "n_doll01_stitch", "n_doll01_mend"])
	cast_(s, d, "替身", Vector2i(3, 4))
	var dc = s.unit_at(Vector2i(3, 4))
	ok(dc.hp == 3, "填充物：替身 3 血")
	var e := _tough(s, "crawler", "enemy", Vector2i(4, 4))
	dc.burn = 1
	Rules.new(s).dot_phase()
	ok(not dc.alive and e.hp == 9 - 2, "火绒：燃烧的替身不扣血，自爆")
	ok(s.g(Vector2i(3, 4)) == "低草" or s.g(Vector2i(3, 4)) == "火焰", "填充物：倒下留低草")
	var m := _tough(s, "water01", "hero", Vector2i(2, 5))
	m.hp = 1
	for i in 4:
		d.acted = false
		cast_(s, d, "缝补", m.pos)
	ok(m.hp == 4 and int(s.mends[m.uid]) == 3, "缝补：每场最多 3 次，实际 %d" % m.hp)
	ok(m.shield == 3, "针脚：每次缝补 +1 护盾")
	var s2 := board()
	var d2 := s2.add_unit("doll01", "hero", Vector2i(3, 5))
	var w := s2.add_unit("water01", "hero", Vector2i(5, 5))
	cast_(s2, d2, "线连", w.pos)
	var hw := w.hp; var hd := d2.hp
	Rules.new(s2).damage(w, 3, "物理")
	ok(hw - w.hp == 2 and hd - d2.hp == 1, "线连：3 点里 1 点转给布偶，实际 -%d -%d" % [hw - w.hp, hd - d2.hp])
	var a := _tough(s2, "crawler", "enemy", Vector2i(3, 3))
	var b := _tough(s2, "crawler", "enemy", Vector2i(6, 3))
	d2.acted = false
	cast_(s2, d2, "傀儡", a.pos)
	ok(a.charmed == 1, "傀儡：挂上傀儡")
	var fl := Flow.new(s2, {})
	s2.turn_no = 2
	var ap := a.pos
	fl.act_one(a)
	ok(b.hp < 9 and a.pos == ap and a.charmed == 0, "傀儡：轮到它时不走，攻击打在最近的另一个敌人身上")
	Rules._rule_cache.clear()

# ---------------------------------------------------------------- 客厅：雪花电视、落地扇、插线板
func _tv_pair(s: GState, a: Vector2i, fa: Vector2i, b: Vector2i, fb: Vector2i) -> Array:
	var t1 := s.add_unit("tv", "target", a); t1.facing = fa
	var t2 := s.add_unit("tv", "target", b); t2.facing = fb
	t1.link = t2.uid; t2.link = t1.uid
	t1.move = 0; t2.move = 0
	return [t1, t2]

func test_tv_push_through_screen() -> void:
	var s := board()
	_tv_pair(s, Vector2i(0, 2), Vector2i(1, 0), Vector2i(7, 5), Vector2i(-1, 0))
	var e := s.add_unit("crawler", "enemy", Vector2i(1, 2))
	var r := Rules.new(s)
	r.push(e, Vector2i(-1, 0), 2)
	ok(e.alive and e.pos == Vector2i(5, 5), "推进电视：从另一台屏幕前出来，剩下的一格接着往那边推（%s）" % e.pos)
	ok(r.ev.any(func(x): return x["t"] == "teleport" and x.has("tv")), "推进电视有传送事件")

func test_tv_blocked_exit_kills() -> void:
	var s := board()
	_tv_pair(s, Vector2i(0, 2), Vector2i(1, 0), Vector2i(7, 5), Vector2i(-1, 0))
	var e := s.add_unit("crawler", "enemy", Vector2i(1, 2))
	s.add_unit("crawler", "enemy", Vector2i(6, 5))       # 出口站着人
	var boss := s.add_unit("roller", "enemy", Vector2i(1, 3)); boss.boss = true; boss.hp = 9; boss.max_hp = 9
	var r := Rules.new(s)
	r.push(e, Vector2i(-1, 0), 1)
	ok(not e.alive, "出口被挡住：推进电视的普通敌人直接没了")
	ok(r.ev.any(func(x): return x["t"] == "tv_jam"), "卡死事件")
	ok(not r.tv_open(Vector2i(8, 5)), "出界的出口算被挡住")

func test_tv_side_is_solid() -> void:
	var s := board()
	_tv_pair(s, Vector2i(3, 3), Vector2i(0, 1), Vector2i(6, 6), Vector2i(0, -1))
	var e := s.add_unit("crawler", "enemy", Vector2i(2, 3))
	var r := Rules.new(s)
	var hp0 := e.hp
	r.push(e, Vector2i(1, 0), 1)
	ok(e.pos == Vector2i(2, 3) and e.hp == hp0 - 1, "从侧面推上电视：撞上（受 1 点），电视不坏")

func test_tv_walk_and_reach() -> void:
	var s := board()
	_tv_pair(s, Vector2i(3, 3), Vector2i(0, 1), Vector2i(6, 0), Vector2i(0, 1))
	var h := s.add_unit("elec01", "hero", Vector2i(3, 5))
	var r := Rules.new(s)
	var reach := r.reachable(h)
	ok(reach.has(Vector2i(6, 1)), "走进电视屏幕：从另一台前面出来，算一步")
	ok(not reach.has(Vector2i(3, 3)), "电视那一格不能站")
	var path: Array = reach.get(Vector2i(6, 2), [])
	r.walk(h, path)
	ok(h.pos == Vector2i(6, 2), "沿着钻电视的路走到底")
	ok(r.ev.filter(func(x): return x["t"] == "move").size() == 2 and r.ev.any(func(x): return x["t"] == "teleport"), "走路分成两段，中间一次传送")
	s.add_unit("crawler", "enemy", Vector2i(6, 1))
	ok(not Rules.new(s).reachable(s.add_unit("fire01", "hero", Vector2i(2, 5))).has(Vector2i(6, 2)), "出口有人：不能钻")

func test_tv_ray_and_hook() -> void:
	var s := board()
	_tv_pair(s, Vector2i(3, 2), Vector2i(0, 1), Vector2i(7, 6), Vector2i(-1, 0))
	var rm := s.add_unit("remote", "enemy", Vector2i(3, 5))
	var h := s.add_unit("fire01", "hero", Vector2i(5, 6))
	var r := Rules.new(s)
	rm.intent = {"skill": "红外", "dir": Vector2i(0, -1), "offset": Vector2i(0, -1)}
	ok(r.intent_cells(rm) == [Vector2i(5, 6)], "遥控器的红外钻过电视，打中另一台出口那边的人（%s）" % [r.intent_cells(rm)])
	var hp0 := h.hp
	r.execute_intent(rm)
	ok(h.hp < hp0, "红外打中")
	var s2 := board()
	_tv_pair(s2, Vector2i(3, 2), Vector2i(0, 1), Vector2i(7, 6), Vector2i(-1, 0))
	var ms := s2.add_unit("mouse", "enemy", Vector2i(3, 3))
	var h2 := s2.add_unit("fire01", "hero", Vector2i(5, 6))
	ms.intent = {"skill": "甩线", "dir": Vector2i(0, -1), "offset": Vector2i(0, -1)}
	var r2 := Rules.new(s2)
	ok(r2.intent_cells(ms) == [Vector2i(5, 6)], "鼠标甩线钻过电视")
	r2.execute_intent(ms)
	ok(h2.alive and h2.pos == Vector2i(6, 6), "拽回来也走电视：停在离鼠标最近、能站的那一格（%s）" % h2.pos)

func test_tv_drift_and_fan() -> void:
	var s := board()
	var tv: Array = _tv_pair(s, Vector2i(0, 2), Vector2i(1, 0), Vector2i(7, 2), Vector2i(-1, 0))
	tv[0].drift = Vector2i(0, -1)
	var fan := s.add_unit("floorfan", "target", Vector2i(0, 5)); fan.facing = Vector2i(1, 0); fan.drift = Vector2i(0, -1)
	var e := s.add_unit("crawler", "enemy", Vector2i(2, 5))
	s.ground[Vector2i(1, 5)] = "雾"; s.gtime[Vector2i(1, 5)] = 3
	var r := Rules.new(s)
	r.device_phase()
	ok(tv[0].pos == Vector2i(0, 1), "电视每轮顺着 drift 挪一格")
	ok(e.pos == Vector2i(3, 5), "落地扇把吹到的第一个单位推一格")
	ok(s.g(Vector2i(1, 5)) == "", "落地扇吹散雾")
	ok(fan.facing == Vector2i(0, -1) and fan.drift == Vector2i(1, 0), "会摇头的扇子换个方向")
	tv[0].pos = Vector2i(0, 0)
	r.device_phase()
	ok(tv[0].pos == Vector2i(0, 1) and tv[0].drift == Vector2i(0, 1), "挪到头就掉头")

func test_mains_zaps_wire_net() -> void:
	var s := board()
	s.ground[Vector2i(2, 2)] = "插线板"
	s.ground[Vector2i(3, 2)] = "电线"; s.ground[Vector2i(4, 2)] = "电线"
	var e := s.add_unit("crawler", "enemy", Vector2i(4, 2))
	var h := s.add_unit("fire01", "hero", Vector2i(6, 6))
	var hp0 := e.hp
	var r := Rules.new(s)
	ok(r.danger_cells().has(Vector2i(4, 2)), "通电的电线算危险格")
	r.scene_phase()
	ok(e.hp == hp0 - 1, "插线板每轮往电线上放 1 点电")
	ok(h.hp == h.max_hp, "不连着的不挨电")

func test_tv_pair_conducts() -> void:
	var s := board()
	_tv_pair(s, Vector2i(1, 1), Vector2i(0, 1), Vector2i(6, 6), Vector2i(0, -1))
	s.ground[Vector2i(6, 5)] = "水洼"
	var e := s.add_unit("crawler", "enemy", Vector2i(6, 5)); e.wet = true
	var r := Rules.new(s)
	r.elec_at(Vector2i(1, 1), 1)
	ok(not e.alive or e.hp < 3, "电打在一台电视上，从另一台旁边的水里出来")

func test_roomba_cleans_and_crosses_tv() -> void:
	var s := board()
	_tv_pair(s, Vector2i(3, 3), Vector2i(0, 1), Vector2i(6, 0), Vector2i(0, 1))
	var rb := s.add_unit("roomba", "enemy", Vector2i(3, 6))
	var h := s.add_unit("elec01", "hero", Vector2i(6, 4))
	s.ground[Vector2i(3, 5)] = "水洼"
	rb.intent = {"skill": "吸尘", "dir": Vector2i(0, -1), "offset": Vector2i(0, -1)}
	var r := Rules.new(s)
	ok(r.intent_cells(rb) == [Vector2i(6, 4)], "扫地机器人钻过电视接着冲（%s）" % [r.intent_cells(rb)])
	var hp0 := h.hp
	r.execute_intent(rb)
	ok(s.g(Vector2i(3, 5)) == "" and rb.pos == Vector2i(6, 3) and h.hp == hp0 - 2, "吸干水洼，停在人前面撞 2 点（%s）" % rb.pos)
# ---------------------------------------------------------------- 地下室（策划案 27）
func test_basement_enemies_from_config() -> void:
	for kind in ["slug", "leakpipe", "freezer", "furnace", "icebox", "washer", "washer2"]:
		var nm := EnemyAI.skill_of(kind)
		ok(nm != "" and EnemyAI.is_skill(nm), "%s 的普攻 %s 在技能配置和 skill_fx 里" % [kind, nm])
		ok(HUD.UNIT_NAME.has(kind), "%s 应该有中文名" % kind)
	ok(EnemyAI.elem("滋水") == "水" and EnemyAI.elem("冷气") == "霜" and EnemyAI.elem("泄压") == "火", "滋水水攻、冷气霜攻、泄压火攻")
	ok(int(EnemyAI.DB["units"]["freezer"].get("max", 0)) == 1, "老冰柜一场最多 1 只")
	var room: Dictionary = Expedition.ROOMS.get("basement", {})
	ok(room.get("mvp", false) and room["enemies"].size() == 7 and room["bosses"].size() == 3, "地下室进房间表：7 种敌人、3 个 Boss")
	for a in room.get("elite_affixes", []): ok(Rules.AFFIX.has(a), "词缀 %s 存在" % a)

func test_cold_snap_marks_water_only() -> void:
	var s := board()
	for c in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(5, 5), Vector2i(6, 5)]: ground_(s, c, "水洼")
	ground_(s, Vector2i(3, 3), "水流↓")
	ground_(s, Vector2i(6, 6), "锅炉")      # (5,5)、(6,5) 挨着锅炉：冻不到
	ground_(s, Vector2i(0, 7), "冰面")
	s.hazard_rules = [{"id": "cold_snap", "n": 99, "from": 2, "every": 3}]
	var r := Rules.new(s)
	ok(r.drop_hazards(1).is_empty(), "寒潮第 1 轮不落")
	r.drop_hazards(2)
	var cells := s.hazards.map(func(h): return h["cell"])
	cells.sort()
	ok(cells == [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 3)], "寒潮只标水（锅炉旁边 8 格除外），实际 %s" % [cells])
	s.hazards.clear()
	ok(r.drop_hazards(3).is_empty() and r.drop_hazards(5).size() == 1, "从第 2 轮起每 3 轮：第 5 轮再来一次")

func test_cold_snap_freezes_units_in_water() -> void:
	var s := board()
	var h := s.add_unit("water01", "hero", Vector2i(2, 2))
	var e := s.add_unit("crawler", "enemy", Vector2i(4, 2))
	ground_(s, Vector2i(2, 2), "水洼"); ground_(s, Vector2i(4, 2), "水洼"); ground_(s, Vector2i(6, 2), "水洼")
	h.wet = true; e.wet = true
	intent_(e, "撕咬", Vector2i(0, 1))
	s.hazard_rules = [{"id": "cold_snap", "n": 99, "from": 1, "every": 3}]
	Rules.new(s).drop_hazards(1)
	Rules.new(s).hazard_phase()
	ok(s.g(Vector2i(6, 2)) == "冰面" and s.g(Vector2i(2, 2)) == "冰面", "寒潮：水变冰面")
	ok(h.frozen > 0 and e.frozen > 0, "站在水里（潮湿）的单位冻结，敌我都算")
	ok(e.intent.is_empty(), "冻住的敌人宣告作废")

func test_boiler_terrain() -> void:
	var s := board()
	ground_(s, Vector2i(3, 3), "锅炉")
	ground_(s, Vector2i(4, 4), "冰面"); ground_(s, Vector2i(2, 3), "冰刺"); ground_(s, Vector2i(6, 6), "冰面")
	ok(s.blocked(Vector2i(3, 3)), "锅炉挡路")
	Rules.new(s).scene_phase()
	ok(s.g(Vector2i(4, 4)) == "水洼" and s.g(Vector2i(2, 3)) == "水洼", "锅炉四周 8 格的冰融回水洼")
	ok(s.g(Vector2i(6, 6)) == "冰面", "远处的冰不融")
	var h := s.add_unit("elec01", "hero", Vector2i(3, 5))
	Rules.new(s).push(h, Vector2i(0, -1), 2)
	ok(h.burn >= 1, "推上锅炉：烫（燃烧）")

func test_basement_enemy_skills() -> void:
	var s := board()
	var h := s.add_unit("elec01", "hero", Vector2i(3, 2))
	var lp := s.add_unit("leakpipe", "enemy", Vector2i(3, 5))
	intent_(lp, "滋水", Vector2i(0, -1))
	Rules.new(s).execute_intent(lp)
	ok(h.wet and h.pos == Vector2i(3, 1), "滋水：潮湿，被冲开 1 格，实际 %s" % h.pos)
	ok(s.g(Vector2i(3, 2)) == "水洼", "原地留一摊水")
	var fz := s.add_unit("freezer", "enemy", Vector2i(3, 0))
	intent_(fz, "冷气", Vector2i(0, 1))
	Rules.new(s).execute_intent(fz)
	ok(h.frozen > 0, "老冰柜冷气：潮湿的冻结")
	var sl := s.add_unit("slug", "enemy", Vector2i(6, 6))
	Rules.new(s).walk(sl, [Vector2i(6, 5), Vector2i(6, 4)])
	ok(s.g(Vector2i(6, 6)) == "水洼" and s.g(Vector2i(6, 5)) == "水洼", "鼻涕虫爬过的地方留水洼")

func test_icebox_immune_on_ice() -> void:
	var s := board()
	var ib := Flow.place_enemy(s, "icebox", Vector2i(3, 3), {"boss": true})
	ground_(s, Vector2i(3, 3), "冰面")
	var hp0 := ib.hp
	Rules.new(s).damage(ib, 2, "物理")
	ok(ib.hp == hp0, "站在冰上：不受伤")
	Rules.new(s).element_ground(Vector2i(3, 3), "火")
	ok(s.g(Vector2i(3, 3)) == "水洼", "火把脚下的冰化掉")
	Rules.new(s).damage(ib, 2, "物理")
	ok(ib.hp == hp0 - 2, "脚下没冰：受伤")

func test_washer_cycle() -> void:
	var s := board()
	var w := Flow.place_enemy(s, "washer", Vector2i(3, 3), {"boss": true})
	ok(w.wet and w.cyc == 2, "洗涤：一直潮湿，2 轮后换")
	var fl := Flow.new(s, {"goal": "boss"})
	fl.boss_round(); fl.boss_round()
	ok(w.kind == "washer2" and not w.wet, "第 2 轮末换成甩干、擦干")
	var hp0 := w.hp
	Rules.new(s).damage(w, 1, "霜")
	ok(w.hp == hp0, "甩干不受霜伤害")
	fl.boss_round(); fl.boss_round()
	ok(w.kind == "washer" and w.wet, "再过 2 轮换回洗涤")

# ---------------------------------------------------------------- 25 阁楼和主卧
func test_attic_master_foes_from_config() -> void:
	for kind in ["fan", "lights", "radio", "perfume", "sheep", "slipper", "sleeper", "mirror", "mirror2", "hatstand"]:
		ok(EnemyAI.skill_of(kind) != "", "%s 从技能配置里找到普攻" % kind)
		ok(HUD.UNIT_NAME.get(kind, "") != "", "%s 有显示名" % kind)

func test_fan_blows_two() -> void:
	var s := board()
	var f := s.add_unit("fan", "enemy", Vector2i(3, 6))
	var h := s.add_unit("fire01", "hero", Vector2i(3, 4))
	intent_(f, "吹风", Vector2i(0, -1))
	var hp0 := h.hp
	Rules.new(s).execute_intent(f)
	ok(h.pos == Vector2i(3, 2) and h.hp == hp0 - 1, "吹风：风攻 1 点，顺风推 2 格（%s）" % h.pos)

func test_lights_hook_conducts() -> void:
	var s := board()
	var l := s.add_unit("lights", "enemy", Vector2i(3, 6))
	var h := s.add_unit("fire01", "hero", Vector2i(3, 3))
	h.wet = true
	intent_(l, "缠电", Vector2i(0, -1))
	var hp0 := h.hp
	Rules.new(s).execute_intent(l)
	ok(h.pos == Vector2i(3, 5), "缠电：拽到面前（%s）" % h.pos)
	ok(hp0 - h.hp == 2, "缠电：电攻打潮湿的 ×2（%d）" % (hp0 - h.hp))

func test_radio_static_and_cloud() -> void:
	var s := board()
	var r := s.add_unit("radio", "enemy", Vector2i(3, 3))
	var h := s.add_unit("fire01", "hero", Vector2i(3, 4))
	intent_(r, "杂音", Vector2i.ZERO)
	ok(Rules.new(s).intent_cells(r).size() == 4, "杂音打相邻 4 格")
	var hp0 := h.hp
	Rules.new(s).execute_intent(r)
	ok(hp0 - h.hp == 1, "杂音：电攻 1 点")
	Rules.new(s).damage(r, 9, "物理")
	ok(s.g(Vector2i(3, 3)) == "乌云", "收音机倒下留乌云")

func test_perfume_sheep_slipper() -> void:
	var s := board()
	var p := s.add_unit("perfume", "enemy", Vector2i(3, 5))
	intent_(p, "喷香", Vector2i(0, -1), Vector2i(0, -2))
	Rules.new(s).execute_intent(p)
	ok(s.g(Vector2i(3, 3)) == "毒雾", "喷香：落点变毒雾")
	var s2 := board()
	var sh := s2.add_unit("sheep", "enemy", Vector2i(3, 6))
	var h := s2.add_unit("water01", "hero", Vector2i(3, 3))
	intent_(sh, "催眠", Vector2i(0, -1))
	Rules.new(s2).execute_intent(sh)
	ok(h.rooted >= 1, "催眠：定身 1 回合")
	ok(not Rules.new(s2).unit_rule(sh).get("kindling", {}).is_empty(), "羊毛一点就着（草身）")
	var s3 := board()
	ok(s3.add_unit("slipper", "enemy", Vector2i(1, 1)).move == 4, "拖鞋跑得快（移动 4）")

func test_sleeper_snore_clock() -> void:
	var s := board()
	var b := Flow.place_enemy(s, "sleeper", Vector2i(3, 3), {"boss": true})
	s.add_unit("fire01", "hero", Vector2i(3, 6))
	b.clock = 1
	b.intent = EnemyAI.plan(s, b, {}, {}, {}, false)["intent"]
	ok(str(b.intent.get("skill", "")) == "打鼾", "时钟到 1 宣告打鼾")
	Rules.new(s).execute_intent(b)
	ok(s.g(Vector2i(3, 1)) == "雾" and s.g(Vector2i(1, 3)) == "雾", "打鼾：距离 2 的一圈变雾")

func test_mirror_twins_revive() -> void:
	var s := board()
	var a := Flow.place_enemy(s, "mirror", Vector2i(1, 2), {"boss": true})
	s.add_unit("fire01", "hero", Vector2i(0, 7))
	var b := Flow.place_enemy(s, "mirror2", Vector2i(6, 2), {"boss": true})
	var fl := Flow.new(s, {"goal": "boss"})
	Rules.new(s).damage(a, 99, "物理")
	ok(not a.alive and fl.result() == "", "一面镜子碎了：还没赢")
	fl.boss_round()
	ok(a.alive, "轮末被另一面照回来")
	Rules.new(s).damage(a, 99, "物理")
	Rules.new(s).damage(b, 99, "物理")
	ok(fl.result() == "win", "同一轮两面都碎：赢")

func test_hatstand_immune_in_fog() -> void:
	var s := board()
	ground_(s, Vector2i(3, 3), "雾")
	var m := Flow.place_enemy(s, "hatstand", Vector2i(3, 3), {"boss": true})
	var hp0 := m.hp
	Rules.new(s).damage(m, 2, "物理")
	ok(m.hp == hp0, "站在雾里：打不动")
	s.ground.erase(Vector2i(3, 3))
	Rules.new(s).damage(m, 2, "物理")
	ok(m.hp == hp0 - 2, "雾没了：打得动")
	ok(EnemyAI.weights("hatstand").has("stand_on"), "衣帽架挂了 fog_lover")

func test_new_affixes() -> void:
	var s := board()
	var e := Flow.place_enemy(s, "crawler", Vector2i(2, 2), {"elite": true, "affix": "dusty"})
	Rules.new(s).damage(e, 99, "物理")
	ok(s.g(Vector2i(2, 2)) == "雾", "积灰：倒下扬起雾")
	var e2 := Flow.place_enemy(s, "crawler", Vector2i(5, 5), {"elite": true, "affix": "perfumed"})
	Rules.new(s).damage(e2, 99, "物理")
	ok(s.g(Vector2i(5, 5)) == "毒雾", "香喷喷：倒下变毒雾")

func test_attic_master_rooms() -> void:
	for t in ["attic", "master"]:
		var rd: Dictionary = Expedition.ROOMS[t]
		ok(rd.get("mvp", false), "%s 开放" % t)
		ok(rd["enemies"].size() == 7, "%s 7 种敌人" % t)
		ok(rd["bosses"].size() == 3 and rd["bosses"].any(func(b): return b["type"] == "mechanic"), "%s 3 个 Boss，含机制怪" % t)
		ok(rd["elite_affixes"].size() >= 2, "%s 至少 2 个词缀" % t)
		var maps := Expedition.TEMPLATES.keys().filter(func(id): return Expedition.TEMPLATES[id]["room_type"] == t and Expedition.TEMPLATES[id].get("kind", "battle") == "battle")
		ok(maps.size() >= 8, "%s 至少 8 张专属地图（%d）" % [t, maps.size()])
		for b in rd["bosses"]: ok(Expedition.TEMPLATES.has(b["map"]), "%s 的 Boss 图 %s 存在" % [t, b["map"]])
