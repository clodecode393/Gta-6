class_name MissionManager
extends Node
## Story campaign: mission givers, start/fail/pass flow and the scripted missions (chapter 1: Kane and
## Holt; chapter 2: the «Ла Сомбра» gang, with the island, the high-speed train, the metro and the bank).

const STORY := [
	{"id": "story_1", "title": "Возвращение домой", "giver": "ray", "reward": 500},
	{"id": "story_2", "title": "Чистая работа", "giver": "ray", "reward": 2000},
	{"id": "story_3", "title": "Должники", "giver": "ray", "reward": 1500},
	{"id": "story_4", "title": "Хвост", "giver": "ray", "reward": 1000},
	{"id": "story_5", "title": "Ночная гонка", "giver": "nina", "reward": 3000},
	{"id": "story_6", "title": "Высота", "giver": "nina", "reward": 5000},
	{"id": "story_7", "title": "Груз с моря", "giver": "nina", "reward": 4000},
	{"id": "story_8", "title": "Предательство", "giver": "ray", "reward": 0},
	{"id": "story_9", "title": "Компромат", "giver": "nina", "reward": 8000},
	{"id": "story_10", "title": "Последний рейс", "giver": "nina", "reward": 25000},
	{"id": "story_11", "title": "Новые хозяева", "giver": "nina", "reward": 6000, "chapter": "ГЛАВА 2: «ЛА СОМБРА»"},
	{"id": "story_12", "title": "Экспресс до Пуэбло", "giver": "ray", "reward": 5000},
	{"id": "story_13", "title": "Под землёй", "giver": "nina", "reward": 4000},
	{"id": "story_14", "title": "Мираж", "giver": "ray", "reward": 8000},
	{"id": "story_15", "title": "Пятница", "giver": "nina", "reward": 50000},
	{"id": "story_16", "title": "Конвой", "giver": "nina", "reward": 8000, "chapter": "ГЛАВА 3: «ВОЗВРАЩЕНИЕ ХОЛТА»"},
	{"id": "story_17", "title": "Небесный курьер", "giver": "ray", "reward": 7000},
	{"id": "story_18", "title": "Оборона", "giver": "ray", "reward": 6000},
	{"id": "story_19", "title": "Мотокросс", "giver": "nina", "reward": 5000},
	{"id": "story_20", "title": "Сирена", "giver": "nina", "reward": 30000},
]

var world: GameWorld
var active: Mission = null
var suppress_police := false
var _prompt_t := 0.0
var near_giver := false

func setup(w: GameWorld) -> void:
	world = w

func giver_pos(g: String) -> Vector3:
	if g == "ray":
		return _front("autoshop_castillo")
	return _front("beach_hideout", 0.0)

func _front(id: String, d := 4.0) -> Vector3:
	var p: Dictionary = world.gen.poi_by_id.get(id, {})
	var f: Vector2 = p.get("face", Vector2(0, 1))
	return (p.get("pos", Vector3.ZERO) as Vector3) + Vector3(f.x, 0, f.y) * d

func next_story() -> Dictionary:
	if Game.story_index >= STORY.size():
		return {}
	return STORY[Game.story_index]

func map_markers() -> Array:
	var out := []
	if active:
		out.append_array(active.markers)
		return out
	var n := next_story()
	if not n.is_empty():
		var g := String(n["giver"])
		out.append([giver_pos(g), Color(1.0, 0.55, 0.2) if g == "ray" else Color(1.0, 0.45, 0.85), "Р" if g == "ray" else "Н", "Миссия: " + String(n["title"])])
	return out

func timer_text() -> String:
	if active and active.timer_left >= 0.0:
		return "%d:%02d" % [int(active.timer_left) / 60, int(active.timer_left) % 60]
	return ""

func phone_items() -> Array:
	var items := []
	for i in STORY.size():
		var s: Dictionary = STORY[i]
		var st := "✓ " if i < Game.story_index else ("▶ " if i == Game.story_index else "• ")
		items.append({"text": "%sСюжет %d: %s" % [st, i + 1, s["title"]], "act": func() -> void:
			if i == Game.story_index:
				world.hud.close_menu()
				world.hud.set_waypoint(giver_pos(String(s["giver"])))})
	return items

func start_story_if_needed() -> void:
	if Game.story_index == 0 and active == null:
		await get_tree().create_timer(2.0).timeout
		start(0)

func _process(delta: float) -> void:
	if active:
		if active.timer_left >= 0.0:
			active.timer_left -= delta
			if active.timer_left <= 0.0:
				active.fail("Время вышло")
		for c in active.checks:
			var r: String = c.call()
			if r != "":
				active.fail(r)
				break
		return
	near_giver = false
	var n := next_story()
	if n.is_empty() or world.player == null or world.player.dead or world.respawning:
		return
	var gp := giver_pos(String(n["giver"]))
	var d := world.player.global_position.distance_to(gp)
	near_giver = d < 5.0
	if near_giver and world.interactions.current.is_empty():
		world.hud.set_prompt("Начать миссию «%s»" % n["title"])

func _unhandled_input(event: InputEvent) -> void:
	if active and world.player and world.player.cutscene and (event.is_action_pressed("jump") or event.is_action_pressed("interact") or event.is_action_pressed("attack")):
		get_viewport().set_input_as_handled()
		active.skip = true
		return
	if active == null and near_giver and event.is_action_pressed("interact") and world.player.input_enabled and world.interactions.current.is_empty() and not world.hud.menu_open():
		get_viewport().set_input_as_handled()
		near_giver = false
		start(Game.story_index)

func start(index: int) -> void:
	if active != null or index >= STORY.size():
		return
	var s: Dictionary = STORY[index]
	var m := Mission.new()
	m.id = s["id"]
	m.title = s["title"]
	m.mm = self
	m.world = world
	active = m
	if s.has("chapter"):
		world.hud.big_message(String(s["chapter"]), Color(0.95, 0.7, 0.35), 3.0)
		await get_tree().create_timer(3.2).timeout
		if m.failed:
			_failed(m)   # arrested or shot under the chapter's title
			return
	world.hud.big_message(String(s["title"]).to_upper(), Color(1.0, 0.85, 0.4), 3.0)
	Audio.play("notify", -4.0)
	var ok: bool = await call("_m%d" % (index + 1), m)
	if m.failed or not ok:
		_failed(m)
	else:
		_passed(m, s)

func _passed(m: Mission, s: Dictionary) -> void:
	m.done = true
	m.cleanup()
	active = null
	suppress_police = false
	Game.story_index += 1
	Game.missions_done.append(m.id)
	Game.stats["missions"] = int(Game.stats["missions"]) + 1
	world.hud.big_message("МИССИЯ ВЫПОЛНЕНА", Color(1.0, 0.8, 0.2), 4.0)
	Audio.play("mission_pass", -2.0)
	if int(s["reward"]) > 0:
		Game.add_money(int(s["reward"]), "Миссия: " + String(s["title"]))
	await get_tree().create_timer(1.0).timeout
	if world.try_save(0):
		pass

func _failed(m: Mission) -> void:
	var reason := m.fail_reason if m.fail_reason != "" else "Миссия провалена"
	if is_instance_valid(m.cam):
		m.end_cutscene()
	m.cleanup()
	active = null
	suppress_police = false
	Audio.stop_voice()
	world.hud.big_message("МИССИЯ ПРОВАЛЕНА", Color(1.0, 0.3, 0.3), 4.0)
	world.hud.notify(reason, 4.0, Color(1, 0.6, 0.6))
	Audio.play("mission_fail", -2.0)

func fail_active(reason: String) -> void:
	if active:
		active.fail(reason)

## E at one of the active mission's own interaction points (Mission.add_point)
func mission_action(name: String) -> void:
	if active:
		active.flags[name] = true

## G (detonate) while a mission charge is planted and nothing of the player's own is out there
func detonate_mission() -> bool:
	if active and active.flags.has("vault") and not active.flags.has("detonate"):
		active.flags["detonate"] = true
		return true
	return false

# ====================================================================== missions
func _ray_npc(m: Mission) -> Ped:
	var look := {"body": "m", "skin": Humanoid.SKIN_TONES[2], "hair": "bald", "hair_color": Color(0.3, 0.3, 0.3), "shirt": Color(0.35, 0.3, 0.25),
		"pants": Color(0.2, 0.22, 0.3), "shoes": Color(0.1, 0.1, 0.1), "sleeves": 2, "legs": 1, "hat": true, "hat_color": Color(0.6, 0.15, 0.1), "height": 1.0}
	var p := m.spawn_npc(_front("autoshop_castillo", 2.0), look)
	p.play("talk")
	return p

func _nina_npc(m: Mission, pos: Vector3) -> Ped:
	var look := {"body": "f", "skin": Humanoid.SKIN_TONES[3], "hair": "bun", "hair_color": Color(0.08, 0.06, 0.05), "shirt": Color(0.9, 0.3, 0.55),
		"pants": Color(0.1, 0.1, 0.12), "shoes": Color(0.9, 0.9, 0.9), "sleeves": 0, "legs": 1, "hat": false, "height": 1.0}
	var p := m.spawn_npc(pos, look)
	p.play("talk")
	return p

func _cut_at(m: Mission, ids: Array, npc: Node3D) -> bool:
	var pl := m.player()
	var a := npc.global_position + Vector3(0, 1.6, 0)
	var b := pl.global_position + Vector3(0, 1.6, 0)
	var mid := (a + b) * 0.5
	var side := (b - a).cross(Vector3.UP)
	if side.length() < 0.2:
		side = pl.global_basis.x
	side = side.normalized()
	if npc is Ped:
		(npc as Ped)._face(pl.global_position - npc.global_position)
	return await m.cutscene(ids, mid + side * 4.5 + Vector3(0, 0.4, 0), mid)

func _m1(m: Mission) -> bool:
	var pl := m.player()
	Audio.play("phone_ring", -4.0)
	if not await m.wait(1.5): return false
	if not await m.say_all(["m1_01", "m1_02", "m1_03"]): return false
	var rp := m.road_near(pl.global_position + Vector3(8, 0, 8))
	var car := m.spawn_vehicle("mirado", rp[0], rp[1], Color(0.15, 0.3, 0.55))
	car.set_meta("free", true)
	m.markers = [[car.global_position, Color(0.3, 0.8, 1.0), "М", "Ваша машина"]]
	if not await m.wait_until(func() -> bool: return pl.vehicle == car, "Сядьте в машину у обочины (F)", car.global_position): return false
	m.markers = []
	m.checks.append(func() -> String: return "Машина уничтожена" if not is_instance_valid(car) or car.health <= 0.0 else "")
	if not await m.goto(giver_pos("ray"), 12.0, "Езжайте в мастерскую «Кастильо Кастомс»", true): return false
	if not await m.wait_until(func() -> bool: return pl.vehicle == null or absf(pl.vehicle.speed) < 1.5, "Остановитесь"): return false
	var ray := _ray_npc(m)
	if not await _cut_at(m, ["m1_04", "m1_05", "m1_06"], ray): return false
	if not Game.has_property("safehouse_rustside"):
		Game.owned_properties.append("safehouse_rustside")
	car.owned_id = -1
	var rec := Game.add_owned_vehicle("mirado", car.color1, car.color2)
	car.owned_id = int(rec["id"])
	world.spawner.owned_spawned[car.owned_id] = car
	m.spawned.erase(car)
	car.remove_meta("mission")   # his own car from now on (garages refuse mission cars)
	Game.notify.emit("Машина «Мирадо Седан» теперь ваша. Квартира рядом — точка сохранения.", 5.0)
	return true

