// Vehicle light clusters. COLOR.r = kind: 0 headlight, .2 tail/brake, .4 indicator L, .6 indicator R, .8 reverse, 1 siren
// COLOR.g for siren: 0 red, 1 blue.
shader_type spatial;
render_mode unshaded;
instance uniform float headlights : instance_index(5) = 0.0;
instance uniform float brake : instance_index(6) = 0.0;
instance uniform float ind_l : instance_index(7) = 0.0;
instance uniform float ind_r : instance_index(8) = 0.0;
instance uniform float reverse : instance_index(9) = 0.0;
instance uniform float siren : instance_index(10) = 0.0;
instance uniform float siren_phase : instance_index(11) = 0.0;
instance uniform float broken : instance_index(12) = 0.0;
void fragment() {
	float k = COLOR.r;
	vec3 base;
	float on;
	if (k < 0.1) { base = vec3(1.0, 0.97, 0.88); on = headlights; }
	else if (k < 0.3) { base = vec3(1.0, 0.05, 0.03); on = 0.25 + headlights * 0.35 + brake; }
	else if (k < 0.5) { base = vec3(1.0, 0.55, 0.05); on = ind_l; }
	else if (k < 0.7) { base = vec3(1.0, 0.55, 0.05); on = ind_r; }
	else if (k < 0.9) { base = vec3(1.0); on = reverse; }
	else {
		bool blue = COLOR.g > 0.5;
		base = blue ? vec3(0.1, 0.25, 1.0) : vec3(1.0, 0.05, 0.05);
		float ph = fract(siren_phase + (blue ? 0.5 : 0.0));
		on = siren * step(0.5, ph);
	}
	on *= 1.0 - broken;
	ALBEDO = mix(base * 0.25, base * (1.0 + on * 4.0), clamp(on, 0.0, 1.0));
}
