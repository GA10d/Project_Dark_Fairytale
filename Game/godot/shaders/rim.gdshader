shader_type spatial;
// 暗色单位的月光描边（乌鸦、窗帘后的影子）：夜景里黑模型看不清，叠一层加法的菲涅尔边光 + 一点点底亮。
// 作为 UnitView 闪白材质（material_overlay）的 next_pass 画在模型上。
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec4 col : source_color = vec4(0.6, 0.72, 1.0, 1.0);
uniform float power = 2.4;
uniform float strength = 0.75;
uniform float fill = 0.08;

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), power);
	ALBEDO = col.rgb * (f * strength + fill);
}
