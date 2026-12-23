class_name ServiceUnit
extends Node3D
## A service car on a call: it drives to the place through the real streets, the crew gets out, walks up, works,
## goes back and drives off. Ambulances (to the player or to somebody hurt), patrols at an accident, tow trucks.

enum St {DRIVE, WALK, WORK, BACK, LEAVE}

var world: GameWorld
var kind := "ambulance"          # ambulance / police / tow
var car: Vehicle
var crew: Array[Ped] = []
var where: Callable              # -> Vector3: the place of the call (it may move)
var on_work: Callable            # called once when the crew is done
var state := St.DRIVE
var t := 0.0
var work_s := 4.0
var _seen := false
var _road := Vector3.ZERO
var _aim_t := 0.0
var _best := INF
var _slow_t := 0.0
var for_player := false

const CAR := {"ambulance": "ambulance", "police": "police", "tow": "tow", "pump": "fire", "ladder": "ladder", "rescue": "rescuer", "amb": "ambulance"}
const LOOK := {"ambulance": "paramedic", "police": "cop", "tow": "mechanic", "pump": "fireman", "ladder": "fireman", "rescue": "rescuer", "amb": "paramedic"}

## "" when the unit is on its way, else why it cannot come
func start(w: GameWorld, what: String, place: Callable, done: Callable, seconds := 4.0) -> String:
	world = w
	kind = what
	where = place
	on_work = done
	work_s = seconds
	var p: Vector3 = where.call()
	var rp := world.gen.nearest_road_point(p)
	_road = rp[2]
	if int(rp[0]) < 0 or Vector2(_road.x - p.x, _road.z - p.z).length() > 90.0 or absf(p.y - _road.y) > 25.0:
		return "К вам не проехать — выйдите ближе к дороге."
	var pl := world.police.player if world.police.player != null else world.player
	if pl == null:
		return "Нет связи."
	var sp := world.police._node_spawn_point(110.0, 280.0)
	if sp.is_empty():
		var n := world.gen.nearest_node(p + Vector3(randf_range(-160, 160), 0, randf_range(-160, 160)))
		if n < 0:
			return "Свободных машин нет, попробуйте позже."
		sp = [-1, n, world.gen.nodes[n]]
	var pos: Vector3 = sp[2]
	var path := world.gen.route(pos, _road)
	var ahead: Vector3 = path[1] if path.size() > 1 else _road
	car = world.spawner.spawn(String(CAR[kind]), pos + Vector3(0, 0.6, 0), atan2(-(ahead.x - pos.x), -(ahead.z - pos.z)), Vehicle.Mode.DRIVEN)
	car.npc_driver = true
	car.siren_on = kind != "tow"
	car.set_meta("mission", "service")
	car.refuel_full()
	car.ai = VehicleAI.new()
	car.ai.set_goto(_road, 24.0 if kind != "tow" else 18.0)
	return ""

func eta() -> int:
	return maxi(1, int(car.global_position.distance_to(_road) / 11.0)) if is_instance_valid(car) else 0

