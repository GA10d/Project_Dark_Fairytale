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
var just_set := -1            # 刚换上技能的槽（重建页面后播盖章动画）

func _ready() -> void:
	layer = 6
	prof = Meta.profile
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIKit.theme()
	add_child(root)
	var top := UIKit.paper_panel("brass", "tab", 12)
	top.position = Vector2(30, 24)
	UIKit.tilt(top, -1.5)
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
	hover_tag.add_theme_stylebox_override("panel", UIKit.paper("brass", "tab", 10))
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
	card = UIKit.paper_panel("brass", "card", 26)
	card.custom_minimum_size = Vector2(350, 0)
	card.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	card.position = Vector2(-390, -210)
	root.add_child(card)
	UIKit.tilt(card, 1.2)
	UIKit.deal([card], 0.0, 0.32)
	var v := UIKit.vbox(10)
	card.add_child(v)
	var head := UIKit.hbox(12)
	head.add_child(_glow_portrait(kind, 96))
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
		var b := UIKit.paper_button("%s想起了一件事" % SortieCheck.name_of(kind), "ember", 18, "star")
		b.pressed.connect(func(): open_ceremony(kind, Callable()))
		v.add_child(b)
	if not m["lore"]["intro_read"]:
		var b2 := UIKit.paper_button("它是怎么来的", "plum", 18, "moon")
		b2.pressed.connect(func(): open_intro(kind))
		v.add_child(b2)
	var row := UIKit.hbox(8)
	var bp := UIKit.paper_button("配置技能", "brass", 17)
	bp.pressed.connect(func(): open_archive(kind))
	row.add_child(bp)
	var bd := UIKit.paper_button("日记", "brass", 17)
	bd.pressed.connect(func(): open_diary(kind))
	row.add_child(bd)
	v.add_child(row)

func close_card() -> void:
	if card: card.queue_free()
	card = null

# ---------------------------------------------------------------- 全屏面板
## framed = false：不要外框（阵容、结算这种"一排卡"的页面，卡片自己就是框）
func _open_modal(alpha := 0.78, framed := true) -> VBoxContainer:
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
	UIKit.motes(modal, 22)
	var v := UIKit.vbox(14)
	if framed:     # 一张纸，叠在夜色上（策划案 37）
		var p := UIKit.paper_panel("brass", "card", 34)
		center.add_child(p)
		p.add_child(v)
	else:
		center.add_child(v)
	return v

func close_modal(emit := true) -> void:
	if modal:
		modal.queue_free()
		modal = null
		prof.save()
		if emit: modal_closed.emit()

## 页标题：缎带；sub 是缎带下面一句小字（比如"3/5"）
func _title(v: Container, txt: String, sub := "", tone := "night") -> void:
	v.add_child(UIKit.heading(txt, sub, tone, 30))

