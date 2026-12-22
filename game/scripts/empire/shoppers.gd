class_name Shoppers
extends RefCounted
## The customers of the player's dealerships while he is there: they come in from the street, go from car to car,
## compare, sit down with a seller, ask, and drive away in what they have bought or leave without. What a customer
## wants and decides comes from Dealers.customer(), the same as when nobody is looking. The player can serve one himself.

const LOOKS := ["Красивая…", "Интересно, сколько ест на сотню?", "А багажник большой?", "Хм, надо подумать.", "О, вот эта мне нравится!", "Цвет — огонь.", "Сядешь — и ехать хочется.", "Жене бы понравилась."]
const COMPARE := ["Та, первая, быстрее…", "А эта просторнее.", "Эта дешевле, но…", "Выбираю между двумя.", "Надо сравнить мощность."]
const ASK := ["Какой у неё расход?", "За сколько она разгоняется?", "Сколько лошадей?", "А гарантия есть?", "Можно в кредит?", "Она полноприводная?", "Когда можно забрать?"]
const SAY := ["%d лошадиных сил!", "До сотни за %.1f с.", "Максималка %d км/ч.", "Масса всего %d кг.", "Гарантия три года."]
const BYE := {"purse": "Дороговато для меня…", "dear": "В других салонах дешевле!", "nobody": "Тут вообще кто-нибудь работает?", "thinks": "Спасибо, я подумаю.", "empty": "Смотреть-то нечего…", "bought": "Беру!"}
const WISH := {"city": "Мне бы машину для города, небольшую.", "family": "Нужна машина для семьи, просторная.", "sport": "Хочу что-нибудь быстрое!", "lux": "Ищу солидную, дорогую машину.", "work": "Нужна рабочая машина, чтобы везде проехала."}

var ew: EmpireWorld
var _r := RandomNumberGenerator.new()
var _gone: Array = []         # cars on their way out: {v, path, t, e, from, lane}

func _init(e: EmpireWorld) -> void:
	ew = e
	_r.randomize()

func max_guests(b: Dictionary) -> int:
	var n: int = [3, 5, 7, 10][Dealers.SIZE_ORDER.find(String(b["size"]))]
	return mini(n, 3 if int(Settings.ped_count()) < 16 else (6 if int(Settings.ped_count()) < 30 else 10))

func tick(delta: float) -> void:
	for id in ew.sites:
		var s: Dictionary = ew.sites[id]
		if String(s["kind"]) != "dealer" or not Land.owned(id):
			continue
		if not ew.live(id):
			if not (s["guests"] as Array).is_empty():
				leave(s)
			continue
		_site(id, s, delta)
	for g in _gone.duplicate():
		if not _drive(g, delta):
			_gone.erase(g)

func _site(id: String, s: Dictionary, delta: float) -> void:
	var b := Dealers.st(id)
	var list: Array = s["guests"]
	if Dealers.is_open() and ew._dist(id) < 70.0:
		# the player has just come: some are already there
		var now := Factory.now()
		if now - float(s["seen"]) > 0.6:
			for k in clampi(roundi(Dealers.rate(id, b) * Dealers.hour_curve(Game.time_hours) * 0.5), 0, 3):
				_come(id, s, b, true)
		s["seen"] = now
		s["wait"] = float(s.get("wait", 0.0)) - delta
		if float(b["queue"]) >= 1.0 and list.size() < max_guests(b) and float(s["wait"]) <= 0.0:
			b["queue"] = float(b["queue"]) - 1.0
			s["wait"] = 4.0
			_come(id, s, b, false)
	for g in list.duplicate():
		if not _guest(id, s, b, g, delta):
			list.erase(g)

