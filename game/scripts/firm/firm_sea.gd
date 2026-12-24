class_name FirmSea
extends FirmMore
## The enterprises on the water: the cargo port on the quay (cranes, stacks, warehouses, cars for export, dry dock, fuel)
## and the yacht club at the marina (club rooms, restaurant, yacht salon, yard, berths, regattas, excursions).

const CONC := Color(0.52, 0.52, 0.51)
const YELLOW := Color(0.95, 0.78, 0.12)

func make() -> void:
	match kind:
		"port": _port()
		"yacht": _club()

func _ground(tone: Color) -> void:
	var ap := float(p["apron"])
	kit.box(Vector3(-hw, -0.8, -hd), Vector3(hw, 0.04, hd), tone)
	kit.paint(Rect2(-7.0, hd - 0.02, 14.0, ap), 0.05, ASPHALT)
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(0, -0.2, hd + ap * 0.5)), Vector3(14.0, 0.48, ap))

# ================================================================== the port
func _port() -> void:
	_ground(CONC)
	var ink := Color(0.93, 0.93, 0.9)
	# the lane of the lorries, the edge, the fence on the street side
	kit.paint(Rect2(-hw, -12.2, w, 6.4), 0.052, ASPHALT)
	for z: float in [-12.2, -5.9]:
		kit.paint(Rect2(-hw, z, w, 0.14), 0.056, YELLOW)
	for k in 22:
		kit.paint(Rect2(-hw + 2.0 + k * 10.0, -9.1, 4.0, 0.14), 0.056, ink)
	for sd: float in [-1.0, 1.0]:
		var x0 := 8.0 if sd > 0.0 else -hw
		var x1 := hw if sd > 0.0 else -8.0
		kit.box(Vector3(x0, 0, hd - 0.25), Vector3(x1, 0.5, hd), CONC.darkened(0.2))
		for y: float in [1.0, 1.6, 2.2]:
			kit.beam(Vector3(x0, y, hd - 0.12), Vector3(x1, y, hd - 0.12), 0.05, STEEL)
		var x := x0
		while x <= x1:
			kit.beam(Vector3(x, 0.5, hd - 0.12), Vector3(x, 2.3, hd - 0.12), 0.1, STEEL)
			x += 4.8
		if kit.col != null:
			kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3((x0 + x1) * 0.5, 1.2, hd - 0.12)), Vector3(x1 - x0, 2.4, 0.2))
	pylon()
	var gate := street()
	_gate()
	var mid := chain(gate, [Vector3(4.0, 0.05, 4.0), Vector3(4.0, 0.05, -4.0)])
	_port_office(mid)
	info["cranes"] = []
	var rows := [[-66.0, -16.0], [12.0, 44.0]]
	for i in 2:
		var c := (float(rows[i][0]) + float(rows[i][1])) * 0.5
		if n("box") > i:
			_stacks(rows[i][0], rows[i][1], i)
			var cr := PortCrane.new()
			cr.setup(kit, Vector3(c, 0, 0), [Color(0.12, 0.36, 0.68), acc][i], i * 2)
			(info["cranes"] as Array).append(cr)
			kit.lamp(Vector3(c, 16.0, -8.0), 34.0, 1.6, Color(1.0, 0.9, 0.7))
			var where := Vector3(c - 9.0, 0.05, -4.2)
			var f := kit.xf
			var me := id
			if kit.col != null:
				act("crane%d" % i, where, 2.0, "Кабина крана: поработать крановщиком ($%d за контейнер)" % CraneJob.PAY, func() -> void: CraneJob.start(cr, me, f * where))
			var at := chain(mid, [Vector3(c, 0.05, -4.4)])
			spot(Vector3(c + 5.0, 0.05, -4.6), PI, "talk", at, "sea", 16.0)
			man(Vector3(c + 3.0, 0.05, -5.0), PI, "wave", "dock")
			man(Vector3(c - 5.0, 0.05, -5.2), PI * 0.5, "work", "dock")
			man(Vector3(c - 12.0, 0.05, -4.6), 0.0, "phone", "oper")
		else:
			kit.paint(Rect2(float(rows[i][0]), -1.0, float(rows[i][1]) - float(rows[i][0]), 13.0), 0.045, CONC.darkened(0.12))
	for i2 in n("store"):
		_store(48.0 + i2 * 23.0, i2, mid)
	if has("auto"):
		_cars_out(mid)
	if has("dock"):
		_repair(mid)
	if has("fuel"):
		_fuel()

func _gate() -> void:
	kit.box(Vector3(7.4, 0, hd - 5.0), Vector3(10.0, 2.9, hd - 1.6), wall)
	kit.pane(Vector3(7.32, 1.0, hd - 4.6), Vector3(7.38, 2.3, hd - 2.0), Color(0.2, 0.35, 0.45, 0.8), false)
	kit.box(Vector3(7.0, 2.9, hd - 5.4), Vector3(10.4, 3.1, hd - 1.2), acc)
	for sd: float in [-1.0, 1.0]:
		kit.beam(Vector3(sd * 6.6, 0, hd - 1.0), Vector3(sd * 6.6, 6.4, hd - 1.0), 0.4, acc)
		if kit.col != null:
			kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(sd * 6.6, 3.2, hd - 1.0)), Vector3(0.5, 6.4, 0.5))
	kit.box(Vector3(-6.8, 5.6, hd - 1.3), Vector3(6.8, 7.2, hd - 0.7), DARK, false, "gloss")
	kit.text(String(b["name"]).to_upper(), Vector3(0, 6.4, hd - 0.68), 1.1, light.lerp(WHITE, 0.6), 0.0, 420.0, true, 12.8)
	kit.text(String(b["name"]).to_upper(), Vector3(0, 6.4, hd - 1.32), 1.1, light.lerp(WHITE, 0.6), PI, 420.0, true, 12.8)
	kit.box_t(Transform3D(Basis(Vector3(0, 0, 1), 1.2), Vector3(5.4, 3.4, hd - 2.4)), Vector3(5.4, 0.14, 0.14), Color(0.9, 0.2, 0.15))
	man(Vector3(6.2, 0.05, hd - 3.0), PI * 0.5, "idle", "guard")

