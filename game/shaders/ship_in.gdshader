shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Rooms aboard a ship: their own even, warm light by day and by night. Everything in the ship's own space, so nothing
// crawls while she sails. Floors get a fine weave.
varying vec3 ln;
varying vec3 lp;

void vertex() {
	ln = NORMAL;
	lp = VERTEX;
}

void fragment() {
	float k = 0.76 + 0.2 * ln.y + 0.1 * abs(ln.x);
	vec3 c = pow(COLOR.rgb, vec3(1.06)) * vec3(1.03, 1.0, 0.95);
	if (ln.y > 0.95) {
		float d = length((VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX);
		vec2 q = abs(fract(lp.xz * vec2(1.0, 1.0) / 0.9) - 0.5);
		float near = 1.0 - smoothstep(6.0, 18.0, d);
		c *= 1.0 - 0.1 * near * smoothstep(0.47, 0.49, max(q.x, q.y));
	}
	ALBEDO = c * k;
}
