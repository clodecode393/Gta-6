extends "res://scripts/core/sky_test.gd"
## Tests of the ships, ports, cruises and the own fleet:
## --autotest=sea_ways | sea_decks | sea_ferry | sea_cruise | sea_fleet | sea_yacht | sea_port | sea_ui | sea_save | sea_shots

const SEA := ["sea_ways", "sea_decks", "sea_ferry", "sea_cruise", "sea_fleet", "sea_yacht"]

func _groups() -> Array:
	return SEA + (["sea_shots"] if mode == "sea_shots" else [])

# ------------------------------------------------------------------ the ways and the timetable
func _stay_clash() -> String:
	var at := {}
	var n := 48.0
	for s: Dictionary in Sea.ships():
		if Sea.kind(s["t"]) == "yacht":
			continue
		var x := n
		while x < n + 24.0 * 5.0:
			var q := Sea.where(s["id"], x)
			if Sea.at_berth(q) and String(q["b"]) != "":
				var k := "%s:%s:%d" % [q["at"], q["b"], roundi(x * 4.0)]
				if at.has(k) and String(at[k]) != String(s["id"]):
					return "%s %s and %s" % [k, at[k], s["id"]]
				at[k] = s["id"]
			x += 0.25
	return ""

func _sea_ways() -> void:
	var t0 := Time.get_ticks_msec()
	var bad := []
	var n := 0
	var worst := 0.0
	for a: String in Sea.PORTS:
		for b: String in Sea.PORTS:
			if a == b:
				continue
			for t: String in ["ferry_xl", "liner", "yacht"]:
				var ba := {"ferry": "F0", "liner": "A1", "yacht": "Y0"}[Sea.kind(t)] as String
				var w := Sea.way(a, ba, b, ba, t)
				n += 1
				var pts: PackedVector2Array = w["pts"]
				var half := float(Sea.TYPES[t]["w"]) * 0.5
				for i in range(0, pts.size(), 3):
					var h := w_h(pts[i])
					if h > -3.6:
						bad.append("%s-%s %s %.0f %.0f h %.1f" % [a, b, t, pts[i].x, pts[i].y, h])
						break
				worst = maxf(worst, half)
				# she turns, she does not jump
				var last := Transform3D()
				var total := Sea.secs(w, Sea.TYPES[t]["v"])
				var x := 0.0
				while x < total:
					var q := Sea.sail(w, Sea.TYPES[t]["v"], x)
					var xf: Transform3D = q["xf"]
					if x > 0.0 and (xf.origin.distance_to(last.origin) > float(Sea.TYPES[t]["v"]) * 1.2 + 1.0 or absf(wrapf(xf.basis.get_euler().y - last.basis.get_euler().y, -PI, PI)) > 0.15):
						bad.append("jump %s-%s %s at %.0f of %.0f: %.1f m %.2f" % [a, b, t, x, total, xf.origin.distance_to(last.origin), wrapf(xf.basis.get_euler().y - last.basis.get_euler().y, -PI, PI)])
						break
					last = xf
					x += 1.0
				var e := Sea.moored(b, ba, t)
				if last.origin.distance_to(e.origin) > 3.0:
					bad.append("end %s-%s %s %.1f" % [a, b, t, last.origin.distance_to(e.origin)])
	_check("ways", bad.is_empty(), "%d ways, %d ms, bad %d: %s" % [n, Time.get_ticks_msec() - t0, bad.size(), "; ".join(bad.slice(0, 12))])
	_check("clash", _stay_clash() == "", _stay_clash())
	for p: String in Sea.PORTS:
		var l := Sea.board(p, 100.0, 24.0)
		_check("board_" + p, l.size() >= (4 if p == "" else 1), "%d departures: %s" % [l.size(), l.slice(0, 6).map(func(c: Dictionary) -> String: return "%s %s %s %.1fh" % [Air.clock(c["t0"]), c["to"], c["ship"], c["dur"]])])
	# a day of the cargo ship
	var g := []
	for i in 96:
		var q2 := Sea.where("g1", 72.0 + i * 0.5)
		g.append("-" if q2.is_empty() else ("B" if Sea.at_berth(q2) else "s"))
	_check("cargo", g.has("B") and g.has("s"), "".join(g))
	_check("time", Time.get_ticks_msec() - t0 < 20000, "%d ms" % (Time.get_ticks_msec() - t0))

