class_name Transit
extends RefCounted
## City transport in numbers: the lines and stops, the timetable of the buses, the player's own transport company (electric
## buses, routes, fares, robotaxis, chargers, books). The buses in the streets: StreetWorld.

const START := 180000
const OFFICE := 900                  # a day
const STOPS := [["Пуэбло-Секо", Vector2(-3780, 60), 0.7], ["Палм-Вэлли", Vector2(-2580, 60), 0.8], ["Ржавый квартал", Vector2(-1380, 60), 0.9], ["Даунтаун", Vector2(180, 60), 1.6],
	["Корал-Бич", Vector2(1860, 60), 1.2], ["Деловой квартал", Vector2(540, -1140), 1.5], ["Центральная", Vector2(540, -180), 1.6], ["Саут-Сайд", Vector2(540, 1140), 1.1],
	["Порт", Vector2(540, 2340), 0.8], ["Аэропорт", Vector2(-1560, 1500), 1.3], ["Кастильо", Vector2(-1200, 520), 1.0], ["Мидтаун", Vector2(1260, 300), 1.3], ["Эльдорадо-Хиллз", Vector2(1260, -1560), 0.7]]
const CITY := [["1", [3, 6, 11, 4]], ["2", [5, 6, 3, 7]], ["3", [9, 10, 2, 3]]]     # number, stops
const CITY_FARE := 2
const TYPES := {
	"shuttle": {"name": "Электробус «Искра»", "model": "eshuttle", "seats": 22, "price": 86000, "burn": 0.5, "text": "Маленький, для тихих районов"},
	"ebus": {"name": "Электробус «Волна»", "model": "ebus", "seats": 80, "price": 290000, "burn": 1.0, "text": "Двенадцать метров, три двери"},
	"ebus_l": {"name": "Электробус «Волна XL»", "model": "ebus_l", "seats": 118, "price": 430000, "burn": 1.35, "text": "Пятнадцать метров, для больших улиц"},
}
const USED := 0.2
const SERVICE := [["Простой", 0.0, -8.0, "чистка раз в неделю"], ["Обычный", 0.25, 4.0, "чистый салон, кондиционер"], ["Отличный", 0.6, 14.0, "вай-фай, зарядки, улыбчивые водители"]]
const NAMES := ["Мирадо Транзит", "Зелёный Маршрут", "Тихая Волна", "Город и Точка", "Электролиния", "Проспект"]
const MOST_LINES := 6
const MOST_BUSES := 24
const VS := 9.0                      # m/s on the average, lights included
const DWELL := 9.0
const CHARGER := 48000
const PER_BUS := 3.0                 # so many buses / robotaxis at one charger
const PER_CAR := 8.0
const ROBO := {"tesla_m3": 40000, "nissan_leaf": 29000, "vw_id4": 40000, "tesla_my": 45000}
const ROBO_KIT := 18000              # sensors and the computer
const MOST_ROBO := 30

static var rev := 0
static var _gen: WorldGen
static var _edges := {}              # stop -> edge
static var _ways := {}

static func st() -> Dictionary:
	if not Game.life.has("streets"):
		Game.life["streets"] = {}
	var s: Dictionary = Game.life["streets"]
	for k: String in ["lines", "buses", "robo"]:
		if not s.has(k):
			s[k] = []
	if not s.has("co"):
		s["co"] = {}
	if not s.has("next"):
		s["next"] = 1
	return s

static func has() -> bool:
	return Game.life.has("streets")

static func stop_name(i: int) -> String:
	return String(STOPS[i][0])

# ------------------------------------------------------------------ the map: stops and ways
static func gen() -> WorldGen:
	var g := GameWorld.gen_ref
	if g != _gen:
		_gen = g
		_edges.clear()
		_ways.clear()
	return g

