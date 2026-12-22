// Procedural facades: windows, storefronts, bricks, siding, curtain walls; lit windows at night.
// UV = facade metres (u along wall, v height above base); UV2 = (seed, style); COLOR = tint.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

global uniform float night_factor;
global uniform float wetness;
global uniform float snow_amount;
global uniform float gfx_quality;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D concrete_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float lowend = 0.0;

varying vec3 wnormal;
varying vec3 wpos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	wnormal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// share of the pixel covered by stripes of width w (period 1) starting at whole numbers: thin joints fade into
// their average with the distance instead of turning into moire
float stripes(float x, float w, float fw) {
	fw = max(fw, 0.0005);
	float a = x - fw * 0.5;
	float b = x + fw * 0.5;
	return clamp(((floor(b) - floor(a)) * w + min(fract(b), w) - min(fract(a), w)) / fw, 0.0, 1.0);
}

// returns window mask (aa-filtered) for a grid cell layout
float win_mask(vec2 uv, vec2 cell, vec2 lo, vec2 hi, out vec2 id) {
	vec2 c = uv / cell;
	id = floor(c);
	vec2 f = fract(c);
	vec2 fw = fwidth(c) * 1.2;
	vec2 a = smoothstep(lo - fw, lo + fw, f) * (1.0 - smoothstep(hi - fw, hi + fw, f));
	float m = a.x * a.y;
	// fade to average coverage when cells get tiny on screen (prevents moire)
	float avg = (hi.x - lo.x) * (hi.y - lo.y);
	float far = smoothstep(0.25, 0.6, max(fw.x, fw.y));
	return mix(m, avg, far);
}

