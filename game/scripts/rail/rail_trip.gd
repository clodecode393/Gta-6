class_name RailTrip
extends Node
## The player in a high-speed train: he walks through the cars while it runs at 350 km/h, takes a seat by the window, eats in
## the restaurant, talks with people, gets off at any station - or sits down at the controls and drives it himself.

const COND := "Проводник"
const DISP := "Диспетчер"
const COL := Color(0.75, 0.92, 1.0)
const PAY := 900                     # for a leg at the controls

var world: GameWorld
var pl: Player
var rw: Railway
var tr := {}
var ci := 0                      # the car he is in
var rooms := {}                  # car -> {r: ShipDecks, n: Node3D}
var local := Vector3.ZERO
var face := 0.0
var cam := 1                     # 0 eyes, 1 behind him, 2 the train from outside
var seat := {}
var t := {}                      # his ticket
var paid_to := -1                # the conductor has let him ride to this station
var drive := false
var _folk := {}
var _pt := 0.0
var _walk_v := 0.0
var _over := false
var _busy := false
var _owes := false             # no ticket and no money: off at the next station
var _said := {}
var _was := -1
var _from := -1
var _dash: Node3D
var _jerk := 0.0
var _rough := 0.0
var _late := 0.0
var _hud := 0.0

func begin(r: Railway, train: Dictionary) -> void:
	rw = r
	world = r.world
	pl = world.player
	tr = train
	process_priority = -5
	_was = int(tr["stop"])
	_from = _was
	var bd := 1e9
	for i in (tr["cars"] as Array).size():
		var lp := (tr["cars"][i] as Node3D).to_local(pl.global_position)
		if absf(lp.z) < bd:
			bd = absf(lp.z)
			ci = i
			local = lp
	if not own():
		t = Rail.ticket_for(_was, rw.heading(tr))
	var k := String(tr["kinds"][ci])
	_open(ci)
	var q: ShipDecks = rooms[ci]["r"]
	# in by the nearer door
	local = Vector3(0, Late.of("TrainRooms").FY, clampf(-9.5 if local.z < 0.0 else 9.5, q.z0 + 1.0, q.z1 - 1.0))
	face = PI if rw.heading(tr) > 0 else 0.0
	pl.board_train(tr["cars"][ci], local)
	pl.ride = self
	pl.yaw = face
	pl.pitch = -0.05
	pl.body.visible = true
	pl.weapon_node.visible = false
	_neighbours()
	_place()
	Progress.count("rail_trips")
	if own():
		say(COND, "Добро пожаловать в ваш поезд «%s»!" % Lang.t(String(tr["look"]["nm"])))
	elif not t.is_empty():
		say(COND, "Ваш билет до «%s», %s. Приятной поездки!" % [Rail.station(int(t["b"])), Lang.t(String(Rail.CLS[t["cls"]][0])).to_lower()])
	else:
		say(COND, "Билета нет? Ничего, купите у меня, когда тронемся.")
	world.hud.notify("[%s] — вид, [%s] — действие. На вокзалах можно выйти." % [Settings.binding_text("camera_toggle"), Settings.binding_text("interact")], 6.0, COL)
	if k == "bar":
		_said["bar"] = true

func own() -> bool:
	return int(tr["own"]) >= 0

func say(who: String, text: String, secs := 5.5) -> void:
	world.hud.subtitle(who, text, COL, secs)

func save_place() -> Vector3:
	var c := rw._st_c[maxi(_from, 0)]
	return Vector3(c.x + 20.0, Railway.PLAT_TOP + 0.3, c.y + Railway.PLAT_IN + 1.8)

func car() -> Node3D:
	return tr["cars"][ci]

func room() -> ShipDecks:
	return rooms[ci]["r"]

# ------------------------------------------------------------------ the cars
func _open(i: int) -> void:
	if rooms.has(i) or i < 0 or i >= Railway.CARS:
		return
	var look := {"band": tr["look"]["band"]} if not (tr["look"] as Dictionary).is_empty() else {}
	var r: Variant = Late.of("TrainRooms").room(tr["kinds"][i], -1.0 if i == 0 else (1.0 if i == Railway.CARS - 1 else 0.0), look)
	var n: Variant = r.finish()
	(tr["cars"][i] as Node3D).add_child(n)
	rooms[i] = {"r": r, "n": n}

