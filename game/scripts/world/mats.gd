class_name Mats
extends RefCounted
## Shared material cache (one material per surface type keeps draw-state changes low).

static var _cache := {}

static func tex(name: String) -> Texture2D:
	var k := "tex_" + name
	if not _cache.has(k):
		_cache[k] = load("res://assets/textures/%s.png" % name)
	return _cache[k]

static func shader_mat(shader: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	for k in params.keys():
		m.set_shader_parameter(k, params[k])
	return m

static func get_mat(name: String) -> Material:
	if _cache.has(name):
		return _cache[name]
	var m: Material
	match name:
		"building":
			m = shader_mat("building", {"noise_tex": tex("noise"), "concrete_tex": tex("concrete"), "lowend": 1.0 if Settings.is_lowend() else 0.0})
		"road":
			m = shader_mat("road", {"asphalt_tex": tex("asphalt"), "asphalt_n": tex("asphalt_n"), "noise_tex": tex("noise")})
		"ground":
			m = shader_mat("ground", {"concrete_tex": tex("concrete"), "grass_tex": tex("grass"), "sand_tex": tex("sand"),
				"dirt_tex": tex("dirt"), "asphalt_tex": tex("asphalt"), "noise_tex": tex("noise")})
		"terrain":
			m = shader_mat("terrain", {"grass_tex": tex("grass"), "sand_tex": tex("sand"), "rock_tex": tex("rock"),
				"dirt_tex": tex("dirt"), "noise_tex": tex("noise")})
		"prop":
			m = shader_mat("prop")
		"prop_sway":
			m = shader_mat("prop", {"sway": 1.0})
		"traffic_light":
			m = shader_mat("prop", {"traffic": 1.0})
		"foliage":
			m = shader_mat("foliage", {"foliage_tex": tex("foliage")})
		"concrete":
			var sm := StandardMaterial3D.new()
			sm.albedo_texture = tex("concrete")
			sm.uv1_triplanar = true
			sm.uv1_scale = Vector3(0.25, 0.25, 0.25)
			sm.albedo_color = Color(0.85, 0.84, 0.8)
			sm.roughness = 0.9
			m = sm
		"rock":
			var sm2 := StandardMaterial3D.new()
			sm2.albedo_texture = tex("rock")
			sm2.uv1_triplanar = true
			sm2.uv1_scale = Vector3(0.06, 0.06, 0.06)
			sm2.roughness = 0.95
			m = sm2
		"metal":
			var sm3 := StandardMaterial3D.new()
			sm3.vertex_color_use_as_albedo = true
			sm3.metallic = 0.6
			sm3.roughness = 0.4
			m = sm3
		"vcolor":
			var sm4 := StandardMaterial3D.new()
			sm4.vertex_color_use_as_albedo = true
			sm4.roughness = 0.8
			m = sm4
		"glass_dark":
			var sm5 := StandardMaterial3D.new()
			sm5.albedo_color = Color(0.08, 0.1, 0.12)
			sm5.metallic = 0.8
			sm5.roughness = 0.05
			m = sm5
		"water_pool":
			var sm6 := StandardMaterial3D.new()
			sm6.albedo_color = Color(0.1, 0.55, 0.75)
			sm6.roughness = 0.05
			sm6.metallic = 0.2
			m = sm6
		_:
			var sm7 := StandardMaterial3D.new()
			sm7.vertex_color_use_as_albedo = true
			m = sm7
	_cache[name] = m
	return m

static func clear() -> void:
	_cache.clear()
