extends Node
## 走廊界面截图（自查用）：选门、任务卡、噩梦卡、Boss、奖励、结算、首领战。
## 运行：xvfb-run -a -s "-screen 0 1600x900x24" godot --path Game/godot --rendering-driver opengl3 res://tests/run_shots.tscn
## 输出到 Game/_shots/run_*.png

const SAVE := "user://shots_profile.json"
var dir := ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	go.call_deferred()

func shot(nm: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("run_%s.png" % nm))
	print("SHOT ", nm)

func go() -> void:
	dir = ProjectSettings.globalize_path("res://").path_join("../_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	RunSave.path = "user://shots_run.json"
	Meta.profile = Profile.create(SAVE)
	Meta.profile.runs_done = 3
	var team: Array = Meta.profile.kinds()
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	Meta.start_run(team, lo)
	var run := RunState.current
	run.relics = []
	run.add("r_ember"); run.add("r_tooth_coin")
	tree.current_scene = null
	tree.change_scene_to_file(Meta.RUN)
	await tree.scene_changed
	var cor = tree.current_scene
	await shot("1_doors")
	Expedition.choose_door(run, 0)
	cor.refresh()
	await shot("2_cards")
	# 事件：蓝色选项、选怪物、结果、带修正的任务卡
	var nodes := Expedition.layout_nodes(run)
	run.node_index = nodes.find("event")
	run.phase = "event"
	run.event = "ev_music_box"
	run.gold = 20
	cor.refresh()
	await shot("e1_event")
	run.event = "ev_under_bed"
	cor.event_pick = {"opt": "B"}
	cor.refresh()
	await shot("e2_event_pick")
	cor._choose_event("D", "")
	await shot("e3_event_result")
	cor.event_report = {}
	cor.refresh()
	await shot("e4_cards_mods")
	# 新事件：带插画、炸弹雨、遗物三选一
	run.phase = "event"
	run.event = "ev_air_raid"
	run.mods_next = []
	cor.refresh()
	await shot("e5_air_raid")
	cor._choose_event("A", "")
	await shot("e6_air_raid_result")
	cor.event_report = {}
	cor.refresh()
	await shot("e7_cards_bombs")
	run.phase = "event"
	run.event = "ev_fireworks"
	run.mods_next = []
	cor.refresh()
	await shot("e8_fireworks")
	# 遗物三选一（36 §4）、升级、招募
	run.pending = [{"kind": "relic", "ids": ["r_ember", "r_tooth_coin", "r_matchbox"], "title": "选一件遗物", "sub": "也可以跳过"}]
	run.relics = ["r_tooth_coin"]
	cor.refresh()
	await shot("r1_relic_pick")
	cor.hud.clear_overlay()
	cor.hud.relic_chosen.emit("")
	await get_tree().process_frame
	run.relics = ["r_ember", "r_tooth_coin"]
	run.pending = [{"kind": "levelup", "unit": team[0], "ids": ["hp", "move", "shield"], "title": "%s 升到 2 级" % HUD.HERO_NAME.get(team[0], team[0]), "sub": "选一样"}]
	cor.refresh()
	await shot("r2_levelup")
	run.pending = [{"kind": "recruit", "ids": ["frost01", "wax01"], "title": "谁跟你们走？", "sub": "选一只加入这一局"}]
	cor.refresh()
	await shot("r3_recruit")
	run.pending = []
	# 第三场：噩梦
	run.node_index = nodes.find("battle_nm")
	Expedition.enter_node(run)
	cor.refresh()
	await shot("3_nightmare")
	# 商店
	run.node_index = nodes.find("shop")
	run.gold = 160
	run.scars = {"fire01": 1}
	run.room()["mod"] = "stingy"
	Expedition.enter_node(run)
	cor.refresh()
	await shot("s1_shop")
	RunShop.buy(run, 0)
	cor.refresh()
	await shot("s2_shop_bought")
	run.node_index = nodes.find("boss")
	Expedition.enter_node(run)
	cor.refresh()
	await shot("4_boss")
	# 第 3 个房间的门
	run.room_index = 1
	run.rooms.append({"type": "bathroom", "mod": "damp", "bias": "calm", "result": "clear", "downs": 0})
	run.rooms[0]["result"] = "clear"
	Expedition.offer_doors(run)
	cor.refresh()
	await shot("5_doors3")
	Expedition.choose_door(run, 0)
	run.node_index = Expedition.layout_nodes(run).find("boss")
	Expedition.enter_node(run)
	cor.refresh()
	await get_tree().create_timer(0.3).timeout
	cor._go_battle()
	await tree.scene_changed
	var game = tree.current_scene
	await shot("6_select")
	game.hud.clear_overlay()
	game.hud.heroes_chosen.emit(run.team.slice(0, 3))
	await get_tree().create_timer(6.0).timeout
	await shot("7_boss_battle")
	var w = game.s.alive_units("hero")[0]
	Rules.new(game.s).damage(w, 99, "测试")
	await game._check_end()
	for e in game.s.units.filter(func(u): return u.boss): Rules.new(game.s).damage(e, 99, "测试")
	await game._check_end()
	await get_tree().create_timer(2.0).timeout
	await shot("8_result")
	game.hud.clear_overlay()
	game._on_result("corridor")
	await tree.scene_changed
	await get_tree().create_timer(0.5).timeout
	await shot("9_reward")
	cor = tree.current_scene
	cor.hud.clear_overlay()
	Expedition.finish(run, "clear")
	run.pending = []
	cor.refresh()
	await shot("10_end")
	# 退出游戏以后回到安全屋：问要不要继续
	run.phase = "doors"
	RunSave.save(run.to_dict(), Meta.run)
	Meta.run = {}
	RunState.current = null
	tree.change_scene_to_file(Meta.SAFEHOUSE)
	await tree.scene_changed
	await get_tree().create_timer(1.0).timeout
	await shot("11_resume")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	RunSave.clear()
	tree.quit()
