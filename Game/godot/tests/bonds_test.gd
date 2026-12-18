extends Node
## 请战、羁绊、局内经验（策划案 21）的回归测试。
## 运行：Godot --headless --path Game/godot res://tests/bonds_test.tscn

const HEROES := ["fire01", "poison01", "water01", "elec01"]
var fails := 0
var passes := 0

func _ready() -> void:
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_"):
			call(n)
	print("BONDS_TEST pass=%d fail=%d" % [passes, fails])
	print("BONDS_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func ok(cond: bool, what: String) -> bool:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)
	return cond

func sk(kind: String, name: String) -> Dictionary:
	return Data.skill(kind, name)

func board() -> GState:
	var s := GState.new()
	s.w = 8; s.h = 8
	s.heart = 6
	s.phase = "player"; s.turn_no = 1
	return s

func tough(s: GState, kind: String, side: String, c: Vector2i, hp := 10) -> GState.GUnit:
	var u := s.add_unit(kind, side, c)
	u.hp = hp; u.max_hp = hp
	return u

func new_run(sd: int) -> RunState:
	var run := RunState.start(sd)
	Expedition.begin(run, HEROES.duplicate())
	Expedition.choose_door(run, 0)
	return run

## 找一个有人请战的局（改 node_index 换种子键）
func run_with_volunteer(sd: int) -> RunState:
	for i in 400:
		var run := new_run(sd + i)
		if not Bonds.volunteer(run).is_empty(): return run
	return null

# ---------------------------------------------------------------- 数据
func test_data() -> void:
	ok(Bonds.vol_types().size() >= 4, "请战至少 4 种")
	ok(is_equal_approx(float(Bonds.CFG["volunteer"]["chance"]), 0.1), "请战概率 10%（店主要求）")
	for t in ["lovers", "rivals", "mentor"]: ok(not Bonds.bond_def(t).is_empty(), "羁绊 %s 有数据" % t)
	for t in Bonds.vol_types():
		var d := Bonds.vol_def(t)
		ok(str(d.get("say", "")) != "" and str(d.get("text", "")) != "", "请战 %s 有台词和说明" % t)
	for b in ["love", "rival", "mentor", "volunteer"]:
		ok(FileAccess.file_exists("res://assets/icons/%s.svg" % b), "图标 %s 存在" % b)

# ---------------------------------------------------------------- 请战
func test_volunteer_rate_and_determinism() -> void:
	var hit := 0
	var n := 0
	var kinds := {}
	for sd in 300:
		var run := new_run(10000 + sd)
		for node in 5:
			run.node_index = node
			n += 1
			var v := Bonds.volunteer(run)
			if v.is_empty(): continue
			hit += 1
			kinds[v["kind"]] = true
			ok(HEROES.has(v["kind"]) and Bonds.vol_eligible(run, v["kind"], v["type"]), "请战的怪物在队伍里、类型符合条件")
			ok(Bonds.volunteer(run) == v, "同一个节点算两次结果一样")
	var rate := float(hit) / n
	print("  请战率 %.3f（%d / %d）" % [rate, hit, n])
	ok(rate > 0.07 and rate < 0.13, "请战率接近 10%%（%.3f）" % rate)
	ok(kinds.size() == 4, "四只怪物都会请战")

func test_volunteer_needs() -> void:
	var run := run_with_volunteer(500)
	if not ok(run != null, "找得到有人请战的局"): return
	var v := Bonds.volunteer(run)
	ok(not ["stubborn", "vengeful"].has(v["type"]), "没有伤痕、没人倒下时只会是抢着上 / 鼓起勇气（%s）" % v["type"])
	# 有伤痕的怪物请战可以是"不服输"；只剩它一种条件时权重最大
	var seen := {}
	for i in 300:
		var r := run_with_volunteer(2000 + i * 7)
		if r == null: continue
		var k: String = Bonds.volunteer(r)["kind"]
		r.scars[k] = 2
		r.last_downed = [k]
		var v2 := Bonds.volunteer(r)
		if v2["kind"] == k: seen[v2["type"]] = true
	ok(seen.has("stubborn") and seen.has("vengeful"), "有伤痕 / 上一场倒下的怪物会冒出不服输、憋着一口气（%s）" % [seen.keys()])
	# 能上场的少于 2 只：不请战
	var r3 := run_with_volunteer(900)
	for k in HEROES.slice(1): r3.bench[k] = "next_battle"
	ok(Bonds.volunteer(r3).is_empty(), "只有 1 只能上场时没人请战")

func test_volunteer_battle_effects() -> void:
	# 请战的加成写进 hero_mods，只给它自己
	var run := run_with_volunteer(3000)
	var v := Bonds.volunteer(run)
	var hm := Expedition.hero_mods({}, run)
	var vd := Bonds.vol_def(v["type"])
	for key in ["shield", "dmg_up", "extra_acts"]:
		if vd.has(key): ok(int(hm.get(v["kind"], {}).get(key, 0)) == int(vd[key]), "请战 %s：hero_mods 带 %s" % [v["type"], key])
	# 搭一场：请战的怪物上场才生效
	var L := Expedition.level_of(run.card_offer[0], run)
	ok(L.get("volunteer", {}) == v, "关卡里记着这一场的请战")
	var others := HEROES.filter(func(k): return k != v["kind"])
	var bs := BattleSim.new(L, [v["kind"], others[0], others[1]], [], 7)
	var u = bs.s.alive_units("hero").filter(func(x): return x.kind == v["kind"])[0]
	ok(u.shield == int(vd.get("shield", 0)) and u.dmg_up == int(vd.get("dmg_up", 0)) and u.extra_acts == int(vd.get("extra_acts", 0)), "请战的怪物上场：加成到了单位上")
	var bs2 := BattleSim.new(L, others.slice(0, 3), [], 7)
	ok(bs2.s.alive_units("hero").all(func(x): return x.dmg_up == 0 and x.extra_acts == 0), "请战的怪物没上场：别人不拿加成")

func test_eager_acts_twice() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	w.extra_acts = 1
	var e := tough(s, "crawler", "enemy", Vector2i(3, 4))
	var r := Rules.new(s)
	var ev := r.cast(w, sk("water01", "水弹"), e.pos, Vector2i(0, -1))
	ok(not w.acted and w.moved and w.extra_acts == 0, "抢着上：第一次出手后还能出手，不能再走")
	ok(ev.any(func(x): return x["t"] == "passive" and x["name"] == "抢着上"), "抢着上发被动事件")
	Rules.new(s).cast(w, sk("water01", "水弹"), e.pos, Vector2i(0, -1))
	ok(w.acted and e.hp == 8, "第二次出手以后行动结束（敌人 hp %d）" % e.hp)

func test_stubborn_heals_scars() -> void:
	var run := new_run(41)
	run.scars["water01"] = 2
	var v := {"kind": "water01", "type": "stubborn"}
	Bonds.after_battle(run, ["water01", "fire01", "elec01"], false, [], v)
	ok(int(run.scars.get("water01", 0)) == 2, "不服输：输了伤痕不变")
	var lines := Bonds.after_battle(run, ["water01", "fire01", "elec01"], true, ["fire01"], v)
	ok(not run.scars.has("water01") and lines.size() == 1, "不服输：打赢以后伤痕全部愈合")
	ok(run.last_downed == ["fire01"], "记下这一场倒下的怪物")
	run.scars["water01"] = 1
	Bonds.after_battle(run, ["fire01", "elec01", "poison01"], true, [], v)
	ok(run.scars.has("water01"), "请战了但没选它上场：不愈合")

# ---------------------------------------------------------------- 羁绊
func test_bond_rules() -> void:
	var run := new_run(5)
	ok(Bonds.add_bond(run, "fire01", "water01", "lovers"), "结成恋人")
	ok(not Bonds.add_bond(run, "fire01", "elec01", "rivals"), "一只最多一个羁绊")
	ok(Bonds.add_bond(run, "elec01", "poison01", "rivals"), "另外两只结成仇人")
	ok(Bonds.free_kinds(run).is_empty(), "四只都有羁绊了")
	ok(Bonds.active(run.bonds, ["fire01", "water01", "elec01"]).size() == 1, "只有两只都上场的羁绊生效")
	ok(Bonds.bond_text(run.bonds[0]).contains("天蛾人"), "羁绊文字写名字")
	ok(Bonds.remove_bond(run, "water01", "fire01")["type"] == "lovers", "解除羁绊（顺序无关）")

func test_lovers_damage() -> void:
	for both in [true, false]:
		var s := board()
		var w := s.add_unit("water01", "hero", Vector2i(3, 6))
		if both: s.add_unit("fire01", "hero", Vector2i(6, 6))
		var e := tough(s, "crawler", "enemy", Vector2i(3, 4))
		Bonds.apply_battle(s, [{"a": "fire01", "b": "water01", "type": "lovers"}])
		Rules.new(s).cast(w, sk("water01", "水弹"), e.pos, Vector2i(0, -1))
		ok(e.hp == (8 if both else 9), "恋人%s上场：水弹打 %d" % ["同时" if both else "没有同时", 10 - e.hp])

func test_rivals_targets() -> void:
	# 水弹会把敌人往后推一格：打完以后再把发条兔放到它旁边
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	var e := tough(s, "crawler", "enemy", Vector2i(3, 4))
	Bonds.apply_battle(s, [{"a": "water01", "b": "elec01", "type": "rivals"}])
	ok(s.rivals.is_empty(), "只有一只上场：仇人不生效")
	s.rivals = [["water01", "elec01"]]
	Rules.new(s).cast(w, sk("water01", "水弹"), e.pos, Vector2i(0, -1))
	var el := s.add_unit("elec01", "hero", e.pos + Vector2i(1, 0))
	var e2 := tough(s, "crawler", "enemy", e.pos + Vector2i(2, 0))
	var zap := sk("elec01", "触电")
	var after := Rules.new(s).targets(el, zap).map(func(t): return t["cell"])
	ok(not after.has(e.pos), "对方这回合打过的敌人不能打（%s）" % [after])
	Rules.new(s).cast(el, zap, e2.pos, Vector2i(1, 0))
	ok(not s.hit_turn.get(e2.uid, []).is_empty(), "发条兔打别的敌人照常")
	Rules.new(s).start_player_turn()
	var next := Rules.new(s).targets(el, zap).map(func(t): return t["cell"])
	ok(next.has(e.pos), "下一个回合又能打了（%s）" % [next])
	# 没有仇人：不受影响
	var s2 := board()
	var w2 := s2.add_unit("water01", "hero", Vector2i(3, 6))
	var f := tough(s2, "crawler", "enemy", Vector2i(3, 4))
	Rules.new(s2).cast(w2, sk("water01", "水弹"), f.pos, Vector2i(0, -1))
	var el2 := s2.add_unit("elec01", "hero", f.pos + Vector2i(1, 0))
	ok(Rules.new(s2).targets(el2, zap).map(func(t): return t["cell"]).has(f.pos), "没有仇人时照常")
	# 搭一场：两只都上场才记仇人
	var s3 := board()
	s3.add_unit("water01", "hero", Vector2i(1, 6)); s3.add_unit("elec01", "hero", Vector2i(2, 6))
	Bonds.apply_battle(s3, [{"a": "water01", "b": "elec01", "type": "rivals"}])
	ok(s3.rivals.size() == 1, "仇人同时上场")

func test_kills_by() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	var e := tough(s, "crawler", "enemy", Vector2i(3, 4), 1)
	Rules.new(s).cast(w, sk("water01", "水弹"), e.pos, Vector2i(0, -1))
	ok(not e.alive and int(s.kills_by.get("water01", 0)) == 1, "亲手击杀记在出手的怪物上")
	var e2 := tough(s, "crawler", "enemy", Vector2i(5, 5), 1)
	s.phase = "scene"
	Rules.new(s).damage(e2, 5, "物理")
	ok(int(s.kills_by.get("water01", 0)) == 1 and int(s.stats.get("env_kills", 0)) == 1, "环境击杀不记在谁身上")

## 击杀当场弹 +经验：death 事件带 xp_by / xp_env，Bonds.kill_xp 每次击杀加起来 = 战后 award_xp 给的
func test_kill_xp_popups() -> void:
	var s := board()
	var w := s.add_unit("water01", "hero", Vector2i(3, 6))
	s.add_unit("fire01", "hero", Vector2i(6, 6))
	var e := tough(s, "crawler", "enemy", Vector2i(3, 4), 1)
	var ev := Rules.new(s).cast(w, sk("water01", "水弹"), e.pos, Vector2i(0, -1))
	var d1: Array = ev.filter(func(x): return x["t"] == "death")
	ok(d1.size() == 1 and d1[0].get("xp_by", "") == "water01" and not d1[0].has("xp_env"), "亲手击杀：death 事件写着谁拿经验（%s）" % [d1])
	var e2 := tough(s, "crawler", "enemy", Vector2i(5, 5), 1)
	s.phase = "scene"
	var r2 := Rules.new(s)
	r2.damage(e2, 5, "物理")
	var d2: Array = r2.ev.filter(func(x): return x["t"] == "death")
	ok(d2.size() == 1 and d2[0].get("xp_env", false) and not d2[0].has("xp_by"), "环境击杀：death 事件标 xp_env")
	var h := tough(s, "fire01", "hero", Vector2i(1, 1), 1)
	var r3 := Rules.new(s)
	r3.damage(h, 5, "物理")
	ok(not r3.ev.filter(func(x): return x["t"] == "death")[0].has("xp_by") and not r3.ev.filter(func(x): return x["t"] == "death")[0].has("xp_env"), "我方倒下不给经验")
	# 和战后结算一致（带师徒）
	var run := new_run(8)
	var party := ["fire01", "water01", "elec01"]
	Bonds.add_bond(run, "water01", "elec01", "mentor")
	var deaths := [{"xp_by": "fire01"}, {"xp_by": "water01"}, {"xp_by": "water01"}, {"xp_env": true}, {"xp_by": "poison01"}]
	var sum := {}
	for d in deaths:
		var g := Bonds.kill_xp(party, run.bonds, d)
		for k in g: sum[k] = int(sum.get(k, 0)) + int(g[k])
	ok(Bonds.kill_xp(party, run.bonds, {"xp_by": "water01"}) == {"water01": 2, "elec01": 2}, "师徒：徒弟击杀，两只当场都弹 +2")
	ok(Bonds.kill_xp(party, run.bonds, {"xp_env": true}).size() == 3, "环境击杀：上场的三只各弹 +1")
	Bonds.award_xp(run, party, {"fire01": 1, "water01": 2, "poison01": 1}, 1)
	var same := true
	for k in party: same = same and int(sum.get(k, 0)) == int(run.xp.get(k, 0))
	ok(same and not sum.has("poison01"), "当场弹的经验加起来 = 战后结算（弹 %s，结算 %s）" % [sum, run.xp])

# ---------------------------------------------------------------- 经验
func test_xp_and_mentor() -> void:
	var run := new_run(8)
	var party := ["fire01", "water01", "elec01"]
	Bonds.award_xp(run, party, {"fire01": 2}, 1)
	ok(int(run.xp["fire01"]) == 5 and int(run.xp["water01"]) == 1 and not run.xp.has("poison01"), "亲手 2 点、环境上场的各 1 点、没上场不分")
	Bonds.add_bond(run, "water01", "elec01", "mentor")
	Bonds.award_xp(run, party, {"water01": 1}, 0)
	ok(int(run.xp["water01"]) == 3 and int(run.xp["elec01"]) == 3, "师徒：徒弟击杀，师父也 +2（%s）" % run.xp)
	Bonds.award_xp(run, ["water01", "fire01", "poison01"], {"water01": 1}, 0)
	ok(int(run.xp["elec01"]) == 3, "师徒有一只没上场：不分")
	# 升级：6 点到 2 级，放一个升级三选一
	run.pending = []
	var lines := Bonds.award_xp(run, party, {"fire01": 1}, 0)
	ok(Bonds.level(run, "fire01") == 2 and run.pending.size() == 1 and run.pending[0]["kind"] == "levelup", "6 点升到 2 级，进升级三选一")
	ok(lines.any(func(l): return str(l[1]).contains("升到 2 级")), "结算行写升级")
	var ids0: Array = run.pending[0]["ids"]
	ok(ids0.size() == 3 and str(ids0[0]).begins_with("boost:") and str(ids0[1]).begins_with("up:") and ["hp", "move", "shield"].has(ids0[2]), "三选一：强化、升级、属性（%s）" % [ids0])
	run.pending[0]["ids"] = ["hp", "move", "shield"]
	Expedition.take_pending(run, "hp")
	ok(int(run.lv_stats["fire01"]["hp"]) == 1 and run.pending.is_empty(), "选了血量")
	var L := Expedition.level_of(run.card_offer[0], run)
	var bs := BattleSim.new(L, party, [], 3)
	var f = bs.s.alive_units("hero").filter(func(x): return x.kind == "fire01")[0]
	ok(f.max_hp == int(Data.unit_def("fire01")["hp"]) + 1 and f.hp == f.max_hp, "升级加的血量上限开场是满的（%d/%d）" % [f.hp, f.max_hp])
	# 封顶
	run.lv_stats["fire01"] = {"hp": 2, "move": 1, "shield": 1}
	ok(Bonds.stat_choices(run, "fire01") == ["shield"], "到上限的属性不再出")
	ok(Bonds.levelup_choices(run, "fire01").filter(func(x): return ["hp", "move"].has(x)).is_empty(), "到上限的属性不进三选一")
	ok(Bonds.level_for(70) == 6 and Bonds.level_for(500) == 6 and Bonds.level_for(5) == 1, "等级 1~6")

func test_battle_done_xp() -> void:
	var run := new_run(12)
	run.card = run.card_offer[0]
	var rep := Expedition.battle_done(run, {"win": true, "stats": {"env_kills": 1}, "turn_no": 3,
		"party": ["fire01", "water01", "elec01"], "kills_by": {"water01": 3}, "downed": ["elec01"]})
	ok(int(run.xp.get("water01", 0)) == 7 and int(run.xp.get("fire01", 0)) == 1, "战斗结算给经验（%s）" % run.xp)
	ok(rep["lines"].any(func(l): return str(l[1]).begins_with("经验")), "结算界面写经验")
	ok(run.last_downed == ["elec01"], "结算记下倒下的怪物")
	ok(run.pending.any(func(p): return p["kind"] == "levelup"), "升级排进战后奖励")

# ---------------------------------------------------------------- 事件
func _event_run(sd: int, ev_id: String) -> RunState:
	var run := new_run(sd)
	run.gold = 100
	run.calm = 5
	run.event = ev_id
	run.node_index = Expedition.layout_nodes(run).find("event")
	run.phase = "event"
	return run

func test_events_form_bonds() -> void:
	for pair in [["ev_bond_thunder", "A", "lovers"], ["ev_bond_cookie", "A", "rivals"], ["ev_bond_lesson", "A", "mentor"], ["ev_bond_same_dream", "B", "rivals"]]:
		var run := _event_run(70, pair[0])
		run.room_index = 1
		ok(RunEvents.conds(run, RunEvents.def(pair[0]).get("appear", [])), "%s 能出现" % pair[0])
		run.room_index = 0
		var pr := Bonds.pair_for_event(run, RunEvents.def(pair[0]))
		ok(pr.size() == 2 and pr[0] != pr[1], "%s 定下一对" % pair[0])
		var txt := RunEvents.fill(run, pair[0], RunEvents.def(pair[0])["text"])
		ok(not txt.contains("{") and txt.contains(HUD.HERO_NAME[pr[0]]), "%s 文字换成名字" % pair[0])
		var rep := RunEvents.choose(run, pair[0], pair[1])
		ok(run.bonds.size() == 1 and run.bonds[0]["type"] == pair[2] and [run.bonds[0]["a"], run.bonds[0]["b"]] == pr, "%s/%s 结成%s" % [pair[0], pair[1], pair[2]])
		ok(rep["lines"].size() > 0, "%s 有结果行" % pair[0])
	# 雷雨夜 A：下一场那一对开局潮湿
	var r2 := _event_run(71, "ev_bond_thunder")
	var pr2 := Bonds.pair_for_event(r2, RunEvents.def("ev_bond_thunder"))
	RunEvents.choose(r2, "ev_bond_thunder", "A")
	ok(r2.mods_next.filter(func(m): return m["op"] == "hero_status" and pr2.has(m["target"])).size() == 2, "雷雨夜：潮湿给那一对")
	# 夜校：师父是等级高的
	var r3 := _event_run(72, "ev_bond_lesson")
	r3.xp["water01"] = 20; r3.level["water01"] = 3
	r3.xp["fire01"] = 20; r3.level["fire01"] = 3
	r3.xp["elec01"] = 20; r3.level["elec01"] = 3
	r3.xp["poison01"] = 20; r3.level["poison01"] = 3
	var lp := Bonds.pair_for_event(r3, RunEvents.def("ev_bond_lesson"))
	r3.level[lp[1]] = 4
	var lp2 := Bonds.pair_for_event(r3, RunEvents.def("ev_bond_lesson"))
	ok(lp2[0] == lp[1], "夜校：等级高的当师父")
	# 没有空闲的两只：不出现
	var r4 := _event_run(73, "ev_bond_thunder")
	Bonds.add_bond(r4, "fire01", "water01", "lovers")
	Bonds.add_bond(r4, "elec01", "poison01", "rivals")
	ok(not RunEvents.conds(r4, RunEvents.def("ev_bond_thunder")["appear"]), "都有羁绊了，结羁绊的事件不出现")

func test_events_change_bonds() -> void:
	var run := _event_run(80, "ev_bond_quarrel")
	run.room_index = 1
	ok(not RunEvents.conds(run, RunEvents.def("ev_bond_quarrel")["appear"]), "没有羁绊：吵架不出现")
	Bonds.add_bond(run, "water01", "fire01", "lovers")
	ok(RunEvents.conds(run, RunEvents.def("ev_bond_quarrel")["appear"]), "有恋人：吵架能出现")
	run.room_index = 0
	ok(RunEvents.fill(run, "ev_bond_quarrel", "{a}{b}") == HUD.HERO_NAME["water01"] + HUD.HERO_NAME["fire01"], "吵架说的是已有的那一对")
	RunEvents.choose(run, "ev_bond_quarrel", "B")
	ok(run.bonds.size() == 1 and run.bonds[0]["type"] == "rivals", "由它们去：恋人变仇人")
	var d := _event_run(81, "ev_bond_duel")
	Bonds.add_bond(d, "elec01", "poison01", "rivals")
	RunEvents.choose(d, "ev_bond_duel", "C")
	ok(d.bonds.size() == 1 and d.bonds[0]["type"] == "lovers" and d.calm == 3, "握手：仇人变恋人，−2 安稳度")
	var d2 := _event_run(82, "ev_bond_duel")
	Bonds.add_bond(d2, "elec01", "poison01", "rivals")
	RunEvents.choose(d2, "ev_bond_duel", "A")
	ok(d2.bonds.is_empty() and int(d2.scars.get("elec01", 0)) == 1 and int(d2.scars.get("poison01", 0)) == 1, "打个痛快：解除仇人，各 1 道伤痕")

# ---------------------------------------------------------------- 存档
func test_save_roundtrip() -> void:
	var run := new_run(90)
	Bonds.add_bond(run, "fire01", "water01", "mentor")
	run.xp = {"fire01": 9}; run.level = {"fire01": 2}; run.lv_stats = {"fire01": {"move": 1}}; run.last_downed = ["elec01"]
	var back := RunState.from_dict(JSON.parse_string(JSON.stringify(run.to_dict())))
	ok(back.bonds == run.bonds and int(back.xp["fire01"]) == 9 and int(back.level["fire01"]) == 2 and int(back.lv_stats["fire01"]["move"]) == 1 and back.last_downed == ["elec01"], "羁绊、经验、等级、升级属性能存能读")
	ok(Bonds.volunteer(back) == Bonds.volunteer(run), "读档以后请战结果一样")
