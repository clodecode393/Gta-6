class_name Voyage
extends Node
## The player aboard: he walks about the decks while the ship really sails, eats, swims, sleeps in his cabin, watches the
## show, talks with the captain; his car stands on the car deck. He may go ashore wherever she lies.

const CREW := "Стюард"
const CAPT := "Капитан"
const COL := Color(0.75, 0.92, 1.0)

var sea: SeaWorld
var world: GameWorld
var pl: Player
var id := ""
var s := {}                      # the ship's record
var t := {}                      # the ticket ({}: her owner)
var type := ""
var node: Ship
var decks: ShipDecks
var inside: Node3D
var car: Vehicle = null
var car_at := Transform3D()
var local := Vector3.ZERO
var face := 0.0
var cam := 1                     # 0 eyes, 1 behind him, 2 the ship from outside
var seat := {}                   # where he sits or lies
var swim := false
var show_t := -1.0
var q := {}
var _was_at := "?"
var _said := {}
var _walk_v := 0.0
var _over := false
var _busy := false
var _pt := 0.0
var _folk := {}                  # key -> {h, p, yaw, a, b, k}
var _snd: AudioStreamPlayer3D
var _sea_snd: AudioStreamPlayer3D
var _glass := false              # looks through the binoculars
var _sight := 0.0
var _last_port := ""
var _slide := -1.0
var _layers := Vector2i.ZERO

func begin(sw: SeaWorld, ship: String, ticket: Dictionary, v: Vehicle) -> void:
	sea = sw
	world = sw.world
	pl = world.player
	id = ship
	t = ticket
	s = Sea.ship(id)
	type = s["t"]
	node = sw.ships[id]["node"]
	process_priority = -5
	q = sw.state(id)
	_was_at = String(q["at"])
	_last_port = _was_at if _was_at != "" else String((q["leg"] as Dictionary).get("from", ""))
	decks = ShipDecks.new(type, Sea.look(s))
	decks.locked("all" if own() else String(t.get("cab", "")))
	inside = decks.finish()
	node.add_child(inside)
	node.solid(false)
	if not t.is_empty() and String(t["state"]) == "paid":
		t["state"] = "aboard"
	local = decks.start
	face = PI * 0.5 if Sea.quay_side(_last_port) < 0.0 else -PI * 0.5
	if v != null and not decks.cars.is_empty():
		car = v
		var c: Dictionary = decks.cars[decks.cars.size() / 2]
		car_at = Transform3D(Basis(Vector3.UP, 0.0), (c["p"] as Vector3) + Vector3(0, 0.05, 0))
		_layers = Vector2i(v.collision_layer, v.collision_mask)
		v.freeze = true
		v.collision_layer = 0
		v.collision_mask = 0
		v.set_meta("mission", "ferry")
		local = decks.walk.go(car_at.origin + Vector3(1.6, 0, 0), Vector3(0.01, 0, 0))
	_snd = Audio.make_emitter(node, "engine_boat", -24.0, 220.0)
	_sea_snd = Audio.make_emitter(node, "amb_ocean", -18.0, 200.0)
	pl.board_train(node, local)
	pl.ride = self
	pl.yaw = face
	pl.body.visible = true
	pl.weapon_node.visible = false
	_cars()
	_place()
	if own():
		say(CREW, "Добро пожаловать на борт! «%s» в вашем распоряжении." % Lang.t(String(s["nm"])))
	elif String(t["cab"]) != "":
		say(CREW, "Добро пожаловать на «%s»! Ваша каюта %d на палубе «Каюты», лифт — прямо по курсу." % [Lang.t(String(s["nm"])), int(t["no"])], 7.0)
	else:
		say(CREW, "Добро пожаловать на паром! Салон и кафе — наверху, лестница впереди.", 6.0)
	world.hud.notify("[%s] — вид, [%s] — действие. Сойти можно там же, где вошли, пока корабль стоит." % [Settings.binding_text("camera_toggle"), Settings.binding_text("interact")], 7.0, COL)
	Progress.count("voyages")

func own() -> bool:
	return Fleet.mine(id)

func kind() -> String:
	return Sea.kind(type)

func say(who: String, text: String, secs := 6.0) -> void:
	world.hud.subtitle(who, text, COL, secs)

func note(text: String, secs := 4.0) -> void:
	world.hud.notify(text, secs, COL)

func once(k: String) -> bool:
	if _said.has(k):
		return false
	_said[k] = true
	return true

func save_place() -> Vector3:
	return sea.shore(_last_port).origin

func docked() -> bool:
	return Sea.at_berth(q) and String(q["b"]) != ""

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if _over:
		return
	if pl.ride != self or pl.train_car != node or not is_instance_valid(node) or pl.dead:
		_gone()
		return
	if Game.paused_time:
		sea.extra += delta / Sea.HOUR
	q = sea.state(id)
	if q.is_empty():
		leave()
		return
	_news()
	_step(delta)
	_place()
	if show_t >= 0.0:
		_show(delta)
	_pt -= delta
	if _pt <= 0.0:
		_pt = 0.35
		_people()
	_walkers(delta)
	_sound()

