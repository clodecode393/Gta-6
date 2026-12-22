class_name LifeInteriors
extends RefCounted
## Rooms of LIFE & CITY, built like the other interiors (see Interiors): homes by class (studio, flat, house,
## mansion) that the player furnishes himself, garages with his own cars standing in them, offices, gyms,
## entertainment centres and the prison cell.

const TYPES := ["home_studio", "home_flat", "home_house", "home_mansion", "garage", "office", "gym", "fun", "prison"]

static func handles(type: String) -> bool:
	return type in TYPES

static func build(type: String, poi: Dictionary, o: Vector3, root: Node3D, col: StaticCollider) -> Dictionary:
	var holder := Node3D.new()
	root.add_child(holder)
	var c := {"o": o, "root": root, "holder": holder, "col": col, "mb": MeshBuilder.new(), "glow": MeshBuilder.new(), "points": [], "npcs": [], "poi": poi,
		"rng": RandomNumberGenerator.new(), "door": Vector3.ZERO}
	(c["rng"] as RandomNumberGenerator).seed = hash(String(poi.get("id", type)))
	match type:
		"garage": _garage(c)
		"office": _office(c)
		"gym": _gym(c)
		"fun": _fun(c)
		"prison": _prison(c)
		_: _home(c, type.trim_prefix("home_"))
	var mi := MeshInstance3D.new()
	mi.mesh = (c["mb"] as MeshBuilder).commit(null, Mats.get_mat("vcolor"))
	holder.add_child(mi)
	if not (c["glow"] as MeshBuilder).is_empty():
		var gm := StandardMaterial3D.new()
		gm.vertex_color_use_as_albedo = true
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var gi := MeshInstance3D.new()
		gi.mesh = (c["glow"] as MeshBuilder).commit(null, gm)
		holder.add_child(gi)
	root.set_meta("collider", col)
	return {"root": root, "spawn": (c["door"] as Vector3) + Vector3(0, 0.1, -1.0), "exit": c["door"], "points": c["points"], "npcs": c["npcs"], "type": type,
		"origin": o, "size": c["size"]}

# ------------------------------------------------------------------ parts
static func _shell(c: Dictionary, w: float, d: float, h: float, wall: Color, floor_c: Color, door := true) -> void:
	var o: Vector3 = c["o"]
	var mb: MeshBuilder = c["mb"]
	Interiors._room(mb, c["col"], o, w, d, h, wall, floor_c)
	c["size"] = Vector3(w, h, d)
	c["door"] = o + Vector3(0, 0, d / 2 - 1.2)
	mb.col = wall.darkened(0.35)
	mb.add_box(o + Vector3(-w / 2, 0, -d / 2), o + Vector3(w / 2, 0.12, -d / 2 + 0.04), false)
	mb.add_box(o + Vector3(-w / 2, 0, -d / 2), o + Vector3(-w / 2 + 0.04, 0.12, d / 2), false)
	mb.add_box(o + Vector3(w / 2 - 0.04, 0, -d / 2), o + Vector3(w / 2, 0.12, d / 2), false)
	if door:
		var p: Vector3 = c["door"]
		Interiors._box(mb, null, p + Vector3(-0.9, 0, 1.02), p + Vector3(0.9, 2.3, 1.16), Color(0.32, 0.22, 0.14), false)
		var glow: MeshBuilder = c["glow"]
		glow.col = Color(0.3, 1.0, 0.4)
		glow.add_box(p + Vector3(-0.35, 2.42, 1.02), p + Vector3(0.35, 2.62, 1.12))
		_point(c, p, "Выйти на улицу", "exit")
	var n := maxi(1, int(w / 8.0))
	for i in n:
		var lp := o + Vector3(-w / 2 + (i + 0.5) * w / n, h - 0.3, 0)
		Interiors._light(c["holder"], lp, Color(1.0, 0.93, 0.82), 1.5, maxf(d * 1.1, 11.0))
		(c["glow"] as MeshBuilder).col = Color(1, 0.98, 0.92)
		(c["glow"] as MeshBuilder).add_box(lp + Vector3(-0.5, 0.17, -0.2), lp + Vector3(0.5, 0.29, 0.2))

## boards on the floor (marble slabs in a mansion): thin joints and slightly different shades
static func _planks(c: Dictionary, w: float, d: float, col: Color, marble := false) -> void:
	var o: Vector3 = c["o"]
	var mb: MeshBuilder = c["mb"]
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var step := 1.6 if marble else 0.42
	var n := ceili(w / step)
	for i in n:
		var x0 := -w / 2 + i * step
		var x1 := minf(x0 + step, w / 2) - (0.02 if marble else 0.012)
		var z := -d / 2 - (0.0 if marble else r.randf() * 2.0)
		while z < d / 2:
			var l := step if marble else r.randf_range(2.2, 3.4)
			var z0 := maxf(z, -d / 2)
			var z1 := minf(z + l, d / 2) - 0.015
			mb.col = col.lightened(r.randf() * 0.12) if r.randf() < 0.5 else col.darkened(r.randf() * 0.12)
			if z1 > z0:
				mb.add_quad(o + Vector3(x0, 0.006, z0), o + Vector3(x1, 0.006, z0), o + Vector3(x1, 0.006, z1), o + Vector3(x0, 0.006, z1), Vector3.UP)
			z += l

static func _point(c: Dictionary, p: Vector3, text: String, action: String, cb := Callable()) -> void:
	var d := {"pos": p, "text": text, "action": action}
	if cb.is_valid():
		d["cb"] = cb
	(c["points"] as Array).append(d)

static func _b(c: Dictionary, mn: Vector3, mx: Vector3, col: Color, solid := true) -> void:
	var o: Vector3 = c["o"]
	Interiors._box(c["mb"], c["col"], o + mn, o + mx, col, solid)

static func _g(c: Dictionary, mn: Vector3, mx: Vector3, col: Color) -> void:
	var o: Vector3 = c["o"]
	(c["glow"] as MeshBuilder).col = col
	(c["glow"] as MeshBuilder).add_box(o + mn, o + mx)

