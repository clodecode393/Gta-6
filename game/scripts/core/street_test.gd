extends "res://scripts/core/sky_test.gd"
## Tests of the city transport: --autotest=bus_lines | bus_ride | bus_cab | bus_co | bus_ui | bus_save; bus_shots takes pictures

const STREETS := ["bus_lines", "bus_ride", "bus_cab", "bus_co", "bus_ui", "bus_save"]

func _groups() -> Array:
	return STREETS + (["bus_shots"] if mode == "bus_shots" else [])

func _company(n := 3) -> void:
	Game.money = 2000000000
	Transit.found("Тихая Волна")
	Transit.add_line([3, 11, 6])
	var id := int(Transit.lines()[0]["id"])
	for i in n:
		Transit.buy(["ebus", "shuttle", "ebus_l"][i % 3], ["new", "used"][i % 2], id)

# ------------------------------------------------------------------ the lines
func _bus_lines() -> void:
	var g := w.gen
	var ok := 0
	for i in Transit.STOPS.size():
		ok += int(Transit.stop_edge(i) >= 0)
	_check("stops", ok == Transit.STOPS.size(), "%d" % ok)
	var bad := []
	var n := 0
	for a in Transit.STOPS.size():
		for b in Transit.STOPS.size():
			if a == b:
				continue
			n += 1
			var w1 := Transit.way([a, b])
			if w1.is_empty():
				bad.append([a, b, "none"])
				continue
			var es: Array = w1["edges"]
			for k in es.size():
				var to := g.edge_other(int(es[k]), int(w1["from"][k]))
				if to != int(w1["from"][(k + 1) % es.size()]):
					bad.append([a, b, "gap at %d" % k])
			if (w1["at"] as Dictionary).size() != 2:
				bad.append([a, b, "stops"])
			for x: float in [0.0, 33.0, float(w1["time"]) * 0.4, float(w1["time"]) - 1.0]:
				var pl := Transit.place(w1, x)
				var t := Transit.time_of(w1, int(pl[0]), float(pl[1]))
				if absf(t - x) > Transit.DWELL + 0.1:
					bad.append([a, b, "time %.1f %.1f" % [x, t]])
	_check("ways", bad.is_empty(), "%d ways, bad %d %s" % [n, bad.size(), str(bad.slice(0, 4))])
	var sw := w.streets
	_check("city_buses", sw.list.size() == 6, "%d" % sw.list.size())
	_check("signs", sw.signs.size() == Transit.STOPS.size() * 4, "%d" % sw.signs.size())
	var d := sw.departures(3)
	_check("departures", d.size() == 6 and float(d[0]["in"]) <= float(d[1]["in"]), str(d.map(func(q: Dictionary) -> int: return int(q["in"]))))
	# a bus drives past in the real traffic and stops at its stop
	var st := 3
	var p := sw.signs.filter(func(s: Array) -> bool: return int(s[0]) == st and (s[2] as Label3D).text != "BUS")
	_check("sign_text", not p.is_empty(), str(sw.signs.map(func(s: Array) -> String: return (s[2] as Label3D).text).slice(0, 6)))
	w.teleport((p[0][1] as Vector3) + Vector3(0, 0.3, 0), 0.0)
	await _secs(1.5)
	_check("at_sign", sw.stop_at(w.player.global_position) == st, str(w.interactions.current.get("text", "")))
	await sw.wait_for(st, sw.departures(st)[0])
	var stood := 0.0
	var seen := 0
	for i2 in 900:
		await _frames(4)
		seen = maxi(seen, sw.live.size())
		for key: String in sw.live:
			if float(sw.live[key].get("wait", 0.0)) > 0.0 and int(sw.live[key]["plan"]["at"][int(sw.live[key]["k"])]) == st:
				stood += 4.0 / 60.0
		if stood > 5.0:
			break
	_check("bus_comes", seen > 0 and stood > 5.0, "live %d, stood %.1f s" % [seen, stood])

