class_name CargoWorld
extends Node3D
## The trucks of the player's haulage company on the roads: each one is where its trip has it by now; near the player it
## drives in the real traffic, and what it loses there it comes later. Also the trips the player drives himself.

const COL := Color(1.0, 0.72, 0.35)
const HOLD := 4.0                  # seconds to load when one drives oneself
const BONUS := 1.35

var world: GameWorld
var live := {}                     # truck id -> the car in the traffic
var run := {}                      # the player's own trip: {u, o, v, stage, hold, hp, km, last, off}
var mark: MeshInstance3D
var _gone := {}
var _t := 0.0
var _mat: StandardMaterial3D

func setup(w: GameWorld) -> void:
	world = w
	Haul.gen()
	Haul.paint()
	mark = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 1.0
	c.cap_top = false
	c.cap_bottom = false
	mark.mesh = c
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.albedo_color = Color(COL.r, COL.g, COL.b, 0.32)
	mark.material_override = _mat
	mark.visible = false
	add_child(mark)

func _physics_process(delta: float) -> void:
	if world == null or not world.ready_done or not Haul.founded():
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		Haul.advance()
		refresh()
	if not run.is_empty():
		_drive(delta)

# ------------------------------------------------------------------ the trucks of the drivers
func refresh() -> void:
	var tm := world.traffic
	var cam := get_viewport().get_camera_3d()
	var n := Haul.now()
	var seen := {}
	for u: Dictionary in Haul.trucks():
		var id := int(u["id"])
		seen[id] = true
		var tr: Dictionary = u["trip"]
		var on: bool = not tr.is_empty() and String(tr["ph"]) in ["go", "ride"] and String(tr["a"]) != String(tr["b"])
		var w := Haul.way(tr["a"], tr["b"]) if on else {}
		if w.is_empty() or (w["edges"] as Array).is_empty():
			_let_go(id)
			continue
		var all := maxf(float(tr["dur"]), 0.1)
		if live.has(id):
			var c: Dictionary = live[id]
			if not _alive(c) or c["plan"] != w:
				_let_go(id)
				_gone[id] = n + 20.0
				continue
			# it is where the traffic lets it be: the trip gets longer or shorter
			var at := (w["tt"] as PackedFloat32Array)[int(c["k"])] + float(c["s"]) / Haul.V
			tr["t0"] = n - clampf(at / float(w["time"]), 0.0, 0.999) * all
			if float(c["stuck"]) > 45.0 and not world.streets._seen(cam, (c["v"] as Vehicle).global_position):
				tm._remove(tm.cars.find(c), true)
				live.erase(id)
				_gone[id] = n + 25.0
			continue
		if tm.closed or n < float(_gone.get(id, 0.0)):
			continue
		var q := Haul.at_time(w, (n - float(tr["t0"])) / all * float(w["time"]))
		if int(q[0]) == (w["edges"] as Array).size() - 1 and float(q[1]) > float(w["halt"][q[0]]) - 12.0:
			continue
		var co := Haul.co()
		var c2 := world.streets.place_car(w, int(q[0]), float(q[1]), cam, String(Haul.TYPES[u["t"]]["model"]), Color(String(co["body"])), Color(String(co["line"])))
		if not c2.is_empty():
			c2["load"] = id
			dress(c2["v"], String(co["name"]))
			live[id] = c2
	for id2: int in live.keys():
		if not seen.has(id2):
			_let_go(id2)

func _alive(c: Dictionary) -> bool:
	return is_instance_valid(c["v"]) and c.has("plan") and (c["v"] as Vehicle).mode == Vehicle.Mode.TRAFFIC and world.traffic.cars.has(c)

## from now on an ordinary lorry
func _let_go(id: int) -> void:
	if not live.has(id):
		return
	var c: Dictionary = live[id]
	live.erase(id)
	c.erase("load")
	if _alive(c):
		world.traffic.drop_plan(c)

## it is there (called by the traffic)
func on_stop(c: Dictionary) -> void:
	var u := Haul.truck(int(c["load"]))
	live.erase(int(c["load"]))
	c.erase("load")
	world.traffic.drop_plan(c)
	if u.is_empty() or (u["trip"] as Dictionary).is_empty():
		return
	u["trip"]["t0"] = Haul.now() - float(u["trip"]["dur"])
	Haul.advance()

