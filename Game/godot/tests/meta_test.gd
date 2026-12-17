extends Node
## 局外系统测试（策划案 12）：技能池数据、二选一候选、出征结算与追赶、尾声、存档往返、
## 配装在战斗里生效（被动可卸下）、全队检查。
## 运行：Godot --headless --path Game/godot res://tests/meta_test.tscn

const TMP := "user://meta_test_profile.json"

var fails := 0
var passes := 0
var feats_backup: Array

func _ready() -> void:
	feats_backup = Profile.DB.get("features", []).duplicate()
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("test_"):
			Profile.DB["features"] = feats_backup.duplicate()
			call(n)
	Profile.DB["features"] = feats_backup
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	print("META_TEST pass=%d fail=%d" % [passes, fails])
	print("META_RESULT ", "FAIL" if fails > 0 else "PASS")
	get_tree().quit(1 if fails > 0 else 0)

func ok(cond: bool, what: String) -> void:
	if cond: passes += 1
	else:
		fails += 1
		print("FAIL ", what)

## 假装所有新技能都已实现（测完整的 10 个技能池）
func full_pools() -> void:
	Profile.DB["features"] = ["待实现"]

func sid(kind: String, name: String) -> String:
	for e in Profile.pool(kind):
		if Profile.skill_info(kind, e["id"]).get("name", "") == name: return e["id"]
	return ""

func run_with(battles: Dictionary, room1 := true) -> Dictionary:
	var members := {}
	for k in battles: members[k] = {"battles": battles[k], "downs": 0}
	return {"members": members, "room1_cleared": room1}

# ---------------------------------------------------------------- 数据
func test_pool_shape() -> void:
	for k in Profile.DB["starters"]:
		# 基础 10 个（12 §3）；带 requires 的是后加的第 11 个（12 §3.9），不算进形状检查
		var p := Profile.pool(k).filter(func(e): return e.get("requires", []).is_empty())
		ok(p.size() == 10, "%s 基础技能池应该是 10 个（%d）" % [k, p.size()])
		ok(Profile.starter_ids(k).size() == 4, "%s 起始应该 4 个" % k)
		for t in [1, 2, 3]:
			ok(p.filter(func(e): return Profile.tier(e) == t).size() == 2, "%s 第 %d 层应该 2 个" % [k, t])
		var kinds := {"普攻": 0, "主动": 0, "被动": 0}
		for e in p:
			var info := Profile.skill_info(k, e["id"])
			ok(not info.is_empty(), "%s 的 %s 找不到技能数据" % [k, e["id"]])
			if e.get("requires", []).is_empty():
				ok(not info.get("planned", false), "%s 的 %s 已开放但技能配置里没有" % [k, e["id"]])
			kinds[info.get("kind", "")] = kinds.get(info.get("kind", ""), 0) + 1
			for a in e.get("attached", []):
				ok(Data.skills_of(k).any(func(s): return s["id"] == a), "%s 的附属技能 %s 不存在" % [k, a])
		ok(kinds["普攻"] == 2 and kinds["主动"] == 5 and kinds["被动"] == 3, "%s 类型分布应为 2/5/3：%s" % [k, kinds])
		ok(Profile.lore(k).get("chapters", []).size() == 6 and Profile.lore(k).get("epilogues", []).size() == 3, "%s 碎片应为 6 章 + 3 尾声" % k)
	# 起始配装和 D69 一致
	ok(Profile.starter_ids("fire01") == ["s_001", "s_100", "s_003", "s_etca1h"], "火01 起始：火蛾、灯下、吸火、恐惧")
	ok(Profile.expand("fire01", ["s_003"]).has("s_004") and Profile.expand("fire01", ["s_003"]).has("s_101"), "吸火带上扑火、火翼")

# ---------------------------------------------------------------- 新存档
func test_new_profile() -> void:
	var p := Profile.create(TMP)
	ok(p.kinds() == ["fire01", "poison01", "water01", "elec01"], "名册 = 四只初始怪物")
	for k in p.kinds():
		ok(p.unlocked(k).size() == 4, "%s 一开始 4 个技能" % k)
		ok(p.loadout(k) == Profile.starter_ids(k), "%s 默认配装 = 起始 4 个" % k)
		ok(p.bubble(k) == "new", "%s 第一次进屋显示'新'" % k)
	ok(p.last_team.size() == 4, "默认队伍 = 名册")