# ------------------------------------------------------------------ one customer
func _come(id: String, s: Dictionary, b: Dictionary, already: bool) -> void:
	var p := Land.place(id)
	var fr := Land.frame(id)
	var v := Dealers.customer(id, b, _r)
	var side := 1.0 if _r.randf() < 0.5 else -1.0
	var kerb := Vector3(side * (float(p["w"]) * 0.5 + 3.0), 0, float(p["d"]) * 0.5 + 1.4)
	var at := kerb
	var steps := []
	if already:
		at = Vector3(_r.randf_range(-1.0, 1.0), 0, float((s["info"]["in"] as Vector3).z) - _r.randf_range(0.5, 3.0))
	else:
		steps.append({"go": [Vector3(side * 2.4, 0, kerb.z), Vector3(side * 0.9, 0, (s["info"]["door"] as Vector3).z), s["info"]["in"]]})
	var slots: Array = s["info"]["slots"]
	var n := 0
	for i in v["look"]:
		var sl: Dictionary = slots[i]
		var off := Vector3(_r.randf_range(-0.7, 0.7), 0, 0)
		steps.append({"go": (sl["via"] as Array) + [(sl["look"] as Vector3) + off], "face": sl["p"], "wait": _r.randf_range(4.0, 8.0), "car": i, "say": (LOOKS if n == 0 else COMPARE)[_r.randi() % (LOOKS.size() if n == 0 else COMPARE.size())], "back": (sl["via"] as Array)})
		n += 1
	steps.append({"decide": true})
	var ped := ew.world.peds.spawn_npc(fr * at, Humanoid.random_look(_r), "client")
	ped.floor_y = (fr * Vector3(0, DealerBuild.FY, 0)).y
	ped.y_off = 0.0
	ped.global_position.y = ped.floor_y
	ped.speed = _r.randf_range(1.15, 1.5)
	(s["guests"] as Array).append({"ped": ped, "v": v, "steps": steps, "t": 0.0, "say_t": 0.0, "id": id, "mode": "next", "path": [], "side": side, "desk": -1})

func _alive(g: Dictionary) -> bool:
	var p: Variant = g["ped"]
	return is_instance_valid(p) and ew.world.peds.peds.has(p) and (p as Ped).mission_tag == "client" and (p as Ped).state in [Ped.S.IDLE, Ped.S.GOTO, Ped.S.TALK]

func _guest(id: String, s: Dictionary, b: Dictionary, g: Dictionary, delta: float) -> bool:
	if not _alive(g):
		# frightened or hurt: no deal today
		var p0: Variant = g["ped"]
		if is_instance_valid(p0) and ew.world.peds.peds.has(p0) and (p0 as Ped).mission_tag == "client":
			(p0 as Ped).mission_tag = ""
			(p0 as Ped).floor_y = NAN
			(p0 as Ped).y_off = 0.15
		if not g.has("done"):
			g["v"]["why"] = "thinks"
			Dealers.settle(id, b, g["v"])
			b["rep"] = maxf(5.0, float(b["rep"]) - 1.5)
		return false
	var ped: Ped = g["ped"]
	g["t"] = float(g["t"]) - delta
	match String(g["mode"]):
		"next": return _next(id, s, b, g, ped)
		"walk":
			if ped.state == Ped.S.IDLE:
				if (g["path"] as Array).is_empty():
					g["mode"] = String(g["then"])
					_arrived(g, ped)
				else:
					_to(ped, (g["path"] as Array).pop_front())
		"look":
			if float(g["t"]) <= 0.0:
				g["mode"] = "next"
		"player": 
			ped._face(ew.world.player.global_position - ped.global_position, 0.2)
			if ew.world.player.global_position.distance_to(ped.global_position) > 6.0 or (float(g["t"]) <= 0.0 and not ew.world.hud.menu_open()):
				ped.play("idle")
				g["mode"] = "next"
		"deal":
			g["say_t"] = float(g["say_t"]) - delta
			if float(g["say_t"]) <= 0.0:
				g["say_t"] = 3.4
				g["turn"] = int(g.get("turn", 0)) + 1
				if int(g["turn"]) % 2 == 1:
					ew.world.peds.show_bubble(ped, Lang.t(ASK[_r.randi() % ASK.size()]))
				else:
					var sel := _seller(s, int(g["desk"]))
					if sel != null:
						ew.world.peds.show_bubble(sel, _spec_line(String(g.get("model", ""))))
			if float(g["t"]) <= 0.0:
				g["mode"] = "end"
				ped.play("idle")
				_end(id, s, b, g, ped)
		"out":
			ew.world.peds.recycle(ped)
			return false
		"car":
			ew.world.peds.recycle(ped)
			var c: Dictionary = g["car"]
			if is_instance_valid(c["v"]):
				Audio.play_at("car_door", (c["v"] as Node3D).global_position, -4.0)
				(c["v"] as Vehicle).npc_driver = true
				_gone.append(c)
			return false
	return true

