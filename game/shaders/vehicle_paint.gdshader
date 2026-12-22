// Car paint: primary/secondary colours (COLOR.g selects secondary), clearcoat-ish gloss, dirt & burn.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
global uniform float wetness;
global uniform float gfx_quality;
// explicit slots: the lights material of the same mesh uses 5..12 (shared per-instance buffer)
instance uniform vec4 paint1 : source_color, instance_index(0) = vec4(0.7, 0.1, 0.1, 1.0);
instance uniform vec4 paint2 : source_color, instance_index(1) = vec4(0.9, 0.9, 0.9, 1.0);
instance uniform float dirt : instance_index(2) = 0.1;
instance uniform float burnt : instance_index(3) = 0.0;
instance uniform float metallic_paint : instance_index(4) = 0.18;   // real paint: coloured base coat + clear coat, not bare metal
instance uniform vec4 rim_col : source_color, instance_index(13) = vec4(0.82, 0.82, 0.84, 1.0);   // alloy wheels (tuning)
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	int part = int(COLOR.r * 10.0 + 0.5);   // 0 paint, 1 trim (dark plastic), 2 chrome, 3 tyre, 4 rim, 5 interior
	vec3 c = mix(paint1.rgb, paint2.rgb, step(0.5, COLOR.g));
	float rough = 0.32;
	// own cars: below zero the paint is matte, above 0.9 it is chrome
	bool matte = metallic_paint < 0.0;
	float metal = max(metallic_paint, 0.0);
	if (matte) rough = 0.72;
	else if (metal > 0.9) { rough = 0.07; c = mix(c, vec3(0.92), 0.25); }
	if (part == 1) { c = vec3(0.05); rough = 0.7; metal = 0.0; }
	else if (part == 2) { c = vec3(0.8); rough = 0.12; metal = 1.0; }
	else if (part == 3) { c = vec3(0.04); rough = 0.9; metal = 0.0; }
	else if (part == 4) { c = rim_col.rgb; rough = 0.25; metal = 0.75; }
	else if (part == 5) { c = vec3(0.12, 0.1, 0.09); rough = 0.8; metal = 0.0; }
	else if (part == 6) {   // free colour: hue in b, saturation in a (marks on racing tyres, brake calipers)
		c = mix(vec3(1.0), clamp(abs(fract(vec3(COLOR.b) + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0), COLOR.a);
		c *= c;
		rough = 0.6; metal = 0.0;
	}
	float n = gfx_quality < 0.5 ? 0.5 : texture(noise_tex, lp.xz * 0.6 + lp.y * 0.3).g;
	float d = dirt * smoothstep(0.9, 0.0, lp.y) * (0.5 + n);
	c = mix(c, vec3(0.3, 0.26, 0.2), clamp(d, 0.0, 0.8));
	c = mix(c, vec3(0.04, 0.035, 0.03) * (0.6 + n), burnt);
	rough = mix(rough, 0.9, max(burnt, d * 0.8));
	rough = mix(rough, 0.05, wetness * (1.0 - burnt));
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal * (1.0 - burnt);
	CLEARCOAT = part == 0 && !matte ? 0.8 * (1.0 - burnt) : 0.0;
	CLEARCOAT_ROUGHNESS = 0.1;
}
