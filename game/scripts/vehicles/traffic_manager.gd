class_name TrafficManager
extends Node3D
## Ambient traffic: pooled kinematic cars driving lanes of the road graph, obeying signals and keeping distance.
## Cars hit by the player become physics wrecks; carjacked cars become player vehicles.

var gen: WorldGen
var cars: Array = []         # AI state dictionaries
var lanes := {}              # key "e:dir" -> Array of states
var spawn_timer := 0.0
var candidates: Array = []   # edges near player
var _cand_timer := 0.0
var center := Vector3.ZERO
var dyn_obstacles: Array = [] # [pos, radius] of player & dynamic vehicles
var police_ratio := 0.06
var _rng := RandomNumberGenerator.new()
var _tick := 0
var _obs_t := 0

func setup(g: WorldGen) -> void:
	gen = g
	add_to_group("traffic_manager")
	_rng.randomize()

func max_cars() -> int:
	return Settings.car_count()

func radius() -> float:
	return 260.0 + Settings.car_count() * 4.0

func _lane_offset(ed: Dictionary, lane: int) -> float:
	match int(ed["type"]):
		WorldGen.RT.HIGHWAY: return 2.3 + lane * 3.5
		WorldGen.RT.COUNTRY: return 2.0
	return 1.75 + lane * 3.5

func _key(e: int, from: int) -> int:
	return e * 2 + (0 if int(gen.edges[e]["a"]) == from else 1)

func _edge_y(ed: Dictionary, p: Vector3) -> float:
	if ed["bridge"] or ed["tunnel"]:
		return WorldGen.CITY_Y + 0.03
	return gen.height_at(p.x, p.z) + 0.03

func _physics_process(delta: float) -> void:
	Signals.clock += delta
	_cand_timer -= delta
	if _cand_timer <= 0.0:
		_cand_timer = 1.5
		_refresh_candidates()
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = 0.25
		if cars.size() < max_cars():
			_try_spawn()
	_tick += 1
	_obs_t -= 1
	if _obs_t <= 0:
		_obs_t = 3
		_collect_obstacles()
	var R := radius()
	var i := cars.size() - 1
	while i >= 0:
		var c: Dictionary = cars[i]
		var cv: Variant = c["v"]
		if not is_instance_valid(cv) or (cv as Vehicle).mode != Vehicle.Mode.TRAFFIC:
			_remove(i, false)
		else:
			var v: Vehicle = cv
			var d2 := v.global_position.distance_squared_to(center)
			if d2 > (R + 60.0) * (R + 60.0):
				_remove(i, true)
			elif d2 > 160.0 * 160.0:
				# far cars: half update rate
				c["acc"] = float(c.get("acc", 0.0)) + delta
				if (_tick + i) % 2 == 0:
					c["near"] = false
					_update_car(c, float(c["acc"]))
					c["acc"] = 0.0
			else:
				c["near"] = true
				_update_car(c, delta)
		i -= 1

func _collect_obstacles() -> void:
	dyn_obstacles.clear()
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		if p.vehicle:
			var sz: Vector3 = p.vehicle.data["size"]
			dyn_obstacles.append([p.vehicle.global_position, maxf(sz.x, 2.0)])
		else:
			dyn_obstacles.append([p.global_position, 0.8])
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if (v.mode == Vehicle.Mode.DRIVEN or v.mode == Vehicle.Mode.WRECK or v.mode == Vehicle.Mode.PARKED) and v.driver == null:
			if v.global_position.distance_squared_to(center) < 300.0 * 300.0:
				var sz2: Vector3 = v.data["size"]
				dyn_obstacles.append([v.global_position, maxf(sz2.x, 2.0)])

func _refresh_candidates() -> void:
	candidates.clear()
	var R := radius()
	for e in gen.edges.size():
		if not gen.live_edge(e):
			continue
		var ed: Dictionary = gen.edges[e]
		var m := (gen.nodes[ed["a"]] + gen.nodes[ed["b"]]) * 0.5
		var d := Vector2(m.x - center.x, m.z - center.z).length()
		if d < R and d > 90.0:
			candidates.append(e)

