class_name Air
extends RefCounted
## Passenger flights in numbers: aeroplanes, airlines, the timetable of all five airports, demand, seats, fares and the
## player's tickets. Nothing here draws anything. The timetable is the same every day, as at real airports; how full an
## aeroplane is, what a seat costs and how late it leaves follow from the day and need not be saved.

const CLASSES := ["eco", "biz", "first"]
const CLASS_NAME := {"eco": "Эконом", "biz": "Бизнес", "first": "Первый класс"}
const CLASS_K := {"eco": 1.0, "biz": 2.7, "first": 5.4}
const CLASS_BAGS := {"eco": 1, "biz": 2, "first": 3}
const CLASS_COLOR := {"eco": Color(0.35, 0.62, 0.95), "biz": Color(0.72, 0.5, 0.95), "first": Color(0.96, 0.78, 0.35)}
const CLASS_TEXT := {
	"eco": "Кресло у окна или прохода, напитки, лёгкий обед. 1 место багажа.",
	"biz": "Широкое кресло, горячий обед на выбор, бизнес-зал, посадка без очереди. 2 места багажа.",
	"first": "Своя каюта с кроватью, меню шеф-повара, бизнес-зал, личный бортпроводник, посадка первым. 3 места багажа.",
}

## l length, span, w and h of the body, sill = the floor of the cabin over the ground, tail height, eng, gate size,
## d1 = from the nose to the first door, deck: [[class, rows, seats across, metres a row], …], up = the upper deck
const TYPES := {
	"b737": {"name": "Boeing 737-800", "l": 39.5, "span": 35.8, "w": 3.76, "h": 4.0, "sill": 2.75, "tail": 12.5, "eng": 2, "er": 0.95, "gate": "N", "d1": 5.0,
		"tip": "scimitar", "deck": [["first", 2, "2-2", 1.15], ["biz", 3, "2-2", 1.0], ["eco", 22, "3-3", 0.8]], "up": [], "kmh": 842, "km": 5765, "since": 1998, "price": 106000000,
		"text": "Самый массовый самолёт для коротких линий"},
	"b747": {"name": "Boeing 747-400", "l": 70.7, "span": 64.4, "w": 6.5, "h": 6.6, "sill": 4.9, "tail": 19.4, "eng": 4, "er": 1.3, "gate": "W", "d1": 9.2,
		"tip": "winglet", "deck": [["first", 2, "1-2-1", 2.1], ["biz", 6, "2-2-2", 1.5], ["eco", 28, "3-4-3", 0.82]], "up": [["biz", 6, "2-2", 1.5]], "kmh": 913, "km": 13450, "since": 1989, "price": 268000000,
		"text": "«Королева неба»: четыре двигателя и горб с верхней палубой"},
	"b777": {"name": "Boeing 777-300ER", "l": 73.9, "span": 64.8, "w": 6.2, "h": 6.2, "sill": 4.9, "tail": 18.5, "eng": 2, "er": 1.95, "gate": "W", "d1": 8.4,
		"tip": "raked", "deck": [["first", 2, "1-2-1", 2.1], ["biz", 7, "2-2-2", 1.5], ["eco", 36, "3-4-3", 0.82]], "up": [], "kmh": 905, "km": 13650, "since": 2004, "price": 375000000,
		"text": "Самый большой двухмоторный самолёт и самые мощные двигатели"},
	"b787": {"name": "Boeing 787-9 Dreamliner", "l": 62.8, "span": 60.1, "w": 5.77, "h": 5.94, "sill": 4.5, "tail": 17.0, "eng": 2, "er": 1.65, "gate": "W", "d1": 7.6,
		"tip": "raked", "deck": [["first", 2, "1-2-1", 2.1], ["biz", 5, "2-2-2", 1.5], ["eco", 29, "3-3-3", 0.82]], "up": [], "kmh": 903, "km": 14010, "since": 2014, "price": 292000000,
		"text": "Корпус из углепластика, большие окна, тихий салон"},
	"a320": {"name": "Airbus A320", "l": 37.6, "span": 35.8, "w": 3.95, "h": 4.14, "sill": 3.4, "tail": 11.8, "eng": 2, "er": 1.0, "gate": "N", "d1": 5.0,
		"tip": "sharklet", "deck": [["first", 2, "2-2", 1.15], ["biz", 3, "2-2", 1.0], ["eco", 20, "3-3", 0.8]], "up": [], "kmh": 828, "km": 6100, "since": 1988, "price": 101000000,
		"text": "Первый самолёт с боковой ручкой вместо штурвала"},
	"a330": {"name": "Airbus A330-300", "l": 63.7, "span": 60.3, "w": 5.64, "h": 5.64, "sill": 4.6, "tail": 16.8, "eng": 2, "er": 1.45, "gate": "W", "d1": 7.8,
		"tip": "winglet", "deck": [["first", 2, "1-2-1", 2.1], ["biz", 5, "2-2-2", 1.5], ["eco", 30, "2-4-2", 0.82]], "up": [], "kmh": 871, "km": 11750, "since": 1994, "price": 264000000,
		"text": "По два кресла у окна: любимец семей"},
	"a350": {"name": "Airbus A350-900", "l": 66.8, "span": 64.75, "w": 5.96, "h": 6.09, "sill": 4.7, "tail": 17.1, "eng": 2, "er": 1.7, "gate": "W", "d1": 8.0,
		"tip": "curved", "deck": [["first", 2, "1-2-1", 2.1], ["biz", 6, "2-2-2", 1.5], ["eco", 31, "3-3-3", 0.82]], "up": [], "kmh": 903, "km": 15000, "since": 2015, "price": 317000000,
		"text": "Крылья загнуты вверх, как у птицы; самый дальний рейс — 19 часов"},
	"a380": {"name": "Airbus A380-800", "l": 72.7, "span": 79.75, "w": 7.14, "h": 8.4, "sill": 5.1, "tail": 24.1, "eng": 4, "er": 1.6, "gate": "S", "d1": 8.6,
		"tip": "fence", "deck": [["first", 3, "1-2-1", 2.1], ["eco", 38, "3-4-3", 0.82]], "up": [["biz", 10, "2-2-2", 1.5], ["eco", 14, "2-4-2", 0.82]], "kmh": 910, "km": 15200, "since": 2007, "price": 445000000,
		"text": "Самый большой пассажирский самолёт мира: две полные палубы"},
	# freighters: no windows, no passengers
	"b737f": {"name": "Boeing 737-800BCF", "l": 39.5, "span": 35.8, "w": 3.76, "h": 4.0, "sill": 2.75, "tail": 12.5, "eng": 2, "er": 0.95, "gate": "N", "d1": 5.0, "freight": true,
		"tip": "scimitar", "deck": [], "up": [], "kmh": 842, "km": 3750, "since": 2018, "price": 98000000, "text": "Грузовой: 23 тонны на палубе без окон"},
	"b777f": {"name": "Boeing 777F", "l": 63.7, "span": 64.8, "w": 6.2, "h": 6.2, "sill": 4.9, "tail": 18.6, "eng": 2, "er": 1.95, "gate": "W", "d1": 7.6, "freight": true,
		"tip": "raked", "deck": [], "up": [], "kmh": 905, "km": 9200, "since": 2009, "price": 352000000, "text": "Грузовой гигант: 102 тонны за рейс"},
	# private jets: ax = how high the axis lies over the floor (parts of h), burn = fuel, room = the length of the cabin
	"praetor": {"name": "Embraer Praetor 600", "l": 20.8, "span": 21.5, "w": 2.42, "h": 2.6, "sill": 1.45, "tail": 6.6, "eng": 2, "er": 0.52, "gate": "N", "d1": 4.5, "jet": true, "ax": 0.24, "burn": 1.0, "room": 7.4,
		"tip": "winglet", "deck": [], "up": [], "kmh": 863, "km": 7440, "since": 2019, "price": 21000000, "text": "Проворный самолёт для острова на выходные"},
	"challenger": {"name": "Bombardier Challenger 650", "l": 20.9, "span": 19.6, "w": 2.72, "h": 2.72, "sill": 1.6, "tail": 6.3, "eng": 2, "er": 0.62, "gate": "N", "d1": 4.4, "jet": true, "ax": 0.24, "burn": 1.3, "room": 8.6,
		"tip": "winglet", "deck": [], "up": [], "kmh": 870, "km": 7400, "since": 2015, "price": 32000000, "text": "Самый широкий салон в своём классе"},
	"g700": {"name": "Gulfstream G700", "l": 33.5, "span": 31.4, "w": 2.8, "h": 2.8, "sill": 1.95, "tail": 7.8, "eng": 2, "er": 0.72, "gate": "N", "d1": 5.6, "jet": true, "ax": 0.24, "burn": 2.0, "room": 17.4,
		"tip": "winglet", "deck": [], "up": [], "kmh": 956, "km": 13900, "since": 2024, "price": 78000000, "text": "Гостиная, столовая и спальня под облаками"},
	"bbj": {"name": "Boeing Business Jet MAX 8", "l": 39.5, "span": 35.9, "w": 3.76, "h": 4.0, "sill": 2.75, "tail": 12.3, "eng": 2, "er": 1.05, "gate": "N", "d1": 5.0, "jet": true, "burn": 3.4, "room": 24.0,
		"tip": "scimitar", "deck": [], "up": [], "kmh": 842, "km": 12000, "since": 2018, "price": 110000000, "text": "Дом с крыльями: гостиная, кабинет, спальня и душ"},
}
const JET_ORDER := ["praetor", "challenger", "g700", "bbj"]
const TYPE_ORDER := ["b737", "b747", "b777", "b787", "a320", "a330", "a350", "a380"]
const SIZE := {"N": 0, "W": 1, "S": 2}