func _m2(m: Mission) -> bool:
	var pl := m.player()
	var ray := _ray_npc(m)
	if not await _cut_at(m, ["m2_01", "m2_02", "m2_03"], ray): return false
	# pick a mansion in the hills
	var target := Vector3(1300, 0, -2000)
	for b in world.gen.buildings:
		if b.has("gone"):
			continue
		if int(b["district"]) == WorldGen.D.HILLS and b.get("pool", false):
			var r: Rect2 = b["rect"]
			target = Vector3(r.get_center().x, float(b["y0"]), r.end.y + 5.0 if (b.get("face", Vector2(0, 1)) as Vector2).y > 0 else r.position.y - 5.0)
			break
	var rp := m.road_near(target)
	var car := m.spawn_vehicle("vesper", rp[0], rp[1], Color(0.75, 0.05, 0.05))
	car.set_mode(Vehicle.Mode.PARKED)
	m.checks.append(func() -> String: return "Машина разбита!" if not is_instance_valid(car) or car.health < 550.0 else "")
	if not await m.goto(car.global_position, 40.0, "Найдите красный «Веспер GT» в Эльдорадо-Хиллз", false, "А"): return false
	m.markers = [[car.global_position, Color(0.3, 0.8, 1.0), "А", "Веспер GT"]]
	if not await m.wait_until(func() -> bool: return pl.vehicle == car, "Угоните машину (F)", car.global_position): return false
	m.markers = []
	world.police.crime("car_theft", car.global_position, 1.0)
	Game.set_wanted(2)
	world.hud.notify("Соседи вызвали полицию!", 3.0)
	if not await m.wait_until(func() -> bool: return Game.wanted == 0, "Оторвитесь от полиции (без серьёзных повреждений)"): return false
	if not await m.goto(giver_pos("ray"), 12.0, "Пригоните «Веспер» в мастерскую Рэя", true): return false
	if not await m.wait_until(func() -> bool: return pl.vehicle == null, "Выйдите из машины (F)"): return false
	ray = _ray_npc(m)
	if not await _cut_at(m, ["m2_04"], ray): return false
	return true

func _m3(m: Mission) -> bool:
	var pl := m.player()
	if not await m.say("m3_01"): return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var spots := []
	var keys := world.gen.cells.keys()
	keys.sort()
	for k in keys:
		var c: Dictionary = world.gen.cells[k]
		if int(c["district"]) in [WorldGen.D.RUSTSIDE, WorldGen.D.SOUTHSIDE] and String(c["kind"]) == "block" and rng.randf() < 0.02:
			var r: Rect2 = (c["slab"] as Rect2).grow(-1.8)
			spots.append(Vector3(r.position.x, float(c["y"]) + 0.15, r.get_center().y))
		if spots.size() >= 3:
			break
	for i in 3:
		var pos: Vector3 = spots[i] if i < spots.size() else pl.global_position + Vector3(50 * (i + 1), 0, 0)
		var npc := m.spawn_npc(pos, Humanoid.random_look(rng, 0.0))
		npc.play("phone")
		if not await m.goto(pos, 14.0 if i == 2 else 3.0, "Найдите должника №%d" % (i + 1), false, "$"): return false
		if i < 2:
			npc._face(pl.global_position - npc.global_position)
			npc.play("talk")
			if not await m.say("m3_02"): return false
			world.hud.notify("Долг собран (для Рэя)", 2.0)
		else:
			if not await m.say("m3_03"): return false
			npc.state = Ped.S.FLEE
			npc.threat = pl.global_position
			npc.timer = 9999.0
			npc.speed = 4.0
			m.checks.append(func() -> String: return "Должник погиб! Рэю он нужен живым." if npc.state == Ped.S.DEAD else "")
			m.checks.append(func() -> String: return "Должник скрылся" if npc.global_position.distance_to(pl.global_position) > 180.0 else "")
			if not await m.wait_until(func() -> bool:
				m.markers = [[npc.global_position, Color(1, 0.3, 0.3), "!", "Должник"]]
				return npc.health < 100.0, "Догоните должника и проучите его (ЛКМ)"): return false
			m.checks.clear()
			npc.state = Ped.S.HANDS_UP
			npc.timer = 9999.0
			if not await m.say("m3_04"): return false
	m.markers = []
	if not await m.goto(giver_pos("ray"), 6.0, "Вернитесь к Рэю"): return false
	if not await m.say("m3_05"): return false
	return true

func _m4(m: Mission) -> bool:
	var pl := m.player()
	var ray := _ray_npc(m)
	if not await _cut_at(m, ["m4_01"], ray): return false
	var dest := m.poi_front("port_warehouse", 4.0)
	# the van stops on the street in front of the warehouse: the last metres to the door are off the
	# road, between parked cars, and the van kept trying to squeeze through there
	var stop: Vector3 = m.road_near(dest, 0.0)[0]
	var rp := m.road_toward(_front("autoshop_castillo", 30.0), stop)
	var truck := m.spawn_vehicle("courier", rp[0], rp[1], Color(0.85, 0.85, 0.82))
	var ai := VehicleAI.new()
	ai.set_goto(stop, 18.0)   # ~65 km/h cruising (it crawled at 43 km/h, ~30 on average)
	truck.ai = ai
	truck.npc_driver = true
	if pl.vehicle == null:
		var rp2 := m.road_near(_front("autoshop_castillo", 14.0), 2.0)
		m.spawn_vehicle("bee", rp2[0], rp2[1])
	var close_t := [0.0]
	m.checks.append(func() -> String:
		if not is_instance_valid(truck) or truck.health <= 0.0:
			return "Фургон уничтожен"
		var d := truck.global_position.distance_to(pl.global_position)
		if d < 14.0:
			close_t[0] += world.get_process_delta_time()
		else:
			close_t[0] = 0.0
		if close_t[0] > 3.0:
			Audio.play_voice("m4_fail_close")
			return "Водитель вас заметил"
		if d > 260.0:
			Audio.play_voice("m4_fail_lost")
			return "Вы упустили фургон"
		return "")
	if not await m.wait_until(func() -> bool:
		m.markers = [[truck.global_position, Color(0.3, 0.8, 1.0), "Ф", "Фургон"]]
		var d2 := truck.global_position.distance_to(pl.global_position)
		world.hud.set_objective("Следуйте за фургоном на расстоянии (%d м)" % int(d2), truck.global_position)
		return ai.arrived or truck.global_position.distance_to(stop) < 25.0 or truck.global_position.distance_to(dest) < 25.0, ""): return false
	m.checks.clear()
	m.markers = []
	var holt_look := {"body": "m", "skin": Humanoid.SKIN_TONES[0], "hair": "short", "hair_color": Color(0.5, 0.35, 0.2), "shirt": Color(0.6, 0.6, 0.55),
		"pants": Color(0.15, 0.15, 0.17), "shoes": Color(0.1, 0.06, 0.04), "sleeves": 2, "legs": 1, "hat": false, "height": 1.05}
	if not await m.wait_until(func() -> bool: return pl.global_position.distance_to(dest) < 30.0, "Подойдите к складу", dest): return false
	var holt := m.spawn_npc(pl.global_position + (dest - pl.global_position).normalized() * 3.0 + Vector3(0, 0.1, 0), holt_look)
	if not await _cut_at(m, ["m4_02", "m4_03", "m4_04", "m4_05"], holt): return false
	return true

func _race_route(points: Array, loop := true) -> Array:
	var cps := []
	for i in (points.size() if loop else points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i + 1) % points.size()]
		var path := world.gen.route(a, b)
		var acc := 999.0
		var prev := Vector3.INF
		for p in path:
			if prev != Vector3.INF:
				acc += prev.distance_to(p)
			prev = p
			if acc > 140.0:
				cps.append(p + Vector3(0, 1, 0))
				acc = 0.0
	return cps

## shared race runner (story & street races). Returns finishing place (1 = win) or 0 if failed.
func run_race(m: Mission, start: Vector3, yaw: float, cps: Array, rivals: Array, player_model: String, force := false) -> int:
	var pl := m.player()
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(-fwd.z, 0, fwd.x)
	var car: Vehicle = pl.vehicle
	if force or car == null or car.kind != "car":
		if force and pl.vehicle != null:
			pl.exit_vehicle(true)   # this race is on the given machine (a motocross bike), not on the player's car
		car = m.spawn_vehicle(player_model, start + right * 2.5, yaw)
	else:
		car.global_transform = Transform3D(Basis(Vector3.UP, yaw), start + right * 2.5 + Vector3(0, 0.6, 0))
	var racers: Array[Vehicle] = []
	for i in rivals.size():
		var model: String = rivals[i]
		if model == player_model:
			model = ["vesper", "bison", "kronos", "volt"][i % 4]
		var v := m.spawn_vehicle(model, start - right * 2.5 - fwd * (i * 7.0) + Vector3(0, 0.1, 0), yaw)
		v.npc_driver = true
		racers.append(v)
	if pl.vehicle != car:
		m.markers = [[car.global_position, Color(0.3, 0.8, 1.0), "М", "Ваша машина"]]
		if not await m.wait_until(func() -> bool: return (pl.vehicle == car) if force else (pl.vehicle != null and pl.vehicle.kind in ["car", "bike"]),
				"Сядьте на мотоцикл (F)" if car.kind == "bike" else "Сядьте в машину (F)", car.global_position): return 0
		m.markers = []
		if pl.vehicle != car:
			# the player took another car (maybe a rival's): race with it, the spare car takes the rival slot
			var taken := pl.vehicle
			if racers.has(taken):
				racers.erase(taken)
				racers.append(car)
				car.npc_driver = true
			car = taken
		# line up on the start
		car.global_transform = Transform3D(Basis(Vector3.UP, yaw), start + right * 2.5 + Vector3(0, 0.6, 0))
		car.linear_velocity = Vector3.ZERO
	pl.input_enabled = false
	for k in [3, 2, 1]:
		world.hud.big_message(str(k), Color.WHITE, 0.9)
		Audio.play("beep_low", -2.0)
		if not await m.wait(1.0): return 0
	world.hud.big_message("СТАРТ!", Color(0.3, 1.0, 0.4), 1.2)
	Audio.play("beep_high", -2.0)
	pl.input_enabled = true
	for v in racers:
		var ai := VehicleAI.new()
		ai.set_race(cps, 75.0)
		ai.aggressive = 0.7
		v.ai = ai
	var idx := 0
	var finished_rivals := 0
	var rival_done := {}
	while idx < cps.size():
		var cp: Vector3 = cps[idx]
		var nxt: Vector3 = cps[mini(idx + 1, cps.size() - 1)]
		m.markers = [[cp, Color(1.0, 0.85, 0.2), str(idx + 1), "Чекпоинт"], [nxt, Color(1.0, 0.85, 0.2, 0.5), "", ""]]
		world.hud.set_objective("Гонка: чекпоинт %d / %d" % [idx + 1, cps.size()], cp)
		if not await m.frame():
			return 0
		if pl.vehicle == null:
			m.fail("Вы покинули машину")
			return 0
		if pl.global_position.distance_to(cp) < 16.0:
			idx += 1
			Audio.play("checkpoint", -4.0)
		for v in racers:
			if is_instance_valid(v) and v.ai and v.ai.cp_index >= cps.size() and not rival_done.has(v):
				rival_done[v] = true
				finished_rivals += 1
	m.markers = []
	for v in racers:
		if is_instance_valid(v) and v.ai:
			v.ai.goal = VehicleAI.Goal.STOP
	return finished_rivals + 1

