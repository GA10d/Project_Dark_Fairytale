// 烟、雾、毒气、云：柔和的圆形噪声粒子（普通混合）
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, unshaded;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 tint : source_color = vec4(0.6, 0.6, 0.65, 0.5);
uniform float emission = 0.0;
uniform float softness = 0.5;
varying float seed;
varying float life;
void vertex() {
	mat4 m = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	m = m * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
	seed = fract(float(INSTANCE_ID) * 0.7548776);
	life = INSTANCE_CUSTOM.y;
}
void fragment() {
	vec2 p = UV - 0.5;
	float n = texture(noise_tex, UV * 0.8 + vec2(seed * 3.0, TIME * 0.05 + seed)).r;
	float d = length(p) * 2.0 + (n - 0.5) * 0.7;
	float a = 1.0 - smoothstep(1.0 - softness, 1.0, d);
	float fade = smoothstep(0.0, 0.25, life) * (1.0 - smoothstep(0.6, 1.0, life));
	float band = floor(clamp(1.1-d,.0,1.)*5.)*.2;
	ALBEDO = tint.rgb * COLOR.rgb * (.61+band*.67 + emission*.45) + vec3(.035,.043,.038)*band;
	ALPHA = clamp(a * fade * tint.a * COLOR.a, 0.0, 1.0);
}
