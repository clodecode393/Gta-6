extends Node
## Global settings: graphics presets (incl. LOW-END PC mode), audio, controls, paths.
## Config lives next to the executable in config/settings.cfg (falls back to user://).

signal changed

const PRESETS := ["very_low", "low", "medium", "high", "ultra", "lowend"]
const PRESET_NAMES := {
	"very_low": "Очень низкие", "low": "Низкие", "medium": "Средние",
	"high": "Высокие", "ultra": "Ультра", "lowend": "LOW-END PC", "custom": "Свои",
	"phone_auto": "Автоматически", "phone_very_low": "Очень низкие", "phone_low": "Низкие", "phone_medium": "Средние", "phone_high": "Высокие"}
## phones and tablets have steps of their own; the ones above belong to the computer
const PHONE_PRESETS := ["phone_auto", "phone_very_low", "phone_low", "phone_medium", "phone_high"]
const DRAW_DIST := [350.0, 550.0, 900.0, 1400.0, 2200.0]
const PED_COUNT := [8, 16, 26, 38, 52]
const CAR_COUNT := [6, 12, 20, 30, 42]
const SHADOW_SIZE := [0, 1024, 2048, 4096, 8192]
const SHADOW_DIST := [0.0, 60.0, 110.0, 180.0, 300.0]
const STREET_LIGHTS := [0, 3, 6, 10, 16]
const RESOLUTIONS := ["1024x576", "1280x720", "1366x768", "1600x900", "1920x1080", "2560x1440", "3840x2160"]
const FPS_LIMITS := [30, 45, 60, 75, 120, 144, 0]

var base_dir := "user://"
var saves_dir := "user://saves"
var config_dir := "user://config"
var music_dir := "user://assets/music"

var data := {}
var _ram := -1.0
var first_run := false
var current_renderer := "forward_plus"
## dynamic resolution: multiplier on render_scale, lowered while the frame rate is below target
var dyn_scale := 1.0
var dyn_allowed := true          # tests switch it off for comparable measurements
var _dyn_t := 0.0
var _dyn_ft := 0.0
var _dyn_gpu := 0.0
var _dyn_n := 0
var _dyn_hold := 0.0
## a phone that gets warm (Phone.warmth): 0 cool, 1 lightly, 2 warm, 3 hot
var heat := 0

## pictures a second a phone may draw now. Hot: fewer, by a whole part of what the screen can show, so that it stays even
func fps_cap() -> int:
	var lim := int(g("fps_limit"))
	if heat < 3:
		return lim
	var hz := DisplayServer.screen_get_refresh_rate()
	var less := 40 if hz >= 110.0 else (45 if hz >= 88.0 else 30)
	return mini(lim, less) if lim > 0 else less

func set_heat(h: int) -> void:
	if h == heat:
		return
	heat = h
	_dyn_n = 0
	_dyn_t = 0.0
	_apply_render_scale()

func _defaults() -> Dictionary:
	return {
		"language": "ru",
		"seen_version": "",            # the update whose news the player has seen
		"checked_files": "",           # the version whose files were compared with their checksums
		"preset": "medium",
		"fullscreen": 1,
		"resolution": "1280x720",
		"render_scale": 1.0,
		"vsync": true,
		"fps_limit": 60,
		"dynamic_resolution": true,
		"shadow_quality": 2,
		"draw_distance": 2,
		"texture_quality": 2,
		"npc_density": 2,
		"traffic_density": 2,
		"reflection_quality": 2,
		"lighting_quality": 2,
		"effects_quality": 2,
		"vegetation_density": 2,
		"antialiasing": 1,
		"occlusion_culling": true,
		"renderer": "forward_plus",
		"fov": 70.0,
		"mouse_sens": 0.25,
		"invert_y": false,
		"show_fps": false,
		"violence": 2,
		"night_brightness": 1,
		"vol_master": 0.9,
		"vol_music": 0.6,
		"vol_sfx": 0.9,
		"vol_radio": 0.7,
		"vol_voice": 1.0,
		"vol_ambient": 0.8,
		"subtitles": true,
		"auto_lowend_checked": false,
		"phone_cool": true,
		"cloud_saves": true,           # saved games go along with the account
		"phone_level": -1,             # the step „Auto" has come to on this device
		"cheat_window": false,
		"cheat_rect": [],
		"cheats": {},                  # what is switched on in the cheat window (Cheats.restore)
		"cheat_ui": {},                # what is chosen in it
		"bindings": {},
	}