func w_h(p: Vector2) -> float:
	return w.gen.height_at(p.x, p.y)

# ------------------------------------------------------------------ the decks: everything can be reached on foot
func _flood(d: ShipDecks, from: Vector3) -> Dictionary:
	var open := [from]
	var seen := {Vector3i((from / 0.5).round()): from}
	var i := 0
	while i < open.size() and i < 60000:
		var p: Vector3 = open[i]
		i += 1
		for v: Vector3 in [Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0), Vector3(0, 0, 0.5), Vector3(0, 0, -0.5)]:
			var q := d.walk.go(p, v)
			var k := Vector3i((q / 0.5).round())
			if not seen.has(k):
				seen[k] = q
				open.append(q)
	return seen

func _near_seen(seen: Dictionary, p: Vector3, r: float) -> bool:
	for q: Vector3 in seen.values():
		if absf(q.y - p.y) < 1.0 and Vector2(q.x - p.x, q.z - p.z).length() < r:
			return true
	return false

func _sea_decks() -> void:
	for t: String in Sea.TYPES:
		if Sea.kind(t) == "cargo":
			continue
		var d := ShipDecks.new(t, Sea.look(Sea.ship("c1")))
		d.locked("all")
		var f := d.walk.floor_at(d.start.x, d.start.y, d.start.z)
		_check(t + "_start", absf(f - d.start.y) < 0.3, "%s floor %.2f, %d boxes" % [d.start, f, d.walk.boxes.size()])
		var seen := _flood(d, d.start)
		var first := seen.size()
		for l: Array in d.levels:
			var p: Vector3 = l[1]
			if not _near_seen(seen, p, 1.2):
				seen.merge(_flood(d, p))
		var lost := []
		for a: Dictionary in d.acts:
			if not _near_seen(seen, a["p"], float(a["r"])):
				lost.append("%s %s" % [a["id"], a["p"]])
		var sl := 0
		for s: Dictionary in d.seats:
			if not _near_seen(seen, s["p"], 1.0):
				sl += 1
				if sl < 6:
					lost.append("seat %s %s" % [s["what"], s["p"]])
		# nobody walks off the ship
		var over := 0
		var ov := Vector3.ZERO
		for q: Vector3 in seen.values():
			if absf(q.x) > float(d.sp["w"]) * 0.5 + 0.6 or absf(q.z) > float(d.sp["l"]) * 0.5 + 1.0:
				over += 1
				ov = q
		_check(t + "_reach", lost.is_empty(), "%d places (%d from the door), %d acts, %d seats, lost %d: %s" % [seen.size(), first, d.acts.size(), d.seats.size(), lost.size(), "; ".join(lost.slice(0, 14))])
		_check(t + "_rails", over == 0, "%d over, %s" % [over, ov])
		var stand := 0
		for c: Dictionary in d.spots:
			if absf(d.walk.floor_at((c["p"] as Vector3).x, (c["p"] as Vector3).y, (c["p"] as Vector3).z) - (c["p"] as Vector3).y) > 0.3:
				stand += 1
		_check(t + "_crew", stand == 0 and d.spots.size() >= 2, "%d of %d stand in the air" % [stand, d.spots.size()])
		d.finish().free()

# ------------------------------------------------------------------ helpers for a voyage
func _ship_there(id: String) -> bool:
	for i in 60:
		w.sea.refresh()
		await _secs(0.25)
		if w.sea.ships.has(id):
			return true
	return false

