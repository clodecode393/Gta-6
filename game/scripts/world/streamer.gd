class_name Streamer
extends Node3D
## Streams small detail (street furniture, trees, signs, collision for props) around the camera with a
## per-frame time budget, keeps cheap far-forest impostors elsewhere, and handles breakable props.

var gen: WorldGen
var wb: WorldBuilder
var loaded := {}          # key -> detail dict
var queue: Array[Vector2i] = []
var far_nodes := {}       # key -> MultiMeshInstance3D
var obj_to_key := {}
var center := Vector3.ZERO
var _timer := 0.0
var _tl_timer := 0.0
var rural_segments := {}  # key -> Array[[a, b, half_width]]
var debris: Array[RigidBody3D] = []
var bus_stops := {}        # edge -> [shelter position, side of the road (+1: right of a->b)]
var parking := {}         # key -> Array[[pos, yaw]] street-side parking slots
var budget_usec := 3000

func _exit_tree() -> void:
	for k in loaded.keys():
		(loaded[k]["col"] as StaticCollider).free_all()
	loaded.clear()

func setup(g: WorldGen, w: WorldBuilder) -> void:
	gen = g
	wb = w
	# bucket non-city road segments so forests can avoid them cheaply
	for e in gen.edges.size():
		if not gen.live_edge(e):
			continue
		var ed: Dictionary = gen.edges[e]
		var a: Vector3 = gen.nodes[ed["a"]]
		var b: Vector3 = gen.nodes[ed["b"]]
		var k0 := gen.chunk_of(minf(a.x, b.x) - 30.0, minf(a.z, b.z) - 30.0)
		var k1 := gen.chunk_of(maxf(a.x, b.x) + 30.0, maxf(a.z, b.z) + 30.0)
		for kz in range(k0.y, k1.y + 1):
			for kx in range(k0.x, k1.x + 1):
				var k := Vector2i(kx, kz)
				if not rural_segments.has(k):
					rural_segments[k] = []
				(rural_segments[k] as Array).append([Vector2(a.x, a.z), Vector2(b.x, b.z), float(ed["width"]) * 0.5])
	_build_far_forest()
	Settings.changed.connect(_on_settings)
	_on_settings()

var _high := false

## how far the simple trees are to be seen: from an aeroplane much farther than from the street
func far_range() -> float:
	return clampf(Settings.draw_distance() * 2.0, 2200.0 if _high else 700.0, 2600.0) * (1.6 if _high else 1.0)

func set_high(on: bool) -> void:
	_high = on
	for k in far_nodes:
		(far_nodes[k] as GeometryInstance3D).visibility_range_end = far_range()

func _on_settings() -> void:
	for k in far_nodes.keys():
		var n: MultiMeshInstance3D = far_nodes[k]
		n.visibility_range_begin = 0.0
		n.visibility_range_end = far_range()
	budget_usec = 2000 if Settings.is_lowend() else 3500
	_update_vis()

## Which prop groups of the loaded chunks are drawn, by the distance from the camera to the NEAREST point of
## the chunk. (A visibility range on the MultiMesh is measured by Godot to the centre of the whole 256 m
## chunk: standing near a chunk corner, its trees and benches vanished right next to the player on the
## low presets.) The far-forest impostor of a chunk shows only while its real trees are off.
func _update_vis() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var p := cam.global_position if cam else center
	var td := Settings.tree_distance()
	for k in loaded.keys():
		var d := _chunk_dist(k, p)
		for e in loaded[k]["vis"]:
			(e[0] as GeometryInstance3D).visible = d < float(e[1])
		if far_nodes.has(k):
			(far_nodes[k] as GeometryInstance3D).visible = d >= td
	for k in far_nodes.keys():
		if not loaded.has(k):
			(far_nodes[k] as GeometryInstance3D).visible = true

const SMALL_PROPS := ["bench", "trash", "hydrant", "mailbox", "hedge", "cone", "barrel", "umbrella", "sunbed", "rock", "bush", "fountain"]
const DOOR_PROPS := ["door", "door_glass"]

func _vis_end(type: String) -> float:
	if type in ["tree", "pine", "palm"]:
		return Settings.tree_distance()
	if type in DOOR_PROPS:
		return clampf(Settings.tree_distance() * 0.6, 60.0, 160.0)
	if type in SMALL_PROPS:
		return clampf(Settings.tree_distance() * 0.8, 80.0, 220.0)
	return maxf(Settings.draw_distance(), 300.0)

func _chunk_center(k: Vector2i) -> Vector3:
	return Vector3((k.x + 0.5) * WorldGen.CHUNK, 0, (k.y + 0.5) * WorldGen.CHUNK)

func _chunk_dist(k: Vector2i, p: Vector3) -> float:
	var r := Rect2(k.x * WorldGen.CHUNK, k.y * WorldGen.CHUNK, WorldGen.CHUNK, WorldGen.CHUNK)
	var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.z, r.position.y, r.end.y))
	return q.distance_to(Vector2(p.x, p.z))

