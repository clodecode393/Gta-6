extends Node
## Walks round the whole map with rays and boxes: every lane of every road, every door, ATM, pavement, berth, hidden
## shell and parking place. A road must have a floor and nothing standing in it, a door must be free and lead outside.
## Run: SanMirado.console.exe --headless -- --autotest=geom   (GEOM=roads,doors,walks,spots)

const STEP := 440.0      # the map is looked at in squares, as far as the smallest streaming radius allows

var main: Node
var w: GameWorld
var g: WorldGen
var fails := 0
var passes := 0
var jobs := {}           # square -> [Callable]
var trouble := {}        # kind -> [text]
var counted := {}
var car_box := BoxShape3D.new()
var body := CapsuleShape3D.new()

func _ready() -> void:
	main = get_parent()
	await get_tree().process_frame
	Game.reset_new_game({"body": "m", "skin": "d9a37a", "hair": "short", "hair_color": "1a120c"}, {"shirt_color": "2a4fa0", "pants_color": "262a40", "shoes_color": "eeeeee", "sleeves": 1, "legs": 1})
	Game.is_new_game = false
	main.start_game()
	while main.world == null or not main.world.ready_done:
		await get_tree().process_frame
	w = main.world
	g = w.gen
	w.peds.process_mode = Node.PROCESS_MODE_DISABLED
	w.traffic.process_mode = Node.PROCESS_MODE_DISABLED
	car_box.size = Vector3(2.0, 1.2, 3.0)
	body.radius = 0.32
	body.height = 1.6
	if OS.get_environment("SHOTS_AT") != "":
		await _shots()
		return
	if OS.get_environment("PROBE") != "":
		await _probe()
		return
	if OS.get_environment("FLOW") != "":
		await _flow(float(OS.get_environment("FLOW")))
		return
	var only := OS.get_environment("GEOM")
	for part in ["roads", "doors", "walks", "spots"]:
		if only == "" or part in only.split(","):
			call("_plan_" + part)
	var keys := jobs.keys()
	keys.sort()
	for k: Vector2i in keys:
		var c := Vector3((k.x + 0.5) * STEP, 0, (k.y + 0.5) * STEP)
		c.y = maxf(g.height_at(c.x, c.z), 0.0) + 1.0
		w.teleport(c, 0.0)
		w.player.velocity = Vector3.ZERO
		for i in 3:
			await get_tree().physics_frame
		for job: Callable in jobs[k]:
			job.call()
	print("GEOM squares ", keys.size(), " counted ", counted)
	for kind in counted:
		var t: Array = trouble.get(kind, [])
		for line in t.slice(0, 40):
			print("GEOM %s: %s" % [kind, line])
		var ok := t.is_empty()
		passes += 1 if ok else 0
		fails += 0 if ok else 1
		print("[%s] geom_%s  %d of %d wrong" % ["PASS" if ok else "FAIL", kind, t.size(), counted[kind]])
	print("==== %d passed, %d failed ====" % [passes, fails])
	get_tree().quit()

## pictures: SHOTS_AT="x,height above the ground,z,look x,look z;…" into AUTOTEST_SHOTS
func _shots() -> void:
	Game.time_hours = 13.0
	w.sky.set_weather("clear", true)
	w.hud.visible = false
	var cam := Camera3D.new()
	cam.far = 3000.0
	w.add_child(cam)
	var n := 0
	var list := OS.get_environment("SHOTS_AT")
	if list == "pois":
		var v := []
		var seen := {}
		for q in g.pois:
			var kind := String(q["type"]) + String(q.get("biz", "")) + String(q.get("kind", ""))
			if seen.has(kind) or not q.has("face"):
				continue
			if OS.get_environment("KINDS") != "" and not kind in OS.get_environment("KINDS").split(","):
				continue
			seen[kind] = true
			var at: Vector3 = q["pos"]
			var f: Vector2 = q["face"]
			v.append("%.0f,%.1f,%.0f,%.0f,%.0f" % [at.x + f.x * 20.0 + f.y * 9.0, at.y - g.height_at(at.x + f.x * 20.0 + f.y * 9.0, at.z + f.y * 20.0 - f.x * 9.0) + 4.0, at.z + f.y * 20.0 - f.x * 9.0, at.x, at.z])
			print("POI %d %s %s" % [v.size(), kind, q.get("name", q["id"])])
		list = ";".join(v)
	if list.begins_with("auto"):
		list = _street_views(int(list.trim_prefix("auto")))
		print("VIEWS " + list)
	for t in list.split(";"):
		var v := t.split(",")
		var at := Vector3(float(v[0]), 0, float(v[2]))
		at.y = g.height_at(at.x, at.z) + float(v[1])
		w.teleport(at, 0.0)
		cam.global_position = at
		cam.look_at(Vector3(float(v[3]), g.height_at(float(v[3]), float(v[4])) + 1.0, float(v[4])))
		cam.make_current()
		for i in 25:
			await get_tree().process_frame
			cam.make_current()
		n += 1
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("AUTOTEST_SHOTS") + "geom_%d.jpg" % n)
	get_tree().quit()