func _to_hour(n: float) -> void:
	Game.skip_hours(maxf(n - Sea.now(), 0.0))
	await _secs(0.3)

func _aboard(id: String) -> Voyage:
	w.sea.board(id)
	await _secs(1.4)
	return w.sea.voyage

func _sea_ferry() -> void:
	Game.money = 200000
	Game.time_hours = 9.0
	w.sky.set_weather("clear", true)
	w.teleport(Sea.frame("") * Vector3(1540, 4.3, -26.5), 0.0)
	await _secs(1.5)
	_check("port_up", w.sea.kits.has(""), "")
	var pr := w.life.prompt(w.player.global_position, true)
	_check("desk", String(pr.get("text", "")).begins_with("Кассы"), str(pr.get("text", "")))
	w.sea.desk("")
	_check("menu", w.hud.menu_open())
	w.sea.ferries("")
	w.sea.cruises("")
	w.hud.close_menu()
	var c := {}
	for q: Dictionary in Sea.board("", Sea.now(), 30.0):
		if Sea.kind(q["t"]) == "ferry":
			c = q
			break
	var m0 := Game.funds()
	_check("ticket", Sea.buy(c, true) == "" and m0 - Game.funds() == Sea.fare(c, true), "%s, $%d" % [Sea.when(c["t0"]), m0 - Game.funds()])
	await _to_hour(float(c["t0"]) - 0.4)
	_check("ship", await _ship_there(c["ship"]), str(c["ship"]))
	var id := String(c["ship"])
	var n: Ship = w.sea.ships[id]["node"]
	var foot := n.global_transform * n.foot(Sea.quay_side(""), Sea.QUAY_Y)
	var g := GameWorld.ground_at(foot + Vector3(0, 2, 0))
	_check("quay", absf(g - foot.y) < 0.4, "foot %s ground %.2f" % [foot, g])
	# by car up the ramp
	var v := w.spawner.spawn(String(VehicleCatalog.TRAFFIC_COMMON[0]), foot + Sea.frame("").basis.z * -3.0 + Vector3(0, 0.8, 0), 0.0, Vehicle.Mode.PARKED)
	w.teleport(foot + Sea.frame("").basis.z * -6.0, 0.0)
	await _secs(1.0)
	w.player.enter_vehicle(v)
	await _secs(1.2)
	v.global_position = foot + Vector3(0, 0.8, 0) + Sea.frame("").basis.z * -1.0
	await _secs(0.6)
	var pr2 := w.life.prompt(w.player.global_position, false)
	_check("by_car", String(pr2.get("text", "")).begins_with("Заехать"), str(pr2.get("text", "")))
	var y := await _aboard(id)
	_check("aboard", y != null and w.player.ride == y and y.car == v and v.freeze, "")
	if y == null:
		return
	_check("stands", absf(y.decks.walk.floor_at(y.local.x, y.local.y, y.local.z) - y.local.y) < 0.4, str(y.local))
	_check("prompt", String(y.prompt().get("text", "")) != "", str(y.prompt().get("text", "")))
	var p0 := y.local
	Input.action_press("move_forward")
	await _secs(1.0)
	Input.action_release("move_forward")
	_check("walks", y.local.distance_to(p0) > 0.6, "%s -> %s" % [p0, y.local])
	for i in 3:
		y.next_camera()
		await _secs(0.3)
	await _to_hour(float(c["t0"]) + 0.05)
	await _secs(20.0)
	_check("casts_off", not y.docked() and float(y.q["x"]) > 0.0 and n.global_position.distance_to(foot) > 20.0, "%.0f m, v %.1f" % [n.global_position.distance_to(foot), y.q["v"]])
	_check("with_her", w.player.global_position.distance_to(n.global_position) < 80.0 and v.global_position.distance_to(n.global_position) < 80.0)
	y.local = (y.decks.acts.filter(func(a: Dictionary) -> bool: return String(a["id"]) == "desk")[0] as Dictionary)["p"]
	await _secs(4.0)
	_check("people", y._folk.size() >= 2, str(y._folk.size()))
	y.menu()
	w.hud.close_menu()
	await y.sleep_to(float(c["t1"]) + 0.05)
	await _secs(2.0)
	_check("arrived", y.docked() and String(y.q["at"]) == String(c["to"]) and w.isle.ready(c["to"]), str(y.q["at"]))
	y.leave()
	await _secs(2.0)
	_check("ashore", w.sea.voyage == null and w.player.vehicle == v and not v.freeze, "")
	var gy := GameWorld.ground_at(v.global_position + Vector3(0, 2, 0))
	_check("on_pier", v.global_position.y > 1.6 and absf(v.global_position.y - gy) < 1.5 and v.global_position.distance_to(Sea.frame(c["to"]).origin) < 200.0, "%s ground %.2f" % [v.global_position, gy])
	_check("used", String(Sea.tickets()[0]["state"]) == "used" if not Sea.tickets().is_empty() else true)
	# drive to the land
	var to: Vector3 = Sea.frame(c["to"]) * Vector3(0, 2.2, -30.0)
	_check("way_off", (await _follow(v, Sea.frame(c["to"]), [Vector3(clampf((Sea.frame(c["to"]).affine_inverse() * v.global_position).x, -100, 100), 2.2, -7.0), Vector3(0, 2.2, -8.0), Vector3(0, 2.2, -36.0)])) == "" or v.global_position.distance_to(to) < 12.0, str(Sea.frame(c["to"]).affine_inverse() * v.global_position))
	w.player.exit_vehicle(true)
	w.hud.fade(0.0, 0.1)

