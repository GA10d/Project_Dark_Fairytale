extends Node

# The runner survives room changes, like a player using the actual menu.
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	run.call_deferred()

func esc() -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = pressed
		get_viewport().push_input(key)

func menu():
	for n in get_tree().current_scene.get_children():
		if n.get_script() == preload("res://scripts/view/pause_menu.gd"): return n
	return null

func press(caption: String) -> void:
	for b in menu().choices.get_children():
		if b is Button and b.text == caption:
			b.pressed.emit()
			return
	push_error("Missing button "+caption)
	get_tree().quit(1)

func check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		get_tree().quit(1)
	return condition

func run() -> void:
	var tree := get_tree()
	tree.current_scene = null
	tree.change_scene_to_file("res://scenes/main.tscn")
	await tree.scene_changed
	esc()
	if not check(tree.paused and menu().page=="pause","Esc on selection"):return
	press("选择关卡")
	esc()
	if not check(menu().page=="pause","submenu back"):return
	# 设置页（23 §2）：打开、改战斗速度、Esc 回到暂停页
	press("设置")
	if not check(menu().page=="settings" and menu().sub_page != null and not menu().panel.visible,"settings page"):return
	var old_speed: float = Settings.get_value("battle_speed")
	Settings.set_value("battle_speed", 2.0)
	if not check(is_equal_approx(Engine.time_scale, 2.0),"battle speed applies in battle"):return
	Settings.set_value("battle_speed", old_speed)
	esc()
	if not check(menu().page=="pause" and menu().panel.visible,"settings back"):return
	press("退出游戏")
	press("返回")
	esc()
	if not check(not tree.paused,"resume"):return
	esc()
	press("选择关卡")
	press("第二夜 · 浴室")
	await tree.scene_changed
	var game=tree.current_scene
	if not check(game.level_i==1 and game.phase=="select","choose level"):return
	game.hud.heroes_chosen.emit(["elec01","poison01","fire01"])
	esc()
	if not check(tree.paused and game.phase=="busy","pause cinematic"):return
	press("重来本关")
	press("重新开始")
	await tree.scene_changed
	game=tree.current_scene
	if not check(game.level_i==1 and game.s.turn_no<=1 and game.hero_kinds[0]=="elec01","restart and retain team"):return
	# 开场有黑屏标题卡 + 运镜，等到轮到玩家为止（最多 12 秒）
	# 开打前先布阵（28）：点"开战"（和右下角按钮同一个入口）
	var deployed := false
	for i in 120:
		if game.phase == "deploy":
			deployed = true
			game._end_turn()
		if game.phase == "player": break
		await tree.create_timer(.1).timeout
	if not check(deployed,"deploy phase before the first turn"):return
	if not check(game.phase=="player","return to player turn"):return
	# 正在瞄准技能时：第一下 Esc 只取消技能，第二下才弹菜单
	game._select(game.s.alive_units("hero")[0].uid)
	game._on_skill(0)
	if not check(not game.sel_skill.is_empty(),"skill selected"):return
	esc()
	if not check(game.sel_skill.is_empty() and not tree.paused,"Esc cancels aiming first"):return
	esc()
	if not check(tree.paused and menu().page=="pause","second Esc opens menu"):return
	press("继续游戏")
	esc()
	press("选择关卡")
	press("第三夜 · 梦的中心")
	await tree.scene_changed
	if not check(tree.current_scene.level_i==2,"jump to third level"):return
	esc()
	press("退出游戏")
	print("PAUSE_MENU_TEST PASS")
	press("退出游戏")
