class_name Sea
extends RefCounted
## The ships in numbers: ports and berths, the ways between them over deep water, the timetable of the ferries and the
## cruise liners, tickets. Where a ship is follows from the timetable and the clock alone, so nothing has to be
## remembered: she lies at her berth, casts off, sails, comes alongside. The player's own fleet: Fleet.

const PORTS := ["", "aurora", "sapphire", "palma", "fuego"]
const DEEP := "deep"             # where the cargo ships come from: beyond the edge of the map
const DEEP_AT := Vector2(5200, 13900)
const QUAY_Z := 2690.0           # the quay wall of the main port
const QUAY_Y := 4.2
const PIER_Y := 2.2
const OUT := 85.0                # so far a ship moves away from the quay before she goes ahead
const SWAY := 42.0               # seconds for that
const HOUR := 120.0              # seconds of a game hour

## l, w: metres; h: the main deck above the water; v: metres a second; pax: passengers; sill: the door for people
const TYPES := {
	"ferry": {"name": "Паром «Мирадо 110»", "l": 110.0, "w": 18.0, "h": 9.0, "v": 22.0, "pax": 620, "cars": 90, "price": 16000000, "kind": "ferry", "crew": 26, "burn": 1.0,
		"text": "Машины на нижней палубе, салон с кафе, солнечная палуба"},
	"ferry_xl": {"name": "Паром «Мирадо 140»", "l": 136.0, "w": 22.0, "h": 9.0, "v": 24.0, "pax": 1050, "cars": 170, "price": 31000000, "kind": "ferry", "crew": 44, "burn": 1.7,
		"text": "Большой и быстрый: 170 машин и тысяча пассажиров"},
	"liner_s": {"name": "Лайнер «Бриз»", "l": 156.0, "w": 24.0, "h": 12.0, "v": 10.0, "pax": 720, "cars": 0, "price": 74000000, "kind": "liner", "crew": 250, "burn": 1.0,
		"text": "360 кают, ресторан, театр, бассейн"},
	"liner": {"name": "Лайнер «Океан»", "l": 204.0, "w": 28.0, "h": 12.0, "v": 10.0, "pax": 1900, "cars": 0, "price": 168000000, "kind": "liner", "crew": 780, "burn": 2.2,
		"text": "950 кают, два бассейна, театр, казино"},
	"yacht": {"name": "Яхта «Сирена 52»", "l": 52.0, "w": 9.6, "h": 4.4, "v": 17.0, "pax": 10, "cars": 0, "price": 19000000, "kind": "yacht", "crew": 9, "burn": 0.12,
		"text": "Салон, спальня хозяина, терраса с джакузи"},
	"yacht_xl": {"name": "Яхта «Империал 78»", "l": 78.0, "w": 13.0, "h": 4.4, "v": 19.0, "pax": 16, "cars": 0, "price": 62000000, "kind": "yacht", "crew": 22, "burn": 0.3,
		"text": "Вертолётная площадка на носу, большой салон, терраса"},
	"cargo": {"name": "Контейнеровоз", "l": 176.0, "w": 27.0, "h": 9.0, "v": 9.5, "pax": 0, "cars": 0, "price": 24000000, "kind": "cargo", "crew": 21, "burn": 1.4,
		"text": "1100 контейнеров"},
}
## the ships of the companies of the city: [id, type, name, company, hull, stripe, funnel]
const LINES := {"FR": {"name": "Паромы Мирадо", "hull": "f4f5f2", "line": "0f766e", "funnel": "f9c22e"}, "CR": {"name": "Атлантида Круиз", "hull": "f5f6f8", "line": "14284f", "funnel": "c62828"},
	"CG": {"name": "Залив Карго", "hull": "20344f", "line": "c0392b", "funnel": "e67e22"}}
