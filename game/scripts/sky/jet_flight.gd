class_name JetFlight
extends AirFlight
## A flight in a private jet, the player's own or a hired one. The crew asks where to go; one may sit wherever one likes,
## lie down, eat, take a shower. After the landing the aeroplane stays with its owner and can go on at once.

var jet: Dictionary
var jet_id := -1
var al := "MR"
var hired := false
var flown := false               # has been in the air with him
const NONE := "-"
var goal := NONE                 # the airport chosen (the main one is "")
var _wait := 0.0
var _pilot := true

func board(a: AirWorld, j: Dictionary, plane: Airliner, airline: String, stand_: int) -> void:
	aw = a
	world = a.world
	pl = world.player
	jet = j
	jet_id = int(j["id"])
	hired = bool(j.get("hire", false))
	al = airline
	node = plane
	type = j["t"]
	process_priority = -5
	var at := String(j["at"])
	t = {"key": "jet", "no": "", "al": al, "type": type, "from": at, "to": at, "t0": Air.now(), "t1": Air.now(), "g0": stand_, "g1": stand_, "cls": "first", "seat": "", "bags": 0, "state": "checked", "price": 0}
	node.global_transform = AirPath.parked(aw.port(at).a, stand_, type)
	node.set_door(1.0)
	node.set_gear(1.0)
	node.spin = 0.0
	dep = Air.now()
	cabin = node.cabin_on({})
	t["seat"] = (cabin.plan["seats"] as Dictionary).keys()[0]
	_snd = Audio.make_emitter(node, "engine_plane", -16.0, 160.0)
	_wind = Audio.make_emitter(node, "amb_wind", -40.0, 160.0)
	served = true                    # (no trolley: the kitchen is open)
	local = cabin.door_pos()
	face = -PI * 0.5
	pl.board_train(node, local)
	pl.ride = self
	pl.yaw = wrapf(pl.yaw - node.global_rotation.y, -PI, PI)
	pl.body.visible = true
	pl.weapon_node.visible = false
	cam = 0
	_people()
	_place()
	say(CAPT, "Добро пожаловать на борт! Всё готово. Куда летим?", 5.0)
	world.hud.notify("Выберите, куда лететь: [%s]. Вид — [%s]" % [Settings.binding_text("interact"), Settings.binding_text("camera_toggle")], 6.0, COL)

func _cab() -> Cabin:
	return cabin as Cabin

func at_gate() -> String:
	return ""

func save_place() -> Vector3:
	var id := String(t["from"] if x < 0.0 else t["to"])
	var g := int(t["g0"] if x < 0.0 else t["g1"])
	return AirPath.parked(aw.port(id).a, g, type) * (Airliner.foot(type) + Vector3(-0.6, 0.15, 0))

# ------------------------------------------------------------------ before the flight
## [[airport, dollars, minutes on the way], …]
func goals() -> Array:
	var from := String(t["to"] if arrived else t["from"])
	var out := []
	for p: String in Air.PORTS:
		if p != from:
			out.append([p, cost(from, p), int(Air.block(from, p) * 60.0)])
	return out

func cost(from: String, to: String) -> int:
	return Wings.hire_price(type, from, to) if hired else Wings.fuel(type, from, to)

func choose(to: String) -> bool:
	var from := String(t["to"] if arrived else t["from"])
	if x >= 0.0 and not arrived or to == from or goal != NONE:
		return false
	if not Wings.may_fly(world):
		say(CAPT, "Диспетчер не даёт вылет: сначала закончите свои дела на земле.")
		return false
	if not hired and float(jet["cond"]) < 15.0:
		say(CAPT, "Самолёту нужно обслуживание, в таком виде лететь нельзя.")
		return false
	if not Game.spend(cost(from, to), ("Чартер: %s" if hired else "Топливо и сборы: %s") % Air.PORT_NAME[to]):
		say(CAPT, "Нужно $%s на топливо и сборы." % Life.fmt(cost(from, to)))
		return false
	if arrived:
		t["g0"] = t["g1"]
	arrived = false
	x = -1.0
	ph = AirPath.DOCKED
	_said.clear()
	goal = to
	t["from"] = from
	t["to"] = to
	t["g1"] = Wings.free_stand(to, jet_id)
	t["t0"] = Air.now()
	t["state"] = "checked"
	way = AirPath.whole(aw.port(from).a, t["g0"], aw.port(to).a, t["g1"], type, world.gen)
	_wait = 0.0
	say(CAPT, "Летим в %s, в пути %s. Садитесь, где вам нравится." % [Lang.t(Air.PORT_NAME[to]), _mins(way.total)], 5.0)
	return true

