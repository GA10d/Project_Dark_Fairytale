class_name TipLayer
extends CanvasLayer
## 新手引导的界面层（策划案 23 §3、§4）：屏幕左侧一列，上面是第一场战斗的引导员，下面是提示卡。
## 提示卡：第一次遇到某样东西时弹出，看过的记在存档（Profile.tips_seen）。文字都在 res://data/tips.json。
## 用法：每个场景 TipLayer.install(self, 位置)；之后任何地方 TipLayer.tip("push")。
## 设置里关掉"新手提示"时什么都不弹，也不记"看过"。

const DATA := "res://data/tips.json"
const WIDTH := 360.0
const MAX_QUEUE := 2
const AUTO_CLOSE_ACTIONS := 3      # 战斗里做了几次操作以后，开着的提示卡自己收起

static var _data: Dictionary = {}
static var suppress := false       # 引导员在的时候不弹别的卡（不记看过，下次再弹）

var column: VBoxContainer
var coach_box: PanelContainer
var coach_text: RichTextLabel
var coach_step := -1
var coach_steps: Array = []
var card: PanelContainer
var card_id := ""
var queue: Array = []
var actions_since := 0
var _intent_timer: SceneTreeTimer

static func data() -> Dictionary:
	if _data.is_empty(): _data = Profile._load_json(DATA)
	return _data

static func def(id: String) -> Dictionary:
	for t in data().get("tips", []):
		if t.get("id", "") == id: return t
	return {}

## 装进场景（场景切换时随场景一起释放）
static func install(scene: Node, pos: Vector2) -> TipLayer:
	var l := TipLayer.new()
	l.name = "TipLayer"
	scene.add_child(l)
	l.column.position = pos
	return l

static func current() -> TipLayer:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null: return null
	var l = tree.current_scene.get_node_or_null("TipLayer")
	return l as TipLayer

static func enabled() -> bool:
	if Meta.testing and not Meta.force_tips: return false
	return Settings.tips_on() and Meta.profile != null

## 第一次遇到 id：弹提示卡
static func tip(id: String) -> void:
	if not enabled() or suppress or Meta.profile.tip_seen(id) or def(id).is_empty(): return
	var l := current()
	if l == null: return
	l._enqueue(id)

## 战斗里的一次操作（选中、走、出手、结束回合）：推进引导员、到次数收起提示卡
static func note(event: String) -> void:
	var l := current()
	if l: l._note(event)

func _ready() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	column = UIKit.vbox(10)
	column.custom_minimum_size.x = WIDTH
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.theme = UIKit.theme()
	add_child(column)

func _exit_tree() -> void:
	suppress = false

# ---------------------------------------------------------------- 提示卡
func _enqueue(id: String) -> void:
	if id == card_id or queue.has(id): return
	if card == null: _show_card(id)
	elif queue.size() < MAX_QUEUE: queue.append(id)

func _show_card(id: String) -> void:
	var d := def(id)
	card_id = id
	actions_since = 0
	Meta.profile.mark_tip(id)
	Meta.profile.save()
	card = _panel(Color("d9af71"))
	var v := UIKit.vbox(8)
	card.add_child(v)
	var head := UIKit.hbox(10)
	head.add_child(UIKit.icon(str(d.get("icon", "star")), 28, Color("f3cf95")))
	head.add_child(UIKit.label(str(d.get("title", "")), 21, Color("f9d59e")))
	v.add_child(head)
	v.add_child(_rich(str(d.get("text", ""))))
	var row := UIKit.hbox(8, BoxContainer.ALIGNMENT_END)
	var ok := UIKit.button("知道了")
	ok.custom_minimum_size = Vector2(96, 36)
	ok.pressed.connect(close_card)
	row.add_child(ok)
	v.add_child(row)
	column.add_child(card)
	card.modulate.a = 0.0
	card.position.x = -20
	create_tween().tween_property(card, "modulate:a", 1.0, 0.25)
	Audio.sfx("tip_chime", -14.0 + Settings.ui_db())

