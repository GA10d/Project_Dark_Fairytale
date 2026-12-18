class_name TitleScreen
extends CanvasLayer
## 标题画面（策划案 23 §1）：叠在安全屋上，不单独做场景。
## 夜里的卧室照常搭好，镜头慢慢左右摆；左边是标题和菜单。"进入梦境"收起菜单 = 进屋。
## 有没走完的一局时，第一项是"继续这一夜"；"进入梦境"要先确认放弃上一夜（替代原来的继续 / 放弃弹窗）。
## "存档"打开三个存档栏位（SlotsPanel），菜单下面一行小字写现在用的是哪个存档。
## 标题字、副标题、制作人员都读 res://data/credits.json。

signal entered            # 菜单收起，回到安全屋

const CREDITS := "res://data/credits.json"
const SWAY_DEG := 6.0
const SWAY_PERIOD := 40.0

var home: Node3D          # 安全屋（拿它的镜头）
var data: Dictionary
var root: Control
var column: VBoxContainer
var menu: VBoxContainer
var sub_page: Control     # 设置 / 制作人员 / 确认放弃 / 存档
var slots: SlotsPanel     # 打开着的存档页
var slot_cap: Label       # 菜单下面的小字：现在用的存档
var t := 0.0
var yaw0 := 0.0
var leaving := false

func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	data = Profile._load_json(CREDITS)
	if home and home.rig: yaw0 = home.rig.yaw
	Audio.play_place("title")       # 标题曲：放慢的摇篮曲（八音盒 + 竖琴），进屋后换成安全屋的曲子
	Audio.set_intensity(0)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UIKit.theme()
	root.mouse_filter = Control.MOUSE_FILTER_STOP     # 标题期间点不到屋里的东西
	add_child(root)
	# 从左到右渐隐的暗幕：左边压暗放字，右边露出卧室
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.03, 0.06, 0.94))
	g.set_color(1, Color(0.02, 0.03, 0.06, 0.0))
	g.add_point(0.42, Color(0.02, 0.03, 0.06, 0.78))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(1, 0)
	gt.width = 512; gt.height = 8
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	UIKit.motes(root, 34)     # 夜灯下飘的光尘（37）

	column = UIKit.vbox(0)
	column.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	column.offset_left = 120
	column.offset_right = 760
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(column)
	var title := UIKit.label(str(data.get("title", "天亮以前")), 84, Color("f3cf95"))
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
	title.add_theme_color_override("font_shadow_color", Color(0.9, 0.45, 0.15, 0.35))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 0)
	title.add_theme_constant_override("shadow_outline_size", 18)
	column.add_child(title)
	var sub := UIKit.label(str(data.get("subtitle", "")), 17, Color("b99a74"))
	column.add_child(sub)
	var gap := Control.new(); gap.custom_minimum_size.y = 18
	column.add_child(gap)
	var tag := UIKit.label(str(data.get("tagline", "")), 19, UIKit.DIM)
	column.add_child(tag)
	var gap2 := Control.new(); gap2.custom_minimum_size.y = 46
	column.add_child(gap2)
	menu = UIKit.vbox(6)
	column.add_child(menu)
	slot_cap = UIKit.label("", 16, Color(0.62, 0.66, 0.76, 0.85))
	column.add_child(slot_cap)
	_build_menu()

	var ver := UIKit.label(str(data.get("version", "")), 14, Color(0.55, 0.6, 0.7, 0.7))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position = Vector2(24, -36)
	root.add_child(ver)

	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.8)

func _build_menu() -> void:
	UIKit.clear(menu)
	if Meta.can_resume():
		_item("继续这一夜", _continue, true)
		_item("进入梦境", _confirm_abandon)
	else:
		_item("进入梦境", enter, true)
	_item("存档", _open_slots)
	_item("设置", _open_settings)
	_item("帮助", _open_help)
	_item("制作人员", _open_credits)
	_item("退出", _quit)
	# 现在用的存档（三个存档栏位）
	var nights := Meta.profile.nights if Meta.profile else 0
	slot_cap.text = "    %s · %s" % [SaveSlots.label(SaveSlots.current()), ("第 %d 夜" % nights) if nights > 0 else "新的梦"]
	for c in menu.get_children():
		if c is Button:
			c.grab_focus.call_deferred()
			break

## 标题菜单的条目：没有底框，悬停时变黄铜色、前面出一个小月牙
func _item(txt: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = "   " + txt
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(340, 48)
	b.add_theme_font_size_override("font_size", 28 if primary else 24)
	var col := Color("f6e6c8") if primary else Color(0.82, 0.84, 0.9)
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_hover_color", Color("ffd38d"))
	b.add_theme_color_override("font_focus_color", Color("ffd38d"))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 3)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "pressed", "disabled"]: b.add_theme_stylebox_override(st, empty)
	var hl := StyleBoxFlat.new()
	hl.bg_color = Color(0.85, 0.6, 0.3, 0.0)
	hl.border_color = Color("d9af71")
	hl.border_width_left = 3
	hl.content_margin_left = 0
	b.add_theme_stylebox_override("hover", hl)
	b.add_theme_stylebox_override("focus", hl)
	b.mouse_entered.connect(func(): Audio.sfx("ui_hover", -6.0); b.grab_focus())
	b.pressed.connect(func():
		if leaving: return
		Audio.sfx("ui_confirm" if primary else "ui_click", -4.0)
		action.call())
	menu.add_child(b)
	return b

