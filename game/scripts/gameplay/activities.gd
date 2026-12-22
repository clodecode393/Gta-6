class_name Activities
extends Node3D
## Side content: street races, collectibles, stunt jumps, random events (jobs live in Jobs).

const RACES := [
	{"id": "race_downtown", "name": "Кольцо Даунтауна", "fee": 200, "prize": 1500, "start": Vector3(480, 0, 480), "pts": [Vector3(480, 0, -480), Vector3(-480, 0, -480), Vector3(-480, 0, 480)], "rivals": ["strela", "bison", "kronos"]},
	{"id": "race_coast", "name": "Береговой спринт", "fee": 300, "prize": 2500, "start": Vector3(2040, 0, 1500), "pts": [Vector3(2040, 0, -1200), Vector3(1440, 0, -1320)], "rivals": ["vesper", "strela", "volt"]},
	{"id": "race_castillo", "name": "Кольцо Кастильо", "fee": 150, "prize": 1200, "start": Vector3(-2100, 0, 1440), "pts": [Vector3(-1500, 0, 1440), Vector3(-1500, 0, 840), Vector3(-2400, 0, 840), Vector3(-2400, 0, 1320)], "rivals": ["bison", "bee", "mirado"]},
	{"id": "race_hills", "name": "Гонка по холмам", "fee": 500, "prize": 3500, "start": Vector3(840, 0, -1440), "pts": [Vector3(1800, 0, -2760), Vector3(720, 0, -2400), Vector3(1320, 0, -1800)], "rivals": ["phantom", "vesper", "volt"]},
]

var world: GameWorld
var shells: Array[MeshInstance3D] = []
var ramps: Array = []
var job := ""             # "", "taxi", "delivery"
var job_data := {}
var _event_t := 120.0
var event: Dictionary = {}
var _stunt := {}
var _slowmo := false      # the slow motion of a stunt jump is on
var _t := 0.0
var _race_running := false
var shell_mat: StandardMaterial3D
var _race_cache := {}

func setup(w: GameWorld) -> void:
	world = w
	_make_shells()
	_make_ramps()

func _make_shells() -> void:
	shell_mat = StandardMaterial3D.new()
	shell_mat.albedo_color = Color(1.0, 0.8, 0.2)
	shell_mat.metallic = 1.0
	shell_mat.roughness = 0.2
	shell_mat.emission_enabled = true
	shell_mat.emission = Color(1.0, 0.7, 0.1)
	shell_mat.emission_energy_multiplier = 1.5
	var mb := MeshBuilder.new()
	for k in 7:
		var a := -0.9 + k * 0.3
		mb.add_cylinder(Vector3.ZERO, Vector3(sin(a) * 0.45, 0.05, -cos(a) * 0.45), 0.05, 0.12, 5)
	mb.add_sphere(Vector3(0, 0, 0.05), Vector3(0.12, 0.08, 0.1), 6, 4)
	var mesh := mb.commit(null, shell_mat)
	for i in world.gen.collectibles.size():
		var id := "shell_%d" % i
		if id in Game.collectibles:
			shells.append(null)
			continue
		var s := MeshInstance3D.new()
		s.mesh = mesh
		s.position = world.gen.collectibles[i]
		s.visibility_range_end = 150.0
		add_child(s)
		shells.append(s)

