extends "res://scripts/core/sky_test.gd"
## Tests of the high-speed line, the own train company and the lines of the metro:
## --autotest=rail_way | rail_trip | rail_drive | rail_co | rail_metro | rail_ui | rail_save; rail_shots takes pictures

const RAIL := ["rail_way", "rail_trip", "rail_drive", "rail_co", "rail_metro", "rail_ui", "rail_save"]

func _groups() -> Array:
	return RAIL + (["rail_shots"] if mode == "rail_shots" else [])

func _own_trains() -> void:
	Game.money = 2000000000
	Rail.found("Южный Ветер")
	for q: Array in [["strela", "used"], ["panorama", "lease"], ["imperial", "new"], ["strela", "used"]]:
		_check("buy_%s_%s" % q, Rail.buy_train(q[0], q[1]) == "")

# ------------------------------------------------------------------ the timetable
## no two trains in each other on one track
func _touching() -> String:
	var rw := w.railway
	var keep := rw.clock
	var bad := ""
	var n := 0
	for i in int(rw.cycle / 0.5):
		var x := i * 0.5
		var l := []
		for tr: Dictionary in rw.trains:
			var st := rw.state_at(x + float(tr["offset"]))
			l.append([float(st[0]), rw.track_at(int(st[4]), int(tr["slot"]) % 2, float(st[0])), int(tr["slot"])])
		for a in l.size():
			for b in range(a + 1, l.size()):
				# 156 m of train each; side by side they need the full distance of the tracks
				if absf(l[a][0] - l[b][0]) < 158.0 and absf(l[a][1] - l[b][1]) < 0.85:
					n += 1
					if bad == "":
						bad = "at %.1f: slots %d and %d, s %.0f %.0f, tracks %.2f %.2f" % [x, l[a][2], l[b][2], l[a][0], l[b][0], l[a][1], l[b][1]]
	rw.clock = keep
	return "%s (%d times)" % [bad, n] if n > 0 else ""

func _rail_way() -> void:
	var rw := w.railway
	_check("two_trains", rw.trains.size() == 2 and _touching() == "", _touching())
	_own_trains()
	await _secs(0.3)
	_check("six_trains", rw.trains.size() == 6 and _touching() == "", "%d: %s" % [rw.trains.size(), _touching()])
	_check("no_fifth", Rail.buy_train("strela", "used") != "" and Rail.fleet().size() == 4)
	# a car never jumps
	var worst := 0.0
	var tr: Dictionary = rw.trains[-1]
	var last: Transform3D = (tr["cars"][0] as Node3D).global_transform
	for i in 9000:
		rw.clock += 1.0 / 15.0
		rw._tick_n = 0
		rw._physics_process(0.0)
		var x: Transform3D = (tr["cars"][0] as Node3D).global_transform
		worst = maxf(worst, last.origin.distance_to(x.origin) - Railway.VMAX / 15.0)
		last = x
	_check("smooth", worst < 0.4, "%.2f m more than its speed" % worst)
	for si in Rail.stations():
		var l := rw.departures(si)
		var tracks := {}
		for d: Dictionary in l:
			tracks[int(d["track"])] = true
		_check("departures_%d" % si, l.size() >= 4 and tracks.size() == 2, "%d, tracks %s" % [l.size(), str(tracks.keys())])
	# the machine on the platform sells a ticket
	var k := 1
	var p := rw.desk(k, 1.0)
	w.teleport(p + Vector3(0, 0.3, -1.0), 0.0)
	await _secs(0.8)
	var txt := rw.prompt_text()
	rw.interact()
	await _frames(3)
	_check("machine", w.hud.menu_open(), txt)
	w.hud.close_menu()
	_check("ticket", Rail.buy(1, 2, "first") == "" and Rail.tickets().size() == 1 and Rail.buy(1, 1, "eco") != "")
	_check("ticket_for", not Rail.ticket_for(1, 1).is_empty() and Rail.ticket_for(1, -1).is_empty())
	var m0 := Game.funds()
	_check("refund", Rail.refund(Rail.tickets()[0]) == "" and Game.funds() > m0 and Rail.tickets().is_empty())
	Rail.run(int(Rail.fleet()[0]["id"]), false)
	await _secs(0.3)
	_check("depot", rw.trains.size() == 5)

