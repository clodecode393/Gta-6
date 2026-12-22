class_name CustomCar
extends RefCounted
## The 3D model of a car the player designed: a body drawn over cross-sections (own length, width, height, nose,
## window line, roof, tail), with real wheel arches, glass house, doors and seams, chosen modules (bumpers, hoods, skirts,
## fenders, wings, lamps, rims) and a salon in the chosen colours. Returns the same dictionary as VehicleCatalog._car().

const P_PAINT := 0
const P_DARK := 1
const P_CHROME := 2

static func _z(f: float, L: float) -> float:
	return f * L - L * 0.5

static func _top_curve(pr: Dictionary, L: float) -> PackedVector2Array:
	var low: PackedVector2Array = pr["lower"]
	var o := PackedVector2Array()
	for i in range(2, low.size() - 2):
		o.append(Vector2((L * 0.5 - low[i].x) / L, low[i].y))
	return o

static func _at(c: PackedVector2Array, f: float) -> float:
	if f <= c[0].x:
		return c[0].y
	for i in range(1, c.size()):
		if f <= c[i].x:
			return lerpf(c[i - 1].y, c[i].y, (f - c[i - 1].x) / maxf(c[i].x - c[i - 1].x, 0.0001))
	return c[c.size() - 1].y

## everything the parts need to find their place on the body
class Frame:
	var L := 4.0
	var W := 1.8
	var H := 1.4
	var c := 0.25
	var wr := 0.33
	var top: PackedVector2Array
	var axles := [0.19, 0.81]
	var bulge := 0.012
	func hw(f: float) -> float:
		var k := 1.0
		if f < 0.16:
			k -= 0.15 * pow(1.0 - f / 0.16, 2.0)
		elif f > 0.87:
			k -= 0.1 * pow((f - 0.87) / 0.13, 2.0)
		var w := W * 0.5 * k
		for a: float in axles:
			w += bulge * exp(-pow((f - a) / 0.085, 2.0))
		return w
	func y(f: float) -> float:
		return (CustomCar._at(top, f - 0.018) + CustomCar._at(top, f) * 2.0 + CustomCar._at(top, f + 0.018)) * 0.25
	func arch(f: float) -> float:
		var R := wr * 1.17
		for a: float in axles:
			var dz := (f - a) * L
			if absf(dz) < R:
				return wr + sqrt(R * R - dz * dz)
		return c
	## the right half of the section at f, from the sill to the middle of the hood
	func section(f: float) -> Array:
		var h := hw(f)
		var t := y(f)
		var b := maxf(c, arch(f))
		var ft := maxf(t, b + 0.075) if b > c + 0.01 else t
		var crown := 0.014 * W
		return [Vector2(h * 0.955, b), Vector2(h, maxf(c + (t - c) * 0.42, b + 0.015)), Vector2(h * 0.985, maxf(c + (t - c) * 0.8, b + 0.04)), Vector2(h * 0.89, ft),
			Vector2(minf(h * 0.6, W * 0.5 - 0.47), (lerpf(ft, t, 0.75) if b < t - 0.03 else b + 0.03) + crown * 0.4), Vector2(W * 0.155, t + crown * 0.9), Vector2(W * 0.045, t + crown), Vector2(0.0, t + crown)]

static func build(s: Dictionary) -> Dictionary:
	var d: Dictionary = s["design"]
	var fr := Frame.new()
	fr.L = s["len"]; fr.W = s["wid"]; fr.H = s["hgt"]; fr.wr = s["wr"]
	fr.c = fr.wr * 0.72
	fr.bulge = {"wide": 0.055, "gt": 0.075}.get(String(d["fenders"]), 0.014)
	var pr := VehicleCatalog._body_profile(s, fr.L, fr.H, fr.c)
	fr.top = _top_curve(pr, fr.L)
	var paint := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	var salon := MeshBuilder.new()
	var cab := _cabin(paint, glass, fr, d, pr, String(s["body"]))
	_shell(paint, fr, d, false, cab)
	_arches(paint, fr, d)
	_seams(paint, fr, d, pr)
	# grille, lamps and simple wings are the same modules the other cars have
	var s2 := s.duplicate()
	for k in ["intakes", "rails", "fenders", "scoop"]:
		s2[k] = false
	for k2 in ["lights", "tail"]:
		if String(s[k2]) in ["blade", "vert"]:
			s2[k2] = "none"
	if String(d["wing"]) in ["roof", "gt", "swan", "fin"]:
		s2["wing"] = ""
	if String(d["exhaust"]) in ["twin", "side"]:
		s2["exhaust"] = ""
	var ly := VehicleCatalog._real_details(paint, lights, s2, pr, fr.L, fr.W * 0.88, fr.H, fr.c)
	_lamps(lights, fr, d, pr, ly)
	_front(paint, fr, d, pr)
	_hood(paint, fr, d, pr)
	_sides(paint, fr, d, pr, String(s["body"]))
	_rear(paint, fr, d, pr)
	_wing(paint, fr, d, pr)
	var seat := Vector3(-fr.W * 0.21, fr.c + 0.1, _z(lerpf(float(cab["rf"]), float(cab["rr"]), 0.42), fr.L))
	_salon(salon, fr, d, pr, cab, seat, int(s["seats"]))
	var mesh := paint.commit(null, VehicleCatalog.paint_mat())
	glass.commit(mesh, VehicleCatalog.glass_mat())
	lights.commit(mesh, VehicleCatalog.lights_mat())
	var lod := MeshBuilder.new()
	_shell(lod, fr, d, true)
	VehicleCatalog._part(lod, 5)
	_cabin_lod(lod, fr, pr, cab)
	VehicleCatalog._part(lod, 3)
	for a: float in fr.axles:
		for sd: float in [-1.0, 1.0]:
			var x := sd * (fr.W * 0.5 - fr.wr * 0.3)
			lod.add_cylinder(Vector3(x - 0.12, fr.wr, _z(a, fr.L)), Vector3(x + 0.12, fr.wr, _z(a, fr.L)), fr.wr, fr.wr, 8, true)
	var tw := float((s["setup"] as Dictionary)["width"]) * 0.001
	var wheels := []
	for i in 2:
		for sd2: float in [-1.0, 1.0]:
			wheels.append({"pos": Vector3(sd2 * (fr.W * 0.5 + fr.bulge * 0.7 - tw * 0.5 - 0.02), fr.wr + 0.12, _z(fr.axles[i], fr.L)), "steer": i == 0,
				"drive": s["drive"] == "awd" or (s["drive"] == "fwd" and i == 0) or (s["drive"] == "rwd" and i > 0), "r": fr.wr})
	var tail_y := clampf(float(pr["tail_y"]) - 0.12, fr.c + 0.22, 9.0)
	return {"body": mesh, "wheel": wheel_of(s, s["setup"]), "wheels": wheels, "seat": seat, "exit": Vector3(-fr.W * 0.5 - 0.9, 0.3, seat.z),
		"size": Vector3(fr.W, fr.H - fr.c, fr.L), "center_y": fr.c + (fr.H - fr.c) * 0.5, "lod": lod.commit(null, VehicleCatalog.paint_mat()), "head_y": ly,
		"salon": salon.commit(null, Mats.get_mat("vcolor")), "nose": Vector3(0, minf(ly + 0.02, fr.y(0.0) - 0.06), -fr.L * 0.5 - 0.075),
		"tail": Vector3(0, tail_y, fr.L * 0.5 + 0.045), "door": Vector3(fr.hw(0.5) + 0.012, lerpf(fr.c, float(pr["belt"]), 0.6), seat.z + 0.05),
		"hood": Vector3(0, fr.y(0.14) + 0.014 * fr.W + 0.03, _z(0.15, fr.L)), "wheel_w": tw}

# ------------------------------------------------------------------ body
static func _second(d: Dictionary, f: float, j: int, i: int, x: float) -> bool:
	match String(d["stripe"]):
		"double": return j == 5
		"single": return j >= 5
		"side": return j == 1 and f > 0.1 and f < 0.92
		"lower": return j == 0
		"nose": return f < 0.13 or f > 0.9
		"diag": return fmod(f * 2.4 + (0.0 if j >= 4 else 0.12 * (3 - j)) + (0.25 if x > 0.0 else 0.0), 1.0) < 0.34
		"check": return f > 0.5 and (i + j) % 2 == 0
	return false

