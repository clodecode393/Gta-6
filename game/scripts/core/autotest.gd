extends Node
## Automated gameplay test: runs the real game and exercises the main mechanics, printing PASS/FAIL lines.

var main: Node
var w: GameWorld
var results := []
var shots := ""
var mode := ""

func _ready() -> void:
	main = get_parent()
	mode = main.autotest
	shots = OS.get_environment("AUTOTEST_SHOTS") if OS.get_environment("AUTOTEST_SHOTS") != "" else Settings.base_dir + "autotest_shots/"
	if not shots.ends_with("/"):
		shots += "/"
	DirAccess.make_dir_recursive_absolute(shots)
	if OS.get_environment("PRESET") != "":
		Settings.apply_preset(OS.get_environment("PRESET"))
	await get_tree().process_frame
	if mode == "ui":
		await _ui()
		get_tree().quit()
		return
	if mode == "news":
		await _news()
		return
	Game.reset_new_game({"body": "m", "skin": "d9a37a", "hair": "short", "hair_color": "1a120c"}, {"shirt_color": "2a4fa0", "pants_color": "262a40", "shoes_color": "eeeeee", "sleeves": 1, "legs": 1})
	Game.is_new_game = mode == "mission"
	var t0 := Time.get_ticks_msec()
	main.start_game()
	if mode == "quitload":
		# closing the window while the terrain is being built on the worker threads: exit code 0, no crash
		while main.world == null or main.world.builder == null or main.world.builder._terrain_task < 0:
			await get_tree().process_frame
		print("==== 1 passed, 0 failed ==== (quit while loading)")
		get_tree().quit()
		return
	while main.world == null or not main.world.ready_done:
		await get_tree().process_frame
	w = main.world
	_check("world_load", true, "%d ms" % (Time.get_ticks_msec() - t0))
	await _frames(30)
	match mode:
		"full": await _full()
		"perf": await _perf()
		"mission": await _mission()
		"shots": await _shots()
		"treeshot": await _tree_shot()
		"profile": await _profile()
		"orient": await _orient()
		"reverse": await _reverse_test()
		"perfgpu": await _perfgpu()
		"stream": await _stream_test()
		"dynres": await _dynres_test()
		"leak": await _leak_test()
		"hubshots": await _hub_shots()
		"drawdiag": await _draw_diag()
		"cheatshots": await _cheat_shots()
		"carshots": await _car_shots()
		"fxshots": await _fx_shots()
		"cheatclick": await _cheat_click()
		"stunts": await _stunts()
		"bikeshots": await _bike_shots()
		"carviews": await _car_views()
		"treevis": await _tree_vis()
		"curb": await _curb()
		"pedwalls": await _ped_walls()
		"armed": await _armed()
		"pedprops": await _ped_props()
		"sanity": await _sanity()
		"soak": await _soak()
		"probe": await _probe_spot()
		"fxpool": await _fx_pool()
		"m4van": await _m4_van()
		"vanjam": await _van_jam()
		"allcars": await _all_cars()
		"hyper": await _hyper()
		"tunnel": await _tunnel_drive()
		"carwater": await _car_water()
		"shell": await _shell_test()
		"mapshot": await _map_shot()
		"westshots": await _west_shots()
		"train": await _train_test()
		"weapons": await _weapons_test()
		"trainshots": await _train_shots()
		"slopes": await _slopes_test()
		"noseshot": await _nose_shot()
		"trainmodel": await _train_model_shot()
		"metro": await _metro_test()
		"blood": await _blood_test()
		"ch2": await _ch2_test()
		"probeshot": await _probe_shot()
		"nightshots": await _night_shots()
		"stationwalk": await _station_walk()
		"surfstop": await _surf_stop()
		"metroshots": await _metro_shots()
		"tour": await _tour()
		"wrecks": await _wrecks_test()
		"ammoshot": await _ammo_shot()
		"ch3": await _ch3_test()
		"drift": await _drift_test()
		"headlights": await _headlight_shots()
		"tuning": await _tuning_test()
		"settingsall": await _settings_all()
		"propsonroad": await _props_on_road()
		"roadprobe": await _road_probe()
		"roadsoverblocks": await _roads_over_blocks()
		"oddsaves": await _odd_saves()
		"weathershots": await _weather_shots()
		"bignumbers": await _big_numbers()
		"boatprobe": await _boat_probe()
		"eventloop": await _event_loop()
		"suspects": await _suspects()
	print("==== AUTOTEST RESULTS ====")
	var fails := 0
	for r in results:
		print(("PASS " if r[1] else "FAIL ") + String(r[0]) + "  " + String(r[2]))
		if not r[1]:
			fails += 1
	print("==== %d passed, %d failed ====" % [results.size() - fails, fails])
	get_tree().quit()

