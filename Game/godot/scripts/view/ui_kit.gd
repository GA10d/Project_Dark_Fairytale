class_name UIKit
extends RefCounted
## 安全屋和出征界面共用的小部件（和战斗 HUD 同一套墨蓝半透明底 + 黄铜细边）。

const BRASS := Color("d9af71")
const INK := Color(0.039, 0.063, 0.096)
const TEXT := Color(0.92, 0.9, 0.95)
const DIM := Color("8f9bb0")
const ELEM_COL := {"火": Color(1.0, 0.45, 0.12), "水": Color(0.3, 0.7, 1.0), "毒": Color(0.6, 0.9, 0.2), "电": Color(1.0, 0.92, 0.35), "": Color(0.85, 0.82, 0.9)}
const HERO_ELEM := {"fire01": "火", "poison01": "毒", "water01": "水", "elec01": "电", "frost01": "霜", "wax01": "蜡", "grass01": "草", "wind01": "风", "train01": "", "bubble01": "水", "tooth01": "", "doll01": ""}

## 界面字体：按顺序找电脑上有的（Windows 微软雅黑 → macOS 苹方 → Linux 思源 / 文泉驿），都没有就用系统无衬线
const FONT_NAMES := ["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Source Han Sans SC", "WenQuanYi Micro Hei", "SimHei", "sans-serif"]

static var _theme: Theme

static func theme() -> Theme:
	if _theme: return _theme
	var font := SystemFont.new()
	font.font_names = PackedStringArray(FONT_NAMES)
	font.font_weight = 600
	_theme = Theme.new()
	_theme.default_font = font
	_theme.default_font_size = 18
	var tip := HUD.panel_style(0.95, 6, Color(1, 1, 1, 0.15))
	_theme.set_stylebox("panel", "TooltipPanel", tip)
	_theme.set_color("font_color", "TooltipLabel", TEXT)
	return _theme

