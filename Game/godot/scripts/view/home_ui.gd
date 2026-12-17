class_name HomeUI
extends CanvasLayer
## 安全屋的界面（策划案 12 第 1.6、2 节）：悬停名牌、怪物卡、回家结算、解锁仪式、入住碎片、
## 出征三步（选队 → 配技能 → 全队检查）、画本（不出征时配置预设）、日记。
## 数据都读写 Meta.profile；改动立刻生效，关面板时存盘。

signal depart(team: Array, loadouts: Dictionary)
signal modal_closed
signal monster_changed(kind: String)   # 解锁、读碎片后刷新头顶气泡

const W := 1440.0
const H := 800.0
const ASC_COL := Color(0.72, 0.78, 1.0)     # 长夜（32）的颜色：月光蓝
const DREAM_COL := Color(0.85, 0.72, 1.0)   # 渐进解锁（34）：梦更深了

var prof: Profile
var root: Control
var caption: Label
var hint: Label
var hover_tag: PanelContainer
var hover_label: Label
var card: PanelContainer        # 点怪物后右侧的小卡
var modal: Control              # 全屏面板（出征流程、仪式、画本、日记、结算）
var flow_team: Array = []
var flow_mode := ""             # sortie / archive
var edit_idx := 0
var sel_slot := -1
var filter := ""
var hovered := ""

func _ready() -> void:
	layer = 6
	prof = Meta.profile
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIKit.theme()
	add_child(root)
	var top := UIKit.panel(0.72)
	top.position = Vector2(24, 18)
	var tv := UIKit.hbox(12)
	top.add_child(tv)
	tv.add_child(UIKit.icon("moon", 30, Color(1, 0.85, 0.6)))
	caption = UIKit.label("家", 22, Color("f9d8a1"))
	tv.add_child(caption)
	root.add_child(top)
	hint = UIKit.label("点门出征　·　点怪物看看它　·　书桌上的画本：配置技能　·　床头柜：日记", 16, UIKit.DIM)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.position = Vector2(-hint.get_combined_minimum_size().x * 0.5, -46)
	root.add_child(hint)
	hover_tag = PanelContainer.new()
	hover_tag.add_theme_stylebox_override("panel", HUD.panel_style(0.9, 6, Color(1, 1, 1, 0.15)))
	hover_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_label = UIKit.label("", 17)
	hover_tag.add_child(hover_label)
	hover_tag.visible = false
	root.add_child(hover_tag)

func set_dawn(dawn: bool) -> void:
	caption.text = "家 · 破晓" if dawn else "家 · 夜"

func is_modal() -> bool:
	return modal != null

# ---------------------------------------------------------------- 悬停名牌
func show_hover(txt: String, at: Vector2) -> void:
	if txt == "" or is_modal():
		hover_tag.visible = false
		return
	hover_label.text = txt
	hover_tag.reset_size()
	hover_tag.position = at + Vector2(-hover_tag.size.x * 0.5, -hover_tag.size.y - 18)
	hover_tag.visible = true

func member_line(kind: String) -> String:
	return "%s　技能 %d/%d" % [SortieCheck.name_of(kind), prof.unlocked(kind).size(), Profile.slot_ids(kind).size()]

# ---------------------------------------------------------------- 怪物卡（点怪物）
func show_monster(kind: String) -> void:
	close_card()
	card = UIKit.panel(0.92, Color("886e4d"))
	card.custom_minimum_size = Vector2(340, 0)
	card.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	card.position = Vector2(-370, -200)
	root.add_child(card)
	var v := UIKit.vbox(10)
	card.add_child(v)
	var head := UIKit.hbox(12)
	head.add_child(UIKit.portrait(kind, 96))
	var hv := UIKit.vbox(4)
	hv.add_child(UIKit.label(SortieCheck.name_of(kind), 26, Color("f5e6ca")))
	var m := prof.member(kind)
	hv.add_child(UIKit.label("技能 %d/%d　·　出征 %d 次" % [prof.unlocked(kind).size(), Profile.slot_ids(kind).size(), int(m["sorties"])], 16, UIKit.DIM))
	var best := prof.asc_best_of(kind)
	if best >= 0:     # 长夜贴纸（32 §4）：带着它通关过的最高等级
		var bl := UIKit.hbox(6)
		bl.add_child(UIKit.icon("nightsky", 18, ASC_COL))
		bl.add_child(UIKit.label("带着它天亮过" if best == 0 else "带着它熬过了长夜 %d" % best, 15, ASC_COL))
		hv.add_child(bl)
	var lr: Dictionary = m["last_run"]
	if lr.get("brought", false):
		var t := "上一局：上场 %d 场" % int(lr["battles"]) if int(lr["battles"]) > 0 else "上一局：带了，但没上场"
		if int(lr["downs"]) > 0: t += "，倒下 %d 次" % int(lr["downs"])
		hv.add_child(UIKit.label(t, 15, UIKit.DIM))
	head.add_child(hv)
	v.add_child(head)
	var icons := UIKit.hbox(6)
	for sid in prof.loadout(kind):
		var s := Profile.skill_info(kind, sid)
		var ic := UIKit.icon(UIKit.skill_icon(s), 30, UIKit.skill_color(kind, s))
		ic.mouse_filter = Control.MOUSE_FILTER_STOP
		ic.tooltip_text = UIKit.skill_tip(kind, s)
		icons.add_child(ic)
	v.add_child(UIKit.label("当前配置（%s）" % prof.preset(kind)["name"], 14, UIKit.DIM))
	v.add_child(icons)
	if prof.pending(kind) > 0:
		var b := UIKit.button("%s想起了一件事" % SortieCheck.name_of(kind), true, 18)
		b.pressed.connect(func(): open_ceremony(kind, Callable()))
		v.add_child(b)
	if not m["lore"]["intro_read"]:
		var b2 := UIKit.button("它是怎么来的", true, 18)
		b2.pressed.connect(func(): open_intro(kind))
		v.add_child(b2)
	var row := UIKit.hbox(8)
	var bp := UIKit.button("配置技能")
	bp.pressed.connect(func(): open_archive(kind))
	row.add_child(bp)
	var bd := UIKit.button("日记")
	bd.pressed.connect(func(): open_diary(kind))
	row.add_child(bd)
	v.add_child(row)