const FERRIES := [["f1", "ferry", "Аврора Стар", "aurora", 8.0], ["f2", "ferry", "Сапфир Стар", "sapphire", 11.0], ["f3", "ferry_xl", "Королева Пальмы", "palma", 14.0], ["f4", "ferry", "Огненный Берег", "fuego", 19.0]]
const LINERS := [["c1", "liner", "Атлантида", ["", "aurora", "palma", "fuego", "sapphire"], 0], ["c2", "liner_s", "Млечный Путь", ["", "sapphire", "fuego", "palma", "aurora"], 0]]
const CARGO := [["g1", "cargo", "Залив Экспресс", 0], ["g2", "cargo", "Северный Ветер", 1]]
const CAST_OFF := 18.0           # the hour at which every liner leaves
const LONGEST := 13.0            # and she is there after so many hours at the latest
const CABINS := {"in": ["Внутренняя каюта", 1.0, "Без окна, тихо и недорого"], "sea": ["Каюта с балконом", 1.9, "Свой балкон над морем"], "suite": ["Люкс", 4.6, "Гостиная, большая терраса, дворецкий"]}

static func st() -> Dictionary:
	if not Game.life.has("sea"):
		Game.life["sea"] = {}
	var s: Dictionary = Game.life["sea"]
	for k: String in ["tix", "fleet", "yachts"]:
		if not s.has(k):
			s[k] = []
	if not s.has("co"):
		s["co"] = {}
	if not s.has("next"):
		s["next"] = 1
	return s

static func has() -> bool:
	return Game.life.has("sea")

static func now() -> float:
	return Air.now()

static func gen() -> WorldGen:
	return GameWorld.gen_ref

static func port_name(p: String) -> String:
	return String(Air.PORT_NAME[p]) if p != DEEP else "Открытый океан"

static func kind(t: String) -> String:
	return TYPES[t]["kind"]

# ------------------------------------------------------------------ berths
## the frame of a port: X along the quay, +Z out to the sea, the origin on the edge, y = 0 the water
static func frame(p: String) -> Transform3D:
	if _fr.has(p):
		return _fr[p]
	var t := Transform3D(Basis(), Vector3(0, 0, QUAY_Z))
	if p != "":
		var q := IsleBuild.pier(gen(), p)
		t = Transform3D(Basis(Vector3.UP, float(q["yaw"])), Vector3((q["p"] as Vector2).x, 0, (q["p"] as Vector2).y)) * Transform3D(Basis(), Vector3(0, 0, float(q["len"]) + 22.0))
	_fr[p] = t
	return t
static var _fr := {}

static func quay_y(p: String) -> float:
	return QUAY_Y if p == "" else PIER_Y

## berths: F0… for ferries, L0… for liners, A0… at anchor in the roads (a launch brings the people), Y0… for yachts, G0… cargo.
## [middle of the ship along the quay, how far out her side is]
static func berth(p: String, b: String) -> Vector2:
	var i := int(b.substr(1))
	if p == "":
		match b[0]:
			"L": return Vector2([1470.0, 1125.0][i], 2.0)
			"F": return Vector2([1645.0, 1785.0, 1925.0, 1298.0][i], 2.0)
			"G": return Vector2([870.0, 160.0][i], 2.0)
			"Y": return Vector2([2032.0, 696.0, 250.0][i], 1.5)
			"E": return Vector2(1000.0, 1.5)
			"A": return Vector2(1720.0 - 320.0 * (i % 2), 560.0 + 240.0 * (i / 2))
	match b[0]:
		"L": return Vector2(112.0, 2.0)
		"F": return Vector2(-72.0, 2.0)
		"Y": return Vector2(-150.0 + 110.0 * i, 190.0)
	return Vector2(120.0 - 330.0 * (i % 2), 420.0 + 260.0 * (i / 2))

static func berths(p: String, l: String) -> int:
	return {"L": 2, "F": 4, "G": 2, "Y": 3, "A": 5}[l] if p == "" else {"L": 1, "F": 1, "G": 0, "Y": 3, "A": 5}[l]

## lies out in the roads: a launch brings the people
static func anchored(p: String, b: String) -> bool:
	return b[0] == "A" or b[0] == "Y" and p != ""

## a ship at her berth, `off` metres out: her bow (local −Z) looks along the quay (the main port: west, else to +X)
static func moored(p: String, b: String, t: String, off := 0.0) -> Transform3D:
	var q := berth(p, b)
	return frame(p) * Transform3D(Basis(Vector3.UP, PI * 0.5 if p == "" else -PI * 0.5), Vector3(q.x, 0, q.y + float(TYPES[t]["w"]) * 0.5 + off))

## which side of the ship is at the quay: −1 port, 1 starboard (local X)
static func quay_side(p: String) -> float:
	return 1.0 if p == "" else -1.0

