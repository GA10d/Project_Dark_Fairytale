extends Node3D
## 模型检视：把几个 assets/models 里的模型排成一排，三个角度各拍一张，存到 Game/_shots/models_<角度>.png。
## 运行：xvfb-run -a godot --path Game/godot --rendering-driver opengl3 res://tests/model_shots.tscn -- puffball windup ...

var cam := Camera3D.new()
var row := Node3D.new()

func _ready() -> void:
	var names := OS.get_cmdline_user_args()
	if names.is_empty(): names = PackedStringArray(["crawler"])
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.15, 0.19)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.72, 0.82)
	env.ambient_light_energy = 0.55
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
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.25, 0.22, 0.22)
	floor_mi.material_override = fm
	add_child(floor_mi)
	add_child(row)
	add_child(cam)
	cam.fov = 30
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../_shots"))
	for nm in names:
		for c in row.get_children(): c.queue_free()
		var n: Node3D = Models.make(nm)
		row.add_child(n)
		var tile := MeshInstance3D.new()
		var tm := PlaneMesh.new(); tm.size = Vector2(0.98, 0.98)
		tile.mesh = tm
		var m2 := StandardMaterial3D.new(); m2.albedo_color = Color(0.33, 0.3, 0.3)
		tile.material_override = m2
		tile.position.y = 0.002
		row.add_child(tile)
		var zoom := maxf(1.0, _height(n) / 1.05)   # 高个子（Boss）拉远一点，矮的照旧
		for v in [["front", 0.0, 0.45], ["three", 0.8, 0.75], ["back", PI + 0.5, 0.45]]:
			n.rotation.y = v[1]
			cam.position = Vector3(0, 0.45 + 2.6 * v[2], 2.6) * zoom
			cam.look_at(Vector3(0, 0.42 * zoom, 0))
			await get_tree().create_timer(0.25).timeout
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path("res://../_shots/model_%s_%s.png" % [nm, v[0]]))
	get_tree().quit()

func _height(n: Node3D) -> float:
	var top := 0.0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		top = maxf(top, bb.end.y)
	return top