func _make_ramps() -> void:
	var mat := Mats.get_mat("concrete")
	for i in world.gen.stunt_jumps.size():
		var j: Dictionary = world.gen.stunt_jumps[i]
		var mb := MeshBuilder.new()
		var L := 9.0
		var W := 4.0
		var H := 2.4
		var pts := [Vector3(-W / 2, 0, L / 2), Vector3(W / 2, 0, L / 2), Vector3(W / 2, H, -L / 2), Vector3(-W / 2, H, -L / 2),
			Vector3(-W / 2, 0, -L / 2), Vector3(W / 2, 0, -L / 2)]
		mb.col = Color(0.95, 0.75, 0.2)
		mb.add_quad(pts[0], pts[1], pts[2], pts[3], Vector3(0, L, H).normalized())
		mb.add_quad(pts[4], pts[5], pts[2], pts[3], Vector3.FORWARD)
		mb.add_tri(pts[0], pts[4], pts[3], Vector3.LEFT)
		mb.add_tri(pts[1], pts[5], pts[2], Vector3.RIGHT)
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(mb.faces())
		cs.shape = sh
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
		body.add_child(mi)
		add_child(body)
		var p: Vector3 = j["pos"]
		body.global_transform = Transform3D(Basis(Vector3.UP, float(j["yaw"]) + PI), Vector3(p.x, p.y + 0.02, p.z))
		ramps.append(body)

func map_markers() -> Array:
	var out := []
	var pl := world.player
	if pl == null:
		return out
	if world.missions.active == null and job == "" and not _race_running:
		for r in RACES:
			var done := String(r["id"]) in Game.races_won
			out.append([_race_start(r)[0], Color(0.9, 0.9, 0.9) if not done else Color(0.5, 0.9, 0.5), "Г", "Гонка: %s ($%d)" % [r["name"], r["prize"]]])
	for i in world.gen.stunt_jumps.size():
		if not ("stunt_%d" % i) in Game.stunts_done and (world.gen.stunt_jumps[i]["pos"] as Vector3).distance_to(pl.global_position) < 500.0:
			out.append([world.gen.stunt_jumps[i]["pos"], Color(0.95, 0.75, 0.2), "Т", "Трюк-прыжок"])
	if job_data.has("marker"):
		out.append(job_data["marker"])
	if event.has("marker"):
		out.append(event["marker"])
	return out

func phone_items() -> Array:
	var items := []
	items.append({"text": "Тайники: золотые ракушки %d / %d" % [Game.collectibles.size(), world.gen.collectibles.size()], "act": func() -> void: pass})
	items.append({"text": "Трюки: %d / %d" % [Game.stunts_done.size(), world.gen.stunt_jumps.size()], "act": func() -> void: pass})
	for r in RACES:
		var rr: Dictionary = r
		items.append({"text": "Гонка «%s» — приз $%d%s" % [r["name"], r["prize"], " ✓" if String(r["id"]) in Game.races_won else ""], "act": func() -> void:
			world.hud.close_menu()
			world.hud.set_waypoint(_race_start(rr)[0])})
	items.append({"text": "Работы и профессии — в телефоне: «Работа» или на Бирже труда у Кастильо Кастомс", "act": func() -> void: pass})
	return items

func _race_start(r: Dictionary) -> Array:
	if _race_cache.has(r["id"]):
		return _race_cache[r["id"]]
	var res := _race_start_calc(r)
	_race_cache[r["id"]] = res
	return res

func _race_start_calc(r: Dictionary) -> Array:
	var rp := world.gen.nearest_road_point(r["start"])
	var e: int = rp[0]
	var yaw := 0.0
	if e >= 0:
		var ed: Dictionary = world.gen.edges[e]
		var dir := world.gen.edge_dir(e, ed["a"])
		yaw = atan2(-dir.x, -dir.z)
	var p: Vector3 = rp[2]
	p.y = world.gen.height_at(p.x, p.z) + 0.6
	return [p, yaw]

func _physics_process(delta: float) -> void:
	var pl := world.player
	if pl == null or pl.dead:
		return
	_t -= delta
	_collect(pl)
	_stunts(pl, delta)
	_events(pl, delta)

func _unhandled_input(event_in: InputEvent) -> void:
	var pl := world.player
	if pl == null or not pl.input_enabled or pl.dead or world.hud.menu_open():
		return
	# jobs (taxi, delivery…) live in Jobs; J is handled there
	if event_in.is_action_pressed("interact") and world.missions.active == null and job == "" and not _race_running and not world.jobs.active():
		for r in RACES:
			if pl.global_position.distance_to(_race_start(r)[0]) < 8.0:
				get_viewport().set_input_as_handled()
				_start_race(r)
				return

