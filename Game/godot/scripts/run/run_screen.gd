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

func _top() -> void:
	UIKit.clear(top)
	var where := UIKit.panel(0.85)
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
			var chip := UIKit.label("修正：%s" % md["name"], 17, Color(0.8, 0.75, 1.0))
			chip.mouse_filter = Control.MOUSE_FILTER_STOP
			chip.tooltip_text = md["text"]
			wb.add_child(chip)
	top.add_child(where)
	if run.ascension > 0:     # 长夜（32）：这一局的等级，悬停看全部效果
		var ap := UIKit.panel(0.85, Color(0.72, 0.78, 1.0, 0.5))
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
	var cp := UIKit.panel(0.85)
	cp.tooltip_text = "安稳度 %d / %d\n怪物倒地一次 −1，主目标失败再 −1，归零时孩子醒来，这一局结束。\n附加目标的心形图标、完美通过一个房间可以补回来；满了以后每点换 15 金。" % [run.calm, run.calm_max()]
	var cb := UIKit.hbox(3)
	cp.add_child(cb)
	for i in run.calm_max():
		cb.add_child(UIKit.icon("calm", 26, Color("ff6b7a") if i < run.calm else Color(0.3, 0.22, 0.28)))
	top.add_child(cp)
	var gp := UIKit.panel(0.85)
	var gb := UIKit.hbox(8)
	gp.add_child(gb)
	gb.add_child(UIKit.icon("coin", 26, Color(1.0, 0.82, 0.35)))
	gb.add_child(UIKit.label(str(run.gold), 24, Color(1.0, 0.86, 0.5)))
	gp.tooltip_text = "金币：商店里买遗物和服务（商店开张之前先攒着）"
	top.add_child(gp)
	if run.relics.size():
		var rp := UIKit.panel(0.85)
		var rb := UIKit.hbox(4)
		rp.add_child(rb)
		for id in run.relics:
			var d := Relics.def(id)
			var els: Array = d.get("element", [])
			var ic := UIKit.icon(str(d.get("icon", "act")), 26, Relics.ELEM_COL.get(els[0], Relics.color(id)) if els.size() else Relics.color(id))
			ic.mouse_filter = Control.MOUSE_FILTER_STOP
			ic.tooltip_text = HUD.relic_tip(id)
			rb.add_child(ic)
		top.add_child(rp)

## 房子（4 个房间）+ 当前房间的节点路线
func _track() -> void:
	UIKit.clear(track)
	for i in ROOM_DOTS:
		var done: bool = i < run.rooms.size() and run.rooms[i].get("result", "") == "clear"
		var cur: bool = i == run.room_index and run.phase != "end"
		var rt: String = run.rooms[i]["type"] if i < run.rooms.size() else ""
		var rd: Dictionary = Expedition.ROOMS.get(rt, {})
		var c := Color(str(rd.get("color", "556070"))) if rt != "" else Color(0.32, 0.36, 0.45)
		var box := PanelContainer.new()
		var sb := UIKit.box(Color(0.05, 0.06, 0.09, 0.9), c if (cur or done) else Color(0.25, 0.28, 0.35), 32, 3 if cur else 1)
		box.add_theme_stylebox_override("panel", sb)
		box.custom_minimum_size = Vector2(64, 64)
		box.add_child(UIKit.icon(rd.get("icon", "door") if rt != "" else "door", 34, c if rt != "" else Color(0.4, 0.44, 0.52)))
		box.tooltip_text = ("第 %d 个房间：%s" % [i + 1, rd.get("name", "")]) if rt != "" else "第 %d 个房间（还没选门）" % [i + 1]
		track.add_child(box)
		if cur:
			track.add_child(_gap(16))
			var nodes := Expedition.layout_nodes(run)
			for ni in nodes.size():
				var t := str(nodes[ni])
				var nc := Color(0.95, 0.85, 0.6) if ni == run.node_index else (Color(0.45, 0.48, 0.56) if ni < run.node_index else Color(0.7, 0.72, 0.8))
				if t == "battle_nm": nc = Color(0.8, 0.55, 1.0) if ni >= run.node_index else nc
				if t == "boss" and ni >= run.node_index: nc = Color(1.0, 0.6, 0.45)
				var ic := UIKit.icon({"battle": "claw", "battle_nm": "nightmare", "boss": "crown", "event": "event", "shop": "shop"}.get(t, "act"), 40 if ni == run.node_index else 28, nc)
				ic.mouse_filter = Control.MOUSE_FILTER_STOP
				ic.tooltip_text = {"battle": "战斗：两张任务卡选一张", "battle_nm": "战斗：两张卡里有一张噩梦卡（更难，必掉遗物）", "boss": "首领：%s" % Expedition.boss_def(run).get("name", ""), "event": "事件", "shop": "商店"}.get(t, t)
				track.add_child(ic)
				if ni < nodes.size() - 1: track.add_child(_line(30, ni < run.node_index))
			track.add_child(_gap(16))
		elif i < ROOM_DOTS - 1:
			track.add_child(_line(60, done))

func _gap(w: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 4)
	return c

func _line(w: int, lit: bool) -> Control:
	var c := ColorRect.new()
	c.color = Color(0.85, 0.7, 0.45, 0.8) if lit else Color(0.35, 0.38, 0.46, 0.6)
	c.custom_minimum_size = Vector2(w, 3)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c

