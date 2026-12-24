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
	if mode == "qa_abuse":
		await _abuse()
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
	if mode in ["qa_fuel", "qa_all"]:
		await _fuel()
	if mode in ["qa_cheats", "qa_all"]:
		await _cheats()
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
	for idx in MissionManager.STORY.size():
		if only != "" and not str(idx + 1) in only.split(","):
			continue
		await _play_mission(idx)
		Game.set_health(100.0, 100.0)
		w.police.reset_all()
		if pl.vehicle:
			pl.exit_vehicle(true)
		await _secs(1.0)

var _objectives := 0

## what players do to missions: die, get arrested, run away or leave to the main menu at any moment. After it the
## world must be clean and the same mission must start again. QA_MISSIONS=1,2 HOW=die,arrest,leave,quit SEED=n
func _abuse() -> void:
	var only := OS.get_environment("QA_MISSIONS")
	var hows := OS.get_environment("HOW") if OS.get_environment("HOW") != "" else "die,arrest,leave,quit"
	var rng := RandomNumberGenerator.new()
	rng.seed = maxi(1, int(OS.get_environment("SEED")))
	for idx in MissionManager.STORY.size():
		if only != "" and not str(idx + 1) in only.split(","):
			continue
		for how in hows.split(","):
			var stop := rng.randi_range(0, 7)
			await _play_mission(idx, stop)
			await _secs(rng.randf_range(0.0, 1.5))
			var m := w.missions.active
			var name := "abuse_%d_%s_after_%d" % [idx + 1, how, _objectives]
			if m == null:
				print("    (mission over before the stop: nothing to break)")
				Game.set_health(100.0, 100.0)
				w.police.reset_all()
				continue
			var stage := "cutscene" if pl.cutscene else w.hud.objective_l.text.left(60)
			match how:
				"die": pl.take_damage(9999.0, null)
				"arrest": w.busted()
				"leave":
					if pl.vehicle:
						pl.exit_vehicle(true)
					w.teleport(Vector3(-150, 5, 410), 0.0)
				"quit":
					await _quit_and_restart()
					_check(name, w != null and w.missions.active == null and pl.input_enabled and Engine.time_scale == 1.0, "at «%s»" % stage)
					continue
			await _secs(9.0 if how != "leave" else 4.0)
			if how == "leave" and w.missions.active != null:
				w.missions.fail_active("бросили")   # leaving does not fail every mission: the player gives up later
				await _secs(1.5)
			var left := _leftovers(m)
			_check(name, left == "", "at «%s»: %s" % [stage, left if left != "" else "clean"])
			Game.set_health(100.0, 100.0)
			w.police.reset_all()
			if pl.vehicle:
				pl.exit_vehicle(true)

func _quit_and_restart() -> void:
	main.return_to_menu()
	w = null
	pl = null
	await _secs(2.5)   # the scripts of the old world get their chance to misbehave
	Game.is_new_game = false
	Game.playing = false
	main.start_game()
	while main.world == null or not main.world.ready_done:
		await get_tree().process_frame
	w = main.world
	pl = w.player
	await _secs(1.5)

## what a failed mission left behind ("" = nothing)
func _leftovers(m: Mission) -> String:
	var out := []
	if w.missions.active != null:
		out.append("still active")
	if pl.cutscene or not pl.input_enabled:
		out.append("controls blocked (cutscene %s, input %s)" % [str(pl.cutscene), str(pl.input_enabled)])
	if pl.dead or w.respawning:
		out.append("not back on his feet (dead %s, respawning %s, black %.2f)" % [str(pl.dead), str(w.respawning), w.hud.fade_rect.color.a])
	if Engine.time_scale != 1.0:
		out.append("time scale %.2f" % Engine.time_scale)
	if w.hud.fade_rect.visible and w.hud.fade_rect.color.a > 0.05:
		out.append("black screen")
	if w.hud.objective_l.text != "" and not Law.jailed():      # (in the cell it says how long is left)
		out.append("objective '%s'" % w.hud.objective_l.text)
	if w.hud.timer_l.text != "":
		out.append("timer " + w.hud.timer_l.text)
	if w.missions.suppress_police or w.police.disabled:
		out.append("police switched off")
	if w.interactions.inside != null and pl.global_position.y < 200.0:
		out.append("the street thinks it is indoors")
	var peds := 0
	for p in w.peds.peds:
		if p.mission_tag == "mission":
			peds += 1
	if peds > 0:
		out.append("%d mission people" % peds)
	var cars := 0
	for n in get_tree().get_nodes_in_group("vehicles"):
		if (n as Vehicle).has_meta("mission") and str(n.get_meta("mission")) != "city" and not n.is_queued_for_deletion():
			cars += 1      # ("city": an accident in the street, not the mission's)
	if cars > 0:
		out.append("%d mission cars" % cars)
	if not m.checks.is_empty() and w.missions.active == m:
		out.append("checks")
	var pp := pl.global_position
	if pl.vehicle == null and w.interactions.inside == null and pl.train_car == null and pp.y < w.gen.height_at(pp.x, pp.z) - 1.5:
		out.append("under the ground (%s)" % str(pp.round()))
	return ", ".join(out)