func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.25
		_refresh()
		_update_vis()
	var t0 := Time.get_ticks_usec()
	while not queue.is_empty() and Time.get_ticks_usec() - t0 < budget_usec:
		var k: Vector2i = queue.pop_front()
		if not loaded.has(k) and _chunk_dist(k, center) < Settings.detail_radius() + 40.0:
			_load(k)
	_tl_timer -= delta
	if _tl_timer <= 0.0:
		_tl_timer = 0.3
		_update_traffic_lights()

## Loads everything around p immediately (used at spawn / teleport).
func force_load(p: Vector3) -> void:
	center = p
	_refresh()
	while not queue.is_empty():
		var k: Vector2i = queue.pop_front()
		if not loaded.has(k):
			_load(k)
	_update_vis()

func _refresh() -> void:
	var R := Settings.detail_radius()
	var k0 := gen.chunk_of(center.x - R, center.z - R)
	var k1 := gen.chunk_of(center.x + R, center.z + R)
	var want := []
	for kz in range(k0.y, k1.y + 1):
		for kx in range(k0.x, k1.x + 1):
			var k := Vector2i(kx, kz)
			var d := _chunk_dist(k, center)
			if d < R and not loaded.has(k) and not queue.has(k):
				want.append([d, k])
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for w in want:
		queue.append(w[1])
	for k in loaded.keys():
		if _chunk_dist(k, center) > R + 90.0:
			_unload(k)

# ------------------------------------------------------------------ prop placement
## nothing of the beach furniture on a road (a lifeguard tower stood in the lane of the road down to the sea)
func _clear_of_roads(key: Vector2i, x: float, z: float, margin: float) -> bool:
	if gen.on_plot(x, z):
		return false
	var p := Vector2(x, z)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var cd: Dictionary = wb.chunk_data.get(key + Vector2i(dx, dz), {})
			for e in cd.get("edges", []):
				var ed: Dictionary = gen.edges[e]
				var a: Vector3 = gen.nodes[ed["a"]]
				var b: Vector3 = gen.nodes[ed["b"]]
				var q := Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z))
				if q.distance_to(p) < float(ed["width"]) * 0.5 + margin:
					return false
	return true

## how far a point is from the line the block's pedestrians walk along (its pavement slab inset 1.8 m)
func _walker_gap(p: Vector2) -> float:
	var c: Dictionary = gen.cells.get(Vector2i(floori(p.x / WorldGen.GRID), floori(p.y / WorldGen.GRID)), {})
	if c.is_empty() or not c.has("slab"):
		return INF
	var r := (c["slab"] as Rect2).grow(-1.8)
	var cx := clampf(p.x, r.position.x, r.end.x)
	var cz := clampf(p.y, r.position.y, r.end.y)
	if cx != p.x or cz != p.y:
		return Vector2(p.x - cx, p.y - cz).length()   # outside the walked rectangle
	return minf(minf(p.x - r.position.x, r.end.x - p.x), minf(p.y - r.position.y, r.end.y - p.y))

func _add(lists: Dictionary, type: String, xf: Transform3D) -> void:
	if gen.near_metro(xf.origin, 6.5):   # the stairwell and the way people walk round it
		return   # metro pavilion here
	if gen.on_driveway(xf.origin):
		return   # the way into a building plot
	if not lists.has(type):
		lists[type] = []
	(lists[type] as Array).append(xf)

func _xf_face(pos: Vector3, toward: Vector3, scale := 1.0) -> Transform3D:
	var b := Basis.looking_at(toward.normalized(), Vector3.UP) if toward.length() > 0.001 else Basis()
	return Transform3D(b.scaled(Vector3.ONE * scale), pos)

func _xf_rand(pos: Vector3, rng: RandomNumberGenerator, s0 := 0.85, s1 := 1.2) -> Transform3D:
	var s := rng.randf_range(s0, s1)
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), pos)