## 立绘背后一团光，轻轻上下浮（怪物卡、仪式、入住）
func _glow_portrait(kind: String, size: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = UnitView.ELEM_COL.get(kind, UIKit.BRASS)
	var g := UIKit._layer(UIKit.ui_tex("glow"), Color(col.r, col.g, col.b, 0.45))
	g.offset_left = -size * 0.25; g.offset_top = -size * 0.25; g.offset_right = size * 0.25; g.offset_bottom = size * 0.25
	c.add_child(g)
	var pt := UIKit.portrait(kind, size)
	pt.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(pt)
	UIKit.bob(pt, 3.0, 2.8)
	return c

## 次要按钮：纸标签；on = 选中（页签、筛选、预设）
func _tab_btn(txt: String, on := false, size := 17) -> Button:
	return UIKit.paper_button(txt, "brass" if on else "ash", size)

func _buttons(v: Container, items: Array) -> HBoxContainer:
	var h := UIKit.hbox(16, BoxContainer.ALIGNMENT_CENTER)
	for it in items: h.add_child(it)
	v.add_child(h)
	return h

# ---------------------------------------------------------------- 回家结算（破晓）
func show_settlement(ls: Dictionary) -> void:
	var v := _open_modal(0.72, false)
	v.add_theme_constant_override("separation", 18)
	var res: String = ls.get("result", "")
	var head: String = {"clear": "天亮了", "be": "梦碎了", "abandon": "提前回家"}.get(res, "回家了")
	var sub: String = {"clear": "这一夜守住了", "be": "大家先回家，明晚再来", "abandon": "门在身后关上了"}.get(res, "")
	var col: Color = {"clear": Color("ffd98a"), "be": Color(0.78, 0.74, 0.95), "abandon": Color(0.75, 0.78, 0.85)}.get(res, Color("faedda"))
	var banner := UIKit.vbox(6, BoxContainer.ALIGNMENT_CENTER)
	var ic := CenterContainer.new()
	ic.add_child(UIKit.orb("sun" if res == "clear" else ("moon" if res == "be" else "door"), col, 86))
	banner.add_child(ic)
	banner.add_child(UIKit.ribbon(head, {"clear": "dawn", "be": "moon"}.get(res, "night"), 40))
	var sl := UIKit.label(sub, 18, UIKit.DIM)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(sl)
	banner.add_child(UIKit.divider(420, col))
	v.add_child(banner)
	var void_run: bool = res == "abandon" and not ls.get("room1_cleared", false)
	var row := UIKit.hbox(16, BoxContainer.ALIGNMENT_CENTER)
	var cards := []
	var mem: Dictionary = ls.get("members", {})
	for k in mem:
		var c := _settle_card(k, mem[k], void_run)
		row.add_child(c)
		cards.append(c)
	v.add_child(row)
	if void_run:
		var nl := UIKit.label("没打完第一个房间就回来了：这一局不算出征", 16, Color(1, 0.75, 0.55))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(nl)
	var asc: Dictionary = ls.get("asc", {})
	if not asc.is_empty():     # 长夜（32）：第一次熬过这一级的奖励、下一级开放、贴纸
		var ac := CenterContainer.new()
		ac.add_child(_asc_settle(asc))
		v.add_child(ac)
		cards.append(ac)
	var pg: Dictionary = ls.get("progress", {})
	var reveal: bool = pg.get("new", []).size() > 0 or pg.get("secret", false)
	if prof.any_pending():
		var hl := UIKit.label("头顶有 ! 的怪物想起了一件事：点它，或者直接点门", 15, UIKit.DIM)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(hl)
	var ok := UIKit.button("继续" if reveal else "好", true, 22)
	ok.custom_minimum_size = Vector2(200, 56)
	ok.pressed.connect(func():
		if reveal: _dream_reveal(pg)     # 渐进解锁（34）：梦里新出现的东西单独一页
		else: close_modal())
	_buttons(v, [ok])
	UIKit.deal(cards, 0.12, 0.45)

## 结算里的一只怪物：出征 +1、可解锁几个、尾声；没上场 / 不算的灰掉
func _settle_card(k: String, r: Dictionary, void_run: bool) -> Control:
	var on: bool = r.get("sortie", false)
	var accent: Color = UnitView.ELEM_COL.get(k, UIKit.BRASS)
	var p := UIKit.paper_panel("brass" if on else "ash", "card", 20)
	p.custom_minimum_size = Vector2(196, 0)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	UIKit.lift(p, [-1.5, 1.2, -0.6, 1.6, -1.0][absi(hash(k)) % 5])
	p.modulate = Color.WHITE if on else Color(0.6, 0.62, 0.7)
	var cv := UIKit.vbox(8, BoxContainer.ALIGNMENT_CENTER)
	p.add_child(cv)
	var pc := CenterContainer.new()
	pc.add_child(_glow_portrait(k, 150) if int(r.get("unlocks", 0)) > 0 else UIKit.portrait(k, 150))
	cv.add_child(pc)
	var nl := UIKit.label(SortieCheck.name_of(k), 20, Color("f5e6ca"))
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(nl)
	var tags := UIKit.vbox(6, BoxContainer.ALIGNMENT_CENTER)
	if on:
		var t1 := CenterContainer.new()
		t1.add_child(UIKit.pill("出征 +1", UIKit.BRASS, "door", 14))
		tags.add_child(t1)
		if int(r.get("unlocks", 0)) > 0:
			var t2 := CenterContainer.new()
			t2.add_child(UIKit.pill("想起了 %d 个技能" % int(r["unlocks"]), accent, "star", 14, true))
			tags.add_child(t2)
		if int(r.get("epilogues", 0)) > 0:
			var t3 := CenterContainer.new()
			t3.add_child(UIKit.pill("尾声 %d 段" % int(r["epilogues"]), accent, "moon", 14, true))
			tags.add_child(t3)
	else:
		var t4 := CenterContainer.new()
		t4.add_child(UIKit.pill("不算出征" if void_run else "没上场", Color(0.55, 0.57, 0.65), "", 14))
		tags.add_child(t4)
	cv.add_child(tags)
	return p

## 长夜（32）的结算：一张月光色的小卡
func _asc_settle(asc: Dictionary) -> Control:
	var p := UIKit.paper_panel("moon", "paper", 22)
	p.custom_minimum_size = Vector2(620, 0)
	UIKit.tilt(p, 0.8)
	var al := UIKit.vbox(4)
	p.add_child(al)
	var ah := UIKit.hbox(8)
	ah.add_child(UIKit.icon("nightsky", 26, ASC_COL))
	ah.add_child(UIKit.label("熬过了%s" % ("这一夜" if int(asc["level"]) == 0 else "长夜 %d" % int(asc["level"])), 21, ASC_COL))
	al.add_child(ah)
	if int(asc.get("unlocked", -1)) > 0:
		al.add_child(UIKit.label("开放了 %s：%s" % [Ascension.level_name(int(asc["unlocked"])), Ascension.level_def(int(asc["unlocked"])).get("text", "")], 16, Color("f5e6ca")))
	for t in asc.get("rewards", []): al.add_child(UIKit.label(str(t), 16, Color("f5e6ca")))
	if asc.get("best", []).size():
		al.add_child(UIKit.label("新贴纸：" + "、".join(asc["best"].map(func(k): return SortieCheck.name_of(k))), 15, UIKit.DIM))
	return p

## 渐进解锁（34）：梦里新出现的机制，一样一个发光的圆 + 名字 + 一句话；开了门的房子；下一样还要几夜
func _dream_reveal(pg: Dictionary) -> void:
	var v := _open_modal(0.88, false)
	v.add_theme_constant_override("separation", 16)
	v.add_child(UIKit.heading("梦更深了", "", "moon", 32))
	var row := UIKit.hbox(60, BoxContainer.ALIGNMENT_CENTER)
	var shown := []
	for id in pg.get("new", []):
		var m := Progression.mech(id)
		var mc := Color(str(m.get("color", "ffffff")))
		var cv := UIKit.vbox(14, BoxContainer.ALIGNMENT_CENTER)
		var oc := CenterContainer.new()
		oc.add_child(UIKit.orb(str(m.get("icon", "star")), mc, 150 if pg["new"].size() == 1 else 120))
		cv.add_child(oc)
		var nl := UIKit.label(Progression.mech_name(id), 40, mc.lerp(Color.WHITE, 0.2))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(nl)
		var ll := UIKit.label(str(m.get("line", "")), 18, UIKit.TEXT, true)
		ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ll.custom_minimum_size = Vector2(640 if pg["new"].size() == 1 else 440, 0)
		cv.add_child(ll)
		row.add_child(cv)
		shown.append(cv)
	if shown.size(): v.add_child(row)
	if pg.get("houses", []).size():
		var dv := UIKit.vbox(8, BoxContainer.ALIGNMENT_CENTER)
		var dl := UIKit.label("这些房子的门开了", 15, UIKit.DIM)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dv.add_child(dl)
		var dh := UIKit.hbox(10, BoxContainer.ALIGNMENT_CENTER)
		for hn in pg["houses"]: dh.add_child(UIKit.pill(str(hn), UIKit.BRASS, "door", 16))
		dv.add_child(dh)
		v.add_child(dv)
		shown.append(dv)
	if pg.get("secret", false):
		var sl := UIKit.label("梦里所有的东西都出现过了。听说有一扇门，本来不该被看见……", 16, UIKit.DIM)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sl)
		shown.append(sl)
	if not pg.get("next", {}).is_empty():
		var nx := UIKit.label(_next_text(pg["next"], prof.nights), 14, UIKit.DIM)
		nx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(nx)
	var ok := UIKit.button("好", true, 22)
	ok.custom_minimum_size = Vector2(200, 56)
	ok.pressed.connect(func(): close_modal())
	_buttons(v, [ok])
	if pg.get("new", []).size(): TipLayer.tip("dream")
	UIKit.fade_in(shown, 0.25, 0.5)

## "再 2 夜：梦里会出现 草"
func _next_text(nx: Dictionary, nights: int) -> String:
	var left := maxi(1, int(nx.get("after", 0)) - nights)
	return "再守 %d 夜，梦里会出现：%s" % [left, "、".join(nx.get("mechs", []).map(func(id): return Progression.mech_name(id)))]

# ---------------------------------------------------------------- 入住碎片
func open_intro(kind: String) -> void:
	var v := _open_modal(0.8, false)
	var lo: Dictionary = Profile.lore(kind).get("intro", {})
	_lore_page(v, kind, "%s 住进来了" % SortieCheck.name_of(kind), lo)
	prof.member(kind)["lore"]["intro_read"] = true
	monster_changed.emit(kind)
	var ok := UIKit.button("嗯", true)
	ok.pressed.connect(func(): close_modal())
	_buttons(v, [ok])

## 故事的一页：左边发光的立绘，右边一张歪着贴上去的信纸（策划案 37）
func _lore_page(v: Container, kind: String, head: String, seg: Dictionary) -> void:
	_title(v, head, "", "moon")
	var row := UIKit.hbox(34, BoxContainer.ALIGNMENT_CENTER)
	row.add_child(_glow_portrait(kind, 250))
	var page := UIKit.paper_panel("plum", "paper", 30)
	page.custom_minimum_size = Vector2(580, 0)
	var tv := UIKit.vbox(12)
	page.add_child(tv)
	var th := UIKit.hbox(10)
	th.add_child(UIKit.medal("moon", UIKit.TONE["plum"], 40))
	th.add_child(UIKit.label(str(seg.get("title", "")), 22, Color(1, 0.86, 0.62)))
	tv.add_child(th)
	tv.add_child(UIKit.divider(520, UIKit.TONE["plum"]))
	tv.add_child(UIKit.label(str(seg.get("text", "")), 20, UIKit.TEXT, true))
	row.add_child(page)
	UIKit.tilt(page, -1.0)
	v.add_child(row)
	UIKit.deal([page], 0.0, 0.5)

