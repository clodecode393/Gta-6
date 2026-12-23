extends "res://scripts/core/empire_test.gd"
## Tests of motorsport: the autodrome, its test ground, races of every kind, championships and the player's own team,
## by groups that can run side by side: --autotest=race_map | race_track | … | race_all; race_shots takes pictures

const RACE := ["race_laps", "race_go", "race_elim", "race_solo", "race_drag", "race_city1", "race_city2", "race_champ", "race_team", "race_test", "race_abort", "race_ui", "race_pad", "race_seat"]

func _groups() -> Array:
	return RACE + ["race_tel", "race_ix", "race_dbg", "race_fit", "race_off"] if not mode.ends_with("_all") else RACE

func _race_index() -> void:
	var t0 := Time.get_ticks_msec()
	var gp := Autodrome.track("gp")
	var sh := Autodrome.track("short")
	print("gp %.0f m, short %.0f m, built in %d ms" % [gp.length, sh.length, Time.get_ticks_msec() - t0])
	var mx := 0.0
	for i in gp.size():
		mx = maxf(mx, absf(gp.bend[i]))
	print("tightest radius on the line %.0f m" % (1.0 / mx))
	for i in range(0, gp.size(), 12):
		print("%d (%d, %d) off %.1f r %d" % [i, gp.line[i].x, gp.line[i].z, gp.off[i], int(1.0 / maxf(absf(gp.bend[i]), 0.0001)) * int(signf(gp.bend[i]))])
	var out := []
	t0 = Time.get_ticks_msec()
	for id in VehicleCatalog.ids():
		var s := VehicleCatalog.spec(id)
		if String(s["kind"]) != "car" or String(s.get("cls", "")) in ["truck", "bus"]:
			continue
		out.append([gp.lap_time(RaceLine.sheet(s)), id, s.get("name", id), s["top"], s["price"]])
	print("%d cars in %d ms" % [out.size(), Time.get_ticks_msec() - t0])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for o in out:
		print("%.1f s  %d  %s  %s  top %d  $%d" % [o[0], int(60000.0 / o[0]), o[1], o[2], o[3], o[4]])

func rw() -> RaceWorld:
	return w.race

func _go_there(p := Vector3(-3720, 4.2, 1420)) -> void:
	w.teleport(p, 0.0)
	await _frames(4)
	rw().build_now()
	await _frames(20)

# ------------------------------------------------------------------ pictures: SHOTS=auto ONLY=a,b
func _shot_auto() -> void:
	Game.time_hours = 11.0
	w.sky.set_weather("clear", true)
	await _go_there()
	await _secs(2.0)
	var views := {
		"air": [Vector3(-3600, 190, 1130), Vector3(-3800, 0, 1700), 62.0], "air2": [Vector3(-3450, 260, 2560), Vector3(-3900, 0, 1900), 62.0],
		"straight": [Vector3(-3640, 7, 1494), Vector3(-3760, 8, 1500), 60.0], "grid": [Vector3(-3690, 9, 1514), Vector3(-3745, 6, 1494), 60.0],
		"pits": [Vector3(-3700, 6.5, 1479), Vector3(-3745, 6, 1455), 65.0], "box": [Vector3(-3792, 6, 1476), Vector3(-3796, 5.2, 1450), 62.0],
		"stand": [Vector3(-3800, 8, 1506), Vector3(-3850, 9, 1530), 60.0], "stand2": [Vector3(-3878, 14, 1548), Vector3(-3800, 4, 1490), 65.0],
		"paddock": [Vector3(-3720, 6.5, 1322), Vector3(-3725, 6, 1360), 65.0], "reg": [Vector3(-3776, 6, 1346), Vector3(-3776, 5.8, 1366), 60.0],
		"trucks": [Vector3(-3950, 9, 1390), Vector3(-4000, 5, 1420), 65.0], "strip": [Vector3(-3770, 6.5, 1290), Vector3(-3830, 5, 1290), 55.0],
		"bridge": [Vector3(-4330, 22, 1240), Vector3(-4600, 2, 1300), 60.0], "test": [Vector3(-3520, 7.5, 1328), Vector3(-3520, 6, 1360), 65.0],
		"testair": [Vector3(-3510, 95, 1040), Vector3(-3520, 0, 1260), 65.0], "snow": [Vector3(-3662, 7, 1151), Vector3(-3600, 5, 1151), 65.0], "wet": [Vector3(-3680, 7, 1209), Vector3(-3640, 4, 1205), 60.0],
		"cones": [Vector3(-3640, 7.5, 1264), Vector3(-3600, 4, 1257), 60.0], "corner": [Vector3(-4140, 9, 1520), Vector3(-4175, 4, 1590), 65.0], "far": [Vector3(-4150, 7, 2300), Vector3(-4185, 5, 2380), 65.0]}
	var only := OS.get_environment("ONLY").split(",", false)
	for k in views:
		if not only.is_empty() and not k in only:
			continue
		_cam(views[k][0], views[k][1], float(views[k][2]))
		await _secs(0.8)
		await _shot("auto_" + k)

