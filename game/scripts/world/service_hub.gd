class_name ServiceHub
extends Node3D
## The "Кастильо" service district around Castillo Customs: lot markings, ER canopy, bus shelter,
## taxi rank, construction site with a tower crane, tow yard, depot & helipad, signs — plus staff NPCs
## (doctors, nurses, patients, cops, workers, drivers) that exist only while the player is nearby.

const NPC_NEAR := 150.0
const NPC_FAR := 210.0

var gen: WorldGen
var wb: WorldBuilder
var col: StaticCollider
var solid := MeshBuilder.new()     # casts shadows
var flat := MeshBuilder.new()      # ground markings, no shadows
var glow := MeshBuilder.new()      # emissive (signs, lamps)
var mesh_fence := MeshBuilder.new() # see-through chain-link panels
var crane_jib: Node3D
var npc_defs: Array = []
var npcs: Array = []               # Ped or null per def
var center := Vector3.ZERO
var _t := 0.0
var _rng := RandomNumberGenerator.new()

func build(g: WorldGen, builder: WorldBuilder) -> void:
	gen = g
	wb = builder
	if gen.hub.is_empty():
		return
	center = gen.hub["center"]
	col = wb.new_collider(self)
	_rng.seed = 991
	for lot in gen.hub["lots"]:
		match String(lot["kind"]):
			"er": _er(lot)
			"hospital_marks": _hospital_marks(lot)
			"benches": _benches(lot)
			"police_lot": _lot_marks(lot["rect"], float(lot["y"]), Color(0.92, 0.92, 0.92), 3.0, false)
			"bus_depot": _bus_depot(lot)
			"taxi_rank": _taxi_rank(lot)
			"bus_shelter": _shelter(lot)
			"construction": _construction(lot)
			"depot": _depot(lot)
			"helipad": _helipad(lot)
			"tow_yard": _tow_yard(lot)
	for l in gen.hub["labels"]:
		_label(String(l[0]), l[1], float(l[2]), int(l[3]))
	_commit()
	npc_defs = gen.hub["npcs"]
	npcs.resize(npc_defs.size())

func _commit() -> void:
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.emission_enabled = true
	gm.emission = Color(1, 1, 1)
	gm.emission_energy_multiplier = 1.6
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.roughness = 0.6
	fm.metallic = 0.5
	for e in [[solid, Mats.get_mat("vcolor"), true], [flat, Mats.get_mat("vcolor"), false], [glow, gm, false], [mesh_fence, fm, false]]:
		var mb: MeshBuilder = e[0]
		if mb.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mb.commit(null, e[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if e[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 750.0
		mi.visibility_range_end_margin = 30.0
		add_child(mi)

func _box(mn: Vector3, mx: Vector3, c: Color, collide := true) -> void:
	solid.col = c
	solid.add_box(mn, mx, false)
	if collide:
		col.add_aabb(mn, mx)

func _mark(r: Rect2, y: float, c: Color) -> void:
	flat.col = c
	flat.add_quad(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), Vector3.UP)

func _label(text: String, pos: Vector3, yaw: float, size: int) -> void:
	# glyphs are rasterised at <= 48 px (small glyph cache) and scaled up in the world instead
	var fs := mini(size, 48)
	var l := Label3D.new()
	l.text = text
	l.font_size = fs
	l.pixel_size = 0.012 * float(size) / float(fs)
	l.outline_size = 6
	l.modulate = Color(1.0, 0.96, 0.85)
	l.outline_modulate = Color(0.08, 0.06, 0.1)
	l.position = pos
	l.rotation.y = yaw
	l.double_sided = false   # a sign on a wall: from behind it would read back to front
	l.visibility_range_end = 170.0 if size < 120 else 400.0
	add_child(l)

## asphalt surface + parking stall lines
func _lot_marks(r: Rect2, y: float, line: Color, stall_w: float, yellow_box: bool) -> void:
	_mark(r, y + 0.03, Color(0.2, 0.2, 0.22))
	var rows := maxi(1, int(r.size.y / 14.0))
	for row in rows:
		var z := r.position.y + 1.5 + row * 14.0
		var x := r.position.x + 1.5
		while x < r.end.x - 2.0:
			_mark(Rect2(x, z, 0.14, 5.4), y + 0.045, line)
			x += stall_w
		if yellow_box:
			_mark(Rect2(r.position.x + 1.5, z + 5.4, r.size.x - 3.0, 0.14), y + 0.045, line)

## chain-link fence around a rect with a gate gap on one side (0 N, 1 S, 2 W, 3 E)
func _fence(r: Rect2, y: float, gate_side: int, gate_w := 10.0, h := 2.4) -> void:
	var sides := [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y)],
		[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)]]
	for i in 4:
		var a: Vector2 = sides[i][0]
		var b: Vector2 = sides[i][1]
		var segs := [[a, b]]
		if i == gate_side:
			var m := (a + b) * 0.5
			var d := (b - a).normalized()
			segs = [[a, m - d * gate_w * 0.5], [m + d * gate_w * 0.5, b]]
		for sgm in segs:
			var p0: Vector2 = sgm[0]
			var p1: Vector2 = sgm[1]
			var mn := Vector3(minf(p0.x, p1.x) - 0.03, y, minf(p0.y, p1.y) - 0.03)
			var mx := Vector3(maxf(p0.x, p1.x) + 0.03, y + h, maxf(p0.y, p1.y) + 0.03)
			mesh_fence.col = Color(0.62, 0.65, 0.68, 0.38)
			mesh_fence.add_box(mn, mx, false, false)
			col.add_aabb(mn, mx)
			# top & bottom rails
			for ry: float in [0.05, h - 0.06]:
				_box(Vector3(mn.x, y + ry, mn.z), Vector3(mx.x, y + ry + 0.08, mx.z), Color(0.4, 0.42, 0.45), false)
			var n := int(p0.distance_to(p1) / 4.0)
			for k in n + 1:
				var pp := p0.lerp(p1, float(k) / maxf(n, 1))
				_box(Vector3(pp.x - 0.09, y, pp.y - 0.09), Vector3(pp.x + 0.09, y + h + 0.15, pp.y + 0.09), Color(0.32, 0.33, 0.35), false)

