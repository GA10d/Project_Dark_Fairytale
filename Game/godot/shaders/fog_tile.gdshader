// 雾 / 毒雾 / 乌云底雾：一格一块的雾层（几层水平薄片叠成雾块）。
// 透明度只在本格方框内，最底层画一圈细框，一眼能看出雾占了哪几格。
// 噪声按世界坐标取，相邻的雾格连成一片，但边框仍然分得清。
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 tint : source_color = vec4(0.75, 0.78, 0.85, 0.45);
uniform vec4 rim_col : source_color = vec4(0.85, 0.88, 0.95, 0.6);
uniform float layer = 0.0;   // 0 = 贴地层（带边框），1 = 最高层
uniform float fade = 1.0;    // 整体淡入淡出
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float r = max(q.x, q.y);
	float aa = max(0.004, fwidth(r));
	// 雾身：收在格子里，边缘柔一点但不越界
	float inside = 1.0 - smoothstep(0.78 + 0.08 * layer, 0.95, r);
	vec2 w = wpos.xz;
	float n1 = texture(noise_tex, w * 0.32 + vec2(TIME * 0.035, TIME * 0.021) + layer * 0.37).r;
	float n2 = texture(noise_tex, w * 0.75 - vec2(TIME * 0.05, -TIME * 0.03) + layer * 0.61).r;
	float cloud = smoothstep(0.28, 0.72, n1 * 0.6 + n2 * 0.5);
	float body = (0.35 + 0.65 * cloud) * inside * (1.0 - layer * 0.6);
	// 贴地层：细框 + 四角加粗，和格子标记同一种语言
	float ground = 1.0 - step(0.01, layer);
	float rim = 1.0 - smoothstep(0.012, 0.012 + aa, abs(r - 0.955));
	float corner = smoothstep(0.62, 0.8, min(q.x, q.y)) * (1.0 - smoothstep(0.93, 0.97 + aa, r));
	float edge = (rim * 0.7 + corner * 0.5) * ground;
	ALBEDO = mix(tint.rgb * (0.85 + 0.3 * n2), rim_col.rgb, clamp(edge * 1.5, 0.0, 1.0));
	ALPHA = clamp((body * tint.a + edge * rim_col.a) * fade, 0.0, 1.0);
}
