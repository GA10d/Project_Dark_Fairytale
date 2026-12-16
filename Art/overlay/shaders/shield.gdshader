// 护盾：菲涅尔气泡 + 六边形纹 + 受击闪光
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.55, 0.2, 1.0);
uniform float hit = 0.0;
uniform float strength = 1.0;
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec2 uv = UV * vec2(18.0, 9.0);
	vec2 g = abs(fract(uv + vec2(0.5 * floor(uv.y), 0.0)) - 0.5);
	float hex = smoothstep(0.42, 0.5, max(g.x, g.y));
	float sweep = 1.-smoothstep(.01,.11,abs(fract(UV.y-TIME*.32)-.5));
	float stitch = smoothstep(.27,.39,abs(g.x+g.y-.5));
	ALBEDO = col.rgb * (fres*(.56+.44*hex)+stitch*.041+sweep*.125+hit*.92) * strength;
	ALPHA = 1.0;
}
