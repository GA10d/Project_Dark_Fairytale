shader_type spatial;
render_mode unshaded,cull_disabled;
varying float index;
void vertex(){index=COLOR.r;}
void fragment(){
	float across=abs(UV.y-.5)*2.;
	float tooth=fract(UV.x*9.+index*4.);
	if(across>.91-.18*tooth || UV.x>.99) discard;
	float shaft=1.-smoothstep(.03,.10,across);
	float eye=abs(UV.x-.65)*7.2+across;
	float band=1.-smoothstep(.05,.21,abs(eye-.77));
	ALBEDO=vec3(.025+shaft*.91+band*.63+step(.81,UV.x)*.21);
}
