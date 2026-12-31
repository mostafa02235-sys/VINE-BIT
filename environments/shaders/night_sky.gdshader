shader_type sky;
// Lobby sky: deep blue with a violet and green city glow, stars and high clouds. Deliberately still:
// an animated sky would force the engine to rebuild its reflections every frame.
uniform sampler2D cloud_tex : repeat_enable, filter_linear_mipmap;
void sky() {
	float h = EYEDIR.y;
	vec3 glow = mix(vec3(0.05, 0.30, 0.27), vec3(0.24, 0.10, 0.40), smoothstep(-0.7, 0.7, EYEDIR.x));
	vec3 c = mix(glow, vec3(0.030, 0.070, 0.150), smoothstep(-0.02, 0.24, h));
	c = mix(c, vec3(0.008, 0.016, 0.046), smoothstep(0.14, 0.66, h));
	vec2 uv = EYEDIR.xz / (abs(h) + 0.25);
	float n = texture(cloud_tex, uv * 0.10).r * 0.65 + texture(cloud_tex, uv * 0.27 + 0.3).r * 0.35;
	float m = smoothstep(0.46, 0.74, n) * smoothstep(0.02, 0.24, h);
	c = mix(c, glow * 0.55 + vec3(0.02, 0.03, 0.06), m * 0.7);
	vec2 q = vec2(atan(EYEDIR.x, EYEDIR.z) * 60.0, h * 90.0);
	float st = fract(sin(dot(floor(q), vec2(12.9898, 78.233))) * 43758.5453);
	c += vec3(0.8, 0.95, 1.0) * step(0.985, st) * smoothstep(0.20, 0.0, length(fract(q) - 0.5)) * smoothstep(0.12, 0.35, h) * (1.0 - m);
	COLOR = mix(c, vec3(0.02, 0.05, 0.08), smoothstep(0.0, -0.2, h));
}
