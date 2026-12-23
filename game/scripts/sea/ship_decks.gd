class_name ShipDecks
extends RefCounted
## Where one can walk aboard: lobby, promenade, restaurant, theatre, cabins and the lido of a liner; the car deck, the
## saloon and the sun deck of a ferry; saloon, bedroom and terrace of a yacht. Every solid box that is built is also an
## obstacle or a floor, in the frame of the ship: she may move as she likes.

class Walk extends StaticCollider:
	var boxes: Array[AABB] = []
	var ramps: Array = []          # [Rect2 (x, z), y at its beginning (z), y at its end]
	var grid := {}                 # z / 6 -> indices
	func _init() -> void:
		super(RID(), 0)
	func add_box(xf: Transform3D, size: Vector3) -> int:
		var a := xf * AABB(-size * 0.5, size)
		boxes.append(a)
		for i in range(floori((a.position.z - 0.5) / 6.0), floori((a.end.z + 0.5) / 6.0) + 1):
			if not grid.has(i):
				grid[i] = []
			(grid[i] as Array).append(boxes.size() - 1)
		return boxes.size() - 1
	func add_cyl(pos: Vector3, radius: float, h: float) -> int:
		return add_box(Transform3D(Basis(), pos + Vector3(0, h * 0.5, 0)), Vector3(radius * 1.8, h, radius * 1.8))
	func _near(z: float) -> Array:
		return grid.get(floori(z / 6.0), [])
	## the floor under a point, not higher than a step above y (−999: none)
	func floor_at(x: float, y: float, z: float, r := 0.0) -> float:
		var best := -999.0
		for q: Array in ramps:
			var rc: Rect2 = q[0]
			if rc.has_point(Vector2(x, z)):
				var h := lerpf(q[1], q[2], (z - rc.position.y) / rc.size.y)
				if h < y + 0.75 and h > best:
					best = h
		for i: int in _near(z):
			var b := boxes[i]
			if b.end.y < y + 0.5 and b.end.y > best and x > b.position.x - r and x < b.end.x + r and z > b.position.z - r and z < b.end.z + r:
				best = b.end.y
		return best
	func hits(x: float, y0: float, y1: float, z: float, r: float) -> bool:
		for i: int in _near(z):
			var b := boxes[i]
			if b.end.y > y0 and b.position.y < y1 and x > b.position.x - r and x < b.end.x + r and z > b.position.z - r and z < b.end.z + r:
				return true
		return false
	## a step: along both axes, one of them, or none
	func go(p: Vector3, d: Vector3) -> Vector3:
		var n := maxi(int(ceilf(Vector2(d.x, d.z).length() / 0.12)), 1)
		for i in n:
			for v: Vector3 in [Vector3(d.x, 0, d.z), Vector3(d.x, 0, 0), Vector3(0, 0, d.z)]:
				var q := p + v / n
				var f := floor_at(q.x, p.y, q.z)
				if f > p.y - 0.7 and not hits(q.x, maxf(f, p.y) + 0.45, f + 1.65, q.z, 0.27):
					p = Vector3(q.x, f, q.z)
					break
		return p

const F := 0.02
var type: String
var sp: Dictionary
var kit: BuildKit
var walk: Walk
var acts: Array = []             # {id, p, r, text}: what one can do where
var seats: Array = []            # {p, yaw, anim, what}: to sit or lie, also for the passengers
var spots: Array = []            # {p, yaw, anim, role}: where the crew stands
var strolls: Array = []          # [a, b]: people who walk to and fro
var levels: Array = []           # [name, where the lift stops]
var start := Vector3.ZERO        # where one comes in
var pool := Rect2()              # the water of the pool
var pool_y := 0.0
var cabs := {}                   # class -> {rect, bed, door}
var cars: Array = []             # places on the car deck {p, yaw}
var outdoor: Array = []          # AABBs under the open sky
static var _wood := Color(0.62, 0.45, 0.29)

func _init(t: String, look: Dictionary) -> void:
	type = t
	sp = Sea.TYPES.get(t, {"kind": ""})
	walk = Walk.new()
	walk.free_all()
	kit = BuildKit.new(Transform3D(), walk)
	kit.indoor = true
	match String(sp["kind"]):
		"liner": _liner(look)
		"ferry": _ferry(look)
		"yacht": _yacht(look)

func finish() -> Node3D:
	return kit.finish()

func act(id: String, p: Vector3, text: String, r := 1.6) -> void:
	acts.append({"id": id, "p": p, "r": r, "text": text})

func _inv(mn: Vector3, mx: Vector3) -> void:
	walk.add_box(Transform3D(Basis(), (mn + mx) * 0.5), (mx - mn).abs())

## a room's floor and ceiling
func _room(r: Rect2, y: float, h: float, floor_c: Color, ceil_c := Color(0.93, 0.93, 0.92), hole := Rect2()) -> void:
	kit.flat(r, y + 0.035, floor_c)
	for q: Rect2 in ([r] if hole.size.x <= 0.0 else [Rect2(r.position, Vector2(r.size.x, hole.position.y - r.position.y)), Rect2(r.position.x, hole.end.y, r.size.x, r.end.y - hole.end.y),
			Rect2(r.position.x, hole.position.y, hole.position.x - r.position.x, hole.size.y), Rect2(hole.end.x, hole.position.y, r.end.x - hole.end.x, hole.size.y)]):
		kit.box(Vector3(q.position.x, y + h, q.position.y), Vector3(q.end.x, y + h + 0.1, q.end.y), ceil_c)

func _spot_light(p: Vector3, c := Color(1.0, 0.9, 0.76)) -> void:
	kit.glow(p + Vector3(-0.3, -0.04, -0.3), p + Vector3(0.3, 0.0, 0.3), c)

func _lamp(p: Vector3, reach := 14.0, power := 1.1, c := Color(1.0, 0.9, 0.78)) -> void:
	kit.lamp(p, reach, power, c)
	(kit.lamps.back() as OmniLight3D).visible = true

func _table(p: Vector3, c: Color, chairs := 4, cloth := Color.WHITE) -> void:
	kit.cyl(p, p + Vector3(0, 0.72, 0), 0.06, Color(0.3, 0.3, 0.32), "metal")
	kit.cyl(p + Vector3(0, 0.72, 0), p + Vector3(0, 0.77, 0), 0.48, cloth, "gloss", 14, true)
	for i in chairs:
		var a := TAU * i / chairs + 0.4
		var q := p + Vector3(sin(a) * 0.95, 0, cos(a) * 0.95)
		chair(q, a, c)

func chair(p: Vector3, yaw: float, c: Color) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.42, 0)), Vector3(0.46, 0.09, 0.46), c)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.72, 0.21)), Vector3(0.46, 0.55, 0.06), c)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.2, 0)), Vector3(0.08, 0.4, 0.08), Color(0.3, 0.3, 0.32))
	seats.append({"p": p, "yaw": yaw, "anim": "sit", "what": "chair"})

func sofa(p: Vector3, yaw: float, w: float, c: Color) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.22, 0)), Vector3(w, 0.44, 0.85), c, true)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.62, 0.34)), Vector3(w, 0.5, 0.2), c * 0.92)
	for s: float in [-1.0, 1.0]:
		kit.box_t(t * Transform3D(Basis(), Vector3(s * (w * 0.5 - 0.09), 0.5, 0)), Vector3(0.18, 0.28, 0.85), c * 0.92)
	for i in maxi(int(w / 1.0), 1):
		seats.append({"p": t * Vector3(-w * 0.5 + (i + 0.5) * w / maxi(int(w / 1.0), 1), 0, -0.1), "yaw": yaw, "anim": "sit", "what": "sofa"})

func bed(p: Vector3, yaw: float, w: float, c: Color) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.25, 0)), Vector3(w, 0.5, 2.1), Color(0.95, 0.95, 0.94), true)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.52, -0.35)), Vector3(w + 0.04, 0.06, 1.4), c)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.75, 1.1)), Vector3(w + 0.2, 1.1, 0.1), c * 0.7)
	for s: float in ([-1.0, 1.0] if w > 1.3 else [0.0]):
		kit.box_t(t * Transform3D(Basis(), Vector3(s * w * 0.24, 0.57, 0.75)), Vector3(0.6, 0.14, 0.4), Color.WHITE)

