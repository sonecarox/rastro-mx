shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, alpha_to_coverage;

// The upper half of the atlas contains boughs and deadwood. The lower half
// contains fir silhouettes, grass, bracken and broad-leaved shrubs.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float breeze = 0.0;
uniform float seconds = 0.0;

varying vec3 crown_normal;

void vertex() {
	vec2 anchor = MODEL_MATRIX[3].xz;
	float phase = dot(anchor, vec2(0.172, 0.286)) + seconds * 1.05;
	float weight = clamp(VERTEX.y * (breeze < 0.04 ? 1.0 : 0.055), 0.0, 1.0);
	vec2 sway = vec2(sin(phase) + 0.24 * sin(2.73 * phase), 0.47 * cos(phase));
	VERTEX.xz += breeze * weight * sway;
	// The virtual volume has the same shading on either face of a frond.
	crown_normal = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec4 texel = texture(atlas, UV);
	vec3 panel = cross(dFdx(VERTEX), dFdy(VERTEX));
	float facing = abs(dot(panel, VIEW)) * inversesqrt(max(1e-24, dot(panel, panel)));
	ALPHA = texel.a * smoothstep(0.020, 0.128, facing);
	ALPHA_SCISSOR_THRESHOLD = mix(0.285, 0.225, smoothstep(25.0, 84.0, length(VERTEX)));
	ALPHA_ANTIALIASING_EDGE = 0.17;
	ALPHA_TEXTURE_COORDINATE = UV * 2048.0;
	NORMAL = normalize(crown_normal);
	// Both vertex and instance data reserve half their range for sunlit tips.
	ALBEDO = texel.rgb * COLOR.rgb * 4.0;
	ROUGHNESS = 0.84;
}
