shader_type spatial;

// Coated steel with anodized end caps, race chequers and a painted pinstripe.
uniform vec4 medal : source_color;
uniform vec4 team : source_color;
uniform bool footing = false;
uniform vec4 soles = vec4(0.0);
varying vec3 local;
varying vec3 n;
void vertex() {
	local = VERTEX;
	n = NORMAL;
}
void fragment() {
	float x = local.x;
	float y = local.y;
	float slash = x - y*0.151;
	float bruise = 0.89 + 0.08*sin(179.0*y + sin(33.0*x)) + 0.03*sin(450.0*y);
	vec3 c = vec3(0.019,0.026,0.036);
	float glow = 0.08;
	ROUGHNESS = 0.53;
	METALLIC = 0.37;
	if (abs(n.z)>0.9) {
		if (slash< -0.286) {
			c = mix(c,medal.rgb, 0.105);
			if (slash> -0.308) { c=medal.rgb; glow=0.21; }
		}
		if (slash> -0.320 && slash< -0.314) { c = vec3(0.008); }
		if (slash>0.475 || slash< -0.668) {
			float tile = mod(floor(slash*16.0) + floor(y*16.0), 2.0);
			c += vec3(0.026)*tile*smoothstep(0.0,0.26,abs(slash)-0.47);
		}
		if (slash > 0.708 || slash< -0.764) { c = team.rgb * 0.82; glow = 0.19; }
	} else {
		c *= mod(floor((local.z-y*0.46)*12.0),2.0) > 0.1 ? 1.0 : 1.48;
	}
	if (footing) {
		vec2 l = (local.xz-soles.xy) / vec2(0.172,0.293);
		vec2 r = (local.xz-soles.zw) / vec2(0.172,0.293);
		float lift = smoothstep(0.0,1.02,min(dot(l,l),dot(r,r)));
		float grooves = 268.0*local.z+99.0*abs(local.x);
		float rill = 0.5+0.5*sin(grooves)*(1.0-smoothstep(1.5,3.2,fwidth(grooves)));
		c = vec3(0.027,0.035,0.044) * (0.82+0.18*rill);
		AO = mix(0.08,1.0,lift);
		AO_LIGHT_AFFECT = 0.76;
		SPECULAR = 0.15 * lift;
		METALLIC = 0.06;
		ROUGHNESS = 0.79;
		glow = 0.0;
	}
	ALBEDO = c*bruise;
	EMISSION = c*glow;
}
