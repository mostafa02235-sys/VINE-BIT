shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
// Holographic display: cycles through the panels of the atlas with scan lines and a short glitch.
uniform sampler2D ads : filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.22, 1.0, 0.48);
uniform vec3 tint_b : source_color = vec3(0.25, 0.75, 1.0);
uniform float wide = 0.0;
uniform float strength = 1.0;
varying vec3 wp;
void vertex() { wp = MODEL_MATRIX[3].xyz + VERTEX * 0.02; }
void fragment() {
	float t = TIME * 0.16 + fract(dot(floor(wp), vec3(0.37, 0.11, 0.73)));
	float page = floor(t);
	float k = fract(t);
	float swap = smoothstep(0.0, 0.035, k) * smoothstep(1.0, 0.965, k);
	vec2 uv = UV;
	uv.x += (1.0 - swap) * 0.12 * sin(floor(UV.y * 24.0) * 12.9 + TIME * 40.0);
	float img;
	float bars = 0.0;
	if (wide > 0.5) {
		img = texture(ads, vec2(uv.x, (clamp(uv.y, 0.02, 0.98) + mod(page, 4.0)) * 0.25)).r;
	} else {
		// square-ish boards: advert on top, live chart below
		img = uv.y < 0.42 ? texture(ads, vec2(uv.x, (uv.y / 0.42 * 0.96 + 0.02 + mod(page, 4.0)) * 0.25)).r : 0.0;
		float col = floor(uv.x * 18.0);
		float h = 0.18 + 0.75 * fract(sin(col * 7.3 + page * 3.1) * 43.7) * (0.8 + 0.2 * sin(TIME * 1.5 + col));
		float y = (1.0 - uv.y) / 0.52;
		bars = step(y, h) * step(0.18, fract(uv.x * 18.0)) * step(0.46, uv.y) * step(0.06, y);
	}
	float scan = 0.72 + 0.28 * sin(UV.y * 190.0 - TIME * 9.0);
	float beam = smoothstep(0.06, 0.0, abs(fract(UV.y + TIME * 0.12) - 0.5));
	vec2 e = min(UV, 1.0 - UV);
	float frame = smoothstep(0.012, 0.004, min(e.x, e.y));
	vec3 c = mix(tint, tint_b, bars * 0.7 + 0.25 * sin(page * 2.1));
	ALBEDO = c * (img * 1.25 + bars * 0.6 + frame * 0.8 + 0.07 + beam * 0.10) * scan * mix(0.35, 1.0, swap) * strength;
}