func lounger(p: Vector3, yaw: float, c := Color(0.2, 0.55, 0.75)) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.3, -0.25)), Vector3(0.62, 0.08, 1.35), c, true)
	kit.box_t(t * Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(0, 0.48, 0.68)), Vector3(0.62, 0.08, 0.7), c)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.14, -0.2)), Vector3(0.5, 0.24, 1.2), Color(0.95, 0.95, 0.95))
	seats.append({"p": p + Vector3(0, 0.02, 0), "yaw": yaw, "anim": "sunbathe", "what": "lounger"})

func bar(p0: Vector3, p1: Vector3, c: Color, id: String, text: String, back := 1.0) -> void:
	# a counter along X; the barman behind it
	kit.box(p0 + Vector3(0, 0, -0.3), p1 + Vector3(0, 1.08, 0.3), c)
	kit.box(Vector3(p0.x - 0.05, p0.y + 1.08, p0.z - 0.38), Vector3(p1.x + 0.05, p0.y + 1.13, p0.z + 0.38), Color(0.12, 0.12, 0.14), false, "gloss")
	var zb := p0.z + back * 2.0
	kit.box(Vector3(p0.x, p0.y, zb - 0.2), Vector3(p1.x, p0.y + 2.1, zb + 0.2), c * 0.8)
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	for i in int((p1.x - p0.x) / 0.16):
		for h: float in [1.2, 1.65]:
			var x := p0.x + 0.12 + i * 0.16
			kit.box(Vector3(x - 0.035, p0.y + h, zb - back * 0.28 - 0.035), Vector3(x + 0.035, p0.y + h + 0.24 + r.randf() * 0.08, zb - back * 0.28 + 0.035), Color.from_hsv(r.randf(), 0.6, 0.6), false, "gloss")
	spots.append({"p": Vector3((p0.x + p1.x) * 0.5, p0.y, p0.z + back * 0.85), "yaw": 0.0 if back > 0.0 else PI, "anim": "idle", "role": "barista"})
	for i2 in int((p1.x - p0.x) / 0.95):
		var q := Vector3(p0.x + 0.5 + i2 * 0.95, p0.y, p0.z - back * 0.75)
		kit.cyl(q, q + Vector3(0, 0.7, 0), 0.05, Color(0.6, 0.6, 0.62), "metal")
		kit.cyl(q + Vector3(0, 0.7, 0), q + Vector3(0, 0.78, 0), 0.19, Color(0.5, 0.12, 0.12))
	act(id, Vector3((p0.x + p1.x) * 0.5, p0.y, p0.z - back * 1.0), text, 2.2)

func _lift(x: float, z: float, y: float, name_: String, h := 2.7) -> void:
	# the shaft with its doors to −X
	kit.box(Vector3(x + 0.9, y, z - 1.5), Vector3(x + 3.6, y + h, z + 1.5), Color(0.86, 0.85, 0.82))
	kit.box(Vector3(x + 0.86, y, z - 0.85), Vector3(x + 0.9, y + 2.1, z + 0.85), Color(0.75, 0.77, 0.8), false, "metal")
	kit.box(Vector3(x + 0.84, y, z - 0.015), Vector3(x + 0.86, y + 2.1, z + 0.015), Color(0.1, 0.1, 0.1), false)
	kit.glow(Vector3(x + 0.84, y + 1.1, z + 1.0), Vector3(x + 0.88, y + 1.3, z + 1.12), Color(1.0, 0.8, 0.4))
	levels.append([name_, Vector3(x, y, z)])
	act("lift", Vector3(x + 0.3, y, z), "Лифт", 1.3)

