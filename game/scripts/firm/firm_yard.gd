class_name FirmYard
extends FirmBuild
## Enterprises of the open air: the amusement park with its rides (they move in FirmRides), power stations, helipads,
## airstrips and marinas of the private islands.

const SLOT_X := [-26.0, 0.0, 26.0]

func make() -> void:
	match kind:
		"park": _park()
		"power": _power()
		"pad": _pad()
		"strip": _strip()
		"marina": _marina()

func moving_part(q: Vector3) -> Node3D:
	var nd := Node3D.new()
	nd.position = q
	kit.root.add_child(nd)
	return nd

## people made of three shapes, to sit in a ride
static func dummy(m: MeshBuilder, q: Vector3, c: Color) -> void:
	m.col = c
	m.add_sphere(q + Vector3(0, 0.32, 0), Vector3(0.2, 0.34, 0.16), 7, 4)
	m.col = Color(0.82, 0.62, 0.48)
	m.add_sphere(q + Vector3(0, 0.78, 0), Vector3(0.12, 0.14, 0.12), 7, 4)
	m.col = Color(0.2, 0.22, 0.3)
	m.add_box(q + Vector3(-0.17, 0.0, -0.5), q + Vector3(0.17, 0.16, 0.05))

func hue(i: int) -> Color:
	return Color.from_hsv(fposmod(i * 0.137, 1.0), 0.72, 0.92)

# ================================================================== the park
static func slot_pos(i: int, hd_: float) -> Vector3:
	return Vector3(SLOT_X[i % 3], 0, -hd_ + 22.0 + (i / 3) * 31.0)

func _park() -> void:
	yard()
	var gate := street()
	info["rides"] = FirmRides.new()
	# the arch over the way in
	for sd: float in [-1.0, 1.0]:
		kit.box(Vector3(sd * 6.0 - 1.0, 0, hd - 6.0), Vector3(sd * 6.0 + 1.0, 6.4, hd - 4.4), acc)
		kit.cyl(Vector3(sd * 6.0, 6.4, hd - 5.2), Vector3(sd * 6.0, 8.2, hd - 5.2), 0.9, wall, "matte", 12)
		kit.ball(Vector3(sd * 6.0, 8.8, hd - 5.2), Vector3(0.7, 0.9, 0.7), light, "glow")
		counter(minf(sd * 3.0, sd * 5.0), maxf(sd * 3.0, sd * 5.0), hd - 6.6, 0.05)
		man(Vector3(sd * 4.0, 0.05, hd - 7.6), 0.0, "idle", "cash")
	board(Vector3(0, 7.0, hd - 4.3), 11.0, 1.5)
	for k in 13:
		var a := PI * k / 12.0
		kit.ball(Vector3(-cos(a) * 6.0, 8.4 + sin(a) * 2.4, hd - 5.2), Vector3(0.24, 0.24, 0.24), hue(k), "glow")
	var cy := -hd + 37.5                   # the way between the two rows
	var hub := chain(gate, [Vector3(0, 0.05, hd - 12.0), Vector3(13.0, 0.05, hd - 15.0), Vector3(13.0, 0.05, cy)])
	var west := chain(hub, [Vector3(0, 0.05, cy), Vector3(-13.0, 0.05, cy)])
	link(west, chain(hub - 2, [Vector3(-13.0, 0.05, hd - 15.0)]))
	info["hub"] = hub
	kit.paint(Rect2(-13.0, hd - 17.0, 26.0, 13.0), 0.06, PAVE)
	for tx: float in [-1.0, 1.0]:
		for tz in 5:
			if tz != 2:
				prop("tree", Vector3(tx * 18.5, 0, cy - 26.0 + tz * 13.0), 0.8)
	office(Vector3(-17.8, 0.05, hd - 11.5))
	kit.box(Vector3(-22.4, 0, hd - 13.6), Vector3(-19.0, 2.8, hd - 9.4), wall)
	kit.box(Vector3(-22.7, 2.8, hd - 13.9), Vector3(-18.7, 3.1, hd - 9.1), acc)
	for i in 6:
		var s := String((b["slots"] as Array)[i])
		var c := slot_pos(i, hd)
		var at := hub if i % 3 > 0 else west
		if i < 3:
			at = chain(at, [Vector3(c.x + (-4.0 if i == 2 else 4.0 if i == 0 else 0.0), 0.05, cy)])
		else:
			at = chain(at, [Vector3(c.x + (-6.0 if i == 5 else 6.0 if i == 3 else 0.0), 0.05, cy + 1.0)])
		var fz := 1.0 if i < 3 else -1.0          # where the ride has its entrance: at the way between the rows
		if s == "":
			for t in 4:
				prop("tree", c + Vector3(-6.0 + (t % 2) * 12.0, 0, -6.0 + (t / 2) * 12.0), 0.9)
			prop("fountain", c + Vector3(0, 0.05, 0), 0.8, false)
			continue
		kit.cyl(c + Vector3(0, 0.03, 0), c + Vector3(0, 0.068, 0), 10.5, PAVE.darkened(0.1), "matte", 30)
		_ride(s, i, c, fz, at)
	if has("coaster"):
		_coaster(west)
	for k2 in 6:
		kit.lamp(Vector3(-13.0 + (k2 % 2) * 26.0, 3.6, cy - 14.0 + (k2 / 2) * 16.0), 15.0, 1.0, light)
	for k3 in 8:
		var q := Vector3(-17.0 if k3 < 4 else 17.0, 0, cy - 24.0 + (k3 % 4) * 15.0)
		kit.cyl(q, q + Vector3(0, 4.0, 0), 0.07, DARK, "metal", 6, true)
		kit.ball(q + Vector3(0, 4.2, 0), Vector3(0.3, 0.3, 0.3), light, "glow")
	for k4 in 2:
		man(Vector3(-8.0 + k4 * 16.0, 0.05, cy + 1.6), 0.4, "mop", "clean")
	for k5 in 4:
		spot(Vector3(-3.0 + k5 * 2.0, 0.05, hd - 13.0), PI, ["talk", "phone", "idle", "wave"][k5], hub - 2, "walk", 9.0)

func _entry(c: Vector3, fz: float, off: float, i: int, at: int, title: String, col: Color, r: FirmRides.Ride) -> void:
	var g := c + Vector3(0, 0.05, fz * off)
	for sd: float in [-1.4, 1.4]:
		kit.box(g + Vector3(sd - 0.12, 0, -0.12), g + Vector3(sd + 0.12, 2.9, 0.12), col)
	kit.box(g + Vector3(-1.9, 2.7, -0.16), g + Vector3(1.9, 3.5, 0.16), col)
	for yw: float in [0.0, PI]:
		kit.text(title, g + Vector3(0, 3.1, 0.18 if yw == 0.0 else -0.18), 0.42, WHITE, yw, 70.0, true, 3.5)
	man(g + Vector3(2.3, 0, 0), 0.0 if fz < 0.0 else PI, "idle", "oper")
	var q := chain(at, [g + Vector3(0, 0, fz * 1.6)])
	for k in 3:
		spot(g + Vector3(-0.5 + k * 0.5, 0, fz * (0.8 + k * 0.7)), 0.0 if fz > 0.0 else PI, ["idle", "talk", "phone"][k], q, "ride", 14.0)
	r.exit = kit.xf * (g + Vector3(0, 0.1, fz * 2.0))
	r.title = title
	r.price = 0 if own else 12
	var rides: FirmRides = info["rides"]
	rides.list.append(r)
	kit.point("ride%d" % i, g + Vector3(0, 0, fz * 1.4), 2.6, r.prompt, r.board)

func _ride(s: String, i: int, c: Vector3, fz: float, at: int) -> void:
	var r := FirmRides.Ride.new()
	r.kind = s
	match s:
		"wheel":
			_wheel(c, r)
			_entry(c, fz, 6.0, i, at, "Колесо обозрения", Color("2563eb"), r)
		"carousel":
			_carousel(c, r)
			_entry(c, fz, 8.2, i, at, "Карусель", Color("d9488b"), r)
		"tower":
			_tower(c, r)
			_entry(c, fz, 5.4, i, at, "Башня падения", Color("b4232a"), r)
		"ship":
			_ship(c, r)
			_entry(c, fz, 8.0, i, at, "Пиратский корабль", Color("8a5a2b"), r)
		"splash":
			_splash(c, r, fz)
			_entry(c, fz, 12.0, i, at, "Водная горка", Color("0891b2"), r)
		"food": _stall(c, fz, at, i)
		"gift": _tir(c, fz, at, i)