## cab: the cabin; the body is open under it, so that the driver sees the dashboard and not the paint
static func _shell(mb: MeshBuilder, fr: Frame, d: Dictionary, low: bool, cab := {}) -> void:
	var fs: Array[float] = [0.0, 0.015, 0.045, 0.1, 0.3, 0.42, 0.5, 0.58, 0.68, 0.9, 0.955, 0.985, 1.0]
	if not low:
		fs.append_array([0.07, 0.35, 0.93] as Array[float])
		for p in fr.top:
			fs.append(clampf(p.x, 0.0, 1.0))
		var R := fr.wr * 1.17 / fr.L
		for a: float in fr.axles:
			for k in 11:
				fs.append(a - cos(PI * k / 10.0) * R * 0.9999)
	else:
		fs.append_array([0.19, 0.81, 0.14, 0.24, 0.76, 0.86] as Array[float])
	var o0 := 2.0
	var o1 := -2.0
	if not cab.is_empty():
		o0 = float(cab["fa"]) + 0.012
		o1 = float(cab["rr"]) + (0.0 if bool(cab["open"]) else 0.12 / fr.L)
		fs.append_array([o0, o1] as Array[float])
	fs.sort()
	var st: Array[float] = []
	for f in fs:
		if st.is_empty() or f - st[st.size() - 1] > 0.0035:
			st.append(f)
	var rows := []
	for f2 in st:
		var row := fr.section(f2)
		if f2 > o0 - 0.004 and f2 < o1 + 0.004:
			row[4] = Vector2(maxf((row[4] as Vector2).x, float(cab["gb0"]) - 0.035), lerpf((row[4] as Vector2).y, (row[3] as Vector2).y, 0.5))
		rows.append(row)
	var n := st.size()
	var m := 8
	for sd: float in [1.0, -1.0]:
		var pos := []
		for i in n:
			var line := PackedVector3Array()
			for j in m:
				var v: Vector2 = rows[i][j]
				line.append(Vector3(v.x * sd, v.y, _z(st[i], fr.L)))
			pos.append(line)
		var nor := []
		for i in n:
			var ln := PackedVector3Array()
			for j in m:
				var a: Vector3 = pos[maxi(i - 1, 0)][j]
				var b: Vector3 = pos[mini(i + 1, n - 1)][j]
				var c0: Vector3 = pos[i][maxi(j - 1, 0)]
				var c1: Vector3 = pos[i][mini(j + 1, m - 1)]
				var nn := (c1 - c0).cross(b - a) * sd
				if nn.length_squared() < 1e-12:
					nn = Vector3(sd, 0, 0)
				nn = nn.normalized()
				if nn.dot(Vector3(sd * 0.6, 0.8, 0)) < 0.0:
					nn = -nn
				ln.append(nn)
			nor.append(ln)
		for i in n - 1:
			var fm := (st[i] + st[i + 1]) * 0.5
			for j in m - 1:
				if j >= 4 and fm > o0 and fm < o1:
					continue
				VehicleCatalog._part(mb, 0, _second(d, fm, j, i, sd))
				if String(d["doors"]) == "carbon" and not low and j < 2 and fm > 0.37 and fm < 0.6:
					VehicleCatalog._part(mb, 1)
				var ia := mb.add_vert(pos[i][j], nor[i][j], Vector2.ZERO)
				var ib := mb.add_vert(pos[i + 1][j], nor[i + 1][j], Vector2.ZERO)
				var ic := mb.add_vert(pos[i + 1][j + 1], nor[i + 1][j + 1], Vector2.ZERO)
				var id := mb.add_vert(pos[i][j + 1], nor[i][j + 1], Vector2.ZERO)
				var out: Vector3 = nor[i][j] + nor[i + 1][j + 1]
				mb.tri_idx(ia, ib, ic, out)
				mb.tri_idx(ia, ic, id, out)
		# nose and tail
		for e in [0, n - 1]:
			var nz := Vector3(0, 0, -1.0 if e == 0 else 1.0)
			VehicleCatalog._part(mb, 0, String(d["stripe"]) == "nose")
			var base: Vector3 = Vector3(0, fr.c + 0.02, pos[e][0].z)
			for j in m - 1:
				mb.add_tri(base, pos[e][j], pos[e][j + 1], nz)
	VehicleCatalog._part(mb, 1)
	var fl := fr.c + 0.015
	mb.add_quad(Vector3(-fr.W * 0.42, fl, -fr.L * 0.48), Vector3(fr.W * 0.42, fl, -fr.L * 0.48), Vector3(fr.W * 0.42, fl, fr.L * 0.48), Vector3(-fr.W * 0.42, fl, fr.L * 0.48), Vector3.DOWN)

static func _arches(mb: MeshBuilder, fr: Frame, d: Dictionary) -> void:
	var R := fr.wr * 1.17
	var flare: float = {"wide": 0.035, "gt": 0.05, "plastic": 0.045}.get(String(d["fenders"]), 0.0)
	for a: float in fr.axles:
		var z0 := _z(a, fr.L)
		for sd: float in [-1.0, 1.0]:
			var xo := fr.hw(a) * 0.985
			var xi := fr.W * 0.5 - 0.46
			VehicleCatalog._part(mb, 1)
			var n := 10
			for k in n:
				var t0 := PI * k / n
				var t1 := PI * (k + 1) / n
				var p0 := Vector3(0, maxf(fr.wr + sin(t0) * R, fr.c), z0 - cos(t0) * R)
				var p1 := Vector3(0, maxf(fr.wr + sin(t1) * R, fr.c), z0 - cos(t1) * R)
				var o := Vector3(sd * xo, 0, 0)
				var i := Vector3(sd * xi, 0, 0)
				var mid := Vector3(0, fr.wr, z0)
				mb.add_quad(p0 + o, p1 + o, p1 + i, p0 + i, (mid - (p0 + p1) * 0.5).normalized())
				mb.add_tri(Vector3(sd * xi, fr.c, z0), p0 + i, p1 + i, Vector3(sd, 0, 0))
				if flare > 0.0:
					VehicleCatalog._part(mb, 1 if String(d["fenders"]) == "plastic" else 0)
					var out := Vector3(sd * (xo + flare), 0, 0)
					var g0 := Vector3(0, fr.wr + sin(t0) * (R + 0.085), z0 - cos(t0) * (R + 0.085))
					var g1 := Vector3(0, fr.wr + sin(t1) * (R + 0.085), z0 - cos(t1) * (R + 0.085))
					var ins := Vector3(sd * (xo - 0.03), 0, 0)
					mb.add_quad(p0 + out, p1 + out, g1 + ins, g0 + ins, Vector3(sd, 0.35, 0).normalized())
					mb.add_quad(p0 + out, p1 + out, p1 + o * 0.95, p0 + o * 0.95, (mid - (p0 + p1) * 0.5).normalized())
					VehicleCatalog._part(mb, 1)

static func _beam(mb: MeshBuilder, a: Vector3, b: Vector3, w: float, h: float) -> void:
	var dir := b - a
	if dir.length() < 0.01:
		return
	var z := dir.normalized()
	var x := Vector3.UP.cross(z)
	x = Vector3.RIGHT if x.length() < 0.01 else x.normalized()
	var y := z.cross(x)
	mb.add_box_t(Transform3D(Basis(x, y, z), (a + b) * 0.5), Vector3(w, h, dir.length()), true)

