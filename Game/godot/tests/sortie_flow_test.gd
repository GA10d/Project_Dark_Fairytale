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
	var game = tree.current_scene
	if not check(Meta.in_run() and game.phase == "select", "出发后进入第一个房间的选人"): return
	if not check(game.level_i == 0 and game.hero_kinds.size() == 3, "默认带前 3 只"): return
	if not check(Meta.profile.preset("fire01")["skills"] == lo["fire01"], "出发时的配置存进预设"): return
	game.hud.heroes_chosen.emit(["fire01", "water01", "elec01"])
	await tree.process_frame
	var fire = game.s.alive_units("hero").filter(func(u): return u.kind == "fire01")[0]
	var names: Array = Bot.skills_of(fire).map(func(x): return x["name"])
	if not check(names == ["火蛾", "重击", "吸火", "恐惧"], "战斗里只能用配装里的技能：%s" % [names]): return
	if not check(not Rules.unit_immune(fire, "爆炸"), "没带灯下：不免疫爆炸"): return
	if not check(Meta.run["members"]["fire01"]["battles"] == 1 and Meta.run["members"]["poison01"]["battles"] == 0, "上场记一场"): return
	# 打赢第一个房间（直接判定），然后在第二个房间输掉并回家
	for e in game.s.alive_units("enemy"): e.alive = false
	game.s.pending_spawns = []
	await game._finish(true)
	if not check(Meta.run["room1_cleared"], "打赢第 1 个房间记下来"): return
	game.hud.clear_overlay()
	game._on_result("next")
	# 打赢房间先弹遗物三选一（13 §3.1）：选第一件带走
	if not check(game.hud.last_offer.size() > 0, "打赢房间后弹出遗物三选一"): return
	var picked: String = game.hud.last_offer[0]
	game.hud.clear_overlay()
	game.hud.relic_chosen.emit(picked)
	await tree.process_frame
	if not check(RunState.current.relics == [picked], "拿到的遗物记进这一局"): return
	if not check(game.level_i == 1 and game.phase == "select", "下一夜"): return
	game._on_result("be")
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
	print("SORTIE_FLOW_RESULT PASS")
	tree.quit()