# ---------------------------------------------------------------- 候选（第 3.2 节）
func test_candidates_full_pool() -> void:
	full_pools()
	var p := Profile.create(TMP)
	ok(p.candidates("fire01") == [sid("fire01", "重击"), sid("fire01", "垂灯")], "第一次是两个 L1")
	p.member("fire01")["pending_unlocks"] = 6
	ok(p.claim_unlock("fire01", sid("fire01", "爆燃")) == 0, "不是候选的不能领")
	ok(p.claim_unlock("fire01", sid("fire01", "垂灯")) == 1, "领第一个，播第 1 章")
	ok(p.candidates("fire01") == [sid("fire01", "重击"), sid("fire01", "爆燃")], "没选的留下，补上下一个")
	p.claim_unlock("fire01", sid("fire01", "爆燃"))
	ok(p.candidates("fire01") == [sid("fire01", "重击"), sid("fire01", "趋光")], "L3 门槛：解锁不到 3 个时不出 L3")
	p.claim_unlock("fire01", sid("fire01", "趋光"))
	ok(p.candidates("fire01") == [sid("fire01", "重击"), sid("fire01", "传灯")], "解锁满 3 个后 L3 进候选")
	ok(p.member("fire01")["new_skills"].size() == 3, "新技能标'新'")
	p.mark_seen("fire01", sid("fire01", "垂灯"))
	ok(p.member("fire01")["new_skills"].size() == 2, "悬停过就去掉'新'")
	p.claim_unlock("fire01", sid("fire01", "传灯"))
	p.claim_unlock("fire01", sid("fire01", "重击"))
	ok(p.candidates("fire01") == [sid("fire01", "鳞粉")], "最后 1 个直接给")
	ok(p.claim_unlock("fire01", sid("fire01", "鳞粉")) == 6, "第 6 次解锁播第 6 章")
	ok(p.unlocked("fire01").size() == 10 and p.candidates("fire01").is_empty(), "解锁完")

func test_candidates_skip_unimplemented() -> void:
	var p := Profile.create(TMP)
	for k in Profile.DB.get("starters", []):
		ok(Profile.pool(k).all(func(e): return Profile.enabled(e)), "%s：12 第 3.7 节的技能都实现了，池子里没有关着的" % k)
	ok(p.candidates("poison01") == [sid("poison01", "吐息"), sid("poison01", "传话")], "毒01 的候选是 L1 的两个")
	# 开关机制本身：临时给传话加一个没打开的开关，它就不进候选，由下一个补上
	var e := Profile.entry("poison01", sid("poison01", "传话"))
	e["requires"] = ["测试开关"]
	ok(p.candidates("poison01") == [sid("poison01", "吐息"), sid("poison01", "众口")], "没实现的技能不进候选")
	e.erase("requires")

# ---------------------------------------------------------------- 结算（第 3.3、3.4 节）
func test_settle_sortie_rules() -> void:
	full_pools()
	var p := Profile.create(TMP)
	var res := p.settle(run_with({"fire01": 2, "poison01": 0, "water01": 1}), "be")
	ok(res["fire01"]["sortie"] and res["fire01"]["unlocks"] == 1, "上场过 = 出征一次，BE 也结算")
	ok(not res["poison01"]["sortie"], "带了但没上场不算")
	ok(p.member("fire01")["sorties"] == 1 and p.member("poison01")["sorties"] == 0, "出征次数")
	ok(p.member("poison01")["stats"]["runs_brought"] == 1, "没上场也记统计")
	ok(p.bubble("fire01") == "unlock", "有待领取的显示 !")
	ok(p.member("elec01")["last_run"]["brought"] == false, "没带的怪物 last_run 清空")
	var p2 := Profile.create(TMP)
	var r2 := p2.settle(run_with({"fire01": 1}, false), "abandon")
	ok(not r2["fire01"]["sortie"] and p2.member("fire01")["pending_unlocks"] == 0, "没打完第 1 个房间就放弃：不结算")
	var r3 := p2.settle(run_with({"fire01": 1}, true), "abandon")
	ok(r3["fire01"]["sortie"], "打完第 1 个房间再放弃：结算")
	ok(p2.runs_done == 2, "局数累计")

