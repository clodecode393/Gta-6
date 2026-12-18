// Fake light on the ground (additive, no real light): pools under street lamps and in front of car headlights.
// INSTANCE_CUSTOM.rgb = light colour * intensity, .a = shape (0 round pool, 1 headlight beam).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying vec4 cd;
void vertex() {
	cd = INSTANCE_CUSTOM;
}
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float a;
	if (cd.a > 0.5) {
		// UV.y = 0 at the car, 1 at the far end of the beam
		float t = UV.y;
		float w = 0.35 + 0.65 * t;                       // the beam widens with distance
		float lat = 1.0 - smoothstep(0.35 * w, w, abs(d.x));
		a = lat * smoothstep(0.0, 0.08, t) * pow(1.0 - t, 2.2);
	} else {
		float r = length(d);
		a = max(1.0 - r, 0.0);
		a *= a;
	}
	ALBEDO = cd.rgb * a;
	ALPHA = 1.0;
}