func _neighbours() -> void:
	for i: int in rooms.keys():
		if absi(i - ci) > 1:
			(rooms[i]["n"] as Node).queue_free()
			rooms.erase(i)
	for d: int in [0, 1, -1]:
		_open(ci + d)
	_shells()

## from inside the hull of the cars he sees into is not drawn
func _shells() -> void:
	for i in Railway.CARS:
		var sh := (tr["cars"][i] as Node3D).get_node_or_null("Shell")
		if sh is Node3D:
			(sh as Node3D).visible = cam == 2 or not rooms.has(i)
	for i2: int in rooms:
		(rooms[i2]["n"] as Node3D).visible = cam != 2

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if _over:
		return
	if pl.ride != self or not is_instance_valid(car()) or pl.train_car != car() or pl.dead:
		_end()
		return
	_news()
	if _over:
		return
	if drive:
		_driving(delta)
	else:
		_step(delta)
	if _over:
		return
	_place()
	_pt -= delta
	if _pt <= 0.0:
		_pt = 0.4
		_people()
	_walkers(delta)
	var v := absf(float(tr["v"]))
	if v > 30.0 and cam != 2:
		pl.shake(0.012 * v / Railway.VMAX)
	if not drive:
		var nx := rw.next_stop(tr)
		world.hud.trick_live(Lang.t("%d км/ч • «%s» через %s") % [int(v * 3.6), Rail.station(nx), _mmss(rw.time_to_next(tr))] if int(tr["stop"]) < 0 else Lang.t("Вокзал «%s»") % Rail.station(int(tr["stop"])))

static func _mmss(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]

func _once(k: String) -> bool:
	if _said.has(k):
		return false
	_said[k] = true
	return true

func _news() -> void:
	var at := int(tr["stop"])
	if at >= 0 and _was < 0:
		_was = at
		_said.clear()
		Progress.count("rail_legs")
		if not t.is_empty() and int(t["b"]) == at:
			t["state"] = "used"
			t = {}
			say(COND, "Вокзал «%s». Это ваша станция, спасибо за поездку!" % Rail.station(at))
		elif not drive:
			say(COND, "Вокзал «%s». Стоянка %d секунд." % [Rail.station(at), int(Railway.DWELL_END if at in [0, Rail.stations() - 1] else Railway.DWELL)])
		_from = at
		if _owes:
			leave()
			return
	elif at < 0 and _was >= 0:
		_was = -1
		_said.clear()
		if not t.is_empty():
			t["state"] = "aboard"
		if not drive:
			say(COND, "Следующая станция — «%s». Скорость до 350 километров в час." % Rail.station(rw.next_stop(tr)))
	if at < 0 and not drive:
		var left := rw.time_to_next(tr)
		if left < 16.0 and _once("near"):
			say(COND, "Подъезжаем: вокзал «%s». Не забывайте вещи." % Rail.station(rw.next_stop(tr)))
		elif left > 20.0 and not own() and t.is_empty() and not _said.has("tix") and _from >= 0 and absf(float(tr["s"]) - rw._st_s[_from]) > 900.0:
			_said["tix"] = true
			var c := int(Rail.fare(_from, rw.next_stop(tr), "eco", 1.2))
			if Game.funds() < c:
				_owes = true
				say(COND, "Денег нет? Тогда на следующей станции придётся сойти.")
			else:
				Game.charge(c, "Билет у проводника")
				say(COND, "Билет до «%s»: $%d. Спасибо!" % [Rail.station(rw.next_stop(tr)), c])