## what is announced: casting off, the sea, the next port
func _news() -> void:
	var at := String(q["at"])
	var g: Dictionary = q["leg"]
	if docked() and at != _was_at:
		_was_at = at
		_last_port = at
		_said.clear()
		Audio.play("horn_truck", -5.0, 0.42)
		world.isle.ensure(node.global_position)
		sea.ensure(at)
		var there: bool = not t.is_empty() and Sea.now() >= float(t["t1"]) - 0.2
		if there:
			t["state"] = "used"
		if own():
			say(CAPT, "Мы пришли в %s. Трап подан." % Lang.t(Sea.port_name(at)))
		elif String(t.get("cab", "")) != "" and not there:
			say(CAPT, "Мы пришли в %s. Стоим до 18:00: можно погулять по острову и вернуться." % Lang.t(Sea.port_name(at)), 8.0)
		else:
			say(CAPT, "Мы пришли в %s. Спасибо, что были с нами!" % Lang.t(Sea.port_name(at)), 7.0)
			note("Это ваш порт: %s" % ("садитесь в машину и съезжайте на берег" if car != null else "трап — там же, где вы вошли"), 7.0)
		Progress.add_xp(110, "life")
		Progress.count("ports")
	elif docked() and not g.is_empty():
		var left := (float(q["until"]) - Sea.now() - sea.extra) * 60.0
		if left < 20.0 and once("soon"):
			say(CREW, "Через %d минут отходим. Провожающих просим сойти на берег." % maxi(int(left), 1))
	if not docked() and String(q["at"]) == "" and not g.is_empty() and float(q["x"]) >= 0.0:
		if _was_at != "":
			_was_at = ""
			_said.erase("near")
			Audio.play("horn_truck", -5.0, 0.42)
			say(CAPT, "Отдать швартовы! Идём в %s, прибытие %s." % [Lang.t(Sea.port_name(g["to"])), Sea.when(g["t1"])], 7.0)
			# a guest whose passage is over, or who never had one, pays for the next leg
			if not own() and (t.is_empty() or String(t["state"]) == "used"):
				var c := Sea.fare(g) if kind() == "ferry" else Sea.cruise_price(g, 1, "in")
				Game.charge(c, "Доплата на борту: «%s»" % s["nm"])
				t = t.duplicate()
				t.merge({"state": "aboard", "to": g["to"], "t1": g["t1"], "t0": g["t0"]}, true)
				note("Вы остались на борту: доплата $%s до следующего порта." % Life.fmt(c), 6.0)
		if (float(g["t1"]) - Sea.now() - sea.extra) * Sea.HOUR < 100.0 and once("near"):
			say(CAPT, "Подходим к порту %s." % Lang.t(Sea.port_name(g["to"])))
	var to := String(g.get("to", ""))
	if to in Sea.PORTS and not world.isle.ready(to) and Sea.frame(to).origin.distance_to(node.global_position) < 3200.0:
		world.isle.ensure(Sea.frame(to).origin)

func _step(delta: float) -> void:
	if _slide >= 0.0:
		_slide += delta
		var f := clampf(_slide / 3.2, 0.0, 1.0)
		var a := f * 9.0
		var c := Vector3(5.6, 0, 11.6)
		var y4: float = (decks.levels.back()[1] as Vector3).y
		local = c + Vector3(cos(a) * 1.7, y4 + 6.0 - f * 4.6, sin(a) * 1.7) if f < 0.85 else Vector3(lerpf(3.4, 1.0, (f - 0.85) / 0.15), y4 + lerpf(1.4, 0.0, (f - 0.85) / 0.15), lerpf(9.4, 5.0, (f - 0.85) / 0.15))
		face = -a
		pl.body.play("sit", 0.1)
		if f >= 1.0:
			_slide = -1.0
			Audio.play("splash", -4.0)
			_swim()
		return
	if not seat.is_empty():
		pl.yaw = wrapf(pl.yaw, -PI, PI)
		return
	var d := pl._input_dir() if cam != 2 and not world.hud.menu_open() and not _busy and not _glass else Vector2.ZERO
	var mv := Basis(Vector3.UP, pl.yaw) * Vector3(d.x, 0, d.y)
	var top := (4.6 if Input.is_action_pressed("sprint") else 2.4) if not swim else 1.5
	_walk_v = lerpf(_walk_v, minf(mv.length(), 1.0) * top, clampf(delta * 8.0, 0.0, 1.0))
	if mv.length() > 0.05:
		mv = mv.normalized()
		face = lerp_angle(face, atan2(-mv.x, -mv.z), clampf(delta * 10.0, 0.0, 1.0))
		if swim:
			var r := decks.pool.grow(-0.6)
			local = Vector3(clampf(local.x + mv.x * _walk_v * delta, r.position.x, r.end.x), decks.pool_y - 1.25, clampf(local.z + mv.z * _walk_v * delta, r.position.y, r.end.y))
		else:
			local = decks.walk.go(local, mv * _walk_v * delta)
	if swim:
		pl.body.play("swim", 0.2, 0.8)
	else:
		pl.body.play(("run" if _walk_v > 3.3 else "walk") if _walk_v > 0.3 else "idle", 0.15, clampf(_walk_v / (4.2 if _walk_v > 3.3 else 1.5), 0.6, 1.7) if _walk_v > 0.3 else 1.0)

