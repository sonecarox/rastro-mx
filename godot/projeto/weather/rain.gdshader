shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform float seconds;
uniform vec3 bike_velocity;
varying float opacity;
varying vec2 corner;

void vertex() {
	corner = VERTEX.xy;
	vec4 seed = INSTANCE_CUSTOM;
	// Two concentric, periodic volumes. Droplets remain fixed in world space
	// until they cross a boundary and wrap beyond the visible rain curtain.
	bool inner = seed.z < 0.115;
	vec3 volume = inner ? vec3(17.0, 9.0, 17.0) : vec3(38.0, 18.0, 38.0);
	seed.z = inner ? seed.z / 0.115 : (seed.z - 0.115) / 0.885;
	vec3 velocity = vec3(1.13, -10.0 - 6.2 * seed.w, -0.61);
	vec3 drift = velocity * seconds - vec3(0.61 * cos(seconds * 0.63), 0.0, 0.0);
	vec3 pos = seed.xyz * volume + drift - CAMERA_POSITION_WORLD;
	pos = mod(pos + volume * 0.5, volume) - volume * 0.5;
	vec3 edge = abs(pos) / volume;
	float fade = 1.0 - smoothstep(0.39, 0.5, max(edge.x, max(edge.y, edge.z)));
	vec3 head = mat3(VIEW_MATRIX) * pos;
	velocity.x += 0.38 * sin(seconds * 0.63);
	vec3 tip = head - mat3(VIEW_MATRIX) * (velocity - bike_velocity) * (0.007 + 0.010 * seed.x);
	opacity = 0.0;
	POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	if (max(head.z, tip.z) < -0.4 && fade > 0.0) {
		float d = length(pos);
		vec4 a = PROJECTION_MATRIX * vec4(head, 1.0);
		vec4 b = PROJECTION_MATRIX * vec4(tip, 1.0);
		vec2 streak = (a.xy / a.w - b.xy / b.w) * VIEWPORT_SIZE;
		vec2 across = vec2(-streak.y, streak.x) / max(0.0001, length(streak));
		float half_width = 0.60 + min(0.6, 0.0011 * VIEWPORT_SIZE.y / d);
		vec4 q = mix(a, b, 0.5 + 0.5 * corner.y);
		q.xy += across * corner.x * half_width * 2.0 / VIEWPORT_SIZE * q.w;
		POSITION = q;
		opacity = (0.095 + 0.22 * seed.w) * fade * smoothstep(0.7, 2.2, d)
			* (1.0 - smoothstep(8.0, 21.0, d) * 0.5);
	}
}

void fragment() {
	float glint = (1.0 - corner.x * corner.x) * (1.0 - corner.y * corner.y) * (0.82 - 0.40 * corner.y);
	ALBEDO = vec3(0.73, 0.87, 1.0);
	ALPHA = opacity * glint;
}
