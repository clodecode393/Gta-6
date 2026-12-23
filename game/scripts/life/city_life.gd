class_name CityLife
extends Node3D
## The city lives by the clock: residents with names, homes, jobs and habits who really walk from door to door;
## people coming out of houses in the morning and out of offices in the evening; full streets at rush hour and
## empty ones at night; buses that call at their stops; ambulances for whoever is hurt. The incidents (accidents,
## breakdowns, road works, fights…) are in CityEvents.

const WEEKDAYS := ["понедельник", "вторник", "среда", "четверг", "пятница", "суббота", "воскресенье"]
const WALK := 1.45                # m/s of a resident on his way
const M_PER_H := WALK * 120.0     # an hour of the game is 120 s
const PEOPLE := 36
const SHOWN := 7                  # residents drawn at the same time
const NAMES_F := ["Анна", "Кармен", "Лусия", "Ольга", "Эмили", "Роза", "Хлоя", "Ева", "Марта", "Джейн", "Полина", "Изабель", "Тереза", "Софи", "Глория", "Инес"]
const NAMES_M := ["Диего", "Том", "Виктор", "Луис", "Генри", "Макс", "Пабло", "Оскар", "Глеб", "Сэм", "Хуан", "Нил", "Эдди", "Марк", "Феликс", "Бруно"]
const SURNAMES := ["Рамос", "Уоллес", "Белл", "Ортега", "Крюгер", "Хилл", "Морено", "Флетчер", "Санчес", "Беккер", "Лоусон", "Дюваль", "Паркер", "Вега", "Коул", "Ривас"]
## where people of the city work: type of the place -> [profession, first hour, last hour, works at weekends]
const TRADES := {
	"store": ["продаю продукты", 8.0, 20.0, true, "продавец"], "food": ["готовлю еду", 9.0, 21.0, true, "повар"], "clothes": ["помогаю выбрать одежду", 10.0, 19.0, true, "консультант"],
	"barber": ["стригу людей", 10.0, 19.0, true, "парикмахер"], "gunshop": ["работаю в оружейном", 10.0, 18.0, false, "продавец"], "autoshop": ["чиню машины", 8.0, 18.0, false, "автомеханик"],
	"dealer": ["продаю машины", 9.0, 19.0, true, "менеджер автосалона"], "bank": ["работаю в банке", 9.0, 17.0, false, "кассир банка"], "hospital": ["работаю в больнице", 7.0, 19.0, true, "врач"],
	"gym": ["тренирую людей", 8.0, 20.0, true, "тренер"], "fun": ["слежу за дорожками", 12.0, 23.0, true, "администратор"], "bar": ["наливаю напитки", 15.0, 24.0, true, "бармен"],
	"club": ["ставлю музыку", 18.0, 24.0, true, "диджей"], "mall": ["работаю в торговом центре", 9.0, 20.0, true, "консультант"], "hotel": ["встречаю гостей", 7.0, 19.0, true, "администратор отеля"],
	"police": ["работаю в участке", 8.0, 20.0, false, "дежурный"], "jobcenter": ["помогаю найти работу", 9.0, 18.0, false, "консультант биржи"], "carwash": ["мою машины", 9.0, 19.0, true, "мойщик"],
	"biz": ["работаю на местном предприятии", 9.0, 18.0, false, "мастер"], "": ["работаю в офисе", 9.0, 18.0, false, "офисный сотрудник"],
}

var world: GameWorld
var gen: WorldGen
var people: Array = []            # residents: see _make_people()
var events: CityEvents
var by_cell := {}                 # cell -> [indices of buildings with an entrance]
var parks: Array = []             # cells
var _t := 0.0
var _door_t := 2.0
var _aid_t := 5.0
var _rng := RandomNumberGenerator.new()
var _routes := {}                 # "id:from:to" -> [points, length]
var _staff := {}                  # poi id -> resident on duty (asked when the player walks in)

# ================================================================== the clock
static func weekday(day := -1) -> int:
	return posmod((Game.day if day < 0 else day) - 1, 7)

static func weekend(day := -1) -> bool:
	return weekday(day) >= 5

static func _curve(points: Array, h: float) -> float:
	for i in range(1, points.size()):
		if h <= float(points[i][0]):
			var a: Array = points[i - 1]
			var b: Array = points[i]
			return lerpf(float(a[1]), float(b[1]), (h - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.01))
	return float(points[points.size() - 1][1])

const RUSH_WORK := [[0.0, 0.3], [4.0, 0.22], [6.0, 0.5], [7.3, 1.0], [9.2, 1.0], [10.5, 0.78], [15.0, 0.85], [16.5, 1.0], [18.8, 1.0], [20.5, 0.7], [22.5, 0.5], [24.0, 0.3]]
const RUSH_FREE := [[0.0, 0.42], [4.0, 0.2], [8.0, 0.38], [11.0, 0.75], [15.0, 0.85], [19.0, 0.9], [22.0, 0.7], [24.0, 0.42]]

## how full the roads are at this hour, 0..1
static func rush(h := -1.0, day := -1) -> float:
	var hh := Game.time_hours if h < 0.0 else h
	return _curve(RUSH_FREE if weekend(day) else RUSH_WORK, hh)

static func rush_hour(h := -1.0, day := -1) -> bool:
	var hh := Game.time_hours if h < 0.0 else h
	return not weekend(day) and ((hh >= 7.0 and hh < 9.6) or (hh >= 16.3 and hh < 19.2))

