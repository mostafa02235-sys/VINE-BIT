shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0, 0.30, 0.62);
uniform float hurt = 0.0;
uniform float flash = 0.0;
uniform float dissolve = 0.0;
uniform vec3 hit_dir = vec3(0.0, 1.0, 0.0);
varying vec3 op;
void vertex() { op = normalize(VERTEX); }
void fragment() {
	float f = 1.0 - abs(dot(NORMAL, VIEW));
	vec2 uv = vec2(atan(op.x, op.z) * 1.2, op.y * 1.6);
	float n = texture(noise_tex, uv * 0.55 + TIME * 0.015).r;
	// cracks: thin ridges of two noise layers that widen as the shield loses health
	float c1 = abs(texture(noise_tex, uv * 0.42).g - 0.5);
	float c2 = abs(texture(noise_tex, uv * 0.95 + 0.3).b - 0.5);
	float w = hurt * 0.050;
	float crack = max(1.0 - smoothstep(w * 0.4, w + 0.0005, c1), (1.0 - smoothstep(w * 0.25, w * 0.7 + 0.0005, c2)) * step(0.35, hurt)) * step(0.03, hurt);
	float band = smoothstep(0.93, 1.0, sin(op.y * 24.0 - TIME * 1.6));
	float ripple = flash * smoothstep(0.35, 0.0, abs(acos(clamp(dot(op, hit_dir), -1.0, 1.0)) - (1.0 - flash) * 0.9));
	ALBEDO = mix(tint, vec3(1.0), clamp(crack * 0.95 + ripple * 0.8 + pow(f, 4.0) * 0.5, 0.0, 1.0)) * 1.3;
	float a = 0.07 + 0.42 * pow(f, 2.2) + 0.10 * band + 0.10 * n + 0.85 * crack + 0.6 * ripple;
	ALPHA = clamp(a, 0.0, 0.9) * (1.0 - smoothstep(n - 0.15, n + 0.05, dissolve * 1.3 - 0.1));
}
