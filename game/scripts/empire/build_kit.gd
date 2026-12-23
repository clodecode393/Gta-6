class_name BuildKit
extends RefCounted
## Puts a building of the player's together: boxes, panes, lamps, letters, cars and places with an action, all in
## the building's own frame (street at +Z, X along the street, the ground at y = 0). One mesh per material, one
## static body for everything solid.

var root := Node3D.new()
var xf := Transform3D.IDENTITY
var col: StaticCollider
var parts := {}               # material -> MeshBuilder
var points: Array = []        # {id, pos (world), r, text, act}
var lamps: Array = []         # OmniLight3D, burning only when the player is near
var cars: Array = []          # {pos, yaw, rec, key}: put in one after the other when the player is near
var people: Array = []        # {pos, yaw, anim, role, key}
var doors: Array = []         # sliding doors {node, shut, open, at}
var moving: Array = []        # {node, …}: animated by the building's own tick
var inside: Array = []        # AABBs in the building's frame that count as indoors

static func mat(name: String) -> Material:
	var k := "kit_" + name
	if Mats._cache.has(k):
		return Mats._cache[k]
	if name in ["hall", "ship_in"]:
		var h := ShaderMaterial.new()
		h.shader = load("res://shaders/%s.gdshader" % name)
		Mats._cache[k] = h
		return h
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	match name:
		"matte": m.roughness = 0.85
		"gloss":
			m.roughness = 0.12
			m.metallic = 0.1
		"metal":
			m.roughness = 0.35
			m.metallic = 0.75
		"glass":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.03
			m.metallic = 0.4
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"glow":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Mats._cache[k] = m
	return m

func _init(frame: Transform3D, collider: StaticCollider) -> void:
	xf = frame
	col = collider
	root.transform = frame

var indoor := false           # the rooms of a ship: matte and gloss with their own light

func mb(name: String) -> MeshBuilder:
	if indoor and name in ["matte", "gloss"]:
		name = "ship_in"
	if not parts.has(name):
		parts[name] = MeshBuilder.new()
	return parts[name]

## a box; solid ones stop people and cars
func box(mn: Vector3, mx: Vector3, c: Color, solid := true, m := "matte") -> void:
	var b := mb(m)
	b.col = c
	var lo := Vector3(minf(mn.x, mx.x), minf(mn.y, mx.y), minf(mn.z, mx.z))
	var hi := Vector3(maxf(mn.x, mx.x), maxf(mn.y, mx.y), maxf(mn.z, mx.z))
	b.add_box(lo, hi, true)
	if solid and col != null:
		col.add_box(xf * Transform3D(Basis(), (lo + hi) * 0.5), hi - lo)

func box_t(t: Transform3D, size: Vector3, c: Color, solid := false, m := "matte") -> void:
	var b := mb(m)
	b.col = c
	b.add_box_t(t, size)
	if solid and col != null:
		col.add_box(xf * t, size)

## a floor: a flat sheet with a box under it to stand on
func flat(r: Rect2, y: float, c: Color, m := "matte", thick := 0.5) -> void:
	var b := mb(m)
	b.col = c
	b.add_quad(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), Vector3.UP)
	if col != null and thick > 0.0:
		col.add_box(xf * Transform3D(Basis(), Vector3(r.get_center().x, y - thick * 0.5, r.get_center().y)), Vector3(r.size.x, thick, r.size.y))

## a painted line or plate on the floor
func paint(r: Rect2, y: float, c: Color, m := "matte") -> void:
	flat(r, y, c, m, 0.0)

func pane(mn: Vector3, mx: Vector3, c := Color(0.55, 0.75, 0.85, 0.18), solid := true) -> void:
	box(mn, mx, c, solid, "glass")

func glow(mn: Vector3, mx: Vector3, c: Color) -> void:
	box(mn, mx, c, false, "glow")

func cyl(a: Vector3, b: Vector3, r: float, c: Color, m := "matte", segs := 10, solid := false) -> void:
	var q := mb(m)
	q.col = c
	q.add_cylinder(a, b, r, r, segs, true)
	if solid and col != null:
		col.add_box(xf * Transform3D(Basis(), (a + b) * 0.5), Vector3(r * 1.7, absf(b.y - a.y), r * 1.7))

func ball(p: Vector3, r: Vector3, c: Color, m := "matte") -> void:
	var q := mb(m)
	q.col = c
	q.add_sphere(p, r, 10, 6)