func _wheel(c: Vector3, r: FirmRides.Ride) -> void:
	var hub := c + Vector3(0, 20.0, 0)
	for sd: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			kit.beam(c + Vector3(sx * 7.0, 0, sd * 3.4), hub + Vector3(0, 0, sd * 2.0), 0.55, WHITE)
			if kit.col != null:
				kit.col.add_box(kit.xf * Transform3D(Basis(), c + Vector3(sx * 6.8, 1.5, sd * 3.4)), Vector3(1.2, 3.0, 1.2))
	kit.cyl(hub + Vector3(0, 0, -2.3), hub + Vector3(0, 0, 2.3), 0.8, acc, "metal", 14)
	kit.box(c + Vector3(-4.0, 0, -2.6), c + Vector3(4.0, 0.5, 2.6), STEEL)
	r.node = moving_part(hub)
	var m := MeshBuilder.new()
	var gl := MeshBuilder.new()
	for z: float in [-1.4, 1.4]:
		for k in 36:
			var a := TAU * k / 36.0
			var e := TAU * (k + 1) / 36.0
			var pa := Vector3(cos(a), sin(a), 0) * 17.0 + Vector3(0, 0, z)
			var pe := Vector3(cos(e), sin(e), 0) * 17.0 + Vector3(0, 0, z)
			m.col = WHITE
			m.add_cylinder(pa, pe, 0.14, 0.14, 5, false)
			gl.col = hue(k / 3)
			gl.add_sphere(pa * Vector3(1.012, 1.012, 1.08), Vector3(0.16, 0.16, 0.16), 5, 3)
		for k2 in 12:
			var a2 := TAU * k2 / 12.0
			m.col = Color(0.75, 0.78, 0.82)
			m.add_cylinder(Vector3(0, 0, z * 1.2), Vector3(cos(a2), sin(a2), 0) * 17.0 + Vector3(0, 0, z), 0.09, 0.07, 5, false)
	kit.part(m, Vector3.ZERO, "matte", r.node)
	kit.part(gl, Vector3.ZERO, "glow", r.node)
	for k3 in 12:
		var cab := MeshBuilder.new()
		cab.col = hue(k3)
		cab.add_box(Vector3(-1.1, -2.5, -0.9), Vector3(1.1, -2.35, 0.9), true)
		for sz: float in [-0.9, 0.84]:
			cab.add_box(Vector3(-1.1, -2.4, sz), Vector3(1.1, -1.55, sz + 0.06), true)
		for sx2: float in [-1.1, 1.04]:
			cab.add_box(Vector3(sx2, -2.4, -0.9), Vector3(sx2 + 0.06, -1.55, 0.9), true)
			cab.add_box(Vector3(sx2, -1.6, -0.05), Vector3(sx2 + 0.06, -0.1, 0.05), true)
		cab.add_cylinder(Vector3(0, -0.35, 0), Vector3(0, 0.1, 0), 1.45, 0.2, 12)
		cab.col = WOOD
		cab.add_box(Vector3(-0.95, -2.35, 0.35), Vector3(0.95, -1.95, 0.8), true)
		cab.add_box(Vector3(-0.95, -2.35, -0.8), Vector3(0.95, -1.95, -0.35), true)
		if k3 % 3 != 0:
			dummy(cab, Vector3(-0.45, -1.95, 0.5), hue(k3 + 4))
			if k3 % 2 == 0:
				dummy(cab, Vector3(0.45, -1.95, 0.5), hue(k3 + 7))
		r.seats.append(kit.part(cab, Vector3.ZERO, "matte", moving_part(hub)))
	r.eye = Vector3(0, -1.1, -0.1)
	r.reach = 17.0

func _carousel(c: Vector3, r: FirmRides.Ride) -> void:
	kit.cyl(c, c + Vector3(0, 0.35, 0), 6.6, Color(0.82, 0.74, 0.6), "matte", 28)
	if kit.col != null:
		kit.col.add_cyl(kit.xf * c, 6.6, 0.35)
		kit.col.add_cyl(kit.xf * c, 1.3, 5.0)
	r.node = moving_part(c + Vector3(0, 0.36, 0))
	var m := MeshBuilder.new()
	m.col = Color(0.72, 0.5, 0.35)
	m.add_cylinder(Vector3.ZERO, Vector3(0, 0.08, 0), 6.2, 6.2, 28)
	m.col = WHITE
	m.add_cylinder(Vector3.ZERO, Vector3(0, 4.6, 0), 1.2, 1.0, 14)
	for k in 14:
		var a := TAU * k / 14.0
		var e := TAU * (k + 1) / 14.0
		m.col = acc if k % 2 == 0 else WHITE
		var pa := Vector3(cos(a), 0, sin(a)) * 6.6 + Vector3(0, 4.3, 0)
		var pe := Vector3(cos(e), 0, sin(e)) * 6.6 + Vector3(0, 4.3, 0)
		var up := Vector3(0, 6.6, 0)
		var nn := (pe - pa).cross(up - pa).normalized()
		m.add_tri(pa, pe, up, nn if nn.y > 0.0 else -nn)
		m.add_tri(pe, pa, up - Vector3(0, 0.1, 0), -(nn if nn.y > 0.0 else -nn))
		m.add_box_t(Transform3D(Basis(Vector3.UP, -(a + e) * 0.5 + PI * 0.5), (pa + pe) * 0.5 - Vector3(0, 0.3, 0)), Vector3(3.0, 0.6, 0.06))
	kit.part(m, Vector3.ZERO, "matte", r.node)
	var gl := MeshBuilder.new()
	for k2 in 28:
		var a2 := TAU * k2 / 28.0
		gl.col = [light, hue(k2)][k2 % 2]
		gl.add_sphere(Vector3(cos(a2) * 6.6, 3.72, sin(a2) * 6.6), Vector3(0.1, 0.1, 0.1), 5, 3)
	kit.part(gl, Vector3.ZERO, "glow", r.node)
	for k3 in 12:
		var hs := MeshBuilder.new()
		var rr := 5.2 if k3 % 2 == 0 else 3.4
		_horse(hs, [WHITE, Color(0.45, 0.28, 0.16), Color(0.2, 0.2, 0.22), Color(0.85, 0.7, 0.45)][k3 % 4], hue(k3))
		if k3 % 3 == 1:
			dummy(hs, Vector3(0, 1.25, 0.1), hue(k3 + 5))
		var hn := kit.part(hs, Vector3.ZERO, "matte", r.node)
		var a3 := TAU * k3 / 12.0
		hn.position = Vector3(cos(a3) * rr, 0, sin(a3) * rr)
		hn.rotation.y = -a3 + PI
		r.seats.append(hn)
	r.eye = Vector3(0, 2.05, 0.1)
	r.reach = 5.2

func _horse(m: MeshBuilder, c: Color, saddle: Color) -> void:
	m.col = Color(0.95, 0.8, 0.35)
	m.add_cylinder(Vector3(0, 0, -0.1), Vector3(0, 4.3, -0.1), 0.035, 0.035, 6)
	m.col = c
	m.add_sphere(Vector3(0, 1.0, 0.05), Vector3(0.24, 0.27, 0.62), 9, 6)
	m.add_cylinder(Vector3(0, 1.1, -0.42), Vector3(0, 1.62, -0.72), 0.17, 0.11, 7)
	m.add_sphere(Vector3(0, 1.66, -0.88), Vector3(0.1, 0.12, 0.26), 7, 5)
	for sx: float in [-0.13, 0.13]:
		m.add_cylinder(Vector3(sx, 0.95, -0.35), Vector3(sx, 0.45, -0.72), 0.07, 0.045, 5)
		m.add_cylinder(Vector3(sx, 0.95, 0.42), Vector3(sx, 0.4, 0.66), 0.08, 0.045, 5)
	m.col = saddle
	m.add_sphere(Vector3(0, 1.2, 0.1), Vector3(0.26, 0.12, 0.3), 8, 4)
	m.col = c.darkened(0.45)
	m.add_cylinder(Vector3(0, 1.1, 0.6), Vector3(0, 0.7, 0.95), 0.07, 0.02, 5)
	m.add_box(Vector3(-0.03, 1.2, -0.72), Vector3(0.03, 1.8, -0.42))

