class_name FirmMore
extends FirmBuild
## The second row of enterprises: auction house, research centre, car workshop, oceanarium, botanical garden, university,
## film studio, television, fashion house, technology company. As in FirmBuild every part that was bought stands there and
## can be used; the net of paths leads the visitors.

const DEEP := Color(0.05, 0.16, 0.3)
const FLOWERS := ["e23b4e", "f2b01e", "f7f3e8", "c850c0", "ff7f3f", "f59ac0"]

func make() -> void:
	match kind:
		"auction": _auction()
		"lab": _lab()
		"workshop": _workshop()
		"aqua": _aqua()
		"garden": _garden()
		"uni": _uni()
		"film": _film()
		"tv": _tv()
		"fashion": _fashion()
		"tech": _tech()

# ------------------------------------------------------------------ things that several of them need
static var _swim_mesh := {}

static func _creature(mode: int) -> ArrayMesh:
	if _swim_mesh.has(mode):
		return _swim_mesh[mode]
	var m := MeshBuilder.new()
	m.col = Color.WHITE
	match mode:
		2:
			m.add_box(Vector3(-0.5, -0.01, -0.3), Vector3(-0.04, 0.01, 0.35), true)
			m.add_box(Vector3(0.04, -0.01, -0.3), Vector3(0.5, 0.01, 0.35), true)
			m.add_box(Vector3(-0.05, -0.04, -0.35), Vector3(0.05, 0.04, 0.35), true)
		3:
			m.add_sphere(Vector3(0, 0.1, 0), Vector3(0.5, 0.34, 0.5), 12, 6)
			for k in 6:
				var a := TAU * k / 6.0
				m.add_cylinder(Vector3(cos(a) * 0.28, 0, sin(a) * 0.28), Vector3(cos(a) * 0.22, -1.1, sin(a) * 0.22), 0.04, 0.015, 5, false)
		_:
			m.add_sphere(Vector3.ZERO, Vector3(0.15, 0.24, 0.5), 8, 6)
			m.add_tri(Vector3(0, 0.0, -0.4), Vector3(0, 0.26, -0.78), Vector3(0, -0.22, -0.78), Vector3.RIGHT)
			m.add_tri(Vector3(0, 0.18, 0.15), Vector3(0, 0.42, -0.12), Vector3(0, 0.18, -0.22), Vector3.RIGHT)
			for sd: float in [-1.0, 1.0]:
				m.add_tri(Vector3(sd * 0.1, -0.05, 0.2), Vector3(sd * 0.42, -0.12, -0.1), Vector3(sd * 0.1, -0.05, -0.02), Vector3.UP)
	_swim_mesh[mode] = m.commit()
	return _swim_mesh[mode]

## a school in a room of water or air: middle, half size, how many, their size, colours
func swim(q: Vector3, half: Vector3, count: int, size: float, colors: Array, mode := 0) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _creature(mode)
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		var c := Color(String(colors[i % colors.size()]))
		c.a = size * rng.randf_range(0.7, 1.3)
		mm.set_instance_color(i, c)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/swim.gdshader")
	sm.set_shader_parameter("room", half)
	sm.set_shader_parameter("mode", mode)
	mi.material_override = sm
	mi.position = q
	mi.custom_aabb = AABB(-half * 1.6 - Vector3.ONE, half * 3.2 + Vector3.ONE * 2.0)
	mi.visibility_range_end = 130.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.root.add_child(mi)

## glass with water, sand, stones, weed and corals
func tank(mn: Vector3, mx: Vector3, fish: int, size: float, colors: Array, mode := 0) -> void:
	var c := (mn + mx) * 0.5
	kit.box(mn, Vector3(mx.x, mn.y + 0.35, mx.z), Color(0.1, 0.12, 0.16))
	kit.box(Vector3(mn.x + 0.06, mn.y + 0.35, mn.z + 0.06), Vector3(mx.x - 0.06, mn.y + 0.45, mx.z - 0.06), Color(0.85, 0.76, 0.55), false)
	kit.pane(Vector3(mn.x, mn.y + 0.35, mn.z), mx, Color(0.1, 0.5, 0.75, 0.3))
	kit.box(Vector3(mn.x - 0.05, mx.y, mn.z - 0.05), Vector3(mx.x + 0.05, mx.y + 0.2, mx.z + 0.05), Color(0.1, 0.12, 0.16), false)
	kit.glow(Vector3(mn.x + 0.2, mx.y - 0.05, mn.z + 0.2), Vector3(mx.x - 0.2, mx.y, mx.z - 0.2), Color(0.55, 0.85, 1.0))
	var area := (mx.x - mn.x) * (mx.z - mn.z)
	for k in clampi(int(area / 2.2), 3, 26):
		var q := Vector3(rng.randf_range(mn.x + 0.5, mx.x - 0.5), mn.y + 0.45, rng.randf_range(mn.z + 0.5, mx.z - 0.5))
		match k % 3:
			0: kit.ball(q, Vector3(0.5, 0.32, 0.4) * rng.randf_range(0.6, 1.2), Color(0.42, 0.4, 0.4))
			1:
				for j in 4:
					kit.beam(q, q + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.6, 1.5), rng.randf_range(-0.3, 0.3)), 0.07, Color(0.12, 0.5, 0.28), "matte")
			2:
				var cc := Color.from_hsv(rng.randf_range(0.9, 1.1) if k % 2 == 0 else rng.randf_range(0.05, 0.14), 0.7, 0.95)
				for j2 in 5:
					kit.beam(q, q + Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(0.3, 0.8), rng.randf_range(-0.45, 0.45)), 0.1, cc, "matte")
	swim(Vector3(c.x, (mn.y + mx.y) * 0.5 + 0.2, c.z), Vector3((mx.x - mn.x) * 0.5 - 0.3, (mx.y - mn.y) * 0.5 - 0.5, (mx.z - mn.z) * 0.5 - 0.3), fish, size, colors, mode)

## a desk with a screen; whoever sits there looks to -Z when yaw is 0
func desk(q: Vector3, yaw: float, role := "", glow := Color(0.35, 0.65, 1.0)) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), q)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.74, 0)), Vector3(1.5, 0.05, 0.75), WHITE, false)
	for sx: float in [-0.7, 0.7]:
		kit.box_t(t * Transform3D(Basis(), Vector3(sx, 0.36, 0)), Vector3(0.05, 0.72, 0.7), STEEL)
	if kit.col != null:
		kit.col.add_box(kit.xf * t * Transform3D(Basis(), Vector3(0, 0.4, 0)), Vector3(1.5, 0.8, 0.75))
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 1.12, -0.2)), Vector3(0.86, 0.5, 0.04), DARK)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 1.12, -0.175)), Vector3(0.8, 0.44, 0.01), glow, false, "glow")
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.82, -0.2)), Vector3(0.08, 0.14, 0.08), DARK)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.45, 0.75)), Vector3(0.5, 0.08, 0.5), acc.darkened(0.2))
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.8, 0.98)), Vector3(0.5, 0.6, 0.06), acc.darkened(0.2))
	if role != "":
		man(t * Vector3(0, 0, 0.75), yaw, "sit", role)

## a row of chairs that look to the back of the hall (-Z)
func chairs(z: float, x0: float, x1: float, c: Color) -> void:
	var x := x0
	while x <= x1 + 0.01:
		kit.box(Vector3(x - 0.24, FY + 0.38, z - 0.24), Vector3(x + 0.24, FY + 0.46, z + 0.24), c, false)
		kit.box(Vector3(x - 0.24, FY + 0.46, z + 0.2), Vector3(x + 0.24, FY + 0.95, z + 0.26), c, false)
		kit.box(Vector3(x - 0.2, FY, z - 0.03), Vector3(x + 0.2, FY + 0.38, z + 0.03), STEEL, false, "metal")
		x += 1.2

## a screen with moving pictures
func screen(q: Vector3, size: Vector2, yaw := 0.0, far := 90.0) -> void:
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	scr.mesh = qm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/cinema.gdshader")
	scr.material_override = sm
	scr.position = q
	scr.rotation.y = yaw
	scr.visibility_range_end = far
	kit.root.add_child(scr)
	kit.box_t(Transform3D(Basis(Vector3.UP, yaw), q + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.07)), Vector3(size.x + 0.24, size.y + 0.24, 0.08), DARK)

## words that change while one looks at them: FirmWorld asks the callable every two seconds
func live(q: Vector3, size: float, c: Color, wide: float, words: Callable, yaw := 0.0, far := 70.0) -> void:
	var l := kit.text(String(words.call()), q, size, c, yaw, far, true, wide)
	if not info.has("live"):
		info["live"] = []
	(info["live"] as Array).append([l, words, size, wide])

func cafe_corner(q: Vector3, at: int, sd := 1.0) -> void:
	counter(q.x - 2.0, q.x + 2.0, q.z, FY)
	man(q + Vector3(0, 0, -0.9), PI, "idle", "barman")
	table(q + Vector3(sd * -1.4, 0, 3.4), at)
	act("cafe", q + Vector3(0, 0, 1.2), 1.7, "Кофе и пирожное" + ("" if own else " — $9"), func() -> void: FirmBuild.treat(0 if own else 9, 18.0, "Отличный кофе", "eat", 2.0))

func rack(q: Vector3, colors: Array, ln := 2.4) -> void:
	kit.beam(q + Vector3(-ln * 0.5, 1.5, 0), q + Vector3(ln * 0.5, 1.5, 0), 0.05, STEEL)
	for sx: float in [-1.0, 1.0]:
		kit.beam(q + Vector3(sx * ln * 0.5, 0, 0), q + Vector3(sx * ln * 0.5, 1.5, 0), 0.05, STEEL)
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), q + Vector3(0, 0.75, 0)), Vector3(ln, 1.5, 0.4))
	var x := -ln * 0.5 + 0.15
	var i := 0
	while x < ln * 0.5 - 0.1:
		var c := Color(String(colors[i % colors.size()]))
		kit.box(q + Vector3(x - 0.03, 0.65, -0.22), q + Vector3(x + 0.05, 1.45, 0.22), c.darkened(0.12 * (i % 3)), false)
		x += 0.17
		i += 1

func mannequin(q: Vector3, shirt: Color, pants: Color) -> void:
	kit.cyl(q, q + Vector3(0, 0.06, 0), 0.28, STEEL, "metal", 12)
	kit.cyl(q + Vector3(0, 0.06, 0), q + Vector3(0, 0.95, 0), 0.13, pants, "matte", 8)
	kit.cyl(q + Vector3(0, 0.95, 0), q + Vector3(0, 1.5, 0), 0.2, shirt, "matte", 10)
	kit.beam(q + Vector3(-0.32, 0.95, 0), q + Vector3(-0.18, 1.46, 0), 0.09, shirt, "matte")
	kit.beam(q + Vector3(0.32, 0.95, 0), q + Vector3(0.18, 1.46, 0), 0.09, shirt, "matte")
	kit.ball(q + Vector3(0, 1.7, 0), Vector3(0.11, 0.14, 0.12), WHITE, "gloss")

func flowers(r: Rect2, c: Color) -> void:
	kit.box(Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0.22, r.end.y), Color(0.3, 0.22, 0.15), false)
	var x := r.position.x + 0.4
	while x < r.end.x - 0.2:
		var z := r.position.y + 0.4
		while z < r.end.y - 0.2:
			kit.ball(Vector3(x, 0.32, z), Vector3(0.3, 0.2, 0.3), Color(0.2, 0.44, 0.18))
			kit.ball(Vector3(x, 0.5, z), Vector3(0.16, 0.12, 0.16), c.lerp(Color.WHITE, rng.randf() * 0.25))
			z += 0.85
		x += 0.85

## a round glass roof along Z over a rectangle
func dome(r: Rect2, h0: float, h1: float) -> void:
	var c := r.get_center()
	var w2 := r.size.x * 0.5
	var steps := 8
	var ribs := maxi(3, int(r.size.y / 4.0))
	for i in steps:
		var a := PI * i / steps
		var a2 := PI * (i + 1) / steps
		var p0 := Vector2(-cos(a) * w2, h0 + sin(a) * (h1 - h0))
		var p1 := Vector2(-cos(a2) * w2, h0 + sin(a2) * (h1 - h0))
		var m := (p0 + p1) * 0.5
		var ang := (p1 - p0).angle()
		kit.box_t(Transform3D(Basis(Vector3.BACK, ang), Vector3(c.x + m.x, m.y, c.y)), Vector3(p0.distance_to(p1), 0.05, r.size.y), Color(0.65, 0.88, 0.9, 0.2), false, "glass")
		for j in ribs + 1:
			var z := r.position.y + r.size.y * j / ribs
			kit.beam(Vector3(c.x + p0.x, p0.y, z), Vector3(c.x + p1.x, p1.y, z), 0.12, WHITE)
		kit.beam(Vector3(c.x + p0.x, p0.y, r.position.y), Vector3(c.x + p0.x, p0.y, r.end.y), 0.08, WHITE)

## glass walls with a doorway in front (and one behind), for greenhouses
func glass_room(r: Rect2, h: float, door := 1.6, back := false) -> void:
	var c := r.get_center().x
	var g := Color(0.65, 0.88, 0.9, 0.2)
	for z: float in [r.end.y, r.position.y]:
		if z == r.end.y or back:
			kit.wall_x(r.position.x, r.end.x, z, h, g, [[c - door, c + door, 2.8]], 0.08, 0.0, "glass")
		else:
			kit.wall_x(r.position.x, r.end.x, z, h, g, [], 0.08, 0.0, "glass")
	for x: float in [r.position.x, r.end.x]:
		kit.wall_z(r.position.y, r.end.y, x, h, g, [], 0.08, 0.0, "glass")
		var z2 := r.position.y
		while z2 < r.end.y + 0.1:
			kit.beam(Vector3(x, 0, z2), Vector3(x, h, z2), 0.12, WHITE)
			z2 += r.size.y / maxf(1.0, floorf(r.size.y / 4.0))
	kit.inside.append(AABB(Vector3(r.position.x, -0.5, r.position.y), Vector3(r.size.x, h + 0.5, r.size.y)))

