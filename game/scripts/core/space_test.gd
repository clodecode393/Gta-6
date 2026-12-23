extends "res://scripts/core/town_test.gd"
## Tests of the space programme: --autotest=space_… ; space_shots takes pictures

const SPACE := ["space_num", "space_fly", "space_orbit", "space_ui", "space_save"]

func _groups() -> Array:
	return SPACE + (["space_shots"] if mode == "space_shots" else [])

func _space_num() -> void:
	_check("none", not Cosmos.has() and Cosmos.worth() == 0 and Cosmos.book().is_empty() and Cosmos.boost("net") == 0.0, "")
	Cosmos.tick(1.0)
	Cosmos.daily()
	Game.money = 1000
	Bank.st()["balance"] = 0
	_check("poor", Cosmos.found("Орион") != "" and not Cosmos.has(), "")
	Game.money = 2000000000
	_ok(Cosmos.found("Орион"))
	_check("start", Cosmos.lv("pad") == 1 and (Cosmos.st()["plans"] as Array).size() == 1 and (Cosmos.st()["orders"] as Array).size() == 4, "")
	var p: Dictionary = Cosmos.st()["plans"][0]
	var pid := int(p["id"])
	_check("too_heavy", Cosmos.can_build(pid, "sat:net") != "", Cosmos.can_build(pid, "sat:net"))
	_check("unknown", Cosmos.can_build(pid, "sat:moon") != "" and Cosmos.can_build(pid, "sat:stat") != "", "")
	_ok(Cosmos.build(pid, "sat:nav"))
	_check("hall_full", Cosmos.build(pid, "sat:met") != "", "")
	var id := int(Cosmos.st()["built"][0]["id"])
	_check("not_ready", Cosmos.roll_out(id) != "", "")
	Cosmos.tick(3.0)
	_ok(Cosmos.roll_out(id))
	var f := Cosmos.start()
	f["ok"] = true
	Cosmos.finish(f)
	_check("in_orbit", Cosmos.sats("nav").size() == 1 and Cosmos.on_pad().is_empty() and int(p["ok"]) == 1, "")
	Cosmos.finish(f)
	_check("once", Cosmos.sats("nav").size() == 1, "")
	var m0 := Game.funds()
	Cosmos.tick(24.0)
	Cosmos.daily()
	_check("earns", Game.funds() - m0 > 20000, str(Game.funds() - m0))
	# an accident: the client keeps the order, the insurance pays
	Cosmos._fill_orders()
	for o: Dictionary in Cosmos.st()["orders"]:
		o["m"] = 0.5
		o["o"] = "low"
	var oid := int(Cosmos.st()["orders"][0]["id"])
	_ok(Cosmos.build(pid, "order:%d" % oid))
	Cosmos.tick(3.0)
	_ok(Cosmos.roll_out(int(Cosmos.st()["built"][0]["id"])))
	var f2 := Cosmos.start()
	f2["ok"] = false
	m0 = Game.funds()
	Cosmos.finish(f2)
	_check("accident", not Cosmos.order(oid).is_empty() and int(Cosmos.order(oid)["b"]) == 0 and Game.funds() > m0, str(Game.funds() - m0))
	_ok(Cosmos.build(pid, "order:%d" % oid))
	Cosmos.tick(3.0)
	_ok(Cosmos.roll_out(int(Cosmos.st()["built"][0]["id"])))
	var f3 := Cosmos.start()
	f3["ok"] = true
	Cosmos.finish(f3)
	_check("order_paid", Cosmos.order(oid).is_empty() and float(Cosmos.co()["day"]["orders"]) > 2000000.0, str(Cosmos.co()["day"]))
	# everything there is
	for k: String in Cosmos.MORDER:
		while Cosmos.lv(k) < 3:
			_ok(Cosmos.upgrade(k))
	_check("full", Cosmos.upgrade("pad") != "" and Cosmos.upkeep() == 78000, str(Cosmos.upkeep()))
	_check("needs_first", Cosmos.study("moon") != "" and Cosmos.study("back") != "", "")
	for t: String in Cosmos.TORDER:
		_ok(Cosmos.study(t))
		_check("busy_" + t, Cosmos.study("hydro") != "", "") if t == "test" else null
		Cosmos.tick(40.0)
	_check("all_known", (Cosmos.st()["tech"] as Array).size() == Cosmos.TORDER.size(), str(Cosmos.st()["tech"]))
	# what a satellite with its rocket costs and how long it takes to pay back
	var worst := 0.0
	var quick := 999.0
	Cosmos.st()["tech"] = ["stat", "moon", "hydro"]
	Cosmos.st()["mods"]["sat"] = 0
	for t2: String in Cosmos.SORDER:
		var best := 1e18
		var with := ""
		for sz in 3:
			for st in [1, 2, 3]:
				for fu: String in Cosmos.FORDER:
					for bo in [0, 2, 4]:
						var d := {"size": sz, "st": st, "fuel": fu, "bo": bo, "ok": 0, "back": 0}
						if Cosmos.lift(d, Cosmos.SATS[t2][1]) >= float(Cosmos.SATS[t2][2]) and Cosmos.cost(d) < best:
							best = Cosmos.cost(d)
							with = "%s %d %s +%d" % [Cosmos.SIZES[sz][0], st, fu, bo]
		var days := (best + Cosmos.sat_price(t2)) / float(Cosmos.SATS[t2][4])
		print("LINE %s: rocket %s %d + %d, %d a day: %.0f days of %d" % [t2, with, int(best), Cosmos.sat_price(t2), int(Cosmos.SATS[t2][4]), days, Cosmos.sat_days(t2)])
		worst = maxf(worst, days / Cosmos.sat_days(t2))
		quick = minf(quick, days)
	_check("satellites_pay", worst < 0.72 and quick > 40.0, "worst %.2f of its life, quickest %.0f days" % [worst, quick])
	# drawings
	_check("no_name", Cosmos.save_plan({"id": 0, "name": " ", "size": 0, "st": 1, "fuel": "kero", "bo": 0, "c1": "ffffff", "c2": "000000"}) != "", "")
	_ok(Cosmos.save_plan({"id": 0, "name": "Титан", "size": 2, "st": 3, "fuel": "hydro", "bo": 4, "c1": "ffffff", "c2": "c1121f"}))
	_check("two_plans", (Cosmos.st()["plans"] as Array).size() == 2, "")
	_ok(Cosmos.drop_plan(int(Cosmos.st()["plans"][1]["id"])))
	_check("last_plan", Cosmos.drop_plan(pid) != "", "")

