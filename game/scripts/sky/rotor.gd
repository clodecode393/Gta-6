class_name Rotor
extends RefCounted
## The player's own helicopter company in numbers: helicopters, landing pads (at the airports, on roofs, on private
## islands), regular lines, sightseeing, private flights and duty for the rescue service. Where a helicopter is at the
## moment follows from the clock alone, so nothing about it has to be saved.

const START := 220000
const OFFICE := 1400                # a day
const MAX_UNITS := 8
const OPEN := 8.0
const SHUT := 21.0
const DWELL := 0.42                 # hours on the pad between two flights
const NAMES := ["Стрекоза", "Небо Мирадо", "Ротор", "Колибри Эйр", "Вертикаль", "Южный Ветер"]
const ORDER := ["kolibri", "h145", "aw139"]
## seats sold, dollars an hour in the air, cruise m/s, pilots, what the city pays a day for rescue duty, private flight
const TYPES := {
	"kolibri": {"seats": 3, "hour": 260.0, "v": 56.0, "crew": 1, "duty": 0, "vip": 900, "text": "Лёгкий и дешёвый: экскурсии и короткие линии"},
	"h145": {"seats": 8, "hour": 720.0, "v": 66.0, "crew": 2, "duty": 31000, "vip": 2300, "text": "Два двигателя и лебёдка: годится и спасателям"},
	"aw139": {"seats": 12, "hour": 1150.0, "v": 76.0, "crew": 2, "duty": 47000, "vip": 3600, "text": "Быстрый и просторный: дальние линии на острова"},
}
const WORK := {"line": "Линия", "tour": "Экскурсии", "vip": "Частные перелёты", "duty": "Спасательное дежурство"}
## roofs one can rent: [name, the middle of the building, dollars at once, dollars a day]
const ROOFS := {
	"r_mer": ["Небоскрёб «Меридиан»", Vector2(-61, -517), 65000, 900],
	"r_atl": ["Небоскрёб «Атлас»", Vector2(300, -394), 55000, 800],
	"r_ori": ["Небоскрёб «Орион»", Vector2(-394, 85), 60000, 850],
	"r_hor": ["Небоскрёб «Горизонт»", Vector2(155, 394), 60000, 850],
	"r_pol": ["Небоскрёб «Полярис», Аврора", Vector2(-2580, 10740), 80000, 1100],
	"r_nor": ["Небоскрёб «Северный», Аврора", Vector2(-2075, 10860), 60000, 850],
}

static var _pads := {}              # id -> {name, pos, yaw, kind, pull}
static var _own := 0                # what the pads on the player's islands were like when the list was made
static var _paths := {}
static var _tops: Array = []

# ------------------------------------------------------------------ the record
static func st() -> Dictionary:
	return Wings.st().get("heli", {})

static func founded() -> bool:
	return Game.life.has("sky") and not st().is_empty()

static func units() -> Array:
	return st().get("units", [])

static func unit(id: int) -> Dictionary:
	for u: Dictionary in units():
		if int(u["id"]) == id:
			return u
	return {}

static func found(nm: String) -> String:
	if founded():
		return "Компания уже есть."
	var t := nm.strip_edges().left(18)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(START, "Вертолётная компания «%s»" % t):
		return "Нужно $%s." % Life.fmt(START)
	Wings.st()["heli"] = {"name": t, "body": "f2f2f4", "line": "ef6c00", "k": 1.0, "rep": 40.0, "auto": true, "units": [], "roofs": {}, "day": _zero(), "log": [], "total": 0, "pax": 0, "saved": 0}
	PhoneData.message("biz", "Вертолётная компания «%s» зарегистрирована. Купите вертолёт и дайте ему работу: «Империя» — «Авиация»." % t)
	return ""

static func _zero() -> Dictionary:
	return {"n": 0, "pax": 0.0, "rev": 0.0, "cost": 0.0}

static func price(t: String) -> int:
	return int(VehicleCatalog.spec(t)["price"])