func _preset_values(p: String) -> Dictionary:
	match p:
		"very_low":
			return {"render_scale": 0.75, "shadow_quality": 0, "draw_distance": 0, "texture_quality": 0, "npc_density": 0,
				"traffic_density": 0, "reflection_quality": 0, "lighting_quality": 0, "effects_quality": 0,
				"vegetation_density": 0, "antialiasing": 0}
		"low":
			return {"render_scale": 0.85, "shadow_quality": 1, "draw_distance": 1, "texture_quality": 1, "npc_density": 1,
				"traffic_density": 1, "reflection_quality": 0, "lighting_quality": 1, "effects_quality": 1,
				"vegetation_density": 1, "antialiasing": 1}
		"medium":
			return {"render_scale": 1.0, "shadow_quality": 2, "draw_distance": 2, "texture_quality": 2, "npc_density": 2,
				"traffic_density": 2, "reflection_quality": 1, "lighting_quality": 2, "effects_quality": 2,
				"vegetation_density": 2, "antialiasing": 1}
		"high":
			return {"render_scale": 1.0, "shadow_quality": 3, "draw_distance": 3, "texture_quality": 3, "npc_density": 3,
				"traffic_density": 3, "reflection_quality": 2, "lighting_quality": 3, "effects_quality": 3,
				"vegetation_density": 3, "antialiasing": 2}
		"ultra":
			return {"render_scale": 1.0, "shadow_quality": 4, "draw_distance": 4, "texture_quality": 3, "npc_density": 4,
				"traffic_density": 4, "reflection_quality": 3, "lighting_quality": 4, "effects_quality": 4,
				"vegetation_density": 4, "antialiasing": 3}
		"phone_auto":
			return _preset_values(PHONE_PRESETS[1 + phone_level()])
		"phone_very_low":
			return {"render_scale": 0.5, "shadow_quality": 0, "draw_distance": 0, "texture_quality": 0, "npc_density": 0,
				"traffic_density": 0, "reflection_quality": 0, "lighting_quality": 0, "effects_quality": 0,
				"vegetation_density": 0, "antialiasing": 0, "fps_limit": 30}
		"phone_low":
			return {"render_scale": 0.6, "shadow_quality": 0, "draw_distance": 0, "texture_quality": 1, "npc_density": 0,
				"traffic_density": 0, "reflection_quality": 0, "lighting_quality": 1, "effects_quality": 0,
				"vegetation_density": 1, "antialiasing": 0, "fps_limit": 30}
		"phone_medium":
			return {"render_scale": 0.7, "shadow_quality": 1, "draw_distance": 1, "texture_quality": 1, "npc_density": 1,
				"traffic_density": 1, "reflection_quality": 0, "lighting_quality": 1, "effects_quality": 1,
				"vegetation_density": 1, "antialiasing": 0, "fps_limit": 60}
		"phone_high":
			return {"render_scale": 0.85, "shadow_quality": 2, "draw_distance": 2, "texture_quality": 2, "npc_density": 2,
				"traffic_density": 2, "reflection_quality": 1, "lighting_quality": 2, "effects_quality": 2,
				"vegetation_density": 2, "antialiasing": 2, "fps_limit": 60}
		"lowend":
			# Special mode for weak PCs: minimal GPU/CPU load, OpenGL renderer, all gameplay intact.
			return {"render_scale": 0.7, "shadow_quality": 0, "draw_distance": 0, "texture_quality": 0, "npc_density": 0,
				"traffic_density": 0, "reflection_quality": 0, "lighting_quality": 0, "effects_quality": 0,
				"vegetation_density": 0, "antialiasing": 0, "fps_limit": 60}
	return {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_paths()
	current_renderer = RenderingServer.get_current_rendering_method()
	data = _defaults()
	load_config()
	Lang.use(String(g("language")))
	_setup_input_map()
	_setup_audio_buses()
	apply()

func _process(delta: float) -> void:
	_update_dynamic_resolution(delta)

## Keeps the frame rate near the target on weak GPUs by lowering the 3D render scale (FSR / bilinear
## upscaling, the HUD stays sharp) and raising it again when there is headroom.
func _update_dynamic_resolution(delta: float) -> void:
	var vp := get_viewport()
	var active := dyn_allowed and bool(g("dynamic_resolution")) and vp.get_camera_3d() != null and not get_tree().paused
	if not active:
		_dyn_n = 0
		_dyn_t = 0.0
		if dyn_scale != 1.0:
			dyn_scale = 1.0
			_apply_render_scale()
		return
	if _dyn_n == 0:
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	_dyn_hold -= delta
	if delta > 0.25:
		return   # loading hitch, not representative
	_dyn_ft += delta
	_dyn_gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
	_dyn_n += 1
	_dyn_t += delta
	if _dyn_t < 0.6:
		return
	var ft := _dyn_ft / _dyn_n * 1000.0
	var gpu := _dyn_gpu / _dyn_n
	_dyn_t = 0.0
	_dyn_ft = 0.0
	_dyn_gpu = 0.0
	_dyn_n = 1
	var lim := fps_cap()
	var target_ms := 1000.0 / float(mini(lim, 60) if lim > 0 else 60)
	var rs := maxf(float(g("render_scale")), 0.3)
	var min_mult := minf(1.0, 0.5 / rs)
	var old := dyn_scale
	if ft > target_ms * 1.1:
		# too slow: only helps if the GPU is the bottleneck (when GPU timing is available)
		if gpu <= 0.0 or gpu > target_ms * 0.7:
			dyn_scale = maxf(min_mult, dyn_scale - (0.1 if ft > target_ms * 1.5 else 0.05))
			_dyn_hold = 5.0
	elif dyn_scale < 1.0 and _dyn_hold <= 0.0:
		var headroom := (gpu > 0.0 and gpu < target_ms * 0.6) or (gpu <= 0.0 and ft < target_ms * 1.03)
		if headroom:
			dyn_scale = minf(1.0, dyn_scale + 0.05)
			_dyn_hold = 1.5
	if not is_equal_approx(old, dyn_scale):
		_apply_render_scale()

func effective_render_scale() -> float:
	return clampf(float(g("render_scale")) * dyn_scale * [1.0, 0.93, 0.84, 0.76][clampi(heat, 0, 3)], 0.3, 1.0)

func _apply_render_scale() -> void:
	var vp := get_viewport()
	var rs := effective_render_scale()
	vp.scaling_3d_scale = rs
	if current_renderer == "gl_compatibility":
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if rs < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR

func _unhandled_input(event: InputEvent) -> void:
	# Alt+Enter: toggle fullscreen anywhere
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).alt_pressed \
			and (event as InputEventKey).physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		data["fullscreen"] = 0 if int(g("fullscreen")) != 0 else 1
		apply()
		save_config()