## SHOTS_AT=auto3: three streets of every district, seen from the middle of the road
func _street_views(per: int) -> String:
	var by := {}
	for e in g.edges.size():
		var ed: Dictionary = g.edges[e]
		if ed["tunnel"] or float(ed["len"]) < 60.0 or not g.live_edge(e):
			continue
		var a: Vector3 = g.nodes[ed["a"]]
		var b: Vector3 = g.nodes[ed["b"]]
		var m := a.lerp(b, 0.5)
		var d := WorldGen.district_at(m.x, m.z)
		if not by.has(d):
			by[d] = []
		(by[d] as Array).append([a, b])
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = maxi(1, int(OS.get_environment("SEED")))
	for d in by:
		for k in per:
			var q: Array = by[d][rng.randi() % (by[d] as Array).size()]
			var at := (q[0] as Vector3).lerp(q[1], 0.12)
			var to := (q[0] as Vector3).lerp(q[1], 0.6)
			out.append("%.0f,%.1f,%.0f,%.0f,%.0f" % [at.x, at.y - g.height_at(at.x, at.z) + 5.0, at.z, to.x, to.z])
	return ";".join(out)

## does the traffic flow and do people get on everywhere? FLOW=60: so many seconds in each of about 30 places
func _on_road(p: Vector3) -> bool:
	for ed: Dictionary in g.edges:
		var a: Vector3 = g.nodes[ed["a"]]
		var b: Vector3 = g.nodes[ed["b"]]
		var c := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		if c.distance_to(Vector2(p.x, p.z)) < float(ed["width"]) * 0.5 + 1.5:
			return true
	return false