## the street where a stop is
static func stop_edge(i: int) -> int:
	var g := gen()
	if _edges.has(i):
		return _edges[i]
	var p: Vector2 = STOPS[i][1]
	var best := -1
	var bd := 1e12
	for e in g.edges_here(Vector3(p.x, 0, p.y)):
		var ed: Dictionary = g.edges[e]
		if not g.live_edge(e) or bool(ed.get("tunnel", false)) or not int(ed["type"]) in [WorldGen.RT.AVENUE, WorldGen.RT.STREET] or float(ed["len"]) < 70.0 or e in _edges.values():
			continue
		var m := (g.nodes[ed["a"]] + g.nodes[ed["b"]]) * 0.5
		if absf(m.x) > WorldGen.HALF or absf(m.z) > WorldGen.HALF or absf(g.nodes[ed["a"]].y - g.nodes[ed["b"]].y) > 4.0:
			continue
		if by_metro(m, float(ed["width"]) * 0.5 + 14.0):
			continue          # (off the bus and straight down the stairs)
		var d := Vector2(m.x, m.z).distance_squared_to(p) * (1.0 if int(ed["type"]) == WorldGen.RT.AVENUE else 1.6)
		if d < bd:
			bd = d
			best = e
	_edges[i] = best
	return best

## the entrance of a metro station is so near
static func by_metro(p: Vector3, r: float) -> bool:
	return gen().metro.any(func(q: Dictionary) -> bool: return Vector2((q["pos"] as Vector3).x - p.x, (q["pos"] as Vector3).z - p.z).length() < r)

## where people wait for the buses that drive from this node
static func stop_pos(i: int, from: int) -> Vector3:
	var g := gen()
	var e := stop_edge(i)
	var ed: Dictionary = g.edges[e]
	var dir := g.edge_dir(e, from)
	var m := (g.nodes[ed["a"]] + g.nodes[ed["b"]]) * 0.5 + Vector3(-dir.z, 0, dir.x) * (float(ed["width"]) * 0.5 + 1.5)
	m.y = lerpf(g.nodes[ed["a"]].y, g.nodes[ed["b"]].y, 0.5) + 0.2
	return m

static func edge_between(a: int, b: int) -> int:
	var g := gen()
	var best := -1
	for e in g.node_edges[a]:
		if g.edge_other(e, a) == b and g.live_edge(e) and (best < 0 or float(g.edges[e]["len"]) < float(g.edges[best]["len"])):
			best = e
	return best

## nodes from a to b without turning round at once (`not_by`: the node it comes from)
static func _go(a: int, b: int, not_by: int) -> PackedInt64Array:
	var g := gen()
	if a == b:
		return PackedInt64Array([a])
	if not_by >= 0 and not_by != b:
		g.astar.set_point_disabled(not_by, true)
	var l := g.astar.get_id_path(a, b)
	if not_by >= 0 and not_by != b:
		g.astar.set_point_disabled(not_by, false)
	return l if not l.is_empty() else g.astar.get_id_path(a, b)

static func _length(l: PackedInt64Array) -> float:
	var g := gen()
	var s := 0.0
	for i in l.size() - 1:
		s += g.nodes[l[i]].distance_to(g.nodes[l[i + 1]])
	return s if not l.is_empty() else 1e9

## the round of a line: {edges, from, cum, at: {k: stop}, tt (time at the beginning of each street), len, time}; {} if there is none
static func way(stops: Array) -> Dictionary:
	var key := str(stops.map(func(q: Variant) -> int: return int(q)))
	var g := gen()
	if _ways.has(key):
		return _ways[key]
	var out := {}
	var best := 1e12
	for first in 2:
		var w := _round(stops, first == 1)
		if not w.is_empty() and float(w["len"]) < best:
			best = w["len"]
			out = w
	_ways[key] = out
	return out