func _m5(m: Mission) -> bool:
	var pl := m.player()
	var nina := _nina_npc(m, giver_pos("nina") + Vector3(0, 0.1, 1.5))
	if not await _cut_at(m, ["m5_01", "m5_02", "m5_03"], nina): return false
	if Game.time_hours > 6.0 and Game.time_hours < 20.0:
		Game.time_hours = 21.5
	var start := m.road_near(Vector3(2040, 0, 400))
	var cps := _race_route([start[0], Vector3(1200, 0, -600), Vector3(240, 0, -240), Vector3(600, 0, 840), Vector3(1800, 0, 900)])
	cps.append(start[0])
	var place := await run_race(m, start[0], start[1], cps, ["vesper", "bison", "kronos"], "strela")
	if place == 0:
		return false
	if place > 1:
		Audio.play_voice("m5_fail")
		m.fail("Вы пришли %d-м" % place)
		return false
	nina.global_position = pl.global_position + Vector3(3, 0, 3)
	if not await _cut_at(m, ["m5_04"], nina): return false
	return true

func _m6(m: Mission) -> bool:
	var pl := m.player()
	if not await m.say_all(["m6_01", "m6_02"]): return false
	var kt: Dictionary = world.gen.poi_by_id.get("kane_tower", {})
	var roof: Vector3 = kt.get("roof", pl.global_position)
	var heli: Vehicle = null
	for k in world.spawner.specials.keys():
		if k == "heli_kane" and is_instance_valid(world.spawner.specials[k]):
			heli = world.spawner.specials[k]
	if heli == null:
		heli = m.spawn_vehicle("kolibri", roof + Vector3(0, 0.6, 0), 0.0, Color(0.1, 0.1, 0.12))
	heli.set_meta("free", true)
	if not await m.goto(m.poi_pos("kane_tower"), 3.0, "Войдите в башню Кейна и поднимитесь на крышу (E)", false, "К"): return false
	# interiors are built high above the map: being up there inside the lobby is not being on the roof
	if not await m.wait_until(func() -> bool: return world.interactions.inside == null and pl.global_position.y > roof.y - 20.0, "Лифт на крышу внутри (E)"): return false
	if not is_instance_valid(heli):
		heli = m.spawn_vehicle("kolibri", roof + Vector3(0, 0.6, 0), 0.0, Color(0.1, 0.1, 0.12))
	m.markers = [[heli.global_position, Color(0.3, 0.8, 1.0), "В", "Вертолёт"]]
	if not await m.wait_until(func() -> bool: return pl.vehicle == heli, "Сядьте в вертолёт (F). Shift — вверх, Ctrl — вниз, WASD — полёт", heli.global_position): return false
	Game.set_wanted(1)
	var hangar := m.poi_pos("hangar")
	m.checks.append(func() -> String: return "Вертолёт уничтожен" if not is_instance_valid(heli) or heli.health <= 0.0 else "")
	if not await m.goto(hangar, 40.0, "Летите к ангару в аэропорту", true, "В"): return false
	if not await m.wait_until(func() -> bool:
		var h := heli.global_position.y - world.gen.height_at(heli.global_position.x, heli.global_position.z)
		return h < 2.5 and heli.linear_velocity.length() < 2.0, "Посадите вертолёт у ангара", hangar): return false
	if not await m.say("m6_03"): return false
	return true

func _m7(m: Mission) -> bool:
	var pl := m.player()
	if not await m.say("m7_01"): return false
	var marina := m.poi_pos("marina")
	var boat_pos := marina + Vector3(70, 0, 16)
	var bd := 1e9
	for b in world.builder.landmarks.boat_spawns:
		var d := (b[0] as Vector3).distance_to(marina)
		if d < bd:
			bd = d
			boat_pos = b[0]
	boat_pos.y = 0.6
	world.spawner.clear_spot(boat_pos, 6.0)   # the boat moored at that berth (the mission's boat landed on top of it)
	var boat := m.spawn_vehicle("mako", boat_pos, PI * 0.5, Color(0.9, 0.9, 0.95))
	boat.set_mode(Vehicle.Mode.WRECK)
	m.markers = [[boat.global_position, Color(0.3, 0.8, 1.0), "К", "Катер"]]
	if not await m.wait_until(func() -> bool: return pl.vehicle == boat, "Сядьте в катер у причала яхт-клуба (F)", boat.global_position): return false
	m.markers = []
	var ship := Vector3(WorldGen.coast_x(-900.0) + 700.0, 0.5, -900.0)
	var crate := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 1.0, 1.5)
	crate.mesh = bm
	world.add_child(crate)
	crate.global_position = ship
	m.spawned.append(crate)
	if not await m.goto(ship, 10.0, "Заберите груз в открытом море", true, "Г"): return false
	crate.visible = false
	Audio.play("pickup", -2.0)
	if not await m.say("m7_02"): return false
	Game.set_wanted(2)
	if not await m.goto(m.poi_pos("beach_hideout"), 25.0, "Доставьте груз Нине на пляж", false, "Н"): return false
	if not await m.say("m7_03"): return false
	return true

func _m8(m: Mission) -> bool:
	var pl := m.player()
	if not await m.say("m8_01"): return false
	if not await m.goto(giver_pos("ray"), 6.0, "Приезжайте в мастерскую Рэя"): return false
	var ray := _ray_npc(m)
	if not await _cut_at(m, ["m8_02"], ray): return false
	var holt_look := {"body": "m", "skin": Humanoid.SKIN_TONES[0], "hair": "short", "hair_color": Color(0.5, 0.35, 0.2), "shirt": Color(0.6, 0.6, 0.55),
		"pants": Color(0.15, 0.15, 0.17), "shoes": Color(0.1, 0.06, 0.04), "sleeves": 2, "legs": 1, "hat": false, "height": 1.05}
	var holt := m.spawn_npc(ray.global_position + Vector3(2, 0, 1), holt_look)
	if not await _cut_at(m, ["m8_03", "m8_04"], holt): return false
	Game.set_wanted(4)
	world.police.last_seen = pl.global_position
	if not await m.wait_until(func() -> bool: return Game.wanted == 0, "Уйдите от полиции!"): return false
	if not await m.goto(m.poi_pos("beach_hideout"), 8.0, "Доберитесь до убежища Нины на пляже", false, "Н"): return false
	var nina := _nina_npc(m, pl.global_position + Vector3(2, 0, 2))
	if not await _cut_at(m, ["m8_05"], nina): return false
	return true

func _m9(m: Mission) -> bool:
	var pl := m.player()
	var nina := _nina_npc(m, giver_pos("nina") + Vector3(0, 0.1, 1.5))
	if not await _cut_at(m, ["m9_01"], nina): return false
	nina.visible = false
	if pl.vehicle == null:
		var rp := m.road_near(pl.global_position + Vector3(-20, 0, 0))
		m.spawn_vehicle("kronos", rp[0], rp[1], Color(0.1, 0.1, 0.1))
	m.timer_left = 420.0
	var targets := [["bank", 20.0, "Банк"], ["police_downtown", 25.0, "Полицейский участок"], ["kane_tower", 30.0, "Башня Кейна"]]
	var lines := ["m9_02", "m9_03", "m9_04"]
	for i in targets.size():
		var t: Array = targets[i]
		var pos := m.poi_front(String(t[0]), 10.0)
		if not await m.goto(pos, 25.0, "Отвезите Нину к цели: %s" % t[2], true, str(i + 1)): return false
		if i == 1:
			Game.set_wanted(maxi(Game.wanted, 1))
		var need: float = t[1]
		var prog := [0.0]
		if not await m.wait_until(func() -> bool:
			if pl.global_position.distance_to(pos) < 40.0:
				prog[0] += world.get_process_delta_time()
			world.hud.set_objective("Нина взламывает сервер: %d%% (оставайтесь рядом)" % int(prog[0] / need * 100.0), pos)
			return prog[0] >= need, ""): return false
		if not await m.say(lines[i]): return false
	m.timer_left = -1.0
	return true

func _m10(m: Mission) -> bool:
	var pl := m.player()
	if not await m.say_all(["m10_01", "m10_02"]): return false
	var hangar := m.poi_pos("hangar")
	var start := m.road_near(pl.global_position + (Vector3(-1800, 0, 1700) - pl.global_position).normalized() * 320.0)
	var suv := m.spawn_vehicle("armored", start[0], start[1], Color(0.05, 0.05, 0.06))
	suv.npc_driver = true
	var ai := VehicleAI.new()
	ai.set_goto(hangar, 21.0)
	suv.ai = ai
	var escorts := []
	for k in 2:
		var e := m.spawn_vehicle("police", (start[0] as Vector3) + Vector3(0, 0, (k + 1) * 9.0), start[1])
		e.npc_driver = true
		e.siren_on = true
		var eai := VehicleAI.new()
		eai.goal = VehicleAI.Goal.FOLLOW
		eai.target = suv
		eai.desired = 24.0
		e.ai = eai
		escorts.append(e)
	if pl.vehicle == null:
		var rp := m.road_near(pl.global_position + Vector3(6, 0, 6))
		m.spawn_vehicle("vesper", rp[0], rp[1], Color(0.95, 0.95, 0.95))
	suppress_police = true
	m.checks.append(func() -> String:
		if is_instance_valid(suv) and suv.global_position.distance_to(hangar) < 70.0:
			Audio.play_voice("m10_fail")
			return "Кейн добрался до самолёта"
		return "")
	if not await m.wait_until(func() -> bool:
		m.markers = [[suv.global_position, Color(1, 0.25, 0.25), "!", "Кейн"]]
		world.hud.set_objective("Уничтожьте бронированный внедорожник Кейна (%d%%)" % int(suv.health / suv.max_health * 100.0), suv.global_position)
		for e in escorts:
			if is_instance_valid(e) and e.ai and e.global_position.distance_to(pl.global_position) < 60.0 and e.ai.goal == VehicleAI.Goal.FOLLOW:
				e.ai.set_pursue(pl.vehicle if pl.vehicle else pl, 40.0)
		return not is_instance_valid(suv) or suv.health <= 0.0, ""): return false
	m.checks.clear()
	m.markers = []
	suppress_police = false
	world.police.reset_all()
	var kane_look := {"body": "m", "skin": Humanoid.SKIN_TONES[1], "hair": "short", "hair_color": Color(0.6, 0.6, 0.6), "shirt": Color(0.1, 0.1, 0.12),
		"pants": Color(0.1, 0.1, 0.12), "shoes": Color(0.05, 0.05, 0.05), "sleeves": 2, "legs": 1, "hat": false, "height": 1.02}
	var kane := m.spawn_npc(suv.exit_position() if is_instance_valid(suv) else pl.global_position + Vector3(3, 0, 0), kane_look)
	kane.play("hands_up")
	if not await m.wait_until(func() -> bool: return pl.global_position.distance_to(kane.global_position) < 12.0, "Подойдите к Кейну", kane.global_position): return false
	if not await _cut_at(m, ["m10_03", "m10_04", "m10_05", "m10_06", "m10_07"], kane): return false
	world.hud.big_message("КОНЕЦ?", Color(1.0, 0.85, 0.4), 5.0)
	world.hud.notify("Первая глава пройдена! Продолжение — глава 2 «Ла Сомбра»: Нина ждёт на пляже.", 8.0, Color(1, 0.9, 0.5))
	return true