func _step(delta: float) -> void:
	if not seat.is_empty():
		pl.yaw = wrapf(pl.yaw, -PI, PI)
		return
	var d := pl._input_dir() if cam != 2 and not world.hud.menu_open() and not _busy else Vector2.ZERO
	var mv := Basis(Vector3.UP, pl.yaw) * Vector3(d.x, 0, d.y)
	_walk_v = lerpf(_walk_v, minf(mv.length(), 1.0) * (3.8 if Input.is_action_pressed("sprint") else 2.1), clampf(delta * 8.0, 0.0, 1.0))
	if mv.length() > 0.05:
		mv = mv.normalized()
		face = lerp_angle(face, atan2(-mv.x, -mv.z), clampf(delta * 10.0, 0.0, 1.0))
		local = room().walk.go(local, mv * _walk_v * delta)
		if absf(local.z) > Late.of("TrainRooms").HL + Railway.CAR_GAP * 0.5:
			_to_car(ci + int(signf(local.z)))
	pl.body.play(("run" if _walk_v > 3.0 else "walk") if _walk_v > 0.3 else "idle", 0.15, clampf(_walk_v / 1.6, 0.6, 1.6) if _walk_v > 0.3 else 1.0)

## through the gangway into the next car
func _to_car(i: int) -> void:
	if i < 0 or i >= Railway.CARS:
		return
	var old := car()
	local.z -= signf(local.z) * (Railway.CAR_LEN + Railway.CAR_GAP)
	ci = i
	var turn := wrapf(old.global_rotation.y - car().global_rotation.y, -PI, PI)
	pl.yaw += turn
	face += turn
	pl.train_car = car()
	for k: String in _folk:
		(_folk[k]["h"] as Node).queue_free()
	_folk.clear()
	_neighbours()

func _place() -> void:
	if _over:
		return
	pl.global_transform = car().global_transform * Transform3D(Basis(Vector3.UP, face), local)
	pl.train_local = local

func next_camera() -> void:
	if drive:
		cam = 0 if cam == 2 else 2
	else:
		cam = (cam + 1) % 3
	if cam == 2:
		# from the side, not along the roof
		pl.yaw = wrapf(0.9 if rw.heading(tr) < 0 else PI - 0.9, -PI, PI)
		pl.pitch = -0.16
	elif drive or not seat.is_empty():
		pl.yaw = face
		pl.pitch = -0.05
	_shells()
	world.hud.notify(["Вид: своими глазами", "Вид: со спины", "Вид: поезд снаружи"][cam], 1.8, COL)

func camera(_delta: float) -> void:
	if _over:
		return
	var h := 1.6 if seat.is_empty() else 1.16
	var piv := local + Vector3(0, h, 0)
	if drive and cam != 2:
		piv = local + Vector3(0, 1.32, 0)
	var rot := Basis(Vector3.UP, pl.yaw)
	var len := 0.0
	if cam == 1:
		var dir := rot * Basis(Vector3.RIGHT, clampf(pl.pitch, -1.2, 0.5)) * Vector3(0, 0, 1)
		while len < 2.6:
			var p := piv + dir * (len + 0.25)
			if absf(p.x) > Late.of("TrainRooms").HW - 0.1 or p.y > Late.of("TrainRooms").TOP - 0.1 or (p.y < Late.of("TrainRooms").FY + 1.25 and absf(p.x) > 0.55) or p.z < room().z0 + 0.2 or p.z > room().z1 - 0.2:
				break
			len += 0.1
	elif cam == 2:
		piv = Vector3(0, 3.0, 0)
		len = 26.0
	pl.spring.collision_mask = 0 if cam != 2 else Layers.WORLD
	pl.spring.position = Vector3.ZERO
	pl.spring.spring_length = len
	var g := car().global_transform
	pl.cam_pivot.global_transform = Transform3D(g.basis * rot, g * piv)
	pl.cam_pitch.rotation = Vector3(clampf(pl.pitch, -1.2, 0.9), 0, 0)
	pl.camera.fov = float(Settings.g("fov"))
	if cam == 2:
		pl.camera.remove_meta("close")
	else:
		pl.camera.set_meta("close", true)
	pl.body.visible = cam == 1 and not drive and len > 0.7

