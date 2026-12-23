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
var dyn_obstacles: Array = [] # [pos, width, stands still?, speed] of player & dynamic vehicles
var walkers: Array = []          # those of them on foot
var blocks: Array = []       # [pos, width] of closed lanes (road works), kept by CityLife
var sirens: Array = []       # [pos, forward] of ambulances and patrols on a call: the others make way
var passing: Array = []      # cars that go round an obstacle on the wrong side of the road
var rush := 1.0              # share of the traffic that is out at this hour (CityLife)
var closed := false           # the streets belong to a race (RaceWorld)
var stream := 0.0            # +1: the morning stream runs to `centre`, -1: back home
var centre := Vector3.ZERO
var jam := 0.0               # how slow the traffic moves around here, 0..1
var police_ratio := 0.06
var _rng := RandomNumberGenerator.new()
var _tick := 0
var _obs_t := 0

func setup(g: WorldGen) -> void:
	gen = g
	add_to_group("traffic_manager")
	_rng.randomize()

func max_cars() -> int:
	if Isles.land(center) == OwnCity.ID:
		return roundi(Settings.car_count() * rush * OwnCity.crowd())      # (an empty city has empty streets)
	return maxi(4, roundi(Settings.car_count() * rush))

## abandoned cars near the player take the places of new ones: after a big crash the traffic does not keep pouring in
func _left_cars() -> int:
	var w := GameWorld.instance
	return maxi((w.spawner.loose.size() if w != null and w.spawner != null else 0) - 4, 0)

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
	if closed:
		while not cars.is_empty():
			_remove(cars.size() - 1, true)
		return
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = 0.25
		if cars.size() < max_cars() - _left_cars():
			_try_spawn()
	_tick += 1
	_obs_t -= 1
	if _obs_t <= 0:
		_obs_t = 3
		_collect_obstacles()
	if _tick % 30 == 0:
		_measure_jam()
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
			if int(c.get("hop", 0)) > 0:
				c["hop"] = int(c["hop"]) - 1         # (just put somewhere else: the physics learns of it a step later)
				_update_car(c, delta)
			elif d2 > (R + 60.0) * (R + 60.0):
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
	walkers.clear()
	sirens.clear()
	passing = passing.filter(func(c: Dictionary) -> bool: return float(c.get("pass", 0.0)) > 0.0 and is_instance_valid(c["v"]))
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		if p.vehicle:
			var sz: Vector3 = p.vehicle.data["size"]
			dyn_obstacles.append([p.vehicle.global_position, maxf(sz.x, 2.0), false, p.vehicle.linear_velocity.length()])
			if p.vehicle.siren_on:
				sirens.append([p.vehicle.global_position, -p.vehicle.global_basis.z])
		elif p.train_car == null:         # (a passenger is not in the way of his own bus)
			dyn_obstacles.append([p.global_position, 0.8, false, 0.0])
	for b in blocks:
		dyn_obstacles.append([b[0], b[1], true, 0.0])
	# people who are crossing the street
	if GameWorld.instance != null and GameWorld.instance.peds != null:
		for q in GameWorld.instance.peds.peds:
			if (q.state in [Ped.S.CROSS, Ped.S.FLEE, Ped.S.COWER, Ped.S.KNOCKED] or (q.state == Ped.S.GOTO and q.mission_tag != "")) \
					and q.global_position.distance_squared_to(center) < 160.0 * 160.0 and q.crossing():
				dyn_obstacles.append([q.global_position, 0.6, false, 1.0, q.street_vel()])
				walkers.append(dyn_obstacles.back())
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v.siren_on and v.driver == null and v.speed > 3.0:
			sirens.append([v.global_position, -v.global_basis.z])
		if (v.mode == Vehicle.Mode.DRIVEN or v.mode == Vehicle.Mode.WRECK or v.mode == Vehicle.Mode.PARKED) and v.driver == null:
			if v.global_position.distance_squared_to(center) < 300.0 * 300.0:
				var sz2: Vector3 = v.data["size"]
				var sp := 0.0 if v.mode == Vehicle.Mode.PARKED else v.linear_velocity.length()
				dyn_obstacles.append([v.global_position, maxf(sz2.x, 2.0), sp < 0.4, sp])

