extends Control
## 梦的走廊：一局在战斗之间的画面（14 §1、R6 §4）。顶栏是安稳度、金币、遗物；下面是这栋房子的 4 个房间和
## 当前房间的节点路线；主区域按节点显示：选门、任务卡二选一、Boss、战后奖励、结算。规则都在 Expedition。

signal advanced     # 每次界面因为玩家的选择而变化（测试用）

const ROOM_DOTS := 4
var run: RunState
var hud: HUD
var pause_menu
var top: HBoxContainer
var track: HBoxContainer
var body: Control
var team_row: HBoxContainer
var busy := false
var event_pick := {}          # 事件选项要先选怪物或遗物时：{opt: 选项 id, pick: 选中的}
var event_report := {}        # 刚选完的事件结果（显示一次，按"继续"以后再往下走）

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.theme()
	run = RunState.current
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://night/dusk.gdshader")
	bg.material = mat
	add_child(bg)
	var dust := Control.new()     # 夜灯下慢慢飘的光尘（37）
	dust.set_anchors_preset(Control.PRESET_FULL_RECT)
	dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dust)
	UIKit.motes(dust, 26)
	var col := UIKit.vbox(14)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 36; col.offset_right = -36; col.offset_top = 22; col.offset_bottom = -22
	add_child(col)
	top = UIKit.hbox(14)
	col.add_child(top)
	track = UIKit.hbox(0, BoxContainer.ALIGNMENT_CENTER)
	track.custom_minimum_size.y = 92
	col.add_child(track)
	body = Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	team_row = UIKit.hbox(10)
	team_row.mouse_filter = Control.MOUSE_FILTER_IGNORE     # 整条横排不挡鼠标（头像小牌自己照样能悬停）：主区域太高时按钮会落到这一排后面（2026-12-18 任务卡点不动）
	col.add_child(team_row)
	hud = HUD.new()
	add_child(hud)
	hud.set_visible_hud(false)
	TipLayer.install(self, Vector2(36, 150))
	pause_menu = preload("res://scripts/view/pause_menu.gd").new()
	pause_menu.run_mode = true
	pause_menu.room1_cleared = run != null and run.rooms.size() > 0 and run.rooms[0].get("result", "") == "clear"
	add_child(pause_menu)
	pause_menu.shade.theme = UIKit.theme()
	pause_menu.home_requested.connect(func(): Meta.abandon_run())
	Audio.play_place("corridor")
	Audio.set_intensity(0)
	if run == null or not run.expedition:
		Meta.go_home.call_deferred()
		return
	refresh.call_deferred()

# ================================================================ 刷新
func refresh() -> void:
	if run.phase != "end": RunSave.save(run.to_dict(), Meta.run)     # 每个节点（和每次买卖）都存（14 §6.1）
	_top()
	_track()
	_team()
	# 回顾页自己画走过的房子和这一夜的大家，上面的进度点和下面的头像条就收起来，给按钮留地方
	track.visible = run.phase != "end"
	team_row.visible = run.phase != "end"
	UIKit.clear(body)
	if not event_report.is_empty():
		_event_result()
		advanced.emit()
		return
	# 战后奖励先处理（遗物三选一、契约三选一、招募）
	if run.pending.size() and run.phase != "end":
		var p: Dictionary = run.pending[0]
		if p.get("kind", "") == "recruit":
			_recruit(p)
			advanced.emit()
			return
		if p.get("kind", "") == "levelup":
			TipLayer.tip("levelup")
			_levelup(p)
			advanced.emit()
			return
		TipLayer.tip("relic")
		hud.show_relic_reward(p["title"], p["sub"], p["ids"], run.relics, run.team)
		var id: String = await hud.relic_chosen
		Expedition.take_pending(run, id)
		advanced.emit()
		refresh()
		return
	match run.phase:
		"doors": _doors()
		"cards": _cards()
		"node": _node()
		"event": _event()
		"shop": _shop()
		"end": _end()
	_onboard()
	advanced.emit()

## 新手提示（23 §4）：第一次选门、选任务卡、进事件、进商店、带伤痕、结成羁绊
func _onboard() -> void:
	match run.phase:
		"doors": TipLayer.tip("doors")
		"cards": TipLayer.tip("cards")
		"event": TipLayer.tip("event")
		"shop": TipLayer.tip("shop")
	if run.phase == "cards" and run.room_index >= 1 and not Expedition.script_room(run).is_empty(): TipLayer.tip("wall")     # 第一局写死的第 2 个房间（36）：敌人用元素反应打你们
	if not run.scars.is_empty(): TipLayer.tip("scar")
	if run.bonds.size(): TipLayer.tip("bond")

# ================================================================ 顶栏（策划案 37 §3：纸标签）
func _tab(tone := "brass") -> PanelContainer:
	var p := UIKit.paper_panel(tone, "tab", 10)
	p.custom_minimum_size.y = 50
	return p

func _top() -> void:
	UIKit.clear(top)
	var where := _tab()
	var wb := UIKit.hbox(12)
	where.add_child(wb)
	var rd := Expedition.room_def(run) if run.room_index >= 0 else {}
	if rd.is_empty():
		wb.add_child(UIKit.icon("door", 30, UIKit.BRASS))
		wb.add_child(UIKit.label("走廊尽头", 24, Color("f9d8a1")))
	else:
		wb.add_child(UIKit.icon(rd.get("icon", "door"), 30, Color(str(rd.get("color", "ffffff")))))
		wb.add_child(UIKit.label("第 %d 个房间 · %s" % [run.room_index + 1, rd["name"]], 24, Color("f9d8a1")))
		var md := Expedition.mod_def(run.room().get("mod", ""))
		if not md.is_empty():
			var chip := UIKit.pill(md["name"], UIKit.TONE["plum"], "nightsky", 14)
			chip.mouse_filter = Control.MOUSE_FILTER_STOP
			chip.tooltip_text = "房间修正：%s\n%s" % [md["name"], md["text"]]
			chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			wb.add_child(chip)
	top.add_child(where)
	if run.ascension > 0:     # 长夜（32）：这一局的等级，悬停看全部效果
		var ap := _tab("moon")
		var ab := UIKit.hbox(6)
		ap.add_child(ab)
		ab.add_child(UIKit.icon("nightsky", 26, Color(0.72, 0.78, 1.0)))
		ab.add_child(UIKit.label("长夜 %d" % run.ascension, 22, Color(0.72, 0.78, 1.0)))
		ap.tooltip_text = "长夜 %d（累计生效）\n" % run.ascension + "\n".join(Ascension.lines(run.ascension))
		top.add_child(ap)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	# 安稳度
	var cp := _tab("ember")
	cp.tooltip_text = "安稳度 %d / %d\n怪物倒地一次 −1，主目标失败再 −1，归零时孩子醒来，这一局结束。\n附加目标的心形图标、完美通过一个房间可以补回来；满了以后每点换 15 金。" % [run.calm, run.calm_max()]
	var cb := UIKit.hbox(3)
	cp.add_child(cb)
	for i in run.calm_max():
		cb.add_child(UIKit.icon("calm", 26, Color("ff6b7a") if i < run.calm else Color(0.3, 0.22, 0.28)))
	top.add_child(cp)
	var gp := _tab()
	var gb := UIKit.hbox(8)
	gp.add_child(gb)
	gb.add_child(UIKit.icon("coin", 26, Color(1.0, 0.82, 0.35)))
	gb.add_child(UIKit.label(str(run.gold), 24, Color(1.0, 0.86, 0.5)))
	gp.tooltip_text = "金币：商店里买遗物和服务（商店开张之前先攒着）"
	top.add_child(gp)
	if run.relics.size():
		var rp := _tab("plum")
		# 遗物多了排成两三行、图标变小，顶栏不会比屏幕宽（否则整页被撑歪、右边出屏）
		var n := run.relics.size()
		var rows := 1 if n <= 18 else (2 if n <= 40 else 3)
		var isz: int = [26, 17, 12][rows - 1]
		var rb := GridContainer.new()
		rb.columns = ceili(n / float(rows))
		rb.add_theme_constant_override("h_separation", 4 if rows == 1 else 3)
		rb.add_theme_constant_override("v_separation", 1)
		rb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rp.add_child(rb)
		for id in run.relics:
			var d := Relics.def(id)
			var els: Array = d.get("element", [])
			var ic := UIKit.icon(str(d.get("icon", "act")), isz, Relics.ELEM_COL.get(els[0], Relics.color(id)) if els.size() else Relics.color(id))
			ic.mouse_filter = Control.MOUSE_FILTER_STOP
			ic.tooltip_text = HUD.relic_tip(id)
			rb.add_child(ic)
		top.add_child(rp)