func _gen_props(key: Vector2i) -> Dictionary:
	var lists := {}
	var tls := []      # [xform, node, axis]
	var signs := []
	var lamps := []
	var slots := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) + 17
	var cd: Dictionary = wb.chunk_data.get(key, {})
	for e in cd.get("edges", []):
		_edge_props(e, lists, lamps, slots, rng)
	for n in cd.get("nodes", []):
		if gen.node_signal[n] == 1:
			for e in gen.node_edges[n]:
				var ed: Dictionary = gen.edges[e]
				var d_in := -gen.edge_dir(e, n)
				var right := Vector3(-d_in.z, 0, d_in.x)
				var r := gen.node_radius(n)
				var p := gen.nodes[n] - d_in * (r + 1.0) + right * (float(ed["width"]) * 0.5 + 0.8)
				p.y = gen.height_at(p.x, p.z) + 0.15
				var b := Basis(right, Vector3.UP, -d_in)
				tls.append([Transform3D(b, p), n, Signals.axis_of(d_in)])
	for cell in cd.get("cells", []):
		_cell_props(cell, lists, rng)
	for bi in cd.get("buildings", []):
		var b2: Dictionary = gen.buildings[bi]
		var dr := LifePlaces.street_door(gen, b2)
		if not dr.is_empty():
			_add(lists, "door_glass" if dr[2] else "door", _xf_face(dr[0], Vector3((dr[1] as Vector2).x, 0, (dr[1] as Vector2).y)))
		if b2.has("lot") and rng.randf() < 0.6:
			var lot: Rect2 = b2["lot"]
			var rect: Rect2 = b2["rect"]
			var f: Vector2 = b2.get("face", Vector2(0, -1))
			var tp := Vector2(lot.position.x + rng.randf_range(2.0, lot.size.x - 2.0), rect.position.y - 3.0 if f.y < 0 else rect.end.y + 3.0)
			var y := gen.height_at(tp.x, tp.y) + 0.15
			_add(lists, "palm" if int(b2["district"]) == WorldGen.D.HILLS and rng.randf() < 0.5 else "tree", _xf_rand(Vector3(tp.x, y, tp.y), rng))
			var mp := Vector2(lot.position.x + 1.5, (lot.position.y + 0.8) if f.y < 0 else (lot.end.y - 0.8))
			if _walker_gap(mp) < 0.9:
				mp.x = lot.position.x + 3.2   # a corner lot: people walk past its side, keep the mailbox off their line
			if _walker_gap(mp) >= 0.9:
				_add(lists, "mailbox", _xf_face(Vector3(mp.x, gen.height_at(mp.x, mp.y) + 0.15, mp.y), Vector3(f.x, 0, f.y)))
			_add(lists, "hedge", _xf_face(Vector3(lot.get_center().x + rng.randf_range(-3, 3), gen.height_at(mp.x, mp.y) + 0.15, mp.y), Vector3(0, 0, 1)))
	# beach furniture
	var cc := _chunk_center(key)
	if absf(cc.x) < WorldGen.HALF and WorldGen.coast_x(cc.z) - cc.x < 260.0 and cc.z < 2500.0 and cc.z > -2900.0:
		var z0 := key.y * WorldGen.CHUNK
		var z := z0 + 4.0
		while z < z0 + WorldGen.CHUNK:
			var bx := WorldGen.coast_x(z) - 128.0
			if gen.chunk_of(bx, z) == key and _clear_of_roads(key, bx, z, 1.5):
				_add(lists, "palm", _xf_rand(Vector3(bx, gen.height_at(bx, z), z), rng, 0.9, 1.3))
			for k in 2:
				var sx := WorldGen.coast_x(z) - rng.randf_range(30.0, 100.0)
				if gen.chunk_of(sx, z) == key and rng.randf() < 0.5:
					var sy := gen.height_at(sx, z)
					if sy > 0.6 and _clear_of_roads(key, sx, z, 3.0):
						_add(lists, "umbrella", _xf_rand(Vector3(sx, sy, z), rng, 1.0, 1.0))
						_add(lists, "sunbed", _xf_face(Vector3(sx + 1.2, sy, z + 0.5), Vector3(1, 0, 0)))
						_add(lists, "sunbed", _xf_face(Vector3(sx + 1.2, sy, z - 1.0), Vector3(1, 0, 0)))
			if posmod(int(z), 300) < 20:
				var lx := WorldGen.coast_x(z) - 55.0
				if gen.chunk_of(lx, z) == key and _clear_of_roads(key, lx, z, 3.5):
					_add(lists, "lifeguard", _xf_face(Vector3(lx, gen.height_at(lx, z), z), Vector3(1, 0, 0)))
			z += 20.0
	# POI signs
	for p in gen.pois:
		var pp: Vector3 = p["pos"]
		if gen.chunk_of(pp.x, pp.z) == key and p.has("building"):
			signs.append([pp, float(p["yaw"]), String(p["name"]), String(p["type"])])
	# forest
	for t in _forest(key):
		_add(lists, t[0], t[1])
	return {"lists": lists, "tls": tls, "signs": signs, "lamps": lamps, "slots": slots}

