class_name DealerBuild
extends RefCounted
## The building of a dealership from its record (size, architecture, rooms, look): the glazed hall with rows of
## cars, the wings with offices, lounge, VIP hall, workshop and store, the forecourt towards the street and the
## yard with the stock behind it.

const FORE := 24.0          # from the edge of the plot to the shop front
const FY := 0.06            # floor above the ground
const DOOR := 2.2           # half width of the entrance (a car drives through it)

static func c(b: Dictionary, k: String, d := "ffffff") -> Color:
	return Color(String((b["look"] as Dictionary).get(k, d)))

## where the cars stand and from where they are looked at: [{p, yaw, look, via, vip}]
static func slots(b: Dictionary, p: Dictionary) -> Array:
	var s := Dealers.size_row(b)
	var W := float(s[1])
	var z1 := float(p["d"]) * 0.5 - FORE
	var out := []
	for r in int(s[5]):
		var z := z1 - 3.5 - r * 8.0
		var az := z - 3.8
		for k in int(s[4]):
			for sd: float in [-1.0, 1.0]:
				var x := sd * (4.2 + 3.75 * k)
				out.append({"p": Vector3(x, FY, z), "yaw": PI - sd * 0.32, "look": Vector3(x, FY, az + 0.25), "via": [Vector3(0, FY, az)], "vip": false})
	if Dealers.has_room(b, "vip"):
		var g := wing(b, p, "vip")
		var zc := z1 - 7.3
		var xa: float = g["x0"]
		var xb: float = g["x1"]
		var near := xb if xb <= -W * 0.5 + 0.1 else xa       # the side of the hall
		var dirx := -1.0 if near == xb else 1.0
		for q in [Vector3(xa + 4.2, 0, float(g["z1"]) - 3.1), Vector3(xb - 4.2, 0, float(g["z1"]) - 3.1), Vector3((xa + xb) * 0.5, 0, float(g["z0"]) + 3.3)]:
			var side := 1.0 if q.z < zc else -1.0
			out.append({"p": Vector3(q.x, FY + 0.2, q.z), "yaw": PI + 0.5 * signf(q.x - (xa + xb) * 0.5), "look": Vector3(q.x, FY, q.z + side * 3.2), "via": [Vector3(0, FY, zc), Vector3(near + dirx * 1.5, FY, zc)], "vip": true})
	return out

## the wing with a room: {x0, x1, z0, z1, h}
static func wing(b: Dictionary, p: Dictionary, room: String) -> Dictionary:
	var s := Dealers.size_row(b)
	var at := [-float(s[1]) * 0.5, float(s[1]) * 0.5]
	var z1 := float(p["d"]) * 0.5 - FORE
	var k := 0
	for r in b["rooms"]:
		var w := float(Dealers.ROOMS[r][1])
		var left := k % 2 == 0
		var x0: float = at[0] - w if left else at[1]
		if String(r) == room:
			return {"x0": x0, "x1": x0 + w, "z0": maxf(z1 - float(s[2]), z1 - 16.5), "z1": z1 - 1.0, "h": minf(float(s[3]), 4.6), "left": left}
		at[0 if left else 1] = x0 if left else x0 + w
		k += 1
	return {}