static func label(txt: String, size := 18, col := TEXT, wrap := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func icon(name: String, size := 32, col := Color.WHITE) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = Icons.tex(name)
	tr.custom_minimum_size = Vector2(size, size)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.modulate = col
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

static func portrait(kind: String, width: int) -> TextureRect:
	var im := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = preload("res://night/guardians.png")
	var size := atlas.atlas.get_size() * .5
	var idx := ["fire01", "poison01", "water01", "elec01"].find(kind)
	if idx < 0 and ResourceLoader.exists("res://assets/portraits/%s.png" % kind):
		# 新怪物（策划案 20）：单独一张头像
		im.texture = load("res://assets/portraits/%s.png" % kind)
		im.custom_minimum_size = Vector2(width, width)
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return im
	if idx < 0: idx = 0
	atlas.region = Rect2(size * Vector2(idx % 2, floori(idx / 2.0)) + Vector2(3, 3), size - Vector2(6, 6))
	atlas.filter_clip = true
	im.texture = atlas
	im.custom_minimum_size = Vector2(width, width)
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return im

static func box(bg: Color, border: Color, radius := 6, width := 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 6; sb.content_margin_bottom = 6
	return sb

static func panel(alpha := 0.9, border := Color(1, 1, 1, 0.1)) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := HUD.panel_style(alpha, 6, border)
	sb.content_margin_left = 18; sb.content_margin_right = 18; sb.content_margin_top = 14; sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	return p

## 主按钮（黄铜）/ 次按钮
static func button(txt: String, primary := false, size := 20) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(150 if primary else 110, 54 if primary else 42)
	if primary:
		b.add_theme_stylebox_override("normal", box(Color("643e23"), Color("efbd72"), 27, 1))
		b.add_theme_stylebox_override("hover", box(Color("8b5325"), Color("ffdfa8"), 27, 1))
		b.add_theme_stylebox_override("pressed", box(Color("8b5325"), Color.WHITE, 27, 1))
	else:
		b.add_theme_stylebox_override("normal", box(Color(0.06, 0.08, 0.11, 0.92), Color("445264"), 6))
		b.add_theme_stylebox_override("hover", box(Color(0.1, 0.12, 0.16, 0.98), Color("dfae68"), 6))
		b.add_theme_stylebox_override("pressed", box(Color(0.14, 0.14, 0.18, 1), Color.WHITE, 6))
	b.add_theme_stylebox_override("disabled", box(Color(0.1, 0.1, 0.1, 0.6), Color(0.3, 0.3, 0.3, 0.3), 27 if primary else 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.45, 0.5))
	b.pressed.connect(func(): Audio.sfx("ui_confirm" if primary else "ui_click", -4.0))
	b.mouse_entered.connect(func(): if not b.disabled: Audio.sfx("ui_hover", -10.0, 0.03))
	return b

# ---------------------------------------------------------------- 卡片、分隔线、小药丸（出征检查、回家结算，策划案 35）
## 一张卡：深色底、细边、顶上一道主题色、可选的同色外发光
static func card_style(accent: Color, glow := 0.0, radius := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.08, 0.96)
	sb.set_corner_radius_all(radius)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.45)
	sb.set_border_width_all(1)
	sb.border_width_top = 3
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 12; sb.content_margin_bottom = 12
	sb.shadow_color = Color(accent.r, accent.g, accent.b, glow) if glow > 0.0 else Color(0, 0, 0, 0.45)
	sb.shadow_size = 18 if glow > 0.0 else 10
	return sb

## 标题下的分隔线：两段细线夹一个小菱形
static func divider(w := 360, col := BRASS) -> HBoxContainer:
	var h := hbox(10, BoxContainer.ALIGNMENT_CENTER)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 2:
		var line := ColorRect.new()
		line.color = Color(col.r, col.g, col.b, 0.45)
		line.custom_minimum_size = Vector2(w / 2.0 - 14, 1)
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(line)
		if i == 0: h.add_child(label("◆", 12, col))
	return h

## 圆角小药丸：图标（可空）+ 字
static func pill(txt: String, col: Color, icon_name := "", size := 15, filled := false) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(Color(col.r, col.g, col.b, 0.22) if filled else Color(0.04, 0.05, 0.07, 0.85), Color(col.r, col.g, col.b, 0.75), 14, 1)
	sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 3; sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := hbox(5, BoxContainer.ALIGNMENT_CENTER)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon_name != "": h.add_child(icon(icon_name, size + 2, col))
	h.add_child(label(txt, size, col.lerp(Color.WHITE, 0.25)))
	p.add_child(h)
	return p

## 次级按钮做成小药丸（点开二级信息）
static func chip_button(txt: String, col: Color, icon_name := "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_stylebox_override("normal", box(Color(0.04, 0.05, 0.07, 0.88), Color(col.r, col.g, col.b, 0.45), 20, 1))
	b.add_theme_stylebox_override("hover", box(Color(0.08, 0.09, 0.12, 0.95), Color(col.r, col.g, col.b, 0.95), 20, 1))
	b.add_theme_stylebox_override("pressed", box(Color(col.r, col.g, col.b, 0.2), col, 20, 1))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var h := hbox(6, BoxContainer.ALIGNMENT_CENTER)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 14; h.offset_right = -14
	if icon_name != "": h.add_child(icon(icon_name, 20, col))
	h.add_child(label(txt, 16, col.lerp(Color.WHITE, 0.35)))
	b.add_child(h)
	var w := 0
	for ch in txt: w += 9 if ch.unicode_at(0) < 0x2000 else 16
	b.custom_minimum_size.x = 44 + (26 if icon_name != "" else 0) + w
	b.pressed.connect(func(): Audio.sfx("ui_click", -6.0))
	return b

## 发光的圆：中间一个大图标（新机制登场）
static func orb(icon_name: String, col: Color, size := 150) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r * 0.25, col.g * 0.25, col.b * 0.3, 0.95)
	sb.set_corner_radius_all(size / 2)
	sb.border_color = col
	sb.set_border_width_all(2)
	sb.shadow_color = Color(col.r, col.g, col.b, 0.55)
	sb.shadow_size = 28
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(size, size)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(icon(icon_name, int(size * 0.55), col.lerp(Color.WHITE, 0.3)))
	p.add_child(c)
	return p

## 一组控件依次淡入
static func fade_in(nodes: Array, step := 0.08, dur := 0.35) -> void:
	for i in nodes.size():
		var n: CanvasItem = nodes[i]
		n.modulate.a = 0.0
		var tw := n.create_tween()
		tw.tween_interval(step * i)
		tw.tween_property(n, "modulate:a", 1.0, dur)

static func hbox(sep := 8, align := BoxContainer.ALIGNMENT_BEGIN) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = align
	return h

static func vbox(sep := 8, align := BoxContainer.ALIGNMENT_BEGIN) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.alignment = align
	return v

static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

# ---------------------------------------------------------------- 技能
static func skill_icon(s: Dictionary) -> String:
	return str(Rules.fx_of(s).get("icon", "self"))     # 图标写在 data/skill_fx.json

static func skill_color(kind: String, s: Dictionary) -> Color:
	var el := Data.elem_of(s.get("tag", ""))
	if el == "" and s.get("kind") == "被动": el = HERO_ELEM.get(kind, "")
	return ELEM_COL.get(el, ELEM_COL[""])

## "免费" / "3♥" / "常驻"
static func cost_text(s: Dictionary) -> String:
	if s.get("kind") == "被动": return "常驻"
	if s.get("planned", false): return str(s.get("cost", ""))
	if SortieCheck.is_free(s): return "免费"
	return "%d♥" % int(s.get("costAmount", 0))

## 技能类型用形状区分（不只靠颜色）：普攻方、主动圆、被动双线
static func skill_style(s: Dictionary, bg: Color, border: Color) -> StyleBoxFlat:
	match s.get("kind", ""):
		"普攻": return box(bg, border, 4, 2)
		"被动":
			var sb := box(bg, border, 14, 3)
			sb.border_blend = true
			return sb
	return box(bg, border, 30, 2)

static func skill_tip(kind: String, s: Dictionary) -> String:
	if s.is_empty(): return ""
	var lines := ["%s · %s · %s" % [s.get("name", ""), s.get("kind", ""), cost_text(s)]]
	var el := Data.elem_of(s.get("tag", ""))
	if el != "": lines.append("元素：" + el)
	lines.append(str(s.get("effect", "")))
	var rs := SortieCheck.reactions_of(kind, s)
	if not rs.is_empty(): lines.append("会引发：" + "、".join(rs))
	for a in Profile.attached_of(kind, s.get("id", "")):
		lines.append("附属：" + str(Profile.skill_info(kind, a).get("name", "")))
	return "\n".join(lines)
