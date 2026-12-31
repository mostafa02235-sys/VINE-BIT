shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Depth comes from the terrain itself (a small map baked at load), not from the depth buffer,
// so the shader stays cheap on phones: shallow turquoise, deep teal, foam along every shore.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform vec4 area; // x, z, width, depth of the plane
uniform float quality = 1.0;
uniform vec3 shallow : source_color = vec3(0.10, 0.62, 0.58);
uniform vec3 deep : source_color = vec3(0.01, 0.16, 0.24);
uniform vec3 sky_tint : source_color = vec3(0.55, 0.80, 0.92);
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += quality * (sin(wp.x * 0.7 + TIME * 1.3) * 0.022 + sin(wp.z * 0.9 - TIME * 1.1) * 0.020);
}
void fragment() {
	float depth = texture(depth_map, (wp.xz - area.xy) / area.zw + 0.5).r * 4.0;
	vec2 a = texture(noise_tex, wp.xz * 0.055 + TIME * 0.014).rg - 0.5;
	vec2 b = texture(noise_tex, wp.xz * 0.12 - TIME * vec2(0.021, 0.012)).gb - 0.5;
	vec2 r = a + b * 0.8;
	vec3 wn = normalize(vec3(r.x * 0.62, 1.0, r.y * 0.62));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float k = smoothstep(0.1, 2.4, depth);
	vec3 c = mix(shallow, deep, k);
	// caustic glints in the shallows
	float ca = 1.0 - abs(texture(noise_tex, wp.xz * 0.16 + r * 0.22 + TIME * 0.01).r - 0.5) * 9.0;
	c += vec3(0.35, 0.55, 0.45) * max(ca, 0.0) * (1.0 - k) * 0.35 * quality;
	// foam: a soft edge plus lines that roll towards the shore
	float lines = sin(depth * 9.0 + TIME * 1.6 + a.x * 7.0);
	float foam = smoothstep(0.34, 0.05, depth + (b.x) * 0.35) + smoothstep(0.72, 0.98, lines) * smoothstep(1.0, 0.15, depth) * 0.6;
	foam = clamp(foam, 0.0, 1.0) * step(0.001, depth);
	c = mix(c, sky_tint, f * 0.75);
	ALBEDO = mix(c, vec3(0.93, 1.0, 0.98), foam);
	ROUGHNESS = mix(0.05, 0.7, foam);
	METALLIC = 0.0;
	SPECULAR = 0.65;
	ALPHA = clamp(mix(0.55, 0.96, k) + f * 0.3 + foam * 0.5, 0.0, 1.0) * smoothstep(0.0, 0.05, depth);
}