func _lamp(p: Vector3, h := 7.0) -> void:
	_box(Vector3(p.x - 0.12, p.y, p.z - 0.12), Vector3(p.x + 0.12, p.y + h, p.z + 0.12), Color(0.3, 0.3, 0.32))
	glow.col = Color(1.0, 0.92, 0.75)
	glow.add_box(Vector3(p.x - 0.5, p.y + h - 0.2, p.z - 0.25), Vector3(p.x + 0.5, p.y + h, p.z + 0.25))

# ------------------------------------------------------------------- pieces
func _er(lot: Dictionary) -> void:
	var p: Vector3 = lot["pos"]
	var f: Vector2 = lot["face"]
	var s := Vector2(-f.y, f.x)
	var c := p + Vector3(f.x, 0, f.y) * 2.6
	var half_w := 4.5
	var mn := Vector3(c.x - absf(s.x) * half_w - absf(f.x) * 3.0, p.y + 3.5, c.z - absf(s.y) * half_w - absf(f.y) * 3.0)
	var mx := Vector3(c.x + absf(s.x) * half_w + absf(f.x) * 3.0, p.y + 3.8, c.z + absf(s.y) * half_w + absf(f.y) * 3.0)
	_box(mn, mx, Color(0.92, 0.93, 0.95), false)
	for k: float in [-1.0, 1.0]:
		var pp := c + Vector3(s.x, 0, s.y) * half_w * k + Vector3(f.x, 0, f.y) * 2.6
		_box(Vector3(pp.x - 0.15, p.y, pp.z - 0.15), Vector3(pp.x + 0.15, p.y + 3.5, pp.z + 0.15), Color(0.8, 0.8, 0.82))
	# red cross sign on the canopy edge
	var sc := c + Vector3(f.x, 0, f.y) * 3.05 + Vector3(0, 4.3, 0)
	glow.col = Color(1.0, 0.15, 0.12)
	glow.add_box(sc + Vector3(-0.15 - absf(s.x) * 0.6, -0.6, -0.15 - absf(s.y) * 0.6), sc + Vector3(0.15 + absf(s.x) * 0.6, 0.6, 0.15 + absf(s.y) * 0.6))
	glow.add_box(sc + Vector3(-0.15 - absf(s.x) * 0.15, -0.15, -0.15 - absf(s.y) * 0.15), sc + Vector3(0.15 + absf(s.x) * 0.15, 0.15, 0.15 + absf(s.y) * 0.15))
	glow.add_box(sc + Vector3(-0.15 - absf(s.x) * 0.15, -0.6, -0.15 - absf(s.y) * 0.15), sc + Vector3(0.15 + absf(s.x) * 0.15, 0.6, 0.15 + absf(s.y) * 0.15))
	# sliding doors (lit) & ambulance bay marking
	glow.col = Color(0.75, 0.9, 1.0)
	glow.add_box(Vector3(p.x - absf(s.x) * 1.6 - 0.05, p.y, p.z - absf(s.y) * 1.6 - 0.05), Vector3(p.x + absf(s.x) * 1.6 + 0.05, p.y + 2.6, p.z + absf(s.y) * 1.6 + 0.05))
	_mark(Rect2(c.x - 4.0, c.z - 4.0, 8.0, 8.0), p.y + 0.04, Color(0.85, 0.2, 0.2))
	_mark(Rect2(c.x - 3.6, c.z - 3.6, 7.2, 7.2), p.y + 0.05, Color(0.2, 0.2, 0.22))