# ================================================================== the auction house
func _auction() -> void:
	yard()
	pylon()
	var gate := street()
	var rows := 9 if has("hall") else 5
	var deep := 21.0 + rows * 2.0
	var z0 := -hd + 6.0
	var z1 := z0 + deep
	var h := 7.4
	shell(Rect2(-20, z0, 40, deep), h, {"f": [[-1.8, 1.8, 3.0]]}, Color(0.36, 0.23, 0.16))
	doors(0, z1, 3.6, 2.9)
	board(Vector3(0, h + 1.5, z1 + 0.6), 28.0, 1.5)
	for c4 in 4:
		kit.cyl(Vector3(-9.0 + c4 * 6.0, 0, z1 + 2.6), Vector3(-9.0 + c4 * 6.0, h, z1 + 2.6), 0.42, WHITE, "matte", 14, true)
	kit.box(Vector3(-11, h, z1), Vector3(11, h + 0.5, z1 + 3.4), wall.darkened(0.08))
	var inn := chain(gate, [Vector3(0, 0.05, z1 + 6.0), Vector3(0, FY, z1 - 2.4)])
	# the stage: a turning floor with the car that is sold next
	kit.cyl(Vector3(0, FY, z0 + 6.6), Vector3(0, FY + 0.3, z0 + 6.6), 4.4, Color(0.12, 0.12, 0.14), "gloss", 32)
	kit.cyl(Vector3(0, FY + 0.05, z0 + 6.6), Vector3(0, FY + 0.18, z0 + 6.6), 4.48, light, "glow", 32)
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(0, FY + 0.15, z0 + 6.6)), Vector3(6.4, 0.3, 6.4))
	var lot := Auction.next_lot()
	if not lot.is_empty():
		cars.append({"key": "lot%d" % int(lot["n"]), "pos": Vector3(0, FY + 0.3, z0 + 6.6), "yaw": 0.7, "far": false, "turn": true, "rec": {"model": lot["model"], "color": lot["color"]}})
	kit.box(Vector3(-9.5, 4.0, z0 + 0.16), Vector3(9.5, 6.6, z0 + 0.24), DARK, false)
	live(Vector3(0, 5.7, z0 + 0.28), 0.62, Color(1.0, 0.86, 0.45), 18.0, Auction.board_line.bind(0))
	live(Vector3(0, 4.7, z0 + 0.28), 0.46, WHITE, 18.0, Auction.board_line.bind(1))
	for sx: float in [-6.0, 6.0]:
		kit.lamp(Vector3(sx * 0.7, 6.2, z0 + 9.0), 11.0, 1.9, light)
	kit.lamp(Vector3(0, 6.2, z1 - 8.0), 17.0, 1.2, light)
	# the rostrum
	kit.box(Vector3(6.6, FY, z0 + 8.6), Vector3(8.6, FY + 0.3, z0 + 10.6), WOOD.darkened(0.3))
	kit.box(Vector3(6.9, FY + 0.3, z0 + 10.0), Vector3(8.3, FY + 1.4, z0 + 10.4), WOOD)
	man(Vector3(7.6, FY + 0.3, z0 + 9.4), PI, "talk", "auct")
	man(Vector3(-7.4, FY, z0 + 9.6), PI, "idle", "guard")
	act("auc", Vector3(0, FY, z0 + 12.8), 3.0, "Участвовать в торгах", func() -> void: AuctionPanel.open(GameWorld.instance))
	# seats on both sides of the way
	var red := Color(0.5, 0.09, 0.13)
	var last := inn
	var front := z0 + 14.6
	for r in range(rows - 1, -1, -1):
		var z := front + r * 2.0
		last = chain(last, [Vector3(0, FY, z + 0.95)])
		for sd: float in [-1.0, 1.0]:
			chairs(z, 2.4 if sd > 0.0 else -10.8, 10.8 if sd > 0.0 else -2.4, red)
			for k in 2:
				spot(Vector3(sd * (2.4 + 1.2 * ((r * 3 + k * 4 + (2 if sd > 0.0 else 0)) % 8)), FY, z), 0.0, "sit", last, "bid", 40.0)
	kit.paint(Rect2(-1.5, z0 + 11.6, 3.0, z1 - z0 - 12.0), FY + 0.01, Color(0.5, 0.08, 0.12))
	var fr := chain(last, [Vector3(0, FY, z0 + 12.6)])
	spot(Vector3(-2.6, FY, z0 + 12.4), 0.0, "phone", fr, "look", 12.0)
	spot(Vector3(2.8, FY, z0 + 12.6), 0.0, "talk", fr, "look", 12.0)
	counter(-7.6, -4.0, z1 - 3.0)
	man(Vector3(-5.8, FY, z1 - 3.9), PI, "idle", "cash")
	office(Vector3(-5.8, FY, z1 - 1.7))
	if has("cafe"):
		cafe_corner(Vector3(8.0, FY, z1 - 4.6), inn)
	if has("vip"):
		for sd2: float in [-1.0, 1.0]:
			var a0 := minf(sd2 * 13.4, sd2 * 19.7)
			kit.box(Vector3(a0, FY, z0 + 12.0), Vector3(a0 + 6.3, FY + 0.5, z0 + 23.0), Color(0.16, 0.14, 0.18))
			kit.pane(Vector3(sd2 * 13.45 - 0.03, FY + 0.5, z0 + 12.0), Vector3(sd2 * 13.45 + 0.03, FY + 1.4, z0 + 21.0), Color(0.7, 0.8, 0.9, 0.25))
			kit.box(Vector3(sd2 * 13.0 - 0.4, FY, z0 + 21.4), Vector3(sd2 * 13.0 + 0.4, FY + 0.25, z0 + 22.8), Color(0.16, 0.14, 0.18))
			for k2 in 3:
				sofa(Vector3(sd2 * 17.2, FY + 0.5, z0 + 13.8 + k2 * 3.0), 0.0, Color(0.72, 0.58, 0.3))
			kit.text("VIP", Vector3(sd2 * 19.8, 3.4, z0 + 17.0), 0.7, Color(1.0, 0.82, 0.35), -sd2 * PI * 0.5, 50.0, true)
	if has("expert"):
		kit.box(Vector3(-19.6, FY, z0 + 1.0), Vector3(-12.4, FY + 0.12, z0 + 6.0), Color(0.75, 0.6, 0.1), false)
		for sx2: float in [-19.2, -12.8]:
			kit.box(Vector3(sx2 - 0.2, FY, z0 + 3.2), Vector3(sx2 + 0.2, 3.2, z0 + 3.7), acc)
		man(Vector3(-15.2, FY, z0 + 7.0), 0.0, "work", "expert")
		desk(Vector3(-11.0, FY, z0 + 2.6), 0.0, "expert")
		kit.text("ОЦЕНКА", Vector3(-15.8, 3.7, z0 + 0.22), 0.5, WHITE, 0.0, 50.0, true)
	if has("online"):
		for k3 in 3:
			desk(Vector3(12.4 + k3 * 2.4, FY, z0 + 2.4), 0.0, "admin", Color(0.4, 0.95, 0.6))
		kit.text("ТОРГИ В СЕТИ", Vector3(14.8, 3.2, z0 + 0.22), 0.5, WHITE, 0.0, 50.0, true)
	if has("yard"):
		var list := Auction.lots()
		kit.paint(Rect2(-hw + 3.0, z1 + 4.0, 22.0, 20.0), 0.052, ASPHALT)
		var vn := chain(gate, [Vector3(-10.0, 0.05, z1 + 14.0)])
		link(vn, gate + 3)
		for k4 in 4:
			var q := Vector3(-hw + 7.5 + (k4 % 2) * 10.0, 0.05, z1 + 9.0 + (k4 / 2) * 9.0)
			kit.paint(Rect2(q.x - 2.8, q.z - 2.9, 5.6, 5.8), 0.055, Color(0.32, 0.33, 0.35))
			if k4 + 1 < list.size():
				var l2: Dictionary = list[k4 + 1]
				cars.append({"key": "y%d" % int(l2["n"]), "pos": q, "yaw": PI * 0.5 + 0.4, "far": true, "rec": {"model": l2["model"], "color": l2["color"]}})
				kit.text("Лот %d" % int(l2["n"]), q + Vector3(0, 2.3, 0), 0.5, Color(1.0, 0.86, 0.4), 0.0, 50.0, true)
			spot(q + Vector3(4.4, 0, 0.6), PI * 0.5, ["idle", "talk"][k4 % 2], vn, "look", 14.0)
	trees(23.0, hw - 2.0, -hd + 3.0, z1)
	trees(-hw + 2.0, -23.0, -hd + 3.0, z1)
	parked(16.0, z1 + 5.0, int((hd - 6.0 - z1 - 5.0) / 3.0), PI * 0.5)

# ================================================================== the research centre
func _lab() -> void:
	yard()
	pylon()
	var gate := street()
	var z0 := -hd + 6.0
	var z1 := z0 + 27.0
	var h := 5.0
	var glass := z1 - 9.0
	shell(Rect2(-25.2, z0, 50.4, 27), h, {"f": [[-1.8, 1.8, 2.9]]}, Color(0.8, 0.83, 0.86))
	block(-25.2, 25.2, z0, z0 + 18.0, h + 0.35, 2, 3.6)
	kit.box(Vector3(-25.4, h + 7.5, z0 - 0.2), Vector3(25.4, h + 7.9, z0 + 18.2), acc)
	doors(0, z1, 3.6, 2.8)
	board(Vector3(0, h + 9.4, z0 + 18.3), 30.0, 1.7)
	var inn := chain(gate, [Vector3(0, 0.05, z1 + 5.0), Vector3(0, FY, z1 - 2.2)])
	counter(-14.0, -10.0, z1 - 3.4)
	man(Vector3(-12.0, FY, z1 - 4.3), PI, "idle", "admin")
	office(Vector3(-12.0, FY, z1 - 2.0))
	act("works", Vector3(6.0, FY, z1 - 3.0), 2.2, "Проекты исследований", func() -> void: GameWorld.instance.hud.open_phone("firm", "works_" + id))
	kit.box(Vector3(4.4, FY, z1 - 4.4), Vector3(7.6, FY + 0.9, z1 - 4.0), WHITE)
	live(Vector3(6.0, 2.1, z1 - 4.2), 0.42, Color(0.5, 0.95, 1.0), 7.0, Works.board_line.bind(id))
	kit.lamp(Vector3(-10, 4.3, z1 - 5.0), 13.0, 1.3, light)
	kit.lamp(Vector3(10, 4.3, z1 - 5.0), 13.0, 1.3, light)
	var names := {"engine": "МОТОРЫ", "aero": "АЭРОТРУБА", "tyre": "ШИНЫ", "battery": "БАТАРЕИ", "mat": "МАТЕРИАЛЫ", "robot": "РОБОТЫ"}
	var holes := []
	var hall := -1
	var i := 0
	for part: String in ["engine", "aero", "tyre", "battery", "mat", "robot"]:
		var cx := -21.0 + i * 8.4
		var open := has(part)
		if open:
			holes.append([cx - 1.4, cx + 1.4, 2.7])
		if i > 0:
			kit.wall_z(z0 + 0.2, glass, cx - 4.2, h, wall.lightened(0.3), [], 0.2)
		kit.text(names[part], Vector3(cx, 3.3, glass + 0.2), 0.5, acc.lerp(WHITE, 0.3) if open else Color(0.5, 0.52, 0.56), 0.0, 60.0, open)
		var c := chain(inn if hall < 0 else hall, [Vector3(cx, FY, glass + 2.4)])
		if hall >= 0 and i == 3:
			link(c, inn)
		hall = c
		if open:
			var inside := chain(c, [Vector3(cx, FY, glass - 2.2)])
			spot(Vector3(cx - 1.4, FY, glass - 2.6), 0.0, ["idle", "talk", "phone"][i % 3], inside, "lab", 14.0)
			_bench(part, Vector3(cx, FY, z0 + 8.6))
			kit.lamp(Vector3(cx, 4.4, z0 + 9.0), 9.0, 1.3, Color(0.85, 0.95, 1.0))
		i += 1
	kit.wall_x(-25.0, 25.0, glass, h, Color(0.6, 0.82, 0.92, 0.22), holes, 0.1, 0.0, "glass")
	trees(28.0, hw - 1.5, -hd + 3.0, hd - 4.0)
	trees(-hw + 1.5, -28.0, -hd + 3.0, hd - 4.0)
	parked(-16.0, z1 + 5.0, int((hd - 6.0 - z1 - 5.0) / 3.0), PI * 0.5)

## what is tested in a laboratory; q: the middle of its floor
func _bench(part: String, q: Vector3) -> void:
	match part:
		"engine":
			kit.box(q + Vector3(-1.6, 0, -1.4), q + Vector3(1.6, 0.5, 1.4), Color(0.2, 0.22, 0.26))
			kit.box(q + Vector3(-0.7, 0.5, -1.0), q + Vector3(0.7, 1.3, 1.0), Color(0.45, 0.47, 0.5), true, "metal")
			for k in 4:
				for sd: float in [-1.0, 1.0]:
					kit.beam(q + Vector3(sd * 0.4, 1.2, -0.75 + k * 0.5), q + Vector3(sd * 0.95, 1.75, -0.75 + k * 0.5), 0.3, acc)
					kit.beam(q + Vector3(sd * 0.8, 0.9, -0.75 + k * 0.5), q + Vector3(sd * 1.4, 0.65, -0.75 + k * 0.5), 0.1, Color(0.7, 0.35, 0.15))
			kit.glow(q + Vector3(-0.3, 1.32, -0.9), q + Vector3(0.3, 1.36, 0.9), Color(1.0, 0.45, 0.15))
			kit.cyl(q + Vector3(0, 0.95, -1.1), q + Vector3(0, 0.95, -3.4), 0.2, STEEL, "metal", 10)
			kit.box(q + Vector3(-1.0, 0, -5.6), q + Vector3(1.0, 1.7, -3.4), acc.darkened(0.3))
			desk(q + Vector3(2.6, 0, 3.2), 0.0, "sci", Color(1.0, 0.6, 0.2))
		"aero":
			for k2 in 5:
				var z := -5.6 + k2 * 2.5
				for a in 12:
					var u := TAU * a / 12.0
					var v := TAU * (a + 1) / 12.0
					kit.beam(q + Vector3(cos(u) * 2.6, 2.5 + sin(u) * 2.3, z), q + Vector3(cos(v) * 2.6, 2.5 + sin(v) * 2.3, z), 0.16, acc)
			kit.box(q + Vector3(-1.5, 0.0, -5.6), q + Vector3(1.5, 0.35, 4.4), STEEL)
			var fan := Node3D.new()
			fan.position = q + Vector3(0, 2.5, -6.2)
			kit.root.add_child(fan)
			var fb := MeshBuilder.new()
			fb.col = Color(0.85, 0.87, 0.9)
			for k3 in 5:
				fb.add_box_t(Transform3D(Basis(Vector3.BACK, TAU * k3 / 5.0), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, 0.5), Vector3(0, 1.15, 0)), Vector3(0.5, 2.2, 0.06))
			kit.part(fb, Vector3.ZERO, "matte", fan)
			info["spin"] = [{"node": fan, "v": 7.0}]
			var l := Dealers.catalogue()
			cars.append({"key": "aero", "pos": q + Vector3(0, 0.35, 0), "yaw": 0.0, "far": false, "rec": {"model": l[(hash(id) + Game.day) % l.size()], "color": "d9dde3"}})
			man(q + Vector3(3.2, 0, 4.4), PI * 0.5, "idle", "sci")
		"tyre":
			kit.cyl(q + Vector3(-1.2, 1.3, -2.0), q + Vector3(1.2, 1.3, -2.0), 1.25, STEEL, "metal", 26, true)
			for sd2: float in [-1.0, 1.0]:
				kit.box(q + Vector3(sd2 * 1.5 - 0.15, 0, -2.4), q + Vector3(sd2 * 1.5 + 0.15, 2.6, -1.6), acc)
			kit.cyl(q + Vector3(-0.15, 0.55, -0.35), q + Vector3(0.15, 0.55, -0.35), 0.42, DARK, "matte", 18)
			for k4 in 8:
				var tq := q + Vector3(-3.4 + (k4 % 4) * 0.5, 0.45 + (k4 / 4) * 1.0, 3.0)
				kit.cyl(tq, tq + Vector3(0.24, 0, 0), 0.42, DARK, "matte", 14)
			desk(q + Vector3(2.7, 0, 3.0), 0.0, "sci", Color(0.5, 1.0, 0.6))
		"battery":
			for k5 in 3:
				var bx := -2.6 + k5 * 2.6
				kit.box(q + Vector3(bx - 0.7, 0, -4.4), q + Vector3(bx + 0.7, 2.6, -3.2), Color(0.16, 0.18, 0.22))
				for y in 6:
					kit.glow(q + Vector3(bx - 0.55, 0.3 + y * 0.38, -3.2), q + Vector3(bx + 0.55, 0.42 + y * 0.38, -3.17), Color(0.3, 1.0, 0.5) if (y + k5) % 4 != 0 else Color(1.0, 0.7, 0.2))
			kit.box(q + Vector3(-1.4, 0, -0.8), q + Vector3(1.4, 0.9, 0.8), WHITE)
			kit.glow(q + Vector3(-0.9, 0.9, -0.4), q + Vector3(0.9, 1.05, 0.4), Color(0.35, 0.8, 1.0))
			desk(q + Vector3(2.6, 0, 3.4), 0.0, "sci", Color(0.4, 1.0, 0.7))
		"mat":
			kit.box(q + Vector3(-1.1, 0, -3.6), q + Vector3(1.1, 0.7, -1.8), STEEL, true, "metal")
			for sd3: float in [-1.0, 1.0]:
				kit.cyl(q + Vector3(sd3 * 0.9, 0.7, -2.7), q + Vector3(sd3 * 0.9, 3.0, -2.7), 0.12, WHITE, "metal")
			kit.box(q + Vector3(-1.2, 2.5, -3.6), q + Vector3(1.2, 3.3, -1.8), acc)
			kit.box(q + Vector3(-0.35, 1.0, -3.0), q + Vector3(0.35, 2.5, -2.4), STEEL, false, "metal")
			kit.box(q + Vector3(2.2, 0, -3.4), q + Vector3(3.8, 1.9, -1.8), Color(0.35, 0.18, 0.12))
			kit.glow(q + Vector3(2.5, 0.6, -1.8), q + Vector3(3.5, 1.4, -1.76), Color(1.0, 0.42, 0.1))
			for k6 in 6:
				kit.box(q + Vector3(-3.6 + (k6 % 3) * 0.6, 0.9, 2.6 + (k6 / 3) * 0.5), q + Vector3(-3.2 + (k6 % 3) * 0.6, 1.0, 3.0 + (k6 / 3) * 0.5), Color.from_hsv(k6 * 0.13, 0.4, 0.8), false, "gloss")
			kit.box(q + Vector3(-3.8, 0, 2.4), q + Vector3(-1.8, 0.9, 3.8), WHITE)
			man(q + Vector3(0.0, 0, -0.6), 0.0, "work", "sci")
		"robot":
			kit.cyl(q + Vector3(0, 0, -1.6), q + Vector3(0, 0.6, -1.6), 0.7, DARK, "matte", 16, true)
			kit.beam(q + Vector3(0, 0.6, -1.6), q + Vector3(0.7, 2.2, -1.2), 0.34, Color(1.0, 0.55, 0.1), "gloss")
			kit.beam(q + Vector3(0.7, 2.2, -1.2), q + Vector3(-0.7, 2.6, 0.4), 0.26, Color(1.0, 0.55, 0.1), "gloss")
			kit.beam(q + Vector3(-0.7, 2.6, 0.4), q + Vector3(-0.9, 1.7, 0.9), 0.16, STEEL)
			for k7 in 2:
				var rq := q + Vector3(-2.4 + k7 * 4.8, 0, 2.6)
				kit.box(rq + Vector3(-0.28, 0.7, -0.18), rq + Vector3(0.28, 1.35, 0.18), WHITE, true, "gloss")
				kit.ball(rq + Vector3(0, 1.58, 0), Vector3(0.2, 0.2, 0.2), WHITE, "gloss")
				kit.glow(rq + Vector3(-0.13, 1.55, 0.17), rq + Vector3(0.13, 1.62, 0.21), Color(0.3, 0.8, 1.0))
				for sx: float in [-0.15, 0.15]:
					kit.box(rq + Vector3(sx - 0.09, 0, -0.1), rq + Vector3(sx + 0.09, 0.7, 0.1), DARK, false)
					kit.box(rq + Vector3(sx * 2.6 - 0.07, 0.65, -0.08), rq + Vector3(sx * 2.6 + 0.07, 1.3, 0.08), STEEL, false)
			man(q + Vector3(2.0, 0, 0.0), PI * 0.5, "work", "sci")

