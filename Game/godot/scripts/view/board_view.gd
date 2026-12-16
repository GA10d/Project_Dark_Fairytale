class_name BoardView
extends Node3D
## 棋盘画面：连续地板、家具、特殊地形（草、火焰、水洼、毒池、雾、乌云、荆棘）、格子标记。

const TILE := 1.0

var pointer := Vector2i(-99,-99)
var s: GState
var terrain := {}     # cell -> Node3D
var props := {}       # cell -> Node3D
var marks := {}       # layer -> Array[MeshInstance3D]
var mark_pool: Array = []
var fire_sounds := 0
var labels := {}      # layer -> Array[Node3D]

func setup(state: GState) -> void:
	s = state
	for c in get_children(): c.queue_free()
	terrain.clear(); props.clear(); marks.clear(); mark_pool.clear(); labels.clear()
	fire_sounds = 0
	_build_tiles()
	for c in s.props: _add_prop(c, s.props[c])
	for c in s.ground: set_ground(c, s.ground[c], false)

func cell_pos(c: Vector2i, y := 0.0) -> Vector3:
	return Vector3((c.x - s.w / 2.0 + 0.5) * TILE, y, (c.y - s.h / 2.0 + 0.5) * TILE)

func world_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / TILE + s.w / 2.0), floori(p.z / TILE + s.h / 2.0))

# ---------------------------------------------------------------- 格子与家具
func _build_tiles() -> void:
	var stage := preload("res://night/stage.gd").new()
	add_child(stage)
	stage.build(s.w)
	# 漂浮灰尘
	var dust := FX.particles({"amount": 90, "life": 9.0, "box": Vector3(s.w * 0.6, 1.6, s.h * 0.6), "dir": Vector3(0.3, 0.2, 0.1),
		"spread": 180.0, "v0": 0.02, "v1": 0.08, "s0": 0.012, "s1": 0.03, "turb": 0.3,
		"colors": [Color(1, 1, 1, 0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)], "mat": FX.glow_mat(Color(0.7, 0.75, 1.0), 1.2)})
	dust.position = Vector3(0, 1.6, 0)
	dust.preprocess = 8.0
	add_child(dust)

func _add_prop(c: Vector2i, model: String) -> void:
	var n := preload("res://night/props.gd").place(s.w,c,model,cell_pos(c))
	add_child(n)
	props[c] = n

# ---------------------------------------------------------------- 地形
func set_ground(c: Vector2i, gname: String, animate := true) -> void:
	var old: Node3D = terrain.get(c)
	if old:
		terrain.erase(c)
		if old.has_meta("pool"):
			old.visible = false
			old.queue_free()
			_shore(c)
		else:
			_retire(old, animate)
	if gname == "": return
	var n := _make_ground(gname, c)
	if n == null: return
	n.position = cell_pos(c)
	add_child(n)
	terrain[c] = n
	if n.has_meta("pool"):
		_shore(c)
		if animate: ripple(c)
		return
	if animate:
		n.scale = Vector3(0.2, 0.2, 0.2)
		var tw := n.create_tween()
		tw.tween_property(n, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _retire(n: Node3D, animate: bool) -> void:
	if not animate:
		n.queue_free(); return
	for p in n.find_children("*", "GPUParticles3D", true, false):
		p.emitting = false
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3(1.0, 0.05, 1.0), 0.5).set_ease(Tween.EASE_IN)
	tw.tween_interval(1.5)
	tw.tween_callback(n.queue_free)

func _make_ground(gname: String, c: Vector2i) -> Node3D:
	match gname:
		"低草": return _grass(48, 0.157, Color(0.05, 0.1, 0.04), Color(0.65, 0.71, 0.36))
		"高草": return _grass(74, 0.44, Color(0.02, 0.06, 0.03), Color(0.44, 0.61, 0.32))
		"火焰": return _fire()
		"水洼": return _liquid(Color(0.02, 0.05, 0.08), Color(0.1, 0.27, 0.38), Color(0, 0, 0))
		"毒池": return _poison_pool()
		"雾": return _fog(Color(0.75, 0.78, 0.85, 0.32), Color(0.8, 0.82, 0.9))
		"毒雾": return _fog(Color(0.58, 0.69, 0.15, 0.34), Color(0.4, 0.8, 0.2))
		"乌云": return _cloud()
		"荆棘": return _thorns()
	return null