func _hospital_marks(lot: Dictionary) -> void:
	var r: Rect2 = lot["rect"]
	var y: float = lot["y"]
	var h: float = lot["h"]
	# big red crosses near the roof on the west (entrance) and north (emergency) facades + white light boxes
	for z: float in [r.position.y + 8.0, r.end.y - 8.0]:
		var c := Vector3(r.position.x - 0.25, y + h - 4.0, z)
		glow.col = Color(1, 1, 1)
		glow.add_box(c + Vector3(-0.1, -2.0, -2.0), c + Vector3(0.0, 2.0, 2.0))
		glow.col = Color(0.95, 0.1, 0.1)
		glow.add_box(c + Vector3(-0.2, -1.6, -0.5), c + Vector3(-0.1, 1.6, 0.5))
		glow.add_box(c + Vector3(-0.2, -0.5, -1.6), c + Vector3(-0.1, 0.5, 1.6))
	var cn := Vector3(r.end.x - 8.0, y + h - 4.0, r.position.y - 0.25)
	glow.col = Color(1, 1, 1)
	glow.add_box(cn + Vector3(-2.0, -2.0, -0.1), cn + Vector3(2.0, 2.0, 0.0))
	glow.col = Color(0.95, 0.1, 0.1)
	glow.add_box(cn + Vector3(-0.5, -1.6, -0.2), cn + Vector3(0.5, 1.6, -0.1))
	glow.add_box(cn + Vector3(-1.6, -0.5, -0.2), cn + Vector3(1.6, 0.5, -0.1))
	_label("БОЛЬНИЦА СВЯТОЙ МАРИИ", Vector3(r.position.x - 0.4, y + h - 9.0, r.get_center().y), -PI * 0.5, 160)

func _benches(lot: Dictionary) -> void:
	var p: Vector3 = lot["pos"]
	for k in 2:
		var q := p + Vector3(0, 0, k * 2.4)
		_box(Vector3(q.x - 0.3, q.y + 0.42, q.z - 0.9), Vector3(q.x + 0.3, q.y + 0.5, q.z + 0.9), Color(0.45, 0.3, 0.2))
		_box(Vector3(q.x - 0.32, q.y, q.z - 0.8), Vector3(q.x - 0.22, q.y + 0.42, q.z + 0.8), Color(0.25, 0.25, 0.27), false)

func _bus_depot(lot: Dictionary) -> void:
	var r: Rect2 = lot["rect"]
	var y: float = lot["y"]
	_mark(r, y + 0.03, Color(0.21, 0.21, 0.23))
	for k in 3:
		_mark(Rect2(r.position.x + 1.5 + k * 13.0, r.position.y + 10.0, 0.15, r.size.y - 20.0), y + 0.045, Color(0.95, 0.8, 0.2))
	var b := Vector3(r.end.x - 4.0, y, r.end.y - 6.0)
	_box(Vector3(b.x - 2.0, y, b.z - 2.0), Vector3(b.x + 2.0, y + 2.8, b.z + 2.0), Color(0.85, 0.85, 0.82))
	_box(Vector3(b.x - 2.3, y + 2.8, b.z - 2.3), Vector3(b.x + 2.3, y + 3.0, b.z + 2.3), Color(0.25, 0.4, 0.7), false)
	_lamp(Vector3(r.position.x + 2.0, y, r.position.y + 2.0))
	_lamp(Vector3(r.position.x + 2.0, y, r.end.y - 2.0))