# ====================================================================== chapter 2: «Ла Сомбра»
func _gunmen(m: Mission) -> Gunmen:
	var g := Gunmen.new(world, m)
	world.add_child(g)
	m.spawned.append(g)
	m.on_cleanup.append(g.release_all)
	return g

## gunfight: wait until every gunman is down, with red dots on the minimap
func _fight(m: Mission, g: Gunmen, text: String) -> bool:
	var ok := await m.wait_until(func() -> bool:
		var n := g.alive()
		m.markers = g.markers()
		var near := g.nearest(world.player.global_position)
		world.hud.set_objective("%s (осталось: %d)" % [text, n], near.global_position if near else Vector3.INF)
		return n == 0, "")
	m.markers = []
	return ok

## an open spot on the ground near `p`: not inside a building or on its roof, not in the sea
func _open_spot(p: Vector3) -> Vector3:
	var space := world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.WORLD | Layers.PROP
	for k in 14:
		var a := float(k) * 2.4
		var c := p + Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else 1.5 + k * 1.1)
		var gy := world.gen.height_at(c.x, c.z)
		if gy < 0.6:
			continue
		q.from = Vector3(c.x, gy + 40.0, c.z)
		q.to = Vector3(c.x, gy - 2.0, c.z)
		var h := space.intersect_ray(q)
		if h.is_empty() or (h["position"] as Vector3).y < gy + 0.5:
			return Vector3(c.x, gy + 0.05, c.z)
	return Vector3(p.x, world.gen.height_at(p.x, p.z) + 0.05, p.z)

func _poi_named(type: String, part: String) -> Dictionary:
	for p in world.gen.pois:
		if String(p["type"]) == type and String(p["name"]).contains(part):
			return p
	return {}

func _metro_idx(name: String) -> int:
	for k in world.gen.metro.size():
		if String(world.gen.metro[k]["name"]) == name:
			return k
	return -1

## a car at the kerb near `p` for a player who came on foot, by train or by metro
func _getaway(m: Mission, p: Vector3, model := "kronos", c := Color(-1, 0, 0)) -> Vehicle:
	var rp := m.road_near(p, 2.0)
	var v := m.spawn_vehicle(model, rp[0], rp[1], c)
	v.set_meta("free", true)
	return v

## the island's middle seen from `p` (the lighthouse stands on the east tip)
func _inland(p: Vector3) -> Vector3:
	var d := Vector3(WorldGen.ISLE_C.x - p.x, 0.0, WorldGen.ISLE_C.y - p.z)
	return d.normalized() if d.length() > 1.0 else Vector3.LEFT

func _terrain_los(a: Vector3, b: Vector3) -> bool:
	var n := maxi(2, int(a.distance_to(b) / 4.0))
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if world.gen.height_at(p.x, p.z) > p.y - 0.4:
			return false
	return true

## a firing position about `dist` from `target` with a clear view over the dunes, on the highest ground
func _overlook(target: Vector3, dist: float) -> Vector3:
	var gen := world.gen
	var best := Vector3.INF
	var best_s := -1e9
	var tgt := target + Vector3(0, 1.3, 0)
	for k in 24:
		var a := TAU * k / 24.0
		for dd: float in [dist, dist * 0.85, dist * 1.15]:
			var q := target + Vector3(cos(a), 0, sin(a)) * dd
			var gy := gen.height_at(q.x, q.z)
			if gy < 1.0 or WorldGen.district_at(q.x, q.z) != WorldGen.D.DESERT:
				continue
			var sl := absf(gen.height_at(q.x + 2.0, q.z) - gen.height_at(q.x - 2.0, q.z)) + absf(gen.height_at(q.x, q.z + 2.0) - gen.height_at(q.x, q.z - 2.0))
			if sl > 1.6:
				continue
			q.y = gy
			if not _terrain_los(q + Vector3(0, 1.6, 0), tgt):
				continue
			var s := gy - target.y - sl
			if s > best_s:
				best_s = s
				best = q
	if best == Vector3.INF:
		best = target + Vector3(dist, 0, 0)
		best.y = gen.height_at(best.x, best.z)
	return best + Vector3(0, 0.1, 0)

func _crate(m: Mission, p: Vector3) -> Node3D:
	var mb := MeshBuilder.new()
	mb.col = Color(0.3, 0.34, 0.2)
	mb.add_box(p + Vector3(-0.6, 0.0, -0.4), p + Vector3(0.6, 0.75, 0.4), true)
	mb.col = Color(0.85, 0.75, 0.2)
	mb.add_box(p + Vector3(-0.61, 0.3, -0.41), p + Vector3(0.61, 0.42, 0.41), true)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	world.add_child(mi)
	m.spawned.append(mi)
	return mi

func _col_box(body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = (b - a).abs()
	cs.shape = sh
	cs.position = (a + b) * 0.5
	body.add_child(cs)

## the bank's vault for the heist: a steel strongroom in the back right corner of the hall (24 × 16 m,
## the street door at +z) with a round door facing the hall and cash on pallets inside
func _build_vault(m: Mission, it: Dictionary) -> Dictionary:
	var o: Vector3 = (it["exit"] as Vector3) - Vector3(0, 0, 6.8)
	var node := Node3D.new()
	node.name = "MissionVault"
	(it["root"] as Node3D).add_child(node)
	m.spawned.append(node)
	var z0 := -7.9
	var z1 := -3.4
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	node.add_child(body)
	var mb := MeshBuilder.new()
	mb.col = Color(0.4, 0.42, 0.45)
	for wb in [[Vector3(5.4, 0, z0), Vector3(5.75, 3.3, z1)], [Vector3(5.4, 0, z1 - 0.35), Vector3(7.7, 3.3, z1)],
			[Vector3(9.7, 0, z1 - 0.35), Vector3(11.8, 3.3, z1)], [Vector3(7.7, 2.5, z1 - 0.35), Vector3(9.7, 3.3, z1)],
			[Vector3(5.4, 3.3, z0), Vector3(11.8, 3.55, z1)]]:
		var a: Vector3 = o + (wb[0] as Vector3)
		var b: Vector3 = o + (wb[1] as Vector3)
		mb.add_box(a, b, true)
		_col_box(body, a, b)
	mb.col = Color(0.22, 0.23, 0.25)
	mb.add_box(o + Vector3(7.45, 0, z1), o + Vector3(7.7, 2.65, z1 + 0.14), true)
	mb.add_box(o + Vector3(9.7, 0, z1), o + Vector3(9.95, 2.65, z1 + 0.14), true)
	mb.add_box(o + Vector3(7.45, 2.5, z1), o + Vector3(9.95, 2.75, z1 + 0.14), true)
	var cash := []
	var cash_pos := []
	for i in 3:
		var pal := o + Vector3(6.6 + i * 2.1, 0, z0 + 1.0)
		mb.col = Color(0.45, 0.33, 0.2)
		mb.add_box(pal + Vector3(-0.6, 0, -0.5), pal + Vector3(0.6, 0.15, 0.5), true)
		var cmb := MeshBuilder.new()
		for yy in 4:
			for xx in 3:
				cmb.col = Color(0.2, 0.45, 0.22) if (xx + yy) % 2 == 0 else Color(0.27, 0.52, 0.28)
				var p0 := pal + Vector3(-0.55 + xx * 0.37, 0.15 + yy * 0.2, -0.45)
				cmb.add_box(p0, p0 + Vector3(0.35, 0.19, 0.9), true)
		var cm := MeshInstance3D.new()
		cm.mesh = cmb.commit(null, Mats.get_mat("vcolor"))
		node.add_child(cm)
		cash.append(cm)
		cash_pos.append(pal + Vector3(0, 0, 1.2))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	node.add_child(mi)
	Interiors._light(node, o + Vector3(8.7, 2.9, z0 + 2.0), Color(1.0, 0.95, 0.85), 1.2, 7.0)
	# the round door, blown off later
	var dmb := MeshBuilder.new()
	dmb.col = Color(0.62, 0.64, 0.67)
	dmb.add_cylinder(Vector3(0, 0, -0.18), Vector3(0, 0, 0.18), 1.15, 1.15, 24)
	dmb.col = Color(0.3, 0.3, 0.32)
	dmb.add_cylinder(Vector3(0, 0, 0.18), Vector3(0, 0, 0.3), 0.35, 0.35, 12)
	dmb.add_box(Vector3(-0.6, -0.05, 0.26), Vector3(0.6, 0.05, 0.34), true)
	dmb.add_box(Vector3(-0.05, -0.6, 0.26), Vector3(0.05, 0.6, 0.34), true)
	var door := MeshInstance3D.new()
	door.mesh = dmb.commit(null, Mats.get_mat("vcolor"))
	door.position = o + Vector3(8.7, 1.25, z1 + 0.02)
	node.add_child(door)
	var door_body := StaticBody3D.new()
	door_body.collision_layer = Layers.WORLD
	door_body.collision_mask = 0
	node.add_child(door_body)
	_col_box(door_body, o + Vector3(7.7, 0, z1 - 0.4), o + Vector3(9.7, 2.5, z1 + 0.25))
	# the charge, shown once it is planted
	var charge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.35, 0.25, 0.12)
	charge.mesh = bm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.35, 0.33, 0.2)
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.1, 0.05)
	cmat.emission_energy_multiplier = 0.5
	charge.material_override = cmat
	charge.position = o + Vector3(8.7, 1.25, z1 + 0.42)
	charge.visible = false
	node.add_child(charge)
	return {"door": door, "door_body": door_body, "charge": charge, "door_pos": o + Vector3(8.7, 0.0, z1 + 1.3),
		"cash": cash, "cash_pos": cash_pos}

