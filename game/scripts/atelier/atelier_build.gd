class_name AtelierBuild
extends RefCounted
## Bodies the design studio adds to the catalogue: aeroplanes and boats of any size; the sign of the make on everything.

static func _p(mb: MeshBuilder, part: int, second := false) -> void:
	VehicleCatalog._part(mb, part, second)

# ------------------------------------------------------------------ aeroplanes
static func plane(s: Dictionary) -> Dictionary:
	var L := float(s["len"])
	var W := float(s["wid"])
	var r := float(s["r"])
	var wing := String(s["wing"])
	var eng := int(s["engs"])
	var y := 1.05 + r * 0.75
	var nose := -L * 0.46
	var end := L * 0.52
	var mb := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	_p(mb, 0)
	mb.add_cylinder(Vector3(0, y, nose + r), Vector3(0, y, L * 0.14), r, r, 14)
	mb.add_cylinder(Vector3(0, y, L * 0.14), Vector3(0, y + r * 0.45, end), r, r * 0.22, 14)
	mb.add_sphere(Vector3(0, y - (r * 0.12 if eng == 0 else 0.0), nose + r), Vector3(r, r * (0.9 if eng == 0 else 1.0), r * (1.7 if eng != 1 else 1.0)), 14, 8)
	_p(mb, 0, true)
	mb.add_box(Vector3(-r * 1.01, y - r * 0.2, -L * 0.2), Vector3(r * 1.01, y - r * 0.04, L * 0.12))          # a line along the body
	var wy := y + r * 0.85 if wing == "high" else y - r * 0.7
	var ch := L * (0.17 if wing != "swept" else 0.2)
	var z0 := -L * 0.12
	for sd: float in [-1.0, 1.0]:
		var tip := W * 0.5
		var back := ch * 1.25 if wing == "swept" else ch * 0.12
		_slab(mb, Vector3(sd * r * 0.3, wy, z0), Vector3(sd * tip, wy + (0.0 if wing == "high" else tip * 0.07), z0 + back), ch, ch * (0.35 if wing == "swept" else 0.72), 0.13)
		var ty := y + r * (2.3 if eng == 0 else 0.5)
		_slab(mb, Vector3(0, ty, end - ch * 0.7), Vector3(sd * W * 0.17, ty, end - ch * (0.35 if eng == 0 else 0.62)), ch * 0.55, ch * 0.36, 0.08)
	# fin
	var fb := y + r * 0.3
	var ft := y + r * (2.4 if eng == 0 else 2.2) + (0.35 if eng != 0 else 0.0)
	var f0 := end - ch * 1.0
	var pts := PackedVector2Array([Vector2(f0, fb), Vector2(end, fb), Vector2(end + ch * 0.12, ft), Vector2(end - ch * 0.42, ft)])
	for sx: float in [-0.06, 0.06]:
		var n := Vector3(signf(sx), 0, 0)
		mb.add_quad(Vector3(sx, pts[0].y, pts[0].x), Vector3(sx, pts[1].y, pts[1].x), Vector3(sx, pts[2].y, pts[2].x), Vector3(sx, pts[3].y, pts[3].x), n)
		mb.add_quad(Vector3(sx, pts[3].y, pts[3].x), Vector3(sx, pts[2].y, pts[2].x), Vector3(sx, pts[1].y, pts[1].x), Vector3(sx, pts[0].y, pts[0].x), n)
	# engines
	var props := []
	if eng == 2:
		for sd2: float in [-1.0, 1.0]:
			var c := Vector3(sd2 * W * 0.19, wy + 0.1, z0 - ch * 0.25)
			_p(mb, 0)
			mb.add_cylinder(c + Vector3(0, 0, -0.6), c + Vector3(0, 0, ch * 1.1), 0.34, 0.2, 12)
			mb.add_sphere(c + Vector3(0, 0, -0.6), Vector3(0.34, 0.34, 0.3), 10, 6)
			props.append(c + Vector3(0, 0, -0.95))
	elif eng == 0:
		for sd3: float in [-1.0, 1.0]:
			var c2 := Vector3(sd3 * (r + 0.55), y + r * 0.45, L * 0.2)
			_p(mb, 0, true)
			mb.add_cylinder(c2 + Vector3(0, 0, -0.9), c2 + Vector3(0, 0, 0.9), 0.44, 0.34, 14)
			_p(mb, 1)
			mb.add_cylinder(c2 + Vector3(0, 0, -0.93), c2 + Vector3(0, 0, -0.89), 0.37, 0.37, 14, true)
			mb.add_cylinder(c2 + Vector3(0, 0, 0.88), c2 + Vector3(0, 0, 0.94), 0.27, 0.27, 12, true)
			_p(mb, 0)
			mb.add_box(Vector3(minf(sd3 * r * 0.7, c2.x), c2.y - 0.06, c2.z - 0.45), Vector3(maxf(sd3 * r * 0.7, c2.x), c2.y + 0.06, c2.z + 0.45))
	else:
		props.append(Vector3(0, y, nose - 0.12))
	# gear
	var legs := MeshBuilder.new()
	_p(legs, 1)
	var gx := maxf(r + 0.35, 0.95)
	var gz := L * 0.02
	var nz := nose + r * 1.3
	for sd4: float in [-1.0, 1.0]:
		legs.add_cylinder(Vector3(sd4 * r * 0.6, y - r * 0.6, gz), Vector3(sd4 * gx, 0.4, gz), 0.05, 0.05, 6)
	legs.add_cylinder(Vector3(0, y - r * 0.6, nz), Vector3(0, 0.35, nz), 0.05, 0.05, 6)
	# glass
	if eng == 0 or eng == 2:
		glass.add_sphere(Vector3(0, y + r * 0.42, nose + r * 1.25), Vector3(r * 0.8, r * 0.55, r * 0.95), 12, 6)
		for i in int((L * 0.36) / 0.95):
			for sd5: float in [-1.0, 1.0]:
				var gp := Vector3(sd5 * r * 0.985, y + r * 0.22, nose + r * 2.9 + i * 0.95)
				glass.add_box(gp - Vector3(0.03, 0.15, 0.2), gp + Vector3(0.03, 0.17, 0.2))
	else:
		glass.add_sphere(Vector3(0, y + r * 0.8, -L * 0.13), Vector3(r * 0.8, r * 0.75, L * 0.13), 12, 6)
	lights.col = Color(0, 0, 0)
	for sd6: float in [-1.0, 1.0]:
		var lx := sd6 * W * 0.49
		var lz := z0 + (ch * 1.25 if wing == "swept" else ch * 0.12)
		lights.add_box(Vector3(lx - 0.08, wy + (0.0 if wing == "high" else W * 0.035) - 0.02, lz - 0.05), Vector3(lx + 0.08, wy + (0.0 if wing == "high" else W * 0.035) + 0.1, lz + 0.05))
	var mesh := mb.commit(null, VehicleCatalog.paint_mat())
	glass.commit(mesh, VehicleCatalog.glass_mat())
	lights.commit(mesh, VehicleCatalog.lights_mat())
	var wr := float(s["wr"])
	var res := {"body": mesh, "legs": legs.commit(null, VehicleCatalog.paint_mat()), "wheel": VehicleCatalog._wheel_mesh(wr, 0.16), "wheels": [{"pos": Vector3(-gx, 0.75, gz), "steer": false, "drive": false, "r": wr}, {"pos": Vector3(gx, 0.75, gz), "steer": false, "drive": false, "r": wr},
		{"pos": Vector3(0, 0.75, nz), "steer": true, "drive": false, "r": wr * 0.85}],
		"seat": Vector3(0, y - 0.35, -L * 0.15 if eng == 1 else nose + r * 1.7), "exit": Vector3(-r - 1.6, 0.3, -L * 0.2), "size": Vector3(2.0, 1.5, L), "center_y": y - 0.1, "lod": mesh, "head_y": y,
		"boxes": [[Vector3(r * 2.0, r * 2.0, L * 0.94), Vector3(0, y, 0.2)], [Vector3(W * 0.96, 0.2, ch), Vector3(0, wy + 0.05, z0 + ch * 0.5)]],
		"side": [Vector3(r + 0.01, y + r * 0.02, L * 0.2 if eng != 0 else L * 0.05), 0.36 if L < 9.0 else 0.5], "nose": Vector3(0, y + r * 1.0, ft), "fin": [Vector3(0.075, (fb + ft) * 0.5 + 0.15, end - ch * 0.3), ch * 0.2]}
	if not props.is_empty():
		var pm := MeshBuilder.new()
		_p(pm, 1)
		for a in 3:
			var d := Vector3(sin(a * TAU / 3.0), cos(a * TAU / 3.0), 0)
			var pr := 0.95 if eng == 1 else 0.85
			pm.add_cylinder(Vector3.ZERO, d * pr, 0.07, 0.03, 5)
		_p(pm, 2)
		pm.add_sphere(Vector3(0, 0, -0.05), Vector3(0.16, 0.16, 0.24), 8, 5)
		res["prop"] = pm.commit(null, VehicleCatalog.paint_mat())
		res["prop_pos"] = props[0]
		if props.size() > 1:
			res["more_props"] = props.slice(1)
	return res