func _tower(c: Vector3, r: FirmRides.Ride) -> void:
	kit.box(c + Vector3(-3.4, 0, -3.4), c + Vector3(3.4, 0.35, 3.4), STEEL)
	for sx: float in [-0.7, 0.7]:
		for sz: float in [-0.7, 0.7]:
			kit.beam(c + Vector3(sx, 0.3, sz), c + Vector3(sx, 40.0, sz), 0.2, acc)
	var y := 1.0
	while y < 39.5:
		for q: Array in [[Vector3(-0.7, 0, -0.7), Vector3(0.7, 0, -0.7)], [Vector3(0.7, 0, -0.7), Vector3(0.7, 0, 0.7)], [Vector3(0.7, 0, 0.7), Vector3(-0.7, 0, 0.7)], [Vector3(-0.7, 0, 0.7), Vector3(-0.7, 0, -0.7)]]:
			kit.beam(c + (q[0] as Vector3) + Vector3(0, y, 0), c + (q[1] as Vector3) + Vector3(0, y + 1.9, 0), 0.08, WHITE)
		y += 1.9
	kit.ball(c + Vector3(0, 41.0, 0), Vector3(0.9, 0.9, 0.9), Color(1.0, 0.25, 0.2), "glow")
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), c + Vector3(0, 20.0, 0)), Vector3(1.7, 40.0, 1.7))
	r.node = moving_part(c + Vector3(0, 1.0, 0))
	var m := MeshBuilder.new()
	m.col = WHITE
	for sd in 4:
		var bs := Basis(Vector3.UP, sd * PI * 0.5)
		m.col = WHITE
		m.add_box_t(Transform3D(bs, bs * Vector3(0, 0.6, 1.2)), Vector3(3.0, 1.9, 0.5))
		for k in 3:
			var q2 := bs * Vector3(-0.95 + k * 0.95, 0, 0)
			m.col = Color(0.12, 0.12, 0.14)
			m.add_box_t(Transform3D(bs, q2 + bs * Vector3(0, 0.1, 1.75)), Vector3(0.7, 0.14, 0.7))
			m.add_box_t(Transform3D(bs, q2 + bs * Vector3(0, 0.65, 1.5)), Vector3(0.7, 1.1, 0.14))
			m.col = Color(0.95, 0.75, 0.1)
			for e: float in [-0.25, 0.25]:
				m.add_box_t(Transform3D(bs, q2 + bs * Vector3(e, 0.75, 1.95)), Vector3(0.09, 0.8, 0.09))
			if (sd * 3 + k) % 5 < 3 and not (sd == 0 and k == 1):
				var v0 := m.vcount()
				dummy(m, Vector3.ZERO, hue(sd * 3 + k))
				m.transform_from(v0, Transform3D(bs * Basis(Vector3.UP, PI), q2 + bs * Vector3(0, 0.18, 1.7)))
	kit.part(m, Vector3.ZERO, "matte", r.node)
	var s := Node3D.new()
	s.position = Vector3(0, 0, 1.7)
	s.rotation.y = PI
	r.node.add_child(s)
	r.seats.append(s)
	r.eye = Vector3(0, 1.0, -0.1)
	r.reach = 36.0

func _ship(c: Vector3, r: FirmRides.Ride) -> void:
	var top := c + Vector3(0, 11.0, 0)
	for sz: float in [-3.4, 3.4]:
		for sx: float in [-6.5, 6.5]:
			kit.beam(c + Vector3(sx, 0, sz), top + Vector3(0, 0, sz * 0.9), 0.5, Color(0.55, 0.36, 0.2), "matte")
			if kit.col != null:
				kit.col.add_box(kit.xf * Transform3D(Basis(), c + Vector3(sx * 0.95, 1.2, sz)), Vector3(1.0, 2.4, 0.8))
	kit.cyl(top + Vector3(0, 0, -3.3), top + Vector3(0, 0, 3.3), 0.3, STEEL, "metal", 10)
	kit.box(c + Vector3(-6.0, 0, -3.0), c + Vector3(6.0, 0.4, 3.0), WOOD)
	r.node = moving_part(top)
	var m := MeshBuilder.new()
	# the hull hangs under the axle and swings along X
	var secs := [[-5.6, 0.25, -6.4, -7.3], [-4.0, 1.4, -7.6, -9.4], [-1.5, 1.8, -8.1, -10.0], [1.5, 1.8, -8.1, -10.0], [4.0, 1.4, -7.6, -9.4], [5.6, 0.25, -6.4, -7.3]]
	for k in secs.size() - 1:
		var a: Array = secs[k]
		var e: Array = secs[k + 1]
		for sd: float in [-1.0, 1.0]:
			m.col = Color(0.5, 0.29, 0.14) if k % 2 == 0 else Color(0.56, 0.33, 0.16)
			var p0 := Vector3(a[0], a[2], sd * float(a[1]))
			var p1 := Vector3(e[0], e[2], sd * float(e[1]))
			var p2 := Vector3(e[0], e[3], sd * float(e[1]) * 0.4)
			var p3 := Vector3(a[0], a[3], sd * float(a[1]) * 0.4)
			var nn := Vector3(0, -0.4, sd).normalized()
			m.add_quad(p0, p1, p2, p3, nn)
			m.add_quad(p1, p0, p3, p2, -nn)
			m.col = Color(0.95, 0.78, 0.3)
			m.add_cylinder(p0, p1, 0.08, 0.08, 5, false)
		m.col = Color(0.4, 0.25, 0.13)
		m.add_quad(Vector3(a[0], float(a[3]) + 0.5, -float(a[1]) * 0.6), Vector3(e[0], float(e[3]) + 0.5, -float(e[1]) * 0.6), Vector3(e[0], float(e[3]) + 0.5, float(e[1]) * 0.6), Vector3(a[0], float(a[3]) + 0.5, float(a[1]) * 0.6), Vector3.UP)
	for k2 in 6:
		var x := -3.75 + k2 * 1.5
		m.col = acc
		m.add_box(Vector3(x - 0.25, -9.0, -1.2), Vector3(x + 0.25, -8.6, 1.2), true)
		var back := x + (0.3 if x > 0.0 else -0.3)
		m.add_box(Vector3(back - 0.05, -8.6, -1.2), Vector3(back + 0.05, -8.0, 1.2), true)
		for z2: float in [-0.7, 0.0, 0.7]:
			if (k2 * 3 + int(z2 * 2.0) + 5) % 4 != 0 and not (k2 == 0 and z2 == 0.0):
				var v0 := m.vcount()
				dummy(m, Vector3.ZERO, hue(k2 * 3 + int(z2 * 3.0) + 9))
				m.transform_from(v0, Transform3D(Basis(Vector3.UP, PI * 0.5 * (1.0 if x > 0.0 else -1.0)), Vector3(x, -8.6, z2)))
	for sx2: float in [-3.2, 3.2]:
		for sz2: float in [-1.5, 1.5]:
			m.col = STEEL
			m.add_cylinder(Vector3(0, 0, sz2), Vector3(sx2, -7.7, sz2), 0.12, 0.12, 6, false)
	m.col = Color(0.45, 0.28, 0.15)
	m.add_cylinder(Vector3(0, -9.6, 0), Vector3(0, -2.5, 0), 0.14, 0.1, 6)
	m.col = Color(0.08, 0.08, 0.1)
	m.add_box(Vector3(0.05, -4.6, -0.03), Vector3(1.9, -3.2, 0.03), true)
	kit.part(m, Vector3.ZERO, "matte", r.node)
	var s := Node3D.new()
	s.position = Vector3(-3.75, -8.6, 0)
	s.rotation.y = -PI * 0.5
	r.node.add_child(s)
	r.seats.append(s)
	r.eye = Vector3(0, 0.85, -0.1)

