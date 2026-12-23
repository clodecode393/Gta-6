class_name SkiRun
extends RefCounted
## The player on skis: slope, edges, wind, jumps, trees; gates and the clock when he goes down a run. It is the `ride` of
## the player, like FirmSeat in the park.

const GATE := 58.0

var pl: Player
var world: GameWorld
var node: Node3D
var run := ""
var gates: Array = []                # {p, dir, node, done}
var t := 0.0
var going := false                   # the clock runs
var missed := 0
var v := 0.0
var vy := 0.0
var air := 0.0
var yaw := 0.0
var lean := 0.0
var down := 0.0                      # seconds left lying in the snow
var top := 0.0
var best_air := 0.0
var cam := 1
var _len := 0.0
var _over := false
var _roll := 0.0
var _next := 0
var _snow: GPUParticles3D

func begin(w: GameWorld, r: String) -> void:
	world = w
	pl = w.player
	run = r
	_len = Ski.length(r)
	var q := Ski.point(r, 4.0)
	var p: Vector2 = q[0]
	var d: Vector2 = q[1]
	yaw = atan2(-d.x, -d.y)
	node = Node3D.new()
	var k := BuildKit.new(Transform3D(), null)
	var c: Color = [Color(0.9, 0.2, 0.2), Color(0.15, 0.5, 0.95), Color(0.95, 0.75, 0.15)][randi() % 3]
	for s: float in [-0.13, 0.13]:
		k.box(Vector3(s - 0.05, 0.0, -0.95), Vector3(s + 0.05, 0.03, 0.85), c, false)
		k.box_t(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(s, 0.09, -1.02)), Vector3(0.1, 0.03, 0.24), c)
	for s2: float in [-0.42, 0.42]:
		k.beam(Vector3(s2, 0.05, 0.25), Vector3(s2 * 0.95, 1.1, -0.15), 0.025, Color(0.2, 0.2, 0.22))
	node.add_child(k.finish())
	w.add_child(node)
	node.global_position = Vector3(p.x, Ski.ground(w.gen, p.x, p.y), p.y)
	_snow = _spray()
	node.add_child(_snow)
	_make_gates()
	pl.board_train(node, Vector3.ZERO)
	pl.ride = self
	pl.yaw = 0.0
	pl.pitch = -0.12
	pl.work_anim = "crouch"
	pl.body.visible = true
	pl.body.play("crouch", 0.1)
	world.hud.notify("%s: W — разгон, A/D — повороты, S — тормоз, Shift — пригнуться, Пробел — прыжок" % Lang.t(String(Ski.RUNS[r][0])), 6.0)

func _spray() -> GPUParticles3D:
	var g := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0, 0.6, 1)
	m.spread = 32.0
	m.initial_velocity_min = 1.5
	m.initial_velocity_max = 4.0
	m.gravity = Vector3(0, -6, 0)
	m.scale_min = 0.5
	m.scale_max = 1.3
	g.process_material = m
	g.amount = 40
	g.lifetime = 0.6
	g.local_coords = false
	g.emitting = false
	g.draw_pass_1 = SpaceWorld._puff(0.5, Color(0.97, 0.98, 1.0, 0.7), false)
	g.position = Vector3(0, 0.1, 0.6)
	return g

func _make_gates() -> void:
	var s := GATE
	var side := 1.0
	var n := 0
	while s < _len - 40.0:
		var q := Ski.point(run, s)
		var d: Vector2 = q[1]
		var r := Vector2(-d.y, d.x)
		var p: Vector2 = (q[0] as Vector2) + r * side * minf(float(Ski.RUNS[run][2]) * 0.42, 6.0)
		var k := BuildKit.new(Transform3D(), null)
		var c := Color(0.9, 0.15, 0.12) if n % 2 == 0 else Color(0.1, 0.35, 0.9)
		for sd: float in [-1.0, 1.0]:
			var x := p + r * sd * 3.4
			var y := world.gen.surface_at(x.x, x.y)
			k.cyl(Vector3(x.x - p.x, y, x.y - p.y), Vector3(x.x - p.x, y + 1.9, x.y - p.y), 0.05, c)
			k.box_t(Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(x.x - p.x, y + 1.45, x.y - p.y)), Vector3(0.6, 0.7, 0.03), c)
		var nd := k.finish(420.0)
		world.add_child(nd)
		nd.global_position = Vector3(p.x, 0, p.y)
		gates.append({"p": p, "d": d, "s": s, "node": nd, "ok": false})
		s += GATE
		side = -side
		n += 1

