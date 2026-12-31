shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Soft searchlight cone: bright in the middle, fading along its length.
uniform vec3 color : source_color = vec3(0.4, 1.0, 0.7);
uniform float power = 0.16;
void fragment() {
	float f = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	ALBEDO = color * f * pow(UV.y, 1.6) * power;
}
