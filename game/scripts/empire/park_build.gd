class_name ParkBuild
extends RefCounted
## The private car park: the pavilion with the lifts on the plot, and the floors below it.
## A floor in its own frame: x along the drives, four rows of places, two drives between them, a strip with the
## ramps on the +Z side. Floor f lies at y = -f * H.

const FY := 0.05
const H := 4.0
const COL := 2.75
const DEEP := 5.4
const AISLE := 7.0
const ZB := 17.8             # half depth of the parking area
const STRIP := 7.3
const RAMP := 13.0           # half length of a ramp

# ------------------------------------------------------------------ on the plot
static func gate_x(b: Dictionary, p: Dictionary) -> float:
	return {"left": -1.0, "right": 1.0}.get(String(b.get("gate", "center")), 0.0) * (float(p["w"]) * 0.5 - 14.0)

static func pavilion(kit: BuildKit, b: Dictionary, p: Dictionary, own: bool, id: String) -> Dictionary:
	var w := float(p["w"])
	var d := float(p["d"])
	var acc := Color(String(b["look"]["accent"]))
	var mark := Color(String(b["look"]["mark"]))
	var gx := gate_x(b, p)
	var arch := String(b["arch"])
	# lawns, the drive, a path
	kit.flat(Rect2(-w * 0.5, -d * 0.5, w, d), 0.03, Color(0.24, 0.4, 0.19), "matte", 0.5)
	kit.paint(Rect2(-7.0, d * 0.5 - 0.02, 14.0, float(p["apron"])), 0.035 if bool(p["city"]) else 0.05, Color(0.23, 0.235, 0.25))
	if not bool(p["city"]) and kit.col != null:
		kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(0, -0.2, d * 0.5 + float(p["apron"]) * 0.5)), Vector3(14.0, 0.48, float(p["apron"])))
	var z1 := d * 0.5 - 24.0
	var asph := Color(0.23, 0.235, 0.25)
	kit.paint(Rect2(minf(-7.0, gx - 8.0), d * 0.5 - 12.0, maxf(7.0, gx + 8.0) - minf(-7.0, gx - 8.0), 12.0), 0.05, asph)
	kit.paint(Rect2(gx - 8.0, z1 - 1.0, 16.0, 14.0), 0.05, asph)
	for sd: float in [-1.0, 1.0]:
		kit.box(Vector3(sd * (w * 0.5 - 0.7), 0.0, -d * 0.5 + 0.3), Vector3(sd * (w * 0.5 - 0.1), 1.0, d * 0.5 - 0.4), Color(0.17, 0.33, 0.15))
		kit.box(Vector3(sd * 8.2, 0.0, d * 0.5 - 0.75), Vector3(sd * (w * 0.5 - 0.8), 0.6, d * 0.5 - 0.25), Color(0.18, 0.35, 0.16))
	kit.box(Vector3(-w * 0.5 + 0.2, 0.0, -d * 0.5 + 0.2), Vector3(w * 0.5 - 0.2, 1.6, -d * 0.5 + 0.7), Color(0.17, 0.33, 0.15))
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	for k in 14:
		var q := Vector3(r.randf_range(-w * 0.44, w * 0.44), 0, r.randf_range(-d * 0.42, d * 0.5 - 15.0))
		if absf(q.x - gx) < 12.0 and q.z > z1 - 15.0:
			continue
		tree(kit, q, r.randf_range(0.8, 1.3))
	for k2 in 3:
		var bx := (-1.0 if gx >= 0.0 else 1.0) * (w * 0.18 + k2 * 5.0)
		kit.box(Vector3(bx - 0.9, 0.38, z1 - 4.2), Vector3(bx + 0.9, 0.45, z1 - 3.7), Color(0.5, 0.34, 0.2))
		kit.box(Vector3(bx - 0.8, 0, z1 - 4.1), Vector3(bx - 0.7, 0.38, z1 - 3.8), Color(0.2, 0.2, 0.22), false)
		kit.box(Vector3(bx + 0.7, 0, z1 - 4.1), Vector3(bx + 0.8, 0.38, z1 - 3.8), Color(0.2, 0.2, 0.22), false)
	# the pavilion: two lift bays, a door for people between them
	var fw := 7.6
	var z0 := z1 - 9.0
	var hh := 4.4
	var wall: Color = {"glass": Color(0.86, 0.88, 0.9), "stone": Color(0.62, 0.56, 0.48), "metal": Color(0.16, 0.17, 0.19), "green": Color(0.5, 0.5, 0.48)}[arch]
	kit.flat(Rect2(gx - fw, z0, fw * 2.0, 9.0), FY + 0.01, Color(0.3, 0.31, 0.33), "gloss", 0.4)
	kit.inside.append(AABB(Vector3(gx - fw, 0, z0), Vector3(fw * 2.0, hh, 9.0)))
	for sd2: float in [-1.0, 1.0]:
		if arch == "glass":
			kit.pane(Vector3(gx + sd2 * fw - 0.05, 0, z0), Vector3(gx + sd2 * fw + 0.05, hh, z1), Color(0.5, 0.7, 0.82, 0.3))
			for j in 4:
				kit.box(Vector3(gx + sd2 * fw - 0.08, 0, z0 + j * 3.0 - 0.06), Vector3(gx + sd2 * fw + 0.08, hh, z0 + j * 3.0 + 0.06), wall, false, "metal")
		else:
			kit.box(Vector3(gx + sd2 * fw - 0.15, 0, z0), Vector3(gx + sd2 * fw + 0.15, hh, z1), wall)
		# wall between the bay and the way for people
		kit.box(Vector3(gx + sd2 * 1.3 - 0.1, 0, z0), Vector3(gx + sd2 * 1.3 + 0.1, hh, z1), wall.darkened(0.12))
	kit.box(Vector3(gx - fw, 0, z0 - 0.15), Vector3(gx + fw, hh, z0 + 0.15), wall)
	kit.box(Vector3(gx - fw - 0.5, hh, z0 - 0.4), Vector3(gx + fw + 0.5, hh + 0.45, z1 + 1.4), wall.darkened(0.25) if arch != "green" else Color(0.25, 0.42, 0.2))
	kit.box(Vector3(gx - fw, hh - 0.75, z1 - 0.15), Vector3(gx + fw, hh, z1 + 0.15), wall)
	kit.glow(Vector3(gx - fw, hh - 0.82, z1 + 0.12), Vector3(gx + fw, hh - 0.75, z1 + 0.2), acc)
	match arch:
		"stone":
			for j2 in 9:
				for sx: float in [-1.0, 1.0]:
					kit.box(Vector3(gx + sx * fw - 0.22, j2 * 0.5, z1 - 0.3), Vector3(gx + sx * fw + 0.22, j2 * 0.5 + 0.46, z1 + 0.25), wall.lightened(0.05 * (j2 % 3)), false)
		"metal":
			for j3 in 12:
				kit.glow(Vector3(gx - fw + 0.6 + j3 * 1.27, hh + 0.45, z0), Vector3(gx - fw + 0.68 + j3 * 1.27, hh + 0.5, z1 + 1.3), acc)
		"green":
			# a hill grows over the roof
			kit.ball(Vector3(gx, 0.4, z0 - 1.0), Vector3(13.0, 5.6, 10.0), Color(0.23, 0.4, 0.18))
			for j4 in 5:
				tree(kit, Vector3(gx - 6.0 + j4 * 3.0, hh + 0.9 - absf(j4 - 2.0) * 0.12, z0 + 1.5), 0.45, false)
	var info := {"bays": [], "gx": gx, "z0": z0, "z1": z1}
	for sd3: float in [1.0, -1.0]:
		var cx := gx + sd3 * 4.45
		# platform and guide rails of the lift
		kit.box(Vector3(cx - 2.6, FY, z0 + 0.6), Vector3(cx + 2.6, FY + 0.03, z1 - 0.8), Color(0.42, 0.44, 0.47), false, "metal")
		for j5 in 5:
			kit.paint(Rect2(cx - 2.6 + j5 * 1.1, z1 - 0.78, 0.55, 0.5), FY + 0.02, Color(0.95, 0.75, 0.1))
		for sz: float in [z0 + 1.2, z1 - 1.4]:
			for sx2: float in [-2.85, 2.85]:
				kit.box(Vector3(cx + sx2 - 0.12, 0, sz - 0.12), Vector3(cx + sx2 + 0.12, hh, sz + 0.12), Color(0.95, 0.75, 0.1), false, "metal")
		kit.glow(Vector3(cx - 1.5, hh - 0.1, (z0 + z1) * 0.5 - 0.15), Vector3(cx + 1.5, hh - 0.05, (z0 + z1) * 0.5 + 0.15), Color(0.95, 0.97, 1.0))
		kit.text("ВЪЕЗД" if sd3 > 0 else "ВЫЕЗД", Vector3(cx, hh - 0.38, z1 + 0.17), 0.5, Color.WHITE if wall.get_luminance() < 0.6 else Color(0.1, 0.1, 0.12), 0.0, 90.0, true)
		# the shutter goes up
		var shape := -1
		if kit.col != null:
			shape = kit.col.add_box(kit.xf * Transform3D(Basis(), Vector3(cx, 1.8, z1)), Vector3(5.7, 3.6, 0.16))
		kit.slide(Vector3(cx - 2.95, FY, z1 - 0.06), Vector3(cx + 2.95, hh - 0.75, z1 + 0.06), Vector3(0, hh - 0.95, -0.2), Color(0.55, 0.57, 0.6), "metal", 9.0)
		var dr: Dictionary = kit.doors.back()
		dr["shape"] = shape
		dr["v"] = 2.2
		dr["ask"] = func(near: bool) -> bool: return GameWorld.instance.empire.garage.gate(id, near, own)
		(info["bays"] as Array).append(Rect2(cx - 2.6, z0 + 0.6, 5.2, z1 - z0 - 1.2))
	kit.slide(Vector3(gx - 1.2, FY, z1 - 0.05), Vector3(gx + 1.2, hh - 0.75, z1 + 0.05), Vector3(0, hh - 0.95, -0.2), Color(0.4, 0.6, 0.72, 0.4), "glass", 2.6)
	kit.lamp(Vector3(gx, hh - 0.6, z1 - 3.0), 11.0, 1.3, Color(String(b["look"]["light"])))
	kit.text(String(b["name"]), Vector3(gx, hh + 1.0, z1 + 1.1), 1.0, Color.WHITE, 0.0, 300.0, true, 13.0)
	kit.box(Vector3(gx - 7.0, hh + 0.45, z1 + 0.9), Vector3(gx + 7.0, hh + 1.6, z1 + 1.05), Color(0.08, 0.08, 0.1), false, "gloss")
	DealerBuild.pylon(kit, p, String(b["name"]), "ЧАСТНЫЙ ПАРКИНГ", mark)
	if Parking.has(b, "guard"):
		var bx2 := gx + 9.4
		kit.box(Vector3(bx2 - 1.1, 0, z1 + 1.0), Vector3(bx2 + 1.1, 1.0, z1 + 3.0), Color(0.85, 0.86, 0.88))
		kit.pane(Vector3(bx2 - 1.05, 1.0, z1 + 1.05), Vector3(bx2 + 1.05, 2.3, z1 + 2.95), Color(0.5, 0.7, 0.8, 0.3), false)
		kit.box(Vector3(bx2 - 1.3, 2.3, z1 + 0.8), Vector3(bx2 + 1.3, 2.5, z1 + 3.2), acc, false)
	if Parking.has(b, "cctv"):
		for sx3: float in [-1.0, 1.0]:
			_camera(kit, Vector3(gx + sx3 * (fw - 0.3), hh - 0.95, z1 + 0.5))
	if own:
		var zc := (z0 + z1) * 0.5
		kit.point("in", Vector3(gx, FY, zc + 1.0), 2.4, "Спуститься в паркинг «%s»" % b["name"], func() -> void: GameWorld.instance.empire.garage.walk_in(id))
		if not Parking.has(b, "gates"):
			for bay: Rect2 in info["bays"]:
				kit.point("gate%d" % int(bay.position.x), Vector3(bay.get_center().x, FY, z1 + 4.0), 5.0, func() -> String: return "" if GameWorld.instance.empire.garage.gate_open(id) else "Открыть ворота", func() -> void: GameWorld.instance.empire.garage.push_gate(id))
				(kit.points.back() as Dictionary)["car"] = true
	return info

