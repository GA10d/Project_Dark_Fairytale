extends Node3D
## 安全屋（策划案 12 第 1 节）：孩子的卧室，娃娃屋剖面，和战斗同一套低模、同一个镜头。
## 所有已解锁的怪物各有一个窝，在窝里待机、隔一阵做个小动作；头顶气泡 ! / 新 / 创可贴。
## 陈设就是入口：门 = 出征，书桌上的画本 = 配置技能，床头柜 = 日记。
## 窝和陈设的位置读 res://data/safehouse.json（格子坐标 [列, 行]，行 0 = 北墙）。

const LAYOUT := "res://data/safehouse.json"

var env: Environment            # stage.gd 会来改它
var rig: CamRig
var board: BoardView
var ui: HomeUI
var s: GState
var data: Dictionary
var views := {}                 # kind -> UnitView
var nests := {}                 # kind -> {cell, face, fidget}
var bubbles := {}               # kind -> Label3D
var hotspots: Array = []        # [{id, kind, pos: Vector3, r: float, label}]
var focused := ""
var dawn := false
var lamp_light: OmniLight3D
var radio_light: OmniLight3D
var child_body: Node3D
var t := 0.0
var last_fidget := {}
var test_mode := ""
var title: TitleScreen

func _ready() -> void:
	data = Profile._load_json(LAYOUT)
	dawn = not Meta.last_settle.is_empty()
	_build_world()
	rig = CamRig.new(); add_child(rig)
	board = BoardView.new(); add_child(board)
	board.readable = false      # 安全屋不要战斗的格线、舞台光
	s = GState.new()
	s.w = int(data.get("size", [8, 8])[0]); s.h = int(data.get("size", [8, 8])[1])
	board.setup(s)
	_hide_grid()
	rig.frame_board(s.w, s.h)
	_build_props()
	_place_monsters()
	ui = HomeUI.new(); add_child(ui)
	ui.set_dawn(dawn)
	ui.depart.connect(_on_depart)
	ui.modal_closed.connect(func(): _unfocus(); _refresh_bubbles(); _home_tips())
	TipLayer.install(self, Vector2(24, 92))
	ui.monster_changed.connect(func(_k): _refresh_bubbles())
	var pause_menu := preload("res://scripts/view/pause_menu.gd").new()
	pause_menu.home_mode = true
	add_child(pause_menu)
	pause_menu.shade.theme = UIKit.theme()
	pause_menu.cancel_handler = func() -> bool:
		if title and title.is_open(): return title.cancel()
		if ui.is_modal():
			ui.close_modal(); return true
		if focused != "":
			_unfocus(); return true
		return false
	Audio.play_place("safehouse")
	Audio.set_intensity(0)
	if dawn:
		ui.show_settlement(Meta.last_settle)
		Meta.last_settle = {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--test="): test_mode = a.substr(7)
	if test_mode != "": _run_test.call_deferred()
	elif not Meta.title_done: _show_title()
	elif Meta.can_resume(): _resume_prompt()
	elif not dawn: _home_tips.call_deferred()

## 新手提示（23 §4）：第一次进屋；有技能可以解锁（结算面板关掉以后）
func _home_tips() -> void:
	if (title and title.is_open()) or ui.is_modal(): return
	TipLayer.tip("home_first")
	if Meta.profile.any_pending(): TipLayer.tip("unlock")

## 标题画面（23 §1）：叠在屋子上；进入梦境后显示安全屋自己的界面
func _show_title() -> void:
	ui.root.visible = false
	for k in bubbles: bubbles[k].visible = false     # 头顶的"新""!"等进屋再出现
	title = TitleScreen.new()
	title.home = self
	title.entered.connect(func():
		title = null
		for k in bubbles: bubbles[k].visible = true
		_home_tips.call_deferred()
		ui.root.visible = true
		ui.root.modulate.a = 0.0
		create_tween().tween_property(ui.root, "modulate:a", 1.0, 0.5))
	add_child(title)

## 上一局没走完（退出了游戏）：继续，或者放弃（按"回家"结算）
func _resume_prompt() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.theme = UIKit.theme()
	layer.add_child(shade)
	var p := UIKit.panel(0.95, Color(0.85, 0.7, 0.45, 0.5))
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(-300, -110)
	p.custom_minimum_size = Vector2(600, 220)
	shade.add_child(p)
	var v := UIKit.vbox(16, BoxContainer.ALIGNMENT_CENTER)
	p.add_child(v)
	var t := UIKit.label("上一夜还没结束", 30, Color("faedda"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := UIKit.label("怪物们还在梦里。回到上次离开的地方，还是叫醒它们回家？", 17, UIKit.DIM, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var row := UIKit.hbox(20, BoxContainer.ALIGNMENT_CENTER)
	var go := UIKit.button("继续这一局", true)
	go.pressed.connect(func():
		if not Meta.resume():
			RunSave.clear()
			layer.queue_free())
	row.add_child(go)
	var quit := UIKit.button("放弃，回家")
	quit.pressed.connect(func():
		if Meta.resume_for_abandon(): Meta.end_run("abandon")
		else: RunSave.clear()
		layer.queue_free())
	row.add_child(quit)
	v.add_child(row)

# ---------------------------------------------------------------- 世界
func _build_world() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.013, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for i in 7: env.set_glow_level(i, i in [1, 2, 3, 4])
	env.ssao_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_albedo = Color(0.55, 0.6, 0.85)
	env.volumetric_fog_anisotropy = 0.5
	env.volumetric_fog_length = 40.0
	env.adjustment_enabled = true
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.7, 1.0)
	moon.light_energy = 0.75
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-48, -35, 0)
	add_child(moon)

## 两态光照：夜（夜灯暖光 + 窗外冷光）、破晓（窗外灰蓝转暖，夜灯仍然亮着）
func _apply_light() -> void:
	if dawn:
		env.ambient_light_color = Color("d8c2b4")
		env.ambient_light_energy = 0.62
		env.background_color = Color("2a2230")
		var sun := DirectionalLight3D.new()
		sun.light_color = Color("ffb27a")
		sun.light_energy = 0.55
		sun.shadow_enabled = true
		add_child(sun)
		sun.look_at_from_position(Vector3(-6, 3, 1), Vector3(1, 0, 0.3))
	else:
		env.ambient_light_energy = 0.42

func _hide_grid() -> void:
	for mi in board.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader == preload("res://night/floor.gdshader"):
			(m as ShaderMaterial).set_shader_parameter("show_grid", 0.0)

func cell_pos(c: Vector2i, y := 0.0) -> Vector3:
	return board.cell_pos(c, y)

static func _cell(v) -> Vector2i:
	return Vector2i(int(v[0]), int(v[1]))

func _mat(c: Color, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m

func _mesh(mesh: Mesh, pos: Vector3, col: Color, emit := 0.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _mat(col, emit)
	(parent if parent else self).add_child(mi)
	return mi

func _boxm(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = size; return b

func _cyl(r_top: float, r_bot: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = r_top; c.bottom_radius = r_bot; c.height = h; return c

func _glb_or_model(model: String) -> Node3D:
	if not model.begins_with("prop_") and ResourceLoader.exists("res://night/" + model + ".glb"):
		return (load("res://night/" + model + ".glb") as PackedScene).instantiate()
	return Models.make(model)

# ---------------------------------------------------------------- 陈设
func _build_props() -> void:
	_apply_light()
	var half := s.w * 0.5
	for p in data.get("props", []):
		var id: String = p["id"]
		var c := _cell(p.get("cell", [0, 0]))
		var base := cell_pos(c)
		match id:
			"bed":
				var bed := Models.make("prop_bed")
				bed.scale = Vector3(1.8, 1.43, 1.89)
				bed.position = base + Vector3(-.285, 0, -.397)
				add_child(bed)
				_child_on_bed(bed)
			"nightstand":
				_mesh(_boxm(Vector3(.62, .5, .5)), base + Vector3(0, .25, -.18), Color("4a3328"))
				_mesh(_boxm(Vector3(.5, .14, .02)), base + Vector3(0, .3, .075), Color("6b4a36"))
				_mesh(_boxm(Vector3(.08, .03, .02)), base + Vector3(0, .3, .09), Color("c9a46a"), 0.4)
				_mesh(_cyl(.05, .09, .26), base + Vector3(0, .63, -.2), Color("7a6656"))
				_mesh(_cyl(.11, .17, .2), base + Vector3(0, .84, -.2), Color("ffc27a"), 2.2)
				lamp_light = OmniLight3D.new()
				lamp_light.light_color = Color(1.0, 0.66, 0.32)
				lamp_light.light_energy = 2.4
				lamp_light.omni_range = 4.6
				lamp_light.shadow_enabled = true
				lamp_light.position = base + Vector3(0, .95, -.1)
				add_child(lamp_light)
				hotspots.append({"id": "diary", "pos": base + Vector3(0, .35, 0), "r": 46.0, "label": "床头柜的抽屉：日记"})
			"desk":
				var desk := Models.make("prop_desk")
				desk.position = base
				desk.rotation.y = PI * 0.5
				add_child(desk)
				var book := _mesh(_boxm(Vector3(.34, .05, .26)), base + Vector3(0.05, .78, 0), Color("b04a3a"))
				book.rotation.y = 0.3
				_mesh(_boxm(Vector3(.32, .055, .24)), base + Vector3(0.05, .78, 0) + Vector3(0, .003, 0), Color("efe3c8"), 0.0, book).position = Vector3(0.01, .004, 0)
				hotspots.append({"id": "archive", "pos": base + Vector3(0, .75, 0), "r": 52.0, "label": "书桌上的画本：配置技能"})
			"door":
				var x := cell_pos(c).x
				var z := -half - 0.02
				_mesh(_boxm(Vector3(1.0, 2.05, .08)), Vector3(x, 1.02, z), Color("3b2a22"))
				_mesh(_boxm(Vector3(.84, 1.9, .05)), Vector3(x, 1.0, z + .04), Color("5a4032"))
				_mesh(_boxm(Vector3(.06, .06, .06)), Vector3(x + .3, 1.0, z + .1), Color("d9af71"), 0.6)
				# 门缝透出走廊的光
				_mesh(_boxm(Vector3(.86, .02, .12)), Vector3(x, .01, z + .08), Color(1.0, 0.78, 0.45), 3.0 if not dawn else 1.0)
				hotspots.append({"id": "door", "pos": Vector3(x, 1.1, z + .1), "r": 70.0, "label": "出征"})
			"crayon_wall":
				var x0 := cell_pos(c).x
				var kinds := Meta.profile.kinds()
				var n := int(p.get("frames", 6))
				for i in n:
					var fx := x0 + (i % 3) * .5 - .25
					var fy := 1.75 - floori(i / 3.0) * .55
					var frame := _mesh(_boxm(Vector3(.4, .42, .02)), Vector3(fx, fy, -half - 0.01), Color("c9a46a"))
					var paper := Color("efe6d2") if i < kinds.size() else Color("2a2a33")
					_mesh(_boxm(Vector3(.34, .36, .01)), Vector3(0, 0, .012), paper, 0.15 if i < kinds.size() else 0.0, frame)
					if i < kinds.size():
						var col: Color = UnitView.ELEM_COL.get(kinds[i], Color.WHITE)
						var blob := _mesh(SphereMesh.new(), Vector3(0, -.02, .02), col, 0.3, frame)
						blob.scale = Vector3(.16, .2, .01)
			"basin":
				_mesh(_cyl(.3, .2, .16), base + Vector3(0, .08, 0), Color("dfe6ea"))
				_mesh(_cyl(.26, .26, .01), base + Vector3(0, .15, 0), Color(0.3, 0.55, 0.8), 0.5)
			"radio":
				_mesh(_boxm(Vector3(.56, .36, .3)), base + Vector3(0, .18, -.2), Color("6a4b33"))
				_mesh(_boxm(Vector3(.3, .2, .01)), base + Vector3(-.06, .2, -.045), Color("c9a46a"), 0.1)
				_mesh(_cyl(.05, .05, .02), base + Vector3(.17, .22, -.045), Color(1.0, 0.85, 0.4), 1.6).rotation.x = PI * 0.5
				radio_light = OmniLight3D.new()
				radio_light.light_color = Color(1.0, 0.85, 0.5)
				radio_light.light_energy = 0.5
				radio_light.omni_range = 1.6
				radio_light.position = base + Vector3(0, .35, 0)
				add_child(radio_light)
				_mesh(_boxm(Vector3(.14, .2, .02)), Vector3(half - .02, .3, base.z), Color("e8e2d6")).rotation.y = PI * 0.5
			"toybox":
				var tb := Models.make("prop_toybox")
				tb.position = base
				tb.rotation.y = -PI * 0.5
				add_child(tb)
				hotspots.append({"id": "toybox", "pos": base + Vector3(0, .4, 0), "r": 44.0, "label": "玩具箱（以后开放：开局遗物）"})
			_:
				var n2 := _glb_or_model(str(p.get("model", id)))
				n2.position = base
				n2.rotation.y = deg_to_rad(float(p.get("rot", 0)))
				add_child(n2)
	_build_stars()

## 长夜（32 §4）：北墙上的夜光星星，通关过几级贴几颗（普通难度的第一次通关算第 1 颗），熬过最高一级再挂一个月亮。
## 位置是固定的散点（每颗星的位置不随数量变），颜色是夜光贴纸的黄绿色
const STAR_SPOTS := [[0.12, 0.35], [0.3, 0.75], [0.46, 0.2], [0.62, 0.62], [0.8, 0.3], [0.95, 0.8], [0.05, 0.9],
	[0.22, 0.05], [0.4, 0.95], [0.55, 0.42], [0.72, 0.05], [0.88, 0.58], [0.98, 0.15]]

func _build_stars() -> void:
	var cfg: Dictionary = data.get("night_stars", {})
	var top := Meta.profile.asc_top if Meta.profile else -1
	if cfg.is_empty() or top < 0: return
	var x0 := cell_pos(_cell(cfg.get("from", [0, 0]))).x - 0.35
	var x1 := cell_pos(_cell(cfg.get("to", [2, 0]))).x + 0.35
	var ys: Array = cfg.get("y", [1.45, 2.35])
	var z := -s.w * 0.5 + 0.02
	var n := mini(top + 1, STAR_SPOTS.size())
	var glow := Color(0.82, 1.0, 0.62) if not dawn else Color(0.85, 0.9, 0.7)
	for i in n:
		var sp := Sprite3D.new()
		sp.texture = Icons.tex("star", 1.0)
		sp.pixel_size = 0.0034 if i > 0 else 0.0046
		sp.shaded = false
		sp.modulate = glow * Color(1.15, 1.15, 1.15, 1.0) if not dawn else glow
		sp.position = Vector3(lerpf(x0, x1, STAR_SPOTS[i][0]), lerpf(float(ys[0]), float(ys[1]), STAR_SPOTS[i][1]), z)
		sp.rotation.z = deg_to_rad(float((i * 37) % 50 - 25))
		add_child(sp)
	if top >= Ascension.max_level():
		var moon := Sprite3D.new()
		moon.texture = Icons.tex("moon", 1.0)
		moon.pixel_size = 0.007
		moon.shaded = false
		moon.modulate = Color(1.0, 0.95, 0.7) * Color(1.8, 1.8, 1.8, 1.0)
		moon.position = Vector3(lerpf(x0, x1, 0.5), float(ys[1]) + 0.12, z)
		add_child(moon)
	var label := "墙上的夜光星星：第一次天亮" if top == 0 else "墙上的夜光星星：熬过了长夜 %d" % top
	hotspots.append({"id": "stars", "pos": Vector3(lerpf(x0, x1, 0.5), lerpf(float(ys[0]), float(ys[1]), 0.5), z), "r": 60.0, "label": label})

## 孩子：床上被子下的一个轮廓，永远不露脸；呼吸起伏 4 秒一次
func _child_on_bed(bed: Node3D) -> void:
	# 按床的包围盒放：床面中间偏床尾（床头朝北）
	var box := AABB()
	var first := true
	for mi in bed.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var o: Array = data.get("child_offset", [0.0, -0.12, 0.15])
	child_body = Node3D.new()
	var top := box.get_center() + Vector3(0, box.size.y * 0.5, 0)
	child_body.position = top + Vector3(float(o[0]), float(o[1]), float(o[2]))
	add_child(child_body)
	var lump := CapsuleMesh.new()
	lump.radius = .26; lump.height = 1.05
	var mi := _mesh(lump, Vector3.ZERO, Color("4f5d86"), 0.0, child_body)
	mi.rotation.x = PI * 0.5
	mi.scale = Vector3(1.0, 1.0, 0.55)
	var head := SphereMesh.new()
	head.radius = .17; head.height = .3
	_mesh(head, Vector3(0, -.02, -.55), Color("4a5680"), 0.0, child_body)

# ---------------------------------------------------------------- 怪物
func _place_monsters() -> void:
	var free_cells: Array = data.get("free_nest_cells", []).duplicate()
	var nest_by_kind := {}
	for n in data.get("nests", []): nest_by_kind[n["unit"]] = n
	for k in Meta.profile.kinds():
		var n: Dictionary = nest_by_kind.get(k, {})
		var c: Vector2i
		if n.is_empty():
			if free_cells.is_empty(): continue
			c = _cell(free_cells.pop_front())
			n = {"cell": [c.x, c.y], "face": [c.x, c.y + 1], "fidget": ""}
		c = _cell(n["cell"])
		var u := s.add_unit(k, "hero", c)
		var v := UnitView.new()
		add_child(v)
		v.setup(u, rig.cam)
		v.position = cell_pos(c)
		# 家里不显示血条和脚下的格子
		if v.status_root: v.status_root.visible = false
		for ch in v.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is PlaneMesh: ch.visible = false
		var f := _cell(n.get("face", [c.x, c.y + 1]))
		v.face_point(cell_pos(f))
		views[k] = v
		nests[k] = {"cell": c, "face": f, "fidget": str(n.get("fidget", "")), "target": _cell(n.get("target", n.get("face", [c.x, c.y + 1])))}
		last_fidget[k] = randf_range(2.0, 10.0)
		var b := Label3D.new()
		b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		b.font_size = 72
		b.outline_size = 14
		b.pixel_size = 0.006
		b.no_depth_test = true
		b.position = Vector3(0, UnitView.HEIGHT.get(k, 1.3) + 0.45, 0)
		v.add_child(b)
		bubbles[k] = b
		hotspots.append({"id": "monster", "kind": k, "pos": v.position + Vector3(0, UnitView.HEIGHT.get(k, 1.3) * 0.55, 0), "r": 60.0})
	_refresh_bubbles()

func _refresh_bubbles() -> void:
	for k in bubbles:
		var b: Label3D = bubbles[k]
		match Meta.profile.bubble(k):
			"unlock": b.text = "!"; b.modulate = Color(1.0, 0.82, 0.35)
			"new": b.text = "新"; b.modulate = Color(0.75, 0.95, 1.0)
			"hurt": b.text = "✚"; b.modulate = Color(1.0, 0.55, 0.55)
			_: b.text = ""

func _process(delta: float) -> void:
	t += delta
	if child_body:
		child_body.scale = Vector3(1.0, 1.0 + 0.045 * sin(t * TAU / 4.0), 1.0)
	if lamp_light: lamp_light.light_energy = (2.4 if not dawn else 1.4) + 0.08 * sin(t * 3.1)
	for k in bubbles:
		var b: Label3D = bubbles[k]
		b.position.y = UnitView.HEIGHT.get(k, 1.3) + 0.45 + 0.05 * sin(t * 3.0 + k.length())
	if test_mode != "": return
	for k in last_fidget.keys():
		last_fidget[k] -= delta
		if last_fidget[k] <= 0.0:
			var lo: Array = data.get("fidget_interval", [8, 20])
			last_fidget[k] = randf_range(float(lo[0]), float(lo[1]))
			if k != focused: fidget(k)

## 小动作 A（第 1.5 节）：每只都和窝里的道具有接触
func fidget(kind: String) -> void:
	var v: UnitView = views.get(kind)
	if v == null or v.busy: return
	var n: Dictionary = nests[kind]
	var tgt := cell_pos(n["target"], 0.5)
	match n["fidget"]:
		"tap_lamp":
			# 用指尖拨一下夜灯灯罩，灯光晃一下，落下一点鳞粉
			v.face_point(tgt)
			await v.cast_pose(0.3)
			if lamp_light:
				var tw := create_tween()
				tw.tween_property(lamp_light, "light_energy", 0.6, 0.12)
				tw.tween_property(lamp_light, "light_energy", 3.6, 0.18)
				tw.tween_property(lamp_light, "light_energy", 2.4, 0.4)
			_puff(cell_pos(n["target"], 0.9), Color(1.0, 0.75, 0.4))
		"shush":
			# 从床底伸出一根手指，朝门的方向比"嘘"
			v.face_point(tgt)
			await v.cast_pose(0.35)
			await get_tree().create_timer(0.9).timeout
		"catch_drip":
			# 伸触须接住一滴从窗缝落下的水
			v.face_point(tgt)
			_drip(cell_pos(n["target"], 1.6), cell_pos(n["target"], 0.2))
			await get_tree().create_timer(0.45).timeout
			await v.cast_pose(0.25)
		"radio":
			# 收音机冒出一阵雪花声，它把长耳贴上去听
			v.face_point(tgt)
			if radio_light:
				var tw2 := create_tween()
				for i in 5:
					tw2.tween_property(radio_light, "light_energy", 1.6 if i % 2 == 0 else 0.2, 0.07)
				tw2.tween_property(radio_light, "light_energy", 0.5, 0.2)
			v.flash(Color(1, 0.95, 0.5), 0.2, 0.5)
			await v.cast_pose(0.3)
		"shake_snow":
			# 冰柜雪人：抖一抖，身上落下一圈雪（策划案 20 §3）
			v.face_point(tgt)
			for i in 3:
				_puff(v.position + Vector3(randf_range(-.3, .3), 1.0, randf_range(-.3, .3)), Color(0.85, 0.95, 1.0))
			v.flash(Color(0.8, 0.92, 1.0), 0.25, 0.4)
			await v.cast_pose(0.2)
		"drip_wax":
			# 烛泪：低头，一滴蜡落到地板上凝住
			v.face_point(tgt)
			await v.cast_pose(0.35)
			_drip(v.position + Vector3(0.15, 0.9, 0.1), v.position + Vector3(0.25, 0.02, 0.2), Color(1.0, 0.85, 0.6))
		"sip_drop":
			# 种子娃娃：抬手接一滴洗手盆里溅出来的水，头顶的芽晃一下（策划案 20 §3）
			v.face_point(tgt)
			_drip(cell_pos(n["target"], 1.0), v.position + Vector3(0, 0.95, 0), Color(0.5, 0.8, 1.0))
			await get_tree().create_timer(0.45).timeout
			v.flash(Color(0.6, 1.0, 0.6), 0.2, 0.4)
			await v.cast_pose(0.25)
		"spin_dust":
			# 纸风车：叶片转起来，墙角吹起一小团灰
			v.face_point(tgt)
			await v.cast_pose(0.2)
			for i in 3:
				_puff(cell_pos(n["target"], 0.15) + Vector3(randf_range(-.25, .25), 0, randf_range(-.25, .25)), Color(0.7, 0.68, 0.66))
		"steam_spin":
			# 铁皮小火车：冒一口白汽，在积木旁边原地转一圈（策划案 20 §3）
			v.face_point(tgt)
			for i in 2:
				_puff(v.position + Vector3(0, 0.75 + i * 0.2, 0), Color(0.95, 0.95, 0.95))
			await get_tree().create_timer(0.3).timeout
			var tw := create_tween()
			tw.tween_property(v.model, "rotation:y", v.model.rotation.y + TAU, 0.9).set_trans(Tween.TRANS_SINE)
			await tw.finished
		"blow_bubble":
			# 泡泡：对着洗手盆吹出一个小泡泡，飘一会儿破掉
			v.face_point(tgt)
			await v.cast_pose(0.2)
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new(); sm.radius = 0.09; sm.height = 0.18
			mi.mesh = sm
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.85, 0.93, 1.0, 0.4); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.02; m.rim_enabled = true; m.rim = 1.0
			mi.material_override = m
			add_child(mi)
			var p0 := v.position + Vector3(0, 0.6, 0)
			mi.position = p0
			var tw := create_tween()
			tw.tween_property(mi, "position", p0.lerp(tgt, 0.5) + Vector3(0, 0.7, 0), 1.6).set_trans(Tween.TRANS_SINE)
			await tw.finished
			_puff(mi.position, Color(0.85, 0.93, 1.0))
			mi.queue_free()
		"peek_pillow":
			# 牙仙：飞到床头掀一下枕头角，看看底下有没有牙，掉出一点金光（策划案 20 §3）
			v.face_point(tgt)
			var home := v.position
			var tw := create_tween()
			tw.tween_property(v, "position", home.lerp(tgt, 0.55) + Vector3(0, 0.35, 0), 0.6).set_trans(Tween.TRANS_SINE)
			await tw.finished
			await v.cast_pose(0.2)
			_puff(cell_pos(n["target"], 0.7), Color(1.0, 0.85, 0.4))
			await get_tree().create_timer(0.4).timeout
			var tw2 := create_tween()
			tw2.tween_property(v, "position", home, 0.6).set_trans(Tween.TRANS_SINE)
			await tw2.finished
		"pull_stuffing":
			# 缝线布偶：从玩具箱缝里扯出一团棉花，塞回自己身上的破口
			v.face_point(tgt)
			await v.cast_pose(0.3)
			_puff(cell_pos(n["target"], 0.45), Color(0.95, 0.93, 0.88))
			await get_tree().create_timer(0.5).timeout
			_puff(v.position + Vector3(0, 0.45, 0), Color(0.95, 0.93, 0.88))
		_:
			await v.cast_pose(0.3)
	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(v):
		await v.relax(0.4)
		v.face_point(cell_pos(n["face"]))

func _puff(p: Vector3, col: Color) -> void:
	var fx := FX.particles({"amount": 18, "life": 1.6, "box": Vector3(.2, .1, .2), "dir": Vector3(0, -1, 0), "spread": 40.0,
		"v0": 0.05, "v1": 0.2, "s0": 0.01, "s1": 0.025, "colors": [Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)], "mat": FX.glow_mat(col, 2.0)})
	fx.position = p
	fx.one_shot = true
	fx.emitting = true
	add_child(fx)
	get_tree().create_timer(2.5).timeout.connect(fx.queue_free)

func _drip(from: Vector3, to: Vector3, col := Color(0.5, 0.8, 1.0)) -> void:
	var d := _mesh(SphereMesh.new(), from, col, 1.2)
	d.scale = Vector3.ONE * 0.06
	var tw := create_tween()
	tw.tween_property(d, "position", to, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(d.queue_free)

# ---------------------------------------------------------------- 输入
func _pick(sp: Vector2) -> Dictionary:
	var best := {}
	var best_d := INF
	for h in hotspots:
		if rig.cam.is_position_behind(h["pos"]): continue
		var d := rig.cam.unproject_position(h["pos"]).distance_to(sp)
		if d < h["r"] and d < best_d:
			best = h; best_d = d
	return best

func _unhandled_input(e: InputEvent) -> void:
	if ui == null or ui.is_modal(): return
	if e is InputEventMouseMotion:
		var h := _pick(e.position)
		var txt := ""
		if not h.is_empty():
			txt = ui.member_line(h["kind"]) if h["id"] == "monster" else h.get("label", "")
		ui.show_hover(txt, e.position)
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if txt != "" else Input.CURSOR_ARROW)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		activate(_pick(e.position))
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		_unfocus()

func activate(h: Dictionary) -> void:
	ui.show_hover("", Vector2.ZERO)
	match h.get("id", ""):
		"": _unfocus()
		"door": _unfocus(); ui.open_sortie()
		"archive": _unfocus(); ui.open_archive(focused if focused != "" else Meta.profile.kinds()[0])
		"diary": _unfocus(); ui.open_diary()
		"toybox": Audio.sfx("ui_deny", -6.0)
		"stars": Audio.sfx("ui_click", -6.0)
		"monster": focus_monster(h["kind"])

func focus_monster(kind: String) -> void:
	Audio.sfx("ui_click", -4.0)
	focused = kind
	var v: UnitView = views[kind]
	bubbles[kind].visible = false
	v.face_point(rig.cam.global_position * Vector3(1, 0, 1))
	rig.focus(v.position + Vector3(0, 0.55, 0), 5.2, 0.4, -24.0)
	match Meta.profile.bubble(kind):
		"unlock": ui.open_ceremony(kind, Callable())
		"new": ui.open_intro(kind)
		_: ui.show_monster(kind)

func _unfocus() -> void:
	if ui: ui.close_card()
	if focused == "": return
	var k := focused
	focused = ""
	if bubbles.has(k): bubbles[k].visible = true
	if views.has(k): views[k].face_point(cell_pos(nests[k]["face"]))
	rig.restore(0.4)

# ---------------------------------------------------------------- 出发
func _on_depart(team: Array, loadouts: Dictionary) -> void:
	Meta.start_run(team, loadouts)
	# 夜灯调暗一档，怪物从窝走到门口出门
	if lamp_light: create_tween().tween_property(lamp_light, "light_energy", 1.2, 0.6)
	var door := Vector2i(int(data.get("door_cell", [5, 0])[0]), int(data.get("door_cell", [5, 0])[1]))
	for k in team:
		var v: UnitView = views.get(k)
		if v == null: continue
		var path := [nests[k]["cell"]] + _path_to(nests[k]["cell"], door)
		v.walk(path.map(func(c): return cell_pos(c)), 0.16)
		await get_tree().create_timer(0.25).timeout
	await get_tree().create_timer(1.6 if test_mode == "" else 0.1).timeout
	get_tree().change_scene_to_file(Meta.RUN)

## 去门口的简单路线（不穿过家具：先走到第 2 行，再横着走，最后上去）
func _path_to(a: Vector2i, b: Vector2i) -> Array:
	var out := []
	var c := a
	var lane := int(data.get("walk_row", 2))
	while c.y != lane:
		c.y += 1 if lane > c.y else -1; out.append(c)
	while c.x != b.x:
		c.x += 1 if b.x > c.x else -1; out.append(c)
	while c.y != b.y:
		c.y += 1 if b.y > c.y else -1; out.append(c)
	return out

# ---------------------------------------------------------------- 自测（命令行 -- --test=xxx）
func _run_test() -> void:
	await get_tree().create_timer(2.0).timeout
	var dir := ProjectSettings.globalize_path("res://").path_join("../_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	for step in test_mode.split(","):
		var a := step.split(":")
		match a[0]:
			"shot": await _shot(dir, a[1])
			"wait": await get_tree().create_timer(float(a[1])).timeout
			"fidget": for k in views: fidget(k)
			"focus": focus_monster(a[1]); await get_tree().create_timer(0.6).timeout
			"door": activate({"id": "door"}); await get_tree().create_timer(0.4).timeout
			"archive": activate({"id": "archive"}); await get_tree().create_timer(0.4).timeout
			"diary": activate({"id": "diary"}); await get_tree().create_timer(0.4).timeout
			"close": ui.close_modal(); _unfocus(); await get_tree().create_timer(0.5).timeout
			"title":
				Meta.title_done = false; _show_title(); await get_tree().create_timer(1.2).timeout
			"title_enter":
				if title: await title.enter()
				await get_tree().create_timer(0.6).timeout
			"title_settings":
				if title: title._open_settings(); await get_tree().create_timer(0.3).timeout
			"title_help":
				if title: title._open_help(); await get_tree().create_timer(0.3).timeout
			"title_slots":
				if title: title._open_slots(); await get_tree().create_timer(1.0).timeout
			"slot_pick":        # 换到栏位 N（会重新载入安全屋，测试步骤从头再跑一次，所以已经在 N 上时跳过）
				if title and SaveSlots.current() != int(a[1]): title.switch_slot(int(a[1])); await get_tree().create_timer(5.0).timeout
			"slot_confirm":      # 存档页：在第 N 个栏位上点"删除"（出确认）
				if title and title.slots: title.slots.confirming = int(a[1]); title.slots._build(); await get_tree().create_timer(0.4).timeout
			"tip":
				TipLayer.tip(a[1]); await get_tree().create_timer(0.5).timeout
			"reset_tips":
				Meta.profile.reset_tips()
			"title_credits":
				if title: title._open_credits(); await get_tree().create_timer(0.3).timeout
			"title_back":
				if title: title._close_sub(); await get_tree().create_timer(0.3).timeout
			"dawn":
				# 假装刚回家：破晓光照 + 结算栏
				dawn = true; _apply_light(); ui.set_dawn(true)
				ui.show_settlement({"result": "be", "room1_cleared": true, "members": {"fire01": {"sortie": true, "unlocks": 2, "epilogues": 0}, "water01": {"sortie": true, "unlocks": 1, "epilogues": 0}, "poison01": {"sortie": false, "unlocks": 0, "epilogues": 0}}})
				await get_tree().create_timer(0.5).timeout
			"dawn_asc":
				# 假装刚用长夜通关回家：结算栏里的长夜奖励（32）
				dawn = true; _apply_light(); ui.set_dawn(true)
				ui.show_settlement({"result": "clear", "room1_cleared": true, "members": {"fire01": {"sortie": true, "unlocks": 1, "epilogues": 0}, "water01": {"sortie": true, "unlocks": 1, "epilogues": 0}},
					"asc": {"level": 4, "first": true, "unlocked": 5, "rewards": Ascension.reward_lines(4), "best": ["fire01", "water01"]}})
				await get_tree().create_timer(0.5).timeout
			"dawn_prog":
				# 假装刚回家：梦里新出现了风（渐进解锁，34）
				dawn = true; _apply_light(); ui.set_dawn(true)
				ui.show_settlement({"result": "be", "room1_cleared": true, "members": {"fire01": {"sortie": true, "unlocks": 1, "epilogues": 0}, "water01": {"sortie": true, "unlocks": 1, "epilogues": 0}},
					"progress": Progression.settle_info([], ["风"], 2)})
				await get_tree().create_timer(0.5).timeout
			"nights":
				Meta.profile.nights = int(a[1])
			"grant":
				# 假装刚出征回来：给 a[1] 待领取的解锁 a[2] 次
				Meta.profile.member(a[1])["pending_unlocks"] += int(a[2]); _refresh_bubbles()
			"features":
				Profile.DB["features"] = ["待实现"]
			"read_all":
				for k in Meta.profile.kinds(): Meta.profile.member(k)["lore"]["intro_read"] = true
				_refresh_bubbles()
			"hover":
				ui._hover_skill(a[1], a[2]); await get_tree().create_timer(0.2).timeout
			"chip":
				# 按名字点一个控件（出征检查的小药丸按钮：chip_heart / chip_react / chip_warn / chip_dream）
				var n := ui.root.find_child(a[1], true, false)
				if n is BaseButton: n.pressed.emit()
				else: push_error("找不到控件 " + a[1])
				await get_tree().create_timer(0.4).timeout
			"press":
				# 按界面上第一个文字等于 a[1] 的按钮
				var b := _find_button(ui.root, a[1])
				if b == null: push_error("找不到按钮 " + a[1])
				else: b.pressed.emit()
				await get_tree().create_timer(0.4).timeout
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()

func _find_button(n: Node, txt: String) -> Button:
	if n is Button and (n as Button).text == txt and (n as Button).is_visible_in_tree(): return n
	for c in n.get_children():
		var r := _find_button(c, txt)
		if r: return r
	return null

func _shot(dir: String, nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(nm + ".png"))
	print("SHOT ", nm)
