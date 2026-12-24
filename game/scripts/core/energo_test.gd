extends "res://scripts/core/region_test.gd"
## Tests of the power company: --autotest=energo_…

const ENERGO := ["energo_num", "energo_ui", "energo_walk", "energo_tun", "energo_bridge"]

func _groups() -> Array:
	return ENERGO + ([mode] if mode in ["energo_shots", "energo_shots2", "energo_shots3", "energo_shots4", "energo_diag", "energo_bed"] else [])

func _say(t: String) -> void:
	var a := 0.0
	var f := 1.0
	for q: Dictionary in Energo.plan():
		a += float(q["want"])
		f = minf(f, float(q["fed"]))
	print("LINE %s: net %d, wants %d MWh, worst hour fed %.2f, paid %d" % [t, Energo.net(), int(a), f, int(Energo.st()["paid"])])

func _energo_num() -> void:
	Game.money = 2000000000
	Game.weather = "clear"
	_check("none", not Energo.has() and Energo.own_price() == 1.0 and Energo.city_people() == 0.0 and Energo.worth() == 0 and Energo.build("wind") != "", "")
	_check("name", Energo.found("x") != "", "")
	_ok(Energo.found("Свет"))
	_say("start")
	_check("start_pays", Energo.net() > 0, str(Energo.net()))
	_check("sleeps", Energo.sun(0.0) == 0.0 and Energo.sun(12.0) > 0.99 and Energo.sun(20.0) == 0.0, "")
	# energy is not made out of nothing
	for h in 24:
		var q := Energo.hour(h + 0.5, 1.0, 60.0)
		var inn := float(q["free"]) + float(q["gas"]) + float(q["give"])
		var out := float(q["want"]) * float(q["fed"]) / (1.0 - Energo.loss()) + float(q["take"]) + float(q["spot"])
		if absf(inn - out) > 0.5:
			_check("balance", false, "%d: %.1f in, %.1f out" % [h, inn, out])
	for i in 2:
		_ok(Energo.build("solar"))
	var night := float(Energo.hour(2.0, 1.0, 0.0)["fed"])
	_ok(Energo.join("snow"))
	_ok(Energo.join("port"))
	Energo.hire(20)
	var dry := Energo.hour(20.0, 1.0, 0.0)
	for i in 3:
		_ok(Energo.build("store"))
	var full := Energo.hour(20.0, 1.0, 360.0)
	_check("store_helps", float(full["fed"]) > float(dry["fed"]) and float(full["bank"]) < 360.0, "%.2f %.2f" % [dry["fed"], full["fed"]])
	_ok(Energo.build("gas"))
	_check("gas_helps", float(Energo.hour(20.0, 1.0, 0.0)["fed"]) > float(dry["fed"]) and float(Energo.hour(20.0, 1.0, 0.0)["fuel"]) > 0.0, "")
	Energo.set_gas(false)
	_check("gas_off", float(Energo.hour(20.0, 1.0, 0.0)["gas"]) == 0.0, "")
	Energo.set_gas(true)
	_say("middle")
	while Energo.build("wind") == "":
		pass
	while Energo.build("solar") == "":
		pass
	_ok(Energo.build("gas"))
	while Energo.build("store") == "":
		pass
	_check("limits", Energo.n("wind") == 8 and Energo.n("solar") == 6 and Energo.n("gas") == 2 and Energo.n("store") == 6, str(Energo.st()["n"]))
	_ok(Energo.join("metro"))
	_ok(Energo.join("tropic"))
	_check("no_city", Energo.join("city") != "" and Energo.join("own") != "", "")
	while Energo.better_net() == "":
		pass
	_say("all of it")
	var days := float(Energo.st()["paid"]) / maxf(Energo.net(), 1.0)
	_check("pays_back", days > 40.0 and days < 260.0, "%d days" % int(days))
	Energo.set_tariff(2.0)
	_check("greed", Energo.demand(12.0) < 1.0, "%.1f" % Energo.demand(12.0))
	Energo.set_tariff(1.0)
	# the own city: light without a power station
	_ok(OwnCity.found("Надежда"))
	OwnCity.st()["pop"] = 3000.0
	OwnCity.rev += 1
	var p0 := float(OwnCity.now()["need"]["power"])
	_ok(Energo.join("city"))
	var p1 := float(OwnCity.now()["need"]["power"])
	_check("city_light", p1 > 0.99 and p1 > p0 and Energo.wants("city", 12.0) > 5.0, "%.2f -> %.2f" % [p0, p1])
	Energo.break_line("city")
	_check("city_dark", float(OwnCity.now()["need"]["power"]) < 0.5, "%.2f" % float(OwnCity.now()["need"]["power"]))
	Energo.mend("city")
	# own enterprises pay less
	_ok(Robo.found("Искра"))
	var e0 := Transit.energy()
	_ok(Energo.join("own"))
	_check("own_cheaper", Energo.own_price() < 0.5 and Transit.energy() < e0 and Energo.saves() > 0, "%.2f saves %d" % [Energo.own_price(), Energo.saves()])
	_check("everyone", (Energo.st()["lines"] as Dictionary).size() == 7, "")
	# a month: it lives, breaks, is mended
	seed(5)
	var got := Game.money + int(Bank.balance())
	Energo.st()["men"] = Energo.need_men()
	var breaks := 0
	for d in 30:
		for h2 in 48:
			Game.time_hours = h2 * 0.5
			var b := (Energo.st()["lines"] as Dictionary).values().filter(func(x: float) -> bool: return x > 0.0).size()
			Energo.tick(0.5)
			if (Energo.st()["lines"] as Dictionary).values().filter(func(x: float) -> bool: return x > 0.0).size() > b:
				breaks += 1
		Energo.daily()
		Game.day += 1
	_say("after a month")
	_check("month", int(Energo.st()["total"]) > 0 and float(Energo.st()["cond"]) > 60.0 and float(Energo.st()["fame"]) > 40.0, "total %d, cond %d, fame %d, breakdowns %d, short %s" % [int(Energo.st()["total"]), int(float(Energo.st()["cond"])), int(float(Energo.st()["fame"])), breaks, Energo.st()["last"]])
	print("LINE month: %d breakdowns, earned %d" % [breaks, Game.money + int(Bank.balance()) - got])
	_check("bank_ok", float(Energo.st()["bank"]) >= -0.01 and float(Energo.st()["bank"]) <= 720.01, "")
	# nobody looks after it
	Energo.st()["men"] = 0
	for d2 in 20:
		Energo.tick(24.0)
		Energo.daily()
		Game.day += 1
	_check("neglect", float(Energo.st()["cond"]) < 20.0, "%d" % int(float(Energo.st()["cond"])))
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", Energo.n("wind") == 8 and Energo.joined("tropic") and Energo.net() != 0 and not Hq.companies().filter(func(c: Dictionary) -> bool: return c["page"] == "energo").is_empty(), "")
	_check("alerts", Hq.alerts().any(func(a: Array) -> bool: return a[1] == "energo"), "")
	Hq.tidy({"staff": true})
	_check("director", int(Energo.st()["men"]) >= Energo.need_men(), "")

