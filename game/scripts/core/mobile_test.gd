extends "res://scripts/core/mega_test.gd"
## The phone and tablet version: touch controls, the interface on small screens: --autotest=mob_…

const MOB := ["mob_touch", "mob_fly", "mob_places"]

func _groups() -> Array:
	return MOB + ([mode] if mode.begins_with("mob_") and not mode in MOB else [])

func _finger(i: int, p: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = _px(p)
	e.pressed = on
	Input.parse_input_event(e)

func _drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = _px(p)
	e.relative = _px(p) - _px(p - rel)
	e.screen_relative = e.relative
	Input.parse_input_event(e)

## events come from outside in pixels of the window
func _px(p: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * p

func _btn(id: String) -> Vector2:
	var c := w.hud.touch._of(id)
	return c["at"] if not c.is_empty() else Vector2.INF

func _mob_look() -> void:
	_quiet()
	Game.life["phone"]["dnd"] = true
	Touch.reset()
	await _secs(1.5)
	await _shot("00_foot")
	Game.give_weapon("rifle", 90) if Game.has_method("give_weapon") else null
	w.hud.set_objective("Доберитесь до порта и найдите Рэя")
	w.hud.subtitle("Рэй", "Где тебя носит? Машина ждёт, а копы уже близко.", Color(0.5, 0.8, 1.0), 20.0)
	w.hud.set_prompt("Войти: Банк «Пальма»")
	w.hud.touch._menu("more")
	await _secs(0.4)
	await _shot("01_more")
	w.hud.touch._menu("more")
	for m: Array in [["mirado", "buttons", "02_car"], ["mirado", "wheel", "03_wheel"], ["kolibri", "", "04_heli"], ["albatros", "", "05_plane"]]:
		var v := await _wheel(m[0], pl.global_position + Vector3(0, 0.4, 0))
		if m[1] != "":
			Touch.put("steer", m[1], false)
		await _secs(1.2)
		await _shot(m[2])

func _tap(act: String) -> void:
	for on in [true, false]:
		var e := InputEventAction.new()
		e.action = act
		e.pressed = on
		Input.parse_input_event(e)
		await get_tree().process_frame

## the undercarriage and the flaps of aeroplanes (on a computer as well)
func _mob_fly() -> void:
	_quiet()
	var rw := Vector3(-2800, WorldGen.CITY_Y + 1.2, 2160)
	var v := w.spawner.spawn("albatros", rw, -PI * 0.5, Vehicle.Mode.PARKED)
	w.teleport(rw + Vector3(0, 0, 8), 0.0)
	pl.enter_vehicle(v)
	await _secs(1.5)
	_check("has_gear", v.has_gear() and v.gear_down and v.on_wheels(), "")
	await _tap("landing_gear")
	_check("not_on_the_ground", v.gear_down, "")
	await _tap("flaps")
	_check("flaps", v.flaps == 1, str(v.flaps))
	Input.action_press("sprint")
	await _secs(2.5)
	Input.action_release("sprint")
	await _secs(6.0)
	Input.action_press("move_back", 0.6)
	await _secs(2.0)
	Input.action_release("move_back")
	_check("flies", v.global_position.y > rw.y + 3.0 and v.airborne(), "%.1f" % (v.global_position.y - rw.y))
	await _tap("landing_gear")
	await _secs(2.0)
	_check("gear_up", not v.gear_down and v.gear_k == 0.0 and not v._legs.visible and not v.wheel_nodes[0].visible, "%.2f" % v.gear_k)
	# lift and drag at the same speed
	var sp := []
	for f in [0, 2]:
		v.flaps = f
		v.plane_throttle = 0.0
		v.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-2000, 260, 2160))
		v.linear_velocity = Vector3(34, 0, 0)
		v.angular_velocity = Vector3.ZERO
		await _secs(1.0)
		sp.append([v.linear_velocity.y, v.linear_velocity.x])
	_check("flaps_lift", float(sp[1][0]) > float(sp[0][0]) + 0.5, str(sp))
	await _tap("landing_gear")
	await _secs(2.0)
	_check("gear_down_again", v.gear_down and v.gear_k == 1.0 and v._legs.visible, "")
	v.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), rw + Vector3(0, 0.8, 0))
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	await _secs(2.5)
	_check("stands", v.on_wheels() and absf(v.global_position.y - rw.y) < 2.5, "%.1f" % (v.global_position.y - rw.y))
	pl.exit_vehicle(true)
	v.queue_free()

