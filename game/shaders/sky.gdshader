// Dynamic sky: gradient, sun & moon discs, stars, procedural cloud layer driven by weather.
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
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon_color, zenith_color, pow(clamp(h, 0.0, 1.0), 0.55));
	col = mix(col, ground_color, smoothstep(0.0, -0.08, h));
	vec3 sd = LIGHT0_DIRECTION;
	float sdot = dot(d, sd);
	// sun glow & disc
	if (LIGHT0_ENABLED) {
		float glow = pow(max(sdot, 0.0), 8.0) * 0.35 + pow(max(sdot, 0.0), 64.0) * 0.6;
		col += sun_color * glow * (1.0 - cloud_cover * 0.7) * LIGHT0_ENERGY * 0.5;
		if (!AT_CUBEMAP_PASS) {
			col += sun_color * smoothstep(sun_size, sun_size + 0.0002, sdot) * 6.0 * (1.0 - cloud_cover * 0.9);
		}
	}
	// moon
	float md = dot(d, normalize(moon_dir));
	col += vec3(0.85, 0.88, 1.0) * smoothstep(0.9993, 0.9995, md) * stars * 2.0 * (1.0 - cloud_cover);
	col += vec3(0.3, 0.35, 0.5) * pow(max(md, 0.0), 30.0) * stars * 0.3;
	// stars
	if (stars > 0.01 && h > 0.0 && !AT_CUBEMAP_PASS) {
		vec3 p = d * 300.0;
		vec3 cell = floor(p);
		float s = hash(cell);
		float star = step(0.9965, s) * smoothstep(0.6, 0.0, length(fract(p) - 0.5));
		col += vec3(star) * stars * (1.0 - cloud_cover) * 1.5;
	}
	// clouds on a virtual plane
	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.12) * 0.35 + vec2(cloud_offset, cloud_offset * 0.3);
		float n = texture(noise_tex, uv * 0.6).r * 0.6 + texture(noise_tex, uv * 1.7 + 0.3).g * 0.3 + texture(noise_tex, uv * 4.3).b * 0.1;
		float c = smoothstep(1.0 - cloud_cover - 0.1, 1.0 - cloud_cover + 0.35, n);
		c *= smoothstep(0.0, 0.12, h);
		vec3 cc = cloud_color * (1.0 - cloud_dark * 0.75);
		cc += sun_color * pow(max(sdot, 0.0), 6.0) * 0.4 * (1.0 - cloud_dark);
		col = mix(col, cc, c * 0.92);
	}
	COLOR = col;
}