func _place() -> void:
	if _over:
		return
	pl.global_transform = node.global_transform * Transform3D(Basis(Vector3.UP, face), local)
	pl.train_local = local
	if car != null:
		if is_instance_valid(car):
			car.global_transform = node.global_transform * car_at
		else:
			car = null

func next_camera() -> void:
	cam = (cam + 1) % 3
	if cam == 2:
		pl.yaw = 2.3
		pl.pitch = -0.16
	_glass = false
	world.hud.notify(["Вид: своими глазами", "Вид: со спины", "Вид: корабль снаружи"][cam], 1.8, COL)

func camera(_delta: float) -> void:
	if _over:
		return
	var h := 1.62
	if not seat.is_empty():
		h = 0.75 if String(seat["anim"]) in ["sunbathe", "lie"] else 1.18
	elif swim:
		h = 1.55
	var piv := local + Vector3(0, h, 0)
	var rot := Basis(Vector3.UP, pl.yaw)
	var len := 0.0
	if cam == 1 and not _glass:
		var dir := rot * Basis(Vector3.RIGHT, clampf(pl.pitch, -1.2, 0.5)) * Vector3(0, 0, 1)
		var most := 3.2 if not decks.open_air(local) else 4.6
		while len < most:
			var p := piv + dir * (len + 0.3)
			if decks.walk.hits(p.x, p.y - 0.12, p.y + 0.12, p.z, 0.14):
				break
			len += 0.1
	elif cam == 2:
		piv = Vector3(0, float(Sea.TYPES[type]["h"]), 0)
		len = float(Sea.TYPES[type]["l"]) * 0.95
	pl.spring.collision_mask = 0
	pl.spring.position = Vector3.ZERO
	pl.spring.spring_length = len
	var g := node.global_transform
	pl.cam_pivot.global_transform = Transform3D((g.basis if cam != 2 else Basis(Vector3.UP, g.basis.get_euler().y)) * rot, g * piv)
	pl.cam_pitch.rotation = Vector3(clampf(pl.pitch, -1.2, 0.9 if cam != 2 else -0.03), 0, 0)
	pl.camera.fov = float(Settings.g("fov")) if not _glass else 16.0
	if cam == 2:
		pl.camera.remove_meta("close")
	else:
		pl.camera.set_meta("close", true)
	pl.body.visible = cam != 0 and not _glass

func _sound() -> void:
	var out := cam == 2 or decks.open_air(local)
	var v: float = q["v"]
	_snd.position = Vector3(0, 2, float(Sea.TYPES[type]["l"]) * 0.3)
	_sea_snd.position = local if cam != 2 else Vector3.ZERO
	if v > 0.5 and not _snd.playing:
		_snd.playing = true
	elif v <= 0.5 and _snd.playing:
		_snd.playing = false
	if not _sea_snd.playing:
		_sea_snd.playing = true
	_snd.pitch_scale = 0.32
	_snd.volume_db = lerpf(_snd.volume_db, -14.0 if out else -22.0, 0.05)
	_sea_snd.volume_db = lerpf(_sea_snd.volume_db, -12.0 if out else -34.0, 0.05)

# ------------------------------------------------------------------ people
func _cars() -> void:
	if decks.cars.is_empty():
		return
	# the other cars of the car deck: one mesh each, no physics
	var r := RandomNumberGenerator.new()
	r.seed = hash(String((q["leg"] as Dictionary).get("key", id)))
	var n := 0
	for i in decks.cars.size():
		var c: Dictionary = decks.cars[i]
		if car != null and i == decks.cars.size() / 2 or r.randf() < 0.35 or n >= (8 if Settings.is_lowend() else 16):
			continue
		n += 1
		var m: String = VehicleCatalog.TRAFFIC_COMMON[r.randi() % VehicleCatalog.TRAFFIC_COMMON.size()]
		LifeInteriors.show_car(inside, {"model": m, "color": Color.from_hsv(r.randf(), r.randf() * 0.7, 0.3 + r.randf() * 0.6).to_html(false)}, c["p"], 0.0)
		decks._inv((c["p"] as Vector3) - Vector3(0.95, 0, 2.3), (c["p"] as Vector3) + Vector3(0.95, 1.4, 2.3))

