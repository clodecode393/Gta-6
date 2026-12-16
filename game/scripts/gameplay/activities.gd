class_name Activities
extends Node3D
## Side content: street races, taxi & delivery jobs, collectibles, stunt jumps, random events.

const RACES := [
	{"id": "race_downtown", "name": "Кольцо Даунтауна", "fee": 200, "prize": 1500, "start": Vector3(480, 0, 480), "pts": [Vector3(480, 0, -480), Vector3(-480, 0, -480), Vector3(-480, 0, 480)], "rivals": ["strela", "bison", "kronos"]},
	{"id": "race_coast", "name": "Береговой спринт", "fee": 300, "prize": 2500, "start": Vector3(2040, 0, 1500), "pts": [Vector3(2040, 0, -1200), Vector3(1440, 0, -1320)], "rivals": ["vesper", "strela", "volt"]},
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
var _t := 0.0
var _race_running := false
var shell_mat: StandardMaterial3D
var _race_cache := {}
var _deliv_cache := Vector3.INF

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
		out.append([_delivery_start(), Color(0.95, 0.6, 0.2), "Д", "Работа: доставка еды"])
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
	items.append({"text": "Такси: сядьте в любое такси и нажмите J", "act": func() -> void: pass})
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

func _delivery_start() -> Vector3:
	if _deliv_cache != Vector3.INF:
		return _deliv_cache
	var p: Dictionary = world.gen.poi_by_id.get("food_0", {})
	var f: Vector2 = p.get("face", Vector2(0, 1))
	_deliv_cache = (p.get("pos", Vector3.ZERO) as Vector3) + Vector3(f.x, 0, f.y) * 4.0
	return _deliv_cache

func _physics_process(delta: float) -> void:
	var pl := world.player
	if pl == null or pl.dead:
		return
	_t -= delta
	_collect(pl)
	_stunts(pl, delta)
	_jobs(pl, delta)
	_events(pl, delta)

func _unhandled_input(event_in: InputEvent) -> void:
	var pl := world.player
	if pl == null or world.hud.menu_open():
		return
	if event_in.is_action_pressed("cancel_job"):
		if job != "":
			_end_job("Работа завершена")
		elif pl.vehicle and pl.vehicle.model_id == "taxi" and world.missions.active == null:
			_start_taxi()
	elif event_in.is_action_pressed("interact") and world.missions.active == null and job == "" and not _race_running:
		for r in RACES:
			if pl.global_position.distance_to(_race_start(r)[0]) < 8.0:
				get_viewport().set_input_as_handled()
				_start_race(r)
				return
		if pl.global_position.distance_to(_delivery_start()) < 4.0:
			get_viewport().set_input_as_handled()
			_start_delivery()

func _process(_d: float) -> void:
	var pl := world.player
	if pl == null or world.missions.active != null or job != "" or _race_running:
		return
	if not world.interactions.current.is_empty():
		return
	for r in RACES:
		if pl.global_position.distance_to(_race_start(r)[0]) < 8.0:
			world.hud.set_prompt("Уличная гонка «%s»: взнос $%d, приз $%d" % [r["name"], r["fee"], r["prize"]])
	if pl.global_position.distance_to(_delivery_start()) < 4.0:
		world.hud.set_prompt("Подработка: доставка еды на скутере")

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
	if v == null or not v.kind in ["car", "bike"]:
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
			Engine.time_scale = 0.45
	elif float(_stunt["air"]) > 0.25:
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
	elif v.global_position.distance_to(_stunt["start"]) > 60.0:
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
			var q := Vector3(r.position.x + randf() * r.size.x, 0, r.position.y)
			q.y = gen.height_at(q.x, q.z) + 0.15
			return q
	return near + Vector3(50, 0, 50)

func _start_taxi() -> void:
	job = "taxi"
	job_data = {"stage": "pickup", "earned": 0, "fares": 0}
	world.hud.notify("Работа таксиста начата. J — закончить.", 3.0, Color(1, 0.85, 0.2))
	Audio.play_voice("job_taxi_01")
	_next_fare()

func _next_fare() -> void:
	var pl := world.player
	var pos := _random_sidewalk(pl.global_position, 120.0, 350.0)
	var npc := world.peds.spawn_npc(pos, Humanoid.random_look(RandomNumberGenerator.new()), "fare")
	npc.play("wave")
	job_data["npc"] = npc
	job_data["stage"] = "pickup"
	job_data["target"] = pos
	job_data["marker"] = [pos, Color(0.3, 0.8, 1.0), "П", "Пассажир"]

func _start_delivery() -> void:
	job = "delivery"
	job_data = {"stage": "deliver", "earned": 0, "count": 0}
	var st := _delivery_start()
	var rp := world.gen.nearest_road_point(st)
	var bike := world.spawner.spawn("skat", (rp[2] as Vector3) + Vector3(0, 0.6, 0), 0.0, Vehicle.Mode.DRIVEN, Color(0.9, 0.4, 0.1))
	bike.set_meta("free", true)
	job_data["bike"] = bike
	world.hud.notify("Доставка еды начата. Садитесь на скутер. J — закончить.", 4.0, Color(1, 0.7, 0.3))
	Audio.play_voice("job_deliv_01")
	_next_delivery()

func _next_delivery() -> void:
	var pl := world.player
	var best := Vector3.ZERO
	for k in 30:
		var b: Dictionary = world.gen.buildings[randi() % world.gen.buildings.size()]
		var c := (b["rect"] as Rect2).get_center()
		var p := Vector3(c.x, float(b["y0"]), c.y)
		var d := p.distance_to(pl.global_position)
		if d > 300.0 and d < 1200.0 and int(b["style"]) in [WorldGen.BS.HOUSE, WorldGen.BS.APARTMENT, WorldGen.BS.BRICK]:
			var f: Vector2 = b.get("face", Vector2(0, -1))
			var r: Rect2 = b["rect"]
			best = Vector3(c.x + f.x * (r.size.x * 0.5 + 3.0), float(b["y0"]), c.y + f.y * (r.size.y * 0.5 + 3.0))
			break
	if best == Vector3.ZERO:
		best = _random_sidewalk(pl.global_position, 300.0, 800.0)
	job_data["target"] = best
	job_data["time"] = 25.0 + best.distance_to(pl.global_position) / 9.0
	job_data["marker"] = [best, Color(1.0, 0.6, 0.2), "Д", "Адрес доставки"]

func _end_job(msg: String) -> void:
	if job_data.has("npc") and is_instance_valid(job_data["npc"]):
		world.peds.recycle(job_data["npc"])
	world.hud.notify("%s. Заработано: $%d" % [msg, int(job_data.get("earned", 0))], 4.0, UIStyle.MONEY)
	world.hud.set_objective("")
	job = ""
	job_data = {}
	Game.stats["jobs"] = int(Game.stats["jobs"]) + 1

func _jobs(pl: Player, delta: float) -> void:
	if job == "":
		return
	if job == "taxi":
		if pl.vehicle == null or pl.vehicle.model_id != "taxi":
			_end_job("Вы покинули такси")
			return
		var tgt: Vector3 = job_data["target"]
		if job_data["stage"] == "pickup":
			world.hud.set_objective("Заберите пассажира", tgt)
			if pl.global_position.distance_to(tgt) < 10.0 and absf(pl.vehicle.speed) < 2.0:
				var npc: Ped = job_data["npc"]
				world.peds.recycle(npc)
				job_data.erase("npc")
				var dest := _random_sidewalk(pl.global_position, 400.0, 1400.0)
				job_data["stage"] = "drive"
				job_data["target"] = dest
				job_data["dist"] = pl.global_position.distance_to(dest)
				job_data["time"] = 30.0 + float(job_data["dist"]) / 10.0
				job_data["marker"] = [dest, Color(1, 0.85, 0.2), "Т", "Пункт назначения"]
				world.hud.notify("Пассажир: «В %s, пожалуйста!»" % WorldGen.DISTRICT_NAMES[WorldGen.district_at(dest.x, dest.z)], 3.0)
		else:
			job_data["time"] = float(job_data["time"]) - delta
			world.hud.set_objective("Довезите пассажира (%d с)" % maxi(int(job_data["time"]), 0), tgt)
			if pl.global_position.distance_to(tgt) < 12.0 and absf(pl.vehicle.speed) < 2.0:
				var pay := 15 + int(float(job_data["dist"]) * 0.04) + (maxi(int(job_data["time"]), 0) if float(job_data["time"]) > 0.0 else 0)
				Game.add_money(pay, "Такси")
				job_data["earned"] = int(job_data["earned"]) + pay
				job_data["fares"] = int(job_data["fares"]) + 1
				Audio.play("cash", -4.0)
				_next_fare()
	elif job == "delivery":
		var bike: Vehicle = job_data.get("bike")
		if not is_instance_valid(bike) or bike.health <= 0.0:
			_end_job("Скутер разбит")
			return
		var tgt2: Vector3 = job_data["target"]
		if pl.vehicle != bike:
			world.hud.set_objective("Сядьте на скутер доставки", bike.global_position)
			job_data["marker"] = [bike.global_position, Color(0.3, 0.8, 1.0), "С", "Скутер"]
			return
		job_data["marker"] = [tgt2, Color(1.0, 0.6, 0.2), "Д", "Адрес доставки"]
		job_data["time"] = float(job_data["time"]) - delta
		world.hud.set_objective("Доставьте заказ (%d с)" % maxi(int(job_data["time"]), 0), tgt2)
		if float(job_data["time"]) < -30.0:
			_end_job("Заказ остыл")
			return
		if pl.global_position.distance_to(tgt2) < 9.0:
			var pay2 := 40 + maxi(int(job_data["time"]) * 2, 0)
			Game.add_money(pay2, "Доставка")
			job_data["earned"] = int(job_data["earned"]) + pay2
			Audio.play("cash", -4.0)
			_next_delivery()

# ----------------------------------------------------------------- random events
func _events(pl: Player, delta: float) -> void:
	if event.is_empty() and (world.missions.active != null or job != "" or Game.wanted > 0):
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
			var crook: Vehicle = event["crook"]
			if not is_instance_valid(crook):
				_end_event("")
				return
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
