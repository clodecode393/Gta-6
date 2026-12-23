class_name FirmHub
extends FirmSea
## The logistics centre: a hall with gates for the lorries, racks up to the ceiling, a sorting line, a cold store, the
## dispatcher's office with the live board, a repair bay and pumps for one's own trucks.

func make() -> void:
	yard(CONC)
	pylon()
	var gate := street()
	var z0 := -hd + 4.0
	var z1 := z0 + 27.0
	var h := 8.4
	var x0 := -22.0
	var x1 := 22.0
	# the yard: lanes, the places of the lorries
	kit.paint(Rect2(-hw + 1.0, z1 + 0.2, w - 2.0, hd - 3.0 - z1), 0.052, ASPHALT)
	var gates := []
	for i in 5:
		gates.append(-18.0 + i * 7.4)
	var holes := [[17.6, 20.4, 2.7]]
	for i2 in 5:
		holes.push_front([gates[4 - i2] - 1.9, gates[4 - i2] + 1.9, 4.2])
	holes.sort_custom(func(a: Array, c: Array) -> bool: return float(a[0]) < float(c[0]))
	shell(Rect2(x0, z0, x1 - x0, 27.0), h, {"f": holes, "l": [[z0 + 8.0, z0 + 11.0, 2.7]] if has("cool") else [], "r": [[z0 + 8.0, z0 + 12.0, 3.4]] if has("sort") else []}, Color(0.5, 0.51, 0.52), true, false)
	doors(19.0, z1, 2.8)
	board(Vector3(-3.0, h + 1.3, z1 + 0.5), 30.0, 1.5)
	var open := mini(3 + n("bays"), 5)
	for i3 in 5:
		var gx: float = gates[i3]
		kit.text(str(i3 + 1), Vector3(gx, 5.3, z1 + 0.2), 0.9, WHITE, 0.0, 160.0, true)
		for sd: float in [-1.0, 1.0]:
			kit.box(Vector3(gx + sd * 2.05 - 0.16, 0, z1 + 0.1), Vector3(gx + sd * 2.05 + 0.16, 1.1, z1 + 0.5), YELLOW)
			kit.paint(Rect2(gx + sd * 2.0 - 0.07, z1 + 1.0, 0.14, 13.0), 0.058, YELLOW)
		if i3 >= open:
			kit.box(Vector3(gx - 1.9, 0, z1 - 0.1), Vector3(gx + 1.9, 4.2, z1 + 0.1), Color(0.6, 0.62, 0.65), true, "metal")
			for y in 9:
				kit.box(Vector3(gx - 1.9, 0.3 + y * 0.45, z1 + 0.1), Vector3(gx + 1.9, 0.34 + y * 0.45, z1 + 0.13), Color(0.4, 0.42, 0.45), false)
	_lorries(gates, z1, open)
	var inn := chain(gate, [Vector3(0.0, 0.05, hd - 10.0), Vector3(19.0, 0.05, hd - 14.0), Vector3(19.0, 0.05, z1 + 3.0), Vector3(19.0, FY, z1 - 2.6)])
	# the office: counter, dispatchers, the board
	kit.wall_z(z1 - 13.0, z1, 13.6, h, wall.lightened(0.2), [[z1 - 11.4, z1 - 9.4, 2.6]])
	kit.wall_x(13.6, x1, z1 - 13.0, h, wall.lightened(0.2), [])
	counter(14.8, 18.2, z1 - 6.0)
	man(Vector3(16.5, FY, z1 - 6.9), PI, "idle", "admin")
	spot(Vector3(16.5, FY, z1 - 4.8), 0.0, "talk", inn, "desk", 10.0)
	spot(Vector3(20.6, FY, z1 - 4.0), PI * 0.5, "phone", inn, "wait", 16.0)
	office(Vector3(19.4, FY, z1 - 6.2))
	act("haul", Vector3(16.5, FY, z1 - 4.6), 1.7, "Диспетчерская: грузовики и заказы", func() -> void: GameWorld.instance.hud.open_phone("firm", "cargo"))
	for i4 in 2:
		desk(Vector3(15.6 + i4 * 3.2, FY, z1 - 11.2), PI, "")
	kit.box(Vector3(14.4, 1.9, z1 - 12.84), Vector3(21.4, 4.6, z1 - 12.76), DARK, false)
	live(Vector3(17.9, 4.1, z1 - 12.7), 0.3, Color(1.0, 0.75, 0.35), 6.4, func() -> String:
		return "%s %d / %d" % [Lang.t("Грузовиков в рейсе:"), Haul.trucks().filter(func(u: Dictionary) -> bool: return not (u["trip"] as Dictionary).is_empty()).size(), Haul.trucks().size()])
	live(Vector3(17.9, 3.4, z1 - 12.7), 0.3, Color(0.5, 0.95, 0.7), 6.4, func() -> String:
		return "%s %d / %d" % [Lang.t("На складе, т:"), int(Haul.stored()), int(Haul.room())])
	live(Vector3(17.9, 2.7, z1 - 12.7), 0.3, Color(0.7, 0.85, 1.0), 6.4, func() -> String:
		var l: Array = Haul.st()["done"]
		return Lang.t("Пока нет рейсов") if l.is_empty() else "%s → %s" % [Lang.t(String(Haul.GOODS[l[0]["g"]][0])), Haul.place_name(l[0]["b"])])
	kit.plant(Vector3(21.2, FY, z1 - 1.0), true)
	kit.lamp(Vector3(17.8, 5.0, z1 - 7.0), 13.0, 1.4, light)
	# the hall: racks, people, fork-lifts
	var hall := chain(inn, [Vector3(19.4, FY, z1 - 8.6), Vector3(17.0, FY, z1 - 10.4), Vector3(11.4, FY, z1 - 10.4)])
	for k in 1 + n("store"):
		_rack_row(-19.6 + k * 7.6, z0 + 1.2, z1 - 11.0, 4 if has("store") else 3)
	for i5 in 3:
		_forklift(Vector3(-15.8 + i5 * 7.6, FY, z0 + 6.0 + i5 * 3.0), [0.4, PI, -0.7][i5])
	for i6 in open:
		var gx2: float = gates[i6]
		for j in 2:
			var s := 0.6
			var c := Vector3(gx2 - 0.8 + j * 1.6, FY, z1 - 4.4 - j * 0.7)
			kit.box(c + Vector3(-s, 0, -s), c + Vector3(s, 0.14, s), Color(0.5, 0.38, 0.22), false)
			kit.box(c + Vector3(-s, 0.14, -s), c + Vector3(s, 0.8 + 0.4 * j, s), [Color(0.72, 0.56, 0.36), Color(0.8, 0.74, 0.62), acc.lightened(0.2)][(i6 + j) % 3])
	man(Vector3(-14.0, FY, z1 - 6.6), 0.0, "work", "dock")
	man(Vector3(-3.6, FY, z1 - 6.6), 0.5, "work", "dock")
	man(Vector3(3.6, FY, z1 - 8.4), -0.8, "phone", "dock")
	man(Vector3(-11.0, FY, z0 + 12.0), PI, "work", "dock")
	man(Vector3(9.0, FY, z1 - 9.0), 0.0, "talk", "dock")
	spot(Vector3(10.4, FY, z1 - 9.6), PI, "idle", hall, "info", 14.0)
	for x: float in [-15.0, -3.0, 8.0]:
		for z: float in [z0 + 7.0, z1 - 7.0]:
			kit.glow(Vector3(x - 2.4, h - 0.4, z), Vector3(x + 2.4, h - 0.28, z + 0.35), Color(1.0, 0.96, 0.88))
	for x2: float in [-12.0, 3.0]:
		kit.lamp(Vector3(x2, 6.6, (z0 + z1) * 0.5), 20.0, 1.5, Color(1.0, 0.95, 0.86))
	if has("sort"):
		_sorting(z0, inn)
	if has("cool"):
		_cold(z0)
	if has("fix"):
		_bay(z1)
	if has("fuel"):
		_pumps(z1)
	_boxes_out(z1)
	# the gate house
	kit.box(Vector3(8.4, 0, hd - 6.4), Vector3(11.0, 2.8, hd - 3.4), wall)
	kit.pane(Vector3(8.32, 1.0, hd - 6.0), Vector3(8.38, 2.3, hd - 3.8), Color(0.2, 0.35, 0.45, 0.8), false)
	kit.box(Vector3(8.0, 2.8, hd - 6.8), Vector3(11.4, 3.0, hd - 3.0), acc)
	man(Vector3(7.4, 0.05, hd - 4.8), -PI * 0.5, "idle", "guard")
	trees(-hw + 1.0, -hw + 5.0, z1 + 4.0, hd - 5.0)

