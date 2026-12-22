class_name FactoryBuild
extends RefCounted
## The works from their record: halls with moving lines (a car on every station in the state it really is in there),
## robots, presses, a paint booth, the crane with the engine, workers, the lot with finished cars and the lorry.

const FORE := 26.0
const FY := 0.06
const STEP := 9.0            # from station to station
const LINE := 11.0           # from line to line
const HW := 33.0             # half the length of a hall

static func halls(b: Dictionary) -> Array:
	return [-HW - 1.0, HW + 1.0] if String(b["size"]) == "l" else [0.0]

static func depth(b: Dictionary) -> float:
	return 24.0 if String(b["size"]) == "s" else 46.0

static func per_hall(b: Dictionary) -> int:
	return 2 if String(b["size"]) == "s" else 4

## the middle of a line: x of its hall, z of the belt
static func line_at(b: Dictionary, p: Dictionary, k: int) -> Vector3:
	var z1 := float(p["d"]) * 0.5 - FORE
	return Vector3(halls(b)[k / per_hall(b)], FY, z1 - 6.6 - (k % per_hall(b)) * LINE)

static func build(kit: BuildKit, b: Dictionary, p: Dictionary, own: bool, id: String) -> Dictionary:
	var wal := Color(String(b["look"]["wall"]))
	var acc := Color(String(b["look"]["accent"]))
	var w := float(p["w"])
	var d := float(p["d"])
	var z1 := d * 0.5 - FORE
	var D := depth(b)
	var z0 := z1 - D
	var H := 9.0
	DealerBuild.ground(kit, p, acc, Color(0.27, 0.27, 0.28))
	var info := {"robots": [], "cranes": [], "lines": [], "belts": [], "sparks": [], "doors": []}
	var hs := halls(b)
	for hx: float in hs:
		_hall(kit, b, hx, z0, z1, H, wal, acc)
	if hs.size() > 1:
		kit.box(Vector3(-1.0, 0, z0 + 0.4), Vector3(1.0, H - 0.6, z1 - 0.4), wal.darkened(0.2))
	for k in (b["lines"] as Array).size():
		_line(kit, info, line_at(b, p, k), k, int(b["lines"][k]["tech"]), acc)
	for k2 in range((b["lines"] as Array).size(), per_hall(b) * hs.size()):
		# room for another line: only marked on the floor
		var c := line_at(b, p, k2)
		kit.paint(Rect2(c.x - 31.0, c.z - 1.7, 62.0, 0.12), FY + 0.006, Color(0.85, 0.7, 0.1))
		kit.paint(Rect2(c.x - 31.0, c.z + 1.6, 62.0, 0.12), FY + 0.006, Color(0.85, 0.7, 0.1))
		kit.text("Место для линии %d" % (k2 + 1), c + Vector3(0, 2.2, 0), 0.8, Color(0.8, 0.8, 0.82), 0.0, 40.0)
		kit.box(c + Vector3(-1.5, 0, -0.1), c + Vector3(1.5, 0.9, 0.1), Color(0.85, 0.7, 0.1))
	# name on the front, pylon
	var nm := String(b["name"])
	var hx0: float = hs[0]
	kit.box(Vector3(hx0 - 11.0, H - 0.2, z1 + 0.2), Vector3(hx0 + 11.0, H + 2.4, z1 + 0.45), acc, false)
	kit.text(nm, Vector3(hx0, H + 1.1, z1 + 0.5), 1.7, Color.WHITE if acc.get_luminance() < 0.6 else Color(0.08, 0.08, 0.1), 0.0, 420.0, true, 20.0)
	DealerBuild.pylon(kit, p, nm, "АВТОЗАВОД", acc)
	_plants(kit, b, z0, d, acc, wal, w, H, hs)
	# control room beside the entrance
	var cx: float = hs[0] - 14.0
	kit.pane(Vector3(cx - 4.0, FY, z1 - 3.8), Vector3(cx + 4.0, 3.0, z1 - 3.72))
	kit.box(Vector3(cx - 4.0, 3.0, z1 - 3.9), Vector3(cx + 4.0, 3.15, z1 - 0.3), Color(0.2, 0.2, 0.22), false)
	DealerBuild.desk(kit, Vector3(cx, FY, z1 - 1.9), acc)
	if own:
		kit.point("desk", Vector3(cx + 5.2, FY, z1 - 2.4), 2.2, "Управление заводом", func() -> void: GameWorld.instance.empire.open_desk(id))
	info["z1"] = z1
	info["z0"] = z0
	return info

