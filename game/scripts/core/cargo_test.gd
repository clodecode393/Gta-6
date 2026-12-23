extends "res://scripts/core/sea_test.gd"
## Tests of the haulage company: --autotest=cargo_ways | cargo_co | cargo_world | cargo_drive | cargo_air | cargo_hub |
## cargo_ui | cargo_save; cargo_shots takes pictures

const CARGO := ["cargo_ways", "cargo_co", "cargo_world", "cargo_drive", "cargo_air", "cargo_hub", "cargo_ui", "cargo_save"]

func _groups() -> Array:
	return CARGO + (["cargo_shots"] if mode == "cargo_shots" else [])

func _firm_up(types: Array, how := "new") -> void:
	Game.money = 2000000000
	if not Haul.founded():
		Haul.found("Дальний Свет")
	for t: String in types:
		Haul.buy(t, how)
	for d in 6:
		for h: Dictionary in Haul.hands():
			if Haul.people().size() < Haul.trucks().size():
				Haul.hire(int(h["i"]))
		if Haul.people().size() >= Haul.trucks().size():
			break
		Haul.co()["took"] = []

func _until(f: Callable, secs: float) -> bool:
	for i in int(secs * 15.0):
		if f.call():
			return true
		await _frames(4)
	return bool(f.call())

# ------------------------------------------------------------------ the ways
func _cargo_ways() -> void:
	var g := w.gen
	var far := []
	var ids := range(Haul.PLACES.size()).map(func(i: int) -> String: return str(i))
	for p: String in ids:
		var e := Haul.edge_of(p)
		var d := Haul.kerb(p).distance_to(Haul.pos_of(p)) if e >= 0 else 9999.0
		if e < 0 or Vector2(Haul.kerb(p).x - Haul.pos_of(p).x, Haul.kerb(p).z - Haul.pos_of(p).z).length() > 220.0:
			far.append("%s %.0f %s" % [p, d, Haul.kerb(p) if e >= 0 else Vector3.ZERO])
	_check("places", far.is_empty(), str(far))
	var plots := []
	for i2: String in Land.ids():
		if String(Firm.place_kind(i2)) == "plot":
			plots.append(i2)
	var bad := []
	var n := 0
	var longest := 0.0
	var sum := 0.0
	for a: String in ids + plots:
		for b: String in ids:
			if a == b:
				continue
			for q: Array in [[a, b], [b, a]]:
				n += 1
				var x := Haul.way(q[0], q[1])
				if x.is_empty():
					bad.append([q, "none"])
					continue
				longest = maxf(longest, float(x["len"]))
				sum += float(x["len"])
				var es: Array = x["edges"]
				for k in es.size() - 1:
					if g.edge_other(int(es[k]), int(x["from"][k])) != int(x["from"][k + 1]):
						bad.append([q, "gap at %d" % k])
					if int(es[k]) == int(es[k + 1]):
						bad.append([q, "turns round at %d" % k])
				if not es.is_empty():
					if int(es[0]) != Haul.edge_of(q[0]) or int(es.back()) != Haul.edge_of(q[1]):
						bad.append([q, "ends"])
					for t: float in [0.0, 5.0, float(x["time"]) * 0.5, float(x["time"])]:
						var at := Haul.at_time(x, t)
						if float(at[1]) < -0.1 or int(at[0]) >= es.size():
							bad.append([q, "time %.1f %s" % [t, at]])
					if Haul.point(x, 0.0).distance_to(Haul.kerb(q[0])) > 14.0 or Haul.point(x, float(x["time"])).distance_to(Haul.kerb(q[1])) > 14.0:
						bad.append([q, "points %.0f %.0f" % [Haul.point(x, 0.0).distance_to(Haul.kerb(q[0])), Haul.point(x, float(x["time"])).distance_to(Haul.kerb(q[1]))]])
	_check("ways", bad.is_empty(), "%d ways, longest %.1f km, usual %.1f km, bad %d %s" % [n, longest / 1000.0, sum / n / 1000.0, bad.size(), str(bad.slice(0, 5))])
	for gd: String in Haul.GOODS:
		var from := ids.filter(func(p2: String) -> bool: return Haul.makes(p2).has(gd))
		var to := ids.filter(func(p3: String) -> bool: return Haul.wants(p3).has(gd))
		_check("goods_" + gd, not from.is_empty() and not to.is_empty() and Haul.ORDER.any(func(t2: String) -> bool: return Haul.fits(t2, gd)), "%s → %s" % [from, to])

