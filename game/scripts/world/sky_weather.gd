class_name SkyWeather
extends Node3D
## Day/night cycle, weather (sun, clouds, rain, heavy rain, thunderstorm, fog), environment & post effects,
## street-light pooling, ambience. Drives global shader parameters used by world materials.

const WEATHERS := ["clear", "cloudy", "rain", "heavy_rain", "storm", "fog", "snow", "blizzard"]
const WEATHER_NAMES := {"clear": "Ясно", "cloudy": "Облачно", "rain": "Дождь", "heavy_rain": "Ливень", "storm": "Гроза", "fog": "Туман", "snow": "Снег", "blizzard": "Метель"}
const WEATHER_PARAMS := {
	# cloud cover, darkness, rain amount, fog density, wind, wave
	"clear": [0.15, 0.0, 0.0, 0.00025, 0.2, 0.45],
	"cloudy": [0.65, 0.25, 0.0, 0.00045, 0.45, 0.7],
	"rain": [0.85, 0.55, 0.5, 0.0009, 0.6, 0.9],
	"heavy_rain": [0.95, 0.7, 1.0, 0.0016, 0.9, 1.3],
	"storm": [1.0, 0.85, 0.9, 0.0014, 1.0, 1.6],
	"fog": [0.5, 0.2, 0.0, 0.006, 0.1, 0.3],
	"snow": [0.85, 0.3, 0.0, 0.0011, 0.35, 0.7],
	"blizzard": [1.0, 0.5, 0.0, 0.0042, 1.0, 1.3],
}
const SNOWFALL := {"snow": 0.45, "blizzard": 1.0}

var env: Environment
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var rain: GPUParticles3D
var cur := {}          # interpolated weather params
var target := {}
var weather := "clear"
var next_change := 3.0  # game hours until next weather roll
var next_weather := ""  # what it will be (the forecast in the phone)
var snow_cover := 0.0   # how much snow lies, 0..1
var snow: GPUParticles3D
var _leaf := -1.0
var lightning_t := 0.0
var flash := 0.0
var wetness := 0.0
var street_lights: Array[OmniLight3D] = []
var lamp_positions_cb: Callable   # returns nearest lamp positions
var _lamp_timer := 0.0
var _t := 0.0
var player_pos := Vector3.ZERO
var indoor := false
var lights_on := 0.0
var night_factor := 0.0
var _sky_timer := 0.0   # sky/sun/env refresh is throttled (~5 Hz): radiance + shadow updates are costly
var _amb_timer := 0.0

func _ready() -> void:
	world_env = WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("noise_tex", Mats.tex("noise"))
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.35
	env.fog_aerial_perspective = 0.3
	env.fog_sun_scatter = 0.18      # haze brightens towards the sun (free: part of the fog calculation)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.05
	world_env.environment = env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.0
	sun.light_angular_distance = 0.5
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	add_child(sun)
	for i in 16:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.82, 0.55)
		l.omni_range = 26.0
		l.light_energy = 0.0
		l.omni_attenuation = 1.2
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		street_lights.append(l)
	_make_rain()
	_make_snow()
	snow_cover = 0.75 if Season.now() == "winter" else 0.0
	weather = Game.weather if Game.weather in WEATHERS else "clear"
	_set_target(weather)
	cur = target.duplicate()
	apply_settings()
	Settings.changed.connect(apply_settings)