static func build(kit: BuildKit, b: Dictionary, p: Dictionary, own: bool, id: String) -> Dictionary:
	var s := Dealers.size_row(b)
	var W := float(s[1])
	var D := float(s[2])
	var H := float(s[3])
	var pw := float(p["w"])
	var pd := float(p["d"])
	var z1 := pd * 0.5 - FORE
	var z0 := z1 - D
	var zc := z1 - 7.3
	var arch := String(b["arch"])
	var fac := c(b, "facade")
	var wal := c(b, "wall")
	var flo := c(b, "floor")
	var acc := c(b, "accent")
	var li := c(b, "light")
	var power := float((b["look"] as Dictionary).get("power", 1.0))
	ground(kit, p, acc)
	_green(kit, b, p, z0, z1, acc, id)
	# client places in the forecourt
	for sd: float in [-1.0, 1.0]:
		var n := int((pw * 0.5 - 12.0) / 3.0)
		for k in n + 1:
			var x := sd * (9.5 + k * 3.0)
			kit.paint(Rect2(x - 0.06, pd * 0.5 - 8.4, 0.12, 5.2), 0.055, Color(0.9, 0.9, 0.88))
	# hall: floor, walls, roof
	var hall := Rect2(-W * 0.5, z0, W, D)
	kit.flat(hall, FY, flo, "gloss")
	_tiles(kit, hall, flo)
	kit.inside.append(AABB(Vector3(-W * 0.5, 0, z0), Vector3(W, H, D)))
	var holes := {-1.0: [], 1.0: []}
	var k0 := 0
	for r in b["rooms"]:
		if k0 < 2:
			(holes[-1.0 if k0 == 0 else 1.0] as Array).append([zc - 1.6, zc + 1.6, 2.8])
		k0 += 1
	for sd2: float in [-1.0, 1.0]:
		_wall_z(kit, z0, z1, sd2 * W * 0.5, H, fac, wal, -sd2, holes[sd2])
	_wall_x(kit, -W * 0.5, W * 0.5, z0, H, fac, wal, 1.0, [])
	front(kit, -W * 0.5, W * 0.5, z1, H, arch, fac, acc, true)
	_roof(kit, Rect2(-W * 0.5, z0, W, D), H, arch, fac, acc, li)
	# lamps in rows over the cars
	for r2 in int(s[5]) + 1:
		var lz := z1 - 3.5 - r2 * 8.0
		if lz < z0 + 1.0:
			lz = z0 + 2.0
		for x2: float in ([-W * 0.25, W * 0.25] if W < 40.0 else [-W * 0.33, 0.0, W * 0.33]):
			kit.glow(Vector3(x2 - W * 0.17, H - 0.1, lz - 0.12), Vector3(x2 + W * 0.17, H - 0.05, lz + 0.12), li.lerp(Color.WHITE, 0.4))
	for q: Vector3 in ([Vector3(-W * 0.26, H - 0.7, (z0 + z1) * 0.5), Vector3(W * 0.26, H - 0.7, (z0 + z1) * 0.5)] if W < 40.0 else [Vector3(-W * 0.3, H - 0.8, z0 + D * 0.5), Vector3(0, H - 0.8, z0 + D * 0.5), Vector3(W * 0.3, H - 0.8, z0 + D * 0.5)]):
		kit.lamp(q, maxf(D, 16.0) * 0.95, 1.7 * power, li)
	kit.glow(Vector3(-W * 0.5 + 0.2, 0.09, z0 + 0.16), Vector3(W * 0.5 - 0.2, 0.13, z0 + 0.19), acc)
	# the wall behind the desks with the name
	kit.box(Vector3(-minf(W * 0.34, 8.0), 1.5, z0 + 0.13), Vector3(minf(W * 0.34, 8.0), H - 0.9, z0 + 0.22), acc.darkened(0.55), false)
	kit.text(String(b["name"]), Vector3(0, (H + 0.6) * 0.5, z0 + 0.25), 0.95, Color.WHITE, 0.0, 60.0, true, minf(W * 0.62, 14.0))
	# desk of the manager and the desks of the sellers
	var info := {"slots": slots(b, p), "desks": [], "door": Vector3(0, FY, z1 + 2.0), "in": Vector3(0, FY, z1 - 2.4), "street": Vector3(0, 0, pd * 0.5 + 1.5), "hall": hall, "zc": zc, "w": W, "back": z0 + 3.4}
	kit.box(Vector3(-1.5, FY, z0 + 1.9), Vector3(1.5, 1.08, z0 + 2.45), Color(0.96, 0.96, 0.97), true, "gloss")
	kit.box(Vector3(-1.56, 1.08, z0 + 1.85), Vector3(1.56, 1.13, z0 + 2.52), acc.darkened(0.2), false, "gloss")
	_screen(kit, Vector3(0.7, 1.13, z0 + 2.1), PI)
	var nd := [2, 4, 6, 8][Dealers.SIZE_ORDER.find(String(b["size"]))] as int
	for k2 in nd:
		var dx := (4.6 + (k2 / 2) * 4.3) * (-1.0 if k2 % 2 == 0 else 1.0)
		if absf(dx) > W * 0.5 - 1.4:
			break
		desk(kit, Vector3(dx, FY, z0 + 2.1), acc)
		(info["desks"] as Array).append(Vector3(dx, FY, z0 + 2.1))
	for px: float in [-W * 0.5 + 0.8, W * 0.5 - 0.8]:
		kit.plant(Vector3(px, FY, z1 - 0.9), true)
		kit.plant(Vector3(px, FY, z0 + 0.8))
	# wings
	for r3 in b["rooms"]:
		_room(kit, b, p, String(r3), own, id, info)
	_name_boards(kit, b, p, W, H, z1, acc)
	yard(kit, b, p, z0)
	if own:
		kit.point("desk", Vector3(0, FY, z0 + 3.3), 1.9, "Управление автосалоном", func() -> void: GameWorld.instance.empire.open_desk(id))
	return info

# ------------------------------------------------------------------ pieces
## paving of a plot, the way in from the street, a hedge round it
static func ground(kit: BuildKit, p: Dictionary, acc: Color, tone := Color(0.23, 0.235, 0.25)) -> void:
	var w := float(p["w"])
	var d := float(p["d"])
	kit.flat(Rect2(-w * 0.5, -d * 0.5, w, d), 0.04, tone, "matte", 0.5)
	kit.paint(Rect2(-7.0, d * 0.5 - 0.02, 14.0, float(p["apron"])), 0.035 if bool(p["city"]) else 0.05, tone)
	if not bool(p["city"]) and kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(0, -0.2, d * 0.5 + float(p["apron"]) * 0.5)), Vector3(14.0, 0.48, float(p["apron"])))
	for sd: float in [-1.0, 1.0]:
		var x := sd * (w * 0.5 - 0.5)
		kit.box(Vector3(x - 0.3, 0.0, -d * 0.5 + 0.2), Vector3(x + 0.3, 0.85, d * 0.5 - 0.4), Color(0.2, 0.36, 0.17))
		kit.box(Vector3(sd * 8.2, 0.0, d * 0.5 - 0.75), Vector3(sd * (w * 0.5 - 0.8), 0.6, d * 0.5 - 0.25), Color(0.21, 0.38, 0.18))
		# posts beside the way in
		kit.box(Vector3(sd * 7.6 - 0.2, 0, d * 0.5 - 0.7), Vector3(sd * 7.6 + 0.2, 1.1, d * 0.5 - 0.3), Color(0.7, 0.71, 0.73))
		kit.glow(Vector3(sd * 7.6 - 0.21, 1.1, d * 0.5 - 0.71), Vector3(sd * 7.6 + 0.21, 1.2, d * 0.5 - 0.29), acc)
	kit.box(Vector3(-w * 0.5 + 0.2, 0.0, -d * 0.5 + 0.2), Vector3(w * 0.5 - 0.2, 1.6, -d * 0.5 + 0.7), Color(0.2, 0.36, 0.17))