func _edge_props(e: int, lists: Dictionary, lamps: Array, slots: Array, rng: RandomNumberGenerator) -> void:
	var ed: Dictionary = gen.edges[e]
	if ed["tunnel"] or gen.under_rail(e) or SkiWorld.TUNNEL.has_point(Vector2((gen.nodes[ed["a"]].x + gen.nodes[ed["b"]].x) * 0.5, (gen.nodes[ed["a"]].z + gen.nodes[ed["b"]].z) * 0.5)):
		return   # under the railway the viaduct's columns, stairs and lights take the sidewalks
	var a: Vector3 = gen.nodes[ed["a"]]
	var b: Vector3 = gen.nodes[ed["b"]]
	var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var right := Vector3(-dir.z, 0, dir.x)
	var w: float = ed["width"]
	var len: float = ed["len"]
	var type: int = ed["type"]
	var mid := (a + b) * 0.5
	var d := WorldGen.district_at(mid.x, mid.z)
	var city := WorldGen.is_city(d)
	var ra := gen.node_radius(ed["a"]) + 6.0
	var rb := gen.node_radius(ed["b"]) + 6.0
	var y_of := func(p: Vector3) -> float: return (WorldGen.CITY_Y if ed["bridge"] else gen.height_at(p.x, p.z)) + (0.15 if city or ed["bridge"] else 0.0)
	if type == WorldGen.RT.COUNTRY or (type == WorldGen.RT.HIGHWAY and not city):
		var s := 20.0
		while s < len - 10.0:
			var p := a + dir * s + right * (w * 0.5 + 6.0)
			_add(lists, "power_pole" if type == WorldGen.RT.COUNTRY else "lamp_tall", _xf_face(Vector3(p.x, y_of.call(p) - 0.1, p.z), -right))
			if type == WorldGen.RT.HIGHWAY:
				lamps.append(Vector3(p.x, y_of.call(p) + 10.0, p.z) - right * 2.4)
			s += 48.0 if type == WorldGen.RT.HIGHWAY else 45.0
		return
	var spacing := 30.0 if type != WorldGen.RT.HIGHWAY else 45.0
	var both: bool = type != WorldGen.RT.STREET or bool(ed["bridge"])
	var s2 := ra
	var side := 1.0
	var off := w * 0.5 + (1.5 if ed["bridge"] else 0.6)
	while s2 < len - rb:
		for sd: float in ([-1.0, 1.0] if both else [side]):
			var p2 := a + dir * s2 + right * off * sd
			var lt := "lamp_tall" if type == WorldGen.RT.HIGHWAY else "lamp"
			_add(lists, lt, _xf_face(Vector3(p2.x, y_of.call(p2), p2.z), -right * sd))
			lamps.append(Vector3(p2.x, y_of.call(p2) + (8.0 if lt == "lamp" else 11.0), p2.z) - right * sd * 2.4)
		side = -side
		s2 += spacing
	if ed["bridge"] or not city:
		return
	# street trees
	var tree_d := [WorldGen.D.MIDTOWN, WorldGen.D.SOUTHSIDE, WorldGen.D.SUBURBS, WorldGen.D.HILLS, WorldGen.D.RUSTSIDE, WorldGen.D.DOWNTOWN, WorldGen.D.BUSINESS,
		WorldGen.D.AURORA_CITY, WorldGen.D.AURORA_CBD, WorldGen.D.SAPPHIRE_TOWN, WorldGen.D.PALMA_TOWN, WorldGen.D.FUEGO_TOWN, WorldGen.D.NOVA_CITY]
	if d in tree_d and (type == WorldGen.RT.AVENUE or d != WorldGen.D.DOWNTOWN):
		var ts := ra + 7.0
		var step := 15.0 if d != WorldGen.D.RUSTSIDE else 30.0
		var palms := mid.x > 1400.0 or d in [WorldGen.D.HILLS, WorldGen.D.PALMA_TOWN]
		while ts < len - rb - 4.0:
			for sd2: float in [-1.0, 1.0]:
				if rng.randf() < 0.85:
					var tp := a + dir * ts + right * (w * 0.5 + 3.0) * sd2
					_add(lists, "palm" if palms and rng.randf() < 0.8 else "tree", _xf_rand(Vector3(tp.x, y_of.call(tp), tp.z), rng))
			ts += step
	# hydrant, trash, bench, bus stop
	for sd3: float in [-1.0, 1.0]:
		if rng.randf() < 0.6:
			var hp := a + dir * rng.randf_range(ra, maxf(ra, len - rb)) + right * (w * 0.5 + 0.5) * sd3
			_add(lists, "hydrant", _xf_face(Vector3(hp.x, y_of.call(hp), hp.z), -right * sd3))
		if d in [WorldGen.D.DOWNTOWN, WorldGen.D.MIDTOWN, WorldGen.D.BUSINESS, WorldGen.D.SOUTHSIDE, WorldGen.D.AURORA_CITY, WorldGen.D.AURORA_CBD, WorldGen.D.SAPPHIRE_TOWN] and rng.randf() < 0.7:
			var tp2 := a + dir * (ra + 1.0) + right * (w * 0.5 + 1.0) * sd3
			_add(lists, "trash", _xf_face(Vector3(tp2.x, y_of.call(tp2), tp2.z), -right * sd3))
			if rng.randf() < 0.5:
				var bp := a + dir * (len * 0.5 + rng.randf_range(-15, 15)) + right * (w * 0.5 + 3.2) * sd3
				_add(lists, "bench", _xf_face(Vector3(bp.x, y_of.call(bp), bp.z), -right * sd3))
	if type == WorldGen.RT.AVENUE and rng.randf() < 0.35:
		var sd4 := 1.0 if rng.randf() < 0.5 else -1.0
		# the shelter stands behind the line people stroll along (1.8 m from the kerb, where it used to stand,
		# so they walked through it), its open side to the road; a narrow suburban pavement has no room for one
		if not d in [WorldGen.D.SUBURBS, WorldGen.D.HILLS, WorldGen.D.PORT]:
			var bs := a + dir * len * 0.5 + right * (w * 0.5 + 3.15) * sd4
			for sh: float in [0.0, 8.0, -8.0, 13.0, -13.0]:      # not in front of a door or over a cash machine
				var q := a + dir * (len * 0.5 + sh) + right * (w * 0.5 + 3.15) * sd4
				if not gen.pois.any(func(o: Dictionary) -> bool: return Vector2(o["pos"].x - q.x, o["pos"].z - q.z).length() < 4.0):
					bs = q
					break
			if lists.has("bench"):
				lists["bench"] = (lists["bench"] as Array).filter(func(x: Transform3D) -> bool:
					return Vector2(x.origin.x - bs.x, x.origin.z - bs.z).length() > 3.3)
			_add(lists, "bus_stop", _xf_face(Vector3(bs.x, y_of.call(bs), bs.z), -right * sd4))
			bus_stops[e] = [Vector3(bs.x, y_of.call(bs), bs.z), sd4]
	# street-side parking slots for parked cars (streets only)
	if type == WorldGen.RT.STREET and len > 50.0:
		var ps := ra + 4.0
		while ps < len - rb - 4.0:
			for sd5: float in [-1.0, 1.0]:
				if rng.randf() < 0.35:
					var pp := a + dir * ps + right * (w * 0.5 - 1.3) * sd5
					pp.y = gen.height_at(pp.x, pp.z) + 0.05
					var fwd := dir * sd5
					if gen.on_driveway(pp) or gen.on_driveway(pp + dir * 4.0) or gen.on_driveway(pp - dir * 4.0):
						continue
					slots.append([pp, atan2(-fwd.x, -fwd.z)])
			ps += 7.0

