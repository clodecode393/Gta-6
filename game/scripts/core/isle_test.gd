extends "res://scripts/core/empire_test.gd"
## Tests of the archipelago, the airports and the flights: --autotest=isle_map | isle_go | … | isle_all;
## isle_shots takes pictures

const ISLE := ["isle_map", "isle_go", "isle_life", "air_plan", "air_paths", "air_port", "air_fly", "air_ui"]
const PICS := ["air_shots", "air_halls", "air_trip"]

func _groups() -> Array:
	return ISLE + (PICS if OS.get_environment("SHOTS") != "" else [])

# ------------------------------------------------------------------ pictures: SHOTS=isles ONLY=a,b
func _shot_map() -> void:
	w.hud.open_map()
	await _frames(20)
	var m: Minimap = null
	for c in w.hud.overlay.get_children():
		if c is Minimap:
			m = c
	m.zoom = 0.105
	m.pan = MapRenderer.world_to_map(Vector3.ZERO)
	await _secs(0.4)
	await _shot("map_all")
	for s: Dictionary in Isles.LIST:
		m.zoom = 560.0 / (float(s["half"]) * 2.0 / MapRenderer.M_PER_PX)
		m.pan = MapRenderer.world_to_map(Vector3((s["c"] as Vector2).x, 0, (s["c"] as Vector2).y))
		await _secs(0.3)
		await _shot("map_" + String(s["id"]))

func _shot_isles() -> void:
	Game.time_hours = float(OS.get_environment("HOUR")) if OS.get_environment("HOUR") != "" else 11.0
	w.sky.set_weather("clear", true)
	w.hud.visible = false
	var only := OS.get_environment("ONLY").split(",", false)
	for s: Dictionary in Isles.LIST:
		var id := String(s["id"])
		if not only.is_empty() and not id in only:
			continue
		var c: Vector2 = s["c"]
		var hf: float = s["half"]
		var p0 := Vector3(c.x, 30, c.y)
		if s.has("air"):
			p0 = Vector3((s["air"]["o"] as Vector2).x, 5, (s["air"]["o"] as Vector2).y - 35.0)
		var t0 := Time.get_ticks_msec()
		w.teleport(p0, 0.0)
		print("SHOT %s teleport %d ms" % [id, Time.get_ticks_msec() - t0])
		await _secs(2.5)
		var views := {"air1": [Vector3(c.x + hf * 0.75, hf * 0.42, c.y + hf * 1.05), Vector3(c.x, 0, c.y), 60.0], "air2": [Vector3(c.x - hf * 0.8, hf * 0.3, c.y - hf * 0.8), Vector3(c.x, 20, c.y), 60.0]}
		if not (s["town"] as Array).is_empty():
			var trc := Isles.town_rect(s)
			var tc := trc.get_center()
			views["town"] = [Vector3(trc.position.x - 160, 120, trc.end.y + 100), Vector3(tc.x, 15, tc.y), 60.0]
			views["street"] = [Vector3(trc.position.x + 240, 6.5, trc.position.y + 130), Vector3(trc.position.x + 240, 12, trc.position.y + 400), 65.0]
		for k in views:
			_cam(views[k][0], views[k][1], views[k][2])
			await _secs(1.0)
			await _shot("%s_%s" % [id, k])
		for part: String in IsleBuild.parts(id):
			var kits: Array = w.isle.up[id]["kits"]
			var kt: BuildKit = kits[IsleBuild.parts(id).find(part)]
			var f := kt.xf
			var r: Array = LOOK.get(part.split(":")[0], [Vector3(30, 16, 40), Vector3(0, 3, 0)])
			_cam(f * (r[0] as Vector3), f * (r[1] as Vector3), 62.0)
			await _secs(1.0)
			await _shot("%s_%s" % [id, part.replace(":", "_")])

const LOOK := {"port": [Vector3(38, 24, -34), Vector3(-2, 1, 40)], "tower": [Vector3(90, 40, 110), Vector3(0, 80, 0)], "hill": [Vector3(14, 6, 18), Vector3(-6, 0, -20)],
	"lagoon": [Vector3(60, 34, -20), Vector3(0, 2, 90)], "club": [Vector3(34, 16, 34), Vector3(0, 0, -4)], "beach": [Vector3(26, 9, -30), Vector3(-6, 1, 6)],
	"temple": [Vector3(34, 26, 58), Vector3(0, 10, 0)], "falls": [Vector3(8, 9, 34), Vector3(0, 8, -8)], "crater": [Vector3(150, 420, 180), Vector3(0, 330, 0)], "springs": [Vector3(20, 11, 26), Vector3(0, 0, -4)],
	"village": [Vector3(70, 34, 70), Vector3(0, 0, 0)], "radar": [Vector3(44, 20, 44), Vector3(0, 6, 0)], "wreck": [Vector3(40, 18, -46), Vector3(0, 2, 4)], "strip": [Vector3(170, 30, 40), Vector3(60, 0, -20)],
	"bunker": [Vector3(20, 10, 30), Vector3(0, 2, 0)]}