func _check(name: String, ok: bool, info := "") -> void:
	results.append([name, ok, info])
	print(("[PASS] " if ok else "[FAIL] ") + name + "  " + info)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _secs(s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().process_frame
		t += get_process_delta_time()

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		return
	var img := get_viewport().get_texture().get_image()
	if img and not img.is_empty():
		img.save_jpg(shots + name + ".jpg", 0.85)

func _hold(action: String, s: float) -> void:
	Input.action_press(action)
	await _secs(s)
	Input.action_release(action)

## wait s seconds of simulated (physics) time
func _secs_sim(s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()

## hold an action for s seconds of simulated (physics) time
func _hold_sim(action: String, s: float) -> void:
	Input.action_press(action)
	var t := 0.0
	while t < s:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	Input.action_release(action)

func _full() -> void:
	# (movement is held for seconds of simulated time: a slow CI machine, compiling shaders on its first frames,
	# ran far fewer physics steps than the wall-clock seconds waited)
	var pl := w.player
	# --- on foot
	await _shot("01_spawn")
	w.teleport(Vector3(-120, 5, 240), 0.0)
	pl.yaw = 0.0
	await _secs(1.0)
	var p0 := pl.global_position
	await _hold_sim("move_forward", 2.0)
	_check("walk_run", pl.global_position.distance_to(p0) > 4.0, "moved %.1f m" % pl.global_position.distance_to(p0))
	Input.action_press("sprint")
	p0 = pl.global_position
	await _hold_sim("move_forward", 1.5)
	Input.action_release("sprint")
	_check("sprint", pl.global_position.distance_to(p0) > 6.0, "moved %.1f m, stamina %.2f" % [pl.global_position.distance_to(p0), pl.stamina])
	var y0 := pl.global_position.y
	Input.action_press("jump")
	await _frames(12)
	Input.action_release("jump")
	_check("jump", pl.global_position.y > y0 + 0.3, "dy %.2f" % (pl.global_position.y - y0))
	await _secs(1.0)
	_check("animation_walk", pl.body.anim.current_animation != "", pl.body.anim.current_animation)
	# --- peds & traffic present
	await _secs(3.0)
	_check("pedestrians", w.peds.peds.size() > 0, "%d peds" % w.peds.peds.size())
	_check("traffic", w.traffic.cars.size() > 0, "%d cars" % w.traffic.cars.size())
	var moving := 0
	for c in w.traffic.cars:
		if float(c["spd"]) > 1.0:
			moving += 1
	_check("traffic_moving", moving > 0, "%d moving" % moving)
	_check("parked_cars", w.spawner.parked.size() > 0, "%d slots" % w.spawner.parked.size())
	# --- car driving
	var rp := w.gen.nearest_road_point(pl.global_position)
	var e: int = rp[0]
	var ed: Dictionary = w.gen.edges[e]
	var dir := w.gen.edge_dir(e, ed["a"])
	# how the car itself drives: a blind run down a live street now and then ended in somebody's boot
	w.traffic.set_physics_process(false)
	for k in range(w.traffic.cars.size() - 1, -1, -1):
		w.traffic._remove(k, true)
	var car := w.spawner.spawn("vesper", (rp[2] as Vector3) + Vector3(0, 0.8, 0), atan2(-dir.x, -dir.z), Vehicle.Mode.PARKED)
	car.set_meta("free", true)
	w.teleport(car.global_position + Vector3(-dir.z, 0, dir.x) * 3.0, 0.0)
	await _frames(5)
	pl.try_enter_vehicle()
	_check("enter_vehicle", pl.vehicle == car, "")
	await _secs_sim(1.0)
	p0 = car.global_position
	await _hold_sim("move_forward", 4.0)
	var kmh := car.kmh()
	_check("car_accelerates", kmh > 40.0, "%.0f km/h after 4s" % kmh)
	await _shot("02_driving")
	await _hold_sim("move_back", 1.2)
	_check("car_brakes", car.kmh() < kmh - 25.0, "%.0f -> %.0f km/h in 1.2 s" % [kmh, car.kmh()])
	Input.action_press("move_right")
	var yaw0 := car.global_rotation.y
	await _hold_sim("move_forward", 1.5)
	Input.action_release("move_right")
	_check("car_steers", absf(wrapf(car.global_rotation.y - yaw0, -PI, PI)) > 0.1, "yaw change %.2f" % wrapf(car.global_rotation.y - yaw0, -PI, PI))
	await _hold_sim("move_back", 2.0)
	Input.action_press("jump")
	await _secs_sim(1.0)
	Input.action_release("jump")
	_check("car_upright", car.global_basis.y.y > 0.7, "up.y %.2f" % car.global_basis.y.y)
	var wheels_ok := false
	for i in 60:       # (it may just be rolling off a kerb)
		wheels_ok = car.wheels.all(func(x: Dictionary) -> bool: return x["ground"])
		if wheels_ok:
			break
		await get_tree().physics_frame
	w.traffic.set_physics_process(true)
	_check("wheels_on_ground", wheels_ok, "wheels %s, at %s, %.1f m/s, up %.2f, ground %.2f, %s" % [str(car.wheels.map(func(x: Dictionary) -> bool: return x["ground"])), str(car.global_position),
		car.linear_velocity.length(), car.global_basis.y.y, w.gen.height_at(car.global_position.x, car.global_position.z), str(car.get_colliding_bodies())])
	pl.exit_vehicle(true)
	await _secs(0.3)
	car.damage(car.health - 200.0)
	_check("car_damage_smoke", car.smoke != null, "health %.0f" % car.health)
	w.teleport(car.global_position + Vector3(30, 2, 30), 0.0)
	await _secs(0.5)
	car.damage(500.0)
	_check("car_explodes", car.health <= 0.0, "")
	_check("player_alive", not pl.dead, "hp %.0f" % Game.health)
	await _secs(1.0)
	_check("exit_vehicle", pl.vehicle == null, "")
	Game.set_health(100.0, 0.0)
	# --- helicopter
	var hp := Vector3(-1614.0, WorldGen.CITY_Y + 0.6, 1960.0)
	w.teleport(hp + Vector3(5, 1, 0), 0.0)
	w.spawner.clear_spot(hp, 8.0)   # the helipad's own parked helicopter (the test's landed inside it)
	var heli := w.spawner.spawn("kolibri", hp, 0.0, Vehicle.Mode.PARKED)
	pl.enter_vehicle(heli)
	# in simulated time, not wall time: a slow CI machine ran fewer physics steps than the seconds waited and
	# the rotor had not even spun up when the climb was checked
	var ht := 0.0
	while heli.rotor_speed < 26.0 and ht < 12.0:
		await get_tree().physics_frame
		ht += get_physics_process_delta_time()
	Input.action_press("sprint")
	ht = 0.0
	while heli.global_position.y < hp.y + 4.0 and ht < 10.0:
		await get_tree().physics_frame
		ht += get_physics_process_delta_time()
	Input.action_release("sprint")
	_check("heli_flies", heli.global_position.y > hp.y + 3.0 and heli.global_basis.y.y > 0.7, "dy %.1f up %.2f after %.1f s of climb" % [heli.global_position.y - hp.y, heli.global_basis.y.y, ht])
	await _hold_sim("move_forward", 2.0)
	_check("heli_moves_forward", heli.linear_velocity.length() > 3.0, "%.1f m/s" % heli.linear_velocity.length())
	Input.action_press("roll_right")
	Input.action_press("move_right")
	await _hold_sim("move_forward", 2.0)
	Input.action_release("roll_right")
	Input.action_release("move_right")
	await _secs(3.0)
	_check("heli_stable", heli.global_basis.y.y > 0.8, "up %.2f after turning" % heli.global_basis.y.y)
	await _shot("03_heli")
	pl.exit_vehicle(true)
	heli.queue_free()
	# --- boat
	var bs: Array = w.builder.landmarks.boat_spawns
	if not bs.is_empty():
		var bpos: Vector3 = bs[0][0]
		w.spawner.clear_spot(bpos, 8.0)   # the boat moored at that berth (the test's boat sat on top of it)
		var boat := w.spawner.spawn("mako", bpos + Vector3(0, 0.5, 0), PI * 0.5, Vehicle.Mode.WRECK)
		w.teleport(bpos + Vector3(0, 2, 0), 0.0)
		pl.enter_vehicle(boat)
		await _secs_sim(1.5)
		_check("boat_floats", absf(boat.global_position.y) < 2.5, "y %.2f" % boat.global_position.y)
		p0 = boat.global_position
		await _hold_sim("move_forward", 4.0)   # simulated seconds (a slow machine ran fewer physics steps)
		_check("boat_moves", boat.global_position.distance_to(p0) > 10.0, "moved %.1f m" % boat.global_position.distance_to(p0))
		await _shot("04_boat")
		pl.exit_vehicle(true)
		boat.queue_free()
	# --- plane
	var ps: Array = w.builder.landmarks.plane_spawns
	if not ps.is_empty():
		var rw := Vector3(-2800, WorldGen.CITY_Y + 1.2, 2160)
		var plane := w.spawner.spawn("albatros", rw, -PI * 0.5, Vehicle.Mode.PARKED)
		w.teleport(rw + Vector3(0, 0, 8), 0.0)
		pl.enter_vehicle(plane)
		Input.action_press("sprint")
		await _secs(2.5)
		Input.action_release("sprint")
		await _secs(6.0)
		var spd := plane.linear_velocity.length()
		Input.action_press("move_back")
		await _secs(2.5)
		Input.action_release("move_back")
		_check("plane_takeoff", plane.global_position.y > rw.y + 2.0 or spd > 25.0, "speed %.1f m/s, alt %.1f" % [spd, plane.global_position.y - rw.y])
		var r0 := plane.global_basis.x.y
		Input.action_press("move_right")
		await _secs(0.8)
		Input.action_release("move_right")
		_check("plane_rolls_right", plane.global_basis.x.y < r0 - 0.05, "right.y %.2f -> %.2f" % [r0, plane.global_basis.x.y])
		await _shot("05_plane")
		pl.exit_vehicle(true)
		plane.queue_free()
	# --- combat & police
	w.teleport(Vector3(-150, 5, 410), 0.0)
	await _secs(3.0)
	Game.give_weapon("pistol", 48)
	Game.current_weapon = "pistol"
	pl._update_weapon_mesh()
	var target := w.peds.nearest_ped(pl.global_position, 80.0)
	if target:
		w.shoot(pl, target.global_position + Vector3(0, 1.2, 2.0), Vector3(0, 0, -1), 5.0, 30.0)
		var hits := 0
		for k in 4:
			if target.is_alive():
				target.take_hit(30.0, pl.global_position, true)
				hits += 1
		_check("ped_damage_death", not target.is_alive(), "hits %d" % hits)
	Game.set_wanted(3)
	w.police.last_seen = pl.global_position
	await _secs(10.0)
	_check("police_dispatch", w.police.cars.size() > 0, "%d cars, heli=%s" % [w.police.cars.size(), str(w.police.heli != null)])
	await _shot("06_police")
	w.police.reset_all()
	_check("wanted_reset", Game.wanted == 0, "")
	# --- interior + shop
	var store: Dictionary = {}
	for p in w.gen.pois:
		if String(p["type"]) == "store":
			store = p
			break
	if not store.is_empty():
		w.teleport(store["pos"], 0.0)
		await _secs(1.0)
		await w.interactions.enter_interior(store)
		await _secs(1.0)
		_check("enter_interior", w.interactions.inside != null, "")
		await _shot("07_interior")
		var m0 := Game.money
		Game.set_health(50.0, 0.0)
		w.interactions._do("shop_store", store)
		await _frames(3)
		var menu: MenuPanel = w.hud.menu
		_check("shop_menu_open", is_instance_valid(menu), "")
		if is_instance_valid(menu):
			menu._activate(0)
			_check("purchase", Game.money < m0 and Game.health > 50.0, "money %d -> %d, hp %.0f" % [m0, Game.money, Game.health])
			menu.close()
		await w.interactions.leave_interior()
		_check("leave_interior", w.interactions.inside == null, "")
	# --- save / load
	Game.money = 12345
	var saved := w.try_save(4)
	var d := Game.read_save(4)
	_check("save_game", saved and int(d.get("money", 0)) == 12345, "")
	Game.money = 1
	Game.load_game(4)
	_check("load_game", Game.money == 12345, "")
	# --- day/night & weather
	Game.time_hours = 22.5
	w.sky.set_weather("clear", true)
	w.teleport(Vector3(500, 5, 130), 0.0)
	await _secs(2.0)
	await _shot("08_night")
	_check("night_lights", w.sky.lights_on > 0.5, "lights %.2f" % w.sky.lights_on)
	Game.time_hours = 13.0
	w.sky.set_weather("heavy_rain", true)
	await _secs(2.0)
	_check("rain", w.sky.rain.emitting, "")
	await _shot("09_rain")
	w.sky.set_weather("clear", true)

func _perf() -> void:
	## CPU-side frame timing while flying low over downtown in a fast car path
	var pl := w.player
	var pts := [Vector3(-150, 5, 410), Vector3(300, 5, 0), Vector3(-600, 5, -300), Vector3(1200, 5, 300), Vector3(-1500, 5, 300), Vector3(-2500, 5, 600)]
	if OS.get_environment("PERF_HUB") != "":
		pts = [(w.gen.poi_by_id["autoshop_castillo"]["pos"] as Vector3) + Vector3(0, 0.5, -10), (w.gen.poi_by_id["hospital_castillo"]["pos"] as Vector3) + Vector3(-8, 0.5, 0)]
	var proc := 0.0
	var phys := 0.0
	var n := 0
	var worst := 0.0
	for p in pts:
		w.teleport(p, 0.0)
		await _secs(2.0)
		for k in 120:
			await get_tree().process_frame
			var tp := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			var tf := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			proc += tp
			phys += tf
			worst = maxf(worst, tp + tf)
			n += 1
	print("PERF cpu process avg %.2f ms, physics avg %.2f ms, worst %.2f ms, peds %d, cars %d, objects %d" % [proc / n, phys / n, worst,
		w.peds.peds.size(), w.traffic.cars.size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	print("PERF static memory %d MB, video %d MB" % [OS.get_static_memory_usage() / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	_check("perf_measured", n > 0, "process %.2f ms + physics %.2f ms per frame" % [proc / n, phys / n])

# ---------------------------------------------------------------- city streaming
func _mem() -> String:
	return "RAM %d MB, VRAM %d MB, nodes %d, objects %d" % [OS.get_static_memory_usage() / 1048576,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT))]

func _stream_test() -> void:
	var b := w.builder
	var pl := w.player
	var total := b.chunk_data.size()
	print("STREAM start: %d of %d chunks built, %s" % [b.built.size(), total, _mem()])
	_check("stream_partial_load", b.built.size() < total, "%d / %d chunks at start" % [b.built.size(), total])
	var k0 := Vector2i(floori(pl.global_position.x / WorldGen.CHUNK), floori(pl.global_position.z / WorldGen.CHUNK))
	_check("stream_player_chunk_built", not b.chunk_data.has(k0) or b.built.has(k0), str(k0))
	# fast drive across the whole city (~180 km/h) without teleports: streaming must keep up
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	var path := [Vector3(-2600, 0, 300), Vector3(-300, 0, 400), Vector3(400, 0, -300), Vector3(1500, 0, 200), Vector3(800, 0, 1500), Vector3(-1200, 0, 1200)]
	var spd := 50.0
	var misses := 0
	var samples := 0
	var worst := 0.0
	var slow := 0
	var frames := 0
	var near_ok := 0
	var near_n := 0
	var max_built := 0
	for i in path.size() - 1:
		var a: Vector3 = path[i]
		var c: Vector3 = path[i + 1]
		var dist := a.distance_to(c)
		var t := 0.0
		var t_s := 0.0
		while t < dist / spd:
			await get_tree().process_frame
			var dt := get_process_delta_time()
			t += dt
			t_s += dt
			frames += 1
			worst = maxf(worst, dt * 1000.0)
			if dt > 1.0 / 30.0:
				slow += 1
			var p := a.lerp(c, clampf(t * spd / dist, 0.0, 1.0))
			p.y = w.gen.height_at(p.x, p.z) + 2.0
			pl.global_position = p
			if t_s > 0.5:
				t_s = 0.0
				max_built = maxi(max_built, b.built.size())
				var k := Vector2i(floori(p.x / WorldGen.CHUNK), floori(p.z / WorldGen.CHUNK))
				if b.chunk_data.has(k):
					samples += 1
					if not b.built.has(k):
						misses += 1
				for kk in b.chunk_data.keys():
					if WorldBuilder.chunk_dist(kk, p) < 150.0:
						near_n += 1
						if b.built.has(kk):
							near_ok += 1
	pl.process_mode = Node.PROCESS_MODE_INHERIT
	print("STREAM drive: %d frames, worst frame %.1f ms, frames slower than 30 fps: %d, built %d unloaded %d, max loaded %d, build max %.1f ms avg %.1f ms" % [
		frames, worst, slow, int(b.stats["built"]), int(b.stats["unloaded"]), max_built, float(b.stats["max_build_ms"]),
		float(b.stats["total_build_ms"]) / maxf(float(b.stats["built"]), 1.0)])
	_check("stream_keeps_up", misses <= maxi(1, samples / 20), "player chunk missing in %d of %d samples" % [misses, samples])
	_check("stream_near_loaded", near_n == 0 or float(near_ok) / near_n > 0.9, "%d / %d chunks within 150 m loaded" % [near_ok, near_n])
	_check("stream_unloads", int(b.stats["unloaded"]) > 0 and max_built < total, "unloaded %d, max loaded %d of %d" % [int(b.stats["unloaded"]), max_built, total])
	print("STREAM after drive: %d chunks built, %s" % [b.built.size(), _mem()])
	# teleport far away: ground and buildings must be there immediately
	w.teleport(Vector3(1200, 6, -900), 0.0)
	await _frames(2)
	var g := GameWorld.ground_at(Vector3(1200, 40, -900))
	var kt := Vector2i(floori(1200.0 / WorldGen.CHUNK), floori(-900.0 / WorldGen.CHUNK))
	_check("stream_teleport_loaded", not b.chunk_data.has(kt) or b.built.has(kt), "ground %.1f" % g)
	_check("stream_teleport_ground", not is_nan(g), "ground %.1f" % g)
	await _secs(3.0)
	_check("stream_player_not_fallen", pl.global_position.y > g - 3.0, "y %.1f ground %.1f" % [pl.global_position.y, g])
	# raising draw distance streams more chunks in
	var before := b.built.size()
	Settings.set_value("draw_distance", 4)
	await _secs(12.0)
	_check("stream_draw_distance_up", b.built.size() > before, "%d -> %d" % [before, b.built.size()])
	Settings.set_value("draw_distance", 1)
	await _secs(2.0)
	# reference: what the old "build everything" approach costs
	var tl := Time.get_ticks_msec()
	b.force_load(Vector3.ZERO, 99999.0)
	print("STREAM all chunks forced: %d built in %d ms, %s" % [b.built.size(), Time.get_ticks_msec() - tl, _mem()])

func _look(name: String, from: Vector3, at: Vector3, pitch := -0.08) -> void:
	var d := at - from
	await _view(from + Vector3(0, 0.5, 0), atan2(-d.x, -d.z), pitch)
	await _shot(name)

## counts visible geometry instances near the camera by owner (where draw calls come from)
func _draw_diag() -> void:
	var hd: Vector3 = w.gen.poi_by_id["hospital_castillo"]["pos"]
	var rp: Vector3 = w.gen.nearest_road_point(hd + Vector3(-14, 0, -40))[2]
	var dd := hd + Vector3(30, 0, 30) - rp
	await _view(rp + Vector3(0, 0.8, 0), atan2(-dd.x, -dd.z), -0.05)
	await _secs(2.0)
	var cam := get_viewport().get_camera_3d()
	var counts := {}
	var stack: Array = [w]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree():
			var g := n as GeometryInstance3D
			var d := g.global_position.distance_to(cam.global_position)
			if (g.visibility_range_end > 0.0 and d > g.visibility_range_end) or d < g.visibility_range_begin:
				continue
			var owner_name := "other"
			var q: Node = n
			while q != null and q != w:
				if q is Vehicle: owner_name = "vehicle"; break
				if q is Ped: owner_name = "ped"; break
				if q is ServiceHub: owner_name = "hub"; break
				if q is Streamer: owner_name = "streamer"; break
				if q is WorldBuilder: owner_name = "world"; break
				q = q.get_parent()
			var surf := 1
			if g is MeshInstance3D and (g as MeshInstance3D).mesh:
				surf = (g as MeshInstance3D).mesh.get_surface_count()
			var key := owner_name + ":" + g.get_class()
			counts[key] = int(counts.get(key, 0)) + surf
	var keys := counts.keys()
	keys.sort_custom(func(a, b) -> bool: return int(counts[a]) > int(counts[b]))
	for k in keys:
		print("DRAWDIAG %-40s %d" % [k, counts[k]])
	_check("drawdiag_done", true)

## every car and bike: spawns still, accelerates, brakes, stays upright; checks the spec numbers
func _all_cars() -> void:
	var pl := w.player
	var ids: Array = VehicleCatalog.ids().filter(func(i: String) -> bool: return String(VehicleCatalog.spec(i)["kind"]) in ["car", "bike"])
	var bad := []
	var fastest := ["", 0.0]
	var quickest := ["", 0.0]
	var n := 0
	Engine.time_scale = 3.0   # same fixed physics step, three per frame: ~210 models in a third of the time
	w.air.set_process(false)  # (the cars drive on the runway: no aeroplane takes off over them meanwhile)
	for id in ids:
		var spd: Dictionary = VehicleCatalog.spec(id)
		var v := w.spawner.spawn(id, Vector3(-2500.0, WorldGen.CITY_Y + 0.7, 2160.0), -PI * 0.5, Vehicle.Mode.DRIVEN)
		v.refuel_full()
		await _secs(0.4)
		pl.global_position = v.global_position + Vector3(0, 0, -3)
		pl.enter_vehicle(v)
		await _secs(0.4)
		var p0 := v.global_position
		Input.action_press("move_forward")
		await _secs(2.5)
		Input.action_release("move_forward")
		if not is_instance_valid(v):
			bad.append("%s is gone" % id)
			continue
		var vmax := v.linear_velocity.length()
		Input.action_press("move_back")
		await _secs(1.2)
		if not is_instance_valid(v):
			Input.action_release("move_back")
			bad.append("%s is gone" % id)
			continue
		var after_brake := v.linear_velocity.length()
		Input.action_release("move_back")
		var upright := v.global_basis.y.dot(Vector3.UP) > 0.8
		var moved := v.global_position.distance_to(p0)
		var ok := vmax > (5.0 if String(spd["kind"]) == "car" else 3.0) and after_brake < vmax * 0.75 and upright and is_finite(moved)
		if not ok:
			bad.append("%s v=%.1f brake=%.1f up=%s" % [id, vmax, after_brake, str(upright)])
		if vmax > float(quickest[1]):
			quickest = [spd["name"], vmax]
		n += 1
		pl.exit_vehicle(true)
		await _secs(0.2)
		v.queue_free()
		await _secs(0.1)
	Engine.time_scale = 1.0
	w.air.set_process(true)
	print("ALLCARS %d driven, quickest after 2.5 s: %s (%.0f km/h)" % [n, quickest[0], float(quickest[1]) * 3.6])
	_check("all_cars_drive", bad.is_empty(), "%d cars & bikes accelerate, brake, stay upright %s" % [n, str(bad)])

func _car_shots() -> void:
	var groups := [["bmw_m3", "mb_g63", "audi_r8", "porsche_911", "lambo_huracan", "ferrari_sf90", "mclaren_720s", "bugatti_chiron"],
		["aston_db12", "bentley_conti", "rr_phantom", "maserati_mc20", "kseg_jesko", "tesla_cyber", "mb_amg_gt", "porsche_taycan"],
		["vw_gti", "toyota_supra", "honda_type_r", "nissan_r34", "mazda_mx5", "subaru_wrx", "ford_mustang", "chevy_camaro"],
		["dodge_viper", "hyundai_ioniq5", "kia_stinger", "skoda_octavia", "volvo_xc90", "renault_megane_rs", "peugeot_508", "opel_astra"],
		["phantom", "vesper", "strela", "bison", "grizzly", "ranger", "farmer", "volt"]]
	Game.time_hours = 13.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for gi in groups.size():
		var made: Array = []
		var z := 2160.0
		var x0 := -2600.0
		for i in groups[gi].size():
			var id: String = groups[gi][i]
			var v := w.spawner.spawn(id, Vector3(x0 + i * 4.6, WorldGen.CITY_Y + 0.3, z), 0.0, Vehicle.Mode.PARKED, VehicleCatalog.pick_color(id, rng))
			made.append(v)
		for half in 2:
			var cx := x0 + (1.5 + half * 4.0) * 4.6
			await _view(Vector3(cx - 3.0, WorldGen.CITY_Y + 0.5, z - 10.5), atan2(-3.0, -10.5), -0.2)
			await _shot("cars_%d_front_%d" % [gi, half])
		var cx := x0 + 3.5 * 4.6
		if gi == 0 or gi == 1:
			await _view(Vector3(cx + 6.0, WorldGen.CITY_Y + 0.5, z + 15.0), atan2(6.0, 15.0), -0.12)
			await _shot("cars_%d_rear" % gi)
		for v in made:
			v.queue_free()
		await _secs(0.3)
	_check("car_shots_done", true)

## A/B screenshots of the cheap world effects (contact shadows, lamp halos) at day and night
func _fx_shots() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var z := 2160.0
	var x0 := -2600.0
	var made: Array = []
	for i in 4:
		var id: String = ["mirado", "bmw_m3", "farmer", "porsche_911"][i]
		made.append(w.spawner.spawn(id, Vector3(x0 + i * 4.8, WorldGen.CITY_Y + 0.6, z), 0.0, Vehicle.Mode.DRIVEN, VehicleCatalog.pick_color(id, rng)))
	w.teleport(Vector3(x0 + 7.2, WorldGen.CITY_Y + 0.5, z - 5.0), 0.0)
	await _secs(2.5)   # let the suspension settle on the ground, then park
	for v in made:
		(v as Vehicle).set_mode(Vehicle.Mode.PARKED)
	for t: float in [13.0, 22.5]:
		Game.time_hours = t
		for v in made:
			(v as Vehicle).headlights_manual = 1
			(v as Vehicle).set_mode(Vehicle.Mode.TRAFFIC if t > 18.0 else Vehicle.Mode.PARKED)
		for on in [true, false]:
			w.fx.visible = on
			w.fx.set_process(on)
			await _view(Vector3(x0 + 3.0, WorldGen.CITY_Y + 2.2, z - 11.0), atan2(-4.0, -11.0), -0.22)
			await _secs(0.6)
			await _shot("fx_%s_%s" % ["day" if t < 18.0 else "night", "on" if on else "off"])
	for v in made:
		v.queue_free()
	# night city street: lamp halos + light pools
	Game.time_hours = 22.5
	for vi in 2:
		for on in [true, false]:
			w.fx.visible = on
			w.fx.set_process(on)
			await _view(Vector3(300, 5, 130), [0.0, PI * 0.5][vi], -0.3)
			await _secs(1.0)
			await _shot("fx_street%d_night_%s" % [vi, "on" if on else "off"])
	# with no real street lights (very low presets) the fake pools are the only lamp light
	var lq: int = Settings.g("lighting_quality")
	Settings.set_value("lighting_quality", 0, false)
	Settings.changed.emit()
	for on in [true, false]:
		w.fx.visible = on
		w.fx.set_process(on)
		await _view(Vector3(300, 5, 130), PI * 0.5, -0.3)
		await _secs(1.0)
		await _shot("fx_street_nolights_%s" % ("on" if on else "off"))
		var pm := w.fx.pools.multimesh
		print("FX pools=", pm.visible_instance_count, " lamp_pools=", w.fx._lamp_pools.size(), " halos=", w.fx.halos.multimesh.visible_instance_count)
	Settings.set_value("lighting_quality", lq, false)
	Settings.changed.emit()
	w.fx.visible = true
	w.fx.set_process(true)
	_check("fx_shots_done", true)

## Real mouse/keyboard input (pushed through the viewport like the OS does), not direct calls:
## open the cheat window with F8, cursor with F9, pick the vehicle tab and press "create" with the mouse.
func _push_key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		get_viewport().push_input(e)
		await get_tree().process_frame

func _click_at(p: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = p
	mm.global_position = p
	get_viewport().push_input(mm)
	await get_tree().process_frame
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		e.global_position = p
		e.pressed = down
		get_viewport().push_input(e)
		await get_tree().process_frame
	await _secs(0.2)

func _dclick_at(p: Vector2) -> void:
	for i in 2:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.position = p
			e.global_position = p
			e.pressed = down
			e.double_click = down and i == 1
			get_viewport().push_input(e)
			await get_tree().process_frame
	await _secs(0.3)

## is the control on screen inside its scroll area (what a player can see without scrolling)?
func _on_screen(c: Control) -> bool:
	var sc := c.get_parent()
	while sc != null and not sc is ScrollContainer:
		sc = sc.get_parent()
	var r := c.get_global_rect()
	return sc == null or (sc as ScrollContainer).get_global_rect().encloses(r)

func _click_ctl(c: Control) -> void:
	var sc := c.get_parent()
	while sc != null and not sc is ScrollContainer:
		sc = sc.get_parent()
	if sc:
		(sc as ScrollContainer).ensure_control_visible(c)
		await _secs(0.1)
	await _click_at(c.get_global_rect().get_center())

func _find_text_button(root: Node, t: String) -> Button:
	for c in root.find_children("*", "Button", true, false):
		if (c as Button).text.trim_prefix("▶ ") == t and (c as Button).is_visible_in_tree():
			return c
	return null

func _cheat_click() -> void:
	Settings.set_value("cheat_window", true, false)
	Settings.set_value("cheat_rect", [], false)   # default window size/place, like a first start
	Settings.changed.emit()
	await _secs(1.0)
	var cw := w.hud.cheat_window
	cw._restore_rect()
	if not cw.visible:
		await _push_key(KEY_F8)
	await _push_key(KEY_F9)
	print("CLICK window visible=", cw.visible, " cursor=", cw.cursor_mode, " rect=", cw.get_global_rect(), " vp=", get_viewport().get_visible_rect().size)
	var tb := cw.tabs.get_tab_bar()
	await _click_at(tb.get_global_transform() * tb.get_tab_rect(3).get_center())
	_check("click_tab_vehicles", cw.tabs.current_tab == 3, "tab=%d" % cw.tabs.current_tab)
	await _secs(0.3)
	var btn := _find_text_button(cw, "Создать транспорт")
	_check("create_car_button_visible_without_scrolling", btn != null and _on_screen(btn), str(btn.get_global_rect() if btn else Rect2()))
	if AUTOTEST_SHOTS_ON():
		await _shot("cheat_click_cars")
	var places := [["start", Vector3.INF], ["downtown", Vector3(-150, 5, 120)], ["midtown", Vector3(900, 5, 300)],
		["suburbs", Vector3(-2450, 5, 650)], ["beach", Vector3(2150, 5, -300)], ["forest", Vector3(-600, 5, -2300)],
		["castillo", w.gen.poi_by_id["autoshop_castillo"]["pos"] + Vector3(-12, 0, -8)], ["airport", Vector3(-2600, 5, 2160)]]
	for pl_info in places:
		if pl_info[1] != Vector3.INF:
			w.teleport(pl_info[1], 0.0)
			await _secs(2.5)
		for in_car in [false, true]:
			if in_car and w.player.vehicle == null:
				continue
			var before := w.cheats.cars.size()
			await _click_at(btn.get_global_rect().get_center())   # no scrolling: what the player sees
			await _secs(0.5)
			_check("click_spawn_%s%s" % [pl_info[0], "_in_car" if in_car else ""], w.cheats.cars.size() > before, "status=" + cw.status_l.text)
		w.cheats.delete_cars()
		if w.player.vehicle:
			w.player.exit_vehicle(true)
		await _secs(0.5)
	# double click on a model in the list spawns it straight away
	var lst: ItemList = cw._car_list
	var sc := lst.get_parent()
	while not sc is ScrollContainer:
		sc = sc.get_parent()
	(sc as ScrollContainer).ensure_control_visible(lst)   # the player scrolls down to the list
	await _secs(0.3)
	var idx := 2
	var ip: Vector2 = lst.get_global_transform() * lst.get_item_rect(idx).get_center()
	ip.y = clampf(ip.y, (sc as ScrollContainer).get_global_rect().position.y + 4.0, (sc as ScrollContainer).get_global_rect().end.y - 4.0)
	var before := w.cheats.cars.size()
	await _dclick_at(ip)
	await _secs(0.5)
	_check("dblclick_list_spawns", w.cheats.cars.size() > before, "status=" + cw.status_l.text + " at " + str(ip) + " list " + str(lst.get_global_rect()))
	w.cheats.delete_cars()
	if w.player.vehicle:
		w.player.exit_vehicle(true)
	await _secs(0.5)
	# Enter on the focused list spawns the selected model
	lst.grab_focus()
	lst.select(1)
	before = w.cheats.cars.size()
	await _push_key(KEY_ENTER)
	await _secs(0.5)
	_check("enter_list_spawns", w.cheats.cars.size() > before, "status=" + cw.status_l.text)
	w.cheats.delete_cars()
	if w.player.vehicle:
		w.player.exit_vehicle(true)
	# NPC tab: create button visible, click spawns
	await _click_at(tb.get_global_transform() * tb.get_tab_rect(2).get_center())
	await _secs(0.3)
	var nb := _find_text_button(cw, "Создать NPC")
	_check("create_npc_button_visible_without_scrolling", nb != null and _on_screen(nb), str(nb.get_global_rect() if nb else Rect2()))
	var pb := w.cheats.peds.size()
	await _click_at(nb.get_global_rect().get_center())
	await _secs(0.5)
	_check("click_spawn_npc", w.cheats.peds.size() > pb, "status=" + cw.status_l.text)
	w.cheats.delete_npcs()

## Bike tricks with real input actions (as the keyboard would press them) on the airport runway
func _press_all(actions: Array, on: bool) -> void:
	for a in actions:
		if on:
			Input.action_press(a)
		else:
			Input.action_release(a)

func _release_all() -> void:
	_press_all(["move_forward", "move_back", "move_left", "move_right", "bike_lean_back", "bike_lean_fwd", "roll_left", "roll_right", "jump"], false)

var _test_bikes: Array = []

func _stunt_bike(model: String) -> Vehicle:
	var pl := w.player
	if pl.vehicle:
		pl.exit_vehicle(true)
	# remove every bike of earlier checks (a crashed one would lie in the way)
	for b in _test_bikes:
		if is_instance_valid(b):
			(b as Vehicle).queue_free()
	_test_bikes.clear()
	await _frames(2)
	_release_all()
	var p := Vector3(-2860, 0, 2160)
	p.y = w.cheats._ground(p) + 0.7
	var v := w.spawner.spawn(model, p, -PI * 0.5, Vehicle.Mode.DRIVEN)
	_test_bikes.append(v)
	await _frames(3)
	pl.enter_vehicle(v)
	await _secs(1.0)
	return v

## launches the bike into the air from height h with speed spd, holds the actions until `until` says stop
func _air_trick(v: Vehicle, h: float, spd: float, actions: Array, axis: String, goal: float) -> void:
	var fwd := -v.global_basis.z
	fwd.y = 0.0
	v.global_position += Vector3(0, h, 0)
	v.linear_velocity = fwd.normalized() * spd + Vector3.UP * 5.0   # thrown up a little: same air time, softer landing
	v.angular_velocity = Vector3.ZERO
	_press_all(actions, true)
	var t := 0.0
	var released := false
	while t < 6.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var air: Dictionary = w.tricks._air
		if not released and not air.is_empty() and absf(float(air.get(axis, 0.0))) >= goal:
			_press_all(actions, false)
			released = true
		if v.air_time == 0.0 and t > 0.5:
			break
		if w.player.vehicle == null:
			break
	_press_all(actions, false)
	await _secs(1.0)

func _stunts() -> void:
	Engine.time_scale = 2.0
	w.cheats.set_god(true)
	w.cheats.set_police_off(true)
	Game.time_hours = 12.0
	w.teleport(Vector3(-2860, 5, 2150), 0.0)
	await _secs(3.0)
	for model: String in ([] if OS.get_environment("STUNT_RAMP_ONLY") != "" else ["skat", "chopper", "bmx", "ktm_450sxf", "trek_marlin7"]):
		var bicycle := String(VehicleCatalog.spec(model).get("cls", "")) == "bicycle"
		# wheelie: speed up, then lean back with the throttle open
		var v := await _stunt_bike(model)
		_press_all(["move_forward"], true)
		await _secs(2.5 if not bicycle else 3.5)
		var max_pitch := 0.0
		var one_wheel := 0.0
		_press_all(["bike_lean_back"], true)
		for i in 180:
			await get_tree().physics_frame
			if i == 120 and AUTOTEST_SHOTS_ON():
				await _shot("trick_%s_wheelie" % model)
			var c := v.bike_contact()
			max_pitch = maxf(max_pitch, v.bike_pitch())
			if c[1] and not c[0]:
				one_wheel += get_physics_process_delta_time()
		_press_all(["bike_lean_back", "move_forward"], false)
		await _secs(0.6 if AUTOTEST_SHOTS_ON() else 1.2)
		if AUTOTEST_SHOTS_ON():
			await _shot("trick_%s_wheelie_done" % model)
			await _secs(0.6)
		var lw: Dictionary = w.tricks.last
		_check("%s_wheelie" % model, lw.get("kind", "") == "wheelie" and float(lw.get("t", 0.0)) > 1.5 and w.player.vehicle == v,
			"one-wheel %.1f s, max pitch %d°, last=%s" % [one_wheel, roundi(rad_to_deg(max_pitch)), str(lw.get("name", "-")) + " " + str(lw.get("parts", ""))])
		# stoppie: speed up, brake hard and lean forward
		_press_all(["move_forward"], true)
		await _secs(2.0)
		_press_all(["move_forward"], false)
		_press_all(["move_back", "bike_lean_fwd"], true)
		var rear_up := 0.0
		for i in 120:
			await get_tree().physics_frame
			var c2 := v.bike_contact()
			if c2[0] and not c2[1]:
				rear_up += get_physics_process_delta_time()
			if v.speed < 0.5:
				break
		_press_all(["move_back", "bike_lean_fwd"], false)
		await _secs(1.0)
		_check("%s_stoppie" % model, rear_up > 0.4 and w.tricks.last.get("kind", "") == "stoppie" and w.player.vehicle == v, "rear wheel up %.2f s, last=%s" % [rear_up, str(w.tricks.last.get("name", "-"))])
		# backflip in the air
		v = await _stunt_bike(model)
		await _air_trick(v, 12.0, 14.0, ["bike_lean_back"], "pitch", TAU - 0.45)
		var lf: Dictionary = w.tricks.last
		_check("%s_backflip" % model, lf.get("kind", "") == "air" and int(lf.get("flips", 0)) == 1 and float(lf.get("pitch", 0.0)) > 0.0 and w.player.vehicle == v,
			"last=%s %s" % [str(lf.get("name", "-")), str(lf.get("parts", lf.get("reason", "")))])
		# frontflip
		v = await _stunt_bike(model)
		await _air_trick(v, 12.0, 14.0, ["bike_lean_fwd"], "pitch", TAU - 0.45)
		lf = w.tricks.last
		_check("%s_frontflip" % model, lf.get("kind", "") == "air" and int(lf.get("flips", 0)) == 1 and float(lf.get("pitch", 0.0)) < 0.0 and w.player.vehicle == v,
			"last=%s %s" % [str(lf.get("name", "-")), str(lf.get("parts", lf.get("reason", "")))])
		# 360 spin
		v = await _stunt_bike(model)
		await _air_trick(v, 12.0, 12.0, ["move_right"], "yaw", TAU - 0.35)
		lf = w.tricks.last
		print("SPIN yaw=", lf.get("yaw", 0.0), " pitch=", lf.get("pitch", 0.0), " roll=", lf.get("roll", 0.0), " t=", lf.get("t", 0.0))
		_check("%s_spin360" % model, lf.get("kind", "") == "air" and int(lf.get("spin", 0)) == 360 and w.player.vehicle == v,
			"last=%s" % str(lf))
		# barrel roll
		v = await _stunt_bike(model)
		await _air_trick(v, 12.0, 14.0, ["roll_right"], "roll", TAU - 0.45)
		lf = w.tricks.last
		_check("%s_barrel_roll" % model, lf.get("kind", "") == "air" and int(lf.get("rolls", 0)) == 1 and w.player.vehicle == v,
			"last=%s %s" % [str(lf.get("name", "-")), str(lf.get("parts", lf.get("reason", "")))])
		# bad landing: half a frontflip, landing on the head -> the rider falls off
		v = await _stunt_bike(model)
		var bails0: int = w.tricks.bails
		await _air_trick(v, 8.0, 10.0, ["bike_lean_fwd"], "pitch", PI)
		await _secs(1.0)
		_check("%s_bad_landing_bails" % model, w.tricks.bails > bails0 and w.player.vehicle == null, "last=%s" % str(w.tricks.last))
	# bunny hop on the bicycle
	var b := await _stunt_bike("bmx")
	_press_all(["move_forward"], true)
	await _secs(2.0)
	var y0 := b.global_position.y
	var top := y0
	Input.action_press("jump")
	for i in 60:
		await get_tree().physics_frame
		top = maxf(top, b.global_position.y)
	Input.action_release("jump")
	_press_all(["move_forward"], false)
	_check("bmx_bunny_hop", top - y0 > 0.5 and w.player.vehicle == b, "rose %.2f m" % (top - y0))
	# a motorbike does not hop: Space stays the rear brake
	var m := await _stunt_bike("skat")
	var my0 := m.global_position.y
	var mtop := my0
	var hb_seen := false
	Input.action_press("jump")
	for i in 40:
		await get_tree().physics_frame
		mtop = maxf(mtop, m.global_position.y)
		hb_seen = hb_seen or m.handbrake
	Input.action_release("jump")
	_check("motorbike_space_is_brake_not_hop", mtop - my0 < 0.3 and hb_seen, "rose %.2f m" % (mtop - my0))
	# a real city stunt ramp: full speed, lean back after take-off, release at ~300°
	for model: String in ["skat", "bmx"]:
		var j: Dictionary = w.gen.stunt_jumps[0]
		var jp: Vector3 = j["pos"]
		var ryaw: float = float(j["yaw"]) + PI
		var rf := Vector3(-sin(ryaw), 0, -cos(ryaw))
		var st := jp - rf * (90.0 if model != "bmx" else 45.0)
		st.y = w.gen.height_at(st.x, st.z) + 0.8
		if w.player.vehicle:
			var ov := w.player.vehicle
			w.player.exit_vehicle(true)
			ov.queue_free()
		w.teleport(st + Vector3(0, 2, 0), ryaw)
		await _secs(2.0)
		var rb := w.spawner.spawn(model, st, ryaw, Vehicle.Mode.DRIVEN)
		_test_bikes.append(rb)
		await _frames(3)
		w.player.enter_vehicle(rb)
		rb.linear_velocity = rf * (32.0 if model != "bmx" else 11.0)
		w.tricks.last = {}
		_press_all(["move_forward"], true)
		var hopped := model != "bmx"
		var lip := jp + rf * 4.5
		var took_off := false
		var released := false
		var air_max := 0.0
		for i in 1200:
			await get_tree().physics_frame
			air_max = maxf(air_max, rb.air_time)
			if not hopped and (rb.global_position - lip).dot(rf) > -1.6:
				hopped = true   # bicycle: bunny hop off the lip for extra height
				Input.action_press("jump")
			var air: Dictionary = w.tricks._air
			if not took_off and rb.air_time > (0.12 if model != "bmx" else 0.15) and rb.global_position.distance_to(jp) < 25.0:
				took_off = true
				_press_all(["bike_lean_back"], true)
			if took_off and AUTOTEST_SHOTS_ON() and not air.is_empty() and float(air.get("pitch", 0.0)) >= PI * 0.9 and not rb.has_meta("shot"):
				rb.set_meta("shot", true)
				await _shot("trick_%s_ramp_flip_mid" % model)
			if took_off and not released and not air.is_empty() and float(air.get("pitch", 0.0)) >= TAU - 0.9:
				_press_all(["bike_lean_back"], false)
				released = true
			if took_off and rb.air_time == 0.0:
				break
			if w.player.vehicle == null:
				break
		_release_all()
		await _secs(0.4)
		if AUTOTEST_SHOTS_ON():
			await _shot("trick_%s_ramp_flip_landed" % model)
		await _secs(0.6)
		Engine.time_scale = 1.0
		var lr: Dictionary = w.tricks.last
		_check("%s_ramp_backflip" % model, took_off and lr.get("kind", "") == "air" and int(lr.get("flips", 0)) == 1 and w.player.vehicle == rb,
			"air %.2f s, last=%s %s" % [air_max, str(lr.get("name", "-")), str(lr.get("parts", lr.get("reason", "")))])
	Engine.time_scale = 1.0
	print("TRICKS money earned in test: $", Game.stats.get("money_earned", 0), " tricks=", Game.stats.get("bike_tricks", 0))
	_release_all()
	if w.player.vehicle:
		w.player.exit_vehicle(true)

## Story mission 4 "Хвост" played for real: the van drives itself to the port, the player keeps a
## safe distance behind it (as a player would). Reports where the van hits buildings or gets stuck.
var _m4_trace: Array = []
var _m4_speed := {}

func _m4_van() -> void:
	var pl := w.player
	w.cheats.set_god(true)
	var shop: Dictionary = w.gen.poi_by_id["autoshop_castillo"]
	var f: Vector2 = shop.get("face", Vector2(0, 1))
	w.teleport((shop["pos"] as Vector3) + Vector3(f.x, 0, f.y) * 12.0, 0.0)
	await _secs(3.0)
	Game.story_index = 3
	w.missions.start(3)
	var van: Vehicle = null
	var t := 0.0
	var stuck := 0.0
	var stuck_events := 0
	var wall_hits := 0
	var last_hit_pos := Vector3.INF
	var max_stuck := 0.0
	var max_queue := 0.0       # waiting behind a car that stands at a red light (a red lasts 20 s) is not being stuck
	var in_queue := false
	var log_t := 0.0
	var start_d := 0.0
	var passed := false
	var fail_reason := ""
	Engine.time_scale = 3.0   # same fixed physics step, three steps per frame: the 4 km drive takes ~3 min
	var t_max := float(OS.get_environment("M4_T")) if OS.get_environment("M4_T") != "" else 900.0
	while t < t_max:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		var m := w.missions.active
		if m == null:
			fail_reason = "mission ended: " + str(w.hud.objective_l.text)
			break
		if pl.cutscene:
			m.skip = true
			continue
		if van == null:
			for sp in m.spawned:
				if sp is Vehicle and is_instance_valid(sp) and (sp as Vehicle).model_id == "courier":
					van = sp
			if van == null:
				continue
			start_d = van.global_position.distance_to(van.ai.target_pos)
			print("M4 van start ", van.global_position.round(), " dest ", van.ai.target_pos.round(), " dist ", roundi(start_d))
		if not is_instance_valid(van):
			fail_reason = "van freed"
			break
		if not w.hud.objective_l.text.contains("Следуйте за фургоном"):
			if w.hud.objective_l.text.contains("Подойдите к складу") or van.ai.arrived:
				passed = true
				break
			continue
		# the player trails ~45 m behind on the van's path (never closer than 14 m, never farther than 260 m)
		log_t -= dt
		if log_t <= 0.0:
			log_t = 1.0
			var back := van.global_position - (-van.global_basis.z) * 45.0
			back.y = w.gen.height_at(back.x, back.z) + 1.5
			if pl.global_position.distance_to(van.global_position) > 70.0 or pl.global_position.distance_to(van.global_position) < 20.0:
				pl.global_position = back
				pl.velocity = Vector3.ZERO
		if fmod(t, 0.25) < dt:
			var tq: Vector3 = van.ai._target_point(van)
			_m4_trace.append("M4T mode %d ai %s stuck %.1f | t=%.2f pos %s yaw %.2f v %.1f thr %.2f brk %.2f st %.2f pi %d/%d tgt %s rev %.1f" % [van.mode, str(van.ai != null), van.ai._stuck if van.ai else -1.0, t, str(Vector2(van.global_position.x, van.global_position.z).round()), van.global_rotation.y, van.speed, van.throttle, van.brake, van.steer, van.ai.path_i, van.ai.path.size(), str(Vector2(tq.x, tq.z).round()), van.ai._reverse])
			if _m4_trace.size() > 48:
				_m4_trace.pop_front()
		var kmh := absf(van.speed) * 3.6
		var bucket := "0-20" if kmh < 20.0 else ("20-40" if kmh < 40.0 else ("40-55" if kmh < 55.0 else "55+"))
		_m4_speed[bucket] = float(_m4_speed.get(bucket, 0.0)) + dt
		# building contacts (static world) and being stuck
		for c in van._contacts:
			var col: Object = c[0]
			if col is StaticBody3D and (c[4] as Vector3).y < 0.6:
				var hp: Vector3 = van.global_position
				if last_hit_pos == Vector3.INF or hp.distance_to(last_hit_pos) > 8.0:
					wall_hits += 1
					last_hit_pos = hp
					print("M4 WALL HIT t=%.1f at %s speed %.1f path_i %d/%d target %s" % [t, str(hp.round()), van.speed, van.ai.path_i, van.ai.path.size(), str(van.ai._target_point(van).round())])
		if absf(van.speed) < 1.0:
			stuck += dt
			in_queue = in_queue or _queued_behind_traffic(van)
			if in_queue:
				max_queue = maxf(max_queue, stuck)
			else:
				max_stuck = maxf(max_stuck, stuck)
			if stuck > 3.0 and fmod(stuck, 3.0) < dt:
				stuck_events += 1
				if stuck_events == 1:
					for line in _m4_trace:
						print(line)
				if stuck_events <= 3:
					var pts := []
					for i in mini(6, van.ai.path.size()):
						pts.append(van.ai.path[i].round())
					var hits := []
					for c in van._contacts:
						hits.append([str(c[0]), (c[4] as Vector3).snapped(Vector3.ONE * 0.1)])
					var q := PhysicsRayQueryParameters3D.new()
					q.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PROP
					q.exclude = [van.get_rid()]
					q.from = van.global_position + Vector3(0, 0.8, 0) + (-van.global_basis.z) * 2.5
					q.to = q.from + (-van.global_basis.z) * 8.0
					var rh := van.get_world_3d().direct_space_state.intersect_ray(q)
					var near := []
					for n2 in get_tree().get_nodes_in_group("vehicles"):
						var v2 := n2 as Vehicle
						if v2 != van and v2.global_position.distance_to(van.global_position) < 8.0:
							near.append("%s %s mode %d up %.2f h %.1f" % [v2.model_id, str(v2.global_position.round()), v2.mode, v2.global_basis.y.y, v2.global_position.y])
					print("M4 NEAR ", near)
					print("M4 RAY hit ", "none" if rh.is_empty() else str(rh["collider"]) + " layer " + str((rh["collider"] as CollisionObject3D).collision_layer if rh["collider"] is CollisionObject3D else -1) + " at " + str((rh["position"] as Vector3).round()) + " d=" + str(snappedf((rh["position"] as Vector3).distance_to(q.from), 0.1)) + " meta " + str((rh["collider"] as Object).get_meta_list()))
					print("M4 STUCK t=%.1f at %s for %.0f s | yaw %.2f up %s | thr %.2f brk %.2f steer %.2f rev %.1f | path_i %d path %s | target %s | contacts %s" % [t, str(van.global_position.round()), stuck,
						van.global_rotation.y, str(van.global_basis.y.snapped(Vector3.ONE * 0.01)), van.throttle, van.brake, van.steer, van.ai._reverse, van.ai.path_i, str(pts), str(van.ai._target_point(van).round()), str(hits)])
		else:
			stuck = 0.0
			in_queue = false
	Engine.time_scale = 1.0
	var left := van.global_position.distance_to(van.ai.target_pos) if is_instance_valid(van) else -1.0
	print("M4 speed time: ", _m4_speed)
	print("M4 result passed=%s t=%.0f wall_hits=%d stuck_events=%d max_stuck=%.1f max_queue=%.1f left=%d fail=%s" % [str(passed), t, wall_hits, stuck_events, max_stuck, max_queue, roundi(left), fail_reason])
	_check("m4_van_reaches_port", passed, "t=%.0f s, %d m left" % [t, roundi(left)])
	_check("m4_van_no_wall_hits", wall_hits == 0, "%d wall hits" % wall_hits)
	_check("m4_van_never_stuck", max_stuck < 12.0 and max_queue < 25.0, "longest stop %.1f s, longest wait in a queue at a red light %.1f s, %d stops over 3 s" % [max_stuck, max_queue, stuck_events])

## a mission van boxed in on every side: a post before it, cars that do not move behind it and beside it. It used to
## stand there for ever and the mission with it (seen once on Windows: 649 seconds)
func _van_jam() -> void:
	w.traffic.set_process(false)
	w.traffic.set_physics_process(false)
	for c in 3:
		var a := Vector3(-2040.0 + c * 1080.0, 0, 960.0)
		var e := int(w.gen.nearest_road_point(a)[0])
		var n0: Vector3 = w.gen.nodes[int(w.gen.edges[e]["a"])]
		var n1: Vector3 = w.gen.nodes[int(w.gen.edges[e]["b"])]
		var d := (n1 - n0).normalized()
		var r := Vector3(-d.z, 0, d.x)
		var p := n0.lerp(n1, 0.35) + r * 2.0
		w.teleport(p - d * 30.0 + Vector3.UP, 0.0)
		await _secs(1.5)
		for n in get_tree().get_nodes_in_group("vehicles"):
			if (n as Node3D).global_position.distance_to(p) < 60.0:
				n.queue_free()
		await _secs(0.2)
		var yaw := atan2(-d.x, -d.z)
		var made: Array = []
		var van := w.spawner.spawn("courier", p + Vector3(0, 0.4, 0), yaw, Vehicle.Mode.DRIVEN)
		van.refuel_full()
		var ai := VehicleAI.new()
		ai.set_goto(w.gen.nodes[int(w.gen.edges[e]["b"])] + d * 480.0, 17.0)
		van.ai = ai
		van.npc_driver = true
		made.append(van)
		var post := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.25
		cyl.height = 5.0
		cs.shape = cyl
		post.add_child(cs)
		w.add_child(post)
		post.global_position = p + d * 3.9 + Vector3(0, 2.5, 0)
		var wall := {0: [[-6.2, 0.0], [0.3, -2.7], [0.3, 2.7]], 1: [[-6.2, 0.0], [-6.2, 2.4], [-1.0, -2.7]], 2: [[-5.9, 0.0]]}
		for q in wall[c]:
			var o := w.spawner.spawn("mirado", p + d * float(q[0]) + r * float(q[1]) + Vector3(0, 0.4, 0), yaw, Vehicle.Mode.TRAFFIC)
			made.append(o)
		var t := 0.0
		while t < 110.0 and van.global_position.distance_to(p) < 60.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			w.player.global_position = van.global_position - d * 25.0 + Vector3(0, 1.0, 0)
			w.player.velocity = Vector3.ZERO
		_check("jam_%d_gets_out" % c, van.global_position.distance_to(p) >= 60.0, "after %.0f s, put back %d times" % [t, ai.rescued])
		await _secs(24.0)
		_check("jam_%d_solid_again" % c, ai._ghosts.is_empty() and ai._ghost == null and van.get_collision_exceptions().is_empty(), "%d, %s" % [ai._ghosts.size(), van.get_collision_exceptions()])
		post.queue_free()
		for m in made:
			if is_instance_valid(m):
				(m as Node).queue_free()
	w.traffic.set_process(true)
	w.traffic.set_physics_process(true)

## lineup screenshots of all real two-wheelers (8 per picture) on the airport runway
func _bike_shots() -> void:
	Game.time_hours = 12.5
	var ids: Array = []
	for r in RealCars.BIKES:
		ids.append(r[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var group := 0
	var i0 := 0
	while i0 < ids.size():
		var made: Array = []
		var z := 2165.0
		var x0 := -2600.0
		for i in mini(8, ids.size() - i0):
			var id: String = ids[i0 + i]
			var v := w.spawner.spawn(id, Vector3(x0 + i * 2.6, WorldGen.CITY_Y + 0.6, z), PI * 0.5, Vehicle.Mode.DRIVEN, VehicleCatalog.pick_color(id, rng))
			made.append(v)
		await _secs(1.5)
		for v in made:
			(v as Vehicle).set_mode(Vehicle.Mode.PARKED)
		w.teleport(Vector3(x0 - 20.0, WorldGen.CITY_Y + 0.5, z - 20.0), 0.0)
		await _secs(0.5)
		var prev_cam := get_viewport().get_camera_3d()
		var cam := Camera3D.new()
		w.add_child(cam)
		cam.fov = 50.0
		for half in 2:
			var cx := x0 + (1.5 + half * 4.0) * 2.6
			cam.global_position = Vector3(cx + 1.2, WorldGen.CITY_Y + 1.7, z + 6.2)
			cam.look_at(Vector3(cx, WorldGen.CITY_Y + 0.55, z))
			cam.make_current()
			await _secs(0.3)
			await _shot("bikes_%d_%d" % [group, half])
		cam.queue_free()
		if prev_cam:
			prev_cam.make_current()
		for v in made:
			v.queue_free()
		await _secs(0.3)
		group += 1
		i0 += 8
	_check("bike_shots_done", true, "%d models" % ids.size())

## the player next to / inside cars from several camera angles (camera clipping into car bodies)
func _car_views() -> void:
	Game.time_hours = 13.0
	var pl := w.player
	var z := 2160.0
	var x0 := -2600.0
	var made: Array = []
	for i in 3:
		var id: String = ["mirado", "grizzly", "porsche_911"][i]
		var v := w.spawner.spawn(id, Vector3(x0 + i * 8.0, WorldGen.CITY_Y + 0.6, z), 0.0, Vehicle.Mode.DRIVEN)
		made.append(v)
	await _secs(2.0)
	for v in made:
		(v as Vehicle).set_mode(Vehicle.Mode.PARKED)
	# on foot, right beside the SUV: camera behind the player swings through the car
	var suv: Vehicle = made[1]
	var k := 0
	for yaw: float in [0.0, PI * 0.5, PI, -PI * 0.5]:
		w.teleport(suv.global_position + Vector3(1.6, 0.3, 0.0), yaw)
		pl.yaw = yaw
		pl.pitch = -0.15
		pl._mouse_idle = 0.0
		await _secs(1.0)
		await _shot("carview_foot_%d" % k)
		k += 1
	# driving: the three camera modes
	pl.enter_vehicle(made[0])
	await _secs(1.0)
	for mode in 3:
		pl._cam_mode = mode
		pl.yaw = made[0].global_rotation.y + 0.6
		await _secs(1.5)
		await _shot("carview_drive_mode%d" % mode)
	pl._cam_mode = 0
	pl.exit_vehicle(true)
	for v in made:
		v.queue_free()
	_check("car_views_done", true)

## Trees / small props near the camera must never be hidden by a visibility range (which Godot measures
## to the centre of a whole 256 m chunk's MultiMesh). Checks spots at chunk corners on every preset.
func _range_hides(gi: GeometryInstance3D, cam: Vector3) -> bool:
	if not gi.is_visible_in_tree():
		return true
	var c := gi.global_transform * gi.get_aabb().get_center()
	var d := cam.distance_to(c)
	if gi.visibility_range_end > 0.0 and d > gi.visibility_range_end + gi.visibility_range_end_margin:
		return true
	return gi.visibility_range_begin > 0.0 and d < gi.visibility_range_begin - gi.visibility_range_begin_margin

func _tree_vis() -> void:
	var st := w.streamer
	var spots := []
	var C := WorldGen.CHUNK
	# chunk corners and edge midpoints in the suburbs, the hills, downtown and the forest
	for base: Vector2 in [Vector2(-2450, 650), Vector2(-150, 410), Vector2(1200, -1700), Vector2(-600, -2300), Vector2(-1500, 300)]:
		var k := w.gen.chunk_of(base.x, base.y)
		var x0 := k.x * C
		var z0 := k.y * C
		for o: Vector2 in [Vector2(6, 6), Vector2(C - 6, 6), Vector2(C * 0.5, 6), Vector2(6, C * 0.5)]:
			spots.append(Vector3(x0 + o.x, 0, z0 + o.y))
	for preset: String in ["lowend", "low", "medium"]:
		Settings.apply_preset(preset)
		Settings.changed.emit()
		var bad := 0
		var checked := 0
		var worst := ""
		for sp: Vector3 in spots:
			var p := Vector3(sp.x, w.gen.height_at(sp.x, sp.z) + 1.0, sp.z)
			w.teleport(p, 0.0)
			st.force_load(p)
			await _secs(0.8)
			var cam := get_viewport().get_camera_3d().global_position
			for k in st.loaded.keys():
				for mmi in (st.loaded[k]["node"] as Node).get_children():
					if not (mmi is MultiMeshInstance3D and mmi.has_meta("vis_kind")):
						continue
					var kind := String(mmi.get_meta("vis_kind"))
					if not kind in ["tree", "pine", "palm", "bush", "bench", "hydrant", "trash", "lamp"]:
						continue
					var mm: MultiMesh = mmi.multimesh
					var hidden := _range_hides(mmi, cam)
					for i in mm.instance_count:
						var wp := (mmi as Node3D).global_transform * mm.get_instance_transform(i).origin
						if wp.distance_to(cam) < 40.0:
							checked += 1
							if hidden:
								bad += 1
								worst = "%s at %s (chunk %s)" % [kind, str(wp.round()), str(k)]
		_check("near_props_visible_%s" % preset, bad == 0, "%d of %d props within 40 m hidden by range; e.g. %s" % [bad, checked, worst])
	Settings.apply_preset("medium")
	Settings.changed.emit()

## walking (and running) from the road straight onto the sidewalk must climb the 15 cm curb without a jump
func _curb() -> void:
	var pl := w.player
	var n_ok := 0
	var n := 0
	var fails := []
	for base: Vector3 in [Vector3(-150, 5, 120), Vector3(900, 5, 300), Vector3(-2450, 5, 650), Vector3(-1500, 5, 300), Vector3(300, 5, 130)]:
		for side: float in [-1.0, 1.0]:
			var rp := w.gen.nearest_road_point(base)
			var e: int = rp[0]
			if e < 0:
				continue
			var ed: Dictionary = w.gen.edges[e]
			var dir := w.gen.edge_dir(e, ed["a"])
			var right := Vector3(-dir.z, 0, dir.x) * side
			var start: Vector3 = (rp[2] as Vector3) + right * (float(ed["width"]) * 0.5 - 1.6) + dir * 6.0
			start.y = w.gen.height_at(start.x, start.z) + 0.3
			for run in [false, true]:
				n += 1
				w.teleport(start, atan2(-right.x, -right.z))
				pl.yaw = atan2(-right.x, -right.z)
				await _secs(0.8)
				var y0 := pl.global_position.y
				var p0 := pl.global_position
				Input.action_press("move_forward")
				if run:
					Input.action_press("sprint")
				await _secs(1.6)
				Input.action_release("move_forward")
				Input.action_release("sprint")
				await _secs(0.3)
				var moved := Vector2(pl.global_position.x - p0.x, pl.global_position.z - p0.z).length()
				var rose := pl.global_position.y - y0
				if moved > 2.6 and rose > 0.1:
					n_ok += 1
				else:
					fails.append("%s moved %.1f rose %.2f" % [str(start.round()), moved, rose])
	_check("curb_step_up", n_ok == n, "%d/%d onto the sidewalk; %s" % [n_ok, n, str(fails.slice(0, 3))])

## peds that flee from a threat on the street side (straight into the houses), and cops chasing a player
## standing behind a building, must never end up inside a building
func _inside_building(p: Vector3) -> bool:
	for b in w.gen.buildings:
		if b.has("gone"):
			continue
		var r: Rect2 = b["rect"]
		if r.grow(-0.35).has_point(Vector2(p.x, p.z)) and p.y < float(b["y0"]) + float(b["h"]):
			return true
	return false

func _ped_walls() -> void:
	var pl := w.player
	w.cheats.set_god(true)
	w.cheats.set_police_off(true)
	var inside := 0
	var moved := 0
	var total := 0
	var bi := 0
	var tested := 0
	while tested < 14 and bi < w.gen.buildings.size():
		var b: Dictionary = w.gen.buildings[bi]
		if b.has("gone"):
			bi += 1
			continue
		bi += 37
		var r: Rect2 = b["rect"]
		if r.size.x < 10.0 or r.size.y < 10.0:
			continue
		var c3 := Vector3(r.get_center().x, 0, r.get_center().y)
		# a sidewalk point 1.5 m in front of the south wall, the threat on the street beyond it
		var sp := Vector3(c3.x, 0, r.end.y + 1.5)
		sp.y = w.gen.height_at(sp.x, sp.z) + 0.2
		if _inside_building(sp):
			continue
		tested += 1
		w.teleport(sp + Vector3(0, 0, 12.0), 0.0)
		await _secs(0.6)
		var peds: Array = []
		for k in 3:
			var p := w.peds.spawn_npc(sp + Vector3(k * 1.5 - 1.5, 0, 0), {}, "test")
			p.state = Ped.S.FLEE
			p.threat = sp + Vector3(k * 1.5 - 1.5, 0, 8.0)
			p.timer = 6.0
			peds.append(p)
		for f in 240:
			await get_tree().physics_frame
			for p in peds:
				if _inside_building((p as Ped).global_position):
					inside += 1
		for p in peds:
			total += 1
			if (p as Ped).global_position.distance_to(sp) > 2.0:
				moved += 1
			w.peds.recycle(p)
	_check("fleeing_peds_stay_outside_buildings", inside == 0, "%d inside-building frames, %d/%d peds ran away along the walls, %d buildings" % [inside, moved, total, tested])
	# a cop chasing the player who stands on the far side of a building
	var b2: Dictionary = {}
	for b in w.gen.buildings:
		if b.has("gone"):
			continue
		var r2: Rect2 = b["rect"]
		if r2.size.x > 14.0 and r2.size.y > 14.0 and float(b["h"]) > 8.0:
			b2 = b
			break
	var rr: Rect2 = b2["rect"]
	var front := Vector3(rr.get_center().x, 0, rr.end.y + 2.0)
	var back := Vector3(rr.get_center().x, 0, rr.position.y - 2.0)
	front.y = w.gen.height_at(front.x, front.z) + 0.2
	back.y = w.gen.height_at(back.x, back.z) + 0.2
	w.teleport(back, 0.0)
	await _secs(0.5)
	var cop := w.peds.spawn_npc(front, {}, "test")
	var cop_in := 0
	var reached := 1e9
	Engine.time_scale = 3.0
	for f in 3600:
		await get_tree().physics_frame
		cop.move_to(pl.global_position, 4.0, get_physics_process_delta_time())
		if _inside_building(cop.global_position):
			cop_in += 1
		reached = minf(reached, Vector2(cop.global_position.x - pl.global_position.x, cop.global_position.z - pl.global_position.z).length())
		if reached < 2.0:
			break
	Engine.time_scale = 1.0
	w.peds.recycle(cop)
	_check("chasing_ped_goes_around_building", cop_in == 0 and reached < 3.0, "%d inside frames, got within %.1f m of the player behind a %dx%d m building" % [cop_in, reached, roundi(rr.size.x), roundi(rr.size.y)])

## with a firearm in hand (not aiming): crosshair on, the character turns with the camera even standing
## still and while strafing, camera over the right shoulder; with fists the old free movement
func _armed() -> void:
	var pl := w.player
	w.teleport(Vector3(-150, 5, 410), 0.0)
	await _secs(1.0)
	Game.weapons["pistol"] = 1
	Game.ammo["pistol"] = 60
	Game.current_weapon = "pistol"
	pl._update_weapon_mesh()
	var errs := []
	for k in 3:
		var yaw0: float = [0.6, -1.4, 2.5][k]
		pl.yaw = yaw0
		await _secs(0.8)
		var d := absf(angle_difference(pl.rotation.y, yaw0))
		if d > 0.08:
			errs.append("standing yaw %.2f body %.2f" % [yaw0, pl.rotation.y])
	if AUTOTEST_SHOTS_ON():
		await _shot("armed_standing")
	_check("armed_crosshair_on", w.hud.crosshair.visible, "")
	_check("armed_shoulder_camera", pl.spring.position.x > 0.35 and pl.spring.spring_length < 3.0, "side %.2f length %.2f" % [pl.spring.position.x, pl.spring.spring_length])
	# strafe right while aiming: the body keeps facing the camera
	pl.yaw = 0.3
	Input.action_press("aim")
	Input.action_press("move_right")
	await _secs(1.2)
	if AUTOTEST_SHOTS_ON():
		await _shot("armed_strafe")
	var ds := absf(angle_difference(pl.rotation.y, 0.3))
	Input.action_release("move_right")
	if ds > 0.1:
		errs.append("strafing body %.2f vs camera 0.30" % pl.rotation.y)
	await _secs(0.8)
	if AUTOTEST_SHOTS_ON():
		await _shot("armed_aiming")
	Input.action_release("aim")
	_check("armed_faces_camera", errs.is_empty(), str(errs))
	# a gun in hand but not aiming: running towards the camera (or sideways) faces the way it runs
	for dn in ["move_back", "move_left"]:
		pl.yaw = 0.3
		await _secs(0.5)
		var p0 := pl.global_position
		Input.action_press(dn)
		await _secs(1.2)
		var mv := pl.global_position - p0
		Input.action_release(dn)
		mv.y = 0.0
		var dot := _face_dir(pl.body).dot(mv.normalized()) if mv.length() > 0.3 else -9.0
		_check("armed_runs_facing_%s" % dn, dot > 0.8, "dot %.2f (1 = facing the way it runs, -1 = backwards)" % dot)
		await _secs(0.5)
	# fists: no crosshair, free facing
	Game.current_weapon = "fists"
	pl._update_weapon_mesh()
	await _secs(0.3)
	_check("fists_no_crosshair", not w.hud.crosshair.visible, "")

## peds strolling on sidewalks must not walk through tree trunks, lamp posts, hydrants, benches...
func _ped_props() -> void:
	var st := w.streamer
	var hits := {}
	var samples := 0
	for base: Vector3 in [Vector3(-150, 5, 410), Vector3(900, 5, 300), Vector3(-2450, 5, 650), Vector3(300, 5, 130), Vector3(-1500, 5, 300)]:
		w.teleport(base, 0.0)
		await _secs(4.0)
		# colliding props near here: [type, world position, radius]
		var props: Array = []
		for k in st.loaded.keys():
			for si in st.loaded[k]["shapes"].keys():
				var e: Array = st.loaded[k]["shapes"][si]
				var typ := String(e[0])
				var xf: Transform3D = e[3]
				var base_t := typ.trim_suffix("_tall")
				var rad := 0.3
				var box := Vector3.ZERO
				if PropLib.COLLIDE.has(base_t):
					var c: Array = PropLib.COLLIDE[base_t]
					if c[0] == "cyl":
						rad = float(c[1]) * xf.basis.get_scale().x
					else:
						box = c[1]   # a box (a bus shelter is 4 m long and 1.6 m deep: test the box, not a 2 m circle)
				props.append([typ, Transform3D(xf.basis.orthonormalized(), xf.origin), rad, box])
		for f in 40:
			await _secs(0.25)
			for pd in w.peds.peds:
				var ped := pd as Ped
				if not ped.visible or ped.state != Ped.S.WALK:
					continue
				samples += 1
				for pr in props:
					var pxf: Transform3D = pr[1]
					var pp := pxf.origin
					var bx: Vector3 = pr[3]
					var inside := false
					if bx != Vector3.ZERO:
						var lp := pxf.affine_inverse() * ped.global_position
						inside = absf(lp.x) < bx.x * 0.5 + 0.2 and absf(lp.z) < bx.z * 0.5 + 0.2
					else:
						inside = Vector2(pp.x - ped.global_position.x, pp.z - ped.global_position.z).length() < float(pr[2]) + 0.2
					if inside:
						hits[pr[0]] = int(hits.get(pr[0], 0)) + 1
						if int(hits[pr[0]]) <= 3:
							print("PEDPROPS hit %s at %s: ped %s state %d rect %s t %.1f" % [pr[0], str(pp), str(ped.global_position), ped.state, str(ped.rect), ped.t])
	var total := 0
	for k in hits.keys():
		total += int(hits[k])
	print("PEDPROPS samples=%d overlaps=%s" % [samples, str(hits)])
	_check("walking_peds_avoid_props", total == 0, "%d overlaps in %d ped samples: %s" % [total, samples, str(hits)])

## nothing may stand inside a building: parked / traffic cars, peds, trees, lamps and other props
func _sanity() -> void:
	var st := w.streamer
	var bad := {}
	var examples := {}
	var counted := {}
	for base: Vector3 in [Vector3(-150, 5, 410), Vector3(900, 5, 300), Vector3(-2450, 5, 650), Vector3(300, 5, 130),
			Vector3(-1500, 5, 300), Vector3(1200, 5, -1700), Vector3(-2100, 5, 1200), Vector3(600, 5, 1600), Vector3(-900, 5, -600)]:
		w.teleport(base, 0.0)
		await _secs(5.0)
		var check := func(kind: String, p: Vector3) -> void:
			counted[kind] = int(counted.get(kind, 0)) + 1
			if _inside_building(p):
				bad[kind] = int(bad.get(kind, 0)) + 1
				if not examples.has(kind):
					examples[kind] = str(p.round())
		for k in st.loaded.keys():
			for si in st.loaded[k]["shapes"].keys():
				var e: Array = st.loaded[k]["shapes"][si]
				check.call("prop:" + String(e[0]), (e[3] as Transform3D).origin)
		for n in get_tree().get_nodes_in_group("vehicles"):
			var v := n as Vehicle
			if v.global_position.distance_to(base) < 400.0:
				check.call("vehicle:" + ["parked", "traffic", "driven", "wreck"][v.mode], v.global_position + Vector3(0, 0.5, 0))
		for pd in w.peds.peds:
			if (pd as Ped).visible:
				check.call("ped", (pd as Ped).global_position + Vector3(0, 0.5, 0))
	var summary := []
	for k in counted.keys():
		if bad.has(k):
			summary.append("%s %d/%d e.g. %s" % [k, bad[k], counted[k], examples[k]])
	print("SANITY counted=", counted)
	_check("nothing_inside_buildings", bad.is_empty(), str(summary))

## Long "complex mission" soak: police at 5 stars (cars, helicopter, SWAT), exploding cars, hostile NPCs,
## shooting, driving across districts — cycle after cycle. Watches memory, objects, nodes, orphan nodes,
## physics bodies and NaN transforms (a NaN body can take the physics engine down).
func _snap(tag: String) -> Dictionary:
	var d := {"tag": tag,
		"mem_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"vmem_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"bodies": int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
		"vehicles": get_tree().get_nodes_in_group("vehicles").size()}
	var by := {}
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		var key := "%s/%s%s%s" % [v.model_id, ["parked", "traffic", "driven", "wreck"][v.mode], "/loose" if w.spawner.loose.has(v) else "",
			"/far" if v.global_position.distance_to(w.player.global_position) > 400.0 else ""]
		by[key] = int(by.get(key, 0)) + 1
	print("SOAK   by kind: ", by)
	print("SOAK %-10s mem %6.1f MB  vmem %6.1f MB  objects %7d  resources %6d  nodes %6d  orphans %4d  active bodies %4d  vehicles %3d" % [tag,
		d["mem_mb"], d["vmem_mb"], d["objects"], d["resources"], d["nodes"], d["orphans"], d["bodies"], d["vehicles"]])
	return d

var _nan_found := 0
func _nan_scan() -> void:
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Node3D
		if not v.global_transform.origin.is_finite() or not v.global_transform.basis.x.is_finite():
			_nan_found += 1
			print("SOAK NaN vehicle ", v.name)
	for pd in w.peds.peds:
		if not (pd as Node3D).global_position.is_finite():
			_nan_found += 1
			print("SOAK NaN ped")
	if not w.player.global_position.is_finite():
		_nan_found += 1
		print("SOAK NaN player")

func _soak() -> void:
	var pl := w.player
	var cycles := int(OS.get_environment("SOAK_CYCLES")) if OS.get_environment("SOAK_CYCLES") != "" else 8
	w.cheats.set_god(true)
	Game.weapons["smg"] = 1
	Game.ammo["smg"] = 99999
	var places := [Vector3(-150, 5, 410), Vector3(900, 5, 300), Vector3(-2450, 5, 650), Vector3(300, 5, 130), Vector3(-1500, 5, 300), Vector3(-2100, 5, 1200)]
	var snaps: Array = [_snap("start")]
	for c in cycles:
		var base: Vector3 = places[c % places.size()]
		w.teleport(base, 0.0)
		await _secs(2.0)
		# cars to blow up, hostiles, police at 5 stars
		w.cheats.spawn_vehicles("mirado", 6, "player", false)
		w.cheats.spawn_npcs("thug", 6, "hostile", "player")
		w.cheats.set_wanted(5)
		Game.current_weapon = "smg"
		pl._update_weapon_mesh()
		for t in 40:
			await _secs(0.5)
			_nan_scan()
			if t % 4 == 0:
				Input.action_press("attack")
			elif t % 4 == 2:
				Input.action_release("attack")
			if t == 10:
				for v in w.cheats.cars:
					if is_instance_valid(v):
						(v as Vehicle).damage(99999.0)
		Input.action_release("attack")
		# get in a car and drive off for a while
		w.cheats.spawn_vehicles("bmw_m3", 1, "player", true)
		Input.action_press("move_forward")
		for t2 in 16:
			await _secs(0.5)
			pl.yaw += 0.05
			_nan_scan()
		Input.action_release("move_forward")
		if pl.vehicle:
			pl.exit_vehicle(true)
		w.cheats.clear_wanted()
		w.cheats.delete_cars()
		w.cheats.delete_npcs()
		await _secs(3.0)
		snaps.append(_snap("cycle %d" % (c + 1)))
	# growth from cycle 2 (warm caches) to the last cycle
	var a: Dictionary = snaps[2] if snaps.size() > 3 else snaps[0]
	var b: Dictionary = snaps[snaps.size() - 1]
	var per := maxf(1.0, float(snaps.size() - 3))
	var grow_obj := (int(b["objects"]) - int(a["objects"])) / per
	var grow_nodes := (int(b["nodes"]) - int(a["nodes"])) / per
	var grow_mem := (float(b["mem_mb"]) - float(a["mem_mb"])) / per
	print("SOAK growth per cycle: objects %.0f nodes %.0f mem %.1f MB orphans %d NaN %d" % [grow_obj, grow_nodes, grow_mem, int(b["orphans"]), _nan_found])
	_check("soak_no_nan", _nan_found == 0, "%d NaN transforms" % _nan_found)
	_check("soak_no_leak", grow_nodes < 40.0 and grow_mem < 8.0 and int(b["orphans"]) < 50, "per cycle: %.0f objects, %.0f nodes, %.1f MB; %d orphan nodes" % [grow_obj, grow_nodes, grow_mem, int(b["orphans"])])

## what collides at a spot (PROBE_AT="x,z"): collider names, shape kinds and heights
func _probe_spot() -> void:
	var a := OS.get_environment("PROBE_AT").split(",")
	var p := Vector3(float(a[0]), 0, float(a[1]))
	p.y = w.gen.height_at(p.x, p.z)
	w.teleport(p + Vector3(0, 30, 0), 0.0)
	await _secs(3.0)
	var space := w.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(10, 3, 10)
	q.shape = bx
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.6, 0))
	q.collision_mask = 0xFFFF
	var hits := space.intersect_shape(q, 64)
	for h in hits:
		var rid: RID = h["rid"]
		var si: int = h["shape"]
		var sh := PhysicsServer3D.body_get_shape(rid, si)
		var info := "type %d" % PhysicsServer3D.shape_get_type(sh)
		if PhysicsServer3D.shape_get_type(sh) == PhysicsServer3D.SHAPE_BOX:
			var he: Vector3 = PhysicsServer3D.shape_get_data(sh)
			var xf: Transform3D = PhysicsServer3D.body_get_shape_transform(rid, si)
			info += " box he %s at %s" % [str(he.snapped(Vector3.ONE * 0.01)), str(xf.origin.snapped(Vector3.ONE * 0.1))]
		var col: Object = h["collider"]
		print("PROBE ", col.name if col is Node else str(col), " layer ", PhysicsServer3D.body_get_collision_layer(rid), " ", info)
	print("PROBE ground ", GameWorld.ground_at(p + Vector3(0, 10, 0)), " gen ", p.y)

## gunfire effects come from pools: a long burst must not create a node per shot
func _fx_pool() -> void:
	var pl := w.player
	w.cheats.set_god(true)
	w.teleport(Vector3(-2600, 5, 2150), 0.0)
	await _secs(2.0)
	var car := w.spawner.spawn("mirado", pl.global_position + Vector3(0, 0.6, -9.0), 0.0, Vehicle.Mode.PARKED)
	await _secs(1.0)
	Game.weapons["smg"] = 1
	Game.ammo["smg"] = 9999
	Game.current_weapon = "smg"
	pl._update_weapon_mesh()
	pl.yaw = 0.0
	pl.pitch = -0.05
	await _secs(0.5)
	var nodes0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	Input.action_press("attack")
	await _secs(1.2)
	if AUTOTEST_SHOTS_ON():
		await _shot("fx_gunfire")
	await _secs(2.0)
	Input.action_release("attack")
	await _secs(0.3)
	var pool := get_tree().current_scene.get_node_or_null("EffectsPool")
	var pooled := pool.get_child_count() if pool else 0
	var nodes1 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var muzzles := pl.find_children("MuzzleFlash", "OmniLight3D", true, false).size()
	print("FXPOOL pooled emitters %d, nodes before %d after %d, muzzle lights %d, ammo left %d" % [pooled, nodes0, nodes1, muzzles, int(Game.ammo["smg"])])
	_check("gunfire_effects_pooled", pooled <= 24 and muzzles == 1 and nodes1 - nodes0 <= 40, "%d emitters in the pool, +%d nodes after ~37 shots" % [pooled, nodes1 - nodes0])
	car.queue_free()

func AUTOTEST_SHOTS_ON() -> bool:
	return OS.get_environment("AUTOTEST_SHOTS") != ""

func _cheat_shots() -> void:
	Settings.set_value("cheat_window", true, false)
	Settings.set_value("cheat_rect", [], false)
	Settings.changed.emit()
	var cs: Vector3 = w.gen.poi_by_id["autoshop_castillo"]["pos"]
	await _look("cheat_00_game", w.gen.nearest_road_point(cs + Vector3(-30, 0, -6))[2] + Vector3(0, 0.3, 0), cs + Vector3(0, 3, 0), 0.0)
	var cw := w.hud.cheat_window
	cw._restore_rect()
	cw.set_cursor_mode(true)
	for i in CheatWindow.TABS.size():
		cw.tabs.current_tab = i
		await _secs(0.4)
		await _shot("cheat_%02d_%s" % [i + 1, ["main", "money", "npc", "cars", "player", "teleport", "world", "police"][i]])
	cw.tabs.current_tab = 0
	cw.search.text = "маш"
	cw._on_search("маш")
	await _secs(0.3)
	await _shot("cheat_09_search")
	cw.search.text = ""
	cw._on_search("")
	cw.toggle_collapsed()
	await _secs(0.3)
	await _shot("cheat_10_collapsed")
	cw.toggle_collapsed()
	cw.set_cursor_mode(false)
	cw.close_window()
	# fuel station: pumping UI
	var st: Dictionary = w.fuel.station_near(w.gen.poi_by_id["gas_hub"]["pos"], 10.0)
	var pump: Vector3 = st["pumps"][0]
	var c: Vector3 = st["center"]
	var side := Vector3(0, 0, 1) if absf(pump.z - c.z) >= absf(pump.x - c.x) else Vector3(1, 0, 0)
	if (pump - c).dot(side) < 0.0:
		side = -side
	var car := w.spawner.spawn("mirado", pump + side * 3.4 + Vector3(0, 0.6, 0), atan2(-side.z, side.x), Vehicle.Mode.PARKED)
	car.fuel_l = 8.0
	await _view(pump + side * 1.3 + Vector3(0, 0.3, 0) - Vector3(side.z, 0, side.x) * 0.0, atan2(side.x, side.z) + PI * 0.75, -0.1)
	Input.action_press("interact")
	await _secs(1.5)
	await _shot("fuel_01_pumping")
	Input.action_release("interact")
	await _secs(0.5)
	await _shot("fuel_02_bill")
	w.interactions.enter_interior(st["poi"])
	await _secs(1.2)
	for ptx in w.interactions.inside["points"]:
		if ptx["action"] == "pay_fuel":
			w.teleport((ptx["pos"] as Vector3) + Vector3(0, 0.1, 0.6), 0.0)
	await _secs(1.0)
	await _shot("fuel_03_kiosk")
	w.interactions._do("shop_store", st["poi"])
	await _secs(0.5)
	await _shot("fuel_04_menu")
	w.hud.close_menu()
	_check("cheat_shots_done", true)

func _road_pt(p: Vector3) -> Vector3:
	var rp := w.gen.nearest_road_point(p)
	return (rp[2] as Vector3) + Vector3(0, 0.3, 0)

func _hub_shots() -> void:
	var g := w.gen
	var P := func(id: String) -> Vector3: return g.poi_by_id[id]["pos"]
	Game.time_hours = 14.0
	var hd: Vector3 = P.call("hospital_castillo")
	await _look("hub_01_hospital", _road_pt(hd + Vector3(-14, 0, -40)), hd + Vector3(10, 9, 0), 0.12)
	var er: Vector3 = g.hub["er"]
	await _look("hub_02_er", _road_pt(er + Vector3(-25, 0, -10)), er + Vector3(0, 2, 0), -0.02)
	var cs: Vector3 = P.call("autoshop_castillo")
	await _look("hub_03_castillo_police", _road_pt(cs + Vector3(-30, 0, -6)), P.call("police_castillo") + Vector3(0, 5, 0), 0.02)
	await _look("hub_03b_castillo", _road_pt(cs + Vector3(25, 0, -8)), cs + Vector3(0, 3, 8), 0.0)
	var tx: Vector3 = P.call("job_taxi")
	await _look("hub_04_taxi_bus", _road_pt(tx + Vector3(20, 0, -4)), tx + Vector3(-25, 0, 22), -0.12)
	var tw: Vector3 = P.call("job_tow")
	await _look("hub_05_tow_yard", _road_pt(tw + Vector3(14, 0, 3)), g.hub["tow_drop"], -0.15)
	var bl: Vector3 = P.call("job_builder")
	await _look("hub_06_construction", bl + Vector3(-22, 0, -16), bl + Vector3(0, 12, 50), 0.15)
	var hp: Vector3 = g.hub["helipad"]
	await _look("hub_07_depot_helipad", P.call("job_trucker") + Vector3(-14, 0, 0), hp, -0.05)
	var fh: Vector3 = P.call("food_hub")
	await _look("hub_08_shops", _road_pt(fh + Vector3(-12, 0, 10)), fh + Vector3(8, 4, -6), 0.0)
	Game.time_hours = 22.5
	await _look("hub_09_night", _road_pt(hd + Vector3(-14, 0, -40)), hd + Vector3(10, 9, 0), 0.1)
	Game.time_hours = 14.0
	# minimap with a GPS route and the world map with icons
	w.teleport(cs + Vector3(0, 0.5, -10), 0.0)
	w.hud.set_waypoint(P.call("job_heli"), "Работа: пилот")
	await _secs(2.0)
	await _shot("hub_10_minimap_route")
	w.hud.open_map()
	await _secs(0.3)
	for c in w.hud.overlay.get_children():
		if c is Minimap:
			(c as Minimap).focus(cs + Vector3(80, 0, 40), 2.4)
	await _secs(0.5)
	await _shot("hub_11_world_map")
	w.hud._close_overlay()
	w.hud.cancel_route(true)
	# hospital interior
	w.interactions.enter_interior(g.poi_by_id["hospital_castillo"])
	await _secs(1.0)
	w.player.yaw = 0.0
	w.player.pitch = -0.15
	await _secs(1.5)
	await _shot("hub_12_hospital_inside")
	w.player.yaw = 0.9
	await _secs(1.0)
	await _shot("hub_13_hospital_er")
	w.player.yaw = -0.9
	await _secs(1.0)
	await _shot("hub_14_hospital_exam")
	w.interactions.leave_interior()
	_check("hub_shots_done", true)

## Loads/unloads districts repeatedly (teleports around the city) and checks memory returns to the same level.
func _leak_test() -> void:
	var spots := [Vector3(-150, 5, 410), Vector3(1500, 5, 200), Vector3(-2450, 5, 650), Vector3(1200, 5, -900), Vector3(-1200, 5, 1200)]
	var ram: Array = []
	var nodes: Array = []
	for lap in 4:
		for p in spots:
			w.teleport(p, 0.0)
			await _secs(1.5)
		w.teleport(spots[0], 0.0)
		await _secs(4.0)
		ram.append(OS.get_static_memory_usage() / 1048576)
		nodes.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		print("LEAK lap %d: %s, chunks %d (built %d, unloaded %d)" % [lap, _mem(), w.builder.built.size(), int(w.builder.stats["built"]), int(w.builder.stats["unloaded"])])
	_check("leak_ram_stable", int(ram[3]) - int(ram[1]) < 25, "RAM by lap %s MB" % str(ram))
	_check("leak_nodes_stable", int(nodes[3]) - int(nodes[1]) < 150, "nodes by lap %s" % str(nodes))

func _dynres_test() -> void:
	Settings.dyn_allowed = true
	Settings.set_value("dynamic_resolution", true, false)
	w.teleport(Vector3(-150, 5, 410), 0.0)
	await _secs(1.0)
	var f0 := await _measure_frames(60)
	Settings.dyn_allowed = true
	var t := 0.0
	while t < 12.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	var f1 := await _measure_frames_dyn(60)
	print("DYNRES fixed scale %.2f: %.1f fps  ->  dynamic scale %.2f: %.1f fps" % [float(Settings.g("render_scale")), 1000.0 / float(f0["frame"]),
		Settings.effective_render_scale(), 1000.0 / float(f1["frame"])])
	_check("dynres_lowers_scale_when_slow", Settings.dyn_scale < 1.0 or float(f0["frame"]) < 18.0, "scale %.2f" % Settings.effective_render_scale())
	Settings.set_value("dynamic_resolution", false, false)
	await _frames(3)
	_check("dynres_off_restores", is_equal_approx(Settings.dyn_scale, 1.0), "scale %.2f" % Settings.effective_render_scale())

func _measure_frames_dyn(n: int) -> Dictionary:
	var ft := 0.0
	await get_tree().process_frame
	var t_last := Time.get_ticks_usec()
	for k in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ft += (now - t_last) / 1000.0
		t_last = now
	return {"frame": ft / n}

func _mission() -> void:
	var pl := w.player
	await _secs(4.0)
	_check("mission1_started", w.missions.active != null, w.missions.active.title if w.missions.active else "")
	# wait for intro call & car spawn
	var car: Vehicle = null
	for k in 600:
		await get_tree().process_frame
		if w.missions.active:
			for s in w.missions.active.spawned:
				if s is Vehicle:
					car = s
		if car:
			break
	_check("mission1_car_spawned", car != null, "")
	if car == null:
		return
	await _secs(1.0)
	pl.enter_vehicle(car)
	await _secs(1.0)
	var gp := w.missions.giver_pos("ray")
	car.global_position = gp + Vector3(0, 1.0, 0)
	car.linear_velocity = Vector3.ZERO
	pl.global_position = car.global_position
	await _secs(3.0)
	await _shot("10_mission_cutscene")
	for k in 60:
		await _secs(0.5)
		if w.missions.active == null:
			break
	_check("mission1_complete", Game.story_index == 1, "story_index %d, money %d" % [Game.story_index, Game.money])

func _shots() -> void:
	var views := [["s_street", 14.0, Vector3(-150, 5, 410)], ["s_beach", 17.0, Vector3(2150, 5, -300)], ["s_suburbs", 10.0, Vector3(-2450, 5, 650)],
		["s_night", 23.0, Vector3(300, 5, 130)], ["s_sunset", 19.5, Vector3(1200, 5, -1700)]]
	for v in views:
		Game.time_hours = v[1]
		w.teleport(v[2], 0.0)
		await _secs(3.0)
		await _shot(v[0])

func _measure(frames: int) -> Array:
	var proc := 0.0
	var phys := 0.0
	for k in frames:
		await get_tree().process_frame
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	return [proc / frames, phys / frames]

func _profile() -> void:
	w.teleport(Vector3(-150, 5, 410), 0.0)
	await _secs(4.0)
	var base: Array = await _measure(240)
	print("PROFILE base process %.2f physics %.2f" % [base[0], base[1]])
	for sys in ["traffic", "peds", "police", "streamer", "activities", "spawner", "hud", "interactions", "sky", "missions", "player"]:
		var n: Node = w.get(sys)
		n.process_mode = Node.PROCESS_MODE_DISABLED
		await _secs(0.5)
		var r: Array = await _measure(180)
		n.process_mode = Node.PROCESS_MODE_INHERIT
		print("PROFILE without %-12s process %.2f (-%.2f) physics %.2f (-%.2f)" % [sys, r[0], base[0] - r[0], r[1], base[1] - r[1]])
		await _secs(0.5)

func _ui() -> void:
	main.show_menu()
	await _secs(1.5)
	await _shot("u1_menu")
	main._crash_notice()
	await _secs(0.4)
	await _shot("u1_crash_notice")
	for c in main.menu.get_children():
		if c is PanelContainer and c.get_child_count() > 0:
			_check("crash_notice_on_screen", get_viewport().get_visible_rect().encloses((c as Control).get_global_rect()), "")
			c.queue_free()
	for nm: String in ["_controls", "_about"]:
		main.call(nm)
		await _secs(0.4)
		await _shot("u1_%s" % nm.trim_prefix("_"))
		for c in main.menu.get_children():
			if c is PanelContainer and c.get_child_count() > 0:
				var pr := (c as Control).get_global_rect()
				_check("menu_panel_on_screen%s" % nm, get_viewport().get_visible_rect().encloses(pr), str(pr))
				c.queue_free()
		await _secs(0.2)
	# settings from the main menu: only the background behind the window, the menu back when it closes
	main._open_settings()
	await _secs(0.5)
	await _shot("u1_settings")
	var spm: SettingsPanel = null
	var others_hidden := true
	for c in main.menu.get_children():
		if c is SettingsPanel:
			spm = c
		elif c is Button or c is VBoxContainer or c is Label:
			others_hidden = others_hidden and not (c as CanvasItem).visible
	_check("menu_settings_alone", spm != null and others_hidden, "")
	if spm:
		spm.close()
	await _secs(0.3)
	var shown_again := true
	for c in main.menu.get_children():
		if c is VBoxContainer:
			shown_again = shown_again and (c as CanvasItem).visible
	_check("menu_back_after_settings", shown_again, "")
	main._new_game()
	await _secs(1.5)
	for c in main.get_children():
		if c is CharCreator:
			print("CREATOR size=", c.size, " anchors=", c.anchor_right, ",", c.anchor_bottom, " vp=", get_viewport().get_visible_rect().size)
			for ch in c.get_children():
				if ch is Control:
					print("   child ", ch.get_class(), " pos=", ch.position, " size=", ch.size)
	await _shot("u2_creator")
	for c in main.get_children():
		if c is CharCreator:
			(c as CharCreator).done.emit(c.app, c.outf)
	while main.world == null or not main.world.ready_done:
		await get_tree().process_frame
	w = main.world
	await _secs(3.0)
	w.hud.open_map()
	await _secs(1.0)
	await _shot("u3_map")
	w.hud._close_overlay()
	w.hud.open_phone()
	await _secs(0.5)
	await _shot("u4_phone")
	w.hud._close_overlay()
	w.hud.open_pause()
	await _secs(0.5)
	await _shot("u5_pause")
	# the way a player opens it: pause menu -> "Настройки"
	var sb: Button = null
	for c in w.hud.overlay.find_children("*", "Button", true, false):
		if (c as Button).text == "Настройки":
			sb = c
	if sb:
		sb.pressed.emit()
	await _secs(0.6)
	await _shot("u6_settings")
	for c in w.hud.overlay.find_children("*", "SettingsPanel", true, false):
		var pr := (c as Control).get_global_rect()
		var vr := get_viewport().get_visible_rect()
		_check("settings_panel_on_screen", vr.encloses(pr), "panel %s in %s" % [str(pr), str(vr)])
	w.hud._close_overlay()
	w.interactions._clothes_menu({"id": "clothes_midtown"})
	await _secs(0.5)
	await _shot("u7_shop")

## Facing / direction checks for characters and vehicles (regression test for "walking backwards" and "cars reversing")
func _face_dir(h: Humanoid) -> Vector3:
	# the humanoid mesh faces its local -Z (nose/eyes are at negative z)
	var f := -h.global_basis.z
	f.y = 0.0
	return f.normalized()

func _orient() -> void:
	var pl := w.player
	w.teleport(Vector3(-120, 5, 240), 0.0)
	pl.yaw = 0.0
	await _secs(1.0)
	for dir_name in ["move_forward", "move_right", "move_back", "move_left"]:
		var p0 := pl.global_position
		Input.action_press(dir_name)
		await _secs(1.2)
		var mv := pl.global_position - p0
		Input.action_release(dir_name)
		mv.y = 0.0
		var dot := _face_dir(pl.body).dot(mv.normalized()) if mv.length() > 0.3 else -9.0
		_check("player_faces_move_" + dir_name, dot > 0.8, "dot %.2f (1 = facing movement, -1 = backwards), moved %.1f m" % [dot, mv.length()])
		await _secs(0.4)
	# pedestrians: compare facing with actual movement (busy downtown street, several samples)
	w.teleport(Vector3(-150, 5, 120), 0.0)
	await _secs(4.0)
	var good := 0
	var total := 0
	var states := {}
	for p in w.peds.peds:
		states[p.state] = int(states.get(p.state, 0)) + 1
	for rep in 6:
		var samples := {}
		var was := {}
		for p in w.peds.peds:
			samples[p] = p.global_position
			was[p] = "state %d '%s' yaw %.0f°" % [p.state, p.mission_tag, rad_to_deg(p.rotation.y)]
		await _secs(0.25)
		for p in samples.keys():
			if not is_instance_valid(p) or not (p as Ped).visible:
				continue
			var mv2: Vector3 = (p as Ped).global_position - samples[p]
			mv2.y = 0.0
			if mv2.length() < 0.2:
				continue
			if mv2.length() > 20.0:
				continue      # nobody runs like that: taken away far off and used again as somebody coming out of a door
			total += 1
			if _face_dir((p as Ped).body).dot(mv2.normalized()) > 0.7:
				good += 1
			else:
				var pd := p as Ped
				print("    wrong way: %s -> state %d yaw %.0f°, moved (%.2f, %.2f) towards %.0f°, off %.2f, %.1f m from the player, corner %d, target %.1f m" % [was[p], pd.state, rad_to_deg(pd.rotation.y), mv2.x, mv2.z,
					rad_to_deg(atan2(-mv2.x, -mv2.z)), pd._off.length(), pd.global_position.distance_to(pl.global_position), pd.near_corner() if pd.rect.size.x > 0.0 else -9, pd.target.distance_to(pd.global_position)])
	_check("peds_face_movement", total > 5 and good >= total * 0.95, "%d / %d moving-ped samples face where they go (states %s)" % [good, total, str(states)])
	# a freshly spawned unoccupied car must stay still
	# vehicle checks on the open airport runway (no obstacles)
	var d := Vector3(1, 0, 0)
	var yaw := atan2(-d.x, -d.z)
	var pos := Vector3(-2700, WorldGen.CITY_Y + 0.9, 2160)
	for model in ["mirado", "vesper", "grizzly", "hauler", "skat", "bmx"]:
		var v := w.spawner.spawn(model, pos, yaw, Vehicle.Mode.DRIVEN)
		v.brake = 1.0
		await _secs(0.5)
		var vp0 := v.global_position
		await _secs(3.0)
		var moved := v.global_position.distance_to(vp0)
		_check("spawned_%s_stays_still" % model, moved < 0.5, "moved %.2f m, speed %.2f" % [moved, v.speed])
		# driving: forward must go forward, S must reverse
		w.teleport(v.global_position + Vector3(-d.z, 0, d.x) * 4.0, 0.0)
		await _secs(0.3)
		pl.enter_vehicle(v)
		var f0 := v.global_position
		await _hold("move_forward", 2.0)
		var fwd_move := (v.global_position - f0).dot(-v.global_basis.z)
		_check("drive_%s_forward" % model, fwd_move > 2.0 and v.speed > 1.0, "moved %.1f m along nose, speed %.1f" % [fwd_move, v.speed])
		await _hold("move_back", 2.5)
		var b0 := v.global_position
		await _hold("move_back", 2.0)
		var back_move := (v.global_position - b0).dot(-v.global_basis.z)
		_check("drive_%s_reverse" % model, back_move < -0.5 and v.gear == -1, "moved %.1f m along nose, gear %d" % [back_move, v.gear])
		# after the player leaves, the vehicle must not roll away backwards
		v.linear_velocity = Vector3.ZERO
		await _secs(0.5)
		pl.exit_vehicle(true)
		var x0 := v.global_position
		await _secs(3.0)
		_check("exited_%s_stays_still" % model, v.global_position.distance_to(x0) < 0.5, "moved %.2f m" % v.global_position.distance_to(x0))
		v.queue_free()
		await _secs(0.3)
	# traffic cars drive nose-first (checked on a busy downtown street)
	w.teleport(Vector3(-150, 5, 410), 0.0)
	await _secs(6.0)
	var ok_t := 0
	var tot_t := 0
	var tpos := {}
	for c in w.traffic.cars:
		tpos[c["v"]] = (c["v"] as Vehicle).global_position
	await _secs(0.2)
	for v2 in tpos.keys():
		if not is_instance_valid(v2):
			continue
		var mvt: Vector3 = (v2 as Vehicle).global_position - tpos[v2]
		if mvt.length() < 0.5:
			continue
		tot_t += 1
		if mvt.normalized().dot(-(v2 as Vehicle).global_basis.z) > 0.8:
			ok_t += 1
	_check("traffic_nose_first", tot_t > 0 and ok_t == tot_t, "%d / %d moving cars" % [ok_t, tot_t])
	# police car told to stop must not reverse
	w.teleport(pos - d * 10.0, 0.0)
	await _secs(0.5)
	var pc := w.spawner.spawn("police", pos + d * 60.0, yaw, Vehicle.Mode.DRIVEN)
	pc.npc_driver = true
	var ai := VehicleAI.new()
	ai.goal = VehicleAI.Goal.STOP
	pc.ai = ai
	await _secs(0.5)
	var pc0 := pc.global_position
	await _secs(3.0)
	_check("ai_stop_no_reverse", pc.global_position.distance_to(pc0) < 0.5, "moved %.2f m" % pc.global_position.distance_to(pc0))

func _reverse_test() -> void:
	var pl := w.player
	for model in ["mirado", "grizzly", "ranger", "hauler", "bus", "police", "swat", "skat"]:
		var pos := Vector3(-2600, WorldGen.CITY_Y + 1.0, 2160)
		var v := w.spawner.spawn(model, pos, -PI * 0.5, Vehicle.Mode.PARKED)
		w.teleport(pos + Vector3(0, 0, 10), 0.0)
		await _secs(0.3)
		pl.enter_vehicle(v)
		await _secs(0.5)
		var p0 := v.global_position
		Input.action_press("move_back")
		var sp := []
		for k in 4:
			await _secs(0.75)
			sp.append("%.1f" % v.speed)
		Input.action_release("move_back")
		var back := (v.global_position - p0).dot(-v.global_basis.z)
		_check("reverse_open_%s" % model, back < -2.0, "moved %.1f m in 3 s, speeds %s, gear %d" % [back, str(sp), v.gear])
		pl.exit_vehicle(true)
		v.queue_free()
		await _secs(0.3)

# ---------------------------------------------------------------- render profiling
func _measure_frames(n: int) -> Dictionary:
	Settings.dyn_allowed = false
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var ft := 0.0
	var rc := 0.0
	var rg := 0.0
	var sc := 0.0
	var ph := 0.0
	var dc := 0
	var pr := 0
	var ob := 0
	var worst := 0.0
	await get_tree().process_frame
	var t_last := Time.get_ticks_usec()
	for k in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var f := (now - t_last) / 1000.0
		t_last = now
		ft += f
		worst = maxf(worst, f)
		rc += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		rg += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		sc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		dc += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		pr += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		ob += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	return {"frame": ft / n, "worst": worst, "rcpu": rc / n, "rgpu": rg / n, "proc": sc / n, "phys": ph / n, "draws": dc / n, "prims": pr / n, "objs": ob / n}

func _fmt_m(name: String, m: Dictionary) -> String:
	return "%-26s frame %6.1f ms (%5.1f fps) worst %6.1f | render cpu %5.1f gpu %6.1f | scripts %4.1f phys %4.1f | draws %4d objs %4d tris %5dk" % [
		name, m["frame"], 1000.0 / maxf(float(m["frame"]), 0.01), m["worst"], m["rcpu"], m["rgpu"], m["proc"], m["phys"], m["draws"], m["objs"], int(m["prims"]) / 1000]

func _view(pos: Vector3, yaw: float, pitch: float) -> void:
	var pl := w.player
	w.teleport(pos, yaw)
	pl.yaw = yaw
	pl.pitch = pitch
	pl._mouse_idle = 0.0
	await _secs(2.5)

func _perfgpu() -> void:
	var views := [["street_downtown", Vector3(-150, 5, 120), 0.0, -0.1], ["street_midtown", Vector3(900, 5, 300), PI * 0.5, -0.1],
		["suburbs", Vector3(-2450, 5, 650), 0.0, -0.15], ["forest_mountain", Vector3(-600, 5, -2300), PI * 0.5, -0.05],
		["beach", Vector3(2150, 5, -300), -PI * 0.5, -0.1]]
	if w.gen.poi_by_id.has("hospital_castillo"):
		var hd: Vector3 = w.gen.poi_by_id["hospital_castillo"]["pos"]
		var rp: Vector3 = w.gen.nearest_road_point(hd + Vector3(-14, 0, -40))[2]
		var dd := hd + Vector3(30, 0, 30) - rp
		views.append(["castillo_district", rp + Vector3(0, 0.8, 0), atan2(-dd.x, -dd.z), -0.05])
	print("PERFGPU preset=%s renderer=%s res=%s" % [Settings.g("preset"), Settings.current_renderer, str(get_viewport().get_visible_rect().size)])
	for tod in ([] if OS.get_environment("PERF_BREAKDOWN_ONLY") != "" else ([[22.5, "night"]] if OS.get_environment("PERF_NIGHT") != "" else [[13.0, "day"], [22.5, "night"]])):
		Game.time_hours = tod[0]
		for v in views:
			var wet: String = OS.get_environment("PERF_WEATHER") if OS.get_environment("PERF_WEATHER") != "" else "clear"
			w.sky.set_weather(wet, true)          # (chance showers would spoil the comparison)
			await _view(v[1], v[2], v[3])
			w.sky.set_weather(wet, true)
			print("PERFGPU " + _fmt_m(String(v[0]) + "_" + String(tod[1]), await _measure_frames(90)))
	if OS.get_environment("PERF_VIEWS_ONLY") != "":
		_check("perfgpu_done", true)
		return
	if OS.get_environment("PERF_COUNTS") != "":
		# what is drawn in the midtown view: triangles by kind of thing
		await _view(views[1][1], views[1][2], views[1][3])
		var full := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		print("COUNT all %d tris, peds %d, cars %d" % [full, w.peds.peds.size(), w.traffic.cars.size()])
		var kinds := {}
		for c in w.streamer.get_children():
			if c is GeometryInstance3D and (c as Node3D).visible:
				var nm := String(c.name).rstrip("0123456789_@")
				if not kinds.has(nm):
					kinds[nm] = []
				(kinds[nm] as Array).append(c)
		kinds["PEDS"] = [w.peds]
		kinds["TRAFFIC"] = [w.traffic]
		kinds["SPAWNED"] = [w.spawner] if w.spawner is Node3D else []
		kinds["LIFE"] = [w.life]
		for k in kinds:
			for c in kinds[k]:
				(c as Node3D).visible = false
			await get_tree().process_frame
			await get_tree().process_frame
			await get_tree().process_frame
			var now := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			if absi(full - now) > 400:
				print("COUNT %s: %d tris" % [k, full - now])
			for c in kinds[k]:
				(c as Node3D).visible = true
		_check("perfgpu_done", true, "")
		return
	# feature cost breakdown at the downtown street, day
	Game.time_hours = 13.0
	await _view(Vector3(-150, 5, 120), 0.0, -0.1)
	var base := await _measure_frames(90)
	print("PERFGPU " + _fmt_m("BASE", base))
	var toggles := {
		"no_sky_updates": [func() -> void: w.sky.process_mode = Node.PROCESS_MODE_DISABLED, func() -> void: w.sky.process_mode = Node.PROCESS_MODE_INHERIT],
		"no_shadows": [func() -> void: w.sky.sun.shadow_enabled = false, func() -> void: w.sky.apply_settings()],
		"no_detail_props": [func() -> void: _toggle_children(w.streamer, false, "D_"), func() -> void: _toggle_children(w.streamer, true, "D_")],
		"no_far_forest": [func() -> void: w.streamer.get_node("FarForest").visible = false, func() -> void: w.streamer.get_node("FarForest").visible = true],
		"no_hlod": [func() -> void: w.builder.get_node("HLOD").visible = false, func() -> void: w.builder.get_node("HLOD").visible = true],
		"no_city_chunks": [func() -> void: w.builder.get_node("City").visible = false, func() -> void: w.builder.get_node("City").visible = true],
		"no_terrain": [func() -> void: w.builder.get_node("Terrain").visible = false, func() -> void: w.builder.get_node("Terrain").visible = true],
		"no_water": [func() -> void: w.builder.water.visible = false, func() -> void: w.builder.water.visible = true],
		"no_peds": [func() -> void: w.peds.visible = false, func() -> void: w.peds.visible = true],
		"no_traffic": [func() -> void: w.traffic.visible = false, func() -> void: w.traffic.visible = true],
		"no_landmarks": [func() -> void: w.builder.landmarks.visible = false, func() -> void: w.builder.landmarks.visible = true],
		"no_glow_fog": [func() -> void:
				w.sky.env.glow_enabled = false
				w.sky.env.fog_enabled = false, func() -> void:
				w.sky.env.fog_enabled = true
				w.sky.apply_settings()],
		"no_hud": [func() -> void: w.hud.visible = false, func() -> void: w.hud.visible = true],
		"half_resolution": [func() -> void: get_viewport().scaling_3d_scale = 0.5, func() -> void: Settings.apply()],
		"flat_building_shader": [func() -> void: _swap_shader("building", true), func() -> void: _swap_shader("building", false)],
		"flat_terrain_shader": [func() -> void: _swap_shader("terrain", true), func() -> void: _swap_shader("terrain", false)],
		"flat_road_ground": [func() -> void:
				_swap_shader("road", true)
				_swap_shader("ground", true), func() -> void:
				_swap_shader("road", false)
				_swap_shader("ground", false)],
	}
	for k in toggles.keys():
		(toggles[k][0] as Callable).call()
		await _secs(0.5)
		var m := await _measure_frames(60)
		print("PERFGPU " + _fmt_m(k, m) + "   saves %.1f ms" % (float(base["frame"]) - float(m["frame"])))
		(toggles[k][1] as Callable).call()
		await _secs(0.3)
	_check("perfgpu_done", true, "")

var _orig_shaders := {}
func _swap_shader(mat_name: String, flat: bool) -> void:
	var m := Mats.get_mat(mat_name) as ShaderMaterial
	if flat:
		_orig_shaders[mat_name] = m.shader
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nvoid fragment(){ ALBEDO = vec3(0.5); ROUGHNESS = 0.8; }"
		m.shader = sh
	elif _orig_shaders.has(mat_name):
		m.shader = _orig_shaders[mat_name]

func _toggle_children(n: Node, vis: bool, prefix: String) -> void:
	for c in n.get_children():
		if c is Node3D and String(c.name).begins_with(prefix):
			(c as Node3D).visible = vis


## same view in old and new builds: a street at a chunk edge on the LOW-END preset (trees used to vanish here)
func _tree_shot() -> void:
	Settings.apply_preset("lowend")
	Settings.changed.emit()
	Game.time_hours = 12.0
	for i in 2:
		var p: Vector3 = [Vector3(-1546, 5, 396), Vector3(-1290, 5, 248)][i]
		w.teleport(p, [0.4, -2.2][i])
		w.player.yaw = [0.4, -2.2][i]
		w.player.pitch = -0.12
		await _secs(4.0)
		await _shot("treeshot_%d" % i)


## cheat speed ×3 on the fastest hypercar, flat out along long straights, through the city and off the coast:
## logs speed, ground clearance, streaming backlog and memory so a crash or a fall through the ground shows up
func _hyper() -> void:
	var pl := w.player
	var runs := [
		["highway_west", Vector3(-150.0, 0, -2406.0), Vector3(-1, 0, 0)],
		["street_east", Vector3(-600.0, 0, 0.0), Vector3(1, 0, 0)],
		["south_sea", Vector3(240.0, 0, 600.0), Vector3(0, 0, 1)],
		["north_mtn", Vector3(-1500.0, 0, -700.0), Vector3(0, 0, -1)],
	]
	var only := OS.get_environment("HYPER_RUN")
	var dur := float(OS.get_environment("HYPER_SECS")) if OS.get_environment("HYPER_SECS") != "" else 25.0
	Vehicle.cheat_speed = 3.0
	for r in runs:
		var name: String = r[0]
		if only != "" and name != only:
			continue
		var start: Vector3 = r[1]
		var dir: Vector3 = r[2]
		start.y = w.gen.height_at(start.x, start.z) + 0.8
		var yaw := atan2(-dir.x, -dir.z)
		w.teleport(start + Vector3(0, 0, 0), yaw)
		await _secs(1.0)
		var v := w.spawner.spawn("bugatti_chiron", start, yaw, Vehicle.Mode.DRIVEN)
		v.refuel_full()
		await _secs(0.3)
		pl.global_position = start - dir * 3.0
		pl.enter_vehicle(v)
		await _secs(0.3)
		Input.action_press("move_forward")
		var t := 0.0
		var log_t := 0.0
		var vmax := 0.0
		var worst := 99.0
		var under := 0
		var bad := ""
		var last_hp := v.health
		while t < dur:
			await get_tree().process_frame
			t += get_process_delta_time()
			if not is_instance_valid(v):
				bad = "vehicle freed"
				break
			var p := v.global_position
			if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)) or not is_finite(v.linear_velocity.length()):
				bad = "NaN"
				break
			var clr := p.y - w.gen.height_at(p.x, p.z)
			worst = minf(worst, clr)
			if clr < -2.5:
				under += 1
			vmax = maxf(vmax, v.linear_velocity.length())
			if v.health < last_hp - 50.0:
				var what := []
				for c in v._contacts:
					var o: Object = c[0]
					what.append("%s%s@%s n=%s" % [o.get_class() if o else "?", (" " + String((o as Node).name)) if o is Node else "", str((c[3] as Vector3).round()), str((c[4] as Vector3).snapped(Vector3.ONE * 0.01))])
				print("HYPER HIT %s at (%.0f, %.1f, %.0f) %.0f km/h hp %.0f -> %.0f: %s" % [name, p.x, p.y, p.z, v.linear_velocity.length() * 3.6, last_hp, v.health, str(what)])
			last_hp = v.health
			log_t -= get_process_delta_time()
			if log_t <= 0.0:
				log_t = 0.5
				print("HYPER %s t=%.1f pos=(%.0f, %.1f, %.0f) %.0f km/h clr=%.1f chunks=%d q=%d built=%d fps=%d mem=%d MB vram=%d MB nodes=%d active=%d hp=%.0f" % [
					name, t, p.x, p.y, p.z, v.linear_velocity.length() * 3.6, clr, w.streamer.loaded.size(), w.streamer.queue.size(),
					w.builder.built.size(), Engine.get_frames_per_second(), OS.get_static_memory_usage() / 1048576,
					int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
					int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), v.health])
		Input.action_release("move_forward")
		print("HYPER %s done: max %.0f km/h, worst clearance %.1f m, %d frames under ground %s" % [name, vmax * 3.6, worst, under, bad])
		# crashing into traffic at 1000 km/h is allowed (the car may blow up); going under the ground,
		# leaving the world or a broken (NaN) position is not
		_check("hyper_" + name, bad != "NaN" and under == 0, "max %.0f km/h, worst clearance %.1f, under %d %s" % [vmax * 3.6, worst, under, bad])
		if is_instance_valid(v) and pl.vehicle == v:
			pl.exit_vehicle(true)
		await _secs(0.2)
		if is_instance_valid(v):
			v.queue_free()
		await _secs(0.5)
	Vehicle.cheat_speed = 1.0


## drive through the highway tunnel in both directions at a normal speed
func _tunnel_drive() -> void:
	var pl := w.player
	for dirn: float in [-1.0, 1.0]:
		var x0 := -1180.0 if dirn < 0.0 else -2060.0
		var lane := -2406.0 if dirn < 0.0 else -2394.0
		var start := Vector3(x0, w.gen.height_at(x0, lane) + 0.8, lane)
		var yaw := atan2(-dirn, 0.0)
		w.teleport(start, yaw)
		await _secs(1.0)
		var v := w.spawner.spawn("mirado", start, yaw, Vehicle.Mode.DRIVEN)
		v.refuel_full()
		await _secs(0.3)
		pl.enter_vehicle(v)
		await _secs(0.3)
		var t := 0.0
		var minx := 1e9
		var maxx := -1e9
		while t < 80.0 and is_instance_valid(v):
			var sp := v.linear_velocity.length()
			if sp < 22.0:
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
			# keep the lane
			var dz := lane - v.global_position.z
			var head := -v.global_basis.z
			var err := head.signed_angle_to(Vector3(dirn, 0, dz * 0.04).normalized(), Vector3.UP)
			Input.action_release("move_left"); Input.action_release("move_right")
			if err > 0.03:
				Input.action_press("move_left")
			elif err < -0.03:
				Input.action_press("move_right")
			await get_tree().physics_frame
			t += 1.0 / 60.0
			minx = minf(minx, v.global_position.x)
			maxx = maxf(maxx, v.global_position.x)
			if (dirn < 0.0 and v.global_position.x < -2080.0) or (dirn > 0.0 and v.global_position.x > -1160.0):
				break
		Input.action_release("move_forward"); Input.action_release("move_left"); Input.action_release("move_right")
		var through := (dirn < 0.0 and minx < -2000.0) or (dirn > 0.0 and maxx > -1240.0)
		if is_instance_valid(v):
			print("TUNNEL dir %d: x %.0f..%.0f, at (%.0f, %.1f, %.0f) hp %.0f" % [int(dirn), minx, maxx, v.global_position.x, v.global_position.y, v.global_position.z, v.health])
		_check("tunnel_dir_%d" % int(dirn), through, "x %.0f..%.0f" % [minx, maxx])
		if is_instance_valid(v) and pl.vehicle == v:
			pl.exit_vehicle(true)
		await _secs(0.3)
		if is_instance_valid(v):
			v.queue_free()


## a free spot on the east river bank (land, no building) to drive into the river from
func _river_bank() -> Vector3:
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.WORLD | Layers.PROP
	for zi in 80:
		var z := -500.0 + zi * 23.0
		var ok := true
		for x: float in [-985.0, -975.0, -965.0, -955.0]:
			var g := w.gen.height_at(x, z)
			q.from = Vector3(x, g + 40.0, z)
			q.to = Vector3(x, g - 1.0, z)
			var hit := w.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or (hit["position"] as Vector3).y > g + 0.6:
				ok = false
				break
		if ok and w.gen.height_at(-985.0, z) > 3.0 and w.gen.height_at(-925.0, z) < -3.0:
			return Vector3(-985.0, w.gen.height_at(-985.0, z) + 0.8, z)
	return Vector3.INF

## cars in deep water: drag, the engine floods and stalls (no driving along the river bed), the body
## sinks, the driver gets out and swims; a repaired car runs again; shallow water is fine
func _car_water() -> void:
	var pl := w.player
	var p0 := Vector3(-1100.0, 5.0, 0.0)
	w.teleport(p0, 0.0)
	await _secs(1.0)
	var start := _river_bank()
	_check("water_bank_found", start != Vector3.INF, str(start))
	if start == Vector3.INF:
		return
	var yaw := atan2(-1.0, 0.0)   # facing +X, into the river
	w.teleport(start + Vector3(-4, 0, 0), yaw)
	await _secs(1.0)
	var v := w.spawner.spawn("mirado", start, yaw, Vehicle.Mode.DRIVEN)
	v.refuel_full()
	await _secs(0.3)
	pl.enter_vehicle(v)
	await _secs(0.3)
	Input.action_press("move_forward")
	var t := 0.0
	var entered_t := -1.0
	var stalled_t := -1.0
	var max_in := 0.0
	while t < 14.0 and is_instance_valid(v):
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if v.in_water and entered_t < 0.0:
			entered_t = t
			print("WATER entered at %.1f s, %.0f km/h, x=%.0f" % [t, v.linear_velocity.length() * 3.6, v.global_position.x])
		if entered_t > 0.0:
			max_in = maxf(max_in, v.linear_velocity.length())
		if v.flooded and stalled_t < 0.0:
			stalled_t = t
			print("WATER stalled at %.1f s (%.1f s in water), depth %.1f m, %.0f km/h" % [t, t - entered_t, v.water_depth, v.linear_velocity.length() * 3.6])
		if pl.vehicle == null:
			break
	var x_stall := v.global_position.x
	# keep the throttle down: a drowned engine must not push the car along the bottom
	await _secs(4.0)
	var crawl := absf(v.global_position.x - x_stall)
	Input.action_release("move_forward")
	print("WATER after stall: moved %.1f m in 4 s, speed %.1f, depth %.1f, y %.1f, in car %s" % [crawl, v.linear_velocity.length(), v.water_depth, v.global_position.y, str(pl.vehicle == v)])
	_check("water_entered", entered_t > 0.0, "entered after %.1f s" % entered_t)
	_check("water_stalls", stalled_t > 0.0 and stalled_t - entered_t < 7.0, "stalled %.1f s after entering" % (stalled_t - entered_t))
	_check("water_no_bottom_driving", crawl < 2.5, "moved %.1f m with the throttle down after the stall" % crawl)
	# the car sinks and the driver bails out and swims
	var t2 := 0.0
	while t2 < 40.0 and pl.vehicle == v:
		await _secs(0.5)
		t2 += 0.5
	await _secs(2.0)
	print("WATER car y %.1f (bed %.1f), player in car %s, swimming %s" % [v.global_position.y, w.gen.height_at(v.global_position.x, v.global_position.z), str(pl.vehicle == v), str(pl.swimming)])
	_check("water_car_sinks", v.global_position.y < w.gen.height_at(v.global_position.x, v.global_position.z) + 2.0, "car y %.1f" % v.global_position.y)
	_check("water_driver_swims", pl.vehicle == null and pl.swimming, "out of the car and swimming")
	v.repair()
	_check("water_repair_unfloods", not v.flooded, "")
	if is_instance_valid(v):
		v.queue_free()
	await _secs(0.5)
	# shallow water at the beach: wading is fine
	var bx := WorldGen.coast_x(600.0) - 6.0
	var bs := Vector3(bx - 30.0, w.gen.height_at(bx - 30.0, 600.0) + 0.8, 600.0)
	w.teleport(bs + Vector3(-4, 0, 0), yaw)
	await _secs(1.0)
	var v2 := w.spawner.spawn("grizzly", bs, yaw, Vehicle.Mode.DRIVEN)
	v2.refuel_full()
	await _secs(0.3)
	pl.enter_vehicle(v2)
	await _secs(0.3)
	var deepest := 0.0
	Input.action_press("move_forward")
	var t3 := 0.0
	while t3 < 6.0 and is_instance_valid(v2):
		await get_tree().physics_frame
		t3 += 1.0 / 60.0
		deepest = maxf(deepest, v2.water_depth)
		if v2.water_depth > 0.4:
			break
	Input.action_release("move_forward")
	print("WATER shallow: deepest %.2f m, flooded %s, x %.0f" % [deepest, str(v2.flooded), v2.global_position.x])
	_check("water_shallow_ok", deepest > 0.05 and not v2.flooded, "deepest %.2f m" % deepest)
	if pl.vehicle == v2:
		pl.exit_vehicle(true)
	await _secs(0.3)
	if is_instance_valid(v2):
		v2.queue_free()

## the ground can't be passed: a car dropped at 1000 km/h straight down, a car fired horizontally at
## 1000 km/h into the sea wall, bodies put under the ground or outside the world all end up on top
func _shell_test() -> void:
	var pl := w.player
	print("SHELL boxes %d" % w.builder.shell_boxes)
	var spots := [Vector3(-200.0, 0, 120.0), Vector3(-1700.0, 0, -1500.0), Vector3(1500.0, 0, -2000.0), Vector3(2600.0, 0, 300.0)]
	var fails := []
	for p: Vector3 in spots:
		w.teleport(p + Vector3(8, 0, 8), 0.0)
		await _secs(1.0)
		var g := w.gen.height_at(p.x, p.z)
		var v := w.spawner.spawn("bugatti_chiron", Vector3(p.x, g + 40.0, p.z), 0.0, Vehicle.Mode.DRIVEN)
		await get_tree().physics_frame
		v.linear_velocity = Vector3(0, -280.0, 0)
		var lowest := 1e9
		for i in 150:
			await get_tree().physics_frame
			if not is_instance_valid(v):
				break
			lowest = minf(lowest, v.global_position.y - w.gen.height_at(v.global_position.x, v.global_position.z))
		print("SHELL drop at (%.0f, %.0f): ground %.1f, lowest clearance %.1f, rescues %d" % [p.x, p.z, g, lowest, w.rescues])
		if lowest < -3.0:
			fails.append("drop %s %.1f" % [str(p), lowest])
		if is_instance_valid(v):
			v.queue_free()
	_check("shell_drop_1000kmh", fails.is_empty(), str(fails))
	# under the ground: put back on top
	var p2 := Vector3(-300.0, 0, 200.0)
	w.teleport(p2, 0.0)
	await _secs(1.0)
	var r0 := w.rescues
	var v2 := w.spawner.spawn("mirado", Vector3(p2.x + 10, w.gen.height_at(p2.x + 10, p2.z) - 12.0, p2.z), 0.0, Vehicle.Mode.DRIVEN)
	await _secs(1.5)
	var clr := v2.global_position.y - w.gen.height_at(v2.global_position.x, v2.global_position.z)
	_check("shell_rescue_car", w.rescues > r0 and clr > -1.0, "clearance %.1f after rescue, rescues %d" % [clr, w.rescues - r0])
	v2.queue_free()
	pl.global_position = Vector3(p2.x, w.gen.height_at(p2.x, p2.z) - 20.0, p2.z)
	await _secs(0.5)
	clr = pl.global_position.y - w.gen.height_at(pl.global_position.x, pl.global_position.z)
	_check("shell_rescue_player", clr > -1.0, "clearance %.1f" % clr)
	# a car fired at the edge of the world at 1000 km/h stays inside
	var e := Isles.LIMIT - 400.0
	var ps := Vector3(e, 2.0, 100.0)
	w.teleport(Vector3(e - 30.0, 2.0, 100.0), 0.0)
	await _secs(1.0)
	var v3 := w.spawner.spawn("bugatti_chiron", ps, -PI * 0.5, Vehicle.Mode.DRIVEN)
	await get_tree().physics_frame
	v3.linear_velocity = Vector3(280.0, 0, 0)
	var maxx := -1e9
	for i in 240:
		await get_tree().physics_frame
		if not is_instance_valid(v3):
			break
		maxx = maxf(maxx, v3.global_position.x)
		if i % 20 == 0:
			v3.linear_velocity.x = maxf(v3.linear_velocity.x, 200.0)
	print("SHELL edge: furthest x %.0f (wall at %.0f), y %.1f" % [maxx, Isles.LIMIT - WorldBuilder.WALL_INSET, v3.global_position.y if is_instance_valid(v3) else 0.0])
	_check("shell_edge_wall", maxx < Isles.LIMIT - WorldBuilder.WALL_INSET + 1.0 and is_instance_valid(v3) and v3.global_position.y > -60.0, "furthest x %.0f" % maxx)
	if is_instance_valid(v3):
		v3.queue_free()


## the whole world map as an image (needs a renderer: run under xvfb)
func _map_shot() -> void:
	await _secs(1.0)
	var img := w.hud.map_tex.get_image()
	if img:
		img.save_png(shots + "worldmap.png")
		print("MAPSHOT saved %dx%d" % [img.get_width(), img.get_height()])


## views of the new west: the town, the desert and a mesa, the west beach, the sea floor at the edge
func _west_shots() -> void:
	Game.time_hours = 11.0
	var views := [["town", Vector3(-3780, 0, 60), 1.2, -0.05], ["town_avenue", Vector3(-3500, 0, 8), 1.5708, -0.02],
		["desert_road", Vector3(-3720, 0, -700), 0.0, -0.04], ["mesa", Vector3(-3500, 0, -2150), 0.9, 0.02],
		["west_beach", Vector3(-4330, 0, 500), 1.5708, -0.1], ["dunes", Vector3(-3950, 0, -600), 2.4, -0.06],
		["old_west_edge", Vector3(-2990, 0, 240), 1.5708, -0.03], ["port_sea", Vector3(600, 0, 2640), 3.1416, -0.12]]
	for v in views:
		var p: Vector3 = v[1]
		p.y = w.gen.height_at(p.x, p.z) + 1.0
		w.teleport(p, float(v[2]))
		w.player.yaw = float(v[2])
		w.player.pitch = float(v[3])
		await _secs(3.0)
		await _shot("west_" + String(v[0]))
		print("SHOT %s at %s district %s" % [v[0], str(p.round()), WorldGen.DISTRICT_NAMES[WorldGen.district_at(p.x, p.z)]])


## the high-speed railway: climb the stairs to the airport station, wait for a train, ride it (fast) to the
## next station and get off; then hang on to the outside of a train and (very likely) slip off
func _train_test() -> void:
	var rw := w.railway
	var pl := w.player
	w.god_mode = true
	print("TRAIN line %.0f m, cycle %.0f s, stations at %s" % [rw.length, rw.cycle, str(rw._st_s)])
	var c: Vector2 = rw._st_c[1]
	var zc := c.y + (Railway.PLAT_OUT + Railway.STAIR_W * 0.5 + 0.5)
	var x_top := c.x + Railway.PLAT_HALF - 3.0
	var bottom := w.gen.height_at(x_top + 14.0, zc) + 0.15
	var foot := x_top + (Railway.PLAT_TOP - bottom) / tan(Railway.STAIR_SLOPE)
	w.teleport(Vector3(foot + 2.0, bottom + 0.3, zc), PI * 0.5)
	pl.yaw = PI * 0.5   # facing -x (west), up the stairs
	await _secs(1.0)
	Input.action_press("move_forward")
	var t := 0.0
	while t < 16.0 and pl.global_position.y < Railway.PLAT_TOP - 0.3:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	await _secs(0.5)
	Input.action_release("move_forward")
	print("TRAIN stairs: y %.2f (platform %.2f) after %.1f s at %s" % [pl.global_position.y, Railway.PLAT_TOP, t, str(pl.global_position.round())])
	_check("train_stairs_climb", pl.global_position.y > Railway.PLAT_TOP - 0.5, "y %.1f" % pl.global_position.y)
	# on the south platform: wait, then board
	w.teleport(Vector3(c.x, Railway.PLAT_TOP + 0.3, c.y + 6.0), 0.0)
	await _secs(1.0)
	var pr := rw.prompt_text()
	print("TRAIN prompt: " + pr)
	if pr.begins_with("Поезд через"):
		await rw.interact()
		await _secs(1.0)
		pr = rw.prompt_text()
	_check("train_arrives", pr.begins_with("Сесть"), pr)
	await _secs(1.0)
	var boarded_npcs := int(w.get_meta("hsr_boarded", 0))
	rw.interact()
	await _secs(0.5)
	_check("train_board", rw.riding() and pl.train_car != null, "")
	var from_x := pl.global_position.x
	var t2 := 0.0
	var vmax := 0.0
	var tr: Dictionary = rw._ride.get("train", {})
	Engine.time_scale = 3.0
	# (boarding at the start of the stop the ride took a little over 300 s: the cap is the whole cycle)
	while t2 < 600.0 and rw.riding():
		await _secs(0.25)
		t2 += 0.25 * 3.0
		vmax = maxf(vmax, absf(float(tr.get("v", 0.0))))
		if int(tr.get("stop", -1)) >= 0 and int(tr["stop"]) != 1 and t2 > 10.0:
			Engine.time_scale = 1.0
			await _secs(0.5)
			print("TRAIN at %s after ~%.0f s, top speed %.0f km/h" % [rw._names[int(tr["stop"])], t2, vmax * 3.6])
			rw.interact()
			break
	Engine.time_scale = 1.0
	await _secs(1.0)
	var at := pl.global_position
	print("TRAIN got off at %s (from x %.0f)" % [str(at.round()), from_x])
	_check("train_fast", vmax * 3.6 > 280.0, "top %.0f km/h" % (vmax * 3.6))
	_check("train_ride_next_station", not rw.riding() and absf(at.x - from_x) > 1500.0 and at.y > Railway.PLAT_TOP - 0.5, "at %s" % str(at.round()))
	_check("train_npcs_board", int(w.get_meta("hsr_boarded", 0)) > boarded_npcs or rw._station_npcs.size() > 0, "%d waiting, %d boarded" % [rw._station_npcs.size(), int(w.get_meta("hsr_boarded", 0))])
	# train surfing: hang on to a moving train, the grip goes, the player flies off and gets hurt
	if rw.riding():
		rw.interact()
		await _secs(1.0)
	w.god_mode = false
	Game.set_health(Game.max_health, 100.0)
	var tr0: Dictionary = rw.trains[0]
	for k in 600:
		if absf(float(tr0["v"])) > 60.0:
			break
		rw.clock += 1.0
		rw._physics_process(0.0)
	var car: Node3D = tr0["cars"][3]
	pl.global_position = car.global_transform * Vector3(-1.9, 1.1, 0.0)
	await get_tree().physics_frame
	var grabbed := rw.try_grab()
	_check("surf_grab", grabbed and rw.hanging(), "speed %.0f km/h" % (absf(float(tr0["v"])) * 3.6))
	var held := 0.0
	var on_car := true
	while held < 30.0 and rw.hanging():
		await get_tree().physics_frame
		held += 1.0 / 60.0
		if held > 0.3 and held < 1.2:
			var lp := car.to_local(pl.global_position)
			on_car = on_car and absf(lp.x) < 3.0 and absf(lp.z) < Railway.CAR_LEN * 0.5 + 2.0 and lp.y > -1.0 and lp.y < 5.0
	var hp_left := Game.health + Game.armor
	print("SURF held on %.1f s at %.0f km/h, then %s; health+armour left %.0f" % [held, absf(float(tr0["v"])) * 3.6, "slipped" if not rw.hanging() else "still on", hp_left])
	_check("surf_rides_with_train", on_car, "")
	_check("surf_slips_off_fast", not rw.hanging() and held < 15.0 and pl.train_car == null, "held %.1f s" % held)
	_check("surf_hurts", hp_left < Game.max_health + 100.0 - 20.0, "health+armour %.0f" % hp_left)
	w.god_mode = true
	await _secs(3.0)
	w.god_mode = false


## point the camera (and so the crosshair) at a world point
func _aim_at(target: Vector3) -> void:
	var pl := w.player
	for i in 3:
		var from := pl.camera.global_position
		var d := target - from
		pl.yaw = atan2(-d.x, -d.z)
		pl.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.2, 0.85)
		await get_tree().process_frame
		await get_tree().process_frame
	# then by where the camera really looks (it lags a little and sits over the shoulder: open-loop aim was
	# 0.7 m high at 200 m and the sniper shot just grazed the head on some machines)
	for i in 10:
		var from2 := pl.camera.global_position
		var want := (target - from2).normalized()
		var fwd := -pl.camera.global_basis.z
		var dp := asin(clampf(want.y, -1.0, 1.0)) - asin(clampf(fwd.y, -1.0, 1.0))
		var dy := wrapf(atan2(-want.x, -want.z) - atan2(-fwd.x, -fwd.z), -PI, PI)
		if absf(dp) < 0.0003 and absf(dy) < 0.0003:
			break
		pl.pitch = clampf(pl.pitch + dp, -1.2, 0.85)
		pl.yaw += dy
		await get_tree().process_frame
		await get_tree().process_frame

func _fire_once() -> void:
	Input.action_press("attack")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("attack")

## the new arsenal: RPG brings down a helicopter (lock-on), grenade launcher, thrown grenades, molotov,
## C4 detonated with one button, a proximity mine under a car, sniper rifle, minigun spin-up, smoke cover
func _weapons_test() -> void:
	var pl := w.player
	w.god_mode = true
	var base := w.gen.nearest_road_point(Vector3(-150, 5, 410))
	var p0: Vector3 = base[2]
	var dir := w.gen.edge_dir(int(base[0]), w.gen.edges[int(base[0])]["a"])
	w.teleport(p0 + Vector3(0, 0.3, 0), atan2(-dir.x, -dir.z))
	await _secs(1.0)
	w.cheats.give_all_weapons()
	_check("weapons_all_given", Game.weapons.has("rpg") and Game.weapons.has("c4") and int(Game.ammo.get("grenade", 0)) > 0, "%d weapons" % Game.weapons.size())
	# 1) RPG vs a helicopter hovering 45 m up, 120 m ahead
	var hp := p0 + dir * 120.0 + Vector3(0, 45.0, 0)
	var heli := w.spawner.spawn("police_heli", hp, 0.0, Vehicle.Mode.DRIVEN)
	heli.freeze = true
	await _secs(0.5)
	Game.current_weapon = "rpg"
	pl._update_weapon_mesh()
	await _aim_at(heli.global_position + Vector3(0, 1.0, 0))
	Input.action_press("aim")
	await _secs(1.0)
	var locked := pl.rpg_locked()
	await _aim_at(heli.global_position + Vector3(6.0, 8.0, 0))   # aim off the target: the lock must steer the rocket in
	await _fire_once()
	await _secs(4.0)
	Input.action_release("aim")
	print("WEAPONS rpg: locked %s, heli health %.0f" % [str(locked), heli.health if is_instance_valid(heli) else -1.0])
	_check("weapons_rpg_lock", locked, "")
	_check("weapons_rpg_heli_down", not is_instance_valid(heli) or heli.health <= 0.0, "heli health %.0f" % (heli.health if is_instance_valid(heli) else -1.0))
	if is_instance_valid(heli):
		heli.queue_free()
	# 2) grenade launcher at a parked car 25 m ahead
	var cp := p0 + dir * 25.0
	var car := w.spawner.spawn("mirado", cp + Vector3(0, 0.6, 0), 0.0, Vehicle.Mode.DRIVEN)
	await _secs(1.0)
	var h0 := car.health
	Game.current_weapon = "glauncher"
	pl._update_weapon_mesh()
	Input.action_press("aim")
	await _aim_at(car.global_position + Vector3(0, 0.5, 0))
	for k in 3:
		await _aim_at(car.global_position + Vector3(0, 0.5, 0))
		await _fire_once()
		await _secs(1.2)
	Input.action_release("aim")
	await _secs(1.5)
	print("WEAPONS launcher: car health %.0f -> %.0f" % [h0, car.health if is_instance_valid(car) else -1.0])
	_check("weapons_launcher_car", not is_instance_valid(car) or car.health < h0 - 300.0, "health %.0f" % (car.health if is_instance_valid(car) else -1.0))
	if is_instance_valid(car):
		car.queue_free()
	# 3) frag grenade into a group of people 14 m ahead
	var gp := p0 + dir * 14.0 + Vector3(-dir.z, 0, dir.x) * 4.0
	var victims := []
	for k in 4:
		victims.append(w.peds.spawn_npc(gp + Vector3(randf_range(-1.5, 1.5), 0.2, randf_range(-1.5, 1.5)), Humanoid.random_look(RandomNumberGenerator.new(), 0.5), "test"))
	await _secs(0.5)
	Game.current_weapon = "grenade"
	pl._update_weapon_mesh()
	await _aim_at(gp)
	await _fire_once()
	await _secs(4.5)
	var hurt := 0
	for v in victims:
		if not is_instance_valid(v) or not (v as Ped).is_alive() or (v as Ped).state == Ped.S.KNOCKED or (v as Ped).health < 100.0:
			hurt += 1
	print("WEAPONS grenade: %d/4 hurt" % hurt)
	_check("weapons_grenade", hurt >= 3, "%d of 4 people hit" % hurt)
	# 4) molotov: a fire burns for a while
	Game.current_weapon = "molotov"
	pl._update_weapon_mesh()
	await _aim_at(p0 + dir * 12.0)
	await _fire_once()
	await _secs(2.0)
	_check("weapons_molotov_fire", w.projectiles.fires.size() > 0, "%d fires" % w.projectiles.fires.size())
	# 5) C4 thrown onto a car, then one button
	# in the empty desert (on the street a passing car could catch the charge instead)
	var dq := Vector3(-3560.0, 0, -620.0)
	dq.y = w.gen.height_at(dq.x, dq.z) + 0.3
	w.teleport(dq, atan2(-dir.x, -dir.z))
	await _secs(1.0)
	var car2 := w.spawner.spawn("mirado", dq + dir * 7.0 + Vector3(0, 0.4, 0), 0.0, Vehicle.Mode.DRIVEN)
	await _secs(1.0)
	Game.current_weapon = "c4"
	pl._update_weapon_mesh()
	await _aim_at(car2.global_position + Vector3(0, 0.9, 0))
	await _secs(0.6)   # let the shoulder camera settle before the throw
	await _aim_at(car2.global_position + Vector3(0, 0.9, 0))
	await _fire_once()
	await _secs(1.2)
	var stuck := w.projectiles.c4_count()
	for pj in w.projectiles.list:
		if pj["kind"] == "c4":
			print("WEAPONS c4 at %s on %s (car at %s)" % [str((pj["pos"] as Vector3).round()), str(pj["stuck_to"]), str(car2.global_position.round())])
	var ev := InputEventAction.new()
	ev.action = "detonate"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _secs(1.0)
	print("WEAPONS c4: %d placed, car health %.0f, left %d" % [stuck, car2.health if is_instance_valid(car2) else -1.0, w.projectiles.c4_count()])
	_check("weapons_c4_detonate", stuck == 1 and w.projectiles.c4_count() == 0 and (not is_instance_valid(car2) or car2.health <= 0.0), "placed %d" % stuck)
	if is_instance_valid(car2):
		car2.queue_free()
	# 6) proximity mine: a car rolls over it
	# in the empty desert: on a city street the first passer-by sets the mine off (as it should)
	var dp := Vector3(-3520.0, 0, -760.0)
	dp.y = w.gen.height_at(dp.x, dp.z) + 0.3
	w.teleport(dp, atan2(-dir.x, -dir.z))
	await _secs(1.0)
	Game.current_weapon = "mine"
	pl._update_weapon_mesh()
	await _fire_once()
	await _secs(0.3)
	var mine_pos: Vector3 = w.projectiles.list[w.projectiles.list.size() - 1]["pos"]
	w.teleport(mine_pos - dir * 30.0 + Vector3(-dir.z, 0, dir.x) * 8.0 + Vector3(0, 0.3, 0), pl.yaw)
	await _secs(2.5)
	# a car rolls over the mine from behind (not through the molotov fire ahead)
	var car3 := w.spawner.spawn("mirado", mine_pos - dir * 14.0 + Vector3(0, 0.6, 0), atan2(-dir.x, -dir.z), Vehicle.Mode.DRIVEN)
	await _secs(0.5)
	for k in 200:
		var still := false
		for pj in w.projectiles.list:
			if pj["kind"] == "mine":
				still = true
		if not still or not is_instance_valid(car3):
			break
		car3.linear_velocity = Vector3(dir.x * 8.0, car3.linear_velocity.y, dir.z * 8.0)
		await get_tree().physics_frame
	await _secs(1.0)
	var mines_left := 0
	for pj in w.projectiles.list:
		if pj["kind"] == "mine":
			mines_left += 1
	print("WEAPONS mine: car health %.0f, mines left %d" % [car3.health if is_instance_valid(car3) else -1.0, mines_left])
	_check("weapons_mine", mines_left == 0 and (not is_instance_valid(car3) or car3.health < 1000.0), "car health %.0f" % (car3.health if is_instance_valid(car3) else -1.0))
	if is_instance_valid(car3):
		car3.queue_free()
	# 7) sniper rifle: one shot at 200 m
	w.teleport(p0 + Vector3(0, 0.3, 0), atan2(-dir.x, -dir.z))
	await _secs(0.8)
	var far := w.peds.spawn_npc(p0 + dir * 200.0 + Vector3(0, 0.2, 0), Humanoid.random_look(RandomNumberGenerator.new(), 0.5), "test")
	far.state = Ped.S.IDLE
	await _secs(0.5)
	Game.current_weapon = "sniper"
	pl._update_weapon_mesh()
	Input.action_press("aim")
	await _secs(0.6)
	await _aim_at(far.global_position + Vector3(0, 1.3, 0))
	# nothing in the line of fire (traffic drives along this street)
	for vn in get_tree().get_nodes_in_group("vehicles"):
		var vp := (vn as Node3D).global_position
		var on_line := Geometry3D.get_closest_point_to_segment(vp, pl.global_position, far.global_position)
		if vp.distance_to(on_line) < 6.0:
			(vn as Node3D).queue_free()
	await get_tree().physics_frame
	await _aim_at(far.global_position + Vector3(0, 1.3, 0))
	var sq := PhysicsRayQueryParameters3D.create(pl.camera.global_position, pl.camera.global_position - pl.camera.global_basis.z * 260.0, Layers.WORLD | Layers.VEHICLE | Layers.PED | Layers.PROP)
	sq.exclude = [pl.get_rid()]
	var sh := w.get_world_3d().direct_space_state.intersect_ray(sq)
	print("WEAPONS sniper ray hits %s at %s (ped at %s)" % [str(sh.get("collider")), str((sh.get("position", Vector3.ZERO) as Vector3).round()), str(far.global_position.round())])
	# the rifle has a little random spread (about 0.3 m at 200 m): a player may need a second shot as well
	var shots_fired := 0
	for k in 3:
		if not far.is_alive():
			break
		await _aim_at(far.global_position + Vector3(0, 1.2, 0))
		await _fire_once()
		shots_fired += 1
		await _secs(1.5)
	Input.action_release("aim")
	_check("weapons_sniper", not far.is_alive(), "ped at 200 m health %.0f after %d shot(s)" % [far.health, shots_fired])
	# 8) minigun: no shot before the barrels spin up, then a stream
	Game.current_weapon = "minigun"
	pl._update_weapon_mesh()
	var a0 := int(Game.ammo.get("minigun", 0))
	Input.action_press("attack")
	await _secs(0.3)
	var a1 := int(Game.ammo.get("minigun", 0))
	await _secs(1.0)
	Input.action_release("attack")
	var a2 := int(Game.ammo.get("minigun", 0))
	print("WEAPONS minigun: %d -> %d (0.3 s) -> %d (1.3 s)" % [a0, a1, a2])
	_check("weapons_minigun_spin", a1 == a0 and a0 - a2 >= 8, "%d rounds after spin-up" % (a0 - a2))
	# 9) smoke screen hides the player
	Game.current_weapon = "smoke"
	pl._update_weapon_mesh()
	await _aim_at(pl.global_position + Vector3(0, 0.5, 0) - pl.global_basis.z * 3.0)
	await _fire_once()
	await _secs(3.0)
	_check("weapons_smoke_cover", w.projectiles.in_smoke(pl.global_position), "")
	Game.set_wanted(0)
	w.god_mode = false
	Game.current_weapon = "fists"
	pl._update_weapon_mesh()


## put train 0 at about arc length s on its timetable (moving or standing) for a shot
func _train_to(s_want: float, moving: bool) -> void:
	var rw := w.railway
	var off: float = rw.trains[0]["offset"]
	var best := 0.0
	var bd := 1e9
	var t := 0.0
	while t < rw.cycle:
		var st := rw.state_at(t + off)
		if absf(float(st[0]) - s_want) < bd and (absf(float(st[1])) > 30.0) == moving:
			bd = absf(float(st[0]) - s_want)
			best = t
		t += 0.25
	rw.clock = best
	rw._physics_process(0.0)

func _train_shots() -> void:
	var pl := w.player
	var rw := w.railway
	Game.time_hours = 12.0
	# the nose of a train standing at the airport station, seen from the platform
	_train_to(rw._st_s[1], false)
	var tr: Dictionary = rw.trains[0]
	var cars: Array = tr["cars"]
	var nose: Node3D = cars[0]
	var np: Vector3 = nose.global_transform * Vector3(0, 0, -Railway.CAR_LEN * 0.5)
	var c: Vector2 = rw._st_c[1]
	var side := -1.0 if float(Railway.TRACKS[0]) * signf(rw.dir_at(rw._st_s[1]).x) < 0.0 else 1.0
	var standp := Vector3(np.x - 14.0, Railway.PLAT_TOP + 0.3, c.y + side * 6.5)
	w.teleport(standp, 0.0)
	_train_to(rw._st_s[1], false)
	var d := np - standp
	pl.yaw = atan2(-d.x, -d.z) + 0.35
	pl.pitch = -0.05
	await _secs(3.0)
	await _shot("hsr_nose")
	# a train flying over the sea viaduct, seen from the beach
	var sea_s := rw.project(Vector2(2650, 1600))
	var bp := Vector3(2330.0, 0, 1600.0)
	bp.y = w.gen.height_at(bp.x, bp.z) + 0.3
	w.teleport(bp, -PI * 0.5)
	_train_to(sea_s, true)
	pl.yaw = -PI * 0.5
	pl.pitch = 0.12
	await _secs(2.0)
	_train_to(sea_s, true)
	await _secs(0.4)
	await _shot("hsr_sea")
	# the desert station from the ground
	var dc: Vector2 = rw._st_c[0]
	var gp := Vector3(dc.x + 60.0, 0, dc.y + 60.0)
	gp.y = w.gen.height_at(gp.x, gp.z) + 0.3
	w.teleport(gp, 0.0)
	_train_to(rw._st_s[0], false)
	pl.yaw = atan2(-(dc.x - gp.x), -(dc.y - gp.z))
	pl.pitch = 0.22
	await _secs(3.0)
	await _shot("hsr_desert_station")
	# the island and its lighthouse at dusk
	Game.time_hours = 20.0
	var ip := Vector3(5980.0, 0, 300.0)
	ip.y = w.gen.height_at(ip.x, ip.z) + 0.3
	w.teleport(ip, 0.0)
	pl.yaw = 0.3
	pl.pitch = 0.15
	await _secs(3.0)
	await _shot("island_lighthouse")
	Game.time_hours = 12.0
	var tp := Vector3(3700.0, 0, 30.0)
	tp.y = w.gen.height_at(tp.x, tp.z) + 0.3
	w.teleport(tp, PI * 0.5)
	pl.yaw = PI * 0.5
	pl.pitch = 0.0
	await _secs(3.0)
	await _shot("island_town")

## roads and houses on hillsides: the ground across a sloped street is as high as its centre line
## (the asphalt no longer floats over / sinks into the slope), houses stand on level pads, and a car
## driven up a hill street stays on the road surface
func _slopes_test() -> void:
	var g := w.gen
	var worst_road := 0.0
	var n_edges := 0
	var hill_edge := -1
	for e in g.edges.size():
		var ed: Dictionary = g.edges[e]
		if ed.get("dead", false) or ed["bridge"] or ed["tunnel"]:
			continue
		var a: Vector3 = g.nodes[ed["a"]]
		var b: Vector3 = g.nodes[ed["b"]]
		if (absf(a.y - b.y) < 1.0 and absf(a.y - WorldGen.CITY_Y) < 0.1) or float(ed["len"]) < 90.0:
			continue
		n_edges += 1
		var d2 := Vector2(b.x - a.x, b.z - a.z).normalized()
		var nr := Vector2(-d2.y, d2.x)
		var hw := float(ed["width"]) * 0.5
		for t: float in [0.3, 0.5, 0.7]:
			var c := a.lerp(b, t)
			var hc := g.height_at(c.x, c.z)
			for sd: float in [-1.0, 1.0]:
				var dd := absf(g.height_at(c.x + nr.x * hw * sd, c.z + nr.y * hw * sd) - hc)
				if dd > worst_road:
					worst_road = dd
					print("SLOPES worse road %.2f at %s edge %d len %.0f type %d" % [dd, str(c.round()), e, float(ed["len"]), int(ed["type"])])
		if hill_edge < 0 and absf(a.y - b.y) > 4.0 and float(ed["len"]) > 100.0:
			hill_edge = e
	print("SLOPES %d sloped streets, worst height difference across a road %.2f m" % [n_edges, worst_road])
	_check("slopes_roads_level_across", n_edges > 20 and worst_road < 0.35, "%d streets, worst %.2f m" % [n_edges, worst_road])
	var worst_house := 0.0
	var n_houses := 0
	for bd in g.buildings:
		var cell: Dictionary = g.cells.get(bd["cell"], {})
		if cell.is_empty() or not cell["sloped"]:
			continue
		n_houses += 1
		var r: Rect2 = bd["rect"]
		var y0: float = float(bd["y0"]) - 0.15
		var pl0: float = float(bd.get("plinth", y0 - 0.4))
		for c2: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end, r.get_center()]:
			# buried = ground above the floor; floating = ground below the foundation
			var gh := g.height_at(c2.x, c2.y)
			var dh := maxf(gh - y0, pl0 - gh)
			if dh > worst_house:
				worst_house = dh
				print("SLOPES worse house %.2f at %s rect %s" % [dh, str(c2.round()), str(r)])
	print("SLOPES %d houses on slopes, worst burial/float %.2f m" % [n_houses, worst_house])
	_check("slopes_houses_on_pads", n_houses > 20 and worst_house < 0.1, "%d houses, worst %.2f m" % [n_houses, worst_house])
	# drive up a hill street: the car rides on the asphalt (no sinking through it)
	if hill_edge >= 0:
		var ed2: Dictionary = g.edges[hill_edge]
		var lo: Vector3 = g.nodes[ed2["a"]]
		var hi: Vector3 = g.nodes[ed2["b"]]
		if lo.y > hi.y:
			var tmp := lo
			lo = hi
			hi = tmp
		var dir := Vector3(hi.x - lo.x, 0, hi.z - lo.z).normalized()
		var start := lo + dir * 18.0 + Vector3(-dir.z, 0, dir.x) * 2.0
		start.y = g.height_at(start.x, start.z) + 0.8
		w.teleport(start - dir * 4.0, atan2(-dir.x, -dir.z))
		await _secs(1.0)
		var v := w.spawner.spawn("mirado", start, atan2(-dir.x, -dir.z), Vehicle.Mode.DRIVEN)
		v.refuel_full()
		await _secs(0.3)
		w.player.enter_vehicle(v)
		await _secs(0.3)
		Input.action_press("move_forward")
		var lowest := 99.0
		var t := 0.0
		while t < 5.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if v.linear_velocity.length() > 12.0:
				Input.action_release("move_forward")
			elif t < 4.0:
				Input.action_press("move_forward")
			var p := v.global_position
			lowest = minf(lowest, p.y - g.height_at(p.x, p.z))
		Input.action_release("move_forward")
		print("SLOPES drove up %.1f m of hill street, lowest clearance %.2f m" % [hi.y - lo.y, lowest])
		_check("slopes_car_on_road", lowest > -0.3, "lowest %.2f m" % lowest)
		await _shot("slopes_hill_street")
		w.player.exit_vehicle(true)
		await _secs(0.3)
		v.queue_free()