# ---------------------------------------------------------------- paths
func _setup_paths() -> void:
	if OS.has_feature("editor") or Device.real():
		base_dir = "user://"        # (on a phone every app has a folder of its own)
	else:
		base_dir = OS.get_executable_path().get_base_dir() + "/"
		# make sure we can write next to the exe (e.g. not in Program Files)
		var probe := base_dir + "config/.probe"
		DirAccess.make_dir_recursive_absolute(base_dir + "config")
		var f := FileAccess.open(probe, FileAccess.WRITE)
		if f == null:
			base_dir = "user://"
		else:
			f.close()
			DirAccess.remove_absolute(probe)
	saves_dir = base_dir + "saves"
	config_dir = base_dir + "config"
	music_dir = base_dir + "assets/music"
	for d in [saves_dir, config_dir, music_dir]:
		DirAccess.make_dir_recursive_absolute(d)
	if Device.real():
		# the terrain worked out beforehand comes along with the app: the first start is much shorter
		for f in ["terrain_cache.bin", "terrain_cache_isles.bin"]:
			var from := "res://mobile/" + String(f)
			var to := config_dir + "/" + String(f)
			if FileAccess.file_exists(from) and (not FileAccess.file_exists(to) or FileAccess.get_md5(from) != FileAccess.get_md5(to)):
				var w := FileAccess.open(to, FileAccess.WRITE)
				if w:
					w.store_buffer(FileAccess.get_file_as_bytes(from))
	if base_dir != "user://" and not testing():
		SaveTransfer.first_start(base_dir, SaveTransfer.usual_places())
		SaveTransfer.remember(base_dir, game_version())

