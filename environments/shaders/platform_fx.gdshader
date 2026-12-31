shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Light rings on the lobby platform: turning arcs, ticks and a scan that runs outwards.
uniform vec3 color : source_color = vec3(0.2, 1.0, 0.45);
uniform vec3 color_b : source_color = vec3(0.63, 0.42, 1.0);
uniform float power = 0.6;
float ring(float r, float at, float w) { return smoothstep(w, w * 0.35, abs(r - at)); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU + 0.5;
	float arcs = ring(r, 0.93, 0.012) * step(0.35, fract(a * 3.0 + TIME * 0.05));
	arcs += ring(r, 0.80, 0.007) * step(0.55, fract(a * 5.0 - TIME * 0.08));
	float ticks = ring(r, 0.865, 0.022) * step(0.72, fract(a * 72.0)) * (0.35 + 0.65 * step(0.6, fract(a * 2.0 + TIME * 0.12)));
	float inner = ring(r, 0.42, 0.006) + ring(r, 0.45, 0.010) * step(0.8, fract(a * 8.0 + TIME * 0.1));
	float scan = smoothstep(0.10, 0.0, abs(r - fract(TIME * 0.22) * 1.1)) * smoothstep(1.0, 0.6, r) * 0.20;
	vec2 g = abs(fract(p * 9.0) - 0.5);
	float grid = smoothstep(0.46, 0.5, max(g.x, g.y)) * scan * 2.0;
	float halo = smoothstep(0.55, 0.0, r) * 0.05;
	ALBEDO = (color * (arcs + inner + scan + grid + halo) + color_b * ticks) * power * step(r, 1.0);
}