## invented airlines: name, code, colours of the body, the tail and the line, how dear, what one says about it; the airline of
## the player ("MY") and his private jets ("J<number>") are put in by Wings
static var LINES := {
	"MR": {"name": "Мирадо Эйр", "body": Color(0.95, 0.95, 0.96), "tail": Color(0.07, 0.26, 0.55), "line": Color(0.98, 0.55, 0.13), "k": 1.0, "mark": "sun", "text": "главная авиакомпания Сан-Мирадо"},
	"AJ": {"name": "Аврора Джет", "body": Color(0.93, 0.95, 0.97), "tail": Color(0.28, 0.16, 0.5), "line": Color(0.15, 0.75, 0.72), "k": 1.12, "mark": "star", "text": "новые самолёты и лучший сервис"},
	"SF": {"name": "Сапфир Эйрвейз", "body": Color(0.96, 0.96, 0.94), "tail": Color(0.05, 0.16, 0.36), "line": Color(0.85, 0.68, 0.3), "k": 1.25, "mark": "gem", "text": "для отдыха на дорогих курортах"},
	"PC": {"name": "Пасифика", "body": Color(0.97, 0.97, 0.95), "tail": Color(0.05, 0.5, 0.35), "line": Color(0.97, 0.8, 0.2), "k": 0.84, "mark": "palm", "text": "недорогие полёты к тёплому морю"},
	"VL": {"name": "Вулкан Авиа", "body": Color(0.94, 0.93, 0.92), "tail": Color(0.62, 0.1, 0.08), "line": Color(0.15, 0.15, 0.17), "k": 0.9, "mark": "peak", "text": "летает там, где дымит вулкан"},
}