func _pick_model(p: Vector3) -> String:
	var d := WorldGen.district_at(p.x, p.z)
	if _rng.randf() < police_ratio:
		return "police" if _rng.randf() < 0.75 else "police_suv"
	var r := _rng.randf()
	if r < 0.03:
		return "bus"
	if r < 0.06 and d in [WorldGen.D.PORT, WorldGen.D.RUSTSIDE, WorldGen.D.FARMLAND]:
		return "hauler"
	if r < 0.09:
		return "skat" if _rng.randf() < 0.6 else "chopper"
	match d:
		WorldGen.D.HILLS, WorldGen.D.BUSINESS:
			return VehicleCatalog.TRAFFIC_RICH[_rng.randi() % VehicleCatalog.TRAFFIC_RICH.size()]
		WorldGen.D.RUSTSIDE, WorldGen.D.PORT:
			return VehicleCatalog.TRAFFIC_POOR[_rng.randi() % VehicleCatalog.TRAFFIC_POOR.size()]
	return VehicleCatalog.TRAFFIC_COMMON[_rng.randi() % VehicleCatalog.TRAFFIC_COMMON.size()]

func _try_spawn() -> void:
	if candidates.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	for attempt in 4:
		var e: int = candidates[_rng.randi() % candidates.size()]
		var ed: Dictionary = gen.edges[e]
		if ed["tunnel"] and _rng.randf() < 0.5:
			continue
		var from: int = ed["a"] if _rng.randf() < 0.5 else ed["b"]
		var lane := _rng.randi() % int(ed["lanes"])
		var L: float = ed["len"]
		var r0 := gen.node_radius(from) + 2.0
		var s := _rng.randf_range(r0, maxf(r0, L - gen.node_radius(gen.edge_other(e, from)) - 8.0))
		var pos := _pos_on(e, from, lane, s)
		# avoid spawning in plain view nearby
		if cam and pos.distance_to(cam.global_position) < 160.0:
			var to := (pos - cam.global_position).normalized()
			if to.dot(-cam.global_basis.z) > 0.3:
				continue
		var key := _key(e, from)
		var blocked := pos.distance_squared_to(center) < 40.0 * 40.0
		for ob in dyn_obstacles:
			if (ob[0] as Vector3).distance_squared_to(pos) < 64.0:
				blocked = true   # somebody's parked or wrecked car stands there
				break
		for o in lanes.get(key, []):
			if int(o["lane"]) == lane and absf(float(o["s"]) - s) < 14.0:
				blocked = true
				break
		if blocked:
			continue
		_spawn(e, from, lane, s, _pick_model(pos))
		return

func _spawn(e: int, from: int, lane: int, s: float, model: String) -> Dictionary:
	var v := Vehicle.new()
	v.setup(model, VehicleCatalog.pick_color(model, _rng), Color(0.9, 0.9, 0.9))
	v.add_to_group("vehicles")
	v.npc_driver = true
	add_child(v)
	v.set_mode(Vehicle.Mode.TRAFFIC)
	var ed: Dictionary = gen.edges[e]
	var c := {"v": v, "e": e, "from": from, "lane": lane, "s": s, "spd": float(ed["speed"]) * 0.7, "turn": false,
		"pers": _rng.randf_range(0.8, 1.12), "len": (v.data["size"] as Vector3).z, "stuck": 0.0, "honked": false}
	cars.append(c)
	_lane_add(c)
	_apply_pose(c, 0.016)
	return c

func _lane_add(c: Dictionary) -> void:
	var key := _key(int(c["e"]), int(c["from"]))
	if not lanes.has(key):
		lanes[key] = []
	(lanes[key] as Array).append(c)

func _lane_remove(c: Dictionary) -> void:
	var key := _key(int(c["e"]), int(c["from"]))
	if lanes.has(key):
		(lanes[key] as Array).erase(c)

func _remove(i: int, free_car: bool) -> void:
	var c: Dictionary = cars[i]
	_lane_remove(c)
	cars.remove_at(i)
	var v: Variant = c["v"]
	if free_car and is_instance_valid(v):
		v.queue_free()

## releases a car from AI control (carjack, police activation, crash)
func release(v: Vehicle) -> void:
	for i in cars.size():
		if cars[i]["v"] == v:
			_remove(i, false)
			return

func on_car_knocked(v: Vehicle) -> void:
	release(v)