func apply_settings() -> void:
	var sq := int(Settings.g("shadow_quality"))
	var lq := int(Settings.g("lighting_quality"))
	var eq := int(Settings.g("effects_quality"))
	var rq := int(Settings.g("reflection_quality"))
	var fwd := Settings.current_renderer == "forward_plus"
	sun.shadow_enabled = sq > 0
	sun.directional_shadow_max_distance = Settings.shadow_distance()
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if sq <= 1 else (DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if sq <= 3 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
	env.glow_enabled = eq >= 2   # full-screen blur passes: too costly for weak GPUs on low presets
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.2
	env.ssao_enabled = fwd and lq >= 3   # medium uses the cheap shader AO (buildings) + contact shadows instead
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssil_enabled = fwd and lq >= 4
	env.ssr_enabled = fwd and rq >= 3
	env.ssr_max_steps = 48
	env.volumetric_fog_enabled = fwd and eq >= 4
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_length = 120.0
	env.sdfgi_enabled = false
	(env.sky as Sky).radiance_size = Sky.RADIANCE_SIZE_32 if rq == 0 else (Sky.RADIANCE_SIZE_64 if rq <= 2 else Sky.RADIANCE_SIZE_128)
	snow.amount = [500, 1000, 1800, 3000, 4500][clampi(eq, 0, 4)]
	rain.amount = [600, 1500, 3000, 5000, 7000][clampi(eq, 0, 4)]
	var n := Settings.street_light_count()
	for i in street_lights.size():
		street_lights[i].set_meta("allowed", i < n)
		street_lights[i].shadow_enabled = lq >= 4 and i < 2

func _make_rain() -> void:
	rain = GPUParticles3D.new()
	rain.amount = 3000
	rain.lifetime = 1.2
	rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	rain.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(28, 1, 28)
	pm.direction = Vector3(0.1, -1, 0)
	pm.spread = 3.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 28.0
	pm.gravity = Vector3(0, -9.8, 0)
	rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.8, 0.9, 0.35)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	rain.draw_pass_1 = q
	rain.emitting = false
	add_child(rain)

func _make_snow() -> void:
	snow = GPUParticles3D.new()
	snow.amount = 1500
	snow.lifetime = 6.0
	snow.preprocess = 3.0
	snow.visibility_aabb = AABB(Vector3(-34, -30, -34), Vector3(68, 60, 68))
	snow.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(30, 1, 30)
	pm.direction = Vector3(0.25, -1, 0.1)
	pm.spread = 14.0
	pm.initial_velocity_min = 2.2
	pm.initial_velocity_max = 3.6
	pm.gravity = Vector3(0.3, -0.35, 0.1)
	pm.scale_min = 0.6
	pm.scale_max = 1.5
	snow.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.95, 0.97, 1.0, 0.8)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	snow.draw_pass_1 = q
	snow.emitting = false
	add_child(snow)

func _set_target(w: String) -> void:
	var p: Array = WEATHER_PARAMS[w]
	target = {"cloud": p[0], "dark": p[1], "rain": p[2], "fog": p[3], "wind": p[4], "wave": p[5]}

func set_weather(w: String, instant := false) -> void:
	if not w in WEATHERS:
		return
	weather = w
	Game.weather = w
	_set_target(w)
	if instant:
		cur = target.duplicate()
	if SNOWFALL.has(w) and instant:
		snow_cover = maxf(snow_cover, 0.7)

func weather_name() -> String:
	return WEATHER_NAMES.get(weather, weather)

## the islands lie in the warm sea: it never snows there and the leaves do not turn
var tropic := false
var _home_snow := 0.0

func set_tropic(on: bool) -> void:
	if on == tropic:
		return
	tropic = on
	if on:
		_home_snow = snow_cover
		snow_cover = 0.0
		if weather in ["snow", "blizzard"]:
			set_weather("cloudy", true)
	else:
		snow_cover = _home_snow if Season.now() == "winter" else 0.0
	next_weather = _roll()

## the white mountain: snow lies there all the year, rain comes down as snow
var frost := false

func set_frost(on: bool) -> void:
	if on == frost:
		return
	frost = on
	if on:
		if not tropic:
			_home_snow = snow_cover
		tropic = false
		snow_cover = 1.0
		wetness = 0.0
		if weather in ["rain", "heavy_rain", "storm", "fog"]:
			set_weather("snow" if weather != "storm" else "blizzard", true)
	else:
		snow_cover = _home_snow if Season.now() == "winter" else 0.0
		if weather in ["snow", "blizzard"] and Season.now() != "winter":
			set_weather("cloudy", true)
	next_weather = _roll()

