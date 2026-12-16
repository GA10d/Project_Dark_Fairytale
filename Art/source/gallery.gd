extends Node3D
# Neutral light inspection of the real, imported meshes. No placeholder geometry.
var camera := Camera3D.new()
var group := Node3D.new()
func key(col:Color,e:float,dir:Vector3,shadows:=false)->void:
	var lamp:=DirectionalLight3D.new()
	add_child(lamp)
	lamp.light_color=col
	lamp.light_energy=e
	lamp.look_at(dir)
	lamp.shadow_enabled=shadows
	lamp.shadow_blur=2.
func shot(id:String)->void:
	await get_tree().create_timer(.25).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../_shots/"+id+".png"))
	print("SHOT ",id)
func arrange(kinds:Array,spin:float,scale_y:float,span:float,hero:=false)->void:
	for n in group.get_children(): n.queue_free()
	camera.size=span*9./16.
	camera.position=Vector3(0,2.25+scale_y,7.)
	camera.look_at(Vector3(0,scale_y,0))
	for i in kinds.size():
		var nm:=str(kinds[i])
		var path:=("res://assets/models/" if hero else "res://night/")+nm+".glb"
		var n:Node3D=load(path).instantiate()
		group.add_child(n)
		n.position.x=(i-(kinds.size()-1.)*.5)*span/kinds.size()
		n.rotation.y=spin
		if nm=="lamplighter" or nm=="poison01":n.rotation.y-=.28
func _ready()->void:
	var world:=WorldEnvironment.new()
	world.environment=Environment.new()
	var env:=world.environment
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("bcbdd3")
	env.ambient_light_energy=.37
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.ssao_enabled=true
	env.ssao_radius=.31
	env.ssao_intensity=2.3
	add_child(world)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	add_child(group)
	key(Color("fff1d4"),1.07,Vector3(.8,-1.,-.71),true)
	key(Color("7eafff"),.75,Vector3(-.9,-.62,.45))
	key(Color("ffc389"),.95,Vector3(.46,-.22,1.))
	var floor_mesh:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(66,66)
	floor_mesh.mesh=plane
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("212735")
	mat.roughness=1.
	mat.metallic_specular=0.
	floor_mesh.material_override=mat
	add_child(floor_mesh)
	var cast:=["fire01","poison01","water01","elec01"]
	arrange(cast,-.43,.649,4.42,true)
	await shot("portraits")
	arrange(cast,PI+.14,.643,4.42,true)
	await shot("backs")
	arrange(["lamplighter","crawler","spitter","roller","globe"],-.328,.63,5.88,true)
	await shot("foes")
	arrange(["prop_bed","prop_wardrobe","prop_rocking_horse","prop_blocks","prop_toybox","prop_desk"],-.51,.61,6.51,true)
	await shot("furniture")
	arrange(["stool","duck","laundry","bottles","towels"],-.54,.438,4.93)
	await shot("bathware")
	arrange(["castle","chess","orrery","atlas","telescope"],-.42,.53,4.83)
	await shot("toys")
	group.hide()
	var files:=DirAccess.get_files_at("res://assets/icons")
	var count:=0
	for f in files:
		if not f.ends_with(".svg"):continue
		var tex:=Icons.tex(f.get_basename())
		if not tex or tex.get_image().get_used_rect().size.x<4:push_error("Empty glyph ",f)
		var icon:=TextureRect.new()
		icon.texture=tex
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.position=Vector2(110+count%13*110,129+floori(count/13.)*176)
		icon.size=Vector2(66,66)
		icon.modulate=Color("ffc385") if count%2==0 else Color("a6cfed")
		add_child(icon)
		var label:=Label.new()
		label.text=f.get_basename()
		label.position=icon.position+Vector2(-20,84)
		label.size=Vector2(106,30)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size",14)
		add_child(label)
		count+=1
	print("PASS glyphs ",count)
	await shot("symbols")
	get_tree().quit()