static func _round(stops: Array, turned: bool) -> Dictionary:
	var g := gen()
	if stops.size() < 2:
		return {}
	var es := []
	var fr := []
	var at := {}
	var e0 := stop_edge(int(stops[0]))
	if e0 < 0:
		return {}
	var a0: int = g.edges[e0]["b"] if turned else g.edges[e0]["a"]
	var cur := g.edge_other(e0, a0)
	var prev := a0
	es.append(e0)
	fr.append(a0)
	at[0] = int(stops[0])
	for i in range(1, stops.size() + 1):
		var last := i == stops.size()
		var e := e0 if last else stop_edge(int(stops[i]))
		if e < 0:
			return {}
		var a: int = g.edges[e]["a"]
		var b: int = g.edges[e]["b"]
		var la := _go(cur, a, prev)
		var lb := _go(cur, b, prev)
		# (over the street of the stop itself it would come from the other side)
		if last:
			la = _go(cur, a0, prev)
			lb = PackedInt64Array()
			a = a0
		var l := la if not la.is_empty() and (lb.is_empty() or _length(la) <= _length(lb)) else lb
		if l.is_empty():
			return {}
		var enter := l[l.size() - 1]
		for k in l.size() - 1:
			var ek := edge_between(l[k], l[k + 1])
			if ek < 0:
				return {}
			es.append(ek)
			fr.append(int(l[k]))
		if not last:
			at[es.size()] = int(stops[i])
			es.append(e)
			fr.append(int(enter))
			cur = g.edge_other(e, enter)
			prev = enter
	var cum := PackedFloat32Array()
	var tt := PackedFloat32Array()
	var s := 0.0
	var t := 0.0
	for k2 in es.size():
		cum.append(s)
		tt.append(t)
		var L := float(g.edges[es[k2]]["len"])
		s += L
		t += L / VS + (DWELL if at.has(k2) else 0.0)
	return {"edges": es, "from": fr, "cum": cum, "tt": tt, "at": at, "len": s, "time": t}

## where the timetable has a bus: [index in the way, metres along that street]
static func place(w: Dictionary, t: float) -> Array:
	var tt: PackedFloat32Array = w["tt"]
	t = fposmod(t, float(w["time"]))
	var k := clampi(tt.bsearch(t, false) - 1, 0, tt.size() - 1)
	var x := t - tt[k]
	var L := float(gen().edges[w["edges"][k]]["len"])
	if (w["at"] as Dictionary).has(k) and x > L * 0.5 / VS:
		x = maxf(x - DWELL, L * 0.5 / VS)
	return [k, minf(x * VS, L)]

## and the other way round
static func time_of(w: Dictionary, k: int, s: float) -> float:
	var L := float(gen().edges[w["edges"][k]]["len"])
	return (w["tt"] as PackedFloat32Array)[k] + s / VS + (DWELL if (w["at"] as Dictionary).has(k) and s > L * 0.5 + 1.0 else 0.0)

static func stop_time(w: Dictionary, stop: int) -> float:
	for k: int in w["at"]:
		if int(w["at"][k]) == stop:
			return (w["tt"] as PackedFloat32Array)[k] + float(gen().edges[w["edges"][k]]["len"]) * 0.5 / VS
	return -1.0

# ------------------------------------------------------------------ everything that runs
## {key, no, stops, i, n, own (id or −1), model, c1, c2, name}
static func running() -> Array:
	var out := []
	for q: Array in CITY:
		for i in 2:
			out.append({"key": "c%s_%d" % [q[0], i], "no": q[0], "stops": q[1], "i": i, "n": 2, "own": -1, "model": "bus", "c1": Color(0.12, 0.42, 0.78), "c2": Color(0.95, 0.95, 0.95), "name": ""})
	if not founded():
		return out
	for l: Dictionary in lines():
		var bs := on_line(int(l["id"])).filter(func(u: Dictionary) -> bool: return float(u["cond"]) >= 20.0)
		for i2 in bs.size():
			var u2: Dictionary = bs[i2]
			out.append({"key": "m%d" % int(u2["id"]), "no": l["no"], "stops": l["stops"], "i": i2, "n": bs.size(), "own": int(u2["id"]), "model": TYPES[u2["t"]]["model"],
				"c1": Color(String(co()["body"])), "c2": Color(String(co()["line"])), "name": String(co()["name"])})
	return out

# ------------------------------------------------------------------ the company
static func co() -> Dictionary:
	return st()["co"]

static func founded() -> bool:
	return has() and not (st()["co"] as Dictionary).is_empty()

static func lines() -> Array:
	return st()["lines"] if has() else []