## every aeroplane of the airlines goes to and fro between two airports ("" = San Mirado)
const FLEET := [["AJ", "a380", "", "aurora"], ["MR", "b777", "", "aurora"], ["MR", "b737", "aurora", ""], ["SF", "a330", "", "sapphire"], ["MR", "b747", "sapphire", ""],
	["PC", "a320", "", "palma"], ["MR", "b787", "palma", ""], ["VL", "b737", "", "fuego"], ["MR", "a320", "fuego", ""], ["AJ", "a350", "aurora", "sapphire"], ["SF", "b787", "sapphire", "aurora"],
	["PC", "a330", "aurora", "palma"], ["AJ", "a320", "palma", "aurora"], ["VL", "a320", "aurora", "fuego"], ["SF", "b737", "sapphire", "palma"], ["PC", "a320", "palma", "sapphire"],
	["VL", "b737", "sapphire", "fuego"], ["VL", "a320", "fuego", "palma"]]
## the gates of an airport by the width of its terminal: [x, size]
const GATES := {360: [[-161.0, "N"], [-108.5, "W"], [-34.0, "S"], [40.5, "W"], [107.5, "W"], [160.0, "N"]],
	240: [[-86.0, "N"], [-33.5, "W"], [33.5, "W"], [86.0, "N"]], 180: [[-52.5, "N"], [0.0, "W"], [52.5, "N"]]}
const PORT_NAME := {"": "Сан-Мирадо", "aurora": "Аврора-Сити", "sapphire": "Сапфир-Бэй", "palma": "Пальмейра", "fuego": "Порто-Негро"}
const PORT_CODE := {"": "SMX", "aurora": "AUR", "sapphire": "SFR", "palma": "SPA", "fuego": "FGO"}
const PORTS := ["", "aurora", "sapphire", "palma", "fuego"]

const CARGO_X := 64.0
const OPEN := 4.0             # hours before the departure: check-in opens
const CLOSE := 0.5            # check-in closes
const BOARD := 0.9            # boarding begins
const HOLD := 1.0             # so long the aeroplane waits for a passenger who has checked in

static var _legs: Array = []

# ------------------------------------------------------------------ geography
static func airport(id: String) -> Dictionary:
	var g := PropertyCatalog.gen
	if g == null and GameWorld.instance != null:
		g = GameWorld.instance.gen
	for a: Dictionary in g.airports if g != null else []:
		if String(a["id"]) == id:
			return a
	return {}

## the airport of the land where one is
static func nearest(p: Vector3) -> String:
	var best := ""
	var bd := 1e18
	for a: Dictionary in GameWorld.instance.gen.airports:
		var d := (a["frame"] as Transform3D).origin.distance_squared_to(p)
		if d < bd:
			bd = d
			best = a["id"]
	return best

static func width(id: String) -> int:
	return {"": 360, "aurora": 360, "sapphire": 240}.get(id, 180)

static func gates(id: String) -> Array:
	return GATES[width(id)]

static func gate_name(id: String, g: int) -> String:
	return "%s%d" % [["A", "B", "C", "D", "E"][PORTS.find(id)], g + 1]