func _go_there() -> void:
	_quiet()
	Game.money = 2000000000
	FirmTravel.go(w.space.pier(), 0.5, "")
	await _secs(2.5)

func _space_fly() -> void:
	await _go_there()
	_check("on_orion", w.is_there(Cosmos.ID) and w.player.global_position.y > 1.5, str(w.player.global_position))
	_check("base_is_there", not w.space.site.is_empty(), "")
	w.teleport(w.space.at(SpaceWorld.CTRL + Vector3(30, 0.5, 9)), 0.0)
	await _secs(1.0)
	_check("for_sale", _prompt_text().contains("45"), _prompt_text())
	_ok(Cosmos.found("Орион"))
	await _secs(1.0)
	var pid := int(Cosmos.st()["plans"][0]["id"])
	_ok(Cosmos.build(pid, "sat:met"))
	Cosmos.tick(3.0)
	_ok(Cosmos.roll_out(int(Cosmos.st()["built"][0]["id"])))
	await _secs(1.0)
	_check("on_the_pad", is_instance_valid(w.space.stand) and w.space.stand.get_child_count() >= 3, "")
	var pt := w.space.at(SpaceWorld.PAD + Vector3(40, 0.5, 40))
	w.teleport(pt, 0.0)
	await _secs(0.6)
	_check("too_near", w.space.launch() != "" and w.space.fly.is_empty(), w.space.launch())
	w.teleport(w.space.at(SpaceWorld.CTRL + Vector3(30, 0.5, 9)), 0.0)
	await _secs(1.0)
	await _key_use()
	await _secs(0.5)
	_check("button", not w.space.fly.is_empty() and bool(w.space.fly["see"]), _prompt_text())
	if w.space.fly.is_empty():
		return
	w.space.fly["ok"] = true
	await _send_action("camera_toggle")
	await _secs(0.4)
	_check("camera", w.space.cam != null and not w.player.input_enabled, "")
	var up := await _until(func() -> bool: return not w.space.fly.is_empty() and float(w.space.fly["t"]) > 12.0, 30.0)
	_check("rises", up and (w.space.fly["node"] as Node3D).global_position.y > 200.0, "")
	var done := await _until(func() -> bool: return w.space.fly.is_empty(), 60.0)
	_check("orbit", done and Cosmos.sats("met").size() == 1 and w.space.lab.text == "", "")
	_check("camera_back", w.space.cam == null and w.player.input_enabled, "")
	# an accident with a big one, seen from the seashore; then one that nobody watches
	Cosmos.st()["mods"] = {"pad": 3, "hall": 3, "ctrl": 1, "lab": 1, "sat": 1}
	Cosmos.st()["tech"] = ["test", "back"]
	_ok(Cosmos.save_plan({"id": 0, "name": "Титан", "size": 2, "st": 3, "fuel": "gas", "bo": 4, "c1": "1d4ed8", "c2": "f59e0b"}))
	var big := int(Cosmos.st()["plans"][1]["id"])
	for k in 3:
		_ok(Cosmos.build(big, ["sat:tel", "sat:net", "sat:eye"][k]))
	Cosmos.tick(7.0)
	for k2 in 3:
		w.space._cool = 0.0
		_ok(Cosmos.roll_out(int((Cosmos.st()["built"] as Array).filter(func(b: Dictionary) -> bool: return String(b["at"]) == "hall")[0]["id"])))
		await _secs(1.0)
		if k2 == 2:
			w.teleport(Vector3(-1500, 5, 300), 0.0)
			await _secs(1.0)
		_ok(w.space.launch())
		w.space.fly["ok"] = k2 != 0
		w.space.fly["at"] = 9.0
		var seen := bool(w.space.fly["see"])
		_check("seen_%d" % k2, seen == (k2 < 2), "")
		var over := await _until(func() -> bool: return w.space.fly.is_empty(), 70.0)
		_check("over_%d" % k2, over, "")
		if k2 == 1:
			_check("stage_returns", int(Cosmos.plan(big)["back"]) == 1, "")
	_check("two_up", Cosmos.sats().size() == 3, str(Cosmos.sats().size()))
	Game.time_hours = 23.0
	await _secs(2.0)
	_check("lights_pass", w.space._dots.size() == 3, str(w.space._dots.size()))
	await _until(func() -> bool: return w.space.site.is_empty(), 5.0)
	_check("put_away", w.space.site.is_empty(), "")