# ================================================================== the workshop
func _workshop() -> void:
	yard(Color(0.42, 0.42, 0.43))
	pylon()
	var gate := street()
	var z0 := -hd + 8.0
	var z1 := z0 + 20.0
	var h := 5.4
	var bays := 1 + clampi(n("lift"), 1, 3)
	var holes := [[8.4, 11.6, 2.7]]
	for i in 4:
		var bx := -17.2 + i * 6.4
		holes.append([bx - 2.3, bx + 2.3, 3.7])
	shell(Rect2(-21, z0, 42, 20), h, {"f": holes}, Color(0.45, 0.46, 0.47), true, false)
	doors(10.0, z1)
	board(Vector3(0, h + 1.5, z1 + 0.6), 28.0, 1.5)
	kit.wall_z(z0, z1, 5.4, h, wall.lightened(0.2), [[z1 - 6.0, z1 - 3.4, 2.6]])
	kit.paint(Rect2(-22, z1, 44, 12.0), 0.052, ASPHALT)
	var inn := chain(gate, [Vector3(10.0, 0.05, z1 + 6.0), Vector3(10.0, FY, z1 - 2.4)])
	var shop := chain(inn, [Vector3(4.0, FY, z1 - 4.7)])
	for i2 in 4:
		var x := -17.2 + i2 * 6.4
		kit.text("БОКС %d" % (i2 + 1), Vector3(x, 4.3, z1 + 0.2), 0.5, WHITE, 0.0, 70.0, true)
		if i2 == 0:
			# free for the player's car
			kit.glow(Vector3(x - 1.6, FY + 0.005, z0 + 5.0), Vector3(x - 1.45, FY + 0.02, z1 - 4.0), light)
			kit.glow(Vector3(x + 1.45, FY + 0.005, z0 + 5.0), Vector3(x + 1.6, FY + 0.02, z1 - 4.0), light)
			kit.box_t(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(x, 0.03, z1 + 0.55)), Vector3(4.4, 0.1, 1.3), Color(0.35, 0.35, 0.37), true)
			continue
		if i2 >= bays:
			kit.box(Vector3(x - 2.3, 0, z1 - 0.1), Vector3(x + 2.3, 3.7, z1 + 0.1), Color(0.6, 0.62, 0.65), true, "metal")
			for y in 8:
				kit.box(Vector3(x - 2.3, 0.3 + y * 0.45, z1 + 0.1), Vector3(x + 2.3, 0.34 + y * 0.45, z1 + 0.13), Color(0.4, 0.42, 0.45), false)
			continue
		var cz := z0 + 8.0
		for sx: float in [-1.75, 1.75]:
			kit.box(Vector3(x + sx - 0.2, FY, cz - 0.3), Vector3(x + sx + 0.2, 3.5, cz + 0.3), acc)
			kit.box(Vector3(x + sx * 0.3 - 0.1, 1.72, cz - 0.2), Vector3(x + sx, 1.84, cz + 0.2), STEEL, false)
		var l := Dealers.catalogue()
		cars.append({"key": "b%d" % i2, "pos": Vector3(x, 1.5, cz), "yaw": PI, "far": false, "rec": {"model": l[(hash(id) + Game.day * 7 + i2 * 31) % l.size()], "color": Color.from_hsv(rng.randf(), 0.6, 0.8).to_html(false)}})
		man(Vector3(x, FY, cz + 0.4), 0.0, "hands_up", "mech")
		var bn := chain(shop, [Vector3(x, FY, z1 - 4.7)])
		spot(Vector3(x + 1.2, FY, z1 - 4.6), 0.0, ["idle", "talk"][i2 % 2], bn, "fix", 18.0)
	kit.lamp(Vector3(-13, 4.8, z0 + 10.0), 12.0, 1.4, WHITE)
	kit.lamp(Vector3(-2, 4.8, z0 + 10.0), 12.0, 1.4, WHITE)
	kit.box(Vector3(-20.6, FY, z0 + 0.3), Vector3(4.8, 1.0, z0 + 1.1), Color(0.7, 0.12, 0.12))
	for k in 14:
		kit.box(Vector3(-20.0 + k * 1.75, 1.0, z0 + 0.4), Vector3(-19.2 + k * 1.75, 1.25 + 0.2 * (k % 3), z0 + 0.9), [STEEL, DARK, acc][k % 3], false)
	var nm := String(b["name"])
	act("svc", Vector3(-17.2, FY, z0 + 9.0), 5.0, func() -> String: return "Обслужить машину: ремонт, тюнинг, покраска" if GameWorld.instance.player.vehicle != null else "", func() -> void:
		if GameWorld.instance.player.vehicle != null:
			GameWorld.instance.interactions._tuning_menu({"name": nm, "off": 0.55 - Works.boost("fix") if own else 1.0}))
	# the front office
	counter(12.0, 16.0, z0 + 8.0)
	man(Vector3(14.0, FY, z0 + 7.1), PI, "idle", "cash")
	spot(Vector3(13.2, FY, z0 + 9.6), 0.0, "talk", inn, "desk", 9.0)
	office(Vector3(15.0, FY, z0 + 9.6))
	sofa(Vector3(19.0, FY, z1 - 5.0), PI * 0.5, acc)
	spot(Vector3(18.8, FY, z1 - 5.0), PI * 0.5, "sit", inn, "rest", 30.0)
	kit.plant(Vector3(20.0, FY, z1 - 1.2), true)
	kit.lamp(Vector3(13, 4.6, z0 + 12.0), 11.0, 1.2, light)
	if has("tune"):
		for k2 in 10:
			var rq := Vector3(6.4 + (k2 % 5) * 1.1, 1.0 + (k2 / 5) * 1.15, z0 + 0.5)
			kit.cyl(rq, rq + Vector3(0, 0, 0.22), 0.46, DARK, "matte", 18)
			kit.cyl(rq + Vector3(0, 0, 0.2), rq + Vector3(0, 0, 0.26), 0.33, [STEEL, Color(0.85, 0.65, 0.2), Color(0.75, 0.15, 0.12)][k2 % 3], "metal", 10)
		kit.text("ТЮНИНГ", Vector3(8.6, 3.4, z0 + 0.3), 0.6, Color(1.0, 0.5, 0.2), 0.0, 60.0, true)
		man(Vector3(8.4, FY, z0 + 1.9), 0.0, "work", "mech")
	if has("paint"):
		var r := Rect2(-36, z0, 14.6, 14)
		shell(r, 4.6, {"f": [[-31.2, -26.2, 3.6]]}, Color(0.85, 0.86, 0.88), true, false)
		kit.text("ПОКРАСКА", Vector3(-28.7, 4.1, z0 + 14.2), 0.5, WHITE, 0.0, 70.0, true)
		for sx2: float in [-33.0, -24.4]:
			for z in 3:
				kit.glow(Vector3(sx2 - 0.1, 0.6, z0 + 2.0 + z * 3.6), Vector3(sx2 + 0.1, 3.4, z0 + 2.3 + z * 3.6), WHITE)
		cars.append({"key": "paint", "pos": Vector3(-28.7, FY, z0 + 6.0), "yaw": PI, "far": false, "rec": {"model": "mirado", "color": Color.from_hsv(float(Game.day % 12) / 12.0, 0.8, 0.8).to_html(false)}})
		man(Vector3(-31.4, FY, z0 + 6.0), -PI * 0.5, "work", "mech")
		kit.lamp(Vector3(-28.7, 4.0, z0 + 7.0), 10.0, 1.8, WHITE)
	if has("wash"):
		var wr := Rect2(24.0, z0, 8.0, 18.0)
		shell(wr, 4.6, {"f": [[25.6, 30.4, 3.7]], "b": [[25.6, 30.4, 3.7]]}, Color(0.4, 0.5, 0.56), true, false)
		kit.text("МОЙКА", Vector3(28.0, 4.15, z0 + 18.2), 0.5, WHITE, 0.0, 70.0, true)
		for z2 in 3:
			for sx3: float in [24.8, 31.2]:
				kit.cyl(Vector3(sx3, FY, z0 + 4.0 + z2 * 4.6), Vector3(sx3, 3.0, z0 + 4.0 + z2 * 4.6), 0.55, [Color(0.15, 0.4, 0.95), Color(0.95, 0.25, 0.25), Color(0.95, 0.8, 0.2)][z2], "matte", 14)
		act("wash", Vector3(28.0, FY, z0 + 9.0), 4.5, func() -> String: return "Помыть машину" if GameWorld.instance.player.vehicle != null else "", func() -> void:
			var v := GameWorld.instance.player.vehicle
			if v == null:
				return
			GameWorld.instance.hud.notify("Машина сияет!", 2.0)
			Audio.play("splash", -8.0)
			for mi in [v.body_mi, v.lod_mi]:
				if mi != null:
					mi.set_instance_shader_parameter("dirt", 0.0))
	if has("detail"):
		kit.box(Vector3(-36, 3.2, z1 + 14.0), Vector3(-24, 3.4, z1 + 24.0), acc)
		for sx4: float in [-35.6, -24.4]:
			for sz: float in [z1 + 14.4, z1 + 23.6]:
				kit.cyl(Vector3(sx4, 0, sz), Vector3(sx4, 3.2, sz), 0.1, STEEL, "metal", 8, true)
		cars.append({"key": "det", "pos": Vector3(-30, 0.05, z1 + 19.0), "yaw": 0.4, "far": true, "rec": {"model": Dealers.catalogue()[(hash(id) + Game.day * 3) % Dealers.catalogue().size()], "color": "101216"}})
		man(Vector3(-27.6, 0.05, z1 + 18.6), PI * 0.5, "work", "mech")
		kit.text("ДЕТЕЙЛИНГ", Vector3(-30, 3.7, z1 + 24.05), 0.6, WHITE, 0.0, 70.0, true)
	if has("tow"):
		cars.append({"key": "tow", "pos": Vector3(30.0, 0.05, z1 + 16.0), "yaw": PI * 0.75, "far": true, "rec": {"model": "tow", "color": "f2a516"}})
		man(Vector3(26.0, 0.05, z1 + 14.0), PI, "idle", "mech")
	parked(-14.0, z1 + 13.0, clampi(int((hd - 6.0 - z1 - 13.0) / 3.0), 0, 5), PI * 0.5)
	trees(-hw + 1.5, -38.5, -hd + 3.0, hd - 4.0)
	trees(34.5, hw - 1.5, -hd + 3.0, z1)