# ------------------------------------------------------------------ a ride
## the player on the platform of station si beside a standing train: into it
func _board(si: int, own := false, dir := 0) -> Dictionary:
	var rw := w.railway
	var best := {}
	for d: Dictionary in rw.departures(si, 0.0):
		if (not own or int(d["tr"]["own"]) >= 0) and (dir == 0 or signi(int(d["to"]) - si) == dir) and (best.is_empty() or float(d["in"]) < float(best["in"])):
			best = d
	rw.clock += float(best["in"]) + 1.5
	rw._physics_process(0.0)
	var side := rw._side_of(si, int(best["track"]))
	w.teleport(Vector3(rw._st_c[si].x + 20.0, Railway.PLAT_TOP + 0.3, rw._st_c[si].y + side * (Railway.PLAT_IN + 1.6)), 0.0)
	await _secs(0.5)
	rw.interact()
	await _secs(0.4)
	return best["tr"]

func _rail_trip() -> void:
	var rw := w.railway
	var pl := w.player
	Game.money = 5000
	Rail.buy(1, 2, "biz")
	var tr := await _board(1, false, 1)
	_check("aboard", rw.riding() and pl.ride == rw.trip and pl.train_car != null and rw.trip.t.size() > 0, rw.prompt_text())
	if not rw.riding():
		return
	var tp := rw.trip
	# through the whole train on foot
	pl.yaw = PI
	var seen := {}
	var t := 0.0
	Input.action_press("move_forward")
	Input.action_press("sprint")
	while t < 60.0 and tp.ci < Railway.CARS - 1:
		await _secs(0.25)
		t += 0.25
		seen[tp.ci] = true
	Input.action_release("move_forward")
	Input.action_release("sprint")
	_check("walk_all_cars", tp.ci == Railway.CARS - 1, "car %d after %.0f s, z %.1f" % [tp.ci, t, tp.local.z])
	_check("inside", absf(tp.local.x) < TrainRooms.HW and absf(pl.global_position.distance_to(tp.car().global_transform * tp.local)) < 0.1)
	_check("rooms", tp.rooms.size() == 2, str(tp.rooms.keys()))
	# people, a seat, the camera
	await tp.walk_to(1)
	await _secs(3.0)
	_check("people", tp._folk.size() > 0, "%d" % tp._folk.size())
	var s := {}
	for j in tp.room().seats.size():
		if not tp._folk.has("s%d" % j):
			s = tp.room().seats[j]
			break
	tp.sit(s)
	await _secs(0.5)
	_check("sit", tp.local.distance_to(s["p"]) < 0.05 and tp.prompt()["text"] == "Встать")
	for i in 3:
		tp.next_camera()
		await _secs(0.3)
		_check("cam_%d" % tp.cam, pl.camera.global_position.distance_to(pl.global_position) < 40.0, "%.1f" % pl.camera.global_position.distance_to(pl.global_position))
	tp.stand()
	await _secs(0.2)
	_check("stand", tp.seat.is_empty() and not tp.room().walk.hits(tp.local.x, TrainRooms.FY + 0.45, TrainRooms.FY + 1.65, tp.local.z, 0.2))
	# something to eat
	await tp.walk_to((tr["kinds"] as Array).find("bar"))
	await _secs(0.3)
	Game.set_health(40.0, 0.0)
	var pr := tp.prompt()
	tp.eat()
	await _frames(2)
	_check("eat_menu", w.hud.menu_open(), str(pr.get("text", "")))
	w.hud.close_menu()
	# on to the next station
	if int(tr["stop"]) >= 0:
		rw.clock += float(rw.state_at(rw.clock + float(tr["offset"]))[3]) + 20.0
	await _secs(1.0)
	var v0 := absf(float(tr["v"]))
	var h0 := Game.time_hours
	await tp.skip()
	t = 0.0
	while t < 20.0 and int(tr["stop"]) < 0:
		await _secs(0.25)
		t += 0.25
	await _secs(0.5)
	_check("next_station", int(tr["stop"]) == 2 and v0 > 5.0 and Game.time_hours != h0, "stop %d after %.1f s" % [int(tr["stop"]), t])
	_check("ticket_used", Rail.tickets().is_empty() and tp.t.is_empty(), str(Rail.tickets()))
	# without one the conductor asks for money
	var m0 := Game.funds()
	rw.clock += float(rw.state_at(rw.clock + float(tr["offset"]))[3]) + 0.5
	t = 0.0
	while t < 60.0 and Game.funds() == m0:
		await _secs(0.5)
		t += 0.5
	_check("conductor", Game.funds() < m0, "$%d after %.0f s" % [m0 - Game.funds(), t])
	await _secs(1.0)
	await tp.skip()
	t = 0.0
	while t < 20.0 and int(tr["stop"]) < 0:
		await _secs(0.25)
		t += 0.25
	var at := int(tr["stop"])
	rw.interact()
	await _secs(1.0)
	_check("off", not rw.riding() and pl.ride == null and pl.train_car == null and pl.global_position.y > Railway.PLAT_TOP - 0.3 and absf(pl.global_position.x - rw._st_c[at].x) < 90.0, "station %d at %s" % [at, str(pl.global_position.round())])
	for c: Node3D in tr["cars"]:
		if not (c.get_node("Shell") as Node3D).visible:
			_check("shell_back", false)
	# taken out of the train (a cheat, death)
	await _board(1)
	_check("again", rw.riding())
	w.teleport(Vector3(rw._st_c[1].x, Railway.PLAT_TOP + 0.3, rw._st_c[1].y + 6.0), 0.0)
	await _secs(0.5)
	_check("taken_out", not rw.riding() and pl.ride == null)
	# no ticket and no money: the conductor sees him off at the next station
	var tr2 := await _board(1)
	Game.money = 0
	Bank.st()["balance"] = 0
	rw.clock += float(rw.state_at(rw.clock + float(tr2["offset"]))[3]) + 0.5
	t = 0.0
	while t < 60.0 and rw.riding() and not rw.trip._owes:
		await _secs(0.5)
		t += 0.5
	_check("no_money", rw.riding() and rw.trip._owes and Game.funds() == 0)
	if rw.riding():
		await rw.trip.skip()
	await _secs(6.0)
	_check("sent_off", not rw.riding() and pl.ride == null and pl.global_position.y > Railway.PLAT_TOP - 0.3)