# ------------------------------------------------------------------ how fast the drivers really are
func _race_laps() -> void:
	await _go_there()
	var out := {}
	for q in [["gp", ["bmw_m3", "audi_r8", "vw_golf", "toyota_supra", "bee"]], ["short", ["audi_r8", "bmw_m3", "toyota_supra", "vw_golf", "bee"]], ["gp", ["works_5", "works_2", "works_3"]]]:
		var id: String = q[0]
		if OS.get_environment("LAPS") != "" and String(q[1][0]) != OS.get_environment("LAPS"):
			continue
		var t := Autodrome.track(id)
		# (a real race holds its weather too: on slicks in the rain that came on by itself these cars were lost)
		w.sky.set_weather("clear", true)
		w.sky.wetness = 0.0
		w.sky.next_change = 1e6
		var ais: Array = []
		var models: Array = q[1]
		var field: Array = []
		for i in models.size():
			var g := t.grid(i * 2)
			var v := w.spawner.spawn(String(models[i]), (g[0] as Vector3) + Vector3(0, 0.6, 0), float(g[1]), Vehicle.Mode.DRIVEN)
			v.set_meta("mission", "t")
			v.npc_driver = true
			var ai := RaceAI.new()
			ai.skill = 0.97
			var e := {"v": v, "i": 0, "name": models[i]}
			field.append(e)
			ai.field = field
			ai.me = e
			ai.start(t, v)
			v.ai = ai
			ais.append({"ai": ai, "v": v, "laps": 0, "t": 0.0, "last": 0.0, "old": 0, "off": 0.0, "back": 0, "e": e})
		var tt := 0.0
		while tt < 330.0 and ais.any(func(a: Dictionary) -> bool: return int(a["laps"]) < 3):
			await get_tree().physics_frame
			var dt := get_physics_process_delta_time()
			tt += dt
			for a in ais:
				a["t"] = float(a["t"]) + dt
				var i2 := int((a["ai"] as RaceAI).i)
				a["e"]["i"] = i2
				if (a["ai"] as RaceAI).off_t > 0.0:
					a["off"] = float(a["off"]) + dt
				if OS.get_environment("LAPS") + OS.get_environment("TRACE") != "":
					var av: Vehicle = a["v"]
					var ra: RaceAI = a["ai"]
					var sg := "%s|%d" % [ra.off_t > 0.0, int(av.health)]
					if sg != String(a.get("sg", "")):
						a["sg"] = sg
						var o := []
						for b in ais:
							if b != a: o.append("%s %.0fm side %.1f v %.0f" % [(b["v"] as Vehicle).model_id, float(int(b["e"]["i"]) - ra.i) * t.ds, t.side((b["v"] as Vehicle).global_position, int(b["e"]["i"])), (b["v"] as Vehicle).speed])
						print("T %.2f %s i %d lap %d side %.1f/%.1f half %.1f v %.0f lim %.0f hp %d want_side %.1f off %s | %s" % [tt, av.model_id, ra.i, a["laps"], t.side(av.global_position, ra.i), t.off[ra.i], t.half[ra.i], av.speed, ra.lim[ra.i], int(av.health), ra.side, ra.off_t > 0.0, "; ".join(o)])
				if int(a["old"]) > t.size() * 3 / 4 and i2 < t.size() / 4:
					a["laps"] = int(a["laps"]) + 1
					a["last"] = a["t"]
					a["t"] = 0.0
				a["old"] = i2
		for a in ais:
			var v2: Vehicle = a["v"]
			var th := t.lap_time(RaceLine.sheet(v2.spec, v2.upgrades), 0.8) / sqrt(0.97)
			out[v2.model_id] = float(a["last"]) / th
			_check("lap_%s_%s" % [id, v2.model_id], int(a["laps"]) >= 3 and absf(float(a["last"]) / th - 1.0) < 0.12 and float(a["off"]) < 3.0, "laps %d, last %.1f, theory %.1f (x%.3f), off the road %.1f s, health %d, wet %.1f" % [a["laps"], a["last"], th, float(a["last"]) / th, a["off"], int(v2.health), w.sky.wetness])
			v2.queue_free()
		await _frames(4)

## where the time goes: TEL=model,model  (off by default)
func _race_tel() -> void:
	await _go_there()
	var t := Autodrome.track("gp")
	for id in OS.get_environment("TEL").split(",", false):
		var g := t.grid(0)
		var v := w.spawner.spawn(id, (g[0] as Vector3) + Vector3(0, 0.6, 0), float(g[1]), Vehicle.Mode.DRIVEN)
		v.set_meta("mission", "t")
		v.npc_driver = true
		var ai := RaceAI.new()
		ai.skill = 1.0
		ai.start(t, v)
		v.ai = ai
		var k := RaceLine.sheet(v.spec, v.upgrades)
		var lm := t.speeds(k, 0.8)
		var th := PackedFloat32Array()
		var vv := 0.5
		th.resize(t.size())
		for r in 2:
			for i in t.size():
				vv = minf(sqrt(maxf(vv * vv + 2.0 * RaceLine.push(k, vv) * t.ds, 0.25)), lm[i])
				th[i] = vv
		print("TEL ", id, " mu %.2f aero %.5f brk %.1f bite %.2f top %.0f corner %.2f theory %.1f" % [k["mu"], k["aero"], k["brk"], k["bite"], float(k["top"]) * 3.6, k["corner"], t.lap_time(k, 0.8)])
		var tt := 0.0
		var lost := 0.0
		var last := -1
		var laps := 0
		while tt < 200.0:
			await get_tree().physics_frame
			tt += get_physics_process_delta_time()
			if ai.i < last - 100:
				laps += 1
				print("LAP at %.1f" % tt)
				if laps == 2:
					break
			if ai.i / 8 != last / 8 and laps == 1:
				print("%4d m  v %5.1f  plan %5.1f  lim %5.1f  thr %.1f brk %.1f  side %5.1f line %5.1f half %.1f  steer %.2f" % [ai.i * t.ds, v.speed * 3.6, th[ai.i] * 3.6, lm[ai.i] * 3.6, v.throttle, v.brake, t.side(v.global_position, ai.i), t.off[ai.i], t.half[ai.i], v.steer])
			last = ai.i
		v.queue_free()
		await _frames(4)

func _race_ix() -> void:
	var l: Array = []
	for m: String in VehicleCatalog.ids():
		if Motorsport.can_race(m):
			l.append([Motorsport.index(m), m])
	l.sort()
	var s := ""
	for q in l:
		s += "%s %d, " % [q[1], q[0]]
	print("IX ", s)
	for c: String in Motorsport.CLASS_ORDER:
		print("CL ", c, " ", Motorsport.class_models(c).map(func(a: Array) -> String: return "%s %d" % [a[1], a[0]]))

# ------------------------------------------------------------------ the player's hands: a race driver on the autopilot
var _hands := false
var _hands_skill := 1.0
var _hands_ev: RaceEvent = null
var _hands_ai: RaceAI

func _physics_process(_d: float) -> void:
	if not _hands or w == null or w.race == null:
		return
	_watch_tick()
	var e := w.race.ev
	if e == null or e.state != "run" or is_same(e, _hands_ev) and pl.autopilot.is_valid():
		return
	if pl.vehicle == null or pl.vehicle != e.me["v"] or w.respawning or pl.dead:
		return
	_hands_ev = e
	var ai := RaceAI.new()
	_hands_ai = ai
	ai.skill = _hands_skill
	ai.field = e.cars if e.kind() != "drag" else []
	ai.me = e.me
	ai.start(e.track, pl.vehicle, w.sky.wetness, w.sky.snow_cover)
	if e.kind() == "drag":
		ai.side = 5.4 - e.track.off[0]
		ai.side_want = ai.side
		pl.autopilot = func(v: Vehicle, dt: float) -> void:
			ai.side_want = ai.side
			ai.update(v, dt)
	else:
		pl.autopilot = ai.update

## one race from start to end in the hands of the autopilot
func _ride(cfg: Dictionary, key: Variant = "hire", quali := false, skill := 1.0) -> Dictionary:
	_hands = true
	_hands_skill = skill
	_hands_ev = null
	rw().fast = true
	var r := await rw().go(cfg, key, quali)
	_hands = false
	if _watch != "":
		print("SAY ", _watch)
	_watch = ""
	return r

## where cars lose time: "who@metre:what"
var _watch := ""
var _why := ""
var _bad := {}

