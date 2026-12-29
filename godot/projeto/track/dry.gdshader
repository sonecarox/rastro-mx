shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// Metros locais (lateral, longitudinal). O relevo e as manchas de cascalho
// usam o mesmo mapa por vértice que define a aderência na simulação.
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D grit : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grit_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D verge : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D verge_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tracks : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tracks_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 base_tint = vec3(1.);
uniform vec3 edge_tint = vec3(1.);
uniform vec3 grit_tint = vec3(1.);
uniform vec4 tyres = vec4(5000.,0.,5000.,1.);
uniform float contact_strength = 0.;
uniform float soil_light = 1.;
uniform int stage = 1;
varying vec3 world;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031,.11369,.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}
float noise2(vec2 p) {
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec2 i = floor(p);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
			mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 pos = world.xz;
	vec2 ds = UV;
	float patch = noise2(pos*.39);
	float variation = noise2(pos*.083);
	float fine = noise2(pos*3.43);
	float fringe = UV2.x+(patch-.5)*1.56+(fine-.5)*.72;
	float outside = smoothstep(-.53,1.28,fringe);
	float gravel = smoothstep(.12,.9,COLOR.r+.72*(patch-.5));
	float turn = .67*sin(ds.y*.065)+.28*sin(ds.y*.21+.9);
	float lane = ds.x+turn+.11*sin(ds.y*.25+ds.x*1.33)+.16*sin(ds.y*.121+ds.x*.81);
	vec2 uv = (ds+.065*vec2(sin(ds.y),sin(ds.x*1.1)))*.28;
	vec2 uv2 = (ds+.17*vec2(sin(ds.y*.42),0.))*.36;
	vec2 uv3 = pos*.204;
	vec2 rut = vec2(lane*.246,ds.y*.212);
	vec3 base = texture(dirt,uv).rgb*base_tint;
	vec3 stone = texture(grit,uv2).rgb*grit_tint;
	vec3 border = texture(verge,uv3).rgb*edge_tint;
	vec2 ar = texture(dirt_arm,uv).rg;
	float scuff = mix(.08, .78,gravel)+.25*smoothstep(-1.74,-.19,fringe);
	vec3 earth = mix(base,stone,clamp(scuff+.22*(patch-.45),.01,.96));
	vec2 n = mix(texture(dirt_n,uv).xy,texture(grit_n,uv2).xy,scuff);
	// Grupos de cravos, sulcos rasos e sombras curtas no miolo de terra batida.
	float stripes = lane*.577+.008*sin(ds.y*1.46+lane*4.)+.13*cos(ds.y*.085+ds.x*.89);
	float offset = fract(stripes+.5)-.5;
	float d = abs(offset);
	float fade = (1.-smoothstep(12.,42.,-VERTEX.z))*smoothstep(.0,.24,patch);
	float tyre_mark = (1.-smoothstep(.025,.057,d))*fade;
	float tread = smoothstep(-.34,.14,sin(ds.y*45.+d*60.+.66*sin(offset*135.)));
	float groove = ((1.-smoothstep(.035,.135,d))*.19+tyre_mark*(.11+.27*tread))*(.27+.87*noise2(vec2(ds.x*1.2,ds.y*.15)));
	float rutted = texture(tracks,rut).r;
	earth *= (.8+.25*patch+.12*fine)*(.85+.30*variation);
	earth *= clamp(.88+1.64*rutted,.72,1.18)*(1.-groove);
	n = mix(n,texture(tracks_n,rut).xy,.35+.13*patch);
	n.x += offset*tyre_mark*1.02;
	border *= .72+.29*variation+.23*patch;
	vec3 final_color = mix(earth,border,outside);
	n = mix(n,texture(verge_n,uv3).xy,outside);
	if (stage == 2) {
		// Faixa úmida junto ao mar.
		final_color *= mix(1.,.44,smoothstep(15.,23.,-world.x));
	}
	vec2 rel = pos-.5*(tyres.xy+tyres.zw);
	vec2 axis = normalize(tyres.xy-tyres.zw);
	float axle = abs(dot(rel,axis));
	float side = dot(rel,vec2(-axis.y,axis.x));
	float contact = exp(-48.*(axle-.74)*(axle-.74)-82.*side*side)*contact_strength;
	float underneath = exp(-1.4*axle*axle-5.8*side*side)*contact_strength;
	float occlusion = (1.-.9*contact)*(1.-.63*underneath);
	ALBEDO = final_color * occlusion * soil_light * (.81+.19*ar.r);
	NORMAL_MAP = vec3(n,1.);
	NORMAL_MAP_DEPTH = stage == 2 ? .89 : 1.07;
	AO = mix(ar.r,1.,outside)*occlusion;
	ROUGHNESS = mix(clamp(.48+.44*ar.g-.085*groove,.58,.97),.89,outside);
	METALLIC = 0.;
	SPECULAR = .32*occlusion;
}