func close_card() -> void:
	if card: card.queue_free()
	card = null

# ---------------------------------------------------------------- 全屏面板
func _open_modal(alpha := 0.78) -> VBoxContainer:
	close_modal(false)
	close_card()
	hover_tag.visible = false
	modal = ColorRect.new()
	(modal as ColorRect).color = Color(0.015, 0.02, 0.035, alpha)
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(modal)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var p := UIKit.panel(0.94, Color("886e4d"))
	center.add_child(p)
	var v := UIKit.vbox(14)
	p.add_child(v)
	return v

func close_modal(emit := true) -> void:
	if modal:
		modal.queue_free()
		modal = null
		prof.save()
		if emit: modal_closed.emit()

func _title(v: Container, txt: String, sub := "") -> void:
	var h := UIKit.hbox(14, BoxContainer.ALIGNMENT_CENTER)
	h.add_child(UIKit.label(txt, 32, Color("faedda")))
	if sub != "": h.add_child(UIKit.label(sub, 18, Color(1, 0.85, 0.6)))
	v.add_child(h)

func _buttons(v: Container, items: Array) -> HBoxContainer:
	var h := UIKit.hbox(16, BoxContainer.ALIGNMENT_CENTER)
	for it in items: h.add_child(it)
	v.add_child(h)
	return h

# ---------------------------------------------------------------- 回家结算（破晓）
func show_settlement(ls: Dictionary) -> void:
	var v := _open_modal(0.55)
	var res: String = ls.get("result", "")
	var head: String = {"clear": "天亮了：这一夜守住了", "be": "梦碎了：大家先回家", "abandon": "提前回家"}.get(res, "回家了")
	_title(v, head)
	if res == "abandon" and not ls.get("room1_cleared", false):
		v.add_child(UIKit.label("没打完第一个房间就回来了：这一局不算出征", 17, Color(1, 0.75, 0.55)))
	var mem: Dictionary = ls.get("members", {})
	for k in mem:
		var r: Dictionary = mem[k]
		var row := UIKit.hbox(14)
		row.add_child(UIKit.portrait(k, 64))
		var t := SortieCheck.name_of(k) + "　"
		if r.get("sortie", false):
			t += "出征 +1"
			if int(r["unlocks"]) > 0: t += "　·　可解锁 %d" % int(r["unlocks"])
			if int(r["epilogues"]) > 0: t += "　·　尾声 %d 段" % int(r["epilogues"])
		elif res == "abandon" and not ls.get("room1_cleared", false):
			t += "这一局不算出征"
		else:
			t += "没上场，不算出征"
		var l := UIKit.label(t, 20, Color("f5e6ca") if r.get("sortie", false) else UIKit.DIM)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		v.add_child(row)
	var asc: Dictionary = ls.get("asc", {})
	if not asc.is_empty():     # 长夜（32）：第一次熬过这一级的奖励、下一级开放、贴纸
		var al := UIKit.vbox(4)
		var head2 := "熬过了%s" % ("这一夜" if int(asc["level"]) == 0 else "长夜 %d" % int(asc["level"]))
		var ah := UIKit.hbox(8)
		ah.add_child(UIKit.icon("nightsky", 24, ASC_COL))
		ah.add_child(UIKit.label(head2, 20, ASC_COL))
		al.add_child(ah)
		if int(asc.get("unlocked", -1)) > 0:
			al.add_child(UIKit.label("开放了 %s：%s" % [Ascension.level_name(int(asc["unlocked"])), Ascension.level_def(int(asc["unlocked"])).get("text", "")], 17, Color("f5e6ca")))
		for t in asc.get("rewards", []): al.add_child(UIKit.label(str(t), 17, Color("f5e6ca")))
		if asc.get("best", []).size():
			al.add_child(UIKit.label("新贴纸：" + "、".join(asc["best"].map(func(k): return SortieCheck.name_of(k))), 16, UIKit.DIM))
		v.add_child(al)
	if ls.has("progress"):
		v.add_child(_progress_block(ls["progress"]))
		if ls["progress"].get("new", []).size(): TipLayer.tip("dream")
	if prof.any_pending():
		v.add_child(UIKit.label("头顶有 ! 的怪物想起了一件事：点它，或者直接点门", 16, UIKit.DIM))
	var ok := UIKit.button("好", true)
	ok.pressed.connect(func(): close_modal())
	_buttons(v, [ok])

## 渐进解锁（34）：梦里新出现的机制、开了门的房子、下一步还要几夜
func _progress_block(pg: Dictionary) -> Control:
	var al := UIKit.vbox(4)
	var nw: Array = pg.get("new", [])
	if nw.size():
		var ah := UIKit.hbox(8)
		ah.add_child(UIKit.icon("moon", 24, DREAM_COL))
		ah.add_child(UIKit.label("梦更深了", 20, DREAM_COL))
		al.add_child(ah)
		for id in nw:
			var m := Progression.mech(id)
			var row := UIKit.hbox(8)
			row.add_child(UIKit.icon(str(m.get("icon", "star")), 22, Color(str(m.get("color", "ffffff")))))
			var l := UIKit.label("%s：%s" % [Progression.mech_name(id), m.get("line", "")], 17, Color("f5e6ca"), true)
			l.custom_minimum_size = Vector2(760, 0)
			row.add_child(l)
			al.add_child(row)
		if pg.get("houses", []).size():
			al.add_child(UIKit.label("%s的门开了" % "、".join(pg["houses"]), 17, Color("f5e6ca")))
	if pg.get("secret", false):
		al.add_child(UIKit.label("梦里所有的东西都出现过了。听说有一扇门，本来不该被看见……", 16, UIKit.DIM))
	if not pg.get("next", {}).is_empty():
		al.add_child(UIKit.label(_next_text(pg["next"], prof.nights), 15, UIKit.DIM))
	return al

