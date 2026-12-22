shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// The inside of an aeroplane: its own soft light, so it looks the same with every preset. COLOR.a = 0: shines by itself.
uniform vec3 light = vec3(1.0);
varying vec3 ln;

void vertex() {
	ln = NORMAL;
}

void fragment() {
	float k = 0.74 + 0.26 * ln.y * 0.9 + 0.08 * abs(ln.x);
	vec3 c = pow(COLOR.rgb, vec3(1.25));
	ALBEDO = mix(c, c * k * light, step(0.5, COLOR.a));
}
