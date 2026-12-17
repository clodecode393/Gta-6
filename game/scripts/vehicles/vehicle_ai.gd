class_name VehicleAI
extends RefCounted
## Dynamic AI driver for physics vehicles: road-graph navigation, pursuit, fleeing, racing, escorting.

enum Goal {GOTO, PURSUE, FLEE, RACE, FOLLOW, WANDER, STOP}

static var gen: WorldGen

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
var _avoid := 0.0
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
	path = gen.route(v.global_position, to)
	path_i = 0
	if path.size() > 1 and v.global_position.distance_to(path[0]) < 25.0:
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
	# follow path points (with lane offset to the right)
	while path_i < path.size() and p.distance_to(path[path_i]) < 14.0:
		path_i += 1
	if path_i >= path.size():
		if goal == Goal.GOTO:
			arrived = p.distance_to(target_pos) < 20.0
			return target_pos
		return p + (-v.global_basis.z) * 10.0
	var q := path[path_i]
	if path_i > 0 and goal != Goal.PURSUE:
		var d := (q - path[path_i - 1])
		d.y = 0
		d = d.normalized()
		q += Vector3(-d.z, 0, d.x) * lane_offset
	return q

func update(v: Vehicle, dt: float) -> void:
	_repath -= dt
	v.reverse_request = false
	if goal == Goal.STOP:
		v.throttle = 0.0
		v.brake = 1.0
		v.handbrake = true
		v.steer = 0.0
		return
	var tp := _target_point(v)
	var local := v.to_local(tp)
	var ang := atan2(local.x, -local.z)
	var dist := Vector2(local.x, local.z).length()
	var want := desired
	if goal == Goal.GOTO and dist < 30.0 and path_i >= path.size():
		want = minf(want, dist * 0.6)
		if dist < 6.0:
			want = 0.0
	want *= clampf(1.0 - absf(ang) / 1.4, 0.3, 1.0)
	if goal == Goal.PURSUE and is_instance_valid(target):
		var d2 := v.global_position.distance_to(target.global_position)
		if d2 < 12.0:
			want = maxf(want * 0.5, 8.0) if aggressive > 0.6 else 5.0
	# obstacle check straight ahead
	if ray == null:
		ray = PhysicsRayQueryParameters3D.new()
		ray.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PROP
	ray.exclude = [v.get_rid()]
	var fwd := -v.global_basis.z
	var look := clampf(absf(v.speed) * 1.2, 6.0, 35.0)
	ray.from = v.global_position + Vector3(0, 0.8, 0) + fwd * 2.5
	ray.to = ray.from + fwd.rotated(Vector3.UP, -clampf(ang, -0.5, 0.5)) * look
	var hit := v.get_world_3d().direct_space_state.intersect_ray(ray)
	var steer_bias := 0.0
	if not hit.is_empty():
		var hd: float = (hit["position"] as Vector3).distance_to(ray.from)
		var is_target: bool = goal == Goal.PURSUE and hit.get("collider") == target
		if not is_target:
			want = minf(want, hd * 0.5)
			steer_bias = 0.6 if local.x >= 0.0 else -0.6
	var steer := clampf(ang * 2.0 + steer_bias, -1.0, 1.0)
	# stuck detection & reverse manoeuvre
	if _reverse > 0.0:
		_reverse -= dt
		v.throttle = 0.0
		v.brake = 1.0
		v.reverse_request = true
		v.steer = -steer
		return
	if v.throttle > 0.5 and absf(v.speed) < 1.0:
		_stuck += dt
		if _stuck > 1.8:
			_stuck = 0.0
			_reverse = 1.6
			_repath = 0.0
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
		v.throttle = 1.0 if want - v.speed > 4.0 else 0.6
		v.brake = 0.0
	elif v.speed > want + 3.0:
		v.throttle = 0.0
		v.brake = clampf((v.speed - want) / 8.0, 0.2, 1.0)
	else:
		v.throttle = 0.25
		v.brake = 0.0
	v.handbrake = absf(ang) > 1.2 and v.speed > 15.0 and aggressive > 0.6
