class_name AutodromeBuild
extends RefCounted
## Makes the autodrome visible and solid: ribbons of asphalt with kerbs, gravel and barriers that follow the RaceLine,
## the pits with twenty boxes, stands, the registration pavilion, the speed line over the sea and the test ground.
## All in world coordinates. ground() stays for ever (one cheap mesh seen from afar); the rest in steps, one per frame.

const Y := Autodrome.Y
const ASPHALT := Color(0.2, 0.2, 0.215)
const RED := Color(0.82, 0.1, 0.09)
const WHITE := Color(0.93, 0.93, 0.92)
const STEEL := Color(0.68, 0.7, 0.72)
const SPONSORS := ["ТРОПИК КОЛА", "РАДИО ЛАГУНА", "ПАЛЬМА БАНК", "ШИНЫ ТОРНАДО", "СЕВЕР ОЙЛ", "МИРАДО ПЛАЗА", "КАСТИЛЬО КАСТОМС", "БУРГЕР БОМБА", "ОТЕЛЬ БРИЗ", "ТЕЛЕКАНАЛ 7"]
const STEPS := ["_circuit", "_barriers_gp", "_barriers_link", "_pits", "_stands", "_paddock", "_strip", "_test_ground"]

# ------------------------------------------------------------------ what is always there
static func ground(col: StaticCollider) -> Node3D:
	var root := Node3D.new()
	var road := MeshBuilder.new()
	road.use_uv2 = true
	var gp := Autodrome.track("gp")
	ribbon(road, gp, 0, gp.size(), 0.05)
	var s := Autodrome.track("short")
	var link := link_range()
	ribbon(road, s, link[0], link[1] - link[0], 0.045)
	# the speed line: on the ground, then a deck over the sea
	var x0 := Autodrome.STRIP_X0 + 60.0
	var x1 := Autodrome.STRIP_X0 - Autodrome.STRIP_LEN
	var z := Autodrome.STRIP_Z
	var h := Autodrome.STRIP_HALF
	road.uv2 = Vector2(9, x0 - x1)
	road.col = Color(h * 2.0 / 40.0, 0.5, 0, 1)
	var n := 26
	for k in n:
		var a := lerpf(x0, x1, float(k) / n)
		var b := lerpf(x0, x1, float(k + 1) / n)
		road.add_quad(Vector3(a, Y + 0.05, z + h), Vector3(a, Y + 0.05, z - h), Vector3(b, Y + 0.05, z - h), Vector3(b, Y + 0.05, z + h), Vector3.UP,
			Vector2(0, x0 - a), Vector2(h * 2.0, x0 - a), Vector2(h * 2.0, x0 - b), Vector2(0, x0 - b))
	_mi(root, road, Mats.get_mat("road"), 3200.0)
	var deck := MeshBuilder.new()
	deck.col = Color(0.66, 0.65, 0.62)
	var sx := Autodrome.SHORE_X
	deck.add_box(Vector3(x1 - 20.0, Y - 0.9, z - h - 1.6), Vector3(sx, Y + 0.02, z + h + 1.6), true)
	for sd: float in [-1.0, 1.0]:
		deck.add_box(Vector3(x1 - 20.0, Y, z + sd * (h + 1.3) - 0.25), Vector3(sx, Y + 1.0, z + sd * (h + 1.3) + 0.25), false)
		col.add_aabb(Vector3(x1 - 20.0, Y - 0.5, z + sd * (h + 1.3) - 0.3), Vector3(sx, Y + 1.3, z + sd * (h + 1.3) + 0.3))
	var px := sx - 20.0
	while px > x1:
		for sd2: float in [-7.0, 7.0]:
			deck.add_cylinder(Vector3(px, -14.0, z + sd2), Vector3(px, Y - 0.8, z + sd2), 1.0, 1.0, 8, false)
		deck.add_box(Vector3(px - 1.1, Y - 2.0, z - 9.5), Vector3(px + 1.1, Y - 0.85, z + 9.5), true)
		col.add_aabb(Vector3(px - 1.0, -14.0, z - 8.0), Vector3(px + 1.0, Y - 0.8, z + 8.0))
		px -= 40.0
	# the end: soft tyres in front of a wall
	deck.col = Color(0.1, 0.1, 0.11)
	deck.add_box(Vector3(x1 - 16.0, Y, z - h), Vector3(x1 - 8.0, Y + 1.5, z + h), false)
	deck.col = RED
	deck.add_box(Vector3(x1 - 20.0, Y, z - h - 1.6), Vector3(x1 - 17.0, Y + 3.2, z + h + 1.6), false)
	col.add_aabb(Vector3(x1 - 22.0, Y - 1.0, z - h - 2.0), Vector3(x1 - 8.0, Y + 6.0, z + h + 2.0))
	_mi(root, deck, Mats.get_mat("prop"), 3200.0)
	# the deck in pieces: one box 2.6 km long would be a poor thing to drive on
	var a2 := sx
	while a2 > x1 - 20.0:
		var b2 := maxf(a2 - 200.0, x1 - 20.0)
		col.add_aabb(Vector3(b2, Y - 1.0, z - h - 1.6), Vector3(a2 + (3.0 if a2 == sx else 0.0), Y, z + h + 1.6))
		a2 = b2
	return root

static func _mi(root: Node3D, mb: MeshBuilder, m: Material, far: float, shadow := false) -> MeshInstance3D:
	if mb.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, m)
	mi.visibility_range_end = far
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

## where the short circuit leaves the long one: [first point, last point + 1] of its own piece of road
static func link_range() -> Array:
	var s := Autodrome.track("short")
	var gp := Autodrome.track("gp")
	var a := -1
	var b := -1
	for i in s.size():
		var p := s.c[i]
		if p.x > -4040.0 and p.x < -3560.0 and p.z > 1600.0:
			var j := gp.find(p)
			if gp.c[j].distance_to(p) > 1.2:
				if a < 0:
					a = i
				b = i
	return [a - 3, b + 4]

static func ribbon(mb: MeshBuilder, t: RaceLine, from: int, cnt: int, up: float, type := 8.0) -> void:
	mb.uv2 = Vector2(type, t.length)
	for k in cnt:
		var i := t._ix(from + k)
		var j := t._ix(i + 1)
		if i == j:
			continue
		var h0 := t.half[i]
		var h1 := t.half[j]
		var o := Vector3(0, up, 0)
		mb.col = Color(h0 * 2.0 / 40.0, clampf(0.5 + t.off[i] / (h0 * 2.0), 0.0, 1.0), 0, 1)
		mb.add_quad(t.c[i] - t.rt[i] * h0 + o, t.c[i] + t.rt[i] * h0 + o, t.c[j] + t.rt[j] * h1 + o, t.c[j] - t.rt[j] * h1 + o, Vector3.UP,
			Vector2(0, i * t.ds), Vector2(h0 * 2.0, i * t.ds), Vector2(h1 * 2.0, (i + 1) * t.ds), Vector2(0, (i + 1) * t.ds))

