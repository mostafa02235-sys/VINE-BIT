shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
instance uniform float fill = 1.0;
instance uniform float lag = 1.0;
instance uniform float shield = 0.0;
void vertex() {
	mat4 m = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float d = -m[3].z;
	VERTEX *= clamp(max(min(d / 5.0, 1.0), d / 14.0), 0.25, 3.5);
	MODELVIEW_MATRIX = m;
}
void fragment() {
	vec2 e = min(UV, 1.0 - UV) * vec2(10.0, 1.0);
	float edge = step(0.12, min(e.x, e.y));
	float x = (UV.x - 0.012) / 0.976;
	vec3 c = x < fill ? mix(vec3(1.0, 0.30, 0.10), vec3(0.25, 1.0, 0.42), fill) : (x < lag ? vec3(1.0) : vec3(0.06, 0.09, 0.08));
	if (UV.y < 0.42 && x < shield) { c = vec3(0.31, 0.70, 1.0); }
	ALBEDO = mix(vec3(0.01, 0.03, 0.02), c, edge);
	ALPHA = 0.92;
}