# ---------------------------------------------------------------- 解锁仪式（第 1.6 节）
## then：领完以后做什么（比如继续出征流程）；空 = 关掉面板
func open_ceremony(kind: String, then: Callable) -> void:
	var m := prof.member(kind)
	var nm := SortieCheck.name_of(kind)
	if int(m["pending_unlocks"]) > 0 and not prof.candidates(kind).is_empty():
		var v := _open_modal(0.82, false)
		var ch := int(m["lore"]["chapters_played"]) + 1
		var chapters: Array = Profile.lore(kind).get("chapters", [])
		var seg: Dictionary = chapters[ch - 1] if ch - 1 < chapters.size() else {}
		_lore_page(v, kind, "%s想起了一件事" % nm, {"title": "第 %d 章 · %s" % [ch, seg.get("title", "")], "text": seg.get("text", "")})
		var cands := prof.candidates(kind)
		var pick := UIKit.label("它想起来的是哪一个？选一个" if cands.size() > 1 else "只剩这一个了", 20, Color(1, 0.85, 0.6))
		pick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(pick)
		var row := UIKit.hbox(30, BoxContainer.ALIGNMENT_CENTER)
		var dealt := []
		for sid in cands:
			var cv := UIKit.vbox(10)
			var bc := _big_card(kind, sid)
			cv.add_child(bc)
			UIKit.lift(bc, [-2.0, 1.5, -1.0][dealt.size() % 3])
			dealt.append(bc)
			var b := UIKit.button("收下" if cands.size() == 1 else "选这个", true, 18)
			b.custom_minimum_size = Vector2(220, 52)
			b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var s_id: String = sid
			b.pressed.connect(func():
				prof.claim_unlock(kind, s_id)
				prof.save()
				monster_changed.emit(kind)
				_learned(kind, s_id, then))
			cv.add_child(b)
			row.add_child(cv)
		v.add_child(row)
		UIKit.deal(dealt, 0.12)
		return
	if int(m["pending_epilogues"]) > 0:
		var v2 := _open_modal(0.8, false)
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
	var v := _open_modal(0.78, false)
	v.add_theme_constant_override("separation", 20)
	var s := Profile.skill_info(kind, sid)
	_title(v, "学会了 %s" % s.get("name", ""), "", "dawn")
	var row := UIKit.hbox(0, BoxContainer.ALIGNMENT_CENTER)
	var bc := _big_card(kind, sid)
	row.add_child(bc)
	v.add_child(row)
	UIKit.tilt(bc, -1.5)
	UIKit.deal([bc], 0.0, 0.6)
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

