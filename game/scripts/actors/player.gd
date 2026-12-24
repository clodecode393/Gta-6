class_name Player
extends CharacterBody3D
## The protagonist: on-foot movement, swimming, vehicles, combat, camera.

signal died
signal entered_vehicle(v: Vehicle)
signal exited_vehicle(v: Vehicle)

const WALK := 1.7
const RUN := 4.6
const SPRINT := 7.4
const CROUCH := 1.6
const SWIM := 2.3
const JUMP_V := 5.4
const GRAVITY := 18.0

var body: Humanoid
var cam_pivot: Node3D
var cam_pitch: Node3D
var spring: SpringArm3D
var camera: Camera3D
var emote := ""           # dancing, talking, hands up: goes on until the player moves or the time is up
var _emote_t := 0.0
var hands_full := false      # (a fire hose: no gun meanwhile)
var work_anim := ""        # set by jobs while the player holds E (repairs, first aid, site work)
var yaw := 0.0
var pitch := -0.15
var vehicle: Vehicle = null
var crouching := false
var swimming := false
var aiming := false
var stamina := 1.0
var input_enabled := true
var autopilot := Callable()     # somebody else at the wheel for a while: (vehicle, delta), see RaceWorld, TestGround
var dead := false
var _fire_cd := 0.0
var _step_t := 0.0
var _regen_t := 0.0
var weapon_node: MeshInstance3D
var hand_attach: BoneAttachment3D
var ammo_in_mag := {}
var _cam_mode := 0
var _veh_cam_yaw := 0.0
var _mouse_idle := 10.0
var _last_hit := 0.0
var _enter_t := 0.0
var cutscene := false
var indoor := false
var train_car: Node3D = null    # riding a train (see Railway): the player sits in this car
var train_local := Vector3(0, 1.2, 0)   # where in the car (outside it when hanging on like a train surfer)
var ride: Object = null          # in an airliner (AirFlight): it moves the player and the camera
var _fling_t := 0.0             # tumbling through the air after coming off a train
var _shoot_face_t := 0.0        # keeps facing where the camera looks for a moment after a shot
var rpg_lock: Node3D = null      # vehicle locked on by the RPG while aiming (rockets home onto it)
var _lock_t := 0.0
var _spin := 0.0                 # minigun barrels spinning up
var _shake := 0.0
var _ride_layers := Vector2i.ZERO
var _land_v := 0.0

func _ready() -> void:
	add_to_group("player")
	add_to_group("damageable")
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PROP | Layers.PED
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	body = Humanoid.new()
	add_child(body)
	body.rotation.y = 0.0  # mesh faces -Z like the parent node
	apply_look()
	hand_attach = BoneAttachment3D.new()
	hand_attach.bone_name = "hand_r"
	body.skeleton.add_child(hand_attach)
	weapon_node = MeshInstance3D.new()
	weapon_node.position = Vector3(0, -0.08, -0.02)
	weapon_node.rotation = Vector3(-PI * 0.5, 0, 0)
	hand_attach.add_child(weapon_node)
	_setup_camera()
	_update_weapon_mesh()
	yaw = Game.player_yaw

func apply_look() -> void:
	var a := Game.appearance
	var o := Game.outfit
	body.set_look({"body": a.get("body", "m"), "skin": Color(String(a.get("skin", "d9a37a"))), "hair": a.get("hair", "short"),
		"hair_color": Color(String(a.get("hair_color", "1a120c"))), "shirt": Color(String(o.get("shirt_color", "3a6fb0"))),
		"pants": Color(String(o.get("pants_color", "262a40"))), "shoes": Color(String(o.get("shoes_color", "161616"))),
		"hat": bool(o.get("hat", false)), "hat_color": Color(String(o.get("hat_color", "991a1a"))),
		"sleeves": int(o.get("sleeves", 1)), "legs": int(o.get("legs", 1)), "height": float(a.get("height", 1.0))})