static func _hall(kit: BuildKit, b: Dictionary, hx: float, z0: float, z1: float, h: float, wal: Color, acc: Color) -> void:
	var r := Rect2(hx - HW, z0, HW * 2.0, z1 - z0)
	kit.flat(r, FY, Color(0.5, 0.51, 0.52), "gloss")
	kit.inside.append(AABB(Vector3(r.position.x, 0, z0), Vector3(r.size.x, h, r.size.y)))
	var inner := wal.lightened(0.25)
	# front: a glazed band to look in, the entrance in the middle
	for sp in [[hx - HW, hx - 2.2], [hx + 2.2, hx + HW]]:
		kit.box(Vector3(float(sp[0]), 0, z1 - 0.12), Vector3(float(sp[1]), 1.0, z1 + 0.12), wal.darkened(0.25))
		kit.pane(Vector3(float(sp[0]), 1.0, z1 - 0.03), Vector3(float(sp[1]), 3.6, z1 + 0.03), Color(0.5, 0.65, 0.75, 0.22))
		kit.box(Vector3(float(sp[0]), 3.6, z1 - 0.12), Vector3(float(sp[1]), h, z1 + 0.12), wal)
		var x := float(sp[0])
		while x < float(sp[1]) + 0.01:
			kit.box(Vector3(x - 0.12, 0, z1 - 0.16), Vector3(x + 0.12, h, z1 + 0.18), wal.darkened(0.35), false)
			x += (float(sp[1]) - float(sp[0])) / 5.0
	kit.box(Vector3(hx - 2.2, 3.2, z1 - 0.12), Vector3(hx + 2.2, h, z1 + 0.12), wal)
	for sd: float in [-1.0, 1.0]:
		kit.slide(Vector3(hx - 2.2 if sd < 0 else hx, FY, z1 + 0.05), Vector3(hx if sd < 0 else hx + 2.2, 3.2, z1 + 0.1), Vector3(sd * 2.1, 0, 0), Color(0.5, 0.68, 0.78, 0.3), "glass", 4.5)
		# side walls with a gate for the finished cars at the end of the lines (+X)
		var sx := hx + sd * HW
		kit.wall_z(z0, z1, sx, h, wal, [], 0.24)
		kit.box(Vector3(sx - sd * 0.16, 0.0, z0 + 0.1), Vector3(sx - sd * 0.13, h - 0.1, z1 - 0.1), inner, false)
	kit.wall_x(hx - HW, hx + HW, z0, h, wal, [], 0.24)
	kit.box(Vector3(hx - HW + 0.1, 0, z0 + 0.13), Vector3(hx + HW - 0.1, h - 0.1, z0 + 0.16), inner, false)
	var n := roundi((z1 - z0) / 11.0)
	# roof with strips of skylights
	for k in n:
		var a := lerpf(z0, z1, float(k) / n)
		var e := lerpf(z0, z1, (k + 1.0) / n)
		kit.box(Vector3(hx - HW - 0.2, h, a + 1.0), Vector3(hx + HW + 0.2, h + 0.3, e - 1.0), wal.darkened(0.45))
		kit.pane(Vector3(hx - HW - 0.2, h + 0.1, a - 1.0 if k > 0 else a), Vector3(hx + HW + 0.2, h + 0.2, a + 1.0), Color(0.75, 0.88, 0.95, 0.4))
		# trusses and lamps along the line
		for q in 7:
			var tx := hx - HW + 4.7 + q * 9.45
			kit.beam(Vector3(tx, h - 0.5, a), Vector3(tx, h - 0.5, e), 0.14, Color(0.3, 0.31, 0.33))
		kit.glow(Vector3(hx - HW + 3.0, h - 0.9, (a + e) * 0.5 - 0.15), Vector3(hx + HW - 3.0, h - 0.8, (a + e) * 0.5 + 0.15), Color(0.95, 0.97, 1.0))
	kit.pane(Vector3(hx - HW - 0.2, h + 0.1, z1 - 1.0), Vector3(hx + HW + 0.2, h + 0.2, z1 + 0.2), Color(0.75, 0.88, 0.95, 0.4))
	for lx: float in [-20.0, 0.0, 20.0]:
		for lz: float in ([0.5] if z1 - z0 < 30.0 else [0.25, 0.75]):
			kit.lamp(Vector3(hx + lx, h - 2.0, lerpf(z0, z1, lz)), 20.0, 1.5, Color(1.0, 0.98, 0.93))
	kit.glow(Vector3(hx - HW, h - 0.25, z1 + 0.13), Vector3(hx + HW, h - 0.1, z1 + 0.18), acc)