func _pos_on(e: int, from: int, lane: int, s: float) -> Vector3:
	var ed: Dictionary = gen.edges[e]
	var a := gen.nodes[from]
	var b := gen.nodes[gen.edge_other(e, from)]
	var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var right := Vector3(-dir.z, 0, dir.x)
	var p := Vector3(a.x, 0, a.z) + dir * s + right * _lane_offset(ed, lane)
	p.y = _edge_y(ed, p)
	return p

func _choose_next(e: int, node: int) -> int:
	var opts := []
	for e2 in gen.node_edges[node]:
		if e2 != e:
			opts.append(e2)
	if opts.is_empty():
		return e  # dead end: u-turn
	# prefer straight a bit
	var din := -gen.edge_dir(e, node)
	var best := -1
	var weights := []
	var total := 0.0
	for e3 in opts:
		var dout := gen.edge_dir(e3, node)
		var w := 2.0 if din.dot(dout) > 0.7 else 1.0
		weights.append(w)
		total += w
	var r := _rng.randf() * total
	for k in opts.size():
		r -= float(weights[k])
		if r <= 0.0:
			return opts[k]
	return opts[0]

func _update_car(c: Dictionary, dt: float) -> void:
	var v: Vehicle = c["v"]
	var e: int = c["e"]
	var ed: Dictionary = gen.edges[e]
	var spd: float = c["spd"]
	var desired: float = float(ed["speed"]) * float(c["pers"])
	if v.is_police:
		desired *= 1.05
	var gap := 1e6
	if c["turn"]:
		desired = minf(desired, 8.0 if float(c["turn_sharp"]) > 0.5 else desired)
	else:
		var s: float = c["s"]
		var to_node := gen.edge_other(e, int(c["from"]))
		var L: float = ed["len"]
		var s_end := L - gen.node_radius(to_node) - 1.0
		# leader in lane
		for o in lanes.get(_key(e, int(c["from"])), []):
			if o != c and int(o["lane"]) == int(c["lane"]) and not o["turn"]:
				var ds := float(o["s"]) - s
				if ds > 0.0 and ds < gap:
					gap = ds - (float(o["len"]) + float(c["len"])) * 0.5 - 2.0
		# traffic light / junction entry
		var dist_end := s_end - s
		if dist_end < 40.0:
			var must_stop := false
			if gen.node_signal[to_node] == 1:
				var st := Signals.state(to_node, Signals.axis_of(gen.edge_dir(e, int(c["from"]))))
				if st == 0.0 or (st == 0.5 and dist_end > spd * 1.2):
					must_stop = true
			if not c.has("next"):
				c["next"] = _choose_next(e, to_node)
			if not must_stop:
				# don't block the junction if the next lane entry is occupied
				var nkey := _key(int(c["next"]), to_node)
				for o2 in lanes.get(nkey, []):
					if float(o2["s"]) < gen.node_radius(to_node) + 8.0:
						must_stop = true
						break
			if must_stop:
				gap = minf(gap, dist_end - 0.5)
	# player / dynamic obstacles ahead
	var fwd := -v.global_basis.z
	for ob in dyn_obstacles:
		var rel: Vector3 = (ob[0] as Vector3) - v.global_position
		var ahead := rel.dot(fwd)
		if ahead > 0.0 and ahead < 30.0:
			var lat := absf(rel.dot(v.global_basis.x))
			if lat < 1.6 + float(ob[1]) * 0.5:
				gap = minf(gap, ahead - float(c["len"]) * 0.5 - float(ob[1]) * 0.5 - 1.5)
	# speed control (IDM-like)
	var v_safe := sqrt(maxf(0.0, 2.0 * 6.0 * maxf(gap - 1.0, 0.0)))
	var target := minf(desired, v_safe)
	if spd < target:
		spd = minf(target, spd + 2.8 * dt)
	else:
		spd = maxf(target, spd - 8.0 * dt)
	spd = maxf(spd, 0.0)
	c["spd"] = spd
	# honk when stuck behind the player
	if spd < 0.3 and gap < 6.0 and gap < 1e5:
		c["stuck"] = float(c["stuck"]) + dt
		if float(c["stuck"]) > 4.0 and not c["honked"]:
			c["honked"] = true
			v.honk()
	else:
		c["stuck"] = 0.0
		c["honked"] = false
	_advance(c, spd * dt, dt)