const AT := {"": Vector2(-1820, 1760), "aurora": Vector2(-2400, 12300), "sapphire": Vector2(12560, -420), "palma": Vector2(-11200, 1560), "fuego": Vector2(11160, -9740)}

## kilometres between two airports
static func km(a: String, b: String) -> float:
	return (AT[a] as Vector2).distance_to(AT[b]) / 1000.0

## where along the terminal (x) a gate is; from 100 on: the stands for private jets beside it
static func gate_x(id: String, g: int) -> float:
	if g < 100:
		return float(gates(id)[g][0])
	var hw := width(id) * 0.5
	if g >= 200:
		return hw + CARGO_X + (g - 200) * 58.0          # (the freighters stand on the other side)
	if g == 100:
		return -hw - 42.0
	return -hw - (130.0 if id == "" else 200.0) - (g - 101) * 40.0 - (9.0 if id == "" and g > 102 else 0.0)          # (beyond the hangars of the island airports)

## hours from the gate to the gate (a game hour is two minutes)
static func block(a: String, b: String) -> float:
	return snappedf((340.0 + km(a, b) * 4.5) / 120.0, 0.05)

# ------------------------------------------------------------------ the timetable
## all flights of a day: {no, al, type, from, to, dep (hour), dur, g0, g1 (gates), ac, leg}
static func legs() -> Array:
	if _legs.is_empty():
		_make()
	if _rev != Wings.rev or not is_same(_src, Game.life):
		# the aeroplanes of the player join the timetable (another save: others)
		if not is_same(_src, Game.life):
			_src = Game.life
			Wings.paint()
		_rev = Wings.rev
		stamp += 1
		_all = _legs + Wings.legs()
		_by.clear()
		for l: Dictionary in _all:
			_by[int(l["ix"])] = l
	return _all

static var _all: Array = []
static var _by := {}
static var _rev := -1
static var _src: Dictionary = {}
static var stamp := 0
static var _busy0 := {}
static var _strip0 := {}

static func leg(ix: int) -> Dictionary:
	legs()
	return _by.get(ix, {})

## how many flights a day one aeroplane makes between two airports
static func turns(a: String, b: String) -> int:
	var bl := block(a, b)
	var k := 1
	while (24.0 - 2.0 * (k + 1) * bl) / (2.0 * (k + 1)) >= 1.7:
		k += 1
	return 2 * k

## the day of one more aeroplane between two airports: [{from, to, dep, dur, turn, g0}, …], [] when there is no room for it.
## `me`: the player's aeroplane that is planned anew (its old stops do not count)
static func plan(type: String, a: String, b: String, me := -1) -> Array:
	legs()
	var busy: Dictionary = _busy0.duplicate(true)
	var strip: Dictionary = _strip0.duplicate(true)
	for l: Dictionary in _all:
		if l.has("own") and int(l["own"]) != me:
			_take(l, busy, strip)
	for l2: Dictionary in Haul.legs():          # (the freighters of the player)
		_take(l2, busy, strip)
	var bl := block(a, b)
	var n := turns(a, b)
	while n >= 2:
		var turn := (24.0 - n * bl) / n
		for step in 120:
			var t0 := fposmod(6.0 + step * 0.2, 24.0)
			var gs := _fit(["MY", type, a, b], n, bl, turn, t0, busy, strip)
			if gs.is_empty():
				continue
			var out := []
			for i in n:
				out.append({"from": a if i % 2 == 0 else b, "to": b if i % 2 == 0 else a, "dep": fposmod(t0 + i * (bl + turn), 24.0), "dur": bl, "turn": turn, "g0": gs[i]})
			return out
		n -= 2
	return []

static func _take(l: Dictionary, busy: Dictionary, strip: Dictionary) -> void:
	var k := String(l["from"]) + ":" + str(int(l["g0"]))
	busy[k] = (busy.get(k, []) as Array) + [[float(l["dep"]) - float(l["turn"]), float(l["turn"])]]
	(strip[l["from"]] as Array).append(float(l["dep"]) + 0.75)
	(strip[l["to"]] as Array).append(float(l["dep"]) + float(l["dur"]) - 0.45)