func _flow(secs: float) -> void:
	w.peds.process_mode = Node.PROCESS_MODE_INHERIT
	w.traffic.process_mode = Node.PROCESS_MODE_INHERIT
	w.god_mode = true
	var spots := []
	for n in g.nodes.size():
		var q: Vector3 = g.nodes[n]
		if spots.all(func(o: Vector3) -> bool: return Vector2(o.x - q.x, o.z - q.z).length() > 850.0):
			spots.append(q)
	if OS.get_environment("FLOWPOI") != "":      # e.g. metro/0/3: the first third of the stations
		var f := OS.get_environment("FLOWPOI").split("/")
		if f[0] != "grid":
			spots = g.pois.filter(func(q: Dictionary) -> bool: return String(q["type"]) == f[0]).map(func(q: Dictionary) -> Vector3: return q["pos"])
		spots = range(spots.size()).filter(func(i: int) -> bool: return i % int(f[2]) == int(f[1])).map(func(i: int) -> Vector3: return spots[i])
	var stuck := 0
	var seen := 0
	var places := 0
	for q: Vector3 in spots:
		Game.time_hours = 8.5 if spots.find(q) % 2 == 0 else 17.5
		Game.wanted = 0
		if OS.get_environment("FLOWAT") != "" and Vector2(q.x, q.z).distance_to(Vector2(float(OS.get_environment("FLOWAT").get_slice(",", 0)), float(OS.get_environment("FLOWAT").get_slice(",", 1)))) > 500.0:
			continue
		# beside the road: a player on it stops the traffic
		var at := q + Vector3(9, 1, 9)
		for r in [9.0, 13.0, 18.0, 25.0, 35.0]:
			var free := false
			for k in 16:
				at = q + Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * r
				if not _on_road(at):
					free = true
					break
			if free:
				break
		at.y = g.height_at(at.x, at.z) + 1.0
		places += 1
		w.teleport(at, 0.0)
		w.player.velocity = Vector3.ZERO
		var still := {}
		var t := 0.0
		while t < secs:
			for i in 30:
				await get_tree().physics_frame
			t += 0.5
			for c in w.traffic.cars:
				var v: Vehicle = c["v"]
				if is_instance_valid(v):
					still[v] = float(still.get(v, 0.0)) + 0.5 if float(c["spd"]) < 0.3 else 0.0
					if float(still[v]) == 40.0:
						stuck += 1
						print("FLOW car %s stands 40 s at %s, red %s, turn %s, bus %s" % [v.model_id, _s(v.global_position), c.get("red", false), c["turn"], c.has("bus")])
			for p in w.peds.peds:
				if not p.state in [Ped.S.CROSS, Ped.S.GOTO, Ped.S.WALK, Ped.S.VANISH, Ped.S.WAIT_CROSS, Ped.S.FLEE]:
					still.erase(p)
					continue
				var was: Array = still.get(p, [p.global_position, 0.0])
				if p.global_position.distance_to(was[0]) > 0.5:
					was = [p.global_position, 0.0]
				was[1] = float(was[1]) + 0.5
				still[p] = was
				if float(was[1]) == 45.0:
					stuck += 1
					var eye: Vector3 = p.global_position + Vector3(0, 0.95 - p.y_off, 0)
					var walls := []
					for k in 8:
						var h := _ray(eye, eye + Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * 0.5, Layers.WORLD | Layers.PROP)
						if not h.is_empty():
							walls.append("%d° %.2f m %s/%d" % [k * 45, (h["position"] as Vector3).distance_to(eye), (h["collider"] as Node).name, int(h["shape"])])
					print("     at %s to %s, walls %s, rect %s, cell %s" % [p.global_position, p.target, walls, p.rect, p.cell.get("key")])
					for e in g.metro:
						var rel: Vector3 = p.global_position - (e["center"] as Vector3)
						if rel.length() < 12.0:
							var dd := Vector3(e["dir"].x, 0, e["dir"].y)
							var nn := Vector3(-e["dir"].y, 0, e["dir"].x) * float(e["side"])
							var tg: Vector3 = p.target - (e["center"] as Vector3)
							print("     metro %s: along %.1f across %.1f, target along %.1f across %.1f, detour %s, route %d" % [e["name"], rel.dot(dd), rel.dot(nn), tg.dot(dd), tg.dot(nn), _s(p._detour), p.route.size()])
					print("FLOW person state %d '%s' stands 45 s at %s, target %s, player %.1f m, light %s, held %.1f, detour %s, metas %s" % [p.state, p.mission_tag, _s(p.global_position), _s(p.target),
							p.global_position.distance_to(w.player.global_position), p._light, p._held, _s(p._detour), p.get_meta_list()])
		seen += w.traffic.cars.size() + w.peds.peds.size()
	print("FLOW %d places, %d cars and people at the end, %d stuck" % [places, seen, stuck])
	print("==== %d passed, %d failed ====" % [1 if stuck == 0 else 0, 0 if stuck == 0 else 1])
	get_tree().quit()

