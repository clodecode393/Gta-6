extends "res://scripts/core/expo_test.gd"
## Tests of the smart mansion: --autotest=manor_…

const MANOR := ["manor_num", "manor_walk", "manor_ui"]

func _groups() -> Array:
	return MANOR + (["manor_shots"] if mode == "manor_shots" else [])

func _manor_num() -> void:
	_check("none", not Manor.has() and Manor.worth() == 0 and Manor.upkeep() == 0 and Manor.party().is_empty(), "")
	Manor.tick(1.0)
	Manor.daily()
	Game.money = 1000
	Bank.st()["balance"] = 0
	_check("poor", Manor.found("Сосны") != "" and not Manor.has(), "")
	Game.money = 2000000000
	_ok(Manor.found("Сосны"))
	_check("pool_first", Manor.invite(1) != "" and Manor.invite(2) != "", "")
	var c0 := Manor.comfort()
	for p: String in Manor.ORDER:
		_ok(Manor.add(p))
		_check("twice_" + p, Manor.add(p) != "", "")
	_check("comfort", c0 < 25 and Manor.comfort() == 100, "%d -> %d" % [c0, Manor.comfort()])
	_ok(Manor.restyle("loft"))
	_check("same_style", Manor.restyle("loft") != "", "")
	_ok(Manor.invite(2))
	_check("one_party", Manor.invite(0) != "", "")
	_check("greet", Manor.greet(1) and not Manor.greet(1), "")
	var m0 := Game.funds()
	for h in 14:
		Manor.tick(0.5)
	_check("party_over", Manor.party().is_empty() and Game.funds() > m0 + 50000 and Game.funds() < m0 + 200000, str(Game.funds() - m0))
	Game.day += 1
	_ok(Manor.breakfast())
	_check("one_breakfast", Manor.breakfast() != "", "")
	var kept := 0
	for d in 400:
		Manor.daily()
	for l: Dictionary in Manor.st()["log"]:
		kept += 1
	_check("log", kept > 0 and kept <= 8, str(kept))
	var bef := [Manor.worth(), Manor.comfort(), Manor.st()["style"]]
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", bef == [Manor.worth(), Manor.comfort(), Manor.st()["style"]], str(bef))

func _lift_to(what: String) -> void:
	pl.global_position = w.manor.origin() + Vector3(ManorWorld.L - 2.0, 0.1, 0)
	await _secs(0.5)
	_check("lift_" + what, _prompt_text().contains("Лифт"), _prompt_text())
	await _key_use()
	await _secs(0.3)
	for b: Button in w.hud.menu.find_children("*", "Button", true, false):
		if b.text.contains(what):
			b.pressed.emit()
			break
	await _secs(2.0)

func _manor_walk() -> void:
	_quiet()
	Game.money = 2000000000
	var c := w.manor.site()
	w.teleport(c + Vector3(0, 1.0, -36), 0.0)
	await _secs(2.0)
	var lo := 99.0
	var hi := -99.0
	for x: float in [-32.0, 0.0, 32.0]:
		for z: float in [-28.0, 0.0, 28.0]:
			lo = minf(lo, w.gen.height_at(c.x + x, c.z + z))
			hi = maxf(hi, w.gen.height_at(c.x + x, c.z + z))
	_check("level_ground", hi - lo < 3.0, "%.1f … %.1f" % [lo, hi])
	var own := Rect2(c.x - 32.0, c.z - 28.0, 64.0, 56.0)
	for id: String in w.gen.plots:
		_check("not_on_plot", not own.intersects(w.gen.plots[id]["rect"]), id) if own.grow(300.0).intersects(w.gen.plots[id]["rect"]) else null
	_check("gate_shut", w.manor.leaves.size() == 4, str(w.manor.leaves.size()))
	var shut: Vector3 = w.manor.leaves[0]["shut"]
	w.teleport(w.manor.out_pos(Vector3(0, 0.6, -24)), PI)
	await _secs(2.0)
	_check("gate_opens", (w.manor.leaves[0]["node"] as Node3D).position.distance_to(shut) > 2.0, "")
	w.teleport(w.manor.out_pos(Vector3(-4, 0.4, 0.2)), PI)
	await _secs(1.0)
	_check("for_sale", _prompt_text().contains("9 000 000"), _prompt_text())
	_ok(Manor.found("Сосны"))
	for p: String in Manor.ORDER:
		_ok(Manor.add(p))
	for id2: String in ["vesper", "mirado", "skat"]:
		Game.add_owned_vehicle(id2, Color.RED, Color.WHITE)
	await _secs(1.5)
	_check("door", _prompt_text().contains("Войти"), _prompt_text())
	await _key_use()
	await _secs(1.5)
	_check("inside", w.manor.inside() and pl.is_on_floor(), str(pl.global_position))
	Manor.put("light", "party")
	await _secs(1.2)
	_check("light", w.manor.root.is_inside_tree() and (w.manor.kit.lamps[0] as OmniLight3D).light_color.is_equal_approx(Color("ff4fa0")) and pl.is_on_floor(), "")
	pl.global_position = w.manor.origin() + Vector3(10.0, 0.1, 8.0)
	await _secs(0.5)
	_check("film", _prompt_text().contains("фильм"), _prompt_text())
	await _key_use()
	await _secs(1.0)
	_check("watching", pl.ride != null and _prompt_text().contains("Встать"), _prompt_text())
	await _key_use()
	await _secs(0.6)
	_check("up_again", pl.ride == null and w.manor.inside() and pl.is_on_floor(), str(pl.global_position - w.manor.origin()))
	_ok(Manor.invite(1))
	await w.manor._to("home")
	await _secs(0.8)
	_check("guests", w.manor._guests.size() == 9, "")
	pl.global_position = w.manor.origin() + (w.manor._guests[2] as Vector3) + Vector3(0.9, 0.1, 0)
	await _secs(0.5)
	_check("talk", _prompt_text().contains("гост"), _prompt_text())
	await _key_use()
	await _secs(0.3)
	_check("talked", (Manor.party()["talk"] as Array).size() == 1, "")
	await _lift_to("Терраса")
	_check("roof", w.interactions.inside == null and pl.global_position.y > w.manor.out_pos(Vector3.ZERO).y + 6.5 and pl.is_on_floor(), str(pl.global_position))
	w.teleport(w.manor.out_pos(Vector3(-15.5, 7.5, 19.0)), 0.0)
	await _secs(0.8)
	_check("roof_down", _prompt_text().contains("Спуститься"), _prompt_text())
	await _key_use()
	await _secs(1.6)
	await _lift_to("гараж")
	_check("garage", w.manor.inside() and w.manor.floor_ == "garage" and pl.is_on_floor(), str(pl.global_position))
	pl.global_position = w.manor.origin() + w.manor._bay(0) + Vector3(2.2, 0.1, 1.5)
	await _secs(0.5)
	_check("car", _prompt_text().contains("Выехать"), _prompt_text())
	await _key_use()
	await _secs(2.0)
	_check("drives_out", pl.vehicle != null and pl.vehicle.owned_id >= 0 and w.interactions.inside == null, "")
	Input.action_press("move_forward")
	await _secs(3.5)
	Input.action_release("move_forward")
	_check("through_the_gate", pl.global_position.z < c.z - 28.0, str(pl.global_position - c))