func _taxi_rank(lot: Dictionary) -> void:
	var r: Rect2 = lot["rect"]
	var y: float = lot["y"]
	_mark(r, y + 0.03, Color(0.21, 0.21, 0.23))
	for k in 5:
		var z := r.position.y + 6.0 + k * 7.5
		_mark(Rect2(r.position.x + 3.0, z, 8.0, 0.15), y + 0.045, Color(0.95, 0.8, 0.15))
	_mark(Rect2(r.position.x + 3.0, r.position.y + 6.0, 0.15, 30.0), y + 0.045, Color(0.95, 0.8, 0.15))
	# kiosk & glowing TAXI sign
	var k0 := Vector3(r.end.x - 5.0, y, r.position.y + 8.0)
	_box(Vector3(k0.x - 2.0, y, k0.z - 1.6), Vector3(k0.x + 2.0, y + 2.6, k0.z + 1.6), Color(0.95, 0.85, 0.3))
	_box(Vector3(k0.x - 2.3, y + 2.6, k0.z - 1.9), Vector3(k0.x + 2.3, y + 2.8, k0.z + 1.9), Color(0.2, 0.2, 0.22), false)
	_box(Vector3(r.position.x + 1.0, y, r.position.y + 1.0), Vector3(r.position.x + 1.2, y + 4.0, r.position.y + 1.2), Color(0.3, 0.3, 0.32))
	glow.col = Color(1.0, 0.85, 0.15)
	glow.add_box(Vector3(r.position.x + 0.4, y + 4.0, r.position.y + 0.9), Vector3(r.position.x + 1.8, y + 4.6, r.position.y + 1.3))

func _shelter(lot: Dictionary) -> void:
	var p: Vector3 = lot["pos"]
	var y := p.y
	# glass back wall faces the street (north), roof, bench
	_box(Vector3(p.x - 3.0, y, p.z + 0.9), Vector3(p.x + 3.0, y + 2.4, p.z + 1.0), Color(0.6, 0.75, 0.85))
	_box(Vector3(p.x - 3.2, y + 2.4, p.z - 0.6), Vector3(p.x + 3.2, y + 2.6, p.z + 1.1), Color(0.2, 0.35, 0.6), false)
	_box(Vector3(p.x - 2.5, y + 0.42, p.z + 0.4), Vector3(p.x + 2.5, y + 0.5, p.z + 0.85), Color(0.4, 0.4, 0.42))
	_box(Vector3(p.x - 3.2, y, p.z - 0.6), Vector3(p.x - 3.05, y + 2.4, p.z - 0.45), Color(0.3, 0.3, 0.32), false)
	_box(Vector3(p.x + 3.4, y, p.z - 0.3), Vector3(p.x + 3.55, y + 3.2, p.z - 0.15), Color(0.3, 0.3, 0.32), false)
	glow.col = Color(0.3, 0.6, 1.0)
	glow.add_box(Vector3(p.x + 3.2, y + 3.2, p.z - 0.3), Vector3(p.x + 3.9, y + 3.9, p.z - 0.15))

