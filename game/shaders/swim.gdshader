shader_type spatial;
render_mode cull_disabled;
// a school of fish, sharks, jumping dolphins, jellyfish or butterflies: every one follows its own round, all of it is
// worked out here, so that hundreds of them cost the processor nothing.
// INSTANCE_CUSTOM: phase, speed, distance from the middle, height; COLOR.rgb: colour, COLOR.a: size
uniform vec3 room = vec3(4.0, 1.5, 4.0);
uniform int mode = 0;       // 0 fish, 1 dolphins, 2 butterflies, 3 jellyfish
varying vec3 tint;

void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float dir = INSTANCE_CUSTOM.x > 0.5 ? 1.0 : -1.0;
	float r = mix(0.45, 0.95, INSTANCE_CUSTOM.z);
	float hy = INSTANCE_CUSTOM.w * 2.0 - 1.0;
	float sp = mix(0.22, 0.6, INSTANCE_CUSTOM.y);
	vec3 v = VERTEX * COLOR.a;
	float a;
	vec3 c;
	vec3 t;
	if (mode == 3) {
		a = TIME * sp * 0.3 * dir + ph;
		float puls = sin(TIME * 2.2 + ph);
		v.xz *= 1.0 + 0.16 * puls;
		c = vec3(cos(a) * room.x * r, hy * room.y * 0.7 + sin(TIME * 0.4 + ph) * room.y * 0.25, sin(a) * room.z * r);
		t = vec3(0.0, 0.0, 1.0);
	} else {
		a = TIME * sp * dir * (mode == 1 ? 1.5 : 1.0) + ph;
		float y = hy * room.y * 0.8 + sin(a * 2.0 + ph) * 0.15 * room.y;
		float dy = cos(a * 2.0 + ph) * 0.3 * room.y;
		if (mode == 1) {
			r = 0.8;
			float j = a * 3.0;
			y = -0.7 + max(sin(j), -0.25) * room.y;
			dy = sin(j) > -0.25 ? cos(j) * 3.0 * room.y : 0.0;
		}
		if (mode == 2) {
			y += sin(TIME * 3.0 * sp + ph) * 0.5;
			v.y += abs(v.x) * sin(TIME * 13.0 + ph * 3.0) * 1.3;
		} else {
			v.x += sin(TIME * 7.0 * (0.6 + sp) - v.z / max(COLOR.a, 0.01) * 4.0 + ph) * 0.09 * COLOR.a * smoothstep(0.2, -0.8, v.z / max(COLOR.a, 0.01));
		}
		c = vec3(cos(a) * room.x * r, y, sin(a) * room.z * r);
		t = normalize(vec3(-sin(a) * room.x * r * dir, dy, cos(a) * room.z * r * dir));
	}
	vec3 s = normalize(cross(vec3(0.0, 1.0, 0.0), t));
	vec3 u = cross(t, s);
	VERTEX = c + s * v.x + u * v.y + t * v.z;
	NORMAL = normalize(s * NORMAL.x + u * NORMAL.y + t * NORMAL.z);
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.5;
	EMISSION = tint * (mode == 3 ? 0.9 : 0.18);
}