static func _to(ped: Ped, p: Vector3) -> void:
	ped.target = p
	ped.route = []
	ped.goes_in = false
	ped.state = Ped.S.GOTO

func _walk(id: String, g: Dictionary, path: Array, then: String) -> void:
	var fr := Land.frame(id)
	g["path"] = path.map(func(q: Vector3) -> Vector3: return fr * q)
	g["mode"] = "walk"
	g["then"] = then
	_to(g["ped"], (g["path"] as Array).pop_front())

func _arrived(g: Dictionary, ped: Ped) -> void:
	ped.timer = 1e9
	if g.has("face"):
		var f: Vector3 = Land.frame(String(g["id"])) * (g["face"] as Vector3) - ped.global_position
		ped._face(Vector3(f.x, 0, f.z))
	match String(g["mode"]):
		"look":
			g["t"] = float(g["wait"])
			ped.play(["idle", "idle", "talk", "phone"][_r.randi() % 4])
			if _r.randf() < 0.7:
				ew.world.peds.show_bubble(ped, Lang.t(String(g["say"])))
		"deal":
			g["t"] = _r.randf_range(9.0, 15.0)
			g["say_t"] = 1.0
			ped.play("sit")

func _next(id: String, s: Dictionary, b: Dictionary, g: Dictionary, ped: Ped) -> bool:
	var steps: Array = g["steps"]
	if steps.is_empty():
		_end(id, s, b, g, ped)
		return true
	var st: Dictionary = steps.pop_front()
	if st.has("decide"):
		_decide(id, s, b, g, ped)
		return true
	var path: Array = []
	if g.has("back"):
		var bk: Array = (g["back"] as Array).duplicate()
		bk.reverse()
		path = bk
	g.erase("back")
	g.erase("face")
	path = path + (st["go"] as Array)
	if st.has("face"):
		g["face"] = st["face"]
		g["wait"] = st["wait"]
		g["say"] = st["say"]
		g["back"] = st["back"]
		g["at"] = st["car"]
		_walk(id, g, path, "look")
	else:
		_walk(id, g, path, "next")
	return true

## he has seen enough: to a desk, or out again
func _decide(id: String, s: Dictionary, b: Dictionary, g: Dictionary, ped: Ped) -> void:
	var v: Dictionary = g["v"]
	if String(v["why"]) in ["bought", "thinks"]:
		var desks: Array = s["info"]["desks"]
		var busy := {}
		for o in s["guests"]:
			busy[int(o["desk"])] = true
		for k in mini(desks.size(), Dealers.staff_n(b, "seller")):
			if not busy.has(k):
				g["desk"] = k
				break
		if int(g["desk"]) >= 0:
			var i := int(v["buy"]) if int(v["buy"]) >= 0 else int(g.get("at", 0))
			var c: Variant = b["slots"][i] if i < (b["slots"] as Array).size() else null
			g["model"] = String(c["m"]) if c != null else ""
			var d: Vector3 = desks[int(g["desk"])]
			var path := _back(g)
			path.append_array([Vector3(0, 0, float(s["info"]["back"]) + 0.2), Vector3(d.x - 0.35, 0, float(s["info"]["back"]) + 0.2), d + Vector3(-0.35, 0, 0.97)])
			g["face"] = d + Vector3(-0.35, 0, -0.9)
			_walk(id, g, path, "deal")
			return
	_end(id, s, b, g, ped)