static func tree(kit: BuildKit, p: Vector3, s: float, solid := true) -> void:
	kit.cyl(p, p + Vector3(0, 2.0 * s, 0), 0.16 * s, Color(0.36, 0.25, 0.16), "matte", 7, solid)
	for q: Vector3 in [Vector3(0, 3.2, 0), Vector3(0.8, 2.7, 0.3), Vector3(-0.7, 2.8, -0.5), Vector3(0.1, 2.6, 0.9)]:
		kit.ball(p + q * s, Vector3(1.3, 1.15, 1.3) * s, Color(0.17 + 0.03 * q.x, 0.4 + 0.03 * q.z, 0.15))

static func _camera(kit: BuildKit, p: Vector3) -> void:
	kit.box(p + Vector3(-0.07, -0.07, -0.16), p + Vector3(0.07, 0.07, 0.16), Color(0.92, 0.92, 0.94), false)
	kit.box(p + Vector3(-0.02, 0.07, -0.02), p + Vector3(0.02, 0.3, 0.02), Color(0.3, 0.3, 0.32), false)
	kit.glow(p + Vector3(-0.02, -0.02, 0.16), p + Vector3(0.02, 0.02, 0.17), Color(1.0, 0.1, 0.1))

static func people(b: Dictionary, info: Dictionary) -> Array:
	if not Parking.has(b, "guard"):
		return []
	return [{"pos": Vector3(float(info["gx"]) + 9.4, FY, float(info["z1"]) + 3.7), "yaw": PI, "anim": "idle", "role": "guard", "key": "g", "f": 0.2}]

