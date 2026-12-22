// Ocean / river: gerstner-like waves, fresnel sky reflection, shoreline foam from the island heightmap.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
global uniform float water_time;
global uniform float wave_height;
global uniform float wetness;
global uniform float night_factor;
global uniform float gfx_quality;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float world_half = 3200.0;
uniform vec2 world_mid = vec2(0.0);      // the middle of the height map in use (San Mirado, or the island that is near)
uniform vec3 deep_color : source_color = vec3(0.02, 0.10, 0.16);
uniform vec3 shallow_color : source_color = vec3(0.05, 0.42, 0.45);
uniform float detail = 1.0;
varying vec3 wpos;
varying float foam_v;

vec3 wave(vec2 p, vec2 dir, float wl, float amp, float speed) {
	float k = 6.2831 / wl;
	float f = k * (dot(dir, p) - speed * water_time);
	return vec3(dir.x * cos(f) * amp * 0.5, sin(f) * amp, dir.y * cos(f) * amp * 0.5);
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = w.xz;
	vec2 huv = (p - world_mid + world_half) / (world_half * 2.0);
	float ground = texture(height_tex, huv).r;
	float depth = clamp(-ground, 0.0, 30.0);
	float damp = smoothstep(0.0, 6.0, depth) * 0.85 + 0.15;
	vec3 d = vec3(0.0);
	d += wave(p, normalize(vec2(1.0, 0.3)), 38.0, 0.55, 5.0);
	d += wave(p, normalize(vec2(0.6, 1.0)), 21.0, 0.30, 4.0);
	d += wave(p, normalize(vec2(-0.4, 0.9)), 11.0, 0.12, 3.0);
	d *= wave_height * damp;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * d);
	wpos = w + d;
	foam_v = d.y;
}
void fragment() {
	vec2 p = wpos.xz;
	vec2 huv = (p - world_mid + world_half) / (world_half * 2.0);
	float ground = texture(height_tex, huv).r;
#ifdef HIGH
	// from an aeroplane: at a distance of kilometres the depth buffer no longer tells the sea from a beach a few
	// metres above it, so the sea is cut out where there is land (see WorldBuilder)
	if (ground > 0.7) {
		discard;
	}
#endif
	float depth = max(wpos.y - ground, 0.0);
	// detail normals from scrolling noise
	bool cheap = gfx_quality < 0.5;
	if (!cheap) {
		vec2 n1 = texture(noise_tex, p * 0.02 + vec2(water_time * 0.01, water_time * 0.007)).rg - 0.5;
		vec2 n2 = texture(noise_tex, p * 0.05 - vec2(water_time * 0.013, -water_time * 0.009)).gb - 0.5;
		vec2 nn = (n1 + n2 * 0.6) * (0.35 + wave_height * 0.4) * detail;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nn.x, 0.0, nn.y, 0.0)).xyz);
	}
	float shallow = 1.0 - smoothstep(0.0, 6.0, depth);
	vec3 col = mix(deep_color, shallow_color, shallow * 0.8);
	float foam = (1.0 - smoothstep(0.0, 1.2, depth)) * (cheap ? 0.8 : (0.6 + 0.4 * texture(noise_tex, p * 0.08 + water_time * 0.02).b));
	if (!cheap) { foam += smoothstep(0.35, 0.7, foam_v / max(wave_height, 0.01)) * 0.25 * texture(noise_tex, p * 0.05).b; }
	col = mix(col, vec3(0.9, 0.95, 0.95), clamp(foam, 0.0, 1.0));
	col *= 1.0 - night_factor * 0.5;
	ALBEDO = col;
	ROUGHNESS = mix(0.04, 0.6, clamp(foam, 0.0, 1.0)) + wetness * 0.05;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