## the own trucks that belong here: at the gates with their backs to the hall, the others in the yard
func _lorries(gates: Array, z1: float, open: int) -> void:
	if not own:
		return
	var l := Haul.trucks()
	var c1 := String(Haul.co().get("body", "ea580c"))
	var c2 := String(Haul.co().get("line", "f4f5f2"))
	for i in mini(l.size(), open + 4):
		var m := String(Haul.TYPES[l[i]["t"]]["model"])
		var ln := float(VehicleCatalog.spec(m)["len"])
		var q := Vector3(gates[i], 0.05, z1 + 0.9 + ln * 0.5)
		if i >= open:
			q = Vector3(-hw + 9.0 + (i - open) * 4.4, 0.05, hd - 11.0)
			if q.x > -5.0:
				break
		# (the last gate stays free: somebody is always on the road)
		if i == open - 1:
			continue
		cars.append({"key": "h%d" % i, "pos": q, "yaw": PI, "far": true, "rec": {"model": m, "color": c1, "color2": c2}})

## the yard before the hall: lanes, stacks of containers along the fence, lorries of the customers
func _boxes_out(z1: float) -> void:
	var a := z1 + 21.0
	var e := hd - 21.0
	if e - a > 6.0:
		for sd: float in [-1.0, 1.0]:
			var z := a + 1.3
			while z < e:
				for l in 1 + rng.randi() % 3:
					var c: Color = [Color(0.72, 0.24, 0.16), Color(0.16, 0.34, 0.58), Color(0.2, 0.46, 0.34), Color(0.82, 0.6, 0.2), Color(0.55, 0.57, 0.6), acc][rng.randi() % 6]
					var x := sd * (hw - 9.6)
					kit.box(Vector3(x - 6.0, l * 2.6, z - 1.2), Vector3(x + 6.0, l * 2.6 + 2.55, z + 1.2), c, true, "metal")
					for r in 9:
						kit.box(Vector3(x - 5.4 + r * 1.3, l * 2.6 + 0.2, z + 1.2), Vector3(x - 5.1 + r * 1.3, l * 2.6 + 2.35, z + 1.24), c.darkened(0.25), false)
				z += 2.9
	for i in 6:
		kit.paint(Rect2(-2.0, z1 + 18.0 + i * (hd - z1 - 22.0) / 6.0, 0.18, (hd - z1 - 22.0) / 12.0), 0.058, WHITE)
	for i2 in 2:
		var z2 := z1 + 21.0 + i2 * 5.0
		if z2 < hd - 22.0:
			cars.append({"key": "guest%d" % i2, "pos": Vector3(-19.0 + i2 * 3.0, 0.05, z2), "yaw": PI * 0.5, "far": true, "rec": {"model": ["longhaul", "hauler"][i2], "color": ["1f4e8c", "f1f1ee"][i2], "color2": "d9dcdf"}})

