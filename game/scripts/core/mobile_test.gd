extends "res://scripts/core/mega_test.gd"
## The phone and tablet version: touch controls, the interface on small screens: --autotest=mob_…

const MOB := ["mob_touch"]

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
