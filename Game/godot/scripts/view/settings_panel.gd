class_name SettingsPanel
extends PanelContainer
## 设置面板（策划案 23 §2）：标题菜单和暂停菜单共用。改了立刻生效（Settings 自动写盘），没有"应用"按钮。

signal closed

const SPEED_TEXT := ["1×", "1.5×", "2×", "3×"]

var _rows := {}

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override("panel", UIKit.paper("brass", "card", 36))     # 剪纸卡（37）
	custom_minimum_size = Vector2(620, 0)
	theme = UIKit.theme()
	var v := UIKit.vbox(10)
	add_child(v)
	v.add_child(UIKit.ribbon("设置", "night", 28))

	_section(v, "声音")
	_slider(v, "master", "总音量")
	_slider(v, "music", "音乐")
	_slider(v, "sfx", "音效")
	_slider(v, "ui", "界面声")

	_section(v, "画面")
	_toggle(v, "fullscreen", "全屏")
	_toggle(v, "vsync", "垂直同步")

	_section(v, "游戏")
	_speed(v)
	_slider(v, "shake", "镜头震动")
	_toggle(v, "tips", "新手提示")
	_hp_slider(v)
	_extra_rows(v)

	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	v.add_child(gap)
	var row := UIKit.hbox(16, BoxContainer.ALIGNMENT_CENTER)
	var back := UIKit.button("返回", true)
	back.pressed.connect(func(): closed.emit())
	row.add_child(back)
	v.add_child(row)

## 子类 / 后续功能（提示重置）往"游戏"分组里加行
func _extra_rows(v: VBoxContainer) -> void:
	if not Meta.profile: return
	var line := _line(v, "提示和引导")
	var b := UIKit.button("重新看一遍")
	b.tooltip_text = "已经看过的提示卡和第一场战斗的引导会再出现一次"
	b.pressed.connect(func():
		Meta.profile.reset_tips()
		Meta.profile.save()
		b.text = "已重置"
		b.disabled = true)
	line.add_child(b)

func focus_first() -> void:
	var s: Control = _rows.get("master")
	if s: s.grab_focus()

func _section(v: VBoxContainer, txt: String) -> void:
	var l := UIKit.label(txt, 19, UIKit.BRASS)
	v.add_child(l)
	var sep := ColorRect.new()
	sep.color = Color(0.85, 0.68, 0.44, 0.25)
	sep.custom_minimum_size = Vector2(0, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sep)

func _line(v: VBoxContainer, txt: String) -> HBoxContainer:
	var h := UIKit.hbox(14)
	var l := UIKit.label(txt, 18)
	l.custom_minimum_size.x = 150
	h.add_child(l)
	v.add_child(h)
	return h

func _slider(v: VBoxContainer, key: String, txt: String) -> void:
	var h := _line(v, txt)
	var s := HSlider.new()
	s.min_value = 0; s.max_value = 100; s.step = 5
	s.value = float(Settings.get_value(key)) * 100.0
	s.custom_minimum_size = Vector2(300, 28)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_ALL
	_style_slider(s)
	var num := UIKit.label("%d%%" % int(s.value), 17, UIKit.DIM)
	num.custom_minimum_size.x = 60
	s.value_changed.connect(func(x: float):
		Settings.set_value(key, x / 100.0)
		num.text = "%d%%" % int(x)
		if key == "sfx" or key == "ui": Audio.sfx("ui_click", -4.0))
	h.add_child(s)
	h.add_child(num)
	_rows[key] = s

## 敌人血量倍数：×0.5 ~ ×4，下一场战斗开打时生效（账号第一局的教学房间不受影响）
func _hp_slider(v: VBoxContainer) -> void:
	var h := _line(v, "敌人血量")
	var s := HSlider.new()
	s.min_value = Settings.ENEMY_HP_MIN * 100; s.max_value = Settings.ENEMY_HP_MAX * 100; s.step = Settings.ENEMY_HP_STEP * 100
	s.value = Settings.enemy_hp_mult() * 100.0
	s.custom_minimum_size = Vector2(300, 28)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_ALL
	s.tooltip_text = "所有敌人（小怪、精英、首领）的血量乘几倍，下一场战斗开打时生效"
	_style_slider(s)
	var num := UIKit.label("×%s" % _mult_text(s.value / 100.0), 17, UIKit.DIM)
	num.custom_minimum_size.x = 60
	s.value_changed.connect(func(x: float):
		Settings.set_value("enemy_hp", x / 100.0)
		num.text = "×%s" % _mult_text(x / 100.0))
	h.add_child(s)
	h.add_child(num)
	_rows["enemy_hp"] = s

static func _mult_text(m: float) -> String:
	return str(snappedf(m, 0.01)).trim_suffix(".0")

func _toggle(v: VBoxContainer, key: String, txt: String) -> void:
	var h := _line(v, txt)
	var b := CheckButton.new()
	b.button_pressed = bool(Settings.get_value(key))
	b.text = "开" if b.button_pressed else "关"
	b.add_theme_font_size_override("font_size", 17)
	b.toggled.connect(func(on: bool):
		Settings.set_value(key, on)
		b.text = "开" if on else "关"
		Audio.sfx("ui_click", -4.0))
	h.add_child(b)
	_rows[key] = b

func _speed(v: VBoxContainer) -> void:
	var h := _line(v, "战斗速度")
	var group := ButtonGroup.new()
	var cur: float = Settings.get_value("battle_speed")
	for i in Settings.SPEEDS.size():
		var sp: float = Settings.SPEEDS[i]
		var b := Button.new()
		b.text = SPEED_TEXT[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = is_equal_approx(sp, cur)
		b.custom_minimum_size = Vector2(66, 36)
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_stylebox_override("normal", UIKit.box(Color(0.06, 0.08, 0.11, 0.92), Color("445264"), 6))
		b.add_theme_stylebox_override("hover", UIKit.box(Color(0.1, 0.12, 0.16, 0.98), Color("dfae68"), 6))
		b.add_theme_stylebox_override("pressed", UIKit.box(Color("643e23"), Color("efbd72"), 6))
		b.add_theme_stylebox_override("hover_pressed", UIKit.box(Color("8b5325"), Color("ffdfa8"), 6))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(func():
			Settings.set_value("battle_speed", sp)
			Audio.sfx("ui_click", -4.0))
		h.add_child(b)
		if i == 0: _rows["battle_speed"] = b

static func _style_slider(s: HSlider) -> void:
	var track := UIKit.box(Color(0.1, 0.12, 0.16, 1), Color("445264"), 4)
	track.content_margin_top = 3; track.content_margin_bottom = 3
	s.add_theme_stylebox_override("slider", track)
	var fill := UIKit.box(Color("8b5325"), Color("efbd72"), 4)
	fill.content_margin_top = 3; fill.content_margin_bottom = 3
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