func _roll() -> String:
	var w := Season.roll(randf())
	if frost:
		return {"rain": "snow", "heavy_rain": "snow", "storm": "blizzard", "fog": "snow"}.get(w, w)
	return {"snow": "rain", "blizzard": "storm"}.get(w, w) if tropic else w

func _roll_weather() -> void:
	set_weather(next_weather if next_weather != "" else _roll())
	next_weather = _roll()
	next_change = randf_range(2.0, 5.0)

func _process(delta: float) -> void:
	_t += delta
	var dh := delta * 24.0 / Game.DAY_LENGTH_SEC * Game.time_scale
	next_change -= dh
	if next_weather == "":
		next_weather = _roll()
	if next_change <= 0.0:
		_roll_weather()
	for k in cur.keys():
		cur[k] = lerpf(float(cur[k]), float(target[k]), clampf(delta * 0.08, 0.0, 1.0))
	_sky_timer -= delta
	if _sky_timer <= 0.0 or flash > 0.0:
		_sky_timer = 0.2
		_update_sun()
	_update_weather(delta)
	_update_street_lights(delta)
	RenderingServer.global_shader_parameter_set("water_time", _t)

var _dip := 0.0

## what a camera of the world needs at its height: from an aeroplane one looks tens of kilometres far, and the sky
## begins below the level of the eye
func fit(cam: Camera3D) -> void:
	var y := 0.0 if indoor else maxf(cam.global_position.y - 60.0, 0.0)
	var far := 6000.0 + minf(y, 1700.0) * 9.0
	if absf(cam.far - far) > 40.0:
		cam.far = far
	var near := 0.1 if y < 90.0 or cam.has_meta("close") else 0.6
	if cam.near != near:
		cam.near = near
	var dip := sin(atan(y / far))
	if absf(dip - _dip) > 0.0015:
		_dip = dip
		sky_mat.set_shader_parameter("dip", dip)

