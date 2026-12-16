// 火焰翅膀：由一根根羽毛组成。UV.x 羽根→羽尖，UV.y 羽毛横向；COLOR.r 是羽毛序号（控制展开先后）
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float open = 1.0;
uniform float intensity = 1.5;
varying float order;
void vertex() { order = COLOR.r; }
void fragment() {
	float t = TIME;
	float along = UV.x;
	float across = abs(UV.y - 0.5) * 2.0;
	// 火焰沿羽毛向外流
	float n = texture(noise_tex, vec2(along * 1.6 - t * 1.1, UV.y * 0.8 + order * 3.0)).r;
	float n2 = texture(noise_tex, vec2(along * 4.0 - t * 2.2, UV.y * 2.0 + order * 7.0)).r;
	// 羽毛形状：中线亮、边缘碎成火舌
	float edge = 1.0 - smoothstep(0.35 + 0.35 * n2, 1.0, across);
	float shaft = 1.0 - smoothstep(0.0, 0.18, across);
	// 按羽毛序号依次展开
	float ok = clamp(open * 1.5 - order * 0.5, 0.0, 1.15);
	float reveal = 1.0 - smoothstep(ok - 0.12, ok, along + (n - 0.5) * 0.15);
	float tip = 1.0 - smoothstep(0.75, 1.0, along + (n2 - 0.5) * 0.25);
	float root = smoothstep(0.0, 0.08, along);
	float m = edge * (0.35 + 0.75 * n) * reveal * tip * root;
	vec3 deep = vec3(0.46, 0.018, 0.005);
	vec3 mid = vec3(1.0, 0.38, 0.06);
	vec3 hot = vec3(1.0, 0.85, 0.45);
	vec3 c = mix(deep, mid, smoothstep(0.15, 0.6, m));
	c = mix(c, hot, shaft * smoothstep(0.4, 0.9, m) * (1.0 - along * 0.6));
	float spot = abs(along-.67)*8. + across*1.35;
	c = mix(c, vec3(1.,.61,.21),.75*(1.-smoothstep(.07,.16,abs(spot-.77))));
	c *= .17+.83*smoothstep(.4,.61,spot);
	ALBEDO = c * m * intensity*.77;
	ALPHA = clamp(m, 0.0, 1.0);
}
