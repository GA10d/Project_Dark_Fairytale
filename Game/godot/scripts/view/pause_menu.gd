extends CanvasLayer

signal restart_requested
signal level_requested(index: int)
signal home_requested

## 安全屋里：只有继续 / 退出
var home_mode := false
## 一局进行中：多一个"回家"（放弃这一局）；room1_cleared = 打完第 1 个房间（放弃也结算）
var run_mode := false
var room1_cleared := false

var shade := ColorRect.new()
var choices := VBoxContainer.new()
var heading := Label.new()
var page := ""
var previous_focus: WeakRef
var panel: PanelContainer
var center: CenterContainer
## 设置 / 帮助这类整页面板（打开时藏起按钮列表）
var sub_page: Control
## 菜单没打开时先问它：有东西可取消（比如正在瞄准的技能）就只取消，不弹菜单
var cancel_handler: Callable

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color("090d16d9")
	center = CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	center.add_child(panel)
	var style := HUD.panel_style(.98, 8, Color("886e4d"))
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 24
	style.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", style)
	panel.add_child(choices)
	choices.custom_minimum_size.x = 324
	choices.add_theme_constant_override("separation", 10)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 29)
	heading.add_theme_color_override("font_color", Color("f9d59e"))
	choices.add_child(heading)
	shade.hide()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if not shade.visible:
			if cancel_handler.is_valid() and cancel_handler.call(): return
			var focus := get_viewport().gui_get_focus_owner()
			previous_focus = weakref(focus) if focus else null
			shade.show()
			get_tree().paused = true
			_display("pause")
		elif page == "pause":
			_resume()
		else:
			_display("pause")

func _resume() -> void:
	shade.hide()
	get_tree().paused = false
	if previous_focus:
		var control := previous_focus.get_ref() as Control
		if control and control.is_visible_in_tree(): control.grab_focus()

func _display(next: String) -> void:
	page = next
	if sub_page:
		sub_page.queue_free()
		sub_page = null
	panel.show()
	for child in choices.get_children():
		if child != heading:
			choices.remove_child(child)
			child.queue_free()
	match page:
		"pause":
			heading.text = "游戏暂停"
			_button("继续游戏", _resume)
			_button("设置", _display.bind("settings"))
			_button("帮助", _display.bind("help"))
			if run_mode:
				# 一局里不能重来、不能跳关（D30、D70：读档 / 重来都不能当撤销用）
				_button("回家", _display.bind("home"))
			elif not home_mode:
				_button("重来本关", _display.bind("restart"))
				_button("选择关卡", _display.bind("levels"))
			_button("退出游戏", _display.bind("quit"))
		"home":
			heading.text = "回安全屋？"
			if not room1_cleared:
				var note := Label.new()
				note.text = "现在放弃，这一局不算出征"
				note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				note.add_theme_color_override("font_color", Color(1, 0.75, 0.55))
				choices.add_child(note)
			_button("返回", _display.bind("pause"))
			_button("放弃这一局，回家", home_requested.emit)
		"levels":
			heading.text = "选择关卡"
			for i in Levels.LIST.size():
				var level: Dictionary = Levels.LIST[i]
				var title := "%s · %s" % [level.title, level.sub]
				_button(title, level_requested.emit.bind(i))
			_button("返回", _display.bind("pause"))
		"settings":
			panel.hide()
			var sp := SettingsPanel.new()
			sp.closed.connect(_display.bind("pause"))
			center.add_child(sp)
			sub_page = sp
			sp.focus_first()
			return
		"help":
			panel.hide()
			var hp := HelpPanel.new()
			hp.closed.connect(_display.bind("pause"))
			center.add_child(hp)
			sub_page = hp
			return
		"restart", "quit":
			heading.text = "重新开始本关？" if page == "restart" else "退出游戏？"
			_button("返回", _display.bind("pause"))
			if page == "restart": _button("重新开始", restart_requested.emit)
			else: _button("退出游戏", _quit_game)
	for child in choices.get_children():
		if child is Button:
			child.grab_focus(); break

func _quit_game() -> void:
	set_process_input(false)
	for child in choices.get_children():
		if child is Button: child.disabled = true
	var tree := get_tree()
	for player in tree.root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	for player in tree.root.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
	# Give the audio mixer one buffer to release active streams before shutdown.
	await tree.create_timer(.12, true, false, true).timeout
	tree.quit()

func _button(caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 50
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_stylebox_override("normal", HUD.panel_style(.92, 5, Color("445264")))
	button.add_theme_stylebox_override("hover", HUD.panel_style(.98, 5, Color("dfae68")))
	button.pressed.connect(action)
	choices.add_child(button)
