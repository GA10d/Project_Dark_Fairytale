extends Node3D
## One continuous floor at y=0. All props and terrain still belong to BoardView.
var walls: Array[Node3D] = []
var directions := [Vector3.LEFT,Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK]
var board_width: float
var warm: OmniLight3D
var readable := true      # false：不做可读性处理（安全屋、门画）

func spill(p: Vector3, c: Color, radius: float, power: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.omni_range = radius
	l.light_energy = power
	l.light_volumetric_fog_energy = 0.14
	add_child(l)
	return l

## 房子种类 -> 场景（nursery 8 宽、bath 9 宽、orbit 10 宽）。没写的房子按棋盘宽度选（旧的三关演示）
const SCENE_OF := {"nursery": 0, "bathroom": 1}
## 其他房子的场景写在 data/scenery.json：模型、地面花纹、环境光、灯（见 _build_house）。有写的优先
static var HOUSES: Dictionary = _read_houses()
## 战斗可读性（data/scenery.json 的 readability：default + 按房子覆盖）：棋盘提亮、棋盘外压暗、格线、舞台光、单位边光
static var READABILITY: Dictionary = _read_section("readability")
var flicker: Array = []      # [灯, 基础亮度, 方式]
var tv_screen: Dictionary = {}   # 墙名 -> 墙上电视屏幕的 {x, y, w, h, energy}（客厅）

static func _read_houses() -> Dictionary:
	var f := FileAccess.open("res://data/scenery.json", FileAccess.READ)
	if f == null: return {}
	var d = JSON.parse_string(f.get_as_text())
	return d.get("houses", {}) if d is Dictionary else {}

static func _read_section(key: String) -> Dictionary:
	var f := FileAccess.open("res://data/scenery.json", FileAccess.READ)
	if f == null: return {}
	var d = JSON.parse_string(f.get_as_text())
	return d.get(key, {}) if d is Dictionary else {}

## 某栋房子的可读性参数：default 上叠这栋房子写了的
static func readability(room_type: String) -> Dictionary:
	var r: Dictionary = READABILITY.get("default", {}).duplicate(true)
	var own: Dictionary = READABILITY.get(room_type, {})
	for k in own:
		if own[k] is Dictionary and r.get(k) is Dictionary: (r[k] as Dictionary).merge(own[k], true)   # stage_light 只写要改的几项
		else: r[k] = own[k]
	return r

static func scene_of(room_type: String) -> String:
	return str(HOUSES.get(room_type, {}).get("scene", room_type)) if HOUSES.has(room_type) else ""

func build(width: int, room_type := "") -> void:
	board_width = float(width)
	if room_type == "glitch":
		_build_glitch()
		return
	if HOUSES.has(room_type):
		_build_house(HOUSES[room_type], room_type)
		return
	var index: int = SCENE_OF.get(room_type, clampi(width - 8, 0, 2))
	var h := board_width * 0.5
	var room := (load("res://night/%s.glb" % ["nursery","bath","orbit"][index]) as PackedScene).instantiate()
	# 场景按自己的宽度做的：棋盘宽度不一样时只缩放水平方向，墙高不变
	var native := 8.0 + index
	if not is_equal_approx(native, board_width):
		room.scale = Vector3(board_width / native, 1.0, board_width / native)
	add_child(room)
	for tag in ["West","North","East","South"]:
		var wall := room.find_child(tag,true,false) as MeshInstance3D
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in wall.mesh.get_surface_count():
			var original := wall.mesh.surface_get_material(surface)
			if original and original.resource_name == "NightSky":
				var sky := ShaderMaterial.new()
				sky.shader = preload("res://night/eclipse.gdshader")
				sky.set_shader_parameter("wall",walls.size())
				wall.set_surface_override_material(surface,sky)
		walls.append(wall)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width + 2.55,0.42,width + 2.55)
	var plane := MeshInstance3D.new()
	plane.mesh = mesh
	plane.position.y = -0.21
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://night/floor.gdshader")
	mat.set_shader_parameter("width",board_width)
	mat.set_shader_parameter("night",index)
	plane.material_override = mat
	add_child(plane)
	var world := get_parent().get_parent()
	var env := world.get("env") as Environment
	if env:
		env.background_color = Color("101523")
		env.ambient_light_color = [Color("bdc8df"),Color("abcfd7"),Color("c6bcdf")][index]
		env.ambient_light_energy = .49
		env.tonemap_exposure = .84
		env.glow_intensity = .31
		env.glow_bloom = .008
		env.glow_hdr_threshold = 1.32
		env.ssao_radius = .41
		env.ssao_intensity = 2.3
		env.volumetric_fog_density = .0035
		env.adjustment_contrast = 1.035
		env.adjustment_saturation = .98
	for light in world.get_children():
		if light is DirectionalLight3D:
			light.light_color = Color("b6c2de")
			light.light_energy = .69
			light.shadow_blur = 1.12
			light.look_at(Vector3(1,-1.05,.32))
		elif light is OmniLight3D or light is SpotLight3D:
			light.visible = false
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("ffcfaa")
	fill.light_energy = .35
	add_child(fill)
	fill.look_at(Vector3(-.46,-.7,-.86))
	spill(Vector3(-h+.12,1.77,.02),Color("ff3241"),3.52,2.26)
	spill(Vector3(.2,3.,h-.5),Color("b3c6f2"),6.,1.34)
	if index==2:
		spill(Vector3(-1.61,2.25,-h+.16),Color("ffb05d"),4.,2.3)
		spill(Vector3(.5,1.5,h-2.5),Color("ffbf67"),2.8,1.6)
	else:
		warm = spill(Vector3(1.68,1.28,-h-.46),Color("ff994c"),4.6,3.8)
	_readable(mat, room_type)
	_process(0.)