## lawns with trees and lamp posts where nothing stands and nobody drives, flags beside the way in
static func _green(kit: BuildKit, b: Dictionary, p: Dictionary, z0: float, z1: float, acc: Color, id: String) -> void:
	var hw := float(p["w"]) * 0.5
	var ext := [float(Dealers.size_row(b)[1]) * 0.5, float(Dealers.size_row(b)[1]) * 0.5]
	var k := 0
	for r in b["rooms"]:
		ext[k % 2] += float(Dealers.ROOMS[r][1])
		k += 1
	var zb := -float(p["d"]) * 0.5 + 14.5          # in front of the yard and its drive
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for j in 2:
		var sd := -1.0 if j == 0 else 1.0
		var xa := float(ext[j]) + 7.0
		if hw - 1.2 - xa > 3.5 and z1 - 1.0 - zb > 6.0:
			lawn(kit, minf(sd * xa, sd * (hw - 1.0)), maxf(sd * xa, sd * (hw - 1.0)), zb, z1 - 1.0, rng)
	if z0 - 7.0 - zb > 5.0:
		lawn(kit, -float(ext[0]), float(ext[1]), zb, z0 - 7.0, rng)
	for j2 in 3:
		var fx := 12.5 + j2 * 2.2
		var fz := float(p["d"]) * 0.5 - 1.6
		kit.cyl(Vector3(fx, 0, fz), Vector3(fx, 7.6, fz), 0.05, Color(0.85, 0.86, 0.88), "metal", 6, true)
		kit.box(Vector3(fx + 0.04, 4.6, fz - 0.02), Vector3(fx + 0.95, 7.4, fz + 0.02), [acc, Color(0.95, 0.95, 0.95), acc.darkened(0.45)][j2], false)

static func lawn(kit: BuildKit, x0: float, x1: float, z0: float, z1: float, rng: RandomNumberGenerator) -> void:
	kit.box(Vector3(x0, 0, z0), Vector3(x1, 0.12, z1), Color(0.62, 0.63, 0.64))
	kit.paint(Rect2(x0 + 0.2, z0 + 0.2, x1 - x0 - 0.4, z1 - z0 - 0.4), 0.13, Color(0.25, 0.42, 0.2))
	var nx := maxi(1, int((x1 - x0) / 9.5))
	var nz := maxi(1, int((z1 - z0) / 9.5))
	for i in nx:
		for j in nz:
			var q := Vector3(lerpf(x0, x1, (i + 0.5) / nx) + rng.randf_range(-1.2, 1.2), 0.1, lerpf(z0, z1, (j + 0.5) / nz) + rng.randf_range(-1.2, 1.2))
			if (i + j) % 4 == 3:
				kit.cyl(q, q + Vector3(0, 5.2, 0), 0.07, Color(0.2, 0.2, 0.22), "metal", 6, true)
				kit.glow(q + Vector3(-0.35, 5.2, -0.35), q + Vector3(0.35, 5.32, 0.35), Color(1.0, 0.95, 0.82))
			else:
				ParkBuild.tree(kit, q, rng.randf_range(0.85, 1.25))

static func _tiles(kit: BuildKit, r: Rect2, flo: Color) -> void:
	var line := flo.darkened(0.14) if flo.get_luminance() > 0.25 else flo.lightened(0.1)
	var x := r.position.x + 2.0
	while x < r.end.x - 0.5:
		kit.paint(Rect2(x, r.position.y, 0.03, r.size.y), FY + 0.004, line, "gloss")
		x += 2.0
	var z := r.position.y + 2.0
	while z < r.end.y - 0.5:
		kit.paint(Rect2(r.position.x, z, r.size.x, 0.03), FY + 0.004, line, "gloss")
		z += 2.0

## a wall with two faces: the facade outside, the wall colour inside (side: where the inside is)
static func _wall_z(kit: BuildKit, z0: float, z1: float, x: float, h: float, outc: Color, inc: Color, side: float, holes: Array) -> void:
	kit.wall_z(z0, z1, x - side * 0.08, h, outc, holes, 0.16)
	kit.wall_z(z0, z1, x + side * 0.06, h - 0.05, inc, holes, 0.12, 0.0)

static func _wall_x(kit: BuildKit, x0: float, x1: float, z: float, h: float, outc: Color, inc: Color, side: float, holes: Array) -> void:
	kit.wall_x(x0, x1, z - side * 0.08, h, outc, holes, 0.16)
	kit.wall_x(x0, x1, z + side * 0.06, h - 0.05, inc, holes, 0.12, 0.0)

