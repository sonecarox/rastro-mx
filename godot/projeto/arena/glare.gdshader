shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
varying vec4 params;
varying vec3 ink;
void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 toward = CAMERA_POSITION_WORLD-origin;
	float dist = length(toward);
	vec3 dir = normalize(MODEL_MATRIX[2].xyz);
	vec3 eye = normalize(toward);
	float facing = dot(eye,dir);
	float size = INSTANCE_CUSTOM.x;
	params = vec4(INSTANCE_CUSTOM.z,facing,dist,INSTANCE_CUSTOM.w);
	ink = COLOR.rgb;
	vec3 point;
	if (INSTANCE_CUSTOM.z > .5) {
		// Uma superfície axial com bordas suaves no ar empoeirado.
		float u = UV.y;
		point = origin + dir*(u*INSTANCE_CUSTOM.y);
		point += normalize(cross(dir,eye))*(UV.x*2.-1.)*(size+u*INSTANCE_CUSTOM.y*.17);
	} else {
		vec2 offset = VERTEX.xy * size * (1.+dist*.002);
		point = origin + INV_VIEW_MATRIX[0].xyz*offset.x + INV_VIEW_MATRIX[1].xyz*offset.y;
		point += eye*.32;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(point,1.);
}
void fragment() {
	float alpha;
	if (params.x > .5) {
		float radial = pow(max(0.,1.-abs(UV.x*2.-1.)),1.75);
		alpha = radial * pow(clamp(1.-UV.y,0.,1.),1.85)*smoothstep(0.,.12,UV.y);
		alpha *= smoothstep(-.75,.36,params.y)*.112;
	} else {
		vec2 uv = abs(UV-.5)*2.;
		float r = length(uv);
		float glow = pow(max(0.,1.-r),3.);
		float flare = exp(-uv.y*108.)*exp(-uv.x*3.)+exp(-uv.x*210.)*exp(-uv.y*6.);
		float angle = params.w<0.?1.:smoothstep(.01,.82,params.y);
		alpha = (glow*.62+flare*.5)*angle*abs(params.w);
	}
	ALBEDO = ink;
	ALPHA = alpha*(1.-smoothstep(175.,412.,params.z));
}
