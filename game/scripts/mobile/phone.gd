class_name Phone
extends Node
## What only a phone does to a game: a call comes in, the player looks at something else, the screen turns, the keyboard
## covers the lower half, memory runs short, it gets warm. One node for the whole time the program runs.

static var me: Phone = null
var _shift := 0.0
var _away_at := 0
var _slow := 0.0
var _t := 0                 # ms, when it was looked at last
var _n := 0
var _said_memory := false
var away := false

func _ready() -> void:
	name = "Phone"
	me = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	get_tree().quit_on_go_back = false
	turn()

static func world() -> GameWorld:
	return GameWorld.instance if is_instance_valid(GameWorld.instance) and GameWorld.instance.ready_done else null

## which way up the picture may be. Big work tables (drawing a car, a factory) need the width: there it stays lying down
static func turn(wide := false) -> void:
	if not Device.real():
		return
	var any := String(Touch.cfg("rotate")) == "any" and not wide
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR if any else DisplayServer.SCREEN_SENSOR_LANDSCAPE)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED: leave()
		NOTIFICATION_APPLICATION_RESUMED: back()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			if Device.real():
				_pause_game()        # (a call, the notification shade: the car does not drive on)
		NOTIFICATION_WM_GO_BACK_REQUEST: go_back()
		NOTIFICATION_OS_MEMORY_WARNING: short_of_memory()

## the app goes into the background: it may be ended there without another word, so everything is written down first
func leave() -> void:
	if away:
		return
	away = true
	_away_at = Time.get_ticks_msec()
	Settings.save_config()
	Touch.save()
	var w := world()
	if w != null:
		if Touch.view != null:
			Touch.view.drop_all()
		if Net.world != null:
			Net.world.save_progress()
		elif w.can_save():
			w.try_save(0)
		_pause_game()
	AudioServer.set_bus_mute(0, true)

func back() -> void:
	if not away:
		return
	away = false
	AudioServer.set_bus_mute(0, false)
	UIFit.scale_now()
	var w := world()
	if w != null:
		w.hud.arrange()

func _pause_game() -> void:
	var w := world()
	if w != null and Net.world == null and not w.hud.menu_open() and not w.player.cutscene and w.player.input_enabled and w.hud.visible:
		w.hud.open_pause()

## the back button of Android does what Esc does
func go_back() -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.physical_keycode = KEY_ESCAPE
		e.pressed = on
		Input.parse_input_event(e)

func short_of_memory() -> void:
	var w := world()
	if w == null:
		return
	w.interactions.forget_rooms()
	if int(Settings.g("draw_distance")) > 0 or int(Settings.g("vegetation_density")) > 0:
		Settings.data["draw_distance"] = 0
		Settings.data["vegetation_density"] = 0
		Settings.data["texture_quality"] = mini(int(Settings.g("texture_quality")), 1)
		Settings.apply()
	if not _said_memory:
		_said_memory = true
		Game.notify.emit("Устройству не хватает памяти: детализация снижена.", 5.0)

var _touch := {}
var _wide := 0.0

## two fingers apart or together over a menu: what the wheel of the mouse does there (map, workbench, camera)
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			_touch[t.index] = t.position
		else:
			_touch.erase(t.index)
		_wide = 0.0
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		_touch[d.index] = d.position
		if _touch.size() != 2 or Touch.view != null and is_instance_valid(Touch.view) and Touch.view.ctx != "none" and not Touch.view.editing:
			return
		var q: Array = _touch.values()
		var now := maxf((q[0] as Vector2).distance_to(q[1]), 1.0)
		if _wide == 0.0:
			_wide = now
		while now > _wide * 1.07 or now < _wide / 1.07:
			var up := now > _wide
			_wide *= 1.07 if up else 1.0 / 1.07
			var m := InputEventMouseButton.new()
			m.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
			m.position = ((q[0] as Vector2) + (q[1] as Vector2)) * 0.5
			m.global_position = m.position
			m.pressed = true
			get_viewport().push_input(m, true)