# ------------------------------------------------------------------ the ways
const STEP := 300.0
static var _grid: AStarGrid2D
static var _ways := {}

const ROADS := Rect2(1240.0, 3130.0, 640.0, 1050.0)     # where the big ships lie at anchor off the city

static func _sea_ok(x: float, z: float, r: float) -> bool:
	if ROADS.has_point(Vector2(x, z)):
		return false
	for a in 8:
		var q := Vector2.from_angle(TAU * a / 8.0) * r
		if gen().height_at(x + q.x, z + q.y) > -8.0:
			return false
	# (the bridge to Laguna and the shallows around it)
	return gen().height_at(x, z) < -8.0 and not (absf(z) < 500.0 and x > 1900.0 and x < 3600.0)

static func _lanes() -> AStarGrid2D:
	if _grid == null:
		_grid = AStarGrid2D.new()
		_grid.region = Rect2i(-56, -48, 112, 98)
		_grid.cell_size = Vector2(STEP, STEP)
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
		for x in range(-56, 56):
			for z in range(-48, 50):
				if not _sea_ok(x * STEP, z * STEP, 380.0):
					_grid.set_point_solid(Vector2i(x, z))
	return _grid

static func _cell(p: Vector2) -> Vector2i:
	var c := Vector2i((p / STEP).round())
	var g := _lanes()
	for r in 12:
		var best := Vector2i(999, 999)
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var q := c + Vector2i(dx, dz)
				if maxi(absi(dx), absi(dz)) == r and g.is_in_boundsv(q) and not g.is_point_solid(q) and Vector2(q).distance_to(p / STEP) < Vector2(best).distance_to(p / STEP):
					best = q
		if best.x != 999:
			return best
	return c

static func _clear(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 150.0) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if not _sea_ok(p.x, p.y, 300.0):
			return false
	return true

## the way from a berth to another: {pts (every 20 m), ln, a, b (where she lies)}. The bow keeps its direction at both ends
static func way(a: String, ba: String, b: String, bb: String, t: String) -> Dictionary:
	var key := "%s.%s.%s.%s.%s" % [a, ba, b, bb, t]
	if _ways.has(key):
		return _ways[key]
	var raw := PackedVector2Array()
	var e0 := _ends(a, ba, t, 1.0)
	var e1 := _ends(b, bb, t, -1.0)
	e1.reverse()
	# (first round to the first mark, in a wide curve, and out of the last one likewise)
	var path := _lanes().get_id_path(_cell(e0[-1]), _cell(e1[0]))
	var q0 := Vector2(path[mini(3, path.size() - 1)]) * STEP if path.size() > 5 else e1[0]
	var q1 := Vector2(path[maxi(path.size() - 4, 0)]) * STEP if path.size() > 5 else e0[-1]
	_round(e0, q0)
	e1.reverse()
	_round(e1, q1)
	e1.reverse()
	raw.append_array(e0)
	var mid := PackedVector2Array([e0[-1]])
	for c in _lanes().get_id_path(_cell(e0[-1]), _cell(e1[0])):
		mid.append(Vector2(c) * STEP)
	mid.append(e1[0])
	# (straight on where nothing is in the way)
	var i := 0
	while i < mid.size() - 1:
		var j := mid.size() - 1
		while j > i + 1 and not _clear(mid[i], mid[j]):
			j -= 1
		if j < mid.size() - 1:
			raw.append(mid[j])
		i = j
	raw.append_array(e1)
	var pts := _even(raw, 20.0)
	# keep to the right of one another out at sea
	var side := PackedVector2Array(pts)
	for k in range(1, pts.size() - 1):
		var d := (pts[k + 1] - pts[k - 1]).normalized()
		var w := smoothstep(30.0, 90.0, minf(k, pts.size() - 1 - k))
		side[k] = pts[k] + Vector2(-d.y, d.x) * 70.0 * w
	pts = side
	var fix := 7
	for pass_ in 12:
		var q := PackedVector2Array(pts)
		var sum := Vector2.ZERO
		var pre := PackedVector2Array([Vector2.ZERO])
		for p in pts:
			sum += p
			pre.append(sum)
		for k in range(fix, pts.size() - fix):
			var r := mini(16, mini(k - fix, pts.size() - 1 - fix - k))
			q[k] = (pre[k + r + 1] - pre[k - r]) / float(2 * r + 1)
		pts = q
	pts = _even(pts, 20.0)
	var out := {"pts": pts, "ln": (pts.size() - 1) * 20.0, "a": moored(a, ba, t) if a != DEEP else Transform3D(), "b": moored(b, bb, t) if b != DEEP else Transform3D(), "da": a == DEEP, "db": b == DEEP}
	_ways[key] = out
	return out

