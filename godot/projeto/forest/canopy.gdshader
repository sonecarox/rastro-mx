shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, alpha_to_coverage;

uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaves : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool palm = false;
uniform float seconds = 0.0;
varying vec3 front_normal;
varying vec3 native_tint;
varying float part;
varying float height;

void vertex() {
	height = VERTEX.y;
	// Godot combines instance tint and vertex colour. The alpha channel
	// distinguishes the trunk, the fruits, and the moving leaves.
	part = COLOR.a;
	native_tint = COLOR.rgb;
	float phase = seconds*1.7 + dot(MODEL_MATRIX[3].xz,vec2(0.42,0.38));
	float crown = smoothstep(0.8, palm ? 10.0 : 6.7,height);
	float wind = sin(phase)+0.26*cos(phase*2.736 + VERTEX.x);
	VERTEX.xz += crown*vec2(0.108*wind,0.063*cos(0.88*phase));
	if (palm && part>0.75) {
		VERTEX.y += UV.y*0.075*sin(phase+VERTEX.z+VERTEX.x*0.95);
	}
	front_normal = normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 tone = native_tint;
	float cut = 1.0;
	if (part < 0.25) {
		vec2 st = vec2(UV.x,height)*(palm ? vec2(0.49,0.36) : vec2(0.56,0.58));
		vec3 woody = texture(bark,st).rgb;
		float rings = palm ? 0.925+0.09*sin(height*26.0+woody.r*1.9) : 1.0;
		float base = mix(0.48,1.0,smoothstep(-0.1,1.1,height));
		tone = woody*(palm ? vec3(1.03,0.88,0.72) : vec3(0.97,0.73,0.57))*rings*base;
	} else if (palm) {
		float fiber = 0.928+0.07*cos(UV.x*17.0);
		tone = clamp(tone,vec3(0.001),vec3(1.0));
		tone = tone*tone*fiber;
		NORMAL = front_normal*inversesqrt(max(0.001,dot(front_normal,front_normal)));
		BACKLIGHT = tone*0.58;
	} else {
		vec4 brush = texture(leaves,UV);
		vec3 panel = cross(dFdx(VERTEX),dFdy(VERTEX));
		float facing = abs(dot(panel,VIEW))*inversesqrt(max(1e-24,dot(panel,panel)));
		cut = brush.a*smoothstep(0.01,0.114,facing);
		float value = dot(brush.rgb,vec3(0.24,0.65,0.11));
		tone *= (0.06+2.93*value);
		NORMAL = normalize(front_normal);
		BACKLIGHT = tone*0.42;
	}
	ALPHA = cut;
	ALPHA_SCISSOR_THRESHOLD = mix(0.27,0.17,smoothstep(21.0,88.0,length(VERTEX)));
	ALPHA_ANTIALIASING_EDGE = 0.14;
	ALPHA_TEXTURE_COORDINATE = UV*2048.0;
	ALBEDO = tone;
	ROUGHNESS = 0.88;
}
