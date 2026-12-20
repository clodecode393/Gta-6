// Trains and the railway: vertex colours. COLOR.a < 0.25 = window (dark glass by day, warm light at
// night), 0.25..0.75 = lamp (glows, brighter at night), otherwise plain paint.
shader_type spatial;
render_mode diffuse_lambert;
global uniform float lights_on;
global uniform float wetness;
varying float kind;
void vertex() {
	kind = COLOR.a < 0.25 ? 1.0 : (COLOR.a < 0.75 ? 2.0 : 0.0);
}
void fragment() {
	vec3 c = COLOR.rgb;
	if (kind > 1.5) {
		ALBEDO = c;
		EMISSION = c * (0.4 + 2.6 * lights_on);
		ROUGHNESS = 0.4;
	} else if (kind > 0.5) {
		ALBEDO = c;
		METALLIC = 0.5;
		ROUGHNESS = 0.08;
		EMISSION = vec3(1.0, 0.82, 0.55) * lights_on * 1.6;
	} else {
		ALBEDO = c * (1.0 - wetness * 0.2);
		ROUGHNESS = mix(0.55, 0.3, wetness);
	}
}