func _back(g: Dictionary) -> Array:
	var out: Array = (g["back"] as Array).duplicate() if g.has("back") else []
	out.reverse()
	g.erase("back")
	return out

## the visit is over
func _end(id: String, s: Dictionary, b: Dictionary, g: Dictionary, ped: Ped) -> void:
	if g.has("done"):
		return
	g["done"] = true
	var v: Dictionary = g["v"]
	var car: Variant = null
	if String(v["why"]) == "bought" and int(v["buy"]) >= 0 and int(v["buy"]) < (b["slots"] as Array).size():
		car = b["slots"][int(v["buy"])]
		car = (car as Dictionary).duplicate() if car != null else null
	var bought := Dealers.settle(id, b, v)
	ew.world.peds.show_bubble(ped, Lang.t(String(BYE[v["why"]])))
	var path := _back(g)
	if int(g["desk"]) >= 0:
		path.append_array([ped_local(id, ped) + Vector3(0, 0, 0.5), Vector3(0, 0, float(s["info"]["back"]) + 0.2)])
		g["desk"] = -1
	var p := Land.place(id)
	g.erase("face")
	path.append_array([s["info"]["in"], s["info"]["door"]])
	if bought:
		Audio.play_at("cash", ped.global_position, -6.0)
		ew.world.hud.notify("«%s»: продано за $%s — %s" % [b["name"], Life.fmt(int(v["price"])), CarMarket.title({"model": car["m"]})], 3.5, Color(0.5, 1.0, 0.6))
		Land.changed(id)
		var out := _deliver(id, p, car)
		if not out.is_empty():
			g["car"] = out
			path.append(Vector3(2.6, 0, float(p["d"]) * 0.5 - 9.6))
			_walk(id, g, path, "car")
			return
	path.append_array([Vector3(float(g["side"]) * 2.4, 0, float(p["d"]) * 0.5 + 1.4), Vector3(float(g["side"]) * (float(p["w"]) * 0.5 + 4.0), 0, float(p["d"]) * 0.5 + 1.4)])
	_walk(id, g, path, "out")

func ped_local(id: String, ped: Ped) -> Vector3:
	var q := Land.frame(id).affine_inverse() * ped.global_position
	return Vector3(q.x, 0, q.z)

func _seller(s: Dictionary, desk: int) -> Ped:
	var n := 0
	for p in s["staff"]:
		if is_instance_valid(p) and String((p as Ped).get_meta("role", "")) == "seller":
			if n == desk:
				return p
			n += 1
	return null

func _spec_line(model: String) -> String:
	if model == "":
		return Lang.t("Чем могу помочь?")
	var sp := VehicleCatalog.spec(model)
	match _r.randi() % 5:
		0: return Lang.t("%d лошадиных сил!" % int(sp.get("hp", 120)))
		1: return Lang.t("До сотни за %s с." % ("%.1f" % float(sp.get("z100", 8.0)) if float(sp.get("z100", 0.0)) > 0.0 else "%.1f" % float(AutoBrand.figures(sp)["z100"])))
		2: return Lang.t("Максималка %d км/ч." % int(sp.get("top", 180)))
		3: return Lang.t("Масса всего %d кг." % int(sp.get("mass", 1400)))
	return Lang.t("Гарантия три года.")