func _sea_cruise() -> void:
	Game.money = 300000
	Game.time_hours = 8.0
	w.sky.set_weather("clear", true)
	w.teleport(Sea.frame("") * Vector3(1540, 4.3, -26.5), 0.0)
	await _secs(1.0)
	var c := {}
	for q: Dictionary in Sea.board("", Sea.now(), 24.0 * 6.0):
		if String(q["ship"]) == "c1":
			c = q
			break
	_check("found", not c.is_empty())
	var st := Sea.stops(c)
	_check("stops", st.size() == 5 and String(st[4]["port"]) == "", str(st))
	_check("book", Sea.book(c, 2, "sea") == "", str(Sea.tickets()))
	await _to_hour(float(c["t0"]) - 2.0)
	_check("ship", await _ship_there("c1"))
	var n: Ship = w.sea.ships["c1"]["node"]
	var foot := n.global_transform * n.foot(Sea.quay_side(""), Sea.QUAY_Y)
	w.teleport(foot + Vector3(0, 0.3, 0), 0.0)
	await _secs(1.0)
	var pr := w.life.prompt(w.player.global_position, true)
	_check("prompt", String(pr.get("text", "")).begins_with("Подняться"), str(pr.get("text", "")))
	var y := await _aboard("c1")
	_check("aboard", y != null)
	if y == null:
		return
	# everything one can do
	for a: Dictionary in y.decks.acts:
		var aid := String(a["id"])
		if aid in ["desk", "shop", "lift", "bar", "eat", "roulette", "lidobar", "bridge", "shower", "tv"]:
			y.local = a["p"]
			var t := y.prompt()
			y.act(aid)
			await _secs(0.1)
			_check("act_" + aid, not t.is_empty() and (w.hud.menu_open() or aid in ["roulette", "bridge", "shower", "tv"]), str(t.get("text", "")))
			w.hud.close_menu()
	_check("no_casino", y.spin("r", 0, 1) == 0)
	y.act("pool")
	await _secs(0.6)
	_check("swims", y.swim and String(y.prompt()["text"]) == "Выйти из воды")
	y.out_of_pool()
	_check("out", not y.swim and y.decks.walk.floor_at(y.local.x, y.local.y, y.local.z) > y.decks.pool_y - 1.0, str(y.local))
	y.act("slide")
	await _secs(4.0)
	_check("slide", y.swim)
	y.out_of_pool()
	y.to_level(y.decks.levels[1][1])
	await _secs(1.0)
	y.watch()
	_check("show", y.show_t >= 0.0 and not y.seat.is_empty(), str(y.seat))
	await _secs(33.0)
	_check("show_over", y.show_t < 0.0 and y.seat.is_empty(), str(y.local))
	await _to_hour(float(c["t0"]) + 0.1)
	await _secs(1.0)
	_check("at_sea", not y.docked() and String(Sea.tickets()[0]["state"]) == "aboard")
	var m0 := Game.funds()
	_check("wins", y.spin("r", 100, 1) == 200 and Game.funds() == m0 + 100)
	_check("loses", y.spin("7", 100, 3) == 0 and Game.funds() == m0)
	_check("not_his_bed", y.decks.cabs.has("sea"), str(y.decks.cabs.keys()))
	y.bed("suite")
	_check("foreign", not w.hud.menu_open())
	y.bed("sea")
	_check("bed", w.hud.menu_open())
	w.hud.close_menu()
	await y.sleep_to(float(c["t1"]) + 0.1)
	await _secs(1.5)
	_check("first_port", y.docked() and String(y.q["at"]) == String(st[0]["port"]), str(y.q["at"]))
	# ashore and back again
	y.leave()
	await _secs(2.0)
	_check("ashore", w.sea.voyage == null and w.player.global_position.y > 1.5 and w.player.is_on_floor(), str(w.player.global_position))
	_check("still_his", not Sea.ticket_for("c1", Sea.now()).is_empty())
	if Sea.anchored(st[0]["port"], w.sea.ships["c1"]["q"]["b"]):
		_check("launch", w.sea.can_launch(st[0]["port"]))
		w.sea.launch(st[0]["port"])
		await _secs(1.5)
		y = w.sea.voyage
	else:
		y = await _aboard("c1")
	_check("back", y != null)
	if y == null:
		return
	await y.sleep_to(float(st[1]["t"]) + 0.1)
	await _secs(1.0)
	_check("second", String(y.q["at"]) == String(st[1]["port"]) and String(y.t["state"]) == "used", "%s %s" % [y.q["at"], y.t["state"]])
	y.leave()
	await _secs(1.0)
	_check("over", w.sea.voyage == null and w.player.train_car == null and w.player.ride == null)

