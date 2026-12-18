class_name FX
extends RefCounted
## 特效工具库：粒子、闪光、闪电、冲击波。全部程序生成，不需要贴图资源。

static var _noise: NoiseTexture2D
static var _nmap: Array = []
static var _mats := {}

static func noise() -> NoiseTexture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.012
		n.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256; _noise.height = 256
		_noise.seamless = true
		_noise.noise = n
	return _noise

static func normal_noise(i: int) -> NoiseTexture2D:
	while _nmap.size() < 2:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.02 + 0.015 * _nmap.size()
		n.seed = 7 + _nmap.size() * 31
		n.fractal_octaves = 3
		var t := NoiseTexture2D.new()
		t.width = 256; t.height = 256; t.seamless = true
		t.as_normal_map = true; t.bump_strength = 6.0
		t.noise = n
		_nmap.append(t)
	return _nmap[i]

static func shader(path: String) -> Shader:
	return load("res://shaders/" + path + ".gdshader")

static func smat(path: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(path)
	if m.shader.get_shader_uniform_list().any(func(u): return u["name"] == "noise_tex"):
		m.set_shader_parameter("noise_tex", noise())
	for k in params: m.set_shader_parameter(k, params[k])
	return m

static func fire_mat(intensity := 2.2, core := Color(1, 0.86, 0.45), mid := Color(1, 0.42, 0.08), edge := Color(0.55, 0.04, 0.02)) -> ShaderMaterial:
	return smat("fire", {"intensity": intensity, "col_core": core, "col_mid": mid, "col_edge": edge})

static func soft_mat(tint: Color, emission := 0.0, softness := 0.5) -> ShaderMaterial:
	return smat("soft_particle", {"tint": tint, "emission": emission, "softness": softness})

static var _dot: GradientTexture2D
static func soft_dot() -> GradientTexture2D:
	if _dot == null:
		_dot = GradientTexture2D.new()
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5); _dot.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		_dot.gradient = g
		_dot.width = 64; _dot.height = 64
	return _dot

static func glow_mat(c: Color, energy := 3.0) -> StandardMaterial3D:
	var key := "glow%s%s" % [c, energy]
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy, c.a)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.albedo_texture = soft_dot()
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = false
	m.disable_receive_shadows = true
	_mats[key] = m
	return m

static func ramp(cols: Array, offs := []) -> GradientTexture1D:
	var g := Gradient.new()
	g.colors = PackedColorArray(cols)
	if offs.is_empty():
		var o := []
		for i in cols.size(): o.append(float(i) / max(1, cols.size() - 1))
		offs = o
	g.offsets = PackedFloat32Array(offs)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

static func curve(points: Array) -> CurveTexture:
	var c := Curve.new()
	for p in points: c.add_point(Vector2(p[0], p[1]))
	var t := CurveTexture.new()
	t.curve = c
	return t

## 通用粒子
static func particles(o: Dictionary) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	p.amount = o.get("amount", 24)
	p.lifetime = o.get("life", 1.0)
	p.one_shot = o.get("one_shot", false)
	p.explosiveness = o.get("explode", 0.0)
	p.randomness = o.get("random", 0.5)
	p.local_coords = o.get("local", false)
	p.fixed_fps = 0
	p.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 10, 12))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ext: Vector3 = o.get("box", Vector3.ZERO)
	if o.has("sphere"):
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = o["sphere"]
	elif o.has("ring"):
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		m.emission_ring_radius = o["ring"]; m.emission_ring_inner_radius = o.get("ring_in", o["ring"] * 0.8)
		m.emission_ring_height = 0.05; m.emission_ring_axis = Vector3.UP
	elif o.has("points"):
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
		m.emission_point_texture = o["points"]
		m.emission_point_count = o.get("point_count", 64)
	elif ext != Vector3.ZERO:
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = ext
	m.direction = o.get("dir", Vector3.UP)
	m.spread = o.get("spread", 15.0)
	m.initial_velocity_min = o.get("v0", 0.5)
	m.initial_velocity_max = o.get("v1", 1.0)
	m.gravity = o.get("gravity", Vector3.ZERO)
	m.damping_min = o.get("damp", 0.0); m.damping_max = o.get("damp", 0.0)
	m.scale_min = o.get("s0", 0.3); m.scale_max = o.get("s1", 0.6)
	m.angle_min = -180.0; m.angle_max = 180.0
	m.radial_accel_min = o.get("radial", 0.0); m.radial_accel_max = o.get("radial", 0.0)
	m.tangential_accel_min = o.get("tangent", 0.0); m.tangential_accel_max = o.get("tangent", 0.0)
	if o.has("orbit"):
		m.orbit_velocity_min = o["orbit"]; m.orbit_velocity_max = o["orbit"]
	if o.has("scale_curve"): m.scale_curve = curve(o["scale_curve"])
	if o.has("colors"): m.color_ramp = ramp(o["colors"])
	if o.get("turb", 0.0) > 0.0:
		m.turbulence_enabled = true
		m.turbulence_noise_strength = o["turb"]
		m.turbulence_noise_scale = o.get("turb_scale", 2.0)
		m.turbulence_influence_min = 0.05; m.turbulence_influence_max = 0.2
	p.process_material = m
	var q := QuadMesh.new()
	q.size = o.get("quad", Vector2(1, 1))
	q.material = o.get("mat", glow_mat(Color(1, 0.6, 0.2)))
	p.draw_pass_1 = q
	p.emitting = o.get("emit", true)
	return p