## 一张技能牌：竖卡，顶上大圆章（技能图标），名字、类型和花费的小标签，说明，会引发的反应
## 一张技能牌：左边圆章、名字、类型和花费、说明、会引发的反应；右边 5×5 小棋盘真的放一遍（12 §1.6：二选一的每张卡都带演示）
func _big_card(kind: String, sid: String) -> Control:
	var s := Profile.skill_info(kind, sid)
	var col := UIKit.skill_color(kind, s)
	var p := UIKit.paper_panel("brass", "card", 24)
	p.custom_minimum_size = Vector2(300, 300)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := UIKit.hbox(14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var v := UIKit.vbox(8, BoxContainer.ALIGNMENT_BEGIN)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.custom_minimum_size = Vector2(250, 0)
	h.add_child(v)
	var mc := CenterContainer.new()
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var md := UIKit.medal(UIKit.skill_icon(s), col, 84)
	mc.add_child(md)
	v.add_child(mc)
	UIKit.bob(md, 3.0)
	var nl := UIKit.label(str(s.get("name", "")), 26, Color("f5e6ca"))
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nl)
	var tags := UIKit.hbox(6, BoxContainer.ALIGNMENT_CENTER)
	tags.add_child(UIKit.pill(str(s.get("kind", "")), col, "", 14))
	tags.add_child(UIKit.pill(UIKit.cost_text(s), Color(1, 0.55, 0.62) if UIKit.cost_text(s).ends_with("♥") else UIKit.DIM, "", 14))
	v.add_child(tags)
	var eff := UIKit.label(str(s.get("effect", "")), 15, UIKit.TEXT, true)
	eff.custom_minimum_size = Vector2(250, 0)
	eff.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(eff)
	var rs := SortieCheck.reactions_of(kind, s)
	if not rs.is_empty():
		var rl := UIKit.label("会引发：" + "、".join(rs), 14, col.lerp(Color.WHITE, 0.3), true)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.custom_minimum_size = Vector2(250, 0)
		v.add_child(rl)
	var lo: Array = prof.preset(kind)["skills"]
	var demo: Control = null
	if s.get("kind") == "被动":
		var pp := DemoSim.passive(kind, sid, lo)
		if not pp.is_empty():
			demo = UIKit.vbox(4, BoxContainer.ALIGNMENT_CENTER)
			for i in 2:
				var cap := UIKit.label("不带" if i == 0 else "带上", 13, UIKit.DIM if i == 0 else Color(1.0, 0.85, 0.55))
				cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				demo.add_child(cap)
				var d := SkillDemo.single(pp["without"] if i == 0 else pp["with"], 118)
				d.clock_key = "card_" + sid
				demo.add_child(d)
	else:
		var tl := DemoSim.skill(kind, s, lo + [sid])
		if not tl.is_empty(): demo = _center(SkillDemo.single(tl, 200))
	if demo:
		demo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(demo)
	p.tooltip_text = UIKit.skill_tip(kind, s)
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
	var first := modal == null or not modal.has_meta("team")     # 第一次打开才发牌，点选只换状态
	var v := _open_modal(0.8, false)
	modal.set_meta("team", true)
	var tmin := int(Profile.cfg("team_min", 4))
	var tmax := mini(int(Profile.cfg("team_max", 5)), prof.kinds().size())
	_title(v, "带谁去", "选好了 %d 只，最多 %d 只" % [flow_team.size(), tmax])
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 22)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grid)
	var dealt := []
	var kinds := prof.kinds()
	for idx in kinds.size():
		var k: String = kinds[idx]
		var on := flow_team.has(k)
		var b := Button.new()
		b.custom_minimum_size = Vector2(222, 290 if kinds.size() > 5 else 310)
		var tone := "brass" if on else "ash"
		for st in ["normal", "hover", "pressed"]:
			var sb: StyleBox = UIKit.paper(tone, "card", 14)
			if sb is StyleBoxTexture and st == "hover": sb.modulate_color = Color(1.25, 1.2, 1.15)
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.modulate = Color.WHITE if on else Color(0.66, 0.68, 0.76)
		var cv := UIKit.vbox(6, BoxContainer.ALIGNMENT_CENTER)
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cv)
		var pc := CenterContainer.new()
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(UIKit.portrait(k, 160 if kinds.size() > 5 else 170))
		cv.add_child(pc)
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
		if on:     # "出征"小印章，斜盖在右上角
			var stamp := UIKit.pill("出征", UIKit.TONE["ember"], "sword", 14, true)
			stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stamp.position = Vector2(140, 10)
			stamp.rotation_degrees = 9.0
			b.add_child(stamp)
		var kk: String = k
		b.pressed.connect(func():
			Audio.sfx("ui_click", -4.0)
			if flow_team.has(kk): flow_team.erase(kk)
			elif flow_team.size() < tmax: flow_team.append(kk)
			_step_team())
		grid.add_child(b)
		UIKit.lift(b, [-1.5, 1.0, -0.5, 1.5, -1.0, 0.5][idx % 6])
		dealt.append(b)
	if first: UIKit.deal(dealt, 0.05, 0.36)
	var back := _tab_btn("返回", true, 18)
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
	var first := modal == null or str(modal.get_meta("loadout", "")) != kind     # 换了怪物才发牌
	var v := _open_modal(0.82, false)
	modal.set_meta("loadout", kind)
	v.custom_minimum_size = Vector2(W, 0)
	v.add_theme_constant_override("separation", 10)
	_title(v, "挑 4 个" if flow_mode == "sortie" else "画本", "" if flow_mode == "sortie" else "不出征时也能改预设", "night" if flow_mode == "sortie" else "moon")
	# 队伍头像栏（怪物多的时候只放头像，名字在悬停提示里）
	var tabs := UIKit.hbox(10, BoxContainer.ALIGNMENT_CENTER)
	var compact := kinds.size() > 6
	for i in kinds.size():
		var k: String = kinds[i]
		var n: int = prof.preset(k)["skills"].size()
		var tb := Button.new()
		tb.custom_minimum_size = Vector2(104 if compact else 190, 56)
		var on := i == edit_idx
		for st in ["normal", "hover", "pressed"]:
			var sb: StyleBox = UIKit.paper("brass" if on else "ash", "tab", 8)
			if sb is StyleBoxTexture: sb.modulate_color = Color(1.3, 1.25, 1.2) if st == "hover" else (Color.WHITE if on else Color(0.8, 0.8, 0.85))
			tb.add_theme_stylebox_override(st, sb)
		tb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		if on:
			UIKit.tilt(tb, -2.0)
			tb.z_index = 1
		var th := UIKit.hbox(8)
		th.mouse_filter = Control.MOUSE_FILTER_IGNORE
		th.position = Vector2(6, 4)
		th.add_child(UIKit.portrait(k, 46))
		var tl := "%d/4%s" % [n, "  !" if prof.pending(k) > 0 else ""]
		th.add_child(UIKit.label(tl if compact else "%s %s" % [SortieCheck.name_of(k), tl], 16, Color("f5e6ca") if n == 4 else Color(1, 0.7, 0.5)))
		tb.add_child(th)
		tb.tooltip_text = SortieCheck.name_of(k)
		var ii := i
		tb.pressed.connect(func(): sel_slot = -1; hovered = ""; _step_loadout(kinds, ii))
		tabs.add_child(tb)
	v.add_child(tabs)
	var main := UIKit.hbox(22)
	v.add_child(main)
	# 左：一张竖卡——立绘、血量 / 移动、预设
	var lp := UIKit.paper_panel("brass", "card", 22)
	lp.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UIKit.tilt(lp, -1.2)
	var left := UIKit.vbox(10)
	left.custom_minimum_size = Vector2(220, 0)
	lp.add_child(left)
	var lpc := CenterContainer.new()
	lpc.add_child(_glow_portrait(kind, 190))
	left.add_child(lpc)
	var ln := UIKit.label(SortieCheck.name_of(kind), 26, Color("f5e6ca"))
	ln.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(ln)
	var d: Dictionary = Data.unit_def(kind)
	var lt := UIKit.hbox(6, BoxContainer.ALIGNMENT_CENTER)
	lt.add_child(UIKit.pill("♥ %d" % int(d.get("hp", 3)), Color(1, 0.55, 0.62), "", 15))
	lt.add_child(UIKit.pill("移动 %d" % int(d.get("move", 3)), UIKit.TONE["moon"], "", 15))
	left.add_child(lt)
	var ls := UIKit.label("想起了 %d/%d 个技能" % [prof.unlocked(kind).size(), Profile.slot_ids(kind).size()], 15, UIKit.DIM)
	ls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(ls)
	left.add_child(UIKit.divider(200))
	var pl := UIKit.label("预设", 15, UIKit.DIM)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(pl)
	var pr := UIKit.hbox(6, BoxContainer.ALIGNMENT_CENTER)
	var m := prof.member(kind)
	for i in m["presets"].size():
		var pb := _tab_btn(str(i + 1), i == int(m["active_preset"]), 18)
		pb.custom_minimum_size = Vector2(52, 44)
		var pi: int = i
		pb.pressed.connect(func(): prof.set_active_preset(kind, pi); sel_slot = -1; _step_loadout(kinds, edit_idx))
		pr.add_child(pb)
	left.add_child(pr)
	main.add_child(lp)
	# 中：已装备（4 个大槽）、技能池
	var mid := UIKit.vbox(8)
	mid.custom_minimum_size = Vector2(760, 0)
	main.add_child(mid)
	mid.add_child(UIKit.label("已装备　把下面的技能拖到槽里换上；也可以先点槽再点技能。右键或拖回技能池卸下", 15, UIKit.DIM))
	var slots := UIKit.hbox(10)
	slots.name = "Slots"
	var cur: Array = prof.preset(kind)["skills"]
	for i in 4:
		var sid: String = cur[i] if i < cur.size() else ""
		slots.add_child(_slot_card(kinds, kind, i, sid))
	mid.add_child(slots)
	var att_line := []
	for sid in cur:
		var att: Array = Profile.attached_of(kind, sid).map(func(a): return Profile.skill_info(kind, a).get("name", ""))
		if not att.is_empty(): att_line.append("%s（跟着%s，不占槽）" % ["、".join(att), Profile.skill_info(kind, sid).get("name", "")])
	if not att_line.is_empty(): mid.add_child(UIKit.label("附属：" + "；".join(att_line), 14, UIKit.DIM))
	var fl := UIKit.hbox(6)
	for f in ["", "普攻", "主动", "被动"]:
		var fb := _tab_btn("全部" if f == "" else f, f == filter, 16)
		fb.custom_minimum_size = Vector2(76, 38)
		var ff: String = f
		fb.pressed.connect(func(): filter = ff; _step_loadout(kinds, edit_idx))
		fl.add_child(fb)
	fl.add_child(UIKit.label("　技能池：彩色 = 已解锁，暗色 = 未解锁", 14, UIKit.DIM))
	mid.add_child(fl)
	var grid := GridContainer.new()
	grid.name = "Pool"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var pool_cards := []
	for e in Profile.pool(kind):
		var s := Profile.skill_info(kind, e["id"])
		if filter != "" and s.get("kind") != filter: continue
		var pc := _pool_card(kinds, kind, e["id"])
		grid.add_child(pc)
		pool_cards.append(pc)
	# 把槽里的技能拖回技能池 = 卸下
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.custom_minimum_size = Vector2(760, 140)
	grid.set_drag_forwarding(Callable(), func(_p, dd): return _can_unequip(kind, dd), func(_p, dd): _drop_unequip(kinds, kind, dd))
	mid.add_child(grid)
	# 右：演示台（两块小棋盘：换下 → 换上）+ 一行行对比
	var detail := PanelContainer.new()
	detail.name = "Detail"
	detail.add_theme_stylebox_override("panel", UIKit.paper("ash", "paper", 18))
	detail.custom_minimum_size = Vector2(400, 470)
	detail.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	main.add_child(detail)
	UIKit.tilt(detail, 0.8)
	_fill_detail(detail, kind, hovered if Profile.entry(kind, hovered).size() > 0 else "")
	if first: UIKit.deal(pool_cards, 0.03, 0.3)
	# 拖拽时给能放的槽描一圈光
	var dw := DragGlow.new()
	dw.slots = slots
	modal.add_child(dw)
	# 刚换上的槽：盖章动画
	if just_set >= 0 and just_set < slots.get_child_count():
		_stamp(slots.get_child(just_set))
	just_set = -1
	# 底部
	var missing := 0
	for k in kinds:
		missing += maxi(0, 4 - prof.preset(k)["skills"].size())
	var back := _tab_btn("上一步" if flow_mode == "sortie" else "关上画本", true, 18)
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

## 换上以后，那个槽像盖了个章：先放大再落下，闪一下光
func _stamp(c: Control) -> void:
	c.pivot_offset = c.custom_minimum_size * 0.5
	c.scale = Vector2(1.18, 1.18)
	c.modulate = Color(1.6, 1.45, 1.1)
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate", Color.WHITE, 0.5)
	Audio.sfx("card_deal", -4.0, 0.1)

