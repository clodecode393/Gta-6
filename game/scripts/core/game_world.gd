class_name GameWorld
extends Node3D
## Root of a play session: builds the world, owns all gameplay systems and routes events between them.

signal loading(fraction: float, text: String)
signal ready_to_play

static var instance: GameWorld
static var gen_ref: WorldGen

var gen: WorldGen
var builder: WorldBuilder
var sky: SkyWeather
var streamer: Streamer
var traffic: TrafficManager
var peds: PedManager
var police: PoliceManager
var spawner: VehicleSpawner
var interactions: Interactions
var missions: MissionManager
var activities: Activities
var hub: ServiceHub
var jobs: Jobs
var fuel: FuelSystem
var cheats: Cheats
var fx: WorldFX
var tricks: BikeTricks
var player: Player
var hud: HUD
var god_mode := false
var ready_done := false
var _ray := PhysicsRayQueryParameters3D.new()
var _aim_t := 0.0
var respawning := false

static func gen_height(x: float, z: float) -> float:
	return gen_ref.height_at(x, z) if gen_ref else 0.0

static func ground_at(p: Vector3) -> float:
	if instance == null:
		return NAN
	var q := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 60, 0), Layers.WORLD | Layers.PROP)
	var hit := instance.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return NAN
	return (hit["position"] as Vector3).y

func _enter_tree() -> void:
	instance = self

func _exit_tree() -> void:
	if instance == self:
		instance = null

func build_world() -> void:
	var t0 := Time.get_ticks_msec()
	loading.emit(0.02, "Генерация острова Сан-Мирадо...")
	await get_tree().process_frame
	gen = WorldGen.new()
	gen_ref = gen
	gen.generate(Settings.config_dir + "/terrain_cache.bin")
	VehicleAI.gen = gen
	loading.emit(0.25, "Строительство города...")
	await get_tree().process_frame
	builder = WorldBuilder.new()
	builder.name = "World"
	add_child(builder)
	builder.progress.connect(func(f: float, t: String) -> void: loading.emit(f, t))
	await builder.build(gen)
	hub = ServiceHub.new()
	hub.name = "ServiceHub"
	add_child(hub)
	hub.build(gen, builder)
	loading.emit(0.86, "Небо и погода...")
	await get_tree().process_frame
	sky = SkyWeather.new()
	sky.name = "Sky"
	add_child(sky)
	streamer = Streamer.new()
	streamer.name = "Streamer"
	add_child(streamer)
	streamer.setup(gen, builder)
	Vehicle.streamer = streamer
	sky.lamp_positions_cb = streamer.nearest_lamps
	loading.emit(0.9, "Жители и транспорт...")
	await get_tree().process_frame
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.setup(gen)
	peds = PedManager.new()
	peds.name = "Peds"
	add_child(peds)
	peds.setup(gen)
	police = PoliceManager.new()
	police.name = "Police"
	add_child(police)
	police.setup(gen, traffic, peds)
	spawner = VehicleSpawner.new()
	spawner.name = "Vehicles"
	add_child(spawner)
	spawner.setup(gen, streamer, builder.landmarks)
	interactions = Interactions.new()
	interactions.name = "Interactions"
	add_child(interactions)
	interactions.setup(gen)
	loading.emit(0.94, "Персонаж...")
	await get_tree().process_frame
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.died.connect(_on_player_died)
	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(self)
	missions = MissionManager.new()
	missions.name = "Missions"
	add_child(missions)
	missions.setup(self)
	activities = Activities.new()
	activities.name = "Activities"
	add_child(activities)
	activities.setup(self)
	jobs = Jobs.new()
	jobs.name = "Jobs"
	add_child(jobs)
	jobs.setup(self)
	fuel = FuelSystem.new()
	fuel.name = "Fuel"
	add_child(fuel)
	fuel.setup(self)
	cheats = Cheats.new()
	cheats.name = "Cheats"
	add_child(cheats)
	cheats.setup(self)
	hud.attach_cheats()
	fx = WorldFX.new()
	fx.name = "WorldFX"
	add_child(fx)
	fx.setup(self)
	tricks = BikeTricks.new()
	tricks.name = "BikeTricks"
	add_child(tricks)
	tricks.setup(self)
	_place_player()
	loading.emit(0.98, "Загрузка района...")
	await get_tree().process_frame
	var tl := Time.get_ticks_msec()
	builder.force_load(player.global_position)
	print("[world] district around the player loaded in %d ms (%d chunks)" % [Time.get_ticks_msec() - tl, builder.built.size()])
	_unstick_player()
	streamer.force_load(player.global_position)
	await get_tree().process_frame
	await get_tree().process_frame
	print("[world] built in %d ms" % (Time.get_ticks_msec() - t0))
	ready_done = true
	Game.playing = true
	ready_to_play.emit()
	if Game.is_new_game:
		missions.start_story_if_needed()

