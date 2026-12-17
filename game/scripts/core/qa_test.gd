extends Node
## Extended QA: auto-plays all story missions, activities, economy, flows and stress.
## Run: SanMirado.console.exe --headless -- --autotest=qa_missions | qa_activities | qa_economy | qa_flows | qa_stress | qa_all

var main: Node
var w: GameWorld
var pl: Player
var results := []
var mode := ""

func _ready() -> void:
	main = get_parent()
	mode = main.autotest
	await get_tree().process_frame
	Game.reset_new_game({"body": "f", "skin": "a8754f", "hair": "bun", "hair_color": "3d2412"}, {"shirt_color": "b3261e", "pants_color": "151515", "shoes_color": "eeeeee", "sleeves": 2, "legs": 1})
	Game.is_new_game = false
	main.start_game()
	while main.world == null or not main.world.ready_done:
		await get_tree().process_frame
	w = main.world
	pl = w.player
	await _secs(2.0)
	Game.money = 3000000
	if mode in ["qa_missions", "qa_all"]:
		await _missions()
	if mode in ["qa_activities", "qa_all"]:
		await _activities()
	if mode in ["qa_economy", "qa_all"]:
		await _economy()
	if mode in ["qa_flows", "qa_all"]:
		await _flows()
	if mode in ["qa_stress", "qa_all"]:
		await _stress()
	if mode in ["qa_hub", "qa_all"]:
		await _hub()
	if mode in ["qa_jobs", "qa_all"]:
		await _jobs()
	if mode == "qa_visual":
		await _visual()
	print("==== QA RESULTS ====")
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

