shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// Hexagonal force field: deploys upwards, ripples where it is hit, cracks as it loses health.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0, 0.30, 0.62);
uniform float hurt = 0.0;
uniform float dissolve = 0.0;
uniform float deploy = 1.0;
uniform vec3 hit_0 = vec3(0.0, 1.0, 0.0);
uniform vec3 hit_1 = vec3(0.0, 1.0, 0.0);
uniform vec3 hit_2 = vec3(0.0, 1.0, 0.0);
uniform float wave_0 = 0.0;
uniform float wave_1 = 0.0;
uniform float wave_2 = 0.0;
varying vec3 op;
void vertex() { op = normalize(VERTEX); }
float hexd(vec2 p) { p = abs(p); return max(dot(p, vec2(0.5, 0.8660254)), p.x); }
float ripple(vec3 p, vec3 h, float w) {
	float d = acos(clamp(dot(p, h), -1.0, 1.0));
	float r = (1.0 - w) * 1.1;
	return w * (smoothstep(0.16, 0.0, abs(d - r)) + 0.6 * smoothstep(0.10, 0.0, abs(d - r * 0.55)) + smoothstep(0.14, 0.0, d) * w);
}
void fragment() {
	float f = 1.0 - abs(dot(NORMAL, VIEW));
	// cube projection keeps the cells even over the whole sphere
	vec3 a = abs(op);
	vec2 q = a.y > a.x && a.y > a.z ? op.xz / a.y : (a.x > a.z ? op.zy / a.x : op.xy / a.z);
	q *= 5.5;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 u = mod(q, r) - r * 0.5;
	vec2 v = mod(q - r * 0.5, r) - r * 0.5;
	vec2 g = dot(u, u) < dot(v, v) ? u : v;
	vec2 id = q - g;
	float line = smoothstep(0.43, 0.49, hexd(g));
	float cell = texture(noise_tex, id * 0.13 + TIME * 0.02).r;
	vec2 uv = vec2(atan(op.x, op.z) * 1.2, op.y * 1.6);
	float n = texture(noise_tex, uv * 0.55 + TIME * 0.015).r;
	float c1 = abs(texture(noise_tex, uv * 0.42).g - 0.5);
	float c2 = abs(texture(noise_tex, uv * 0.95 + 0.3).b - 0.5);
	float w = hurt * 0.050;
	float crack = max(1.0 - smoothstep(w * 0.4, w + 0.0005, c1), (1.0 - smoothstep(w * 0.25, w * 0.7 + 0.0005, c2)) * step(0.35, hurt)) * step(0.03, hurt);
	// energy running along the cell borders
	float run = pow(0.5 + 0.5 * sin(op.y * 9.0 - TIME * 2.6 + cell * 6.0), 8.0);
	float wave = ripple(op, hit_0, wave_0) + ripple(op, hit_1, wave_1) + ripple(op, hit_2, wave_2);
	float edge = smoothstep(0.10, 0.0, abs(op.y * 0.5 + 0.5 - deploy)) * step(deploy, 0.999);
	ALBEDO = mix(tint, vec3(1.0), clamp(crack * 0.95 + wave * 0.7 + pow(f, 4.0) * 0.45 + edge + line * run * 0.5, 0.0, 1.0)) * 1.3;
	float al = 0.035 + 0.36 * pow(f, 2.4) + line * (0.10 + 0.34 * run + 0.5 * wave) + 0.07 * smoothstep(0.72, 0.9, cell) + 0.85 * crack + 0.42 * wave + edge * 0.8;
	al *= smoothstep(deploy + 0.02, deploy - 0.02, op.y * 0.5 + 0.5) + step(0.999, deploy);
	ALPHA = clamp(al, 0.0, 0.92) * (1.0 - smoothstep(n - 0.15, n + 0.05, dissolve * 1.3 - 0.1));
}