## the belt and the seven stations
static func _line(kit: BuildKit, info: Dictionary, c: Vector3, k: int, tech: int, acc: Color) -> void:
	kit.box(c + Vector3(-31.5, -0.05, -1.5), c + Vector3(31.5, 0.12, 1.5), Color(0.16, 0.16, 0.17))
	for sd: float in [-1.0, 1.0]:
		kit.box(c + Vector3(-31.5, 0.0, sd * 1.62 - 0.12), c + Vector3(31.5, 0.14, sd * 1.62 + 0.12), Color(0.85, 0.68, 0.1), false)
		kit.paint(Rect2(c.x - 31.5, c.z + sd * 4.6 - 0.05, 63.0, 0.1), FY + 0.006, Color(0.9, 0.9, 0.88))
	var x := -31.0
	while x < 31.0:
		kit.box(c + Vector3(x, 0.12, -1.45), c + Vector3(x + 0.08, 0.135, 1.45), Color(0.32, 0.32, 0.34), false, "metal")
		x += 1.5
	for s in 7:
		var q := c + Vector3(-27.0 + s * STEP, 0, 0)
		kit.box(q + Vector3(-0.9, 4.2, -0.05), q + Vector3(0.9, 4.75, 0.05), acc.darkened(0.45), false)
		for yaw: float in [0.0, PI]:
			kit.text("%d. %s" % [s + 1, Factory.STATIONS[s]], q + Vector3(0, 4.47, 0.07 if yaw == 0.0 else -0.07), 0.36, Color.WHITE, yaw, 45.0, true, 1.7)
		for px: float in [-1.0, 1.0]:
			kit.beam(q + Vector3(px * 0.85, 4.7, 0), q + Vector3(px * 0.85, 8.2, 0), 0.05, Color(0.3, 0.3, 0.32))
		match s:
			0:
				for sz: float in [-1.0, 1.0]:
					_robot(kit, info, q + Vector3(0.6 * sz, 0, sz * 2.6), -sz, k, s, acc, true)
					if tech == 0:
						kit.box(q + Vector3(-2.4, 0, sz * 3.6 - 0.4), q + Vector3(-0.9, 1.0, sz * 3.6 + 0.4), Color(0.35, 0.37, 0.4), true, "metal")
				# panels waiting on a rack
				for j in 5:
					kit.box(q + Vector3(-3.6, 0.2, 2.9 + j * 0.16), q + Vector3(-1.6, 1.4, 2.94 + j * 0.16), Color(0.72, 0.74, 0.77), false, "metal")
			1:
				# the booth: glass sides, white light
				for sz2: float in [-1.0, 1.0]:
					kit.pane(q + Vector3(-3.4, 0, sz2 * 2.2 - 0.04), q + Vector3(3.4, 2.9, sz2 * 2.2 + 0.04), Color(0.75, 0.88, 0.98, 0.22))
					kit.glow(q + Vector3(-3.2, 2.7, sz2 * 1.9 - 0.08), q + Vector3(3.2, 2.8, sz2 * 1.9 + 0.08), Color(0.9, 0.95, 1.0))
					_robot(kit, info, q + Vector3(sz2 * 1.5, 0, sz2 * 1.75), -sz2, k, s, Color(0.9, 0.9, 0.92), false) if tech >= 1 else null
				kit.box(q + Vector3(-3.5, 2.9, -2.3), q + Vector3(3.5, 3.1, 2.3), Color(0.88, 0.89, 0.9), false)
				kit.cyl(q + Vector3(0, 3.1, 0), q + Vector3(0, 9.4, 0), 0.45, Color(0.7, 0.72, 0.74), "metal", 12)
			2:
				# the crane that lowers the engine
				for px2: float in [-2.6, 2.6]:
					kit.box(q + Vector3(px2 - 0.12, 0, -2.4), q + Vector3(px2 + 0.12, 3.9, -2.16), acc, true, "metal")
					kit.box(q + Vector3(px2 - 0.12, 0, 2.16), q + Vector3(px2 + 0.12, 3.9, 2.4), acc, true, "metal")
				kit.box(q + Vector3(-2.75, 3.7, -0.15), q + Vector3(2.75, 3.95, 0.15), acc, false, "metal")
				kit.beam(q + Vector3(-2.6, 3.8, -2.3), q + Vector3(-2.6, 3.8, 2.3), 0.2, acc)
				kit.beam(q + Vector3(2.6, 3.8, -2.3), q + Vector3(2.6, 3.8, 2.3), 0.2, acc)
				var m := MeshBuilder.new()
				m.col = Color(0.1, 0.1, 0.11)
				m.add_cylinder(Vector3(0, 0.3, 0), Vector3(0, 2.4, 0), 0.02, 0.02, 5)
				m.col = Color(0.62, 0.64, 0.67)
				m.add_box(Vector3(-0.38, -0.25, -0.3), Vector3(0.38, 0.12, 0.3), true)
				m.col = Color(0.75, 0.15, 0.1)
				m.add_box(Vector3(-0.34, 0.12, -0.22), Vector3(0.34, 0.24, 0.22), true)
				m.col = Color(0.2, 0.2, 0.22)
				m.add_cylinder(Vector3(0.38, -0.05, 0), Vector3(0.5, -0.05, 0), 0.16, 0.16, 10)
				(info["cranes"] as Array).append({"n": kit.part(m, q + Vector3(-1.2, 2.3, 0), "metal"), "line": k, "y": q.y + 2.3})
				for j2 in 3:
					kit.box(q + Vector3(-1.2 + j2 * 1.1, 0.0, 3.1), q + Vector3(-0.5 + j2 * 1.1, 0.75, 3.8), Color(0.55, 0.57, 0.6), j2 == 1, "metal")
			3:
				for j3 in 4:
					kit.box(q + Vector3(-2.2 + j3 * 1.1, 0.4, -3.9), q + Vector3(-1.6 + j3 * 1.1, 0.6, -3.3), Color(0.12, 0.12, 0.14), false)
					kit.box(q + Vector3(-2.2 + j3 * 1.1, 0.6, -3.9), q + Vector3(-1.6 + j3 * 1.1, 1.25, -3.75), Color(0.12, 0.12, 0.14), false)
				kit.box(q + Vector3(-2.5, 0.0, -4.0), q + Vector3(2.5, 0.4, -3.2), Color(0.8, 0.45, 0.12))
			4:
				for j4 in 4:
					for j5 in 3:
						kit.cyl(q + Vector3(-1.9 + j4 * 0.95, 0.24 * j5, 3.5), q + Vector3(-1.9 + j4 * 0.95, 0.24 * j5 + 0.22, 3.5), 0.33, Color(0.06, 0.06, 0.07), "matte", 14)
				_robot(kit, info, q + Vector3(-0.4, 0, 2.5), -1.0, k, s, acc, false) if tech >= 2 else null
				_robot(kit, info, q + Vector3(-0.4, 0, -2.5), 1.0, k, s, acc, false) if tech >= 2 else null
			5:
				# an arch of light shows every scratch
				for j6 in 3:
					var ax := -1.8 + j6 * 1.8
					for sz3: float in [-1.0, 1.0]:
						kit.box(q + Vector3(ax - 0.1, 0, sz3 * 2.1 - 0.1), q + Vector3(ax + 0.1, 2.6, sz3 * 2.1 + 0.1), Color(0.85, 0.86, 0.88))
						kit.glow(q + Vector3(ax - 0.05, 0.3, sz3 * 1.98 - 0.02), q + Vector3(ax + 0.05, 2.4, sz3 * 1.98 + 0.02), Color.WHITE)
					kit.box(q + Vector3(ax - 0.1, 2.5, -2.2), q + Vector3(ax + 0.1, 2.7, 2.2), Color(0.85, 0.86, 0.88), false)
					kit.glow(q + Vector3(ax - 0.05, 2.46, -1.9), q + Vector3(ax + 0.05, 2.5, 1.9), Color.WHITE)
			6:
				kit.paint(Rect2(q.x - 3.0, q.z - 1.45, 7.0, 2.9), 0.19, Color(0.2, 0.5, 0.25))
				kit.box(q + Vector3(2.9, 0, -2.5), q + Vector3(3.2, 1.2, -2.1), Color(0.25, 0.26, 0.28), true, "metal")
				kit.glow(q + Vector3(2.92, 1.2, -2.45), q + Vector3(3.18, 1.3, -2.15), Color(0.2, 1.0, 0.35))
	(info["lines"] as Array).append({"at": c, "cars": {}})