## the shop front in the chosen style; with an entrance in the middle
static func front(kit: BuildKit, x0: float, x1: float, z: float, h: float, arch: String, fac: Color, acc: Color, door: bool) -> void:
	var dark := Color(0.09, 0.09, 0.1)
	var glass := Color(0.5, 0.68, 0.78, 0.2)
	var spans := [[x0, -DOOR], [DOOR, x1]] if door else [[x0, x1]]
	match arch:
		"classic", "loft":
			var wide := 3.0 if arch == "classic" else 3.6
			var sill := 0.55 if arch == "classic" else 0.8
			var top := h - 1.15
			for sp in spans:
				var a: float = sp[0]
				var e: float = sp[1]
				var n := maxi(1, int((e - a) / (wide + 1.0)))
				var step := (e - a) / n
				for k in n:
					var xa := a + step * k
					var xb := xa + step
					var ga := xa + (step - wide) * 0.5 if step > wide + 0.4 else xa + 0.3
					var gb := xb - (ga - xa)
					kit.box(Vector3(xa, 0, z - 0.2), Vector3(ga, h, z + 0.2), fac)
					kit.box(Vector3(gb, 0, z - 0.2), Vector3(xb, h, z + 0.2), fac)
					kit.box(Vector3(ga, 0, z - 0.2), Vector3(gb, sill, z + 0.2), fac)
					kit.box(Vector3(ga, top, z - 0.2), Vector3(gb, h, z + 0.2), fac)
					kit.pane(Vector3(ga, sill, z - 0.03), Vector3(gb, top, z + 0.03), glass)
					var bars := 1 if arch == "classic" else 3
					for j in bars:
						var bx := lerpf(ga, gb, (j + 1.0) / (bars + 1.0))
						kit.box(Vector3(bx - 0.04, sill, z - 0.06), Vector3(bx + 0.04, top, z + 0.06), Color.WHITE if arch == "classic" else dark, false)
					for j2 in (1 if arch == "classic" else 3):
						var by := lerpf(sill, top, (j2 + 1.0) / ((1.0 if arch == "classic" else 3.0) + 1.0))
						kit.box(Vector3(ga, by - 0.04, z - 0.06), Vector3(gb, by + 0.04, z + 0.06), Color.WHITE if arch == "classic" else dark, false)
					if arch == "classic":
						# a column before every pier
						kit.cyl(Vector3(xa, 0.0, z + 1.1), Vector3(xa, h - 0.25, z + 1.1), 0.3, Color(0.95, 0.94, 0.9), "matte", 14, true)
						kit.box(Vector3(xa - 0.42, 0, z + 0.68), Vector3(xa + 0.42, 0.3, z + 1.52), Color(0.9, 0.89, 0.85))
						kit.box(Vector3(xa - 0.42, h - 0.4, z + 0.68), Vector3(xa + 0.42, h - 0.2, z + 1.52), Color(0.9, 0.89, 0.85), false)
			if arch == "loft":
				var y := 0.35
				while y < h:
					for sp2 in spans:
						kit.box(Vector3(float(sp2[0]), y, z + 0.2), Vector3(float(sp2[1]), y + 0.03, z + 0.205), fac.darkened(0.3), false) if y < sill or y > top else null
					y += 0.3
		_:
			var step2 := 3.2 if arch == "glass" else 4.2
			for sp3 in spans:
				var a2: float = sp3[0]
				var e2: float = sp3[1]
				kit.box(Vector3(a2, 0, z - 0.14), Vector3(e2, 0.22, z + 0.14), dark if arch != "future" else Color(0.95, 0.96, 0.98))
				kit.pane(Vector3(a2, 0.22, z - 0.03), Vector3(e2, h - 0.5, z + 0.03), glass)
				var n2 := maxi(1, roundi((e2 - a2) / step2))
				for k2 in n2 + 1:
					var mx := lerpf(a2, e2, float(k2) / n2)
					if arch == "future":
						# leaning fins
						kit.box_t(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(mx, h * 0.5, z + 0.75)), Vector3(0.14, h * 1.03, 0.7), Color(0.95, 0.96, 0.98))
					else:
						kit.box(Vector3(mx - 0.06, 0.2, z - 0.1), Vector3(mx + 0.06, h - 0.45, z + 0.1), dark if arch == "cont" else Color(0.75, 0.77, 0.8), false, "metal")
			kit.box(Vector3(x0, h - 0.5, z - 0.2), Vector3(x1, h, z + 0.25), fac)
			if arch == "future":
				kit.glow(Vector3(x0, h - 0.56, z + 0.22), Vector3(x1, h - 0.5, z + 0.3), acc)
				kit.glow(Vector3(x0, 0.22, z + 0.12), Vector3(x1, 0.26, z + 0.17), acc)
	if door:
		kit.pane(Vector3(-DOOR, 3.1, z - 0.03), Vector3(DOOR, h - (0.5 if not arch in ["classic", "loft"] else 1.15), z + 0.03), glass)
		if arch in ["classic", "loft"]:
			kit.box(Vector3(-DOOR, h - 1.15, z - 0.2), Vector3(DOOR, h, z + 0.2), fac)
		for sd: float in [-1.0, 1.0]:
			kit.box(Vector3(sd * DOOR - 0.09, 0, z - 0.13), Vector3(sd * DOOR + 0.09, 3.1, z + 0.13), acc, false, "metal")
			kit.slide(Vector3(0.0 if sd > 0 else -DOOR, FY, z - 0.02) + Vector3(0, 0, 0.09), Vector3(DOOR if sd > 0 else 0.0, 3.05, z + 0.02) + Vector3(0, 0, 0.09), Vector3(sd * (DOOR - 0.1), 0, 0), Color(0.55, 0.72, 0.82, 0.3))
		kit.box(Vector3(-DOOR - 0.09, 3.05, z - 0.13), Vector3(DOOR + 0.09, 3.2, z + 0.13), acc, false, "metal")

