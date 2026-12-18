class_name SlotsPanel
extends VBoxContainer
## 存档栏位页（2026-12-18）：标题菜单"存档"打开。三张剪纸卡并排，每张是一个存档（相当于三个号）。
## 有存档的卡：住着的怪物头像、第几夜、长夜等级、有没有没走完的一夜、上次玩的时间；按钮"用这个存档" / "删除"。
## 空栏位：一张空白卡，按钮"在这里开始"。删除要在卡上再确认一次（卡大小不变，不跳布局）。
## 换栏位由标题画面处理（switched 信号）：Meta.use_slot 后重新进安全屋。

signal closed
signal switched(n: int)

const TONES := ["brass", "plum", "jade"]
const ICONS := ["moon", "star", "lantern"]
const CARD := Vector2(330, 470)

var row: HBoxContainer
var cards := []          # 每个栏位的卡（PanelContainer）
var confirming := -1     # 正在确认删除的栏位

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UIKit.theme()
	add_theme_constant_override("separation", 22)
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(UIKit.heading("存档", "三个存档互不相干，就像三个不同的孩子在做同一个梦。", "night", 32))
	row = UIKit.hbox(34, BoxContainer.ALIGNMENT_CENTER)
	add_child(row)
	var foot := UIKit.hbox(0, BoxContainer.ALIGNMENT_CENTER)
	var back := UIKit.button("返回", true)
	back.pressed.connect(func(): closed.emit())
	foot.add_child(back)
	add_child(foot)
	_build(true)

func _build(deal := false) -> void:
	UIKit.clear(row)
	cards = []
	for n in range(1, SaveSlots.COUNT + 1):
		var c := _card(n)
		row.add_child(c)
		cards.append(c)
	if deal: UIKit.deal(cards, 0.1)

func _card(n: int) -> Control:
	var tone: String = TONES[n - 1]
	var col: Color = UIKit.TONE[tone]
	var cur := SaveSlots.current() == n
	var s := SaveSlots.summary(n)
	var holder := Control.new()     # 固定大小的格子：卡在里面歪着、悬停抬起，不推动别的卡
	holder.custom_minimum_size = CARD
	holder.name = "Slot%d" % n
	var p := UIKit.paper_panel(tone if not s["empty"] else "ash", "card", 26)
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(p)
	UIKit.lift(p, [-1.6, 0.9, -0.7][n - 1], 1.03)
	var v := UIKit.vbox(10)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	p.add_child(v)

	var top := UIKit.hbox(14)
	var md := UIKit.medal(ICONS[n - 1], col if not s["empty"] else UIKit.DIM, 64)
	top.add_child(md)
	var tv := UIKit.vbox(0, BoxContainer.ALIGNMENT_CENTER)
	tv.add_child(UIKit.label(SaveSlots.label(n), 30, Color("faedda") if not s["empty"] else Color(0.75, 0.77, 0.82)))
	var sub := "空白的一页" if s["empty"] else ("第 %d 夜" % int(s["nights"]) if int(s["nights"]) > 0 else "还没出过门")
	tv.add_child(UIKit.label(sub, 17, col.lerp(Color.WHITE, 0.35) if not s["empty"] else UIKit.DIM))
	top.add_child(tv)
	v.add_child(top)
	if cur:
		var tag := UIKit.pill("正在用", col, "", 14, true)
		tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(tag)
	else:
		var sp := Control.new(); sp.custom_minimum_size.y = 26
		v.add_child(sp)

	var body := UIKit.vbox(8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	if confirming == n:
		_confirm_body(body, n)
	elif s["empty"]:
		var l := UIKit.label("这里还没有人做过梦。\n从四只初始怪物和第一夜开始。", 17, UIKit.DIM, true)
		l.custom_minimum_size.x = CARD.x - 60
		body.add_child(l)
	else:
		_portraits(body, s["kinds"])
		var lines := ["怪物 %d 只 · 出过 %d 次门" % [s["kinds"].size(), int(s["runs"])]]
		if int(s["houses"]) > 0: lines.append("打败过 %d 座房子的首领" % int(s["houses"]))
		if int(s["asc_top"]) == 0: lines.append("天亮过一次")
		elif int(s["asc_top"]) > 0: lines.append("长夜 %d 级通关" % int(s["asc_top"]))
		for t in lines:
			var l := UIKit.label(t, 16, UIKit.TEXT, true)
			l.custom_minimum_size.x = CARD.x - 60
			body.add_child(l)
		if s["in_run"]:
			var pl := UIKit.pill("有一夜没走完", Color("ff9669"), "hourglass", 14)
			pl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			body.add_child(pl)
		var tm := SaveSlots.time_text(int(s["time"]))
		if tm != "":
			var l2 := UIKit.label("上次：" + tm, 14, UIKit.DIM)
			body.add_child(l2)

	if confirming != n:
		var btns := UIKit.vbox(8)
		if s["empty"]:
			var go := UIKit.button("在这里开始", true, 18)
			go.pressed.connect(func(): _pick(n))
			btns.add_child(go)
		elif cur:
			var b := UIKit.paper_button("正在用", tone, 18)
			b.disabled = true
			btns.add_child(b)
		else:
			var go2 := UIKit.button("用这个存档", true, 18)
			go2.pressed.connect(func(): _pick(n))
			btns.add_child(go2)
		var del := UIKit.paper_button("删除", "ash", 16)
		del.pressed.connect(func():
			confirming = n
			_build())
		if s["empty"]:     # 空栏位没有删除，但留着同样高的位置，三张卡的主按钮对齐
			del.disabled = true
			del.modulate.a = 0.0
			del.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btns.add_child(del)
		v.add_child(btns)
	return holder

## 卡上的头像：最多 6 个，多的写 +N
func _portraits(body: VBoxContainer, kinds: Array) -> void:
	var h := UIKit.hbox(4)
	for i in mini(kinds.size(), 6):
		h.add_child(UIKit.portrait(kinds[i], 42))
	if kinds.size() > 6:
		h.add_child(UIKit.label("+%d" % (kinds.size() - 6), 16, UIKit.DIM))
	body.add_child(h)

func _confirm_body(body: VBoxContainer, n: int) -> void:
	var h := UIKit.label("撕掉这一页？", 24, Color("ff9669"))
	body.add_child(h)
	var l := UIKit.label("这个存档的怪物、解锁的技能、长夜进度、没走完的一夜都会消失，不能找回。", 16, UIKit.TEXT, true)
	l.custom_minimum_size.x = CARD.x - 60
	body.add_child(l)
	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sp)
	var keep := UIKit.button("留着", true, 18)
	keep.pressed.connect(func():
		confirming = -1
		_build())
	body.add_child(keep)
	var tear := UIKit.paper_button("撕掉", "ember", 16)
	tear.pressed.connect(func(): _delete(n))
	body.add_child(tear)
	keep.grab_focus.call_deferred()

func _delete(n: int) -> void:
	Audio.sfx("ui_page")
	confirming = -1
	SaveSlots.delete(n)
	if SaveSlots.current() == n:
		switched.emit(n)     # 删的是正在用的：这个栏位变成空白的新存档，重新进屋
		return
	_build()

func _pick(n: int) -> void:
	Audio.sfx("ui_confirm", -4.0)
	switched.emit(n)

## Esc：先取消删除确认
func cancel() -> bool:
	if confirming >= 0:
		confirming = -1
		_build()
		return true
	return false