# ================================================================== the oceanarium
func _aqua() -> void:
	yard()
	pylon()
	var gate := street()
	var z0 := -hd + 4.0
	var z1 := z0 + 40.0
	var zm := z1 - 12.0
	var h := 7.0
	shell(Rect2(-26, z0, 52, 40), h, {"f": [[-1.8, 1.8, 2.9]]}, DEEP)
	doors(0, z1, 3.6, 2.8)
	board(Vector3(0, h + 1.6, z1 + 0.6), 30.0, 1.6)
	for k in 9:
		kit.box_t(Transform3D(Basis(Vector3.BACK, 0.3 * sin(k * 1.3)), Vector3(-24 + k * 6.0, h + 0.7, z1 + 0.4)), Vector3(6.3, 0.35, 0.5), Color(0.2, 0.6, 0.85))
	kit.wall_x(-26, 26, zm, h, DEEP.lightened(0.08), [[-2.3, 2.3, 3.4], [-17.0, -13.0, 3.0], [13.0, 17.0, 3.0]], 0.3)
	var inn := chain(gate, [Vector3(0, 0.05, z1 + 5.0), Vector3(0, FY, z1 - 2.6)])
	var lob := chain(inn, [Vector3(0, FY, zm + 2.6)])
	counter(5.0, 9.0, z1 - 4.4)
	man(Vector3(7.0, FY, z1 - 5.3), PI, "idle", "cash")
	spot(Vector3(6.4, FY, z1 - 2.9), 0.0, "talk", inn, "desk", 7.0)
	office(Vector3(8.0, FY, z1 - 2.9))
	kit.lamp(Vector3(0, 6.0, z1 - 6.0), 18.0, 1.1, Color(0.6, 0.85, 1.0))
	kit.text("ОКЕАН", Vector3(0, 4.6, zm + 0.2), 1.0, Color(0.6, 0.9, 1.0), 0.0, 60.0, true)
	var warm := ["ff8a1e", "ffd23f", "2f9bff", "f04e6e", "f7f7f7", "35d0ba"]
	var left := chain(lob, [Vector3(-15.0, FY, zm + 2.6), Vector3(-15.0, FY, zm - 3.0), Vector3(-15.0, FY, z0 + 6.0)])
	var right := chain(lob, [Vector3(15.0, FY, zm + 2.6), Vector3(15.0, FY, zm - 3.0), Vector3(15.0, FY, z0 + 6.0)])
	link(left - 2, lob)
	# the left gallery: warm seas
	var ld := 7.0 if has("reef") else 3.2
	tank(Vector3(-25.7, FY, z0 + 0.6), Vector3(-25.7 + ld, 5.4, zm - 0.6), 90 if has("reef") else 30, 0.42, warm)
	for k2 in 4:
		spot(Vector3(-25.7 + ld + 1.6, FY, z0 + 4.0 + k2 * 5.6), PI * 0.5, ["idle", "phone", "talk"][k2 % 3], left if k2 < 2 else left - 1, "fish", 16.0)
	kit.lamp(Vector3(-17, 5.6, z0 + 8.0), 13.0, 1.0, Color(0.35, 0.75, 1.0))
	kit.lamp(Vector3(-17, 5.6, zm - 7.0), 13.0, 1.0, Color(0.35, 0.75, 1.0))
	# the right gallery
	if has("jelly"):
		for k3 in 3:
			var q := Vector3(20.6, FY, z0 + 5.0 + k3 * 8.6)
			kit.cyl(q, q + Vector3(0, 0.6, 0), 2.7, DARK, "matte", 24, true)
			kit.cyl(q + Vector3(0, 0.6, 0), q + Vector3(0, 5.2, 0), 2.5, Color(0.3, 0.2, 0.75, 0.25), "glass", 24)
			kit.cyl(q + Vector3(0, 5.2, 0), q + Vector3(0, 5.6, 0), 2.7, DARK, "matte", 24)
			if kit.col != null:
				kit.col.add_box(kit.xf * Transform3D(Basis(), q + Vector3(0, 2.6, 0)), Vector3(4.2, 5.2, 4.2))
			swim(q + Vector3(0, 3.0, 0), Vector3(1.6, 1.7, 1.6), 9, 0.6, [["e58cff", "8c9bff"], ["7fe7ff", "b0a0ff"], ["ff9ad5", "ffd0f0"]][k3], 3)
			kit.lamp(q + Vector3(-1.0, 4.4, 0), 8.0, 1.3, [Color(0.8, 0.4, 1.0), Color(0.3, 0.8, 1.0), Color(1.0, 0.45, 0.8)][k3])
			spot(q + Vector3(-4.2, 0, 0.8), -PI * 0.5, "idle", right if k3 < 2 else right - 1, "fish", 15.0)
	else:
		tank(Vector3(22.5, FY, z0 + 0.6), Vector3(25.7, 5.0, zm - 0.6), 26, 0.36, ["cfd8dc", "7fa7c9", "f2c14e"])
		for k4 in 3:
			spot(Vector3(20.6, FY, z0 + 5.0 + k4 * 7.0), -PI * 0.5, "idle", right if k4 < 2 else right - 1, "fish", 15.0)
		kit.lamp(Vector3(17, 5.6, z0 + 14.0), 15.0, 1.0, Color(0.35, 0.75, 1.0))
	# the middle: a glass tunnel through the sharks' water, or one round tank
	if has("tunnel"):
		var tun := chain(lob, [Vector3(0, FY, zm - 3.0), Vector3(0, FY, z0 + 13.0), Vector3(0, FY, z0 + 4.4)])
		for sd: float in [-1.0, 1.0]:
			var x0 := minf(sd * 2.4, sd * 9.0)
			kit.box(Vector3(x0, FY, z0 + 0.4), Vector3(x0 + 6.6, FY + 0.4, zm - 0.3), Color(0.78, 0.7, 0.5), false)
			kit.pane(Vector3(sd * 9.0 - 0.06, FY, z0 + 0.4), Vector3(sd * 9.0 + 0.06, 6.6, zm - 0.3), Color(0.08, 0.4, 0.65, 0.35))
			if kit.col != null:
				kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(sd * 2.45, 1.6, (z0 + zm) * 0.5)), Vector3(0.2, 3.2, zm - z0 - 0.8))
			for k5 in 9:
				var rq := Vector3(sd * rng.randf_range(3.4, 8.2), FY + 0.4, rng.randf_range(z0 + 2.0, zm - 2.0))
				kit.ball(rq, Vector3(0.9, 0.6, 0.8) * rng.randf_range(0.6, 1.3), Color(0.35, 0.36, 0.4))
				for j in 4:
					kit.beam(rq, rq + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(1.0, 2.6), rng.randf_range(-0.5, 0.5)), 0.1, Color(0.1, 0.45, 0.3), "matte")
		var arc := 9
		for a in arc:
			var u := PI * a / arc
			var v := PI * (a + 1) / arc
			var p0 := Vector2(-cos(u) * 2.4, 1.3 + sin(u) * 2.0)
			var p1 := Vector2(-cos(v) * 2.4, 1.3 + sin(v) * 2.0)
			var m := (p0 + p1) * 0.5
			kit.box_t(Transform3D(Basis(Vector3.BACK, (p1 - p0).angle()), Vector3(m.x, m.y, (z0 + zm) * 0.5)), Vector3(p0.distance_to(p1), 0.06, zm - z0 - 0.8), Color(0.2, 0.6, 0.85, 0.22), false, "glass")
			for z in 7:
				kit.beam(Vector3(p0.x, p0.y, z0 + 0.6 + z * (zm - z0 - 1.2) / 6.0), Vector3(p1.x, p1.y, z0 + 0.6 + z * (zm - z0 - 1.2) / 6.0), 0.1, STEEL)
		swim(Vector3(0, 4.9, (z0 + zm) * 0.5), Vector3(7.2, 1.0, (zm - z0) * 0.5 - 2.0), 5, 3.4, ["7b8a99", "5f6f80", "8d9aa6"])
		for sd2: float in [-1.0, 1.0]:
			swim(Vector3(sd2 * 5.8, 2.6, (z0 + zm) * 0.5), Vector3(2.4, 1.7, (zm - z0) * 0.5 - 1.6), 34, 0.5, ["9fd0ff", "e8eef5", "f5c94c"])
		for k6 in 5:
			spot(Vector3(-1.2 + 2.4 * (k6 % 2), FY, z0 + 4.0 + k6 * 4.6), -PI * 0.5 if k6 % 2 == 1 else PI * 0.5, ["idle", "phone", "talk"][k6 % 3], tun if k6 < 2 else tun - 1, "fish", 18.0)
		for z3 in 3:
			kit.lamp(Vector3(0, 6.2, z0 + 5.0 + z3 * 9.0), 11.0, 1.3, Color(0.25, 0.65, 1.0))
	else:
		var c := Vector3(0, FY, (z0 + zm) * 0.5)
		kit.cyl(c, c + Vector3(0, 0.6, 0), 4.6, DARK, "matte", 30, true)
		kit.cyl(c + Vector3(0, 0.6, 0), c + Vector3(0, 5.0, 0), 4.3, Color(0.1, 0.5, 0.75, 0.3), "glass", 30)
		kit.cyl(c + Vector3(0, 5.0, 0), c + Vector3(0, 5.5, 0), 4.6, DARK, "matte", 30)
		if kit.col != null:
			kit.col.add_box(kit.xf * Transform3D(Basis(), c + Vector3(0, 2.6, 0)), Vector3(7.2, 5.2, 7.2))
		swim(c + Vector3(0, 2.8, 0), Vector3(3.2, 1.7, 3.2), 40, 0.5, warm)
		var cn := chain(lob, [Vector3(0, FY, zm - 2.6)])
		spot(Vector3(-1.4, FY, zm - 3.4), 0.0, "idle", cn, "fish", 15.0)
		spot(Vector3(1.6, FY, zm - 3.2), 0.0, "phone", cn, "fish", 15.0)
		kit.lamp(c + Vector3(0, 5.6, 5.0), 12.0, 1.2, Color(0.35, 0.75, 1.0))
	if has("cafe"):
		cafe_corner(Vector3(-21.0, FY, z1 - 7.0), inn, -1.0)
	if has("gift"):
		_shelf(Vector3(20.0, FY, z1 - 6.0), 5.0, 5, true)
		man(Vector3(22.4, FY, z1 - 6.0), PI * 0.5, "idle", "seller")
		spot(Vector3(18.4, FY, z1 - 6.0), -PI * 0.5, "idle", inn, "shop", 9.0)
	if has("dolphin"):
		_dolphins(Rect2(12.0, z1 + 11.0, minf(hw - 5.0, 40.0) - 12.0, clampf(hd - 9.0 - z1 - 11.0, 16.0, 26.0)), gate)
	else:
		parked(16.0, z1 + 8.0, int((hd - 6.0 - z1 - 8.0) / 3.0), PI * 0.5)
	act("feed", Vector3(-25.7 + ld + 1.4, FY, z0 + 12.0), 2.2, "Покормить рыб", func() -> void: FirmBuild.treat(0, 5.0, "Рыбы сплылись со всех сторон!", "", 2.0))
	trees(-hw + 2.0, -29.0, -hd + 3.0, hd - 4.0)
	trees(29.0, hw - 2.0, -hd + 3.0, z1 + 2.0)

## the pool of the dolphins in the open air, with stands
func _dolphins(r: Rect2, gate: int) -> void:
	var wat := Rect2(r.position.x + 6.0, r.position.y, r.size.x - 6.0, r.size.y)
	var c := wat.get_center()
	kit.box(Vector3(wat.position.x, 0, wat.position.y), Vector3(wat.end.x, 0.3, wat.end.y), Color(0.3, 0.7, 0.85), false)
	for e: Array in [[wat.position.x, wat.position.y, wat.end.x, wat.position.y + 0.3], [wat.position.x, wat.end.y - 0.3, wat.end.x, wat.end.y], [wat.position.x, wat.position.y, wat.position.x + 0.3, wat.end.y], [wat.end.x - 0.3, wat.position.y, wat.end.x, wat.end.y]]:
		kit.pane(Vector3(e[0], 0, e[1]), Vector3(e[2], 2.2, e[3]), Color(0.4, 0.75, 0.9, 0.3))
	kit.box(Vector3(wat.position.x + 0.3, 1.86, wat.position.y + 0.3), Vector3(wat.end.x - 0.3, 1.9, wat.end.y - 0.3), WATER, false, "glass")
	swim(Vector3(c.x, 1.9, c.y), Vector3(wat.size.x * 0.4, 2.6, wat.size.y * 0.4), 4, 1.9, ["8fa3b5", "7d93a8"], 1)
	kit.box(Vector3(wat.end.x, 0, c.y - 1.6), Vector3(wat.end.x + 2.4, 2.0, c.y + 1.6), Color(0.9, 0.9, 0.88))
	man(Vector3(wat.end.x + 1.0, 2.0, c.y), PI * 0.5, "hands_up", "zoo")
	var at := chain(gate, [Vector3(r.position.x - 3.0, 0.05, c.y)])
	for k in 3:
		var x := r.position.x + 3.6 - k * 1.3
		kit.box(Vector3(x - 0.5, 0, r.position.y + 1.0), Vector3(x + 0.5, 0.4 + k * 0.4, r.end.y - 1.0), [acc, WHITE, acc][k], false)
		for j in 3:
			spot(Vector3(x, 0.4 + k * 0.4 - 0.42, r.position.y + 2.4 + j * (r.size.y - 5.0) / 2.0), -PI * 0.5, "sit", at, "show", 35.0)
	act("dolphin", Vector3(r.position.x + 4.6, 0.05, c.y), 2.4, "Погладить дельфина", func() -> void: FirmBuild.treat(0, 25.0, "Дельфин подставил нос и засмеялся", "", 2.0))