func testing() -> bool:
	return Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--autotest"))

func game_version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", "")).trim_suffix(".0")

func config_path() -> String:
	return config_dir + "/settings.cfg"

func load_config() -> void:
	var cf := ConfigFile.new()
	if cf.load(config_path()) != OK:
		first_run = true
		return
	for k in data.keys():
		if cf.has_section_key("settings", k):
			data[k] = cf.get_value("settings", k)

func save_config() -> void:
	var cf := ConfigFile.new()
	for k in data.keys():
		cf.set_value("settings", k, data[k])
	cf.save(config_path())

func g(key: String) -> Variant:
	return data.get(key, _defaults().get(key))

func set_value(key: String, value: Variant, mark_custom := true) -> void:
	data[key] = value
	if mark_custom and key in ["render_scale", "shadow_quality", "draw_distance", "texture_quality", "npc_density",
			"traffic_density", "reflection_quality", "lighting_quality", "effects_quality", "vegetation_density", "antialiasing"]:
		data["preset"] = "custom"

func apply_preset(p: String) -> void:
	var vals := _preset_values(p)
	for k in vals.keys():
		data[k] = vals[k]
	data["preset"] = p
	if p == "phone_auto":
		data["phone_level"] = phone_level()
	if p == "lowend":
		data["renderer"] = "gl_compatibility"
	apply()
	save_config()

# ------------------------------------------------------------- phones and tablets
func ram_gb() -> float:
	if _ram < 0.0:
		_ram = maxf(float(OS.get_memory_info().get("physical", 0)) / 1073741824.0, 0.0)
		if _ram <= 0.1 and OS.get_name() == "Android":       # (the engine does not know it there; the system tells every app)
			var out := []
			OS.execute("cat", ["/proc/meminfo"], out)
			for l: String in "".join(out).split("\n"):
				if l.begins_with("MemTotal"):                 # MemTotal:  3921112 kB
					_ram = float(l.get_slice(":", 1).strip_edges().get_slice(" ", 0)) / 1048576.0
	return _ram