## "再 2 夜：梦里会出现 草"
func _next_text(nx: Dictionary, nights: int) -> String:
	var left := maxi(1, int(nx.get("after", 0)) - nights)
	return "再守 %d 夜，梦里会出现：%s" % [left, "、".join(nx.get("mechs", []).map(func(id): return Progression.mech_name(id)))]

# ---------------------------------------------------------------- 入住碎片
func open_intro(kind: String) -> void:
	var v := _open_modal()
	var lo: Dictionary = Profile.lore(kind).get("intro", {})
	_lore_page(v, kind, "%s 住进来了" % SortieCheck.name_of(kind), lo)
	prof.member(kind)["lore"]["intro_read"] = true
	monster_changed.emit(kind)
	var ok := UIKit.button("嗯", true)
	ok.pressed.connect(func(): close_modal())
	_buttons(v, [ok])

func _lore_page(v: Container, kind: String, head: String, seg: Dictionary) -> void:
	var row := UIKit.hbox(26)
	row.add_child(UIKit.portrait(kind, 260))
	var tv := UIKit.vbox(12)
	tv.custom_minimum_size = Vector2(560, 0)
	tv.add_child(UIKit.label(head, 28, Color("faedda")))
	tv.add_child(UIKit.label(str(seg.get("title", "")), 20, Color(1, 0.85, 0.6)))
	tv.add_child(UIKit.label(str(seg.get("text", "")), 20, UIKit.TEXT, true))
	row.add_child(tv)
	v.add_child(row)

# ---------------------------------------------------------------- 解锁仪式（第 1.6 节）
## then：领完以后做什么（比如继续出征流程）；空 = 关掉面板
func open_ceremony(kind: String, then: Callable) -> void:
	var m := prof.member(kind)
	var nm := SortieCheck.name_of(kind)
	if int(m["pending_unlocks"]) > 0 and not prof.candidates(kind).is_empty():
		var v := _open_modal()
		var ch := int(m["lore"]["chapters_played"]) + 1
		var chapters: Array = Profile.lore(kind).get("chapters", [])
		var seg: Dictionary = chapters[ch - 1] if ch - 1 < chapters.size() else {}
		_lore_page(v, kind, "%s想起了一件事" % nm, {"title": "第 %d 章 · %s" % [ch, seg.get("title", "")], "text": seg.get("text", "")})
		var cands := prof.candidates(kind)
		v.add_child(UIKit.label("选一个" if cands.size() > 1 else "只剩这一个了", 20, Color(1, 0.85, 0.6)))
		var row := UIKit.hbox(24, BoxContainer.ALIGNMENT_CENTER)
		for sid in cands:
			var cv := UIKit.vbox(8)
			cv.add_child(_big_card(kind, sid))
			var b := UIKit.button("收下" if cands.size() == 1 else "选这个", true, 18)
			var s_id: String = sid
			b.pressed.connect(func():
				prof.claim_unlock(kind, s_id)
				prof.save()
				monster_changed.emit(kind)
				_learned(kind, s_id, then))
			cv.add_child(b)
			row.add_child(cv)
		v.add_child(row)
		return
	if int(m["pending_epilogues"]) > 0:
		var v2 := _open_modal()
		var n := prof.claim_epilogue(kind)
		prof.save()
		monster_changed.emit(kind)
		var eps: Array = Profile.lore(kind).get("epilogues", [])
		var seg2: Dictionary = eps[n - 1] if n - 1 < eps.size() else {}
		_lore_page(v2, kind, "%s想起了一件事" % nm, {"title": "尾声 %d · %s" % [n, seg2.get("title", "")], "text": seg2.get("text", "")})
		var ok := UIKit.button("收下", true)
		ok.pressed.connect(func(): _after_ceremony(kind, then))
		_buttons(v2, [ok])
		return
	_after_ceremony(kind, then)

func _learned(kind: String, sid: String, then: Callable) -> void:
	var v := _open_modal()
	var s := Profile.skill_info(kind, sid)
	_title(v, "学会了 %s" % s.get("name", ""))
	var row := UIKit.hbox(0, BoxContainer.ALIGNMENT_CENTER)
	row.add_child(_big_card(kind, sid))
	v.add_child(row)
	v.add_child(UIKit.label("新技能不会自动进任何预设：出征时在第 ② 步换上它", 16, UIKit.DIM))
	var ok := UIKit.button("好", true)
	ok.pressed.connect(func(): _after_ceremony(kind, then))
	_buttons(v, [ok])

## 还有待领的（追赶一次解锁 2 个）就再来一轮
func _after_ceremony(kind: String, then: Callable) -> void:
	if prof.pending(kind) > 0:
		open_ceremony(kind, then)
	elif then.is_valid():
		then.call()
	else:
		close_modal()

func _big_card(kind: String, sid: String) -> Control:
	var s := Profile.skill_info(kind, sid)
	var col := UIKit.skill_color(kind, s)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.skill_style(s, Color(0.07, 0.07, 0.1, 0.95), col))
	p.custom_minimum_size = Vector2(320, 150)
	var v := UIKit.vbox(6)
	p.add_child(v)
	var h := UIKit.hbox(10)
	h.add_child(UIKit.icon(UIKit.skill_icon(s), 44, col))
	var hv := UIKit.vbox(2)
	hv.add_child(UIKit.label(str(s.get("name", "")), 24, Color("f5e6ca")))
	hv.add_child(UIKit.label("%s · %s" % [s.get("kind", ""), UIKit.cost_text(s)], 15, UIKit.DIM))
	h.add_child(hv)
	v.add_child(h)
	var eff := UIKit.label(str(s.get("effect", "")), 15, UIKit.TEXT, true)
	eff.custom_minimum_size = Vector2(290, 0)
	v.add_child(eff)
	var rs := SortieCheck.reactions_of(kind, s)
	if not rs.is_empty(): v.add_child(UIKit.label("会引发：" + "、".join(rs), 14, col.lerp(Color.WHITE, 0.3)))
	return p