## how much slower than usual the cars around the player go
func _measure_jam() -> void:
	var n := 0
	var k := 0.0
	for c in cars:
		if c["turn"] or c["near"] == false:
			continue
		n += 1
		k += 1.0 - clampf(float(c["spd"]) / (float(gen.edges[int(c["e"])]["speed"]) * 0.8), 0.0, 1.0)
	jam = lerpf(jam, k / n if n > 2 else 0.0, 0.15)

func _refresh_candidates() -> void:
	candidates.clear()
	var R := radius()
	for e in gen.edges_here(center):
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
	if r < 0.03 + minf(Transit.robos().size() * 0.006, 0.12):
		return String((Transit.robos()[_rng.randi() % Transit.robos().size()] as Dictionary)["m"])     # (the player's robotaxis)
	if r < 0.06 and d in [WorldGen.D.PORT, WorldGen.D.RUSTSIDE, WorldGen.D.FARMLAND]:
		return ["hauler", "frost", "flatbed", "tanker", "longhaul"][_rng.randi() % 5]
	if _rng.randf() < 0.035:          # what the player's design studio sells
		var own := Atelier.met(["moto", "bus", "truck"], _rng.randf())
		if own != "":
			return own
	if r < 0.09:
		return "skat" if _rng.randf() < 0.6 else "chopper"
	match d:
		WorldGen.D.HILLS, WorldGen.D.BUSINESS, WorldGen.D.AURORA_CBD, WorldGen.D.SAPPHIRE_TOWN:
			return VehicleCatalog.TRAFFIC_RICH[_rng.randi() % VehicleCatalog.TRAFFIC_RICH.size()]
		WorldGen.D.RUSTSIDE, WorldGen.D.PORT, WorldGen.D.PALMA_TOWN, WorldGen.D.FUEGO_TOWN, WorldGen.D.ISLE_PALMA, WorldGen.D.ISLE_FUEGO:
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
		if stream != 0.0 and _rng.randf() < 0.55 * absf(stream):
			# in the morning most people drive to the centre, in the evening back home
			var nearer: int = ed["a"] if gen.nodes[ed["a"]].distance_squared_to(centre) < gen.nodes[ed["b"]].distance_squared_to(centre) else ed["b"]
			from = gen.edge_other(e, nearer) if stream > 0.0 else nearer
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
		var mdl := _pick_model(pos)
		_spawn(e, from, int(ed["lanes"]) - 1 if mdl == "bus" else lane, s, mdl)
		return

func _spawn(e: int, from: int, lane: int, s: float, model: String) -> Dictionary:
	var v := Vehicle.new()
	v.setup(model, VehicleCatalog.pick_color(model, _rng), VehicleCatalog.second_color(model))
	v.add_to_group("vehicles")
	v.npc_driver = true
	add_child(v)
	v.set_mode(Vehicle.Mode.TRAFFIC)
	var ed: Dictionary = gen.edges[e]
	var c := {"v": v, "e": e, "from": from, "lane": lane, "s": s, "spd": float(ed["speed"]) * 0.7, "turn": false,
		"pers": _rng.randf_range(0.8, 1.12), "len": (v.data["size"] as Vector3).z, "stuck": 0.0, "honked": false,
		"off": 0.0, "off_t": 0.0, "pass": 0.0, "near": true, "slew": 0.0}
	if model in ["bus", "ebus", "ebus_l", "eshuttle"]:
		c["bus"] = {"e": -1, "wait": 0.0}
	cars.append(c)
	_lane_add(c)
	_apply_pose(c, 0.016)
	return c

