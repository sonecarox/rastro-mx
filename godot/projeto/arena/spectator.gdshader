shader_type spatial;
render_mode cull_disabled;
uniform float clock = 0.;
varying vec3 fabric;
varying float flare;

void vertex() {
	float t = clock;
	vec4 param = INSTANCE_CUSTOM;
	float phase = param.y * 47.32;
	float reach = UV.y;
	float beat = 3.2 + param.w * 2.1;
	float turn = t*beat+phase;
	float bob = .46 + .54*pow(.5+.5*sin(t*1.92+MODEL_MATRIX[3].x*.44+MODEL_MATRIX[3].z*.7),3.);
	VERTEX.x += .092 * sin(phase+t*2.1) * smoothstep(.3,2.0,VERTEX.y);
	VERTEX.y += (sin(turn)*.06+.08)*smoothstep(.13,1.3,VERTEX.y)*bob;
	VERTEX.x += sin(turn)*reach*.081;
	VERTEX.y += cos(turn)*reach*.086;
	VERTEX.z += cos(turn+.2)*reach*.058;
	float role = UV.x;
	vec3 skin = mix(vec3(.18,.078,.038),vec3(.84,.54,.35),param.x);
	vec3 shirt = COLOR.rgb;
	flare = 0.;
	if (role < .5) {
		fabric = vec3(.042,.053,.082)*(.32+param.w);
	} else if (role < 1.5) {
		fabric = shirt;
	} else if (role < 2.5) {
		fabric = skin;
	} else if (role < 3.5) {
		fabric = vec3(.062,.038,.02)*(.25+param.z*2.9);
	} else if (role < 4.5) {
		fabric = param.w < .35 ? shirt*.56 : vec3(.035,.041,.052);
	} else if (role < 5.5) {
		fabric = vec3(.92,.89,.82);
	} else {
		fabric = vec3(.45,.56,.77);
		flare = smoothstep(.954,.995,sin(phase*1.4+clock*(1.2+param.x))*cos(phase+clock*.61))*7.5;
	}
	fabric *= (.84 + .14*param.z) * mix(.59,1.,smoothstep(.6,1.4,VERTEX.y));
}

void fragment() {
	ALBEDO = fabric;
	EMISSION = fabric*vec3(.21,.235,.26)+flare*vec3(.8,.91,1.);
	ROUGHNESS = .88;
	SPECULAR = .22;
}
