extends "res://scripts/core/space_test.gd"
## Tests of the underground city: --autotest=under_…

const UNDER := ["under_num", "under_walk", "under_tunnel", "under_ui"]

func _groups() -> Array:
	return UNDER + (["under_shots"] if mode == "under_shots" else [])

func _all_open() -> void:
	for l: Dictionary in UnderCity.levels():
		l["left"] = minf(float(l["left"]), 0.01)
	if UnderCity.tunnel_dug():
		UnderCity.st()["tunnel"] = 0.01
	UnderCity.tick(0.02)

func _under_num() -> void:
	_check("none", not UnderCity.has() and UnderCity.worth() == 0 and UnderCity.book().is_empty() and UnderCity.upkeep() == 0, "")
	UnderCity.tick(1.0)
	UnderCity.daily()
	Game.money = 1000
	Bank.st()["balance"] = 0
	_check("poor", UnderCity.found("Глубина") != "" and not UnderCity.has(), "")
	Game.money = 2000000000
	_ok(UnderCity.found("Глубина"))
	_ok(UnderCity.dig("live"))
	_check("one_at_a_time", UnderCity.dig("shops") != "", "")
	_all_open()
	for k: String in ["shops", "office", "metro", "garden", "live", "garage", "store"]:
		_ok(UnderCity.dig(k))
		_check("second_metro", UnderCity.dig("metro") != "", "") if k == "metro" else null
		_all_open()
	_check("bottom", UnderCity.dig("live") != "" and UnderCity.levels().size() == 8, "")
	_ok(UnderCity.dig_tunnel())
	_check("one_tunnel", UnderCity.dig_tunnel() != "" and not UnderCity.tunnel_open(), "")
	_all_open()
	_check("tunnel_open", UnderCity.tunnel_open(), "")
	var low := UnderCity.comfort()
	for s: String in UnderCity.SORDER:
		_ok(UnderCity.better(s))
		_ok(UnderCity.better(s))
		_check("best_" + s, UnderCity.better(s) != "", "")
	for h in 60:
		UnderCity.tick(1.0)
	var net := UnderCity.rent() + UnderCity.toll() - UnderCity.upkeep()
	print("LINE all: comfort %d (was %d), full %.2f, rent %d, toll %d, upkeep %d, paid %d: %d days" % [int(UnderCity.comfort()), int(low), UnderCity.fill(), int(UnderCity.rent()), int(UnderCity.toll()), UnderCity.upkeep(), int(UnderCity.st()["paid"]), int(int(UnderCity.st()["paid"]) / net)])
	var days := int(UnderCity.st()["paid"]) / net
	_check("pays_back", days > 70.0 and days < 230.0, "%.0f" % days)
	var m0 := Game.funds()
	UnderCity.daily()
	_check("paid_out", Game.funds() > m0 + 200000, str(Game.funds() - m0))
	_ok(UnderCity.rebuild(7, "live"))
	_check("rebuilt", String(UnderCity.levels()[7]["k"]) == "live" and float(UnderCity.levels()[7]["left"]) > 0.0, "")
	var bef := [UnderCity.worth(), UnderCity.comfort(), UnderCity.levels().size()]
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", bef == [UnderCity.worth(), UnderCity.comfort(), UnderCity.levels().size()] and UnderCity.tunnel_open(), str(bef))

func _there() -> void:
	_quiet()
	Game.money = 2000000000
	_ok(w.city.travel())
	await _secs(1.5)
	w.teleport(w.under.hall_door() + Vector3(9.5, 0, 0), 0.0)
	await _secs(1.5)

func _under_walk() -> void:
	await _there()
	_check("for_sale", _prompt_text().contains("9 000 000"), _prompt_text())
	_ok(UnderCity.found("Глубина"))
	for k: String in ["live", "shops", "office", "store", "garage", "metro", "garden"]:
		_ok(UnderCity.dig(k))
		_all_open()
	UnderCity.st()["fill"] = 0.8
	await _secs(1.0)
	await _key_use()
	await _secs(0.4)
	_check("lift_menu", w.hud.menu_open() and w.hud.menu.items.size() == 8, _prompt_text())
	w.hud.close_menu()
	for i in range(-1, 7):
		await w.under.go(i)
		await _secs(0.8)
		var q := w.player.global_position - UnderWorld.ORIGIN
		var name := "hall" if i < 0 else String(UnderCity.levels()[i]["k"])
		_check("level_" + name, w.interactions.inside != null and w.under.cur == i and absf(q.y) < 0.6 and absf(q.x) < UnderWorld.L, str(q))
		if name == "shops":
			w.player.global_position = UnderWorld.ORIGIN + Vector3(-18.0, 0.2, 6.0)
			await _secs(0.4)
			_check("can_buy", _prompt_text() != "", _prompt_text())
		if name == "metro":
			w.player.global_position = UnderWorld.ORIGIN + Vector3(2.0, 0.2, -2.6)
			await _secs(0.4)
			await _key_use()
			await _secs(0.3)
			_check("trains", w.hud.menu_open() and w.hud.menu.items.size() >= 3, _prompt_text())
			w.hud.close_menu()
	await w.under.leave()
	await _secs(1.0)
	_check("outside", w.interactions.inside == null and w.is_there(OwnCity.ID) and w.player.global_position.distance_to(w.under.hall_door()) < 4.0 and w.under.root == null, str(w.player.global_position))
	await w.under.go(5)
	await _secs(0.5)
	w.under._train()
	(w.hud.menu.items[1]["act"] as Callable).call()
	await _until(func() -> bool: return w.interactions.inside == null and not w.interactions.busy(), 8.0)
	await _secs(1.0)
	_check("in_the_city", Isles.land(w.player.global_position) == "" and w.player.global_position.y > 2.0 and w.player.is_on_floor(), str(w.player.global_position))