## a car that stood in the street (after an accident, a breakdown) joins the traffic from where it is
func adopt(v: Vehicle, e: int, from: int, lane: int) -> void:
	var ed: Dictionary = gen.edges[e]
	var dir := gen.edge_dir(e, from)
	var rel := v.global_position - gen.nodes[from]
	var right := Vector3(-dir.z, 0, dir.x)
	v.npc_driver = true
	v.set_mode(Vehicle.Mode.TRAFFIC)
	var c := {"v": v, "e": e, "from": from, "lane": lane, "s": clampf(rel.dot(dir), 5.0, float(ed["len"]) - 5.0), "spd": 0.0, "turn": false,
		"pers": _rng.randf_range(0.8, 1.0), "len": (v.data["size"] as Vector3).z, "stuck": 0.0, "honked": false,
		"off": rel.dot(right) - _lane_offset(ed, lane), "off_t": 0.0, "pass": 0.0, "near": true, "slew": 0.0}
	cars.append(c)
	_lane_add(c)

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
				c["next"] = _next_of(c, e, to_node)
			if not must_stop:
				# don't block the junction if the next lane entry is occupied
				var nkey := _key(int(c["next"]), to_node)
				for o2 in lanes.get(nkey, []):
					if float(o2["s"]) < gen.node_radius(to_node) + 8.0:
						must_stop = true
						break
			if must_stop:
				gap = minf(gap, dist_end - 0.5)
			c["red"] = must_stop
		else:
			c["red"] = false
		# somebody comes towards us on our side, going round an obstacle
		for q in passing:
			if int(q["e"]) == e and int(q["from"]) != int(c["from"]):
				var ahead2 := L - float(q["s"]) - s
				if ahead2 > -4.0 and ahead2 < 60.0:
					gap = minf(gap, maxf(ahead2 * 0.5 - 6.0, 0.0))
		if c.has("bus"):
			gap = minf(gap, _bus_stop(c, ed, s, L, dt) if not c.has("plan") else _plan_stop(c, s, L, dt))
	# player / dynamic obstacles ahead
	var fwd := -v.global_basis.z
	var block: Array = []
	var block_at := 1e6
	for ob in dyn_obstacles:
		var rel: Vector3 = (ob[0] as Vector3) - v.global_position
		var ahead := rel.dot(fwd)
		if ahead > 0.0 and ahead < 30.0:
			var side_at := rel.dot(v.global_basis.x)
			var lat := absf(side_at)
			if ob.size() > 4:
				# somebody on foot who will be in front of us by the time we get there
				var then := side_at + (ob[4] as Vector3).dot(v.global_basis.x) * clampf(ahead / maxf(spd, 3.0), 0.0, 3.0)
				lat = 0.0 if side_at * then < 0.0 else minf(lat, absf(then))
			if lat < 1.6 + float(ob[1]) * 0.5:
				var og := ahead - float(c["len"]) * 0.5 - float(ob[1]) * 0.5 - 1.5
				gap = minf(gap, og)
				if ahead < block_at:
					block_at = ahead
					block = ob
	if c["near"] and not walkers.is_empty():
		gap = minf(gap, _walker_gap(c, spd))
	var sliding := absf(float(c["off"]) - float(c["off_t"])) > 0.15
	if not block.is_empty() and not c["turn"] and not sliding and float(c["pass"]) <= 0.0 and c["near"]:
		# a wreck, a broken-down car, road works: change lanes or go round it; a car that merely stands (the
		# player's) only after a while, and nobody jumps a queue at the lights
		if bool(block[2]) or (float(block[3]) < 0.4 and float(c["stuck"]) > 5.0 and not c.get("red", false)):
			_go_round(c, ed, block_at)
			sliding = absf(float(c["off"]) - float(c["off_t"])) > 0.15
	if float(c["pass"]) > 0.0:
		c["pass"] = float(c["pass"]) - spd * dt
		if float(c["pass"]) <= 0.0 or c["turn"]:
			c["pass"] = 0.0
			c["off_t"] = 0.0
	elif not c["turn"]:
		# an ambulance with its siren on comes from behind: to the kerb and let it through
		var side := 0.0
		for sr in sirens:
			var rs: Vector3 = v.global_position - (sr[0] as Vector3)
			var along := rs.dot(sr[1])
			if along > 2.0 and along < 42.0 and (sr[1] as Vector3).dot(fwd) > 0.6 and absf(rs.dot(v.global_basis.x)) < 7.0:
				side = 1.1 if int(c["lane"]) == int(ed["lanes"]) - 1 else 0.4
				desired = minf(desired, 3.5)
				break
		c["off_t"] = side
	# speed control (IDM-like)
	var v_safe := sqrt(maxf(0.0, 2.0 * 6.0 * maxf(gap - 1.0, 0.0)))
	var target := minf(desired, v_safe)
	if sliding and gap > -0.5:
		target = maxf(target, 1.8)      # still behind the obstacle, creeping out of its line
	var off0 := float(c["off"])
	c["off"] = move_toward(off0, float(c["off_t"]), dt * clampf(spd * 0.4, 0.0, 2.6))
	c["slew"] = (float(c["off"]) - off0) / maxf(dt, 0.001)
	if spd < target:
		spd = minf(target, spd + 2.8 * dt)
	else:
		spd = maxf(target, spd - 8.0 * dt)
	spd = maxf(spd, 0.0)
	c["spd"] = spd
	# honk when stuck behind the player or a wreck (not in the queue at the lights)
	if spd < 0.3 and gap < 6.0 and not block.is_empty():
		c["stuck"] = float(c["stuck"]) + dt
		if float(c["stuck"]) > 4.0 and not c["honked"]:
			c["honked"] = true
			v.honk()
	else:
		c["stuck"] = 0.0
		c["honked"] = false
	_advance(c, spd * dt, dt)

