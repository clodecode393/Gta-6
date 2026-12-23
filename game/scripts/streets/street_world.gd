class_name StreetWorld
extends Node3D
## The buses in the streets: each one is where the timetable has it; near the player it drives in the real traffic (lights,
## queues, stops), and what it loses there it stays behind. Also the stop signs, the chargers and the ordered robotaxi.

const COL := Color(0.65, 1.0, 0.8)
const SIGN := 5.0                 # metres from the middle of the street to the sign

var world: GameWorld
var clock := 0.0                  # seconds
var list: Array = []              # Transit.running()
var live := {}                    # key -> the car in the traffic
var late := {}                    # key -> seconds behind the timetable
var ride: StreetRide = null
var cab := {}                     # {c, to, paid, dest, t, arrived}
var signs: Array = []             # [stop, pos, label]
var _rev := -1
var _t := 0.0
var _gone := {}                   # key -> until when it is not put back
var _chargers: Node3D
var _plugs := -1
var _hold := 0.0

func setup(w: GameWorld) -> void:
	world = w
	clock = Game.day * Game.DAY_LENGTH_SEC + Game.time_hours * Game.DAY_LENGTH_SEC / 24.0
	Transit.gen()
	for i in Transit.STOPS.size():
		if Transit.stop_edge(i) >= 0:
			_stop_signs(i)
	_refresh_list()
	world.life.add_point("charger", _charger_pos(0), 4.5, _charge_text, _charge, func() -> bool: return world.player.vehicle != null and bool(world.player.vehicle.spec.get("ev", false)))
	(world.life.points.back() as Dictionary)["car"] = true

func _refresh_list() -> void:
	_rev = Transit.rev
	list = Transit.running().filter(func(q: Dictionary) -> bool: return not Transit.way(q["stops"]).is_empty())
	var keys := list.map(func(q: Dictionary) -> String: return String(q["key"]))
	for k: String in live.keys():
		if not k in keys:
			world.traffic.drop_plan(live[k])
			live.erase(k)
	for k2: String in late.keys():
		if not k2 in keys:
			late.erase(k2)
	# people wait on the side the lines come from
	for q2: Dictionary in list:
		var w := Transit.way(q2["stops"])
		for k3: int in w["at"]:
			var e: int = w["edges"][k3]
			if not world.streamer.bus_stops.has(e):
				var from: int = w["from"][k3]
				world.streamer.bus_stops[e] = [Transit.stop_pos(int(w["at"][k3]), from), 1.0 if int(world.gen.edges[e]["a"]) == from else -1.0]
	for s: Array in signs:
		_write(s)
	if _plugs != (Transit.plugs() if Transit.founded() else 0):
		_build_chargers()

# ------------------------------------------------------------------ stops
func _stop_signs(i: int) -> void:
	var g := world.gen
	var e := Transit.stop_edge(i)
	var ed: Dictionary = g.edges[e]
	var k := BuildKit.new(Transform3D(), null)
	for from: int in [ed["a"], ed["b"]]:
		var dir := g.edge_dir(e, from)
		var p := Transit.stop_pos(i, from) + dir * SIGN - Vector3(-dir.z, 0, dir.x) * 0.9
		p.y = maxf(p.y - 0.05, g.height_at(p.x, p.z))
		k.cyl(p, p + Vector3(0, 2.9, 0), 0.05, Color(0.25, 0.27, 0.3))
		var yaw := atan2(dir.x, dir.z)
		k.box_t(Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 2.75, 0)), Vector3(0.95, 0.75, 0.07), Color(0.05, 0.42, 0.3))
		k.box_t(Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 1.45, 0)), Vector3(0.5, 0.7, 0.05), Color(0.95, 0.95, 0.93))
		for back: float in [0.0, PI]:
			var o := Basis(Vector3.UP, yaw + back) * Vector3(0, 0, 0.05)
			var l := k.text("", p + Vector3(0, 2.86, 0) + o, 0.2, Color.WHITE, yaw + back, 70.0, false, 0.9)
			k.text(Lang.t(Transit.stop_name(i)), p + Vector3(0, 2.52, 0) + o, 0.12, Color(0.9, 1.0, 0.95), yaw + back, 45.0, false, 0.88)
			signs.append([i, p, l, from])
	add_child(k.finish(260.0))