## the name of the company on both sides
static func dress(v: Vehicle, nm: String) -> void:
	var sz: Vector3 = v.data["size"]
	var kt := BuildKit.new(Transform3D(), null)
	var y := sz.y * 0.62
	for sd: float in [-1.0, 1.0]:
		match String(v.spec.get("bed", "")):
			"tank": kt.text(nm, Vector3(sd * 1.2, 2.0, 1.2), 0.42, v.color1, sd * PI * 0.5, 110.0)
			"flat": kt.text(nm, Vector3(sd * (sz.x * 0.5 + 0.05), 1.2, 1.0), 0.26, v.color2, sd * PI * 0.5, 80.0)
			_: kt.text(nm, Vector3(sd * (sz.x * 0.5 + 0.04), y, sz.z * 0.12), 0.5 if sz.z > 6.0 else 0.28, v.color1 if sz.z > 6.0 else v.color2, sd * PI * 0.5, 110.0, false, sz.z * 0.55)
	v.add_child(kt.finish())

## where a truck is now (Vector3.INF: it stands inside somewhere)
func where(u: Dictionary) -> Vector3:
	var id := int(u["id"])
	if not run.is_empty() and int(run["u"]) == id and is_instance_valid(run["v"]):
		return (run["v"] as Vehicle).global_position
	if live.has(id) and _alive(live[id]):
		return (live[id]["v"] as Vehicle).global_position
	var tr: Dictionary = u["trip"]
	if tr.is_empty():
		return Haul.kerb(u["place"])
	if String(tr["ph"]) in ["go", "ride"] and String(tr["a"]) != String(tr["b"]):
		var w := Haul.way(tr["a"], tr["b"])
		var p := Haul.point(w, (Haul.now() - float(tr["t0"])) / maxf(float(tr["dur"]), 0.1) * float(w["time"])) if not w.is_empty() else Vector3.INF
		if p != Vector3.INF:
			return p
	return Haul.kerb(tr["o"]["a"] if String(tr["ph"]) in ["go", "load"] else tr["o"]["b"])

# ------------------------------------------------------------------ driving oneself
## the truck comes to the player's street, he takes the order over himself
func start(uid: int, oid: int) -> String:
	var u := Haul.truck(uid)
	var o := Haul.offer(oid)
	var from_queue := false
	if o.is_empty():
		o = Haul._find(Haul.st()["queue"], oid)
		from_queue = true
	if not run.is_empty():
		return "Вы уже везёте груз."
	if o.is_empty():
		return "Этот заказ уже забрали."
	if u.is_empty() or not Haul.idle(u):
		return "Грузовик в рейсе."
	if float(u["cond"]) < 15.0:
		return "Нужен ремонт."
	if not Haul.can(u, o):
		return "Этот груз сюда не поместится."
	if world.missions.active != null or world.jobs.job != "" or world.activities.job != "" or world.activities._race_running or world.race.ev != null or world.life.fun.busy() or world.interactions.busy():
		return "Сначала закончите то, чем заняты."
	if world.player.train_car != null or world.player.dead or Law.jailed():
		return "Сейчас это невозможно."
	var here := world.map_pos()
	if Isles.land(here) != "" or not world.spawner.road_here(here):
		return "Грузовики ездят только по дорогам Сан-Мирадо. Вернитесь на большую землю."
	if world.traffic.closed:
		return "Улицы перекрыты: идёт гонка."
	var v := _own_near(uid)
	if v == null:
		var sp := world.spawner.road_spot(here)
		v = world.spawner.spawn(String(Haul.TYPES[u["t"]]["model"]), sp[0], sp[1], Vehicle.Mode.PARKED, Color(String(Haul.co()["body"])), Color(String(Haul.co()["line"])))
		dress(v, String(Haul.co()["name"]))
		v.set_meta("haul", uid)
	v.set_meta("mission", "haul")
	(Haul.st()["queue"] if from_queue else Haul.st()["offers"]).erase(o)
	run = {"u": uid, "o": o, "v": v, "stage": "load", "hold": 0.0, "hp": v.health, "km": 0.0, "last": v.global_position, "off": 0.0}
	Haul.rev += 1
	world.hud.notify("Ваш грузовик ждёт у дороги. Садитесь за руль: груз «%s», %.1f т." % [Lang.t(String(Haul.GOODS[o["g"]][0])), float(o["t"])], 6.0, COL)
	return ""

## the truck of the last trip still stands here
func _own_near(uid: int) -> Vehicle:
	for n: Node in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v != null and int(v.get_meta("haul", -1)) == uid and not v.is_queued_for_deletion() and v.health > 0.0 and v.global_position.distance_to(world.map_pos()) < 120.0:
			return v
	return null