# ------------------------------------------------------------------ a ride
func _get_bus(st := 3) -> String:
	var sw := w.streets
	var from: Dictionary = sw.departures(st)[0]
	var s: Array = sw.signs.filter(func(q: Array) -> bool: return int(q[0]) == st and (q[2] as Label3D).text != "BUS")[0]
	w.teleport((s[1] as Vector3) + Vector3(0, 0.3, 0), 0.0)
	await _secs(1.0)
	await sw.wait_for(st, from)
	for i in 1500:
		await _frames(2)
		for key: String in sw.live:
			var c: Dictionary = sw.live[key]
			if float(c.get("wait", 0.0)) > 0.0 and not bool(c["done"]) and sw._near(c, w.player.global_position) < 12.0:
				var v: Vehicle = c["v"]
				w.player.global_position = v.global_position + v.global_basis.x * 2.2 + Vector3(0, 0.4, 0)
				await _secs(0.4)
				return key
	return ""

func _bus_ride() -> void:
	Game.money = 500
	var sw := w.streets
	var key := await _get_bus()
	_check("found_bus", key != "", str(sw.live.keys()))
	if key == "":
		return
	var txt := String(w.interactions.current.get("text", ""))
	_check("prompt", txt.contains("Сесть в автобус"), txt)
	var m0 := Game.funds()
	sw.board_bus(key)
	await _secs(0.5)
	var r := sw.ride
	_check("aboard", r != null and w.player.ride == r and Game.funds() == m0 - Transit.CITY_FARE, "%d" % (m0 - Game.funds()))
	if r == null:
		return
	_check("rooms", r.room.seats.size() > 14 and r.room.doors.size() == 3, "%d seats" % r.room.seats.size())
	# every seat within reach, he walks through the whole saloon
	r.local = r.room.start
	for i in 400:
		r.local = r.room.walk.go(r.local, Vector3(0, 0, 0.05))
	var back := r.local.z
	for i2 in 400:
		r.local = r.room.walk.go(r.local, Vector3(0, 0, -0.05))
	_check("walk", back > r.room.z1 - 1.0 and r.local.z < r.room.z0 + 2.4, "%.1f … %.1f of %.1f … %.1f" % [r.local.z, back, r.room.z0, r.room.z1])
	r.local = r.room.start
	r.sit(r.room.seats[0])
	await _secs(0.3)
	_check("sit", not r.seat.is_empty())
	r.next_camera()
	await _secs(0.3)
	_check("outside", r.cam == 2 and r.v.body_mi.visible and not r.node.visible)
	r.next_camera()
	await _secs(0.3)
	_check("eyes", r.cam == 0 and not r.v.body_mi.visible and r.node.visible)
	r.stand()
	# on to the next stop, with the wheels
	var to := r.next_stop()
	var p0 := w.player.global_position
	var far := 0.0
	var fast := 0.0
	var worst := 0.0
	var last := p0
	for i3 in 3600:
		await _frames(1)
		if not is_instance_valid(r) or sw.ride != r:
			break
		var p := w.player.global_position
		worst = maxf(worst, p.distance_to(last))
		last = p
		fast = maxf(fast, float(r.c["spd"]))
		far = p.distance_to(p0)
		if r.stops > 0 or far > 250.0:
			break
	_check("drives", far > 60.0 and fast > 5.0 and worst < 1.2, "%.0f m, %.1f m/s, step %.2f" % [far, fast, worst])
	_check("still_in", sw.ride == r)
	if sw.ride != r:
		return
	if r.stops == 0:
		await r.skip()
		await _until_true(func() -> bool: return r.stops > 0 or sw.ride != r, 30.0)
	_check("next_stop", r.stops == 1 and r.standing(), "stop «%s»" % Transit.stop_name(to))
	_check("people", r._folk.size() >= 1, "%d" % r._folk.size())
	r.talk(true)
	await _frames(2)
	var pr := r.prompt()
	r.local = Vector3(0.6, BusRooms.FY, r.room.doors[1])
	pr = r.prompt()
	_check("exit_text", String(pr.get("text", "")).contains("Выйти"), str(pr.get("text", "")))
	r.leave()
	await _secs(0.8)
	_check("out", sw.ride == null and w.player.train_car == null and w.player.collision_layer != 0 and sw.stop_at(w.player.global_position, 25.0) == to, "%.1f above the ground" % (w.player.global_position.y - w.gen.height_at(w.player.global_position.x, w.player.global_position.z)))
	_check("counts", Progress.counter("bus_stops") >= 1)
	# gone under his feet
	var k2 := await _get_bus(6)
	if k2 != "":
		sw.board_bus(k2)
		await _secs(0.4)
		w.traffic.release(sw.ride.v)
		await _secs(0.4)
		_check("crash_out", sw.ride == null and w.player.train_car == null)

