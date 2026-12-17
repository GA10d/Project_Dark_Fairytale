extends Node
## 请战、羁绊、升级的界面截图（自查用，策划案 21）：羁绊事件、走廊队伍栏、升级三选一、挑人界面的请战气泡。
## 运行：xvfb-run -a -s "-screen 0 1600x900x24" godot --path Game/godot --rendering-driver opengl3 res://tests/bond_shots.tscn
## 输出到 Game/_shots/bond_*.png

const SAVE := "user://shots_profile.json"
var dir := ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	go.call_deferred()

func shot(nm: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("bond_%s.png" % nm))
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
	tree.current_scene = null
	tree.change_scene_to_file(Meta.RUN)
	await tree.scene_changed
	var cor = tree.current_scene
	Expedition.choose_door(run, 0)
	# 羁绊事件：雷雨夜（结恋人）
	run.node_index = Expedition.layout_nodes(run).find("event")
	run.phase = "event"
	run.event = "ev_bond_thunder"
	cor.refresh()
	await shot("1_event_thunder")
	cor._choose_event("A", "")
	await shot("2_event_result")
	cor.event_report = {}
	# 夜校（师徒）
	run.phase = "event"
	run.event = "ev_bond_lesson"
	cor.refresh()
	await shot("3_event_lesson")
	cor._choose_event("A", "")
	cor.event_report = {}
	# 升级三选一 + 队伍栏的等级、羁绊图标
	run.pending = []
	Bonds.add_xp(run, run.team[0], 7)
	cor.refresh()
	await shot("4_levelup")
	Expedition.take_pending(run, "hp")
	run.pending = []
	# 挑人界面：找一个有人请战的种子，请战的怪物带伤痕（不服输）
	var sd := run.seed_value
	run.node_index = Expedition.layout_nodes(run).find("boss")
	for i in 2000:
		run.seed_value = sd + i
		var v := Bonds.volunteer(run)
		if v.is_empty(): continue
		run.scars[v["kind"]] = 2
		if Bonds.volunteer(run).get("type", "") == "stubborn": break
		run.scars.erase(v["kind"])
	print("VOLUNTEER ", Bonds.volunteer(run))
	Expedition.enter_node(run)
	cor.refresh()
	await get_tree().create_timer(0.3).timeout
	cor._go_battle()
	await tree.scene_changed
	await shot("5_select_volunteer")
	get_tree().quit()
