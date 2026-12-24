class_name Device
extends RefCounted
## What the game runs on. Phones and tablets get touch controls and an interface that fits a small screen.
## On a computer the argument --mobile shows the same thing in a window (for tests); MOB_SAFE="90,0,40,0" (left, top,
## right, bottom in pixels) plays a notch, MOB_MM="68" the height of the screen in millimetres.

static var _m := -1
static var ui_scale := 1.0        # how much larger the whole interface is drawn than on a computer

static func mobile() -> bool:
	if _m < 0:
		_m = 1 if OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--mobile") or testing() else 0
	return _m == 1

static func testing() -> bool:
	return Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--autotest=mob_"))

## a phone or tablet for real (not the window of a test)
static func real() -> bool:
	return OS.has_feature("mobile")

static func _view() -> Vector2:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_visible_rect().size if t != null and t.root != null else Vector2(1280, 720)

static func _pixels() -> Vector2:
	var t := Engine.get_main_loop() as SceneTree
	return Vector2(t.root.size) if t != null and t.root != null else Vector2(1280, 720)

## how high the screen is, in millimetres
static func height_mm() -> float:
	if real():
		var dpi := float(DisplayServer.screen_get_dpi())
		return _pixels().y / maxf(dpi, 72.0) * 25.4
	var e := OS.get_environment("MOB_MM")
	var h := float(e) if e != "" else 68.0
	return h if _pixels().x >= _pixels().y else h * _pixels().y / maxf(_pixels().x, 1.0)

## units of the interface in one millimetre of the screen: a button has to suit a finger, whatever the resolution
static func mm() -> float:
	return clampf(_view().y / maxf(height_mm(), 30.0), 3.0, 16.0)

static func tablet() -> bool:
	return minf(height_mm(), height_mm() * _pixels().x / maxf(_pixels().y, 1.0)) > 95.0

static func portrait() -> bool:
	var p := _pixels()
	return p.y > p.x

## the part of the screen that no notch, rounded corner or system bar covers, in units of the interface
static func safe() -> Rect2:
	var v := _view()
	var px := _pixels()
	var k := v.x / maxf(px.x, 1.0)
	var l := 0.0
	var t := 0.0
	var r := 0.0
	var b := 0.0
	if real():
		var s := DisplayServer.get_display_safe_area()
		if s.size.x > 0 and s.size.y > 0:
			l = maxf(s.position.x, 0.0)
			t = maxf(s.position.y, 0.0)
			r = maxf(px.x - s.end.x, 0.0)
			b = maxf(px.y - s.end.y, 0.0)
	else:
		var e := OS.get_environment("MOB_SAFE").split(",", false)
		if e.size() == 4:
			l = float(e[0]); t = float(e[1]); r = float(e[2]); b = float(e[3])
	# (rounded corners: two millimetres of air are never wrong)
	var air := mm() * 1.6
	l = maxf(l * k, air); r = maxf(r * k, air); t = maxf(t * k, air * 0.5); b = maxf(b * k, air * 0.7)
	return Rect2(l, t, maxf(v.x - l - r, 100.0), maxf(v.y - t - b, 100.0))

static func buzz(ms := 18, strength := 0.35) -> void:
	if real() and bool(Touch.cfg("vibration")):
		Input.vibrate_handheld(ms, strength)