## a curve of 380 m from the end of this way towards q
static func _round(p: PackedVector2Array, q: Vector2) -> void:
	if p.size() < 2:
		return
	var h := (p[-1] - p[-2]).angle()
	for i in 24:
		var d := wrapf((q - p[-1]).angle() - h, -PI, PI)
		if absf(d) < 0.3:
			return
		h += signf(d) * minf(absf(d), 0.27)
		p.append(p[-1] + Vector2.from_angle(h) * 100.0)

static func _ends(p: String, b: String, t: String, sgn: float) -> PackedVector2Array:
	if p == DEEP:
		return PackedVector2Array([DEEP_AT + Vector2(0, 0 if sgn > 0.0 else 300)])
	var x := moored(p, b, t, OUT if p != "sapphire" else 150.0)
	var f := -x.basis.z * sgn
	var o := frame(p).basis.z
	var out := PackedVector2Array()
	for q: Array in [[0.0, 0.0], [340.0, 0.0], [560.0, 90.0], [740.0, 300.0], [820.0, 640.0]]:
		var v := x.origin + f * float(q[0]) + o * float(q[1])
		out.append(Vector2(v.x, v.z))
	return out

static func _even(p: PackedVector2Array, d: float) -> PackedVector2Array:
	var total := 0.0
	for i in p.size() - 1:
		total += p[i].distance_to(p[i + 1])
	var n := maxi(int(round(total / d)), 2)
	var out := PackedVector2Array()
	var i2 := 0
	var at := 0.0
	for k in n + 1:
		var goal := total * k / n
		while i2 < p.size() - 2 and at + p[i2].distance_to(p[i2 + 1]) < goal:
			at += p[i2].distance_to(p[i2 + 1])
			i2 += 1
		out.append(p[i2].lerp(p[i2 + 1], clampf((goal - at) / maxf(p[i2].distance_to(p[i2 + 1]), 0.001), 0.0, 1.0)))
	return out

const ACC := 0.14                # metres a second squared
## seconds from quay to quay with the speed v
static func secs(w: Dictionary, v: float) -> float:
	return (0.0 if bool(w["da"]) else SWAY) + (0.0 if bool(w["db"]) else SWAY) + float(w["ln"]) / v + v / ACC

## where she is `x` seconds after casting off: {xf, v}
static func sail(w: Dictionary, v: float, x: float) -> Dictionary:
	var t := secs(w, v)
	x = clampf(x, 0.0, t)
	var pts: PackedVector2Array = w["pts"]
	var s0 := 0.0 if bool(w["da"]) else SWAY
	var s1 := 0.0 if bool(w["db"]) else SWAY
	if x < s0 and s0 > 0.0:
		var k := smoothstep(0.0, 1.0, x / s0)
		var a: Transform3D = w["a"]
		return {"xf": Transform3D(a.basis, a.origin.lerp(Vector3(pts[0].x, 0, pts[0].y), k)), "v": 1.0, "s": 0.0}
	if x > t - s1 and s1 > 0.0:
		var k2 := smoothstep(0.0, 1.0, (t - x) / s1)
		var b: Transform3D = w["b"]
		var e := pts[pts.size() - 1]
		return {"xf": Transform3D(b.basis, b.origin.lerp(Vector3(e.x, 0, e.y), k2)), "v": 1.0, "s": float(w["ln"])}
	var y := x - s0
	var tr := t - s0 - s1
	var ta := v / ACC
	var s := 0.0
	var vv := v
	if y < ta:
		s = 0.5 * ACC * y * y
		vv = ACC * y
	elif y > tr - ta:
		s = float(w["ln"]) - 0.5 * ACC * (tr - y) * (tr - y)
		vv = ACC * (tr - y)
	else:
		s = 0.5 * v * ta + v * (y - ta)
	var ks := clampf(s / float(w["ln"]), 0.0, 1.0) * (pts.size() - 1)
	var i := mini(int(ks), pts.size() - 2)
	var p := pts[i].lerp(pts[i + 1], ks - i)
	var d0 := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
	var d1 := (pts[mini(i + 2, pts.size() - 1)] - pts[i]).normalized()
	var d := d0.lerp(d1, ks - i).normalized()
	return {"xf": Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), Vector3(p.x, 0, p.y)), "v": maxf(vv, 0.3), "s": s}

