class_name HostileHeli
extends Node
## A gang helicopter for story missions: it circles the player and a gunner fires from the door. It is a
## real vehicle held kinematic, so bullets, rockets and the RPG lock-on find it; once its health runs out
## the vehicle code blows it up and it drops out of the sky.

var world: GameWorld
var heli: Vehicle
var radius := 55.0
var height := 30.0
var _ang := 0.0
var _shoot := 2.5
var _vel := Vector3.ZERO
var _snd: Node
var _rng := RandomNumberGenerator.new()
var _ray := PhysicsRayQueryParameters3D.new()

func _init(w: GameWorld, v: Vehicle) -> void:
	world = w
	heli = v
	name = "HostileHeli"
	_rng.randomize()
	_ray.collision_mask = Layers.WORLD | Layers.PROP
	v.set_mode(Vehicle.Mode.TRAFFIC)     # kinematic: flown from here, not by the flight model
	v.set_meta("hostile_heli", true)
	_ang = _rng.randf() * TAU
	var p := v.global_position
	var g := w.gen.height_at(p.x, p.z)
	if p.y < g + 40.0:
		v.global_position = Vector3(p.x, g + 40.0, p.z)   # never start inside a hill

func _ready() -> void:
	_snd = Audio.make_emitter(heli, "engine_heli", 2.0, 450.0)
	(_snd as AudioStreamPlayer3D).play()

func alive() -> bool:
	return is_instance_valid(heli) and heli.health > 0.0

func _physics_process(dt: float) -> void:
	if not alive():
		if is_instance_valid(_snd):
			_snd.queue_free()
		set_physics_process(false)
		return
	var pl := world.player
	if pl == null:
		return
	if heli.mode != Vehicle.Mode.TRAFFIC:
		heli.set_mode(Vehicle.Mode.TRAFFIC)   # a blast that did not finish it knocked it loose: it flies on
	_ang += dt * 0.22
	var c := world.map_pos()   # (it flew off to the rooms, which are built far outside the map)
	var goal := c + Vector3(cos(_ang) * radius, 0, sin(_ang) * radius)
	goal.y = maxf(maxf(world.gen.height_at(c.x, c.z), c.y), world.gen.height_at(goal.x, goal.z)) + height
	var want := (goal - heli.global_position).limit_length(30.0)
	_vel = _vel.lerp(want, clampf(dt * 1.2, 0.0, 1.0))
	var pos := heli.global_position + _vel * dt
	# keep clear of the hills under it and just ahead (the way round the player can cross a ridge)
	var floor_y := world.gen.height_at(pos.x, pos.z) + 14.0
	if _vel.length() > 1.0:
		var ahead := pos + _vel.normalized() * 40.0
		floor_y = maxf(floor_y, world.gen.height_at(ahead.x, ahead.z) + 14.0)
	if pos.y < floor_y:
		pos.y = maxf(lerpf(pos.y, floor_y, clampf(dt * 3.0, 0.0, 1.0)), floor_y - 10.0)
		_vel.y = maxf(_vel.y, 0.0)
	var look := c - pos
	var yaw := lerp_angle(heli.global_rotation.y, atan2(-look.x, -look.z), clampf(dt * 1.5, 0.0, 1.0))
	var tilt := -clampf(_vel.length() / 30.0, 0.0, 1.0) * 0.16
	heli.global_transform = Transform3D(Basis.from_euler(Vector3(tilt, yaw, 0.0)), pos)
	if heli.rotor:
		heli.rotor.rotate_object_local(Vector3.UP, 28.0 * dt)
	if heli.tail_rotor:
		heli.tail_rotor.rotate_object_local(Vector3.RIGHT, 70.0 * dt)
	_shoot -= dt
	if _shoot <= 0.0 and not pl.dead and not pl.cutscene and world.interactions.inside == null:
		_shoot = _rng.randf_range(1.0, 1.6)
		_fire(pl)

func _fire(pl: Player) -> void:
	var from := heli.global_position + Vector3(0, -0.6, 0)
	Audio.play_at("gun_rifle", from, 3.0, 1.0, 400.0)
	Effects.muzzle(heli, Vector3(1.1, -0.5, -0.4))
	var tgt := pl.global_position + Vector3(0, 1.2, 0)
	_ray.from = from
	_ray.to = tgt
	if not world.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
		return
	var d := from.distance_to(tgt)
	var moving := pl.velocity.length() if pl.vehicle == null else absf(pl.vehicle.speed)
	if _rng.randf() < clampf(0.5 - d * 0.004 - moving * 0.02, 0.08, 0.5):
		if pl.vehicle:
			pl.vehicle.damage(16.0, "bullet")
		else:
			pl.take_damage(6.0, null)
	else:
		Audio.play_at("bullet_impact", pl.global_position + Vector3(_rng.randf_range(-3, 3), 0.3, _rng.randf_range(-3, 3)), -5.0)