func _write(s: Array) -> void:
	var nos := []
	for q: Dictionary in list:
		var w := Transit.way(q["stops"])
		for k: int in w["at"]:
			if int(w["at"][k]) == int(s[0]) and int(w["from"][k]) == int(s[3]) and not String(q["no"]) in nos:
				nos.append(String(q["no"]))
	BuildKit.write(s[2], "BUS " + " • ".join(nos) if not nos.is_empty() else "BUS", 0.2, 0.9)

## the stop whose sign is here, −1: none
func stop_at(p: Vector3, r := 3.0) -> int:
	for s: Array in signs:
		if (s[1] as Vector3).distance_squared_to(p) < r * r:
			return int(s[0])
	return -1

## the next buses at a stop: [{q, in}]
func departures(stop: int) -> Array:
	var out := []
	for q: Dictionary in list:
		var w := Transit.way(q["stops"])
		var at := Transit.stop_time(w, stop)
		if at >= 0.0:
			out.append({"q": q, "in": fposmod(at - now_of(q, w), float(w["time"]))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["in"]) < float(b["in"]))
	return out

## the time of a bus in its round
func now_of(q: Dictionary, w: Dictionary) -> float:
	return clock + float(w["time"]) * int(q["i"]) / maxf(int(q["n"]), 1.0) - float(late.get(q["key"], 0.0))

# ------------------------------------------------------------------ the buses
func _physics_process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	clock += delta
	_hold = maxf(_hold - delta, 0.0)
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		refresh()
	if not cab.is_empty():
		_cab_tick(delta)

func refresh() -> void:
	if _rev != Transit.rev:
		_refresh_list()
	var tm := world.traffic
	var cam := get_viewport().get_camera_3d()
	for q: Dictionary in list:
		var key: String = q["key"]
		var w := Transit.way(q["stops"])
		if live.has(key):
			var c: Dictionary = live[key]
			if not _alive(c):
				live.erase(key)
				_gone[key] = clock + 25.0
				continue
			var t := Transit.time_of(w, int(c["k"]), float(c["s"]))
			if float(c.get("wait", 0.0)) > 0.0:
				t += Transit.DWELL - float(c["wait"])
			var plan_t := clock + float(w["time"]) * int(q["i"]) / maxf(int(q["n"]), 1.0)
			late[key] = fposmod(plan_t - t + float(w["time"]) * 0.5, float(w["time"])) - float(w["time"]) * 0.5
			# hopelessly stuck (and nobody rides in it, nobody looks): on by the timetable
			if float(c["stuck"]) > 45.0 and not aboard(key) and not _seen(cam, (c["v"] as Vehicle).global_position):
				tm._remove(tm.cars.find(c), true)
				live.erase(key)
				_gone[key] = clock + 20.0
			continue
		late[key] = move_toward(float(late.get(key, 0.0)), 0.0, 0.03)
		if tm.closed or clock < float(_gone.get(key, 0.0)):
			continue
		var at := Transit.place(w, now_of(q, w))
		_put(q, w, int(at[0]), float(at[1]), cam)

func _alive(c: Dictionary) -> bool:
	return is_instance_valid(c["v"]) and c.has("plan") and (c["v"] as Vehicle).mode == Vehicle.Mode.TRAFFIC and world.traffic.cars.has(c)

func _seen(cam: Camera3D, p: Vector3) -> bool:
	if cam == null:
		return false
	var to := p - cam.global_position
	return to.length() < 170.0 and to.normalized().dot(-cam.global_basis.z) > 0.3

func _put(q: Dictionary, w: Dictionary, k: int, s: float, cam: Camera3D) -> void:
	var c := place_car(w, k, s, cam, q["model"], q["c1"], q["c2"])
	if c.is_empty():
		return
	c["key"] = q["key"]
	_dress(c["v"], String(q["no"]), String(q["name"]))
	live[q["key"]] = c