static func _roof(kit: BuildKit, r: Rect2, h: float, arch: String, fac: Color, acc: Color, li: Color) -> void:
	var over := {"glass": 1.6, "classic": 1.7, "future": 2.4, "cont": 0.3}.get(arch, 0.25) as float
	var top := fac if arch != "cont" else Color(0.12, 0.12, 0.13)
	kit.box(Vector3(r.position.x - 0.16, h, r.position.y - 0.16), Vector3(r.end.x + 0.16, h + 0.35, r.end.y + over), top)
	# the ceiling (its lower side is what people see)
	kit.box(Vector3(r.position.x, h - 0.05, r.position.y), Vector3(r.end.x, h - 0.01, r.end.y), Color(0.93, 0.93, 0.94) if arch != "loft" else Color(0.3, 0.3, 0.32), false)
	match arch:
		"glass": kit.glow(Vector3(r.position.x, h + 0.05, r.end.y + over), Vector3(r.end.x, h + 0.12, r.end.y + over + 0.03), acc)
		"classic":
			kit.box(Vector3(r.position.x - 0.3, h + 0.35, r.end.y + over - 0.5), Vector3(r.end.x + 0.3, h + 0.75, r.end.y + over + 0.15), fac.darkened(0.06), false)
			for k in 7:
				kit.box(Vector3(-5.6 + k * 0.8, h + 0.75 + k * 0.28, r.end.y + over - 0.35), Vector3(5.6 - k * 0.8, h + 1.03 + k * 0.28, r.end.y + over), fac.lightened(0.05), false)
		"loft":
			# saw-tooth skylights
			var n := maxi(2, int(r.size.x / 7.0))
			var w := r.size.x / n
			for k2 in n:
				var x := r.position.x + w * k2
				var mb := kit.mb("matte")
				mb.col = Color(0.33, 0.34, 0.36)
				var a := Vector3(x, h + 0.35, r.position.y)
				var pts := [a, a + Vector3(w, 0, 0), a + Vector3(0, 1.7, 0)]
				mb.add_tri(pts[0], pts[1], pts[2], Vector3(0, 0, -1))
				mb.add_tri(pts[0] + Vector3(0, 0, r.size.y), pts[1] + Vector3(0, 0, r.size.y), pts[2] + Vector3(0, 0, r.size.y), Vector3(0, 0, 1))
				mb.add_quad(pts[2], pts[1], pts[1] + Vector3(0, 0, r.size.y), pts[2] + Vector3(0, 0, r.size.y), Vector3(0.24, 1, 0).normalized())
				kit.pane(Vector3(x - 0.02, h + 0.4, r.position.y + 0.3), Vector3(x + 0.02, h + 1.95, r.end.y - 0.3), Color(0.55, 0.7, 0.8, 0.55), false)
			for k3 in int(r.size.y / 5.0) + 1:
				var z := r.position.y + 2.0 + k3 * 5.0
				if z < r.end.y - 0.5:
					kit.box(Vector3(r.position.x, h - 0.45, z - 0.1), Vector3(r.end.x, h - 0.2, z + 0.1), Color(0.13, 0.13, 0.14), false, "metal")
		"future":
			kit.cyl(Vector3(r.position.x - 0.16, h + 0.17, r.end.y + over), Vector3(r.end.x + 0.16, h + 0.17, r.end.y + over), 0.34, Color(0.95, 0.96, 0.98), "gloss", 14)
			kit.glow(Vector3(r.position.x, h - 0.03, r.end.y + over - 0.9), Vector3(r.end.x, h - 0.005, r.end.y + over - 0.7), li)
			kit.box_t(Transform3D(Basis(Vector3.FORWARD, 0.35), Vector3(r.end.x - 4.0, h + 2.3, r.end.y - 2.0)), Vector3(0.35, 5.4, 6.0), Color(0.95, 0.96, 0.98))
			kit.box_t(Transform3D(Basis(Vector3.FORWARD, 0.35), Vector3(r.end.x - 3.8, h + 2.3, r.end.y - 2.0)), Vector3(0.05, 5.2, 5.8), acc)
		"cont":
			var cols := [Color(0.72, 0.2, 0.14), Color(0.16, 0.36, 0.56), Color(0.86, 0.6, 0.14), Color(0.2, 0.45, 0.32)]
			var m := maxi(2, int(r.size.x / 7.0))
			for k4 in m:
				if k4 % 3 == 2:
					continue
				var cx := lerpf(r.position.x + 3.2, r.end.x - 3.2, k4 / maxf(m - 1, 1))
				var cc: Color = cols[k4 % 4]
				kit.box(Vector3(cx - 3.05, h + 0.35, r.end.y - 2.9), Vector3(cx + 3.05, h + 2.95, r.end.y + 0.5), cc)
				for j in 14:
					kit.box(Vector3(cx - 2.9 + j * 0.43, h + 0.5, r.end.y + 0.5), Vector3(cx - 2.75 + j * 0.43, h + 2.8, r.end.y + 0.55), cc.darkened(0.25), false)

static func desk(kit: BuildKit, at: Vector3, acc: Color) -> void:
	kit.box(at + Vector3(-0.85, 0.7, -0.4), at + Vector3(0.85, 0.75, 0.4), Color(0.95, 0.95, 0.96), false, "gloss")
	kit.box(at + Vector3(-0.85, 0, -0.4), at + Vector3(-0.78, 0.7, 0.4), acc.darkened(0.3))
	kit.box(at + Vector3(0.78, 0, -0.4), at + Vector3(0.85, 0.7, 0.4), acc.darkened(0.3))
	_screen(kit, at + Vector3(-0.35, 0.75, -0.05), PI)
	for q: Vector3 in [Vector3(0, 0, -0.85), Vector3(-0.35, 0, 0.95), Vector3(0.45, 0, 0.95)]:
		chair(kit, at + q, 1.0 if q.z > 0 else -1.0)

static func chair(kit: BuildKit, at: Vector3, back: float) -> void:
	kit.box(at + Vector3(-0.23, 0.42, -0.23), at + Vector3(0.23, 0.48, 0.23), Color(0.13, 0.13, 0.15), false)
	kit.box(at + Vector3(-0.23, 0.48, back * 0.2), at + Vector3(0.23, 0.95, back * 0.25), Color(0.13, 0.13, 0.15), false)
	kit.cyl(at + Vector3(0, 0, 0), at + Vector3(0, 0.42, 0), 0.04, Color(0.6, 0.6, 0.62), "metal", 6)

## a computer screen; yaw 0 shows its picture towards -Z
static func _screen(kit: BuildKit, at: Vector3, yaw: float) -> void:
	var z := -1.0 if absf(yaw) < 0.1 else 1.0
	kit.box(at + Vector3(-0.26, 0.08, -0.02), at + Vector3(0.26, 0.42, 0.02), Color(0.06, 0.06, 0.07), false)
	kit.box(at + Vector3(-0.04, 0, -0.04), at + Vector3(0.04, 0.1, 0.04), Color(0.06, 0.06, 0.07), false)
	kit.glow(at + Vector3(-0.23, 0.11, -z * 0.021), at + Vector3(0.23, 0.39, -z * 0.025), Color(0.45, 0.68, 0.92))