func _construction(lot: Dictionary) -> void:
	var B: Rect2 = lot["rect"]
	var y: float = lot["y"]
	var fr: Rect2 = lot["frame"]
	_mark(B, y + 0.02, Color(0.42, 0.36, 0.28))
	_fence(B.grow(-0.5), y, 0, 12.0)
	# unfinished concrete frame: columns on a 6 m grid, floor slabs (top one partial)
	var floors: int = lot["floors"]
	var fh := 3.6
	var nx := int(fr.size.x / 6.0)
	var nz := int(fr.size.y / 6.0)
	for i in nx + 1:
		for j in nz + 1:
			var cx := fr.position.x + i * fr.size.x / nx
			var cz := fr.position.y + j * fr.size.y / nz
			var top := floors * fh if (i + j) % 3 != 0 else (floors - 1) * fh
			_box(Vector3(cx - 0.3, y, cz - 0.3), Vector3(cx + 0.3, y + top, cz + 0.3), Color(0.68, 0.67, 0.64))
	for f in range(1, floors + 1):
		var sr := fr if f < floors else Rect2(fr.position, Vector2(fr.size.x * 0.55, fr.size.y))
		_box(Vector3(sr.position.x - 0.4, y + f * fh - 0.3, sr.position.y - 0.4), Vector3(sr.end.x + 0.4, y + f * fh, sr.end.y + 0.4), Color(0.72, 0.71, 0.68))
	# scaffolding on one side
	for k in int(fr.size.x / 3.0):
		var sx := fr.position.x + k * 3.0
		_box(Vector3(sx - 0.05, y, fr.end.y + 1.0), Vector3(sx + 0.05, y + floors * fh, fr.end.y + 1.1), Color(0.85, 0.5, 0.15), false)
	for f2 in floors:
		_box(Vector3(fr.position.x, y + f2 * fh + 1.0, fr.end.y + 0.6), Vector3(fr.end.x, y + f2 * fh + 1.1, fr.end.y + 1.6), Color(0.55, 0.45, 0.3), false)
	# tower crane (rotating jib)
	var cb := Vector3(fr.end.x + 7.0, y, fr.position.y - 4.0)
	var mast_h := floors * fh + 18.0
	_box(Vector3(cb.x - 2.5, y, cb.z - 2.5), Vector3(cb.x + 2.5, y + 1.0, cb.z + 2.5), Color(0.6, 0.6, 0.6))
	_box(Vector3(cb.x - 0.9, y + 1.0, cb.z - 0.9), Vector3(cb.x + 0.9, y + mast_h, cb.z + 0.9), Color(0.95, 0.75, 0.1))
	var jib_mb := MeshBuilder.new()
	jib_mb.col = Color(0.95, 0.75, 0.1)
	jib_mb.add_box(Vector3(-0.7, 0, -10.0), Vector3(0.7, 1.4, 32.0))
	jib_mb.col = Color(0.5, 0.5, 0.52)
	jib_mb.add_box(Vector3(-1.2, -1.5, -10.0), Vector3(1.2, 0.0, -6.0))
	jib_mb.col = Color(0.9, 0.9, 0.92)
	jib_mb.add_box(Vector3(-1.0, -2.6, 0.9), Vector3(1.0, 0.0, 3.0))
	jib_mb.col = Color(0.2, 0.2, 0.22)
	jib_mb.add_box(Vector3(-0.05, -14.0, 20.0), Vector3(0.05, 0.0, 20.1))
	jib_mb.col = Color(0.75, 0.3, 0.1)
	jib_mb.add_box(Vector3(-1.0, -15.0, 19.0), Vector3(1.0, -14.0, 21.0))
	crane_jib = MeshInstance3D.new()
	(crane_jib as MeshInstance3D).mesh = jib_mb.commit(null, Mats.get_mat("vcolor"))
	(crane_jib as MeshInstance3D).visibility_range_end = 900.0
	crane_jib.position = Vector3(cb.x, y + mast_h, cb.z)
	add_child(crane_jib)
	# materials: brick pallets, pipes, sand, site office, toilet
	for k in 4:
		var pp := Vector3(B.position.x + 6.0 + k * 3.0, y, B.end.y - 8.0)
		_box(pp + Vector3(-1.1, 0, -1.1), pp + Vector3(1.1, 0.15, 1.1), Color(0.6, 0.45, 0.3))
		_box(pp + Vector3(-1.0, 0.15, -1.0), pp + Vector3(1.0, 1.1, 1.0), Color(0.7, 0.32, 0.22))
	for k in 5:
		solid.col = Color(0.4, 0.42, 0.45)
		solid.add_cylinder(Vector3(B.end.x - 14.0, y + 0.3 + (k % 2) * 0.5, B.end.y - 8.0 - k * 0.55), Vector3(B.end.x - 4.0, y + 0.3 + (k % 2) * 0.5, B.end.y - 8.0 - k * 0.55), 0.28, 0.28, 6)
	col.add_aabb(Vector3(B.end.x - 14.0, y, B.end.y - 11.0), Vector3(B.end.x - 4.0, y + 1.1, B.end.y - 7.5))
	solid.col = Color(0.78, 0.68, 0.48)
	solid.add_sphere(Vector3(B.position.x + 8.0, y, B.position.y + 26.0), Vector3(4.0, 2.2, 4.0), 8, 4)
	col.add_aabb(Vector3(B.position.x + 5.5, y, B.position.y + 23.5), Vector3(B.position.x + 10.5, y + 1.6, B.position.y + 28.5))
	var off := Vector3(B.end.x - 8.0, y, B.position.y + 6.0)
	_box(off + Vector3(-3.0, 0, -1.3), off + Vector3(3.0, 2.6, 1.3), Color(0.85, 0.85, 0.8))
	glow.col = Color(0.8, 0.9, 1.0)
	glow.add_box(off + Vector3(-2.0, 1.2, -1.35), off + Vector3(-0.6, 2.0, -1.3))
	_box(Vector3(B.end.x - 3.0, y, B.position.y + 12.0), Vector3(B.end.x - 1.8, y + 2.3, B.position.y + 13.2), Color(0.2, 0.4, 0.85))
	# work spot markers (yellow-black hazard pads)
	for w in gen.hub["work_points"]:
		var wp: Vector3 = w["pos"]
		_mark(Rect2(wp.x - 1.0, wp.z - 1.0, 2.0, 2.0), y + 0.04, Color(0.95, 0.8, 0.1))
	_lamp(Vector3(B.position.x + 2.0, y, B.position.y + 2.0), 8.0)
	_lamp(Vector3(B.end.x - 2.0, y, B.end.y - 2.0), 8.0)