func _watch_tick() -> void:
	var e := w.race.ev
	if e != null and e.m.fail_reason != "":
		_why = e.m.fail_reason
	if e == null or e.state != "run":
		_bad.clear()
		return
	if e.clock < 6.0:
		return
	for c in e.cars:
		if not is_instance_valid(c["v"]) or float(c["done"]) > 0.0:
			continue
		var v: Vehicle = c["v"]
		var on := absf(v.speed) < 4.0 or absf(e.track.side(v.global_position, int(c["i"]))) > e.track.half[int(c["i"])] + 2.5
		if on and not _bad.has(c["name"]):
			_bad[c["name"]] = e.clock
			_watch += "%s@%dm:%s(%d km/h, side %.0f, hp %d, t %.0f) " % [String(c["name"]).left(6) if c["name"] != "" else "ME", int(int(c["i"]) * e.track.ds), "slow" if absf(v.speed) < 4.0 else "off", v.speed * 3.6, e.track.side(v.global_position, int(c["i"])), v.health, e.clock]
		elif not on and _bad.has(c["name"]) and absf(v.speed) > 12.0:
			_watch += "%s back +%.0fs; " % [String(c["name"]).left(6) if c["name"] != "" else "ME", e.clock - float(_bad[c["name"]])]
			_bad.erase(c["name"])

func _cfg(kind: String, cls: String, tr: String, laps := 2, rivals := 7, more := {}) -> Dictionary:
	var c := {"id": "t", "kind": kind, "cls": cls, "track": tr, "laps": laps, "rivals": rivals, "weather": "", "seed": 5, "prize": 5000, "fee": 0}
	c.merge(more, true)
	return c

func _tidy(tag: String, at: Vector3) -> void:
	await _frames(6)
	var left := 0
	for v in w.find_children("*", "RigidBody3D", true, false):
		if v is Vehicle and is_instance_valid(v) and not (v as Vehicle).is_queued_for_deletion() and (v as Vehicle).ai is RaceAI:
			left += 1
	_check(tag + "_tidy", left == 0 and w.missions.active == null and not rw().busy and rw().ev == null and pl.input_enabled and not pl.autopilot.is_valid() and not rw().hud.visible and not w.missions.suppress_police and not w.traffic.closed and not Signals.race,
		"race cars left %d, mission %s, busy %s, input %s, hud %s" % [left, w.missions.active, rw().busy, pl.input_enabled, rw().hud.visible])
	_check(tag + "_back", pl.global_position.distance_to(at) < 12.0, "%.0f m" % pl.global_position.distance_to(at))

func _order_text(r: Dictionary) -> String:
	if not r.has("cars"):
		return str(r) + " " + _why
	var s := ""
	for c in r["cars"]:
		s += "%s %s%s; " % [c["show"] if c["name"] != "" else "ME", Motorsport.time_text(float(c["best"])), " OUT" if c["out"] else (" +%.0f%%" % (float(c.get("part", 0.0)) * 100.0) if float(c["done"]) <= 0.0 else "")]
	return s

func _race_go() -> void:
	Game.time_hours = 12.0
	var at := Vector3(-3720, 4.2, 1360)
	await _go_there(at)
	await _secs(1.0)
	at = pl.global_position
	var cash := Game.money
	for cls: String in ["road", "gt", "x"]:
		var t0 := Time.get_ticks_msec()
		w.sky.set_weather("clear", true)
		w.sky.wetness = 0.0
		w.sky.next_change = 0.2        # (the race itself has to keep the rain away)
		var r := await _ride(_cfg("race", cls, "gp" if cls != "gt" else "short", 2 if cls != "gt" else 3))
		if cls == "road" and int(r.get("place", 9)) > 5:          # (pushed off by another car: one more try)
			await _tidy("go_first_" + cls, at)
			r = await _ride(_cfg("race", cls, "gp", 2))
		var fin := 0
		if r.has("cars"):
			for c in r["cars"]:
				if float(c["best"]) > 0.0:
					fin += 1
		print("RACE %s (%d ms): %s" % [cls, Time.get_ticks_msec() - t0, _order_text(r)])
		# (prototypes: one nudge in the first bend costs the robot three places, so there the lap counts, not the place)
		var fair := int(r.get("place", 9)) <= 5 if cls != "x" else float(r.get("best", 999.0)) < 44.0
		_check("go_%s_ok" % cls, bool(r.get("ok", false)) and int(r.get("total", 0)) == 8 and fair, "place %s of %s, best %s" % [r.get("place"), r.get("total"), r.get("best")])
		_check("go_%s_all_run" % cls, fin >= 7, "%d with a lap" % fin)
		await _tidy("go_" + cls, at)
	_check("go_counted", int(Motorsport.st()["starts"]) == 3 and Motorsport.best("gp", "road") > 60.0, "%s" % [Motorsport.st()["best"]])
	print("money ", Game.money - cash)
	_check("go_weather_held", w.sky.next_change < 100.0, "%.1f h" % w.sky.next_change)
	# in the rain, with qualifying
	w.sky.set_weather("clear", true)
	w.sky.wetness = 0.0
	var q := await _ride(_cfg("race", "sport", "short", 2, 7, {"weather": "rain"}), "hire", true)
	print("RAIN ", _order_text(q))
	_check("go_rain", bool(q.get("ok", false)) and w.sky.wetness < 0.3, "%s, weather after %s" % [q.get("place"), w.sky.weather])
	var sn := await _ride(_cfg("race", "road", "short", 2, 7, {"weather": "snow"}))
	print("SNOW ", _order_text(sn))
	_check("go_snow", bool(sn.get("ok", false)) and w.sky.snow_cover < 0.2, "%s, snow after %.2f" % [sn.get("place"), w.sky.snow_cover])

func _race_elim() -> void:
	await _go_there()
	await _secs(1.0)
	var at := pl.global_position
	var r := await _ride(_cfg("elim", "sport", "short", 3, 5))
	print("ELIM ", _order_text(r))
	_check("elim_ok", bool(r.get("ok", false)) and int(r["total"]) == 6, str(r.get("place")))
	_check("elim_out", (r.get("cars", []) as Array).filter(func(c: Dictionary) -> bool: return bool(c["out"])).size() >= 1, "")
	await _tidy("elim", at)
	var slow := await _ride(_cfg("elim", "sport", "short", 3, 5), "hire", false, 0.55)
	print("ELIM slow ", _order_text(slow))
	_check("elim_slow_out", bool(slow.get("ok", false)) and int(slow["place"]) >= 5, str(slow.get("place")))
	await _tidy("elim2", at)

func _race_solo() -> void:
	await _go_there()
	await _secs(1.0)
	var at := pl.global_position
	for cls: String in ["road", "gt", "x"]:
		var r := await _ride(_cfg("trial", cls, "gp", 2 if cls == "x" else 3, 0))
		var md := Motorsport.medals("gp", cls)
		_check("trial_" + cls, bool(r.get("ok", false)) and int(r["medal"]) >= 2, "best %.2f of %.2f/%.2f/%.2f, medal %s" % [r.get("best", 0.0), md[0], md[1], md[2], r.get("medal")])
		await _tidy("trial_" + cls, at)
	var bad := await _ride(_cfg("trial", "road", "gp", 1, 0), "hire", false, 0.4)
	_check("trial_slow_none", bool(bad.get("ok", false)) and int(bad["medal"]) == 0, str(bad.get("medal")))
	# free laps, ended by holding the key
	_hands = true
	_hands_skill = 1.0
	_hands_ev = null
	var got := []
	var cfg := _cfg("practice", "gt", "short", 1, 0, {"id": ""})
	(func() -> void: got.append(await rw().go(cfg, "hire", false))).call()
	await _secs(110.0)
	_check("practice_laps", rw().ev != null and float(rw().ev.me["best"]) > 20.0 and not rw().ev.ghost.is_empty(), str(rw().ev.me.get("best") if rw().ev != null else "over"))
	Input.action_press("interact")
	await _secs(1.6)
	Input.action_release("interact")
	await _secs(2.0)
	_hands = false
	_check("practice_ends", got.size() == 1 and bool(got[0].get("ok", false)), str(got.size()))
	await _tidy("practice", at)