static func _cabin(paint: MeshBuilder, glass: MeshBuilder, fr: Frame, d: Dictionary, pr: Dictionary, body: String) -> Dictionary:
	var cab: PackedVector2Array = pr["cabin"]
	var p := []
	for v in cab:
		p.append(Vector2((fr.L * 0.5 - v.x) / fr.L, v.y))
	var fa: float = p[0].x; var fb: float = p[1].x; var fc: float = p[2].x; var fd: float = p[3].x
	var tall := body in ["suv", "suv_coupe", "boxy", "pickup"]
	var gt := fr.W * 0.5 * (0.8 if body == "boxy" else (0.75 if tall else (0.6 if body == "proto" else (0.66 if body in ["mid", "wedge", "hyper"] else 0.7))))
	var gb0 := fr.hw(fa) * 0.86
	var gb1 := fr.hw(fd) * (0.86 if body not in ["mid", "wedge", "hyper", "proto"] else 0.7)
	var ya := fr.y(fa) + 0.0
	var yd: float = maxf(p[3].y, 0.0)
	var open := body == "roadster"
	var o := {"rf": fb, "rr": fc, "fa": fa, "fd": fd, "gt": gt, "gb0": gb0, "gb1": gb1, "ya": ya, "yd": yd, "open": open}
	var A := Vector3(gb0, ya, _z(fa, fr.L))
	var B := Vector3(gt, fr.H - 0.01, _z(fb, fr.L))
	var C := Vector3(gt, fr.H - 0.02, _z(fc, fr.L))
	var D := Vector3(gb1, yd, _z(fd, fr.L))
	var mir := Vector3(-1, 1, 1)
	if open:
		B = Vector3(gt * 1.08, fr.H - 0.12, _z(fb - 0.03, fr.L))
	var nw := (B - A).cross(Vector3.RIGHT).normalized()
	if nw.y < 0.0:
		nw = -nw
	glass.col = Color(1, 1, 1)
	glass.add_quad(A * mir, A, B, B * mir, nw)
	o["B"] = B
	var fw := 0.055
	VehicleCatalog._part(paint, 0, String(d["roof"]) == "second")
	if String(d["roof"]) == "black":
		VehicleCatalog._part(paint, 1)
	for sd: float in [1.0, -1.0]:
		var m := Vector3(sd, 1, 1)
		_beam(paint, A * m, B * m, fw, 0.05)
		if not open:
			_beam(paint, B * m, C * m, fw, 0.05)
			_beam(paint, C * m, D * m, fw * (2.2 if body in ["coupe", "rear911", "mid", "wedge", "hyper", "hatch", "proto"] else 1.4), 0.05)
	_beam(paint, B * mir, B, 0.06, 0.05)
	if open:
		# roll-over hoops and the folded top
		VehicleCatalog._part(paint, 1)
		for sx: float in [-0.2, 0.2]:
			_beam(paint, Vector3(sx * fr.W - 0.14, yd + 0.02, _z(fc - 0.03, fr.L)), Vector3(sx * fr.W - 0.14, yd + 0.26, _z(fc - 0.03, fr.L)), 0.04, 0.04)
			_beam(paint, Vector3(sx * fr.W + 0.14, yd + 0.02, _z(fc - 0.03, fr.L)), Vector3(sx * fr.W + 0.14, yd + 0.26, _z(fc - 0.03, fr.L)), 0.04, 0.04)
			paint.add_box(Vector3(sx * fr.W - 0.16, yd + 0.24, _z(fc - 0.03, fr.L) - 0.02), Vector3(sx * fr.W + 0.16, yd + 0.28, _z(fc - 0.03, fr.L) + 0.03), true)
		return o
	# side windows (the lower edge follows the window line)
	for sd2: float in [1.0, -1.0]:
		var m2 := Vector3(sd2, 1, 1)
		var ns := (C - B).cross(A - B).normalized()
		if ns.x < 0.0:
			ns = -ns
		glass.add_quad(A * m2, B * m2, C * m2, D * m2, Vector3(ns.x * sd2, ns.y, ns.z))
		# B pillar
		if fc - fb > 0.14:
			var fm := lerpf(fb, fc, 0.52 if body not in ["coupe", "rear911"] else 0.8)
			var kk := inverse_lerp(fa, fd, fm)
			var lo := Vector3(lerpf(gb0, gb1, kk), lerpf(ya, yd, kk), _z(fm + 0.01, fr.L))
			var hi := Vector3(gt, fr.H - 0.02, _z(fm, fr.L))
			VehicleCatalog._part(paint, 1)
			_beam(paint, lo * m2 + Vector3(sd2 * 0.006, 0, 0), hi * m2 + Vector3(sd2 * 0.006, 0, 0), 0.03, 0.07)
		if String(d["doors"]) == "race":
			VehicleCatalog._part(paint, 1)
			for k in 4:
				var t := (k + 1) / 5.0
				_beam(paint, A.lerp(B, t) * m2 + Vector3(sd2 * 0.01, 0, 0.12), lerp(D, C, t) * m2 + Vector3(sd2 * 0.01, 0, -0.2), 0.012, 0.012)
	var nr := (D - C).cross(Vector3.RIGHT).normalized()
	if nr.y < 0.0:
		nr = -nr
	var rear := Vector3(minf(gt, gb1), 0, 0)
	glass.add_quad(C * mir, C, D, D * mir, nr)
	# roof, slightly arched, with its lining
	var gl := String(d["roof"]) == "glass"
	VehicleCatalog._part(paint, 0, String(d["roof"]) == "second")
	if String(d["roof"]) == "black":
		VehicleCatalog._part(paint, 1)
	var xs := [-1.0, -0.62, -0.17, -0.05, 0.05, 0.17, 0.62, 1.0]
	for i in xs.size() - 1:
		var x0: float = xs[i]; var x1: float = xs[i + 1]
		var h0 := fr.H + 0.022 * (1.0 - x0 * x0); var h1 := fr.H + 0.022 * (1.0 - x1 * x1)
		var tgt := glass if gl and absf(x0 + x1) < 1.6 else paint
		if tgt == paint and String(d["roof"]) != "black":
			var on: bool = (String(d["stripe"]) == "double" and i in [2, 4]) or (String(d["stripe"]) == "single" and i in [2, 3, 4])
			VehicleCatalog._part(paint, 0, on != (String(d["roof"]) == "second"))
		tgt.add_quad(Vector3(x0 * gt, h0, B.z), Vector3(x1 * gt, h1, B.z), Vector3(x1 * gt, h1 - 0.01, C.z), Vector3(x0 * gt, h0 - 0.01, C.z), Vector3((x0 + x1) * 0.12, 1, 0).normalized())
	if not gl:
		VehicleCatalog._part(paint, 1)
		paint.add_quad(Vector3(-gt, fr.H - 0.03, B.z), Vector3(gt, fr.H - 0.03, B.z), Vector3(gt, fr.H - 0.03, C.z), Vector3(-gt, fr.H - 0.03, C.z), Vector3.DOWN)
	if String(d["roof"]) == "rails":
		VehicleCatalog._part(paint, 2)
		for sd3: float in [-1.0, 1.0]:
			paint.add_box(Vector3(sd3 * gt * 0.94 - 0.02, fr.H + 0.05, B.z + 0.12), Vector3(sd3 * gt * 0.94 + 0.02, fr.H + 0.085, C.z - 0.08), true)
			for zz: float in [B.z + 0.14, (B.z + C.z) * 0.5, C.z - 0.1]:
				paint.add_box(Vector3(sd3 * gt * 0.94 - 0.018, fr.H, zz - 0.03), Vector3(sd3 * gt * 0.94 + 0.018, fr.H + 0.06, zz + 0.03))
	# wipers and rear shelf
	VehicleCatalog._part(paint, 1)
	for sx2: float in [-0.45, 0.12]:
		_beam(paint, Vector3(sx2 * fr.W * 0.5, ya + 0.02, A.z - 0.02), Vector3(sx2 * fr.W * 0.5 + 0.42, ya + 0.06, A.z + 0.02), 0.012, 0.012)
	return o

static func _cabin_lod(mb: MeshBuilder, fr: Frame, pr: Dictionary, o: Dictionary) -> void:
	if bool(o["open"]):
		mb.add_box(Vector3(-fr.W * 0.36, float(o["ya"]) - 0.05, _z(float(o["rf"]), fr.L)), Vector3(fr.W * 0.36, float(o["ya"]) + 0.12, _z(float(o["rr"]), fr.L)))
		return
	VehicleCatalog._extrude(mb, pr["cabin"], fr.W * 0.76, 0.05)
	VehicleCatalog._part(mb, 0)
	var gt := float(o["gt"])
	mb.add_box(Vector3(-gt, fr.H - 0.02, _z(float(o["rf"]), fr.L)), Vector3(gt, fr.H + 0.02, _z(float(o["rr"]), fr.L)))