func _team() -> void:
	UIKit.clear(team_row)
	team_row.add_child(UIKit.label("队伍", 16, UIKit.DIM))
	for k in run.team:
		var p := UIKit.portrait(k, 44)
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
		p.tooltip_text = tip
		team_row.add_child(p)
		if sc > 0: team_row.add_child(UIKit.label("✕".repeat(sc), 16, Color(1.0, 0.45, 0.45)))
		if lv > 1: team_row.add_child(UIKit.label("Lv%d" % lv, 15, Color("ffd18a")))
		if not bd.is_empty():
			var bdef := Bonds.bond_def(str(bd["type"]))
			var bi := UIKit.icon(str(bdef.get("icon", "love")), 18, Color(str(bdef.get("color", "ffffff"))))
			bi.tooltip_text = Bonds.bond_text(bd)
			bi.mouse_filter = Control.MOUSE_FILTER_STOP
			team_row.add_child(bi)

# ================================================================ 选门（14 §2.1、§2.2）
func _doors() -> void:
	var v := _center_col()
	v.add_child(_title("推开哪一扇门？", "门后是孩子家里的一个房间。进去之后要打完 %d 个节点才能出来" % Expedition.layout_nodes(run).size()))
	var row := UIKit.hbox(28, BoxContainer.ALIGNMENT_CENTER)
	v.add_child(row)
	for i in run.door_offer.size():
		row.add_child(_door_card(run.door_offer[i], i))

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

