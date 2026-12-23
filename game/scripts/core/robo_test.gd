extends "res://scripts/core/ski_test.gd"
## Tests of the robot plant: --autotest=robo_…

const ROBO := ["robo_num", "robo_hall", "robo_ui"]

func _groups() -> Array:
	return ROBO + (["robo_shots"] if mode == "robo_shots" else [])

func _robo_num() -> void:
	_check("none", not Robo.has() and Robo.worth() == 0 and Robo.book().is_empty() and Robo.upkeep() == 0 and Robo.help("mats") == 0.0, "")
	Robo.tick(1.0)
	Robo.daily()
	Game.money = 1000
	Bank.st()["balance"] = 0
	_check("poor", Robo.found("Искра") != "" and not Robo.has(), "")
	Game.money = 2000000000
	_ok(Robo.found("Искра"))
	_check("twice", Robo.found("Искра") != "", "")
	Robo.hire(5)
	for k: String in Robo.ORDER:          # does every one of the goods pay?
		Robo.st()["lines"] = []
		_ok(Robo.add_line(k))
		var s := 0.0
		for d in 40:
			s += Robo.rate(Robo.lines()[0]) * (0.95 * float(Robo.GOODS[k][4]) * Robo.index(k, d) - float(Robo.GOODS[k][3])) - 2500.0
		s /= 40.0
		print("LINE %s: %d a day, line back in %d days" % [k, int(s), int(int(Robo.GOODS[k][1]) / s)])
		_check("pays_" + k, s > 0 and int(Robo.GOODS[k][1]) / s < 140.0 and int(Robo.GOODS[k][1]) / s > 30.0, "")
	Robo.st()["lines"] = []
	Robo.st()["paid"] = Robo.PRICE
	for k2: String in ["parts", "engine", "disc", "tyre", "chip", "home"]:
		_ok(Robo.add_line(k2))
	_check("full", Robo.add_line("build") != "", "")
	for i in 6:
		_ok(Robo.better(i))
		_ok(Robo.better(i))
		_check("best_line", Robo.better(i) != "", "") if i == 0 else null
	for j in 3:
		_ok(Robo.better_check())
	for j2 in 2:
		_ok(Robo.better_store())
	_check("best", Robo.better_check() != "" and Robo.better_store() != "", "")
	_check("helps_factory", is_equal_approx(Robo.help("mats"), 0.15) and Works.boost("mats") >= 0.15, str(Robo.help("mats")))
	Robo.st()["auto"] = false
	Robo.tick(12.0)
	_check("stock", Robo.count("tyre") > 100 and Robo.pallets() > 20.0, "%d tyres, %.0f pallets" % [Robo.count("tyre"), Robo.pallets()])
	for h in 200:
		Robo.tick(2.0)
	_check("store_full", Robo.pallets() <= Robo.room() + 0.5, "%.1f of %.0f" % [Robo.pallets(), Robo.room()])
	var m0 := Game.funds()
	var worth := Robo.price("engine") * Robo.count("engine")
	_ok(Robo.sell("engine", 99999))
	_check("sold", absi(Game.funds() - m0 - int(worth)) < 2 and Robo.count("engine") == 0 and Robo.sell("engine", 5) != "", "")
	_check("price_falls", Robo.price("engine") < float(Robo.GOODS["engine"][4]) * Robo.index("engine") * 1.15 , "")
	Robo.st()["stock"] = {}
	Robo.st()["day"] = Robo._zero()
	Robo.st()["sold"] = {}
	Robo.st()["auto"] = true
	for l: Dictionary in Robo.lines():
		l["down"] = 0.0
	for h2 in 48:
		Robo.tick(0.5)
	var d2: Dictionary = Robo.st()["day"]
	var p := int(float(d2["rev"]) - float(d2["mat"]) - float(d2["up"]))
	print("LINE all: %d a day (says %d), paid %d: %d days" % [p, Robo.net(), int(Robo.st()["paid"]), int(Robo.st()["paid"]) / maxi(p, 1)])
	_check("pays_back", p > 0 and int(Robo.st()["paid"]) / p > 40 and int(Robo.st()["paid"]) / p < 160, "")
	var m1 := Game.funds()
	Robo.daily()
	_check("paid_out", Game.funds() - m1 >= p and Game.funds() - m1 < p + 60000,          # (with the bonus of a new level)
		 "%d %d" % [Game.funds() - m1, p])
	# orders
	var o: Dictionary = Robo.offers()[0]
	_check("offers", Robo.offers().size() == 3 and int(o["pay"]) > 0, str(o))
	_ok(Robo.accept(0))
	_check("not_yet", Robo.deliver(0) != "", "")
	Robo.st()["stock"][o["k"]] = float(o["n"]) + 3.0
	var m2 := Game.funds()
	_ok(Robo.deliver(0))
	_check("order_paid", Game.funds() == m2 + int(o["pay"]) and Robo.count(o["k"]) == 3, "")
	_ok(Robo.accept(0))
	var f0 := float(Robo.st()["fame"])
	Game.day += 6
	Robo.daily()
	_check("order_lost", (Robo.st()["orders"] as Array).is_empty() and float(Robo.st()["fame"]) < f0, "")
	_ok(Robo.change(0, "spare"))
	_check("changed", String(Robo.lines()[0]["k"]) == "spare" and Robo.help("fix") > 0.0, "")
	Robo.st()["men"] = 0
	for h3 in 400:
		Robo.tick(1.0)
	var down := 0
	for l2: Dictionary in Robo.lines():
		down += 1 if float(l2["down"]) > 0.0 else 0
	_check("needs_people", down > 0, "%d of 6 down" % down)
	var bef := [Robo.worth(), Robo.lines().size(), int(Robo.pallets()), int(float(Robo.st()["fame"]))]
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", bef == [Robo.worth(), Robo.lines().size(), int(Robo.pallets()), int(float(Robo.st()["fame"]))], str(bef))
	Robo.tick(1.0)

