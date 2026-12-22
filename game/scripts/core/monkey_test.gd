extends Node
## A player who does everything at random: real key presses, clicks into menus, doors, vehicles, cheats, missions,
## work, the way out to the main menu and back. Every half second the game must still be in order (see _look_for_trouble).
## Run: SanMirado.console.exe --headless -- --autotest=monkey   (SEED=n, MONKEY_SECS=game seconds, MONKEY_LOG=1)

const KEYS := {
	# key: weight. The keys a player's fingers really hit; one key can mean several actions (E, Shift, Ctrl)
	KEY_W: 10, KEY_A: 6, KEY_S: 6, KEY_D: 6, KEY_SHIFT: 5, KEY_SPACE: 7, KEY_C: 2, KEY_CTRL: 2, KEY_ALT: 1, KEY_F: 9, KEY_E: 12,
	KEY_R: 2, KEY_G: 1, KEY_3: 2, KEY_1: 2, KEY_H: 1, KEY_L: 1, KEY_Z: 1, KEY_X: 1, KEY_N: 1, KEY_COMMA: 1, KEY_Q: 1, KEY_V: 1,
	KEY_B: 1, KEY_TAB: 3, KEY_M: 2, KEY_ESCAPE: 4, KEY_F5: 1, KEY_J: 1, KEY_K: 1, KEY_F3: 1, KEY_F8: 1, KEY_F9: 1, KEY_ENTER: 2,
	KEY_BACKSPACE: 1, KEY_UP: 1, KEY_DOWN: 1}

var main: Node
var w: GameWorld
var pl: Player
var rng := RandomNumberGenerator.new()
var now := 0.0              # game seconds played
var held := {}              # key (or "mouse_n") -> time to let go
var recent: Array[String] = []
var bad := {}               # trouble -> since when
var reported := {}
var seen := {}              # what has been tried, for the report
var fails := 0
var talk := false
var _key_pool: Array = []

func _ready() -> void:
	main = get_parent()
	await get_tree().process_frame
	rng.seed = maxi(1, int(OS.get_environment("SEED")))
	seed(rng.seed)
	talk = OS.get_environment("MONKEY_LOG") != ""
	for k in KEYS:
		for i in int(KEYS[k]):
			_key_pool.append(k)
	Game.reset_new_game({"body": "m", "skin": "d9a37a", "hair": "short", "hair_color": "1a120c"}, {"shirt_color": "2a4fa0", "pants_color": "262a40", "shoes_color": "eeeeee", "sleeves": 1, "legs": 1})
	Game.is_new_game = false
	await _load()
	Game.money = 50000
	var secs := 420.0
	if OS.get_environment("MONKEY_SECS") != "":
		secs = float(OS.get_environment("MONKEY_SECS"))
	var next := 0.0
	var look := 0.0
	var told := 60.0
	var real := float(OS.get_environment("MONKEY_REAL")) if OS.get_environment("MONKEY_REAL") != "" else 1e9   # real seconds at most
	while now < secs and Time.get_ticks_msec() < real * 1000.0:
		await get_tree().process_frame
		var dt := get_process_delta_time() / maxf(Engine.time_scale, 0.01)
		now += dt
		if main.world == null:
			await _main_menu()
			continue
		_let_go()
		next -= dt
		if next <= 0.0:
			next = rng.randf_range(0.05, 0.9)
			await _move()
		look -= dt
		if look <= 0.0:
			look = 0.5
			_look_for_trouble()
		if now > told:
			told += 60.0
			print("    monkey %d s, at %s, %s" % [int(now), str(pl.global_position.round()), _where()])
	_let_go(true)
	var parts := []
	for k in seen:
		parts.append("%s %d" % [k, seen[k]])
	print("    tried: " + ", ".join(parts))
	print("[%s] monkey_seed_%d  %d s, %d kinds of trouble" % ["PASS" if fails == 0 else "FAIL", rng.seed, int(now), fails])
	print("==== %d passed, %d failed ====" % [1 if fails == 0 else 0, fails])
	get_tree().quit()