## what is there: PROBE="x,z;x,z"
func _probe() -> void:
	for t in OS.get_environment("PROBE").split(";"):
		var xz := t.split(",")
		var at := Vector3(float(xz[0]), 0, float(xz[1]))
		w.teleport(at + Vector3(0, g.height_at(at.x, at.z) + 1.0, 0), 0.0)
		for i in 3:
			await get_tree().physics_frame
		print("PROBE %s: terrain %.2f, district %s" % [t, g.height_at(at.x, at.z), WorldGen.DISTRICT_NAMES[g.district_at(at.x, at.z)]])
		var y := 320.0
		for i in 6:
			var hit := _ray(Vector3(at.x, y, at.z), Vector3(at.x, -60, at.z), Layers.WORLD | Layers.PROP)
			if hit.is_empty():
				break
			y = (hit["position"] as Vector3).y - 0.05
			print("    down: y %.2f normal %s %s shape %d" % [(hit["position"] as Vector3).y, str((hit["normal"] as Vector3).snappedf(0.01)), hit["collider"], int(hit["shape"])])
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.5
		q.shape = ball
		q.transform.origin = at + Vector3(0, g.height_at(at.x, at.z) + 1.3, 0)
		q.collision_mask = Layers.WORLD | Layers.PROP
		for h in w.get_world_3d().direct_space_state.intersect_shape(q, 5):
			var rid: RID = h["rid"]
			var sh := PhysicsServer3D.body_get_shape(rid, int(h["shape"]))
			print("    around: %s shape %d type %d %s at %s" % [h["collider"], int(h["shape"]), PhysicsServer3D.shape_get_type(sh), str(PhysicsServer3D.shape_get_data(sh)).left(80),
				str((PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D) * PhysicsServer3D.body_get_shape_transform(rid, int(h["shape"]))).left(200)])
		for b in g.buildings:
			if (b["rect"] as Rect2).grow(0.4).has_point(Vector2(at.x, at.z)):
				print("    building style %d rect %s y0 %.1f h %.1f poi %s" % [int(b["style"]), str(b["rect"]), float(b["y0"]), float(b["h"]), b["poi"]])
		var c: Dictionary = g.cells.get(Vector2i(floori(at.x / WorldGen.GRID), floori(at.z / WorldGen.GRID)), {})
		print("    block kind %s sloped %s y %s" % [c.get("kind"), c.get("sloped"), c.get("y")])
	get_tree().quit()

func _at(p: Vector3, f: Callable) -> void:
	var k := Vector2i(floori(p.x / STEP), floori(p.z / STEP))
	if not jobs.has(k):
		jobs[k] = []
	(jobs[k] as Array).append(f)

func _bad(kind: String, text: String) -> void:
	if not trouble.has(kind):
		trouble[kind] = []
	(trouble[kind] as Array).append(text)

func _count(kind: String) -> void:
	counted[kind] = int(counted.get(kind, 0)) + 1

func _ray(from: Vector3, to: Vector3, mask := Layers.WORLD) -> Dictionary:
	return w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))

## what the shape touches there ("" = free)
func _touch(shape: Shape3D, xf: Transform3D, mask: int) -> String:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = xf
	q.collision_mask = mask
	for h in w.get_world_3d().direct_space_state.intersect_shape(q, 4):
		var o := h["collider"] as Object
		if w.streamer.is_prop_body(int(h["collider_id"])):
			for k in w.streamer.loaded:
				var e: Variant = (w.streamer.loaded[k]["shapes"] as Dictionary).get(int(h["shape"]))
				if e != null and ((e as Array)[3] as Transform3D).origin.distance_to(xf.origin) < 9.0:
					return "prop " + String((e as Array)[0])
			return "prop"
		return (o as Node).name if o is Node else str(o)
	return ""

func _s(p: Vector3) -> String:
	return "(%.0f, %.1f, %.0f)" % [p.x, p.y, p.z]

# ------------------------------------------------------------------
func _plan_roads() -> void:
	for e in g.edges.size():
		if not g.live_edge(e):
			continue
		var ed: Dictionary = g.edges[e]
		for from: int in [ed["a"], ed["b"]]:
			for lane in int(ed["lanes"]):
				var n := maxi(1, int(float(ed["len"]) / 12.0))
				for i in n:
					var s := (i + 0.5) * float(ed["len"]) / n
					var p: Vector3 = w.traffic._pos_on(e, from, lane, s)
					_at(p, _road.bind(p, e, g.edge_dir(e, from)))

