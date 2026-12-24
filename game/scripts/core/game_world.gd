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
var life: Life
var empire: EmpireWorld
var race: RaceWorld
var isle: IsleWorld
var air: AirWorld
var sea: SeaWorld
var overview: Overview
var railway: Railway
var streets: StreetWorld
var cargo: CargoWorld
var city: CityWorld
var space: SpaceWorld
var under: UnderWorld
var ski: SkiWorld
var robo: RoboWorld
var expo: HallWorld
var manor: HallWorld
var resort: OpenSite
var natpark: OpenSite
var coast: OpenSite
var energo: OpenSite
var rescue: RescueWorld
var projectiles: Projectiles
var metro: Metro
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
	if missions and missions.active:
		# its script waits for the next frame, which comes after this world is gone: it has to stop there and not
		# reach for the player and the cars that no longer exist
		missions.active.failed = true
	if instance == self:
		instance = null

func build_world() -> void:
	var t0 := Time.get_ticks_msec()
	loading.emit(0.02, "Генерация острова Сан-Мирадо...")
	await get_tree().process_frame
	Late.warm()
	print("[world] late classes: %d ms" % (Time.get_ticks_msec() - t0))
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
	railway = Railway.new()
	railway.name = "Railway"
	add_child(railway)
	railway.setup(self)
	metro = Metro.new()
	metro.name = "Metro"
	add_child(metro)
	metro.setup(self)
	projectiles = Projectiles.new()
	projectiles.name = "Projectiles"
	add_child(projectiles)
	projectiles.setup(self)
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
	life = Life.new()
	life.name = "Life"
	add_child(life)
	life.setup(self)
	empire = EmpireWorld.new()
	empire.name = "Empire"
	add_child(empire)
	empire.setup(self)
	isle = IsleWorld.new()
	isle.name = "Isles"
	add_child(isle)
	isle.setup(self)
	air = AirWorld.new()
	air.name = "Air"
	air.process_priority = -10
	add_child(air)
	air.setup(self)
	sea = SeaWorld.new()
	sea.name = "Sea"
	add_child(sea)
	sea.setup(self)
	streets = StreetWorld.new()
	streets.name = "Streets"
	add_child(streets)
	streets.setup(self)
	cargo = CargoWorld.new()
	cargo.name = "Cargo"
	add_child(cargo)
	cargo.setup(self)
	rescue = RescueWorld.new()
	rescue.name = "Rescue"
	add_child(rescue)
	rescue.setup(self)
	city = CityWorld.new()
	city.name = "MyCity"
	add_child(city)
	city.setup(self)
	space = SpaceWorld.new()
	space.name = "Space"
	add_child(space)
	space.setup(self)
	under = UnderWorld.new()
	under.name = "Under"
	add_child(under)
	under.setup(self)
	ski = SkiWorld.new()
	ski.name = "Ski"
	add_child(ski)
	ski.setup(self)
	robo = RoboWorld.new()
	robo.name = "Robo"
	add_child(robo)
	robo.setup(self)
	expo = Late.of("ExpoWorld").new()
	expo.name = "Expo"
	add_child(expo)
	expo.setup(self)
	manor = Late.of("ManorWorld").new()
	manor.name = "Manor"
	add_child(manor)
	manor.setup(self)
	resort = Late.of("ResortWorld").new()
	resort.name = "Resort"
	add_child(resort)
	resort.setup(self)
	natpark = Late.of("NatParkWorld").new()
	natpark.name = "NatPark"
	add_child(natpark)
	natpark.setup(self)
	coast = Late.of("CoastWorld").new()
	coast.name = "Coast"
	add_child(coast)
	coast.setup(self)
	energo = Late.of("EnergoWorld").new()
	energo.name = "Energo"
	add_child(energo)
	energo.setup(self)
	overview = Overview.new()
	overview.name = "Overview"
	add_child(overview)
	overview.setup(self)
	race = RaceWorld.new()
	race.name = "Race"
	add_child(race)
	race.setup(self)
	_place_player()
	loading.emit(0.98, "Загрузка района...")
	await get_tree().process_frame
	var tl := Time.get_ticks_msec()
	isle.ensure(player.global_position)
	air.ensure(player.global_position)
	builder.force_load(player.global_position)
	print("[world] district around the player loaded in %d ms (%d chunks)" % [Time.get_ticks_msec() - tl, builder.built.size()])
	_unstick_player()
	streamer.force_load(player.global_position)
	await get_tree().process_frame
	await get_tree().process_frame
	print("[world] built in %d ms" % (Time.get_ticks_msec() - t0))
	ready_done = true
	cheats.restore()
	Game.playing = true
	ready_to_play.emit()
	if Law.jailed():
		life.prison.enter()     # (saved in the cell)
	if Game.is_new_game:
		missions.start_story_if_needed()

