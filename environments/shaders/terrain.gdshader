shader_type spatial;
render_mode specular_disabled;
uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D road_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D splat_tex : filter_linear_mipmap;
uniform float map_size = 300.0;
varying vec3 wp;
varying float slope;
void vertex() { wp = VERTEX; slope = NORMAL.y; }
void fragment() {
	vec3 s = texture(splat_tex, wp.xz / map_size + 0.5).rgb;
	vec3 n = texture(noise_tex, wp.xz * 0.013).rgb;
	vec3 g = texture(grass_tex, wp.xz * 0.24).rgb * mix(vec3(0.78, 0.92, 0.70), vec3(1.18, 1.08, 0.86), n.r);
	vec3 d = texture(dirt_tex, wp.xz * 0.2).rgb;
	vec3 c = mix(g, d, s.g);
	float rk = 1.0 - smoothstep(0.76, 0.87, slope + (n.g - 0.5) * 0.12);
	vec3 r = texture(rock_tex, vec2(wp.x + wp.z, wp.y * 1.3) * 0.13).rgb;
	c = mix(c, r * 0.95, rk);
	vec3 a = texture(road_tex, wp.xz * 0.5).rgb * (0.85 + 0.3 * n.b);
	c = mix(c, a, s.r);
	c = mix(c, vec3(0.62, 0.95, 0.70), s.b * 0.85);
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
