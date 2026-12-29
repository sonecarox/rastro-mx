shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D noise_map : filter_linear, repeat_enable;
uniform vec2 view_size = vec2(1920.0, 1080.0);
uniform float seconds;
uniform float strength;
// X lean, Y normalized speed, Z water on the lens, W transient mud.
uniform vec4 rider;

varying vec2 local;
varying vec4 drop;
varying vec2 soil_seed;

vec2 random_pair(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	bool slide = seed.w < 0.095;
	bool splash = seed.w > 0.82;
	bool mud = seed.w > 0.93;
	float t = seconds / (slide ? 2.8 + 2.4 * seed.y : 2.0 + 4.6 * seed.z) + seed.x;
	float age = fract(t);
	vec2 p = random_pair(211.0 * seed.yz + floor(t) * 31.13);
	float fade = smoothstep(0.0, 0.036, age) * (1.0 - smoothstep(0.75, 1.0, age));
	float fall = slide ? smoothstep(0.15, 0.87, age + 0.025 * sin(18.0 * age)) : age * 0.024;
	vec2 up = normalize(vec2(-rider.x * 0.24 + 0.06 * (seed.y - 0.5), -1.0));
	vec2 right = vec2(-up.y, up.x);
	float flow = fall * (0.11 + 0.28 * seed.x);
	p += up * ((slide ? 0.16 : 0.0) - flow) + right * (0.0035 * sin(flow * 55.0 + seed.z * 44.0));
	float r = 0.00125 + 0.00475 * pow(seed.z, 2.8) + 0.0051 * pow(seed.z, 14.0);
	if (slide) {
		r = 0.0043 + 0.0047 * seed.x;
	}
	if (splash) {
		fade *= mud ? rider.w : rider.z;
		r *= mud ? 1.68 : 1.5;
	}
	r *= 0.75 + 0.25 * fade;
	float peripheral = smoothstep(0.09, 0.59, length((p - 0.5) * vec2(1.27, 1.65)));
	float opacity = fade * (0.21 + 0.73 * peripheral) * strength;
	// Protect the LCD on the handlebars as well as the central line of sight.
	vec2 meter = (p - vec2(0.5, 0.895)) * vec2(view_size.x / view_size.y, 1.0);
	opacity *= 0.13 + 0.87 * smoothstep(0.15, 0.26, length(meter));
	float tail = slide ? fall * 6.2 : 0.0;
	local = (UV * 2.0 - 1.0) * 1.22;
	local.y += tail * UV.y;
	vec2 offset = r * (right * local.x + up * local.y * (0.94 + 0.25 * seed.x + rider.y * 0.07));
	VERTEX = p * view_size + offset * view_size.y;
	drop = vec4(r, opacity, tail, mud ? 1.0 : 0.0);
	soil_seed = seed.xy;
}

void fragment() {
	vec2 p = local;
	float d = length(p);
	float ridge = 0.016 * sin(5.0 * p.x + 3.0 * p.y) + 0.024 * cos(p.x * 2.0 - p.y * 4.0);
	d += ridge;
	float clay = 0.0;
	if (drop.w > 0.5) {
		// The splash leaves a ragged rim and grains of different thickness.
		float rim_noise = texture(noise_map, soil_seed + 0.039 * p).r;
		clay = texture(noise_map, soil_seed + 0.18 * p).r;
		d += 0.42 * (rim_noise - 0.44) + 0.13 * (clay - 0.4);
	}
	float tail = 0.0;
	if (drop.z > 0.1 && p.y > 0.55) {
		float x = p.x - 0.074 * sin(2.65 * p.y);
		float w = (0.17 + 0.063 * cos(4.27 * p.y)) * (1.0 - smoothstep(0.32, drop.z + 1.0, p.y));
		tail = (1.0 - smoothstep(w, w + 0.14, abs(x))) * smoothstep(0.55, 1.1, p.y);
	}
	float aa = min(0.68, 0.82 / max(1.0, drop.x / SCREEN_PIXEL_SIZE.y));
	float body = 1.0 - smoothstep(0.96 - aa, 1.0 + aa, d);
	float coverage = drop.y * max(body, tail * 0.42);
	// Bend the live scene through each bead; the upper rim is shaded, the
	// lower rim focuses the reflected sky into a narrow caustic.
	vec2 dir = clamp(p, vec2(-1.0), vec2(1.0));
	vec2 scale = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, -1.0);
	vec2 bend = dir * drop.x * (1.28 + 1.5 * min(1.0, d * d)) * scale;
	vec3 ray = texture(screen_tex, SCREEN_UV - bend).rgb;
	vec3 sky = texture(screen_tex, SCREEN_UV - vec2(0.0, 0.065)).rgb;
	float rim = smoothstep(0.55, 0.94, d);
	float caustic = exp(-36.0 * (d - 0.78) * (d - 0.78)) * max(0.0, -p.y);
	vec2 hot = p - vec2(-0.35, 0.52);
	float glint = exp(-29.0 * dot(hot, hot));
	vec3 sparkle = vec3(0.84, 0.94, 1.0) * (0.36 + min(0.9, sky.g));
	vec3 tint = ray * (0.94 - 0.42 * rim) + sparkle * (glint * 0.73 + caustic * 0.63 + rim * 0.053);
	tint = mix(tint, vec3(0.19, 0.115, 0.062) * (0.76 + 0.68 * clay - rim * 0.43) + ray * 0.10, drop.w * 0.88);
	COLOR = vec4(tint, coverage * 0.91);
}
