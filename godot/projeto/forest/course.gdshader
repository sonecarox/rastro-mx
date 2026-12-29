shader_type spatial;
render_mode cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float seconds = 0.0;
uniform float reflective = 0.0;

void vertex() {
	// Green and blue hold the displacement weights of flags and tape.
	float phase = seconds * 1.56 + dot(VERTEX.xz, vec2(0.73, 0.36)) + VERTEX.y * 1.15;
	VERTEX.xz += COLOR.g * vec2(0.071 * sin(phase), 0.044 * cos(phase * 1.32));
	VERTEX.y += COLOR.b * 0.018 * sin(phase * 1.42);
}

void fragment() {
	vec2 uv = UV;
	// Both faces of a feather flag are printed. Keep the lettering legible
	// when looking back from the menu camera towards the starting line.
	if (!FRONT_FACING && uv.x > 192.0 / 2048.0 && uv.x < 384.0 / 2048.0
			&& uv.y > 392.0 / 2048.0 && uv.y < 1320.0 / 2048.0) {
		uv.x = 576.0 / 2048.0 - uv.x;
	}
	ALBEDO = texture(atlas, uv).rgb * COLOR.r * 1.1;
	if (reflective > 0.0) {
		float strip = smoothstep(0.9,1.0, abs(dot(NORMAL, VIEW)));
		EMISSION = ALBEDO * reflective * (0.63 + 0.37 * strip);
	}
	ROUGHNESS = 0.56;
	SPECULAR = 0.36;
}
