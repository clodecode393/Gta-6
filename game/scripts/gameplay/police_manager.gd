class_name PoliceManager
extends Node3D
## Wanted levels, crime witnessing, dispatch of units (cars, SWAT, foot cops, helicopter, roadblocks) and search/escape.

const CRIMES := {
	"assault": 1, "murder": 2, "car_theft": 1, "gunshot": 1, "cop_assault": 2, "cop_murder": 3, "hit_pedestrian": 1,
	"vehicle_destroyed": 1, "trespass": 2, "explosion": 2, "carjack": 1, "aim_cop": 2}
const UNITS_BY_STAR := [0, 2, 3, 4, 5, 6]

var gen: WorldGen
var traffic: TrafficManager
var peds: PedManager
var player: Player
var cars: Array[Vehicle] = []
var cops: Array[Ped] = []
var heli: Node3D
var heli_light: SpotLight3D
var heli_rotor: Node3D
var roadblock: Array = []
var last_seen := Vector3.ZERO
var seen_timer := 0.0
var seen := false
var _los_i := 0
var _los_t := 0.0
var _dispatch_t := 0.0
var _roadblock_t := 0.0
var _rng := RandomNumberGenerator.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _heli_shoot := 0.0
var disabled := false

func setup(g: WorldGen, tm: TrafficManager, pm: PedManager) -> void:
	gen = g
	traffic = tm
	peds = pm
	_rng.randomize()
	_ray.collision_mask = Layers.WORLD
	Game.wanted_changed.connect(_on_wanted_changed)

func stars() -> int:
	return Game.wanted

func search_radius() -> float:
	return 110.0 + 45.0 * stars()

func flashing() -> bool:
	return stars() > 0 and seen_timer > 3.0

# --------------------------------------------------------------- crimes
func crime(type: String, pos: Vector3, witness_chance: float) -> void:
	if disabled or player == null:
		return
	var lvl: int = CRIMES.get(type, 1)
	# cops nearby see it directly
	var cop_saw := false
	for c in cops:
		if c.is_alive() and c.global_position.distance_to(pos) < 45.0:
			cop_saw = true
	for v in cars:
		if is_instance_valid(v) and v.global_position.distance_to(pos) < 60.0:
			cop_saw = true
	for n in get_tree().get_nodes_in_group("vehicles"):
		var pv := n as Vehicle
		if pv.is_police and pv.mode == Vehicle.Mode.TRAFFIC and pv.global_position.distance_to(pos) < 55.0:
			cop_saw = true
			_activate_patrol(pv)
	if cop_saw:
		_raise(lvl)
	elif stars() > 0:
		# already wanted: serious crimes escalate
		if lvl >= stars():
			_raise(mini(stars() + 1, 5) if lvl >= 2 else stars())
	if peds:
		peds.alarm(pos, 35.0 if type != "gunshot" else 55.0, clampf(witness_chance, 0.0, 1.0))

## Station staff call in an unpaid fill-up: one star (never more for the same fill-up).
func report_fuel_theft(pos: Vector3) -> bool:
	if disabled:
		return false
	last_seen = pos
	if stars() == 0:
		_raise(1)
	return true

func civilian_report(pos: Vector3) -> void:
	if disabled:
		return
	if stars() == 0:
		_raise(1)
		last_seen = pos
		seen_timer = 0.0
		Game.notify.emit("Свидетель вызвал полицию!", 3.0)

func _raise(level: int) -> void:
	if level > stars():
		Game.set_wanted(level)
		Audio.play("wanted_up", -4.0)
	if player:
		last_seen = player.global_position
	seen_timer = 0.0

func _on_wanted_changed(level: int) -> void:
	if level == 0:
		_stand_down()
	else:
		_dispatch_t = 0.0

func clear_wanted() -> void:
	Game.set_wanted(0)

