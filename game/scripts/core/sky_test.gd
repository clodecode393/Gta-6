extends "res://scripts/core/isle_test.gd"
## Tests of the own airline, private jets, VIP terminals, the hangar and the car park of the airport:
## --autotest=sky_line | sky_place | sky_jet | sky_park | sky_ui | sky_save | sky_all; sky_shots takes pictures

const SKY := ["sky_line", "sky_place", "sky_jet", "sky_park", "sky_ui", "sky_save", "sky_heli", "sky_fly"]

func _groups() -> Array:
	return SKY + (["sky_shots"] if mode == "sky_shots" else [])

## a row wider than the telephone: its text, or ""
func _wide(ph: PhoneUI) -> String:
	for c in ph.body.get_children():
		if c is Control and (c as Control).visible and (c as Control).get_combined_minimum_size().x > ph.body.size.x + 2.0:
			return "%s %d > %d" % [(c as Control).get("text"), int((c as Control).get_combined_minimum_size().x), int(ph.body.size.x)]
	return ""

func _airline() -> void:
	Game.money = 2000000000
	_check("found", Wings.found("Крылья Мирадо") == "" and Wings.founded() and Air.LINES.has("MY"), str(Wings.al().get("code", "")))

## no two aeroplanes at one gate, no two on one runway at a time
func _clash() -> String:
	var at := {}
	for l: Dictionary in Air.legs():
		var k := "%s:%d" % [l["from"], int(l["g0"])]
		if not at.has(k):
			at[k] = []
		(at[k] as Array).append([fposmod(float(l["dep"]) - float(l["turn"]) - 0.2, 24.0), float(l["turn"]) + 0.2, l["no"]])
	for k: String in at:
		var l2: Array = at[k]
		for i in l2.size():
			for j in l2.size():
				if i != j:
					var d := fposmod(float(l2[j][0]) - float(l2[i][0]), 24.0)
					if d < float(l2[i][1]) - 0.05:
						return "%s: %s and %s" % [k, l2[i][2], l2[j][2]]
	return ""

# ------------------------------------------------------------------ the airline in numbers
func _sky_line() -> void:
	var n0 := Air.legs().size()
	_check("old_table", _clash() == "", "%d flights, %s" % [n0, _clash()])
	_airline()
	_check("found_twice", Wings.found("Вторая") != "")
	# as many aeroplanes as the airports take
	var put := []
	var left := []
	for t: String in ["a320", "b737", "a320", "b787", "a330", "a350", "b777", "a320", "b747", "a380", "b737", "a320"]:
		_check("buy_%d" % (put.size() + left.size()), Wings.buy(t, ["used", "lease", "new"][put.size() % 3]) == "")
		var u: Dictionary = Wings.fleet()[-1]
		var best := []
		var bg := -999999999999
		for q: Array in Wings.pairs():
			if not Air.plan(t, q[0], q[1], int(u["id"])).is_empty():
				var g := Wings.guess(u, q[0], q[1])
				if g > bg:
					bg = g
					best = q
		if best.is_empty():
			left.append(t)
			continue
		var err := Wings.assign(int(u["id"]), best[0], best[1])
		put.append("%s %s-%s %d flights, guess %d" % [t, best[0], best[1], (u["legs"] as Array).size(), bg])
		_check("assign_%d" % put.size(), err == "" and (u["legs"] as Array).size() >= 2, err)
	print("LINE ", "\nLINE ".join(put), "\nLINE no room: ", left)
	_check("room", put.size() >= 6, "%d of 12 got a line" % put.size())
	_check("no_clash", _clash() == "", _clash())
	_check("too_many", Wings.buy("a320", "used") != "")
	_check("merged", Air.legs().size() == n0 + Wings.legs().size() and Wings.legs().size() > 10, "%d + %d" % [n0, Wings.legs().size()])
	# they are on the boards of the airports from tomorrow on, one can buy a ticket (nothing to pay)
	var mine := {}
	for f: Dictionary in Air.board("", Air.now() + 6.0, 80):
		if String(f["al"]) == "MY":
			mine = f
	_check("on_board", not mine.is_empty() and Air.fare(mine, "biz") == 0, str(mine.get("no", "")))
	var m0 := Game.funds()
	_check("ticket", Air.buy(mine, "biz") == "" and Game.funds() == m0 and Air.tickets().size() == 1)
	_check("seats_taken", Air.taken(mine).size() > 5)
	# three days: the money is that of a real little airline
	var before := Bank.balance() + Game.money
	var sums := []
	for d in 4:
		Game.skip_hours(24.0)
		var lg: Dictionary = Wings.al()["log"][0]
		sums.append("%d flights %d pax load %.2f rev %d cost %d wage %d rent %d fix %d profit %d" % [lg["n"], lg["pax"], lg["load"], lg["rev"], lg["cost"], lg["wage"], lg["rent"], lg["fix"], lg["profit"]])
	print("LINE day ", "\nLINE day ".join(sums), "\nLINE estimate ", Wings.estimate())
	var lg2: Dictionary = Wings.al()["log"][0]
	_check("days", int(lg2["n"]) == Wings.legs().size() and int(lg2["pax"]) > 500, sums[-1])
	# (repairs come in lumps: the average of the full days)
	var avg := 0.0
	for q3: Dictionary in Wings.al()["log"].slice(0, 3):
		avg += float(int(q3["profit"]) + int(q3["tax"])) / 3.0
	_check("estimate", absf(float(Wings.estimate()) - avg) < maxf(absf(avg), 40000.0) * 0.35, "%d / %d" % [Wings.estimate(), avg])
	_check("balance", int(lg2["profit"]) > 0 and int(lg2["profit"]) < 1500000, str(lg2["profit"]))
	_check("rep", float(Wings.al()["rep"]) > 40.0, "%.1f" % Wings.al()["rep"])
	# dearer: fewer fly; the reputation, the service and the advertisement bring them
	var u0: Dictionary = Wings.fleet()[0]
	var l0 := Wings.load_of(u0["line"][0], u0["line"][1], 0.8)
	var l1 := Wings.load_of(u0["line"][0], u0["line"][1], 1.6)
	_check("fares", l0 > l1 * 1.15, "%.2f %.2f" % [l0, l1])
	var li := Wings.liking()
	_check("ad", Wings.advertise() == "" and Wings.liking() > li * 1.1)
	# worn out: it stays on the ground; repaired it flies again
	u0["cond"] = 10.0
	Wings.al()["auto"] = false
	Game.skip_hours(48.0)
	_check("cancelled", int(Wings.al()["log"][0]["off"]) == (u0["legs"] as Array).size(), str(Wings.al()["log"][0]["off"]))
	_check("fix", Wings.fix_cost(u0) > 0 and Wings.fix(int(u0["id"])) == "" and float(u0["cond"]) == 100.0)
	_check("books", Firm.books().any(func(b: Array) -> bool: return String(b[0]) == "Авиакомпания") and Wings.worth() > 1000000, str(Wings.worth()))
	# off the line, sold
	var n1 := Air.legs().size()
	Wings.assign(int(u0["id"]), "", "")
	_check("unassign", Air.legs().size() < n1 and (u0["legs"] as Array).is_empty())
	var n2 := Wings.fleet().size()
	_check("sell", Wings.sell(int(u0["id"])) == "" and Wings.fleet().size() == n2 - 1)
	Wings.set_look("tail", "c62828")
	Wings.set_look("name", "Бриз")
	_check("look", (Air.LINES["MY"]["tail"] as Color).is_equal_approx(Color("c62828")) and String(Air.LINES["MY"]["name"]) == "Бриз")
	# an own flight in the world: an aeroplane in these colours stands at its gate
	var o := w.air.port("")
	w.teleport(o.fr * Vector3(0, 0.2, -20.0), 0.0)
	var seen := false
	for l3: Dictionary in Air.legs():
		if String(l3["al"]) == "MY" and String(l3["from"]) == "":
			Game.skip_hours(fposmod(float(l3["dep"]) - 0.35 - Game.time_hours, 24.0))
			for i in 240:
				await _frames(3)
				w.air.refresh()
				seen = w.air.planes.values().any(func(q: Dictionary) -> bool: return String(q["f"]["al"]) == "MY")
				if seen:
					break
			break
	_check("at_gate", seen, str(w.air.planes.keys()))