static func _npc(c: Dictionary, p: Vector3, yaw: float, anim: String, tag: String) -> void:
	(c["npcs"] as Array).append([(c["o"] as Vector3) + p, yaw, anim, tag])

static func _window(c: Dictionary, x0: float, x1: float, z: float, y0 := 0.9, y1 := 2.5) -> void:
	_g(c, Vector3(x0, y0, z), Vector3(x1, y1, z + 0.05), Color(0.62, 0.8, 0.98))
	_b(c, Vector3(x0 - 0.08, y0 - 0.08, z), Vector3(x1 + 0.08, y0, z + 0.1), Color(0.95, 0.95, 0.95), false)
	_b(c, Vector3((x0 + x1) / 2 - 0.04, y0, z), Vector3((x0 + x1) / 2 + 0.04, y1, z + 0.08), Color(0.95, 0.95, 0.95), false)

# ------------------------------------------------------------------ homes
## the bare necessities stand here already; everything else is bought and placed by the player
static func _home(c: Dictionary, kind: String) -> void:
	var o: Vector3 = c["o"]
	var dims: Array = {"studio": [9.0, 8.0, 2.9], "flat": [14.0, 11.0, 3.0], "house": [18.0, 13.0, 3.3], "mansion": [28.0, 19.0, 5.2]}[kind]
	var rng: RandomNumberGenerator = c["rng"]
	var walls := [Color(0.9, 0.87, 0.8), Color(0.82, 0.87, 0.88), Color(0.88, 0.82, 0.76), Color(0.85, 0.88, 0.8)]
	var wall: Color = Color(0.95, 0.93, 0.88) if kind == "mansion" else walls[rng.randi() % walls.size()]
	var floor_c: Color = Color(0.78, 0.74, 0.68) if kind == "mansion" else [Color(0.66, 0.5, 0.35), Color(0.58, 0.43, 0.3), Color(0.74, 0.62, 0.46)][rng.randi() % 3]
	var w: float = dims[0]
	var d: float = dims[1]
	var h: float = dims[2]
	_shell(c, w, d, h, wall, floor_c)
	_planks(c, w, d, floor_c, kind == "mansion")
	var pid := String((c["poi"] as Dictionary).get("id", ""))
	# bed in the far left corner
	var bx := -w / 2 + 0.4
	var bz := -d / 2 + 0.4
	var bw := 1.5 if kind == "studio" else 2.0
	_b(c, Vector3(bx, 0, bz), Vector3(bx + bw, 0.5, bz + 2.2), Color(0.82, 0.83, 0.9))
	_b(c, Vector3(bx + 0.08, 0.5, bz + 0.75), Vector3(bx + bw - 0.08, 0.6, bz + 2.15), Color(0.35, 0.45, 0.65) if kind != "mansion" else Color(0.55, 0.12, 0.2), false)
	_b(c, Vector3(bx + 0.15, 0.5, bz + 0.1), Vector3(bx + bw - 0.15, 0.68, bz + 0.6), Color(0.97, 0.97, 0.98), false)
	_b(c, Vector3(bx, 0, bz - 0.12), Vector3(bx + bw, 1.15, bz), Color(0.35, 0.25, 0.17), false)
	_point(c, o + Vector3(bx + bw + 0.8, 0, bz + 1.4), "Кровать: сохранить и поспать", "bed")
	# wardrobe right corner
	_b(c, Vector3(w / 2 - 0.75, 0, -d / 2 + 0.4), Vector3(w / 2 - 0.1, 2.2, -d / 2 + 2.2), Color(0.42, 0.29, 0.18))
	_b(c, Vector3(w / 2 - 0.79, 0.9, -d / 2 + 1.24), Vector3(w / 2 - 0.75, 1.2, -d / 2 + 1.36), Color(0.8, 0.75, 0.5), false)
	_point(c, o + Vector3(w / 2 - 1.6, 0, -d / 2 + 1.3), "Гардероб: сменить одежду", "wardrobe")
	# kitchenette along the right wall
	_b(c, Vector3(w / 2 - 0.7, 0, 0.2), Vector3(w / 2 - 0.05, 0.9, 2.6), Color(0.8, 0.8, 0.78))
	_b(c, Vector3(w / 2 - 0.74, 0.9, 0.16), Vector3(w / 2 - 0.05, 0.95, 2.64), Color(0.3, 0.3, 0.32), false)
	_b(c, Vector3(w / 2 - 0.45, 1.5, 0.2), Vector3(w / 2 - 0.05, 2.2, 2.6), Color(0.72, 0.6, 0.45), false)
	_point(c, o + Vector3(w / 2 - 1.5, 0, 1.4), "Кухня: приготовить поесть ($3)", "life", func() -> void: GameWorld.instance.life.cook())
	# a small tv
	_b(c, Vector3(-1.0, 0, -d / 2 + 0.1), Vector3(1.0, 0.5, -d / 2 + 0.55), Color(0.3, 0.24, 0.2))
	_g(c, Vector3(-0.75, 0.62, -d / 2 + 0.2), Vector3(0.75, 1.5, -d / 2 + 0.25), Color(0.25, 0.45, 0.85))
	_point(c, o + Vector3(0, 0, -d / 2 + 2.0), "Телевизор: новости", "tv")
	_window(c, -w / 2 + bw + 1.4, -1.6, -d / 2 + 0.02)
	_window(c, 1.6, w / 2 - 1.4, -d / 2 + 0.02)
	if kind in ["flat", "house", "mansion"]:
		# a wall that makes a bedroom of the corner
		var wx := -w / 2 + bw + 2.6
		_b(c, Vector3(wx, 0, -d / 2), Vector3(wx + 0.15, h, -d / 2 + 3.4), wall.darkened(0.06))
	if kind == "house":
		_b(c, Vector3(-w / 2 + 0.1, 0, d / 2 - 4.5), Vector3(-w / 2 + 0.9, 1.3, d / 2 - 2.7), Color(0.55, 0.3, 0.24))
		_g(c, Vector3(-w / 2 + 0.88, 0.25, d / 2 - 4.0), Vector3(-w / 2 + 0.93, 0.75, d / 2 - 3.2), Color(1.0, 0.5, 0.15))
		_b(c, Vector3(-w / 2 + 0.1, 1.3, d / 2 - 4.1), Vector3(-w / 2 + 0.7, h, d / 2 - 3.1), Color(0.5, 0.28, 0.22), false)
	if kind == "mansion":
		for x: float in [-8.0, 8.0]:
			for z: float in [-3.0, 4.0]:
				_b(c, Vector3(x - 0.35, 0, z - 0.35), Vector3(x + 0.35, h, z + 0.35), Color(0.93, 0.91, 0.86))
				_b(c, Vector3(x - 0.5, 0, z - 0.5), Vector3(x + 0.5, 0.3, z + 0.5), Color(0.85, 0.82, 0.76), false)
		_b(c, Vector3(-4.5, 0.005, -4.0), Vector3(4.5, 0.02, 5.0), Color(0.48, 0.14, 0.18), false)
		_g(c, Vector3(-0.7, h - 1.3, -0.2), Vector3(0.7, h - 1.1, 1.2), Color(1.0, 0.92, 0.7))
		_b(c, Vector3(-0.04, h - 1.1, 0.46), Vector3(0.04, h, 0.54), Color(0.75, 0.62, 0.3), false)
		_window(c, -w / 2 + 6.0, -w / 2 + 9.0, d / 2 - 0.08, 0.6, 3.8)
		_window(c, w / 2 - 9.0, w / 2 - 6.0, d / 2 - 0.08, 0.6, 3.8)
	_point(c, o + Vector3(-1.9, 0, d / 2 - 1.6), "Обустроить дом: мебель", "life", func() -> void: GameWorld.instance.life.furnisher.open_menu(pid))
	if int((c["poi"] as Dictionary).get("garage", 0)) > 0:
		_b(c, Vector3(w / 2 - 0.12, 0, d / 2 - 3.3), Vector3(w / 2, 2.2, d / 2 - 2.0), Color(0.45, 0.47, 0.5), false)
		_point(c, o + Vector3(w / 2 - 1.0, 0, d / 2 - 2.65), "Пройти в гараж", "life", func() -> void: GameWorld.instance.interactions.enter_as(c["poi"], "garage"))