func _drive(delta: float) -> void:
	var o: Dictionary = run["o"]
	var pl := world.player
	if not is_instance_valid(run["v"]) or (run["v"] as Vehicle).is_queued_for_deletion() or (run["v"] as Vehicle).health <= 0.0:
		_fail("Грузовик разбит, груз пропал.", true)
		return
	var v: Vehicle = run["v"]
	if pl.dead or Law.jailed():
		_fail("Заказ сорван.", false)
		return
	var far := v.global_position.distance_to(world.map_pos())
	run["off"] = float(run["off"]) + delta if far > 160.0 else 0.0
	if float(run["off"]) > 40.0:
		_fail("Вы бросили грузовик, заказ сорван.", false)
		return
	var step := v.global_position.distance_to(run["last"])
	run["last"] = v.global_position
	if step < 20.0:
		run["km"] = float(run["km"]) + step / 1000.0
	var load_: bool = String(run["stage"]) == "load"
	var to := Haul.kerb(o["a"] if load_ else o["b"])
	mark.visible = true
	mark.scale = Vector3(6.0, 5.0, 6.0)
	mark.global_position = to + Vector3(0, 2.2, 0)
	var d := Vector2(v.global_position.x - to.x, v.global_position.z - to.z).length()
	var left := maxi(int(float(o["till"]) - Haul.now()), 0)
	var nm := Haul.place_name(o["a"] if load_ else o["b"])
	var text := ("Погрузка: %s" if load_ else "Везите груз: %s") % nm
	if pl.vehicle != v:
		text = "Сядьте в свой грузовик"
		to = v.global_position
	elif d < 15.0:
		if v.linear_velocity.length() > 1.5:
			text = "Остановитесь: %s" % Lang.t("погрузка" if load_ else "разгрузка")
		else:
			run["hold"] = float(run["hold"]) + delta
			text = "%s %d%%" % [Lang.t("Погрузка…" if load_ else "Разгрузка…"), mini(int(float(run["hold"]) / HOLD * 100.0), 100)]
	else:
		run["hold"] = 0.0
	world.hud.set_objective("%s  ⏱ %d:%02d" % [text, left / 60, left % 60] if left < 5400 else text, to)
	if float(run["hold"]) < HOLD:
		return
	run["hold"] = 0.0
	Audio.play("pickup", -4.0)
	if load_:
		run["stage"] = "ride"
		run["hp"] = v.health
		world.hud.notify("Груз на борту. Везите аккуратно!", 4.0, COL)
		return
	var care := clampf(1.0 - (float(run["hp"]) - v.health) / v.max_health * 2.0, 0.3, 1.0)
	var u := Haul.truck(int(run["u"]))
	var late := Haul.now() > float(o["till"]) + 5.0
	u["place"] = o["b"]
	u["free"] = Haul.now()
	var got := Haul.delivered(u, o, float(run["km"]), Haul.now(), care, BONUS)
	var text2 := "Доставлено! +$%s, груз цел на %d %%" % [Life.fmt(got), int(care * 100.0)]
	if String(o.get("to", "")) == "store":
		text2 = "Товар на вашем складе."
	_done()
	Progress.count("cargo_me")
	Progress.add_xp(60, "work")
	world.hud.big_message(text2 + (" " + Lang.t("Опоздание: −40 %") if late else ""), COL, 4.0)

func _done() -> void:
	if is_instance_valid(run.get("v")):
		(run["v"] as Vehicle).remove_meta("mission")
	run = {}
	mark.visible = false
	world.hud.set_objective("")
	Haul.rev += 1

func _fail(text: String, wrecked: bool) -> void:
	var u := Haul.truck(int(run["u"]))
	if not u.is_empty():
		if wrecked:
			u["cond"] = maxf(float(u["cond"]) - 55.0, 0.0)
		u["place"] = Haul.home()
		u["free"] = Haul.now()
	Haul.co()["rep"] = maxf(float(Haul.co()["rep"]) - 3.0, 3.0)
	_done()
	world.hud.notify(text, 5.0, Color(1.0, 0.55, 0.45))

## the player gives it up; goods of his own go back to the queue
func give_up() -> void:
	if run.is_empty():
		return
	var o: Dictionary = run["o"]
	if String(o["own"]) == "trade":
		(Haul.st()["queue"] as Array).append(o)
	elif String(run["stage"]) == "load":
		(Haul.st()["offers"] as Array).append(o)
	var u := Haul.truck(int(run["u"]))
	if String(run["stage"]) != "load" and String(o["own"]) != "trade":
		Haul.co()["rep"] = maxf(float(Haul.co()["rep"]) - 3.0, 3.0)
	if not u.is_empty():
		u["place"] = Haul.home()
		u["free"] = Haul.now()
	_done()
	world.hud.notify("Вы отказались от рейса. Грузовик заберёт водитель.", 4.0, COL)