static func _room(kit: BuildKit, b: Dictionary, p: Dictionary, room: String, own: bool, id: String, info: Dictionary) -> void:
	var g := wing(b, p, room)
	var x0: float = g["x0"]
	var x1: float = g["x1"]
	var z0: float = g["z0"]
	var z1: float = g["z1"]
	var h: float = g["h"]
	var fac := c(b, "facade")
	var wal := c(b, "wall")
	var acc := c(b, "accent")
	var li := c(b, "light")
	var zc: float = info["zc"]
	var left: bool = g["left"]
	var r := Rect2(x0, z0, x1 - x0, z1 - z0)
	var flo := c(b, "floor") if room != "service" and room != "store" else Color(0.42, 0.43, 0.45)
	kit.flat(r, FY, flo, "gloss")
	kit.inside.append(AABB(Vector3(x0, 0, z0), Vector3(x1 - x0, h, z1 - z0)))
	# is there another wing beyond this one?
	var outer := x0 if left else x1
	var more := false
	for q in b["rooms"]:
		var o := wing(b, p, String(q))
		if String(q) != room and bool(o["left"]) == left and is_equal_approx(float(o["x1"]) if left else float(o["x0"]), outer):
			more = true
	_wall_z(kit, z0, z1, outer, h, fac, wal, 1.0 if left else -1.0, [[zc - 1.6, zc + 1.6, 2.8]] if more else [])
	_wall_x(kit, x0, x1, z0, h, fac, wal, 1.0, [])
	front(kit, x0, x1, z1, h, String(b["arch"]) if room != "service" else "loft", fac, acc, false)
	kit.box(Vector3(x0 - 0.1, h, z0 - 0.1), Vector3(x1 + 0.1, h + 0.3, z1 + 0.4), fac.darkened(0.08))
	kit.box(Vector3(x0, h - 0.05, z0), Vector3(x1, h - 0.01, z1), Color(0.93, 0.93, 0.94), false)
	var mid := Vector3((x0 + x1) * 0.5, FY, (z0 + z1) * 0.5)
	kit.glow(Vector3(mid.x - 1.8, h - 0.1, mid.z - 0.15), Vector3(mid.x + 1.8, h - 0.05, mid.z + 0.15), li.lerp(Color.WHITE, 0.4))
	kit.lamp(Vector3(mid.x, h - 0.6, mid.z), 12.0, 1.2, li)
	match room:
		"office":
			for q2: Vector3 in [Vector3(mid.x - 1.8, FY, z0 + 2.0), Vector3(mid.x + 1.8, FY, z0 + 2.0), Vector3(mid.x, FY, z1 - 2.2)]:
				desk(kit, q2, acc)
			kit.box(Vector3(x0 + 0.3, FY, z0 + 0.15), Vector3(x1 - 0.3, 2.1, z0 + 0.5), Color(0.6, 0.45, 0.3))
			kit.plant(Vector3(x1 - 0.7, FY, z1 - 0.8))
		"lounge":
			kit.paint(Rect2(mid.x - 2.6, z1 - 5.0, 5.2, 3.8), FY + 0.012, acc.darkened(0.45))
			for sd: float in [-1.0, 1.0]:
				kit.box(Vector3(mid.x + sd * 2.9 - 0.45, FY, z1 - 4.6), Vector3(mid.x + sd * 2.9 + 0.45, 0.48, z1 - 1.7), Color(0.28, 0.29, 0.33))
				kit.box(Vector3(mid.x + sd * 3.3 - 0.1, 0.48, z1 - 4.6), Vector3(mid.x + sd * 3.3 + 0.1, 0.95, z1 - 1.7), Color(0.28, 0.29, 0.33), false)
			kit.box(Vector3(mid.x - 0.6, FY, z1 - 3.8), Vector3(mid.x + 0.6, 0.42, z1 - 2.6), Color(0.5, 0.36, 0.22), true, "gloss")
			kit.box(Vector3(x0 + 1.0, FY, z0 + 1.5), Vector3(x1 - 1.0, 1.1, z0 + 2.1), Color(0.35, 0.24, 0.16))
			kit.box(Vector3(x0 + 0.9, 1.1, z0 + 1.45), Vector3(x1 - 0.9, 1.15, z0 + 2.15), Color(0.9, 0.9, 0.88), false, "gloss")
			kit.box(Vector3(mid.x - 0.4, 1.15, z0 + 1.6), Vector3(mid.x + 0.3, 1.65, z0 + 1.95), Color(0.75, 0.76, 0.78), false, "metal")
			kit.glow(Vector3(mid.x - 1.6, 1.7, z0 + 0.14), Vector3(mid.x + 1.6, 3.1, z0 + 0.17), Color(0.4, 0.62, 0.85))
			kit.text("Кофе для гостей", Vector3(mid.x, 2.4, z0 + 0.2), 0.4, Color(0.05, 0.08, 0.15), 0.0, 30.0, true, 3.0)
			kit.point("coffee", Vector3(mid.x, FY, z0 + 2.9), 1.6, "Выпить кофе", func() -> void: GameWorld.instance.empire.coffee())
			for px: float in [x0 + 0.8, x1 - 0.8]:
				kit.plant(Vector3(px, FY, z1 - 0.8), true)
		"vip":
			for sl in info["slots"]:
				if bool(sl["vip"]):
					var q3: Vector3 = sl["p"]
					kit.cyl(Vector3(q3.x, FY, q3.z), Vector3(q3.x, FY + 0.2, q3.z), 2.75, Color(0.12, 0.12, 0.14), "gloss", 28)
					kit.cyl(Vector3(q3.x, FY + 0.05, q3.z), Vector3(q3.x, FY + 0.1, q3.z), 2.8, acc, "glow", 28)
					kit.lamp(Vector3(q3.x, h - 0.5, q3.z + 1.0), 7.0, 1.4, Color(1.0, 0.95, 0.85))
			kit.box(Vector3(x0 + 0.13, 0.9, zc - 2.2) if left else Vector3(x1 - 0.2, 0.9, zc - 2.2), Vector3(x0 + 0.2, 3.2, zc + 2.2) if left else Vector3(x1 - 0.13, 3.2, zc + 2.2), Color(0.1, 0.1, 0.12), false, "gloss") if not more else null
			if not more:
				kit.text("VIP", Vector3(x0 + 0.23 if left else x1 - 0.23, 2.0, zc), 1.5, Color(0.95, 0.8, 0.4), PI * 0.5 if left else -PI * 0.5, 40.0, true)
		"service":
			# a lift with a car from the yard on it, tool cabinets, a gate to the street
			for sx: float in [-1.35, 1.35]:
				kit.box(Vector3(mid.x + sx - 0.12, FY, z0 + 3.6), Vector3(mid.x + sx + 0.12, 3.0, z0 + 3.9), Color(0.85, 0.65, 0.1), true, "metal")
				kit.box(Vector3(mid.x + sx - 0.5, 1.45, z0 + 3.7), Vector3(mid.x + sx + 0.4, 1.55, z0 + 3.82), Color(0.85, 0.65, 0.1), false, "metal")
			for k in 4:
				kit.box(Vector3(x0 + 0.4 + k * 1.5, FY, z0 + 0.2), Vector3(x0 + 1.7 + k * 1.5, 1.3, z0 + 0.8), Color(0.75, 0.16, 0.12) if k % 2 == 0 else Color(0.2, 0.22, 0.25), true, "metal")
			for k2 in 3:
				for j in 4:
					kit.cyl(Vector3(x1 - 1.0, FY + 0.2 * j, z1 - 1.4 - k2 * 0.9), Vector3(x1 - 1.0, FY + 0.2 * j + 0.18, z1 - 1.4 - k2 * 0.9), 0.33, Color(0.07, 0.07, 0.08), "matte", 14)
		"store":
			for k3 in 2:
				var rx := x0 + 1.4 if k3 == 0 else x1 - 1.4
				for lv in 3:
					kit.box(Vector3(rx - 0.6, 0.5 + lv * 1.2, z0 + 0.6), Vector3(rx + 0.6, 0.56 + lv * 1.2, zc - 2.0), Color(0.85, 0.45, 0.12), lv == 0, "metal")
					for j2 in 3:
						kit.box(Vector3(rx - 0.45, 0.56 + lv * 1.2, z0 + 0.8 + j2 * 1.3), Vector3(rx + 0.45, 1.1 + lv * 1.2, z0 + 1.8 + j2 * 1.3), Color(0.62, 0.48, 0.32).darkened(0.12 * ((lv + j2) % 3)), false)

