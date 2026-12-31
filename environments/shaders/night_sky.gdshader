shader_type sky;
uniform sampler2D cloud_tex : repeat_enable, filter_linear_mipmap;
void sky() {
	float h = EYEDIR.y;
	vec3 c = mix(vec3(0.05, 0.42, 0.30), vec3(0.025, 0.11, 0.15), smoothstep(-0.02, 0.20, h));
	c = mix(c, vec3(0.008, 0.02, 0.045), smoothstep(0.12, 0.62, h));
	vec2 uv = EYEDIR.xz / (abs(h) + 0.25);
	float n = texture(cloud_tex, uv * 0.10).r;
	c += vec3(0.02, 0.16, 0.10) * smoothstep(0.45, 0.85, n) * smoothstep(0.02, 0.3, h) * 0.8;
	vec2 g = floor(vec2(atan(EYEDIR.x, EYEDIR.z) * 60.0, h * 90.0));
	float st = fract(sin(dot(g, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 f = fract(vec2(atan(EYEDIR.x, EYEDIR.z) * 60.0, h * 90.0)) - 0.5;
	c += vec3(0.8, 1.0, 0.95) * step(0.985, st) * smoothstep(0.20, 0.0, length(f)) * smoothstep(0.12, 0.35, h);
	COLOR = mix(c, vec3(0.01, 0.05, 0.05), smoothstep(0.0, -0.2, h));
}