# ------------------------------------------------------------------ the liner
func _liner(look: Dictionary) -> void:
	var hs := Ship.house(type)
	var z0: float = hs[0]
	var z1: float = hs[1]
	var hw: float = sp["w"] * 0.5
	var ac := Color(String(look["line"])).lerp(Color(0.2, 0.2, 0.25), 0.3)
	var carpet := Color(0.35, 0.12, 0.14)
	var cream := Color(0.9, 0.87, 0.8)
	var y := 6.0
	# --- the lobby in the hull
	var lb := Rect2(-hw + 0.5, -18.0, hw * 2.0 - 1.0, 40.0)
	_room(lb, y, 5.55, Color(0.66, 0.6, 0.5))
	kit.paint(Rect2(-4.0, -6.0, 8.0, 12.0), y + 0.012, ac.lerp(Color.WHITE, 0.15))
	kit.paint(Rect2(-3.0, -5.0, 6.0, 10.0), y + 0.02, cream)
	for sd: float in [-1.0, 1.0]:
		var xw := sd * (hw - 0.55)
		kit.wall_z(-18.0, 22.0, xw, y + 5.55, cream, [[-1.4, 1.4, y + 2.5]], 0.14, y)
		_inv(Vector3(xw - 0.1, y, -1.5), Vector3(xw + 0.1, y + 3, 1.5))
		kit.pane(Vector3(xw - 0.03, y, -1.4), Vector3(xw + 0.03, y + 2.5, 1.4), Color(0.6, 0.75, 0.8, 0.25), false)
		for z: float in [-13.0, 9.0, 15.0]:
			kit.box(Vector3(xw - sd * 0.12, y + 1.0, z - 1.3), Vector3(xw - sd * 0.08, y + 2.6, z + 1.3), Color(0.25, 0.4, 0.55), false, "gloss")
	kit.wall_x(-hw + 0.5, hw - 0.5, -18.0, y + 5.55, cream, [], 0.14, y)
	kit.wall_x(-hw + 0.5, hw - 0.5, 22.0, y + 5.55, cream, [], 0.14, y)
	# the reception
	kit.box(Vector3(-hw + 3.0, y, 16.0), Vector3(-hw + 10.0, y + 1.1, 16.7), ac)
	kit.box(Vector3(-hw + 2.9, y + 1.1, 15.9), Vector3(-hw + 10.1, y + 1.16, 16.8), Color(0.95, 0.94, 0.9), false, "gloss")
	kit.box(Vector3(-hw + 3.0, y + 1.6, 21.7), Vector3(-hw + 10.0, y + 3.6, 21.8), ac * 0.7, false)
	kit.text(String(look.get("name", "Круизы")).to_upper(), Vector3(-hw + 6.5, y + 2.6, 21.66), 0.62, Color(1.0, 0.86, 0.5), PI, 60.0, true, 6.4)
	spots.append({"p": Vector3(-hw + 5.2, y, 17.8), "yaw": 0.0, "anim": "idle", "role": "office"})
	spots.append({"p": Vector3(-hw + 8.2, y, 17.8), "yaw": 0.0, "anim": "idle", "role": "office"})
	act("desk", Vector3(-hw + 6.5, y, 15.0), "Стойка администратора", 2.6)
	sofa(Vector3(-hw + 3.0, y, -11.0), PI * 0.5 + PI, 3.0, Color(0.75, 0.68, 0.55))
	sofa(Vector3(-hw + 5.6, y, -15.4), PI, 3.0, Color(0.75, 0.68, 0.55))
	kit.box(Vector3(-hw + 5.0, y, -11.8), Vector3(-hw + 6.2, y + 0.4, -10.6), Color(0.35, 0.22, 0.12))
	kit.plant(Vector3(-hw + 1.4, y, -16.8), true)
	kit.plant(Vector3(hw - 1.4, y, -16.8), true)
	kit.plant(Vector3(-1.6, y, 20.6), true)
	# the shop
	kit.box(Vector3(hw - 9.0, y, 20.6), Vector3(hw - 1.0, y + 2.0, 21.4), Color(0.2, 0.22, 0.3))
	for i in 14:
		kit.box(Vector3(hw - 8.7 + i * 0.55, y + 0.8, 20.3), Vector3(hw - 8.4 + i * 0.55, y + 1.1 + (i % 3) * 0.1, 20.6), Color.from_hsv(fposmod(i * 0.17, 1.0), 0.55, 0.85), false, "gloss")
	kit.text("DUTY FREE", Vector3(hw - 5.0, y + 2.4, 21.3), 0.5, Color(1.0, 0.86, 0.5), PI, 60.0, true)
	act("shop", Vector3(hw - 5.0, y, 19.4), "Магазин Duty Free", 2.4)
	# the chandelier
	kit.cyl(Vector3(0, y + 4.4, 0), Vector3(0, y + 5.6, 0), 0.04, Color(0.8, 0.7, 0.4), "metal")
	for i2 in 10:
		var a := TAU * i2 / 10.0
		kit.glow(Vector3(cos(a) * 1.4 - 0.1, y + 4.2, sin(a) * 1.4 - 0.1), Vector3(cos(a) * 1.4 + 0.1, y + 4.5, sin(a) * 1.4 + 0.1), Color(1.0, 0.88, 0.65))
	_lamp(Vector3(0, y + 4.0, 2), 22.0, 1.6)
	_lamp(Vector3(0, y + 4.0, -12), 16.0, 1.0)
	_lift(-0.6, -14.0, y, "Лобби", 5.5)
	start = Vector3(0, y, 0)
	# --- the great stairs up to the promenade deck
	var y2: float = sp["h"]
	var sr := Rect2(5.0, -4.0, 3.2, 12.5)
	walk.ramps.append([sr, y, y2])
	for i3 in 30:
		var f := (i3 + 0.5) / 30.0
		kit.box(Vector3(sr.position.x, y + f * (y2 - y) - 0.24, sr.position.y + f * sr.size.y - 0.22), Vector3(sr.end.x, y + f * (y2 - y) - 0.02, sr.position.y + f * sr.size.y + 0.22), carpet if i3 % 2 == 0 else carpet * 0.9, false)
	for x: float in [sr.position.x - 0.08, sr.end.x + 0.08]:
		for i4 in 10:
			var f0 := i4 / 10.0
			var za := sr.position.y + f0 * sr.size.y
			_inv(Vector3(x - 0.06, y + f0 * (y2 - y) - 0.5, za), Vector3(x + 0.06, minf(y + f0 * (y2 - y) + 1.3, y2 - 0.4 + f0 * 1.4), za + sr.size.y / 10.0))
		kit.beam(Vector3(x, y + 1.0, sr.position.y), Vector3(x, y2 + 1.0, sr.end.y), 0.08, Color(0.85, 0.7, 0.35))
		kit.beam(Vector3(x, y + 0.15, sr.position.y), Vector3(x, y2 + 0.15, sr.end.y), 0.12, cream)
	# --- the promenade deck inside
	var iw: float = float(hs[2]) - 0.15
	var hole := Rect2(sr.position.x, sr.position.y + 2.5, sr.size.x, sr.size.y - 2.5)
	var ch := 3.0
	_floor_hole(Rect2(-iw, z0 + 1.2, iw * 2.0, z1 - z0 - 1.4), hole, y2, Color(0.5, 0.33, 0.2))
	kit.box(Vector3(-iw, y2 + ch, z0 + 1.2), Vector3(iw, y2 + ch + 0.1, z1 - 0.2), Color(0.94, 0.93, 0.9))
	# round the hole
	kit.pane(Vector3(hole.position.x - 0.08, y2, hole.position.y), Vector3(hole.position.x, y2 + 1.05, hole.end.y))
	kit.pane(Vector3(hole.end.x, y2, hole.position.y), Vector3(hole.end.x + 0.08, y2 + 1.05, hole.end.y))
	kit.pane(Vector3(hole.position.x, y2, hole.position.y - 0.08), Vector3(hole.end.x, y2 + 1.05, hole.position.y))
	var doors := [[-2.0, 2.0, y2 + 2.3], [z1 - 18.0, z1 - 15.0, y2 + 2.3]]
	for sd2: float in [-1.0, 1.0]:
		# the wall towards the promenade: low, glass above it
		var x2 := sd2 * iw
		kit.wall_z(z0 + 1.2, z1 - 0.2, x2, y2 + 0.7, cream, [[-2.0, 2.0, y2 + 0.7], [z1 - 18.0, z1 - 15.0, y2 + 0.7]], 0.12, y2)
		var at := z0 + 1.2
		for d: Array in doors + [[z1 - 0.2, z1, 0.0]]:
			kit.pane(Vector3(x2 - 0.03, y2 + 0.7, at), Vector3(x2 + 0.03, y2 + 2.75, float(d[0])), Color(0.65, 0.8, 0.86, 0.12))
			at = d[1]
		kit.box(Vector3(x2 - 0.08, y2 + 2.75, z0 + 1.2), Vector3(x2 + 0.08, y2 + ch, z1 - 0.2), cream)
		var zz := z0 + 1.2
		while zz < z1:
			kit.box(Vector3(x2 - 0.09, y2 + 0.7, zz - 0.06), Vector3(x2 + 0.09, y2 + 2.75, zz + 0.06), cream, false)
			zz += 3.0
	# the middle: a lounge with a bar
	bar(Vector3(-7.0, y2, 13.5), Vector3(-1.0, y2, 13.5), Color(0.3, 0.18, 0.1), "bar", "Бар: заказать напиток")
	for q: Vector3 in [Vector3(-6.5, y2, 6.0), Vector3(-3.2, y2, 8.0), Vector3(-6.8, y2, -4.0), Vector3(-3.4, y2, -6.0)]:
		_table(q, Color(0.65, 0.2, 0.2), 3, Color(0.25, 0.15, 0.1))
	# (a grand piano)
	kit.box(Vector3(3.0, y2 + 0.65, -9.2), Vector3(4.6, y2 + 0.95, -7.2), Color(0.04, 0.04, 0.05), true, "gloss")
	kit.box(Vector3(3.2, y2, -8.9), Vector3(4.4, y2 + 0.65, -7.5), Color(0.04, 0.04, 0.05), true)
	kit.box(Vector3(3.1, y2 + 0.66, -7.2), Vector3(4.5, y2 + 0.72, -6.9), Color.WHITE, false)
	spots.append({"p": Vector3(3.8, y2, -6.2), "yaw": 0.0, "anim": "sit", "role": "show"})
	_lift(-0.6, -14.0, y2, "Променад", ch)
	# aft: the restaurant with its buffet
	var ra := 18.0
	var rb := z1 - 0.3
	kit.wall_x(-iw, iw, ra, y2 + ch, Color(0.75, 0.62, 0.45), [[-2.0, 2.0, y2 + 2.3]], 0.14, y2)
	kit.text("РЕСТОРАН «ГОРИЗОНТ»", Vector3(0, y2 + 2.62, ra - 0.1), 0.34, Color(1.0, 0.86, 0.5), PI, 50.0, true)
	kit.paint(Rect2(-iw, ra + 0.1, iw * 2.0, rb - ra - 0.2), y2 + 0.012, Color(0.28, 0.36, 0.42))
	kit.box(Vector3(-4.0, y2, ra + 4.2), Vector3(4.0, y2 + 0.95, ra + 5.6), Color(0.9, 0.9, 0.88))
	for i5 in 12:
		var fx := -3.7 + i5 * 0.64
		kit.cyl(Vector3(fx, y2 + 0.95, ra + 4.9), Vector3(fx, y2 + 1.02, ra + 4.9), 0.26, Color(0.95, 0.95, 0.95), "gloss", 12)
		kit.ball(Vector3(fx, y2 + 1.05, ra + 4.9), Vector3(0.2, 0.1, 0.2), Color.from_hsv([0.08, 0.02, 0.28, 0.13][i5 % 4], 0.75, 0.75))
	spots.append({"p": Vector3(-2.0, y2, ra + 6.4), "yaw": 0.0, "anim": "idle", "role": "lab"})
	spots.append({"p": Vector3(2.4, y2, ra + 6.4), "yaw": 0.0, "anim": "idle", "role": "lab"})
	act("eat", Vector3(0, y2, ra + 3.4), "Шведский стол: поесть", 4.2)
	var zt := ra + 9.5
	var row := 0
	while zt < rb - 2.0:
		if zt < z1 - 19.5 or zt > z1 - 13.5:
			for x3: float in ([-7.4, -4.0, 4.0, 7.4] if hw > 13.0 else [-5.6, 5.6]):
				_table(Vector3(x3, y2, zt), Color(0.35, 0.24, 0.16))
		row += 1
		zt += 3.4
	# fore: the theatre
	var ta := z0 + 1.6
	var tb := -18.0
	kit.wall_x(-iw, iw, tb, y2 + ch, Color(0.4, 0.1, 0.13), [[-2.4, -0.4, y2 + 2.3]], 0.14, y2)
	kit.text("ТЕАТР", Vector3(-1.4, y2 + 2.62, tb + 0.1), 0.4, Color(1.0, 0.86, 0.5), 0.0, 50.0, true)
	kit.paint(Rect2(-iw, ta, iw * 2.0, tb - ta - 0.1), y2 + 0.012, Color(0.3, 0.07, 0.1))
	kit.box(Vector3(-7.0, y2, ta), Vector3(7.0, y2 + 0.4, ta + 6.0), Color(0.35, 0.2, 0.1))
	kit.box(Vector3(-7.4, y2, ta - 0.1), Vector3(7.4, y2 + ch, ta + 0.1), Color(0.6, 0.08, 0.1))
	for sd3: float in [-1.0, 1.0]:
		kit.box(Vector3(sd3 * 7.0, y2, ta), Vector3(sd3 * 8.2, y2 + ch, ta + 1.4), Color(0.65, 0.08, 0.1))
	var zr := ta + 9.0
	while zr < tb - 2.6:
		for x4 in 8:
			var xx := -6.6 + x4 * 0.85 + (0.0 if x4 < 4 else 7.2 - 0.85 * 0.0)
			if absf(xx) < iw - 0.6:
				chair(Vector3(xx, y2, zr), 0.0, Color(0.55, 0.1, 0.14))
		zr += 1.35
	spots.append({"p": Vector3(-1.2, y2 + 0.4, ta + 3.0), "yaw": PI, "anim": "dance", "role": "show"})
	spots.append({"p": Vector3(1.4, y2 + 0.4, ta + 3.4), "yaw": PI, "anim": "dance", "role": "show"})
	act("show", Vector3(-1.0, y2, tb - 2.0), "Смотреть представление", 3.0)
	_lamp(Vector3(0, y2 + 2.6, ta + 4.0), 13.0, 1.4, Color(0.8, 0.6, 1.0))
	_lamp(Vector3(0, y2 + 2.6, 2), 15.0, 0.9)
	_lamp(Vector3(0, y2 + 2.6, ra + 8.0), 16.0, 1.0)
	_lamp(Vector3(0, y2 + 2.6, rb - 9.0), 16.0, 0.9)
	# the casino corner, starboard
	kit.box(Vector3(3.0, y2, 11.5), Vector3(5.6, y2 + 0.82, 13.0), Color(0.08, 0.35, 0.2))
	kit.cyl(Vector3(3.6, y2 + 0.82, 12.2), Vector3(3.6, y2 + 0.94, 12.2), 0.42, Color(0.35, 0.18, 0.08), "gloss", 18)
	kit.cyl(Vector3(3.6, y2 + 0.94, 12.2), Vector3(3.6, y2 + 0.96, 12.2), 0.3, Color(0.7, 0.1, 0.1), "gloss", 18)
	spots.append({"p": Vector3(4.3, y2, 13.8), "yaw": 0.0, "anim": "idle", "role": "seller"})
	act("roulette", Vector3(4.3, y2, 10.7), "Рулетка", 1.9)
	# --- the promenade itself: outside, all round
	kit.indoor = false
	var pw := hw - 0.35
	for sd4: float in [-1.0, 1.0]:
		_inv(Vector3(sd4 * iw, y2 - 0.3, z0 - 6.0), Vector3(sd4 * pw, y2, z1 + 8.0))
		_inv(Vector3(sd4 * pw, y2, z0 - 6.0), Vector3(sd4 * (pw + 0.3), y2 + 1.2, z1 + 9.0))
		for d2: Array in doors:
			kit.flat(Rect2(sd4 * iw - 0.3, float(d2[0]), 0.6, float(d2[1]) - float(d2[0])), y2 + 0.004, Color(0.2, 0.2, 0.22), "matte", 0.2)
	kit.flat(Rect2(-pw, z1 + 0.05, pw * 2.0, 8.0), y2 + 0.006, _wood, "matte", 0.3)
	_inv(Vector3(-pw, y2, z1 + 8.0), Vector3(pw, y2 + 1.2, z1 + 8.4))
	_inv(Vector3(-iw, y2, z1 - 0.25), Vector3(iw, y2 + 3, z1))
	_inv(Vector3(-iw, y2, z0 + 0.4), Vector3(iw, y2 + 3, z0 + 1.2))
	_inv(Vector3(-pw, y2 - 0.3, z0 - 6.0), Vector3(pw, y2, z0 + 1.0))
	_inv(Vector3(-pw, y2, z0 - 6.4), Vector3(pw, y2 + 1.2, z0 - 6.0))
	for i6 in 5:
		lounger(Vector3(-6.0 + i6 * 3.0, y2, z1 + 4.6), PI, Color(0.85, 0.85, 0.8))
	for sd5: float in [-1.0, 1.0]:
		strolls.append([Vector3(sd5 * (iw + 1.5), y2, z0 + 8.0), Vector3(sd5 * (iw + 1.5), y2, z1 - 8.0)])
		act("sea", Vector3(sd5 * (pw - 0.5), y2, 20.0), "Смотреть на море", 2.0)
		act("sea", Vector3(sd5 * (pw - 0.5), y2, -20.0), "Смотреть на море", 2.0)
	outdoor.append(AABB(Vector3(-hw, y2, z1), Vector3(hw * 2.0, 3, 10)))
	# --- the cabins
	kit.indoor = true
	var y3 := y2 + 3.2 + 3.0
	var cw := hw - 1.05
	var zc := -14.0
	_corridor(y3, -24.0, 26.0, cw, cream, carpet)
	_cabin("in", Rect2(1.25, -9.0, 4.4, 3.6), y3, -9.0 + 0.9, 1.25, false, Color(0.25, 0.35, 0.5))
	_cabin("sea", Rect2(-cw, -6.2, cw - 1.25, 4.0), y3, -5.0, -1.25, true, Color(0.2, 0.42, 0.52))
	_cabin("suite", Rect2(-cw, 4.0, cw - 1.25, 10.0), y3, 5.4, -1.25, true, Color(0.42, 0.3, 0.16))
	_lift(-0.6, zc, y3, "Каюты", 2.6)
	# --- the lido
	kit.indoor = false
	var y4 := y2 + 15.2
	var l0 := z0 + 9.0
	var l1 := z1 - 12.0
	_inv(Vector3(-cw, y4 - 0.4, l0), Vector3(cw, y4 + 0.02, l1))
	for sd6: float in [-1.0, 1.0]:
		_inv(Vector3(sd6 * cw, y4, l0), Vector3(sd6 * (cw + 0.4), y4 + 1.2, l1))
		strolls.append([Vector3(sd6 * (cw - 1.2), y4, l0 + 12.0), Vector3(sd6 * (cw - 1.2), y4, l1 - 4.0)])
	_inv(Vector3(-cw, y4, l1 - 0.2), Vector3(cw, y4 + 1.2, l1 + 0.2))
	_inv(Vector3(-cw - 2.0, y4, l0 - 1.0), Vector3(cw + 2.0, y4 + 3.4, l0 + 6.0))
	outdoor.append(AABB(Vector3(-hw, y4, l0), Vector3(hw * 2.0, 12, l1 - l0)))
	_lift(-0.6, -14.0, y4, "Солнечная палуба", 2.8)
	var pz := Rect2(-hw * 0.3, -6.0, hw * 0.6, 14.0)
	_pool(pz, y4)
	var f0 := l1 - 26.0
	_inv(Vector3(-(hw - 5.0), y4, f0 - 3.0), Vector3(hw - 5.0, y4 + 8, f0 + 13.0))
	for sd7: float in [-1.0, 1.0]:
		var zz2 := -7.0
		while zz2 < f0 - 9.0:
			lounger(Vector3(sd7 * (hw * 0.3 + 2.6), y4 + 0.02, zz2), -sd7 * PI * 0.5 + PI, Color(0.2, 0.55, 0.75) if int(zz2) % 3 else Color(0.95, 0.6, 0.25))
			zz2 += 1.7
	bar(Vector3(-3.4, y4 + 0.02, f0 - 5.6), Vector3(3.4, y4 + 0.02, f0 - 5.6), Color(0.72, 0.55, 0.35), "lidobar", "Бар у бассейна")
	kit.box(Vector3(-4.0, y4 + 2.7, f0 - 7.2), Vector3(4.0, y4 + 2.85, f0 - 3.0), Color(0.95, 0.55, 0.2), false)
	for q2: Vector2 in [Vector2(-3.8, f0 - 7.0), Vector2(3.8, f0 - 7.0)]:
		kit.cyl(Vector3(q2.x, y4, q2.y), Vector3(q2.x, y4 + 2.7, q2.y), 0.07, Color.WHITE, "metal", 8, true)
	# the slide: a tube on posts that ends in the pool
	var last := Vector3.INF
	for i7 in 26:
		var a2 := i7 * 0.42
		var p2 := Vector3(5.6 + cos(a2) * 1.7, y4 + 6.2 - i7 * 0.215, 11.6 + sin(a2) * 1.7) if i7 < 22 else Vector3(3.4 - (i7 - 22) * 0.9, y4 + 1.4 - (i7 - 22) * 0.3, 9.4 - (i7 - 22) * 0.8)
		if last != Vector3.INF:
			kit.beam(last, p2, 0.62, Color(0.95, 0.75, 0.1) if i7 % 2 else Color(0.95, 0.4, 0.1), "gloss")
		last = p2
	kit.cyl(Vector3(5.6, y4, 11.6), Vector3(5.6, y4 + 6.4, 11.6), 0.22, Color.WHITE, "metal", 10, true)
	act("slide", Vector3(5.6, y4, 14.4), "Водная горка", 2.0)
	spots.append({"p": Vector3(-hw * 0.3 - 1.0, y4 + 0.02, 1.0), "yaw": -PI * 0.5, "anim": "idle", "role": "guard"})
	act("sea", Vector3(0, y4, l1 - 0.9), "Смотреть на море", 2.6)
	act("bridge", Vector3(0, y4, l0 + 6.8), "Капитанский мостик", 2.0)