func _until_true(f: Callable, secs: float) -> bool:
	for i in int(secs * 15.0):
		if f.call():
			return true
		await _frames(4)
	return false

# ------------------------------------------------------------------ the robotaxi
func _bus_cab() -> void:
	Game.money = 5000
	var sw := w.streets
	w.teleport(Transit.stop_pos(6, int(w.gen.edges[Transit.stop_edge(6)]["a"])) + Vector3(0, 0.3, 0), 0.0)
	await _secs(2.0)
	var dest := Transit.stop_pos(4, int(w.gen.edges[Transit.stop_edge(4)]["a"]))
	_check("sea", sw.call_cab(Vector3(30000, 0, 0)) != "")
	var e := sw.call_cab(dest)
	_check("called", e == "" and not sw.cab.is_empty(), e)
	if sw.cab.is_empty():
		return
	_check("one_only", sw.call_cab(dest) != "")
	var ok := await _until_true(func() -> bool: return sw.cab.is_empty() or bool(sw.cab["arrived"]), 130.0)
	_check("arrives", ok and not sw.cab.is_empty(), "%.0f m away" % (sw._near(sw.cab["c"], w.player.global_position) if not sw.cab.is_empty() else -1.0))
	if sw.cab.is_empty():
		return
	var v: Vehicle = sw.cab["c"]["v"]
	_check("close", sw._near(sw.cab["c"], w.player.global_position) < 25.0)
	w.player.global_position = v.global_position + v.global_basis.x * 1.8 + Vector3(0, 0.4, 0)
	await _secs(0.4)
	_check("prompt", String(w.interactions.current.get("text", "")) == "Сесть в роботакси", str(w.interactions.current.get("text", "")))
	var m0 := Game.funds()
	sw.board_cab()
	await _secs(6.0)
	var r := sw.ride
	_check("in", r != null and r.taxi() and Game.funds() < m0, "$%d, %.0f m to go" % [m0 - Game.funds(), r.left() if r != null else 0.0])
	if r == null:
		return
	var p0 := w.player.global_position
	await _until_true(func() -> bool: return sw.ride != r or w.player.global_position.distance_to(p0) > 30.0, 40.0)
	_check("goes", sw.ride == r and w.player.global_position.distance_to(p0) > 20.0, "%.0f m" % w.player.global_position.distance_to(p0))
	r.next_camera()
	await _secs(0.3)
	r.next_camera()
	r.skip()
	await _secs(1.5)
	var there := await _until_true(func() -> bool: return sw.ride == null, 30.0)
	await _secs(0.5)
	_check("there", there and w.player.train_car == null and w.player.global_position.distance_to(dest) < 60.0 and sw.cab.is_empty(), "%.0f m from the mark" % w.player.global_position.distance_to(dest))
	# the own one is free; cancelled it drives on as any car
	_company(0)
	for md: String in ["tesla_m3", "nissan_leaf"]:
		_check("buy_" + md, Transit.buy_robo(md) == "")
	await _secs(1.0)
	var e2 := sw.call_cab(Transit.stop_pos(6, int(w.gen.edges[Transit.stop_edge(6)]["a"])))
	_check("own_cab", e2 == "" and bool(sw.cab.get("own", false)), e2)
	sw.cancel_cab()
	_check("cancelled", sw.cab.is_empty())
	# a phone order from the menu of the map
	w.hud.waypoint = Vector3.INF