# ------------------------------------------------------------------ people
func _people() -> void:
	var r := room()
	var most := 6 if Settings.is_lowend() else 13
	var want := {}
	var l := []
	for i in r.spots.size():
		l.append(["c%d" % i, r.spots[i]])
	var full := 0.55 * Rail.rush(Game.time_hours) if not own() or bool(Rail.unit(int(tr["own"])).get("on", true)) else 0.0
	for j in r.seats.size():
		var e: Dictionary = r.seats[j]
		if e != seat and absi(hash("%d %d %d %d" % [int(tr["slot"]), ci, j, _from])) % 100 < minf(full, 0.85) * 100.0:
			l.append(["s%d" % j, e])
	for k in r.strolls.size():
		l.append(["w%d" % k, {"a": r.strolls[k][0], "b": r.strolls[k][1], "p": _folk["w%d" % k]["h"].position if _folk.has("w%d" % k) else r.strolls[k][1], "yaw": 0.0, "anim": "walk", "role": "crew"}])
	l.sort_custom(func(a: Array, b: Array) -> bool: return (a[1]["p"] as Vector3).distance_squared_to(local) < (b[1]["p"] as Vector3).distance_squared_to(local))
	for e2: Array in l.slice(0, most):
		want[e2[0]] = e2[1]
	for k2: String in _folk.keys():
		if not want.has(k2):
			(_folk[k2]["h"] as Node).queue_free()
			_folk.erase(k2)
	if cam == 2 or drive:
		return
	var made := 0
	for k3: String in want:
		if _folk.has(k3) or made >= 2:
			continue
		made += 1
		_folk[k3] = _person(k3, want[k3])

func _person(k: String, w: Dictionary) -> Dictionary:
	var q := RandomNumberGenerator.new()
	q.seed = hash("%d%d%s%d" % [int(tr["slot"]), ci, k, _from])
	var look := Humanoid.random_look(q, 0.5)
	if not k.begins_with("s"):
		look.merge({"shirt": Color(0.12, 0.14, 0.24) if w.get("role", "") == "crew" else Color(0.15, 0.15, 0.18), "pants": Color("1c1d24"), "sleeves": 2, "legs": 1}, true)
	var h := Humanoid.new()
	h.set_look(look)
	rooms[ci]["n"].add_child(h)
	h.position = w["p"]
	h.rotation.y = w["yaw"]
	h.play(w["anim"], 0.0)
	return {"h": h, "a": w.get("a", Vector3.INF), "b": w.get("b", Vector3.INF), "fwd": q.randf() < 0.5, "talk": 0}

func _walkers(delta: float) -> void:
	for k: String in _folk:
		var e: Dictionary = _folk[k]
		if e["a"] == Vector3.INF:
			continue
		var h: Humanoid = e["h"]
		var goal: Vector3 = e["b"] if bool(e["fwd"]) else e["a"]
		var d := goal - h.position
		d.y = 0.0
		if d.length() < 0.4:
			e["fwd"] = not bool(e["fwd"])
			continue
		# he steps aside for the player: there is no room for two
		var by := h.position.distance_to(local) < 1.5
		h.position.x = move_toward(h.position.x, 0.42 * (-1.0 if local.x > 0.0 else 1.0) if by else 0.0, delta * 1.5)
		var stop := h.position.distance_to(local) < 0.8
		h.play("idle" if stop else "walk", 0.2)
		if not stop:
			h.position.z += signf(d.z) * 0.95 * delta
			h.rotation.y = lerp_angle(h.rotation.y, atan2(-d.x, -d.z), clampf(delta * 5.0, 0.0, 1.0))

func _near_person() -> String:
	var best := ""
	var bd := 1.4
	for k: String in _folk:
		var d := (_folk[k]["h"] as Node3D).position.distance_to(local)
		if d < bd:
			bd = d
			best = k
	return best

