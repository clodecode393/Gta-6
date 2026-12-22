class_name Ped
extends AnimatableBody3D
## A pedestrian (or police officer on foot). Logic is driven by PedManager/PoliceManager at LOD-dependent rates.

enum S {WALK, WAIT_CROSS, CROSS, IDLE, CHAT, FLEE, COWER, DEAD, KNOCKED, FIGHT, CALL, TALK, GOTO, HANDS_UP, BEACH, COP_CHASE, COP_SHOOT, VANISH}

var body: Humanoid
var look := {}
var female := false
var state := S.WALK
var cell := {}
var rect := Rect2()
var t := 0.0
var dir := 1.0
var speed := 1.3
var timer := 0.0
var health := 100.0
var threat := Vector3.ZERO
var target := Vector3.ZERO
var cross_to := {}
var partner: Ped = null
var vel := Vector3.ZERO
var cop := false
var armed := false
var fire_cd := 0.0
var bust_t := 0.0
var umbrella: MeshInstance3D
var _dt_acc := 0.0
var gen: WorldGen
var mgr: Node
var y_off := 0.15
var floor_y := NAN                # the level floor he walks on (a showroom, a hall) instead of the ground
var last_bark := 0.0
var flee_from_player := false
var crime_reported := false
var mission_tag := ""
var face_dir := Vector3.FORWARD
var route: Array = []            # S.GOTO: what comes after `target`: [pos, crossing node or -1, street axis]
var door := Vector3.INF        # the doorway he has just come out of
var _off := Vector3.ZERO         # a step aside from his line, to let the player pass
var _held := 0.0                 # how long the player has been standing in his way
var goes_in := false             # at the end of the way he goes through a door (and is gone)
var _light := []                 # waiting for the green man before the next stretch

func _init() -> void:
	sync_to_physics = false
	collision_layer = Layers.PED
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.88
	add_child(cs)
	body = Humanoid.new()
	body.rotation.y = 0.0  # mesh faces -Z like the parent node
	add_child(body)
	body.mesh_instance.visibility_range_end = 120.0
	body.mesh_instance.visibility_range_end_margin = 10.0
	add_to_group("peds")
	add_to_group("damageable")

func setup(l: Dictionary) -> void:
	# pooled peds: nothing of the previous life stays (a cheat enemy, a patient, somebody waiting for a bus)
	for m in get_meta_list():
		if m == &"gun_ba" and is_instance_valid(get_meta(m)):
			(get_meta(m) as Node).queue_free()
		remove_meta(m)
	cell = {}
	rect = Rect2()
	_detour = Vector3.INF
	look = l
	female = String(l.get("body", "m")) == "f"
	body.set_look(l)
	health = 100.0
	vel = Vector3.ZERO
	body.rotation = Vector3.ZERO
	body.position = Vector3.ZERO
	partner = null
	crime_reported = false
	flee_from_player = false
	route = []
	goes_in = false
	door = Vector3.INF
	_off = Vector3.ZERO
	_held = 0.0
	_light = []
	floor_y = NAN
	set_umbrella(false)
	collision_layer = Layers.PED
	visible = true

func set_umbrella(on: bool) -> void:
	if on and umbrella == null:
		var ba := BoneAttachment3D.new()
		ba.bone_name = "hand_l"
		body.skeleton.add_child(ba)
		umbrella = MeshInstance3D.new()
		umbrella.mesh = PropLib.mesh("umbrella")
		umbrella.material_override = PropLib.material("umbrella")
		umbrella.scale = Vector3(0.55, 0.45, 0.55)
		umbrella.position = Vector3(0, -0.05, 0)
		ba.add_child(umbrella)
	if umbrella:
		umbrella.visible = on

