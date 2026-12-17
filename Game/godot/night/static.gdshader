shader_type spatial;
render_mode unshaded, cull_disabled;
// 雪花屏：电视（tv / crt 单位、客厅墙边那台）的屏幕。uv 取自屏幕部件的本地坐标（模型里屏幕是 x-y 平面、朝 +Z），
// 不需要贴图坐标。噪点按帧跳、横向扫描线、一条慢慢往上滚的亮带、边角发暗；eyes > 0 时雪花里浮出两只苍白的眼睛。

uniform vec2 size = vec2(0.38, 0.3);       // 屏幕宽高（米）
uniform vec2 center = vec2(0.0);           // 屏幕中心在网格本地坐标里的位置（墙上的电视用；单位的屏幕部件原点就在中心）
uniform vec3 tint : source_color = vec3(0.66, 0.82, 1.0);
uniform float energy = 2.2;
uniform float eyes = 0.0;                  // 0 = 没有眼睛，1 = 清清楚楚
uniform float flicker = 1.0;               // 0 = 屏幕关着（暗）

varying vec2 suv;

void vertex() {
	suv = (VERTEX.xy - center) / size + 0.5;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float fr = floor(TIME * 24.0);
	vec2 cell = floor(suv * vec2(56.0, 42.0));
	float n = hash(cell + fr * vec2(7.13, 3.71));
	n = mix(n, hash(cell * 1.7 + fr), 0.35);
	// 扫描线 + 滚动亮带
	float scan = 0.8 + 0.2 * sin(suv.y * 130.0);
	float band = smoothstep(0.0, 0.12, 0.12 - abs(fract(suv.y - TIME * 0.18) - 0.5) * 0.6);
	float v = n * scan + band * 0.35;
	// 帧间整体亮度抖动
	v *= 0.85 + 0.15 * hash(vec2(fr, 1.0));
	// 眼睛：两个椭圆，里面雪花变淡、发出均匀的苍白光，中间一点黑瞳
	if (eyes > 0.0) {
		float blink = step(0.06, fract(TIME * 0.17 + 0.3));
		for (int i = 0; i < 2; i++) {
			vec2 c = vec2(i == 0 ? 0.33 : 0.67, 0.58);
			vec2 d = (suv - c) / vec2(0.12, 0.085 * blink + 0.004);
			float e = 1.0 - smoothstep(0.75, 1.0, length(d));
			float pupil = 1.0 - smoothstep(0.18, 0.32, length((suv - c - vec2(0.0, -0.01)) / vec2(0.05, 0.07)));
			v = mix(v, 1.25 - pupil * 1.2, e * eyes);
		}
	}
	// 边角暗下去（显像管）
	vec2 q = suv * 2.0 - 1.0;
	float vig = clamp(1.0 - dot(q * q, q * q) * 0.55, 0.0, 1.0);
	v *= vig;
	vec3 col = tint * v * energy * flicker + vec3(0.02, 0.03, 0.05);
	ALBEDO = col;
}