## the gaps between the panels, door handles, mirrors, fuel cap
static func _seams(mb: MeshBuilder, fr: Frame, d: Dictionary, pr: Dictionary) -> void:
	VehicleCatalog._part(mb, 1)
	var doors: Array = [0.365, 0.6]
	if String(d["body"]) in ["sedan", "wagon", "luxury", "suv", "suv_coupe", "boxy", "hatch"]:
		doors = [0.345, 0.52, 0.665]
	elif String(d["body"]) in ["mid", "wedge", "hyper", "proto"]:
		doors = [0.35, 0.56]
	for f: float in doors:
		var sec := fr.section(f)
		for sd: float in [-1.0, 1.0]:
			for j in 3:
				var a: Vector2 = sec[j]
				var b: Vector2 = sec[j + 1]
				var z := _z(f, fr.L)
				var e := 0.004
				mb.add_quad(Vector3(sd * (a.x + e), a.y, z - 0.006), Vector3(sd * (a.x + e), a.y, z + 0.006), Vector3(sd * (b.x + e), b.y + e, z + 0.006), Vector3(sd * (b.x + e), b.y + e, z - 0.006), Vector3(sd, 0.2, 0).normalized())
	# hood and boot lids
	for f2: float in [0.06, clampf(float(pr["hood_x"]) * -1.0 / fr.L + 0.5 - 0.02, 0.1, 0.5), clampf(0.5 - float(pr["rr_x"]) / fr.L + 0.14, 0.6, 0.93)]:
		var s2 := fr.section(f2)
		var z2 := _z(f2, fr.L)
		for sd2: float in [-1.0, 1.0]:
			for j2 in range(3, 7):
				var a2: Vector2 = s2[j2]
				var b2: Vector2 = s2[j2 + 1]
				mb.add_quad(Vector3(sd2 * a2.x, a2.y + 0.004, z2 - 0.006), Vector3(sd2 * a2.x, a2.y + 0.004, z2 + 0.006), Vector3(sd2 * b2.x, b2.y + 0.004, z2 + 0.006), Vector3(sd2 * b2.x, b2.y + 0.004, z2 - 0.006), Vector3.UP)
	if String(d["doors"]) in ["std", "carbon"]:
		VehicleCatalog._part(mb, 2)
		for i in range(1, doors.size()):
			var fh: float = doors[i] - 0.045
			var v: Vector2 = fr.section(fh)[2]
			for sd3: float in [-1.0, 1.0]:
				mb.add_box(Vector3(sd3 * v.x - 0.012, v.y - 0.015, _z(fh, fr.L) - 0.09), Vector3(sd3 * v.x + 0.012, v.y + 0.012, _z(fh, fr.L) + 0.06), true)
	# mirrors
	var fm := clampf(0.5 - float(pr["hood_x"]) / fr.L + 0.045, 0.2, 0.5)
	var vm: Vector2 = fr.section(fm)[3]
	for sd4: float in [-1.0, 1.0]:
		VehicleCatalog._part(mb, 1)
		mb.add_box(Vector3(sd4 * vm.x - 0.05, vm.y - 0.01, _z(fm, fr.L) - 0.03), Vector3(sd4 * vm.x + 0.07, vm.y + 0.06, _z(fm, fr.L) + 0.03), true)
		VehicleCatalog._part(mb, 0, String(d["roof"]) == "second")
		mb.add_box(Vector3(sd4 * (vm.x + 0.13) - 0.09, vm.y + 0.03, _z(fm, fr.L) - 0.07), Vector3(sd4 * (vm.x + 0.13) + 0.09, vm.y + 0.16, _z(fm, fr.L) + 0.02), true)
		VehicleCatalog._part(mb, 2)
		mb.add_quad(Vector3(sd4 * (vm.x + 0.13) - 0.08, vm.y + 0.04, _z(fm, fr.L) + 0.024), Vector3(sd4 * (vm.x + 0.13) + 0.08, vm.y + 0.04, _z(fm, fr.L) + 0.024), Vector3(sd4 * (vm.x + 0.13) + 0.08, vm.y + 0.15, _z(fm, fr.L) + 0.024), Vector3(sd4 * (vm.x + 0.13) - 0.08, vm.y + 0.15, _z(fm, fr.L) + 0.024), Vector3(0, 0, 1))

# ------------------------------------------------------------------ modules
static func _lamps(lights: MeshBuilder, fr: Frame, d: Dictionary, pr: Dictionary, hl: float) -> void:
	var fz := -fr.L * 0.5 - 0.02
	var rz := fr.L * 0.5 + 0.02
	var W := fr.W * 0.88
	var tl := clampf(float(pr["tail_y"]) - 0.12, fr.c + 0.22, 9.0)
	for sx: float in [-1.0, 1.0]:
		lights.col = Color(0, 0, 0)
		if String(d["lights"]) == "blade":
			for k in 3:
				_beam(lights, Vector3(sx * W * (0.2 + 0.085 * k), hl - 0.03 + 0.018 * k, fz - 0.012), Vector3(sx * W * (0.29 + 0.085 * k), hl + 0.015 + 0.02 * k, fz - 0.012), 0.02, 0.026)
			_beam(lights, Vector3(sx * W * 0.455, hl + 0.06, fz), Vector3(sx * W * 0.43, hl - 0.16, fz), 0.02, 0.022)
		elif String(d["lights"]) == "vert":
			lights.add_box(Vector3(sx * W * 0.4 - 0.05, hl - 0.2, fz - 0.015), Vector3(sx * W * 0.4 + 0.05, hl + 0.06, fz + 0.04))
			lights.add_box(Vector3(sx * W * 0.31 - 0.035, hl - 0.06, fz - 0.015), Vector3(sx * W * 0.31 + 0.035, hl + 0.06, fz + 0.04))
		lights.col = Color(0.2, 0, 0)
		if String(d["tail"]) == "blade":
			for k2 in 3:
				_beam(lights, Vector3(sx * W * 0.47, tl - 0.05 + 0.055 * k2, rz - 0.01), Vector3(sx * W * (0.24 + 0.04 * k2), tl - 0.02 + 0.045 * k2, rz - 0.01), 0.02, 0.018)

static func _front(mb: MeshBuilder, fr: Frame, d: Dictionary, _pr: Dictionary) -> void:
	var c := fr.c
	var fz := -fr.L * 0.5
	var wn := fr.hw(0.0)
	var kind := String(d["fbump"])
	VehicleCatalog._part(mb, 1)
	mb.add_box(Vector3(-wn * 0.98, c - 0.01, fz - 0.03), Vector3(wn * 0.98, c + 0.05, fz + 0.2), true)
	match kind:
		"sport":
			for sx: float in [-1.0, 1.0]:
				mb.add_box(Vector3(sx * wn * 0.78 - 0.13, c + 0.06, fz - 0.015), Vector3(sx * wn * 0.78 + 0.13, c + 0.2, fz + 0.03))
			mb.add_box(Vector3(-wn, c - 0.03, fz - 0.08), Vector3(wn, c - 0.01, fz + 0.2), true)
		"splitter", "race":
			mb.add_box(Vector3(-wn * 1.05, c - 0.05, fz - 0.16), Vector3(wn * 1.05, c - 0.025, fz + 0.3), true)
			VehicleCatalog._part(mb, 2)
			for sx2: float in [-0.5, 0.5]:
				_beam(mb, Vector3(sx2 * wn * 2.0 * 0.6, c - 0.03, fz - 0.12), Vector3(sx2 * wn * 2.0 * 0.6, c + 0.12, fz - 0.01), 0.012, 0.012)
			VehicleCatalog._part(mb, 1)
			for sx3: float in [-1.0, 1.0]:
				mb.add_box(Vector3(sx3 * wn * 0.8 - 0.14, c + 0.05, fz - 0.015), Vector3(sx3 * wn * 0.8 + 0.14, c + 0.22, fz + 0.03))
				if kind == "race":
					for k in 2:
						var y := c + 0.12 + 0.13 * k
						var x := sx3 * fr.hw(0.05 + 0.02 * k)
						mb.add_box_t(Transform3D(Basis(Vector3(1, 0, 0), 0.22), Vector3(x + sx3 * 0.05, y, _z(0.05 + 0.02 * k, fr.L))), Vector3(0.16, 0.015, 0.24))
					mb.add_box(Vector3(sx3 * wn * 1.05 - 0.012, c - 0.05, fz - 0.16), Vector3(sx3 * wn * 1.05 + 0.012, c + 0.08, fz + 0.2), true)
		"bar":
			VehicleCatalog._part(mb, 2)
			for y2: float in [c + 0.2, c + 0.38, c + 0.52]:
				_beam(mb, Vector3(-wn * 0.55, y2, fz - 0.14), Vector3(wn * 0.55, y2, fz - 0.14), 0.05, 0.05)
			for sx4: float in [-0.55, 0.55]:
				_beam(mb, Vector3(sx4 * wn, c + 0.02, fz - 0.1), Vector3(sx4 * wn, c + 0.54, fz - 0.14), 0.05, 0.05)
		"ducts":
			for sx5: float in [-1.0, 1.0]:
				VehicleCatalog._part(mb, 0, true)
				VehicleCatalog._disc(mb, sx5 * wn * 0.7, c + 0.16, fz - 0.04, 0.14, 0.05)
				VehicleCatalog._part(mb, 1)
				VehicleCatalog._disc(mb, sx5 * wn * 0.7, c + 0.16, fz - 0.045, 0.115, 0.05)
			mb.add_box(Vector3(-wn, c - 0.03, fz - 0.09), Vector3(wn, c - 0.01, fz + 0.2), true)