func _setup_camera() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.top_level = true
	add_child(cam_pivot)
	cam_pitch = Node3D.new()
	cam_pivot.add_child(cam_pitch)
	spring = SpringArm3D.new()
	spring.spring_length = 3.6
	# cars too: otherwise the camera slid into a car standing next to the player and its upper half vanished
	spring.collision_mask = Layers.WORLD | Layers.PROP | Layers.VEHICLE
	spring.margin = 0.25
	var sph := SphereShape3D.new()
	sph.radius = 0.25
	spring.shape = sph
	spring.add_excluded_object(get_rid())
	cam_pitch.add_child(spring)
	camera = Camera3D.new()
	camera.far = 6000.0
	camera.near = 0.1
	camera.fov = float(Settings.g("fov"))
	spring.add_child(camera)
	camera.make_current()
	Settings.changed.connect(func() -> void: camera.fov = float(Settings.g("fov")))

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or cutscene:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.device != InputEvent.DEVICE_ID_EMULATION:
		look((event as InputEventMouseMotion).relative * float(Settings.g("mouse_sens")) * 0.01)
	if train_car != null:
		if ride != null and event.is_action_pressed("camera_toggle"):
			ride.next_camera()
		return   # on a train: only looking around; getting off is offered at the stations
	if vehicle and vehicle.kind == "plane" and event.is_action_pressed("landing_gear"):
		var ge := vehicle.toggle_gear()
		Game.notify.emit(ge if ge != "" else ("Шасси выпускается" if vehicle.gear_down else "Шасси убирается"), 1.8)
		return      # (the same key sets off the mines on foot)
	if vehicle and vehicle.kind == "plane" and event.is_action_pressed("flaps"):
		vehicle.flaps = (vehicle.flaps + 1) % 3
		Game.notify.emit(["Закрылки убраны", "Закрылки: взлёт", "Закрылки: посадка"][vehicle.flaps], 1.8)
		Audio.play("ui_click", -8.0)
		return
	if event.is_action_pressed("detonate"):
		var nb := GameWorld.instance.projectiles.detonate_all(self) if GameWorld.instance and GameWorld.instance.projectiles else 0
		if nb == 0 and GameWorld.instance and GameWorld.instance.missions and GameWorld.instance.missions.detonate_mission():
			Audio.play_at("detonator", global_position, -4.0)   # the charge on the bank vault (story)
		elif nb == 0:
			Game.notify.emit("Нет заложенных мин C4", 1.5)
		else:
			Audio.play_at("detonator", global_position, -4.0)
	if event.is_action_pressed("enter_vehicle"):
		if vehicle:
			exit_vehicle()
		elif GameWorld.instance and GameWorld.instance.railway and nearest_vehicle(4.0) == null and GameWorld.instance.railway.try_grab():
			pass   # hanging on to a train from the outside
		else:
			try_enter_vehicle()
	elif event.is_action_pressed("camera_toggle"):
		_cam_mode = (_cam_mode + 1) % 3
	elif vehicle:
		if event.is_action_pressed("horn"):
			if vehicle.is_police or bool(vehicle.spec.get("siren", false)):
				vehicle.siren_on = not vehicle.siren_on
			else:
				vehicle.honk()
		elif event.is_action_pressed("headlights"):
			vehicle.headlights_manual = 1 if vehicle.headlights_manual != 1 else 0
		elif event.is_action_pressed("indicator_left"):
			vehicle.indicator = 0 if vehicle.indicator == -1 else -1
		elif event.is_action_pressed("indicator_right"):
			vehicle.indicator = 0 if vehicle.indicator == 1 else 1
		elif event.is_action_pressed("radio_next") or (event.is_action_pressed("weapon_next") and not aiming):
			_radio(1)
		elif event.is_action_pressed("radio_prev") or event.is_action_pressed("weapon_prev"):
			_radio(-1)
	else:
		if event.is_action_pressed("weapon_next"):
			_cycle_weapon(1)
		elif event.is_action_pressed("weapon_prev"):
			_cycle_weapon(-1)
		elif event.is_action_pressed("reload"):
			_reload()
		elif event.is_action_pressed("crouch") and not swimming:
			crouching = not crouching

## turns the camera (radians); slower through the sights
func look(d: Vector2) -> void:
	if not input_enabled or cutscene:
		return
	d *= 0.5 if aiming else 1.0
	if aiming and Weapons.DATA.get(Game.current_weapon, {}).get("scope", false):
		d *= 0.35
	yaw -= d.x
	pitch = clampf(pitch - d.y * (-1.0 if Settings.g("invert_y") else 1.0), -1.25, 0.9)
	_mouse_idle = 0.0

func _radio(dir: int) -> void:
	if vehicle and vehicle.kind in ["car", "bike", "boat"] and not (vehicle.kind == "bike" and vehicle.is_bicycle()):
		var n := Audio.radio_cycle(dir)
		Audio.radio_enable(Audio.radio_station >= 0)
		Game.notify.emit("📻 " + n, 2.0)

# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	if dead:
		return
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_mouse_idle += delta
	_regen(delta)
	if train_car != null:
		if is_instance_valid(train_car) and ride != null:
			velocity = Vector3.ZERO      # (AirFlight puts him where he is, once a frame)
			Game.player_pos = global_position
			return
		if is_instance_valid(train_car):
			global_position = train_car.global_transform * train_local
			velocity = Vector3.ZERO
			Game.player_pos = global_position
			Game.player_yaw = yaw
			return
		leave_train(global_position + Vector3(0, 2.0, 0), yaw)
	if vehicle:
		_drive(delta)
	else:
		_on_foot(delta)
		_check_vehicle_hits()
	Game.player_pos = global_position
	Game.player_yaw = yaw

## the right stick of a gamepad turns the camera; its triggers are gas and brake at the wheel
static func pad_axis(a: JoyAxis) -> float:
	var best := 0.0
	for d in Input.get_connected_joypads():
		var v := Input.get_joy_axis(d, a)
		if absf(v) > absf(best):
			best = v
	return best if absf(best) > 0.15 else 0.0

func _process(delta: float) -> void:
	if not Input.get_connected_joypads().is_empty():
		var st := Vector2(pad_axis(JOY_AXIS_RIGHT_X), pad_axis(JOY_AXIS_RIGHT_Y))
		if st != Vector2.ZERO:
			look(st * st.length() * delta * Vector2(3.2, 2.2))
	_update_camera(delta)
	_update_lock(delta)
	if camera:
		if _shake > 0.001:
			_shake = move_toward(_shake, 0.0, delta * 1.5)
			camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.35
			camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.35
		elif camera.h_offset != 0.0 or camera.v_offset != 0.0:
			camera.h_offset = 0.0
			camera.v_offset = 0.0

## a blast nearby shakes the camera
func shake(amount: float) -> void:
	_shake = maxf(_shake, clampf(amount, 0.0, 1.0))

## RPG lock-on: aiming at a vehicle (helicopters and planes first) holds it for 0.6 s, then it is locked
func _update_lock(delta: float) -> void:
	var d: Dictionary = Weapons.DATA.get(Game.current_weapon, {})
	if not (aiming and d.get("lock", false) and vehicle == null and train_car == null):
		rpg_lock = null
		_lock_t = 0.0
		return
	var fwd := -camera.global_basis.z
	var from := camera.global_position
	var best: Vehicle = null
	var best_a := deg_to_rad(10.0)
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v.health <= 0.0:
			continue
		var to := v.global_position + Vector3(0, 1.0, 0) - from
		var dist := to.length()
		if dist < 8.0 or dist > 450.0:
			continue
		var a := fwd.angle_to(to)
		if v.kind in ["heli", "plane"]:
			a *= 0.5   # aircraft are the RPG's main prey
		if a < best_a:
			best_a = a
			best = v
	if best != rpg_lock:
		rpg_lock = best
		_lock_t = 0.0
	elif best != null:
		_lock_t += delta

