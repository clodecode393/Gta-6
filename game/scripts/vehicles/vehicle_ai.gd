class_name VehicleAI
extends RefCounted
## Dynamic AI driver for physics vehicles: road-graph navigation, pursuit, fleeing, racing, escorting.

enum Goal {GOTO, PURSUE, FLEE, RACE, FOLLOW, WANDER, STOP}

static var gen: WorldGen

var racer := false            # a racing driver (RaceAI)
var goal := Goal.WANDER
var target: Node3D
var target_pos := Vector3.ZERO
var path := PackedVector3Array()
var path_i := 0
var desired := 18.0
var aggressive := 0.5
var checkpoints: Array = []
var cp_index := 0
var laps_done := 0
var _repath := 0.0
var _stuck := 0.0
var _reverse := 0.0
var _avoid := 0.0           # seconds left of passing an obstacle on side _avoid_side
var _avoid_side := 0.0      # -1 left, +1 right (vehicle frame)
var _hold := 0.0            # after backing away from a car: wait so it can drive off (traffic yields to us too)
var _hold_next := 0.0
var _prog_pos := Vector3.INF # progress watchdog: where the car was when the 15 s window started
var _prog_t := 0.0
var _ghost: Vehicle = null   # last resort: the stuck-in-front car we may pass through for a few seconds
var _ghost_t := 0.0
var _ghosts: Array = []      # the same for every car standing around us when we are boxed in on all sides
var _way := INF              # the shortest way left to the goal so far, and for how long it has not got shorter
var _way_t := 0.0
var _way_tick := 0.0
var _way_to := Vector3.INF
var rescued := 0             # how often the car had to be put back on its lane (the tests ask)
var arrived := false
var lane_offset := 2.0
var ray: PhysicsRayQueryParameters3D

func set_goto(p: Vector3, speed := 18.0) -> void:
	goal = Goal.GOTO
	target_pos = p
	desired = speed
	_repath = 0.0
	arrived = false

func set_pursue(t: Node3D, speed := 40.0) -> void:
	goal = Goal.PURSUE
	target = t
	desired = speed
	_repath = 0.0

func set_flee(from: Node3D, speed := 35.0) -> void:
	goal = Goal.FLEE
	target = from
	desired = speed
	_repath = 0.0

func set_race(cps: Array, speed := 60.0) -> void:
	goal = Goal.RACE
	checkpoints = cps
	cp_index = 0
	desired = speed

func _plan(v: Vehicle, to: Vector3) -> void:
	# route() already starts at the junction ahead; skipping a junction that is merely "near"
	# (it used to be 25 m) sent the car diagonally through the corner building
	path = gen.route(v.global_position, to)
	path_i = 0
	if path.size() > 1 and v.global_position.distance_to(path[0]) < _pass_radius(v.global_position):
		path_i = 1

