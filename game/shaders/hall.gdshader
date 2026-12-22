shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Large bright halls: their own even light by day and by night, so no lamp is needed. COLOR.a = 0: shines by itself.
// Floors get joints between the slabs and a soft gleam towards the far end.
uniform float light = 1.0;
varying vec3 ln;
varying vec3 wp;

void vertex() {
	ln = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float k = 0.76 + 0.22 * ln.y + 0.07 * abs(ln.x);
	vec3 c = pow(COLOR.rgb, vec3(1.2));
	if (ln.y > 0.95) {
		vec2 t = abs(fract(wp.xz / 1.2) - 0.5);
		float d = length(wp - CAMERA_POSITION_WORLD);
		float line = smoothstep(0.485, 0.497, max(t.x, t.y)) * (1.0 - smoothstep(12.0, 34.0, d));
		c *= 1.0 - 0.16 * line;
		float g = 1.0 - clamp(normalize(CAMERA_POSITION_WORLD - wp).y, 0.0, 1.0);
		c += vec3(0.16, 0.17, 0.18) * pow(g, 4.0);
	}
	ALBEDO = mix(c, c * k * light, step(0.5, COLOR.a));
}