static func buses() -> Array:
	return st()["buses"] if has() else []

static func robos() -> Array:
	return st()["robo"] if has() else []

static func line(id: int) -> Dictionary:
	for l: Dictionary in lines():
		if int(l["id"]) == id:
			return l
	return {}

static func bus(id: int) -> Dictionary:
	for u: Dictionary in buses():
		if int(u["id"]) == id:
			return u
	return {}

static func on_line(id: int) -> Array:
	return buses().filter(func(u: Dictionary) -> bool: return int(u["line"]) == id)

static func _id() -> int:
	var n := int(st()["next"])
	st()["next"] = n + 1
	return n

static func _zero() -> Dictionary:
	return {"pax": 0.0, "room": 0.0, "rev": 0.0, "cost": 0.0, "robo": 0.0, "rides": 0.0, "plug": 0.0, "fix": 0.0}

static func found(nm: String) -> String:
	if founded():
		return "Компания уже есть."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(START, "Транспортная компания «%s»" % t):
		return "Нужно $%s." % Life.fmt(START)
	st()["co"] = {"name": t, "body": "19a974", "line": "f4f5f2", "k": 1.0, "rk": 1.0, "svc": 1, "rep": 42.0, "ads": 0, "auto": true, "plugs": 1, "since": Game.day, "total": 0, "pax": 0, "day": _zero(), "log": []}
	rev += 1
	PhoneData.message("biz", "Транспортная компания «%s» открыта. Купите электробус, проложите линию и поставьте его на неё." % t)
	return ""

static func set_look(key: String, v: Variant) -> void:
	co()[key] = v
	rev += 1

static func add_line(stops: Array) -> String:
	if lines().size() >= MOST_LINES:
		return "Город разрешает компании не больше %d линий." % MOST_LINES
	var e := line_error(stops)
	if e != "":
		return e
	var used := lines().map(func(q: Dictionary) -> String: return String(q["no"]))
	var no := 10
	while str(no) in used:
		no += 1
	lines().append({"id": _id(), "no": str(no), "stops": stops.duplicate(), "pax": 0, "last": 0})
	rev += 1
	Progress.count("bus_lines")
	return ""

static func line_error(stops: Array) -> String:
	if stops.size() < 2:
		return "Выберите хотя бы две остановки."
	if way(stops).is_empty():
		return "По этим улицам автобусу не проехать."
	return ""

static func set_stops(id: int, stops: Array) -> String:
	var e := line_error(stops)
	if e != "":
		return e
	line(id)["stops"] = stops.duplicate()
	rev += 1
	return ""

static func drop_line(id: int) -> void:
	for u: Dictionary in on_line(id):
		u["line"] = -1
	lines().erase(line(id))
	rev += 1

static func price(t: String, how: String) -> int:
	var p := float(TYPES[t]["price"])
	return int(p) if how == "new" else int(snappedf(p * USED, 1000.0))

static func buy(t: String, how: String, to_line := -1) -> String:
	if not founded():
		return "Сначала создайте компанию."
	if buses().size() >= MOST_BUSES:
		return "В парке больше нет места: предел %d автобусов." % MOST_BUSES
	var c := price(t, how)
	if not Game.spend(c, "Автобус: " + String(TYPES[t]["name"])):
		return "Нужно $%s." % Life.fmt(c)
	buses().append({"id": _id(), "t": t, "how": how, "paid": c, "cond": 100.0 if how == "new" else randf_range(58.0, 76.0), "line": to_line, "pax": 0, "sum": 0})
	rev += 1
	Progress.count("buses")
	return ""

static func resale(u: Dictionary) -> int:
	return int(float(u["paid"]) * (0.5 + 0.32 * float(u["cond"]) / 100.0))

static func sell(id: int) -> String:
	var u := bus(id)
	if u.is_empty():
		return "Этого автобуса больше нет."
	if GameWorld.instance != null and GameWorld.instance.streets != null and GameWorld.instance.streets.aboard("m%d" % id):
		return "Вы сейчас в этом автобусе."
	buses().erase(u)
	rev += 1
	Game.add_money(resale(u), "Продажа автобуса")
	return ""