func _process(_d: float) -> void:
	var pl := world.player
	if pl == null or world.missions.active != null or job != "" or _race_running or world.jobs.active():
		return
	if not world.interactions.current.is_empty():
		return
	for r in RACES:
		if pl.global_position.distance_to(_race_start(r)[0]) < 8.0:
			world.hud.set_prompt("Уличная гонка «%s»: взнос $%d, приз $%d" % [r["name"], r["fee"], r["prize"]])

# ----------------------------------------------------------------- collectibles
func _collect(pl: Player) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for i in shells.size():
		var s := shells[i]
		if s == null:
			continue
		if s.global_position.distance_squared_to(pl.global_position) < 2500.0:
			s.rotation.y = t * 2.0
			s.position.y = world.gen.collectibles[i].y + sin(t * 3.0) * 0.15
		if s.global_position.distance_to(pl.global_position + Vector3(0, 1, 0)) < 2.0:
			Game.collectibles.append("shell_%d" % i)
			s.queue_free()
			shells[i] = null
			Audio.play("pickup", -2.0)
			Game.add_money(500, "Золотая ракушка")
			world.hud.big_message("ЗОЛОТАЯ РАКУШКА %d/%d" % [Game.collectibles.size(), world.gen.collectibles.size()], Color(1, 0.85, 0.3), 2.5)
			if Game.collectibles.size() == world.gen.collectibles.size():
				Game.add_money(10000, "Все ракушки найдены")
				world.hud.notify("Вы нашли все ракушки! Бонус $10 000", 6.0, UIStyle.MONEY)

# ----------------------------------------------------------------- stunt jumps
func _stunts(pl: Player, delta: float) -> void:
	var v := pl.vehicle
	if v == null or not v.kind in ["car", "bike"] or v.health <= 0.0:
		if _slowmo:
			# the car blew up or the driver was thrown out in mid-air: the slow motion of the jump ends here
			# (it stayed for the rest of the game)
			_slowmo = false
			Engine.time_scale = 1.0
		_stunt = {}
		return
	if _stunt.is_empty():
		for i in ramps.size():
			var r: StaticBody3D = ramps[i]
			if v.global_position.distance_to(r.global_position) < 6.0 and absf(v.speed) > 15.0:
				_stunt = {"i": i, "start": v.global_position, "air": 0.0}
				break
		return
	var grounded := false
	for w in v.wheels:
		if w["ground"]:
			grounded = true
	if not grounded:
		_stunt["air"] = float(_stunt["air"]) + delta
		if float(_stunt["air"]) > 0.4 and Engine.time_scale > 0.5:
			_slowmo = true
			Engine.time_scale = 0.45
	elif float(_stunt["air"]) > 0.25:
		_slowmo = false
		Engine.time_scale = 1.0
		var dist := Vector2(v.global_position.x - (_stunt["start"] as Vector3).x, v.global_position.z - (_stunt["start"] as Vector3).z).length()
		var id := "stunt_%d" % int(_stunt["i"])
		if dist > 22.0 and float(_stunt["air"]) > 0.9:
			if not id in Game.stunts_done:
				Game.stunts_done.append(id)
				Game.add_money(1000, "Трюк-прыжок")
				world.hud.big_message("ТРЮК ВЫПОЛНЕН! %d м" % int(dist), Color(1, 0.8, 0.3), 3.0)
				Audio.play("mission_pass", -6.0)
			else:
				world.hud.notify("Прыжок: %d м (уже засчитан)" % int(dist), 2.0)
		else:
			world.hud.notify("Недостаточно далеко: %d м" % int(dist), 2.0)
		_stunt = {}
	if not _stunt.is_empty() and (v.flooded or (grounded and v.global_position.distance_to(_stunt["start"]) > 60.0) or float(_stunt["air"]) > 8.0):
		_slowmo = false   # drove past the ramp, came down in the sea, fell off a cliff
		Engine.time_scale = 1.0
		_stunt = {}