func _boarding(delta: float) -> void:
	node.set_door(node.door + delta * 0.5 if goal == NONE else node.door)
	if goal == NONE:
		return
	_wait += delta
	if seated and _wait > 2.5 or _wait > 14.0:
		if not seated:
			sit()
		t["t0"] = Air.now()
		dep = Air.now()
		depart()
		_pilot = false

func _land() -> void:
	arrived = true
	flown = true
	ph = AirPath.DOCKED
	x = way.total
	_v = 0.0
	node.global_transform = AirPath.parked(aw.port(t["to"]).a, t["g1"], type)
	node.set_gear(1.0)
	_arr_t = 0.0
	goal = NONE
	_said.erase("out")
	t["state"] = "done"
	var due := float(t["t0"]) + Air.block(t["from"], t["to"]) * 0.8
	if Air.now() < due and not Game.paused_time:
		Game.skip_hours(minf(due - Air.now(), 8.0))
	world.isle.ensure(node.global_position)
	aw.sky.ensure(String(t["to"]))
	_book()
	chime()
	say(CAPT, "Мы на месте: %s. Самолёт будет ждать вас здесь." % Lang.t(Air.PORT_NAME[t["to"]]) if not hired else "Мы на месте: %s. Спасибо, что летели с нами!" % Lang.t(Air.PORT_NAME[t["to"]]), 6.0)
	Progress.add_xp(90, "life")
	_pilot = true

## the steps come at once: nobody else has to be waited for
func _docked(delta: float) -> void:
	_arr_t += delta
	node.spin = move_toward(node.spin, 0.0, delta * 0.2)
	if _arr_t > 1.0 and goal == NONE:
		node.set_door(node.door + delta * 0.8)
	if _arr_t > 2.6 and once("out"):
		world.hud.notify("Можно выходить: дверь впереди слева", 5.0, COL)

## the aeroplane is there now, whatever became of its owner
func _book() -> void:
	jet["at"] = t["to"]
	jet["g"] = t["g1"]
	flown = true
	if not hired:
		jet["n"] = int(jet["n"]) + 1
		jet["seq"] = Wings.next_seq()
		jet["hrs"] = snappedf(float(jet["hrs"]) + Air.block(t["from"], t["to"]), 0.1)
		jet["cond"] = maxf(float(jet["cond"]) - 1.2, 0.0)
	Air.st()["n"] = int(Air.st()["n"]) + 1
	(Air.st()["ports"] as Dictionary)[String(t["to"]) if String(t["to"]) != "" else "main"] = true

func _lost() -> void:
	_book()

func _give_back(_whole: bool) -> void:
	aw.flight = null
	aw.sky.take_back(self)

func leave() -> void:
	if _over or node.door < 0.9:
		return
	pl.leave_train(node.global_transform * (Airliner.foot(type) + Vector3(-0.5, 0.12, 0)), node.global_rotation.y + PI * 0.5)
	if arrived:
		world.hud.notify("%s. Выход в город — через VIP-терминал." % Lang.t(Air.PORT_NAME[t["to"]]), 6.0, COL)
	_finish(true)

# ------------------------------------------------------------------ in the cabin
func sit() -> void:
	var id: Variant = _cab().seat_near(local)
	if id == "":
		var bd := 1e9
		for q: String in cabin.plan["seats"]:
			var d := cabin.seat_xf(q).origin.distance_to(local)
			if d < bd and String(cabin.plan["seats"][q]["what"]) != "bed":
				bd = d
				id = q
	take(id)