static func _robot(kit: BuildKit, info: Dictionary, at: Vector3, side: float, line: int, st: int, c: Color, spark: bool) -> void:
	var base := MeshBuilder.new()
	base.col = Color(0.2, 0.2, 0.22)
	base.add_cylinder(Vector3.ZERO, Vector3(0, 0.35, 0), 0.38, 0.34, 12)
	base.col = c
	base.add_box(Vector3(-0.22, 0.35, -0.25), Vector3(0.22, 0.85, 0.25), true)
	var b0 := kit.part(base, at)
	b0.visibility_range_end = 75.0
	if kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), at + Vector3(0, 0.6, 0)), Vector3(0.7, 1.2, 0.7))
	var a1 := MeshBuilder.new()
	a1.col = c
	a1.add_box(Vector3(-0.1, 0, -0.12), Vector3(0.1, 1.25, 0.12), true)
	a1.col = Color(0.2, 0.2, 0.22)
	a1.add_cylinder(Vector3(-0.16, 1.25, 0), Vector3(0.16, 1.25, 0), 0.16, 0.16, 10)
	var arm := kit.part(a1, Vector3(0, 0.75, 0), "matte", b0)
	arm.visibility_range_end = 75.0
	var a2 := MeshBuilder.new()
	a2.col = c
	a2.add_box(Vector3(-0.08, -0.08, 0), Vector3(0.08, 0.08, 1.1), true)
	a2.col = Color(0.15, 0.15, 0.17)
	a2.add_cylinder(Vector3(0, 0, 1.1), Vector3(0, 0, 1.4), 0.05, 0.02, 8)
	var fore := kit.part(a2, Vector3(0, 1.25, 0), "matte", arm)
	fore.visibility_range_end = 75.0
	b0.rotation.y = PI if side < 0.0 else 0.0
	var r := {"b": b0, "a": arm, "f": fore, "line": line, "st": st, "ph": (line * 1.7 + st * 0.9 + side), "y0": b0.rotation.y}
	if spark:
		var sm := MeshBuilder.new()
		sm.col = Color(1.0, 0.92, 0.6)
		for k in 7:
			var an := TAU * k / 7.0
			sm.add_box_t(Transform3D(Basis(Vector3(cos(an), sin(an * 2.0), sin(an)).normalized(), an), Vector3(cos(an) * 0.1, sin(an * 1.7) * 0.1, sin(an) * 0.1)), Vector3(0.012, 0.012, 0.16))
		sm.add_sphere(Vector3.ZERO, Vector3(0.05, 0.05, 0.05), 6, 4)
		var sp := kit.part(sm, Vector3(0, 0, 1.45), "glow", fore)
		sp.visibility_range_end = 60.0
		r["spark"] = sp
	(info["robots"] as Array).append(r)

