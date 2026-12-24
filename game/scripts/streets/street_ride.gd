class_name StreetRide
extends Node
## The player as a passenger in the streets: he walks about in a city bus, sits down, gets off at a stop - or sits in a
## robotaxi that drives itself to the place he has chosen.

const COL := Color(0.65, 1.0, 0.8)

var world: GameWorld
var pl: Player
var sw: StreetWorld
var c := {}                      # the car in the traffic
var q := {}                      # the bus of the timetable ({}: a robotaxi)
var room: ShipDecks
var node: Node3D
var v: Vehicle
var local := Vector3.ZERO
var face := 0.0
var cam := 0                     # 0 eyes, 1 behind him, 2 from outside
var seat := {}
var stops := 0
var _folk := {}
var _pt := 0.0
var _hud := 0.0
var _walk_v := 0.0
var _over := false
var _busy := false
var _talk := 0
var _rest := Vector3.ZERO        # where he is put if the bus is gone
var _seed := 0

func begin(s: StreetWorld, car: Dictionary, bus: Dictionary) -> void:
	sw = s
	world = s.world
	pl = world.player
	c = car
	q = bus
	v = c["v"]
	process_priority = -5
	_rest = pl.global_position
	_seed = randi() % 1000
	if taxi():
		var st: Vector3 = v.data["seat"]
		local = Vector3(absf(st.x), st.y, st.z)
		pl.board_train(v, local)
		pl.ride = self
		pl.yaw = 0.0
		pl.pitch = -0.05
		say("Роботакси", "Добрый день! Маршрут построен, пристегнитесь, пожалуйста.")
	else:
		room = Late.of("BusRooms").room(v.data["size"], v.color1)
		node = room.finish()
		v.add_child(node)
		local = room.start
		pl.board_train(v, local)
		pl.ride = self
		pl.yaw = 0.0
		pl.pitch = -0.05
		cam = 1
		Audio.play_at("door_open", v.global_position, -4.0)
		if own():
			say("Водитель", "Здравствуйте, начальник! Проезд для вас, конечно, бесплатный.")
		else:
			say("Водитель", "Проходите в салон. Следующая — «%s»." % Lang.t(Transit.stop_name(next_stop())))
	pl.weapon_node.visible = false
	_shell()
	_place()
	Progress.count("bus_rides" if not taxi() else "robo_rides")
	world.hud.notify("[%s] — вид, [%s] — действие." % [Settings.binding_text("camera_toggle"), Settings.binding_text("interact")], 5.0, COL)

func taxi() -> bool:
	return q.is_empty()

func own() -> bool:
	return int(q.get("own", -1)) >= 0

func busy() -> bool:
	return _busy

func say(who: String, text: String, secs := 4.5) -> void:
	world.hud.subtitle(who, text, COL, secs)

func save_place() -> Vector3:
	return _kerb()

## a place on the pavement beside the doors
func _kerb() -> Vector3:
	if not is_instance_valid(v):
		return _rest
	var g := world.gen
	var e := int(c["e"])
	var right := v.global_basis.x
	var d := float((v.data["size"] as Vector3).x) * 0.5 + 0.9
	if not bool(c.get("turn", false)):
		var ed: Dictionary = g.edges[e]
		d = maxf(d, float(ed["width"]) * 0.5 - world.traffic._lane_offset(ed, int(c["lane"])) + 0.9)
	var p := v.global_position + right * d
	if room != null:
		p += v.global_basis.z * room.doors[mini(1, room.doors.size() - 1)]
	for i in 4:
		if Transit.by_metro(p, 7.0):
			p += v.global_basis.z * 5.0
	p.y = maxf(p.y, g.height_at(p.x, p.z)) + 0.35
	return p

func standing() -> bool:
	return float(c.get("wait", 0.0)) > 0.0 and float(c["spd"]) < 0.4

func next_stop() -> int:
	var at: Dictionary = c["plan"]["at"]
	var n := (c["plan"]["edges"] as Array).size()
	for i in n + 1:
		var k := (int(c["k"]) + i) % n
		if at.has(k) and not (i == 0 and (bool(c.get("done", false)) or standing())):
			return int(at[k])
	return -1

