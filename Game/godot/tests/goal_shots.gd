extends Node
## 新主目标的战斗截图（自查用）：摧毁蛛丝茧、击杀逃跑者，各一张开局、一张打了一回合以后。
## 运行：xvfb-run -a -s "-screen 0 1600x900x24" godot --path Game/godot --rendering-driver opengl3 res://tests/goal_shots.tscn

const SAVE := "user://goal_shots_profile.json"
var dir := ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	go.call_deferred()

func shot(nm: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("goal_%s.png" % nm))
	print("SHOT ", nm)

func go() -> void:
	dir = ProjectSettings.globalize_path("res://").path_join("../_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	RunSave.path = "user://goal_shots_run.json"
	var tree := get_tree()
	Meta.profile = Profile.create(SAVE)
	Meta.profile.runs_done = 3
	var team: Array = Meta.profile.kinds()
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	Meta.start_run(team, lo)
	var run := RunState.current
	Expedition.choose_door(run, 0)
	tree.current_scene = null
	for gt in ["destroy", "assassinate"]:
		for tid in Expedition.TEMPLATES:
			var gs: Array = Expedition.TEMPLATES[tid].get("goals", []).filter(func(g): return g["type"] == gt)
			if gs.size():
				run.card = Expedition.build_card(run, tid, gs[0], 0, false)
				run.phase = "node"
				break
		tree.change_scene_to_file(Meta.BATTLE)
		await tree.scene_changed
		var game = tree.current_scene
		await get_tree().create_timer(0.5).timeout
		game.hud.clear_overlay()
		game.hud.heroes_chosen.emit(run.team.slice(0, 3))
		await get_tree().create_timer(7.0).timeout
		await shot(gt + "_1")
		game._end_turn()
		await get_tree().create_timer(9.0).timeout
		if gt == "assassinate":
			var f = game.s.units.filter(func(u): return u.flee)
			if f.size(): game.hud.show_info(f[0], "")
		await shot(gt + "_2")
	RunSave.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	tree.quit()
