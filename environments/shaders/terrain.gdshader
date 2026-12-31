shader_type spatial;
render_mode diffuse_burley;
// Four blended ground materials with normals, wet shore, paint lines, paving and drifting cloud shade.
uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pave_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pave_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D grass_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D road_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D splat_tex : filter_linear_mipmap;
uniform float map_size = 300.0;
uniform float water_level = -2.6;
uniform bool detail = true;
uniform float cloud_shade = 0.3;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = VERTEX; wn = NORMAL; }
void fragment() {
	vec4 s = texture(splat_tex, wp.xz / map_size + 0.5);
	vec3 n = texture(noise_tex, wp.xz * 0.013).rgb;
	vec3 n2 = texture(noise_tex, wp.xz * 0.11).rgb;
	// grass: two scales mixed so tiling never shows, sun-bleached on the crests
	vec3 g = mix(texture(grass_tex, wp.xz * 0.24).rgb, texture(grass_tex, wp.zx * 0.067 + 0.3).rgb, 0.42);
	g *= mix(vec3(0.66, 0.86, 0.60), vec3(1.26, 1.10, 0.74), smoothstep(0.25, 0.75, n.r)) * (0.86 + 0.28 * n2.g);
	g = mix(g, g * vec3(1.14, 1.04, 0.80), smoothstep(6.0, 16.0, wp.y));
	vec3 d = texture(dirt_tex, wp.xz * 0.2).rgb * (0.85 + 0.3 * n2.r);
	float dm = smoothstep(0.30, 0.62, s.g + (n2.b - 0.5) * 0.5 * (1.0 - abs(s.g * 2.0 - 1.0)));
	vec3 c = mix(g, d, dm);
	float rk = 1.0 - smoothstep(0.76, 0.87, wn.y + (n.g - 0.5) * 0.14);
	vec2 ruv = vec2(wp.x + wp.z, wp.y * 1.3) * 0.13;
	c = mix(c, texture(rock_tex, ruv).rgb * (0.80 + 0.4 * n.b), rk);
	float wet = smoothstep(water_level + 1.0, water_level + 0.1, wp.y);
	c = mix(c, c * vec3(0.55, 0.50, 0.44) + vec3(0.03, 0.025, 0.01), wet);
	vec3 a = texture(road_tex, wp.xz * 0.5).rgb * (0.80 + 0.36 * n.b);
	a *= 1.0 - 0.35 * smoothstep(0.62, 0.72, n2.r) * smoothstep(0.55, 0.45, n.r);
	c = mix(c, a, s.r);
	c = mix(c, vec3(0.62, 0.95, 0.70) * (0.7 + 0.5 * n2.g), s.b * 0.85);
	vec3 p = texture(pave_tex, wp.xz * 0.5).rgb * (0.82 + 0.3 * n.g);
	c = mix(c, p, s.a);
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.95, 0.80, s.r), 0.35, wet);
	SPECULAR = mix(0.12, 0.35, max(s.a, wet));
	if (detail) {
		vec3 nm = mix(texture(grass_nrm, wp.xz * 0.24).rgb, texture(rock_nrm, ruv).rgb, max(rk, dm * 0.4));
		nm = mix(nm, texture(road_nrm, wp.xz * 0.5).rgb, s.r);
		nm = mix(nm, texture(pave_nrm, wp.xz * 0.5).rgb, s.a);
		vec2 q = nm.xy * 2.0 - 1.0;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn + vec3(q.x, 0.0, -q.y) * 0.85), 0.0)).xyz);
	}
	float cs = texture(noise_tex, wp.xz * 0.0035 + TIME * vec2(0.0028, 0.0017)).r;
	AO = 1.0 - cloud_shade * smoothstep(0.52, 0.70, cs);
	AO_LIGHT_AFFECT = 1.0;
}
