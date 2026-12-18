class_name HUD
extends CanvasLayer
## 界面：以图标为主，文字只出现在悬停卡片和回合横幅里。

signal skill_pressed(index: int)
signal end_turn_pressed
signal hero_pressed(uid: int)
signal heroes_chosen(kinds: Array)
signal result_closed(action: String)   # next / retry / clear / be
signal relic_chosen(id: String)       # 遗物 / 契约三选一；跳过时 id = ""

const HERO_ICON := {"fire01": "burn", "poison01": "poison", "water01": "wet", "elec01": "zap", "frost01": "ice", "wax01": "wax", "grass01": "seed", "wind01": "pinwheel", "train01": "track", "bubble01": "bubble", "tooth01": "tooth", "doll01": "needle"}
const HERO_NAME := {"fire01":"天蛾人", "poison01":"噤声婆", "water01":"溺水童灵", "elec01":"发条兔", "frost01":"冰柜雪人", "wax01":"烛泪", "grass01":"种子娃娃", "wind01":"纸风车", "train01":"铁皮小火车", "bubble01":"泡泡", "tooth01":"牙仙", "doll01":"缝线布偶"}
const GOAL_ICON := {"sweep": "skull", "survive": "hourglass", "guard": "globe", "terraform": "grass", "boss": "crown", "destroy": "chrysalis", "assassinate": "move"}
const GOAL_TEXT := {"sweep": "消灭所有敌人", "survive": "存活 %d 回合", "guard": "守护玻璃球 %d 回合", "terraform": "%d 回合内改造地形", "boss": "击败首领",
	"destroy": "%d 回合内摧毁目标物", "assassinate": "%d 回合内击杀逃跑者，别让它跑到出口"}
const REPORT_COL := {"good": Color(0.55, 1.0, 0.75), "bad": Color(1.0, 0.5, 0.45), "gold": Color(1.0, 0.82, 0.35), "dim": Color(0.6, 0.62, 0.7)}

var font: SystemFont
var root: Control
var heart_box: HBoxContainer
var heart_gems: Array = []
var goal_icon: TextureRect
var goal_label: Label
var round_label: Label
var title_label: Label
var roster: HBoxContainer
var skill_bar: HBoxContainer
var passive_chips := {}   # 被动名 -> 技能栏里的小格（生效时闪一下）
var end_btn: Button
var tip: PanelContainer
var tip_label: RichTextLabel
var info: PanelContainer
var info_box: VBoxContainer
var banner: Control
var overlay: Control
var heart_value := 0
var heart_panel: PanelContainer
var relic_bar: HBoxContainer
var relic_slots := {}    # 遗物 id -> 图标格
var gold_label: Label
var calm_box: HBoxContainer      # 安稳度（一局的共享命，14 §5.3）
var last_offer: Array = []    # 最近一次三选一的选项（自测用）

func _layout() -> void:
	if not is_inside_tree(): return
	var sz := get_viewport().get_visible_rect().size
	if heart_panel: heart_panel.position = Vector2(sz.x * 0.5 - heart_panel.size.x * 0.5, 14)
	roster.position = Vector2(24, sz.y - 119)
	skill_bar.reset_size()
	skill_bar.size.x=skill_bar.get_combined_minimum_size().x
	skill_bar.position = Vector2(sz.x * 0.5 - skill_bar.size.x * 0.5, sz.y - 104)
	end_btn.position = Vector2(sz.x - 193, sz.y - 89)
	info.position = Vector2(sz.x - info.size.x - 24, 18)

func _ready() -> void:
	layer = 5
	font = SystemFont.new()
	font.font_names = PackedStringArray(UIKit.FONT_NAMES)
	font.font_weight = 600
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 18
	th.set_stylebox("panel", "TooltipPanel", UIKit.paper("brass", "tab", 10))
	th.set_color("font_color", "TooltipLabel", UIKit.TEXT)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = th
	add_child(root)
	_build_top()
	_build_relic_bar()
	_build_bottom()
	_build_tip()
	_build_info()
	root.resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()

static func panel_style(alpha := 0.72, radius := 14, border := Color(1, 1, 1, 0.08)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.039, 0.063, 0.096, minf(alpha+.1, .97))
	sb.set_corner_radius_all(mini(radius, 6))
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 8; sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.35); sb.shadow_size = 8
	return sb

func _portrait(kind: String, width: int) -> TextureRect:
	if not kind in ["fire01","poison01","water01","elec01"]: return UIKit.portrait(kind, width)
	var im := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = preload("res://night/guardians.png")
	var size := atlas.atlas.get_size() * .5
	var idx := ["fire01","poison01","water01","elec01"].find(kind)
	atlas.region = Rect2(size * Vector2(idx % 2, floori(idx / 2.0)) + Vector2(3,3), size - Vector2(6,6))
	atlas.filter_clip = true
	im.texture = atlas
	im.custom_minimum_size = Vector2(width,width)
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return im

func _icon(name: String, size := 32, col := Color.WHITE) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = Icons.tex(name)
	tr.custom_minimum_size = Vector2(size, size)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.modulate = col
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

func _label(txt: String, size := 18, col := Color(0.92, 0.9, 0.95)) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# ---------------------------------------------------------------- 顶部
func _build_top() -> void:
	var top := HBoxContainer.new()
	top.position = Vector2(24, 18)
	top.add_theme_constant_override("separation", 10)
	root.add_child(top)
	var lv := PanelContainer.new()
	lv.add_theme_stylebox_override("panel", UIKit.paper("brass", "tab", 10))     # 剪纸小标签（37）
	var lvb := HBoxContainer.new(); lvb.add_theme_constant_override("separation", 10)
	lv.add_child(lvb)
	title_label = _label("", 18, Color("f9d8a1"))
	lvb.add_child(title_label)
	goal_icon = _icon("skull", 30)
	lvb.add_child(goal_icon)
	goal_label = _label("", 24)
	lvb.add_child(goal_label)
	top.add_child(lv)
	var rd := PanelContainer.new()
	rd.add_theme_stylebox_override("panel", UIKit.paper("moon", "tab", 10))
	var rdb := HBoxContainer.new(); rdb.add_theme_constant_override("separation", 6)
	rd.add_child(rdb)
	rdb.add_child(_icon("moon", 26, Color("ffda99")))
	round_label = _label("1", 24)
	rdb.add_child(round_label)
	rd.tooltip_text = "回合"
	top.add_child(rd)
	# 心力：居中一排宝石
	var hp := PanelContainer.new()
	hp.add_theme_stylebox_override("panel", UIKit.paper("ember", "tab", 10))
	heart_panel = hp
	hp.custom_minimum_size = Vector2(232, 0)
	heart_box = HBoxContainer.new()
	heart_box.alignment = BoxContainer.ALIGNMENT_CENTER
	heart_box.add_theme_constant_override("separation", 6)
	hp.add_child(heart_box)
	set_heart_rules(Rules.new_params())
	root.add_child(hp)

## 按这一局的参数（GState.params）画心力格子和提示；遗物改了上限以后再调一次就会跟着变（B2）
func set_heart_rules(params: Dictionary) -> void:
	var cap := int(params.get("heart_cap", 0))
	heart_panel.tooltip_text = "心力：每回合 +%d，触发元素反应 +1（每回合最多 +%d），上限 %d" % [int(params.get("heart_per_turn", 0)), int(params.get("heart_gain_per_turn", 0)), cap]
	if cap == heart_gems.size(): return
	while heart_gems.size() > cap:
		var g: TextureRect = heart_gems.pop_back()
		heart_box.remove_child(g)
		g.queue_free()
	while heart_gems.size() < cap:
		var g := _icon("heart", 26, Color(0.25, 0.2, 0.3))
		g.pivot_offset = Vector2(13, 13)
		heart_box.add_child(g)
		heart_gems.append(g)
	set_heart(mini(heart_value, cap))

# ---------------------------------------------------------------- 遗物栏（左上角，标题下面）
func _build_relic_bar() -> void:
	relic_bar = HBoxContainer.new()
	relic_bar.position = Vector2(24, 76)
	relic_bar.add_theme_constant_override("separation", 6)
	root.add_child(relic_bar)

## 一件遗物的小图标：边框是稀有度颜色，图标是元素颜色
func _relic_chip(id: String, size := 40) -> PanelContainer:
	var d := Relics.def(id)
	var chip := PanelContainer.new()
	var sb := panel_style(0.8, 8, Relics.color(id))
	sb.set_border_width_all(2)
	sb.content_margin_left = 4; sb.content_margin_right = 4; sb.content_margin_top = 4; sb.content_margin_bottom = 4
	chip.add_theme_stylebox_override("panel", sb)
	var els: Array = d.get("element", [])
	var col: Color = Relics.ELEM_COL.get(els[0], Color.WHITE) if els.size() else Relics.color(id)
	chip.add_child(_icon(str(d.get("icon", "act")), size - 8, col))
	chip.tooltip_text = relic_tip(id)
	chip.pivot_offset = Vector2(size, size) * 0.5
	return chip

static func relic_tip(id: String) -> String:
	var d := Relics.def(id)
	var tags := "  ".join(d.get("element", []))
	var line2 := "%s%s%s" % [Relics.RARITY_NAME.get(d["rarity"], ""), ("  ·  " + tags) if tags != "" else "", "  ·  敌我通用" if d.get("both_sides", false) else ""]
	var tail := ("\n（%s）" % d["note"]) if d.has("note") else ""
	return "%s\n%s\n%s%s" % [d["name"], line2, d["text"], tail]