# ------------------------------------------------------------------ kerbs and gravel
static func _circuit(kit: BuildKit, _w: RaceWorld) -> void:
	var gp := Autodrome.track("gp")
	var s := Autodrome.track("short")
	var link := link_range()
	_edges(kit, gp, 0, gp.size(), true)
	_edges(kit, s, int(link[0]), int(link[1]) - int(link[0]), false)
	# start and finish, places on the grid
	var g := kit.mb("matte")
	for a in 2:
		for b in 14:
			g.col = WHITE if (a + b) % 2 == 0 else Color(0.06, 0.06, 0.07)
			_sheet(g, Rect2(Autodrome.START_X - 0.8 + a * 0.8, 1493.0 + b, 0.8, 1.0), 0.066)
	g.col = WHITE
	for k in 12:
		var q := gp.grid(k)
		var p: Vector3 = q[0]
		_sheet(g, Rect2(p.x - 2.9, p.z - 1.3, 0.18, 2.6), 0.066)
		_sheet(g, Rect2(p.x - 2.9, p.z - 1.3, 1.6, 0.15), 0.066)
		_sheet(g, Rect2(p.x - 2.9, p.z + 1.15, 1.6, 0.15), 0.066)
	# how far to the corner
	for i in range(0, gp.size()):
		if absf(gp.bend[i]) < 0.008 and absf(gp.bend[gp._ix(i + 1)]) >= 0.008:
			var straight := 0
			while straight < 60 and absf(gp.bend[gp._ix(i - straight)]) < 0.008:
				straight += 1
			if straight < 24:
				continue
			for d in [50, 100, 150]:
				var j := gp._ix(i - int(d / gp.ds))
				var sd := -signf(gp.bend[gp._ix(i + 3)])
				var p2 := gp.c[j] + gp.rt[j] * sd * (gp.half[j] + 3.4)
				_board(kit, p2, gp.yaw(j) + PI, str(d), Vector2(1.5, 0.9), 0.7, Color(0.95, 0.95, 0.95), Color(0.08, 0.08, 0.1), 1.5)

static func _sheet(b: MeshBuilder, r: Rect2, up: float) -> void:
	b.add_quad(Vector3(r.position.x, Y + up, r.position.y), Vector3(r.end.x, Y + up, r.position.y), Vector3(r.end.x, Y + up, r.end.y), Vector3(r.position.x, Y + up, r.end.y), Vector3.UP)

static func _edges(kit: BuildKit, t: RaceLine, from: int, cnt: int, gravel: bool) -> void:
	var b := kit.mb("matte")
	for k in cnt:
		var i := t._ix(from + k)
		var j := t._ix(i + 1)
		# the bend some metres around: kerbs begin before the apex and end after it
		var q := 0.0
		for o in range(-3, 4):
			var x := t.bend[t._ix(i + o)]
			if absf(x) > absf(q):
				q = x
		if absf(q) < 0.0055:
			continue
		var inn := signf(q)
		for sd: float in [inn, -inn]:
			for m in 2:
				b.col = RED if (i * 2 + m) % 2 == 0 else WHITE
				var a0 := t.c[i].lerp(t.c[j], m * 0.5) + t.rt[i].lerp(t.rt[j], m * 0.5) * sd * (t.half[i] - 0.05)
				var a1 := t.c[i].lerp(t.c[j], m * 0.5 + 0.5) + t.rt[i].lerp(t.rt[j], m * 0.5 + 0.5) * sd * (t.half[i] - 0.05)
				var o0 := t.rt[i] * sd * 1.1
				_strip4(b, a0, a1, a1 + o0, a0 + o0, 0.075, sd)
		if gravel and absf(q) > 0.0065:
			b.col = Color(0.56, 0.53, 0.47) if i % 2 == 0 else Color(0.53, 0.5, 0.44)
			var g0 := t.c[i] - t.rt[i] * inn * (t.half[i] + 2.4)
			var g1 := t.c[j] - t.rt[j] * inn * (t.half[j] + 2.4)
			_strip4(b, g0, g1, g1 - t.rt[j] * inn * 18.0, g0 - t.rt[i] * inn * 18.0, 0.03, -inn)

## a flat piece from (a, b) at the asphalt out to (c, d); sd: on which side of the road it lies
static func _strip4(b: MeshBuilder, a: Vector3, a1: Vector3, o1: Vector3, o0: Vector3, up: float, sd: float) -> void:
	var u := Vector3(0, up, 0)
	if sd > 0.0:
		b.add_quad(a + u, o0 + u, o1 + u, a1 + u, Vector3.UP)
	else:
		b.add_quad(o0 + u, a + u, a1 + u, o1 + u, Vector3.UP)

# ------------------------------------------------------------------ barriers
static func _barriers_gp(kit: BuildKit, _w: RaceWorld) -> void:
	var s := Autodrome.track("short")
	var link := link_range()
	var gate := PackedVector3Array()
	for i in range(int(link[0]), int(link[1])):
		gate.append(s.c[i])
	_barriers(kit, Autodrome.track("gp"), 0, Autodrome.track("gp").size(), gate, Autodrome.HALF + 2.0, 9.0)
	# the north side of the pits: closed but for the way out of the paddock and both ends of the pit lane
	for seg in [[Vector3(-3624, Y, 1464), Vector3(-3492, Y, 1464)], [Vector3(-3492, Y, 1464), Vector3(-3430, Y, 1483)], [Vector3(-3800, Y, 1464), Vector3(-4066, Y, 1464)], [Vector3(-4066, Y, 1464), Vector3(-4116, Y, 1481)]]:
		_rail(kit, seg[0], seg[1], false)

static func _barriers_link(kit: BuildKit, _w: RaceWorld) -> void:
	var gp := Autodrome.track("gp")
	var gate := PackedVector3Array()
	for i in gp.size():
		if gp.c[i].z > 1600.0 and gp.c[i].z < 1960.0:
			gate.append(gp.c[i])
	var link := link_range()
	_barriers(kit, Autodrome.track("short"), int(link[0]), int(link[1]) - int(link[0]), gate, Autodrome.HALF + 7.5, 7.0)

static func _barriers(kit: BuildKit, t: RaceLine, from: int, cnt: int, gate: PackedVector3Array, gap: float, base: float) -> void:
	for sd: float in [-1.0, 1.0]:
		# how far away: far on the outside of the corners
		var d := PackedFloat32Array()
		for k in cnt:
			var out := 0.0
			for o in range(-9, 7):
				var q := -t.bend[t._ix(from + k + o)] * sd
				out = maxf(out, clampf((q - 0.005) / 0.008, 0.0, 1.0))
			d.append(base + 13.0 * out)
		for r in 6:
			var e := d.duplicate()
			for k in cnt:
				e[k] = (d[maxi(k - 1, 0)] + d[k] + d[mini(k + 1, cnt - 1)]) / 3.0
			d = e
		var run := PackedVector3Array()
		var hot := false
		for k in cnt + 1:
			var i := t._ix(from + k)
			var p := t.c[i] + t.rt[i] * sd * (t.half[i] + d[k % cnt])
			var open := p.z < 1494.0 and p.x < -3436.0 and p.x > -4112.0
			if not open:
				for g in gate:
					if Vector2(g.x - p.x, g.z - p.z).length_squared() < gap * gap:
						open = true
						break
			# (where the road doubles back the wall of one part must not stand on the other)
			if not open:
				var j := t.find(p)
				open = absf(t.side(p, j)) < t.half[j] + 4.0
			var bend_here := d[k % cnt] > base + 4.0
			if open or k == cnt or bend_here != hot:
				if not open:
					run.append(p)
				_wall(kit, run, hot)
				run = PackedVector3Array()
			if not open:
				run.append(p)
			hot = bend_here

## a chain of points as straight pieces of barrier, as long as they fit
static func _wall(kit: BuildKit, pts: PackedVector3Array, tyres: bool) -> void:
	var a := 0
	while a < pts.size() - 1:
		var b := a + 1
		while b < pts.size() - 1 and pts[a].distance_to(pts[b + 1]) < 40.0:
			var ok := true
			var dir := (pts[b + 1] - pts[a]).normalized()
			for m in range(a + 1, b + 1):
				if absf(dir.cross(pts[m] - pts[a]).y) > 0.22:
					ok = false
					break
			if not ok:
				break
			b += 1
		_rail(kit, pts[a], pts[b], tyres)
		a = b