func talk(k: String) -> void:
	if not _folk.has(k):
		return
	var e: Dictionary = _folk[k]
	var crew := not k.begins_with("s")
	var nx := rw.next_stop(tr)
	var l := ["Следующая станция — «%s», через %s." % [Rail.station(nx), _mmss(rw.time_to_next(tr))], "Ресторан — в третьем вагоне.", "Сейчас %d километров в час. Чувствуете? Вот и я нет." % int(absf(float(tr["v"])) * 3.6)] if crew else [
		"На машине я бы ехал втрое дольше.", "Над морем вид лучше всего: садитесь справа.", "Каждый день езжу на работу в город.", "Говорят, кто-то катается на этом поезде снаружи. Сумасшедшие!",
		"В бистро неплохой кофе.", "Моя дочь считает опоры моста. Уже сбилась.", "Я задремал и проехал свою станцию…"]
	var i := (absi(hash(k)) + int(e["talk"])) % l.size()
	e["talk"] = int(e["talk"]) + 1
	say(COND if crew else "Пассажир", l[i], 4.5)

# ------------------------------------------------------------------ what one can do
func prompt() -> Dictionary:
	if _over or _busy:
		return {}
	var go := func(text: String, cb: Callable) -> Dictionary: return {"text": text, "action": "life", "cb": cb}
	if drive:
		return go.call("Отдать управление", give_up) if absf(float(tr["v"])) < 3.0 or cam == 2 else {}
	if not seat.is_empty():
		return go.call("Встать", stand)
	var at := int(tr["stop"])
	var r := room()
	if at >= 0 and absf(absf(local.z) - 9.5) < 1.6:
		return go.call("Выйти: вокзал «%s»" % Rail.station(at), leave)
	var best := {}
	var bd := 1e9
	for a: Dictionary in r.acts:
		var p: Vector3 = a["p"]
		var d := Vector2(p.x - local.x, p.z - local.z).length()
		if d < float(a["r"]) and d < bd:
			bd = d
			best = a
	if not best.is_empty():
		if String(best["id"]) == "cab":
			return go.call(cab_text(), cab)
		return go.call(best["text"], eat)
	var w := _near_person()
	if w != "" and (not w.begins_with("s") or _free_seat().is_empty()):
		return go.call("Поговорить", talk.bind(w))
	var s := _free_seat()
	if not s.is_empty():
		return go.call("Сесть у окна" if bool(s.get("win", false)) else "Сесть", sit.bind(s))
	if at >= 0:
		return go.call("Выйти: вокзал «%s»" % Rail.station(at), leave)
	return go.call("Меню пассажира", menu)

func _free_seat() -> Dictionary:
	var best := {}
	var bd := 1.0
	var r := room()
	for j in r.seats.size():
		var e: Dictionary = r.seats[j]
		var d := (e["p"] as Vector3).distance_to(local) - (0.75 if bool(e.get("win", false)) else 0.0)
		if d < bd and not _folk.has("s%d" % j):
			bd = d
			best = e
	return best

func sit(e: Dictionary) -> void:
	seat = e
	local = e["p"]
	face = e["yaw"]
	pl.yaw = face + (0.75 if local.x < 0.0 else -0.75) * (1.0 if absf(face) < 0.1 else -1.0)
	pl.body.play(e["anim"], 0.25)

func stand() -> void:
	var p: Vector3 = seat["p"] if seat.has("p") else local
	seat = {}
	local = Vector3(0, Late.of("TrainRooms").FY, clampf(p.z, room().z0 + 0.6, room().z1 - 0.6))
	if room().walk.hits(0.0, Late.of("TrainRooms").FY + 0.45, Late.of("TrainRooms").FY + 1.65, local.z, 0.27):
		local = room().start

func eat() -> void:
	var free := own()
	var items := []
	for q: Array in [["Эспрессо и круассан", 9, 12.0], ["Паста с креветками", 24, 45.0], ["Стейк с картофелем", 38, 70.0], ["Апельсиновый фреш", 7, 10.0]]:
		items.append({"text": q[0], "price": 0 if free else int(q[1]), "act": func() -> void:
			if free or Game.spend(int(q[1]), "Ресторан в поезде"):
				Audio.play("eat" if Audio.has_sound("eat") else "ui_click", -6.0)
				world.hud.close_menu()
				world.hud.notify("%s: +%d здоровья" % [Lang.t(String(q[0])), Game.heal(float(q[2]))], 3.0, COL)})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Бистро", items)