## calm < 0：不在一局里（直接试玩），不显示安稳度
func set_relics(ids: Array, gold := 0, calm := -1, calm_max := 0) -> void:
	for c in relic_bar.get_children(): c.queue_free()
	relic_slots = {}
	calm_box = null
	if calm >= 0:
		var cp := PanelContainer.new()
		cp.add_theme_stylebox_override("panel", UIKit.paper("ember", "tab", 8))
		cp.tooltip_text = "安稳度 %d / %d：怪物倒地一次 −1，主目标失败再 −1，归零时孩子醒来（这一局结束）" % [calm, calm_max]
		calm_box = HBoxContainer.new()
		calm_box.add_theme_constant_override("separation", 2)
		cp.add_child(calm_box)
		for i in calm_max:
			calm_box.add_child(_icon("calm", 20, Color("ff6b7a") if i < calm else Color(0.3, 0.22, 0.28)))
		relic_bar.add_child(cp)
	for id in ids:
		var chip := _relic_chip(id)
		relic_bar.add_child(chip)
		relic_slots[id] = chip
	gold_label = _label("%d 金" % gold, 18, Color(1.0, 0.82, 0.35))
	gold_label.tooltip_text = "这一局的金钱"
	gold_label.mouse_filter = Control.MOUSE_FILTER_STOP
	var gp := PanelContainer.new()
	gp.add_theme_stylebox_override("panel", UIKit.paper("brass", "tab", 8))
	gp.add_child(gold_label)
	gp.visible = gold > 0 or calm >= 0
	relic_bar.add_child(gp)