func _grass(count: int, height: float, root: Color, tip: Color) -> Node3D:
	var n := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 一片叶子：细长三角（两面），UV.y 1=根 0=尖
	var w := 0.049
	var verts := [Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(0.01, height, 0.02)]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0)]
	for i in 3:
		st.set_uv(uvs[i]); st.set_normal(Vector3(0, 0.3, 1).normalized()); st.add_vertex(verts[i])
	var mesh := st.commit()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var b := Basis(Vector3.UP, randf() * TAU)
		b = b.rotated(Vector3(randf() - 0.5, 0, randf() - 0.5).normalized(), randf_range(-0.25, 0.25))
		var sc := randf_range(0.6, 1.25)
		b = b.scaled(Vector3(sc, sc * randf_range(0.8, 1.2), sc))
		mm.set_instance_transform(i, Transform3D(b, Vector3(randf_range(-0.45, 0.45), 0, randf_range(-0.45, 0.45))))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = FX.smat("grass", {"root_col": root, "tip_col": tip, "sway": 0.1 if height < 0.4 else 0.16})
	mmi.name = "Grass"
	n.add_child(mmi)
	return n

const Atmosphere = preload("res://night/phenomena.gd")

func _fire() -> Node3D:
	var n := Node3D.new()
	Atmosphere.campfire(n)
	n.add_child(FX.embers(18))
	var sm2 := FX.smoke(8, Vector3(0.25, 0.05, 0.25), Color(0.06, 0.05, 0.05, 0.5), 0.8, 1.0)
	sm2.position.y = 0.7
	n.add_child(sm2)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.18); l.light_energy = 1.08; l.omni_range = 2.45
	l.shadow_enabled = false
	l.position.y = 0.6
	n.add_child(l)
	var tw := l.create_tween().set_loops()
	for i in 6:
		tw.tween_property(l, "light_energy", randf_range(.72, 1.28), randf_range(0.06, 0.16))
	if fire_sounds < 4:
		fire_sounds += 1
		Audio.loop_sfx("fire_loop", n, -14.0)
		n.tree_exiting.connect(func(): fire_sounds -= 1)
	return n

func _liquid(deep: Color, shallow: Color, glow: Color) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2.ONE
	mi.mesh = pm
	mi.material_override = FX.smat("liquid", {"n1": FX.normal_noise(0), "n2": FX.normal_noise(1), "deep": deep, "shallow": shallow, "glow": glow})
	mi.position.y = 0.012
	mi.name = "Surface"
	n.set_meta("pool", 2 if glow.g > 0.0 else 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n

func _pool(c: Vector2i) -> float:
	var item: Node3D = terrain.get(c)
	return float(item.get_meta("pool",0)) if item else 0.

func _shore(center: Vector2i) -> void:
	# N,E,S,W / NE,SE,SW,NW. Corners fill a 2x2 interior, never bridge diagonal pools.
	for i in range(-1,2):
		for j in range(-1,2):
			var c := center + Vector2i(i,j)
			if _pool(c) == 0.: continue
			var mat := terrain[c].get_node("Surface").material_override as ShaderMaterial
			var x := Vector2i.RIGHT
			var z := Vector2i.DOWN
			mat.set_shader_parameter("sides", Vector4(_pool(c-z),_pool(c+x),_pool(c+z),_pool(c-x)))
			mat.set_shader_parameter("corners", Vector4(_pool(c+x-z),_pool(c+x+z),_pool(c-x+z),_pool(c-x-z)))

func _poison_pool() -> Node3D:
	var n := _liquid(Color(0.03, 0.07, 0.01), Color(0.25, 0.45, 0.05), Color(0.12, 0.3, 0.0))
	var bub := FX.particles({"amount": 10, "life": 1.4, "box": Vector3(0.35, 0.0, 0.35), "dir": Vector3.UP, "spread": 5.0,
		"v0": 0.05, "v1": 0.15, "s0": 0.04, "s1": 0.09, "scale_curve": [[0, 0.2], [0.8, 1.0], [1, 1.4]],
		"colors": [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)], "mat": FX.glow_mat(Color(0.55, 0.95, 0.2), 1.8)})
	bub.position.y = 0.02
	n.add_child(bub)
	var mist := FX.gas(Color(0.4, 0.7, 0.15, 0.18), 5, Vector3(0.3, 0.02, 0.3), 0.8, 3.5, 0.12)
	n.add_child(mist)
	return n