# ------------------------------------------------------------------ the own company
func _sea_fleet() -> void:
	Game.money = 2000000000
	Game.time_hours = 9.0
	_check("none", not Fleet.founded() and Fleet.buy("ferry", "new") != "" and not Sea.has())
	_check("found", Fleet.found("Южный Крест") == "" and Fleet.founded())
	for t: String in ["ferry", "ferry_xl", "liner_s", "liner"]:
		_check("buy_" + t, Fleet.buy(t, ["new", "used", "lease"][Fleet.fleet().size() % 3]) == "")
	var u: Array = Fleet.fleet()
	var g := []
	for i in 2:
		for a: Array in [["", "aurora"], ["", "fuego"], ["sapphire", "palma"]]:
			g.append("%s %s-%s %d" % [u[i]["t"], a[0], a[1], Fleet.guess(u[i], a)])
	for i2 in [2, 3]:
		g.append("%s %d" % [u[i2]["t"], Fleet.guess(u[i2], ["", "aurora", "palma", "fuego", "sapphire"])])
	print("LINE ", "; ".join(g))
	_check("assign", Fleet.assign(int(u[0]["id"]), ["", "aurora"]) == "" and Fleet.assign(int(u[1]["id"]), ["sapphire", "palma"]) == "" and Fleet.assign(int(u[2]["id"]), ["", "sapphire", "fuego"]) == "" and Fleet.assign(int(u[3]["id"]), ["", "aurora", "palma", "fuego", "sapphire"]) == "")
	_check("one_port", Fleet.assign(int(u[0]["id"]), [""]) != "")
	_check("clash", _stay_clash() == "", _stay_clash())
	_check("on_board", Sea.board("", Sea.now(), 48.0).any(func(c: Dictionary) -> bool: return Fleet.mine(c["ship"])))
	var est := Fleet.estimate()
	var m0 := Game.funds()
	Game.skip_hours(24.0 * 4.0)
	var lg: Array = Fleet.co()["log"]
	_check("books", lg.size() >= 3 and int(lg[0]["n"]) >= 6 and int(lg[0]["pax"]) > 500, str(lg[0]))
	var avg := 0
	for q: Dictionary in lg.slice(0, 3):
		avg += int(q["profit"]) / 3
	_check("near_guess", absf(avg - est) < absf(est) * 0.5 + 60000.0, "estimate %d, real %d, money %+d" % [est, avg, Game.funds() - m0])
	u[0]["cond"] = 40.0
	_check("fix", Fleet.fix_cost(u[0]) > 0 and Fleet.fix(int(u[0]["id"])) == "" and float(u[0]["cond"]) == 100.0)
	Fleet.set_look("hull", "14284f")
	_check("rename", Fleet.rename(int(u[0]["id"]), "Мечта") == "" and String(Sea.ship("m%d" % int(u[0]["id"]))["nm"]) == "Мечта")
	# the owner aboard his own ferry, free of charge
	var id := "m%d" % int(u[0]["id"])
	var c := {}
	for q2: Dictionary in Sea.board("", Sea.now(), 48.0):
		if String(q2["ship"]) == id:
			c = q2
			break
	await _to_hour(float(c["t0"]) - 0.3)
	w.teleport(Sea.frame("") * Vector3(Sea.berth("", c["ba"]).x, 4.4, -12.0), 0.0)
	_check("there", await _ship_there(id))
	var y := await _aboard(id)
	_check("owner", y != null and y.own())
	_check("no_sale", Fleet.sell(int(u[0]["id"])) != "")
	if y != null:
		y.captain()
		y.leave()
		await _secs(1.0)
	var n := Fleet.fleet().size()
	_check("sell", Fleet.sell(int(u[0]["id"])) == "" and Fleet.fleet().size() == n - 1)
	_check("sold_gone", Sea.where(id, Sea.now()).is_empty())
	_check("worth", Fleet.worth() > 1000000 and Fleet.book().size() == 1, str(Fleet.book()))