static func buy(t: String) -> String:
	if not founded():
		return "Сначала создайте компанию."
	if units().size() >= MAX_UNITS:
		return "Больше %d вертолётов база не вместит." % MAX_UNITS
	if not Game.spend(price(t), "Вертолёт %s" % VehicleCatalog.spec(t)["name"]):
		return "Нужно $%s." % Life.fmt(price(t))
	units().append({"id": Wings._id(), "t": t, "cond": 100.0, "work": "", "a": "", "b": "", "wait": 0.0, "ph": 0.0, "from": 0.0, "hrs": 0.0, "sum": 0, "out": false})
	return ""

static func resale(u: Dictionary) -> int:
	return int(price(u["t"]) * (0.35 + 0.4 * float(u["cond"]) / 100.0))

static func sell(id: int) -> String:
	var u := unit(id)
	if u.is_empty():
		return "Этого вертолёта больше нет."
	if bool(u["out"]):
		return "Вертолёт сейчас у вас: сначала верните его на площадку."
	units().erase(u)
	Game.add_money(resale(u), "Продажа вертолёта: " + String(VehicleCatalog.spec(u["t"])["name"]))
	return ""

static func fix_cost(u: Dictionary) -> int:
	return int((100.0 - float(u["cond"])) * price(u["t"]) * 0.0009 * (0.6 if Wings.hangar() > 0 else 1.0))

static func fix(id: int, told := true) -> String:
	var u := unit(id)
	var c := fix_cost(u)
	if c <= 0:
		return "Вертолёт в полном порядке."
	if told:
		if not Game.spend(c, "Обслуживание вертолёта"):
			return "Нужно $%s." % Life.fmt(c)
	else:
		st()["day"]["cost"] = float(st()["day"]["cost"]) + c
	u["cond"] = 100.0
	return ""

# ------------------------------------------------------------------ pads
static func pads() -> Dictionary:
	var w := GameWorld.instance
	if w == null or w.gen == null:
		return _pads
	var own := []
	for i: String in Firm.owned():
		if String(Firm.rec(i)["kind"]) == "pad":
			own.append(i + String(Firm.rec(i)["name"]))
	var h := hash([own, w.get_instance_id()])
	if h == _own and not _pads.is_empty():
		return _pads
	_own = h
	_pads = {}
	_paths = {}
	_tops = []
	for id: String in Air.PORTS:
		var a := Air.airport(id)
		var fr: Transform3D = a["frame"]
		_pads["port:" + id] = {"name": "Аэропорт: %s" % Lang.t(String(Air.PORT_NAME[id])), "pos": fr * Vector3(float(a["w"]) * 0.5 + 52.0, 0.06, 176.0), "yaw": fr.basis.get_euler().y, "kind": "port", "pull": 1.25 if id == "" else 1.1, "port": id}
		if id == "":            # (the busiest one has two)
			_pads["port2:"] = (_pads["port:"] as Dictionary).duplicate()
			_pads["port2:"].merge({"name": "%s, 2" % _pads["port:"]["name"], "pos": fr * Vector3(float(a["w"]) * 0.5 + 52.0, 0.06, 224.0)}, true)
	for k: String in ROOFS:
		var p := _roof(w, ROOFS[k][1])
		if p != Vector3.INF:
			_pads[k] = {"name": ROOFS[k][0], "pos": p, "yaw": 0.0, "kind": "roof", "pull": 1.3 if not k in ["r_pol", "r_nor"] else 1.2, "port": "" if not k in ["r_pol", "r_nor"] else "aurora"}
	var hp: Dictionary = w.gen.poi_by_id.get("hospital_castillo", {})
	var hr := _roof(w, Vector2(-2009, 1264))
	if hr != Vector3.INF and not hp.is_empty():
		_pads["hosp"] = {"name": "Больница Святой Марии", "pos": hr, "yaw": 0.0, "kind": "hosp", "pull": 0.55, "port": ""}
	for i2: String in Firm.owned():
		if String(Firm.rec(i2)["kind"]) == "pad":
			var f := Land.frame(i2)
			_pads["own:" + i2] = {"name": "«%s», %s" % [Firm.rec(i2)["name"], PrivateIsles.isle_name(PrivateIsles.isle_of(i2))], "pos": f * Vector3(-2.0, 0.32, -3.0), "yaw": f.basis.get_euler().y, "kind": "own", "pull": 0.9 + minf(Firm.here(i2) * 0.01, 0.4), "port": "-" + i2.get_slice(".", 0)}
	return _pads