func set_cop(on: bool) -> void:
	cop = on
	armed = on
	if on:
		var l := look.duplicate()
		l["shirt"] = Color(0.12, 0.16, 0.32)
		l["pants"] = Color(0.08, 0.09, 0.15)
		l["hat"] = true
		l["hat_color"] = Color(0.08, 0.09, 0.15)
		l["sleeves"] = 1
		l["legs"] = 1
		l["shoes"] = Color(0.05, 0.05, 0.05)
		body.set_look(l)

func walk_point(tt: float) -> Vector3:
	var w := rect.size.x
	var h := rect.size.y
	var per := 2.0 * (w + h)
	tt = fposmod(tt, per)
	var p: Vector2
	if tt < w:
		p = rect.position + Vector2(tt, 0)
	elif tt < w + h:
		p = Vector2(rect.end.x, rect.position.y + (tt - w))
	elif tt < 2.0 * w + h:
		p = Vector2(rect.end.x - (tt - w - h), rect.end.y)
	else:
		p = Vector2(rect.position.x, rect.end.y - (tt - 2.0 * w - h))
	if gen and not gen.metro.is_empty():
		p = gen.metro_detour(p)
	return Vector3(p.x, ground_y(p.x, p.y), p.y)

## on the roadway now (off his block's pavement)?
func crossing() -> bool:
	if state == S.CROSS:
		return true
	var k := Vector2i(floori(global_position.x / WorldGen.GRID), floori(global_position.z / WorldGen.GRID))
	return gen.cells.has(k) and not (gen.cells[k]["slab"] as Rect2).has_point(Vector2(global_position.x, global_position.z))

## where he is heading in the street, m/s (the cars look ahead)
func street_vel() -> Vector3:
	var to := Vector3.ZERO
	var k := speed
	match state:
		S.CROSS:
			to = (cross_to["pos"] as Vector3) - global_position
			k = speed * 1.15
		S.GOTO, S.VANISH:
			to = target - global_position
		S.FLEE:
			to = global_position - threat
			k = 5.0
	to.y = 0.0
	return to.normalized() * k

func ground_y(x: float, z: float) -> float:
	if not is_nan(floor_y):
		return floor_y
	if not cell.is_empty() and not bool(cell.get("sloped", false)):
		return float(cell["y"]) + y_off
	return gen.surface_at(x, z) + y_off

func perimeter() -> float:
	return 2.0 * (rect.size.x + rect.size.y)

func corner_t(k: int) -> float:
	return [0.0, rect.size.x, rect.size.x + rect.size.y, 2.0 * rect.size.x + rect.size.y][k]

func near_corner() -> int:
	for k in 4:
		var d := fposmod(t - corner_t(k), perimeter())
		if d < 0.6 or perimeter() - d < 0.6:
			return k
	return -1

var _detour := Vector3.INF   # corner of a building being walked around on the way to the move_to goal
var _detour_t := 0.0
var _detour_r := 0.9              # how near to the corner is near enough
var _detour_goal := Vector3.INF

func move_to(p: Vector3, spd: float, dt: float) -> bool:
	var goal := p
	if _detour != Vector3.INF and _detour_goal.distance_to(p) > 8.0:
		_detour = Vector3.INF   # the goal moved elsewhere (a new target, the player ran off): plan afresh
	if _detour != Vector3.INF:
		_detour_t -= dt
		var dd := Vector2(_detour.x - global_position.x, _detour.z - global_position.z).length()
		if _detour_t <= 0.0 or dd < _detour_r:
			_detour = Vector3.INF
		else:
			goal = _detour
	var d := goal - global_position
	d.y = 0
	var dist := d.length()
	if dist < 0.3:
		if goal != p:
			_detour = Vector3.INF
			return false
		return true
	var step := minf(spd * dt, dist)
	var dirn := _clear_dir(d / dist, step, p)
	if dirn == Vector3.ZERO:
		_face(d, clampf(dt * 10.0, 0.1, 1.0))
		return false   # boxed in: wait rather than walk into the wall
	var np := global_position + dirn * step
	if not is_nan(floor_y):
		np.y = move_toward(np.y, floor_y, dt * 1.5)
	elif has_meta("ray_floor"):
		# on a pier, a deck or a platform: the floor under the feet, not the ground far below; where there
		# is none (the edge) the ped stays put
		var fy := _floor_under(np)
		if is_nan(fy):
			_face(d, clampf(dt * 10.0, 0.1, 1.0))
			return false
		np.y = fy
	else:
		np.y = gen.surface_at(np.x, np.z) + y_off if cell.is_empty() or bool(cell.get("sloped", true)) else ground_y(np.x, np.z)
	_face(d, clampf(dt * 10.0, 0.1, 1.0))
	global_position = np
	return false

