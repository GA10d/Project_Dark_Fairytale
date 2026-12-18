extends Node
## 商店悬停不许挤动画面（店主反馈 2026-12-18）：悬停任何货物 / 柜台服务时，
## 货架、柜台、底下按钮的位置都不能变，说明纸条也不能撑出屏幕。
## 顺便把所有遗物轮流放上货架悬停一遍，找最高的说明纸条。
## 运行：godot --headless --path Game/godot res://tests/shop_hover_test.tscn  [-- shots]，结果行 shop_hover_test: OK
## （带 shots 要在有显示的环境里跑：xvfb-run -a -s "-screen 0 1600x900x24" ... --rendering-driver opengl3）

var fails := 0

func _ready() -> void:
	go.call_deferred()

func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", msg)

func frames(n := 3) -> void:
	for i in n: await get_tree().process_frame

## 屏幕上所有按钮（货物、服务、底下三个）的位置
func layout(root: Control) -> Dictionary:
	var out := {}
	var stack: Array = [root]
	while stack.size():
		var c = stack.pop_back()
		for ch in c.get_children(): stack.append(ch)
		if c is BaseButton and c.is_visible_in_tree():
			# 容器排出来的位置（不算悬停时按钮自己的放大 / 摆正动画）
			var pos: Vector2 = c.position
			var p: Node = c.get_parent()
			while p != root and p is Control:
				pos += p.position
				p = p.get_parent()
			out[str(c.get_path())] = Rect2(pos, c.size)
	return out

func same(a: Dictionary, b: Dictionary, what: String) -> void:
	check(a.size() == b.size(), "%s: button count %d → %d" % [what, a.size(), b.size()])
	for k in a:
		if not b.has(k): continue
		var ra: Rect2 = a[k]
		var rb: Rect2 = b[k]
		if not (ra.position.is_equal_approx(rb.position) and ra.size.is_equal_approx(rb.size)):
			check(false, "%s moved %s: %s → %s" % [what, str(k).get_file(), ra, rb])
			return

func shot(nm: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://").path_join("../_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir.path_join("shop_%s.png" % nm))
	print("SHOT ", nm)

func go() -> void:
	var shots := "shots" in OS.get_cmdline_user_args()
	var tree := get_tree()
	RunSave.path = "user://shop_hover_run.json"
	Meta.profile = Profile.create("user://shop_hover_profile.json")
	Meta.profile.runs_done = 3
	var team: Array = Meta.profile.kinds()
	var lo := {}
	for k in team: lo[k] = Meta.profile.loadout(k)
	Meta.start_run(team, lo)
	var run := RunState.current
	run.relics = ["r_ember"]
	tree.current_scene = null
	tree.change_scene_to_file(Meta.RUN)
	await tree.scene_changed
	var cor = tree.current_scene
	Expedition.choose_door(run, 0)
	var nodes := Expedition.layout_nodes(run)
	run.node_index = nodes.find("shop")
	run.gold = 160
	run.scars = {team[0]: 1}
	Expedition.enter_node(run)
	cor.refresh()
	await frames(4)
	var vh: float = cor.get_viewport().get_visible_rect().size.y
	print("viewport ", cor.get_viewport().get_visible_rect().size)
	var base := layout(cor.body)
	check(base.size() >= 6, "shop has buttons (%d)" % base.size())
	if shots: await shot("idle")
	# 1) 当前货架：每件货物、每个服务都悬停一遍
	var hovers := 0
	for path in base:
		var b: BaseButton = cor.get_node(NodePath(path))
		if b.mouse_entered.get_connections().size() == 0: continue
		b.mouse_entered.emit()
		await frames()
		same(base, layout(cor.body), "hover " + str(path).get_file())
		var r: Rect2 = cor.shop_detail.get_global_rect()
		check(r.end.y <= vh + 0.5, "detail off screen (%.0f > %.0f)" % [r.end.y, vh])
		if shots and hovers == 0: await shot("hover_relic")
		b.mouse_exited.emit()
		await frames()
		hovers += 1
	check(hovers >= 5, "hovered %d buttons" % hovers)
	same(base, layout(cor.body), "after hovers")
	# 2) 所有遗物轮流放到第一格悬停，找最高的说明纸条
	var tallest := ["", 0.0]
	var over := []
	var ids: Array = Relics.all_ids()
	for id in ids:
		run.shop["slots"][0]["id"] = id
		run.shop["slots"][0]["sold"] = false
		cor._relic_detail(id)
		await frames(2)
		var need: float = cor.shop_detail.get_combined_minimum_size().y
		if need > tallest[1]: tallest = [id, need]
		if need > cor.shop_detail.size.y + 0.5: over.append("%s %.0f" % [id, need])
		var r: Rect2 = cor.shop_detail.get_global_rect()
		check(r.end.y <= vh + 0.5, "%s detail off screen (%.0f > %.0f)" % [id, r.end.y, vh])
		same(base, layout(cor.body), "relic " + str(id))
		if fails > 20: break
	check(over.is_empty(), "detail taller than the paper (%.0f): %s" % [cor.shop_detail.size.y, over])
	# 3) 打开"卖遗物"抽屉：货架、底下按钮不动，抽屉在屏幕里
	run.relics = ["r_ember", "r_tooth_coin"]
	cor.refresh()
	await frames(4)
	var before := layout(cor.body)
	cor.shop_sell_open = true
	cor.refresh()
	await frames(4)
	var after := layout(cor.body)
	var moved := 0
	for k in before:
		if after.has(k) and not (before[k] as Rect2).is_equal_approx(after[k]): moved += 1
	check(moved == 0, "sell drawer moved %d buttons" % moved)
	var deepest := 0.0
	for k in after: deepest = maxf(deepest, cor.body.global_position.y + (after[k] as Rect2).end.y)
	check(deepest <= vh + 0.5, "sell drawer off screen (%.0f > %.0f)" % [deepest, vh])
	if shots: await shot("sell_drawer")
	cor.shop_sell_open = false
	print("tallest detail: %s %.0f (panel %.0f)" % [tallest[0], tallest[1], cor.shop_detail.size.y])
	if shots:
		cor._relic_detail(tallest[0])
		await shot("hover_tallest")
	print("shop_hover_test: %s (%d relics, %d fails)" % ["OK" if fails == 0 else "FAILED", ids.size(), fails])
	tree.quit(1 if fails else 0)