# ----------------------------------------------------------------- races
func _start_race(r: Dictionary) -> void:
	if not Game.spend(int(r["fee"]), "Взнос за гонку"):
		return
	_race_running = true
	var m := Mission.new()
	m.id = String(r["id"])
	m.title = String(r["name"])
	m.world = world
	m.mm = world.missions
	world.missions.active = m
	world.hud.big_message(String(r["name"]).to_upper(), Color(1, 0.9, 0.5), 2.5)
	var st := _race_start(r)
	var pts: Array = [st[0]]
	for p in r["pts"]:
		pts.append(p)
	var cps := world.missions._race_route(pts)
	cps.append(st[0])
	var place := await world.missions.run_race(m, st[0], float(st[1]), cps, r["rivals"], "strela")
	m.done = true
	m.cleanup()
	world.missions.active = null
	_race_running = false
	if place == 1:
		Game.add_money(int(r["prize"]), "Победа в гонке")
		if not String(r["id"]) in Game.races_won:
			Game.races_won.append(String(r["id"]))
		world.hud.big_message("ПОБЕДА!", Color(0.3, 1.0, 0.4), 3.0)
		Audio.play("mission_pass", -2.0)
	elif place > 1:
		world.hud.big_message("%d-Е МЕСТО" % place, Color(1, 0.6, 0.3), 3.0)
		Audio.play("mission_fail", -4.0)
	else:
		world.hud.big_message("ГОНКА ПРЕРВАНА", Color(1, 0.4, 0.4), 3.0)

# ----------------------------------------------------------------- jobs
func _random_sidewalk(near: Vector3, min_d: float, max_d: float) -> Vector3:
	var gen := world.gen
	for k in 40:
		var a := randf() * TAU
		var d := randf_range(min_d, max_d)
		var p := near + Vector3(cos(a), 0, sin(a)) * d
		var key := Vector2i(floori(p.x / WorldGen.GRID), floori(p.z / WorldGen.GRID))
		if gen.cells.has(key):
			var c: Dictionary = gen.cells[key]
			var r: Rect2 = (c["slab"] as Rect2).grow(-1.5)
			# the point of the block's pavement nearest to p (it was a random spot on the block's north side, up to
			# ~200 m away: the robbery then ended at once with "the thief got away")
			var qx := clampf(p.x, r.position.x, r.end.x)
			var qz := clampf(p.z, r.position.y, r.end.y)
			var dl := qx - r.position.x
			var dr := r.end.x - qx
			var dt := qz - r.position.y
			var db := r.end.y - qz
			var m := minf(minf(dl, dr), minf(dt, db))
			if m == dl:
				qx = r.position.x
			elif m == dr:
				qx = r.end.x
			elif m == dt:
				qz = r.position.y
			else:
				qz = r.end.y
			var q := Vector3(qx, 0, qz)
			var dd := Vector2(q.x - near.x, q.z - near.z).length()
			if dd < min_d * 0.6 or dd > max_d * 1.4:
				continue
			q.y = gen.height_at(q.x, q.z) + 0.15
			return q
	return near + Vector3(50, 0, 50)