# ------------------------------------------------------------------ the money
func _cargo_co() -> void:
	Game.money = 1000
	_check("poor", Haul.found("Аэ") != "" and not Haul.founded())
	_check("first_company", Haul.buy("van", "new") != "")
	Game.money = 2000000000
	_check("found", Haul.found("Дальний Свет") == "" and Haul.founded() and (Haul.st()["offers"] as Array).size() >= 4, str((Haul.st()["offers"] as Array).size()))
	_check("buy", Haul.buy("van", "used") == "" and Haul.buy("box", "new") == "")
	var u: Dictionary = Haul.trucks()[1]
	_check("no_driver", Haul.why(u) == "Нет водителя" and not Haul.ready(u))
	var hs := Haul.hands()
	_check("hands", hs.size() == 5)
	_check("hire", Haul.hire(int(hs[0]["i"])) == "" and Haul.hire(int(hs[1]["i"])) == "" and Haul.hands().size() == 3 and Haul.ready(u))
	_check("hired_once", Haul.hire(int(hs[0]["i"])) != "")
	# one order by hand, watched through its four steps
	Haul.co()["auto"] = false
	var o := Haul._offer("0", "7", "tech", 6.0, "Кейн Холдинг")
	(Haul.st()["offers"] as Array).append(o)
	_check("too_big", Haul.give(int(Haul.trucks()[0]["id"]), int(o["id"])) != "")
	_check("give", Haul.give(int(u["id"]), int(o["id"])) == "" and Haul.offer(int(o["id"])).is_empty())
	var seen := []
	var t0 := Haul.now()
	for i in 400:
		Game.time_hours += 0.05
		if Game.time_hours >= 24.0:
			break
		Haul.advance()
		var ph := String((u["trip"] as Dictionary).get("ph", "done"))
		if not seen.has(ph):
			seen.append(ph)
		if ph == "done":
			break
	_check("steps", seen == ["go", "load", "ride", "unload", "done"] or seen == ["load", "ride", "unload", "done"], "%s in %.0f s" % [seen, Haul.now() - t0])
	_check("paid", float(Haul.co()["day"]["rev"]) >= int(o["pay"]) * 0.5 and String(u["place"]) == "7" and float(u["cond"]) < 100.0 and float(u["km"]) > 1.0, "%d of %d, %.1f km, cond %.1f" % [int(Haul.co()["day"]["rev"]), int(o["pay"]), u["km"], u["cond"]])
	# each kind of truck for some days: the forecast tells the truth, the price comes back in a sensible time
	Haul.co()["auto"] = true
	Haul.co()["fixer"] = true
	for t: String in Haul.ORDER:
		Haul.trucks().clear()
		Haul.people().clear()
		Haul.st()["offers"] = []
		Haul.co()["rep"] = 60.0
		_firm_up([t, t])
		Haul.restock(14)
		var est := 0.0
		var got := 0.0
		for day in 6:
			var before := Haul.estimate()
			Game.skip_hours(24.0)
			est += before / 6.0
			var l: Dictionary = Haul.co()["log"][0]
			got += float(int(l["profit"]) + int(l["tax"]) + int(l["fix"])) / 6.0
		var one := (got + Haul.OFFICE) / 2.0
		print("LINE %s: forecast %d, real %d a day for two; one truck %d, back in %.0f days new, %.0f used; runs %d" % [t, est, got, one, Haul.price(t, "new") / maxf(one, 1.0), Haul.price(t, "used") / maxf(one, 1.0), int(Haul.co()["log"][0]["runs"])])
		_check("payback_" + t, one > 0.0 and Haul.price(t, "new") / one < 170.0 and Haul.price(t, "used") / one > 5.0, "%.0f days" % (Haul.price(t, "new") / maxf(one, 1.0)))
		_check("forecast_" + t, absf(est - got) < maxf(absf(got), 1500.0) * 0.45, "%d / %d" % [est, got])
	# a contract
	Haul.trucks().clear()
	Haul.people().clear()
	_firm_up(["box", "box", "tank"])
	_check("route", Haul.add_route("10", "9", "food") == "" and Haul.add_route("0", "2", "fuel") == "" and Haul.routes().size() == 2)
	_check("route_same", Haul.add_route("1", "1", "med") != "")
	var r: Dictionary = Haul.routes()[0]
	for u2: Dictionary in Haul.trucks():
		u2["route"] = int(r["id"]) if String(u2["t"]) == "box" else int(Haul.routes()[1]["id"])
	var guess := Haul.route_day(Haul.trucks()[0], r)
	Game.skip_hours(48.0)
	_check("route_runs", int(r["n"]) >= 4 and float(r["sum"]) > 1000.0 and int(Haul.routes()[1]["n"]) >= 2, "%d runs, %d, guess %d a truck a day" % [int(r["n"]), int(float(r["sum"])), guess])
	Haul.drop_route(int(r["id"]))
	_check("route_gone", Haul.routes().size() == 1 and Haul.on_route(int(r["id"])).is_empty())
	# own trade
	Haul.co()["auto"] = false
	for u3: Dictionary in Haul.trucks():
		u3["route"] = -1
	Game.skip_hours(10.0)
	var idea := []
	for q: Array in Haul.ideas(9):
		if Haul.fits("box", q[0]):
			idea = q
			break
	_check("idea", not idea.is_empty(), str(idea))
	var m0 := Game.funds()
	_check("trade", Haul.trade(idea[0], 16.0, idea[1], idea[2]) == "" and Haul.moving().size() == 2 and Game.funds() < m0)
	_check("no_store", Haul.trade(idea[0], 8.0, idea[1], "store") != "" and Haul.room() == 0.0)
	var w0 := Haul.worth()
	Game.skip_hours(16.0)
	_check("sold", Haul.moving().is_empty() and Game.funds() > m0 - 60000 and Haul.worth() < w0, "%d" % (Game.funds() - m0))
	_check("glut", Haul.ton_price(idea[0], idea[2]) < float(Haul.GOODS[idea[0]][1]) * 1.4)
	# own enterprise gets what it orders
	Land.st()["mid3"] = {"kind": "", "land_paid": 0, "since": 1}
	_check("mall", Firm.build("mid3", Firm.new_building("mall")) == "")
	Game.day = maxi(Game.day, 3)
	Haul._own_orders()
	var own := (Haul.st()["offers"] as Array).filter(func(x: Dictionary) -> bool: return String(x["own"]) == "mid3")
	_check("own_order", own.size() == 1, str((Haul.st()["offers"] as Array).size()))
	if own.size() == 1:
		own[0]["t"] = 6.0
		var bz := Haul.trucks().filter(func(x2: Dictionary) -> bool: return String(x2["t"]) == "box" and Haul.idle(x2))
		_check("own_go", not bz.is_empty() and Haul.give(int(bz[0]["id"]), int(own[0]["id"])) == "")
		var b := Firm.rec("mid3")
		var want := Firm.want("mid3", Firm.rec("mid3"))
		Game.skip_hours(12.0)
		_check("own_fed", int(b.get("fed", 0)) > Game.day, "%s, want %.0f" % [str(b.get("fed", 0)), want])
	_check("books", Haul.worth() > 100000 and Firm.books().any(func(q4: Array) -> bool: return String(q4[0]) == "Грузоперевозки"))
	var sick: Dictionary = Haul.trucks()[0]
	sick["cond"] = 10.0
	_check("broken", not Haul.ready(sick) and Haul.fix(int(sick["id"])) == "" and Haul.ready(sick))
	_check("limit", range(12).filter(func(_i: int) -> bool: return Haul.buy("van", "used") == "").size() == Haul.most() - 3, str(Haul.most()))
	_check("sell", Haul.sell(int(Haul.trucks()[0]["id"])) == "" and Haul.trucks().size() == Haul.most() - 1)