# ================================================================== the botanical garden
func _garden() -> void:
	yard()
	pylon()
	var gate := street()
	var a := chain(gate, [Vector3(0, 0.05, hd - 12.0), Vector3(0, 0.05, 15.0)])
	var ring := [a]
	for q: Vector3 in [Vector3(-12, 0.05, 10), Vector3(-16, 0.05, 0), Vector3(-12, 0.05, -11), Vector3(0, 0.05, -15), Vector3(12, 0.05, -11), Vector3(16, 0.05, 0), Vector3(12, 0.05, 10)]:
		ring.append(chain(ring.back(), [q]))
	link(ring.back(), a)
	# the gate with the till
	kit.box(Vector3(-9.0, 0, hd - 8.5), Vector3(-3.4, 3.2, hd - 5.0), wall)
	kit.box(Vector3(-9.3, 3.2, hd - 8.8), Vector3(-3.0, 3.5, hd - 4.6), acc)
	kit.glow(Vector3(-7.6, 1.2, hd - 5.0), Vector3(-4.6, 2.3, hd - 4.95), light)
	for sx: float in [-3.2, 3.2]:
		kit.cyl(Vector3(sx, 0, hd - 6.0), Vector3(sx, 4.4, hd - 6.0), 0.18, Color(0.16, 0.3, 0.18), "metal", 10, true)
	for k in 10:
		var u := PI * k / 10.0
		var v := PI * (k + 1) / 10.0
		kit.beam(Vector3(-cos(u) * 3.2, 4.4 + sin(u) * 1.6, hd - 6.0), Vector3(-cos(v) * 3.2, 4.4 + sin(v) * 1.6, hd - 6.0), 0.2, Color(0.16, 0.3, 0.18))
		kit.ball(Vector3(-cos(u) * 3.2, 4.5 + sin(u) * 1.6, hd - 6.0), Vector3(0.5, 0.4, 0.4), Color(0.2, 0.46, 0.2))
		kit.ball(Vector3(-cos(u) * 3.2, 4.7 + sin(u) * 1.6, hd - 5.7), Vector3(0.18, 0.18, 0.18), Color(FLOWERS[k % 6]))
	kit.text(String(b["name"]), Vector3(0, 5.0, hd - 5.7), 0.8, WHITE, 0.0, 160.0, true, 6.0)
	man(Vector3(-4.4, 0.05, hd - 4.0), PI, "idle", "cash")
	office(Vector3(-2.4, 0.05, hd - 9.6))
	# the middle: a pond with a bridge, or a fountain in flowers
	if has("lake"):
		kit.cyl(Vector3(0, 0.0, 0), Vector3(0, 0.085, 0), 11.0, Color(0.72, 0.68, 0.6), "matte", 40)
		kit.cyl(Vector3(0, 0.0, 0), Vector3(0, 0.1, 0), 10.2, Color(0.1, 0.42, 0.46), "gloss", 40)
		for k2 in 14:
			var g := rng.randf() * TAU
			var rr := rng.randf_range(3.0, 9.2)
			kit.cyl(Vector3(cos(g) * rr, 0.1, sin(g) * rr), Vector3(cos(g) * rr, 0.125, sin(g) * rr), 0.5, Color(0.22, 0.5, 0.24), "matte", 9)
			if k2 % 2 == 0:
				kit.ball(Vector3(cos(g) * rr, 0.2, sin(g) * rr), Vector3(0.2, 0.14, 0.2), Color(0.98, 0.7, 0.85))
		for k3 in 9:
			var t := (k3 + 0.5) / 9.0
			kit.box_t(Transform3D(Basis(Vector3.RIGHT, 0.18 * cos(t * PI)), Vector3(0, 0.1 + sin(t * PI) * 1.25, 11.2 - t * 22.4)), Vector3(2.6, 0.16, 2.62), WOOD, true)
			for sx2: float in [-1.25, 1.25]:
				kit.beam(Vector3(sx2, 0.2 + sin(t * PI) * 1.25, 11.2 - t * 22.4), Vector3(sx2, 1.1 + sin(t * PI) * 1.25, 11.2 - t * 22.4), 0.09, Color(0.7, 0.14, 0.1), "matte")
	else:
		kit.cyl(Vector3.ZERO, Vector3(0, 0.5, 0), 4.4, Color(0.75, 0.73, 0.68), "matte", 30, true)
		kit.cyl(Vector3(0, 0.5, 0), Vector3(0, 0.52, 0), 4.0, Color(0.15, 0.55, 0.65), "gloss", 30)
		kit.cyl(Vector3(0, 0.5, 0), Vector3(0, 2.2, 0), 0.4, Color(0.75, 0.73, 0.68), "matte", 14)
		kit.cyl(Vector3(0, 2.2, 0), Vector3(0, 2.4, 0), 1.5, Color(0.75, 0.73, 0.68), "matte", 20)
		kit.moving.append({"spray": Vector3(0, 2.4, 0)})
		for k4 in 8:
			var g2 := TAU * k4 / 8.0 + 0.39
			kit.cyl(Vector3(cos(g2) * 7.4, 0, sin(g2) * 7.4), Vector3(cos(g2) * 7.4, 0.25, sin(g2) * 7.4), 1.3, Color(0.3, 0.22, 0.15), "matte", 14)
			for j in 7:
				var g3 := TAU * j / 7.0
				kit.ball(Vector3(cos(g2) * 7.4 + cos(g3) * 0.8, 0.45, sin(g2) * 7.4 + sin(g3) * 0.8), Vector3(0.3, 0.26, 0.3), Color(FLOWERS[k4 % 6]))
	for k5 in 6:
		var ang := TAU * k5 / 6.0 + 0.5
		var bq := Vector3(cos(ang) * 18.6, 0.05, sin(ang) * 14.0)
		kit.box_t(Transform3D(Basis(Vector3.UP, -ang + PI * 0.5), bq + Vector3(0, 0.45, 0)), Vector3(1.9, 0.08, 0.5), WOOD)
		kit.box_t(Transform3D(Basis(Vector3.UP, -ang + PI * 0.5), bq + Vector3(0, 0.2, 0)), Vector3(1.5, 0.36, 0.3), STEEL)
		spot(bq, atan2(cos(ang), sin(ang)), "sit", ring[(2 if k5 in [2, 3] else (6 if k5 in [0, 5] else (0 if k5 == 1 else 4)))], "garden", 30.0)
	# the big greenhouse behind
	if has("palm"):
		var r := Rect2(-14, -hd + 4.0, 28, 24)
		kit.flat(r, 0.1, Color(0.6, 0.56, 0.48), "matte", 0.4)
		glass_room(r, 5.0)
		dome(r, 5.0, 11.0)
		var g4 := chain(ring[4], [Vector3(0, 0.1, r.end.y + 1.6), Vector3(0, 0.12, r.end.y - 4.0), Vector3(0, 0.12, r.position.y + 5.0)])
		for sd: float in [-1.0, 1.0]:
			kit.box(Vector3(minf(sd * 3.0, sd * 13.4), 0.1, r.position.y + 0.8), Vector3(maxf(sd * 3.0, sd * 13.4), 0.45, r.end.y - 0.8), Color(0.28, 0.2, 0.14))
			for k6 in 5:
				prop("palm", Vector3(sd * (5.2 + 3.2 * (k6 % 3)), 0.4, r.position.y + 3.2 + k6 * 4.2), 0.72, false)
				for j2 in 3:
					kit.ball(Vector3(sd * rng.randf_range(3.8, 12.6), 0.75, r.position.y + 2.0 + k6 * 4.4 + j2), Vector3(0.7, 0.5, 0.7), Color(0.14, 0.4 + 0.1 * j2, 0.18))
					kit.ball(Vector3(sd * rng.randf_range(3.6, 6.0), 1.0, r.position.y + 2.0 + k6 * 4.4 + j2), Vector3(0.2, 0.2, 0.2), Color(FLOWERS[(k6 + j2) % 6]))
			spot(Vector3(sd * 1.6, 0.12, r.position.y + 8.0), -sd * PI * 0.5, "phone", g4, "garden", 16.0)
			spot(Vector3(sd * 1.7, 0.12, r.end.y - 5.0), -sd * PI * 0.5, "idle", g4 - 1, "garden", 16.0)
		man(Vector3(0.0, 0.12, r.position.y + 2.4), PI, "work", "garden")
		kit.lamp(Vector3(0, 6.0, r.get_center().y), 18.0, 1.4, light)
		kit.text("ТРОПИКИ", Vector3(0, 3.4, r.end.y + 0.12), 0.7, Color(0.1, 0.35, 0.15), 0.0, 90.0)
	if has("cactus"):
		var r2 := Rect2(-40, -hd + 8.0, 18, 16)
		kit.flat(r2, 0.1, Color(0.85, 0.72, 0.5), "matte", 0.4)
		glass_room(r2, 4.0)
		dome(r2, 4.0, 8.0)
		var c2 := chain(ring[3], [Vector3(-31, 0.05, r2.end.y + 2.6), Vector3(-31, 0.12, r2.end.y - 3.6)])
		for k7 in 16:
			var cq := Vector3(rng.randf_range(-38.6, -33.6) if k7 % 2 == 0 else rng.randf_range(-28.4, -23.4), 0.1, r2.position.y + 1.2 + (k7 / 2) * 1.8)
			var ch := rng.randf_range(0.8, 2.6)
			kit.cyl(cq, cq + Vector3(0, ch, 0), 0.22, Color(0.24, 0.45, 0.26), "matte", 9, true)
			kit.ball(cq + Vector3(0, ch, 0), Vector3(0.22, 0.2, 0.22), Color(0.24, 0.45, 0.26))
			if ch > 1.6:
				kit.beam(cq + Vector3(0, ch * 0.5, 0), cq + Vector3(0.55, ch * 0.55, 0), 0.2, Color(0.24, 0.45, 0.26), "matte")
				kit.beam(cq + Vector3(0.55, ch * 0.5, 0), cq + Vector3(0.55, ch * 0.85, 0), 0.2, Color(0.24, 0.45, 0.26), "matte")
			else:
				kit.ball(cq + Vector3(0, ch + 0.18, 0), Vector3(0.12, 0.1, 0.12), Color(1.0, 0.35, 0.55))
		spot(Vector3(-31.6, 0.12, r2.position.y + 6.0), PI * 0.5, "idle", c2, "garden", 14.0)
		spot(Vector3(-30.2, 0.12, r2.position.y + 9.0), -PI * 0.5, "talk", c2, "garden", 14.0)
		kit.text("ПУСТЫНЯ", Vector3(-31, 3.3, r2.end.y + 0.12), 0.6, Color(0.5, 0.3, 0.1), 0.0, 90.0)
	if has("butterfly"):
		var r3 := Rect2(22, -hd + 8.0, 18, 16)
		kit.flat(r3, 0.1, Color(0.4, 0.5, 0.34), "matte", 0.4)
		glass_room(r3, 4.0)
		dome(r3, 4.0, 8.0)
		var c3 := chain(ring[5], [Vector3(31, 0.05, r3.end.y + 2.6), Vector3(31, 0.12, r3.end.y - 3.6)])
		for sd3: float in [-1.0, 1.0]:
			flowers(Rect2(31 + (2.4 if sd3 > 0 else -8.2), r3.position.y + 1.2, 5.8, 13.4), Color(FLOWERS[0 if sd3 > 0 else 3]))
		swim(Vector3(31, 2.6, r3.get_center().y), Vector3(7.6, 1.6, 6.6), 60, 0.19, ["ff9f1c", "2ec4ff", "f72585", "fee440", "ffffff"], 2)
		spot(Vector3(30.2, 0.12, r3.position.y + 5.0), PI * 0.5, "phone", c3, "garden", 16.0)
		spot(Vector3(31.6, 0.12, r3.position.y + 9.0), -PI * 0.5, "idle", c3, "garden", 16.0)
		kit.text("БАБОЧКИ", Vector3(31, 3.3, r3.end.y + 0.12), 0.6, Color(0.55, 0.12, 0.4), 0.0, 90.0)
	if has("rose"):
		var rn := chain(ring[1], [Vector3(-22, 0.05, 17), Vector3(-32, 0.05, 17)])
		for k8 in 3:
			for j3 in 2:
				flowers(Rect2(-42 + k8 * 7.4, 19.5 if j3 == 1 else 6.0, 6.0, 8.0), Color(FLOWERS[(k8 + j3 * 3) % 6]))
		spot(Vector3(-28, 0.05, 18.4), PI, "idle", rn, "garden", 14.0)
		spot(Vector3(-36, 0.05, 15.4), 0.0, "phone", rn, "garden", 14.0)
		man(Vector3(-25.0, 0.05, 15.0), 0.0, "work", "garden")
	if has("japan"):
		var jn := chain(ring[7], [Vector3(20.0, 0.05, 17), Vector3(30, 0.05, 17)])
		kit.paint(Rect2(24, 4.0, 19, 10.5), 0.068, Color(0.86, 0.85, 0.8))
		for k9 in 9:
			kit.paint(Rect2(24.4, 4.6 + k9 * 1.1, 18.2, 0.08), 0.072, Color(0.7, 0.69, 0.64))
		for s: Array in [[28.0, 8.0, 1.0], [35.0, 6.6, 1.4], [39.0, 11.4, 0.8]]:
			kit.ball(Vector3(s[0], 0.2, s[1]), Vector3(1.2, 0.9, 1.0) * float(s[2]), Color(0.42, 0.42, 0.42))
		for sx3: float in [18.4, 23.2]:
			kit.cyl(Vector3(20.0, 0, 17.0 + (sx3 - 20.8) * 1.0), Vector3(20.0, 3.6, 17.0 + (sx3 - 20.8) * 1.0), 0.2, Color(0.78, 0.13, 0.1), "matte", 12, true)
		kit.box(Vector3(19.7, 3.5, 13.6), Vector3(20.3, 3.8, 20.6), Color(0.78, 0.13, 0.1), false)
		kit.box(Vector3(19.8, 2.8, 14.2), Vector3(20.2, 3.0, 20.0), Color(0.78, 0.13, 0.1), false)
		for q4: Vector3 in [Vector3(26, 0, 23), Vector3(34, 0, 25), Vector3(41, 0, 21)]:
			kit.beam(q4, q4 + Vector3(0.4, 2.4, 0), 0.3, Color(0.3, 0.2, 0.16), "matte")
			for j4 in 9:
				kit.ball(q4 + Vector3(rng.randf_range(-1.6, 2.2), rng.randf_range(2.3, 3.7), rng.randf_range(-1.6, 1.6)), Vector3(0.9, 0.6, 0.9), Color(1.0, 0.72, 0.82).lerp(WHITE, rng.randf() * 0.4))
		spot(Vector3(30, 0.05, 15.6), 0.0, "idle", jn, "garden", 16.0)
		spot(Vector3(33, 0.05, 18.4), PI, "phone", jn, "garden", 16.0)
	if has("cafe"):
		var zf := hd - 9.0
		kit.box(Vector3(14, 0, zf - 8.0), Vector3(34, 0.14, zf + 2.0), WOOD)
		var cn := chain(gate, [Vector3(12.0, 0.1, zf - 2.0)])
		for k10 in 3:
			table(Vector3(18.0 + k10 * 4.4, 0.14, zf - 1.0), cn)
			IsleBuild._umbrella(kit, Vector3(18.0 + k10 * 4.4, 0.14, zf - 1.0), acc if k10 % 2 == 0 else WHITE)
		counter(19.0, 27.0, zf - 5.4, 0.14)
		man(Vector3(23.0, 0.14, zf - 6.3), PI, "idle", "barman")
		act("cafe", Vector3(23.0, 0.14, zf - 4.0), 2.0, "Травяной чай и пирог" + ("" if own else " — $11"), func() -> void: FirmBuild.treat(0 if own else 11, 22.0, "Пахнет мятой и яблоками", "eat", 2.5))
	act("rest", Vector3(0, 0.05, 17.0), 2.4, "Подышать у воды", func() -> void: FirmBuild.treat(0, 12.0, "Тихо, поют птицы", "", 3.0))
	trees(-hw + 1.5, -43.5, -hd + 3.0, hd - 4.0, false)
	trees(43.5, hw - 1.5, -hd + 3.0, hd - 4.0, false)
	trees(-42.0, -14.0, hd - 20.0, hd - 11.0, false)