func _energo_ui() -> void:
	Game.money = 2000000000
	_quiet()
	w.hud.open_phone("firm", "energo")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("offer", ph.body.get_child_count() >= 5, str(ph.body.get_child_count()))
	_ok(Energo.found("Свет"))
	_ok(Energo.build("store"))
	_ok(Energo.build("gas"))
	Energo.break_line("desert")
	ph.refresh()
	await _secs(0.3)
	_check("home", ph.body.get_child_count() >= 30, str(ph.body.get_child_count()))
	Energo.daily()
	ph.refresh()
	await _secs(0.3)
	w.hud._close_overlay()

func _full() -> void:
	Game.money = 2000000000
	Game.weather = "clear"
	_ok(Energo.found("Свет"))
	_ok(OwnCity.found("Надежда"))
	_ok(Robo.found("Искра"))
	for p: String in Energo.PORDER:
		while Energo.build(p) == "":
			pass
	for z: String in Energo.LORDER:
		Energo.join(z)

func _energo_walk() -> void:
	_quiet()
	w.teleport(w.energo.door(), 0.0)
	await _secs(2.0)
	_check("offered", not w.energo.up.is_empty(), "")
	var c := w.energo.at(Vector2(0, 48), 1.2)
	w.teleport(c, 0.0)
	await _secs(1.0)
	_check("desk", _prompt_text().contains("Купить энергопарк") and pl.is_on_floor(), _prompt_text())
	_full()
	await _secs(2.0)
	_check("desk_own", _prompt_text().contains("Управление сетью"), _prompt_text())
	# from the road into the control room on foot
	w.teleport(w.energo.at(Vector2(0, 140), 0.8), 0.0)
	await _secs(1.0)
	pl.yaw = 0.0
	Input.action_press("move_forward")
	for i in 60:
		await _secs(0.5)
		if pl.global_position.z < EnergoWorld.MID.y + 50.0:
			break
	Input.action_release("move_forward")
	_check("walked_in", pl.global_position.z < EnergoWorld.MID.y + 51.0, str(pl.global_position - w.energo.at(Vector2.ZERO)))
	# a car can drive up to the gate
	Energo.break_line("metro")
	await _secs(1.2)
	var i2 := (Energo.st()["lines"] as Dictionary).keys().find("metro")
	w.teleport(w.energo.at(Vector2(-30.0 - i2 * 13.0, 72.6), 1.4), 0.0)
	await _secs(1.0)
	_check("fault", _prompt_text().contains("Починить"), _prompt_text())
	await _key_use()
	await _secs(6.0)
	_check("mended", Energo.down("metro") <= 0.0 and pl.work_anim == "", "")
	Energo.st()["cond"] = 40.0
	w.teleport(w.energo.at(Vector2(-82, -55), 1.0), 0.0)
	await _secs(1.0)
	_check("wash", _prompt_text().contains("Помыть"), _prompt_text())
	await _key_use()
	await _secs(5.0)
	_check("washed", float(Energo.st()["cond"]) > 50.0, "")
	w.teleport(w.energo.at(Vector2(50, -83), 1.0), 0.0)
	await _secs(1.0)
	_check("lift", _prompt_text().contains("гондолу"), _prompt_text())
	await _key_use()
	await _secs(2.0)
	_check("up_there", pl.global_position.y > 55.0 and pl.is_on_floor() and _prompt_text().contains("Спуститься"), "%s %s" % [pl.global_position, _prompt_text()])
	await _key_use()
	await _secs(2.0)
	_check("down_again", pl.global_position.y < 15.0 and pl.is_on_floor(), str(pl.global_position))
	w.teleport(Vector3(0, 5, 0), 0.0)
	await _secs(2.0)
	_check("gone", w.energo.up.is_empty() and w.energo._rotors.is_empty(), "")