func _update_sun() -> void:
	var h := Game.time_hours
	# sun path: rises ~6:00, sets ~20:00
	var day_t := (h - 6.0) / 14.0
	var elev := sin(clampf(day_t, -0.3, 1.3) * PI)   # >0 during day
	var az := lerpf(-100.0, 100.0, clampf(day_t, 0.0, 1.0))
	var sun_elev_deg := elev * 62.0 * Season.sun_factor()
	var is_day := elev > -0.05
	var night := clampf(1.0 - smoothstep(-0.12, 0.18, elev), 0.0, 1.0)
	var dusk := clampf(1.0 - absf(elev - 0.08) / 0.25, 0.0, 1.0)
	var cloud: float = cur["cloud"]
	var dark: float = cur["dark"]
	if is_day:
		sun.rotation_degrees = Vector3(-maxf(sun_elev_deg, 2.0), az + 180.0, 0.0)
		sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.55, 0.3), dusk)
		sun.light_energy = (0.15 + 1.25 * smoothstep(-0.05, 0.3, elev)) * (1.0 - dark * 0.55) + flash * 3.0
	else:
		# moonlight
		var moon_t := fposmod(h + 4.0, 24.0) / 10.0
		sun.rotation_degrees = Vector3(-30.0 - 20.0 * sin(moon_t * PI), 30.0, 0.0)
		sun.light_color = Color(0.55, 0.65, 0.95)
		sun.light_energy = 0.18 * _night_k() * (1.0 - cloud * 0.6) + flash * 3.0
	var day_zenith := Color(0.16, 0.36, 0.72)
	var day_horizon := Color(0.62, 0.75, 0.9)
	var dusk_zenith := Color(0.22, 0.25, 0.48)
	var dusk_horizon := Color(1.0, 0.55, 0.32)
	var night_zenith := Color(0.015, 0.025, 0.06)
	var night_horizon := Color(0.08, 0.1, 0.17) * (1.0 + 0.45 * (_night_k() - 1.0))
	var z := day_zenith.lerp(dusk_zenith, dusk).lerp(night_zenith, night)
	var hz := day_horizon.lerp(dusk_horizon, dusk).lerp(night_horizon, night)
	var grey := Color(0.5, 0.53, 0.56).lerp(Color(0.06, 0.065, 0.08), night)
	z = z.lerp(grey * 0.8, cloud * 0.8)
	hz = hz.lerp(grey, cloud * 0.8)
	z = z.lerp(Color(0.9, 0.92, 1.0), flash * 0.6)
	sky_mat.set_shader_parameter("zenith_color", z)
	sky_mat.set_shader_parameter("horizon_color", hz)
	sky_mat.set_shader_parameter("ground_color", hz.darkened(0.5))
	sky_mat.set_shader_parameter("sun_color", sun.light_color)
	sky_mat.set_shader_parameter("cloud_cover", cloud)
	sky_mat.set_shader_parameter("cloud_dark", dark + night * 0.6)
	sky_mat.set_shader_parameter("cloud_color", Color(1, 1, 1).lerp(Color(1.0, 0.75, 0.6), dusk).lerp(Color(0.12, 0.13, 0.17), night))
	sky_mat.set_shader_parameter("stars", night)
	sky_mat.set_shader_parameter("cloud_offset", _t * 0.002 * (1.0 + float(cur["wind"])))
	sky_mat.set_shader_parameter("moon_dir", Vector3(0.3, 0.6, -0.7))
	env.fog_light_color = hz
	env.fog_density = float(cur["fog"]) * (1.0 + night * 0.5)
	env.ambient_light_energy = lerpf(1.0, 0.9, night) * (1.0 - dark * 0.2) + flash
	env.ambient_light_sky_contribution = lerpf(0.75, 0.25, night)
	var nk := _night_k()
	env.ambient_light_color = Color(0.11, 0.13, 0.21) * lerpf(1.0, 1.0 + 0.9 * (nk - 1.0), night)
	if indoor:      # rooms are lit by their own lamps, not by the blue of the sky and the dark ground below
		var it: Variant = GameWorld.instance.interactions.inside if GameWorld.instance else null
		var dim := it != null and String((it as Dictionary).get("type", "")) in ["club", "fun", "bar", "metro"]
		env.ambient_light_sky_contribution = 0.0
		env.ambient_light_color = Color(0.4, 0.38, 0.42) if dim else Color(0.72, 0.7, 0.67)
		env.ambient_light_energy = 1.0
	env.tonemap_exposure = lerpf(0.95, 1.15 + 0.18 * (nk - 1.0), night)
	var lights := clampf(smoothstep(0.25, -0.02, elev) + dark * 0.6, 0.0, 1.0)
	lights_on = lights
	night_factor = night
	RenderingServer.global_shader_parameter_set("night_factor", night)
	RenderingServer.global_shader_parameter_set("lights_on", lights)
	env.volumetric_fog_albedo = hz