# ------------------------------------------------------------------ below
static func half(b: Dictionary) -> float:
	return int(Parking.size_row(b)[1]) * COL * 0.5 + 8.0

## the middle of a place and the way a car stands on it (nose to the drive)
static func place_xf(b: Dictionary, place: int) -> Transform3D:
	var L := half(b)
	if place >= Parking.SHOW0:
		var k := place - Parking.SHOW0
		return Transform3D(Basis(Vector3.UP, PI * 0.25 + PI * 0.5 * k), Vector3(-L - 6.5 - 11.0 * (k % 2), 0.16, 8.9 + (-4.7 if k < 2 else 4.7)))
	if place >= Parking.VIP0:
		var k2 := place - Parking.VIP0
		return Transform3D(Basis(Vector3.UP, PI if k2 < 3 else 0.0), Vector3(-L - 4.5 - 7.2 * (k2 % 3), 0.12, -8.9 + (-5.4 if k2 < 3 else 5.4)))
	var n := int(Parking.size_row(b)[1])
	var f := place / (n * 4)
	var r := (place % (n * 4)) / n
	var c := (place % (n * 4)) % n
	var z: float = [-ZB + DEEP * 0.5, -DEEP * 0.5, DEEP * 0.5, ZB - DEEP * 0.5][r]
	return Transform3D(Basis(Vector3.UP, PI if r % 2 == 0 else 0.0), Vector3((c - (n - 1) * 0.5) * COL, -f * H, z))