# ------------------------------------------------------------------ furniture as a node
static func furniture_node(id: String) -> Node3D:
	var f: Array = Estate.FURNITURE[id]
	var s: Vector3 = f[2]
	var col: Color = f[5]
	var mb := MeshBuilder.new()
	var glow := MeshBuilder.new()
	var hx := s.x / 2
	var hz := s.y / 2     # (the catalogue gives width, depth, height)
	var h := s.z
	var bx := func(mn: Vector3, mx: Vector3, cc: Color) -> void:
		mb.col = cc
		mb.add_box(mn, mx, false)
	var gx := func(mn: Vector3, mx: Vector3, cc: Color) -> void:
		glow.col = cc
		glow.add_box(mn, mx)
	match String(f[4]):
		"plant":
			bx.call(Vector3(-0.2, 0, -0.2), Vector3(0.2, 0.35, 0.2), Color(0.55, 0.35, 0.25))
			for k in 7:
				var a := k * TAU / 7.0
				var r := hx * 0.7
				bx.call(Vector3(cos(a) * r - 0.13, h * (0.35 + 0.07 * k), sin(a) * r - 0.13), Vector3(cos(a) * r + 0.13, h * (0.52 + 0.07 * k), sin(a) * r + 0.13), col.lightened(0.04 * k))
			bx.call(Vector3(-0.04, 0.3, -0.04), Vector3(0.04, h * 0.85, 0.04), Color(0.4, 0.3, 0.2))
		"rug":
			bx.call(Vector3(-hx, 0.004, -hz), Vector3(hx, 0.018, hz), col)
			bx.call(Vector3(-hx + 0.2, 0.018, -hz + 0.2), Vector3(hx - 0.2, 0.022, hz - 0.2), col.lightened(0.25))
			bx.call(Vector3(-hx + 0.4, 0.022, -hz + 0.4), Vector3(hx - 0.4, 0.026, hz - 0.4), col.darkened(0.15))
		"lamp":
			bx.call(Vector3(-0.18, 0, -0.18), Vector3(0.18, 0.04, 0.18), Color(0.2, 0.2, 0.2))
			bx.call(Vector3(-0.02, 0, -0.02), Vector3(0.02, h - 0.3, 0.02), Color(0.2, 0.2, 0.2))
			gx.call(Vector3(-0.2, h - 0.35, -0.2), Vector3(0.2, h, 0.2), col)
		"chair", "sofa":
			bx.call(Vector3(-hx, 0.08, -hz), Vector3(hx, 0.45, hz), col)
			bx.call(Vector3(-hx, 0.45, -hz), Vector3(hx, h, -hz + 0.25), col.darkened(0.1))
			bx.call(Vector3(-hx, 0.45, -hz), Vector3(-hx + 0.2, 0.66, hz), col.darkened(0.18))
			bx.call(Vector3(hx - 0.2, 0.45, -hz), Vector3(hx, 0.66, hz), col.darkened(0.18))
			var n := 1 if String(f[4]) == "chair" else 3
			var cw := (s.x - 0.44) / n
			for k in n:
				bx.call(Vector3(-hx + 0.22 + k * cw + 0.02, 0.45, -hz + 0.26), Vector3(-hx + 0.22 + (k + 1) * cw - 0.02, 0.56, hz - 0.02), col.lightened(0.1))
		"table":
			bx.call(Vector3(-hx, h - 0.06, -hz), Vector3(hx, h, hz), col)
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					bx.call(Vector3(x * (hx - 0.08) - 0.04, 0, z * (hz - 0.08) - 0.04), Vector3(x * (hx - 0.08) + 0.04, h - 0.06, z * (hz - 0.08) + 0.04), col.darkened(0.25))
		"desk":
			bx.call(Vector3(-hx, 0.7, -hz), Vector3(hx, 0.76, hz), col.lightened(0.2))
			bx.call(Vector3(-hx, 0, -hz), Vector3(-hx + 0.4, 0.7, hz), col)
			bx.call(Vector3(hx - 0.05, 0, -hz), Vector3(hx, 0.7, hz), col)
			bx.call(Vector3(-0.35, 0.82, -hz + 0.1), Vector3(0.35, 1.25, -hz + 0.15), Color(0.08, 0.08, 0.1))
			gx.call(Vector3(-0.32, 0.85, -hz + 0.15), Vector3(0.32, 1.22, -hz + 0.16), Color(0.35, 0.65, 0.95))
			bx.call(Vector3(-0.25, 0.76, 0.0), Vector3(0.2, 0.78, 0.16), Color(0.1, 0.1, 0.12))
		"shelf":
			bx.call(Vector3(-hx, 0, -hz), Vector3(hx, h, -hz + 0.04), col.darkened(0.2))
			for x: float in [-hx, hx - 0.05]:
				bx.call(Vector3(x, 0, -hz), Vector3(x + 0.05, h, hz), col)
			for k in 5:
				var y := k * (h - 0.05) / 4.0
				bx.call(Vector3(-hx, y, -hz), Vector3(hx, y + 0.04, hz), col)
				if k < 4:
					for j in 9:
						bx.call(Vector3(-hx + 0.1 + j * 0.135, y + 0.04, -hz + 0.08), Vector3(-hx + 0.1 + j * 0.135 + 0.1, y + 0.28 + 0.05 * ((j * 7 + k) % 3), hz - 0.08), Color.from_hsv(fmod(j * 0.17 + k * 0.31, 1.0), 0.5, 0.65))
		"kitchen":
			bx.call(Vector3(-hx, 0, -hz), Vector3(hx, 0.88, hz), col)
			bx.call(Vector3(-hx, 0.88, -hz), Vector3(hx, 0.93, hz + 0.03), Color(0.25, 0.25, 0.28))
			bx.call(Vector3(-hx, 1.45, -hz), Vector3(hx, h, -hz + 0.35), col.darkened(0.08))
			bx.call(Vector3(-0.35, 0.93, -0.25), Vector3(0.35, 0.95, 0.25), Color(0.05, 0.05, 0.06))
			for k in 5:
				bx.call(Vector3(-hx + 0.3 + k * 0.6 - 0.1, 0.72, hz), Vector3(-hx + 0.3 + k * 0.6 + 0.1, 0.75, hz + 0.03), Color(0.6, 0.6, 0.62))
		"box":
			bx.call(Vector3(-hx, 0, -hz), Vector3(hx, h, hz), col)
			bx.call(Vector3(-hx + 0.05, h * 0.62, hz), Vector3(hx - 0.05, h * 0.63, hz + 0.01), col.darkened(0.4))
			bx.call(Vector3(hx - 0.14, 0.5, hz), Vector3(hx - 0.1, 1.0, hz + 0.05), Color(0.5, 0.5, 0.52))
		"tv":
			bx.call(Vector3(-hx, 0, -hz), Vector3(hx, 0.42, hz), Color(0.2, 0.17, 0.15))
			bx.call(Vector3(-hx + 0.25, 0.55, -hz + 0.08), Vector3(hx - 0.25, h, -hz + 0.14), col)
			gx.call(Vector3(-hx + 0.3, 0.6, -hz + 0.14), Vector3(hx - 0.3, h - 0.05, -hz + 0.15), Color(0.3, 0.55, 0.95))
			for x: float in [-hx + 0.1, hx - 0.1]:
				bx.call(Vector3(x - 0.1, 0.42, -0.1), Vector3(x + 0.1, 1.15, 0.1), Color(0.08, 0.08, 0.09))
		"bed":
			bx.call(Vector3(-hx, 0.05, -hz), Vector3(hx, 0.5, hz), col)
			bx.call(Vector3(-hx, 0, -hz), Vector3(hx, h + 0.15, -hz + 0.12), col.darkened(0.35))
			bx.call(Vector3(-hx + 0.1, 0.5, -hz + 0.2), Vector3(-0.08, 0.66, -hz + 0.65), Color(0.97, 0.97, 0.98))
			bx.call(Vector3(0.08, 0.5, -hz + 0.2), Vector3(hx - 0.1, 0.66, -hz + 0.65), Color(0.97, 0.97, 0.98))
			bx.call(Vector3(-hx + 0.02, 0.5, -hz + 0.8), Vector3(hx - 0.02, 0.6, hz), col.darkened(0.15))
		"piano":
			bx.call(Vector3(-hx, 0.65, -hz + 0.3), Vector3(hx, 0.95, hz), col)
			bx.call(Vector3(-hx + 0.05, 0.72, -hz), Vector3(hx - 0.05, 0.76, -hz + 0.3), Color(0.95, 0.95, 0.93))
			for k in 14:
				bx.call(Vector3(-hx + 0.12 + k * 0.1, 0.76, -hz + 0.12), Vector3(-hx + 0.16 + k * 0.1, 0.78, -hz + 0.3), Color(0.03, 0.03, 0.03))
			bx.call(Vector3(-hx, 0.95, -hz + 0.5), Vector3(-hx + 0.04, h + 0.35, hz), col.lightened(0.05))
			for q: Vector2 in [Vector2(-hx + 0.12, -hz + 0.45), Vector2(hx - 0.12, -hz + 0.45), Vector2(0, hz - 0.15)]:
				bx.call(Vector3(q.x - 0.05, 0, q.y - 0.05), Vector3(q.x + 0.05, 0.65, q.y + 0.05), col)
		"aquarium":
			bx.call(Vector3(-hx, 0, -hz), Vector3(hx, 0.6, hz), Color(0.22, 0.2, 0.2))
			gx.call(Vector3(-hx + 0.02, 0.62, -hz + 0.02), Vector3(hx - 0.02, h - 0.06, hz - 0.02), col)
			bx.call(Vector3(-hx, h - 0.06, -hz), Vector3(hx, h, hz), Color(0.12, 0.12, 0.14))
			for k in 6:
				gx.call(Vector3(-hx + 0.2 + k * 0.22, 0.75 + 0.07 * (k % 4), hz - 0.02), Vector3(-hx + 0.32 + k * 0.22, 0.81 + 0.07 * (k % 4), hz), Color.from_hsv(0.08 + 0.13 * k, 0.8, 1.0))
		"pool":
			bx.call(Vector3(-hx, 0.65, -hz), Vector3(hx, h, hz), Color(0.35, 0.2, 0.12))
			bx.call(Vector3(-hx + 0.12, h, -hz + 0.12), Vector3(hx - 0.12, h + 0.005, hz - 0.12), col)
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					bx.call(Vector3(x * (hx - 0.15) - 0.07, 0, z * (hz - 0.15) - 0.07), Vector3(x * (hx - 0.15) + 0.07, 0.65, z * (hz - 0.15) + 0.07), Color(0.3, 0.17, 0.1))
			for k in 7:
				bx.call(Vector3(0.5 + 0.1 * (k % 3), h, -0.15 + 0.1 * (k / 3)), Vector3(0.57 + 0.1 * (k % 3), h + 0.07, -0.08 + 0.1 * (k / 3)), Color.from_hsv(k / 7.0, 0.85, 0.9))
		"gym":
			bx.call(Vector3(-0.17, 0.4, -hz + 0.3), Vector3(0.17, 0.5, hz), Color(0.55, 0.1, 0.12))
			for z: float in [-hz + 0.4, hz - 0.15]:
				bx.call(Vector3(-0.15, 0, z - 0.04), Vector3(0.15, 0.4, z + 0.04), col)
			for x: float in [-0.55, 0.55]:
				bx.call(Vector3(x - 0.03, 0, -hz + 0.3), Vector3(x + 0.03, 1.1, -hz + 0.36), col)
			bx.call(Vector3(-hx - 0.1, 1.02, -hz + 0.36), Vector3(hx + 0.1, 1.06, -hz + 0.4), Color(0.75, 0.75, 0.78))
			for x: float in [-hx - 0.05, hx - 0.05]:
				bx.call(Vector3(x, 0.82, -hz + 0.2), Vector3(x + 0.1, 1.26, -hz + 0.56), Color(0.08, 0.08, 0.09))
		"statue":
			bx.call(Vector3(-hx, 0, -hz), Vector3(hx, 0.7, hz), Color(0.55, 0.53, 0.5))
			bx.call(Vector3(-0.14, 0.7, -0.1), Vector3(0.14, 1.15, 0.1), col)
			bx.call(Vector3(-0.2, 1.15, -0.12), Vector3(0.2, 1.62, 0.12), col)
			bx.call(Vector3(-0.1, 1.68, -0.1), Vector3(0.1, h - 0.06, 0.12), col)
			bx.call(Vector3(0.2, 1.4, -0.06), Vector3(0.32, 1.95, 0.06), col)
		"picture":
			bx.call(Vector3(-hx, 1.2, -hz), Vector3(hx, h, hz), Color(0.75, 0.6, 0.25))
			gx.call(Vector3(-hx + 0.08, 1.28, hz), Vector3(hx - 0.08, h - 0.08, hz + 0.005), Color(0.35, 0.55, 0.75))
			gx.call(Vector3(-hx + 0.08, 1.28, hz + 0.005), Vector3(hx - 0.08, 1.55, hz + 0.01), Color(0.9, 0.7, 0.4))
			gx.call(Vector3(0.2, 1.8, hz + 0.005), Vector3(0.45, 2.0, hz + 0.01), Color(1.0, 0.85, 0.45))
		"arcade":
			bx.call(Vector3(-hx, 0, -hz), Vector3(hx, h, hz - 0.3), col)
			bx.call(Vector3(-hx, 0, -hz), Vector3(hx, 0.95, hz), col.darkened(0.3))
			gx.call(Vector3(-hx + 0.08, 1.05, hz - 0.3), Vector3(hx - 0.08, 1.6, hz - 0.29), Color(0.3, 1.0, 0.6))
			gx.call(Vector3(-hx + 0.05, h - 0.25, hz - 0.3), Vector3(hx - 0.05, h - 0.05, hz - 0.28), Color(1.0, 0.8, 0.2))
	var n3 := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	n3.add_child(mi)
	if not glow.is_empty():
		var gm := StandardMaterial3D.new()
		gm.vertex_color_use_as_albedo = true
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var gi := MeshInstance3D.new()
		gi.mesh = glow.commit(null, gm)
		n3.add_child(gi)
		if String(f[4]) == "lamp":
			Interiors._light(n3, Vector3(0, h - 0.1, 0), Color(1.0, 0.85, 0.6), 0.9, 5.0)
	return n3