## one more car in the traffic that follows a plan, if there is room and nobody sees it appear; {} otherwise
func place_car(w: Dictionary, k: int, s: float, cam: Camera3D, model: String, c1: Color, c2: Color) -> Dictionary:
	var tm := world.traffic
	var g := world.gen
	var e: int = w["edges"][k]
	var from: int = w["from"][k]
	var ed: Dictionary = g.edges[e]
	var L := float(ed["len"])
	var r0 := g.node_radius(from) + 1.0
	var r1 := L - g.node_radius(g.edge_other(e, from)) - 3.0
	if r1 <= r0 or not g.live_edge(e):
		return {}
	s = clampf(s, r0, r1)
	var lane := int(ed["lanes"]) - 1
	var p := tm._pos_on(e, from, lane, s)
	var d := p.distance_to(tm.center)
	if d > tm.radius() + 20.0 or d < 30.0 or _seen(cam, p):
		return {}
	for o: Dictionary in tm.lanes.get(tm._key(e, from), []):
		if int(o["lane"]) == lane and absf(float(o["s"]) - s) < 16.0:
			return {}
	for ob: Array in tm.dyn_obstacles:
		if (ob[0] as Vector3).distance_squared_to(p) < 120.0:
			return {}
	var c := tm._spawn(e, from, lane, s, model)
	c["plan"] = w
	c["k"] = k
	c["done"] = s > float((w.get("halt", {}) as Dictionary).get(k, L * 0.5)) + 2.0
	c["wait"] = 0.0
	c["pers"] = 1.05
	if not c.has("bus"):
		c["bus"] = {"e": -1, "wait": 0.0}
	var v: Vehicle = c["v"]
	v.color1 = c1
	v.color2 = c2
	v._apply_paint()
	return c

## the number of the line on the front, on the side and on the back
func _dress(v: Vehicle, no: String, nm: String) -> void:
	var sz: Vector3 = v.data["size"]
	var kt := BuildKit.new(Transform3D(), null)
	kt.box(Vector3(-0.62, sz.y - 0.42, -sz.z * 0.5 - 0.05), Vector3(0.62, sz.y - 0.1, -sz.z * 0.5 + 0.02), Color(0.03, 0.03, 0.04), false)
	kt.text(no, Vector3(0, sz.y - 0.26, -sz.z * 0.5 - 0.06), 0.27, Color(1.0, 0.75, 0.2), PI, 90.0, true)
	kt.text(no, Vector3(sz.x * 0.5 + 0.03, sz.y - 0.28, -sz.z * 0.5 + 1.0), 0.26, Color.WHITE, PI * 0.5, 60.0)
	kt.text(no, Vector3(0, sz.y - 0.28, sz.z * 0.5 + 0.03), 0.26, Color.WHITE, 0.0, 60.0)
	if nm != "":
		for sd: float in [-1.0, 1.0]:
			kt.text(nm, Vector3(sd * (sz.x * 0.5 + 0.03), 0.95, 0.4), 0.3, v.color2, sd * PI * 0.5, 80.0)
	v.add_child(kt.finish())

func aboard(key: String) -> bool:
	return ride != null and String(ride.c.get("key", "")) == key

# ------------------------------------------------------------------ called by the traffic
func on_stop(c: Dictionary, stop: int) -> void:
	if c.has("mybus"):
		return
	if c.has("load"):
		world.cargo.on_stop(c)
		return
	_hold = 14.0
	if stop < 0:
		if not cab.is_empty() and cab["c"] == c:
			_cab_there()
		return
	if ride != null and ride.c == c:
		ride.at_stop(stop)
	if world.life != null and world.life.city != null:
		(world.life.city as CityLife).bus_at_stop(c["v"], Transit.stop_pos(stop, int(c["from"])))

## he runs for it: the driver waits a little; an ordered car waits for its passenger
func holds(c: Dictionary) -> bool:
	if c.has("mybus"):
		return false
	if c.has("load"):
		return false
	if not cab.is_empty() and cab["c"] == c:
		return true
	if ride != null:
		return ride.c == c and ride.busy()
	return _hold > 0.0 and world.player.vehicle == null and world.player.global_position.distance_to((c["v"] as Vehicle).global_position) < 11.0