# ------------------------------------------------------------------ geography, roads, houses, points
func _isle_map() -> void:
	var g := w.gen
	_check("isles_thirteen", Isles.LIST.size() == 13 and g.airports.size() == 5, "%d, airports %d" % [Isles.LIST.size(), g.airports.size()])
	# pieces of height map do not touch each other or San Mirado, and all lie inside the world
	var bad := []
	for a: Dictionary in Isles.LIST:
		var ra := Rect2((a["c"] as Vector2) - Vector2.ONE * float(a["half"]), Vector2.ONE * float(a["half"]) * 2.0)
		if ra.intersects(Rect2(-WorldGen.HALF, -WorldGen.HALF, WorldGen.HALF * 2, WorldGen.HALF * 2)) or not Rect2(-Isles.LIMIT, -Isles.LIMIT, Isles.LIMIT * 2, Isles.LIMIT * 2).encloses(ra):
			bad.append(a["id"])
		for b: Dictionary in Isles.LIST:
			if a["id"] != b["id"] and ra.intersects(Rect2((b["c"] as Vector2) - Vector2.ONE * float(b["half"]), Vector2.ONE * float(b["half"]) * 2.0)):
				bad.append("%s/%s" % [a["id"], b["id"]])
		# the coast is inside the piece: its edge is the sea floor all round
		var id := String(a["id"])
		var h: PackedFloat32Array = g.isles.h[id]
		var n: int = g.isles.n[id]
		for k in n:
			for v in [h[k], h[(n - 1) * n + k], h[k * n], h[k * n + n - 1]]:
				if v > Isles.FLOOR + 0.6:
					bad.append("%s edge %.1f" % [id, v])
					break
			if bad.size() > 6:
				break
	_check("isles_apart", bad.is_empty(), str(bad.slice(0, 6)))
	# roads: every junction of an island can be reached from its airport, no road is steep, none lies in the water
	for s: Dictionary in Isles.LIST:
		var id := String(s["id"])
		if (s["town"] as Array).is_empty() or id == OwnCity.ID:          # (the player's city: town_world)
			continue
		var ns := []
		var low := 0
		var steep := 0.0
		var len := 0.0
		var off := 0.0
		for e in range(g.home_edges, g.edges.size()):
			var ed: Dictionary = g.edges[e]
			if String(ed["isle"]) != id:
				continue
			var a: Vector3 = g.nodes[ed["a"]]
			var b: Vector3 = g.nodes[ed["b"]]
			len += float(ed["len"])
			steep = maxf(steep, absf(a.y - b.y) / maxf(float(ed["len"]), 0.1))
			for t in [0.0, 0.25, 0.5, 0.75]:
				var p := a.lerp(b, t)
				var o2 := absf(g.height_at(p.x, p.z) - p.y)
				off = maxf(off, o2)
				if o2 > 1.0:
					print("OFF %s %s t %.2f: road %.1f ground %.1f, a %s b %s" % [id, ed["name"], t, p.y, g.height_at(p.x, p.z), a.round(), b.round()])
				if g.height_at(p.x, p.z) < 1.6:
					low += 1
			for q in [int(ed["a"]), int(ed["b"])]:
				if not ns.has(q):
					ns.append(q)
		var ap: Vector3 = g.poi_by_id["airport_" + id]["pos"]
		var from := g.nearest_node(ap)
		var lost := 0
		for q in ns:
			if g.astar.get_id_path(from, q).is_empty():
				lost += 1
		_check("roads_" + id, lost == 0 and low == 0 and steep < 0.125 and off < 1.2 and ns.has(from) and len > 9000.0, "%d junctions, %.1f km, steepest %.3f, %d in the water, off the ground %.2f, lost %d, airport by the road %.0f m" % [
			ns.size(), len / 1000.0, steep, low, off, lost, g.nodes[from].distance_to(ap)])
		var bs := g.buildings_of(id)
		var types := {}
		for p in g.pois:
			if String(p.get("isle", "")) == id:
				types[p["type"]] = int(types.get(p["type"], 0)) + 1
		var hang := 0.0
		for b2: Dictionary in bs:
			var r: Rect2 = b2["rect"]
			for c in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
				hang = maxf(hang, absf(g.height_at(c.x, c.y) + 0.15 - float(b2["y0"])))
		var want := ["hotel", "food", "store", "gas", "airport", "marina", "atm", "property", "hospital"]
		var miss := want.filter(func(t: String) -> bool: return not types.has(t))
		_check("town_" + id, miss.is_empty() and bs.size() > 40 and hang < 0.4, "%d houses, off the ground %.2f, no %s, %s" % [bs.size(), hang, miss, types])
	# doors stand free and are above the sea
	var wrong := []
	for p in g.pois:
		if String(p.get("isle", "")) == "":
			continue
		var q: Vector3 = p["pos"]
		if q.y < 0.8 or absf(g.height_at(q.x, q.z) - q.y) > 1.3:
			wrong.append("%s %s ground %.1f" % [p["id"], q.round(), g.height_at(q.x, q.z)])
	_check("isle_points", wrong.is_empty(), str(wrong.slice(0, 8)))
	# nothing of the old map moved
	_check("home_first", g.home_buildings > 1000 and g.home_edges > 1000 and range(g.home_buildings).all(func(i: int) -> bool: return Isles.land(Vector3((g.buildings[i]["rect"] as Rect2).position.x, 0, (g.buildings[i]["rect"] as Rect2).position.y)) == ""), "%d houses, %d roads" % [g.home_buildings, g.home_edges])
	_check("no_road_over_sea", g.route(Vector3(-1500, 4, 300), g.poi_by_id["airport_aurora"]["pos"]).is_empty() and g.route(g.poi_by_id["airport_aurora"]["pos"], g.poi_by_id["port_aurora"]["pos"]).size() > 5, "")