## where the lift stands on a floor (cars come and go there)
static func lift_xf(b: Dictionary, f: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(half(b) - 4.6, -f * H, ZB + 0.3 + STRIP * 0.5))

static func door_pos(b: Dictionary, f: int) -> Vector3:
	return Vector3(half(b) - 1.2, -f * H, 0.0)

## one floor; kit.root belongs to this floor alone
static func floor_kit(kit: BuildKit, b: Dictionary, f: int) -> void:
	var L := half(b)
	var n := int(Parking.size_row(b)[1])
	var y := -f * H
	var lk: Dictionary = b["look"]
	var wal := Color(String(lk["wall"]))
	var flo := Color(String(lk["floor"]))
	var li := Color(String(lk["light"]))
	var mk := Color(String(lk["mark"]))
	var acc := Color(String(lk["accent"]))
	var last := f >= int(b["floors"]) - 1
	var z2 := ZB + 0.3
	var z3 := z2 + STRIP
	var gl := "gloss" if flo.get_luminance() < 0.12 or flo.get_luminance() > 0.7 else "matte"
	kit.flat(Rect2(-L, -ZB, L * 2.0, ZB * 2.0 + 0.3), y, flo, gl, 0.4)
	kit.flat(Rect2(-L, z2, L - RAMP, STRIP), y, flo, gl, 0.4)
	kit.flat(Rect2(RAMP, z2, L - RAMP, STRIP), y, flo, gl, 0.4)
	if last:
		kit.flat(Rect2(-RAMP, z2, RAMP * 2.0, STRIP), y, flo, gl, 0.4)
	else:
		_ramp(kit, y, z2, flo, mk)
	# ceiling (open over the ramp that comes down from above)
	var cy := y + H - 0.42
	var ceil_c := Color(0.62, 0.63, 0.65)
	var ck := String(lk["ceil"])
	if ck == "panel" or ck == "hex":
		ceil_c = Color(0.9, 0.9, 0.92)
	elif ck == "dark" or ck == "lines":
		ceil_c = Color(0.06, 0.06, 0.07)
	kit.box(Vector3(-L, cy, -ZB), Vector3(L, cy + 0.02, z2), ceil_c, false)
	for q in ([[-L, L]] if f == 0 else [[-L, -RAMP], [RAMP, L]]):
		kit.box(Vector3(float(q[0]), cy, z2), Vector3(float(q[1]), cy + 0.02, z3), ceil_c, false)
	if f > 0:
		for sx0: float in [-RAMP, RAMP]:
			kit.box(Vector3(sx0 - 0.05, cy, z2), Vector3(sx0 + 0.05, y + H, z3), ceil_c, false)
	_ceiling(kit, ck, L, cy, li, acc)
	# walls
	var h := H - 0.4
	var rooms := f == 0 and (Parking.has(b, "vip") or Parking.has(b, "show"))
	kit.wall_x(-L, L, -ZB - 0.12, y + h, wal, [], 0.24, y)
	kit.wall_x(-L, L, z3 + 0.12, y + h, wal, [], 0.24, y)
	var holes := []
	if rooms and Parking.has(b, "vip"):
		holes.append([-8.9 - 2.8, -8.9 + 2.8, y + 3.0])
	if rooms and Parking.has(b, "show"):
		holes.append([8.9 - 2.8, 8.9 + 2.8, y + 3.0])
	kit.wall_z(-ZB, z3, -L - 0.12, y + h, wal, holes, 0.24, y)
	kit.wall_z(-ZB, z3, L + 0.12, y + h, wal, [], 0.24, y)
	# between the ramps and the last row
	kit.wall_x(-L + 8.0, L - 8.0, z2 - 0.15, y + h, wal, [], 0.24, y)
	if not last:
		kit.box(Vector3(-RAMP, y, z2 + 0.02), Vector3(RAMP, y + 0.9, z2 + 0.06), wal.darkened(0.2), false)
	# pillars with coloured bands
	var c := 0
	while c <= n:
		var x := (c - n * 0.5) * COL
		kit.box(Vector3(x - 0.2, y, -0.3), Vector3(x + 0.2, y + h, 0.3), wal.lightened(0.1))
		kit.box(Vector3(x - 0.21, y + 0.5, -0.31), Vector3(x + 0.21, y + 1.1, 0.31), mk, false)
		c += 3
	# places: lines, numbers, plates for those not bought yet
	var per := n * 4
	var bought := clampi(int(b["places"]) - f * per, 0, per)
	for r in 4:
		var za: float = [-ZB, -DEEP, 0.0, ZB - DEEP][r]
		var have := clampi(bought - r * n, 0, n)
		for k in n + 1:
			if k <= have and have > 0:
				var lx := (k - n * 0.5) * COL
				kit.paint(Rect2(lx - 0.05, za + 0.1, 0.1, DEEP - 0.2), y + 0.012, mk)
		if have > 0:
			var bz: float = za + 0.1 if r % 2 == 0 else za + DEEP - 0.2
			kit.paint(Rect2(-n * 0.5 * COL, bz, have * COL, 0.1), y + 0.012, mk)
		for k2 in have:
			var cx := (k2 + 0.5 - n * 0.5) * COL
			if bool(lk["numbers"]):
				var nz: float = za + DEEP - 0.65 if r % 2 == 0 else za + 0.65
				digits(kit, f * per + r * n + k2 + 1, Vector3(cx, y + 0.014, nz), 0.62, r % 2 == 0, mk)
			if String(lk["lamps"]) == "spots":
				kit.glow(Vector3(cx - 0.25, cy - 0.03, za + DEEP * 0.5 - 0.25), Vector3(cx + 0.25, cy - 0.01, za + DEEP * 0.5 + 0.25), li.lerp(Color.WHITE, 0.4))
		if have < n:
			var x0 := (have - n * 0.5) * COL
			kit.box(Vector3(x0 + 0.1, y, za + (DEEP - 0.35 if r % 2 == 0 else 0.25)), Vector3(n * 0.5 * COL - 0.1, y + 0.7, za + (DEEP - 0.25 if r % 2 == 0 else 0.35)), Color(0.85, 0.5, 0.1))
			kit.box(Vector3(x0 + 0.1, y + 0.25, za + (DEEP - 0.36 if r % 2 == 0 else 0.24)), Vector3(n * 0.5 * COL - 0.1, y + 0.45, za + (DEEP - 0.24 if r % 2 == 0 else 0.36)), Color(0.95, 0.95, 0.95), false)
	# arrows on the drives
	for az: float in [-ZB + DEEP + AISLE * 0.5, ZB - DEEP - AISLE * 0.5]:
		var ax := -L + 11.0
		while ax < L - 9.0:
			_arrow(kit, Vector3(ax, y + 0.013, az), 1.0 if az < 0.0 else -1.0, mk)
			ax += 11.0
	# lamps
	var spots := []
	for az2: float in [-ZB + DEEP + AISLE * 0.5, ZB - DEEP - AISLE * 0.5]:
		var lx2 := -L + 5.0
		while lx2 < L - 3.0:
			if String(lk["lamps"]) == "tubes":
				kit.glow(Vector3(lx2 - 1.6, cy - 0.08, az2 - 0.1), Vector3(lx2 + 1.6, cy - 0.03, az2 + 0.1), li.lerp(Color.WHITE, 0.35))
			spots.append(Vector3(lx2, cy - 0.5, az2))
			lx2 += 7.0
	if String(lk["lamps"]) == "cove":
		for zz: float in [-ZB + 0.03, z3 - 0.08]:
			kit.glow(Vector3(-L + 0.1, cy - 0.35, zz), Vector3(L - 0.1, cy - 0.25, zz + 0.05), li)
		kit.glow(Vector3(-n * 0.5 * COL, cy - 0.12, -0.08), Vector3(n * 0.5 * COL, cy - 0.04, 0.08), li)
	for sx: float in [-L + 4.0, L - 4.0]:
		spots.append(Vector3(sx, cy - 0.5, z2 + STRIP * 0.5))
		kit.glow(Vector3(sx - 0.8, cy - 0.06, z2 + STRIP * 0.5 - 0.1), Vector3(sx + 0.8, cy - 0.02, z2 + STRIP * 0.5 + 0.1), li.lerp(Color.WHITE, 0.35))
	kit.root.set_meta("spots", spots)
	_decor(kit, String(lk["decor"]), L, y, h, z3, acc, f)
	# signs: which floor this is, the lift, the way out
	for yaw: float in [PI * 0.5, -PI * 0.5]:
		var wx := -L + 0.02 if yaw > 0.0 else L - 0.02
		kit.text("−%d" % (f + 1), Vector3(wx, y + 2.1, -ZB + 3.0), 1.9, acc, yaw, 60.0, true)
	_lifts(kit, b, f, y, L, li, acc)
	if rooms:
		_rooms(kit, b, L, wal, flo, li, acc)
	if Parking.has(b, "cctv"):
		for q2: Vector3 in [Vector3(-L + 0.4, y + 3.1, -ZB + 0.5), Vector3(L - 0.4, y + 3.1, -ZB + 0.5), Vector3(-L + 0.4, y + 3.1, ZB - 0.5), Vector3(L - 0.4, y + 3.1, ZB - 1.0)]:
			_camera(kit, q2)