func _door_card(d: Dictionary, i: int) -> Control:
	var rd: Dictionary = Expedition.ROOMS[d["type"]]
	var c := Color(str(rd.get("color", "ffffff")))
	var b := Button.new()
	b.custom_minimum_size = Vector2(330, 540)
	b.add_theme_stylebox_override("normal", UIKit.box(Color(0.05, 0.05, 0.08, 0.95), c.darkened(0.35), 14, 2))
	b.add_theme_stylebox_override("hover", UIKit.box(Color(0.09, 0.08, 0.12, 0.98), c, 14, 3))
	b.add_theme_stylebox_override("pressed", UIKit.box(Color(0.12, 0.1, 0.14, 1), Color.WHITE, 14, 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var cv := UIKit.vbox(12, BoxContainer.ALIGNMENT_BEGIN)
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.offset_left = 22; cv.offset_right = -22; cv.offset_top = 22; cv.offset_bottom = -20
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cv)
	cv.add_child(_door_art(d["type"], c))
	if rd.get("final", false):
		# 终局池（22 §1）：离开家的路，打赢就天亮
		var fl := UIKit.label("最后一站 · 离开家的路", 16, Color(1.0, 0.86, 0.6))
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(fl)
	var nm := UIKit.label(rd["name"], 34, Color("f5e6ca"))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(nm)
	if d.get("glitch", false) or d["type"] == "glitch":
		# 故障门（26 §2）：洋红的框，名字时不时变成乱码闪一下
		b.add_theme_stylebox_override("normal", UIKit.box(Color(0.04, 0.0, 0.05, 0.95), Color(1, 0, 1), 4, 2))
		b.add_theme_stylebox_override("hover", UIKit.box(Color(0.07, 0.0, 0.09, 0.98), Color(0, 1, 1), 4, 3))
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
	var el := UIKit.hbox(8, BoxContainer.ALIGNMENT_CENTER)
	el.add_child(UIKit.icon(rd.get("icon", "act"), 22, c))
	el.add_child(UIKit.label("主元素：%s" % rd.get("element", ""), 18, c))
	cv.add_child(el)
	var line := UIKit.label("“%s”" % d.get("line", rd.get("line", "")), 16, UIKit.DIM, true)     # 第一局写死的门（36）有自己的话
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(line)
	cv.add_child(_sep())
	var bd := Expedition.boss_of(d["type"], str(d.get("boss", "")))
	if not bd.is_empty():
		# 门后的 Boss（19 §1）：选门时就定了，写在门上（尖塔把 Boss 挂在地图顶上）
		var bh2 := UIKit.hbox(8)
		bh2.add_child(UIKit.icon("crown", 22, Color(1.0, 0.6, 0.45)))
		bh2.add_child(UIKit.label("首领：%s" % bd.get("name", ""), 19, Color(1.0, 0.7, 0.55)))
		if str(bd.get("type", "")) == "mechanic": bh2.add_child(UIKit.label("（机制）", 16, UIKit.DIM))
		cv.add_child(bh2)
	var md := Expedition.mod_def(d["mod"])
	if not md.is_empty():
		cv.add_child(UIKit.label("修正：%s" % md["name"], 19, Color(0.82, 0.76, 1.0)))
		cv.add_child(UIKit.label(md["text"], 16, UIKit.TEXT, true))
	var bias: Dictionary = Expedition.BIAS.get(d["bias"], {})
	if not bias.is_empty():
		var bh := UIKit.hbox(8)
		bh.add_child(UIKit.icon(bias["icon"], 22, Color(1.0, 0.82, 0.4)))
		bh.add_child(UIKit.label("倾向：%s" % bias["name"], 19, Color(1.0, 0.85, 0.5)))
		cv.add_child(bh)
		cv.add_child(UIKit.label(bias["text"], 16, UIKit.TEXT, true))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(fill)
	var ri := run.room_index + 1
	var dots := UIKit.label("难度  " + "●".repeat(ri + 1) + "○".repeat(ROOM_DOTS - ri - 1), 18, Color(1.0, 0.6, 0.5))
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(dots)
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
	v.add_child(_title("今晚守哪里？" if run.card_offer.size() > 1 else "今晚守这里", "没选的那张卡会消失。噩梦卡更难，但赢了必掉一件稀有以上的遗物" if nm else "选一张任务卡。卡上写的敌人和增援就是会出现的全部"))
	var row := UIKit.hbox(36, BoxContainer.ALIGNMENT_CENTER)
	v.add_child(row)
	for i in run.card_offer.size():
		var col := UIKit.vbox(10)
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

## 一张任务卡：缩略图、主目标、敌人和增援、附加目标、奖励（14 §3.1）
static func mission_card(c: Dictionary) -> Control:
	var nm: bool = c.get("nightmare", false)
	var boss: bool = c.get("boss", false)
	var edge := Color(0.75, 0.5, 1.0) if nm else (Color(1.0, 0.55, 0.4) if boss else Color("8a7450"))
	var p := PanelContainer.new()
	var sb := UIKit.box(Color(0.045, 0.05, 0.075, 0.96), edge, 12, 3 if (nm or boss) else 2)
	sb.content_margin_left = 18; sb.content_margin_right = 18; sb.content_margin_top = 14; sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(500, 0)
	var v := UIKit.vbox(6)
	p.add_child(v)
	var head := UIKit.hbox(10)
	head.add_child(UIKit.icon(Expedition.GOAL_ICON.get(c["goal"]["type"], "act"), 30, edge.lightened(0.3)))
	head.add_child(UIKit.label(str(c.get("title", "")), 26, Color("f5e6ca")))
	if nm: head.add_child(UIKit.label("噩梦", 18, Color(0.85, 0.6, 1.0)))
	v.add_child(head)
	var mm := MiniMap.new()
	mm.custom_minimum_size = Vector2(460, 186)
	mm.show_card(c)
	v.add_child(mm)
	var goal := UIKit.hbox(8)
	goal.add_child(UIKit.label("主目标", 16, UIKit.DIM))
	goal.add_child(UIKit.label(Expedition.goal_text(c["goal"]), 20, Color(1.0, 0.88, 0.6)))
	v.add_child(goal)
	# 敌人：开局 + 增援
	var es := UIKit.hbox(6)
	es.add_child(UIKit.label("敌人", 16, UIKit.DIM))
	var counts := {}
	for e in c.get("enemies", []):
		var key: String = e["kind"] + ("~" if e.get("flee", false) else (("*" if e.get("elite", false) else "") + ("!" if e.get("boss", false) else "")))
		counts[key] = counts.get(key, 0) + 1
	for key in counts:
		var kind: String = key.trim_suffix("!").trim_suffix("*").trim_suffix("~")
		var nmk: String = HUD.unit_name(kind)
		var t := "%s×%d" % [nmk, counts[key]]
		if key.ends_with("!"): t = "首领 %s" % nmk
		elif key.ends_with("~"): t = "逃跑的%s" % nmk
		elif key.ends_with("*"): t = "★" + t
		es.add_child(UIKit.label(t, 17, MiniMap.ENEMY_COL.get(kind, Color.WHITE)))
	v.add_child(es)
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
		v.add_child(UIKit.label("增援：%d 波%s%s" % [waves.size(), cap, "，含 %d 只精英" % elites if elites else ""], 16, UIKit.TEXT))
	# 开局站位（28）：列阵是默认，不写；被包围、突袭、抢占先机写一行
	var fm := Expedition.formation_of(c)
	var fname := str(Deploy.info(fm).get("name", ""))
	if fm != "line" and not c.get("event_mods", []).any(func(x): return str(x).contains(fname)):
		var fr := UIKit.hbox(6)
		var fcol := Color(1.0, 0.55, 0.5) if fm == "ambush" else Color(0.6, 0.95, 0.75)
		fr.add_child(UIKit.icon(str(Deploy.info(fm).get("icon", "soldier")), 20, fcol))
		var fl := UIKit.label(Deploy.text(fm), 15, fcol, true)
		fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fr.add_child(fl)
		v.add_child(fr)
	for m in c.get("mods_applied", []):
		var parts: PackedStringArray = str(m).split(":")
		var d: Dictionary = Expedition.MODS.get("room" if parts[0] == "room" else "nightmare", {}).get(parts[1], {})
		if d.is_empty(): continue
		v.add_child(UIKit.label("%s：%s" % [d["name"], d["text"]], 15, Color(0.8, 0.72, 1.0), true))
	for t in c.get("event_mods", []):
		v.add_child(UIKit.label(str(t), 15, Color(1.0, 0.78, 0.55), true))
	if c.get("bonus", []).size(): v.add_child(_sep())
	for b in c.get("bonus", []):
		var row := UIKit.hbox(8)
		row.add_child(UIKit.label("附加", 16, UIKit.DIM))
		row.add_child(UIKit.label(Expedition.bonus_text(b), 18, UIKit.TEXT))
		var f := Control.new()
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(f)
		if b["icon"] == "calm":
			row.add_child(UIKit.icon("calm", 20, Color("ff6b7a")))
			row.add_child(UIKit.label("+1", 18, Color("ff9aa5")))
		else:
			row.add_child(UIKit.icon("coin", 20, Color(1.0, 0.82, 0.35)))
			row.add_child(UIKit.label("+%d" % int(Expedition.ECON.get("gold_bonus", 10)), 18, Color(1.0, 0.86, 0.5)))
		v.add_child(row)
	v.add_child(_sep())
	var rw := UIKit.hbox(8)
	rw.add_child(UIKit.label("奖励", 16, UIKit.DIM))
	if int(c.get("base_gold", 0)) > 0:
		rw.add_child(UIKit.icon("coin", 22, Color(1.0, 0.82, 0.35)))
		rw.add_child(UIKit.label("%d" % int(c["base_gold"]), 20, Color(1.0, 0.86, 0.5)))
	if c.get("relic", false):
		rw.add_child(UIKit.icon("chest", 22, Color(0.85, 0.65, 1.0)))
		rw.add_child(UIKit.label("遗物三选一" + ("（稀有以上）" if nm else ""), 18, Color(0.88, 0.75, 1.0)))
	if boss and int(c.get("base_gold", 0)) > 0:
		rw.add_child(UIKit.label("+ 契约三选一", 18, Color(0.88, 0.75, 1.0)))
	if boss and int(c.get("base_gold", 0)) == 0:
		rw.add_child(UIKit.label("天亮（这一局通关）", 18, Color(1.0, 0.86, 0.6)))
	v.add_child(rw)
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
		v.add_child(_title("走廊", "这里什么都没有"))
		var b := UIKit.button("继续往前走", true)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func(): Expedition.advance(run); refresh())
		v.add_child(b)
		return
	var rep := run.last_report
	if c.get("boss", false):
		var bn: String = c.get("title", "首领")
		v.add_child(_title("%s在等你们" % bn, "打不赢就再来一次，每输一次扣 1 点安稳度" if not rep.get("retry", false) else "它还站着。重新挑上场的怪物，再来一次"))
	else:
		v.add_child(_title("这一夜", "看清楚，然后挑三只上场"))
	var row := UIKit.hbox(30, BoxContainer.ALIGNMENT_CENTER)
	row.add_child(mission_card(c))
	v.add_child(row)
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

