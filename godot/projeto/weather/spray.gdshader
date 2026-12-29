shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D noise_map : filter_linear, repeat_enable;
uniform float seconds;
uniform float reset_at;
uniform vec3 bike_velocity;
uniform int stage;

varying vec2 corner;
varying vec4 shade;
varying vec4 kind;

void vertex() {
	vec4 seed = COLOR;
	float water = step(0.75, seed.a);
	float gravel = 1.0 - step(0.25, seed.a);
	vec3 speed = INSTANCE_CUSTOM.xyz;
	float birth = INSTANCE_CUSTOM.w - 1.0;
	float age = seconds - birth;
	bool dust = stage > 0 && seed.x < 0.43;
	float life = age / (dust ? 0.47 + 0.48 * seed.y : 0.23 + 0.56 * seed.y);
	corner = VERTEX.xy;
	shade = vec4(0.0);
	kind = vec4(0.0);
	POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	if (birth >= reset_at && life >= 0.0 && life < 1.0) {
		vec3 offset = speed * age;
		if (dust) {
			offset.xz *= exp(-age * 0.57);
			offset.x += (stage == 2 ? 1.91 : -1.52) * age * age;
			offset.y = offset.y * (0.70 - age * 0.5);
		} else {
			offset.xz *= 1.0 - age * (0.11 + water * 0.18);
			offset.y -= 4.905 * age * age;
		}
		vec3 p = mat3(VIEW_MATRIX) * (MODEL_MATRIX[3].xyz + offset - CAMERA_POSITION_WORLD);
		bool plume = dust || (seed.x < 0.13 && water > 0.5);
		float size = (0.0022 + 0.0117 * seed.z * seed.z) * (0.82 + 0.18 * water);
		if (plume) {
			size = dust ? 0.15 + (0.45 + 0.66 * seed.z) * age : 0.045 + 0.33 * age;
		}
		// Project relative velocity to stretch the spray in its actual flight
		// direction. The droplets read correctly on both sides of the wheel.
		vec3 velocity = mat3(VIEW_MATRIX) * (speed - vec3(0.0, age * 9.81, 0.0) - bike_velocity);
		vec2 motion = velocity.xy + velocity.z * p.xy / max(0.1, -p.z);
		float intensity = length(motion);
		vec2 axis = motion / max(0.001, intensity);
		float smear = plume ? 0.0 : min(0.017, intensity * 0.00175);
		p.xy += axis * corner.y * (size + smear) + vec2(axis.y, -axis.x) * corner.x * size;
		float fade = smoothstep(0.16, 0.54, -p.z) * (1.0 - smoothstep(0.32, 1.0, life));
		vec3 dirt = mix(vec3(0.025, 0.012, 0.004), vec3(0.155, 0.085, 0.04), seed.x) + 0.075 * gravel;
		vec3 spray = mix(vec3(0.13, 0.155, 0.18), vec3(0.50, 0.64, 0.77), seed.y);
		shade = vec4(mix(dirt, spray, water), fade * (plume ? 0.16 : 0.90 - 0.45 * water));
		if (stage > 0) {
			vec3 soil = stage == 1 ? vec3(0.677,0.170,0.039) : (stage == 2 ? vec3(1.0,0.548,0.21) : vec3(0.235,0.146,0.088));
			shade.rgb = soil * (dust ? 0.84 + 0.41 * seed.y : 0.19 + 0.67 * seed.y);
			shade.a = fade * (dust ? 0.29 : 0.81);
		}
		kind = vec4(seed.xz, water, plume ? 1.0 : 0.0);
		POSITION = PROJECTION_MATRIX * vec4(p, 1.0);
	}
}

void fragment() {
	vec2 p = corner * vec2(1.0 - 0.35 * corner.y, 1.0);
	float r2 = dot(p, p);
	float mask = 1.0 - smoothstep(0.09, 1.0, r2);
	vec3 tint = shade.rgb;
	if (kind.w > 0.5) {
		float vapor = texture(noise_map, p * 0.132 + kind.xy).r;
		if (stage > 0) {
			vapor = mix(vapor, texture(noise_map, p * 0.057 + kind.yx + seconds * 0.02).r, 0.67);
		}
		mask *= smoothstep(0.02, 0.86, vapor) * (1.0 - smoothstep(0.0, 0.94, r2));
	} else if (kind.z > 0.5) {
		vec2 delta = p - vec2(0.30, 0.28);
		float sparkle = exp(-10.0 * dot(delta, delta));
		tint += vec3(0.52, 0.64, 0.72) * sparkle;
		mask *= 0.40 + 0.44 * sparkle + 0.45 * r2;
	}
	ALBEDO = tint;
	ALPHA = shade.a * mask;
}