# ------------------------------------------------------------------ the places
func _hits(xf: Transform3D, size: Vector3) -> Array:
	var sh := BoxShape3D.new()
	sh.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = xf
	q.collision_mask = Layers.WORLD | Layers.PROP
	return w.get_world_3d().direct_space_state.intersect_shape(q, 8)

func _sky_place() -> void:
	Game.money = 2000000000
	Game.time_hours = 12.0
	_check("hangar", Wings.build_hangar() == "" and Wings.hangar() == 1)
	for id: String in Air.PORTS:
		var o := w.air.port(id)
		var a := o.a
		var x := SkyBuild.vip_x(a)
		w.teleport(o.fr * Vector3(x, 0.3, 4.0), PI)
		await _secs(2.0)
		_check("vip_" + id, w.air.sky.kits.has("vip:" + id), str(w.air.sky.kits.keys()))
		# (nothing else stands where the terminal and the stands are)
		if id == "":
			_check("park_there", w.air.sky.kits.has("park") and w.air.sky.kits.has("hangar"))
		var bad := []
		for g in Wings.STANDS:
			for t: String in ["bbj"]:
				var xf := AirPath.parked(a, 100 + g, t)
				for b: Array in Airliner.boxes(t):
					if not _hits(xf * Transform3D(Basis(), (b[0] as Vector3) + Vector3(0, 0.25, 0)), b[1]).is_empty():
						bad.append("V%d" % (g + 1))
				var sp: Dictionary = Air.TYPES[t]
				if not _hits(xf * Transform3D(Basis(), Vector3(0, float(sp["sill"]) + 0.2, 3.0)), Vector3(float(sp["span"]), 1.0, 9.0)).is_empty():
					bad.append("wings V%d" % (g + 1))
				if not _hits(xf * Transform3D(Basis(), Vector3(0, 6.2, 18.0)), Vector3(0.6, 11.2, 8.0)).is_empty():
					bad.append("fin V%d" % (g + 1))
				# and the way back to the taxiway
				if not _hits((o.fr as Transform3D) * Transform3D(Basis(), Vector3(Air.gate_x(id, 100 + g), 4.2, 195.0)), Vector3(float(sp["span"]), 6.0, 90.0)).is_empty():
					bad.append("way V%d" % (g + 1))
		_check("stands_free_" + id, bad.is_empty(), str(bad))
		# on foot from the street through the house to the apron
		w.teleport(o.fr * Vector3(x, 0.3, 4.0), PI)
		await _secs(0.8)
		var d := await _walk_to(o, Vector3(x, 0, 24.0))
		_check("walk_in_" + id, d < 1.0 and o.here().y > 0.05 and o.here().y < 0.6, "%.1f %s" % [d, o.here()])
		var got := w.life.prompt(o.fr * Vector3(x + 8.4, 0.3, 28.0), true)
		_check("desk_" + id, String(got.get("text", "")) == "Стойка частной авиации", str(got.get("text", "")))
		d = await _walk_to(o, Vector3(x, 0, 60.0), 14.0)
		_check("walk_out_" + id, d < 1.0, "%.1f %s" % [d, o.here()])
	w.air.sky.refresh()
	_check("crew", w.air.sky.kits.size() >= 1, str(w.air.sky.kits.keys()))

