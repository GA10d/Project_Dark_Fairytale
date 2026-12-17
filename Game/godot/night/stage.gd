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
const SCENE_OF := {"nursery": 0, "bathroom": 1, "attic": 2}

func build(width: int, room_type := "") -> void:
	board_width = float(width)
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

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	for i in walls.size():
		var axis: Vector3 = directions[i]
		# A low camera inside the room can see a far wall through the opposite wall.
		walls[i].visible = cam.global_position.dot(axis) < board_width*.5+.55
	if warm:
		warm.light_energy = 1.75+.095*sin(Time.get_ticks_msec()*.004)