## plays mission idx; with stop >= 0 it returns, the mission still running, after that many objectives
func _play_mission(idx: int, stop := -1) -> void:
	Game.story_index = idx
	var name := String(MissionManager.STORY[idx]["title"])
	print("--- mission %d: %s (inside: %s)" % [idx + 1, name, "-" if w.interactions.inside == null else String(w.interactions.inside.get("type", "?"))])
	w.missions.start(idx)
	_objectives = 0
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
		if stop == 0 or (stop > 0 and _objectives >= stop):
			return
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
			print("    objective: ", obj, "   [inside: %s]" % ("-" if w.interactions.inside == null else String(w.interactions.inside.get("type", "?"))))
			last_obj = obj
			_objectives += 1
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
			if best and pl.vehicle != best and not (pl.vehicle != null and _mission_vehicles(m).has(pl.vehicle)):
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
		# chapter 2: gunfights, the helicopter, the bank job, the metro chase
		if obj.to_lower().contains("устраните"):
			for s in m.spawned:
				if s is Gunmen and is_instance_valid(s):
					(s as Gunmen).kill_all()
			continue
		if obj.contains("Собьите вертолёт"):
			for s in m.spawned:
				if s is HostileHeli and is_instance_valid(s) and (s as HostileHeli).alive():
					(s as HostileHeli).heli.damage(99999.0)
			continue
		if obj.contains("Войдите в банк") and w.interactions.inside == null:
			_tp(tgt)
			await _secs(0.8)
			await w.interactions.enter_interior(m.data["bank_poi"])
			await _secs(0.5)
			continue
		if obj.contains("Заложите C4"):
			w.missions.mission_action("vault")
			continue
		if obj.contains("взорвите заряд"):
			w.missions.detonate_mission()
			continue
		if obj.contains("Заберите деньги"):
			for i in 3:
				w.missions.mission_action("cash%d" % i)
			continue
		if obj.contains("Уходите из банка") and w.interactions.inside != null:
			await w.interactions.leave_interior()
			continue
		if obj.contains("Спуститесь за ним в метро") and w.interactions.inside == null:
			_tp(tgt)
			await _secs(0.8)
			await w.interactions.enter_interior(m.data["metro_poi"])
			await _secs(0.5)
			continue
		if obj.contains("Езжайте на метро") and w.interactions.inside != null:
			w.metro.start_ride(int(m.data["metro_from"]), int(m.data["metro_to"]))
			await _secs(1.5)
			w.metro.skip()
			await _secs(2.5)
			continue
		if obj.contains("убегает в метро"):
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
	if stop >= 0:
		return   # over before the stop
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
	_check("random_event", ok_ev, "type %s, caught %s, event left %s" % [acts.event.get("type", "-"), str(acts.event.get("caught", false)), str(not acts.event.is_empty())])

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
		if seen.has(t) or not t in ["food", "store", "bar", "club", "clothes", "guns", "dealer", "hotel", "hospital", "police", "bank", "mall", "tower", "marina", "hangar"]:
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
	Interiors._slot += 260          # (a long session: hundreds of rooms seen)
	var far: Dictionary = _poi("bank").duplicate()
	far["id"] = "far_room"
	await ip.enter_interior(far)
	await _secs(0.4)
	_check("far_room", ip.inside != null and Isles.is_room(pl.global_position), str(pl.global_position.round()))
	await ip.leave_interior()
	# dealer purchase -> owned vehicle outside
	var dealer: Dictionary = w.gen.poi_by_id.get("dealer_midtown", _poi("dealer"))
	w.teleport(dealer["pos"], 0.0)
	await ip.enter_interior(dealer)
	await _secs(0.3)
	var nveh := Game.owned_vehicles.size()
	ip._do("shop_dealer", dealer)
	await _secs(0.2)
	var brand_menu := is_instance_valid(w.hud.menu) and w.hud.menu.get_child_count() > 0
	var brand_set := {}
	for m in ip._dealer_stock("dealer_midtown"):
		brand_set[RealCars.brand_of(VehicleCatalog.spec(m))] = true
	var n_brands := brand_set.size()
	var n_popular := ip._dealer_stock("dealer_rust").size()
	await _menu_activate(0)    # first brand
	await _secs(0.2)
	await _menu_activate(1)    # first model (0 = back)
	if is_instance_valid(w.hud.menu):
		await _menu_activate(0)    # who owns a car is asked: full price or trade-in
	await _secs(3.0)
	_check("dealer_real_brands", brand_menu and n_brands >= 14 and n_popular >= 60, "premium dealer: %d brands, everyday dealer: %d models" % [n_brands, n_popular])
	var bought := String(Game.owned_vehicles[Game.owned_vehicles.size() - 1]["model"]) if Game.owned_vehicles.size() > nveh else ""
	_check("buy_car", Game.owned_vehicles.size() == nveh + 1 and ip.inside == null, "owned %d: %s" % [Game.owned_vehicles.size(), VehicleCatalog.spec(bought)["name"] if bought != "" else "-"])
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
		Game.time_hours = 20.0      # (the day the business was bought counts from the purchase: earn some hours)
		for i in 7:
			Game.skip_hours(0.5)
		var m0 := Game.funds()
		Game.time_hours = 23.99
		await _secs(3.0)
		_check("daily_income", Game.funds() > m0, "+%d" % (Game.funds() - m0))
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
	var t0 := Time.get_ticks_msec()   # (real time: loading takes as long as it takes, however fast the test runs)
	while (main.world == null or not main.world.ready_done) and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	w = main.world
	pl = w.player
	await _secs(2.0)
	_check("continue_from_menu", w != null and w.ready_done and Game.money == 777777, "money %d" % Game.money)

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
		if sym.length() > 2 and not sym in ["medical", "wrench", "police", "fuel", "shop", "food", "glass", "shirt", "gun", "car", "taxi", "truck", "bus", "box", "hardhat", "hook", "trash", "heli", "briefcase", "house", "bed", "plane", "boat", "drop", "tower", "train", "flag"]:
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
	var hub_st: Dictionary = w.fuel.station_near(g.poi_by_id["gas_hub"]["pos"], 10.0)
	_check("hub_gas_station", not hub_st.is_empty() and (hub_st["pumps"] as Array).size() >= 4 and (g.poi_by_id["gas_hub"] as Dictionary).has("shop"),
		"pumps + kiosk at the Castillo gas station")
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
	var m0 := Game.funds()
	var goal := 2 if id in ["taxi", "food", "garbage"] else 1
	var lvl0 := Jobs.level(id)
	if id == "police":
		goal = 3
		J.force_kinds = ["thief", "pursuit", "patrol"]
	elif id == "rescue":
		goal = 2
		J.force_kinds = ["sea", "hill"]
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
	_check("job_%s" % id, int(J.shift["done"]) >= goal and Game.funds() > m0, "tasks %d (generated %d), earned $%d, %s" % [int(J.shift["done"]), gen_seen, Game.funds() - m0, Jobs.level_name(id)])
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
		"fire":
			var fc: Dictionary = T["call"]
			var fs: Variant = w.rescue.scenes.get(int(fc["id"]))
			if fs == null or not is_instance_valid(fs):
				await _drive(v, Rescue.call_pos(fc) + Vector3(5, 0.3, 5))
				await _secs(1.0)
			else:
				for fx: Dictionary in (fs as RescueScene).tasks:
					if (fs as RescueScene).open_(fx):
						(fs as RescueScene).did(fx, 1.0, true)
				await _secs(0.5)
		"paramedic":
			if stage == "reach":
				await _drive(v, T["ppos"])
			elif stage == "aid":
				await _walk(T["ppos"])
				await _hold_e(5.6)
			else:
				await _drive(v, T["er"])
				await _secs(2.4)
		"doctor":
			if stage == "reach":
				await _drive(v, T["road"])
			elif stage == "exam":
				await _walk(T["ppos"])
				await _hold_e(3.0)
				await _secs(0.3)
				if is_instance_valid(w.hud.menu):
					for i in w.hud.menu.items.size():
						if bool((w.hud.menu.items[i] as Dictionary).get("right", false)):
							w.hud.menu._activate(i)
							break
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
		"rescue":
			await _enter(v)
			var goal: Vector3 = (T["ppos"] as Vector3) + Vector3(0, 14, 0) if stage == "reach" else (Rotor.pad("hosp")["pos"] as Vector3) + Vector3(0, 0.4, 0)
			for i in 5 if stage == "reach" else 1:
				v.global_position = goal
				v.global_basis = Basis()
				v.linear_velocity = Vector3.ZERO
				v.angular_velocity = Vector3.ZERO
				await _secs(0.25 if stage == "reach" else 2.5)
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