# ------------------------------------------------------------------ at the controls
func _drive_leg(tp: RailTrip, tr: Dictionary, secs: float, how := 1.0) -> float:
	var rw := w.railway
	var t := 0.0
	while t < secs and tp.drive and tr.has("hand") and not bool(tr["hand"].get("stood", false)):
		var h: Dictionary = tr["hand"]
		var v := float(h["v"])
		var left := (rw._st_s[int(h["goal"])] - float(h["s"])) * float(h["dir"])
		var want := minf(rw.hand_limit(tr), sqrt(maxf(2.0 * 1.25 * (left - 0.4), 0.0))) * how
		Input.action_release("move_forward")
		Input.action_release("move_back")
		if v < want - 0.6:
			Input.action_press("move_forward")
		elif v > want + 0.15 or left < 1.0:
			Input.action_press("move_back")
		await get_tree().process_frame
		t += 1.0 / 60.0
	Input.action_release("move_forward")
	Input.action_release("move_back")
	return t

func _rail_drive() -> void:
	var rw := w.railway
	_own_trains()
	await _secs(0.3)
	var tr := await _board(0, true, 1)
	_check("own_aboard", rw.riding() and int(tr["own"]) >= 0)
	if not rw.riding():
		return
	var tp := rw.trip
	await tp.walk_to(Railway.CARS - 1 if rw.heading(tr) > 0 else 0)
	await _secs(0.3)
	var cabp := {}
	for a: Dictionary in tp.room().acts:
		if String(a["id"]) == "cab":
			cabp = a
	tp.local = Vector3((cabp["p"] as Vector3).x * 0.4, TrainRooms.FY, (cabp["p"] as Vector3).z)
	_check("cab_door", String(tp.prompt().get("text", "")) == "Сесть за управление", str(tp.prompt().get("text", "")))
	tp.cab()
	_check("driving", tp.drive and tr.has("hand"))
	var goal := int(tr["hand"]["goal"])
	var m0 := Game.funds()
	var x0 := Progress.counter("rail_driven")
	var t := await _drive_leg(tp, tr, 400.0)
	_check("leg", Progress.counter("rail_driven") == x0 + 1 and int(tr.get("stop", -1)) == goal, "%.0f s, left %.2f m, late %.1f s, drive %s" % [t, float((tr.get("hand", {}) as Dictionary).get("err", -1.0)), tp._late, tp.drive])
	_check("paid", Game.funds() > m0, "%d" % (Game.funds() - m0))
	print("DRIVE stars counter ", Progress.counter("rail_perfect"), " rough ", tp._rough)
	# the next leg begins by itself, but standing still for ever is no driving
	t = 0.0
	while t < 60.0 and tp.drive and (not tr.has("hand") or bool(tr["hand"].get("stood", false))):
		await _secs(0.25)
		t += 0.25
	_check("next_leg", tp.drive and tr.has("hand") and int(tr["hand"]["goal"]) != goal or not tp.drive, "%.1f s, drive %s" % [t, tp.drive])
	t = 0.0
	while t < 90.0 and tp.drive:
		await _secs(0.5)
		t += 0.5
	_check("taken_over", not tp.drive and not tr.has("hand") and rw.riding(), "%.0f s" % t)
	await _secs(2.0)
	_check("back_in_plan", absf(float(rw.state_at(rw.clock + float(tr["offset"]))[0]) - float(tr["s"])) < 30.0, "%.0f m" % absf(float(rw.state_at(rw.clock + float(tr["offset"]))[0]) - float(tr["s"])))
	_check("sell_aboard", Rail.sell(int(tr["own"])) != "")