func close_card() -> void:
	if card == null: return
	var c := card
	card = null
	card_id = ""
	var tw := create_tween()
	tw.tween_property(c, "modulate:a", 0.0, 0.18)
	tw.tween_callback(c.queue_free)
	if queue.size():
		var nxt: String = queue.pop_front()
		get_tree().create_timer(0.25, true, false, true).timeout.connect(func(): if card == null: _show_card(nxt))

func has_card() -> bool:
	return card != null

# ---------------------------------------------------------------- 引导员（第一场战斗）
func start_coach() -> void:
	coach_steps = data().get("coach", [])
	if coach_steps.is_empty(): return
	suppress = true
	coach_box = _panel(Color(0.55, 0.75, 1.0, 0.8))
	var v := UIKit.vbox(8)
	coach_box.add_child(v)
	var head := UIKit.hbox(10)
	head.add_child(UIKit.icon("moth", 26, Color(0.75, 0.88, 1.0)))
	var title := UIKit.label("第一场：怎么打", 19, Color(0.8, 0.9, 1.0))
	title.name = "CoachTitle"
	head.add_child(title)
	v.add_child(head)
	coach_text = _rich("")
	v.add_child(coach_text)
	var row := UIKit.hbox(8, BoxContainer.ALIGNMENT_END)
	var skip := UIKit.button("跳过引导")
	skip.custom_minimum_size = Vector2(110, 34)
	skip.add_theme_font_size_override("font_size", 16)
	skip.pressed.connect(finish_coach)
	row.add_child(skip)
	v.add_child(row)
	column.add_child(coach_box)
	column.move_child(coach_box, 0)
	_coach_goto(0)

func coach_active() -> bool:
	return coach_box != null

func _coach_goto(i: int) -> void:
	coach_step = i
	if i >= coach_steps.size():
		finish_coach()
		return
	var st: Dictionary = coach_steps[i]
	coach_text.text = "[color=#9fb4d8]%d / %d[/color]　%s" % [i + 1, coach_steps.size(), str(st.get("text", ""))]
	var tw := create_tween()
	coach_box.modulate = Color(1.4, 1.4, 1.6)
	tw.tween_property(coach_box, "modulate", Color.WHITE, 0.4)
	if st.get("done", "") == "any":
		# "看敌人意图"这一步：下一次操作或 6 秒后自动往下走
		_intent_timer = get_tree().create_timer(6.0)
		var step_now := i
		_intent_timer.timeout.connect(func(): if coach_step == step_now: _coach_goto(step_now + 1))

func finish_coach() -> void:
	if coach_box == null: return
	coach_box.queue_free()
	coach_box = null
	coach_step = -1
	suppress = false
	if Meta.profile:
		Meta.profile.coach_done = true
		# 引导员已经讲过"敌人意图"，不再单独弹这张卡
		Meta.profile.mark_tip("intent")
		Meta.profile.save()

func _note(event: String) -> void:
	if coach_box and coach_step >= 0:
		# 做到哪一步就算到哪一步：后面步骤的条件先达成，前面的一起算完成
		var order := ["select", "move", "skill", "any", "end_turn"]
		var want: String = coach_steps[coach_step].get("done", "")
		if (want == "any" and event != "select") or event == want:
			_coach_goto(coach_step + 1)
		elif order.find(event) > order.find(want) and event != "select":
			var j := coach_step
			while j < coach_steps.size() and coach_steps[j].get("done", "") != event: j += 1
			_coach_goto(j + 1)
	if card and event != "select":
		actions_since += 1
		if actions_since >= AUTO_CLOSE_ACTIONS: close_card()

# ---------------------------------------------------------------- 小部件
func _panel(border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := HUD.panel_style(0.94, 8, border)
	sb.border_width_left = 3
	sb.content_margin_left = 16; sb.content_margin_right = 14; sb.content_margin_top = 12; sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size.x = WIDTH
	return p

func _rich(bb: String) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(WIDTH - 34, 0)
	r.add_theme_font_size_override("normal_font_size", 17)
	r.add_theme_font_size_override("bold_font_size", 17)
	r.add_theme_color_override("default_color", UIKit.TEXT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.text = bb
	return r
