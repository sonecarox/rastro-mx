shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise_map : filter_linear, repeat_enable;
uniform float seconds;
uniform int stage;
uniform float ground_height;
varying vec2 local;
varying vec4 shade;
varying vec3 eddy;

// Seed positions are in the fixed world grid. Wind can push a thin veil of
// dust across the track even while the rider is stationary at the gate.
void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	bool veil = seed.w < 0.083;
	vec2 gust = stage == 2 ? vec2(3.5, 0.43) : (stage == 1 ? vec2(-2.6, -0.89) : vec2(0.57, 0.82));
	gust *= seconds + 0.65 * sin(0.92 * seconds);
	float width = veil ? 64.0 : 22.0;
	vec2 delta = seed.xz * width + gust * (0.66 + 0.42 * seed.y) - CAMERA_POSITION_WORLD.xz;
	delta = mod(delta + width * 0.5, width) - width * 0.5;
	float elevation = seed.y * (veil ? 1.14 : 4.36) + 0.31 * sin(seconds * 1.24 + seed.x * 51.0);
	float distance_m = length(delta);
	float opacity = 1.0 - smoothstep(width * 0.31, width * 0.50, distance_m);
	opacity *= smoothstep(veil ? 4.5 : 0.44, veil ? 11.0 : 1.75, distance_m);
	vec3 relative = vec3(delta.x, ground_height + elevation - CAMERA_POSITION_WORLD.y, delta.y);
	vec3 p = mat3(VIEW_MATRIX) * relative;
	local = VERTEX.xy;
	vec2 radius = veil ? vec2(2.7 + seed.z * 2.7, 0.63 + seed.y) : vec2(0.0019 + seed.z * 0.0048);
	p.xy += local * radius;
	eddy = vec3(seed.xz, veil ? 1.0 : 0.0);
	vec3 color = stage == 1 ? vec3(0.79,0.235,0.055) : (stage == 2 ? vec3(1.0,0.618,0.232) : vec3(0.34,0.25,0.17));
	opacity *= veil ? (stage == 3 ? 0.104 : 0.138) : (0.22 + 0.42 * seed.z);
	shade = vec4(veil ? color : color * (1.03 + 2.58 * seed.y), opacity);
	POSITION = PROJECTION_MATRIX * vec4(p,1.0);
}
void fragment() {
	float a = 1.0 - smoothstep(0.08, 1.0, dot(local,local));
	if (eddy.z > 0.5) {
		vec2 uv = local * vec2(0.084,0.057) + eddy.xy;
		float n = texture(noise_map,uv + seconds * vec2(-0.016,0.006)).r * 0.72;
		n += texture(noise_map,uv * 2.87 - 0.022 * seconds).r * 0.28;
		a *= smoothstep(0.16,0.96,n) * a;
	}
	ALBEDO = shade.rgb;
	ALPHA = shade.a * a;
}