# ------------------------------------------------------------------ the company in numbers
func _rail_co() -> void:
	Game.money = 100
	_check("poor", Rail.found("Бедная") != "" and not Rail.founded())
	_own_trains()
	_check("twice", Rail.found("Вторая") != "")
	print("RAIL guesses ", Rail.fleet().map(func(u: Dictionary) -> String: return "%s %s %d (load %.2f)" % [u["t"], u["how"], Rail.guess(u), Rail.load_of(u)]), " estimate ", Rail.estimate())
	var sums := []
	for d in 4:
		Game.skip_hours(24.0)
		var lg: Dictionary = Rail.co()["log"][0]
		sums.append("%d legs %d pax load %.2f rev %d cost %d wage %d rent %d fix %d profit %d" % [lg["n"], lg["pax"], lg["load"], lg["rev"], lg["cost"], lg["wage"], lg["rent"], lg["fix"], lg["profit"]])
	print("RAIL day ", "\nRAIL day ".join(sums))
	var l2: Dictionary = Rail.co()["log"][0]
	_check("days", int(l2["n"]) > 50 and int(l2["pax"]) > 1000, sums[-1])
	_check("balance", int(l2["profit"]) > 0 and int(l2["profit"]) < 1500000, str(l2["profit"]))
	# (repairs come in lumps: without them, and without what the estimate puts aside for them)
	var avg := 0.0
	for q: Dictionary in Rail.co()["log"].slice(0, 3):
		avg += float(int(q["profit"]) + int(q["tax"]) + int(q["fix"])) / 3.0
	var plan := float(Rail.estimate())
	for q2: Dictionary in Rail.fleet():
		plan += Rail.wear(q2) * Rail.rides(q2) * float(Rail.TYPES[q2["t"]]["price"]) * 0.00013
	_check("estimate", absf(plan - avg) < maxf(absf(avg), 40000.0) * 0.3, "%d / %d" % [plan, avg])
	var u: Dictionary = Rail.fleet()[0]
	_check("fares", Rail.load_of(u, 0.8) > Rail.load_of(u, 1.6) * 1.15)
	var li := Rail.liking()
	_check("ad", Rail.advertise() == "" and Rail.liking() > li)
	Rail.co()["auto"] = false
	u["cond"] = 10.0
	Game.skip_hours(24.0)
	_check("worn", int(Rail.co()["log"][0]["off"]) > 10, str(Rail.co()["log"][0]["off"]))
	_check("fix", Rail.fix(int(u["id"])) == "" and float(u["cond"]) == 100.0)
	_check("books", Firm.books().any(func(b: Array) -> bool: return String(b[0]) == "Железнодорожная компания") and Rail.worth() > 1000000)
	Rail.set_look("body", "c62828")
	Rail.set_look("name", "Бриз")
	Rail.rename(int(u["id"]), "Тестовый")
	await _secs(0.4)
	_check("look", w.railway.trains.any(func(q: Dictionary) -> bool: return int(q["own"]) == int(u["id"]) and String(q["look"]["name"]) == "Бриз"))
	_check("sell", Rail.sell(int(u["id"])) == "" and Rail.fleet().size() == 3)
	await _secs(0.4)
	_check("gone", w.railway.trains.size() == 5)