func _blow_vault(v: Dictionary) -> void:
	var d: Node3D = v["door"]
	var dp := d.position
	(v["charge"] as Node3D).visible = false
	world.explode(dp + Vector3(0, 0, 0.6), 4.0, 120.0, world.player)
	(v["door_body"] as Node).queue_free()
	d.position = Vector3(dp.x - 0.4, 0.2 + dp.y - 1.25, dp.z + 2.0)   # torn off, lying on the floor
	d.rotation = Vector3(-PI * 0.5, 0.0, 0.35)

func _rivas_look() -> Dictionary:
	return {"body": "m", "skin": Humanoid.SKIN_TONES[2], "hair": "short", "hair_color": Color(0.08, 0.07, 0.07), "shirt": Color(0.92, 0.9, 0.85),
		"pants": Color(0.88, 0.86, 0.8), "shoes": Color(0.3, 0.2, 0.1), "sleeves": 2, "legs": 1, "hat": true, "hat_color": Color(0.9, 0.88, 0.8), "height": 1.03}

func _felix_look() -> Dictionary:
	return {"body": "m", "skin": Humanoid.SKIN_TONES[1], "hair": "short", "hair_color": Color(0.15, 0.1, 0.08), "shirt": Color(0.75, 0.78, 0.85),
		"pants": Color(0.25, 0.25, 0.28), "shoes": Color(0.25, 0.15, 0.08), "sleeves": 2, "legs": 1, "hat": false, "height": 0.95}

## mission 11: the new gang has a stash at the lighthouse on the island
func _m11(m: Mission) -> bool:
	var pl := m.player()
	var nina := _nina_npc(m, giver_pos("nina") + Vector3(0, 0.1, 1.5))
	if not await _cut_at(m, ["m11_01", "m11_02", "m11_03"], nina): return false
	nina.visible = false
	if pl.vehicle == null:
		_getaway(m, pl.global_position + Vector3(-12, 0, 6), "kronos", Color(0.1, 0.1, 0.12))
	if not Game.weapons.has("smg"):
		Game.give_weapon("smg", 180)
		world.hud.notify("Нина дала вам пистолет-пулемёт (%s / %s — смена оружия)" % [Settings.binding_text("weapon_next"), Settings.binding_text("weapon_prev")], 5.0)
	var lh: Dictionary = world.gen.poi_by_id.get("lighthouse", {})
	var lpos: Vector3 = lh.get("pos", Vector3(WorldGen.LIGHTHOUSE.x, 0, WorldGen.LIGHTHOUSE.y))
	if not await m.goto(lpos, 230.0, "Езжайте к старому маяку на Острове Лагуна (через мост Лагуна)", false, "М"): return false
	# the crew is there before the player comes into sight of the place
	world.builder.force_load(lpos, 140.0)    # the keeper's house and the rest must be there for the spot checks
	var g := _gunmen(m)
	suppress_police = true
	var inland := _inland(lpos)
	var side := Vector3(-inland.z, 0, inland.x)
	var spots := [[14.0, -8.0], [18.0, 7.0], [26.0, -3.0], [30.0, 12.0], [36.0, -14.0], [22.0, 18.0]]
	var guns := ["smg", "pistol", "shotgun", "smg", "rifle", "pistol"]
	for i in spots.size():
		g.add(_open_spot(lpos + inland * float(spots[i][0]) + side * float(spots[i][1])), guns[i])
	if not await m.wait_until(func() -> bool: return g.alerted or pl.global_position.distance_to(lpos) < 75.0,
		"Подъезжайте к маяку осторожно", lpos): return false
	if not await m.say("m11_04"): return false
	g.alert()
	if not await _fight(m, g, "Устраните людей «Ла Сомбры» у маяка"): return false
	suppress_police = false
	if not await m.goto(_open_spot(lpos + inland * 5.0), 3.0, "Осмотрите маяк", false, "?"): return false
	Audio.play("pickup", -2.0)
	if not await m.say_all(["m11_05", "m11_06", "m11_07"]): return false
	return true

## mission 12: take the courier's case off him at the high-speed train station in Пуэбло-Секо
func _m12(m: Mission) -> bool:
	var pl := m.player()
	var ray := _ray_npc(m)
	if not await _cut_at(m, ["m12_01", "m12_02", "m12_03"], ray): return false
	var st := _poi_named("station", "Пуэбло-Секо")
	var spos: Vector3 = st.get("pos", Vector3(-3756, 0, 770))
	if not await m.goto(spos, 45.0, "Доберитесь до вокзала «Пуэбло-Секо» (быстрее всего — скоростным поездом от вокзала «Аэропорт»)", false, "П"): return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 1212
	var look := Humanoid.random_look(rng, 0.0)
	look["shirt"] = Color(0.85, 0.85, 0.8)
	look["pants"] = Color(0.12, 0.12, 0.14)
	look["hat"] = false
	var courier := m.spawn_npc(_open_spot(spos + Vector3(9, 0, 5)), look)
	courier.play("phone")
	if not await m.wait_until(func() -> bool:
		m.markers = [[courier.global_position, Color(1, 0.3, 0.3), "!", "Курьер"]]
		return pl.global_position.distance_to(courier.global_position) < 16.0, "Найдите у вокзала курьера «Сомбры» с кейсом", courier.global_position): return false
	courier._face(pl.global_position - courier.global_position)
	if not await m.say("m12_04"): return false
	courier.state = Ped.S.FLEE
	courier.threat = pl.global_position
	courier.timer = 9999.0
	courier.speed = 4.0
	m.checks.append(func() -> String: return "Курьер скрылся" if courier.global_position.distance_to(pl.global_position) > 200.0 else "")
	if not await m.wait_until(func() -> bool:
		m.markers = [[courier.global_position, Color(1, 0.3, 0.3), "!", "Курьер"]]
		return courier.health < 100.0, "Догоните курьера и отберите кейс (ЛКМ)"): return false
	m.checks.clear()
	m.markers = []
	if courier.is_alive():
		courier.state = Ped.S.HANDS_UP
		courier.timer = 9999.0
		if not await m.say("m12_05"): return false
	Audio.play("pickup", -2.0)
	world.hud.notify("Кейс у вас", 2.5)
	# Ray's man left a car by the station; Sombra's men come for the case
	if pl.vehicle == null:
		_getaway(m, spos + Vector3(20, 0, 20), "vesper", Color(0.8, 0.1, 0.1))
	var chasers: Array[Vehicle] = []
	for k in 2:
		var rp := m.road_near(spos + Vector3(0, 0, 230.0 + k * 35.0))
		var cv := m.spawn_vehicle("kronos", rp[0], rp[1], Color(0.06, 0.06, 0.07))
		cv.npc_driver = true
		var ai := VehicleAI.new()
		ai.set_pursue(pl.vehicle if pl.vehicle else pl, 34.0)
		ai.aggressive = 0.8
		cv.ai = ai
		chasers.append(cv)
	if not await m.say("m12_06"): return false
	if not await m.wait_until(func() -> bool:
		var mk := []
		for cv in chasers:
			if is_instance_valid(cv) and cv.health > 0.0 and cv.ai:
				cv.ai.target = pl.vehicle if pl.vehicle else pl
				mk.append([cv.global_position, Color(1, 0.2, 0.2), "!", "Погоня"])
		mk.append([giver_pos("ray"), Color(1.0, 0.85, 0.2), "Р", "Мастерская Рэя"])
		m.markers = mk
		world.hud.set_objective("Отвезите кейс Рэю в «Кастильо Кастомс». За вами погоня «Сомбры»!", giver_pos("ray"))
		return pl.global_position.distance_to(giver_pos("ray")) < 12.0, ""): return false
	m.markers = []
	for cv in chasers:
		if is_instance_valid(cv) and cv.ai:
			cv.ai.goal = VehicleAI.Goal.STOP
	if not await m.wait_until(func() -> bool: return pl.vehicle == null or absf(pl.vehicle.speed) < 1.5, "Остановитесь"): return false
	if not is_instance_valid(ray):
		ray = _ray_npc(m)
	if not await _cut_at(m, ["m12_07", "m12_08"], ray): return false
	return true

## mission 13: the gang's accountant runs into the metro; follow him on the red line
func _m13(m: Mission) -> bool:
	var pl := m.player()
	if not await m.say_all(["m13_01", "m13_02"]): return false
	var a := _metro_idx("Даунтаун")
	var b := _metro_idx("Корал-Бич")
	if a < 0 or b < 0:
		a = 0
		b = mini(1, world.gen.metro.size() - 1)
	var ea: Dictionary = world.gen.metro[a]
	var eb: Dictionary = world.gen.metro[b]
	var door_a: Vector3 = ea["pos"]
	var door_b: Vector3 = eb["pos"]
	var fa: Vector2 = ea["dir"]
	var felix := m.spawn_npc(_open_spot(door_a + Vector3(fa.x, 0, fa.y) * 9.0), _felix_look())   # on the pavement, beyond the pavilion
	felix.play("phone")
	if not await m.wait_until(func() -> bool:
		m.markers = [[felix.global_position, Color(1, 0.3, 0.3), "!", "Феликс"]]
		return pl.global_position.distance_to(felix.global_position) < 22.0, "Найдите Феликса у входа в метро «%s»" % ea["name"], felix.global_position): return false
	felix._face(pl.global_position - felix.global_position)
	if not await m.say("m13_03"): return false
	# he runs down into the metro (driven from here: COP_CHASE is an inert state for a non-police ped)
	felix.state = Ped.S.COP_CHASE
	var run_t := [0.0]
	if not await m.wait_until(func() -> bool:
		var dt := world.get_process_delta_time()
		run_t[0] += dt
		m.markers = [[felix.global_position, Color(1, 0.3, 0.3), "!", "Феликс"]]
		felix.play("sprint")
		felix.move_to(door_a, 6.0, dt)
		return felix.global_position.distance_to(door_a) < 1.3 or run_t[0] > 12.0, "Феликс убегает в метро!", felix.global_position): return false
	m.spawned.erase(felix)
	world.peds.recycle(felix)
	m.markers = []
	m.data["metro_poi"] = world.gen.poi_by_id.get("metro_%d" % a, {})
	m.data["metro_from"] = a
	m.data["metro_to"] = b
	if not await m.wait_until(func() -> bool:
		var it: Variant = world.interactions.inside
		return it != null and String((it as Dictionary).get("type", "")) == "metro", "Спуститесь за ним в метро (E у входа)", door_a): return false
	if not await m.say("m13_04"): return false
	if not await m.wait_until(func() -> bool:
		var inside: bool = world.interactions.inside != null
		world.hud.set_objective(("Езжайте на метро до станции «%s» (жетон и выбор станции — у кассы, E)" if inside else "Доберитесь до станции метро «%s»") % eb["name"], door_b)
		return not inside and pl.global_position.distance_to(door_b) < 40.0, ""): return false
	if not await m.say("m13_05"): return false
	var fb: Vector2 = eb["dir"]
	var felix2 := m.spawn_npc(_open_spot(door_b + Vector3(fb.x, 0, fb.y) * 12.0), _felix_look())
	felix2.state = Ped.S.FLEE
	felix2.threat = pl.global_position
	felix2.timer = 9999.0
	felix2.speed = 4.0
	m.checks.append(func() -> String: return "Феликс скрылся" if felix2.global_position.distance_to(pl.global_position) > 180.0 else "")
	m.checks.append(func() -> String: return "Феликс погиб — он был нужен живым" if felix2.state == Ped.S.DEAD else "")
	if not await m.wait_until(func() -> bool:
		m.markers = [[felix2.global_position, Color(1, 0.3, 0.3), "!", "Феликс"]]
		return felix2.health < 100.0, "Догоните Феликса и прижмите его (ЛКМ)"): return false
	m.checks.clear()
	m.markers = []
	felix2.state = Ped.S.HANDS_UP
	felix2.timer = 9999.0
	if not await _cut_at(m, ["m13_06", "m13_07"], felix2): return false
	felix2.state = Ped.S.FLEE
	felix2.timer = 20.0
	if not await m.say("m13_08"): return false
	return true