# ------------------------------------------------------------------ in the traffic
func _cargo_world() -> void:
	Game.time_hours = 11.0
	_firm_up(["box", "tank", "flat"])
	var u: Dictionary = Haul.trucks()[0]
	var o := Haul._offer("4", "7", "mail", 6.0, "Кейн Холдинг")
	for u0: Dictionary in Haul.trucks():
		u0["place"] = "4"
	Haul.co()["auto"] = false
	(Haul.st()["offers"] as Array).append(o)
	_check("give", Haul.give(int(u["id"]), int(o["id"])) == "")
	var way := Haul.way("4", "7")
	w.teleport(Haul.point(way, float(way["time"]) * 0.45) + Vector3(0, 1.0, 0), 0.0)
	await _secs(2.0)
	u["trip"] = {"o": o, "ph": "ride", "a": "4", "b": "7", "t0": 0.0, "dur": 0.0, "km": 0.0}
	Haul._ride(u, u["trip"])
	u["trip"]["t0"] = Haul.now() - float(u["trip"]["dur"]) * 0.2
	var id := int(u["id"])
	_check("on_the_road", await _until(func() -> bool: return w.cargo.live.has(id), 90.0), Haul.why(u))
	if w.cargo.live.has(id):
		var c: Dictionary = w.cargo.live[id]
		var v: Vehicle = c["v"]
		_check("looks", v.model_id == "hauler" and v.color1.is_equal_approx(Color("ea580c")), "%s %s" % [v.model_id, v.color1])
		var p0 := v.global_position
		await _secs(12.0)
		_check("drives", is_instance_valid(v) and v.global_position.distance_to(p0) > 15.0, "%.0f m" % (v.global_position.distance_to(p0) if is_instance_valid(v) else -1.0))
		if w.cargo.live.has(id):
			_check("where", w.cargo.where(u).distance_to(v.global_position) < 1.0)
	# at the goal: the unloading begins when it is really there
	w.teleport(Haul.kerb("7") + Vector3(8, 1.0, 0), 0.0)
	w.cargo._let_go(id)
	if (u["trip"] as Dictionary).is_empty() or String(u["trip"]["ph"]) != "ride":
		_check("still_riding", false, Haul.why(u))
		return
	u["trip"]["t0"] = Haul.now() - float(u["trip"]["dur"]) * 0.86
	await _secs(2.0)
	var saw := [false]
	_check("arrives", await _until(func() -> bool:
		saw[0] = saw[0] or w.cargo.live.has(id)
		return (u["trip"] as Dictionary).is_empty() or String(u["trip"]["ph"]) == "unload", 150.0), Haul.why(u))
	_check("seen_arriving", bool(saw[0]))
	_check("delivered", await _until(func() -> bool: return int(u["runs"]) >= 1, 60.0), Haul.why(u))
	# hours skipped, trucks sold on the way
	Haul.co()["auto"] = true
	Haul.restock(12)
	Game.skip_hours(20.0)
	await _secs(1.0)
	_check("skip", Haul.trucks().any(func(x: Dictionary) -> bool: return int(x["runs"]) > 0) and w.cargo.live.size() <= 3, str(Haul.trucks().map(func(x: Dictionary) -> int: return int(x["runs"]))))
	for m: String in ["frost", "flatbed", "tanker", "longhaul"]:
		var t := w.spawner.spawn(m, w.player.global_position + Vector3(0, 60, 0), 0.0, Vehicle.Mode.PARKED)
		_check("body_" + m, t != null and (t.data["size"] as Vector3).z > 8.0 and t.wheels.size() >= 4, str(t.data["size"]))
		CargoWorld.dress(t, "Дальний Свет")
		t.queue_free()