func _advance(c: Dictionary, ds: float, dt: float) -> void:
	if c["turn"]:
		var t: float = float(c["t"]) + ds / maxf(float(c["turn_len"]), 0.1)
		if t >= 1.0:
			c["turn"] = false
			_lane_remove(c)
			c["e"] = c["next"]
			c["from"] = c["node"]
			c.erase("next")
			var ed: Dictionary = gen.edges[int(c["e"])]
			c["lane"] = mini(int(c["lane"]), int(ed["lanes"]) - 1)
			c["s"] = gen.node_radius(int(c["from"])) + 0.5
			_lane_add(c)
		else:
			c["t"] = t
	else:
		var e: int = c["e"]
		var ed2: Dictionary = gen.edges[e]
		var to_node := gen.edge_other(e, int(c["from"]))
		var s_end: float = float(ed2["len"]) - gen.node_radius(to_node) - 0.5
		c["s"] = float(c["s"]) + ds
		if float(c["s"]) >= s_end:
			if not c.has("next"):
				c["next"] = _choose_next(e, to_node)
			_start_turn(c, to_node)
	_apply_pose(c, dt)

func _start_turn(c: Dictionary, node: int) -> void:
	var e: int = c["e"]
	var ed: Dictionary = gen.edges[e]
	var nxt: int = c["next"]
	var ned: Dictionary = gen.edges[nxt]
	var nl := mini(int(c["lane"]), int(ned["lanes"]) - 1)
	var p0 := _pos_on(e, int(c["from"]), int(c["lane"]), float(ed["len"]) - gen.node_radius(node) - 0.5)
	var p2 := _pos_on(nxt, node, nl, gen.node_radius(node) + 0.5)
	if nxt == e:
		p2 = _pos_on(e, node, 0, gen.node_radius(node) + 0.5)
	var d1 := gen.edge_dir(e, int(c["from"]))
	var d2 := gen.edge_dir(nxt, node)
	var p1 := (p0 + p2) * 0.5
	var cr := d1.x * d2.z - d1.z * d2.x
	if absf(cr) > 0.1:
		var diff := p2 - p0
		var t := (diff.x * d2.z - diff.z * d2.x) / cr
		p1 = p0 + d1 * t
	c["p0"] = p0
	c["p1"] = p1
	c["p2"] = p2
	c["turn_len"] = p0.distance_to(p1) + p1.distance_to(p2)
	c["t"] = 0.0
	c["turn"] = true
	c["node"] = node
	c["turn_sharp"] = 1.0 if d1.dot(d2) < 0.7 else 0.0
	c["ind"] = 0 if absf(cr) < 0.3 else (1 if cr > 0.0 else -1)

func _apply_pose(c: Dictionary, dt: float) -> void:
	var v: Vehicle = c["v"]
	var pos: Vector3
	var dir: Vector3
	var ind := 0
	if c["turn"]:
		var t: float = c["t"]
		var p0: Vector3 = c["p0"]
		var p1: Vector3 = c["p1"]
		var p2: Vector3 = c["p2"]
		pos = p0.lerp(p1, t).lerp(p1.lerp(p2, t), t)
		dir = (p1 - p0).lerp(p2 - p1, t).normalized()
		ind = int(c["ind"])
	else:
		pos = _pos_on(int(c["e"]), int(c["from"]), int(c["lane"]), float(c["s"]))
		var to_node := gen.edge_other(int(c["e"]), int(c["from"]))
		dir = gen.edge_dir(int(c["e"]), int(c["from"]))
		var ed: Dictionary = gen.edges[int(c["e"])]
		if float(ed["len"]) - float(c["s"]) < 30.0 and c.has("next"):
			var d2 := gen.edge_dir(int(c["next"]), to_node)
			var cr := dir.x * d2.z - dir.z * d2.x
			ind = 0 if absf(cr) < 0.3 else (1 if cr > 0.0 else -1)
		# follow slopes
		var ahead := pos + dir * 2.0
		ahead.y = _edge_y(ed, ahead)
		dir = (ahead - pos).normalized()
	if dir.length() < 0.5:
		dir = -v.global_basis.z
	var basis := Basis.looking_at(dir, Vector3.UP)
	v.traffic_pose(Transform3D(basis, pos), float(c["spd"]), float(c["spd"]) < 2.0 or c.get("braking", false), ind, bool(c.get("near", true)))
