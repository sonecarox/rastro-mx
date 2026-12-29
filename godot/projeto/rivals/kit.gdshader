shader_type spatial;
render_mode cull_disabled;

// A single material per outfit. Regions are cut into the model, so panel
// boundaries and jersey graphics follow the posed rider under every light.
uniform vec4 paint : source_color;
uniform float livery;
uniform bool ceremony = false;
uniform sampler2D print_mask : filter_linear_mipmap, repeat_disable;
varying vec3 local;
const vec3 INK = vec3(0.009,0.014,0.021);
const vec3 STEEL = vec3(0.049,0.072,0.095);
const vec3 BONE = vec3(0.84,0.841,0.78);
void vertex() {
	local = VERTEX;
}
void fragment() {
	int part = int(UV2.x + 0.5);
	float a = UV.x;
	float y = UV.y;
	vec3 brand = paint.rgb;
	vec3 accent = livery < 0.5 ? vec3(0.99,0.48,0.014) :
		livery < 1.5 ? vec3(0.87,0.12,0.03) :
		livery < 2.5 ? vec3(0.1,0.34,0.73) :
		livery < 3.5 ? vec3(0.87,0.94,0.102) :
		livery < 4.5 ? vec3(0.086,0.39,0.22) : vec3(0.81,0.84,0.85);
	vec3 c = INK;
	ROUGHNESS = UV2.y;
	METALLIC = 0.012;
	if (part == 1) { c = brand; }
	if (part == 2) { c = BONE; }
	if (part == 3) { c = STEEL; }
	if (part == 4) {
		// Mirrored goggles, dark at the edges and warm at the crown.
		float sun = smoothstep(0.22, 0.92, y);
		c = mix(vec3(0.019,0.046,0.075), mix(accent, vec3(1.0,0.258,0.016), 0.73), sun);
		c += vec3(0.55,0.39,0.18) * smoothstep(0.67,0.76,y);
		c *= 1.0 - 0.71 * pow(abs(sin(a)), 4.0);
		METALLIC = 0.77;
		EMISSION = 0.13*c;
	}
	if (part == 5) { c=accent; }
	if (part == 6) { c=vec3(0.28,0.31,0.33); METALLIC=0.72; }
	if (part == 7) { c=vec3(0.0025,0.003,0.0045); }
	if (part == 8) { c=brand*0.36; }
	if (part == 10) {
		// Helmet racing panels wrap the crown and meet at the chin.
		float sweep = abs(sin(a)) + 0.39*y + 0.12*cos(3.0*a+livery);
		c = mix(brand, BONE, step(0.99,sweep));
		if (sweep > 0.80 && sweep < 0.94) { c=INK; }
		if (sweep > 0.76 && sweep < 0.80) { c=accent; }
		if (y < 0.18) { c=mix(INK,brand,0.24); }
		if (abs(local.x) < 0.014 && y > 0.5) { c=INK; }
	}
	if (part == 11) {
		// Screen-printed jersey. The bottom 27% of the mask is the name.
		float x = abs(local.x);
		float h = local.y;
		float stripe = h + x*(0.38 + 0.13*livery);
		float side = smoothstep(0.119, 0.171, x);
		c = mix(brand, INK, 0.75*side);
		if (h < 0.135) {
			c=INK;
			if (stripe > 0.11 && stripe < 0.148) { c=accent; }
			if (stripe > 0.09 && stripe < 0.105) { c=BONE; }
		}
		if (h>0.443 || h<0.056) { c=INK; }
		if (local.z>0.0) {
			float pad = x / (0.149+0.093*(h-0.19));
			if (h > 0.117+0.093*x && pad<1.0 && h<0.457) {
				c=INK;
				if (pad > 0.944 || h<0.126+0.093*x) { c=accent; }
				bool name_lane = h > 0.376;
				vec2 q = name_lane ? vec2(local.x/0.250+0.5,(0.445-h)/0.066)
				                   : vec2(local.x/0.279+0.5,(0.376-h)/0.234);
				vec2 rect = vec2(q.x,(name_lane ? 0.746 : 0.0)+q.y*(name_lane ? 0.24 : 0.725));
				// Compute gradients before the discontinuity between name and number.
				vec2 per_m = name_lane ? vec2(4.0,0.24/0.066) : vec2(1.0/0.279,0.725/0.234);
				vec2 cloth = vec2(local.x,-local.y);
				float mask = textureGrad(print_mask,rect,dFdx(cloth)*per_m,dFdy(cloth)*per_m).a;
				if (max(abs(q.x-0.5),abs(q.y-0.5))<0.5) { c=mix(c,vec3(0.97),mask); }
			}
		} else {
			float chevron=abs(h-0.303-x*0.57);
			if (chevron < 0.034) { c=INK; }
			if (chevron < 0.015) { c=BONE; }
			if (ceremony) {
				float border = max(x/(0.126+0.062*h), abs(h-0.248)/0.120);
				if (border < 1.00) { c=INK; }
				if (border < 0.975) { c=accent; }
				if (border < 0.920) { c=INK; }
				vec2 race = vec2(0.5-local.x/0.239, (0.343-h)/0.188);
				float glyph = texture(print_mask,race*vec2(1.0,0.728)).a;
				if (max(abs(race.x-0.5),abs(race.y-0.5))<0.5) { c=mix(c,BONE,glyph); }
			}
		}
	}
	if (part==12 || part==13 || part==14) {
		float shift = 0.095*sin(a+livery*1.33);
		float q = y+shift;
		c = mix(INK,brand,part==14?0.055:0.95);
		if (q<0.19 || q>0.87) { c=INK; }
		if (q>0.24 && q<0.30) { c=BONE; }
		if (q>0.69 && q<0.76) { c=accent; }
		if (part==13 && q>0.32 && q<0.64) { c=mix(INK,brand,0.12); }
		if (part==14 && abs(sin(a))>0.68 && q>0.23 && y<0.91) {
			c=mix(brand,INK,0.25);
			if (abs(sin(a))>0.955) { c=brand; }
			if (abs(sin(a))<0.733) { c=STEEL; }
			if (q>0.61 && q<0.65) { c=INK; }
			if (q>0.66 && q<0.69) { c=BONE; }
		}
		if (part==14) { c *= mix(0.53,0.92,smoothstep(0.0,0.40,y)); }
	}
	if (part==15) {
		c = mix(INK, BONE, step(0.45,abs(sin(a))));
		if (y<0.23 || y>0.87) { c=INK; }
		if (y>0.81 && y<0.86) { c=brand; }
	}
	if (part==16) {
		c = mix(INK, BONE, step(0.19, y));
		if (y>0.91) { c=brand; }
	}
	if (part==17) {
		float v = abs(sin(a));
		c = BONE;
		if (v<0.5) { c = INK; }
		if (v<0.35 && y<0.77) { c = STEEL; }
		if (abs(y-0.78-0.21*v)<0.051) { c = brand; }
		if (v<0.19 && y>0.36 && y<0.72 && fract(y*13.0)<0.27) { c=INK; }
	}
	if (part==18) {
		float k = local.y - abs(local.x)*0.31;
		c = mix(INK,brand,0.26);
		if (k>0.023 || k< -0.057) { c = INK; }
		if (abs(k)<0.007 || abs(k+0.037)<0.007) { c = brand; }
	}
	if (part==19) {
		c = BONE;
		if (local.z < -0.154 || local.y < -0.040 || local.z>0.044) { c = STEEL; }
		if (abs(local.z+local.y*0.43+0.102)<0.013) { c=INK; }
	}
	if (part==15 || part==17 || part==19) {
		// Dirt caught on lower panels. Keep flecks stable in object space.
		float grit = sin(133.0*local.x+77.0*local.z)*sin(217.0*local.y+23.0*cos(a*3.0));
		float dirt = smoothstep(0.42,0.93,grit)*clamp(1.0-2.4*local.y, 0.0, 1.0);
		c = mix(c*0.75,vec3(0.078,0.043,0.023),dirt*0.57);
	}
	if (ROUGHNESS > 0.53) {
		float weave = sin(a*91.0)*sin(y*243.0);
		c *= 0.964+0.036*weave*clamp(1.0-fwidth(y)*70.0,0.0,1.0);
	}
	ALBEDO=c;
}