static func _name_boards(kit: BuildKit, b: Dictionary, p: Dictionary, w: float, h: float, z1: float, acc: Color) -> void:
	var nm := String(b["name"])
	var arch := String(b["arch"])
	var y := h + 1.15
	var zf := z1 + {"glass": 1.0, "classic": 1.9, "future": 1.6, "cont": 0.7, "loft": 0.35}.get(arch, 0.4) as float
	if arch == "classic":
		y = h + 0.17
		zf = z1 + 1.86
		kit.text(nm, Vector3(0, y + 0.38, zf + 0.02), 0.8, acc.darkened(0.2) if acc.get_luminance() > 0.7 else acc, 0.0, 420.0, true, w * 0.5)
	else:
		var bw := clampf(nm.length() * 0.85 + 1.6, 6.0, w * 0.8)
		if arch == "cont":
			zf += 0.35
			y = h + 1.6
		kit.box(Vector3(-bw * 0.5, y - 0.75, zf - 0.12), Vector3(bw * 0.5, y + 0.75, zf), Color(0.07, 0.07, 0.09), false, "gloss")
		kit.glow(Vector3(-bw * 0.5, y - 0.82, zf - 0.12), Vector3(bw * 0.5, y - 0.75, zf + 0.02), acc)
		for sx: float in [-0.4, 0.4]:
			kit.beam(Vector3(bw * sx, h + 0.3, zf - 0.4), Vector3(bw * sx, y, zf - 0.1), 0.1, Color(0.2, 0.2, 0.22))
		kit.text(nm, Vector3(0, y, zf + 0.03), 1.15, Color.WHITE, 0.0, 420.0, true, bw - 0.8)
	pylon(kit, p, nm, "АВТОСАЛОН", acc)

## the tall sign at the street
static func pylon(kit: BuildKit, p: Dictionary, nm: String, what: String, acc: Color) -> void:
	var x := -11.5
	var z := float(p["d"]) * 0.5 - 2.4
	kit.box(Vector3(x - 1.5, 0, z - 0.3), Vector3(x + 1.5, 9.0, z + 0.3), Color(0.1, 0.1, 0.12), true, "gloss")
	kit.box(Vector3(x - 1.5, 6.2, z - 0.33), Vector3(x + 1.5, 8.6, z + 0.33), acc, false, "gloss")
	kit.glow(Vector3(x - 1.52, 0.4, z - 0.32), Vector3(x - 1.44, 9.0, z + 0.32), acc.lerp(Color.WHITE, 0.3))
	for yaw: float in [PI * 0.0, PI]:
		var s := 1.0 if yaw == 0.0 else -1.0
		kit.text(nm, Vector3(x, 7.4, z + s * 0.36), 0.62, Color(0.05, 0.05, 0.07) if acc.get_luminance() > 0.35 else Color.WHITE, yaw, 260.0, true, 2.7)
		kit.text(what, Vector3(x, 5.5, z + s * 0.33), 0.42, Color(0.92, 0.92, 0.95), yaw, 200.0, true, 2.7)