# ------------------------------------------------------------------ what one can do in the street
func prompt(p: Vector3) -> Dictionary:
	if world.interactions.busy() or world.player.train_car != null:
		return {}
	if not cab.is_empty() and bool(cab["arrived"]) and _near(cab["c"], p) < 2.2:
		return {"text": "Сесть в роботакси", "action": "life", "cb": board_cab}
	for key: String in live:
		var c: Dictionary = live[key]
		if _alive(c) and float(c.get("wait", 0.0)) > 0.0 and not bool(c["done"]) and _near(c, p) < 2.4:
			var q := _of(key)
			var f := bus_fare(q)
			return {"text": "Сесть в автобус %s: бесплатно, он ваш" % q["no"] if f == 0 else "Сесть в автобус %s: $%d" % [q["no"], f], "action": "life", "cb": board_bus.bind(key)}
	var s := stop_at(p)
	if s >= 0:
		return {"text": "Расписание: остановка «%s»" % Lang.t(Transit.stop_name(s)), "action": "life", "cb": board_menu.bind(s)}
	return {}

func _of(key: String) -> Dictionary:
	for q: Dictionary in list:
		if String(q["key"]) == key:
			return q
	return {}

func _near(c: Dictionary, p: Vector3) -> float:
	var v: Vehicle = c["v"]
	var l := v.global_transform.affine_inverse() * p
	var sz: Vector3 = v.data["size"]
	return Vector2(maxf(absf(l.x) - sz.x * 0.5, 0.0), maxf(absf(l.z) - sz.z * 0.5, 0.0)).length() + (0.0 if absf(l.y) < 3.0 else 10.0)

static func bus_fare(q: Dictionary) -> int:
	return 0 if int(q["own"]) >= 0 else Transit.CITY_FARE

static func in_min(s: float) -> String:
	return Lang.t("через %d мин") % maxi(roundi(s / 2.0), 1)

func board_menu(stop: int) -> void:
	var items := []
	for d: Dictionary in departures(stop).slice(0, 6):
		var q: Dictionary = d["q"]
		var l: Array = q["stops"]
		var i := l.map(func(x: Variant) -> int: return int(x)).find(stop)
		items.append({"text": "№ %s до «%s» — %s" % [q["no"], Lang.t(Transit.stop_name(int(l[(i + 1) % l.size()]))), in_min(float(d["in"]))], "act": func() -> void:
			world.hud.close_menu()
			wait_for(stop, d)})
	if items.is_empty():
		items.append({"text": "Здесь пока не ходит ни один автобус", "act": func() -> void: world.hud.close_menu()})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Остановка «%s»" % Lang.t(Transit.stop_name(stop)), items)

## time passes until the bus is nearly there
func wait_for(stop: int, d: Dictionary) -> void:
	if world.interactions.busy() or world.player.train_car != null:
		return
	if Game.wanted > 0:
		world.hud.notify("Сейчас не до ожидания: вас ищет полиция!", 3.0)
		return
	var q: Dictionary = d["q"]
	var w := Transit.way(q["stops"])
	var left := fposmod(Transit.stop_time(w, stop) - now_of(q, w), float(w["time"]))
	if left < 14.0:
		world.hud.notify("Автобус уже подъезжает.", 3.0, COL)
		return
	world.interactions.set_busy(true)
	await world.hud.fade(1.0, 0.35)
	# all the buses go on, only not in front of his eyes
	for key: String in live.keys():
		var c: Dictionary = live[key]
		if _alive(c):
			world.traffic._remove(world.traffic.cars.find(c), true)
	live.clear()
	_gone.clear()
	clock += left - 11.0
	Game.skip_hours((left - 11.0) * 24.0 / Game.DAY_LENGTH_SEC)
	# he sees it coming down the street
	var at := Transit.place(w, now_of(q, w))
	_put(q, w, int(at[0]), float(at[1]), null)
	# from the side of the street where it stops
	for k: int in w["at"]:
		if int(w["at"][k]) == stop:
			var from: int = w["from"][k]
			var dir := world.gen.edge_dir(int(w["edges"][k]), from)
			var p := Transit.stop_pos(stop, from) + dir * (SIGN - 1.5)
			if world.player.global_position.distance_to(p) > 6.0 and world.player.vehicle == null:
				world.teleport(p + Vector3(0, 0.3, 0), atan2(dir.x, dir.z))
	await world.hud.fade(0.0, 0.35)
	world.interactions.set_busy(false)