func _target_point(v: Vehicle) -> Vector3:
	var p := v.global_position
	match goal:
		Goal.PURSUE:
			if not is_instance_valid(target):
				return p
			var tp := target.global_position
			var tv := Vector3.ZERO
			if target is RigidBody3D:
				tv = (target as RigidBody3D).linear_velocity
			elif target is CharacterBody3D:
				tv = (target as CharacterBody3D).velocity
			if p.distance_to(tp) < 90.0:
				return tp + tv * clampf(p.distance_to(tp) / 30.0, 0.2, 1.2)
			if _repath <= 0.0:
				_repath = 2.5
				_plan(v, tp)
		Goal.FLEE:
			if _repath <= 0.0 or path_i >= path.size():
				_repath = 6.0
				var away := (p - (target.global_position if is_instance_valid(target) else p)).normalized()
				if away.length() < 0.1:
					away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
				_plan(v, p + away * 500.0 + Vector3(randf_range(-150, 150), 0, randf_range(-150, 150)))
		Goal.GOTO, Goal.FOLLOW:
			if goal == Goal.FOLLOW and is_instance_valid(target):
				target_pos = target.global_position - (-target.global_basis.z) * 12.0
			if p.distance_to(target_pos) < 40.0:
				return target_pos
			if _repath <= 0.0:
				_repath = 4.0 if goal == Goal.GOTO else 1.5
				_plan(v, target_pos)
		Goal.RACE:
			if checkpoints.is_empty():
				return p
			var cp: Vector3 = checkpoints[cp_index % checkpoints.size()]
			if p.distance_to(cp) < 16.0:
				cp_index += 1
			return checkpoints[cp_index % checkpoints.size()]
		Goal.WANDER:
			if path_i >= path.size():
				var n := gen.nearest_node(p)
				var es: Array = gen.node_edges[n] if n >= 0 else []
				var to := p + Vector3(randf_range(-300, 300), 0, randf_range(-300, 300))
				_plan(v, to)
		Goal.STOP:
			return p
	# follow path points (with lane offset to the right). A junction where the route turns is only
	# passed close to its centre: taking it early cut the corner straight into the corner building.
	while path_i < path.size() and p.distance_to(path[path_i]) < _pass_radius(p):
		path_i += 1
	if path_i >= path.size():
		if goal == Goal.GOTO:
			arrived = p.distance_to(target_pos) < 20.0
			return target_pos
		return p + (-v.global_basis.z) * 10.0
	var q := path[path_i]
	if goal != Goal.PURSUE:
		# keep to the right-hand lane, also on the way to the first point after a replan
		# (it drove on the centre line there and met the oncoming cars head-on)
		var d := q - (path[path_i - 1] if path_i > 0 else p)
		d.y = 0
		if d.length() > 1.0:
			d = d.normalized()
			q += Vector3(-d.z, 0, d.x) * lane_offset
	return q

## Mission cars must never sit for ever behind a car that will not move: after 15 s without 3 m of progress
## while blocked by a standing car, drive through it for a few seconds (a last resort against soft-locks).
func _watchdog(v: Vehicle, dt: float) -> void:
	if _ghost != null:
		_ghost_t -= dt
		# (not while it is still inside the other car: the two would be thrown apart)
		var near := false
		for g in _ghosts + [_ghost]:
			if is_instance_valid(g) and (g as Vehicle).global_position.distance_to(v.global_position) < 4.4:
				near = true
		if (_ghost_t <= 0.0 and (not near or _ghost_t < -15.0)) or not is_instance_valid(_ghost):
			if is_instance_valid(_ghost):
				v.remove_collision_exception_with(_ghost)
			_ghost = null
			for g in _ghosts:
				if is_instance_valid(g):
					v.remove_collision_exception_with(g)
			_ghosts.clear()
	_boxed_in(v, dt)
	if _prog_pos == Vector3.INF or v.global_position.distance_to(_prog_pos) > 3.0:
		_prog_pos = v.global_position
		_prog_t = 0.0
		return
	_prog_t += dt
	if _prog_t < (8.0 if goal == Goal.GOTO else 15.0) or arrived or goal == Goal.STOP or _ghost != null:
		return
	_prog_t = 0.0
	var fwd := -v.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(v.global_position + Vector3(0, 0.8, 0), v.global_position + Vector3(0, 0.8, 0) + fwd * 8.0, Layers.VEHICLE)
	q.exclude = [v.get_rid()]
	var hit := v.get_world_3d().direct_space_state.intersect_ray(q)
	var other := hit.get("collider") as Vehicle if not hit.is_empty() else null
	if other and other.driver == null and other.linear_velocity.length() < 1.0:
		_ghost = other
		_ghost_t = 6.0
		v.add_collision_exception_with(other)
		_reverse = 0.0
		_hold = 0.0

