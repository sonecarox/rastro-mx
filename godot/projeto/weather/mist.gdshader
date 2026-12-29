shader_type fog;

uniform sampler2D noise_map : filter_linear, repeat_enable;
uniform float seconds;
uniform float ground_height;

void fog() {
	// Advection is in world space so the trail can pass through a mist bank.
	vec2 flow = WORLD_POSITION.xz - vec2(0.51, -0.18) * seconds;
	float n = texture(noise_map, flow * 0.0016).r * 0.63
			+ texture(noise_map, flow * 0.0036 + 0.417).r * 0.25
			+ texture(noise_map, flow * 0.0081).r * 0.12;
	float y = WORLD_POSITION.y - ground_height - (n * 5.0 - 1.1);
	float layer = exp(-0.19 * y * y);
	float distance_to_bike = length((UVW.xz - 0.5) * SIZE.xz);
	float fade = smoothstep(0.0, 5.0, -SDF) * smoothstep(4.0, 14.0, distance_to_bike);
	DENSITY = 0.016 * smoothstep(0.34, 0.82, n) * layer * fade;
	ALBEDO = vec3(0.67, 0.76, 0.81);
	EMISSION = vec3(0.10, 0.13, 0.14);
}