static var _floor_q: PhysicsRayQueryParameters3D
func _floor_under(p: Vector3) -> float:
	if _floor_q == null:
		_floor_q = PhysicsRayQueryParameters3D.new()
		_floor_q.collision_mask = Layers.WORLD | Layers.PROP
	_floor_q.from = p + Vector3(0, 1.0, 0)
	_floor_q.to = p - Vector3(0, 1.6, 0)
	var h := get_world_3d().direct_space_state.intersect_ray(_floor_q)
	return NAN if h.is_empty() else (h["position"] as Vector3).y

static var _wall_q: PhysicsRayQueryParameters3D

## Peds are moved directly (no physics body pushing them), so check walls themselves: a chest-high ray
## along the step; on a hit slide along the wall or turn aside (they used to run straight through houses
## when fleeing, fighting, chasing the player as cops or walking to a target).
func _clear_dir(dirn: Vector3, step: float, final_goal := Vector3.INF) -> Vector3:
	if not is_inside_tree():
		return dirn
	if _wall_q == null:
		_wall_q = PhysicsRayQueryParameters3D.new()
		_wall_q.collision_mask = Layers.WORLD | Layers.PROP
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 0.95 - y_off, 0)
	var reach := step + 0.45
	_wall_q.from = from
	_wall_q.to = from + dirn * reach
	var hit := space.intersect_ray(_wall_q)
	if hit.is_empty():
		return dirn
	var n: Vector3 = hit["normal"]
	n.y = 0.0
	if n.length() < 0.1:
		return dirn   # sloped ground ahead, not a wall
	n = n.normalized()
	# a building box in the way: head for the corner that makes the shorter way round to the goal
	if final_goal != Vector3.INF and _detour == Vector3.INF:
		var corner := _box_corner(hit, final_goal)
		if corner != Vector3.INF:
			_detour = corner
			_detour_goal = final_goal
			_detour_t = 12.0 if _detour_r > 0.5 else 5.0
			var to_c := corner - global_position
			to_c.y = 0.0
			if to_c.length() > 0.3:
				reach = minf(reach, to_c.length())
				_wall_q.to = from + to_c.normalized() * reach
				if space.intersect_ray(_wall_q).is_empty():
					return to_c.normalized()
	var tries: Array = []
	var slide := dirn - n * dirn.dot(n)
	if slide.length() > 0.25:
		tries.append(slide.normalized())
	for a: float in [0.8, -0.8, 1.6, -1.6]:
		tries.append(dirn.rotated(Vector3.UP, a))
	for t2: Vector3 in tries:
		_wall_q.to = from + t2 * reach
		if space.intersect_ray(_wall_q).is_empty():
			return t2
	return Vector3.ZERO