static func _ramp(kit: BuildKit, y: float, z2: float, flo: Color, mk: Color) -> void:
	var a := Vector3(-RAMP, y, z2 + STRIP * 0.5)
	var e := Vector3(RAMP, y - H, z2 + STRIP * 0.5)
	var dir := (e - a).normalized()
	var up := Vector3(-dir.y, dir.x, 0)
	var t := Transform3D(Basis(dir, up, Vector3(0, 0, 1)), (a + e) * 0.5 - up * 0.15)
	kit.box_t(t, Vector3(a.distance_to(e) + 0.25, 0.3, STRIP), flo.darkened(0.08), true)
	for k in 16:
		var q := a.lerp(e, (k + 0.5) / 16.0) + up * 0.005
		kit.box_t(Transform3D(t.basis, q), Vector3(0.08, 0.02, STRIP - 0.6), flo.lightened(0.12))
	for k2 in 8:
		kit.box_t(Transform3D(t.basis, a.lerp(e, (k2 + 0.5) / 8.0) + up * 0.01), Vector3(1.4, 0.02, 0.12), mk)
	# side walls down the ramp
	for z: float in [z2 + 0.03, z2 + STRIP - 0.03]:
		kit.box_t(Transform3D(t.basis, (a + e) * 0.5 + up * 0.5 + Vector3(0, 0, z - (z2 + STRIP * 0.5))), Vector3(a.distance_to(e), 1.0, 0.06), Color(0.8, 0.65, 0.12))