## 拖拽：池里的卡 → 槽（换上）；槽 → 槽（对调）；槽 → 技能池（卸下）
## 拖的数据：{"skill_drag": true, kind, sid, from: "pool" / "slot", i}
class DragGlow extends Node:
	var slots: Control
	func _notification(what: int) -> void:
		if slots == null or not is_instance_valid(slots): return
		if what == NOTIFICATION_DRAG_BEGIN:
			var dd = get_viewport().gui_get_drag_data()
			if not (dd is Dictionary and dd.get("skill_drag", false)): return
			for c in slots.get_children():
				if int(dd.get("i", -1)) == c.get_index() and dd.get("from") == "slot": continue
				var tw := c.create_tween().set_loops()
				tw.tween_property(c, "modulate", Color(1.35, 1.25, 0.95), 0.35)
				tw.tween_property(c, "modulate", Color(1.0, 1.0, 1.0), 0.35)
				c.set_meta("glow", tw)
		elif what == NOTIFICATION_DRAG_END:
			for c in slots.get_children():
				if c.has_meta("glow"):
					(c.get_meta("glow") as Tween).kill()
					c.remove_meta("glow")
				c.modulate = Color.WHITE

func _drag_preview(kind: String, sid: String) -> Control:
	var s := Profile.skill_info(kind, sid)
	var col := UIKit.skill_color(kind, s)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.skill_style(s, Color(0.1, 0.09, 0.12, 0.95), col))
	var h := UIKit.hbox(8)
	h.add_child(UIKit.icon(UIKit.skill_icon(s), 34, col))
	h.add_child(UIKit.label(str(s.get("name", "")), 18, Color("f5e6ca")))
	p.add_child(h)
	p.rotation_degrees = -4.0
	p.modulate.a = 0.92
	var c := Control.new()      # 预览挂在鼠标右下一点（不挡住下面的槽）
	c.add_child(p)
	p.position = Vector2(-30, -20)
	return c

func _start_drag(src: Control, kind: String, sid: String, from: String, i := -1) -> Variant:
	if sid == "" or not prof.unlocked(kind).has(sid): return null
	src.set_drag_preview(_drag_preview(kind, sid))
	Audio.sfx("card_deal", -10.0, 0.15)
	return {"skill_drag": true, "kind": kind, "sid": sid, "from": from, "i": i}

func _can_drop_slot(kind: String, i: int, dd) -> bool:
	if not (dd is Dictionary and dd.get("skill_drag", false) and dd["kind"] == kind): return false
	if dd["from"] == "slot" and int(dd["i"]) == i: return false
	# 拖到某个槽上面：右边的演示台马上对比"换下这个槽 → 换上拖着的"
	if modal and str(modal.get_meta("drag_over", "")) != "%s:%d" % [dd["sid"], i]:
		modal.set_meta("drag_over", "%s:%d" % [dd["sid"], i])
		var det := modal.find_child("Detail", true, false)
		if det: _fill_detail(det, kind, str(dd["sid"]), i)
	return true

func _drop_slot(kinds: Array, kind: String, i: int, dd) -> void:
	var cur: Array = prof.preset(kind)["skills"].duplicate()
	var sid: String = dd["sid"]
	if dd["from"] == "slot":
		var j := int(dd["i"])
		if i >= cur.size(): cur.remove_at(j); cur.append(sid)     # 拖到空槽：挪过去
		else:
			var tmp = cur[i]; cur[i] = cur[j]; cur[j] = tmp
	else:
		var was := cur.find(sid)
		if was >= 0:
			if i < cur.size(): var tmp2 = cur[i]; cur[i] = sid; cur[was] = tmp2
		elif i >= cur.size(): cur.append(sid)
		else: cur[i] = sid
	if prof.set_loadout(kind, cur):
		just_set = mini(i, cur.size() - 1)
		hovered = sid
		if prof.member(kind)["new_skills"].has(sid): prof.mark_seen(kind, sid)
	sel_slot = -1
	_step_loadout(kinds, edit_idx)

func _can_unequip(kind: String, dd) -> bool:
	return dd is Dictionary and dd.get("skill_drag", false) and dd["kind"] == kind and dd["from"] == "slot"

func _drop_unequip(kinds: Array, kind: String, dd) -> void:
	var cur: Array = prof.preset(kind)["skills"].duplicate()
	cur.erase(dd["sid"])
	prof.set_loadout(kind, cur)
	sel_slot = -1
	Audio.sfx("ui_cancel", -4.0)
	_step_loadout(kinds, edit_idx)

func _slot_card(kinds: Array, kind: String, i: int, sid: String) -> Control:
	var s := Profile.skill_info(kind, sid) if sid != "" else {}
	var col := UIKit.skill_color(kind, s) if sid != "" else Color(0.4, 0.42, 0.5)
	var b := Button.new()
	b.custom_minimum_size = Vector2(182, 78)
	var bg := Color(0.16, 0.12, 0.08, 0.98) if i == sel_slot else Color(0.07, 0.07, 0.1, 0.95)
	var border := Color.WHITE if i == sel_slot else col
	b.add_theme_stylebox_override("normal", UIKit.skill_style(s, bg, border) if sid != "" else UIKit.box(bg, border * Color(1, 1, 1, 0.5), 8, 1))
	b.add_theme_stylebox_override("hover", UIKit.skill_style(s, Color(0.12, 0.1, 0.14, 0.98), Color.WHITE) if sid != "" else UIKit.box(Color(0.12, 0.1, 0.14, 0.98), Color.WHITE, 8, 1))
	b.add_theme_stylebox_override("pressed", b.get_theme_stylebox("hover"))
	var h := UIKit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.position = Vector2(10, 10)
	if sid != "":
		h.add_child(UIKit.icon(UIKit.skill_icon(s), 40, col))
		var hv := UIKit.vbox(2)
		hv.add_child(UIKit.label(str(s.get("name", "")), 19, Color("f5e6ca")))
		hv.add_child(UIKit.label("%s · %s" % [s.get("kind", ""), UIKit.cost_text(s)], 14, UIKit.DIM))
		h.add_child(hv)
		b.tooltip_text = UIKit.skill_tip(kind, s)
	else:
		h.add_child(UIKit.label("空　（拖一个技能进来）", 16, UIKit.DIM))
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
	b.set_drag_forwarding(func(_p): return _start_drag(b, kind, sid, "slot", i),
		func(_p, dd): return _can_drop_slot(kind, i, dd),
		func(_p, dd): _drop_slot(kinds, kind, i, dd))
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
	b.custom_minimum_size = Vector2(144, 64)
	var bg := Color(0.07, 0.07, 0.1, 0.95) if have else Color(0.03, 0.03, 0.04, 0.9)
	var border := (UIKit.BRASS if equipped else col) if have else Color(0.3, 0.3, 0.35, 0.5)
	b.add_theme_stylebox_override("normal", UIKit.skill_style(s, bg, border))
	b.add_theme_stylebox_override("hover", UIKit.skill_style(s, Color(0.12, 0.1, 0.14, 0.98), Color.WHITE if have else Color(0.5, 0.5, 0.55)))
	b.add_theme_stylebox_override("pressed", b.get_theme_stylebox("hover"))
	var h := UIKit.hbox(6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.position = Vector2(8, 8)
	h.add_child(UIKit.icon(UIKit.skill_icon(s) if open else "eye", 30, col if have else Color(0.12, 0.12, 0.14)))
	var hv := UIKit.vbox(0)
	hv.add_child(UIKit.label(str(s.get("name", "")) if open else "……", 16, Color("f5e6ca") if have else Color(0.5, 0.5, 0.55)))
	var tag := "%s · %s" % [s.get("kind", ""), UIKit.cost_text(s)]
	if not open: tag = "还没想起来"
	elif cand: tag = "下次可选"
	elif not have: tag = "未解锁"
	hv.add_child(UIKit.label(tag, 13, Color(1, 0.8, 0.5) if cand else UIKit.DIM))
	h.add_child(hv)
	b.add_child(h)
	if equipped:
		var eb := UIKit.label("✓", 16, UIKit.BRASS)
		eb.position = Vector2(124, 2)
		b.add_child(eb)
		b.modulate = Color(0.78, 0.76, 0.72)      # 已经在槽里的：淡一点
	elif have and prof.member(kind)["new_skills"].has(sid):
		var nb := UIKit.label("新", 14, Color(1, 0.85, 0.4))
		nb.position = Vector2(122, 2)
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
		just_set = mini(at, cur.size() - 1)
		sel_slot = -1
		hovered = sid
		_step_loadout(kinds, edit_idx))
	b.set_drag_forwarding(func(_p): return _start_drag(b, kind, sid, "pool"),
		func(_p, dd): return _can_unequip(kind, dd),
		func(_p, dd): _drop_unequip(kinds, kind, dd))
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
	if hovered == sid and modal and modal.has_meta("detail_for") and str(modal.get_meta("detail_for")) == kind + "/" + sid: return
	hovered = sid
	if modal == null: return
	var d := modal.find_child("Detail", true, false)
	if d: _fill_detail(d, kind, sid)