func eye() -> Vector3:
	return node.global_position + Vector3(0, 1.45, 0)

func prompt() -> Dictionary:
	return {"text": "%s  •  %.1f с  •  %d км/ч  •  ворот пропущено: %d" % [Lang.t(String(Ski.RUNS[run][0])), t, int(v * 3.6), missed], "action": "life", "cb": stop}

func next_camera() -> void:
	cam = 1 - cam

func _h(x: float, z: float) -> float:
	return Ski.ground(world.gen, x, z)

## one step of the skis (called from SkiWorld with the physics)
func step(d: float) -> void:
	if _over:
		return
	if pl.ride != self or not is_instance_valid(node):
		_done()
		return
	if pl.dead:
		stop()
		return
	if going:
		t += d
	var p := node.global_position
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	if down > 0.0:
		down -= d
		v = move_toward(v, 0.0, 9.0 * d)
		_move(f * v * d)
		if down <= 0.0:
			_roll = 0.0
			pl.body.play("crouch", 0.2)
		return
	var on := pl.input_enabled
	var gas := Input.get_action_strength("move_forward") if on else 0.0
	var brk := Input.get_action_strength("move_back") if on else 0.0
	var st := (Input.get_action_strength("move_left") - Input.get_action_strength("move_right")) if on else 0.0
	var tuck: bool = on and Input.is_action_pressed("sprint")
	lean = lerpf(lean, st, 1.0 - exp(-6.0 * d))
	yaw += lean * d * lerpf(2.3, 0.85, clampf(v / 28.0, 0.0, 1.0)) * (0.55 if tuck else 1.0) * (0.4 if air > 0.05 else 1.0)
	var gy := _h(p.x, p.z)
	if air > 0.0 or p.y > gy + 0.25:
		air += d
		vy -= 9.81 * d
		best_air = maxf(best_air, air)
		v = maxf(v - 0.02 * v * d, 0.0)
		_move(f * v * d + Vector3(0, vy * d, 0))
		var q := node.global_position
		var g2 := _h(q.x, q.z)
		if q.y <= g2:
			node.global_position.y = g2
			var hard := -vy + (g2 - _h(q.x - f.x * 2.0, q.z - f.z * 2.0)) * 0.5 * v
			if air > 0.6 and hard > 13.0:
				_fall("Жёсткое приземление!")
			elif air > 0.9:
				world.hud.notify("Полёт %.1f с!" % air, 2.0)
				Progress.count("ski_air")
				Progress.add_xp(int(air * 12.0), "fun")
			Audio.play_at("jump_land", q, -8.0, 1.3)
			# landing on a slope gives speed instead of a blow
			v += clampf(-vy * (_h(q.x - f.x, q.z - f.z) - _h(q.x + f.x, q.z + f.z)) * 0.4, 0.0, 6.0)
			air = 0.0
			vy = 0.0
			_last_climb = 0.0          # (or the edge of the ramp would throw him up again and again)
	else:
		var slope := (_h(p.x + f.x * 2.0, p.z + f.z * 2.0) - _h(p.x - f.x * 2.0, p.z - f.z * 2.0)) / 4.0
		var on_run := false
		for r: String in Ski.RORDER:
			if not on_run and float(Ski.at(r, Vector2(p.x, p.z))[1]) < float(Ski.RUNS[r][2]) + 2.0:
				on_run = true
		var a := -9.81 * slope / sqrt(1.0 + slope * slope)
		a -= signf(v) * 9.81 * (0.026 if on_run else 0.13)
		a -= v * v * (0.0018 if tuck else 0.0036)
		a -= absf(lean) * v * 0.07
		a -= brk * (5.0 + v * 0.12)
		if gas > 0.0 and v < 5.0:
			a += gas * 3.2          # pushing with the poles
		v = clampf(v + a * d, 0.0, 46.0)
		if v < 1.0 and gas <= 0.0 and brk <= 0.0:          # it turns by itself down the slope
			var side := _h(p.x + f.z * -2.0, p.z + f.x * 2.0) - _h(p.x + f.z * 2.0, p.z - f.x * 2.0)
			yaw += clampf(side * 0.6, -1.0, 1.0) * d
		var before := gy
		_move(f * v * d)
		var q2 := node.global_position
		var g3 := _h(q2.x, q2.z)
		var climb := (g3 - before) / maxf(d, 0.0001)
		if on and Input.is_action_just_pressed("jump"):
			vy = maxf(climb, 0.0) + 4.2
			air = 0.01
			node.global_position.y = before + 0.05
		elif g3 < before + (_last_climb - 9.81 * d) * d - 0.03 and _last_climb > 1.2:          # off the edge of a ramp
			vy = _last_climb
			air = 0.01
			node.global_position.y = before + _last_climb * d
		else:
			node.global_position.y = g3
			_last_climb = climb
		_hit(f)
	top = maxf(top, v)
	_snow.emitting = air <= 0.0 and v > 4.0 and (absf(lean) > 0.25 or brk > 0.2)
	_pose(f)
	_course()