# ------------------------------------------------------------------ money
func _bus_co() -> void:
	Game.money = 1000
	_check("poor", Transit.found("Аэ") != "" and not Transit.founded())
	Game.money = 2000000000
	_check("found", Transit.found("Тихая Волна") == "" and Transit.founded())
	_check("no_line", Transit.add_line([3]) != "")
	_check("line", Transit.add_line([3, 11, 6]) == "" and Transit.lines().size() == 1)
	var id := int(Transit.lines()[0]["id"])
	_check("empty_line", Transit.guess(Transit.lines()[0]) == 0 and Transit.estimate() < 0)
	for q: Array in [["ebus", "new"], ["ebus", "used"], ["shuttle", "used"]]:
		_check("buy_%s_%s" % q, Transit.buy(q[0], q[1], id) == "")
	await _secs(0.6)
	_check("on_the_street", w.streets.list.size() == 9 and w.streets.list.any(func(q2: Dictionary) -> bool: return String(q2["no"]) == "10"), "%d" % w.streets.list.size())
	for combo: Array in [[3, 5, 6], [3, 11, 6, 7], [0, 1, 2], [9, 10, 2, 3], [3, 6], [0, 12]]:
		var tmp := {"id": id, "no": "x", "stops": combo, "pax": 0, "last": 0}
		var d := Transit.day_of(tmp)
		print("LINE %s: %.1f km, every %.0f min, want %d room %d, rev %d cost %d -> %d" % [str(combo), float(Transit.way(combo)["len"]) / 1000.0, d["every"], d["want"], d["room"], d["rev"], d["cost"], Transit.guess(tmp)])
	var g := Transit.guess(Transit.lines()[0])
	var paid := 0
	for u: Dictionary in Transit.buses():
		paid += int(u["paid"])
	_check("payback", g > 0 and float(paid) / g < 160.0 and float(paid) / g > 12.0, "%d for %d a day: %.0f days" % [paid, g, float(paid) / maxf(g, 1.0)])
	_check("dear_is_empty", float(Transit.day_of(Transit.lines()[0], 2.0)["want"]) < float(Transit.day_of(Transit.lines()[0], 1.0)["want"]) * 0.6)
	var ch := Transit.charged()
	for i in 8:
		Transit.buy_robo("tesla_m3")
	_check("needs_plugs", Transit.charged() < ch and Transit.charged() < 0.9, "%.2f" % Transit.charged())
	Transit.buy_plug()
	_check("plugs", Transit.charged() == 1.0, "%.2f of %d" % [Transit.need(), Transit.plugs()])
	print("ROBO %d a day for %d" % [Transit.robo_day(), Transit.robo_price("tesla_m3")])
	_check("robo_payback", Transit.robo_day() > 0.0 and Transit.robo_price("tesla_m3") / Transit.robo_day() < 160.0 and Transit.robo_price("tesla_m3") / Transit.robo_day() > 12.0, "%.0f days" % (Transit.robo_price("tesla_m3") / Transit.robo_day()))
	var est := 0.0
	for day in 4:
		Game.skip_hours(24.0)
		est += Transit.estimate() / 4.0
	var avg := 0.0
	for q3: Dictionary in Transit.co()["log"].slice(0, 3):
		avg += float(int(q3["profit"]) + int(q3["tax"]) + int(q3["fix"])) / 3.0
	_check("estimate", absf(est - avg) < maxf(absf(avg), 4000.0) * 0.3, "%d / %d" % [est, avg])
	_check("books", (Transit.co()["log"] as Array).size() >= 4 and Transit.worth() > 100000 and Firm.books().any(func(q4: Array) -> bool: return String(q4[0]) == "Городской транспорт"))
	for u2: Dictionary in Transit.buses():
		u2["cond"] = 10.0
	Transit.co()["auto"] = false
	_check("broken", Transit.guess(Transit.lines()[0]) == 0)
	var b0 := int(Transit.buses()[0]["id"])
	_check("fix", Transit.fix(b0) == "" and Transit.guess(Transit.lines()[0]) != 0)
	_check("sell", Transit.sell(b0) == "" and Transit.buses().size() == 2)
	Transit.drop_line(id)
	_check("drop", Transit.lines().is_empty() and Transit.on_line(-1).size() == 2)
	_check("limit", range(8).filter(func(_i: int) -> bool: return Transit.add_line([3, 6]) == "").size() == Transit.MOST_LINES)