## A mission car can also be boxed in with a lamp post before it and a queue of cars behind it, or go back and forth
## at the same spot: it moves then, but gets no nearer. After 25 s of that it passes through the cars around it, and
## after 45 s (the player loses the mission otherwise) it is put back on its lane a little farther on.
func _boxed_in(v: Vehicle, dt: float) -> void:
	if goal != Goal.GOTO or arrived:
		_way = INF
		_way_t = 0.0
		return
	_way_t += dt
	_way_tick -= dt
	if _way_tick > 0.0:
		return
	_way_tick = 0.5
	var left := v.global_position.distance_to(target_pos)
	if path_i < path.size():
		left = v.global_position.distance_to(path[path_i])
		for k in range(path_i + 1, path.size()):
			left += path[k - 1].distance_to(path[k])
	if left < _way - 4.0 or _way_to.distance_to(target_pos) > 5.0:
		_way = left
		_way_to = target_pos
		_way_t = 0.0
		return
	if _way_t > 25.0 and _ghost == null:
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 7.0
		q.shape = ball
		q.transform.origin = v.global_position
		q.collision_mask = Layers.VEHICLE
		q.exclude = [v.get_rid()]
		for h in v.get_world_3d().direct_space_state.intersect_shape(q, 12):
			var o := h.get("collider") as Vehicle
			if o != null and o.driver == null and o.linear_velocity.length() < 1.0 and not _ghosts.has(o):
				_ghosts.append(o)
				v.add_collision_exception_with(o)
		if not _ghosts.is_empty():
			_ghost = _ghosts[0]
			_ghost_t = 6.0
	if _way_t > 45.0 and path_i < path.size() and _back_to_lane(v):
		_way_t = 0.0
		_way = INF

func _back_to_lane(v: Vehicle) -> bool:
	var to := path[path_i]
	var from := path[path_i - 1] if path_i > 0 else v.global_position
	var d := to - from
	d.y = 0.0
	if d.length() < 6.0:
		if path_i + 1 >= path.size():
			return false
		from = to
		to = path[path_i + 1]
		d = to - from
		d.y = 0.0
	var ln := d.length()
	if ln < 6.0:
		return false
	d /= ln
	var at := clampf((v.global_position - from).dot(d), 0.0, ln)
	for ahead: float in [8.0, 14.0, 20.0, 28.0, 36.0, 0.0]:
		if at + ahead > ln - 2.0:
			continue
		var p := from + d * (at + ahead) + Vector3(-d.z, 0.0, d.x) * lane_offset
		p.y = maxf(gen.height_at(p.x, p.z), lerpf(from.y, to.y, (at + ahead) / ln)) + 0.6
		var free := true
		for n in v.get_tree().get_nodes_in_group("vehicles"):
			if n != v and (n as Node3D).global_position.distance_to(p) < 6.0:
				free = false
		if not free:
			continue
		v.global_transform = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), p)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		_reverse = 0.0
		_hold = 0.0
		_avoid = 0.0
		_prog_pos = Vector3.INF
		rescued += 1
		return true
	return false

## which side of the car is free to drive past an obstacle ahead: -1 left, +1 right, 0 neither
func _free_side(v: Vehicle) -> float:
	var space := v.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PROP
	q.exclude = [v.get_rid()]
	var fwd := -v.global_basis.z
	var right := v.global_basis.x
	for side: float in [-1.0, 1.0]:
		var o := v.global_position + Vector3(0, 0.8, 0) + right * side * 3.6
		q.from = v.global_position + Vector3(0, 0.8, 0)
		q.to = o
		if not space.intersect_ray(q).is_empty():
			continue
		q.from = o
		q.to = o + fwd * 12.0
		if space.intersect_ray(q).is_empty():
			return side
	return 0.0