## metres to the next stop
func left() -> float:
	var g := world.gen
	var at: Dictionary = c["plan"]["at"]
	var es: Array = c["plan"]["edges"]
	var s := -float(c["s"])
	for i in es.size() + 1:
		var k := (int(c["k"]) + i) % es.size()
		var L := float(g.edges[es[k]]["len"])
		if at.has(k) and not (i == 0 and (bool(c.get("done", false)) or standing())):
			return maxf(s + float((c["plan"].get("halt", {}) as Dictionary).get(k, L * 0.5)), 0.0)
		s += L
	return 0.0

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if _over:
		return
	if not is_instance_valid(v) or pl.ride != self or pl.train_car != v or pl.dead:
		_end()
		return
	if not sw._alive(c):
		var broke := not _busy
		leave(true)
		if broke:
			world.hud.notify("Дальше не едем: авария.", 3.5)
		return
	if not taxi():
		_step(delta)
	else:
		pl.body.visible = false
	_place()
	_pt -= delta
	if _pt <= 0.0 and not taxi():
		_pt = 0.5
		_people()
	_hud -= delta
	if _hud <= 0.0:
		_hud = 0.2
		var kmh := int(float(c["spd"]) * 3.6)
		if taxi():
			world.hud.trick_live(Lang.t("%d км/ч • до места %d м") % [kmh, int(left())])
		elif standing():
			world.hud.trick_live(Lang.t("Остановка «%s»") % Lang.t(Transit.stop_name(int(c["plan"]["at"][int(c["k"])]))))
		else:
			world.hud.trick_live(Lang.t("%d км/ч • «%s» через %d м") % [kmh, Lang.t(Transit.stop_name(next_stop())), int(left())])

func _step(delta: float) -> void:
	if not seat.is_empty():
		return
	var d := pl._input_dir() if cam != 2 and not world.hud.menu_open() and not _busy else Vector2.ZERO
	var mv := Basis(Vector3.UP, pl.yaw) * Vector3(d.x, 0, d.y)
	_walk_v = lerpf(_walk_v, minf(mv.length(), 1.0) * 1.8, clampf(delta * 8.0, 0.0, 1.0))
	if mv.length() > 0.05:
		mv = mv.normalized()
		face = lerp_angle(face, atan2(-mv.x, -mv.z), clampf(delta * 10.0, 0.0, 1.0))
		local = room.walk.go(local, mv * _walk_v * delta)
	pl.body.play("walk" if _walk_v > 0.3 else "idle", 0.15, clampf(_walk_v / 1.6, 0.6, 1.6) if _walk_v > 0.3 else 1.0)

func _place() -> void:
	if _over:
		return
	pl.global_transform = v.global_transform.orthonormalized() * Transform3D(Basis(Vector3.UP, face), local)
	pl.train_local = local

func _shell() -> void:
	if not is_instance_valid(v):
		return
	if taxi():
		v.set_interior_view(cam != 2)
		return
	v.body_mi.visible = cam == 2
	v.lod_mi.visible = cam == 2 and v.data["lod"] != v.data["body"]
	node.visible = cam != 2
	for wn: Node3D in v.wheel_nodes:
		wn.visible = cam == 2            # (they reach through the low floor)

func next_camera() -> void:
	cam = (cam + 1) % 3 if not taxi() else (2 if cam == 0 else 0)
	if cam == 2:
		pl.yaw = 0.6
		pl.pitch = -0.2
	else:
		pl.yaw = face
		pl.pitch = -0.05
	_shell()
	world.hud.notify(["Вид: своими глазами", "Вид: со спины", "Вид: снаружи"][cam], 1.8, COL)

func camera(_delta: float) -> void:
	if _over or not is_instance_valid(v):
		return
	var sz: Vector3 = v.data["size"]
	var piv := local + Vector3(0, 1.58 if seat.is_empty() else 1.12, 0)
	if taxi():
		var roof: float = float(v.data["center_y"]) + sz.y * 0.5
		piv = local + Vector3(0, clampf(roof - 0.22 - local.y, 0.5, 1.15), -0.1)
	var rot := Basis(Vector3.UP, pl.yaw)
	var len := 0.0
	if cam == 1:
		var dir := rot * Basis(Vector3.RIGHT, clampf(pl.pitch, -1.2, 0.5)) * Vector3(0, 0, 1)
		while len < 2.4:
			var p := piv + dir * (len + 0.25)
			if absf(p.x) > room.hw - 0.1 or p.y > room.top - 0.1 or (p.y < Late.of("BusRooms").FY + 1.15 and absf(p.x) > 0.3) or p.z < room.z0 + 0.2 or p.z > room.z1 - 0.2:
				break
			len += 0.1
	elif cam == 2:
		piv = Vector3(0, sz.y * 0.8, 0)
		len = 13.0 if not taxi() else 6.5
	pl.spring.collision_mask = 0 if cam != 2 else Layers.WORLD
	pl.spring.position = Vector3.ZERO
	pl.spring.spring_length = len
	var g := v.global_transform.orthonormalized()
	pl.cam_pivot.global_transform = Transform3D(g.basis * rot, g * piv)
	pl.cam_pitch.rotation = Vector3(clampf(pl.pitch, -1.2, 0.9), 0, 0)
	pl.camera.fov = float(Settings.g("fov"))
	if cam == 2:
		pl.camera.remove_meta("close")
	else:
		pl.camera.set_meta("close", true)
	pl.body.visible = cam == 1 and len > 0.7