func test_settle_catchup() -> void:
	full_pools()
	var p := Profile.create(TMP)
	# 其他三只都到 7 个，火01 还是 4 个 → 落后 3 ≥ 2，一次解锁 2 个（D69：初始怪物也适用）
	for k in ["poison01", "water01", "elec01"]:
		p.member(k)["unlocked"] += p.remaining(k).slice(0, 3)
	var res := p.settle(run_with({"fire01": 1, "poison01": 1}), "clear")
	ok(res["fire01"]["unlocks"] == 2, "落后的解锁 2 个")
	ok(res["poison01"]["unlocks"] == 1, "不落后的解锁 1 个")
	# 差距小于 2：恢复 1 个
	var q := Profile.create(TMP)
	for k in ["poison01", "water01", "elec01"]:
		q.member(k)["unlocked"] += q.remaining(k).slice(0, 1)
	ok(q.settle(run_with({"fire01": 1}), "clear")["fire01"]["unlocks"] == 1, "差 1 个不追赶")

func test_settle_epilogues() -> void:
	var p := Profile.create(TMP)
	# 让毒01 只剩 1 个可解锁
	var rest: Array = p.remaining("poison01")
	p.member("poison01")["unlocked"] += rest.slice(0, rest.size() - 1)
	var last: String = rest[-1]
	var r := p.settle(run_with({"poison01": 1}), "clear")
	ok(r["poison01"]["unlocks"] == 1 and r["poison01"]["epilogues"] == 0, "还有技能时给解锁")
	r = p.settle(run_with({"poison01": 1}), "clear")
	ok(r["poison01"]["unlocks"] == 0 and r["poison01"]["epilogues"] == 1, "待领的已经占满池子：改给尾声")
	ok(p.claim_unlock("poison01", last) >= 1, "领最后一个")
	ok(p.claim_epilogue("poison01") == 1, "播第 1 段尾声")
	for i in 5: p.settle(run_with({"poison01": 1}), "clear")
	ok(p.member("poison01")["pending_epilogues"] == 2, "尾声最多 3 段（已播 1 段）")
	ok(p.pending("poison01") == 2 and p.any_pending(), "待领取计数")

# ---------------------------------------------------------------- 存档
func test_save_load_roundtrip() -> void:
	var p := Profile.create(TMP)
	p.settle(run_with({"fire01": 1}), "clear")
	p.claim_unlock("fire01", p.candidates("fire01")[0])
	p.set_active_preset("fire01", 1)
	ok(p.set_loadout("fire01", ["s_v9joxq", "s_001", "s_100", "s_etca1h"]), "改预设 2")
	ok(not p.set_loadout("fire01", ["s_001", "s_001"]), "重复的不行")
	ok(not p.set_loadout("fire01", ["s_c82874"]), "没解锁的不行")
	p.member("water01")["lore"]["intro_read"] = true
	p.save()
	var q := Profile.load_or_create(TMP)
	ok(q.unlocked("fire01") == p.unlocked("fire01"), "已解锁读回来一样")
	ok(q.member("fire01")["active_preset"] == 1 and q.loadout("fire01") == ["s_v9joxq", "s_001", "s_100", "s_etca1h"], "预设读回来一样")
	ok(q.member("fire01")["sorties"] is int and q.member("fire01")["sorties"] == 1, "数字读回来是整数")
	ok(q.bubble("water01") == "" and q.bubble("poison01") == "new", "气泡")
	ok(q.runs_done == 1, "局数读回来")
	# 坏数据：存档里有已经不存在的技能 / 怪物
	var d := q.to_dict()
	d["roster"]["fire01"]["unlocked"].append("s_不存在")
	d["roster"]["ghost"] = {"unlocked": []}
	var z := Profile.new()
	z.from_dict(d)
	ok(not z.unlocked("fire01").has("s_不存在") and not z.roster.has("ghost"), "清掉不存在的技能和怪物")

