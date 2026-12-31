shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
varying vec3 wp;
float hex(vec2 p) {
	p = abs(p);
	return max(dot(p, vec2(0.5, 0.866)), p.x);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = vec2(wp.x + wp.z, wp.y) * 0.8;
	vec2 r = vec2(1.0, 1.732);
	vec2 a = mod(p, r) - r * 0.5;
	vec2 b = mod(p - r * 0.5, r) - r * 0.5;
	float h = hex(dot(a, a) < dot(b, b) ? a : b);
	float line = smoothstep(0.42, 0.49, h);
	float near = 1.0 - smoothstep(4.0, 46.0, distance(wp, CAMERA_POSITION_WORLD));
	float scan = 0.6 + 0.4 * sin(wp.y * 1.4 - TIME * 2.4);
	ALBEDO = vec3(0.10, 1.0, 0.38);
	ALPHA = (line * 0.55 + 0.05) * scan * (0.05 + 0.95 * near) * (1.0 - UV.y * 0.0);
}