func _people() -> void:
	var most := 7 if Settings.is_lowend() else 15
	# lamps of this deck: they light the people (the rooms shine by themselves)
	var ls: Array = decks.kit.lamps.duplicate()
	ls.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool: return a.position.distance_squared_to(local) < b.position.distance_squared_to(local))
	for i0 in ls.size():
		(ls[i0] as OmniLight3D).visible = i0 < 3 and absf((ls[i0] as OmniLight3D).position.y - local.y - 2.0) < 3.6 and cam != 2
	var want := {}
	var l := []
	for i in decks.spots.size():
		l.append(["c%d" % i, decks.spots[i]])
	var full := 0.5 if kind() != "yacht" else 0.0
	for j in decks.seats.size():
		var e: Dictionary = decks.seats[j]
		if e == seat or absi(hash("%s%d%d" % [id, j, int(Sea.now() / 6.0)])) % 100 > full * 100.0:
			continue
		if String(e["what"]) == "lounger" and (Game.time_hours < 8.0 or Game.time_hours > 19.5):
			continue
		l.append(["s%d" % j, e])
	for k in decks.strolls.size() * (2 if kind() != "yacht" else 0):
		l.append(["w%d" % k, {"a": decks.strolls[k / 2][0], "b": decks.strolls[k / 2][1], "p": _folk["w%d" % k]["h"].position if _folk.has("w%d" % k) else (decks.strolls[k / 2][0] as Vector3).lerp(decks.strolls[k / 2][1], 0.2 + 0.5 * (k % 2)), "yaw": 0.0, "anim": "walk", "role": "guest"}])
	l = l.filter(func(e2: Array) -> bool: return absf((e2[1]["p"] as Vector3).y - local.y) < 3.4)
	l.sort_custom(func(a: Array, b: Array) -> bool: return (a[1]["p"] as Vector3).distance_squared_to(local) < (b[1]["p"] as Vector3).distance_squared_to(local))
	for e3: Array in l.slice(0, most):
		if (e3[1]["p"] as Vector3).distance_to(local) < 34.0:
			want[e3[0]] = e3[1]
	for k2: String in _folk.keys():
		if not want.has(k2):
			(_folk[k2]["h"] as Node).queue_free()
			_folk.erase(k2)
	var made := 0
	for k3: String in want:
		if _folk.has(k3) or made >= 2:
			continue
		made += 1
		var w: Dictionary = want[k3]
		_folk[k3] = _person(k3, w)

func _person(k: String, w: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id + k)
	var look := Humanoid.random_look(r, 0.5)
	var role := String(w.get("role", "guest"))
	if k.begins_with("c") and role != "show":
		look.merge({"shirt": {"lab": Color.WHITE, "barista": Color(0.15, 0.15, 0.18), "guard": Color(0.95, 0.75, 0.1), "seller": Color(0.12, 0.1, 0.1)}.get(role, Color(String(Sea.look(s)["line"]))), "pants": Color("1c1d24"), "sleeves": 2, "legs": 1, "hat": role == "lab", "hat_color": Color.WHITE}, true)
	elif role == "show":
		look.merge({"shirt": Color.from_hsv(r.randf(), 0.8, 0.95), "pants": Color.from_hsv(r.randf(), 0.6, 0.5)}, true)
	elif String(w.get("what", "")) == "lounger":
		look.merge({"sleeves": 0, "legs": 0}, true)
	var h := Humanoid.new()
	h.set_look(look)
	inside.add_child(h)
	h.position = w["p"]
	h.rotation.y = w["yaw"]
	h.play(w["anim"], 0.0)
	return {"h": h, "a": w.get("a", Vector3.INF), "b": w.get("b", Vector3.INF), "fwd": r.randf() < 0.5, "talk": 0}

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
		var stop := h.position.distance_to(local) < 1.1
		h.play("idle" if stop else "walk", 0.2)
		if not stop:
			h.position += d.normalized() * 1.15 * delta
			h.rotation.y = lerp_angle(h.rotation.y, atan2(-d.x, -d.z), clampf(delta * 5.0, 0.0, 1.0))

func _near_person() -> String:
	var best := ""
	var bd := 1.5
	for k: String in _folk:
		var d := (_folk[k]["h"] as Node3D).position.distance_to(local)
		if d < bd:
			bd = d
			best = k
	return best