func _plant() -> void:
	_quiet()
	Game.money = 2000000000
	w.teleport(w.robo.door(), 0.0)
	await _secs(2.0)

func _full_plant() -> void:
	_ok(Robo.found("Искра"))
	for k: String in ["parts", "engine", "tyre", "chip", "home"]:
		_ok(Robo.add_line(k))
	_ok(Robo.better(1))
	_ok(Robo.better(3))
	_ok(Robo.better(3))
	_ok(Robo.better_store())
	Robo.hire(4)
	for h in 20:
		Robo.tick(1.0)

func _robo_hall() -> void:
	await _plant()
	var lo := 99.0
	var hi := -99.0
	for x: float in [-26.0, 0.0, 26.0]:
		for z: float in [-23.0, 0.0, 23.0]:
			var y := w.gen.height_at(RoboWorld.SITE.x + x, RoboWorld.SITE.z + z)
			lo = minf(lo, y)
			hi = maxf(hi, y)
	_check("level_ground", hi - lo < 2.6, "%.1f … %.1f" % [lo, hi])
	_check("stands", pl.is_on_floor(), str(pl.global_position))
	var own := Rect2(RoboWorld.SITE.x - 27.0, RoboWorld.SITE.z - 21.0, 53.0, 45.0)
	for id: String in w.gen.plots:
		_check("not_on_plot", not own.intersects(w.gen.plots[id]["rect"]) and not Rect2(UnderWorld.CITY.x - 4.0, UnderWorld.CITY.z - 7.0, 27.0, 14.0).intersects(w.gen.plots[id]["rect"]), id) if own.grow(200.0).intersects(w.gen.plots[id]["rect"]) else null
	_check("for_sale", _prompt_text().contains("5 000 000"), _prompt_text())
	_full_plant()
	await _secs(1.2)
	_check("door", _prompt_text().contains("Войти"), _prompt_text())
	await _key_use()
	await _secs(1.5)
	_check("inside", w.interactions.inside != null and w.robo.root != null and pl.is_on_floor(), str(pl.global_position))
	var a0: float = (w.robo._arms[0][0] as Node3D).rotation.y
	await _secs(0.5)
	_check("arms_move", w.robo._arms.size() == 15 and absf((w.robo._arms[0][0] as Node3D).rotation.y - a0) > 0.01, "")
	pl.global_position = RoboWorld.ORIGIN + Vector3(RoboWorld.X0 - 2.5, 0.1, RoboWorld.line_z(1))
	await _secs(0.4)
	_check("panel", _prompt_text().contains("Линия 2"), _prompt_text())
	await _key_use()
	await _secs(1.2)
	_check("stopped", w.robo.root.is_inside_tree() and not bool(Robo.lines()[1]["on"]) and w.robo.root != null and w.interactions.inside != null and pl.is_on_floor(), "")
	Robo.lines()[1]["on"] = true
	Robo.lines()[1]["down"] = 3.0
	await _secs(1.2)
	_check("broken", _prompt_text().contains("Починить"), _prompt_text())
	await _key_use()
	await _secs(4.2)
	_check("repaired", float(Robo.lines()[1]["down"]) <= 0.0 and pl.input_enabled, "")
	pl.global_position = RoboWorld.ORIGIN + RoboWorld.TABLE + Vector3(0, 0.1, -1.8)
	await _secs(0.4)
	_check("table", _prompt_text().contains("Встать"), _prompt_text())
	await _key_use()
	for i in 3000:
		await get_tree().physics_frame
		var c: Dictionary = w.robo.check
		if c.is_empty():
			if i > 60:
				break
			continue
		if bool(c["bad"]) and not bool(c["out"]) and absf(float(c["x"])) < 0.3:
			w.robo._throw_out()
	_check("all_right", float(Robo.st()["care"]) > 20.0 and w.robo.check.is_empty() and Robo.rejects() < 0.05, "%.1f" % float(Robo.st()["care"]))
	await _key_use()
	await _secs(1.0)
	pl.global_position = RoboWorld.ORIGIN + Vector3(0, 0.1, 3.0)
	await _secs(0.5)
	_check("walked_off", w.robo.check.is_empty(), "")
	pl.global_position = RoboWorld.ORIGIN + Vector3(33.0, 0.1, 0.0)
	await _secs(0.4)
	_check("store", _prompt_text().contains("Склад"), _prompt_text())
	pl.global_position = RoboWorld.ORIGIN + Vector3(-38.0, 0.1, 0.0)
	await _secs(0.4)
	await _key_use()
	await _secs(1.5)
	_check("out", w.interactions.inside == null and w.robo.root == null and pl.global_position.distance_to(w.robo.door()) < 4.0, str(pl.global_position))

