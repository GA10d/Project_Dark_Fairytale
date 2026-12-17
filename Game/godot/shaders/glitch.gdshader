shader_type spatial;
// 故障白模（策划案 26 §8）：灰白模 + 边上的 RGB 错位（洋红 / 青）+ 扫描线 + 一条一条闪的故障色带
// （洋红 #ff00ff / 青 #00ffff / 绿 #00ff66 / 黑）+ 偶尔整段横着错开、整只消失一帧。
// 所有带 glitch 标记的单位用它（UnitView 的 material_override）；家具白模也可以用，strength 调低。
render_mode cull_back, depth_draw_opaque;

uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
uniform vec4 base : source_color = vec4(0.46, 0.46, 0.49, 1.0);
uniform float grid = 6.0;       // 白模网格：每米几格

varying vec3 obj;
varying vec3 obj_n;

float h11(float n) { return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453); }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453); }

void vertex() {
	obj = VERTEX;
	obj_n = NORMAL;
	// 一阵一阵的：大约 1/4 的时间在"抽"，抽的时候随机几条横切片左右错开
	float ts = floor(TIME * 14.0);
	float burst = step(0.74, h11(floor(TIME * 4.0) + 7.0));
	float band = floor(VERTEX.y * 9.0);
	if (h21(vec2(band, ts)) > 0.72) {
		VERTEX.x += (h21(vec2(band + 3.0, ts)) - 0.5) * 0.22 * strength * burst;
	}
}

void fragment() {
	float ts = floor(TIME * 12.0);
	// 偶尔整只消失一帧
	if (h11(ts * 0.37 + 3.1) < 0.02 * strength) discard;
	// 白模网格（只画在跟面平行的两个方向上）
	vec3 g = abs(fract(obj * grid) - 0.5);
	vec3 an = abs(obj_n);
	float ln = 0.0;
	if (an.x < 0.6) ln = max(ln, smoothstep(0.44, 0.49, g.x));
	if (an.y < 0.6) ln = max(ln, smoothstep(0.44, 0.49, g.y));
	if (an.z < 0.6) ln = max(ln, smoothstep(0.44, 0.49, g.z));
	vec3 col = base.rgb * (1.0 - 0.22 * ln);
	// 扫描线
	float scan = 1.0 - 0.14 * strength * (0.5 + 0.5 * sin(FRAGCOORD.y * 1.7 + TIME * 6.0));
	// 故障色带：屏幕上一条一条，每 1/12 秒换一次
	float band = floor(FRAGCOORD.y / 7.0);
	float r = h21(vec2(band, ts));
	float pick = h21(vec2(band * 1.7, ts + 5.0));
	vec3 tint = pick < 0.36 ? vec3(1.0, 0.0, 1.0) : (pick < 0.68 ? vec3(0.0, 1.0, 1.0) : (pick < 0.86 ? vec3(0.0, 1.0, 0.4) : vec3(0.0)));
	float on = step(0.78 - 0.14 * strength, r) * strength;
	// 整只闪一下故障色
	float gp = h11(ts + 11.0);
	if (gp > 0.93) {
		tint = gp > 0.965 ? vec3(1.0, 0.0, 1.0) : vec3(0.0, 1.0, 1.0);
		on = 0.55 * strength;
	}
	// RGB 错位：轮廓左边洋红、右边青
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	vec3 split = vec3(1.0, 0.0, 1.0) * smoothstep(0.05, 0.7, -NORMAL.x) * rim + vec3(0.0, 1.0, 1.0) * smoothstep(0.05, 0.7, NORMAL.x) * rim;
	ALBEDO = mix(col, tint, on * 0.85) * scan;
	EMISSION = (split * 2.0 + tint * on * 1.3) * strength;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