func board_bus(key: String) -> void:
	if ride != null or not live.has(key) or not _alive(live[key]) or world.player.vehicle != null or world.player.train_car != null:
		return
	var q := _of(key)
	var f := bus_fare(q)
	if f > 0 and Game.charge(f, "Автобус") > 0:
		world.hud.notify("Водитель: «Без билета не повезу!»", 3.0)
		return
	ride = StreetRide.new()
	add_child(ride)
	ride.begin(self, live[key], q)

# ------------------------------------------------------------------ the robotaxi
## orders one to the player's street; it takes him to `dest`
func call_cab(dest: Vector3) -> String:
	if ride != null or world.player.train_car != null or world.interactions.busy():
		return "Сейчас это невозможно."
	if not cab.is_empty():
		return "Ваше роботакси уже едет."
	var here := world.map_pos()
	if not Isles.same_land(here, dest) or not world.spawner.road_here(here):
		return "Роботакси ездят только по дорогам этого острова."
	var a := _spot(here)
	var b := _spot(dest)
	if a.is_empty() or b.is_empty():
		return "Рядом нет подходящей улицы."
	var tm := world.traffic
	if tm.closed:
		return "Улицы перекрыты: идёт гонка."
	# from a street some way off, out of sight
	var best := {}
	var bd := 1e12
	for e: int in world.gen.edges_here(here):
		var ed: Dictionary = world.gen.edges[e]
		if not world.gen.live_edge(e) or bool(ed.get("tunnel", false)) or float(ed["len"]) < 45.0:
			continue
		var m := (world.gen.nodes[ed["a"]] + world.gen.nodes[ed["b"]]) * 0.5
		var d := m.distance_to(here)
		if d < 90.0 or d > tm.radius():
			continue
		var pl := _plan_from(e, int(ed["a"]), a)
		var pl2 := _plan_from(e, int(ed["b"]), a)
		for x: Dictionary in [pl, pl2]:
			if not x.is_empty():
				var cost := float(x["len"]) + (300.0 if _seen(get_viewport().get_camera_3d(), m) else 0.0)
				if cost < bd:
					bd = cost
					best = x
	if best.is_empty():
		return "Свободных машин рядом нет."
	var model := "tesla_m3"
	var own := Transit.founded() and not Transit.robos().is_empty()
	if own:
		model = String((Transit.robos()[randi() % Transit.robos().size()] as Dictionary)["m"])
	var c := tm._spawn(int(best["edges"][0]), int(best["from"][0]), int(world.gen.edges[int(best["edges"][0])]["lanes"]) - 1, float(world.gen.edges[int(best["edges"][0])]["len"]) * 0.45, model)
	_follow(c, best)
	var v: Vehicle = c["v"]
	v.color1 = Color(String(Transit.co()["body"])) if own else Color(0.93, 0.95, 0.96)
	v.color2 = Color(0.1, 0.1, 0.12)
	v._apply_paint()
	_sensor(v, String(Transit.co()["name"]) if own else "ROBO")
	cab = {"c": c, "dest": dest, "to": b, "own": own, "arrived": false, "t": 0.0, "from": here}
	world.hud.notify("Роботакси выехало: будет через минуту. Ждите на улице.", 5.0, COL)
	return ""

func _follow(c: Dictionary, plan: Dictionary) -> void:
	c["plan"] = plan
	c["k"] = 0
	c["done"] = false
	c["wait"] = 0.0
	c["bus"] = {"e": -1, "wait": 0.0}
	c["pers"] = 1.15
	c.erase("next")

func _sensor(v: Vehicle, text: String) -> void:
	var sz: Vector3 = v.data["size"]
	var y := float(v.data["center_y"]) + sz.y * 0.5
	var k := BuildKit.new(Transform3D(), null)
	k.box(Vector3(-0.42, y - 0.02, -0.18), Vector3(0.42, y + 0.1, 0.2), Color(0.12, 0.13, 0.15), false)
	k.cyl(Vector3(0, y + 0.1, 0), Vector3(0, y + 0.3, 0), 0.13, Color(0.08, 0.08, 0.1))
	k.glow(Vector3(-0.4, y + 0.02, -0.2), Vector3(0.4, y + 0.07, -0.17), Color(0.2, 1.0, 0.7))
	for sd: float in [-1.0, 1.0]:
		k.text(text, Vector3(sd * (sz.x * 0.5 + 0.02), 0.62, 0.0), 0.14, Color(0.1, 0.5, 0.4), sd * PI * 0.5, 40.0)
	v.add_child(k.finish())

