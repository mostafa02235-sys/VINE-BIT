shader_type spatial;
render_mode specular_schlick_ggx;
// Billiard-inspired energy ball: red body, pale band, numbered-ball disc, burning rim.
varying vec3 op;
void vertex() { op = normalize(VERTEX); }
void fragment() {
	float band = smoothstep(0.36, 0.33, abs(op.y));
	float disc = smoothstep(0.30, 0.27, length(op.xy)) * step(0.0, op.z);
	float ring = smoothstep(0.035, 0.02, abs(length(op.xy) - 0.17)) * step(0.0, op.z);
	vec3 c = mix(vec3(0.85, 0.03, 0.03), vec3(1.0, 0.90, 0.82), max(disc, band * 0.0));
	c = mix(c, vec3(0.75, 0.02, 0.02), ring);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float flow = 0.5 + 0.5 * sin(op.y * 9.0 + op.x * 6.0 + TIME * 7.0);
	ALBEDO = c;
	ROUGHNESS = 0.18;
	EMISSION = c * 0.55 + vec3(1.0, 0.24, 0.05) * (f * 2.4 + 0.35 * flow * (1.0 - disc));
}
