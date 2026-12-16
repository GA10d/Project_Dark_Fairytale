// 蝉蛹薄膜：红色半透明、脉络、菲涅尔辉光，grow 控制从下往上长出，crack 控制裂纹发光
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always, specular_schlick_ggx;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 base : source_color = vec4(0.55, 0.03, 0.02, 0.55);
uniform vec4 vein : source_color = vec4(1.0, 0.35, 0.1, 1.0);
uniform float grow = 1.0;
uniform float crack = 0.0;
uniform float pulse = 0.0;
varying vec3 lpos;
void vertex() { lpos = VERTEX; }
void fragment() {
	float n = texture(noise_tex, UV * vec2(3.0, 2.0) + vec2(0.0, TIME * 0.03)).r;
	float n2 = texture(noise_tex, UV * vec2(9.0, 5.0)).r;
	float veins = smoothstep(0.47, 0.5, n) * (1.0 - smoothstep(0.5, 0.53, n));
	float h = clamp(lpos.y / 1.6, 0.0, 1.0);
	float shown = 1.0 - smoothstep(grow - 0.08, grow, h + (n - 0.5) * 0.12);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float cracks = (1.-smoothstep(.001,.004+crack*.072,abs(n2-.5)))*step(.01,crack);
	vec3 c = base.rgb + vein.rgb * veins * 0.6;
	ALBEDO = c;
	ROUGHNESS = 0.25;
	EMISSION = vein.rgb * (veins * .84 + fres * .96 + pulse * 1.25) + vec3(1.0, 0.75, 0.4) * cracks * 4.8;
	ALPHA = clamp((base.a + fres * 0.4 + veins * 0.3) * shown, 0.0, 1.0);
}