func _floor_hole(r: Rect2, h: Rect2, y: float, c: Color) -> void:
	kit.flat(Rect2(r.position.x, r.position.y, r.size.x, h.position.y - r.position.y), y, c, "matte", 0.25)
	kit.flat(Rect2(r.position.x, h.end.y, r.size.x, r.end.y - h.end.y), y, c, "matte", 0.25)
	kit.flat(Rect2(r.position.x, h.position.y, h.position.x - r.position.x, h.size.y), y, c, "matte", 0.25)
	kit.flat(Rect2(h.end.x, h.position.y, r.end.x - h.end.x, h.size.y), y, c, "matte", 0.25)

func _corridor(y: float, z0: float, z1: float, cw: float, wall: Color, carpet: Color) -> void:
	_room(Rect2(-1.2, z0, 2.4, z1 - z0), y, 2.6, carpet)
	var gaps := {1.0: [[-9.0 + 0.45, -9.0 + 1.35, y + 2.05]], -1.0: [[-5.45, -4.55, y + 2.05], [4.95, 5.85, y + 2.05]]}
	for sd: float in [-1.0, 1.0]:
		kit.wall_z(z0, z1, sd * 1.2, y + 2.6, wall, gaps[sd], 0.1, y)
		var z := z0 + 1.6
		var n := 401 if sd < 0.0 else 402
		while z < z1 - 1.0:
			var free := true
			for g: Array in gaps[sd]:
				free = free and (z < float(g[0]) - 1.0 or z > float(g[1]) + 1.0)
			if free and not (sd > 0.0 and absf(z + 14.0) < 2.4):
				kit.box(Vector3(sd * 1.14, y, z - 0.45), Vector3(sd * 1.1, y + 2.05, z + 0.45), Color(0.45, 0.28, 0.16), false, "gloss")
				kit.text(str(n), Vector3(sd * 1.09, y + 1.6, z), 0.16, Color(0.95, 0.85, 0.5), -sd * PI * 0.5, 12.0)
			n += 2
			z += 3.0
	kit.wall_x(-1.2, 1.2, z0, y + 2.6, wall, [], 0.1, y)
	kit.wall_x(-1.2, 1.2, z1, y + 2.6, wall, [], 0.1, y)
	for z3 in range(int(z0) + 3, int(z1), 8):
		_spot_light(Vector3(0, y + 2.58, z3))
	_lamp(Vector3(0, y + 2.2, -12), 11.0, 0.7)
	_lamp(Vector3(0, y + 2.2, 8), 11.0, 0.7)

