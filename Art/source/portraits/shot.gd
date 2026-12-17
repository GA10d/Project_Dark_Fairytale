extends SceneTree
## 把 assets/models/<kind>.glb 拍成透明底 3/4 半身像：/tmp/work/portrait/<kind>_raw.png
func _init() -> void:
	var kinds := OS.get_cmdline_user_args()
	root.transparent_bg = true
	root.size = Vector2i(1024, 1024)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.72, 0.85)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	root.add_child(we)
	for d in [[Color(1, 0.9, 0.8), 1.5, Vector3(-1, -1.0, -1.2)], [Color(0.6, 0.75, 1.0), 0.9, Vector3(1.2, -0.3, 0.6)]]:
		var l := DirectionalLight3D.new()
		l.light_color = d[0]; l.light_energy = d[1]
		root.add_child(l)
		l.look_at_from_position(Vector3.ZERO, d[2], Vector3.UP)
	await process_frame
	var cam := Camera3D.new()
	cam.fov = 26
	root.add_child(cam)
	for k in kinds:
		var ps: PackedScene = load("res://assets/models/%s.glb" % k)
		var n: Node3D = ps.instantiate()
		root.add_child(n)
		n.rotation_degrees.y = 28
		await process_frame
		var ab := AABB()
		var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = mi.global_transform * mi.get_aabb()
			ab = b if first else ab.merge(b)
			first = false
		var h := ab.size.y
		var c := ab.get_center() + Vector3(0, h * 0.08, 0)
		cam.look_at_from_position(c + Vector3(0, h * 0.12, h * 2.6), c, Vector3.UP)
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/work/portrait/%s_raw.png" % k)
		n.queue_free()
	quit()