# ---------------------------------------------------------------- 配装在战斗里生效
func test_loadout_limits_skills() -> void:
	var s := GState.new(); s.w = 8; s.h = 8
	var u := s.add_unit("fire01", "hero", Vector2i(3, 3))
	u.loadout = Profile.expand("fire01", ["s_001", "s_v9joxq", "s_003", "s_etca1h"])
	var names: Array = Bot.skills_of(u).map(func(x): return x["name"])
	ok(names == ["火蛾", "重击", "吸火", "恐惧"], "只给配装里的主动技能：%s" % [names])
	u.rage = 2
	names = Bot.skills_of(u).map(func(x): return x["name"])
	ok(names.has("扑火") and not names.has("火蛾"), "狂怒时附属的扑火跟着吸火来")
	var free := s.add_unit("fire01", "hero", Vector2i(5, 5))
	ok(Bot.skills_of(free).size() == 7, "没有配装 = 全部主动技能（开发试玩、测试；含垂灯、趋光），实际 %d" % Bot.skills_of(free).size())

func test_passive_can_be_unequipped() -> void:
	var s := GState.new(); s.w = 8; s.h = 8; s.heart = 6
	var with_lamp := s.add_unit("fire01", "hero", Vector2i(1, 1))
	with_lamp.loadout = Profile.expand("fire01", Profile.starter_ids("fire01"))
	var no_lamp := s.add_unit("fire01", "hero", Vector2i(5, 5))
	no_lamp.loadout = Profile.expand("fire01", ["s_001", "s_v9joxq", "s_003", "s_etca1h"])
	var r := Rules.new(s)
	r.damage(with_lamp, 2, "爆炸")
	r.damage(no_lamp, 2, "爆炸")
	ok(with_lamp.hp == with_lamp.max_hp, "带灯下：免疫爆炸")
	ok(no_lamp.hp == no_lamp.max_hp - 2, "没带灯下：爆炸照样伤")
	r.add_burn(no_lamp, 2)
	ok(no_lamp.burn == 2, "没带灯下会被点燃")
	var e1 := s.add_unit("elec01", "hero", Vector2i(3, 0))
	e1.loadout = Profile.expand("elec01", ["s_011", "s_012", "s_013", "s_cug87s"])
	ok(not r.conductor(e1) if r.has_method("conductor") else not Rules.unit_has_prop(e1, "conductor"), "没带超导体就不是导体")
	var e2 := s.add_unit("elec01", "hero", Vector2i(6, 0))
	ok(Rules.unit_has_prop(e2, "conductor") and Rules.unit_immune(e2, "电"), "敌人和测试单位（没有配装）照旧")
	var p1 := s.add_unit("poison01", "hero", Vector2i(0, 7))
	p1.loadout = Profile.expand("poison01", ["s_005", "s_gbsjuf", "s_007", "s_006"])
	p1.poison = 3
	ok(p1.move_range() == p1.move, "没带噤声：中毒不加移动")
	var p2 := s.add_unit("poison01", "hero", Vector2i(7, 7))
	p2.poison = 3
	ok(p2.move_range() == p2.move + 3, "带噤声：每层中毒 +1 移动")
	# 克隆（预览）保留配装
	ok(s.clone().unit(no_lamp.uid).loadout == no_lamp.loadout, "克隆保留配装")

