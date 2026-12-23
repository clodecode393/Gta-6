class_name SeaWorld
extends Node3D
## The ships in the world: every one lies or sails where the timetable has her at this hour; the port of the city, the
## heads of the piers of the islands, tickets, gangways, the launch out to the roads.

const COL := Color(0.7, 0.92, 1.0)
const NEAR := 520.0
const FAR := 700.0

var world: GameWorld
var ships := {}                  # id -> {node, q, key, d}
var kits := {}                   # port -> {kit, col, staff, d, lamps}
var voyage: Voyage = null
var lines: Array = []            # the board in the hall
var extra := 0.0                 # hours the player's ship is ahead (with the clock stopped she sails all the same)
var _t := 0.0
var _board_t := 0.0
var _halls := ""

func setup(w: GameWorld) -> void:
	world = w
	process_priority = -10
	Fleet.rev += 1
	for s: Dictionary in Sea.ships():
		Sea.where(s["id"], Sea.now())        # (the ways of the timetable are laid out while the world loads)
	for q: Dictionary in Sea.tickets():
		if String(q["state"]) == "aboard":
			q["state"] = "paid"        # (saved at sea: he has been put ashore)

func _exit_tree() -> void:
	for p: String in kits:
		_free_col(kits[p]["col"])
	Ship.finish_work()

func _free_col(c: StaticCollider) -> void:
	c.free_all()
	if world != null and is_instance_valid(world.builder):
		world.builder.colliders.erase(c)

func see() -> float:
	return 3400.0 if Settings.is_lowend() else 5600.0

func state(id: String) -> Dictionary:
	return Sea.where(id, Sea.now() + (extra if voyage != null and voyage.id == id else 0.0))

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if world == null or not world.ready_done or world.life == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		refresh()
	for id: String in ships:
		var e: Dictionary = ships[id]
		var q: Dictionary = e["q"]
		if float(q.get("x", -1.0)) >= 0.0 or Sea.now() + extra >= float(q.get("until", 0.0)):
			q = state(id)
			if q.is_empty():
				continue
			e["q"] = q
			_pose(e)
		elif not e.has("still"):
			_pose(e)
			e["still"] = true
	for p: String in kits:
		if float(kits[p]["d"]) > 90.0:
			continue
		var at_ := world.player.global_position
		for d: Dictionary in (kits[p]["kit"] as BuildKit).doors:
			var a: Vector3 = d["at"]
			var n: Node3D = d["node"]
			var goal: Vector3 = d["open"] if Vector2(a.x - at_.x, a.z - at_.z).length() < float(d["r"]) + 0.8 else d["shut"]
			if not n.position.is_equal_approx(goal):
				n.position = n.position.move_toward(goal, delta * 3.0)

func _pose(e: Dictionary) -> void:
	var q: Dictionary = e["q"]
	var n: Ship = e["node"]
	e.erase("still")
	n.global_transform = q["xf"]
	n.set_speed(q["v"])
	var berth := String(q["b"])
	var at := String(q["at"])
	if Sea.at_berth(q) and berth != "" and not Sea.anchored(at, berth) and Sea.kind(n.type) != "cargo":
		n.set_ramp(Sea.quay_side(at), Sea.quay_y(at))
		for pt: Dictionary in world.life.points:
			if String(pt["id"]) == "ship_" + String(e["id"]):
				pt["pos"] = n.global_transform * (n.foot(Sea.quay_side(at), Sea.quay_y(at)) + Vector3(0, 0.1, 0))
	else:
		n.set_ramp(0.0, 0.0)