# ------------------------------------------------------------------ behind the wheel
func _cargo_drive() -> void:
	Game.time_hours = 11.0
	_firm_up(["box", "van"])
	Haul.co()["auto"] = false
	var u: Dictionary = Haul.trucks()[0]
	var o := Haul._offer("4", "7", "cloth", 6.0, "Кейн Холдинг")
	(Haul.st()["offers"] as Array).append(o)
	w.teleport(Haul.kerb("7") + Vector3(0, 1.0, 0), 0.0)
	await _secs(2.0)
	_check("start", w.cargo.start(int(u["id"]), int(o["id"])) == "", "")
	_check("not_twice", w.cargo.start(int(Haul.trucks()[1]["id"]), int(o["id"])) != "")
	_check("driver_waits", not Haul.idle(u) and Haul.why(u) == "За рулём вы")
	await _secs(1.0)
	var v: Vehicle = w.cargo.run["v"]
	_check("near", v.global_position.distance_to(w.player.global_position) < 90.0, "%.0f m" % v.global_position.distance_to(w.player.global_position))
	_check("goal_truck", w.hud.objective_target.distance_to(v.global_position) < 5.0)
	w.player.enter_vehicle(v)
	await _secs(0.5)
	_check("goal_load", w.hud.objective_target.distance_to(Haul.kerb("4")) < 5.0)
	var fee := int(o["pay"])
	var g0 := float(Haul.co()["day"]["rev"])
	v.teleport(Haul.kerb("4") + Vector3(0, 0.8, 0), 0.0) if v.has_method("teleport") else v.set_global_position(Haul.kerb("4") + Vector3(0, 0.8, 0))
	v.linear_velocity = Vector3.ZERO
	_check("loads", await _until(func() -> bool: return not w.cargo.run.is_empty() and String(w.cargo.run["stage"]) == "ride", 12.0), "")
	await _secs(0.5)
	v.set_global_position(Haul.kerb("7") + Vector3(0, 0.8, 0))
	v.linear_velocity = Vector3.ZERO
	_check("delivers", await _until(func() -> bool: return w.cargo.run.is_empty(), 12.0), "")
	var got := float(Haul.co()["day"]["rev"]) - g0
	_check("more_pay", got > fee * 1.2 and got < fee * 1.4 and int(Progress.counter("cargo_me")) == 1, "%d for %d" % [int(got), fee])
	_check("truck_there", String(u["place"]) == "7" and Haul.idle(u))
	_check("clean", w.hud.objective_target == Vector3.INF and not w.cargo.mark.visible)
	# the wrecked truck
	Haul.restock(9)
	var o2 := Haul._offer("7", "4", "cloth", 1.0, "Кейн Холдинг")
	(Haul.st()["offers"] as Array).append(o2)
	_check("again", w.cargo.start(int(u["id"]), int(o2["id"])) == "" and w.cargo.run["v"] == v, "the same truck stands there")
	w.player.exit_vehicle()
	await _secs(0.5)
	w.teleport(Haul.kerb("9") + Vector3(0, 1.0, 0), 0.0)
	_check("left_alone", await _until(func() -> bool: return w.cargo.run.is_empty(), 50.0), "")
	_check("free_again", Haul.idle(u))
	var o3 := Haul._offer("7", "4", "cloth", 1.0, "Кейн Холдинг")
	(Haul.st()["offers"] as Array).append(o3)
	_check("third", w.cargo.start(int(u["id"]), int(o3["id"])) == "")
	await _frames(3)
	w.cargo.give_up()
	_check("give_up", w.cargo.run.is_empty() and Haul.idle(u) and not Haul.offer(int(o3["id"])).is_empty())
	# not on the islands
	w.teleport(w.air.port("palma").fr * Vector3(0, 0.5, 4), 0.0)
	await _secs(1.0)
	_check("not_here", w.cargo.start(int(u["id"]), int(o3["id"])) != "" and w.cargo.run.is_empty())