## stunt ramps stand in a lane of some avenues: AI drivers pass beside them instead of over them
func _ramp_dodge(v: Vehicle, q: Vector3) -> Vector3:
	if gen == null or gen.stunt_jumps.is_empty():
		return q
	var p := v.global_position
	var line := q - p
	line.y = 0.0
	var ll := line.length()
	if ll < 1.0:
		return q
	var fwd := line / ll
	var right := Vector3(-fwd.z, 0, fwd.x)
	for j in gen.stunt_jumps:
		var to: Vector3 = (j["pos"] as Vector3) - p
		to.y = 0.0
		var along := to.dot(fwd)
		if along < -5.0 or along > minf(ll, 40.0) + 6.0:
			continue
		var lat := to.dot(right)
		if absf(lat) < 3.6:
			# keep ~4.6 m of the ramp centre (ramp 4 m wide + half a car), on the side we are already on
			return p + fwd * maxf(along, 4.0) + right * (lat - 4.6 if lat >= 0.0 else lat + 4.6) + Vector3(0, q.y - p.y, 0)
	return q

## how much the route turns at path point i: 0 straight on, 1 = 90°, 2 = turning back
func _turn_at(i: int, p: Vector3) -> float:
	if i < 0 or i + 1 >= path.size():
		return 0.0
	var prev := path[i - 1] if i > 0 else p
	var d_in := path[i] - prev
	var d_out := path[i + 1] - path[i]
	d_in.y = 0.0
	d_out.y = 0.0
	if d_in.length() < 0.5 or d_out.length() < 0.5:
		return 0.0
	return 1.0 - d_in.normalized().dot(d_out.normalized())

func _pass_radius(p: Vector3) -> float:
	var r := lerpf(14.0, 5.0, clampf(_turn_at(path_i, p) * 1.5, 0.0, 1.0))
	# a right turn starts a little before the junction centre, or the car swings out into the oncoming lane
	if path_i + 1 < path.size() and _turn_at(path_i, p) > 0.5:
		var prev := path[path_i - 1] if path_i > 0 else p
		var d_in := path[path_i] - prev
		var d_out := path[path_i + 1] - path[path_i]
		if d_in.cross(d_out).y < 0.0:
			r = 8.0
	return r