## mission 14: an arms deal in the desert: snipe the guards, shoot down their helicopter, take the explosives
func _m14(m: Mission) -> bool:
	var pl := m.player()
	var ray := _ray_npc(m)
	if not await _cut_at(m, ["m14_01", "m14_02", "m14_03", "m14_04"], ray): return false
	Game.give_weapon("sniper", 20)
	Game.give_weapon("rpg", 4)
	world.hud.notify("Рэй дал вам снайперскую винтовку и РПГ (%s / %s — смена оружия, ПКМ — прицел)" % [Settings.binding_text("weapon_next"), Settings.binding_text("weapon_prev")], 6.0)
	if pl.vehicle == null:
		_getaway(m, pl.global_position + Vector3(10, 0, -8), "bison", Color(0.55, 0.45, 0.3))
	var rd := m.road_near(Vector3(-3300, 0, -1500))
	var deal: Vector3 = rd[0]
	deal.y = world.gen.height_at(deal.x, deal.z)
	var perch := _overlook(deal, 135.0)
	if not await m.goto(perch, 8.0, "Займите позицию в пустыне Аренас, в 130 м от места сделки", false, "С"): return false
	var yaw: float = rd[1]
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(-fwd.z, 0, fwd.x)
	var t1 := m.spawn_vehicle("bison", deal + fwd * 6.0 + Vector3(0, 0.7, 0), yaw, Color(0.5, 0.42, 0.3))
	var t2 := m.spawn_vehicle("courier", deal - fwd * 7.0 + Vector3(0, 0.7, 0), yaw + PI, Color(0.3, 0.32, 0.3))
	t1.set_meta("free", true)
	t2.set_meta("free", true)
	var crate_pos := _open_spot(deal + right * 4.5)
	var crate := _crate(m, crate_pos)
	var g := _gunmen(m)
	g.notice = 22.0
	suppress_police = true
	var spots := [Vector3(3, 0, 2), Vector3(-3, 0, 3), Vector3(6, 0, -2), Vector3(-5, 0, -3), Vector3(1, 0, 9), Vector3(-1, 0, -10)]
	var guns := ["rifle", "smg", "rifle", "shotgun", "smg", "rifle"]
	for i in spots.size():
		var o3: Vector3 = spots[i]
		var gm := g.add(deal + right * o3.x + fwd * o3.z, guns[i])
		gm._face(deal - gm.global_position)
	if not await _fight(m, g, "Устраните охрану сделки (снайперская винтовка: ПКМ — прицел)"): return false
	if not await m.say("m14_05"): return false
	var hv := m.spawn_vehicle("kolibri", pl.global_position + Vector3(330, 90, -240), 0.0, Color(0.08, 0.08, 0.09))
	var hh := HostileHeli.new(world, hv)
	world.add_child(hh)
	m.spawned.append(hh)
	if int(Game.ammo.get("rpg", 0)) < 2:
		Game.give_weapon("rpg", 3)
	var topup := [0.0]
	if not await m.wait_until(func() -> bool:
		topup[0] -= world.get_process_delta_time()
		if int(Game.ammo.get("rpg", 0)) <= 0 and topup[0] <= 0.0:
			topup[0] = 10.0
			Game.give_weapon("rpg", 2)
			world.hud.notify("Рэй подбросил ещё две ракеты", 2.5)
		m.markers = [[hv.global_position, Color(1, 0.25, 0.25), "В", "Вертолёт «Сомбры»"]] if is_instance_valid(hv) else []
		world.hud.set_objective("Собьите вертолёт «Сомбры» (РПГ: ПКМ — прицел, держите цель для захвата)", hv.global_position if is_instance_valid(hv) else Vector3.INF)
		return not hh.alive(), ""): return false
	m.markers = []
	suppress_police = false
	if not await m.goto(crate_pos, 3.0, "Заберите ящик со взрывчаткой", false, "Я"): return false
	crate.visible = false
	Audio.play("pickup", -2.0)
	if not await m.say("m14_06"): return false
	if not await m.goto(giver_pos("ray"), 12.0, "Отвезите ящик Рэю в «Кастильо Кастомс»", true): return false
	if not await m.wait_until(func() -> bool: return pl.vehicle == null or absf(pl.vehicle.speed) < 1.5, "Остановитесь"): return false
	if not is_instance_valid(ray):
		ray = _ray_npc(m)
	if not await _cut_at(m, ["m14_07"], ray): return false
	return true

## mission 15: the bank job on Friday night, then the showdown with Rivas at the lighthouse
func _m15(m: Mission) -> bool:
	var pl := m.player()
	var nina := _nina_npc(m, giver_pos("nina") + Vector3(0, 0.1, 1.5))
	if not await _cut_at(m, ["m15_01", "m15_02", "m15_03"], nina): return false
	nina.visible = false
	if Game.time_hours > 6.0 and Game.time_hours < 21.0:
		Game.time_hours = 22.0
	if pl.vehicle == null:
		_getaway(m, pl.global_position + Vector3(-10, 0, 8), "kronos", Color(0.05, 0.05, 0.06))
	if not Game.weapons.has("smg"):
		Game.give_weapon("smg", 180)
	m.data["bank_poi"] = world.gen.poi_by_id.get("bank", {})
	if not await m.goto(m.poi_front("bank", 5.0), 10.0, "Езжайте к банку «Сан-Мирадо Траст»", false, "Б"): return false
	if not await m.wait_until(func() -> bool:
		var it0: Variant = world.interactions.inside
		return it0 != null and String((it0 as Dictionary).get("type", "")) == "bank", "Войдите в банк (E у двери)", m.poi_pos("bank")): return false
	var it: Dictionary = world.interactions.inside
	var vault := _build_vault(m, it)
	for p in world.interactions._interior_npcs:
		if is_instance_valid(p):
			p.state = Ped.S.COWER
			p.timer = 9999.0
			p.play("cower")
	if not await m.say("m15_04"): return false
	m.timer_left = 180.0
	var door_pt := m.add_point(it, vault["door_pos"], "Заложить C4 на дверь хранилища", "vault")
	if not await m.wait_until(func() -> bool: return m.flags.has("vault"), "Заложите C4 на дверь хранилища (E)", vault["door_pos"]): return false
	(it["points"] as Array).erase(door_pt)
	(vault["charge"] as Node3D).visible = true
	Audio.play("beep_high", -4.0)
	if not await m.say("m15_05"): return false
	if not await m.wait_until(func() -> bool: return m.flags.has("detonate"),
		"Отойдите от двери и взорвите заряд (%s)" % Settings.binding_text("detonate"), vault["door_pos"]): return false
	_blow_vault(vault)
	if not await m.wait(1.2): return false
	var pts := []
	for i in 3:
		pts.append(m.add_point(it, vault["cash_pos"][i], "Забрать деньги", "cash%d" % i))
	if not await m.wait_until(func() -> bool:
		var n := 0
		for i in 3:
			if m.flags.has("cash%d" % i):
				n += 1
				var cm: Node3D = vault["cash"][i]
				if cm.visible:
					cm.visible = false
					(it["points"] as Array).erase(pts[i])
					Audio.play("pickup", -2.0)
					world.hud.notify("Пачки денег в сумке", 1.5)
		world.hud.set_objective("Заберите деньги из хранилища (%d / 3)" % n, vault["cash_pos"][mini(n, 2)])
		return n >= 3, ""): return false
	if not await m.say("m15_06"): return false
	if not await m.wait_until(func() -> bool: return world.interactions.inside == null, "Уходите из банка (E у двери)", it["exit"]): return false
	m.timer_left = -1.0
	Game.set_wanted(4)
	world.police.last_seen = pl.global_position
	if not await m.say("m15_07"): return false
	if not await m.wait_until(func() -> bool: return Game.wanted == 0, "Оторвитесь от полиции"): return false
	var lh: Dictionary = world.gen.poi_by_id.get("lighthouse", {})
	var lpos: Vector3 = lh.get("pos", Vector3(WorldGen.LIGHTHOUSE.x, 0, WorldGen.LIGHTHOUSE.y))
	if not await m.goto(lpos, 30.0, "Езжайте к маяку на Острове Лагуна — там ждёт Нина", false, "Н"): return false
	if not await m.wait_until(func() -> bool: return pl.vehicle == null or absf(pl.vehicle.speed) < 1.5, "Остановитесь"): return false
	var g := _gunmen(m)
	suppress_police = true
	var inland := _inland(lpos)
	var side := Vector3(-inland.z, 0, inland.x)
	var to_l := lpos - pl.global_position
	to_l.y = 0.0
	var rdir := to_l.normalized() if to_l.length() > 3.0 else inland
	var rivas := g.add(_open_spot(pl.global_position + rdir * 7.0), "rifle", _rivas_look())
	rivas.health = 300.0
	var guns := ["smg", "shotgun", "rifle", "smg", "pistol"]
	for i in guns.size():
		g.add(_open_spot(lpos + inland * (12.0 + i * 4.0) + side * (float(i % 2) * 2.0 - 1.0) * (6.0 + i * 2.5)), guns[i])
	if not await _cut_at(m, ["m15_08", "m15_09"], rivas): return false
	g.alert()
	if not await _fight(m, g, "Устраните Риваса и его людей"): return false
	suppress_police = false
	var nina2 := _nina_npc(m, _open_spot(pl.global_position + Vector3(2.5, 0, 2.5)))
	if not await _cut_at(m, ["m15_10", "m15_11", "m15_12"], nina2): return false
	world.hud.big_message("ГЛАВА 2 ПРОЙДЕНА", Color(1.0, 0.85, 0.4), 5.0)
	world.hud.notify("Вторая глава пройдена! Продолжение — глава 3 «Возвращение Холта»: Нина ждёт на пляже.", 8.0, Color(1, 0.9, 0.5))
	return true