# ================================================================ 路线：一根线串起这栋房子的 4 个房间，当前房间展开成节点
func _track() -> void:
	UIKit.clear(track)
	for i in ROOM_DOTS:
		var done: bool = i < run.rooms.size() and run.rooms[i].get("result", "") == "clear"
		var cur: bool = i == run.room_index and run.phase != "end"
		var rt: String = run.rooms[i]["type"] if i < run.rooms.size() else ""
		var rd: Dictionary = Expedition.ROOMS.get(rt, {})
		var c := Color(str(rd.get("color", "556070"))) if rt != "" else Color(0.32, 0.36, 0.45)
		var ring := UIKit.BRASS if (cur or done) else Color(0.3, 0.33, 0.4)
		var m := UIKit.medal(rd.get("icon", "door") if rt != "" else "door", c if rt != "" else Color(0.45, 0.48, 0.56), 72 if cur else 60, ring)
		m.mouse_filter = Control.MOUSE_FILTER_STOP
		m.tooltip_text = ("第 %d 个房间：%s%s" % [i + 1, rd.get("name", ""), "（守住了）" if done else ""]) if rt != "" else "第 %d 个房间（还没选门）" % [i + 1]
		if rt == "": m.modulate = Color(1, 1, 1, 0.55)
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		track.add_child(m)
		if cur:
			track.add_child(_thread(18, true))
			var nodes := Expedition.layout_nodes(run)
			for ni in nodes.size():
				var t := str(nodes[ni])
				var here := ni == run.node_index
				var nc := Color(0.95, 0.85, 0.6) if here else (Color(0.45, 0.48, 0.56) if ni < run.node_index else Color(0.7, 0.72, 0.8))
				if t == "battle_nm" and ni >= run.node_index: nc = Color(0.8, 0.55, 1.0)
				if t == "boss" and ni >= run.node_index: nc = Color(1.0, 0.6, 0.45)
				var nm := UIKit.medal({"battle": "claw", "battle_nm": "nightmare", "boss": "crown", "event": "event", "shop": "shop"}.get(t, "act"), nc, 52 if here else 36, UIKit.BRASS if here else Color(0.3, 0.32, 0.4))
				nm.mouse_filter = Control.MOUSE_FILTER_STOP
				nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				nm.tooltip_text = {"battle": "战斗：两张任务卡选一张", "battle_nm": "战斗：两张卡里有一张噩梦卡（更难，必掉遗物）", "boss": "首领：%s" % Expedition.boss_def(run).get("name", ""), "event": "事件", "shop": "商店"}.get(t, t)
				if ni < run.node_index: nm.modulate = Color(1, 1, 1, 0.6)
				track.add_child(nm)
				if here: _breathe(nm)
				if ni < nodes.size() - 1: track.add_child(_thread(26, ni < run.node_index))
			track.add_child(_thread(18, false))
		elif i < ROOM_DOTS - 1:
			track.add_child(_thread(64, done))

## 当前节点慢慢"呼吸"（放大一点再缩回）
func _breathe(c: Control) -> void:
	UIKit._pivot(c)
	var tw := c.create_tween().set_loops()
	tw.tween_property(c, "scale", Vector2(1.08, 1.08), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE)

## 串起房间的线：走过的是黄铜实线，没走的是虚线
func _thread(w: int, lit: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 8)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var y := c.size.y * 0.5
		if lit: c.draw_line(Vector2(0, y), Vector2(c.size.x, y), Color(0.85, 0.68, 0.42, 0.9), 2.0, true)
		else: c.draw_dashed_line(Vector2(0, y), Vector2(c.size.x, y), Color(0.5, 0.54, 0.64, 0.7), 2.0, 5.0, true, true))
	return c

func _gap(w: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 4)
	return c

# ================================================================ 队伍：左下角一排小立绘
func _team() -> void:
	UIKit.clear(team_row)
	for k in run.team:
		var p := UIKit.portrait(k, 50)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		var tip: String = HUD.HERO_NAME.get(k, k)
		var sc := int(run.scars.get(k, 0))
		if sc > 0: tip += "\n伤痕 %d 道：本局最大血量 −%d（商店可以包扎）" % [sc, sc]
		var lv := Bonds.level(run, k)
		var nx := Bonds.next_xp(run, k)
		tip += "\n%d 级 · 经验 %d%s" % [lv, int(run.xp.get(k, 0)), (" / %d" % nx) if nx > 0 else "（满级）"]
		var bd := Bonds.bond_of(run, k)
		if not bd.is_empty(): tip += "\n" + Bonds.bond_text(bd)
		if run.bench.has(k):
			tip += "\n%s不能上场" % {"next_battle": "下一场", "before_boss": "首领战之前", "room_end": "这个房间里"}.get(run.bench[k], "暂时")
			p.modulate = Color(1, 1, 1, 0.35)
		var chip := _tab("ember" if sc > 0 else "brass")
		chip.tooltip_text = tip
		chip.custom_minimum_size.y = 0
		var h := UIKit.hbox(4)
		chip.add_child(h)
		h.add_child(p)
		var tags := UIKit.vbox(0, BoxContainer.ALIGNMENT_CENTER)
		if lv > 1: tags.add_child(UIKit.label("Lv%d" % lv, 15, Color("ffd18a")))
		if sc > 0: tags.add_child(UIKit.label("✕".repeat(sc), 15, Color(1.0, 0.45, 0.45)))
		if not bd.is_empty():
			var bdef := Bonds.bond_def(str(bd["type"]))
			tags.add_child(UIKit.icon(str(bdef.get("icon", "love")), 18, Color(str(bdef.get("color", "ffffff")))))
		if tags.get_child_count(): h.add_child(tags)
		team_row.add_child(chip)

# ================================================================ 选门（14 §2.1、§2.2）
func _doors() -> void:
	var v := _center_col()
	v.add_child(UIKit.heading("推开哪一扇门？", "门后是孩子家里的一个房间。进去之后要打完 %d 个节点才能出来" % Expedition.layout_nodes(run).size()))
	var row := UIKit.hbox(34, BoxContainer.ALIGNMENT_CENTER)
	v.add_child(row)
	var cards := []
	for i in run.door_offer.size():
		var card := _door_card(run.door_offer[i], i)
		row.add_child(card)
		cards.append(card)
		UIKit.lift(card, [-2.0, 1.5, -1.0][i % 3])
	UIKit.deal(cards)

## 门画：assets/doors/<房子>.png（tests/door_art.tscn 在房子自己的场景里拍的）；没有就画门的图标
func _door_art(room_type: String, c: Color) -> Control:
	var path := "res://assets/doors/%s.png" % room_type
	if not ResourceLoader.exists(path):
		var icon := UIKit.icon("door", 96, c)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		return icon
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIKit.box(Color(0, 0, 0, 1), c.darkened(0.2), 8, 2))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.custom_minimum_size = Vector2(282, 150)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tr)
	return frame

## 门洞形状的画：上面是半圆拱，黄铜门框，背后透一点房间的颜色
func _arch(room_type: String, c: Color, sz: Vector2) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = sz
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var r := int(sz.x * 0.5)
	var mask := Panel.new()
	var ms := StyleBoxFlat.new()
	ms.bg_color = Color(c.r * 0.25, c.g * 0.25, c.b * 0.3)
	ms.corner_radius_top_left = r; ms.corner_radius_top_right = r
	ms.corner_radius_bottom_left = 4; ms.corner_radius_bottom_right = 4
	ms.shadow_color = Color(c.r, c.g, c.b, 0.35); ms.shadow_size = 22
	mask.add_theme_stylebox_override("panel", ms)
	mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	mask.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(mask)
	var path := "res://assets/doors/%s.png" % room_type
	if ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mask.add_child(tr)
	else:
		var ic := UIKit.icon("door", int(sz.x * 0.4), c)
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		mask.add_child(ic)
	var rim := Panel.new()
	var rs := StyleBoxFlat.new()
	rs.draw_center = false
	rs.border_color = Color(UIKit.BRASS.r, UIKit.BRASS.g, UIKit.BRASS.b, 0.85)
	rs.set_border_width_all(3)
	rs.corner_radius_top_left = r; rs.corner_radius_top_right = r
	rs.corner_radius_bottom_left = 4; rs.corner_radius_bottom_right = 4
	rim.add_theme_stylebox_override("panel", rs)
	rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(rim)
	return holder

