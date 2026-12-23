class_name FirmTower
extends FirmBuild
## A skyscraper: hall and shops below, office floors, flats, the floor of the corporation, the penthouse, the roof from
## which one sees the whole city. A lift joins what may be visited.

const R := 13.0            # half of the shaft
const G := 6.4             # the ground floor
const FH := 3.5
const GLASS := Color(0.12, 0.2, 0.3)

var _cx := 0.0             # middle of the shaft (z)

func make() -> void:
	yard(Color(0.5, 0.5, 0.5))
	pylon()
	var gate := street()
	var z0 := -hd + 8.0
	var z1 := z0 + 30.0
	_cx = z0 + 15.0
	var st := Tower.style(b)
	var tile: Color = {"plain": Color(0.8, 0.79, 0.76), "loft": Color(0.5, 0.32, 0.24), "eco": Color(0.62, 0.55, 0.42), "lux": Color(0.93, 0.91, 0.87)}[st]
	var x := 24.0
	shell(Rect2(-x, z0, x * 2.0, 30.0), G, {"f": [[-1.8, 1.8, 3.0]]}, tile, false)
	doors(0, z1, 3.6, 3.0)
	kit.box(Vector3(-x - 0.3, G, z0 - 0.3), Vector3(x + 0.3, G + 0.4, z1 + 0.3), wall.darkened(0.15))
	kit.box(Vector3(-7, 3.9, z1), Vector3(7, 4.3, z1 + 5.0), acc)
	kit.glow(Vector3(-6.8, 3.86, z1 + 0.1), Vector3(6.8, 3.9, z1 + 4.9), light)
	for sx: float in [-6.2, 6.2]:
		kit.cyl(Vector3(sx, 0, z1 + 4.4), Vector3(sx, 3.9, z1 + 4.4), 0.2, STEEL, "metal", 10, true)
	board(Vector3(0, G - 0.6, z1 + 0.5), 30.0, 1.3)
	var hall := chain(gate, [Vector3(0, 0.05, z1 + 18.0), Vector3(0, 0.05, z1 + 6.0), Vector3(0, FY, z1 - 2.0), Vector3(0, FY, _cx + 2.0)])
	_hall(z0, z1, hall, st)
	if has("shops"):
		_shops(z1, hall)
	else:
		sofa(Vector3(17.0, FY, z1 - 6.0), 0.0, acc)
	# the shaft
	var y := G + 0.4
	for i in n("office") * 5:
		_office_floor(y, i)
		y += FH
	for j in n("flat") * 5:
		_flat_floor(y, j)
		y += FH
	if y > G + 0.5 and kit.col != null:          # (the window of the builder has no collisions)
		kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(0, (G + y) * 0.5, _cx)), Vector3(R * 2.0, y - G, R * 2.0))
	var stops := [["Холл", Vector3(7.6, FY + 0.05, z0 + 2.4)]]
	if own and Corp.lives_in(b):
		_corp(y, stops)
		y += FH
	if has("pent"):
		block(-R, -7.0, _cx - R, _cx + R, y, 1, FH, true)
		block(7.0, R, _cx - R, _cx + R, y, 1, FH, true)
		_suite(y, _cx - R, _cx + R - 2.4)
		stops.append(["Пентхаус", Vector3(0, y + 0.2, _cx - R + 2.4)])
		y += FH
	_roof(y, stops)
	for s: Array in stops:
		lift((s[1] as Vector3), 1.7, stops)
	info["top"] = y
	# outside
	if has("garage"):
		parked(-hw + 5.0, z1 + 6.0, 9, PI * 0.5)
		parked(-hw + 17.0, z1 + 6.0, 9, -PI * 0.5)
		kit.paint(Rect2(-hw + 2.0, z1 + 3.0, 18.0, hd - z1 - 5.0), 0.056, ASPHALT.lightened(0.08))
	else:
		trees(-hw + 1.5, -12.0, z1 + 5.0, hd - 4.0)
	trees(12.0, hw - 1.5, z1 + 5.0, hd - 4.0)
	trees(-hw + 1.5, -x - 2.0, -hd + 2.0, z1)
	trees(x + 2.0, hw - 1.5, -hd + 2.0, z1)
	prop("fountain", Vector3(8.6, 0.04, z1 + 14.0), 0.8, false)
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(8.6, 0.4, z1 + 14.0)), Vector3(5.6, 0.8, 5.6))