# ====================================================================== chapter 3: «Возвращение Холта»
func _holt_look() -> Dictionary:
	return {"body": "m", "skin": Humanoid.SKIN_TONES[0], "hair": "short", "hair_color": Color(0.5, 0.35, 0.2), "shirt": Color(0.6, 0.6, 0.55),
		"pants": Color(0.15, 0.15, 0.17), "shoes": Color(0.1, 0.06, 0.04), "sleeves": 2, "legs": 1, "hat": false, "height": 1.05}

func _mika_look() -> Dictionary:
	return {"body": "f", "skin": Humanoid.SKIN_TONES[2], "hair": "long", "hair_color": Color(0.55, 0.15, 0.1), "shirt": Color(0.95, 0.45, 0.1),
		"pants": Color(0.1, 0.1, 0.12), "shoes": Color(0.15, 0.15, 0.15), "sleeves": 2, "legs": 1, "hat": false, "height": 0.98}

## escort cars firing at the player from their windows (each has its own rhythm, needs a clear line)
func _driveby(cars: Array, cd: Dictionary, dt: float) -> void:
	var pl := world.player
	var space := world.get_world_3d().direct_space_state
	for v in cars:
		if not is_instance_valid(v) or (v as Vehicle).health <= 0.0:
			continue
		var car := v as Vehicle
		var d := car.global_position.distance_to(pl.global_position)
		var key := car.get_instance_id()
		cd[key] = float(cd.get(key, randf_range(0.5, 1.5))) - dt
		if d > 42.0 or float(cd[key]) > 0.0 or pl.dead:
			continue
		cd[key] = randf_range(1.1, 1.9)
		var from := car.global_position + Vector3(0, 1.3, 0)
		Audio.play_at("gun_smg", from, -1.0)
		Effects.muzzle(car, Vector3(0.9, 1.2, -0.3))
		var q := PhysicsRayQueryParameters3D.create(from, pl.global_position + Vector3(0, 1.0, 0), Layers.WORLD | Layers.PROP)
		if not space.intersect_ray(q).is_empty():
			continue
		if randf() < clampf(0.42 - d * 0.008, 0.08, 0.42):
			if pl.vehicle:
				pl.vehicle.damage(10.0, "bullet")
			else:
				pl.take_damage(4.0, null)
		else:
			Audio.play_at("bullet_impact", pl.global_position + Vector3(randf_range(-2, 2), 0.5, randf_range(-2, 2)), -6.0)

## a big glowing ring in the sky for the flight, turned to face the way to the next one
func _ring(m: Mission, p: Vector3, dir: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 10.0
	tm.outer_radius = 13.5
	tm.rings = 40
	tm.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.82, 0.15)
	mat.disable_fog = true      # seen from far away, through the haze
	tm.material = mat
	mi.mesh = tm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = p
	if dir.length() > 0.1:
		mi.global_basis = Basis(Quaternion(Vector3.UP, dir.normalized()))
	m.spawned.append(mi)
	return mi

## Holt's motor yacht «Сирена» moored at the far end of the marina's main pier (x0: the pier's end),
## with a gangway from the pier to the deck
func _build_yacht(m: Mission, x0: float, z: float) -> Dictionary:
	var node := Node3D.new()
	node.name = "Yacht"
	world.add_child(node)
	m.spawned.append(node)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	node.add_child(body)
	var deck := 2.1
	var xa := x0 + 1.6
	var xb := xa + 22.0
	var mb := MeshBuilder.new()
	mb.col = Color(0.95, 0.95, 0.97)
	mb.add_box(Vector3(xa, -1.2, z - 3.5), Vector3(xb, deck - 0.12, z + 3.5), true)
	_col_box(body, Vector3(xa, -1.2, z - 3.5), Vector3(xb, deck, z + 3.5))
	for k in 3:
		var w := 3.5 - (k + 1) * 0.95
		var bx := xb + k * 2.2
		mb.add_box(Vector3(bx, -0.9 + k * 0.35, z - w), Vector3(bx + 2.2, deck - 0.12, z + w), true)
		_col_box(body, Vector3(bx, -0.9, z - w), Vector3(bx + 2.2, deck, z + w))
	mb.col = Color(0.1, 0.25, 0.55)
	mb.add_box(Vector3(xa - 0.02, 0.5, z - 3.53), Vector3(xb, 0.85, z + 3.53), true)
	mb.col = Color(0.55, 0.38, 0.22)
	mb.add_box(Vector3(xa, deck - 0.12, z - 3.4), Vector3(xb, deck, z + 3.4), true)
	# the cabin with dark windows, the flybridge on top
	mb.col = Color(0.92, 0.92, 0.94)
	mb.add_box(Vector3(xa + 7.0, deck, z - 2.4), Vector3(xa + 17.0, deck + 2.2, z + 2.4), true)
	_col_box(body, Vector3(xa + 7.0, deck, z - 2.4), Vector3(xa + 17.0, deck + 2.2, z + 2.4))
	mb.col = Color(0.06, 0.1, 0.16)
	mb.add_box(Vector3(xa + 7.1, deck + 1.0, z - 2.43), Vector3(xa + 16.9, deck + 1.7, z + 2.43), true)
	mb.col = Color(0.85, 0.85, 0.88)
	mb.add_box(Vector3(xa + 9.0, deck + 2.2, z - 2.0), Vector3(xa + 15.0, deck + 2.45, z + 2.0), true)
	# railings along the sides (the stern stays open for the gangway)
	mb.col = Color(0.75, 0.77, 0.8)
	for sz: float in [-1.0, 1.0]:
		mb.add_box(Vector3(xa + 1.5, deck + 0.95, z + sz * 3.35 - 0.03), Vector3(xb + 4.0, deck + 1.0, z + sz * 3.35 + 0.03), true)
		var px := xa + 1.5
		while px < xb + 4.0:
			mb.add_box(Vector3(px - 0.03, deck, z + sz * 3.35 - 0.03), Vector3(px + 0.03, deck + 1.0, z + sz * 3.35 + 0.03), true)
			px += 1.6
		_col_box(body, Vector3(xa + 1.5, deck, z + sz * 3.35 - 0.1), Vector3(xb + 4.0, deck + 1.1, z + sz * 3.35 + 0.1))
	# the gangway from the pier (1.4 m) up to the deck
	var g0 := Vector3(x0 - 1.0, 1.4, z)
	var g1 := Vector3(xa + 1.2, deck, z)
	var gl := g0.distance_to(g1)
	var gb := Basis(Vector3.FORWARD, atan2(g1.y - g0.y, g1.x - g0.x))
	var gxf := Transform3D(gb, (g0 + g1) * 0.5 - Vector3(0, 0.05, 0))
	mb.col = Color(0.6, 0.6, 0.62)
	mb.add_box_t(gxf, Vector3(gl, 0.1, 1.2))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(gl, 0.1, 1.2)
	cs.shape = bs
	cs.transform = gxf
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	node.add_child(mi)
	var name_l := Label3D.new()
	name_l.text = "СИРЕНА"
	name_l.font_size = 96
	name_l.pixel_size = 0.012
	name_l.modulate = Color(0.1, 0.25, 0.55)
	name_l.outline_size = 0
	name_l.double_sided = false
	name_l.position = Vector3(xb - 3.0, 1.3, z + 3.56)
	node.add_child(name_l)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(xa + 4.0, deck + 3.0, z)
	lamp.light_energy = 1.6
	lamp.omni_range = 16.0
	lamp.light_color = Color(1.0, 0.9, 0.7)
	node.add_child(lamp)
	return {"deck": deck, "xa": xa, "xb": xb, "z": z}

## mission 16: Holt has escaped; stop his armoured car on the way to the port, its escort shoots back
func _m16(m: Mission) -> bool:
	var pl := m.player()
	var nina := _nina_npc(m, giver_pos("nina") + Vector3(0, 0.1, 1.5))
	if not await _cut_at(m, ["m16_01", "m16_02", "m16_03"], nina): return false
	nina.visible = false
	var port: Dictionary = world.gen.poi_by_id.get("port_warehouse", {})
	var dest: Vector3 = m.road_near(m.poi_front("port_warehouse", 10.0) if not port.is_empty() else Vector3(540, 0, 2340), 0.0)[0]
	var away := dest - pl.global_position
	away.y = 0.0
	var start := m.road_toward(pl.global_position + away.normalized() * minf(420.0, away.length() * 0.4), dest)
	var suv := m.spawn_vehicle("armored", start[0], start[1], Color(0.05, 0.05, 0.06))
	suv.npc_driver = true
	var ai := VehicleAI.new()
	ai.set_goto(dest, 21.0)
	suv.ai = ai
	var escorts: Array = []
	for k in 2:
		var e := m.spawn_vehicle("kronos", (start[0] as Vector3) - Vector3(-sin(start[1]), 0, -cos(start[1])) * (10.0 + k * 9.0), start[1], Color(0.06, 0.06, 0.07))
		e.npc_driver = true
		var eai := VehicleAI.new()
		eai.goal = VehicleAI.Goal.FOLLOW
		eai.target = suv
		eai.desired = 24.0
		e.ai = eai
		escorts.append(e)
	if pl.vehicle == null:
		_getaway(m, pl.global_position + Vector3(6, 0, 6), "vesper", Color(0.95, 0.95, 0.95))
	suppress_police = true
	m.checks.append(func() -> String:
		if is_instance_valid(suv) and suv.health > 0.0 and suv.global_position.distance_to(dest) < 60.0:
			Audio.play_voice("m16_fail")
			return "Броневик добрался до порта"
		return "")
	var cd := {}
	var warned := [false]
	if not await m.wait_until(func() -> bool:
		m.markers = [[suv.global_position, Color(1, 0.25, 0.25), "!", "Броневик Холта"]] if is_instance_valid(suv) else []
		if is_instance_valid(suv):
			world.hud.set_objective("Уничтожьте броневик Холта, пока он не добрался до порта (%d%%)" % int(suv.health / suv.max_health * 100.0), suv.global_position)
		for e in escorts:
			if is_instance_valid(e) and e.ai and e.global_position.distance_to(pl.global_position) < 70.0 and e.ai.goal == VehicleAI.Goal.FOLLOW:
				e.ai.set_pursue(pl.vehicle if pl.vehicle else pl, 38.0)
				if not warned[0]:
					warned[0] = true
					Audio.play_voice("m16_04")
					world.hud.subtitle("Нина", "Осторожно, охрана стреляет из окон!", Color(1.0, 0.48, 0.85), 3.0)
		_driveby(escorts, cd, world.get_process_delta_time())
		return not is_instance_valid(suv) or suv.health <= 0.0, ""): return false
	m.checks.clear()
	m.markers = []
	for e in escorts:
		if is_instance_valid(e) and e.ai:
			e.ai.goal = VehicleAI.Goal.STOP
	suppress_police = false
	world.police.reset_all()
	if not await m.say_all(["m16_05", "m16_06"]): return false
	return true