# ------------------------------------------------------------------ islands come and go
func _isle_go() -> void:
	var g := w.gen
	for s: Dictionary in Isles.LIST:
		var id := String(s["id"])
		var c: Vector2 = s["c"]
		var p := Vector3(c.x, g.height_at(c.x, c.y) + 1.0, c.y)
		if s.has("air"):
			p = Vector3(g.poi_by_id["airport_" + id]["pos"])
		var t0 := Time.get_ticks_msec()
		w.teleport(p, 0.0)
		var ms := Time.get_ticks_msec() - t0
		await _secs(1.2)
		var gy := g.height_at(pl.global_position.x, pl.global_position.z)
		_check("stand_" + id, w.isle.up.has(id) and pl.is_on_floor() and absf(pl.global_position.y - gy) < 1.6, "%d ms, y %.2f ground %.2f, %s" % [ms, pl.global_position.y, gy, w.isle.up.keys()])
	_check("far_ones_gone", w.isle.up.size() <= 4, str(w.isle.up.keys()))
	# the sights that are built by hand stand on the ground, and one can stand on them
	w.teleport(Vector3(-1500, 5, 300), 0.0)
	await _secs(1.5)
	for i in 30:
		if w.isle.up.is_empty():
			break
		await _secs(0.5)
	_check("all_put_away", w.isle.up.is_empty(), str(w.isle.up.keys()))
	var cols := w.builder.colliders.size()
	# flying there: the island is put up in the background, no long frame
	w.isle._t = 0.0
	pl.global_position = Vector3(-2400, 900, 5000)
	pl.velocity = Vector3.ZERO
	var worst := 0.0
	var god := w.god_mode
	w.god_mode = true
	var t1 := Time.get_ticks_msec()
	while not w.isle.up.has("aurora") and Time.get_ticks_msec() - t1 < 60000:
		pl.global_position = Vector3(-2400, 900, 5400)
		pl.velocity = Vector3.ZERO
		var f0 := Time.get_ticks_usec()
		await get_tree().process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - f0) / 1000.0)
	_check("comes_in_background", w.isle.up.has("aurora"), "%d ms, longest frame %.0f ms" % [Time.get_ticks_msec() - t1, worst])
	w.teleport(Vector3(-1500, 5, 300), 0.0)
	w.god_mode = god
	await _secs(6.0)
	_check("no_left_overs", w.isle.up.is_empty() and absi(w.builder.colliders.size() - cols) < 60, "%d → %d" % [cols, w.builder.colliders.size()])
	_check("home_ok", pl.is_on_floor() and Isles.land(pl.global_position) == "", str(pl.global_position.round()))

# ------------------------------------------------------------------ the islands live like the city: cars, people, police, routes
func _isle_life() -> void:
	var g := w.gen
	Game.time_hours = 12.0
	w.sky.set_weather("clear", true)
	for id: String in ["aurora", "sapphire", "palma", "fuego"]:
		var s := Isles.by_id(id)
		var tc := Isles.town_rect(s).get_center()
		var nd := g.nodes[g.nearest_node(Vector3(tc.x, 4, tc.y))]
		w.teleport(nd + Vector3(9, 0.3, 9), 0.0)
		await _secs(18.0)
		var cars := w.traffic.cars.size()
		var off := 0
		for c in w.traffic.cars:
			if Isles.land((c["v"] as Vehicle).global_position) != id:
				off += 1
		var folk := 0
		for p in w.peds.peds:
			if (p as Ped).global_position.distance_to(w.player.global_position) < 200.0:
				folk += 1
		var parked := 0
		for v in get_tree().get_nodes_in_group("vehicles"):
			if (v as Vehicle).mode == Vehicle.Mode.PARKED and (v as Vehicle).global_position.distance_to(w.player.global_position) < 250.0:
				parked += 1
		_check("life_" + id, cars >= 3 and off == 0 and folk >= 3 and parked >= 1, "%d cars (%d elsewhere), %d people, %d parked" % [cars, off, folk, parked])
		# everything the phone looks for is on this island
		var far := []
		for t: String in ["gas", "atm", "food", "hospital", "police"]:
			var q: Dictionary = g.pois_near(w.map_pos(), t)[0]
			if not Isles.same_land(q["pos"], w.map_pos()):
				far.append(t)
		_check("near_" + id, far.is_empty(), str(far))
		var pt := g.route(w.map_pos(), g.pois_near(w.map_pos(), "gas")[0]["pos"])
		_check("route_" + id, pt.size() > 1 and g.route(w.map_pos(), Vector3(-1500, 4, 300)).is_empty(), "%d points" % pt.size())
	# the police of the island
	Game.set_wanted(2)
	var units := 0
	for i in 30:
		await _secs(1.0)
		Game.heal(100)
		units = maxi(units, get_tree().get_nodes_in_group("police_units").filter(func(v: Node) -> bool: return Isles.land((v as Node3D).global_position) == "fuego").size())
		if units > 0:
			break
	_check("police_comes", units > 0, "%d cars" % units)
	Game.set_wanted(0)
	# no road leads over the sea
	w.hud.waypoint = Vector3(-1500, 4, 300)
	Game.money = 5000
	w.hud._phone_taxi()
	await _frames(3)
	_check("taxi_stays", not w.hud.menu_open(), "")
	w.teleport(Vector3(-11720, 40, -9800), 0.0)
	await _secs(1.0)
	_check("no_road_on_wild", not w.spawner.road_here(w.map_pos()) and g.nearest_node(w.map_pos()) < 0, "")
	_check("warm", w.sky.tropic and w.sky.snow_cover == 0.0, "")
	w.teleport(Vector3(-1500, 4, 300), 0.0)
	await _secs(1.5)
	_check("home_again", not w.sky.tropic, "")