# --------------------------------------------------------------- update
func _physics_process(delta: float) -> void:
	player = get_tree().get_first_node_in_group("player") as Player
	if player == null or disabled:
		return
	_tick_cops(delta)
	_tick_cars(delta)
	_tick_heli(delta)
	if stars() == 0:
		_cleanup_far()
		return
	_los(delta)
	var indoors := GameWorld.instance != null and GameWorld.instance.interactions.inside != null
	if indoors and heli != null:
		heli.queue_free()   # it hovered over the shop's room, far off the map, and fired into it
		heli = null
	_dispatch_t -= delta
	if _dispatch_t <= 0.0 and not indoors:
		_dispatch_t = 2.0
		_dispatch()
	_roadblock_t -= delta
	if stars() >= 3 and _roadblock_t <= 0.0 and player.vehicle != null and absf(player.vehicle.speed) > 12.0:
		_roadblock_t = 35.0
		_spawn_roadblock()
	# escape logic
	var lose_after := 9.0 + 3.0 * stars()
	if not seen:
		seen_timer += delta
		var outside := player.global_position.distance_to(last_seen) > search_radius()
		if (seen_timer > lose_after and outside) or seen_timer > 35.0 + 6.0 * stars():
			Game.notify.emit("Вы скрылись от полиции", 3.0)
			Progress.count("escaped")
			Progress.add_xp(10 * stars(), "escape")
			clear_wanted()

func _los(delta: float) -> void:
	_los_t -= delta
	if _los_t > 0.0:
		return
	_los_t = 0.35
	seen = false
	if GameWorld.instance and GameWorld.instance.cheats and GameWorld.instance.cheats.invisible:
		return   # cheat: nobody can see the player
	if GameWorld.instance and GameWorld.instance.projectiles and GameWorld.instance.projectiles.in_smoke(player.global_position):
		return   # hidden in a smoke screen
	var target := player.global_position + Vector3(0, 1.2, 0)
	var space := get_world_3d().direct_space_state
	var observers := []
	for v in cars:
		if is_instance_valid(v):
			observers.append([v.global_position + Vector3(0, 1.4, 0), 95.0])
	for c in cops:
		if c.is_alive():
			observers.append([c.global_position + Vector3(0, 1.6, 0), 65.0])
	if heli:
		observers.append([heli.global_position, 240.0])
	for o in observers:
		var from: Vector3 = o[0]
		var d := from.distance_to(target)
		if d > float(o[1]):
			continue
		if d < 15.0:
			seen = true
			break
		_ray.from = from
		_ray.to = target
		if space.intersect_ray(_ray).is_empty():
			seen = true
			break
	if seen:
		seen_timer = 0.0
		last_seen = player.global_position

func _node_spawn_point(min_d: float, max_d: float, prefer_dir := Vector3.ZERO) -> Array:
	## returns [edge, from_node, pos] on the road graph around the player
	var best := []
	var best_score := -1e9
	var here := gen.edges_here(player.global_position)
	for k in 30 if not here.is_empty() else 0:
		var e: int = here[_rng.randi() % here.size()]
		if not gen.live_edge(e):
			continue
		var ed: Dictionary = gen.edges[e]
		if ed["tunnel"]:
			continue
		var a := gen.nodes[ed["a"]]
		var d := a.distance_to(player.global_position)
		if d < min_d or d > max_d or not GameWorld.instance.spawner.spot_clear(a, 8.0):
			continue
		var score := -absf(d - (min_d + max_d) * 0.5)
		if prefer_dir.length() > 0.1:
			score += (a - player.global_position).normalized().dot(prefer_dir) * 200.0
		if score > best_score:
			best_score = score
			best = [e, ed["a"], a]
	return best

func _spawn_unit_car(model: String) -> void:
	var sp := _node_spawn_point(140.0, 330.0)
	if sp.is_empty():
		# search wider using nearest node
		var n := gen.nearest_node(player.global_position + Vector3(_rng.randf_range(-200, 200), 0, _rng.randf_range(-200, 200)))
		if n < 0:
			return
		sp = [-1, n, gen.nodes[n]]
	var v := Vehicle.new()
	v.setup(model, Color.BLACK)
	v.add_to_group("vehicles")
	v.add_to_group("police_units")
	add_child(v)
	var pos: Vector3 = sp[2]
	v.global_position = pos + Vector3(0, 0.6, 0)
	var to := player.global_position - v.global_position
	v.rotation = Vector3(0, atan2(-to.x, -to.z), 0)
	v.set_mode(Vehicle.Mode.DRIVEN)
	v.npc_driver = true
	v.siren_on = true
	var ai := VehicleAI.new()
	ai.aggressive = 0.4 + 0.15 * stars()
	ai.set_pursue(player.vehicle if player.vehicle else player, 30.0 + 6.0 * stars())
	v.ai = ai
	v.set_meta("cops_inside", 2)
	cars.append(v)

