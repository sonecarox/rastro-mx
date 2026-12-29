shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D cliff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normals : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 world;
varying vec3 face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	vec3 n = normalize(face);
	vec3 tri = pow(abs(n),vec3(4.));
	tri /= max(dot(tri,vec3(1.)),.001);
	vec2 macro_uv = (world.xz + world.y*vec2(.52,.67))*.042;
	vec3 mottling = texture(gravel,macro_uv).rgb;
	float weather = clamp(dot(mottling,vec3(.7,1.5,.9)),.10,.86);
	float phase = .41*sin(world.x*.13+world.z*.092)+.16*cos(world.y*1.61+world.x*.29);
	vec3 vec = vec3(world.x,world.y*1.24+phase,world.z)*.176;
	vec3 stone = texture(cliff,vec.zy).rgb*tri.x+texture(cliff,vec.xz).rgb*tri.y+texture(cliff,vec.xy).rgb*tri.z;
	vec2 dx = texture(normals,vec.zy).xy*2.-1.;
	vec2 dy = texture(normals,vec.xz).xy*2.-1.;
	vec2 dz = texture(normals,vec.xy).xy*2.-1.;
	vec3 bump = vec3(.0,dx.y,dx.x)*tri.x+vec3(dy.x,.0,dy.y)*tri.y+vec3(dz.x,dz.y,.0)*tri.z;
	float stratum = .5+.5*cos((world.y+.63*phase)*1.64 + weather);
	float stain = smoothstep(.3,.59,weather+.115*stratum);
	float talus = max(smoothstep(.45,.99,n.y)*.47,1.-COLOR.a);
	vec3 crust = mix(stone,texture(gravel,macro_uv*4.).rgb,talus);
	crust *= mix(vec3(.89,.93,.98),vec3(1.42,1.065,.895),stain);
	float shade = COLOR.r*mix(.82,1.2,COLOR.g)*(.7+.6*weather)*(.93+.09*stratum);
	ALBEDO = crust*shade*1.42;
	EMISSION = .016*ALBEDO;
	NORMAL = normalize((VIEW_MATRIX * vec4(n+bump*.66,0.)).xyz);
	ROUGHNESS = .92;
	SPECULAR = .2;
}