func _place_player() -> void:
	var pos := Game.player_pos
	var yaw := Game.player_yaw
	if pos == Vector3.INF or not is_finite(pos.x):
		var sp: Array = gen.spawn_points.get(Game.spawn_point, gen.spawn_points.get("castillo", [Vector3(-1500, 5, 300), 0.0]))
		pos = sp[0]
		yaw = float(sp[1])
	var g := gen.height_at(pos.x, pos.z)
	pos.y = maxf(pos.y, g + 0.3)
	player.global_position = pos + Vector3(0, 0.5, 0)
	player.yaw = yaw
	player.rotation.y = yaw

## Old saves may put the player where a building now stands (e.g. the new Castillo district):
## if something solid is above the saved spot, move to the nearest street.
func _unstick_player() -> void:
	var p := player.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 60, 0), p + Vector3(0, 0.3, 0), Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["position"] as Vector3).y < p.y + 2.5:
		return
	var rp := gen.nearest_road_point(p)
	var np: Vector3 = rp[2]
	player.global_position = Vector3(np.x, gen.height_at(np.x, np.z) + 0.6, np.z)
	print("[world] player moved out of a building to the street")

func _process(delta: float) -> void:
	if not ready_done or player == null:
		return
	var cam := get_viewport().get_camera_3d()
	var focus := player.global_position
	if cam:
		builder.update_water(cam.global_position)
	streamer.center = focus
	sky.player_pos = focus
	sky.indoor = interactions.inside != null
	traffic.center = focus
	VPhys.time = sky._t
	VPhys.wave_h = float(sky.cur.get("wave", 0.5))
	peds.raining = float(sky.cur.get("rain", 0.0)) > 0.3
	# aiming at pedestrians makes them react
	_aim_t -= delta
	if _aim_t <= 0.0 and player.aiming and player.vehicle == null and Game.current_weapon != "fists":
		_aim_t = 0.3
		var from := player.camera.global_position
		_ray.from = from
		_ray.to = from - player.camera.global_basis.z * 40.0
		_ray.collision_mask = Layers.PED | Layers.WORLD
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		if not hit.is_empty() and hit["collider"] is Ped:
			var p := hit["collider"] as Ped
			if p.cop:
				report_crime("aim_cop", p.global_position, 1.0)
			else:
				peds.on_aimed_at(p)