func _splash(c: Vector3, r: FirmRides.Ride, fz: float) -> void:
	var o := Transform3D(Basis(Vector3.UP, 0.0 if fz > 0.0 else PI), c)
	var pts := [Vector3(-5.0, 0.75, 8.0), Vector3(-5.0, 0.8, 5.5), Vector3(-5.0, 6.5, -1.5), Vector3(-5.0, 11.6, -7.5), Vector3(-2.6, 12.0, -10.0), Vector3(2.6, 12.0, -10.0), Vector3(5.0, 11.4, -7.0), Vector3(5.0, 5.6, -1.6), Vector3(5.0, 0.9, 3.4), Vector3(5.0, 0.72, 7.0), Vector3(2.6, 0.72, 9.6), Vector3(-2.6, 0.72, 9.6)]
	var cv := FirmRides.closed(pts.map(func(q: Vector3) -> Vector3: return o * q), 0.32)
	r.path = cv
	# pool and channel
	for q: Array in [[Vector3(-8.0, 0, 3.0), Vector3(-7.6, 1.1, 11.6)], [Vector3(7.6, 0, 3.0), Vector3(8.0, 1.1, 11.6)], [Vector3(-8.0, 0, 11.2), Vector3(8.0, 1.1, 11.6)], [Vector3(-8.0, 0, 3.0), Vector3(8.0, 1.1, 3.4)]]:
		var ab := AABB(q[0], (q[1] as Vector3) - (q[0] as Vector3))
		kit.box_t(o * Transform3D(Basis(), ab.get_center()), ab.size, Color(0.75, 0.73, 0.68), true)
	kit.box_t(o * Transform3D(Basis(), Vector3(0, 0.12, 7.3)), Vector3(15.2, 0.1, 7.9), Color(0.25, 0.6, 0.7))
	kit.box_t(o * Transform3D(Basis(), Vector3(0, 0.68, 7.3)), Vector3(15.2, 0.04, 7.9), WATER, false, "glass")
	var ln := cv.get_baked_length()
	var s := 0.0
	while s < ln:
		var t := FirmRides.on(cv, s)
		if (o.affine_inverse() * t.origin).y > 0.95:
			kit.box_t(t * Transform3D(Basis(), Vector3(0, -0.32, 0)), Vector3(2.0, 0.12, 0.92), Color(0.3, 0.75, 0.9))
			kit.box_t(t * Transform3D(Basis(), Vector3(0, -0.2, 0)), Vector3(1.6, 0.1, 0.92), Color(0.6, 0.88, 0.95, 0.7), false, "glass")
			for sx: float in [-1.0, 1.0]:
				kit.box_t(t * Transform3D(Basis(), Vector3(sx, 0.05, 0)), Vector3(0.12, 0.8, 0.92), acc)
			if int(s / 0.9) % 6 == 0:
				kit.beam(t.origin + Vector3(0, -0.4, 0), Vector3(t.origin.x, 0, t.origin.z), 0.22, STEEL)
		s += 0.9
	for bo in 3:
		var nd := moving_part(Vector3.ZERO)
		var m := MeshBuilder.new()
		m.col = [Color("e4572e"), Color("f2b134"), Color("2a9d8f")][bo]
		m.add_box(Vector3(-0.75, -0.2, -1.5), Vector3(0.75, 0.0, 1.5), true)
		for sx3: float in [-0.75, 0.65]:
			m.add_box(Vector3(sx3, -0.2, -1.5), Vector3(sx3 + 0.1, 0.5, 1.5), true)
		m.add_box(Vector3(-0.75, -0.2, 1.4), Vector3(0.75, 0.6, 1.5), true)
		m.add_box_t(Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(0, 0.3, -1.6)), Vector3(1.5, 0.9, 0.1))
		dummy(m, Vector3(-0.32, 0.1, 0.8), hue(bo * 3))
		if bo > 0:
			dummy(m, Vector3(0.32, 0.1, 0.8), hue(bo * 3 + 1))
			dummy(m, Vector3(0.0, 0.1, -0.4), hue(bo * 3 + 2))
		kit.part(m, Vector3.ZERO, "gloss", nd)
		r.cars.append(nd)
	r.seats.append(r.cars[0])
	r.eye = Vector3(0, 0.95, -0.5)
	r.splash_at = o * Vector3(5.0, 0.8, 4.4)

func _coaster(from: int) -> void:
	var lx := hw - 5.5
	var zb := -hd + 5.0
	var zf := hd - 17.5
	var pts := [Vector3(-lx, 2.2, 8.0), Vector3(-lx, 2.2, -4.0), Vector3(-lx, 2.6, -18.0), Vector3(-lx + 1.6, 4.0, zb + 7.0), Vector3(-lx + 9.0, 7.0, zb), Vector3(-6.0, 20.0, zb), Vector3(lx - 13.0, 30.0, zb), Vector3(lx - 5.0, 31.0, zb + 1.0),
		Vector3(lx - 0.6, 27.5, zb + 8.0), Vector3(lx, 13.0, zb + 18.0), Vector3(lx, 3.4, zb + 30.0), Vector3(lx, 8.0, zb + 40.0), Vector3(lx, 17.0, zb + 50.0), Vector3(lx - 1.0, 14.0, zf - 8.0), Vector3(lx - 8.0, 10.0, zf - 0.6), Vector3(lx - 18.0, 4.5, zf + 0.6), Vector3(10.0, 8.8, zf + 1.0),
		Vector3(0.0, 10.6, zf + 1.0), Vector3(-10.0, 8.6, zf + 1.0), Vector3(-lx + 18.0, 4.2, zf + 0.6), Vector3(-lx + 8.0, 6.6, zf - 0.6), Vector3(-lx + 1.0, 5.0, zf - 8.0), Vector3(-lx, 2.5, 19.0)]
	var r := FirmRides.Ride.new()
	r.kind = "coaster"
	r.path = FirmRides.closed(pts, 0.36)
	r.top = 31.0
	r.lift = Vector2(FirmRides.where(r.path, pts[3]), FirmRides.where(r.path, pts[7]))
	r.home = FirmRides.where(r.path, pts[1]) + 3.0
	var ln := r.path.get_baked_length()
	var s := 0.0
	var k := 0
	var last := Transform3D()
	while s <= ln + 0.1:
		var t := FirmRides.on(r.path, minf(s, ln - 0.05), true)
		if k > 0:
			for sx: float in [-0.55, 0.55]:
				kit.beam(last * Vector3(sx, 0, 0), t * Vector3(sx, 0, 0), 0.13, acc)
			kit.beam(last * Vector3(0, -0.45, 0), t * Vector3(0, -0.45, 0), 0.26, acc.darkened(0.35))
		kit.box_t(t * Transform3D(Basis(), Vector3(0, -0.2, 0)), Vector3(1.2, 0.08, 0.12), STEEL, false, "metal")
		if k % 7 == 0 and t.origin.y > 2.8 and not (absf(t.origin.x) < 7.0 and t.origin.z > 0.0):
			var foot := Vector3(t.origin.x, 0, t.origin.z)
			kit.cyl(foot, t * Vector3(0, -0.5, 0), 0.2, WHITE, "matte", 8, true)
			if t.origin.y > 12.0:
				var side := t.basis.x
				side.y = 0.0
				side = side.normalized() * minf(t.origin.y * 0.14, 3.4)
				kit.beam(foot + side * (-1.0 if absf(foot.x + side.x) > absf(foot.x) else 1.0), t * Vector3(0, -0.6, 0), 0.22, WHITE, "matte")
		last = t
		s += 1.5
		k += 1
	# the station on the left side
	var x := -lx
	kit.box(Vector3(x + 1.3, 0, -8.0), Vector3(x + 4.4, 1.55, 8.0), Color(0.6, 0.6, 0.62))
	for st in 5:
		kit.box(Vector3(x + 4.4 + st * 0.4, 0, 4.4), Vector3(x + 4.8 + st * 0.4, 1.55 * (5 - st) / 6.0, 7.4), Color(0.55, 0.55, 0.57))
	for z: float in [-7.6, 0.0, 7.6]:
		kit.box(Vector3(x + 4.0, 1.55, z - 0.12), Vector3(x + 4.24, 5.2, z + 0.12), WHITE)
	kit.box(Vector3(x - 1.8, 5.2, -8.6), Vector3(x + 4.8, 5.45, 8.6), acc)
	kit.text("АМЕРИКАНСКИЕ ГОРКИ", Vector3(x + 4.86, 4.6, 0), 0.9, WHITE, PI * 0.5, 120.0, true, 15.0)
	kit.box(Vector3(x + 4.72, 4.0, -7.6), Vector3(x + 4.8, 5.2, 7.6), DARK, false)
	for c in 4:
		var nd := moving_part(Vector3.ZERO)
		var m := MeshBuilder.new()
		m.col = [Color("e11d48"), Color("111827"), Color("e11d48"), Color("111827")][c]
		m.add_box(Vector3(-0.8, 0.08, -1.05), Vector3(0.8, 0.3, 1.05), true)
		for sx2: float in [-0.8, 0.7]:
			m.add_box(Vector3(sx2, 0.3, -1.0), Vector3(sx2 + 0.1, 0.75, 1.0), true)
		if c == 0:
			m.add_box_t(Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0, 0.45, -1.2)), Vector3(1.6, 0.8, 0.12))
		for z3: float in [-0.35, 0.65]:
			m.col = Color(0.1, 0.1, 0.12)
			m.add_box(Vector3(-0.68, 0.3, z3 - 0.3), Vector3(0.68, 0.45, z3 + 0.25), true)
			m.add_box(Vector3(-0.68, 0.45, z3 + 0.2), Vector3(0.68, 1.15, z3 + 0.3), true)
			for sx3: float in [-0.35, 0.35]:
				if not (c == 0 and z3 < 0.0) and (c + int(z3 * 4.0) + int(sx3 * 3.0) + 6) % 4 != 0:
					dummy(m, Vector3(sx3, 0.45, z3), hue(c * 4 + int(z3 * 3.0) + int(sx3 * 6.0) + 9))
		kit.part(m, Vector3.ZERO, "gloss", nd)
		r.cars.append(nd)
	r.seats.append(r.cars[0])
	r.eye = Vector3(0, 1.25, -0.4)
	r.title = "Американские горки"
	r.price = 0 if own else 20
	r.exit = kit.xf * Vector3(x + 7.0, 0.1, 5.9)
	r.at = kit.xf * Vector3(x + 2.6, 1.6, 0.0)
	(info["rides"] as FirmRides).list.append(r)
	kit.point("coaster", Vector3(x + 2.4, 1.6, 3.6), 3.4, r.prompt, r.board)
	kit.point("coaster2", Vector3(x + 7.6, 0.05, 5.9), 1.9, r.prompt, r.board)
	man(Vector3(x + 3.4, 1.55, -5.4), PI * 0.5, "idle", "oper")
	var q := chain(from, [Vector3(x + 9.0, 0.05, 5.9)])
	for g in 3:
		spot(Vector3(x + 8.0, 0.05, 7.4 + g * 0.9), PI * 0.5, ["idle", "talk", "phone"][g], q, "ride", 16.0)

