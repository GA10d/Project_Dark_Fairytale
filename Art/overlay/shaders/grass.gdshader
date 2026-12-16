// 草叶：顶点风摆 + 根部暗、叶尖亮 + 背光透光
shader_type spatial;
render_mode cull_disabled;
uniform vec4 root_col : source_color = vec4(0.04, 0.09, 0.04, 1.0);
uniform vec4 tip_col : source_color = vec4(0.42, 0.55, 0.18, 1.0);
uniform float sway = 0.12;
uniform float burn = 0.0;      // 0..1 烧焦
uniform float shiver = 0.0;    // 单位踩进来时抖动
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = 1.0 - UV.y;
	float w = sin(TIME * 1.6 + wp.x * 1.3 + wp.z * 0.9) * 0.6 + sin(TIME * 3.3 + wp.x * 2.9 - wp.z * 1.7) * 0.25;
	w += sin(TIME * 25.0 + wp.x * 9.0) * shiver * 0.6;
	float bend = h * h;
	VERTEX.x += w * sway * bend;
	VERTEX.z += w * sway * 0.6 * bend;
	VERTEX.y *= 1.0 - burn * 0.55;
}
void fragment() {
	float h = 1.0 - UV.y;
	vec3 c = mix(root_col.rgb, tip_col.rgb, smoothstep(0.0, 1.0, h));
	c = mix(c, vec3(0.03, 0.02, 0.015), burn);
	ALBEDO = c * vec3(1.04,.85,1.24);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = tip_col.rgb * 0.35 * (1.0 - burn);
	EMISSION = c*.29*(1.-burn) + vec3(1.0, 0.3, 0.05) * burn * h * 1.5 * (0.6 + 0.4 * sin(TIME * 7.0 + UV.x * 20.0));
}
