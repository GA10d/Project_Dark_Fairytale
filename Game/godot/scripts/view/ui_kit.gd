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
	_theme.set_stylebox("panel", "TooltipPanel", paper("brass", "tab", 10))     # 悬停说明也是一张小纸条（37）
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
		im.mouse_filter = Control.MOUSE_FILTER_IGNORE
		im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # 小头像（40–52px）不起锯齿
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

# ================================================================ 剪纸夜灯（策划案 37）
# 界面像孩子床头那本剪纸故事书：纸片叠两层、缝线、缎带标题、胶带贴住的插画、圆章里的图标；
# 卡片微微歪着，鼠标放上去摆正、抬起来；一组卡像发牌一样依次落下。贴图由 tools/ui/paper_ui.py 生成。

## 各色调的亮色（缝线 / 角星同色），也用来给字和图标上色
const TONE := {"brass": Color("d9af71"), "plum": Color("be8cff"), "ember": Color("ff9669"), "moon": Color("96beff"),
	"jade": Color("78e6b4"), "ash": Color("8c94a5"), "glitch": Color(0, 1, 1)}
## 纸贴图：九宫格边距 / 纸边离贴图边的距离（阴影和背后那层纸画在外面）
const PAPER_MARGIN := {"paper": 40, "card": 40, "tab": 18}
const PAPER_INSET := {"paper": 14, "card": 14, "tab": 8}
const PAPER_PAD := {"paper": 24, "card": 26, "tab": 10}

static var _ui_tex := {}

static func ui_tex(name: String) -> Texture2D:
	if not _ui_tex.has(name):
		var path := "res://assets/ui/%s.png" % name
		_ui_tex[name] = load(path) if ResourceLoader.exists(path) else null
	return _ui_tex[name]

## 一张纸的样式。kind：paper（面板）/ card（卡片，四角有星）/ tab（小标签、小按钮）
static func paper(tone := "brass", kind := "paper", pad := -1) -> StyleBox:
	var t := ui_tex("%s_%s" % [kind, tone])
	if t == null: return card_style(TONE.get(tone, BRASS))
	var sb := StyleBoxTexture.new()
	sb.texture = t
	var m: int = PAPER_MARGIN[kind]
	sb.texture_margin_left = m; sb.texture_margin_right = m; sb.texture_margin_top = m; sb.texture_margin_bottom = m
	var ex: int = PAPER_INSET[kind]
	sb.expand_margin_left = ex; sb.expand_margin_right = ex; sb.expand_margin_top = ex; sb.expand_margin_bottom = ex
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	var p: int = PAPER_PAD[kind] if pad < 0 else pad
	sb.content_margin_left = p; sb.content_margin_right = p; sb.content_margin_top = p; sb.content_margin_bottom = p
	return sb

static func paper_panel(tone := "brass", kind := "paper", pad := -1) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", paper(tone, kind, pad))
	return p

## 纸按钮：小标签做底，悬停变亮、按下压暗
static func paper_button(txt: String, tone := "brass", size := 18, icon_name := "") -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", size)
	var col: Color = TONE.get(tone, BRASS)
	b.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.45))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.45, 0.5))
	if icon_name != "":
		b.icon = Icons.tex(icon_name, 1.0)
		b.add_theme_color_override("icon_normal_color", col)
		b.add_theme_color_override("icon_hover_color", col.lightened(0.3))
		b.add_theme_constant_override("icon_max_width", size + 4)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBox = paper(tone if st != "disabled" else "ash", "tab", 12)
		sb.content_margin_left = 18; sb.content_margin_right = 18
		if sb is StyleBoxTexture:
			sb.modulate_color = {"normal": Color(1, 1, 1), "hover": Color(1.35, 1.3, 1.25), "pressed": Color(0.8, 0.8, 0.85), "disabled": Color(0.7, 0.7, 0.75, 0.7)}[st]
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func(): Audio.sfx("ui_click", -5.0))
	b.mouse_entered.connect(func(): if not b.disabled: Audio.sfx("ui_hover", -10.0, 0.03))
	return b