## 演示台：左 = 要被换掉的那个，右 = 正在悬停（或拖着）的那个，两块小棋盘同步播；下面一行行对比。
## slot = 拖拽时悬停的槽（-1 = 按"要被换掉的那个"的规则找）
func _fill_detail(d: Node, kind: String, sid: String, slot := -1) -> void:
	UIKit.clear(d)
	if modal: modal.set_meta("detail_for", kind + "/" + sid)
	var v := UIKit.vbox(8)
	d.add_child(v)
	if sid == "":
		var hc := CenterContainer.new()
		hc.custom_minimum_size = Vector2(360, 200)
		hc.add_child(SkillDemo.single({}, 200, "把鼠标放在技能上看演示"))
		v.add_child(hc)
		v.add_child(_center(UIKit.label("技能在 5×5 的小棋盘上真的放一遍：\n演示的结果就是实战的结果", 15, UIKit.DIM)))
		return
	var cur: Array = prof.preset(kind)["skills"]
	var have := prof.unlocked(kind).has(sid)
	var out_sid := ""
	var swapping := have and (not cur.has(sid) or slot >= 0)
	if swapping:
		var at := slot if slot >= 0 else replace_index(kind, cur, sid, sel_slot)
		if at < cur.size(): out_sid = cur[at]
		if out_sid == sid: swapping = false
	var s := Profile.skill_info(kind, sid)
	var col := UIKit.skill_color(kind, s)
	var open := Profile.enabled(Profile.entry(kind, sid))
	# 标题：图标 + 名字 + 类型 / 花费
	var hh := UIKit.hbox(8)
	hh.add_child(UIKit.icon(UIKit.skill_icon(s), 30, col))
	hh.add_child(UIKit.label(str(s.get("name", "")) if open else "……", 21, Color("f5e6ca")))
	hh.add_child(UIKit.pill(str(s.get("kind", "")), col, "", 13))
	hh.add_child(UIKit.pill(UIKit.cost_text(s), Color(1, 0.55, 0.62) if UIKit.cost_text(s).ends_with("♥") else UIKit.DIM, "", 13))
	v.add_child(hh)
	if not have:
		var hc2 := CenterContainer.new()
		hc2.add_child(SkillDemo.single({}, 180, "还没想起来" if not open else ("下次可选" if prof.candidates(kind).has(sid) else "未解锁")))
		v.add_child(hc2)
		if open: v.add_child(_wrap(str(s.get("effect", "")), 15, UIKit.TEXT))
		return
	# 小棋盘
	var lo_now: Array = cur.duplicate()
	var lo_new: Array = cur.duplicate()
	if swapping:
		var at2 := lo_new.find(out_sid)
		if at2 >= 0: lo_new[at2] = sid
		else: lo_new.append(sid)
	var demo: Control
	var note := ""
	if s.get("kind") == "被动":
		var pp := DemoSim.passive(kind, sid, lo_new)
		if pp.is_empty():
			note = "被动：上场就一直生效（这个效果在小棋盘上演示不出来）"
			demo = _center(UIKit.medal(UIKit.skill_icon(s), col, 96))
		else:
			demo = SkillDemo.pair(pp["without"], pp["with"], "不带", "带上", 168, "detail")
	elif swapping:
		var out_s := Profile.skill_info(kind, out_sid) if out_sid != "" else {}
		var ltl := {}
		if out_s.get("kind") == "被动":
			var pp2 := DemoSim.passive(kind, out_sid, lo_now)
			ltl = pp2.get("with", {})
		elif not out_s.is_empty(): ltl = DemoSim.skill(kind, out_s, lo_now)
		demo = SkillDemo.pair(ltl, DemoSim.skill(kind, s, lo_new), "换下 " + str(out_s.get("name", "空槽")), "换上 " + str(s.get("name", "")), 168, "detail")
		if ltl.is_empty():
			for dd in demo.find_children("*", "SkillDemo", true, false):
				if (dd as SkillDemo).tl.is_empty(): (dd as SkillDemo).empty_text = "空槽" if out_sid == "" else "（演示不出来）"
	else:
		demo = _center(SkillDemo.single(DemoSim.skill(kind, s, lo_now), 230))
	v.add_child(demo)
	if note != "": v.add_child(_wrap(note, 14, UIKit.DIM))
	# 对比行（换的时候）或要点（不换的时候）
	var out_info := Profile.skill_info(kind, out_sid) if swapping and out_sid != "" else {}
	v.add_child(_compare_rows(kind, out_info, s, swapping))
	v.add_child(_wrap(str(s.get("effect", "")), 14, UIKit.TEXT))

func _center(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(c)
	return cc

func _wrap(txt: String, size: int, col: Color) -> Label:
	var l := UIKit.label(txt, size, col, true)
	l.custom_minimum_size = Vector2(360, 0)
	return l

## 一行行对比（12 §2.3）：类型、消耗、选点、范围、伤害、元素、推拉、生成地面、会引发的反应。
## 两边不同的行亮起来；数值不同的标 ↑ / ↓（对玩家好的方向是绿色）；反应按并集列，各自打 ✓
func _compare_rows(kind: String, a: Dictionary, b: Dictionary, both: bool) -> Control:
	var g := GridContainer.new()
	g.columns = 4 if both else 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 2)
	var fa := SkillFacts.of(kind, a) if both else {}
	var fb := SkillFacts.of(kind, b)
	for row in SkillFacts.ROWS:
		var key: String = row[0]
		var va = fa.get(key, "—") if both else ""
		var vb = fb.get(key, "—")
		if not both and str(vb) in ["—", "", "0"]: continue
		if both and str(va) == "—" and str(vb) == "—": continue
		var same := str(va) == str(vb)
		var lc := UIKit.DIM if same or not both else Color(1.0, 0.86, 0.55)
		g.add_child(UIKit.label(str(row[1]), 14, lc))
		if both:
			g.add_child(UIKit.label(SkillFacts.show(key, va), 14, UIKit.DIM if same else Color(0.8, 0.8, 0.86)))
			g.add_child(UIKit.label("→", 14, UIKit.DIM if same else UIKit.BRASS))
		var txt := SkillFacts.show(key, vb)
		var vc := Color("f5e6ca")
		if both and not same:
			var arrow := SkillFacts.arrow(key, va, vb)
			txt += arrow[0]
			vc = arrow[1]
		g.add_child(UIKit.label(txt, 14, vc))
	return g