## the corner (1.3 m out from the box) of the hit collision box that gives the shortest path to `goal`
func _box_corner(hit: Dictionary, goal: Vector3) -> Vector3:
	var rid: RID = hit.get("rid", RID())
	var si: int = hit.get("shape", -1)
	if not rid.is_valid() or si < 0 or si >= PhysicsServer3D.body_get_shape_count(rid):
		return Vector3.INF
	var shape := PhysicsServer3D.body_get_shape(rid, si)
	if PhysicsServer3D.shape_get_type(shape) != PhysicsServer3D.SHAPE_BOX:
		return Vector3.INF
	var he: Vector3 = PhysicsServer3D.shape_get_data(shape)
	var bx: Transform3D = PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D * PhysicsServer3D.body_get_shape_transform(rid, si)
	if he.x < 2.5 and he.z < 2.5:
		return _prop_corner(bx, he, goal)
	_detour_r = 0.9
	var best := Vector3.INF
	var best_len := INF
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := bx * Vector3(sx * (he.x + 1.3), 0.0, sz * (he.z + 1.3))
			c.y = global_position.y
			var here := Vector2(c.x - global_position.x, c.z - global_position.z).length()
			if here < 2.5:
				continue   # already at this corner: the way on is via the next one
			var l := here + Vector2(goal.x - c.x, goal.z - c.z).length()
			if l < best_len:
				best_len = l
				best = c
	return best

## the same for a small thing (bench, kiosk, bus stop): a corner that can be seen from here. Only sliding along it,
## somebody who came out of a door right behind a bench stepped to and fro in front of it for good.
func _prop_corner(bx: Transform3D, he: Vector3, goal: Vector3) -> Vector3:
	var gl := bx.affine_inverse() * goal
	if absf(gl.x) < he.x + 0.4 and absf(gl.z) < he.z + 0.4:
		return Vector3.INF           # he is going to this very thing
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var best_len := INF
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := bx * Vector3(sx * (he.x + 0.5), 0.0, sz * (he.z + 0.5))
			c.y = global_position.y
			var here := Vector2(c.x - global_position.x, c.z - global_position.z).length()
			if here < 0.35:
				continue
			var l := here + Vector2(goal.x - c.x, goal.z - c.z).length()
			if l >= best_len:
				continue
			_wall_q.to = Vector3(c.x, _wall_q.from.y, c.z)
			if space.intersect_ray(_wall_q).is_empty():
				best_len = l
				best = c
	_detour_r = 0.3
	return best

func _face(d: Vector3, smooth := 0.0) -> void:
	if d.length_squared() > 0.0001:
		face_dir = d.normalized()
		var target := atan2(-d.x, -d.z)
		rotation.y = target if smooth <= 0.0 else lerp_angle(rotation.y, target, clampf(smooth, 0.0, 1.0))

func play(anim: String, spd := 1.0) -> void:
	body.play(anim, 0.25, spd)

func bark(cat: String) -> String:
	var now := Time.get_ticks_msec() / 1000.0
	if now - last_bark < 4.0:
		return ""
	last_bark = now
	return Audio.bark(cat, female, global_position + Vector3(0, 1.6, 0))

func is_alive() -> bool:
	return state != S.DEAD and health > 0.0

func take_hit(dmg: float, from: Vector3, by_player: bool) -> void:
	if state == S.DEAD:
		return
	health -= dmg
	Blood.hit(get_tree(), global_position + Vector3(0, 1.2, 0), from, dmg)
	body.set_flash(0.6)
	get_tree().create_timer(0.1).timeout.connect(func() -> void:
		if is_instance_valid(self): body.set_flash(0.0))
	threat = from
	flee_from_player = by_player
	if health <= 0.0:
		die(by_player)
		return
	Audio.play_at("hit_body", global_position, -4.0)
	if cop or has_meta("gunman"):   # police and mission gunmen keep fighting when hit
		state = S.COP_CHASE
		return
	if mission_tag == "event_thief":
		state = S.COWER
		timer = 999.0
		return
	if by_player and not female and randf() < 0.3 and dmg < 20.0:
		state = S.FIGHT
		bark("angry")
	else:
		state = S.FLEE
		timer = randf_range(8.0, 15.0)
		bark("scared")