## 安稳度少了：最后一颗心闪红
func pulse_calm(calm: int) -> void:
	if calm_box == null or calm < 0 or calm >= calm_box.get_child_count(): return
	var g: Control = calm_box.get_child(calm)
	g.pivot_offset = Vector2(10, 10)
	g.scale = Vector2(1.8, 1.8)
	g.modulate = Color(1.8, 0.4, 0.4)
	var tw := g.create_tween()
	tw.tween_property(g, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(g, "modulate", Color(0.3, 0.22, 0.28), 0.8)

## 遗物生效时，对应的图标放大、发亮一下
func flash_relic(id: String) -> void:
	var chip: Control = relic_slots.get(id)
	if chip == null or not is_instance_valid(chip): return
	var tw := chip.create_tween()
	chip.scale = Vector2(1.35, 1.35)
	chip.modulate = Color(1.8, 1.7, 1.4)
	tw.tween_property(chip, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(chip, "modulate", Color.WHITE, 0.6)

func set_level(title: String, goal: String, rounds: int) -> void:
	title_label.text = title
	goal_icon.texture = Icons.tex(GOAL_ICON[goal])
	goal_icon.get_parent().get_parent().tooltip_text = GOAL_TEXT[goal] % rounds if "%d" in GOAL_TEXT[goal] else GOAL_TEXT[goal]

func set_goal(txt: String, col := Color(0.92, 0.9, 0.95)) -> void:
	goal_label.text = txt
	goal_label.add_theme_color_override("font_color", col)

func set_round(n: int, total := 0) -> void:
	round_label.text = str(n) if total <= 0 else "%d/%d" % [n, total]

func set_heart(v: int, preview_cost := 0) -> void:
	var gained := v > heart_value
	heart_value = v
	for i in heart_gems.size():
		var g: TextureRect = heart_gems[i]
		var on := i < v
		var col := Color("ff9b68") if on else Color("534556")
		if on and i >= v - preview_cost: col = Color(1.0, 0.85, 0.9, 0.55)   # 将被花掉的
		g.modulate = col
	if gained and v > 0 and heart_gems.size() > 0:
		var g: TextureRect = heart_gems[mini(v, heart_gems.size()) - 1]
		var tw := g.create_tween()
		g.scale = Vector2(1.6, 1.6)
		tw.tween_property(g, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)

func heart_screen_pos() -> Vector2:
	if heart_gems.is_empty(): return heart_panel.global_position + heart_panel.size * 0.5
	var i := clampi(heart_value - 1, 0, heart_gems.size() - 1)
	var g: TextureRect = heart_gems[i]
	return g.global_position + g.size * 0.5

# ---------------------------------------------------------------- 底部
func _build_bottom() -> void:
	roster = HBoxContainer.new()
	roster.add_theme_constant_override("separation", 10)
	root.add_child(roster)
	skill_bar = HBoxContainer.new()
	skill_bar.add_theme_constant_override("separation", 14)
	root.add_child(skill_bar)
	skill_bar.minimum_size_changed.connect(_layout.call_deferred)
	end_btn = Button.new()
	end_btn.icon = Icons.tex("moon", 1.6)
	end_btn.custom_minimum_size = Vector2(164, 58)
	end_btn.text = "结束回合"
	end_btn.add_theme_font_size_override("font_size",19)
	end_btn.add_theme_color_override("icon_normal_color", Color("ffcf87"))
	end_btn.add_theme_color_override("font_color",Color("ffdc9c"))
	end_btn.expand_icon = true
	end_btn.tooltip_text = "结束回合（空格）"
	end_btn.add_theme_stylebox_override("normal", _round_style(Color("141921"), Color("b78b4d")))
	end_btn.add_theme_stylebox_override("hover", _round_style(Color(0.18, 0.18, 0.3, 0.95), Color(0.7, 0.75, 1.0, 0.9)))
	end_btn.add_theme_stylebox_override("pressed", _round_style(Color(0.25, 0.25, 0.4, 1), Color(1, 1, 1, 1)))
	end_btn.add_theme_stylebox_override("disabled", _round_style(Color(0.08, 0.08, 0.1, 0.6), Color(0.3, 0.3, 0.3, 0.3)))
	end_btn.pressed.connect(func(): end_turn_pressed.emit())
	root.add_child(end_btn)

func _round_style(bg: Color, border: Color, radius := 48) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg.lerp(Color(0.025,0.050,0.098,0.93),0.29)
	sb.set_corner_radius_all(mini(radius, 6))
	sb.border_color = border
	sb.set_border_width_all(2 if border.a > .8 else 1)
	sb.shadow_color = Color(0, 0, 0, 0.45); sb.shadow_size = 10
	sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 14; sb.content_margin_bottom = 14
	return sb

## 布阵阶段（28）：右下角的按钮变成"开战"
func set_deploy(on: bool) -> void:
	end_btn.text = "开战" if on else "结束回合"
	end_btn.icon = Icons.tex("sword" if on else "moon", 1.6)
	end_btn.tooltip_text = "摆好了，开打（空格）" if on else "结束回合（空格）"
	end_btn.disabled = false
	if on:
		var tw := end_btn.create_tween().set_loops(2)
		tw.tween_property(end_btn, "modulate", Color(1.4, 1.4, 1.8), 0.4)
		tw.tween_property(end_btn, "modulate", Color.WHITE, 0.4)

func end_ready(all_done: bool) -> void:
	end_btn.add_theme_color_override("icon_normal_color", Color("ffcf87"))
	if all_done:
		var tw := end_btn.create_tween().set_loops(3)
		tw.tween_property(end_btn, "modulate", Color(1.4, 1.4, 1.8), 0.4)
		tw.tween_property(end_btn, "modulate", Color.WHITE, 0.4)

func set_roster(heroes: Array, selected: int) -> void:
	for c in roster.get_children(): c.queue_free()
	for u in heroes:
		var col: Color = UnitView.ELEM_COL.get(u.kind, Color.WHITE)
		var b := Button.new()
		b.custom_minimum_size = Vector2(88, 99)
		var sel: bool = u.uid == selected
		b.add_theme_stylebox_override("normal", _round_style(Color(0.07, 0.06, 0.09, 0.85) if u.alive else Color(0.03, 0.03, 0.03, 0.6), col * Color(1, 1, 1, 1.0 if sel else 0.35), 18))
		b.add_theme_stylebox_override("hover", _round_style(Color(0.12, 0.1, 0.14, 0.9), col, 18))
		b.add_theme_stylebox_override("pressed", _round_style(Color(0.15, 0.12, 0.18, 0.95), col, 18))
		b.tooltip_text = HERO_NAME.get(u.kind, u.kind)
		b.disabled = not u.alive
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 4)
		b.add_child(v)
		var ic := _portrait(u.kind, 52)
		ic.modulate = Color.WHITE if u.alive else Color(0.3,0.3,0.3)
		v.add_child(ic)
		var pips := HBoxContainer.new()
		pips.alignment = BoxContainer.ALIGNMENT_CENTER
		pips.add_theme_constant_override("separation", 2)
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in u.max_hp:
			pips.add_child(_icon("hp", 12, Color("50d8bd") if i < u.hp else Color(0.25, 0.12, 0.12)))
		for i in u.shield:
			pips.add_child(_icon("shield", 13, Color(1, 0.7, 0.25)))
		v.add_child(pips)
		var st := HBoxContainer.new()
		st.alignment = BoxContainer.ALIGNMENT_CENTER
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st.add_child(_icon("move", 16, Color(0.8, 0.85, 1.0, 0.25 if u.moved else 1.0)))
		st.add_child(_icon("act", 16, Color(1.0, 0.8, 0.4, 0.25 if u.acted else 1.0)))
		v.add_child(st)
		var uid: int = u.uid
		b.pressed.connect(func(): hero_pressed.emit(uid))
		roster.add_child(b)

## skills: [{name, icon, col, cost, usable, active, tip}]
## passives: [{name, icon, col, on, badge, tip}]：排在主动技能右边，隔一道竖线；只看不点
func set_skills(skills: Array, passives: Array = []) -> void:
	passive_chips = {}
	for c in skill_bar.get_children():
		c.hide()
		c.queue_free()
	_layout.call_deferred()
	for i in skills.size():
		var sk: Dictionary = skills[i]
		var col: Color = sk["col"].lerp(Color("f1c98a"), .33)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		var b := Button.new()
		b.custom_minimum_size = Vector2(67, 67)
		b.icon = Icons.tex(sk["icon"], 1.3)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var active: bool = sk.get("active", false)
		var basic: bool = sk.get("basic", false)
		b.add_theme_stylebox_override("normal", _round_style(Color(0.08, 0.07, 0.1, 0.9), col * Color(1, 1, 1, 1.0 if active else (0.75 if basic else 0.45)), 40 if not basic else 18))
		b.add_theme_stylebox_override("hover", _round_style(Color(0.14, 0.12, 0.16, 0.95), col, 40 if not basic else 18))
		b.add_theme_stylebox_override("pressed", _round_style(col * Color(0.4, 0.4, 0.4, 1), Color.WHITE, 40 if not basic else 18))
		b.add_theme_stylebox_override("disabled", _round_style(Color(0.05, 0.05, 0.06, 0.7), Color(0.3, 0.3, 0.3, 0.25), 40 if not basic else 18))
		b.add_theme_color_override("icon_normal_color", col.lightened(.24))
		b.add_theme_color_override("icon_hover_color", col.lightened(0.3))
		b.add_theme_color_override("icon_pressed_color", Color.WHITE)
		b.add_theme_color_override("icon_disabled_color", Color(0.35, 0.35, 0.38))
		b.disabled = not sk["usable"]
		if active:
			b.add_theme_stylebox_override("normal", _round_style(col * Color(0.35, 0.35, 0.35, 1), Color.WHITE, 40 if not basic else 18))
		var idx := i
		b.pressed.connect(func(): skill_pressed.emit(idx))
		b.mouse_entered.connect(func(): show_tip(sk["tip"], b))
		b.mouse_exited.connect(func(): tip.visible = false)
		box.add_child(b)
		var cost := HBoxContainer.new()
		cost.alignment = BoxContainer.ALIGNMENT_CENTER
		cost.add_theme_constant_override("separation", 1)
		cost.custom_minimum_size = Vector2(0, 16)
		for k in int(sk["cost"]):
			cost.add_child(_icon("heart", 15, Color(1, 0.4, 0.5) if sk["usable"] else Color(0.4, 0.3, 0.35)))
		if sk["cost"] == 0:
			cost.add_child(_label(str(i + 1), 12, Color(1, .93, .8, .83)))
		box.add_child(cost)
		skill_bar.add_child(box)
	if passives.is_empty(): return
	if not skills.is_empty():
		var sep := ColorRect.new()
		sep.color = Color(0.85, 0.72, 0.5, 0.28)
		sep.custom_minimum_size = Vector2(2, 50)
		sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skill_bar.add_child(sep)
	for pv in passives:
		skill_bar.add_child(_passive_chip(pv))

## 被动小格：双线圆角边（和配装里被动的形状一样），比主动技能小一圈；下面写"被动"或当前加成
func _passive_chip(pv: Dictionary) -> VBoxContainer:
	var on: bool = pv.get("on", true)
	var col: Color = pv["col"].lerp(Color("f1c98a"), .33)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.alignment = BoxContainer.ALIGNMENT_END
	var p := Panel.new()
	p.custom_minimum_size = Vector2(54, 54)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var normal := UIKit.skill_style({"kind": "被动"}, Color(0.08, 0.07, 0.1, 0.85), col * Color(1, 1, 1, 0.7 if on else 0.25))
	var hover := UIKit.skill_style({"kind": "被动"}, Color(0.14, 0.12, 0.16, 0.95), col)
	p.add_theme_stylebox_override("panel", normal)
	var ic := _icon(pv["icon"], 34, col.lightened(.24) if on else Color(0.4, 0.4, 0.44))
	ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.add_child(ic)
	p.mouse_entered.connect(func():
		p.add_theme_stylebox_override("panel", hover)
		show_tip(pv["tip"], p))
	p.mouse_exited.connect(func():
		p.add_theme_stylebox_override("panel", normal)
		tip.visible = false)
	box.add_child(p)
	var badge: String = pv.get("badge", "")
	var cap := _label(badge if badge != "" else "被动", 12, Color("ffd27a") if badge != "" else Color(0.8, 0.74, 0.95, 0.75 if on else 0.35))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.custom_minimum_size = Vector2(0, 16)
	box.add_child(cap)
	passive_chips[pv["name"]] = p
	return box

## 被动生效时（show.gd 的 passive 事件），技能栏里对应的小格亮一下
func flash_passive(pname: String) -> void:
	var p: Control = passive_chips.get(pname)
	if p == null:
		for k in passive_chips:   # 事件里常写简称（"火翼" ↔ "火翼（仅狂怒形态）"）
			if str(k).begins_with(pname) or pname.begins_with(str(k)): p = passive_chips[k]
	if p == null or not is_instance_valid(p): return
	p.pivot_offset = p.size * 0.5
	var tw := p.create_tween()
	tw.tween_property(p, "modulate", Color(1.8, 1.7, 1.3), 0.12)
	tw.parallel().tween_property(p, "scale", Vector2(1.15, 1.15), 0.12)
	tw.tween_property(p, "modulate", Color.WHITE, 0.35)
	tw.parallel().tween_property(p, "scale", Vector2.ONE, 0.35)

# ---------------------------------------------------------------- 悬停卡片
func _build_tip() -> void:
	tip = PanelContainer.new()
	tip.add_theme_stylebox_override("panel", UIKit.paper("brass", "tab", 14))
	tip.custom_minimum_size = Vector2(300, 0)
	tip.visible = false
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_label = RichTextLabel.new()
	tip_label.bbcode_enabled = true
	tip_label.fit_content = true
	tip_label.scroll_active = false
	tip_label.custom_minimum_size = Vector2(300, 0)
	tip_label.add_theme_font_size_override("normal_font_size", 16)
	tip_label.add_theme_font_size_override("bold_font_size", 19)
	tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.add_child(tip_label)
	root.add_child(tip)

func show_tip(bb: String, near: Control) -> void:
	tip_label.text = bb
	tip.visible = true
	tip.reset_size()
	await get_tree().process_frame
	var r := near.get_global_rect()
	tip.position = Vector2(clampf(r.position.x + r.size.x * 0.5 - tip.size.x * 0.5, 8, root.size.x - tip.size.x - 8), r.position.y - tip.size.y - 14)

func _build_info() -> void:
	info = PanelContainer.new()
	info.add_theme_stylebox_override("panel", UIKit.paper("ash", "tab", 14))
	info.custom_minimum_size = Vector2(236, 0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_box = VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 6)
	info.add_child(info_box)
	info.visible = false
	root.add_child(info)

## 悬停在格子上：单位（名字、血、状态）+ 地形
## 地形说明：图标为主。每行 = 一串图标/数字 + 一句很短的说明
const C_FIRE := Color(1, 0.5, 0.15)
const C_WATER := Color(0.4, 0.72, 1)
const C_POISON := Color(0.6, 0.95, 0.2)
const C_ELEC := Color(1, 0.9, 0.3)
const C_BAD := Color(1, 0.35, 0.35)
const TERRAIN := {
	"低草": {"icon": "grass", "col": Color(0.6, 0.8, 0.3), "rows": [
		[[["fire", C_FIRE], "→", ["fire", C_FIRE]], "可燃，相邻火焰会蔓延过来"],
		[[["wet", C_WATER], "→", ["grass", Color(0.4, 0.65, 0.2)]], "浇水长成高草"],
		[[["poison", C_POISON], "→", ["thorns", Color(0.8, 0.3, 0.4)]], "染毒变荆棘"]]},
	"高草": {"icon": "grass", "col": Color(0.4, 0.65, 0.2), "rows": [
		[[["eye", Color(0.7, 0.9, 0.6)], ["shot", C_BAD], ["lob", C_BAD]], "藏身其中：不会被射击、抛射选中"],
		[[["fire", C_FIRE], "→", ["fire", C_FIRE]], "可燃"],
		[[["poison", C_POISON], "→", ["thorns", Color(0.8, 0.3, 0.4)]], "染毒变荆棘"]]},
	"火焰": {"icon": "fire", "col": C_FIRE, "rows": [
		[[["move", Color(0.8, 0.85, 1)], ["burn", C_FIRE], "+1"], "踩进去、回合结束站在上面：燃烧 +1"],
		[[["fire", C_FIRE], "→", ["grass", Color(0.5, 0.75, 0.3)]], "每回合烧到相邻的草和荆棘"],
		[[["fire", C_FIRE], "→", ["pool", C_POISON], "=", ["flare", C_BAD], "2"], "碰到毒池/毒雾：爆炸"],
		[[["wet", C_WATER], "→", "✕"], "水能浇灭"]]},
	"水洼": {"icon": "puddle", "col": C_WATER, "rows": [
		[[["move", Color(0.8, 0.85, 1)], ["wet", C_WATER], ["burn", Color(0.5, 0.5, 0.5)], "✕"], "进入：变潮湿，扑灭身上的燃烧"],
		[[["zap", C_ELEC], "⇄"], "导电：电会沿相连的导电格传开"],
		[[["fire", C_FIRE], "→", ["fog", Color(0.85, 0.85, 0.9)]], "遇火蒸发成雾"],
		[[["poison", C_POISON], "→", ["pool", C_POISON]], "染毒变毒池"]]},
	"毒池": {"icon": "pool", "col": C_POISON, "rows": [
		[[["move", Color(0.8, 0.85, 1)], ["poison", C_POISON], "+1"], "踩进去、回合结束站在上面：中毒 +1"],
		[[["zap", C_ELEC], "⇄"], "导电"],
		[[["fire", C_FIRE], "→", ["flare", C_BAD], "2"], "遇火爆炸，相连的毒池/毒雾一起炸"]]},
	"雾": {"icon": "fog", "col": Color(0.85, 0.85, 0.9), "rows": [
		[[["shot", C_BAD], ["lob", C_BAD], "✕"], "雾里的单位不能射击、抛射"],
		[[["poison", C_POISON], "→", ["fog", C_POISON]], "染毒变毒雾"],
		[[["zap", C_ELEC], "→", ["cloud", Color(0.65, 0.7, 0.9)]], "通电变乌云"]]},
	"毒雾": {"icon": "fog", "col": C_POISON, "rows": [
		[[["move", Color(0.8, 0.85, 1)], ["poison", C_POISON], "+1"], "踩进去、回合结束站在上面：中毒 +1"],
		[[["shot", C_BAD], ["lob", C_BAD], "✕"], "雾里的单位不能射击、抛射"],
		[[["burn", C_FIRE], "→", ["flare", C_BAD], "2"], "火或燃烧中的单位进入：爆炸"],
		[[["zap", C_ELEC], "→", ["cloud", Color(0.65, 0.7, 0.9)]], "通电变乌云"]]},
	"乌云": {"icon": "cloud", "col": Color(0.65, 0.7, 0.9), "rows": [
		[[["zap", C_ELEC], "1", "⇄"], "回合结束落雷：电击下方，并沿导电格传开"],
		[[["cloud", Color(0.65, 0.7, 0.9)], "→", ["fog", Color(0.85, 0.85, 0.9)]], "散去后留下雾"]]},
	"荆棘": {"icon": "thorns", "col": Color(0.8, 0.3, 0.4), "rows": [
		[[["move", Color(0.8, 0.85, 1)], ["hp", C_BAD], "-1"], "离开这格时受 1 点伤害"],
		[[["fire", C_FIRE], "→", ["fire", C_FIRE]], "可燃"],
		[[["wet", C_WATER], "→", ["thorns", Color(0.8, 0.3, 0.4)], "+"], "浇水会向四周蔓延"]]},
}

func _terrain_card(ground: String, turns: int) -> void:
	var d: Dictionary = TERRAIN.get(ground, {})
	if d.is_empty(): d = auto_terrain(ground)
	if d.is_empty(): return
	var col: Color = d["col"]
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(_icon(d["icon"], 26, col))
	head.add_child(_label(ground, 19, col))
	if turns > 0:
		head.add_child(_icon("hourglass", 16, Color(0.8, 0.8, 0.9)))
		head.add_child(_label(str(turns), 16, Color(0.8, 0.8, 0.9)))
	info_box.add_child(head)
	for row in d["rows"]:
		var line := VBoxContainer.new()
		line.add_theme_constant_override("separation", 0)
		var chips := HBoxContainer.new()
		chips.add_theme_constant_override("separation", 4)
		for it in row[0]:
			if it is String: chips.add_child(_label(it, 18, Color(0.95, 0.95, 1)))
			else: chips.add_child(_icon(it[0], 24, it[1]))
		line.add_child(chips)
		var cap := _label(row[1], 13, Color(0.68, 0.68, 0.76))
		cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cap.custom_minimum_size.x = 220
		line.add_child(cap)
		info_box.add_child(line)

const EL_ICON := {"火": ["fire", C_FIRE], "水": ["wet", C_WATER], "毒": ["poison", C_POISON], "电": ["zap", C_ELEC], "霜": ["ice", Color(0.7, 0.9, 1.0)], "蜡": ["wax", Color(1.0, 0.88, 0.62)]}

## 地形卡自动生成（P4-B）：TERRAIN 里没写的地形，按规则表的 ui / 属性 / 效果行 / 地面反应拼出来。加新地形只填数据
static func auto_terrain(ground: String) -> Dictionary:
	var td: Dictionary = Rules.terrain(ground)
	if td.is_empty(): return {}
	var ui: Dictionary = td.get("ui", {})
	var c = ui.get("col", [0.85, 0.85, 0.9])
	var col := Color(c[0], c[1], c[2])
	var rows := []
	var pr: Array = td.get("props", [])
	var mv := ["move", Color(0.8, 0.85, 1)]
	if "slide" in pr: rows.append([[["slide", col]], "易滑：被推上来会一直滑，直到离开这种地面或撞上东西"])
	if "stop" in pr: rows.append([[["stop", col]], "停步：被推、滑进来会停在这一格"])
	if "fall" in pr: rows.append([[["pit", col], "→", ["skull", C_BAD]], "坠落：掉进去就离开战斗（精英、首领受 %d 伤并退回）；不会自己走进去" % Rules.param("fall_big_dmg")])
	if "block" in pr: rows.append([[[ui.get("icon", "wax"), col], ["move", C_BAD], ["shot", C_BAD], "✕"], "阻挡：挡住移动和射击；被撞一次就碎一层" if "fragile" in pr else "阻挡：挡住移动和射击"])
	for b in td.get("bump", []):
		if b.has("apply"): rows.append([[["move", Color(0.8, 0.85, 1)], "✕", EL_ICON.get(str(b["apply"]), ["self", col]), "+%d" % int(b.get("n", 1))], "被推、滑着撞上去：%s %d 层" % [{"火": "燃烧"}.get(str(b["apply"]), str(b["apply"])), int(b.get("n", 1))]])
	for nt in ui.get("notes", []):
		rows.append([[[str(nt[0]), col]], str(nt[1])])
	if "crack" in pr: rows.append([[["crack", col], "→", ["pit", Color(0.55, 0.5, 0.65)]], "被推上来、受到带伤害的攻击、旁边爆炸：塌成坑洞"])
	if "conveyor" in pr:
		var dv = td.get("conveyor", [0, 1])
		var arrow: String = {Vector2i(0, -1): "↑", Vector2i(1, 0): "→", Vector2i(0, 1): "↓", Vector2i(-1, 0): "←"}.get(Vector2i(int(dv[0]), int(dv[1])), "")
		rows.append([[[ui.get("icon", "flow"), col], arrow], "推送：回合结束时把上面的单位往箭头方向推 1 格（不接力）"])
	if "conductor" in pr: rows.append([[["zap", C_ELEC], "⇄"], "导电"])
	if "flammable" in pr and "conductor" in pr: rows.append([[["fire", C_FIRE], "→", ["self", col]], "可燃：火烧过去就烧断了"])
	if "mains" in td.get("scene", []): rows.append([[["zap", C_ELEC], "%d" % Rules.param("mains_dmg"), "⇄"], "通着电：每轮结束往连着的电线、水、潮湿的单位放 %d 点电" % Rules.param("mains_dmg")])
	for row in td.get("enter", []):
		if row.has("damage"): rows.append([[mv, ["hp", C_BAD], "-%d" % Rules.param(str(row["damage"])) if row["damage"] is String else "-%d" % int(row["damage"])], "进入时受伤"])
		elif row.get("set", {}).get("wet", false): rows.append([[mv, ["wet", C_WATER]], "进入：变潮湿，扑灭身上的燃烧"])
		elif row.has("ground_to"): rows.append([[mv, ["burn", C_FIRE], "→", ["puddle", C_WATER]], "燃烧的单位停在这里：熄灭，这一格化成 %s" % row["ground_to"]])
	if td.get("expire_to", "") != "":
		var to: String = td["expire_to"]
		var ti: Dictionary = Rules.terrain(to).get("ui", {})
		rows.append([[["hourglass", Color(0.8, 0.8, 0.9)], "→", [ti.get("icon", "self"), col]], "回合结束变成%s" % to])
	for gr in Rules.DB.get("ground_reactions", []):
		var g = gr.get("ground", null)
		if g == null or not ((ground in g) if g is Array else g == ground): continue
		if not EL_ICON.has(gr["el"]): continue
		var to2: String = str(gr.get("to", ""))
		var ti2: Dictionary = Rules.terrain(to2).get("ui", {})
		var icon2: String = ti2.get("icon", {"火焰": "fire", "水洼": "puddle", "毒池": "pool", "雾": "fog", "": "self"}.get(to2, "self"))
		rows.append([[EL_ICON[gr["el"]], "→", [icon2, col]], "%s攻：变成%s" % [gr["el"], to2 if to2 != "" else "空地"]])
	return {"icon": ui.get("icon", "self"), "col": col, "rows": rows}

func _row(items: Array, caption: String) -> void:
	var line := VBoxContainer.new()
	line.add_theme_constant_override("separation", 0)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 4)
	for it in items:
		if it is String: chips.add_child(_label(it, 18, Color(0.95, 0.95, 1)))
		else: chips.add_child(_icon(it[0], 24, it[1]))
	line.add_child(chips)
	if caption != "":
		var cap := _label(caption, 13, Color(0.68, 0.68, 0.76))
		cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cap.custom_minimum_size.x = 220
		line.add_child(cap)
	info_box.add_child(line)