func _stall(c: Vector3, fz: float, at: int, i: int) -> void:
	kit.box(c + Vector3(-5.0, 0, -fz * 4.0 - 2.5), c + Vector3(5.0, 3.0, -fz * 4.0 + 2.5), wall)
	IsleBuild._roof(kit, c + Vector3(0, 3.0, -fz * 4.0), 6.4, 4.0, 1.6, acc)
	var zc := c.z - fz * 0.6
	counter(c.x - 4.0, c.x + 4.0, zc, 0.05)
	for k in 5:
		kit.box(Vector3(c.x - 5.0 + k * 2.0, 2.5, zc - 0.9), Vector3(c.x - 3.0 + k * 2.0, 2.62, zc + 1.2), acc if k % 2 == 0 else WHITE, false)
	for sx: float in [-4.9, 4.9]:
		kit.cyl(Vector3(c.x + sx, 0, zc + fz * 1.0), Vector3(c.x + sx, 2.5, zc + fz * 1.0), 0.06, STEEL, "metal", 6)
	man(Vector3(c.x - 1.0, 0.05, zc - fz * 0.9), PI if fz > 0.0 else 0.0, "work", "cook")
	man(Vector3(c.x + 1.6, 0.05, zc - fz * 0.9), PI if fz > 0.0 else 0.0, "idle", "waiter")
	kit.text("КАФЕ", Vector3(c.x, 3.1, zc + fz * 1.24), 0.7, WHITE, 0.0 if fz > 0.0 else PI, 80.0, true)
	var nd := chain(at, [Vector3(c.x, 0.05, c.z + fz * 5.6)])
	for k2 in 3:
		var q := Vector3(c.x - 6.0 + k2 * 6.0, 0.05, c.z + fz * 4.0)
		table(q, nd)
		IsleBuild._umbrella(kit, q, acc if k2 % 2 == 0 else WHITE)
	act("eat%d" % i, Vector3(c.x, 0.05, zc + fz * 1.2), 2.0, "Хот-дог и сладкая вата" + ("" if own else " — $11"), func() -> void: FirmBuild.treat(0 if own else 11, 35.0, "Вкусно и липко", "eat", 2.5))

func _tir(c: Vector3, fz: float, at: int, i: int) -> void:
	var zb := c.z - fz * 5.0
	kit.box(Vector3(c.x - 5.0, 0, zb - 0.2), Vector3(c.x + 5.0, 3.4, zb + 0.2), Color(0.2, 0.12, 0.3))
	for sx: float in [-5.0, 5.0]:
		kit.box(Vector3(c.x + sx - 0.1, 0, minf(zb, c.z)), Vector3(c.x + sx + 0.1, 3.4, maxf(zb, c.z)), wall)
	kit.box(Vector3(c.x - 5.3, 3.4, minf(zb, c.z + fz * 1.2)), Vector3(c.x + 5.3, 3.6, maxf(zb, c.z + fz * 1.2)), acc)
	counter(c.x - 4.8, c.x + 4.8, c.z, 0.05)
	for k in 14:
		var q := Vector3(c.x - 4.2 + (k % 7) * 1.4, 1.2 + (k / 7) * 1.1, zb + fz * 0.5)
		if k % 3 == 0:
			kit.ball(q, Vector3(0.26, 0.3, 0.24), hue(k))
			kit.ball(q + Vector3(0, 0.38, 0), Vector3(0.17, 0.17, 0.16), hue(k))
		else:
			kit.cyl(q + Vector3(0, 0, -fz * 0.04), q + Vector3(0, 0, fz * 0.04), 0.32, [WHITE, Color(0.85, 0.15, 0.15)][k % 2], "matte", 14)
	kit.text("ТИР", Vector3(c.x, 3.95, c.z + fz * 1.2), 0.8, light.lerp(Color.WHITE, 0.3), 0.0 if fz > 0.0 else PI, 80.0, true)
	man(Vector3(c.x + 3.0, 0.05, c.z - fz * 0.9), PI if fz > 0.0 else 0.0, "idle", "seller")
	var nd := chain(at, [Vector3(c.x, 0.05, c.z + fz * 4.0)])
	for k2 in 3:
		spot(Vector3(c.x - 3.0 + k2 * 2.2, 0.05, c.z + fz * 1.1), 0.0 if fz > 0.0 else PI, "aim" if k2 == 1 else "idle", nd, "play", 13.0)
	act("tir%d" % i, Vector3(c.x, 0.05, c.z + fz * 1.2), 2.2, "Пострелять в тире" + ("" if own else " — $5"), func() -> void: FirmRides.shoot(own))
	for b3 in 6:
		kit.ball(Vector3(c.x + 5.8, 3.2 + (b3 % 3) * 0.5, c.z + (b3 / 3) * 0.6), Vector3(0.24, 0.3, 0.24), hue(b3 * 2), "gloss")

# ================================================================== power station
func _power() -> void:
	yard(Color(0.5, 0.49, 0.45))
	pylon()
	var gate := street()
	var spin := []
	for i in n("wind"):
		var c := Vector3((-1.0 if i % 2 == 0 else 1.0) * (hw - 7.0), 0, -hd + 8.0 if i < 2 else 4.0)
		kit.cyl(c, c + Vector3(0, 0.6, 0), 2.2, Color(0.7, 0.7, 0.68), "matte", 16, true)
		var m := kit.mb("matte")
		m.col = WHITE
		m.add_cylinder(c + Vector3(0, 0.6, 0), c + Vector3(0, 44.0, 0), 1.35, 0.7, 14)
		kit.box(c + Vector3(-0.9, 43.6, -2.8), c + Vector3(0.9, 45.4, 1.6), WHITE, false)
		kit.ball(c + Vector3(0, 45.6, -2.0), Vector3(0.22, 0.22, 0.22), Color(1.0, 0.2, 0.15), "glow")
		if kit.col != null:
			kit.col.add_box(kit.xf * Transform3D(Basis(), c + Vector3(0, 10.0, 0)), Vector3(2.1, 20.0, 2.1))
		var rot := moving_part(c + Vector3(0, 44.5, 2.1))
		var bl := MeshBuilder.new()
		bl.col = WHITE
		bl.add_sphere(Vector3.ZERO, Vector3(0.8, 0.8, 1.1), 10, 6)
		for k in 3:
			var bs := Basis(Vector3(0, 0, 1), TAU * k / 3.0)
			bl.col = WHITE
			bl.add_box_t(Transform3D(bs * Basis(Vector3.UP, 0.35), bs * Vector3(0, 6.0, 0)), Vector3(1.3, 11.0, 0.16))
			bl.add_box_t(Transform3D(bs * Basis(Vector3.UP, 0.18), bs * Vector3(0, 15.0, 0)), Vector3(0.8, 7.4, 0.1))
			bl.col = Color(0.85, 0.15, 0.12)
			bl.add_box_t(Transform3D(bs * Basis(Vector3.UP, 0.12), bs * Vector3(0, 19.6, 0)), Vector3(0.6, 2.0, 0.09))
		kit.part(bl, Vector3.ZERO, "matte", rot)
		rot.rotation.z = i * 0.7
		spin.append({"node": rot, "v": 1.1 + 0.07 * i})
	info["spin"] = spin
	for j in n("solar"):
		var x0 := -14.0 + (j % 2) * 14.6
		var z0 := -hd + 6.0 + (j / 2) * 13.0
		for r in 3:
			var q := Vector3(x0 + 6.6, 1.3, z0 + 1.6 + r * 3.8)
			var t := Transform3D(Basis(Vector3.RIGHT, 0.5), q)
			kit.box_t(t, Vector3(13.0, 0.08, 2.4), Color(0.05, 0.1, 0.28), true, "gloss")
			for g in 12:
				kit.box_t(t * Transform3D(Basis(), Vector3(-6.0 + g * 1.09, 0.045, 0)), Vector3(0.04, 0.02, 2.4), Color(0.7, 0.74, 0.8))
			for sx: float in [-5.0, 5.0]:
				kit.beam(q + Vector3(sx, -1.3, 0), q + Vector3(sx, 0, 0), 0.12, STEEL)
	for s in n("store"):
		var bx := Vector3(10.0 + s * 5.0, 0, hd - 14.0)
		kit.box(bx + Vector3(-1.9, 0, -3.0), bx + Vector3(1.9, 2.8, 3.0), WHITE)
		kit.glow(bx + Vector3(-1.92, 1.2, -2.6), bx + Vector3(-1.9, 1.4, 2.6), Color(0.3, 1.0, 0.45))
	var hc := Vector3(-10.0, 0, hd - 13.0)
	kit.box(hc + Vector3(-4.0, 0, -3.0), hc + Vector3(4.0, 3.2, 3.0), wall)
	kit.box(hc + Vector3(-4.3, 3.2, -3.3), hc + Vector3(4.3, 3.5, 3.3), acc)
	kit.text("ЩИТ УПРАВЛЕНИЯ", hc + Vector3(0, 2.6, 3.05), 0.5, DARK, 0.0, 60.0, false, 7.0)
	kit.glow(hc + Vector3(-2.0, 1.0, 3.0), hc + Vector3(2.0, 2.1, 3.04), Color(0.2, 0.75, 0.5))
	office(hc + Vector3(-0.4, 0.05, 4.2))
	var me := id
	act("read", hc + Vector3(3.4, 0.05, 4.2), 1.1, "Посмотреть приборы", func() -> void:
		var e := Firm.energy(Firm.rec(me))
		GameWorld.instance.hud.notify("Сейчас выработка %d МВт·ч в день: %s" % [roundi(e), SkyWeather.WEATHER_NAMES.get(Game.weather, "")], 4.0))
	man(hc + Vector3(5.6, 0.05, 1.0), PI * 0.5, "work", "tech")
	info["gate"] = gate
	trees(-3.0, 8.0, hd - 14.0, hd - 5.0)