func _port_office(mid: int) -> void:
	shell(Rect2(-107, -4, 20, 15), 4.0, {"f": [[-98.6, -95.4, 2.7]]}, Color(0.5, 0.52, 0.54))
	doors(-97.0, 11.0)
	block(-107, -87, -4, 11, 4.35, 2, 3.3)
	# the tower from which one sees every ship
	kit.box(Vector3(-105.5, 10.9, -2.5), Vector3(-98.5, 17.0, 4.5), wall)
	kit.box(Vector3(-106.6, 17.0, -3.6), Vector3(-97.4, 19.6, 5.6), Color(0.14, 0.2, 0.27), true, "gloss")
	kit.box(Vector3(-107.0, 19.6, -4.0), Vector3(-97.0, 20.0, 6.0), acc)
	kit.beam(Vector3(-102, 20, 1), Vector3(-102, 26.0, 1), 0.18, STEEL)
	kit.ball(Vector3(-102, 26.1, 1), Vector3.ONE * 0.25, Color(1.0, 0.2, 0.15), "glow")
	board(Vector3(-97.0, 9.4, 11.3), 18.0, 1.3)
	var way := chain(mid, [Vector3(-10.0, 0.05, 13.6), Vector3(-97.0, 0.05, 13.6), Vector3(-97.0, FY, 8.6)])
	counter(-104.0, -99.0, 2.6)
	man(Vector3(-101.5, FY, 1.6), 0.0, "idle", "admin")
	for i in 3:
		desk(Vector3(-94.6 + i * 2.7, FY, -1.6), PI, "")
	screen(Vector3(-93.0, 2.6, -3.7), Vector2(3.4, 1.7))
	kit.box(Vector3(-106.4, 1.7, -3.86), Vector3(-96.4, 3.4, -3.78), DARK, false)
	live(Vector3(-101.4, 2.9, -3.6), 0.34, Color(0.5, 0.95, 0.7), 8.0, func() -> String:
		return "%s %d / %d" % [Lang.t("Груз в порту и в пути:"), Harbour.used(), Harbour.room()])
	live(Vector3(-101.4, 2.2, -3.6), 0.34, Color(0.95, 0.85, 0.5), 8.0, func() -> String:
		var q := Harbour.ideas(1)
		return Lang.t("Нет выгодных сделок") if q.is_empty() else "%s: %s → %s" % [Lang.t(String(Harbour.GOODS[q[0][0]][0])), Lang.t(Harbour.place_name(q[0][1])), Lang.t(Harbour.place_name(q[0][2]))])
	office(Vector3(-97.0, FY, 5.2))
	if own:
		act("trade", Vector3(-101.5, FY, 4.2), 1.8, "Торговля и заказы порта", func() -> void: GameWorld.instance.hud.open_phone("firm", "trade"))
	spot(Vector3(-101.5, FY, 4.0), PI, "talk", way, "info", 14.0)
	spot(Vector3(-91.0, FY, 7.0), PI, "phone", way, "wait", 16.0)
	kit.plant(Vector3(-88.4, FY, 9.6), true)
	kit.plant(Vector3(-106.0, FY, 9.6), true)
	kit.lamp(Vector3(-97, 3.4, 4), 15.0, 1.2, light)

## containers in the yard: four rows, two or three high
func _stacks(x0: float, x1: float, seed_: int) -> void:
	var cols := int((x1 - x0) / 12.6)
	var pad := (x1 - x0 - cols * 12.6) * 0.5
	for i in cols:
		for j in 4:
			var h := 2
			for l in h + int((i * 7 + j * 3 + seed_) % 5 == 0 and j == 3):
				var c: Color = PortCrane.COLORS[(i * 5 + j * 3 + l * 2 + seed_) % PortCrane.COLORS.size()]
				var q := Vector3(x0 + pad + 0.25 + i * 12.6, 0.05 + l * 2.59, 0.75 + j * 2.8)
				kit.box(q, q + PortCrane.BOX, c)
				for z: float in [q.z - 0.03, q.z + PortCrane.BOX.z]:
					for k in 6:
						kit.box(Vector3(q.x + 0.6 + k * 2.0, q.y + 0.15, z), Vector3(q.x + 1.3 + k * 2.0, q.y + 2.4, z + 0.03), c.darkened(0.2), false)