func _road(p: Vector3, e: int, dir: Vector3) -> void:
	var kind := "bridge" if bool(g.edges[e]["bridge"]) else ("tunnel" if bool(g.edges[e]["tunnel"]) else "road")
	_count(kind + "_floor")
	var hit := _ray(p + Vector3(0, 2.5, 0), p - Vector3(0, 4, 0))
	if hit.is_empty():
		_bad(kind + "_floor", "edge %d %s: no floor" % [e, _s(p)])
		return
	var dy := (hit["position"] as Vector3).y - p.y
	if absf(dy) > 0.45:
		_bad(kind + "_floor", "edge %d %s: floor %+.2f m off, %s" % [e, _s(p), dy, hit["collider"]])
	if p.distance_to(Vector3(11000, p.y, -10480)) < 12.0:
		return           # (the road to the crater ends here, at the rail of the lookout)
	_count(kind + "_clear")
	var up: Vector3 = hit["normal"]
	var fwd := (dir - up * dir.dot(up)).normalized()
	var t := _touch(car_box, Transform3D(Basis(up.cross(-fwd).normalized() * -1.0, up, -fwd), (hit["position"] as Vector3) + up * 1.05), Layers.WORLD | Layers.PROP)
	if t != "" and not g.stunt_jumps.any(func(j: Dictionary) -> bool: return (j["pos"] as Vector3).distance_to(p) < 9.0):   # (ramps)
		_bad(kind + "_clear", "edge %d %s: %s" % [e, _s(p), t])

# ------------------------------------------------------------------
func _plan_doors() -> void:
	for p in g.pois:
		_at(p["pos"], _door.bind(p))

func _door(p: Dictionary) -> void:
	var type := String(p["type"])
	var at: Vector3 = p["pos"]
	_count("door_floor")
	var hit := _ray(at + Vector3(0, 1.2, 0), at - Vector3(0, 4, 0), Layers.WORLD | Layers.PROP)
	if hit.is_empty() or absf((hit["position"] as Vector3).y - at.y) > 0.9:
		_bad("door_floor", "%s (%s) %s: %s" % [p["id"], type, _s(at), "no floor" if hit.is_empty() else "floor at %.1f" % (hit["position"] as Vector3).y])
		return
	if type in ["parking", "landmark"]:
		return
	_count("door_free")
	var stand: Vector3 = (hit["position"] as Vector3) + Vector3(0, 0.3 + body.height * 0.5, 0)
	var t := _touch(body, Transform3D(Basis.IDENTITY, stand), Layers.WORLD | Layers.PROP)
	if t != "":
		_bad("door_free", "%s (%s) %s: %s" % [p["id"], type, _s(at), t])
		return
	if not p.has("face"):
		return
	# out to the street: straight ahead or a little to the side
	_count("door_way_out")
	var f := Vector3((p["face"] as Vector2).x, 0, (p["face"] as Vector2).y).normalized()
	var why := ""
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		why = _walk(stand, f.rotated(Vector3.UP, a), 5.0)
		if why == "":
			return
	_bad("door_way_out", "%s (%s) %s: %s" % [p["id"], type, _s(at), why])

## walks there in small steps over kerbs and stairs ("" = got there)
func _walk(from: Vector3, dir: Vector3, far: float) -> String:
	var p := from
	for i in int(far / 0.5):
		p += dir * 0.5
		var hit := _ray(p + Vector3(0, 0.4, 0), p - Vector3(0, 3.0, 0), Layers.WORLD | Layers.PROP)
		if hit.is_empty():
			return "no floor after %.1f m" % ((i + 1) * 0.5)
		p.y = (hit["position"] as Vector3).y + 0.3 + body.height * 0.5
		var t := _touch(body, Transform3D(Basis.IDENTITY, p), Layers.WORLD | Layers.PROP)
		if t != "":
			return "%s after %.1f m" % [t, (i + 1) * 0.5]
	return ""

# ------------------------------------------------------------------
func _plan_walks() -> void:
	var city: CityLife = w.life.city
	for key: Vector2i in g.cells:
		var c: Dictionary = g.cells[key]
		if not c.has("slab"):
			continue
		var r := city._ring(g, key)
		var len := 2.0 * (r.size.x + r.size.y)
		var n := int(len / 8.0)
		for i in n:
			var p := city.ring_pos(key, i * len / n)
			_at(p, _pavement.bind(p, key))