## people crossing at the junction: a car that turns (or is about to) looks along its curve, not straight ahead
func _walker_gap(c: Dictionary, spd: float) -> float:
	var v: Vehicle = c["v"]
	var at := v.global_position
	var p0: Vector3
	var p1: Vector3
	var p2: Vector3
	var t0 := 0.0
	var before := 0.0          # still to go to the start of the curve
	if c["turn"]:
		p0 = c["p0"]
		p1 = c["p1"]
		p2 = c["p2"]
		t0 = float(c["t"])
	else:
		if not c.has("next"):
			return 1e6
		var e: int = c["e"]
		var ed: Dictionary = gen.edges[e]
		var node := gen.edge_other(e, int(c["from"]))
		before = float(ed["len"]) - gen.node_radius(node) - 0.5 - float(c["s"])
		if before > 14.0:
			return 1e6
		var nxt: int = c["next"]
		var ned: Dictionary = gen.edges[nxt]
		p0 = _pos_on(e, int(c["from"]), int(c["lane"]), float(c["s"]) + before)
		p2 = _pos_on(nxt, node, mini(int(c["lane"]), int(ned["lanes"]) - 1), gen.node_radius(node) + 0.5)
		var d1 := gen.edge_dir(e, int(c["from"]))
		p1 = p0 + d1 * maxf((p2 - p0).dot(d1), 0.0)
	var L := maxf(p0.distance_to(p1) + p1.distance_to(p2), 1.0)
	var out := (p2 - p1).normalized()
	var best := 1e6
	for w in walkers:
		var wp: Vector3 = w[0]
		if wp.distance_squared_to(at) > 32.0 * 32.0:
			continue
		var wv: Vector3 = w[4]
		for k in 9:
			# along the curve and 8 m beyond it (there is the crossing)
			var d := k * (L + 8.0) / 8.0
			var ahead := before + d - t0 * L
			if ahead < 0.0:
				continue
			var u := minf(d / L, 1.0)
			var q := p0.lerp(p1, u).lerp(p1.lerp(p2, u), u) + out * maxf(d - L, 0.0)
			var then := wp + wv * clampf(ahead / maxf(spd, 3.0), 0.0, 3.0)
			if _flat2(q, wp) < 4.8 or _flat2(q, then) < 4.8:
				best = minf(best, ahead - float(c["len"]) * 0.5 - 1.8)
				break
	return best

func _flat2(a: Vector3, b: Vector3) -> float:
	return (a.x - b.x) * (a.x - b.x) + (a.z - b.z) * (a.z - b.z)

