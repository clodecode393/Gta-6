extends "res://scripts/core/under_test.gd"
## Tests of the ski resort: --autotest=ski_…

const SKI := ["ski_num", "ski_walk", "ski_race", "ski_sky", "ski_road", "ski_ui"]

func _groups() -> Array:
	return SKI + (["ski_shots"] if mode == "ski_shots" else [])

func _whole() -> void:
	for l: String in Ski.LORDER:
		if not (Ski.st()["lifts"] as Array).has(l):
			_ok(Ski.build_lift(l))
	for r: String in Ski.RORDER:
		if not (Ski.st()["runs"] as Array).has(r):
			_ok(Ski.build_run(r))

func _ski_num() -> void:
	_check("none", not Ski.has() and Ski.worth() == 0 and Ski.book().is_empty() and Ski.upkeep() == 0 and Ski.guests() == 0.0, "")
	Ski.tick(1.0)
	Ski.daily()
	Game.money = 1000
	Bank.st()["balance"] = 0
	_check("poor", Ski.found("Склон") != "" and not Ski.has(), "")
	Game.money = 2000000000
	_ok(Ski.found("Склон"))
	_check("twice", Ski.found("Склон") != "" and Ski.build_run("green") != "" and Ski.build_lift("chair") != "", "")
	_check("cup_needs_runs", Ski.hold_cup() != "", "")
	_ok(Ski.build_run("red"))
	_check("red_needs_lift", not Ski.run_open("red"), "")
	var n0 := Ski.net()
	print("LINE start: guests %d, net %d of %d" % [int(Ski.guests()), n0, int(Ski.st()["paid"])])
	_check("start_pays", n0 > 0, str(n0))
	_whole()
	for h: String in Ski.HORDER:
		for i in 3:
			_ok(Ski.build_house(h))
		_check("best_" + h, Ski.build_house(h) != "", "")
	for i2 in 80:
		Ski.tick(1.0)
	var top := 0
	var at := 0
	for f in range(10, 151, 5):
		Ski.set_fee(f)
		if Ski.net() > top:
			top = Ski.net()
			at = f
	Ski.set_fee(at)
	var days := float(Ski.st()["paid"]) / maxf(Ski.net(), 1.0)
	print("LINE all (%s): fee %d, guests %d, tickets %d, houses %d, upkeep %d, paid %d: %.0f days" % [Season.now(), at, int(Ski.guests()), int(Ski.tickets()), int(Ski.houses()), Ski.upkeep(), int(Ski.st()["paid"]), days])
	_check("fee_matters", at > 30 and at < 140, str(at))
	_check("pays_back", days > 70.0 and days < 230.0, "%.0f" % days)
	Game.life["ski"]["day"] = Ski._zero()
	Ski.tick(24.0)
	var m0 := Game.funds()
	Ski.daily()
	_check("paid_out", Game.funds() > m0 + 50000, str(Game.funds() - m0))
	var fame := float(Ski.st()["fame"])
	_ok(Ski.hold_cup())
	_check("cup", Ski.cup_today() and float(Ski.st()["fame"]) >= fame and Ski.hold_cup() != "", "")
	var m1 := Game.funds()
	var d := Ski.done("green", Ski.gold("green") - 1.0)
	_check("gold", int(d["medal"]) == 3 and bool(d["rec"]) and Game.funds() == m1 + 100000, str(d))
	_check("slower", not bool(Ski.done("green", 200.0)["rec"]), "")
	for r: String in Ski.RORDER:
		var w2 := Ski.way(r)
		var up := 0.0
		var steep := 0.0
		var drop := w.gen.surface_at(w2[0].x, w2[0].y) - w.gen.surface_at(w2[w2.size() - 1].x, w2[w2.size() - 1].y)
		for i3 in w2.size() - 1:
			var dy := w.gen.surface_at(w2[i3 + 1].x, w2[i3 + 1].y) - w.gen.surface_at(w2[i3].x, w2[i3].y)
			up = maxf(up, dy / 6.0)
			steep = maxf(steep, -dy / 6.0)
		print("LINE run %s: %d m long, %d m down, steepest %.2f, up %.2f" % [r, int(Ski.length(r)), int(drop), steep, up])
		var prof := ""
		for i4 in range(0, w2.size() - 5, 5):
			prof += "%d " % int((w.gen.surface_at(w2[i4 + 5].x, w2[i4 + 5].y) - w.gen.surface_at(w2[i4].x, w2[i4].y)) / w2[i4].distance_to(w2[i4 + 5]) * -100.0)
		print("LINE slopes %% %s: %s" % [r, prof])
		_check("down_" + r, drop > 40.0 and up < 0.12, "")
	var bef := [Ski.worth(), Ski.open_runs(), Ski.lv("hotel"), int(Ski.guests())]
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", bef == [Ski.worth(), Ski.open_runs(), Ski.lv("hotel"), int(Ski.guests())], str(bef))