func _rack_row(x: float, z0: float, z1: float, levels: int) -> void:
	for l in levels:
		var y := 0.1 + l * 1.75
		kit.box(Vector3(x - 1.1, y, z0), Vector3(x + 1.1, y + 0.1, z1), Color(0.92, 0.45, 0.1), false, "metal")
		var z := z0 + 0.9
		while z < z1 - 0.6:
			for sd: float in [-0.55, 0.55]:
				if rng.randf() < 0.8:
					var s := rng.randf_range(0.36, 0.5)
					kit.box(Vector3(x + sd - s, y + 0.1, z - s), Vector3(x + sd + s, y + 0.1 + rng.randf_range(0.6, 1.2), z + s), [Color(0.7, 0.54, 0.35), Color(0.58, 0.44, 0.28), Color(0.82, 0.76, 0.64), Color(0.25, 0.42, 0.62), acc.darkened(0.1)][rng.randi() % 5], false)
			z += 1.15
	var z2 := z0
	while z2 <= z1 + 0.01:
		for sd2: float in [-1.1, 1.1]:
			kit.beam(Vector3(x + sd2, 0.1, z2), Vector3(x + sd2, 0.3 + levels * 1.75, z2), 0.1, Color(0.12, 0.28, 0.6))
		z2 += (z1 - z0) / 4.0
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(x, 1.8, (z0 + z1) * 0.5)), Vector3(2.3, 3.6, z1 - z0))