func _fog(col: Color, vol: Color) -> Node3D:
	var n := Node3D.new()
	var fv := FogVolume.new()
	fv.size = Vector3(1.05, 1.3, 1.05)
	fv.position.y = 0.55
	var fm := FogMaterial.new()
	fm.density = 0.35
	fm.albedo = vol
	fm.emission = Color(vol.r, vol.g, vol.b) * 0.05
	fm.height_falloff = 1.5
	fm.edge_fade = 0.6
	fv.material = fm
	n.add_child(fv)
	var g := FX.gas(col, 13, Vector3(0.33, 0.12, 0.33), .86, 4.0, 0.06)
	g.position.y = 0.165
	g.preprocess = 4.0
	n.add_child(g)
	return n

func _cloud() -> Node3D:
	var n := _fog(Color(0.25, 0.26, 0.32, 0.25), Color(0.4, 0.42, 0.5))
	var puffs := FX.gas(Color(0.13, 0.13, 0.17, 0.85), 14, Vector3(0.45, 0.12, 0.45), 1.0, 3.5, 0.04)
	puffs.position.y = 1.49
	puffs.preprocess = 3.0
	n.add_child(puffs)
	var rain := FX.particles({"amount": 40, "life": 0.5, "box": Vector3(0.42, 0.02, 0.42), "dir": Vector3.DOWN, "spread": 3.0,
		"v0": 3.5, "v1": 4.0, "s0": 1.0, "s1": 1.0, "quad": Vector2(0.012, 0.22),
		"colors": [Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.3)], "mat": FX.glow_mat(Color(0.6, 0.7, 0.9), 0.9)})
	rain.position.y = 1.6
	n.add_child(rain)
	var l := OmniLight3D.new()
	l.light_color = Color(0.6, 0.75, 1.0); l.light_energy = 0.0; l.omni_range = 3.0
	l.position.y = 1.4
	n.add_child(l)
	var t := Timer.new()
	t.wait_time = randf_range(2.0, 4.0); t.autostart = true
	n.add_child(t)
	t.timeout.connect(func():
		if not is_instance_valid(n) or not n.is_inside_tree(): return
		t.wait_time = randf_range(2.5, 5.0)
		var p := n.global_position
		FX.bolt(n, p + Vector3(randf_range(-0.3, 0.3), 1.7, randf_range(-0.3, 0.3)), p + Vector3(randf_range(-0.2, 0.2), 0.9, 0), Color(0.6, 0.8, 1.0), 0.18, 0.12, 0.025)
		l.light_energy = 4.0
		l.create_tween().tween_property(l, "light_energy", 0.0, 0.3))
	return n

func _thorns() -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.05, 0.08); m.roughness = 0.5
	m.emission_enabled = true; m.emission = Color(0.25, 0.0, 0.05); m.emission_energy_multiplier = 0.4
	for i in 11:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0; cm.bottom_radius = randf_range(0.025, 0.05); cm.height = randf_range(0.25, 0.55)
		cm.radial_segments = 5; cm.rings = 1
		mi.mesh = cm
		mi.material_override = m
		mi.position = Vector3(randf_range(-0.38, 0.38), cm.height * 0.4, randf_range(-0.38, 0.38))
		mi.rotation = Vector3(randf_range(-0.6, 0.6), randf() * TAU, randf_range(-0.6, 0.6))
		n.add_child(mi)
	var vine := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.3; tm.outer_radius = 0.36; tm.rings = 10; tm.ring_segments = 4
	vine.mesh = tm; vine.material_override = m; vine.position.y = 0.05; vine.scale = Vector3(1, 0.4, 1)
	n.add_child(vine)
	return n