func die(by_player: bool) -> void:
	state = S.DEAD
	health = 0.0
	collision_layer = 0
	body.play("dead", 0.15)
	body.rotation.x = -PI * 0.5
	body.position.y = 0.2
	timer = Blood.corpse_time()
	var bp := global_position
	var tr := get_tree()
	tr.create_timer(0.6).timeout.connect(func() -> void: Blood.pool(tr, bp))
	if mgr and mgr.has_method("on_ped_died"):
		mgr.on_ped_died(self, by_player)

func knock(v: Vector3, by_player: bool) -> void:
	if state == S.DEAD or state == S.KNOCKED:
		return
	var impact := v.length()
	vel = v * 0.8 + Vector3(0, 3.0 + impact * 0.15, 0)
	state = S.KNOCKED
	flee_from_player = by_player
	timer = 0.0
	body.play("fall", 0.05)
	Audio.play_at("hit_body", global_position, 0.0)
	health -= impact * 7.0
	set_meta("impact", impact)

func on_explosion(pos: Vector3, radius: float, _src: Node) -> void:
	var d := global_position.distance_to(pos)
	if d < radius and state != S.DEAD:
		knock((global_position - pos).normalized() * (radius - d) * 3.0 + Vector3(0, 4, 0), true)

func on_horn(pos: Vector3) -> void:
	if state in [S.WALK, S.IDLE, S.CHAT, S.WAIT_CROSS] and global_position.distance_to(pos) < 12.0 and not cop:
		if randf() < 0.4:
			bark("driver")

## The player is in the way: step aside for him, and stop rather than push him. True = no step forward now.
## `rail`: people on their round of the block keep the step in _off and come back to the line afterwards.
func _make_way(heading: Vector3, dt: float, player: Player, rail := false) -> bool:
	var rel := (player.global_position - global_position) if player != null else Vector3.INF
	if player == null or player.vehicle != null or absf(rel.y) > 1.3 or rel.x * rel.x + rel.z * rel.z > 4.0:
		if _off != Vector3.ZERO:
			_off = _off.move_toward(Vector3.ZERO, 0.8 * dt)
		_held = 0.0
		return false
	heading.y = 0.0
	if heading.length_squared() < 0.0004:
		return false
	heading = heading.normalized()
	var side := Vector3(-heading.z, 0.0, heading.x)
	var ahead := rel.x * heading.x + rel.z * heading.z
	var lat := rel.x * side.x + rel.z * side.z
	if ahead < -0.1 or absf(lat) > 0.8:
		_held = maxf(0.0, _held - dt)
		return false
	var away := side * (-1.0 if lat > 0.0 else 1.0)
	if not _free_side(away):
		away = -away
	if _free_side(away):
		var st := away * 1.5 * dt
		if rail:
			if (_off + st).length() < 1.1:
				_off += st
		else:
			global_position += st
	if ahead < 0.8 and absf(lat) < 0.64:
		_held += dt
		return _held < 1.2          # nowhere to step: after a while they squeeze past each other
	return false

func _free_side(d: Vector3) -> bool:
	if not is_inside_tree():
		return false
	if _wall_q == null:
		_wall_q = PhysicsRayQueryParameters3D.new()
		_wall_q.collision_mask = Layers.WORLD | Layers.PROP
	_wall_q.from = global_position + Vector3(0, 0.95 - y_off, 0)
	_wall_q.to = _wall_q.from + d * 0.6
	return get_world_3d().direct_space_state.intersect_ray(_wall_q).is_empty()

