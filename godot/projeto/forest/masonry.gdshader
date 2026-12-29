shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D straw : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D yard : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	float type = floor(0.5 + COLOR.a * 12.0);
	vec3 pigment = pow(COLOR.rgb, vec3(2.15));
	vec2 p = UV * 0.29;
	float flecks = dot(texture(stone, p*0.72).rgb, vec3(0.38,0.46,0.16));
	float patina = dot(texture(grain, p).rgb, vec3(0.3,0.6,0.1));
	float age = 0.89 + 0.48 * flecks + 0.24 * patina;
	float relief = 0.0;
	ROUGHNESS = 0.79;
	SPECULAR = 0.29;
	if (type < 0.5) {
		// Lime-washed masonry. Keep irregular stains at the foot of walls.
		pigment *= age * (0.75 + 0.25*smoothstep(0.0,1.05,UV.y));
	} else if (type < 1.5) {
		// Hewn timber.
		float slat = smoothstep(0.01,0.045,abs(fract(UV.x*3.4)-0.5));
		pigment *= (0.46 + 2.78 * patina + 0.49 * flecks) * mix(0.67,1.0,slat);
	} else if (type < 2.5) {
		float ribs = sin(UV.x * 36.55);
		float ridges = 1.0 - smoothstep(0.35,2.3,fwidth(UV.x)*36.55);
		pigment *= age * (0.91 + 0.17 * ribs * ridges);
		relief = 0.18 * ribs * ridges;
		METALLIC = 0.29;
		ROUGHNESS = 0.52;
	} else if (type < 3.5) {
		pigment *= age;
		METALLIC = 0.44;
		ROUGHNESS = 0.39;
	} else if (type < 4.5) {
		float fresnel = pow(1.0-abs(dot(NORMAL,VIEW)),3.0);
		pigment += vec3(0.22,0.32,0.37)*fresnel;
		METALLIC = 0.32;
		ROUGHNESS = 0.13;
		SPECULAR = 0.76;
	} else if (type < 5.5) {
		EMISSION = pigment * 3.45;
		ROUGHNESS = 0.21;
	} else if (type < 6.5) {
		vec3 dry = texture(straw, UV*vec2(0.35,0.21)).rgb;
		pigment *= 0.33 + dry*2.85;
	} else if (type < 7.5) {
		pigment *= 0.48 + 2.26*flecks + 0.25*patina;
	} else if (type < 8.5) {
		float rows = 1.0 - smoothstep(0.017,0.108,abs(fract(UV.y*3.25)-0.15));
		pigment *= (0.87 + 0.33*patina - rows*0.24) * (0.92+0.14*sin(UV.x*27.7));
	} else if (type > 9.5) {
		pigment = texture(yard,world_pos.xz*0.21).rgb * (0.83+flecks*0.6);
		ROUGHNESS = 0.94;
	} else {
		// Painted canvas and signal cloth.
		pigment *= 0.94+flecks*0.19;
		ROUGHNESS = 0.66;
	}
	vec3 right = normalize(dFdx(VERTEX));
	NORMAL = normalize(NORMAL + right*relief);
	ALBEDO = pigment;
}
