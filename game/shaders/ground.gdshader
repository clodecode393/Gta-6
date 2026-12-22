// Sidewalks, plazas, lawns, sand, gravel, parking (UV = world xz, UV2.x = kind).
shader_type spatial;
render_mode diffuse_lambert;
global uniform float wetness;
global uniform float snow_amount;
global uniform float leaf_season;
global uniform float gfx_quality;
uniform sampler2D concrete_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
varying vec3 wn;
// openings in the ground over the metro stairwells near the camera: centre xz, direction xz (along the stairs)
uniform vec4 holes[4];
uniform int hole_count = 0;
bool in_hole(vec2 p) {
	for (int i = 0; i < hole_count; i++) {
		vec2 r = p - holes[i].xy;
		if (abs(dot(r, holes[i].zw)) < 3.0 && abs(r.y * holes[i].z - r.x * holes[i].w) < 1.2) {
			return true;
		}
	}
	return false;
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	if (hole_count > 0 && in_hole(wpos.xz)) {
		discard;
	}
	int kind = int(UV2.x + 0.5);
	vec2 p = wpos.xz;
	vec3 col;
	float rough = 0.9;
	vec4 nz = gfx_quality < 0.5 ? vec4(0.5) : texture(noise_tex, p * 0.01);
	if (wn.y < 0.5) {
		col = vec3(0.62, 0.61, 0.58) * texture(concrete_tex, wpos.xy * 0.2 + wpos.zy * 0.2).rgb * 1.5;
	} else if (kind == 0 || kind == 1) {
		float s = kind == 0 ? 1.25 : 2.5;
		vec2 f = fract(p / s);
		vec2 fw = fwidth(p / s);
		float joint = 1.0 - (smoothstep(0.0, fw.x * 2.0 + 0.02, f.x) * smoothstep(0.0, fw.y * 2.0 + 0.02, f.y));
		col = texture(concrete_tex, p * 0.25).rgb * (kind == 0 ? 1.0 : 1.08);
		col *= 1.0 - joint * 0.25;
		col *= 0.9 + 0.2 * nz.g;
	} else if (kind == 2) {
		col = texture(grass_tex, p * 0.18).rgb * (0.8 + 0.3 * nz.r);
		col = mix(col, vec3(dot(col, vec3(0.33))), 0.15);
		col = mix(col, col * vec3(1.1, 1.0, 0.7), nz.g * 0.5);
	} else if (kind == 3) {
		col = texture(sand_tex, p * 0.15).rgb;
	} else if (kind == 4) {
		col = texture(dirt_tex, p * 0.2).rgb * vec3(0.9, 0.92, 0.95) * 1.2;
	} else {
		col = texture(asphalt_tex, p * 0.12).rgb * 1.05;
	}
	if (kind == 2 && leaf_season > 0.0) {
		col = mix(col, col * vec3(1.35, 0.98, 0.55), leaf_season * 0.7);     // yellowing grass, fallen leaves
	}
	col *= 1.0 - wetness * (kind == 2 ? 0.15 : 0.3);
	float white = 0.0;
	if (snow_amount > 0.01 && wn.y > 0.5) {
		// lawns are covered first, pavements are trodden and swept
		float patches = kind == 2 || kind == 3 ? 1.0 : 0.35 + 0.55 * smoothstep(0.35, 0.65, nz.g) * step(0.5, gfx_quality) + (gfx_quality < 0.5 ? 0.3 : 0.0);
		white = clamp(snow_amount * 1.25, 0.0, 1.0) * patches;
		col = mix(col, vec3(0.86, 0.89, 0.94) * (0.94 + 0.12 * nz.r), white);
	}
	ALBEDO = col;
	ROUGHNESS = mix(mix(rough, kind == 2 ? 0.7 : 0.3, wetness), 0.75, white);
}