static func _hood(mb: MeshBuilder, fr: Frame, d: Dictionary, pr: Dictionary) -> void:
	var fh := clampf(0.5 - float(pr["hood_x"]) / fr.L, 0.18, 0.5)
	var crown := 0.014 * fr.W
	var at := func(x: float, f: float, up: float) -> Vector3: return Vector3(x, fr.y(f) + crown + up, _z(f, fr.L))
	var kind := String(d["hood"])
	if kind in ["scoop", "race"]:
		VehicleCatalog._part(mb, 0, String(d["stripe"]) in ["single", "double"])
		var f0 := lerpf(0.07, fh, 0.35); var f1 := lerpf(0.07, fh, 0.85)
		var w := fr.W * 0.13
		for sx: float in [-1.0, 1.0]:
			mb.add_quad(at.call(sx * w, f0, 0.0), at.call(sx * w, f0, 0.085), at.call(sx * w * 0.8, f1, 0.02), at.call(sx * w, f1, -0.01), Vector3(sx, 0.2, 0).normalized())
		mb.add_quad(at.call(-w, f0, 0.085), at.call(w, f0, 0.085), at.call(w * 0.8, f1, 0.02), at.call(-w * 0.8, f1, 0.02), Vector3(0, 1, 0.1).normalized())
		VehicleCatalog._part(mb, 1)
		mb.add_quad(at.call(-w * 0.94, f0, 0.005) - Vector3(0, 0, 0.004), at.call(w * 0.94, f0, 0.005) - Vector3(0, 0, 0.004), at.call(w * 0.94, f0, 0.078) - Vector3(0, 0, 0.004), at.call(-w * 0.94, f0, 0.078) - Vector3(0, 0, 0.004), Vector3(0, 0, -1))
	if kind in ["vents", "race"]:
		VehicleCatalog._part(mb, 1)
		for sx2: float in [-1.0, 1.0]:
			for k in 4:
				var f := lerpf(0.08, fh, 0.4 + 0.12 * k)
				var p: Vector3 = at.call(sx2 * fr.W * 0.23, f, 0.006)
				mb.add_box_t(Transform3D(Basis(Vector3.RIGHT, 0.35), p), Vector3(fr.W * 0.13, 0.014, 0.05))
	if kind == "ribs":
		VehicleCatalog._part(mb, 0)
		for sx3: float in [-1.0, 1.0]:
			_beam(mb, at.call(sx3 * fr.W * 0.12, 0.075, 0.0), at.call(sx3 * fr.W * 0.2, fh - 0.02, 0.004), 0.035, 0.03)
	if kind == "power":
		VehicleCatalog._part(mb, 0, String(d["stripe"]) in ["single"])
		var g0 := 0.08; var g1 := fh - 0.015
		var w2 := fr.W * 0.17
		var n := 5
		for i in n:
			var a0 := lerpf(g0, g1, float(i) / n); var a1 := lerpf(g0, g1, float(i + 1) / n)
			var u0 := 0.05 * sin(PI * lerpf(0.05, 0.75, float(i) / n)); var u1 := 0.05 * sin(PI * lerpf(0.05, 0.75, float(i + 1) / n))
			mb.add_quad(at.call(-w2 * 0.7, a0, u0), at.call(w2 * 0.7, a0, u0), at.call(w2 * 0.7, a1, u1), at.call(-w2 * 0.7, a1, u1), Vector3.UP)
			for sx4: float in [-1.0, 1.0]:
				mb.add_quad(at.call(sx4 * w2 * 0.7, a0, u0), at.call(sx4 * w2 * 0.7, a1, u1), at.call(sx4 * w2, a1, -0.01), at.call(sx4 * w2, a0, -0.01), Vector3(sx4 * 0.5, 0.9, 0).normalized())
	if String(d["body"]) in ["mid", "wedge", "hyper", "proto"]:
		# engine cover with slats behind the cabin
		VehicleCatalog._part(mb, 1)
		var r0 := clampf(0.5 - float(pr["rr_x"]) / fr.L + 0.13, 0.6, 0.8)
		for k2 in 5:
			var f2 := r0 + 0.028 * k2
			mb.add_box_t(Transform3D(Basis(Vector3.RIGHT, -0.3), at.call(0.0, f2, 0.012)), Vector3(fr.W * 0.42, 0.016, 0.07))

static func _sides(mb: MeshBuilder, fr: Frame, d: Dictionary, pr: Dictionary, body: String) -> void:
	var c := fr.c
	var z0 := _z(fr.axles[0], fr.L) + fr.wr * 1.25
	var z1 := _z(fr.axles[1], fr.L) - fr.wr * 1.25
	var w := fr.hw(0.5)
	for sd: float in [-1.0, 1.0]:
		var bx := func(x0: float, x1: float, y0: float, y1: float, a: float, b: float) -> void:
			mb.add_box(Vector3(minf(sd * x0, sd * x1), y0, a), Vector3(maxf(sd * x0, sd * x1), y1, b), true)
		VehicleCatalog._part(mb, 1)
		bx.call(w * 0.9, w * 0.965, c - 0.02, c + 0.05, z0, z1)
		match String(d["skirts"]):
			"sport":
				bx.call(w * 0.9, w + 0.05, c - 0.045, c - 0.02, z0 - 0.04, z1 + 0.04)
				VehicleCatalog._part(mb, 0, String(d["stripe"]) == "lower")
				bx.call(w * 0.9, w * 0.952, c - 0.02, c + 0.02, z0, z1)
			"steps":
				VehicleCatalog._part(mb, 2)
				bx.call(w * 0.9, w + 0.09, c - 0.05, c - 0.01, z0 + 0.05, z1 - 0.05)
		if body in ["mid", "wedge", "hyper", "proto"]:
			VehicleCatalog._part(mb, 1)
			var zi := _z(0.6, fr.L)
			var yb := float(pr["belt"])
			mb.add_quad(Vector3(sd * (fr.hw(0.6) + 0.012), c + 0.16, zi - 0.1), Vector3(sd * (fr.hw(0.64) + 0.012), c + 0.13, zi + 0.2), Vector3(sd * (fr.hw(0.64) + 0.01), yb - 0.07, zi + 0.26), Vector3(sd * (fr.hw(0.6) + 0.01), yb - 0.14, zi + 0.02), Vector3(sd, 0, 0))
		if String(d["fenders"]) == "gt":
			VehicleCatalog._part(mb, 1)
			for k in 4:
				var f: float = fr.axles[0] - 0.045 + 0.03 * k
				var v: Vector2 = fr.section(f)[3]
				mb.add_box_t(Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(sd * v.x * 0.95, v.y + 0.012, _z(f, fr.L))), Vector3(0.16, 0.012, 0.055))
		if String(d["exhaust"]) == "side":
			VehicleCatalog._part(mb, 2)
			for k2 in 2:
				_beam(mb, Vector3(sd * (w + 0.02), c + 0.0, z1 - 0.75 + 0.06 * k2), Vector3(sd * (w + 0.05), c - 0.0, z1 - 0.1), 0.07, 0.07)