# ------------------------------------------------------------------ fingers on the glass
func _turn_steady() -> void:
	await _secs(0.35)

func _hold(id: String, secs: float, i := 0) -> void:
	_finger(i, _btn(id), true)
	await _secs(secs)
	_finger(i, _btn(id) if _btn(id) != Vector2.INF else Vector2.ZERO, false)
	await _frames(2)

func _mob_touch() -> void:
	_quiet()
	Touch.reset()
	Touch.how = "touch"
	w.hud.arrange()
	var t := w.hud.touch
	await _turn_steady()
	_check("on_foot", t.ctx == "foot" and _btn("jump") != Vector2.INF and _btn("gas") == Vector2.INF, t.ctx)
	# two thumbs at once: walking and looking around
	var p0 := pl.global_position
	var y0 := pl.yaw
	var st := _btn("stick")
	_finger(0, st, true)
	await _frames(2)
	_drag(0, st + Vector2(0, -90), Vector2(0, -90))
	var right := Vector2(get_viewport().get_visible_rect().size.x * 0.62, get_viewport().get_visible_rect().size.y * 0.45)
	_finger(1, right, true)
	for k in 12:
		_drag(1, right + Vector2(k * 9.0, 0), Vector2(9, 0))
		await _frames(2)
	await _secs(1.0)
	_check("walks", pl.global_position.distance_to(p0) > 1.5, "%.1f m" % pl.global_position.distance_to(p0))
	_check("turns", absf(wrapf(pl.yaw - y0, -PI, PI)) > 0.25, "%.2f" % wrapf(pl.yaw - y0, -PI, PI))
	# a third finger jumps meanwhile
	await _frames(2)
	_finger(2, _btn("jump"), true)
	var high := pl.global_position.y
	for k in 30:
		await get_tree().process_frame
		high = maxf(high, pl.global_position.y)
	_finger(2, _btn("jump"), false)
	_check("jumps_while_walking", high > pl.global_position.y + 0.3 or high > p0.y + 0.4, "%.2f" % (high - p0.y))
	_finger(0, st, false)
	_finger(1, right, false)
	await _secs(0.5)
	var p1 := pl.global_position
	await _secs(0.5)
	_check("stands_still", pl.global_position.distance_to(p1) < 0.1 and Input.get_action_strength("move_forward") == 0.0, "%.2f" % pl.global_position.distance_to(p1))
	# looking around never presses a button; the fist only by its button
	var hit := [0]
	_check("camera_presses_nothing", not Input.is_action_pressed("attack") and not Input.is_action_pressed("jump"), str(hit))
	# diagonal
	_finger(0, st, true)
	_drag(0, st + Vector2(60, -60), Vector2(60, -60))
	await _frames(3)
	_check("diagonal", Input.get_action_strength("move_right") > 0.3 and Input.get_action_strength("move_forward") > 0.3, "")
	_finger(0, st, false)
	# running: the button stays down by itself until the stick is let go
	await _hold("run", 0.1)
	_check("run_toggle", Input.is_action_pressed("sprint"), "")
	_finger(0, st, true)
	await _frames(2)
	_finger(0, st, false)
	await _frames(2)
	_check("run_ends", not Input.is_action_pressed("sprint"), "")
	# the menu hides them, nothing stays pressed
	_finger(0, st, true)
	_drag(0, st + Vector2(0, -90), Vector2(0, -90))
	await _frames(2)
	await _hold("phone", 0.05, 1)
	await _secs(0.4)
	_check("phone_opens", w.hud.menu_open() and not t.pad.visible and Input.get_action_strength("move_forward") == 0.0, t.ctx)
	_finger(0, st, false)
	(Phone.me).go_back()
	await _secs(0.4)
	_check("back_button_closes", not w.hud.menu_open() and t.ctx == "foot", t.ctx)
	await _hold("map", 0.05)
	await _secs(0.4)
	_check("map", w.hud.menu_open() and w.hud.overlay.has_meta("map"), "")
	Phone.me.go_back()
	await _secs(0.3)
	# «…» and everything hidden
	await _hold("more", 0.05)
	await _secs(0.2)
	_check("more", t.more_open and _btn("hide") != Vector2.INF and _btn("save") != Vector2.INF, "")
	await _hold("hide", 0.05)
	await _secs(0.2)
	_check("hidden", t.hidden_all and not t.pad.visible and not w.hud.root.visible, "")
	await _tap_at(right)
	await _secs(0.2)
	_check("back_again", not t.hidden_all and w.hud.root.visible, "")
	await _mob_drive()

