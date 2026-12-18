extends Node
## 一局结束的回顾页（提前回家 / 孩子醒了 / 天亮了）不许把"回安全屋"挤出屏幕（店主反馈 2026-12-18：全屏看不到下面的按钮）。
## 造几种最挤的回顾页：走过很多房子、一大把遗物、长夜、六只怪物；按钮必须整个在画面里，走廊上的其他页面也一样。
## 运行：godot --headless --path Game/godot res://tests/recap_fit_test.tscn  [-- shots]，结果行 recap_fit_test: OK
## （带 shots 要在有显示的环境里跑：xvfb-run -a -s "-screen 0 1600x900x24" ... --rendering-driver opengl3）

var fails := 0
var shots := false

func _ready() -> void:
	go.call_deferred()

func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", msg)

func frames(n := 3) -> void:
	for i in n: await get_tree().process_frame

func shot(nm: String) -> void:
	if not shots: return
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://").path_join("../_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir.path_join("recap_%s.png" % nm))
	print("SHOT ", nm)

func find_button(root: Node, txt: String) -> Button:
	for ch in root.find_children("*", "Button", true, false):
		if ch is Button and ch.text == txt and ch.is_visible_in_tree(): return ch
	return null

## 页面上每个看得见的按钮都在画面里
func all_buttons_inside(cor: Control, what: String) -> void:
	var vr: Rect2 = cor.get_viewport().get_visible_rect().grow(0.5)
	var n := 0
	for b in cor.body.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree(): continue
		n += 1
		var r: Rect2 = b.get_global_rect()
		check(vr.encloses(r), "%s: button '%s' off screen %s (viewport %s)" % [what, b.get("text"), r, vr.size])

func make_run(team: Array) -> RunState:
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	Meta.start_run(team, lo)
	return RunState.current

func recap(cor: Control, run: RunState, nm: String, rooms: int, relics: int, result: String, asc: int) -> void:
	var types: Array = Expedition.ROOMS.keys()
	run.rooms = []
	for i in rooms:
		run.rooms.append({"type": types[i % types.size()], "mod": "", "bias": "calm", "result": "clear" if (i < rooms - 1 or result == "clear") else "", "downs": 0})
	run.room_index = rooms - 1
	run.relics = []
	var ids: Array = Relics.all_ids()
	for i in mini(relics, ids.size()): run.relics.append(ids[i])
	run.ascension = asc
	run.stats["wins"] = rooms * 3; run.stats["battles"] = rooms * 3
	run.stats["hand_kills"] = 38; run.stats["gold_earned"] = 290
	for i in mini(rooms, 3): run.beaten.append({"house": "kitchen", "boss": "", "noted": false})
	run.pending = []
	Expedition.finish(run, result)
	cor.refresh()
	await frames(6)
	var b := find_button(cor.body, "回安全屋")
	check(b != null, "%s: no 回安全屋 button" % nm)
	if b:
		var vr: Rect2 = cor.get_viewport().get_visible_rect()
		var r: Rect2 = b.get_global_rect()
		print("%s: button %s viewport %s col scale %.2f" % [nm, r, vr.size, b.get_global_transform().get_scale().x])
		check(vr.grow(0.5).encloses(r), "%s: 回安全屋 off screen %s" % [nm, r])
		check(r.size.y >= 40.0, "%s: 回安全屋 shrank too far (%.0f px tall)" % [nm, r.size.y])
	all_buttons_inside(cor, nm)
	# 顶栏（遗物一多）不许比屏幕宽，不然整页往右歪
	var tw: float = cor.top.get_combined_minimum_size().x + 72.0
	check(tw <= cor.get_viewport().get_visible_rect().size.x + 0.5, "%s: top bar wider than the screen (%.0f)" % [nm, tw])
	await shot(nm)

func go() -> void:
	shots = "shots" in OS.get_cmdline_user_args()
	var tree := get_tree()
	tree.root.size = Vector2i(1920, 1080)     # 店主的全屏（16:9，内容按 1600×900 等比放大）
	await frames(2)
	RunSave.path = "user://recap_fit_run.json"
	Meta.profile = Profile.create("user://recap_fit_profile.json")
	Meta.profile.runs_done = 3
	var team: Array = Meta.profile.kinds()
	var run := make_run(team)
	tree.current_scene = null
	tree.change_scene_to_file(Meta.RUN)
	await tree.scene_changed
	var cor = tree.current_scene
	await frames(4)
	# 店主截图那一局：第 3 个房间提前回家，9 件遗物，4 只怪物
	await recap(cor, run, "abandon_3rooms", 3, 9, "abandon", 0)
	# 走完一整夜、长夜 3、一大把遗物
	await recap(cor, run, "clear_full", 4, 30, "clear", 3)
	await recap(cor, run, "be_relics48", 5, 48, "be", 0)
	# 招来的怪物也在队里：六只
	var big: Array = team.duplicate()
	for k in HUD.HERO_NAME.keys():
		if big.size() >= 6: break
		if not k in big and ResourceLoader.exists("res://assets/portraits/%s.png" % k): big.append(k)
	run.team = big
	await recap(cor, run, "clear_team%d" % big.size(), 4, 30, "clear", 12)
	# 回到走廊：上面的进度点和下面的头像条要回来
	run.phase = "doors"; run.result = ""
	Expedition.offer_doors(run)
	cor.refresh()
	await frames(4)
	check(cor.track.visible and cor.team_row.visible, "track / team row hidden outside the recap")
	all_buttons_inside(cor, "doors")
	RunSave.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://recap_fit_profile.json"))
	print("recap_fit_test: ", "OK" if fails == 0 else "%d FAIL" % fails)
	tree.quit(1 if fails else 0)