static func _rear(mb: MeshBuilder, fr: Frame, d: Dictionary, pr: Dictionary) -> void:
	var c := fr.c
	var rz := fr.L * 0.5
	var wn := fr.hw(1.0)
	VehicleCatalog._part(mb, 1)
	mb.add_box(Vector3(-wn * 0.98, c - 0.01, rz - 0.2), Vector3(wn * 0.98, c + 0.08, rz + 0.03), true)
	match String(d["rbump"]):
		"sport":
			for sx: float in [-1.0, 1.0]:
				mb.add_box(Vector3(sx * wn * 0.82 - 0.08, c + 0.1, rz - 0.02), Vector3(sx * wn * 0.82 + 0.08, c + 0.26, rz + 0.012))
		"diffuser":
			mb.add_quad(Vector3(-wn * 0.8, c - 0.02, rz - 0.5), Vector3(wn * 0.8, c - 0.02, rz - 0.5), Vector3(wn * 0.8, c + 0.13, rz + 0.07), Vector3(-wn * 0.8, c + 0.13, rz + 0.07), Vector3(0, -1, 0.3).normalized())
			mb.add_box(Vector3(-wn * 0.8, c + 0.1, rz - 0.05), Vector3(wn * 0.8, c + 0.15, rz + 0.06), true)
			for k in 6:
				var x := lerpf(-wn * 0.7, wn * 0.7, k / 5.0)
				mb.add_box(Vector3(x - 0.012, c - 0.06, rz - 0.4), Vector3(x + 0.012, c + 0.12, rz + 0.08), true)
		"offroad":
			VehicleCatalog._part(mb, 2)
			mb.add_box(Vector3(-wn * 0.5, c - 0.04, rz - 0.1), Vector3(wn * 0.5, c + 0.04, rz + 0.06), true)
			for sx2: float in [-0.6, 0.6]:
				mb.add_box(Vector3(sx2 * wn - 0.03, c + 0.02, rz), Vector3(sx2 * wn + 0.03, c + 0.1, rz + 0.1), true)
	if String(d["exhaust"]) == "twin":
		VehicleCatalog._part(mb, 2)
		for sx3: float in [-0.62, 0.62]:
			mb.add_cylinder(Vector3(sx3 * wn, c + 0.06, rz - 0.1), Vector3(sx3 * wn, c + 0.06, rz + 0.07), 0.05, 0.05, 10, true)
			VehicleCatalog._part(mb, 1)
			mb.add_cylinder(Vector3(sx3 * wn, c + 0.06, rz + 0.05), Vector3(sx3 * wn, c + 0.06, rz + 0.074), 0.036, 0.036, 10, true)
			VehicleCatalog._part(mb, 2)
	# the bed of a pick-up
	if String(d["body"]) == "pickup":
		var y := float(pr["deck_y"]) + 0.03
		var b0 := _z(0.575, fr.L); var b1 := rz - 0.1
		VehicleCatalog._part(mb, 1)
		mb.add_box(Vector3(-wn * 0.8, y - 0.02, b0), Vector3(wn * 0.8, y + 0.015, b1))
		VehicleCatalog._part(mb, 0)
		for sx4: float in [-1.0, 1.0]:
			mb.add_box(Vector3(sx4 * wn * 0.86 - 0.07, y - 0.05, b0), Vector3(sx4 * wn * 0.86 + 0.07, y + 0.17, b1 + 0.06))
		mb.add_box(Vector3(-wn * 0.86, y - 0.05, b1), Vector3(wn * 0.86, y + 0.17, b1 + 0.07))

static func _wing(mb: MeshBuilder, fr: Frame, d: Dictionary, pr: Dictionary) -> void:
	var kind := String(d["wing"])
	var deck := float(pr["deck_y"])
	var rz := fr.L * 0.5
	var w := fr.W * 0.47
	var a := 0.12 + 0.35 * float((d["setup"] as Dictionary).get("wing", 0.5))
	match kind:
		"roof":
			VehicleCatalog._part(mb, 0, String(d["roof"]) == "second")
			var zr := _z(clampf(0.5 - float(pr["rr_x"]) / fr.L, 0.4, 0.96), fr.L)
			mb.add_box_t(Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, fr.H + 0.02, zr + 0.12)), Vector3(fr.W * 0.66, 0.035, 0.34))
		"gt", "swan", "fin":
			var y := deck + (0.42 if kind != "swan" else 0.46)
			var z := rz - 0.18
			VehicleCatalog._part(mb, 1)
			mb.add_box_t(Transform3D(Basis(Vector3.RIGHT, a * 0.6), Vector3(0, y, z)), Vector3(w * 2.0, 0.03, 0.34))
			if kind != "fin":
				mb.add_box_t(Transform3D(Basis(Vector3.RIGHT, a * 1.5), Vector3(0, y + 0.1, z + 0.17)), Vector3(w * 2.0, 0.022, 0.16))
			VehicleCatalog._part(mb, 0, true)
			for sx: float in [-1.0, 1.0]:
				mb.add_box(Vector3(sx * w - 0.012, y - 0.13, z - 0.22), Vector3(sx * w + 0.012, y + 0.17, z + 0.27), true)
			VehicleCatalog._part(mb, 1)
			if kind == "swan":
				for sx2: float in [-0.42, 0.42]:
					_beam(mb, Vector3(sx2 * w, deck - 0.02, z - 0.34), Vector3(sx2 * w, y + 0.15, z - 0.16), 0.02, 0.09)
					_beam(mb, Vector3(sx2 * w, y + 0.15, z - 0.16), Vector3(sx2 * w, y + 0.02, z + 0.02), 0.02, 0.08)
			elif kind == "gt":
				for sx3: float in [-0.45, 0.45]:
					_beam(mb, Vector3(sx3 * w, deck - 0.03, z - 0.1), Vector3(sx3 * w, y, z), 0.025, 0.12)
			else:
				VehicleCatalog._part(mb, 0)
				var zf := _z(clampf(0.5 - float(pr["rr_x"]) / fr.L, 0.4, 0.8), fr.L)
				mb.add_quad(Vector3(0.012, fr.H - 0.05, zf), Vector3(0.012, fr.H - 0.02, zf + 0.3), Vector3(0.012, y + 0.02, z), Vector3(0.012, deck, z), Vector3.RIGHT)
				mb.add_quad(Vector3(-0.012, fr.H - 0.05, zf), Vector3(-0.012, fr.H - 0.02, zf + 0.3), Vector3(-0.012, y + 0.02, z), Vector3(-0.012, deck, z), Vector3.LEFT)

# ------------------------------------------------------------------ salon
static func _salon(mb: MeshBuilder, fr: Frame, d: Dictionary, pr: Dictionary, o: Dictionary, seat: Vector3, seats: int) -> void:
	var sc := Color(String(d["seatc"]))
	var tc := Color(String(d["trimc"]))
	var ins: Color = {"plastic": Color(0.16, 0.16, 0.17), "metal": Color(0.68, 0.7, 0.72), "wood": Color(0.36, 0.2, 0.1), "carbon": Color(0.09, 0.09, 0.1)}[String(d["trim"])]
	var fl := fr.c + 0.03
	var belt := float(pr["belt"])
	var bw := float(o["gb0"]) - 0.04
	var z0 := _z(float(o["fa"]), fr.L) + 0.1
	var z1 := _z(float(o["rr"]), fr.L) + 0.12
	if bool(o["open"]):
		z1 = _z(float(o["rr"]), fr.L)
	# floor and side panels (hide the empty body)
	mb.col = tc.darkened(0.45)
	mb.add_quad(Vector3(-bw, fl, z0), Vector3(bw, fl, z0), Vector3(bw, fl, z1), Vector3(-bw, fl, z1), Vector3.UP)
	mb.col = tc
	for sd: float in [-1.0, 1.0]:
		mb.add_quad(Vector3(sd * bw, fl, z0), Vector3(sd * bw, fl, z1), Vector3(sd * bw, belt - 0.02, z1), Vector3(sd * bw, belt - 0.02, z0), Vector3(-sd, 0, 0))
		mb.col = ins
		mb.add_box(Vector3(sd * (bw - 0.015) - 0.012, belt - 0.16, z0 + 0.25), Vector3(sd * (bw - 0.015) + 0.012, belt - 0.11, z1 - 0.2))
		mb.col = tc
	mb.add_quad(Vector3(-bw, fl, z1), Vector3(bw, fl, z1), Vector3(bw, belt, z1), Vector3(-bw, belt, z1), Vector3(0, 0, -1))
	# dashboard: below the line of sight
	var eye := seat.y + clampf(fr.H + 0.0 - 0.22 - seat.y, 0.5, 1.15)
	var dy := minf(belt - 0.02, eye - 0.2)
	var dz := seat.z - 0.62
	mb.add_box(Vector3(-bw, dy - 0.24, dz - 0.32), Vector3(bw, dy - 0.03, dz), true)
	# (its top runs on to the foot of the windscreen)
	var zw := _z(float(o["fa"]), fr.L) - 0.02
	mb.add_quad(Vector3(-bw, dy - 0.03, dz), Vector3(bw, dy - 0.03, dz), Vector3(bw, dy, minf(dz - 0.2, zw)), Vector3(-bw, dy, minf(dz - 0.2, zw)), Vector3(0, 1, 0.1).normalized())
	if zw > dz - 0.2:
		mb.add_quad(Vector3(-bw, dy, dz - 0.2), Vector3(bw, dy, dz - 0.2), Vector3(bw, dy, zw), Vector3(-bw, dy, zw), Vector3.UP)
	mb.col = ins
	mb.add_box(Vector3(-bw + 0.02, dy - 0.12, dz), Vector3(bw - 0.02, dy - 0.08, dz + 0.012))
	# instruments and screen
	mb.col = Color(0.02, 0.02, 0.03)
	mb.add_box(Vector3(seat.x - 0.17, dy - 0.04, dz - 0.06), Vector3(seat.x + 0.17, dy + 0.045, dz + 0.02))
	mb.add_box(Vector3(-0.13, dy - 0.2, dz - 0.02), Vector3(0.13, dy - 0.02, dz + 0.022))
	mb.col = Color(0.3, 0.85, 1.0)
	for gx: float in [-0.09, 0.09]:
		mb.add_cylinder(Vector3(seat.x + gx, dy + 0.002, dz + 0.02), Vector3(seat.x + gx, dy + 0.002, dz + 0.024), 0.034, 0.034, 10, true)
	mb.col = Color(0.16, 0.3, 0.45)
	mb.add_box(Vector3(-0.115, dy - 0.18, dz + 0.02), Vector3(0.115, dy - 0.04, dz + 0.026))
	# steering wheel
	var hub := Vector3(seat.x, dy - 0.06, dz + 0.16)
	var tilt := Basis(Vector3.RIGHT, -0.42)
	mb.col = Color(0.05, 0.05, 0.055)
	for k in 12:
		var a0 := TAU * k / 12.0; var a1 := TAU * (k + 1) / 12.0
		_beam(mb, hub + tilt * Vector3(sin(a0) * 0.18, cos(a0) * 0.18, 0), hub + tilt * Vector3(sin(a1) * 0.18, cos(a1) * 0.18, 0), 0.028, 0.028)
	mb.col = ins
	for a2: float in [PI * 0.5, PI, PI * 1.5]:
		_beam(mb, hub, hub + tilt * Vector3(sin(a2) * 0.17, cos(a2) * 0.17, 0), 0.03, 0.015)
	mb.col = Color(String((AutoBrand.brand().get("logo", {}) as Dictionary).get("c1", "c0c0c0")))
	mb.add_box_t(Transform3D(tilt, hub), Vector3(0.09, 0.09, 0.03))
	# middle console with the gear lever
	mb.col = tc.darkened(0.15)
	mb.add_box(Vector3(-0.09, fl, dz), Vector3(0.09, fl + 0.24, seat.z + 0.35))
	mb.col = ins
	mb.add_box(Vector3(-0.07, fl + 0.24, dz + 0.05), Vector3(0.07, fl + 0.25, seat.z + 0.1))
	mb.add_box(Vector3(-0.015, fl + 0.25, dz + 0.22), Vector3(0.015, fl + 0.36, dz + 0.25))
	mb.col = Color(0.05, 0.05, 0.05)
	mb.add_sphere(Vector3(0, fl + 0.38, dz + 0.235), Vector3(0.028, 0.028, 0.028), 8, 5)
	# seats
	var race := String(d["seat"]) == "race"
	var room := clampf((fr.H - 0.1 - fl) / 0.98, 0.6, 1.0) if not bool(o["open"]) else 0.8
	for sx: float in [-1.0, 1.0]:
		_seat(mb, Vector3(absf(seat.x) * sx, fl, seat.z), sc, race, room)
	if seats > 2 and z1 - seat.z > 0.95:
		var rz := seat.z + 0.85
		mb.col = sc
		mb.add_box(Vector3(-bw + 0.05, fl, rz - 0.3), Vector3(bw - 0.05, fl + 0.24, rz + 0.12))
		mb.add_box_t(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, fl + 0.45, rz + 0.17)), Vector3(bw * 2.0 - 0.1, 0.55, 0.12))
	if race or String(d["doors"]) == "race":
		# roll cage
		mb.col = Color(0.75, 0.76, 0.78)
		var top := fr.H - 0.07
		var gx2 := float(o["gt"]) - 0.06
		for sx2: float in [-1.0, 1.0]:
			_beam(mb, Vector3(sx2 * (bw - 0.06), fl, seat.z + 0.38), Vector3(sx2 * gx2, top, seat.z + 0.32), 0.04, 0.04)
		_beam(mb, Vector3(-gx2, top, seat.z + 0.32), Vector3(gx2, top, seat.z + 0.32), 0.04, 0.04)
		_beam(mb, Vector3(-(bw - 0.06), fl, seat.z + 0.39), Vector3(gx2, top, seat.z + 0.33), 0.035, 0.035)