func _rail_metro() -> void:
	Game.money = 100
	_check("poor", Rail.metro_take(0) != "")
	Game.money = 2000000000
	var k := -1
	for i in w.gen.metro.size():
		if int(w.gen.metro[i]["line"]) == 0:
			k = i
			break
	for l in WorldGen.METRO_LINES.size():
		_check("take_%d" % l, Rail.metro_take(l) == "" and Rail.metro_own(l))
		Rail.metro_train(l)
		print("METRO line %d guess %d flow %s" % [l, Rail.metro_guess(l), str(Rail.metro_flow(l))])
		_check("guess_%d" % l, Rail.metro_guess(l) > 0 and Rail.metro_guess(l) < 400000, str(Rail.metro_guess(l)))
	Rail.metro()["0"]["color"] = "e91e63"
	Game.skip_hours(48.0)
	var r: Dictionary = Rail.metro()["0"]
	_check("day", int(r["lastpax"]) > 3000 and absf(float(int(r["last"]) - Rail.metro_guess(0))) < 40000.0, "%d pax, %d (guess %d)" % [r["lastpax"], r["last"], Rail.metro_guess(0)])
	r["fare"] = 12
	var f := Rail.metro_flow(0)[0] as float
	r["fare"] = 3
	_check("fare", float(Rail.metro_flow(0)[0]) > f * 2.0)
	_check("fix", Rail.metro_fix(0) == "" and float(r["cond"]) == 100.0)
	# down into the station: the colour of the line, the trip costs nothing
	var poi := {}
	for q: Dictionary in w.gen.pois:
		if q.has("metro") and int(q["metro"]) == k:
			poi = q
	w.interactions.enter_interior(poi)
	await _secs(2.5)
	var it: Variant = w.interactions.inside
	_check("station", it != null and String(it.get("type", "")) == "metro")
	if it != null:
		var m0 := Game.funds()
		w.metro.open_menu()
		await _frames(3)
		_check("menu", w.hud.menu_open())
		w.hud.close_menu()
		w.metro.start_ride(k, (k + 1) % w.gen.metro.size())
		await _secs(2.0)
		w.metro.skip()
		await _secs(3.0)
		_check("ride_free", Game.funds() >= m0 and w.interactions.inside == null)
	_check("drop", Rail.metro_drop(1) == "" and not Rail.metro_own(1) and Rail.metro_fare(1) == Metro.FARE and Rail.metro_fare(0) == 0)
	_check("books", Firm.books().any(func(b: Array) -> bool: return String(b[0]) == "Линии метро"))