func _snowy() -> void:
	_quiet()
	Game.money = 2000000000
	FirmTravel.go(w.ski.pier(), 0.8, "")
	for i in 60:
		await _secs(0.5)
		if w.is_there(Ski.ID) and not w.ski.site.is_empty():
			break
	await _secs(1.0)

func _ski_walk() -> void:
	await _snowy()
	_check("there", w.is_there(Ski.ID), str(pl.global_position))
	_check("white", w.sky.frost and w.sky.snow_cover > 0.95 and not w.sky.tropic, "")
	w.teleport(w.ski.at(SkiWorld.V + Vector2(0, 23), 0.3), 0.0)
	await _secs(1.0)
	_check("for_sale", _prompt_text().contains("15 000 000"), _prompt_text())
	_ok(Ski.found("Склон"))
	_whole()
	for h: String in Ski.HORDER:
		_ok(Ski.build_house(h))
	await _secs(1.2)
	_check("board", _prompt_text().contains("Курорт"), _prompt_text())
	for l: String in Ski.LORDER:
		w.teleport(w.ski.lift_end(l, false) + Vector3(0, 0.3, 0), 0.0)
		await _secs(0.9)
		_check("lift_prompt_" + l, _prompt_text().contains("Подняться"), _prompt_text())
		var y := pl.global_position.y
		await _key_use()
		await _secs(3.0)
		_check("rides_" + l, pl.ride != null and _prompt_text().contains("Вверх"), _prompt_text())
		for i in 70:
			await _secs(1.0)
			if pl.ride == null:
				break
		await _secs(1.0)
		_check("up_" + l, pl.ride == null and pl.global_position.y > y + 60.0 and pl.global_position.distance_to(w.ski.lift_end(l, true)) < 8.0, "%.0f m up" % (pl.global_position.y - y))
	# off the lift half way
	w.teleport(w.ski.lift_end("chair", false) + Vector3(0, 0.3, 0), 0.0)
	await _secs(0.9)
	await _key_use()
	await _secs(12.0)
	await _key_use()
	await _secs(1.5)
	_check("jumped_off", pl.ride == null and absf(pl.global_position.y - w.gen.surface_at(pl.global_position.x, pl.global_position.z)) < 1.5, str(pl.global_position))
	w.teleport(w.ski.at(SkiWorld.V + Vector2(-78, 19), 0.3), 0.0)
	await _secs(0.9)
	_check("hotel", _prompt_text().contains("отел"), _prompt_text())
	w.teleport(w.ski.pier(), 0.0)
	await _secs(0.9)
	_check("boat", _prompt_text().contains("Катер"), _prompt_text())

func _go_run(r: String) -> SkiRun:
	var q := Ski.point(r, 0.0)
	w.teleport(w.ski.at((q[0] as Vector2) - (q[1] as Vector2) * 3.0 - Ski.C, 0.3), 0.0)
	await _secs(0.9)
	if not _prompt_text().contains("Спуск"):
		_check("start_" + r, false, _prompt_text())
		return null
	await _key_use()
	await _secs(0.2)
	return pl.ride as SkiRun