func _depot(lot: Dictionary) -> void:
	var r: Rect2 = lot["rect"]
	var y: float = lot["y"]
	_mark(r, y + 0.03, Color(0.24, 0.24, 0.25))
	for k in 6:
		_mark(Rect2(r.position.x + 3.5 + k * 9.0, r.position.y + 4.0, 0.15, 14.0), y + 0.045, Color(0.95, 0.85, 0.2))
	_fence(r, y, 2, 14.0, 2.2)
	_lamp(Vector3(r.end.x - 2.0, y, r.position.y + 2.0), 8.0)
	_lamp(Vector3(r.position.x + 2.0, y, r.end.y - 2.0), 8.0)

func _helipad(lot: Dictionary) -> void:
	var p: Vector3 = lot["pos"]
	var rad: float = lot["r"]
	solid.col = Color(0.3, 0.31, 0.33)
	solid.add_cylinder(p + Vector3(0, 0.0, 0), p + Vector3(0, 0.25, 0), rad, rad, 20)
	col.add_cyl(p, rad, 0.25)
	flat.col = Color(0.95, 0.95, 0.95)
	var t := p.y + 0.27
	flat.add_quad(Vector3(p.x - 3.0, t, p.z - 3.5), Vector3(p.x - 2.0, t, p.z - 3.5), Vector3(p.x - 2.0, t, p.z + 3.5), Vector3(p.x - 3.0, t, p.z + 3.5), Vector3.UP)
	flat.add_quad(Vector3(p.x + 2.0, t, p.z - 3.5), Vector3(p.x + 3.0, t, p.z - 3.5), Vector3(p.x + 3.0, t, p.z + 3.5), Vector3(p.x + 2.0, t, p.z + 3.5), Vector3.UP)
	flat.add_quad(Vector3(p.x - 2.0, t, p.z - 0.5), Vector3(p.x + 2.0, t, p.z - 0.5), Vector3(p.x + 2.0, t, p.z + 0.5), Vector3(p.x - 2.0, t, p.z + 0.5), Vector3.UP)
	for k in 8:
		var a := TAU * k / 8.0
		var q := p + Vector3(cos(a), 0, sin(a)) * (rad - 0.4)
		glow.col = Color(0.3, 1.0, 0.4)
		glow.add_box(q + Vector3(-0.15, 0.25, -0.15), q + Vector3(0.15, 0.45, 0.15))