func _activate_patrol(v: Vehicle) -> void:
	if cars.has(v):
		return
	traffic.release(v)
	v.remove_from_group("vehicles")
	v.add_to_group("vehicles")
	v.add_to_group("police_units")
	v.set_mode(Vehicle.Mode.DRIVEN)
	v.npc_driver = true
	v.siren_on = true
	var ai := VehicleAI.new()
	ai.set_pursue(player.vehicle if player.vehicle else player, 32.0)
	v.ai = ai
	v.set_meta("cops_inside", 2)
	cars.append(v)

func _dispatch() -> void:
	var want: int = UNITS_BY_STAR[stars()]
	var alive_cars := 0
	for v in cars:
		if is_instance_valid(v) and v.health > 0.0:
			alive_cars += 1
	var foot := 0
	for c in cops:
		if c.is_alive():
			foot += 1
	if alive_cars < want and alive_cars + foot / 2 < want + 1:
		var model := "police"
		if stars() >= 4 and _rng.randf() < 0.4:
			model = "swat"
		elif _rng.randf() < 0.35:
			model = "police_suv"
		_spawn_unit_car(model)
	if stars() >= 3 and heli == null:
		_spawn_heli()

func _tick_cars(delta: float) -> void:
	for i in range(cars.size() - 1, -1, -1):
		var v := cars[i]
		if not is_instance_valid(v):
			cars.remove_at(i)
			continue
		var d := v.global_position.distance_to(player.global_position)
		if stars() == 0:
			if d > 260.0:
				v.queue_free()
				cars.remove_at(i)
			continue
		if v.ai == null or v.health <= 0.0:
			continue
		var tgt: Node3D = player.vehicle if player.vehicle else player
		if v.ai.target != tgt:
			v.ai.set_pursue(tgt, 30.0 + 6.0 * stars())
		# deploy officers when close to a player on foot (or stopped)
		var stopped := player.vehicle == null or absf(player.vehicle.speed) < 2.0
		if d < 26.0 and stopped and int(v.get_meta("cops_inside", 0)) > 0:
			v.ai.goal = VehicleAI.Goal.STOP
			if absf(v.speed) < 3.0:
				var n := int(v.get_meta("cops_inside", 0))
				for k in n:
					_spawn_cop(v.exit_position() + Vector3(0, 0, k * 1.2), v)
				v.set_meta("cops_inside", 0)
		elif d > 40.0 and v.ai.goal == VehicleAI.Goal.STOP:
			v.ai.set_pursue(tgt, 30.0 + 6.0 * stars())
		# drive-by shooting at high wanted
		if stars() >= 4 and d < 30.0 and _rng.randf() < delta * 0.6:
			_shoot_at_player(v.global_position + Vector3(0, 1.4, 0), d)
		if d > 500.0:
			v.queue_free()
			cars.remove_at(i)

func _spawn_cop(pos: Vector3, car: Node3D) -> void:
	var p := peds.spawn_npc(pos, Humanoid.random_look(_rng, 0.25), "cop")
	p.set_cop(true)
	p.state = Ped.S.COP_CHASE
	p.speed = 4.8
	p.set_meta("car", car)
	cops.append(p)
	var txt := p.bark("police")
	if txt != "":
		peds.show_bubble(p, txt)

func _tick_cops(delta: float) -> void:
	for i in range(cops.size() - 1, -1, -1):
		var c := cops[i]
		if not is_instance_valid(c) or not peds.peds.has(c):
			cops.remove_at(i)
			continue
		if c.state == Ped.S.DEAD or c.state == Ped.S.KNOCKED:
			c.tick(delta, player)
			continue
		var d := c.global_position.distance_to(player.global_position)
		c.body.set_lod(0 if d < 24.0 else 1)
		if stars() == 0 or d > 220.0:
			if d > 90.0 or stars() == 0:
				peds.recycle(c)
				cops.remove_at(i)
				continue
		c.fire_cd -= delta
		var can_shoot := stars() >= 3 or (stars() >= 2 and Game.current_weapon != "fists")
		if player.dead:
			c.play("idle")
			continue
		if can_shoot and d < 28.0 and d > 3.0:
			c._face(player.global_position - c.global_position)
			c.play("aim")
			if c.fire_cd <= 0.0:
				c.fire_cd = _rng.randf_range(0.7, 1.3)
				Audio.play_at("gun_pistol", c.global_position, -2.0)
				_shoot_at_player(c.global_position + Vector3(0, 1.5, 0), d)
			if d > 14.0:
				c.move_to(player.global_position, 2.0, delta)
		elif stars() <= 2 and GameWorld.instance.missions.active == null and _pull_over(c, d, delta):   # (missions have waits with a star)
			pass
		elif d > 2.2:
			c.play("run")
			c.move_to(player.global_position, c.speed, delta)
			c.bust_t = 0.0
		else:
			c._face(player.global_position - c.global_position)
			c.play("aim")
			if player.vehicle == null and stars() <= 2:
				c.bust_t += delta
				if c.bust_t > 2.2:
					c.bust_t = 0.0
					GameWorld.instance.busted()
		if _rng.randf() < delta * 0.05:
			var txt := c.bark("police")
			if txt != "":
				peds.show_bubble(c, txt)

