extends "res://scripts/core/mega_test.gd"
## The phone and tablet version: touch controls, the interface on small screens: --autotest=mob_…

const MOB := ["mob_touch", "mob_fly"]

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