static func _plants(kit: BuildKit, b: Dictionary, z0: float, d: float, acc: Color, wal: Color, w: float, h: float, hs: Array) -> void:
	var back := -d * 0.5 + 1.6
	var deep := z0 - back - 3.0
	if deep < 8.0:
		deep = 8.0
	var x := -w * 0.5 + 4.0
	for r in Factory.PLANT_ORDER:
		if not Factory.has(b, r):
			continue
		match String(r):
			"ware":
				kit.box(Vector3(x, 0, back), Vector3(x + 26.0, 7.0, back + deep), wal.darkened(0.1))
				for k in 4:
					kit.box(Vector3(x + 2.0 + k * 6.0, 0, back + deep), Vector3(x + 6.0 + k * 6.0, 4.0, back + deep + 0.08), acc.darkened(0.3), false)
				kit.text("СКЛАД", Vector3(x + 13.0, 5.6, back + deep + 0.1), 1.3, Color.WHITE, 0.0, 160.0)
				x += 28.0
			"lab":
				kit.box(Vector3(x, 0, back), Vector3(x + 13.0, 10.5, back + minf(deep, 13.0)), Color(0.82, 0.84, 0.87))
				for f in 3:
					kit.box(Vector3(x - 0.05, 1.2 + f * 3.3, back - 0.05), Vector3(x + 13.05, 3.0 + f * 3.3, back + minf(deep, 13.0) + 0.05), Color(0.16, 0.26, 0.36), false, "gloss")
				kit.text("ИНЖЕНЕРНЫЙ ЦЕНТР", Vector3(x + 6.5, 10.0, back + minf(deep, 13.0) + 0.1), 0.8, Color(0.1, 0.12, 0.16), 0.0, 160.0, false, 12.0)
				x += 15.0
			"paint":
				kit.box(Vector3(x, 0, back), Vector3(x + 13.0, 6.5, back + minf(deep, 12.0)), Color(0.9, 0.9, 0.92))
				for k2 in 3:
					kit.cyl(Vector3(x + 2.5 + k2 * 4.0, 6.5, back + 4.0), Vector3(x + 2.5 + k2 * 4.0, 13.0, back + 4.0), 0.7, Color(0.8, 0.25, 0.2) if k2 == 1 else Color(0.85, 0.86, 0.88), "metal", 12)
				kit.text("ОКРАСОЧНАЯ", Vector3(x + 6.5, 5.4, back + minf(deep, 12.0) + 0.1), 1.0, Color(0.1, 0.12, 0.16), 0.0, 160.0)
				x += 15.0
			"canteen":
				kit.box(Vector3(x, 0, back), Vector3(x + 13.0, 4.0, back + minf(deep, 10.0)), Color(0.85, 0.75, 0.55))
				kit.box(Vector3(x + 1.0, 1.0, back + minf(deep, 10.0)), Vector3(x + 9.0, 2.8, back + minf(deep, 10.0) + 0.05), Color(0.2, 0.3, 0.38), false, "gloss")
				kit.text("СТОЛОВАЯ", Vector3(x + 6.5, 3.4, back + minf(deep, 10.0) + 0.1), 0.7, Color(0.3, 0.15, 0.05), 0.0, 120.0)
				x += 15.0
			"solar":
				for hx: float in hs:
					for k3 in 12:
						for j in int(depth(b) / 11.0):
							var c := Vector3(hx - 29.0 + k3 * 5.2, h + 0.9, z0 + 5.5 + j * 11.0)
							kit.box_t(Transform3D(Basis(Vector3.RIGHT, 0.35), c), Vector3(4.6, 0.08, 2.6), Color(0.06, 0.1, 0.25), false, "gloss")