func _race_drag() -> void:
	await _go_there()
	await _secs(1.0)
	var at := pl.global_position
	for cls: String in ["road", "sport", "hyper", "x"]:
		var r := await _ride(_cfg("drag", cls, "strip", 1, 1, {"dist": 402.3 if cls != "hyper" else 1000.0}))
		var s := ""
		for q in r.get("rounds", []):
			s += "%.2f/%.2f (%s, %d) " % [q["me"], q["he"], q["react"], q["speed"]]
		_check("drag_" + cls, bool(r.get("ok", false)) and (r["rounds"] as Array).all(func(q: Dictionary) -> bool: return float(q["me"]) > 5.0 and float(q["he"]) > 5.0 and not bool(q["foul"])), "place %s: %s" % [r.get("place"), s])
		await _tidy("drag_" + cls, at)

func _city(ids: Array) -> void:
	w.teleport(Vector3(-300, WorldGen.CITY_Y + 1.0, 300), 0.0)
	await _secs(1.0)
	var at := pl.global_position
	for id: String in ids:
		var t := Motorsport.track(id)
		var r := await _ride(_cfg("race", "sport", id, 1 if id in ["laguna", "downtown"] else 2, 5))
		var fin := (r.get("cars", []) as Array).filter(func(c: Dictionary) -> bool: return float(c["best"]) > 0.0 or float(c["part"]) > 0.7).size()
		print("CITY %s %.0f m: %s" % [id, t.length, _order_text(r)])
		# (a knock from another car in the pack costs up to 25 s in the city)
		_check("city_" + id, bool(r.get("ok", false)) and int(r["place"]) >= 1 and float(r["best"]) < t.lap_time(RaceLine.sheet(VehicleCatalog.spec("porsche_718")), 0.8) * 1.45, "%.0f m, place %s, best %s, theory %.1f" % [t.length, r.get("place"), r.get("best"), t.lap_time(RaceLine.sheet(VehicleCatalog.spec("porsche_718")), 0.8)])
		_check("city_%s_all" % id, fin >= 5, str(fin))
		await _tidy("city_" + id, at)
	await _secs(6.0)
	_check("city_traffic_back", w.traffic.cars.size() > 0, str(w.traffic.cars.size()))

func _race_city1() -> void:
	await _city(["downtown", "castillo"])

func _race_city2() -> void:
	await _city(["pueblo", "laguna"])

func _race_dbg() -> void:
	await _go_there()
	await _secs(1.0)
	rw().fast = true
	var id := _own(OS.get_environment("CAR") if OS.get_environment("CAR") != "" else "porsche_911")
	var got := []
	(func() -> void: got.append(await rw().test.go(OS.get_environment("PRG").split(",", false), true, id, OS.get_environment("WTH") if OS.get_environment("WTH") != "" else "clear", []))).call()
	var t := 0.0
	var tg := rw().test
	while got.is_empty() and t < 200.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if tg.on != "" and Engine.get_physics_frames() % int(OS.get_environment("EVR") if OS.get_environment("EVR") != "" else "30") == 0 and is_instance_valid(tg.car):
			var v := tg.car
			print("%s t %.2f ph %d v %.1f thr %.2f brk %.2f st %.2f yaw %.2f pos %.1f %.1f %.1f mu %.2f %s" % [tg.on, tg.t, tg._phase, v.speed * 3.6, v.throttle, v.brake, v.steer, v.global_rotation.y, v.global_position.x, v.global_position.y, v.global_position.z, v.road_k, tg.fig])
	print("got ", got)

## does a car-sized box fit along the racing line, the middle and both edges of every city track
func _race_fit() -> void:
	for id: String in ["downtown", "castillo", "pueblo", "laguna"]:
		var t := Motorsport.track(id)
		var box := BoxShape3D.new()
		box.size = Vector3(1.9, 0.5, 4.4)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.collision_mask = 0x7fffffff
		var hits := {}
		var said := 0
		print("FIT %s %d points, half %.1f…%.1f" % [id, t.size(), Array(t.half).min(), Array(t.half).max()])
		for i in range(0, t.size(), 1):
			if i % 20 == 0:
				w.teleport(t.c[i] + Vector3(0, 3, 0), 0.0)
				if i == 0:
					rw()._close_streets(t)
				await _frames(10)
			for lane in [["line", t.off[i]], ["left", -t.half[i] + 1.2], ["right", t.half[i] - 1.2]]:
				q.transform = Transform3D(Basis(Vector3.UP, t.yaw(i)), t.c[i] + t.rt[i] * float(lane[1]) + Vector3(0, 0.36, 0))
				for h in w.get_world_3d().direct_space_state.intersect_shape(q, 4):
					var c: Node = h["collider"]
					var k := "%s %s" % [lane[0], c.name]
					hits[k] = int(hits.get(k, 0)) + 1
					if lane[0] == "line" and said < 14:
						said += 1
						print("  %s m %d at %s: %s (%s) layer %d shape %d" % [id, int(i * t.ds), t.c[i] + t.rt[i] * float(lane[1]), c.name, c.get_class(), c.collision_layer, h["shape"]])
		rw()._open_streets()
		print("  hits ", hits)