## the cars behind the building
static func yard(kit: BuildKit, b: Dictionary, p: Dictionary, z0: float) -> void:
	var zb := -float(p["d"]) * 0.5 + 4.6
	if z0 - zb < 6.0:
		return
	var n := int((float(p["w"]) - 6.0) / 3.0)
	for k in n + 1:
		var x := -float(p["w"]) * 0.5 + 3.0 + k * 3.0
		kit.paint(Rect2(x - 0.06, zb - 2.7, 0.12, 5.4), 0.055, Color(0.85, 0.85, 0.83))

## every car to be seen here now: the showroom, the lift, the store, the yard: [{key, pos, yaw, rec, far}]
static func cars(b: Dictionary, p: Dictionary, info: Dictionary) -> Array:
	var out := []
	var sl: Array = info["slots"]
	for i in mini(sl.size(), (b["slots"] as Array).size()):
		var c: Variant = b["slots"][i]
		if c != null:
			out.append(_car("s%d" % i, sl[i]["p"], float(sl[i]["yaw"]), c, false))
	var stock: Array = b["stock"]
	var used := 0
	if Dealers.has_room(b, "service") and not stock.is_empty():
		var g := wing(b, p, "service")
		out.append(_car("lift", Vector3((float(g["x0"]) + float(g["x1"])) * 0.5, 1.55, float(g["z0"]) + 3.7), PI, stock[0], false))
		used = 1
	if Dealers.has_room(b, "store"):
		var g2 := wing(b, p, "store")
		for k in 3:
			if used < stock.size():
				out.append(_car("store%d" % k, Vector3(float(g2["x0"]) + 2.4 + k * 3.4, FY, float(g2["z1"]) - 3.2), PI, stock[used], false))
				used += 1
	var z0 := float(p["d"]) * 0.5 - FORE - float(Dealers.size_row(b)[2])
	var zb := -float(p["d"]) * 0.5 + 4.6
	if z0 - zb >= 6.0:
		for i2 in mini(int((float(p["w"]) - 6.0) / 3.0), 16):
			if used >= stock.size():
				break
			out.append(_car("yard%d" % i2, Vector3(-float(p["w"]) * 0.5 + 4.5 + i2 * 3.0, 0.045, zb), PI, stock[used], true))
			used += 1
	return out

static func _car(key: String, p: Vector3, yaw: float, c: Dictionary, far: bool) -> Dictionary:
	var rec := {"model": c["m"], "color": c["color"], "color2": c["color2"]}
	if c.has("rec"):
		rec["upgrades"] = (c["rec"] as Dictionary).get("upgrades", {})
	return {"key": key, "pos": p, "yaw": yaw, "rec": rec, "far": far}

## who works here now and where: [{pos, yaw, anim, role, key, f}]
static func people(b: Dictionary, p: Dictionary, info: Dictionary) -> Array:
	var out := []
	var z1 := float(p["d"]) * 0.5 - FORE
	var z0 := z1 - float(Dealers.size_row(b)[2])
	var W := float(info["w"])
	var sellers := 0
	var mechs := 0
	for q in b["staff"]:
		var key := str(int(q["seed"]))
		var f := 1.0 if bool(q["f"]) else 0.0
		match String(q["r"]):
			"seller":
				if sellers < (info["desks"] as Array).size():
					out.append({"pos": (info["desks"][sellers] as Vector3) + Vector3(0, 0, -0.85), "yaw": PI, "anim": "sit", "role": "seller", "key": key, "f": f})
				sellers += 1
			"manager": out.append({"pos": Vector3(0, FY, z0 + 1.2), "yaw": PI, "anim": "idle", "role": "manager", "key": key, "f": f})
			"guard": out.append({"pos": Vector3(3.1, FY, z1 - 0.9), "yaw": 0.0, "anim": "idle", "role": "guard", "key": key, "f": f})
			"cleaner": out.append({"pos": Vector3(-W * 0.5 + 1.2, FY, float(info["zc"])), "yaw": -PI * 0.5, "anim": "mop", "role": "cleaner", "key": key, "f": f})
			"mech":
				if Dealers.has_room(b, "service") and mechs < 2:
					var g := wing(b, p, "service")
					out.append({"pos": Vector3((float(g["x0"]) + float(g["x1"])) * 0.5 + (0.0 if mechs == 0 else 3.4), FY, float(g["z0"]) + (3.9 if mechs == 0 else 1.6)), "yaw": 0.0, "anim": "hands_up" if mechs == 0 else "work", "role": "mech", "key": key, "f": f})
				mechs += 1
	if Dealers.has_room(b, "lounge"):
		var l := wing(b, p, "lounge")
		var mx := (float(l["x0"]) + float(l["x1"])) * 0.5
		out.append({"pos": Vector3(mx + 1.0, FY, float(l["z0"]) + 0.9), "yaw": PI, "anim": "work", "role": "barista", "key": "b", "f": 0.5})
		out.append({"pos": Vector3(mx + 2.75, FY, float(l["z1"]) - 2.8), "yaw": PI * 0.5, "anim": "sit", "role": "guest", "key": "g%d" % int(Game.time_hours), "f": 0.5})
	if Dealers.has_room(b, "office") and Dealers.has_staff(b, "manager"):
		var o := wing(b, p, "office")
		out.append({"pos": Vector3((float(o["x0"]) + float(o["x1"])) * 0.5, FY, float(o["z1"]) - 3.05), "yaw": PI, "anim": "sit", "role": "office", "key": "o", "f": 0.5})
	return out
