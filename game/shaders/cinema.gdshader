shader_type spatial;
render_mode unshaded, cull_back;
// the film in the cinema: a drive along the coast at sunset, a town at night, a flight through the stars, one after the
// other with a short black in between. Everything is computed, there is no video file.

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

vec3 coast(vec2 u, float t) {
	vec3 c = mix(vec3(1.0, 0.55, 0.25), vec3(0.25, 0.2, 0.5), smoothstep(0.38, 1.0, u.y));
	float sun = length((u - vec2(0.62, 0.5)) * vec2(2.7, 1.0));
	c = mix(vec3(1.0, 0.9, 0.55), c, smoothstep(0.09, 0.11, sun));
	c += vec3(0.5, 0.25, 0.1) * exp(-sun * 5.0);
	float hill = 0.44 + 0.07 * sin(u.x * 7.0 + t * 0.25) + 0.04 * sin(u.x * 17.0 + t * 0.6);
	if (u.y < hill) c = vec3(0.16, 0.12, 0.26);
	if (u.y < 0.38) {
		float w = sin(u.x * 60.0 / (0.42 - u.y) * 0.04 + t * 2.0) * sin(u.y * 160.0 - t * 3.0);
		c = mix(vec3(0.55, 0.3, 0.32), vec3(1.0, 0.7, 0.4), smoothstep(0.5, 1.0, w));
	}
	if (u.y < 0.24) {
		c = vec3(0.13, 0.13, 0.16);
		if (abs(u.y - 0.12) < 0.012 && fract(u.x * 4.0 + t * 1.6) < 0.5) c = vec3(0.95, 0.85, 0.5);
	}
	float palm = fract(u.x * 1.3 + t * 0.42);
	if (abs(palm - 0.5) < 0.008 && u.y > 0.2 && u.y < 0.74) c = vec3(0.06, 0.05, 0.1);
	vec2 l = vec2((palm - 0.5) * 2.2, u.y - 0.76);
	if (length(l) < 0.13 && abs(sin(atan(l.y, l.x) * 4.0)) > 0.45 && l.y > -0.07) c = vec3(0.05, 0.08, 0.1);
	vec2 q = u - vec2(0.4 + 0.05 * sin(t * 0.5), 0.17 + 0.003 * sin(t * 23.0));
	if (abs(q.x) < 0.11 && q.y > -0.03 && q.y < 0.025 + 0.012 * cos(q.x * 14.0)) c = vec3(0.85, 0.1, 0.14);
	if (abs(q.x + 0.01) < 0.05 && q.y >= 0.02 && q.y < 0.065 - abs(q.x + 0.01) * 0.5) c = vec3(0.1, 0.12, 0.2);
	for (int i = 0; i < 2; i++) {
		float d = length((q - vec2(i == 0 ? -0.07 : 0.07, -0.03)) * vec2(1.0, 0.42));
		if (d < 0.012) c = vec3(0.03);
	}
	return c;
}

vec3 town(vec2 u, float t) {
	vec3 c = mix(vec3(0.12, 0.06, 0.2), vec3(0.02, 0.02, 0.07), u.y);
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float s = 9.0 - fi * 2.4;
		float x = u.x * s + t * (0.12 + 0.2 * fi);
		float id = floor(x);
		float h = 0.32 + 0.45 * hash(vec2(id, fi)) - fi * 0.08;
		vec2 g = vec2(fract(x), u.y);
		if (u.y < h && g.x > 0.06 && g.x < 0.94) {
			c = vec3(0.05, 0.045, 0.09) * (1.0 + fi * 0.4);
			vec2 w = vec2(g.x * 7.0, u.y * 42.0 / (1.0 + fi * 0.4));
			if (fract(w.x) > 0.35 && fract(w.y) > 0.45 && hash(floor(w) + id * 7.0 + fi) > 0.55)
				c = mix(vec3(1.0, 0.75, 0.35), vec3(0.4, 0.8, 1.0), step(0.8, hash(floor(w) + id)));
		}
	}
	if (u.y < 0.14) {
		c = vec3(0.05, 0.05, 0.08);
		float a = fract(u.x * 3.0 - t * 0.9);
		float b = fract(u.x * 2.4 + t * 0.7);
		c += vec3(1.0, 0.9, 0.7) * smoothstep(0.05, 0.0, abs(a - 0.5)) * smoothstep(0.02, 0.0, abs(u.y - 0.05));
		c += vec3(1.0, 0.1, 0.1) * smoothstep(0.05, 0.0, abs(b - 0.5)) * smoothstep(0.02, 0.0, abs(u.y - 0.095));
	}
	return c;
}

vec3 stars(vec2 u, float t) {
	vec3 c = vec3(0.01, 0.01, 0.04);
	vec2 p = (u - 0.5) * vec2(2.7, 1.0);
	float a = atan(p.y, p.x);
	float r = length(p);
	for (int i = 0; i < 4; i++) {
		float z = fract(hash(vec2(float(i), 3.0)) + t * 0.22);
		float sec = floor(a * 24.0 + float(i) * 5.0);
		float k = hash(vec2(sec, float(i)));
		float d = abs(r - z * (0.3 + k));
		c += vec3(0.8, 0.9, 1.0) * smoothstep(0.03 * z + 0.004, 0.0, d) * smoothstep(0.3, 0.0, abs(fract(a * 24.0 + float(i) * 5.0) - 0.5)) * z;
	}
	float pl = length(p - vec2(0.55 - t * 0.012, -0.1));
	if (pl < 0.3) {
		float s = clamp(dot(normalize(vec3(p - vec2(0.55 - t * 0.012, -0.1), sqrt(0.09 - pl * pl))), normalize(vec3(-0.7, 0.4, 0.5))), 0.0, 1.0);
		c = mix(vec3(0.85, 0.45, 0.25), vec3(0.95, 0.75, 0.5), 0.5 + 0.5 * sin(p.y * 46.0)) * (0.08 + s);
	}
	return c;
}

void fragment() {
	float t = TIME;
	float part = mod(t, 54.0);
	vec2 u = vec2(UV.x, 1.0 - UV.y);
	float lt = mod(part, 18.0);
	vec3 c = part < 18.0 ? coast(u, t) : (part < 36.0 ? town(u, t) : stars(u, lt));
	c *= smoothstep(0.0, 1.2, lt) * smoothstep(18.0, 16.8, lt);
	c *= step(0.045, u.y) * step(u.y, 0.955);
	ALBEDO = c * 1.15;
}
