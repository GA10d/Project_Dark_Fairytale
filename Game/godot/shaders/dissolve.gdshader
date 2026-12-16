// 单位死亡：从上往下溶解成灰烬，边缘发光
shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 albedo : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform vec4 edge_col : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float amount = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = texture(noise_tex, wpos.xz * 1.7 + wpos.y * 0.9).r;
	float v = n + (1.0 - clamp(wpos.y / 1.5, 0.0, 1.0)) * 0.5 - amount * 1.6;
	if (v < 0.0) discard;
	ALBEDO = albedo.rgb*mix(vec3(.098,.07,.126),vec3(1.),smoothstep(.0,.17,v));
	ROUGHNESS = 0.8;
	EMISSION = edge_col.rgb * (1.0 - smoothstep(0.0, 0.059, v)) * 3.7 * step(0.001, amount);
}