# ------------------------------------------------------------------ the freighters
func _cargo_air() -> void:
	Game.money = 2000000000
	Game.time_hours = 12.0
	_check("no_company", Haul.buy_plane("b737f", "used", "palma") != "")
	Haul.found("Дальний Свет")
	for q: Array in [["b737f", "used", "palma"], ["b777f", "used", "aurora"], ["b737f", "new", "sapphire"], ["b777f", "used", "fuego"]]:
		_check("buy_%s_%s" % [q[0], q[2]], Haul.buy_plane(q[0], q[1], q[2]) == "", "%d legs" % (Haul.planes().back()["legs"] as Array).size() if not Haul.planes().is_empty() else "")
	_check("full", Haul.buy_plane("b737f", "used", "palma") != "" and Haul.planes().size() == 4)
	# the runways
	var use := {}
	for l: Dictionary in Air.legs() + Haul.legs():
		for e: Array in [[l["from"], float(l["dep"]) + 0.75], [l["to"], float(l["dep"]) + float(l["dur"]) - 0.45]]:
			use[e[0]] = (use.get(e[0], []) as Array) + [fposmod(float(e[1]), 24.0)]
	var close := 9.0
	for p: String in use:
		var l2: Array = use[p]
		l2.sort()
		for i in l2.size():
			close = minf(close, fposmod(float(l2[(i + 1) % l2.size()]) - float(l2[i]), 24.0))
	_check("runways", close >= 0.15, "%.2f h" % close)
	_airline()
	_check("own_line_too", Wings.founded())
	var est := 0.0
	for pl: Dictionary in Haul.planes():
		var g := Haul.plane_guess(pl)
		est += g
		print("LINE %s to %s: %s, %d a day, price %d: %.0f days" % [pl["t"], pl["isle"], Haul.plane_day(pl), g, int(pl["paid"]), float(pl["paid"]) / maxf(g, 1.0)])
		if String(pl["how"]) == "used":
			_check("payback_%s_%s" % [pl["t"], pl["isle"]], g > 0 and float(pl["paid"]) / g < 200.0 and float(pl["paid"]) / g > 25.0, "%.0f days" % (float(pl["paid"]) / maxf(g, 1.0)))
	var c0 := float(Haul.planes()[0]["cond"])
	Game.skip_hours(48.0)
	_check("earns", int(Haul.co()["log"][0]["air"]) > 0 and float(Haul.planes()[0]["cond"]) < c0)
	# the stands are free ground, and the aeroplane is there when the timetable says so
	for id: String in Air.PORTS:
		var o := w.air.port(id)
		w.teleport(o.fr * Vector3(Air.gate_x(id, 200) - 30.0, 0.5, 100.0), PI)
		await _secs(2.0)
		var bad := []
		for g2 in (Haul.MOST_PLANES if id == "" else 4):
			for t: String in Haul.PLANES:
				var xf := AirPath.parked(o.a, 200 + g2, t)
				for b: Array in Airliner.boxes(t):
					var h := _hits(xf * Transform3D(Basis(), (b[0] as Vector3) + Vector3(0, 0.3, 0)), b[1])
					if not h.is_empty():
						bad.append("%s %d: %s" % [t, g2, (h[0]["collider"] as Node).name])
				var sp: Dictionary = Air.TYPES[t]
				if not _hits((o.fr as Transform3D) * Transform3D(Basis(), Vector3(Air.gate_x(id, 200 + g2), 4.4, 195.0)), Vector3(float(sp["span"]), 6.0, 90.0)).is_empty():
					bad.append("way %d" % g2)
				var y := w.gen.height_at((o.fr * Vector3(Air.gate_x(id, 200 + g2), 0, 120.0)).x, (o.fr * Vector3(Air.gate_x(id, 200 + g2), 0, 120.0)).z)
				if absf(y - o.fr.origin.y) > 0.6:
					bad.append("ground %d %.1f" % [g2, y - o.fr.origin.y])
		_check("stands_free_" + (id if id != "" else "home"), bad.is_empty(), str(bad.slice(0, 6)))
	var a0 := w.air.port("").fr as Transform3D
	var near := []
	for pid: String in Land.ids():
		var pc := Land.place(pid)
		if pc.is_empty():
			continue
		for sx: float in [-0.5, 0.0, 0.5]:
			for sz: float in [-0.5, 0.0, 0.5]:
				var q3 := a0.affine_inverse() * (Land.frame(pid) * Vector3(sx * float(pc["w"]), 0, sz * float(pc["d"])))
				if q3.x > Air.gate_x("", 200) - 34.0 and q3.x < Air.gate_x("", 203) + 34.0 and q3.z > 87.0 and q3.z < 244.0:
					near.append("%s %s" % [pid, q3.round()])
	_check("no_plot_under_it", near.is_empty(), "x from %.0f: %s" % [Air.gate_x("", 200) - 32.0, str(near)])
	var pl2: Dictionary = Haul.planes()[1]
	var leg: Dictionary = pl2["legs"][0]
	Game.skip_hours(fposmod(float(leg["dep"]) - 0.5 - Game.time_hours, 24.0))
	var o2 := w.air.port("")
	w.teleport(o2.fr * Vector3(Air.gate_x("", 201) - 45.0, 0.5, 105.0), -PI * 0.5)
	var there := await _until(func() -> bool: return w.air.planes.values().any(func(s: Dictionary) -> bool: return String(s["f"]["al"]) == "HC" and int(s["g"]) == 201 and bool(s.get("docked", false))), 60.0)
	_check("stands_there", there, str(w.air.planes.keys()))
	await _secs(1.0)
	var mine := w.air.planes.values().filter(func(s: Dictionary) -> bool: return String(s["f"]["al"]) == "HC" and int(s["g"]) == 201)
	if not mine.is_empty():
		var n: Airliner = mine[0]["node"]
		_check("at_its_stand", (o2.fr.affine_inverse() * n.global_position).x > Air.gate_x("", 200) - 5.0, str(o2.fr.affine_inverse() * n.global_position))
	_check("sell", Haul.sell_plane(int(Haul.planes()[0]["id"])) == "" and Haul.planes().size() == 3)
	await _secs(1.0)

