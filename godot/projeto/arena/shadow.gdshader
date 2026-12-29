shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 edge = smoothstep(vec2(.56),vec2(.99),abs(2.*UV-1.));
	ALBEDO = vec3(.003,.004,.009);
	ALPHA = .60*(1.-edge.x)*(1.-edge.y);
}
