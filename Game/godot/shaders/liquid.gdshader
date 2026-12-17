// 水洼 / 毒池：双层法线流动 + 菲涅尔 + 屏幕空间反射（环境开了 SSR）
shader_type spatial;
render_mode blend_mix, specular_schlick_ggx, cull_back, depth_draw_never;
uniform sampler2D n1 : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D n2 : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec4 deep : source_color = vec4(0.02, 0.06, 0.09, 1.0);
uniform vec4 shallow : source_color = vec4(0.12, 0.32, 0.42, 1.0);
uniform vec4 glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float flow = 1.0;
uniform float edge = 0.14;
uniform float ripple = 0.0;
uniform float shock = 0.0;   // 通电：0..1，水面爬满电弧
uniform vec4 sides;
uniform vec4 corners;
varying vec3 wpos;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
// 电弧：两组噪声等值线，按屏幕像素算线宽（不管离多远都是细线），每秒跳 16 次形状
float iso(float v, float px) { return 1.0 - smoothstep(0.6, 1.0 + px, abs(v - 0.5) / max(fwidth(v), 1e-4)); }
float arcs(vec2 p, float tk) {
	float v = vnoise(p * 2.6 + tk * 1.7) * 0.62 + vnoise(p * 6.0 - tk * 0.9) * 0.38;
	float w = vnoise(p * 4.0 + vec2(tk * 0.31, -tk * 0.77) + 9.0) * 0.62 + vnoise(p * 8.0 + tk) * 0.38;
	return max(iso(v, 1.2), iso(w, 0.6) * 0.7);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = wpos.xz;
	vec2 c = wpos.xz - MODEL_MATRIX[3].xz;
	float rings = sin(length(c) * 40.0 - TIME * 8.0) * ripple * exp(-length(c) * 4.0);
	vec3 a = texture(n1, uv * 0.55 + TIME * vec2(0.025, 0.018) * flow).rgb;
	vec3 b = texture(n2, uv * 0.9 - TIME * vec2(0.018, 0.03) * flow).rgb;
	vec2 p=abs(c);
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
	if (shock > 0.001) {
		float tk = floor(TIME * 16.0);
		float arc = arcs(uv, tk);
		float pulse = 0.75 + 0.25 * sin(TIME * 41.0);
		vec3 ec = vec3(0.55, 0.8, 1.0);
		EMISSION += ec * shock * (arc * 3.2 * pulse + 0.12 + bank * 1.2);
	}
	ALPHA=field*.932;
}