static func assign(id: int, to_line: int) -> String:
	bus(id)["line"] = to_line
	rev += 1
	return ""

static func fix_cost(u: Dictionary) -> int:
	return int((100.0 - float(u["cond"])) * float(TYPES[u["t"]]["price"]) * 0.0006)

static func fix(id: int, told := true) -> String:
	var u := bus(id)
	var c := fix_cost(u)
	if c <= 0:
		return "Автобус в полном порядке."
	if told:
		if not Game.spend(c, "Ремонт автобуса"):
			return "Нужно $%s." % Life.fmt(c)
	else:
		co()["day"]["fix"] = float(co()["day"]["fix"]) + c
	u["cond"] = 100.0
	rev += 1
	return ""

# ------------------------------------------------------------------ chargers and robotaxis
static func plugs() -> int:
	return int(co().get("plugs", 0))

static func need() -> float:
	return buses().filter(func(u: Dictionary) -> bool: return int(u["line"]) >= 0).size() / PER_BUS + robos().size() / PER_CAR

## how much of the fleet is charged in time
static func charged() -> float:
	return clampf(plugs() / maxf(need(), 0.01), 0.0, 1.0)

static func buy_plug() -> String:
	if plugs() >= 12:
		return "У депо больше нет места для зарядок."
	if not Game.spend(CHARGER, "Зарядная станция"):
		return "Нужно $%s." % Life.fmt(CHARGER)
	co()["plugs"] = plugs() + 1
	rev += 1
	Progress.count("chargers")
	return ""

## what a kilowatt-hour costs: half as much from the player's own power station
static func energy() -> float:
	return 0.5 if Firm.has_kind("power") else Energo.own_price()

static func robo_models() -> Array:
	var out := ROBO.keys()
	for md: Dictionary in AutoBrand.models():
		out.append(String(md["id"]))
	return out.filter(func(m: String) -> bool: return VehicleCatalog.all().has(m) and String(VehicleCatalog.spec(m).get("kind", "")) == "car")

static func robo_price(m: String) -> int:
	return (int(ROBO[m]) if ROBO.has(m) else int(float(VehicleCatalog.spec(m).get("price", 30000)) * 0.6)) + ROBO_KIT

static func buy_robo(m: String, n := 1) -> String:
	if not founded():
		return "Сначала создайте компанию."
	if robos().size() + n > MOST_ROBO:
		return "Лицензия города — не больше %d роботакси." % MOST_ROBO
	var c := robo_price(m) * n
	if not Game.spend(c, "Роботакси"):
		return "Нужно $%s." % Life.fmt(c)
	for i in n:
		robos().append({"id": _id(), "m": m, "paid": robo_price(m), "cond": 100.0, "sum": 0})
	Progress.count("robotaxis", n)
	rev += 1
	return ""

static func sell_robo(id: int) -> String:
	for r: Dictionary in robos():
		if int(r["id"]) == id:
			robos().erase(r)
			rev += 1
			Game.add_money(int(int(r["paid"]) * (0.35 + 0.3 * float(r["cond"]) / 100.0)), "Продажа роботакси")
			return ""
	return "Этой машины больше нет."

static func robo_fare(m: float) -> int:
	return 12 + int(m * 0.022 * float(co().get("rk", 1.0)))

## what one robotaxi brings in a day, costs taken off
static func robo_day() -> float:
	var c := co()
	var busy := clampf(0.92 * pow(clampf(float(c["rep"]), 5.0, 100.0) / 50.0, 0.5) * pow(float(c["rk"]), -1.2) / (1.0 + robos().size() / 26.0), 0.05, 0.97)
	return 11.0 * busy * robo_fare(2600.0) * charged() - 46.0 - 24.0 * energy()

# ------------------------------------------------------------------ money
static func liking(k := -1.0) -> float:
	var c := co()
	var f := float(c["k"]) if k < 0.0 else k
	return pow(clampf(float(c["rep"]), 5.0, 100.0) / 50.0, 0.6) * pow(f, -1.3) * (1.0 + 0.05 * int(c["svc"])) * (1.18 if int(c["ads"]) > 0 else 1.0)