## 门上挂的小牌：圆章 + 两三个字，悬停看全文
func _charm(icon_name: String, col: Color, cap: String, tip: String) -> Control:
	var v := UIKit.vbox(2, BoxContainer.ALIGNMENT_BEGIN)
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	v.tooltip_text = tip
	v.custom_minimum_size.x = 88
	var m := UIKit.medal(icon_name, col, 50)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(m)
	var l := UIKit.label(cap, 14, col.lerp(Color.WHITE, 0.3), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 88
	v.add_child(l)
	return v

func _door_card(d: Dictionary, i: int) -> Control:
	var rd: Dictionary = Expedition.ROOMS[d["type"]]
	var c := Color(str(rd.get("color", "ffffff")))
	var glitch: bool = d.get("glitch", false) or d["type"] == "glitch"
	var tone := "glitch" if glitch else ("ember" if rd.get("final", false) else "brass")
	var b := Button.new()
	b.custom_minimum_size = Vector2(320, 540)
	b.add_theme_stylebox_override("normal", UIKit.paper(tone, "card"))
	var hov: StyleBox = UIKit.paper(tone, "card")
	if hov is StyleBoxTexture: hov.modulate_color = Color(1.25, 1.2, 1.15)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var cv := UIKit.vbox(10, BoxContainer.ALIGNMENT_BEGIN)
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.offset_left = 22; cv.offset_right = -22; cv.offset_top = 24; cv.offset_bottom = -20
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cv)
	var arch := _arch(d["type"], c, Vector2(230, 210))
	var key := UIKit.medal(rd.get("icon", "act"), c, 54)     # 拱顶石：这栋房子的主元素
	key.position = Vector2(115 - 27, 210 - 30)
	key.mouse_filter = Control.MOUSE_FILTER_STOP
	key.tooltip_text = "这栋房子的主元素：%s" % rd.get("element", "")
	arch.add_child(key)
	cv.add_child(arch)
	var gap := Control.new()
	gap.custom_minimum_size.y = 18
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(gap)
	if rd.get("final", false):
		# 终局池（22 §1）：离开家的路，打赢就天亮
		var fl := UIKit.pill("最后一站 · 离开家的路", Color(1.0, 0.8, 0.5), "sun", 14)
		fl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(fl)
	var nm := UIKit.label(rd["name"], 36, Color("f5e6ca"))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(nm)
	if glitch:
		# 故障门（26 §2）：名字时不时变成乱码闪一下
		nm.add_theme_color_override("font_color", Color(1.0, 0.35, 1.0))
		var sub := UIKit.label(str(rd.get("sub", "")), 16, Color(0.0, 1.0, 1.0))
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(sub)
		var real: String = rd["name"]
		var tw := nm.create_tween().set_loops()
		tw.tween_interval(1.3)
		tw.tween_callback(func(): nm.text = "▓▒░" + real.substr(1) + "█"; nm.add_theme_color_override("font_color", Color(0.0, 1.0, 1.0)))
		tw.tween_interval(0.08)
		tw.tween_callback(func(): nm.text = real; nm.add_theme_color_override("font_color", Color(1.0, 0.35, 1.0)))
		tw.tween_interval(0.5)
		tw.tween_callback(func(): nm.text = "unfinished_room.tscn")
		tw.tween_interval(0.06)
		tw.tween_callback(func(): nm.text = real)
	var line := UIKit.label("“%s”" % d.get("line", rd.get("line", "")), 15, Color("a9b1c2"), true)     # 第一局写死的门（36）有自己的话
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(line)
	cv.add_child(UIKit.divider(200, c.lerp(UIKit.BRASS, 0.5)))
	# 门上挂三块小牌：元素、首领、修正 / 倾向。字只写名字，全文在悬停里
	var charms := UIKit.hbox(2, BoxContainer.ALIGNMENT_CENTER)
	var bd := Expedition.boss_of(d["type"], str(d.get("boss", "")))
	if not bd.is_empty():
		# 门后的 Boss（19 §1）：选门时就定了，写在门上（尖塔把 Boss 挂在地图顶上）
		var mech := str(bd.get("type", "")) == "mechanic"
		charms.add_child(_charm("crown", Color(1.0, 0.6, 0.45), str(bd.get("name", "")), "首领：%s%s" % [bd.get("name", ""), "\n机制首领：要按它的规矩打" if mech else ""]))
	var md := Expedition.mod_def(d["mod"])
	if not md.is_empty():
		charms.add_child(_charm("nightsky", Color(0.82, 0.72, 1.0), str(md["name"]), "房间修正：%s\n%s" % [md["name"], md["text"]]))
	var bias: Dictionary = Expedition.BIAS.get(d["bias"], {})
	if not bias.is_empty():
		charms.add_child(_charm(bias["icon"], Color(1.0, 0.84, 0.45), "多给" + str(bias["name"]), "倾向：%s\n%s" % [bias["name"], bias["text"]]))
	cv.add_child(charms)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(fill)
	# 难度：几轮月亮
	var ri := run.room_index + 1
	var dots := UIKit.hbox(4, BoxContainer.ALIGNMENT_CENTER)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ROOM_DOTS:
		dots.add_child(UIKit.icon("moon", 20, Color(1.0, 0.65, 0.5) if k <= ri else Color(0.3, 0.3, 0.38)))
	cv.add_child(dots)
	b.tooltip_text = "难度 %d / %d" % [ri + 1, ROOM_DOTS]
	b.pressed.connect(func():
		if busy: return
		Audio.sfx("ui_confirm")
		Expedition.choose_door(run, i)
		refresh())
	return b

# ================================================================ 任务卡二选一（14 §3）
func _cards() -> void:
	var v := _center_col()
	var nm := Expedition.node_type(run) == "battle_nm"
	v.add_child(UIKit.heading("今晚守哪里？" if run.card_offer.size() > 1 else "今晚守这里", "没选的那张卡会消失。噩梦卡更难，但赢了必掉一件稀有以上的遗物" if nm else "选一张任务卡。卡上写的敌人和增援就是会出现的全部", "night"))
	var row := UIKit.hbox(44, BoxContainer.ALIGNMENT_CENTER)
	v.add_child(row)
	var cols := []
	for i in run.card_offer.size():
		var col := UIKit.vbox(18)
		col.add_child(mission_card(run.card_offer[i]))
		var b := UIKit.button("噩梦：接下这一夜" if run.card_offer[i].get("nightmare", false) else "接下这一夜", true)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = Vector2(240, 56)
		var idx := i
		b.pressed.connect(func():
			if busy: return
			Expedition.choose_card(run, idx)
			_go_battle())
		col.add_child(b)
		row.add_child(col)
		cols.append(col)
		UIKit.tilt(col, -1.2 if i % 2 == 0 else 1.2)
	UIKit.deal(cols, 0.12)

## 一张任务卡（14 §3.1）：圆章里的目标图标 + 名字、小地图、主目标、敌人小牌；
## 增援 / 站位 / 修正收成一排小药丸（悬停看全文），底下一条奖励
static func mission_card(c: Dictionary) -> Control:
	var nm: bool = c.get("nightmare", false)
	var boss: bool = c.get("boss", false)
	var tone := "plum" if nm else ("ember" if boss else "brass")
	var edge: Color = UIKit.TONE[tone]
	var p := UIKit.paper_panel(tone, "card")
	p.custom_minimum_size = Vector2(500, 0)
	var v := UIKit.vbox(8)
	p.add_child(v)
	var head := UIKit.hbox(12)
	head.add_child(UIKit.medal(Expedition.GOAL_ICON.get(c["goal"]["type"], "act"), edge.lightened(0.2), 56))
	var hv := UIKit.vbox(0, BoxContainer.ALIGNMENT_CENTER)
	var tl := UIKit.hbox(10)
	tl.add_child(UIKit.label(str(c.get("title", "")), 26, Color("f5e6ca")))
	if nm: tl.add_child(UIKit.pill("噩梦", edge, "nightmare", 14, true))
	if boss: tl.add_child(UIKit.pill("首领", edge, "crown", 14, true))
	hv.add_child(tl)
	hv.add_child(UIKit.label(Expedition.goal_text(c["goal"]), 19, Color(1.0, 0.88, 0.6)))
	head.add_child(hv)
	v.add_child(head)
	var mm := MiniMap.new()
	mm.custom_minimum_size = Vector2(448, 180)
	mm.show_card(c)
	v.add_child(mm)
	# 敌人：每种一块小牌（颜色 = 小地图上的点）
	var es := HFlowContainer.new()
	es.add_theme_constant_override("h_separation", 6)
	es.add_theme_constant_override("v_separation", 6)
	var counts := {}
	for e in c.get("enemies", []):
		var key: String = e["kind"] + ("~" if e.get("flee", false) else (("*" if e.get("elite", false) else "") + ("!" if e.get("boss", false) else "")))
		counts[key] = counts.get(key, 0) + 1
	for key in counts:
		var kind: String = key.trim_suffix("!").trim_suffix("*").trim_suffix("~")
		var nmk: String = HUD.unit_name(kind)
		var t := "%s ×%d" % [nmk, counts[key]]
		var ic := ""
		if key.ends_with("!"): t = nmk; ic = "crown"
		elif key.ends_with("~"): t = "逃跑的" + nmk; ic = "move"
		elif key.ends_with("*"): t = "精英 " + t; ic = "star"
		es.add_child(UIKit.pill(t, MiniMap.ENEMY_COL.get(kind, Color.WHITE), ic, 14))
	v.add_child(es)
	# 规则上的变化：一排小药丸，悬停看全文
	var extra := HFlowContainer.new()
	extra.add_theme_constant_override("h_separation", 6)
	extra.add_theme_constant_override("v_separation", 6)
	var waves: Dictionary = c.get("waves", {})
	if waves.size():
		var n := 0
		var elites := 0
		for w in waves:
			n += waves[w].size()
			for e in waves[w]:
				if e is Dictionary and e.get("elite", false): elites += 1
		var cap := ""
		if c.has("target_count"): cap = "，场上最多 %d 只" % int(c["target_count"].values().max())
		extra.add_child(_tip_pill("增援 %d 波" % waves.size(), Color(1.0, 0.7, 0.55), "spawn", "增援：%d 波，一共 %d 只%s%s" % [waves.size(), n, cap, "，含 %d 只精英" % elites if elites else ""]))
	# 开局站位（28）：列阵是默认，不写；被包围、突袭、抢占先机写一块
	var fm := Expedition.formation_of(c)
	var fname := str(Deploy.info(fm).get("name", ""))
	if fm != "line" and not c.get("event_mods", []).any(func(x): return str(x).contains(fname)):
		extra.add_child(_tip_pill(fname, Color(1.0, 0.55, 0.5) if fm == "ambush" else Color(0.6, 0.95, 0.75), str(Deploy.info(fm).get("icon", "soldier")), Deploy.text(fm)))
	for m in c.get("mods_applied", []):
		var parts: PackedStringArray = str(m).split(":")
		var d: Dictionary = Expedition.MODS.get("room" if parts[0] == "room" else "nightmare", {}).get(parts[1], {})
		if d.is_empty(): continue
		extra.add_child(_tip_pill(str(d["name"]), Color(0.82, 0.72, 1.0), "nightsky", "%s：%s" % [d["name"], d["text"]]))
	var evm: Array = c.get("event_mods", [])
	if evm.size():
		extra.add_child(_tip_pill("事件留下的 %d 条" % evm.size(), Color(1.0, 0.78, 0.55), "event", "\n".join(evm.map(func(x): return str(x)))))
	if extra.get_child_count(): v.add_child(extra)
	# 附加目标
	for b in c.get("bonus", []):
		var row := UIKit.hbox(8)
		row.add_child(UIKit.label("◇", 16, edge))
		row.add_child(UIKit.label(Expedition.bonus_text(b), 17, UIKit.TEXT))
		var f := Control.new()
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(f)
		if b["icon"] == "calm": row.add_child(UIKit.glyphs([["calm", "+1", "good"]], 16))
		else: row.add_child(UIKit.glyphs([["coin", "+%d" % int(Expedition.ECON.get("gold_bonus", 10)), "gold"]], 16))
		v.add_child(row)
	# 奖励：底下一条
	var rw := []
	if int(c.get("base_gold", 0)) > 0: rw.append(["coin", str(int(c["base_gold"])), "gold"])
	if c.get("relic", false): rw.append(["chest", "遗物三选一" + ("（稀有以上）" if nm else ""), "plum"])
	if boss and int(c.get("base_gold", 0)) > 0: rw.append(["chest", "契约三选一", "plum"])
	if boss and int(c.get("base_gold", 0)) == 0: rw.append(["sun", "天亮（这一局通关）", "gold"])
	v.add_child(UIKit.divider(440, edge))
	var foot := UIKit.hbox(10, BoxContainer.ALIGNMENT_CENTER)
	foot.add_child(UIKit.label("奖励", 15, UIKit.DIM))
	foot.add_child(UIKit.glyphs(rw, 18))
	v.add_child(foot)
	return p

