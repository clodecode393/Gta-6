// Terrain splat by vertex colour weights (r=grass, g=sand, b=rock, a=dirt) with slope-based rock.
shader_type spatial;
render_mode diffuse_lambert;
global uniform float wetness;
global uniform float snow_amount;
uniform float own_snow = 0.0;      // the snowy mountain: white all the year
global uniform float leaf_season;
// snow on everything that is not too steep, and not under water
vec3 season(vec3 c, float grass, float y, float up) {
	c = mix(c, c * vec3(1.35, 0.98, 0.55), max(leaf_season, 0.0) * 0.6 * grass);
	return mix(c, vec3(0.87, 0.9, 0.95), max(snow_amount, own_snow) * smoothstep(0.55, 0.8, up) * smoothstep(0.1, 0.8, y));
}
global uniform float gfx_quality;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
// every island has earth of its own colour
uniform vec3 tint_grass = vec3(1.0);
uniform vec3 tint_sand = vec3(1.0);
uniform vec3 tint_rock = vec3(1.0);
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
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// from high up the bed of the shallow sea came through the water: far away the two are too close for the depth buffer
	if (wpos.y < 0.0 && CAMERA_POSITION_WORLD.y > 130.0) {
		VERTEX.y -= min(-wpos.y, 1.0) * distance(wpos.xz, CAMERA_POSITION_WORLD.xz) * 0.0035;
	}
}
void fragment() {
	vec2 p = wpos.xz;
	if (hole_count > 0 && in_hole(p)) {
		discard;
	}
	vec4 w = COLOR;
	if (gfx_quality < 0.5) {
		float slope0 = 1.0 - wn.y;
		float rock = clamp(w.b + smoothstep(0.25, 0.45, slope0) * 2.0, 0.0, 1.0);
		vec3 c0;
		float sd = rock < 0.5 ? smoothstep(0.3, 0.7, w.g) : 0.0;
		if (sd > 0.01) {
			c0 = texture(sand_tex, p * 0.07).rgb * tint_sand;
		}
		if (sd < 0.99) {
			vec3 g0 = texture(grass_tex, p * 0.09).rgb * tint_grass * mix(vec3(1.0), vec3(1.25, 1.0, 0.7), clamp(w.a, 0.0, 1.0));
			g0 = rock > 0.02 ? mix(g0, texture(rock_tex, vec2(p.x + wpos.y, p.y - wpos.y) * 0.05).rgb * tint_rock, rock) : g0;
			c0 = sd > 0.01 ? mix(g0, c0, sd) : g0;
		}
		c0 *= mix(0.55, 1.0, smoothstep(-3.0, 0.2, wpos.y));
		ALBEDO = season(c0 * (1.0 - wetness * 0.25), clamp(w.r, 0.0, 1.0), wpos.y, wn.y);
		ROUGHNESS = mix(0.95, 0.55, wetness);
	} else {
	float slope = 1.0 - wn.y;
	w.b += smoothstep(0.25, 0.45, slope) * 2.0;
	vec4 nz = texture(noise_tex, p * 0.003);
	w.a += smoothstep(0.62, 0.75, nz.g) * w.r * 0.8;
	w = max(w, vec4(0.0));
	w /= (w.r + w.g + w.b + w.a + 0.0001);
	vec3 g = texture(grass_tex, p * 0.09).rgb * (0.75 + 0.35 * nz.r);
	g = mix(g, vec3(dot(g, vec3(0.33))), 0.18);
	g = mix(g, g * vec3(1.15, 1.05, 0.6), smoothstep(0.4, 0.8, nz.b));
	g *= tint_grass;
	vec3 s = texture(sand_tex, p * 0.07).rgb * tint_sand;
	vec3 r = texture(rock_tex, vec2(p.x + wpos.y, p.y - wpos.y) * 0.05).rgb * tint_rock;
	vec3 d = texture(dirt_tex, p * 0.08).rgb;
	vec3 col = g * w.r + s * w.g + r * w.b + d * w.a;
	// far-distance colour variation to break tiling
	col *= 0.85 + 0.3 * texture(noise_tex, p * 0.0007).g;
	// underwater darkening
	col *= mix(0.55, 1.0, smoothstep(-3.0, 0.2, wpos.y));
	float wet = wetness * (1.0 - w.b * 0.5);
	ALBEDO = season(col * (1.0 - wet * 0.25), w.r, wpos.y, wn.y);
	ROUGHNESS = mix(0.95, 0.55, wet);
}
}