static func _ceiling(kit: BuildKit, kind: String, L: float, cy: float, li: Color, acc: Color) -> void:
	match kind:
		"plain":
			var x := -L + 3.0
			while x < L:
				kit.box(Vector3(x - 0.15, cy - 0.22, -ZB), Vector3(x + 0.15, cy, ZB), Color(0.55, 0.56, 0.58), false)
				x += COL * 3.0
			for z: float in [-ZB + 2.0, 1.2, ZB - 1.6]:
				kit.cyl(Vector3(-L, cy - 0.32, z), Vector3(L, cy - 0.32, z), 0.09, Color(0.7, 0.15, 0.12) if z < 0.0 else Color(0.6, 0.62, 0.65), "metal", 8)
		"panel":
			var x2 := -L + 2.0
			while x2 < L:
				kit.box(Vector3(x2 - 0.02, cy - 0.012, -ZB), Vector3(x2 + 0.02, cy, ZB), Color(0.7, 0.7, 0.72), false)
				x2 += 2.4
		"hex":
			for az: float in [-ZB + DEEP + AISLE * 0.5, ZB - DEEP - AISLE * 0.5]:
				var cx := -L + 5.0
				var k := 0
				while cx < L - 4.0:
					var o := Vector3(cx, cy - 0.05, az + (0.95 if k % 2 == 0 else -0.95))
					for j in 6:
						var a := TAU * j / 6.0
						var b := TAU * (j + 1) / 6.0
						kit.beam(o + Vector3(cos(a), 0, sin(a)) * 1.05, o + Vector3(cos(b), 0, sin(b)) * 1.05, 0.06, li.lerp(Color.WHITE, 0.4), "glow")
					cx += 1.65
					k += 1
		"lines":
			for j2 in 5:
				var z2 := lerpf(-ZB + 2.0, ZB - 2.0, j2 / 4.0)
				kit.glow(Vector3(-L + 0.5, cy - 0.03, z2 - 0.05), Vector3(L - 0.5, cy - 0.005, z2 + 0.05), acc if j2 % 2 == 1 else li)

