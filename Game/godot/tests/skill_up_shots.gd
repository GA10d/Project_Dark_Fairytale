extends Node
## 技能强化和升级的界面截图（自查用，策划案 23）：升级三选一（强化 / 升级 / 属性）、商店的"重修"。
## 运行：xvfb-run -a -s "-screen 0 1600x900x24" godot --path Game/godot --rendering-driver opengl3 res://tests/skill_up_shots.tscn
## 输出到 Game/_shots/skillup_*.png

const SAVE := "user://shots_profile.json"
var dir := ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	go.call_deferred()

func shot(nm: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("skillup_%s.png" % nm))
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
	run.pending = []
	var i := 0
	for k in run.team:
		run.pending = []
		Bonds.add_xp(run, k, 7)
		cor.refresh()
		await shot("%d_levelup_%s" % [i, k])
		Expedition.take_pending(run, run.pending[0]["ids"][1] if run.pending.size() else "")
		i += 1
	# 商店：重修
	run.pending = []
	run.gold = 120
	run.node_index = Expedition.layout_nodes(run).find("shop")
	Expedition.enter_node(run)
	cor.refresh()
	await shot("9_shop_respec")
	RunShop.respec(run)
	cor.refresh()
	await shot("9b_after_respec")
	get_tree().quit()