func _load() -> void:
	main.start_game()
	while main.world == null or not main.world.ready_done:
		await get_tree().process_frame
	w = main.world
	pl = w.player
	bad.clear()

func _where() -> String:
	var out := []
	if pl.vehicle:
		out.append("in " + pl.vehicle.model_id)
	if w.interactions.inside != null:
		out.append("inside " + String(w.interactions.inside.get("type", "?")))
	if w.missions.active:
		out.append("mission " + w.missions.active.title)
	if w.jobs.job != "":
		out.append("job " + w.jobs.job)
	if pl.train_car != null:
		out.append("train")
	if w.hud.menu_open():
		out.append("menu")
	if Game.wanted > 0:
		out.append("%d stars" % Game.wanted)
	return ", ".join(out) if not out.is_empty() else "on foot"

func _did(what: String, kind := "") -> void:
	recent.append("%.1f %s" % [now, what])
	if recent.size() > 25:
		recent.pop_front()
	if kind != "":
		seen[kind] = int(seen.get(kind, 0)) + 1
	if talk:
		print("      %.1f %s" % [now, what])

# ------------------------------------------------------------------ fingers
func _key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _mouse(b: int, down: bool, at := Vector2(640, 360)) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _let_go(all := false) -> void:
	for k in held.keys():
		if all or now >= float(held[k]):
			held.erase(k)
			if k is String:
				_mouse(int(String(k).trim_prefix("mouse_")), false)
			else:
				_key(k, false)

func _press(k: int, secs: float) -> void:
	if held.has(k):
		return
	held[k] = now + secs
	_key(k, true)

# ------------------------------------------------------------------ what next
func _move() -> void:
	if not is_instance_valid(w) or w.is_queued_for_deletion():
		return
	if w.hud.menu_open() and rng.randf() < 0.7:
		_in_menu()
		return
	var r := rng.randf()
	if r < 0.55:
		var k: int = _key_pool[rng.randi() % _key_pool.size()]
		var secs := rng.randf_range(0.02, 0.12) if rng.randf() < 0.5 else rng.randf_range(0.3, 3.0)
		_did("key %s %.1fs" % [OS.get_keycode_string(k), secs], "keys")
		_press(k, secs)
	elif r < 0.62:
		# the same key twice in no time
		var k2: int = [KEY_E, KEY_F, KEY_TAB, KEY_ESCAPE, KEY_M, KEY_SPACE, KEY_ENTER][rng.randi() % 7]
		var gap := rng.randi_range(0, 25)
		_did("key %s twice, %d frames apart" % [OS.get_keycode_string(k2), gap], "double keys")
		_key(k2, true)
		_key(k2, false)
		for i in gap:
			await get_tree().process_frame
		_key(k2, true)
		_key(k2, false)
	elif r < 0.70:
		var b := 1 if rng.randf() < 0.6 else 2
		if not held.has("mouse_%d" % b):
			held["mouse_%d" % b] = now + rng.randf_range(0.05, 1.5)
			_did("mouse %d" % b, "mouse")
			_mouse(b, true)
	elif r < 0.80:
		pl.yaw += rng.randf_range(-2.5, 2.5)
		pl.pitch = rng.randf_range(-0.9, 0.5)
	elif r < 0.86:
		_go_somewhere()
	elif r < 0.90:
		_get_vehicle()
	elif r < 0.94:
		_cheat()
	elif r < 0.955:
		_did("wheel", "")
		_mouse(4 if rng.randf() < 0.5 else 5, true)
		_mouse(4, false)
		_mouse(5, false)
	elif r < 0.965:
		var dmg := rng.randf_range(5.0, 60.0) if rng.randf() < 0.7 else 9999.0
		_did("hurt %d" % int(dmg), "hurt")
		pl.take_damage(dmg, null)
	elif r < 0.975:
		_did("arrest", "arrests")
		w.busted()
	elif r < 0.983 and w.missions.active == null:
		Game.story_index = rng.randi() % MissionManager.STORY.size()
		_did("mission %d" % (Game.story_index + 1), "missions")
		w.missions.start(Game.story_index)
	elif r < 0.990 and w.jobs.job == "" and w.missions.active == null:
		var id: String = Jobs.ORDER[rng.randi() % Jobs.ORDER.size()]
		_did("job " + id, "jobs")
		w.jobs.start(id)
	elif r < 0.9912:
		_did("out to the main menu", "main menu")
		main.return_to_menu()