func _hall(z0: float, z1: float, hall: int, st: String) -> void:
	counter(-3.4, 3.4, z0 + 5.0)
	kit.box(Vector3(-9, FY, z0 + 0.2), Vector3(5, 5.2, z0 + 0.36), acc.darkened(0.25), false)
	kit.text(String(b["name"]), Vector3(-2, 3.6, z0 + 0.42), 0.9, WHITE, 0.0, 70.0, true, 12.0)
	man(Vector3(-1.4, FY, z0 + 4.0), PI, "idle", "admin")
	man(Vector3(6.0, FY, z1 - 3.0), 0.0, "idle", "guard")
	spot(Vector3(-1.4, FY, z0 + 6.4), 0.0, "talk", hall, "desk", 9.0)
	office(Vector3(1.6, FY, z0 + 6.2))
	kit.box(Vector3(6.1, FY, z0 + 0.15), Vector3(9.1, 2.6, z0 + 0.34), STEEL, false, "metal")
	kit.box(Vector3(7.58, FY, z0 + 0.34), Vector3(7.62, 2.5, z0 + 0.36), DARK, false)
	kit.text("ЛИФТ", Vector3(7.6, 2.9, z0 + 0.4), 0.3, DARK, 0.0, 30.0)
	var up := chain(hall, [Vector3(7.6, FY, z0 + 3.4)])
	spot(Vector3(7.6, FY, z0 + 1.2), 0.0, "idle", up, "gone", 3.0)
	for sd: float in [-1.0, 1.0]:
		sofa(Vector3(sd * 7.4, FY, z1 - 7.0), 0.0 if sd < 0.0 else PI, acc)
		spot(Vector3(sd * 7.0, FY, z1 - 7.1), 0.0 if sd < 0.0 else PI, "sit", hall, "rest", 28.0)
		kit.plant(Vector3(sd * 11.0, FY, z1 - 1.4), true)
	match st:
		"eco":
			for k in 9:
				kit.ball(Vector3(-22.6, 1.0 + (k % 3) * 1.6, z0 + 3.0 + k * 2.6), Vector3(0.6, 0.9, 1.4), Color(0.2, 0.5, 0.22).lightened(0.06 * (k % 3)))
			kit.box(Vector3(-23.7, FY, z0 + 1.0), Vector3(-23.2, 5.2, z1 - 3.0), Color(0.18, 0.42, 0.2), false)
		"lux":
			kit.cyl(Vector3(0, 4.4, _cx + 3.0), Vector3(0, 4.6, _cx + 3.0), 2.6, Color(0.92, 0.75, 0.35), "metal", 24)
			kit.cyl(Vector3(0, 4.2, _cx + 3.0), Vector3(0, 4.4, _cx + 3.0), 2.3, light, "glow", 24)
			for k2 in 4:
				kit.cyl(Vector3(-12.0 + k2 * 8.0, FY, _cx - 4.0), Vector3(-12.0 + k2 * 8.0, G - 0.2, _cx - 4.0), 0.42, Color(0.93, 0.9, 0.84), "gloss", 14, true)
		"loft":
			for k3 in 6:
				kit.beam(Vector3(-22, 5.6, z0 + 3.0 + k3 * 5.0), Vector3(22, 5.6, z0 + 3.0 + k3 * 5.0), 0.3, Color(0.2, 0.2, 0.22))
	table(Vector3(-16.0, FY, z1 - 6.0), hall)
	table(Vector3(-16.0, FY, z1 - 11.0), hall)
	kit.box(Vector3(-x_in(), G - 0.16, z0 + 0.2), Vector3(x_in(), G - 0.11, z1 - 0.2), WHITE, false)
	kit.lamp(Vector3(0, 5.2, _cx), 18.0, 1.5, light)
	kit.lamp(Vector3(-15, 5.2, _cx), 14.0, 1.1, light)
	kit.lamp(Vector3(16, 5.2, _cx + 4.0), 14.0, 1.2, light)

func x_in() -> float:
	return 23.8