# ---------------------------------------------------------------- 出征流程（第 2 节）
func open_sortie() -> void:
	for k in prof.kinds():
		if prof.pending(k) > 0:
			open_ceremony(k, open_sortie)     # 有没领的解锁，先领
			return
	flow_mode = "sortie"
	var tmin := int(Profile.cfg("team_min", 4))
	if prof.kinds().size() <= tmin:
		flow_team = prof.kinds()           # 名册不超过 4 只：自动全选，跳过第 ① 步
		_step_loadout_or_review(0)
	else:
		flow_team = prof.last_team.filter(func(k): return prof.roster.has(k))
		_step_team()

## 需要配置的（已解锁 > 4 个）才进第 ② 步
func _editable(kinds: Array) -> Array:
	return kinds.filter(func(k): return prof.unlocked(k).size() > int(Profile.cfg("slots", 4)))

func _step_loadout_or_review(i: int) -> void:
	if _editable(flow_team).is_empty(): _step_review()
	else: _step_loadout(_editable(flow_team), i)

func _step_team() -> void:
	TipLayer.tip("sortie")
	var v := _open_modal()
	var tmin := int(Profile.cfg("team_min", 4))
	var tmax := mini(int(Profile.cfg("team_max", 5)), prof.kinds().size())
	_title(v, "带谁去", "%d/%d" % [flow_team.size(), tmax])
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	v.add_child(grid)
	for k in prof.kinds():
		var on := flow_team.has(k)
		var b := Button.new()
		b.custom_minimum_size = Vector2(230, 300)
		var col: Color = UnitView.ELEM_COL.get(k, Color.WHITE)
		b.add_theme_stylebox_override("normal", UIKit.box(Color(0.08, 0.07, 0.1, 0.95) if on else Color(0.05, 0.05, 0.06, 0.8), UIKit.BRASS if on else Color("475367"), 10, 2 if on else 1))
		b.add_theme_stylebox_override("hover", UIKit.box(Color(0.12, 0.1, 0.14, 0.95), col, 10, 2))
		b.modulate = Color.WHITE if on else Color(0.62, 0.65, 0.74)
		var cv := UIKit.vbox(6, BoxContainer.ALIGNMENT_CENTER)
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cv)
		cv.add_child(UIKit.portrait(k, 170))
		var nl := UIKit.label(SortieCheck.name_of(k), 20, Color("f5e6ca"))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(nl)
		var d: Dictionary = Data.unit_def(k)
		var st := UIKit.label("♥ %d　移动 %d　技能 %d/%d" % [int(d.get("hp", 3)), int(d.get("move", 3)), prof.unlocked(k).size(), Profile.slot_ids(k).size()], 14, UIKit.DIM)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(st)
		var ic := UIKit.hbox(4, BoxContainer.ALIGNMENT_CENTER)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for sid in prof.loadout(k):
			var s := Profile.skill_info(k, sid)
			ic.add_child(UIKit.icon(UIKit.skill_icon(s), 22, UIKit.skill_color(k, s)))
		cv.add_child(ic)
		var kk: String = k
		b.pressed.connect(func():
			Audio.sfx("ui_click", -4.0)
			if flow_team.has(kk): flow_team.erase(kk)
			elif flow_team.size() < tmax: flow_team.append(kk)
			_step_team())
		grid.add_child(b)
	var back := UIKit.button("返回")
	back.pressed.connect(func(): close_modal())
	var nxt := UIKit.button("下一步", true)
	nxt.disabled = flow_team.size() < mini(tmin, prof.kinds().size())
	nxt.pressed.connect(func(): _step_loadout_or_review(0))
	var hb := _buttons(v, [back, nxt])
	if nxt.disabled: hb.add_child(UIKit.label("至少带 %d 只" % tmin, 16, Color(1, 0.7, 0.5)))

# ---------------------------------------------------------------- 第 ② 步 / 画本：配技能
func open_archive(kind: String) -> void:
	flow_mode = "archive"
	var ks := prof.kinds()
	_step_loadout(ks, maxi(0, ks.find(kind)))