# ---------------------------------------------------------------- 第 ③ 步：全队检查
func _step_review() -> void:
	var first := modal == null or not modal.has_meta("review")     # 换长夜等级会重开这一页：只第一次发牌
	var v := _open_modal(0.86, false)
	modal.set_meta("review", true)
	v.add_theme_constant_override("separation", 16)
	var team := {}
	for k in flow_team: team[k] = prof.loadout(k)
	var ed := _editable(flow_team)
	_title(v, "今晚带它们出门", "", "night")
	# 阵容：一只一张卡（立绘、名字、4 个技能格；悬停技能看说明，点卡换技能）
	var line := UIKit.hbox(24, BoxContainer.ALIGNMENT_CENTER)
	var cards := []
	for k in flow_team:
		var c := _hero_card(k, team[k], ed)
		line.add_child(c)
		UIKit.lift(c, [-1.5, 1.2, -0.8, 1.6, -1.1][cards.size() % 5])
		cards.append(c)
	v.add_child(line)
	# 二级信息收进一排小按钮：心力、反应、提醒、梦；点开在下面展开
	var strip := UIKit.hbox(12, BoxContainer.ALIGNMENT_CENTER)
	var drawer := PanelContainer.new()
	drawer.add_theme_stylebox_override("panel", UIKit.paper("brass", "paper", 22))
	drawer.visible = false
	drawer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var open_key := [""]
	var toggle := func(key: String, fill: Callable):
		if open_key[0] == key and drawer.visible:
			drawer.visible = false
			return
		open_key[0] = key
		UIKit.clear(drawer)
		drawer.custom_minimum_size = Vector2(980 if key == "react" else 620, 0)
		drawer.add_child(fill.call())
		drawer.visible = true
		UIKit.fade_in([drawer], 0.0, 0.18)
	var hc := SortieCheck.heart_curve(team)
	var hb := UIKit.chip_button("心力 %d · %d · %d · %d" % [hc["free"], hc[1], hc[2], hc[3]], Color(1, 0.5, 0.6), "heart")
	hb.name = "chip_heart"
	hb.tooltip_text = "技能要花多少心力：免费 %d 个，1♥ %d 个，2♥ %d 个，3♥ %d 个。\n每轮回 %d 点，最多存 %d 点。" % [hc["free"], hc[1], hc[2], hc[3], Rules.param("heart_per_turn"), Rules.param("heart_cap")]
	hb.pressed.connect(func(): toggle.call("heart", func(): return _heart_drawer(hc)))
	strip.add_child(hb)
	var cov := SortieCheck.coverage(team)
	var own := cov.filter(func(r): return int(r["mark"]) == 2).size()
	var rb := UIKit.chip_button("元素反应 %d/%d" % [own, cov.size()], Color(0.55, 0.85, 1.0), "flow")
	rb.name = "chip_react"
	rb.tooltip_text = "这支队伍自己就能打出 %d 种反应。点开看全部" % own
	rb.pressed.connect(func(): toggle.call("react", func(): return _react_drawer(cov)))
	strip.add_child(rb)
	var warns := SortieCheck.warnings(team, prof)
	if warns.size():
		var wb := UIKit.chip_button("提醒 %d" % warns.size(), Color(1, 0.72, 0.3), "eye")
		wb.name = "chip_warn"
		wb.tooltip_text = "\n".join(warns)
		wb.pressed.connect(func(): toggle.call("warn", func(): return _warn_drawer(warns)))
		strip.add_child(wb)
	if not prof.mechs_complete() and not Progression.force_all:     # 渐进解锁（34）：梦还浅，下一步是什么
		var nx := Progression.next_step(prof.nights, prof.open_mechs())
		var dtxt := "梦" if nx.is_empty() else "梦 · 再 %d 夜" % maxi(1, int(nx["after"]) - prof.nights)
		var db := UIKit.chip_button(dtxt, DREAM_COL, "moon")
		db.name = "chip_dream"
		db.tooltip_text = "梦里现在有什么、下一样是什么"
		db.pressed.connect(func(): toggle.call("dream", func(): return _dream_drawer(nx)))
		strip.add_child(db)
	v.add_child(strip)
	v.add_child(drawer)
	if prof.asc_unlocked() >= 1:
		var ac := CenterContainer.new()
		ac.add_child(_asc_picker())
		v.add_child(ac)
		TipLayer.tip("ascension")
	var back := _tab_btn("上一步", true, 18)
	back.pressed.connect(func():
		if not ed.is_empty(): _step_loadout(ed, 0)
		elif prof.kinds().size() > int(Profile.cfg("team_min", 4)): _step_team()
		else: close_modal())
	var go := UIKit.button("出发", true, 24)
	go.custom_minimum_size = Vector2(220, 60)
	go.pressed.connect(func():
		var lo := {}
		for k in flow_team: lo[k] = prof.loadout(k)
		close_modal(false)
		depart.emit(flow_team.duplicate(), lo))
	_buttons(v, [back, go])
	if first: UIKit.deal(cards, 0.09)

## 阵容里的一张卡
func _hero_card(k: String, ids: Array, ed: Array) -> Control:
	var b := Button.new()
	b.name = "hero_" + k
	var w := 250 if flow_team.size() <= 4 else 214
	b.custom_minimum_size = Vector2(w, 360)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBox = UIKit.paper("brass", "card", 12)
		if sb is StyleBoxTexture and st == "hover": sb.modulate_color = Color(1.25, 1.2, 1.15)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var cv := UIKit.vbox(8, BoxContainer.ALIGNMENT_BEGIN)
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.offset_left = 12; cv.offset_right = -12; cv.offset_top = 14; cv.offset_bottom = -12
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cv)
	var pc := CenterContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(_glow_portrait(k, w - 60))
	cv.add_child(pc)
	var nl := UIKit.label(SortieCheck.name_of(k), 22, Color("f5e6ca"))
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(nl)
	var d: Dictionary = Data.unit_def(k)
	var st := UIKit.label("♥ %d　·　移动 %d" % [int(d.get("hp", 3)), int(d.get("move", 3))], 14, UIKit.DIM)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(st)
	var row := UIKit.hbox(8, BoxContainer.ALIGNMENT_CENTER)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for sid in ids: row.add_child(_skill_tile(k, Profile.skill_info(k, sid)))
	cv.add_child(row)
	var at := ed.find(k)
	if at >= 0:
		b.tooltip_text = "点这张卡换技能"
		b.pressed.connect(func(): _step_loadout(ed, at))
	else:
		b.tooltip_text = "%s现在只会这 4 个。出征回来解锁了新技能，就能在这里换" % SortieCheck.name_of(k)
	return b