static func _make() -> void:
	var busy := _busy0           # airport:gate -> [[from, to], …] hours on the clock face
	var strip := _strip0         # airport -> hours at which a runway is in use
	for p in PORTS:
		strip[p] = []
	var order := range(FLEET.size())
	order.sort_custom(func(a: int, b: int) -> bool:      # (the largest first: they fit only a few gates)
		var x: int = SIZE[TYPES[FLEET[a][1]]["gate"]]
		var y: int = SIZE[TYPES[FLEET[b][1]]["gate"]]
		return x > y or (x == y and a < b))
	var out := {}
	for ac: int in order:
		var f: Array = FLEET[ac]
		var bl := block(f[2], f[3])
		var n := turns(f[2], f[3])
		var turn := (24.0 - n * bl) / n
		var best := []
		for step in 240:
			var t0 := fposmod(6.0 + ac * 1.37 + step * 0.1, 24.0)
			var got := _fit(f, n, bl, turn, t0, busy, strip)
			if not got.is_empty():
				best = [t0, got]
				break
		if best.is_empty():
			push_warning("no gate for aeroplane %d" % ac)
			continue
		var gs: Array = best[1]
		for i in n:
			var dep := fposmod(float(best[0]) + i * (bl + turn), 24.0)
			var from: String = f[2 + i % 2]
			var to: String = f[2 + (i + 1) % 2]
			busy[from + ":" + str(gs[i])] = (busy.get(from + ":" + str(gs[i]), []) as Array) + [[dep - turn, turn]]
			(strip[from] as Array).append(dep + 0.75)
			(strip[to] as Array).append(dep + bl - 0.45)
			out["%d:%d" % [ac, i]] = {"ac": ac, "leg": i, "al": f[0], "type": f[1], "from": from, "to": to, "dep": dep, "dur": bl, "turn": turn, "g0": gs[i], "g1": gs[(i + 1) % n],
				"no": "%s %d%d%d" % [f[0], PORTS.find(from) + 1, (ac % 9) + 1, i + 1]}
	for ac2 in FLEET.size():
		for i2 in 12:
			if out.has("%d:%d" % [ac2, i2]):
				_legs.append(out["%d:%d" % [ac2, i2]])
	_legs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dep"]) < float(b["dep"]))
	for i3 in _legs.size():
		_legs[i3]["ix"] = i3

## gates for all the stops of an aeroplane that leaves first at t0, or [] when some gate or runway is taken
static func _fit(f: Array, n: int, bl: float, turn: float, t0: float, busy: Dictionary, strip: Dictionary) -> Array:
	var gs := []
	for i in n:
		var from: String = f[2 + i % 2]
		var to: String = f[2 + (i + 1) % 2]
		var dep := t0 + i * (bl + turn)
		for q: Array in [[from, dep + 0.75], [to, dep + bl - 0.45]]:
			for h: float in strip[q[0]]:
				var d := fposmod(float(q[1]) - h, 24.0)
				if minf(d, 24.0 - d) < 0.22:
					return []
		var g := -1
		var list := gates(from)
		var need: int = SIZE[TYPES[f[1]]["gate"]]
		for want in range(need, 3):          # the smallest gate that is large enough
			for j in list.size():
				if int(SIZE[list[j][1]]) != want:
					continue
				var free := true
				for b: Array in busy.get(from + ":" + str(j), []):
					var a := fposmod(dep - turn - float(b[0]), 24.0)      # (how long after its beginning ours begins)
					if a < float(b[1]) + 0.35 or a + turn + 0.35 > 24.0:
						free = false
						break
				if free:
					g = j
					break
			if g >= 0:
				break
		if g < 0:
			return []
		gs.append(g)
	return gs

static func now() -> float:
	return Game.day * 24.0 + Game.time_hours

## one flight of one day; "t0" and "t1" are hours since the first day
static func flight(day: int, ix: int) -> Dictionary:
	var f: Dictionary = leg(ix).duplicate()
	if f.is_empty():
		return f
	f["day"] = day
	f["key"] = "%d:%d" % [day, ix]
	f["late"] = late(day, ix)
	f["t0"] = day * 24.0 + float(f["dep"])
	f["t1"] = float(f["t0"]) + float(f["dur"])
	return f

static func by_key(key: String) -> Dictionary:
	var p := key.split(":")
	return flight(int(p[0]), int(p[1])) if p.size() == 2 else {}

## how many hours late it leaves: one in five, more in bad weather (that is written down, else it would change with every cloud)
static func late(day: int, ix: int) -> float:
	var h := absi(hash("late%d:%d" % [day, ix]))
	var l := 0.0
	if h % 100 < 18:
		l = snappedf(0.25 + float(h / 100 % 100) * 0.0075, 0.05)
	return maxf(l, float((st()["late"] as Dictionary).get("%d:%d" % [day, ix], 0.0)))

## departures from (or arrivals at) an airport after the moment t, the next first
static func board(id: String, t: float, count: int, arrivals := false, to := "*") -> Array:
	var out := []
	for d in range(int(t / 24.0) - 1, int(t / 24.0) + 9):
		for l: Dictionary in legs():
			if String(l["to"] if arrivals else l["from"]) != id or (to != "*" and String(l["from"] if arrivals else l["to"]) != to) or d * 24.0 + float(l["dep"]) < float(l.get("since", 0.0)):
				continue
			var f := flight(d, int(l["ix"]))
			if (float(f["t1"]) if arrivals else float(f["t0"])) + float(f["late"]) > t:
				out.append(f)
		if out.size() >= count and d >= int(t / 24.0):
			break
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (float(a["t1"]) if arrivals else float(a["t0"])) < (float(b["t1"]) if arrivals else float(b["t0"])))
	return out.slice(0, count)

