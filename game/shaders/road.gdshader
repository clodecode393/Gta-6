// Asphalt with procedural lane markings. UV.x = metres across (0..width), UV.y = metres along.
// UV2.x = type (0 street,1 avenue,2 highway,3 country,4 junction,5 parking,6 runway,7 taxiway,8 race track,9 speed line), UV2.y = length/width info.
shader_type spatial;
render_mode diffuse_lambert;

global uniform float wetness;
global uniform float snow_amount;
global uniform float gfx_quality;
uniform sampler2D asphalt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float line(float x, float c, float w) {
	float fw = fwidth(x) * 1.5 + 0.001;
	return smoothstep(c - w * 0.5 - fw, c - w * 0.5 + fw, x) * (1.0 - smoothstep(c + w * 0.5 - fw, c + w * 0.5 + fw, x));
}
float dash(float v, float period, float duty) { return step(fract(v / period), duty); }

void fragment() {
	int type = int(UV2.x + 0.5);
	float u = UV.x;
	float v = UV.y;
	float width = COLOR.r * 40.0;
	float len = UV2.y;
	vec3 base = texture(asphalt_tex, wpos.xz * 0.12).rgb;
	bool cheap = gfx_quality < 0.5;
	vec4 nz = cheap ? vec4(0.5) : texture(noise_tex, wpos.xz * 0.004);
	base *= 0.85 + 0.3 * nz.r;
	float white = 0.0;
	float yellow = 0.0;
	float c = width * 0.5;
	if (type == 0) {
		yellow += line(u, c - 0.12, 0.1) + line(u, c + 0.12, 0.1);
		white += line(u, c - 3.6, 0.12) + line(u, c + 3.6, 0.12);
		// tyre tracks
		base *= 1.0 - 0.06 * (line(u, c - 1.75, 1.6) + line(u, c + 1.75, 1.6));
	} else if (type == 1) {
		yellow += line(u, c - 0.15, 0.12) + line(u, c + 0.15, 0.12);
		white += (line(u, c - 3.6, 0.12) + line(u, c + 3.6, 0.12)) * dash(v, 6.0, 0.5);
		white += line(u, c - 7.2, 0.15) + line(u, c + 7.2, 0.15);
	} else if (type == 2) {
		yellow += line(u, c - 0.6, 0.15) + line(u, c + 0.6, 0.15);
		white += (line(u, c - 4.0, 0.15) + line(u, c + 4.0, 0.15) + line(u, c - 7.5, 0.15) + line(u, c + 7.5, 0.15)) * dash(v, 9.0, 0.4);
		white += line(u, c - 11.0, 0.2) + line(u, c + 11.0, 0.2);
	} else if (type == 3) {
		yellow += line(u, c, 0.12) * dash(v, 8.0, 0.5);
		white += line(u, 0.4, 0.12) + line(u, width - 0.4, 0.12);
		base *= 0.95;
	} else if (type == 5) {
		white += line(fract(wpos.x / 3.0) * 3.0, 0.1, 0.12) * step(0.15, fract(wpos.z / 14.0)) * step(fract(wpos.z / 14.0), 0.42);
		white += line(fract(wpos.x / 3.0) * 3.0, 0.1, 0.12) * step(0.58, fract(wpos.z / 14.0)) * step(fract(wpos.z / 14.0), 0.85);
	} else if (type == 6) {
		white += line(u, c, 0.9) * dash(v, 50.0, 0.5);
		white += line(u, 1.5, 0.9) + line(u, width - 1.5, 0.9);
		white += step(v, 60.0) * step(fract(u / 3.0), 0.5) * step(5.0, v) * step(4.0, u) * step(u, width - 4.0);
		white += step(len - 60.0, v) * step(fract(u / 3.0), 0.5) * step(v, len - 5.0) * step(4.0, u) * step(u, width - 4.0);
		base *= 0.8;
	} else if (type == 7) {
		yellow += line(u, c, 0.3);
	} else if (type == 8) {
		// a race track: white edges, dark rubber where everybody drives (COLOR.g: across the road)
		white += line(u, 0.25, 0.22) + line(u, width - 0.25, 0.22);
		float d = abs(u - COLOR.g * width);
		base *= 0.92 - 0.3 * (1.0 - smoothstep(0.6, 2.6, d)) * (0.75 + 0.5 * nz.g);
	} else if (type == 9) {
		// the speed line: two lanes with a line between them, rubber in both
		white += line(u, 0.4, 0.25) + line(u, width - 0.4, 0.25) + line(u, c, 0.2) * dash(v, 12.0, 0.66);
		base *= 0.9 - 0.22 * (1.0 - smoothstep(0.5, 1.9, abs(abs(u - c) - c * 0.5)));
	}
	// zebra crossings at both ends of city streets
	if ((type == 0 || type == 1) && len > 20.0) {
		float zone = step(v, 4.5) * step(0.8, v) + step(len - 4.5, v) * step(v, len - 0.8);
		white += zone * step(0.5, fract(u / 1.2)) * step(0.8, u) * step(u, width - 0.8);
		float stop = line(v, 5.3, 0.4) * step(u, c) + line(v, len - 5.3, 0.4) * step(c, u);
		white += stop;
	}
	float paint = clamp(white + yellow, 0.0, 1.0);
	vec3 paintc = mix(vec3(0.92), vec3(0.95, 0.75, 0.15), clamp(yellow, 0.0, 1.0));
	if (!cheap) { paint *= 0.75 + 0.25 * texture(noise_tex, wpos.xz * 0.15).b; }
	vec3 col = mix(base, paintc, paint);
	// wet roads: darker, glossy, with puddles
	float puddle = cheap ? 0.0 : smoothstep(0.55, 0.7, nz.g + texture(noise_tex, wpos.xz * 0.02).r * 0.3) * wetness;
	col *= 1.0 - wetness * 0.35;
	float white2 = 0.0;
	if (snow_amount > 0.01) {
		// ploughed: snow stays along the kerbs, between the tracks and in patches; the wheels keep the lanes darker
		float edge = smoothstep(c * 0.55, c, abs(u - c));
		float lane = 0.5 + 0.5 * cos((u - c) * 3.4);
		white2 = clamp(snow_amount * (0.22 + 0.75 * edge + 0.3 * lane * (0.5 + nz.g)), 0.0, 0.92);
		if (type == 6) { white2 *= 0.3; }
		col = mix(col, vec3(0.84, 0.87, 0.92), white2);
	}
	ALBEDO = col;
	ROUGHNESS = mix(mix(mix(0.85, 0.35, wetness), 0.04, puddle), 0.7, white2);
	SPECULAR = 0.5;
	if (!cheap) {
		NORMAL_MAP = mix(texture(asphalt_n, wpos.xz * 0.12).rgb, vec3(0.5, 0.5, 1.0), puddle);
		NORMAL_MAP_DEPTH = 0.6;
	}
}