## finished cars on the lot before the halls, the lorry with its load
static func cars(b: Dictionary, p: Dictionary, _info: Dictionary) -> Array:
	var out := []
	var z := float(p["d"]) * 0.5 - 8.5
	var spots := []
	for k in 12:
		for sd: float in [-1.0, 1.0]:
			var x := sd * (15.5 + k * 3.1) if sd < 0 else 11.5 + k * 3.1
			if absf(x) < float(p["w"]) * 0.5 - 10.0:
				spots.append(Vector3(x, 0.045, z))
	var hx: float = halls(b).back()
	var tx := minf(hx + HW + 5.5, float(p["w"]) * 0.5 - 4.2)
	var tz := float(p["d"]) * 0.5 - 17.0
	out.append({"key": "truck", "pos": Vector3(tx, 0.05, tz), "yaw": PI, "rec": {"model": "hauler", "color": String(b["look"]["accent"]), "color2": "e5e5e5"}, "far": true})
	var i := 0
	for m in b["store"]:
		var md := AutoBrand.model(String(m))
		for n in mini(int(b["store"][m]["n"]), 24):
			if i >= mini(spots.size(), 18):
				return out
			var c: String = String(md.get("c1", "b01418")) if n % 3 == 0 else String(AutoBrand.COLORS[(n * 5 + i) % AutoBrand.COLORS.size()])
			out.append({"key": "lot%d" % i, "pos": spots[i], "yaw": PI, "rec": {"model": String(m), "color": c, "color2": String(md.get("c2", "e5e5e5"))}, "far": true})
			i += 1
	return out