# ------------------------------------------------------------------ the bought car leaves
func _deliver(id: String, p: Dictionary, car: Dictionary) -> Dictionary:
	var fr := Land.frame(id)
	var at := fr * Vector3(4.4, 0.35, float(p["d"]) * 0.5 - 10.0)
	for g in _gone:
		if is_instance_valid(g["v"]) and (g["v"] as Node3D).global_position.distance_to(at) < 9.0:
			return {}
	if at.distance_to(ew.world.player.global_position) < 3.5:
		return {}
	var e := ew.gen._edge_under(Vector2((fr * Vector3(0, 0, float(p["d"]) * 0.5 + 16.0)).x, (fr * Vector3(0, 0, float(p["d"]) * 0.5 + 16.0)).z))
	if e < 0:
		return {}
	ew.world.spawner.clear_spot(at, 3.0)
	var v := ew.world.spawner.spawn(String(car["m"]), at, float(p["yaw"]) + PI, Vehicle.Mode.PARKED, Color(String(car["color"])), Color(String(car["color2"])))
	v.set_meta("mission", true)          # (nobody tidies it away before it is gone)
	return {"v": v, "id": id, "e": e, "t": 0.0, "wait": 1.2}

## out of the yard and round the corner into the right lane; then the traffic takes over
func _drive(g: Dictionary, delta: float) -> bool:
	if not is_instance_valid(g["v"]):
		return false
	var v: Vehicle = g["v"]
	if v.driver != null or v.health <= 0.0:
		v.remove_meta("mission")
		v.npc_driver = false
		return false
	g["wait"] = float(g["wait"]) - delta
	if float(g["wait"]) > 0.0:
		return true
	if not g.has("curve"):
		var ed: Dictionary = ew.gen.edges[int(g["e"])]
		var a: Vector3 = ew.gen.nodes[ed["a"]]
		var p := Land.place(String(g["id"]))
		var pos: Vector3 = p["pos"]
		var dir := ew.gen.edge_dir(int(g["e"]), int(ed["a"]))
		var from := int(ed["a"])
		if (pos - a).dot(Vector3(-dir.z, 0, dir.x)) < 0.0:
			from = int(ed["b"])
			dir = -dir
		var right := Vector3(-dir.z, 0, dir.x)
		var lane := maxi(int(ed.get("lanes", 1)) - 1, 0)
		var off := ew.world.traffic._lane_offset(ed, lane)
		var start := v.global_position
		var nf: Vector3 = ew.gen.nodes[from]
		var along := (start - nf).dot(dir) + 13.0
		var stop := nf + dir * along + right * off
		stop.y = ew.gen.surface_at(stop.x, stop.z) + 0.05
		var c := Curve3D.new()
		var fwd := -v.global_basis.z
		c.add_point(start, Vector3.ZERO, fwd * 7.0)
		var mid := start + fwd * ((stop - start).dot(fwd) - 5.0)
		mid.y = start.y
		c.add_point(mid, -fwd * 2.0, fwd * 3.5)
		c.add_point(stop, -dir * 7.0, Vector3.ZERO)
		g["curve"] = c
		g["from"] = from
		g["lane"] = lane
		g["merge"] = stop
	var cv: Curve3D = g["curve"]
	var l := cv.get_baked_length()
	var s := float(g["t"])
	# let the others pass before turning into the street
	if s > l - 12.0 and s < l - 9.0:
		for c2 in ew.world.traffic.cars:
			var o: Variant = c2["v"]
			if is_instance_valid(o) and (o as Vehicle) != v and (o as Vehicle).global_position.distance_to(g["merge"]) < 11.0 and float(g.get("hold", 0.0)) < 12.0:
				g["hold"] = float(g.get("hold", 0.0)) + delta
				return true
	if ew.world.player.vehicle == null and ew.world.player.global_position.distance_to(v.global_position + (-v.global_basis.z) * 3.0) < 2.4:
		return true
	s += delta * lerpf(2.5, 6.0, clampf(s / 8.0, 0.0, 1.0))
	g["t"] = s
	if s >= l:
		v.remove_meta("mission")
		ew.world.traffic.adopt(v, int(g["e"]), int(g["from"]), int(g["lane"]))
		return false
	var q := cv.sample_baked(s, true)
	var q2 := cv.sample_baked(minf(s + 0.6, l), true)
	var f := q2 - q
	f.y = 0.0
	if f.length() > 0.05:
		var y := lerpf(v.global_position.y, q.y, 0.2)
		v.global_transform = Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), Vector3(q.x, y, q.z))
	return true

