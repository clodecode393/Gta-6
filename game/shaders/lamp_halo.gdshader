// Glow halo around street lamp heads at night (additive camera-facing quad). One MultiMesh for all lamps.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
global uniform float lights_on;
uniform vec4 glow_color : source_color = vec4(1.0, 0.78, 0.5, 1.0);
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float core = pow(max(1.0 - r, 0.0), 6.0) * 2.5;
	float halo = pow(max(1.0 - r, 0.0), 2.2) * 0.55;
	ALBEDO = glow_color.rgb * (core + halo) * lights_on;
	ALPHA = 1.0;
}