## mission 17: fly the plane through the signal rings and land on the straight desert road
func _m17(m: Mission) -> bool:
	var pl := m.player()
	var ray := _ray_npc(m)
	if not await _cut_at(m, ["m17_01", "m17_02", "m17_03"], ray): return false
	var gen2 := world.gen
	var rp := Vector3(-2850.0, 0.0, 2160.0)
	rp.y = gen2.height_at(rp.x, rp.z) + 1.2
	var plane := m.spawn_vehicle("albatros", rp, -PI * 0.5, Color(0.92, 0.92, 0.95))
	plane.set_meta("free", true)
	m.checks.append(func() -> String: return "Самолёт разбит" if not is_instance_valid(plane) or plane.health <= 0.0 else "")
	if not await m.wait_until(func() -> bool: return pl.vehicle == plane,
		"Сядьте в самолёт «Альбатрос» в начале взлётной полосы (F). Shift — газ, Ctrl — сбросить, W/S — нос, A/D — крен", plane.global_position): return false
	# the course: over the airport, the river and the farms to the west, down to the desert road
	var base := [Vector2(-1500, 2160), Vector2(-700, 1500), Vector2(-1000, 500), Vector2(-2000, -200), Vector2(-3100, -150), Vector2(-3720, 200)]
	var rings_p: Array[Vector3] = []
	for b: Vector2 in base:
		var top := 0.0
		for o: Vector2 in [Vector2.ZERO, Vector2(60, 0), Vector2(-60, 0), Vector2(0, 60), Vector2(0, -60)]:
			top = maxf(top, gen2.height_at(b.x + o.x, b.y + o.y))
		rings_p.append(Vector3(b.x, maxf(110.0, top + 70.0), b.y))
	rings_p[rings_p.size() - 1].y = maxf(55.0, gen2.height_at(-3720.0, 200.0) + 45.0)
	var land := Vector3(-3720.0, 0.0, -800.0)
	land.y = gen2.height_at(land.x, land.z)
	for i in rings_p.size():
		var nxt: Vector3 = rings_p[i + 1] if i + 1 < rings_p.size() else land
		var ring := _ring(m, rings_p[i], nxt - rings_p[i])
		m.markers = [[rings_p[i], Color(1.0, 0.85, 0.2), str(i + 1), "Кольцо"]]
		if not await m.wait_until(func() -> bool:
			return is_instance_valid(plane) and plane.global_position.distance_to(rings_p[i]) < 16.0,
			"Пролетите через кольцо %d / %d" % [i + 1, rings_p.size()], rings_p[i]): return false
		Audio.play("checkpoint", -3.0)
		ring.visible = false
	m.markers = [[land, Color(1.0, 0.85, 0.2), "П", "Посадка"]]
	if not await m.wait_until(func() -> bool:
		if not is_instance_valid(plane):
			return false
		var h := plane.global_position.y - gen2.height_at(plane.global_position.x, plane.global_position.z)
		return plane.global_position.distance_to(land) < 320.0 and h < 3.5 and plane.linear_velocity.length() < 6.0,
		"Посадите самолёт на Пустынной дороге и остановитесь", land): return false
	m.markers = []
	if not await m.say("m17_04"): return false
	return true

## mission 18: Holt's men attack Ray's garage in three waves
func _m18(m: Mission) -> bool:
	var pl := m.player()
	var ray := _ray_npc(m)
	if not await _cut_at(m, ["m18_01", "m18_02"], ray): return false
	Game.give_weapon("rifle", 240)
	Game.set_health(Game.health, maxf(Game.armor, 100.0))
	world.hud.notify("Рэй дал вам штурмовую винтовку и бронежилет (%s / %s — смена оружия)" % [Settings.binding_text("weapon_next"), Settings.binding_text("weapon_prev")], 5.0)
	suppress_police = true
	var gpos := giver_pos("ray")
	var g := _gunmen(m)
	g.dmg_mult = 0.85
	g.alert()
	var guns := ["smg", "rifle", "pistol", "shotgun", "smg", "rifle"]
	for wave in 3:
		if wave == 1:
			if not await m.say("m18_03"): return false
		elif wave == 2:
			if not await m.say("m18_04"): return false
		var a := 0.6 + wave * 2.1
		var rp: Array = m.road_near(gpos + Vector3(cos(a), 0, sin(a)) * 85.0)
		var base: Vector3 = rp[0]
		var car := m.spawn_vehicle("kronos", base, rp[1], Color(0.06, 0.06, 0.07))
		car.set_mode(Vehicle.Mode.PARKED)
		for i in [4, 5, 6][wave]:
			g.add(_open_spot(base + Vector3(randf_range(-7.0, 7.0), 0, randf_range(-7.0, 7.0))), guns[(i + wave) % guns.size()])
		if not await _fight(m, g, "Волна %d/3: устраните людей Холта" % (wave + 1)): return false
	suppress_police = false
	if not is_instance_valid(ray):
		ray = _ray_npc(m)
	if not await m.goto(giver_pos("ray"), 6.0, "Вернитесь к Рэю"): return false
	if not await _cut_at(m, ["m18_05"], ray): return false
	return true

## mission 19: the motocross race in the desert: win it and Mika tells where Holt's yacht is
func _m19(m: Mission) -> bool:
	var pl := m.player()
	if not await m.say_all(["m19_01", "m19_02"]): return false
	var start := m.road_near(Vector3(-3720, 0, 560))
	if not await m.goto(start[0], 30.0, "Езжайте на старт мотокросса в Пуэбло-Секо", false, "Т"): return false
	if pl.vehicle:
		if not await m.wait_until(func() -> bool: return pl.vehicle == null or absf(pl.vehicle.speed) < 1.5, "Остановитесь"): return false
	var mika := m.spawn_npc(_open_spot((start[0] as Vector3) + Vector3(4, 0, 3)), _mika_look())
	if not await _cut_at(m, ["m19_03"], mika): return false
	var cps := _race_route([start[0], Vector3(-3720, 0, 1300), Vector3(-3720, 0, -1350)], false)
	var place := await run_race(m, start[0], start[1], cps, ["yamaha_yz450f", "honda_crf450r", "yamaha_yz450f"], "ktm_450sxf", true)
	if place == 0:
		return false
	if place > 1:
		Audio.play_voice("m19_fail")
		m.fail("Вы пришли %d-м" % place)
		return false
	mika.global_position = _open_spot(pl.global_position + Vector3(3, 0, 3))
	if not await _cut_at(m, ["m19_04"], mika): return false
	return true

## mission 20: the showdown on Holt's yacht at the marina, by night
func _m20(m: Mission) -> bool:
	var pl := m.player()
	var nina := _nina_npc(m, giver_pos("nina") + Vector3(0, 0.1, 1.5))
	if not await _cut_at(m, ["m20_01", "m20_02"], nina): return false
	nina.visible = false
	if Game.time_hours > 6.0 and Game.time_hours < 21.0:
		Game.time_hours = 22.5
	if pl.vehicle == null:
		_getaway(m, pl.global_position + Vector3(-10, 0, 8), "kronos", Color(0.05, 0.05, 0.06))
	if not Game.weapons.has("rifle"):
		Game.give_weapon("rifle", 180)
	var x0 := WorldGen.coast_x(1300.0) - 20.0 + 120.0    # the far end of the marina's main pier
	var z := 1300.0
	if not await m.goto(m.poi_pos("marina"), 60.0, "Езжайте в яхт-клуб «Марина»", false, "Я"): return false
	world.builder.force_load(Vector3(x0, 0, z), 160.0)
	var y := _build_yacht(m, x0, z)
	var deck: float = y["deck"]
	var xa: float = y["xa"]
	var g := _gunmen(m)
	suppress_police = true
	var spots := [Vector3(x0 - 14.0, 1.45, z + 1.0), Vector3(x0 - 34.0, 1.45, z - 1.2), Vector3(x0 - 56.0, 1.45, z + 0.8),
		Vector3(xa + 2.5, deck + 0.05, z + 2.0), Vector3(xa + 19.0, deck + 0.05, z - 1.0), Vector3(xa + 4.5, deck + 0.05, z - 2.2)]
	var guns := ["smg", "pistol", "rifle", "shotgun", "rifle", "smg"]
	for i in spots.size():
		var gm := g.add(spots[i], guns[i], {}, false)
		gm.set_meta("ray_floor", true)
	var holt := m.spawn_npc(Vector3(xa + 5.0, deck + 0.05, z + 0.8), _holt_look())
	holt.set_meta("ray_floor", true)
	holt.play("phone")
	if not await m.wait_until(func() -> bool: return g.alerted or pl.global_position.distance_to(Vector3(x0, 1.4, z)) < 70.0,
		"Подойдите к яхте «Сирена» в конце причала", Vector3(x0 - 4.0, 1.4, z)): return false
	if not await m.say_all(["m20_03", "m20_04"]): return false
	g.alert()
	if not await _fight(m, g, "Устраните охрану Холта на причале и на яхте"): return false
	holt.state = Ped.S.FLEE
	holt.threat = pl.global_position
	holt.timer = 9999.0
	holt.speed = 3.5
	m.checks.append(func() -> String: return "Холт погиб — он нужен живым, для суда" if holt.state == Ped.S.DEAD else "")
	if not await m.wait_until(func() -> bool:
		m.markers = [[holt.global_position, Color(1, 0.3, 0.3), "!", "Холт"]]
		holt.threat = pl.global_position
		return holt.health < 100.0, "Догоните Холта и обезвредьте его (ЛКМ)"): return false
	m.checks.clear()
	m.markers = []
	holt.state = Ped.S.HANDS_UP
	holt.timer = 9999.0
	suppress_police = false
	# the police come for him
	var shore := Vector3(WorldGen.coast_x(1300.0) - 110.0, 0, 1290.0)
	for k in 2:
		var rp: Array = m.road_near(shore + Vector3(0, 0, k * 14.0))
		var pc := m.spawn_vehicle("police", rp[0], rp[1])
		pc.siren_on = true
		pc.set_mode(Vehicle.Mode.PARKED)
	var nina2 := _nina_npc(m, _open_spot(pl.global_position + Vector3(2.0, 0, 2.0)))
	nina2.set_meta("ray_floor", true)
	nina2.global_position = Vector3(nina2.global_position.x, pl.global_position.y, nina2.global_position.z)
	if not await _cut_at(m, ["m20_05", "m20_06", "m20_07", "m20_08"], holt): return false
	world.hud.big_message("КОНЕЦ", Color(1.0, 0.85, 0.4), 5.0)
	world.hud.notify("Сюжет пройден! Все три главы позади. Сан-Мирадо ваш: гонки, работы, трюки, метро, скоростной поезд, недвижимость.", 8.0, Color(1, 0.9, 0.5))
	return true