## the middle of the highest roof of the building there
static func _roof(w: GameWorld, c: Vector2) -> Vector3:
	for b: Dictionary in w.gen.buildings:
		if b.get("helipad", false) and not b.has("gone") and (b["rect"] as Rect2).grow(-4.0).has_point(c):
			var parts := WorldBuilder.parts_of(b, w.gen.cells)
			var top: Array = parts[0]
			for q: Array in parts:
				if float(q[2]) > float(top[2]):
					top = q
			var m := (top[0] as Rect2).get_center()
			return Vector3(m.x, float(top[2]) + 0.3, m.y)
	return Vector3.INF

## the building under a pad on a roof: its rectangle and the height of the street
static func house(id: String) -> Dictionary:
	var c: Vector2 = ROOFS[id][1] if ROOFS.has(id) else Vector2(-2009, 1264)
	for b: Dictionary in GameWorld.instance.gen.buildings:
		if b.get("helipad", false) and not b.has("gone") and (b["rect"] as Rect2).grow(-4.0).has_point(c):
			return b
	return {}

static func pad(id: String) -> Dictionary:
	return pads().get(id, {})

static func pad_name(id: String) -> String:
	return String(pad(id).get("name", "—"))

## may the company land there? (roofs have to be rented)
static func open_pad(id: String) -> bool:
	return pads().has(id) and (not ROOFS.has(id) or founded() and (st()["roofs"] as Dictionary).has(id))

static func rent_roof(id: String) -> String:
	if not founded():
		return "Сначала создайте компанию."
	if (st()["roofs"] as Dictionary).has(id):
		for u: Dictionary in units():
			if String(u["a"]) == id or String(u["b"]) == id:
				return "Сюда летает ваш вертолёт: сначала измените его маршрут."
		(st()["roofs"] as Dictionary).erase(id)
		return ""
	if not Game.spend(int(ROOFS[id][2]), "Площадка: %s" % ROOFS[id][0]):
		return "Нужно $%s." % Life.fmt(int(ROOFS[id][2]))
	st()["roofs"][id] = Game.day
	return ""

# ------------------------------------------------------------------ the way through the air
## how a helicopter flies from one pad to the other: {p, q, alt, up, down, run, total} in metres and seconds
static func path(a: String, b: String, t: String) -> Dictionary:
	var k := a + ">" + b + t
	if not _paths.has(k):
		_paths[k] = way(pad(a)["pos"], pad(b)["pos"], float(TYPES[t]["v"]))
	return _paths[k]

static func way(p: Vector3, q: Vector3, v: float) -> Dictionary:
	var g := GameWorld.instance.gen
	var d := Vector2(p.x - q.x, p.z - q.z).length()
	var alt := maxf(p.y, q.y) + 22.0
	var n := int(d / 60.0) + 1
	for i in n + 1:
		var m := p.lerp(q, float(i) / n)
		alt = maxf(alt, maxf(g.height_at(m.x, m.z), 0.0) + 70.0)
	# over the towers under the way
	if _tops.is_empty():
		for b: Dictionary in g.buildings:
			var top := float(b["y0"]) + float(b["h"]) + float(b.get("antenna", 0.0))
			if top > 60.0:
				_tops.append([(b["rect"] as Rect2), top])
	var a2 := Vector2(p.x, p.z)
	var b2 := Vector2(q.x, q.z)
	for r: Array in _tops:
		var c := (r[0] as Rect2).get_center()
		if Geometry2D.get_closest_point_to_segment(c, a2, b2).distance_to(c) < (r[0] as Rect2).size.length() * 0.5 + 16.0:
			alt = maxf(alt, float(r[1]) + 18.0)
	if d > 6000.0:
		alt = maxf(alt, 210.0)
	var up := (alt - p.y) / 9.0
	var down := (alt - q.y) / 8.0
	var acc := 3.2
	var run := d / v + v / acc if d > v * v / acc else 2.0 * sqrt(d / acc)
	return {"p": p, "q": q, "alt": alt, "up": up, "down": down, "run": run, "d": d, "v": minf(v, sqrt(d * acc)), "acc": acc, "total": up * 0.72 + run + down * 0.72}

