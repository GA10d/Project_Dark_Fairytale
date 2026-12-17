// 地形底座（data/scenery.json readability.terrain_base）：每种地形一块自己颜色的底，贴在地板上、地形模型下面。
// 同种地形连成一片时底座连起来，只描外圈（sides/corners = 邻格是不是同种地形，和水面的 shore 一样）。
// 花纹按世界坐标画，所以连成一片时花纹也是连着的；花纹给分不清颜色的人再多一道区别。
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 col : source_color = vec4(.4, .8, .3, 1.);
uniform vec4 edge_col : source_color = vec4(.6, 1., .5, 1.);
uniform float fill = .3;          // 底色不透明度
uniform float edge = .85;         // 外圈不透明度
uniform float edge_width = .07;   // 外圈宽（格子半宽 = 1）
uniform float inset = .86;        // 底座占格子多大（1 = 贴满格线）
uniform float corner = .2;        // 圆角
uniform int pattern = 0;          // 0 无 1 圆点 2 竖纹 3 交叉线 4 斜条 5 波纹 6 横纹
uniform float pattern_alpha = .3;
uniform float pattern_scale = 5.; // 每格几道
uniform vec4 sides = vec4(0.);    // 北 东 南 西 连着同种地形 = 1
uniform vec4 corners = vec4(0.);  // 东北 东南 西南 西北

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

float rbox(vec2 p, vec2 lo, vec2 hi, float r) {
	vec2 c = (lo + hi) * .5;
	vec2 h = (hi - lo) * .5 - r;
	vec2 d = abs(p - c) - h;
	return length(max(d, 0.)) + min(max(d.x, d.y), 0.) - r;
}

float line(float v, float w) {
	float f = abs(fract(v) - .5);
	float aa = max(fwidth(v), .001);
	return 1. - smoothstep(w - aa, w + aa, f);
}

void fragment() {
	vec2 p = (UV - .5) * 2.;           // x 东，y 南
	float r = corner;
	float out_ = 1.4;
	vec2 lo = vec2(sides.w > .5 ? -out_ : -inset, sides.x > .5 ? -out_ : -inset);
	vec2 hi = vec2(sides.y > .5 ? out_ : inset, sides.z > .5 ? out_ : inset);
	float d = rbox(p, lo, hi, r);
	// 两边都连着、斜角那格不是同种：角上挖一个口，凹角也画外圈
	float g = 1. - inset;
	vec2 cs[4] = vec2[](vec2(1., -1.), vec2(1., 1.), vec2(-1., 1.), vec2(-1., -1.));
	float sa[4] = float[](sides.x * sides.y, sides.z * sides.y, sides.z * sides.w, sides.x * sides.w);
	float ca[4] = float[](corners.x, corners.y, corners.z, corners.w);
	for (int i = 0; i < 4; i++) {
		if (sa[i] > .5 && ca[i] < .5) {
			float notch = rbox(p, cs[i] - vec2(g), cs[i] + vec2(g), min(r, g * .9));
			d = max(d, -notch);
		}
	}
	float aa = max(fwidth(d), .002);
	float inside = 1. - smoothstep(-aa, aa, d);
	float rim = inside * smoothstep(-edge_width - aa, -edge_width + aa, d);
	vec2 w = wpos.xz * pattern_scale;
	float pat = 0.;
	if (pattern == 1) {
		vec2 cell = fract(w + vec2(.5 * step(.5, fract(w.y * .5)), 0.)) - .5;
		float dd = length(cell);
		pat = 1. - smoothstep(.16 - fwidth(dd), .16 + fwidth(dd), dd);
	} else if (pattern == 2) {
		pat = line(w.x, .1) * step(.35, fract(w.y * .5 + .37 * floor(w.x)));
	} else if (pattern == 3) {
		pat = max(line(w.x + w.y, .08), line(w.x - w.y, .08));
	} else if (pattern == 4) {
		pat = line((w.x + w.y) * .5, .2);
	} else if (pattern == 5) {
		pat = line(w.y + .18 * sin(w.x * 3.1416), .1);
	} else if (pattern == 6) {
		pat = line(w.y, .1);
	}
	float a = inside * fill + inside * pat * pattern_alpha;
	vec3 c = col.rgb;
	c = mix(c, edge_col.rgb, rim);
	a = max(a, rim * edge);
	ALBEDO = c;
	ALPHA = clamp(a, 0., 1.);
}