# ------------------------------------------------------------------ combat resolution
func shoot(shooter: Node, from: Vector3, dir: Vector3, range: float, dmg: float) -> void:
	_ray.from = from
	_ray.to = from + dir * range
	_ray.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PED | Layers.PROP
	var ex := []
	if shooter is CollisionObject3D:
		ex.append((shooter as CollisionObject3D).get_rid())
	if player.vehicle:
		ex.append(player.vehicle.get_rid())
	_ray.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	_ray.exclude = []
	var end := from + dir * range
	if not hit.is_empty():
		end = hit["position"]
		var col: Object = hit["collider"]
		if col is Ped:
			var p := col as Ped
			p.take_hit(dmg, from, shooter == player)
			if shooter == player and p.mission_tag != "event_thief":
				report_crime("cop_assault" if p.cop else "assault", p.global_position, 0.8)
		elif col is Vehicle:
			var v := col as Vehicle
			v.damage(dmg * 0.9, "bullet")
			Effects.sparks(get_tree(), end)
			Audio.play_at("bullet_impact", end, -4.0, randf_range(0.9, 1.2))
			if v.mode == Vehicle.Mode.TRAFFIC and v.npc_driver:
				# driver panics and floors it (becomes dynamic fleeing car)
				traffic.release(v)
				v.set_mode(Vehicle.Mode.DRIVEN)
				var ai := VehicleAI.new()
				ai.set_flee(player, 30.0)
				v.ai = ai
				spawner.track_loose(v)
		else:
			Effects.dust(get_tree(), end)
			Audio.play_at("bullet_impact", end, -8.0, randf_range(0.9, 1.3))
	_tracer(from, end)

## bullet tracers from a small pool sharing one mesh and material (each shot used to build a new
## ImmediateMesh + material + node and free them 50 ms later)
var _tracers: Array[MeshInstance3D] = []
var _tracer_i := 0
func _tracer(a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.2:
		return
	if _tracers.is_empty():
		var bm := BoxMesh.new()
		bm.size = Vector3(0.025, 0.025, 1.0)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.9, 0.5)
		bm.material = m
		for i in 16:
			var t := MeshInstance3D.new()
			t.mesh = bm
			t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			t.visible = false
			add_child(t)
			_tracers.append(t)
	var mi := _tracers[_tracer_i % _tracers.size()]
	_tracer_i += 1
	var dir := (b - a) / len
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(dir, up).scaled_local(Vector3(1, 1, len)), (a + b) * 0.5)
	mi.visible = true
	mi.set_meta("until", Time.get_ticks_msec() + 50)
	get_tree().create_timer(0.06).timeout.connect(func() -> void:
		if is_instance_valid(mi) and Time.get_ticks_msec() >= int(mi.get_meta("until", 0)):
			mi.visible = false)

func melee_hit(attacker: Node, pos: Vector3, range: float, dmg: float) -> void:
	var p := peds.nearest_ped(pos, range)
	if p:
		p.take_hit(dmg, attacker.global_position if attacker is Node3D else pos, attacker == player)
		Audio.play_at("punch", pos, 0.0)
		if attacker == player and p.mission_tag != "event_thief":
			report_crime("cop_assault" if p.cop else "assault", pos, 0.5)
			if p.health > 0.0 and dmg >= 14.0:
				p.knock((p.global_position - player.global_position).normalized() * 2.5, true)

func report_crime(type: String, pos: Vector3, witness_chance: float) -> void:
	if jobs and jobs.job == "police" and type in ["car_theft", "carjack", "gunshot"]:
		return
	if cheats and cheats.invisible:
		return   # cheat: no witnesses can see the player
	if missions and missions.suppress_police:
		return
	police.crime(type, pos, witness_chance)

func on_carjack(v: Vehicle, _p: Player) -> void:
	traffic.release(v)
	if v.npc_driver:
		var look := Humanoid.random_look(RandomNumberGenerator.new())
		var np := peds.spawn_npc(v.exit_position(), look)
		np.state = Ped.S.FLEE
		np.threat = player.global_position
		np.timer = 12.0
		np.mission_tag = ""
		peds.show_bubble(np, np.bark("driver"))
		if v.is_police:
			report_crime("cop_assault", v.global_position, 1.0)
		else:
			report_crime("carjack", v.global_position, 0.5)
		Game.stats["cars_stolen"] = int(Game.stats["cars_stolen"]) + 1