func rpg_locked() -> bool:
	return rpg_lock != null and is_instance_valid(rpg_lock) and _lock_t >= 0.6

func _regen(delta: float) -> void:
	_regen_t += delta
	if _regen_t > 1.0:
		_regen_t = 0.0
		if Game.health < 50.0 and Time.get_ticks_msec() / 1000.0 - _last_hit > 8.0:
			Game.set_health(Game.health + 1.0, Game.armor)

func _input_dir() -> Vector2:
	if not input_enabled or cutscene or _fling_t > 0.0:
		return Vector2.ZERO
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")

## thrown off a train: hurt by the speed, tumbling for a moment with no control
func fling(speed: float) -> void:
	_fling_t = 1.4
	var k := clampf(speed / 97.0, 0.0, 1.2)
	take_damage(k * k * 140.0 + (6.0 if speed > 3.0 else 0.0), null)
	body.play("fall", 0.1)
	Audio.play_at("hit_body", global_position, 0.0)

func _on_foot(delta: float) -> void:
	if _fling_t > 0.0:
		_fling_t -= delta
	var water_y := VPhys.water_height(global_position.x, global_position.z)
	var ground_y := GameWorld.gen_height(global_position.x, global_position.z)
	swimming = (water_y - ground_y) > 1.3 and global_position.y < water_y - 0.9 and not indoor
	if swimming:
		crouching = false
		_land_v = 0.0   # the water broke the fall (its speed was kept and killed him on the first step ashore)
	var dir2 := _input_dir()
	var basis_yaw := Basis(Vector3.UP, yaw)
	var move := basis_yaw * Vector3(dir2.x, 0, dir2.y)
	if move.length() > 1.0:
		move = move.normalized()
	aiming = input_enabled and not cutscene and Input.is_action_pressed("aim") and not swimming
	var sprint := Input.is_action_pressed("sprint") and move.length() > 0.1 and not crouching and input_enabled
	var walk := Input.is_action_pressed("walk")
	var spd := RUN
	if swimming:
		spd = SWIM * (1.6 if sprint and stamina > 0.05 else 1.0)
	elif crouching:
		spd = CROUCH
	elif aiming:
		spd = WALK * 1.2
	elif walk:
		spd = WALK
	elif sprint and stamina > 0.05:
		spd = SPRINT
	if sprint and move.length() > 0.1:
		stamina = maxf(0.0, stamina - delta * 0.12 * (1.0 - 0.06 * Progress.skill_level("stamina")))
		Progress.train("stamina", delta * 0.0012)
	else:
		stamina = minf(1.0, stamina + delta * 0.2)
	var target_v := move * spd
	var accel := 12.0 if is_on_floor() or swimming else 3.0
	velocity.x = move_toward(velocity.x, target_v.x, accel * delta * maxf(spd, 2.0))
	velocity.z = move_toward(velocity.z, target_v.z, accel * delta * maxf(spd, 2.0))
	if swimming:
		var surf := water_y - 1.25
		velocity.y = (surf - global_position.y) * 3.0
		if Input.is_action_pressed("crouch"):
			velocity.y = -2.0
	else:
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
			_land_v = minf(_land_v, velocity.y)
		elif input_enabled and not cutscene and Input.is_action_just_pressed("jump") and not crouching:
			velocity.y = JUMP_V
			body.play("jump", 0.1)
			Audio.play_at("step_0", global_position, -6.0)
	var was_air := not is_on_floor()
	var want := Vector3(velocity.x, 0.0, velocity.z)
	move_and_slide()
	if not swimming and not was_air and want.length() > 0.5:
		_step_up(want * delta)
	if was_air and is_on_floor() and _land_v < -14.0:
		take_damage((-_land_v - 14.0) * 6.0, null)
		Audio.play_at("jump_land", global_position)
	if is_on_floor():
		_land_v = 0.0
	Game.stats["distance_walked"] = float(Game.stats["distance_walked"]) + Vector2(velocity.x, velocity.z).length() * delta
	# face the aim direction while aiming or shooting (strafing, stepping back), or standing with a gun
	# in hand; otherwise face where the character goes: running towards the camera with a gun is not
	# walking backwards
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var armed := is_armed()
	if armed and input_enabled and Input.is_action_pressed("attack"):
		_shoot_face_t = 0.8
	_shoot_face_t = maxf(0.0, _shoot_face_t - delta)
	if aiming or (armed and (_shoot_face_t > 0.0 or hspeed < 0.6)):
		rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 18.0, 0.0, 1.0))
	elif hspeed > 0.3:
		rotation.y = lerp_angle(rotation.y, atan2(-velocity.x, -velocity.z), clampf(delta * 10.0, 0.0, 1.0))
	_animate(hspeed, delta)
	if not hands_full and (aiming or Input.is_action_pressed("attack")):
		_combat(delta)
	if global_position.y < -40.0:
		GameWorld.instance.respawn("hospital")

func play_emote(name: String, secs := 9999.0) -> void:
	emote = name
	_emote_t = secs
	body.play(name, 0.2)