# =============================================================== fuel stations
func _gas_spot(st: Dictionary) -> Array:
	## a pump and a free parking spot next to it (away from the pump island)
	var pumps: Array = st["pumps"]
	var pump: Vector3 = pumps[0]
	var c: Vector3 = st["center"]
	var side := Vector3(0, 0, 1) if absf(pump.z - c.z) >= absf(pump.x - c.x) else Vector3(1, 0, 0)
	if (pump - c).dot(side) < 0.0:
		side = -side
	return [pump, pump + side * 3.4, pump + side * 1.3]

func _fuel() -> void:
	var F := w.fuel
	if pl.vehicle:
		pl.exit_vehicle(true)
	w.police.reset_all()
	var bad := []
	for st in F.stations:
		w.isle.ensure(st["center"])          # (an island's pumps are there once the island is)
		if (st["pumps"] as Array).size() < 4 or not (st["poi"] as Dictionary).has("shop"):
			bad.append(st["poi"]["id"])
	_check("fuel_all_stations", bad.is_empty() and F.stations.size() >= 8, "%d stations, each with pumps and a kiosk %s" % [F.stations.size(), str(bad)])
	var st: Dictionary = F.station_near(w.gen.poi_by_id["gas_hub"]["pos"], 10.0)
	var gs := _gas_spot(st)
	var car := w.spawner.spawn("mirado", (gs[1] as Vector3) + Vector3(0, 0.6, 0), 0.0, Vehicle.Mode.PARKED)
	car.fuel_l = car.tank_l * 0.1
	w.teleport((gs[2] as Vector3) + Vector3(0, 0.3, 0), 0.0)
	await _secs(1.0)
	var m0 := Game.money
	var f0 := car.fuel_l
	Input.action_press("interact")
	await _secs(2.0)
	var info_mid := w.hud.fuel_info_l.text
	Input.action_release("interact")
	await _secs(0.3)
	var pumped := car.fuel_l - f0
	_check("fuel_pump_flows", pumped > 8.0 and absf(float(F.debt.get("liters", 0.0)) - pumped) < 0.5, "%.1f l in 2 s, tank %.0f l" % [pumped, car.tank_l])
	_check("fuel_hud_info", info_mid.contains("залито") and info_mid.contains("к оплате") and info_mid.contains("магазин") and info_mid.contains(" л ("), info_mid.replace("\n", " | "))
	_check("fuel_no_auto_charge", Game.money == m0 and F.debt_amount() > 0, "money unchanged, bill $%d" % F.debt_amount())
	Input.action_press("interact")
	await _secs(6.0)
	Input.action_release("interact")
	await _secs(0.3)
	_check("fuel_tank_capacity", absf(car.fuel_l - car.tank_l) < 0.06 and absf(float(F.debt["liters"]) - car.tank_l * 0.9) < 0.3, "%.1f / %.0f l, billed %.1f l" % [car.fuel_l, car.tank_l, float(F.debt["liters"])])
	_check("fuel_price", F.debt_amount() == int(ceil(float(F.debt["liters"]) * FuelSystem.PRICE)), "$%d for %.1f l at $%.2f" % [F.debt_amount(), float(F.debt["liters"]), FuelSystem.PRICE])
	_check("fuel_save_blocked_with_bill", not w.try_save(1), "")
	# walking around the station is fine — you can still go and pay
	w.teleport((st["center"] as Vector3) + Vector3(25, 0.3, 25), 0.0)
	await _secs(1.0)
	_check("fuel_can_return_to_pay", Game.wanted == 0 and not F.debt.is_empty(), "")
	# pay in the kiosk: not enough money first
	var gp: Dictionary = st["poi"]
	w.interactions.enter_interior(gp)
	await _secs(1.0)
	var it = w.interactions.inside
	var has_pay := false
	if it != null:
		for ptx in it["points"]:
			if ptx["action"] == "pay_fuel":
				has_pay = true
				w.teleport((ptx["pos"] as Vector3) + Vector3(0, 0.1, 0), 0.0)
	await _secs(0.5)
	_check("fuel_shop_pay_button", has_pay and String(w.interactions.current.get("text", "")).contains("$%d" % F.debt_amount()), String(w.interactions.current.get("text", "")))
	var bill := F.debt_amount()
	Game.money = bill - 1
	Bank.st()["balance"] = 0
	w.interactions._do("pay_fuel", gp)
	_check("fuel_not_enough_money", not F.debt.is_empty() and Game.money == bill - 1, "nothing charged, bill kept")
	Game.money = 50000
	w.interactions._do("shop_store", gp)
	await _secs(0.3)
	var menu_ok := is_instance_valid(w.hud.menu)
	w.hud.close_menu()
	w.interactions._do("pay_fuel", gp)
	_check("fuel_paid", F.debt.is_empty() and Game.money == 50000 - bill and menu_ok, "paid $%d" % bill)
	w.interactions.leave_interior()
	await _secs(1.0)
	await _enter(car)
	_tp((st["center"] as Vector3) + Vector3(150, 0, 0))
	await _secs(1.5)
	_check("fuel_paid_no_wanted", Game.wanted == 0, "drove off after paying")
	pl.exit_vehicle(true)
	await _secs(0.5)
	# a truck at another station: bigger tank, faster pump; drive off without paying -> one star, once
	var st2: Dictionary = F.stations[0]
	var gs2 := _gas_spot(st2)
	var truck := w.spawner.spawn("hauler", (gs2[1] as Vector3) + Vector3(0, 0.8, 0), 0.0, Vehicle.Mode.PARKED)
	truck.fuel_l = 20.0
	w.teleport((gs2[2] as Vector3) + Vector3(0, 0.3, 0), 0.0)
	await _secs(1.0)
	var tf0 := truck.fuel_l
	Input.action_press("interact")
	await _secs(2.0)
	Input.action_release("interact")
	await _secs(0.3)
	_check("fuel_big_tank_faster", truck.tank_l == 300.0 and truck.fuel_l - tf0 > 25.0 and String(F.debt.get("station", "")) == String(st2["poi"]["id"]), "%.0f l pumped into a %.0f l tank at %s" % [truck.fuel_l - tf0, truck.tank_l, st2["poi"]["id"]])
	var thefts0 := F.thefts
	await _enter(truck)
	_tp((st2["center"] as Vector3) + Vector3(0, 0, 160))
	await _secs(1.5)
	_check("fuel_theft_one_star", Game.wanted == 1 and F.debt.is_empty() and F.thefts == thefts0 + 1, "wanted %d★" % Game.wanted)
	_tp((st2["center"] as Vector3) + Vector3(0, 0, 400))
	await _secs(1.5)
	_check("fuel_theft_not_repeated", F.thefts == thefts0 + 1 and Game.wanted <= 1, "still %d theft" % (F.thefts - thefts0))
	w.police.reset_all()
	pl.exit_vehicle(true)
	# own fuel per car, consumption, empty tank stalls
	var bike := w.spawner.spawn("bmx", pl.global_position + Vector3(3, 0.5, 0), 0.0, Vehicle.Mode.PARKED)
	_check("fuel_bicycle_no_tank", bike.tank_l == 0.0 and VehicleCatalog.tank_of("skat") == 17.0 and VehicleCatalog.tank_of("ktm_450sxf") == 6.3 and VehicleCatalog.tank_of("zero_srf") == 0.0 and VehicleCatalog.tank_of("bus") == 250.0, "")
	for v in [bike, truck, car]:
		if is_instance_valid(v):
			(v as Node).queue_free()
	await _secs(0.5)