# ------------------------------------------------------------------ garage
## the player's cars stand in their places; walking up to one offers to drive it out
static func _garage(c: Dictionary) -> void:
	var o: Vector3 = c["o"]
	var poi: Dictionary = c["poi"]
	var pid := String(poi.get("id", ""))
	var cap := maxi(1, int(poi.get("garage", 1)))
	var cols := mini(cap, 5)
	var rows := ceili(cap / float(cols))
	var w := maxf(cols * 4.0 + 2.0, 10.0)
	var d := 8.5 + rows * 7.2
	_shell(c, w, d, 3.8, Color(0.72, 0.74, 0.77), Color(0.5, 0.51, 0.53))
	for k in 2:
		_b(c, Vector3(-w / 2, 1.0 + k * 0.12, -d / 2 + 0.02), Vector3(w / 2, 1.06 + k * 0.12, -d / 2 + 0.06), Color(0.85, 0.35, 0.2) if k == 0 else Color(0.95, 0.95, 0.95), false)
	# workbench with tools
	_b(c, Vector3(w / 2 - 0.9, 0, d / 2 - 4.6), Vector3(w / 2 - 0.1, 0.9, d / 2 - 2.0), Color(0.7, 0.22, 0.16))
	_b(c, Vector3(w / 2 - 0.12, 1.2, d / 2 - 4.4), Vector3(w / 2 - 0.05, 2.2, d / 2 - 2.2), Color(0.25, 0.27, 0.3), false)
	for k in 6:
		_b(c, Vector3(w / 2 - 0.18, 1.4, d / 2 - 4.2 + k * 0.34), Vector3(w / 2 - 0.12, 2.0, d / 2 - 4.12 + k * 0.34), Color(0.75, 0.76, 0.78), false)
	var cars := CarMarket.cars_in(pid)
	var world := GameWorld.instance
	for i in cap:
		var cx := -w / 2 + 1.0 + 4.0 * (i % cols + 0.5) + (w - 2.0 - cols * 4.0) / 2.0
		var cz := -d / 2 + 3.7 + (i / cols) * 7.2
		for sx: float in [-1.95, 1.95]:
			_b(c, Vector3(cx + sx - 0.06, 0.004, cz - 2.9), Vector3(cx + sx + 0.06, 0.012, cz + 2.9), Color(0.92, 0.92, 0.9), false)
		if i >= cars.size():
			continue
		var rec: Dictionary = cars[i]
		var id := int(rec["id"])
		var out: Variant = world.spawner.owned_spawned.get(id)
		if is_instance_valid(out):
			_g(c, Vector3(cx - 0.5, 0.01, cz - 0.1), Vector3(cx + 0.5, 0.014, cz + 0.1), Color(0.9, 0.7, 0.2))
			_point(c, o + Vector3(cx, 0, cz), "%s сейчас в городе" % CarMarket.title(rec), "")
			continue
		show_car(c["holder"], rec, o + Vector3(cx, 0, cz), PI)
		(c["col"] as StaticCollider).add_aabb(o + Vector3(cx - 0.9, 0, cz - 2.2), o + Vector3(cx + 0.9, 1.4, cz + 2.2))
		_point(c, o + Vector3(cx, 0, cz + 3.1), "Выехать: %s (%d%%)" % [CarMarket.title(rec), int(CarMarket.condition(rec) * 100.0)], "life",
			func() -> void: GameWorld.instance.life.drive_out(id, poi))
	_point(c, o + Vector3(w / 2 - 1.5, 0, d / 2 - 3.3), "Верстак: мелкий ремонт своими руками", "life", func() -> void: GameWorld.instance.life.home_repair(pid))
	if Estate.is_home(pid):
		_point(c, o + Vector3(-w / 2 + 1.0, 0, d / 2 - 1.6), "Пройти в дом", "life", func() -> void: GameWorld.instance.interactions.enter_as(poi, ""))