func _animate(hspeed: float, delta: float) -> void:
	if body.anim.current_animation == "punch" and body.anim.is_playing():
		return
	body.rotation.x = 0.0
	body.position.y = 0.0
	if swimming:
		if hspeed > 0.5:
			body.play("swim", 0.3, clampf(hspeed / SWIM, 0.6, 1.6))
			body.rotation.x = -1.2
			body.position.y = 0.9
		else:
			body.play("swim_idle", 0.3)
		_step_t += delta * hspeed
		if _step_t > 2.0:
			_step_t = 0.0
			Audio.play_at("swim_stroke", global_position, -4.0, randf_range(0.9, 1.1))
		return
	if not is_on_floor() and velocity.y < -3.0:
		body.play("fall", 0.3)
		return
	if not is_on_floor():
		return
	if work_anim != "" and hspeed < 0.6:
		body.play(work_anim, 0.2)
		return
	if emote != "":
		_emote_t -= delta
		if _emote_t <= 0.0 or _input_dir() != Vector2.ZERO or aiming or crouching or (input_enabled and Input.is_action_pressed("attack")):
			emote = ""
		else:
			body.play(emote, 0.2)
			return
	var armed := is_armed()
	# firing from the hip raises the gun too (it used to shoot with the arm hanging down)
	var gun_up := aiming or (armed and input_enabled and not cutscene and Input.is_action_pressed("attack"))
	if armed and not gun_up and not crouching and hspeed > 0.3:
		# facing the camera: forwards = normal gait, sideways / backwards = stepping with the gun up
		var lv2 := global_basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
		if -lv2.z < 0.7 * hspeed:
			var sp2 := clampf(hspeed / WALK, 0.6, 1.8)
			body.play("aim_walk", 0.15, sp2 if -lv2.z >= -0.3 * hspeed else -sp2)
			return
	if gun_up and armed:
		if hspeed > 0.3:
			# body keeps facing the aim direction; legs step forwards or backwards
			var lv := global_basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
			var sp := clampf(hspeed / WALK, 0.6, 1.6)
			body.play("aim_walk", 0.15, sp if -lv.z >= -0.3 * hspeed else -sp)
		else:
			body.play("aim", 0.15)
	elif crouching:
		body.play("crouch_walk" if hspeed > 0.3 else "crouch", 0.25, clampf(hspeed / CROUCH, 0.5, 1.4))
	elif hspeed < 0.25:
		body.play("idle", 0.25)
	elif hspeed < 2.6:
		body.play("walk", 0.25, hspeed / WALK * 0.9)
	elif hspeed < 5.8:
		body.play("run", 0.2, hspeed / RUN)
	else:
		body.play("sprint", 0.2, hspeed / SPRINT * 1.05)
	# footsteps
	if hspeed > 0.5:
		_step_t += delta * hspeed
		var stride := 0.75 if hspeed < 3.0 else 1.1
		if _step_t > stride:
			_step_t = 0.0
			var grass := not WorldGen.is_city(WorldGen.district_at(global_position.x, global_position.z))
			Audio.play_at(("step_grass_%d" % (randi() % 2)) if grass else ("step_%d" % (randi() % 4)), global_position, -10.0 + hspeed, randf_range(0.9, 1.1), 30.0)