## close-ups of the bullet train's nose: from the platform, from the side, from the front
func _nose_shot() -> void:
	var pl := w.player
	var rw := w.railway
	Game.time_hours = 12.5
	var c: Vector2 = rw._st_c[1]
	w.teleport(Vector3(c.x, Railway.PLAT_TOP + 0.3, c.y + 6.0), 0.0)
	await _secs(1.0)
	for view in 3:
		_train_to(rw._st_s[1], false)
		var tr: Dictionary = rw.trains[0]
		var st := rw.state_at(rw.clock + float(tr["offset"]))
		var cars: Array = tr["cars"]
		var nose: Node3D = cars[0]
		var tip: Vector3 = nose.global_transform * Vector3(0, 2.0, -Railway.CAR_LEN * 0.5)
		var side := signf(nose.global_position.z - c.y)
		var cam_at: Vector3 = [tip + Vector3(16.0, 0.0, side * 5.5), tip + Vector3(-4.0, 0.0, side * 6.0), tip + Vector3(-14.0, 1.0, side * 2.0)][view]
		print("NOSE view %d: train at s %.0f (station %d), tip %s, camera %s" % [view, float(st[0]), int(st[2]), str(tip.round()), str(cam_at.round())])
		pl.global_position = Vector3(cam_at.x, Railway.PLAT_TOP + 0.2 if view < 2 else Railway.DECK_Y + 0.3, cam_at.z)
		await _secs(0.5)
		var d := tip - pl.camera.global_position
		pl.yaw = atan2(-d.x, -d.z)
		pl.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.5, 0.5)
		await _secs(1.5)
		await _shot("nose_%d" % view)