# ------------------------------------------------------------------ timetable, fares, the ways of the aeroplanes
func _air_plan() -> void:
	var l := Air.legs()
	var pairs := {}
	var types := {}
	var ac := {}
	for f: Dictionary in l:
		pairs[f["from"] + ">" + f["to"]] = int(pairs.get(f["from"] + ">" + f["to"], 0)) + 1
		types[f["type"]] = true
		ac[f["ac"]] = true
	_check("plan_all", ac.size() == Air.FLEET.size() and pairs.size() == 20 and types.size() == 8, "%d flights a day, %d aeroplanes, %s" % [l.size(), ac.size(), pairs])
	# no two aeroplanes at one gate, each gate large enough
	var wrong := []
	for f1: Dictionary in l:
		if int(Air.SIZE[Air.gates(f1["from"])[f1["g0"]][1]]) < int(Air.SIZE[Air.TYPES[f1["type"]]["gate"]]):
			wrong.append("small gate " + str(f1["no"]))
		for f2: Dictionary in l:
			if f1 != f2 and f1["from"] == f2["from"] and f1["g0"] == f2["g0"]:
				var a := fposmod((float(f2["dep"]) - float(f2["turn"])) - (float(f1["dep"]) - float(f1["turn"])), 24.0)
				if a < float(f1["turn"]) or a + float(f2["turn"]) > 24.0:
					wrong.append("%s %s" % [f1["no"], f2["no"]])
	_check("plan_gates", wrong.is_empty(), str(wrong))
	var line := []
	for f3: Dictionary in l.filter(func(q: Dictionary) -> bool: return q["from"] == ""):
		line.append("%s %s %s %s" % [Air.clock(f3["dep"]), f3["no"], f3["type"], Air.PORT_CODE[f3["to"]]])
	print("BOARD SMX: ", ", ".join(line))
	# the fare: classes, early purchase, season, demand
	var f4: Dictionary = Air.board("", Air.now() + 6.0, 1)[0]
	var pr := [Air.fare(f4, "eco"), Air.fare(f4, "biz"), Air.fare(f4, "first")]
	var early := Air.flight(int(f4["day"]) + 4, int(f4["ix"]))
	_check("fare_classes", pr[0] < pr[1] and pr[1] < pr[2] and Air.early_k(early) < Air.early_k(f4), "%s, in four days %d" % [str(pr), Air.fare(early, "eco")])
	var seas := []
	for m: String in ["summer", "winter"]:
		Season.set_mode(m)
		seas.append(Air.fare(Air.board("", Air.now() + 30.0, 1, false, "sapphire")[0], "eco"))
	Season.set_mode("auto")
	_check("fare_season", seas[0] != seas[1], str(seas))
	var tk := Air.taken(f4)
	var st := Air.seat_list(f4["type"])
	_check("seats", tk.size() > st.size() * 0.3 and tk.size() < st.size() and Air.taken(f4).size() == tk.size(), "%d of %d taken" % [tk.size(), st.size()])

func _air_paths() -> void:
	var pairs := {}
	var t0 := Time.get_ticks_msec()
	var worst := 1e9
	var slow := []
	for f: Dictionary in Air.legs():
		var key: String = f["from"] + ">" + f["to"]
		if pairs.has(key):
			continue
		var o := AirPath.whole(Air.airport(f["from"]), f["g0"], Air.airport(f["to"]), f["g1"], f["type"], w.gen)
		pairs[key] = o
		worst = minf(worst, o.low)
		for i in range(0, o.p.size()):
			var q3 := o.p[i]
			if q3.y - maxf(w.gen.height_at(q3.x, q3.z), 0.0) < 22.0 and o.ph[i] in [AirPath.CLIMB, AirPath.CRUISE, AirPath.DESCENT] and absf(q3.y - 4.0) > 25.0:
				print("LOW %s at %s ground %.0f" % [key, q3.round(), w.gen.height_at(q3.x, q3.z)])
		var end := o.at(o.total)
		var want := AirPath.parked(Air.airport(f["to"]), f["g1"], f["type"])
		var off := (end["xf"] as Transform3D).origin.distance_to(want.origin)
		var turn := absf(angle_difference((end["xf"] as Transform3D).basis.get_euler().y, want.basis.get_euler().y))
		# nothing jumps on the way
		var jump := 0.0
		var spin := 0.0
		var last: Dictionary = o.at(0.0)
		for i in range(1, int(o.total * 10.0)):
			var q := o.at(i * 0.1)
			jump = maxf(jump, absf((q["xf"] as Transform3D).origin.distance_to((last["xf"] as Transform3D).origin) - (float(q["v"]) + float(last["v"])) * 0.05))
			spin = maxf(spin, (q["xf"] as Transform3D).basis.get_rotation_quaternion().angle_to((last["xf"] as Transform3D).basis.get_rotation_quaternion()))
			last = q
		print("PATH %-18s %5.1f s (plan %5.1f) %6.1f km top %4.0f low %4.0f off %.2f turn %.3f jump %.2f spin %.3f" % [key, o.total, float(f["dur"]) * 120.0, o.s[-1] / 1000.0, o.top, o.low, off, turn, jump, spin])
		if off > 0.3 or turn > 0.02 or jump > 0.6 or spin > 0.06 or absf(o.total - float(f["dur"]) * 120.0) > 70.0:
			slow.append(key)
	print("PATHS %d ms" % (Time.get_ticks_msec() - t0))
	_check("paths", slow.is_empty() and pairs.size() == 20, str(slow))
	_check("paths_clear", worst > 25.0, "least height over the ground %.0f m" % worst)