static func fare() -> float:
	return 3.0 * float(co()["k"])

## a line over a day: {pax, room, rev, cost, load, every (minutes between two buses)}
static func day_of(l: Dictionary, k := -1.0) -> Dictionary:
	var bs := on_line(int(l["id"])).filter(func(u: Dictionary) -> bool: return float(u["cond"]) >= 20.0)
	var w := way(l["stops"])
	if bs.is_empty() or w.is_empty():
		return {"pax": 0.0, "room": 0.0, "rev": 0.0, "cost": 0.0, "load": 0.0, "every": 0.0}
	var kk := float(co()["k"]) if k < 0.0 else k
	var rounds := 24.0 * 120.0 / float(w["time"]) * charged()
	var room := 0.0
	var cost := 0.0
	for u: Dictionary in bs:
		room += float(TYPES[u["t"]]["seats"]) * rounds * (l["stops"] as Array).size() * 0.62
		cost += 210.0 * (1.0 if String(u["t"]) != "shuttle" else 0.8) + float(w["len"]) / 1000.0 * rounds * 2.6 * float(TYPES[u["t"]]["burn"]) * energy() * (1.0 if String(u["how"]) == "new" else 1.2)
	var want := 0.0
	for s: Variant in l["stops"]:
		var same := 0
		for o: Dictionary in lines():
			if o != l and (o["stops"] as Array).any(func(q: Variant) -> bool: return int(q) == int(s)) and not on_line(int(o["id"])).is_empty():
				same += 1
		want += 1500.0 * float(STOPS[int(s)][2]) / (1.0 + 0.55 * same)
	# short lines are walked, seldom buses are not waited for
	var every := float(w["time"]) / 120.0 * 60.0 / maxf(bs.size() * charged(), 0.05)
	want *= clampf(float(w["len"]) / 2600.0, 0.35, 1.0) * clampf(1.25 - every / 420.0, 0.35, 1.15) * liking(kk) * Fleet.season_k()
	var pax := minf(want, room * 0.95)
	return {"pax": pax, "room": room, "rev": pax * 3.0 * kk, "cost": cost + pax * float(SERVICE[int(co()["svc"])][1]), "load": pax / maxf(room, 1.0), "every": every, "want": want}

static func guess(l: Dictionary) -> int:
	var d := day_of(l)
	return int(float(d["rev"]) - float(d["cost"]))

static func spare_plugs() -> float:
	return maxf(plugs() - need(), 0.0)

static func estimate() -> int:
	if not founded():
		return 0
	var s := -float(OFFICE) + spare_plugs() * 260.0
	for l: Dictionary in lines():
		s += guess(l)
	s += robo_day() * robos().size()
	return int(s)

const AD := 4000
static func advertise() -> String:
	if int(co()["ads"]) >= 9:
		return "Реклама уже оплачена на %d дней вперёд." % int(co()["ads"])
	if not Game.spend(AD, "Реклама транспорта"):
		return "Нужно $%s." % Life.fmt(AD)
	co()["ads"] = int(co()["ads"]) + 3
	return ""