func _cabin(id: String, r: Rect2, y: float, door_z: float, door_x: float, sea: bool, c: Color) -> void:
	_room(r, y, 2.6, (Color(0.24, 0.32, 0.42) if id == "in" else Color(0.42, 0.34, 0.27)) if id != "suite" else Color(0.36, 0.23, 0.14))
	var wall := Color(0.93, 0.91, 0.86)
	kit.wall_x(r.position.x, r.end.x, r.position.y, y + 2.6, wall, [], 0.1, y)
	kit.wall_x(r.position.x, r.end.x, r.end.y, y + 2.6, wall, [], 0.1, y)
	# the door leaf (shut for those who have no key: see `locked`)
	kit.flat(Rect2(minf(door_x, signf(door_x) * 1.1) - 0.1, door_z - 0.45, 0.35, 0.9), y + 0.01, Color(0.3, 0.2, 0.12), "matte", 0.2)
	var bedp := Vector3(r.end.x - 1.6, y, r.position.y + 1.25) if not sea else Vector3(r.position.x + 5.0, y, r.end.y - 1.2)
	if id == "suite":
		bedp = Vector3(r.position.x + 4.6, y, r.end.y - 1.35)
	bed(bedp, 0.0, 1.5 if id != "suite" else 2.0, c)
	cabs[id] = {"r": r, "bed": bedp, "door": Vector3(door_x, y, door_z), "y": y}
	act("bed_" + id, bedp + Vector3(0, 0, -1.6 if id != "in" else 1.6), "Ваша кровать", 1.9)
	if sea:
		# the glass towards the balcony with its door
		var xb := r.position.x + 1.7
		var zs := r.position.y
		kit.pane(Vector3(xb - 0.03, y, zs + 1.4), Vector3(xb + 0.03, y + 2.5, r.end.y), Color(0.65, 0.8, 0.86, 0.14))
		kit.box(Vector3(xb - 0.05, y + 2.5, zs), Vector3(xb + 0.05, y + 2.6, r.end.y), wall)
		_inv(Vector3(r.position.x - 1.2, y - 0.2, zs), Vector3(r.position.x + 0.2, y, r.end.y))
		_inv(Vector3(r.position.x - 1.3, y, zs), Vector3(r.position.x - 1.05, y + 1.2, r.end.y))
		_inv(Vector3(r.position.x - 1.2, y, zs - 0.1), Vector3(r.position.x, y + 2, zs))
		_inv(Vector3(r.position.x - 1.2, y, r.end.y), Vector3(r.position.x, y + 2, r.end.y + 0.1))
		chair(Vector3(r.position.x + 0.3, y, r.end.y - 0.7), 0.0, Color(0.9, 0.9, 0.88))
		act("sea", Vector3(r.position.x - 0.6, y, (zs + r.end.y) * 0.5), "Смотреть на море", 1.3)
	else:
		kit.box(Vector3(r.end.x - 0.08, y + 0.9, r.end.y - 1.9), Vector3(r.end.x - 0.04, y + 1.8, r.end.y - 0.6), Color(0.3, 0.5, 0.65), false, "gloss")
	if id == "suite":
		sofa(Vector3(r.position.x + 5.0, y, r.position.y + 3.4), 0.0, 2.6, Color(0.8, 0.74, 0.62))
		kit.box(Vector3(r.position.x + 4.4, y, r.position.y + 1.5), Vector3(r.position.x + 5.6, y + 0.4, r.position.y + 2.2), Color(0.2, 0.12, 0.07))
		kit.box(Vector3(r.position.x + 3.8, y + 1.0, r.position.y + 0.06), Vector3(r.position.x + 6.2, y + 2.2, r.position.y + 0.12), Color(0.03, 0.03, 0.04), false, "gloss")
		kit.plant(Vector3(r.end.x - 0.7, y, r.end.y - 0.7))
		act("shower", Vector3(r.end.x - 1.6, y, r.end.y - 2.4), "Принять душ", 1.5)
		kit.pane(Vector3(r.end.x - 2.2, y, r.end.y - 3.3), Vector3(r.end.x - 2.15, y + 2.1, r.end.y - 1.6))
	else:
		kit.box(Vector3(r.position.x + (0.2 if not sea else 7.0), y, r.position.y + 0.1), Vector3(r.position.x + (1.0 if not sea else 8.4), y + 0.75, r.position.y + 0.55) if sea else Vector3(r.position.x + 1.4, y + 0.75, r.position.y + 0.55), Color(0.4, 0.26, 0.15))
	_lamp(Vector3(r.get_center().x, y + 2.2, r.get_center().y), 7.0, 0.8)

