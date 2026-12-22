// Vertex-coloured props. COLOR.a < 0.5 marks emissive parts (lamps glow at night).
// INSTANCE_CUSTOM.r drives traffic-light state when used in a MultiMesh (0 red, 0.5 yellow, 1 green).
shader_type spatial;
render_mode diffuse_lambert;
global uniform float lights_on;
global uniform float wetness;
global uniform float snow_amount;
global uniform float wind_strength;
global uniform float water_time;
uniform float sway = 0.0;
uniform float traffic = 0.0;
varying float emissive;
varying vec3 lamp_col;
varying float up;
void vertex() {
	emissive = COLOR.a < 0.5 ? 1.0 : 0.0;
	lamp_col = COLOR.rgb;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	if (traffic > 0.5 && COLOR.a < 0.5) {
		// lamp colours are encoded: r=1 red lamp, g=1 green lamp, both=yellow
		float state = INSTANCE_CUSTOM.r;
		vec3 want = state < 0.25 ? vec3(1.0, 0.0, 0.0) : (state < 0.75 ? vec3(1.0, 1.0, 0.0) : vec3(0.0, 1.0, 0.0));
		float on = (distance(round(COLOR.rgb), want) < 0.1) ? 1.0 : 0.0;
		emissive = on * 2.0;
		lamp_col = mix(COLOR.rgb * 0.15, COLOR.rgb, on);
	}
	if (sway > 0.0) {
		float h = max(VERTEX.y, 0.0);
		vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float t = water_time * 1.3 + o.x * 0.1 + o.z * 0.07;
		VERTEX.x += sin(t) * h * h * 0.004 * sway * (0.4 + wind_strength);
		VERTEX.z += cos(t * 0.8) * h * h * 0.003 * sway * (0.4 + wind_strength);
	}
}
void fragment() {
	vec3 c = COLOR.rgb;
	if (traffic > 0.5 && emissive > 0.0) {
		ALBEDO = lamp_col;
		EMISSION = lamp_col * 3.0;
	} else if (traffic > 0.5 && COLOR.a < 0.5) {
		ALBEDO = lamp_col;
	} else {
		ALBEDO = mix(c * (1.0 - wetness * 0.2), vec3(0.87, 0.9, 0.95), snow_amount * smoothstep(0.6, 0.9, up) * (1.0 - emissive) * 0.9);
		EMISSION = c * emissive * lights_on * 4.0;
	}
	ROUGHNESS = mix(0.75, 0.35, wetness);
}