func refresh() -> void:
	if world == null or not world.ready_done or world.life == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position if world.interactions.inside == null else world.map_pos()
	var p := world.player.global_position
	# the ports
	var hs := Harbour.halls()
	if hs != _halls:
		_halls = hs
		if kits.has(""):
			_drop("")
	for id: String in Sea.PORTS:
		if id != "" and not world.isle.ready(id):
			if kits.has(id):
				_drop(id)
			continue
		var f := Sea.frame(id)
		var c := f * (Vector3(1540, 0, -20) if id == "" else Vector3(0, 0, -8))
		var d := c.distance_to(p)
		if kits.has(id):
			kits[id]["d"] = d
			if d > FAR:
				_drop(id)
		elif d < NEAR:
			_raise(id)
			kits[id]["d"] = d
	_folk()
	_board_t -= 0.4
	if kits.has("") and float(kits[""]["d"]) < 160.0 and _board_t <= 0.0:
		_board_t = 6.0
		_board()
	# the ships
	var far := see()
	var seen := {}
	for s: Dictionary in Sea.ships():
		var id2: String = s["id"]
		var q := state(id2)
		if q.is_empty():
			continue
		var here := voyage != null and voyage.id == id2
		var d2 := ((q["xf"] as Transform3D).origin).distance_to(eye)
		var k := Ship.key(s["t"], Sea.look(s)) + String(s["nm"]) + String(Sea.look(s).get("name", ""))
		if d2 > far * (1.1 if ships.has(id2) else 1.0) and not here:
			continue
		if ships.has(id2) and String(ships[id2]["key"]) != k and not here:
			_leave(id2)
		seen[id2] = true
		if not ships.has(id2):
			if not Ship.ready_for(s["t"], Sea.look(s)):
				continue
			_put(id2, s, q, k)
		var e: Dictionary = ships[id2]
		e["d"] = d2
		(e["node"] as Ship).solid(d2 < 700.0 and not here)
	for id3: String in ships.keys():
		if not seen.has(id3):
			_leave(id3)
	Ship.win_mat().set_shader_parameter("night", clampf(world.sky.lights_on, 0.0, 1.0))

func _put(id: String, s: Dictionary, q: Dictionary, k: String) -> void:
	var n := Ship.create(s["t"], Sea.look(s), String(s["nm"]))
	add_child(n)
	ships[id] = {"node": n, "q": q, "key": k, "d": 0.0, "id": id}
	if Sea.kind(s["t"]) != "cargo":
		world.life.add_point("ship_" + id, Vector3.ZERO, 2.6 if Sea.kind(s["t"]) != "ferry" else 4.2, _board_text.bind(id), board.bind(id), _can_board.bind(id))
		(world.life.points.back() as Dictionary)["car"] = Sea.kind(s["t"]) == "ferry"
	_pose(ships[id])
	if Sea.kind(s["t"]) == "cargo":
		_cargo(n, id)

func _leave(id: String) -> void:
	world.life.remove_point("ship_" + id)
	(ships[id]["node"] as Node).queue_free()
	ships.erase(id)

