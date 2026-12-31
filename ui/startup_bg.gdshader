shader_type canvas_item;
void fragment() {
	vec2 p = UV - vec2(0.5, 0.47);
	p.x *= 1.9;
	float glow = exp(-dot(p, p) * 5.5);
	vec3 c = vec3(0.010, 0.022, 0.020) + vec3(0.015, 0.115, 0.055) * glow * (0.85 + 0.15 * sin(TIME * 1.3));
	vec2 g = fract(UV * vec2(52.0, 24.0)) - 0.5;
	float d = smoothstep(0.07, 0.03, length(g));
	float w = smoothstep(0.10, 0.0, abs(UV.x + UV.y * 0.4 - fract(TIME * 0.16) * 2.2 + 0.4));
	c += vec3(0.05, 0.35, 0.16) * d * (0.10 + 0.9 * w);
	COLOR = vec4(c, 1.0);
}