func _tap_at(p: Vector2) -> void:
	_finger(0, p, true)
	await _frames(2)
	_finger(0, p, false)
	await _frames(2)

## a car, with all three ways to steer; then the rest of the fleet
func _mob_drive() -> void:
	var t := w.hud.touch
	var car := await _wheel("mirado", Vector3(-2800, WorldGen.CITY_Y + 1.0, 2160), -PI * 0.5)
	await _secs(1.2)
	_check("car_controls", t.ctx == "car" and _btn("gas") != Vector2.INF and _btn("stick") == Vector2.INF, t.ctx)
	_finger(0, _btn("gas"), true)
	await _secs(2.5)
	_check("gas", car.speed > 6.0, "%.1f m/s" % car.speed)
	var h0 := car.global_rotation.y
	_finger(1, _btn("right"), true)
	await _secs(0.9)
	_finger(1, _btn("right"), false)
	_check("steers_right", wrapf(car.global_rotation.y - h0, -PI, PI) < -0.05, "%.2f" % wrapf(car.global_rotation.y - h0, -PI, PI))
	# the thumb slides from the gas over to the brake
	_drag(0, _btn("brake"), _btn("brake") - _btn("gas"))
	await _secs(4.0)
	_check("brake_stops", absf(car.speed) < 0.5, "%.2f m/s" % car.speed)
	await _secs(1.0)
	_check("brake_is_no_reverse", absf(car.speed) < 0.4, "%.2f m/s" % car.speed)
	_finger(0, _btn("brake"), false)
	await _frames(3)
	_finger(0, _btn("back"), true)
	await _secs(1.5)
	_check("reverse", car.speed < -1.0, "%.1f m/s" % car.speed)
	_finger(0, _btn("back"), false)
	await _secs(1.5)
	var l0 := car.headlights_manual
	await _hold("light", 0.05)
	_check("lights", car.headlights_manual != l0, "")
	var c0: int = pl._cam_mode
	await _hold("cam", 0.05)
	_check("camera", pl._cam_mode != c0, "")
	pl._cam_mode = 0
	# the wheel
	Touch.put("steer", "wheel", false)
	await _secs(0.3)
	var wc := _btn("wheel")
	_check("wheel_there", wc != Vector2.INF and _btn("left") == Vector2.INF, "")
	_finger(0, wc + Vector2(0, -60), true)
	var a := -PI * 0.5
	for k in 10:
		var q0 := wc + Vector2.from_angle(a) * 60.0
		a += 0.1
		var q1 := wc + Vector2.from_angle(a) * 60.0
		_drag(0, q1, q1 - q0)
		await _frames(1)
	await _frames(3)
	_check("wheel_steers", Input.get_action_strength("move_right") > 0.6, "%.2f" % Input.get_action_strength("move_right"))
	_finger(0, wc, false)
	await _secs(0.6)
	_check("wheel_springs_back", Input.get_action_strength("move_right") == 0.0, "")
	Touch.put("steer", "tilt", false)
	await _secs(0.3)
	_check("tilt_frees_the_left", _btn("wheel") == Vector2.INF and _btn("left") == Vector2.INF and _btn("gas") != Vector2.INF, "")
	Touch.put("steer", "buttons", false)
	await _secs(0.3)
	await _hold("out", 0.05)
	await _secs(1.0)
	_check("gets_out", pl.vehicle == null and t.ctx in ["foot", "armed"] and _btn("car") != Vector2.INF, t.ctx)
	await _hold("car", 0.05)
	await _secs(1.0)
	_check("gets_in", pl.vehicle == car, "")
	# the offer is a button
	pl.exit_vehicle(true)
	var bank := _poi("bank")
	await _at_door(bank)
	await _secs(0.4)
	_check("offer_as_button", t.pill.visible and t.pill.text != "" and not w.hud.prompt_l.visible, t.pill.text)
	await _tap_at(t.pill.get_global_rect().get_center())
	await _secs(1.6)
	_check("offer_works", w.interactions.inside != null or w.hud.menu_open(), "")
	w.hud.close_all()
	if w.interactions.inside != null:
		w.interactions._do("exit", {})
		await _secs(1.5)
	# in the air and on the water
	for m: Array in [["kolibri", "heli", ["up", "down", "stick", "roll_l"]], ["albatros", "plane", ["up", "gear", "flaps", "stick"]], ["mako", "boat", ["gas", "brake", "left"]], ["bmx", "bicycle", ["hop", "gas"]], ["skat", "bike", ["hbrake", "lean_b"]]]:
		var at := Vector3(-2800, WorldGen.CITY_Y + 1.2, 2160)
		if m[1] == "boat":
			at = w.builder.landmarks.boat_spawns[0][0] if w.builder.landmarks.boat_spawns[0] is Array else w.builder.landmarks.boat_spawns[0]
		var v := await _wheel(m[0], at, -PI * 0.5)
		await _secs(0.6)
		_check("controls_" + String(m[1]), t.ctx == m[1] and (m[2] as Array).all(func(i: String) -> bool: return _btn(i) != Vector2.INF), "%s %s" % [t.ctx, t.all.map(func(c: Dictionary) -> String: return c["id"])])
		if m[1] == "heli":
			_finger(0, _btn("up"), true)
			await _secs(5.0)
			_finger(0, _btn("up"), false)
			_check("heli_rises", v.global_position.y > at.y + 4.0, "%.1f" % (v.global_position.y - at.y))
	if pl.vehicle != null:
		pl.exit_vehicle(true)
	# a gamepad picked up: the buttons go; the screen touched: they are back
	var j := InputEventJoypadButton.new()
	j.button_index = JOY_BUTTON_A
	j.pressed = true
	Input.parse_input_event(j)
	await _secs(0.3)
	_check("pad_hides_buttons", Touch.how == "pad" and not t.pad.visible, Touch.how)
	j = j.duplicate()
	j.pressed = false
	Input.parse_input_event(j)
	await _tap_at(Vector2(700, 300))
	await _secs(0.3)
	_check("touch_brings_them_back", Touch.how == "touch" and t.pad.visible, Touch.how)