func _store(x0: float, i: int, mid: int) -> void:
	var x1 := x0 + 20.0
	var z0 := -4.4
	var z1 := 13.0
	var h := 7.0
	var c := (x0 + x1) * 0.5
	kit.flat(Rect2(x0, z0, 20, z1 - z0), FY, Color(0.46, 0.46, 0.45), "matte", 0.5)
	kit.wall_x(x0, x1, z1, h, wall, [], 0.3)
	kit.wall_z(z0, z1, x0, h, wall, [], 0.3)
	kit.wall_z(z0, z1, x1, h, wall, [], 0.3)
	kit.wall_x(x0, x1, z0, h, wall, [[c - 6.0, c + 6.0, 5.2]], 0.3)
	kit.box(Vector3(x0 - 0.4, h, z0 - 0.4), Vector3(x1 + 0.4, h + 0.4, z1 + 0.4), wall.darkened(0.25))
	kit.box(Vector3(x0 - 0.42, h - 0.7, z0 - 0.2), Vector3(x1 + 0.42, h - 0.1, z0 - 0.16), acc, false)
	kit.box(Vector3(c - 6.0, 4.7, z0 - 0.1), Vector3(c + 6.0, 5.2, z0 + 0.35), STEEL, false)
	kit.text("СКЛАД %d" % (i + 1), Vector3(c, 6.05, z0 - 0.18), 0.9, WHITE, PI, 260.0, true)
	kit.text("СКЛАД %d" % (i + 1), Vector3(c, 5.0, z1 + 0.18), 1.2, WHITE, 0.0, 260.0, true)
	kit.inside.append(AABB(Vector3(x0, -0.5, z0), Vector3(20, h, z1 - z0)))
	# shelves with crates
	for sx: float in [x0 + 1.4, x1 - 1.4]:
		for l in 3:
			kit.box(Vector3(sx - 1.0, 0.1 + l * 2.0, z0 + 3.6), Vector3(sx + 1.0, 0.2 + l * 2.0, z1 - 0.8), Color(0.9, 0.45, 0.12), l == 0, "metal")
			for k in 6:
				if rng.randf() < 0.82:
					var z := z0 + 4.4 + k * 2.05
					var s := rng.randf_range(0.55, 0.85)
					kit.box(Vector3(sx - s, 0.2 + l * 2.0, z - s), Vector3(sx + s, 0.2 + l * 2.0 + s * 1.7, z + s), [Color(0.66, 0.5, 0.32), Color(0.55, 0.42, 0.28), Color(0.78, 0.72, 0.6), acc.darkened(0.1)][rng.randi() % 4], false)
		for z2: float in [z0 + 3.6, (z0 + z1) * 0.5 + 1.4, z1 - 0.8]:
			for sx2: float in [-1.0, 1.0]:
				kit.beam(Vector3(sx + sx2, 0.1, z2), Vector3(sx + sx2, 6.0, z2), 0.1, Color(0.15, 0.3, 0.6))
		if kit.col != null:
			kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(sx, 3.0, (z0 + z1) * 0.5 + 1.4)), Vector3(2.1, 6.0, z1 - z0 - 4.4))
	# a fork-lift
	var f := Vector3(c + 2.0, FY, z0 + 5.0)
	kit.box(f + Vector3(-0.7, 0.3, -1.2), f + Vector3(0.7, 1.1, 0.9), YELLOW)
	kit.box(f + Vector3(-0.62, 2.1, -0.9), f + Vector3(0.62, 2.2, 0.7), DARK, false)
	for q: Vector2 in [Vector2(-0.58, -0.8), Vector2(0.58, -0.8), Vector2(-0.58, 0.6), Vector2(0.58, 0.6)]:
		kit.beam(f + Vector3(q.x, 1.1, q.y), f + Vector3(q.x, 2.1, q.y), 0.07, DARK)
		kit.cyl(f + Vector3(q.x * 1.15 - 0.12, 0.35, q.y), f + Vector3(q.x * 1.15 + 0.12, 0.35, q.y), 0.35, DARK, "matte", 10)
	for sx3: float in [-0.4, 0.4]:
		kit.box(f + Vector3(sx3 - 0.08, 0.3, 0.9), f + Vector3(sx3 + 0.08, 0.38, 2.2), STEEL, false)
		kit.beam(f + Vector3(sx3, 0.2, 1.0), f + Vector3(sx3, 2.6, 1.0), 0.09, STEEL)
	kit.box(f + Vector3(-0.6, 0.38, 1.0), f + Vector3(0.6, 1.4, 2.1), Color(0.66, 0.5, 0.32), false)
	var at := chain(mid, [Vector3(c, 0.05, -5.0), Vector3(c, FY, 1.0)])
	spot(Vector3(c - 2.4, FY, 5.0), 0.0, "idle", at, "info", 12.0)
	man(Vector3(c - 3.4, FY, 0.6), 0.6, "work", "dock")
	man(Vector3(c + 3.4, FY, 8.4), 2.2, "phone", "dock")
	for z3: float in [0.0, 8.0]:
		kit.glow(Vector3(c - 2.0, h - 0.3, z3), Vector3(c + 2.0, h - 0.2, z3 + 0.3), Color(1.0, 0.96, 0.88))
	kit.lamp(Vector3(c, 5.6, 4.0), 17.0, 1.3, Color(1.0, 0.95, 0.85))

func _cars_out(mid: int) -> void:
	var x0 := 94.0
	kit.paint(Rect2(x0 - 0.6, -4.8, 15.4, 20.0), 0.05, ASPHALT)
	var l: Array = Dealers.catalogue()
	var mine_: Array = AutoBrand.models().map(func(m: Variant) -> String: return String(m["id"]) if m is Dictionary else String(m)) if AutoBrand.has_brand() else []
	mine_ = mine_.filter(func(m: String) -> bool: return VehicleCatalog.all().has(m))
	for k in 6:
		var z := -3.0 + k * 3.0
		for x: float in [x0 + 3.0, x0 + 10.6]:
			kit.paint(Rect2(x - 2.7, z - 1.4, 5.4, 0.1), 0.055, WHITE)
			if own and cars.size() < 9 and rng.randf() < 0.85:
				var m: String = mine_[rng.randi() % mine_.size()] if not mine_.is_empty() else String(l[rng.randi() % l.size()])
				cars.append({"key": "x%d" % cars.size(), "pos": Vector3(x, 0.05, z), "yaw": PI * 0.5, "far": true, "rec": {"model": m, "color": Color.from_hsv(rng.randf(), 0.5, rng.randf_range(0.3, 0.95)).to_html(false)}})
	kit.beam(Vector3(x0 - 1.4, 0, -4.6), Vector3(x0 - 1.4, 4.0, -4.6), 0.14, STEEL)
	kit.box(Vector3(x0 - 3.0, 3.0, -4.7), Vector3(x0 + 0.2, 4.4, -4.5), acc, false)
	kit.text("ЭКСПОРТ МАШИН", Vector3(x0 - 1.4, 3.7, -4.74), 0.4, WHITE, PI, 90.0, true, 3.0)
	kit.text("ЭКСПОРТ МАШИН", Vector3(x0 - 1.4, 3.7, -4.46), 0.4, WHITE, 0.0, 90.0, true, 3.0)
	var at := chain(mid, [Vector3(x0 + 6.8, 0.05, -5.0)])
	spot(Vector3(x0 + 6.8, 0.05, -3.6), 0.0, "phone", at, "car", 14.0)
	man(Vector3(x0 + 6.8, 0.05, 2.0), 0.0, "phone", "oper")
	if own:
		act("export", Vector3(x0 - 1.4, 0.05, -5.6), 2.0, "Отправить машины своих заводов", func() -> void: GameWorld.instance.hud.open_phone("firm", "trade"))