func _add_walls(room: Node3D) -> void:
	for tag in ["West","North","East","South"]:
		var wall := room.find_child(tag,true,false) as MeshInstance3D
		if wall == null: continue
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in wall.mesh.get_surface_count():
			var original := wall.mesh.surface_get_material(surface)
			if original and original.resource_name == "NightSky":
				var sky := ShaderMaterial.new()
				sky.shader = preload("res://night/eclipse.gdshader")
				sky.set_shader_parameter("wall",walls.size())
				wall.set_surface_override_material(surface,sky)
			elif original and original.resource_name == "TvStatic":
				# 客厅墙边没关的电视：屏幕画雪花（中心、大小写在 scenery.json 的 tv_screen 里）
				var snow := ShaderMaterial.new()
				snow.shader = preload("res://night/static.gdshader")
				var ts: Dictionary = tv_screen.get(tag, {})
				snow.set_shader_parameter("center", Vector2(float(ts.get("x", 0.0)), float(ts.get("y", 1.0))))
				snow.set_shader_parameter("size", Vector2(float(ts.get("w", 0.64)), float(ts.get("h", 0.5))))
				snow.set_shader_parameter("energy", float(ts.get("energy", 3.0)))
				wall.set_surface_override_material(surface,snow)
		walls.append(wall)

func _v3(a, k := 1.0) -> Vector3:
	return Vector3(float(a[0]) * k, float(a[1]), float(a[2]) * k)