func _energo_shots() -> void:
	Game.time_hours = 10.0
	Game.life["phone"]["dnd"] = true
	_quiet()
	_full()
	w.teleport(w.energo.door(), 0.0)
	await _secs(5.0)
	var e := w.energo
	await _view("00_all", e.at(Vector2(10, 200), 60.0), e.at(Vector2(0, 0), 4.0), 75.0)
	await _view("01_gate", e.at(Vector2(4, 128), 4.0), e.at(Vector2(0, 60), 5.0), 75.0)
	await _view("02_sub", e.at(Vector2(-20, 90), 6.0), e.at(Vector2(-80, 64), 3.0), 75.0)
	await _view("03_room", e.at(Vector2(4, 54), 2.6), e.at(Vector2(0, 42), 2.6), 80.0)
	await _view("04_solar", e.at(Vector2(-35, 8), 9.0), e.at(Vector2(-90, -50), 1.0), 75.0)
	await _view("05_top", e.at(Vector2(50, -86), 63.0), e.at(Vector2(-60, 60), 0.0), 75.0)

## the tunnel on the White Mountain: a car drives through it, nothing hangs into the road
func _energo_tun() -> void:
	_quiet()
	var road: PackedVector3Array = w.gen.isles.paths[Ski.ID][0]["pts"]
	w.isle.ensure(road[66])
	w.teleport(road[66] + Vector3(0, 1.5, 6), 0.0)
	await _secs(3.0)
	var v := w.spawner.spawn("bison", road[67] + Vector3(0, 1.2, -2.6), atan2(-(road[68] - road[67]).x, -(road[68] - road[67]).z), Vehicle.Mode.PARKED)
	await _secs(2.0)
	v.refuel_full()
	await _enter(v)
	var far := 0
	var roof := 0
	for i2 in 3000:
		var p := v.global_position
		var k := 0
		var bd := 1e9
		for j in range(60, 90):
			var d := road[j].distance_squared_to(p)
			if d < bd:
				bd = d
				k = j
		far = maxi(far, k)
		if i2 % 30 == 0 and OS.get_environment("TR") != "":
			var hh := w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.8, 0), p + Vector3(0, 0.8, 0) - v.global_basis.z * 5.0, 0xffffffff, [v.get_rid()]))
			print("AT %d k %d %s v %.0f hp %.0f road y %.1f ground %.1f hit %s %s" % [i2, k, p, v.kmh(), v.health, road[k].y, w.gen.surface_at(p.x, p.z), hh.get("collider"), hh.get("position")])
		if far >= 81:
			break
		if i2 % 20 == 0 and p.x < SkiWorld.TX[0] - 6.0 and p.x > SkiWorld.TX[1] + 6.0:
			var h := w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p + Vector3(0, 30.0, 0), 1, [v.get_rid()]))
			roof += 1 if not h.is_empty() and float(h["position"].y) - p.y > 4.0 and float(h["position"].y) - p.y < 8.0 else -5
		var ln := (road[k + 1] - road[k]).normalized()
		var to := road[k + 1] + Vector3(-ln.z, 0, ln.x) * 2.6 - p          # (in one's own lane: there is traffic)
		var e := angle_difference(v.global_rotation.y, atan2(-to.x, -to.z))
		Input.action_press("move_left", clampf(e * 1.8, 0.0, 1.0))
		Input.action_press("move_right", clampf(-e * 1.8, 0.0, 1.0))
		if v.kmh() < 50.0:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		await get_tree().physics_frame
	for a: String in ["move_left", "move_right", "move_forward"]:
		Input.action_release(a)
	_check("through", far >= 81 and v.health > v.max_health * 0.85 and pl.vehicle == v, "point %d, health %.0f of %.0f, at %s" % [far, v.health, v.max_health, v.global_position])
	_check("roof", roof > 20, str(roof))
	pl.exit_vehicle(true)
	# on foot over the top: one does not fall in
	w.teleport(Vector3(-5850, 100, -10559), 0.0)
	await _secs(3.0)
	_check("on_top", pl.is_on_floor() and pl.global_position.y > 84.0, str(pl.global_position))