## a shed for the repairs with a screw taller than a man in front of it
func _repair(mid: int) -> void:
	var x0 := -84.0
	var x1 := -70.0
	kit.wall_x(x0, x1, 12.0, 7.6, wall, [], 0.3)
	kit.wall_z(0.0, 12.0, x0, 7.6, wall, [], 0.3)
	kit.wall_z(0.0, 12.0, x1, 7.6, wall, [], 0.3)
	kit.wall_x(x0, x1, 0.0, 7.6, wall, [[x0 + 2.0, x1 - 2.0, 6.0]], 0.3)
	kit.box(Vector3(x0 - 0.4, 7.6, -0.5), Vector3(x1 + 0.4, 8.0, 12.4), wall.darkened(0.25))
	kit.flat(Rect2(x0, 0, 14, 12), FY, Color(0.4, 0.4, 0.41), "matte", 0.4)
	kit.text("РЕМОНТНЫЙ ДОК", Vector3((x0 + x1) * 0.5, 6.8, -0.2), 0.8, WHITE, PI, 220.0, true, 12.0)
	kit.inside.append(AABB(Vector3(x0, -0.5, 0), Vector3(14, 8, 12)))
	var c := Vector3((x0 + x1) * 0.5, 2.6, 6.0)
	var bronze := Color(0.72, 0.52, 0.22)
	kit.cyl(c + Vector3(0, 0, -0.7), c + Vector3(0, 0, 0.7), 0.55, bronze, "metal", 14)
	for k in 5:
		var a := TAU * k / 5.0
		var t := Transform3D(Basis(Vector3(0, 0, 1), a) * Basis(Vector3.UP, 0.7), c + Vector3(-sin(a), cos(a), 0) * 1.35)
		kit.box_t(t, Vector3(1.0, 1.9, 0.12), bronze, false, "metal")
	for sx: float in [-1.0, 1.0]:
		kit.beam(c + Vector3(sx * 1.6, -2.5, -0.9), c + Vector3(0, -0.5, -0.9), 0.2, DARK)
		kit.beam(c + Vector3(sx * 1.6, -2.5, 0.9), c + Vector3(0, -0.5, 0.9), 0.2, DARK)
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), c + Vector3(0, -0.6, 0)), Vector3(3.6, 4.4, 1.8))
	kit.beam(Vector3(x0 + 1.0, 6.8, 3.0), Vector3(x1 - 1.0, 6.8, 3.0), 0.4, YELLOW)
	kit.box(Vector3(x0 + 0.5, FY, 10.4), Vector3(x1 - 0.5, 1.0, 11.6), Color(0.5, 0.36, 0.22))
	for k2 in 7:
		kit.box(Vector3(x0 + 1.2 + k2 * 1.8, 1.0, 10.8), Vector3(x0 + 1.9 + k2 * 1.8, 1.25 + 0.1 * (k2 % 3), 11.3), [DARK, STEEL, Color(0.7, 0.2, 0.12)][k2 % 3], false)
	man(c + Vector3(-2.6, -2.55, -0.4), -PI * 0.5, "work", "mech")
	man(Vector3(x1 - 3.0, FY, 9.4), 0.0, "work", "mech")
	var at := chain(mid, [Vector3((x0 + x1) * 0.5, 0.05, -3.0)])
	spot(Vector3((x0 + x1) * 0.5 + 1.0, 0.05, -1.6), 0.0, "idle", at, "info", 12.0)
	kit.lamp(Vector3((x0 + x1) * 0.5, 6.0, 4.0), 14.0, 1.2, Color(1.0, 0.95, 0.85))
	if own:
		act("fix", Vector3(x0 + 3.0, 0.05, -1.4), 2.2, "Осмотреть и починить свои корабли", func() -> void: _fix_all())

static func _fix_all() -> void:
	var wd := GameWorld.instance
	var items := []
	for u: Dictionary in Fleet.fleet() + Fleet.yachts():
		if float(u["cond"]) > 97.0:
			continue
		var i := int(u["id"])
		items.append({"text": "«%s»: состояние %d %%" % [u["nm"], int(float(u["cond"]))], "price": Fleet.fix_cost(u), "act": func() -> void:
			var e := Fleet.fix(i)
			wd.hud.notify(e if e != "" else "Готово: корабль как новый.")
			wd.hud.close_menu()})
	if items.is_empty():
		wd.hud.notify("Все ваши корабли в порядке.")
		return
	items.append({"text": "Закрыть", "act": func() -> void: wd.hud.close_menu()})
	wd.hud.open_menu("Ремонтный док", items)