## the player sits in a standing car: an officer comes to the door, orders him out and takes him out.
## Driving away in time breaks the arrest off.
func _pull_over(c: Ped, d: float, delta: float) -> bool:
	var v := player.vehicle
	if v == null or not v.kind in ["car", "bike"] or absf(v.speed) > 1.6 or d > 26.0:
		return false
	# whichever side is nearer: nobody runs round the car
	var door := v.exit_position()
	var ex: Vector3 = v.data["exit"]
	var other := v.global_transform * Vector3(-ex.x, ex.y, ex.z)
	if other.distance_squared_to(c.global_position) < door.distance_squared_to(c.global_position):
		door = other
	var dd := Vector2(door.x - c.global_position.x, door.z - c.global_position.z).length()
	if dd > 1.5 and d > 3.0:
		c.play("run")
		c.move_to(door, c.speed, delta)
		c.bust_t = maxf(0.0, c.bust_t - delta)
		return true
	c._face(player.global_position - c.global_position)
	c.play("aim")
	var before := c.bust_t
	c.bust_t += delta
	if before < 0.4 and c.bust_t >= 0.4:
		peds.show_bubble(c, "Полиция! Выйти из машины!")
		Game.notify.emit("Вас задерживают. Уезжайте или сдавайтесь", 3.0)
	if c.bust_t > 4.5:
		c.bust_t = 0.0
		player.exit_vehicle(true)
		GameWorld.instance.busted()
	return true

func _shoot_at_player(from: Vector3, d: float) -> void:
	_ray.from = from
	_ray.to = player.global_position + Vector3(0, 1.2, 0)
	if not get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
		return
	var moving := player.velocity.length() if player.vehicle == null else absf(player.vehicle.speed)
	var hit_chance := clampf(0.7 - d * 0.015 - moving * 0.02, 0.08, 0.7)
	if _rng.randf() < hit_chance:
		if player.vehicle:
			player.vehicle.damage(18.0, "bullet")
			if _rng.randf() < 0.3:
				player.take_damage(5.0, null)
		else:
			player.take_damage(7.0 + stars(), null)
	else:
		Audio.play_at("bullet_impact", player.global_position + Vector3(_rng.randf_range(-2, 2), 0.5, _rng.randf_range(-2, 2)), -6.0)

# --------------------------------------------------------------- helicopter
func _spawn_heli() -> void:
	var d := VehicleCatalog.build("police_heli")
	heli = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = d["body"]
	mi.set_instance_shader_parameter("paint1", Color(0.08, 0.08, 0.1))
	mi.set_instance_shader_parameter("paint2", Color(0.95, 0.95, 0.95))
	heli.add_child(mi)
	heli_rotor = MeshInstance3D.new()
	(heli_rotor as MeshInstance3D).mesh = d["rotor"]
	heli_rotor.position = d["rotor_pos"]
	heli.add_child(heli_rotor)
	heli_light = SpotLight3D.new()
	heli_light.spot_range = 160.0
	heli_light.spot_angle = 9.0
	heli_light.light_energy = 14.0
	heli_light.position = Vector3(0, 0.6, -1.5)
	heli.add_child(heli_light)
	add_child(heli)
	heli.global_position = player.global_position + Vector3(250, 90, 250)
	var snd := Audio.make_emitter(heli, "engine_heli", 2.0, 400.0)
	snd.play()

