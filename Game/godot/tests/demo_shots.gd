extends Node
## 前后对比演示的截图（策划案 39）：战后遗物三选一、升级三选一（强化 / 升级卡）、商店悬停遗物。
## 运行：xvfb-run -a -s "-screen 0 1600x900x24" godot --path Game/godot --rendering-driver opengl3 res://tests/demo_shots.tscn
## 输出到 Game/_shots/demo_*.png

const SAVE := "user://demo_shots_profile.json"
var dir := ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	go.call_deferred()

func shot(nm: String, wait := 1.6) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("demo_%s.png" % nm))
	print("SHOT ", nm)

func go() -> void:
	dir = ProjectSettings.globalize_path("res://").path_join("../_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	RunSave.path = "user://demo_shots_run.json"
	Meta.profile = Profile.create(SAVE)
	Meta.profile.runs_done = 3
	var team: Array = Meta.profile.kinds()
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	Meta.start_run(team, lo)
	var run := RunState.current
	run.relics = ["r_tooth_coin"]
	tree.current_scene = null
	tree.change_scene_to_file(Meta.RUN)
	await tree.scene_changed
	var cor = tree.current_scene
	Expedition.choose_door(run, 0)
	run.pending = [{"kind": "relic", "ids": ["r_ember", "r_wet_finger", "r_matchbox"], "title": "选一件遗物", "sub": "也可以跳过"}]
	cor.refresh()
	await shot("1_relic_pick")
	cor.hud.clear_overlay()
	cor.hud.relic_chosen.emit("")
	await get_tree().process_frame
	run.pending = [{"kind": "levelup", "unit": "fire01", "ids": ["boost:火蛾", "up:火蛾", "hp"], "title": "天蛾人 升到 2 级", "sub": "选一样"}]
	cor.refresh()
	await shot("2_levelup")
	run.pending = []
	var nodes := Expedition.layout_nodes(run)
	run.node_index = nodes.find("shop")
	run.gold = 160
	Expedition.enter_node(run)
	cor.refresh()
	await get_tree().create_timer(0.5).timeout
	cor._relic_detail(str(run.shop["slots"][0]["id"]))
	await shot("3_shop_hover")
	tree.quit()