# ----------------------------------------------------------------- random events
func _events(pl: Player, delta: float) -> void:
	if event.is_empty() and (world.missions.active != null or job != "" or world.jobs.active() or Game.wanted > 0):
		return
	if event.is_empty():
		_event_t -= delta
		if _event_t <= 0.0:
			_event_t = randf_range(120.0, 240.0)
			if WorldGen.is_city(WorldGen.district_at(pl.global_position.x, pl.global_position.z)):
				_spawn_event()
		return
	var t := String(event["type"])
	event["time"] = float(event["time"]) - delta
	if float(event["time"]) <= 0.0:
		_end_event("")
		return
	match t:
		"thief":
			var thief: Ped = event["thief"]
			event["marker"] = [thief.global_position, Color(1, 0.3, 0.3), "!", "Вор"]
			if thief.health < 100.0 and not event.get("caught", false):
				event["caught"] = true
				thief.state = Ped.S.COWER
				thief.timer = 999.0
				world.hud.notify("Вы остановили вора! Верните сумку владелице.", 3.0)
			if event.get("caught", false):
				var victim: Ped = event["victim"]
				event["marker"] = [victim.global_position, Color(0.3, 1, 0.4), "!", "Владелица"]
				if pl.global_position.distance_to(victim.global_position) < 3.0:
					victim.play("wave")
					world.peds.show_bubble(victim, victim.bark("thanks"))
					Game.add_money(250, "Награда за сумку")
					_end_event("Сумка возвращена!")
			elif thief.global_position.distance_to(pl.global_position) > 200.0:
				_end_event("Вор скрылся")
		"chase":
			var crook_v: Variant = event["crook"]
			if not is_instance_valid(crook_v):
				_end_event("")
				return
			var crook: Vehicle = crook_v
			event["marker"] = [crook.global_position, Color(1, 0.3, 0.3), "!", "Преступник"]
			if crook.health <= 0.0 or crook.ai == null or (crook.linear_velocity.length() < 1.0 and crook.health < crook.max_health * 0.5):
				Game.add_money(500, "Помощь полиции")
				_end_event("Вы помогли задержать преступника! +$500")
			elif crook.global_position.distance_to(pl.global_position) > 400.0:
				_end_event("Преступник скрылся")

func _spawn_event() -> void:
	var pl := world.player
	var r := randf()
	if r < 0.55 or pl.vehicle == null:
		var pos := _random_sidewalk(pl.global_position, 30.0, 70.0)
		var victim := world.peds.spawn_npc(pos, Humanoid.random_look(RandomNumberGenerator.new(), 1.0), "event")
		victim.play("cower")
		var thief := world.peds.spawn_npc(pos + Vector3(2, 0, 0), Humanoid.random_look(RandomNumberGenerator.new(), 0.0), "event_thief")
		thief.state = Ped.S.FLEE
		thief.threat = pos
		thief.timer = 9999.0
		world.peds.show_bubble(victim, "Держи вора! Он украл мою сумку!")
		event = {"type": "thief", "victim": victim, "thief": thief, "time": 90.0}
		world.hud.notify("Случайное событие: уличное ограбление!", 3.0, Color(1, 0.6, 0.4))
	else:
		var rp := world.gen.nearest_road_point(pl.global_position + (-pl.global_basis.z) * 120.0)
		var pos2: Vector3 = (rp[2] as Vector3) + Vector3(0, 0.6, 0)
		var crook := world.spawner.spawn("bison", pos2, 0.0, Vehicle.Mode.DRIVEN, Color(0.2, 0.2, 0.2))
		crook.npc_driver = true
		var ai := VehicleAI.new()
		ai.set_flee(pl, 26.0)
		crook.ai = ai
		var cop := world.spawner.spawn("police", pos2 - Vector3(0, 0, 14), 0.0, Vehicle.Mode.DRIVEN)
		cop.npc_driver = true
		cop.siren_on = true
		var cai := VehicleAI.new()
		cai.set_pursue(crook, 30.0)
		cop.ai = cai
		event = {"type": "chase", "crook": crook, "cop": cop, "time": 120.0}
		world.hud.notify("Случайное событие: полиция преследует преступника — помогите остановить его!", 4.0, Color(1, 0.6, 0.4))

func _end_event(msg: String) -> void:
	for k in ["victim", "thief"]:
		if event.has(k) and is_instance_valid(event[k]):
			world.peds.recycle(event[k])
	for k2 in ["crook", "cop"]:
		if event.has(k2) and is_instance_valid(event[k2]):
			world.spawner.track_loose(event[k2])
			(event[k2] as Vehicle).ai = null
			(event[k2] as Vehicle).siren_on = false
	if msg != "":
		world.hud.notify(msg, 3.0)
	event = {}
