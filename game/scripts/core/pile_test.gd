extends "res://scripts/core/town_test.gd"
## A crash on a crossing with the player beside it: the cars must not heap up. --autotest=pile_…

func _groups() -> Array:
	return [mode]

func _count(c: Vector3, r := 45.0) -> int:
	var n := 0
	for q in get_tree().get_nodes_in_group("vehicles"):
		var v := q as Vehicle
		if v != null and not v.is_queued_for_deletion() and v.mode != Vehicle.Mode.TRAFFIC and v.driver == null and v.global_position.distance_to(c) < r:
			n += 1
	return n

func _crossing(near: Vector3) -> int:
	var g := w.gen
	var best := -1
	for n in g.home_nodes:
		if g.node_signal[n] == 1 and (best < 0 or g.nodes[n].distance_to(near) < g.nodes[best].distance_to(near)):
			best = n
	return best

## a car that was left standing across the lanes at a bridge over the river
func _bridge(model: String, yaw: float, n := 1) -> void:
	(w.life.city as CityLife).events.paused = true
	Game.time_hours = 17.0
	var g := w.gen
	var e := -1
	for i in g.home_edges:
		if g.live_edge(i) and bool(g.edges[i]["bridge"]) and float(g.edges[i]["len"]) < 200.0 and int(g.edges[i]["type"]) == WorldGen.RT.AVENUE:
			e = i
			break
	var a := g.nodes[g.edges[e]["a"]]
	var d := g.edge_dir(e, int(g.edges[e]["a"]))
	var r := Vector3(-d.z, 0, d.x)
	var c := a + d * 14.0
	print("LINE bridge ", e, " ", g.edges[e]["name"], " ", a, " ", d)
	var out := a - d * 14.0 + r * 14.0
	w.teleport(out + Vector3(0, 0.5, 0), 0.0)
	await _secs(2.0)
	for k in n:
		var v := w.spawner.spawn(model, c + r * (3.0 - k * 5.0) + Vector3(0, 0.5, 0), atan2(-d.x, -d.z) + yaw, Vehicle.Mode.DRIVEN)
		w.spawner.track_loose(v)
	var l := []
	for t in 24:
		for s in 15:
			await _secs(1.0)
			w.player.global_position = out + Vector3(0, 0.5, 0)
			Game.set_health(Game.max_health, 0.0)
		l.append(_count(c, 60.0))
	print("LINE %s %.1f: left cars every 15 s: %s, traffic %d, loose %d" % [model, yaw, l, w.traffic.cars.size(), w.spawner.loose.size()])
	_check("no_heap", int(l.max()) <= 14, str(l.max()))

func _pile_two() -> void:
	await _bridge("mirado", 1.4)

func _pile_three() -> void:
	await _bridge("hauler", 1.0)

func _pile_four() -> void:
	await _bridge("mirado", 0.5, 3)

func _pile_crash() -> void:
	(w.life.city as CityLife).events.paused = true
	Settings.data["traffic_density"] = Settings.data.get("traffic_density", 1.0)
	var worst := 0
	for at: Vector3 in [{"pile_crash": Vector3(600, 4, 0), "pile_two": Vector3(-1200, 4, 360), "pile_three": Vector3(1200, 4, 600), "pile_four": Vector3(0, 4, -1000)}[mode]]:
		Game.time_hours = 17.0
		var c := w.gen.nodes[_crossing(at)]
		w.teleport(c + Vector3(16, 0.5, 16), 0.8)
		await _secs(3.0)
		for k in 5:
			var v := w.spawner.spawn("mirado", c + Vector3((k % 3) * 5.0 - 5.0, 0.6, (k / 3) * 6.0 - 3.0), k * 1.3, Vehicle.Mode.WRECK)
			w.spawner.track_loose(v)
		var l := []
		var knocked := 0
		for t in 20:
			for s in 15:
				await _secs(1.0)
				w.player.global_position = c + Vector3(16, 0.5, 16)
				Game.set_health(Game.max_health, 0.0)
			l.append(_count(c))
		print("LINE crossing %s: broken-down cars every 15 s: %s, traffic %d, loose %d, bodies %d" % [c, l, w.traffic.cars.size(), w.spawner.loose.size(), get_tree().get_nodes_in_group("vehicles").size()])
		worst = maxi(worst, int(l.max()))
	_check("no_heap", worst <= 14, str(worst))