# ------------------------------------------------------------------ camera
func _update_camera(delta: float) -> void:
	if cam_pivot == null or cutscene:
		return
	if ride != null and train_car != null:
		ride.camera(delta)
		return
	if train_car != null:
		# riding a train: an orbiting camera outside the car (the walls of the car must not pull it in)
		cam_pivot.rotation = Vector3(0, yaw, 0)
		cam_pitch.rotation.x = pitch
		cam_pivot.global_position = cam_pivot.global_position.lerp(train_car.global_position + Vector3(0, 3.0, 0), clampf(delta * 10.0, 0.0, 1.0))
		spring.collision_mask = Layers.WORLD
		spring.spring_length = lerpf(spring.spring_length, 15.0, clampf(delta * 3.0, 0.0, 1.0))
		spring.position = Vector3(0, 1.5, 0)
		return
	if vehicle:
		var v := vehicle
		var vy := v.global_rotation.y
		var dist := 6.5
		var h := 2.2
		match v.kind:
			"bike": dist = 4.2; h = 1.8
			"heli": dist = 13.0; h = 4.0
			"plane": dist = 16.0; h = 4.0
			"boat": dist = 9.0; h = 3.0
		var sz: Vector3 = v.data["size"]
		if v.model_id == "swat" or String(v.spec.get("cls", "")) in ["bus", "truck"]:
			dist = 12.0; h = 4.0
		if v.spec.has("atl") and v.kind in ["boat", "plane"]:
			dist = maxf(dist, sz.z * 1.05 + 4.0); h = maxf(h, sz.z * 0.22)
		if _cam_mode == 1:
			dist *= 1.5; h *= 1.4
		# (a crane, a ladder or a water cannon is aimed with the camera: it stays where it was left)
		if _mouse_idle > 1.5 and not (v.rig != null and v.rig.bed in ["fire", "ladder", "crane"] and absf(v.speed) < 1.5):
			var vel := v.linear_velocity
			var target_yaw := vy
			if Vector2(vel.x, vel.z).length() > 4.0 and v.speed < -1.0:
				target_yaw = vy
			yaw = lerp_angle(yaw, target_yaw, clampf(delta * 2.5, 0.0, 1.0))
			pitch = lerpf(pitch, -0.12, clampf(delta * 2.0, 0.0, 1.0))
		if Input.is_action_pressed("look_back"):
			cam_pivot.rotation = Vector3(0, vy + PI, 0)
		else:
			cam_pivot.rotation = Vector3(0, yaw, 0)
		cam_pitch.rotation.x = pitch
		cam_pivot.global_position = cam_pivot.global_position.lerp(v.global_position + Vector3(0, h * 0.5, 0), clampf(delta * 12.0, 0.0, 1.0))
		spring.spring_length = lerpf(spring.spring_length, dist, clampf(delta * 4.0, 0.0, 1.0))
		spring.position = Vector3(0, h * 0.5, 0)
		camera.fov = lerpf(camera.fov, float(Settings.g("fov")) + clampf(absf(v.speed) * 0.25, 0.0, 14.0), clampf(delta * 2.0, 0.0, 1.0))
		var inside := _cam_mode == 2 and v.kind in ["car", "bike"]
		v.set_interior_view(inside and v.kind == "car")
		if inside:
			spring.spring_length = 0.0
			spring.position = Vector3.ZERO   # the chase-camera lift (h / 2) put the eye 1.1 m above the roof
			# eye height under the roof (it used to sit above the roof of a low car: no car in view)
			var seat_y: float = (v.data["seat"] as Vector3).y
			var roof_y: float = float(v.data["center_y"]) + sz.y * 0.5
			var eye_up := 1.15 if v.kind != "car" else clampf(roof_y - 0.22 - seat_y, 0.5, 1.15)
			cam_pivot.global_position = v.seat_transform() * Vector3(0, eye_up, -0.1)
			cam_pivot.rotation = Vector3(0, vy + (yaw - vy) * 0.0, 0)
			cam_pitch.rotation.x = -0.05
	else:
		cam_pivot.rotation = Vector3(0, yaw, 0)
		cam_pitch.rotation.x = pitch
		var head := global_position + Vector3(0, 1.55 if not crouching else 1.1, 0)
		cam_pivot.global_position = cam_pivot.global_position.lerp(head, clampf(delta * 18.0, 0.0, 1.0))
		var length := 3.4 if _cam_mode == 0 else 5.0
		var side := 0.0
		if aiming:
			length = 1.6
			side = 0.55
		elif is_armed():
			length = 2.7 if _cam_mode == 0 else 4.0
			side = 0.5
		if _cam_mode == 2:
			length = 0.0
			side = 0.0   # first person: the eye, not over the shoulder
		spring.spring_length = lerpf(spring.spring_length, length, clampf(delta * 10.0, 0.0, 1.0))
		spring.position = spring.position.lerp(Vector3(side, 0.15, 0), clampf(delta * 10.0, 0.0, 1.0))
		var scoped: bool = aiming and bool(Weapons.DATA.get(Game.current_weapon, {}).get("scope", false))
		camera.fov = lerpf(camera.fov, 18.0 if scoped else float(Settings.g("fov")) - (12.0 if aiming else 0.0), clampf(delta * 8.0, 0.0, 1.0))
	# first person: no own body in the way (on foot, and in the driver's seat where the arms filled the screen)
	body.visible = not (_cam_mode == 2 and ((vehicle == null and spring.spring_length < 0.3) or (vehicle != null and vehicle.kind in ["car", "bike"])))

# ------------------------------------------------------------------ vehicles
func nearest_vehicle(radius := 4.0) -> Vehicle:
	var best: Vehicle = null
	var bd := radius
	for v in get_tree().get_nodes_in_group("vehicles"):
		var vv := v as Vehicle
		if vv.health <= 0.0:
			continue   # (a wrecked boat was "nearest" and kept the player out of the good one beside it)
		var d := global_position.distance_to(vv.global_position)
		var sz: Vector3 = vv.data["size"]
		d -= maxf(sz.x, sz.z) * 0.35
		if d < bd:
			bd = d
			best = vv
	return best

func try_enter_vehicle() -> void:
	var v := nearest_vehicle()
	if v == null or v.health <= 0.0:
		return
	if Net.world != null and Net.world.on_enter(v):
		return
	if v.npc_driver or v.mode == Vehicle.Mode.TRAFFIC:
		# carjacking
		GameWorld.instance.on_carjack(v, self)
	elif v.mode == Vehicle.Mode.PARKED and v.owned_id < 0 and not v.has_meta("mission") and not v.has_meta("free"):
		# breaking into a parked car may be noticed
		Audio.play_at("glass_break", v.global_position, -6.0)
		GameWorld.instance.report_crime("car_theft", v.global_position, 0.25)
	enter_vehicle(v)

## sit down in a train car (the body is hidden, physics off; the camera orbits the train)
func board_train(car: Node3D, local := Vector3(0, 1.2, 0)) -> void:
	train_car = car
	train_local = local
	_ride_layers = Vector2i(collision_layer, collision_mask)
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	_land_v = 0.0
	aiming = false
	crouching = false
	body.visible = false

## step off the train onto a platform
func leave_train(pos: Vector3, face_yaw: float) -> void:
	train_car = null
	if ride != null:
		ride = null
		rotation = Vector3.ZERO
		cam_pivot.rotation = Vector3(0, face_yaw, 0)
		spring.position = Vector3.ZERO
		spring.spring_length = 3.0
		camera.remove_meta("close")
		work_anim = ""
	if _ride_layers != Vector2i.ZERO:
		collision_layer = _ride_layers.x
		collision_mask = _ride_layers.y
	body.visible = true
	spring.collision_mask = Layers.WORLD | Layers.PROP | Layers.VEHICLE
	global_position = pos
	velocity = Vector3.ZERO
	yaw = face_yaw
	rotation.y = face_yaw
	cam_pivot.global_position = pos + Vector3(0, 1.55, 0)

