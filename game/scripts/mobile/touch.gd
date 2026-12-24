class_name Touch
extends RefCounted
## Settings of the touch controls. They belong to the device, not to the account: a file of their own next to the settings.

const DEFAULTS := {
	"steer": "buttons",        # buttons / wheel / tilt
	"size": 1.0,
	"spread": 1.0,
	"opacity": 0.55,
	"cam_sens": 1.0,
	"stick_sens": 1.0,
	"stick_fixed": false,
	"auto_run": true,
	"steer_sens": 1.0,
	"pedal_sens": 1.0,
	"tilt_sens": 1.0,
	"tilt_zero": 0.0,
	"tilt_flip": false,
	"vibration": true,
	"badges": true,
	"input": "auto",           # auto / touch / pad / keys
	"rotate": "landscape",     # landscape / any
	"ui_scale": 1.0,
	"layout": {},              # "context/id" -> [dx, dy, size]: millimetres away from the usual place
}

static var data := {}
static var how := "touch"      # what the player holds in the hands now: touch / pad / keys
static var view: TouchControls = null

static func path() -> String:
	return Settings.config_dir + "/touch.cfg"

static func cfg(k: String) -> Variant:
	if data.is_empty():
		load_cfg()
	return data[k]

static func load_cfg() -> void:
	data = DEFAULTS.duplicate(true)
	var f := ConfigFile.new()
	if f.load(path()) == OK:
		for k: String in DEFAULTS:
			var v: Variant = f.get_value("touch", k, DEFAULTS[k])
			if typeof(v) == typeof(DEFAULTS[k]):
				data[k] = v

static func put(k: String, v: Variant, now := true) -> void:
	cfg(k)
	data[k] = v
	if now:
		save()
	if is_instance_valid(view):
		view.relayout()

static func save() -> void:
	var f := ConfigFile.new()
	for k: String in data:
		f.set_value("touch", k, data[k])
	f.save(path())

static func reset() -> void:
	data = DEFAULTS.duplicate(true)
	save()
	if is_instance_valid(view):
		view.relayout()

## are the buttons on the screen in use (not with a gamepad or a keyboard connected and used)?
static func on() -> bool:
	if not Device.mobile():
		return false
	match String(cfg("input")):
		"touch": return true
		"pad": return Input.get_connected_joypads().is_empty()      # (no pad there: not left without any control)
		"keys": return false
	return how == "touch"

## the mouse pointer: on a touch screen it is neither caught nor hidden
static func capture() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on() else Input.MOUSE_MODE_CAPTURED