## a car as an exhibit: body, wheels, its colours - no physics
static func show_car(parent: Node3D, rec: Dictionary, p: Vector3, yaw: float) -> void:
	var model := String(rec["model"])
	var dm: Dictionary = VehicleCatalog.build(model)
	if VehicleCatalog.spec(model).has("own"):
		var st := CustomCar.statue(VehicleCatalog.spec(model), Color(String(rec["color"])), Color(String(rec.get("color2", "e5e5e5"))), rec.get("upgrades", {}))
		st.position = p + Vector3(0, 0.02, 0)
		st.rotation.y = yaw
		parent.add_child(st)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = dm["body"]
	mi.set_instance_shader_parameter("paint1", Color(String(rec["color"])))
	mi.set_instance_shader_parameter("paint2", Color(String(rec.get("color2", "e5e5e5"))))
	mi.position = p + Vector3(0, 0.02, 0)
	mi.rotation.y = yaw
	parent.add_child(mi)
	for wdef in dm.get("wheels", []):
		var wm := MeshInstance3D.new()
		wm.mesh = dm["wheel"]
		wm.position = Vector3(float(wdef.get("vx", (wdef["pos"] as Vector3).x)), float(wdef["r"]), (wdef["pos"] as Vector3).z)
		mi.add_child(wm)