## a wing half from the root to the tip: front edges a and b, depth da and db, thickness t
static func _slab(mb: MeshBuilder, a: Vector3, b: Vector3, da: float, db: float, t: float) -> void:
	var up := Vector3(0, t * 0.5, 0)
	var t2 := up * 0.5
	var a1 := a + Vector3(0, 0, da)
	var b1 := b + Vector3(0, 0, db)
	var flip := b.x < a.x
	var q := [[a + up, a1 + up, b1 + t2, b + t2, Vector3.UP], [a - up, b - t2, b1 - t2, a1 - up, Vector3.DOWN], [a + up, b + t2, b - t2, a - up, Vector3(0, 0, -1)], [a1 + up, a1 - up, b1 - t2, b1 + t2, Vector3(0, 0, 1)], [b + t2, b1 + t2, b1 - t2, b - t2, Vector3(-1 if flip else 1, 0, 0)]]
	for f: Array in q:
		if flip:
			mb.add_quad(f[3], f[2], f[1], f[0], f[4])
		else:
			mb.add_quad(f[0], f[1], f[2], f[3], f[4])

# ------------------------------------------------------------------ boats and yachts
static func boat(s: Dictionary) -> Dictionary:
	var L := float(s["len"])
	var W := float(s["wid"])
	var H := float(s["hgt"])
	var deck := String(s["deck"])
	var mb := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	var dy := H * 0.6
	_p(mb, 0)
	if deck == "cat":
		for sd: float in [-1.0, 1.0]:
			var n0 := mb.vcount()
			VehicleCatalog._hull(mb, L, W * 0.27, H)
			for i in range(n0, mb.vcount()):
				mb.verts[i] += Vector3(sd * W * 0.36, 0, 0)
		mb.add_box(Vector3(-W * 0.4, dy - 0.35, -L * 0.18), Vector3(W * 0.4, dy + 0.02, L * 0.42))
		_p(mb, 1)
		mb.add_box(Vector3(-W * 0.24, dy - 0.12, -L * 0.42), Vector3(W * 0.24, dy - 0.06, -L * 0.18))          # the net
	else:
		VehicleCatalog._hull(mb, L, W, H)
	_p(mb, 0, true)
	mb.add_box(Vector3(-W * 0.502, dy - H * 0.16, -L * 0.12), Vector3(W * 0.502, dy - H * 0.07, L * 0.5))
	var seat := Vector3(0, dy - 0.35, L * 0.12)
	var exit := Vector3(-W * 0.5 - 0.9, 0.8, 0)
	var side_y := dy - H * 0.3
	var hy := dy + 0.4
	match deck:
		"speed", "fish", "cabin":
			_p(mb, 5)
			mb.add_box(Vector3(-W * 0.42, dy, L * 0.02), Vector3(W * 0.42, dy + 0.03, L * 0.48))
			for sx: float in [-1.0, 1.0]:
				_p(mb, 0)
				mb.add_box(Vector3(sx * W * 0.46 - 0.06, dy, -L * 0.05), Vector3(sx * W * 0.46 + 0.06, dy + 0.42, L * 0.5))
			_p(mb, 5)
			mb.add_box(Vector3(-W * 0.4, dy, L * 0.36), Vector3(W * 0.4, dy + 0.42, L * 0.46))
			mb.add_box(Vector3(-0.35, dy, L * 0.12), Vector3(0.35, dy + 0.4, L * 0.17))
			mb.add_box(Vector3(-0.35, dy + 0.4, L * 0.165), Vector3(0.35, dy + 0.95, L * 0.18))
			_p(mb, 1)
			mb.add_box(Vector3(-W * 0.3, dy, -L * 0.04), Vector3(W * 0.3, dy + 0.75, 0.0))
			seat = Vector3(0, dy + 0.05, L * 0.11)
			if deck == "speed":
				_screen(glass, W * 0.42, dy + 0.3, -L * 0.08, 0.75, 0.7)
				_p(mb, 2)
				mb.add_box(Vector3(-W * 0.48, dy + 0.42, L * 0.3), Vector3(-W * 0.44, dy + 1.35, L * 0.33))
				mb.add_box(Vector3(W * 0.44, dy + 0.42, L * 0.3), Vector3(W * 0.48, dy + 1.35, L * 0.33))
				mb.add_box(Vector3(-W * 0.48, dy + 1.3, L * 0.29), Vector3(W * 0.48, dy + 1.38, L * 0.34))
			elif deck == "fish":
				_p(mb, 2)
				for c: Vector2 in [Vector2(-0.34, -0.06), Vector2(0.34, -0.06), Vector2(-0.34, 0.2), Vector2(0.34, 0.2)]:
					mb.add_cylinder(Vector3(c.x * W, dy, c.y * L), Vector3(c.x * W, dy + 2.05, c.y * L), 0.04, 0.04, 6)
				for rd in 4:
					mb.add_cylinder(Vector3((rd - 1.5) * W * 0.2, dy + 2.1, L * 0.2), Vector3((rd - 1.5) * W * 0.24, dy + 3.6, L * 0.34), 0.025, 0.01, 5)
				_p(mb, 0)
				mb.add_box(Vector3(-W * 0.4, dy + 2.05, -L * 0.1), Vector3(W * 0.4, dy + 2.13, L * 0.23))
				_screen(glass, W * 0.32, dy + 0.75, -L * 0.05, 1.2, 0.25)
			else:
				_p(mb, 0)
				mb.add_box(Vector3(-W * 0.36, dy, -L * 0.3), Vector3(W * 0.36, dy + 0.75, -L * 0.03))
				mb.add_box(Vector3(-W * 0.38, dy + 2.0, -L * 0.12), Vector3(W * 0.38, dy + 2.12, L * 0.2))
				for sx2: float in [-1.0, 1.0]:
					mb.add_box(Vector3(sx2 * W * 0.37 - 0.05, dy + 0.4, L * 0.15), Vector3(sx2 * W * 0.37 + 0.05, dy + 2.0, L * 0.2))
					glass.add_box(Vector3(sx2 * W * 0.365 - 0.02, dy + 0.75, -L * 0.08), Vector3(sx2 * W * 0.365 + 0.02, dy + 2.0, L * 0.15))
					glass.add_box(Vector3(sx2 * W * 0.362 - 0.02, dy + 0.25, -L * 0.25), Vector3(sx2 * W * 0.362 + 0.02, dy + 0.55, -L * 0.08))
				_screen(glass, W * 0.36, dy + 0.75, -L * 0.06, 1.25, 0.5)
		_:
			var decks := int(s["decks"])
			var hh := 2.35
			_p(mb, 5)
			mb.add_box(Vector3(-W * 0.44, dy, L * 0.02), Vector3(W * 0.44, dy + 0.04, L * 0.49))
			var y := dy
			for i in decks:
				var w2 := W * (0.41 - 0.05 * i) if deck != "cat" else W * 0.34
				var za := -L * (0.2 - 0.07 * i)
				var zb := L * (0.27 - 0.075 * i)
				var sl := 0.9 + H * 0.12          # the front leans back
				_p(mb, 0)
				_wedge(mb, w2, y, y + 0.75, za, zb, sl * 0.32)
				_wedge(mb, w2, y + 1.75, y + hh, za + sl * 0.75, zb, sl * 0.25)
				mb.add_box(Vector3(-w2 - 0.12, y + hh - 0.05, za + sl * 0.9), Vector3(w2 + 0.12, y + hh + 0.1, zb + L * 0.07))          # the roof reaches over the deck behind
				_wedge(glass, w2 - 0.03, y + 0.75, y + 1.75, za + sl * 0.32, zb, sl * 0.43)
				for px in int((zb - za) / 3.0):
					for sx3: float in [-1.0, 1.0]:
						_p(mb, 0)
						mb.add_box(Vector3(sx3 * w2 - 0.05, y + 0.7, za + sl + px * 3.0), Vector3(sx3 * w2 + 0.05, y + 1.8, za + sl + px * 3.0 + 0.14))
				_p(mb, 2)
				for sx4: float in [-1.0, 1.0]:
					mb.add_cylinder(Vector3(sx4 * (w2 - 0.1), y, zb + L * 0.06), Vector3(sx4 * (w2 - 0.1), y + hh, zb + L * 0.06), 0.05, 0.05, 6)
				if i == decks - 1:
					seat = Vector3(0, y + 0.2, za + sl + 1.3)
					hy = y + 1.2
				y += hh + 0.05
			_p(mb, 1)
			mb.add_box(Vector3(-W * 0.2, y, L * 0.02), Vector3(-W * 0.17, y + 1.1, L * 0.07))
			mb.add_box(Vector3(W * 0.17, y, L * 0.02), Vector3(W * 0.2, y + 1.1, L * 0.07))
			mb.add_box(Vector3(-W * 0.2, y + 1.0, L * 0.015), Vector3(W * 0.2, y + 1.14, L * 0.075))
			_p(mb, 0)
			mb.add_sphere(Vector3(0, y + 1.42, L * 0.045), Vector3(0.36, 0.3, 0.36), 10, 6)
			_p(mb, 2)
			var stp := maxf(L / 22.0, 0.9)
			var z := -L * 0.3
			while z < L * 0.47:          # rails
				for sx5: float in [-1.0, 1.0]:
					mb.add_box(Vector3(sx5 * W * 0.475 - 0.02, dy, z), Vector3(sx5 * W * 0.475 + 0.02, dy + 0.9, z + 0.04))
				z += stp
			for sx6: float in [-1.0, 1.0]:
				mb.add_box(Vector3(sx6 * W * 0.475 - 0.025, dy + 0.88, -L * 0.3), Vector3(sx6 * W * 0.475 + 0.025, dy + 0.93, L * 0.47))
			_p(mb, 5)
			mb.add_box(Vector3(-W * 0.3, dy, L * 0.42), Vector3(W * 0.3, dy + 0.5, L * 0.46))
			exit = Vector3(0, dy + 0.35, L * 0.37)
	lights.col = Color(0, 0, 0)
	lights.add_box(Vector3(-0.12, dy + 0.02, -L * 0.5 + 0.3), Vector3(0.12, dy + 0.12, -L * 0.5 + 0.42))
	lights.col = Color(0.2, 0, 0)
	lights.add_box(Vector3(-W * 0.4, dy - 0.1, L * 0.498), Vector3(-W * 0.3, dy, L * 0.503))
	lights.add_box(Vector3(W * 0.3, dy - 0.1, L * 0.498), Vector3(W * 0.4, dy, L * 0.503))
	var mesh := mb.commit(null, VehicleCatalog.paint_mat())
	glass.commit(mesh, VehicleCatalog.glass_mat())
	lights.commit(mesh, VehicleCatalog.lights_mat())
	return {"body": mesh, "wheels": [], "seat": seat, "exit": exit, "size": Vector3(W, H, L), "center_y": 0.0, "lod": mesh, "head_y": hy,
		"side": [Vector3(W * 0.5 if deck != "cat" else W * 0.495, side_y, L * 0.25), clampf(H * 0.2, 0.3, 0.8)], "stern": [Vector3(0, dy - H * 0.3, L * 0.505), clampf(H * 0.22, 0.3, 0.9)]}