func _step_loadout(kinds: Array, idx: int) -> void:
	edit_idx = clampi(idx, 0, kinds.size() - 1)
	var kind: String = kinds[edit_idx]
	var v := _open_modal()
	v.custom_minimum_size = Vector2(W, 0)
	_title(v, "挑 4 个" if flow_mode == "sortie" else "画本", "" if flow_mode == "sortie" else "不出征时也能改预设")
	# 队伍头像栏
	var tabs := UIKit.hbox(10, BoxContainer.ALIGNMENT_CENTER)
	for i in kinds.size():
		var k: String = kinds[i]
		var n: int = prof.preset(k)["skills"].size()
		var tb := Button.new()
		tb.custom_minimum_size = Vector2(190, 56)
		tb.add_theme_stylebox_override("normal", UIKit.box(Color(0.08, 0.07, 0.1, 0.95), UIKit.BRASS if i == edit_idx else Color("475367"), 8, 2 if i == edit_idx else 1))
		tb.add_theme_stylebox_override("hover", UIKit.box(Color(0.12, 0.1, 0.14, 0.95), UIKit.BRASS, 8, 2))
		var th := UIKit.hbox(8)
		th.mouse_filter = Control.MOUSE_FILTER_IGNORE
		th.position = Vector2(6, 4)
		th.add_child(UIKit.portrait(k, 46))
		th.add_child(UIKit.label("%s %d/4%s" % [SortieCheck.name_of(k), n, "  !" if prof.pending(k) > 0 else ""], 16, Color("f5e6ca") if n == 4 else Color(1, 0.7, 0.5)))
		tb.add_child(th)
		var ii := i
		tb.pressed.connect(func(): sel_slot = -1; _step_loadout(kinds, ii))
		tabs.add_child(tb)
	v.add_child(tabs)
	var main := UIKit.hbox(22)
	v.add_child(main)
	# 左：立绘、血量 / 移动、预设
	var left := UIKit.vbox(10)
	left.custom_minimum_size = Vector2(250, 0)
	left.add_child(UIKit.portrait(kind, 240))
	left.add_child(UIKit.label(SortieCheck.name_of(kind), 26, Color("f5e6ca")))
	var d: Dictionary = Data.unit_def(kind)
	left.add_child(UIKit.label("♥ %d　移动 %d" % [int(d.get("hp", 3)), int(d.get("move", 3))], 17, UIKit.DIM))
	left.add_child(UIKit.label("技能 %d/%d" % [prof.unlocked(kind).size(), Profile.slot_ids(kind).size()], 17, UIKit.DIM))
	left.add_child(UIKit.label("预设", 15, UIKit.DIM))
	var pr := UIKit.hbox(6)
	var m := prof.member(kind)
	for i in m["presets"].size():
		var pb := UIKit.button(str(i + 1))
		pb.custom_minimum_size = Vector2(56, 42)
		if i == int(m["active_preset"]):
			pb.add_theme_stylebox_override("normal", UIKit.box(Color("3a2a1c"), UIKit.BRASS, 6, 2))
		var pi: int = i
		pb.pressed.connect(func(): prof.set_active_preset(kind, pi); sel_slot = -1; _step_loadout(kinds, edit_idx))
		pr.add_child(pb)
	left.add_child(pr)
	main.add_child(left)
	# 右：已装备、技能池、详情
	var right := UIKit.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(right)
	right.add_child(UIKit.label("已装备（先点一个槽，再点下面的技能，就换掉这个槽；右键卸下）", 15, UIKit.DIM))
	var slots := UIKit.hbox(12)
	var cur: Array = prof.preset(kind)["skills"]
	for i in 4:
		var sid: String = cur[i] if i < cur.size() else ""
		slots.add_child(_slot_card(kinds, kind, i, sid))
	right.add_child(slots)
	for sid in cur:
		var att: Array = Profile.attached_of(kind, sid).map(func(a): return Profile.skill_info(kind, a).get("name", ""))
		if not att.is_empty():
			right.add_child(UIKit.label("附属：%s（跟着%s，不占槽）" % ["、".join(att), Profile.skill_info(kind, sid).get("name", "")], 14, UIKit.DIM))
	var fl := UIKit.hbox(6)
	for f in ["", "普攻", "主动", "被动"]:
		var fb := UIKit.button("全部" if f == "" else f)
		fb.custom_minimum_size = Vector2(76, 36)
		if f == filter: fb.add_theme_stylebox_override("normal", UIKit.box(Color("3a2a1c"), UIKit.BRASS, 6, 2))
		var ff: String = f
		fb.pressed.connect(func(): filter = ff; _step_loadout(kinds, edit_idx))
		fl.add_child(fb)
	fl.add_child(UIKit.label("　技能池：彩色 = 已解锁，暗色 = 未解锁", 14, UIKit.DIM))
	right.add_child(fl)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for e in Profile.pool(kind):
		var s := Profile.skill_info(kind, e["id"])
		if filter != "" and s.get("kind") != filter: continue
		grid.add_child(_pool_card(kinds, kind, e["id"]))
	right.add_child(grid)
	var detail := PanelContainer.new()
	detail.name = "Detail"
	detail.add_theme_stylebox_override("panel", UIKit.box(Color(0.03, 0.045, 0.07, 0.9), Color(1, 1, 1, 0.08), 6))
	detail.custom_minimum_size = Vector2(0, 150)
	right.add_child(detail)
	_fill_detail(detail, kind, hovered if Profile.entry(kind, hovered).size() > 0 else "")
	# 底部
	var missing := 0
	for k in kinds:
		missing += maxi(0, 4 - prof.preset(k)["skills"].size())
	var back := UIKit.button("上一步" if flow_mode == "sortie" else "关上画本")
	var nxt := UIKit.button("下一步" if flow_mode == "sortie" else "好了", true)
	nxt.disabled = flow_mode == "sortie" and missing > 0
	if flow_mode == "sortie":
		back.pressed.connect(func():
			if prof.kinds().size() <= int(Profile.cfg("team_min", 4)): close_modal()
			else: _step_team())
		nxt.pressed.connect(_step_review)
	else:
		back.pressed.connect(func(): close_modal())
		nxt.pressed.connect(func(): close_modal())
	var hb := _buttons(v, [back, nxt])
	if missing > 0:
		hb.add_child(UIKit.label("还差 %d 个" % missing, 17, Color(1, 0.7, 0.5)))

func _slot_card(kinds: Array, kind: String, i: int, sid: String) -> Control:
	var s := Profile.skill_info(kind, sid) if sid != "" else {}
	var col := UIKit.skill_color(kind, s) if sid != "" else Color(0.4, 0.42, 0.5)
	var b := Button.new()
	b.custom_minimum_size = Vector2(250, 84)
	var bg := Color(0.16, 0.12, 0.08, 0.98) if i == sel_slot else Color(0.07, 0.07, 0.1, 0.95)
	var border := Color.WHITE if i == sel_slot else col
	b.add_theme_stylebox_override("normal", UIKit.skill_style(s, bg, border) if sid != "" else UIKit.box(bg, border * Color(1, 1, 1, 0.5), 8, 1))
	b.add_theme_stylebox_override("hover", UIKit.skill_style(s, Color(0.12, 0.1, 0.14, 0.98), Color.WHITE) if sid != "" else UIKit.box(Color(0.12, 0.1, 0.14, 0.98), Color.WHITE, 8, 1))
	b.add_theme_stylebox_override("pressed", b.get_theme_stylebox("hover"))
	var h := UIKit.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.position = Vector2(12, 10)
	if sid != "":
		h.add_child(UIKit.icon(UIKit.skill_icon(s), 42, col))
		var hv := UIKit.vbox(2)
		hv.add_child(UIKit.label(str(s.get("name", "")), 20, Color("f5e6ca")))
		hv.add_child(UIKit.label("%s · %s" % [s.get("kind", ""), UIKit.cost_text(s)], 14, UIKit.DIM))
		h.add_child(hv)
		b.tooltip_text = UIKit.skill_tip(kind, s)
	else:
		h.add_child(UIKit.label("空", 20, UIKit.DIM))
	b.add_child(h)
	b.pressed.connect(func():
		sel_slot = -1 if sel_slot == i else i
		_step_loadout(kinds, edit_idx))
	b.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT and sid != "":
			var cur: Array = prof.preset(kind)["skills"].duplicate()
			cur.erase(sid)
			prof.set_loadout(kind, cur)
			sel_slot = -1
			Audio.sfx("ui_cancel", -4.0)
			_step_loadout(kinds, edit_idx))
	b.mouse_entered.connect(func(): _hover_skill(kind, sid))
	return b