# ------------------------------------------------------------------ office
static func _office(c: Dictionary) -> void:
	var o: Vector3 = c["o"]
	var pid := String((c["poi"] as Dictionary).get("id", ""))
	var big := pid == "office_hq"
	var w := 26.0 if big else (20.0 if pid == "office_business" else 13.0)
	var d := 16.0 if big else 12.0
	_shell(c, w, d, 3.4, Color(0.88, 0.9, 0.92), Color(0.55, 0.57, 0.6))
	var rng: RandomNumberGenerator = c["rng"]
	var staff := mini(Business.staff_total(), 8)
	var n := 0
	for x in range(int(w / 4.2)):
		for z in 2:
			var px := -w / 2 + 2.6 + x * 4.0
			var pz := -1.0 + z * 3.2
			if absf(px) < 1.6 and z == 1:
				continue
			_b(c, Vector3(px - 0.8, 0.7, pz - 0.4), Vector3(px + 0.8, 0.76, pz + 0.4), Color(0.75, 0.62, 0.45))
			_b(c, Vector3(px - 0.8, 0, pz - 0.4), Vector3(px - 0.7, 0.7, pz + 0.4), Color(0.3, 0.3, 0.32), false)
			_b(c, Vector3(px + 0.7, 0, pz - 0.4), Vector3(px + 0.8, 0.7, pz + 0.4), Color(0.3, 0.3, 0.32), false)
			_b(c, Vector3(px - 0.3, 0.8, pz - 0.25), Vector3(px + 0.3, 1.2, pz - 0.2), Color(0.08, 0.08, 0.1), false)
			_g(c, Vector3(px - 0.27, 0.83, pz - 0.2), Vector3(px + 0.27, 1.17, pz - 0.19), Color(0.4, 0.65, 0.95))
			_b(c, Vector3(px - 0.25, 0.4, pz + 0.65), Vector3(px + 0.25, 0.47, pz + 1.1), Color(0.15, 0.15, 0.18), false)
			if n < staff or rng.randf() < 0.35:
				_npc(c, Vector3(px, 0.02, pz + 0.85), 0.0, "sit", "office")
				n += 1
	# the boss's desk at the back
	_b(c, Vector3(-1.4, 0, -d / 2 + 1.7), Vector3(1.4, 0.8, -d / 2 + 2.6), Color(0.35, 0.2, 0.12))
	_b(c, Vector3(-0.35, 0.8, -d / 2 + 2.2), Vector3(0.35, 1.2, -d / 2 + 2.25), Color(0.08, 0.08, 0.1), false)
	_window(c, -w / 2 + 1.0, -2.0, -d / 2 + 0.02, 0.5, 2.9)
	_window(c, 2.0, w / 2 - 1.0, -d / 2 + 0.02, 0.5, 2.9)
	_point(c, o + Vector3(0, 0, -d / 2 + 3.4), "Кабинет: управлять бизнесом", "life", func() -> void: GameWorld.instance.hud.open_phone("biz"))
	_point(c, o + Vector3(w / 2 - 1.6, 0, 3.6), "Работа за столом: 4 часа", "life", func() -> void: GameWorld.instance.life.office_work())
	_b(c, Vector3(w / 2 - 0.8, 0, 3.0), Vector3(w / 2 - 0.1, 1.1, 4.4), Color(0.6, 0.45, 0.3))