## where it is `s` seconds after the start: [place, speed m/s, acceleration m/s²]
static func at(w: Dictionary, s: float) -> Array:
	var t := clampf(s, 0.0, float(w["total"]))
	var up: float = w["up"]
	var down: float = w["down"]
	var left := float(w["total"]) - t
	var y := minf(lerpf((w["p"] as Vector3).y, w["alt"], _ease(t / up)), lerpf((w["q"] as Vector3).y, w["alt"], _ease(left / down)))
	var r := clampf(t - up * 0.72, 0.0, w["run"])
	var run: float = w["run"]
	var acc: float = w["acc"]
	var v: float = w["v"]
	var ta := v / acc
	var d: float
	var sp: float
	var a := 0.0
	if r < ta:
		d = 0.5 * acc * r * r
		sp = acc * r
		a = acc if r > 0.0 else 0.0
	elif r > run - ta:
		var e := run - r
		d = float(w["d"]) - 0.5 * acc * e * e
		sp = acc * e
		a = -acc if e > 0.0 else 0.0
	else:
		d = 0.5 * acc * ta * ta + v * (r - ta)
		sp = v
	var k := d / maxf(float(w["d"]), 0.01)
	var p := (w["p"] as Vector3).lerp(w["q"], clampf(k, 0.0, 1.0))
	return [Vector3(p.x, y, p.z), sp, a]

static func _ease(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)

# ------------------------------------------------------------------ the work of the day
## a sightseeing flight goes round over these places and back
static func _loop(a: String) -> Vector3:
	var p: Vector3 = pad(a)["pos"]
	var port_ := String(pad(a)["port"])
	var c := Vector3(60, 0, -60) if port_ == "" else p + Vector3(700, 0, -900)
	var d := Vector3(c.x - p.x, 0, c.z - p.z)
	if d.length() > 2200.0:
		d = d.normalized() * 2200.0
	return p + d

static func trip(u: Dictionary) -> Dictionary:
	if String(u["work"]) == "line":
		return path(u["a"], u["b"], u["t"])
	var k := "loop" + String(u["a"]) + String(u["t"])
	if not _paths.has(k):
		var p: Vector3 = pad(u["a"])["pos"]
		_paths[k] = way(p, _loop(u["a"]) + Vector3(0, 30.0, 0), float(TYPES[u["t"]]["v"]) * 0.72)
	return _paths[k]

## hours for one way (a tour: out and home again, a turn over the farthest place in between)
static func hours(u: Dictionary) -> float:
	var w := trip(u)
	if String(u["work"]) == "line":
		return float(w["total"]) / 120.0
	return (float(w["total"]) - float(w["down"]) * 0.72) * 2.0 / 120.0

static func cycle(u: Dictionary) -> float:
	match String(u["work"]):
		"line": return 2.0 * (DWELL + hours(u)) + float(u["wait"])
		"tour": return DWELL + hours(u) + float(u["wait"])
		"vip": return DWELL * 4.0 + hours(u) + float(u["wait"])
	return 24.0

## flights a day
static func flights(u: Dictionary) -> int:
	if not String(u["work"]) in ["line", "tour", "vip"]:
		return 0
	return maxi(int((SHUT - OPEN - float(u["ph"])) / cycle(u)), 0) * (2 if String(u["work"]) == "line" else 1)

