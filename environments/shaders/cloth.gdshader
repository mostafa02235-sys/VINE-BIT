shader_type spatial;
render_mode cull_disabled;
// Cape and hood tails: UV.y is 0 at the shoulders and 1 at the hem.
uniform vec3 tint : source_color = vec3(0.13, 0.30, 0.19);
uniform vec3 edge : source_color = vec3(0.18, 1.0, 0.34);
uniform vec3 motion = vec3(0.0); // hero-space velocity, m/s
void vertex() {
	float k = UV.y * UV.y;
	float w = sin(TIME * 3.4 + UV.y * 4.0 + UV.x * 2.2) * 0.5 + sin(TIME * 6.1 + UV.y * 7.0 - UV.x * 3.0) * 0.25;
	float run = clamp(length(motion.xz) / 9.0, 0.0, 1.3);
	VERTEX.z -= k * (0.02 + 0.30 * run + w * (0.022 + 0.060 * run));
	VERTEX.y += k * (0.16 * run - 0.02 * clamp(motion.y, -8.0, 8.0));
	VERTEX.x += k * (w * 0.02 - 0.02 * motion.x);
}
void fragment() {
	float hem = smoothstep(0.945, 0.955, UV.y) * (1.0 - smoothstep(0.975, 0.985, UV.y));
	float weave = 0.92 + 0.08 * sin(UV.x * 160.0) * sin(UV.y * 260.0);
	ALBEDO = tint * weave * mix(1.0, 0.55, UV.y);
	EMISSION = edge * hem * 1.6;
	ROUGHNESS = 0.9;
}
