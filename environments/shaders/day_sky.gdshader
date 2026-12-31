shader_type sky;
uniform sampler2D cloud_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 top : source_color = vec3(0.10, 0.36, 0.78);
uniform vec3 mid : source_color = vec3(0.42, 0.74, 0.93);
uniform vec3 horizon : source_color = vec3(0.86, 0.95, 0.90);
uniform vec3 ground : source_color = vec3(0.32, 0.42, 0.36);
uniform float clouds = 1.0;
void sky() {
	float h = EYEDIR.y;
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.22, h));
	c = mix(c, top, smoothstep(0.18, 0.85, h));
	if (h > 0.015) {
		vec2 uv = EYEDIR.xz / (h + 0.18);
		float n = texture(cloud_tex, uv * 0.085).r * 0.68 + texture(cloud_tex, uv * 0.23 + 0.37).r * 0.32;
		float m = smoothstep(0.50, 0.74, n) * smoothstep(0.015, 0.20, h) * clouds;
		float lit = texture(cloud_tex, uv * 0.085 + LIGHT0_DIRECTION.xz * 0.018).r;
		c = mix(c, mix(vec3(0.70, 0.79, 0.88), vec3(1.0, 0.99, 0.95), clamp(1.25 - lit, 0.0, 1.0)), m * 0.92);
	}
	c = mix(c, ground, smoothstep(0.0, -0.12, h));
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS) {
		float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		c += vec3(1.0, 0.92, 0.72) * (smoothstep(0.9993, 0.9997, s) * 3.0 + pow(s, 90.0) * 0.35 + pow(s, 8.0) * 0.10);
	}
	COLOR = c;
}