## what the board says: [text, colour]
static func status(f: Dictionary, t := -1.0, arrival := false) -> Array:
	var n := now() if t < 0.0 else t
	var dep := float(f["t0"]) + float(f["late"])
	if arrival:
		var arr := float(f["t1"]) + float(f["late"])
		if n > arr:
			return ["Прибыл", Color(0.5, 0.9, 0.55)]
		if n > arr - 0.8:
			return ["Заходит на посадку", Color(0.98, 0.85, 0.4)]
		if n > dep:
			return ["В полёте", Color(0.6, 0.8, 1.0)]
		return ["Задержан до " + clock(arr), Color(1.0, 0.5, 0.35)] if float(f["late"]) > 0.0 else ["По расписанию", Color(0.8, 0.85, 0.9)]
	if n > dep:
		return ["Вылетел", Color(0.6, 0.65, 0.7)]
	if n > dep - 0.12:
		return ["Посадка закончена", Color(0.98, 0.55, 0.35)]
	if n > dep - BOARD:
		return ["ПОСАДКА", Color(0.45, 0.95, 0.5)]
	if float(f["late"]) > 0.0 and n > float(f["t0"]) - 6.0:
		return ["Задержан до " + clock(dep), Color(1.0, 0.5, 0.35)]
	if n > dep - OPEN:
		return ["Регистрация", Color(0.98, 0.85, 0.4)]
	return ["По расписанию", Color(0.8, 0.85, 0.9)]

static func clock(t: float) -> String:
	var h := fposmod(t, 24.0)
	return "%02d:%02d" % [int(h), int((h - int(h)) * 60.0 + 0.001)]

static func day_text(d: int) -> String:
	return "сегодня" if d == Game.day else ("завтра" if d == Game.day + 1 else "день %d" % d)

static func title(f: Dictionary) -> String:
	return "%s %s — %s" % [f["no"], PORT_NAME[f["from"]], PORT_NAME[f["to"]]]

# ------------------------------------------------------------------ seats
## all seats of a type: [{id, cls, row, x (across), z (from the first row's section), up, win, aisle}, …]; see Airliner for the metres
static func seat_list(type: String) -> Array:
	if _seats.has(type):
		return _seats[type]
	var out := []
	var row := 1
	for deck in 2:
		var secs: Array = TYPES[type]["deck" if deck == 0 else "up"]
		if deck == 1:
			row = 71
		for s: Array in secs:
			var n := 0
			for part: String in String(s[2]).split("-"):
				n += int(part)
			var letters := "ABCDEFGHJK"
			if n == 4 and String(s[2]) == "2-2":
				letters = "ACDF"
			elif n == 4:
				letters = "ADGK"
			elif n == 6 and String(s[2]) == "2-2-2":
				letters = "ACDGHK"
			elif n == 8:
				letters = "ACDEFGHK"
			elif n == 9:
				letters = "ABCDEFGHK"
			for r in int(s[1]):
				if row == 13:
					row += 1
				for i in n:
					out.append({"id": "%d%s" % [row, letters[i]], "cls": s[0], "row": row, "i": i, "n": n, "r": r, "up": deck == 1, "win": i == 0 or i == n - 1})
				row += 1
	_seats[type] = out
	return out

static var _seats := {}

static func seats_of(type: String, cls: String) -> int:
	return seat_list(type).filter(func(s: Dictionary) -> bool: return String(s["cls"]) == cls).size()

## 0..1: how many want to fly there on that day and hour
static func demand(f: Dictionary) -> float:
	if f.has("own"):
		return clampf(Wings.load_leg(f) * (0.92 + float(absi(hash("load" + String(f["key"]))) % 100) * 0.0016), 0.03, 1.0)
	var h := float(f["dep"])
	var k := 0.74 + 0.13 * sin((h - 5.0) / 24.0 * TAU)                      # (nobody likes to fly at three in the morning)
	if h > 7.0 and h < 10.0 or h > 16.0 and h < 20.0:
		k += 0.08
	if CityLife.weekend(int(f["day"])) or CityLife.weekend(int(f["day"]) + 1):
		k += 0.06
	k += season_k(f) - 1.0
	k += float(absi(hash("load" + String(f["key"]))) % 100) * 0.0022 - 0.11
	return clampf(k, 0.35, 1.0)

## islands are full of tourists in the winter, the volcano goes best in spring
static func season_k(f: Dictionary) -> float:
	var s := Season.of_day(int(f["day"]))
	var to := String(f["to"]) if String(f["to"]) != "" else String(f["from"])
	match to:
		"sapphire", "palma": return {"winter": 1.22, "summer": 1.08, "autumn": 0.94, "spring": 1.0}[s]
		"fuego": return {"winter": 1.05, "summer": 0.96, "autumn": 0.96, "spring": 1.12}[s]
	return {"winter": 1.0, "summer": 1.1, "autumn": 1.0, "spring": 1.0}[s]

