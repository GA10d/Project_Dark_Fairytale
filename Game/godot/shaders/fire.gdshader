// 火焰粒子：程序生成的火舌，加法混合 + HDR，交给 Glow 出辉光
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 col_core : source_color = vec4(1.0, 0.86, 0.45, 1.0);
uniform vec4 col_mid : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform vec4 col_edge : source_color = vec4(0.55, 0.04, 0.02, 1.0);
uniform float intensity = 2.2;
uniform float billboard = 1.0;
varying float seed;
varying float life;
void vertex() {
	if (billboard > 0.5) {
		mat4 m = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		m = m * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
		MODELVIEW_MATRIX = VIEW_MATRIX * m;
	}
	seed = fract(float(INSTANCE_ID) * 0.6180339);
	life = INSTANCE_CUSTOM.y;
}
void fragment() {
	vec2 uv = UV;
	float t = TIME * 1.4 + seed * 17.0;
	float n1 = texture(noise_tex, uv * vec2(0.9, 0.7) + vec2(seed, -t * 0.9)).r;
	float n2 = texture(noise_tex, uv * vec2(1.7, 1.3) + vec2(-seed, -t * 1.6)).r;
	float n = n1 * 0.65 + n2 * 0.35;
	vec2 p = uv - vec2(0.5, 0.72);
	p.x *= 1.0 + (1.0 - uv.y) * 1.4;           // 上窄下宽
	p.x += (n - 0.5) * 0.35 * (1.0 - uv.y);      // 火舌摆动
	float d = length(p * vec2(2.1, 1.35));
	float shape = 1.0 - smoothstep(0.25, 0.95, d + (n - 0.5) * 0.55 + (1.0 - uv.y) * 0.08);
	float fade = smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.55, 1.0, life));
	float m = shape * fade * COLOR.a;
	vec3 c = mix(col_edge.rgb, col_mid.rgb, smoothstep(0.05, 0.45, m));
	c = mix(c, col_core.rgb, smoothstep(0.5, 0.95, m));
	ALBEDO = c * COLOR.rgb * intensity * .81;
	ALPHA = smoothstep(.13,.33,m)*fade;
}