static func _rail(kit: BuildKit, a: Vector3, b: Vector3, tyres: bool) -> void:
	var l := a.distance_to(b)
	if l < 0.3:
		return
	var t := Transform3D(Basis.looking_at((b - a) / l, Vector3.UP), (a + b) * 0.5)
	kit.box_t(t.translated(Vector3(0, 0.62, 0)), Vector3(0.12, 0.42, l + 0.1), STEEL)
	kit.box_t(t.translated(Vector3(0, 0.2, 0)), Vector3(0.1, 0.14, l + 0.1), STEEL.darkened(0.2))
	if tyres:
		var n := maxi(1, int(l / 2.0))
		for k in n:
			var q := a.lerp(b, (k + 0.5) / n)
			kit.box_t(Transform3D(t.basis, q + Vector3(0, 0.55, 0)), Vector3(0.95, 1.1, l / n), Color(0.07, 0.07, 0.075) if k % 4 != 0 else (RED if k % 8 == 0 else WHITE))
	if kit.col != null:
		kit.col.add_box(t.translated(Vector3(0, 0.5, 0)), Vector3(0.9 if tyres else 0.35, 2.4, l + 0.15))

static func _board(kit: BuildKit, p: Vector3, yaw: float, text: String, size: Vector2, letter: float, bg: Color, fg: Color, up := 0.0, glow := false) -> Label3D:
	var t := Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, up + size.y * 0.5, 0))
	kit.box_t(t, Vector3(size.x, size.y, 0.1), bg)
	if up > 0.0:
		for sd: float in [-0.35, 0.35]:
			var q := p + t.basis * Vector3(size.x * sd, 0, -0.05)
			kit.cyl(q, q + Vector3(0, up, 0), 0.05, STEEL, "metal", 6)
	return kit.text(text, t * Vector3(0, 0, 0.07), letter, fg, yaw, 260.0, glow, size.x * 0.92)

# ------------------------------------------------------------------ pits
static func _pits(kit: BuildKit, w: RaceWorld) -> void:
	var r := Autodrome.PITS
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	# the lane with its two ends
	kit.paint(Rect2(-4066, z1, 574, 15.5), Y + 0.035, ASPHALT)
	var g := kit.mb("matte")
	g.col = ASPHALT
	g.add_quad(Vector3(-3492, Y + 0.035, z1), Vector3(-3425, Y + 0.035, 1486), Vector3(-3440, Y + 0.035, 1494), Vector3(-3492, Y + 0.035, 1479.5), Vector3.UP)
	g.add_quad(Vector3(-4120, Y + 0.035, 1486), Vector3(-4066, Y + 0.035, z1), Vector3(-4066, Y + 0.035, 1479.5), Vector3(-4108, Y + 0.035, 1494), Vector3.UP)
	kit.paint(Rect2(-3637, 1437, 13, 27.2), Y + 0.034, ASPHALT)
	g.col = WHITE
	_sheet(g, Rect2(-4060, 1470.4, 565, 0.16), 0.05)
	g.col = Color(0.95, 0.75, 0.1)
	_sheet(g, Rect2(-3985, 1480.2, 480, 0.2), 0.05)
	# the wall between lane and track, with the little stands of the engineers
	kit.box(Vector3(-3985, Y, 1481), Vector3(-3505, Y + 1.05, 1481.5), Color(0.8, 0.8, 0.78))
	for k in 10:
		var cx := x0 + 8.0 + k * 16.0
		kit.box(Vector3(cx - 2.0, Y + 0.02, 1482), Vector3(cx + 2.0, Y + 0.5, 1484.2), Color(0.25, 0.26, 0.3))
		kit.box(Vector3(cx - 2.1, Y + 2.5, 1481.6), Vector3(cx + 2.1, Y + 2.62, 1484.4), TEAM_COL[k % TEAM_COL.size()], false)
		for sd: float in [-2.0, 2.0]:
			kit.beam(Vector3(cx + sd, Y + 0.5, 1484.1), Vector3(cx + sd, Y + 2.5, 1484.1), 0.07, STEEL)
		kit.glow(Vector3(cx - 1.5, Y + 1.25, 1482.05), Vector3(cx + 1.5, Y + 1.8, 1482.1), Color(0.35, 0.6, 0.9))
	# the boxes
	var wall := Color(0.87, 0.88, 0.9)
	kit.flat(Rect2(x0, z0, x1 - x0, z1 - z0), Y + 0.06, Color(0.42, 0.44, 0.47), "gloss", 0.3)
	kit.box(Vector3(x0, Y, z0), Vector3(x1, Y + 4.2, z0 + 0.3), wall)
	for k in Autodrome.BOXES + 1:
		var x := x0 + k * 8.0
		kit.box(Vector3(x - 0.12, Y, z0), Vector3(x + 0.12, Y + 4.2, z1), wall)
	kit.box(Vector3(x0 - 0.2, Y + 4.2, z0 - 0.2), Vector3(x1 + 0.2, Y + 4.7, z1 + 1.6), Color(0.3, 0.32, 0.36))
	for k in Autodrome.BOXES:
		var x := x0 + k * 8.0
		var c: Color = w.box_color(k)
		kit.box(Vector3(x + 0.12, Y + 3.3, z1 - 0.35), Vector3(x + 7.88, Y + 4.2, z1 - 0.05), c, false)
		kit.text(w.box_name(k), Vector3(x + 4.0, Y + 3.75, z1 - 0.02), 0.5, WHITE if c.get_luminance() < 0.55 else Color(0.05, 0.05, 0.06), 0.0, 90.0, false, 6.6)
		kit.text(str(k + 1), Vector3(x + 0.75, Y + 2.9, z1 + 0.03), 0.4, Color(0.1, 0.1, 0.12), 0.0, 60.0)
		kit.box(Vector3(x + 0.5, Y + 0.06, z0 + 0.4), Vector3(x + 3.4, Y + 1.0, z0 + 1.0), Color(0.6, 0.12, 0.1) if k % 2 == 0 else Color(0.16, 0.22, 0.4))
		for t in 3:
			kit.cyl(Vector3(x + 5.2 + t * 0.85, Y + 0.06, z0 + 0.9), Vector3(x + 5.2 + t * 0.85, Y + 1.2, z0 + 0.9), 0.36, Color(0.06, 0.06, 0.07), "matte", 10)
		kit.glow(Vector3(x + 1.5, Y + 4.12, z0 + 5.0), Vector3(x + 6.5, Y + 4.18, z0 + 5.25), Color(0.95, 0.97, 1.0))
		if k % 5 == 2:
			kit.lamp(Vector3(x + 4.0, Y + 3.7, z0 + 9.0), 17.0, 1.1, Color(0.95, 0.97, 1.0))
	# above them the lounge with its terrace
	kit.box(Vector3(x0 + 2, Y + 4.7, z0), Vector3(x1 - 2, Y + 8.4, z0 + 0.25), wall, false)
	kit.pane(Vector3(x0 + 2, Y + 4.9, z1 - 4.0), Vector3(x1 - 2, Y + 8.0, z1 - 3.9), Color(0.35, 0.5, 0.6, 0.45), false)
	kit.box(Vector3(x0 + 1, Y + 8.4, z0 - 0.6), Vector3(x1 - 1, Y + 8.8, z1 - 0.6), Color(0.92, 0.92, 0.93), false)
	for k in 21:
		var x := x0 + 2.0 + k * 7.8
		kit.box(Vector3(x - 0.08, Y + 4.7, z1 - 4.0), Vector3(x + 0.08, Y + 8.4, z1 - 3.85), Color(0.25, 0.27, 0.3), false)
	kit.beam(Vector3(x0, Y + 5.75, z1 + 1.4), Vector3(x1, Y + 5.75, z1 + 1.4), 0.06, STEEL)
	for k in 41:
		kit.beam(Vector3(x0 + k * 4.0, Y + 4.7, z1 + 1.4), Vector3(x0 + k * 4.0, Y + 5.75, z1 + 1.4), 0.04, STEEL)
	if kit.col != null:
		kit.col.add_aabb(Vector3(x0 + 2, Y + 4.7, z0), Vector3(x1 - 2, Y + 8.8, z1 - 3.9))
	kit.text("АВТОДРОМ САН-МИРАДО", Vector3((x0 + x1) * 0.5, Y + 9.6, z1 - 0.8), 1.7, WHITE, 0.0, 700.0, true)
	kit.box(Vector3(x0 + 40, Y + 8.8, z1 - 1.3), Vector3(x1 - 40, Y + 10.5, z1 - 1.0), Color(0.1, 0.12, 0.18), false)
	# race control
	var tx := x0 - 9.0
	kit.box(Vector3(tx - 6, Y, z0), Vector3(tx + 6, Y + 13.0, z0 + 12), Color(0.8, 0.81, 0.84))
	kit.box(Vector3(tx - 7, Y + 13.0, z0 - 1), Vector3(tx + 7, Y + 13.5, z0 + 13.5), Color(0.3, 0.32, 0.36), false)
	kit.pane(Vector3(tx - 6.6, Y + 13.5, z0 - 0.6), Vector3(tx + 6.6, Y + 16.6, z0 + 13.0), Color(0.25, 0.4, 0.5, 0.6), false)
	kit.box(Vector3(tx - 7.4, Y + 16.6, z0 - 1.4), Vector3(tx + 7.4, Y + 17.1, z0 + 14.0), Color(0.92, 0.92, 0.93), false)
	kit.cyl(Vector3(tx, Y + 17.1, z0 + 6), Vector3(tx, Y + 25.0, z0 + 6), 0.12, STEEL, "metal", 6)
	kit.text("ДИРЕКЦИЯ ГОНОК", Vector3(tx, Y + 11.2, z0 + 12.06), 1.1, Color(0.12, 0.14, 0.2), 0.0, 260.0, false, 11.0)
	# the gantry with the start lights: drivers come from the east
	var sx := Autodrome.START_X
	for z: float in [1486.0, 1514.0]:
		kit.box(Vector3(sx - 14.4, Y, z - 0.35), Vector3(sx - 13.6, Y + 7.6, z + 0.35), Color(0.24, 0.26, 0.3))
	kit.box(Vector3(sx - 14.6, Y + 6.2, 1486), Vector3(sx - 13.4, Y + 7.7, 1514), Color(0.1, 0.12, 0.18), false)
	kit.text("САН-МИРАДО", Vector3(sx - 13.36, Y + 6.95, 1500), 1.1, WHITE, PI * 0.5, 500.0, true)
	kit.text("ФИНИШ", Vector3(sx - 14.64, Y + 6.95, 1500), 1.1, WHITE, -PI * 0.5, 400.0, true)
	kit.box(Vector3(sx - 13.4, Y + 5.0, 1497.0), Vector3(sx - 13.2, Y + 6.2, 1503.0), Color(0.05, 0.05, 0.06), false)
	for k in 5:
		w.lights.append(_bulb(kit, Vector3(sx - 13.12, Y + 5.6, 1497.8 + k * 1.1), 0.34))
	# the board with the order of the race
	kit.box(Vector3(-3756, Y, 1522.2), Vector3(-3755, Y + 4.0, 1523.2), Color(0.25, 0.26, 0.3))
	kit.box(Vector3(-3741, Y, 1522.2), Vector3(-3740, Y + 4.0, 1523.2), Color(0.25, 0.26, 0.3))
	kit.box(Vector3(-3757, Y + 3.6, 1522.0), Vector3(-3739, Y + 13.0, 1523.4), Color(0.04, 0.045, 0.06), false)
	w.board = kit.text("", Vector3(-3748, Y + 8.2, 1521.9), 0.78, Color(1.0, 0.85, 0.35), PI, 420.0, true)
	w.board.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	kit.point("track", Vector3(-3630, Y, 1451), 5.0, w.track_text, w.track_menu)
	kit.point("team", Vector3(x0 + 12.0, Y, z1 - 5.0), 4.2, w.team_text, w.team_menu)