static func _decor(kit: BuildKit, kind: String, L: float, y: float, h: float, z3: float, acc: Color, f: int) -> void:
	match kind:
		"stripes":
			for q in [[0.9, 0.45, acc], [1.45, 0.12, acc.lightened(0.4)]]:
				var ya := y + float(q[0])
				kit.box(Vector3(-L, ya, -ZB), Vector3(L, ya + float(q[1]), -ZB + 0.02), q[2], false)
				kit.box(Vector3(-L, ya, z3 - 0.02), Vector3(L, ya + float(q[1]), z3), q[2], false)
				kit.box(Vector3(L - 0.02, ya, -ZB), Vector3(L, ya + float(q[1]), z3), q[2], false)
				if f > 0:
					kit.box(Vector3(-L, ya, -ZB), Vector3(-L + 0.02, ya + float(q[1]), z3), q[2], false)
		"art":
			var r := RandomNumberGenerator.new()
			r.seed = 991 + f
			var x := -L + 3.0
			while x < L - 5.0:
				var w := r.randf_range(3.0, 6.0)
				var hue := r.randf()
				for k in 9:
					var c := Color.from_hsv(fmod(hue + r.randf_range(0.0, 0.35), 1.0), 0.75, 0.95)
					var p := Vector3(x + r.randf() * w, y + r.randf_range(0.7, h - 0.6), -ZB + 0.02 + k * 0.002)
					if k % 3 == 0:
						kit.cyl(p, p + Vector3(0, 0, 0.004), r.randf_range(0.25, 0.7), c, "matte", 18)
					else:
						kit.box_t(Transform3D(Basis(Vector3(0, 0, 1), r.randf() * PI), p), Vector3(r.randf_range(0.8, 2.4), r.randf_range(0.12, 0.45), 0.004), c)
				x += w + 2.0
		"plants":
			var x2 := -L + 2.0
			while x2 < L - 1.5:
				kit.box(Vector3(x2, y + 0.1, -ZB), Vector3(x2 + 1.6, y + h - 0.3, -ZB + 0.03), Color(0.5, 0.34, 0.2).darkened(0.1 * (int(x2) % 2)), false)
				x2 += 1.7
			for q3: Vector3 in [Vector3(-L + 0.8, y, -2.5), Vector3(-L + 0.8, y, 2.5), Vector3(L - 0.8, y, -4.5), Vector3(L - 0.8, y, 4.5), Vector3(-L + 0.8, y, -ZB + 1.0), Vector3(L - 0.8, y, -ZB + 7.0)]:
				kit.plant(q3, true)
		"race":
			for k2 in int(L * 2.0 / 0.5):
				for j in 2:
					var cc := Color(0.95, 0.95, 0.95) if (k2 + j) % 2 == 0 else Color(0.06, 0.06, 0.07)
					kit.box(Vector3(-L + k2 * 0.5, y + 1.6 + j * 0.25, -ZB), Vector3(-L + k2 * 0.5 + 0.5, y + 1.85 + j * 0.25, -ZB + 0.02), cc, false)
			for k3 in int(ZB * 2.0 / 1.0):
				kit.box(Vector3(L - 0.02, y, -ZB + k3), Vector3(L, y + 0.5, -ZB + k3 + 1.0), Color(0.85, 0.1, 0.1) if k3 % 2 == 0 else Color(0.95, 0.95, 0.95), false)

static func _lifts(kit: BuildKit, b: Dictionary, f: int, y: float, L: float, li: Color, acc: Color) -> void:
	# people: two doors in the wall at the end of the middle rows
	for sz: float in [-1.0, 1.0]:
		kit.box(Vector3(L - 0.06, y, sz * 1.15 - 0.95), Vector3(L, y + 2.4, sz * 1.15 + 0.95), Color(0.72, 0.74, 0.77), false, "metal")
		kit.box(Vector3(L - 0.08, y, sz * 1.15 - 0.02), Vector3(L - 0.05, y + 2.35, sz * 1.15 + 0.02), Color(0.3, 0.31, 0.33), false)
	kit.text("ЛИФТ", Vector3(L - 0.05, y + 2.85, 0), 0.5, acc, -PI * 0.5, 45.0, true)
	kit.glow(Vector3(L - 0.05, y + 1.05, -0.06), Vector3(L - 0.03, y + 1.25, 0.06), Color(0.3, 1.0, 0.5))
	# cars: the platform at the end of the ramp strip
	if f > 0 and not Parking.has(b, "lift"):
		return
	var t := lift_xf(b, f).origin
	kit.paint(Rect2(t.x - 3.6, t.z - 2.4, 7.2, 4.8), y + 0.012, Color(0.45, 0.47, 0.5), "metal")
	for k in 9:
		for sz2: float in [-1.0, 1.0]:
			kit.paint(Rect2(t.x - 3.6 + k * 0.8, t.z + sz2 * 2.5 - 0.12, 0.4, 0.24), y + 0.014, Color(0.95, 0.75, 0.1))
	for sx: float in [-3.4, 3.4]:
		for sz3: float in [-2.75, 2.75]:
			kit.box(Vector3(t.x + sx - 0.1, y, t.z + sz3 - 0.1), Vector3(t.x + sx + 0.1, y + H - 0.45, t.z + sz3 + 0.1), Color(0.95, 0.75, 0.1), false, "metal")
	kit.text("АВТОЛИФТ" if Parking.has(b, "lift") else "ВЫЕЗД НА УЛИЦУ", Vector3(L - 0.05, y + 2.7, t.z), 0.55, li, -PI * 0.5, 50.0, true, 5.5)