func _forklift(q: Vector3, yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), q)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.7, -0.15)), Vector3(1.3, 0.8, 2.1), YELLOW)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 2.15, -0.1)), Vector3(1.2, 0.08, 1.6), DARK)
	for sx: float in [-0.55, 0.55]:
		for z: float in [-0.8, 0.6]:
			kit.beam(t * Vector3(sx, 1.1, z), t * Vector3(sx, 2.15, z), 0.07, DARK)
			kit.cyl(t * Vector3(sx * 1.2 - 0.1, 0.32, z), t * Vector3(sx * 1.2 + 0.1, 0.32, z), 0.32, DARK, "matte", 10)
		kit.beam(t * Vector3(sx * 0.7, 0.2, 1.0), t * Vector3(sx * 0.7, 2.7, 1.0), 0.09, STEEL)
		kit.box_t(t * Transform3D(Basis(), Vector3(sx * 0.7, 0.26, 1.6)), Vector3(0.14, 0.06, 1.2), STEEL)
	kit.box_t(t * Transform3D(Basis(), Vector3(0, 0.75, 1.6)), Vector3(1.0, 0.9, 1.0), Color(0.72, 0.56, 0.36))
	if kit.col != null:
		kit.col.add_box(kit.xf * t * Transform3D(Basis(), Vector3(0, 1.0, 0.2)), Vector3(1.4, 2.0, 3.0))

## parcels run round on belts in a hall of their own
func _sorting(z0: float, _at: int) -> void:
	var r := Rect2(22.3, z0, 16.0, 20.0)
	shell(r, 6.0, {"l": [[z0 + 8.0, z0 + 12.0, 3.4]]}, Color(0.6, 0.61, 0.62), true, false)
	kit.text("СОРТИРОВКА", Vector3(30.3, 4.6, z0 + 20.2), 0.9, WHITE, 0.0, 160.0, true)
	for i in 3:
		var x := 28.4 + i * 3.6
		kit.box(Vector3(x - 0.6, 0.5, z0 + 2.0), Vector3(x + 0.6, 0.85, z0 + 18.0), Color(0.14, 0.14, 0.16))
		for sd: float in [-0.66, 0.66]:
			kit.box(Vector3(x + sd - 0.05, 0.45, z0 + 2.0), Vector3(x + sd + 0.05, 1.0, z0 + 18.0), YELLOW, false)
		for k in 9:
			var z := z0 + 2.8 + k * 1.7 + rng.randf_range(-0.3, 0.3)
			var s := rng.randf_range(0.2, 0.38)
			kit.box(Vector3(x - s, 0.85, z - s), Vector3(x + s, 0.95 + s * 1.3, z + s), [Color(0.72, 0.56, 0.36), Color(0.82, 0.76, 0.64), Color(0.2, 0.45, 0.75)][rng.randi() % 3], false)
	for i2 in 2:
		man(Vector3(30.2 + i2 * 3.6, FY, z0 + 6.0 + i2 * 6.0), [PI * 0.5, -PI * 0.5][i2], "work", "oper")
	kit.lamp(Vector3(30.3, 5.0, z0 + 10.0), 15.0, 1.5, WHITE)

func _cold(z0: float) -> void:
	var r := Rect2(-35.3, z0, 13.0, 18.0)
	shell(r, 5.2, {"r": [[z0 + 8.0, z0 + 11.0, 2.7]]}, Color(0.75, 0.82, 0.88), true, false)
	kit.text("ХОЛОДИЛЬНИК", Vector3(-28.8, 4.0, z0 + 18.2), 0.8, Color(0.6, 0.88, 1.0), 0.0, 160.0, true)
	for x: float in [-33.4, -30.0]:
		for l in 3:
			kit.box(Vector3(x - 0.7, 0.3 + l * 1.3, z0 + 1.0), Vector3(x + 0.7, 0.38 + l * 1.3, z0 + 16.6), WHITE, false, "metal")
			for k in 9:
				if rng.randf() < 0.75:
					var z := z0 + 1.8 + k * 1.7
					kit.box(Vector3(x - 0.5, 0.38 + l * 1.3, z - 0.55), Vector3(x + 0.5, 1.1 + l * 1.3, z + 0.55), [Color(0.95, 0.55, 0.15), Color(0.3, 0.7, 0.3), Color(0.85, 0.2, 0.2), Color(0.5, 0.75, 0.9)][rng.randi() % 4], false)
		if kit.col != null:
			kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(x, 1.6, z0 + 8.8)), Vector3(1.5, 3.2, 15.8))
	for k2 in 3:
		kit.box(Vector3(-27.4 + k2 * 1.6, 4.3, z0 + 0.3), Vector3(-26.2 + k2 * 1.6, 4.9, z0 + 0.8), Color(0.8, 0.85, 0.9), false, "metal")
	kit.lamp(Vector3(-28.0, 4.2, z0 + 9.0), 12.0, 1.5, Color(0.7, 0.88, 1.0))
	steam(Vector3(-26.0, 0.2, z0 + 3.0))