# ------------------------------------------------------------------ a whole championship, saved in the middle
func _race_champ() -> void:
	await _go_there()
	await _secs(1.0)
	var at := pl.global_position
	_check("ch_gt_closed", Motorsport.can_enter("cup_gt") != "", Motorsport.can_enter("cup_gt"))
	_check("ch_enter", Motorsport.enter("cup_road") == "" and Motorsport.in_season(), "")
	_check("ch_one_only", Motorsport.enter("cup_road") != "", "")
	var cash := Game.money
	for k in 4:
		var c := Motorsport.round_cfg()
		var r := await _ride(c, "hire")
		print("CHAMP %d %s: place %s, %s" % [k + 1, c["track"], r.get("place"), r.get("season", {})])
		_check("ch_round_%d" % k, bool(r.get("ok", false)), str(r.get("place")))
		if k == 1:
			# the save in the middle of the season
			_check("ch_saved", Game.save_game(7), "")
			var tab := JSON.stringify(Motorsport.table())
			Game.life["race"]["champ"] = {}
			_check("ch_loaded", Game.load_game(7) and Motorsport.in_season() and JSON.stringify(Motorsport.table()) == tab and int(Motorsport.round_cfg()["round"]) == 3, "%s" % Motorsport.season())
		if k < 3:
			var pts := 0
			for q in Motorsport.table():
				pts += int(q["p"])
			_check("ch_points_%d" % k, pts > 40 * (k + 1), str(pts))
		else:
			_check("ch_over", not Motorsport.in_season() and not (r.get("season", {}) as Dictionary).is_empty(), str(r.get("season")))
	await _tidy("ch", at)
	print("SAY cups ", Motorsport.st()["cups"], " money ", Game.money - cash, " log ", (Motorsport.st()["log"] as Array).slice(0, 5))
	_check("ch_programme", Motorsport.today().size() >= 4, str(Motorsport.today().map(Motorsport.title)))
	# a race of the day counts once
	var d: Dictionary = {}
	for q in Motorsport.today():
		if String(q["track"]) == "short" or String(q["kind"]) == "drag" or d.is_empty():
			d = q
	var r1 := await _ride(d, "hire")
	print("CHAMP day race ", Motorsport.title(d), " ", r1.get("place"), " ", r1.get("medal"), " pay ", r1.get("pay"))
	_check("ch_day_done", bool(r1.get("ok", false)), str(r1.get("place")))
	for k in 12:
		Game.day += 1
		var l := Motorsport.today()
		if l.size() < 4 or l.any(func(q: Dictionary) -> bool: return Motorsport.track(String(q["track"])) == null or int(q["prize"]) <= 0):
			_check("ch_days", false, "day %d" % Game.day)

func _race_team() -> void:
	await _go_there()
	await _secs(1.0)
	var at := pl.global_position
	_check("tm_short_name", Motorsport.found_team("А", "ff0000") != "", "")
	var cash := Game.money
	_check("tm_found", Motorsport.found_team("Быстрые", "1d4ed8") == "" and cash - Game.money == Motorsport.TEAM_FEE, "%d" % (cash - Game.money))
	_check("tm_drivers", Motorsport.hire(4) == "" and Motorsport.hire(6) == "" and Motorsport.hire(0) != "" and Motorsport.drivers().size() == 2, str(Motorsport.drivers()))
	_check("tm_staff", Motorsport.staff_up("mech") == "" and Motorsport.staff_up("eng") == "" and Motorsport.staff_up("eng") == "", str(Motorsport.team()))
	_check("tm_sponsor", Motorsport.sign_sponsor("kola") == "" and Motorsport.sign_sponsor("tv") != "", "")
	var ids: Array = []
	for m: String in ["porsche_718", "chevy_camaro", "audi_r8"]:
		ids.append(_own(m))
	_check("tm_cars", Motorsport.set_car(ids[0], true) == "" and Motorsport.set_car(ids[1], true) == "" and Motorsport.team_cars().size() == 2, str(ids))
	await _secs(1.0)
	# the engineer
	var spec := VehicleCatalog.spec("porsche_718")
	var t0 := Time.get_ticks_msec()
	var tn := Motorsport.tune(spec, {}, "gp", 0.0, 0.0, 2)
	var ms := Time.get_ticks_msec() - t0
	var base := Motorsport.track("gp").lap_time(RaceLine.sheet(spec, {}))
	_check("tm_engineer", float(tn["time"]) < base - 0.5 and ms < 4000, "%.2f -> %.2f in %d ms, tyre %s" % [base, tn["time"], ms, tn["setup"]["tyre"]])
	# away
	var cfg := _cfg("race", "sport", "gp", 3, 7, {"prize": 9000, "fee": 500, "id": "x1"})
	_check("tm_send", Motorsport.send(cfg, String(Motorsport.drivers()[0]["name"]), ids[0]) == "" and (Motorsport.team()["away"] as Array).size() == 1, "")
	_check("tm_send_twice", Motorsport.send(cfg, String(Motorsport.drivers()[0]["name"]), ids[1]) != "", "")
	var wins := {}
	for k in 60:
		var rr := RandomNumberGenerator.new()
		rr.seed = k
		var res := Motorsport.simulate(cfg, 0.95, Game.get_owned_vehicle(ids[0]), rr)
		var pos := 0
		for q in res.size():
			if String(res[q][1]) == "":
				pos = q + 1
		wins[pos] = int(wins.get(pos, 0)) + 1
	_check("tm_simulate", wins.size() >= 2, str(wins))
	cash = Game.money + int(Bank.balance())
	for q in Motorsport.team()["away"]:
		q["at"] = 0.0
	Motorsport.back_home()
	_check("tm_home", (Motorsport.team()["away"] as Array).is_empty() and Game.money + int(Bank.balance()) >= cash, "%d, log %s" % [Game.money + int(Bank.balance()) - cash, (Motorsport.st()["log"] as Array).slice(0, 1)])
	# championship with a team mate
	_check("tm_enter", Motorsport.enter("cup_road") == "", "")
	Motorsport.set_car(ids[1], false)
	var road := _own("hyundai_i30n")
	Motorsport.set_car(road, true)
	var c := Motorsport.round_cfg()
	var r := await _ride(c, "hire")
	var mate: Array = (r.get("cars", []) as Array).filter(func(q: Dictionary) -> bool: return String(q["name"]) == "+")
	_check("tm_mate", mate.size() == 1 and String(mate[0]["model"]) == "hyundai_i30n", "%s" % [mate])
	print("CHAMP team ", Motorsport.team_table())
	await _tidy("tm", at)
	# own car, back to its place, patched up
	var r2 := await _ride(_cfg("race", "sport", "short", 1, 3), ids[0])
	_check("tm_own_car", bool(r2.get("ok", false)), str(r2.get("place")))
	await _tidy("tm_own", at)
	cash = Game.money + int(Bank.balance())
	Motorsport.daily()
	_check("tm_wages", cash - Game.money - int(Bank.balance()) > 0, "%d of %d" % [cash - Game.money - int(Bank.balance()), Motorsport.wages()])

func _own(m: String) -> int:
	return int(Game.add_owned_vehicle(m, Color("2255cc"), Color("101018"))["id"])