func menu() -> void:
	var items := []
	var nx := rw.next_stop(tr)
	if int(tr["stop"]) < 0:
		items.append({"text": "Проспать до станции «%s» (%s)" % [Rail.station(nx), _mmss(rw.time_to_next(tr))], "act": func() -> void:
			world.hud.close_menu()
			skip()})
	items.append({"text": "Вид: %s" % Lang.t(["своими глазами", "со спины", "поезд снаружи"][(cam + 1) % 3]), "act": func() -> void:
		world.hud.close_menu()
		next_camera()})
	var bar := (tr["kinds"] as Array).find("bar")
	if bar >= 0 and ci != bar:
		items.append({"text": "Пройти в ресторан", "act": func() -> void:
			world.hud.close_menu()
			walk_to(bar)})
	var front := Railway.CARS - 1 if rw.heading(tr) > 0 else 0
	if ci != front:
		items.append({"text": "Пройти к кабине машиниста", "act": func() -> void:
			world.hud.close_menu()
			walk_to(front)})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Поезд до «%s»" % Rail.station(Rail.stations() - 1 if rw.heading(tr) > 0 else 0), items)

func walk_to(i: int) -> void:
	if _busy or _over:
		return
	_busy = true
	await world.hud.fade(1.0, 0.25)
	if not _over:
		seat = {}
		local = Vector3(0, Late.of("TrainRooms").FY, 0)
		ci = i
		pl.train_car = car()
		for k: String in _folk:
			(_folk[k]["h"] as Node).queue_free()
		_folk.clear()
		_neighbours()
		var r := room()
		local = r.start
		for a: Dictionary in r.acts:
			local = Vector3(-0.1, Late.of("TrainRooms").FY, (a["p"] as Vector3).z)
		_place()
	await world.hud.fade(0.0, 0.25)
	_busy = false

func skip() -> void:
	if _busy or _over or int(tr["stop"]) >= 0:
		return
	_busy = true
	await world.hud.fade(1.0, 0.35)
	if not _over:
		var w := maxf(rw.time_to_next(tr) - 2.0, 0.0)
		rw.clock += w
		Game.skip_hours(w * 24.0 / Game.DAY_LENGTH_SEC)
		rw._physics_process(0.0)
	await world.hud.fade(0.0, 0.35)
	_busy = false

# ------------------------------------------------------------------ at the controls
func cab_text() -> String:
	if not _front():
		return "Кабина машиниста: поезд едет в другую сторону"
	if int(tr["stop"]) < 0:
		return "Кабина машиниста: дождитесь станции"
	return "Сесть за управление" if own() else "Работа машинистом: провести поезд ($%d за перегон)" % PAY

func _front() -> bool:
	return ci == (Railway.CARS - 1 if rw.heading(tr) > 0 else 0)

func cab() -> void:
	if not _front() or int(tr["stop"]) < 0 or tr.has("hand"):
		return
	drive = true
	cam = 0
	seat = {}
	var dir := rw.heading(tr)
	local = Vector3(0, Late.of("TrainRooms").FY + 0.1, dir * (Late.of("TrainRooms").HL - 7.6))
	face = PI if dir > 0 else 0.0
	pl.yaw = face
	pl.pitch = -0.04
	_shells()
	_dashboard(dir)
	_start_hand()
	world.hud.notify("[%s] — разгон, [%s] — тормоз. Не превышайте скорость и остановитесь точно у отметки «0 м»." % [Settings.binding_text("move_forward"), Settings.binding_text("move_back")], 9.0, COL)
	say(DISP, "Путь свободен. Отправляйтесь на «%s» по расписанию." % Rail.station(int(tr["hand"]["goal"])))

func _start_hand() -> void:
	var seg := (int(tr["seg"]) + 1) % rw._segs.size()
	tr["hand"] = {"s": float(tr["s"]), "v": 0.0, "u": 0.0, "dir": rw.heading(tr), "goal": rw.next_stop(tr), "seg": seg}
	_jerk = 0.0
	_rough = 0.0
	_late = 0.0
	Audio.play_at(rw._horn_sound(), car().global_position, 0.0, 1.0, 500.0)