func _pavement(p: Vector3, key: Vector2i) -> void:
	_count("pavement_floor")
	var hit := _ray(p + Vector3(0, 1.5, 0), p - Vector3(0, 3, 0))
	if hit.is_empty() or absf((hit["position"] as Vector3).y - p.y) > 0.5:
		_bad("pavement_floor", "block %s %s: %s" % [key, _s(p), "no floor" if hit.is_empty() else "%+.2f m off" % ((hit["position"] as Vector3).y - p.y)])
		return
	if p.distance_to(Vector3(-2400, p.y, 11580)) < 8.0:
		return           # (the tower stands in the middle of its park, one goes round it)
	if g.near_metro(p, 8.0):
		return           # (the way round a metro pavilion is narrow: people turn sideways)
	if (hit["normal"] as Vector3).y < 0.6:
		return           # (a bank too steep to stand up straight in)
	_count("pavement_free")
	var t := _touch(body, Transform3D(Basis.IDENTITY, (hit["position"] as Vector3) + Vector3(0, 0.3 + body.height * 0.5, 0)), Layers.WORLD | Layers.PROP)
	if t != "" and not t in ["prop cone", "prop barrel"]:
		_bad("pavement_free", "block %s %s: %s" % [key, _s(p), t])

# ------------------------------------------------------------------
func _plan_spots() -> void:
	for i in g.collectibles.size():
		var at: Vector3 = g.collectibles[i]
		_at(at, func() -> void:
			_count("shells")
			var best := 99.0
			for k in 13:
				var q := at + (Vector3.ZERO if k == 0 else Vector3(1.6, 0, 0).rotated(Vector3.UP, k * TAU / 12.0))
				var hit := _ray(q + Vector3(0, 3, 0), q - Vector3(0, 6, 0), Layers.WORLD | Layers.PROP)
				if not hit.is_empty() and _touch(body, Transform3D(Basis.IDENTITY, (hit["position"] as Vector3) + Vector3(0, 0.3 + body.height * 0.5, 0)), Layers.WORLD | Layers.PROP) == "":
					best = minf(best, absf((hit["position"] as Vector3).y - at.y))
			if best > 2.0:
				_bad("shells", "%d %s: no place to stand by it (%.1f m)" % [i, _s(at), best]))
	for sp in g.parking_spots:
		var ps: Dictionary = sp
		var at2: Vector3 = ps["pos"]
		_at(at2, func() -> void:
			_count("parking_places")
			var hit := _ray(at2 + Vector3(0, 2, 0), at2 - Vector3(0, 3, 0))
			if hit.is_empty() or absf((hit["position"] as Vector3).y - at2.y) > 0.8:
				_bad("parking_places", "%s: %s" % [_s(at2), "no floor" if hit.is_empty() else "%+.2f m off" % ((hit["position"] as Vector3).y - at2.y)])
				return
			var up: Vector3 = hit["normal"]
			var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, float(ps["yaw"]))
			var t := _touch(car_box, Transform3D(b, (hit["position"] as Vector3) + up * 1.0), Layers.WORLD | Layers.PROP)
			if t != "":
				_bad("parking_places", "%s: %s" % [_s(at2), t]))
	var lm: Landmarks = w.builder.landmarks
	for list: Array in [["boats", lm.boat_spawns], ["planes", lm.plane_spawns], ["helipads", lm.heli_spawns]]:
		for s in list[1]:
			var kind: String = list[0]
			var at3: Vector3 = s[0]
			_at(at3, func() -> void:
				_count(kind)
				var t := _touch(car_box, Transform3D(Basis(Vector3.UP, float(s[1])), at3 + Vector3(0, 1.3, 0)), Layers.WORLD | Layers.PROP)
				if t != "":
					_bad(kind, "%s: %s" % [_s(at3), t])
				var hit := _ray(at3 + Vector3(0, 2, 0), at3 - Vector3(0, 12, 0))
				if kind == "boats" and not hit.is_empty() and (hit["position"] as Vector3).y > -0.7:
					_bad(kind, "%s: only %.1f m of water" % [_s(at3), -(hit["position"] as Vector3).y])
				elif kind != "boats" and (hit.is_empty() or absf((hit["position"] as Vector3).y - at3.y) > 1.2):
					_bad(kind, "%s: %s" % [_s(at3), "no floor" if hit.is_empty() else "floor at %.1f" % (hit["position"] as Vector3).y]))