var _last_climb := 0.0

func _move(by: Vector3) -> void:
	node.global_position += by

func _pose(f: Vector3) -> void:
	var p := node.global_position
	var pitch := 0.0
	if air <= 0.0:
		pitch = atan2(_h(p.x + f.x, p.z + f.z) - _h(p.x - f.x, p.z - f.z), 2.0)
	node.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, lean * clampf(v * 0.03, 0.0, 0.55) + _roll)

func _hit(f: Vector3) -> void:
	if v < 2.5:
		return
	var from := node.global_position + Vector3(0, 0.8, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + f * (1.0 + v * 0.05), Layers.WORLD | Layers.PROP)
	var h := world.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or absf((h["normal"] as Vector3).y) > 0.55:
		return
	if v > 15.0:
		Game.set_health(maxf(Game.health - (v - 12.0) * 2.2, 5.0), Game.armor)
	_fall("Столкновение!")
	node.global_position -= f * 0.8
	v = 0.0

func _fall(t_: String) -> void:
	world.hud.notify(t_, 2.0, Color(1.0, 0.7, 0.4))
	Audio.play_at("hit_body", node.global_position, -4.0)
	down = 1.9
	_roll = 1.35
	v *= 0.4
	pl.body.play("sit_ground", 0.1)

## gates, start and finish
func _course() -> void:
	var p := Vector2(node.global_position.x, node.global_position.z)
	var s := float(Ski.at(run, p)[0])
	if not going and s > 12.0:
		going = true
		Audio.play("beep_high", -6.0)
	while _next < gates.size() and s > float(gates[_next]["s"]) + 1.0:
		var g: Dictionary = gates[_next]
		if (p - (g["p"] as Vector2)).dot(Vector2(-(g["d"] as Vector2).y, (g["d"] as Vector2).x)) < 3.9 and (p - (g["p"] as Vector2)).dot(Vector2(-(g["d"] as Vector2).y, (g["d"] as Vector2).x)) > -3.9:
			Audio.play("checkpoint", -10.0, 1.0 + _next * 0.03)
		else:
			missed += 1
			t += 3.0
			Audio.play("ui_error", -10.0)
			world.hud.notify("Мимо ворот: +3 с", 1.2, Color(1.0, 0.6, 0.5))
		_next += 1
	if s > _len - 14.0:
		_finish()

func _finish() -> void:
	var r := Ski.done(run, t)
	var m := int(r["medal"])
	var txt := "%s: %.2f с • %s • до %d км/ч" % [Lang.t(String(Ski.RUNS[run][0])), t, Lang.t(["без медали", "бронза", "серебро", "золото"][m]), int(top * 3.6)]
	if bool(r["rec"]):
		txt += " • " + Lang.t("личный рекорд!")
	if int(r["prize"]) > 0:
		txt += " • +$%s" % Life.fmt(int(r["prize"]))
	Audio.play("mission_pass" if m > 0 else "notify", -6.0)
	stop()
	world.hud.notify(txt, 7.0, UIStyle.MONEY if m > 0 else Color.WHITE)

func update(_d: float) -> void:
	pass