## letters; yaw 0 reads from +Z
func text(s: String, p: Vector3, size: float, c: Color, yaw := 0.0, far := 160.0, glow_ := false, width := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = s
	UIStyle.theme()
	l.font = UIStyle.title_font
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.outline_size = 0
	l.modulate = c
	l.shaded = not glow_
	l.double_sided = false
	l.position = p
	l.rotation.y = yaw
	l.visibility_range_end = far
	write(l, s, size, width)
	root.add_child(l)
	return l

## new words on a board: a long name gets smaller letters, never wider than its board
static func write(l: Label3D, s: String, size: float, width: float) -> void:
	l.text = s
	l.pixel_size = size / 96.0
	if width > 0.0:
		var w := (l.font if l.font else ThemeDB.fallback_font).get_string_size(Lang.t(s), HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x * l.pixel_size
		if w > width:
			l.pixel_size *= width / w

func lamp(p: Vector3, reach: float, power: float, c: Color) -> void:
	var o := OmniLight3D.new()
	o.position = p
	o.omni_range = reach
	o.light_energy = power
	o.light_color = c
	o.shadow_enabled = false
	o.light_specular = 0.3
	o.visible = false
	root.add_child(o)
	lamps.append(o)

func point(id: String, p: Vector3, r: float, txt: Variant, act: Callable, on := Callable()) -> void:
	points.append({"id": id, "pos": xf * p, "r": r, "text": txt, "act": act, "on": on})

func person(p: Vector3, yaw: float, anim: String, role: String, key := "") -> void:
	people.append({"pos": p, "yaw": yaw, "anim": anim, "role": role, "key": key})

func car(p: Vector3, yaw: float, rec: Dictionary, key := "") -> void:
	cars.append({"pos": p, "yaw": yaw, "rec": rec, "key": key})

## a door leaf that slides aside when somebody comes near
func slide(mn: Vector3, mx: Vector3, by: Vector3, c: Color, m := "glass", reach := 3.6) -> void:
	var b := MeshBuilder.new()
	b.col = c
	var mid := (mn + mx) * 0.5
	b.add_box(mn - mid, mx - mid, true)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit(null, mat(m))
	mi.position = mid
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	doors.append({"node": mi, "shut": mid, "open": mid + by, "at": xf * Vector3(mid.x, 0.0, mid.z), "r": reach})

## a loose mesh that the building moves itself (a robot's arm, a lift, a gate)
func part(b: MeshBuilder, p: Vector3, m := "matte", parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit(null, mat(m))
	mi.position = p
	(parent if parent != null else root).add_child(mi)
	return mi

## a square tube frame between two points
func beam(a: Vector3, b: Vector3, t: float, c: Color, m := "metal") -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	box_t(Transform3D(Basis.looking_at(d / l, up), (a + b) * 0.5), Vector3(t, t, l), c, false, m)

## a wall along X (z fixed) or along Z (x fixed) with openings [[from, to, height], …]
func wall_x(x0: float, x1: float, z: float, h: float, c: Color, holes: Array = [], t := 0.25, y0 := 0.0, m := "matte") -> void:
	var at := x0
	var list := holes.duplicate()
	list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for o in list:
		if float(o[0]) > at + 0.01:
			box(Vector3(at, y0, z - t * 0.5), Vector3(float(o[0]), h, z + t * 0.5), c, true, m)
		if float(o[2]) < h - 0.01:
			box(Vector3(float(o[0]), float(o[2]), z - t * 0.5), Vector3(float(o[1]), h, z + t * 0.5), c, true, m)
		at = float(o[1])
	if at < x1 - 0.01:
		box(Vector3(at, y0, z - t * 0.5), Vector3(x1, h, z + t * 0.5), c, true, m)

func wall_z(z0: float, z1: float, x: float, h: float, c: Color, holes: Array = [], t := 0.25, y0 := 0.0, m := "matte") -> void:
	var at := z0
	var list := holes.duplicate()
	list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for o in list:
		if float(o[0]) > at + 0.01:
			box(Vector3(x - t * 0.5, y0, at), Vector3(x + t * 0.5, h, float(o[0])), c, true, m)
		if float(o[2]) < h - 0.01:
			box(Vector3(x - t * 0.5, float(o[2]), float(o[0])), Vector3(x + t * 0.5, h, float(o[1])), c, true, m)
		at = float(o[1])
	if at < z1 - 0.01:
		box(Vector3(x - t * 0.5, y0, at), Vector3(x + t * 0.5, h, z1), c, true, m)

func plant(p: Vector3, big := false) -> void:
	var s := 1.5 if big else 1.0
	cyl(p, p + Vector3(0, 0.4 * s, 0), 0.24 * s, Color(0.85, 0.85, 0.83), "gloss", 10, true)
	for k in 7:
		var a := TAU * k / 7.0
		var q := p + Vector3(cos(a) * 0.35 * s, (1.0 + 0.25 * (k % 3)) * s, sin(a) * 0.35 * s)
		beam(p + Vector3(0, 0.4 * s, 0), q, 0.03, Color(0.24, 0.4, 0.16), "matte")
		ball(q, Vector3(0.2, 0.3, 0.2) * s, Color(0.16, 0.42 + 0.05 * (k % 3), 0.17))

func finish(far := 0.0) -> Node3D:
	for k in parts.keys():
		var b: MeshBuilder = parts[k]
		if b.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = b.commit(null, mat(k))
		mi.set_meta("kit", k)
		if k in ["glass", "glow", "hall", "ship_in"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if far > 0.0:
			mi.visibility_range_end = far
		root.add_child(mi)
	parts.clear()
	return root
