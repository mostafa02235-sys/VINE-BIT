shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.30, 0.62);
uniform float hurt = 0.0;
uniform float flash = 0.0;
float hex(vec2 p) { p = abs(p); return max(dot(p, vec2(0.5, 0.866)), p.x); }
void fragment() {
	vec2 p = (UV - 0.5) * vec2(5.2, 3.0) * 2.2;
	vec2 r = vec2(1.0, 1.732);
	vec2 a = mod(p, r) - r * 0.5;
	vec2 b = mod(p - r * 0.5, r) - r * 0.5;
	float line = smoothstep(0.41, 0.49, hex(dot(a, a) < dot(b, b) ? a : b));
	vec2 e = min(UV, 1.0 - UV) * vec2(5.2, 3.0);
	float edge = 1.0 - smoothstep(0.03, 0.16, min(e.x, e.y));
	float scan = 0.5 + 0.5 * sin(UV.y * 26.0 - TIME * 5.0);
	float crack = step(0.97 - hurt * 0.35, fract(sin(dot(floor(p * 3.0), vec2(12.9, 78.2))) * 43758.5));
	ALBEDO = mix(tint, vec3(1.0), 0.55 * edge + 0.4 * line + flash * 0.6 + crack * hurt * 0.5) * 1.35;
	ALPHA = clamp(0.20 + 0.42 * line + 0.75 * edge + 0.05 * scan + flash * 0.35 + crack * hurt * 0.4, 0.0, 0.92);
}