func _space_orbit() -> void:
	await _go_there()
	_ok(Cosmos.found("Орион"))
	(Cosmos.st()["sats"] as Array).append({"id": 99, "t": "stat", "till": Game.day + 50, "day": Game.day})
	w.teleport(w.space.at(SpaceWorld.CTRL + Vector3(-12, 0.5, 15)), 0.0)
	await _secs(1.2)
	_check("offer", _prompt_text().contains("250"), _prompt_text())
	await _key_use()
	var there := await _until(func() -> bool: return w.interactions.inside != null and not w.interactions.busy(), 8.0)
	await _secs(1.5)
	var q := w.player.global_position - SpaceWorld.ROOM
	_check("aboard", there and absf(q.x) < 2.4 and q.y > -0.5 and q.y < 1.5, str(q))
	w.player.global_position = SpaceWorld.ROOM + Vector3(1.0, 0.2, -1.0)
	await _secs(0.5)
	await _key_use()
	_check("test_done", float(Cosmos.co()["day"]["visits"]) > 50000.0, str(Cosmos.co()["day"]))
	var v0 := float(Cosmos.co()["day"]["visits"])
	await _key_use()
	_check("test_once", float(Cosmos.co()["day"]["visits"]) == v0, "")
	w.player.global_position = SpaceWorld.ROOM + Vector3(0, 0.2, 10.2)
	await _secs(0.5)
	await _key_use()
	var home := await _until(func() -> bool: return w.interactions.inside == null and not w.interactions.busy(), 8.0)
	await _secs(0.8)
	_check("back_on_earth", home and w.is_there(Cosmos.ID), str(w.player.global_position))

func _space_ui() -> void:
	_quiet()
	Game.money = 2000000000
	w.hud.open_phone("firm", "space")
	await _secs(0.4)
	_ok(Cosmos.found("Орион"))
	w.hud.open_phone("firm", "space")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	var me := PhoneSpace.at(ph, w)
	for pg: Array in [["assemble", me.assemble], ["plans", me.plans], ["sats", me.sats], ["orders", me.orders], ["mods", me.mods], ["techs", me.techs]]:
		ph.push("x", pg[1])
		await _secs(0.2)
		_check("page_" + String(pg[0]), ph.body.get_child_count() >= 2, str(ph.body.get_child_count()))
		ph.back()
	me._d = {"id": 0, "name": "Комета", "size": 0, "st": 3, "fuel": "gas", "bo": 2, "c1": "f4f5f7", "c2": "1d4ed8", "ok": 0, "back": 0}
	ph.push("x", me.draw)
	await _secs(0.3)
	_check("constructor", ph.body.get_child_count() > 15, str(ph.body.get_child_count()))
	_ok(Cosmos.save_plan(me._d.duplicate()))
	me._p = int(Cosmos.st()["plans"][1]["id"])
	me._w = "sat:eye"
	ph.push("x", me.assemble)
	await _secs(0.3)
	_ok(Cosmos.build(me._p, me._w))
	ph.push("x", me._one.bind(int(Cosmos.st()["built"][0]["id"])))
	await _secs(0.3)
	w.hud._close_overlay()