## parked cars at the kerb are rammed where there are fewer parking places than the game wants cars (the edge of the town, a
## bridge): do new ones appear inside the old ones again and again?
func _pile_kerb() -> void:
	(w.life.city as CityLife).events.paused = true
	Game.time_hours = 2.6
	w.teleport(w.gen.nodes[_crossing(Vector3(-1200, 4, 360))] + Vector3(16, 0.5, 16), 0.0)
	await _secs(4.0)
	var p0 := w.player.global_position
	var near := w.streamer.parking_slots_near(p0, 75.0).filter(func(s: Array) -> bool: return (s[0] as Vector3).distance_to(p0) > 40.0)
	near.sort_custom(func(x: Array, y: Array) -> bool: return (x[0] as Vector3).x + (x[0] as Vector3).z * 1.7 < (y[0] as Vector3).x + (y[0] as Vector3).z * 1.7)
	var c: Vector3 = near[near.size() / 2][0]
	near.sort_custom(func(x: Array, y: Array) -> bool: return (x[0] as Vector3).distance_to(c) < (y[0] as Vector3).distance_to(c))
	near = near.slice(0, 6)
	w.gen.parking_spots.clear()
	for v0 in w.spawner.parked.values():
		if is_instance_valid(v0):
			(v0 as Node).queue_free()
	w.spawner.parked.clear()
	var to := c - p0
	var l := []
	for t in 30:
		for s in 5:
			for k in w.streamer.parking:
				w.streamer.parking[k] = []
			w.streamer.parking[w.gen.chunk_of(c.x, c.z)] = near
			await _secs(1.0)
			w.player.global_position = p0
			w.player.yaw = atan2(to.x, to.z)              # (looks the other way)
			Game.set_health(Game.max_health, 0.0)
		if t == 2:          # three cars crash there
			for k2 in 3:
				var v := w.spawner.spawn("mirado", c + Vector3(k2 * 1.5 - 1.5, 0.8 + k2 * 1.6, k2 * 2.0 - 2.0), k2 * 1.1, Vehicle.Mode.WRECK)
				v.linear_velocity = Vector3(5, 0, 3)
				w.spawner.track_loose(v)
		l.append(_count(c))
		print("AT %d s: %d cars, %d ms" % [t * 5, l.back(), Time.get_ticks_msec()])
	print("LINE kerb %s: every 5 s: %s, loose %d" % [c, l, w.spawner.loose.size()])
	_check("no_heap", int(l.max()) <= 14, str(l.max()))

## a big crash in the middle of a crossing (cars thrown about by a blast): does the traffic drive into it and make it grow?
func _blast(near: Vector3, n: int) -> void:
	(w.life.city as CityLife).events.paused = true
	Game.time_hours = 17.0
	var c := w.gen.nodes[_crossing(near)]
	w.teleport(c + Vector3(20, 0.5, 20), 0.8)
	await _secs(4.0)
	for k in n:
		var v := w.spawner.spawn(["mirado", "bison", "taxi"][k % 3], c + Vector3(cos(k * 2.4) * (2.0 + k * 0.6), 0.8 + (k / 4) * 1.5, sin(k * 2.4) * (2.0 + k * 0.6)), k * 1.3, Vehicle.Mode.WRECK)
		v.linear_velocity = Vector3(cos(k * 2.4), 0.3, sin(k * 2.4)) * 5.0
		w.spawner.track_loose(v)
	var l := []
	var bodies := []
	for t in 16:
		for s in 15:
			await _secs(1.0)
			w.player.global_position = c + Vector3(20, 0.5, 20)
			Game.set_health(Game.max_health, 0.0)
		l.append(_count(c, 60.0))
		bodies.append(get_tree().get_nodes_in_group("vehicles").size())
	print("LINE blast at %s with %d: left cars every 15 s: %s, all %s, loose %d" % [c, n, l, bodies, w.spawner.loose.size()])
	_check("no_heap", int(l.max()) <= n + 8 and int(l.back()) <= 20, "%s" % [l])

func _pile_blast() -> void:
	await _blast(Vector3(-960, 4, 0), 12)

func _pile_blast2() -> void:
	await _blast(Vector3(2160, 4, 0), 12)

func _pile_blast3() -> void:
	await _blast(Vector3(600, 4, -240), 20)

## the player's own things stay: a car he left, a called car, his bought car, a mission's car
func _pile_keep() -> void:
	(w.life.city as CityLife).events.paused = true
	Settings.set_value("traffic_density", 0)
	var c := w.gen.nodes[_crossing(Vector3(600, 4, 480))]
	w.teleport(c + Vector3(20, 0.5, 20), 0.8)
	await _secs(3.0)
	var mine := w.spawner.spawn("bison", c + Vector3(26, 0.6, 26), 0.0, Vehicle.Mode.DRIVEN)
	await _enter(mine)
	await _secs(1.0)
	w.player.exit_vehicle(true)
	var job := w.spawner.spawn("taxi", c + Vector3(34, 0.6, 26), 0.0, Vehicle.Mode.PARKED)
	job.set_meta("mission", "test")
	for k in 40:
		var v := w.spawner.spawn("mirado", c + Vector3((k % 8) * 5.0 - 18.0, 0.8 + (k / 24) * 1.7, (k / 8) * 6.0 - 40.0), 0.0, Vehicle.Mode.PARKED)
		v.knock(Vector3(2, 0, 0), mine)
	await _secs(12.0)
	_check("left_car_stays", is_instance_valid(mine), "")
	_check("mission_car_stays", is_instance_valid(job), "")
	_check("thinned", w.spawner.loose.size() <= w.spawner.most_loose() + 3, "%d, at most %d" % [w.spawner.loose.size(), w.spawner.most_loose()])
	job.queue_free()
