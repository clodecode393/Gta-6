// Soft contact shadow under cars and people. One MultiMesh for all of them.
// INSTANCE_CUSTOM.r = darkness, .g = shape (0 round for people, 1 rounded rectangle for vehicles).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
varying vec2 params;
void vertex() {
	params = INSTANCE_CUSTOM.rg;
}
void fragment() {
	vec2 d = abs(UV * 2.0 - 1.0);
	vec2 d2 = d * d;
	float box = sqrt(sqrt(d2.x * d2.x + d2.y * d2.y));   // superellipse: flat in the middle, round corners
	float r = mix(length(d), box, params.y);
	float a = 1.0 - smoothstep(mix(0.15, 0.55, params.y), 1.0, r);
	ALBEDO = vec3(0.0);
	ALPHA = a * a * (3.0 - 2.0 * a) * params.x;
}