## goes down the run like a player: steers at the next gate, tucks when it is straight
func _drive_down(r: String, most := 220.0) -> Dictionary:
	var s := await _go_run(r)
	if s == null:
		return {}
	var t := 0.0
	var falls := 0
	var was := false
	var miss := 0
	var top := 0.0
	var air := 0.0
	while t < most and pl.ride == s and not s.over():
		var p := Vector2(s.node.global_position.x, s.node.global_position.z)
		var at := float(Ski.at(r, p)[0])
		var aim: Vector2 = Ski.point(r, at + 16.0 + s.v * 0.5)[0]
		if s._next < s.gates.size() and float(s.gates[s._next]["s"]) - at < 45.0:
			aim = s.gates[s._next]["p"]
		var d := aim - p
		var want := atan2(-d.x, -d.y)
		var e := angle_difference(s.yaw, want)
		Input.action_press("move_left", clampf(e * 2.5, 0.0, 1.0))
		Input.action_press("move_right", clampf(-e * 2.5, 0.0, 1.0))
		Input.action_press("move_forward")
		if absf(e) > 0.5 and s.v > 12.0:
			Input.action_press("move_back")
		else:
			Input.action_release("move_back")
		if absf(e) < 0.12:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")
		if s.down > 0.0 and not was:
			falls += 1
		was = s.down > 0.0
		miss = s.missed
		top = maxf(top, s.v)
		air = maxf(air, s.best_air)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	for a: String in ["move_left", "move_right", "move_forward", "move_back", "sprint"]:
		Input.action_release(a)
	await _secs(0.8)
	return {"t": s.t, "falls": falls, "miss": miss, "gates": int(Ski.length(r) / SkiRun.GATE), "top": top * 3.6, "air": air, "end": s.over() and t < most}

func _ski_race() -> void:
	await _snowy()
	_ok(Ski.found("Склон"))
	_whole()
	await _secs(1.2)
	var only := OS.get_environment("RUN")
	for r: String in Ski.RORDER:
		if only != "" and r != only:
			continue
		var q := await _drive_down(r)
		if q.is_empty():
			continue
		print("LINE %s: %.1f s (gold %.0f), top %.0f km/h, air %.1f s, falls %d, missed %d of %d" % [r, q["t"], Ski.gold(r), q["top"], q["air"], q["falls"], q["miss"], q["gates"]])
		_check("down_" + r, bool(q["end"]) and float((Ski.st()["best"] as Dictionary).get(r, 0.0)) > 0.0, str(q))
		_check("fair_" + r, float(q["t"]) < Ski.gold(r) * 1.45 and float(q["t"]) > Ski.gold(r) * 0.75, "%.1f" % q["t"])
		_check("stands_" + r, pl.ride == null and pl.is_on_floor() and pl.body.visible and pl.collision_mask != 0, "")
	# away in the middle of a run
	var s := await _go_run("green")
	await _secs(4.0)
	await _key_use()
	await _secs(1.0)
	_check("quit_run", pl.ride == null and s != null and s.over() and w.ski.ride == null, "")

func _ski_sky() -> void:
	_quiet()
	var home := pl.global_position
	w.sky.set_weather("rain", true)
	await _snowy()
	_check("rain_is_snow", w.sky.weather in ["snow", "blizzard"] and w.sky.snow.emitting, w.sky.weather)
	for i in 40:
		if w.sky._roll() in ["rain", "heavy_rain", "storm", "fog"]:
			_check("never_rain", false, "")
	w.teleport(home, 0.0)
	await _secs(2.0)
	_check("home_again", not w.sky.frost and (Season.now() == "winter" or w.sky.snow_cover < 0.5), "%s %.2f %s" % [Season.now(), w.sky.snow_cover, w.sky.weather])
	_check("site_gone", w.ski.site.is_empty() and w.ski._chairs.is_empty() and w.ski._folk.is_empty(), "")
	var n := 0
	var bad := 0
	for x in range(-7050, -4750, 40):
		for z in range(-10850, -8550, 40):
			var y := w.gen.surface_at(x, z)
			n += 1
			if is_nan(y) or y > 300.0:
				bad += 1
	_check("mountain", bad == 0, "%d of %d" % [bad, n])