func _place_player() -> void:
	var pos := Game.player_pos
	var yaw := Game.player_yaw
	# no place in the world (an old save made inside a building, whose rooms lie beyond the map): the home spawn
	if not Isles.in_world(pos):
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

# ------------------------------------------------------------------ safety net
var _rescue_t := 0.0
var _rescue_ray := PhysicsRayQueryParameters3D.new()
var _last_good := {}   # instance id -> last finite position
var rescues := 0

## Nothing may end up under the ground or outside the world: the player and the player's vehicle are
## checked every physics step, all other vehicles twice a second; whatever is found under the terrain
## (or beyond the sea walls, or with a broken NaN position) is put back on top of the ground.
func _physics_process(delta: float) -> void:
	if not ready_done or player == null or interactions == null or interactions.inside != null:
		return
	_rescue_body(player.vehicle if player.vehicle != null else player)
	_rescue_t -= delta
	if _rescue_t <= 0.0:
		_rescue_t = 0.5
		for v in get_tree().get_nodes_in_group("vehicles"):
			if v != player.vehicle and is_instance_valid(v) and not (v as Node).is_queued_for_deletion():
				_rescue_body(v as Node3D)

func _rescue_body(b: Node3D) -> bool:
	if b == null or not b.is_inside_tree():
		return false
	var p := b.global_position
	var id := b.get_instance_id()
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
		var lg: Vector3 = _last_good.get(id, gen.spawn_points.get("castillo", [Vector3(-1500, 5, 300), 0.0])[0])
		_put_on_ground(b, lg, "NaN position")
		return true
	var lim := Isles.LIMIT - WorldBuilder.WALL_INSET - 2.0
	if absf(p.x) > lim or absf(p.z) > lim:
		_put_on_ground(b, Vector3(clampf(p.x, -lim + 30.0, lim - 30.0), p.y, clampf(p.z, -lim + 30.0, lim - 30.0)), "outside the world")
		return true
	if absf(p.x) > WorldGen.HALF or absf(p.z) > WorldGen.HALF:
		if b == player or b == player.vehicle:
			var sh := Isles.at(p.x, p.z)
			if not sh.is_empty() and p.y < 260.0 and not isle.ready(String(sh["id"])):
				isle.ensure(p)      # (faster than the island could be put up: it is there now)
	var g := gen.height_at(p.x, p.z)
	var deep := g - p.y
	if deep < 1.5:
		if deep < 0.5 and (b == player or b == player.vehicle):
			if _last_good.size() > 32:
				_last_good.clear()
			_last_good[id] = p
		return false
	if deep < 8.0:
		# just under the surface: make sure the terrain really is above (and it is not just a steep slope)
		_rescue_ray.from = p + Vector3(0, 0.2, 0)
		_rescue_ray.to = Vector3(p.x, g + 1.0, p.z)
		_rescue_ray.collision_mask = Layers.WORLD
		_rescue_ray.hit_back_faces = true
		if get_world_3d().direct_space_state.intersect_ray(_rescue_ray).is_empty():
			return false
	_put_on_ground(b, p, "%.1f m under the ground" % deep)
	return true