## kilometres by sea
static func km(a: String, b: String) -> float:
	var k := a + "|" + b if a < b else b + "|" + a
	if not _km.has(k):
		_km[k] = float(way(a, "F0", b, "F0", "ferry")["ln"]) / 1000.0
	return _km[k]
static var _km := {}

# ------------------------------------------------------------------ the timetable
static var _legs := {}           # ship -> its legs of a day (ferries) or of a round (liners)
static var _own := -1

## ships of everybody: {id, t, nm, line (its colours), own}
static func ships() -> Array:
	if _own != Fleet.rev or not is_same(_src, Game.life):
		_own = Fleet.rev
		_src = Game.life
		_list.clear()
		for k: String in _legs.keys():
			if k.begins_with("m"):
				_legs.erase(k)
		for f: Array in FERRIES:
			_list.append({"id": f[0], "t": f[1], "nm": f[2], "line": "FR"})
		for c: Array in LINERS:
			_list.append({"id": c[0], "t": c[1], "nm": c[2], "line": "CR"})
		for g: Array in CARGO:
			_list.append({"id": g[0], "t": g[1], "nm": g[2], "line": "CG"})
		_list.append_array(Fleet.ships())
	return _list
static var _list: Array = []
static var _src: Dictionary = {}

static func ship(id: String) -> Dictionary:
	for s: Dictionary in ships():
		if String(s["id"]) == id:
			return s
	return {}

static func look(s: Dictionary) -> Dictionary:
	return s["look"] if s.has("look") else LINES[s["line"]]

static func _leg(a: String, ba: String, b: String, bb: String, t: String, day: int, dep: float, v: float) -> Dictionary:
	var w := way(a, ba, b, bb, t)
	return {"from": a, "ba": ba, "to": b, "bb": bb, "day": day, "dep": dep, "v": v, "dur": secs(w, v) / HOUR, "t": t}

## the round trips of a ferry: she goes to and fro all day; as many as fit
static func ferry_legs(t: String, a: String, b: String, first: float, ba: String, bb: String) -> Array:
	var v: float = TYPES[t]["v"]
	var d := secs(way(a, ba, b, bb, t), v) / HOUR
	var d2 := secs(way(b, bb, a, ba, t), v) / HOUR
	var n := clampi(int(24.0 / (d + d2 + 2.0)), 1, 4)
	var out := []
	for i in n:
		var t0 := first + 24.0 / n * i
		out.append({"from": a, "ba": ba, "to": b, "bb": bb, "day": 0, "dep": fposmod(t0, 24.0), "v": v, "dur": d, "t": t})
		out.append({"from": b, "ba": bb, "to": a, "bb": ba, "day": 0, "dep": fposmod(t0 + d + 1.0, 24.0), "v": v, "dur": d2, "t": t})
	return out

## {p: how many days a round takes, l: legs [{from, ba, to, bb, day (of the round), dep, v, dur}]}
static func plan(id: String) -> Dictionary:
	ships()
	if _legs.has(id):
		return _legs[id]
	var out := {"p": 1, "l": [], "ph": 0}
	if id.begins_with("m"):
		out = Fleet.plan(id)
	else:
		for f: Array in FERRIES:
			if f[0] == id:
				out["l"] = ferry_legs(f[1], "", f[3], f[4], ["F0", "F1", "F2", "F3"][FERRIES.find(f)], "F0")
		for c: Array in LINERS:
			if c[0] == id:
				out = round_trip(c[1], c[3], c[4], func(p: String, _d: int) -> String: return ["L0", "A4"][LINERS.find(c)] if p == "" else "L0")
		for g: Array in CARGO:
			if g[0] == id:
				out = freighter(g[1], "G0", int(g[3]))
	_legs[id] = out
	return out