## where it is by the clock: {on: pad or "", p, sp, a, dir, s (seconds of the flight), leg, left (hours until the start)}
static func now(u: Dictionary, h: float) -> Dictionary:
	if bool(u["out"]) or not pads().has(u["a"]) or Air.now() < float(u["from"]) or float(u["cond"]) < 20.0:
		return {}
	var work := String(u["work"])
	if work == "duty":
		return {"on": u["a"], "p": pad(u["a"])["pos"], "left": 99.0}
	if work == "" or work == "line" and not pads().has(u["b"]):
		return {}
	var c := cycle(u)
	var t := h - OPEN - float(u["ph"])
	var n := int((SHUT - OPEN - float(u["ph"])) / c)
	if t < 0.0 or t >= n * c:
		return {}
	t = fmod(t, c)
	var f := hours(u)
	if work == "line":
		var w := float(u["wait"])                  # (it stands longer at home where the pads are busy)
		if t < w:
			return {"on": u["a"], "p": pad(u["a"])["pos"], "left": DWELL + w - t, "leg": 0}
		t -= w
		if t < DWELL:
			return {"on": u["a"], "p": pad(u["a"])["pos"], "left": DWELL - t, "leg": 0}
		if t < DWELL + f:
			return _fly(path(u["a"], u["b"], u["t"]), (t - DWELL) * 120.0, 0)
		if t < DWELL * 2.0 + f:
			return {"on": u["b"], "p": pad(u["b"])["pos"], "left": DWELL * 2.0 + f - t, "leg": 1}
		return _fly(path(u["b"], u["a"], u["t"]), (t - DWELL * 2.0 - f) * 120.0, 1)
	var dw := c - f
	if t < dw:
		return {"on": u["a"], "p": pad(u["a"])["pos"], "left": dw - t, "leg": 0}
	return loop_at(u, (t - dw) * 120.0)

static func _fly(w: Dictionary, s: float, leg: int) -> Dictionary:
	var q := at(w, s)
	var d := (w["q"] as Vector3) - (w["p"] as Vector3)
	return {"on": "", "p": q[0], "sp": q[1], "a": q[2], "dir": Vector3(d.x, 0, d.z).normalized(), "s": s, "leg": leg, "way": w}

## the round trip: out, a half circle over the farthest place, home
static func loop_at(u: Dictionary, s: float) -> Dictionary:
	var w := trip(u)
	var one := float(w["total"]) - float(w["down"]) * 0.72
	var q := at(w, s) if s < one else at(w, one * 2.0 - s)
	var alt: float = w["alt"]
	var p: Vector3 = q[0]
	var d := (w["q"] as Vector3) - (w["p"] as Vector3)
	d.y = 0.0
	d = d.normalized()
	# (it does not go down over the turning point, and comes back a little beside the way out)
	var frac := clampf(Vector2(p.x - (w["p"] as Vector3).x, p.z - (w["p"] as Vector3).z).length() / maxf(float(w["d"]), 1.0), 0.0, 1.0)
	if s > float(w["up"]) and s < one * 2.0 - float(w["up"]):
		p.y = alt
	var side := d.cross(Vector3.UP)
	var bow := sin(frac * PI * 0.5) * minf(float(w["d"]) * 0.16, 170.0)
	var turn := clampf((s - one + 16.0) / 32.0, 0.0, 1.0)
	p += side * bow * cos(PI * turn) + d * sin(PI * turn) * minf(float(w["d"]) * 0.1, 110.0)
	return {"on": "", "p": p, "sp": maxf(float(q[1]), 25.0 if absf(s - one) < 20.0 else 0.0), "a": 0.0, "dir": d.rotated(Vector3.UP, PI * turn), "s": s, "leg": 0, "loop": true, "end": one * 2.0}