## the player went away: whoever is inside finishes his visit unseen
func leave(s: Dictionary) -> void:
	for g in s["guests"]:
		if not g.has("done"):
			var b := Dealers.st(String(g["id"]))
			if not b.is_empty():
				Dealers.settle(String(g["id"]), b, g["v"])
		if is_instance_valid(g["ped"]) and ew.world.peds.peds.has(g["ped"]) and (g["ped"] as Ped).mission_tag == "client":
			ew.world.peds.recycle(g["ped"])
		if g.has("car") and is_instance_valid(g["car"]["v"]):
			(g["car"]["v"] as Node).queue_free()
	(s["guests"] as Array).clear()
	for p in s["staff"]:
		if is_instance_valid(p) and ew.world.peds.peds.has(p) and (p as Ped).mission_tag == "staff":
			ew.world.peds.recycle(p)
	(s["staff"] as Array).clear()
	s.erase("psig")

# ------------------------------------------------------------------ the player as the seller
func _of(ped: Ped) -> Dictionary:
	for id in ew.sites:
		for g in ew.sites[id]["guests"]:
			if g["ped"] == ped:
				return g
	return {}

func can_talk(ped: Ped) -> bool:
	var g := _of(ped)
	return not g.is_empty() and not g.has("done") and String(g["mode"]) != "deal"

func talk(ped: Ped) -> void:
	var g := _of(ped)
	if g.is_empty() or g.has("done"):
		return
	var id := String(g["id"])
	ped.state = Ped.S.IDLE
	ped.timer = 1e9
	ped.play("talk")
	g["mode"] = "player"
	g["path"] = []
	g["t"] = 3.0
	if not g.has("mood"):
		g["mood"] = 0.4
		g["asked"] = 0
	_talk_menu(id, g, ped, Lang.t(String(WISH[g["v"]["want"]])))

func _talk_menu(id: String, g: Dictionary, ped: Ped, said: String) -> void:
	var b := Dealers.st(id)
	var v: Dictionary = g["v"]
	ew.world.peds.show_bubble(ped, said)
	var items := []
	items.append({"text": "«%s»" % said, "act": Callable(), "disabled": true})
	items.append({"text": "Настроение: %s" % ("в восторге" if float(g["mood"]) > 0.8 else ("заинтересован" if float(g["mood"]) > 0.5 else ("сомневается" if float(g["mood"]) > 0.25 else "скучает"))), "act": Callable(), "disabled": true})
	if not g.has("money"):
		items.append({"text": "Спросить, на какую сумму рассчитывает", "act": func() -> void:
			g["money"] = true
			_talk_menu(id, g, ped, "Готов отдать до $%s." % Life.fmt(int(float(v["purse"]) / 1000.0) * 1000))})
	# the cars that suit him best
	var list := []
	for i in (b["slots"] as Array).size():
		var c: Variant = b["slots"][i]
		if c != null:
			list.append([Dealers.suits(VehicleCatalog.spec(String(c["m"])), String(v["want"])) - (0.6 if Dealers.ask(b, c) > float(v["purse"]) * 1.1 and g.has("money") else 0.0), i])
	list.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	for q in list.slice(0, 6):
		var i2 := int(q[1])
		var c2: Dictionary = b["slots"][i2]
		items.append({"text": "Предложить: %s — $%s" % [CarMarket.title({"model": c2["m"]}), Life.fmt(Dealers.ask(b, c2))], "act": func() -> void: _offer(id, g, ped, i2, 0.0)})
	items.append({"text": "Не мешать", "act": func() -> void:
		ew.world.hud.close_menu()
		ped.play("idle")
		g["mode"] = "next"})
	ew.world.hud.open_menu("Покупатель", items, func() -> void: g["t"] = 0.0)