func _robo_ui() -> void:
	_quiet()
	Game.money = 2000000000
	w.hud.open_phone("firm", "robo")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("shop_page", ph.body.get_child_count() >= 5, str(ph.body.get_child_count()))
	_full_plant()
	w.hud.open_phone("firm", "robo")
	await _secs(0.4)
	ph = w.hud.overlay.get_child(0)
	_check("page", ph.body.get_child_count() > 22, str(ph.body.get_child_count()))
	var me := PhoneRobo.at(ph, w)
	ph.push("x", me._one.bind(0))
	await _secs(0.2)
	_check("line_page", ph.body.get_child_count() >= 5, str(ph.body.get_child_count()))
	ph.push("x", me._new.bind(0))
	await _secs(0.2)
	_check("goods_page", ph.body.get_child_count() >= 8, str(ph.body.get_child_count()))
	w.hud._close_overlay()

func _robo_shots() -> void:
	Game.time_hours = 12.0
	Game.life["phone"]["dnd"] = true
	await _plant()
	_full_plant()
	await _secs(1.5)
	await _view("00_out", RoboWorld.SITE + Vector3(-52, 16, -26), RoboWorld.SITE + Vector3(0, 4, 0), 70.0)
	await _view("00_out2", RoboWorld.SITE + Vector3(60, 40, 60), RoboWorld.SITE, 75.0)
	await w.robo.go()
	await _secs(1.0)
	var o := RoboWorld.ORIGIN
	await _view("01_hall", o + Vector3(-36, 6.5, 18), o + Vector3(6, 0.5, -4), 75.0)
	await _view("02_line", o + Vector3(-22, 3.2, -8), o + Vector3(-8, 0.9, -3.8), 70.0)
	await _view("03_end", o + Vector3(14, 4.0, 9), o + Vector3(36, 1.5, 0), 70.0)
	pl.global_position = o + RoboWorld.TABLE + Vector3(0, 0.1, -1.8)
	await _secs(0.4)
	await _key_use()
	await _secs(3.6)
	await _shot("04_table")
