// 全屏效果：黑白高反差闪烁（打击）、反相、色差、径向模糊、去饱和、色调、暗角、电影黑边
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float bw = 0.0;
uniform float bw_threshold = 0.3;
uniform float invert = 0.0;
uniform float aberration = 0.0;
uniform float radial = 0.0;
uniform vec2 center = vec2(0.5, 0.5);
uniform float desat = 0.0;
uniform float vignette = 0.264;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float letterbox = 0.0;
uniform float grain = 0.009;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - center;
	vec3 c = vec3(0.0);
	if (radial > 0.001) {
		for (int i = 0; i < 10; i++) {
			float k = float(i) / 9.0;
			c += textureLod(screen, uv - d * radial * k, 0.0).rgb;
		}
		c /= 10.0;
	} else {
		c = textureLod(screen, uv, 0.0).rgb;
	}
	if (aberration > 0.0001) {
		c.r = textureLod(screen, uv + d * aberration, 0.0).r;
		c.b = textureLod(screen, uv - d * aberration, 0.0).b;
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l), desat);
	vec3 hard = vec3(step(bw_threshold, l));
	c = mix(c, hard, bw);
	c = mix(c, 1.0 - c, invert);
	// Keep the black point cool and softly roll warm highlights.
	c += (1.0 - smoothstep(0.01,0.42,l)) * vec3(0.009, 0.013, 0.023);
	c += smoothstep(0.55,1.,l) * vec3(0.014, 0.003, -0.008);
	c *= 1.0 - vignette * pow(length(d * vec2(1.25, 1.0)) * 1.35, 2.2);
	c = mix(c, tint.rgb, tint.a);
	c += (hash(uv * 800.0 + fract(TIME) * 50.0) - 0.5) * grain;
	if (uv.y < letterbox || uv.y > 1.0 - letterbox) c = vec3(0.0);
	COLOR = vec4(c, 1.0);
}
