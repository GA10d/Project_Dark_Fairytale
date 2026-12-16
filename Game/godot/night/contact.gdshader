shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
void fragment(){
	float r=length((UV-.5)*vec2(1.83,2.19));
	ALBEDO=vec3(.003,.004,.013);
	ALPHA=.51*(1.-smoothstep(.03,.94,r))+.21*(1.-smoothstep(.1,.45,r));
}
