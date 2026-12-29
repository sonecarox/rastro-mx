shader_type sky;
render_mode disable_fog;

// Keep the overcast sky visible above the treetops. In the radiance cube
// the wet metal and the puddles see the reflected tree line as well.
uniform sampler2D cloud_dome : filter_linear_mipmap, repeat_enable;
uniform sampler2D canopy : filter_linear_mipmap, repeat_enable;
uniform vec3 horizon : source_color = vec3(0.6706, 0.749, 0.765);

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = texture(canopy, SKY_COORDS).rgb * vec3(0.305, 0.325, 0.33);
	} else {
		vec3 clouds = texture(cloud_dome, SKY_COORDS).rgb * vec3(0.86, 0.91, 0.96);
		COLOR = mix(horizon, clouds, smoothstep(-0.01, 0.41, EYEDIR.y));
	}
}