func _offer(id: String, g: Dictionary, ped: Ped, slot: int, off: float) -> void:
	var b := Dealers.st(id)
	var c: Variant = b["slots"][slot]
	if c == null or g.has("done"):
		ew.world.hud.close_menu()
		return
	var v: Dictionary = g["v"]
	var pr := int(Dealers.ask(b, c) * (1.0 - off))
	var fit := Dealers.suits(VehicleCatalog.spec(String(c["m"])), String(v["want"]))
	var fair := float(CarMarket.value(c["rec"])) if c.has("rec") else float(Dealers.market_price(String(c["m"])))
	var chance := chance_of(g, fit, pr, fair)
	var items := [{"text": "%s за $%s" % [CarMarket.title({"model": c["m"]}), Life.fmt(pr)], "act": Callable(), "disabled": true},
		{"text": "Рассказать о мощности и разгоне", "act": func() -> void: _praise(id, g, ped, slot, off, "sport")},
		{"text": "Рассказать о комфорте и багажнике", "act": func() -> void: _praise(id, g, ped, slot, off, "family")},
		{"text": "Рассказать об экономии и гарантии", "act": func() -> void: _praise(id, g, ped, slot, off, "city")}]
	for d: float in [0.05, 0.1, 0.15]:
		if d > off:
			items.append({"text": "Сделать скидку %d %%" % int(d * 100.0), "act": func() -> void: _offer(id, g, ped, slot, d)})
	items.append({"text": "По рукам?", "act": func() -> void:
		ew.world.hud.close_menu()
		if randf() < chance:
			v["why"] = "bought"
			v["buy"] = slot
			v["uid"] = int(c["u"])
			v["price"] = pr
			var full := int(c["price"])
			var cut := float(c["disc"])
			c["disc"] = 0.0
			c["price"] = pr if Dealers.promo(b).is_empty() else int(pr / maxf(float(Dealers.ask(b, c)) / maxf(full, 1.0), 0.1))
			Progress.train("trade", 0.4)
			Progress.add_xp(25, "trade")
			_end(id, ew.sites[id], b, g, ped)
			if not is_instance_valid(ped):
				c["disc"] = cut
		else:
			g["asked"] = int(g["asked"]) + 1
			g["mood"] = float(g["mood"]) - 0.12
			if int(g["asked"]) >= 3:
				v["why"] = "dear" if pr > fair * 1.1 else "thinks"
				v["buy"] = -1
				_end(id, ew.sites[id], b, g, ped)
			else:
				_talk_menu(id, g, ped, Lang.t("Нет, не то. Что ещё есть?" if fit < 0.5 else "Дорого. Уступите?"))})
	ew.world.peds.show_bubble(ped, Lang.t("Хм, давайте посмотрим…"))
	ew.world.hud.open_menu("Шанс продажи: %d %%" % int(chance * 100.0), items, func() -> void: g["t"] = 0.0)

func chance_of(g: Dictionary, fit: float, price: int, fair: float) -> float:
	var v: Dictionary = g["v"]
	var c := float(g["mood"]) * (0.35 + 0.75 * fit) + 0.012 * Progress.skill_level("trade")
	c *= clampf(2.0 - float(price) / maxf(fair, 1.0), 0.1, 1.5)
	if price > float(v["purse"]) * 1.08:
		c *= clampf(1.4 - (price / float(v["purse"]) - 1.0) * 2.5, 0.0, 0.6)
	return clampf(c, 0.0, 0.95)

func _praise(id: String, g: Dictionary, ped: Ped, slot: int, off: float, what: String) -> void:
	var want := String(g["v"]["want"])
	var good: bool = {"sport": ["sport", "lux"], "family": ["family", "lux", "work"], "city": ["city", "work", "family"]}[what].has(want)
	var used: Dictionary = g.get("told", {})
	if used.has(what):
		g["mood"] = float(g["mood"]) - 0.08
	else:
		g["mood"] = clampf(float(g["mood"]) + (0.24 if good else -0.05), 0.0, 1.0)
	used[what] = true
	g["told"] = used
	ew.world.peds.show_bubble(ped, Lang.t("О, это важно!" if good else "Это мне не так интересно."))
	_offer(id, g, ped, slot, off)