# ------------------------------------------------------------------ a jet of one's own
func _sky_jet() -> void:
	Game.money = 2000000000
	Game.time_hours = 10.0
	w.sky.set_weather("clear", true)
	var o := w.air.port("")
	var sk := w.air.sky
	var types := OS.get_environment("ONLY").split(",", false) if OS.get_environment("ONLY") != "" else PackedStringArray(Air.JET_ORDER)
	for t: String in types:
		w.teleport(o.fr * Vector3(SkyBuild.vip_x(o.a), 0.3, 30.0), PI)
		await _secs(1.0)
		_check(t + "_buy", Wings.buy_jet(t, "new") == "")
		var j: Dictionary = Wings.jets()[-1]
		var id := int(j["id"])
		await sk.ride(id)
		await _secs(2.4)
		_check(t + "_there", sk.jets.has(id) and (sk.jets[id]["node"] as Airliner).door > 0.95, "stand %d" % int(j["g"]))
		var foot := (sk.jets[id]["node"] as Node3D).global_transform * Airliner.foot(t)
		_check(t + "_limo", w.player.global_position.distance_to(foot) < 4.0, "%.1f m" % w.player.global_position.distance_to(foot))
		await _walk_to(o, o.inv * foot)
		var pr := w.life.prompt(w.player.global_position, true)
		_check(t + "_prompt", String(pr.get("text", "")).begins_with("Подняться на борт"), str(pr.get("text", "")))
		sk.board(id)
		await _secs(0.5)
		var fl := w.air.flight as JetFlight
		_check(t + "_aboard", fl != null and w.player.ride == fl, "")
		if fl == null:
			continue
		var c := fl.cabin as JetCabin
		_check(t + "_floor", c.floor_at(fl.local, fl.local.y) > 0.0, str(fl.local))
		# every seat, bed, kitchen and shower can be reached on foot from the door
		var lost := []
		for s: String in c.plan["seats"]:
			var goal := c.aisle_of(s)
			if not _reach(c, c.door_pos(), goal):
				lost.append(s)
			fl.local = goal
			if c.seat_near(goal) == "":
				lost.append("far " + s)
		var kinds := {}
		for b: Array in c.plan["blocks"]:
			kinds[b[5]] = false
		for z: Dictionary in c.zones:
			var r: Rect2 = z["r"]
			for ix in 5:
				for iz in 9:
					var q := Vector3(lerpf(r.position.x, r.end.x, ix / 4.0), c.shape.sill, lerpf(r.position.y, r.end.y, iz / 8.0))
					var bn := c.block_near(q)
					if bn != "" and kinds.has(bn) and not bool(kinds[bn]) and _reach(c, c.door_pos(), q):
						kinds[bn] = true
		for k: String in kinds:
			if not bool(kinds[k]) and k in ["galley", "wc", "shower", "tv", "bar", "desk"]:
				lost.append(k)
		_check(t + "_rooms", lost.is_empty(), "%d seats, %s, not reached %s" % [c.plan["seats"].size(), kinds.keys(), lost])
		# seats lie inside the body
		var out := []
		for s2: String in c.plan["seats"]:
			var q2 := c.seat_xf(s2).origin
			if absf(q2.x) + 0.3 > c.shape.half_at(q2.z + c.shape.ln, q2.y + 0.5):
				out.append(s2)
		_check(t + "_seats_in", out.is_empty(), str(out))
		fl.local = c.door_pos()
		_check(t + "_where", String(fl.prompt().get("text", "")) == "Выйти из самолёта", str(fl.prompt().get("text", "")))
		# where to: one airport after the other
		var to := String({"praetor": "palma", "challenger": "sapphire", "g700": "fuego", "bbj": "aurora"}[t])
		_check(t + "_no_self", not fl.choose(String(j["at"])))
		var m0 := Game.funds()
		_check(t + "_go", fl.choose(to) and m0 - Game.funds() == Wings.fuel(t, "", to), "fuel %d" % (m0 - Game.funds()))
		await _secs(1.0)
		await _fly(fl, t)
		if not is_instance_valid(fl):
			continue
		_check(t + "_arrived", fl.arrived and String(j["at"]) == to and int(j["n"]) == 1, "%s %s" % [fl.arrived, j["at"]])
		_check(t + "_vip_there", sk.kits.has("vip:" + to))
		fl.stand()
		await _secs(2.5)
		_check(t + "_steps", fl.node.door > 0.95, "%.2f" % fl.node.door)
		fl.local = c.door_pos()
		fl.leave()
		await _secs(1.0)
		var o2 := w.air.port(to)
		var h := o2.here()
		_check(t + "_off", w.air.flight == null and w.player.ride == null and absf(h.y) < 0.6 and h.z > 95.0 and h.z < 130.0 and w.player.visible, str(h))
		_check(t + "_waits", sk.jets.has(id) and String(sk.jets[id]["at"]) == to)
		# back at once in the same aeroplane, with the short way
		sk.board(id)
		await _secs(0.4)
		fl = w.air.flight as JetFlight
		_check(t + "_again", fl != null and fl.choose(""))
		await _secs(0.5)
		fl.sit()
		await _secs(3.0)
		_check(t + "_left", fl.x >= 0.0, "%.1f" % fl.x)
		await fl.skip_to(true)
		for i in 400:
			if fl.arrived:
				break
			await _frames(2)
		_check(t + "_home", fl.arrived and String(j["at"]) == "", str(j["at"]))
		await _secs(2.5)
		fl.leave()
		await _secs(0.6)
		_check(t + "_done", w.air.flight == null and int(j["n"]) == 2, str(j["n"]))
	# hired, with a crew: one way, paid at the start
	sk.order("challenger", "")
	_check("hire", not sk.hired.is_empty())
	await sk.ride(-1)
	await _secs(2.4)
	sk.board(-1)
	await _secs(0.4)
	var hf := w.air.flight as JetFlight
	var m1 := Game.funds()
	_check("hire_go", hf != null and hf.choose("palma") and m1 - Game.funds() == Wings.hire_price("challenger", "", "palma"), str(m1 - Game.funds()))
	hf.sit()
	await _secs(3.2)
	await hf.skip_to(true)
	for i2 in 400:
		if hf.arrived:
			break
		await _frames(2)
	await _secs(2.5)
	hf.leave()
	await _secs(0.5)
	_check("hire_there", w.air.flight == null and bool(sk.hired.get("done", false)))
	w.teleport(w.air.port("").fr * Vector3(0, 0.3, -20.0), 0.0)
	await _secs(1.5)
	_check("hire_gone", sk.hired.is_empty())
	# let out by the day, called from another airport
	if Wings.jets().size() > 1:
		var r: Dictionary = Wings.jets()[0]
		r["rent"] = true
		Game.skip_hours(fposmod(8.0 - Game.time_hours, 24.0))
		Game.skip_hours(4.0)
		_check("rent_away", not Wings.jet_here(r) and float(r["till"]) > 0.0, "%.0f" % r["till"])
		Game.skip_hours(24.0)
		_check("rent_paid", int(r["last"]) > 0, str(r["last"]))
		r["rent"] = false
		var c0 := int(r["cond"])
		_check("call", Wings.call_jet(int(r["id"]), "aurora") == "" and String(r["at"]) == "aurora" and not Wings.jet_here(r))
		Game.skip_hours(5.0)
		_check("called", Wings.jet_here(r) and int(r["cond"]) <= c0)
		_check("service", Wings.jet_fix(int(r["id"])) == "" and float(r["cond"]) == 100.0)
		var n := Wings.jets().size()
		_check("sold", Wings.sell_jet(int(r["id"])) == "" and Wings.jets().size() == n - 1)

## one can walk there without passing through anything
func _reach(c: Cabin, from: Vector3, to: Vector3) -> bool:
	var open := [Vector2i(0, 0)]
	var seen := {Vector2i(0, 0): from}
	while not open.is_empty():
		var k: Vector2i = open.pop_front()
		var p: Vector3 = seen[k]
		if Vector2(p.x - to.x, p.z - to.z).length() < 0.24:
			return true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if seen.has(k + d):
				continue
			var q := c.walk(p, Vector3(d.x, 0, d.y) * 0.12)
			if Vector2(q.x - p.x, q.z - p.z).length() > 0.08:
				seen[k + d] = q
				open.append(k + d)
	return false

