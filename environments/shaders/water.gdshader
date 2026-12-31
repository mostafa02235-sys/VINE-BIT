shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 a = texture(noise_tex, wp.xz * 0.05 + TIME * 0.012).rg - 0.5;
	vec2 b = texture(noise_tex, wp.xz * 0.09 - TIME * vec2(0.017, 0.009)).gb - 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3((a + b).x * 0.55, 1.0, (a + b).y * 0.55)), 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.02, 0.22, 0.20), vec3(0.10, 0.45, 0.42), f);
	ROUGHNESS = 0.06;
	METALLIC = 0.2;
	ALPHA = mix(0.78, 0.96, f);
}
