shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 centered = UV - 0.5;
	float edge = dot(centered, centered);
	COLOR = vec4(0.009, 0.013, 0.014, edge * edge * 0.43);
}