# ================================================================ 事件（14 §4）
func _event() -> void:
	var ev := RunEvents.def(run.event)
	var v := _center_col()
	v.add_child(_title(RunEvents.fill(run, run.event, ev.get("title", "事件")), ""))
	var p := UIKit.panel(0.92, Color(0.85, 0.7, 0.45, 0.45))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size = Vector2(980, 0)
	var row := UIKit.hbox(22)
	p.add_child(row)
	# 事件插画（16 §5）：左边一张 4:3 的画，右边文字和选项；没有画就只有文字
	var art := event_art(run.event, Vector2(560, 420))
	if art: row.add_child(art)
	var col := UIKit.vbox(10)
	row.add_child(col)
	var tw := 820 if art else 940
	var tx := UIKit.label(RunEvents.fill(run, run.event, ev.get("text", "")), 20, Color("e9dfcf"), true)
	tx.custom_minimum_size = Vector2(tw, 0)
	col.add_child(tx)
	col.add_child(_sep())
	for o in ev.get("options", []):
		col.add_child(_event_option(o, tw))
	v.add_child(p)

## 事件的插画：res://assets/events/<事件 id 或 art>.jpg，带一圈旧相框似的边；没有图返回 null
static func event_art(ev_id: String, sz: Vector2) -> Control:
	var e := RunEvents.def(ev_id)
	var path := "res://assets/events/%s.jpg" % str(e.get("art", ev_id))
	if not ResourceLoader.exists(path): return null
	var fr := PanelContainer.new()
	fr.add_theme_stylebox_override("panel", UIKit.box(Color(0.03, 0.03, 0.05, 1), Color("8a7450"), 4, 3))
	fr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.custom_minimum_size = sz
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fr.add_child(tr)
	return fr