func _shops(z1: float, hall: int) -> void:
	for i in 3:
		var z := z1 - 5.0 - i * 9.0
		var c: Color = [Color(0.85, 0.6, 0.3), Color(0.9, 0.45, 0.6), Color(0.25, 0.65, 0.45)][i]
		kit.box(Vector3(14.0, FY, z - 3.6), Vector3(23.6, 4.4, z - 3.4), c.lightened(0.45))
		counter(17.0, 21.0, z - 0.6, FY, c)
		kit.box(Vector3(14.0, 3.3, z + 3.0), Vector3(23.6, 4.1, z + 3.1), c, false)
		kit.text(["Булочная", "Цветы", "Аптека"][i], Vector3(18.8, 3.7, z + 3.14), 0.5, WHITE, 0.0, 40.0, true, 8.0)
		for q in 4:
			kit.box(Vector3(15.0 + q * 2.1, FY, z - 3.3), Vector3(16.6 + q * 2.1, 2.1, z - 2.9), c.darkened(0.2 + 0.1 * (q % 2)), false)
			kit.ball(Vector3(15.8 + q * 2.1, 2.25, z - 3.1), Vector3(0.4, 0.25, 0.25), c.lightened(0.2 * (q % 3)))
		man(Vector3(19.0, FY, z - 1.9), PI, "idle", "seller")
		var nd := chain(hall, [Vector3(12.4, FY, z + 1.0), Vector3(18.0, FY, z + 1.0)])
		spot(Vector3(18.0 + i * 0.6, FY, z + 0.6), 0.0, "talk", nd, "buy", 12.0)
	act("bread", Vector3(19.0, FY, z1 - 4.4), 1.9, "Свежая булочка — $4", func() -> void: FirmBuild.treat(4, 20.0, "Тёплая булочка", "eat"))
	act("med", Vector3(19.0, FY, z1 - 22.4), 1.9, "Аптечка — $25", func() -> void: FirmBuild.treat(25, 80.0, "Аптечка"))

func _slab(y: float, c: Color, out := 0.25) -> void:
	kit.box(Vector3(-R - out, y - 0.22, _cx - R - out), Vector3(R + out, y + 0.22, _cx + R + out), c, false)

func _office_floor(y: float, i: int) -> void:
	kit.box(Vector3(-R, y, _cx - R), Vector3(R, y + FH, _cx + R), GLASS.lerp(acc, 0.12), false, "gloss")
	_slab(y, STEEL if i % 5 else acc, 0.12 if i % 5 else 0.3)
	for q in 3:
		_lit(y, (i * 7 + q * 5) % 24, 1.0)

## a piece of a window with light in it; k: which one round the house
func _lit(y: float, k: int, h: float) -> void:
	var a := -R + 1.6 + (k % 6) * 4.0
	var c := light * (0.62 + 0.08 * (k % 4))
	match k / 6:
		0: kit.box(Vector3(a, y + 0.6, _cx + R), Vector3(a + 2.6, y + 1.9 + h * 0.8, _cx + R + 0.05), c, false, "glow")
		1: kit.box(Vector3(a, y + 0.6, _cx - R - 0.05), Vector3(a + 2.6, y + 1.9 + h * 0.8, _cx - R), c, false, "glow")
		2: kit.box(Vector3(R, y + 0.6, _cx + a), Vector3(R + 0.05, y + 1.9 + h * 0.8, _cx + a + 2.6), c, false, "glow")
		_: kit.box(Vector3(-R - 0.05, y + 0.6, _cx + a), Vector3(-R, y + 1.9 + h * 0.8, _cx + a + 2.6), c, false, "glow")

func _flat_floor(y: float, j: int) -> void:
	kit.box(Vector3(-R, y, _cx - R), Vector3(R, y + FH, _cx + R), wall, false)
	for s: float in [-1.0, 1.0]:
		for q in 3:
			var a := -R + 1.2 + q * 8.4
			kit.box(Vector3(a, y + 0.5, _cx + s * R - 0.06), Vector3(a + 6.4, y + 2.9, _cx + s * R + 0.06), GLASS, false, "gloss")
			kit.box(Vector3(s * R - 0.06, y + 0.5, _cx + a), Vector3(s * R + 0.06, y + 2.9, _cx + a + 6.4), GLASS, false, "gloss")
		var z := _cx + s * R
		kit.box(Vector3(-R + 1.0, y - 0.08, minf(z, z + s * 1.5)), Vector3(R - 1.0, y + 0.08, maxf(z, z + s * 1.5)), wall.darkened(0.12), false)
		kit.box(Vector3(-R + 1.0, y + 0.08, z + s * 1.42 - 0.03), Vector3(R - 1.0, y + 1.0, z + s * 1.42 + 0.03), acc if j % 5 == 0 else Color(0.7, 0.78, 0.82), false, "gloss")
	_lit(y, (j * 5 + 3) % 24, 0.6)
	_lit(y, (j * 11 + 8) % 24, 0.6)