## a cargo ship: from beyond the sea, a day at the quay, back again
static func freighter(t: String, b: String, ph: int) -> Dictionary:
	return {"p": 2, "l": [_leg(DEEP, "", "", b, t, 0, 19.5 + ph, TYPES[t]["v"]), _leg("", b, DEEP, "", t, 1, 23.0, TYPES[t]["v"])], "ph": ph}

## a liner's round: every evening at six on to the next port
static func round_trip(t: String, stops: Array, phase: int, where_: Callable) -> Dictionary:
	var l := []
	for i in stops.size():
		var a := String(stops[i])
		var b := String(stops[(i + 1) % stops.size()])
		var ba: String = where_.call(a, i)
		var bb: String = where_.call(b, (i + 1) % stops.size())
		var v := maxf(TYPES[t]["v"], float(way(a, ba, b, bb, t)["ln"]) / (LONGEST * HOUR - 2.0 * SWAY - 110.0))
		l.append(_leg(a, ba, b, bb, t, i, CAST_OFF, v))
	return {"p": stops.size(), "l": l, "ph": phase}

## the departures of a ship from the hour `n` on, the running one too: [{…leg, t0, t1, ship, key}]
static func calls(id: String, n: float, most := 4) -> Array:
	var pl := plan(id)
	var out := []
	var l: Array = pl["l"]
	if l.is_empty():
		return out
	var p := int(pl["p"])
	var d0 := int(floor(n / 24.0)) - 2
	for d in range(d0, d0 + 3 + most * p):
		for i in l.size():
			var g: Dictionary = l[i]
			if posmod(d + int(pl["ph"]), p) != int(g["day"]):
				continue
			var t0: float = d * 24.0 + float(g["dep"])
			if t0 + float(g["dur"]) < n or t0 < float(pl.get("since", -1e9)):
				continue
			var q := g.duplicate()
			q["t0"] = t0
			q["t1"] = t0 + float(g["dur"])
			q["ship"] = id
			q["key"] = "%s:%d:%d" % [id, d, i]
			out.append(q)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t0"]) < float(b["t0"]))
	return out.slice(0, most)

static var _cur := {}
static var _cur_rev := -1
## where a ship is now: {leg, x (seconds since casting off; < 0: still at her berth), at, b, xf, v, until}
static func where(id: String, n: float) -> Dictionary:
	var g: Dictionary = _cur.get(id, {})
	if g.is_empty() or n < float(g["lo"]) or n > float(g["t1"]) or _cur_rev != Fleet.rev:
		if _cur_rev != Fleet.rev:
			_cur.clear()
			_cur_rev = Fleet.rev
		var c := calls(id, n, 1)
		if c.is_empty():
			return Fleet.idle(id)
		g = c[0]
		g["lo"] = n
		_cur[id] = g
	var t: String = g["t"]
	if n < float(g["t0"]):
		if String(g["from"]) == DEEP:
			return {}
		return {"leg": g, "x": -1.0, "at": g["from"], "b": g["ba"], "xf": moored(g["from"], g["ba"], t), "v": 0.0, "until": g["t0"]}
	var x := (n - float(g["t0"])) * HOUR
	var s := sail(way(g["from"], g["ba"], g["to"], g["bb"], t), g["v"], x)
	return {"leg": g, "x": x, "at": "", "b": "", "xf": s["xf"], "v": s["v"], "until": g["t1"], "s": s["s"]}

static func at_berth(q: Dictionary) -> bool:
	return not q.is_empty() and float(q["x"]) < 0.0

# ------------------------------------------------------------------ the board and tickets
## departures from a port in the next `hours`: ferries and liners, sorted
static func board(p: String, n: float, hours := 24.0) -> Array:
	var out := []
	for s: Dictionary in ships():
		if kind(s["t"]) == "cargo" or kind(s["t"]) == "yacht":
			continue
		for c: Dictionary in calls(s["id"], n, 6):
			if String(c["from"]) == p and float(c["t0"]) > n and float(c["t0"]) < n + hours:
				out.append(c)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t0"]) < float(b["t0"]))
	return out

static func tickets() -> Array:
	return st()["tix"] if has() else []