func _in_menu() -> void:
	var h := w.hud
	if is_instance_valid(h.menu):
		if h.menu.buttons.is_empty() or rng.randf() < 0.25:
			_did("close menu", "")
			_key(KEY_ESCAPE, true)
			_key(KEY_ESCAPE, false)
			return
		var i := rng.randi() % h.menu.buttons.size()
		_did("menu item '%s'" % h.menu.buttons[i].text.left(40), "menu items")
		if rng.randf() < 0.5:
			h.menu.buttons[i].pressed.emit()
		else:
			h.menu._select(i)
			_key(KEY_E, true)
			_key(KEY_E, false)
		return
	var btns: Array = []
	for b in h.overlay.find_children("*", "BaseButton", true, false):
		var bb := b as BaseButton
		if bb.is_visible_in_tree() and not bb.disabled and not "Выйти из игры" in str(bb.get("text")):
			btns.append(bb)
	if btns.is_empty() or rng.randf() < 0.3:
		_did("Esc", "")
		_key(KEY_ESCAPE, true)
		_key(KEY_ESCAPE, false)
		return
	var bt: BaseButton = btns[rng.randi() % btns.size()]
	var p: Node = bt
	while p != null and p != h.overlay:
		if p is SettingsPanel:
			# the settings are tested elsewhere: here they only open and close
			_did("close settings", "")
			(p as SettingsPanel).closed.emit()
			p.queue_free()
			return
		p = p.get_parent()
	_did("button '%s'" % str(bt.get("text")).left(40), "buttons")
	bt.pressed.emit()

func _go_somewhere() -> void:
	if w.respawning or pl.dead or pl.cutscene or w.hud.menu_open() or not pl.input_enabled:
		return
	var p := Vector3.ZERO
	var name := ""
	match rng.randi() % 7:
		0, 1, 2:
			var poi: Dictionary = w.gen.pois[rng.randi() % w.gen.pois.size()]
			name = String(poi["name"])
			var f: Vector2 = poi.get("face", Vector2(0, 1))
			p = (poi.get("shop", poi["pos"]) as Vector3) + Vector3(f.x, 0.3, f.y) * 1.0
		3:
			var c: Vector2 = w.railway._st_c[rng.randi() % w.railway._st_c.size()]
			name = "station"
			p = Vector3(c.x + rng.randf_range(-40, 40), Railway.PLAT_TOP + 0.3, c.y + Railway.PLAT_IN + 1.6)
		4:
			name = "road"
			p = w.gen.nodes[rng.randi() % w.gen.nodes.size()]
		5:
			name = "anywhere"
			p = Vector3(rng.randf_range(-6500, 6500), 0, rng.randf_range(-6500, 6500))
			p.y = w.gen.height_at(p.x, p.z) + 1.0
		6:
			name = "a car nearby"
			var v := pl.nearest_vehicle(60.0)
			if v == null:
				return
			p = v.global_position + Vector3(2.2, 0.3, 0)
	_did("go to %s %s" % [name, str(p.round())], "places")
	w.cheats.teleport_to(p)

func _get_vehicle() -> void:
	if w.respawning or pl.dead or pl.cutscene or pl.vehicle != null or w.hud.menu_open() or w.interactions.inside != null:
		return
	var list := w.cheats.vehicle_list()
	var model: String = list[rng.randi() % list.size()][0]
	_did("vehicle " + model, "vehicles")
	w.cheats.spawn_vehicles(model, rng.randi_range(1, 3), "player", rng.randf() < 0.7)