## the road round the mountain: a car drives a good part of it, on snow
func _ski_road() -> void:
	await _snowy()
	var road: PackedVector3Array = w.gen.isles.paths[Ski.ID][0]["pts"]
	var steep := 0.0
	var long_ := 0.0
	for i in road.size() - 1:
		var l := Vector2(road[i].x, road[i].z).distance_to(Vector2(road[i + 1].x, road[i + 1].z))
		long_ += l
		steep = maxf(steep, absf(road[i + 1].y - road[i].y) / l)
	print("LINE road %d m, steepest %.2f" % [int(long_), steep])
	_check("road", long_ > 5000.0 and steep < 0.14, "")
	var v := w.spawner.spawn("bison", road[2] + Vector3(0, 1.0, 0), atan2(-(road[3] - road[2]).x, -(road[3] - road[2]).z), Vehicle.Mode.PARKED)
	w.teleport(road[2] + Vector3(4, 1, 4), 0.0)
	await _secs(2.0)
	v.global_position.y = GameWorld.ground_at(road[2] + Vector3(0, 3, 0)) + 0.6
	v.refuel_full()
	await _enter(v)
	var far := 0
	var hp0 := v.health
	for i2 in 3600:
		var p := v.global_position
		var k := 0
		var bd := 1e9
		for j in road.size():
			var d := road[j].distance_squared_to(p)
			if d < bd:
				bd = d
				k = j
		far = maxi(far, k)
		# a point 15 m farther along the road, in one's own lane (aiming farther cuts the bends: into those who come the other way)
		var need := 15.0
		var seg := (k - 1 + road.size()) % road.size()
		var best := 1e9
		for c2: int in [(k - 1 + road.size()) % road.size(), k]:
			var near_ := Geometry3D.get_closest_point_to_segment(p, road[c2], road[(c2 + 1) % road.size()])
			if near_.distance_to(p) < best:
				best = near_.distance_to(p)
				seg = c2
		var from := Geometry3D.get_closest_point_to_segment(p, road[seg], road[(seg + 1) % road.size()])
		while from.distance_to(road[(seg + 1) % road.size()]) < need:
			need -= from.distance_to(road[(seg + 1) % road.size()])
			seg = (seg + 1) % road.size()
			from = road[seg]
		var ln := (road[(seg + 1) % road.size()] - from).normalized()
		var to := from + ln * need + Vector3(-ln.z, 0, ln.x) * 2.4 - p
		var e := angle_difference(v.global_rotation.y, atan2(-to.x, -to.z))
		Input.action_press("move_left", clampf(e * 1.8, 0.0, 1.0))
		Input.action_press("move_right", clampf(-e * 1.8, 0.0, 1.0))
		if OS.get_environment("TR") != "":
			if v.health < hp0 - 1.0:
				print("HIT %d me %s %.1f hp %.0f contacts %s" % [i2, p, v.speed, v.health, v._contacts.map(func(c: Array) -> String: return "%s %s %.1f" % [c[0].model_id, c[0].global_position, c[0].speed] if c[0] is Vehicle else str(c[0]))])
			hp0 = v.health
		# keep one's distance from whoever drives ahead
		var ahead := w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.8, 0), p + Vector3(0, 0.8, 0) - v.global_basis.z * 22.0, Layers.VEHICLE, [v.get_rid()]))
		var car := ahead.get("collider") as Vehicle if not ahead.is_empty() else null
		if car != null and car.speed < v.speed + 1.0:
			Input.action_release("move_forward")
			if v.speed > 1.0:
				Input.action_press("move_back")
			else:
				Input.action_release("move_back")
			if i2 % 120 == 0 and OS.get_environment("TR") != "":
				print("AHEAD %s mode %d %s speed %.1f hp %.0f ai %s stuck %s" % [car.model_id, car.mode, car.global_position, car.speed, car.health, car.ai != null, car.ai._prog_t if car.ai != null else -1.0])
			await get_tree().physics_frame
			continue
		Input.action_release("move_back")
		if v.kmh() < 48.0:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		if i2 % 120 == 0 and OS.get_environment("TR") != "":
			var h := w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.8, 0), p + Vector3(0, 0.8, 0) - v.global_basis.z * 5.0, 0xffffffff, [v.get_rid()]))
			print("AT %d k %d %s v %.0f e %.2f hit %s %s" % [i2, k, p, v.kmh(), e, h.get("collider"), h.get("position")])
		await get_tree().physics_frame
	for a: String in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(a)
	_check("drove", far > 12 and v.health > v.max_health * 0.6 and pl.vehicle == v, "%d of %d points, health %.0f, at %s" % [far, road.size(), v.health, v.global_position])