# ================================================================== the university
func _uni() -> void:
	yard()
	pylon()
	var gate := street()
	var z0 := -hd + 6.0
	var z1 := z0 + 22.0
	var h := 6.0
	shell(Rect2(-21, z0, 42, 22), h, {"f": [[-1.8, 1.8, 3.2]]}, Color(0.62, 0.5, 0.36), false)
	block(-21, 21, z0, z0 + 16.0, h, 2, 3.8)
	kit.box(Vector3(-21, h, z0 + 16.0), Vector3(21, h + 0.4, z1), wall.darkened(0.1))
	doors(0, z1, 3.6, 3.0)
	for k in 6:
		var x := -12.5 + k * 5.0
		kit.cyl(Vector3(x, 0.5, z1 + 3.4), Vector3(x, h + 0.4, z1 + 3.4), 0.5, WHITE, "matte", 16, true)
	kit.box(Vector3(-14.4, h + 0.4, z1), Vector3(14.4, h + 1.1, z1 + 4.4), WHITE)
	for k2 in 6:
		kit.box(Vector3(-13.6 + k2 * 2.2, h + 1.1 + k2 * 0.42, z1 + 3.2), Vector3(13.6 - k2 * 2.2, h + 1.52 + k2 * 0.42, z1 + 4.2), WHITE, false)
	for k3 in 3:
		kit.box(Vector3(-14.4, 0, z1 + 4.4 + (2 - k3) * 0.45), Vector3(14.4, 0.12 * (k3 + 1), z1 + 4.85 + (2 - k3) * 0.45), Color(0.8, 0.79, 0.76))
	kit.box(Vector3(-14.4, 0, z1 + 0.1), Vector3(14.4, 0.42, z1 + 4.4), Color(0.8, 0.79, 0.76))
	kit.box(Vector3(-14.4, 0, z1 + 0.1), Vector3(14.4, FY, z1 + 0.2), Color(0.8, 0.79, 0.76))
	board(Vector3(0, h + 0.75, z1 + 4.6), 24.0, 0.8)
	# the clock tower
	kit.box(Vector3(-2.6, h + 7.6, z0 + 4.0), Vector3(2.6, h + 17.0, z0 + 9.2), wall)
	kit.box(Vector3(-3.0, h + 17.0, z0 + 3.6), Vector3(3.0, h + 17.6, z0 + 9.6), acc)
	kit.cyl(Vector3(0, h + 14.4, z0 + 9.2), Vector3(0, h + 14.4, z0 + 9.36), 1.7, Color(1.0, 0.96, 0.82), "glow", 28)
	kit.beam(Vector3(0, h + 14.4, z0 + 9.42), Vector3(0.0, h + 15.6, z0 + 9.42), 0.12, DARK, "matte")
	kit.beam(Vector3(0, h + 14.4, z0 + 9.42), Vector3(0.8, h + 14.1, z0 + 9.42), 0.14, DARK, "matte")
	var inn := chain(gate, [Vector3(0, 0.05, z1 + 14.0), Vector3(0, 0.05, z1 + 7.0), Vector3(0, 0.42, z1 + 3.6), Vector3(0, 0.42, z1 + 1.0), Vector3(0, FY, z1 - 1.6)])
	var hall := chain(inn, [Vector3(0, FY, z0 + 12.0)])
	counter(-3.0, 3.0, z0 + 5.0)
	man(Vector3(0, FY, z0 + 4.1), PI, "idle", "admin")
	office(Vector3(-1.2, FY, z0 + 6.4))
	act("course", Vector3(2.4, FY, z0 + 7.6), 1.8, "Записаться на курс", func() -> void: GameWorld.instance.hud.open_phone("firm", "courses_" + id))
	kit.box(Vector3(-20.9, h - 0.16, z0 + 0.1), Vector3(20.9, h - 0.11, z1 - 0.2), Color(0.9, 0.9, 0.88), false)
	kit.lamp(Vector3(0, 5.2, z0 + 11.0), 13.0, 1.3, light)
	kit.wall_z(z0, z1, -7.0, h, wall.lightened(0.25), [[z1 - 6.0, z1 - 3.4, 2.8]])
	kit.wall_z(z0, z1, 7.0, h, wall.lightened(0.25), [[z1 - 6.0, z1 - 3.4, 2.8]])
	# a lecture hall on the right: a board, rows of desks
	var lec := chain(inn, [Vector3(5.0, FY, z1 - 4.7), Vector3(9.4, FY, z1 - 4.7)])
	kit.box(Vector3(9.5, 1.2, z0 + 0.2), Vector3(18.5, 3.6, z0 + 0.32), Color(0.1, 0.24, 0.18), false)
	kit.text("E = mc²    F = ma", Vector3(14.0, 2.6, z0 + 0.36), 0.6, Color(0.92, 0.95, 0.92), 0.0, 40.0, true)
	man(Vector3(12.0, FY, z0 + 1.8), PI, "talk", "prof")
	for r in 4:
		var z := z0 + 5.4 + r * 2.6
		kit.box(Vector3(10.6, FY + 0.7, z - 0.7), Vector3(20.0, FY + 0.76, z - 0.25), WOOD, false)
		chairs(z, 11.2, 19.8, acc.darkened(0.25))
		for k4 in 3:
			spot(Vector3(11.2 + 1.2 * ((k4 * 3 + r) % 8), FY, z), 0.0, "sit", lec, "study", 60.0)
	kit.lamp(Vector3(14, 5.0, z0 + 9.0), 12.0, 1.3, WHITE)
	# the left side: a library or a common room
	var lib := chain(inn, [Vector3(-5.0, FY, z1 - 4.7), Vector3(-9.0, FY, z1 - 4.7), Vector3(-9.0, FY, z0 + 7.0)])
	if has("lib"):
		for k5 in 4:
			_shelf(Vector3(-12.0 - k5 * 2.5, FY, z0 + 6.0), 9.0, k5 + 11)
		kit.text("БИБЛИОТЕКА", Vector3(-6.8, 3.6, z1 - 4.7), 0.5, WHITE, PI * 0.5, 50.0, true)
		man(Vector3(-18.0, FY, z1 - 3.0), PI * 0.5, "idle", "admin")
		spot(Vector3(-9.8, FY, z0 + 5.0), PI * 0.5, "idle", lib, "study", 20.0)
	else:
		sofa(Vector3(-19.0, FY, z0 + 8.0), -PI * 0.5, acc)
	for k6 in 2:
		table(Vector3(-12.6 - k6 * 4.4, FY, z1 - 5.0), lib - 1)
	kit.lamp(Vector3(-14, 5.0, z0 + 11.0), 12.0, 1.2, light)
	# the faculties: houses round the lawn
	var sign_ := {"eng": "ИНЖЕНЕРНЫЙ", "med": "МЕДИЦИНСКИЙ", "econ": "ЭКОНОМИЧЕСКИЙ", "it": "ИНФОРМАТИКИ", "air": "АВИАЦИОННЫЙ", "dorm": "ОБЩЕЖИТИЕ"}
	var hues := {"eng": Color(0.85, 0.5, 0.15), "med": Color(0.8, 0.15, 0.2), "econ": Color(0.15, 0.5, 0.3), "it": Color(0.2, 0.4, 0.9), "air": Color(0.3, 0.65, 0.85), "dorm": Color(0.55, 0.4, 0.7)}
	var i := 0
	for f: String in ["eng", "med", "econ", "it", "air", "dorm"]:
		var sd := -1.0 if i % 2 == 0 else 1.0
		var fz := z0 + 2.0 + (i / 2) * 25.0
		var keep := acc
		if has(f):
			acc = hues[f]
			var x0 := minf(sd * 27.0, sd * 42.0)
			block(x0, x0 + 15.0, fz, fz + 18.0, 0.0, 3 if f != "dorm" else 4, 3.5)
			kit.box(Vector3(x0 - 0.2, (3 if f != "dorm" else 4) * 3.5, fz - 0.2), Vector3(x0 + 15.2, (3 if f != "dorm" else 4) * 3.5 + 0.4, fz + 18.2), acc)
			kit.text(sign_[f], Vector3(x0 + 7.5, 4.0, fz + 18.2), 0.95, acc.lerp(WHITE, 0.2), 0.0, 140.0, true, 13.0)
			kit.box(Vector3(x0 + 6.3, 0, fz + 18.0), Vector3(x0 + 8.7, 2.6, fz + 18.12), DARK, false, "gloss")
			var fn := chain(gate + 3 if fz > z1 else gate + 4, [Vector3(sd * 23.6, 0.05, clampf(fz + 21.0, z1 + 9.0, hd - 5.0))])
			spot(Vector3(sd * 24.6, 0.05, clampf(fz + 21.0, z1 + 9.0, hd - 5.0)), sd * -PI * 0.5, ["talk", "idle", "phone"][i % 3], fn, "study", 15.0)
			acc = keep
		i += 1
	for sd2: float in [-1.0, 1.0]:
		for k7 in 2:
			var bq := Vector3(sd2 * 9.0, 0.05, z1 + 12.0 + k7 * 8.0)
			kit.box(bq + Vector3(-0.25, 0, -1.0), bq + Vector3(0.25, 0.45, 1.0), WOOD, false)
			var bn := chain(gate + 3, [Vector3(sd2 * 5.4, 0.05, bq.z)])
			spot(bq, sd2 * PI * 0.5, "sit", bn, "study", 26.0)
			prop("tree", Vector3(sd2 * 14.0, 0, z1 + 12.0 + k7 * 6.0), 0.95)
	if has("sport"):
		kit.paint(Rect2(-22, hd - 21.0, 15.0, 12.0), 0.07, Color(0.7, 0.32, 0.2))
		kit.paint(Rect2(-14.55, hd - 21.0, 0.1, 12.0), 0.074, WHITE)
		for sx: float in [-21.6, -7.4]:
			kit.beam(Vector3(sx, 0, hd - 15.0), Vector3(sx, 3.4, hd - 15.0), 0.14, STEEL)
			kit.box(Vector3(sx - 0.05, 2.7, hd - 15.9), Vector3(sx + 0.05, 3.7, hd - 14.1), WHITE, false)

# ================================================================== the film studio
func _film() -> void:
	yard(Color(0.4, 0.4, 0.41))
	pylon()
	var gate := street()
	var z0 := -hd + 5.0
	var z1 := z0 + 26.0
	trees(-hw + 1.5, -46.0 if has("city") else -34.0, -hd + 3.0, hd - 3.0)
	trees(-34.0, -10.0, hd - 14.0, hd - 3.0)
	trees(47.0 if n("stage") > 1 else 30.0, hw - 1.5, -hd + 3.0, hd - 26.0)
	for k0 in 3:
		cars.append({"key": "lorry%d" % k0, "pos": Vector3(28.0 + k0 * 5.0, 0.05, z1 + 12.0), "yaw": 0.0, "far": true, "rec": {"model": ["courier", "bus", "courier"][k0], "color": ["f1f1ee", "30343c", "c9ccd2"][k0]}})
	var h := 9.0
	# the gate and the walk of fame
	for sx: float in [-6.0, 6.0]:
		kit.box(Vector3(sx - 0.7, 0, hd - 6.7), Vector3(sx + 0.7, 7.0, hd - 5.3), wall)
	kit.box(Vector3(-7.4, 7.0, hd - 6.9), Vector3(7.4, 8.8, hd - 5.1), acc)
	kit.text(String(b["name"]), Vector3(0, 7.9, hd - 5.05), 1.1, WHITE, 0.0, 220.0, true, 13.6)
	kit.paint(Rect2(-2.4, z1 + 3.0, 4.8, hd - 8.0 - z1 - 3.0), 0.056, Color(0.16, 0.16, 0.18))
	var hits: Array = Works.best_titles(b)
	for k in 6:
		var zz := z1 + 6.0 + k * 3.0
		if zz < hd - 9.0:
			for j in 5:
				kit.box_t(Transform3D(Basis(Vector3.UP, TAU * j / 5.0), Vector3(0, 0.062, zz)) * Transform3D(Basis(), Vector3(0, 0, -0.42)), Vector3(0.26, 0.012, 0.84), Color(0.95, 0.72, 0.3))
			if k < hits.size():
				var t := kit.text(String(hits[k]), Vector3(0, 0.08, zz + 1.1), 0.3, Color(0.95, 0.8, 0.45), 0.0, 16.0, false, 4.2)
				t.rotation.x = -PI * 0.5
	var way := chain(gate, [Vector3(0, 0.05, z1 + 9.0), Vector3(0, 0.05, z1 + 4.0)])
	# pavilion 1 is open: a set, a camera on rails, light, people at work
	shell(Rect2(-31, z0, 28, 26), h, {"f": [[-20.0, -14.0, 4.6]]}, Color(0.23, 0.23, 0.25), true, false)
	kit.text("ПАВИЛЬОН 1", Vector3(-17, 6.6, z1 + 0.2), 1.5, WHITE, 0.0, 200.0, true)
	var st := chain(way, [Vector3(-17, 0.05, z1 + 4.0), Vector3(-17, FY, z1 - 2.0), Vector3(-17, FY, z1 - 7.0)])
	var sz := z0 + 1.2
	kit.box(Vector3(-27, FY, sz), Vector3(-9, 4.6, sz + 0.2), Color(0.62, 0.42, 0.36))
	kit.box(Vector3(-27, FY, sz), Vector3(-26.8, 4.6, sz + 7.0), Color(0.66, 0.46, 0.4))
	kit.glow(Vector3(-24.6, 1.6, sz + 0.2), Vector3(-21.8, 3.6, sz + 0.24), Color(0.95, 0.7, 0.5))
	kit.box(Vector3(-23.3, 1.6, sz + 0.22), Vector3(-23.1, 3.6, sz + 0.3), WHITE, false)
	sofa(Vector3(-17.4, FY, sz + 1.7), PI, Color(0.2, 0.35, 0.5))
	kit.box(Vector3(-18.2, FY, sz + 3.2), Vector3(-16.6, FY + 0.45, sz + 4.0), WOOD)
	kit.plant(Vector3(-13.8, FY, sz + 1.2), true)
	kit.paint(Rect2(-21, sz + 1.0, 8, 4.6), FY + 0.012, Color(0.6, 0.15, 0.18))
	man(Vector3(-18.6, FY, sz + 4.8), 0.6, "talk", "actor")
	man(Vector3(-15.8, FY, sz + 4.6), -PI * 0.75, "talk", "actor")
	for sx2: float in [-22.0, -12.6]:
		kit.beam(Vector3(sx2, FY, sz + 8.0), Vector3(sx2, 3.4, sz + 8.0), 0.08, STEEL)
		kit.box_t(Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(sx2, 3.6, sz + 7.9)), Vector3(1.0, 0.8, 0.5), DARK)
		kit.box_t(Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(sx2, 3.55, sz + 7.63)), Vector3(0.9, 0.7, 0.03), WHITE, false, "glow")
	kit.lamp(Vector3(-17.4, 5.0, sz + 6.0), 12.0, 2.4, Color(1.0, 0.93, 0.8))
	for x: float in [-19.8, -18.8]:
		kit.box(Vector3(x - 0.05, FY, sz + 9.2), Vector3(x + 5.0 - 0.05, FY + 0.05, sz + 9.3) if x < -19.0 else Vector3(x + 4.0, FY + 0.05, sz + 9.3), STEEL, false)
	kit.box(Vector3(-17.9, FY, sz + 9.0), Vector3(-16.9, FY + 0.9, sz + 10.0), DARK)
	kit.box(Vector3(-17.65, FY + 0.9, sz + 8.7), Vector3(-17.15, FY + 1.6, sz + 10.0), Color(0.18, 0.18, 0.2), false, "metal")
	kit.cyl(Vector3(-17.4, FY + 1.25, sz + 8.7), Vector3(-17.4, FY + 1.25, sz + 8.3), 0.2, DARK, "gloss", 14)
	man(Vector3(-17.4, FY, sz + 10.6), 0.0, "work", "oper")
	man(Vector3(-14.6, FY, sz + 10.4), 0.4, "idle", "host")
	for k2 in 3:
		spot(Vector3(-21.0 + k2 * 3.0, FY, z1 - 7.6), 0.0, ["idle", "phone", "talk"][k2], st, "film", 18.0)
	act("extra", Vector3(-12.6, FY, z1 - 6.0), 2.2, "Сняться в эпизоде", func() -> void: Works.play_a_part(id))
	act("works", Vector3(-24.5, FY, z1 - 4.0), 2.2, "Снять фильм", func() -> void: GameWorld.instance.hud.open_phone("firm", "works_" + id))
	live(Vector3(-24.5, 2.5, z1 - 2.2), 0.4, Color(1.0, 0.85, 0.5), 9.0, Works.board_line.bind(id), PI)
	kit.box(Vector3(-29.2, 1.9, z1 - 2.12), Vector3(-19.8, 3.1, z1 - 2.02), DARK, false)
	# more pavilions
	if n("stage") > 0:
		kit.box(Vector3(3, 0, z0), Vector3(25, h, z1), wall)
		kit.box(Vector3(2.7, h, z0 - 0.3), Vector3(25.3, h + 0.35, z1 + 0.3), wall.darkened(0.2))
		kit.box(Vector3(10, 0, z1), Vector3(18, 5.4, z1 + 0.12), Color(0.4, 0.42, 0.45), false, "metal")
		kit.text("ПАВИЛЬОН 2", Vector3(14, 6.6, z1 + 0.2), 1.5, WHITE, 0.0, 200.0, true)
	if n("stage") > 1:
		kit.box(Vector3(29, 0, z0), Vector3(46, h, z1), wall)
		kit.box(Vector3(28.7, h, z0 - 0.3), Vector3(46.3, h + 0.35, z1 + 0.3), wall.darkened(0.2))
		kit.box(Vector3(33, 0, z1), Vector3(41, 5.4, z1 + 0.12), Color(0.4, 0.42, 0.45), false, "metal")
		kit.text("ПАВИЛЬОН 3", Vector3(37.5, 6.6, z1 + 0.2), 1.5, WHITE, 0.0, 200.0, true)
	if has("city"):
		# a street that is only fronts, held up from behind
		var hues := [Color(0.7, 0.3, 0.22), Color(0.85, 0.75, 0.5), Color(0.35, 0.5, 0.55), Color(0.8, 0.8, 0.78)]
		for k3 in 4:
			var zz2 := z1 + 5.0 + k3 * 7.4
			if zz2 + 7.0 > hd - 4.0:
				break
			var fh := 7.0 + 2.2 * ((k3 * 7) % 3)
			kit.box(Vector3(-40.4, 0, zz2), Vector3(-40.0, fh, zz2 + 7.2), hues[k3])
			for y in int(fh / 3.0):
				for j2 in 2:
					kit.box(Vector3(-40.0, 1.2 + y * 3.0, zz2 + 1.0 + j2 * 3.2), Vector3(-39.94, 2.8 + y * 3.0, zz2 + 2.8 + j2 * 3.2), Color(0.15, 0.2, 0.28), false, "gloss")
			kit.box(Vector3(-40.0, 3.2, zz2 + 0.4), Vector3(-38.6, 3.3, zz2 + 6.8), acc if k3 % 2 == 0 else WHITE, false)
			for z in 2:
				kit.beam(Vector3(-40.4, fh - 1.0, zz2 + 1.4 + z * 4.4), Vector3(-44.4, 0, zz2 + 1.4 + z * 4.4), 0.18, WOOD, "matte")
		var ct := chain(way, [Vector3(-17, 0.05, z1 + 9.0), Vector3(-33, 0.05, z1 + 12.0)])
		spot(Vector3(-35, 0.05, z1 + 14.0), PI * 0.5, "phone", ct, "film", 14.0)
		spot(Vector3(-34, 0.05, z1 + 18.0), PI * 0.5, "talk", ct, "film", 14.0)
	if has("fx"):
		kit.box(Vector3(8, 0, z1 + 5.0), Vector3(22, 0.12, z1 + 14.0), Color(0.12, 0.7, 0.25), false)
		kit.box(Vector3(8, 0, z1 + 4.6), Vector3(22, 5.0, z1 + 5.0), Color(0.12, 0.7, 0.25))
		cars.append({"key": "fx", "pos": Vector3(15, 0.12, z1 + 9.4), "yaw": 1.2, "far": true, "rec": {"model": Dealers.catalogue()[(hash(id) * 3) % Dealers.catalogue().size()], "color": "c01818"}})
		kit.beam(Vector3(24.6, 0, z1 + 13.0), Vector3(24.6, 3.0, z1 + 13.0), 0.4, DARK, "matte")
		kit.beam(Vector3(24.6, 3.0, z1 + 13.0), Vector3(17.0, 5.4, z1 + 11.0), 0.24, STEEL)
		kit.box(Vector3(16.6, 4.8, z1 + 10.6), Vector3(17.4, 5.4, z1 + 11.4), DARK, false)
		man(Vector3(24.0, 0.05, z1 + 11.4), 0.0, "work", "tech")
	if has("post"):
		for k4 in 3:
			desk(Vector3(-6.0 - k4 * 2.6, FY, z0 + 13.6), 0.0, "prog", Color(0.9, 0.5, 1.0))
		kit.wall_x(-13.2, -3.2, z0 + 11.8, 3.2, Color(0.3, 0.3, 0.34))
	if has("costume"):
		rack(Vector3(-27.0, FY, z1 - 8.6), ["8e1b2f", "d8b24a", "24406e", "f2ece0", "1c1c20"], 3.4)
		rack(Vector3(-27.0, FY, z1 - 10.6), ["2f6b4f", "c8742e", "6a3d8f"], 3.4)
		mannequin(Vector3(-24.4, FY, z1 - 9.8), Color(0.7, 0.1, 0.15), Color(0.9, 0.85, 0.6))
		man(Vector3(-29.4, FY, z1 - 9.6), -PI * 0.5, "work", "tailor")
	if has("premiere"):
		var pz := hd - 14.0
		screen(Vector3(hw - 6.0, 5.6, pz), Vector2(13.0, 5.6), -PI * 0.5, 160.0)
		for sz2: float in [-6.0, 6.0]:
			kit.beam(Vector3(hw - 5.7, 0, pz + sz2), Vector3(hw - 5.7, 8.4, pz + sz2), 0.4, DARK, "matte")
		var pn := chain(gate, [Vector3(0, 0.05, hd - 10.0), Vector3(14.0, 0.05, pz + 1.0)])
		for r in 3:
			for k5 in 3:
				var q := Vector3(20.0 + r * 3.4, 0.05, pz - 3.6 + k5 * 3.6)
				kit.box(q + Vector3(-0.25, 0, -1.3), q + Vector3(0.25, 0.44, 1.3), WOOD, false)
				spot(q, -PI * 0.5, "sit", pn, "film", 45.0)
		info["film"] = kit.xf * Vector3(hw - 6.0, 5.6, pz)
		var seat := kit.xf * Vector3(23.4, 0.05, pz + 0.2)
		var to: Vector3 = info["film"]
		act("film", Vector3(17.0, 0.05, pz), 3.0, "Смотреть премьеру", func() -> void: FirmSeat.watch(seat, to))
	counter(-8.6, -5.2, z1 - 3.4)
	man(Vector3(-6.9, FY, z1 - 4.3), PI, "idle", "admin")
	office(Vector3(-6.9, FY, z1 - 2.0))