func _dashboard(dir: int) -> void:
	var k := BuildKit.new(Transform3D(Basis(Vector3.UP, PI if dir > 0 else 0.0), Vector3(0, 0, 0)), null)
	k.indoor = true
	var z: Variant = -(Late.of("TrainRooms").HL - 7.6) - 0.62
	var y: Variant = Late.of("TrainRooms").FY + 0.1
	k.box(Vector3(-1.3, y, z - 0.5), Vector3(1.3, y + 0.86, z), Color(0.2, 0.22, 0.26), false)
	for i in 3:
		k.glow(Vector3(-0.72 + i * 0.5, y + 0.861, z - 0.42), Vector3(-0.3 + i * 0.5, y + 0.875, z - 0.14), [Color(0.1, 0.5, 0.75), Color(0.1, 0.6, 0.35), Color(0.65, 0.45, 0.1)][i])
	k.cyl(Vector3(0.95, y + 0.86, z - 0.25), Vector3(0.95, y + 1.0, z - 0.25), 0.025, Color(0.7, 0.1, 0.1))
	for sd: float in [-1.0, 1.0]:
		k.box(Vector3(sd * 1.05, y + 0.8, z - 1.1), Vector3(sd * 1.14, y + 2.3, z - 1.0), Color(0.85, 0.86, 0.88), false)
	k.box(Vector3(-1.3, y + 2.2, z - 1.2), Vector3(1.3, y + 2.4, z + 1.0), Color(0.85, 0.86, 0.88), false)
	_dash = k.finish()
	car().add_child(_dash)

func _driving(delta: float) -> void:
	if not tr.has("hand"):
		_leg_over()
		return
	var h: Dictionary = tr["hand"]
	var u := 0.0
	if not world.hud.menu_open() and not bool(h.get("stood", false)):
		u = Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	if absf(u - float(h["u"])) > 0.01:
		_jerk += absf(u - float(h["u"])) * 0.02
	h["u"] = move_toward(float(h["u"]), u, delta * 1.6)
	var v := float(h["v"])
	var lim := rw.hand_limit(tr)
	if v > lim + 2.0:
		_rough += delta * (v - lim) * 0.05
	var left := (rw._st_s[int(h["goal"])] - float(h["s"])) * float(h["dir"])
	# against the timetable: how far the train of the plan is ahead, in seconds
	var plan := rw.state_at(rw.clock + float(tr["offset"]))
	var gap := (float(plan[0]) - float(h["s"])) * float(h["dir"])
	if int(plan[4]) == int(h["seg"]) or int(plan[2]) == int(h["goal"]):
		_late = gap / maxf(v, 25.0) if gap > 0.0 else gap / maxf(absf(float(plan[1])), 25.0)
		if int(plan[2]) == int(h["goal"]) and not bool(h.get("stood", false)):
			_late = maxf(_late, 0.0) + (Railway.DWELL_END if int(h["goal"]) in [0, Rail.stations() - 1] else Railway.DWELL) - float(plan[3])
	_hud -= delta
	if _hud <= 0.0:
		_hud = 0.1
		if bool(h.get("stood", false)):
			world.hud.trick_live(Lang.t("Стоянка: пассажиры выходят и садятся"))
		else:
			world.hud.trick_live(Lang.t("%d / %d км/ч • %d м • %s") % [int(v * 3.6), int(lim * 3.6), int(left), Lang.t("по расписанию") if absf(_late) < 5.0 else (Lang.t("опоздание %d с") % int(_late) if _late > 0.0 else Lang.t("раньше на %d с") % int(-_late))])
	if v > lim + 4.0 and _once("fast"):
		say(DISP, "Превышение! На этом участке не больше %d км/ч." % int(lim * 3.6))
	elif v < lim:
		_said.erase("fast")
	if bool(h.get("stood", false)):
		return
	if v < 0.25 and absf(left) < 9.0 and float(h["u"]) <= 0.05:
		h["stood"] = true
		h["err"] = absf(left)
		h["v"] = 0.0
		_paid(h)
	elif left < -9.0:
		_taken("Вы проехали остановку. Управление взял диспетчер.")
	elif _late > Railway.HAND_LATE:
		_taken("Вы сильно отстаёте от расписания. Управление взял диспетчер.")