## the bullet train's cab car on its own, high in the sky, from three sides
func _train_model_shot() -> void:
	var rw := w.railway
	Game.time_hours = 12.5
	var root := Node3D.new()
	w.add_child(root)
	root.global_position = Vector3(0, 900, 0)
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = rw._car_mesh(i == 0)
		mi.material_override = rw._mat
		mi.position = Vector3(0, 0, i * (Railway.CAR_LEN + Railway.CAR_GAP))
		root.add_child(mi)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = 50.0
	var views := [Vector3(14.0, 4.0, -18.0), Vector3(-9.0, 2.5, -2.0), Vector3(0.5, 3.2, -24.0)]
	for k in views.size():
		cam.position = views[k]
		cam.look_at(root.global_position + Vector3(0, 2.0, -6.0), Vector3.UP)
		await _secs(1.0)
		await _shot("trainmodel_%d" % k)
	root.queue_free()


## the metro: entrances on the streets, the hall with passengers and trains, a ride to another line's
## station on the island, out of that pavilion; passers-by going in and out
func _metro_test() -> void:
	var g := w.gen
	var pl := w.player
	print("METRO %d stations: %s" % [g.metro.size(), str(g.metro.map(func(e: Dictionary) -> String: return String(e["name"])))])
	_check("metro_stations", g.metro.size() >= 13, "%d entrances" % g.metro.size())
	var here := -1
	var dest := -1
	for k in g.metro.size():
		if g.metro[k]["name"] == "Даунтаун":
			here = k
		if g.metro[k]["name"] == "Лагуна-Бэй":
			dest = k
	var poi: Dictionary = g.poi_by_id["metro_%d" % here]
	# outside: people walk in and come out
	w.teleport((poi["pos"] as Vector3) + Vector3(0, 0.3, 0) + Vector3((poi["face"] as Vector2).x, 0, (poi["face"] as Vector2).y) * 6.0, 0.0)
	var vanish0 := 0
	var came := 0
	var through := 0
	var near_walkers := 0
	for i in 40:
		await _secs(0.5)
		for e in g.metro:
			var c: Vector3 = e["center"]
			var dd: Vector2 = e["dir"]
			var nn := Vector2(-dd.y, dd.x)
			for pd in w.peds.peds:
				if pd.state != Ped.S.WALK or pd.global_position.distance_to(c) > 9.0:
					continue
				near_walkers += 1
				var rel := Vector2(pd.global_position.x - c.x, pd.global_position.z - c.z)
				if absf(rel.dot(dd)) < 3.4 and absf(rel.dot(nn)) < 1.6:
					through += 1
		for pd in w.peds.peds:
			if pd.state == Ped.S.VANISH and pd.target.distance_to(poi["pos"]) < 2.0:
				vanish0 += 1
			elif pd.state == Ped.S.GOTO and pd.global_position.distance_to(poi["pos"]) < 6.0:
				came += 1
	var n_in := int(w.get_meta("metro_in", 0))
	var n_out := int(w.get_meta("metro_out", 0))
	print("METRO street: %d people went down, %d came up (%d / %d samples), peds %d of %d" % [n_in, n_out, vanish0, came, w.peds.peds.size(), w.peds.max_peds()])
	_check("metro_people_use_it", n_in + n_out > 0 and vanish0 + came > 0, "in %d, out %d" % [n_in, n_out])
	_check("metro_walkers_go_round", through == 0, "%d of %d walker samples by a pavilion were inside it" % [through, near_walkers])
	var fc: Vector2 = poi["face"]
	w.teleport((poi["pos"] as Vector3) + Vector3(fc.x, 0.3, fc.y) * 9.0 + Vector3(fc.y, 0, -fc.x) * 3.0, atan2(fc.x, fc.y))
	pl.pitch = -0.12
	await _secs(1.5)
	await _shot("metro_entrance")
	var gmat := Mats.get_mat("ground") as ShaderMaterial
	var holes := int(gmat.get_shader_parameter("hole_count"))
	_check("metro_stairwell_open", holes > 0, "%d openings cut near the camera" % holes)
	var parks := 0
	for e2 in g.metro:
		var c2: Vector3 = e2["center"]
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var cell: Dictionary = g.cells.get(Vector2i(floori(c2.x / WorldGen.GRID) + dx, floori(c2.z / WorldGen.GRID) + dz), {})
				if String(cell.get("kind", "")) == "park" and (cell["slab"] as Rect2).grow(14.0).has_point(Vector2(c2.x, c2.z)):
					parks += 1
	print("METRO entrances by a park: %d of %d" % [parks, g.metro.size()])
	# walk down the stairs: that is the way in
	w.teleport((poi["pos"] as Vector3) + Vector3(fc.x, 0.3, fc.y) * 3.0, atan2(fc.x, fc.y))
	pl.yaw = atan2(fc.x, fc.y)
	await _secs(0.8)
	Input.action_press("move_forward")
	for i in 40:
		await _secs(0.1)
		if w.interactions.inside != null:
			break
	Input.action_release("move_forward")
	await _secs(1.2)
	if w.interactions.inside == null:
		for pd in w.peds.peds:
			if pd.global_position.distance_to(pl.global_position) < 2.5:
				print("METRO in the way: %.2f m, state %d, tag '%s', layer %d" % [pd.global_position.distance_to(pl.global_position), pd.state, pd.mission_tag, pd.collision_layer])
	_check("metro_walk_down_stairs", w.interactions.inside != null and String(w.interactions.inside.get("type", "")) == "metro",
		"at %s, door %s, input %s, busy %s, near %d" % [pl.global_position, poi["pos"], pl.input_enabled, w.interactions.busy(), w.metro._near_k if "metro" in w and w.metro else -9])
	if w.interactions.inside == null:
		await w.interactions.enter_interior(poi)
		await _secs(1.0)
	var it: Dictionary = w.interactions.inside
	_check("metro_hall", it != null and String(it.get("type", "")) == "metro" and w.interactions._interior_npcs.size() >= 8, "%d people inside" % w.interactions._interior_npcs.size())
	var ho: Vector3 = (it["spawn"] as Vector3) - Vector3(-26.5, 0.1, -6.0)
	pl.global_position = ho + Vector3(-6.0, 0.1, -6.5)
	pl.velocity = Vector3.ZERO
	pl.yaw = -PI * 0.82
	pl.rotation.y = pl.yaw
	pl.pitch = -0.08
	await _secs(1.0)
	await _shot("metro_hall")
	var b0 := int(w.get_meta("metro_boarded", 0))
	var ht: Node3D = it["hall_train"]
	ht.t = 0.0
	await _secs(9.0)
	await _shot("metro_train_in")
	_check("metro_train_passengers", int(w.get_meta("metro_boarded", 0)) > b0 and ht.visible, "boarded %d" % (int(w.get_meta("metro_boarded", 0)) - b0))
	# ride to the island on the red line
	var money := Game.money
	w.metro.start_ride(here, dest)
	await _secs(2.0)
	_check("metro_riding", w.metro.riding_metro() and pl.global_position.distance_to(it["car"]) < 3.0, "")
	await _shot("metro_ride")
	w.metro.skip()
	await _secs(3.0)
	var e: Dictionary = g.metro[dest]
	var dd := pl.global_position.distance_to(e["pos"])
	print("METRO arrived %.1f m from «%s», inside %s" % [dd, e["name"], str(w.interactions.inside != null)])
	_check("metro_arrive", not w.metro.riding_metro() and w.interactions.inside == null and dd < 6.0, "%.1f m from the pavilion" % dd)