func on_vehicle_left(v: Vehicle) -> void:
	spawner.track_loose(v)

func on_ped_killed(_p: Ped) -> void:
	pass

# ------------------------------------------------------------------ death / arrest / respawn
func _on_player_died() -> void:
	if respawning:
		return
	respawning = true
	Game.stats["deaths"] = int(Game.stats["deaths"]) + 1
	hud.big_message("ВЫ ПОГИБЛИ", Color(0.85, 0.1, 0.1), 4.0)
	Engine.time_scale = 0.4
	missions.fail_active("Вы погибли")
	await get_tree().create_timer(1.6).timeout
	Engine.time_scale = 1.0
	await hud.fade(1.0, 0.6)
	var bill := mini(int(Game.money * 0.05) + 200, 3000)
	Game.add_money(-mini(bill, Game.money), "Счёт из больницы")
	police.reset_all()
	respawn("hospital")
	Game.set_health(Game.max_health, 0.0)
	player.revive()
	Audio.play_voice("gen_wasted")
	await hud.fade(0.0, 0.8)
	respawning = false

func busted() -> void:
	if respawning or player.dead:
		return
	respawning = true
	Game.stats["arrests"] = int(Game.stats["arrests"]) + 1
	player.input_enabled = false
	player.body.play("hands_up", 0.2)
	hud.big_message("АРЕСТОВАН", Color(0.2, 0.5, 1.0), 4.0)
	missions.fail_active("Вас арестовали")
	await get_tree().create_timer(2.0).timeout
	await hud.fade(1.0, 0.6)
	var fine := mini(int(Game.money * 0.1) + 500, 5000)
	Game.add_money(-mini(fine, Game.money), "Штраф полиции")
	var keep := {"fists": 1}
	Game.weapons = keep
	Game.ammo = {}
	Game.current_weapon = "fists"
	player._update_weapon_mesh()
	police.reset_all()
	respawn("police")
	player.input_enabled = true
	Audio.play_voice("gen_busted")
	await hud.fade(0.0, 0.8)
	respawning = false

func respawn(kind: String) -> void:
	if fuel:
		fuel.clear_debt()
	var best: Dictionary = {}
	var bd := 1e12
	for p in gen.pois:
		if String(p["type"]) == kind:
			var d := (p["pos"] as Vector3).distance_squared_to(player.global_position)
			if d < bd:
				bd = d
				best = p
	if player.vehicle:
		player.exit_vehicle(true)
	if interactions.inside:
		interactions.leave_interior(true)
	var pos: Vector3 = best.get("pos", Vector3(-1500, 5, 300))
	var f: Vector2 = best.get("face", Vector2(0, 1))
	teleport(pos + Vector3(f.x, 0.3, f.y) * 4.0, atan2(f.x, f.y))
	Game.time_hours = fmod(Game.time_hours + 6.0, 24.0)

func teleport(pos: Vector3, yaw: float) -> void:
	builder.force_load(pos)
	streamer.force_load(pos)
	var g := ground_at(pos + Vector3(0, 30, 0))
	if not is_nan(g):
		pos.y = maxf(pos.y, g + 0.1)
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.yaw = yaw
	player.rotation.y = yaw
	player.cam_pivot.global_position = pos + Vector3(0, 1.6, 0)

## save helper (refuses while wanted / on mission)
func try_save(slot: int) -> bool:
	if Game.wanted > 0:
		Game.notify.emit("Нельзя сохраниться в розыске!", 3.0)
		return false
	if missions.active != null:
		Game.notify.emit("Нельзя сохраниться во время миссии!", 3.0)
		return false
	if fuel and not fuel.debt.is_empty():
		Game.notify.emit("Сначала оплатите топливо на заправке!", 3.0)
		return false
	if player.vehicle:
		Game.player_pos = player.vehicle.exit_position()
	else:
		Game.player_pos = player.global_position
	spawner.save_owned_state()
	return Game.save_game(slot)
