class_name SeaBuild
extends RefCounted
## The passenger port of the city on the quay and the heads of the piers of the islands where the ships come alongside.
## Both in the frame of the port (Sea.frame): X along the edge, +Z out to the sea.

const HALL := Rect2(1486.0, -33.0, 108.0, 19.0)     # the terminal of the city
const Y := 4.02

static func make(p: String, col: StaticCollider, sw: SeaWorld) -> BuildKit:
	return _city(col, sw) if p == "" else _pier(p, col, sw)

static func _pier(p: String, col: StaticCollider, sw: SeaWorld) -> BuildKit:
	var k := BuildKit.new(Sea.frame(p), col)
	var y := Sea.PIER_Y
	var g := Sea.gen()
	var wood := Color(0.55, 0.42, 0.3)
	var conc := Color(0.66, 0.66, 0.64)
	k.box(Vector3(-4.5, y - 0.5, -23.0), Vector3(4.5, y - 0.004, -12.0), wood)
	k.box(Vector3(-140, y - 0.8, -14.0), Vector3(150, y - 0.004, 0.0), conc)
	k.paint(Rect2(-140, -0.9, 290, 0.35), y + 0.004, Color(0.95, 0.8, 0.15))
	k.paint(Rect2(-140, -13.8, 290, 0.2), y + 0.004, Color(0.9, 0.9, 0.9))
	for x in range(-134, 150, 14):
		var at := k.xf * Vector3(x, 0, -3.0)
		for z: float in [-2.5, -11.5]:
			k.cyl(Vector3(x, minf(g.height_at(at.x, at.z), -2.0) - 1.0, z), Vector3(x, y - 0.6, z), 0.45, conc * 0.8)
		k.cyl(Vector3(x, y, -0.5), Vector3(x, y + 0.55, -0.5), 0.22, Color(0.15, 0.15, 0.16), "metal", 8, true)
		if x % 28 == 6 or x % 28 == -22:
			k.beam(Vector3(x, y, -13.4), Vector3(x, y + 6.0, -13.4), 0.14, Color(0.2, 0.24, 0.27))
			k.glow(Vector3(x - 0.25, y + 5.9, -13.6), Vector3(x + 0.25, y + 6.1, -12.6), Color(1.0, 0.93, 0.78))
	# fenders
	for x2 in range(-128, 150, 12):
		k.box(Vector3(x2 - 0.5, y - 1.6, 0.0), Vector3(x2 + 0.5, y - 0.1, 0.4), Color(0.08, 0.08, 0.09), false)
	# the pavilion with the tickets
	var a := Vector3(18, y, -12.6)
	_pavilion(k, a, p)
	var o := sw.desk.bind(p)
	k.point("desk", a + Vector3(3.0, 0.1, 5.4), 2.6, "Кассы порта: паромы и круизы", o)
	k.point("launch", Vector3(-9.0, y + 0.1, -11.0), 2.4, "Катер на рейд", sw.launch.bind(p), sw.can_launch.bind(p))
	k.lamp(Vector3(21, y + 3.2, -9.0), 13.0, 1.4, Color(1.0, 0.9, 0.75))
	k.lamp(Vector3(-20, y + 6.0, -8.0), 22.0, 1.4, Color(1.0, 0.93, 0.8))
	return k

static func _pavilion(k: BuildKit, a: Vector3, p: String) -> void:
	var white := Color(0.93, 0.94, 0.94)
	var acc := Color("0f766e")
	k.box(a, a + Vector3(12, 1.0, 3.0), white)
	k.box(a + Vector3(-0.1, 1.0, 2.6), a + Vector3(12.1, 1.08, 3.3), acc, false)
	k.box(a, a + Vector3(12, 3.2, 0.15), white)
	k.box(a + Vector3(-1.0, 3.2, -0.6), a + Vector3(13.0, 3.45, 7.4), white, false)
	k.box(a + Vector3(-1.0, 3.2, 7.38), a + Vector3(13.0, 3.7, 7.46), acc, false)
	for x: float in [-0.6, 12.6]:
		k.cyl(a + Vector3(x, 0, 7.0), a + Vector3(x, 3.2, 7.0), 0.08, white, "metal", 8, true)
	k.text("ПОРТ «%s»" % String(Air.PORT_NAME[p]).to_upper(), a + Vector3(6, 4.25, 7.2), 0.95, Color.WHITE, 0.0, 260.0, true)
	k.text("КАССЫ", a + Vector3(6, 2.5, 0.2), 0.5, acc, 0.0, 60.0)
	for i in 2:
		k.person(a + Vector3(3.0 + i * 5.0, 0, 1.6), PI, "idle", "office", "sea%s%d" % [p, i])
	for i2 in 3:
		k.box(a + Vector3(1.5 + i2 * 4.0, 0, 5.4), a + Vector3(3.9 + i2 * 4.0, 0.45, 5.9), Color(0.5, 0.36, 0.22)) if i2 != 0 else k.plant(a + Vector3(-0.2, 0, 4.4), true)
	k.person(a + Vector3(7.0, 0, 7.8), PI, "idle", "show", "seaq%s" % p)