# ---------------------------------------------------------------- 常用组合
static func flames(amount := 22, ext := Vector3(0.32, 0.02, 0.32), height := 1.0, size := 0.55) -> GPUParticles3D:
	return particles({"amount": amount, "life": 0.9, "box": ext, "dir": Vector3.UP, "spread": 8.0,
		"v0": 0.5 * height, "v1": 1.1 * height, "s0": size * 0.7, "s1": size * 1.3,
		"scale_curve": [[0, 0.6], [0.3, 1.0], [1, 0.25]], "colors": [Color(1, 1, 1, 1), Color(1, 1, 1, 1)],
		"turb": 0.6, "quad": Vector2(0.8, 1.2), "mat": fire_mat(2.4)})

static func embers(amount := 16, ext := Vector3(0.35, 0.05, 0.35), col := Color(1, 0.55, 0.15)) -> GPUParticles3D:
	return particles({"amount": amount, "life": 1.8, "box": ext, "dir": Vector3.UP, "spread": 25.0,
		"v0": 0.4, "v1": 1.3, "s0": 0.02, "s1": 0.05, "turb": 1.4, "turb_scale": 1.2,
		"colors": [Color(1, 1, 1, 1), Color(1, 0.7, 0.3, 1), Color(1, 0.2, 0.0, 0)], "quad": Vector2(1, 1), "mat": glow_mat(col, 5.0)})

static func smoke(amount := 10, ext := Vector3(0.3, 0.05, 0.3), col := Color(0.08, 0.07, 0.07, 0.55), rise := 0.6, size := 0.9) -> GPUParticles3D:
	return particles({"amount": amount, "life": 2.6, "box": ext, "dir": Vector3.UP, "spread": 18.0,
		"v0": rise * 0.6, "v1": rise, "s0": size * 0.6, "s1": size * 1.2, "scale_curve": [[0, 0.4], [1, 1.4]],
		"turb": 0.4, "quad": Vector2(1, 1), "mat": soft_mat(col)})

static func sparks(col: Color, amount := 40, speed := 4.0, life := 0.6, gravity := -6.0, size := 0.06) -> GPUParticles3D:
	return particles({"amount": amount, "life": life, "one_shot": true, "explode": 1.0, "sphere": 0.1,
		"dir": Vector3.UP, "spread": 180.0, "v0": speed * 0.5, "v1": speed, "gravity": Vector3(0, gravity, 0),
		"damp": 1.5, "s0": size * 0.5, "s1": size, "colors": [Color(1, 1, 1, 1), Color(1, 1, 1, 0)], "mat": glow_mat(col, 6.0)})

static func splash(amount := 50, col := Color(0.55, 0.8, 1.0)) -> GPUParticles3D:
	return particles({"amount": amount, "life": 0.9, "one_shot": true, "explode": 0.95, "ring": 0.25, "ring_in": 0.0,
		"dir": Vector3.UP, "spread": 35.0, "v0": 2.0, "v1": 4.2, "gravity": Vector3(0, -11, 0),
		"s0": 0.04, "s1": 0.1, "colors": [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)], "mat": glow_mat(col, 1.6)})

static func gas(col: Color, amount := 18, ext := Vector3(0.45, 0.1, 0.45), size := 1.1, life := 3.0, rise := 0.25) -> GPUParticles3D:
	return particles({"amount": amount, "life": life, "box": ext, "dir": Vector3.UP, "spread": 60.0,
		"v0": rise * 0.3, "v1": rise, "s0": size * 0.6, "s1": size * 1.2, "scale_curve": [[0, 0.5], [1, 1.3]],
		"turb": 0.5, "quad": Vector2(1, 1), "mat": soft_mat(col, 0.3, 0.6)})