func _sea_yacht() -> void:
	Game.money = 2000000000
	Game.time_hours = 10.0
	w.sky.set_weather("clear", true)
	for t: String in ["yacht", "yacht_xl"]:
		_check("buy_" + t, Fleet.buy(t, "new") == "")
	for i in 2:
		var y: Dictionary = Fleet.yachts()[i]
		var id := "m%d" % int(y["id"])
		var x := Sea.berth("", y["b"]).x
		w.teleport(Sea.frame("") * Vector3(x, 4.4, -6.0), 0.0)
		_check("there_%d" % i, await _ship_there(id))
		var n: Ship = w.sea.ships[id]["node"]
		w.teleport(n.global_transform * (n.foot(Sea.quay_side(""), Sea.QUAY_Y) + Vector3(0, 0.3, 0)), 0.0)
		await _secs(1.0)
		var pr := w.life.prompt(w.player.global_position, true)
		_check("prompt_%d" % i, String(pr.get("text", "")).begins_with("Подняться"), "%s at %s" % [pr.get("text", ""), w.player.global_position])
		var v := await _aboard(id)
		_check("aboard_%d" % i, v != null)
		if v == null:
			continue
		v.course()
		_check("course_%d" % i, w.hud.menu_open())
		w.hud.close_menu()
		var to := ["aurora", "fuego"][i] as String
		_check("sail_%d" % i, Fleet.sail_to(int(y["id"]), to) == "")
		await _secs(30.0)
		_check("moves_%d" % i, float(v.q["v"]) > 0.5 and w.player.global_position.distance_to(n.global_position) < 60.0, "v %.1f" % v.q["v"])
		await v.sleep_to(float(y["leg"]["t1"]) + 0.05)
		await _secs(1.0)
		_check("came_%d" % i, String(y["at"]) == to and v.docked(), str(y["at"]))
		v.leave()
		await _secs(1.5)
		_check("ashore_%d" % i, w.sea.voyage == null and w.player.global_position.distance_to(Sea.frame(to).origin) < 220.0 and w.player.is_on_floor(), str(w.player.global_position))
	var y0: Dictionary = Fleet.yachts()[0]
	y0["rent"] = true
	Game.skip_hours(maxf(12.0 - Game.time_hours, 0.0) if Game.time_hours < 12.0 else 36.0 - Game.time_hours)
	_check("let_out", Fleet.away(y0) and Sea.where("m%d" % int(y0["id"]), Sea.now()).is_empty())
	Game.skip_hours(20.0)
	_check("rent", int(y0["last"]) > 0, str(y0["last"]))

