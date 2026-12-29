shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled, shadows_disabled;

// +X points to the beach. UV.x carries the local X of the dry sand.
// The first normal comes from the derivative of four waves. Two moving
// scales of a seamless slope map then break up reflections and shore foam.
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sun = vec3(-0.727, 0.188, -0.661);
uniform float seconds = 0.0;
uniform float detail = 1.0;
varying vec3 point;
varying vec2 slope;
varying float whitecap;
varying float depth_m;

vec4 swell(vec2 p, vec2 dir, float period, float speed, float amp) {
	float k = 6.2831853 / period;
	float phase = k * (dot(p,dir) - seconds * speed);
	float shape = sin(phase);
	float sharp = 1.0 + 0.31 * shape;
	return vec4(amp * (shape + 0.155 * shape * shape), dir * (amp * k * cos(phase) * sharp), shape);
}

void vertex() {
	vec2 p = VERTEX.xz;
	float offshore = UV.x - p.x;
	float beach = smoothstep(-4.0, 18.0, offshore);
	float choppy = smoothstep(0.0, 48.0, offshore);
	float swell_scale = mix(0.28, 1.0, beach);
	vec4 a = swell(p + vec2(1.0 * sin(p.y * 0.18), 0.0),vec2(0.997,0.071),11.7,3.75,0.39);
	vec4 b = swell(p,vec2(0.94,-0.34),7.8,2.3,0.21);
	vec4 c = swell(p,vec2(0.668,0.744),5.4,1.65,0.09);
	vec4 d = swell(p,vec2(0.835,-0.55),25.1,5.4,0.32);
	vec4 w = (a + b + c + d * choppy) * swell_scale;
	VERTEX.y += w.x;
	slope = w.yz;
	point = VERTEX;
	whitecap = a.w * 0.67 + b.w * 0.23 + d.w * 0.10;
	depth_m = offshore;
}

void fragment() {
	vec3 eye = normalize(CAMERA_POSITION_WORLD - point);
	float dist = length(CAMERA_POSITION_WORLD - point);
	vec2 p = point.xz;
	vec2 drift = vec2(seconds * 0.017, seconds * 0.008);
	vec3 m = texture(ripples, p * vec2(0.036,0.021) - drift * 2.29).rgb;
	vec3 n = texture(ripples, p * vec2(0.102,0.044) + drift.yx - drift).rgb;
	vec2 normals = (m.gb - 0.5) * 0.47 + (n.gb - 0.5) * 0.25;
	float granules = n.r;
	if (detail > 0.25) {
		vec3 e = texture(ripples, p * vec2(0.24,0.153) - 2.5 * drift.yx).rgb;
		normals += (e.gb - 0.5) * 0.185;
		granules = mix(n.r, e.r, 0.46);
	}
	vec3 normal = normalize(vec3(-slope.x + normals.x, 1.0, -slope.y + normals.y));
	vec3 mirror = reflect(-eye, normal);
	vec3 light = normalize(sun);
	float blaze = max(0.0,dot(mirror,light));
	float facing = max(0.0, dot(eye,normal));
	float fresnel = 0.074 + 0.81 * pow(1.0 - facing, 4.6);
	float sunset = smoothstep(0.24,0.992,dot(normalize(mirror.xz),normalize(light.xz)));
	float tide = depth_m + 1.73 * (m.r - 0.5) + 1.3 * point.y;
	float shallow = 1.0 - smoothstep(-1.5,19.0,tide + n.r * 4.2);
	vec3 deep = mix(vec3(0.010,0.076,0.118), vec3(0.034,0.265,0.264), shallow);
	deep *= 0.85 + 0.27 * m.r + 0.20 * max(0.0,point.y);
	vec3 sky = mix(vec3(0.24,0.39,0.54), vec3(0.064,0.184,0.335), smoothstep(0.0,0.69,mirror.y));
	sky = mix(sky,vec3(1.03,0.481,0.204), sunset * 0.79 * (1.0 - smoothstep(0.0,0.49,mirror.y)));
	vec3 sea = mix(deep,sky,fresnel);
	float glare = 0.33 * pow(blaze, 48.0) + 1.58 * pow(blaze, 340.0) + 5.7 * pow(blaze, 1800.0);
	sea += vec3(1.0,0.59,0.31) * glare;
	float roll = sin((tide + seconds * 2.88 + m.r * 1.73) * 0.899);
	float edge = 1.0 - smoothstep(-0.58, 3.3, tide - 0.88 * roll);
	float crest = smoothstep(0.46,0.91,whitecap + (m.r-0.5)*0.44) * (1.0 - smoothstep(6.0,44.0,tide));
	float surf = smoothstep(0.62,1.12,roll+0.35*(n.r-0.5)) * (1.0-smoothstep(0.0,23.0,tide));
	float foam = smoothstep(0.68,1.03,granules * 0.64 + 0.26*m.r + edge + surf*0.73 + crest*0.85);
	sea = mix(sea,vec3(0.91,0.89,0.798)*(0.56+granules*0.55),foam*0.89);
	float haze = smoothstep(74.0,295.0,dist);
	vec3 horizon = mix(vec3(0.18,0.286,0.367),vec3(0.65,0.359,0.21),sunset*0.8);
	ALBEDO = mix(sea,horizon,haze*0.81);
}