func _cheat() -> void:
	var c := w.cheats
	var what := rng.randi() % 16
	_did("cheat %d" % what, "cheats")
	match what:
		0: c.set_wanted(rng.randi_range(0, 5))
		1: c.clear_wanted()
		2: c.give_all_weapons()
		3: c.heal()
		4: c.repair_vehicle()
		5: c.refuel_vehicle()
		6: c.delete_nearest_car()
		7: c.delete_nearest_npc()
		8: c.delete_cars()
		9: c.set_time(rng.randf_range(0, 24))
		10: c.set_weather(SkyWeather.WEATHERS[rng.randi() % SkyWeather.WEATHERS.size()])
		11: c.set_police_off(rng.randf() < 0.3)
		12: c.set_car_speed([1.0, 1.0, 2.0, 3.0][rng.randi() % 4])
		13: c.set_wanted(rng.randi_range(2, 4))
		14: c.set_invisible(rng.randf() < 0.3)
		15: c.spawn_npcs(Cheats.NPC_TYPES[rng.randi() % Cheats.NPC_TYPES.size()][0], rng.randi_range(1, 4), Cheats.BEHAVIORS[rng.randi() % 3][0], "player")

func _main_menu() -> void:
	_let_go(true)
	w = null
	pl = null
	for i in 90:
		await get_tree().process_frame
	now += 1.5
	if rng.randf() < 0.5 and not Game.read_save(0).is_empty():
		_did("continue from the save", "loads")
		main._continue(0)
		while main.world == null or not main.world.ready_done:
			await get_tree().process_frame
		w = main.world
		pl = w.player
		bad.clear()
	else:
		_did("new game", "new games")
		Game.reset_new_game(Game.appearance.duplicate(), Game.outfit.duplicate())
		Game.is_new_game = rng.randf() < 0.5
		await _load()
		Game.money = 50000

# ------------------------------------------------------------------ is everything in order?
func _trouble(what: String, on: bool, patience: float, info := "") -> void:
	if not on:
		bad.erase(what)
		return
	if not bad.has(what):
		bad[what] = now
	if now - float(bad[what]) < patience or reported.has(what):
		return
	reported[what] = true
	fails += 1
	print("[FAIL] monkey_%s  at %.0f s, for %.0f s: %s; %s" % [what, now, now - float(bad[what]), info, _where()])
	print("    before it: " + " | ".join(recent))

func _in_tunnel(p: Vector3) -> bool:
	return absf(p.z - w.gen.tunnel_z) < 40.0 and p.x > w.gen.tunnel_x.x - 40.0 and p.x < w.gen.tunnel_x.y + 40.0