# ------------------------------------------------------------------ pictures
func _sea_shots() -> void:
	Game.money = 2000000000
	Game.time_hours = float(OS.get_environment("HOUR")) if OS.get_environment("HOUR") != "" else 11.0
	w.sky.set_weather("clear", true)
	w.hud.visible = false
	var only := OS.get_environment("ONLY").split(",", false)
	var want := func(k: String) -> bool: return only.is_empty() or k in only
	if want.call("port"):
		w.teleport(Sea.frame("") * Vector3(1540, 4.4, -26.0), 0.0)
		var f := Sea.frame("")
		for id: String in ["c1", "f1", "f2", "f3"]:
			await _ship_there(id)
		await _secs(2.0)
		w.player.visible = false
		var views := {"port_street": [Vector3(1600, 11, -62), Vector3(1535, 6, -22), 68.0], "port_in": [Vector3(1500, 6.5, -20), Vector3(1545, 5.5, -26), 80.0], "port_desk": [Vector3(1540, 6.2, -31.5), Vector3(1540, 7.0, -22), 75.0], "port_quay": [Vector3(1700, 16, -14), Vector3(1500, 6, 6), 66.0], "port_sea": [Vector3(1560, 40, 190), Vector3(1500, 8, 0), 66.0], "port_cars": [Vector3(1612, 7, -8), Vector3(1650, 5, 12), 70.0]}
		for k: String in views:
			_cam(f * (views[k][0] as Vector3), f * (views[k][1] as Vector3), views[k][2])
			await _secs(2.0)
			await _shot(k)
	if want.call("probe"):
		for q: Array in [[Vector3(2200, 4, 1300), 200.0], [Vector3(880, 4, 2660), 170.0]]:
			var c: Vector3 = q[0]
			w.teleport(c + Vector3(-70, 1, 0), 0.0)
			await _secs(7.0)
			w.player.visible = false
			_cam(c + Vector3(0, q[1], 0.1), c, 70.0)
			await _secs(3.0)
			await _shot("probe_%d" % int(c.x))
			for z in range(-100, 101, 20):
				var row := ""
				for x in range(-160, 60, 20):
					row += "%6.1f" % w.gen.height_at(c.x + x, c.z + z)
				print("P z%+4d " % z, row)
			for e: Dictionary in w.gen.edges:
				var a: Vector3 = w.gen.nodes[e["a"]]
				var b: Vector3 = w.gen.nodes[e["b"]]
				if minf(a.distance_to(c), b.distance_to(c)) < 400.0:
					print("P road ", a, b, e["type"])
	if want.call("pier"):
		var p := OS.get_environment("PORT") if OS.get_environment("PORT") != "" else "aurora"
		var fp := Sea.frame(p)
		w.isle.ensure(fp.origin)
		w.teleport(fp * Vector3(10, 2.5, -8.0), 0.0)
		await _secs(6.0)
		w.player.visible = false
		var v2 := {"pier_top": [Vector3(90, 40, 110), Vector3(0, 3, -20), 66.0], "pier_desk": [Vector3(12, 4.4, -1.0), Vector3(24, 4.0, -12), 75.0], "pier_land": [Vector3(-20, 9, -70), Vector3(10, 3, 0), 66.0]}
		for k2: String in v2:
			_cam(fp * (v2[k2][0] as Vector3), fp * (v2[k2][1] as Vector3), v2[k2][2])
			await _secs(2.0)
			await _shot(k2)
	for t: String in ["liner", "ferry", "yacht", "yacht_xl", "liner_s", "cargo", "ferry_xl"]:
		if want.call(t):
			await _ship_shots(t)