# ------------------------------------------------------------------ the pages
func _bus_ui() -> void:
	w.hud.open_phone("firm", "streets")
	await _frames(4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("ui_start", ph.stack.size() >= 3 and ph.body.get_child_count() > 6 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
	_company(3)
	for i in 6:
		Transit.buy_robo("vw_id4")
	Game.skip_hours(30.0)
	w.hud.waypoint = Transit.stop_pos(4, int(w.gen.edges[Transit.stop_edge(4)]["a"]))
	var f := PhoneStreets.at(ph, w)
	var id := int(Transit.lines()[0]["id"])
	for p: Array in [["home", f.home], ["stops", f.stops_page], ["stop", f.stop_page.bind(3)], ["cab", f.cab_page], ["line", f.line.bind(id)], ["plan", f.plan.bind(-1)], ["depot", f.depot], ["shop", f.bus_shop.bind(-1)], ["bus", f.bus.bind(int(Transit.buses()[1]["id"]))], ["robo", f.robo], ["look", f.look]]:
		ph.push(String(p[0]), p[1])
		await _frames(4)
		_check("ui_" + String(p[0]), ph.body.get_child_count() >= 2 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
		if String(p[0]) in ["home", "plan", "look", "shop", "robo", "bus"]:
			for b in _pressable(ph.body).slice(0, 14):
				if is_instance_valid(b):
					(b as BaseButton).pressed.emit()
					await _frames(1)
		while ph.stack.size() > 3:
			ph.back()
	w.hud.close_all()
	w.hud.open_phone("firm")
	await _frames(3)
	w.hud.close_all()

func _bus_save() -> void:
	Game.money = 2000000000
	Game.life.erase("streets")
	Transit.rev += 1
	_check("empty", Transit.buses().is_empty() and Transit.worth() == 0 and not Transit.founded() and Transit.robos().is_empty())
	Game.skip_hours(26.0)
	_check("still_empty", not Transit.founded() and not Game.life.has("streets"))
	_company(4)
	Transit.buy_robo("tesla_my")
	Game.life["streets"] = JSON.parse_string(JSON.stringify(Game.life["streets"]))
	Transit.rev += 1
	await _secs(0.6)
	_check("json", Transit.buses().size() == 4 and Transit.robos().size() == 1 and w.streets.list.size() == 10 and Transit.guess(Transit.lines()[0]) != 0, "%d" % w.streets.list.size())
	Game.skip_hours(50.0)
	_check("goes_on", (Transit.co()["log"] as Array).size() >= 2)
	var key := await _get_bus()
	if key != "":
		w.streets.board_bus(key)
		await _secs(3.0)
		_check("save_place", w.streets.ride != null and w.streets.ride.save_place().y > w.gen.height_at(w.streets.ride.save_place().x, w.streets.ride.save_place().z))
		_check("slot", w.try_save(3))

# ------------------------------------------------------------------ pictures
func _bus_shots() -> void:
	Game.money = 2000000000
	_company(3)
	for i in 4:
		Transit.buy_plug()
		Transit.buy_robo("tesla_m3")
	Game.time_hours = 13.0
	await _secs(1.0)
	var only := OS.get_environment("ONLY")
	if only in ["", "street", "in"]:
		var key := await _get_bus()
		await _shot("stop")
		if key != "":
			w.streets.board_bus(key)
			await _secs(1.5)
			var r := w.streets.ride
			await _shot("in_back")
			r.cam = 0
			r._shell()
			w.player.yaw = PI
			await _secs(1.0)
			await _shot("in_eyes")
			r.sit(r.room.seats[4])
			await _secs(4.0)
			await _shot("in_seat")
			r.cam = 1
			r.next_camera()
			await _secs(6.0)
			await _shot("out")
			r.leave(true)
			await _secs(1.0)
	if only in ["", "cab"]:
		w.teleport(Transit.stop_pos(6, int(w.gen.edges[Transit.stop_edge(6)]["a"])) + Vector3(0, 0.3, 0), 0.0)
		await _secs(1.0)
		w.streets.call_cab(Transit.stop_pos(4, int(w.gen.edges[Transit.stop_edge(4)]["a"])))
		await _until_true(func() -> bool: return w.streets.cab.is_empty() or bool(w.streets.cab["arrived"]), 130.0)
		if not w.streets.cab.is_empty():
			var v: Vehicle = w.streets.cab["c"]["v"]
			w.player.global_position = v.global_position + v.global_basis.x * 3.4 + Vector3(0, 0.4, 0)
			w.player.yaw = v.global_rotation.y + PI * 0.5
			await _secs(1.0)
			await _shot("cab")
			w.streets.board_cab()
			await _secs(7.0)
			await _shot("cab_in")
	if only in ["", "depot"]:
		w.teleport(w.streets._charger_pos(2) + Vector3(2, 0.3, 9), 0.0)
		await _secs(2.0)
		await _shot("depot")
	if only in ["", "ui"]:
		w.hud.open_phone("firm", "streets")
		await _frames(6)
		await _shot("ui_home")
		var ph: PhoneUI = w.hud.overlay.get_child(0)
		var f := PhoneStreets.at(ph, w)
		ph.push("Линия", f.line.bind(int(Transit.lines()[0]["id"])))
		await _frames(6)
		await _shot("ui_line")