const UNIT_NAME := {"crawler": "爬行者", "spitter": "吐丝者", "roller": "滚动者", "lamplighter": "点灯者", "globe": "玻璃球", "cocoon": "蛛丝茧",
	"puffball": "蒲公英", "windup": "发条兵", "moldbear": "霉熊", "bubbler": "泡泡", "sparker": "火花虫", "soapbug": "肥皂虫",
	"bedbeast": "床底的大家伙", "drainer": "排水口里的东西",
	"oilcan": "油壶", "kettle": "水壶", "bellows": "风箱", "cook": "灶台上的老妈子",
	"vine": "藤蔓", "flytrap": "捕蝇草", "sunflower": "向日葵", "oak": "老橡树", "oak2": "老橡树·拔根", "oak3": "老橡树·最后一片叶子",
	"pigeon": "鸽子", "icicle": "冰溜子", "snowman": "雪人", "vane": "屋脊上的风向鸡", "vane2": "断了杆子的风向鸡",
	"snowking": "堆了一冬的雪人", "snowball": "雪球", "blackcat": "屋顶上的黑猫",
	"tv": "雪花电视", "floorfan": "落地扇", "remote": "遥控器", "mouse": "有线鼠标", "roomba": "扫地机器人",
	"crt": "深夜没关的电视", "octoplug": "插线板章鱼", "plug": "插头", "sofa": "沙发里的大家伙",
	"fan": "旧电扇", "lights": "灯串", "radio": "旧收音机", "perfume": "香水瓶", "sheep": "数羊", "slipper": "毛绒拖鞋",
	"sleeper": "被子里的大人", "mirror": "镜子里的妈妈", "mirror2": "镜子里的妈妈", "hatstand": "衣帽架",
	"slug": "鼻涕虫", "leakpipe": "漏水管", "freezer": "老冰柜", "furnace": "烧红的老锅炉", "icebox": "冰柜里的东西",
	"washer": "洗衣机·洗涤", "washer2": "洗衣机·甩干",
	"stray": "野狗", "lamppost": "歪脖子路灯", "umbrella": "黑雨伞", "car": "那辆开走的车", "car2": "爆了胎的车",
	"light_green": "路口的红绿灯·绿灯", "light_red": "路口的红绿灯·红灯", "streetman": "路灯下等车的人"}