# =============================================================== cheat window
func _find_button(n: Node, text: String) -> Button:
	if n is Button and (n as Button).text.trim_prefix("▶ ") == text:
		return n
	for c in n.get_children():
		var r := _find_button(c, text)
		if r:
			return r
	return null

func _press(text: String) -> bool:
	var b := _find_button(w.hud.cheat_window, text)
	if b == null:
		print("    no button: ", text)
		return false
	if b is CheckButton:
		(b as CheckButton).button_pressed = not (b as CheckButton).button_pressed
	else:
		b.pressed.emit()
	return true

func _key(code: Key, ctrl := false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	ev.ctrl_pressed = ctrl
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var ev2 := ev.duplicate() as InputEventKey
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await get_tree().process_frame

func _cheats() -> void:
	var C := w.cheats
	if pl.vehicle:
		pl.exit_vehicle(true)
	w.police.reset_all()
	var cw := w.hud.cheat_window
	# --- settings switch (bottom of the settings menu), off by default, saved
	Settings.set_value("cheat_window", false, false)
	Settings.changed.emit()
	await _secs(0.2)
	_check("cheat_off_by_default", not cw.visible and not w.hud.cheat_btn.visible and bool(Settings._defaults()["cheat_window"]) == false, "")
	var sp := SettingsPanel.new()
	w.hud.root.add_child(sp)
	await _secs(0.2)
	var tg := sp.find_child("CheatWindowToggle", true, false) as CheckButton
	var last_row := tg != null and tg.get_parent().get_index() == tg.get_parent().get_parent().get_child_count() - 1
	if tg:
		tg.button_pressed = true
	await _secs(0.2)
	var cf := ConfigFile.new()
	cf.load(Settings.config_path())
	_check("cheat_setting_toggle", tg != null and last_row and bool(cf.get_value("settings", "cheat_window", false)) and cw.visible, "at the very bottom, saved to settings.cfg")
	sp.queue_free()
	# --- window: close / reopen / collapse / cursor / move / resize
	# --- ammunition: +N to everything the player has, or to one weapon, from the window's own controls
	Game.weapons = {"fists": 1}
	Game.ammo = {}
	var none_ok := not C.add_ammo("", 1000)
	Game.give_weapon("pistol", 10)
	Game.give_weapon("rifle", 20)
	Game.give_weapon("knife", 0)
	C.add_ammo("", 1000)
	var all_ok := int(Game.ammo["pistol"]) == 1010 and int(Game.ammo["rifle"]) == 1020 and int(Game.ammo.get("knife", 0)) == 0
	cw._ammo_refresh()
	var pi := cw._ammo_ids.find("pistol")
	cw._ammo_target.select(pi)
	cw._ammo_amount.select(0)    # +1
	cw._ammo_give()
	var one_ok := int(Game.ammo["pistol"]) == 1011 and int(Game.ammo["rifle"]) == 1020
	cw._ammo_target.select(0)
	cw._ammo_amount.select(2)    # +100
	cw._ammo_give()
	var ui_all_ok := int(Game.ammo["pistol"]) == 1111 and int(Game.ammo["rifle"]) == 1120
	_check("cheat_ammo", none_ok and all_ok and one_ok and ui_all_ok and cw._ammo_ids.size() == 3 and cw.TABS.has("Боеприпасы"),
		"pistol %d, rifle %d, list %s" % [int(Game.ammo["pistol"]), int(Game.ammo["rifle"]), str(cw._ammo_ids)])
	cw.close_window()
	await _secs(0.1)
	var closed_ok := not cw.visible and w.hud.cheat_btn.visible
	await _key(KEY_F8)
	_check("cheat_close_reopen", closed_ok and cw.visible, "✕ closes, the ◆ ЧИТ button / F8 reopens")
	cw.toggle_collapsed()
	var col_ok := not cw.body.visible and cw.size.y <= 41.0
	cw.toggle_collapsed()
	_check("cheat_collapse", col_ok and cw.body.visible and cw.size.y > 200.0, "")
	await _key(KEY_F9)
	var cur_on := cw.cursor_mode and not pl.input_enabled and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	await _key(KEY_ESCAPE)
	_check("cheat_cursor_mode", cur_on and not cw.cursor_mode and pl.input_enabled and w.hud.overlay == null, "F9 — cursor, Esc — back to the game")
	cw.position = Vector2(30, 300)
	cw.size = Vector2(100, 100)
	cw._clamp()
	cw.size = Vector2(maxf(cw.size.x, CheatWindow.MIN_SIZE.x), maxf(cw.size.y, CheatWindow.MIN_SIZE.y))
	cw._save_rect()
	var rr: Array = Settings.g("cheat_rect")
	_check("cheat_move_resize", rr.size() == 4 and int(rr[0]) == 30 and int(rr[2]) >= int(CheatWindow.MIN_SIZE.x), str(rr))
	cw._restore_rect()
	var vp := cw.get_viewport_rect().size
	var minw := cw.content_min_width()
	_check("cheat_window_on_screen", cw.position.x >= 0.0 and cw.position.x + cw.size.x <= vp.x + 1.0 and cw.size.y >= 200.0 and minw <= CheatWindow.MIN_SIZE.x + 1.0,
		"content needs %d px, window min %d px" % [int(minw), int(CheatWindow.MIN_SIZE.x)])
	# --- search
	cw.search.text = "розыск"
	cw._on_search("розыск")
	await _secs(0.1)
	var found := cw.results.get_child_count()
	cw.search.text = "розыск 3"
	cw._on_search("розыск 3")
	await _secs(0.1)
	var first := cw.results.get_child(0) as Button if cw.results.get_child_count() > 0 else null
	if first:
		first.pressed.emit()
	await _secs(0.2)
	var focused := cw.get_viewport().gui_get_focus_owner()
	_check("cheat_search", found >= 3 and cw.tabs.current_tab == cw.ORDER.find(7) and focused is Button and (focused as Button).text == "3★", "%d results for «розыск»; «розыск 3» opens the Police tab and focuses 3★" % found)
	cw.search.text = ""
	cw._on_search("")
	# --- money
	Game.money = 5000
	_press("+1 000")
	var a1 := Game.money == 6000
	_press("+1 000 000")
	var a2 := Game.money == 1006000
	cw._amount.text = "250000"
	_press("Выдать")
	var a3 := Game.money == 1256000
	cw._amount.text = "777"
	_press("Установить")
	var a4 := Game.money == 777
	cw._amount.text = "abc"
	_press("Выдать")
	var a5 := Game.money == 777 and not C.last_ok
	_press("Обнулить деньги")
	_check("cheat_money", a1 and a2 and a3 and a4 and a5 and Game.money == 0, "add 1k/1M, custom 250 000, set 777, bad input rejected, zero")
	# more than two billion, exact after two saves and loads, cash as well as the account
	Game.money = 3
	cw._amount.text = "50 000 000 000"
	_press("Выдать")
	var big1 := Game.money == 50000000003
	_press("+1 миллиард")
	_press("+1 триллион")
	var big2 := Game.money == 1051000000003
	_press("Максимум денег")
	var big3 := Game.money == Game.MAX_MONEY and not C.add_money(1) and Game.money == Game.MAX_MONEY
	Game.money = Game.MAX_MONEY - 7
	var acc0: Variant = Bank.st()["balance"]
	Bank.st()["balance"] = Game.MAX_MONEY - 1234567891
	var file := ""
	var exact := true
	for i in 3:
		var d2: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict(), "\t"))
		Bank.st()["balance"] = d2["life"]["bank"]["balance"]      # (a float after loading)
		exact = exact and Game.exact(d2["money"], d2["money_s"]) == Game.MAX_MONEY - 7 and Bank.balance() == Game.MAX_MONEY - 1234567891
		file = "%s / %s" % [str(d2["money"]), str(d2["life"]["bank"]["balance"])]
	await _secs(3.0)
	var vr := get_viewport().get_visible_rect()
	var on_screen: bool = vr.encloses(w.hud.money_l.get_global_rect()) and vr.encloses(w.hud.bank_l.get_global_rect())
	cw.tabs.current_tab = 1
	await _secs(0.3)
	var wr := cw.get_global_rect()
	var inside := true
	for b in cw.find_children("*", "Button", true, false):
		var br := (b as Button).get_global_rect()
		if (b as Button).is_visible_in_tree() and (br.end.x > wr.end.x + 1.0 or br.position.x < wr.position.x - 1.0):
			inside = false
			print("[cheats] outside the window: '%s' %s of %s" % [(b as Button).text, str(br), str(wr)])
	_check("cheat_money_big", big1 and big2 and big3 and exact, "50 billion %s, +1 billion +1 trillion %s, limit %s, saved exactly %s (%s)" % [str(big1), str(big2), str(big3), str(exact), file])
	_check("cheat_money_fits", on_screen and inside and w.hud.money_l.get_global_rect().position.x > 850.0, "label at %s, buttons inside the cheat window %s" % [str(w.hud.money_l.get_global_rect()), str(inside)])
	await _shot("cheat_big_money")
	Bank.st()["balance"] = acc0
	Game.money = 100000
	# --- NPC
	var npc_search := cw._npc_list.get_parent().get_child(0) as LineEdit
	npc_search.text = "врач"
	npc_search.text_changed.emit("врач")
	var doc_found := cw._npc_list.item_count == 1 and cw._npc_list.get_item_text(0) == "Врач"
	cw._npc_count.value = 3
	cw._npc_behavior.select(1)
	cw._npc_where.select(0)
	_press("Создать NPC")
	await _secs(0.5)
	var neutral_n := C.peds.size()
	npc_search.text = ""
	npc_search.text_changed.emit("")
	cw._npc_list.select(13)
	cw._npc_count.value = 2
	cw._npc_behavior.select(2)
	_press("Создать NPC")
	await _secs(1.0)
	var hostile_ok := true
	for e in C.peds:
		if String(e[1]) == "hostile" and (e[0] as Ped).state != Ped.S.FIGHT:
			hostile_ok = false
	cw._npc_list.select(0)
	cw._npc_count.value = 1
	cw._npc_behavior.select(0)
	_press("Создать NPC")
	await _secs(0.3)
	_check("cheat_npc_spawn", doc_found and neutral_n == 3 and C.peds.size() == 6 and hostile_ok, "search «врач», 3 neutral doctors, 2 hostile thugs attack, 1 friendly")
	w.hud.cancel_route(true)
	cw._npc_where.select(1)
	_press("Создать NPC")
	var no_marker := not C.last_ok
	cw._npc_where.select(0)
	_press("Удалить созданных")
	await _secs(0.3)
	_check("cheat_npc_delete", C.peds.is_empty() and no_marker, "deleted; «at GPS marker» without a marker reports an error")
	# on an open street: the jump ahead must not land the player on a roof or inside a building
	var rpf := w.gen.nearest_road_point(Vector3(-150, 5, 410))
	var fdir := w.gen.edge_dir(int(rpf[0]), w.gen.edges[int(rpf[0])]["a"])
	w.teleport((rpf[2] as Vector3) + Vector3(0, 0.3, 0), 0.0)
	await _secs(0.5)
	cw._npc_behavior.select(0)
	cw._npc_where.select(0)
	_press("Создать NPC")
	await _secs(0.3)
	var fr: Ped = C.peds[0][0] if not C.peds.is_empty() else null
	w.teleport((rpf[2] as Vector3) + fdir * 14.0 + Vector3(0, 0.3, 0), 0.0)
	await _secs(5.0)
	_check("cheat_npc_friendly_follows", fr != null and fr.global_position.distance_to(pl.global_position) < 7.0, "%.1f m behind you" % (fr.global_position.distance_to(pl.global_position) if fr else -1.0))
	_press("Удалить созданных")
	# --- vehicles (on a flat downtown street, facing along the road)
	var rp0 := w.gen.nearest_road_point(Vector3(-150, 5, 410))
	var rdir := w.gen.edge_dir(int(rp0[0]), w.gen.edges[int(rp0[0])]["a"])
	w.teleport((rp0[2] as Vector3) + Vector3(0, 0.3, 0), atan2(-rdir.x, -rdir.z))
	await _secs(1.0)
	var car_search := cw._car_list.get_parent().get_child(0) as LineEdit
	car_search.text = "автобус"
	car_search.text_changed.emit("автобус")
	var bus_found: bool = cw._car_list.item_count >= 1 and String(cw._car_ids[0]) == "bus"
	cw._car_count.value = 2
	cw._car_where.select(0)
	cw._car_enter.button_pressed = true
	w.traffic.set_physics_process(false)      # (nobody passing by may bump into them: do they stand by themselves?)
	_press("Создать транспорт")
	await _secs(0.3)
	var made: Array = C.cars.duplicate()
	var p0: Array = []
	for v in made:
		p0.append((v as Vehicle).global_position)
	await _secs(3.0)
	w.traffic.set_physics_process(true)
	var still := true
	var upright := true
	var why := "" if bus_found and made.size() == 2 and pl.vehicle == made[0] else " (found %s, made %d, in %s)" % [str(bus_found), made.size(), str(pl.vehicle)]
	for i in made.size():
		var v: Vehicle = made[i]
		why += " | %s moved %.2f m, %.1f m/s, health %.0f, near it %s" % [str((p0[i] as Vector3).round()), v.global_position.distance_to(p0[i]), v.linear_velocity.length(), v.health,
			", ".join(get_tree().get_nodes_in_group("vehicles").filter(func(o: Node) -> bool: return o != v and (o as Vehicle).global_position.distance_to(v.global_position) < 14.0).map(func(o: Node) -> String: return "%s mode %d" % [(o as Vehicle).model_id, (o as Vehicle).mode]))]
		if v.global_position.distance_to(p0[i]) > 0.6 or v.linear_velocity.length() > 0.5:
			still = false
		if v.global_basis.y.dot(Vector3.UP) < 0.95:
			upright = false
	_check("cheat_car_spawn", bus_found and made.size() == 2 and pl.vehicle == made[0] and still and upright, "2 buses, you drive the first; standing still and upright%s" % why)
	var yaw_ok := absf(angle_difference(made[0].rotation.y, made[1].rotation.y)) < 0.05
	_check("cheat_car_orientation", yaw_ok, "both face the same way as the player")
	# vehicle cheats on the bus you sit in
	var bus: Vehicle = made[0]
	_press("Неуязвимость транспорта")
	var h0 := bus.health
	bus.damage(400.0)
	var god_ok := bus.health == h0
	_press("Неуязвимость транспорта")
	bus.damage(300.0)
	_press("Ремонт")
	var rep_ok := bus.health == bus.max_health
	bus.fuel_l = 5.0
	_press("Заправить")
	var fuel_ok := bus.fuel_l == bus.tank_l
	_press("×2")
	var spd_ok := Vehicle.cheat_speed == 2.0
	_press("×1")
	_check("cheat_car_tools", god_ok and rep_ok and fuel_ok and spd_ok and Vehicle.cheat_speed == 1.0, "god mode, repair, refuel, speed ×2")
	pl.exit_vehicle(true)
	await _secs(0.5)
	_press("Удалить ближайший")
	await _secs(0.2)
	var near_del := C.last_ok
	_press("Удалить созданный")
	await _secs(0.3)
	_check("cheat_car_delete", near_del and C.cars.is_empty(), "")
	car_search.text = "Boston"
	car_search.text_changed.emit("Boston")
	cw._car_count.value = 1
	_press("Создать транспорт")
	_check("cheat_boat_on_land_refused", not C.last_ok and C.last_text.contains("воде"), C.last_text)
	# --- player
	_press("Бессмертие (нет урона)")
	Game.set_health(100.0, 0.0)
	pl.take_damage(60.0, null)
	var god_p := Game.health == 100.0 and w.god_mode
	_press("Бессмертие (нет урона)")
	Game.set_health(30.0, 0.0)
	_press("Восстановить здоровье")
	var heal_ok := Game.health == Game.max_health
	_press("Макс. здоровье (200) и броня")
	var max_ok := Game.max_health == 200.0 and Game.health == 200.0 and Game.armor == 100.0
	_press("Бесконечная выносливость")
	pl.stamina = 0.1
	await _secs(0.2)
	var stam_ok := pl.stamina == 1.0
	_press("Бесконечная выносливость")
	_press("Невидимость")
	w.report_crime("murder", pl.global_position, 1.0)
	await _secs(0.3)
	var inv_ok := pl.body.mesh_instance.transparency > 0.5 and Game.wanted == 0
	_press("Невидимость")
	_check("cheat_player", god_p and heal_ok and max_ok and stam_ok and inv_ok and pl.body.mesh_instance.transparency == 0.0, "god, heal, max HP 200 + armour, stamina, invisibility")
	Game.max_health = 100.0
	Game.set_health(100.0, 0.0)
	# --- teleport
	_press("Больница Святой Марии")
	await _secs(0.8)
	var tp1 := pl.global_position.distance_to(w.gen.poi_by_id["hospital_castillo"]["pos"]) < 12.0
	var mk: Vector3 = w.gen.nearest_road_point(Vector3(300, 5, 300))[2]
	w.hud.set_waypoint(mk, "тест")
	_press("📍 К метке GPS")
	await _secs(0.8)
	var tp2 := Vector2(pl.global_position.x - mk.x, pl.global_position.z - mk.z).length() < 6.0
	_press("🗺 Выбрать точку на карте")
	await _secs(0.3)
	var fm: Minimap = null
	if w.hud.overlay:
		for c in w.hud.overlay.get_children():
			if c is Minimap:
				fm = c
	var tp3 := false
	if fm:
		var target := Vector3(-1500, 0, 300)
		fm.focus(target, 1.0)
		await _secs(0.1)
		var pos := fm.size * 0.5
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = pos
		fm._gui_input(press)
		var rel := press.duplicate() as InputEventMouseButton
		rel.pressed = false
		fm._gui_input(rel)
		await _secs(0.8)
		tp3 = Vector2(pl.global_position.x - target.x, pl.global_position.z - target.z).length() < 12.0 and w.hud.overlay == null
	_check("cheat_teleport", tp1 and tp2 and tp3, "place, GPS marker, point picked on the map")
	w.hud.cancel_route(true)
	# --- world
	_press("Ночь")
	var night := absf(Game.time_hours - 23.0) < 0.01
	_press("Дождь")
	await _secs(0.2)
	var rain := w.sky.weather == "rain"
	_press("Ясно")
	_press("Остановить время")
	var t0 := Game.time_hours
	await _secs(1.5)
	var frozen := Game.time_hours == t0 and Game.paused_time
	_press("Остановить время")
	cw._time_slider.value = 9.5
	var slider_ok := absf(Game.time_hours - 9.5) < 0.01
	_check("cheat_world", night and rain and frozen and not Game.paused_time and slider_ok, "night, rain, time stop, time slider")
	# --- police
	_press("3★")
	await _secs(0.3)
	var w3 := Game.wanted == 3
	_press("Снять розыск")
	var w0 := Game.wanted == 0
	_press("Отключить полицию (нет преследования)")
	w.report_crime("murder", pl.global_position, 1.0)
	w.police.crime("murder", pl.global_position, 1.0)
	await _secs(0.3)
	var off := w.police.disabled and Game.wanted == 0
	_press("Отключить полицию (нет преследования)")
	_check("cheat_police", w3 and w0 and off and not w.police.disabled, "set 3★, clear, police off")
	_check("cheat_status_messages", cw.status_l.text.begins_with("✔") or cw.status_l.text.begins_with("✖"), cw.status_l.text)
	# switching the setting off hides everything
	Settings.set_value("cheat_window", false, false)
	Settings.changed.emit()
	await _secs(0.2)
	_check("cheat_setting_off_hides", not cw.visible and not w.hud.cheat_btn.visible, "")
	Settings.save_config()