func _ship_shots(t: String) -> void:
	var look := {"name": "Атлантида Круиз", "hull": "f5f6f8", "line": "14284f", "funnel": "c62828", "trim": "cream", "logo": {"shape": "circle", "sign": "wave", "text": "", "c1": "14284f", "c2": "ffffff"}}
	if t == "ferry":
		look.merge({"line": "0f766e", "funnel": "f9c22e"}, true)
	w.teleport(Vector3(1500, 4.4, 2684), 0.0)
	while not Ship.ready_for(t, look):
		await _secs(0.1)
	var n := Ship.create(t, look, "Атлантида")
	w.add_child(n)
	n.global_position = Vector3(1500, 0, 3400)
	n.rotation.y = PI * 0.5
	n.set_speed(9.0)
	Ship.win_mat().set_shader_parameter("night", clampf(w.sky.lights_on, 0.0, 1.0))
	w.player.visible = false
	var L := float(Sea.TYPES[t]["l"])
	for a: Array in [["bow", Vector3(-0.42 * L, L * 0.13 + 4, -0.95 * L), 55.0], ["side", Vector3(L * 0.8, L * 0.06 + 4, 0.0), 62.0], ["stern", Vector3(0.35 * L, L * 0.2 + 5, 0.85 * L), 60.0], ["top", Vector3(-0.3 * L, L * 0.5, -0.3 * L), 60.0]]:
		_cam(n.global_transform * (a[1] as Vector3), n.global_transform * Vector3(0, L * 0.05, 0), a[2])
		await _secs(0.8)
		await _shot("%s_%s" % [t, a[0]])
	if Sea.kind(t) == "cargo":
		n.free()
		return
	var d := ShipDecks.new(t, look)
	d.locked("all")
	n.add_child(d.finish())
	var i := 0
	var done := {}
	for a2: Dictionary in d.acts:
		var id := String(a2["id"])
		if done.has(id) or id == "lift":
			continue
		done[id] = true
		var p: Vector3 = a2["p"]
		# from the freest side
		var best := 0.0
		var bl := 0.0
		for k in 16:
			var dir := Vector3(sin(k * TAU / 16.0), 0, cos(k * TAU / 16.0))
			var l := 0.0
			while l < 7.0 and not d.walk.hits(p.x + dir.x * (l + 0.4), p.y + 1.5, p.y + 1.9, p.z + dir.z * (l + 0.4), 0.15):
				l += 0.25
			if l > bl:
				bl = l
				best = k * TAU / 16.0
		_cam(n.global_transform * (p + Vector3(sin(best), 0, cos(best)) * (bl - 0.1) + Vector3(0, 1.95, 0)), n.global_transform * (p + Vector3(0, 1.0, 0)), 78.0)
		await _secs(0.6)
		await _shot("%s_in_%02d_%s" % [t, i, id])
		i += 1
	n.free()