# ------------------------------------------------------------------ gym
static func _gym(c: Dictionary) -> void:
	var o: Vector3 = c["o"]
	_shell(c, 22.0, 14.0, 4.0, Color(0.5, 0.54, 0.62), Color(0.36, 0.36, 0.39))
	_g(c, Vector3(-10.9, 2.9, -5.0), Vector3(-10.85, 3.1, 5.0), Color(1.0, 0.4, 0.2))
	_g(c, Vector3(-8.0, 0.8, -6.95), Vector3(8.0, 2.8, -6.92), Color(0.35, 0.42, 0.5))   # mirrors
	for k in 3:
		var bx := -7.5 + k * 3.0
		_b(c, Vector3(bx - 0.17, 0.4, -4.6), Vector3(bx + 0.17, 0.5, -3.2), Color(0.55, 0.1, 0.12))
		_b(c, Vector3(bx - 0.9, 1.02, -4.65), Vector3(bx + 0.9, 1.07, -4.6), Color(0.8, 0.8, 0.82), false)
		for x: float in [-0.95, 0.85]:
			_b(c, Vector3(bx + x, 0.82, -4.8), Vector3(bx + x + 0.1, 1.27, -4.45), Color(0.05, 0.05, 0.06), false)
		if k > 0:
			_npc(c, Vector3(bx, 0.52, -3.9), 0.0, "dead", "gym")
	_point(c, o + Vector3(-7.5, 0, -2.4), "Штанга: тренировать силу", "life", func() -> void: GameWorld.instance.life.fun.gym("strength"))
	for k in 3:
		var tx := 2.0 + k * 2.4
		_b(c, Vector3(tx - 0.45, 0, -5.0), Vector3(tx + 0.45, 0.2, -3.0), Color(0.12, 0.12, 0.14))
		_b(c, Vector3(tx - 0.4, 1.1, -5.0), Vector3(tx + 0.4, 1.4, -4.9), Color(0.2, 0.2, 0.24), false)
		_g(c, Vector3(tx - 0.3, 1.15, -4.9), Vector3(tx + 0.3, 1.35, -4.89), Color(0.3, 0.9, 0.5))
		if k > 0:
			_npc(c, Vector3(tx, 0.2, -3.9), 0.0, "run", "gym")
	_point(c, o + Vector3(2.0, 0, -2.2), "Беговая дорожка: выносливость", "life", func() -> void: GameWorld.instance.life.fun.gym("stamina"))
	_b(c, Vector3(8.6, 1.0, 1.0), Vector3(9.1, 2.4, 1.5), Color(0.6, 0.12, 0.12))
	_b(c, Vector3(8.83, 2.4, 1.22), Vector3(8.87, 4.0, 1.26), Color(0.3, 0.3, 0.3), false)
	_point(c, o + Vector3(8.0, 0, 2.4), "Груша: удары на счёт", "life", func() -> void: GameWorld.instance.life.fun.start_bag())
	_b(c, Vector3(-9.5, 0, 3.0), Vector3(-6.5, 1.1, 3.8), Color(0.25, 0.27, 0.32))
	_npc(c, Vector3(-8.0, 0, 2.2), PI, "idle", "clerk")
	_point(c, o + Vector3(-8.0, 0, 4.8), "Бар: протеиновый коктейль", "shop_gym")

# ------------------------------------------------------------------ entertainment centre
static func _fun(c: Dictionary) -> void:
	var o: Vector3 = c["o"]
	_shell(c, 30.0, 22.0, 4.6, Color(0.26, 0.22, 0.4), Color(0.32, 0.27, 0.36))
	# bowling lanes along the left
	for k in 4:
		var x := -13.6 + k * 2.3
		_b(c, Vector3(x, 0.005, -10.5), Vector3(x + 1.5, 0.04, 5.5), Color(0.78, 0.58, 0.34), false)
		_b(c, Vector3(x - 0.35, 0.0, -10.5), Vector3(x, 0.02, 5.5), Color(0.1, 0.1, 0.12), false)
		_g(c, Vector3(x, 1.2, -10.7), Vector3(x + 1.5, 2.4, -10.6), Color.from_hsv(0.55 + k * 0.1, 0.7, 0.9))
		if k > 0:
			for r in 4:
				for j in r + 1:
					var px := x + 0.75 + (j - r * 0.5) * 0.28
					_b(c, Vector3(px - 0.05, 0.04, -9.4 - r * 0.25), Vector3(px + 0.05, 0.42, -9.3 - r * 0.25), Color(0.97, 0.97, 0.95), false)
	_npc(c, Vector3(-9.6, 0, 6.6), PI, "idle", "club")
	_npc(c, Vector3(-7.2, 0, 7.4), PI, "wave", "club")
	_point(c, o + Vector3(-12.85, 0, 6.6), "Боулинг: партия", "life", func() -> void: GameWorld.instance.life.fun.start_bowling())
	c["lane"] = o + Vector3(-12.85, 0, 0)
	# arcade machines on the right wall
	for k in 6:
		var z := -9.0 + k * 1.7
		_b(c, Vector3(14.0, 0, z), Vector3(14.9, 1.9, z + 0.8), Color.from_hsv(k / 6.0, 0.6, 0.55))
		_g(c, Vector3(13.98, 1.05, z + 0.08), Vector3(14.0, 1.6, z + 0.72), Color.from_hsv(fmod(k / 6.0 + 0.3, 1.0), 0.6, 1.0))
	_npc(c, Vector3(13.2, 0, -5.2), -PI * 0.5, "phone", "club")
	_point(c, o + Vector3(12.9, 0, -8.6), "Автомат «Змейка» ($2)", "life", func() -> void: GameWorld.instance.life.fun.start_arcade())
	# darts
	_b(c, Vector3(5.0, 1.2, -10.98), Vector3(6.4, 2.6, -10.9), Color(0.3, 0.2, 0.14), false)
	for r in 4:
		_g(c, Vector3(5.7 - 0.45 + r * 0.11, 1.9 - 0.45 + r * 0.11, -10.9 + r * 0.004), Vector3(5.7 + 0.45 - r * 0.11, 1.9 + 0.45 - r * 0.11, -10.89 + r * 0.004), [Color(0.95, 0.92, 0.8), Color(0.1, 0.1, 0.1), Color(0.15, 0.6, 0.3), Color(0.9, 0.15, 0.15)][r])
	_point(c, o + Vector3(5.7, 0, -7.6), "Дартс: 5 бросков", "life", func() -> void: GameWorld.instance.life.fun.start_darts())
	# billiard tables for the look, a bar
	for k in 2:
		_b(c, Vector3(2.0 + k * 4.4, 0.1, 0.0), Vector3(4.7 + k * 4.4, 0.85, 1.5), Color(0.33, 0.19, 0.11))
		_b(c, Vector3(2.15 + k * 4.4, 0.85, 0.15), Vector3(4.55 + k * 4.4, 0.86, 1.35), Color(0.1, 0.45, 0.25), false)
	_npc(c, Vector3(3.3, 0, 2.4), PI, "lean", "club")
	_b(c, Vector3(4.0, 0, 7.0), Vector3(10.0, 1.1, 7.7), Color(0.4, 0.15, 0.3))
	_npc(c, Vector3(7.0, 0, 8.6), 0.0, "idle", "clerk")
	_g(c, Vector3(4.5, 2.6, 10.9), Vector3(9.5, 3.4, 10.95), Color(1.0, 0.45, 0.8))
	_point(c, o + Vector3(7.0, 0, 5.8), "Бар: закуски и напитки", "shop_food")
	Interiors._light(c["holder"], o + Vector3(-10, 3.8, -4), Color(0.4, 0.5, 1.0), 1.8, 12.0)
	Interiors._light(c["holder"], o + Vector3(10, 3.8, -4), Color(1.0, 0.35, 0.8), 1.8, 12.0)