# ------------------------------------------------------------------ pictures of the aeroplanes (SHOTS=out|in, ONLY=types)
func _air_shots() -> void:
	var what := OS.get_environment("SHOTS")
	var only := OS.get_environment("ONLY").split(",", false)
	Game.time_hours = float(OS.get_environment("HOUR")) if OS.get_environment("HOUR") != "" else 11.0
	w.player.visible = false
	w.hud.visible = false
	var cam := Camera3D.new()
	cam.set_meta("world", true)
	w.add_child(cam)
	cam.current = true
	cam.near = 0.05
	cam.set_meta("close", true)
	var a := Air.airport("")
	var fr: Transform3D = a["frame"]
	var als := Air.LINES.keys()
	for i in Air.TYPE_ORDER.size():
		var t: String = Air.TYPE_ORDER[i]
		if not only.is_empty() and not only.has(t):
			continue
		var t0 := Time.get_ticks_msec()
		var pl := Airliner.create(t, als[i % als.size()])
		w.add_child(pl)
		pl.global_transform = fr * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-200, 0.05, 400))
		pl.spin = 1.0
		var t1 := Time.get_ticks_msec()
		var l := float(pl.spec["l"])
		if what == "in":
			var f := Air.legs()[0].duplicate() as Dictionary
			f["type"] = t
			f["key"] = "1:%d" % i
			f["day"] = 1
			f["t0"] = Air.now() + 1.0
			var c := pl.cabin_on(f)
			print("CABIN %s: %d ms outside, %d ms cabin, %d seats, %d people" % [t, t1 - t0, Time.get_ticks_msec() - t1, c.plan["seats"].size(), c.pax.size()])
			c.open_bins.visible = i % 2 == 0
			c.shut_bins.visible = i % 2 == 1
			var y: float = pl.spec["sill"]
			var shots := [[Vector3(0, y + 1.6, -pl.ln + float(pl.spec["d1"])), 0.0, "door"]]
			for sec: Array in c.plan["secs"]:
				var y2: float = y if int(sec[3]) == 0 else Cabin.up_y(pl.spec)
				var ax := 0.0
				for z: Dictionary in c.zones:
					var r: Rect2 = z["r"]
					if r.size.x < 0.36 and absf(float(z["y0"]) - y2) < 0.01 and r.get_center().y > float(sec[1]) and r.get_center().y < float(sec[2]):
						ax = r.get_center().x
				shots.append([Vector3(ax, y2 + 1.62, float(sec[1]) - 0.2), PI, "%s%d" % [sec[0], sec[3]]])
			var win: Dictionary = c.plan["seats"].values()[c.plan["seats"].size() / 2]
			shots.append([Vector3(-1.0, y + 1.15, win["z"]), PI * 0.5, "window"])
			for s: Array in shots:
				c.draw_near(s[0] - Vector3(0, 1.6, 0) + Vector3(0, 0, 1.5))
				cam.global_transform = pl.global_transform * Transform3D(Basis(Vector3.UP, s[1]) * Basis(Vector3.RIGHT, -0.08), s[0])
				cam.fov = 78.0
				await _shot("%s_%s" % [t, s[2]])
		else:
			for s2: Array in [["nose", Vector3(-l * 0.24, 4.5, -l * 0.62), Vector3(0, 5.5, -l * 0.3)], ["side", Vector3(-l * 0.95, 6, -l * 0.1), Vector3(0, 5, l * 0.03)], ["front", Vector3(-l * 0.5, 7, -l * 0.95), Vector3(0, 5, 0)], ["back", Vector3(l * 0.55, 14, l * 0.95), Vector3(0, 6, 0)]]:
				cam.fov = 55.0
				cam.global_position = pl.global_transform * (s2[1] as Vector3)
				cam.look_at(pl.global_transform * (s2[2] as Vector3))
				await _shot("%s_%s" % [t, s2[0]])
			var tri := 0
			for mi in pl.find_children("*", "MeshInstance3D", true, false):
				tri += (mi as MeshInstance3D).mesh.get_faces().size() / 3
			print("PLANE %s: %d ms, %d triangles" % [t, t1 - t0, tri])
		pl.queue_free()
		await _frames(3)

# ------------------------------------------------------------------ an airport from the street to the gate
## a flight that leaves from an airport in the given number of hours or more
func _next(id: String, h: float, to := "*", ty := "") -> Dictionary:
	for f: Dictionary in Air.board(id, Air.now() + h, 60, false, to):
		if ty == "" or String(f["type"]) == ty:
			return f
	return {}

