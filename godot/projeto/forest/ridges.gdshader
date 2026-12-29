shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D wall : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D strata : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform int surface_type = 0; // 0 laterita, 1 costão, 2 areia
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec3 triplanar(sampler2D tex, vec3 p, vec3 w) {
	return texture(tex,p.zy).rgb*w.x + texture(tex,p.xz).rgb*w.y + texture(tex,p.xy).rgb*w.z;
}
void fragment() {
	vec3 n = normalize(world_normal);
	vec3 wh = pow(abs(n), vec3(4.0));
	vec3 w = wh/(wh.x+wh.y+wh.z+0.000001);
	vec3 p = world_pos;
	vec3 albedo;
	vec2 grain;
	if(surface_type == 2) {
		vec2 st = p.xz*0.23 + p.y*vec2(0.026,0.061);
		vec3 drift = texture(strata,p.zx*0.029).rgb;
		vec3 sand = texture(wall, st).rgb;
		float vigor = clamp(0.76 + drift.r*0.47,0.72,1.28);
		albedo = sand * vigor * vec3(1.07,1.05,1.03);
		grain = (texture(wall_n,st).rg-0.5)*0.47;
	} else {
		vec3 st = p*vec3(0.147,0.175,0.147);
		vec3 slab = triplanar(wall,st,w);
		vec3 bed = triplanar(strata,p*0.073,w);
		float strata_line = p.y*1.98+sin(0.093*p.x+0.073*p.z)*0.95+bed.r*2.2;
		float seam = pow(0.5+0.5*cos(strata_line),7.0);
		float fine = cos(strata_line*3.1+slab.r*2.37);
		float band = 0.955 + 0.09*sin(strata_line*0.246) - 0.17*seam + 0.028*fine;
		if(surface_type == 0) {
			float umber = dot(slab,vec3(0.45,0.41,0.14));
			vec3 rust = vec3(1.55,0.61,0.32)*umber;
			vec3 iron = mix(rust,bed*vec3(1.22,1.05,0.94),0.44);
			albedo = mix(iron,bed*vec3(0.95,0.96,0.92),0.55*smoothstep(0.68,0.96,n.y));
			albedo *= (0.86+slab.r*1.22)*band;
		} else {
			float wet = smoothstep(0.16,1.9,p.y);
			albedo = (0.31+0.48*wet)*slab*vec3(0.91,0.93,1.02)*band;
			albedo *= 0.89+0.69*bed.r;
			albedo = mix(albedo,bed*0.94,smoothstep(0.69,0.99,n.y)*0.43*wet);
		}
		grain = (texture(wall_n,st.zy).rg*w.x + texture(wall_n,st.xz).rg*w.y + texture(wall_n,st.xy).rg*w.z-0.5)*0.83;
	}
	ALBEDO = albedo * COLOR.r;
	vec3 axis1 = normalize(dFdx(VERTEX));
	vec3 axis2 = normalize(dFdy(VERTEX));
	NORMAL = normalize(NORMAL + grain.x*axis1 + grain.y*axis2);
	ROUGHNESS = surface_type == 1 ? mix(0.37,0.84,smoothstep(0.3,1.5,p.y)) : 0.94;
	SPECULAR = surface_type == 1 ? 0.42 : 0.17;
}