func talk(k: String) -> void:
	if not _folk.has(k):
		return
	var crew := k.begins_with("c")
	var g: Dictionary = q["leg"]
	var l := []
	if crew:
		l = ["Чем могу помочь? Бар и ресторан ждут вас.", "На борту сегодня %d гостей и %d человек экипажа." % [int(float(Sea.TYPES[type]["pax"]) * 0.7), int(Sea.TYPES[type]["crew"])], "Лучший вид — с верхней палубы на закате."]
		if not g.is_empty() and not docked():
			l.append("В %s будем %s." % [Lang.t(Sea.port_name(g["to"])), Sea.when(g["t1"])])
	else:
		l = ["Первый раз в круизе! Море — это нечто.", "Говорят, у берегов Пальмейры видели дельфинов.", "Я каждый год плаваю на «%s»." % Lang.t(String(s["nm"])), "Вы уже пробовали десерты в ресторане?", "Качки почти не чувствуется, правда?",
			"В Порто-Негро обязательно поднимитесь к вулкану.", "Мой муж проиграл в рулетку уже триста долларов.", "Хорошо, когда телефон ловит только волны."]
	var e: Dictionary = _folk[k]
	var i := (absi(hash(k)) + int(e["talk"])) % l.size()
	e["talk"] = int(e["talk"]) + 1
	var h: Humanoid = e["h"]
	if e["a"] == Vector3.INF and _folk_stands(k):
		h.rotation.y = atan2(-(local.x - h.position.x), -(local.z - h.position.z))
	say(CREW if crew else "Пассажир", l[i], 5.0)

func _folk_stands(k: String) -> bool:
	return k.begins_with("c") and String(decks.spots[int(k.substr(1))].get("anim", "")) == "idle"

# ------------------------------------------------------------------ what one can do
func prompt() -> Dictionary:
	if _over or _busy or _slide >= 0.0:
		return {}
	var go := func(text: String, cb: Callable) -> Dictionary: return {"text": text, "action": "life", "cb": cb}
	if _glass:
		return go.call("Опустить бинокль", binoculars)
	if show_t >= 0.0:
		return go.call("Уйти с представления", stand)
	if not seat.is_empty():
		return go.call("Встать", stand)
	if swim:
		return go.call("Выйти из воды", out_of_pool)
	if car != null and docked() and _was_at != "" and local.distance_to(car_at.origin) < 3.2:
		return go.call("Съехать на берег", leave)
	if docked() and local.distance_to(decks.start) < 2.6:
		return go.call("Сойти на берег" if not Sea.anchored(q["at"], q["b"]) else "Катер на берег", leave)
	var best := {}
	var bd := 1e9
	for a: Dictionary in decks.acts:
		var p: Vector3 = a["p"]
		var d := Vector2(p.x - local.x, p.z - local.z).length()
		if absf(p.y - local.y) < 1.0 and d < float(a["r"]) and d < bd:
			bd = d
			best = a
	if not best.is_empty() and (_near_person() == "" or bd < 1.6):
		return go.call(best["text"], act.bind(String(best["id"])))
	var w := _near_person()
	if w != "":
		return go.call("Поговорить", talk.bind(w))
	var i := _seat_near()
	if not i.is_empty():
		return go.call("Лечь на лежак" if String(i["what"]) == "lounger" else "Сесть", sit.bind(i))
	return go.call("Меню пассажира" if not own() else "Меню владельца", menu)

func _seat_near() -> Dictionary:
	var best := {}
	var bd := 1.0
	for e: Dictionary in decks.seats:
		var d := (e["p"] as Vector3).distance_to(local)
		if d < bd and not _folk.has("s%d" % decks.seats.find(e)):
			bd = d
			best = e
	return best

func act(what: String) -> void:
	match what:
		"lift": lift()
		"eat": eat()
		"bar", "lidobar": drinks()
		"shop": shop()
		"desk": menu()
		"show": watch()
		"roulette": roulette()
		"pool": _swim()
		"slide":
			_slide = 0.0
			Progress.count("slides")
		"sea": binoculars()
		"bridge": captain()
		"captain": captain()
		"wheel": course()
		"shower":
			Audio.play("splash", -8.0)
			note("Горячий душ: +%d здоровья" % Game.heal(30.0))
		"tv":
			var l: Array = world.life.city.news()
			if not l.is_empty():
				var n: Array = l[absi(int(Sea.now() * 7.0)) % l.size()]
				say(String(n[0]), String(n[1]))
		_:
			if what.begins_with("bed"):
				bed(what.trim_prefix("bed_"))

func sit(e: Dictionary) -> void:
	seat = e
	local = e["p"]
	face = e["yaw"]
	pl.yaw = face
	pl.body.play(e["anim"], 0.25)

func stand() -> void:
	show_t = -1.0
	var p: Vector3 = seat["p"] if seat.has("p") else local
	seat = {}
	for i in 16:
		var d := Vector3(sin(i * 0.785 + face + PI), 0, cos(i * 0.785 + face + PI)) * (0.7 + 0.35 * (i / 8))
		var f := decks.walk.floor_at(p.x + d.x, p.y + 0.1, p.z + d.z)
		if absf(f - p.y) < 0.5 and not decks.walk.hits(p.x + d.x, f + 0.45, f + 1.65, p.z + d.z, 0.27):
			local = Vector3(p.x + d.x, f, p.z + d.z)
			return
	local = decks.start