## 单位的中文名：表里没有就读技能配置的 name，再退回目标物的 name（19 的新 Boss 都走配置）
static func unit_name(k: String) -> String:
	return str(UNIT_NAME.get(k, HERO_NAME.get(k, Data.unit_def(k).get("name", Rules.OBJ.get(k, {}).get("name", k)))))

## Boss 的被动（15 §7）：图标 + 一句话
const BOSS_TRAIT := {"bedbeast": [["burn"], "厚被子：不会燃烧（火伤害照吃）"],
	"drainer": [["wet", "pool"], "一直潮湿、不受水伤害；电伤害翻倍"],
	"oak": [["burn"], "湿树皮：不会燃烧（火伤害照吃）；不会移动"],
	"oak2": [["burn"], "湿树皮：不会燃烧（火伤害照吃）"],
	"oak3": [["fire"], "树干透了：会燃烧"]}
const IMMUNE := {"fire01": [["fire", "flare"], "免疫火焰和爆炸伤害，自己不会燃烧"], "water01": [["wet"], "免疫水伤害；被点燃会立刻变潮湿"],
	"elec01": [["zap"], "免疫电伤害"], "poison01": [["poison"], "中毒不扣它的血；毒爆反而回 1 血"],
	"frost01": [["ice"], "免疫霜和冰刺，不会被冻住；站在冰面上不打滑；怕火（火伤害 +1）"],
	"wax01": [["wax"], "免疫蜡；火攻不会让它燃烧，反而回 1 血"],
	"grass01": [["thorns", "grass"], "不受荆棘和草攻的伤害；回合开始站在草上回 1 血"],
	"wind01": [["pit", "pinwheel"], "会飞，不掉坑；不吃地面效果，不受风攻伤害；怕火（多 1 层燃烧）"],
	"train01": [["wall"], "铁皮：每轮第一次受伤 −1，推不动（坐玩具轨道照样走）"],
	"bubble01": [["bubble", "wet"], "不受水伤害；在泡沫上不滑；倒下时留一片泡沫"],
	"tooth01": [["wing", "crack"], "会飞，不掉坑；走过裂地板不会踩裂"],
	"doll01": [["teddy", "bomb"], "棉花：爆炸伤害 −1，第一回合最大血量 +1"]}

## extra: hidden, blind, act{icon,dmg,name,effect,order,big,scared,charmed}（敌人这一轮用哪招）, threat{n,dmg,lethal}（我方站的格子有几只敌人够得到，40）
func show_info(unit, ground: String, intent_icon := "", turns := 0, extra := {}) -> void:
	for c in info_box.get_children():
		info_box.remove_child(c)
		c.queue_free()
	info.size = Vector2.ZERO
	if unit == null and ground == "":
		info.visible = false
		return
	info.visible = true
	if unit:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var col: Color = UnitView.ELEM_COL.get(unit.kind, Color.WHITE)
		if unit.side == "enemy": col = Color(1, 0.45, 0.4)
		elif unit.side == "target": col = Color(0.7, 0.9, 1.0)
		var t_icon := "chrysalis" if unit.kind == "cocoon" else "globe"
		row.add_child(_icon(HERO_ICON.get(unit.kind, t_icon if unit.side == "target" else (intent_icon if intent_icon != "" else "skull")), 26, col))
		row.add_child(_label(unit_name(unit.kind), 20, col.lightened(0.2)))
		info_box.add_child(row)
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 2)
		var hp_col: Color = Color("50d8bd") if unit.side != "enemy" else Color(0.95, 0.3, 0.3)
		if unit.max_hp + unit.shield > 14:
			# 血多（敌人血量翻倍以后的首领）：一格图标 + 数字，不然一排放不下
			pips.add_child(_icon("hp", 14, hp_col))
			pips.add_child(_label("%d/%d" % [unit.hp, unit.max_hp], 16, hp_col.lightened(0.3)))
			if unit.shield > 0:
				pips.add_child(_icon("shield", 15, Color(1, 0.7, 0.25)))
				pips.add_child(_label(str(unit.shield), 16, Color(1, 0.8, 0.45)))
		else:
			for i in unit.max_hp:
				pips.add_child(_icon("hp", 14, hp_col if i < unit.hp else Color(0.25, 0.12, 0.12)))
			for i in unit.shield: pips.add_child(_icon("shield", 15, Color(1, 0.7, 0.25)))
		if unit.side != "target":
			pips.add_child(Control.new())
			pips.add_child(_icon("move", 16, Color(0.8, 0.85, 1)))
			pips.add_child(_label(str(unit.move_range()), 15))
		info_box.add_child(pips)
		# 轮到它时用哪一招、第几个行动（40：不预告，右键看范围）/ 敌方回合有几只敌人够得到它
		var it: Dictionary = extra.get("act", {})
		if not it.is_empty():
			var nth := "第 %d 个行动，" % int(it["order"]) if int(it.get("order", 0)) > 0 else ""
			if it.get("scared", false):
				_row([["fear", Color(0.8, 0.7, 1.0)]], "恐惧：下次轮到它时只会逃开，不攻击")
			elif it.get("charmed", false):
				_row([["thread", Color(1.0, 0.6, 0.85)]], "傀儡：下次轮到它时会打离它最近的另一个敌人")
			else:
				var lead := "蓄力！这个敌方回合放大招" if it.get("big", false) else "敌方回合"
				_row([[it["icon"], Color(1, 0.35, 0.3)], str(it["dmg"])], "%s：%s「%s」。%s" % [lead, nth, it["name"], it.get("effect", "")])
				if int(it.get("lash", 0)) > 0:
					_row([["claw", Color(1, 0.45, 0.35)], str(it["lash"])], "首领：轮到它时谁都打不到，就隔空打离它最近的一只（不管射程）")
			_row([["eye", Color(0.55, 0.9, 0.85)]], "右键看它能走到哪、打到哪；按住 Ctrl 看全场")
		var th: Dictionary = extra.get("threat", {})
		if not th.is_empty():
			_row([["skull" if th.get("lethal", false) else "hp", C_BAD], "%d" % int(th["n"])], "站在这里，敌方回合有 %d 只敌人够得到它（最多 -%d%s）" % [int(th["n"]), int(th["dmg"]), "，可能会倒下" if th.get("lethal", false) else ""])
		# 状态
		if unit.shield > 0: _row([["shield", Color(1, 0.7, 0.25)], str(unit.shield)], "护盾：先抵挡伤害，整场战斗有效")
		if unit.burn > 0: _row([["burn", C_FIRE], str(unit.burn)], "燃烧：每回合 -1 血，并烧掉 1 点血量上限；层数每回合 -1；进水洼可扑灭")
		if unit.poison > 0: _row([["poison", C_POISON], "%d/5" % unit.poison], "中毒：每回合 -1 血，并传给相邻单位 1 层；满 5 层毒爆 -3 血")
		if unit.wet: _row([["wet", C_WATER]], "潮湿：受到的电伤害翻倍；下次着火只会被烘干")
		if unit.frozen > 0 and unit.bubbled: _row([["bubble", Color(0.6, 0.85, 1.0)], str(unit.frozen)], "困泡：被泡泡困住，规则同冻结：不能移动、不能行动，轮到它也跳过；下一次受伤泡泡破掉、挡掉这一下；被推会一直滑到撞上")
		elif unit.frozen > 0: _row([["ice", Color(0.6, 0.85, 1.0)], str(unit.frozen)], "冻结：不能移动、不能行动，轮到它也跳过；下一次受伤被冰挡掉；被推会一直滑到撞上；绝缘；中毒暂停")
		elif unit.chill > 0: _row([["slide", Color(0.7, 0.9, 1.0)]], "冰冷：被推时会一直滑；再吃一次霜攻或水攻就冻结")
		if unit.rooted > 0: _row([["wax", Color(1.0, 0.88, 0.62)]], "定身：不能移动，可以攻击；被推、被火攻打中时解除（火攻多烧 2 层）；绝缘")
		if unit.rage > 0: _row([["rage", Color(1, 0.4, 0.1)], str(unit.rage)], "狂怒：还剩 %d 回合；每回合开始火翼灼烧周围 8 格" % unit.rage)
		if extra.get("hidden", false): _row([["eye", Color(0.7, 0.9, 0.6)], ["shot", C_BAD], ["lob", C_BAD], "✕"], "藏在高草里：不会被射击、抛射选中")
		if extra.get("blind", false): _row([["fog", Color(0.85, 0.85, 0.9)], ["shot", C_BAD], ["lob", C_BAD], "✕"], "在雾里：不能射击、抛射")
		if IMMUNE.has(unit.kind):
			var im: Array = IMMUNE[unit.kind]
			var items := []
			for ic in im[0]: items.append([ic, Color(0.75, 0.75, 0.8)])
			items.append("✕")
			_row(items, im[1])
		if unit.side == "enemy" and unit.affix != "":
			var ad: Dictionary = Rules.AFFIX.get(unit.affix, {})
			_row([["star", Color(0.85, 0.55, 1.0)], [str(ad.get("icon", "star")), Color(0.85, 0.55, 1.0)]], "精英 · %s：%s" % [ad.get("name", unit.affix), ad.get("text", "")])
		if unit.side == "enemy" and BOSS_TRAIT.has(unit.kind):
			var bt: Array = BOSS_TRAIT[unit.kind]
			var items := []
			for ic in bt[0]: items.append([ic, Color(1.0, 0.8, 0.35)])
			_row(items, bt[1])
		var kd: Dictionary = Rules.unit_rule(unit).get("kindling", {})
		if unit.side == "enemy" and not kd.is_empty():
			_row([["grass", Color(0.6, 0.95, 0.4)], ["fire", Color(1.0, 0.55, 0.2)]], "草身：被点着时脚下的空地、草地也烧起来" + ("；烧着死掉，原地留一堆火" if kd.get("on_death", false) else ""))
		var trt: Dictionary = Rules.unit_rule(unit).get("trait", {})
		if unit.side == "enemy" and not trt.is_empty():
			# 机制 Boss 的「怎么打它」（19 §1）+ 现在的状态
			var items := []
			for ic in trt.get("icons", []): items.append([ic, Color(1.0, 0.8, 0.35)])
			var tx := str(trt.get("text", ""))
			if extra.has("guard_now"): tx += "。" + str(extra["guard_now"])
			_row(items, tx)
		var cyd: Dictionary = EnemyAI.cycle_of(unit.kind)
		if unit.side == "enemy" and not cyd.is_empty() and unit.cyc > 0:
			_row([["hourglass", Color(0.7, 0.85, 1.0)], str(unit.cyc)], "再过 %d 轮换成「%s」" % [unit.cyc, Data.unit_def(str(cyd.get("to", ""))).get("name", "")])
		if unit.side == "enemy" and unit.clock > 0:
			var ck: Dictionary = EnemyAI.clock_of(unit.kind)
			var big := str(ck.get("skill", ""))
			var txt := "蓄力中，这个敌方回合就放「%s」" % big if unit.clock == 1 else "再过 %d 轮放「%s」" % [unit.clock - 1, big]
			_row([["hourglass", Color(1.0, 0.85, 0.5)], str(unit.clock)], "时钟：%s；每 %d 轮一次。%s" % [txt, int(ck.get("every", 3)), str(EnemyAI.skill_data(big).get("effect", ""))])
		if unit.side == "enemy" and unit.gates.size():
			var gate: int = unit.next_gate()
			var ptxt := "第 %d / %d 阶段" % [unit.phase + 1, unit.gates.size() + 1]
			if gate > 0: ptxt += "：血量降到 %d 时卡住（多出来的伤害作废），然后换下一阶段" % gate
			else: ptxt += "：最后一个阶段"
			_row([["leaf", Color(0.75, 1.0, 0.5)], "%d/%d" % [unit.phase + 1, unit.gates.size() + 1]], ptxt)
		if unit.side == "enemy" and unit.flee:
			_row([["move", Color(1.0, 0.8, 0.4)]], "逃跑者：不攻击，每回合往出口跑；跑到出口就输。挡住它的路，或者在它跑掉之前打倒它")
		if unit.side == "target" and Rules.obj_role(unit) == "destroy":
			_row([["chrysalis", Color(0.9, 0.9, 0.8)]], str(Rules.OBJ.get(unit.kind, {}).get("text", "摧毁目标")))
		elif unit.side == "target":
			_row([["globe", Color(0.7, 0.9, 1)]], "被打碎就输：不能移动，也不能被推动")
			_row([["burn", Color(0.75, 0.75, 0.8)], ["poison", Color(0.75, 0.75, 0.8)], ["wet", Color(0.75, 0.75, 0.8)], "✕"], "不吃燃烧、中毒、潮湿：只有直接伤害能打碎它")
	if ground != "":
		if unit: info_box.add_child(HSeparator.new())
		_terrain_card(ground, turns)
	info.reset_size()
	_layout.call_deferred()