func _pool_card(kinds: Array, kind: String, sid: String) -> Control:
	var e := Profile.entry(kind, sid)
	var s := Profile.skill_info(kind, sid)
	var have := prof.unlocked(kind).has(sid)
	var open := Profile.enabled(e)
	var equipped: bool = prof.preset(kind)["skills"].has(sid)
	var cand := not have and prof.candidates(kind).has(sid)
	var col := UIKit.skill_color(kind, s)
	var b := Button.new()
	b.custom_minimum_size = Vector2(196, 74)
	var bg := Color(0.07, 0.07, 0.1, 0.95) if have else Color(0.03, 0.03, 0.04, 0.9)
	var border := (UIKit.BRASS if equipped else col) if have else Color(0.3, 0.3, 0.35, 0.5)
	b.add_theme_stylebox_override("normal", UIKit.skill_style(s, bg, border))
	b.add_theme_stylebox_override("hover", UIKit.skill_style(s, Color(0.12, 0.1, 0.14, 0.98), Color.WHITE if have else Color(0.5, 0.5, 0.55)))
	b.add_theme_stylebox_override("pressed", b.get_theme_stylebox("hover"))
	var h := UIKit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.position = Vector2(10, 8)
	h.add_child(UIKit.icon(UIKit.skill_icon(s) if open else "eye", 34, col if have else Color(0.12, 0.12, 0.14)))
	var hv := UIKit.vbox(1)
	hv.add_child(UIKit.label(str(s.get("name", "")) if open else "……", 17, Color("f5e6ca") if have else Color(0.5, 0.5, 0.55)))
	var tag := "%s · %s" % [s.get("kind", ""), UIKit.cost_text(s)]
	if not open: tag = "还没想起来"
	elif equipped: tag += " · 已装备"
	elif cand: tag = "下次可选"
	elif not have: tag = "未解锁"
	hv.add_child(UIKit.label(tag, 13, Color(1, 0.8, 0.5) if cand else UIKit.DIM))
	h.add_child(hv)
	b.add_child(h)
	if have and prof.member(kind)["new_skills"].has(sid):
		var nb := UIKit.label("新", 14, Color(1, 0.85, 0.4))
		nb.position = Vector2(170, 4)
		b.add_child(nb)
	b.tooltip_text = UIKit.skill_tip(kind, s) if have else ("下一次解锁可以选它\n\n" + UIKit.skill_tip(kind, s) if cand else ("未解锁" if open else "还没想起来（制作中）"))
	b.mouse_entered.connect(func():
		if have and prof.member(kind)["new_skills"].has(sid): prof.mark_seen(kind, sid)
		_hover_skill(kind, sid))
	b.pressed.connect(func():
		if not have or equipped:
			Audio.sfx("ui_deny", -6.0)
			return
		var cur: Array = prof.preset(kind)["skills"].duplicate()
		var at := replace_index(kind, cur, sid, sel_slot)
		if at >= cur.size(): cur.append(sid)
		else: cur[at] = sid
		prof.set_loadout(kind, cur)
		sel_slot = -1
		hovered = sid
		_step_loadout(kinds, edit_idx))
	return b

## "要被换掉的那个"（第 2.3 节）：点中的槽 → 空槽 → 同类型里最右边的 → 最右边的槽。返回下标（= size 表示追加）
static func replace_index(kind: String, cur: Array, incoming: String, selected: int) -> int:
	if selected >= 0: return mini(selected, cur.size())
	if cur.size() < 4: return cur.size()
	var t: String = Profile.skill_info(kind, incoming).get("kind", "")
	for i in range(cur.size() - 1, -1, -1):
		if Profile.skill_info(kind, cur[i]).get("kind", "") == t: return i
	return cur.size() - 1

func _hover_skill(kind: String, sid: String) -> void:
	hovered = sid
	if modal == null: return
	var d := modal.find_child("Detail", true, false)
	if d: _fill_detail(d, kind, sid)

## 详情：左 = 要被换掉的那个，右 = 正在悬停的那个
func _fill_detail(d: Node, kind: String, sid: String) -> void:
	UIKit.clear(d)
	var h := UIKit.hbox(30)
	d.add_child(h)
	if sid == "":
		h.add_child(UIKit.label("把鼠标放在技能上看详情", 16, UIKit.DIM))
		return
	var cur: Array = prof.preset(kind)["skills"]
	var out_sid := ""
	if not cur.has(sid) and prof.unlocked(kind).has(sid):
		var at := replace_index(kind, cur, sid, sel_slot)
		if at < cur.size(): out_sid = cur[at]
	if not cur.has(sid) and prof.unlocked(kind).has(sid):
		h.add_child(_detail_col(kind, out_sid, "换下"))
		h.add_child(UIKit.label("→", 28, UIKit.BRASS))
	h.add_child(_detail_col(kind, sid, "换上" if out_sid != "" or (not cur.has(sid) and prof.unlocked(kind).has(sid)) else ""))