func _pool(r: Rect2, y: float) -> void:
	# a raised rim with water in it
	var c := Color(0.92, 0.94, 0.95)
	var h := 0.55
	for q: Rect2 in [Rect2(r.position.x - 0.5, r.position.y - 0.5, r.size.x + 1.0, 0.5), Rect2(r.position.x - 0.5, r.end.y, r.size.x + 1.0, 0.5), Rect2(r.position.x - 0.5, r.position.y, 0.5, r.size.y), Rect2(r.end.x, r.position.y, 0.5, r.size.y)]:
		kit.box(Vector3(q.position.x, y, q.position.y), Vector3(q.end.x, y + h, q.end.y), c)
	kit.paint(r, y + 0.03, Color(0.1, 0.5, 0.65))
	kit.mb("glass").col = Color(0.15, 0.62, 0.78, 0.72)
	kit.mb("glass").add_quad(Vector3(r.position.x, y + h - 0.08, r.position.y), Vector3(r.end.x, y + h - 0.08, r.position.y), Vector3(r.end.x, y + h - 0.08, r.end.y), Vector3(r.position.x, y + h - 0.08, r.end.y), Vector3.UP)
	pool = r
	pool_y = y + h - 0.08
	_inv(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y + 0.02, r.end.y))
	act("pool", Vector3(r.position.x - 1.0, y, r.get_center().y), "Искупаться", 2.4)
	act("pool", Vector3(r.end.x + 1.0, y, r.get_center().y), "Искупаться", 2.4)

# ------------------------------------------------------------------ the ferry
func _ferry(look: Dictionary) -> void:
	var hs := Ship.house(type)
	var L: float = sp["l"]
	var hw: float = sp["w"] * 0.5
	var h: float = sp["h"]
	var y := 2.6
	var steel := Color(0.82, 0.84, 0.84)
	# --- the car deck
	var a := -L * 0.3
	var b := L * 0.46
	_room(Rect2(-hw + 0.4, a, hw * 2.0 - 0.8, b - a), y, 6.1, Color(0.3, 0.42, 0.36), Color(0.7, 0.72, 0.72), Rect2(hw - 3.4, a + 8.0, 1.9, 9.0))
	for sd: float in [-1.0, 1.0]:
		kit.wall_z(a, b, sd * (hw - 0.45), y + 6.1, steel, [[10.0, 18.0, y + 4.4]], 0.12, y)
		_inv(Vector3(sd * (hw - 0.4) - 0.1, y, 9.8), Vector3(sd * (hw - 0.4) + 0.1, y + 3, 18.2))
		var z := a + 3.0
		while z < b:
			if z < 9.0 or z > 19.0:
				kit.box(Vector3(sd * (hw - 0.5), y, z - 0.12), Vector3(sd * (hw - 0.8), y + 6.0, z + 0.12), steel * 0.9, false)
			z += 5.0
	kit.wall_x(-hw + 0.4, hw - 0.4, a, y + 6.1, steel, [], 0.12, y)
	kit.wall_x(-hw + 0.4, hw - 0.4, b, y + 6.1, Color(0.9, 0.75, 0.15), [], 0.12, y)
	var lanes := [-hw * 0.62, -hw * 0.22, hw * 0.3]
	for x: float in [-hw * 0.42, 0.0, hw * 0.12, hw * 0.5]:
		kit.paint(Rect2(x - 0.06, a + 1.0, 0.12, b - a - 2.0), y + 0.012, Color(0.95, 0.85, 0.2))
	for lane: float in lanes:
		var zc := a + 5.0
		while zc < b - 4.0:
			if not (zc > 7.0 and zc < 21.0) and not (lane > 1.0 and zc > a + 1.0 and zc < a + 22.0):
				cars.append({"p": Vector3(lane, y, zc), "yaw": 0.0})
			zc += 6.4
	for z2 in range(int(a) + 6, int(b), 12):
		kit.glow(Vector3(-0.15, y + 5.95, z2 - 0.8), Vector3(0.15, y + 6.02, z2 + 0.8), Color(0.95, 0.98, 1.0))
	_lamp(Vector3(0, y + 5.0, -8), 24.0, 0.9, Color(0.92, 0.96, 1.0))
	_lamp(Vector3(0, y + 5.0, 26), 24.0, 0.9, Color(0.92, 0.96, 1.0))
	start = Vector3(0.0, y, 14.0)
	kit.text("ПАССАЖИРАМ — НАВЕРХ", Vector3(hw - 0.62, y + 2.6, a + 8.0), 0.5, Color(0.1, 0.35, 0.3), -PI * 0.5, 50.0)
	# --- stairs up to the saloon, starboard, forward
	var sr := Rect2(hw - 3.4, a + 5.0, 1.9, 12.0)
	_stairs(sr, y, h, false)
	# --- the saloon
	var w: float = float(hs[2]) - 0.15
	var z0: float = float(hs[0]) + 1.8
	var z1: float = float(hs[1]) - 0.1
	var hole := Rect2(sr.position.x, sr.position.y + 3.0, sr.size.x, sr.size.y - 3.0)
	_floor_hole(Rect2(-w, z0, w * 2.0, z1 - z0), hole, h, Color(0.27, 0.36, 0.48))
	kit.box(Vector3(-w, h + 3.15, z0), Vector3(w, h + 3.25, z1), Color(0.94, 0.94, 0.93))
	kit.pane(Vector3(hole.position.x - 0.08, h, hole.position.y), Vector3(hole.position.x, h + 1.05, hole.end.y))
	kit.pane(Vector3(hole.position.x, h, hole.position.y - 0.08), Vector3(hole.end.x, h + 1.05, hole.position.y))
	for sd2: float in [-1.0, 1.0]:
		var x2 := sd2 * w
		kit.box(Vector3(x2 - 0.06, h, z0), Vector3(x2 + 0.06, h + 0.8, z1), steel)
		kit.pane(Vector3(x2 - 0.03, h + 0.8, z0), Vector3(x2 + 0.03, h + 2.5, z1), Color(0.65, 0.8, 0.86, 0.1))
		kit.box(Vector3(x2 - 0.06, h + 2.5, z0), Vector3(x2 + 0.06, h + 3.15, z1), steel)
	kit.box(Vector3(-w, h, z0 - 0.1), Vector3(w, h + 0.9, z0 + 0.05), steel)
	kit.pane(Vector3(-w, h + 0.9, z0 - 0.03), Vector3(w, h + 2.5, z0 + 0.03), Color(0.65, 0.8, 0.86, 0.1))
	# (aft: a door on to the open deck)
	kit.wall_x(-w, w, z1, h + 3.15, steel, [[-1.2, 1.2, h + 2.3]], 0.12, h)
	var seat_c := Color(String(look["line"])).lerp(Color(0.2, 0.25, 0.35), 0.35)
	var zs := z0 + 2.2
	while zs < -2.0:
		for i in int(w * 2.0 / 0.72):
			var xx := -w + 0.6 + i * 0.72
			if absf(xx) > 0.75 and not hole.grow(0.8).has_point(Vector2(xx, zs)) and xx < w - 0.4:
				chair(Vector3(xx, h, zs), 0.0, seat_c)
		zs += 1.5
	bar(Vector3(-w + 1.0, h, 12.0), Vector3(-w + 6.0, h, 12.0), Color(0.55, 0.4, 0.28), "eat", "Кафе: перекусить")
	kit.text("КАФЕ", Vector3(-w + 3.5, h + 2.5, 13.7), 0.5, Color(1.0, 0.86, 0.5), PI, 50.0, true)
	for q: Vector3 in [Vector3(-4.6, h, 3.0), Vector3(-4.6, h, 7.0), Vector3(3.6, h, 9.0), Vector3(3.6, h, 5.0), Vector3(3.6, h, 13.0)]:
		_table(q, Color(0.8, 0.45, 0.15))
	var zq := 18.0
	while zq < z1 - 3.0:
		for sd3: float in [-1.0, 1.0]:
			sofa(Vector3(sd3 * (w - 2.4), h, zq), 0.0, 3.2, seat_c)
		zq += 3.0
	_lamp(Vector3(0, h + 2.7, z0 + 8.0), 15.0, 0.9)
	_lamp(Vector3(0, h + 2.7, 8.0), 15.0, 0.9)
	_lamp(Vector3(0, h + 2.7, z1 - 9.0), 15.0, 0.8)
	act("desk", Vector3(0, h, z1 - 3.0), "Стойка администратора", 2.0)
	kit.box(Vector3(-3.4, h, z1 - 1.6), Vector3(-1.6, h + 1.1, z1 - 0.9), seat_c)
	spots.append({"p": Vector3(-2.5, h, z1 - 0.55), "yaw": 0.0, "anim": "idle", "role": "office"})
	strolls.append([Vector3(0, h, z0 + 2.0), Vector3(0, h, z1 - 5.0)])
	# --- the open deck aft and the side walks, stairs to the sun deck
	kit.indoor = false
	var pw := hw - 0.35
	_inv(Vector3(-pw, h - 0.3, z1), Vector3(pw, h, L * 0.5 - 0.4))
	kit.flat(Rect2(-1.2, z1 - 0.2, 2.4, 0.5), h + 0.004, Color(0.2, 0.2, 0.22), "matte", 0.2)
	for sd4: float in [-1.0, 1.0]:
		_inv(Vector3(sd4 * pw, h, z1 - 1.0), Vector3(sd4 * (pw + 0.3), h + 1.2, L * 0.5))
	_inv(Vector3(-pw, h, L * 0.5 - 0.6), Vector3(pw, h + 1.2, L * 0.5 - 0.3))
	outdoor.append(AABB(Vector3(-hw, h, z1), Vector3(hw * 2.0, 3.0, L * 0.5 - z1)))
	act("sea", Vector3(0, h, L * 0.5 - 1.4), "Смотреть на море", 3.0)
	var y3 := h + 3.56
	var s2 := Rect2(-pw + 0.5, z1 + 0.9, 1.6, 6.4)
	_stairs(s2, h, y3, true)
	# --- the sun deck
	var w3 := hw - 0.65
	var e: float = float(hs[1]) + 4.9
	var hole2 := Rect2(s2.position.x, s2.position.y, s2.size.x, minf(s2.size.y, e - s2.position.y))
	for q3: Rect2 in [Rect2(-w3, float(hs[0]) + 10.0, w3 * 2.0, hole2.position.y - float(hs[0]) - 10.0), Rect2(hole2.end.x, hole2.position.y, w3 - hole2.end.x, e - hole2.position.y)]:
		_inv(Vector3(q3.position.x, y3 - 0.3, q3.position.y), Vector3(q3.end.x, y3, q3.end.y))
	for sd5: float in [-1.0, 1.0]:
		_inv(Vector3(sd5 * w3, y3, float(hs[0]) + 10.0), Vector3(sd5 * (w3 + 0.3), y3 + 1.2, e))
		_inv(Vector3(sd5 * (hw - 3.2) - 1.8, y3, float(hs[1]) - 12.0), Vector3(sd5 * (hw - 3.2) + 1.8, y3 + 6, float(hs[1]) - 4.5))
	_inv(Vector3(-w3, y3, e - 0.1), Vector3(w3, y3 + 1.2, e + 0.2))
	_inv(Vector3(-w3, y3, float(hs[0]) + 9.5), Vector3(w3, y3 + 3.2, float(hs[0]) + 10.0))
	outdoor.append(AABB(Vector3(-hw, y3, float(hs[0]) + 9.0), Vector3(hw * 2.0, 12, e - float(hs[0]))))
	for i2 in 6:
		for x3: float in [-3.0, 0.0, 3.0]:
			kit.box(Vector3(x3 - 1.1, y3, -14.0 + i2 * 5.0), Vector3(x3 + 1.1, y3 + 0.42, -13.4 + i2 * 5.0), Color(0.2, 0.5, 0.65))
			kit.box(Vector3(x3 - 1.1, y3 + 0.42, -13.5 + i2 * 5.0), Vector3(x3 + 1.1, y3 + 0.95, -13.4 + i2 * 5.0), Color(0.2, 0.5, 0.65), false)
			for s: float in [-0.6, 0.6]:
				seats.append({"p": Vector3(x3 + s, y3, -13.75 + i2 * 5.0), "yaw": 0.0, "anim": "sit", "what": "bench"})
	strolls.append([Vector3(w3 - 1.0, y3, float(hs[0]) + 12.0), Vector3(w3 - 1.0, y3, float(hs[1]) - 14.0)])
	act("sea", Vector3(w3 - 0.6, y3, 2.0), "Смотреть на море", 1.8)
	act("sea", Vector3(-w3 + 0.6, y3, 2.0), "Смотреть на море", 1.8)
	act("bridge", Vector3(0, y3, float(hs[0]) + 10.8), "Капитанский мостик", 2.0)