# ================================================================== television
func _tv() -> void:
	yard()
	pylon()
	var gate := street()
	var z0 := -hd + 6.0
	var z1 := z0 + 27.0
	var zm := z0 + 17.0
	var h := 5.6
	shell(Rect2(-22, z0, 44, 27), h, {"f": [[-1.8, 1.8, 2.9]]}, Color(0.3, 0.31, 0.35))
	block(-22, 22, z0, zm, h + 0.35, 2, 3.6)
	kit.box(Vector3(-22.2, h + 7.5, z0 - 0.2), Vector3(22.2, h + 7.9, zm + 0.2), acc)
	doors(0, z1, 3.6, 2.8)
	board(Vector3(0, h + 9.2, zm + 0.3), 26.0, 1.6)
	# the mast
	var top := 46.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.beam(Vector3(-32 + sx * 2.4, 0, z0 + 10.0 + sz * 2.4), Vector3(-32 + sx * 0.4, top, z0 + 10.0 + sz * 0.4), 0.3, Color(0.8, 0.2, 0.16))
	for k in 9:
		var y := 3.0 + k * 4.8
		var ww := lerpf(2.4, 0.4, y / top)
		for sd: float in [-1.0, 1.0]:
			kit.beam(Vector3(-32 - ww, y, z0 + 10.0 + sd * ww), Vector3(-32 + ww, y, z0 + 10.0 + sd * ww), 0.16, WHITE)
			kit.beam(Vector3(-32 + sd * ww, y, z0 + 10.0 - ww), Vector3(-32 + sd * ww, y + 2.4, z0 + 10.0 + ww), 0.12, WHITE)
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(-32, 6, z0 + 10.0)), Vector3(4.6, 12, 4.6))
	kit.glow(Vector3(-32.25, top, z0 + 9.75), Vector3(-31.75, top + 0.6, z0 + 10.25), Color(1.0, 0.1, 0.08))
	kit.glow(Vector3(-32.9, 24.0, z0 + 9.9), Vector3(-31.1, 24.3, z0 + 10.1), Color(1.0, 0.1, 0.08))
	var inn := chain(gate, [Vector3(0, 0.05, z1 + 5.0), Vector3(0, FY, z1 - 2.4)])
	var lob := chain(inn, [Vector3(0, FY, zm + 3.0)])
	counter(-3.0, 3.0, zm + 0.0 + 1.0)
	man(Vector3(0, FY, zm + 0.4), PI, "idle", "admin")
	office(Vector3(-1.0, FY, zm + 2.5))
	act("works", Vector3(2.4, FY, zm + 2.6), 1.6, "Программа передач", func() -> void: GameWorld.instance.hud.open_phone("firm", "works_" + id))
	live(Vector3(0, 4.2, zm + 0.3), 0.5, Color(1.0, 0.86, 0.45), 14.0, TvShow.board_line.bind(id))
	kit.lamp(Vector3(0, 4.9, z1 - 5.0), 15.0, 1.2, light)
	kit.wall_x(-22, 22, zm, h, wall.lightened(0.1), [[-13.6, -10.4, 2.7]] + ([[10.4, 13.6, 2.7]] if has("show") else []), 0.25)
	kit.wall_z(z0, zm, 0.0, h, wall.lightened(0.1), [], 0.25)
	# the news studio
	var nn := chain(lob, [Vector3(-12, FY, zm + 3.0), Vector3(-12, FY, zm - 2.4)])
	screen(Vector3(-11, 2.9, z0 + 0.5), Vector2(12.0, 3.6))
	kit.box(Vector3(-15, FY, z0 + 1.4), Vector3(-7, FY + 0.3, z0 + 6.4), Color(0.1, 0.16, 0.34), true, "gloss")
	kit.glow(Vector3(-15, FY + 0.12, z0 + 6.4), Vector3(-7, FY + 0.2, z0 + 6.43), Color(0.3, 0.6, 1.0))
	kit.box(Vector3(-13.6, FY + 0.3, z0 + 4.2), Vector3(-8.4, FY + 1.1, z0 + 5.0), WHITE, true, "gloss")
	kit.glow(Vector3(-13.4, FY + 0.5, z0 + 5.0), Vector3(-8.6, FY + 0.7, z0 + 5.03), acc.lerp(WHITE, 0.3))
	for k2 in 2:
		kit.box(Vector3(-12.6 + k2 * 2.8 - 0.25, FY + 0.3, z0 + 3.1), Vector3(-12.6 + k2 * 2.8 + 0.25, FY + 0.76, z0 + 3.6), DARK, false)
		man(Vector3(-12.6 + k2 * 2.8, FY + 0.3, z0 + 3.35), PI, "sit", "host")
	for k3 in 3:
		var cq := Vector3(-14.6 + k3 * 3.4, FY, z0 + 9.6)
		kit.beam(cq, cq + Vector3(0, 1.2, 0), 0.16, DARK, "matte")
		kit.box(cq + Vector3(-0.25, 1.2, -0.5), cq + Vector3(0.25, 1.7, 0.5), Color(0.2, 0.2, 0.23), true, "metal")
		if k3 == 1:
			man(cq + Vector3(0, 0, 1.0), 0.0, "work", "oper")
	for x: float in [-17, -11, -5]:
		kit.box(Vector3(x - 0.5, 4.7, z0 + 7.2), Vector3(x + 0.5, 5.1, z0 + 7.8), DARK, false)
		kit.glow(Vector3(x - 0.4, 4.66, z0 + 7.3), Vector3(x + 0.4, 4.7, z0 + 7.7), WHITE)
	kit.lamp(Vector3(-11, 4.6, z0 + 7.0), 11.0, 2.0, WHITE)
	spot(Vector3(-13.6, FY, zm - 3.0), 0.0, "phone", nn, "tv", 16.0)
	spot(Vector3(-10.6, FY, zm - 3.2), 0.0, "idle", nn, "tv", 16.0)
	act("talk", Vector3(-18.6, FY, z0 + 8.0), 2.2, "Дать интервью", func() -> void: TvShow.interview(id))
	if has("show"):
		var sn := chain(lob, [Vector3(12, FY, zm + 3.0), Vector3(12, FY, zm - 1.6)])
		kit.cyl(Vector3(11, FY, z0 + 4.0), Vector3(11, FY + 0.25, z0 + 4.0), 4.0, Color(0.55, 0.12, 0.4), "gloss", 28)
		kit.glow(Vector3(3.2, 0.8, z0 + 0.2), Vector3(18.8, 1.1, z0 + 0.26), Color(1.0, 0.35, 0.7))
		kit.glow(Vector3(3.2, 3.9, z0 + 0.2), Vector3(18.8, 4.2, z0 + 0.26), Color(0.4, 0.5, 1.0))
		kit.text("ВЕЧЕРНЕЕ ШОУ", Vector3(11, 2.5, z0 + 0.3), 1.0, WHITE, 0.0, 60.0, true, 14.0)
		sofa(Vector3(12.6, FY + 0.25, z0 + 3.4), PI, Color(0.85, 0.7, 0.3))
		man(Vector3(9.0, FY + 0.25, z0 + 4.0), PI, "talk", "host")
		for r in 3:
			chairs(z0 + 9.2 + r * 1.7, 6.0, 9.6, Color(0.3, 0.2, 0.5))
			chairs(z0 + 9.2 + r * 1.7, 14.4, 19.2, Color(0.3, 0.2, 0.5))
			spot(Vector3(8.4, FY, z0 + 9.2 + r * 1.7), 0.0, "sit", sn, "tv", 45.0)
			spot(Vector3(14.4 + 1.2 * r, FY, z0 + 9.2 + r * 1.7), 0.0, "sit", sn, "tv", 45.0)
		kit.lamp(Vector3(11, 4.6, z0 + 7.0), 11.0, 1.8, Color(1.0, 0.75, 0.9))
	if has("sport"):
		screen(Vector3(21.6, 2.7, z1 - 5.0), Vector2(5.4, 2.8), -PI * 0.5)
		desk(Vector3(18.4, FY, z1 - 3.6), -PI * 0.5, "host", Color(0.4, 1.0, 0.5))
		kit.text("СПОРТ", Vector3(21.6, 4.6, z1 - 5.0), 0.6, WHITE, -PI * 0.5, 50.0, true)
	if has("ads"):
		for k4 in 3:
			desk(Vector3(-19.0 + k4 * 2.6, FY, z1 - 4.0), PI, "admin", Color(1.0, 0.7, 0.3))
	if has("sat"):
		for k5 in 2:
			var dq := Vector3(29.0 + k5 * 9.0, 0, z0 + 6.0)
			kit.cyl(dq, dq + Vector3(0, 2.6, 0), 0.4, STEEL, "metal", 12, true)
			for a in 14:
				var g := TAU * a / 14.0
				var g2 := TAU * (a + 1) / 14.0
				var t := Transform3D(Basis(Vector3.RIGHT, -0.9), dq + Vector3(0, 3.6, 0))
				var m := kit.mb("matte")
				m.col = WHITE
				var nn2 := t.basis * Vector3.BACK
				m.add_tri(t * Vector3(0, 0, 0), t * Vector3(cos(g) * 3.0, sin(g) * 3.0, 1.1), t * Vector3(cos(g2) * 3.0, sin(g2) * 3.0, 1.1), nn2)
				m.add_tri(t * Vector3(0, 0, -0.03), t * Vector3(cos(g2) * 3.0, sin(g2) * 3.0, 1.07), t * Vector3(cos(g) * 3.0, sin(g) * 3.0, 1.07), -nn2)
			kit.beam(dq + Vector3(0, 3.6, 0), dq + Vector3(0, 5.6, 1.6), 0.1, DARK)
	if has("screens"):
		screen(Vector3(0, h + 4.2, zm + 0.32), Vector2(16.0, 5.0), 0.0, 260.0)
	trees(25.0, hw - 1.5, z0 + 14.0, hd - 4.0)
	trees(-hw + 1.5, -26.0, z0 + 18.0, hd - 4.0)
	parked(14.0, z1 + 5.0, int((hd - 6.0 - z1 - 5.0) / 3.0), PI * 0.5)