## seats that others have: {id: true}; the farther the day, the fewer are sold yet
static func taken(f: Dictionary) -> Dictionary:
	var out := {}
	var left := clampf((float(f["t0"]) - now()) / 24.0, 0.0, 8.0)
	var share := demand(f) * (1.0 - 0.11 * left)
	var hs := hash("seat" + String(f["key"]))
	for s: Dictionary in seat_list(String(f["type"])):
		var x := float(absi(hash([hs, s["id"]])) % 1000) / 1000.0
		var k := share * (0.85 if String(s["cls"]) == "first" else (0.95 if String(s["cls"]) == "biz" else 1.0))
		if x < k:
			out[s["id"]] = true
	for t: Dictionary in tickets():
		if String(t["key"]) == String(f["key"]) and String(t["state"]) != "refunded":
			out.erase(t["seat"])
	return out

static func free_seats(f: Dictionary, cls: String) -> int:
	var tk := taken(f)
	var n := 0
	for s: Dictionary in seat_list(String(f["type"])):
		if String(s["cls"]) == cls and not tk.has(s["id"]):
			n += 1
	return n

# ------------------------------------------------------------------ what it costs
## the fare: the way, the class, the airline, the season, how full the aeroplane is, how early one buys, one's status
static func fare(f: Dictionary, cls: String) -> int:
	if f.has("own"):
		return 0          # (the owner)
	var p := 48.0 + km(f["from"], f["to"]) * 13.0
	p *= float(CLASS_K[cls]) * float(LINES[f["al"]]["k"]) * season_k(f)
	p *= {"a380": 1.12, "b787": 1.06, "a350": 1.08}.get(String(f["type"]), 1.0)
	p *= lerpf(0.78, 1.4, pow(demand(f), 2.0))
	p *= early_k(f)
	p *= 1.0 - float({"": 0.0, "silver": 0.05, "gold": 0.1, "platinum": 0.15}[status_of()])
	return maxi(29, int(snappedf(p, 1.0)))

static func early_k(f: Dictionary) -> float:
	var h := float(f["t0"]) - now()
	return 1.35 if h < 1.5 else (1.15 if h < 5.0 else (1.0 if h < 24.0 else (0.9 if h < 48.0 else (0.82 if h < 72.0 else 0.75))))

const BAG_PRICE := 35

# ------------------------------------------------------------------ the player's own flights
static func st() -> Dictionary:
	return Game.life["air"]

static func tickets() -> Array:
	return st()["tix"]

## the card of a frequent flyer: silver, gold, platinum
static func status_of() -> String:
	var m := int(st()["miles"])
	return "platinum" if m >= 12000 else ("gold" if m >= 5000 else ("silver" if m >= 1500 else ""))

const STATUS_NAME := {"": "Участник", "silver": "Серебряная карта", "gold": "Золотая карта", "platinum": "Платиновая карта"}

## buys a ticket; returns what is wrong or ""
static func buy(f: Dictionary, cls: String, seat := "") -> String:
	if now() > float(f["t0"]) + float(f["late"]) - CLOSE:
		return "Регистрация на этот рейс уже закрыта"
	if seat == "":
		seat = best_seat(f, cls)
	if seat == "" or taken(f).has(seat):
		return "В этом классе не осталось мест" if seat == "" else "Это место уже занято"
	for t: Dictionary in tickets():
		if String(t["key"]) == String(f["key"]) and String(t["state"]) in ["paid", "checked"]:
			return "На этот рейс у вас уже есть билет"
	var price := fare(f, cls)
	if price > 0 and not Game.spend(price, "Авиабилет " + String(f["no"])):
		return "Не хватает денег: нужно $%s" % Life.fmt(price)
	(st()["tix"] as Array).append({"key": f["key"], "no": f["no"], "al": f["al"], "type": f["type"], "from": f["from"], "to": f["to"], "t0": f["t0"], "t1": f["t1"], "g0": f["g0"], "g1": f["g1"],
		"cls": cls, "seat": seat, "price": price, "bags": 0, "state": "paid"})
	return ""

## the seat one gets without choosing: at a window if there is one, far from the lavatory
static func best_seat(f: Dictionary, cls: String) -> String:
	var tk := taken(f)
	var any := ""
	for s: Dictionary in seat_list(String(f["type"])):
		if String(s["cls"]) != cls or tk.has(s["id"]):
			continue
		if bool(s["win"]):
			return s["id"]
		if any == "":
			any = s["id"]
	return any

## 70 % back, everything when the flight is an hour late or more
static func back_money(t: Dictionary) -> int:
	var f := by_key(String(t["key"]))
	return int(t["price"]) if float(f.get("late", 0.0)) >= 1.0 else int(int(t["price"]) * 0.7)