func _ski_ui() -> void:
	_quiet()
	Game.money = 2000000000
	w.hud.open_phone("firm", "ski")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("shop_page", ph.body.get_child_count() >= 5, str(ph.body.get_child_count()))
	_ok(Ski.found("Склон"))
	w.hud.open_phone("firm", "ski")
	await _secs(0.4)
	ph = w.hud.overlay.get_child(0)
	_check("page", ph.body.get_child_count() > 20, str(ph.body.get_child_count()))
	w.hud._close_overlay()

func _ski_shots() -> void:
	Game.time_hours = 12.0
	Game.life["phone"]["dnd"] = true
	await _snowy()
	_ok(Ski.found("Склон"))
	_whole()
	for h: String in Ski.HORDER:
		_ok(Ski.build_house(h))
		_ok(Ski.build_house(h))
	await _secs(2.0)
	await _view("0a_town", w.ski.at(Vector2(-480, 760), 26.0), w.ski.at(Vector2(-640, 560), 4.0), 75.0)
	await _view("0b_town", w.ski.at(Vector2(-700, 470), 7.0), w.ski.at(Vector2(-600, 640), 2.0), 75.0)
	await _view("00_mountain", w.ski.at(Vector2(260, 860), 60.0), w.ski.at(Vector2(0, 0), 20.0), 75.0)
	await _view("01_village", w.ski.at(SkiWorld.V + Vector2(60, 75), 22.0), w.ski.at(SkiWorld.V + Vector2(-15, -20), 2.0), 70.0)
	await _view("02_runs", w.ski.at(Vector2(0, 640), 9.0), w.ski.at(Vector2(0, 100), 10.0), 70.0)
	await _view("03_top", w.ski.at(Vector2(30, -440), 14.0), w.ski.at(Vector2(0, 100), 0.0), 75.0)
	w.teleport(w.ski.lift_end("gondola", false) + Vector3(0, 0.3, 0), 0.0)
	await _secs(1.0)
	await _key_use()
	await _secs(18.0)
	await _shot("04_lift")
	pl.ride.stop()
	await _secs(0.5)
	for r: String in ["red", "park"]:
		var s := await _go_run(r)
		if s == null:
			continue
		Input.action_press("move_forward")
		var n := 0
		for i in 1500:
			if s.over() or n >= 3:
				break
			var p := Vector2(s.node.global_position.x, s.node.global_position.z)
			var at := float(Ski.at(r, p)[0])
			var d: Vector2 = (Ski.point(r, at + 22.0)[0] as Vector2) - p
			var e := angle_difference(s.yaw, atan2(-d.x, -d.y))
			Input.action_press("move_left", clampf(e * 2.5, 0.0, 1.0))
			Input.action_press("move_right", clampf(-e * 2.5, 0.0, 1.0))
			if at > 100.0 + n * 60.0 and (r == "red" or s.air > 0.25):
				await _shot("1%d_%s" % [n + (0 if r == "red" else 4), r])
				n += 1
			await get_tree().physics_frame
		for a: String in ["move_left", "move_right", "move_forward"]:
			Input.action_release(a)
		if pl.ride != null:
			pl.ride.stop()
		await _secs(0.5)