func _cell_props(cell: Dictionary, lists: Dictionary, rng: RandomNumberGenerator) -> void:
	var kind := String(cell["kind"])
	var b: Rect2 = cell["build"]
	var y: float = float(cell["y"]) + 0.15
	if kind == "park":
		var c := b.get_center()
		var court: Rect2 = (cell["court"] as Rect2).grow(3.0) if cell.has("court") else Rect2()
		if b.size.x > 50.0:
			_add(lists, "fountain", Transform3D(Basis(), Vector3(c.x, y, c.y)))
		for k in int(b.size.x * b.size.y / 260.0):
			var p := Vector2(rng.randf_range(b.position.x + 3, b.end.x - 3), rng.randf_range(b.position.y + 3, b.end.y - 3))
			if p.distance_to(c) < 7.0 or absf(p.x - c.x) < 2.0 or absf(p.y - c.y) < 2.0 or court.has_point(p):
				continue
			_add(lists, "tree" if rng.randf() < 0.75 else "bush", _xf_rand(Vector3(p.x, y, p.y), rng, 0.9, 1.4))
		for k in 4:
			var ang := TAU * k / 4.0
			var bp := c + Vector2(cos(ang), sin(ang)) * 12.0
			_add(lists, "bench", _xf_face(Vector3(bp.x, y, bp.y), Vector3(c.x - bp.x, 0, c.y - bp.y)))
	elif kind == "containers" or int(cell["district"]) == WorldGen.D.PORT:
		for k in 6:
			var p2 := Vector2(rng.randf_range(b.position.x, b.end.x), rng.randf_range(b.position.y, b.position.y + 3))
			_add(lists, "cone" if k % 2 == 0 else "barrel", _xf_rand(Vector3(p2.x, y, p2.y), rng, 1.0, 1.0))
	elif kind == "block" and int(cell["district"]) in [WorldGen.D.DOWNTOWN, WorldGen.D.BUSINESS] and rng.randf() < 0.3:
		for k in 3:
			var p3 := Vector2(rng.randf_range(b.position.x + 2, b.end.x - 2), b.position.y + 1.5)
			_add(lists, "bush", _xf_rand(Vector3(p3.x, y, p3.y), rng, 0.6, 0.8))

func _near_road(p: Vector2, key: Vector2i) -> bool:
	for s in rural_segments.get(key, []):
		var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		if q.distance_to(p) < float(s[2]) + 5.0:
			return true
	return false

const NO_FOREST := {WorldGen.D.AURORA_CITY: true, WorldGen.D.AURORA_CBD: true, WorldGen.D.SAPPHIRE_TOWN: true, WorldGen.D.PALMA_TOWN: true, WorldGen.D.FUEGO_TOWN: true, WorldGen.D.NOVA_CITY: true}