## halls beyond the west wall of the first floor
static func _rooms(kit: BuildKit, b: Dictionary, L: float, wal: Color, flo: Color, li: Color, acc: Color) -> void:
	for q in [["vip", -17.8, -0.1, "РЕДКИЕ МАШИНЫ"], ["show", 0.1, 17.8, "ВЫСТАВКА"]]:
		if not Parking.has(b, String(q[0])):
			continue
		var za: float = q[1]
		var ze: float = q[2]
		var x0 := -L - 24.0
		var x1 := -L - 0.2
		var dark: bool = String(q[0]) == "show"
		var w2 := Color(0.1, 0.1, 0.12) if dark else wal.lerp(Color(0.95, 0.93, 0.9), 0.6)
		kit.flat(Rect2(x0, za, x1 - x0 + 0.25, ze - za), 0.0, Color(0.08, 0.08, 0.09) if dark else Color(0.9, 0.88, 0.84), "gloss", 0.4)
		kit.box(Vector3(x0, H - 0.42, za), Vector3(x1, H - 0.4, ze), Color(0.05, 0.05, 0.06) if dark else Color(0.92, 0.92, 0.94), false)
		kit.wall_x(x0, x1, za, H - 0.4, w2)
		kit.wall_x(x0, x1, ze, H - 0.4, w2)
		kit.wall_z(za, ze, x0, H - 0.4, w2)
		var zc := (za + ze) * 0.5
		kit.text(String(q[3]), Vector3(-L + 0.03, 3.25, zc), 0.45, acc, PI * 0.5, 45.0, true)
		if dark:
			for k in Parking.SHOW_N:
				var o := place_xf(b, Parking.SHOW0 + k).origin
				kit.cyl(Vector3(o.x, 0.0, o.z), Vector3(o.x, 0.16, o.z), 3.0, Color(0.2, 0.2, 0.23), "gloss", 36)
				kit.cyl(Vector3(o.x, 0.04, o.z), Vector3(o.x, 0.1, o.z), 3.05, acc, "glow", 36)
				kit.cyl(Vector3(o.x, H - 0.5, o.z), Vector3(o.x, H - 0.44, o.z), 1.2, li, "glow", 24)
			for k2 in 6:
				kit.glow(Vector3(x0 + 0.13, 0.4 + k2 * 0.5, za + 0.3), Vector3(x0 + 0.16, 0.44 + k2 * 0.5, ze - 0.3), acc.lerp(Color(0.5, 0.2, 1.0), k2 / 6.0))
		else:
			for k3 in Parking.VIP_N:
				var o2 := place_xf(b, Parking.VIP0 + k3).origin
				kit.box(Vector3(o2.x - 1.5, 0.0, o2.z - 2.9), Vector3(o2.x + 1.5, 0.12, o2.z + 2.9), Color(0.25, 0.25, 0.28), true, "gloss")
				kit.glow(Vector3(o2.x - 1.52, 0.02, o2.z - 2.92), Vector3(o2.x + 1.52, 0.06, o2.z + 2.92), li)
				kit.glow(Vector3(o2.x - 0.9, H - 0.46, o2.z - 1.6), Vector3(o2.x + 0.9, H - 0.43, o2.z + 1.6), li)
				kit.text("VIP %d" % (k3 + 1), Vector3(o2.x, 2.6, za + 0.15 if k3 < 3 else ze - 0.15), 0.5, acc, 0.0 if k3 < 3 else PI, 30.0, true)
		var sp: Array = kit.root.get_meta("spots")
		for lx: float in [x0 + 6.0, x1 - 6.0]:
			sp.append(Vector3(lx, H - 0.9, zc))

static func _arrow(kit: BuildKit, p: Vector3, s: float, c: Color) -> void:
	kit.paint(Rect2(p.x - 0.9, p.z - 0.09, 1.5, 0.18), p.y, c)
	var m := kit.mb("matte")
	m.col = c
	m.add_tri(p + Vector3(s * 1.3, 0, 0), p + Vector3(s * 0.55, 0, -0.42), p + Vector3(s * 0.55, 0, 0.42), Vector3.UP)

const SEG := {0: "abcdef", 1: "bc", 2: "abged", 3: "abgcd", 4: "fgbc", 5: "afgcd", 6: "afgedc", 7: "abc", 8: "abcdefg", 9: "abcdfg"}
## a number painted on the floor (one mesh for all of them: a label for each would cost a draw call apiece)
static func digits(kit: BuildKit, num: int, p: Vector3, size: float, from_plus: bool, c: Color) -> void:
	var s := str(num)
	var w := size * 0.55
	var k := 0
	for ch in s:
		var ox := (k - (s.length() - 1) * 0.5) * (w + size * 0.22)
		for g in String(SEG[int(ch)]):
			var r: Rect2
			var t := size * 0.13
			match g:
				"a": r = Rect2(-w * 0.5, -size * 0.5, w, t)
				"g": r = Rect2(-w * 0.5, -t * 0.5, w, t)
				"d": r = Rect2(-w * 0.5, size * 0.5 - t, w, t)
				"b": r = Rect2(w * 0.5 - t, -size * 0.5, t, size * 0.5)
				"c": r = Rect2(w * 0.5 - t, 0, t, size * 0.5)
				"f": r = Rect2(-w * 0.5, -size * 0.5, t, size * 0.5)
				"e": r = Rect2(-w * 0.5, 0, t, size * 0.5)
			if from_plus:
				kit.paint(Rect2(p.x + ox + r.position.x, p.z + r.position.y, r.size.x, r.size.y), p.y, c)
			else:
				kit.paint(Rect2(p.x - ox - r.end.x, p.z - r.end.y, r.size.x, r.size.y), p.y, c)
		k += 1