## violence levels: minimal = no blood at all and bodies vanish soon; maximal = sprays, splats on the
## ground and walls, pools under the dead, red screen edges when the player is hurt
func _blood_test() -> void:
	var pl := w.player
	var base := w.gen.nearest_road_point(Vector3(-150, 5, 410))
	var p0: Vector3 = base[2]
	w.teleport(p0 + Vector3(0, 0.3, 0), atan2(-5.5, -3.0))
	pl.pitch = -0.25
	await _secs(1.0)
	for lv in [0, 4]:
		Settings.set_value("violence", lv, false)
		var d0 := 0
		for dd in Blood._decals:
			if is_instance_valid(dd) and dd.visible:
				d0 += 1
		var victims := []
		for k in 3:
			var vp := p0 + Vector3(4.0 + k * 1.5, 0.2, 3.0)
			var v := w.peds.spawn_npc(vp, Humanoid.random_look(RandomNumberGenerator.new(), 0.5), "test")
			v.state = Ped.S.IDLE
			victims.append(v)
		await _secs(0.3)
		for v in victims:
			for shot in 4:
				(v as Ped).take_hit(30.0, pl.global_position + Vector3(0, 1.4, 0), false)
		await _secs(0.1)
		var corpse: float = (victims[0] as Ped).timer   # how long the body will stay
		await _secs(7.4)   # pools spread for 6 s after a body falls
		var d1 := 0
		var big := 0
		for dd in Blood._decals:
			if is_instance_valid(dd) and dd.visible:
				d1 += 1
				if dd.scale.x > 1.5:
					big += 1
		Blood.screen = 0.0
		var god := w.god_mode
		w.god_mode = false
		Game.set_health(Game.max_health, 100.0)
		pl.take_damage(30.0, null)
		var scr := Blood.screen
		print("BLOOD level %d: %d new splats, %d pools grown, screen %.2f, corpse stays %.0f s" % [lv, d1 - d0, big, scr, corpse])
		if lv == 0:
			_check("blood_minimal_none", d1 - d0 == 0 and scr == 0.0 and corpse <= 10.0, "%d splats, screen %.2f, corpse %.0f s" % [d1 - d0, scr, corpse])
		else:
			_check("blood_maximal_lots", d1 - d0 >= 12 and big >= 2 and scr > 0.3 and corpse >= 60.0, "%d splats, %d pools, screen %.2f, corpse %.0f s" % [d1 - d0, big, scr, corpse])
			await _shot("blood_max")
		w.god_mode = god
		for v in victims:
			w.peds.recycle(v)
		await _secs(0.5)
	Settings.set_value("violence", 2, false)