func _forest(key: Vector2i) -> Array:
	var out := []
	var cc := _chunk_center(key)
	var d := WorldGen.district_at(cc.x, cc.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) * 3 + 5
	var mult := Settings.vegetation_mult()
	var spacing := 16.0 / sqrt(mult)
	var x0 := key.x * WorldGen.CHUNK
	var z0 := key.y * WorldGen.CHUNK
	var n := int(WorldGen.CHUNK / spacing)
	for j in n:
		for i in n:
			var x := x0 + (i + rng.randf()) * spacing
			var z := z0 + (j + rng.randf()) * spacing
			var dd := WorldGen.district_at(x, z)
			if dd in [WorldGen.D.OCEAN, WorldGen.D.RIVER, WorldGen.D.BEACH, WorldGen.D.AIRPORT, WorldGen.D.PORT, WorldGen.D.TOWN, WorldGen.D.ISLE_TOWN] or NO_FOREST.has(dd):
				continue
			var dens := 0.0
			var type := "tree"
			var nz := gen.noise_det.get_noise_2d(x * 0.15, z * 0.15)
			match dd:
				WorldGen.D.MOUNTAINS:
					dens = 0.75 + nz * 0.3
					type = "pine"
				WorldGen.D.FARMLAND:
					dens = 0.6 if nz > 0.15 else 0.03
					type = "tree" if nz < 0.4 else "pine"
				WorldGen.D.HILLS, WorldGen.D.SUBURBS:
					dens = 0.25
					type = "tree"
				WorldGen.D.ISLAND:
					# palms along the beaches, a jungle of palms and broadleaf trees on the hills
					var hh := gen.height_at(x, z)
					dens = 0.18 if hh < 8.0 else 0.55 + nz * 0.25
					type = "palm" if hh < 8.0 or rng.randf() < 0.45 else "tree"
				WorldGen.D.DESERT:
					# saguaro cacti, dry shrubs and boulders, sparse
					dens = 0.09 + 0.06 * nz
					var pick := rng.randf()
					type = "cactus" if pick < 0.45 else ("dry_bush" if pick < 0.85 else "rock")
				WorldGen.D.ISLE_AURORA, WorldGen.D.ISLE_NOVA:
					dens = 0.16 if nz < 0.1 else 0.5
				WorldGen.D.ISLE_SAPPHIRE, WorldGen.D.ISLE_PRIVATE, WorldGen.D.ISLE_CORAL:
					dens = 0.16 + nz * 0.1
					type = "palm"
				WorldGen.D.ISLE_PALMA:
					# the jungle: dense up the hills, palms along the sand
					var hp := gen.height_at(x, z)
					dens = 0.25 if hp < 7.0 else 0.8 + nz * 0.2
					type = "palm" if hp < 9.0 or rng.randf() < 0.55 else "tree"
				WorldGen.D.ISLE_FUEGO:
					# green at the foot of the volcano, bare ash above
					var hf := gen.height_at(x, z)
					dens = 0.0 if hf > 120.0 else (0.3 + nz * 0.25) * smoothstep(120.0, 50.0, hf)
					type = "palm" if hf < 9.0 else ("dry_bush" if rng.randf() < 0.3 else "tree")
				WorldGen.D.ISLE_FROST:
					dens = (0.45 + nz * 0.35) * smoothstep(235.0, 150.0, gen.height_at(x, z))
					type = "pine"
				WorldGen.D.ISLE_WILD:
					dens = 0.8 + nz * 0.2
					type = "pine" if rng.randf() < 0.8 else "tree"
				_:
					dens = 0.0
			if dens <= 0.0 or rng.randf() > dens:
				continue
			if gen.cells.has(Vector2i(floori(x / WorldGen.GRID), floori(z / WorldGen.GRID))):
				continue
			var h := gen.height_at(x, z)
			if h < 1.5 or h > 230.0:
				continue
			if gen.normal_at(x, z).y < 0.72:
				continue
			if _near_road(Vector2(x, z), key) or gen.on_plot(x, z):
				continue
			if (dd >= WorldGen.D.ISLE_AURORA or dd == WorldGen.D.FARMLAND) and Isles.cleared(x, z):
				continue
			if EnergoWorld.AREA.has_point(Vector2(x, z)):
				continue
			out.append([type, _xf_rand(Vector3(x, h - 0.2, z), rng, 0.8, 1.5)])
	return out

func _build_far_forest() -> void:
	var root := Node3D.new()
	root.name = "FarForest"
	add_child(root)
	var keys := {}
	for kz in range(-13, 13):
		for kx in range(-13, 13):
			var k := Vector2i(kx, kz)
			var c := _chunk_center(k)
			var d := WorldGen.district_at(c.x, c.z)
			if d in [WorldGen.D.MOUNTAINS, WorldGen.D.FARMLAND, WorldGen.D.HILLS, WorldGen.D.SUBURBS] or WorldGen.coast_dist(c.x, c.z) > 0.0:
				keys[k] = true
	for k in keys.keys():
		var trees := _forest(k)
		if trees.is_empty():
			continue
		var mmi := far_node(k, trees)
		root.add_child(mmi)
		far_nodes[k] = mmi

