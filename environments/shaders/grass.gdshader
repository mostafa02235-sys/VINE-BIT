shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, shadows_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float fade_end = 46.0;
varying float shade;
varying float tint;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o, CAMERA_POSITION_WORLD);
	VERTEX *= 1.0 - smoothstep(fade_end * 0.6, fade_end, d);
	shade = 1.0 - UV.y;
	tint = fract(sin(dot(o.xz, vec2(3.17, 9.71))) * 91.3);
	VERTEX.xz += shade * shade * 0.12 * vec2(sin(TIME * 1.9 + o.x * 0.45 + o.z * 0.3), cos(TIME * 1.5 + o.z * 0.5));
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ALBEDO = mix(vec3(0.10, 0.23, 0.05), mix(vec3(0.33, 0.56, 0.13), vec3(0.43, 0.57, 0.15), tint), shade) * (0.75 + 0.35 * c.g);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
