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
	# 第三场：噩梦
	run.node_index = 2
	Expedition.enter_node(run)
	cor.refresh()
	await shot("3_nightmare")
	run.node_index = 3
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
	run.node_index = 3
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	tree.quit()