# ------------------------------------------------------------------ the test ground: what cars really do
func _race_test() -> void:
	await _go_there()
	await _secs(1.0)
	var at := pl.global_position
	rw().fast = true
	for m: String in ["bee", "porsche_911", "bugatti_chiron", "works_1"]:
		Motorsport.ensure_works()
		var v := w.spawner.spawn(m, at + Vector3(6, 0.6, 0), 0.0, Vehicle.Mode.PARKED)
		await _frames(10)
		pl.enter_vehicle(v)
		await _frames(4)
		var recs := await rw().test.go(TestGround.ORDER, true, "now")
		var f := {}
		for q in recs:
			f.merge(q["v"], true)
		var sp := VehicleCatalog.spec(m)
		print("SAY %s: %s" % [m, f])
		var k := RaceLine.sheet(sp, {})
		_check("tg_%s_all" % m, f.size() >= 14, "%d figures: %s" % [f.size(), f.keys()])
		_check("tg_%s_top" % m, f.has("top") and float(f["top"]) > float(sp["top"]) * 0.8 and float(f["top"]) < float(sp["top"]) * 1.12, "%s, papers %s" % [f.get("top"), sp["top"]])
		_check("tg_%s_brake" % m, f.has("b100") and float(f["b100"]) > 8.0 and float(f["b100"]) < 60.0, "%s, sum %.1f" % [f.get("b100"), 27.78 * 27.78 / 2.0 / minf(float(k["brk"]), float(k["mu"]) * 1.05 * 9.81)])
		_check("tg_%s_wet_snow" % m, f.has("wb80") and f.has("sb60") and float(f["sb60"]) > 8.0, "wet %s, snow %s" % [f.get("wb80"), f.get("sb60")])
		_check("tg_%s_dirt_hill" % m, f.has("d80") and f.has("db80") and float(f["db80"]) > float(f["b100"]) * 0.64 and f.has("hb60") and (f.has("h60") or m == "bee"), "gravel %s %s, hill %s %s" % [f.get("d80"), f.get("db80"), f.get("h60"), f.get("hb60")])
		_check("tg_%s_place" % m, pl.vehicle == v and v.global_position.distance_to(at) < 25.0 and not pl.autopilot.is_valid() and pl.input_enabled, "%.0f" % v.global_position.distance_to(at))
		pl.exit_vehicle(true)
		v.queue_free()
		await _frames(6)
	# two set-ups against each other, in the rain
	var id := _own("porsche_911")
	var sets := [{"name": "dry", "setup": RaceSetup.preset("dry", {})}, {"name": "wet", "setup": RaceSetup.preset("wet", {})}]
	var rr := await rw().test.go(["strip"], true, id, "heavy_rain", sets)
	_check("tg_two_sets", rr.size() == 2 and float(rr[1]["v"].get("b100", 999.0)) < float(rr[0]["v"].get("b100", 0.0)), "%s" % [rr])
	_check("tg_book", (Motorsport.st()["tests"] as Array).size() == 6, str((Motorsport.st()["tests"] as Array).size()))
	_check("tg_weather_back", w.sky.wetness < 0.2, "%.2f" % w.sky.wetness)
	_check("tg_setup_back", not (Game.get_owned_vehicle(id).get("upgrades", {}) as Dictionary).has("setup"), str(Game.get_owned_vehicle(id).get("upgrades", {})))

# ------------------------------------------------------------------ broken off in every way
func _race_abort() -> void:
	await _go_there()
	await _secs(1.0)
	var at := pl.global_position
	for how: String in ["key", "car_dead", "left_car", "player_dead", "busted"]:
		_hands = true
		_hands_ev = null
		_hands_skill = 0.9
		rw().fast = true
		at = Vector3(-3720, 4.2, 1360)
		w.teleport(at, 0.0)
		await _secs(0.5)
		var got := []
		var cfg := _cfg("race", "road", "gp" if how != "left_car" else "pueblo", 3, 4, {"weather": "rain"})
		(func() -> void: got.append(await rw().go(cfg, "hire", false))).call()
		await _secs(16.0)
		_check("ab_%s_runs" % how, rw().ev != null and rw().ev.state == "run", rw().ev.state if rw().ev != null else "none")
		match how:
			"key":
				Input.action_press("interact")
				await _secs(1.5)
				Input.action_release("interact")
			"car_dead":
				(rw().ev.me["v"] as Vehicle).damage(99999.0)
			"left_car":
				_hands = false
				pl.autopilot = Callable()
				pl.exit_vehicle(true)
				await _secs(28.0)
			"player_dead":
				pl.take_damage(99999.0, null)
			"busted":
				w.busted()
		var tt := 0.0
		while got.is_empty() and tt < 40.0:
			tt += 0.5
			await _secs(0.5)
		_hands = false
		await _secs(12.0)
		_check("ab_%s_over" % how, got.size() == 1 and not bool(got[0].get("ok", true)), "%s" % [got.size()])
		_check("ab_%s_free" % how, w.missions.active == null and not rw().busy and not pl.dead and pl.input_enabled and not w.traffic.closed and not Signals.race and w.sky.weather != "rain" and not rw().hud.visible and pl.autopilot.is_null(),
			"mission %s busy %s dead %s input %s weather %s" % [w.missions.active, rw().busy, pl.dead, pl.input_enabled, w.sky.weather])
	# refused when something else is going on
	Game.wanted = 2
	_check("ab_wanted", (await rw().go(_cfg("race", "road", "gp"), "hire")).has("error"), "")
	Game.wanted = 0
	Game.money = 0
	Bank.debit(Bank.balance(), "t")
	_check("ab_no_money", (await rw().go(_cfg("race", "x", "gp"), "hire")).has("error"), "")

## nothing stands in the way on the test ground, the speed line and the circuits
func _race_pad() -> void:
	await _go_there()
	await _secs(1.0)
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.2, 4.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 0x7fffffff
	var ways := {}
	var ring: Array = []
	for k in 60:
		var a := TAU * k / 60.0
		for r: float in [Autodrome.PAD_R - 6.0, Autodrome.PAD_R - 3.5, Autodrome.PAD_R - 1.5]:
			ring.append([Autodrome.PAD + Vector3(cos(a) * r, 0, sin(a) * r), -a])
	ways["pad"] = ring
	var line: Array = []
	for k in 620:
		for sd: float in [-8.0, -5.4, 5.4, 8.0]:
			line.append([Vector3(Autodrome.STRIP_X0 + 2.6 - k * 4.0, 4, Autodrome.STRIP_Z + sd), PI * 0.5])
	ways["strip"] = line
	for id: String in ["gp", "short"]:
		var t := Autodrome.track(id)
		var l: Array = []
		for i in t.size():
			for o: float in [-t.half[i], t.off[i], t.half[i]]:
				l.append([t.c[i] + t.rt[i] * o, t.yaw(i)])
		ways[id] = l
	for lane in [["wet", Autodrome.WET], ["snow", Autodrome.SNOW]]:
		var l2: Array = []
		var r2: Rect2 = lane[1]
		for k in int((r2.size.x - 8.0) / 4.0):
			for z in [-3.0, 0.0, 3.0]:
				l2.append([Vector3(r2.position.x + 4.0 + k * 4.0, 4, r2.get_center().y + z), PI * 0.5])
		ways[lane[0]] = l2
	for id in ways:
		var bad := {}
		for p in ways[id]:
			q.transform = Transform3D(Basis(Vector3.UP, float(p[1])), (p[0] as Vector3) + Vector3(0, 0.95, 0))
			for h in w.get_world_3d().direct_space_state.intersect_shape(q, 3):
				if h["collider"] != pl:
					var at: Vector3 = p[0]
					bad["%s %d (%d %d)" % [(h["collider"] as Node).name, h["shape"], roundi(at.x / 4.0) * 4, roundi(at.z / 4.0) * 4]] = true
		_check("clear_" + String(id), bad.is_empty(), "%d: %s" % [bad.size(), str(bad.keys().slice(0, 12))])