const CROWD_WORK := [[0.0, 0.3], [4.0, 0.16], [6.0, 0.4], [7.5, 0.95], [18.0, 1.0], [20.0, 0.75], [23.0, 0.4], [24.0, 0.3]]
const CROWD_HOME := [[0.0, 0.2], [5.0, 0.12], [7.0, 0.8], [9.0, 0.85], [11.0, 0.55], [16.0, 0.65], [18.0, 1.0], [21.0, 0.7], [24.0, 0.2]]
const CROWD_FUN := [[0.0, 0.6], [3.0, 0.3], [6.0, 0.25], [9.0, 0.6], [14.0, 0.85], [18.0, 1.0], [23.0, 0.9], [24.0, 0.6]]

## how many people are in the streets of a district at this hour, 0..1
static func crowd(d: int, h := -1.0, day := -1) -> float:
	var hh := Game.time_hours if h < 0.0 else h
	var free := weekend(day)
	match d:
		WorldGen.D.BUSINESS, WorldGen.D.PORT, WorldGen.D.RUSTSIDE:
			return _curve(CROWD_WORK, hh) * (0.55 if free else 1.0)
		WorldGen.D.DOWNTOWN, WorldGen.D.AURORA_CBD:
			return maxf(_curve(CROWD_WORK, hh), _curve(CROWD_FUN, hh) * 0.8) * (0.85 if free else 1.0)
		WorldGen.D.SUBURBS, WorldGen.D.HILLS, WorldGen.D.TOWN, WorldGen.D.PALMA_TOWN, WorldGen.D.FUEGO_TOWN, WorldGen.D.NOVA_CITY:
			return _curve(CROWD_HOME, hh)
		WorldGen.D.MIDTOWN, WorldGen.D.SOUTHSIDE, WorldGen.D.BEACH, WorldGen.D.ISLE_TOWN, WorldGen.D.AURORA_CITY, WorldGen.D.SAPPHIRE_TOWN:
			return maxf(_curve(CROWD_FUN, hh), _curve(CROWD_WORK, hh) * 0.9)
	return _curve(CROWD_WORK, hh)

static func jam_text(score: int) -> String:
	if score <= 1:
		return "дороги свободны"
	if score <= 4:
		return "местами затруднения"
	if score <= 7:
		return "движение плотное"
	return "город стоит"

## the jam in points 0..10, as in the navigator
func jam_score() -> int:
	return clampi(roundi(world.traffic.jam * 9.0 + (1.5 if rush_hour() else 0.0)), 0, 10)

# ================================================================== setup
func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen
	_rng.randomize()
	for i in gen.buildings.size():
		var b: Dictionary = gen.buildings[i]
		if b.has("cell") and gen.cells.has(b["cell"]):
			if not by_cell.has(b["cell"]):
				by_cell[b["cell"]] = []
			(by_cell[b["cell"]] as Array).append(i)
	for k in gen.cells:
		if String(gen.cells[k]["kind"]) == "park" and not bool(gen.cells[k]["sloped"]):
			parks.append(k)
	for p in gen.pois:
		if String(p["type"]) == "tower":
			world.traffic.centre = p["pos"]
	_make_people("", PEOPLE, 90210)
	for s: Dictionary in Isles.LIST:      # (after everybody of San Mirado, whose numbers are in the saves)
		if not (s["town"] as Array).is_empty() and String(s["id"]) != OwnCity.ID:
			_make_people(String(s["id"]), 14 if String(s["id"]) == "aurora" else 7, hash(String(s["id"])) & 0xffff)
	for k2 in by_cell:      # (houses torn down for building land; the people were chosen with them, as in older saves)
		by_cell[k2] = (by_cell[k2] as Array).filter(func(i: int) -> bool: return not gen.buildings[i].has("gone"))
	events = CityEvents.new()
	events.name = "CityEvents"
	add_child(events)
	events.setup(w, self)

## doors of the ordinary buildings of a block: [[wall point, face], …]
func doors(cell_key: Vector2i) -> Array:
	var out := []
	for i in by_cell.get(cell_key, []):
		var d := LifePlaces.street_door(gen, gen.buildings[i])
		if not d.is_empty():
			out.append([d[0], d[1], i])
	return out