func _event_option(o: Dictionary, w := 940) -> Control:
	var ok := RunEvents.option_ok(run, o)
	var blue: bool = o.get("blue", false)
	var edge := Color(0.45, 0.7, 1.0) if blue else Color("8a7450")
	if not ok: edge = Color(0.3, 0.32, 0.38)
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, 64)
	b.add_theme_stylebox_override("normal", UIKit.box(Color(0.05, 0.06, 0.09, 0.95), edge.darkened(0.2), 8, 2))
	b.add_theme_stylebox_override("hover", UIKit.box(Color(0.1, 0.1, 0.14, 0.98), edge.lightened(0.2), 8, 2))
	b.add_theme_stylebox_override("pressed", UIKit.box(Color(0.12, 0.1, 0.14, 1), Color.WHITE, 8, 2))
	b.add_theme_stylebox_override("disabled", UIKit.box(Color(0.04, 0.04, 0.05, 0.7), edge, 8, 1))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.disabled = not ok
	var h := UIKit.vbox(2)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 16; h.offset_right = -16; h.offset_top = 8; h.offset_bottom = -8
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var head := UIKit.hbox(10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if blue: head.add_child(UIKit.label("◆", 18, Color(0.5, 0.75, 1.0) if ok else Color(0.4, 0.42, 0.5)))
	head.add_child(UIKit.label(RunEvents.fill(run, run.event, o["text"]), 21, (Color(0.75, 0.88, 1.0) if blue else Color("f5e6ca")) if ok else Color(0.5, 0.5, 0.56)))
	var reqs: Array = o.get("requires", [])
	if reqs.size():
		var need := "、".join(reqs.map(func(c): return RunEvents.cond_text(c)))
		head.add_child(UIKit.label("（%s）" % need, 15, Color(0.55, 0.7, 0.95) if ok else Color(0.85, 0.5, 0.5)))
	h.add_child(head)
	var pv := UIKit.label(RunEvents.fill(run, run.event, str(o.get("preview", ""))), 16, UIKit.TEXT if ok else Color(0.45, 0.45, 0.5), true)
	pv.custom_minimum_size.x = w - 32
	h.add_child(pv)
	# 结果写得长时按钮跟着变高（中文按每字 16 像素估行数；自动换行的标签在按钮里量不出高度）
	var lines := ceili(str(o.get("preview", "")).length() * 16.5 / float(w - 32))
	b.custom_minimum_size.y = maxi(64, 42 + 22 * lines)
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

## 要先选一只怪物（或一件遗物）的选项：在选项下面展开一排
func _pick_row(o: Dictionary) -> Control:
	var row := UIKit.hbox(10, BoxContainer.ALIGNMENT_CENTER)
	row.add_child(UIKit.label("选一只怪物：" if RunEvents.pick_kind(o) == "hero" else "交出哪一件：", 17, UIKit.DIM))
	for x in RunEvents.pick_choices(run, o):
		var b := Button.new()
		b.add_theme_stylebox_override("normal", UIKit.box(Color(0.06, 0.07, 0.1, 0.95), Color("8a7450"), 8, 1))
		b.add_theme_stylebox_override("hover", UIKit.box(Color(0.12, 0.1, 0.14, 0.98), UIKit.BRASS, 8, 2))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var hb := UIKit.hbox(6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.position = Vector2(8, 4)
		if RunEvents.pick_kind(o) == "hero":
			var pt := UIKit.portrait(x, 40)
			pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(pt)
			hb.add_child(UIKit.label(HUD.HERO_NAME.get(x, x), 17))
			b.custom_minimum_size = Vector2(150, 56)
		else:
			var d := Relics.def(x)
			hb.add_child(UIKit.icon(str(d.get("icon", "act")), 30, Relics.color(x)))
			hb.add_child(UIKit.label(d.get("name", x), 17, Relics.color(x)))
			b.custom_minimum_size = Vector2(170, 48)
			b.tooltip_text = HUD.relic_tip(x)
		b.add_child(hb)
		var pick: String = x
		b.pressed.connect(func(): _choose_event(o["id"], pick))
		row.add_child(b)
	return row

func _choose_event(opt_id: String, pick: String) -> void:
	if busy: return
	Audio.sfx("ui_confirm")
	event_pick = {}
	event_report = RunEvents.choose(run, run.event, opt_id, pick)
	refresh()

func _event_result() -> void:
	var rep := event_report
	var v := _center_col()
	v.add_child(_title(rep.get("title", ""), "你们选择了：%s" % rep.get("option", "")))
	var art := event_art(str(rep.get("event", "")), Vector2(320, 240))
	if art:
		art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(art)
	var p := UIKit.panel(0.9)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size = Vector2(620, 0)
	var lv := UIKit.vbox(8)
	p.add_child(lv)
	var col := {"good": Color(0.6, 1.0, 0.7), "bad": Color(1.0, 0.55, 0.55), "gold": Color(1.0, 0.86, 0.5), "dim": Color(0.85, 0.8, 0.75)}
	for ln in rep.get("lines", []):
		var h := UIKit.hbox(10)
		h.add_child(UIKit.icon(str(ln[0]), 22, col.get(ln[2], UIKit.TEXT)))
		var l := UIKit.label(str(ln[1]), 18, col.get(ln[2], UIKit.TEXT), true)
		l.custom_minimum_size.x = 540
		h.add_child(l)
		lv.add_child(h)
	if rep.get("lines", []).is_empty(): lv.add_child(UIKit.label("什么也没发生。", 18, UIKit.DIM))
	if run.pending.size(): lv.add_child(UIKit.label("接下来：%s" % run.pending[0].get("title", ""), 16, Color(0.85, 0.7, 1.0)))
	v.add_child(p)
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
	v.add_child(_title(p.get("title", "招募"), p.get("sub", "")))
	var row := UIKit.hbox(24, BoxContainer.ALIGNMENT_CENTER)
	for k in p["ids"]:
		var b := UIKit.button(HUD.HERO_NAME.get(k, k), true)
		var kk: String = k
		b.pressed.connect(func():
			Expedition.take_pending(run, kk)
			Meta.join_run(kk)
			refresh())
		row.add_child(b)
	var skip := UIKit.button("算了")
	skip.pressed.connect(func():
		Expedition.take_pending(run, "")
		refresh())
	row.add_child(skip)
	v.add_child(row)

## 升级（21、14 §5.5）：属性三选一
func _levelup(p: Dictionary) -> void:
	var v := _center_col()
	v.add_child(_title(p.get("title", "升级"), p.get("sub", "")))
	var row := UIKit.hbox(24, BoxContainer.ALIGNMENT_CENTER)
	row.add_child(UIKit.portrait(str(p["unit"]), 120))
	for id in p["ids"]:
		var ci := Bonds.choice_info(id)
		var head := str(ci.get("name", id))
		if str(ci.get("sub", "")) != "": head += "「%s」" % ci["sub"]
		var b := UIKit.button("%s\n%s" % [head, ci.get("text", "")], true)
		b.custom_minimum_size = Vector2(240, 120)
		if ci["kind"] != "stat":
			var sk := Bonds._skill_by_name(str(ci["skill"]))
			b.tooltip_text = "%s（%s）\n%s" % [sk.get("name", ""), sk.get("kind", ""), sk.get("effect", "")]
		var iid: String = id
		b.pressed.connect(func():
			Expedition.take_pending(run, iid)
			refresh())
		row.add_child(b)
	v.add_child(row)

# ================================================================ 商店（14 §5.2）
func _shop() -> void:
	var v := _center_col()
	var mul := RunShop.mult(run)
	v.add_child(_title("深夜的杂货铺", "梦里的店只收金币。货架刷新只换没卖掉的格子" + ("（价格 ×%.2f）" % mul if absf(mul - 1.0) > 0.01 else "")))
	var row := UIKit.hbox(16, BoxContainer.ALIGNMENT_CENTER)
	for i in run.shop["slots"].size():
		row.add_child(_shop_slot(i))
	v.add_child(row)
	var bottom := UIKit.hbox(24, BoxContainer.ALIGNMENT_CENTER)
	# 服务
	var sp := UIKit.panel(0.9)
	var sv := UIKit.vbox(8)
	sp.add_child(sv)
	sv.add_child(UIKit.label("服务", 18, UIKit.BRASS))
	var why := RunShop.calm_why(run)
	var cb := UIKit.button("安稳度 +1　%d 金" % RunShop.calm_price(run))
	cb.disabled = why != ""
	cb.tooltip_text = "买一夜安稳。本局每买一次贵 20，每家店最多 2 次" + ("\n" + why if why != "" else "")
	cb.pressed.connect(func(): if RunShop.buy_calm(run): refresh())
	var ch := UIKit.hbox(8)
	ch.add_child(UIKit.icon("calm", 24, Color("ff6b7a")))
	ch.add_child(cb)
	if why != "": ch.add_child(UIKit.label(why, 14, UIKit.DIM))
	sv.add_child(ch)
	var scarred := run.team.filter(func(k): return int(run.scars.get(k, 0)) > 0)
	if scarred.is_empty():
		sv.add_child(UIKit.label("包扎（%d 金）：没有怪物带伤痕" % RunShop.bandage_price(run), 15, UIKit.DIM))
	for k in scarred:
		var bw := RunShop.bandage_why(run, k)
		var bb := UIKit.button("包扎 %s　%d 金" % [HUD.HERO_NAME.get(k, k), RunShop.bandage_price(run)])
		bb.disabled = bw != ""
		bb.tooltip_text = "去掉它的全部伤痕（%d 道）" % int(run.scars[k]) + ("\n" + bw if bw != "" else "")
		var kk: String = k
		bb.pressed.connect(func(): if RunShop.bandage(run, kk): refresh())
		sv.add_child(bb)
	# 重修（24）：撤销最近一次升级，同一组三张卡重选
	var rw := RunShop.respec_why(run)
	var rsb := UIKit.button("重修　%d 金" % RunShop.respec_price(run))
	rsb.disabled = rw != ""
	var last_pick := ""
	if run.lv_hist.size():
		var h: Dictionary = run.lv_hist[-1]
		last_pick = "%s 选了「%s」" % [HUD.HERO_NAME.get(h["unit"], h["unit"]), Bonds.choice_info(str(h["pick"])).get("name", "")]
	rsb.tooltip_text = "撤销最近一次升级，用同一组三张卡重新选（不重新抽）" + ("\n最近一次：" + last_pick if last_pick != "" else "") + ("\n" + rw if rw != "" else "")
	rsb.pressed.connect(func(): if RunShop.respec(run): refresh())
	sv.add_child(rsb)
	bottom.add_child(sp)
	# 卖遗物
	var sellp := UIKit.panel(0.9)
	var sl := UIKit.vbox(8)
	sellp.add_child(sl)
	sl.add_child(UIKit.label("卖掉遗物（约买价的三分之一；契约不能卖）", 18, UIKit.BRASS))
	var sr := HFlowContainer.new()
	sr.custom_minimum_size = Vector2(520, 0)
	sr.add_theme_constant_override("h_separation", 8)
	sr.add_theme_constant_override("v_separation", 8)
	var can_sell := RunShop.sellable(run)
	if can_sell.is_empty(): sl.add_child(UIKit.label("没有能卖的遗物", 15, UIKit.DIM))
	for id in can_sell:
		var d := Relics.def(id)
		var b := UIKit.button("%s +%d" % [d.get("name", id), RunShop.sell_price(id)], false, 16)
		b.tooltip_text = HUD.relic_tip(id)
		var rid: String = id
		b.pressed.connect(func(): if RunShop.sell(run, rid): refresh())
		sr.add_child(b)
	sl.add_child(sr)
	bottom.add_child(sellp)
	# 刷新、离开
	var right := UIKit.vbox(12, BoxContainer.ALIGNMENT_CENTER)
	var rb := UIKit.button("刷新货架　%d 金" % RunShop.refresh_price(run))
	rb.disabled = not RunShop.can_refresh(run)
	rb.pressed.connect(func(): if RunShop.refresh(run): refresh())
	right.add_child(rb)
	var lb := UIKit.button("离开商店", true)
	lb.custom_minimum_size = Vector2(220, 56)
	lb.pressed.connect(func():
		if busy: return
		RunShop.leave(run)
		refresh())
	right.add_child(lb)
	bottom.add_child(right)
	v.add_child(bottom)

func _shop_slot(i: int) -> Control:
	var s: Dictionary = run.shop["slots"][i]
	var id: String = s["id"]
	var p := PanelContainer.new()
	var rc := Relics.color(id) if id != "" else Color(0.3, 0.3, 0.35)
	var sb := UIKit.box(Color(0.05, 0.05, 0.075, 0.96), rc.darkened(0.3) if not s["sold"] else Color(0.2, 0.2, 0.24), 12, 2)
	sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 12; sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(250, 330)
	var v := UIKit.vbox(6)
	p.add_child(v)
	var tag: String = {"general": "", "theme": "房间主题", "special": "队伍专属"}.get(s["type"], "")
	var top_row := UIKit.hbox(6)
	if tag != "": top_row.add_child(UIKit.label(tag, 14, UIKit.DIM))
	if s["sale"] and not s["sold"]: top_row.add_child(UIKit.label("特价 半价", 15, Color(1.0, 0.55, 0.4)))
	v.add_child(top_row)
	if id == "" or s["sold"]:
		var e := UIKit.label("（卖掉了）" if s["sold"] else "（空）", 18, UIKit.DIM)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(e)
		if s["sold"] and id != "": v.add_child(UIKit.label(Relics.def(id).get("name", ""), 16, UIKit.DIM))
		return p
	var d := Relics.def(id)
	var els: Array = d.get("element", [])
	var ic := UIKit.icon(str(d.get("icon", "act")), 56, Relics.ELEM_COL.get(els[0], rc) if els.size() else rc)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var nl := UIKit.label(d.get("name", id), 21, Color("f5e6ca"))
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nl)
	var meta := UIKit.hbox(6, BoxContainer.ALIGNMENT_CENTER)
	meta.add_child(UIKit.label(Relics.RARITY_NAME.get(d.get("rarity", ""), ""), 14, rc))
	for el in els: meta.add_child(UIKit.label(el, 14, Relics.ELEM_COL.get(el, Color.WHITE)))
	v.add_child(meta)
	var tx := UIKit.label(d.get("text", ""), 15, UIKit.TEXT, true)
	tx.custom_minimum_size = Vector2(220, 0)
	tx.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tx)
	var price := RunShop.slot_price(run, i)
	var b := UIKit.button("买下　%d 金" % price, true, 18)
	b.disabled = not RunShop.can_buy(run, i)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func(): if RunShop.buy(run, i): refresh())
	v.add_child(b)
	p.tooltip_text = HUD.relic_tip(id)
	return p

