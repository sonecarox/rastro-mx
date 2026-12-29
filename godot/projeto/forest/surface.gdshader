shader_type spatial;
render_mode cull_disabled;

uniform sampler2D surface_map : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float wet_roughness : hint_range(0.2, 1.0) = 0.58;
uniform float bump = 0.0;

void fragment() {
	vec3 texel = texture(surface_map, UV).rgb;
	ALBEDO = texel * tint * COLOR.rgb * 4.0;
	ROUGHNESS = wet_roughness;
	// Height derivatives in the tangent plane. Bark and moss share one map
	// each, the dead leaves use only their own varying vertex pigments.
	if (bump > 0.0) {
		float h = dot(texel, vec3(0.3, 0.6, 0.1));
		vec3 u = dFdx(VERTEX);
		vec3 v = dFdy(VERTEX);
		vec3 t = cross(v, NORMAL);
		vec3 b = cross(NORMAL, u);
		float det = dot(u,t);
		vec3 grad = sign(det) * (dFdx(h) * t + dFdy(h) * b);
		NORMAL = normalize(max(abs(det), 0.00000001) * NORMAL - grad * bump);
	}
}