func camera(d: float) -> void:
	if _over or not is_instance_valid(node):
		return
	pl.global_position = node.global_position + Vector3(0, 0.06, 0)
	pl.rotation = node.global_basis.get_euler()
	pl.spring.collision_mask = 0
	pl.spring.position = Vector3.ZERO
	pl.cam_pivot.global_transform = Transform3D(Basis(Vector3.UP, lerp_angle(pl.cam_pivot.global_rotation.y, yaw + pl.yaw, 1.0 - exp(-5.0 * d))), eye())
	if cam == 1:
		pl.spring.spring_length = 5.2 + v * 0.06
		pl.cam_pitch.rotation = Vector3(clampf(pl.pitch - 0.16, -1.2, 0.5), 0, 0)
		pl.camera.remove_meta("close")
		pl.body.visible = true
	else:
		pl.spring.spring_length = 0.0
		pl.cam_pitch.rotation = Vector3(clampf(pl.pitch, -1.2, 1.0), 0, 0)
		pl.camera.set_meta("close", true)
		pl.body.visible = false
	pl.camera.fov = float(Settings.g("fov")) + clampf(v * 0.55, 0.0, 16.0)
	if absf(pl.yaw) > 0.001 and v > 3.0:
		pl.yaw = lerp_angle(pl.yaw, 0.0, d * 0.8)

func stop() -> void:
	if _over:
		return
	var p := node.global_position if is_instance_valid(node) else pl.global_position
	_done()
	if pl.ride == self:
		p.y = maxf(p.y, world.gen.surface_at(p.x, p.z)) + 0.15
		pl.leave_train(p, yaw)

func _done() -> void:
	_over = true
	for g: Dictionary in gates:
		if is_instance_valid(g["node"]):
			(g["node"] as Node).queue_free()
	gates.clear()
	if is_instance_valid(node):
		node.queue_free()

func over() -> bool:
	return _over


## up the mountain in a chair or a cabin
class Up extends RefCounted:
	var pl: Player
	var world: GameWorld
	var lift := ""
	var t := 0.0
	var seat: Node3D
	var _over := false
	func begin(w: GameWorld, l: String, s: Node3D) -> void:
		world = w
		pl = w.player
		lift = l
		seat = s
		pl.board_train(s, Vector3.ZERO)
		pl.ride = self
		pl.yaw = 0.0
		pl.pitch = 0.0
	func prompt() -> Dictionary:
		return {"text": "Вверх: ещё %d с  •  спрыгнуть" % int(maxf(float(Ski.LIFTS[lift][5]) - t, 0.0)), "action": "life", "cb": stop}
	func next_camera() -> void:
		pass
	func step(d: float) -> void:
		if _over:
			return
		t += d
		if pl.ride != self or pl.dead or not is_instance_valid(seat):
			stop()
			return
		seat.global_transform = world.ski.lift_at(lift, t / float(Ski.LIFTS[lift][5]))
		if t >= float(Ski.LIFTS[lift][5]):
			stop()
	func update(_d: float) -> void:
		pass
	func camera(_d: float) -> void:
		if _over or not is_instance_valid(seat):
			return
		pl.global_position = seat.global_position + Vector3(0, -0.9, 0)
		pl.spring.collision_mask = 0
		pl.spring.position = Vector3.ZERO
		pl.spring.spring_length = 6.5
		var side := seat.global_basis.orthonormalized() * Vector3(2.6, -0.6, 0)          # (beside the rope, not in it)
		pl.cam_pivot.global_transform = Transform3D(Basis(Vector3.UP, seat.global_rotation.y + pl.yaw), seat.global_position + side)
		pl.cam_pitch.rotation = Vector3(clampf(pl.pitch - 0.2, -1.2, 0.6), 0, 0)
	func stop() -> void:
		if _over:
			return
		_over = true
		var end := t >= float(Ski.LIFTS[lift][5])
		var p := world.ski.lift_end(lift, end) if end or not is_instance_valid(seat) else seat.global_position
		p.y = world.gen.surface_at(p.x, p.z) + 0.2
		if is_instance_valid(seat):
			seat.queue_free()
		if pl.ride == self:
			pl.leave_train(p, 0.0 if not end else PI)
			if not end:
				world.hud.notify("Сугроб мягкий: обошлось.", 2.0)
	func over() -> bool:
		return _over