## chapter 2 mechanics, played for real: gang gunmen close in, shoot and fall to the player's rifle; the
## gang helicopter circles, shoots and comes down to an RPG rocket; the bank vault door holds until the
## charge goes off with G, then the cash inside can be reached; the sniper perch sees the desert deal
func _ch2_test() -> void:
	var pl := w.player
	var mm := w.missions
	var m := Mission.new()
	m.id = "test_ch2"
	m.world = w
	m.mm = mm
	var space := pl.get_world_3d().direct_space_state
	# 1) the sniper perch over the desert deal
	var rd := m.road_near(Vector3(-3300, 0, -1500))
	var deal: Vector3 = rd[0]
	deal.y = w.gen.height_at(deal.x, deal.z)
	var perch := mm._overlook(deal, 135.0)
	var to_deal := deal - perch
	w.teleport(perch + Vector3(0, 0.3, 0), atan2(-to_deal.x, -to_deal.z))
	await _secs(2.5)
	var q := PhysicsRayQueryParameters3D.create(perch + Vector3(0, 1.6, 0), deal + Vector3(0, 1.2, 0), Layers.WORLD | Layers.PROP)
	var hit := space.intersect_ray(q)
	print("CH2 perch %s, deal %s, %.0f m apart, %.1f m higher, view %s" % [perch, deal, perch.distance_to(deal), perch.y - deal.y, "clear" if hit.is_empty() else "blocked at %s" % hit["position"]])
	_check("ch2_perch_sees_deal", hit.is_empty() and WorldGen.district_at(perch.x, perch.z) == WorldGen.D.DESERT and perch.distance_to(deal) > 90.0,
		"%.0f m, %s" % [perch.distance_to(deal), "clear view" if hit.is_empty() else "blocked"])
	# 2) a gunfight on the road at the deal (in the missions the police stay out of gang fights)
	mm.suppress_police = true
	w.police.reset_all()
	w.teleport(deal + Vector3(0, 0.5, 0), 0.0)
	await _secs(1.5)
	w.god_mode = false
	Game.set_health(Game.max_health, 0.0)
	var p0 := pl.global_position
	var g := mm._gunmen(m)
	for k in 3:
		var a := -PI * 0.5 + (k - 1) * 0.3
		g.add(p0 + Vector3(cos(a), 0, sin(a)) * 34.0, ["smg", "rifle", "pistol"][k])
	var c0 := g.nearest(p0).global_position
	await _aim_at(c0 + Vector3(0, 1.2, 0))
	await _secs(0.5)
	var d0 := g.nearest(p0).global_position.distance_to(p0)
	var h0 := Game.health
	g.alert()
	await _secs(7.0)
	var d1 := g.nearest(p0).global_position.distance_to(p0) if g.nearest(p0) else 0.0
	var h1 := Game.health
	print("CH2 gunmen: closest %.0f -> %.0f m, player health %.0f -> %.0f" % [d0, d1, h0, h1])
	_check("ch2_gunmen_fight", h1 < h0 and d1 < d0 - 2.0, "health %.0f -> %.0f, closest %.0f -> %.0f m" % [h0, h1, d0, d1])
	await _shot("ch2_gunmen")
	w.god_mode = true
	Game.give_weapon("rifle", 300)
	Game.current_weapon = "rifle"
	pl._update_weapon_mesh()
	Input.action_press("aim")
	var shots := 0
	for tries in 80:
		var t := g.nearest(pl.global_position)
		if t == null:
			break
		await _aim_at(t.global_position + Vector3(0, 1.3, 0))
		await _fire_once()
		shots += 1
		await _secs(0.15)
		if shots == 40:
			print("CH2 still standing after 40 shots: %s" % str(g.list.filter(func(x: Ped) -> bool: return is_instance_valid(x) and x.is_alive()).map(func(x: Ped) -> String: return "%.0f m, hp %.0f, state %d" % [x.global_position.distance_to(pl.global_position), x.health, x.state])))
	Input.action_release("aim")
	_check("ch2_gunmen_killable", g.alive() == 0, "%d left after %d shots" % [g.alive(), shots])
	# 3) the gang helicopter
	w.god_mode = false
	Game.set_health(Game.max_health, 0.0)
	var hv := m.spawn_vehicle("kolibri", pl.global_position + Vector3(160, 60, -110), 0.0, Color(0.08, 0.08, 0.09))
	var hh := HostileHeli.new(w, hv)
	w.add_child(hh)
	m.spawned.append(hh)
	var hs := hv.global_position
	var hp0 := Game.health
	var low := 1e9
	for sec in 24:
		await _secs(0.5)
		low = minf(low, hv.global_position.y - w.gen.height_at(hv.global_position.x, hv.global_position.z))
	var hd := hv.global_position.distance_to(pl.global_position)
	print("CH2 heli: %.0f m from the player, %.0f m above, moved %.0f m, lowest %.0f m over the ground, player health %.0f -> %.0f" % [hd, hv.global_position.y - pl.global_position.y, hv.global_position.distance_to(hs), low, hp0, Game.health])
	_check("ch2_heli_circles", hd < 120.0 and hv.global_position.distance_to(hs) > 40.0 and hv.global_position.y > pl.global_position.y + 12.0 and low > 3.0 and not pl.dead,
		"%.0f m away, %.0f m up, lowest %.0f m over the ground, player health %.0f -> %.0f" % [hd, hv.global_position.y - pl.global_position.y, low, hp0, Game.health])
	await _shot("ch2_heli")
	w.god_mode = true
	Game.give_weapon("rpg", 4)
	Game.current_weapon = "rpg"
	pl._update_weapon_mesh()
	var tries2 := 0
	var locked := false
	var y_hit := INF
	while hh.alive() and tries2 < 3:
		tries2 += 1
		Input.action_press("aim")
		for i in 8:
			await _aim_at(hv.global_position)
		locked = locked or pl.rpg_locked()
		await _fire_once()
		for f in 210:
			await get_tree().physics_frame
			if not hh.alive() and y_hit == INF:
				y_hit = hv.global_position.y     # where the rocket got it
		Input.action_release("aim")
	await _secs(4.0)
	var over := hv.global_position.y - w.gen.height_at(hv.global_position.x, hv.global_position.z)
	var fell := y_hit - hv.global_position.y if y_hit != INF else 0.0
	print("CH2 heli: down %s after %d rockets (locked %s), fell %.1f m, now %.1f m over the ground" % [not hh.alive(), tries2, locked, fell, over])
	# it may come down on a roof: what counts is that it lies on something
	var hr := PhysicsRayQueryParameters3D.create(hv.global_position + Vector3.UP, hv.global_position + Vector3.DOWN * 5.0, Layers.WORLD | Layers.VEHICLE | Layers.PROP, [hv.get_rid()])
	var lies := hv.linear_velocity.length() < 1.5 and not w.get_world_3d().direct_space_state.intersect_ray(hr).is_empty()
	_check("ch2_heli_shot_down", not hh.alive() and (over < 6.0 or fell > 12.0 or (fell > 2.0 and lies)), "%d rockets, lock %s, fell %.1f m, wreck %.1f m over the ground, lies on something %s, speed %.1f" % [tries2, locked, fell, over, lies, hv.linear_velocity.length()])
	# 4) the bank vault
	var bank: Dictionary = w.gen.poi_by_id["bank"]
	w.teleport((bank["pos"] as Vector3) + Vector3(0, 0.5, 0), 0.0)
	await _secs(1.0)
	await w.interactions.enter_interior(bank)
	await _secs(0.5)
	var it: Dictionary = w.interactions.inside
	var v := mm._build_vault(m, it)
	await _secs(0.3)
	var dp: Vector3 = v["door_pos"]
	var cash1: Vector3 = v["cash_pos"][1]
	q = PhysicsRayQueryParameters3D.create(dp + Vector3(0, 1.0, 0), Vector3(cash1.x, dp.y + 1.0, cash1.z - 0.6), Layers.WORLD)
	var blocked := not space.intersect_ray(q).is_empty()
	pl.global_position = dp + Vector3(0, 0.1, 0)
	pl.velocity = Vector3.ZERO
	pl.yaw = 0.0
	await _hold("move_forward", 2.0)
	var held_z := pl.global_position.z
	_check("ch2_vault_door_holds", blocked and held_z > dp.z - 1.6, "ray %s, walked to z %.1f (door at %.1f)" % ["blocked" if blocked else "open", held_z - dp.z, -1.3])
	mm.active = m
	m.flags["vault"] = true
	(v["charge"] as Node3D).visible = true
	pl.global_position = dp + Vector3(0, 0.1, 5.0)
	await _secs(0.3)
	await _push_key(KEY_G)
	await _secs(0.2)
	var det := m.flags.has("detonate")
	mm._blow_vault(v)
	await _secs(0.6)
	var blocked2 := not space.intersect_ray(q).is_empty()
	pl.global_position = dp + Vector3(0, 0.1, 0)
	pl.velocity = Vector3.ZERO
	pl.yaw = 0.0
	await _hold("move_forward", 2.2)
	var in_z := pl.global_position.z
	print("CH2 vault: G detonates %s, door ray after %s, walked to %.1f m past the door" % [det, "blocked" if blocked2 else "open", dp.z - 1.3 - in_z])
	_check("ch2_vault_opens_with_g", det and not blocked2 and in_z < dp.z - 2.5, "G %s, walked %.1f m in" % [det, dp.z - in_z])
	pl.yaw = PI
	pl.pitch = -0.15
	pl.global_position = dp + Vector3(0.0, 0.1, 1.5)
	await _secs(0.5)
	pl.yaw = 0.0
	await _secs(0.5)
	await _shot("ch2_vault")
	mm.active = null
	mm.suppress_police = false
	m.cleanup()
	await w.interactions.leave_interior()
	await _secs(0.5)


## a look at any spot: PROBE_FROM="x,y,z" PROBE_AT="x,y,z" (y of the target: terrain height when empty)
func _probe_shot() -> void:
	var a := OS.get_environment("PROBE_FROM").split(",")
	var b := OS.get_environment("PROBE_AT").split(",")
	var at := Vector3(float(b[0]), 0.0, float(b[2]))
	at.y = w.gen.height_at(at.x, at.z) if b[1] == "" else float(b[1])
	var from := Vector3(float(a[0]), float(a[1]), float(a[2]))
	w.teleport(at + Vector3(0, 1, 0), 0.0)
	await _secs(4.0)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.global_position = from
	cam.look_at(at, Vector3.UP if absf((at - from).normalized().y) < 0.98 else Vector3.FORWARD)
	cam.make_current()
	await _secs(1.5)
	await _shot("probe_" + OS.get_environment("PROBE_NAME"))
	cam.queue_free()


## the same night street at each "night brightness" level
func _night_shots() -> void:
	Game.time_hours = 23.0
	for lv in 3:
		Settings.set_value("night_brightness", lv, false)
		await _view(Vector3(-150, 5, 120), 0.0, -0.1)
		await _secs(1.5)
		await _shot("night_%d" % lv)
	Settings.set_value("night_brightness", 1, false)
	_check("night_shots_done", true)


## walking on the high-speed rail platforms: the player must face where they go (unarmed), on both
## platforms of every station, after a ride and after being thrown off a train; screenshots of the
## platforms with AUTOTEST_SHOTS
func _station_walk() -> void:
	var pl := w.player
	var rw := w.railway
	Game.current_weapon = "fists"
	pl._update_weapon_mesh()
	for k in rw._st_c.size():
		var c: Vector2 = rw._st_c[k]
		for sd: float in [-1.0, 1.0]:
			var z := c.y + sd * (Railway.PLAT_IN + Railway.PLAT_OUT) * 0.5
			for d: float in [1.0, -1.0]:
				w.teleport(Vector3(c.x - d * 30.0, Railway.PLAT_TOP + 0.4, z), -d * PI * 0.5)
				pl.yaw = -d * PI * 0.5
				await _secs(0.8)
				var p0 := pl.global_position
				Input.action_press("move_forward")
				await _secs(1.0)
				var mv := pl.global_position - p0
				Input.action_release("move_forward")
				mv.y = 0.0
				var dot := _face_dir(pl.body).dot(mv.normalized()) if mv.length() > 0.3 else -9.0
				_check("platform_%d_%s_%s_faces_move" % [k, "N" if sd < 0 else "S", "E" if d > 0 else "W"], dot > 0.8 and absf(pl.global_position.y - Railway.PLAT_TOP) < 0.6,
					"dot %.2f, moved %.1f m, y %.1f (platform %.1f)" % [dot, mv.length(), pl.global_position.y, Railway.PLAT_TOP])
				await _secs(0.3)
			if AUTOTEST_SHOTS_ON():
				w.teleport(Vector3(c.x + 40.0, Railway.PLAT_TOP + 0.4, z), PI * 0.5)
				pl.yaw = PI * 0.5
				pl.pitch = -0.15
				await _secs(1.5)
				await _shot("station_%d_%s" % [k, "N" if sd < 0 else "S"])
	_check("station_walk_done", true)


## a train standing at a station: F grabs it with the real key (and does not let go in the same frame),
## the grip lasts, F again steps down without being thrown or hurt; nobody walks through between cars
func _surf_stop() -> void:
	var pl := w.player
	var rw := w.railway
	w.god_mode = false
	Game.set_health(Game.max_health, 0.0)
	var k := 0
	var c: Vector2 = rw._st_c[k]
	# the first train standing at station k
	var off: float = rw.trains[0]["offset"]
	var t := 0.0
	var found := -1.0
	while t < rw.cycle:
		var st := rw.state_at(t + off)
		if int(st[2]) == k:
			found = t
			break
		t += 0.25
	rw.clock = found + 2.0
	rw._physics_process(0.0)
	var tr0: Dictionary = rw.trains[0]
	var cars: Array = tr0["cars"]
	await get_tree().physics_frame
	await get_tree().physics_frame
	# stand on the platform beside the third car and press F
	var car: Node3D = cars[2]
	var side := 1.0 if car.to_local(Vector3(c.x, Railway.PLAT_TOP, c.y + Railway.PLAT_IN + 1.0)).x > 0.0 else -1.0
	var stand := car.global_transform * Vector3(side * 2.6, 0.0, 0.0)
	w.teleport(Vector3(stand.x, Railway.PLAT_TOP + 0.3, stand.z), 0.0)
	await _secs(0.6)
	await _push_key(KEY_F)
	await _secs(3.0)
	var still := rw.hanging()
	var sp := rw.train_speed(tr0)
	_check("surf_standing_train_holds", still, "hanging %s after 3 s at %.0f km/h" % [still, sp * 3.6])
	var hp0 := Game.health
	Input.action_press("enter_vehicle")     # (a pushed key event reaches nodes, not the Input state the hold loop reads)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("enter_vehicle")
	await _secs(1.5)
	_check("surf_step_down_unhurt", not rw.hanging() and pl.train_car == null and Game.health >= hp0 and pl._fling_t <= 0.0,
		"hanging %s, health %.0f -> %.0f" % [rw.hanging(), hp0, Game.health])
	# walk into the gap between cars 2 and 3 from the platform: the gangway must stop the player
	var gap_l := Vector3(0, 0, Railway.CAR_LEN * 0.5 + Railway.CAR_GAP * 0.5)
	var gp := car.global_transform * gap_l
	var out := car.global_basis.x * side
	w.teleport(Vector3(gp.x, Railway.PLAT_TOP + 0.3, gp.z) + out * 2.6, 0.0)
	var to := -out
	pl.yaw = atan2(-to.x, -to.z)
	await _secs(0.5)
	Input.action_press("move_forward")
	await _secs(2.0)
	Input.action_release("move_forward")
	var lp := car.to_local(pl.global_position)
	_check("no_walking_between_cars", absf(lp.x) > 1.6, "got to %.2f m from the track centre (cars are 1.7 m half-wide)" % absf(lp.x))
	w.god_mode = true


## the stairwell entrances seen from the street (and looking down the steps)
func _metro_shots() -> void:
	var g := w.gen
	for name in ["Даунтаун", "Пуэбло-Секо", "Лагуна-Бэй"]:
		var k := -1
		for i in g.metro.size():
			if String(g.metro[i]["name"]) == name:
				k = i
		if k < 0:
			continue
		var e: Dictionary = g.metro[k]
		var c: Vector3 = e["center"]
		var d: Vector2 = e["dir"]
		var side := Vector2(-d.y, d.x) * float(e["side"])
		# from the street, a little to the side of the open end
		var from := c + Vector3(d.x, 0, d.y) * 9.0 - Vector3(side.x, 0, side.y) * 3.0 + Vector3(0, 1.7, 0)
		await _free_cam_shot("metro_stairs_%d" % k, from, c + Vector3(0, -0.5, 0))
		# looking down the steps from the top
		var top := c + Vector3(d.x, 0, d.y) * 4.2 + Vector3(0, 2.2, 0)
		await _free_cam_shot("metro_down_%d" % k, top, c - Vector3(d.x, 0, d.y) * 2.0 + Vector3(0, -3.0, 0))
	_check("metro_shots_done", true)

func _free_cam_shot(name: String, from: Vector3, at: Vector3) -> void:
	w.teleport(from - Vector3(0, 1.4, 0) + (from - at).normalized() * 2.0, 0.0)
	await _secs(2.0)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	cam.make_current()
	await _secs(1.0)
	await _shot(name)
	cam.queue_free()
	w.player.camera.make_current()


## a walk round the whole map: a screenshot at every kind of place, inside every kind of building, in
## every district, by day and by night, in vehicles; looks for people and cars hanging in the air
var _tour_float := {}
func _tour() -> void:
	var pl := w.player
	var g := w.gen
	w.god_mode = true
	Game.time_hours = 12.0
	var seen := {}
	var spots := []
	for p in g.pois:
		var t := String(p["type"])
		if seen.has(t) and int(seen[t]) >= 1:
			continue
		seen[t] = int(seen.get(t, 0)) + 1
		spots.append(p)
	print("TOUR %d kinds of places" % spots.size())
	var n := 0
	for p in spots:
		var pos: Vector3 = p["pos"]
		var f: Vector2 = p.get("face", Vector2(0, 1))
		var eye := pos + Vector3(f.x, 0, f.y) * 9.0 + Vector3(f.y, 0, -f.x) * 2.5
		w.teleport(eye + Vector3(0, 0.3, 0), atan2(f.x, f.y))
		pl.yaw = atan2(f.x, f.y)
		pl.pitch = -0.12
		await _secs(2.2)
		_tour_check_floating(String(p["type"]))
		await _shot("tour_%02d_%s" % [n, String(p["type"])])
		n += 1
	# inside every kind of building that has an interior
	var done_in := {}
	for p in g.pois:
		var t2 := String(p["type"])
		if not t2 in w.interactions.DOOR_TYPES or done_in.has(t2) or t2 in ["metro"]:
			continue
		done_in[t2] = true
		w.teleport((p["pos"] as Vector3) + Vector3(0, 0.3, 0), 0.0)
		await _secs(0.6)
		await w.interactions.enter_interior(p)
		await _secs(1.2)
		await _shot("tour_in_%s" % t2)
		await w.interactions.leave_interior()
		await _secs(0.5)
	# every district from a road in its middle, day and night
	for tod in [12.0, 22.5]:
		Game.time_hours = tod
		for di in WorldGen.DISTRICT_NAMES.size():
			if di == WorldGen.D.OCEAN:
				continue
			var best := Vector3.INF
			for e in g.edges.size():
				var ed: Dictionary = g.edges[e]
				var a: Vector3 = g.nodes[ed["a"]]
				if WorldGen.district_at(a.x, a.z) == di:
					best = a
					break
			if best == Vector3.INF:
				continue
			var rp: Vector3 = g.nearest_road_point(best + Vector3(30, 0, 30))[2]
			w.teleport(rp + Vector3(0, 0.3, 0), float(di) * 0.7)
			pl.yaw = float(di) * 0.7
			pl.pitch = -0.1
			await _secs(2.2)
			_tour_check_floating("district_" + str(di))
			if tod < 20.0 or di % 3 == 0:
				await _shot("tour_d%02d_%s" % [di, "day" if tod < 20.0 else "night"])
	Game.time_hours = 12.0
	print("TOUR floating: %s" % str(_tour_float))
	var total := 0
	for k in _tour_float.keys():
		total += int(_tour_float[k])
	_check("tour_nobody_floats", total == 0, str(_tour_float))

## people and cars standing in the air: nothing solid under their feet / wheels
func _tour_check_floating(where: String) -> void:
	var space := w.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.WORLD | Layers.PROP | Layers.VEHICLE
	for p in w.peds.peds:
		if not p.visible or p.global_position.distance_to(w.player.global_position) > 70.0:
			continue
		if not p.state in [Ped.S.WALK, Ped.S.IDLE, Ped.S.CHAT, Ped.S.GOTO, Ped.S.WAIT_CROSS, Ped.S.CROSS]:
			continue
		q.from = p.global_position + Vector3(0, 0.6, 0)
		q.to = p.global_position - Vector3(0, 1.5, 0)
		q.exclude = []
		var h := space.intersect_ray(q)
		if h.is_empty() or (h["position"] as Vector3).y < p.global_position.y - 0.45:
			var key := "%s ped %s" % [where, str(p.global_position.snapped(Vector3.ONE))]
			_tour_float[key] = 1
	for n2 in get_tree().get_nodes_in_group("vehicles"):
		var v := n2 as Vehicle
		if v == null or v.global_position.distance_to(w.player.global_position) > 70.0 or v.kind in ["heli", "plane", "boat"]:
			continue
		if v.mode != Vehicle.Mode.PARKED:
			continue
		q.from = v.global_position + Vector3(0, 0.5, 0)
		q.to = v.global_position - Vector3(0, 2.5, 0)
		q.exclude = [v.get_rid()]
		var h2 := space.intersect_ray(q)
		if h2.is_empty() or (h2["position"] as Vector3).y < v.global_position.y - 1.6:
			_tour_float["%s car %s" % [where, str(v.global_position.snapped(Vector3.ONE))]] = 1


## a burnt-out car disappears (out of sight) after a while; the player's own wrecked car is not touched
func _wrecks_test() -> void:
	var pl := w.player
	var base := w.gen.nearest_road_point(Vector3(-150, 5, 410))
	var p0: Vector3 = base[2]
	w.teleport(p0 + Vector3(0, 0.5, 0), 0.0)
	await _secs(1.0)
	var a := w.spawner.spawn("mirado", p0 + Vector3(12, 1.0, 0), 0.0, Vehicle.Mode.DRIVEN)
	var b := w.spawner.spawn("mirado", p0 + Vector3(-12, 1.0, 0), 0.0, Vehicle.Mode.DRIVEN)
	b.owned_id = 9999
	await _secs(1.0)
	a.damage(99999.0)
	b.damage(99999.0)
	# look away from the wrecks
	pl.yaw = 0.0
	pl.pitch = 0.6
	await _secs(VehicleSpawner.WRECK_GONE_S + 3.0)
	_check("wreck_disappears", not is_instance_valid(a) or a.is_queued_for_deletion(), "")
	_check("own_wreck_kept", is_instance_valid(b), "")
	if is_instance_valid(b):
		b.queue_free()


func _ammo_shot() -> void:
	Settings.set_value("cheat_window", true, false)
	Settings.changed.emit()
	Game.give_weapon("pistol", 24)
	Game.give_weapon("rifle", 60)
	Game.give_weapon("rpg", 3)
	var cw := w.hud.cheat_window
	cw.open_window()
	cw.show_tab(8)
	cw._ammo_refresh()
	await _secs(1.0)
	await _shot("cheat_ammo_tab")
	_check("ammo_shot_done", true)


## chapter 3 for real: guards on the pier and on the yacht keep their footing while they fight; AI riders
## on motocross bikes race along the desert road; the flight rings and the yacht in screenshots
func _ch3_test() -> void:
	var pl := w.player
	var mm := w.missions
	var m := Mission.new()
	m.id = "test_ch3"
	m.world = w
	m.mm = mm
	mm.suppress_police = true
	w.god_mode = true
	# 1) the yacht at the marina
	var x0 := WorldGen.coast_x(1300.0) - 20.0 + 120.0
	var z := 1300.0
	w.teleport(Vector3(x0 - 40.0, 1.8, z), -PI * 0.5)
	await _secs(1.5)
	w.builder.force_load(Vector3(x0, 0, z), 160.0)
	var y := mm._build_yacht(m, x0, z)
	await _secs(0.3)
	var g := mm._gunmen(m)
	var deck: float = y["deck"]
	var xa: float = y["xa"]
	for p in [Vector3(x0 - 14.0, 1.45, z + 1.0), Vector3(x0 - 30.0, 1.45, z - 1.0), Vector3(xa + 2.5, deck + 0.05, z + 2.0), Vector3(xa + 19.0, deck + 0.05, z - 1.0)]:
		var gm := g.add(p, "smg", {}, false)
		gm.set_meta("ray_floor", true)
	w.teleport(Vector3(x0 - 60.0, 1.8, z), -PI * 0.5)
	pl.yaw = -PI * 0.5
	await _secs(0.5)
	g.alert()
	await _secs(6.0)
	var low := 99.0
	for p2 in g.list:
		if is_instance_valid(p2):
			low = minf(low, p2.global_position.y)
	print("CH3 yacht guards: lowest at y %.2f (pier 1.4, deck %.1f)" % [low, deck])
	_check("ch3_guards_keep_footing", low > 1.0, "lowest y %.2f" % low)
	pl.pitch = -0.05
	await _shot("ch3_yacht")
	g.kill_all()
	m.cleanup()
	# 2) motocross: AI riders on the desert road
	var m2 := Mission.new()
	m2.id = "test_ch3b"
	m2.world = w
	m2.mm = mm
	var start := m2.road_near(Vector3(-3720, 0, 560))
	w.teleport((start[0] as Vector3) + Vector3(6, 0.5, 0), 0.0)
	await _secs(1.5)
	var cps := mm._race_route([start[0], Vector3(-3720, 0, 1300)], false)
	var bikes: Array = []
	var p0s: Array = []
	for i in 3:
		var fwd := Vector3(-sin(float(start[1])), 0, -cos(float(start[1])))
		var b := m2.spawn_vehicle(["yamaha_yz450f", "honda_crf450r", "ktm_450sxf"][i], (start[0] as Vector3) - fwd * (i * 6.0) + Vector3(0, 0.3, 0), start[1])
		b.npc_driver = true
		var ai := VehicleAI.new()
		ai.set_race(cps, 60.0)
		b.ai = ai
		bikes.append(b)
		p0s.append(b.global_position)
	await _secs(14.0)
	var ok := 0
	var info := []
	for i in bikes.size():
		var b2: Vehicle = bikes[i]
		var moved := b2.global_position.distance_to(p0s[i])
		var upright := b2.global_basis.y.y > 0.6
		if moved > 80.0 and upright:
			ok += 1
		info.append("%.0f m %s" % [moved, "up" if upright else "fallen"])
	print("CH3 AI bikes: %s" % str(info))
	_check("ch3_ai_bikes_race", ok >= 2, str(info))
	m2.cleanup()
	# 3) the flight rings over the airport
	var m3 := Mission.new()
	m3.id = "test_ch3c"
	m3.world = w
	m3.mm = mm
	mm._ring(m3, Vector3(-1500, 110, 2160), Vector3(1, 0.1, -0.6))
	mm._ring(m3, Vector3(-700, 120, 1500), Vector3(-0.3, 0, -1))
	w.teleport(Vector3(-1700, 5, 2160), -PI * 0.5)
	pl.yaw = -PI * 0.5
	pl.pitch = 0.3
	await _secs(2.0)
	await _shot("ch3_rings")
	m3.cleanup()
	mm.suppress_police = false