func _detail_col(kind: String, sid: String, caption_txt: String) -> Control:
	var v := UIKit.vbox(4)
	v.custom_minimum_size = Vector2(560, 0)
	if caption_txt != "": v.add_child(UIKit.label(caption_txt, 14, UIKit.DIM))
	if sid == "":
		v.add_child(UIKit.label("空", 18, UIKit.DIM))
		return v
	var s := Profile.skill_info(kind, sid)
	var open := Profile.enabled(Profile.entry(kind, sid))
	var col := UIKit.skill_color(kind, s)
	var hh := UIKit.hbox(8)
	hh.add_child(UIKit.icon(UIKit.skill_icon(s), 30, col))
	hh.add_child(UIKit.label("%s　%s · %s" % [s.get("name", "") if open else "……", s.get("kind", ""), UIKit.cost_text(s)], 19, Color("f5e6ca")))
	v.add_child(hh)
	if not open:
		v.add_child(UIKit.label("还没想起来（这个技能还在制作中）", 15, UIKit.DIM))
		return v
	var facts := []
	if str(s.get("type", "无")) != "无" and s.has("type"): facts.append("选点：" + str(s["type"]))
	var dmg := int(s.get("damage", 0))
	if dmg > 0: facts.append("伤害 %d" % dmg)
	var el := Data.elem_of(s.get("tag", ""))
	if el != "": facts.append("元素：" + el)
	var g := Data.tag(s.get("ground", ""))
	if g != "": facts.append("生成：" + g)
	if not facts.is_empty(): v.add_child(UIKit.label("　".join(facts), 15, UIKit.DIM))
	var eff := UIKit.label(str(s.get("effect", "")), 15, UIKit.TEXT, true)
	eff.custom_minimum_size = Vector2(540, 0)
	v.add_child(eff)
	var rs := SortieCheck.reactions_of(kind, s)
	if not rs.is_empty(): v.add_child(UIKit.label("会引发：" + "、".join(rs), 14, col.lerp(Color.WHITE, 0.3)))
	return v

# ---------------------------------------------------------------- 第 ③ 步：全队检查
func _step_review() -> void:
	var v := _open_modal()
	v.custom_minimum_size = Vector2(1100, 0)
	_title(v, "全队检查")
	var team := {}
	for k in flow_team: team[k] = prof.loadout(k)
	if _editable(flow_team).is_empty():
		v.add_child(UIKit.label("以后解锁了新技能，可以在这里换", 16, Color(1, 0.85, 0.6)))
	for k in flow_team:
		var row := Button.new()
		row.custom_minimum_size = Vector2(0, 66)
		row.add_theme_stylebox_override("normal", UIKit.box(Color(0.06, 0.07, 0.1, 0.9), Color(1, 1, 1, 0.06), 6))
		row.add_theme_stylebox_override("hover", UIKit.box(Color(0.1, 0.1, 0.14, 0.95), UIKit.BRASS, 6))
		var rh := UIKit.hbox(14)
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.position = Vector2(10, 5)
		rh.add_child(UIKit.portrait(k, 56))
		var nl := UIKit.label(SortieCheck.name_of(k), 20, Color("f5e6ca"))
		nl.custom_minimum_size = Vector2(130, 0)
		rh.add_child(nl)
		for sid in team[k]:
			var s := Profile.skill_info(k, sid)
			var ch := UIKit.hbox(4)
			ch.custom_minimum_size = Vector2(170, 0)
			ch.add_child(UIKit.icon(UIKit.skill_icon(s), 30, UIKit.skill_color(k, s)))
			ch.add_child(UIKit.label("%s %s" % [s.get("name", ""), UIKit.cost_text(s)], 15))
			rh.add_child(ch)
		row.add_child(rh)
		var ed := _editable(flow_team)
		var at := ed.find(k)
		if at >= 0: row.pressed.connect(func(): _step_loadout(ed, at))
		else: row.disabled = true
		v.add_child(row)
	var hc := SortieCheck.heart_curve(team)
	var hl := UIKit.hbox(10)
	hl.add_child(UIKit.icon("heart", 22, Color(1, 0.45, 0.55)))
	hl.add_child(UIKit.label("心力曲线　免费 %d · 1♥ %d · 2♥ %d · 3♥ %d" % [hc["free"], hc[1], hc[2], hc[3]], 18))
	hl.add_child(UIKit.label("（每轮 +%d，上限 %d）" % [Rules.param("heart_per_turn"), Rules.param("heart_cap")], 15, UIKit.DIM))
	v.add_child(hl)
	v.add_child(UIKit.label("反应覆盖　● 队伍自己就能做出　◐ 另一边要靠地图　○ 做不到", 15, UIKit.DIM))
	var cov := HFlowContainer.new()
	cov.add_theme_constant_override("h_separation", 8)
	cov.add_theme_constant_override("v_separation", 6)
	for r in SortieCheck.coverage(team):
		var mark: String = ["○", "◐", "●"][r["mark"]]
		var c: Color = UIKit.ELEM_COL.get(r["el"], UIKit.TEXT)
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UIKit.box(Color(0.05, 0.06, 0.09, 0.9), c * Color(1, 1, 1, [0.2, 0.5, 1.0][r["mark"]]), 12))
		chip.add_child(UIKit.label("%s %s" % [mark, r["name"]], 16, c if r["mark"] > 0 else Color(0.45, 0.45, 0.5)))
		cov.add_child(chip)
	v.add_child(cov)
	for w in SortieCheck.warnings(team, prof):
		var wl := UIKit.hbox(8)
		wl.add_child(UIKit.label("!", 18, Color(1, 0.75, 0.3)))
		wl.add_child(UIKit.label(w, 16, Color(1, 0.85, 0.6)))
		v.add_child(wl)
	if not prof.mechs_complete() and not Progression.force_all:     # 渐进解锁（34）：梦还浅，下一步是什么
		var nx := Progression.next_step(prof.nights, prof.open_mechs())
		var dl := UIKit.hbox(8)
		dl.add_child(UIKit.icon("moon", 18, DREAM_COL))
		var opened: Array = prof.open_mechs().map(func(id): return Progression.mech_name(id))
		var txt := "梦里现在有：%s%s" % ["、".join(Progression.DB.get("base", [])), ("，还有" + "、".join(opened)) if opened.size() else ""]
		if not nx.is_empty(): txt += "　·　" + _next_text(nx, prof.nights)
		dl.add_child(UIKit.label(txt, 15, UIKit.DIM))
		v.add_child(dl)
	if prof.asc_unlocked() >= 1:
		v.add_child(_asc_picker())
		TipLayer.tip("ascension")
	var back := UIKit.button("上一步")
	back.pressed.connect(func():
		if not _editable(flow_team).is_empty(): _step_loadout(_editable(flow_team), 0)
		elif prof.kinds().size() > int(Profile.cfg("team_min", 4)): _step_team()
		else: close_modal())
	var go := UIKit.button("出发", true)
	go.pressed.connect(func():
		var lo := {}
		for k in flow_team: lo[k] = prof.loadout(k)
		close_modal(false)
		depart.emit(flow_team.duplicate(), lo))
	_buttons(v, [back, go])