func _walk_to(o: AirPort, to: Vector3, secs := 12.0) -> float:
	var d := 99.0
	for i in int(secs * 20.0):
		var q := o.here()
		var v := to - q
		v.y = 0.0
		d = v.length()
		if d < 0.45:
			break
		w.player.yaw = atan2(-(o.fr.basis * v).x, -(o.fr.basis * v).z)
		Input.action_press("move_forward")
		await _frames(3)
	Input.action_release("move_forward")
	await _frames(4)
	return d

func _air_port() -> void:
	Game.money = 500000
	Game.time_hours = 9.0
	for id: String in Air.PORTS:
		var o := w.air.port(id)
		w.teleport(o.fr * Vector3(0, 0.2, -20.0), 0.0)
		await _secs(0.6)
		var t0 := Time.get_ticks_msec()
		for i in 200:
			if o.built():
				break
			await _frames(2)
		await _secs(0.5)
		_check("hall_%s" % id, o.built(), "%d ms" % (Time.get_ticks_msec() - t0))
		# the floors carry: the hall below and the one above
		for q: Vector3 in [Vector3(0, 1.0, 16), Vector3(o.m * 30.0, 1.0, 20), Vector3(0, 5.6, 84), Vector3(-o.hw * 0.6, 5.6, 84), Vector3(o.hw * 0.6, 5.6, 84)]:
			var hit := w.ground_at(o.fr * q)
			_check("floor_%s_%d_%d" % [id, int(q.x), int(q.z)], not is_nan(hit) and absf(hit - (o.fr * Vector3(q.x, AirPort.F0 if q.y < 3.0 else AirPort.F1, q.z)).y) < 0.35, "%.2f" % (hit - o.fr.origin.y))
		_check("people_%s" % id, o.staff_count() > 0 , str(o.staff_count()))
	# on foot from the forecourt through the doors
	var h := w.air.port("")
	w.teleport(h.fr * Vector3(0, 0.2, -10.0), 0.0)
	await _secs(1.0)
	var d := await _walk_to(h, Vector3(0, 0, 12.0))
	_check("walk_in", d < 1.0 and h.indoors(), "%.1f at %s" % [d, h.here()])

# ------------------------------------------------------------------ the whole way of a passenger
func _prompt_cb(part: String) -> Callable:
	for i in 14:
		await _frames(3)
		var c: Dictionary = w.interactions.current
		if String(c.get("text", "")).contains(part) and c.has("cb"):
			return c["cb"]
	return Callable()