func _process(delta: float) -> void:
	_keyboard(delta)
	# by the clock on the wall: below 20 pictures a second the time of the game runs slower than that (three steps of the
	# physics in a picture at most), and a slow phone took itself for a faster one
	_n += 1
	var now := Time.get_ticks_msec()
	if now - _t < 2000:
		return
	var fps := _n * 1000.0 / (now - _t)
	_t = now
	_n = 0
	var w := world()
	var playing := w != null and not get_tree().paused and not w.hud.menu_open()
	if Device.real():
		DisplayServer.screen_set_keep_on(playing)
	# menus and the phone on the screen need no 60 pictures a second: the battery and the hand thank for it
	_warm_t -= 1
	if _warm_t <= 0:
		_warm_t = 5
		_feel()
	var lim := Settings.fps_cap()
	Engine.max_fps = mini(lim, 30) if bool(Settings.g("phone_cool")) and not playing and w != null else lim
	if playing:
		watch(fps)

var _warm_t := 0
var _cooler := 0
var _power: Object = null
var _asked := false
var _said_heat := false

## how warm the device is as the system itself judges it: 0 fine, 1 lightly, 2 warm, 3 and more hot (it slows itself down)
func warmth() -> int:
	var e := OS.get_environment("HEAT")            # (tests on a computer)
	if e != "":
		return int(e)
	if OS.get_name() != "Android" or int(OS.get_version().get_slice(".", 0)) < 10:      # (Android tells it since version 10)
		return 0
	if not _asked:
		_asked = true
		if Engine.has_singleton("AndroidRuntime"):
			var app: Variant = Engine.get_singleton("AndroidRuntime").getApplicationContext()
			if app != null:
				_power = app.getSystemService("power")
	return int(_power.getCurrentThermalStatus()) if _power != null else 0

## warm: a slightly coarser picture; hot: fewer pictures as well, until it has cooled down. Up at once, down after a minute
func _feel() -> void:
	var h := clampi(warmth(), 0, 3) if bool(Settings.g("phone_cool")) else 0
	if h >= Settings.heat:
		_cooler = 0
	elif bool(Settings.g("phone_cool")):
		_cooler += 1
		if _cooler < 6:
			return
		_cooler = 0
	if h == 3 and Settings.heat < 3 and not _said_heat:
		_said_heat = true
		Game.notify.emit("Телефон нагрелся: игра бережёт его, пока он не остынет.", 5.0)
	Settings.set_heat(h)

## „Auto": too slow for half a minute although the picture is as coarse as it may be (a weak or a hot device): one step down
func watch(fps: float) -> void:
	if String(Settings.g("preset")) != "phone_auto":
		return
	var goal := minf(float(Settings.fps_cap()), 60.0) * 0.72
	_slow = _slow + 2.0 if fps < goal and Settings.dyn_scale < 0.85 else maxf(_slow - 1.0, 0.0)
	if _slow >= 30.0:
		_slow = 0.0
		if Settings.phone_down():
			Game.notify.emit("Графика упрощена, чтобы игра шла плавно.", 4.0)

## the line being typed in stays above the keyboard of the screen
func _keyboard(delta: float) -> void:
	var want := 0.0
	var f := get_viewport().gui_get_focus_owner()
	var h := float(DisplayServer.virtual_keyboard_get_height()) if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0.0
	if h > 0.0 and (f is LineEdit or f is TextEdit):
		var view := get_viewport().get_visible_rect().size
		var top := view.y - h * view.y / maxf(float(get_tree().root.size.y), 1.0)
		want = maxf(f.get_global_rect().end.y + _shift + 14.0 - top, 0.0)
	if absf(want - _shift) < 0.5 and want == 0.0 and _shift == 0.0:
		return
	_shift = lerpf(_shift, want, clampf(delta * 14.0, 0.0, 1.0)) if absf(want - _shift) > 0.6 else want
	var l: Node = f if f != null else _last
	_last = l
	while l != null and not l is CanvasLayer:
		l = l.get_parent()
	if l is CanvasLayer:
		(l as CanvasLayer).offset.y = -_shift
	else:
		get_tree().root.canvas_transform.origin.y = -_shift
var _last: Node = null