static func _seat(mb: MeshBuilder, p: Vector3, col: Color, race: bool, k := 1.0) -> void:
	mb.col = col
	mb.add_box(p + Vector3(-0.23, 0, -0.26), p + Vector3(0.23, 0.17, 0.2))
	var back := Basis(Vector3.RIGHT, 0.22 + (1.0 - k) * 0.5)
	var t := Transform3D(back, p + Vector3(0, 0.12 + 0.3 * k, 0.27 + (1.0 - k) * 0.2))
	mb.add_box_t(t, Vector3(0.44, 0.62 * k, 0.11))
	mb.col = col.darkened(0.25) if not race else Color(0.85, 0.1, 0.12)
	for sx: float in [-1.0, 1.0]:
		mb.add_box_t(t * Transform3D(Basis(), Vector3(sx * 0.21, -0.02, -0.07)), Vector3(0.05, (0.5 if not race else 0.62) * k, 0.1))
		mb.add_box(p + Vector3(sx * 0.21 - 0.03, 0.12, -0.24), p + Vector3(sx * 0.21 + 0.03, 0.22, 0.18))
	mb.col = col
	mb.add_box_t(t * Transform3D(Basis(), Vector3(0, 0.31 * k + 0.08, 0)), Vector3(0.26 if not race else 0.34, 0.16, 0.09))

## the car as an exhibit (no physics): showrooms, the constructor, the assembly line, collections
static func statue(s: Dictionary, c1: Color, c2: Color, u := {}) -> Node3D:
	var root := Node3D.new()
	var data: Dictionary = VehicleCatalog.build(String(s["own"])) if String(s.get("own", "")) != "" and VehicleCatalog.all().has(String(s["own"])) and VehicleCatalog.spec(String(s["own"])) == s else build(s)
	var body := MeshInstance3D.new()
	body.mesh = data["body"]
	body.set_instance_shader_parameter("paint1", c1)
	body.set_instance_shader_parameter("paint2", c2)
	body.set_instance_shader_parameter("dirt", 0.0)
	body.set_instance_shader_parameter("metallic_paint", {"gloss": 0.05, "metallic": 0.45, "matte": -1.0, "chrome": 1.0}[String(s["design"]["finish"])])
	root.add_child(body)
	decorate(body, s, data)
	var tint := int(s.get("tint", 0))
	if tint > 0:
		body.set_surface_override_material(1, VehicleCatalog.glass_mat_tint(tint))
	var wm := wheel_of(s, RaceSetup.of(s, u))
	for w in data["wheels"]:
		var mi := MeshInstance3D.new()
		mi.mesh = wm
		mi.position = Vector3(w["pos"].x, float(w["r"]), w["pos"].z)
		mi.set_instance_shader_parameter("rim_col", Color(String(u.get("rims", s["design"]["rimc"]) if String(u.get("rims", "")) != "" else s["design"]["rimc"])))
		root.add_child(mi)
	root.set_meta("body", body)
	return root

# ------------------------------------------------------------------ wheels
## part 6 of the paint shader: a free colour (hue in b, saturation in a)
static func _free(mb: MeshBuilder, col: Color) -> void:
	mb.col = Color(0.6, 0, col.h, col.s)

static var _wheels := {}

## the wheel with the tyres the car has on now
static func wheel_of(s: Dictionary, su: Dictionary) -> ArrayMesh:
	var d: Dictionary = s["design"]
	var key := "%s|%s|%d|%d|%.3f|%s|%s" % [d["rim"], su["tyre"], int(d["rimd"]), int(float(su["width"])), float(s["wr"]), d["brakes"], d["rimm"]]
	if not _wheels.has(key):
		var q := d.duplicate()
		q["tyres"] = su["tyre"]
		_wheels[key] = wheel(q, float(s["wr"]), float(su["width"]) * 0.001)
	return _wheels[key]