# ================================================================== helipad
func _pad() -> void:
	kit.flat(Rect2(-hw, -hd, w, d), 0.05, Color(0.5, 0.5, 0.49), "matte", 0.5)
	kit.paint(Rect2(-3.0, hd - 0.02, 6.0, float(p["apron"])), 0.06, Color(0.5, 0.5, 0.49))
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(0, -0.19, hd + float(p["apron"]) * 0.5)), Vector3(6.0, 0.48, float(p["apron"])))
	var gate := street()
	var c := Vector3(-2.0, 0, -3.0)
	kit.cyl(c, c + Vector3(0, 0.3, 0), 10.5, Color(0.25, 0.26, 0.28), "matte", 36)
	if kit.col != null:
		kit.col.add_cyl(kit.xf * c, 10.5, 0.3)
	for k in 48:
		var a := TAU * k / 48.0
		if k % 2 == 0:
			kit.box_t(Transform3D(Basis(Vector3.UP, -a), c + Vector3(cos(a) * 8.6, 0.31, sin(a) * 8.6)), Vector3(0.5, 0.02, 1.0), WHITE)
		if k % 4 == 0:
			kit.ball(c + Vector3(cos(a) * 10.2, 0.36, sin(a) * 10.2), Vector3(0.14, 0.12, 0.14), Color(0.3, 1.0, 0.5), "glow")
	for r: Rect2 in [Rect2(c.x - 2.6, c.z - 3.4, 1.1, 6.8), Rect2(c.x + 1.5, c.z - 3.4, 1.1, 6.8), Rect2(c.x - 1.6, c.z - 0.55, 3.2, 1.1)]:
		kit.paint(r, 0.32, Color(1.0, 0.85, 0.2))
	kit.beam(Vector3(hw - 1.4, 0, -hd + 1.4), Vector3(hw - 1.4, 6.0, -hd + 1.4), 0.12, STEEL)
	kit.box_t(Transform3D(Basis(Vector3(0, 0, 1), 0.25), Vector3(hw - 2.6, 5.6, -hd + 1.4)), Vector3(2.4, 0.6, 0.6), Color(0.95, 0.45, 0.1))
	office(Vector3(6.0, 0.05, hd - 2.4))
	board(Vector3(9.8, 3.0, hd - 1.6), 9.0, 0.7)
	for sx: float in [7.0, 12.6]:
		kit.beam(Vector3(sx, 0, hd - 1.7), Vector3(sx, 2.6, hd - 1.7), 0.1, STEEL)
	if has("lounge"):
		kit.box(Vector3(9.4, 0, 2.0), Vector3(14.4, 3.0, 9.6), wall)
		kit.pane(Vector3(9.3, 0.8, 2.6), Vector3(9.36, 2.6, 9.0), Color(0.2, 0.35, 0.45, 0.8), false)
		kit.box(Vector3(9.0, 3.0, 1.6), Vector3(14.8, 3.3, 10.0), acc)
		man(Vector3(8.6, 0.05, 9.6), PI * 0.5, "idle", "admin")
		spot(Vector3(8.4, 0.05, 6.0), PI * 0.5, "phone", gate, "wait", 20.0)
	man(Vector3(8.6, 0.05, 0.4), PI * 0.5, "idle", "pilot")
	spot(Vector3(5.0, 0.05, 9.8), PI * 0.4, "idle", gate, "wait", 16.0)
	spot(Vector3(3.4, 0.05, 10.2), 0.0, "talk", gate, "wait", 14.0)
	kit.moving.append({"model": "kolibri", "pos": kit.xf * (c + Vector3(0, 0.9, 0)), "yaw": float(p["yaw"])})
	if has("taxi"):
		var me := id
		act("taxi", Vector3(4.6, 0.05, 8.4), 2.2, "Воздушное такси: лететь…", func() -> void: FirmTravel.menu("heli", me))
	kit.lamp(c + Vector3(0, 3.0, 8.0), 13.0, 0.8, light)

