shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
uniform vec3 paper : source_color = vec3(0.77647,0.76078,0.72941);
varying vec2 pos;
varying vec3 backdrop;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	// Penumbra de contato independente da rotação da câmera.
	vec2 axle = vec2(pos.x, abs(pos.y)-.74);
	float foot = exp(-axle.x*axle.x*124.-axle.y*axle.y*24.);
	float penumbra = exp(-pos.x*pos.x*7.9-pos.y*pos.y*1.76);
	float grad = exp(-dot(pos,pos)*.095);
	backdrop = paper * (1.+.105*grad) * (1.-.66*foot) * (1.-.26*penumbra);
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	EMISSION = backdrop * .55;
}

void light() {
	// A luz superior projeta a sombra. A luz frontal e o recorte só iluminam a moto.
	if (LIGHT_COLOR.r > 2.4) {
		DIFFUSE_LIGHT += backdrop * .45 * ATTENUATION;
	}
}