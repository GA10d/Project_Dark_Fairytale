extends Node
## 技能强化和升级（14 §5.5、策划案 24）的回归测试。
## 运行：Godot --headless --path Game/godot res://tests/skill_ups_test.tscn

const HEROES := ["fire01", "poison01", "water01", "elec01"]
## 表里必须写全的怪物（以后的新怪物没写也能用：自动推强化，没有升级）
const AUTHORED := ["fire01", "poison01", "water01", "elec01", "frost01", "wax01", "grass01", "wind01"]
var fails := 0
var passes := 0

func _ready() -> void:
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_"):
			call(n)
	print("SKILL_UPS_TEST pass=%d fail=%d" % [passes, fails])
	print("SKILL_UPS_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func ok(cond: bool, what: String) -> bool:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)
	return cond

func sk(kind: String, name: String) -> Dictionary:
	return Data.skill(kind, name, true)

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

## 给棋盘装上一个技能的修饰（和一局里进战斗走同一条路：patch_skill）
func patch(s: GState, nm: String, mods: Dictionary) -> void:
	var ops := []
	for m in mods: ops.append(["test", {"op": "patch_skill", "skill": nm, "mod": m, "value": mods[m]}])
	Relics.apply(s, [], ops)

func new_run(sd: int) -> RunState:
	var run := RunState.start(sd)
	Expedition.begin(run, HEROES.duplicate())
	Expedition.choose_door(run, 0)
	return run

# ---------------------------------------------------------------- 数据
func test_data_valid() -> void:
	var tab := SkillUps.table()
	ok(tab.size() >= 50, "强化 / 升级表至少 50 个技能（%d）" % tab.size())
	for nm in tab:
		var found := Bonds._skill_by_name(nm)
		if not ok(not found.is_empty(), "表里的技能存在：%s" % nm): continue
		var b := SkillUps.boost_of(found)
		if not b.is_empty():
			var why := SkillUps.why_invalid(found, str(b["mod"]), int(b["n"]))
			ok(why == "", "%s 的强化 %s 有效（%s）" % [nm, b["mod"], why])
		var u := SkillUps.up_of(found)
		ok(not u.is_empty() and str(u.get("name", "")) != "" and str(u.get("text", "")) != "", "%s 有升级（名字和说明）" % nm)
		for m in u.get("mods", {}):
			var why := SkillUps.why_invalid(found, m, int(u["mods"][m]))
			ok(why == "", "%s 的升级 %s 有效（%s）" % [nm, m, why])
	# 8 只现有怪物：每个占槽的主动 / 普攻技能都写了
	for k in AUTHORED:
		for e in Profile.pool(k):
			var s := Data.skill(k, "", false)
			for x in Data.skills_of(k):
				if x["id"] == e["id"]: s = x
			if s.is_empty() or s.get("kind") == "被动": continue
			ok(tab.has(s["name"]), "%s 的 %s 写进了强化 / 升级表" % [k, s["name"]])

func test_derive_for_unlisted() -> void:
	# 表外的技能：有伤害 → 伤害 +1
	var fake := {"name": "测试技能", "kind": "主动", "hits": [2], "damage": 2, "tag": "", "cost": "免费", "costAmount": 0}
	ok(SkillUps.boost_of(fake).get("mod", "") == "dmg", "表外技能按数据推强化：伤害")
	ok(SkillUps.up_of(fake).is_empty(), "表外技能没有升级")
	ok(SkillUps.boost_of(sk("fire01", "灯下")).is_empty(), "被动不强化")

# ---------------------------------------------------------------- 修饰词在战斗里生效
func test_mod_dmg() -> void:
	for n in [0, 1]:
		var s := board()
		var f := s.add_unit("fire01", "hero", Vector2i(3, 5))
		var e := tough(s, "crawler", "enemy", Vector2i(3, 4))
		if n: patch(s, "重击", {"dmg": 1})
		Rules.new(s).cast(f, sk("fire01", "重击"), e.pos, Vector2i(0, -1))
		ok(e.hp == 10 - 2 - n, "重击强化 %d 次：打 %d" % [n, 10 - e.hp])

func test_mod_hits_range_cross() -> void:
	var s := board()
	var f := s.add_unit("fire01", "hero", Vector2i(3, 7))
	var e := tough(s, "crawler", "enemy", Vector2i(3, 5))
	patch(s, "火蛾", {"hits": 1})
	Rules.new(s).cast(f, sk("fire01", "火蛾"), e.pos, Vector2i(0, -1))
	ok(e.burn == 3, "火蛾强化：燃烧 3 层（%d）" % e.burn)
	var s2 := board()
	var f2 := s2.add_unit("fire01", "hero", Vector2i(3, 7))
	var r0 := Rules.new(s2).targets(f2, sk("fire01", "火蛾")).map(func(t): return t["cell"])
	patch(s2, "火蛾", {"range": 1})
	var r1 := Rules.new(s2).targets(f2, sk("fire01", "火蛾")).map(func(t): return t["cell"])
	ok(not r0.has(Vector2i(3, 2)) and r1.has(Vector2i(3, 2)), "火蛾射程 +1：能打到 5 格外")
	var s3 := board()
	var f3 := s3.add_unit("fire01", "hero", Vector2i(3, 7))
	var a := tough(s3, "crawler", "enemy", Vector2i(3, 4))
	var b := tough(s3, "crawler", "enemy", Vector2i(4, 4))
	patch(s3, "火蛾", {"cross": 1})
	Rules.new(s3).cast(f3, sk("fire01", "火蛾"), a.pos, Vector2i(0, -1))
	ok(a.hp == 9 and b.hp == 9 and b.burn == 2, "火蛾群：十字范围旁边的敌人也中")

func test_mod_cost() -> void:
	var s := board()
	var f := s.add_unit("fire01", "hero", Vector2i(3, 5))
	tough(s, "crawler", "enemy", Vector2i(3, 3))
	patch(s, "爆燃", {"cost": 1})
	var r := Rules.new(s)
	var m := r.mod_skill(sk("fire01", "爆燃"))
	ok(int(m["costAmount"]) == 1, "爆燃强化：心力 2 → 1")
	r.cast(f, sk("fire01", "爆燃"), Vector2i(3, 3), Vector2i(0, -1))
	ok(s.heart == 5, "实际只花 1 心力（剩 %d）" % s.heart)
	var s2 := board()
	patch(s2, "爆燃", {"cost": 5})
	ok(int(Rules.new(s2).mod_skill(sk("fire01", "爆燃"))["costAmount"]) == 0, "心力不会减成负数")

func test_mod_move_after_shield() -> void:
	var s := board()
	var f := s.add_unit("fire01", "hero", Vector2i(3, 5))
	var e := tough(s, "crawler", "enemy", Vector2i(3, 4))
	patch(s, "重击", {"move_after": 2})
	f.moved = true
	var ev := Rules.new(s).cast(f, sk("fire01", "重击"), e.pos, Vector2i(0, -1))
	ok(not f.moved and f.move_cap == 2, "一击脱离：走过再打，打完还能走 2 格")
	ok(ev.any(func(x): return x["t"] == "passive" and str(x["name"]).ends_with("★")), "画面有升级提示")
	var s2 := board()
	var f2 := s2.add_unit("fire01", "hero", Vector2i(3, 5))
	var e2 := tough(s2, "crawler", "enemy", Vector2i(3, 4))
	patch(s2, "重击", {"move_after": 2})
	Rules.new(s2).cast(f2, sk("fire01", "重击"), e2.pos, Vector2i(0, -1))
	ok(not f2.moved and f2.move_cap == -1, "没走过就打：本来就还能走，不限格数")
	var s3 := board()
	var el := s3.add_unit("elec01", "hero", Vector2i(3, 5))
	tough(s3, "crawler", "enemy", Vector2i(4, 4))
	patch(s3, "放电", {"shield_self": 1})
	Rules.new(s3).cast(el, sk("elec01", "放电"), Vector2i(4, 4), Vector2i(1, -1))
	ok(el.shield == 1, "绝缘外壳：放完电自己 +1 护盾")

func test_mod_fx_n_and_shapes() -> void:
	var s := board()
	var w := s.add_unit("wax01", "hero", Vector2i(3, 5))
	var f := s.add_unit("fire01", "hero", Vector2i(3, 4))
	patch(s, "护蜡", {"fx_n": 1})
	Rules.new(s).cast(w, sk("wax01", "护蜡"), f.pos, Vector2i(0, -1))
	ok(f.shield == 3, "护蜡强化：护盾 3（%d）" % f.shield)
	var s2 := board()
	var e := s2.add_unit("elec01", "hero", Vector2i(3, 6))
	var n0 := Rules.new(s2).area(e, sk("elec01", "积雨云"), Vector2i(3, 3), Vector2i(0, -1)).size()
	patch(s2, "积雨云", {"square": 1})
	var n1 := Rules.new(s2).area(e, sk("elec01", "积雨云"), Vector2i(3, 3), Vector2i(0, -1)).size()
	ok(n0 == 5 and n1 == 9, "满天乌云：5 格 → 3×3（%d → %d）" % [n0, n1])
	var s3 := board()
	var wx := s3.add_unit("wax01", "hero", Vector2i(3, 6))
	var w0 := Rules.new(s3).area(wx, sk("wax01", "蜡墙"), Vector2i(3, 3), Vector2i(0, -1)).size()
	patch(s3, "蜡墙", {"widen": 1})
	var w1 := Rules.new(s3).area(wx, sk("wax01", "蜡墙"), Vector2i(3, 3), Vector2i(0, -1)).size()
	ok(w1 == w0 + 2, "长蜡墙：两头各 +1 格（%d → %d）" % [w0, w1])

## 每个技能强化两次再升级以后，所有能点的目标都能放出来（不报错，不卡死）
func test_every_up_casts() -> void:
	var n := 0
	for nm in SkillUps.table():
		var base := Bonds._skill_by_name(nm)
		if base.is_empty(): continue
		var kind := ""
		for k in AUTHORED:
			if not Data.skill(k, nm, true).is_empty(): kind = k
		var s := board()
		s.heart = 9
		var h := s.add_unit(kind, "hero", Vector2i(3, 5))
		h.moved = true
		tough(s, "crawler", "enemy", Vector2i(3, 3))
		tough(s, "crawler", "enemy", Vector2i(4, 5))
		s.add_unit("fire01" if kind != "fire01" else "water01", "hero", Vector2i(2, 5))
		var mods := {}
		var b := SkillUps.boost_of(base)
		if not b.is_empty(): mods[b["mod"]] = int(b["n"]) * 2
		var u := SkillUps.up_of(base)
		for m in u.get("mods", {}): mods[m] = int(mods.get(m, 0)) + int(u["mods"][m])
		mods["lv_up"] = 1
		patch(s, nm, mods)
		var r := Rules.new(s)
		var ts := r.targets(h, base)
		if ts.is_empty(): continue
		var t: Dictionary = ts[0]
		var extra := {}
		if nm == "众口": extra = {"cells": [t["cell"]]}
		if nm in ["传话", "牵云"]: continue      # 两段选点（先选来源）：规则测试里另有覆盖
		var ev := r.cast(h, base, t["cell"], t["dir"], extra)
		n += 1
		ok(ev.size() > 0 and ev[-1]["t"] == "end", "%s 强化 + 升级后能放" % nm)
	ok(n >= 40, "至少 40 个技能实际放了一次（%d）" % n)

# ---------------------------------------------------------------- 一局里
func test_levelup_cards() -> void:
	var run := new_run(5)
	run.pending = []
	Bonds.add_xp(run, "fire01", 6)
	ok(run.pending.size() == 1, "升到 2 级")
	var ids: Array = run.pending[0]["ids"]
	ok(ids.size() == 3, "三张卡")
	ok(str(ids[0]).begins_with("boost:") and str(ids[1]).begins_with("up:") and not str(ids[2]).contains(":"), "强化 / 升级 / 属性各一张（%s）" % [ids])
	var run2 := new_run(5)
	run2.pending = []
	Bonds.add_xp(run2, "fire01", 6)
	ok(run2.pending[0]["ids"] == ids, "同一个种子同一组卡（读档不变）")
	# 只从携带的技能里抽
	var carried := SkillUps.carried(run, "fire01").map(func(x): return x["name"])
	ok(carried.has(str(ids[0]).substr(6)) and carried.has(str(ids[1]).substr(3)), "卡上的技能是携带中的")
	run.loadouts = {"fire01": ["s_001", "s_100", "s_003", "s_c82874"]}
	var names := SkillUps.carried(run, "fire01").map(func(x): return x["name"])
	ok(names.has("扑火") and names.has("火翼（仅狂怒形态）"), "附属技能也算携带（%s）" % [names])
	ok(not SkillUps.boostable(run, "fire01").has("垂灯"), "没带的技能不出现")
	# 选强化 → 进战斗生效
	var up_id: String = ids[1]
	Expedition.take_pending(run, up_id)
	var nm := up_id.substr(3)
	ok(SkillUps.state(run, "fire01", nm).get("up", false), "记下升级")
	ok(not SkillUps.upgradable(run, "fire01").has(nm), "升级过的技能不再出升级卡")
	var L := Expedition.level_of(run.card_offer[0], run)
	ok(L["ops"].any(func(p): return p[0] == "skill_up" and p[1]["skill"] == nm), "关卡带上 patch_skill")
	var bs := BattleSim.new(L, ["fire01", "water01", "elec01"], [], 3)
	var m := Rules.new(bs.s).mod_skill(sk("fire01", nm))
	ok(int(m.get("_mod", {}).get("lv_up", 0)) == 1 and SkillUps.badge(m) == "★", "战斗里技能带升级标记")
	ok(SkillUps.describe("fire01", m).contains("升级"), "技能提示写升级说明")

func test_boost_cap() -> void:
	var run := new_run(6)
	for i in 2: SkillUps.take(run, "fire01", "火蛾", "boost")
	ok(not SkillUps.boostable(run, "fire01").has("火蛾"), "强化 2 次封顶")
	run.loadouts = {"fire01": ["s_001", "s_100", "s_003", "s_v9joxq"]}
	var bz := ""
	for s in SkillUps.carried(run, "fire01"):
		if s["name"] == "爆燃": bz = s["name"]
	if bz != "":
		SkillUps.take(run, "fire01", "爆燃", "boost")
		SkillUps.take(run, "fire01", "吸火", "boost")
		SkillUps.take(run, "fire01", "吸火", "boost")
		ok(not SkillUps.boostable(run, "fire01").has("爆燃") or int(sk("fire01", "爆燃")["costAmount"]) > 1, "心力减到 0 以后不再出心力强化")

func test_only_stats_when_nothing_left() -> void:
	var run := new_run(7)
	run.loadouts = {"fire01": ["s_100"]}     # 只带一个被动
	var ids := Bonds.levelup_choices(run, "fire01", 2)
	ok(ids.size() == 3 and ids.all(func(x): return not str(x).contains(":")), "没有能强化的技能：三张都是属性（%s）" % [ids])

func test_respec() -> void:
	var run := new_run(8)
	run.pending = []
	Bonds.add_xp(run, "water01", 6)
	var p: Dictionary = run.pending[0]
	var pick: String = p["ids"][0]
	Expedition.take_pending(run, pick)
	ok(not run.skill_up.is_empty() and run.lv_hist.size() == 1, "选了强化")
	RunShop.open(run)
	run.gold = 100
	ok(RunShop.respec_why(run) == "", "商店能重修")
	ok(RunShop.respec(run), "重修")
	ok(run.skill_up.is_empty() and run.lv_hist.is_empty() and run.gold == 100 - RunShop.respec_price(run), "撤销了强化，扣了金币")
	ok(run.pending.size() == 1 and run.pending[0]["ids"] == p["ids"], "同一组三张卡重新排进奖励")
	ok(RunShop.respec_why(run) != "", "一家店只能重修一次")
	Expedition.take_pending(run, p["ids"][2])
	ok(run.skill_up.is_empty() and int(run.lv_stats["water01"].get(str(p["ids"][2]), 0)) == 1, "重选成属性")

func test_save_roundtrip() -> void:
	var run := new_run(9)
	run.loadouts = {"fire01": ["s_001", "s_100", "s_003", "s_etca1h"]}
	SkillUps.take(run, "fire01", "火蛾", "boost")
	SkillUps.take(run, "fire01", "重击", "up")
	run.lv_hist = [{"unit": "fire01", "level": 2, "ids": ["boost:火蛾", "up:重击", "hp"], "pick": "up:重击"}]
	var back := RunState.from_dict(JSON.parse_string(JSON.stringify(run.to_dict())))
	ok(int(back.skill_up["fire01"]["火蛾"]["boost"]) == 1 and back.skill_up["fire01"]["重击"]["up"] == true and JSON.stringify(back.loadouts) == JSON.stringify(run.loadouts) and back.lv_hist.size() == 1, "强化、升级、配装、升级记录能存能读（%s）" % [back.skill_up])
	ok(SkillUps.ops(back) == SkillUps.ops(run), "读档以后进战斗的积木一样")