# ================================================================== the fashion house
func _fashion() -> void:
	yard()
	pylon()
	var gate := street()
	var z0 := -hd + 6.0
	var z1 := z0 + 36.0
	var zm := z1 - 12.0
	var h := 6.0
	var col := Works.colors(b)
	shell(Rect2(-20, z0, 40, 36), h, {"f": [[-1.8, 1.8, 2.9]]}, Color(0.9, 0.89, 0.87))
	doors(0, z1, 3.6, 2.8)
	board(Vector3(0, h + 1.6, z1 + 0.6), 26.0, 1.6)
	var inn := chain(gate, [Vector3(0, 0.05, z1 + 5.0), Vector3(0, FY, z1 - 2.4), Vector3(0, FY, zm + 2.4)])
	kit.wall_x(-20, 20, zm, h, wall.lightened(0.2), [[-2.0, 2.0, 3.2]], 0.25)
	# the shop in front
	for sd: float in [-1.0, 1.0]:
		for k in 2:
			rack(Vector3(sd * (6.4 + k * 5.0), FY, z1 - 6.4), col, 3.0)
			spot(Vector3(sd * (6.4 + k * 5.0), FY, z1 - 5.2), 0.0, ["idle", "phone"][k], inn, "wear", 14.0)
		mannequin(Vector3(sd * 4.0, FY, z1 - 1.1), Color(String(col[0])), Color(String(col[1])))
		mannequin(Vector3(sd * 6.2, FY, z1 - 1.1), Color(String(col[2 % col.size()])), Color(String(col[0])))
		mannequin(Vector3(sd * 8.4, FY, z1 - 1.1), Color(String(col[1])), Color(String(col[2 % col.size()])))
	counter(14.0, 18.6, z1 - 3.4)
	man(Vector3(16.3, FY, z1 - 4.3), PI, "idle", "cash")
	office(Vector3(16.3, FY, z1 - 2.0))
	act("wear", Vector3(-4.0, FY, z1 - 3.4), 2.0, "Примерить коллекцию", func() -> void: Works.wear(id))
	kit.lamp(Vector3(-8, 5.2, z1 - 6.0), 13.0, 1.4, light)
	kit.lamp(Vector3(8, 5.2, z1 - 6.0), 13.0, 1.4, light)
	# the catwalk behind
	var cz0 := z0 + 6.0
	var cz1 := zm - 4.0
	kit.box(Vector3(-1.5, FY, cz0), Vector3(1.5, FY + 0.5, cz1), WHITE, true, "gloss")
	for sx: float in [-1.5, 1.5]:
		kit.glow(Vector3(sx - 0.04, FY + 0.36, cz0), Vector3(sx + 0.04, FY + 0.44, cz1), light)
	kit.box(Vector3(-7, FY, cz0 - 0.4), Vector3(7, 5.0, cz0), Color(0.1, 0.1, 0.12))
	kit.text(String(b["name"]), Vector3(0, 3.4, cz0 + 0.06), 1.1, WHITE, 0.0, 60.0, true, 12.0)
	for k2 in 3:
		man(Vector3(-0.5 + 0.5 * k2, FY + 0.5, cz0 + 2.4 + k2 * 4.0), PI, "idle", "model")
	var hall := chain(inn, [Vector3(0, FY, zm - 1.6)])
	for sd2: float in [-1.0, 1.0]:
		var side := chain(hall, [Vector3(sd2 * 5.2, FY, zm - 1.8), Vector3(sd2 * 5.2, FY, cz0 + 7.0)])
		for k3 in 4:
			var q := Vector3(sd2 * 3.4, FY, cz0 + 2.4 + k3 * 2.8)
			kit.box(q + Vector3(-0.24, 0, -0.9), q + Vector3(0.24, 0.45, 0.9), acc.darkened(0.2), false)
			spot(q, sd2 * PI * 0.5, "sit", side if k3 < 2 else side - 1, "show", 40.0)
	for z: float in [cz0 + 3.0, cz1 - 2.0]:
		kit.lamp(Vector3(0, 5.2, z), 10.0, 2.0, WHITE)
	act("works", Vector3(-3.2, FY, zm - 1.4), 1.7, "Новая коллекция", func() -> void: GameWorld.instance.hud.open_phone("firm", "works_" + id))
	if has("atelier"):
		for k4 in 3:
			var aq := Vector3(-16.0, FY, z0 + 7.0 + k4 * 4.6)
			kit.box(aq + Vector3(-1.0, 0, -0.6), aq + Vector3(1.0, 0.8, 0.6), WOOD)
			kit.box(aq + Vector3(-0.5, 0.8, -0.2), aq + Vector3(0.4, 1.15, 0.1), DARK, false, "gloss")
			kit.box(aq + Vector3(0.3, 0.8, -0.5), aq + Vector3(0.95, 0.86, 0.5), Color(String(col[k4 % col.size()])), false)
			man(aq + Vector3(0, 0, 1.2), 0.0, "work", "tailor")
		for k5 in 7:
			kit.cyl(Vector3(-19.2, 0.6 + (k5 % 3) * 0.6, z0 + 2.0 + k5 * 0.5), Vector3(-17.4, 0.6 + (k5 % 3) * 0.6, z0 + 2.0 + k5 * 0.5), 0.2, Color.from_hsv(k5 * 0.14, 0.55, 0.85), "matte", 10)
		kit.text("АТЕЛЬЕ", Vector3(-19.8, 4.4, z0 + 11.0), 0.7, DARK, PI * 0.5, 50.0)
	if has("shoes"):
		for y in 4:
			kit.box(Vector3(19.0, 0.6 + y * 0.8, z0 + 8.0), Vector3(19.7, 0.66 + y * 0.8, z0 + 20.0), WOOD, false)
			for k6 in 12:
				kit.box(Vector3(19.05, 0.66 + y * 0.8, z0 + 8.4 + k6 * 0.98), Vector3(19.5, 0.86 + y * 0.8, z0 + 8.65 + k6 * 0.98), Color(String(col[(k6 + y) % col.size()])), false)
		kit.text("ОБУВЬ", Vector3(19.8, 4.4, z0 + 14.0), 0.7, DARK, -PI * 0.5, 50.0)
		man(Vector3(17.0, FY, z0 + 12.0), PI * 0.5, "idle", "seller")
	if has("jewel"):
		counter(8.0, 12.0, zm + 1.4)
		man(Vector3(10.0, FY, zm + 0.6), PI, "idle", "seller")
		for k7 in 6:
			kit.ball(Vector3(8.4 + k7 * 0.6, FY + 1.16, zm + 1.4), Vector3(0.08, 0.06, 0.08), Color(1.0, 0.85, 0.4), "glow")
	if has("online"):
		for k8 in 2:
			desk(Vector3(-12.0 + k8 * 2.8, FY, zm + 2.0), 0.0, "admin", Color(1.0, 0.5, 0.75))
		for k9 in 5:
			kit.box(Vector3(-18.6 + (k9 % 3) * 0.9, FY + (k9 / 3) * 0.7, zm + 0.8), Vector3(-17.8 + (k9 % 3) * 0.9, FY + 0.65 + (k9 / 3) * 0.7, zm + 1.6), Color(0.72, 0.55, 0.36))
	trees(23.0, hw - 1.5, -hd + 3.0, hd - 4.0)
	trees(-hw + 1.5, -23.0, -hd + 3.0, hd - 4.0)
	parked(-15.0, z1 + 5.0, int((hd - 6.0 - z1 - 5.0) / 3.0), PI * 0.5)

# ================================================================== the technology company
func _tech() -> void:
	yard()
	pylon()
	var gate := street()
	var z0 := -hd + 6.0
	var z1 := z0 + 28.0
	var h := 5.0
	var g := Color(0.35, 0.65, 1.0)
	shell(Rect2(-20, z0, 40, 28), h, {"f": [[-1.8, 1.8, 2.9]], "l": [[z1 - 7.0, z1 - 4.0, 2.7]] if has("dc") else []}, Color(0.78, 0.8, 0.83))
	block(-20, 20, z0, z0 + 20.0, h + 0.35, 3, 3.6)
	kit.box(Vector3(-20.2, h + 11.1, z0 - 0.2), Vector3(20.2, h + 11.5, z0 + 20.2), acc)
	doors(0, z1, 3.6, 2.8)
	board(Vector3(0, h + 12.8, z0 + 20.3), 26.0, 1.7)
	var inn := chain(gate, [Vector3(0, 0.05, z1 + 5.0), Vector3(0, FY, z1 - 2.4)])
	var mid := chain(inn, [Vector3(0, FY, z0 + 13.0)])
	# the showroom in front: tables with the company's things
	for sd: float in [-1.0, 1.0]:
		for k in 2:
			var q := Vector3(sd * (6.0 + k * 6.0), FY, z1 - 4.4)
			kit.box(q + Vector3(-1.5, 0.85, -0.7), q + Vector3(1.5, 0.95, 0.7), WOOD.lightened(0.25))
			kit.box(q + Vector3(-1.3, 0, -0.1), q + Vector3(1.3, 0.85, 0.1), STEEL)
			for j in 5:
				kit.box_t(Transform3D(Basis(Vector3.RIGHT, 0.6), q + Vector3(-1.1 + j * 0.55, 1.06, 0.1)), Vector3(0.22, 0.02, 0.4), DARK)
				kit.box_t(Transform3D(Basis(Vector3.RIGHT, 0.6), q + Vector3(-1.1 + j * 0.55, 1.075, 0.1)), Vector3(0.19, 0.01, 0.35), Color.from_hsv(fposmod(j * 0.17 + k * 0.3, 1.0), 0.6, 1.0), false, "glow")
			if not (k == 1 and sd < 0.0 and has("dc")):
				spot(q + Vector3(0, 0, 1.4), 0.0, ["phone", "idle"][k], inn, "gadget", 14.0)
	counter(-3.0, 3.0, z0 + 9.6)
	man(Vector3(0, FY, z0 + 8.7), PI, "idle", "admin")
	office(Vector3(-1.0, FY, z0 + 11.2))
	act("works", Vector3(2.2, FY, z0 + 11.2), 1.6, "Новый продукт", func() -> void: GameWorld.instance.hud.open_phone("firm", "works_" + id))
	live(Vector3(0, 3.8, z0 + 8.2), 0.5, g, 11.0, Works.board_line.bind(id))
	kit.box(Vector3(-6, FY, z0 + 7.8), Vector3(6, h, z0 + 8.0), Color(0.16, 0.18, 0.24))
	kit.lamp(Vector3(-9, 4.4, z1 - 6.0), 13.0, 1.3, light)
	kit.lamp(Vector3(9, 4.4, z1 - 6.0), 13.0, 1.3, light)
	# programmers at both sides
	var seats := 4 + n("soft") * 4
	for i in seats:
		var sd2 := -1.0 if i % 2 == 0 else 1.0
		var q2 := Vector3(sd2 * (9.0 + ((i / 2) % 3) * 3.4), FY, z0 + 2.6 + (i / 6) * 4.4)
		desk(q2, 0.0, "prog", Color.from_hsv(0.35 + 0.1 * (i % 4), 0.7, 1.0))
	kit.lamp(Vector3(-13, 4.4, z0 + 6.0), 11.0, 1.1, WHITE)
	kit.lamp(Vector3(13, 4.4, z0 + 6.0), 11.0, 1.1, WHITE)
	if has("dc"):
		var r := Rect2(-46, z0, 26, 28)
		shell(Rect2(-46, z0, 25.7, 28), 4.6, {"r": [[z1 - 7.0, z1 - 4.0, 2.7]]}, Color(0.2, 0.22, 0.27), true, false)
		var dn := chain(inn, [Vector3(-9.0, FY, z1 - 2.0), Vector3(-18.0, FY, z1 - 2.0), Vector3(-18.0, FY, z1 - 5.5), Vector3(-25.0, FY, z1 - 5.5)])
		for row in 5:
			for c in 5:
				var q3 := Vector3(-43.6 + c * 4.2, FY, z0 + 2.4 + row * 3.6)
				kit.box(q3 + Vector3(-1.5, 0, -0.6), q3 + Vector3(1.5, 2.4, 0.6), Color(0.07, 0.08, 0.1), true, "gloss")
				for y in 5:
					kit.glow(q3 + Vector3(-1.35, 0.35 + y * 0.42, 0.6), q3 + Vector3(-1.35 + 0.5 + 0.4 * ((c * 3 + y + row) % 5), 0.4 + y * 0.42, 0.63), [Color(0.2, 0.9, 1.0), Color(0.3, 1.0, 0.5), Color(1.0, 0.7, 0.2)][(c + y + row) % 3])
		kit.text("ДАТА-ЦЕНТР", Vector3(-33, 3.6, z1 + 0.2), 0.9, WHITE, 0.0, 120.0, true)
		kit.lamp(Vector3(-33, 4.0, z0 + 10.0), 14.0, 1.4, Color(0.4, 0.75, 1.0))
		kit.lamp(Vector3(-33, 4.0, z1 - 5.0), 12.0, 1.2, Color(0.4, 0.75, 1.0))
		man(Vector3(-28.0, FY, z1 - 4.4), PI * 0.5, "work", "tech")
		spot(Vector3(-27.0, FY, z1 - 6.0), PI * 0.5, "idle", dn, "gadget", 12.0)
		for k2 in 4:
			kit.box(Vector3(-44 + k2 * 6.0, 4.95, z0 + 6.0), Vector3(-40 + k2 * 6.0, 6.4, z0 + 12.0), STEEL, false, "metal")
	if has("phones"):
		var pr := Rect2(24, z0, 20, 22)
		shell(pr, 4.8, {"f": [[32.0, 36.0, 2.9]]}, Color(0.85, 0.86, 0.88), true, false)
		kit.text("СМАРТФОНЫ", Vector3(34, 4.0, z0 + 22.2), 0.8, WHITE, 0.0, 120.0, true)
		kit.box(Vector3(27, FY, z0 + 6.0), Vector3(41, 0.9, z0 + 7.4), DARK, true)
		kit.box(Vector3(27, FY, z0 + 12.0), Vector3(41, 0.9, z0 + 13.4), DARK, true)
		for k3 in 18:
			for z: float in [z0 + 6.7, z0 + 12.7]:
				kit.box(Vector3(27.4 + k3 * 0.76, 0.9, z - 0.2), Vector3(27.6 + k3 * 0.76, 0.93, z + 0.2), Color.from_hsv(k3 * 0.055, 0.5, 0.9), false, "gloss")
		for k4 in 3:
			man(Vector3(29.4 + k4 * 4.4, FY, z0 + 8.2), 0.0, "work", "tech")
		var pn := chain(gate, [Vector3(20.0, 0.05, hd - 6.0), Vector3(23.0, 0.05, z1 + 4.0), Vector3(30.0, 0.05, z0 + 27.0), Vector3(34.0, FY, z0 + 19.0)])
		spot(Vector3(33.0, FY, z0 + 17.0), 0.0, "idle", pn, "gadget", 14.0)
		kit.lamp(Vector3(34, 4.2, z0 + 11.0), 13.0, 1.5, WHITE)
	if has("game"):
		for k5 in 3:
			var aq := Vector3(17.6, FY, z1 - 10.6 - k5 * 1.7)
			kit.box(aq + Vector3(0, 0, -0.5), aq + Vector3(0.9, 1.9, 0.5), [Color(0.75, 0.15, 0.25), Color(0.2, 0.3, 0.8), Color(0.9, 0.65, 0.1)][k5])
			screen(aq + Vector3(-0.03, 1.35, 0), Vector2(0.8, 0.6), -PI * 0.5, 30.0)
		var an := chain(mid, [Vector3(14.6, FY, z1 - 12.0)])
		spot(Vector3(16.6, FY, z1 - 10.6), -PI * 0.5, "work", an, "gadget", 20.0)
		act("play", Vector3(15.8, FY, z1 - 12.2), 1.8, "Поиграть в новинку", func() -> void: FirmBuild.treat(0, 5.0, "Новый рекорд!", "", 2.0))
	if has("robot"):
		_bench("robot", Vector3(-13.0, FY, z1 - 11.4))
	trees(23.0 if not has("phones") else 46.0, hw - 1.5, -hd + 3.0, hd - 4.0)
	trees(-hw + 1.5, -23.0, z1 + 2.0, hd - 4.0)
	parked(14.0, z1 + 5.0, int((hd - 6.0 - z1 - 5.0) / 3.0), PI * 0.5)
