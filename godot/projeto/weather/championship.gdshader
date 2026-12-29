shader_type sky;
render_mode disable_fog;

// World-space equirectangular half dome. Red is optical coverage, green
// stores direct scattering and blue is light from the upper atmosphere.
uniform sampler2D cloud_field : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear, repeat_enable;
uniform vec3 sun;
uniform vec3 horizon;
uniform int stage;

vec3 stars(vec2 uv) {
	vec2 p = uv * vec2(1732.0, 433.0);
	vec2 cell = floor(p);
	float seed = fract(sin(dot(cell, vec2(97.81, 42.15))) * 13552.7);
	vec2 at = fract(p) - vec2(0.3, 0.38) - 0.42 * fract(seed * vec2(250.2, 449.3));
	float white = smoothstep(0.987, 0.999, seed);
	return vec3(0.78, 0.86, 1.0) * white * exp(-48.0 * dot(at,at)) * 0.58;
}

vec3 moon(vec3 view, float angle) {
	vec3 side = normalize(cross(vec3(0.0,1.0,0.0), sun));
	vec3 up = cross(sun, side);
	vec2 uv = vec2(dot(side,view),dot(up,view)) / 0.026;
	float edge = 1.0 - smoothstep(0.0246, 0.026, angle);
	vec3 normal = vec3(uv, sqrt(max(0.0, 1.0 - dot(uv,uv))));
	float light = smoothstep(-0.03, 0.49, dot(normal, vec3(-0.63, 0.24, 0.73)));
	float mare = textureLod(noise_map, uv * 0.055, 0.0).r * 0.62
		+ textureLod(noise_map, uv * 0.116 + 0.4, 0.0).r * 0.38;
	return vec3(0.87,1.01,1.14) * edge * (0.046 + light * (0.66 + 1.33 * mare));
}

void sky() {
	vec3 ray = normalize(EYEDIR);
	float h = clamp(ray.y, 0.0, 1.0);
	vec2 uv = vec2(atan(ray.x, -ray.z) / TAU + 0.5, asin(h) * 2.0 / PI);
	uv.y = clamp(uv.y, 0.001, 0.998);
	vec3 data = textureLod(cloud_field, uv, AT_CUBEMAP_PASS ? 1.45 : 0.15).rgb;
	float theta = length(ray - sun);
	float r2 = theta * theta;
	float haze = 1.0 - exp(-h * 13.0);
	vec3 ground;
	vec3 air;
	vec3 base;
	vec3 light;
	vec3 disc;
	if (stage == 1) {
		// Clear winter afternoon, sunlit shoulders and cool cumulus bases.
		vec3 blue = mix(vec3(0.050,0.286,0.703), vec3(0.009,0.078,0.276), smoothstep(0.17,0.97,h));
		air = mix(horizon, blue, 1.0 - exp(-h * 10.7));
		air += vec3(1.0,0.91,0.74) * (0.13 * exp(-3.7*r2) + 0.018/(0.012+r2));
		ground = vec3(0.186,0.075,0.033);
		base = vec3(0.219, 0.304, 0.472);
		light = vec3(1.73, 1.65, 1.59);
		disc = vec3(18.0,16.4,13.5) * (1.0 - smoothstep(0.015,0.018,theta));
	} else if (stage == 2) {
		// Aerosols over the sea absorb blue. The opposite horizon keeps a
		// pink afterglow and the top of the dome stays clear and cool.
		float toward = exp(-1.64*r2);
		vec3 pink = mix(vec3(0.715,0.284,0.224), vec3(1.57,0.49,0.096), toward);
		air = mix(horizon, pink, smoothstep(0.0,0.116,h));
		air = mix(air, vec3(0.116,0.160,0.325), smoothstep(0.032,0.37,h));
		air = mix(air, vec3(0.013,0.066,0.199), smoothstep(0.30,0.80,h));
		air += vec3(1.0,0.392,0.081) * (0.48 * toward + 0.032 / (0.008 + r2));
		ground = vec3(0.238,0.117,0.061);
		base = mix(vec3(0.127,0.081,0.141), vec3(0.331,0.119,0.075), toward);
		light = mix(vec3(1.06,0.358,0.157), vec3(2.31,0.870,0.187), toward);
		disc = vec3(14.5,6.0,1.43) * (1.0 - smoothstep(0.033,0.035,theta));
	} else {
		air = mix(horizon, vec3(0.006,0.017,0.078), 1.0-exp(-7.7*h));
		air = mix(air, vec3(0.001,0.003,0.017), smoothstep(0.25,0.94,h));
		air += vec3(0.32,0.57,0.95) * (0.019 * exp(-3.3*r2) + 0.00028 / (0.004 + r2));
		air += stars(uv) * smoothstep(0.075,0.27,h);
		ground = vec3(0.024,0.018,0.013);
		base = vec3(0.017,0.019,0.038);
		light = vec3(0.049,0.094,0.171);
		disc = moon(ray,theta);
	}
	// A break in the cloud bank towards the sun keeps the disc visible.
	float opening = 1.0 - (stage == 1 ? 0.79 : 0.99) * exp(-r2 * (stage == 2 ? 15.0 : 28.0));
	float density = haze * opening;
	float scattered = data.g;
	if (stage == 1) {
		scattered *= sqrt(clamp(data.g / max(data.r,0.001),0.0,1.0));
	}
	vec3 cloud = base * (data.r + data.b * 0.62) + (light - base) * scattered;
	vec3 solar = AT_CUBEMAP_PASS ? vec3(0.0) : disc;
	vec3 radiance = (air + solar) * (1.0 - data.r * density) + cloud * density;
	COLOR = mix(ground, radiance, smoothstep(-0.16,0.0,ray.y));
}
