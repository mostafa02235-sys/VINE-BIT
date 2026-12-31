shader_type sky;
// Gradient sky with layered distant mountains, sun or moon and stars.
uniform sampler2D cloud_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 top : source_color = vec3(0.10, 0.36, 0.78);
uniform vec3 mid : source_color = vec3(0.42, 0.74, 0.93);
uniform vec3 horizon : source_color = vec3(0.86, 0.95, 0.90);
uniform vec3 ground : source_color = vec3(0.32, 0.42, 0.36);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.99, 0.95);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.72);
uniform vec3 hills : source_color = vec3(0.45, 0.62, 0.70);
uniform float clouds = 1.0;
uniform float sun_glow = 1.0;
uniform float stars = 0.0;
float ridge(float a, float f, float seed) {
	vec2 u = vec2(a * f / 6.2831853, seed);
	return texture(cloud_tex, u).r * 0.65 + texture(cloud_tex, u * vec2(3.0, 1.0) + 0.21).r * 0.25 + texture(cloud_tex, u * vec2(9.0, 1.0) + 0.43).r * 0.10;
}
void sky() {
	float h = EYEDIR.y;
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.22, h));
	c = mix(c, top, smoothstep(0.18, 0.85, h));
	float s = 0.0;
	if (LIGHT0_ENABLED) { s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0); }
	c = mix(c, sun_color, pow(s, 5.0) * 0.28 * sun_glow * smoothstep(0.55, 0.0, h));
	if (stars > 0.01 && h > 0.0) {
		vec3 q = floor(EYEDIR * 190.0);
		float r = fract(sin(dot(q, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		c += vec3(0.85, 0.95, 1.0) * step(0.9972, r) * (0.35 + 0.65 * fract(r * 977.0)) * stars * smoothstep(0.02, 0.3, h);
	}
	if (h > 0.015) {
		// thin high streaks; the moving clouds are a separate dome, because an animated sky
		// would make the engine rebuild its reflections every frame
		float hi = texture(cloud_tex, EYEDIR.xz / (h + 0.5) * vec2(0.05, 0.16)).r;
		c = mix(c, cloud_light, smoothstep(0.55, 0.85, hi) * 0.15 * clouds * smoothstep(0.1, 0.5, h));
	}
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS) {
		c += sun_color * (smoothstep(0.9993, 0.9997, s) * 3.0 + pow(s, 90.0) * 0.40 + pow(s, 8.0) * 0.10) * sun_glow;
	}
	// three mountain ranges, paler with distance
	float az = atan(EYEDIR.x, EYEDIR.z);
	float r1 = ridge(az, 2.0, 0.13) * 0.30 - 0.055;
	float r2 = ridge(az, 3.0, 0.47) * 0.21 - 0.045;
	float r3 = ridge(az, 5.0, 0.81) * 0.13 - 0.035;
	vec3 haze = mix(horizon, mid, 0.25);
	float snow = smoothstep(0.085, 0.125, h + (r1 - 0.10) * 0.3);
	c = mix(c, mix(mix(haze, hills, 0.42), vec3(1.0) * haze, snow * 0.55), smoothstep(0.002, -0.002, h - r1));
	c = mix(c, mix(haze, hills, 0.68), smoothstep(0.002, -0.002, h - r2));
	c = mix(c, mix(haze, hills * vec3(0.72, 0.92, 0.70), 0.88), smoothstep(0.002, -0.002, h - r3));
	c = mix(c, ground, smoothstep(0.0, -0.12, h));
	COLOR = c;
}