## 0 very low … 3 high: by the graphics chip and the memory
func phone_fit_level() -> int:
	var a := RenderingServer.get_video_adapter_name().to_lower()
	var lv := 1
	var num := RegEx.create_from_string("(adreno|mali-g|apple a|apple m)\\D*(\\d+)").search(a)
	if num != null:
		var n := int(num.get_string(2))
		match num.get_string(1):
			"adreno": lv = 3 if n >= 725 else (2 if n >= 640 else (1 if n >= 610 else 0))
			"mali-g": lv = 3 if n >= 610 or n == 78 else (2 if n in [68, 76, 77] else (1 if n < 100 else 2))
			"apple a": lv = 3 if n >= 14 else (2 if n >= 12 else 1)
			"apple m": lv = 3
	elif a.contains("immortalis") or a.contains("xclipse"):
		lv = 3
	elif a.contains("swiftshader") or a.contains("llvmpipe") or a.contains("mali-4") or a.contains("mali-t"):
		lv = 0
	var r := ram_gb()
	if r > 0.1:
		lv = mini(lv, 0 if r < 2.6 else (1 if r < 3.7 else (2 if r < 5.5 else 3)))
	return lv

func phone_fit() -> String:
	return PHONE_PRESETS[1 + phone_fit_level()]

func phone_level() -> int:
	var l := int(g("phone_level"))
	return clampi(l, 0, 3) if l >= 0 else phone_fit_level()

func phone_choice() -> String:
	return String(g("preset"))

## one step simpler; false when it is the simplest already
func phone_down() -> bool:
	if phone_level() <= 0:
		return false
	data["phone_level"] = phone_level() - 1
	apply_preset("phone_auto")
	return true

## Called on first run: pick a sensible default for the detected GPU.
func auto_detect() -> String:
	## Picks a preset for the detected GPU. Weak integrated GPUs get the OpenGL renderer (needs one restart).
	if Device.mobile():
		data["auto_lowend_checked"] = true
		data["renderer"] = current_renderer
		data["fullscreen"] = 1
		apply_preset("phone_auto")
		return "phone_auto"
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	var t := RenderingServer.get_video_adapter_type()
	var preset := "medium"
	var integrated := t == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or adapter.contains("intel") or adapter.contains("hd graphics") \
		or adapter.contains("uhd") or adapter.contains("iris") or adapter.contains("vega 8") or adapter.contains("radeon(tm) graphics")
	if integrated:
		preset = "low"
	if adapter.contains("llvmpipe") or adapter.contains("swiftshader") or adapter.contains("microsoft basic"):
		preset = "very_low"
	data["auto_lowend_checked"] = true
	apply_preset(preset)
	if integrated and (adapter.contains("intel") or adapter.contains("hd graphics") or adapter.contains("uhd")):
		# Intel iGPU (e.g. HD 630 in i5-7500): OpenGL Compatibility renderer is much faster there
		data["renderer"] = "gl_compatibility"
		data["render_scale"] = 0.75
		data["preset"] = "custom"
	apply()
	save_config()
	return preset

# ------------------------------------------------------------- derived
func draw_distance() -> float:
	return DRAW_DIST[clampi(int(g("draw_distance")), 0, 4)]

func ped_count() -> int:
	return PED_COUNT[clampi(int(g("npc_density")), 0, 4)] * 3 / 4 if Device.mobile() else PED_COUNT[clampi(int(g("npc_density")), 0, 4)]

func car_count() -> int:
	return maxi(CAR_COUNT[clampi(int(g("traffic_density")), 0, 4)] * 3 / 4, 5) if Device.mobile() else CAR_COUNT[clampi(int(g("traffic_density")), 0, 4)]

func street_light_count() -> int:
	return STREET_LIGHTS[clampi(int(g("lighting_quality")), 0, 4)]

func shadow_distance() -> float:
	return SHADOW_DIST[clampi(int(g("shadow_quality")), 0, 4)]

func is_lowend() -> bool:
	return g("preset") == "lowend" or current_renderer == "gl_compatibility"

func detail_radius() -> float:
	# radius in which small props/trees are streamed in
	return [220.0, 300.0, 420.0, 560.0, 750.0][clampi(int(g("draw_distance")), 0, 4)]

## near (detailed) trees are drawn up to this distance; simplified forest beyond
## trees within this distance of the camera are always drawn (measured to the nearest point of their chunk,
## see Streamer._update_vis; it used to be the chunk centre, which hid trees next to the player)
func tree_distance() -> float:
	return [100.0, 130.0, 200.0, 290.0, 420.0][clampi(int(g("draw_distance")), 0, 4)]