func enter_vehicle(v: Vehicle) -> void:
	if train_car != null:
		leave_train(v.global_position, yaw)   # (a car from the cheat window during a train ride)
	vehicle = v
	emote = ""
	# driving: only walls stop the camera (traffic passing behind would make it jump in and out)
	spring.collision_mask = Layers.WORLD | Layers.PROP
	v.driver = self
	v.npc_driver = false
	v.ai = null
	v.set_mode(Vehicle.Mode.DRIVEN)
	v.add_to_group("player_vehicle")
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	_land_v = 0.0
	crouching = false
	aiming = false
	body.reparent(v.seat_node, false)
	body.position = Vector3.ZERO
	body.rotation = Vector3.ZERO
	body.play("ride" if v.kind == "bike" else ("drive" if v.kind != "boat" else "sit"), 0.1)
	if v.kind == "car":
		# under the roof: in a low car the seat is on the floor (the head used to stick out)
		var roof := float(v.data["center_y"]) + (v.data["size"] as Vector3).y * 0.5 - v.seat_node.position.y
		var down := 1.37 * body.scale.y - (roof - 0.07)
		if down > 0.0:
			body.position.y = -minf(down, 0.6)
			if down > 0.2:
				body.play("drive_low" if down < 0.55 else "drive_lie", 0.1)
	weapon_node.visible = false
	Audio.play_at("car_door", v.global_position, -2.0)
	yaw = v.global_rotation.y
	if v.kind in ["car", "bike", "boat"] and not (v.kind == "bike" and v.is_bicycle()):
		Audio.radio_enable(true)
		Game.notify.emit("📻 " + Audio.station_name(Audio.radio_station), 2.5)
	entered_vehicle.emit(v)
	_enter_t = Time.get_ticks_msec() / 1000.0

func exit_vehicle(force := false) -> void:
	if vehicle == null:
		return
	var v := vehicle
	if not force and v.kind in ["car", "bike"] and absf(v.speed) > 9.0:
		return
	if not force and v.kind == "heli" and v.global_position.y - GameWorld.gen_height(v.global_position.x, v.global_position.z) > 6.0 and absf(v.speed) < 3.0:
		pass
	var pos := v.exit_position()
	var ground := GameWorld.ground_at(pos + Vector3(0, 3, 0))
	if not is_nan(ground):
		pos.y = maxf(pos.y, ground + 0.05)
	v.driver = null
	v.throttle = 0.0
	v.brake = 0.4 if v.kind != "boat" else 0.0
	v.handbrake = true
	v.steer = 0.0
	v.remove_from_group("player_vehicle")
	spring.collision_mask = Layers.WORLD | Layers.PROP | Layers.VEHICLE   # on foot: never inside a car body
	v.set_interior_view(false)
	vehicle = null
	body.reparent(self, false)
	body.position = Vector3.ZERO
	body.rotation = Vector3.ZERO
	global_position = pos
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PROP | Layers.PED
	_update_weapon_mesh()
	Audio.radio_enable(false)
	Audio.play_at("car_door", v.global_position, -2.0)
	exited_vehicle.emit(v)
	GameWorld.instance.on_vehicle_left(v)

func _drive(delta: float) -> void:
	var v := vehicle
	if not is_instance_valid(v):
		vehicle = null
		spring.collision_mask = Layers.WORLD | Layers.PROP | Layers.VEHICLE
		return
	global_position = v.seat_transform().origin
	var on := input_enabled and not cutscene
	v.throttle = Input.get_action_strength("move_forward") if on else 0.0
	v.brake = Input.get_action_strength("move_back") if on else (0.5 if v.kind != "plane" else 0.0)
	if on and not Input.get_connected_joypads().is_empty() and v.kind != "plane" and v.kind != "heli":
		v.throttle = maxf(v.throttle, pad_axis(JOY_AXIS_TRIGGER_RIGHT))
		v.brake = maxf(v.brake, pad_axis(JOY_AXIS_TRIGGER_LEFT))
	v.steer = (Input.get_action_strength("move_right") - Input.get_action_strength("move_left")) if on else 0.0
	v.handbrake = on and Input.is_action_pressed("jump")
	if not on and v.kind in ["car", "bike"] and absf(v.speed) < 1.5:
		# standing with the controls off: held, or the brake pedal would mean "backwards"
		v.brake = 0.0
		v.handbrake = true
	if v.kind == "bike":
		v.lean = (Input.get_action_strength("bike_lean_back") - Input.get_action_strength("bike_lean_fwd")) if on else 0.0
		v.air_roll = (Input.get_action_strength("roll_right") - Input.get_action_strength("roll_left")) if on else 0.0
		if v.is_bicycle():
			v.handbrake = false   # on a bicycle Space is the bunny hop
			if on and Input.is_action_just_pressed("jump"):
				v.hop = true
	if v.kind == "heli":
		v.lift_input = (Input.get_action_strength("sprint") - Input.get_action_strength("crouch")) if on else -0.3
		v.roll_input = (Input.get_action_strength("roll_right") - Input.get_action_strength("roll_left")) if on else 0.0
	elif v.kind == "plane":
		v.lift_input = (Input.get_action_strength("sprint") - Input.get_action_strength("crouch")) if on else 0.0
		v.roll_input = (Input.get_action_strength("roll_right") - Input.get_action_strength("roll_left")) if on else 0.0
	if autopilot.is_valid() and not cutscene:
		autopilot.call(v, delta)
	if v.health <= 0.0 and v.kind != "boat":
		if Time.get_ticks_msec() / 1000.0 - _enter_t > 1.0:
			take_damage(40.0, null)
			exit_vehicle(true)
	# stats
	Game.stats["distance_driven"] = float(Game.stats["distance_driven"]) + absf(v.speed) * delta