# ------------------------------------------------------------------ the logistics centre
func _cargo_hub() -> void:
	_firm_up(["box", "cool", "long"])
	var most := Haul.most()
	var id := _have("hub", false)
	_check("more_room", Haul.most() == most + 8 and Haul.room() == 40.0 and Haul.home() == id, "%d %.0f %s" % [Haul.most(), Haul.room(), Haul.home()])
	var f0 := Haul.fuel_cost("box", 10.0)
	id = _have("hub")
	_check("parts", Haul.most() == most + 26 and Haul.room() == 280.0 and Haul.fuel_cost("box", 10.0) < f0 * 0.75, "%d %.0f" % [Haul.most(), Haul.room()])
	_check("earns", Firm.estimate(id) > 0, "%d a day" % Firm.estimate(id))
	# goods into the store and out again
	Haul.co()["auto"] = false
	for u: Dictionary in Haul.trucks():
		u["place"] = id
	_check("to_store", Haul.trade("tech", 18.0, "0", "store") == "")
	_check("too_much", Haul.trade("tech", 900.0, "0", "store") != "")
	Game.skip_hours(20.0)
	_check("stored", absf(Haul.stored() - 18.0) < 4.0 and Haul.moving().is_empty(), "%.1f" % Haul.stored())
	var t := Haul.stored()
	_check("from_store", Haul.trade("tech", t, "store", "7") == "" and Haul.stored() < 0.1)
	var m0 := Game.funds()
	Game.skip_hours(20.0)
	_check("sold", Haul.moving().is_empty() and Game.funds() > m0 + 100000, "%d" % (Game.funds() - m0))
	_check("cold", Haul.trade("fruit", 8.0, "2", "store") == "")
	# the place itself
	w.teleport(Land.frame(id) * Vector3(19, 0.3, 14), 0.0)
	await _secs(3.0)
	var info: Dictionary = w.empire.sites[id]["info"]
	_check("own_trucks", (info["cars"] as Array).any(func(c: Dictionary) -> bool: return String(c["key"]) == "h0"), str((info["cars"] as Array).map(func(c: Dictionary) -> String: return c["key"])))
	var z1 := -float(Land.place(id)["d"]) * 0.5 + 31.0
	for p: Array in [["office", Vector3(19, 0.3, z1 + 5.0), Vector3(19, 0, z1 - 4.0)], ["gate", Vector3(10.6, 0.3, z1 + 6.0), Vector3(10.6, 0, z1 - 2.4)], ["sort", Vector3(26.0, 0.3, z1 - 17.2), Vector3(12.0, 0, z1 - 17.2)], ["cold", Vector3(-27.0, 0.3, z1 - 17.4), Vector3(-20.6, 0, z1 - 17.4)]]:
		w.teleport(Land.frame(id) * (p[1] as Vector3), 0.0)
		await _secs(0.6)
		var d := await _stroll(id, p[2], 8.0)
		_check("walk_" + String(p[0]), d < 1.0 and w.player.is_on_floor(), "%.1f at %s" % [d, (Land.frame(id).affine_inverse() * w.player.global_position).round()])
	w.teleport(Land.frame(id) * Vector3(16.5, 0.3, z1 - 4.4), 0.0)
	await _secs(0.8)
	var pr := w.life.prompt(w.player.global_position, true)
	_check("desk", String(pr.get("text", "")).begins_with("Диспетчерская"), str(pr.get("text", "")))
	if pr.has("act"):
		(pr["act"] as Callable).call()
		await _frames(5)
		_check("desk_opens", w.hud.overlay.get_child_count() > 0 and w.hud.overlay.get_child(0) is PhoneUI and (w.hud.overlay.get_child(0) as PhoneUI).stack.size() >= 3)
		w.hud.close_all()