## 单位踩进草里：草抖一下
func rustle(c: Vector2i) -> void:
	var n: Node3D = terrain.get(c)
	if n == null: return
	var g := n.get_node_or_null("Grass")
	if g:
		var m: ShaderMaterial = g.material_override
		m.set_shader_parameter("shiver", 1.0)
		var tw := g.create_tween()
		tw.tween_method(func(v): m.set_shader_parameter("shiver", v), 1.0, 0.0, 0.8)

## 草被点燃：先烧焦再换成火焰
func burn_grass(c: Vector2i) -> void:
	var n: Node3D = terrain.get(c)
	if n == null: return
	var g := n.get_node_or_null("Grass")
	if g:
		var m: ShaderMaterial = g.material_override
		var tw := g.create_tween()
		tw.tween_method(func(v): m.set_shader_parameter("burn", v), 0.0, 1.0, 0.35)

func ripple(c: Vector2i) -> void:
	var n: Node3D = terrain.get(c)
	if n == null: return
	var surf := n.get_node_or_null("Surface")
	if surf:
		var m: ShaderMaterial = surf.material_override
		var tw := surf.create_tween()
		tw.tween_method(func(v): m.set_shader_parameter("ripple", v), 1.0, 0.0, 1.4)

# ---------------------------------------------------------------- 标记
func clear_marks(layer: String) -> void:
	if layer=="hover":
		pointer=Vector2i(-99,-99)
		clear_marks("aim")
	if layer=="preview": clear_marks("aim")
	for mi in marks.get(layer, []):
		mi.visible = false
		mark_pool.append(mi)
	marks[layer] = []
	for l in labels.get(layer, []):
		if is_instance_valid(l): l.queue_free()
	labels[layer] = []

func mark(layer: String, cells: Array, col: Color, mode := 0, strength := 1.0, pulse := 0.0, y := 0.02) -> void:
	if layer=="hover" and cells.size()==1: pointer=cells[0]
	if layer=="preview" and s.in_bounds(pointer):
		var world:=get_parent()
		var skill:Dictionary=world.get("sel_skill")
		if skill.get("type")=="抛射" and world._target_for(pointer)!=null:
			var actor:=s.unit(world.get("sel_uid"))
			if actor and actor.pos!=pointer:
				var start:=cell_pos(actor.pos,.84)
				var end:=cell_pos(pointer,.17)
				var delta:Vector3=(end-start).normalized()
				add_label("aim",preload("res://night/aim.gd").arc(start+delta*.21,end-delta*.27))
	if not marks.has(layer): marks[layer] = []
	for c in cells:
		var mi: MeshInstance3D
		if mark_pool.size() > 0:
			mi = mark_pool.pop_back()
		else:
			mi = MeshInstance3D.new()
			var pm := PlaneMesh.new(); pm.size = Vector2(TILE * 0.96, TILE * 0.96)
			mi.mesh = pm
			mi.material_override = FX.smat("tile_mark")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
		var m: ShaderMaterial = mi.material_override
		m.set_shader_parameter("col", col)
		m.set_shader_parameter("selected",layer=="sel")
		m.set_shader_parameter("mode", mode)
		m.set_shader_parameter("strength", strength)
		m.set_shader_parameter("pulse", pulse)
		mi.position = cell_pos(c, y + 0.002 * (marks[layer].size() % 3))
		mi.visible = true
		marks[layer].append(mi)

func add_label(layer: String, node: Node3D) -> void:
	if not labels.has(layer): labels[layer] = []
	add_child(node)
	labels[layer].append(node)
	Atmosphere.annotate.call_deferred(layer, node)