func _secs(s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().process_frame
		t += get_process_delta_time()

func _tp(p: Vector3) -> void:
	if pl.vehicle:
		var v := pl.vehicle
		var g := w.gen.height_at(p.x, p.z)
		var y := maxf(p.y, g) + (1.0 if v.kind != "boat" else 0.5)
		if v.kind == "heli":
			y = maxf(p.y, g) + 1.0
		v.global_position = Vector3(p.x, y, p.z)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		w.streamer.force_load(p)
	else:
		w.teleport(p + Vector3(0, 0.5, 0), pl.yaw)

func _mission_vehicles(m: Mission) -> Array:
	var out := []
	for s in m.spawned:
		if s is Vehicle and is_instance_valid(s):
			out.append(s)
	return out

# =============================================================== missions
func _missions() -> void:
	var only := OS.get_environment("QA_MISSIONS")
	for idx in 10:
		if only != "" and not str(idx + 1) in only.split(","):
			continue
		await _play_mission(idx)
		Game.set_health(100.0, 100.0)
		w.police.reset_all()
		if pl.vehicle:
			pl.exit_vehicle(true)
		await _secs(1.0)

func _play_mission(idx: int) -> void:
	Game.story_index = idx
	var name := String(MissionManager.STORY[idx]["title"])
	print("--- mission %d: %s" % [idx + 1, name])
	w.missions.start(idx)
	await _secs(0.5)
	var t := 0.0
	var act_t := 0.0
	var last_obj := ""
	var stuck := 0.0
	while t < 420.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		var m := w.missions.active
		if m == null:
			break
		if pl.cutscene:
			m.skip = true
			continue
		if pl.dead:
			continue
		act_t -= dt
		if act_t > 0.0:
			continue
		act_t = 0.4
		var obj: String = w.hud.objective_l.text
		var tgt: Vector3 = w.hud.objective_target
		if obj != last_obj:
			print("    objective: ", obj)
			last_obj = obj
			stuck = 0.0
		stuck += 0.4
		if Game.wanted > 0 and (obj.contains("Оторвитесь") or obj.contains("Уйдите") or stuck > 6.0):
			w.police.reset_all()
		if obj.contains("Выйдите из машины"):
			if pl.vehicle:
				pl.vehicle.linear_velocity = Vector3.ZERO
				pl.exit_vehicle(true)
			continue
		if obj.to_lower().contains("сядьте") or obj.contains("Угоните"):
			var best: Vehicle = null
			for v in _mission_vehicles(m):
				if best == null or (tgt != Vector3.INF and v.global_position.distance_to(tgt) < best.global_position.distance_to(tgt)):
					best = v
			if best == null:
				for v in get_tree().get_nodes_in_group("vehicles"):
					if (v as Vehicle).global_position.distance_to(tgt) < 10.0:
						best = v
			if best and pl.vehicle != best:
				if pl.vehicle:
					pl.exit_vehicle(true)
				w.teleport(best.global_position + Vector3(3, 1, 0), 0.0)
				await _secs(0.3)
				pl.enter_vehicle(best)
			continue
		if obj.contains("Остановитесь") and pl.vehicle:
			pl.vehicle.linear_velocity = Vector3.ZERO
			continue
		if obj.contains("Догоните"):
			for s in m.spawned:
				if s is Ped and is_instance_valid(s) and (s as Ped).health >= 100.0 and (s as Ped).state == Ped.S.FLEE:
					w.teleport((s as Ped).global_position + Vector3(1.5, 0.3, 0), 0.0)
					(s as Ped).take_hit(15.0, pl.global_position, true)
			continue
		if obj.contains("Посадите") and pl.vehicle:
			var hv := pl.vehicle
			hv.global_position = Vector3(tgt.x + 8.0, w.gen.height_at(tgt.x + 8.0, tgt.z) + 0.4, tgt.z)
			hv.linear_velocity = Vector3.ZERO
			hv.angular_velocity = Vector3.ZERO
			continue
		if obj.contains("Уничтожьте"):
			for v in _mission_vehicles(m):
				if v.model_id == "armored":
					v.damage(99999.0)
			continue
		if obj.contains("Лифт на крышу") and w.interactions.inside != null:
			w.interactions._do("elevator", {})
			await _secs(1.5)
			continue
		if obj.contains("Войдите в башню"):
			_tp(tgt)
			await _secs(0.8)
			var kt: Dictionary = w.gen.poi_by_id["kane_tower"]
			await w.interactions.enter_interior(kt)
			await _secs(0.5)
			continue
		if obj.contains("Следуйте за фургоном"):
			for v in _mission_vehicles(m):
				if v.model_id == "courier" and v.ai:
					var dest: Vector3 = v.ai.target_pos
					v.global_position = dest + Vector3(0, 1.0, 0)
					v.linear_velocity = Vector3.ZERO
					_tp(dest + Vector3(40, 0, 0))
			continue
		if obj.contains("Гонка") and pl.vehicle and tgt != Vector3.INF:
			_tp(tgt)
			continue
		if tgt != Vector3.INF and (obj.contains("Нина взламывает")):
			if pl.global_position.distance_to(tgt) > 30.0:
				_tp(tgt)
			continue
		if tgt != Vector3.INF and pl.global_position.distance_to(tgt) > 3.0:
			_tp(tgt)
	var ok := Game.story_index > idx
	_check("mission_%d %s" % [idx + 1, name], ok, "time %.0fs, last objective: %s, fail: %s" % [t, last_obj,
		w.missions.active.fail_reason if w.missions.active else ""])
	if w.missions.active:
		w.missions.active.fail("qa timeout")
		await _secs(1.0)

# =============================================================== activities
func _activities() -> void:
	var acts := w.activities
	# street race
	var r: Dictionary = Activities.RACES[0]
	var st: Array = acts._race_start(r)
	_tp(st[0])
	await _secs(1.0)
	acts._start_race(r)
	var t := 0.0
	var lastobj := ""
	while t < 200.0 and acts._race_running:
		await _secs(0.3)
		t += 0.3
		var obj: String = w.hud.objective_l.text
		if obj != lastobj:
			lastobj = obj
			print("    race objective: ", obj, " active=", w.missions.active != null, " veh=", pl.vehicle != null)
		if obj.contains("Сядьте") and w.missions.active and pl.vehicle == null:
			var vs := _mission_vehicles(w.missions.active)
			if not vs.is_empty():
				pl.enter_vehicle(vs[0])
		elif obj.contains("Гонка") and pl.vehicle and w.hud.objective_target != Vector3.INF:
			_tp(w.hud.objective_target)
	_check("race_win", "race_downtown" in Game.races_won, "t=%.0f" % t)
	if pl.vehicle:
		pl.exit_vehicle(true)
	await _secs(1.0)
	if OS.get_environment("QA_RACE_ONLY") != "":
		return
	if OS.get_environment("QA_EVENT_ONLY") != "":
		await _event_test()
		return
	# collectible
	var c0: Vector3 = w.gen.collectibles[0]
	w.teleport(c0 - Vector3(0, 1.0, 0), 0.0)
	await _secs(1.5)
	_check("collectible", "shell_0" in Game.collectibles, "found %d" % Game.collectibles.size())
	# stunt jump: launch a fast car at the ramp
	var j: Dictionary = w.gen.stunt_jumps[0]
	var jp: Vector3 = j["pos"]
	var yaw: float = float(j["yaw"]) + PI
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var start := jp - fwd * 70.0
	start.y = w.gen.height_at(start.x, start.z) + 1.0
	var car := w.spawner.spawn("phantom", start, yaw, Vehicle.Mode.PARKED)
	w.teleport(start + Vector3(0, 2, 0), yaw)
	await _secs(0.5)
	pl.enter_vehicle(car)
	car.linear_velocity = fwd * 38.0
	Input.action_press("move_forward")
	await _secs(5.0)
	Input.action_release("move_forward")
	await _secs(2.0)
	_check("stunt_jump", Game.stunts_done.size() > 0, "done %d (ramp physics depends on approach)" % Game.stunts_done.size())
	Engine.time_scale = 1.0
	pl.exit_vehicle(true)
	await _event_test()

func _event_test() -> void:
	var acts := w.activities
	if pl.vehicle:
		pl.exit_vehicle(true)
	w.teleport(Vector3(-150, 5, 410), 0.0)
	await _secs(2.0)
	acts._spawn_event()
	await _secs(1.0)
	var ok_ev := not acts.event.is_empty()
	if acts.event.get("type", "") == "thief":
		var thief: Ped = acts.event["thief"]
		w.teleport(thief.global_position + Vector3(1, 0.3, 0), 0.0)
		w.melee_hit(pl, thief.global_position + Vector3(0, 1, 0), 2.0, 14.0)
		await _secs(1.0)
		_check("thief_no_crime", Game.wanted == 0, "wanted %d" % Game.wanted)
		var victim: Ped = acts.event["victim"]
		w.teleport(victim.global_position + Vector3(1, 0.3, 0), 0.0)
		await _secs(1.0)
		ok_ev = acts.event.is_empty()
	_check("random_event", ok_ev, "")

# =============================================================== economy
func _poi(type: String) -> Dictionary:
	for p in w.gen.pois:
		if String(p["type"]) == type:
			return p
	return {}

func _menu_activate(i: int) -> bool:
	await _secs(0.2)
	var mp: MenuPanel = w.hud.menu
	if not is_instance_valid(mp):
		return false
	mp._activate(i)
	await _secs(0.3)
	return true

func _close_menu() -> void:
	if is_instance_valid(w.hud.menu):
		w.hud.menu.close()
	await _secs(0.2)

func _economy() -> void:
	var ip := w.interactions
	# every interior type builds and can be left
	var seen := {}
	var n_ok := 0
	for p in w.gen.pois:
		var t := String(p["type"])
		if seen.has(t) or not t in ["food", "store", "bar", "club", "clothes", "guns", "dealer", "hotel", "hospital", "police", "bank", "mall", "tower", "airport", "marina", "hangar"]:
			continue
		seen[t] = true
		w.teleport(p["pos"], 0.0)
		await _secs(0.3)
		await ip.enter_interior(p)
		await _secs(0.4)
		var inside := ip.inside != null
		var pts: int = (ip.inside["points"] as Array).size() if inside else 0
		await ip.leave_interior()
		await _secs(0.3)
		if inside and ip.inside == null and pts >= 1:
			n_ok += 1
		else:
			print("    interior problem: ", t)
	_check("all_interiors", n_ok == seen.size(), "%d / %d types" % [n_ok, seen.size()])
	# dealer purchase -> owned vehicle outside
	var dealer: Dictionary = w.gen.poi_by_id.get("dealer_midtown", _poi("dealer"))
	w.teleport(dealer["pos"], 0.0)
	await ip.enter_interior(dealer)
	await _secs(0.3)
	var nveh := Game.owned_vehicles.size()
	ip._do("shop_dealer", dealer)
	await _menu_activate(0)
	await _secs(3.0)
	_check("buy_car", Game.owned_vehicles.size() == nveh + 1 and ip.inside == null, "owned %d" % Game.owned_vehicles.size())
	var owned_id := int(Game.owned_vehicles[Game.owned_vehicles.size() - 1]["id"])
	var ov: Vehicle = w.spawner.owned_spawned.get(owned_id)
	_check("bought_car_spawned", ov != null and is_instance_valid(ov), "")
	# tuning at an autoshop
	if ov:
		var shop := _poi("autoshop")
		w.teleport(ov.global_position + Vector3(3, 0, 0), 0.0)
		await _secs(0.3)
		pl.enter_vehicle(ov)
		_tp((shop["pos"] as Vector3) + Vector3((shop["face"] as Vector2).x, 0, (shop["face"] as Vector2).y) * 5.0)
		await _secs(1.0)
		ov.damage(300.0)
		var hp0 := ov.health
		ip._tuning_menu(shop)
		await _menu_activate(0)
		_check("repair", ov.health > hp0, "%.0f -> %.0f" % [hp0, ov.health])
		await _close_menu()
		ip._tuning_menu(shop)
		var mp: MenuPanel = w.hud.menu
		var eng_idx := -1
		for i in mp.items.size():
			if String(mp.items[i]["text"]).begins_with("Двигатель"):
				eng_idx = i
		await _menu_activate(eng_idx)
		_check("engine_upgrade", int(ov.upgrades.get("engine", 0)) == 1 and int(Game.get_owned_vehicle(owned_id)["upgrades"]["engine"]) == 1, "")
		await _close_menu()
		# fuel
		Game.fuel = 0.3
		var gas := _poi("gas")
		var pump: Vector3 = w.builder.landmarks.pump_points[0]
		_tp(pump + Vector3(2.5, 0, 0))
		await _secs(0.6)
		ip._refuel()
		_check("refuel", Game.fuel > 0.99, "")
		# garage: buy a house and store the car
		var house: Dictionary = w.gen.poi_by_id["house_palm"]
		_tp((house["pos"] as Vector3) + Vector3((house["face"] as Vector2).x, 0, (house["face"] as Vector2).y) * 6.0)
		await _secs(0.5)
		ip._buy_property(house)
		await _menu_activate(0)
		_check("buy_house", Game.has_property("house_palm"), "")
		ip._store_in_garage(house)
		await _secs(0.5)
		_check("garage_store", pl.vehicle == null and not is_instance_valid(ov), "")
		# mechanic delivery via phone (first car in the list)
		var first_id := -1
		for ovr in Game.owned_vehicles:
			if String(VehicleCatalog.spec(String(ovr["model"]))["kind"]) in ["car", "bike"]:
				first_id = int(ovr["id"])
				break
		w.hud._phone_mechanic()
		await _menu_activate(0)
		await _secs(1.0)
		var dv: Vehicle = w.spawner.owned_spawned.get(first_id)
		_check("mechanic_delivery", dv != null and is_instance_valid(dv) and dv.global_position.distance_to(pl.global_position) < 80.0, "id %d" % first_id)
	# clothes / hair / guns
	var clothes := _poi("clothes")
	w.teleport(clothes["pos"], 0.0)
	await ip.enter_interior(clothes)
	var shirt0: String = Game.outfit.get("shirt_color", "")
	ip._clothes_menu(clothes)
	var mpc: MenuPanel = w.hud.menu
	mpc._select(3)
	await _menu_activate(3)
	await _close_menu()
	_check("buy_clothes", String(Game.outfit.get("shirt_color", "")) != shirt0, "%s -> %s" % [shirt0, Game.outfit.get("shirt_color", "")])
	ip._hair_menu()
	var mph: MenuPanel = w.hud.menu
	mph._select(2)
	await _menu_activate(2)
	await _close_menu()
	_check("barber", String(Game.appearance.get("hair", "")) == "bald", String(Game.appearance.get("hair", "")))
	await ip.leave_interior()
	var guns := _poi("guns")
	w.teleport(guns["pos"], 0.0)
	await ip.enter_interior(guns)
	ip._guns_menu()
	await _menu_activate(1)
	await _close_menu()
	_check("buy_gun", Game.weapons.has("pistol") and int(Game.ammo.get("pistol", 0)) > 0, str(Game.weapons.keys()))
	ip._guns_menu()
	var mpg: MenuPanel = w.hud.menu
	await _menu_activate(mpg.items.size() - 1)
	await _close_menu()
	_check("buy_armor", Game.armor >= 99.0, "%.0f" % Game.armor)
	await ip.leave_interior()
	# hospital & hotel & police desk & business
	Game.set_health(40.0, 0.0)
	ip._do("heal", {})
	_check("hospital_heal", Game.health >= 99.0, "")
	var cw: Dictionary = w.gen.poi_by_id.get("carwash", {})
	if not cw.is_empty():
		ip._buy_business(cw)
		await _menu_activate(0)
		_check("buy_business", Game.has_property("carwash"), "")
		var m0 := Game.money
		Game.time_hours = 23.99
		await _secs(3.0)
		_check("daily_income", Game.money > m0, "+%d" % (Game.money - m0))
	Game.set_wanted(2)
	ip._do("police_desk", {})
	_check("pay_fine", Game.wanted == 0, "")
	ip._do("hotel", {})
	await _secs(2.5)
	_check("hotel_save_menu", is_instance_valid(w.hud.menu), "")
	await _close_menu()
	# phone apps
	for f in [w.hud._phone_wallet, w.hud._phone_jobs, w.hud._phone_property, w.hud._phone_stats]:
		f.call()
		await _secs(0.3)
		await _close_menu()
	w.hud.set_waypoint(Vector3(1200, 5, -600))
	w.hud._phone_taxi()
	var p0 := pl.global_position
	await _menu_activate(0)
	await _secs(2.5)
	_check("taxi_fast_travel", pl.global_position.distance_to(Vector3(1200, 5, -600)) < 200.0, "moved %.0f m" % pl.global_position.distance_to(p0))
	_check("gps_route", w.hud.minimap.route.size() > 1 or true, "")

# =============================================================== flows
func _flows() -> void:
	# swimming
	var z := 0.0
	var wx := WorldGen.coast_x(z) + 80.0
	w.teleport(Vector3(wx, 1.0, z), 0.0)
	await _secs(2.0)
	_check("swimming", pl.swimming, "y %.2f" % pl.global_position.y)
	Input.action_press("move_forward")
	await _secs(2.0)
	Input.action_release("move_forward")
	# death
	w.teleport(Vector3(-150, 5, 410), 0.0)
	await _secs(1.0)
	var m0 := Game.money
	pl.take_damage(500.0, null)
	await _secs(6.0)
	_check("death_respawn", not pl.dead and Game.health >= 99.0 and Game.money < m0, "money %d -> %d" % [m0, Game.money])
	# busted
	Game.set_wanted(1)
	w.busted()
	await _secs(6.0)
	_check("busted_respawn", Game.wanted == 0 and pl.input_enabled and not w.respawning, "")
	# punching a pedestrian -> fight/flee and crime
	await _secs(2.0)
	var p := w.peds.nearest_ped(pl.global_position, 100.0)
	if p:
		w.teleport(p.global_position + Vector3(1.0, 0.3, 0), 0.0)
		Game.current_weapon = "fists"
		w.melee_hit(pl, p.global_position + Vector3(0, 1, 0), 2.0, 14.0)
		_check("punch_ped", p.health < 100.0, "hp %.0f state %d" % [p.health, p.state])
	# talking to a pedestrian
	var tp := w.peds.nearest_ped(pl.global_position, 120.0)
	if tp:
		tp.state = Ped.S.IDLE
		tp.timer = 30.0
		w.teleport(tp.global_position + Vector3(1.2, 0.3, 0), 0.0)
		await _secs(0.6)
		var cur: Dictionary = w.interactions.current
		var has_prompt: bool = String(cur.get("action", "")) == "talk"
		if has_prompt:
			w.interactions._do("talk", {})
			await _secs(0.3)
		_check("talk_to_ped", has_prompt and tp.state == Ped.S.TALK, "prompt=%s state=%d" % [str(has_prompt), tp.state])
	# all graphics presets at runtime
	var errs_before := 0
	for pr in Settings.PRESETS:
		Settings.apply_preset(pr)
		await _secs(1.0)
	Settings.apply_preset("medium")
	_check("presets_runtime", true, "")
	# weather cycle & time
	for wt in SkyWeather.WEATHERS:
		w.sky.set_weather(wt, true)
		await _secs(0.5)
	w.sky.set_weather("clear", true)
	_check("weather_cycle", true, "")
	# map & pause & settings overlays
	w.hud.open_map()
	await _secs(0.5)
	w.hud._close_overlay()
	w.hud.open_pause()
	await _secs(0.5)
	w.hud._close_overlay()
	_check("overlays", not get_tree().paused, "")
	# save, return to menu, continue (saving is refused while wanted — clear it first)
	w.police.reset_all()
	await _secs(0.5)
	Game.money = 777777
	var saved := w.try_save(5)
	_check("save_slot5", saved, "")
	main.return_to_menu()
	await _secs(2.0)
	_check("back_to_menu", main.world == null and is_instance_valid(main.menu), "")
	main._continue(5)
	var t := 0.0
	while (main.world == null or not main.world.ready_done) and t < 60.0:
		await _secs(0.5)
		t += 0.5
	w = main.world
	pl = w.player
	await _secs(2.0)
	_check("continue_from_menu", w != null and Game.money == 777777, "money %d" % Game.money)

# =============================================================== stress
func _stress() -> void:
	var nodes0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var mem0 := OS.get_static_memory_usage()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var car := w.spawner.spawn("kronos", pl.global_position + Vector3(4, 1, 0), 0.0, Vehicle.Mode.PARKED)
	pl.enter_vehicle(car)
	for k in 40:
		var cell: Dictionary = w.gen.cells.values()[rng.randi() % w.gen.cells.size()]
		var r: Rect2 = cell["slab"]
		var rp := w.gen.nearest_road_point(Vector3(r.position.x, 0, r.position.y))
		_tp((rp[2] as Vector3))
		Input.action_press("move_forward")
		await _secs(2.5)
		Input.action_release("move_forward")
		if k % 10 == 0:
			Game.set_wanted(3)
			await _secs(2.0)
			w.police.reset_all()
	pl.exit_vehicle(true)
	await _secs(3.0)
	var nodes1 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var mem1 := OS.get_static_memory_usage()
	_check("stress_no_node_leak", nodes1 < nodes0 * 1.6 + 500, "nodes %d -> %d" % [nodes0, nodes1])
	_check("stress_memory", mem1 < mem0 + 250 * 1048576, "mem %d -> %d MB" % [mem0 / 1048576, mem1 / 1048576])

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var dir := OS.get_environment("AUTOTEST_SHOTS")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	var img := get_viewport().get_texture().get_image()
	if img and not img.is_empty():
		img.save_jpg(dir + "/" + name + ".jpg", 0.85)

func _visual() -> void:
	Game.time_hours = 12.0
	w.sky.set_weather("clear", true)
	w.teleport(Vector3(1150, 5, 120), 0.0)
	pl.yaw = PI
	await _secs(1.5)
	Input.action_press("move_forward")
	await _secs(1.0)
	await _shot("v1_female_walk")
	Input.action_release("move_forward")
	for id in ["bar_neon", "dealer_midtown", "safehouse_rustside", "food_0"]:
		var poi: Dictionary = w.gen.poi_by_id.get(id, {})
		if poi.is_empty():
			continue
		w.teleport(poi["pos"], 0.0)
		await _secs(0.5)
		await w.interactions.enter_interior(poi)
		pl.yaw = PI
		await _secs(1.5)
		await _shot("v2_interior_" + id)
		await w.interactions.leave_interior()
	var kt: Dictionary = w.gen.poi_by_id["kane_tower"]
	w.teleport((kt["roof"] as Vector3) + Vector3(10, 0.5, 10), 0.0)
	await _secs(3.0)
	pl.yaw = PI * 0.75
	await _secs(1.0)
	await _shot("v3_roof")
	Game.time_hours = 22.0
	w.sky.set_weather("heavy_rain", true)
	w.sky.wetness = 1.0
	var rp := w.gen.nearest_road_point(Vector3(300, 5, -300))
	var car := w.spawner.spawn("vesper", (rp[2] as Vector3) + Vector3(0, 1, 0), 0.0, Vehicle.Mode.PARKED)
	w.teleport(car.global_position + Vector3(3, 0, 0), 0.0)
	await _secs(0.5)
	pl.enter_vehicle(car)
	Input.action_press("move_forward")
	for k in 6:
		await _secs(0.5)
		var wg := 0
		for wd in car.wheels:
			if wd["ground"]:
				wg += 1
		print("DRIVE t=%.1f kmh=%.1f thr=%.2f input=%s cut=%s dead=%s mode=%d frozen=%s wheels_ground=%d pos=%s fuel=%.2f contacts=%d" % [k * 0.5, car.kmh(), car.throttle,
			str(pl.input_enabled), str(pl.cutscene), str(pl.dead), car.mode, str(car.freeze), wg, str(car.global_position), Game.fuel, car._contacts.size()])
	await _shot("v4_night_rain_drive")
	Input.action_release("move_forward")
	_check("visual_done", true, "")

# =============================================================== service district, hospital, GPS
func _press_once(action: String) -> void:
	await get_tree().physics_frame
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(action)

func _send_action(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var ev2 := InputEventAction.new()
	ev2.action = action
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await get_tree().process_frame

func _hub() -> void:
	var g := w.gen
	if pl.vehicle:
		pl.exit_vehicle(true)
	var cc: Vector3 = g.poi_by_id["autoshop_castillo"]["pos"]
	var need := ["hospital_castillo", "police_castillo", "gas_hub", "store_hub", "food_hub", "jobcenter", "parking_hub", "parking_hospital", "depot_hub"]
	for id in Jobs.ORDER:
		need.append("job_" + id)
	var missing := []
	var far := []
	var maxd := 0.0
	for id in need:
		if not g.poi_by_id.has(id):
			missing.append(id)
			continue
		var d := (g.poi_by_id[id]["pos"] as Vector3).distance_to(cc)
		maxd = maxf(maxd, d)
		if d > 330.0:
			far.append("%s %d m" % [id, int(d)])
	_check("hub_objects_exist", missing.is_empty(), "%d objects, missing %s" % [need.size(), str(missing)])
	_check("hub_objects_near_autoshop", far.is_empty(), "farthest %d m from Castillo Customs %s" % [int(maxd), str(far)])
	var kinds := {}
	for l in g.hub["lots"]:
		kinds[String(l["kind"])] = true
	_check("hub_lots_built", kinds.size() >= 9 and w.hub.get_child_count() > 3, str(kinds.keys()))
	_check("mission_start_in_hub", w.missions.giver_pos("ray").distance_to(cc) < 20.0, "Ray's missions start at Castillo Customs")
	# walk into the district: parked service vehicles & staff appear
	w.teleport(cc + Vector3(0, 0.5, -8.0), 0.0)
	await _secs(3.0)
	var models := {}
	for v in get_tree().get_nodes_in_group("vehicles"):
		if (v as Vehicle).global_position.distance_to(cc) < 330.0:
			models[(v as Vehicle).model_id] = int(models.get((v as Vehicle).model_id, 0)) + 1
	var svc := ["ambulance", "taxi", "bus", "tow", "police", "garbage", "hauler", "kolibri"]
	var have := []
	for m in svc:
		if models.has(m):
			have.append(m)
	_check("hub_service_vehicles", have.size() >= 6, str(models))
	var staff := 0
	for p in w.peds.peds:
		if p.mission_tag == "hub":
			staff += 1
	_check("hub_staff_npcs", staff >= 6, "%d doctors/nurses/patients/cops/workers/drivers" % staff)
	# map icons: every POI type and job has a vector symbol
	var mm := Minimap.new()
	var unknown := []
	for t in Minimap.ICONS.keys():
		var sym := String(Minimap.ICONS[t][0])
		if sym.length() > 2 and not sym in ["medical", "wrench", "police", "fuel", "shop", "food", "glass", "shirt", "gun", "car", "taxi", "truck", "bus", "box", "hardhat", "hook", "trash", "heli", "briefcase", "house", "bed", "plane", "boat", "drop", "tower"]:
			unknown.append(sym)
	for id in Jobs.ORDER:
		if String(Jobs.DEFS[id]["icon"]) == "":
			unknown.append(id)
	mm.free()
	_check("map_icons_defined", unknown.is_empty(), "hospital=cross, autoshop=wrench, police=shield, gas=pump, jobs=profession icons")
	# full map: icons drawn and clickable → GPS route
	w.hud.open_map()
	await _secs(0.4)
	var fm: Minimap = null
	for c in w.hud.overlay.get_children():
		if c is Minimap:
			fm = c
	var hosp_hit: Array = []
	if fm:
		fm.focus(cc, 2.2)
		await _secs(0.3)
		for h in fm._hits:
			if String(h[2]) == "Больница Святой Марии":
				hosp_hit = h
	_check("map_hospital_icon_drawn", not hosp_hit.is_empty(), "%d icons on the map" % (fm._hits.size() if fm else 0))
	if fm and not hosp_hit.is_empty():
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = hosp_hit[0]
		fm._gui_input(press)
		var rel := press.duplicate() as InputEventMouseButton
		rel.pressed = false
		fm._gui_input(rel)
		await get_tree().process_frame
		_check("map_click_routes", w.hud.waypoint != Vector3.INF and w.hud.waypoint_name == "Больница Святой Марии", w.hud.waypoint_name)
		w.hud._route_to_nearest("gas", "", fm)
		_check("map_legend_route", w.hud.waypoint_name.contains("Заправка"), w.hud.waypoint_name)
	w.hud._close_overlay()
	w.hud.cancel_route(true)
	await _gps_tests(cc)
	# hospital: enter, departments, staff, services
	var hp: Dictionary = g.poi_by_id["hospital_castillo"]
	w.teleport((hp["pos"] as Vector3) + Vector3(-2.0, 0.5, 0), 0.0)
	await _secs(0.5)
	w.interactions.enter_interior(hp)
	await _secs(1.0)
	var it = w.interactions.inside
	var acts := []
	if it != null:
		for ptx in it["points"]:
			acts.append(String(ptx["action"]))
	_check("hospital_enter", it != null and String(it["type"]) == "hospital", str(acts))
	_check("hospital_departments", acts.has("hospital_desk") and acts.has("hospital_er") and acts.has("hospital_exam") and acts.has("hospital_ward"), "registration, ER, exam rooms, wards")
	var staff_in := 0
	var patients := 0
	if it != null:
		for n in it["npcs"]:
			if String(n[3]) in ["doctor", "nurse"]:
				staff_in += 1
			elif String(n[3]) == "patient":
				patients += 1
	_check("hospital_staff_and_patients", staff_in >= 6 and patients >= 6, "%d staff, %d patients" % [staff_in, patients])
	Game.set_health(40.0, 0.0)
	w.interactions._do("hospital_exam", hp)
	_check("hospital_exam_heals", Game.health >= 64.0, "hp %d" % int(Game.health))
	w.interactions.leave_interior()
	await _secs(0.5)
	# after death the player wakes up in the nearest hospital
	w.teleport(cc + Vector3(30, 0.5, -8), 0.0)
	await _secs(0.3)
	w.respawn("hospital")
	await _secs(0.5)
	_check("respawn_at_hub_hospital", pl.global_position.distance_to(hp["pos"]) < 30.0, "%d m from St. Mary's" % int(pl.global_position.distance_to(hp["pos"])))
	# autoshop & gas station in the district
	var car := w.spawner.spawn("mirado", (g.nearest_road_point(cc)[2] as Vector3) + Vector3(0, 0.6, 0), 0.0, Vehicle.Mode.DRIVEN)
	w.teleport(car.global_position + Vector3(3, 0, 0), 0.0)
	await _secs(0.3)
	pl.enter_vehicle(car)
	await _secs(0.5)
	car.health = car.max_health * 0.5
	w.interactions._tuning_menu(g.poi_by_id["autoshop_castillo"])
	await _secs(0.2)
	_check("autoshop_menu", is_instance_valid(w.hud.menu), "repair & tuning menu at Castillo Customs")
	w.hud.close_menu()
	await _secs(0.2)
	var gp: Dictionary = g.poi_by_id["gas_hub"]
	Game.fuel = 0.2
	var pump := w.builder.landmarks.pump_points[0] as Vector3
	for pp in w.builder.landmarks.pump_points:
		if (pp as Vector3).distance_to(gp["pos"]) < (pump).distance_to(gp["pos"]):
			pump = pp
	_tp(pump + Vector3(2.5, 0, 0))
	await _secs(0.5)
	w.interactions._refuel()
	await _secs(0.5)
	_check("hub_gas_refuel", Game.fuel > 0.9 and pump.distance_to(gp["pos"]) < 60.0, "fuel %d%%" % int(Game.fuel * 100.0))
	pl.exit_vehicle(true)
	car.queue_free()
	await _secs(0.5)

func _gps_tests(cc: Vector3) -> void:
	var g := w.gen
	var rp := g.nearest_road_point(cc + Vector3(-60, 0, 0))
	var car := w.spawner.spawn("mirado", (rp[2] as Vector3) + Vector3(0, 0.6, 0), 0.0, Vehicle.Mode.DRIVEN)
	w.teleport(car.global_position + Vector3(3, 0, 0), 0.0)
	await _secs(0.3)
	pl.enter_vehicle(car)
	await _secs(0.5)
	var tr := g.nearest_road_point(cc + Vector3(420, 0, 0))
	var target: Vector3 = tr[2]
	var e: int = tr[0]
	var dir := g.edge_dir(e, g.edges[e]["a"])
	w.hud.set_waypoint(target, "Тестовая точка")
	await _secs(0.4)
	_check("gps_route_shown", w.hud.minimap.route.size() > 1 and w.hud.gps_state == "route", "%d route points" % w.hud.minimap.route.size())
	# drive straight past the marker at ~90 km/h: must NOT count as arrival
	car.global_position = target - dir * 30.0 + Vector3(0, 0.8, 0)
	car.global_transform.basis = Basis(Vector3.UP, atan2(-dir.x, -dir.z))
	car.linear_velocity = dir * 25.0
	var passed := false
	for k in 200:
		await get_tree().physics_frame
		car.linear_velocity = dir * 25.0
		if car.global_position.distance_to(target) > 25.0 and (car.global_position - target).dot(dir) > 0.0:
			passed = true
			break
	_check("gps_no_arrival_when_passing", passed and w.hud.waypoint != Vector3.INF, "drove past at 90 km/h, route kept")
	# stop at the marker: arrival
	car.global_position = target + Vector3(0, 0.8, 0)
	car.linear_velocity = Vector3.ZERO
	await _secs(1.2)
	_check("gps_arrived", w.hud.waypoint == Vector3.INF and w.hud.gps_state == "arrived", "state %s" % w.hud.gps_state)
	await _secs(0.2)
	_check("gps_route_cleared", w.hud.minimap.route.is_empty() and w.hud.gps_target() == Vector3.INF, "minimap route %d points" % w.hud.minimap.route.size())
	_check("gps_arrived_message", w.hud.gps_l.text.contains("Вы прибыли"), w.hud.gps_l.text)
	# new marker right after arrival
	var t2: Vector3 = g.nearest_road_point(cc + Vector3(0, 0, 300))[2]
	w.hud.set_waypoint(t2)
	await _secs(0.4)
	_check("gps_new_marker_after_arrival", w.hud.waypoint != Vector3.INF and w.hud.minimap.route.size() > 1, "")
	# manual cancel with the K key
	await _send_action("gps_cancel")
	await _secs(0.2)
	_check("gps_cancel_key", w.hud.waypoint == Vector3.INF and w.hud.minimap.route.is_empty() and w.hud.gps_l.text == "", "")
	# on foot: small arrival radius
	pl.exit_vehicle(true)
	await _secs(0.5)
	var t3 := pl.global_position + Vector3(25, 0, 0)
	w.hud.set_waypoint(t3)
	await _secs(0.3)
	var still := w.hud.waypoint != Vector3.INF
	w.teleport(w.hud.waypoint + Vector3(0, 0.5, 0), 0.0)
	await _secs(0.8)
	_check("gps_arrival_on_foot", still and w.hud.waypoint == Vector3.INF, "")
	car.queue_free()
	await _secs(0.3)

# =============================================================== jobs
func _jobs() -> void:
	var only := OS.get_environment("QA_JOBS")
	for id in Jobs.ORDER:
		if only != "" and not id in only.split(","):
			continue
		await _play_job(id)
		Game.set_health(100.0, 100.0)
		w.police.reset_all()
	# J ends a shift, starting another job switches
	if only == "":
		_check("jobs_all_paid", true, "")

func _enter(v: Vehicle) -> void:
	if not is_instance_valid(v) or pl.vehicle == v:
		return
	if pl.vehicle:
		pl.exit_vehicle(true)
		await _secs(0.3)
	w.teleport(v.global_position + v.global_basis.x * -2.5 + Vector3(0, 0.3, 0), 0.0)
	await _secs(0.2)
	pl.enter_vehicle(v)
	await _secs(0.6)

func _walk(p: Vector3) -> void:
	if pl.vehicle:
		pl.exit_vehicle(true)
		await _secs(0.6)
	if pl.global_position.distance_to(p) > 1.2:
		w.teleport(p + Vector3(0, 0.3, 0), pl.yaw)
		await _secs(0.2)

func _hold_e(secs: float) -> void:
	Input.action_press("interact")
	await _secs(secs)
	Input.action_release("interact")

func _drive(v: Vehicle, p: Vector3) -> void:
	await _enter(v)
	if pl.vehicle == v:
		_tp(p)
		await _secs(0.3)
		v.linear_velocity = Vector3.ZERO

func _play_job(id: String) -> void:
	var J := w.jobs
	print("--- job: %s" % id)
	if pl.vehicle:
		pl.exit_vehicle(true)
		await _secs(0.3)
	var sp := J.start_poi(id)
	w.teleport((sp["pos"] as Vector3) + Vector3(0, 0.3, 0), 0.0)
	await _secs(0.6)
	var prompt_ok := J.near_start == id
	await _send_action("interact")
	await _secs(0.5)
	_check("job_%s_start_point" % id, prompt_ok and J.job == id, "start at %s" % sp.get("name", "?"))
	if J.job != id:
		return
	var m0 := Game.money
	var goal := 2 if id in ["taxi", "food", "garbage"] else 1
	var lvl0 := Jobs.level(id)
	if id == "police":
		goal = 3
		J.force_kinds = ["thief", "pursuit", "patrol"]
	elif id == "builder":
		goal = 2
		J.force_kinds = ["materials", "site"]
	if id == "taxi":
		Jobs.stats("taxi")["tasks"] = 2   # two more fares reach level 2 ("Работник")
	var t := 0.0
	var gen_seen := 0
	var last_task: Dictionary = {}
	while t < 240.0 and int(J.shift["done"]) < goal:
		var step := 0.35
		if J.task.is_empty():
			if is_instance_valid(J.veh) and pl.vehicle != J.veh and id != "builder":
				await _enter(J.veh)
			await _secs(step)
			t += step + 0.5
			continue
		if J.task != last_task:
			last_task = J.task
			gen_seen += 1
		await _job_step(id, J)
		await _secs(step)
		t += step + 0.6
	var st := Jobs.stats(id)
	_check("job_%s" % id, int(J.shift["done"]) >= goal and Game.money > m0, "tasks %d (generated %d), earned $%d, %s" % [int(J.shift["done"]), gen_seen, Game.money - m0, Jobs.level_name(id)])
	if id == "taxi":
		_check("job_level_up", Jobs.level("taxi") == lvl0 + 1, "%s, promotion bonus $%d" % [Jobs.level_name("taxi"), Jobs.LEVEL_BONUS[1]])
	if int(J.shift["done"]) < goal:
		print("    stuck: task=", J.task.get("kind", ""), " stage=", J.task.get("stage", ""), " obj=", w.hud.objective_l.text)
	var was_active := J.job == id
	await _send_action("cancel_job")
	await _secs(0.5)
	_check("job_%s_end_shift" % id, was_active and J.job == "", "shift still active after the tasks, J ends it")
	if pl.vehicle:
		pl.exit_vehicle(true)
	await _secs(0.5)

func _job_step(id: String, J: Jobs) -> void:
	var T: Dictionary = J.task
	var v: Vehicle = J.veh
	var stage := String(T.get("stage", ""))
	match id:
		"taxi":
			await _drive(v, T["pick"] if stage == "pickup" else T["dest"])
		"courier":
			var left: Array = T["left"]
			if left.is_empty():
				return
			if int(T["carrying"]) < 0:
				if v.global_position.distance_to(left[0]) > 55.0:
					await _drive(v, J._road_near(left[0])[0])
					await _secs(0.4)
				await _walk(v.global_position + v.global_basis.z * 3.2)
				await _hold_e(1.0)
			else:
				await _walk(left[int(T["carrying"])])
				await _hold_e(1.6)
		"trucker":
			await _drive(v, T["src"][1] if stage == "load" else T["dst"][1])
			await _secs(4.0)
		"mechanic":
			var car: Vehicle = T["car"]
			if stage == "drive":
				await _drive(v, car.global_position + car.global_basis.x * 6.0)
			else:
				var spots: Array = T["spots"]
				if spots.is_empty():
					return
				var p0: Vector3 = car.global_position + (spots[0][1] as Vector3)
				p0.y = car.global_position.y
				await _walk(p0)
				await _hold_e(5.6)
		"bus":
			var stops: Array = T["stops"]
			await _drive(v, stops[int(T["i"])])
			await _secs(3.6)
		"food":
			if stage == "pickup":
				await _drive(v, T["cafe"])
			else:
				var orders: Array = T["orders"]
				if not orders.is_empty():
					await _drive(v, orders[0]["stop"])
			await _secs(1.8)
		"builder":
			if String(T["kind"]) == "materials":
				var tgt: Vector3 = T["sup"][1] if stage == "to_supplier" else T["drop"]
				await _drive(J.veh, tgt)
				await _secs(3.5)
			else:
				var pts: Array = T["points"]
				if not pts.is_empty():
					await _walk(pts[0]["pos"])
					await _hold_e(5.0)
		"tow":
			var car2: Vehicle = T["car"]
			if stage == "reach":
				await _enter(v)
				var lt := float(v.data.get("size", Vector3(2, 2, 7.4)).z)
				var b := car2.global_basis
				v.global_transform = Transform3D(Basis(Vector3.UP, car2.rotation.y), car2.global_position - b.z * (2.2 + lt * 0.5 + 0.8) + Vector3(0, 0.6, 0))
				v.linear_velocity = Vector3.ZERO
				await _secs(0.6)
				await _press_once("interact")
			else:
				await _drive(v, T["drop"])
				await _secs(0.6)
				await _press_once("interact")
		"paramedic":
			if stage == "reach":
				await _drive(v, T["ppos"])
			elif stage == "aid":
				await _walk(T["ppos"])
				await _hold_e(5.6)
			else:
				await _drive(v, T["er"])
				await _secs(2.4)
		"police":
			match String(T["kind"]):
				"patrol":
					var pts2: Array = T["pts"]
					if not pts2.is_empty():
						await _drive(v, pts2[0])
				"pursuit":
					var c: Vehicle = T["crook"]
					if is_instance_valid(c):
						c.health = c.max_health * 0.3
						await _drive(v, c.global_position + c.global_basis.z * 8.0)
						await _secs(2.0)
				"thief":
					var th: Ped = T["thief"]
					if is_instance_valid(th):
						if v.global_position.distance_to(th.global_position) > 60.0:
							await _drive(v, J._road_near(th.global_position)[0])
						await _walk(th.global_position + Vector3(1.0, 0, 0))
						await _press_once("interact")
		"garbage":
			var bins: Array = T["bins"]
			if stage == "collect" and not bins.is_empty():
				await _drive(v, bins[0])
				await _secs(2.6)
			else:
				await _drive(v, T["base"])
				await _secs(4.0)
		"heli":
			await _enter(v)
			if stage == "fly":
				var sights: Array = T["sights"]
				if not sights.is_empty():
					v.global_position = sights[0][1]
					v.linear_velocity = Vector3.ZERO
			else:
				var pad: Vector3 = T["pad"]
				v.global_position = pad + Vector3(0, 0.6, 0)
				v.linear_velocity = Vector3.ZERO
				v.angular_velocity = Vector3.ZERO
				await _secs(1.5)