## steps along Z from y0 up to y1 with rails; back: they climb towards −Z
func _stairs(r: Rect2, y0: float, y1: float, back: bool) -> void:
	walk.ramps.append([r, y1 if back else y0, y0 if back else y1])
	var n := int((y1 - y0) / 0.2)
	for i in n:
		var f := (i + 0.5) / n
		var z := (r.end.y - f * r.size.y) if back else (r.position.y + f * r.size.y)
		kit.box(Vector3(r.position.x, y0 + f * (y1 - y0) - 0.18, z - 0.2), Vector3(r.end.x, y0 + f * (y1 - y0) - 0.02, z + 0.2), Color(0.5, 0.52, 0.54), false)
	for x: float in [r.position.x - 0.06, r.end.x + 0.06]:
		var za := r.end.y if back else r.position.y
		var zb := r.position.y if back else r.end.y
		kit.beam(Vector3(x, y0 + 1.0, za), Vector3(x, y1 + 1.0, zb), 0.06, Color(0.9, 0.9, 0.9))
		kit.beam(Vector3(x, y0 + 0.1, za), Vector3(x, y1 + 0.1, zb), 0.1, Color(0.75, 0.77, 0.78))
		for i2 in 8:
			var f0 := i2 / 8.0
			var z0 := lerpf(za, zb, f0)
			var z1 := lerpf(za, zb, f0 + 0.125)
			_inv(Vector3(x - 0.05, y0 + f0 * (y1 - y0) - 0.4, minf(z0, z1)), Vector3(x + 0.05, y0 + f0 * (y1 - y0) + 1.0, maxf(z0, z1)))