## the hours in which it stands on a pad: [[from, to], …]
static func _stays(u: Dictionary, p: String) -> Array:
	var out := []
	match String(u["work"]):
		"duty":
			if String(u["a"]) == p:
				out.append([0.0, 24.0])
		"line", "tour", "vip":
			if String(u["a"]) != p and String(u["b"]) != p:
				return out
			var c := cycle(u)
			var f := hours(u)
			for i in int((SHUT - OPEN - float(u["ph"])) / c):
				var t := OPEN + float(u["ph"]) + i * c
				if String(u["work"]) == "line":
					if String(u["a"]) == p:
						out.append([t - 0.12, t + float(u["wait"]) + DWELL + 0.12])
						out.append([t + c - 0.12, t + c + 0.05])
					else:
						out.append([t + float(u["wait"]) + DWELL + f - 0.12, t + float(u["wait"]) + 2.0 * DWELL + f + 0.12])
				else:
					out.append([t - 0.12, t + c - f + 0.12])
					out.append([t + c - 0.12, t + c + 0.05])
	return out

static func _meet(u: Dictionary) -> bool:
	for v: Dictionary in units():
		if int(v["id"]) == int(u["id"]) or String(v["work"]) == "":
			continue
		for p: String in [u["a"], u["b"]]:
			if p == "":
				continue
			for x: Array in _stays(u, p):
				for y: Array in _stays(v, p):
					if float(x[0]) < float(y[1]) and float(y[0]) < float(x[1]):
						return true
	return false

## gives it work: a line a–b, sightseeing or private flights from a, duty on a pad; the hours are chosen so that no two
## helicopters want the same pad at the same time
static func assign(id: int, work: String, a := "", b := "") -> String:
	var u := unit(id)
	if u.is_empty():
		return "Этого вертолёта больше нет."
	if work == "":
		u.merge({"work": "", "a": "", "b": "", "wait": 0.0, "ph": 0.0}, true)
		return ""
	if not open_pad(a) or work == "line" and (not open_pad(b) or a == b):
		return "Сначала арендуйте площадку."
	if work == "duty" and int(TYPES[u["t"]]["duty"]) == 0:
		return "Для спасателей нужен вертолёт с лебёдкой: H145 или AW139."
	var n := u.duplicate()
	n.merge({"work": work, "a": a, "b": b if work == "line" else "", "wait": 0.0, "ph": 0.0}, true)
	if work != "duty" and int((SHUT - OPEN) / cycle(n)) < 1:
		return "Слишком далеко: за день не успеть."
	# (first the start of the day is moved, then it waits longer between the flights)
	var most := flights(n)
	for i in (1 if work == "duty" else 18):
		n["wait"] = i * 0.13
		for j in (1 if work == "duty" else 30):
			n["ph"] = j * 0.12
			if work != "duty" and (flights(n) < 1 or flights(n) < most / 3):
				break
			if not _meet(n):
				u.merge({"work": work, "a": a, "b": n["b"], "wait": n["wait"], "ph": n["ph"], "from": Air.now()}, true)
				return ""
	return "Площадка занята другими вертолётами: выберите другую."

# ------------------------------------------------------------------ money
static func fare(a: String, b: String) -> float:
	var d := (pad(a)["pos"] as Vector3).distance_to(pad(b)["pos"]) / 1000.0
	return 240.0 + d * 62.0

## how gladly people fly with the company
static func liking(k := -1.0) -> float:
	var kk := float(st()["k"]) if k < 0.0 else k
	return pow(kk, -1.5) * (0.45 + float(st()["rep"]) / 90.0)

## travellers a day between two pads or for sightseeing
static func demand(u: Dictionary) -> float:
	var p := pad(u["a"])
	if String(u["work"]) == "line":
		var q := pad(u["b"])
		var km := (p["pos"] as Vector3).distance_to(q["pos"]) / 1000.0
		return 74.0 * float(p["pull"]) * float(q["pull"]) * (0.5 if km < 1.2 else 1.0) * (1.25 if String(p["port"]) != String(q["port"]) else 0.8)
	return 46.0 * float(p["pull"]) * (1.15 if String(p["port"]) != "" else 1.0) * (0.6 if GameWorld.instance.sky.weather in ["rain", "storm", "fog"] else 1.0)