# ---------------------------------------------------------------- 横幅 / 全屏
func show_banner(txt: String, icon: String, col: Color, sub := "", dur := 1.3) -> void:
	if banner: banner.queue_free()
	banner = Control.new()
	banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner)
	# 回合横幅是一条缎带（37）：颜色偏红的用暗红缎带，其余用夜色缎带
	var band := NinePatchRect.new()
	band.texture = UIKit.ui_tex("ribbon_ember" if col.r > col.b + 0.25 and col.g < 0.7 else "ribbon_night")
	band.patch_margin_left = 64; band.patch_margin_right = 64; band.patch_margin_top = 22; band.patch_margin_bottom = 22
	band.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	band.offset_left = 220; band.offset_right = -220
	band.offset_top = -66; band.offset_bottom = 66
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(band)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	row.offset_top = -50; row.offset_bottom = 50
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(row)
	if icon != "": row.add_child(_icon(icon, 64, col))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_label(txt, 50, col))
	if sub != "": v.add_child(_label(sub, 20, Color(0.85, 0.85, 0.9, 0.8)))
	row.add_child(v)
	banner.modulate = Color(1, 1, 1, 0)
	band.scale = Vector2(1, 0.1)
	band.pivot_offset = Vector2(0, 66)
	var tw := banner.create_tween()
	tw.set_parallel(true)
	tw.tween_property(banner, "modulate:a", 1.0, 0.18)
	tw.tween_property(band, "scale:y", 1.0, 0.25).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(row, "position:x", row.position.x, 0.4).from(row.position.x - 60).set_trans(Tween.TRANS_EXPO)
	tw.chain().tween_interval(dur)
	tw.chain().tween_property(banner, "modulate:a", 0.0, 0.3)
	var b := banner
	tw.chain().tween_callback(func(): if is_instance_valid(b): b.queue_free())

## 关卡开场：黑屏，巨大的白字写这关的核心玩法，然后黑幕淡出露出棋盘。
## 黑幕立刻盖上（挡住布置棋盘的那一帧）；黑幕开始淡出时发 card_revealing，镜头可以同时运镜。
var card_layer: CanvasLayer
signal card_revealing     # 黑幕开始淡出


