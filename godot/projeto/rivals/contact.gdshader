shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// Absolute height slopes on either side of the bike, bank, jump fade.
instance uniform vec4 terrain = vec4(0.0, 0.0, 0.0, 1.0);
varying vec2 place;
void vertex() {
	place = VERTEX.xz;
	VERTEX.y += VERTEX.z * ((VERTEX.z < 0.0) ? terrain.x : terrain.y) + VERTEX.x * terrain.z;
}
float ellipse(vec2 p) {
	float w = max(1.0 - dot(p,p), 0.0);
	return w * w;
}
void fragment() {
	vec2 tire = vec2(place.x, abs(place.y) - 0.746);
	float a = 0.46 * ellipse(place * vec2(1.53, 0.78))
			+ 0.32 * ellipse(tire * vec2(3.2, 2.12))
			+ 0.54 * ellipse(tire * vec2(8.6, 3.7));
	ALBEDO = vec3(0.012,0.007,0.004);
	ALPHA = min(a,0.83) * terrain.w;
}