## sharp turns at low speed must not slide: the angle between where a bike / car points and where it
## goes stays small (no drift unless the handbrake asks for one)
func _drift_test() -> void:
	var pl := w.player
	w.god_mode = true
	var base := Vector3(-2600, 0, 2160)          # the empty runway
	base.y = w.gen.height_at(base.x, base.z) + 1.0
	for model: String in ["ktm_450sxf", "kawasaki_ninja_zx10r" if VehicleCatalog.all().has("kawasaki_ninja_zx10r") else "skat", "trek_marlin7", "mirado", "vesper"]:
		if not VehicleCatalog.all().has(model):
			continue
		if pl.vehicle:
			pl.exit_vehicle(true)
			await _secs(0.3)
		var v := w.spawner.spawn(model, base, -PI * 0.5, Vehicle.Mode.DRIVEN)
		await _secs(0.4)
		pl.enter_vehicle(v)
		await _secs(0.5)
		var worst := 0.0
		var worst_w := 0.0
		for steer_dir: String in ["move_left", "move_right"]:
			v.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base)
			v.linear_velocity = Vector3.ZERO
			v.angular_velocity = Vector3.ZERO
			await get_tree().physics_frame
			_press_all(["move_forward"], true)
			var want_v := 7.0 if steer_dir == "move_left" else 3.5     # a normal and a walking-pace turn
			for i in 200:
				await get_tree().physics_frame
				if absf(v.speed) > want_v:
					break
			_press_all([steer_dir], true)
			# the rear axle must not slide sideways (the middle of a car always points off its path a little
			# in a tight turn: that is how steering works, not a drift)
			var rear_z := 0.0
			for wd in v.wheels:
				rear_z = maxf(rear_z, (wd["mount"] as Vector3).z)
			for i in 120:
				await get_tree().physics_frame
				var rp := v.global_transform * Vector3(0, 0, rear_z)
				var rv := v.linear_velocity + v.angular_velocity.cross(rp - v.global_position)
				var hv := Vector3(rv.x, 0, rv.z)
				if hv.length() > 2.0:
					var f := -v.global_basis.z
					f.y = 0.0
					worst = maxf(worst, rad_to_deg(f.normalized().angle_to(hv.normalized())))
			_press_all([steer_dir, "move_forward"], false)
			await _secs(0.6)
			if v.kind == "bike":
				# a slow wheelie with the bars turned
				v.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base)
				v.linear_velocity = Vector3.ZERO
				v.angular_velocity = Vector3.ZERO
				await get_tree().physics_frame
				_press_all(["move_forward"], true)
				for i in 200:
					await get_tree().physics_frame
					if absf(v.speed) > 5.0:
						break
				_press_all(["bike_lean_back", steer_dir], true)
				for i in 120:
					await get_tree().physics_frame
					var hv2 := Vector3(v.linear_velocity.x, 0, v.linear_velocity.z)
					if hv2.length() > 2.0:
						var f2 := -v.global_basis.z
						f2.y = 0.0
						worst_w = maxf(worst_w, rad_to_deg(f2.normalized().angle_to(hv2.normalized())))
				_press_all(["bike_lean_back", steer_dir, "move_forward"], false)
				await _secs(0.8)
		print("DRIFT %s: worst slide angle %.1f° in turns, %.1f° turning on one wheel" % [model, worst, worst_w])
		_check("no_drift_%s" % model, worst < 14.0 and worst_w < 14.0, "turns %.1f°, wheelie turns %.1f°" % [worst, worst_w])
		pl.exit_vehicle(true)
		await _secs(0.3)
		v.queue_free()


## every option of every row of the settings window, picked the way a player does (pause menu -> Настройки,
## in the running game), sliders to both ends, the window at several sizes; the game must keep running
func _settings_panel_now(o: Node) -> SettingsPanel:
	for c in o.find_children("*", "SettingsPanel", true, false):
		if is_instance_valid(c) and not (c as Node).is_queued_for_deletion():
			return c as SettingsPanel
	return null

func _tab_controls(sp: SettingsPanel, ti: int, cls: String) -> Array:
	var tb := sp.find_children("*", "TabContainer", true, false)[0] as TabContainer
	tb.current_tab = ti
	return tb.get_tab_control(ti).find_children("*", cls, true, false)

func _settings_all() -> void:
	var pl := w.player
	w.teleport(Vector3(-150, 5, 410), 0.0)
	await _secs(3.0)
	var saved: Dictionary = Settings.data.duplicate(true)
	# the window at several sizes (the screen is 1920x1080): HUD, pause menu and every settings tab must fit
	var shots_on := AUTOTEST_SHOTS_ON()
	for res: String in (["1280x720", "1366x768", "1920x1080"] if shots_on else []):
		Settings.set_value("fullscreen", 0, false)
		Settings.set_value("resolution", res, false)
		Settings.apply()
		await _secs(1.5)
		await _shot("set_%s_hud" % res)
		w.hud.open_pause()
		await _secs(0.4)
		await _shot("set_%s_pause" % res)
		var b := _find_text_button(w.hud.overlay, "Настройки")
		b.pressed.emit()
		await _frames(4)
		var sp0 := _settings_panel_now(w.hud.overlay)
		for ti in 4:
			_tab_controls(sp0, ti, "Control")
			await _frames(3)
			await _shot("set_%s_tab%d" % [res, ti])
			var vis := get_viewport().get_visible_rect()
			_check("settings_fit_%s_tab%d" % [res, ti], vis.grow(1.0).encloses(sp0.get_global_rect()), "panel %s in window %s" % [str(sp0.get_global_rect()), str(vis.size)])
		sp0.close()
		await _frames(2)
		w.hud._close_overlay()
		await _secs(0.3)
	# every option, through the real window
	w.hud.open_pause()
	await _secs(0.3)
	_find_text_button(w.hud.overlay, "Настройки").pressed.emit()
	await _frames(4)
	var o: Control = w.hud.overlay
	_check("settings_open_in_game", _settings_panel_now(o) != null, "")
	var n_opts := 0
	var t0 := Time.get_ticks_msec()
	for ti in 4:
		var k := 0
		while true:
			var sp := _settings_panel_now(o)
			var obs := _tab_controls(sp, ti, "OptionButton")
			if k >= obs.size():
				break
			var orig := (obs[k] as OptionButton).selected
			var cnt := (obs[k] as OptionButton).item_count
			for i in cnt:
				var ob := _tab_controls(_settings_panel_now(o), ti, "OptionButton")[k] as OptionButton
				ob.select(i)
				ob.item_selected.emit(i)
				await _frames(3)
				n_opts += 1
			var ob2 := _tab_controls(_settings_panel_now(o), ti, "OptionButton")[k] as OptionButton
			if orig >= 0:
				ob2.select(orig)
				ob2.item_selected.emit(orig)
			await _frames(2)
			k += 1
		var sl_i := 0
		while true:
			var sls := _tab_controls(_settings_panel_now(o), ti, "HSlider")
			if sl_i >= sls.size():
				break
			var sl := sls[sl_i] as HSlider
			var v0 := sl.value
			for x: float in [sl.min_value, sl.max_value, v0]:
				sl.value = x
				await _frames(2)
				n_opts += 1
			sl_i += 1
	print("SETTINGS %d choices in %.1f s" % [n_opts, (Time.get_ticks_msec() - t0) / 1000.0])
	# the cheat window switch and resetting the controls
	var cw := _settings_panel_now(o).find_child("CheatWindowToggle", true, false) as CheckButton
	cw.button_pressed = true
	await _frames(5)
	var cheat_shown := w.hud.cheat_window != null and w.hud.cheat_window.visible
	cw = _settings_panel_now(o).find_child("CheatWindowToggle", true, false) as CheckButton
	cw.button_pressed = false
	await _frames(5)
	_check("settings_cheat_toggle", cheat_shown and not w.hud.cheat_window.visible, "")
	var rb := _find_text_button(_settings_panel_now(o), "Сбросить управление")
	if rb:
		rb.pressed.emit()
		await _frames(4)
	_check("settings_survive_every_choice", n_opts > 60 and _settings_panel_now(o) != null, "%d choices" % n_opts)
	_settings_panel_now(o).close()
	await _frames(3)
	w.hud._close_overlay()
	await _secs(0.5)
	# back in the game: it runs, the player walks
	var p0 := pl.global_position
	Input.action_press("move_forward")
	await _secs(1.0)
	Input.action_release("move_forward")
	_check("settings_game_runs_after", not get_tree().paused and pl.global_position.distance_to(p0) > 1.0 and pl.input_enabled,
		"moved %.1f m, paused %s" % [pl.global_position.distance_to(p0), str(get_tree().paused)])
	# every preset, the low-end one last (what the player uses)
	for pr: String in ["very_low", "low", "medium", "high", "ultra", "lowend"]:
		Settings.apply_preset(pr)
		await _secs(1.0)
	_check("settings_presets", true, "")
	Settings.data = saved
	Settings.apply()
	Settings.changed.emit()
	Settings.save_config()   # the next run starts with the player's own settings again
	await _secs(0.5)

## press an action the way the keyboard does (goes through _unhandled_input)
func _tap(action: String) -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _menu_item(prefix: String) -> Dictionary:
	if not is_instance_valid(w.hud.menu):
		return {}
	for it in w.hud.menu.items:
		if String(it["text"]).begins_with(prefix):
			return it
	return {}

func _poi_of(type: String) -> Dictionary:
	for poi in w.gen.pois:
		if String(poi["type"]) == type:
			return poi
	return {}

func _to_door(poi: Dictionary, dist := 1.5) -> void:
	var f: Vector2 = poi.get("face", Vector2(0, 1))
	w.teleport((poi["pos"] as Vector3) + Vector3(f.x, 0.3, f.y) * dist, 0.0)

func _car_here(model := "mirado", off := Vector3(4, 0.6, 0)) -> Vehicle:
	var pl := w.player
	if pl.vehicle:
		pl.exit_vehicle(true)
	var v := w.spawner.spawn(model, pl.global_position + off, 0.0, Vehicle.Mode.DRIVEN)
	v.set_meta("free", true)
	return v

func _road_spot_test() -> void:
	w.teleport((w.gen.nearest_road_point(Vector3(-150, 5, 410))[2] as Vector3) + Vector3(0, 0.5, 0), 0.0)

## odd but quite possible things a player does; each check is the behaviour a player would expect
func _suspects() -> void:
	var pl := w.player
	var only := OS.get_environment("ONLY")
	var run := func(k: String) -> bool: return only == "" or k in only.split(",")
	Game.money = 1000000
	w.god_mode = true
	if run.call("stats"):
		Game.missions_done = ["story_1", "story_2"]
		w.hud._phone_stats()
		await _frames(2)
		var it := _menu_item("Сюжетных миссий")
		_check("sus_stats_total", String(it.get("text", "")).ends_with("/ %d" % MissionManager.STORY.size()), String(it.get("text", "")))
		w.hud.close_menu()
		Game.missions_done = []
		_road_spot_test()
		await _secs(1.0)
		var d0 := float(Game.stats["distance_walked"])
		await _hold_sim("move_forward", 2.0)
		_check("sus_distance_walked", float(Game.stats["distance_walked"]) - d0 > 4.0, "%.1f m counted for 2 s of running" % (float(Game.stats["distance_walked"]) - d0))
		# the same menu after a save has been loaded (JSON turns whole numbers into 3.0)
		var keep := Game.stats.duplicate()
		Game.stats["cars_stolen"] = 3
		var rt: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
		for k in (rt["stats"] as Dictionary).keys():
			Game.stats[k] = rt["stats"][k]
		w.hud._phone_stats()
		await _frames(2)
		_check("sus_stats_whole_numbers", String(_menu_item("Угнано машин").get("text", "")).ends_with(": 3"), String(_menu_item("Угнано машин").get("text", "")))
		w.hud.close_menu()
		Game.stats = keep
		Game.stats["cars_stolen"] = int(Game.stats["cars_stolen"])
	if run.call("day"):
		var biz := ""
		for poi in w.gen.pois:
			if int(poi.get("income", 0)) > 0:
				biz = String(poi["id"])
				break
		Game.owned_properties.append(biz)
		Game.day = 5
		Game.time_hours = 22.0
		var m0 := Game.funds()
		w.interactions._sleep_and_save()
		await _secs(3.0)
		_check("sus_sleep_next_day", Game.day == 6 and Game.time_hours < 8.0, "day %d, %s" % [Game.day, Game.time_string()])
		_check("sus_sleep_income", Game.funds() > m0, "income while sleeping past midnight: %d" % (Game.funds() - m0))
		w.hud.close_menu()
		Game.day = 5
		Game.time_hours = 20.0
		w.respawn("hospital")
		await _secs(1.0)
		_check("sus_hospital_next_day", Game.day == 6, "day %d, %s" % [Game.day, Game.time_string()])
		Game.owned_properties.erase(biz)
		Game.time_hours = 12.0
	if run.call("doors"):
		var shop := _poi_of("store")
		_to_door(shop)
		await _secs(1.0)
		# a double press of E at the door
		_tap("interact")
		await _secs(0.12)
		_tap("interact")
		await _secs(2.0)
		var npcs := w.interactions._interior_npcs.size()
		var want := (w.interactions.inside["npcs"] as Array).size() if w.interactions.inside != null else -1
		_check("sus_double_enter", w.interactions.inside != null and npcs == want, "%d people inside, %d expected" % [npcs, want])
		if w.interactions.inside == null:
			w.interactions.enter_interior(shop)
			await _secs(2.0)
		pl.global_position = w.interactions.inside["spawn"]
		for pt in w.interactions.inside["points"]:
			if String(pt["action"]) == "exit":
				pl.global_position = pt["pos"]
		await _secs(0.4)
		_tap("interact")
		await _secs(0.12)
		_tap("interact")
		await _secs(2.0)
		var pp := pl.global_position
		_check("sus_double_exit", w.interactions.inside == null and pp.distance_to(shop["pos"]) < 8.0 and w.sky.sun.visible and not w.hud.fade_rect.visible,
			"inside %s, %.1f m from the door, black screen %s" % [str(w.interactions.inside != null), pp.distance_to(shop["pos"]), str(w.hud.fade_rect.visible)])
	if run.call("hotel"):
		var hotel := _poi_of("hotel")
		_to_door(hotel)
		await _secs(1.0)
		w.interactions.enter_interior(hotel)
		await _secs(2.0)
		for pt in w.interactions.inside["points"]:
			if String(pt["action"]) == "hotel":
				pl.global_position = pt["pos"]
		await _secs(0.4)
		var m1 := Game.money
		_tap("interact")
		await _secs(0.12)
		_tap("interact")
		await _secs(3.0)
		_check("sus_hotel_charged_once", m1 - Game.money == Prices.at(250, hotel), "paid $%d" % (m1 - Game.money))
		w.hud.close_menu()
		w.interactions.leave_interior()
		await _secs(1.5)
	if run.call("garage"):
		var prop := {}
		for poi in w.gen.pois:
			if String(poi["type"]) == "property" and not Game.has_property(String(poi["id"])):
				prop = poi
				break
		_to_door(prop, 5.0)
		await _secs(1.5)
		var car := _car_here("mirado", Vector3(0, 0.6, 0))
		await _secs(0.3)
		pl.enter_vehicle(car)
		await _secs(1.0)
		_tap("interact")
		await _secs(1.0)
		_check("sus_foreign_garage", is_instance_valid(car) and car.owned_id < 0 and pl.vehicle == car, "car still here %s (action %s, text '%s')" % [str(is_instance_valid(car)),
			String(w.interactions.current.get("action", "-")), String(w.interactions.current.get("text", ""))])
		w.hud.close_menu()
		if pl.vehicle:
			pl.exit_vehicle(true)
	if run.call("paramedic"):
		var hosp: Dictionary = w.gen.poi_by_id["hospital_castillo"]   # the one with the registration desk
		_to_door(hosp)
		await _secs(1.0)
		w.interactions.enter_interior(hosp)
		await _secs(2.0)
		w.interactions._hospital_menu()
		await _frames(3)
		(_menu_item("Работа парамедиком")["act"] as Callable).call()
		await _secs(3.0)
		var p2 := pl.global_position
		_check("sus_paramedic_from_desk", absf(p2.x) < WorldGen.HALF and absf(p2.y - w.gen.height_at(p2.x, p2.z)) < 3.0 and w.jobs.job == "paramedic", "at %s, job %s" % [str(p2.round()), w.jobs.job])
		w.jobs.end_job("", true)
	if run.call("anims"):
		_road_spot_test()
		await _secs(1.0)
		w.interactions._do("dance", {})
		await _secs(0.8)
		_check("sus_dance", pl.body.anim.current_animation == "dance", "plays '%s'" % pl.body.anim.current_animation)
		await _hold_sim("move_forward", 0.6)
		_check("sus_dance_stops", pl.body.anim.current_animation != "dance", "plays '%s'" % pl.body.anim.current_animation)
		w.busted()
		await _secs(0.8)
		_check("sus_arrest_hands_up", pl.body.anim.current_animation == "hands_up", "plays '%s'" % pl.body.anim.current_animation)
		await _secs(5.0)
	if run.call("slowmo"):
		_road_spot_test()
		await _secs(1.0)
		var car2 := _car_here()
		pl.enter_vehicle(car2)
		await _secs(0.5)
		# mid-air on a stunt jump when the car blows up
		car2.global_position.y += 25.0
		w.activities._stunt = {"i": 0, "start": car2.global_position, "air": 0.0}
		for i in 90:
			await get_tree().physics_frame
			if Engine.time_scale < 0.5:
				break
		var slowed := Engine.time_scale < 0.5
		car2.damage(99999.0)
		await _secs(2.0)
		_check("sus_slowmo_ends", slowed and Engine.time_scale == 1.0, "slowed %s, time scale %.2f after the car blew up in the air" % [str(slowed), Engine.time_scale])
		Engine.time_scale = 1.0
		if pl.vehicle:
			pl.exit_vehicle(true)
	if run.call("pause"):
		var m := Mission.new()
		m.id = "t"
		m.world = w
		m.mm = w.missions
		var st := {"done": false}
		(func() -> void:
			await m.wait(2.0)
			st["done"] = true).call()
		await _secs(0.3)
		w.hud.open_pause()
		await _secs(3.5)
		var early: bool = st["done"]
		w.hud._close_overlay()
		await _secs(2.5)
		_check("sus_pause_stops_dialogue", not early and bool(st["done"]), "finished while paused: %s, after: %s" % [str(early), str(st["done"])])
	if run.call("taxi"):
		_road_spot_test()
		await _secs(1.0)
		var car3 := _car_here()
		pl.enter_vehicle(car3)
		await _secs(0.5)
		w.hud.set_waypoint(Vector3(900, 0, 300), "тест")
		var m2 := Game.money
		w.hud._phone_taxi()
		await _frames(3)
		(_menu_item("Поехать")["act"] as Callable).call()
		await _secs(3.0)
		var dd := Vector2(pl.global_position.x - 900.0, pl.global_position.z - 300.0).length()
		_check("sus_taxi_from_car", dd < 80.0 or Game.money == m2, "%.0f m from the marker, paid $%d" % [dd, m2 - Game.money])
		w.hud.close_menu()
		w.hud.cancel_route(true)
		if pl.vehicle:
			pl.exit_vehicle(true)
	if run.call("mechanic"):
		var rec := Game.add_owned_vehicle("mirado", Color.RED, Color.WHITE)
		var rec2 := Game.add_owned_vehicle("bee", Color.BLUE, Color.WHITE)
		var shop2 := _poi_of("store")
		_to_door(shop2)
		await _secs(1.0)
		w.interactions.enter_interior(shop2)
		await _secs(2.0)
		w.hud._phone_mechanic()
		await _frames(3)
		(_menu_item(String(VehicleCatalog.spec("mirado")["name"]))["act"] as Callable).call()
		await _secs(1.0)
		var ov: Vehicle = w.spawner.owned_spawned.get(int(rec["id"]))
		var dm := ov.global_position.distance_to(shop2["pos"]) if ov else -1.0
		_check("sus_mechanic_from_shop", ov != null and dm < 120.0, "car %.0f m from the shop door" % dm)
		w.interactions.leave_interior()
		await _secs(1.5)
		# two cars called one after the other must not land in each other
		w.spawner.deliver_owned(int(rec["id"]), pl.global_position)
		await _secs(1.0)
		w.spawner.deliver_owned(int(rec2["id"]), pl.global_position)
		await _secs(1.5)
		var a: Vehicle = w.spawner.owned_spawned.get(int(rec["id"]))
		var b: Vehicle = w.spawner.owned_spawned.get(int(rec2["id"]))
		_check("sus_two_deliveries", a.global_position.distance_to(b.global_position) > 4.0 and a.health > 990.0 and b.health > 990.0, "%.1f m apart, health %.0f / %.0f" % [a.global_position.distance_to(b.global_position), a.health, b.health])
		# on a bridge the car must stand on the deck
		var be := -1
		for e in w.gen.edges.size():
			if w.gen.live_edge(e) and bool(w.gen.edges[e]["bridge"]) and float(w.gen.edges[e]["len"]) > 40.0:
				be = e
				break
		if be >= 0:
			var ed: Dictionary = w.gen.edges[be]
			var mid := ((w.gen.nodes[ed["a"]] as Vector3) + (w.gen.nodes[ed["b"]] as Vector3)) * 0.5
			w.teleport(Vector3(mid.x, WorldGen.CITY_Y + 1.0, mid.z), 0.0)
			await _secs(2.0)
			w.spawner.deliver_owned(int(rec["id"]), pl.global_position)
			await _secs(1.5)
			var c: Vehicle = w.spawner.owned_spawned.get(int(rec["id"]))
			_check("sus_mechanic_on_bridge", c != null and absf(c.global_position.y - pl.global_position.y) < 3.0, "player y %.1f, car y %.1f" % [pl.global_position.y, c.global_position.y if c else -99.0])
		for r3 in [rec, rec2]:
			var ov3: Variant = w.spawner.owned_spawned.get(int(r3["id"]))
			if is_instance_valid(ov3):
				(ov3 as Vehicle).queue_free()
			Game.owned_vehicles.erase(r3)
	if run.call("dealer"):
		var dl := _poi_of("dealer")
		_to_door(dl, 3.0)
		await _secs(2.0)
		w.interactions._buy_vehicle(dl, "mirado")
		await _secs(2.5)
		w.interactions._buy_vehicle(dl, "bee")
		await _secs(3.0)
		var n := Game.owned_vehicles.size()
		var v1: Vehicle = w.spawner.owned_spawned.get(int(Game.owned_vehicles[n - 2]["id"]))
		var v2: Vehicle = w.spawner.owned_spawned.get(int(Game.owned_vehicles[n - 1]["id"]))
		_check("sus_two_purchases", v1.global_position.distance_to(v2.global_position) > 2.8 and v1.health > 990.0 and v2.health > 990.0, "%.1f m apart, health %.0f / %.0f" % [v1.global_position.distance_to(v2.global_position), v1.health, v2.health])
	if run.call("jobmission"):
		w.teleport(w.missions.giver_pos("ray") + Vector3(0, 0.3, 0), 0.0)
		await _secs(1.5)
		w.jobs.start("taxi")
		await _secs(3.0)
		w.missions.start(1)
		await _secs(2.0)
		_check("sus_mission_vs_job", not (w.missions.active != null and w.jobs.active()), "mission %s, job '%s' at the same time" % [str(w.missions.active != null), w.jobs.job])
		w.missions.fail_active("тест")
		w.jobs.end_job("", true)
		await _secs(1.5)
	if run.call("menus"):
		_road_spot_test()
		await _secs(1.0)
		w.hud._phone_wallet()
		await _frames(3)
		w.busted()
		await _secs(6.0)
		_check("sus_arrest_closes_menu", not w.hud.menu_open(), "a menu still open after the arrest")
		w.hud.close_menu()
		w.hud._close_overlay()
		w.god_mode = false
		w.hud.open_phone()
		await _frames(3)
		pl.take_damage(9999.0, null)
		await _secs(7.0)
		_check("sus_death_closes_phone", not w.hud.menu_open() and pl.input_enabled and not pl.dead, "phone open %s, input %s" % [str(w.hud.menu_open()), str(pl.input_enabled)])
		w.hud._close_overlay()
		w.god_mode = true
		Game.story_index = MissionManager.STORY.size()
		w.try_save(4)
		w.hud.open_save_menu()
		await _frames(3)
		var sl := String(_menu_item("Слот 4").get("text", ""))
		_check("sus_save_after_story", not sl.contains("миссия %d" % (MissionManager.STORY.size() + 1)), sl)
		w.hud.close_menu()
		Game.story_index = 0
	if run.call("ammo"):
		_road_spot_test()
		Game.weapons["pistol"] = 1
		Game.ammo["pistol"] = 50
		Game.current_weapon = "pistol"
		pl._update_weapon_mesh()
		pl._reload()
		await _secs(2.0)
		w.busted()
		await _secs(6.0)
		Game.give_weapon("pistol", 0)
		Game.current_weapon = "pistol"
		_check("sus_no_free_rounds", pl.mag_ammo("pistol") <= int(Game.ammo.get("pistol", 0)), "magazine %d, rounds owned %d" % [pl.mag_ammo("pistol"), int(Game.ammo.get("pistol", 0))])
		Game.weapons = {"fists": 1}
		Game.current_weapon = "fists"
		pl._update_weapon_mesh()
	if run.call("copcar"):
		# a stolen police car of the units on the player's tail, then the wanted level goes away (cheat, fine paid)
		_road_spot_test()
		await _secs(1.0)
		Game.set_wanted(2)
		for i in 600:
			await get_tree().process_frame
			if not w.police.cars.is_empty():
				break
		var pc: Vehicle = w.police.cars[0] if not w.police.cars.is_empty() else null
		_check("sus_police_car_came", pc != null)
		if pc:
			pc.set_meta("cops_inside", 0)
			w.teleport(pc.global_position + Vector3(3, 0.5, 0), 0.0)
			pl.enter_vehicle(pc)
			await _secs(1.0)
			w.cheats.clear_wanted()
			await _secs(1.5)
			_check("sus_police_car_kept", pl.vehicle != null and is_instance_valid(pl.vehicle) and is_instance_valid(pl.body), "still at the wheel: %s, body %s" % [str(is_instance_valid(pl.vehicle)), str(is_instance_valid(pl.body))])
			if is_instance_valid(pl.vehicle):
				pl.exit_vehicle(true)
			await _secs(0.5)
	if run.call("falls"):
		# off a bridge into the water, then ashore: the speed of the fall was kept and killed him on the beach
		w.god_mode = false
		Game.set_health(100.0, 0.0)
		var sea := Vector3.INF
		for i in 400:
			var q := Vector3(2300.0 + i * 5.0, 0.0, 1500.0)
			if VPhys.water_height(q.x, q.z) - w.gen.height_at(q.x, q.z) > 6.0:
				sea = q
				break
		w.teleport(Vector3(sea.x, 45.0, sea.z), 0.0)
		pl.global_position = Vector3(sea.x, VPhys.water_height(sea.x, sea.z) + 40.0, sea.z)
		await _secs(4.0)
		var swam := pl.swimming and not pl.dead
		var hp0 := Game.health
		_road_spot_test()
		await _secs(1.0)
		_check("sus_fall_into_water", swam and not pl.dead and Game.health >= hp0 - 0.1, "swimming %s, health %d in the water, %d after stepping on land, dead %s" % [str(swam), int(hp0), int(Game.health), str(pl.dead)])
		for i in 600:
			await get_tree().process_frame
			if not pl.dead and not w.respawning:
				break
		await _secs(1.0)
		# hurt again while the screen is still getting light after the first death
		Game.set_health(100.0, 0.0)
		pl.take_damage(9999.0, null)
		for i in 900:
			await get_tree().process_frame
			if w.respawning and not pl.dead:
				break
		pl.take_damage(9999.0, null)
		await _secs(10.0)
		_check("sus_killed_while_reviving", not pl.dead and not w.respawning and pl.input_enabled, "dead %s, respawning %s, input %s ten seconds later" % [str(pl.dead), str(w.respawning), str(pl.input_enabled)])
		if pl.dead:
			pl.revive()
		await _secs(1.0)
		# shot by the police with the hands already up
		Game.set_health(100.0, 0.0)
		w.busted()
		await _secs(0.5)
		pl.take_damage(9999.0, null)
		await _secs(10.0)
		_check("sus_killed_during_arrest", not pl.dead and not w.respawning and pl.input_enabled, "dead %s, respawning %s, input %s ten seconds later" % [str(pl.dead), str(w.respawning), str(pl.input_enabled)])
		w.god_mode = true
	if run.call("reuse"):
		# the player is killed while cheat enemies fight him: they stay real people with a place in the world; used
		# again later, nobody remembers his previous role
		w.teleport(Vector3(-150, 5, 410), 0.0)
		await _secs(1.0)
		w.peds.pool.clear()                     # (new people: they never had a pavement)
		w.cheats.spawn_npcs("thug", 6, "hostile", "player")
		await _secs(1.0)
		w.god_mode = false
		Game.set_health(100.0, 0.0)
		pl.take_damage(9999.0, null)
		var bad := ""
		for i in 40:
			await _secs(0.25)
			for q in w.peds.peds:
				if not q.global_position.is_finite():
					bad = "state %d '%s'" % [q.state, q.mission_tag]
		_check("sus_enemy_after_death", bad == "", bad if bad != "" else "all of them stand on the ground")
		w.god_mode = true
		await _secs(2.0)
		var foe := w.peds.spawn_npc(pl.global_position + Vector3(2, 0, 0), Humanoid.random_look(RandomNumberGenerator.new()), "cheat")
		foe.set_meta("hostile", true)
		foe.set_meta("hurt", true)
		w.peds.recycle(foe)
		var again := w.peds.spawn_npc(pl.global_position + Vector3(2, 0, 0), Humanoid.random_look(RandomNumberGenerator.new()), "")
		_check("sus_reused_person_is_new", again == foe and again.get_meta_list().is_empty(), "%s, marks %s" % [str(again == foe), str(again.get_meta_list())])
		w.peds.recycle(again)
	if run.call("firstcar"):
		# the car the first mission gives to the player
		Game.story_index = 0
		w.missions.start(0)
		for i in 1500:
			await get_tree().process_frame
			if w.missions.active and not w.missions.active.spawned.is_empty():
				break
		var fc: Vehicle = null
		for s in w.missions.active.spawned:
			if s is Vehicle:
				fc = s
		pl.enter_vehicle(fc)
		await _secs(1.0)
		var rs := w.missions.giver_pos("ray")
		fc.global_position = rs + Vector3(0, 1.0, 0)
		fc.linear_velocity = Vector3.ZERO
		for i in 4000:
			await get_tree().process_frame
			if w.missions.active == null:
				break
			if pl.cutscene:
				w.missions.active.skip = true
		_check("sus_first_car_is_own", is_instance_valid(fc) and fc.owned_id >= 0 and not fc.has_meta("mission"), "mission done %s, owned %s, still a mission car %s (a garage refuses those)" % [str(Game.story_index == 1), str(is_instance_valid(fc) and fc.owned_id >= 0), str(is_instance_valid(fc) and fc.has_meta("mission"))])
		if pl.vehicle:
			pl.exit_vehicle(true)
	if run.call("newgame"):
		w.cheats.max_health()
		w.cheats.set_time_paused(true)
		var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
		var app := Game.appearance.duplicate()
		var of := Game.outfit.duplicate()
		Game.reset_new_game(app, of)
		_check("sus_new_game_is_new", Game.max_health == 100.0 and not Game.paused_time, "max health %d, time stopped %s in a new game after a cheated one" % [int(Game.max_health), str(Game.paused_time)])
		Game.max_health = 100.0
		Game.paused_time = false
		Game.money = 1000000
		_check("sus_max_health_saved", float(saved.get("max_health", 0.0)) == 200.0, "saved %s" % str(saved.get("max_health", "-")))
	if run.call("trainwait"):
		var c := w.railway._st_c[1]
		w.teleport(Vector3(c.x + 20.0, Railway.PLAT_TOP + 0.3, c.y + Railway.PLAT_IN + 1.8), 0.0)
		await _secs(1.0)
		var pf := w.railway._platform_of(pl.global_position)
		# make sure the train is not there yet
		for i in 40:
			if pf.is_empty() or int(w.railway.trains[int(pf[1])]["stop"]) != int(pf[0]):
				break
			w.railway.clock += 10.0
			await _frames(2)
		await _secs(0.3)
		_tap("interact")
		await _secs(0.12)
		_tap("interact")
		await _secs(1.5)
		_check("sus_wait_twice", not pf.is_empty() and int(w.railway.trains[int(pf[1])]["stop"]) == int(pf[0]) and not w.railway.riding(), "platform %s, train at station %s, riding %s" % [str(pf), str(w.railway.trains[int(pf[1])]["stop"]) if not pf.is_empty() else "-", str(w.railway.riding())])
	if run.call("station"):
		Audio.radio_station = 4
		var bar := _poi_of("bar")
		_to_door(bar)
		await _secs(0.5)
		w.interactions.enter_interior(bar)
		await _secs(1.5)
		w.interactions.leave_interior()
		await _secs(1.5)
		_check("sus_own_radio_station", Audio.radio_station == 4, "station %d after a visit to the bar, 4 before" % Audio.radio_station)
	if run.call("quit"):
		# out to the main menu in the middle of everything that waits for the next frame
		for what: String in ["mission", "race", "door", "sleep", "death", "train"]:
			_road_spot_test()
			await _secs(0.5)
			match what:
				"mission":
					w.missions.start(0)
					await _secs(2.5)
				"race":
					w.activities._start_race(Activities.RACES[0])
					await _secs(2.0)
				"door":
					w.interactions.enter_interior(_poi_of("store"))
					await _secs(0.1)
				"sleep":
					w.interactions._sleep_and_save()
					await _secs(0.7)
				"death":
					w.god_mode = false
					pl.take_damage(9999.0, null)
					await _secs(1.0)
				"train":
					w.metro.start_ride(0, 1)
					await _secs(0.1)
			main.return_to_menu()
			w = null
			pl = null
			await _secs(3.0)
			var ok := main.world == null and Engine.time_scale == 1.0
			Game.is_new_game = false
			main.start_game()
			while main.world == null or not main.world.ready_done:
				await get_tree().process_frame
			w = main.world
			pl = w.player
			w.god_mode = true
			await _secs(1.0)
			_check("sus_quit_during_" + what, ok and pl.input_enabled and w.missions.active == null and w.interactions.inside == null, "menu ok %s, new game: input %s" % [str(ok), str(pl.input_enabled)])
	if run.call("roof"):
		var kt: Dictionary = w.gen.poi_by_id.get("kane_tower", {})
		if kt.has("roof"):
			w.teleport((kt["roof"] as Vector3) + Vector3(6, 0.5, 6), 0.0)
			await _secs(1.5)
			var y0 := pl.global_position.y
			var txt := String(w.interactions.current.get("text", ""))
			_tap("interact")
			await _secs(2.5)
			_check("sus_way_down_from_roof", txt != "" and (w.interactions.inside != null or pl.global_position.y < y0 - 50.0), "prompt '%s'" % txt)
			if w.interactions.inside != null:
				w.interactions.leave_interior()
				await _secs(1.5)