func title_card(word: String, sub: String) -> void:
	if card_layer: card_layer.queue_free()
	card_layer = CanvasLayer.new()
	card_layer.layer = 20                      # 盖住 HUD 和遮幅，暂停菜单（30）仍在最上面
	add_child(card_layer)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_STOP   # 开场期间挡住点击
	black.theme = root.theme
	card_layer.add_child(black)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.add_child(box)
	var big := Label.new()
	big.text = word
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var vs := get_viewport().get_visible_rect().size
	var h := vs.y
	# 大字：英文单词，字号最大到画面高度 45%，按实际字宽收到画面宽度 88% 以内
	var font: Font = root.theme.default_font if root.theme and root.theme.default_font else ThemeDB.fallback_font
	var big_px := int(h * 0.45)
	var w0: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, big_px).x
	if w0 > vs.x * 0.88: big_px = int(big_px * vs.x * 0.88 / w0)
	big.add_theme_font_size_override("font_size", big_px)
	big.add_theme_color_override("font_color", Color.WHITE)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(big)
	var small := Label.new()
	small.text = sub
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	small.add_theme_font_size_override("font_size", int(min(h * 0.09, vs.x * 0.85 / maxi(1, sub.length()))))
	small.add_theme_color_override("font_color", Color(0.75, 0.75, 0.78))
	small.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(small)
	big.modulate.a = 0.0
	small.modulate.a = 0.0
	await get_tree().process_frame
	if not is_inside_tree(): return      # 开场期间从暂停菜单换了关
	big.pivot_offset = big.size / 2.0
	# 黑屏上先一声心跳，再让大字砸出来
	Audio.sfx("heartbeat", -4.0, 0.0)
	await get_tree().create_timer(0.55, false).timeout
	if not is_inside_tree(): return
	Audio.sfx("flash_impact", -3.0, 0.0, 0.8)
	big.scale = Vector2(1.12, 1.12)
	var tw := big.create_tween().set_parallel(true)
	tw.tween_property(big, "modulate:a", 1.0, 0.08)
	tw.tween_property(big, "scale", Vector2(1.0, 1.0), 2.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(small, "modulate:a", 1.0, 0.6).set_delay(0.45)
	await get_tree().create_timer(2.0, false).timeout
	if not is_inside_tree(): return
	# 黑幕淡出，字跟着散掉
	var out := black.create_tween().set_parallel(true)
	out.tween_property(box, "modulate:a", 0.0, 0.5)
	out.tween_property(black, "color:a", 0.0, 1.1).set_delay(0.25).set_trans(Tween.TRANS_SINE)
	var layer := card_layer
	out.chain().tween_callback(func():
		if is_instance_valid(layer): layer.queue_free())
	await get_tree().create_timer(0.3, false).timeout
	if not is_inside_tree(): return
	card_revealing.emit()

func float_text(screen_pos: Vector2, txt: String, col: Color, size := 34, icon := "") -> void:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 2)
	if icon != "": h.add_child(_icon(icon, size, col))
	if txt != "": h.add_child(_label(txt, size, col))
	root.add_child(h)
	h.position = screen_pos - Vector2(30, 20)
	h.scale = Vector2(0.4, 0.4)
	var tw := h.create_tween()
	tw.tween_property(h, "scale", Vector2(1.15, 1.15), 0.12).set_trans(Tween.TRANS_BACK)
	tw.tween_property(h, "scale", Vector2.ONE, 0.1)
	tw.parallel().tween_property(h, "position:y", h.position.y - 46, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(h, "modulate:a", 0.0, 0.35)
	tw.tween_callback(h.queue_free)

## 一颗心力宝石从屏幕某处飞向顶部
func fly_heart(from: Vector2) -> void:
	var g := _icon("heart", 34, Color(1, 0.45, 0.55))
	root.add_child(g)
	g.position = from - Vector2(17, 17)
	var to := heart_screen_pos() - Vector2(17, 17)
	var tw := g.create_tween()
	var mid := (g.position + to) * 0.5 + Vector2(0, -120)
	tw.tween_method(func(k: float):
		var a := g.position
		var p := (1 - k) * (1 - k) * (from - Vector2(17, 17)) + 2 * (1 - k) * k * mid + k * k * to
		g.position = p, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(g.queue_free)

func clear_overlay() -> void:
	if overlay: overlay.queue_free()
	overlay = null

func _overlay_base(alpha := 0.82) -> Control:
	clear_overlay()
	overlay = ColorRect.new()
	(overlay as ColorRect).color = Color(1, 1, 1, alpha)
	var dusk := ShaderMaterial.new()
	dusk.shader = preload("res://night/dusk.gdshader")
	overlay.material = dusk
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	return overlay

## 选 3 只出战（pool = 这一局带来的队伍；loadouts = 每只的配装，空 = 全部技能）
## extras（一局里，21）：{volunteer: {kind, type}, bonds: [{a, b, type}], levels: {kind: 等级}}
func show_select(level_title: String, goal_icon_name: String, goal_txt: String, preselect: Array, pool: Array = [], loadouts := {}, extras := {}) -> void:
	if pool.is_empty(): pool = HERO_NAME.keys()
	var need := mini(3, pool.size())
	var o := _overlay_base(1.)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 26)
	v.position = Vector2(-599, -301)
	v.custom_minimum_size = Vector2(1198, 602)
	o.add_child(v)
	# 缎带标题 + 目标药丸（37）
	v.add_child(UIKit.ribbon(level_title, "ember" if goal_icon_name == "crown" else "night", 36))
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 14)
	head.add_child(UIKit.pill(goal_txt, Color(1, 0.82, 0.55), goal_icon_name, 18, true))
	head.add_child(_label("选%s只上场" % ["零", "一", "两", "三"][need], 18, Color("b2becc")))
	v.add_child(head)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	v.add_child(row)
	var chosen := preselect.duplicate()
	var go := Button.new()
	var cards := {}
	var refresh := func():
		for k in cards:
			var on: bool = chosen.has(k)
			cards[k].add_theme_stylebox_override("normal", UIKit.paper("brass" if on else "ash", "card", 10))
			var hs: StyleBox = UIKit.paper("brass" if on else "ash", "card", 10)
			if hs is StyleBoxTexture: hs.modulate_color = Color(1.25, 1.2, 1.15)
			cards[k].add_theme_stylebox_override("hover", hs)
			cards[k].add_theme_stylebox_override("pressed", hs)
			cards[k].modulate = Color.WHITE if on else Color(0.62, 0.65, 0.74)
			var pk: Control = cards[k].get_node("Picked")
			if on and not pk.visible:     # 盖一个"出战"小章
				pk.scale = Vector2(1.6, 1.6)
				pk.modulate.a = 0.0
				var tw := pk.create_tween().set_parallel(true)
				tw.tween_property(pk, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(pk, "modulate:a", 1.0, 0.12)
			pk.visible = on
		go.disabled = chosen.size() != need
	for k in pool:
		var col: Color = UnitView.ELEM_COL[k]
		var b := Button.new()
		b.custom_minimum_size = Vector2(272, 372)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var d: Dictionary = Data.unit_def(k)
		b.tooltip_text = str(d.get("role", ""))
		var vol: Dictionary = extras.get("volunteer", {})
		var my_bond := {}
		for bd in extras.get("bonds", []):
			if bd["a"] == k or bd["b"] == k: my_bond = bd
		if not my_bond.is_empty(): b.tooltip_text += "\n" + Bonds.bond_text(my_bond)
		if vol.get("kind", "") == k: b.tooltip_text += "\n" + Bonds.vol_text(vol)
		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_theme_constant_override("separation", 10)
		b.add_child(cv)
		cv.add_child(_portrait(k, 252))
		var seal := HBoxContainer.new()
		seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seal.alignment = BoxContainer.ALIGNMENT_CENTER
		seal.add_child(_icon(HERO_ICON[k], 22, col))
		cv.add_child(seal)
		var nl := _label(HERO_NAME[k], 23, Color("f5e6ca"))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seal.add_child(nl)
		if not my_bond.is_empty():
			var bdef := Bonds.bond_def(str(my_bond["type"]))
			seal.add_child(_icon(str(bdef.get("icon", "love")), 18, Color(str(bdef.get("color", "ffffff")))))
		var stats := HBoxContainer.new()
		stats.alignment = BoxContainer.ALIGNMENT_CENTER
		stats.add_theme_constant_override("separation", 4)
		stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 一局里：伤痕、升级改过的血量上限和移动（21）
		var hm: Dictionary = extras.get("hero_mods", {}).get(k, {})
		var hp_n := maxi(1, int(d.get("hp", 3)) + int(hm.get("max_hp", 0)))
		for i in hp_n: stats.add_child(_icon("hp", 13, Color("50d8bd")))
		stats.add_child(_label("  ", 10))
		stats.add_child(_icon("move", 18, Color(0.8, 0.85, 1)))
		stats.add_child(_label(str(int(d.get("move", 3)) + int(hm.get("move", 0))), 18))
		var lv := int(extras.get("levels", {}).get(k, 1))
		if lv > 1: stats.add_child(_label("  Lv%d" % lv, 17, Color("ffd18a")))
		cv.add_child(stats)
		var lo: Array = loadouts.get(k, [])
		if not lo.is_empty():
			var sk_row := HBoxContainer.new()
			sk_row.alignment = BoxContainer.ALIGNMENT_CENTER
			sk_row.add_theme_constant_override("separation", 6)
			sk_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for sid in lo:
				var e := Profile.entry(k, sid)
				if e.is_empty(): continue   # 附属技能不显示
				var si := Profile.skill_info(k, sid)
				sk_row.add_child(_icon(UIKit.skill_icon(si), 22, UIKit.skill_color(k, si)))
			cv.add_child(sk_row)
		var kk: String = k
		b.pressed.connect(func():
			Audio.sfx("ui_click", -4.0)
			if chosen.has(kk): chosen.erase(kk)
			elif chosen.size() < need: chosen.append(kk)
			refresh.call())
		var pick := UIKit.pill("出战", Color("ffc978"), "sword", 16, true)
		pick.name = "Picked"
		pick.position = Vector2(176, 12)
		pick.rotation_degrees = 9.0
		b.add_child(pick)
		if vol.get("kind", "") == k:
			# 请战气泡（21）：卡片左上角冒出来
			var bub := PanelContainer.new()
			bub.name = "Volunteer"
			bub.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bub.add_theme_stylebox_override("panel", _round_style(Color("fff3d6"), Color("e8a33c"), 16))
			bub.position = Vector2(-14, -26)
			var bh := HBoxContainer.new()
			bh.add_theme_constant_override("separation", 6)
			bh.add_child(_icon("volunteer", 20, Color("b8621b")))
			bh.add_child(_label(str(Bonds.vol_def(str(vol["type"])).get("say", "我想上！")), 18, Color("5a2d0c")))
			bub.add_child(bh)
			b.add_child(bub)
		cards[k] = b
		row.add_child(b)
		UIKit.lift(b, [-1.5, 1.0, -0.5, 1.5, -1.0][cards.size() % 5], 1.03)
	# 请战、羁绊的说明（21）
	var notes := []
	var vol0: Dictionary = extras.get("volunteer", {})
	if not vol0.is_empty() and pool.has(vol0["kind"]):
		var vd := Bonds.vol_def(str(vol0["type"]))
		notes.append(["volunteer", Color("ffcf7a"), "%s请战（%s）：选它上场，%s" % [HERO_NAME.get(vol0["kind"], vol0["kind"]), vd.get("name", ""), vd.get("text", "")]])
	for bd in extras.get("bonds", []):
		if pool.has(bd["a"]) and pool.has(bd["b"]):
			var bdef := Bonds.bond_def(str(bd["type"]))
			notes.append([str(bdef.get("icon", "love")), Color(str(bdef.get("color", "ffffff"))), Bonds.bond_text(bd)])
	for n in notes:
		var nr := HBoxContainer.new()
		nr.alignment = BoxContainer.ALIGNMENT_CENTER
		nr.add_theme_constant_override("separation", 8)
		nr.add_child(_icon(n[0], 20, n[1]))
		nr.add_child(_label(n[2], 17, Color("e6dccb")))
		v.add_child(nr)
	if notes.size(): v.add_theme_constant_override("separation", 14)
	go.text = "进入房间    ›"
	go.add_theme_font_size_override("font_size", 22)
	go.custom_minimum_size = Vector2(220, 62)
	go.add_theme_stylebox_override("normal", UIKit.box(Color("643e23"), Color("efbd72"), 31, 1))
	go.add_theme_stylebox_override("hover", UIKit.box(Color("8b5325"), Color("ffdfa8"), 31, 1))
	go.add_theme_stylebox_override("pressed", UIKit.box(Color("8b5325"), Color.WHITE, 31, 1))
	go.add_theme_stylebox_override("disabled", UIKit.box(Color(0.1, 0.1, 0.1, 0.6), Color(0.3, 0.3, 0.3, 0.3), 31, 1))
	go.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	go.pressed.connect(func():
		Audio.sfx("ui_confirm")
		var order := pool.filter(func(x): return chosen.has(x))
		clear_overlay()
		heroes_chosen.emit(order))
	var gor := HBoxContainer.new()
	gor.alignment = BoxContainer.ALIGNMENT_CENTER
	gor.add_child(go)
	v.add_child(gor)
	refresh.call()
	UIKit.deal(cards.values(), 0.08)

## 遗物 / 契约三选一（可以跳过）。选完发 relic_chosen(id)，跳过发 relic_chosen("")
## 策划案 37 §3：三张像塔罗牌一样的卡发下来，圆章里的图标浮着；和队伍合拍的卡角上贴一颗"共鸣"星
func show_relic_reward(title: String, sub: String, ids: Array, owned: Array, party: Array) -> void:
	last_offer = ids.duplicate()
	var o := _overlay_base(0.9)
	var dust := Control.new()
	dust.set_anchors_preset(Control.PRESET_FULL_RECT)
	dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(dust)
	UIKit.motes(dust, 30, Color(0.85, 0.7, 1.0))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	o.add_child(v)
	v.add_child(UIKit.heading(title, sub, "moon" if not title.contains("契约") else "ember", 36))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 34)
	v.add_child(row)
	# 和已有遗物、队伍元素重合的，卡角贴"共鸣"
	var mine := Relics.party_elems(party)
	for oid in owned:
		for el in Relics.elems(oid):
			if not mine.has(el): mine.append(el)
	var cards := []
	# 卡下面一条演示（13 §7）：鼠标放在哪张卡上，就把那件遗物在小棋盘上放两遍（没有它 → 有了它）
	var strip := UIKit.paper_panel("ash", "paper", 12)
	strip.custom_minimum_size = Vector2(420, 214)
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var show_demo := func(rid: String):
		if not is_instance_valid(strip) or str(strip.get_meta("for", "")) == rid: return
		strip.set_meta("for", rid)
		UIKit.clear(strip)
		strip.add_child(SkillDemo.relic_view(rid, 150, "reward"))
	for id in ids:
		var c := _relic_card(id, Relics.elems(id).any(func(el): return mine.has(el)))
		row.add_child(c)
		cards.append(c)
		UIKit.lift(c, [-2.5, 0.0, 2.5][(cards.size() - 1) % 3] if ids.size() == 3 else 0.0, 1.05)
		var rid: String = id
		c.mouse_entered.connect(func(): show_demo.call(rid))
	UIKit.deal(cards, 0.12, 0.5)
	if ids.size():
		v.add_child(strip)
		show_demo.call(str(ids[0]))
	var skip := UIKit.paper_button("跳过", "ash", 18)
	skip.custom_minimum_size = Vector2(140, 48)
	skip.tooltip_text = "什么都不拿"
	skip.pressed.connect(func():
		clear_overlay()
		relic_chosen.emit(""))
	var sr := HBoxContainer.new()
	sr.alignment = BoxContainer.ALIGNMENT_CENTER
	sr.add_child(skip)
	v.add_child(sr)