## data/scenery.json 里的一栋房子：墙（GLB）、地面花纹、环境、主光和补光、点光源（位置按 8 宽写，按棋盘宽度缩放）
func _build_house(cfg: Dictionary, room_type := "") -> void:
	var native := float(cfg.get("width", 8))
	var k := board_width / native
	var room := (load("res://night/%s.glb" % cfg["glb"]) as PackedScene).instantiate() as Node3D
	if not is_equal_approx(k, 1.0): room.scale = Vector3(k, 1.0, k)
	add_child(room)
	tv_screen = cfg.get("tv_screen", {})
	_add_walls(room)
	if room.find_child("West", true, false) == null:
		walls.clear()          # 室外：没有要随镜头藏起来的墙
	var mesh := BoxMesh.new()
	mesh.size = Vector3(board_width + 2.55, 0.42, board_width + 2.55)
	var plane := MeshInstance3D.new()
	plane.mesh = mesh
	plane.position.y = -0.21
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://night/floor.gdshader")
	mat.set_shader_parameter("width", board_width)
	mat.set_shader_parameter("night", int(cfg.get("floor", 0)))
	var lk: Dictionary = cfg.get("leak", {})
	mat.set_shader_parameter("leak_x", float(lk.get("x", 1.64)) * k)
	mat.set_shader_parameter("leak_slant", float(lk.get("slant", .34)))
	mat.set_shader_parameter("leak_amount", float(lk.get("amount", 1.0)))
	mat.set_shader_parameter("moon", float(cfg.get("moon", 1.0)))
	plane.material_override = mat
	add_child(plane)
	var world := get_parent().get_parent()
	var env := world.get("env") as Environment
	if env:
		env.background_color = Color(str(cfg.get("background", "101523")))
		env.ambient_light_color = Color(str(cfg.get("ambient", "bdc8df")))
		env.ambient_light_energy = float(cfg.get("ambient_energy", .49))
		env.tonemap_exposure = float(cfg.get("exposure", .84))
		env.glow_intensity = .31
		env.glow_bloom = .008
		env.glow_hdr_threshold = 1.32
		env.ssao_radius = .41
		env.ssao_intensity = 2.3
		env.volumetric_fog_density = float(cfg.get("fog", .0035))
		if cfg.has("fog_color"): env.volumetric_fog_albedo = Color(str(cfg["fog_color"]))
		env.adjustment_contrast = 1.035
		env.adjustment_saturation = float(cfg.get("saturation", .98))
	var key: Dictionary = cfg.get("key", {})
	for light in world.get_children():
		if light is DirectionalLight3D:
			light.light_color = Color(str(key.get("color", "b6c2de")))
			light.light_energy = float(key.get("energy", .69))
			light.shadow_blur = 1.12
			light.look_at(_v3(key.get("dir", [1, -1.05, .32])))
		elif light is OmniLight3D or light is SpotLight3D:
			light.visible = false
	var fl: Dictionary = cfg.get("fill", {})
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(str(fl.get("color", "ffcfaa")))
	fill.light_energy = float(fl.get("energy", .35))
	add_child(fill)
	fill.look_at(_v3(fl.get("dir", [-.46, -.7, -.86])))
	for l in cfg.get("lights", []):
		var o := spill(_v3(l["pos"], k), Color(str(l["color"])), float(l["range"]) * maxf(k, 1.0), float(l["energy"]))
		if l.has("flicker"): flicker.append([o, o.light_energy, str(l["flicker"])])
	_readable(mat, room_type)
	_process(0.)

## 可读性（调研见 文本/PM案/战斗画面可读性.md）：
## 地面——棋盘里提亮、花纹压淡、格线加亮、格缝压暗、隔格明暗；棋盘外压暗去饱和
## 灯——棋盘正上方偏镜头一侧一盏不投影、不打高光的柔光，只照棋盘（墙和远处留在暗里）
## 画面——曝光、环境光按倍数抬
func _readable(mat: ShaderMaterial, room_type: String) -> void:
	var r := readability(room_type)
	if not readable or r.is_empty() or not r.get("on", true): return
	for k in ["board_lift", "surround_dim", "pattern_damp", "grid_strength", "grid_width", "gutter", "checker"]:
		if r.has(k): mat.set_shader_parameter(k, float(r[k]))
	if r.has("grid_color"): mat.set_shader_parameter("grid_color", Color(str(r["grid_color"])))
	var sl: Dictionary = r.get("stage_light", {})
	if float(sl.get("energy", 0.0)) > 0.0:
		var spot := SpotLight3D.new()
		var hgt := float(sl.get("height", 7.0))
		var aim := Vector3(0, 0, float(sl.get("aim_z", 0.4)))
		spot.position = Vector3(0, hgt, float(sl.get("offset_z", 2.5)))
		add_child(spot)
		spot.look_at(aim)
		spot.light_color = Color(str(sl.get("color", "e8eeff")))
		spot.light_energy = float(sl["energy"])
		spot.light_specular = float(sl.get("specular", 0.0))   # 水面高光 + 辉光会把格子烧白（dev 笔记）
		spot.light_volumetric_fog_energy = 0.0
		spot.shadow_enabled = false
		spot.spot_range = hgt * 2.2
		spot.spot_attenuation = 0.0
		# 光圈半径 = 棋盘半对角线 × cover，边缘柔
		var reach := spot.position.distance_to(aim)
		spot.spot_angle = rad_to_deg(atan(board_width * 0.71 * float(sl.get("cover", 1.05)) / reach))
		spot.spot_angle_attenuation = float(sl.get("softness", 0.6))
	var env := get_parent().get_parent().get("env") as Environment
	if env:
		env.tonemap_exposure *= float(r.get("exposure", 1.0))
		env.ambient_light_energy *= float(r.get("ambient", 1.0))
		env.adjustment_contrast = float(r.get("contrast", env.adjustment_contrast))

