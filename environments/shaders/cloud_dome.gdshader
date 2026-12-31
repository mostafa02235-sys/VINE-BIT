shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Drifting clouds on a dome that follows the camera and always sits behind the world.
uniform sampler2D cloud_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_light : source_color = vec3(1.0, 0.99, 0.95);
uniform vec3 cloud_dark : source_color = vec3(0.70, 0.79, 0.88);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.72);
uniform vec3 sun_dir = vec3(0.4, 0.6, 0.6);
uniform float clouds = 1.0;
varying vec3 dir;
void vertex() {
	dir = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX * 20.0, 1.0);
	POSITION.z = POSITION.w * 0.000001;
}
void fragment() {
	vec3 e = normalize(dir);
	float h = max(e.y, 0.001);
	vec2 uv = e.xz / (h + 0.18);
	vec2 w = TIME * vec2(0.0011, 0.0006);
	float n = texture(cloud_tex, uv * 0.085 + w).r * 0.62 + texture(cloud_tex, uv * 0.23 + 0.37 + w * 1.8).r * 0.27 + texture(cloud_tex, uv * 0.61 + 0.11 + w * 2.6).r * 0.11;
	float lit = texture(cloud_tex, uv * 0.085 + w + sun_dir.xz * 0.018).r;
	float s = max(dot(e, sun_dir), 0.0);
	vec3 c = mix(cloud_dark, cloud_light, clamp(1.35 - lit * 1.1 + (0.62 - n) * 1.2, 0.0, 1.0));
	ALBEDO = c + sun_color * pow(s, 10.0) * 0.5;
	ALPHA = smoothstep(0.50, 0.68, n) * smoothstep(0.08, 0.26, h) * clouds * 0.94;
}