static func refund(t: Dictionary) -> int:
	if not String(t["state"]) in ["paid", "checked"] or now() > float(t["t0"]) + late_of(t):
		return 0
	var m := back_money(t)
	t["state"] = "refunded"
	if int(t.get("bags", 0)) > 0:
		drop_bags(t, String(t["from"]))
	Game.add_money(m, "Возврат билета " + String(t["no"]))
	return m

static func late_of(t: Dictionary) -> float:
	var p := String(t["key"]).split(":")
	return late(int(p[0]), int(p[1])) if p.size() == 2 else 0.0

## the ticket the player will use next at this airport ("*": anywhere)
static func next_ticket(from := "*") -> Dictionary:
	var best := {}
	for t: Dictionary in tickets():
		if String(t["state"]) in ["paid", "checked"] and (from == "*" or String(t["from"]) == from):
			if best.is_empty() or float(t["t0"]) < float(best["t0"]):
				best = t
	return best

static func can_check_in(t: Dictionary) -> String:
	var dep := float(t["t0"]) + late_of(t)
	if String(t["state"]) != "paid":
		return "Вы уже зарегистрированы"
	if now() < dep - OPEN:
		return "Регистрация откроется в %s" % clock(dep - OPEN)
	if now() > dep - CLOSE:
		return "Регистрация закрыта"
	return ""

## tickets whose aeroplane has gone; returns those that were missed just now
static func tidy() -> Array:
	var out := []
	for t: Dictionary in tickets():
		var dep := float(t["t0"]) + late_of(t)
		if String(t["state"]) == "paid" and now() > dep - 0.1 or String(t["state"]) == "checked" and now() > dep + HOLD:
			t["state"] = "missed"
			if int(t.get("bags", 0)) > 0:
				drop_bags(t, String(t["from"]))
			out.append(t)
	while tickets().size() > 40:
		tickets().pop_front()
	var keep := {}
	for k: String in st()["late"]:
		if int(k.split(":")[0]) >= Game.day - 1:
			keep[k] = st()["late"][k]
	st()["late"] = keep
	return out

## the same, and the player hears of it
static func tidy_told(w: GameWorld) -> void:
	for t: Dictionary in tidy():
		w.hud.notify("Рейс %s улетел без вас." % t["no"], 5.0, Color(1.0, 0.6, 0.5))
		PhoneData.message("air", "Вы опоздали на рейс %s. Билет сгорел." % t["no"])

# ------------------------------------------------------------------ luggage
## weapons may not go into the cabin: they travel in the hold and wait at the belt (or at the lost-and-found) of the airport
static func pack(t: Dictionary) -> void:
	t["bags"] = maxi(int(t.get("bags", 0)), 1)
	var guns := {}
	for w in Game.weapons.keys():
		if String(w) != "fists":
			guns[w] = Game.weapons[w]
	if not guns.is_empty():
		(st()["bags"] as Array).append({"no": t["no"], "key": t["key"], "at": "", "guns": guns})
		for w2 in guns:
			Game.weapons.erase(w2)
		Game.current_weapon = "fists"
	else:
		(st()["bags"] as Array).append({"no": t["no"], "key": t["key"], "at": "", "guns": {}})

## the bags of a flight are put out at an airport
static func drop_bags(t: Dictionary, where: String) -> void:
	for b: Dictionary in st()["bags"]:
		if String(b["key"]) == String(t["key"]) and String(b["at"]) == "":
			b["at"] = "in:" + where

static func bags_at(where: String) -> Array:
	return (st()["bags"] as Array).filter(func(b: Dictionary) -> bool: return String(b["at"]) == "in:" + where)

static func take_bags(where: String) -> int:
	var n := 0
	for b: Dictionary in bags_at(where):
		for w in b["guns"]:
			if Game.weapons.has(w):
				Game.weapons[w] = int(Game.weapons[w]) + int(b["guns"][w])
			else:
				Game.weapons[w] = int(b["guns"][w])
		n += 1
	st()["bags"] = (st()["bags"] as Array).filter(func(b2: Dictionary) -> bool: return String(b2["at"]) != "in:" + where)
	return n

## the flight is over: miles, the count of countries, the bags on the belt
static func done(t: Dictionary) -> void:
	if String(t["state"]) == "done":
		return
	t["state"] = "done"
	var m := int(km(t["from"], t["to"]) * 25.0 * {"eco": 1.0, "biz": 2.0, "first": 3.0}[t["cls"]])
	st()["miles"] = int(st()["miles"]) + m
	st()["n"] = int(st()["n"]) + 1
	(st()["types"] as Dictionary)[t["type"]] = int((st()["types"] as Dictionary).get(t["type"], 0)) + 1
	(st()["ports"] as Dictionary)[String(t["to"]) if String(t["to"]) != "" else "main"] = true
	drop_bags(t, String(t["to"]))