# ------------------------------------------------------------------ the yacht
func _yacht(look: Dictionary) -> void:
	var hs := Ship.house(type)
	var L: float = sp["l"]
	var hw: float = sp["w"] * 0.5
	var h: float = sp["h"]
	var w: float = float(hs[2]) - 0.15
	var z0: float = float(hs[0]) + 3.4
	var z1: float = hs[1]
	var trim := {"cream": [Color(0.9, 0.86, 0.76), Color(0.42, 0.26, 0.14)], "night": [Color(0.16, 0.16, 0.18), Color(0.1, 0.1, 0.12)], "ocean": [Color(0.16, 0.3, 0.45), Color(0.6, 0.45, 0.3)], "ruby": [Color(0.42, 0.08, 0.12), Color(0.25, 0.14, 0.08)]}[String(look.get("trim", "cream"))] as Array
	var soft: Color = trim[0]
	var wood: Color = trim[1]
	var wall := Color(0.94, 0.93, 0.9)
	_room(Rect2(-w, z0, w * 2.0, z1 - z0), h + F, 2.55, wood)
	var y := h + F
	for sd: float in [-1.0, 1.0]:
		kit.box(Vector3(sd * w - 0.05, y, z0), Vector3(sd * w + 0.05, y + 0.68, z1), wall)
		kit.pane(Vector3(sd * w - 0.03, y + 0.68, z0), Vector3(sd * w + 0.03, y + 2.25, z1), Color(0.65, 0.8, 0.86, 0.1))
		kit.box(Vector3(sd * w - 0.05, y + 2.25, z0), Vector3(sd * w + 0.05, y + 2.55, z1), wall)
	kit.wall_x(-w, w, z0, y + 2.55, wall, [], 0.1, y)
	# (towards the terrace: glass with a wide door)
	kit.pane(Vector3(-w, y, z1 - 0.04), Vector3(-1.3, y + 2.5, z1 + 0.04), Color(0.65, 0.8, 0.86, 0.12))
	kit.pane(Vector3(1.3, y, z1 - 0.04), Vector3(w, y + 2.5, z1 + 0.04), Color(0.65, 0.8, 0.86, 0.12))
	kit.flat(Rect2(-1.3, z1 - 0.3, 2.6, 0.6), y + 0.002, Color(0.3, 0.3, 0.3), "matte", 0.2)
	# the owner's bedroom, forward
	var zm := z0 + (5.6 if L < 60.0 else 8.0)
	kit.wall_x(-w, w, zm, y + 2.55, wall, [[-0.55, 0.55, y + 2.1]], 0.1, y)
	bed(Vector3(0, y, z0 + 1.5), PI, 2.0, soft)
	(acts as Array).clear()
	act("bed_own", Vector3(0, y, z0 + 3.4), "Ваша кровать", 2.2)
	cabs["own"] = {"r": Rect2(-w, z0, w * 2.0, zm - z0), "bed": Vector3(0, y, z0 + 1.5), "door": Vector3(0, y, zm), "y": y}
	kit.pane(Vector3(w - 1.7, y, z0 + 0.2), Vector3(w - 1.64, y + 2.1, z0 + 2.0))
	act("shower", Vector3(w - 1.0, y, z0 + 2.4), "Принять душ", 1.2)
	_lamp(Vector3(0, y + 2.2, z0 + 3.0), 8.0, 0.8)
	# the saloon
	sofa(Vector3(-w + 0.75, y, zm + 3.4), PI * 1.5, 3.6, soft)
	sofa(Vector3(w - 0.75, y, zm + 3.4), PI * 0.5, 3.6, soft)
	kit.box(Vector3(-0.8, y, zm + 2.8), Vector3(0.8, y + 0.4, zm + 4.0), Color(0.15, 0.15, 0.16), true, "gloss")
	kit.box(Vector3(-1.9, y + 1.0, zm + 0.08), Vector3(-0.75, y + 1.9, zm + 0.12), Color(0.02, 0.02, 0.03), false, "gloss")
	act("tv", Vector3(-1.3, y, zm + 1.2), "Включить новости", 1.3)
	var zb := z1 - 4.4
	bar(Vector3(-w + 0.6, y, zb), Vector3(-0.6, y, zb), wood * 1.2, "bar", "Бар: заказать напиток")
	_table(Vector3(w - 1.9, y, zb + 0.6), soft, 4)
	act("eat", Vector3(w - 1.9, y, zb - 1.0), "Обед от шеф-повара", 1.4)
	_lamp(Vector3(0, y + 2.3, (zm + z1) * 0.5), 10.0, 0.9)
	# the terrace aft
	kit.indoor = false
	var e := L * 0.5 - 0.6
	_inv(Vector3(-hw + 0.6, h - 0.3, z1), Vector3(hw - 0.6, y, e))
	for sd2: float in [-1.0, 1.0]:
		_inv(Vector3(sd2 * (hw - 0.55), y, z1 - 1.0), Vector3(sd2 * (hw - 0.3), y + 1.2, e))
		# side walks to the bow
		_inv(Vector3(sd2 * (w + 0.05), h - 0.3, z0 - 3.0), Vector3(sd2 * (hw - 0.45), y, z1 + 1.0))
		_inv(Vector3(sd2 * (hw - 0.45), y, z0 - 3.0), Vector3(sd2 * (hw - 0.25), y + 1.2, z1))
	_inv(Vector3(-hw, y, e - 0.1), Vector3(hw, y + 1.2, e + 0.2))
	# (the bow stays the crew's)
	_inv(Vector3(-hw, y, z0 - 3.2), Vector3(hw, y + 1.2, z0 - 3.0))
	sofa(Vector3(0, y, e - 1.0), 0.0, minf(hw * 1.2, 5.0), Color(0.92, 0.92, 0.9))
	start = Vector3(hw * 0.35, y, L * 0.3)
	outdoor.append(AABB(Vector3(-hw, y, L * 0.32), Vector3(hw * 2.0, 3, L * 0.2)))
	act("sea", Vector3(-hw + 1.3, y, e - 2.4), "Смотреть на море", 1.5)
	# stairs to the upper deck
	var y2 := h + 2.75 + 0.23
	var sr := Rect2(-hw + 0.9, L * 0.32 - 5.2, 1.0, 5.0)
	_stairs(sr, y, y2, true)
	var u0: float = float(hs[0]) + 3.4
	var w2 := hw - 0.55
	var hole := Rect2(sr.position.x, sr.position.y, sr.size.x, sr.size.y + 0.2)
	for q: Rect2 in [Rect2(-w2, u0, w2 * 2.0, hole.position.y - u0), Rect2(hole.end.x, hole.position.y, w2 - hole.end.x, L * 0.32 - hole.position.y), Rect2(-w2, hole.position.y, hole.position.x + w2, L * 0.32 - hole.position.y)]:
		if q.size.x > 0.01:
			_inv(Vector3(q.position.x, y2 - 0.2, q.position.y), Vector3(q.end.x, y2, q.end.y))
	for sd3: float in [-1.0, 1.0]:
		_inv(Vector3(sd3 * w2, y2, u0), Vector3(sd3 * (w2 + 0.25), y2 + 1.2, L * 0.32))
	_inv(Vector3(-w2, y2, L * 0.32 - 0.2), Vector3(w2, y2 + 1.2, L * 0.32 + 0.1))
	_inv(Vector3(-w2, y2, u0), Vector3(w2, y2 + 2.5, L * 0.03))
	outdoor.append(AABB(Vector3(-hw, y2, L * 0.12), Vector3(hw * 2.0, 8, L * 0.21)))
	# jacuzzi, loungers, a bar
	var jz := L * 0.2
	_pool(Rect2(hw * 0.1, jz - 1.1, 2.2, 2.2), y2)
	for i in 3 if L > 60.0 else 2:
		lounger(Vector3(-hw * 0.1 + 0.4 - i * 0.9 + (1.6 if L > 60.0 else 0.4), y2, L * 0.32 - 1.7), PI, Color(0.92, 0.92, 0.9))
	act("wheel", Vector3(0, y2, L * 0.03 + 0.8), "К капитану: куда идём?", 1.7)
	spots.append({"p": Vector3(1.4, y2, L * 0.03 + 0.5), "yaw": PI, "anim": "idle", "role": "guard"})
	spots.append({"p": Vector3(1.6, y, zb + 2.6), "yaw": 0.0, "anim": "idle", "role": "office"})
	act("captain", Vector3(1.6, y, zb + 1.8), "Поговорить с экипажем", 1.2)

## a cabin whose door he has no key for: its door is shut
func locked(key_: String) -> void:
	for id: String in cabs:
		var c: Dictionary = cabs[id]
		if id == "own" or key_ == "all" or key_ == id:
			continue
		var d: Vector3 = c["door"]
		var x := signf(d.x) * 1.2
		_inv(Vector3(x - 0.08, d.y, d.z - 0.5), Vector3(x + 0.08, d.y + 2.1, d.z + 0.5))
		kit.box(Vector3(x - 0.05, d.y, d.z - 0.45), Vector3(x + 0.05, d.y + 2.05, d.z + 0.45), Color(0.45, 0.28, 0.16), false, "gloss")

func open_air(p: Vector3) -> bool:
	for a: AABB in outdoor:
		if a.has_point(p + Vector3(0, 0.5, 0)):
			return true
	return absf(p.x) > float(Ship.house(type)[2]) and Sea.kind(type) == "liner" and absf(p.y - float(sp["h"])) < 1.0
