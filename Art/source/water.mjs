// Match the displayed terrain, including intermediate states of a queued reaction.
export const banks=[
 ['_retire(old, animate)',`if old.has_meta("pool"):
			old.visible = false
			old.queue_free()
			_shore(c)
		else:
			_retire(old, animate)`],
 ['terrain[c] = n',`terrain[c] = n
	if n.has_meta("pool"):
		_shore(c)
		if animate: ripple(c)
		return`],
 ['pm.size = Vector2(0.98, 0.98)', 'pm.size = Vector2.ONE'],
 ['mi.name = "Surface"',`mi.name = "Surface"
	n.set_meta("pool", 2 if glow.g > 0.0 else 1)`],
 ['func _poison_pool()',`func _pool(c: Vector2i) -> float:
	var item: Node3D = terrain.get(c)
	return float(item.get_meta("pool",0)) if item else 0.

func _shore(center: Vector2i) -> void:
	# N,E,S,W / NE,SE,SW,NW. Corners fill a 2x2 interior, never bridge diagonal pools.
	for i in range(-1,2):
		for j in range(-1,2):
			var c := center + Vector2i(i,j)
			if _pool(c) == 0.: continue
			var mat := terrain[c].get_node("Surface").material_override as ShaderMaterial
			var x := Vector2i.RIGHT
			var z := Vector2i.DOWN
			mat.set_shader_parameter("sides", Vector4(_pool(c-z),_pool(c+x),_pool(c+z),_pool(c-x)))
			mat.set_shader_parameter("corners", Vector4(_pool(c+x-z),_pool(c+x+z),_pool(c-x+z),_pool(c-x-z)))

func _poison_pool()`]
]
export const water=[
 ['depth_draw_always','depth_draw_never'],
 ['varying vec3 wpos;',`uniform vec4 sides;
uniform vec4 corners;
varying vec3 wpos;`],
 ['vec2 c = UV - 0.5;', 'vec2 c = wpos.xz - MODEL_MATRIX[3].xz;'],
 [/NORMAL_MAP = [\s\S]*/,`vec2 p=abs(c);
	float toxin=step(.001,glow.g);
	float kind=toxin+1.;
	bool east=(c.x>0.?sides.y:sides.w)==kind;
	bool south=(c.y>0.?sides.z:sides.x)==kind;
	bool diag=(c.x>0.?(c.y>0.?corners.y:corners.x):(c.y>0.?corners.z:corners.w))==kind;
	vec2 edge_dist=.5-p;
	float d;
	if(east && south){
		d=diag?1.:length(edge_dist);
	}else if(east){d=edge_dist.y;}
	else if(south){d=edge_dist.x;}
	else{d=.343-length(max(p-.157,vec2(0.)));}
	// The same noise phase and window reflection on either side of every shared edge.
	float t=TIME*.41;
	float bend=(a.x+b.y-1.)*.056+.023*sin(22.*uv.x+7.*uv.y)+.012*sin(uv.y*34.-t)+.019*sin(uv.y*7.+uv.x*6.);
	float depth=d+clamp(bend,-.061,.056);
	float field=smoothstep(.084,.098,depth);
	float bank=(1.-smoothstep(.003,.019,abs(depth-.119)));
	vec2 pane=uv*vec2(1.13,.95)+vec2(uv.y*.29,bend*.33)+rings*.06;
	vec2 sash=abs(fract(pane+.26)-.5);
	float shine=(1.-smoothstep(.434,.47,max(sash.x,sash.y)))*smoothstep(-.72,.69,sin(uv.y*1.54-uv.x*1.34));
	float phase=fract(t+fract(dot(floor(MODEL_MATRIX[3].xz),vec2(.76,.37))));
	float wave=length((c-vec2(.091,-.05))*vec2(1.,1.16))-phase*.374;
	float crest=(1.-smoothstep(.001,.013,min(abs(wave),abs(wave+.047))))*(1.-smoothstep(.55,.96,phase))*smoothstep(.13,.31,phase);
	
	NORMAL_MAP=mix(a,b,.5);
	NORMAL_MAP_DEPTH=.125;
	ROUGHNESS=.18;
	SPECULAR=.27;
	ALBEDO=mix(deep.rgb,shallow.rgb,.54);
	vec3 sky=mix(vec3(.018,.14,.228),vec3(.103,.18,.008),toxin);
	EMISSION=sky*(.52+shine*1.28+bank*1.09+crest*.66+.51*rings)+glow.rgb*.21;
	ALPHA=field*.932;
}
`]]