func _physics_process(delta: float) -> void:
	if world == null or car == null:
		return
	if world.interactions.inside != null:
		return                              # the street stands still while the player is indoors
	t += delta
	if not is_instance_valid(car) or (car.health <= 0.0 and state != St.LEAVE) or (car.driver != null and state != St.LEAVE):
		_finish()                           # blown up or stolen from the crew
		return
	var p: Vector3 = where.call()
	match state:
		St.DRIVE:
			_aim_t -= delta
			if _aim_t <= 0.0:
				_aim_t = 3.0
				var rp := world.gen.nearest_road_point(p)
				if (rp[2] as Vector3).distance_to(_road) > 25.0:
					_road = rp[2]
					car.ai.set_goto(_road, 24.0)
			var d := Vector2(car.global_position.x - _road.x, car.global_position.z - _road.z).length()
			var dp := car.global_position.distance_to(p)
			if d < 11.0 or dp < 13.0:
				_stop_here()
			elif _stuck(d, delta) or t > 45.0 and d > 60.0 or t > 60.0:
				# hopelessly stuck somewhere: the next car is closer
				var sp := world.spawner.road_spot(p)
				if not sp.is_empty():
					car.global_transform = Transform3D(Basis(Vector3.UP, float(sp[1])), sp[0])
					car.linear_velocity = Vector3.ZERO
				_stop_here()
		St.WALK:
			var there := true
			for k in crew.size():
				var c := crew[k]
				if not _alive(c):
					continue
				var goal := p + Vector3(0.9 if k % 2 == 0 else -0.9, 0, 0.7)
				if c.global_position.distance_to(goal) > 1.7:
					there = false
					if c.state != Ped.S.GOTO or c.target.distance_to(goal) > 1.0:
						c.target = goal
						c.state = Ped.S.GOTO
						c.speed = 2.6
			if there or t > 22.0:
				state = St.WORK
				t = 0.0
				for c2 in crew:
					if _alive(c2):
						c2.state = Ped.S.IDLE
						c2.timer = 1e9
						c2._face(p - c2.global_position)
						c2.play("crouch" if kind == "ambulance" and not for_player else "talk")
		St.WORK:
			if t > work_s:
				state = St.BACK
				t = 0.0
				if on_work.is_valid():
					on_work.call()
				for c3 in crew:
					if _alive(c3):
						c3.target = car.exit_position()
						c3.state = Ped.S.GOTO
						c3.speed = 2.0
		St.BACK:
			var back := true
			for c4 in crew:
				if _alive(c4) and c4.global_position.distance_to(car.global_position) > 4.5:
					back = false
			if back or t > 16.0:
				_drop_crew()
				state = St.LEAVE
				t = 0.0
				car.siren_on = false
				car.handbrake = false
				car.ai.goal = VehicleAI.Goal.WANDER
				car.ai.desired = 13.0
		St.LEAVE:
			var far := car.global_position.distance_to(world.player.global_position)
			if far > 170.0 or (t > 40.0 and far > 70.0) or t > 100.0 or car.driver != null:
				_finish()

## has it stopped getting closer?
func _stuck(d: float, delta: float) -> bool:
	if d < _best - 4.0 or d > _best + 60.0:      # (the caller has moved on: a new way)
		_best = d
		_slow_t = 0.0
	else:
		_slow_t += delta
	return _slow_t > 14.0

func _alive(c: Variant) -> bool:
	return is_instance_valid(c) and world.peds.peds.has(c) and (c as Ped).is_alive() and (c as Ped).mission_tag == "service"

func _stop_here() -> void:
	car.ai.goal = VehicleAI.Goal.STOP
	if absf(car.speed) > 3.0:
		return
	state = St.WALK
	t = 0.0
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for k in (1 if kind == "tow" else 2):
		var c := world.peds.spawn_npc(car.exit_position() + Vector3(0, 0, k * 1.1), ServiceHub.look_for(String(LOOK[kind]), rng), "service")
		crew.append(c)

func _drop_crew() -> void:
	for c in crew:
		if is_instance_valid(c) and world.peds.peds.has(c) and c.mission_tag == "service" and c.state != Ped.S.DEAD:
			world.peds.recycle(c)
	crew.clear()

func _finish() -> void:
	_drop_crew()
	if for_player and state in [St.DRIVE, St.WALK, St.WORK] and not world.player.dead and not world.respawning:
		world.hud.notify("Бригада до вас не доехала: с машиной что-то случилось. Вызовите ещё раз.", 5.0, Color(1.0, 0.7, 0.5))
	if is_instance_valid(car):
		car.remove_meta("mission")
		car.siren_on = false
		if car.driver != null:
			car.npc_driver = false
			car.ai = null
			world.spawner.track_loose(car)
		elif car.health <= 0.0:
			pass                                # a wreck: the sweeper takes it
		else:
			car.queue_free()
	car = null
	queue_free()
