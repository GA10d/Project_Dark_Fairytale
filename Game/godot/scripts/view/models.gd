class_name Models
extends RefCounted
## 读取 Blender 导出的 low poly 模型（assets/models/*.glb）。没有时用几何体拼一个同名部件的替身，动画代码照样能用。

const DIR := "res://assets/models/"

static func make(model: String) -> Node3D:
	var path := DIR + model + ".glb"
	if ResourceLoader.exists(path):
		var ps = load(path)
		if ps is PackedScene:
			var n: Node3D = ps.instantiate()
			_shadows(n)
			return n
	return _placeholder(model)

static func _shadows(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static func part(root: Node, part_name: String) -> Node3D:
	if root == null: return null
	var r = root.find_child(part_name, true, false)
	return r as Node3D

static func _mat(c: Color, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	if emit > 0.0:
		m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = emit
	return m

static func _box(n: Node3D, nm: String, size: Vector3, pos: Vector3, col: Color, emit := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.material_override = _mat(col, emit)
	mi.name = nm; mi.position = pos
	n.add_child(mi)
	return mi

static func _ball(n: Node3D, nm: String, r: float, pos: Vector3, col: Color, emit := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2; sm.radial_segments = 7; sm.rings = 4
	mi.mesh = sm; mi.material_override = _mat(col, emit)
	mi.name = nm; mi.position = pos
	n.add_child(mi)
	return mi

static var _missing: StandardMaterial3D

## "缺失贴图"：洋红黑格子（故障房的墙、家具、门画）
static func missing_mat(cells := 4.0) -> StandardMaterial3D:
	if _missing and cells == 4.0: return _missing
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, Color(1, 0, 1)); img.set_pixel(1, 1, Color(1, 0, 1))
	img.set_pixel(1, 0, Color(0, 0, 0)); img.set_pixel(0, 1, Color(0, 0, 0))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * cells * 0.5
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if cells == 4.0: _missing = m
	return m

static func _joint(n: Node3D, nm: String, pos: Vector3) -> Node3D:
	var j := Node3D.new(); j.name = nm; j.position = pos
	n.add_child(j)
	return j

static func _placeholder(model: String) -> Node3D:
	var root := Node3D.new()
	root.name = model
	var dark := Color(0.08, 0.07, 0.08)
	match model:
		"fire01":
			var body := _joint(root, "Body", Vector3(0, 0.55, 0))
			_box(body, "Torso", Vector3(0.26, 0.5, 0.18), Vector3(0, 0.15, 0), dark)
			var head := _joint(body, "Head", Vector3(0, 0.48, 0))
			_ball(head, "Skull", 0.13, Vector3(0, 0.08, 0), dark)
			_ball(head, "Eye", 0.035, Vector3(0.05, 0.1, 0.11), Color(1, 0.3, 0.1), 4.0)
			_ball(head, "Eye2", 0.035, Vector3(-0.05, 0.1, 0.11), Color(1, 0.3, 0.1), 4.0)
			var cloak := _joint(body, "Cloak", Vector3(0, 0.38, -0.08))
			_box(cloak, "Wing", Vector3(0.7, 0.85, 0.04), Vector3(0, -0.4, -0.05), Color(0.35, 0.22, 0.13))
			for side in [-1, 1]:
				var arm := _joint(body, "ArmL" if side < 0 else "ArmR", Vector3(0.18 * side, 0.35, 0))
				_box(arm, "A", Vector3(0.07, 0.45, 0.07), Vector3(0, -0.22, 0), dark)
				var leg := _joint(root, "LegL" if side < 0 else "LegR", Vector3(0.08 * side, 0.5, 0))
				_box(leg, "L", Vector3(0.08, 0.5, 0.08), Vector3(0, -0.25, 0), dark)
			var lan := _joint(Models.part(root, "ArmR"), "Lantern", Vector3(0, -0.45, 0.05))
			_box(lan, "Cage", Vector3(0.12, 0.2, 0.12), Vector3(0, -0.12, 0), Color(0.7, 0.55, 0.2))
			_ball(lan, "LanternCore", 0.05, Vector3(0, -0.12, 0), Color(1, 0.45, 0.1), 5.0)
		"poison01":
			var skirt := _joint(root, "Skirt", Vector3(0, 0.4, 0))
			_ball(skirt, "S", 0.42, Vector3.ZERO, Color(0.25, 0.14, 0.22))
			for i in 5:
				var a := TAU * i / 5.0
				var mo := _joint(skirt, "Mouth_%d" % (i + 1), Vector3(sin(a) * 0.4, randf_range(-0.1, 0.15), cos(a) * 0.4))
				_ball(mo, "M", 0.08, Vector3.ZERO, Color(0.6, 0.75, 0.15), 1.0)
			var torso := _joint(root, "Torso", Vector3(0, 0.8, 0))
			var head := _joint(torso, "Head", Vector3(0, 0.2, 0))
			_ball(head, "Hood", 0.17, Vector3(0, 0.1, 0), Color(0.22, 0.12, 0.2))
			_box(head, "Mask", Vector3(0.12, 0.16, 0.05), Vector3(0, 0.08, 0.13), Color(0.85, 0.8, 0.72))
			for side in [-1, 1]:
				var arm := _joint(torso, "ArmL" if side < 0 else "ArmR", Vector3(0.15 * side, 0.1, 0.05))
				_box(arm, "A", Vector3(0.05, 0.35, 0.05), Vector3(0, -0.1, 0.1), Color(0.85, 0.8, 0.72))
		"water01":
			var body := _joint(root, "Body", Vector3(0, 0.35, 0))
			_box(body, "B", Vector3(0.22, 0.6, 0.18), Vector3(0, 0.2, 0), Color(0.5, 0.75, 0.78))
			var head := _joint(body, "Head", Vector3(0, 0.55, 0))
			_ball(head, "Face", 0.1, Vector3(0, 0.05, 0), Color(0.85, 0.92, 0.95))
			_ball(head, "Bell", 0.2, Vector3(0, 0.15, 0), Color(0.3, 0.6, 1.0), 0.6)
			for side in [-1, 1]:
				var arm := _joint(body, "ArmL" if side < 0 else "ArmR", Vector3(0.15 * side, 0.4, 0))
				_box(arm, "A", Vector3(0.1, 0.45, 0.04), Vector3(0, -0.22, 0), Color(0.45, 0.7, 0.8))
			var t := _joint(body, "Tentacles", Vector3(0, 0.5, -0.1))
			_box(t, "T", Vector3(0.2, 0.5, 0.03), Vector3(0, -0.25, -0.05), Color(0.35, 0.6, 0.9))
		"elec01":
			var body := _joint(root, "Body", Vector3(0, 0.3, 0))
			_box(body, "B", Vector3(0.3, 0.32, 0.26), Vector3(0, 0.1, 0), Color(0.55, 0.62, 0.7))
			var head := _joint(body, "Head", Vector3(0, 0.3, 0))
			_box(head, "H", Vector3(0.24, 0.2, 0.22), Vector3(0, 0.08, 0), Color(0.6, 0.66, 0.72))
			_ball(head, "E1", 0.04, Vector3(0.06, 0.1, 0.11), Color(1, 0.95, 0.5), 5.0)
			_ball(head, "E2", 0.04, Vector3(-0.06, 0.1, 0.11), Color(1, 0.95, 0.5), 5.0)
			for side in [-1, 1]:
				var ear := _joint(head, "EarL" if side < 0 else "EarR", Vector3(0.07 * side, 0.18, 0))
				_box(ear, "E", Vector3(0.05, 0.3, 0.04), Vector3(0, 0.15, 0), Color(0.75, 0.42, 0.2))
				var arm := _joint(body, "ArmL" if side < 0 else "ArmR", Vector3(0.18 * side, 0.18, 0))
				_box(arm, "A", Vector3(0.06, 0.2, 0.06), Vector3(0, -0.1, 0), Color(0.55, 0.62, 0.7))
				var leg := _joint(root, "LegL" if side < 0 else "LegR", Vector3(0.08 * side, 0.2, 0))
				_box(leg, "L", Vector3(0.08, 0.2, 0.08), Vector3(0, -0.1, 0), Color(0.55, 0.62, 0.7))
			var key := _joint(body, "Key", Vector3(0, 0.12, -0.15))
			_box(key, "K", Vector3(0.18, 0.08, 0.03), Vector3(0, 0, -0.05), Color(0.85, 0.65, 0.2))
		"crawler", "spitter", "roller", "lamplighter":
			var col: Color = {"crawler": Color(0.5, 0.08, 0.05), "spitter": Color(0.5, 0.9, 0.4), "roller": Color(0.45, 0.32, 0.15), "lamplighter": Color(1, 0.5, 0.1)}[model]
			var body := _joint(root, "Body", Vector3(0, 0.25, 0))
			_ball(body, "B", 0.25 if model != "lamplighter" else 0.18, Vector3(0, 0.05, 0), dark)
			var head := _joint(body, "Head", Vector3(0, 0.12, 0.2))
			_ball(head, "H", 0.12, Vector3.ZERO, dark)
			_ball(head, "Eye", 0.03, Vector3(0.05, 0.03, 0.1), col, 4.0)
			_ball(head, "Eye2", 0.03, Vector3(-0.05, 0.03, 0.1), col, 4.0)
			if model == "roller": _ball(body, "Shell", 0.3, Vector3(0, 0.08, -0.03), Color(0.3, 0.22, 0.12))
			if model == "spitter": _ball(body, "Abdomen", 0.28, Vector3(0, 0.12, -0.3), dark)
			if model == "lamplighter":
				body.position.y = 0.65
				var arm := _joint(body, "ArmR", Vector3(0.15, 0.1, 0))
				var pole := _joint(arm, "Pole", Vector3(0, 0, 0.1))
				_box(pole, "P", Vector3(0.03, 0.03, 0.9), Vector3(0, 0.2, 0.4), Color(0.25, 0.18, 0.1))
				var lan := _joint(pole, "Lantern", Vector3(0, 0.15, 0.85))
				_ball(lan, "LanternCore", 0.06, Vector3(0, -0.1, 0), Color(1, 0.5, 0.1), 5.0)
			for i in 6:
				var a := PI * 0.25 + PI * 0.5 * (i % 3) / 2.0
				var leg := _joint(body, "Leg_%d" % (i + 1), Vector3((0.2 if i < 3 else -0.2), -0.05, 0.15 - 0.15 * (i % 3)))
				_box(leg, "L", Vector3(0.25, 0.03, 0.03), Vector3((0.12 if i < 3 else -0.12), -0.08, 0), dark)
		"globe":
			var base := _joint(root, "Base", Vector3.ZERO)
			_box(base, "W", Vector3(0.5, 0.15, 0.5), Vector3(0, 0.075, 0), Color(0.3, 0.18, 0.1))
			var g := _ball(base, "Glass", 0.32, Vector3(0, 0.45, 0), Color(0.7, 0.85, 1.0, 0.3))
			var gm: StandardMaterial3D = g.material_override
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.roughness = 0.05; gm.metallic_specular = 1.0
			_box(base, "Sleeper", Vector3(0.18, 0.08, 0.1), Vector3(0, 0.25, 0), Color(0.9, 0.85, 0.8), 0.3)
		"cocoon":
			# 蛛丝茧：灰白的丝团挂在几根丝上，里面有东西在发光、在动
			var base := _joint(root, "Base", Vector3.ZERO)
			for i in 4:
				var a := PI * 0.5 * i + 0.4
				var strand := _box(base, "S%d" % i, Vector3(0.02, 0.75, 0.02), Vector3(cos(a) * 0.28, 0.36, sin(a) * 0.28), Color(0.82, 0.8, 0.76))
				strand.rotation = Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35)
			var sac := _joint(base, "Sac", Vector3(0, 0.42, 0))
			var shell := _ball(sac, "Shell", 0.26, Vector3.ZERO, Color(0.86, 0.84, 0.8))
			shell.scale = Vector3(0.9, 1.35, 0.9)
			for i in 5:
				var w := _ball(sac, "W%d" % i, 0.12, Vector3(cos(i * 1.3) * 0.16, -0.18 + 0.09 * i, sin(i * 1.3) * 0.16), Color(0.76, 0.74, 0.7))
				w.scale = Vector3(1.3, 0.55, 1.3)
			_ball(sac, "Core", 0.1, Vector3(0, 0.02, 0.16), Color(0.75, 0.2, 0.15), 2.5)
		"glitch", "glitch_echo":
			# 故障体原形（26 §8）：灰白模方块，头上一个转着的问号和一个小方块
			var body := _joint(root, "Body", Vector3(0, 0.36, 0))
			_box(body, "Cube", Vector3(0.6, 0.6, 0.6), Vector3.ZERO, Color(0.62, 0.62, 0.64))
			var mark := _joint(body, "Mark", Vector3(0, 0.62, 0))
			var q := Label3D.new()
			q.text = "?"
			q.font_size = 96; q.pixel_size = 0.006
			q.modulate = Color(1.0, 0.0, 1.0) if model == "glitch" else Color(0.0, 1.0, 1.0)
			q.outline_modulate = Color(0, 0, 0); q.outline_size = 10
			q.double_sided = true; q.shaded = false
			q.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			mark.add_child(q)
			var bit := _box(mark, "Bit", Vector3(0.14, 0.14, 0.14), Vector3(0.32, -0.12, 0), Color(0.62, 0.62, 0.64))
			bit.rotation = Vector3(0.6, 0.8, 0.0)
		"glitch_boss", "glitch_boss2":
			# 未命名.glb（26 §4）：引擎里默认的那个 T 字姿势灰色小人
			var grey := Color(0.66, 0.66, 0.68)
			var body := _joint(root, "Body", Vector3(0, 0.9, 0))
			_box(body, "Pelvis", Vector3(0.34, 0.16, 0.2), Vector3(0, 0.02, 0), grey)
			_box(body, "Torso", Vector3(0.42, 0.52, 0.22), Vector3(0, 0.36, 0), grey)
			var head := _joint(body, "Head", Vector3(0, 0.66, 0))
			_box(head, "Neck", Vector3(0.09, 0.08, 0.09), Vector3(0, 0.02, 0), grey)
			_ball(head, "Skull", 0.13, Vector3(0, 0.17, 0), grey)
			for sd in [-1, 1]:
				var arm := _joint(body, "ArmL" if sd < 0 else "ArmR", Vector3(0.21 * sd, 0.56, 0))
				_box(arm, "Upper", Vector3(0.32, 0.09, 0.09), Vector3(0.16 * sd, 0, 0), grey)
				_box(arm, "Lower", Vector3(0.3, 0.08, 0.08), Vector3(0.47 * sd, 0, 0), grey)
				_box(arm, "Hand", Vector3(0.1, 0.06, 0.1), Vector3(0.67 * sd, 0, 0), grey)
				var leg := _joint(root, "LegL" if sd < 0 else "LegR", Vector3(0.1 * sd, 0.88, 0))
				_box(leg, "L", Vector3(0.13, 0.84, 0.13), Vector3(0, -0.42, 0), grey)
				_box(leg, "Foot", Vector3(0.13, 0.05, 0.22), Vector3(0, -0.85, 0.04), grey)
		"wb_cube", "wb_tall", "wb_cyl", "wb_ramp", "wb_stack", "wb_missing":
			# 故障房的家具（26 §8）：灰色白模，没贴图
			var wm := FX.smat("glitch", {"strength": 0.0, "grid": 4.0, "base": Color(0.58, 0.58, 0.6)})
			var parts := []
			match model:
				"wb_cube": parts.append(_box(root, "Block", Vector3(0.8, 0.8, 0.8), Vector3(0, 0.4, 0), Color.GRAY))
				"wb_tall": parts.append(_box(root, "Block", Vector3(0.7, 1.6, 0.5), Vector3(0, 0.8, 0), Color.GRAY))
				"wb_stack":
					parts.append(_box(root, "Block", Vector3(0.8, 0.5, 0.8), Vector3(0, 0.25, 0), Color.GRAY))
					var top := _box(root, "Top", Vector3(0.5, 0.45, 0.5), Vector3(0.06, 0.72, -0.04), Color.GRAY)
					top.rotation.y = 0.5
					parts.append(top)
				"wb_cyl":
					var mi := MeshInstance3D.new()
					var cm := CylinderMesh.new(); cm.top_radius = 0.36; cm.bottom_radius = 0.36; cm.height = 1.0; cm.radial_segments = 12
					mi.mesh = cm; mi.position.y = 0.5; mi.name = "Block"
					root.add_child(mi); parts.append(mi)
				"wb_ramp":
					var mi := MeshInstance3D.new()
					var pm := PrismMesh.new(); pm.size = Vector3(0.85, 0.7, 0.85); pm.left_to_right = 0.0
					mi.mesh = pm; mi.position.y = 0.35; mi.name = "Block"
					root.add_child(mi); parts.append(mi)
				"wb_missing":
					var mb := _box(root, "Block", Vector3(0.8, 0.9, 0.8), Vector3(0, 0.45, 0), Color.GRAY)
					mb.material_override = missing_mat()
			for p in parts: p.material_override = wm
		_:
			# 家具替身
			var h: float = {"prop_wardrobe": 1.5, "prop_bed": 0.6, "prop_desk": 0.8, "prop_toybox": 0.55, "prop_blocks": 0.7, "prop_rocking_horse": 0.8}.get(model, 0.8)
			_box(root, "Block", Vector3(0.85, h, 0.85), Vector3(0, h / 2.0, 0), Color(0.22, 0.17, 0.14))
	_shadows(root)
	return root