# ================================================================== airstrip
func _strip() -> void:
	var y := 0.06
	kit.box(Vector3(-hw + 4, -0.6, -hd + 1), Vector3(hw - 4, y, hd - 14.0), Color(0.2, 0.205, 0.215))
	var mz := (-hd + 1 + hd - 14.0) * 0.5
	var half := (hd - 14.0 - (-hd + 1)) * 0.5
	var x := -hw + 60.0
	while x < hw - 60.0:
		kit.paint(Rect2(x, mz - 0.4, 18.0, 0.8), y + 0.012, WHITE)
		x += 32.0
	for sd: float in [-1.0, 1.0]:
		kit.paint(Rect2(-hw + 6, mz + sd * (half - 1.2) - 0.25, w - 12.0, 0.5), y + 0.012, WHITE)
		for k in 8:
			kit.paint(Rect2(sd * (hw - 24.0) - 9.0, mz - half + 2.6 + k * (half * 2.0 - 5.0) / 7.4, 18.0, 1.1), y + 0.012, WHITE)
		kit.text("09" if sd < 0.0 else "27", Vector3(sd * (hw - 46.0), y + 0.05, mz), 9.0, WHITE, 0.0, 700.0).transform = Transform3D(Basis(Vector3.UP, -sd * PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(sd * (hw - 46.0), y + 0.05, mz))
	# the apron by the road
	kit.box(Vector3(-46, -0.6, hd - 14.2), Vector3(46, y, hd + 25.0), Color(0.34, 0.345, 0.35))
	for sx: float in [-18.0, 18.0]:
		kit.paint(Rect2(sx - 0.3, mz, 0.6, hd + 6.0 - mz), y + 0.013, Color(0.95, 0.75, 0.1))
	var gate := node(Vector3(0, 0.1, hd + 24.0))
	for sd2: float in [-1.0, 1.0]:
		link(gate, node(Vector3(sd2 * 30.0, 0.1, hd + 25.0)))
	info["gate"] = gate
	if has("lights"):
		x = -hw + 8.0
		while x < hw - 6.0:
			for sd3: float in [-1.0, 1.0]:
				kit.ball(Vector3(x, 0.22, mz + sd3 * (half + 0.4)), Vector3(0.2, 0.2, 0.2), Color(1.0, 0.95, 0.75) if absf(x) < hw - 90.0 else Color(1.0, 0.6, 0.2), "glow")
			x += 24.0
		for k2 in 9:
			for sd4: float in [-1.0, 1.0]:
				kit.ball(Vector3(sd4 * (hw - 5.0), 0.25, mz - half + 2.0 + k2 * half * 0.22), Vector3(0.22, 0.22, 0.22), Color(0.3, 1.0, 0.45), "glow")
	var z1 := hd + 21.0
	var me := id
	if has("terminal"):
		var r := Rect2(-12, hd + 6.0, 24, 14)
		shell(r, 5.0, {"f": [[-1.6, 1.6, 2.8]], "b": [[-1.6, 1.6, 2.8]]}, Color(0.8, 0.79, 0.76))
		doors(0, r.end.y)
		board(Vector3(0, 6.2, r.end.y + 0.6), 18.0, 1.2)
		var inn := chain(gate, [Vector3(0, FY, hd + 17.0)])
		counter(-9.0, -4.0, hd + 9.0)
		for k3 in 2:
			man(Vector3(-8.0 + k3 * 2.4, FY, hd + 8.0), PI, "idle", "admin")
			spot(Vector3(-8.0 + k3 * 2.4, FY, hd + 10.4), 0.0, "talk", inn, "desk", 10.0)
			sofa(Vector3(5.0 + k3 * 3.6, FY, hd + 14.0), 0.0, acc)
			spot(Vector3(5.0 + k3 * 3.6, FY, hd + 13.9), 0.0, "sit", inn, "rest", 26.0)
		man(Vector3(2.4, FY, hd + 7.2), 0.0, "idle", "guard")
		office(Vector3(-6.4, FY, hd + 11.0))
		act("fly", Vector3(6.0, FY, hd + 10.0), 2.4, "Рейсы на материк и острова", func() -> void: FirmTravel.menu("plane", me))
		kit.lamp(Vector3(0, 4.3, hd + 13.0), 14.0, 1.2, light)
		# the tower
		kit.box(Vector3(17.0, 0, hd + 9.0), Vector3(20.6, 12.0, hd + 12.6), wall)
		kit.pane(Vector3(16.2, 12.0, hd + 8.2), Vector3(21.4, 14.6, hd + 13.4), Color(0.15, 0.3, 0.38, 0.75))
		kit.box(Vector3(15.8, 14.6, hd + 7.8), Vector3(21.8, 15.0, hd + 13.8), acc)
		kit.ball(Vector3(18.8, 15.5, hd + 10.8), Vector3(0.25, 0.25, 0.25), Color(1.0, 0.25, 0.2), "glow")
	else:
		kit.box(Vector3(-4, 0, hd + 14.0), Vector3(4, 3.0, hd + 20.0), wall)
		kit.box(Vector3(-4.4, 3.0, hd + 13.6), Vector3(4.4, 3.3, hd + 20.4), acc)
		board(Vector3(0, 4.2, hd + 20.4), 12.0, 0.9)
		office(Vector3(-1.0, 0.1, z1 + 0.4))
	if has("hangar"):
		kit.wall_x(-44.0, -22.0, hd + 22.0, 7.5, wall, [], 0.3)
		kit.wall_z(hd + 4.0, hd + 22.0, -44.0, 7.5, wall, [], 0.3)
		kit.wall_z(hd + 4.0, hd + 22.0, -22.0, 7.5, wall, [], 0.3)
		for k4 in 8:
			var a0 := PI * k4 / 8.0
			var a1 := PI * (k4 + 1) / 8.0
			var pa := Vector3(-33.0 - cos(a0) * 11.2, 7.5 + sin(a0) * 3.0, hd + 13.0)
			var pb := Vector3(-33.0 - cos(a1) * 11.2, 7.5 + sin(a1) * 3.0, hd + 13.0)
			kit.box_t(Transform3D(Basis(Vector3(0, 0, 1), atan2(pb.y - pa.y, pb.x - pa.x)), (pa + pb) * 0.5), Vector3(pa.distance_to(pb) + 0.1, 0.25, 18.4), acc.lerp(STEEL, 0.6))
		for k5 in 6:
			var hh := 7.5 + k5 * 0.5
			var hx := 11.0 * cos(asin(clampf((k5 + 0.5) / 6.0, 0.0, 1.0)))
			for zz: float in [hd + 22.0, hd + 4.0]:
				kit.box(Vector3(-33.0 - hx, hh, zz - 0.15), Vector3(-33.0 + hx, hh + 0.5, zz + 0.15), wall, false)
		kit.inside.append(AABB(Vector3(-44, -0.5, hd + 4.0), Vector3(22, 11, 18)))
		kit.lamp(Vector3(-33, 7.4, hd + 13.0), 16.0, 1.4, Color.WHITE)
		kit.text("АНГАР", Vector3(-33, 8.6, hd + 3.6), 1.4, DARK, PI, 160.0, false, 12.0)
		kit.moving.append({"model": "albatros", "pos": kit.xf * Vector3(-33, 0.7, hd + 12.0), "yaw": float(p["yaw"])})
		man(Vector3(-26, 0.1, hd + 10.0), 0.5, "work", "tech")
	else:
		kit.moving.append({"model": "albatros", "pos": kit.xf * Vector3(-30, 0.7, hd + 4.0), "yaw": float(p["yaw"])})
	man(Vector3(24.0, 0.1, hd + 6.0), 0.0, "idle", "tech")
	man(Vector3(-20.0, 0.1, hd + 5.0), 0.0, "phone", "pilot")
	kit.beam(Vector3(40, 0, hd + 4.0), Vector3(40, 7.0, hd + 4.0), 0.14, STEEL)
	kit.box_t(Transform3D(Basis(Vector3(0, 0, 1), 0.25), Vector3(38.6, 6.6, hd + 4.0)), Vector3(2.8, 0.7, 0.7), Color(0.95, 0.45, 0.1))

# ================================================================== marina: fingers on both sides of the island's pier
## height of the ground or the sea floor over the pier's own zero, in the window of the builder too
func _sea(x: float, z: float) -> float:
	var q := Land.frame(id) * Vector3(x, 0, z)
	return GameWorld.instance.gen.height_at(q.x, q.z)

func _marina() -> void:
	var gen := GameWorld.instance.gen
	var q := IsleBuild.pier(gen, PrivateIsles.isle_of(id))
	var ln: float = q["len"]
	var y := 2.2
	var gate := node(Vector3(0, y, 6.0))
	link(gate, node(Vector3(0, maxf(_sea(0, -6.0), 1.0) + 0.05, -6.0)))
	info["gate"] = gate
	if kit.col == null:
		# (in the world the pier and the sea are there already)
		kit.box(Vector3(-260, -0.4, 24.0), Vector3(260, 0.03, 300.0), Color(0.16, 0.42, 0.55))
		kit.box(Vector3(-260, -0.4, -60.0), Vector3(260, 0.04, 24.0), Color(0.86, 0.78, 0.6))
		kit.box(Vector3(-2.0, y - 0.35, -6.0), Vector3(2.0, y, ln), WOOD)
	var way := chain(gate, [Vector3(0, y, 24.0), Vector3(0, y, 44.0)])
	var rows := 1 + n("berths")
	var boats := 0
	for i in rows:
		var z := minf(34.0 + i * 24.0, ln - 14.0 - (rows - 1 - i) * 24.0)
		var at := chain(way, [Vector3(0, y, z)])
		for sd: float in [-1.0, 1.0]:
			kit.box(Vector3(sd * 2.0, y - 0.35, z - 1.2), Vector3(sd * 30.0, y, z + 1.2), WOOD)
			for x3: float in [8.0, 18.0, 29.0]:
				kit.cyl(Vector3(sd * x3, minf(_sea(sd * x3, z), -1.0) - 1.0, z), Vector3(sd * x3, y + 0.5, z), 0.2, IsleBuild.DARKWOOD)
			kit.glow(Vector3(sd * 29.6 - 0.15, y, z - 0.15), Vector3(sd * 29.6 + 0.15, y + 0.9, z + 0.15), light)
			var fn := chain(at, [Vector3(sd * 9.0, y, z)])
			spot(Vector3(sd * 9.0, y, z + 0.5), 0.0, "talk", fn, "sea", 16.0)
			spot(Vector3(sd * 22.0, y, z - 0.4), PI, "phone", fn, "sea", 18.0)
			for k in 4:
				for sz: float in [-1.0, 1.0]:
					var bp := Vector3(sd * (6.6 + k * 6.6), 0.0, z + sz * 6.2)
					if _sea(bp.x, bp.z) > -1.2 or bp.z > ln - 6.0:
						continue
					boats += 1
					if boats == 1:
						kit.moving.append({"model": "mako", "pos": kit.xf * (bp + Vector3(0, 0.4, 0)), "yaw": float(p["yaw"]) + (0.0 if sz > 0.0 else PI)})
					elif boats == 2:
						kit.moving.append({"model": "jetski", "pos": kit.xf * (bp + Vector3(0, 0.4, 0)), "yaw": float(p["yaw"]) + (0.0 if sz > 0.0 else PI)})
					elif rng.randf() < 0.75:
						yacht(kit, Transform3D(Basis(Vector3.UP, 0.0 if sz < 0.0 else PI), bp), rng.randf_range(0.75, 1.0), [WHITE, acc, Color(0.12, 0.16, 0.25), Color(0.9, 0.86, 0.75)][rng.randi() % 4], rng.randf() < 0.5)
		way = at
	info["boats"] = boats
	# the harbour master's house on piles beside the pier
	var hz := 14.0
	kit.box(Vector3(2.0, y - 0.35, hz - 5.0), Vector3(16.0, y, hz + 5.0), WOOD)
	for sx: float in [4.0, 15.0]:
		for sz2: float in [-4.4, 4.4]:
			kit.cyl(Vector3(sx, minf(_sea(sx, hz + sz2), 0.0) - 1.0, hz + sz2), Vector3(sx, y, hz + sz2), 0.22, IsleBuild.DARKWOOD)
	kit.box(Vector3(6.0, y, hz - 3.6), Vector3(14.6, y + 3.2, hz + 3.6), wall)
	IsleBuild._roof(kit, Vector3(10.3, y + 3.2, hz), 5.4, 4.6, 1.7, acc)
	kit.pane(Vector3(5.92, y + 1.0, hz - 2.6), Vector3(5.98, y + 2.4, hz + 2.6), Color(0.2, 0.35, 0.45, 0.8), false)
	kit.box(Vector3(5.7, y + 2.5, hz - 3.0), Vector3(5.9, y + 3.2, hz + 3.0), DARK, false)
	kit.text(String(b["name"]), Vector3(5.66, y + 2.85, hz), 0.5, WHITE, -PI * 0.5, 80.0, true, 5.6)
	office(Vector3(4.0, y, hz - 1.0))
	man(Vector3(4.6, y, hz + 2.6), PI * 0.5, "idle", "dock")
	man(Vector3(-1.2, y, 30.0), 0.6, "work", "dock")
	if has("club"):
		kit.box(Vector3(-20.0, y - 0.35, hz - 6.0), Vector3(-2.0, y, hz + 6.0), WOOD)
		for sx2: float in [-19.0, -4.0]:
			for sz3: float in [-5.4, 5.4]:
				kit.cyl(Vector3(sx2, minf(_sea(sx2, hz + sz3), 0.0) - 1.0, hz + sz3), Vector3(sx2, y, hz + sz3), 0.22, IsleBuild.DARKWOOD)
		var cn := chain(gate, [Vector3(-4.0, y, hz)])
		for k2 in 3:
			table(Vector3(-7.0 - k2 * 4.6, y, hz + 2.4), cn)
			IsleBuild._umbrella(kit, Vector3(-7.0 - k2 * 4.6, y, hz + 2.4), acc)
		counter(-17.0, -10.0, hz - 3.4, y)
		man(Vector3(-13.0, y, hz - 4.4), PI, "idle", "waiter")
		act("club", Vector3(-13.0, y, hz - 2.2), 2.2, "Обед у моря" + ("" if own else " — $40"), func() -> void: FirmBuild.treat(0 if own else 40, 60.0, "Устрицы и лимонад", "eat", 3.0))
	if has("ferry"):
		var me := id
		var f := Vector3(-11.0, 0, ln - 12.0)
		_ferry(f)
		act("ferry", Vector3(-1.0, y, ln - 12.0), 2.6, "Паром: плыть…", func() -> void: FirmTravel.menu("boat", me))
	kit.lamp(Vector3(0, y + 3.0, hz), 14.0, 1.0, light)

## a moored yacht: hull, deck, cabin; a sail boat has a mast instead of the upper deck
static func yacht(k: BuildKit, t: Transform3D, s: float, c: Color, sail: bool) -> void:
	var m := k.mb("gloss")
	var secs := [[-5.2, 1.25, 0.95, -0.4], [-2.0, 1.5, 1.05, -0.6], [2.2, 1.3, 1.2, -0.5], [5.4, 0.08, 1.5, 0.3]]
	for i in 3:
		var a: Array = secs[i]
		var e: Array = secs[i + 1]
		for sd: float in [-1.0, 1.0]:
			m.col = c
			var q := [Vector3(sd * float(a[1]), a[2], a[0]), Vector3(sd * float(e[1]), e[2], e[0]), Vector3(sd * float(e[1]) * 0.45, e[3], e[0]), Vector3(sd * float(a[1]) * 0.45, a[3], a[0])]
			var n0 := t.basis * Vector3(sd, -0.35, 0).normalized()
			m.add_quad(t * (q[0] * s), t * (q[1] * s), t * (q[2] * s), t * (q[3] * s), n0)
		m.col = Color(0.8, 0.68, 0.5)
		m.add_quad(t * (Vector3(-float(a[1]), a[2], a[0]) * s), t * (Vector3(-float(e[1]), e[2], e[0]) * s), t * (Vector3(e[1], e[2], e[0]) * s), t * (Vector3(a[1], a[2], a[0]) * s), Vector3.UP)
	m.col = c
	m.add_quad(t * (Vector3(-1.25, 0.95, -5.2) * s), t * (Vector3(1.25, 0.95, -5.2) * s), t * (Vector3(0.56, -0.4, -5.2) * s), t * (Vector3(-0.56, -0.4, -5.2) * s), t.basis * Vector3(0, 0, -1))
	m.col = WHITE
	m.add_box_t(t * Transform3D(Basis(), Vector3(0, 1.55, -0.6) * s), Vector3(1.9, 1.0, 4.0) * s)
	m.col = Color(0.08, 0.1, 0.14)
	m.add_box_t(t * Transform3D(Basis(), Vector3(0, 1.68, -0.6) * s), Vector3(1.96, 0.42, 3.4) * s)
	if sail:
		m.col = WHITE
		m.add_cylinder(t * (Vector3(0, 1.4, 1.2) * s), t * (Vector3(0, 13.0, 1.2) * s), 0.09 * s, 0.05 * s, 6)
		m.add_cylinder(t * (Vector3(0, 2.9, 1.2) * s), t * (Vector3(0, 2.8, -4.2) * s), 0.16 * s, 0.14 * s, 6)
	else:
		m.col = WHITE
		m.add_box_t(t * Transform3D(Basis(), Vector3(0, 2.75, -1.0) * s), Vector3(1.7, 0.1, 2.6) * s)
		m.add_box_t(t * Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(0, 2.35, 0.5) * s), Vector3(1.6, 0.7, 0.08) * s)
		for sx: float in [-0.75, 0.75]:
			m.add_box_t(t * Transform3D(Basis(), Vector3(sx, 2.4, -2.1) * s), Vector3(0.08, 0.7, 0.08) * s)
	if k.col != null:
		k.col.add_box(k.xf * t * Transform3D(Basis(), Vector3(0, 0.4, 0) * s), Vector3(2.4, 1.6, 9.6) * s)