func _put_on_ground(b: Node3D, p: Vector3, why: String) -> void:
	var g := gen.height_at(p.x, p.z)
	_rescue_ray.from = Vector3(p.x, g + 60.0, p.z)
	_rescue_ray.to = Vector3(p.x, g - 2.5, p.z)
	_rescue_ray.collision_mask = Layers.WORLD
	_rescue_ray.hit_back_faces = false
	var hit := get_world_3d().direct_space_state.intersect_ray(_rescue_ray)
	var top := g
	if not hit.is_empty():
		top = (hit["position"] as Vector3).y
	var np := Vector3(p.x, maxf(top, g) + 1.2, p.z)
	if top > g + 2.5:
		# a building (or the tunnel cover) stands here: out onto the nearest street instead of its roof
		var rp: Vector3 = gen.nearest_road_point(p)[2]
		np = Vector3(rp.x, gen.height_at(rp.x, rp.z) + 1.2, rp.z)
	if b is RigidBody3D:
		var rb := b as RigidBody3D
		var lv := rb.linear_velocity
		if not is_finite(lv.length()):
			lv = Vector3.ZERO
		rb.global_position = np
		rb.linear_velocity = Vector3(lv.x, maxf(lv.y, 0.0), lv.z) * 0.5
		rb.angular_velocity = Vector3.ZERO if not is_finite(rb.angular_velocity.length()) else rb.angular_velocity * 0.3
	elif b is CharacterBody3D:
		b.global_position = np
		(b as CharacterBody3D).velocity = Vector3.ZERO
	else:
		b.global_position = np
	rescues += 1
	print("[world] %s put back on the ground (%s)" % [b.name, why])

func _process(delta: float) -> void:
	if not ready_done or player == null:
		return
	if player.dead and not respawning:
		_on_player_died()   # whatever killed him, he never stays lying there for good
	var cam := get_viewport().get_camera_3d()
	var focus := player.global_position
	if cam:
		builder.update_water(cam.global_position)
		if cam == player.camera or cam.has_meta("world"):
			sky.fit(cam)
	streamer.center = focus
	sky.player_pos = focus
	if interactions.inside == null and not player.dead:
		Regions.look(focus, delta)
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
		if col is NetPuppet and shooter == player:
			(col as NetPuppet).net_hit(dmg, Game.current_weapon)
			Blood.player_hit(get_tree(), end, dmg * 0.5)
		elif col is Ped:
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
	if Net.world != null and shooter == player:
		Net.world.shot(end)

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
	var wm := weakref(mi)
	get_tree().create_timer(0.06).timeout.connect(func() -> void:
		var o := wm.get_ref() as MeshInstance3D
		if o != null and Time.get_ticks_msec() >= int(o.get_meta("until", 0)):
			o.visible = false)

func melee_hit(attacker: Node, pos: Vector3, range: float, dmg: float) -> void:
	if Net.world != null and attacker == player:
		Net.world.shot(pos)
		for o: Node in get_tree().get_nodes_in_group("net_players"):
			if (o as Node3D).visible and (o as Node3D).global_position.distance_to(pos - Vector3(0, 1, 0)) < range:
				(o as NetPuppet).net_hit(dmg, Game.current_weapon)
				Audio.play_at("punch", pos, 0.0)
				return
	var p := peds.nearest_ped(pos, range)
	if p:
		p.take_hit(dmg, attacker.global_position if attacker is Node3D else pos, attacker == player)
		Audio.play_at("punch", pos, 0.0)
		if attacker == player and p.mission_tag != "event_thief":
			report_crime("cop_assault" if p.cop else "assault", pos, 0.5)
			if p.health > 0.0 and dmg >= 14.0:
				p.knock((p.global_position - player.global_position).normalized() * 2.5, true)

