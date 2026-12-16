// Character shader: vertex COLOR.r encodes body zone; clothing colours are per-instance uniforms.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
global uniform float wetness;
instance uniform vec4 skin_color : source_color = vec4(0.85, 0.65, 0.5, 1.0);
instance uniform vec4 hair_color : source_color = vec4(0.12, 0.08, 0.05, 1.0);
instance uniform vec4 shirt_color : source_color = vec4(0.2, 0.4, 0.7, 1.0);
instance uniform vec4 pants_color : source_color = vec4(0.15, 0.17, 0.25, 1.0);
instance uniform vec4 shoe_color : source_color = vec4(0.1, 0.1, 0.1, 1.0);
instance uniform vec4 hat_color : source_color = vec4(0.6, 0.1, 0.1, 1.0);
instance uniform float sleeves = 1.0;   // 0 tank, 1 short, 2 long
instance uniform float legs = 1.0;      // 0 shorts, 1 trousers
instance uniform float flash = 0.0;     // damage flash
varying flat float zone;
varying vec3 lpos;
void vertex() {
	zone = floor(COLOR.r * 20.0 + 0.5);
	lpos = VERTEX;
}
void fragment() {
	vec3 c = skin_color.rgb;
	float rough = 0.6;
	int z = int(zone + 0.5);
	if (z == 1) { c = hair_color.rgb; rough = 0.5; }
	else if (z == 2) { c = shirt_color.rgb; rough = 0.85; }
	else if (z == 3) { c = sleeves >= 0.5 ? shirt_color.rgb : skin_color.rgb; rough = sleeves >= 0.5 ? 0.85 : 0.6; }
	else if (z == 4) { c = sleeves >= 1.5 ? shirt_color.rgb : skin_color.rgb; rough = sleeves >= 1.5 ? 0.85 : 0.6; }
	else if (z == 5 || z == 6) { c = pants_color.rgb; rough = 0.9; }
	else if (z == 7) { c = legs >= 0.5 ? pants_color.rgb : skin_color.rgb; }
	else if (z == 8) { c = shoe_color.rgb; rough = 0.4; }
	else if (z == 9) { c = vec3(0.05, 0.04, 0.04); rough = 0.2; }
	else if (z == 10) { c = hat_color.rgb; }
	else if (z == 11) { c = vec3(0.95, 0.95, 0.95); rough = 0.3; }
	else if (z == 12) { c = skin_color.rgb * vec3(0.75, 0.45, 0.45); }
	// subtle fabric variation
	if (z >= 2 && z <= 7) { c *= 0.94 + 0.06 * smoothstep(0.3, 1.4, lpos.y); }
	ALBEDO = mix(c, vec3(1.0, 0.2, 0.2), flash) * (1.0 - wetness * 0.1);
	ROUGHNESS = rough;
	if (z == 0 || z == 12) { BACKLIGHT = c * 0.25; }
}