func _bridge_all() -> void:
	Game.money = 2000000000
	_ok(OwnCity.found("Надежда"))
	_ok(w.city.travel())
	for i in 40:
		await _secs(0.5)
		if w.is_there(OwnCity.ID):
			break
	_coast_all()
	await _secs(2.5)

## over the bridge by car, up the lighthouse, round on the wheel
func _energo_bridge() -> void:
	_quiet()
	await _bridge_all()
	var c := w.coast
	var a: Variant = c._foot()
	var v := w.spawner.spawn("bee", a + Vector3(0, 1.0, -9), PI, Vehicle.Mode.PARKED)
	w.teleport(a + Vector3(3, 1, -9), 0.0)
	await _secs(2.0)
	await _enter(v)
	for i in 2400:
		var e := angle_difference(v.global_rotation.y, PI) + clampf((v.global_position.x - a.x) * 0.03, -0.3, 0.3) * 1.0
		Input.action_press("move_left", clampf(e * 1.8, 0.0, 1.0))
		Input.action_press("move_right", clampf(-e * 1.8, 0.0, 1.0))
		if v.kmh() < 45.0:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		if v.global_position.z > a.z + CoastWorld.SPAN + 8.0:
			break
		await get_tree().physics_frame
	for q: String in ["move_left", "move_right", "move_forward"]:
		Input.action_release(q)
	_check("drove", v.global_position.z > a.z + CoastWorld.SPAN and v.global_position.y > 2.0 and v.health > v.max_health * 0.85, "%s of %s, health %.0f" % [v.global_position, a, v.health])
	pl.exit_vehicle(true)
	w.teleport(c.isle_mid() + Vector3(-14.0, 0.6, 13.0), 0.0)
	await _secs(1.0)
	_check("lamp", _prompt_text().contains("маяк"), _prompt_text())
	await _key_use()
	await _secs(2.0)
	_check("lamp_top", pl.global_position.y > 38.0 and pl.is_on_floor() and _prompt_text().contains("Спуститься"), "%s %s" % [pl.global_position, _prompt_text()])
	await _key_use()
	await _secs(2.0)
	w.teleport(c.isle_mid() + Vector3(12.0, 1.0, 2.6), 0.0)
	await _secs(1.0)
	_check("wheel", _prompt_text() != "" and c.wheel != null, _prompt_text())
	await _key_use()
	await _secs(12.0)
	_check("rides", c.wheel.rider != null and pl.global_position.y > 6.0, str(pl.global_position))
	c.wheel.rider.stop()
	await _secs(1.0)
	_check("off", pl.is_on_floor() and pl.global_position.y < 6.0, str(pl.global_position))

func _energo_shots2() -> void:
	Game.time_hours = 16.0
	Game.life["phone"]["dnd"] = true
	_quiet()
	await _bridge_all()
	var c: Variant = w.coast.isle_mid()
	await _view("00_bridge", c + Vector3(120, 40, -40), c + Vector3(0, 8, -110), 75.0)
	await _view("01_deck", c + Vector3(0, 9, -210), c + Vector3(0, 8, -100), 75.0)
	await _view("02_isle", c + Vector3(30, 26, -70), c + Vector3(0, 10, 0), 75.0)
	var road: PackedVector3Array = w.gen.isles.paths[Ski.ID][0]["pts"]
	w.isle.ensure(road[66])
	w.teleport(road[66] + Vector3(0, 1.5, 6), 0.0)
	await _secs(6.0)
	await _view("03_mouth", road[69] + Vector3(14, 5, -2), road[71] + Vector3(0, 5, 0), 75.0)
	await _view("04_in", road[71] + Vector3(0, 3, 0), road[74] + Vector3(0, 2, 0), 75.0)
	await _view("05_out", Vector3(-5850, 105, -10640), Vector3(-5850, 76, -10550), 80.0)