# ------------------------------------------------------------------ the telephone
func _rail_ui() -> void:
	Game.money = 2000000000
	AutoBrand.brand()["name"] = "Мирадо"
	AutoBrand.brand()["logo"] = BrandLogo.standard()
	w.hud.open_phone("firm", "rail")
	await _frames(4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("ui_start", ph.stack.size() >= 3 and ph.body.get_child_count() > 6 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
	_own_trains()
	Rail.metro_take(0)
	Rail.buy(0, 2, "biz")
	Game.skip_hours(30.0)
	var f := PhoneRail.at(ph, w)
	var id := int(Rail.fleet()[1]["id"])
	for p: Array in [["home", f.home], ["board", f.board], ["ticket", f.ticket.bind(Rail.tickets()[0])], ["train", f.train.bind(id)], ["offers", f.offers_rail], ["look", f.look], ["line_own", f.line.bind(0)], ["line_city", f.line.bind(1)]]:
		ph.push(String(p[0]), p[1])
		await _frames(4)
		_check("ui_" + String(p[0]), ph.body.get_child_count() >= 2 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
		if String(p[0]) in ["home", "board", "look", "train", "line_own"]:
			for b in _pressable(ph.body).slice(0, 12):
				if is_instance_valid(b):
					(b as BaseButton).pressed.emit()
					await _frames(1)
		while ph.stack.size() > 3:
			ph.back()
	w.hud.close_all()

func _rail_save() -> void:
	Game.money = 2000000000
	Game.life.erase("rail")
	_check("empty", Rail.fleet().is_empty() and Rail.worth() == 0 and Rail.tickets().is_empty() and not Rail.founded() and Rail.metro_fare(0) == Metro.FARE)
	Game.skip_hours(26.0)
	_check("still_empty", not Rail.founded() and not Game.life.has("rail"))
	_own_trains()
	Rail.metro_take(2)
	Rail.buy(0, 1, "eco")
	Game.life["rail"] = JSON.parse_string(JSON.stringify(Game.life["rail"]))
	Rail.rev += 1
	await _secs(0.4)
	_check("json", Rail.fleet().size() == 4 and Rail.metro_own(2) and Rail.tickets().size() == 1 and w.railway.trains.size() == 6)
	Game.skip_hours(50.0)
	_check("goes_on", (Rail.co()["log"] as Array).size() >= 2 and int(Rail.metro()["2"]["last"]) != 0)
	# saved in the middle of a ride: the place is the platform, not the air over the sea
	var tr := await _board(1)
	w.railway.clock += 60.0
	await _secs(1.0)
	_check("save_place", w.railway.riding() and w.railway.trip.save_place().y > Railway.PLAT_TOP, str(tr["stop"]))
	_check("slot", w.try_save(3) if w.has_method("try_save") else true)

# ------------------------------------------------------------------ pictures
func _rail_shots() -> void:
	Game.time_hours = float(OS.get_environment("HOUR")) if OS.get_environment("HOUR") != "" else 11.0
	w.sky.set_weather("clear", true)
	var only := OS.get_environment("ONLY").split(",", false)
	var want := func(k: String) -> bool: return only.is_empty() or k in only
	var rw := w.railway
	AutoBrand.brand()["logo"] = BrandLogo.standard()
	_own_trains()
	Rail.set_look("body", "f4f5f2")
	Rail.set_look("band", "d32f2f")
	Rail.set_look("nose", "263238")
	await _secs(0.5)
	if want.call("hall"):
		var c := rw._st_c[1]
		await _board(1, true)
		rw.trip.leave()
		await _secs(0.5)
		w.hud.visible = false
		for q: Array in [["plat", Vector3(c.x + 60, Railway.PLAT_TOP + 2.2, c.y + 6.6), Vector3(c.x - 10, Railway.PLAT_TOP + 1, c.y)], ["over", Vector3(c.x + 120, 40, c.y + 60), Vector3(c.x, 18, c.y)], ["desk", rw.desk(1, 1.0) + Vector3(-3.5, 1.8, -2.5), rw.desk(1, 1.0) + Vector3(0, 1.2, 0)], ["switch", Vector3(rw._st_c[0].x + 200, 36, rw._st_c[0].y + 30), Vector3(rw._st_c[0].x + 160, 16, rw._st_c[0].y)]]:
			_cam(q[1], q[2], 65.0)
			await _secs(1.0)
			await _shot("rail_" + String(q[0]))
		w.hud.visible = true
		w.player.camera.make_current()
	if want.call("in"):
		var imp: Dictionary = rw.trains.filter(func(q: Dictionary) -> bool: return "first" in (q["kinds"] as Array) or "lounge" in (q["kinds"] as Array))[0]
		for i in 20:
			await _board(1, true)
			if rw.trip.tr == imp:
				break
			rw.trip.leave()
			rw.clock += 40.0
			await _secs(0.3)
		var tp := rw.trip
		rw.clock += float(rw.state_at(rw.clock + float(tp.tr["offset"]))[3]) + 25.0
		for i2 in Railway.CARS:
			await tp.walk_to(i2)
			tp.cam = 0
			tp._shells()
			w.player.yaw = 0.0 if i2 > 2 else PI
			w.player.pitch = -0.08
			await _secs(2.5)
			await _shot("in_%d_%s" % [i2, tp.tr["kinds"][i2]])
		tp.cam = 1
		await tp.walk_to(3)
		await _secs(1.0)
		await _shot("in_behind")
		tp.cam = 1
		tp.next_camera()
		await _secs(1.0)
		await _shot("in_outside")
	if want.call("cab"):
		if not rw.riding():
			await _board(1, true, 1)
		var tp2 := rw.trip
		await tp2.skip()
		await _secs(4.0)
		await tp2.walk_to(Railway.CARS - 1 if rw.heading(tp2.tr) > 0 else 0)
		tp2.cab()
		await _secs(1.5)
		await _shot("cab_start")
		await _drive_leg(tp2, tp2.tr, 45.0)
		await _shot("cab_run")
	if want.call("ui"):
		w.hud.open_phone("firm", "rail")
		var ph: PhoneUI = w.hud.overlay.get_child(0)
		Rail.metro_take(0)
		Game.skip_hours(26.0)
		var f := PhoneRail.at(ph, w)
		ph.refresh()
		await _secs(0.4)
		await _shot("ph_home")
		for q2: Array in [["board", f.board], ["train", f.train.bind(int(Rail.fleet()[2]["id"]))], ["offers", f.offers_rail], ["look", f.look], ["line", f.line.bind(0)]]:
			ph.push(String(q2[0]), q2[1])
			await _secs(0.4)
			await _shot("ph_" + String(q2[0]))
		w.hud.close_all()