static func _screen(g: MeshBuilder, w: float, y: float, z: float, h: float, back: float) -> void:
	for q: Array in [[1.0, Vector3(0, 0.5, -1)], [-1.0, Vector3(0, -0.5, 1)]]:
		var a := Vector3(-w, y, z)
		var b := Vector3(w, y, z)
		var c := Vector3(w * 0.9, y + h, z + back)
		var d := Vector3(-w * 0.9, y + h, z + back)
		if float(q[0]) > 0.0:
			g.add_quad(a, b, c, d, (q[1] as Vector3).normalized())
		else:
			g.add_quad(d, c, b, a, (q[1] as Vector3).normalized())

## a box whose front leans back by `lean` from the bottom to the top
static func _wedge(mb: MeshBuilder, w: float, y0: float, y1: float, z0: float, z1: float, lean: float) -> void:
	var a := [Vector3(-w, y0, z0), Vector3(w, y0, z0), Vector3(w, y0, z1), Vector3(-w, y0, z1)]
	var b := [Vector3(-w, y1, z0 + lean), Vector3(w, y1, z0 + lean), Vector3(w, y1, z1), Vector3(-w, y1, z1)]
	var n := [Vector3(0, 0.3, -1).normalized(), Vector3.RIGHT, Vector3(0, 0, 1), Vector3.LEFT]
	for i in 4:
		var j := (i + 1) % 4
		mb.add_quad(a[i], b[i], b[j], a[j], n[i])
	mb.add_quad(b[0], b[3], b[2], b[1], Vector3.UP)