## per-tick behaviour (dt already accumulated for far peds)
func tick(dt: float, player: Player) -> void:
	timer -= dt
	# in a doorway or on the metro steps people squeeze past: nobody bars the player's way in or out
	var doorway := false
	if state == S.VANISH or state == S.GOTO:
		var at := target if state == S.VANISH or (goes_in and route.is_empty()) else door
		doorway = global_position.distance_squared_to(at) < 5.0
	if doorway or _held > 1.2:
		if state != S.DEAD:
			collision_layer = 0
	elif collision_layer == 0 and state != S.DEAD:
		collision_layer = Layers.PED
	match state:
		S.WALK:
			if rect.size.x + rect.size.y <= 0.0:
				state = S.IDLE             # nowhere to walk: the end of the pause finds him a pavement
				timer = 1.0
				play("idle")
				return
			var wp := walk_point(t)
			if not _make_way(walk_point(t + dir * 0.6) - wp, dt, player, true):
				t += dir * speed * dt
			var p := walk_point(t) + _off
			_face(p - global_position, clampf(dt * 10.0, 0.1, 1.0))
			global_position = p
			var k := near_corner()
			if k >= 0 and randf() < 0.012 and not get_meta("no_cross", false):
				_try_cross(k)
			elif randf() < 0.0004 * dt * 60.0:
				_start_idle()
		S.WAIT_CROSS:
			play("idle")
			var ok := true
			if int(cross_to["node"]) >= 0 and gen.node_signal[int(cross_to["node"])] == 1:
				ok = Signals.ped_can_cross(int(cross_to["node"]), int(cross_to["axis"]),
					global_position.distance_to(cross_to["pos"]) / maxf(speed * 1.15, 0.5))
			elif timer > 0.0:
				ok = false
			if ok:
				state = S.CROSS
				play("walk", speed / 1.3)
		S.CROSS:
			if _make_way((cross_to["pos"] as Vector3) - global_position, dt, player):
				return
			if move_to(cross_to["pos"], speed * 1.15, dt):
				cell = cross_to["cell"]
				rect = (cell["slab"] as Rect2).grow(-1.8)
				t = corner_t(int(cross_to["corner"]))
				state = S.WALK
				play("walk", speed / 1.3)
		S.IDLE, S.CHAT, S.CALL, S.TALK:
			if state == S.CHAT and is_instance_valid(partner):
				_face(partner.global_position - global_position)
				if randf() < 0.004 and player and player.global_position.distance_to(global_position) < 18.0:
					var txt := bark("chat")
					if txt != "" and mgr and mgr.has_method("show_bubble"):
						mgr.show_bubble(self, txt)
			if state == S.TALK and player:
				_face(player.global_position - global_position)
			if state == S.CALL and timer <= 0.0:
				if mgr and mgr.has_method("on_police_called"):
					mgr.on_police_called(self, threat)
				state = S.FLEE
				timer = 10.0
				return
			if timer <= 0.0:
				if state == S.CHAT and is_instance_valid(partner):
					partner.partner = null
				partner = null
				if mission_tag == "resident" or mission_tag == "bus":
					state = S.IDLE        # the conversation is over: CityLife sends him on his way
					timer = 1e9
					play("idle")
					return
				if cell.is_empty():
					# put here from outside the street flow (no sidewalk of its own): find one, or stay put
					if mission_tag == "" and not cop and mgr and mgr.has_method("adopt_sidewalk") and mgr.adopt_sidewalk(self, global_position):
						_return_to_sidewalk()
					else:
						timer = 30.0
					return
				state = S.WALK
				play("walk", speed / 1.3)
		S.FLEE:
			var away := global_position - threat
			away.y = 0
			if away.length() < 0.1:
				away = Vector3(randf() - 0.5, 0, randf() - 0.5)
			var tp := global_position + away.normalized() * 6.0
			play("sprint" if global_position.distance_to(threat) < 25.0 else "run")
			move_to(tp, 6.0 if global_position.distance_to(threat) < 25.0 else 4.0, dt)
			if timer <= 0.0:
				_return_to_sidewalk()
		S.COWER:
			play("cower")
			if timer <= 0.0:
				state = S.FLEE
				timer = 8.0
		S.HANDS_UP:
			play("hands_up")
			if timer <= 0.0:
				state = S.FLEE
				timer = 8.0
		S.FIGHT:
			if player == null or player.dead:
				_return_to_sidewalk()      # (an enemy put here by a cheat has no pavement of his own)
				play("idle" if state == S.IDLE else "walk")
				return
			var d := player.global_position.distance_to(global_position)
			var hostile := has_meta("hostile")   # cheat-spawned enemies never give up
			if not hostile and (d > 25.0 or timer < -20.0):
				_return_to_sidewalk()
			elif hostile and d > 60.0:
				play("idle")
			elif d > 1.4:
				play("run")
				move_to(player.global_position, 4.5, dt)
			else:
				_face(player.global_position - global_position)
				if fire_cd <= 0.0:
					fire_cd = 1.0
					play("punch")
					body.anim.seek(0.0)
					body.current = "punch"
					if player.vehicle == null:
						player.take_damage(6.0, self)
						Audio.play_at("punch", global_position, -4.0)
			fire_cd -= dt
		S.KNOCKED:
			vel.y -= 18.0 * dt
			var hv := Vector3(vel.x, 0, vel.z)
			if hv.length() > 0.1 and _clear_dir(hv.normalized(), hv.length() * dt) != hv.normalized():
				vel.x = 0.0   # thrown against a wall: stop there, not inside the building
				vel.z = 0.0
			var np := global_position + vel * dt
			var gy := gen.height_at(np.x, np.z) + 0.1
			if not cell.is_empty():
				gy = maxf(gy, ground_y(np.x, np.z) - 0.05)
			elif not is_nan(floor_y):
				gy = maxf(gy, floor_y)
			if np.y <= gy and vel.y < 0.0:
				np.y = gy
				vel = Vector3.ZERO
				body.play("dead", 0.1)
				body.rotation.x = -PI * 0.5
				body.position.y = 0.2
				if health <= 0.0 or float(get_meta("impact", 0.0)) > 16.0:
					die(flee_from_player)
				else:
					state = S.COWER
					timer = 3.0
					get_tree().create_timer(2.5).timeout.connect(func() -> void:
						if is_instance_valid(self) and state != S.DEAD:
							body.rotation.x = 0.0
							body.position.y = 0.0)
			global_position = np
		S.DEAD:
			if timer <= 0.0 and mgr and mgr.has_method("recycle"):
				mgr.recycle(self)
		S.GOTO:
			if not _light.is_empty():
				if gen.node_signal[int(_light[0])] == 1 and not Signals.ped_can_cross(int(_light[0]), int(_light[1]),
						global_position.distance_to(target) / maxf(speed, 0.5)):
					play("idle")
					return
				_light = []
			if speed > 2.4:
				play("run", speed / 3.6)
			else:
				play("walk", speed / 1.3)
			if _make_way(target - global_position, dt, player):
				return
			if move_to(target, speed, dt):
				if not route.is_empty():
					var nx: Array = route.pop_front()
					target = nx[0]
					if int(nx[1]) >= 0:
						_light = [int(nx[1]), int(nx[2])]
				elif goes_in:
					if mgr and mgr.has_method("recycle"):
						mgr.recycle(self)
				else:
					state = S.IDLE
					timer = randf_range(5.0, 30.0)
					play("idle")
		S.BEACH when has_meta("isle"):      # along the water's edge of an island
			var s: Dictionary = get_meta("isle")
			var a := Vector2(global_position.x, global_position.z)
			var d0 := Isles.dist(s, a.x, a.y)
			var out := Vector2(Isles.dist(s, a.x + 6.0, a.y) - d0, Isles.dist(s, a.x, a.y + 6.0) - d0).normalized()
			var go := (Vector2(-out.y, out.x) * dir + out * clampf((float(get_meta("boff")) - d0) * 0.08, -0.7, 0.7)).normalized() * speed * dt
			var p3 := Vector3(a.x + go.x, 0, a.y + go.y)
			p3.y = gen.height_at(p3.x, p3.z) + 0.02
			if p3.y < 0.3 or p3.y > 5.0 or Isles.cleared(p3.x, p3.z):
				dir = -dir
				set_meta("boff", clampf(float(get_meta("boff")) + (4.0 if p3.y < 0.3 else -4.0), 8.0, 60.0))
			else:
				_face(p3 - global_position, clampf(dt * 10.0, 0.1, 1.0))
				global_position = p3
		S.BEACH:
			t += dir * speed * dt
			var z := float(get_meta("bz0", 0.0)) + t
			var x := WorldGen.coast_x(z) - float(get_meta("boff", 70.0))
			var p2 := Vector3(x, gen.height_at(x, z) + 0.02, z)
			_face(p2 - global_position, clampf(dt * 10.0, 0.1, 1.0))
			global_position = p2
			if absf(t) > 600.0:
				dir = -dir
		S.VANISH:
			if _make_way(target - global_position, dt, player):
				return
			if move_to(target, speed, dt):
				if mgr and mgr.has_method("recycle"):
					mgr.recycle(self)