func take(id: String) -> void:
	t["seat"] = id
	seated = true
	var q: Dictionary = cabin.plan["seats"][id]
	lying = String(q["what"]) == "bed"
	var xf := cabin.seat_xf(id)
	face = float(q["yaw"])
	local = xf.origin + (Vector3(0, 0.5, 0.35) if lying else xf.basis * Vector3(0, 0.0, 0.02))
	pl.yaw = face if not lying else 0.0
	pl.pitch = -0.05
	pl.body.play("lie" if lying else "sit", 0.2)

func stand() -> void:
	super.stand()

func _step(delta: float) -> void:
	if seated:
		pl.yaw = wrapf(pl.yaw, -PI, PI)
		return
	super._step(delta)
	if _over or node.door < 0.9:
		return
	var d := pl._input_dir() if cam != 2 and not world.hud.menu_open() else Vector2.ZERO
	var mv := Basis(Vector3.UP, pl.yaw) * Vector3(d.x, 0, d.y)
	if mv.x < -0.4 and at_door() and local.x < cabin.door_pos().x - 0.04:
		leave()

func at_door() -> bool:
	var d := cabin.door_pos()
	return absf(local.z - d.z) < 0.5 and local.x < d.x + 0.45

func own_near() -> bool:
	return _cab().seat_near(local) != ""

func camera(delta: float) -> void:
	super.camera(delta)

func recline() -> void:
	take((cabin.plan["seats"] as Dictionary).keys()[0]) if lying else _to_bed()

func _bed() -> String:
	for q: String in cabin.plan["seats"]:
		if String(cabin.plan["seats"][q]["what"]) == "bed":
			return q
	return ""

func _to_bed() -> void:
	if _bed() != "":
		take(_bed())

# ------------------------------------------------------------------ the crew
func _people() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash("jet%d" % jet_id)
	var li: Dictionary = Air.LINES[al]
	var d := cabin.door_pos()
	for i in 2:
		var h := Humanoid.new()
		var look := Humanoid.random_look(r, 1.0 if i == 0 else 0.0)
		look.merge({"shirt": li["tail"] if i == 0 else Color(0.95, 0.95, 0.96), "pants": Color("1c1d24"), "sleeves": 2, "legs": 1, "hat": false}, true)
		h.set_look(look)
		cabin.root.add_child(h)
		var p := Vector3(float(cabin.plan["hw"]) - 0.42, d.y, d.z + 0.08) if i == 0 else Vector3(0.0, d.y, d.z - 0.36)
		h.position = p
		h.rotation.y = PI * 0.5 if i == 0 else PI
		h.play("idle", 0.0)
		_crew.append({"h": h, "p": p, "face": h.rotation.y, "goal": Vector3.INF, "act": "idle", "home": p})

func _crew_step(_delta: float) -> void:
	for i in _crew.size():
		var h: Humanoid = _crew[i]["h"]
		# the captain greets and says goodbye; in between he is where he belongs
		h.visible = (_pilot or i == 0) and (_crew[i]["p"] as Vector3).distance_to(local) > 0.42 and not (i == 0 and belts() and ph != AirPath.PUSH and ph != AirPath.TAXI and ph != AirPath.TAXI_IN)

func talk() -> void:
	var sp := type_()
	var lines := ["Это %s. %s." % [sp["name"], Lang.t(String(sp["text"]))], "Салон: %s." % Lang.t(String(Wings.TRIMS[Late.of("JetCabin").trim_of(al)])).to_lower(),
		"Налёт %.0f ч, состояние %d %%." % [float(jet.get("hrs", 0.0)), int(jet.get("cond", 100.0))] if not hired else "Если понравится, такой самолёт можно купить: приложение «Империя», «Авиация»."]
	if x >= 0.0 and not arrived:
		lines.append("До прилёта в %s — %s." % [Lang.t(Air.PORT_NAME[t["to"]]), _mins(way.total - x)])
	say(CREW, lines[int(_said.get("talk", 0)) % lines.size()])
	_said["talk"] = int(_said.get("talk", 0)) + 1