func _process(delta: float) -> void:
	if leaving or home == null or home.rig == null: return
	t += delta
	home.rig.yaw = yaw0 + SWAY_DEG * sin(t * TAU / SWAY_PERIOD)

func is_open() -> bool:
	return is_inside_tree() and not leaving

## Esc：先关子页面；在主菜单上不做事（不弹暂停菜单）
func cancel() -> bool:
	if slots and slots.cancel(): return true
	if sub_page:
		_close_sub()
	return true

# ---------------------------------------------------------------- 动作
func enter() -> void:
	if leaving: return
	leaving = true
	Meta.title_done = true
	Audio.play_place("safehouse")
	Audio.set_intensity(0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(root, "modulate:a", 0.0, 0.45)
	if home and home.rig:
		tw.tween_property(home.rig, "yaw", yaw0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished
	entered.emit()
	queue_free()

func _continue() -> void:
	Meta.title_done = true
	if not Meta.resume():
		RunSave.clear()
		_build_menu()

func _confirm_abandon() -> void:
	var p := _sub_panel()
	var v := UIKit.vbox(16, BoxContainer.ALIGNMENT_CENTER)
	p.add_child(v)
	var h := UIKit.label("放弃上一夜？", 28, Color("faedda"))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	var s := UIKit.label("怪物们会被叫醒回家，这一局按\"回家\"结算（出征次数照算）。", 17, UIKit.DIM, true)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.custom_minimum_size.x = 460
	v.add_child(s)
	var row := UIKit.hbox(20, BoxContainer.ALIGNMENT_CENTER)
	var back := UIKit.button("返回")
	back.pressed.connect(_close_sub)
	row.add_child(back)
	var go := UIKit.button("放弃，进入梦境", true)
	go.pressed.connect(func():
		Meta.title_done = true
		if Meta.resume_for_abandon(): Meta.end_run("abandon")
		else:
			RunSave.clear()
			_close_sub()
			enter())
	row.add_child(go)
	v.add_child(row)
	back.grab_focus.call_deferred()

func _open_settings() -> void:
	var sp := SettingsPanel.new()
	sp.closed.connect(_close_sub)
	_show_sub(sp)
	sp.focus_first()

## 存档（三个栏位）：换栏位 / 删掉正在用的 → 读那个栏位，重新进安全屋（屋里住的怪物换了），标题再出来一次
func _open_slots() -> void:
	Audio.sfx("ui_page")
	var sp := SlotsPanel.new()
	sp.closed.connect(_close_sub)
	sp.switched.connect(switch_slot)
	_show_sub(sp)
	slots = sp

func switch_slot(n: int) -> void:
	if leaving: return
	leaving = true
	Meta.use_slot(n)
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.35)
	await tw.finished
	get_tree().reload_current_scene()

func _open_help() -> void:
	var hp := HelpPanel.new()
	hp.closed.connect(_close_sub)
	_show_sub(hp)

func _open_credits() -> void:
	Audio.sfx("ui_page")
	var p := _sub_panel()
	p.custom_minimum_size = Vector2(620, 600)
	var v := UIKit.vbox(10)
	p.add_child(v)
	var h := UIKit.label("制作人员", 30, Color("f9d59e"))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(560, 450)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var list := UIKit.vbox(4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	for sec in data.get("sections", []):
		if str(sec.get("head", "")) != "":
			var gap := Control.new(); gap.custom_minimum_size.y = 8
			list.add_child(gap)
			var hd := UIKit.label(str(sec["head"]), 19, UIKit.BRASS)
			hd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			list.add_child(hd)
		for line in sec.get("lines", []):
			var l := UIKit.label(str(line), 17, UIKit.TEXT, true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			list.add_child(l)
	var row := UIKit.hbox(0, BoxContainer.ALIGNMENT_CENTER)
	var back := UIKit.button("返回", true)
	back.pressed.connect(_close_sub)
	row.add_child(back)
	v.add_child(row)
	back.grab_focus.call_deferred()

func _quit() -> void:
	leaving = true
	for p in get_tree().root.find_children("*", "AudioStreamPlayer", true, false): p.stop()
	await get_tree().create_timer(0.12, true, false, true).timeout
	get_tree().quit()

# ---------------------------------------------------------------- 子页面
func _sub_panel() -> PanelContainer:
	var p := UIKit.paper_panel("brass", "card", 34)     # 剪纸卡（37）
	p.custom_minimum_size = Vector2(560, 0)
	_show_sub(p)
	return p

func _show_sub(c: Control) -> void:
	_close_sub()
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.add_child(c)
	holder.add_child(cc)
	root.add_child(holder)
	column.visible = false
	sub_page = holder

func _close_sub() -> void:
	if sub_page:
		sub_page.queue_free()
		sub_page = null
	slots = null
	column.visible = true
	_build_menu()