func _tick_heli(delta: float) -> void:
	if heli == null:
		return
	if heli_rotor:
		heli_rotor.rotate_y(delta * 30.0)
	var ang := Time.get_ticks_msec() / 1000.0 * 0.25
	var gy := gen.height_at(player.global_position.x, player.global_position.z)
	var target := player.global_position + Vector3(cos(ang) * 45.0, 0, sin(ang) * 45.0)
	target.y = maxf(gy, player.global_position.y) + 55.0
	if stars() < 3:
		target = heli.global_position + Vector3(400, 60, 0)
	var to := target - heli.global_position
	var vel := to.limit_length(30.0)
	heli.global_position += vel * delta
	var look := player.global_position - heli.global_position
	heli.rotation.y = lerp_angle(heli.rotation.y, atan2(-look.x, -look.z), delta * 1.5)
	heli.rotation.x = lerpf(heli.rotation.x, -clampf(vel.length() / 30.0, 0.0, 1.0) * 0.2, delta * 2.0)
	heli_light.visible = Game.is_night() or Game.weather in ["storm", "heavy_rain", "fog"]
	if heli_light.visible:
		var ld := player.global_position - heli_light.global_position
		if ld.length() > 0.5:
			heli_light.look_at(player.global_position, Vector3.FORWARD if absf(ld.normalized().y) > 0.98 else Vector3.UP)
	if stars() >= 4:
		_heli_shoot -= delta
		if _heli_shoot <= 0.0:
			_heli_shoot = 1.6
			Audio.play_at("gun_rifle", heli.global_position, 4.0, 1.0, 400.0)
			_shoot_at_player(heli.global_position, heli.global_position.distance_to(player.global_position) * 0.5)
	if stars() < 3 and heli.global_position.distance_to(player.global_position) > 500.0:
		heli.queue_free()
		heli = null

# --------------------------------------------------------------- roadblocks
func _spawn_roadblock() -> void:
	var dir := player.vehicle.linear_velocity.normalized()
	var sp := _node_spawn_point(160.0, 260.0, dir)
	if sp.is_empty():
		return
	var n: int = sp[1]
	var p := gen.nodes[n]
	for k in 2:
		var v := Vehicle.new()
		v.setup("police" if k == 0 else "police_suv", Color.BLACK)
		v.add_to_group("vehicles")
		add_child(v)
		v.global_position = p + Vector3((k - 0.5) * 5.0, 0.3, 0)
		v.rotation.y = PI * 0.5 + _rng.randf_range(-0.3, 0.3)
		v.set_mode(Vehicle.Mode.PARKED)
		v.siren_on = true
		v.npc_driver = false
		roadblock.append(v)
		_spawn_cop(p + Vector3((k - 0.5) * 5.0, 0.2, 4.0), v)
	Game.notify.emit("Впереди полицейский кордон!", 3.0)

func _cleanup_far() -> void:
	for i in range(roadblock.size() - 1, -1, -1):
		var v = roadblock[i]   # untyped: it may have been freed meanwhile (assigning that to a typed var errors)
		if not is_instance_valid(v) or (v as Vehicle).global_position.distance_to(player.global_position) > 250.0:
			if is_instance_valid(v):
				v.queue_free()
			roadblock.remove_at(i)

func _stand_down() -> void:
	seen_timer = 0.0
	for v in cars:
		if is_instance_valid(v) and v.ai:
			v.siren_on = false
			v.ai.goal = VehicleAI.Goal.WANDER
			v.ai.desired = 14.0

## a unit car goes away - unless the player has stolen it and sits in it: it was deleted together with him (his
## body hangs on the seat) when the wanted level was cleared, and the game closed
func _dismiss(v: Variant) -> void:
	if not is_instance_valid(v):
		return
	var car := v as Vehicle
	if car.driver == null:
		car.queue_free()
	else:
		car.siren_on = false
		GameWorld.instance.spawner.track_loose(car)

## Wipe all units (on bust/death/mission reset)
func reset_all() -> void:
	for v in cars:
		_dismiss(v)
	cars.clear()
	for c in cops:
		if is_instance_valid(c):
			peds.recycle(c)
	cops.clear()
	for v in roadblock:
		_dismiss(v)
	roadblock.clear()
	if heli:
		heli.queue_free()
		heli = null
	Game.set_wanted(0)