const RARITY_TONE := {"common": "ash", "rare": "moon", "legendary": "brass", "contract": "ember", "resonance": "jade", "exclusive": "plum", "event": "plum", "glitch": "glitch"}

func _relic_card(id: String, synergy: bool) -> Button:
	var d := Relics.def(id)
	var rc := Relics.color(id)
	var els: Array = d.get("element", [])
	var ec: Color = Relics.ELEM_COL.get(els[0], rc) if els.size() else rc
	var tone: String = RARITY_TONE.get(str(d.get("rarity", "")), "brass")
	var b := Button.new()
	b.custom_minimum_size = Vector2(290, 370)
	b.add_theme_stylebox_override("normal", UIKit.paper(tone, "card"))
	var hs: StyleBox = UIKit.paper(tone, "card")
	if hs is StyleBoxTexture: hs.modulate_color = Color(1.25, 1.2, 1.15)
	b.add_theme_stylebox_override("hover", hs)
	b.add_theme_stylebox_override("pressed", hs)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var cv := VBoxContainer.new()
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.offset_left = 22; cv.offset_right = -22; cv.offset_top = 26; cv.offset_bottom = -22
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_theme_constant_override("separation", 10)
	b.add_child(cv)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(120, 120)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := UIKit.medal(str(d.get("icon", "act")), ec, 120, rc)
	holder.add_child(m)
	UIKit.bob(m, 4.0, 2.6)
	cv.add_child(holder)
	var nl := _label(d["name"], 26, Color("f5e6ca"))
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(nl)
	var meta := HBoxContainer.new()
	meta.alignment = BoxContainer.ALIGNMENT_CENTER
	meta.add_theme_constant_override("separation", 6)
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta.add_child(UIKit.pill(Relics.RARITY_NAME.get(d["rarity"], ""), rc, "", 13, true))
	for el in els: meta.add_child(UIKit.pill(el, Relics.ELEM_COL.get(el, Color.WHITE), "", 13))
	cv.add_child(meta)
	var tx := Label.new()
	tx.text = d["text"]
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tx.custom_minimum_size = Vector2(240, 0)
	tx.add_theme_font_size_override("font_size", 17)
	tx.add_theme_color_override("font_color", Color(0.9, 0.88, 0.93))
	tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(tx)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 10)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	var kw: Array = d.get("keywords", [])
	if kw.size(): foot.add_child(_label("  ·  ".join(kw), 13, Color(0.62, 0.6, 0.7)))
	cv.add_child(foot)
	if d.get("both_sides", false):
		var bs := UIKit.pill("敌我通用", Color(1, 0.6, 0.5), "", 13)
		bs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(bs)
	if synergy:
		# 角上贴一颗星：和队伍 / 已有遗物的元素合拍
		var st := UIKit.pill("共鸣", Color(0.5, 1.0, 0.8), "star", 14, true)
		st.position = Vector2(196, -14)
		st.rotation_degrees = 8.0
		b.add_child(st)
	b.tooltip_text = relic_tip(id)
	b.pressed.connect(func():
		Audio.sfx("ui_confirm")
		clear_overlay()
		relic_chosen.emit(id))
	return b

## in_run：从安全屋出发的一局。打通最后一夜 = 通关回家；失败时可以再试，也可以回家（结算）
func show_result(win: bool, last_level: bool, in_run := false) -> void:
	var o := _overlay_base(0.0)
	(o.material as ShaderMaterial).set_shader_parameter("dawn",1.0 if win else 0.0)
	var tw := o.create_tween()
	tw.tween_property(o, "color:a", 0.75, 1.0)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.position = Vector2(-330, -230)
	v.custom_minimum_size = Vector2(660, 460)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 30)
	o.add_child(v)
	var col := Color(1.0, 0.85, 0.55) if win else Color(0.85, 0.3, 0.35)
	_result_head(v, "sun" if win else "skull", col, ("黎明" if last_level else "天亮了") if win else "梦碎了", "dawn" if win else "ember")
	var acts := []
	if win:
		if not last_level: acts.append(["下一夜    ›", "next"])
		elif in_run: acts.append(["回家", "clear"])
		else: acts.append(["回到第一夜", "next"])
	else:
		acts.append(["再试一次", "retry"])
		if in_run: acts.append(["回家", "be"])
	var br := HBoxContainer.new()
	br.alignment = BoxContainer.ALIGNMENT_CENTER
	br.add_theme_constant_override("separation", 24)
	for a in acts:
		var b := Button.new()
		b.text = a[0]
		b.add_theme_font_size_override("font_size", 22)
		b.custom_minimum_size = Vector2(200, 70)
		b.add_theme_stylebox_override("normal", UIKit.box(Color(0.15, 0.12, 0.2, 0.95), col, 33, 2))
		b.add_theme_stylebox_override("hover", UIKit.box(Color(0.25, 0.2, 0.3, 1), Color.WHITE, 33, 2))
		var action: String = a[1]
		b.pressed.connect(func():
			Audio.sfx("ui_confirm")
			clear_overlay()
			result_closed.emit(action))
		br.add_child(b)
	v.add_child(br)
	if in_run and not win:
		var note := _label("回家 = 这一局结束：上场过的怪物照样算出征", 16, Color("b2becc"))
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(note)

## 一局里的一场打完（14 §1.4）：结算明细（金币、附加目标、安稳度），然后回走廊
func show_run_result(win: bool, title: String, lines: Array, be := false, retry := false) -> void:
	var o := _overlay_base(0.0)
	(o.material as ShaderMaterial).set_shader_parameter("dawn", 1.0 if win else 0.0)
	o.create_tween().tween_property(o, "color:a", 0.8, 0.8)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.position = Vector2(-380, -330)
	v.custom_minimum_size = Vector2(760, 660)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	o.add_child(v)
	var col := Color(1.0, 0.85, 0.55) if win else Color(0.85, 0.3, 0.35)
	_result_head(v, "sun" if win else ("calm" if be else "skull"), col, "孩子醒了" if be else ("天亮了" if win else ("它还在" if retry else "这一夜没守住")), "dawn" if win else "ember")
	var sub := _label(title, 20, Color("b2becc"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	# 收获写在一张纸条上，一条一个圆章（37）
	var box := UIKit.paper_panel("brass" if win else "ember", "card", 22)
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.custom_minimum_size.x = 560
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	box.add_child(lv)
	if lines.is_empty(): lines = [["act", "没有收获", "dim"]]
	var rows := []
	for ln in lines:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var c: Color = REPORT_COL.get(ln[2], Color.WHITE)
		row.add_child(UIKit.medal(ln[0], c, 34))
		var l := _label(ln[1], 19, c)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		lv.add_child(row)
		rows.append(row)
	v.add_child(box)
	UIKit.tilt(box, -0.8)
	UIKit.fade_in(rows, 0.12)
	var b := Button.new()
	b.text = "回到走廊    ›" if not be else "结算"
	b.add_theme_font_size_override("font_size", 22)
	b.custom_minimum_size = Vector2(220, 66)
	b.add_theme_stylebox_override("normal", UIKit.box(Color(0.15, 0.12, 0.2, 0.95), col, 33, 2))
	b.add_theme_stylebox_override("hover", UIKit.box(Color(0.25, 0.2, 0.3, 1), Color.WHITE, 33, 2))
	b.pressed.connect(func():
		Audio.sfx("ui_confirm")
		clear_overlay()
		result_closed.emit("corridor"))
	var br := HBoxContainer.new()
	br.alignment = BoxContainer.ALIGNMENT_CENTER
	br.add_child(b)
	v.add_child(br)

## 结算页的头：发光圆章 + 缎带大字（37）
func _result_head(v: Control, icon_name: String, col: Color, txt: String, tone: String) -> void:
	var m := UIKit.medal(icon_name, col, 96)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(m)
	UIKit.bob(m, 4.0, 2.8)
	var r := UIKit.ribbon(txt, tone, 50)
	v.add_child(r)
	UIKit.deal([r], 0.0, 0.5)

func set_visible_hud(on: bool) -> void:
	for c in root.get_children():
		if c != overlay and c != banner: c.visible = on and (c != info or info.visible) and c != tip
