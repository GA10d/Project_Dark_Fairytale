extends Node
## 长夜（32）的走廊截图（自查用）：顶栏的长夜角标、最高一级通关的结局页。
## 运行：xvfb-run -a -s "-screen 0 1600x900x24" godot --path Game/godot --rendering-driver opengl3 res://tests/asc_shots.tscn
## 输出到 Game/_shots/asc_*.png

const SAVE := "user://asc_shots_profile.json"
var dir := ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	go.call_deferred()

func shot(nm: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("asc_%s.png" % nm))
	print("SHOT ", nm)

func go() -> void:
	dir = ProjectSettings.globalize_path("res://").path_join("../_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	RunSave.path = "user://asc_shots_run.json"
	Meta.profile = Profile.create(SAVE)
	Meta.profile.runs_done = 12
	Meta.profile.asc_top = 11
	Meta.profile.asc_pick = 12
	var team: Array = Meta.profile.kinds()
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	Meta.start_run(team, lo)
	var run := RunState.current
	tree.current_scene = null
	tree.change_scene_to_file(Meta.RUN)
	await tree.scene_changed
	var cor = tree.current_scene
	Expedition.choose_door(run, 0)
	cor.refresh()
	await shot("corridor")
	run.stats["battles"] = 16; run.stats["wins"] = 16
	Expedition.finish(run, "clear")
	cor.refresh()
	await shot("ending")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	tree.quit()