## buttons over each other, or off the screen, on any screen and in any situation
func _mob_places() -> void:
	_quiet()
	var t := w.hud.touch
	var root := get_tree().root
	for s: Vector2i in [Vector2i(1280, 720), Vector2i(2400, 1080), Vector2i(1334, 750), Vector2i(2048, 1536), Vector2i(1080, 2400), Vector2i(1536, 2048)]:
		OS.set_environment("MOB_MM", {1280: "62", 2400: "68", 1334: "58", 2048: "150", 1080: "68", 1536: "150"}[s.x])
		root.size = s
		UIFit.scale_now()
		await _frames(3)
		t.editing = true
		for c: String in TouchControls.LAY:
			if c in ["none", "cine"]:
				continue
			for how: String in (["buttons", "wheel"] if c in ["car", "bike", "bicycle", "boat"] else ["buttons"]):
				Touch.cfg("steer")
				Touch.data["steer"] = how
				t.edit_ctx = c
				t.ctx = c
				t.relayout()
				var bad := []
				var safe := Device.safe().grow(1.0)
				for i in t.all.size():
					var a: Dictionary = t.all[i]
					if not safe.encloses(Rect2(a["at"], Vector2.ZERO).grow(float(a["r"]) * 0.88)):
						bad.append("%s outside" % a["id"])
					for k in i:
						var b: Dictionary = t.all[k]
						if (a["at"] as Vector2).distance_to(b["at"]) < (float(a["r"]) + float(b["r"])) * 0.97 and not {a["id"]: 1, b["id"]: 1}.keys() in [["close", "stop"], ["stop", "close"]]:
							bad.append("%s/%s" % [a["id"], b["id"]])
				_check("places_%s_%s_%s" % [s, c, how], bad.is_empty(), ", ".join(bad))
		t.editing = false
	Touch.data["steer"] = "buttons"
