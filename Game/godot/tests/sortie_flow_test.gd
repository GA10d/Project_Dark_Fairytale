extends Node
## 端到端：安全屋 → 出征 → 战斗里的配装生效 → 战斗结束回家 → 结算 → 破晓 → 解锁仪式。
## 运行：Godot --path Game/godot res://tests/sortie_flow_test.tscn -- --profile=user://flow_test_profile.json
## （不传 --profile 时也会自己换成测试存档，不碰玩家的存档）

const SAVE := "user://flow_test_profile.json"

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	run.call_deferred()

func check(condition: bool, message: String) -> bool:
	if not condition:
		push_error("SORTIE_FLOW_TEST FAIL: " + message)
		print("SORTIE_FLOW_RESULT FAIL")
		get_tree().quit(1)
	return condition

func run() -> void:
	var tree := get_tree()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	RunSave.path = "user://flow_test_run.json"     # 局内存档也不碰玩家的
	RunSave.clear()
	Meta.profile = Profile.create(SAVE)
	Meta.run = {}
	Meta.last_settle = {}
	tree.current_scene = null
	tree.change_scene_to_file(Meta.SAFEHOUSE)
	await tree.scene_changed
	var home = tree.current_scene
	await tree.create_timer(0.5).timeout
	if not check(home.views.size() == 4, "四只怪物都在屋里"): return
	if not check(Meta.profile.bubble("fire01") == "new", "第一次进屋显示'新'"): return
	# 第一次出征：名册 4 只、每只 4 个技能 → 直接到全队检查
	home.activate({"id": "door"})
	await tree.process_frame
	if not check(home.ui.is_modal(), "点门打开出征流程"): return
	# 改一下火01 的配装：不带灯下，带重击（假装已经解锁了重击）
	Meta.profile.member("fire01")["unlocked"].append("s_v9joxq")
	var team: Array = Meta.profile.kinds()
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	lo["fire01"] = ["s_001", "s_v9joxq", "s_003", "s_etca1h"]
	home.ui.close_modal(false)
	home.ui.depart.emit(team, lo)
	await tree.scene_changed
	# 出发 → 梦的走廊（14）：第一次的门（第一局写死的流程 1 扇）
	var cor = tree.current_scene
	await tree.process_frame
	var run := RunState.current
	if not check(Meta.in_run() and run.expedition and run.phase == "doors", "出发后进走廊选门"): return
	var calm0 := Expedition.calm_start({"houses_beaten": Meta.profile.houses_beaten()})
	var doors0 := 1 if not Expedition.script_room(run, 0).is_empty() else 2      # 第一局写死的流程（36）只开 1 扇门
	if not check(run.door_offer.size() == doors0 and run.calm == calm0 and run.gold == 30, "第一次 %d 扇门，开局安稳度（%d），30 金" % [doors0, calm0]): return
	if not check(run.first_run, "账号第一局"): return
	Expedition.choose_door(run, 0)
	cor.refresh()
	await tree.process_frame
	if not check(run.phase == "cards" and run.card_offer.size() == 1, "第一局第一场只有一张卡"): return
	Expedition.choose_card(run, 0)
	var card := run.card
	cor._go_battle()
	await tree.scene_changed
	var game = tree.current_scene
	if not check(game.phase == "select" and game.exp_L.get("id", "") == card["map"], "选卡后进入这张卡的地图选人"): return
	if not check(game.hero_kinds.size() == 3, "默认带前 3 只"): return
	if not check(Meta.profile.preset("fire01")["skills"] == lo["fire01"], "出发时的配置存进预设"): return
	game.hud.heroes_chosen.emit(["fire01", "water01", "elec01"])
	await tree.process_frame
	var fire = game.s.alive_units("hero").filter(func(u): return u.kind == "fire01")[0]
	var names: Array = Bot.skills_of(fire).map(func(x): return x["name"])
	if not check(names == ["火蛾", "重击", "吸火", "恐惧"], "战斗里只能用配装里的技能：%s" % [names]): return
	if not check(not Rules.unit_immune(fire, "爆炸"), "没带灯下：不免疫爆炸"): return
	if not check(Meta.run["members"]["fire01"]["battles"] == 1 and Meta.run["members"]["poison01"]["battles"] == 0, "上场记一场"): return
	if not check(game.s.alive_units("enemy").size() == card["enemies"].size(), "卡上的开局敌人都在"): return
	# 一只怪物倒地：实时扣 1 点安稳度
	var water = game.s.alive_units("hero").filter(func(u): return u.kind == "water01")[0]
	Rules.new(game.s).damage(water, 99, "测试")
	await game._check_end()
	if not check(run.calm == calm0 - 1, "倒地实时扣安稳度（%d）" % run.calm): return
	# 直接判赢：基础金入账，往前走一个节点
	var g0 := run.gold
	await game._finish(true)
	# 基础金按卡上写的算：房间修正会改它（摇篮曲 −5、噩梦渗入 +10），这一局的门是随机的
	if not check(int(card["base_gold"]) > 0 and run.gold >= g0 + int(card["base_gold"]) and run.node_index == 1 and run.phase == "cards", \
		"赢了：拿到卡上的基础金（%d），下一个节点选卡（金 %d → %d，%s）" % [card["base_gold"], g0, run.gold, run.phase]): return
	if not check(not Meta.run["room1_cleared"], "第 1 个房间还没打完"): return
	game.hud.clear_overlay()
	game._on_result("corridor")
	await tree.scene_changed
	cor = tree.current_scene
	await tree.process_frame
	if not check(cor.run == run and run.card_offer.size() == 2, "回到走廊，第二场两张卡"): return
	if not check(run.party == ["fire01", "water01", "elec01"], "记住上一场上场的三只"): return
	# 安稳度归零：BE → 结算页 → 回家
	Expedition.lose_calm(run, 99)
	cor.refresh()
	await tree.process_frame
	if not check(run.phase == "end" and run.result == "be", "安稳度归零 = BE，显示结算"): return
	Meta.end_run(run.result)
	await tree.scene_changed
	home = tree.current_scene
	await tree.create_timer(0.3).timeout
	var p: Profile = Meta.profile
	if not check(not Meta.in_run(), "回家后这一局结束"): return
	if not check(RunState.current == null, "回家后遗物清空"): return
	if not check(p.member("fire01")["sorties"] == 1 and p.member("poison01")["sorties"] == 0, "上场的算出征，没上场的不算"): return
	if not check(p.member("fire01")["pending_unlocks"] == 1, "火01 待领取 1 次解锁"): return
	if not check(home.dawn and home.ui.is_modal(), "破晓 + 结算面板"): return
	if not check(FileAccess.file_exists(SAVE), "结算后写了存档"): return
	home.ui.close_modal()
	# 点火01：直接进解锁仪式
	home.focus_monster("fire01")
	await tree.process_frame
	var before: int = p.unlocked("fire01").size()
	var cands: Array = p.candidates("fire01")
	if not check(cands.size() >= 1, "有候选"): return
	p.claim_unlock("fire01", cands[0])
	if not check(p.unlocked("fire01").size() == before + 1 and p.pending("fire01") == 0, "领到一个新技能"): return
	var q := Profile.load_or_create(SAVE)
	if not check(q.member("fire01")["sorties"] == 1, "存档读回来一致"): return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	RunSave.clear()
	print("SORTIE_FLOW_RESULT PASS")
	tree.quit()