## glass hall between the street and the quay
static func _city(col: StaticCollider, sw: SeaWorld) -> BuildKit:
	var k := BuildKit.new(Sea.frame(""), col)
	var r := HALL
	var y := Y
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var h := 8.6
	var white := Color(0.94, 0.95, 0.95)
	var acc := Color("0f766e")
	var glass := Color(0.5, 0.72, 0.8, 0.28)
	k.flat(Rect2(x0 - 4, z0 - 3, r.size.x + 8, r.size.y + 5), y + 0.16, Color(0.75, 0.74, 0.7))
	k.flat(r, y + 0.18, Color(0.62, 0.6, 0.55), "gloss", 0.0)
	# the esplanade along the quay
	k.flat(Rect2(1190, -38.0, 296.0 - 8.0, 35.4), y + 0.05, Color(0.56, 0.55, 0.52))
	k.flat(Rect2(985, -11.6, 1060.0, 9.0), y + 0.06, Color(0.5, 0.5, 0.49))
	k.flat(Rect2(1602, -38.0, 443.0, 26.5), y + 0.05, Color(0.33, 0.33, 0.35))
	for bx: float in [Sea.berth("", "F0").x, Sea.berth("", "F1").x, Sea.berth("", "F2").x]:
		for i8 in 5:
			k.paint(Rect2(bx - 9.0 + i8 * 3.6, -33.0, 0.14, 19.0), y + 0.065, Color(0.92, 0.92, 0.9))
		k.paint(Rect2(bx - 9.0, -14.2, 14.4, 0.4), y + 0.065, Color(0.95, 0.8, 0.15))
	for i9 in 27:
		var lx := 1008.0 + i9 * 36.0
		k.beam(Vector3(lx, y, -12.6), Vector3(lx, y + 6.6, -12.6), 0.13, Color(0.2, 0.24, 0.27))
		k.glow(Vector3(lx - 0.22, y + 6.5, -12.6), Vector3(lx + 0.22, y + 6.66, -11.2), Color(1.0, 0.93, 0.78))
		k.col.add_box(k.xf * Transform3D(Basis(), Vector3(lx, y + 3.0, -12.6)), Vector3(0.25, 6.0, 0.25))
	var own := Harbour.port()
	for h2: Array in OWN:
		if not own.is_empty() and Firm.part(own, h2[0]) > 0:
			_own_hall(k, h2, own, sw)
	for i10 in 7:
		var tx := 1205.0 + i10 * 40.0
		if tx + 14.0 > (OWN[0][1] as Rect2).position.x - 6.0 and tx < (OWN[0][1] as Rect2).end.x + 2.0 and not own.is_empty() and Firm.part(own, "pass") > 0:
			continue
		k.box(Vector3(tx, y, -30.0), Vector3(tx + 14.0, y + 0.5, -26.5), Color(0.6, 0.58, 0.53))
		k.flat(Rect2(tx + 0.3, -29.7, 13.4, 2.9), y + 0.52, Color(0.2, 0.42, 0.16))
		for i11 in 3:
			k.plant(Vector3(tx + 2.5 + i11 * 4.5, y + 0.4, -28.2), true)
		k.box(Vector3(tx + 3.0, y, -25.4), Vector3(tx + 11.0, y + 0.46, -24.8), Color(0.5, 0.36, 0.22))
	k.paint(Rect2(x0 + 2, (z0 + z1) * 0.5 - 1.4, r.size.x - 4, 2.8), y + 0.19, Color(0.2, 0.42, 0.45))
	var f := y + 0.18
	# doors: two to the street, two to the quay
	var gates := [[x0 + 24.0, x0 + 30.0], [x1 - 30.0, x1 - 24.0]]
	for z: float in [z0, z1]:
		var at := x0
		for g: Array in gates + [[x1, x1]]:
			k.pane(Vector3(at, f, z - 0.05), Vector3(float(g[0]), f + h, z + 0.05), glass)
			if float(g[0]) < x1:
				k.pane(Vector3(float(g[0]), f + 2.9, z - 0.05), Vector3(float(g[1]), f + h, z + 0.05), glass)
				k.slide(Vector3(float(g[0]) + 0.05, f, z - 0.04), Vector3((float(g[0]) + float(g[1])) * 0.5, f + 2.85, z + 0.04), Vector3(-2.8, 0, 0), Color(0.5, 0.72, 0.8, 0.35))
				k.slide(Vector3((float(g[0]) + float(g[1])) * 0.5, f, z - 0.04), Vector3(float(g[1]) - 0.05, f + 2.85, z + 0.04), Vector3(2.8, 0, 0), Color(0.5, 0.72, 0.8, 0.35))
			at = g[1]
		for i in 19:
			var x := x0 + i * 6.0
			k.box(Vector3(x - 0.14, f, z - 0.2), Vector3(x + 0.14, f + h, z + 0.2), white)
	for x2: float in [x0, x1]:
		k.pane(Vector3(x2 - 0.05, f, z0), Vector3(x2 + 0.05, f + h, z1), glass)
	# the roof: a wave of three slabs
	for i2 in 6:
		var a := x0 - 3.0 + i2 * 19.0
		var up := 0.7 if i2 % 2 == 0 else 0.0
		k.box(Vector3(a, f + h + up, z0 - 3.5), Vector3(a + 19.0, f + h + up + 0.5, z1 + 3.5), white)
	for s: Array in [[z0 - 3.6, PI], [z1 + 3.6, 0.0]]:
		k.text("МОРСКОЙ ПОРТ САН-МИРАДО", Vector3((x0 + x1) * 0.5, f + h + 3.0, float(s[0])), 2.6, Color(0.05, 0.5, 0.5), float(s[1]), 900.0, true)
	k.box(Vector3((x0 + x1) * 0.5 - 24, f + h + 1.2, -24.2), Vector3((x0 + x1) * 0.5 + 24, f + h + 1.5, -23.8), Color(0.3, 0.32, 0.34), false)
	# ticket desks in the middle, the board above them
	var cx := (x0 + x1) * 0.5
	k.box(Vector3(cx - 9, f, -25.0), Vector3(cx + 9, f + 1.05, -24.1), acc)
	k.box(Vector3(cx - 9.2, f + 1.05, -25.1), Vector3(cx + 9.2, f + 1.12, -24.0), Color(0.95, 0.94, 0.9), false, "gloss")
	k.box(Vector3(cx - 9, f, -22.2), Vector3(cx + 9, f + 6.6, -21.9), white)
	k.box(Vector3(cx - 8.6, f + 2.6, -22.28), Vector3(cx + 8.6, f + 6.2, -22.2), Color(0.03, 0.05, 0.08), false)
	for i3 in 7:
		var l := k.text("", Vector3(cx + 8.2, f + 5.85 - i3 * 0.48, -22.32), 0.34, Color(1.0, 0.82, 0.35) if i3 > 0 else Color(0.6, 0.85, 1.0), PI, 60.0, true, 16.4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.set_meta("row", i3)
		sw.lines.append(l)
	for i4 in 3:
		k.person(Vector3(cx - 6.0 + i4 * 6.0, f, -23.2), 0.0, "idle", "office", "seac%d" % i4)
	k.point("desk", Vector3(cx, f + 0.1, -26.0), 5.0, "Кассы порта: паромы и круизы", sw.desk.bind(""))
	k.point("launch", Vector3(x0 - 10.0, Sea.QUAY_Y + 0.1, -4.0), 2.4, "Катер на рейд", sw.launch.bind(""), sw.can_launch.bind(""))
	# the café, seats, plants
	k.box(Vector3(x0 + 4, f, -18.0), Vector3(x0 + 14, f + 1.05, -17.2), Color(0.45, 0.28, 0.16))
	k.box(Vector3(x0 + 4, f, -15.0), Vector3(x0 + 14, f + 2.4, -14.6), Color(0.3, 0.2, 0.13))
	k.text("КАФЕ «ЯКОРЬ»", Vector3(x0 + 9, f + 2.9, -14.7), 0.6, Color(1.0, 0.8, 0.45), PI, 60.0, true)
	k.person(Vector3(x0 + 9, f, -16.2), 0.0, "idle", "barista", "seacafe")
	k.point("cafe", Vector3(x0 + 9, f + 0.1, -19.0), 2.4, "Кофе и сэндвич ($12)", sw.snack)
	for i5 in 5:
		for z3: float in [-30.0, -18.6]:
			var x3 := x1 - 8.0 - i5 * 4.6
			if absf(x3 - (x1 - 27.0)) < 4.2:
				continue
			k.box(Vector3(x3 - 1.6, f, z3 - 0.25), Vector3(x3 + 1.6, f + 0.44, z3 + 0.3), Color(0.16, 0.36, 0.46))
			k.box(Vector3(x3 - 1.6, f + 0.44, z3 + 0.22), Vector3(x3 + 1.6, f + 0.95, z3 + 0.3), Color(0.16, 0.36, 0.46), false)
			k.person(Vector3(x3 - 0.7, f, z3 - 0.1), 0.0, "sit", "show", "seap%d%d" % [i5, int(z3)])
	for q: Vector2 in [Vector2(x0 + 1.4, z0 + 1.4), Vector2(x1 - 1.4, z0 + 1.4), Vector2(x0 + 1.4, z1 - 1.4), Vector2(x1 - 1.4, z1 - 1.4), Vector2(cx - 11, -23), Vector2(cx + 11, -23)]:
		k.plant(Vector3(q.x, f, q.y), true)
	for i6 in 4:
		k.lamp(Vector3(x0 + 14 + i6 * 27.0, f + 6.4, -23.5), 22.0, 1.5, Color(1.0, 0.93, 0.82))
	for i7 in 9:
		k.glow(Vector3(x0 + 6 + i7 * 12.0, f + h - 0.12, -24.4), Vector3(x0 + 8 + i7 * 12.0, f + h - 0.02, -22.4), Color(1.0, 0.96, 0.88))
	# signs of the berths and the lanes for cars on the quay
	var qy := Sea.QUAY_Y
	for b: Array in [["L0", "ПРИЧАЛ 1 • КРУИЗЫ"], ["F0", "ПРИЧАЛ 2 • ПАРОМ"], ["F1", "ПРИЧАЛ 3 • ПАРОМ"], ["F2", "ПРИЧАЛ 4 • ПАРОМ"], ["F3", "ПРИЧАЛ 6 • ПАРОМ"], ["E0", "ЭКСКУРСИИ"]]:
		var bx := Sea.berth("", b[0]).x
		k.beam(Vector3(bx - 7, qy, -7.0), Vector3(bx - 7, qy + 5.4, -7.0), 0.22, Color(0.3, 0.33, 0.36))
		k.beam(Vector3(bx + 1, qy, -7.0), Vector3(bx + 1, qy + 5.4, -7.0), 0.22, Color(0.3, 0.33, 0.36))
		k.box(Vector3(bx - 7.4, qy + 4.0, -7.12), Vector3(bx + 1.4, qy + 5.3, -6.88), acc, false)
		k.text(b[1], Vector3(bx - 3, qy + 4.65, -7.14), 0.72, Color.WHITE, PI, 220.0, true, 8.2)
		k.text(b[1], Vector3(bx - 3, qy + 4.65, -6.86), 0.72, Color.WHITE, 0.0, 220.0, true, 8.2)
		k.col.add_box(k.xf * Transform3D(Basis(), Vector3(bx - 7, qy + 2.7, -7)), Vector3(0.3, 5.4, 0.3))
		k.col.add_box(k.xf * Transform3D(Basis(), Vector3(bx + 1, qy + 2.7, -7)), Vector3(0.3, 5.4, 0.3))
	return k

## [part of the enterprise «port», its place on the quay, sign, colour]
const OWN := [["pass", Rect2(1262, -32, 54, 17), "ПАРОМНЫЙ ТЕРМИНАЛ", "2563eb"], ["cruise", Rect2(1066, -34, 96, 19), "КРУИЗНЫЙ ТЕРМИНАЛ", "b8860b"]]

## the halls the player's own port company has built: people wait here for his ferries and liners
static func _own_hall(k: BuildKit, h2: Array, own: Dictionary, sw: SeaWorld) -> void:
	var r: Rect2 = h2[1]
	var acc := Color(String((own.get("look", {}) as Dictionary).get("accent", h2[3])))
	var white := Color(0.93, 0.94, 0.95)
	var glass := Color(0.5, 0.72, 0.8, 0.28)
	var f := Y + 0.16
	var h := 6.4
	var c := r.get_center().x
	var z0 := r.position.y
	var z1 := r.end.y
	k.box(Vector3(r.position.x - 2, Y - 1.2, z0 - 2), Vector3(r.end.x + 2, f - 0.02, z1 + 3.6), Color(0.7, 0.69, 0.66))
	k.flat(r, f, Color(0.42, 0.45, 0.48), "gloss", 0.0)
	k.paint(Rect2(r.position.x + 1.5, (z0 + z1) * 0.5 - 1.3, r.size.x - 3.0, 2.6), f + 0.012, acc.lerp(Color(0.4, 0.4, 0.42), 0.5))
	for z: float in [z0, z1]:
		k.pane(Vector3(r.position.x, f, z - 0.05), Vector3(c - 2.4, f + h, z + 0.05), glass)
		k.pane(Vector3(c + 2.4, f, z - 0.05), Vector3(r.end.x, f + h, z + 0.05), glass)
		k.pane(Vector3(c - 2.4, f + 3.0, z - 0.05), Vector3(c + 2.4, f + h, z + 0.05), glass)
		k.slide(Vector3(c - 2.4, f, z - 0.04), Vector3(c, f + 2.95, z + 0.04), Vector3(-2.2, 0, 0), Color(0.5, 0.72, 0.8, 0.35))
		k.slide(Vector3(c, f, z - 0.04), Vector3(c + 2.4, f + 2.95, z + 0.04), Vector3(2.2, 0, 0), Color(0.5, 0.72, 0.8, 0.35))
		var x := r.position.x
		while x <= r.end.x + 0.1:
			if absf(x - c) > 2.3:
				k.box(Vector3(x - 0.13, f, z - 0.18), Vector3(x + 0.13, f + h, z + 0.18), white)
			x += 6.0
	for x2: float in [r.position.x, r.end.x]:
		k.box(Vector3(x2 - 0.12, f, z0), Vector3(x2 + 0.12, f + h, z1), white)
	k.box(Vector3(r.position.x - 1.6, f + h, z0 - 3.0), Vector3(r.end.x + 1.6, f + h + 0.45, z1 + 3.0), white)
	k.box(Vector3(r.position.x - 1.64, f + h + 0.08, z0 - 3.04), Vector3(r.end.x + 1.64, f + h + 0.34, z1 + 3.04), acc, false)
	for s: Array in [[z0 - 2.4, PI], [z1 + 2.4, 0.0]]:
		k.text(String(h2[2]), Vector3(c, f + h + 1.7, float(s[0])), 1.7, acc, float(s[1]), 520.0, true, r.size.x)
	# the counters of the company, seats, a shop
	k.box(Vector3(c + 7, f, -24.0), Vector3(c + 17, f + 1.05, -23.1), acc)
	k.box(Vector3(c + 7, f, -20.6), Vector3(c + 17, f + 3.6, -20.4), white)
	k.text(String(own["name"]), Vector3(c + 12, f + 2.6, -20.64), 0.6, acc, PI, 60.0, true, 9.4)
	for i in 2:
		k.person(Vector3(c + 9.5 + i * 5.0, f, -22.0), 0.0, "idle", "office", "own%s%d" % [h2[0], i])
	k.point("own_" + String(h2[0]), Vector3(c + 12, f + 0.1, -25.4), 3.4, "Стойка компании: билеты", sw.desk.bind(""))
	for i2 in 4:
		var x3 := c - 7.0 - i2 * 4.6
		for z3: float in [z0 + 3.4, z1 - 4.4]:
			k.box(Vector3(x3 - 1.6, f, z3 - 0.25), Vector3(x3 + 1.6, f + 0.44, z3 + 0.3), Color(0.16, 0.3, 0.46))
			k.box(Vector3(x3 - 1.6, f + 0.44, z3 + 0.22), Vector3(x3 + 1.6, f + 0.95, z3 + 0.3), Color(0.16, 0.3, 0.46), false)
			k.person(Vector3(x3 + 0.6, f, z3 - 0.1), 0.0, "sit", "show", "own%s%d%d" % [h2[0], i2, int(z3)])
	for q: Vector2 in [Vector2(r.position.x + 1.3, z0 + 1.3), Vector2(r.end.x - 1.3, z0 + 1.3), Vector2(r.position.x + 1.3, z1 - 1.3), Vector2(r.end.x - 1.3, z1 - 1.3)]:
		k.plant(Vector3(q.x, f, q.y), true)
	var n := 2 if r.size.x < 60.0 else 3
	for i3 in n:
		var lx := r.position.x + r.size.x * (i3 + 0.5) / n
		k.lamp(Vector3(lx, f + 5.0, (z0 + z1) * 0.5), 18.0, 1.4, Color(1.0, 0.93, 0.82))
		k.glow(Vector3(lx - 3, f + h - 0.1, (z0 + z1) * 0.5 - 0.5), Vector3(lx + 3, f + h - 0.02, (z0 + z1) * 0.5 + 0.5), Color(1.0, 0.96, 0.88))