## the cheap trees of a chunk that are seen from far away
func far_node(k: Vector2i, trees: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var c2 := _chunk_center(k)
	mm.mesh = PropLib.mesh("far_pine") if WorldGen.district_at(c2.x, c2.z) in [WorldGen.D.MOUNTAINS, WorldGen.D.ISLE_WILD, WorldGen.D.ISLE_FROST] else PropLib.mesh("far_tree")
	if c2.length() > WorldGen.HALF and trees.filter(func(t: Array) -> bool: return String(t[0]) == "palm").size() * 2 > trees.size():
		mm.mesh = PropLib.mesh("far_palm")
	mm.instance_count = trees.size()
	for i in trees.size():
		var xf: Transform3D = trees[i][1]
		xf.origin -= c2
		mm.set_instance_transform(i, xf)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Mats.get_mat("foliage")
	mmi.position = c2
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi

# ------------------------------------------------------------------ load / unload
func _load(key: Vector2i) -> void:
	var data := _gen_props(key)
	var node := Node3D.new()
	node.name = "D_%d_%d" % [key.x, key.y]
	add_child(node)
	var col := StaticCollider.new(get_world_3d().space, node.get_instance_id(), Layers.PROP)
	var origin := _chunk_center(key)
	var shape_map := {}
	var mms := {}
	var lists: Dictionary = data["lists"]
	var shadows := int(Settings.g("shadow_quality")) >= 2
	var sq_high := int(Settings.g("shadow_quality")) >= 3
	var vis: Array = []   # [MultiMeshInstance3D, draw distance] — see _update_vis
	for type in lists.keys():
		var arr: Array = lists[type]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = PropLib.mesh(type + "_lite" if type in DOOR_PROPS and int(Settings.g("effects_quality")) == 0 else type)
		mm.instance_count = arr.size()
		for i in arr.size():
			var xf: Transform3D = arr[i]
			mm.set_instance_transform(i, Transform3D(xf.basis, xf.origin - origin))
			var base := String(type).trim_suffix("_tall")
			if PropLib.COLLIDE.has(base):
				var c: Array = PropLib.COLLIDE[base]
				var si := -1
				var sc := xf.basis.get_scale().x
				if c[0] == "cyl":
					si = col.add_cyl(xf.origin, float(c[1]) * sc, float(c[2]) * sc)
				else:
					var sz: Vector3 = c[1]
					si = col.add_box(Transform3D(xf.basis.orthonormalized(), xf.origin + Vector3(0, sz.y * 0.5, 0)), sz)
				shape_map[si] = [type, mm, i, xf]
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = PropLib.material(type)
		mmi.position = origin
		mmi.set_meta("vis_kind", type)
		vis.append([mmi, _vis_end(type)])
		# shadow pass budget: trees/palms from medium, thin lamp poles only from high
		var casts: bool = (shadows and type in ["tree", "pine", "palm", "bus_stop"]) or (sq_high and type in ["lamp", "lamp_tall"])
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mmi)
		mms[type] = mm
	# traffic lights with per-instance state
	var tls: Array = data["tls"]
	var tl_mm: MultiMesh = null
	if not tls.is_empty():
		tl_mm = MultiMesh.new()
		tl_mm.transform_format = MultiMesh.TRANSFORM_3D
		tl_mm.use_custom_data = true
		tl_mm.mesh = PropLib.mesh("traffic_light")
		tl_mm.instance_count = tls.size()
		for i in tls.size():
			var xf2: Transform3D = tls[i][0]
			tl_mm.set_instance_transform(i, Transform3D(xf2.basis, xf2.origin - origin))
			var si2 := col.add_cyl(xf2.origin, 0.2, 6.0)
			shape_map[si2] = ["traffic_light", tl_mm, i, xf2]
		var tmi := MultiMeshInstance3D.new()
		tmi.multimesh = tl_mm
		tmi.material_override = PropLib.material("traffic_light")
		tmi.position = origin
		node.add_child(tmi)
	for s in data["signs"]:
		var l := Label3D.new()
		l.text = s[2]
		l.font_size = 64
		l.pixel_size = 0.012
		l.outline_size = 12
		l.modulate = Color(1.0, 0.95, 0.8)
		l.outline_modulate = Color(0.1, 0.05, 0.1)
		l.position = (s[0] as Vector3) + Vector3(0, 4.6, 0) + Vector3(sin(float(s[1])), 0, cos(float(s[1]))) * 0.3
		l.rotation.y = float(s[1])
		l.double_sided = false
		l.visibility_range_end = 160.0
		l.double_sided = false
		node.add_child(l)
	loaded[key] = {"node": node, "col": col, "shapes": shape_map, "tls": tls, "tl_mm": tl_mm, "lamps": data["lamps"], "vis": vis}
	var cam := get_viewport().get_camera_3d()
	var dk := _chunk_dist(key, cam.global_position if cam else center)
	for e in vis:
		(e[0] as GeometryInstance3D).visible = dk < float(e[1])
	if far_nodes.has(key):
		(far_nodes[key] as GeometryInstance3D).visible = dk >= Settings.tree_distance()
	parking[key] = data["slots"]
	obj_to_key[node.get_instance_id()] = key