func _make_people(isle: String, most: int, seed_: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var first := people.size()
	var jobs := []
	for p in gen.pois:
		if String(p.get("isle", "")) != isle:
			continue
		var t := String(p["type"])
		if t == "biz" and String(p.get("biz", "")) in ["gas", ""]:
			t = "biz"
		if TRADES.has(t) and p.has("building"):
			var b: Dictionary = gen.buildings[int(p["building"])]
			if gen.cells.has(b.get("cell", Vector2i(9999, 9999))) and not bool(gen.cells[b["cell"]]["sloped"]):
				jobs.append([t, p, b["cell"]])
	# a third of them work in offices of the towers
	var towers := []
	for k in by_cell:
		var c: Dictionary = gen.cells[k]
		if String(c.get("isle", "")) == isle and int(c["district"]) in [WorldGen.D.DOWNTOWN, WorldGen.D.BUSINESS, WorldGen.D.AURORA_CBD] and not bool(c["sloped"]):
			towers.append(k)
	for i in range(jobs.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var x: Variant = jobs[i]
		jobs[i] = jobs[j]
		jobs[j] = x
	var nf := r.randi() % 16
	var nm := r.randi() % 16
	var at := 0
	for i in 160:
		if people.size() - first >= most:
			break
		var office := people.size() % 3 == 2 and not towers.is_empty()
		var type := ""
		var cell := Vector2i.ZERO
		var place := {}
		var door: Array
		if office:
			cell = towers[r.randi() % towers.size()]
			var dl := doors(cell)
			if dl.is_empty():
				continue
			door = dl[r.randi() % dl.size()]
		else:
			if at >= jobs.size():
				break
			type = jobs[at][0]
			place = jobs[at][1]
			cell = jobs[at][2]
			at += 1
			var fc: Vector2 = place.get("face", Vector2(0, -1))
			door = [(place["pos"] as Vector3) - Vector3(fc.x, 0, fc.y) * 0.75, fc, int(place["building"])]
		var home := _home_near(r, cell, int(door[2]))
		if home.is_empty():
			continue
		var f := r.randf() < 0.5
		var look := Humanoid.random_look(r, 1.0 if f else 0.0, int(gen.cells[cell]["district"]))
		look["hat"] = false
		if type == "hospital":
			look = ServiceHub.look_for("doctor", r)
			look["body"] = "f" if f else "m"
		var tr: Array = TRADES[type]
		var name := ""
		if f:
			nf += 1
			name = NAMES_F[nf % 16]
		else:
			nm += 1
			name = NAMES_M[nm % 16]
		var q := {"id": people.size(), "name": "%s %s" % [name, SURNAMES[(people.size() * 7 + 3) % 16]], "female": f, "look": look, "type": type,
			"trade": tr, "place": String(place.get("id", "")), "work_name": String(place.get("name", "офис")), "shift": r.randf_range(-0.6, 0.6), "habit": r.randi() % 1000,
			"spots": {"work": _spot(cell, door[0], door[1]), "home": _spot(home[0], home[1], home[2])}, "ped": null, "at": "", "away": 0.0}
		var pk := _park_near(cell)
		if pk != null:
			q["spots"]["park"] = _park_spot(pk, r)
		var fd := _food_near(cell, String(q["place"]))
		if not fd.is_empty():
			q["spots"]["food"] = fd
		people.append(q)

func _home_near(r: RandomNumberGenerator, cell: Vector2i, not_b: int) -> Array:
	for k in 14:
		var c := cell + Vector2i(r.randi_range(-2, 2), r.randi_range(-2, 2))
		if not gen.cells.has(c) or bool(gen.cells[c]["sloped"]):
			continue
		var dl := doors(c)
		if dl.is_empty():
			continue
		var d: Array = dl[r.randi() % dl.size()]
		var st := int(gen.buildings[int(d[2])]["style"])
		if int(d[2]) == not_b or (k < 9 and not st in [WorldGen.BS.APARTMENT, WorldGen.BS.HOUSE, WorldGen.BS.BRICK]):
			continue
		if c != cell and _cells_path(cell, c).is_empty():
			continue
		return [c, d[0], d[1]]
	return []

func _park_near(cell: Vector2i) -> Variant:
	var best: Variant = null
	var bd := 3
	for k in parks:
		var d := maxi(absi(k.x - cell.x), absi(k.y - cell.y))
		if d < bd and not _cells_path(cell, k).is_empty():
			bd = d
			best = k
	return best

func _food_near(cell: Vector2i, not_id: String) -> Dictionary:
	var best := {}
	var bd := 3
	for p in gen.pois:
		if String(p["type"]) != "food" or String(p["id"]) == not_id or not p.has("building"):
			continue
		var k: Vector2i = gen.buildings[int(p["building"])].get("cell", Vector2i(9999, 9999))
		var d := maxi(absi(k.x - cell.x), absi(k.y - cell.y))
		if d < bd and gen.cells.has(k) and (k == cell or not _cells_path(cell, k).is_empty()):
			bd = d
			var f: Vector2 = p.get("face", Vector2(0, -1))
			best = _spot(k, (p["pos"] as Vector3) - Vector3(f.x, 0, f.y) * 0.75, f)
			best["name"] = String(p["name"])
	return best

## a door: {cell, t (where on the pavement ring), wall (at the door), inside: true}
func _spot(cell: Vector2i, wall: Vector3, face: Vector2) -> Dictionary:
	return {"cell": cell, "t": ring_t(cell, Vector2(wall.x, wall.z)), "wall": wall + Vector3(face.x, 0, face.y) * 0.45, "face": face, "indoor": true}

func _park_spot(cell: Vector2i, r: RandomNumberGenerator) -> Dictionary:
	var b: Rect2 = gen.cells[cell]["build"]
	var c := b.get_center()
	var a := TAU * float(r.randi() % 8) / 8.0 + 0.3
	var p := c + Vector2(cos(a), sin(a)) * 10.5
	return {"cell": cell, "t": ring_t(cell, p), "wall": Vector3(p.x, float(gen.cells[cell]["y"]) + 0.15, p.y), "face": (c - p).normalized(), "indoor": false}

# ================================================================== ways along the pavements
static func _ring(gen_: WorldGen, cell: Vector2i) -> Rect2:
	return (gen_.cells[cell]["slab"] as Rect2).grow(-1.8)

func ring_pos(cell: Vector2i, t: float) -> Vector3:
	var r := _ring(gen, cell)
	var w := r.size.x
	var h := r.size.y
	t = fposmod(t, 2.0 * (w + h))
	var p: Vector2
	if t < w:
		p = r.position + Vector2(t, 0)
	elif t < w + h:
		p = Vector2(r.end.x, r.position.y + t - w)
	elif t < 2.0 * w + h:
		p = Vector2(r.end.x - (t - w - h), r.end.y)
	else:
		p = Vector2(r.position.x, r.end.y - (t - 2.0 * w - h))
	if not gen.metro.is_empty():
		p = gen.metro_detour(p)
	var c: Dictionary = gen.cells[cell]
	return Vector3(p.x, float(c["y"]) + 0.15 if not bool(c["sloped"]) else gen.surface_at(p.x, p.y) + 0.15, p.y)

## the place on the pavement ring nearest to a point
func ring_t(cell: Vector2i, p: Vector2) -> float:
	var r := _ring(gen, cell)
	var x := clampf(p.x, r.position.x, r.end.x)
	var y := clampf(p.y, r.position.y, r.end.y)
	var w := r.size.x
	var h := r.size.y
	var best := 0.0
	var bd := 1e9
	for o in [[y - r.position.y, x - r.position.x], [r.end.x - x, w + y - r.position.y], [r.end.y - y, w + h + r.end.x - x], [x - r.position.x, 2.0 * w + h + r.end.y - y]]:
		if float(o[0]) < bd:
			bd = float(o[0])
			best = float(o[1])
	return best

func _corner_t(cell: Vector2i, k: int) -> float:
	var r := _ring(gen, cell)
	return [0.0, r.size.x, r.size.x + r.size.y, 2.0 * r.size.x + r.size.y][k]

## crossings between neighbours: direction -> [index of the street in cell.roads, [[corner here, corner there, node offset]…], street axis]
const HOPS := {
	Vector2i(0, -1): [0, [[0, 3, Vector2i(0, 0)], [1, 2, Vector2i(1, 0)]], 1],
	Vector2i(0, 1): [1, [[3, 0, Vector2i(0, 1)], [2, 1, Vector2i(1, 1)]], 1],
	Vector2i(-1, 0): [2, [[0, 1, Vector2i(0, 0)], [3, 2, Vector2i(0, 1)]], 0],
	Vector2i(1, 0): [3, [[1, 0, Vector2i(1, 0)], [2, 3, Vector2i(1, 1)]], 0],
}

func _cells_path(a: Vector2i, b: Vector2i) -> Array:
	if a == b:
		return [a]
	var prev := {a: a}
	var q := [a]
	var i := 0
	while i < q.size() and i < 90:
		var c: Vector2i = q[i]
		i += 1
		for d: Vector2i in HOPS:
			var n := c + d
			if prev.has(n) or not gen.cells.has(n) or int((gen.cells[c]["roads"] as Array)[int(HOPS[d][0])]) < 0 or maxi(absi(n.x - a.x), absi(n.y - a.y)) > 4:
				continue
			prev[n] = c
			if n == b:
				var out := [b]
				while out[0] != a:
					out.push_front(prev[out[0]])
				return out
			q.append(n)
	return []

func _along(out: Array, cell: Vector2i, t0: float, t1: float) -> void:
	var r := _ring(gen, cell)
	var per := 2.0 * (r.size.x + r.size.y)
	var d := fposmod(t1 - t0, per)
	if d > per * 0.5:
		d -= per
	var stops := [absf(d)]
	for k in 4:
		var e := fposmod((_corner_t(cell, k) - t0) * signf(d), per)
		if e > 0.5 and e < absf(d) - 0.5:
			stops.append(e)
	var n := int(absf(d) / 12.0)
	for k in range(1, n + 1):
		stops.append(absf(d) * k / (n + 1))
	stops.sort()
	for s in stops:
		out.append([ring_pos(cell, t0 + float(s) * signf(d)), -1, 0])

## the way from one spot to another: [[position, crossing node or -1, street axis]…]
func way(a: Dictionary, b: Dictionary) -> Array:
	var out := []
	var path := _cells_path(a["cell"], b["cell"])
	if path.is_empty():
		return out
	var t: float = a["t"]
	out.append([ring_pos(a["cell"], t), -1, 0])
	for i in range(1, path.size()):
		var c: Vector2i = path[i - 1]
		var hop: Array = HOPS[(path[i] as Vector2i) - c]
		var best: Array = hop[1][0]
		var bd := 1e9
		var aim := ring_pos(b["cell"], b["t"])
		for o in hop[1]:
			var cp := ring_pos(c, _corner_t(c, int(o[0])))
			var dd := cp.distance_to(ring_pos(c, t)) + cp.distance_to(aim)
			if dd < bd:
				bd = dd
				best = o
		_along(out, c, t, _corner_t(c, int(best[0])))
		var node: int = gen.node_grid.get(c + (best[2] as Vector2i), -1)
		t = _corner_t(path[i], int(best[1]))
		out.append([ring_pos(path[i], t), node, int(hop[2])])
	_along(out, b["cell"], t, b["t"])
	out.append([b["wall"], -1, 0])
	return out

func _route(r: Dictionary, from: String, to: String) -> Array:
	var key := "%d:%s:%s" % [int(r["id"]), from, to]
	if not _routes.has(key):
		var w := way(r["spots"][from], r["spots"][to])
		var len := 0.0
		var p: Vector3 = r["spots"][from]["wall"]
		for q in w:
			len += p.distance_to(q[0])
			p = q[0]
		_routes[key] = [w, len]
	return _routes[key]

# ================================================================== the day of a resident
## [[hour, place], …] for a day
func plan(r: Dictionary, day := -1) -> Array:
	var d := Game.day if day < 0 else day
	var tr: Array = r["trade"]
	var off := float(r["shift"])
	var h := (int(r["habit"]) + d * 37) % 1000
	var spots: Dictionary = r["spots"]
	var out := [[0.0, "home"]]
	var a := float(tr[1]) + off
	var b := minf(float(tr[2]) + off, 23.4)
	if weekend(d) and not bool(tr[3]) or (bool(tr[3]) and h % 7 == 0):
		# a day off
		if spots.has("park"):
			out.append([10.0 + off, "park"])
		if spots.has("food"):
			out.append([13.0 + off, "food"])
		if spots.has("park") and h % 2 == 0:
			out.append([15.0 + off, "park"])
		out.append([18.5 + off, "home"])
		return out
	out.append([maxf(a - 1.6, 0.1), "work"])
	var noon := (a + b) * 0.5
	if spots.has("food") and b - a > 7.0:
		out.append([noon, "food"])
		out.append([noon + 1.6, "work"])
	elif spots.has("park") and b - a > 7.0:
		out.append([noon, "park"])
		out.append([noon + 1.6, "work"])
	if b < 20.0 and h % 3 == 0 and spots.has("park"):
		out.append([b, "park"])
		out.append([b + 2.2, "home"])
	elif b < 21.0 and h % 3 == 1 and spots.has("food"):
		out.append([b, "food"])
		out.append([b + 2.0, "home"])
	else:
		out.append([b, "home"])
	return out

## where a resident is now: {from, to, moving, gone (metres walked), left (hours in this place)}
func where(r: Dictionary, h := -1.0, day := -1) -> Dictionary:
	var hh := Game.time_hours if h < 0.0 else h
	var pl := plan(r, day)
	var i := 0
	while i + 1 < pl.size() and float(pl[i + 1][0]) <= hh:
		i += 1
	var to := String(pl[i][1])
	var from := String(pl[i - 1][1]) if i > 0 else to
	if from == to:
		return {"from": to, "to": to, "moving": false, "gone": 0.0}
	var gone := (hh - float(pl[i][0])) * M_PER_H
	return {"from": from, "to": to, "moving": gone < float(_route(r, from, to)[1]), "gone": gone}

func place_text(r: Dictionary, w: Dictionary) -> String:
	var t := String({"home": "дома", "work": "на работе", "park": "в парке", "food": "обедает"}[w["to"]])
	if bool(w["moving"]):
		t = String({"home": "идёт домой", "work": "идёт на работу", "park": "идёт в парк", "food": "идёт поесть"}[w["to"]])
	return t

func _pos_now(r: Dictionary, w: Dictionary) -> Vector3:
	if not bool(w["moving"]):
		return r["spots"][w["to"]]["wall"]
	var rt := _route(r, w["from"], w["to"])
	var left: float = w["gone"]
	var p: Vector3 = r["spots"][w["from"]]["wall"]
	for q in rt[0]:
		var d := p.distance_to(q[0])
		if left <= d:
			return p.lerp(q[0], left / maxf(d, 0.01))
		left -= d
		p = q[0]
	return p

func ped_of(r: Dictionary) -> Ped:
	var p: Variant = r["ped"]
	if is_instance_valid(p) and world.peds.peds.has(p) and (p as Ped).mission_tag == "resident" and int((p as Ped).get_meta("res", -1)) == int(r["id"]):
		return p
	return null

func _tick_people() -> void:
	var c := world.peds.center
	var shown := 0
	var abs_h := Game.day * 24.0 + Game.time_hours
	for r in people:
		var ped := ped_of(r)
		if ped == null:
			r["ped"] = null
			continue
		shown += 1
		if not ped.is_alive() or ped.state in [Ped.S.FLEE, Ped.S.COWER, Ped.S.KNOCKED, Ped.S.HANDS_UP, Ped.S.FIGHT, Ped.S.CALL]:
			# something happened to him: from here on he behaves like anybody else; back in his routine later
			ped.mission_tag = ""
			ped.route = []
			ped.goes_in = false
			world.peds.adopt_sidewalk(ped, ped.global_position)
			r["away"] = abs_h + (48.0 if not ped.is_alive() else 2.0)
			r["ped"] = null
			continue
		var d := ped.global_position.distance_to(c)
		if d > world.peds.radius() + 30.0:
			world.peds.recycle(ped)
			r["ped"] = null
			continue
		var w := where(r)
		if String(r["at"]) != String(w["to"]) and ped.state != Ped.S.TALK:
			_send(ped, r, String(r["at"]), String(w["to"]), 0.0)
		elif ped.state == Ped.S.IDLE and not bool(ped.get_meta("there", false)):
			var sp: Dictionary = r["spots"][w["to"]]
			if ped.global_position.distance_to(sp["wall"]) < 2.0:
				_settle(ped, r, sp)
			else:
				ped.state = Ped.S.GOTO        # was talking: on he goes
	for p in world.peds.peds.duplicate():
		if p.mission_tag == "bus" and (p.global_position.distance_to(c) > world.peds.radius() + 25.0 or not p.state in [Ped.S.IDLE, Ped.S.GOTO, Ped.S.TALK]):
			p.remove_meta("bus_wait")
			if p.is_alive() and p.global_position.distance_to(c) < world.peds.radius() and world.peds.adopt_sidewalk(p, p.global_position):
				p.mission_tag = ""
			elif p.is_alive() and p.state != Ped.S.KNOCKED:
				world.peds.recycle(p)
			else:
				p.mission_tag = ""
	for r in people:
		if shown >= SHOWN:
			break
		if r["ped"] != null or abs_h < float(r["away"]):
			continue
		var hs: Vector3 = r["spots"]["work"]["wall"]
		if absf(hs.x - c.x) > 480.0 or absf(hs.z - c.z) > 480.0:
			continue
		var w := where(r)
		if not bool(w["moving"]) and bool(r["spots"][w["to"]]["indoor"]):
			continue
		var p := _pos_now(r, w)
		var d2 := p.distance_to(c)
		if d2 > world.peds.radius() or d2 < 12.0 or (d2 < 70.0 and _seen(p)):
			continue
		_show(r, w, p)
		shown += 1

func _seen(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and (p - cam.global_position).normalized().dot(-cam.global_basis.z) > 0.55

func _show(r: Dictionary, w: Dictionary, p: Vector3) -> void:
	var ped := world.peds.spawn_npc(p, r["look"], "resident")
	ped.set_meta("res", int(r["id"]))
	r["ped"] = ped
	r["at"] = w["to"]
	if bool(w["moving"]):
		_send(ped, r, String(w["from"]), String(w["to"]), float(w["gone"]))
	else:
		_settle(ped, r, r["spots"][w["to"]])

func _send(ped: Ped, r: Dictionary, from: String, to: String, gone: float) -> void:
	if not (r["spots"] as Dictionary).has(from):
		from = "home"
	var rt: Array = (_route(r, from, to)[0] as Array).duplicate()
	var p: Vector3 = r["spots"][from]["wall"]
	while rt.size() > 1 and gone > p.distance_to(rt[0][0]):
		gone -= p.distance_to(rt[0][0])
		p = rt.pop_front()[0]
	if rt.is_empty():
		return
	ped.set_meta("there", false)
	ped.target = rt.pop_front()[0]
	ped.route = rt
	ped.goes_in = bool(r["spots"][to]["indoor"])
	ped.speed = WALK
	ped.state = Ped.S.GOTO
	r["at"] = to

func _settle(ped: Ped, r: Dictionary, sp: Dictionary) -> void:
	ped.set_meta("there", true)
	ped.state = Ped.S.IDLE
	ped.timer = 1e9
	var f: Vector2 = sp["face"]
	ped.rotation.y = atan2(-f.x, -f.y)
	ped.play(["idle", "phone", "talk"][int(r["habit"]) % 3])

# ------------------------------------------------------------------ meeting people
func _known() -> Dictionary:
	var c: Dictionary = Game.life["city"]
	if not c.has("people"):
		c["people"] = {}
	return c["people"]

func known_list() -> Array:
	var out := []
	for id in _known():
		if int(id) < people.size():
			out.append(people[int(id)])
	return out

func meet(id: int) -> int:
	var k := _known()
	var e: Array = k.get(str(id), [0, 0])
	if int(e[1]) != Game.day:
		e = [int(e[0]) + 1, Game.day]
		k[str(id)] = e
		if int(e[0]) in [3, 7]:
			Progress.add_rep(2)
	return int(e[0])

## what a resident says when he is spoken to: [name, text]
func talk(ped: Ped) -> Array:
	var r: Dictionary = people[int(ped.get_meta("res"))]
	var n := meet(int(r["id"]))
	var w := where(r)
	var h := Game.time_hours
	var hi := "Доброе утро" if h < 11.0 else ("Добрый день" if h < 17.0 else "Добрый вечер")
	var tr: Array = r["trade"]
	var first := String(r["name"]).get_slice(" ", 0)
	var parts := []
	if n <= 1:
		parts.append("%s! Меня зовут %s, я %s%s." % [hi, first, tr[0], " — «%s»" % r["work_name"] if String(r["place"]) != "" else ""])
	else:
		parts.append("%s, рад%s снова видеть!" % [hi, "а" if bool(r["female"]) else ""])
	if bool(w["moving"]):
		match String(w["to"]):
			"work": parts.append("Извините, спешу на работу.")
			"home": parts.append("Рабочий день окончен, иду домой.")
			"park": parts.append("Иду в парк — подышать воздухом.")
			"food": parts.append("Обеденный перерыв! Рекомендую «%s»." % String(r["spots"]["food"].get("name", "кафе")))
	else:
		parts.append(["Хороший парк, правда?", "Присаживайтесь, тут спокойно.", "Люблю это место после работы."][int(r["habit"]) % 3])
	if n >= 3:
		parts.append(_gossip(r))
	Progress.count("talks")
	return [r["name"], " ".join(parts)]

func _gossip(r: Dictionary) -> String:
	var near := near_events()
	if not near.is_empty():
		return "Слышали? Рядом %s." % String(near[0]["name"]).to_lower()
	if jam_score() >= 5:
		return "На дорогах сейчас — кошмар, лучше пешком."
	var ads := CarMarket.ads()
	if not ads.is_empty() and int(r["habit"]) % 2 == 0:
		var a: Dictionary = ads[(int(r["habit"]) + Game.day) % ads.size()]
		return "Знакомый продаёт %s за $%s — посмотрите в объявлениях." % [CarMarket.title(a), Life.fmt(int(a["price"]))]
	return ["Говорят, в банке подняли проценты по вкладам.", "Сэл на рынке иногда уступает, если поторговаться.", "По выходным в «Мирадо-Молл» выставка машин.", "Зимой без шипов лучше не ездить."][(int(r["habit"]) + Game.day) % 4]

## the resident who is on duty in this place now (his look goes to the person behind the counter)
func on_duty(poi_id: String) -> Dictionary:
	if poi_id == "":
		return {}
	for r in people:
		if String(r["place"]) == poi_id:
			var w := where(r)
			if String(w["to"]) == "work" and not bool(w["moving"]):
				return r
	return {}

# ================================================================== people and doors
## which doors people come out of (+) and go into (-) at this hour: homes in the morning, offices in the evening
func _door_flow() -> void:
	var c := world.peds.center
	if c == Vector3.ZERO:
		return
	_near_t -= 1
	if _near_t <= 0:
		_near_t = 5
		_near_doors.clear()
		var k0 := Vector2i(floori(c.x / WorldGen.GRID), floori(c.z / WorldGen.GRID))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var k := k0 + Vector2i(dx, dz)
				if gen.cells.has(k) and not bool(gen.cells[k]["sloped"]):
					for d in doors(k):
						if (d[0] as Vector3).distance_to(c) < world.peds.radius():
							_near_doors.append([d[0], d[1], d[2], k])
	if _near_doors.is_empty():
		return
	var h := Game.time_hours
	# out of a door (at night hardly anybody)
	var d: Array = _near_doors[_rng.randi() % _near_doors.size()]
	if (d[0] as Vector3).distance_to(c) > 7.0 and _rng.randf() < _door_rate(int(d[2]), h, true) and _room_for_one():
		var key: Vector2i = d[3]
		var at := _door_point(d)
		var q := world.peds.spawn_npc(at, Humanoid.random_look(_rng, 0.5, int(gen.cells[key]["district"])), "")
		q.cell = gen.cells[key]
		q.rect = _ring(gen, key)
		q.t = ring_t(key, Vector2(at.x, at.z))
		q.speed = _rng.randf_range(1.1, 1.5)
		q.dir = 1.0 if _rng.randf() < 0.5 else -1.0
		q.state = Ped.S.GOTO
		q.target = ring_pos(key, q.t)
		q.set_meta("from_door", true)
		q.door = at
		if world.peds.raining:
			q.set_umbrella(_rng.randf() < 0.7)
	# and somebody who walks past his own door goes in
	var n := world.peds.peds.size()
	for i in mini(n, 6):
		var p := world.peds.peds[_rng.randi() % n]
		if p.mission_tag != "" or p.cop or p.state != Ped.S.WALK or p.cell.is_empty():
			continue
		for e in _near_doors:
			if e[3] == p.cell.get("key") and (e[0] as Vector3).distance_to(p.global_position) < 9.0:
				if _rng.randf() < _door_rate(int(e[2]), h, false):
					var w := _door_point(e)
					p.state = Ped.S.GOTO
					p.route = [[w, -1, 0]]
					p.target = ring_pos(e[3], ring_t(e[3], Vector2(w.x, w.z)))
					p.goes_in = true
					entered += 1
					return
				break

var _near_doors: Array = []       # [wall, face, building, cell]
var _near_t := 0

func _door_rate(b: int, h: float, out: bool) -> float:
	var home := int(gen.buildings[b]["style"]) in [WorldGen.BS.APARTMENT, WorldGen.BS.HOUSE, WorldGen.BS.BRICK]
	var morning := h >= 6.0 and h < 10.0
	var evening := h >= 16.5 and h < 20.0
	if h >= 22.5 or h < 5.5:
		return 0.06 if out else 0.5
	if (morning and home == out) or (evening and home != out):
		return 0.7
	if morning or evening:
		return 0.12
	return 0.3

func _door_point(d: Array) -> Vector3:
	var f: Vector2 = d[1]
	var at: Vector3 = (d[0] as Vector3) + Vector3(f.x, 0, f.y) * 0.45
	at.y = float(gen.cells[d[3]]["y"]) + 0.15
	return at

## the street is full already: somebody far away and out of sight makes room for the one at the door
func _room_for_one() -> bool:
	var civ := 0
	var far: Ped = null
	var fd := 45.0
	for p in world.peds.peds:
		if p.cop or p.mission_tag != "":
			continue
		civ += 1
		if p.state == Ped.S.WALK:
			var d := p.global_position.distance_to(world.peds.center)
			if d > fd and not _seen(p.global_position):
				fd = d
				far = p
	if civ < world.peds.max_peds():
		return true
	if far == null:
		return false
	world.peds.recycle(far)
	return true

var entered := 0                  # (tests)
var boarded := 0

## those who came out of a door go on along the pavement (Ped goes IDLE at the end of a way)
func _release_from_doors() -> void:
	for p in world.peds.peds:
		if p.has_meta("from_door") and p.state == Ped.S.IDLE:
			p.remove_meta("from_door")
			if p.mission_tag == "":
				p.state = Ped.S.WALK
				p.play("walk", p.speed / 1.3)

# ================================================================== buses
func bus_at_stop(bus: Vehicle, stop: Vector3) -> void:
	if stop.distance_to(world.peds.center) > world.peds.radius() + 20.0:
		return
	var k := 0
	for p in world.peds.peds:
		if p.has_meta("bus_wait") and p.global_position.distance_to(stop) < 6.0 and k < 4:
			p.remove_meta("bus_wait")
			p.state = Ped.S.GOTO
			p.speed = 1.6
			p.target = bus.global_position + bus.global_basis.x * ((bus.data["size"] as Vector3).x * 0.5 + 0.5) + Vector3(0, 0.1, 0) - bus.global_basis.z * (2.0 - k)
			p.route = []
			p.goes_in = true
			k += 1
			boarded += 1
	Audio.play_at("door_open", bus.global_position, -6.0)
	# and one or two get off
	for i in _rng.randi_range(0, 2):
		var q := world.peds.spawn_npc(bus.global_position + bus.global_basis.x * ((bus.data["size"] as Vector3).x * 0.5 + 0.6) + bus.global_basis.z * (1.0 + i * 1.2), Humanoid.random_look(_rng), "")
		if world.peds.adopt_sidewalk(q, stop):
			q.state = Ped.S.GOTO
			q.speed = 1.3
			q.target = q.walk_point(q.t)
			q.set_meta("from_door", true)
		else:
			world.peds.recycle(q)

## people wait at the stops near the player
func _fill_stops() -> void:
	var c := world.peds.center
	if crowd(WorldGen.district_at(c.x, c.z)) < 0.35:
		return
	for e in world.streamer.bus_stops:
		var st: Array = world.streamer.bus_stops[e]
		var p: Vector3 = st[0]
		var d := p.distance_to(c)
		if d > world.peds.radius() or d < 18.0 or (d < 60.0 and _seen(p)):
			continue
		var n := 0
		for q in world.peds.peds:
			if q.has_meta("bus_wait") and q.global_position.distance_to(p) < 6.0:
				n += 1
		var want := 1 + absi(hash(e)) % 3
		if n >= want:
			continue
		var ed: Dictionary = gen.edges[e]
		var dir := gen.edge_dir(e, int(ed["a"]))
		var right := Vector3(-dir.z, 0, dir.x) * float(st[1])       # from the road to the shelter
		var q2 := world.peds.spawn_npc(p + dir * (n * 1.1 - 1.1) - right * 0.15, Humanoid.random_look(_rng), "bus")
		q2.set_meta("bus_wait", true)
		q2.rotation.y = atan2(right.x, right.z)                     # looks at the road
		q2.play(["idle", "phone", "idle"][n % 3])
		return

# ================================================================== help for the hurt
## somebody calls an ambulance for a person who lies in the street, unless the police are shooting there
func _help_the_hurt() -> void:
	if Game.wanted > 0 or world.missions.active != null or world.life._busy_unit("ambulance") or (world.jobs.active() and world.jobs.job == "paramedic"):
		return
	var c := world.peds.center
	for p in world.peds.peds:
		if p.has_meta("amb") or p.cop or not (p.state == Ped.S.DEAD or p.has_meta("hurt")) or p.mission_tag in ["patient", "event_thief"]:
			continue
		if p.global_position.distance_to(c) > 90.0:
			continue
		var t := float(p.get_meta("lies", 0.0)) + 5.0
		p.set_meta("lies", t)
		if p.state == Ped.S.DEAD:
			p.timer = maxf(p.timer, 12.0)
		if t >= 12.0:
			p.set_meta("lies", 0.0)
			world.life.send_ambulance_to(p)
			return

# ================================================================== for the phone
func near_events() -> Array:
	return events.near()

func news() -> Array:
	var out := []
	out.append(["Дороги", "Сейчас %s, %d:%02d. Пробки: %d из 10 — %s." % [WEEKDAYS[weekday()], int(Game.time_hours), int(fmod(Game.time_hours, 1.0) * 60.0), jam_score(), jam_text(jam_score())]])
	for n in events.log_today():
		out.append(["Происшествия", String(n)])
	return out

func report_to_police() -> String:
	return events.report()

func busy() -> bool:
	return events != null and events.busy()

func map_markers() -> Array:
	return events.markers() if events != null else []

# ==================================================================
func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	world.traffic.rush = rush() * (0.85 if Game.weather in ["snow", "storm", "blizzard"] else 1.0)
	world.traffic.stream = 0.0
	if not weekend():
		if Game.time_hours > 6.5 and Game.time_hours < 10.0:
			world.traffic.stream = 1.0
		elif Game.time_hours > 16.0 and Game.time_hours < 20.0:
			world.traffic.stream = -1.0
	if world.interactions.inside != null or world.peds.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_tick_people()
		_release_from_doors()
	_door_t -= delta
	if _door_t <= 0.0:
		_door_t = 0.8
		_door_flow()
		if _rng.randf() < 0.4:
			_fill_stops()
	_aid_t -= delta
	if _aid_t <= 0.0:
		_aid_t = 5.0
		_help_the_hurt()