func binoculars() -> void:
	_glass = not _glass
	if _glass:
		pl.yaw = PI * 0.5 if local.x < -1.0 else (-PI * 0.5 if local.x > 1.0 else PI)
		pl.pitch = 0.0
		note("Осмотритесь: острова, корабли, чайки.")

func lift() -> void:
	var items := []
	for e: Array in decks.levels:
		var p: Vector3 = e[1]
		items.append({"text": String(e[0]), "disabled": absf(p.y - local.y) < 1.0, "act": sea.shut(to_level.bind(p))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Лифт", items)

func to_level(p: Vector3) -> void:
	if _busy:
		return
	_busy = true
	await world.hud.fade(1.0, 0.25)
	if not _over:
		local = p + Vector3(-0.4, 0, 0)
		face = PI * 0.5
		pl.yaw = face
		_pt = 0.0
	Audio.play("beep_high", -12.0)
	await world.hud.fade(0.0, 0.25)
	_busy = false

func _free_food() -> bool:
	return own() or String(t.get("cab", "")) != ""

func eat() -> void:
	var items := []
	var list := [["Салат и морепродукты", 14, 35], ["Стейк с овощами", 24, 60], ["Паста", 12, 40], ["Фрукты и десерт", 9, 25], ["Кофе", 5, 10]] if kind() != "ferry" else [["Сэндвич и сок", 9, 30], ["Горячий обед", 16, 55], ["Кофе и пирожное", 7, 15]]
	for f: Array in list:
		var c := 0 if _free_food() else int(f[1])
		items.append({"text": f[0], "price": c, "act": sea.shut(func() -> void:
			if c > 0 and not Game.spend(c, "Кафе на борту"):
				note("Не хватает денег")
				return
			note("%s: +%d здоровья" % [Lang.t(f[0]), Game.heal(float(f[2]))])
			pl.body.play("eat", 0.2))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Ресторан" if kind() == "liner" else ("Кафе" if kind() == "ferry" else "Обед от шеф-повара"), items)

func drinks() -> void:
	var items := []
	for f: Array in [["Лимонад со льдом", 6, 8], ["Апельсиновый фреш", 9, 12], ["Коктейль без алкоголя «Закат»", 14, 15], ["Горячий шоколад", 8, 12]]:
		var c := 0 if own() or String(t.get("cab", "")) == "suite" else int(f[1])
		items.append({"text": f[0], "price": c, "act": sea.shut(func() -> void:
			if c > 0 and not Game.spend(c, "Бар на борту"):
				note("Не хватает денег")
				return
			note("%s: +%d здоровья" % [Lang.t(f[0]), Game.heal(float(f[2]))]))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Бар", items)

func shop() -> void:
	world.air.port("").shop("duty", "Магазин на борту")

func watch() -> void:
	var best := {}
	for e: Dictionary in decks.seats:
		var p: Vector3 = e["p"]
		if absf(p.y - local.y) < 1.0 and p.z < -20.0 and absf(p.x) < 5.0 and not _folk.has("s%d" % decks.seats.find(e)) and (best.is_empty() or p.z < (best["p"] as Vector3).z):
			best = e
	if best.is_empty():
		return
	sit(best)
	show_t = 0.0
	_said.erase("s1")
	_said.erase("s2")
	_said.erase("s3")
	say("Ведущий", "Дамы и господа! Театр «%s» начинает представление!" % Lang.t(String(s["nm"])))

func _show(delta: float) -> void:
	show_t += delta
	var c := Color.from_hsv(fposmod(show_t * 0.13, 1.0), 0.55, 1.0)
	for l: OmniLight3D in decks.kit.lamps:
		if l.position.z < -20.0 and absf(l.position.y - local.y) < 5.0:
			l.light_color = c
	if show_t > 7.0 and once("s1"):
		say("Певица", "Эта песня — для всех, кто сегодня в море…")
		Audio.play("notify", -8.0)
	if show_t > 16.0 and once("s2"):
		say("Фокусник", "Смотрите внимательно: монета у капитана в кармане!")
	if show_t > 25.0 and once("s3"):
		say("Ведущий", "Спасибо! Завтра — новая программа.")
		Audio.play("mission_pass", -10.0)
		if once("showxp"):
			Progress.add_xp(60, "life")
	if show_t > 31.0:
		stand()

const RED := [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
func roulette() -> void:
	if docked():
		say("Крупье", "Казино открыто только в открытом море. Ждём вас после отхода.")
		return
	var items := []
	for b: Array in [["Красное", "r"], ["Чёрное", "b"], ["Число 7", "7"]]:
		for c: int in ([100, 1000, 10000] if b[1] != "7" else [100, 1000]):
			items.append({"text": "%s • ставка $%s" % [Lang.t(b[0]), Life.fmt(c)], "disabled": Game.funds() < c, "act": sea.shut(spin.bind(b[1], c))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Рулетка", items)

func spin(on: String, c: int, fixed := -1) -> int:
	if not Game.spend(c, "Казино"):
		return 0
	var n := fixed if fixed >= 0 else randi() % 37
	var red := n in RED
	var win := 0
	if on == "7" and n == 7:
		win = c * 36
	elif on == "r" and red or on == "b" and n > 0 and not red:
		win = c * 2
	Audio.play("beep_high", -8.0)
	if win > 0:
		Game.add_money(win, "Казино: выигрыш")
	say("Крупье", "%d, %s. %s" % [n, Lang.t("красное" if red else ("зеро" if n == 0 else "чёрное")), (Lang.t("Ваш выигрыш $%s!") % Life.fmt(win)) if win > 0 else Lang.t("Повезёт в другой раз.")])
	return win

func _swim() -> void:
	swim = true
	var r := decks.pool.grow(-0.7)
	local = Vector3(clampf(local.x, r.position.x, r.end.x), decks.pool_y - 1.25, clampf(local.z, r.position.y, r.end.y))
	if r.size.x < 1.0:
		local.x = decks.pool.get_center().x
		local.z = decks.pool.get_center().y
	Audio.play("splash", -8.0)
	if once("swam"):
		note("Вода бодрит: +%d здоровья" % Game.heal(20.0))

func out_of_pool() -> void:
	swim = false
	var c := decks.pool.get_center()
	var y := decks.pool_y - 0.47
	for p: Vector3 in [Vector3(decks.pool.position.x - 1.0, y, local.z), Vector3(decks.pool.end.x + 1.0, y, local.z), Vector3(c.x, y, decks.pool.end.y + 1.0), Vector3(c.x, y, decks.pool.position.y - 1.0)]:
		var f := decks.walk.floor_at(p.x, y + 0.2, p.z)
		if f > y - 0.5 and not decks.walk.hits(p.x, f + 0.45, f + 1.6, p.z, 0.27):
			local = Vector3(p.x, f, p.z)
			return
	local = decks.start

func bed(cab: String) -> void:
	if not own() and cab != String(t.get("cab", "")):
		say(CREW, "Простите, это каюта другого гостя.")
		return
	var items := []
	items.append({"text": "Прилечь", "act": sea.shut(func() -> void:
		var c: Dictionary = decks.cabs[cab]
		sit({"p": (c["bed"] as Vector3) + Vector3(0, 0.1, 0.3), "yaw": 0.0 if cab != "own" else PI, "anim": "lie", "what": "bed"}))})
	if not docked():
		items.append({"text": "Спать до прибытия (%s)" % Sea.when(float((q["leg"] as Dictionary)["t1"])), "act": sea.shut(sleep_to.bind(float((q["leg"] as Dictionary)["t1"]) + 0.05))})
	elif float(q["until"]) < 1e17:
		items.append({"text": "Спать до отхода (%s)" % Sea.when(q["until"]), "act": sea.shut(sleep_to.bind(float(q["until"]) + 0.02))})
	var m := floorf(Sea.now() / 24.0) * 24.0 + 8.0
	if m <= Sea.now():
		m += 24.0
	items.append({"text": "Спать до утра (08:00)", "act": sea.shut(sleep_to.bind(m))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Каюта", items)

func sleep_to(when_: float) -> void:
	if _busy or _over:
		return
	_busy = true
	await world.hud.fade(1.0, 0.6)
	if not _over:
		var h := maxf(when_ - Sea.now() - sea.extra, 0.0)
		if Game.paused_time:
			sea.extra += h
		else:
			Game.skip_hours(h)
		Game.heal(minf(h * 12.0, 100.0))
		q = sea.state(id)
		sea.refresh()
		if not q.is_empty():
			_news()
		await get_tree().create_timer(0.4).timeout
	await world.hud.fade(0.0, 0.6)
	_busy = false

func captain() -> void:
	var g: Dictionary = q["leg"]
	var l := ["«%s» — %d метров, %s." % [Lang.t(String(s["nm"])), int(Sea.TYPES[type]["l"]), Lang.t(String(Sea.TYPES[type]["text"])).to_lower()]]
	if docked():
		l.append("Стоим в порту %s." % Lang.t(Sea.port_name(q["at"])))
		if float(q["until"]) < 1e17:
			l.append("Отходим %s." % Sea.when(q["until"]))
	elif not g.is_empty():
		var w := Sea.way(g["from"], g["ba"], g["to"], g["bb"], type)
		l.append("Скорость %d узлов, до порта %s — %.1f км." % [int(float(q["v"]) * 1.944), Lang.t(Sea.port_name(g["to"])), (float(w["ln"]) - float(q["s"])) / 1000.0])
	if own():
		l.append("Состояние корабля — %d %%." % int(Fleet.unit(Fleet.num(id)).get("cond", 100.0)))
	var i := int(_said.get("cap", 0))
	_said["cap"] = i + 1
	say(CAPT, l[i % l.size()])

## the yacht's owner says where to
func course() -> void:
	var y := Fleet.unit(Fleet.num(id))
	if y.is_empty() or Sea.kind(type) != "yacht":
		return
	var items := []
	for p: String in Sea.PORTS:
		if p != String(y["at"]) and docked():
			items.append({"text": "%s • %s в пути" % [Lang.t(Sea.port_name(p)), PhoneData.time_text(Sea.secs(Sea.way(y["at"], y["b"], p, "Y0", type), Sea.TYPES[type]["v"]) / Sea.HOUR)], "price": Fleet.fuel(type, y["at"], p), "act": sea.shut(func() -> void:
				var e := Fleet.sail_to(int(y["id"]), p)
				if e != "":
					note(e)
				else:
					say(CAPT, "Есть! Курс на %s." % Lang.t(Sea.port_name(p))))})
	if not docked():
		items.append({"text": "Мы в пути: прибытие %s" % Sea.when((q["leg"] as Dictionary)["t1"]), "disabled": true, "act": func() -> void: pass})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Куда идём?", items)

func menu() -> void:
	if _busy:
		return
	var items := []
	var g: Dictionary = q["leg"]
	if kind() == "yacht" and docked():
		items.append({"text": "Куда идём?", "act": sea.shut(course)})
	if not t.is_empty() and String(t["cab"]) != "":
		items.append({"text": "Каюта %d (%s), круиз до %s, %s" % [int(t["no"]), Lang.t(Sea.CABINS[t["cab"]][0]), Lang.t(Sea.port_name(t["to"])), Sea.when(t["t1"])], "disabled": true, "act": func() -> void: pass})
	if not docked():
		items.append({"text": "Пропустить плавание: сразу в порт (%s)" % Lang.t(Sea.port_name(g["to"])), "act": sea.shut(sleep_to.bind(float(g["t1"]) + 0.05))})
	elif float(q["until"]) < 1e17:
		items.append({"text": "Подождать отхода (%s)" % Sea.when(q["until"]), "act": sea.shut(sleep_to.bind(float(q["until"]) + 0.02))})
	items.append({"text": "Вид: %s" % ["со спины", "корабль снаружи", "своими глазами"][cam], "act": sea.shut(next_camera)})
	if not decks.levels.is_empty():
		items.append({"text": "Лифт", "act": sea.shut(lift)})
	if car != null and local.distance_to(car_at.origin) > 5.0:
		items.append({"text": "К своей машине", "act": sea.shut(to_level.bind(decks.walk.go(car_at.origin + Vector3(2.0, 0, 0), Vector3(0.01, 0, 0))))})
	if docked():
		items.append({"text": "Сойти на берег", "act": sea.shut(leave)})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("«%s»" % Lang.t(String(s["nm"])), items)

# ------------------------------------------------------------------ ashore
func leave() -> void:
	if _over or not docked():
		return
	var p := String(q["at"])
	world.isle.ensure(Sea.frame(p).origin)
	sea.ensure(p)
	var x := sea.shore(p, id)
	var v := car
	_end()
	pl.leave_train(x.origin, x.basis.get_euler().y)
	if v != null and is_instance_valid(v):
		_give_car(v, Transform3D(x.basis, x.origin + Vector3(0, 0.7, 0) - x.basis.z * 2.0))
		pl.enter_vehicle(v)
	note("%s. Корабль стоит %s" % [Lang.t(Sea.port_name(p)), Lang.t("здесь и ждёт вас.") if float(q["until"]) > 1e17 else Lang.t("до %s.") % PhoneData.time_text(fposmod(float(q["until"]), 24.0))], 5.0)
	sea.voyage_over(self)
	queue_free()

func _give_car(v: Vehicle, x: Transform3D) -> void:
	v.freeze = false
	v.collision_layer = _layers.x
	v.collision_mask = _layers.y
	v.remove_meta("mission")
	v.global_transform = x
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO

## he is no longer aboard (teleport, death, a car from the cheat window)
func _gone() -> void:
	var v := car
	_end()
	if v != null and is_instance_valid(v):
		_give_car(v, sea.shore(_last_port))
	sea.voyage_over(self)
	queue_free()

func _end() -> void:
	_over = true
	pl.weapon_node.visible = true
	pl._update_weapon_mesh()
	if not t.is_empty() and String(t["state"]) == "aboard" and Sea.now() < float(t["t0"]):
		t["state"] = "paid"
	_folk.clear()
	if is_instance_valid(inside):
		inside.queue_free()
	for a: Variant in [_snd, _sea_snd]:
		if is_instance_valid(a):
			(a as Node).queue_free()