func _fuel() -> void:
	for k in 3:
		var c := Vector3(-103.0 + k * 7.6, 0, -13.2 + 0.0)
		kit.cyl(c, c + Vector3(0, 5.4, 0), 3.0, Color(0.9, 0.91, 0.9), "matte", 20, true)
		kit.cyl(c + Vector3(0, 5.4, 0), c + Vector3(0, 6.0, 0), 2.6, Color(0.8, 0.81, 0.8), "matte", 20)
		kit.cyl(c + Vector3(0, 3.6, 0), c + Vector3(0, 4.2, 0), 3.03, acc, "matte", 20)
		if kit.col != null:
			kit.col.add_cyl(kit.xf * c, 3.0, 5.6)
		kit.beam(c + Vector3(0, 0.5, -3.4), c + Vector3(3.8, 0.5, -3.4), 0.25, STEEL)
	kit.box(Vector3(-83.0, 0, -15.6), Vector3(-81.6, 2.0, -14.8), Color(0.85, 0.2, 0.12))
	kit.text("ТОПЛИВО", Vector3(-82.3, 1.5, -14.76), 0.3, WHITE, 0.0, 50.0, true)
	man(Vector3(-80.6, 0.05, -14.6), PI, "work", "tech")

# ================================================================== the yacht club
func _club() -> void:
	_ground(GRASS)
	pylon()
	var gate := street()
	kit.paint(Rect2(-7.0, 2.0, 14.0, hd - 2.0), 0.052, ASPHALT)
	kit.paint(Rect2(-29.0, -1.6, 58.0, 5.0), 0.054, PAVE)
	parked(-17.0, 12.0, 6, PI * 0.5)
	trees(12.0, 29.0, 8.0, 38.0)
	trees(-29.5, -24.5, 6.0, 38.0)
	# the club house: white, with a blue band and a mast
	var z0 := -28.0
	shell(Rect2(-26, z0, 36, 26), 5.2, {"f": [[-9.8, -6.2, 3.0]], "b": [[-24.0, -20.4, 3.0], [-4.0, 6.0, 3.0]]}, Color(0.55, 0.4, 0.26))
	doors(-8.0, -2.0, 3.6, 3.0)
	kit.box(Vector3(-22, 5.55, -24), Vector3(6, 8.8, -6), wall)
	kit.box(Vector3(-22.1, 6.3, -24.1), Vector3(6.1, 8.0, -5.9), Color(0.14, 0.22, 0.32), false, "gloss")
	kit.box(Vector3(-22.6, 8.8, -24.6), Vector3(6.6, 9.1, -5.4), acc)
	kit.beam(Vector3(-24.0, 5.5, -4.0), Vector3(-24.0, 20.0, -4.0), 0.22, WHITE)
	kit.beam(Vector3(-27.0, 15.0, -4.0), Vector3(-21.0, 15.0, -4.0), 0.14, WHITE)
	for k in 9:
		kit.box(Vector3(-24.0 + k * 0.3, 19.2 - k * 1.0, -4.04), Vector3(-23.4 + k * 0.3, 19.8 - k * 1.0, -3.98), [Color(0.85, 0.1, 0.1), Color(0.1, 0.3, 0.8), Color(0.95, 0.8, 0.1), WHITE][k % 4], false)
	board(Vector3(-8.0, 4.7 + 2.4, -5.4), 20.0, 1.4)
	var inn := chain(gate, [Vector3(4.0, 0.05, 20.0), Vector3(-8.0, 0.05, 0.6), Vector3(-8.0, FY, -5.0), Vector3(-8.0, FY, -12.0)])
	counter(-12.0, -4.0, -9.4)
	man(Vector3(-8.0, FY, -10.4), 0.0, "idle", "admin")
	kit.text(String(b["name"]), Vector3(-8.0, 4.0, z0 + 0.4), 0.9, light.lerp(WHITE, 0.5), 0.0, 60.0, true, 12.0)
	# cups in a case, a wheel on the wall
	kit.box(Vector3(2.0, FY, -4.2), Vector3(8.4, 0.9, -3.0), Color(0.35, 0.22, 0.13))
	kit.pane(Vector3(2.0, 0.9, -4.2), Vector3(8.4, 2.0, -3.0), Color(0.6, 0.8, 0.9, 0.18), false)
	for k2 in 5:
		var g := Vector3(2.9 + k2 * 1.2, 0.9, -3.6)
		kit.cyl(g, g + Vector3(0, 0.35, 0), 0.06, GOLD_C, "metal", 8)
		kit.cyl(g + Vector3(0, 0.35, 0), g + Vector3(0, 0.75 + 0.1 * (k2 % 2), 0), 0.2, GOLD_C, "metal", 10)
	for k3 in 8:
		var a := TAU * k3 / 8.0
		kit.beam(Vector3(-15.0, 3.0, z0 + 0.3), Vector3(-15.0 + cos(a) * 1.1, 3.0 + sin(a) * 1.1, z0 + 0.3), 0.08, Color(0.45, 0.28, 0.14), "matte")
		var a2 := TAU * (k3 + 1) / 8.0
		kit.beam(Vector3(-15.0 + cos(a) * 0.85, 3.0 + sin(a) * 0.85, z0 + 0.3), Vector3(-15.0 + cos(a2) * 0.85, 3.0 + sin(a2) * 0.85, z0 + 0.3), 0.1, Color(0.45, 0.28, 0.14), "matte")
	office(Vector3(-10.4, FY, -7.6))
	spot(Vector3(-6.4, FY, -7.8), PI, "talk", inn, "info", 14.0)
	var back := chain(inn, [Vector3(-14.6, FY, -13.0), Vector3(-22.2, FY, -25.0), Vector3(-22.2, 0.05, -31.0)])
	_rooms(inn)
	_terrace(inn, z0)
	_salon(gate)
	if has("fix"):
		_yard_shed()
	kit.lamp(Vector3(-8, 4.4, -8), 16.0, 1.2, light)
	_boardwalk(back)
	_pier()