func _update_weather(delta: float) -> void:
	var r: float = cur["rain"]
	var cam := get_viewport().get_camera_3d()
	if cam:
		rain.global_position = cam.global_position + Vector3(0, 14, 0) + (-cam.global_basis.z * 8.0)
	rain.emitting = r > 0.05 and not indoor
	rain.amount_ratio = clampf(r, 0.05, 1.0)
	if r > 0.05:
		wetness = minf(1.0, wetness + delta * 0.02 * r)
	else:
		wetness = maxf(0.0, wetness - delta * 0.004)
	_update_snow(delta, cam)
	RenderingServer.global_shader_parameter_set("wetness", wetness)
	RenderingServer.global_shader_parameter_set("wind_strength", float(cur["wind"]))
	RenderingServer.global_shader_parameter_set("wave_height", float(cur["wave"]))
	# lightning
	flash = maxf(0.0, flash - delta * 4.0)
	if weather == "storm":
		lightning_t -= delta
		if lightning_t <= 0.0:
			lightning_t = randf_range(5.0, 16.0)
			flash = 1.0
			var dist := randf_range(0.3, 2.5)
			get_tree().create_timer(dist).timeout.connect(func() -> void: Audio.play("thunder_%d" % (randi() % 2), -2.0 - dist * 3.0, 1.0, "Ambient"))
	# ambience beds (district / coast lookups are not needed every frame)
	_amb_timer -= delta
	if _amb_timer > 0.0:
		return
	_amb_timer = 0.5
	var night := Game.is_night()
	var in_city := WorldGen.is_city(WorldGen.district_at(player_pos.x, player_pos.z))
	var coast := WorldGen.coast_dist(player_pos.x, player_pos.z)
	var muffle := 0.25 if indoor else 1.0
	Audio.set_ambient("amb_city_day", (0.0 if night or not in_city else 0.55) * muffle)
	Audio.set_ambient("amb_city_night", (0.5 if night and in_city else 0.0) * muffle)
	Audio.set_ambient("amb_forest", (0.0 if in_city else 0.5) * muffle * (0.3 if night else 1.0))
	Audio.set_ambient("amb_ocean", clampf(1.0 - coast / 250.0, 0.0, 0.8) * muffle)
	Audio.set_ambient("amb_rain", clampf(r * 1.6, 0.0, 0.8) * (1.0 if r < 0.75 else 0.3) * muffle)
	Audio.set_ambient("amb_rain_heavy", clampf((r - 0.6) * 2.0, 0.0, 0.8) * muffle)
	Audio.set_ambient("amb_wind", clampf(float(cur["wind"]) - 0.3, 0.0, 0.6) * muffle)

## snow falls, lies and melts; the leaves take the colour of the season
func _update_snow(delta: float, cam: Camera3D) -> void:
	var fall := float(SNOWFALL.get(weather, 0.0))
	if cam:
		snow.global_position = cam.global_position + Vector3(0, 12, 0) + (-cam.global_basis.z * 8.0)
	snow.emitting = fall > 0.0 and not indoor
	snow.amount_ratio = clampf(fall, 0.1, 1.0)
	var cold := Season.now() == "winter" and not tropic
	if frost:
		snow_cover = 1.0
	elif fall > 0.0:
		snow_cover = minf(1.0, snow_cover + delta * 0.012 * fall)
	elif cold:
		snow_cover = move_toward(snow_cover, 0.55, delta * 0.002)      # (in winter some always lies)
	else:
		snow_cover = maxf(0.0, snow_cover - delta * 0.01 * (2.5 if float(cur["rain"]) > 0.1 else 1.0))
	RenderingServer.global_shader_parameter_set("snow_amount", snow_cover)
	var leaf := 0.0
	match ("winter" if frost else Season.now()) if not tropic else "":
		"autumn": leaf = smoothstep(0.0, 0.35, Season.progress())
		"winter": leaf = 1.0
		"spring": leaf = -smoothstep(0.0, 0.3, Season.progress()) * 0.6
	if absf(leaf - _leaf) > 0.01:
		_leaf = leaf
		RenderingServer.global_shader_parameter_set("leaf_season", leaf)

## how the tyres hold on the road now (the vehicle asks; under a roof it is dry)
func grip_for(tyre: String) -> float:
	return Season.grip(wetness, snow_cover, tyre)

## Pooled street lights: only the closest few real lights exist, placed at nearby lamp posts.
func _update_street_lights(delta: float) -> void:
	_lamp_timer -= delta
	var on := lights_on
	if _lamp_timer > 0.0:
		return
	_lamp_timer = 0.5
	var lamps: Array = []
	if on > 0.3 and lamp_positions_cb.is_valid():
		lamps = lamp_positions_cb.call(player_pos, street_lights.size())
	for i in street_lights.size():
		var l := street_lights[i]
		if i < lamps.size() and bool(l.get_meta("allowed", false)):
			l.visible = true
			l.global_position = lamps[i]
			l.light_energy = 2.4 * on
		else:
			l.visible = false


## how bright nights are (Настройки → Графика → «Яркость ночи»): 0 dark as before, 1 brighter, 2 very bright
func _night_k() -> float:
	return [1.0, 2.2, 3.4][clampi(int(Settings.g("night_brightness")), 0, 2)]