## 故障房（策划案 26 §8）：没做完的白模场景。灰地面网格、灰方块墙、几块缺失贴图、悬浮的 TODO、坐标轴、平光
const GRID_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform float offset = 0.0;
uniform float width = 8.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float line(vec2 p, float k, float w) {
	vec2 g = abs(fract(p * k - 0.5) - 0.5) / fwidth(p * k);
	return 1.0 - clamp(min(g.x, g.y) - w, 0.0, 1.0);
}
void fragment() {
	vec2 p = wp.xz + vec2(offset);
	float inside = step(abs(wp.x), width * 0.5) * step(abs(wp.z), width * 0.5);
	vec3 c = mix(vec3(0.36, 0.365, 0.38), vec3(0.47, 0.47, 0.49), inside);
	c = mix(c, c * 0.84, line(p, 4.0, 0.0) * 0.6);
	c = mix(c, vec3(0.2, 0.2, 0.22), line(p, 1.0, 0.6) * (0.55 + 0.25 * inside));
	// 原点的两条轴线：x 红、z 蓝（编辑器里那样）
	float ax = 1.0 - clamp(abs(wp.z) / fwidth(wp.z) - 0.8, 0.0, 1.0);
	float az = 1.0 - clamp(abs(wp.x) / fwidth(wp.x) - 0.8, 0.0, 1.0);
	c = mix(c, vec3(0.75, 0.22, 0.22), ax * (1.0 - inside) * 0.9);
	c = mix(c, vec3(0.25, 0.4, 0.85), az * (1.0 - inside) * 0.9);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"""

func _note(txt: String, pos: Vector3, col := Color(0.92, 0.92, 0.95), size := 40, rot := 0.0, billboard := false) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = col
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.outline_size = 8
	l.position = pos
	l.rotation.y = rot
	l.double_sided = true
	l.shaded = false
	if billboard: l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(l)
	return l

func _gbox(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build_glitch() -> void:
	var h := board_width * 0.5
	var odd := 0.5 if int(board_width) % 2 == 1 else 0.0
	# 地面：一大块编辑器网格（棋盘上亮一点）
	var gs := Shader.new(); gs.code = GRID_SHADER
	var gm := ShaderMaterial.new(); gm.shader = gs
	gm.set_shader_parameter("offset", odd)
	gm.set_shader_parameter("width", board_width)
	var floor_mi := _gbox(self, Vector3(60, 0.42, 60), Vector3(0, -0.21, 0), gm)
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 墙：没贴图的灰方块，西、北、东、南（顺序跟 directions 对上，靠镜头那面会藏起来）
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.6, 0.6, 0.62); grey.roughness = 0.95
	grey.uv1_triplanar = true; grey.uv1_world_triplanar = true
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.42, 0.42, 0.45); dark.roughness = 0.95
	var miss := Models.missing_mat()
	var d := h + 1.25
	var wh := 2.7
	for i in 4:
		var wall := Node3D.new()
		add_child(wall)
		var along_x := i % 2 == 1
		var sg := -1.0 if i < 2 else 1.0
		var pos := Vector3(0, wh * 0.5, sg * d) if along_x else Vector3(sg * d, wh * 0.5, 0)
		var size := Vector3(2.0 * d + 0.2, wh, 0.2) if along_x else Vector3(0.2, wh, 2.0 * d + 0.2)
		var w := _gbox(wall, size, pos, grey)
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# 踢脚线：一条深一点的方块
		var skirt := size; skirt.y = 0.14
		if along_x: skirt.z = 0.26
		else: skirt.x = 0.26
		_gbox(wall, skirt, Vector3(pos.x, 0.07, pos.z), dark)
		walls.append(wall)
	# 缺失贴图：北墙一块（本来是窗户和夜空），西墙一块，东墙一块小的
	var win := _gbox(walls[1], Vector3(1.9, 1.0, 0.06), Vector3(1.2, 1.2, -d + 0.13), miss)
	win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gbox(walls[0], Vector3(0.06, 1.0, 1.3), Vector3(-d + 0.13, 1.1, -1.4), miss)
	_gbox(walls[2], Vector3(0.06, 0.7, 0.7), Vector3(d - 0.13, 1.7, -2.2), miss)
	# 悬浮的开发备注
	var n1 := _note("MISSING: night_sky.png", Vector3(1.2, 1.9, -d + 0.2), Color(1.0, 0.35, 1.0), 40)
	n1.reparent(walls[1])
	var n2 := _note("TODO: 墙纸", Vector3(-d + 0.15, 2.2, 0.6), Color(1.0, 0.9, 0.35), 52, PI * 0.5)
	n2.reparent(walls[0])
	var n3 := _note("placeholder", Vector3(-d + 0.15, 1.75, -1.4), Color(0.85, 0.85, 0.9), 44, PI * 0.5)
	n3.reparent(walls[0])
	var n4 := _note("// 这里放一张床", Vector3(-d + 0.15, 0.9, 2.2), Color(0.45, 1.0, 0.55), 40, PI * 0.5)
	n4.reparent(walls[0])
	var n5 := _note("[ERROR] wall_E.mat not found", Vector3(d - 0.15, 2.25, -2.2), Color(1.0, 0.35, 0.3), 32, -PI * 0.5)
	n5.reparent(walls[2])
	# 坐标轴（西北角）：红 X、绿 Y、蓝 Z
	var o := Vector3(d - 1.0, 0.02, -d + 0.6)
	var axes := [[Vector3(0.7, 0.05, 0.05), Vector3(0.35, 0, 0), Color(1, 0.15, 0.15), "X", Vector3(0.85, 0.05, 0)],
		[Vector3(0.05, 0.7, 0.05), Vector3(0, 0.35, 0), Color(0.2, 1, 0.25), "Y", Vector3(0, 0.85, 0)],
		[Vector3(0.05, 0.05, 0.7), Vector3(0, 0, 0.35), Color(0.25, 0.45, 1), "Z", Vector3(0, 0.05, 0.85)]]
	for ax in axes:
		var am := StandardMaterial3D.new()
		am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		am.albedo_color = ax[2]
		_gbox(self, ax[0], o + ax[1] + Vector3(0, 0.03, 0), am)
		_note(ax[3], o + ax[4] + Vector3(0, 0.03, 0), ax[2], 48, 0.0, true)
	var om := StandardMaterial3D.new(); om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; om.albedo_color = Color(0.95, 0.95, 0.95)
	_gbox(self, Vector3(0.09, 0.09, 0.09), o + Vector3(0, 0.03, 0), om)
	# 平光、灰背景（像编辑器的视口）
	var world := get_parent().get_parent()
	var env := world.get("env") as Environment
	if env:
		env.background_color = Color(0.24, 0.245, 0.26)
		env.ambient_light_color = Color(0.86, 0.87, 0.9)
		env.ambient_light_energy = 0.42
		env.tonemap_exposure = 0.85
		env.glow_intensity = 0.25
		env.glow_bloom = 0.0
		env.glow_hdr_threshold = 1.2
		env.ssao_radius = .5
		env.ssao_intensity = 1.4
		env.volumetric_fog_density = 0.0
		env.adjustment_contrast = 1.0
		env.adjustment_saturation = 1.0
	for light in world.get_children():
		if light is DirectionalLight3D:
			light.light_color = Color(1, 1, 1)
			light.light_energy = 0.68
			light.shadow_blur = 1.0
			light.look_at(Vector3(0.5, -1.0, 0.35))
		elif light is OmniLight3D or light is SpotLight3D:
			light.visible = false
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.92, 0.94, 1.0)
	fill.light_energy = 0.3
	add_child(fill)
	fill.look_at(Vector3(-0.5, -0.7, -0.6))
	_process(0.)

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	for i in walls.size():
		var axis: Vector3 = directions[i]
		# A low camera inside the room can see a far wall through the opposite wall.
		walls[i].visible = cam.global_position.dot(axis) < board_width*.5+.55
	if warm:
		warm.light_energy = 1.75+.095*sin(Time.get_ticks_msec()*.004)
	var t := Time.get_ticks_msec() * .001
	for f in flicker:
		var base: float = f[1]
		match f[2]:
			"fire": f[0].light_energy = base * (.86 + .1 * sin(t * 7.3) + .06 * sin(t * 17.9 + 1.3))
			"bulb": f[0].light_energy = base * (0.15 if fmod(t, 6.3) < .09 or absf(fmod(t, 6.3) - .25) < .05 else 1.0)
			"breath": f[0].light_energy = base * (.8 + .2 * sin(t * 1.3))
			"tv":
				# 电视的光：一跳一跳地抖（雪花），隔一阵整个暗一下又亮回来（换台似的）
				var fr := floorf(t * 12.0)
				var j := fposmod(sin(fr * 12.9898) * 43758.5453, 1.0)
				var dip := 0.35 if fmod(t, 5.3) < .12 else 1.0
				f[0].light_energy = base * (.78 + .22 * j) * dip
			"storm":
				var u := fmod(t, 9.7)
				f[0].light_energy = base * (1.0 if u < .07 or (u > .18 and u < .3) else 0.0)