func _paid(h: Dictionary) -> void:
	var err := float(h["err"])
	var stars := 1 + int(err < 5.0) + int(err < 2.0) + int(absf(_late) < 8.0) + int(_rough < 1.0)
	var pay := int(PAY * (0.4 + 0.2 * stars) * (1.0 if not own() else 0.5))
	Game.add_money(pay, "Работа машиниста")
	Progress.count("rail_driven")
	if stars == 5:
		Progress.count("rail_perfect")
		if own():
			Rail.co()["rep"] = minf(float(Rail.co()["rep"]) + 1.0, 100.0)
	Progress.add_xp(40 + stars * 20, "drive")
	world.hud.big_message("★".repeat(stars) + "☆".repeat(5 - stars), Color(1.0, 0.85, 0.3), 2.5)
	say(DISP, "Остановка в %.1f метра от отметки. Вам начислено $%d." % [err, pay])
	Audio.play("cash" if Audio.has_sound("cash") else "ui_click", -5.0)

## the train has stood long enough: on to the next station, or out of the cab at the end of the line
func _leg_over() -> void:
	if int(tr["stop"]) < 0:
		_out_of_cab()
		return
	if _front():
		if float(rw.state_at(rw.clock + float(tr["offset"]))[3]) < 0.6:
			_start_hand()
			say(DISP, "Можно ехать. Следующая — «%s»." % Rail.station(int(tr["hand"]["goal"])), 4.0)
		else:
			world.hud.trick_live(Lang.t("Отправление через %d с") % ceili(float(rw.state_at(rw.clock + float(tr["offset"]))[3])))
	else:
		say(DISP, "Конечная. Отличная смена! Кабина на другом конце поезда.")
		_out_of_cab()

func _taken(text: String) -> void:
	tr.erase("hand")
	world.hud.big_message("УПРАВЛЕНИЕ У ДИСПЕТЧЕРА", Color(1, 0.4, 0.4), 2.5)
	say(DISP, text)
	_out_of_cab()

func give_up() -> void:
	tr.erase("hand")
	_out_of_cab()

func _out_of_cab() -> void:
	drive = false
	if is_instance_valid(_dash):
		_dash.queue_free()
	cam = 1
	local = Vector3(0, Late.of("TrainRooms").FY, room().z0 + 1.6 if room().nose_at(-1.0) else room().z1 - 1.6)
	_shells()
	world.hud.trick_live("")

# ------------------------------------------------------------------ the end of the ride
## off at the station (`forced`: the train is taken away)
func leave(forced := false) -> void:
	var at := int(tr["stop"])
	if _over or at < 0 and not forced:
		return
	var si := at if at >= 0 else maxi(_from, 0)
	var x := rw.off_at(car(), si, local.z)
	if at < 0:
		x.origin = save_place()
	_end()
	pl.leave_train(x.origin, x.basis.get_euler().y)
	world.hud.notify("Вокзал «%s»" % Rail.station(si), 2.5)

func _end() -> void:
	if _over:
		return
	_over = true
	if _busy:
		world.hud.fade(0.0, 0.3)        # (he was gone while the screen was black)
	tr.erase("hand")
	if not t.is_empty() and String(t["state"]) == "aboard":
		t["state"] = "used"
	cam = 2
	for i in Railway.CARS:
		var c: Variant = tr["cars"][i]
		if is_instance_valid(c):
			var sh := (c as Node3D).get_node_or_null("Shell")
			if sh is Node3D:
				(sh as Node3D).visible = true
	for i2: int in rooms:
		if is_instance_valid(rooms[i2]["n"]):
			(rooms[i2]["n"] as Node).queue_free()
	rooms.clear()
	_folk.clear()
	if is_instance_valid(_dash):
		_dash.queue_free()
	pl.weapon_node.visible = true
	pl._update_weapon_mesh()
	world.hud.trick_live("")
	if rw.trip == self:
		rw.trip = null
	queue_free()