## Climb a low ledge (curb, kerbstone, a stair step) the capsule ran into instead of stopping at it:
## its rounded bottom meets a 15 cm edge at ~58°, steeper than a walkable floor, so the curb acted as a wall.
const STEP_MAX := 0.42
func _step_up(motion: Vector3) -> void:
	var blocked := false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var nrm := c.get_normal()
		if nrm.y < 0.6 and nrm.dot(motion.normalized()) < -0.25:
			blocked = true
			break
	if not blocked:
		return
	var step_motion := motion.normalized() * maxf(motion.length(), 0.12)
	var xf := global_transform
	if test_move(xf, Vector3.UP * STEP_MAX):
		return   # no head room
	var up_xf := xf.translated(Vector3.UP * STEP_MAX)
	if test_move(up_xf, step_motion):
		return   # a real wall: still blocked when lifted
	var fwd_xf := up_xf.translated(step_motion)
	var col := KinematicCollision3D.new()
	if not test_move(fwd_xf, Vector3.DOWN * (STEP_MAX + 0.05), col):
		return   # nothing to stand on (a gap), keep the slide result
	if col.get_normal().y < 0.7:
		return
	var landing := fwd_xf.origin + col.get_travel()
	if landing.y - xf.origin.y < 0.02 or landing.y - xf.origin.y > STEP_MAX:
		return
	global_position = landing
	velocity.y = 0.0
	apply_floor_snap()

## a firearm in hand on foot: the character turns with the camera, the crosshair is always on and the
## camera sits over the right shoulder (not only while aiming with the right mouse button)
func is_armed() -> bool:
	if vehicle != null or swimming or dead or train_car != null or hands_full:
		return false
	var w := Game.current_weapon
	return w != "fists" and Weapons.DATA.has(w) and not Weapons.DATA[w].get("melee", false)

func on_vehicle_impact(dv: float) -> void:
	if dv > 18.0:
		take_damage((dv - 18.0) * 2.0, null)

## being run over by cars while on foot
func _check_vehicle_hits() -> void:
	if Time.get_ticks_msec() / 1000.0 - _last_hit < 0.6:
		return
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		var sp := absf(v.speed) if v.mode != Vehicle.Mode.PARKED else 0.0
		if v.mode == Vehicle.Mode.DRIVEN or v.mode == Vehicle.Mode.WRECK:
			sp = v.linear_velocity.length()
		if sp < 4.0:
			continue
		var lp := v.to_local(global_position + Vector3(0, 0.9, 0))
		var sz: Vector3 = v.data["size"]
		if absf(lp.x) < sz.x * 0.5 + 0.35 and absf(lp.z) < sz.z * 0.5 + 0.35 and lp.y > -0.5 and lp.y < sz.y + 1.5:
			_last_hit = Time.get_ticks_msec() / 1000.0
			take_damage(sp * 3.0, v)
			velocity = (v.linear_velocity if v.mode != Vehicle.Mode.TRAFFIC else -v.global_basis.z * v.speed) * 0.7 + Vector3(0, 4, 0)
			Audio.play_at("hit_body", global_position)
			break

# ------------------------------------------------------------------ combat
func _cycle_weapon(dir: int) -> void:
	var owned := []
	for w in Weapons.ORDER:
		if Game.weapons.has(w):
			owned.append(w)
	if owned.is_empty():
		return
	var i := owned.find(Game.current_weapon)
	Game.current_weapon = owned[(i + dir + owned.size()) % owned.size()]
	_update_weapon_mesh()
	Game.notify.emit("Оружие: " + String(Weapons.DATA[Game.current_weapon]["name"]), 1.5)

func _update_weapon_mesh() -> void:
	weapon_node.mesh = Weapons.mesh(Game.current_weapon)
	weapon_node.visible = weapon_node.mesh != null and vehicle == null and not hands_full

func _reload() -> void:
	var w := Game.current_weapon
	var d: Dictionary = Weapons.DATA[w]
	if not d.has("mag"):
		return
	var total := int(Game.ammo.get(w, 0))
	ammo_in_mag[w] = mini(int(d["mag"]), total)
	_fire_cd = float(d.get("reload", 1.2))
	Audio.play_at("reload", global_position, -4.0)

func mag_ammo(w: String) -> int:
	var d: Dictionary = Weapons.DATA[w]
	if not d.has("mag"):
		return -1
	if not ammo_in_mag.has(w):
		ammo_in_mag[w] = mini(int(d["mag"]), int(Game.ammo.get(w, 0)))
	return mini(int(ammo_in_mag[w]), int(Game.ammo.get(w, 0)))   # never more than there is in all

