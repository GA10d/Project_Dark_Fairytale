extends Node3D
## 家具检视：把一栋房子的障碍家具（map_legend.json 的 props_by_room）排成一排，拍一张 Game/_shots/props_<房子>.png。
## 运行：xvfb-run -a godot --path Game/godot --rendering-driver opengl3 res://tests/prop_shots.tscn -- kitchen attic ...

var cam := Camera3D.new()
var row := Node3D.new()

func _ready() -> void:
	var rooms := OS.get_cmdline_user_args()
	var legend: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_legend.json"))
	if rooms.is_empty(): rooms = PackedStringArray(legend["props_by_room"].keys())
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.1, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.72, 0.82)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	we.environment = env
	add_child(we)
	for d in [[Color(1, 0.93, 0.85), 1.3, Vector3(-1, -1.4, -0.7)], [Color(0.6, 0.7, 1.0), 0.5, Vector3(1, -0.5, 1)]]:
		var l := DirectionalLight3D.new()
		l.light_color = d[0]; l.light_energy = d[1]
		add_child(l)
		l.look_at_from_position(Vector3.ZERO, d[2], Vector3.UP)
		l.shadow_enabled = true
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 40)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.2, 0.19, 0.2)
	floor_mi.material_override = fm
	add_child(floor_mi)
	add_child(row)
	add_child(cam)
	cam.fov = 30
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../_shots"))
	for room in rooms:
		for c in row.get_children(): c.queue_free()
		var names: Array = legend["props_by_room"].get(room, [])
		for i in names.size():
			var n := preload("res://night/props.gd").place(8, Vector2i(3, 0), names[i], Vector3((i - (names.size() - 1) * 0.5) * 1.25, 0, 0), room)
			n.rotation.y = 0.0
			row.add_child(n)
		var span := names.size() * 1.25
		cam.position = Vector3(0, span * 0.32 + 1.2, span * 0.62 + 1.5)
		cam.look_at(Vector3(0, 0.55, 0))
		await get_tree().process_frame
		await get_tree().create_timer(0.4).timeout
		var img := get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://../_shots/props_%s.png" % room))
		print("SHOT props_", room)
	get_tree().quit()