# ------------------------------------------------------------------ what one can do
func prompt() -> Dictionary:
	if _over or _busy:
		return {}
	if seated:
		return {"text": "Меню пассажира" if goal != NONE or x >= 0.0 and not arrived else "Куда летим?", "action": "life", "cb": menu}
	if node.door > 0.9 and at_door():
		return {"text": "Выйти из самолёта", "action": "life", "cb": leave}
	var b: Variant = _cab().block_near(local)
	match b:
		"galley": return {"text": "Кухня: поесть", "action": "life", "cb": food}
		"wc": return {"text": "Умыться", "action": "life", "cb": wash}
		"shower": return {"text": "Принять душ", "action": "life", "cb": shower}
		"tv", "bar": return {"text": "Включить экран: карта полёта" if x >= 0.0 and not arrived else "Включить новости", "action": "life", "cb": screen}
		"desk": return {"text": "Поработать: дела империи", "action": "life", "cb": work}
	var s: Variant = _cab().seat_near(local)
	if s != "":
		return {"text": "Лечь в кровать" if String(cabin.plan["seats"][s]["what"]) == "bed" else "Сесть", "action": "life", "cb": sit}
	for c: Dictionary in _crew:
		if (c["p"] as Vector3).distance_to(local) < 1.2 and (c["h"] as Node3D).visible:
			return {"text": "Поговорить с экипажем", "action": "life", "cb": talk}
	return {"text": "Меню пассажира" if x >= 0.0 and not arrived else "Куда летим?", "action": "life", "cb": menu}

func shower() -> void:
	Audio.play("splash" if Audio.sounds.has("splash") else "pickup", -8.0)
	world.hud.notify("Горячий душ на высоте: +%d здоровья" % Game.heal(30.0), 3.0, Color(0.6, 1.0, 0.7))

func screen() -> void:
	if x >= 0.0 and not arrived:
		show_screen(not _screen)
		return
	var l: Array = world.life.city.news()
	if not l.is_empty():
		var n: Array = l[absi(int(Air.now() * 7.0)) % l.size()]
		say(String(n[0]), String(n[1]), 6.0)

func work() -> void:
	world.hud.open_phone("firm")

func menu() -> void:
	if _busy:
		return
	var items := []
	var shut := func(act: Callable) -> Callable:
		return func() -> void:
			world.hud.close_menu()
			act.call()
	var flying := x >= 0.0 and not arrived
	if not flying and goal == NONE:
		for g: Array in goals():
			items.append({"text": "%s • %s в пути" % [Lang.t(Air.PORT_NAME[g[0]]), PhoneData.time_text(float(g[2]) / 60.0 * 0.8)], "price": int(g[1]), "act": shut.call(choose.bind(g[0]))})
	if seated:
		items.append({"text": "Встать", "disabled": belts(), "act": shut.call(stand)})
	else:
		items.append({"text": "Сесть", "act": shut.call(sit)})
	items.append({"text": "Вид: %s" % ["в салоне", "самолёт снаружи", "своими глазами"][cam], "act": shut.call(next_camera)})
	if flying:
		items.append({"text": "Экран: выключить" if _screen else "Экран: карта полёта", "act": shut.call(show_screen.bind(not _screen))})
	items.append({"text": "Еда и напитки", "disabled": belts(), "act": shut.call(food)})
	if flying:
		if _bed() != "" and not lying:
			items.append({"text": "Лечь в кровать", "disabled": belts(), "act": shut.call(_to_bed)})
		if x < signs_on() - 20.0:
			items.append({"text": "Спать до посадки", "act": shut.call(skip_to.bind(false))})
		items.append({"text": "Пропустить полёт", "act": shut.call(skip_to.bind(true))})
	elif node.door > 0.9 and goal == NONE:
		items.append({"text": "Выйти из самолёта", "act": shut.call(leave)})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Частный рейс" if hired else "«%s»" % Lang.t(String(jet["name"])), items)
