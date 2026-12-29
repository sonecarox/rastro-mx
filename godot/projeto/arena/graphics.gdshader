shader_type spatial;
render_mode cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float clock = 0.0;
varying flat vec4 data;
varying float sail;

void vertex() {
	data = INSTANCE_CUSTOM;
	sail = max(0., data.z);
	if (sail > 0.) {
		float phase = clock*3.8 + MODEL_MATRIX[3].x*.8 + UV.x*6. + UV.y*.62;
		VERTEX.z += (.37*sin(phase)+.16*cos(phase*1.65))*sail*UV.x;
		VERTEX.y += (.1*cos(phase)-.12)*UV.x;
	}
}

vec3 panel(float index, vec2 uv) {
	vec2 origin;
	vec2 span;
	if (index < 3.5) {
		origin = vec2(mod(index,2.),floor(index*.5)) * vec2(1024.,512.);
		span = vec2(1024.,512.);
	} else if (index < 15.5) {
		index -= 4.;
		origin = vec2(mod(index,2.),floor(index*.5)) * vec2(1024.,128.) + vec2(0.,1024.);
		span = vec2(1024.,128.);
	} else {
		origin = vec2((index-16.)*256.,1792.);
		span = vec2(256.);
	}
	return texture(atlas,(origin+vec2(4.)+uv*(span-8.))/2048.).rgb;
}

void fragment() {
	vec2 uv = UV;
	if (!FRONT_FACING) {
		uv.x = 1.-uv.x;
	}
	vec3 pm = panel(data.x,uv);
	if (data.w > .5) {
		float phase = clock*.18;
		float f = mod(floor(phase),4.);
		float step1 = mod(data.x+f,4.);
		float step2 = mod(step1+1.,4.);
		float wipe = smoothstep(.865,.935, fract(phase)-uv.x*.058);
		pm = mix(panel(step1,uv),panel(step2,uv),wipe);
		vec2 led = uv*vec2(312.,156.);
		float detail = 1.-smoothstep(.12,.5,fwidth(led.y));
		pm *= 1.0-detail*.13*(sin(led.x*6.283)+sin(led.y*6.283));
		pm *= .95+.05*cos(uv.y*17.+clock*1.74);
	}
	ALBEDO = pm*(data.w>.5?.18:.88);
	EMISSION = pm*data.y;
	ROUGHNESS = .66;
	SPECULAR = .24;
}
