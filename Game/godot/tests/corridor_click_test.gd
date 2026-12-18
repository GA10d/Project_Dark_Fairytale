extends Node
## 走廊界面"按钮点得到"的回归测试（2026-12-18 店主：厨房第 3 个房间的任务卡"打开就卡死"）。
## 其实画面没卡：两张任务卡太高，主区域往下撑进了底下的队伍横排；那一排是整条宽的容器，挡住了鼠标，
## "接下这一夜"怎么点都没反应。以前的测试都是直接 pressed.emit()，绕过了鼠标，所以没发现。
## 这里用真的鼠标事件：把鼠标移到每个按钮中心，看鼠标下面是不是这个按钮；再看主区域有没有压到队伍横排。
## 场景：店主那一局（tests/fixtures/kitchen_cards_2026-12-18.json）+ 若干种子的每个房间的选门 / 任务卡 / 事件 / 商店 / 首领。
## 运行：Godot --headless --path Game/godot res://tests/corridor_click_test.tscn [-- 种子数=6]，结果行 CORRIDOR_CLICK_RESULT PASS

const FIXTURE := "res://tests/fixtures/kitchen_cards_2026-12-18.json"
const SAVE := "user://corridor_click_profile.json"
var fails := 0
var checked := 0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	go.call_deferred()

func check(ok: bool, msg: String) -> bool:
	if not ok:
		fails += 1
		print("  FAIL ", msg)
	return ok

func frames(n := 3) -> void:
	for i in n: await get_tree().process_frame

func buttons(root: Node) -> Array:
	var out := []
	var stack := [root]
	while stack.size():
		var n: Node = stack.pop_back()
		if n is BaseButton and (n as BaseButton).is_visible_in_tree() and not (n as BaseButton).disabled and (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			out.append(n)
		for c in n.get_children(): stack.append(c)
	return out

func hover(p: Vector2) -> Control:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	Input.parse_input_event(m)
	await frames(2)
	return get_viewport().gui_get_hovered_control()

## 当前画面：主区域每个按钮的中心都要点得到；主区域整页不能压到队伍横排
func check_screen(cor, tag: String) -> void:
	cor.refresh()
	await get_tree().create_timer(0.9).timeout     # 发牌动画放完
	var bs := buttons(cor.body)
	check(bs.size() > 0, "%s：主区域有按钮" % tag)
	for b in bs:
		var c: Vector2 = (b as Control).get_global_rect().get_center()
		var h := await hover(c)
		checked += 1
		check(h != null and (h == b or b.is_ancestor_of(h)), "%s：按钮「%s」在 %s 点不到，鼠标下面是 %s" % [tag, b.get("text") if b.get("text") else b.name, c, h.get_path() if h else "空"])
	var page: Control = cor.body.get_child(cor.body.get_child_count() - 1) if cor.body.get_child_count() else null
	if page and cor.team_row.visible:     # 结算页收起了队伍横排
		var bottom: float = page.get_global_rect().end.y
		var top: float = cor.team_row.get_global_rect().position.y
		check(bottom <= top + 2.0, "%s：主区域底边 %.0f 压到了队伍横排（顶边 %.0f，缩放 %.2f）" % [tag, bottom, top, page.scale.x])
	await hover(Vector2(2, 2))

func open_run_scene():
	var tree := get_tree()
	if tree.current_scene == self: tree.current_scene = null     # 测试节点自己留在根下
	tree.change_scene_to_file(Meta.RUN)
	await tree.scene_changed
	await frames(3)
	return tree.current_scene

func go() -> void:
	var tree := get_tree()
	var seeds := 6
	var args := OS.get_cmdline_user_args()
	if args.size() and str(args[0]).is_valid_int(): seeds = int(args[0])
	RunSave.path = "user://corridor_click_run.json"
	RunSave.clear()
	Meta.profile = Profile.create(SAVE)
	Meta.profile.runs_done = 3
	# 1) 店主那一局：浴室首领打完，进厨房（吝啬的房东），第一组任务卡
	var f := FileAccess.open(FIXTURE, FileAccess.READ)
	var d: Dictionary = RunSave.decode(Rules._ints(JSON.parse_string(f.get_as_text())))
	var run := RunState.from_dict(d["run"])
	Meta.run = d["meta"]
	Expedition.enter_node(run)
	var cor = await open_run_scene()
	if check(run.phase == "cards", "店主存档：进了任务卡（%s）" % run.phase):
		await check_screen(cor, "店主存档 厨房任务卡 %s" % [run.card_offer.map(func(c): return c["map"])])
	# 2) 随机若干局：每个房间都看选门、两组任务卡、事件、商店、首领
	var team: Array = Meta.profile.kinds()
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	for sd in seeds:
		seed(1000 + sd)
		Meta.start_run(team.slice(0, 4), lo)
		run = RunState.current
		cor = await open_run_scene()
		for ri in Expedition.rooms_per_run():
			if run.phase != "doors" or run.door_offer.is_empty(): break
			await check_screen(cor, "种子 %d 房间 %d 选门" % [sd, ri + 1])
			Expedition.choose_door(run, sd % run.door_offer.size())
			var nodes := Expedition.layout_nodes(run)
			for ni in nodes.size():
				run.node_index = ni
				Expedition.enter_node(run)
				if run.phase == "end": break
				var tag := "种子 %d 房间 %d（%s）节点 %d %s" % [sd, ri + 1, run.rooms[-1]["type"], ni + 1, nodes[ni]]
				if run.phase == "cards": tag += " %s" % [run.card_offer.map(func(c): return c["map"])]
				await check_screen(cor, tag)
				run.pending = []
			# 房间走完：结算，开下一组门（最后一个房间走完就是结算页）
			run.node_index = nodes.size() - 1
			Expedition.advance(run)
		if run.phase == "end": await check_screen(cor, "种子 %d 结算" % sd)
	RunSave.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("corridor_click_test: %d 个按钮点了一遍" % checked)
	print("CORRIDOR_CLICK_RESULT ", "FAIL %d" % fails if fails else "PASS")
	tree.quit(1 if fails else 0)