func _unload(key: Vector2i) -> void:
	var d: Dictionary = loaded[key]
	if far_nodes.has(key):
		(far_nodes[key] as GeometryInstance3D).visible = true
	(d["col"] as StaticCollider).free_all()
	obj_to_key.erase((d["node"] as Node).get_instance_id())
	(d["node"] as Node).queue_free()
	loaded.erase(key)
	parking.erase(key)

func _update_traffic_lights() -> void:
	for k in loaded.keys():
		var d: Dictionary = loaded[k]
		var mm: MultiMesh = d["tl_mm"]
		if mm == null:
			continue
		var tls: Array = d["tls"]
		for i in tls.size():
			mm.set_instance_custom_data(i, Color(Signals.state(int(tls[i][1]), int(tls[i][2])), 0, 0, 0))

func nearest_lamps(p: Vector3, n: int) -> Array:
	var all := []
	var k0 := gen.chunk_of(p.x, p.z)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var k := k0 + Vector2i(dx, dz)
			if loaded.has(k):
				for l in loaded[k]["lamps"]:
					var ds := (l as Vector3).distance_squared_to(p)
					if ds < 90.0 * 90.0:
						all.append([ds, l])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out := []
	for i in mini(n, all.size()):
		out.append(all[i][1])
	return out

func parking_slots_near(p: Vector3, radius: float) -> Array:
	var out := []
	for k in parking.keys():
		for s in parking[k]:
			if (s[0] as Vector3).distance_to(p) < radius:
				out.append(s)
	return out

# ------------------------------------------------------------------ breakables
func is_prop_body(obj_id: int) -> bool:
	return obj_to_key.has(obj_id)

func break_prop(obj_id: int, shape_idx: int, impulse: Vector3) -> String:
	if not obj_to_key.has(obj_id):
		return ""
	var d: Dictionary = loaded[obj_to_key[obj_id]]
	var shapes: Dictionary = d["shapes"]
	if not shapes.has(shape_idx):
		return ""
	var e: Array = shapes[shape_idx]
	var type: String = e[0]
	if not String(type).trim_suffix("_tall") in PropLib.BREAKABLE:
		return type
	shapes.erase(shape_idx)
	(d["col"] as StaticCollider).set_disabled(shape_idx, true)
	var mm: MultiMesh = e[1]
	mm.set_instance_transform(int(e[2]), Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -1000, 0)))
	_spawn_debris(type, e[3], impulse)
	if type == "hydrant":
		_water_jet((e[3] as Transform3D).origin)
	return type

func _spawn_debris(type: String, xf: Transform3D, impulse: Vector3) -> void:
	var rb: RigidBody3D
	if debris.size() >= 12:
		rb = debris.pop_front()
		rb.queue_free()
	rb = RigidBody3D.new()
	rb.collision_layer = Layers.DEBRIS
	rb.collision_mask = Layers.WORLD | Layers.DEBRIS | Layers.PROP   # cars drive through fallen debris
	var base := type.trim_suffix("_tall")
	var c: Array = PropLib.COLLIDE.get(base, ["cyl", 0.3, 1.0])
	var cs := CollisionShape3D.new()
	var sc := xf.basis.get_scale().x
	if c[0] == "cyl":
		var cyl := CylinderShape3D.new()
		cyl.radius = float(c[1]) * sc
		cyl.height = float(c[2]) * sc
		cs.shape = cyl
		cs.position.y = cyl.height * 0.5
		rb.mass = 30.0 + cyl.height * 15.0
	else:
		var bx := BoxShape3D.new()
		bx.size = c[1]
		cs.shape = bx
		cs.position.y = bx.size.y * 0.5
		rb.mass = 60.0
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = PropLib.mesh(type)
	mi.material_override = PropLib.material(type)
	rb.add_child(mi)
	add_child(rb)
	rb.global_transform = Transform3D(xf.basis.orthonormalized(), xf.origin + Vector3(0, 0.05, 0))
	rb.apply_impulse(impulse * rb.mass * 0.6 + Vector3(0, 2.0, 0) * rb.mass, Vector3(0, 1.5, 0))
	debris.append(rb)
	var wr := weakref(rb)   # (a lambda holding the node itself errors if the world is gone by then: loading a save)
	get_tree().create_timer(25.0).timeout.connect(func() -> void:
		var o := wr.get_ref() as RigidBody3D
		if o != null:
			debris.erase(o)
			o.queue_free())
	Audio.play_at("crash_light", xf.origin, -4.0, randf_range(1.1, 1.4))

func _water_jet(p: Vector3) -> void:
	var g := GPUParticles3D.new()
	g.amount = 120
	g.lifetime = 1.2
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = 7.0
	pm.initial_velocity_max = 9.0
	pm.scale_min = 0.2
	pm.scale_max = 0.4
	g.process_material = pm
	var q := SphereMesh.new()
	q.radius = 0.08
	q.height = 0.16
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.8, 0.9, 1.0, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	g.draw_pass_1 = q
	add_child(g)
	g.global_position = p + Vector3(0, 0.5, 0)
	get_tree().create_timer(20.0).timeout.connect(g.queue_free)
