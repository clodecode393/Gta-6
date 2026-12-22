extends "res://scripts/core/empire_test.gd"
## Tests of the archipelago, the airports and the flights: --autotest=isle_map | isle_go | … | isle_all;
## isle_shots takes pictures

const ISLE := ["isle_map", "isle_go", "isle_life"]

func _groups() -> Array:
	return ISLE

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
	_check("isles_nine", Isles.LIST.size() == 9 and g.airports.size() == 5, "%d, airports %d" % [Isles.LIST.size(), g.airports.size()])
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
		if (s["town"] as Array).is_empty():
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
