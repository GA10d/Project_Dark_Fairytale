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
	pause_menu = preload("res://scripts/view/pause_menu.gd").new()
	pause_menu.run_mode = true
	pause_menu.room1_cleared = run != null and run.rooms.size() > 0 and run.rooms[0].get("result", "") == "clear"
	add_child(pause_menu)
	pause_menu.shade.theme = UIKit.theme()
	pause_menu.home_requested.connect(func(): Meta.end_run("abandon"))
	Audio.start_music()
	Audio.set_intensity(0)
	if run == null or not run.expedition:
		Meta.go_home.call_deferred()
		return
	refresh.call_deferred()

# ================================================================ 刷新
func refresh() -> void:
	_top()
	_track()
	_team()
	UIKit.clear(body)
	# 战后奖励先处理（遗物三选一、契约三选一）
	if run.pending.size() and run.phase != "end":
		var p: Dictionary = run.pending[0]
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
		"end": _end()
	advanced.emit()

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
				ic.tooltip_text = {"battle": "战斗：两张任务卡选一张", "battle_nm": "战斗：两张卡里有一张噩梦卡（更难，必掉遗物）", "boss": "首领：%s" % Expedition.ROOMS.get(run.room().get("type", ""), {}).get("boss", {}).get("name", ""), "event": "事件", "shop": "商店"}.get(t, t)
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
		p.tooltip_text = HUD.HERO_NAME.get(k, k)
		team_row.add_child(p)

# ================================================================ 选门（14 §2.1、§2.2）
func _doors() -> void:
	var v := _center_col()
	v.add_child(_title("推开哪一扇门？", "门后是孩子家里的一个房间。进去之后要打完 %d 个节点才能出来" % Expedition.layout_nodes(run).size()))
	var row := UIKit.hbox(28, BoxContainer.ALIGNMENT_CENTER)
	v.add_child(row)
	for i in run.door_offer.size():
		row.add_child(_door_card(run.door_offer[i], i))

func _door_card(d: Dictionary, i: int) -> Control:
	var rd: Dictionary = Expedition.ROOMS[d["type"]]
	var c := Color(str(rd.get("color", "ffffff")))
	var b := Button.new()
	b.custom_minimum_size = Vector2(330, 470)
	b.add_theme_stylebox_override("normal", UIKit.box(Color(0.05, 0.05, 0.08, 0.95), c.darkened(0.35), 14, 2))
	b.add_theme_stylebox_override("hover", UIKit.box(Color(0.09, 0.08, 0.12, 0.98), c, 14, 3))
	b.add_theme_stylebox_override("pressed", UIKit.box(Color(0.12, 0.1, 0.14, 1), Color.WHITE, 14, 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var cv := UIKit.vbox(12, BoxContainer.ALIGNMENT_BEGIN)
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.offset_left = 22; cv.offset_right = -22; cv.offset_top = 22; cv.offset_bottom = -20
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cv)
	var door := UIKit.icon("door", 96, c)
	door.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cv.add_child(door)
	var nm := UIKit.label(rd["name"], 34, Color("f5e6ca"))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(nm)
	var el := UIKit.hbox(8, BoxContainer.ALIGNMENT_CENTER)
	el.add_child(UIKit.icon(rd.get("icon", "act"), 22, c))
	el.add_child(UIKit.label("主元素：%s" % rd.get("element", ""), 18, c))
	cv.add_child(el)
	var line := UIKit.label("“%s”" % rd.get("line", ""), 16, UIKit.DIM, true)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(line)
	cv.add_child(_sep())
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
		var key: String = e["kind"] + ("*" if e.get("elite", false) else "") + ("!" if e.get("boss", false) else "")
		counts[key] = counts.get(key, 0) + 1
	for key in counts:
		var kind: String = key.trim_suffix("!").trim_suffix("*")
		var nmk: String = HUD.UNIT_NAME.get(kind, kind)
		var t := "%s×%d" % [nmk, counts[key]]
		if key.ends_with("!"): t = "首领 %s" % nmk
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
	for m in c.get("mods_applied", []):
		var parts: PackedStringArray = str(m).split(":")
		var d: Dictionary = Expedition.MODS.get("room" if parts[0] == "room" else "nightmare", {}).get(parts[1], {})
		if d.is_empty(): continue
		v.add_child(UIKit.label("%s：%s" % [d["name"], d["text"]], 15, Color(0.8, 0.72, 1.0), true))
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
		# 事件、商店节点（下一个 PR）：先直接往前走
		v.add_child(_title("走廊", "这里还什么都没有"))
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

# ================================================================ 结算（14 §1.5）
func _end() -> void:
	var v := _center_col()
	var win := run.result == "clear"
	var title := {"clear": "黎明", "be": "孩子醒了", "abandon": "回家"}.get(run.result, "结束")
	var sub := {"clear": "四个房间都守住了。孩子一觉睡到了天亮", "be": "安稳度耗尽。梦碎了，但你们走过的路还在"}.get(run.result, "")
	v.add_child(_title(title, sub))
	var p := UIKit.panel(0.9, Color(0.85, 0.7, 0.45, 0.5) if win else Color(0.8, 0.35, 0.4, 0.5))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size = Vector2(720, 0)
	var lv := UIKit.vbox(10)
	p.add_child(lv)
	var rooms := []
	for r in run.rooms:
		var rd: Dictionary = Expedition.ROOMS.get(r["type"], {})
		rooms.append("%s%s" % [rd.get("name", r["type"]), "" if r.get("result", "") == "clear" else "（没走完）"])
	lv.add_child(_stat("door", "走过的房间", " → ".join(rooms) if rooms.size() else "还没进门"))
	lv.add_child(_stat("claw", "战斗", "%d 场，赢 %d 场" % [run.stats["battles"], run.stats["wins"]]))
	lv.add_child(_stat("skull", "击杀", "亲手 %d，环境 %d" % [run.stats["hand_kills"], run.stats["env_kills"]]))
	lv.add_child(_stat("calm", "倒地", "%d 次（安稳度失去 %d、补回 %d）" % [run.stats["downs"], run.stats["calm_lost"], run.stats["calm_gained"]]))
	lv.add_child(_stat("coin", "金币", "一共得到 %d，剩下 %d" % [run.stats["gold_earned"], run.gold]))
	lv.add_child(_stat("chest", "遗物", "、".join(run.relics.map(func(id): return Relics.def(id).get("name", id))) if run.relics.size() else "没有"))
	lv.add_child(_stat("moon", "种子", str(run.seed_value)))
	v.add_child(p)
	var b := UIKit.button("回安全屋", true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(240, 56)
	b.pressed.connect(func():
		if busy: return
		busy = true
		Meta.end_run(run.result))
	v.add_child(b)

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
