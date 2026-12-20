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
	Game.reset_new_game({"body": "m", "skin": "d9a37a", "hair": "short", "hair_color": "1a120c"}, {"shirt_color": "2a4fa0", "pants_color": "262a40", "shoes_color": "eeeeee", "sleeves": 1, "legs": 1})
	Game.is_new_game = mode == "mission"
	var t0 := Time.get_ticks_msec()
	main.start_game()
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
		"m4van": await _m4_van()
		"allcars": await _all_cars()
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

func _full() -> void:
	var pl := w.player
	# --- on foot
	await _shot("01_spawn")
	w.teleport(Vector3(-120, 5, 240), 0.0)
	pl.yaw = 0.0
	await _secs(1.0)
	var p0 := pl.global_position
	await _hold("move_forward", 2.0)
	_check("walk_run", pl.global_position.distance_to(p0) > 4.0, "moved %.1f m" % pl.global_position.distance_to(p0))
	Input.action_press("sprint")
	p0 = pl.global_position
	await _hold("move_forward", 1.5)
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
	var car := w.spawner.spawn("vesper", (rp[2] as Vector3) + Vector3(0, 0.8, 0), atan2(-dir.x, -dir.z), Vehicle.Mode.PARKED)
	car.set_meta("free", true)
	w.teleport(car.global_position + Vector3(-dir.z, 0, dir.x) * 3.0, 0.0)
	await _frames(5)
	pl.try_enter_vehicle()
	_check("enter_vehicle", pl.vehicle == car, "")
	await _secs(1.0)
	p0 = car.global_position
	await _hold("move_forward", 4.0)
	var kmh := car.kmh()
	_check("car_accelerates", kmh > 40.0, "%.0f km/h after 4s" % kmh)
	await _shot("02_driving")
	await _hold("move_back", 1.2)
	_check("car_brakes", car.kmh() < kmh - 25.0, "%.0f -> %.0f km/h in 1.2 s" % [kmh, car.kmh()])
	Input.action_press("move_right")
	var yaw0 := car.global_rotation.y
	await _hold("move_forward", 1.5)
	Input.action_release("move_right")
	_check("car_steers", absf(wrapf(car.global_rotation.y - yaw0, -PI, PI)) > 0.1, "yaw change %.2f" % wrapf(car.global_rotation.y - yaw0, -PI, PI))
	await _hold("move_back", 2.0)
	Input.action_press("jump")
	await _secs(1.0)
	Input.action_release("jump")
	_check("car_upright", car.global_basis.y.y > 0.7, "up.y %.2f" % car.global_basis.y.y)
	var wheels_ok := true
	for wd in car.wheels:
		if not wd["ground"]:
			wheels_ok = false
	_check("wheels_on_ground", wheels_ok, "")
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
	var hp := Vector3(-1700.0, WorldGen.CITY_Y + 0.6, 1930.0)
	w.teleport(hp + Vector3(5, 1, 0), 0.0)
	var heli := w.spawner.spawn("kolibri", hp, 0.0, Vehicle.Mode.PARKED)
	pl.enter_vehicle(heli)
	await _secs(3.0)
	Input.action_press("sprint")
	await _secs(4.0)
	Input.action_release("sprint")
	_check("heli_flies", heli.global_position.y > hp.y + 3.0 and heli.global_basis.y.y > 0.7, "dy %.1f up %.2f" % [heli.global_position.y - hp.y, heli.global_basis.y.y])
	await _hold("move_forward", 2.0)
	_check("heli_moves_forward", heli.linear_velocity.length() > 3.0, "%.1f m/s" % heli.linear_velocity.length())
	Input.action_press("roll_right")
	Input.action_press("move_right")
	await _hold("move_forward", 2.0)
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
		var boat := w.spawner.spawn("mako", bpos + Vector3(0, 0.5, 0), PI * 0.5, Vehicle.Mode.WRECK)
		w.teleport(bpos + Vector3(0, 2, 0), 0.0)
		pl.enter_vehicle(boat)
		await _secs(1.5)
		_check("boat_floats", absf(boat.global_position.y) < 2.5, "y %.2f" % boat.global_position.y)
		p0 = boat.global_position
		await _hold("move_forward", 4.0)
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
		var vmax := v.linear_velocity.length()
		Input.action_press("move_back")
		await _secs(1.2)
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
					print("M4 RAY hit ", "none" if rh.is_empty() else str(rh["collider"]) + " layer " + str((rh["collider"] as CollisionObject3D).collision_layer if rh["collider"] is CollisionObject3D else -1) + " at " + str((rh["position"] as Vector3).round()) + " d=" + str(snappedf((rh["position"] as Vector3).distance_to(q.from), 0.1)) + " meta " + str((rh["collider"] as Object).get_meta_list()))
					print("M4 STUCK t=%.1f at %s for %.0f s | yaw %.2f up %s | thr %.2f brk %.2f steer %.2f rev %.1f | path_i %d path %s | target %s | contacts %s" % [t, str(van.global_position.round()), stuck,
						van.global_rotation.y, str(van.global_basis.y.snapped(Vector3.ONE * 0.01)), van.throttle, van.brake, van.steer, van.ai._reverse, van.ai.path_i, str(pts), str(van.ai._target_point(van).round()), str(hits)])
		else:
			stuck = 0.0
	Engine.time_scale = 1.0
	var left := van.global_position.distance_to(van.ai.target_pos) if is_instance_valid(van) else -1.0
	print("M4 result passed=%s t=%.0f wall_hits=%d stuck_events=%d max_stuck=%.1f left=%d fail=%s" % [str(passed), t, wall_hits, stuck_events, max_stuck, roundi(left), fail_reason])
	_check("m4_van_reaches_port", passed, "t=%.0f s, %d m left" % [t, roundi(left)])
	_check("m4_van_no_wall_hits", wall_hits == 0, "%d wall hits" % wall_hits)
	_check("m4_van_never_stuck", max_stuck < 12.0, "longest stop %.1f s, %d stops over 3 s" % [max_stuck, stuck_events])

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
	var sp := SettingsPanel.new()
	sp.position = Vector2(420, 60)
	w.hud.overlay.add_child(sp)
	await _secs(0.5)
	await _shot("u6_settings")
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
		for p in w.peds.peds:
			samples[p] = p.global_position
		await _secs(0.25)
		for p in samples.keys():
			if not is_instance_valid(p) or not (p as Ped).visible:
				continue
			var mv2: Vector3 = (p as Ped).global_position - samples[p]
			mv2.y = 0.0
			if mv2.length() < 0.2:
				continue
			total += 1
			if _face_dir((p as Ped).body).dot(mv2.normalized()) > 0.7:
				good += 1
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
	for tod in ([] if OS.get_environment("PERF_BREAKDOWN_ONLY") != "" else [[13.0, "day"], [22.5, "night"]]):
		Game.time_hours = tod[0]
		for v in views:
			await _view(v[1], v[2], v[3])
			print("PERFGPU " + _fmt_m(String(v[0]) + "_" + String(tod[1]), await _measure_frames(90)))
	if OS.get_environment("PERF_VIEWS_ONLY") != "":
		_check("perfgpu_done", true)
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
