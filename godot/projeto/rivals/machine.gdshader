shader_type spatial;
render_mode cull_disabled;

// Original linear vertex paint, fabric and mud maps from the 450 control.
// UV2.x identifies the source material. UV2.y selects a number plate.
uniform vec4 paint : source_color;
uniform float livery;
uniform sampler2D print_mask : filter_linear_mipmap, repeat_disable;
uniform sampler2D tread : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D alloy : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grit : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tread_relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D alloy_relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grip_relief : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 local;
const vec2 FINISH[11] = {
	vec2(0.716,0.02), vec2(0.39,0.76), vec2(0.27,0.78), vec2(0.665,0.016),
	vec2(0.23,0.89), vec2(0.46,0.78), vec2(0.49,0.265), vec2(0.343,0.04),
	vec2(0.535,0.086), vec2(0.24,0.042), vec2(0.68,0.02)
};
void vertex() {
	local = VERTEX;
}
void fragment() {
	int kind = clamp(int(UV2.x + 0.5), 0, 10);
	int plate = int(UV2.y + 0.5);
	vec3 base = COLOR.rgb;
	ROUGHNESS = FINISH[kind].x;
	METALLIC = FINISH[kind].y;
	if ((kind == 9 || kind == 7 || kind == 8) && base.r > max(0.07, 3.2*base.g)) {
		base = paint.rgb * (base.r * 1.09);
		float slant = local.z + local.y * 0.75 + livery * 0.046;
		float lane = mod(slant, 0.205);
		if (kind == 9 && abs(local.x) > 0.105 && lane < 0.012) {
			base = mix(base, vec3(0.96, 0.94, 0.89), 0.85);
		}
	}
	vec3 detail = vec3(0.5,0.5,1.0);
	float depth = 0.0;
	if (kind == 0 || kind == 3) {
		if (kind == 0) { base *= texture(tread, UV).rgb; }
		detail = texture(tread_relief, UV).rgb;
		depth = kind == 0 ? 0.91 : 0.59;
	} else if (kind == 10) {
		detail = texture(grip_relief, UV).rgb;
		depth = 0.71;
	} else if (kind != 1 && kind != 8 && kind != 9) {
		if (kind == 5 || kind == 7) { base *= texture(alloy, UV).rgb; }
		if (kind == 6) { base *= texture(grit, UV).rgb; }
		if (kind != 7) {
			detail = texture(alloy_relief, UV).rgb;
			depth = kind == 4 ? 0.17 : 0.44;
		}
	}
	if (plate > 0) {
		vec2 q;
		if (plate == 1) {
			vec2 p = local.zy - vec2(0.493,0.788);
			q = vec2(-sign(local.x)*(p.x+0.215*p.y), -(p.y-0.215*p.x))/vec2(0.238,0.154);
		} else {
			q = vec2(-local.x, -local.y-0.021)/vec2(0.189,0.161);
		}
		vec2 coords = q + vec2(0.5);
		float ink = texture(print_mask, coords*vec2(1.0, 0.73)).a;
		if (max(abs(q.x),abs(q.y)) <= 0.5) { base = mix(base, vec3(0.006,0.008,0.012),ink); }
	}
	ALBEDO = base;
	NORMAL_MAP = detail;
	NORMAL_MAP_DEPTH = depth;
}
