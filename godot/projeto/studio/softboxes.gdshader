shader_type sky;

float panel(float x, float radius) {
	return clamp((radius - abs(x)) / 0.03,0.,1.);
}

void sky() {
	vec3 d = EYEDIR;
	float tint = d.y < 0. ? 0.11 - 0.22 * d.y : 0.055 + 0.15 * d.y;
	float roof = panel(d.x, .57)*panel(d.z,.31)*step(0.,d.y)*4.1;
	float left = panel(d.y-.48,.35)*panel(d.z-.29,.35)*step(d.x,0.)*4.8;
	float right = panel(d.y-.33,.43)*panel(d.z+.42,.17)*step(0.,d.x)*6.;
	float back = panel(d.x,.61)*panel(d.y-.46,.135)*step(0.,d.z)*5.5;
	float front = panel(d.x-.14,.36)*panel(d.y-.14,.27)*step(d.z,0.)*1.65;
	COLOR = vec3(tint + roof + front) + vec3(1.,.977,.948)*left + vec3(.92,.96,1.)*right + vec3(.97,1.,1.04)*back;
}