## the floor of the corporation: glass all round, the sign, the round table, the departments at their desks
func _corp(y: float, stops: Array) -> void:
	var z0 := _cx - R
	var z1 := _cx + R
	kit.box(Vector3(-R, y - 0.2, z0), Vector3(R, y + 0.1, z1), Color(0.3, 0.32, 0.37))
	kit.box(Vector3(-R, y + FH - 0.25, z0), Vector3(R, y + FH, z1), WHITE)
	kit.box(Vector3(-R, y, z0), Vector3(R, y + FH, z0 + 0.25), wall)
	kit.pane(Vector3(-R, y + 0.1, z1 - 0.1), Vector3(R, y + FH - 0.25, z1))
	for s: float in [-1.0, 1.0]:
		kit.pane(Vector3(s * R - 0.05, y + 0.1, z0), Vector3(s * R + 0.05, y + FH - 0.25, z1))
		for q in 5:
			kit.box(Vector3(s * R - 0.12, y, z0 + 2.5 + q * 5.2), Vector3(s * R + 0.12, y + FH, z0 + 2.7 + q * 5.2), STEEL, false)
	kit.box(Vector3(-5.0, y + 0.1, z0 + 0.25), Vector3(5.0, y + 3.1, z0 + 0.4), DARK, false, "gloss")
	var bg := BrandLogo.badge(Corp.logo(), 0.8)
	bg.position = Vector3(-3.4, y + 1.8, z0 + 0.46)
	kit.root.add_child(bg)
	kit.text(Corp.title(), Vector3(1.4, y + 1.8, z0 + 0.46), 0.7, WHITE, 0.0, 40.0, true, 6.4)
	# the round table
	var t := Vector3(0, y + 0.1, _cx + 7.0)
	kit.cyl(t + Vector3(0, 0.72, 0), t + Vector3(0, 0.8, 0), 2.6, WOOD, "gloss", 28)
	kit.cyl(t, t + Vector3(0, 0.72, 0), 0.5, DARK, "metal", 12, true)
	for c in 8:
		var a := c * TAU / 8.0
		kit.box_t(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), t + Vector3(cos(a) * 3.3, 0.45, sin(a) * 3.3)), Vector3(0.6, 0.1, 0.6), DARK)
		kit.box_t(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), t + Vector3(cos(a) * 3.6, 0.8, sin(a) * 3.6)), Vector3(0.6, 0.7, 0.08), DARK)
	act("board", t + Vector3(0, 0, -3.6), 2.6, "Корпорация: отделы и филиалы", func() -> void: GameWorld.instance.hud.open_phone("firm", "corp"))
	# a desk for each department there is
	var i := 0
	for d: String in Corp.DORDER:
		if Corp.dep(d) <= 0:
			continue
		var sd := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(sd * 9.0, y + 0.1, z0 + 4.4 + (i / 2) * 5.4)
		kit.box(p + Vector3(-1.4, 0.68, -0.5), p + Vector3(1.4, 0.76, 0.5), WOOD, false)
		for lx: float in [-1.3, 1.24]:
			kit.box(p + Vector3(lx, 0, -0.45), p + Vector3(lx + 0.06, 0.7, 0.45), STEEL, false)
		for sc in Corp.dep(d):
			kit.box(p + Vector3(-1.1 + sc * 0.8, 0.86, -0.3), p + Vector3(-0.45 + sc * 0.8, 1.3, -0.26), DARK, false)
			kit.glow(p + Vector3(-1.07 + sc * 0.8, 0.89, -0.26), p + Vector3(-0.48 + sc * 0.8, 1.27, -0.25), Color(0.3, 0.65, 0.95))
		kit.text(Lang.t(String(Corp.DEPS[d][0])), p + Vector3(0, 2.2, -0.4), 0.26, acc.lerp(WHITE, 0.4), 0.0, 22.0, true, 3.6)
		staff.append({"pos": p + Vector3(0, 0, 0.9), "yaw": 0.0, "anim": "work", "role": "plain", "r": "corp", "key": "corp%d" % i})
		i += 1
	kit.lamp(Vector3(0, y + 2.8, _cx + 5.0), 15.0, 1.4, WHITE)
	kit.lamp(Vector3(0, y + 2.8, _cx - 7.0), 15.0, 1.3, WHITE)
	kit.inside.append(AABB(Vector3(-R, y - 0.5, z0), Vector3(R * 2.0, FH + 0.5, R * 2.0)))
	stops.append(["Этаж корпорации", Vector3(0, y + 0.2, z0 + 3.0)])