func _space_save() -> void:
	Game.money = 2000000000
	_ok(Cosmos.found("Орион"))
	_ok(Cosmos.build(int(Cosmos.st()["plans"][0]["id"]), "sat:nav"))
	(Cosmos.st()["sats"] as Array).append({"id": 99, "t": "com", "till": Game.day + 2, "day": Game.day})
	var bef := [Cosmos.income(), Cosmos.worth(), (Cosmos.st()["orders"] as Array).size()]
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", bef == [Cosmos.income(), Cosmos.worth(), (Cosmos.st()["orders"] as Array).size()], str(bef))
	Cosmos.tick(3.0)
	_ok(Cosmos.roll_out(int(Cosmos.st()["built"][0]["id"])))
	Game.skip_hours(75.0)
	await _secs(0.5)
	_check("days_go_by", Cosmos.sats("com").is_empty() and int(Cosmos.co()["total"]) != 0, str(Cosmos.co()))
	_check("slot", w.try_save(3), "")

func _space_shots() -> void:
	Game.time_hours = 12.5
	Game.life["phone"]["dnd"] = true
	_ok(Cosmos.found("Орион"))
	Cosmos.st()["mods"] = {"pad": 3, "hall": 2, "ctrl": 2, "lab": 2, "sat": 1}
	Cosmos.st()["tech"] = ["test", "back", "hydro", "stat"]
	await _go_there()
	Cosmos.save_plan({"id": 0, "name": "Титан", "size": 1, "st": 3, "fuel": "gas", "bo": 2, "c1": "f4f5f7", "c2": "1d4ed8"})
	var big := int(Cosmos.st()["plans"][1]["id"])
	_ok(Cosmos.build(big, "sat:tel"))
	Cosmos.tick(7.0)
	_ok(Cosmos.roll_out(int(Cosmos.st()["built"][0]["id"])))
	w.teleport(w.space.at(SpaceWorld.CTRL + Vector3(30, 0.5, 14)), 0.0)
	await _secs(2.0)
	var o := w.space.at(Vector3.ZERO)
	if OS.get_environment("PART") != "2":
		await _view("01_base", o + Vector3(-60, 150, 380), o + Vector3(20, 0, -80), 75.0)
		await _view("02_pad", o + SpaceWorld.PAD + Vector3(-60, 16, 95), o + SpaceWorld.PAD + Vector3(0, 26, 0), 70.0)
		await _view("03_ctrl", o + SpaceWorld.CTRL + Vector3(30, 12, 60), o + SpaceWorld.CTRL + Vector3(0, 5, 0), 70.0)
		w.player.visible = false
		_ok(w.space.launch())
		w.space.fly["ok"] = true
		await _send_action("camera_toggle")
		w.space.fly["t"] = -2.0
		for q: Array in [["04_fire", 1.2], ["05_rise", 4.0], ["06_high", 11.0], ["07_boost", 17.0], ["08_stage", 28.0]]:
			await _until(func() -> bool: return w.space.fly.is_empty() or float(w.space.fly["t"]) > float(q[1]), 60.0)
			await _shot(q[0])
	else:
		w.hud.open_phone("firm", "space")
		await _secs(0.8)
		await _shot("10_phone")
		var ph: PhoneUI = w.hud.overlay.get_child(0)
		var me := PhoneSpace.at(ph, w)
		me._d = (Cosmos.st()["plans"][1] as Dictionary).duplicate()
		ph.push("Конструктор", me.draw)
		await _secs(0.8)
		await _shot("11_draw")
		me._p = big
		ph.push("Сборка", me.assemble)
		await _secs(0.8)
		await _shot("12_build")
		w.hud._close_overlay()
		(Cosmos.st()["sats"] as Array).append({"id": 99, "t": "stat", "till": Game.day + 50, "day": Game.day})
		await w.space._visit()
		await _secs(1.5)
		w.player.yaw = 0.0
		await _secs(0.5)
		await _shot("13_station")
		await _view("14_window", SpaceWorld.ROOM + Vector3(0, 1.7, -8), SpaceWorld.ROOM + Vector3(-10, -9, -22), 75.0)