func update(v: Vehicle, dt: float) -> void:
	_repath -= dt
	v.reverse_request = false
	if goal == Goal.STOP:
		v.throttle = 0.0
		v.brake = 1.0
		v.handbrake = true
		v.steer = 0.0
		return
	var tp := _ramp_dodge(v, _target_point(v))
	if _avoid > 0.0:
		# passing a car that blocks the lane: aim beside it
		_avoid -= dt
		tp += v.global_basis.x * _avoid_side * 3.8
	var local := v.to_local(tp)
	var ang := atan2(local.x, -local.z)
	var dist := Vector2(local.x, local.z).length()
	var want := desired
	if goal == Goal.GOTO and dist < 30.0 and path_i >= path.size():
		want = minf(want, dist * 0.6)
		if dist < 6.0:
			want = 0.0
	want *= clampf(1.0 - absf(ang) / 1.4, 0.3, 1.0)
	# slow down before a junction where the route turns
	if goal != Goal.RACE and path_i < path.size():
		var turn := _turn_at(path_i, v.global_position)
		if turn > 0.25:
			var dj := v.global_position.distance_to(path[path_i])
			if dj < 40.0:
				want = minf(want, lerpf(6.0, desired, clampf((dj - 8.0) / 32.0, 0.0, 1.0)) if turn < 1.4 else 5.0)
	if goal == Goal.PURSUE and is_instance_valid(target):
		var d2 := v.global_position.distance_to(target.global_position)
		if d2 < 12.0:
			want = maxf(want * 0.5, 8.0) if aggressive > 0.6 else 5.0
	# obstacle check straight ahead
	if ray == null:
		ray = PhysicsRayQueryParameters3D.new()
		ray.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PROP
	_watchdog(v, dt)
	var skip: Array[RID] = [v.get_rid()]
	if is_instance_valid(_ghost):
		skip.append(_ghost.get_rid())
	for g in _ghosts:
		if is_instance_valid(g):
			skip.append((g as Vehicle).get_rid())
	ray.exclude = skip
	# level look-ahead: a car pitched on a kerb or a bump must not take the road surface for a wall
	var fwd := -v.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	var look := clampf(absf(v.speed) * 1.2, 6.0, 35.0)
	ray.from = v.global_position + Vector3(0, 0.8, 0) + fwd * 2.5
	ray.to = ray.from + fwd.rotated(Vector3.UP, -clampf(ang, -0.5, 0.5)) * look
	var hit := v.get_world_3d().direct_space_state.intersect_ray(ray)
	var steer_bias := 0.0
	var blocked := false
	var blocked_by_car := false
	if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.7:
		hit = {}   # ground / ramp surface ahead, not an obstacle
	if not hit.is_empty():
		var hd: float = (hit["position"] as Vector3).distance_to(ray.from)
		var is_target: bool = goal == Goal.PURSUE and hit.get("collider") == target
		if not is_target:
			want = minf(want, hd * 0.5)
			steer_bias = 0.6 if local.x >= 0.0 else -0.6
			blocked = want < 1.0
			blocked_by_car = hit.get("collider") is Vehicle
			# a standing car ahead (broken down, wreck, parked in the lane): change lane early, on the move
			var other := hit.get("collider") as Vehicle
			if other and _avoid <= 0.0 and hd > 3.0 and other.linear_velocity.length() < 1.5 and other.mode != Vehicle.Mode.TRAFFIC:
				var side := _free_side(v)
				if side != 0.0:
					_avoid_side = side
					_avoid = 3.5
	var steer := clampf(ang * 2.0 + steer_bias, -1.0, 1.0)
	# stuck detection & reverse manoeuvre
	if _reverse > 0.0:
		_reverse -= dt
		v.throttle = 0.0
		v.brake = 1.0
		v.reverse_request = true
		v.handbrake = false   # left on from the stop before, it held the driven wheels: the car barely crept back
		v.steer = -steer
		if _reverse <= 0.0:
			_hold = _hold_next
			_hold_next = 0.0
		return
	if _hold > 0.0:
		# give way: a traffic car that stopped for us sees the way clear now and drives on
		_hold -= dt
		v.throttle = 0.0
		v.brake = 1.0
		v.steer = steer
		return
	# stuck: pushing without moving, or standing in front of a wall / corner it cannot steer around
	# (it used to brake there for ever): back up with the wheels turned the other way, then go on
	if absf(v.speed) < 1.0 and (v.throttle > 0.5 or (blocked and desired > 1.0 and not arrived)):
		_stuck += dt
		# a wall / corner: back up quickly; a car in the way may still drive off, so wait longer for it
		if _stuck > (1.8 if not blocked else (4.0 if blocked_by_car else 1.2)):
			_stuck = 0.0
			_reverse = 1.6
			_repath = 0.0
			# a car that does not move off: after backing up, pass it on the free side
			var side := _free_side(v)
			if side != 0.0:
				_avoid_side = side
				_avoid = 1.6 + 2.2 + 4.5
			if blocked_by_car:
				_hold_next = 2.2
	else:
		_stuck = 0.0
	v.steer = steer
	if want < 0.5:
		v.throttle = 0.0
		v.brake = 1.0
		v.handbrake = absf(v.speed) < 1.0
		return
	v.handbrake = false
	if v.speed < want - 1.0:
		# full throttle until close to the wanted speed (at 0.6 the cars levelled off well below it)
		v.throttle = 1.0 if want - v.speed > 1.5 else 0.7
		v.brake = 0.0
	elif v.speed > want + 3.0:
		v.throttle = 0.0
		v.brake = clampf((v.speed - want) / 8.0, 0.2, 1.0)
	else:
		v.throttle = 0.25
		v.brake = 0.0
	v.handbrake = absf(ang) > 1.2 and v.speed > 15.0 and aggressive > 0.6