static func _tip_pill(txt: String, col: Color, icon_name: String, tip: String) -> Control:
	var p := UIKit.pill(txt, col, icon_name, 14)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.tooltip_text = tip
	return p

static func _sep() -> Control:
	var s := ColorRect.new()
	s.color = Color(1, 1, 1, 0.08)
	s.custom_minimum_size = Vector2(0, 1)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s

# ================================================================ 选好的卡 / Boss
func _node() -> void:
	var v := _center_col()
	var c := run.card
	if c.is_empty():
		v.add_child(UIKit.heading("走廊", "这里什么都没有"))
		var b := UIKit.button("继续往前走", true)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func(): Expedition.advance(run); refresh())
		v.add_child(b)
		return
	var rep := run.last_report
	if c.get("boss", false):
		var bn: String = c.get("title", "首领")
		v.add_child(UIKit.heading("%s在等你们" % bn, "打不赢就再来一次，每输一次扣 1 点安稳度" if not rep.get("retry", false) else "它还站着。重新挑上场的怪物，再来一次", "ember"))
	else:
		v.add_child(UIKit.heading("这一夜", "看清楚，然后挑三只上场"))
	var row := UIKit.hbox(30, BoxContainer.ALIGNMENT_CENTER)
	var card := mission_card(c)
	row.add_child(card)
	v.add_child(row)
	UIKit.tilt(card, -1.0)
	UIKit.deal([card])
	var b := UIKit.button("面对它" if c.get("boss", false) else "出发", true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(240, 56)
	b.pressed.connect(_go_battle)
	v.add_child(b)

func _go_battle() -> void:
	if busy: return
	busy = true
	Audio.sfx("ui_confirm")
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(0, 0, 0, 1), 0.35)
	await tw.finished
	get_tree().change_scene_to_file(Meta.BATTLE)

# ================================================================ 事件（14 §4）：故事书的一页
# 左边是胶带贴住的插画（歪一点），右边一张纸写故事，选项是一张张纸条：先看到"得什么丢什么"的小图标，再看细节
func _event() -> void:
	var ev := RunEvents.def(run.event)
	var v := _center_col()
	v.add_theme_constant_override("separation", 18)
	v.add_child(UIKit.heading(RunEvents.fill(run, run.event, ev.get("title", "事件")), ""))
	var row := UIKit.hbox(34, BoxContainer.ALIGNMENT_CENTER)
	v.add_child(row)
	# 事件插画（16 §5）：没有画就只有文字
	var art := event_art(run.event, Vector2(500, 375), -2.0)
	if art:
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(art)
	var page := UIKit.paper_panel("brass", "card")
	var tw := 700 if art else 900
	page.custom_minimum_size = Vector2(tw, 0)
	var col := UIKit.vbox(10)
	page.add_child(col)
	var tx := UIKit.label(RunEvents.fill(run, run.event, ev.get("text", "")), 19, Color("ece2d0"), true)
	tx.custom_minimum_size = Vector2(tw - 52, 0)
	col.add_child(tx)
	col.add_child(UIKit.divider(tw - 160))
	var opts := []
	var n := 0
	for o in ev.get("options", []):
		var oc := _event_option(o, tw - 52, n)
		col.add_child(oc)
		opts.append(oc)
		n += 1
	row.add_child(page)
	UIKit.deal([page] + ([art] if art else []), 0.1)

## 事件的插画：res://assets/events/<事件 id 或 art>.jpg，奶白相框 + 胶带；没有图返回 null
static func event_art(ev_id: String, sz: Vector2, deg := -1.5) -> Control:
	var e := RunEvents.def(ev_id)
	var path := "res://assets/events/%s.jpg" % str(e.get("art", ev_id))
	if not ResourceLoader.exists(path): return null
	return UIKit.taped(load(path), sz, deg)

const OPT_MARK := ["Ⅰ", "Ⅱ", "Ⅲ", "Ⅳ", "Ⅴ"]