## a place at the edge of a street: {e, t (0..1 from a), p}
func _spot(p: Vector3) -> Dictionary:
	var g := world.gen
	var bd := 1e12
	var out := {}
	for e: int in g.edges_here(p):
		var ed: Dictionary = g.edges[e]
		if not g.live_edge(e) or bool(ed.get("tunnel", false)) or int(ed["type"]) == WorldGen.RT.HIGHWAY or float(ed["len"]) < 40.0:
			continue
		var a := g.nodes[ed["a"]]
		var b := g.nodes[ed["b"]]
		var q := Geometry3D.get_closest_point_to_segment(p, a, b)
		var d := Vector2(q.x - p.x, q.z - p.z).length_squared()
		if d < bd:
			bd = d
			out = {"e": e, "t": Vector2(q.x - a.x, q.z - a.z).length() / maxf(float(ed["len"]), 1.0), "p": q}
	return out

## a way along the streets from (e, from) to a spot; it ends there
func _plan_from(e: int, from: int, spot: Dictionary) -> Dictionary:
	var g := world.gen
	var te := int(spot["e"])
	if te == e:
		return {}
	var cur := g.edge_other(e, from)
	var ted: Dictionary = g.edges[te]
	var la := Transit._go(cur, int(ted["a"]), from)
	var lb := Transit._go(cur, int(ted["b"]), from)
	var best := PackedInt64Array()
	var bd := 1e9
	for l: PackedInt64Array in [la, lb]:
		if l.is_empty():
			continue
		var far := g.edge_other(te, int(l[l.size() - 1]))
		if l.size() > 1 and int(l[l.size() - 2]) == far:
			continue        # (over the street itself: that is the way from the other side)
		var d := Transit._length(l)
		if d < bd:
			bd = d
			best = l
	if best.is_empty():
		return {}
	var es := [e]
	var fr := [from]
	for i in best.size() - 1:
		var x := Transit.edge_between(best[i], best[i + 1])
		if x < 0:
			return {}
		es.append(x)
		fr.append(int(best[i]))
	var enter := int(best[best.size() - 1])
	es.append(te)
	fr.append(enter)
	var L := float(ted["len"])
	var s := float(spot["t"]) * L if int(ted["a"]) == enter else (1.0 - float(spot["t"])) * L
	s = clampf(s, g.node_radius(enter) + 7.0, maxf(L - g.node_radius(g.edge_other(te, enter)) - 9.0, g.node_radius(enter) + 7.0))
	return {"edges": es, "from": fr, "at": {es.size() - 1: -1}, "halt": {es.size() - 1: s}, "round": false, "len": bd + s + float(g.edges[e]["len"]) * 0.5}

func _cab_tick(delta: float) -> void:
	var c: Dictionary = cab["c"]
	if not _alive(c):
		if ride == null or ride.c != c:
			cab = {}
			world.hud.notify("Заказ роботакси отменён: машина не доехала.", 4.0)
		return
	cab["t"] = float(cab["t"]) + delta
	if ride != null:
		return
	if bool(cab["arrived"]):
		if float(cab["t"]) > 90.0:
			cancel_cab("Роботакси не дождалось вас и уехало.")
	elif float(cab["t"]) > 100.0:
		# it is stuck somewhere: put it nearer, unseen
		cab["t"] = 40.0
		var last := (c["plan"]["edges"] as Array).size() - 1
		world.traffic.jump(c, last, maxf(float(c["plan"]["halt"][last]) - 6.0, 6.0))

func _cab_there() -> void:
	if ride != null and ride.c == cab["c"]:
		ride.at_stop(-1)
		return
	cab["arrived"] = true
	cab["t"] = 0.0
	(cab["c"]["v"] as Vehicle).honk()
	world.hud.notify("Роботакси ждёт вас у обочины.", 5.0, COL)

