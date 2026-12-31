shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
varying float tint;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	tint = fract(sin(dot(o.xz, vec2(12.98, 78.23))) * 437.5);
	float w = sin(TIME * 1.6 + o.x * 0.5 + VERTEX.y * 0.9) + 0.6 * sin(TIME * 3.1 + VERTEX.x * 2.3 + o.z);
	VERTEX.xz += w * 0.025 * clamp(VERTEX.y, 0.0, 5.0) * 0.5;
}
void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALBEDO = c.rgb * mix(vec3(0.62, 0.95, 0.55), vec3(1.05, 1.0, 0.62), tint);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize((INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz), 0.0)).xyz);
	BACKLIGHT = c.rgb * 0.35;
	ROUGHNESS = 1.0;
}
