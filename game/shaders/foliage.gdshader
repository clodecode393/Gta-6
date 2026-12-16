// Trees & bushes: vertex colour, wind sway by height, simple translucency.
shader_type spatial;
render_mode diffuse_lambert;
global uniform float wind_strength;
global uniform float water_time;
global uniform float wetness;
uniform sampler2D foliage_tex : source_color, filter_linear_mipmap, repeat_enable;
varying float leaf;
void vertex() {
	leaf = COLOR.a < 0.5 ? 1.0 : 0.0;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float t = water_time * 1.1 + o.x * 0.13 + o.z * 0.09;
	float amp = (0.3 + wind_strength * 1.2) * h * 0.012;
	VERTEX.x += sin(t) * amp + sin(t * 3.7 + VERTEX.y) * amp * 0.25 * leaf;
	VERTEX.z += cos(t * 0.7) * amp * 0.7;
}
void fragment() {
	vec3 c = COLOR.rgb;
	if (leaf > 0.5) {
		c *= 0.7 + 0.6 * texture(foliage_tex, UV * 2.0).g;
		BACKLIGHT = c * 0.4;
	}
	ALBEDO = c * (1.0 - wetness * 0.15);
	ROUGHNESS = 0.85;
}