## 长夜选择（32 §3）：通关过一次以后出现在全队检查的底部；‹ › 换等级，悬停看累计的全部效果
func _asc_picker() -> Control:
	var p := UIKit.panel(0.9, ASC_COL * Color(1, 1, 1, 0.6))
	var h := UIKit.hbox(12)
	p.add_child(h)
	h.add_child(UIKit.icon("nightsky", 30, ASC_COL))
	var lv := clampi(prof.asc_pick, 0, prof.asc_unlocked())
	var dn := UIKit.button("‹", false, 22)
	dn.name = "asc_down"
	dn.disabled = lv <= 0
	dn.custom_minimum_size = Vector2(44, 40)
	h.add_child(dn)
	var col := UIKit.vbox(2)
	col.custom_minimum_size = Vector2(760, 0)
	col.add_child(UIKit.label(Ascension.level_name(lv) if lv > 0 else "普通的夜", 21, ASC_COL if lv > 0 else Color("f5e6ca")))
	var txt := "和第一次一样" if lv == 0 else "%s　（共 %d 条，悬停看全部）" % [Ascension.level_def(lv).get("text", ""), lv]
	var tl := UIKit.label(txt, 15, UIKit.DIM, true)
	col.add_child(tl)
	h.add_child(col)
	var up := UIKit.button("›", false, 22)
	up.name = "asc_up"
	up.disabled = lv >= prof.asc_unlocked()
	up.custom_minimum_size = Vector2(44, 40)
	h.add_child(up)
	var top := prof.asc_top
	h.add_child(UIKit.label("最高：%s" % ("普通" if top <= 0 else "长夜 %d" % top), 14, UIKit.DIM))
	p.tooltip_text = "长夜：通关以后更难的夜。等级累计生效，用长夜 N 通关开放 N+1。\n" + "\n".join(Ascension.lines(lv)) if lv > 0 else "长夜：通关以后更难的夜。用这一级通关开放下一级。"
	dn.pressed.connect(func():
		prof.asc_pick = maxi(0, lv - 1)
		_step_review())
	up.pressed.connect(func():
		prof.asc_pick = mini(prof.asc_unlocked(), lv + 1)
		_step_review())
	return p

# ---------------------------------------------------------------- 日记
func open_diary(kind := "") -> void:
	var ks := prof.kinds()
	if kind == "" or not ks.has(kind): kind = ks[0]
	var v := _open_modal()
	v.custom_minimum_size = Vector2(1100, 0)
	_title(v, "日记")
	var tabs := UIKit.hbox(10, BoxContainer.ALIGNMENT_CENTER)
	for k in ks:
		var tb := UIKit.button(SortieCheck.name_of(k) + ("  •" if not prof.member(k)["lore"]["unread"].is_empty() else ""))
		if k == kind: tb.add_theme_stylebox_override("normal", UIKit.box(Color("3a2a1c"), UIKit.BRASS, 6, 2))
		var kk: String = k
		tb.pressed.connect(func(): open_diary(kk))
		tabs.add_child(tb)
	v.add_child(tabs)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(1060, 520)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var lv := UIKit.vbox(14)
	lv.custom_minimum_size = Vector2(1030, 0)
	sc.add_child(lv)
	v.add_child(sc)
	var lo := Profile.lore(kind)
	var lm: Dictionary = prof.member(kind)["lore"]
	var segs := []
	if lm["intro_read"]: segs.append(["入住", lo.get("intro", {})])
	var chs: Array = lo.get("chapters", [])
	for i in mini(int(lm["chapters_played"]), chs.size()): segs.append(["第 %d 章" % (i + 1), chs[i]])
	var eps: Array = lo.get("epilogues", [])
	for i in mini(int(lm["epilogues_played"]), eps.size()): segs.append(["尾声 %d" % (i + 1), eps[i]])
	if segs.is_empty():
		lv.add_child(UIKit.label("还是空白的一页。", 18, UIKit.DIM))
	for sg in segs:
		lv.add_child(UIKit.label("%s · %s" % [sg[0], sg[1].get("title", "")], 19, Color(1, 0.85, 0.6)))
		var t := UIKit.label(str(sg[1].get("text", "")), 18, UIKit.TEXT, true)
		t.custom_minimum_size = Vector2(1000, 0)
		lv.add_child(t)
	var left := 6 - int(lm["chapters_played"])
	if left > 0: lv.add_child(UIKit.label("（还有 %d 章没想起来：每解锁一个技能，想起一章）" % left, 15, UIKit.DIM))
	lm["unread"] = []
	var ok := UIKit.button("合上", true)
	ok.pressed.connect(func(): close_modal())
	_buttons(v, [ok])