# ------------------------------------------------------------------ prison
static func _prison(c: Dictionary) -> void:
	var o: Vector3 = c["o"]
	_shell(c, 16.0, 12.0, 3.4, Color(0.52, 0.56, 0.55), Color(0.35, 0.36, 0.37), false)
	c["door"] = o + Vector3(0, 0, 1.6)
	# the row of cells behind bars, the common room in front
	for x: float in [-4.0, 0.0, 4.0]:
		_b(c, Vector3(x - 0.08, 0, -6.0), Vector3(x + 0.08, 3.4, -2.6), Color(0.45, 0.49, 0.48))
	for k in 60:
		var bx := -7.9 + k * 0.265
		if bx > 1.0 and bx < 2.6:
			continue      # the door of the player's own cell stands open
		_b(c, Vector3(bx, 0, -2.63), Vector3(bx + 0.04, 3.4, -2.59), Color(0.25, 0.26, 0.28), false)
	(c["col"] as StaticCollider).add_aabb(o + Vector3(-8, 0, -2.7), o + Vector3(1.0, 3.4, -2.55))
	(c["col"] as StaticCollider).add_aabb(o + Vector3(2.6, 0, -2.7), o + Vector3(8, 3.4, -2.55))
	for k in 4:
		var x0 := -7.8 + k * 4.0
		_b(c, Vector3(x0, 0.35, -5.9), Vector3(x0 + 0.9, 0.5, -3.9), Color(0.35, 0.4, 0.5))
		_b(c, Vector3(x0 + 3.0, 0, -5.8), Vector3(x0 + 3.5, 0.45, -5.3), Color(0.85, 0.87, 0.88), false)
	_npc(c, Vector3(-7.3, 0.52, -4.9), 0.0, "dead", "prison")
	_npc(c, Vector3(-2.2, 0, -4.0), PI, "idle", "prison")
	_npc(c, Vector3(5.6, 0, -3.6), PI, "lean", "prison")
	_npc(c, Vector3(-6.9, 0, 4.9), PI, "idle", "cop")
	_npc(c, Vector3(6.9, 0, 4.9), PI, "idle", "cop")
	# washing machines (work), bars (training), the guard's window (bail)
	for k in 4:
		_b(c, Vector3(-7.9, 0, -1.8 + k * 1.1), Vector3(-7.1, 1.0, -0.9 + k * 1.1), Color(0.85, 0.87, 0.88))
		_g(c, Vector3(-7.1, 0.35, -1.6 + k * 1.1), Vector3(-7.09, 0.75, -1.1 + k * 1.1), Color(0.35, 0.6, 0.8))
	_b(c, Vector3(5.0, 2.2, 0.0), Vector3(7.5, 2.26, 0.06), Color(0.3, 0.3, 0.33), false)
	for x: float in [5.0, 7.44]:
		_b(c, Vector3(x, 0, 0.0), Vector3(x + 0.06, 2.26, 0.06), Color(0.3, 0.3, 0.33), false)
	_b(c, Vector3(-1.5, 0, 5.3), Vector3(1.5, 1.05, 5.9), Color(0.3, 0.33, 0.4))
	_g(c, Vector3(-1.5, 1.3, 5.93), Vector3(1.5, 2.4, 5.96), Color(0.75, 0.85, 0.9))
	_point(c, o + Vector3(1.9, 0, -4.6), "Койка: спать до утра", "life", func() -> void: GameWorld.instance.life.prison.sleep())
	_point(c, o + Vector3(-6.2, 0, 0.4), "Прачечная: работать (срок меньше)", "life", func() -> void: GameWorld.instance.life.prison.work())
	_point(c, o + Vector3(6.2, 0, 0.9), "Турник: тренироваться", "life", func() -> void: GameWorld.instance.life.prison.train())
	_point(c, o + Vector3(0, 0, 4.3), "Окно дежурного: залог и срок", "life", func() -> void: GameWorld.instance.life.prison.window())