# ------------------------------------------------------------------ people
func _people() -> void:
	var want := {"crew": room.spots[0]}
	var most := 5 if Settings.is_lowend() else 11
	var full := clampf(0.42 * Rail.rush(Game.time_hours), 0.05, 0.8)
	var l := []
	for j in room.seats.size():
		if room.seats[j] != seat and absi(hash("%d s%d %d" % [_seed, j, (stops + j) / 5])) % 100 < full * 100.0:
			l.append(["s%d" % j, room.seats[j]])
	for k in room.stands.size():
		if absi(hash("%d t%d %d" % [_seed, k, (stops + k) / 3])) % 100 < full * 60.0 and (_folk.has("t%d" % k) or (room.stands[k]["p"] as Vector3).distance_to(local) > 1.0):
			l.append(["t%d" % k, room.stands[k]])
	for e: Array in l.slice(0, most):
		want[e[0]] = e[1]
	for k2: String in _folk.keys():
		if not want.has(k2):
			(_folk[k2] as Node).queue_free()
			_folk.erase(k2)
	if cam == 2:
		return
	var made := 0
	for k3: String in want:
		if _folk.has(k3) or made >= 2:
			continue
		made += 1
		var r := RandomNumberGenerator.new()
		r.seed = hash("%d%s%d" % [_seed, k3, stops / 2])
		var look := Humanoid.random_look(r, 0.5)
		if k3 == "crew":
			look.merge({"shirt": Color(0.2, 0.3, 0.45), "pants": Color("1c1d24"), "sleeves": 2, "legs": 1}, true)
		var h := Humanoid.new()
		h.set_look(look)
		node.add_child(h)
		h.position = want[k3]["p"]
		h.rotation.y = want[k3]["yaw"]
		h.play(want[k3]["anim"], 0.0)
		_folk[k3] = h

func _person() -> String:
	var best := ""
	var bd := 1.2
	for k: String in _folk:
		var d := (_folk[k] as Node3D).position.distance_to(local)
		if k != "crew" and d < bd:
			bd = d
			best = k
	return best

func talk(driver := false) -> void:
	_talk += 1
	if driver:
		var w := Transit.way(q["stops"])
		say("Водитель", ["Следующая — «%s», ещё %d метров." % [Lang.t(Transit.stop_name(next_stop())), int(left())], "Полный круг — %.1f км." % (float(w["len"]) / 1000.0), "Электрический: тихо, и плечи к вечеру не болят." if String(q["model"]) != "bus" else "Старый дизель, зато надёжный."][_talk % 3])
	else:
		say("Пассажир", ["На этом автобусе я всегда успеваю.", "Лучше, чем искать парковку в центре.", "Вы не знаете, скоро конечная?", "Опять красный… Ничего, я слушаю музыку.", "Вчера здесь проехала гонка, представляете?"][_talk % 5])

# ------------------------------------------------------------------ what one can do
func prompt() -> Dictionary:
	if _over or _busy:
		return {}
	var go := func(text: String, cb: Callable) -> Dictionary: return {"text": text, "action": "life", "cb": cb}
	if taxi():
		return go.call("Меню поездки", menu)
	if standing() and (not seat.is_empty() or _door_near() or left_time() < 4.0):
		return go.call("Выйти: «%s»" % Lang.t(Transit.stop_name(int(c["plan"]["at"][int(c["k"])]))), leave)
	if not seat.is_empty():
		return go.call("Встать", stand)
	for a: Dictionary in room.acts:
		if (a["p"] as Vector3).distance_to(local) < float(a["r"]):
			return go.call(a["text"], talk.bind(true))
	var s := _free_seat()
	if not s.is_empty():
		return go.call("Сесть у окна" if bool(s["win"]) else "Сесть", sit.bind(s))
	if _person() != "":
		return go.call("Поговорить", talk)
	return go.call("Меню пассажира", menu)