func _fly(fl: JetFlight, t: String) -> void:
	for i in 1200:
		if fl.x >= 0.0:
			break
		await _frames(1)
	var last := fl.node.global_position
	var jump := 0.0
	var top := 0.0
	var phases := {}
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(fl) and not fl.arrived and Time.get_ticks_msec() - t0 < 200000:
		var x0 := fl.x
		fl.x += 0.15
		await _frames(1)
		if not is_instance_valid(fl):
			break
		phases[fl.ph] = true
		var np := fl.node.global_position
		jump = maxf(jump, np.distance_to(last) / maxf(fl.x - x0, 0.01))
		last = np
		top = maxf(top, np.y)
	_check(t + "_smooth", jump < 330.0 and top > 400.0 and phases.size() >= 8, "fastest %.0f m/s, top %.0f m, phases %s" % [jump, top, phases.keys()])

# ------------------------------------------------------------------ the car park
func _sky_park() -> void:
	Game.money = 1000000
	Game.time_hours = 12.0
	var o := w.air.port("")
	var fr := SkyBuild.park_frame(o.a)
	w.teleport(fr * Vector3(42, 0.4, -14.0), PI)
	await _secs(6.0)
	var sk := w.air.sky
	_check("built", sk.kits.has("park") and SkyBuild.bays().size() > 200, "%d bays" % SkyBuild.bays().size())
	_check("cars", sk._busy_cars.size() > 8, "%d of %d" % [sk._busy_cars.size(), sk._want_cars.size()])
	# up to the roof and down again
	var rec := Game.add_owned_vehicle("bmw_m3", Color(0.8, 0.1, 0.1), Color.WHITE)
	var v := w.spawner.spawn_owned(int(rec["id"]), fr * Vector3(39.0, 0.6, -10.0), fr.basis.get_euler().y + PI)
	await _secs(1.0)
	w.player.enter_vehicle(v)
	await _secs(1.2)
	var way := []
	way.append_array([Vector3(39, 0, 0), Vector3(39, 0, 5.5), Vector3(36.0, 0, 8.9), Vector3(12, 0, 8.9), Vector3(5.4, 0, 12), Vector3(5.4, 0, 18), Vector3(12.0, 0, 23.8)])
	for l in 3:
		way.append_array([Vector3(22, l * 3.4, 23.9), Vector3(62, (l + 1) * 3.4, 23.9), Vector3(72.0, (l + 1) * 3.4, 23.2), Vector3(79.0, (l + 1) * 3.4, 16.0), Vector3(74.0, (l + 1) * 3.4, 8.9)])
		if l < 2:
			way.append_array([Vector3(12, (l + 1) * 3.4, 8.9), Vector3(5.4, (l + 1) * 3.4, 12), Vector3(5.4, (l + 1) * 3.4, 18), Vector3(12.0, (l + 1) * 3.4, 23.8)])
	var ok := await _follow(v, fr, way)
	_check("up", ok == "", "%s at %s" % [ok, fr.affine_inverse() * v.global_position])
	_check("roof", absf((fr.affine_inverse() * v.global_position).y - 3.4 * 3) < 1.0, "%.2f" % (fr.affine_inverse() * v.global_position).y)
	_check("whole", v.health > 940.0, "%d" % int(v.health))
	var down := [Vector3(12, 10.2, 8.9), Vector3(5.4, 10.2, 13), Vector3(5.4, 10.2, 30), Vector3(10.0, 10.2, 34.8), Vector3(66, 10.2, 34.8), Vector3(78.6, 10.2, 31), Vector3(78.6, 10.2, 24), Vector3(72, 10.2, 20.2), Vector3(62, 10.2, 20.0), Vector3(22, 6.8, 20.0)]
	ok = await _follow(v, fr, down)
	_check("down", ok == "" and absf((fr.affine_inverse() * v.global_position).y - 6.8) < 0.9, "%s at %s" % [ok, fr.affine_inverse() * v.global_position])
	# left here, fetched again, paid for every day
	v.global_transform = fr * Transform3D(Basis(Vector3.UP, PI), Vector3(39, 0.6, 9.0))
	v.linear_velocity = Vector3.ZERO
	await _secs(0.8)
	var pr := w.life.prompt(v.global_position, false)
	_check("offer", String(pr.get("text", "")).begins_with("Оставить машину"), str(pr))
	sk.park_car()
	await _secs(2.0)
	_check("left", w.player.vehicle == null and String(rec["garage"]) == "airport" and SkyWorld.own_cars().size() == 1)
	_check("shown", sk._busy_cars.values().any(func(q: Dictionary) -> bool: return int(q["rec"]["id"]) == int(rec["id"])) or sk._want_cars.values().any(func(q: Dictionary) -> bool: return int(q["rec"]["id"]) == int(rec["id"])))
	_check("name", CarMarket.place_name("airport") != "" and CarMarket.capacity("airport") == SkyWorld.PLACES)
	var m0 := Game.funds()
	SkyWorld.daily()
	_check("fee", m0 - Game.funds() == SkyWorld.FEE, str(m0 - Game.funds()))
	var v2 := sk.take_car(int(rec["id"]))
	await _secs(1.0)
	_check("taken", is_instance_valid(v2) and String(rec["garage"]) == "" and SkyWorld.own_cars().is_empty() and absf(v2.global_position.y - o.fr.origin.y) < 1.5)

func _follow(v: Vehicle, fr: Transform3D, way: Array) -> String:
	var i := 0
	var t := 0.0
	var inv := fr.affine_inverse()
	while i < way.size():
		var p := inv * v.global_position
		var g: Vector3 = way[i]
		if Vector2(p.x - g.x, p.z - g.z).length() < 2.6:
			i += 1
			t = 0.0
			continue
		t += 1.0 / 60.0
		if t > 16.0:
			v.throttle = 0.0
			return "stuck before point %d %s" % [i, g]
		var l := v.to_local(fr * g)
		var ang := atan2(l.x, -l.z)
		w.player.set_meta("auto_drive", true)
		Input.action_release("move_left")
		Input.action_release("move_right")
		v.throttle = 0.55 if v.speed < (7.5 if absf(ang) < 0.25 else 4.2) else 0.0
		v.brake = 0.5 if v.speed > (9.5 if absf(ang) < 0.25 else 5.8) else 0.0
		v.steer = clampf(ang * 1.9, -1.0, 1.0)
		v.handbrake = false
		await get_tree().physics_frame
	v.throttle = 0.0
	v.brake = 1.0
	await _secs(0.8)
	return ""