func cancel_cab(text := "Заказ отменён.") -> void:
	if cab.is_empty() or ride != null:
		return
	if _alive(cab["c"]):
		world.traffic.drop_plan(cab["c"])
	cab = {}
	world.hud.notify(text, 4.0, COL)

func cab_len() -> float:
	var c: Dictionary = cab["c"]
	var x := _plan_from(int(c["e"]), int(c["from"]), cab["to"])
	return float(x["len"]) if not x.is_empty() else 0.0

func board_cab() -> void:
	if cab.is_empty() or ride != null or not bool(cab["arrived"]) or world.player.vehicle != null or world.player.train_car != null:
		return
	if Game.wanted > 0:
		world.hud.notify("Роботакси: «Поездка в розыске невозможна».", 4.0)
		return
	var c: Dictionary = cab["c"]
	var plan := _plan_from(int(c["e"]), int(c["from"]), cab["to"])
	if plan.is_empty():
		cancel_cab("Метка на этой же улице: пройдите пешком.")
		return
	var cost := 0 if bool(cab["own"]) else Transit.robo_fare(float(plan["len"]))
	if cost > 0 and not Game.spend(cost, "Роботакси"):
		world.hud.notify("Нужно $%s." % Life.fmt(cost), 3.0)
		return
	_follow(c, plan)
	ride = StreetRide.new()
	add_child(ride)
	ride.begin(self, c, {})

func ride_over() -> void:
	ride = null
	if not cab.is_empty():
		if _alive(cab["c"]):
			world.traffic.drop_plan(cab["c"])
		cab = {}

# ------------------------------------------------------------------ the chargers of the depot
func _charger_pos(i: int) -> Vector3:
	for lot: Dictionary in world.gen.hub["lots"]:
		if String(lot["kind"]) == "bus_depot":
			var r: Rect2 = lot["rect"]
			return Vector3(r.position.x + 4.0 + (i % 6) * 4.6, float(lot["y"]) + 0.03, r.position.y + (3.0 if i < 6 else 6.0))
	return Vector3.INF

func _build_chargers() -> void:
	_plugs = Transit.plugs() if Transit.founded() else 0
	if is_instance_valid(_chargers):
		_chargers.queue_free()
	var k := BuildKit.new(Transform3D(), null)
	for i in maxi(_plugs, 1):
		var p := _charger_pos(i)
		if p == Vector3.INF:
			return
		k.box(p + Vector3(-0.4, 0, -0.25), p + Vector3(0.4, 2.0, 0.25), Color(0.93, 0.94, 0.95), false)
		k.glow(p + Vector3(-0.28, 1.25, 0.25), p + Vector3(0.28, 1.75, 0.27), Color(0.15, 0.85, 0.55))
		k.box(p + Vector3(-0.42, 2.0, -0.27), p + Vector3(0.42, 2.12, 0.27), Color(0.1, 0.6, 0.42), false)
		k.cyl(p + Vector3(0.44, 1.5, 0.1), p + Vector3(0.52, 0.5, 0.25), 0.03, Color(0.08, 0.08, 0.09))
	k.text("ЗАРЯДКА", _charger_pos(0) + Vector3(0, 2.35, 0.1), 0.28, Color(0.5, 1.0, 0.8), 0.0, 90.0, true)
	_chargers = k.finish(220.0)
	add_child(_chargers)

func _charge_cost() -> int:
	var v := world.player.vehicle
	return 0 if v == null or Transit.founded() else ceili((v.tank_l - v.fuel_l) * 0.6)

func _charge_text() -> String:
	var v := world.player.vehicle
	if v == null or v.tank_l - v.fuel_l < 0.5:
		return "Батарея заряжена"
	return "Зарядить электромобиль: $%d" % _charge_cost()

func _charge() -> void:
	var v := world.player.vehicle
	if v == null or v.tank_l - v.fuel_l < 0.5 or absf(v.speed) > 2.0:
		return
	var c := _charge_cost()
	if c > 0 and not Game.spend(c, "Зарядка"):
		world.hud.notify("Нужно $%s." % Life.fmt(c), 3.0)
		return
	v.refuel_full()
	Audio.play("ui_click", -4.0)
	world.hud.notify("Электромобиль заряжен полностью.", 3.0, COL)
