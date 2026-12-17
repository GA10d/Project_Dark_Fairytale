class_name HelpPanel
extends PanelContainer
## 帮助（策划案 23 §5）：左边目录（操作说明 + 提示卡），右边内容。没看过的提示卡显示"？？？"，点不开。
## 标题菜单和暂停菜单共用；文字读 res://data/tips.json。

signal closed

var body: VBoxContainer
var list: VBoxContainer
var group := ButtonGroup.new()

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sb := HUD.panel_style(0.97, 8, Color("886e4d"))
	sb.content_margin_left = 28; sb.content_margin_right = 28; sb.content_margin_top = 22; sb.content_margin_bottom = 22
	add_theme_stylebox_override("panel", sb)
	theme = UIKit.theme()
	var v := UIKit.vbox(12)
	add_child(v)
	var head := UIKit.label("帮助", 30, Color("f9d59e"))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var h := UIKit.hbox(20)
	v.add_child(h)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(230, 520)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(sc)
	list = UIKit.vbox(4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	var sep := ColorRect.new()
	sep.color = Color(0.85, 0.68, 0.44, 0.25)
	sep.custom_minimum_size = Vector2(1, 0)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(sep)
	var right := ScrollContainer.new()
	right.custom_minimum_size = Vector2(520, 520)
	right.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(right)
	body = UIKit.vbox(12)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(body)
	var row := UIKit.hbox(0, BoxContainer.ALIGNMENT_CENTER)
	var back := UIKit.button("返回", true)
	back.pressed.connect(func(): closed.emit())
	row.add_child(back)
	v.add_child(row)
	_build_list()

func _build_list() -> void:
	var first := _entry("操作说明", "move", true, _show_controls)
	var seen: Array = Meta.profile.tips_seen if Meta.profile else []
	var tips: Array = TipLayer.data().get("tips", [])
	var n_seen := 0
	for t in tips:
		var ok := seen.has(str(t.get("id", "")))
		if ok: n_seen += 1
		_entry(str(t.get("title", "")) if ok else "？？？", str(t.get("icon", "star")), ok, _show_tip.bind(t))
	var count := UIKit.label("已经看过 %d / %d 张提示" % [n_seen, tips.size()], 14, UIKit.DIM)
	list.add_child(count)
	first.button_pressed = true
	_show_controls()

func _entry(txt: String, icon: String, ok: bool, action: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.icon = Icons.tex(icon, 1.0) if ok else null
	b.expand_icon = false
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.toggle_mode = true
	b.button_group = group
	b.disabled = not ok
	b.custom_minimum_size = Vector2(210, 36)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_constant_override("icon_max_width", 22)
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", UIKit.box(Color(0.1, 0.12, 0.16, 0.98), Color("445264"), 6))
	b.add_theme_stylebox_override("pressed", UIKit.box(Color("3a2a1a"), Color("dfae68"), 6))
	b.add_theme_stylebox_override("hover_pressed", UIKit.box(Color("3a2a1a"), Color("dfae68"), 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_disabled_color", Color(0.4, 0.42, 0.5))
	b.pressed.connect(func(): Audio.sfx("ui_click", -6.0); action.call())
	list.add_child(b)
	return b

func _show_controls() -> void:
	UIKit.clear(body)
	body.add_child(UIKit.label("操作说明", 24, Color("f9d59e")))
	for c in TipLayer.data().get("controls", []):
		var h := UIKit.hbox(14)
		var k := UIKit.label(str(c[0]), 18, UIKit.BRASS)
		k.custom_minimum_size.x = 130
		h.add_child(k)
		var d := UIKit.label(str(c[1]), 18, UIKit.TEXT, true)
		d.custom_minimum_size.x = 360
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(d)
		body.add_child(h)

func _show_tip(t: Dictionary) -> void:
	UIKit.clear(body)
	var head := UIKit.hbox(12)
	head.add_child(UIKit.icon(str(t.get("icon", "star")), 34, Color("f3cf95")))
	head.add_child(UIKit.label(str(t.get("title", "")), 24, Color("f9d59e")))
	body.add_child(head)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(500, 0)
	r.add_theme_font_size_override("normal_font_size", 19)
	r.add_theme_font_size_override("bold_font_size", 19)
	r.text = str(t.get("text", ""))
	body.add_child(r)