func _air_fly() -> void:
	Game.money = 500000
	Game.wanted = 0
	Game.time_hours = 9.0
	var o := w.air.port("")
	w.teleport(o.fr * Vector3(0, 0.2, 12.0), 0.0)
	await _secs(1.5)
	Game.weapons["pistol"] = 40
	var f := _next("", 1.2, "palma")
	var err := Air.buy(f, "biz")
	_check("buy", err == "" and Air.tickets().size() == 1, "%s %s" % [err, f.get("no", "")])
	var t: Dictionary = Air.tickets()[-1]
	var p := AirPanel.open(w, "", "check", {"t": t, "queue": false})
	await _frames(4)
	p.check_in()
	await _frames(4)
	_check("checked", String(t["state"]) == "checked" and not Game.weapons.has("pistol"), str(t["state"]))
	p.close()
	await _frames(4)
	# security, then the gate upstairs
	w.teleport(o.fr * Vector3(0, 0.2, 40.0), 0.0)
	await _secs(0.5)
	o.pass_gate()
	_check("security", o.security)
	var gx := float(Air.gates("")[int(t["g0"])][0])
	w.teleport(o.fr * Vector3(gx - 15.0, AirPort.F1 + 0.1, 88.0), PI)
	await _secs(1.0)
	_check("upstairs", absf(o.here().y - AirPort.F1) < 0.4, str(o.here()))
	var dep := float(t["t0"]) + Air.late_of(t)
	if Air.now() < dep - Air.BOARD + 0.25:
		Game.skip_hours(dep - Air.BOARD + 0.25 - Air.now())
	w.air.refresh()
	await _secs(1.0)
	o.gate(int(t["g0"]))
	_check("gate_open", o.gate_open == int(t["g0"]), str(o.gate_open))
	await _secs(8.0)
	var key := "|" + String(t["key"])
	_check("plane_waits", w.air.planes.has(key), str(w.air.planes.keys()))
	# along the bridge on foot
	var dr := AirWorld.door_at(gx, t["type"])
	var d := await _walk_to(o, Vector3(gx - 15.0, 0, 95.5))
	_check("rotunda", d < 1.0, "%.1f %s" % [d, o.here()])
	d = await _walk_to(o, dr + Vector3(-1.6, 0, 0), 20.0)
	d = await _walk_to(o, dr + Vector3(0.6, 0, 0), 4.0)
	_check("on_board", w.air.flight != null, "%.1f here %s door %s" % [d, o.here(), dr])
	var fl := w.air.flight
	if fl == null:
		return
	await _secs(1.0)
	_check("in_cabin", w.player.ride == fl and fl.cabin.floor_at(fl.local, fl.local.y) > 0.0, str(fl.local))
	# to the seat on foot: the aisle leads there
	var goal := fl.cabin.aisle_of(t["seat"])
	for i in 1500:
		var v := goal - fl.local
		if v.length() < 0.6:
			break
		if absf(v.z) > 1.0 and absf(fl.local.x - goal.x) > 0.1 and absf(fl.local.z - fl.cabin.door_pos().z) < 0.7:
			v = Vector3(v.x, 0, 0)
		fl.local = fl.cabin.walk(fl.local, v.normalized() * 0.1)
		await _frames(1)
	_check("aisle", fl.own_near(), "%s goal %s" % [fl.local, goal])
	await _secs(0.5)
	fl.sit()
	_check("menu_text", String(fl.prompt()["text"]) == "Меню пассажира")
	await fl.hurry()
	_check("left", fl.x >= 0.0 and String(t["state"]) == "flying", "%.1f" % fl.x)
	# the whole flight, faster than life: nothing jumps, nobody is lost
	var last := fl.node.global_position
	var jump := 0.0
	var phases := {}
	var top := 0.0
	var t0 := Time.get_ticks_msec()
	while not fl.arrived and Time.get_ticks_msec() - t0 < 200000:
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
		if w.hud.menu_open():
			w.hud.close_menu()
	_check("arrived", is_instance_valid(fl) and fl.arrived, "phases %s, top %.0f m, fastest %.0f m/s" % [phases.keys(), top, jump])
	_check("smooth", jump < 330.0 and top > 400.0 and phases.size() >= 8, "%.0f" % jump)
	_check("done", String(t["state"]) == "done" and Air.bags_at("palma").size() == 1 and int(Air.st()["miles"]) > 0, str(Air.st()["miles"]))
	await _secs(8.0)
	_check("bridge_there", fl.node.door > 0.9, "%.2f" % fl.node.door)
	fl.leave()
	await _secs(1.5)
	var to := w.air.port("palma")
	_check("out", w.player.ride == null and w.air.flight == null and to.here().y > 3.0 and to.here().z > 95.0, str(to.here()))
	var gx1 := float(Air.gates("palma")[int(t["g1"])][0])
	d = await _walk_to(to, Vector3(gx1 - 15.0, 0, 97.0), 14.0)
	d = await _walk_to(to, Vector3(gx1 - 15.0, 0, 86.0), 8.0)
	_check("into_hall", d < 1.0 and absf(to.here().y - AirPort.F1) < 0.4, "%.1f %s" % [d, to.here()])
	to.belt()
	_check("guns_back", Game.weapons.has("pistol") and Air.bags_at("palma").is_empty())
	_check("plane_stays", w.air.planes.keys().any(func(k: String) -> bool: return k.begins_with("palma|")), str(w.air.planes.keys()))
	# a second flight: skipped at once; a third one ended by a jump into the city
	for mode in 2:
		var f2 := _next("palma", 0.6)
		_check("buy_%d" % mode, Air.buy(f2, "eco") == "")
		var t2: Dictionary = Air.tickets()[-1]
		t2["state"] = "checked"
		w.air.start(t2)
		await _secs(0.5)
		var fl2 := w.air.flight
		fl2.sit()
		await fl2.hurry()
		if mode == 0:
			await fl2.skip_to(true)
			_check("skipped", fl2.arrived and String(t2["state"]) == "done", str(t2["state"]))
			await _secs(6.5)
			fl2.leave()
			await _secs(1.0)
			_check("skip_out", w.air.port(t2["to"]).here().y > 3.0 and w.player.ride == null, str(w.air.port(t2["to"]).here()))
			w.teleport(to.fr * Vector3(0, 0.2, 12.0), 0.0)
			await _secs(1.0)
		else:
			await _secs(3.0)
			_check("save_place", w.air.flight.save_place().distance_to(w.air.port(t2["to"]).fr.origin) < 260.0)
			w.teleport(Vector3(0, 5, 0), 0.0)
			await _secs(1.0)
			_check("abort", w.air.flight == null and w.player.ride == null and String(t2["state"]) == "done" and w.player.global_position.length() < 60.0, "%s %s" % [t2["state"], w.player.global_position])

# ------------------------------------------------------------------ the screens
func _air_ui() -> void:
	Game.money = 900000
	Game.time_hours = 7.0
	w.teleport(w.air.port("").fr * Vector3(0, 0.2, 12.0), 0.0)
	await _secs(1.0)
	var p := AirPanel.open(w, "", "buy", {})
	await _frames(4)
	_check("panel", w.hud.menu_open() and get_tree().paused)
	for id: String in ["aurora", "sapphire", "palma", "fuego"]:
		p.to = id
		p.show_page("buy", {})
		await _frames(2)
		p.pick(_next("", 1.0, id))
		await _frames(3)
		_check("plan_" + id, p.seat != "" and p._plan.at.size() == Air.seat_list(p.f["type"]).size(), "%s %d" % [p.seat, p._plan.at.size()])
	var m := Game.funds()
	p.purchase()
	await _frames(3)
	_check("purchase", Game.funds() < m and Air.tickets().size() == 1 and p.page in ["check", "mine"], p.page)
	var t: Dictionary = Air.tickets()[0]
	p.show_page("mine", {})
	await _frames(3)
	m = Game.funds()
	Air.refund(t)
	_check("refund", Game.funds() > m and String(t["state"]) == "refunded")
	p.show_page("mine", {})
	await _frames(2)
	p.close()
	await _frames(3)
	_check("closed", not w.hud.menu_open() and not get_tree().paused)
	w.hud.open_phone("air")
	await _frames(5)
	var found := false
	for c in w.hud.overlay.get_children():
		found = found or c is AirPanel
	_check("phone", found and w.hud.menu_open())
	w.hud.close_all()
	await _frames(3)