## A blast (rockets, grenades, C4, mines): people around are hurt and thrown, cars and helicopters take
## heavy damage (a direct hit blows them up) and are pushed away; the player is hurt too if close.
func explode(pos: Vector3, radius: float, dmg: float, src: Node) -> void:
	Effects.explosion(get_tree(), pos)
	Audio.play_at("explosion", pos, 8.0, randf_range(0.9, 1.05), 700.0)
	if Net.world != null and src == player:
		Net.world.shot(pos)
	var by_player := src == player
	var victims := 0
	for pd in get_tree().get_nodes_in_group("peds"):
		var ped := pd as Ped
		var d := ped.global_position.distance_to(pos)
		if d < radius and ped.is_alive():
			var f := 1.0 - d / radius
			victims += 1
			ped.take_hit(dmg * f * 1.2 + 15.0, pos, by_player)
			if ped.is_alive():
				ped.knock((ped.global_position - pos).normalized() * (radius - d) * 3.0 + Vector3(0, 5, 0), by_player)
	if player.vehicle == null:
		var dp := player.global_position.distance_to(pos)
		if dp < radius:
			player.take_damage(dmg * (1.0 - dp / radius) * 0.6, src)
			player.velocity += ((player.global_position - pos).normalized() + Vector3(0, 0.6, 0)) * (radius - dp) * 1.5
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v == null or not is_instance_valid(v):
			continue
		var d2 := maxf(v.global_position.distance_to(pos) - 1.5, 0.0)
		if d2 >= radius:
			continue
		var f2 := 1.0 - d2 / radius
		if v.mode == Vehicle.Mode.TRAFFIC or v.mode == Vehicle.Mode.PARKED:
			traffic.release(v)
			v.set_mode(Vehicle.Mode.WRECK)
			v.npc_driver = false
			spawner.track_loose(v)
			v.set_meta("hit_at", spawner._clock)
		v.damage(dmg * 4.0 * f2 * f2 + 40.0, "explosion")
		if not v.freeze:
			var push := (v.global_position - pos).normalized() + Vector3(0, 0.8, 0)
			v.apply_impulse(push * v.mass * 9.0 * f2, Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5)))
		if by_player:
			v.last_hit_by_player = Time.get_ticks_msec() / 1000.0
	peds.alarm(pos, 60.0, 1.0, by_player)
	Blood.blast(get_tree(), pos, victims)
	if by_player:
		report_crime("explosion", pos, 1.0)
	# camera shake when close
	if player.camera and player.camera.global_position.distance_to(pos) < radius * 5.0:
		var k := 1.0 - player.camera.global_position.distance_to(pos) / (radius * 5.0)
		player.shake(0.5 * k)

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
	v.remove_meta("hit_at")
	spawner.track_loose(v)

func on_ped_killed(_p: Ped) -> void:
	pass

# ------------------------------------------------------------------ death / arrest / respawn
func _on_player_died() -> void:
	if respawning:
		return
	respawning = true
	hud.close_all()
	Game.stats["deaths"] = int(Game.stats["deaths"]) + 1
	hud.big_message("ВЫ ПОГИБЛИ", Color(0.85, 0.1, 0.1), 4.0)
	Engine.time_scale = 0.4
	missions.fail_active("Вы погибли")
	await get_tree().create_timer(1.6).timeout
	Engine.time_scale = 1.0
	await hud.fade(1.0, 0.6)
	var bill := Law.med_price(mini(int(Game.funds() * 0.05) + 200, 3000))
	Game.charge(bill, "Счёт из больницы" + (" (страховка оплатила 80 %)" if Law.insured() else ""))
	Game.life["med"]["treated"] = int(Game.life["med"]["treated"]) + 1
	police.reset_all()
	respawn("hospital")
	Game.set_health(Game.max_health, 0.0)
	player.revive()
	player.input_enabled = not hud.menu_open()      # (the phone opened meanwhile gives it back when it closes)
	Audio.play_voice("gen_wasted")
	await hud.fade(0.0, 0.8)
	respawning = false
	if not hud.menu_open():
		hud._release_player()      # (a menu closed while the screen was black left him without control)

func busted() -> void:
	if respawning or player.dead:
		return
	respawning = true
	var had := Game.wanted
	var gave_up := life != null and life.surrendered
	if life != null:
		life.surrendered = false
	hud.close_all()
	Game.stats["arrests"] = int(Game.stats["arrests"]) + 1
	player.input_enabled = false
	player.play_emote("hands_up")
	hud.big_message("АРЕСТОВАН", Color(0.2, 0.5, 1.0), 4.0)
	missions.fail_active("Вас арестовали")
	await get_tree().create_timer(2.0).timeout
	await hud.fade(1.0, 0.6)
	var fine := mini(int(Game.funds() * 0.1) + 500, 5000)
	Game.charge(fine, "Штраф полиции")
	Progress.count("arrests")
	var keep := {"fists": 1}
	Game.weapons = keep
	Game.ammo = {}
	player.ammo_in_mag.clear()   # (the rounds in the magazines stayed)
	player.emote = ""
	Game.current_weapon = "fists"
	player._update_weapon_mesh()
	police.reset_all()
	respawn("police")
	player.input_enabled = not hud.menu_open()      # (the phone opened meanwhile gives it back when it closes)
	Audio.play_voice("gen_busted")
	if life != null and had >= 3:
		await life.prison.lock_up(had, gave_up)
	else:
		Law.add_record("Задержание при розыске %d ★, штраф $%d" % [had, fine])
		Progress.add_rep(-1)
	await hud.fade(0.0, 0.8)
	respawning = false
	if not hud.menu_open():
		hud._release_player()      # (a menu closed while the screen was black left him without control)