void fragment() {
	float seed = UV2.x;
	int style = int(UV2.y + 0.5);
	vec3 tint = COLOR.rgb;
	vec2 uv = UV;
	vec2 px = fwidth(uv);      // metres of the wall in one pixel
	bool roof = wnormal.y > 0.5;
	bool cheap = gfx_quality < 0.5;
	vec4 nz = cheap ? vec4(0.5) : texture(noise_tex, wpos.xz * 0.013 + wpos.y * 0.01);
	vec3 albedo = tint;
	float rough = 0.85;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	float lit_chance = mix(0.10, 0.32, night_factor);
	if (roof) {
		vec3 roofc = (style == 3 || style == 7) ? vec3(0.55, 0.22, 0.16) : vec3(0.42, 0.42, 0.42);
		if (style == 3 || style == 7) {
			// clay tiles
			vec2 t = wpos.xz * vec2(3.0, 2.0);
			vec2 ft = fwidth(wpos.xz) * vec2(3.0, 2.0);
			float row = stripes(t.y + 0.15, 0.15, ft.y) + stripes(t.x + floor(t.y) * 0.5 + 0.1, 0.1, ft.x);
			roofc *= 0.85 + 0.15 * nz.b - row * 0.2;
		} else {
			roofc *= 0.8 + 0.3 * nz.g + 0.1 * nz.b;
		}
		ALBEDO = mix(roofc * (1.0 - wetness * 0.3), vec3(0.87, 0.9, 0.95), min(snow_amount * 1.2, 1.0) * 0.95);
		ROUGHNESS = mix(0.9, 0.25, wetness);
		METALLIC = 0.0;
	} else {
		vec2 id;
		float m = 0.0;
		vec3 wall = tint * (0.85 + 0.2 * nz.g);
		vec3 glass = mix(vec3(0.08, 0.11, 0.14), tint * 0.35, 0.5);
		float frame = 0.0;
		if (style == 0) { // glass curtain wall
			float spacing = 1.5 + floor(seed * 3.0) * 0.25;
			m = win_mask(uv, vec2(spacing, 3.6), vec2(0.04, 0.10), vec2(0.96, 0.97), id);
			wall = tint * 0.55;
			glass = mix(vec3(0.10, 0.16, 0.22), tint * 0.6, 0.45) * (0.85 + 0.3 * hash12(id + seed * 13.0));
		} else if (style == 1) { // office ribbon windows + columns
			m = win_mask(uv, vec2(3.0, 3.6), vec2(0.08, 0.32), vec2(0.92, 0.92), id);
		} else if (style == 2 || style == 9) { // apartments / brick
			m = win_mask(uv, vec2(3.2, 3.3), vec2(0.28, 0.30), vec2(0.72, 0.82), id);
			if (style == 9) {
				vec2 b = uv * vec2(4.0, 13.0);
				b.x += step(1.0, mod(floor(b.y), 2.0)) * 0.5;
				vec2 fb = px * vec2(4.0, 13.0);
				float jx = stripes(b.x, 0.06, fb.x);
				float jy = stripes(b.y, 0.1, fb.y);
				float mortar = jx + jy - jx * jy;
				float one = mix(hash12(floor(b)), 0.5, smoothstep(0.4, 1.2, max(fb.x, fb.y)));
				wall = mix(tint * (0.8 + 0.3 * one), vec3(0.7, 0.68, 0.62), mortar * 0.8);
			}
			if (!cheap) { vec2 idf; frame = (1.0 - m) * win_mask(uv, vec2(3.2, 3.3), vec2(0.25, 0.27), vec2(0.75, 0.85), idf); }
		} else if (style == 3) { // house siding
			float sid = stripes(uv.y * 4.0 + 0.12, 0.12, px.y * 4.0);
			wall = tint * (0.95 - sid * 0.12);
			m = win_mask(uv, vec2(4.2, 3.2), vec2(0.35, 0.28), vec2(0.65, 0.75), id);
			if (!cheap) { vec2 idf2; frame = (1.0 - m) * win_mask(uv, vec2(4.2, 3.2), vec2(0.32, 0.25), vec2(0.68, 0.78), idf2); }
		} else if (style == 4) { // shop: storefront ground floor
			if (uv.y < 4.2) {
				m = win_mask(uv, vec2(5.0, 4.2), vec2(0.06, 0.04), vec2(0.94, 0.85), id);
				id += vec2(seed * 7.0, -50.0);
			} else {
				m = win_mask(uv - vec2(0.0, 4.2), vec2(3.0, 3.3), vec2(0.25, 0.3), vec2(0.75, 0.8), id);
			}
		} else if (style == 5) { // warehouse corrugated
			float rib = 0.5 + 0.5 * sin(uv.x * 12.566) * (1.0 - smoothstep(0.2, 0.5, px.x * 2.0));
			wall = tint * (0.8 + 0.2 * rib);
			m = 0.0;
			if (uv.y > 0.0 && uv.y < 5.0) {
				m = win_mask(uv, vec2(18.0, 6.0), vec2(0.35, 0.0), vec2(0.65, 0.8), id) * 0.0;
			}
			rough = 0.6;
			metal = 0.3;
		} else { // plain
			m = 0.0;
		}
		// floor slab lines
		float slab = (style <= 2) ? stripes(uv.y / 3.6 + 0.06, 0.06, px.y / 3.6) * 0.15 : 0.0;
		wall *= 1.0 - slab;
		wall = mix(wall, vec3(0.9), frame * 0.8);
		float lit = step(1.0 - lit_chance, hash12(id + vec2(seed * 31.0, seed * 17.0)));
		vec3 lightc = cheap ? vec3(1.0, 0.82, 0.55) : mix(vec3(1.0, 0.78, 0.45), vec3(0.75, 0.85, 1.0), step(0.7, hash12(id * 1.7 + seed)));
		if (style == 4 && uv.y < 4.2) { lit = max(lit, night_factor > 0.3 ? 1.0 : 0.0); lightc = vec3(1.0, 0.9, 0.7); }
		albedo = mix(wall, glass, m);
		rough = mix(rough, 0.08, m);
		metal = mix(metal, 0.65, m * step(0.5, 1.0 - lowend));
		float farfade = clamp(1.0 - length(px) * 0.6, 0.35, 1.0);
		emit = lightc * lit * m * night_factor * 1.0 * farfade;
		// ambient occlusion where the wall meets the ground + slightly brighter upper floors (sky light)
		albedo *= mix(0.58, 1.0, smoothstep(0.0, 2.8, uv.y)) * (0.95 + 0.07 * smoothstep(3.0, 45.0, uv.y));
		albedo *= 1.0 - wetness * 0.25;
		ALBEDO = albedo;
		ROUGHNESS = rough;
		METALLIC = metal;
		EMISSION = emit;
	}
}