# ------------------------------------------------------------------ the pages
func _cargo_ui() -> void:
	w.hud.open_phone("firm", "cargo")
	await _frames(4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("ui_start", ph.stack.size() >= 3 and ph.body.get_child_count() > 3 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
	_firm_up(["box", "cool", "flat", "tank", "van"])
	Land.st()["port1"] = {"kind": "", "land_paid": 0, "since": 1}
	_have("hub")
	Haul.buy_plane("b737f", "used", "palma")
	Haul.add_route("10", "9", "food", "wood")
	Haul.st()["stock"]["tech"] = {"t": 12.0, "paid": 190000.0}
	Game.skip_hours(30.0)
	Haul.trade("cloth", 16.0, "0", "4")
	Haul.restock(12)
	var f := PhoneCargo.at(ph, w)
	var u := int(Haul.trucks()[0]["id"])
	for p: Array in [["home", f.home], ["offers", f.offers], ["order", f.order.bind(int(Haul.st()["offers"][0]["id"]))], ["fleet", f.fleet], ["shop_trucks", f.shop_trucks], ["truck", f.truck.bind(u)], ["crew", f.crew], ["contracts", f.contracts],
		["contract", f.contract.bind(int(Haul.routes()[0]["id"]))], ["new_goods", f.new_goods], ["new_where", f.new_where.bind("food", "10")], ["trade", f.trade], ["market", f.market.bind("tech")], ["market_to", f.market_to.bind("tech", "0")],
		["deal", f.deal.bind("cloth", "0", "4")], ["sell_from", f.sell_from.bind("tech")], ["air", f.air], ["buy_air", f.buy_air.bind("b777f")], ["look", f.look]]:
		if not is_instance_valid(ph) or ph.is_queued_for_deletion() or w.hud.overlay.get_child_count() == 0:
			w.cargo.give_up()
			w.hud.open_phone("firm", "cargo")
			await _frames(4)
			ph = w.hud.overlay.get_child(0)
			PhoneCargo.at(ph, w)
		ph.push(String(p[0]), Callable(PhoneCargo.at(ph, w), (p[1] as Callable).get_method()).bindv((p[1] as Callable).get_bound_arguments()))
		await _frames(4)
		_check("ui_" + String(p[0]), ph.body.get_child_count() >= 2 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
		for b in _pressable(ph.body).slice(0, 12):
			if is_instance_valid(b):
				(b as BaseButton).pressed.emit()
				await _frames(1)
		if is_instance_valid(ph) and not ph.is_queued_for_deletion():
			while ph.stack.size() > 3:
				ph.back()
	w.cargo.give_up()
	w.hud.close_all()
	w.hud.open_phone("firm")
	await _frames(3)
	w.hud.close_all()

func _cargo_save() -> void:
	Game.money = 2000000000
	Game.life.erase("haul")
	_check("empty", not Haul.founded() and Haul.worth() == 0 and Haul.book().is_empty() and Haul.legs().is_empty() and Haul.trucks().is_empty() and Haul.mats_k() == 1.0)
	Game.skip_hours(26.0)
	await _secs(0.6)
	_check("still_empty", not Haul.founded() and not Game.life.has("haul"))
	_firm_up(["box", "tank", "van"])
	Haul.buy_plane("b737f", "used", "palma")
	Haul.add_route("10", "9", "food")
	Haul.trucks()[0]["route"] = int(Haul.routes()[0]["id"])
	Haul.trade("cloth", 8.0, "0", "4")
	Haul.restock(9)
	Game.skip_hours(3.0)
	var bef := [Haul.trucks().size(), Haul.people().size(), (Haul.st()["offers"] as Array).size(), Haul.worth()]
	Game.life["haul"] = JSON.parse_string(JSON.stringify(Game.life["haul"]))
	Haul.rev += 1
	_check("json", bef == [Haul.trucks().size(), Haul.people().size(), (Haul.st()["offers"] as Array).size(), Haul.worth()], str(bef))
	_check("driver_kept", not Haul.person(int(Haul.trucks()[0]["man"])).is_empty())
	var r0 := int(Haul.co()["runs"])
	Game.skip_hours(50.0)
	await _secs(0.6)
	_check("goes_on", int(Haul.co()["runs"]) > r0 and (Haul.co()["log"] as Array).size() >= 2, "%d → %d" % [r0, int(Haul.co()["runs"])])
	_check("slot", w.try_save(3))

# ------------------------------------------------------------------ pictures
func _cargo_shots() -> void:
	Game.time_hours = 13.0
	_firm_up(["box", "cool", "flat", "tank", "long", "van"].slice(0, 5))
	var id := _have("hub")
	Haul.buy("van", "new")
	var only := OS.get_environment("ONLY")
	if only in ["", "trucks"]:
		w.teleport(Land.frame("air2") * Vector3(0, 0.5, 0), 0.0)
		await _secs(2.0)
		var fr := Land.frame("air2")
		var i := 0
		for t: String in Haul.ORDER:
			var v := w.spawner.spawn(String(Haul.TYPES[t]["model"]), fr * Vector3(-20 + i * 7.0, 0.8, -4), atan2(fr.basis.z.x, fr.basis.z.z) + 2.6, Vehicle.Mode.PARKED, Color("ea580c"), Color("f4f5f2"))
			CargoWorld.dress(v, "Дальний Свет")
			i += 1
		await _secs(1.5)
		for q: Array in [["front", Vector3(-3, 4.0, 22)], ["back", Vector3(4, 8.0, -30)]]:
			w.player.visible = false
			var cam := Camera3D.new()
			add_child(cam)
			cam.look_at_from_position(fr * (q[1] as Vector3), fr * Vector3(-2, 1.5, -8))
			cam.fov = 75.0
			cam.make_current()
			await _secs(0.6)
			await _shot(String(q[0]))
			cam.queue_free()
	if only in ["", "air"]:
		for q2: Array in [["b737f", "palma"], ["b777f", "aurora"]]:
			Haul.buy_plane(q2[0], "used", q2[1])
		var leg: Dictionary = Haul.planes()[1]["legs"][0]
		Game.skip_hours(fposmod(float(leg["dep"]) - 0.4 - Game.time_hours, 24.0))
		var o := w.air.port("")
		w.teleport(o.fr * Vector3(Air.gate_x("", 201) - 45.0, 0.5, 145.0), 0.0)
		await _secs(6.0)
		var c2 := Camera3D.new()
		add_child(c2)
		c2.look_at_from_position(o.fr * Vector3(Air.gate_x("", 201) - 70.0, 24.0, 190.0), o.fr * Vector3(Air.gate_x("", 201) + 10.0, 2.0, 110.0))
		c2.make_current()
		await _secs(0.5)
		await _shot("air")
		c2.queue_free()
	if only in ["", "ui"]:
		Game.skip_hours(26.0)
		Haul.restock(12)
		w.hud.open_phone("firm", "cargo")
		await _secs(0.5)
		await _shot("ui_home")
		var ph: PhoneUI = w.hud.overlay.get_child(0)
		var f := PhoneCargo.at(ph, w)
		for p: Array in [["offers", f.offers], ["truck", f.truck.bind(int(Haul.trucks()[0]["id"]))], ["trade", f.trade]]:
			ph.push(String(p[0]), p[1])
			await _secs(0.4)
			await _shot("ui_" + String(p[0]))
	if only in ["", "hub"]:
		var fr2 := Land.frame(id)
		for q3: Array in [["hub", Vector3(48, 20, 30), Vector3(-6, 2, -14)], ["yard", Vector3(-30, 5, 24), Vector3(6, 2, -22)]]:
			w.teleport(fr2 * Vector3(16, 0.4, 0), 0.0)
			await _secs(4.0)
			w.player.visible = false
			var c3 := Camera3D.new()
			add_child(c3)
			c3.look_at_from_position(fr2 * (q3[1] as Vector3), fr2 * (q3[2] as Vector3))
			c3.fov = 72.0
			c3.make_current()
			await _secs(0.5)
			await _shot(String(q3[0]))
			c3.queue_free()
