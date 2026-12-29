shader_type spatial;
render_mode unshaded, cull_disabled;

void fragment() {
	vec3 line = smoothstep(vec3(0.0),max(vec3(0.001),fwidth(COLOR.rgb))*0.84,COLOR.rgb);
	float border = min(line.x, min(line.y,line.z));
	vec3 n = normalize(NORMAL);
	float light = .35+.42*abs(n.z)+.23*n.y;
	vec3 paper = mix(vec3(.26,.27,.27),vec3(.95,.92,.83),light);
	ALBEDO = mix(vec3(.009,.016,.019),paper,clamp(border,0.,1.));
}