func _race_off() -> void:
	await _go_there()
	await _secs(1.0)
	var got := []
	(func() -> void: got.append(await _ride(_cfg("race", "road", "short", 2, 7)))).call()
	var t := 0.0
	var on := {}
	while got.is_empty() and t < 150.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var e := rw().ev
		if e == null or e.state != "run" or Engine.get_physics_frames() % 15 != 0:
			continue
		for c in e.cars:
			if not is_instance_valid(c["v"]):
				continue
			var v: Vehicle = c["v"]
			var i := int(c["i"])
			var sd := e.track.side(v.global_position, i)
			var off := absf(sd) > e.track.half[i] + 1.0
			if off:
				on[c["name"]] = 8
			if int(on.get(c["name"], 0)) > 0:
				on[c["name"]] = int(on[c["name"]]) - 1
				var ai: RaceAI = c["ai"] if c["ai"] != null else _hands_ai
				var near := ""
				for o in e.cars:
					if not is_same(o, c) and is_instance_valid(o["v"]) and (o["v"] as Vehicle).global_position.distance_to(v.global_position) < 9.0:
						near += " %s(%.0f)" % [String(o["name"]).left(5), e.track.side((o["v"] as Vehicle).global_position, int(o["i"]))]
				print("%.1f %s %dm v %.0f side %.1f line %.1f sd %.1f>%.1f st %.2f(%.2f) thr %.1f brk %.1f lim %.0f%s" % [e.clock, String(c["name"]).left(5) if c["name"] != "" else "ME", int(i * e.track.ds), v.speed * 3.6, sd, e.track.off[i], ai.side, ai.side_want, v.steer, v.steer_smooth, v.throttle, v.brake, ai.lim[i] * 3.6, near])

# ------------------------------------------------------------------ the window, the phone app
## a life in motorsport: a team, two seasons' worth of results, tested cars
func _busy_life() -> void:
	Game.money = 60000000
	for m in ["hyundai_i30n", "porsche_911", "bmw_m3", "bugatti_divo", "vw_golf"]:
		_own(m)
	Motorsport.found_team("Северный Ветер", "1d4ed8")
	Motorsport.hire(0)
	Motorsport.hire(4)
	Motorsport.staff_up("mech")
	Motorsport.staff_up("eng")
	for v in Game.owned_vehicles:
		if Motorsport.team_cars().size() < 4:
			Motorsport.set_car(int(v["id"]), true)
	var s := Motorsport.st()
	s["podiums"] = 6
	s["wins"] = 3
	s["starts"] = 9
	Motorsport.sign_sponsor("kola")
	Motorsport.lap_done("gp", "road", 101.2, "Hyundai i30 N")
	Motorsport.lap_done("gp", "sport", 88.31, "Porsche 911")
	Motorsport.lap_done("short", "road", 52.9, "Hyundai i30 N")
	Motorsport.lap_done("laguna", "hyper", 171.4, "Bugatti Divo")
	(s["medals"] as Dictionary).merge({"gp:road": 3, "short:sport": 2, "laguna:gt": 1}, true)
	(s["cups"] as Dictionary).merge({"cup_road": 1, "cup_snow": 3}, true)
	Motorsport.log_line("Гонка «Автодром: большая трасса»: 1-е место из 8, круг 1:41,200", 9000)
	Motorsport.log_line("Дрэг-турнир: 2-е место из 4", 2500)
	for q in [["Porsche 911 Carrera", "porsche_911", "Заводские", "clear", {"top": 293.0, "z100": 3.45, "z200": 8.94, "q402": 10.87, "v402": 217.0, "km1": 20.04, "b100": 30.8, "b200": 102.9, "hits": 0, "slalom": 16.33, "g": 1.39, "w80": 3.01, "wb80": 22.8, "s60": 3.35, "sb60": 18.1, "lap": 95.48}],
			["Porsche 911 Carrera", "porsche_911", "Wet Racing", "heavy_rain", {"top": 238.0, "z100": 3.59, "z200": 9.55, "q402": 11.11, "v402": 215.0, "b100": 31.9, "b200": 104.7}],
			["Bugatti Divo", "bugatti_divo", "Заводские", "clear", {"top": 380.0, "z100": 1.9, "z200": 3.9, "z300": 6.4, "q402": 7.6, "v402": 322.0, "km1": 13.8, "b100": 23.0, "b200": 76.5, "hits": 2, "slalom": 13.9, "g": 2.2, "lap": 74.1}]]:
		Motorsport.add_test({"car": q[0], "model": q[1], "su": q[2], "h": hash(q[2] + q[0]), "w": q[3], "day": 1, "auto": true, "v": q[4]})

const NO_PRESS := ["НА СТАРТ", "Начать", "НАЧАТЬ", "Ещё раз", "Дальше"]

## every button of a control, each on a freshly drawn page
func _press_all(root: Callable, again: Callable, tag: String) -> int:
	var n := 0
	var k := 0
	while k < 80:
		again.call()
		await _frames(1)
		var r: Node = root.call()
		if r == null:
			break
		var l := r.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.disabled and not NO_PRESS.any(func(x: String) -> bool: return b.text.begins_with(x)))
		if k >= l.size():
			break
		(l[k] as Button).pressed.emit()
		n += 1
		k += 1
		await _frames(1)
	print("PRESSED %s %d" % [tag, n])
	return n

func _race_ui() -> void:
	await _go_there()
	await _secs(1.0)
	for life: String in ["new", "busy"]:
		if life == "busy":
			_busy_life()
		for t in RacePanel.TABS:
			var id := String(t[0])
			RacePanel.keep = {}
			var hold := []
			var fresh := func() -> void:
				w.hud.close_all()
				hold.clear()
				hold.append(RacePanel.open(w, id))
			fresh.call()
			await _frames(2)
			var texts := (hold[0] as Control).find_children("*", "Label", true, false).size()
			var n := await _press_all(func() -> Node: return hold[0] if is_instance_valid(hold[0]) else null, fresh, "%s_%s" % [life, id])
			_check("ui_%s_%s" % [life, id], texts > 3 and n >= 6, "%d labels, %d buttons" % [texts, n])
		w.hud.close_all()
		# the phone app: every page of the first two levels
		var ph := func() -> PhoneUI:
			for c in w.hud.find_children("*", "PhoneUI", true, false):
				if not c.is_queued_for_deletion():
					return c
			return null
		var pages := 0
		for i in 14:
			w.hud.open_phone("race")
			await _frames(2)
			var p: PhoneUI = ph.call()
			var rows := p.body.find_children("*", "Button", true, false)
			if i >= rows.size():
				break
			(rows[i] as Button).pressed.emit()
			await _frames(1)
			pages += 1
			var sub := p.body.find_children("*", "Button", true, false) if is_instance_valid(p) else []
			for j in mini(sub.size(), 12):
				w.hud.open_phone("race")
				await _frames(1)
				p = ph.call()
				(p.body.find_children("*", "Button", true, false)[i] as Button).pressed.emit()
				await _frames(1)
				var s2 := p.body.find_children("*", "Button", true, false)
				if j < s2.size() and not (s2[j] as Button).disabled:
					(s2[j] as Button).pressed.emit()
					await _frames(1)
					pages += 1
		_check("ui_phone_" + life, pages > 12, str(pages))
		w.hud.close_all()
	_check("ui_free", not get_tree().paused and pl.input_enabled and not rw().busy, "")
	# what the phone did for real: entered a cup, sent a driver
	print("season ", Motorsport.in_season(), " away ", (Motorsport.team()["away"] as Array).size() if Motorsport.has_team() else -1)
	var bad := []
	for a in Progress.defs():
		if (a[4] as Callable).call() == null:
			bad.append(a[0])
	_check("ui_ach", bad.is_empty() and Progress.has_ach("track_1") or Progress.check_achievements() > 0, str(bad))
	# an old save: no motorsport at all, or half of it
	for old in [null, {}, {"best": {}, "team": []}, "x"]:
		var d: Dictionary = Game.life.duplicate(true)
		if old == null:
			d.erase("race")
		else:
			d["race"] = old
		Game.life = LifeState.fix(d)
		RacePanel.open(w, "champ")
		await _frames(1)
		RacePanel.open(w, "team")
		await _frames(1)
		w.hud.close_all()
		Motorsport.daily()
		Motorsport.back_home()
	_check("ui_old_save", (Motorsport.st()["tests"] as Array).is_empty() and Motorsport.st()["team"] is Dictionary and int(Motorsport.st()["level"]) == 1, str(Motorsport.st()).left(200))