## 一次性节点：lifetime 秒后自动删除
static func one_shot(parent: Node, n: Node3D, pos: Vector3, lifetime := 2.0) -> Node3D:
	parent.add_child(n)
	n.global_position = pos
	if n is GPUParticles3D:
		n.emitting = true
		n.restart()
	parent.get_tree().create_timer(lifetime, false).timeout.connect(n.queue_free)
	return n

static func flash_light(parent: Node, pos: Vector3, col: Color, energy := 6.0, rng := 4.0, dur := 0.35) -> void:
	var l := OmniLight3D.new()
	l.light_color = col; l.light_energy = energy; l.omni_range = rng
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.12
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)

## 扩散冲击波（地面圆环）
static func shockwave(parent: Node, pos: Vector3, col: Color, radius := 1.6, dur := 0.45, thick := 0.12) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.0 - thick; tm.outer_radius = 1.0
	tm.rings = 32; tm.ring_segments = 6
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(col.r * 3, col.g * 3, col.b * 3, 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos + Vector3(0, 0.06, 0)
	mi.scale = Vector3(0.1, 0.25, 0.1)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.25, radius), dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, dur).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

## 锯齿闪电（多段细长方块，强 HDR 发光）
static func bolt(parent: Node, a: Vector3, b: Vector3, col := Color(0.6, 0.8, 1.0), dur := 0.25, jag := 0.22, width := 0.05) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var pts := [a]
	var n := maxi(4, int(a.distance_to(b) / 0.3))
	for i in range(1, n):
		var t := float(i) / n
		var p := a.lerp(b, t)
		p += Vector3(randf_range(-jag, jag), randf_range(-jag, jag) * 0.6, randf_range(-jag, jag))
		pts.append(p)
	pts.append(b)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r * 6, col.g * 6, col.b * 6)
	m.disable_receive_shadows = true
	for i in pts.size() - 1:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width, width, p0.distance_to(p1) + width)
		seg.mesh = bm
		seg.material_override = m
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(seg)
		seg.global_position = (p0 + p1) * 0.5
		if p0.distance_to(p1) > 0.001:
			var up := Vector3.UP if abs((p1 - p0).normalized().y) < 0.95 else Vector3.RIGHT
			seg.look_at(p1, up)
	var tw := root.create_tween()
	tw.tween_interval(dur * 0.5)
	tw.tween_callback(func(): root.visible = false)
	tw.tween_interval(0.04)
	tw.tween_callback(func(): root.visible = true)
	tw.tween_interval(dur * 0.4)
	tw.tween_callback(root.queue_free)
	return root

## 抛物线飞行：节点从 a 飞到 b，arc 为弧高
static func fly(node: Node3D, a: Vector3, b: Vector3, dur: float, arc := 0.0) -> Tween:
	node.global_position = a
	var tw := node.create_tween()
	tw.tween_method(func(t: float):
		var p := a.lerp(b, t)
		p.y += arc * 4.0 * t * (1.0 - t)
		if is_instance_valid(node): node.global_position = p, 0.0, 1.0, dur)
	return tw

# ---------------------------------------------------------------- 着色器保温（修"出招 / 击杀偶尔卡一下"）
## Godot 的 StandardMaterial3D / ParticleProcessMaterial 按功能组合共用一份着色器；用它的最后一个材质一释放，
## 着色器和它的渲染管线也一起释放。一次性特效（火花、冲击波、闪电、死亡溶解、状态外壳……）播完就删，
## 下一次放同一种特效又要现编着色器和管线，画面就卡一下（实测每次出招 / 走路 / 击杀都在现编）。
## keep_alive：场景里新出现的模型 / 粒子，代码里现做的材质每种着色器留一份引用，一直不放：编过一次就不再编。
## 只留代码现做的材质（resource_path 为空）；导入模型自带的材质跟着模型缓存走，不在这里留（免得把大贴图也一直占着）。
static var _keep := {}
static var _seen := {}
static var _watching := false

static func keep_alive(tree: SceneTree) -> void:
	if _watching: return
	_watching = true
	tree.root.tree_exiting.connect(func(): FX._keep.clear(); FX._seen.clear())     # 退出游戏时放掉
	tree.node_added.connect(func(n: Node):
		if n is GeometryInstance3D: (func(id: int): FX._hold_node(instance_from_id(id))).call_deferred(n.get_instance_id()))

