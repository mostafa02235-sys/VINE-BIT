shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, shadows_disabled;
// Flowers and ferns: crossed cards from one atlas, chosen per instance.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float fade_end = 60.0;
varying vec3 tone;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o, CAMERA_POSITION_WORLD);
	float r = INSTANCE_CUSTOM.x;
	VERTEX *= 1.0 - smoothstep(fade_end * 0.7, fade_end, d);
	float up = 1.0 - UV.y;
	UV = (UV + vec2(mod(floor(r), 2.0), floor(r * 0.5))) * 0.5;
	tone = mix(vec3(1.0), COLOR.rgb, step(r, 1.5));
	VERTEX.xz += up * up * 0.09 * vec2(sin(TIME * 1.7 + o.x), cos(TIME * 1.3 + o.z));
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	float petal = step(c.g, max(c.r, c.b) * 1.02);
	ALBEDO = c.rgb * mix(vec3(1.0), tone, petal);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	BACKLIGHT = c.rgb * 0.4;
	ROUGHNESS = 1.0;
}
