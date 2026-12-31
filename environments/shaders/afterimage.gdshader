shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.2, 0.1);
uniform float alpha = 0.0;
void fragment() {
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = tint * (0.18 + 1.1 * f) * alpha;
	ALPHA = clamp((0.25 + f) * alpha, 0.0, 1.0);
}