func _roof(y: float, stops: Array) -> void:
	kit.box(Vector3(-R - 0.4, y, _cx - R - 0.4), Vector3(R + 0.4, y + 0.4, _cx + R + 0.4), wall.darkened(0.2))
	var t := y + 0.4
	for q: Array in [[-R, R, _cx + R, _cx + R], [-R, R, _cx - R, _cx - R], [-R, -R, _cx - R, _cx + R], [R, R, _cx - R, _cx + R]]:
		kit.pane(Vector3(float(q[0]) - 0.06, t, float(q[2]) - 0.06), Vector3(float(q[1]) + 0.06, t + 1.5, float(q[3]) + 0.06), Color(0.7, 0.85, 0.92, 0.28))
	kit.box(Vector3(-4, t, _cx - 11.0), Vector3(4, t + 4.2, _cx - 5.0), wall.darkened(0.1))
	kit.cyl(Vector3(0, t + 4.2, _cx - 8.0), Vector3(0, t + 18.0, _cx - 8.0), 0.28, STEEL, "metal", 10)
	kit.ball(Vector3(0, t + 18.2, _cx - 8.0), Vector3(0.4, 0.4, 0.4), Color(1.0, 0.2, 0.15), "glow")
	if own and Corp.lives_in(b):
		for s: float in [1.0, -1.0]:
			var bg := BrandLogo.badge(Corp.logo(), 1.7)
			bg.position = Vector3(0, t + 2.2, _cx - 8.0 + s * 3.1)
			bg.rotation.y = 0.0 if s > 0.0 else PI
			kit.root.add_child(bg)
	board(Vector3(0, y - 1.4, _cx + R + 1.8), 24.0, 1.7)
	if not has("deck"):
		return
	kit.paint(Rect2(-R + 1.0, _cx - 4.0, R * 2.0 - 2.0, R + 3.0), t + 0.01, WOOD.lightened(0.1))
	for i in 4:
		var p := Vector3(-9.0 + i * 6.0, t, _cx + R - 1.4)
		kit.cyl(p, p + Vector3(0, 1.1, 0), 0.07, STEEL, "metal", 8, true)
		kit.beam(p + Vector3(0, 1.2, -0.35), p + Vector3(0, 1.36, 0.4), 0.2, acc, "gloss")
	for s2: float in [-1.0, 1.0]:
		kit.box(Vector3(s2 * 8.0 - 1.4, t, _cx + 2.0), Vector3(s2 * 8.0 + 1.4, t + 0.45, _cx + 2.7), WOOD)
		kit.plant(Vector3(s2 * 11.0, t, _cx - 1.0), true)
	kit.lamp(Vector3(0, t + 3.6, _cx + 1.0), 18.0, 1.1, light)
	man(Vector3(3.4, t, _cx - 3.4), 0.0, "talk", "guide")
	for g in 3 if own else 0:
		staff.append({"pos": Vector3(-8.0 + g * 7.0, t, _cx + R - 2.6), "yaw": PI, "anim": ["idle", "phone", "talk"][g], "role": "guest", "r": "view", "key": "view%d" % g})
	act("look", Vector3(-3.0, t, _cx + R - 2.4), 2.2, "Посмотреть в телескоп", func() -> void:
		Progress.count("tower_views")
		Progress.add_xp(5, "explore")
		GameWorld.instance.hud.notify("Видно всё: от аэропорта до маяка Лагуны.", 3.5))
	stops.append(["Смотровая площадка", Vector3(0, t + 0.1, _cx - 3.6)])