static func fare(c: Dictionary, car := false) -> int:
	if Fleet.mine(c["ship"]):
		return 0
	return int(snappedf(14.0 + km(c["from"], c["to"]) * 2.4, 1.0)) + (int(snappedf(30.0 + km(c["from"], c["to"]) * 5.0, 5.0)) if car else 0)

static func night(cab: String, t: String) -> int:
	return int(snappedf((165.0 if t == "liner" else 155.0) * float(CABINS[cab][1]), 5.0))

## a passage by ferry; car: with the car he sits in
static func buy(c: Dictionary, car := false) -> String:
	for q: Dictionary in tickets():
		if String(q["key"]) == String(c["key"]) and String(q["state"]) != "used" and bool(q.get("car", false)) == car:
			return "Билет на этот рейс у вас уже есть."
	var f := fare(c, car)
	if not Game.spend(f, "Паром: %s — %s" % [port_name(c["from"]), port_name(c["to"])]):
		return "Нужно $%s." % Life.fmt(f)
	_put({"key": c["key"], "ship": c["ship"], "from": c["from"], "to": c["to"], "t0": c["t0"], "t1": c["t1"], "cab": "", "car": car, "paid": f, "state": "paid"})
	return ""

## the ports of a cruise from a departure on: [{port, t (arrival), key}], as many as the round has
static func stops(c: Dictionary) -> Array:
	var out := []
	for q: Dictionary in calls(c["ship"], float(c["t0"]) + 0.01, int(plan(c["ship"])["p"])):
		out.append({"port": q["to"], "t": q["t1"]})
	return out

static func cruise_price(c: Dictionary, nights: int, cab: String) -> int:
	return 0 if Fleet.mine(c["ship"]) else int(night(cab, c["t"]) * nights * (1.0 if nights < 3 else 0.9))

## a cruise: from this departure so many nights on
static func book(c: Dictionary, nights: int, cab: String) -> String:
	for q: Dictionary in tickets():
		if String(q["state"]) in ["paid", "aboard"] and String(q["cab"]) != "" and float(q["t1"]) > float(c["t0"]) and float(q["t0"]) < float(stops(c)[nights - 1]["t"]):
			return "На эти дни у вас уже есть круиз."
	var f := cruise_price(c, nights, cab)
	if not Game.spend(f, "Круиз: «%s»" % String(ship(c["ship"])["nm"])):
		return "Нужно $%s." % Life.fmt(f)
	var e: Dictionary = stops(c)[nights - 1]
	_put({"key": c["key"], "ship": c["ship"], "from": c["from"], "to": e["port"], "t0": c["t0"], "t1": e["t"], "cab": cab, "car": false, "paid": f, "state": "paid", "nights": nights, "no": 400 + absi(hash(c["key"])) % 90 * 2 + 3})
	return ""

static func _put(t: Dictionary) -> void:
	var l: Array = st()["tix"]
	l.push_front(t)
	while l.size() > 12:
		l.pop_back()
	Progress.count("sea_tickets")

## the ticket with which one may go aboard this ship now
static func ticket_for(id: String, n: float) -> Dictionary:
	for q: Dictionary in tickets():
		if String(q["ship"]) == id and String(q["state"]) in ["paid", "aboard"] and n < float(q["t1"]) and n > float(q["t0"]) - 24.0:
			return q
	return {}

## what is left of a ticket that is not used: most of the money before she leaves, nothing afterwards
static func cancel(t: Dictionary) -> String:
	if now() > float(t["t0"]) - 0.1 or String(t["state"]) != "paid":
		return "Корабль уже ушёл."
	t["state"] = "back"
	if int(t["paid"]) > 0:
		Bank.credit(int(int(t["paid"]) * 0.8), "Возврат билета на корабль")
	return ""

static func sweep() -> void:
	for q: Dictionary in tickets():
		if String(q["state"]) in ["paid", "aboard"] and now() > float(q["t1"]) + 0.5:
			q["state"] = "used" if String(q["state"]) == "aboard" else "missed"

static func when(t: float) -> String:
	var d := int(floor(t / 24.0)) - Game.day
	var h := PhoneData.time_text(fposmod(t, 24.0))
	return ["сегодня в %s", "завтра в %s"][d] % h if d >= 0 and d < 2 else "день %d, %s" % [int(floor(t / 24.0)), h]