# ------------------------------------------------------------------ pictures
func _shot_port(id: String) -> void:
	var o := w.air.port(id)
	var views := {"front": [Vector3(o.hw * 0.5, 9, -58), Vector3(0, 7, 10)], "hall": [Vector3(-16, 3.4, 4), Vector3(16, 1.5, 28)], "desks": [Vector3(0, 2.4, 8), Vector3(-o.m * 34.0, 2.0, 30)], "sec": [Vector3(6, 2.6, 30), Vector3(0, 1.6, 50)],
		"arr": [Vector3(o.m * 46.0, 2.6, 58), Vector3(o.m * 70.0, 1.0, 76)], "up": [Vector3(-10, 7.3, 62), Vector3(30, 5.6, 90)], "gate": [Vector3(float(Air.gates(id)[1][0]) - 26.0, 7.0, 76), Vector3(float(Air.gates(id)[1][0]) - 8.0, 5.8, 100)],
		"apron": [Vector3(float(Air.gates(id)[1][0]) - 46.0, 9, 150), Vector3(float(Air.gates(id)[1][0]), 6, 118)], "bridge": [Vector3(float(Air.gates(id)[1][0]) - 24.0, 5, 122), Vector3(float(Air.gates(id)[1][0]) - 5.0, 5.5, 108)]}
	for k: String in views:
		_cam(o.fr * (views[k][0] as Vector3), o.fr * (views[k][1] as Vector3), 65.0)
		await _secs(0.8)
		await _shot("port_%s_%s" % [id if id != "" else "main", k])

func _air_halls() -> void:
	Game.time_hours = float(OS.get_environment("HOUR")) if OS.get_environment("HOUR") != "" else 11.0
	Game.paused_time = false
	w.sky.set_weather("clear", true)
	w.hud.visible = false
	var only := OS.get_environment("ONLY").split(",", false)
	for id: String in Air.PORTS:
		if not only.is_empty() and not (id if id != "" else "main") in only:
			continue
		w.teleport(w.air.port(id).fr * Vector3(8, 0.2, 18.0), 0.0)
		await _secs(9.0)
		await _shot_port(id)

func _air_trip() -> void:
	Game.money = 900000
	Game.time_hours = 10.0
	w.sky.set_weather("clear", true)
	var o := w.air.port("")
	w.teleport(o.fr * Vector3(0, 0.2, 12.0), 0.0)
	await _secs(2.0)
	var p := AirPanel.open(w, "", "buy", {})
	await _frames(6)
	await _shot("ui_buy")
	p.pick(_next("", 1.0, OS.get_environment("TO") if OS.get_environment("TO") != "" else "sapphire"))
	await _frames(6)
	await _shot("ui_seat")
	p.cls = OS.get_environment("CLS") if OS.get_environment("CLS") != "" else "eco"
	p.seat = Air.best_seat(p.f, p.cls)
	p.purchase()
	await _frames(6)
	await _shot("ui_mine")
	var t: Dictionary = Air.tickets()[-1]
	p.show_page("check", {"t": t, "queue": true})
	await _frames(6)
	await _shot("ui_check")
	p.close()
	t["state"] = "checked"
	w.air.start(t)
	var fl := w.air.flight
	await _secs(1.5)
	await _shot("cab_door")
	fl.local = fl.cabin.aisle_of(t["seat"]) + Vector3(0, 0, -1.5)
	w.player.yaw = PI
	await _secs(1.0)
	await _shot("cab_aisle")
	fl.sit()
	await _secs(1.0)
	await _shot("cab_seat")
	await fl.hurry()
	fl.show_screen(true)
	var way := fl.way
	var win := 1.35 if fl.cabin.plan["seats"][t["seat"]]["x"] < 0.0 else -1.35
	for k: Array in [["taxi", way.begin(AirPath.TAXI) + 8.0, 0, 1.3], ["roll", way.begin(AirPath.ROLL) + 14.0, 2, 2.2], ["climb", way.begin(AirPath.CLIMB) + 16.0, 0, 1.35], ["climb_out", way.begin(AirPath.CLIMB) + 26.0, 2, 2.4], ["cruise", way.begin(AirPath.CRUISE) + 6.0, 1, 0.3], ["cruise_win", way.begin(AirPath.CRUISE) + 20.0, 0, 1.4],
			["descent", way.begin(AirPath.DESCENT) + 30.0, 2, 2.6], ["final", way.begin(AirPath.BRAKE) - 12.0, 0, 1.35], ["brake", way.begin(AirPath.BRAKE) + 3.0, 2, 2.0], ["taxi_in", way.begin(AirPath.TAXI_IN) + 10.0, 2, 2.6]]:
		fl.x = k[1]
		fl.cam = k[2]
		w.player.yaw = k[3]
		if int(k[2]) == 0:
			k[3] = win
		w.player.pitch = -0.1
		w.player.yaw = k[3]
		await _secs(2.5)
		w.hud.close_menu()
		await _shot("fly_" + String(k[0]))
	fl.x = way.total - 0.1
	await _secs(8.0)
	fl.cam = 0
	fl.leave()
	await _secs(2.0)
	await _shot("arrived")