## something stands in our lane: into the next lane when it is free there, else past it on the other side of
## the road when nobody comes
func _go_round(c: Dictionary, ed: Dictionary, ahead: float) -> void:
	var lanes_n := int(ed["lanes"])
	var lane := int(c["lane"])
	for nl in [lane - 1, lane + 1]:
		if nl >= 0 and nl < lanes_n and _lane_free(c, nl, ahead):
			c["off"] = float(c["off"]) + _lane_offset(ed, lane) - _lane_offset(ed, nl)
			c["off_t"] = 0.0
			c["lane"] = nl
			return
	if lane != 0 or (c.has("bus") and not (c.has("plan") and float(c["stuck"]) > 8.0)):
		return
	var e: int = c["e"]
	var to_node := gen.edge_other(e, int(c["from"]))
	var L: float = ed["len"]
	var need := ahead + float(c["len"]) + 7.0
	if float(c["s"]) + need > L - gen.node_radius(to_node) - 4.0:
		return
	for o in lanes.get(_key(e, to_node), []):
		var d := L - float(o["s"]) - float(c["s"])
		if d > -6.0 and d < need + 30.0:
			return
	if not _clear_at(c, -_lane_offset(ed, 0), ahead):
		return
	c["pass"] = need
	c["off_t"] = -2.0 * _lane_offset(ed, 0)
	passing.append(c)

func _lane_free(c: Dictionary, lane: int, ahead: float) -> bool:
	for o in lanes.get(_key(int(c["e"]), int(c["from"])), []):
		if o != c and int(o["lane"]) == lane:
			var d := float(o["s"]) - float(c["s"])
			if d > -13.0 and d < 9.0:
				return false
	return _clear_at(c, _lane_offset(gen.edges[int(c["e"])], lane), ahead)

## nothing stands at this distance from the middle of the road, from here to a little behind the obstacle
func _clear_at(c: Dictionary, side: float, ahead: float) -> bool:
	var base := _pos_on(int(c["e"]), int(c["from"]), 0, float(c["s"]))
	var dir := gen.edge_dir(int(c["e"]), int(c["from"]))
	var right := Vector3(-dir.z, 0, dir.x)
	base += right * (side - _lane_offset(gen.edges[int(c["e"])], 0))
	for ob in dyn_obstacles:
		var rel: Vector3 = (ob[0] as Vector3) - base
		var a := rel.dot(dir)
		if a > -3.0 and a < ahead + 9.0 and absf(rel.dot(right)) < 1.5 + float(ob[1]) * 0.5:
			return false
	return true

## the next street: by the plan of a bus line or an ordered car, or wherever it likes
func _next_of(c: Dictionary, e: int, node: int) -> int:
	if c.has("plan"):
		var es: Array = c["plan"]["edges"]
		var k := int(c["k"]) + 1
		if k < es.size() or bool(c["plan"].get("round", true)):
			var n := int(es[k % es.size()])
			if gen.live_edge(n) and n in gen.node_edges[node]:
				return n
		drop_plan(c)
	return _choose_next(e, node)

## from now on an ordinary car
func drop_plan(c: Dictionary) -> void:
	for key: String in ["plan", "bus", "k", "done", "wait"]:
		c.erase(key)

## the stops of a line (or the place where an ordered car is awaited)
func _plan_stop(c: Dictionary, s: float, L: float, dt: float) -> float:
	var at: Dictionary = c["plan"]["at"]
	if bool(c.get("done", false)) or not at.has(int(c["k"])):
		return 1e6
	var left := float((c["plan"].get("halt", {}) as Dictionary).get(int(c["k"]), L * 0.5)) - s
	if left < -5.0:
		return 1e6
	if left > 3.0 or float(c["spd"]) > 0.6:
		return maxf(left - 0.5, 0.0) + 1.0
	var st: StreetWorld = GameWorld.instance.streets if GameWorld.instance != null else null
	if float(c.get("wait", 0.0)) <= 0.0:
		c["wait"] = Transit.DWELL
		if st != null:
			st.on_stop(c, int(at[int(c["k"])]))
			if not c.has("plan"):
				return 1e6               # (the passenger is out, an ordinary car again)
	c["wait"] = float(c["wait"]) - dt
	if st != null and st.holds(c):
		c["wait"] = maxf(float(c["wait"]), 1.0)
	if float(c["wait"]) <= 0.0:
		c["done"] = true
		return 1e6
	return 0.0