func _event_option(o: Dictionary, w := 640, n := 0) -> Control:
	var ok := RunEvents.option_ok(run, o)
	var blue: bool = o.get("blue", false)
	var tone := ("moon" if blue else "brass") if ok else "ash"
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, 64)
	var nsb: StyleBox = UIKit.paper(tone, "tab", 10)
	var hsb: StyleBox = UIKit.paper(tone, "tab", 10)
	if hsb is StyleBoxTexture: hsb.modulate_color = Color(1.4, 1.35, 1.3)
	b.add_theme_stylebox_override("normal", nsb)
	b.add_theme_stylebox_override("hover", hsb)
	b.add_theme_stylebox_override("pressed", hsb)
	b.add_theme_stylebox_override("disabled", nsb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.disabled = not ok
	var h := UIKit.vbox(4)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 16; h.offset_right = -14; h.offset_top = 9; h.offset_bottom = -9
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var head := UIKit.hbox(10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tc: Color = UIKit.TONE[tone]
	head.add_child(UIKit.label("✦" if blue else OPT_MARK[mini(n, OPT_MARK.size() - 1)], 18, tc))
	head.add_child(UIKit.label(RunEvents.fill(run, run.event, o["text"]), 21, (Color(0.78, 0.88, 1.0) if blue else Color("f5e6ca")) if ok else Color(0.5, 0.5, 0.56)))
	var gl := RunEvents.option_glyphs(o)
	var f := Control.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(f)
	if gl.size():
		var g := UIKit.glyphs(gl, 15)
		if not ok: g.modulate = Color(1, 1, 1, 0.45)
		head.add_child(g)
	h.add_child(head)
	var reqs: Array = o.get("requires", [])
	if reqs.size():
		var need := "、".join(reqs.map(func(c): return RunEvents.cond_text(c)))
		var rp := UIKit.pill(("需要 " if ok else "做不到：") + need, Color(0.6, 0.78, 1.0) if ok else Color(0.9, 0.5, 0.5), "", 13)
		rp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		h.add_child(rp)
	var pv := UIKit.label(RunEvents.fill(run, run.event, str(o.get("preview", ""))), 15, Color("b9c0cd") if ok else Color(0.45, 0.45, 0.5), true)
	pv.custom_minimum_size.x = w - 30
	h.add_child(pv)
	# 结果写得长时按钮跟着变高（中文按每字 15 像素估行数；自动换行的标签在按钮里量不出高度）
	var lines := ceili(str(o.get("preview", "")).length() * 15.5 / float(w - 30))
	b.custom_minimum_size.y = maxi(64, 48 + 21 * lines + (28 if reqs.size() else 0))
	var wrap := UIKit.vbox(6)
	wrap.add_child(b)
	if event_pick.get("opt", "") == o["id"]:
		wrap.add_child(_pick_row(o))
	b.pressed.connect(func():
		if busy: return
		if RunEvents.pick_kind(o) != "" and event_pick.get("opt", "") != o["id"]:
			event_pick = {"opt": o["id"]}
			refresh()
			return
		if RunEvents.pick_kind(o) == "": _choose_event(o["id"], ""))
	return wrap

## 要先选一只怪物（或一件遗物）的选项：在选项下面展开一排小卡
func _pick_row(o: Dictionary) -> Control:
	var row := UIKit.hbox(10, BoxContainer.ALIGNMENT_CENTER)
	row.add_child(UIKit.label("选一只怪物：" if RunEvents.pick_kind(o) == "hero" else "交出哪一件：", 16, UIKit.DIM))
	var chips := []
	for x in RunEvents.pick_choices(run, o):
		var b := Button.new()
		b.add_theme_stylebox_override("normal", UIKit.paper("brass", "tab", 6))
		var hs: StyleBox = UIKit.paper("brass", "tab", 6)
		if hs is StyleBoxTexture: hs.modulate_color = Color(1.4, 1.35, 1.3)
		b.add_theme_stylebox_override("hover", hs)
		b.add_theme_stylebox_override("pressed", hs)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var hb := UIKit.hbox(6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.position = Vector2(8, 4)
		if RunEvents.pick_kind(o) == "hero":
			var pt := UIKit.portrait(x, 40)
			pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(pt)
			hb.add_child(UIKit.label(HUD.HERO_NAME.get(x, x), 16))
			b.custom_minimum_size = Vector2(140, 50)
		else:
			var d := Relics.def(x)
			hb.add_child(UIKit.icon(str(d.get("icon", "act")), 28, Relics.color(x)))
			hb.add_child(UIKit.label(d.get("name", x), 16, Relics.color(x)))
			b.custom_minimum_size = Vector2(160, 44)
			b.tooltip_text = HUD.relic_tip(x)
		b.add_child(hb)
		var pick: String = x
		b.pressed.connect(func(): _choose_event(o["id"], pick))
		row.add_child(b)
		chips.append(b)
		UIKit.lift(b, 0.0, 1.06)
	UIKit.deal(chips, 0.05, 0.3)
	return row

func _choose_event(opt_id: String, pick: String) -> void:
	if busy: return
	Audio.sfx("ui_confirm")
	event_pick = {}
	event_report = RunEvents.choose(run, run.event, opt_id, pick)
	refresh()

## 选完以后：小一点的插画 + 一张"后来"的纸条，一条结果一行图标
func _event_result() -> void:
	var rep := event_report
	var v := _center_col()
	v.add_theme_constant_override("separation", 20)
	v.add_child(UIKit.heading(rep.get("title", ""), "你们选择了：%s" % rep.get("option", "")))
	var row := UIKit.hbox(34, BoxContainer.ALIGNMENT_CENTER)
	v.add_child(row)
	var art := event_art(str(rep.get("event", "")), Vector2(340, 255), 2.0)
	if art:
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(art)
	var p := UIKit.paper_panel("brass", "card")
	p.custom_minimum_size = Vector2(560, 0)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lv := UIKit.vbox(10)
	p.add_child(lv)
	lv.add_child(UIKit.label("后来……", 18, UIKit.BRASS))
	var col := {"good": Color(0.6, 1.0, 0.7), "bad": Color(1.0, 0.55, 0.55), "gold": Color(1.0, 0.86, 0.5), "dim": Color(0.85, 0.8, 0.75)}
	var lines := []
	for ln in rep.get("lines", []):
		var h := UIKit.hbox(12)
		var c: Color = col.get(ln[2], UIKit.TEXT)
		h.add_child(UIKit.medal(str(ln[0]), c, 36))
		var l := UIKit.label(str(ln[1]), 18, c, true)
		l.custom_minimum_size.x = 440
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		lv.add_child(h)
		lines.append(h)
	if rep.get("lines", []).is_empty(): lv.add_child(UIKit.label("什么也没发生。", 18, UIKit.DIM))
	if run.pending.size(): lv.add_child(UIKit.pill("接下来：%s" % run.pending[0].get("title", ""), UIKit.TONE["plum"], "chest", 15))
	row.add_child(p)
	UIKit.tilt(p, -0.8)
	UIKit.fade_in(lines, 0.12)
	var b := UIKit.button("继续", true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(220, 56)
	b.pressed.connect(func():
		event_report = {}
		refresh())
	v.add_child(b)

## 招募（事件"门口淋湿的布偶"）：选一只加入这一局
func _recruit(p: Dictionary) -> void:
	var v := _center_col()
	v.add_child(UIKit.heading(p.get("title", "招募"), p.get("sub", ""), "moon"))
	var row := UIKit.hbox(30, BoxContainer.ALIGNMENT_CENTER)
	var cards := []
	for k in p["ids"]:
		var b := Button.new()
		b.text = ""
		b.custom_minimum_size = Vector2(240, 320)
		b.add_theme_stylebox_override("normal", UIKit.paper("moon", "card", 14))
		var hs: StyleBox = UIKit.paper("moon", "card", 14)
		if hs is StyleBoxTexture: hs.modulate_color = Color(1.25, 1.2, 1.15)
		b.add_theme_stylebox_override("hover", hs)
		b.add_theme_stylebox_override("pressed", hs)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var cv := UIKit.vbox(8, BoxContainer.ALIGNMENT_CENTER)
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.offset_left = 14; cv.offset_right = -14; cv.offset_top = 14; cv.offset_bottom = -14
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cv)
		var pt := UIKit.portrait(k, 200)
		pt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(pt)
		var nl := UIKit.label(HUD.HERO_NAME.get(k, k), 24, Color("f5e6ca"))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(nl)
		b.tooltip_text = str(Data.unit_def(k).get("role", ""))
		var kk: String = k
		b.pressed.connect(func():
			Audio.sfx("ui_confirm")
			Expedition.take_pending(run, kk)
			Meta.join_run(kk)
			refresh())
		row.add_child(b)
		cards.append(b)
		UIKit.lift(b, [-2.0, 2.0, -1.0][cards.size() % 3])
	v.add_child(row)
	UIKit.deal(cards)
	var skip := UIKit.paper_button("算了，不带新伙伴", "ash", 16)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip.pressed.connect(func():
		Expedition.take_pending(run, "")
		refresh())
	v.add_child(skip)

## 升级（21、14 §5.5）：左边立绘 + "升到 N 级"，右边三张卡
func _levelup(p: Dictionary) -> void:
	var v := _center_col()
	v.add_theme_constant_override("separation", 22)
	v.add_child(UIKit.heading(p.get("title", "升级"), p.get("sub", ""), "dawn"))
	var row := UIKit.hbox(30, BoxContainer.ALIGNMENT_CENTER)
	v.add_child(row)
	var who := Control.new()
	who.custom_minimum_size = Vector2(250, 330)
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var glow := UIKit._layer(UIKit.ui_tex("glow"), Color(1.0, 0.82, 0.45, 0.45))
	glow.offset_left = -60; glow.offset_right = 60; glow.offset_top = -40; glow.offset_bottom = 40
	who.add_child(glow)
	var pt := UIKit.portrait(str(p["unit"]), 250)
	pt.set_anchors_preset(Control.PRESET_FULL_RECT)
	who.add_child(pt)
	UIKit.bob(pt, 5.0, 3.0)
	row.add_child(who)
	var cards := []
	var strip := UIKit.paper_panel("ash", "paper", 14)
	strip.custom_minimum_size = Vector2(400, 186)
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for id in p["ids"]:
		var ci := Bonds.choice_info(id)
		var tone := {"stat": "jade", "boost": "brass", "up": "plum"}.get(str(ci.get("kind", "")), "brass")
		var col: Color = UIKit.TONE[tone]
		var b := Button.new()
		b.custom_minimum_size = Vector2(250, 330)
		b.add_theme_stylebox_override("normal", UIKit.paper(tone, "card"))
		var hs: StyleBox = UIKit.paper(tone, "card")
		if hs is StyleBoxTexture: hs.modulate_color = Color(1.25, 1.2, 1.15)
		b.add_theme_stylebox_override("hover", hs)
		b.add_theme_stylebox_override("pressed", hs)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var cv := UIKit.vbox(10, BoxContainer.ALIGNMENT_BEGIN)
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.offset_left = 20; cv.offset_right = -20; cv.offset_top = 24; cv.offset_bottom = -20
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cv)
		var ic := {"hp": "hp", "move": "move", "shield": "shield"}.get(id, "star")
		if ci["kind"] != "stat":
			var sk0 := Bonds._skill_by_name(str(ci["skill"]))
			ic = UIKit.skill_icon(sk0) if not sk0.is_empty() else "flare"
		var m := UIKit.medal(ic, col, 84)
		m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(m)
		cv.add_child(_center_label(str(ci.get("name", id)), 22, Color("f5e6ca")))
		if str(ci.get("sub", "")) != "": cv.add_child(_center_label("「%s」" % ci["sub"], 17, col))
		cv.add_child(_center_label({"stat": "属性", "boost": "技能强化", "up": "技能升级"}.get(str(ci["kind"]), ""), 14, UIKit.DIM))
		var tx := _center_label(str(ci.get("text", "")), 16, UIKit.TEXT)
		tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tx.custom_minimum_size.x = 210
		cv.add_child(tx)
		if ci["kind"] != "stat":
			var sk := Bonds._skill_by_name(str(ci["skill"]))
			b.tooltip_text = "%s（%s）\n%s" % [sk.get("name", ""), sk.get("kind", ""), sk.get("effect", "")]
		var iid: String = id
		b.pressed.connect(func():
			Audio.sfx("ui_confirm")
			Expedition.take_pending(run, iid)
			refresh())
		b.mouse_entered.connect(func(): _levelup_demo(strip, str(p["unit"]), iid))
		row.add_child(b)
		cards.append(b)
		UIKit.lift(b, [-1.5, 1.0, -0.5][(cards.size() - 1) % 3])
	UIKit.deal(cards, 0.1)
	# 卡下面一条演示：鼠标放在强化 / 升级卡上，同一个小场景放两遍（现在 → 选了以后）
	v.add_child(strip)
	for id in p["ids"]:
		if str(Bonds.choice_info(id).get("kind", "")) != "stat":
			_levelup_demo(strip, str(p["unit"]), id)
			break

func _levelup_demo(strip: Control, kind: String, id: String) -> void:
	if not is_instance_valid(strip) or str(strip.get_meta("for", "")) == id: return
	strip.set_meta("for", id)
	UIKit.clear(strip)
	strip.add_child(SkillDemo.levelup_view(run, kind, id, 136))

func _center_label(t: String, size: int, col: Color) -> Label:
	var l := UIKit.label(t, size, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

# ================================================================ 商店（14 §5.2）：深夜的杂货铺
# 货架上一排圆章（遗物），挂着价签；说明不铺在货架上，鼠标放上去在右边的小纸条里看。
# 右边柜台是服务（安稳度、包扎、重修），底下是"卖遗物"抽屉、刷新、离开。
const SHOP_LINES := ["蜡烛灯晃了一下：「慢慢挑，天还没亮。」", "店主的纽扣眼睛转了半圈：「只收金币，不收眼泪。」",
	"货架后面传来翻书的声音：「这些都是别的孩子梦里丢的。」", "「嘘——买东西要小声，大人会醒。」", "一只手从柜台下伸出来，敲了敲价签。"]
var shop_detail: PanelContainer
## 说明纸条的最小高度：装得下最高的遗物演示（标题 + 四行说明 + 两块小棋盘，约 350）。
## 实际和左边"货架 + 柜台"一样高
const SHOP_DETAIL_H := 360.0
var shop_sell_open := false

func _shop() -> void:
	var v := _center_col()
	v.add_theme_constant_override("separation", 16)
	var mul := RunShop.mult(run)
	v.add_child(UIKit.heading("深夜的杂货铺", "价格 ×%.2f" % mul if absf(mul - 1.0) > 0.01 else ""))
	var main := UIKit.hbox(30, BoxContainer.ALIGNMENT_CENTER)
	v.add_child(main)
	# 货架
	var shelf := UIKit.vbox(0)
	var items := UIKit.hbox(14, BoxContainer.ALIGNMENT_CENTER)
	items.custom_minimum_size.x = 760
	var slots := []
	for i in run.shop["slots"].size():
		var s := _shop_slot(i)
		items.add_child(s)
		slots.append(s)
	shelf.add_child(items)
	var plank := Panel.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color("3b2618")
	ps.border_color = Color("6e4a2c"); ps.border_width_top = 3
	ps.set_corner_radius_all(3)
	ps.shadow_color = Color(0, 0, 0, 0.6); ps.shadow_size = 12; ps.shadow_offset = Vector2(0, 8)
	plank.add_theme_stylebox_override("panel", ps)
	plank.custom_minimum_size = Vector2(800, 18)
	shelf.add_child(plank)
	main.add_child(shelf)
	UIKit.deal(slots, 0.07)
	# 柜台服务放在货架下面（以前在右边纸条底下）。"卖遗物"抽屉打开时盖在柜台的位置上，
	# 柜台隐身但照样占位，开关抽屉也不挤动别的东西
	var gap := Control.new()
	gap.custom_minimum_size.y = 22
	shelf.add_child(gap)
	var under := MarginContainer.new()
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shelf.add_child(under)
	var counter := _counter()
	counter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	under.add_child(counter)
	var can_sell := RunShop.sellable(run)
	if shop_sell_open and can_sell.size():
		_ghost(counter)
		var drawer := _sell_drawer(can_sell)
		drawer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		under.add_child(drawer)
	# 右边：一整条说明纸条（店主的话 / 悬停说明），和左边一样高。
	# 纸条放在不参与排版的格子里，大小固定：悬停换内容时货架、柜台、底下按钮一动不动
	# （店主反馈 2026-12-18：以前纸条一变高整页都跳）
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(390, SHOP_DETAIL_H)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_detail = UIKit.paper_panel("brass", "card", 20)
	slot.add_child(shop_detail)
	shop_detail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.add_child(slot)
	_shop_say()
	UIKit.tilt(shop_detail, 1.0)
	# 底下：卖遗物（抽屉）、刷新、离开
	var bottom := UIKit.hbox(18, BoxContainer.ALIGNMENT_CENTER)
	var sell := UIKit.chip_button("卖遗物给店主 %d" % can_sell.size(), UIKit.TONE["plum"], "chest")
	sell.disabled = can_sell.is_empty()
	sell.tooltip_text = "约买价的三分之一；契约不能卖" if can_sell.size() else "没有能卖的遗物"
	sell.pressed.connect(func():
		shop_sell_open = not shop_sell_open
		refresh())
	bottom.add_child(sell)
	var rb := UIKit.paper_button("刷新货架　%d 金" % RunShop.refresh_price(run), "brass", 17, "roll")
	rb.disabled = not RunShop.can_refresh(run)
	rb.tooltip_text = "只换没卖掉的格子"
	rb.pressed.connect(func(): if RunShop.refresh(run): refresh())
	bottom.add_child(rb)
	var lb := UIKit.button("离开商店", true)
	lb.custom_minimum_size = Vector2(220, 56)
	lb.pressed.connect(func():
		if busy: return
		shop_sell_open = false
		RunShop.leave(run)
		refresh())
	bottom.add_child(lb)
	v.add_child(bottom)

## 看不见、点不到，但照样在排版里占位
func _ghost(c: Control) -> void:
	c.modulate.a = 0.0
	var stack: Array = [c]
	while stack.size():
		var n = stack.pop_back()
		if n is Control: n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if n is BaseButton: n.disabled = true
		stack.append_array(n.get_children())

## 右上角的纸条：平时是店主的一句话，悬停货物 / 服务时换成说明
func _shop_say(title := "", sub := "", body := "", col := UIKit.BRASS) -> void:
	if not is_instance_valid(shop_detail) or not shop_detail.is_inside_tree(): return
	UIKit.clear(shop_detail)
	var v := UIKit.vbox(6)
	shop_detail.add_child(v)
	if title == "":
		var line: String = SHOP_LINES[(run.room_index * 7 + run.node_index) % SHOP_LINES.size()]
		# 平时：店主的灯笼在中间轻轻晃，一句话，底下一行提示（纸条高度不变）
		v.add_theme_constant_override("separation", 10)
		var top := Control.new()
		top.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(top)
		var m := UIKit.medal("lantern", Color(1.0, 0.78, 0.45), 96)
		m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(m)
		UIKit.bob(m, 3.0, 2.6)
		v.add_child(_center_label("店主", 18, UIKit.BRASS))
		var l := _center_label(line, 20, Color("ece2d0"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 330
		v.add_child(l)
		var bottom := Control.new()
		bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(bottom)
		v.add_child(_center_label("（鼠标放在货物上看说明）", 14, Color(0.55, 0.6, 0.7)))
		return
	v.add_child(UIKit.label(title, 22, col.lerp(Color.WHITE, 0.4)))
	if sub != "": v.add_child(UIKit.label(sub, 14, col))
	var b := UIKit.label(body, 16, UIKit.TEXT, true)
	b.custom_minimum_size.x = 330
	v.add_child(b)

func _relic_detail(id: String) -> void:
	var d := Relics.def(id)
	var tags := "、".join(d.get("element", []))
	var sub := "%s%s%s" % [Relics.RARITY_NAME.get(d.get("rarity", ""), ""), ("  ·  " + tags) if tags != "" else "", "  ·  敌我通用" if d.get("both_sides", false) else ""]
	_shop_say(str(d.get("name", id)), sub, str(d.get("text", "")) + (("\n（%s）" % d["note"]) if d.has("note") else ""), Relics.color(id))
	# 悬停：同一个小场景放两遍，左边没有它、右边有了它（13 §7、策划案 39）
	if is_instance_valid(shop_detail) and shop_detail.get_child_count():
		shop_detail.get_child(0).add_child(SkillDemo.relic_view(id, 150, "shop"))

func _shop_slot(i: int) -> Control:
	var s: Dictionary = run.shop["slots"][i]
	var id: String = s["id"]
	var b := Button.new()
	b.custom_minimum_size = Vector2(176, 250)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var v := UIKit.vbox(6, BoxContainer.ALIGNMENT_END)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_bottom = -6
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var tag: String = {"general": "", "theme": "房间主题", "special": "队伍专属"}.get(s["type"], "")
	var tags := UIKit.hbox(4, BoxContainer.ALIGNMENT_CENTER)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tag != "": tags.add_child(UIKit.pill(tag, UIKit.DIM, "", 12))
	if s["sale"] and not s["sold"]: tags.add_child(UIKit.pill("特价", Color(1.0, 0.55, 0.4), "", 12, true))
	v.add_child(tags)
	if id == "" or s["sold"]:
		var e := UIKit.label("卖掉了" if s["sold"] else "空", 17, UIKit.DIM)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(e)
		if s["sold"] and id != "":
			var sl := UIKit.label(Relics.def(id).get("name", ""), 15, UIKit.DIM)
			sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(sl)
		b.disabled = true
		return b
	var d := Relics.def(id)
	var rc := Relics.color(id)
	var els: Array = d.get("element", [])
	var m := UIKit.medal(str(d.get("icon", "act")), Relics.ELEM_COL.get(els[0], rc) if els.size() else rc, 104, rc)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(m)
	var nl := UIKit.label(d.get("name", id), 19, Color("f5e6ca"))
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nl)
	var rl := UIKit.label(Relics.RARITY_NAME.get(d.get("rarity", ""), ""), 13, rc)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(rl)
	# 价签
	var price := RunShop.slot_price(run, i)
	var afford := RunShop.can_buy(run, i)
	var tagp := PanelContainer.new()
	var tsb := StyleBoxTexture.new()
	tsb.texture = UIKit.ui_tex("tag")
	tsb.texture_margin_left = 34; tsb.texture_margin_right = 14; tsb.texture_margin_top = 10; tsb.texture_margin_bottom = 10
	tsb.content_margin_left = 32; tsb.content_margin_right = 14; tsb.content_margin_top = 6; tsb.content_margin_bottom = 8
	tagp.add_theme_stylebox_override("panel", tsb)
	tagp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tagp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var th := UIKit.hbox(4)
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(UIKit.icon("coin", 18, Color("8a5a1c")))
	var pl := UIKit.label(str(price), 19, Color("3a2410") if afford else Color("a3322a"))
	pl.add_theme_constant_override("outline_size", 0)
	th.add_child(pl)
	tagp.add_child(th)
	v.add_child(tagp)
	UIKit.tilt(tagp, -4.0 if i % 2 == 0 else 3.0)
	UIKit.bob(m, 3.0, 2.2 + i * 0.3)
	b.disabled = not afford
	b.mouse_entered.connect(func(): _relic_detail(id))
	b.mouse_exited.connect(func(): _shop_say())
	b.pressed.connect(func():
		if RunShop.buy(run, i):
			Audio.sfx("coin", -4.0)
			refresh())
	UIKit.lift(b, 0.0, 1.06)
	return b

## 柜台：服务做成三枚圆章，价格在下面，买不了的灰掉（原因在说明纸条里）
func _counter() -> Control:
	var p := UIKit.paper_panel("ember", "paper", 16)
	var v := UIKit.vbox(8)
	p.add_child(v)
	v.add_child(UIKit.label("柜台", 16, UIKit.TONE["ember"]))
	var row := UIKit.hbox(8, BoxContainer.ALIGNMENT_CENTER)
	v.add_child(row)
	var why := RunShop.calm_why(run)
	row.add_child(_service("calm", Color("ff6b7a"), "安稳度 +1", RunShop.calm_price(run), why,
		"买一夜安稳。本局每买一次贵 20，每家店最多 2 次", func(): return RunShop.buy_calm(run)))
	var scarred := run.team.filter(func(k): return int(run.scars.get(k, 0)) > 0)
	for k in scarred:
		var kk: String = k
		row.add_child(_service("bandaid", Color(0.6, 1.0, 0.75), "包扎 " + str(HUD.HERO_NAME.get(k, k)), RunShop.bandage_price(run), RunShop.bandage_why(run, k),
			"去掉%s的全部伤痕（%d 道）" % [HUD.HERO_NAME.get(k, k), int(run.scars[k])], func(): return RunShop.bandage(run, kk)))
	if scarred.is_empty():
		row.add_child(_service("bandaid", Color(0.6, 1.0, 0.75), "包扎", RunShop.bandage_price(run), "没有怪物带伤痕", "去掉一只怪物的全部伤痕", func(): return false))
	var last_pick := ""
	if run.lv_hist.size():
		var h: Dictionary = run.lv_hist[-1]
		last_pick = "\n最近一次：%s 选了「%s」" % [HUD.HERO_NAME.get(h["unit"], h["unit"]), Bonds.choice_info(str(h["pick"])).get("name", "")]
	row.add_child(_service("roll", Color(0.85, 0.7, 1.0), "重修", RunShop.respec_price(run), RunShop.respec_why(run),
		"撤销最近一次升级，用同一组三张卡重新选（不重新抽）" + last_pick, func(): return RunShop.respec(run)))
	return p

func _service(icon_name: String, col: Color, nm: String, price: int, why: String, text: String, act: Callable) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(104, 124)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var v := UIKit.vbox(3, BoxContainer.ALIGNMENT_CENTER)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var m := UIKit.medal(icon_name, col if why == "" else Color(0.45, 0.45, 0.5), 58)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(m)
	var l := UIKit.label(nm, 14, UIKit.TEXT if why == "" else UIKit.DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.x = 100
	v.add_child(l)
	var pr := UIKit.glyphs([["coin", str(price), "gold" if why == "" else "dim"]], 14)
	pr.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(pr)
	b.disabled = why != ""
	b.mouse_entered.connect(func(): _shop_say(nm, "%d 金" % price, text + ("\n" + why if why != "" else ""), col))
	b.mouse_exited.connect(func(): _shop_say())
	b.pressed.connect(func():
		if act.call():
			Audio.sfx("coin", -4.0)
			refresh())
	UIKit.lift(b, 0.0, 1.08)
	return b

## 卖遗物的抽屉：一排圆章 + 能卖多少
func _sell_drawer(ids: Array) -> Control:
	var p := UIKit.paper_panel("plum", "paper", 14)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := UIKit.hbox(10, BoxContainer.ALIGNMENT_CENTER)
	p.add_child(row)
	for id in ids:
		var d := Relics.def(id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(84, 96)
		for st in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var v := UIKit.vbox(2, BoxContainer.ALIGNMENT_CENTER)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var els: Array = d.get("element", [])
		var m := UIKit.medal(str(d.get("icon", "act")), Relics.ELEM_COL.get(els[0], Relics.color(id)) if els.size() else Relics.color(id), 54, Relics.color(id))
		m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(m)
		var pr := UIKit.glyphs([["coin", "+%d" % RunShop.sell_price(id), "gold"]], 14)
		pr.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(pr)
		b.tooltip_text = "卖掉：" + HUD.relic_tip(id)
		var rid: String = id
		b.pressed.connect(func():
			if RunShop.sell(run, rid):
				Audio.sfx("coin", -4.0)
				refresh())
		UIKit.lift(b, 0.0, 1.1)
		row.add_child(b)
	return p

# ================================================================ 结算 = 一夜回顾（14 §1.5、23 §6）：故事书的最后一页
func _end() -> void:
	if TipLayer.current(): TipLayer.current().close_card()
	var v := _center_col()
	v.add_theme_constant_override("separation", 18)
	var win := run.result == "clear"
	var end := Expedition.ending(run)
	var title := {"clear": str(end["title"]), "be": "孩子醒了", "abandon": "提前回家"}.get(run.result, "结束")
	var sub := {"clear": str(end["sub"]), "be": "安稳度耗尽。梦碎了，但你们走过的路还在", "abandon": "怪物们被叫醒，先回家"}.get(run.result, "")
	if win and run.ascension >= Ascension.max_level():     # 最长的一夜（32 §4）
		var top_end: Dictionary = Ascension.DB.get("ending_top", {})
		title = str(top_end.get("title", title)); sub = str(top_end.get("sub", sub))
	v.add_child(UIKit.heading(title, sub, "dawn" if win else ("ember" if run.result == "be" else "night"), 38))
	v.add_child(_recap_path())
	v.add_child(_recap_stats(win))
	v.add_child(_recap_team())
	var seed_l := UIKit.label("种子 %s" % str(run.seed_value), 13, Color(0.55, 0.6, 0.7, 0.7))
	seed_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(seed_l)
	var b := UIKit.button("回安全屋", true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(240, 56)
	b.pressed.connect(func():
		if busy: return
		busy = true
		Meta.end_run(run.result))
	v.add_child(b)

## 走过的房子：每栋一张胶带贴住的小门画，左右歪着串成一排
func _recap_path() -> Control:
	var row := UIKit.hbox(18, BoxContainer.ALIGNMENT_CENTER)
	if run.rooms.is_empty():
		row.add_child(UIKit.label("还没推开第一扇门", 18, UIKit.DIM))
		return row
	var cards := []
	for i in run.rooms.size():
		var r: Dictionary = run.rooms[i]
		var rd: Dictionary = Expedition.ROOMS.get(r["type"], {})
		var done: bool = r.get("result", "") == "clear"
		if i > 0: row.add_child(_thread(26, done))
		var col := UIKit.vbox(10)
		var path := "res://assets/doors/%s.png" % r["type"]
		var art: Control
		if ResourceLoader.exists(path): art = UIKit.taped(load(path), Vector2(150, 96), -3.0 if i % 2 == 0 else 3.0, 7)
		else: art = UIKit.medal(str(rd.get("icon", "door")), Color(str(rd.get("color", "c9b28a"))), 96)
		art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if not done: art.modulate = Color(0.75, 0.6, 0.62)
		col.add_child(art)
		var tag := UIKit.pill(str(rd.get("name", r["type"])) + ("  ✓" if done else "  在这里醒来"), Color("f5e6ca") if done else Color(1, 0.6, 0.55), "", 14, not done)
		tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(tag)
		row.add_child(col)
		cards.append(col)
	UIKit.deal(cards, 0.12)
	return row

## 一排圆章：大数字 + 两个字，细节在悬停里
func _recap_stats(win: bool) -> Control:
	var row := UIKit.hbox(22, BoxContainer.ALIGNMENT_CENTER)
	var st: Dictionary = run.stats
	var bosses := run.beaten.map(func(b): return str(Expedition.boss_of(str(b.get("house", "")), str(b.get("boss", ""))).get("name", b.get("boss", ""))))
	var items := [
		["claw", Color(1.0, 0.75, 0.5), "%d/%d" % [st["wins"], st["battles"]], "胜场", "%d 场，赢 %d 场" % [st["battles"], st["wins"]]],
		["skull", Color(0.9, 0.85, 0.95), str(int(st["hand_kills"]) + int(st["env_kills"])), "击杀", "亲手 %d，借环境 %d" % [st["hand_kills"], st["env_kills"]]],
		["calm", Color("ff6b7a"), str(st["downs"]), "倒下", "%d 次（安稳度失去 %d、补回 %d）" % [st["downs"], st["calm_lost"], st["calm_gained"]]],
		["coin", Color(1.0, 0.82, 0.35), str(st["gold_earned"]), "金币", "一共得到 %d，剩下 %d" % [st["gold_earned"], run.gold]],
		["crown", Color(1.0, 0.6, 0.45), str(bosses.size()), "首领", "打败的首领：" + ("、".join(bosses) if bosses.size() else "没有")],
	]
	if run.ascension > 0 or (win and Meta.profile and Meta.profile.asc_top < 0):
		var at := "长夜 %d" % run.ascension if run.ascension > 0 else "普通"
		if win and Meta.profile and run.ascension > Meta.profile.asc_top:     # 第一次熬过这一级（回安全屋时才记进存档）
			if run.ascension == 0: at = "第一次天亮：长夜开放了"
			elif run.ascension < Ascension.max_level(): at += "，第一次熬过：长夜 %d 开放了" % (run.ascension + 1)
			else: at += "，最长的一夜也熬过了"
		items.append(["nightsky", Color(0.72, 0.78, 1.0), str(run.ascension) if run.ascension > 0 else "✦", "长夜", at])
	var nodes := []
	for it in items:
		var c := UIKit.vbox(2, BoxContainer.ALIGNMENT_CENTER)
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.tooltip_text = it[4]
		var m := UIKit.medal(it[0], it[1], 62)
		m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c.add_child(m)
		c.add_child(_center_label(it[2], 26, Color("faedda")))
		c.add_child(_center_label(it[3], 14, UIKit.DIM))
		row.add_child(c)
		nodes.append(c)
	# 遗物：一叠小圆章
	var rc := UIKit.vbox(2, BoxContainer.ALIGNMENT_CENTER)
	var rl := HFlowContainer.new()
	rl.custom_minimum_size.x = 260 if run.relics.size() <= 12 else (350 if run.relics.size() <= 24 else 440)     # 遗物多了排宽一点，别叠成高塔
	rl.add_theme_constant_override("h_separation", 4)
	rl.add_theme_constant_override("v_separation", 4)
	for id in run.relics: rl.add_child(_relic_chip(id))
	if run.relics.is_empty(): rl.add_child(UIKit.label("没有遗物", 16, UIKit.DIM))
	rc.add_child(rl)
	rc.add_child(_center_label("遗物 %d" % run.relics.size(), 14, UIKit.DIM))
	row.add_child(rc)
	nodes.append(rc)
	UIKit.fade_in(nodes, 0.08)
	return row

## 每只怪物一张小卡：立绘、等级、击杀、倒下；亲手击杀最多的戴小王冠
func _recap_team() -> Control:
	var row := UIKit.hbox(16, BoxContainer.ALIGNMENT_CENTER)
	var kb: Dictionary = run.stats.get("kills_by", {})
	var mem: Dictionary = Meta.run.get("members", {}) if Meta.in_run() else {}
	var best := ""
	for k in run.team:
		if int(kb.get(k, 0)) > int(kb.get(best, 0)): best = k
	var cards := []
	for k in run.team:
		var m: Dictionary = mem.get(k, {})
		var played := int(m.get("battles", 0)) > 0 or not Meta.in_run()
		var p := UIKit.paper_panel("brass" if k != best else "ember", "card", 12)
		p.custom_minimum_size = Vector2(150, 0)
		var v := UIKit.vbox(4, BoxContainer.ALIGNMENT_CENTER)
		p.add_child(v)
		var pt := UIKit.portrait(k, 96)
		pt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(pt)
		v.add_child(_center_label(SortieCheck.name_of(k), 16, Color("f5e6ca")))
		if k == best: v.add_child(_center_label("♛ 本局最佳", 13, Color("ffd38d")))
		var line := "Lv %d · 击杀 %d · 倒下 %d" % [int(run.level.get(k, 1)), int(kb.get(k, 0)), int(m.get("downs", 0))]
		if not played:
			line = "这一夜没上场"
			p.modulate = Color(0.6, 0.6, 0.66)
		v.add_child(_center_label(line, 12, UIKit.DIM))
		row.add_child(p)
		cards.append(p)
		UIKit.lift(p, [-2.0, 1.5, -1.0, 2.0, -1.5][(cards.size() - 1) % 5], 1.06)
	UIKit.deal(cards, 0.08)
	var wrap := UIKit.vbox(8)
	wrap.add_child(_center_label("这一夜的大家", 15, UIKit.DIM))
	wrap.add_child(row)
	return wrap

func _relic_chip(id: String) -> Control:
	var d := Relics.def(id)
	var els: Array = d.get("element", [])
	var col: Color = Relics.ELEM_COL.get(els[0], Color.WHITE) if els.size() else Relics.color(id)
	var m := UIKit.medal(str(d.get("icon", "act")), col, 40, Relics.color(id))
	m.tooltip_text = HUD.relic_tip(id)
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	return m

# ================================================================ 小部件
## 页面主列：居中排开；内容比 body 高（或宽）时整列等比缩小，按钮永远留在屏幕里
func _center_col() -> VBoxContainer:
	var v := UIKit.vbox(12, BoxContainer.ALIGNMENT_CENTER)
	body.add_child(v)
	var fit := func(): _fit_col(v)
	body.resized.connect(fit)
	v.minimum_size_changed.connect(fit)
	v.tree_exiting.connect(func(): if body.resized.is_connected(fit): body.resized.disconnect(fit))
	fit.call()
	return v

func _fit_col(v: Control) -> void:
	if not is_instance_valid(v) or not v.is_inside_tree(): return
	var avail := body.size
	if avail.x <= 0.0 or avail.y <= 0.0: return
	var need := v.get_combined_minimum_size()
	var s := minf(1.0, minf(avail.x / maxf(need.x, 1.0), avail.y / maxf(need.y, 1.0)))
	v.scale = Vector2(s, s)
	v.position = Vector2.ZERO
	v.size = avail / s

func _title(t: String, sub: String) -> Control:
	return UIKit.heading(t, sub)
