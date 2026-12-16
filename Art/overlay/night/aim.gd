extends RefCounted
static func arc(start:Vector3, end:Vector3) -> Node3D:
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.65,.67,.121)
	var d := (end-start)
	var sideways := Vector3(-d.z,0.,d.x).normalized()
	var count := maxi(7,ceili(d.length()*6.))
	var lift := minf(d.length()*.236,1.12)
	for i in range(1,count):
		var a := float(i)/count
		var b := minf(1.,(i+.63)/count)
		var p := start.lerp(end,a)+Vector3.UP*lift*4.*a*(1.-a)
		var q := start.lerp(end,b)+Vector3.UP*lift*4.*b*(1.-b)
		var w := sideways*.015
		if i==count-1:
			for v in [p-sideways*.087,p+sideways*.087,end]: st.add_vertex(v)
		else:
			for v in [p-w,p+w,q-w,q-w,p+w,q+w]: st.add_vertex(v)
	mi.mesh=st.commit()
	mi.material_override=mat
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

