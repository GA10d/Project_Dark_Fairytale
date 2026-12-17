extends Node
## 开局站位截图（策划案 27，自查用）：任务卡上的站位、被包围的布阵、遭到突袭。走真的一局流程（任务卡 → 挑人 → 布阵）。
## 运行：xvfb-run -a -s "-screen 0 1600x900x24" godot --path Game/godot --rendering-driver opengl3 res://tests/deploy_shots.tscn
## 输出到 Game/_shots/deploy_*.png

const SAVE := "user://deploy_shots_profile.json"
var dir := ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	go.call_deferred()

func shot(nm: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("deploy_%s.png" % nm))
	print("SHOT ", nm)

func _run(card_map: String, goal: Dictionary, room: int, mods := []) -> RunState:
	Meta.profile = Profile.create(SAVE)
	Meta.profile.runs_done = 3
	var team: Array = Meta.profile.kinds()
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	Meta.start_run(team, lo)
	var run := RunState.current
	Expedition.choose_door(run, 0)
	run.rooms[0]["type"] = Expedition.TEMPLATES[card_map]["room_type"]
	run.room_index = room
	while run.rooms.size() <= room: run.rooms.append(run.rooms[0].duplicate(true))
	run.mods_next = mods
	var a := Expedition.build_card(run, card_map, goal, 0, false)
	var b := Expedition.build_card(run, "nur_03" if card_map != "nur_03" else "nur_05", {"type": "sweep"}, 1, false)
	run.card_offer = [a, b]
	run.phase = "cards"
	return run

func _battle(run: RunState, nm: String, deploy: bool) -> void:
	var tree := get_tree()
	Expedition.choose_card(run, 0)
	var cur := tree.current_scene
	if cur and cur != self: cur.queue_free()
	tree.current_scene = null
	tree.change_scene_to_file("res://scenes/main.tscn")
	await tree.scene_changed
	var game = tree.current_scene
	for i in 50:
		if game.phase == "select": break
		await tree.create_timer(0.1).timeout
	await tree.create_timer(0.5).timeout
	game.hud.clear_overlay()
	game.hud.heroes_chosen.emit(Array(run.team).slice(0, 3))
	for i in 100:
		if game.phase == ("deploy" if deploy else "player"): break
		await tree.create_timer(0.1).timeout
	await tree.create_timer(1.8).timeout
	if deploy:
		var hs: Array = game.s.alive_units("hero")
		game._deploy_pick(hs[0].uid)
		await shot(nm)
		game._end_turn()
		for i in 100:
			if game.phase == "player": break
			await tree.create_timer(0.1).timeout
		await tree.create_timer(1.0).timeout
		await shot(nm + "_fight")
	else:
		await shot(nm)

func go() -> void:
	dir = ProjectSettings.globalize_path("res://").path_join("../_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	RunSave.path = "user://deploy_shots_run.json"
	# 1 任务卡：被包围的图 + 一张突袭的卡
	var run := _run("kit_10", {"type": "survive", "rounds": 5}, 1)
	var amb := _run("nur_05", {"type": "sweep"}, 1, [{"op": "formation", "v": "ambush", "src": "门缝下的脚步声"}])
	run.card_offer = [run.card_offer[0], amb.card_offer[0]]
	RunState.current = run
	tree.current_scene = null
	tree.change_scene_to_file(Meta.RUN)
	await tree.scene_changed
	await shot("1_cards")
	if OS.get_cmdline_user_args().has("cards"):
		tree.quit(); return
	# 2 被包围：厨房灶台中间
	await _battle(run, "2_center", true)
	# 3 守护 + 被包围：积木围城
	await _battle(_run("nur_10", {"type": "guard", "rounds": 5}, 1), "3_guard", true)
	# 4 列阵：两排
	await _battle(_run("bath_04", {"type": "sweep"}, 1), "4_line", false if OS.get_cmdline_user_args().has("quick") else true)
	# 5 遭到突袭
	await _battle(_run("nur_05", {"type": "sweep"}, 1, [{"op": "formation", "v": "ambush", "src": "测试"}]), "5_ambush", false)
	RunSave.clear()
	tree.quit()