func respawn(kind: String) -> void:
	if fuel:
		fuel.clear_debt()
	var best: Dictionary = {}
	var bd := 1e12
	# inside an interior the player stands far away from the city: count from the door instead
	var from: Vector3 = interactions._return_pos if interactions.inside != null else player.global_position
	for p in gen.pois:
		if String(p["type"]) == kind:
			var d := (p["pos"] as Vector3).distance_squared_to(from)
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
	Game.skip_hours(6.0)

## where the player is on the map: rooms are built far outside it, there the door counts (the mechanic called from
## a shop brought the car to the far corner of the map)
func map_pos() -> Vector3:
	return interactions._return_pos if interactions and interactions.inside != null else player.global_position

## is the player on this island (also in a building of it)
func is_there(id: String) -> bool:
	return Isles.land(map_pos()) == id

## a short way that is not shown: a lift, a door, a boat to the next pier
func fade_teleport(pos: Vector3, yaw: float) -> void:
	if interactions.busy():
		return
	interactions.set_busy(true)
	await hud.fade(1.0, 0.35)
	if not respawning and not player.dead:
		teleport(pos, yaw)
	await hud.fade(0.0, 0.45)
	interactions.set_busy(false)

func teleport(pos: Vector3, yaw: float) -> void:
	if player.train_car != null:
		player.leave_train(pos, yaw)   # teleporting off a train ends the ride
	if interactions and interactions.inside != null and not Isles.is_room(pos):
		# out of an interior straight into the city (taxi, map, scripts): close the interior first, or
		# the street (traffic, people, the sun) would stay switched off as if the player were still inside
		interactions.leave_interior(true)
	isle.ensure(pos)
	air.ensure(pos)
	builder.force_load(pos)
	streamer.force_load(pos)
	# look for the floor just above the target point (a point by a building used to put the player
	# on its roof); a target below the terrain (sea level in the mountains) searches from above it
	var terrain := gen.height_at(pos.x, pos.z)
	var from_y := pos.y + 2.0 if pos.y > terrain - 1.0 else terrain + 30.0
	var g := ground_at(Vector3(pos.x, from_y, pos.z))
	if not is_nan(g):
		pos.y = maxf(pos.y, g + 0.1)
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player._land_v = 0.0
	player.yaw = yaw
	player.rotation.y = yaw
	player.cam_pivot.global_position = pos + Vector3(0, 1.6, 0)

## save helper (refuses while wanted / on mission)
## nothing stands in the way of saving just now (without a word about it)
func can_save() -> bool:
	return not respawning and not player.dead and Game.wanted == 0 and missions.active == null and (fuel == null or fuel.debt.is_empty())

func try_save(slot: int) -> bool:
	if respawning or player.dead:
		Game.notify.emit("Сейчас сохраниться нельзя!", 3.0)
		return false
	if Game.wanted > 0:
		Game.notify.emit("Нельзя сохраниться в розыске!", 3.0)
		return false
	if missions.active != null:
		Game.notify.emit("Нельзя сохраниться во время миссии!", 3.0)
		return false
	if fuel and not fuel.debt.is_empty():
		Game.notify.emit("Сначала оплатите топливо на заправке!", 3.0)
		return false
	store_player_pos()
	spawner.save_owned_state()
	return Game.save_game(slot)

## where a save puts the player back: inside a building (a shop, your flat, the metro) that is the street at
## its door (the rooms exist only while you are in them: a save made there loaded the player into the void)
func store_player_pos() -> void:
	if interactions != null and interactions.inside != null:
		Game.player_pos = interactions._return_pos
		Game.player_yaw = interactions._return_yaw
	elif air != null and air.flight != null:
		Game.player_pos = air.flight.save_place()
	elif sea != null and sea.voyage != null:
		Game.player_pos = sea.voyage.save_place()
	elif player.ride is CraneJob or player.ride is SeaRun:
		Game.player_pos = player.ride.save_place()
	elif player.vehicle:
		Game.player_pos = player.vehicle.exit_position()
	else:
		Game.player_pos = player.global_position
