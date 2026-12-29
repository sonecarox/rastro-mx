shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// UV está em metros (distância lateral, avanço). UV2 guarda borda e água.
// Os canais de cor guardam as manchas de cascalho e de barro.
uniform sampler2D road_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D soil_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D gravel_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D forest_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D forest_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D canopy_ao : repeat_enable, filter_linear_mipmap;
uniform vec4 tyres = vec4(5000.,0.,5000.,1.);
uniform float clock = 0.;
uniform float contact_strength : hint_range(0., 1.) = 0.;
uniform float soil_light : hint_range(0.1, 4.0) = 1.0;
uniform bool ripples = true;
varying vec3 world;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031,.11369,.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float value_noise(vec2 p) {
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec2 i = floor(p);
	return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),
			mix(hash21(i+vec2(0.,1.)),hash21(i+1.),f.x),f.y);
}

vec2 drops(vec2 p) {
	vec2 grid = p * 2.75;
	vec2 cell = floor(grid);
	float k = hash21(cell);
	vec2 center = vec2(.22+.56*k, .22+.56*hash21(cell+7.));
	vec2 v = fract(grid)-center;
	float d = length(v);
	float t = fract(clock*(1.35+k*.6)+hash21(cell+5.));
	float wave = d-t*.5;
	float wet = exp(-abs(wave)*17.)*sin(wave*84.)*(1.-t);
	return wet*v/(d+.003)*(1.-smoothstep(.22,.35,d));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 ds = UV;
	vec2 wp = world.xz;
	float clouds = value_noise(wp*.36);
	float stones = value_noise(ds*3.5);
	float patchy = value_noise(wp*1.83);
	float leaf_edge = UV2.x+(.5-clouds)*1.42+(.5-stones)*.61+(.5-patchy)*.44;
	float forest = smoothstep(-.81,.48,leaf_edge);
	float loose = smoothstep(.08,.94,COLOR.r+(.5-clouds)*.52);
	float mud = smoothstep(.1,.92,COLOR.g+(.5-clouds)*.56);
	float small_pool = smoothstep(.72,.94,clouds+.09*patchy+.04*stones)*.39;
	float pooled = UV2.y+(patchy-.5)*.19+(stones-.5)*.12;
	float water = smoothstep(.062,.136,pooled)*(1.-forest)*smoothstep(.0,.085,UV2.y);
	float damp = .15+.64*clouds+.2*patchy;
	float lane = ds.x+.37*sin(ds.y*.128)+.61*sin(ds.y*.047+.6);
	vec2 road_uv = vec2(lane/.98,ds.y*.92)/4.7;
	vec2 soil_uv = (ds+.08*vec2(sin(ds.y*.8),sin(ds.x*1.1)))/2.84;
	vec2 gravel_uv = ds*(1.44/4.95);
	vec2 litter_uv = wp*.275;
	float blend = clamp(.2+mud*.42+.53*(value_noise(wp*.31+67.)-.31),.07,.92);
	vec3 road = mix(texture(road_color,road_uv).rgb*vec3(1.15,1.28,1.49),
			texture(soil_color,soil_uv).rgb*vec3(.86,.83,.77), blend);
	vec3 gravel = texture(gravel_color,gravel_uv).rgb*vec3(.85,.785,.707);
	vec3 leaves = texture(forest_color,litter_uv).rgb*vec3(.387,.54,.355);
	vec2 arms = mix(mix(texture(road_arm,road_uv).rg, texture(soil_arm,soil_uv).rg,blend),
			texture(gravel_arm,gravel_uv).rg,loose);
	arms = mix(arms, vec2(.82,.84),forest);
	float bands = abs(fract(lane*.56+.026*cos(ds.y*1.5+lane*3.))-.5);
	float line = 1.-smoothstep(.019,.051,bands);
	float tread = (.2+.8*smoothstep(-.4,.12,sin(ds.y*43.+bands*66.)))*line;
	float groove = ((1.-smoothstep(.03,.13,bands))*.45+.42*tread)
			* smoothstep(0.,.19,clouds)*(1.-smoothstep(12.,32.,-VERTEX.z));
	vec3 dirt = mix(road,gravel,loose*(.66+.32*clouds)+.27*smoothstep(-1.9,-.22,leaf_edge)*(1.-loose));
	dirt *= mix(1.05,.58,mud)*(.92-.25*groove+.14*clouds+.08*stones);
	float film = max(water,small_pool*(1.-loose)*(1.-forest));
	vec3 base = mix(dirt,leaves,forest)*(.72+.28*arms.r);
	base *= .76+.34*value_noise(wp*.107)+.19*patchy;
	base *= 1.-.14*smoothstep(-1.4,.25,leaf_edge);
	base *= texture(canopy_ao, vec2(ds.y/2000.,clamp(.5+ds.x/48.,.002,.998))).r;
	base = mix(base,vec3(.021,.026,.024),film*.79);
	vec2 relative = wp-.5*(tyres.xy+tyres.zw);
	vec2 axle_axis = normalize(tyres.xy-tyres.zw);
	float axle = abs(dot(relative,axle_axis));
	float side = dot(relative,vec2(-axle_axis.y,axle_axis.x));
	float contact = exp(-48.*(axle-.74)*(axle-.74)-82.*side*side)*contact_strength;
	float underbody = exp(-1.4*axle*axle-5.8*side*side)*contact_strength;
	float occlusion = (1.-.86*contact)*(1.-.57*underbody);
	float wet_rough = .27+arms.g*.38-damp*.15-mud*.14+loose*.14-.092*groove;
	float rough = mix(clamp(wet_rough,.18,.82),.69,forest);
	vec2 n = mix(mix(texture(road_normal,road_uv).xy,texture(soil_normal,soil_uv).xy,blend),
			texture(gravel_normal,gravel_uv).xy,loose);
	n = (mix(n,texture(forest_normal,litter_uv).xy,forest)*2.-1.)*mix(.76,1.06,forest);
	if (film > .025) {
		vec2 rings = vec2(0.);
		if (ripples) {
			rings = drops(wp)+drops(wp*1.2+vec2(17.,31.))*.67;
		}
		n = mix(n, rings*.115+vec2(sin(ds.y*17.+clock*2.),cos(ds.x*32.+clock*1.4))*.006, film);
	}
	NORMAL_MAP = vec3(n*.5+.5, 1.0);
	ALBEDO = base * occlusion * soil_light;
	AO = occlusion;
	ROUGHNESS = mix(rough,.085,film);
	METALLIC = .015;
	SPECULAR = mix(.47,.65,film)*occlusion;
}