static func people(b: Dictionary, p: Dictionary, info: Dictionary) -> Array:
	var out := []
	var left := int(b["staff"]["worker"])
	var lines: Array = b["lines"]
	for s: int in [3, 2, 0, 4, 5]:
		for k in lines.size():
			if left <= 0 or String(lines[k]["m"]) == "" or not bool(lines[k]["on"]):
				continue
			var t := int(lines[k]["tech"])
			if (s in [0] and t >= 1) or (s == 4 and t >= 2) or (s == 2 and t >= 3):
				continue
			var c := line_at(b, p, k) + Vector3(-27.0 + s * STEP, 0, 0)
			for sz: float in [-1.0, 1.0]:
				if left <= 0:
					break
				left -= 2
				out.append({"pos": c + Vector3(-0.7 * sz, 0, sz * 2.0), "yaw": 0.0 if sz > 0.0 else PI, "anim": "work" if s != 5 else "phone", "role": "worker", "key": "w%d_%d_%d" % [k, s, int(sz)], "f": 0.25})
	if int(b["staff"]["eng"]) > 0:
		var cx: float = halls(b)[0] - 14.0
		out.push_front({"pos": Vector3(cx, FY, float(info["z1"]) - 2.75), "yaw": PI, "anim": "sit", "role": "office", "key": "eng", "f": 0.4})
	return out

# ------------------------------------------------------------------ the line moves
static func animate(s: Dictionary, b: Dictionary, id: String, delta: float) -> void:
	var info: Dictionary = s["info"]
	info["t"] = float(info.get("t", 0.0)) + delta
	info["rt"] = float(info.get("rt", 0.0)) - delta
	var fresh := false
	if float(info["rt"]) <= 0.0:
		info["rt"] = 0.12
		Factory.run(id)
		fresh = true
	var kit: BuildKit = s["kit"]
	var t := float(info["t"])
	var works := []
	for k in (info["lines"] as Array).size():
		var l: Dictionary = b["lines"][k]
		var on := Factory.why_idle(b, l) == "" if fresh or not info.has("on%d" % k) else bool(info["on%d" % k])
		info["on%d" % k] = on
		works.append(on)
		_cars_on(kit, info["lines"][k], l, delta)
	for r in info["robots"]:
		if not bool(works[int(r["line"])]):
			if r.has("spark"):
				(r["spark"] as Node3D).visible = false
			continue
		var ph := t * (0.8 + 0.12 * (int(r["st"]) % 3)) + float(r["ph"])
		(r["b"] as Node3D).rotation.y = float(r["y0"]) + 0.55 * sin(ph)
		(r["a"] as Node3D).rotation.x = 0.35 + 0.22 * sin(ph * 1.7)
		(r["f"] as Node3D).rotation.x = 0.25 + 0.3 * sin(ph * 1.3 + 1.0)
		if r.has("spark"):
			(r["spark"] as Node3D).visible = sin(ph * 1.7) > 0.1 and fmod(t * 17.0 + float(r["ph"]), 1.0) < 0.6
	for c in info["cranes"]:
		var line: Dictionary = b["lines"][int(c["line"])]
		var here := (line["wip"] as Array).any(func(w: Dictionary) -> bool: return int(w["s"]) == 2)
		var down := clampf((float(line["done"]) - 0.25) / 0.35, 0.0, 1.0) if here else 0.0
		var n: Node3D = c["n"]
		n.position.y = float(c["y"]) - 1.55 * smoothstep(0.0, 1.0, down)
		n.visible = float(line["done"]) < 0.7 or not here