## 缎带标题（一页的大标题）。tone：night / ember / dawn / moon
static func ribbon(txt: String, tone := "night", size := 34) -> PanelContainer:
	var p := PanelContainer.new()
	var t := ui_tex("ribbon_" + tone)
	if t:
		var sb := StyleBoxTexture.new()
		sb.texture = t
		sb.texture_margin_left = 64; sb.texture_margin_right = 64; sb.texture_margin_top = 22; sb.texture_margin_bottom = 22
		sb.content_margin_left = 84; sb.content_margin_right = 84; sb.content_margin_top = 14; sb.content_margin_bottom = 16
		p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(txt, size, Color("fbf0dc"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	p.add_child(l)
	return p

## 一页的标题：缎带 + 下面一句小字
static func heading(txt: String, sub := "", tone := "night", size := 34) -> VBoxContainer:
	var v := vbox(6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ribbon(txt, tone, size))
	if sub != "":
		var s := label(sub, 16, Color("b8c2d2"), true)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.custom_minimum_size.x = 640
		s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(s)
	return v

## 圆章：齿边圆底（ring 色）+ 背后一团光 + 中间的图标
static func medal(icon_name: String, col: Color, size := 72, ring := Color(-1, 0, 0)) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rc := col.darkened(0.15) if ring.r < 0 else ring
	var g := _layer(ui_tex("glow"), Color(col.r, col.g, col.b, 0.35))
	g.offset_left = -size * 0.35; g.offset_top = -size * 0.35; g.offset_right = size * 0.35; g.offset_bottom = size * 0.35
	c.add_child(g)
	c.add_child(_layer(ui_tex("medal"), Color(rc.r * 0.9, rc.g * 0.9, rc.b * 0.9)))
	var inner := _layer(ui_tex("medal"), Color(0.07, 0.08, 0.12))
	inner.offset_left = size * 0.17; inner.offset_top = size * 0.17; inner.offset_right = -size * 0.17; inner.offset_bottom = -size * 0.17
	c.add_child(inner)
	var ic := icon(icon_name, int(size * 0.5), col.lerp(Color.WHITE, 0.2))
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = size * 0.25; ic.offset_top = size * 0.25; ic.offset_right = -size * 0.25; ic.offset_bottom = -size * 0.25
	c.add_child(ic)
	return c

static func _layer(t: Texture2D, mod: Color) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.modulate = mod
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

## 贴在纸上的插画：奶白色相框边 + 两角胶带，整张微微歪着
static func taped(tex: Texture2D, sz: Vector2, deg := -1.5, border := 10) -> Control:
	var c := Control.new()
	c.custom_minimum_size = sz + Vector2(border, border) * 2
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fr := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("d9ccb0")
	sb.set_corner_radius_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.55); sb.shadow_size = 14; sb.shadow_offset = Vector2(3, 7)
	fr.add_theme_stylebox_override("panel", sb)
	fr.set_anchors_preset(Control.PRESET_FULL_RECT)
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(fr)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.offset_left = border; tr.offset_top = border; tr.offset_right = -border; tr.offset_bottom = -border
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(tr)
	for side in [0, 1]:
		var tp := TextureRect.new()
		tp.texture = ui_tex("tape")
		tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tp.size = Vector2(96, 30)
		tp.pivot_offset = tp.size * 0.5
		tp.rotation_degrees = -38.0 if side == 0 else 36.0
		tp.position = Vector2(-30, -4) if side == 0 else Vector2(c.custom_minimum_size.x - 66, -6)
		c.add_child(tp)
	tilt(c, deg)
	return c

# ---------------------------------------------------------------- 手感：歪一点、悬停抬起、发牌、漂浮
static func _pivot(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	if c.has_meta("_pivot"): return
	c.set_meta("_pivot", true)
	c.resized.connect(func(): c.pivot_offset = c.size * 0.5)

static func tilt(c: Control, deg: float) -> void:
	_pivot(c)
	c.rotation_degrees = deg
	c.set_meta("tilt", deg)

## 悬停：摆正、放大一点、浮到最上面；离开时回到原来的歪度
static func lift(c: Control, deg := 0.0, grow := 1.04) -> void:
	tilt(c, deg)
	c.mouse_entered.connect(func():
		c.z_index = 2
		var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation_degrees", 0.0, 0.18)
		tw.tween_property(c, "scale", Vector2(grow, grow), 0.18))
	c.mouse_exited.connect(func():
		if not c.is_inside_tree(): return
		if c.get_global_rect().has_point(c.get_global_mouse_position()): return     # 移到了子控件上
		c.z_index = 0
		var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
		tw.tween_property(c, "rotation_degrees", float(c.get_meta("tilt", deg)), 0.22)
		tw.tween_property(c, "scale", Vector2.ONE, 0.22))

## 一组卡依次落下（从小、歪、透明到原位）
static func deal(nodes: Array, step := 0.08, dur := 0.42) -> void:
	for i in nodes.size():
		var n: Control = nodes[i]
		_pivot(n)
		var rot := n.rotation_degrees
		n.modulate.a = 0.0
		n.scale = Vector2(0.82, 0.82)
		n.rotation_degrees = rot + (7.0 if i % 2 == 0 else -7.0)
		var tw := n.create_tween()
		tw.tween_interval(step * i)
		tw.tween_callback(func(): Audio.sfx("card_deal", -8.0, 0.1))
		tw.set_parallel(true)
		tw.tween_property(n, "modulate:a", 1.0, dur * 0.6)
		tw.tween_property(n, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(n, "rotation_degrees", rot, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## 轻轻上下浮（圆章、发光的东西）
static func bob(c: CanvasItem, px := 4.0, period := 2.4) -> void:
	var tw := c.create_tween().set_loops()
	tw.tween_property(c, "position:y", -px, period * 0.5).as_relative().set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "position:y", px, period * 0.5).as_relative().set_trans(Tween.TRANS_SINE)

## 背景里慢慢往上飘的光尘（像夜灯下的灰）
static func motes(parent: Control, n := 28, col := Color(1.0, 0.82, 0.55)) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = n
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.texture = ui_tex("glow")
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 6.0; p.initial_velocity_max = 18.0
	p.scale_amount_min = 0.05; p.scale_amount_max = 0.16
	var ramp := Gradient.new()
	ramp.set_color(0, Color(col.r, col.g, col.b, 0.0))
	ramp.add_point(0.3, Color(col.r, col.g, col.b, 0.5))
	ramp.set_color(ramp.get_point_count() - 1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = ramp
	parent.add_child(p)
	var fit := func():
		p.position = parent.size * 0.5
		p.emission_rect_extents = parent.size * 0.5
	parent.resized.connect(fit)
	fit.call()
	return p

## 一行"结果符号"：[[图标, 字, 色调(good/bad/gold/dim/blue)], ...] → 小图标 + 字
const GLYPH_COL := {"good": Color(0.55, 1.0, 0.75), "bad": Color(1.0, 0.52, 0.48), "gold": Color(1.0, 0.84, 0.4),
	"dim": Color(0.72, 0.74, 0.82), "blue": Color(0.62, 0.8, 1.0), "plum": Color(0.85, 0.65, 1.0)}

static func glyphs(items: Array, size := 16) -> HBoxContainer:
	var h := hbox(14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for it in items:
		var col: Color = GLYPH_COL.get(str(it[2]), TEXT)
		var g := hbox(4)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(icon(str(it[0]), size + 4, col))
		if str(it[1]) != "": g.add_child(label(str(it[1]), size, col.lerp(Color.WHITE, 0.15)))
		h.add_child(g)
	return h
