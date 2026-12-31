shader_type spatial;
render_mode cull_disabled;
// Stylised strands: darker roots, two shifted highlights that run across the locks.
uniform vec3 tint : source_color = vec3(0.05);
uniform vec3 sheen : source_color = vec3(0.6);
uniform vec3 accent : source_color = vec3(1.0, 0.2, 0.1);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float dissolve = 0.0;
uniform float ghost = 0.0;
varying vec3 strand;
varying vec3 op;
varying float grain;
void vertex() { op = VERTEX; }
void fragment() {
	if (ghost > 0.5 && mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0) < 0.5) { discard; }
	float g = texture(noise_tex, vec2(UV.x * 1.7, UV.y * 0.06)).r;
	if (dissolve > 0.001) {
		float n = texture(noise_tex, vec2(op.x + op.z * 0.7, op.y) * 1.1).r * 0.55 + (op.y / 2.0) * 0.45;
		if (n < dissolve * 1.15 - 0.08) { discard; }
	}
	grain = g - 0.5;
	strand = normalize(BINORMAL);
	ALBEDO = tint * mix(0.50, 1.25, clamp(UV.y * 1.2, 0.0, 1.0)) * (0.80 + 0.45 * g);
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	BACKLIGHT = tint * 0.5;
	RIM = 0.25;
	RIM_TINT = 0.7;
}
float lobe(vec3 t, vec3 h, float p) { float d = dot(t, h); return pow(sqrt(max(1.0 - d * d, 0.0)), p); }
void light() {
	float nl = dot(NORMAL, LIGHT);
	float w = clamp(nl * 0.6 + 0.4, 0.0, 1.0);
	DIFFUSE_LIGHT += w * w * ATTENUATION * LIGHT_COLOR / PI * 1.15;
	vec3 h = normalize(LIGHT + VIEW);
	float vis = clamp(nl * 2.0 + 0.3, 0.0, 1.0) * ATTENUATION;
	float s = lobe(normalize(strand + NORMAL * (0.10 + grain * 0.35)), h, 90.0) * 0.55 + lobe(normalize(strand - NORMAL * (0.18 + grain * 0.35)), h, 26.0) * 0.20;
	// strong stage lights must not bleach the hair
	SPECULAR_LIGHT += mix(sheen, tint, 0.35) * s * vis * min(LIGHT_COLOR / PI, vec3(2.2)) * 0.30;
}