## the street-robbery event, again and again: it must be there a second after it starts
func _event_loop() -> void:
	var acts := w.activities
	var pl := w.player
	var fails := 0
	var far_max := 0.0
	for k in 60:
		w.teleport(Vector3(-150, 5, 410), 0.0)
		await _secs(1.0)
		acts._spawn_event()
		var thief: Ped = acts.event.get("thief")
		var victim: Ped = acts.event.get("victim")
		var t0 := thief.global_position if thief else Vector3.ZERO
		far_max = maxf(far_max, t0.distance_to(pl.global_position))
		await _secs(1.0)
		if acts.event.is_empty():
			fails += 1
			print("EVENTLOOP %d ended: thief valid %s at %s (spawned %s, %.0f m from player) state %d health %.0f, victim valid %s" % [k, str(is_instance_valid(thief)),
				str(thief.global_position.round()) if is_instance_valid(thief) else "-", str(t0.round()), thief.global_position.distance_to(pl.global_position) if is_instance_valid(thief) else -1.0,
				thief.state if is_instance_valid(thief) else -1, thief.health if is_instance_valid(thief) else -1.0, str(is_instance_valid(victim))])
		else:
			acts._end_event("")
	_check("event_stays", fails == 0 and far_max < 110.0, "%d of 60 events ended within a second, thief spawned at most %.0f m away" % [fails, far_max])

## what lies under the marina's boat spawn
func _boat_probe() -> void:
	var bs: Array = w.builder.landmarks.boat_spawns
	var bpos: Vector3 = bs[0][0]
	print("BOATPROBE spawn %s terrain %.2f water? coast_x %.1f" % [str(bpos), w.gen.height_at(bpos.x, bpos.z), WorldGen.coast_x(bpos.z)])
	w.teleport(bpos + Vector3(0, 2, 0), 0.0)
	for k in 3:
		await _secs(1.0)
		var q := PhysicsRayQueryParameters3D.create(bpos + Vector3(0, 20, 0), bpos + Vector3(0, -20, 0), 0xFFFFFFFF)
		var excl := []
		for j in 5:
			q.exclude = excl
			var hit := w.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty():
				break
			var col: Object = hit["collider"]
			print("BOATPROBE t=%d hit %s layer %d at y %.2f" % [k, str(col), (col as CollisionObject3D).collision_layer if col is CollisionObject3D else -1, (hit["position"] as Vector3).y])
			excl.append(hit["rid"])
	var boat := w.spawner.spawn("mako", bpos + Vector3(0, 0.5, 0), PI * 0.5, Vehicle.Mode.WRECK)
	for k in 6:
		await _secs_sim(0.5)
		print("BOATPROBE boat y %.2f vel %s sleeping %s freeze %s contacts %s" % [boat.global_position.y, str(boat.linear_velocity.snapped(Vector3.ONE * 0.01)), str(boat.sleeping), str(boat.freeze), str(boat._contacts.map(func(c: Array) -> String: return str(c[0])))])

## a fortune and a sea of ammo from the cheat window: the HUD must still fit on the screen
func _big_numbers() -> void:
	w.teleport(Vector3(-150, 5, 410), 0.0)
	await _secs(2.0)
	Game.money = 9876543210
	Game.ammo["minigun"] = 99999999
	Game.weapons["minigun"] = 1
	Game.current_weapon = "minigun"
	w.player._update_weapon_mesh()
	await _secs(3.0)
	await _shot("big_numbers")
	var vis := get_viewport().get_visible_rect()
	var ok := vis.grow(1.0).encloses(w.hud.money_l.get_global_rect()) and vis.grow(1.0).encloses(w.hud.weapon_l.get_global_rect())
	_check("hud_fits_big_numbers", ok, "money %s weapon %s" % [str(w.hud.money_l.get_global_rect()), str(w.hud.weapon_l.get_global_rect())])

## every weather by day and by night, on foot in the city and driving
func _weather_shots() -> void:
	var pl := w.player
	w.teleport(Vector3(-150, 5, 410), 0.0)
	await _secs(3.0)
	for hour: float in [13.0, 22.5]:
		Game.time_hours = hour
		for wn: String in SkyWeather.WEATHERS:
			w.sky.set_weather(wn, true)
			Game.weather = wn
			await _secs(2.5)
			await _shot("wx_%s_%s" % [wn, "day" if hour < 20.0 else "night"])
	w.sky.set_weather("storm", true)
	Game.time_hours = 22.5
	var car := w.spawner.spawn("mirado", (w.gen.nearest_road_point(pl.global_position)[2] as Vector3) + Vector3(0, 0.6, 0), 0.0, Vehicle.Mode.DRIVEN)
	await _secs(0.4)
	pl.enter_vehicle(car)
	_press_all(["move_forward"], true)
	await _secs(3.0)
	await _shot("wx_storm_night_driving")
	_press_all(["move_forward"], false)
	w.sky.set_weather("clear", true)
	Game.time_hours = 12.0
	_check("weather_all", true, "")

## saving inside a building (your flat is a save point) and loading it again; an old save made inside one;
## dying inside one. The rooms lie beyond the edge of the map: the player must come back to the street.
func _odd_saves() -> void:
	var pl := w.player
	var g := w.gen
	var shop := {}
	for poi in g.pois:
		if String(poi["type"]) == "store":
			shop = poi
			break
	w.teleport((shop["pos"] as Vector3) + Vector3((shop["face"] as Vector2).x, 0.5, (shop["face"] as Vector2).y) * 3.0, 0.0)
	await _secs(1.5)
	w.interactions.enter_interior(shop)
	await _secs(2.0)
	_check("odd_inside_shop", w.interactions.inside != null, "")
	var saved := w.try_save(3)
	var sp := Game.player_pos
	_check("odd_save_inside_goes_to_door", saved and absf(sp.x) < WorldGen.HALF and sp.distance_to(shop["pos"]) < 6.0, "saved at %s, door %s" % [str(sp.round()), str((shop["pos"] as Vector3).round())])
	main.return_to_menu()
	await _secs(2.0)
	main._continue(3)
	var tl := Time.get_ticks_msec()
	var t := 0.0
	while (main.world == null or not main.world.ready_done) and Time.get_ticks_msec() - tl < 120000:
		await get_tree().process_frame
	w = main.world
	pl = w.player
	await _secs(3.0)
	var pp := pl.global_position
	var gy := g.height_at(pp.x, pp.z)
	_check("odd_load_by_the_door", w.interactions.inside == null and pp.distance_to(shop["pos"]) < 8.0 and absf(pp.y - gy) < 2.5,
		"at %s (ground %.1f), door %s" % [str(pp.round()), gy, str((shop["pos"] as Vector3).round())])
	# an old save from inside a room (beyond the map): the home spawn instead of the void
	Game.player_pos = Vector3(9120.0, 300.0, 9000.0)
	w._place_player()
	await _secs(2.0)
	pp = pl.global_position
	_check("odd_old_inside_save_safe", absf(pp.x) < WorldGen.HALF and absf(pp.y - g.height_at(pp.x, pp.z)) < 3.0, "at %s" % str(pp.round()))
	# dying inside a building: back on the street at the hospital
	var shop2 := shop
	w.teleport((shop2["pos"] as Vector3) + Vector3((shop2["face"] as Vector2).x, 0.5, (shop2["face"] as Vector2).y) * 3.0, 0.0)
	await _secs(1.5)
	w.interactions.enter_interior(shop2)
	await _secs(2.0)
	w.god_mode = false
	pl.take_damage(9999.0, pl.global_position)
	t = 0.0
	while t < 20.0 and (pl.dead or w.interactions.inside != null or pl.global_position.x > WorldGen.HALF):
		await _secs(0.5)
		t += 0.5
	await _secs(2.0)
	pp = pl.global_position
	_check("odd_die_inside_respawn_outside", w.interactions.inside == null and not pl.dead and absf(pp.x) < WorldGen.HALF and absf(pp.y - g.height_at(pp.x, pp.z)) < 3.0,
		"at %s dead %s inside %s" % [str(pp.round()), str(pl.dead), str(w.interactions.inside != null)])
	# buying a boat and a helicopter: on a free berth / helipad, not inside the one parked there
	w.god_mode = true
	Game.money = 1000000
	for pair: Array in [["marina", "mako"], ["hangar", "kolibri"]]:
		var shop3 := {}
		for poi in g.pois:
			if String(poi["type"]) == String(pair[0]):
				shop3 = poi
				break
		if shop3.is_empty():
			continue
		var f3: Vector2 = shop3.get("face", Vector2(0, 1))
		w.teleport((shop3["pos"] as Vector3) + Vector3(f3.x, 0.5, f3.y) * 3.0, 0.0)
		await _secs(3.0)   # the berths / pads around stream in with their parked boats and helicopters
		w.interactions._buy_vehicle(shop3, String(pair[1]))
		await _secs(3.5)
		var rec: Dictionary = Game.owned_vehicles.back()
		var nv: Vehicle = w.spawner.owned_spawned.get(int(rec["id"]))
		var nearest := 999.0
		if nv:
			for n2 in get_tree().get_nodes_in_group("vehicles"):
				if n2 != nv and not (n2 as Node).is_queued_for_deletion():
					nearest = minf(nearest, (n2 as Node3D).global_position.distance_to(nv.global_position))
		var from_shop := nv.global_position.distance_to(shop3["pos"]) if nv else -1.0
		_check("odd_bought_%s_free_spot" % pair[1], nv != null and nearest > 4.0 and from_shop < 800.0,
			"nearest other vehicle %.1f m, %.0f m from the shop" % [nearest, from_shop])

## no road runs across a city block (its lawn, lots and trees were laid over the asphalt of a highway that
## entered the town between the grid's junctions)
func _roads_over_blocks() -> void:
	var g := w.gen
	var bad := {}
	for e in g.edges.size():
		if not g.live_edge(e):
			continue
		var ed: Dictionary = g.edges[e]
		if ed["bridge"] or ed["tunnel"]:
			continue
		var a: Vector3 = g.nodes[ed["a"]]
		var b: Vector3 = g.nodes[ed["b"]]
		var l := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
		var hw := float(ed["width"]) * 0.5
		var steps := maxi(2, int(l / 4.0))
		var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var right := Vector3(-dir.z, 0, dir.x)
		var ra := g.node_radius(ed["a"]) + 2.0
		var rb := g.node_radius(ed["b"]) + 2.0
		for i in range(1, steps):
			var t := float(i) / steps
			if t * l < ra or (1.0 - t) * l < rb:
				continue   # the junctions themselves
			for off: float in [0.0, hw - 0.6, -(hw - 0.6)]:
				var p := a.lerp(b, t) + right * off
				var c: Dictionary = g.cells.get(Vector2i(floori(p.x / WorldGen.GRID), floori(p.z / WorldGen.GRID)), {})
				if c.is_empty() or not c.has("slab"):
					continue
				if not (c["slab"] as Rect2).grow(-0.3).has_point(Vector2(p.x, p.z)):
					continue
				var k := "edge %d type %d w %.0f %s-%s cell %s" % [e, int(ed["type"]), float(ed["width"]), str(Vector2(a.x, a.z).round()), str(Vector2(b.x, b.z).round()), str(c["key"])]
				bad[k] = int(bad.get(k, 0)) + 1
	for k in bad.keys():
		print("ROADBLOCK ", k, " samples ", bad[k])
	_check("no_road_across_blocks", bad.is_empty(), "%d edges" % bad.size())

## the ground and the road surface along one edge (env ROAD_EDGE), and what a ray straight down hits
func _road_probe() -> void:
	var g := w.gen
	var e := int(OS.get_environment("ROAD_EDGE"))
	var ed: Dictionary = g.edges[e]
	var a: Vector3 = g.nodes[ed["a"]]
	var b: Vector3 = g.nodes[ed["b"]]
	print("ROADPROBE edge %d %s -> %s width %.1f type %d keys %s" % [e, str(a), str(b), float(ed["width"]), int(ed["type"]), str(ed.keys())])
	w.teleport(a.lerp(b, 0.5) + Vector3(0, 3, 0), 0.0)
	await _secs(3.0)
	for i in 11:
		var p := a.lerp(b, i / 10.0)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 60.0, p + Vector3.DOWN * 60.0, Layers.WORLD)
		var hit := w.get_world_3d().direct_space_state.intersect_ray(q)
		print("ROADPROBE t=%.1f %s terrain %.2f road_y %.2f hit %s %s" % [i / 10.0, str(Vector2(p.x, p.z).round()), g.height_at(p.x, p.z), p.y,
			str((hit["position"] as Vector3).y) if not hit.is_empty() else "-", str(hit.get("collider", ""))])

## no prop of any chunk of the map stands in a carriageway (a lifeguard tower stood in the lane of a beach road)
func _props_on_road() -> void:
	var st := w.streamer
	var g := w.gen
	var bad := {}
	var examples := []
	var n := 0
	var skip := ["traffic_light", "lamp", "lamp_tall", "power_pole", "cone", "barrel"]   # kerbside by design / road works
	for key: Vector2i in w.builder.chunk_data.keys():
		var lists: Dictionary = st._gen_props(key)["lists"]
		for typ: String in lists.keys():
			if typ in skip:
				continue
			for xf: Transform3D in lists[typ]:
				n += 1
				var p := Vector2(xf.origin.x, xf.origin.z)
				var hit := false
				var why := ""
				for dx in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						var cd: Dictionary = w.builder.chunk_data.get(key + Vector2i(dx, dz), {})
						for e in cd.get("edges", []):
							var ed: Dictionary = g.edges[e]
							if ed.get("bridge", false) or ed.get("tunnel", false):
								continue
							var a: Vector3 = g.nodes[ed["a"]]
							var b: Vector3 = g.nodes[ed["b"]]
							var q := Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z))
							if q.distance_to(p) < float(ed["width"]) * 0.5 - 0.3:
								hit = true
								why = "edge %d %s-%s w %.1f type %d d %.1f" % [e, str(a.round()), str(b.round()), float(ed["width"]), int(ed["type"]), q.distance_to(p)]
				if hit:
					bad[typ] = int(bad.get(typ, 0)) + 1
					if examples.size() < 12:
						examples.append("%s %s  %s" % [typ, str(xf.origin.round()), why])
		if n % 5000 < 50:
			await get_tree().process_frame
	print("PROPSONROAD checked %d props: %s" % [n, str(bad)])
	for ex in examples:
		print("PROPSONROAD   ", ex)
	_check("no_props_in_carriageway", bad.is_empty(), str(bad))

## the van stands in a queue: a traffic car stopped (at a light, in a jam) right ahead of it in its lane
func _queued_behind_traffic(v: Vehicle) -> bool:
	var f := -v.global_basis.z
	for n in get_tree().get_nodes_in_group("vehicles"):
		var o := n as Vehicle
		if o == null or o == v or o.mode != Vehicle.Mode.TRAFFIC:
			continue
		var d := o.global_position - v.global_position
		var ahead := d.dot(f)
		if ahead > 0.0 and ahead < 11.0 and absf(d.dot(v.global_basis.x)) < 2.8 and absf(o.traffic_speed) < 0.5:
			return true
	return false

## ride height of a car: its origin over the surface right under it
func _ride_height(v: Vehicle) -> float:
	var q := PhysicsRayQueryParameters3D.create(v.global_position + Vector3.UP * 2.0, v.global_position + Vector3.DOWN * 3.0, Layers.WORLD, [v.get_rid()])
	var hit := w.get_world_3d().direct_space_state.intersect_ray(q)
	return v.global_position.y - (hit["position"] as Vector3).y if not hit.is_empty() else -1.0

## tuning: a turbo pulls harder (and spits flames), sport brakes stop far shorter, sport suspension sits
## lower and shows its coil-overs, the underglow lights the road; the car dealer tunes from the car too
func _tuning_test() -> void:
	var pl := w.player
	w.god_mode = true
	var base := Vector3(-2600, 0, 2160)          # the empty runway
	base.y = w.gen.height_at(base.x, base.z) + 1.0
	var res := {}
	for tag: String in ["stock", "tuned"]:
		var setup := {} if tag == "stock" else {"turbo": 3, "brakes": 3, "suspension": 3, "neon": "29b6ff"}
		if pl.vehicle:
			pl.exit_vehicle(true)
			await _secs(0.3)
		var v := w.spawner.spawn("mirado", base, -PI * 0.5, Vehicle.Mode.DRIVEN)
		v.apply_upgrades(setup)
		await _secs(0.4)
		pl.enter_vehicle(v)
		await _secs(1.5)
		var ride := _ride_height(v)
		# 0 -> 100 km/h
		v.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		await _secs(0.8)
		_press_all(["move_forward"], true)
		var t := 0.0
		var max_boost := 0.0
		var squat := 0.0
		while v.kmh() < 100.0 and t < 25.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			max_boost = maxf(max_boost, v.boost)
			if t < 1.5:
				squat = maxf(squat, v._sway.x)
			if tag == "tuned" and absf(t - 3.0) < 0.01 and AUTOTEST_SHOTS_ON():
				await _shot("tuning_hud_boost")
		# lift off at full boost: the blow-off valve and flames
		_press_all(["move_forward"], false)
		var flames := false
		for i in 20:
			await get_tree().physics_frame
			flames = flames or v._flame_t > 0.0
		# 100 -> 0 with full brakes
		_press_all(["move_forward"], true)
		while v.kmh() < 100.0:
			await get_tree().physics_frame
		_press_all(["move_forward"], false)
		_press_all(["move_back"], true)
		var p0 := v.global_position
		var bt := 0.0
		var dive := 0.0
		var shot_done := false
		while v.speed > 0.5 and bt < 15.0:
			await get_tree().physics_frame
			bt += get_physics_process_delta_time()
			dive = minf(dive, v._sway.x)
			if not shot_done and bt > 0.3 and AUTOTEST_SHOTS_ON():
				shot_done = true
				await _cam_at("tuning_brake_dive_%s" % tag, v.global_position - v.global_basis.z * 4.0 + v.global_basis.x * 7.5 + Vector3.UP * 0.9,
					v.global_position - v.global_basis.z * 4.0 + Vector3.UP * 0.6, 0.0)
		_press_all(["move_back"], false)
		var dist := Vector2(v.global_position.x - p0.x, v.global_position.z - p0.z).length()
		# a hard turn: the body leans out of it
		v.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		await _secs(0.6)
		_press_all(["move_forward"], true)
		while v.kmh() < 45.0:
			await get_tree().physics_frame
		var lean := 0.0
		_press_all(["move_right"], true)
		for i in 90:
			await get_tree().physics_frame
			lean = maxf(lean, absf(v._sway.y))
		_press_all(["move_right", "move_forward"], false)
		_press_all(["move_back"], true)
		await _secs(2.5)
		_press_all(["move_back"], false)
		res[tag] = {"ride": ride, "t100": t, "brake": dist, "boost": max_boost, "flames": flames, "v": v, "dive": dive, "squat": squat, "lean": lean}
		print("TUNING %s: ride height %.3f m, 0-100 %.2f s, 100-0 %.1f m, boost %.2f, flames %s, neon %s, body: dive %.1f° squat %.1f° lean %.1f°" % [tag, ride, t, dist,
			max_boost, flames, str(v._neon != null and v._neon.visible), rad_to_deg(dive), rad_to_deg(squat), rad_to_deg(lean)])
		await _secs(0.5)
		if tag == "stock":
			pl.exit_vehicle(true)
			await _secs(0.3)
			v.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base + Vector3(0, 0, 6))
			v.linear_velocity = Vector3.ZERO
	var st: Dictionary = res["stock"]
	var tu: Dictionary = res["tuned"]
	var tv: Vehicle = tu["v"]
	_check("tuning_lower", float(st["ride"]) - float(tu["ride"]) > 0.06, "ride height %.3f -> %.3f m" % [st["ride"], tu["ride"]])
	_check("tuning_turbo_faster", float(tu["t100"]) < float(st["t100"]) * 0.85, "0-100 %.2f -> %.2f s" % [st["t100"], tu["t100"]])
	_check("tuning_turbo_fx", float(tu["boost"]) > 0.5 and bool(tu["flames"]) and not bool(st["flames"]), "boost %.2f, flames on lift-off %s" % [tu["boost"], tu["flames"]])
	_check("tuning_brakes", float(tu["brake"]) < float(st["brake"]) * 0.65, "100-0 km/h %.1f -> %.1f m" % [st["brake"], tu["brake"]])
	_check("tuning_parts_visible", tv._pipes != null and tv._neon != null and tv._neon.visible,
		"exhaust tips %s, neon %s" % [str(tv._pipes != null), str(tv._neon != null)])
	# the suspension shows: the nose dives under braking, the tail squats, the body leans in a turn; the
	# sport suspension the same but flatter
	_check("suspension_visible", float(st["dive"]) < -0.025 and float(st["squat"]) > 0.005 and float(st["lean"]) > 0.02 and float(tu["dive"]) < -0.015
		and absf(float(tu["lean"])) < absf(float(st["lean"])),
		"stock: dive %.1f° squat %.1f° lean %.1f°; sport: dive %.1f° lean %.1f°" % [rad_to_deg(st["dive"]), rad_to_deg(st["squat"]), rad_to_deg(st["lean"]),
			rad_to_deg(tu["dive"]), rad_to_deg(tu["lean"])])
	# side by side for the pictures: the stock car behind the tuned one
	var sv: Vehicle = st["v"]
	tv.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base)
	tv.linear_velocity = Vector3.ZERO
	tv.angular_velocity = Vector3.ZERO
	if is_instance_valid(sv):
		sv.set_mode(Vehicle.Mode.DRIVEN)
		sv.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), base + Vector3(-6.5, 0, 0))
		sv.linear_velocity = Vector3.ZERO
	# a bike with sport brakes stops shorter and stays on its wheels
	if pl.vehicle:
		pl.exit_vehicle(true)
		await _secs(0.3)
	var bres := {}
	for btag: String in ["stock", "tuned"]:
		var bk := w.spawner.spawn("ktm_450sxf", base + Vector3(0, 0, -12), -PI * 0.5, Vehicle.Mode.DRIVEN)
		bk.apply_upgrades({} if btag == "stock" else {"brakes": 3, "turbo": 3, "suspension": 3})
		await _secs(0.4)
		pl.enter_vehicle(bk)
		await _secs(1.0)
		_press_all(["move_forward"], true)
		var bt0 := 0.0
		while bk.kmh() < 70.0 and bt0 < 20.0:
			await get_tree().physics_frame
			bt0 += get_physics_process_delta_time()
		_press_all(["move_forward"], false)
		_press_all(["move_back"], true)
		var bp0 := bk.global_position
		var up_min := 1.0
		var bt1 := 0.0
		while bk.speed > 0.5 and bt1 < 12.0:
			await get_tree().physics_frame
			bt1 += get_physics_process_delta_time()
			up_min = minf(up_min, bk.global_basis.y.y)
		_press_all(["move_back"], false)
		await _secs(0.5)
		bres[btag] = [Vector2(bk.global_position.x - bp0.x, bk.global_position.z - bp0.z).length(), up_min, bt0]
		print("TUNING bike %s: 0-70 %.2f s, 70-0 %.1f m, lowest up %.2f" % [btag, bt0, bres[btag][0], up_min])
		pl.exit_vehicle(true)
		await _secs(0.3)
		bk.queue_free()
	_check("tuning_bike_brakes", float(bres["tuned"][0]) < float(bres["stock"][0]) * 0.8 and float(bres["tuned"][1]) > 0.6,
		"70-0 km/h %.1f -> %.1f m, stays upright (%.2f)" % [bres["stock"][0], bres["tuned"][0], bres["tuned"][1]])
	pl.enter_vehicle(tv)
	await _secs(0.5)
	# the underglow lights the road at night
	Game.time_hours = 23.0
	await _secs(2.5)
	var mm := w.fx.pools.multimesh
	var neon_pool := w.fx.neon_drawn > 0 and w.fx.pools.visible
	if DisplayServer.get_name() != "headless":   # (the headless renderer keeps no instance data)
		neon_pool = false
		for i in mm.visible_instance_count:
			if mm.get_instance_transform(i).origin.distance_to(tv.global_position) < 0.6:
				var cd := mm.get_instance_custom_data(i)
				neon_pool = neon_pool or (cd.b > cd.r * 1.5 and cd.a < 0.5)
	print("TUNING night: lights_on %.2f pools visible %s count %d neon pools %d" % [w.sky.lights_on, w.fx.pools.visible, mm.visible_instance_count, w.fx.neon_drawn])
	_check("tuning_neon_glow", neon_pool, "a pool of the neon's colour under the car at night")
	if AUTOTEST_SHOTS_ON():
		var c := tv.global_position
		var side := tv.global_basis.x
		var fwd := -tv.global_basis.z
		await _cam_at("tuning_night_neon", c + side * 5.5 + fwd * 3.5 + Vector3.UP * 1.6, c)
		Game.time_hours = 12.5
		await _secs(1.5)
		await _cam_at("tuning_side_compare", c - fwd * 3.2 + side * 8.0 + Vector3.UP * 0.8, c - fwd * 3.2 + Vector3.UP * 0.6)
		await _cam_at("tuning_wheel_closeup", c + side * 2.6 - fwd * 1.0 + Vector3.UP * 0.5, c - fwd * 1.3 + side * 0.8 + Vector3.UP * 0.3)
		await _cam_at("tuning_rear_pipes", c - fwd * 4.5 + side * 1.0 + Vector3.UP * 0.9, c - fwd * 1.5 + Vector3.UP * 0.4)
	Game.time_hours = 12.0
	# the neon menu previews a colour on hover and puts the old one back when closed without buying
	var dealer := {}
	for poi in w.gen.pois:
		if String(poi["type"]) == "dealer":
			dealer = poi
			break
	w.interactions._neon_menu(dealer if not dealer.is_empty() else {"name": "Тюнинг"})
	await _secs(0.2)
	var mp: MenuPanel = w.hud.menu
	mp._select(3)
	await _secs(0.1)
	var preview := tv.neon_color()
	w.hud.close_menu()
	await _secs(0.2)
	_check("tuning_neon_preview", preview.is_equal_approx(Color(String(Vehicle.NEON_COLORS[3][1]))) and tv.neon_color().is_equal_approx(Color("29b6ff")),
		"preview %s, after closing %s" % [preview.to_html(false), tv.neon_color().to_html(false)])
	# a car dealer tunes your car when you drive up to it
	if not dealer.is_empty():
		var face: Vector2 = dealer.get("face", Vector2(0, 1))
		var dp: Vector3 = dealer["pos"]
		var spot := dp + Vector3(face.x, 0, face.y) * 6.0
		spot.y = w.gen.height_at(spot.x, spot.z) + 0.8
		tv.global_transform = Transform3D(Basis.IDENTITY, spot)
		tv.linear_velocity = Vector3.ZERO
		pl.global_position = spot
		await _secs(1.5)
		print("TUNING dealer prompt: %s" % str(w.interactions.current.get("text", "")))
		_check("tuning_at_dealer", String(w.interactions.current.get("action", "")) == "veh_dealer", str(w.interactions.current.get("text", "")))
		w.interactions._tuning_menu(dealer)
		await _secs(0.2)
		var names := []
		for it in (w.hud.menu as MenuPanel).items:
			names.append(String(it["text"]).get_slice(":", 0))
		_check("tuning_menu_items", "Турбина" in names and "Тормоза" in names and "Подвеска" in names and names.any(func(x: String) -> bool: return x.begins_with("Неоновая")),
			", ".join(names))
		var mp2: MenuPanel = w.hud.menu
		var low := 0.0
		mp2._select(names.find("Подвеска"))
		for i in 40:
			await get_tree().physics_frame
			low = minf(low, tv._heave)
		_check("suspension_bounce_in_menu", low < -0.02, "the body sinks %.0f mm on its springs when the suspension is picked" % (low * -1000.0))
		w.hud.close_menu()
		await _secs(0.2)
	pl.exit_vehicle(true)

func _cam_at(name: String, from: Vector3, at: Vector3, settle := 0.3) -> void:
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	cam.make_current()
	await get_tree().process_frame
	await get_tree().process_frame
	if settle > 0.0:
		await _secs(settle)
	await _shot(name)
	cam.queue_free()
	w.player.camera.make_current()

## headlights at night: a car, a bike riding and a bike on its back wheel (the beam stays on the road)
func _headlight_shots() -> void:
	var pl := w.player
	w.god_mode = true
	Game.time_hours = 23.0
	var base := Vector3(-2600, 0, 2160)
	base.y = w.gen.height_at(base.x, base.z) + 1.0
	for model: String in ["mirado", "ktm_450sxf"]:
		if pl.vehicle:
			pl.exit_vehicle(true)
			await _secs(0.3)
		var v := w.spawner.spawn(model, base, -PI * 0.5, Vehicle.Mode.DRIVEN)
		await _secs(0.4)
		pl.enter_vehicle(v)
		v.headlights_manual = 1
		await _secs(1.0)
		_press_all(["move_forward"], true)
		await _secs(1.6)
		var mmx := w.fx.pools.multimesh
		print("LIGHTS %s head_on %s real %s lights_on %.2f pools visible %s count %d, car y %.2f ground %.2f, pool at %s" % [model, v.head_on, v.has_real_beams(), w.sky.lights_on, w.fx.pools.visible, mmx.visible_instance_count,
			v.global_position.y, w.gen.height_at(v.global_position.x, v.global_position.z), str(mmx.get_instance_transform(mmx.visible_instance_count - 1).origin) if mmx.visible_instance_count > 0 else "-"])
		await _shot("lights_%s" % model)
		if AUTOTEST_SHOTS_ON():
			var cam := Camera3D.new()
			w.add_child(cam)
			cam.global_position = v.global_position + Vector3(0, 30, 0)
			cam.look_at(v.global_position + Vector3(-12, 0, 0), Vector3.FORWARD)
			cam.make_current()
			await get_tree().process_frame
			await get_tree().process_frame
			await _shot("lights_%s_top" % model)
			cam.queue_free()
			pl.camera.make_current()
		if v.kind == "bike":
			_press_all(["bike_lean_back"], true)
			var best := 0.0
			for i in 90:
				await get_tree().physics_frame
				best = maxf(best, v.bike_pitch())
				if v.bike_pitch() > 0.45:
					break
			await _shot("lights_%s_wheelie" % model)
			var beam_dir := -v._beams[0].global_basis.z if not v._beams.is_empty() else Vector3.ZERO
			print("LIGHTS wheelie pitch %.2f, real beam dir %s" % [best, str(beam_dir)])
			_check("beam_stays_on_road", v._beams.is_empty() or beam_dir.y < 0.05, "beam %s at pitch %.2f" % [str(beam_dir), best])
			_press_all(["bike_lean_back"], false)
		_press_all(["move_forward"], false)
		await _secs(1.0)
		base.z -= 25.0
	Game.time_hours = 12.0

## the main menu: the news window by itself after an update, once; later with the button
func _news() -> void:
	Settings.data["seen_version"] = "1.0"
	_check("news_unseen", UpdatesPanel.unseen(), "")
	main.show_menu()
	main._updates(true)
	await _frames(20)
	await _shot("news_fresh")
	var up := main._window as UpdatesPanel
	var vr := get_viewport().get_visible_rect()
	var bt: Button = up.find_children("*", "Button", true, false)[0]
	_check("news_button_on_screen", vr.encloses(bt.get_global_rect()), "%s in %s" % [str(bt.get_global_rect()), str(vr)])
	_check("news_scrolls", up._scroll.get_child(0).size.y > up._scroll.size.y, "")
	up._scroll.scroll_vertical = 100000
	await _frames(5)
	await _shot("news_end")
	bt.pressed.emit()
	await _frames(5)
	_check("news_closed", not is_instance_valid(up), "")
	Settings.data["seen_version"] = ""
	Settings.load_config()
	_check("news_only_once", not UpdatesPanel.unseen(), "saved as seen: '%s'" % Settings.g("seen_version"))
	Settings.apply_preset(String(Settings.g("preset")))
	_check("news_preset_keeps_it", not UpdatesPanel.unseen(), "")
	await _shot("news_menu")
	var low := 0.0
	var found: Button = null
	for b in main.menu.find_children("*", "Button", true, false):
		if not b.get_parent() is VBoxContainer:      # (the language button in the corner)
			continue
		low = maxf(low, (b as Button).get_global_rect().end.y)
		if (b as Button).text == "Обновления":
			found = b
	if Game.latest_slot() < 0:
		low += 2.0 * (found.size.y + 7.0) if found else 0.0      # with a save there are two more
	_check("news_menu_fits", low < vr.end.y - 36.0, "last of 8 buttons ends at %.0f of %.0f" % [low, vr.end.y])
	_check("news_menu_button", found != null, "")
	if found:
		found.pressed.emit()
		await _frames(5)
		_check("news_opens_again", main._window is UpdatesPanel and is_instance_valid(main._window), "")
		var e := InputEventAction.new()
		e.action = "ui_cancel"
		e.pressed = true
		Input.parse_input_event(e)
		await _frames(5)
		_check("news_esc_closes", not is_instance_valid(main._window), "")
	main._clear_menu()
	main._show_loading()
	main._on_loading(0.6, "Рельеф острова...")
	await _frames(5)
	await _shot("news_loading")
	_check("loading_bar_thin", main.load_bar.size.y < 20.0, "%.0f px" % main.load_bar.size.y)
	var fails := results.filter(func(r: Array) -> bool: return not r[1]).size()
	print("==== %d passed, %d failed ====" % [results.size() - fails, fails])
	get_tree().quit()