# ================================================================ 结算 = 一夜回顾（14 §1.5、23 §6）
func _end() -> void:
	if TipLayer.current(): TipLayer.current().close_card()
	var v := _center_col()
	var win := run.result == "clear"
	var end := Expedition.ending(run)
	var title := {"clear": str(end["title"]), "be": "孩子醒了", "abandon": "提前回家"}.get(run.result, "结束")
	var sub := {"clear": str(end["sub"]), "be": "安稳度耗尽。梦碎了，但你们走过的路还在", "abandon": "怪物们被叫醒，先回家"}.get(run.result, "")
	if win and run.ascension >= Ascension.max_level():     # 最长的一夜（32 §4）
		var top_end: Dictionary = Ascension.DB.get("ending_top", {})
		title = str(top_end.get("title", title)); sub = str(top_end.get("sub", sub))
	v.add_child(_title(title, sub))
	v.add_child(_recap_path())
	var cols := UIKit.hbox(18, BoxContainer.ALIGNMENT_CENTER)
	v.add_child(cols)
	var p := UIKit.panel(0.9, Color(0.85, 0.7, 0.45, 0.5) if win else Color(0.8, 0.35, 0.4, 0.5))
	p.custom_minimum_size = Vector2(470, 0)
	var lv := UIKit.vbox(9)
	p.add_child(lv)
	lv.add_child(_stat("claw", "战斗", "%d 场，赢 %d 场" % [run.stats["battles"], run.stats["wins"]]))
	lv.add_child(_stat("skull", "击杀", "亲手 %d，借环境 %d" % [run.stats["hand_kills"], run.stats["env_kills"]]))
	lv.add_child(_stat("calm", "倒下", "%d 次（安稳度失去 %d、补回 %d）" % [run.stats["downs"], run.stats["calm_lost"], run.stats["calm_gained"]]))
	lv.add_child(_stat("coin", "金币", "一共得到 %d，剩下 %d" % [run.stats["gold_earned"], run.gold]))
	var bosses := run.beaten.map(func(b): return str(Expedition.boss_of(str(b.get("house", "")), str(b.get("boss", ""))).get("name", b.get("boss", ""))))
	lv.add_child(_stat("crown", "打败的 Boss", "、".join(bosses) if bosses.size() else "没有"))
	if run.ascension > 0 or (win and Meta.profile and Meta.profile.asc_top < 0):
		var at := "长夜 %d" % run.ascension if run.ascension > 0 else "普通"
		if win and Meta.profile and run.ascension > Meta.profile.asc_top:     # 第一次熬过这一级（回安全屋时才记进存档）
			if run.ascension == 0: at = "第一次天亮：长夜开放了"
			elif run.ascension < Ascension.max_level(): at += "，第一次熬过：长夜 %d 开放了" % (run.ascension + 1)
			else: at += "，最长的一夜也熬过了"
		lv.add_child(_stat("nightsky", "夜", at))
	var rl := UIKit.hbox(12)
	rl.add_child(UIKit.icon("chest", 22, UIKit.BRASS))
	var rn := UIKit.label("遗物 %d" % run.relics.size(), 18, UIKit.DIM)
	rn.custom_minimum_size.x = 96
	rl.add_child(rn)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 5)
	chips.add_theme_constant_override("v_separation", 5)
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in run.relics: chips.add_child(_relic_chip(id))
	if run.relics.is_empty(): chips.add_child(UIKit.label("没有", 18))
	rl.add_child(chips)
	lv.add_child(rl)
	cols.add_child(p)
	cols.add_child(_recap_team())
	var seed_l := UIKit.label("种子 %s" % str(run.seed_value), 14, Color(0.55, 0.6, 0.7, 0.8))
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