func left_time() -> float:
	return float(c.get("wait", 0.0))

func _door_near() -> bool:
	return room.doors.any(func(d: float) -> bool: return absf(d - local.z) < 1.2)

func _free_seat() -> Dictionary:
	var best := {}
	var bd := 1.15
	for j in room.seats.size():
		var d := (room.seats[j]["p"] as Vector3).distance_to(local)
		if d < bd and not _folk.has("s%d" % j):
			bd = d
			best = room.seats[j]
	return best

func sit(e: Dictionary) -> void:
	seat = e
	local = e["p"]
	face = e["yaw"]
	pl.yaw = face + (0.6 if local.x < 0.0 else -0.6)
	pl.body.play(e["anim"], 0.25)

func stand() -> void:
	var z: float = (seat["p"] as Vector3).z if seat.has("p") else room.start.z
	seat = {}
	local = Vector3(0.12, Late.of("BusRooms").FY, clampf(z, room.z0 + 2.0, room.z1 - 0.6))
	if room.walk.hits(local.x, Late.of("BusRooms").FY + 0.45, Late.of("BusRooms").FY + 1.65, local.z, 0.27):
		local = room.start

func menu() -> void:
	var items := []
	if taxi():
		items.append({"text": "Приехать сразу (перемотать время)", "act": func() -> void:
			world.hud.close_menu()
			skip()})
		items.append({"text": "Остановиться здесь", "act": func() -> void:
			world.hud.close_menu()
			leave(true)})
	else:
		items.append({"text": "Проехать до остановки «%s»" % Lang.t(Transit.stop_name(next_stop())), "act": func() -> void:
			world.hud.close_menu()
			skip()})
	items.append({"text": "Сменить вид", "act": func() -> void:
		world.hud.close_menu()
		next_camera()})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Роботакси" if taxi() else Lang.t("Автобус %s") % q["no"], items)

## to the next stop behind a black screen
func skip() -> void:
	if _busy or _over or standing():
		return
	_busy = true
	await world.hud.fade(1.0, 0.35)
	if not _over and sw._alive(c):
		var at: Dictionary = c["plan"]["at"]
		var n := (c["plan"]["edges"] as Array).size()
		var secs := left() / Transit.VS
		for i in n:
			var k := (int(c["k"]) + i) % n
			if at.has(k) and not (i == 0 and bool(c.get("done", false))):
				var L := float(world.gen.edges[c["plan"]["edges"][k]]["len"])
				world.traffic.jump(c, k, maxf(float((c["plan"].get("halt", {}) as Dictionary).get(k, L * 0.5)) - 7.0, 4.0))
				break
		_place()
		world.traffic.center = pl.global_position
		sw.clock += secs
		Game.skip_hours(secs * 24.0 / Game.DAY_LENGTH_SEC)
		world.builder.force_load(pl.global_position)
		world.streamer.force_load(pl.global_position)
	await world.hud.fade(0.0, 0.35)
	_busy = false

## the car has come to a stop of the line (−1: the end of an ordered ride)
func at_stop(stop: int) -> void:
	if stop < 0:
		say("Роботакси", "Мы на месте. Хорошего дня!")
		leave(true)
		return
	stops += 1
	Progress.count("bus_stops")
	Audio.play_at("door_open", v.global_position, -6.0)
	say("Водитель", "Остановка «%s»." % Lang.t(Transit.stop_name(stop)), 3.5)

func leave(anywhere := false) -> void:
	if _over or (not anywhere and not standing()):
		return
	var p := _kerb()
	var y := (v.global_rotation.y if is_instance_valid(v) else 0.0) - PI * 0.5
	_end()
	pl.leave_train(p, y)

func _end() -> void:
	if _over:
		return
	_over = true
	if _busy:
		world.hud.fade(0.0, 0.3)        # (he was gone while the screen was black)
	cam = 2
	if is_instance_valid(v):
		_shell()
		v.set_interior_view(false)
	if is_instance_valid(node):
		node.queue_free()
	_folk.clear()
	pl.weapon_node.visible = true
	pl._update_weapon_mesh()
	world.hud.trick_live("")
	sw.ride_over()
	queue_free()
