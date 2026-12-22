// Dynamic sky: gradient, sun & moon discs, stars, procedural cloud layer driven by weather.
// Forward+/Mobile: the smooth part (gradient, glow, clouds) is computed once in the half-resolution pass and the
// full-resolution pass only adds the sharp details (sun/moon disc, stars). Compatibility has no half-res pass.
shader_type sky;
render_mode use_half_res_pass;

uniform vec3 zenith_color : source_color = vec3(0.18, 0.38, 0.75);
uniform vec3 horizon_color : source_color = vec3(0.65, 0.78, 0.92);
uniform vec3 ground_color : source_color = vec3(0.25, 0.27, 0.3);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 cloud_color : source_color = vec3(1.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float sun_size = 0.9995;
uniform float cloud_cover = 0.3;
uniform float cloud_dark = 0.0;
uniform float stars = 0.0;
uniform float cloud_offset = 0.0;
uniform float dip = 0.0;                 // how far below the level of the eye the visible sea ends (from high up in the air)
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }

float cloud_amount(vec3 d) {
	if (d.y <= 0.0) {
		return 0.0;
	}
	vec2 uv = d.xz / (d.y + 0.12) * 0.35 + vec2(cloud_offset, cloud_offset * 0.3);
	float n = texture(noise_tex, uv * 0.6).r * 0.6 + texture(noise_tex, uv * 1.7 + 0.3).g * 0.3 + texture(noise_tex, uv * 4.3).b * 0.1;
	return smoothstep(1.0 - cloud_cover - 0.1, 1.0 - cloud_cover + 0.35, n) * smoothstep(0.0, 0.12, d.y) * 0.92;
}

// gradient + sun glow + moon glow + clouds (all low-frequency)
vec3 smooth_sky(vec3 d, vec3 sd, bool sun_on, float sun_energy) {
	float h = d.y;
	vec3 col = mix(horizon_color, zenith_color, pow(clamp(h, 0.0, 1.0), 0.55));
	col = mix(col, ground_color, smoothstep(-dip, -dip - 0.08, h));
	float sdot = dot(d, sd);
	if (sun_on) {
		float glow = pow(max(sdot, 0.0), 8.0) * 0.35 + pow(max(sdot, 0.0), 64.0) * 0.6;
		col += sun_color * glow * (1.0 - cloud_cover * 0.7) * sun_energy * 0.5;
	}
	float md = dot(d, normalize(moon_dir));
	col += vec3(0.3, 0.35, 0.5) * pow(max(md, 0.0), 30.0) * stars * 0.3;
	float c = cloud_amount(d);
	if (c > 0.0) {
		vec3 cc = cloud_color * (1.0 - cloud_dark * 0.75);
		cc += sun_color * pow(max(sdot, 0.0), 6.0) * 0.4 * (1.0 - cloud_dark);
		col = mix(col, cc, c);
	}
	return col;
}

// sun disc, moon disc and stars (sharp: need full resolution); hidden behind clouds
vec3 sharp_sky(vec3 d, vec3 sd, bool sun_on) {
	vec3 add = vec3(0.0);
	float sdot = dot(d, sd);
	if (sun_on && sdot > sun_size) {
		add += sun_color * smoothstep(sun_size, sun_size + 0.0002, sdot) * 6.0 * (1.0 - cloud_cover * 0.9);
	}
	if (stars > 0.01) {
		float md = dot(d, normalize(moon_dir));
		add += vec3(0.85, 0.88, 1.0) * smoothstep(0.9993, 0.9995, md) * stars * 2.0 * (1.0 - cloud_cover);
		if (d.y > 0.0) {
			vec3 p = d * 300.0;
			float star = step(0.9965, hash(floor(p))) * smoothstep(0.6, 0.0, length(fract(p) - 0.5));
			add += vec3(star) * stars * (1.0 - cloud_cover) * 1.5;
		}
	}
	if (add.r + add.g + add.b > 0.0) {
		add *= 1.0 - cloud_amount(d);
	}
	return add;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 sd = LIGHT0_DIRECTION;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	COLOR = smooth_sky(d, sd, LIGHT0_ENABLED, LIGHT0_ENERGY) + (AT_CUBEMAP_PASS ? vec3(0.0) : sharp_sky(d, sd, LIGHT0_ENABLED));
#else
	if (AT_CUBEMAP_PASS || AT_HALF_RES_PASS) {
		COLOR = smooth_sky(d, sd, LIGHT0_ENABLED, LIGHT0_ENERGY);
	} else {
		COLOR = HALF_RES_COLOR.rgb + sharp_sky(d, sd, LIGHT0_ENABLED);
	}
#endif
}
