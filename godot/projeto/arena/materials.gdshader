shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
varying vec3 wp;
varying flat vec4 properties;
varying vec2 dims;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	properties = INSTANCE_CUSTOM;
	dims = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
}

void fragment() {
	float kind = properties.x;
	float watt = properties.y;
	float seed = properties.z;
	vec2 uv = wp.xz + vec2(.29, .81)*wp.y;
	vec3 g = texture(grain, uv*.19).rgb;
	float dirt = clamp(.7+dot(g,vec3(.52,.76,.55)), .58, 1.32);
	float dust = (1.-smoothstep(.01, .62, wp.y))*.22;
	vec3 paint = mix(COLOR.rgb,vec3(.22,.125,.06),dust);
	ROUGHNESS = .53;
	METALLIC = .18;
	SPECULAR = .37;
	if (kind > 4.5) {
		// LED e lâmpadas de sinalização.
		paint = COLOR.rgb;
		if (kind > 5.5) {
			watt *= .09+.91*smoothstep(.7,.99,sin(clock*3.76+seed*.6));
		}
	} else if (kind > 3.5) {
		// Chapa trapezoidal pintada. As nervuras somem em distância.
		float u = (UV.x * dims.x * 5.6);
		float wave = (1.-smoothstep(.18,.52,fwidth(u))) * sin(u*6.283185);
		paint *= (.89 + .14*wave) * dirt;
		ROUGHNESS = .51-.1*wave;
		METALLIC = .32;
	} else if (kind > 2.5) {
		// Camarotes com persianas, luminárias lineares e perspetiva no interior.
		vec2 room = UV - .17*VIEW.xy/max(.7,abs(dot(NORMAL,VIEW)));
		float blind = smoothstep(.34,.58,abs(fract(room.y*9.)-.5));
		float band = smoothstep(.03,.08,room.x)*(1.-smoothstep(.91,.98,room.x));
		float neon = 1.-smoothstep(.02,.047,abs(room.y-.21));
		paint *= (.46 + .38*band + .16*blind + neon*1.6*band)*(.68+.28*seed);
		ROUGHNESS = .23;
		METALLIC = .38;
	} else if (kind > 1.5) {
		paint *= dirt * mix(.82,1.09,seed);
		ROUGHNESS = .88;
		METALLIC = .0;
	} else if (kind > .5) {
		paint *= .8 + .2*dirt;
		ROUGHNESS = .39;
		METALLIC = .58;
	} else {
		paint *= .54 + .46*dirt;
	}
	ALBEDO = paint;
	EMISSION = paint*watt;
}
