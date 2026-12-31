shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Shared hero surface: baked PBR maps, energy that travels through glowing channels, rim light
// and the energy dissolve used for eliminations and respawns.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform sampler2D emission_tex : source_color, hint_default_black, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 accent : source_color = vec3(1.0, 0.2, 0.1);
uniform float normal_depth = 1.0;
uniform float energy = 2.4;
uniform float flow = 0.55;
uniform float flow_speed = 1.6;
uniform float rim = 0.35;
uniform float skin = 0.0;
uniform float dissolve = 0.0;
uniform float ghost = 0.0;
uniform float first_person = 0.0; // sleeves sink into shade towards the lens, so their cut ends never show
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	if (ghost > 0.5 && mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0) < 0.5) { discard; }
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 e = texture(emission_tex, UV).rgb;
	if (dissolve > 0.001) {
		float n = texture(noise_tex, vec2(op.x + op.z * 0.7, op.y) * 1.1).r * 0.55 + (op.y / 2.0) * 0.45;
		float k = dissolve * 1.15 - 0.08;
		if (n < k) { discard; }
		e += accent * smoothstep(0.09, 0.0, n - k) * 3.0;
	}
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth * (FRONT_FACING ? 1.0 : -1.0);
	float pulse = sin(op.y * 7.0 - op.x * 5.0 - TIME * flow_speed * 3.0) * 0.5 + 0.5;
	pulse = pow(pulse, 6.0) * 1.9 + 0.62;
	float near = mix(1.0, smoothstep(0.24 * first_person, 0.50 * first_person, length(VERTEX)), step(0.5, first_person));
	ALBEDO = a * near;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(orm.g, 0.50, skin);
	METALLIC = orm.b * (1.0 - skin);
	SPECULAR = mix(0.45, 0.32, skin);
	EMISSION = e * energy * mix(1.0, pulse, flow) * near;
	// light passing through ears, nose and fingers keeps skin from looking like plastic
	BACKLIGHT = vec3(0.30, 0.075, 0.045) * skin;
	RIM = rim * near;
	RIM_TINT = 0.45;
}