## shader detail: 0 = cheap (fewer texture fetches per pixel), 1 = normal, 2 = full
func shader_quality() -> int:
	var e := int(g("effects_quality"))
	return 0 if e <= 1 else (1 if e == 2 else 2)

func vegetation_mult() -> float:
	return [0.35, 0.55, 0.8, 1.0, 1.25][clampi(int(g("vegetation_density")), 0, 4)]

# ------------------------------------------------------------- apply
func apply() -> void:
	var win := get_window()
	# window mode
	var fs := int(g("fullscreen"))
	if not DisplayServer.get_name().contains("headless") and not Device.mobile():
		match fs:
			0:
				if win.mode != Window.MODE_WINDOWED:
					win.mode = Window.MODE_WINDOWED
				var r: PackedStringArray = String(g("resolution")).split("x")
				if r.size() == 2:
					var sz := Vector2i(int(r[0]), int(r[1]))
					var scr := DisplayServer.screen_get_size()
					if scr.x > 0:
						sz = Vector2i(mini(sz.x, scr.x), mini(sz.y, scr.y))
					if win.size != sz:
						win.size = sz
						win.move_to_center()
			1:
				win.mode = Window.MODE_FULLSCREEN
			2:
				win.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if g("vsync") else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = fps_cap()
	var vp := get_viewport()
	_apply_render_scale()
	var aa := int(g("antialiasing"))
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = false
	match aa:
		1:
			# FXAA exists only in Forward+ / Mobile. In OpenGL (Compatibility) level 1 stays off (MSAA here cost
			# ~3x frame time on the software renderer, too much for weak GPUs); MSAA is level 2 and up.
			if current_renderer != "gl_compatibility":
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		2: vp.msaa_3d = Viewport.MSAA_2X
		3:
			if current_renderer == "forward_plus":
				vp.use_taa = true
			else:
				vp.msaa_3d = Viewport.MSAA_4X
	var tq := int(g("texture_quality"))
	vp.texture_mipmap_bias = [1.5, 0.75, 0.0, -0.25][clampi(tq, 0, 3)]
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_16X][clampi(tq, 0, 3)]
	vp.use_occlusion_culling = bool(g("occlusion_culling"))
	var sq := clampi(int(g("shadow_quality")), 0, 4)
	if sq > 0:
		RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE[sq], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		[RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][sq])
	RenderingServer.global_shader_parameter_set("gfx_quality", float(shader_quality()))
	_write_renderer_override()
	_apply_audio()
	changed.emit()

## The renderer can only change at startup; we write override.cfg next to the exe.
func _write_renderer_override() -> void:
	if OS.has_feature("editor") or Device.real():
		return
	var want := String(g("renderer"))
	var path := OS.get_executable_path().get_base_dir() + "/override.cfg"
	var cf := ConfigFile.new()
	cf.load(path)
	var cur := String(cf.get_value("rendering", "renderer/rendering_method", "forward_plus"))
	if cur == want and FileAccess.file_exists(path):
		return
	cf.set_value("rendering", "renderer/rendering_method", want)
	cf.save(path)

func renderer_restart_needed() -> bool:
	return not Device.mobile() and String(g("renderer")) != current_renderer

# ------------------------------------------------------------- audio
func _setup_audio_buses() -> void:
	for b in ["Music", "SFX", "Radio", "Voice", "Ambient"]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	# a little reverb/compression for the radio feel inside cars
	var ri := AudioServer.get_bus_index("Radio")
	if AudioServer.get_bus_effect_count(ri) == 0:
		var eq := AudioEffectLowPassFilter.new()
		eq.cutoff_hz = 9000.0
		AudioServer.add_bus_effect(ri, eq)
	var mi := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(mi) == 0:
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(mi, lim)