func _combat(delta: float) -> void:
	if not input_enabled or cutscene or swimming:
		return
	var w := Game.current_weapon
	var d: Dictionary = Weapons.DATA[w]
	if d.has("spin"):
		# the barrels have to spin up before the first round
		_spin = minf(_spin + delta, 1.0) if Input.is_action_pressed("attack") else 0.0
		if _spin < float(d["spin"]):
			return
	var fire := Input.is_action_pressed("attack") if d.get("auto", false) else Input.is_action_just_pressed("attack")
	if not fire or _fire_cd > 0.0:
		return
	_fire_cd = float(d["rate"])
	if d.get("melee", false):
		body.play("punch", 0.05)
		body.anim.seek(0.0)
		body.current = "punch"
		Audio.play_at("punch", global_position, -6.0)
		var fwd := -global_basis.z
		GameWorld.instance.melee_hit(self, global_position + Vector3(0, 1.0, 0) + fwd * 0.9, float(d["range"]), float(d["dmg"]) * (1.0 + 0.08 * Progress.skill_level("strength")))
		return
	if d.has("proj"):
		_fire_projectile(w, d)
		return
	if mag_ammo(w) <= 0:
		if int(Game.ammo.get(w, 0)) > 0:
			_reload()
		else:
			Audio.play_at("empty_click", global_position, -4.0)
		return
	ammo_in_mag[w] = mag_ammo(w) - 1
	Game.ammo[w] = maxi(0, int(Game.ammo.get(w, 0)) - 1)
	Audio.play_at(String(d["sound"]), global_position, 0.0, float(d.get("pitch", 1.0)) * randf_range(0.95, 1.05), 300.0)
	Effects.muzzle(self, Vector3(0.3, 1.4, -0.8))
	var pellets := int(d.get("pellets", 1))
	Progress.train("shoot", 0.0015)
	for k in pellets:
		var from := camera.global_position
		var dir := -camera.global_basis.z
		var spread := float(d["spread"]) * (1.0 if aiming else 1.8) * (1.0 - 0.06 * Progress.skill_level("shoot"))
		dir = (dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
		GameWorld.instance.shoot(self, from + dir * 1.5, dir, float(d["range"]), float(d["dmg"]))
	GameWorld.instance.report_crime("gunshot", global_position, 0.6)

## rockets, launcher grenades, thrown grenades, C4 and mines
func _fire_projectile(w: String, d: Dictionary) -> void:
	if d.has("mag"):
		if mag_ammo(w) <= 0:
			if int(Game.ammo.get(w, 0)) > 0:
				_reload()
			else:
				Audio.play_at("empty_click", global_position, -4.0)
			return
		ammo_in_mag[w] = mag_ammo(w) - 1
	elif int(Game.ammo.get(w, 0)) <= 0:
		Audio.play_at("empty_click", global_position, -4.0)
		return
	Game.ammo[w] = maxi(0, int(Game.ammo.get(w, 0)) - 1)
	var kind := String(d["proj"])
	var fwd := -camera.global_basis.z
	var hand := global_position + Vector3(0, 1.45, 0) - global_basis.z * 0.55 + global_basis.x * 0.25
	var target := _crosshair_point(400.0)
	var aim_dir := (target - hand).normalized()
	var vel := Vector3.ZERO
	match kind:
		"rocket":
			vel = aim_dir * 60.0
			Effects.muzzle(self, Vector3(0.3, 1.45, -1.0))
			Effects.dust(get_tree(), global_position + global_basis.z * 1.2 + Vector3(0, 1.3, 0))
		"grenade_l":
			vel = aim_dir * 34.0 + Vector3(0, 2.5, 0)
			Effects.muzzle(self, Vector3(0.3, 1.4, -0.8))
		"mine":
			hand = global_position - global_basis.z * 0.9
		_:
			# throw: a lob that lands where the crosshair points (up to 40 m away)
			var to := target - hand
			var flat := Vector2(to.x, to.z)
			if flat.length() > 40.0:
				var k := 40.0 / flat.length()
				to = Vector3(to.x * k, clampf(to.y, -10.0, 8.0), to.z * k)
			var tt := clampf(flat.length() / 15.0, 0.35, 1.5)
			vel = to / tt - Vector3(0, -9.8, 0) * 0.5 * tt
			body.play("punch", 0.05)
			body.anim.seek(0.0)
			body.current = "punch"
	if d.has("sound"):
		Audio.play_at(String(d["sound"]), global_position, 0.0, randf_range(0.95, 1.05), 350.0)
	else:
		Audio.play_at("punch", global_position, -14.0, 1.4)
	GameWorld.instance.projectiles.launch(kind, hand, vel, self, rpg_lock if kind == "rocket" and rpg_locked() else null)
	if kind in ["rocket", "grenade_l"]:
		GameWorld.instance.report_crime("gunshot", global_position, 0.8)
		shake(0.25)

## where the crosshair points: the first thing hit along the camera ray (or a point far ahead)
func _crosshair_point(dist: float) -> Vector3:
	var from := camera.global_position
	var dir := -camera.global_basis.z
	# start in front of the character: whatever stands between the shoulder camera and the player (a
	# passer-by, a lamp post behind) must not become the target, or a grenade would fly backwards
	var start := maxf(1.5, from.distance_to(global_position + Vector3(0, 1.4, 0)) + 0.6)
	var q := PhysicsRayQueryParameters3D.create(from + dir * start, from + dir * dist, Layers.WORLD | Layers.VEHICLE | Layers.PED | Layers.PROP)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3) if not hit.is_empty() else from + dir * dist

func take_damage(amount: float, _from: Variant) -> void:
	if dead or amount <= 0.0:
		return
	if GameWorld.instance and (GameWorld.instance.god_mode or GameWorld.instance.respawning):
		return   # (being taken to the hospital or arrested: a hit then left him lying dead for good)
	_last_hit = Time.get_ticks_msec() / 1000.0
	Blood.player_hit(get_tree(), global_position, amount)
	var arm := Game.armor
	var absorbed := minf(arm, amount * 0.7)
	Game.set_health(Game.health - (amount - absorbed), arm - absorbed)
	body.set_flash(0.6)
	get_tree().create_timer(0.12).timeout.connect(func() -> void: body.set_flash(0.0))
	if Game.health <= 0.0:
		_die()

func on_explosion(pos: Vector3, radius: float, _src: Node) -> void:
	var d := global_position.distance_to(pos)
	if d < radius:
		take_damage((1.0 - d / radius) * 120.0, null)

func _die() -> void:
	dead = true
	if vehicle:
		exit_vehicle(true)
	if train_car != null:
		leave_train(global_position, yaw)
	body.play("dead", 0.2)
	body.rotation.x = -PI * 0.5
	body.position.y = 0.25
	died.emit()

func revive() -> void:
	dead = false
	_land_v = 0.0
	emote = ""
	body.rotation = Vector3.ZERO
	body.position = Vector3.ZERO
	body.play("idle", 0.0)
	velocity = Vector3.ZERO