static func _hold_node(n) -> void:
	if not is_instance_valid(n): return
	_hold(n.material_override)
	_hold(n.material_overlay)
	if n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count():
			_hold(n.mesh.surface_get_material(i))
			_hold(n.get_surface_override_material(i))
	elif n is GPUParticles3D:
		_hold(n.process_material)
		for i in n.draw_passes:
			var dm: Mesh = n.get_draw_pass_mesh(i)
			if dm:
				for j in dm.get_surface_count(): _hold(dm.surface_get_material(j))

static func _hold(m: Material) -> void:
	while m != null:
		if m is ShaderMaterial:
			# 着色器文件：留着 Shader 资源就行（代码里现拼的着色器不留）
			var sh: Shader = m.shader
			if sh and sh.resource_path != "" and not _keep.has(sh.resource_path): _keep[sh.resource_path] = sh
		elif m.resource_path == "" and not _seen.has(m.get_instance_id()):
			if _seen.size() > 4000: _seen.clear()
			_seen[m.get_instance_id()] = true
			var sig := _sig(m)
			if not _keep.has(sig): _keep[sig] = m
		m = m.next_pass

## 材质的"功能组合"：开关、枚举、有没有贴图（引擎按这些拼着色器；颜色、数值只是参数，不算）。
## 同一个组合留一份材质就够让那份着色器一直活着
static func _sig(m: Material) -> String:
	var parts := [m.get_class()]
	for p in m.get_property_list():
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or p["name"] == "next_pass": continue
		match int(p["type"]):
			TYPE_BOOL, TYPE_INT: parts.append(str(m.get(p["name"])))
			TYPE_OBJECT: parts.append("1" if m.get(p["name"]) != null else "0")
	return ",".join(parts)

static func kept() -> int:
	return _keep.size()

## 开场预热：开场黑幕盖着的时候把常用特效各放一次（粒子、冲击波、闪电、火焰 / 柔光 / 护盾 / 溶解材质），
## 它们的着色器第一次编译放在黑幕后面，配合 keep_alive 整局不再卡
static func warm(parent: Node3D, at: Vector3) -> void:
	var list: Array = [flames(), embers(), smoke(), sparks(Color.WHITE), splash(), gas(Color.WHITE),
		particles({"amount": 4, "life": 0.3, "dir": Vector3.ZERO, "spread": 0.0, "colors": [Color.WHITE, Color(1, 1, 1, 0)], "mat": glow_mat(Color.WHITE, 2.0)}),
		particles({"amount": 4, "life": 0.3, "sphere": 0.08, "colors": [Color.WHITE, Color(1, 1, 1, 0)], "mat": glow_mat(Color.WHITE, 3.0)}),
		particles({"amount": 4, "life": 0.5, "ring": 1.0, "ring_in": 0.4, "tangent": 6.0, "radial": -2.5, "one_shot": true, "explode": 0.5,
			"colors": [Color.WHITE, Color(1, 1, 1, 0)], "mat": glow_mat(Color.WHITE, 2.0)}),
		particles({"amount": 4, "life": 0.5, "one_shot": true, "explode": 0.6, "box": Vector3(0.25, 0.5, 0.25), "turb": 1.0,
			"colors": [Color.WHITE, Color(1, 1, 1, 0)], "mat": glow_mat(Color.WHITE, 4.0)}),
		particles({"amount": 4, "life": 0.5, "box": Vector3(0.2, 0.3, 0.2), "scale_curve": [[0, 0.3], [1, 1.5]],
			"colors": [Color.WHITE, Color(1, 1, 1, 0)], "mat": glow_mat(Color.WHITE, 2.0)})]
	# 分几帧摆：一帧只编两三份，开场标题卡的动画不会整个停住
	for i in list.size():
		if i % 3 == 2:
			await parent.get_tree().process_frame
			if not is_instance_valid(parent) or not parent.is_inside_tree(): return
		one_shot(parent, list[i], at, 0.8)
	shockwave(parent, at, Color.WHITE, 0.5, 0.3)
	bolt(parent, at, at + Vector3(0, 1, 0), Color.WHITE, 0.3)
	flash_light(parent, at, Color.WHITE, 0.5, 1.0, 0.3)
	await parent.get_tree().process_frame
	if not is_instance_valid(parent) or not parent.is_inside_tree(): return
	for m in [fire_mat(), soft_mat(Color.WHITE), smat("dissolve", {"amount": 0.5}), smat("shield"), smat("rim")]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3.ONE * 0.05
		mi.mesh = bm
		mi.material_override = m
		parent.add_child(mi)
		mi.global_position = at
		parent.get_tree().create_timer(0.8, false).timeout.connect(mi.queue_free)