func _look_for_trouble() -> void:
	if not is_instance_valid(w) or w.is_queued_for_deletion() or not is_instance_valid(pl):
		return
	var h := w.hud
	var p := pl.global_position
	var menu := h.menu_open()
	var cheat_cursor := h.cheat_window != null and h.cheat_window.cursor_mode
	_trouble("no_control", not pl.input_enabled and not menu and not pl.cutscene and not w.respawning and not cheat_cursor, 8.0,
		"input off with no menu, scene or arrest (busy %s, dead %s)" % [str(w.interactions.busy()), str(pl.dead)])
	_trouble("control_in_menu", pl.input_enabled and menu, 2.0, "the player walks about behind an open menu")
	_trouble("stuck_paused", get_tree().paused and not menu, 2.0, "paused with nothing open")
	_trouble("black_screen", h.fade_rect.visible and h.fade_rect.color.a > 0.3, 12.0, "alpha %.2f" % h.fade_rect.color.a)
	_trouble("time_scale", Engine.time_scale != 1.0, 14.0, "×%.2f" % Engine.time_scale)
	_trouble("lying_dead", pl.dead and not w.respawning, 5.0)
	_trouble("respawn_forever", w.respawning, 25.0)
	_trouble("scene_without_mission", pl.cutscene and w.missions.active == null, 3.0)
	_trouble("letterbox", h.cine and not pl.cutscene, 3.0, "black bars without a scene")
	_trouble("minimap_gone", not h.minimap.visible and not pl.cutscene and not h.cine and not menu and w.interactions.inside == null, 3.0)
	_trouble("mission_after_fail", w.missions.active != null and w.missions.active.failed, 12.0, w.missions.active.title if w.missions.active else "")
	_trouble("job_and_mission", w.missions.active != null and w.jobs.job != "", 3.0)
	_trouble("nan", not p.is_finite() or not pl.camera.global_position.is_finite(), 0.0, str(p))
	var lost := ""
	for q in w.peds.peds:
		if not q.global_position.is_finite():
			lost = "state %d '%s'" % [q.state, q.mission_tag]
	_trouble("ped_nan", lost != "", 0.0, lost)
	_trouble("fell_out", p.y < -70.0, 2.0, str(p.round()))
	var far_room := p.x > Interiors.ORIGIN.x - 500.0
	_trouble("lost_in_void", far_room and w.interactions.inside == null, 3.0, str(p.round()))
	_trouble("street_thinks_indoors", w.interactions.inside != null and not far_room and w.metro.ride.is_empty(), 3.0, str(p.round()))
	_trouble("outside_the_room", far_room and w.interactions.inside != null and pl.train_car == null and p.y < Interiors.ORIGIN.y - 6.0, 2.0, str(p.round()))
	_trouble("money", Game.money < 0, 0.0, str(Game.money))
	_trouble("health", is_nan(Game.health) or Game.health > Game.max_health + 0.1, 0.0, str(Game.health))
	_trouble("health_zero_alive", Game.health <= 0.0 and not pl.dead and not w.respawning, 3.0)
	_trouble("invisible", not pl.body.is_visible_in_tree() and pl.train_car == null and pl._cam_mode != 2 and not pl.cutscene and w.metro.ride.is_empty(), 3.0, "camera %d, vehicle %s" % [pl._cam_mode, str(pl.vehicle != null)])
	if pl.vehicle != null:
		var ok := is_instance_valid(pl.vehicle)
		_trouble("ghost_car", not ok or pl.vehicle.driver != pl, 1.0, "valid %s" % str(ok))
		if ok:
			_trouble("car_nan", not pl.vehicle.global_position.is_finite() or not pl.vehicle.linear_velocity.is_finite(), 0.0)
			_trouble("body_left_behind", pl.body.global_position.distance_to(pl.vehicle.global_position) > 15.0, 1.0)
	else:
		for k in ["ghost_car", "car_nan", "body_left_behind"]:
			bad.erase(k)
		_trouble("body_away", pl.train_car == null and pl.body.global_position.distance_to(p) > 5.0, 1.0, "%.0f m" % pl.body.global_position.distance_to(p))
	var cam := get_viewport().get_camera_3d()
	_trouble("no_camera", cam == null, 1.0)
	if cam != null:
		_trouble("camera_away", not get_tree().paused and cam == pl.camera and cam.global_position.distance_to(pl.vehicle.global_position if pl.vehicle else p) > 60.0, 3.0, "%.0f m" % cam.global_position.distance_to(p))
		_trouble("wrong_camera", cam != pl.camera and not pl.cutscene and not menu, 4.0, str(cam.get_path()))
	var cars := get_tree().get_nodes_in_group("vehicles")
	var crazy := ""
	for n in cars:
		var v := n as Vehicle
		if v and not v.global_position.is_finite():
			crazy = v.model_id
	_trouble("vehicle_nan", crazy != "", 0.0, crazy)
	_trouble("too_many_cars", cars.size() > 190, 5.0, "%d" % cars.size())
	_trouble("too_many_people", w.peds.peds.size() > 220, 5.0, "%d" % w.peds.peds.size())
	_trouble("under_the_ground", pl.vehicle == null and pl.train_car == null and not far_room and p.y < w.gen.height_at(p.x, p.z) - 9.0 and not _in_tunnel(p), 6.0,
		"%s, ground %.1f" % [str(p.round()), w.gen.height_at(p.x, p.z)])
	var nodes := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_trouble("orphans", nodes > 4000, 5.0, "%d nodes outside the tree" % nodes)