func _ferry(c: Vector3) -> void:
	kit.box(c + Vector3(-3.6, -1.0, -12.0), c + Vector3(3.6, 1.9, 10.0), Color(0.12, 0.25, 0.45))
	kit.box(c + Vector3(-3.7, 1.9, -12.1), c + Vector3(3.7, 2.05, 10.1), WHITE)
	for sd: float in [-1.0, 1.0]:
		var m := kit.mb("matte")
		m.col = Color(0.12, 0.25, 0.45)
		m.add_quad(c + Vector3(sd * 3.6, 1.9, 10.0), c + Vector3(0, 2.2, 15.0), c + Vector3(0, -0.8, 13.4), c + Vector3(sd * 3.6, -1.0, 10.0), Vector3(sd, 0, 0.5).normalized())
	kit.box(c + Vector3(-3.0, 2.05, -10.0), c + Vector3(3.0, 4.6, 6.0), WHITE)
	for k in 7:
		for sd2: float in [-3.02, 3.02]:
			kit.box(c + Vector3(sd2 - 0.03, 2.9, -9.2 + k * 2.1), c + Vector3(sd2 + 0.03, 4.0, -7.7 + k * 2.1), Color(0.12, 0.17, 0.24), false, "gloss")
	kit.box(c + Vector3(-2.2, 4.6, 0.6), c + Vector3(2.2, 6.6, 5.4), WHITE)
	kit.box(c + Vector3(-2.24, 5.3, 3.0), c + Vector3(2.24, 6.2, 5.44), Color(0.1, 0.15, 0.2), false, "gloss")
	kit.cyl(c + Vector3(0, 4.6, -5.0), c + Vector3(0, 7.4, -5.6), 0.8, acc, "matte", 14)
	kit.box(Vector3(c.x + 3.6, 2.0, c.z - 1.0), Vector3(-2.0, 2.2, c.z + 1.0), STEEL)
	for k2 in 5:
		kit.person(c + Vector3(-2.0 + k2 * 0.9, 2.05, 7.4 + (k2 % 2)), PI, ["talk", "phone", "idle", "wave", "idle"][k2], "guest", "fe%d" % k2)
