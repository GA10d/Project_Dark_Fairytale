extends RefCounted
## A short cut on the burst beat. The isolated camera photographs the current
## rigid pose and the same feather meshes that are unfolding in the live scene.
static func play(screen: ScreenFX, actor: UnitView) -> void:
	var plate := ColorRect.new()
	plate.name = "MetamorphosisImpact"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://night/impact_ink.gdshader")
	plate.material = ink
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	# Fixed framing in the shot. The surrounding plate expands for wider displays.
	viewport.size = Vector2i(960, 640)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	plate.add_child(viewport)
	var subject := Node3D.new()
	viewport.add_child(subject)
	# World orientation is deliberately frontal at this cut. Child transforms
	# include rigid animation and the authored offsets below the model root.
	var inv := actor.model.global_transform.affine_inverse()
	for original in actor.model.find_children("*","MeshInstance3D",true,false):
		var part := original as MeshInstance3D
		if not part.is_visible_in_tree() or not part.mesh: continue
		var snap := MeshInstance3D.new()
		snap.mesh = part.mesh
		snap.transform = inv * part.global_transform
		if actor.wings.is_ancestor_of(part):
			var feather := ShaderMaterial.new()
			feather.shader = preload("res://night/impact_feather.gdshader")
			snap.material_override = feather
		subject.add_child(snap)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.72
	camera.look_at_from_position(Vector3(.08,1.59,6.),Vector3(0,1.49,0))
	var key := DirectionalLight3D.new()
	viewport.add_child(key)
	key.rotation_degrees = Vector3(-31,21,0)
	key.light_energy = 1.6
	screen.rect.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ink.set_shader_parameter("figure",viewport.get_texture())
	# Finish the offscreen exposure before showing its first frame.
	plate.self_modulate.a=0.
	await RenderingServer.frame_post_draw
	if not is_instance_valid(plate): return
	plate.self_modulate.a=1.
	await RenderingServer.frame_post_draw
	if not is_instance_valid(plate): return
	await plate.get_tree().create_timer(.072,false,false,true).timeout
	if not is_instance_valid(plate): return
	ink.set_shader_parameter("afterimage",true)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(plate): return
	await plate.get_tree().create_timer(.061,false,false,true).timeout
	if is_instance_valid(plate): plate.queue_free()