# ------------------------------------------------------------------ the sign of the make
static func decorate(body: Node3D, s: Dictionary, data: Dictionary) -> void:
	var d: Dictionary = s["atl"]
	var logo: Dictionary = AutoBrand.brand().get("logo", {})
	var L := float(s["len"])
	var W := float(s["wid"])
	var H := float(s["hgt"])
	var bn := String(s["brand"]).to_upper()
	var put := func(n: Node3D, p: Vector3, yaw: float) -> void:
		n.position = p
		n.rotation.y = yaw
		for ch in ([n] if n is GeometryInstance3D else n.get_children()):
			(ch as GeometryInstance3D).visibility_range_end = 45.0 + L * 6.0
		body.add_child(n)
	var c2 := Color(String(d["c2"]))
	var ink := c2 if absf(c2.get_luminance() - Color(String(d["c1"])).get_luminance()) > 0.2 else (Color.WHITE if Color(String(d["c1"])).get_luminance() < 0.5 else Color(0.08, 0.08, 0.1))
	var side: Array = data.get("side", [])
	if side.is_empty():
		match String(s["style"]):
			"bus": side = [Vector3(W * 0.5 + 0.02, H * 0.3, -L * 0.12), 0.42]
			"truck":
				if not String(s.get("bed", "")) in ["flat", "tank"]:          # (the box of a lorry is white)
					ink = Color(String(d["c1"])) if Color(String(d["c1"])).get_luminance() < 0.6 else Color(0.08, 0.08, 0.1)
				side = [Vector3(W * 0.5 + 0.03, H * 0.62, L * 0.14), 0.7] if not String(s.get("bed", "")) in ["flat", "tank"] else [Vector3(W * 0.5 + 0.02, H * 0.42, -L * 0.5 + 1.2), 0.2]
			"scooter": side = [Vector3(0.25, float(s["wr"]) + 0.36, L * 0.22), 0.07]
			"cruiser", "bagger": side = [Vector3(0.215, float(s["wr"]) + 0.6, -0.2), 0.08]
			_: side = [Vector3(0.235, float(s["wr"]) + 0.28, -0.05), 0.09]
	if float(d["script"]) > 0.5 and bn != "":
		for sd: float in [-1.0, 1.0]:
			var q: Vector3 = side[0]
			put.call(BrandLogo.label3d(bn, float(side[1]), ink, 60.0 + L * 6.0), Vector3(sd * q.x, q.y, q.z), sd * PI * 0.5)
	if float(d["emblem"]) > 0.5 and not logo.is_empty():
		if data.has("fin"):
			for sd2: float in [-1.0, 1.0]:
				var f: Vector3 = data["fin"][0]
				put.call(BrandLogo.badge(logo, float(data["fin"][1])), Vector3(sd2 * f.x, f.y, f.z), sd2 * PI * 0.5)
		elif data.has("stern"):
			put.call(BrandLogo.badge(logo, float(data["stern"][1]) * 0.55), (data["stern"][0] as Vector3) + Vector3(-W * 0.2, 0, 0.01), 0.0)
			put.call(BrandLogo.label3d(String(s["model"]), float(data["stern"][1]) * 0.7, ink, 60.0 + L * 6.0), (data["stern"][0] as Vector3) + Vector3(W * 0.08, 0, 0.01), 0.0)
		elif String(s["kind"]) == "car":
			put.call(BrandLogo.badge(logo, 0.16), Vector3(0, H * 0.36, -L * 0.5 - 0.03), PI)
			put.call(BrandLogo.badge(logo, 0.16), Vector3(0, H * 0.4, L * 0.5 + 0.03), 0.0)