## containers on deck; how many depends on the day
func _cargo(n: Ship, id: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id) + Game.day
	var xf: Array = []
	for z: float in Ship.bays(float(Sea.TYPES[n.type]["l"])):
		for i in 9:
			for l in r.randi_range(1, 4):
				xf.append([Vector3(-10.4 + i * 2.6, 10.4 + l * 2.6, z), [Color(0.7, 0.15, 0.1), Color(0.1, 0.3, 0.6), Color(0.15, 0.5, 0.25), Color(0.85, 0.55, 0.1), Color(0.6, 0.6, 0.6), Color(0.45, 0.2, 0.5)][r.randi() % 6]])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var b := BoxMesh.new()
	b.size = Vector3(2.5, 2.58, 12.1)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.6
	b.material = m
	mm.mesh = b
	mm.instance_count = xf.size()
	for i2 in xf.size():
		mm.set_instance_transform(i2, Transform3D(Basis(), xf[i2][0]))
		mm.set_instance_color(i2, xf[i2][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	n.add_child(mi)

# ------------------------------------------------------------------ the ports
func _raise(p: String) -> void:
	var col := world.builder.new_collider(self)
	lines = lines.filter(func(l: Variant) -> bool: return is_instance_valid(l))
	var kit := SeaBuild.make(p, col, self)
	add_child(kit.finish(1500.0))
	for q: Dictionary in kit.points:
		world.life.add_point("sea_%s_%s" % [p, q["id"]], q["pos"], float(q["r"]), q["text"], q["act"], q["on"])
	kits[p] = {"kit": kit, "col": col, "staff": [], "d": 1e9, "lamps": false}

func _drop(p: String) -> void:
	var e: Dictionary = kits[p]
	kits.erase(p)
	for q: Dictionary in (e["kit"] as BuildKit).points:
		world.life.remove_point("sea_%s_%s" % [p, q["id"]])
	_home(e)
	_free_col(e["col"])
	(e["kit"] as BuildKit).root.queue_free()
	if p == "":
		lines.clear()

func ensure(p: String) -> void:
	if not kits.has(p) and (p == "" or world.isle.ready(p)):
		_raise(p)
		kits[p]["d"] = 0.0

func _home(e: Dictionary) -> void:
	for q: Variant in e["staff"]:
		if is_instance_valid(q) and (q as Ped).mission_tag == "staff":
			world.peds.recycle(q)
	(e["staff"] as Array).clear()

func _folk() -> void:
	for p: String in kits:
		var e: Dictionary = kits[p]
		var d: float = e["d"]
		var kit: BuildKit = e["kit"]
		var burn := d < 170.0
		if burn != bool(e["lamps"]):
			e["lamps"] = burn
			for l: OmniLight3D in kit.lamps:
				l.visible = burn
		var near := d < 105.0 and world.interactions.inside == null and voyage == null
		if near and (e["staff"] as Array).is_empty():
			for q: Dictionary in kit.people.slice(0, 12 if int(Settings.ped_count()) > 25 else 6):
				(e["staff"] as Array).append(world.empire.put_person(kit.xf, q))
		elif not near and d > 130.0 and not (e["staff"] as Array).is_empty():
			_home(e)

func _board() -> void:
	var l := Sea.board("", Sea.now(), 26.0)
	for lb: Variant in lines:
		if not is_instance_valid(lb):
			continue
		var i := int((lb as Label3D).get_meta("row"))
		var s := Lang.t("ОТПРАВЛЕНИЕ")
		if i > 0:
			s = ""
			if i - 1 < l.size():
				var c: Dictionary = l[i - 1]
				s = "%s   %s   «%s»   %s" % [Air.clock(c["t0"]), Lang.t(Sea.port_name(c["to"])).to_upper(), Lang.t(String(Sea.ship(c["ship"])["nm"])), Lang.t(place_name("", c["ba"]))]
		BuildKit.write(lb, s, 0.34, 16.4)

static func place_name(p: String, b: String) -> String:
	if Sea.anchored(p, b):
		return "рейд"
	if p != "":
		return "причал"
	return "причал %d" % ({"L0": 1, "F0": 2, "F1": 3, "F2": 4, "L1": 5}.get(b, 6))

func _say(who: String, t: String, secs := 5.0) -> void:
	world.hud.subtitle(who, t, COL, secs)

func _note(t: String, good := true, secs := 4.0) -> void:
	world.hud.notify(t, secs, COL if good else Color(1, 0.6, 0.5))

func shut(act: Callable) -> Callable:
	return func() -> void:
		world.hud.close_menu()
		act.call()

func snack() -> void:
	if Game.spend(12, "Кафе в порту"):
		_note("Кофе и сэндвич: +%d здоровья" % Game.heal(25.0))

# ------------------------------------------------------------------ the desk
func desk(p: String) -> void:
	if Game.wanted > 0:
		_say("Кассир", "Вас ищет полиция. Я не могу продать вам билет.")
		return
	var items := []
	items.append({"text": "Паромы: рейсы на сегодня и завтра", "act": shut(ferries.bind(p))})
	items.append({"text": "Круизы на лайнере", "act": shut(cruises.bind(p))})
	for t: Dictionary in Sea.tickets():
		if String(t["state"]) == "paid" and String(t["from"]) == p and Sea.now() < float(t["t0"]):
			items.append({"text": "Подождать отправления: «%s», %s" % [Lang.t(String(Sea.ship(t["ship"]).get("nm", ""))), Sea.when(t["t0"])], "act": shut(wait_for.bind(t))})
			break
	for y: Dictionary in Fleet.yachts():
		var id := int(y["id"])
		if (y["leg"] as Dictionary).is_empty() and String(y["at"]) != p:
			items.append({"text": "Вызвать яхту «%s» сюда" % y["nm"], "price": Fleet.fuel(y["t"], y["at"], p), "act": shut(func() -> void:
				var e := Fleet.sail_to(id, p)
				_note(e if e != "" else "Яхта вышла к вам. Она будет здесь %s." % Sea.when(Fleet.unit(id)["leg"]["t1"]), e == ""))})
	items.append({"text": "Подождать один час", "act": shut(func() -> void: wait(1.0))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Порт: %s" % Lang.t(Sea.port_name(p)), items)

func ferries(p: String) -> void:
	var items := []
	for c: Dictionary in Sea.board(p, Sea.now(), 30.0):
		if Sea.kind(c["t"]) != "ferry" or items.size() >= 9:
			continue
		items.append({"text": "%s • %s • «%s» • %s в пути" % [Sea.when(c["t0"]), Lang.t(Sea.port_name(c["to"])), Lang.t(String(Sea.ship(c["ship"])["nm"])), PhoneData.time_text(float(c["dur"]))], "price": Sea.fare(c), "act": shut(ferry_ticket.bind(p, c))})
	items.append({"text": "Назад", "act": shut(desk.bind(p))})
	world.hud.open_menu("Паромы: %s" % Lang.t(Sea.port_name(p)), items)

func ferry_ticket(p: String, c: Dictionary) -> void:
	var done := func(car: bool) -> void:
		var e := Sea.buy(c, car)
		_note(e if e != "" else "Билет куплен. Отправление %s, %s." % [Sea.when(c["t0"]), Lang.t(place_name(p, c["ba"]))], e == "", 6.0)
	world.hud.open_menu("%s — %s" % [Lang.t(Sea.port_name(c["from"])), Lang.t(Sea.port_name(c["to"]))], [
		{"text": "Пешком", "price": Sea.fare(c), "act": shut(done.bind(false))},
		{"text": "С машиной или мотоциклом", "price": Sea.fare(c, true), "act": shut(done.bind(true))},
		{"text": "Назад", "act": shut(ferries.bind(p))}])

func cruises(p: String) -> void:
	var items := []
	for c: Dictionary in Sea.board(p, Sea.now(), 24.0 * 6.0):
		if Sea.kind(c["t"]) != "liner" or items.size() >= 8:
			continue
		items.append({"text": "%s • «%s» • первый порт %s" % [Sea.when(c["t0"]), Lang.t(String(Sea.ship(c["ship"])["nm"])), Lang.t(Sea.port_name(c["to"]))], "act": shut(nights.bind(p, c))})
	if items.is_empty():
		items.append({"text": "В ближайшие дни лайнеров нет", "disabled": true, "act": func() -> void: pass})
	items.append({"text": "Назад", "act": shut(desk.bind(p))})
	world.hud.open_menu("Круизы: %s" % Lang.t(Sea.port_name(p)), items)

func nights(p: String, c: Dictionary) -> void:
	var items := []
	var st := Sea.stops(c)
	for n in st.size():
		var names := []
		for i in n + 1:
			names.append(Lang.t(Sea.port_name(st[i]["port"])))
		items.append({"text": "Ночей: %d • %s" % [n + 1, " — ".join(names)], "price": Sea.cruise_price(c, n + 1, "in"), "act": shut(cabin_menu.bind(p, c, n + 1))})
	items.append({"text": "Назад", "act": shut(cruises.bind(p))})
	world.hud.open_menu("«%s»: маршрут" % Lang.t(String(Sea.ship(c["ship"])["nm"])), items)

func cabin_menu(p: String, c: Dictionary, n: int) -> void:
	var items := []
	for k: String in Sea.CABINS:
		items.append({"text": "%s — %s" % [Lang.t(Sea.CABINS[k][0]), Lang.t(Sea.CABINS[k][2])], "price": Sea.cruise_price(c, n, k), "act": shut(func() -> void:
			var e := Sea.book(c, n, k)
			_note(e if e != "" else "Каюта %d ваша. Посадка в день отхода, отправление %s, %s." % [int(Sea.tickets()[0]["no"]), Sea.when(c["t0"]), Lang.t(place_name(p, c["ba"]))], e == "", 7.0))})
	items.append({"text": "Назад", "act": shut(nights.bind(p, c))})
	world.hud.open_menu("Каюта", items)

func wait(h: float) -> void:
	if world.interactions.busy():
		return
	world.interactions.set_busy(true)
	await world.hud.fade(1.0, 0.4)
	Game.skip_hours(h)
	refresh()
	await get_tree().create_timer(0.3).timeout
	await world.hud.fade(0.0, 0.4)
	world.interactions.set_busy(false)

## until twenty minutes before she casts off, or until she is at the quay
func wait_for(t: Dictionary) -> void:
	await wait(clampf(float(t["t0"]) - 0.4 - Sea.now(), 0.0, 130.0))

# ------------------------------------------------------------------ on board
func may(id: String) -> bool:
	return Fleet.mine(id) or not Sea.ticket_for(id, Sea.now()).is_empty()

func _can_board(id: String) -> bool:
	if voyage != null or not ships.has(id):
		return false
	var q: Dictionary = ships[id]["q"]
	var at := String(q.get("at", ""))
	if not Sea.at_berth(q) or String(q["b"]) == "" or Sea.anchored(at, q["b"]):
		return false
	var n: Ship = ships[id]["node"]
	return true

func _board_text(id: String) -> String:
	var s := Sea.ship(id)
	var nm := Lang.t(String(s["nm"]))
	if may(id):
		return "Заехать на борт: «%s»" % nm if world.player.vehicle != null else "Подняться на борт: «%s»" % nm
	return "«%s»: билет продают в кассе" % nm

func board(id: String) -> void:
	if voyage != null or not ships.has(id) or world.interactions.busy() or world.player.dead:
		return
	if Game.wanted > 0:
		_note("Вас ищет полиция: экипаж не пустит на борт.", false)
		return
	if world.missions.active != null:
		_note("Сначала закончите задание.", false)
		return
	var t := Sea.ticket_for(id, Sea.now())
	var v := world.player.vehicle
	if not Fleet.mine(id):
		if t.is_empty():
			_note("Нужен билет. Касса — в порту.", false)
			return
		if String(t["from"]) != String(ships[id]["q"]["at"]) and String(t["state"]) == "paid" and Sea.now() < float(t["t0"]):
			_note("Ваш билет — из другого порта.", false)
			return
		if v != null and not bool(t["car"]):
			_note("Этот билет без машины. Оставьте её или купите другой билет.", false)
			return
	if v != null and (not v.kind in ["car", "bike"] or (v.data["size"] as Vector3).z > 12.5):
		_note("Этот транспорт на паром не поместится.", false)
		return
	_go(id, t, v)

func _go(id: String, t: Dictionary, v: Vehicle) -> void:
	world.interactions.set_busy(true)
	await world.hud.fade(1.0, 0.35)
	if v != null:
		v.linear_velocity = Vector3.ZERO
		world.player.exit_vehicle()
	var y := Voyage.new()
	y.name = "Voyage"
	voyage = y
	extra = 0.0
	add_child(y)
	y.begin(self, id, t, v)
	await get_tree().process_frame
	await world.hud.fade(0.0, 0.4)
	world.interactions.set_busy(false)

func voyage_over(y: Voyage) -> void:
	if voyage == y:
		voyage = null
		extra = 0.0
	refresh()

## where he comes ashore in a port
func shore(p: String, id := "") -> Transform3D:
	var f := Sea.frame(p)
	if id != "" and ships.has(id):
		var q: Dictionary = ships[id]["q"]
		if String(q["at"]) == p and Sea.at_berth(q) and not Sea.anchored(p, q["b"]):
			var n: Ship = ships[id]["node"]
			var at := n.global_transform * n.foot(Sea.quay_side(p), Sea.quay_y(p))
			return Transform3D(f.basis * Basis(Vector3.UP, 0.0), at + Vector3(0, 0.15, 0) - f.basis.z * 1.0)
	return f * Transform3D(Basis(), Vector3(1476, Sea.QUAY_Y + 0.15, -6.0) if p == "" else Vector3(-6.0, Sea.PIER_Y + 0.15, -8.0))

# ------------------------------------------------------------------ the launch to the roads
func _roads(p: String) -> Array:
	var out := []
	for s: Dictionary in Sea.ships():
		var q := state(s["id"])
		if Sea.at_berth(q) and String(q["at"]) == p and String(q["b"]) != "" and Sea.anchored(p, q["b"]) and may(s["id"]) and Sea.kind(s["t"]) != "cargo":
			out.append(s["id"])
	return out

func can_launch(p: String) -> bool:
	return voyage == null and not _roads(p).is_empty()

func launch(p: String) -> void:
	var l := _roads(p)
	if l.is_empty() or world.interactions.busy() or voyage != null:
		return
	if l.size() == 1:
		by_launch(l[0])
		return
	var items := []
	for id: String in l:
		items.append({"text": "«%s»" % Lang.t(String(Sea.ship(id)["nm"])), "act": shut(by_launch.bind(id))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Катер на рейд", items)

func by_launch(id: String) -> void:
	if Game.wanted > 0 or world.missions.active != null:
		_note("Сейчас нельзя.", false)
		return
	var s := Sea.ship(id)
	if not ships.has(id):
		var q := state(id)
		if q.is_empty():
			return
		_put(id, s, q, "")
	_go(id, Sea.ticket_for(id, Sea.now()), null)
	_note("Катер доставил вас на борт.")
