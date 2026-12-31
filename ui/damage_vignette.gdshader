shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.0, 0.85);
	COLOR = vec4(0.85, 0.04, 0.02, smoothstep(0.30, 0.72, length(d)) * 0.75 * amount);
}