## 一个技能格：形状分类型（普攻方、主动圆、被动双线），右下角是花费；悬停看说明
func _skill_tile(k: String, s: Dictionary) -> Control:
	var col := UIKit.skill_color(k, s)
	var t := PanelContainer.new()
	t.custom_minimum_size = Vector2(46, 46)
	t.add_theme_stylebox_override("panel", UIKit.skill_style(s, Color(0.07, 0.07, 0.1, 0.95), col * Color(1, 1, 1, 0.8)))
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	t.tooltip_text = UIKit.skill_tip(k, s)
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(UIKit.icon(UIKit.skill_icon(s), 28, col))
	t.add_child(c)
	var cost := UIKit.cost_text(s)
	if cost != "免费":
		var wrap := Control.new()
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var heart := cost.ends_with("♥")
		var badge := PanelContainer.new()
		var bs := UIKit.box(Color(0.03, 0.03, 0.05, 0.95), Color(1, 0.5, 0.6, 0.9) if heart else Color(0.6, 0.62, 0.7, 0.7), 8, 1)
		bs.content_margin_left = 4; bs.content_margin_right = 4; bs.content_margin_top = 0; bs.content_margin_bottom = 0
		badge.add_theme_stylebox_override("panel", bs)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(UIKit.label(cost if heart else "常驻", 11, Color(1, 0.7, 0.76) if heart else UIKit.DIM))
		badge.position = Vector2(22 if heart else 8, 30)
		wrap.add_child(badge)
		t.add_child(wrap)
	return t

func _heart_drawer(hc: Dictionary) -> Control:
	var h := UIKit.hbox(28, BoxContainer.ALIGNMENT_CENTER)
	var mx := maxi(1, maxi(maxi(hc["free"], hc[1]), maxi(hc[2], hc[3])))
	var bars := UIKit.hbox(14, BoxContainer.ALIGNMENT_END)
	for key in ["free", 1, 2, 3]:
		var col := UIKit.vbox(4, BoxContainer.ALIGNMENT_END)
		col.custom_minimum_size = Vector2(54, 120)
		col.add_child(UIKit.label(str(hc[key]), 16, Color("f5e6ca")))
		var bar := ColorRect.new()
		bar.color = Color(1, 0.45, 0.55, 0.35 + 0.15 * (0 if key is String else int(key)))
		bar.custom_minimum_size = Vector2(34, 8 + 76.0 * int(hc[key]) / mx)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(bar)
		col.add_child(UIKit.label("免费" if key is String else "%d♥" % int(key), 14, UIKit.DIM))
		bars.add_child(col)
	h.add_child(bars)
	var tv := UIKit.vbox(6)
	tv.add_child(UIKit.label("心力", 22, Color(1, 0.6, 0.68)))
	var tx := UIKit.label("每轮回 %d 点，最多存 %d 点。大招太多会排不上队；免费的普攻和技能多一点，每轮都有事做。" % [Rules.param("heart_per_turn"), Rules.param("heart_cap")], 16, UIKit.TEXT, true)
	tx.custom_minimum_size = Vector2(520, 0)
	tv.add_child(tx)
	h.add_child(tv)
	return h

func _react_drawer(cov: Array) -> Control:
	var v := UIKit.vbox(10)
	var lg := UIKit.hbox(18)
	for i in [2, 1, 0]:
		lg.add_child(UIKit.label(["○ 做不到", "◐ 另一半要靠地图", "● 队伍自己就能做出"][i], 14, UIKit.DIM))
	v.add_child(lg)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	var sorted := cov.duplicate()
	sorted.sort_custom(func(a, b): return int(a["mark"]) > int(b["mark"]))
	for r in sorted:
		var c: Color = UIKit.ELEM_COL.get(r["el"], UIKit.TEXT)
		var m := int(r["mark"])
		flow.add_child(UIKit.pill("%s %s" % [["○", "◐", "●"][m], r["name"]], c if m > 0 else Color(0.45, 0.45, 0.5), "", 15, m == 2))
	v.add_child(flow)
	return v

func _warn_drawer(warns: Array) -> Control:
	var v := UIKit.vbox(8)
	for w in warns:
		var h := UIKit.hbox(10)
		h.add_child(UIKit.icon("eye", 18, Color(1, 0.72, 0.3)))
		h.add_child(UIKit.label(str(w), 16, Color(1, 0.88, 0.7)))
		v.add_child(h)
	return v

func _dream_drawer(nx: Dictionary) -> Control:
	var v := UIKit.vbox(10)
	var h := UIKit.hbox(8)
	for el in Progression.DB.get("base", []):
		h.add_child(UIKit.pill(str(el), UIKit.ELEM_COL.get(el, UIKit.TEXT), "", 15, true))
	for id in prof.open_mechs():
		var m := Progression.mech(id)
		h.add_child(UIKit.pill(Progression.mech_name(id), Color(str(m.get("color", "ffffff"))), str(m.get("icon", "")), 15, true))
	if not nx.is_empty():
		h.add_child(UIKit.label("　→　", 16, UIKit.DIM))
		for id in nx.get("mechs", []):
			h.add_child(UIKit.pill("? " + Progression.mech_name(id), Color(0.5, 0.5, 0.58)))
	v.add_child(h)
	v.add_child(UIKit.label(_next_text(nx, prof.nights) if not nx.is_empty() else "梦里的东西都出现过了", 15, UIKit.DIM))
	return v

## 长夜选择（32 §3）：通关过一次以后出现在全队检查的底部；‹ › 换等级，悬停看累计的全部效果
func _asc_picker() -> Control:
	var p := UIKit.paper_panel("moon", "tab", 14)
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
	var v := _open_modal(0.82, false)
	v.custom_minimum_size = Vector2(1100, 0)
	_title(v, "日记", "", "moon")
	var tabs := HFlowContainer.new()
	tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 8)
	for k in ks:
		var tb := _tab_btn(SortieCheck.name_of(k) + ("  •" if not prof.member(k)["lore"]["unread"].is_empty() else ""), k == kind, 16)
		if k == kind: UIKit.tilt(tb, -2.0)
		var kk: String = k
		tb.pressed.connect(func(): open_diary(kk))
		tabs.add_child(tb)
	v.add_child(tabs)
	# 一本摊开的本子：左页立绘，右页一段一段的回忆
	var book := UIKit.paper_panel("plum", "paper", 28)
	UIKit.tilt(book, -0.6)
	var bh := UIKit.hbox(28)
	book.add_child(bh)
	var bl := UIKit.vbox(10, BoxContainer.ALIGNMENT_BEGIN)
	bl.custom_minimum_size = Vector2(230, 0)
	var bpc := CenterContainer.new()
	bpc.add_child(_glow_portrait(kind, 200))
	bl.add_child(bpc)
	var bn := UIKit.label(SortieCheck.name_of(kind), 26, Color("f5e6ca"))
	bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bl.add_child(bn)
	bh.add_child(bl)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(800, 500)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var lv := UIKit.vbox(14)
	lv.custom_minimum_size = Vector2(780, 0)
	sc.add_child(lv)
	bh.add_child(sc)
	v.add_child(book)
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
		var sh := UIKit.hbox(10)
		sh.add_child(UIKit.medal("moon" if str(sg[0]).begins_with("尾声") else ("door" if sg[0] == "入住" else "star"), UIKit.TONE["plum"], 34))
		sh.add_child(UIKit.label("%s · %s" % [sg[0], sg[1].get("title", "")], 20, Color(1, 0.85, 0.6)))
		lv.add_child(sh)
		var t := UIKit.label(str(sg[1].get("text", "")), 18, UIKit.TEXT, true)
		t.custom_minimum_size = Vector2(760, 0)
		lv.add_child(t)
		lv.add_child(UIKit.divider(700, UIKit.TONE["plum"] * Color(1, 1, 1, 0.5)))
	var left := 6 - int(lm["chapters_played"])
	if left > 0: lv.add_child(UIKit.label("（还有 %d 章没想起来：每解锁一个技能，想起一章）" % left, 15, UIKit.DIM))
	lm["unread"] = []
	var ok := UIKit.button("合上", true)
	ok.pressed.connect(func(): close_modal())
	_buttons(v, [ok])