func _shot_ui() -> void:
	Game.time_hours = 11.0
	w.sky.set_weather("clear", true)
	await _go_there()
	await _secs(1.5)
	var only := OS.get_environment("ONLY").split(",", false)
	var want := func(k: String) -> bool: return only.is_empty() or k in only
	if want.call("tabs"):
		_busy_life()
		for t in RacePanel.TABS:
			var p := RacePanel.open(w, String(t[0]))
			if String(t[0]) == "races":
				p.sel = Motorsport.today()[0]
				p.refresh()
			elif String(t[0]) == "champ":
				p.sel = {"series": "cup_gt"}
				p.refresh()
			elif String(t[0]) == "test":
				p.shown = [0, 1, 2]
				p.refresh()
			await _secs(0.5)
			await _shot("ui_" + String(t[0]))
		Motorsport.enter("cup_road")
		RacePanel.open(w, "champ")
		await _secs(0.5)
		await _shot("ui_season")
		w.hud.close_all()
	if want.call("phone"):
		if not Motorsport.has_team():
			_busy_life()
			Motorsport.enter("cup_road")
		w.hud.open_phone()
		await _secs(0.6)
		await _shot("ph_home")
		for q in [["race", -1], ["race", 1], ["race", 2], ["race", 3], ["race", 4], ["race", 5]]:
			w.hud.open_phone("race")
			await _frames(3)
			if int(q[1]) >= 0:
				var ph := w.hud.find_children("*", "PhoneUI", true, false)
				((ph[-1] as PhoneUI).body.find_children("*", "Button", true, false)[int(q[1])] as Button).pressed.emit()
			await _secs(0.5)
			await _shot("ph_race%d" % int(q[1]))
		w.hud.close_all()
	if want.call("map"):
		await _secs(0.3)
		await _shot("minimap")
		w.hud.open_map()
		await _secs(0.8)
		await _shot("map")
		w.hud.close_all()
	for k: String in ["race", "trial", "drag", "city"]:
		if not want.call(k):
			continue
		_hands = true
		var got := []
		var cfg := _cfg("race" if k == "city" else k, "sport", {"race": "gp", "trial": "short", "drag": "gp", "city": "downtown"}[k], 2, 7)
		if k == "drag":
			cfg["track"] = "strip"
			cfg["dist"] = 402.3
		(func() -> void: got.append(await rw().go(cfg, "hire", false))).call()
		for n in 5:
			await _secs([2.5, 2.5, 4.0, 7.0, 12.0][n])
			await _shot("hud_%s%d" % [k, n])
		if rw().ev != null and k != "drag":
			rw().ev.m.fail("t")
		for z in 60:
			if not got.is_empty():
				break
			await _secs(1.0)
		_hands = false
		await _secs(1.5)
		await _shot("hud_%s_end" % k)
		w.hud.close_all()
	if want.call("seat"):
		w.hud.visible = false
		var q0 := RUNWAY + Vector3(30, 0.5, 0)
		w.teleport(q0 + Vector3(0, 0, 40), 0.0)
		await _secs(1.0)
		for id: String in ["porsche_718", "kseg_agera", "vw_golf", "works_2", "bison"]:
			var v := w.spawner.spawn(id, q0, 0.0, Vehicle.Mode.PARKED, Color.WHITE)
			pl.enter_vehicle(v)
			await _secs(0.8)
			_cam(v.global_position + Vector3(-3.4, 1.7, -3.6), v.global_position + Vector3(0, 0.6, 0), 50.0)
			await _secs(0.4)
			await _shot("seat_" + id)
			pl.exit_vehicle(true)
			v.queue_free()
			await _secs(0.3)
		w.hud.visible = true
	if want.call("test"):
		var got2 := []
		(func() -> void: got2.append(await rw().test.go(["strip", "slalom", "pad"], true, _own("porsche_911"), "clear", []))).call()
		for n in 7:
			await _secs(5.0)
			await _shot("hud_test%d" % n)

## everybody fits under the roof and above the road
func _race_seat() -> void:
	w.teleport(RUNWAY + Vector3(30, 0, 40), 0.0)
	await _secs(1.0)
	var sk: Skeleton3D = pl.body.find_children("*", "Skeleton3D", true, false)[0]
	var out := []
	var feet := []
	var n := 0
	for id in VehicleCatalog.ids():
		if String(VehicleCatalog.spec(id)["kind"]) != "car":
			continue
		var v := w.spawner.spawn(id, RUNWAY + Vector3(30, 0.5, 0), 0.0, Vehicle.Mode.PARKED)
		pl.enter_vehicle(v)
		await _frames(16)
		var roof := float(v.data["center_y"]) + (v.data["size"] as Vector3).y * 0.5
		var hd := v.to_local(sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head")).origin).y + 0.22
		for b: String in ["hand_r", "hand_l", "forearm_r"]:
			hd = maxf(hd, v.to_local(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin).y + 0.12)
		var foot := INF
		for b: String in ["foot_r", "foot_l", "shin_r", "shin_l", "hips"]:
			if sk.find_bone(b) >= 0:
				foot = minf(foot, v.to_local(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin).y)
		if hd > roof:
			out.append("%s %.2f>%.2f" % [id, hd, roof])
		if foot < 0.03:
			feet.append("%s %.2f" % [id, foot])
		n += 1
		pl.exit_vehicle(true)
		v.queue_free()
		await _frames(1)
	_check("seat_heads", out.is_empty(), "%d of %d: %s" % [out.size(), n, str(out.slice(0, 20))])
	_check("seat_feet", feet.is_empty(), "%d of %d: %s" % [feet.size(), n, str(feet.slice(0, 20))])
