shader_type canvas_item;
uniform float amount = 0.0;
uniform float strength = 0.6;
uniform vec3 tint = vec3(0.85, 0.04, 0.02);
void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.0, 0.85);
	COLOR = vec4(tint, smoothstep(0.34, 0.74, length(d)) * strength * amount);
}