func _under_tunnel() -> void:
	await _there()
	_ok(UnderCity.found("Глубина"))
	_ok(UnderCity.dig_tunnel())
	_all_open()
	await _secs(1.2)
	for from: String in ["hope", "city"]:
		var f := w.under.front(from)
		if from == "city":
			await _until(func() -> bool: return not w.interactions.busy(), 4.0)
		var v: Vehicle = w.player.vehicle
		if v == null:
			v = w.spawner.spawn("mirado", (f[0] as Vector3) + Vector3(-6, 0.3, 0), -PI * 0.5, Vehicle.Mode.PARKED)
			v.refuel_full()
			await _enter(v)
			await _secs(0.6)
		else:
			w.under._put_car(v, (f[0] as Vector3) + Vector3(-6, 0.3, 0), -PI * 0.5)
			await _secs(0.6)
		Input.action_press("move_forward")
		var in_ := await _until(func() -> bool: return w.interactions.inside != null and not w.interactions.busy(), 12.0)
		_check("in_" + from, in_ and w.player.vehicle == v, "%s %s" % [v.global_position, w.player.vehicle != null])
		if not in_:
			Input.action_release("move_forward")
			return
		await _secs(1.0)
		var z0 := v.global_position.z
		await _secs(2.0)
		_check("drives_" + from, (v.global_position.z - z0) * (1.0 if from == "hope" else -1.0) > 15.0 and absf(v.global_position.x - UnderWorld.TUBE.x) < 5.0 and absf(v.global_position.y - UnderWorld.TUBE.y) < 2.0, "%s" % (v.global_position - UnderWorld.TUBE))
		w.under._put_car(v, Vector3(v.global_position.x, UnderWorld.TUBE.y + 0.4, UnderWorld.TUBE.z + (UnderWorld.LONG - 40.0 if from == "hope" else 40.0)), v.rotation.y)
		var out := await _until(func() -> bool: return w.interactions.inside == null and not w.interactions.busy(), 14.0)
		Input.action_release("move_forward")
		await _secs(0.8)
		var land := Isles.land(w.player.global_position)
		_check("out_" + from, out and w.player.vehicle == v and land == ("" if from == "hope" else OwnCity.ID) and v.global_position.y > 2.0, "%s %s" % [land, v.global_position])
		v.brake = 1.0
	_check("same_car", w.player.vehicle != null, "")

func _under_ui() -> void:
	_quiet()
	Game.money = 2000000000
	w.hud.open_phone("firm", "under")
	await _secs(0.4)
	_ok(UnderCity.found("Глубина"))
	_ok(UnderCity.dig("live"))
	_all_open()
	w.hud.open_phone("firm", "under")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	var me := PhoneUnder.at(ph, w)
	_check("home", ph.body.get_child_count() > 10, str(ph.body.get_child_count()))
	ph.push("x", me._new)
	await _secs(0.2)
	_check("new", ph.body.get_child_count() == 7, str(ph.body.get_child_count()))
	ph.push("x", me._again.bind(0))
	await _secs(0.2)
	_check("again", ph.body.get_child_count() == 6, str(ph.body.get_child_count()))
	w.hud._close_overlay()

func _under_shots() -> void:
	Game.time_hours = 13.0
	Game.life["phone"]["dnd"] = true
	await _there()
	_ok(UnderCity.found("Глубина"))
	for k: String in ["live", "shops", "office", "store", "garage", "metro", "garden"]:
		_ok(UnderCity.dig(k))
		_all_open()
	_ok(UnderCity.dig_tunnel())
	_all_open()
	for s: String in UnderCity.SORDER:
		_ok(UnderCity.better(s))
	UnderCity.st()["fill"] = 0.8
	await _secs(1.5)
	await _view("00_gate", UnderWorld.HOPE + Vector3(-34, 11, 34), UnderWorld.HOPE + Vector3(4, 2, 8), 70.0)
	for i in range(-1, 7):
		await w.under.go(i)
		await _secs(0.6)
		await _view("%02d_level" % (i + 2), UnderWorld.ORIGIN + Vector3(-34, 3.4, 5.5 if i != 5 else 8.0), UnderWorld.ORIGIN + Vector3(8, 1.0, -2), 75.0)
	await w.under.leave()
	var v := w.spawner.spawn("mirado", w.under.front("hope")[0], -PI * 0.5, Vehicle.Mode.PARKED)
	await _enter(v)
	await w.under._drive_in("hope", v)
	await _secs(1.0)
	await _shot("20_tunnel")