const GOLD_C := Color(0.85, 0.66, 0.2)

## the club rooms on the left: with armchairs, a fire and a bar when they have been furnished
func _rooms(inn: int) -> void:
	kit.wall_z(-28.0, -15.5, -13.0, 5.2, wall.lightened(0.1), [[-19.4, -16.6, 3.0]])
	if not has("lounge"):
		for x: float in [-23.0, -18.0]:
			sofa(Vector3(x, FY, -18.0), 0.0, Color(0.3, 0.35, 0.42))
		return
	kit.paint(Rect2(-25.4, -27.4, 12.0, 11.6), FY + 0.012, Color(0.32, 0.09, 0.11))
	var leather := Color(0.36, 0.2, 0.12)
	var at := chain(inn, [Vector3(-14.0, FY, -18.0), Vector3(-17.0, FY, -19.0)])
	sofa(Vector3(-20.0, FY, -17.0), PI, leather)
	sofa(Vector3(-23.6, FY, -20.0), PI * 0.5, leather)
	kit.box(Vector3(-21.0, FY, -20.6), Vector3(-19.2, 0.5, -19.4), Color(0.28, 0.17, 0.1))
	spot(Vector3(-20.4, FY, -17.2), 0.0, "sit", at, "eat", 30.0)
	spot(Vector3(-23.6, FY, -20.0), -PI * 0.5, "sit", at, "info", 30.0)
	# the fire
	kit.box(Vector3(-25.8, FY, -25.0), Vector3(-25.0, 4.6, -22.0), Color(0.4, 0.38, 0.36))
	kit.box(Vector3(-25.0, 0.3, -24.4), Vector3(-24.96, 1.5, -22.6), DARK, false)
	for k in 5:
		kit.glow(Vector3(-24.99, 0.35, -24.2 + k * 0.3), Vector3(-24.92, 0.7 + 0.18 * ((k * 2) % 3), -24.0 + k * 0.3), Color(1.0, 0.5, 0.12))
	kit.lamp(Vector3(-23.6, 1.4, -23.4), 8.0, 1.2, Color(1.0, 0.55, 0.2))
	counter(-19.5, -14.0, -25.6, FY, Color(0.3, 0.18, 0.1))
	for k2 in 9:
		kit.box(Vector3(-19.2 + k2 * 0.6, 1.5 + 0.7 * (k2 % 2), -27.7), Vector3(-19.05 + k2 * 0.6, 1.9 + 0.7 * (k2 % 2), -27.5), Color.from_hsv(k2 * 0.13, 0.7, 0.7), false, "gloss")
	man(Vector3(-16.8, FY, -26.6), 0.0, "idle", "barman")
	act("bar", Vector3(-16.8, FY, -24.2), 1.9, "Бар клуба" + ("" if own else " — $35"), func() -> void: FirmBuild.treat(0 if own else 35, 25.0, "Ром на льду и солёные орехи", "drink", 2.5))
	act("circle", Vector3(-20.2, FY, -21.6), 1.8, "Поговорить с членами клуба", talk)

static var _met := -1
## members know what is wanted where: a tip for the trade by sea, once a day a new friend for the trade skill
static func talk() -> void:
	var wd := GameWorld.instance
	var who: String = ["Адмирал Кросс", "Мадам Вальдес", "Дон Рамиро", "Сеньора Бланко"][Game.day % 4]
	var q := Harbour.ideas(1)
	if Game.day % 3 == 0 or q.is_empty():
		var best := ""
		var v := 0.0
		for k: String in Firm.ORDER:
			var x := float((Firm.st()["market"] as Dictionary).get(k, 1.0))
			if x > v:
				v = x
				best = k
		wd.hud.subtitle(who, Lang.t("Говорят, сейчас лучше всего идут дела здесь: %s. Спрос %d %%.") % [Lang.t(String(Firm.KINDS[best]["name"])).to_lower(), int(v * 100.0)], Color(1.0, 0.86, 0.6), 7.0)
	else:
		wd.hud.subtitle(who, Lang.t("Мой капитан везёт товар «%s»: %s → %s. Там за него сейчас хорошо платят.") % [Lang.t(String(Harbour.GOODS[q[0][0]][0])), Lang.t(Harbour.place_name(q[0][1])), Lang.t(Harbour.place_name(q[0][2]))], Color(1.0, 0.86, 0.6), 7.0)
	if _met != Game.day:
		_met = Game.day
		Progress.add_xp(40, "biz")
		Progress.train("trade", 0.35)

func _terrace(inn: int, z0: float) -> void:
	kit.flat(Rect2(-12.0, -39.0, 22.0, 11.0), FY, Color(0.62, 0.47, 0.32), "matte", 0.4)
	for x: float in [-12.0, 10.0]:
		kit.pane(Vector3(x - 0.04, FY, -39.0), Vector3(x + 0.04, 1.1, z0), Color(0.6, 0.8, 0.9, 0.3))
	kit.pane(Vector3(-12.0, FY, -39.04), Vector3(10.0, 1.1, -38.96), Color(0.6, 0.8, 0.9, 0.3))
	if not has("food"):
		return
	var at := chain(inn, [Vector3(1.0, FY, -16.0), Vector3(1.0, FY, -26.6), Vector3(1.0, FY, -31.0)])
	for q: Vector2 in [Vector2(-8.6, -31.6), Vector2(-3.6, -35.6), Vector2(4.6, -35.6), Vector2(-9.0, -36.4)]:
		table(Vector3(q.x, FY, q.y), at)
		IsleBuild._umbrella(kit, Vector3(q.x, FY, q.y), acc)
	for q2: Vector2 in [Vector2(-9.0, -18.0), Vector2(-9.0, -23.0), Vector2(-4.0, -20.6)]:
		table(Vector3(q2.x, FY, q2.y), at)
	counter(3.4, 9.0, -20.0)
	man(Vector3(6.0, FY, -21.2), 0.0, "work", "cook")
	man(Vector3(2.4, FY, -32.0), PI, "idle", "waiter")
	act("food", Vector3(6.0, FY, -18.4), 2.2, "«Кают-компания»: обед" + ("" if own else " — $70"), func() -> void: FirmBuild.treat(0 if own else 70, 70.0, "Лобстер и белое вино", "eat", 3.0))
	kit.lamp(Vector3(-2, 3.4, -33), 15.0, 1.1, light)