func _lin(v: float) -> float:
	return linear_to_db(maxf(v, 0.0001))

func _apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, _lin(float(g("vol_master"))))
	var map := {"Music": "vol_music", "SFX": "vol_sfx", "Radio": "vol_radio", "Voice": "vol_voice", "Ambient": "vol_ambient"}
	for b in map.keys():
		var i := AudioServer.get_bus_index(b)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, _lin(float(g(map[b]))))

# ------------------------------------------------------------- input
const ACTIONS := [
	# [action, label, default keys/buttons]
	["move_forward", "Вперёд / газ", [KEY_W, KEY_UP]],
	["move_back", "Назад / тормоз", [KEY_S, KEY_DOWN]],
	["move_left", "Влево", [KEY_A, KEY_LEFT]],
	["move_right", "Вправо", [KEY_D, KEY_RIGHT]],
	["sprint", "Бег / вертолёт вверх", [KEY_SHIFT]],
	["walk", "Шаг (медленно)", [KEY_ALT]],
	["jump", "Прыжок / ручной тормоз", [KEY_SPACE]],
	["crouch", "Присесть / вертолёт вниз", [KEY_C, KEY_CTRL]],
	["enter_vehicle", "Сесть / выйти из транспорта", [KEY_F]],
	["interact", "Действие / разговор", [KEY_E]],
	["attack", "Атака / стрельба", ["mouse_left"]],
	["aim", "Прицел", ["mouse_right"]],
	["reload", "Перезарядка", [KEY_R]],
	["detonate", "Взорвать мины C4", [KEY_G]],
	["weapon_next", "След. оружие", ["mouse_wheel_down", KEY_3]],
	["weapon_prev", "Пред. оружие", ["mouse_wheel_up", KEY_1]],
	["horn", "Сигнал / сирена", [KEY_H]],
	["headlights", "Фары", [KEY_L]],
	["indicator_left", "Поворотник влево", [KEY_Z]],
	["indicator_right", "Поворотник вправо", [KEY_X]],
	["radio_next", "Радио: след. станция", [KEY_PERIOD, KEY_N]],
	["radio_prev", "Радио: пред. станция", [KEY_COMMA]],
	["roll_left", "Крен влево (авиа) / бочка на байке", [KEY_Q]],
	["roll_right", "Крен вправо (авиа) / бочка на байке", [KEY_E]],
	["bike_lean_back", "Байк: наклон назад (вилли, сальто назад)", [KEY_SHIFT]],
	["bike_lean_fwd", "Байк: наклон вперёд (стоппи, сальто вперёд)", [KEY_CTRL, KEY_C]],
	["landing_gear", "Самолёт: шасси", [KEY_G]],
	["flaps", "Самолёт: закрылки", [KEY_Y]],
	["camera_toggle", "Смена камеры", [KEY_V]],
	["look_back", "Взгляд назад", [KEY_B]],
	["phone", "Телефон", [KEY_TAB, KEY_P]],
	["map", "Карта", [KEY_M]],
	["pause", "Пауза / меню", [KEY_ESCAPE]],
	["quicksave", "Быстрое сохранение", [KEY_F5]],
	["mission_start", "Начать миссию / работу", [KEY_E]],
	["chat", "Мультиплеер: чат", [KEY_T]],
	["group", "Мультиплеер: моя группа", [KEY_O]],
	["cancel_job", "Завершить смену на работе", [KEY_J]],
	["gps_cancel", "Отменить маршрут GPS", [KEY_K]],
	["toggle_fps", "Показать FPS", [KEY_F3]],
]