func _manor_ui() -> void:
	_quiet()
	Game.money = 2000000000
	w.hud.open_phone("firm", "manor")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("shop_page", ph.body.get_child_count() >= 5, "")
	_ok(Manor.found("Сосны"))
	_ok(Manor.add("cams"))
	w.hud.open_phone("firm", "manor")
	await _secs(0.4)
	ph = w.hud.overlay.get_child(0)
	_check("page", ph.body.get_child_count() > 25, str(ph.body.get_child_count()))
	w.manor.cams()
	await _secs(1.0)
	_check("camera", get_viewport().get_camera_3d() != pl.camera and not w.manor.out.is_empty(), "")
	await _secs(11.0)
	_check("back", get_viewport().get_camera_3d() == pl.camera and pl.input_enabled, "")

func _manor_shots() -> void:
	Game.time_hours = 12.0
	Game.life["phone"]["dnd"] = true
	Game.money = 2000000000
	var c := w.manor.site()
	w.teleport(c + Vector3(0, 1.0, -36), 0.0)
	await _secs(1.5)
	_ok(Manor.found("Сосны"))
	for p: String in Manor.ORDER:
		_ok(Manor.add(p))
	for id2: String in ["vesper", "bmw_m4", "ferrari_f8", "skat", "porsche_911"]:
		Game.add_owned_vehicle(id2, Color.from_hsv(randf(), 0.8, 0.8), Color.WHITE)
	await _secs(1.5)
	await _view("00_out", c + Vector3(-34, 22, -52), c + Vector3(0, 2, 0), 65.0)
	await _view("01_roof", w.manor.out_pos(Vector3(18, 15, -14)), w.manor.out_pos(Vector3(-2, 6, 10)), 70.0)
	await w.manor.enter("home")
	await _secs(1.0)
	var o := w.manor.origin()
	await _view("02_home", o + Vector3(-20, 3.6, 4), o + Vector3(2, 0.6, -4), 80.0)
	_ok(Manor.restyle("loft"))
	Manor.put("light", "warm")
	await _secs(1.2)
	await _view("03_loft", o + Vector3(16, 3.6, -2), o + Vector3(-6, 0.6, -4), 80.0)
	await _view("04_cinema", o + Vector3(17.5, 3.0, 11), o + Vector3(4, 1.6, 7.5), 75.0)
	_ok(Manor.invite(1))
	Manor.put("light", "party")
	await w.manor._to("home")
	await _secs(1.0)
	await _view("05_party", o + Vector3(-20, 3.0, 2), o + Vector3(0, 0.6, -2), 80.0)
	await w.manor._to("garage")
	await _secs(1.0)
	o = w.manor.origin()
	await _view("06_garage", o + Vector3(20, 3.0, 2), o + Vector3(-4, 0.5, -2), 80.0)
	w.manor.leave()
	await _secs(1.0)
	Game.time_hours = 23.0
	await _secs(1.0)
	await _view("07_night", c + Vector3(-14, 12, -44), c + Vector3(4, 2, 0), 65.0)