## 走过的房子：每栋一张小门画 + 名字 + 结果
func _recap_path() -> Control:
	var row := UIKit.hbox(10, BoxContainer.ALIGNMENT_CENTER)
	if run.rooms.is_empty():
		row.add_child(UIKit.label("还没推开第一扇门", 18, UIKit.DIM))
		return row
	for i in run.rooms.size():
		var r: Dictionary = run.rooms[i]
		var rd: Dictionary = Expedition.ROOMS.get(r["type"], {})
		var c := Color(str(rd.get("color", "c9b28a")))
		var done: bool = r.get("result", "") == "clear"
		if i > 0: row.add_child(UIKit.label("→", 22, UIKit.BRASS if done else UIKit.DIM))
		var col := UIKit.vbox(4)
		var art := _door_art(str(r["type"]), c)
		var tr := art.get_child(0) as TextureRect if art.get_child_count() else null
		if tr: tr.custom_minimum_size = Vector2(150, 82)
		if not done: art.modulate = Color(0.6, 0.6, 0.66)
		col.add_child(art)
		var nm := UIKit.label("%s　%s" % [rd.get("name", r["type"]), "✓" if done else "在这里醒来"], 16, Color("f5e6ca") if done else Color(1, 0.65, 0.55))
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(nm)
		row.add_child(col)
	return row

