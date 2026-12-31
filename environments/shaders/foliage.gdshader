shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tone_a : source_color = vec3(0.60, 0.92, 0.52);
uniform vec3 tone_b : source_color = vec3(1.10, 1.02, 0.58);
uniform float wind = 1.0;
varying float tint;
varying float height;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	tint = fract(sin(dot(o.xz, vec2(12.98, 78.23))) * 437.5);
	height = VERTEX.y;
	// a gust front travels over the map; trunks bend a little, leaves flutter on top
	float gust = texture(noise_tex, o.xz * 0.004 + TIME * vec2(0.030, 0.018)).r;
	float bend = clamp(VERTEX.y * 0.16, 0.0, 1.0);
	float w = sin(TIME * 1.5 + o.x * 0.5) * 0.35 + gust * 1.5;
	float flutter = sin(TIME * 4.6 + VERTEX.x * 3.1 + VERTEX.z * 2.7) * (0.4 + gust);
	VERTEX.xz += (vec2(0.10, 0.06) * w * bend * bend + vec2(0.022, 0.018) * flutter * clamp(length(VERTEX.xz) * 0.6, 0.0, 1.0)) * wind;
}
void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	vec3 t = mix(tone_a, tone_b, tint);
	// darker inside and below, sunlit crown
	ALBEDO = c.rgb * t * mix(0.72, 1.16, smoothstep(0.5, 6.5, height));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize((INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz), 0.0)).xyz);
	BACKLIGHT = c.rgb * t * 0.55;
	ROUGHNESS = 0.85;
	SPECULAR = 0.18;
}
