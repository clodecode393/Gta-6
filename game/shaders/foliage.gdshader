// Trees & bushes: vertex colour, wind sway by height, simple translucency.
shader_type spatial;
render_mode diffuse_lambert;
global uniform float wind_strength;
global uniform float water_time;
global uniform float wetness;
global uniform float snow_amount;
global uniform float leaf_season;   // 0 summer, up to 1 autumn and winter, below 0 spring
uniform sampler2D foliage_tex : source_color, filter_linear_mipmap, repeat_enable;
varying float leaf;
varying float sheds;     // 1: loses its leaves (evergreens are marked with alpha 0.25)
varying float tone;      // every tree turns its own colour
varying float up;
void vertex() {
	leaf = COLOR.a < 0.5 ? 1.0 : 0.0;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	sheds = COLOR.a < 0.1 ? 1.0 : 0.0;
	tone = fract(sin(dot(floor(o.xz), vec2(12.9898, 78.233))) * 43758.5453);
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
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
		if (leaf_season > 0.0 && sheds > 0.5) {
			vec3 gold = mix(vec3(0.75, 0.5, 0.08), vec3(0.62, 0.16, 0.05), smoothstep(0.35, 0.9, tone));
			gold = mix(gold, vec3(0.3, 0.24, 0.17), snow_amount * 0.8);     // brown, bare twigs under the snow
			c = mix(c, gold * (0.55 + c.g * 1.6), leaf_season * (0.6 + 0.4 * tone));
		} else if (leaf_season < 0.0) {
			// spring: fresh green, and every fourth tree in blossom
			c = mix(c, sheds > 0.5 && tone > 0.75 ? vec3(0.95, 0.68, 0.78) * (0.6 + c.g) : c * vec3(1.35, 1.3, 0.8), -leaf_season);
		}
		c = mix(c, vec3(0.88, 0.91, 0.96), snow_amount * smoothstep(-0.1, 0.7, up) * 0.85);
		BACKLIGHT = c * 0.4;
	}
	ALBEDO = c * (1.0 - wetness * 0.15);
	ROUGHNESS = 0.85;
}
