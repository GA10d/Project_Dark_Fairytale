extends RefCounted
# All spell graphics are transient children. They never own rules or input.
static func campfire(parent: Node3D, tint := []) -> void:
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections := [Vector3(0,0,.14),Vector3(-.028,.19,.24),Vector3(.036,.45,.13),Vector3(-.064,.71,.067),Vector3(.064,1.,0)]
	for k in sections.size()-1:
		var row := []
		for j in [k,k+1]:
			var q: Vector3 = sections[j]
			for i in 5:
				var a: float = TAU*i/5.+float(j)*.32
				row.append(Vector3(q.x+cos(a)*q.z,q.y,sin(a)*q.z))
		for i in 5:
			var b := (i+1)%5
			for j in [i,b,i+5] if k==3 else [i,b,i+5,b,b+5,i+5]:
				geometry.add_vertex(row[j])
	geometry.generate_normals()
	var mesh := geometry.commit()
	for i in 7:
		var flame := MeshInstance3D.new()
		flame.mesh = mesh
		var shader := ShaderMaterial.new()
		shader.shader = preload("res://night/cinder.gdshader")
		shader.set_shader_parameter("offset",2.31*i)
		if tint.size() == 3:
			shader.set_shader_parameter("tip",tint[0])
			shader.set_shader_parameter("body",tint[1])
			shader.set_shader_parameter("core",tint[2])
		flame.material_override = shader
		flame.rotation.y = 2.38*i
		flame.position = Vector3(cos(i*1.047),0.,sin(i*1.047))*(.0 if i==6 else .186)
		flame.scale = Vector3(.57,.28+.22*absf(sin(i*13.)),.57) if i<6 else Vector3(.82,.71,.88)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(flame)

static func annotate(layer: String, target) -> void:
	# 参数不标类型：延迟调用到这里时节点可能已经被清掉，带类型的参数会在检查之前就报错
	if not is_instance_valid(target) or target.is_queued_for_deletion(): return
	var node := target as Node3D
	if node == null or not node.is_inside_tree(): return
	if node.has_meta("billboard_row"):
		var cam := node.get_viewport().get_camera_3d()
		if cam: node.global_basis=cam.global_basis
		for glyph in node.get_children():
			if glyph is Sprite3D:
				glyph.pixel_size*=.52 if layer=="preview" else .59
			elif glyph is Label3D: glyph.pixel_size*=.69
			glyph.position.x*=.83
		if layer=="intent":
			node.position += Vector3(.256,-.285,.28)
		return
	if layer not in ["intent","preview"]: return
	var children := node.get_children()
	if children.size()<3 or not children.back() is Sprite3D: return
	var last := children.size()-2
	if not children[0] is MeshInstance3D or not children[last] is MeshInstance3D: return
	var start: Vector3 = children[0].position
	var finish: Vector3 = children[last].position
	var path := finish-start
	if path.length_squared()<.01: return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("f05b51") if layer=="intent" else Color("ffeed3")
	var dash := BoxMesh.new()
	dash.size = Vector3(.021,.011,.105)
	for i in last+1:
		var mi := children[i] as MeshInstance3D
		if not mi: continue
		mi.visible = i>1 and i<last-1
		mi.mesh = dash
		mi.material_override = mat
		mi.position = start.lerp(finish,float(i)/last)
		mi.rotation.y = atan2(path.x,path.z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tip := children.back() as Sprite3D
	tip.position -= path.normalized()*.29
	tip.pixel_size = .00245