func _make_event(spec: Variant) -> InputEvent:
	if spec is String:
		var mb := InputEventMouseButton.new()
		match spec:
			"mouse_left": mb.button_index = MOUSE_BUTTON_LEFT
			"mouse_right": mb.button_index = MOUSE_BUTTON_RIGHT
			"mouse_middle": mb.button_index = MOUSE_BUTTON_MIDDLE
			"mouse_wheel_up": mb.button_index = MOUSE_BUTTON_WHEEL_UP
			"mouse_wheel_down": mb.button_index = MOUSE_BUTTON_WHEEL_DOWN
		return mb
	var k := InputEventKey.new()
	k.physical_keycode = int(spec)
	return k

func _setup_input_map() -> void:
	var custom: Dictionary = g("bindings")
	for a in ACTIONS:
		var name: String = a[0]
		if not InputMap.has_action(name):
			InputMap.add_action(name, 0.2)
		InputMap.action_erase_events(name)
		var specs: Array = a[2]
		if custom.has(name):
			specs = [custom[name]] + specs.slice(1)
		for s in specs:
			InputMap.action_add_event(name, _make_event(s))
	_add_joy("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_add_joy("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_btn("jump", JOY_BUTTON_A)
	_add_joy_btn("enter_vehicle", JOY_BUTTON_Y)
	_add_joy_btn("interact", JOY_BUTTON_X)
	_add_joy_btn("sprint", JOY_BUTTON_B)
	_add_joy_btn("pause", JOY_BUTTON_START)
	_add_joy_btn("map", JOY_BUTTON_BACK)
	_add_joy_btn("crouch", JOY_BUTTON_LEFT_STICK)
	_add_joy_btn("horn", JOY_BUTTON_RIGHT_STICK)
	_add_joy_btn("bike_lean_back", JOY_BUTTON_LEFT_SHOULDER)
	_add_joy_btn("bike_lean_fwd", JOY_BUTTON_RIGHT_SHOULDER)
	_add_joy("attack", JOY_AXIS_TRIGGER_RIGHT, 1.0)       # (at the wheel the triggers are the pedals, see Player._drive)
	_add_joy("aim", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_joy_btn("reload", JOY_BUTTON_X)
	_add_joy_btn("weapon_next", JOY_BUTTON_DPAD_RIGHT)
	_add_joy_btn("weapon_prev", JOY_BUTTON_DPAD_LEFT)
	_add_joy_btn("camera_toggle", JOY_BUTTON_DPAD_DOWN)
	_add_joy_btn("phone", JOY_BUTTON_DPAD_UP)

func _add_joy(action: String, axis: int, val: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = val
	InputMap.action_add_event(action, e)

func _add_joy_btn(action: String, btn: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = btn
	InputMap.action_add_event(action, e)

func rebind(action: String, ev: InputEvent) -> void:
	var b: Dictionary = data["bindings"]
	if ev is InputEventKey:
		b[action] = int((ev as InputEventKey).physical_keycode)
	elif ev is InputEventMouseButton:
		var names := {MOUSE_BUTTON_LEFT: "mouse_left", MOUSE_BUTTON_RIGHT: "mouse_right", MOUSE_BUTTON_MIDDLE: "mouse_middle",
			MOUSE_BUTTON_WHEEL_UP: "mouse_wheel_up", MOUSE_BUTTON_WHEEL_DOWN: "mouse_wheel_down"}
		var bi := (ev as InputEventMouseButton).button_index
		if names.has(bi):
			b[action] = names[bi]
	data["bindings"] = b
	_setup_input_map()
	save_config()

func reset_bindings() -> void:
	data["bindings"] = {}
	_setup_input_map()
	save_config()

func binding_text(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return OS.get_keycode_string((e as InputEventKey).physical_keycode)
		if e is InputEventMouseButton:
			match (e as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT: return "ЛКМ"
				MOUSE_BUTTON_RIGHT: return "ПКМ"
				MOUSE_BUTTON_MIDDLE: return "СКМ"
				MOUSE_BUTTON_WHEEL_UP: return "Колесо вверх"
				MOUSE_BUTTON_WHEEL_DOWN: return "Колесо вниз"
	return "—"
