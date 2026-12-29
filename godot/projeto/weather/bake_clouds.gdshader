shader_type canvas_item;
render_mode unshaded, blend_disabled;

// This material is used only by bake_clouds.gd. The three channels are
// coverage, direct scattering towards the sun and cloud-top illumination.
uniform sampler2D field : filter_linear, repeat_enable;
uniform vec3 sunlight;
uniform vec3 offset;
uniform float cover;
uniform float thickness;

float turbulence(vec3 p) {
	vec3 q = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 index = q.xz + vec2(37.0, 17.0) * q.y + f.xz;
	vec2 n = textureLod(field, (index + 0.5) / 256.0, 0.0).rg;
	return mix(n.r, n.g, f.y);
}

float density(vec3 p, bool detail) {
	float h = (p.y - 1.0) / thickness;
	vec3 q = p + offset;
	float broad = turbulence(q * vec3(0.71, 0.14, 0.71));
	vec3 r = q * vec3(1.67, 2.34, 1.67);
	float fine = turbulence(r) * 0.35 + turbulence(r * 2.18) * 0.19
		+ turbulence(r * 4.55) * 0.092;
	if (detail) {
		fine += 0.058 * turbulence(r * 9.80) + 0.032 * turbulence(r * 19.9)
			+ 0.018 * turbulence(r * 41.33) + 0.009 * turbulence(r * 85.4);
	} else {
		fine += 0.058;
	}
	float bottom = 0.018 + (1.0 - broad) * 0.045;
	float cap = min(1.0, 0.24 + broad * 0.92);
	float shape = smoothstep(bottom, 0.23, h) * (1.0 - smoothstep(0.30, cap, h));
	float moisture = 0.268 * broad + fine + 0.235 * shape - cover;
	return smoothstep(0.0, 0.20, moisture) * shape;
}

float attenuation(vec3 p) {
	float sum = 0.0;
	float base = 0.0;
	float step_size = 0.033;
	for (int i = 0; i < 6; i++) {
		vec3 sample_pos = p + sunlight * (base + 0.5 * step_size);
		if (sample_pos.y > 1.0 + thickness) {
			break;
		}
		sum += density(sample_pos, false) * step_size;
		base += step_size;
		step_size *= 1.94;
	}
	return exp(-sum * 6.4 / thickness);
}

void fragment() {
	float phi = (UV.x - 0.5) * TAU;
	float elevation = UV.y * PI * 0.5;
	vec3 dir = vec3(sin(phi) * cos(elevation), sin(elevation), -cos(phi) * cos(elevation));
	float y = max(0.032, dir.y);
	float advance = thickness / y / 112.0;
	float transmission = 1.0;
	float scatter = 0.0;
	float sky = 0.0;
	// A curved layer keeps the horizon from degenerating into parallel bands.
	float ray_start = 2.0 / (y + sqrt(y * y + 0.009));
	advance = min(advance, 0.12);
	for (int i = 0; i < 112; i++) {
		vec3 here = dir * (ray_start + (float(i) + 0.5) * advance);
		here.y += 0.00225 * dot(here.xz, here.xz);
		if (here.y > 1.0 + thickness || transmission < 0.003) {
			break;
		}
		float mass = density(here, true);
		if (mass < 0.002) {
			continue;
		}
		float weight = transmission * (1.0 - exp(-mass * advance * 9.1 / thickness));
		scatter += weight * (0.15 + 0.85 * attenuation(here));
		sky += weight * (here.y - 1.0) / thickness;
		transmission -= weight;
	}
	COLOR = vec4(1.0 - transmission, scatter, sky, 1.0);
}