# ------------------------------------------------------------------ the pages of the telephone
func _sky_ui() -> void:
	Game.money = 2000000000
	AutoBrand.brand()["name"] = "Мирадо"
	AutoBrand.brand()["logo"] = BrandLogo.standard()
	w.hud.open_phone("firm", "sky")
	await _frames(4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("ui_start", ph.stack.size() >= 3 and ph.body.get_child_count() > 6 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
	Wings.found("Небесный Мост")
	for q: Array in [["a320", "used", "", "palma"], ["b787", "lease", "", "sapphire"], ["a380", "used", "", "aurora"]]:
		Wings.buy(q[0], q[1])
		Wings.assign(int(Wings.fleet()[-1]["id"]), q[2], q[3])
	Wings.buy_jet("g700", "used")
	Wings.jet_look(int(Wings.jets()[0]["id"]), "mark", "logo")
	Game.skip_hours(30.0)
	var f := PhoneSky.on(ph, w)
	var u := int(Wings.fleet()[0]["id"])
	var jid := int(Wings.jets()[0]["id"])
	for p: Array in [["home", f.home], ["fleet", f.fleet], ["offers", f.offers], ["plane", f.plane.bind(u)], ["lines", f.lines], ["livery", f.livery.bind("MY")], ["shop", f.shop], ["jet", f.jet.bind(jid)], ["jet_look", f.livery.bind("J%d" % jid)]]:
		ph.push(String(p[0]), p[1])
		await _frames(4)
		_check("ui_" + String(p[0]), ph.body.get_child_count() >= 3 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
		if String(p[0]) in ["livery", "jet_look", "plane", "offers"]:
			for b in _pressable(ph.body).slice(0, 9):
				if is_instance_valid(b):
					(b as BaseButton).pressed.emit()
					await _frames(1)
		ph.back()
	w.hud.close_all()
	w.hud.open_phone("firm")
	await _frames(3)
	_check("ui_books", _wide(w.hud.overlay.get_child(0)) == "")
	w.hud.close_all()
	# the desks in the VIP terminal
	var sk := w.air.sky
	w.teleport(w.air.port("").fr * Vector3(SkyBuild.vip_x(w.air.port("").a), 0.3, 28.0), 0.0)
	await _secs(1.0)
	for c: Callable in [sk.desk.bind(""), sk.charter.bind(""), sk.shop.bind(""), sk.rest.bind(""), sk.service, sk.park_take]:
		c.call()
		await _frames(3)
		var open := w.hud.menu_open()
		_check("menu_%s" % c.get_method(), open or c.get_method() == "park_take", "")
		w.hud.close_menu()
		await _frames(2)
	# a flight of an airline from here: no queue, no hall, the limousine
	var fl := _next("", 2.0, "palma")
	Air.buy(fl, "first")
	var t: Dictionary = Air.tickets()[-1]
	Game.skip_hours(float(t["t0"]) + Air.late_of(t) - Air.BOARD + 0.1 - Air.now())
	await sk.vip_flight("")
	await _secs(0.5)
	_check("vip_aboard", w.air.flight != null and w.player.ride == w.air.flight and String(t["state"]) == "checked", str(t["state"]))

# ------------------------------------------------------------------ saved games
func _sky_save() -> void:
	Game.money = 2000000000
	_check("empty", not Game.life.has("sky") and Wings.jets().is_empty() and Wings.worth() == 0 and Wings.book().is_empty())
	Wings.tick(1.0)
	Wings.daily()
	_check("untouched", not Game.life.has("sky"))
	Wings.found("Проверка")
	Wings.buy("a320", "used")
	Wings.assign(int(Wings.fleet()[0]["id"]), "", "aurora")
	Wings.buy_jet("praetor", "used")
	Wings.build_hangar()
	Game.skip_hours(26.0)
	var n := Air.legs().size()
	Game.save_game(9)
	Game.life.erase("sky")
	Wings.paint()
	_check("gone", Air.legs().size() < n and not Air.LINES.has("MY"))
	_check("load", Game.load_game(9))
	Wings.paint()
	_check("same", Wings.founded() and Air.legs().size() == n and Wings.jets().size() == 1 and Wings.hangar() == 1 and Air.LINES.has("J%d" % int(Wings.jets()[0]["id"])), "%d / %d" % [Air.legs().size(), n])
	Game.skip_hours(24.0)
	_check("goes_on", (Wings.al()["log"] as Array).size() >= 2 and int(Wings.al()["log"][0]["n"]) > 0, str(Wings.al()["log"][0]))
	Wings.assign(int(Wings.fleet()[0]["id"]), "", "palma")
	_check("line_again", (Wings.fleet()[0]["legs"] as Array).size() >= 2)
	await _secs(1.0)

# ------------------------------------------------------------------ the helicopter company
func _heli_co() -> void:
	Game.money = 2000000000
	_check("heli_found", Rotor.found("Стрекоза") == "" and Rotor.founded(), "")
	for r: String in Rotor.ROOFS:
		_check("roof_" + r, Rotor.rent_roof(r) == "" and Rotor.open_pad(r))

func _sky_heli() -> void:
	_check("none", not Rotor.founded() and Rotor.book().is_empty() and Rotor.worth() == 0 and Rotor.estimate() == 0)
	Rotor.tick(1.0)
	Rotor.daily()
	_check("untouched", not Game.life.has("sky"))
	var all := Rotor.pads()
	_check("pads", all.size() == 13, str(all.keys()))
	for id: String in all:
		var p: Vector3 = all[id]["pos"]
		if String(all[id]["kind"]) in ["roof", "hosp"]:
			var st_ := w.air.heli.street(id)
			_check("street_" + id, absf(st_.y - w.gen.height_at(st_.x, st_.z)) < 1.2 and p.y - st_.y > 20.0, "%s roof %.0f" % [st_, p.y])
	_heli_co()
	_check("no_heli", Rotor.assign(1, "tour", "port:") != "")
	for t: String in ["kolibri", "h145", "aw139", "aw139", "kolibri", "h145", "aw139"]:
		_check("buy_" + t, Rotor.buy(t) == "")
	var us := Rotor.units()
	_check("small_duty", Rotor.assign(int(us[0]["id"]), "duty", "hosp") != "")
	_check("tour", Rotor.assign(int(us[0]["id"]), "tour", "r_ori") == "")
	_check("duty", Rotor.assign(int(us[1]["id"]), "duty", "hosp") == "")
	_check("line1", Rotor.assign(int(us[2]["id"]), "line", "port:", "r_mer") == "")
	_check("line2", Rotor.assign(int(us[3]["id"]), "line", "r_mer", "r_pol") == "", "wait %.2f" % float(us[3]["wait"]))
	_check("vip", Rotor.assign(int(us[4]["id"]), "vip", "r_atl") == "")
	_check("line3", Rotor.assign(int(us[5]["id"]), "line", "port2:", "port:palma") == "")
	_check("line4", Rotor.assign(int(us[6]["id"]), "line", "port2:", "port:sapphire") == "")
	_check("taken", Rotor.assign(int(us[4]["id"]), "tour", "hosp") != "")
	_check("roof_used", Rotor.rent_roof("r_mer") != "")
	for u: Dictionary in us:
		print("LINE %s %s %s-%s ph %.2f flights %d %.2f h load %.2f guess %d" % [u["t"], u["work"], u["a"], u["b"], float(u["ph"]), Rotor.flights(u), Rotor.hours(u) if String(u["work"]) != "duty" else 0.0, Rotor.load_of(u) if String(u["work"]) in ["line", "tour"] else 0.0, Rotor.guess(u)])
		_check("pays_%d" % int(u["id"]), Rotor.guess(u) > 0)
	# never two on one pad, no jumps in the air, nothing inside a hill or a tower
	var last := {}
	var clash := ""
	var jump := 0.0
	var low := 1e9
	var into := ""
	var tall := []
	for b: Dictionary in w.gen.buildings:
		if float(b["h"]) > 30.0:
			tall.append([b["rect"], float(b["y0"]) + float(b["h"])])
	var h := 7.5
	while h < 22.0:
		var on := {}
		for u2: Dictionary in us:
			u2["from"] = 0.0
			var q := Rotor.now(u2, h)
			var id2 := int(u2["id"])
			if q.is_empty():
				last.erase(id2)
				continue
			var at: Vector3 = q["p"]
			if String(q.get("on", "")) != "":
				if on.has(q["on"]):
					clash = "%s at %.2f" % [q["on"], h]
				on[q["on"]] = true
			else:
				if float(q["sp"]) > 20.0:
					low = minf(low, at.y - maxf(w.gen.height_at(at.x, at.z), 0.0))
				for r2: Array in tall:
					if (r2[0] as Rect2).grow(2.0).has_point(Vector2(at.x, at.z)) and at.y < float(r2[1]) - 0.5:
						into = "%s %s at %s" % [u2["work"], u2["a"], at]
			if last.has(id2):
				jump = maxf(jump, (last[id2] as Vector3).distance_to(at))
			last[id2] = at
		h += 0.005
	_check("one_on_a_pad", clash == "", clash)
	_check("smooth", jump < 60.0, "%.1f m in 0.6 s" % jump)
	_check("clear", low > 35.0 and into == "", "%.0f m above the ground; %s" % [low, into])
	# a week
	var est := Rotor.estimate()
	Rotor.st()["auto"] = true
	for i in 7:
		Game.skip_hours(24.0)
	var lg: Array = Rotor.st()["log"]
	print("LINE log ", lg[0], " rep ", Rotor.st()["rep"], " guess ", est)
	_check("week", lg.size() == 7 and int(lg[0]["profit"]) > 0 and int(lg[0]["n"]) > 10, "")
	_check("like_guess", absf(float(lg[1]["profit"]) - est * (1.0 - Firm.TAX)) < absf(est) * 0.6, "%d / %d" % [int(lg[1]["profit"]), est])
	_check("book", int(Rotor.book()[0][1]) == 7 and Rotor.worth() > 1000000)
	Game.save_game(9)
	Game.life.erase("sky")
	_check("gone", not Rotor.founded())
	_check("load", Game.load_game(9) and Rotor.founded() and Rotor.units().size() == 7 and Rotor.open_pad("r_pol"))
	for k in 6:
		Rotor.unit(int(Rotor.units()[0]["id"]))["cond"] = 100.0
		_check("sell_%d" % k, Rotor.sell(int(Rotor.units()[0]["id"])) == "")
	_check("loss", Rotor.estimate() < 100000)
	await _secs(0.5)

## in the world: the pads, the lifts, as a passenger, a private flight, at the controls; the pages of the telephone
func _sky_fly() -> void:
	Game.time_hours = 7.2
	var hw := w.air.heli
	_heli_co()
	for t: String in ["kolibri", "aw139", "h145"]:
		Rotor.buy(t)
	var us := Rotor.units()
	_check("a1", Rotor.assign(int(us[1]["id"]), "line", "r_mer", "port:") == "")
	_check("a2", Rotor.assign(int(us[2]["id"]), "duty", "hosp") == "")
	for id: String in Rotor.pads():
		var k := String(Rotor.pad(id)["kind"])
		if k in ["roof", "hosp"]:
			w.teleport(hw.street(id) + Vector3(0, 0.2, 0), 0.0)
			await _secs(1.6)
			var g := w.player.global_position
			_check("street_free_" + id, g.distance_to(hw.street(id)) < 1.6, "%s / %s" % [g, hw.street(id)])
			await hw.lift(id, true)
			await _secs(1.0)
			_check("lift_" + id, absf(w.player.global_position.y - (Rotor.pad(id)["pos"] as Vector3).y) < 1.2 and w.player.global_position.distance_to(Rotor.pad(id)["pos"]) < 9.0, "%s / %s" % [w.player.global_position, Rotor.pad(id)["pos"]])
		else:
			w.teleport((Rotor.pad(id)["pos"] as Vector3) + Vector3(5, 0.4, 0), 0.0)
			await _secs(1.6)
			_check("pad_" + id, absf(w.player.global_position.y - (Rotor.pad(id)["pos"] as Vector3).y) < 0.3, "%.2f %.2f" % [w.player.global_position.y, (Rotor.pad(id)["pos"] as Vector3).y])
		var near := ""
		for v in get_tree().get_nodes_in_group("vehicles"):
			if (v as Node3D).global_position.distance_to(Rotor.pad(id)["pos"]) < 9.0:
				near = String((v as Vehicle).model_id)
		_check("pad_free_" + id, near == "" or k == "own", near)
	# the regular flight from the roof to the airport
	await hw.lift("r_mer", true)
	Game.time_hours = Rotor.OPEN + float(us[1]["ph"]) + Rotor.DWELL - 0.06
	us[1]["from"] = 0.0
	await _secs(1.2)
	_check("stands", hw.birds.has(int(us[1]["id"])) and hw.here("r_mer") == us[1], str(hw.birds.keys()))
	hw.menu("r_mer")
	await _frames(3)
	_check("menu", w.hud.menu_open())
	w.hud.close_menu()
	hw.join("r_mer", us[1], "port:")
	_check("aboard", hw.ride != null and w.player.ride == hw.ride)
	var top := 0.0
	var bad := 0.0
	var prev := w.player.global_position
	for i in 60 * 260:
		await _frames(1)
		if hw.ride == null:
			break
		top = maxf(top, w.player.global_position.y)
		bad = maxf(bad, prev.distance_to(w.player.global_position))
		prev = w.player.global_position
		if i == 400:
			hw.ride.next_camera()
		if i == 700:
			hw.ride.menu()
			await _frames(2)
			_check("ride_menu", w.hud.menu_open())
			w.hud.close_menu()
	_check("arrived", hw.ride == null and w.player.ride == null and w.player.global_position.distance_to(Rotor.pad("port:")["pos"]) < 9.0, "%s top %.0f" % [w.player.global_position, top])
	_check("even_ride", bad < 4.0, "%.2f m a frame" % bad)
	# to an island on his own, the time passes
	_check("private", hw.fly("port:", "port:palma", "h145", 100, true))
	await _secs(6.0)
	await hw.ride.skip()
	await _secs(1.0)
	_check("palma", hw.ride == null and w.player.global_position.distance_to(Rotor.pad("port:palma")["pos"]) < 9.0, str(w.player.global_position))
	await _secs(1.0)
	_check("ground", absf(w.player.global_position.y - (Rotor.pad("port:palma")["pos"] as Vector3).y) < 0.5, "%.2f" % w.player.global_position.y)
	# at the controls
	hw.pilot("port:palma", us[0])
	await _secs(1.0)
	var v2 := w.player.vehicle
	_check("pilot", v2 != null and v2.model_id == "kolibri" and bool(us[0]["out"]))
	var y0 := v2.global_position.y
	for i2 in 60 * 9:
		v2.lift_input = 1.0
		await get_tree().physics_frame
		Input.action_press("heli_up") if InputMap.has_action("heli_up") else null
	if InputMap.has_action("heli_up"):
		Input.action_release("heli_up")
	print("LINE climbed ", v2.global_position.y - y0)
	v2.global_position = (Rotor.pad("port:palma")["pos"] as Vector3) + Vector3(0, 0.4, 0)
	v2.linear_velocity = Vector3.ZERO
	await _secs(1.0)
	_check("hand_point", hw._own_flown())
	hw.hand_in()
	await _frames(3)
	_check("handed", w.player.vehicle == null and not bool(us[0]["out"]))
	# the types fly
	for t2: String in Rotor.ORDER + ["police_heli"]:
		var hv := w.spawner.spawn(t2, (Rotor.pad("port:palma")["pos"] as Vector3) + Vector3(0, 0.4, 0), 0.0, Vehicle.Mode.DRIVEN)
		await _secs(2.0)
		_check("stands_" + t2, absf(hv.global_position.y - (Rotor.pad("port:palma")["pos"] as Vector3).y) < 0.35 and hv.global_basis.y.y > 0.98, "%.2f" % (hv.global_position.y - (Rotor.pad("port:palma")["pos"] as Vector3).y))
		hv.queue_free()
		await _frames(2)
	# the telephone
	w.hud.open_phone("firm", "heli")
	await _frames(4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	var f := PhoneSky.on(ph, w)
	for p: Array in [["heli", f.heli], ["heli_shop", f.heli_shop], ["pads", f.pads], ["heli_look", f.heli_look], ["bird", f.bird.bind(int(us[1]["id"]))], ["bird2", f.bird.bind(int(us[0]["id"]))]]:
		ph.push(String(p[0]), p[1])
		await _frames(4)
		_check("ui_" + String(p[0]), ph.body.get_child_count() >= 3 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
		if String(p[0]) != "pads":
			for b in _pressable(ph.body).slice(0, 7):
				if is_instance_valid(b):
					(b as BaseButton).pressed.emit()
					await _frames(1)
		ph.back()
	w.hud.close_all()

# ------------------------------------------------------------------ pictures: ONLY=vip,hangar,park,out,in
func _sky_shots() -> void:
	Game.money = 2000000000
	Game.time_hours = float(OS.get_environment("HOUR")) if OS.get_environment("HOUR") != "" else 11.0
	w.sky.set_weather("clear", true)
	w.hud.visible = false
	var only := OS.get_environment("ONLY").split(",", false)
	var want := func(k: String) -> bool: return only.is_empty() or k in only
	Wings.found("Крылья Мирадо")
	Wings.buy("a320", "used")
	Wings.assign(int(Wings.fleet()[0]["id"]), "", "aurora")
	Wings.build_hangar()
	for t: String in Air.JET_ORDER:
		Wings.buy_jet(t, "new")
	var jl := Wings.jets()
	for q: Array in [[1, "tail", "c62828"], [1, "mark", "sun"], [2, "body", "14284f"], [2, "line", "f9c22e"], [2, "tail", "f9c22e"], [3, "tail", "1b1c20"], [0, "mark", "logo"], [3, "mark", "logo"], [3, "logo", {"shape": "wings", "sign": "plane", "text": "", "c1": "f9c22e", "c2": "7a1020"}]]:
		Wings.jet_look(int(jl[q[0]]["id"]), q[1], q[2])
	var trims := ["ocean", "night", "cream", "ruby"]
	for i in 4:
		jl[i]["trim"] = trims[i]
	var port_ := OS.get_environment("PORT")
	var o := w.air.port(port_)
	var x := SkyBuild.vip_x(o.a)
	w.teleport(o.fr * Vector3(x, 0.3, 24.0), PI)
	await _secs(9.0)
	w.player.visible = false
	var f := o.fr
	var views := {}
	if want.call("vip"):
		views.merge({"vip_street": [Vector3(x - 22, 8, -26), Vector3(x, 2, 20), 62.0], "vip_door": [Vector3(x - 3, 2.2, 6), Vector3(x, 2.2, 30), 70.0], "vip_in": [Vector3(x + 2, 2.4, 18.5), Vector3(x - 8, 1.2, 34), 80.0], "vip_desk": [Vector3(x - 2, 2.2, 24), Vector3(x + 11, 1.4, 29), 75.0],
			"vip_bar": [Vector3(x - 7, 2.0, 27), Vector3(x - 17, 1.4, 20), 75.0], "vip_out": [Vector3(x + 26, 9, 82), Vector3(x - 4, 1, 60), 65.0]})
	if want.call("hangar"):
		views.merge({"hangar_out": [Vector3(-300, 14, 205), Vector3(-330, 5, 120), 62.0], "hangar_in": [Vector3(-290, 4.5, 146), Vector3(-345, 3, 100), 78.0], "hangar_desk": [Vector3(-322, 2.4, 103), Vector3(-316, 2.6, 92), 72.0], "hangar_back": [Vector3(-300, 7, 62), Vector3(-332, 5, 92), 65.0]})
	if want.call("park"):
		views.merge({"park_out": [Vector3(-280, 16, -56), Vector3(-330, 5, 0), 62.0], "park_gate": [Vector3(-334, 3, -40), Vector3(-330, 2.6, -20), 65.0], "park_in": [Vector3(-332, 1.8, -17), Vector3(-362, 1.6, -4), 78.0], "park_ramp": [Vector3(-358, 2.0, -2), Vector3(-330, 3, -1.5), 75.0],
			"park_roof": [Vector3(-296, 13.6, -14), Vector3(-350, 10, 2), 75.0], "park_l2": [Vector3(-296, 5.3, -15), Vector3(-350, 4, -12), 75.0]})
	for k: String in views:
		_cam(f * (views[k][0] as Vector3), f * (views[k][1] as Vector3), views[k][2])
		await _secs(2.6)
		await _shot(k)
	if want.call("rescue"):
		await _rescue_shots()
	if want.call("heli") or want.call("ride"):
		await _heli_shots()
	if want.call("out") or want.call("in"):
		for i2: int in ([0, 3] if want.call("tail") else [0, 1, 2, 3]):
			var j: Dictionary = jl[i2]
			var id := int(j["id"])
			var t := String(j["t"])
			w.player.visible = false
			w.teleport(w.air.sky.pose("", int(j["g"]), t) * (Airliner.foot(t) + Vector3(-1.5, 0.1, 0)), 0.0)
			for k2 in 200:
				await _frames(3)
				if w.air.sky.jets.has(id) and (w.air.sky.jets[id]["node"] as Airliner).door > 0.99:
					break
			var n: Airliner = w.air.sky.jets[id]["node"]
			var l := float(n.spec["l"])
			var g := n.global_transform
			if want.call("out"):
				for v: Array in [["front", Vector3(-l * 0.5, 3.4, -l * 0.85), Vector3(0, 2.4, 0), 50.0], ["side", Vector3(-l * 0.95, 3.0, 0), Vector3(0, 2.6, 0.06 * l), 55.0], ["back", Vector3(-l * 0.5, 6, l * 0.95), Vector3(0, 3, 0), 52.0], ["tail", Vector3(-l * 0.32, 6.5, l * 0.66), Vector3(0, 5.6, l * 0.42), 40.0], ["door", Airliner.foot(t) + Vector3(-5, 1.9, -3.4), Airliner.foot(t) + Vector3(1.6, 1.6, 0), 60.0]]:
					_cam(g * (v[1] as Vector3), g * (v[2] as Vector3), v[3])
					await _secs(0.6)
					await _shot("%s_%s" % [t, v[0]])
			if want.call("in"):
				var c := n.cabin_on({}) as JetCabin
				var cam := _cam(Vector3.ZERO, Vector3.FORWARD, 82.0)
				cam.near = 0.05
				cam.set_meta("close", true)
				var z0: float = -n.ln + float(n.spec["d1"])
				var y: float = float(n.spec["sill"])
				var at := z0 + 0.62
				var shots := [["door", Vector3(0.1, y + 1.5, z0 - 0.3), Vector3(0, y + 0.9, z0 + 5.0)]]
				for r: Array in JetCabin.ROOMS[t]:
					var side := 0.12 if String(r[0]) != "bed" else -0.5
					shots.append([String(r[0]), Vector3(side, y + 1.48, at - 0.35), Vector3(0.0, y + 0.8, at + float(r[1]) * 0.8)])
					at += float(r[1])
				for s: Array in shots:
					_cam(g * (s[1] as Vector3), g * (s[2] as Vector3), 84.0).near = 0.05
					c._lamp.position = (s[1] as Vector3) + Vector3(0, 0.4, 0.5)
					await _secs(0.3)
					await _shot("%s_in_%s" % [t, s[0]])
				n.cabin_off()
	w.player.visible = true

func _heli_shots() -> void:
	_heli_co()
	for t: String in Rotor.ORDER:
		Rotor.buy(t)
	var us := Rotor.units()
	us[2]["cond"] = 100.0
	Rotor.assign(int(us[0]["id"]), "tour", "port:")
	Rotor.assign(int(us[1]["id"]), "duty", "hosp")
	Rotor.assign(int(us[2]["id"]), "line", "r_mer", "port:aurora")
	for u: Dictionary in us:
		u["from"] = 0.0
	w.player.visible = false
	var n := 0
	for q: Array in [] if OS.get_environment("ONLY") == "ride" else [["port:", us[0]], ["hosp", us[1]], ["r_mer", us[2]]]:
		var u: Dictionary = q[1]
		Game.time_hours = Rotor.OPEN + float(u["ph"]) + 0.1
		var p: Vector3 = Rotor.pad(q[0])["pos"]
		w.teleport(p + Vector3(7, 0.3, 7), 0.0)
		await _secs(7.0)
		for c: Array in [["", Vector3(-9, 4.5, -11), 55.0], ["_side", Vector3(12, 2.6, 1.0), 55.0], ["_far", Vector3(24, 16, 26), 60.0]]:
			_cam(p + (c[1] as Vector3), p + Vector3(0, 1.6, 0), c[2])
			await _secs(1.2)
			await _shot("heli_%s%s" % [["r44", "h145", "aw139"][n], c[0]])
		n += 1
	w.teleport((Rotor.pad("r_mer")["pos"] as Vector3) + Vector3(5, 0.3, 4), 0.0)
	await _secs(5.0)
	Game.time_hours = Rotor.OPEN + float(us[2]["ph"]) + Rotor.DWELL - 0.04
	await _secs(1.0)
	w.air.heli.join("r_mer", us[2], "port:aurora")
	await _secs(1.0)
	if w.air.heli.ride != null:
		w.player.camera.make_current()
		for s_: float in [6.0, 14.0]:
			await _secs(s_)
			await _shot("heli_ride_%d" % int(s_))
		w.player.yaw = -1.2
		await _secs(1.0)
		await _shot("heli_ride_side")
		w.player.yaw = 0.0
		w.air.heli.ride.next_camera()
		await _secs(2.0)
		await _shot("heli_ride_out")

func _rescue_shots() -> void:
	var J := w.jobs
	for k: String in ["sea", "hill"]:
		J.force_kinds = [k]
		if w.player.vehicle != null:
			w.player.exit_vehicle(true)
		w.teleport((J.start_poi("rescue")["pos"] as Vector3) + Vector3(0, 0.3, 0), 0.0)
		await _secs(2.0)
		J.start("rescue")
		await _secs(4.0)
		w.player.enter_vehicle(J.veh)
		while J.task.is_empty():
			await _secs(0.5)
		var p: Vector3 = J.task["ppos"]
		var pose := func(h: float) -> void:
			J.veh.global_position = p + Vector3(0, h, 0)
			J.veh.global_basis = Basis()
			J.veh.linear_velocity = Vector3.ZERO
			J.veh.angular_velocity = Vector3.ZERO
		pose.call(40.0)
		await _secs(0.5)
		w.builder.force_load(p)
		J.task["rope"] = 0.0
		for i in 4:
			for n in 45 if i < 3 else 10:
				pose.call(13.0)
				await get_tree().physics_frame
			_cam(p + Vector3(13, 6, 16), p + Vector3(0, 5.5, 0), 60.0)
			pose.call(13.0)
			await _shot("rescue_%s_%d" % [k, i])
		print("LINE ", k, " ", p, " ", J.task.get("stage", ""), " rope ", J.task.get("rope", 0.0))
		J.end_job("", true)
		await _secs(1.0)