## 每只怪物：等级、亲手击杀、倒下；亲手击杀最多的是"本局最佳"
func _recap_team() -> Control:
	var p := UIKit.panel(0.9, Color(1, 1, 1, 0.12))
	p.custom_minimum_size = Vector2(380, 0)
	var v := UIKit.vbox(8)
	p.add_child(v)
	v.add_child(UIKit.label("这一夜的大家", 18, UIKit.BRASS))
	var kb: Dictionary = run.stats.get("kills_by", {})
	var mem: Dictionary = Meta.run.get("members", {}) if Meta.in_run() else {}
	var best := ""
	for k in run.team:
		if int(kb.get(k, 0)) > int(kb.get(best, 0)): best = k
	for k in run.team:
		var h := UIKit.hbox(10)
		h.add_child(UIKit.portrait(k, 44))
		var info := UIKit.vbox(0)
		var nm := UIKit.hbox(8)
		nm.add_child(UIKit.label(SortieCheck.name_of(k), 17, Color("f5e6ca")))
		if k == best: nm.add_child(UIKit.label("本局最佳", 14, Color("ffd38d")))
		info.add_child(nm)
		var m: Dictionary = mem.get(k, {})
		var line := "Lv %d　·　击杀 %d　·　倒下 %d" % [int(run.level.get(k, 1)), int(kb.get(k, 0)), int(m.get("downs", 0))]
		if int(m.get("battles", 0)) == 0: line = "这一夜没上场"
		info.add_child(UIKit.label(line, 15, UIKit.DIM))
		h.add_child(info)
		v.add_child(h)
	return p

func _relic_chip(id: String) -> Control:
	var d := Relics.def(id)
	var chip := PanelContainer.new()
	var sb := HUD.panel_style(0.8, 6, Relics.color(id))
	sb.set_border_width_all(2)
	sb.content_margin_left = 3; sb.content_margin_right = 3; sb.content_margin_top = 3; sb.content_margin_bottom = 3
	chip.add_theme_stylebox_override("panel", sb)
	var els: Array = d.get("element", [])
	var col: Color = Relics.ELEM_COL.get(els[0], Color.WHITE) if els.size() else Relics.color(id)
	chip.add_child(UIKit.icon(str(d.get("icon", "act")), 26, col))
	chip.tooltip_text = HUD.relic_tip(id)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	return chip

func _stat(icon: String, name: String, val: String) -> Control:
	var h := UIKit.hbox(12)
	h.add_child(UIKit.icon(icon, 22, UIKit.BRASS))
	var n := UIKit.label(name, 18, UIKit.DIM)
	n.custom_minimum_size.x = 96
	h.add_child(n)
	var l := UIKit.label(val, 18, UIKit.TEXT, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h

# ================================================================ 小部件
func _center_col() -> VBoxContainer:
	var v := UIKit.vbox(12, BoxContainer.ALIGNMENT_CENTER)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.add_child(v)
	return v

func _title(t: String, sub: String) -> Control:
	var v := UIKit.vbox(4)
	var a := UIKit.label(t, 36, Color("faedda"))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	if sub != "":
		var b := UIKit.label(sub, 17, Color("b2becc"))
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(b)
	return v