static func wheel(d: Dictionary, r: float, w: float) -> ArrayMesh:
	var mb := MeshBuilder.new()
	var rr := clampf(int(d["rimd"]) * 0.0127 + 0.008, r * 0.5, r - 0.035)
	var hw := w * 0.5
	var ty: Dictionary = Tyres.DATA[String(d["tyres"])]
	var segs := 22
	VehicleCatalog._part(mb, 3)
	mb.add_cylinder(Vector3(-hw, 0, 0), Vector3(hw, 0, 0), r, r, segs, false)
	if String(d["tyres"]) in ["offroad", "snow", "winter", "wsport"]:
		for k in 16:
			var a := TAU * k / 16.0
			mb.add_box_t(Transform3D(Basis(Vector3.RIGHT, -a), Vector3(0, cos(a), sin(a)) * r), Vector3(w * 0.96, 0.022, r * 0.16))
	var kind := String(d["rim"])
	for sx: float in [1.0, -1.0]:
		var ring := func(r0: float, r1: float, x0: float, x1: float) -> void:
			for k in segs:
				var a0 := TAU * k / segs
				var a1 := TAU * (k + 1) / segs
				var d0 := Vector3(0, cos(a0), sin(a0)); var d1 := Vector3(0, cos(a1), sin(a1))
				mb.add_quad(d0 * r0 + Vector3(sx * x0, 0, 0), d1 * r0 + Vector3(sx * x0, 0, 0), d1 * r1 + Vector3(sx * x1, 0, 0), d0 * r1 + Vector3(sx * x1, 0, 0), Vector3(sx, 0, 0) + (d0 * (x0 - x1) * 3.0))
		VehicleCatalog._part(mb, 3)
		ring.call(rr, r, hw + 0.006, hw)
		if String(ty["mark"]) != "":
			_free(mb, Color(String(ty["mark"])))
			ring.call(lerpf(rr, r, 0.42), lerpf(rr, r, 0.62), hw + 0.009, hw + 0.008)
		VehicleCatalog._part(mb, 4)
		var deep := 0.05 if kind != "deep" else minf(0.11, hw)
		ring.call(rr * 0.93, rr, hw + 0.004, hw + 0.01)
		ring.call(rr * 0.9, rr * 0.93, hw - deep, hw + 0.004)
		# brake disc behind the spokes
		VehicleCatalog._part(mb, 2)
		mb.add_cylinder(Vector3(sx * (hw - deep - 0.05), 0, 0), Vector3(sx * (hw - deep - 0.035), 0, 0), rr * 0.72, rr * 0.72, 16, true)
		_free(mb, Color(0.9, 0.1, 0.1) if String(d["brakes"]) in ["sport", "carbon"] else Color(1, 1, 1))
		mb.add_box(Vector3(sx * (hw - deep - 0.03) - 0.025, rr * 0.35, rr * 0.25), Vector3(sx * (hw - deep - 0.03) + 0.025, rr * 0.75, rr * 0.55), true)
		VehicleCatalog._part(mb, 4)
		var x := hw - deep * 0.55
		var spoke := func(a: float, w0: float, w1: float, r0: float, r1: float, twist: float) -> void:
			var e := Vector3(0, cos(a), sin(a)); var e2 := Vector3(0, cos(a + twist), sin(a + twist))
			var n0 := Vector3(0, -sin(a), cos(a)) * w0 * 0.5; var n1 := Vector3(0, -sin(a + twist), cos(a + twist)) * w1 * 0.5
			var X0 := Vector3(sx * (x + 0.02), 0, 0); var X1 := Vector3(sx * (hw - 0.004), 0, 0)
			mb.add_quad(e * r0 - n0 + X0, e * r0 + n0 + X0, e2 * r1 + n1 + X1, e2 * r1 - n1 + X1, Vector3(sx, 0, 0))
			for q: float in [-1.0, 1.0]:
				mb.add_quad(e * r0 + n0 * q + X0, e2 * r1 + n1 * q + X1, e2 * r1 + n1 * q + X1 - Vector3(sx * 0.03, 0, 0), e * r0 + n0 * q + X0 - Vector3(sx * 0.03, 0, 0), n0.normalized() * q)
		var ro := rr * 0.92
		match kind:
			"five":
				for k in 5: spoke.call(TAU * k / 5.0, 0.085, 0.06, 0.03, ro, 0.0)
			"multi":
				for k in 12: spoke.call(TAU * k / 12.0, 0.03, 0.028, 0.03, ro, 0.0)
			"split":
				for k in 5:
					spoke.call(TAU * k / 5.0 - 0.1, 0.035, 0.03, 0.04, ro, -0.07)
					spoke.call(TAU * k / 5.0 + 0.1, 0.035, 0.03, 0.04, ro, 0.07)
			"mesh":
				for k in 10:
					spoke.call(TAU * k / 10.0, 0.022, 0.02, 0.04, ro, 0.3)
					spoke.call(TAU * k / 10.0, 0.022, 0.02, 0.04, ro, -0.3)
			"turbine":
				for k in 14: spoke.call(TAU * k / 14.0, 0.02, 0.045, 0.04, ro, 0.42)
			"star":
				for k in 6: spoke.call(TAU * k / 6.0, 0.13, 0.02, 0.02, ro, 0.0)
			"deep":
				for k in 6: spoke.call(TAU * k / 6.0, 0.06, 0.05, 0.03, rr * 0.86, 0.0)
			"race":
				for k in 7:
					spoke.call(TAU * k / 7.0 - 0.06, 0.025, 0.022, 0.05, ro, -0.12)
					spoke.call(TAU * k / 7.0 + 0.06, 0.025, 0.022, 0.05, ro, 0.12)
			"aero":
				ring.call(0.03, rr * 0.8, hw - 0.012, hw - 0.004)
				for k in 5: spoke.call(TAU * k / 5.0, 0.09, 0.09, rr * 0.7, ro, 0.0)
			"steel":
				ring.call(0.03, rr * 0.6, hw - 0.03, hw - 0.045)
				for k in 10: spoke.call(TAU * k / 10.0, 0.06, 0.05, rr * 0.55, ro, 0.0)
			_:
				ring.call(0.03, ro, hw - 0.03, hw - 0.006)
		# hub: one big nut on racing rims
		if kind == "race":
			_free(mb, Color(0.95, 0.12, 0.1))
			mb.add_cylinder(Vector3(sx * x, 0, 0), Vector3(sx * (hw + 0.012), 0, 0), 0.035, 0.03, 6, true)
		else:
			mb.add_cylinder(Vector3(sx * x, 0, 0), Vector3(sx * (x + 0.03), 0, 0), 0.05, 0.045, 10, true)
	return mb.commit(null, VehicleCatalog.paint_mat())

# ------------------------------------------------------------------ on the finished vehicle
## badge, lettering, start number, sticker, salon: hung on the body, seen from near
static func decorate(body: Node3D, s: Dictionary, data: Dictionary) -> void:
	var d: Dictionary = s["design"]
	var sm := MeshInstance3D.new()
	sm.mesh = data["salon"]
	sm.visibility_range_end = 36.0
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sm.name = "Salon"
	body.add_child(sm)
	var logo: Dictionary = AutoBrand.brand().get("logo", {})
	var put := func(n: Node3D, p: Vector3, yaw: float, pitch := 0.0) -> void:
		n.position = p
		n.rotation = Vector3(pitch, yaw, 0)
		for ch in ([n] if n is GeometryInstance3D else n.get_children()):
			(ch as GeometryInstance3D).visibility_range_end = 45.0
		body.add_child(n)
	if int(d["emblem"]) > 0 and not logo.is_empty():
		put.call(BrandLogo.badge(logo, 0.065), data["nose"], PI)
		put.call(BrandLogo.badge(logo, 0.055), data["tail"], 0.0)
	if int(d["script"]) > 0:
		var t: Vector3 = data["tail"]
		put.call(BrandLogo.label3d(String(s["brand"]).to_upper(), 0.055, Color(0.85, 0.86, 0.88)), t + Vector3(-float(s["wid"]) * 0.24, -0.09, 0.0), 0.0)
		put.call(BrandLogo.label3d(String(s["model"]), 0.05, Color(0.85, 0.86, 0.88)), t + Vector3(float(s["wid"]) * 0.24, -0.09, 0.0), 0.0)
	var door: Vector3 = data["door"]
	var num := String(d["number"])
	if num != "":
		for sd: float in [-1.0, 1.0]:
			var p := Vector3(sd * (door.x + 0.004), door.y, door.z)
			var plate := MeshInstance3D.new()
			var mb := MeshBuilder.new()
			mb.col = Color(String(d["numc"]))
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 0, 0.004), 0.2, 0.2, 20, true)
			plate.mesh = mb.commit(null, Mats.get_mat("vcolor"))
			put.call(plate, p, sd * PI * 0.5)
			put.call(BrandLogo.label3d(num, 0.24, Color.BLACK if Color(String(d["numc"])).get_luminance() > 0.4 else Color.WHITE), p + Vector3(sd * 0.012, 0, 0), sd * PI * 0.5)
		put.call(BrandLogo.label3d(num, 0.34, Color(String(d["numc"]))), data["hood"], PI, -PI * 0.5 + 0.12)
	if String(d["sticker"]) != "":
		for sd2: float in [-1.0, 1.0]:
			var lb := BrandLogo.label3d(String(d["sticker"]), 0.1, s["paint2"] if s.has("paint2") else Color(String(d["c2"])))
			put.call(lb, Vector3(sd2 * (door.x + 0.008), float(s["wr"]) * 0.72 + 0.12, door.z), sd2 * PI * 0.5)