# ---------------------------------------------------------------- 全队检查（第 2.4 节）
func test_sortie_check() -> void:
	var p := Profile.create(TMP)
	var team := {}
	for k in p.kinds(): team[k] = p.loadout(k)
	var hc := SortieCheck.heart_curve(team)
	ok(hc["free"] + hc[1] + hc[2] + hc[3] == 12, "四只各 3 个非被动技能：%s" % [hc])
	ok(hc[3] == 4, "起始配装 4 个 3 心力大招")
	var w := SortieCheck.warnings(team, p)
	ok(w.has("大招很多：每轮只回 2 点心力"), "大招太多警告：%s" % [w])
	ok(not w.any(func(x): return x.contains("没带")), "带齐保护被动就不警告")
	var cov := SortieCheck.coverage(team)
	var by := {}
	for c in cov: by[c["name"]] = c["mark"]
	ok(by.get("灭火", 0) == 2, "火 + 水 → 灭火 ●")
	ok(by.get("导电", 0) == 2, "水 + 电 → 导电 ●")
	ok(by.get("乌云", 0) == 2, "积雨云 + 电攻 → 乌云 ●")
	ok(cov[0]["mark"] >= cov[cov.size() - 1]["mark"], "按 ● ◐ ○ 排序")
	team["fire01"] = ["s_001", "s_003", "s_etca1h", "s_v9joxq"]
	p.member("fire01")["unlocked"].append("s_v9joxq")
	w = SortieCheck.warnings(team, p)
	ok(w.has("天蛾人没带灯下：自己的火和爆炸也会伤到它"), "没带保护被动的警告")
	var solo := {"water01": ["s_103", "s_009", "s_010", "s_008"]}
	ok(not SortieCheck.warnings(solo, p).any(func(x): return x.contains("没有免费技能")), "水弹是免费技能")
	var lazy := {"water01": ["s_103", "s_009", "s_010"]}
	ok(SortieCheck.warnings(lazy, p).has("溺水童灵没有免费技能：心力不够时可能没事做"), "没有免费技能的警告")

# ---------------------------------------------------------------- 策划案 20：打败 Boss，新怪物入住
func test_boss_unlocks_monsters() -> void:
	var p := Profile.create(TMP)
	ok(not p.roster.has("frost01") and not p.roster.has("wax01"), "新存档只有初始怪物")
	ok(Profile.locked_pool().has("frost01") and Profile.locked_pool().has("wax01"), "冰柜雪人、烛泪在可解锁名单里")
	ok(Profile.unlock_text("frost01").contains("厨房"), "画墙提示写房子名：%s" % Profile.unlock_text("frost01"))
	var got := p.beat_boss("nursery", "boss_bed")
	ok(not got.has("frost01"), "打败儿童房的 Boss 不解锁冰柜雪人")
	got = p.beat_boss("kitchen", "boss_stove")
	ok(got == ["frost01"] and p.roster.has("frost01"), "打败厨房的 Boss：冰柜雪人入住")
	ok(p.unlocked("frost01").size() == 4 and not p.member("frost01")["starter"], "新怪物带着 4 个起始技能入住，不是初始怪物")
	ok(p.beat_boss("kitchen", "boss_stove").is_empty(), "同一个 Boss 再打一次不会重复入住")
	p.beat_boss("attic", "boss_trunk")
	ok(p.roster.has("wax01"), "打败阁楼的 Boss：烛泪入住")
	p.save()
	var q := Profile.load_or_create(TMP)
	ok(q.roster.has("frost01") and q.beaten.get("kitchen", []) == ["boss_stove"], "打败过的 Boss 和新怪物存进存档")
	ok(q.kinds().slice(0, 4) == ["fire01", "poison01", "water01", "elec01"], "初始怪物排在前面")
	# 落后追赶：新怪物第一次有效出征解锁 2 个
	var r := {"members": {"frost01": {"battles": 2}, "fire01": {"battles": 2}}, "room1_cleared": true}
	for k in ["fire01", "poison01", "water01", "elec01"]:
		for i in 3:
			var c := q.candidates(k)
			if c.size(): q.member(k)["unlocked"].append(c[0])
	var res := q.settle(r, "be")
	ok(res["frost01"]["unlocks"] == 2, "新怪物落后：一次解锁 2 个")
	var d := q.to_dict()
	d["beaten"] = {"kitchen": ["boss_stove"]}
	d["roster"].erase("frost01")
	var q2 := Profile.new()
	q2.from_dict(d)
	ok(q2.roster.has("frost01"), "读档时按打败过的 Boss 补上入住（数据改过的情况）")
