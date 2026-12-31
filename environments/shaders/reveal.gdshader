shader_type spatial;
render_mode unshaded, depth_test_disabled, blend_add, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.25, 1.0, 0.45);
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = tint;
	ALPHA = 0.16 + 0.75 * f + 0.10 * sin(TIME * 6.0);
}