static func tick(h: float) -> void:
	if not founded():
		return
	var c := co()
	var d: Dictionary = c["day"]
	var f := h / 24.0
	var r := Rail.rush(Game.time_hours) * 1.12
	for l: Dictionary in lines():
		var q := day_of(l)
		var pax := minf(float(q["pax"]) * r, float(q["room"]) * 1.3) * f
		var share := pax / maxf(float(q["pax"]) * f, 0.001) if float(q["pax"]) > 0.0 else 0.0
		d["pax"] = float(d["pax"]) + pax
		d["room"] = float(d["room"]) + float(q["room"]) * f
		d["rev"] = float(d["rev"]) + float(q["rev"]) * f * share
		d["cost"] = float(d["cost"]) + float(q["cost"]) * f
		l["pax"] = float(l["pax"]) + pax
		var bs := on_line(int(l["id"]))
		for u: Dictionary in bs:
			if float(u["cond"]) >= 20.0:
				u["cond"] = maxf(float(u["cond"]) - h * (0.16 if String(u["how"]) == "new" else 0.3), 0.0)
				u["pax"] = float(u["pax"]) + pax / bs.size()
				u["sum"] = float(u["sum"]) + (float(q["rev"]) * share - float(q["cost"])) * f / bs.size()
	if not robos().is_empty():
		var one := robo_day() * f * clampf(r, 0.3, 1.8)
		d["robo"] = float(d["robo"]) + one * robos().size()
		d["rides"] = float(d["rides"]) + 7.0 * f * robos().size() * charged()
		for t: Dictionary in robos():
			t["sum"] = float(t["sum"]) + one
			t["cond"] = maxf(float(t["cond"]) - h * 0.02, 20.0)
	d["plug"] = float(d["plug"]) + spare_plugs() * 260.0 * f
	var goal := 46.0 + float(SERVICE[int(c["svc"])][2]) - 30.0 * (float(c["k"]) - 1.0) - (1.0 - charged()) * 25.0
	for u2: Dictionary in buses():
		if int(u2["line"]) >= 0 and float(u2["cond"]) < 40.0:
			goal -= 4.0
	c["rep"] = clampf(move_toward(float(c["rep"]), goal, h * 0.35), 5.0, 100.0)

static func daily() -> void:
	if not founded():
		return
	var c := co()
	if bool(c["auto"]):
		for u: Dictionary in buses():
			if float(u["cond"]) < 55.0:
				fix(int(u["id"]), false)
	var d: Dictionary = c["day"]
	var got := int(float(d["rev"]) + float(d["robo"]) + float(d["plug"]))
	var cost := int(float(d["cost"])) + OFFICE
	var tax := int(maxi(got - cost, 0) * Firm.TAX)
	var p := got - cost - int(float(d["fix"])) - tax
	var log_: Array = c["log"]
	log_.push_front({"d": Game.day - 1, "pax": int(float(d["pax"])), "load": float(d["pax"]) / maxf(float(d["room"]), 1.0), "rev": int(float(d["rev"])), "robo": int(float(d["robo"])), "rides": int(float(d["rides"])), "plug": int(float(d["plug"])),
		"cost": cost, "fix": int(float(d["fix"])), "tax": tax, "profit": p})
	if log_.size() > 7:
		log_.resize(7)
	c["total"] = int(c["total"]) + p
	c["pax"] = int(c["pax"]) + int(float(d["pax"]))
	c["ads"] = maxi(int(c["ads"]) - 1, 0)
	c["day"] = _zero()
	for l: Dictionary in lines():
		l["last"] = int(float(l["pax"]))
		l["pax"] = 0
	if p > 0:
		Bank.credit(p, "Прибыль: " + String(c["name"]))
		Progress.count("biz_profit", p)
		Progress.add_xp(15 + mini(p / 400, 120), "biz")
	elif p < 0 and Game.charge(-p, "Убыток: " + String(c["name"])) > 0:
		c["rep"] = maxf(5.0, float(c["rep"]) - 8.0)
	if not buses().is_empty() or not robos().is_empty():
		PhoneData.message("biz", "Транспорт «%s»: пассажиров %s, поездок роботакси %d, итог дня %s$%s." % [c["name"], Life.fmt(int(float(d["pax"]))), int(float(d["rides"])), "+" if p >= 0 else "−", Life.fmt(absi(p))])

static func book() -> Array:
	if not founded():
		return []
	return [["Городской транспорт", buses().size() + robos().size(), 4 + buses().size() * 2, int((co()["log"][0] as Dictionary)["profit"]) if not (co()["log"] as Array).is_empty() else 0]]

static func worth() -> int:
	if not founded():
		return 0
	var t := START / 2 + plugs() * CHARGER / 2
	for u: Dictionary in buses():
		t += resale(u)
	for r: Dictionary in robos():
		t += int(int(r["paid"]) * 0.6)
	return t
