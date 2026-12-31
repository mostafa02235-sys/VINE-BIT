shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float amount = 0.0;
varying vec3 op;
void vertex() { op = VERTEX; VERTEX += NORMAL * 0.004 * amount; }
void fragment() {
	float n = texture(noise_tex, vec2(op.x + op.z, op.y) * 0.9 + vec2(0.0, -TIME * 0.12)).r;
	float cut = texture(noise_tex, vec2(op.x - op.z, op.y) * 0.6).g;
	if (cut > amount * 1.25 - 0.1) { discard; }
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float rim = smoothstep(amount * 1.25 - 0.22, amount * 1.25 - 0.1, cut) * (1.0 - step(0.999, amount));
	ALBEDO = vec3(0.012, 0.006, 0.012) + vec3(0.62, 0.02, 0.03) * f * (0.45 + 0.8 * n) + vec3(1.0, 0.12, 0.06) * rim * 2.0;
}