func _bay(z1: float) -> void:
	var x := hw - 8.5
	kit.box(Vector3(x - 5.5, 5.0, z1 + 4.0), Vector3(x + 5.5, 5.3, z1 + 16.0), acc)
	for sx: float in [-5.2, 5.2]:
		for z: float in [z1 + 4.4, z1 + 15.6]:
			kit.cyl(Vector3(x + sx, 0, z), Vector3(x + sx, 5.0, z), 0.14, STEEL, "metal", 8, true)
	kit.text("РЕМОНТ", Vector3(x, 5.15, z1 + 16.05), 0.6, WHITE, 0.0, 110.0, true)
	cars.append({"key": "fix", "pos": Vector3(x - 1.0, 0.05, z1 + 10.0), "yaw": PI, "far": true, "rec": {"model": "hauler", "color": "8d99a6"}})
	man(Vector3(x + 1.8, 0.05, z1 + 12.0), PI * 0.5, "work", "mech")
	kit.box(Vector3(x + 3.4, 0, z1 + 6.0), Vector3(x + 4.4, 1.0, z1 + 9.0), Color(0.7, 0.12, 0.12))
	act("fixmine", Vector3(x + 2.4, 0.05, z1 + 14.0), 3.0, func() -> String:
		var c := 0
		for u: Dictionary in Haul.trucks():
			c += Haul.fix_cost(u) if Haul.idle(u) else 0
		return "Починить все грузовики на стоянке: $%s" % Life.fmt(c) if c > 0 else "Все грузовики на стоянке исправны", func() -> void:
		var done := 0
		var err := ""
		for u2: Dictionary in Haul.trucks():
			if Haul.idle(u2) and Haul.fix_cost(u2) > 0:
				var e := Haul.fix(int(u2["id"]))
				err = e if e != "" else err
				done += 1 if e == "" else 0
		GameWorld.instance.hud.notify(err if err != "" else ("Отремонтировано грузовиков: %d" % done if done > 0 else "Все грузовики на стоянке исправны"), 2.5))

func _pumps(z1: float) -> void:
	var q := Vector3(-hw + 13.0, 0, z1 + 9.0)
	kit.box(q + Vector3(-5.0, 4.6, -3.0), q + Vector3(5.0, 4.9, 3.0), wall)
	kit.box(q + Vector3(-5.05, 4.55, 2.96), q + Vector3(5.05, 4.95, 3.1), acc, false)
	for sx: float in [-3.4, 3.4]:
		kit.cyl(q + Vector3(sx, 0, 0), q + Vector3(sx, 4.6, 0), 0.16, STEEL, "metal", 8, true)
		kit.box(q + Vector3(sx * 0.5 - 0.35, 0, -0.3), q + Vector3(sx * 0.5 + 0.35, 1.8, 0.3), acc.lightened(0.1))
		kit.glow(q + Vector3(sx * 0.5 - 0.24, 1.2, 0.3), q + Vector3(sx * 0.5 + 0.24, 1.55, 0.32), Color(0.5, 0.95, 0.7))
	act("pump", q + Vector3(0, 0, 3.4), 4.0, func() -> String: return "Заправиться бесплатно" if GameWorld.instance.player.vehicle != null else "", func() -> void:
		var v := GameWorld.instance.player.vehicle
		if v != null and absf(v.speed) < 2.0:
			v.refuel_full()
			GameWorld.instance.hud.notify("Полный бак.", 2.0))