## the share of the seats that is sold
static func load_of(u: Dictionary, k := -1.0) -> float:
	var seats := 0.0
	for v: Dictionary in units():
		if String(v["work"]) == String(u["work"]) and (String(v["a"]) == String(u["a"]) and String(v["b"]) == String(u["b"]) or String(v["a"]) == String(u["b"]) and String(v["b"]) == String(u["a"])):
			seats += flights(v) * int(TYPES[v["t"]]["seats"])
	seats = maxf(seats, float(flights(u) * int(TYPES[u["t"]]["seats"])))
	return clampf(demand(u) * liking(k) / maxf(seats, 1.0), 0.0, 0.96)

static func crew(u: Dictionary) -> int:
	return 380 * int(TYPES[u["t"]]["crew"]) + 160

## [travellers, takings, costs] of a whole day at work
static func day_of(u: Dictionary) -> Array:
	var q: Dictionary = TYPES[u["t"]]
	var k := float(st()["k"])
	match String(u["work"]):
		"line", "tour":
			var n := flights(u)
			var pax := n * int(q["seats"]) * load_of(u)
			var f := fare(u["a"], u["b"]) if String(u["work"]) == "line" else 390.0
			return [pax, pax * f * k, n * hours(u) * float(q["hour"]) * 1.9 + n * 70.0]
		"vip":
			var calls := minf((1.6 + (st()["roofs"] as Dictionary).size() * 0.55) * liking(), float(flights(u)))
			return [calls * 2.0, calls * float(q["vip"]) * 2.1 * k, calls * hours(u) * float(q["hour"]) * 2.4]
		"duty":
			return [0.0, float(q["duty"]) * (0.7 + float(st()["rep"]) / 200.0), float(q["hour"]) * 5.0]
	return [0.0, 0.0, 0.0]

static func guess(u: Dictionary) -> int:
	var d := day_of(u) if String(u["work"]) != "" and pads().has(u["a"]) else [0, 0, 0]
	return int(float(d[1]) - float(d[2])) - crew(u)

## the same for work it does not have yet
static func guess_for(u: Dictionary, work: String, a: String, b := "") -> int:
	var n := u.duplicate()
	n.merge({"work": work, "a": a, "b": b, "wait": 0.0, "ph": 0.0}, true)
	return guess(n)

static func roof_rent() -> int:
	var s := 0
	for r: String in (st()["roofs"] as Dictionary):
		s += int(ROOFS[r][3]) if ROOFS.has(r) else 0
	return s

static func estimate() -> int:
	if not founded():
		return 0
	var s := -OFFICE - roof_rent()
	for u: Dictionary in units():
		s += guess(u)
	return s

static func tick(h: float) -> void:
	if not founded():
		return
	var s := st()
	var d: Dictionary = s["day"]
	var goal := 46.0 - 34.0 * (float(s["k"]) - 1.0) + minf(units().size() * 2.0, 12.0) + minf((s["roofs"] as Dictionary).size() * 3.0, 12.0)
	for u: Dictionary in units():
		if float(u["cond"]) < 40.0:
			goal -= 8.0
		if String(u["work"]) == "" or bool(u["out"]) or not pads().has(u["a"]) or float(u["cond"]) < 20.0:
			continue
		var part := h / 24.0 if String(u["work"]) == "duty" else _open_part(h)
		if part <= 0.0:
			continue
		var q := day_of(u)
		var r := randf_range(0.9, 1.1)
		d["n"] = float(d["n"]) + flights(u) * part
		d["pax"] = float(d["pax"]) + float(q[0]) * part * r
		d["rev"] = float(d["rev"]) + float(q[1]) * part * r
		d["cost"] = float(d["cost"]) + float(q[2]) * part
		s["pax"] = float(s["pax"]) + float(q[0]) * part * r
		u["sum"] = float(u["sum"]) + (float(q[1]) * r - float(q[2])) * part
		var air := flights(u) * hours(u) * part if String(u["work"]) != "duty" else part * 2.0
		u["hrs"] = float(u["hrs"]) + air
		u["cond"] = maxf(float(u["cond"]) - air * 0.34, 0.0)
		if String(u["work"]) == "duty":
			goal += 7.0
			if randf() < part * 1.6:
				s["saved"] = int(s["saved"]) + 1
	s["rep"] = clampf(move_toward(float(s["rep"]), goal, h * 0.35), 5.0, 100.0)