func _salon(gate: int) -> void:
	if not has("sale"):
		return
	kit.flat(Rect2(12.0, -21.0, 17.0, 19.0), FY, Color(0.7, 0.72, 0.74), "gloss", 0.5)
	glass_room(Rect2(12.0, -21.0, 17.0, 19.0), 5.6, 3.0)
	board(Vector3(20.5, 6.6, -1.7), 15.0, 0.9)
	kit.text("САЛОН ЯХТ", Vector3(20.5, 5.0, -1.72), 0.55, WHITE, 0.0, 160.0, true)
	for q: Array in [["mako", Vector3(15.6, FY + 0.5, -14.0), "f4f4f2"], ["mako", Vector3(25.6, FY + 0.5, -14.6), "1d3a6b"], ["jetski", Vector3(16.0, FY + 0.35, -6.4), "e0452b"], ["jetski", Vector3(25.4, FY + 0.35, -6.4), "16a085"]]:
		LifeInteriors.show_car(kit.root, {"model": q[0], "color": q[2], "color2": "f0f0f0"}, q[1], 0.35)
		var c: Vector3 = q[1]
		kit.box(Vector3(c.x - 1.0, 0.0, c.z - 1.6), Vector3(c.x + 1.0, 0.3, c.z + 1.6), DARK, true, "gloss")
	# the big ones as models under glass
	kit.box(Vector3(18.6, FY, -11.6), Vector3(22.6, 0.95, -9.6), WHITE)
	Late.of("FirmYard").yacht(kit, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(20.6, 1.15, -10.6)), 0.3, WHITE, false)
	var at := chain(gate, [Vector3(20.5, 0.05, 1.0), Vector3(20.5, FY, -5.4)])
	spot(Vector3(20.5, FY, -8.6), 0.0, "idle", at, "car", 16.0)
	spot(Vector3(22.6, FY, -13.0), -PI * 0.5, "talk", at, "car", 16.0)
	man(Vector3(18.4, FY, -4.2), 0.4, "idle", "seller")
	act("salon", Vector3(20.6, FY, -8.4), 2.2, "Купить катер или яхту", salon)
	kit.lamp(Vector3(20.5, 4.6, -11), 14.0, 1.3, Color(1.0, 0.97, 0.9))

static func salon() -> void:
	var wd := GameWorld.instance
	var items := []
	for m: String in ["jetski", "mako"]:
		items.append({"text": "%s, стоит у марины" % VehicleCatalog.spec(m)["name"], "price": int(int(VehicleCatalog.spec(m)["price"]) * 0.94), "act": func() -> void:
			if Game.spend(int(int(VehicleCatalog.spec(m)["price"]) * 0.94), "Салон яхт"):
				Game.add_owned_vehicle(m, Color("f4f4f2"), Color("1d3a6b"))
				wd.hud.close_menu()
				wd.hud.notify("Куплено! Лодка записана на вас.")})
	for t: String in ["yacht", "yacht_xl"]:
		items.append({"text": "%s. %s" % [Sea.TYPES[t]["name"], Sea.TYPES[t]["text"]], "price": Fleet.price(t, "new"), "act": func() -> void:
			var e := Fleet.buy(t, "new")
			wd.hud.close_menu()
			wd.hud.notify(e if e != "" else "Яхта ваша! Она стоит в порту Сан-Мирадо.", 5.0)})
	items.append({"text": "Закрыть", "act": func() -> void: wd.hud.close_menu()})
	wd.hud.open_menu("Салон яхт", items)

## the shed where hulls are painted
func _yard_shed() -> void:
	var c := 20.5
	kit.flat(Rect2(12, -39, 17, 15), FY, Color(0.5, 0.5, 0.49), "matte", 0.4)
	for x: float in [12.3, 28.7]:
		for z: float in [-38.6, -31.5, -24.4]:
			kit.beam(Vector3(x, 0, z), Vector3(x, 7.0, z), 0.3, STEEL)
			if kit.col != null:
				kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(x, 3.5, z)), Vector3(0.4, 7.0, 0.4))
	kit.box(Vector3(11.6, 7.0, -39.4), Vector3(29.4, 7.4, -23.6), acc.darkened(0.2))
	for z2: float in [-34.6, -28.4]:
		kit.beam(Vector3(c - 1.6, 0.1, z2), Vector3(c - 0.7, 1.4, z2), 0.2, DARK)
		kit.beam(Vector3(c + 1.6, 0.1, z2), Vector3(c + 0.7, 1.4, z2), 0.2, DARK)
	Late.of("FirmYard").yacht(kit, Transform3D(Basis(), Vector3(c, 1.8, -31.5)), 1.0, WHITE, true)
	man(Vector3(c - 3.4, FY, -30.0), -PI * 0.5, "work", "mech")
	man(Vector3(c + 3.4, FY, -33.0), PI * 0.5, "work", "mech")
	kit.lamp(Vector3(c, 6.0, -31), 13.0, 1.1, Color(1.0, 0.95, 0.85))
	if own:
		act("fix", Vector3(c - 4.0, FY, -26.0), 2.0, "Осмотреть и починить свои корабли", func() -> void: _fix_all())