static func _cars_on(kit: BuildKit, li: Dictionary, l: Dictionary, delta: float) -> void:
	var have: Dictionary = li["cars"]
	var seen := {}
	for w in l["wip"]:
		if AutoBrand.model(String(w["m"])).is_empty():
			continue        # (a design that is not there any more)
		var k := int(w.get("k", 0))
		seen[k] = true
		var st := int(w["s"])
		var goal := (li["at"] as Vector3).x - 27.0 + st * STEP
		if not have.has(k):
			var n := stage_car(String(w["m"]), String(w["c"]), st)
			n.position = (li["at"] as Vector3) + Vector3(-27.0 + st * STEP - (4.5 if st == 0 and float(l["done"]) < 0.2 else 0.0), 0.12, 0)
			n.rotation.y = -PI * 0.5
			kit.root.add_child(n)
			have[k] = {"n": n, "s": st}
		var c: Dictionary = have[k]
		var node: Node3D = c["n"]
		node.position.x = move_toward(node.position.x, goal, delta * maxf(2.4, absf(goal - node.position.x) * 0.4) * EmpireCheat.speed())
		if int(c["s"]) != st and absf(goal - node.position.x) < 0.3:
			# at the new station: what has been done to it there shows when the work is half done
			if float(l["done"]) > 0.45 or st > int(c["s"]) + 1:
				var m := stage_car(String(w["m"]), String(w["c"]), st)
				m.transform = node.transform
				kit.root.add_child(m)
				node.queue_free()
				have[k] = {"n": m, "s": st}
	for k2 in have.keys():
		if not seen.has(k2):
			var nn: Node3D = have[k2]["n"]
			nn.position.x += delta * 4.0
			if nn.position.x > (li["at"] as Vector3).x + 32.0:
				nn.queue_free()
				have.erase(k2)

static var _primer: StandardMaterial3D
static var _nothing: StandardMaterial3D
## a car as it leaves a station: bare metal, painted, with an engine, glass and seats, on its wheels
static func stage_car(model: String, color: String, st: int) -> Node3D:
	var sp := VehicleCatalog.spec(model)
	var md := AutoBrand.model(model)
	var n := CustomCar.statue(sp, Color(color), Color(String(md.get("c2", "e5e5e5"))))
	if _primer == null:
		_primer = StandardMaterial3D.new()
		_primer.albedo_color = Color(0.55, 0.57, 0.6)
		_primer.metallic = 0.6
		_primer.roughness = 0.45
		_nothing = StandardMaterial3D.new()
		_nothing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_nothing.albedo_color = Color(0, 0, 0, 0)
	var body: MeshInstance3D = n.get_meta("body")
	if st < 1:
		body.set_surface_override_material(0, _primer)
		for ch in body.get_children():
			if ch is Node3D:
				(ch as Node3D).visible = false
	if st < 3 and body.mesh.get_surface_count() > 1:
		body.set_surface_override_material(1, _nothing)
	if st < 4:
		for ch2 in n.get_children():
			if ch2 != body:
				(ch2 as Node3D).visible = false
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = 75.0
	return n