const TEAM_COL := [Color("ffb020"), Color("1d4ed8"), Color("c81e1e"), Color("0f8a5f"), Color("7c3aed"), Color("0891b2"), Color("e5e7eb"), Color("111827"), Color("ea580c"), Color("be185d")]

static func _bulb(kit: BuildKit, p: Vector3, r: float) -> MeshInstance3D:
	var b := MeshBuilder.new()
	b.col = Color.WHITE
	b.add_sphere(Vector3.ZERO, Vector3(r * 0.5, r, r), 10, 6)
	var mi := MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.16, 0.03, 0.03)
	mi.mesh = b.commit(null, m)
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.root.add_child(mi)
	return mi

static func bulb_set(mi: MeshInstance3D, c: Color) -> void:
	if is_instance_valid(mi):
		(mi.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = c

# ------------------------------------------------------------------ stands
static func _stands(kit: BuildKit, w: RaceWorld) -> void:
	for k in 3:
		stand(kit, w, -3920.0 + k * 118.0 + (22.0 if k == 2 else 0.0), 100.0, 1522.0, 1.0, 13, TEAM_COL[k])
	stand(kit, w, -3560.0, 90.0, 1762.0, 1.0, 9, TEAM_COL[3])
	stand(kit, w, -4150.0, 110.0, 1326.0, -1.0, 9, TEAM_COL[8])       # the drag races
	# sponsors along the main straight and in the corners
	var names: Array = SPONSORS.duplicate()
	if AutoBrand.has_brand():
		names.insert(1, String(AutoBrand.brand()["name"]).to_upper())
		names.insert(6, String(AutoBrand.brand()["name"]).to_upper())
	var cols := [Color("0b3d91"), Color("b91c1c"), Color("111827"), Color("047857"), Color("f5f5f4"), Color("7c2d12")]
	for k in 12:
		var c: Color = cols[k % cols.size()]
		_board(kit, Vector3(-3935.0 + k * 31.0, Y, 1517.2), PI, String(names[k % names.size()]), Vector2(12.0, 1.25), 0.85, c, WHITE if c.get_luminance() < 0.6 else Color(0.1, 0.1, 0.12), 0.35)
	var gp := Autodrome.track("gp")
	var n := 3
	for i in range(0, gp.size(), 46):
		if gp.c[i].z < 1560.0:
			continue
		var sd := -signf(gp.bend[i]) if absf(gp.bend[i]) > 0.002 else 1.0
		var p := gp.c[i] + gp.rt[i] * sd * (gp.half[i] + (25.0 if absf(gp.bend[i]) > 0.006 else 11.5))
		var j := gp.find(p)
		if absf(gp.side(p, j)) < gp.half[j] + 9.0:
			continue
		var f := -gp.rt[i] * sd - gp.fwd(i) * 0.6
		var c: Color = cols[n % cols.size()]
		_board(kit, p, atan2(f.x, f.z), String(names[n % names.size()]), Vector2(9.0, 1.6), 0.95, c, WHITE if c.get_luminance() < 0.6 else Color(0.1, 0.1, 0.12), 1.1)
		n += 1

## a stand along X; face +1: looks north (rows rise to the south)
static func stand(kit: BuildKit, w: RaceWorld, x0: float, wide: float, z: float, face: float, rows: int, col: Color) -> void:
	var step := 0.85
	var up := 0.44
	var deep := rows * step
	kit.box(Vector3(x0, Y, z), Vector3(x0 + wide, Y + 1.1, z + face * 0.3), Color(0.8, 0.8, 0.79), false)
	var b := kit.mb("matte")
	for r in rows:
		var a := z + face * (0.3 + r * step)
		b.col = Color(0.62, 0.62, 0.61) if r % 2 == 0 else Color(0.58, 0.58, 0.57)
		var y := Y + 1.1 + r * up
		b.add_box(Vector3(x0, y - up - 0.05, minf(a, a + face * step)), Vector3(x0 + wide, y, maxf(a, a + face * step)), false)
		b.col = col if (r / 3) % 2 == 0 else WHITE
		b.add_box(Vector3(x0 + 0.6, y, minf(a + face * 0.42, a + face * 0.78)), Vector3(x0 + wide - 0.6, y + 0.4, maxf(a + face * 0.42, a + face * 0.78)), false)
	var back := z + face * (0.3 + deep)
	var top := Y + 1.1 + rows * up
	kit.box(Vector3(x0, Y, back), Vector3(x0 + wide, top + 3.4, back + face * 0.3), Color(0.72, 0.73, 0.76), false)
	for sd in 2:
		var x := x0 + sd * wide
		kit.box(Vector3(x - 0.15, Y, back), Vector3(x + 0.15, top + 3.4, z + face * deep * 0.45), Color(0.72, 0.73, 0.76), false)
	# the roof on its columns
	var rt := Transform3D(Basis(Vector3.RIGHT, face * 0.07), Vector3(x0 + wide * 0.5, top + 3.9, z + face * (deep * 0.55)))
	kit.box_t(rt, Vector3(wide + 2.0, 0.22, deep + 3.0), Color(0.93, 0.93, 0.94))
	for k in int(wide / 20.0) + 1:
		var x2 := x0 + minf(k * 20.0, wide - 0.4) + 0.2
		kit.beam(Vector3(x2, top, back - face * 0.4), Vector3(x2, top + 3.8, back - face * 0.4), 0.22, Color(0.3, 0.32, 0.36))
		kit.beam(Vector3(x2, top + 1.6, back - face * 0.4), Vector3(x2, top + 3.85, z + face * deep * 0.3), 0.14, Color(0.3, 0.32, 0.36))
	if kit.col != null:
		var slope := atan2(rows * up, deep)
		var mid := Vector3(x0 + wide * 0.5, Y + 1.1 + rows * up * 0.5 - 1.0, z + face * (0.3 + deep * 0.5))
		kit.col.add_box(Transform3D(Basis(Vector3.RIGHT, -face * slope), mid), Vector3(wide, 1.9, deep / cos(slope)))
		kit.col.add_aabb(Vector3(x0, Y, z), Vector3(x0 + wide, Y + 1.1, z + face * 0.3))
		kit.col.add_aabb(Vector3(x0, Y, back), Vector3(x0 + wide, top + 3.4, back + face * 0.3))
	# spectators: one mesh, many places; how many come depends on what is on
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x0 * 7.0 + z)
	var spots: Array = []
	for r in rows:
		for k in int(wide / 0.72):
			if rng.randf() < 0.72:
				spots.append(Vector3(x0 + 1.0 + k * 0.72 + rng.randf_range(-0.1, 0.1), Y + 1.1 + r * up + 0.4, z + face * (0.3 + r * step + 0.6)))
	for i in range(spots.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: Vector3 = spots[i]
		spots[i] = spots[j]
		spots[j] = tmp
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _fan()
	mm.instance_count = mini(spots.size(), 700)
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (PI if face > 0.0 else 0.0) + rng.randf_range(-0.25, 0.25)).scaled(Vector3.ONE * rng.randf_range(0.92, 1.06)), spots[i]))
		mm.set_instance_color(i, Color.from_hsv(rng.randf(), rng.randf_range(0.15, 0.85), rng.randf_range(0.35, 0.95)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 330.0
	kit.root.add_child(mi)
	w.crowds.append(mi)

static func _fan() -> Mesh:
	var b := MeshBuilder.new()
	b.col = Color.WHITE                        # the shirt takes the colour of the place
	b.add_box(Vector3(-0.2, 0.02, -0.12), Vector3(0.2, 0.62, 0.12), false)
	b.add_box(Vector3(-0.29, 0.2, -0.08), Vector3(-0.2, 0.58, 0.16), false)
	b.add_box(Vector3(0.2, 0.2, -0.08), Vector3(0.29, 0.58, 0.16), false)
	b.col = Color(0.9, 0.72, 0.58)
	b.add_sphere(Vector3(0, 0.78, 0), Vector3(0.12, 0.15, 0.13), 6, 4)
	b.col = Color(0.25, 0.27, 0.4)
	b.add_box(Vector3(-0.18, -0.1, 0.0), Vector3(0.18, 0.06, 0.45), false)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	return b.commit(null, m)

# ------------------------------------------------------------------ paddock
static func _paddock(kit: BuildKit, w: RaceWorld) -> void:
	var r := Autodrome.PADDOCK
	kit.paint(r, Y + 0.03, Color(0.27, 0.27, 0.285))
	kit.paint(Rect2(-3727, 1326, 14, 8), Y + 0.034, ASPHALT)
	# the arch over the way in
	for x: float in [-3729.0, -3711.0]:
		kit.box(Vector3(x - 0.5, Y, 1331), Vector3(x + 0.5, Y + 7.0, 1332), Color(0.14, 0.16, 0.22))
	kit.box(Vector3(-3730, Y + 6.0, 1330.8), Vector3(-3710, Y + 8.4, 1332.2), Color(0.14, 0.16, 0.22), false)
	kit.text("АВТОДРОМ", Vector3(-3720, Y + 7.2, 1330.75), 1.5, WHITE, PI, 420.0, true)
	kit.text("СЧАСТЛИВОГО ПУТИ", Vector3(-3720, Y + 7.2, 1332.25), 1.0, WHITE, 0.0, 200.0, true)
	# registration: an open pavilion
	var hx := -3776.0
	var hz := 1362.0
	kit.flat(Rect2(hx - 9, hz - 6, 18, 12), Y + 0.12, Color(0.75, 0.74, 0.72), "gloss", 0.3)
	kit.box(Vector3(hx - 9, Y, hz + 5.7), Vector3(hx + 9, Y + 4.0, hz + 6.0), Color(0.9, 0.9, 0.92))
	kit.box(Vector3(hx - 9, Y, hz - 1.0), Vector3(hx - 8.7, Y + 4.0, hz + 6), Color(0.9, 0.9, 0.92))
	kit.box(Vector3(hx + 8.7, Y, hz - 1.0), Vector3(hx + 9, Y + 4.0, hz + 6), Color(0.9, 0.9, 0.92))
	kit.box(Vector3(hx - 9.8, Y + 4.0, hz - 7), Vector3(hx + 9.8, Y + 4.4, hz + 6.6), Color(0.14, 0.16, 0.22), true)
	for x: float in [hx - 9.0, hx + 9.0]:
		kit.box(Vector3(x - 0.15, Y, hz - 6.3), Vector3(x + 0.15, Y + 4.0, hz - 6.0), STEEL)
	kit.text("РЕГИСТРАЦИЯ УЧАСТНИКОВ", Vector3(hx, Y + 4.75, hz - 7.05), 0.7, WHITE, PI, 200.0, true)
	kit.box(Vector3(hx - 10, Y + 4.4, hz - 7), Vector3(hx + 10, Y + 5.15, hz - 6.8), Color(0.75, 0.1, 0.1), false)
	kit.box(Vector3(hx - 5, Y + 0.12, hz + 1.6), Vector3(hx + 5, Y + 1.2, hz + 2.3), Color(0.2, 0.22, 0.28))
	kit.box(Vector3(hx - 5.1, Y + 1.2, hz + 1.5), Vector3(hx + 5.1, Y + 1.26, hz + 2.4), Color(0.9, 0.9, 0.9), false, "gloss")
	for k in 3:
		kit.box(Vector3(hx - 6.2 + k * 4.4, Y + 2.0, hz + 5.55), Vector3(hx - 2.6 + k * 4.4, Y + 3.7, hz + 5.68), Color(0.05, 0.06, 0.08), false)
	kit.text("ГОНКИ ДНЯ", Vector3(hx - 4.4, Y + 2.85, hz + 5.5), 0.42, Color(0.4, 0.9, 1.0), PI, 40.0, true)
	kit.text("ЧЕМПИОНАТЫ", Vector3(hx, Y + 2.85, hz + 5.5), 0.42, Color(1.0, 0.85, 0.3), PI, 40.0, true)
	kit.text("РЕКОРДЫ", Vector3(hx + 4.4, Y + 2.85, hz + 5.5), 0.42, Color(0.5, 1.0, 0.6), PI, 40.0, true)
	kit.lamp(Vector3(hx, Y + 3.6, hz), 14.0, 1.0, Color(1.0, 0.96, 0.88))
	kit.point("reg", Vector3(hx, Y, hz + 0.4), 3.6, "Регистрация: гонки, чемпионаты, рекорды", w.panel.bind("races"))
	kit.person(Vector3(hx - 2.2, Y + 0.12, hz + 3.2), 0.0, "idle", "manager", "reg0")
	kit.person(Vector3(hx + 2.0, Y + 0.12, hz + 3.2), 0.0, "idle", "seller", "reg1")
	# team lorries and motorhomes
	for k in 7:
		var x := -4085.0 + k * 34.0
		var c: Color = TEAM_COL[k % TEAM_COL.size()]
		kit.box(Vector3(x, Y + 0.9, 1408), Vector3(x + 2.6, Y + 4.1, 1422), c)
		kit.box(Vector3(x + 0.1, Y + 0.6, 1403.8), Vector3(x + 2.5, Y + 3.4, 1407.4), WHITE)
		kit.box(Vector3(x + 0.2, Y + 2.0, 1403.7), Vector3(x + 2.4, Y + 3.1, 1403.85), Color(0.1, 0.13, 0.16), false, "gloss")
		for z: float in [1405.0, 1416.0, 1417.4, 1418.8]:
			kit.cyl(Vector3(x + 0.1, Y + 0.5, z), Vector3(x + 2.5, Y + 0.5, z), 0.5, Color(0.07, 0.07, 0.08), "matte", 10)
		kit.box(Vector3(x + 2.6, Y + 3.0, 1408.5), Vector3(x + 9.0, Y + 3.12, 1421.5), c.lightened(0.2), false)
		for q: Vector3 in [Vector3(x + 8.9, Y, 1408.6), Vector3(x + 8.9, Y, 1421.4)]:
			kit.cyl(q, q + Vector3(0, 3.0, 0), 0.05, STEEL, "metal", 6)
		kit.box(Vector3(x + 4.4, Y + 0.7, 1413), Vector3(x + 6.4, Y + 0.76, 1416), WHITE, false)
		kit.cyl(Vector3(x + 5.4, Y, 1414.5), Vector3(x + 5.4, Y + 0.7, 1414.5), 0.06, STEEL, "metal", 6)
	# a place to eat
	var fx := -3640.0
	kit.box(Vector3(fx, Y + 0.5, 1392), Vector3(fx + 6.5, Y + 3.2, 1394.6), Color("e0a800"))
	kit.box(Vector3(fx + 0.8, Y + 1.5, 1391.9), Vector3(fx + 5.0, Y + 2.7, 1392.0), Color(0.15, 0.1, 0.08), false)
	kit.box(Vector3(fx + 0.4, Y + 2.8, 1390.4), Vector3(fx + 5.6, Y + 2.9, 1392.0), RED, false)
	kit.text("БУРГЕРЫ • КОФЕ", Vector3(fx + 3.2, Y + 3.0, 1391.86), 0.36, WHITE, PI, 70.0, true)
	for z2: float in [1392.7, 1393.9]:
		kit.cyl(Vector3(fx + 1.0, Y + 0.4, z2), Vector3(fx + 5.6, Y + 0.4, z2), 0.4, Color(0.07, 0.07, 0.08), "matte", 10)
	kit.point("food", Vector3(fx + 3.0, Y, 1390.4), 3.0, "Бургер и кофе — $18", w.eat)
	kit.person(Vector3(fx + 3.0, Y + 0.6, 1393.2), 0.0, "idle", "barista", "food0")
	# visitors' cars, lamp posts, flags
	var g := kit.mb("matte")
	g.col = WHITE
	for k in 10:                 # (the skid pad begins at -3656)
		_sheet(g, Rect2(-3690.0 + k * 3.2, 1338.0, 0.12, 5.4), 0.045)
	var models := ["mirado", "bison", "strela", "vesper", "kronos", "volt", "bee"]
	for k in 9:
		if k % 5 == 3:
			continue
		kit.car(Vector3(-3688.4 + k * 3.2, Y + 0.03, 1340.8), 0.0 if k % 3 != 0 else PI, {"model": models[k % models.size()], "color": AutoBrand.COLORS[(k * 5) % AutoBrand.COLORS.size()], "upgrades": {}}, "visit%d" % k)
	for x: float in [-4060.0, -3960.0, -3860.0, -3680.0, -3560.0]:
		kit.cyl(Vector3(x, Y, 1386), Vector3(x, Y + 13.0, 1386), 0.16, STEEL, "metal", 8, true)
		kit.box(Vector3(x - 1.6, Y + 12.8, 1385.4), Vector3(x + 1.6, Y + 13.4, 1386.6), Color(0.2, 0.2, 0.22), false)
		kit.glow(Vector3(x - 1.4, Y + 12.74, 1385.5), Vector3(x + 1.4, Y + 12.8, 1386.5), Color(1.0, 0.97, 0.9))
		kit.lamp(Vector3(x, Y + 11.0, 1386), 42.0, 1.5, Color(1.0, 0.95, 0.85))
	for k in 6:
		var p := Vector3(-3750.0 + k * 12.0 + (12.0 if k > 2 else 0.0), Y, 1327.0)
		kit.cyl(p, p + Vector3(0, 9.0, 0), 0.06, WHITE, "gloss", 6)
		kit.box(p + Vector3(0.05, 6.6, -0.02), p + Vector3(2.6, 8.6, 0.02), TEAM_COL[k], false)

# ------------------------------------------------------------------ the speed line
static func _strip(kit: BuildKit, w: RaceWorld) -> void:
	var x0 := Autodrome.STRIP_X0
	var z := Autodrome.STRIP_Z
	kit.paint(Rect2(x0 + 58.0, z - 11.0, 24.0, 22.0), Y + 0.04, ASPHALT)
	kit.paint(Rect2(-3728, z - 14, 16, 40), Y + 0.036, ASPHALT)
	var g := kit.mb("matte")
	g.col = WHITE
	_sheet(g, Rect2(x0 - 0.2, z - 11, 0.4, 22), 0.066)
	for d in [100.0, 201.2, 402.3, 1000.0, 2000.0, 2500.0]:
		_sheet(g, Rect2(x0 - d - 0.2, z - 11, 0.4, 22), 0.066)
		for sd: float in [-1.0, 1.0]:
			_board(kit, Vector3(x0 - d, Y, z + sd * 13.6 + (0.0 if x0 - d > Autodrome.SHORE_X else -sd * 1.2)), PI * 0.5, "%d м" % int(round(d)), Vector2(2.2, 1.0), 0.62, Color(0.05, 0.25, 0.5) if d < 2400.0 else RED, WHITE, 1.4)
	_board(kit, Vector3(x0 - 2480.0, Y, z - 12.2), PI * 0.5, "ТОРМОЗИТЬ!", Vector2(5.0, 1.6), 0.95, RED, WHITE, 3.0)
	# the tree of lamps between the lanes
	kit.box(Vector3(x0 - 9.2, Y, z - 0.2), Vector3(x0 - 8.8, Y + 3.4, z + 0.2), Color(0.1, 0.1, 0.12))
	kit.box(Vector3(x0 - 9.0, Y + 0.9, z - 0.55), Vector3(x0 - 8.7, Y + 3.3, z + 0.55), Color(0.05, 0.05, 0.06), false)
	for k in 5:
		for sd: float in [-0.28, 0.28]:
			w.tree.append(_bulb(kit, Vector3(x0 - 8.64, Y + 3.05 - k * 0.45, z + sd), 0.15))
	# times on the far side of the finish
	for q in [["402 м", 402.3], ["1000 м", 1000.0]]:
		var fx := x0 - float(q[1])
		for sd: float in [-1.0, 1.0]:
			kit.box(Vector3(fx - 0.4, Y, z + sd * 12.0 - 0.3), Vector3(fx + 0.4, Y + 7.0, z + sd * 12.0 + 0.3), Color(0.24, 0.26, 0.3))
		kit.box(Vector3(fx - 0.5, Y + 5.9, z - 12), Vector3(fx + 0.5, Y + 7.3, z + 12), Color(0.1, 0.12, 0.18), false)
		kit.text("ФИНИШ " + String(q[0]), Vector3(fx + 0.55, Y + 6.6, z), 1.0, Color(1.0, 0.85, 0.3), PI * 0.5, 500.0, true)
	for sd: float in [-1.0, 1.0]:
		_rail(kit, Vector3(x0 - 20.0, Y, z + sd * 13.0), Vector3(Autodrome.SHORE_X, Y, z + sd * 13.0), false)
	kit.text("ПРЯМАЯ СКОРОСТИ • 3,1 КМ", Vector3(x0 + 30.0, Y + 4.2, z - 14.4), 1.0, WHITE, 0.0, 260.0, true)
	kit.box(Vector3(x0 + 18.0, Y + 3.4, z - 14.8), Vector3(x0 + 42.0, Y + 5.0, z - 14.5), Color(0.1, 0.12, 0.18), false)
	for x: float in [x0 + 19.0, x0 + 41.0]:
		kit.cyl(Vector3(x, Y, z - 14.6), Vector3(x, Y + 3.4, z - 14.6), 0.1, STEEL, "metal", 6)
	kit.point("strip", Vector3(x0 + 34.0, Y, z), 7.0, "Прямая скорости: драг, 0–300, максималка", w.strip_menu)

# ------------------------------------------------------------------ the test ground
static func _test_ground(kit: BuildKit, w: RaceWorld) -> void:
	kit.paint(Rect2(-3692, 1130, 15, 262), Y + 0.034, ASPHALT)
	kit.paint(Rect2(-3718, 1296, 28, 13), Y + 0.034, ASPHALT)
	kit.paint(Rect2(-3360, 1130, 14, 140), Y + 0.034, ASPHALT)
	var g := kit.mb("matte")
	# the skid pad
	var c := Autodrome.PAD
	kit.paint(Rect2(c.x - 48.0, c.z - 48.0, 96, 96), Y + 0.04, ASPHALT.lightened(0.02))
	for q in [[Autodrome.PAD_R, 0.22, WHITE], [Autodrome.PAD_R - 7.0, 0.22, Color(0.95, 0.75, 0.1)], [2.0, 0.6, RED]]:
		var rr := float(q[0])
		g.col = q[2]
		var n := 72
		for k in n:
			var a := Vector3(cos(TAU * k / n), 0, sin(TAU * k / n))
			var b := Vector3(cos(TAU * (k + 1) / n), 0, sin(TAU * (k + 1) / n))
			var o := c + Vector3(0, 0.055, 0)
			g.add_quad(o + a * rr, o + a * (rr + float(q[1])), o + b * (rr + float(q[1])), o + b * rr, Vector3.UP)
	# the slalom
	var sz := Autodrome.SLALOM_Z
	kit.paint(Rect2(-3677, sz - 8.0, 318, 16), Y + 0.036, ASPHALT)
	g.col = WHITE
	_sheet(g, Rect2(-3640.2, sz - 8, 0.4, 16), 0.05)
	_sheet(g, Rect2(cone(Autodrome.CONES - 1).x + 17.8, sz - 8, 0.4, 16), 0.05)
	# always wet: sprinklers on both sides
	var wr := Autodrome.WET
	kit.paint(wr.grow(1.0), Y + 0.036, Color(0.36, 0.38, 0.42))
	kit.paint(wr, Y + 0.05, Color(0.07, 0.085, 0.1), "gloss")
	for k in 13:
		for sd: float in [wr.position.y - 1.4, wr.end.y + 1.4]:
			var p := Vector3(wr.position.x + 8.0 + k * 25.5, Y, sd)
			kit.cyl(p, p + Vector3(0, 0.9, 0), 0.06, Color(0.15, 0.4, 0.7), "gloss", 6)
	w.sprays = _sprinkle(kit, wr)
	_board(kit, Vector3(wr.position.x - 2.5, Y, wr.position.y - 3.0), PI, "МОКРАЯ ПОЛОСА", Vector2(6.0, 1.1), 0.62, Color(0.05, 0.3, 0.6), WHITE, 1.4)
	# the snow hall
	var sr := Autodrome.SNOW
	var hall := Color(0.82, 0.86, 0.9)
	for z: float in [sr.position.y - 3.0, sr.end.y + 3.0]:
		kit.box(Vector3(sr.position.x, Y, z - 0.2), Vector3(sr.end.x, Y + 5.4, z + 0.2), hall)
	kit.box(Vector3(sr.position.x - 1.0, Y + 5.4, sr.position.y - 4.0), Vector3(sr.end.x + 1.0, Y + 5.9, sr.end.y + 4.0), Color(0.6, 0.72, 0.82))
	kit.paint(sr.grow(2.7), Y + 0.036, Color(0.8, 0.84, 0.9))
	kit.paint(sr, Y + 0.055, Color(0.93, 0.95, 0.99))
	g.col = Color(0.78, 0.83, 0.9)
	for z: float in [-3.4, -1.7, 1.7, 3.4]:
		_sheet(g, Rect2(sr.position.x, sr.get_center().y + z, sr.size.x, 0.45), 0.06)
	for k in 12:
		var x := sr.position.x + 13.0 + k * 26.0
		kit.glow(Vector3(x - 3.0, Y + 5.3, sr.get_center().y - 0.3), Vector3(x + 3.0, Y + 5.38, sr.get_center().y + 0.3), Color(0.92, 0.97, 1.0))
		if k % 2 == 0:
			kit.lamp(Vector3(x, Y + 4.6, sr.get_center().y), 24.0, 1.2, Color(0.88, 0.95, 1.0))
		for sd: float in [sr.position.y - 2.0, sr.end.y + 2.0]:
			kit.ball(Vector3(x + 6.0, Y, sd), Vector3(4.5, 0.55, 0.9), Color(0.95, 0.97, 1.0))
	for x: float in [sr.position.x - 1.1, sr.end.x + 1.1]:
		kit.text("СНЕЖНЫЙ ЗАЛ", Vector3(x, Y + 6.6, sr.get_center().y), 1.3, Color(0.75, 0.92, 1.0), -PI * 0.5 if x < sr.get_center().x else PI * 0.5, 260.0, true)
		kit.box(Vector3(x - 0.05, Y + 5.9, sr.position.y - 1.0), Vector3(x + 0.05, Y + 7.4, sr.end.y + 1.0), Color(0.12, 0.2, 0.35), false)
	# gravel with bumps
	var dr := Autodrome.DIRT
	kit.paint(dr.grow(2.0), Y + 0.034, Color(0.5, 0.4, 0.28))
	kit.paint(dr, Y + 0.045, Color(0.58, 0.47, 0.33))
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	for k in 150:
		var st := Vector3(dr.position.x + rng.randf() * dr.size.x, Y + 0.02, dr.position.y + rng.randf() * dr.size.y)
		kit.ball(st, Vector3(0.22, 0.05, 0.18) * rng.randf_range(0.6, 1.6), Color(0.45, 0.4, 0.34))
	for k in 34:
		var bx := dr.end.x - 24.0 - k * 14.0
		var side := -4.0 if k % 2 == 0 else 4.0
		kit.box(Vector3(bx - 0.35, Y - 0.2, dr.get_center().y + side - 4.2), Vector3(bx + 0.35, Y + 0.075, dr.get_center().y + side + 4.2), Color(0.5, 0.41, 0.29))
	for x: float in [dr.position.x + 20.0, dr.end.x - 60.0, dr.get_center().x]:
		for sd: float in [dr.position.y - 5.0, dr.end.y + 5.0]:
			kit.ball(Vector3(x, Y, sd), Vector3(3.0, 1.3, 1.8), Color(0.62, 0.42, 0.3))
	_board(kit, Vector3(dr.end.x - 6.0, Y, dr.position.y - 6.0), PI * 0.5, "БЕЗДОРОЖЬЕ", Vector2(6.0, 1.1), 0.62, Color(0.5, 0.3, 0.1), WHITE, 1.4)
	# the hill: up, a flat top, down again
	var ang := atan2(Autodrome.HILL_H, Autodrome.HILL_L)
	var slope := Vector2(Autodrome.HILL_L, Autodrome.HILL_H).length()
	for up in 2:
		var mx := Autodrome.HILL_X - Autodrome.HILL_L * 0.5 - (Autodrome.HILL_L + Autodrome.HILL_TOP if up == 1 else 0.0)
		var tr := Transform3D(Basis(Vector3.BACK, -ang if up == 0 else ang), Vector3(mx, Y + Autodrome.HILL_H * 0.5, Autodrome.HILL_Z))
		kit.box_t(tr * Transform3D(Basis(), Vector3(0, -0.5, 0)), Vector3(slope + 0.6, 1.0, 15.0), ASPHALT, true)
		kit.box_t(tr * Transform3D(Basis(), Vector3(0, 0.02, 0)), Vector3(slope, 0.03, 0.18), WHITE)
		for sd: float in [-7.4, 7.4]:
			kit.box_t(tr * Transform3D(Basis(), Vector3(0, 0.45, sd)), Vector3(slope, 0.9, 0.25), STEEL, true)
		for q in 6:
			var hx := Autodrome.HILL_X - (q + 0.5) * Autodrome.HILL_L / 6.0 if up == 0 else Autodrome.HILL_X - Autodrome.HILL_L - Autodrome.HILL_TOP - (q + 0.5) * Autodrome.HILL_L / 6.0
			var hy := (q + 0.5) / 6.0 * Autodrome.HILL_H if up == 0 else (5.5 - q) / 6.0 * Autodrome.HILL_H
			kit.box(Vector3(hx - 9.0, Y - 1.0, Autodrome.HILL_Z - 6.4), Vector3(hx + 9.0, Y + hy - 3.2, Autodrome.HILL_Z + 6.4), Color(0.6, 0.45, 0.34), false)
	kit.box(Vector3(Autodrome.HILL_X - Autodrome.HILL_L - Autodrome.HILL_TOP, Y, Autodrome.HILL_Z - 7.5), Vector3(Autodrome.HILL_X - Autodrome.HILL_L, Y + Autodrome.HILL_H, Autodrome.HILL_Z + 7.5), Color(0.6, 0.45, 0.34))
	kit.paint(Rect2(Autodrome.HILL_X - Autodrome.HILL_L - Autodrome.HILL_TOP, Autodrome.HILL_Z - 7.5, Autodrome.HILL_TOP, 15.0), Y + Autodrome.HILL_H + 0.03, ASPHALT)
	for sd: float in [-7.4, 7.4]:
		kit.box(Vector3(Autodrome.HILL_X - Autodrome.HILL_L - Autodrome.HILL_TOP, Y + Autodrome.HILL_H, Autodrome.HILL_Z + sd - 0.13), Vector3(Autodrome.HILL_X - Autodrome.HILL_L, Y + Autodrome.HILL_H + 0.9, Autodrome.HILL_Z + sd + 0.13), STEEL)
	kit.paint(Rect2(Autodrome.HILL_X, Autodrome.HILL_Z - 7.5, 24.0, 15.0), Y + 0.036, ASPHALT)          # (the public road is beyond)
	_board(kit, Vector3(Autodrome.HILL_X, Y, Autodrome.HILL_Z - 12.0), PI * 0.5, "ПОДЪЁМ 20 %", Vector2(6.0, 1.1), 0.62, Color(0.25, 0.25, 0.3), WHITE, 1.4)
	# the test centre
	var h := Vector3(-3520, Y, 1346)
	kit.paint(Rect2(h.x - 48.0, h.z - 42.0, 78, 74), Y + 0.034, ASPHALT.lightened(0.05))
	kit.box(h + Vector3(-9, 0, 4), h + Vector3(9, 4.4, 14), Color(0.88, 0.89, 0.91))
	kit.box(h + Vector3(-9.6, 4.4, -2.5), h + Vector3(9.6, 4.8, 14.6), Color(0.14, 0.16, 0.22))
	kit.pane(h + Vector3(-7.5, 0.6, 3.9), h + Vector3(7.5, 3.6, 4.0), Color(0.25, 0.4, 0.5, 0.6), false)
	for x: float in [-9.2, 9.2]:
		kit.box(h + Vector3(x - 0.15, 0, -2.2), h + Vector3(x + 0.15, 4.4, -1.9), STEEL)
	kit.box(h + Vector3(-3, 0, 1.6), h + Vector3(3, 1.05, 2.3), Color(0.2, 0.22, 0.28))
	kit.glow(h + Vector3(-2.6, 1.15, 1.95), h + Vector3(-1.2, 1.9, 2.0), Color(0.3, 0.7, 0.95))
	kit.glow(h + Vector3(1.2, 1.15, 1.95), h + Vector3(2.6, 1.9, 2.0), Color(0.3, 0.9, 0.6))
	kit.box(h + Vector3(-7, 4.8, -2.4), h + Vector3(7, 6.0, -2.1), Color(0.05, 0.3, 0.55), false)
	kit.text("ИСПЫТАТЕЛЬНЫЙ ЦЕНТР", h + Vector3(0, 5.4, -2.45), 0.85, WHITE, PI, 300.0, true, 13.0)
	kit.lamp(h + Vector3(0, 3.9, 0), 16.0, 1.0, Color(1.0, 0.97, 0.9))
	kit.point("test", h + Vector3(0, 0, -0.4), 5.0, "Полигон: испытания машины и настроек", w.panel.bind("test"))
	kit.person(h + Vector3(0, 0.0, 3.1), 0.0, "idle", "mech", "test0")
	for x: float in [-3600.0, -3420.0]:
		kit.cyl(Vector3(x, Y, 1272), Vector3(x, Y + 12.0, 1272), 0.15, STEEL, "metal", 8, true)
		kit.glow(Vector3(x - 1.4, Y + 12.0, 1271.5), Vector3(x + 1.4, Y + 12.1, 1272.5), Color(1.0, 0.97, 0.9))
		kit.lamp(Vector3(x, Y + 10.5, 1272), 44.0, 1.5, Color(1.0, 0.95, 0.85))

## the place of a slalom cone
static func cone(k: int) -> Vector3:
	return Vector3(-3620.0 + k * Autodrome.CONE_GAP, Y, Autodrome.SLALOM_Z)

static func cone_node() -> MeshInstance3D:
	var b := MeshBuilder.new()
	b.col = Color(1.0, 0.35, 0.05)
	b.add_cylinder(Vector3(0, 0.03, 0), Vector3(0, 0.72, 0), 0.19, 0.04, 10)
	b.add_box(Vector3(-0.24, 0, -0.24), Vector3(0.24, 0.04, 0.24), false)
	b.col = WHITE
	b.add_cylinder(Vector3(0, 0.32, 0), Vector3(0, 0.48, 0), 0.135, 0.1, 10, false)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit(null, BuildKit.mat("matte"))
	mi.visibility_range_end = 220.0
	return mi

static func _sprinkle(kit: BuildKit, r: Rect2) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 420
	p.lifetime = 1.1
	p.visibility_aabb = AABB(Vector3(-r.size.x * 0.5, -1, -12), Vector3(r.size.x, 5, 24))
	p.position = Vector3(r.get_center().x, Y + 0.9, r.get_center().y)
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(r.size.x * 0.5, 0.1, r.size.y * 0.5 + 1.0)
	m.direction = Vector3(0, 1, 0)
	m.spread = 60.0
	m.initial_velocity_min = 1.0
	m.initial_velocity_max = 3.0
	m.gravity = Vector3(0, -9.0, 0)
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.22)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.8, 0.9, 1.0, 0.4)
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = sm
	p.draw_pass_1 = q
	p.emitting = false
	kit.root.add_child(p)
	return p