func _start_idle() -> void:
	state = S.IDLE
	timer = randf_range(5.0, 18.0)
	var r := randf()
	if r < 0.4:
		play("phone")
	elif r < 0.6:
		play("lean")
	else:
		play("idle")

func _try_cross(k: int) -> void:
	var key: Vector2i = cell["key"]
	var roads: Array = cell["roads"]
	var opts := []
	match k:
		0: opts = [[Vector2i(0, -1), 3, roads[0], 1, Vector2i(0, 0)], [Vector2i(-1, 0), 1, roads[2], 0, Vector2i(0, 0)]]
		1: opts = [[Vector2i(0, -1), 2, roads[0], 1, Vector2i(1, 0)], [Vector2i(1, 0), 0, roads[3], 0, Vector2i(1, 0)]]
		2: opts = [[Vector2i(0, 1), 1, roads[1], 1, Vector2i(1, 1)], [Vector2i(1, 0), 3, roads[3], 0, Vector2i(1, 1)]]
		3: opts = [[Vector2i(0, 1), 0, roads[1], 1, Vector2i(0, 1)], [Vector2i(-1, 0), 2, roads[2], 0, Vector2i(0, 1)]]
	opts.shuffle()
	for o in opts:
		if int(o[2]) < 0:
			continue
		var nk: Vector2i = key + (o[0] as Vector2i)
		if not gen.cells.has(nk):
			continue
		var ncell: Dictionary = gen.cells[nk]
		var nrect := (ncell["slab"] as Rect2).grow(-1.8)
		var cs := [nrect.position, Vector2(nrect.end.x, nrect.position.y), nrect.end, Vector2(nrect.position.x, nrect.end.y)]
		var cp: Vector2 = cs[int(o[1])]
		var gk: Vector2i = key + (o[4] as Vector2i)
		var node: int = gen.node_grid.get(gk, -1)
		var y := float(ncell["y"]) + y_off if not bool(ncell["sloped"]) else gen.surface_at(cp.x, cp.y) + y_off
		cross_to = {"cell": ncell, "corner": o[1], "pos": Vector3(cp.x, y, cp.y), "node": node, "axis": o[3]}
		state = S.WAIT_CROSS
		timer = randf_range(1.0, 3.0)
		return

func _return_to_sidewalk() -> void:
	_off = Vector3.ZERO
	if cell.is_empty():
		state = S.IDLE
		timer = 20.0
		return
	# find nearest param on own rect
	var best := 0.0
	var bd := 1e9
	var per := perimeter()
	var steps := 24
	for k in steps:
		var tt := per * k / steps
		var d := walk_point(tt).distance_squared_to(global_position)
		if d < bd:
			bd = d
			best = tt
	if bd > 60.0 * 60.0:
		if mgr and mgr.has_method("recycle"):
			mgr.recycle(self)
		return
	target = walk_point(best)
	t = best
	state = S.GOTO
	speed = 1.4