## puts a car somewhere else along its plan (behind a black screen)
func jump(c: Dictionary, k: int, s: float) -> void:
	_lane_remove(c)
	c["k"] = k
	c["e"] = int(c["plan"]["edges"][k])
	c["from"] = int(c["plan"]["from"][k])
	c["lane"] = int(gen.edges[int(c["e"])]["lanes"]) - 1
	c["s"] = s
	c["turn"] = false
	c["done"] = false
	c["wait"] = 0.0
	c["spd"] = 6.0
	c["off"] = 0.0
	c["off_t"] = 0.0
	c["pass"] = 0.0
	c.erase("next")
	_lane_add(c)
	_apply_pose(c, 0.016)
	c["hop"] = 5
	var v: Vehicle = c["v"]
	PhysicsServer3D.body_set_state(v.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, v.global_transform)

## a city bus calls at the stops of its street: gap to the stop, 0 while people get on and off
func _bus_stop(c: Dictionary, ed: Dictionary, s: float, L: float, dt: float) -> float:
	var bus: Dictionary = c["bus"]
	var e: int = c["e"]
	if int(bus["e"]) == e or GameWorld.instance == null:
		return 1e6
	var st: Array = GameWorld.instance.streamer.bus_stops.get(e, [])
	if st.is_empty() or (float(st[1]) > 0.0) != (int(ed["a"]) == int(c["from"])) or s > L * 0.5 + 4.0:
		return 1e6
	var left := L * 0.5 - s
	if left > 3.0 or float(c["spd"]) > 0.6:
		return maxf(left - 0.5, 0.0) + 1.0
	if float(bus["wait"]) <= 0.0:
		bus["wait"] = 8.0
		if GameWorld.instance.life != null and GameWorld.instance.life.city != null:
			(GameWorld.instance.life.city as CityLife).bus_at_stop(c["v"], st[0])
	bus["wait"] = float(bus["wait"]) - dt
	if float(bus["wait"]) <= 0.0:
		bus["e"] = e
		return 1e6
	return 0.0

func _advance(c: Dictionary, ds: float, dt: float) -> void:
	if c["turn"]:
		var t: float = float(c["t"]) + ds / maxf(float(c["turn_len"]), 0.1)
		if t >= 1.0:
			c["turn"] = false
			_lane_remove(c)
			c["e"] = c["next"]
			c["from"] = c["node"]
			c.erase("next")
			if c.has("plan"):
				c["k"] = (int(c["k"]) + 1) % (c["plan"]["edges"] as Array).size()
				c["done"] = false
				c["wait"] = 0.0
			var ed: Dictionary = gen.edges[int(c["e"])]
			c["lane"] = int(ed["lanes"]) - 1 if c.has("bus") else mini(int(c["lane"]), int(ed["lanes"]) - 1)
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
				c["next"] = _next_of(c, e, to_node)
			_start_turn(c, to_node)
	_apply_pose(c, dt)

func _start_turn(c: Dictionary, node: int) -> void:
	var e: int = c["e"]
	var ed: Dictionary = gen.edges[e]
	var nxt: int = c["next"]
	var ned: Dictionary = gen.edges[nxt]
	var nl := int(ned["lanes"]) - 1 if c.has("bus") else mini(int(c["lane"]), int(ned["lanes"]) - 1)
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
	var off := float(c["off"])
	if absf(off) > 0.01:
		var rt := Vector3(-dir.z, 0, dir.x).normalized()
		pos += rt * off
		dir = (dir + rt * clampf(float(c["slew"]) / maxf(float(c["spd"]), 2.0), -0.3, 0.3)).normalized()
		if ind == 0 and float(c["pass"]) > 0.0:
			ind = -1
	var basis := Basis.looking_at(dir, Vector3.UP)
	v.traffic_pose(Transform3D(basis, pos), float(c["spd"]), float(c["spd"]) < 2.0 or c.get("braking", false), ind, bool(c.get("near", true)))