func _energo_bed() -> void:
	await _secs(1.0)
	for id: String in w.gen.isles.paths:
		var bad := 0
		var worst := 0.0
		var n := 0
		for r: Dictionary in w.gen.isles.paths[id]:
			var road: PackedVector3Array = r["pts"]
			w.isle.ensure(road[0])
			for i in road.size() - 1:
				var l := road[i].distance_to(road[i + 1])
				var d := (road[i + 1] - road[i]).normalized()
				var s := Vector3(-d.z, 0, d.x).normalized()
				var t := 0.0
				while t < l:
					for q: float in [-5.0, -2.5, 0.0, 2.5, 5.0]:
						var p := road[i] + d * t + s * q
						var h := w.gen.surface_at(p.x, p.z) - p.y
						n += 1
						if h > 0.12:
							bad += 1
						if h > worst + 0.15:
							worst = h
							print("LINE %s %s point %d of %d, t %.0f, q %.1f: %.2f m over the road, at %s" % [id, r["name"], i, road.size(), t, q, h, p])
					t += 3.0
		print("LINE == %s: %d of %d points buried, worst %.2f" % [id, bad, n, worst])

func _energo_shots3() -> void:
	Game.time_hours = 13.0
	Game.life["phone"]["dnd"] = true
	_quiet()
	for q: Array in [[Ski.ID, 0, 69], [Ski.ID, 0, 93], ["palma", 0, 45], ["palma", 0, 30], ["fuego", 0, 22], ["fuego", 2, 12]]:
		var road: PackedVector3Array = w.gen.isles.paths[q[0]][q[1]]["pts"]
		w.isle.ensure(road[q[2]])
		w.teleport(road[q[2]] + Vector3(0, 1.5, 0), 0.0)
		await _secs(4.0)
		var d := (road[int(q[2]) + 1] - road[q[2]]).normalized()
		await _view("%s_%d" % [q[0], q[2]], road[q[2]] - d * 12.0 + Vector3(0, 4.5, 0), road[int(q[2]) + 2], 75.0)

func _energo_diag() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for place: Vector2 in [Vector2(-5850, -10450), Vector2(-700, -1500), Vector2(-3240, -160), Vector2(9900, -10900)]:
		w.isle.ensure(Vector3(place.x, 0, place.y))
		w.teleport(Vector3(place.x, w.gen.surface_at(place.x, place.y) + 1.0, place.y), 0.0)
		await _secs(1.5)
		var worst := 0.0
		var other := 0.0
		for i in 300:
			var x := place.x + rng.randf_range(-120, 120)
			var z := place.y + rng.randf_range(-120, 120)
			var y := w.gen.surface_at(x, z)
			var h := w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 1.5, z), Vector3(x, y - 3.0, z), 1))
			if h.is_empty() or absf(float(h["position"].y) - y) > 1.4:
				continue
			worst = maxf(worst, absf(float(h["position"].y) - y))
			other = maxf(other, absf(float(h["position"].y) - w.gen.height_at(x, z)))
		print("LINE %s: collision and surface_at differ %.3f, height_at %.3f" % [place, worst, other])

func _energo_shots4() -> void:
	Game.time_hours = 13.0
	Game.life["phone"]["dnd"] = true
	_quiet()
	var got := 0
	var last := Vector3.INF
	for n in w.gen.nodes.size():
		var p := w.gen.nodes[n]
		if absf(p.x) > 3000.0 or absf(p.z) > 3000.0 or p.y < 14.0 or (w.gen.node_edges[n] as Array).size() < 2 or p.distance_to(last) < 500.0:
			continue
		last = p
		w.teleport(p + Vector3(0, 1.5, 0), 0.0)
		await _secs(3.0)
		var d := w.gen.edge_dir(w.gen.node_edges[n][0], n)
		await _view("%02d_hill" % got, p - d * 14.0 + Vector3(0, 6.5, 0), p + d * 25.0 + Vector3(0, 1.0, 0), 80.0)
		got += 1
		if got >= 6:
			break