func _tow_yard(lot: Dictionary) -> void:
	var r: Rect2 = lot["rect"]
	var y: float = lot["y"]
	_mark(r, y + 0.02, Color(0.4, 0.38, 0.35))
	_fence(r, y, 1, 12.0)
	_lamp(Vector3(r.position.x + 2.0, y, r.position.y + 2.0), 8.0)
	_lamp(Vector3(r.end.x - 2.0, y, r.position.y + 2.0), 8.0)
	# drop-off box for towed cars
	var d := Vector2(r.get_center().x, r.get_center().y)
	for e in [Rect2(d.x - 6.0, d.y - 5.0, 12.0, 0.2), Rect2(d.x - 6.0, d.y + 5.0, 12.0, 0.2), Rect2(d.x - 6.0, d.y - 5.0, 0.2, 10.0), Rect2(d.x + 6.0, d.y - 5.0, 0.2, 10.2)]:
		_mark(e, y + 0.04, Color(0.95, 0.6, 0.1))

# ------------------------------------------------------------------- runtime
func _process(delta: float) -> void:
	if crane_jib == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(crane_jib.global_position) < 450.0 * 450.0:
		crane_jib.rotation.y += delta * 0.06

func _physics_process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or npc_defs.is_empty():
		return
	_t = 0.5
	var w := GameWorld.instance
	if w == null or w.player == null or w.peds == null:
		return
	var pp := w.player.global_position
	var d := Vector2(pp.x - center.x, pp.z - center.z).length()
	var want := d < NPC_NEAR and w.interactions.inside == null
	var limit := npc_defs.size() if Settings.ped_count() > 20 else npc_defs.size() / 2 + 2
	for i in npc_defs.size():
		var p: Ped = npcs[i]
		if p != null and (not is_instance_valid(p) or not w.peds.peds.has(p) or p.mission_tag != "hub"):
			npcs[i] = null
			p = null
		if want and p == null and i < limit:
			var nd: Array = npc_defs[i]
			p = w.peds.spawn_npc(nd[0], look_for(String(nd[3]), _rng), "hub")
			p.rotation.y = float(nd[1])
			p.play(String(nd[2]))
			p.set_meta("hub_role", nd[3])
			npcs[i] = p
		elif p != null and (d > NPC_FAR or w.interactions.inside != null):
			if p.state in [Ped.S.IDLE, Ped.S.CHAT, Ped.S.TALK]:
				w.peds.recycle(p)
			npcs[i] = null

static func look_for(role: String, rng: RandomNumberGenerator) -> Dictionary:
	var lk := Humanoid.random_look(rng, 0.5)
	lk["hat"] = false
	match role:
		"doctor":
			lk["shirt"] = Color(0.96, 0.96, 0.97)
			lk["pants"] = Color(0.85, 0.86, 0.88)
			lk["sleeves"] = 2
			lk["legs"] = 1
		"nurse", "paramedic":
			lk["shirt"] = Color(0.35, 0.65, 0.72) if role == "nurse" else Color(0.15, 0.45, 0.25)
			lk["pants"] = lk["shirt"]
			lk["sleeves"] = 0
		"patient":
			lk["shirt"] = Color(0.7, 0.8, 0.9)
			lk["pants"] = Color(0.7, 0.8, 0.9)
		"cop":
			lk["shirt"] = Color(0.12, 0.17, 0.32)
			lk["pants"] = Color(0.1, 0.12, 0.22)
			lk["hat"] = true
			lk["hat_color"] = Color(0.1, 0.12, 0.22)
			lk["sleeves"] = 1
		"worker":
			lk["shirt"] = Color(0.95, 0.5, 0.1)
			lk["pants"] = Color(0.2, 0.25, 0.4)
			lk["hat"] = true
			lk["hat_color"] = Color(0.98, 0.85, 0.1)
		"mechanic":
			lk["shirt"] = Color(0.15, 0.22, 0.45)
			lk["pants"] = Color(0.15, 0.22, 0.45)
			lk["sleeves"] = 2
		"taxi_driver":
			lk["shirt"] = Color(0.95, 0.85, 0.2)
		"fireman":
			lk["shirt"] = Color(0.16, 0.17, 0.2)
			lk["pants"] = Color(0.16, 0.17, 0.2)
			lk["sleeves"] = 2
			lk["legs"] = 1
			lk["hat"] = true
			lk["hat_color"] = Color(0.85, 0.1, 0.08)
		"rescuer":
			lk["shirt"] = Color(0.95, 0.42, 0.08)
			lk["pants"] = Color(0.12, 0.16, 0.3)
			lk["sleeves"] = 2
			lk["legs"] = 1
			lk["hat"] = true
			lk["hat_color"] = Color(0.95, 0.95, 0.95)
	return lk