## which part of the working day lies in the hours that have just gone by
static func _open_part(h: float) -> float:
	var t := Game.time_hours
	var s := 0.0
	var left := h
	while left > 0.0:
		var a := t - left
		if left > 24.0:
			s += 1.0
			left -= 24.0
			continue
		for d: float in [0.0, 24.0]:
			s += maxf(0.0, minf(t + d, SHUT) - maxf(a + d, OPEN)) / (SHUT - OPEN)
		left = 0.0
	return s

static func daily() -> void:
	if not founded():
		return
	var s := st()
	if bool(s["auto"]):
		for u: Dictionary in units():
			if float(u["cond"]) < 60.0 and not bool(u["out"]):
				fix(int(u["id"]), false)
	var d: Dictionary = s["day"]
	var wages := OFFICE
	for u2: Dictionary in units():
		wages += crew(u2)
	var rent := roof_rent()
	var rev := int(float(d["rev"]))
	var cost := int(float(d["cost"]))
	var tax := int(maxi(rev - cost - wages - rent, 0) * Firm.TAX)
	var p := rev - cost - wages - rent - tax
	(s["log"] as Array).push_front({"d": Game.day - 1, "n": int(float(d["n"])), "pax": int(float(d["pax"])), "rev": rev, "cost": cost, "wage": wages, "rent": rent, "tax": tax, "profit": p})
	if (s["log"] as Array).size() > 7:
		(s["log"] as Array).resize(7)
	s["total"] = int(s["total"]) + p
	s["day"] = _zero()
	if units().is_empty():
		Game.charge(-p, "Расходы: " + String(s["name"]))
		return
	if p > 0:
		Bank.credit(p, "Прибыль: " + String(s["name"]))
		Progress.count("biz_profit", p)
		Progress.add_xp(12 + mini(p / 500, 60), "biz")
	elif p < 0 and Game.charge(-p, "Убыток: " + String(s["name"])) > 0:
		s["rep"] = maxf(5.0, float(s["rep"]) - 8.0)
	PhoneData.message("biz", "«%s»: рейсов %d, пассажиров %d, итог дня %s$%s." % [s["name"], int(float(d["n"])), int(float(d["pax"])), "+" if p >= 0 else "−", Life.fmt(absi(p))])

static func book() -> Array:
	if not founded():
		return []
	var heads := 3
	for u: Dictionary in units():
		heads += int(TYPES[u["t"]]["crew"]) + 1
	return [["Вертолётная компания", units().size(), heads, int((st()["log"][0] as Dictionary)["profit"]) if not (st()["log"] as Array).is_empty() else 0]]

static func worth() -> int:
	if not founded():
		return 0
	var t := START / 2
	for u: Dictionary in units():
		t += resale(u)
	return t

## what a private flight costs somebody who has no helicopter there: the air taxi of the city
static func taxi(p: Vector3, q: Vector3) -> int:
	return int(snappedf(700.0 + p.distance_to(q) * 0.24, 10.0))

## a helicopter of his own that could fly him now ({} = none): the nicest one that is not at work with passengers
static func spare() -> Dictionary:
	var best := {}
	for u: Dictionary in units():
		if bool(u["out"]) or float(u["cond"]) < 20.0 or String(u["work"]) == "duty" or String(now(u, Game.time_hours).get("on", "-")) == "":
			continue
		if best.is_empty() or price(u["t"]) > price(best["t"]):
			best = u
	return best