## over the sand to the pier of the marina
func _boardwalk(from: int) -> void:
	var mr := SeaRun.marina()
	var f := Land.frame(id).affine_inverse()
	var x := (f * Vector3(mr.x, 0, mr.z)).x
	var end := (f * Vector3(mr.x - 32.0, 0, mr.z)).z
	var pts := [Vector3(x, 0.09, -hd + 6.0)]
	var z := -hd - 6.0
	while z > end:
		pts.append(Vector3(x, _over(x, z), z))
		z -= 8.0
	pts.append(Vector3(x, 1.41 - float((p["pos"] as Vector3).y), end))
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var e: Vector3 = pts[i + 1]
		var t := Transform3D(Basis.looking_at(e - a), (a + e) * 0.5 - Vector3(0, 0.15, 0))
		kit.box_t(t, Vector3(4.0, 0.3, a.distance_to(e) + 0.1), WOOD, true)
		kit.beam(a + Vector3(2.0, 0, 0), a + Vector3(2.0, 1.0, 0), 0.12, WHITE, "matte")
		kit.beam(a + Vector3(-2.0, 0, 0), a + Vector3(-2.0, 1.0, 0), 0.12, WHITE, "matte")
		for sx: float in [-2.0, 2.0]:
			kit.beam(a + Vector3(sx, 0.95, 0), e + Vector3(sx, 0.95, 0), 0.06, WOOD, "matte")
	chain(from, [pts[0], pts[pts.size() / 2]])

func _over(x: float, z: float) -> float:
	var q := Land.frame(id) * Vector3(x, 0, z)
	return maxf(GameWorld.gen_ref.height_at(q.x, q.z), 1.4) - float((p["pos"] as Vector3).y) + 0.12

## the end of the pier: the members' berths, the start of the regatta, the excursion boat
func _pier() -> void:
	var f := Land.frame(id).affine_inverse()
	var o := f * SeaRun.marina()
	var y := o.y + 1.4
	var sea_y := o.y
	var zc := o.z - 118.5                       # (the last three metres of the old pier)
	var free_ := 0
	for i in n("dock"):
		var sd := 1.0 if i == 0 else -1.0
		kit.box(Vector3(minf(o.x + sd * 3.0, o.x + sd * 78.0), y - 0.4, zc - 1.5), Vector3(maxf(o.x + sd * 3.0, o.x + sd * 78.0), y, zc + 1.5), Color(0.74, 0.7, 0.62))
		for k in 5:
			var x := o.x + sd * (10.0 + k * 16.0)
			kit.box(Vector3(x - 1.0, y - 0.4, zc - 24.0), Vector3(x + 1.0, y, zc - 1.5), Color(0.74, 0.7, 0.62))
			kit.cyl(Vector3(x, sea_y - 8.0, zc - 23.6), Vector3(x, y + 0.9, zc - 23.6), 0.25, WHITE, "matte", 8)
			kit.glow(Vector3(x - 0.15, y + 0.9, zc - 23.75), Vector3(x + 0.15, y + 1.1, zc - 23.45), light)
			for sx: float in [-1.0, 1.0]:
				if rng.randf() < 0.82:
					var big := rng.randf_range(1.0, 1.55)
					Late.of("FirmYard").yacht(kit, Transform3D(Basis(Vector3.UP, PI if rng.randf() < 0.6 else 0.0), Vector3(x + sx * 4.4, sea_y, zc - 12.5)), big, [WHITE, WHITE, acc, Color(0.12, 0.16, 0.25), Color(0.9, 0.86, 0.75)][rng.randi() % 5], rng.randf() < 0.45)
				else:
					free_ += 1
	info["free"] = free_
	var end := Vector3(o.x, y, zc)
	kit.beam(end + Vector3(1.2, 0, 1.0), end + Vector3(1.2, 4.2, 1.0), 0.14, WHITE, "matte")
	kit.box(end + Vector3(-0.4, 3.0, 0.94), end + Vector3(2.8, 4.1, 1.06), acc, false)
	for yaw: float in [0.0, PI]:
		kit.text(String(b["name"]), end + Vector3(1.2, 3.55, 1.0 + (0.08 if yaw == 0.0 else -0.08)), 0.42, WHITE, yaw, 90.0, true, 3.0)
	var me := id
	if kit.col == null:
		return
	if has("race"):
		man(end + Vector3(-1.0, 0, 0.6), PI * 0.5, "wave", "host")
		act("race", end + Vector3(0, 0, -0.6), 2.0, "Регата вокруг буёв" + ("" if own else ": взнос $%d" % SeaRun.FEE), func() -> void: _to_sea("race", me))
		act("race2", Vector3(-12.6, FY, -6.6), 1.6, "Участвовать в регате", func() -> void: _to_sea("race", me))
	if has("tour"):
		man(end + Vector3(1.0, 0, 6.6), -PI * 0.5, "talk", "guide")
		act("tour", end + Vector3(0, 0, 5.6), 2.0, "Морская экскурсия" + ("" if own else " — $90"), func() -> void: _to_sea("tour", me))
		act("tour2", Vector3(-3.4, FY, -6.6), 1.6, "Морская экскурсия", func() -> void: _to_sea("tour", me))

static func _to_sea(what: String, id_: String) -> void:
	if not SeaRun.can():
		GameWorld.instance.hud.notify("Сейчас нельзя.")
		return
	var c := 0 if Land.owned(id_) else (SeaRun.FEE if what == "race" else 90)
	if c > 0 and not Game.spend(c, "Яхт-клуб"):
		GameWorld.instance.hud.notify("Не хватает денег")
		return
	SeaRun.begin(what, id_)
