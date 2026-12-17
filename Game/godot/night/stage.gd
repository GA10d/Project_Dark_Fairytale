extends Node3D
## One continuous floor at y=0. All props and terrain still belong to BoardView.
var walls: Array[Node3D] = []
var directions := [Vector3.LEFT,Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK]
var board_width: float
var warm: OmniLight3D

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
var flicker: Array = []      # [灯, 基础亮度, 方式]
var tv_screen: Dictionary = {}   # 墙名 -> 墙上电视屏幕的 {x, y, w, h, energy}（客厅）

static func _read_houses() -> Dictionary:
	var f := FileAccess.open("res://data/scenery.json", FileAccess.READ)
	if f == null: return {}
	var d = JSON.parse_string(f.get_as_text())
	return d.get("houses", {}) if d is Dictionary else {}

static func scene_of(room_type: String) -> String:
	return str(HOUSES.get(room_type, {}).get("scene", room_type)) if HOUSES.has(room_type) else ""

func build(width: int, room_type := "") -> void:
	board_width = float(width)
	if HOUSES.has(room_type):
		_build_house(HOUSES[room_type])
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
func _build_house(cfg: Dictionary) -> void:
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