## a model on a stage: body, wheels, propeller, signs
static func statue(s: Dictionary, c1: Color, c2: Color) -> Node3D:
	var id := String(s["own"])
	var data: Dictionary = VehicleCatalog.build(id) if id != "" and VehicleCatalog.all().has(id) and VehicleCatalog.spec(id) == s else VehicleCatalog.body_of(s)
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = data["body"]
	body.set_instance_shader_parameter("paint1", c1)
	body.set_instance_shader_parameter("paint2", c2)
	body.set_instance_shader_parameter("dirt", 0.0)
	body.set_instance_shader_parameter("metallic_paint", FINISH[String(s["finish"])])
	root.add_child(body)
	for w: Dictionary in data["wheels"]:
		var mi := MeshInstance3D.new()
		mi.mesh = data["wheel"]
		mi.position = Vector3((w["pos"] as Vector3).x, float(w["r"]), (w["pos"] as Vector3).z)
		root.add_child(mi)
	if data.has("legs"):
		var lm := MeshInstance3D.new()
		lm.mesh = data["legs"]
		root.add_child(lm)
	if data.has("prop"):
		for p: Vector3 in [data["prop_pos"]] + (data.get("more_props", []) as Array):
			var pm := MeshInstance3D.new()
			pm.mesh = data["prop"]
			pm.position = p
			root.add_child(pm)
	decorate(body, s, data)
	root.set_meta("body", body)
	return root

const FINISH := {"gloss": 0.05, "metallic": 0.45, "matte": -1.0, "chrome": 1.0}
