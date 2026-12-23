class_name Ship
extends Node3D
## A ship: the hull lofted from her measures, the house on it, windows that burn at night, funnel, boats, the wake. Bow at
## −Z, the water at y = 0. Everything from outside is made here; where one walks about aboard: ShipDecks.

var type := ""
var look := {}
var nm := ""
var wake: MeshInstance3D
var ramp: MeshInstance3D
var decks: ShipDecks = null
var _body: AnimatableBody3D
static var _made := {}            # type + colours -> {material: mesh}
static var _todo := {}
static var _task := -1

static func key(t: String, l: Dictionary) -> String:
	return "%s%s%s%s%d" % [t, l["hull"], l["line"], l["funnel"], hash(str(l.get("logo", "")))]

## is the mesh there? if not it is made in the background
static func ready_for(t: String, l: Dictionary) -> bool:
	var k := key(t, l)
	if _made.has(k):
		return true
	if _todo.has(k):
		if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			_commit(k)
			return _made.has(k)
		return false
	if _task < 0:
		_todo[k] = {}
		_task = WorkerThreadPool.add_task(_work.bind(k, t, l.duplicate()), false, "ship")
	return false

static func _work(k: String, t: String, l: Dictionary) -> void:
	_todo[k] = build(t, l)

static func _commit(k: String) -> void:
	var out := {}
	for m: String in _todo[k]:
		if not (_todo[k][m] as MeshBuilder).is_empty():
			out[m] = (_todo[k][m] as MeshBuilder).commit(null, win_mat() if m == "win" else BuildKit.mat(m))
	_todo.erase(k)
	if _made.size() > 14:
		_made.erase(_made.keys()[0])
	_made[k] = out

## (the game ends or a test wants it at once)
static func finish_work() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	for k: String in _todo.keys():
		_commit(k)

static func create(t: String, l: Dictionary, name_: String) -> Ship:
	var k := key(t, l)
	if not _made.has(k):
		finish_work()
	if not _made.has(k):
		_todo[k] = build(t, l)
		_commit(k)
	var s := Ship.new()
	s.type = t
	s.look = l
	s.nm = name_
	for m: String in _made[k]:
		var mi := MeshInstance3D.new()
		mi.mesh = _made[k][m]
		mi.set_meta("kit", m)
		if m in ["win", "glass", "glow"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(mi)
	s._letters()
	s._wake()
	return s

static func win_mat() -> ShaderMaterial:
	if not Mats._cache.has("ship_win"):
		var sh := Shader.new()
		sh.code = """shader_type spatial;
uniform float night = 0.0;
void fragment(){
	ALBEDO = vec3(0.05, 0.08, 0.11);
	ROUGHNESS = 0.08; METALLIC = 0.5;
	EMISSION = COLOR.rgb * COLOR.a * night * 1.3;
}"""
		var m := ShaderMaterial.new()
		m.shader = sh
		Mats._cache["ship_win"] = m
	return Mats._cache["ship_win"]

# ------------------------------------------------------------------ measures
static func half_deck(sp: Dictionary, u: float) -> float:
	var full := 0.2 if sp["kind"] != "yacht" else 0.42
	return float(sp["w"]) * 0.5 * minf(1.0, pow(clampf(u, 0.0, 1.0) / full + 0.0001, 0.58)) * (1.0 - 0.07 * smoothstep(0.88, 1.0, u))

static func half_water(sp: Dictionary, u: float) -> float:
	return float(sp["w"]) * 0.5 * minf(1.0, pow(maxf(u - 0.035, 0.0) / (0.27 if sp["kind"] != "yacht" else 0.5), 0.72)) * (1.0 - 0.14 * smoothstep(0.86, 1.0, u))

static func deck_y(sp: Dictionary, u: float) -> float:
	return float(sp["h"]) + (2.6 if sp["kind"] in ["liner", "cargo"] else 1.3) * pow(clampf(1.0 - u / 0.2, 0.0, 1.0), 1.6)

## the house: where the deck is cut open under it (z0, z1, half its width)
static func house(t: String) -> Array:
	var l: float = Sea.TYPES[t]["l"]
	var hw: float = Sea.TYPES[t]["w"] * 0.5
	match Sea.kind(t):
		"liner": return [-0.31 * l, 0.42 * l, hw - 3.5]
		"ferry": return [-0.32 * l, 0.38 * l, hw - 0.8]
		"yacht": return [-0.2 * l, 0.22 * l, hw - 1.1]
	return [0.36 * l, 0.46 * l, hw - 2.0]

# ------------------------------------------------------------------ the mesh
static func build(t: String, l: Dictionary) -> Dictionary:
	var k := {}
	for m: String in ["matte", "gloss", "win", "glass", "glow"]:
		k[m] = MeshBuilder.new()
	var sp: Dictionary = Sea.TYPES[t]
	_hull(k, t, sp, l)
	match String(sp["kind"]):
		"liner": _liner(k, t, sp, l)
		"ferry": _ferry(k, t, sp, l)
		"yacht": _yacht(k, t, sp, l)
		"cargo": _cargo(k, sp, l)
	return k

static func _hull(k: Dictionary, t: String, sp: Dictionary, l: Dictionary) -> void:
	var b: MeshBuilder = k["gloss"]
	var d: MeshBuilder = k["matte"]
	var ln: float = sp["l"]
	var hull := Color(String(l["hull"]))
	var line := Color(String(l["line"]))
	var teak := Color(0.62, 0.45, 0.29) if sp["kind"] != "cargo" and sp["kind"] != "ferry" else Color(0.25, 0.4, 0.33)
	var draft := 7.0 if sp["kind"] in ["liner", "cargo"] else (4.0 if sp["kind"] == "ferry" else 2.4)
	var us := [0.0, 0.012, 0.03, 0.055, 0.085, 0.12, 0.16, 0.2, 0.25, 0.31, 0.38, 0.46, 0.56, 0.66, 0.76, 0.86, 0.92, 0.96, 1.0]
	var hs := house(t)
	var rows := []
	for u: float in us:
		var yd := deck_y(sp, u)
		var wd := half_deck(sp, u)
		var ww := half_water(sp, u)
		var row := []
		for y: float in [-draft, -draft * 0.55, 0.0, 0.45, yd - 1.9, yd - 1.25, yd]:
			var w := ww * (0.55 if y <= -draft + 0.01 else (0.93 if y < -0.1 else 1.0))
			if y > 0.0:
				w = lerpf(ww, wd, pow(y / yd, 0.85))
			row.append(Vector3(w, y, -ln * 0.5 + u * ln - (1.0 - pow(clampf(y / yd, 0.0, 1.0), 0.8)) * -minf(ln * 0.028, 5.0) * clampf(1.0 - u / 0.1, 0.0, 1.0)))
		rows.append(row)
	var cs := [Color(0.42, 0.12, 0.1), Color(0.42, 0.12, 0.1), Color(0.12, 0.13, 0.15), hull, line, hull]
	for i in rows.size() - 1:
		for j in 6:
			var p0: Vector3 = rows[i][j]
			var p1: Vector3 = rows[i + 1][j]
			var p2: Vector3 = rows[i + 1][j + 1]
			var p3: Vector3 = rows[i][j + 1]
			var n := (p1 - p0).cross(p3 - p0)
			if n.length_squared() < 1e-8:
				n = (p2 - p1).cross(p3 - p1)
			n = n.normalized()
			if n.x < 0.0:
				n = -n
			b.col = cs[j]
			b.add_quad(p0, p1, p2, p3, n)
			var f := Vector3(-1, 1, 1)
			b.add_quad(p0 * f, p1 * f, p2 * f, p3 * f, n * f)
		# the deck, open under the house
		var a: Vector3 = rows[i][6]
		var c: Vector3 = rows[i + 1][6]
		d.col = teak
		var parts := [[a.z, c.z]]
		if c.z > float(hs[0]) and a.z < float(hs[1]):
			parts = [[a.z, minf(c.z, maxf(a.z, float(hs[0])))], [maxf(a.z, float(hs[0])), minf(c.z, float(hs[1]))], [maxf(a.z, minf(c.z, float(hs[1]))), c.z]]
		for q: Array in parts:
			if float(q[1]) - float(q[0]) < 0.01:
				continue
			var e0 := a.lerp(c, (float(q[0]) - a.z) / (c.z - a.z))
			var e1 := a.lerp(c, (float(q[1]) - a.z) / (c.z - a.z))
			var mid := (float(q[0]) + float(q[1])) * 0.5
			var inn := float(hs[2]) if mid > float(hs[0]) and mid < float(hs[1]) else 0.0
			for sd: float in [-1.0, 1.0]:
				if e0.x > inn or e1.x > inn:
					d.add_quad(Vector3(sd * minf(inn, e0.x), e0.y, e0.z), Vector3(sd * e0.x, e0.y, e0.z), Vector3(sd * e1.x, e1.y, e1.z), Vector3(sd * minf(inn, e1.x), e1.y, e1.z), Vector3.UP)
	var last: Array = rows[-1]
	for j2 in 6:
		b.col = cs[j2]
		var q0: Vector3 = last[j2]
		var q1: Vector3 = last[j2 + 1]
		b.add_quad(Vector3(-q0.x, q0.y, q0.z), q0, q1, Vector3(-q1.x, q1.y, q1.z), Vector3(0, 0, 1))
	# rails: posts would be thousands; a pane and a hand rail all round where people walk
	if sp["kind"] != "cargo":
		for i3 in range(1 if sp["kind"] == "yacht" else 4, rows.size() - 1):
			var r0: Vector3 = rows[i3][6]
			var r1: Vector3 = rows[i3 + 1][6]
			for sd2: float in [-1.0, 1.0]:
				rail(k, Vector3(sd2 * (r0.x - 0.12), r0.y, r0.z), Vector3(sd2 * (r1.x - 0.12), r1.y, r1.z))
		var e: Vector3 = last[6]
		rail(k, Vector3(-e.x + 0.12, e.y, e.z - 0.12), Vector3(e.x - 0.12, e.y, e.z - 0.12))
	# the doors for people in both sides
	var gd: Vector3 = door(t, 1.0)
	for sd3: float in [-1.0, 1.0]:
		var x := sd3 * (gd.x + 0.03)
		b.col = Color(0.1, 0.12, 0.14)
		var dw := 4.0 if sp["kind"] == "ferry" else 1.4
		b.add_quad(Vector3(x, gd.y, gd.z - dw), Vector3(x, gd.y, gd.z + dw), Vector3(x, gd.y + (4.4 if sp["kind"] == "ferry" else 2.5), gd.z + dw), Vector3(x, gd.y + (4.4 if sp["kind"] == "ferry" else 2.5), gd.z - dw), Vector3(sd3, 0, 0))

## glass and a hand rail between two points of a deck
static func rail(k: Dictionary, a: Vector3, b: Vector3) -> void:
	var up := Vector3(0, 1.05, 0)
	var n := (b - a).cross(up).normalized()
	var g: MeshBuilder = k["glass"]
	g.col = Color(0.6, 0.78, 0.85, 0.22)
	g.add_quad(a, b, b + up, a + up, n)
	var m: MeshBuilder = k["gloss"]
	m.col = Color(0.82, 0.84, 0.86)
	var d := b - a
	if d.length() > 0.05:
		m.add_box_t(Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), (a + b) * 0.5 + up), Vector3(0.08, 0.07, d.length()))

## the sill of the door in the side `sd` (−1 port, 1 starboard)
static func door(t: String, sd: float) -> Vector3:
	var sp: Dictionary = Sea.TYPES[t]
	match String(sp["kind"]):
		"liner": return Vector3(sd * float(sp["w"]) * 0.5, 6.0, 0.0)
		"ferry": return Vector3(sd * float(sp["w"]) * 0.5, 2.6, 14.0)
		"yacht": return Vector3(sd * (float(sp["w"]) * 0.5), float(sp["h"]), float(sp["l"]) * 0.3)
	return Vector3(sd * float(sp["w"]) * 0.5, 9.0, float(sp["l"]) * 0.34)

static func _b(b: MeshBuilder, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, c: Color) -> void:
	b.col = c
	b.add_box(Vector3(x0, y0, z0), Vector3(x1, y1, z1), true)

static var _r := RandomNumberGenerator.new()
static func _lit(r: RandomNumberGenerator, share: float) -> Color:
	return Color(1.0, 0.82 + r.randf() * 0.15, 0.55 + r.randf() * 0.3, (0.5 + r.randf() * 0.5) if r.randf() < share else 0.0)

## a row of windows in both sides of a wall x = ±hw
static func _wins(k: Dictionary, hw: float, z0: float, z1: float, y0: float, y1: float, step: float, w: float, share := 0.55) -> void:
	var b: MeshBuilder = k["win"]
	var r := RandomNumberGenerator.new()
	r.seed = int(y0 * 100.0 + z0)
	var z := z0 + step * 0.5
	while z < z1 - step * 0.3:
		for sd: float in [-1.0, 1.0]:
			b.col = _lit(r, share)
			b.add_quad(Vector3(sd * (hw + 0.03), y0, z - w * 0.5), Vector3(sd * (hw + 0.03), y0, z + w * 0.5), Vector3(sd * (hw + 0.03), y1, z + w * 0.5), Vector3(sd * (hw + 0.03), y1, z - w * 0.5), Vector3(sd, 0, 0))
		z += step

## a band of windows across the front (sgn −1) or the back
static func _front(k: Dictionary, hw: float, z: float, y0: float, y1: float, sgn: float, step := 2.6) -> void:
	var b: MeshBuilder = k["win"]
	var n := maxi(int(hw * 2.0 / step), 1)
	var w := hw * 2.0 / n
	var r := RandomNumberGenerator.new()
	r.seed = int(y0 * 77.0 + z)
	for i in n:
		b.col = _lit(r, 0.5)
		var x := -hw + w * i
		b.add_quad(Vector3(x + 0.12, y0, z + sgn * 0.03), Vector3(x + w - 0.12, y0, z + sgn * 0.03), Vector3(x + w - 0.12, y1, z + sgn * 0.03), Vector3(x + 0.12, y1, z + sgn * 0.03), Vector3(0, 0, sgn))

## the walls of a box without its top and bottom (rooms are inside), the roof apart
static func _walls(b: MeshBuilder, hw: float, z0: float, z1: float, y0: float, y1: float, c: Color, front := 0.0, roof := true) -> void:
	b.col = c
	for sd: float in [-1.0, 1.0]:
		b.add_quad(Vector3(sd * hw, y0, z0), Vector3(sd * hw, y0, z1), Vector3(sd * hw, y1, z1), Vector3(sd * hw, y1, z0 + front), Vector3(sd, 0, 0))
	b.add_quad(Vector3(-hw, y0, z0), Vector3(hw, y0, z0), Vector3(hw, y1, z0 + front), Vector3(-hw, y1, z0 + front), Vector3(0, front, -(y1 - y0)).normalized())
	b.add_quad(Vector3(-hw, y0, z1), Vector3(hw, y0, z1), Vector3(hw, y1, z1), Vector3(-hw, y1, z1), Vector3(0, 0, 1))
	if roof:
		b.add_quad(Vector3(-hw, y1, z0 + front), Vector3(hw, y1, z0 + front), Vector3(hw, y1, z1), Vector3(-hw, y1, z1), Vector3.UP)

static func _funnel(k: Dictionary, l: Dictionary, x: float, y0: float, y1: float, z0: float, z1: float, lean := 5.0) -> void:
	var b: MeshBuilder = k["gloss"]
	for q: Array in [[0.0, 0.28, Color("f4f4f2")], [0.28, 0.82, Color(String(l["funnel"]))], [0.82, 1.0, Color(0.08, 0.08, 0.09)]]:
		b.col = q[2]
		var a0 := lerpf(y0, y1, q[0])
		var a1 := lerpf(y0, y1, q[1])
		var s0 := lean * float(q[0])
		var s1 := lean * float(q[1])
		var w0 := x * (1.0 - 0.25 * float(q[0]))
		var w1 := x * (1.0 - 0.25 * float(q[1]))
		for sd: float in [-1.0, 1.0]:
			b.add_quad(Vector3(sd * w0, a0, z0 + s0), Vector3(sd * w0, a0, z1 + s0), Vector3(sd * w1, a1, z1 + s1), Vector3(sd * w1, a1, z0 + s1), Vector3(sd, 0.1, 0).normalized())
		b.add_quad(Vector3(-w0, a0, z0 + s0), Vector3(w0, a0, z0 + s0), Vector3(w1, a1, z0 + s1), Vector3(-w1, a1, z0 + s1), Vector3(0, 0.2, -1).normalized())
		b.add_quad(Vector3(-w0, a0, z1 + s0), Vector3(w0, a0, z1 + s0), Vector3(w1, a1, z1 + s1), Vector3(-w1, a1, z1 + s1), Vector3(0, -0.1, 1).normalized())
	b.col = Color(0.08, 0.08, 0.09)
	var wt := x * 0.75
	b.add_quad(Vector3(-wt, y1, z0 + lean), Vector3(wt, y1, z0 + lean), Vector3(wt, y1, z1 + lean), Vector3(-wt, y1, z1 + lean), Vector3.UP)
	if l.has("logo"):
		var at := (y0 + y1) * 0.5 + (y1 - y0) * 0.05
		for sd2: float in [-1.0, 1.0]:
			var h := (y1 - y0) * 0.2
			var i := 0
			for q2: Array in BrandLogo.polys(l["logo"]):
				i += 1
				b.col = q2[1]
				var pl: PackedVector2Array = q2[0]
				var ids := Geometry2D.triangulate_polygon(pl)
				for t3 in range(0, ids.size(), 3):
					var v := []
					for o in 3:
						var p := pl[ids[t3 + o]]
						var yy := at + p.y * h
						var kk := (yy - y0) / (y1 - y0)
						v.append(Vector3(sd2 * (x * (1.0 - 0.25 * kk) + 0.02 + 0.012 * i), yy, (z0 + z1) * 0.5 + lean * kk - p.x * h * sd2))
					b.add_tri(v[0], v[1], v[2], Vector3(sd2, 0, 0))

## orange boats in a row under the upper decks
static func _boats(k: Dictionary, x: float, y: float, z0: float, z1: float, n: int) -> void:
	var b: MeshBuilder = k["gloss"]
	for i in n:
		var z := lerpf(z0, z1, (i + 0.5) / n)
		for sd: float in [-1.0, 1.0]:
			b.col = Color(0.95, 0.42, 0.08)
			b.add_sphere(Vector3(sd * x, y, z), Vector3(1.35, 1.1, 4.2), 10, 6)
			_b(b, sd * x - 1.1, y - 0.1, z - 3.0, sd * x + 1.1, y + 0.1, z + 3.0, Color(0.95, 0.95, 0.95))
			for dz: float in [-3.0, 3.0]:
				_b(b, sd * x - 0.1 - sd * 0.0, y + 0.8, z + dz - 0.1, sd * x + 0.1, y + 1.9, z + dz + 0.1, Color(0.8, 0.8, 0.8))

const WHITE := Color(0.95, 0.955, 0.96)

static func _liner(k: Dictionary, t: String, sp: Dictionary, l: Dictionary) -> void:
	var g: MeshBuilder = k["gloss"]
	var L: float = sp["l"]
	var hw: float = sp["w"] * 0.5
	var hs := house(t)
	var h: float = sp["h"]
	var z0: float = hs[0]
	var z1: float = hs[1]
	# port holes in the hull
	_wins(k, hw - 0.25, -L * 0.3, L * 0.42, 3.4, 4.3, 3.4, 0.9, 0.6)
	_wins(k, hw - 0.1, -L * 0.3, -3.0, 6.9, 8.4, 3.0, 1.7, 0.6)
	_wins(k, hw - 0.1, 3.0, L * 0.42, 6.9, 8.4, 3.0, 1.7, 0.6)
	# the promenade deck: big panes
	_walls(g, float(hs[2]), z0, z1, h, h + 3.2, WHITE, 1.0, false)
	_wins(k, float(hs[2]), z0 + 1.0, -2.2, h + 0.7, h + 2.7, 3.0, 2.6, 0.9)
	_wins(k, float(hs[2]), 2.2, z1 - 1.0, h + 0.7, h + 2.7, 3.0, 2.6, 0.9)
	# four decks of cabins with balconies
	var c0 := z0 + 4.0
	var c1 := z1 - 5.0
	var cw := hw - 0.9
	for d in 4:
		var y := h + 3.2 + d * 3.0
		var s := d * 1.6
		_walls(g, cw, c0 + s, c1 - s * 1.4, y, y + 3.0, WHITE, 1.2 if d == 3 else 0.8, d == 3)
		_b(g, -hw - 0.15, y - 0.2, c0 + s, hw + 0.15, y + 0.005, c1 - s * 1.4, WHITE) if d != 0 else _slabs(g, hw, cw, y, c0, c1)
		_wins(k, cw, c0 + s + 2.0, c1 - s * 1.4 - 1.0, y + 0.3, y + 2.5, 3.0, 2.5, 0.5)
		_front(k, cw, c0 + s + 0.35, y + 1.0, y + 2.3, -1.0)
		var z := c0 + s + 2.0
		while z < c1 - s * 1.4 - 0.5:
			for sd: float in [-1.0, 1.0]:
				_b(g, sd * cw, y + 0.1, z - 0.05, sd * (hw + 0.1), y + 2.9, z + 0.05, WHITE)
			z += 3.0
		for sd2: float in [-1.0, 1.0]:
			(k["glass"] as MeshBuilder).col = Color(0.45, 0.65, 0.75, 0.35)
			(k["glass"] as MeshBuilder).add_quad(Vector3(sd2 * (hw + 0.12), y + 0.12, c0 + s + 1.0), Vector3(sd2 * (hw + 0.12), y + 0.12, c1 - s * 1.4 - 1.0), Vector3(sd2 * (hw + 0.12), y + 1.1, c1 - s * 1.4 - 1.0), Vector3(sd2 * (hw + 0.12), y + 1.1, c0 + s + 1.0), Vector3(sd2, 0, 0))
	_boats(k, hw + 0.2, h + 1.7, z0 + 12.0, z1 - 12.0, 6 if L > 180.0 else 4)
	# the lido on top
	var y2 := h + 15.2
	var l0 := c0 + 5.0
	var l1 := c1 - 7.0
	var m: MeshBuilder = k["matte"]
	m.col = Color(0.66, 0.5, 0.33)
	m.add_quad(Vector3(-cw, y2 + 0.02, l0), Vector3(cw, y2 + 0.02, l0), Vector3(cw, y2 + 0.02, l1), Vector3(-cw, y2 + 0.02, l1), Vector3.UP)
	for sd3: float in [-1.0, 1.0]:
		rail(k, Vector3(sd3 * (cw - 0.1), y2, l0), Vector3(sd3 * (cw - 0.1), y2, l1))
	rail(k, Vector3(-cw + 0.1, y2, l1 - 0.1), Vector3(cw - 0.1, y2, l1 - 0.1))
	# the bridge with its wings
	_walls(g, hw + 1.2, l0 - 1.0, l0 + 6.0, y2, y2 + 3.4, WHITE, 1.4)
	_front(k, hw + 1.0, l0 - 0.75, y2 + 1.2, y2 + 2.8, -1.0, 2.2)
	_wins(k, hw + 1.2, l0 + 0.8, l0 + 5.6, y2 + 1.2, y2 + 2.8, 2.2, 1.8, 0.9)
	# the mast, the radar domes, the funnel
	(k["gloss"] as MeshBuilder).col = WHITE
	g.add_cylinder(Vector3(0, y2 + 3.4, l0 + 4.0), Vector3(0, y2 + 13.0, l0 + 6.0), 0.7, 0.25, 8, true)
	for q: Vector3 in [Vector3(-4, y2 + 4.6, l0 + 3.5), Vector3(4, y2 + 4.6, l0 + 3.5)]:
		g.add_sphere(q, Vector3.ONE * 1.3, 10, 7)
	var f0 := l1 - 26.0
	_walls(g, hw - 5.0, f0 - 3.0, f0 + 13.0, y2, y2 + 3.0, WHITE)
	_funnel(k, l, hw * 0.3, y2 + 3.0, y2 + 15.0, f0, f0 + 9.0)
	# bow: windlasses and a helipad ring
	_b(m, -3.0, deck_y(sp, 0.1), -L * 0.42, -1.4, deck_y(sp, 0.1) + 1.1, -L * 0.42 + 1.6, Color(0.3, 0.32, 0.34))
	_b(m, 1.4, deck_y(sp, 0.1), -L * 0.42, 3.0, deck_y(sp, 0.1) + 1.1, -L * 0.42 + 1.6, Color(0.3, 0.32, 0.34))

## the lowest slab is the roof over the promenade: only its rim, for one looks up at it
static func _slabs(g: MeshBuilder, hw: float, cw: float, y: float, z0: float, z1: float) -> void:
	_b(g, -hw - 0.15, y - 0.2, z0, hw + 0.15, y + 0.005, z1, WHITE)

static func _ferry(k: Dictionary, t: String, sp: Dictionary, l: Dictionary) -> void:
	var g: MeshBuilder = k["gloss"]
	var m: MeshBuilder = k["matte"]
	var L: float = sp["l"]
	var hw: float = sp["w"] * 0.5
	var hs := house(t)
	var h: float = sp["h"]
	var w: float = hs[2]
	_wins(k, hw - 0.15, -L * 0.26, L * 0.4, 5.6, 6.6, 5.5, 2.2, 0.8)
	_walls(g, w, hs[0], hs[1], h, h + 3.4, WHITE, 1.6)
	_wins(k, w, float(hs[0]) + 2.0, float(hs[1]) - 1.0, h + 0.8, h + 2.5, 2.9, 2.6, 0.95)
	_front(k, w, float(hs[0]) + 0.75, h + 1.2, h + 2.5, -1.0)
	_front(k, w, hs[1], h + 0.9, h + 2.4, 1.0)
	_b(g, -hw + 0.5, h + 3.3, float(hs[0]) + 1.0, hw - 0.5, h + 3.55, float(hs[1]) + 5.0, WHITE)
	var y := h + 3.56
	m.col = Color(0.25, 0.4, 0.33)
	m.add_quad(Vector3(-hw + 0.6, y, float(hs[0]) + 2.0), Vector3(hw - 0.6, y, float(hs[0]) + 2.0), Vector3(hw - 0.6, y, float(hs[1]) + 4.9), Vector3(-hw + 0.6, y, float(hs[1]) + 4.9), Vector3.UP)
	for sd: float in [-1.0, 1.0]:
		rail(k, Vector3(sd * (hw - 0.65), y, float(hs[0]) + 11.0), Vector3(sd * (hw - 0.65), y, float(hs[1]) + 4.8))
	rail(k, Vector3(-hw + 0.65, y, float(hs[1]) + 4.8), Vector3(hw - 0.65, y, float(hs[1]) + 4.8))
	# the bridge right in front
	_walls(g, hw + 0.6, float(hs[0]) + 2.0, float(hs[0]) + 10.0, y, y + 3.2, WHITE, 1.3)
	_front(k, hw + 0.4, float(hs[0]) + 2.55, y + 1.2, y + 2.6, -1.0, 2.0)
	_wins(k, hw + 0.6, float(hs[0]) + 3.6, float(hs[0]) + 9.6, y + 1.2, y + 2.6, 2.0, 1.7, 0.9)
	g.col = WHITE
	g.add_cylinder(Vector3(0, y + 3.2, float(hs[0]) + 7.0), Vector3(0, y + 9.5, float(hs[0]) + 8.0), 0.4, 0.15, 8, true)
	for sd2: float in [-1.0, 1.0]:
		var n := {"hull": l["hull"], "line": l["line"], "funnel": l["funnel"]}
		if l.has("logo"):
			n["logo"] = l["logo"]
		var kk := {"gloss": MeshBuilder.new()}
		_funnel(kk, n, 1.7, y, y + 7.5, float(hs[1]) - 12.0, float(hs[1]) - 6.5, 2.0)
		(kk["gloss"] as MeshBuilder).transform_from(0, Transform3D(Basis(), Vector3(sd2 * (hw - 3.2), 0, 0)))
		_merge(g, kk["gloss"])
	_boats(k, hw + 0.1, h + 1.7, float(hs[0]) + 12.0, float(hs[1]) - 14.0, 2)
	# the big door in the stern
	g.col = Color(0.15, 0.17, 0.2)
	g.add_quad(Vector3(-hw * 0.6, 2.2, L * 0.5 + 0.05), Vector3(hw * 0.6, 2.2, L * 0.5 + 0.05), Vector3(hw * 0.6, 7.4, L * 0.5 + 0.05), Vector3(-hw * 0.6, 7.4, L * 0.5 + 0.05), Vector3(0, 0, 1))
	for x: float in [-hw * 0.3, 0.0, hw * 0.3]:
		_b(g, x - 0.1, 2.2, L * 0.5 + 0.02, x + 0.1, 7.4, L * 0.5 + 0.14, Color(0.85, 0.7, 0.1))

static func _merge(a: MeshBuilder, b: MeshBuilder) -> void:
	var o := a.verts.size()
	a.verts.append_array(b.verts)
	a.norms.append_array(b.norms)
	a.uvs.append_array(b.uvs)
	a.cols.append_array(b.cols)
	for i in b.idx:
		a.idx.append(i + o)

static func _yacht(k: Dictionary, t: String, sp: Dictionary, l: Dictionary) -> void:
	var g: MeshBuilder = k["gloss"]
	var L: float = sp["l"]
	var hw: float = sp["w"] * 0.5
	var hs := house(t)
	var h: float = sp["h"]
	_wins(k, hw - 0.12, -L * 0.14, L * 0.24, 1.7, 2.6, 4.2, 2.9, 0.7)
	# the saloon: a band of dark glass, the roof reaches back over the terrace
	var w: float = hs[2]
	_walls(g, w, hs[0], hs[1], h, h + 2.75, WHITE, 3.0)
	_wins(k, w, float(hs[0]) + 3.2, float(hs[1]) - 0.4, h + 0.7, h + 2.25, 2.4, 2.32, 0.9)
	var y := h + 2.75
	_b(g, -hw + 0.4, y - 0.02, float(hs[0]) + 3.2, hw - 0.4, y + 0.22, L * 0.32, WHITE)
	var m: MeshBuilder = k["matte"]
	m.col = Color(0.62, 0.45, 0.29)
	m.add_quad(Vector3(-hw + 0.5, y + 0.23, float(hs[0]) + 3.4), Vector3(hw - 0.5, y + 0.23, float(hs[0]) + 3.4), Vector3(hw - 0.5, y + 0.23, L * 0.32 - 0.1), Vector3(-hw + 0.5, y + 0.23, L * 0.32 - 0.1), Vector3.UP)
	for sd: float in [-1.0, 1.0]:
		rail(k, Vector3(sd * (hw - 0.55), y + 0.22, L * 0.03), Vector3(sd * (hw - 0.55), y + 0.22, L * 0.32 - 0.2))
	rail(k, Vector3(-hw + 0.55, y + 0.22, L * 0.32 - 0.2), Vector3(hw - 0.55, y + 0.22, L * 0.32 - 0.2))
	# the wheelhouse on it, an arch with the radar
	_walls(g, w - 0.7, float(hs[0]) + 5.0, L * 0.03, y + 0.22, y + 2.7, WHITE, 2.6)
	_front(k, w - 0.9, float(hs[0]) + 6.2, y + 1.2, y + 2.3, -1.0, 1.7)
	_wins(k, w - 0.7, float(hs[0]) + 7.4, L * 0.03 - 0.4, y + 1.1, y + 2.3, 2.0, 1.9, 0.9)
	_b(g, -w + 0.4, y + 2.7, float(hs[0]) + 7.4, w - 0.4, y + 2.88, L * 0.12, WHITE)
	g.col = Color(String(l["funnel"]))
	for sd2: float in [-1.0, 1.0]:
		g.add_cylinder(Vector3(sd2 * (w - 1.0), y + 2.88, L * 0.05), Vector3(sd2 * 0.7, y + 5.0, L * 0.075), 0.28, 0.2, 8, true)
	_b(g, -1.0, y + 4.9, L * 0.06, 1.0, y + 5.1, L * 0.095, WHITE)
	g.col = WHITE
	g.add_sphere(Vector3(0, y + 5.6, L * 0.075), Vector3.ONE * 0.6, 10, 7)
	if t == "yacht_xl":
		m.col = Color(0.22, 0.24, 0.27)
		m.add_cylinder(Vector3(0, h + 0.4, -L * 0.3), Vector3(0, h + 0.62, -L * 0.3), 4.6, 4.6, 28, true)
		_b(m, -0.9, h + 0.63, -L * 0.3 - 1.4, -0.6, h + 0.65, -L * 0.3 + 1.4, Color.WHITE)
		_b(m, 0.6, h + 0.63, -L * 0.3 - 1.4, 0.9, h + 0.65, -L * 0.3 + 1.4, Color.WHITE)
		_b(m, -0.6, h + 0.63, -L * 0.3 - 0.15, 0.6, h + 0.65, -L * 0.3 + 0.15, Color.WHITE)

static func _cargo(k: Dictionary, sp: Dictionary, l: Dictionary) -> void:
	var g: MeshBuilder = k["gloss"]
	var m: MeshBuilder = k["matte"]
	var L: float = sp["l"]
	var hw: float = sp["w"] * 0.5
	var h: float = sp["h"]
	_walls(g, hw - 1.0, L * 0.36, L * 0.44, h, h + 17.0, WHITE)
	for f in 5:
		_front(k, hw - 1.4, L * 0.36, h + 1.0 + f * 3.0, h + 2.1 + f * 3.0, -1.0, 2.4)
		_wins(k, hw - 1.0, L * 0.36 + 0.5, L * 0.44 - 0.5, h + 1.0 + f * 3.0, h + 2.1 + f * 3.0, 2.4, 1.2, 0.5)
	_walls(g, hw + 0.8, L * 0.36 - 0.6, L * 0.36 + 5.0, h + 17.0, h + 20.0, WHITE, 0.8)
	_front(k, hw + 0.6, L * 0.36 - 0.3, h + 18.0, h + 19.4, -1.0, 2.2)
	_funnel(k, l, 2.6, h, h + 20.0, L * 0.455, L * 0.455 + 5.0, 0.5)
	# cell guides between the bays
	for z: float in bays(L):
		_b(m, -hw + 1.0, h, z + 6.3, hw - 1.0, h + 1.4, z + 6.7, Color(0.35, 0.36, 0.38))

## the middles of the bays of containers along the ship
static func bays(L: float) -> Array:
	var out := []
	var z := -L * 0.36
	while z < L * 0.36 - 9.0:
		out.append(z)
		z += 13.4
	return out

# ------------------------------------------------------------------ the node
func _letters() -> void:
	var sp: Dictionary = Sea.TYPES[type]
	UIStyle.theme()
	var size := {"liner": 2.6, "ferry": 2.4, "yacht": 0.9, "cargo": 2.6}[sp["kind"]] as float
	var c := Color("14284f") if Color(String(look["hull"])).get_luminance() > 0.45 else Color.WHITE
	var u := 0.24 if sp["kind"] != "yacht" else 0.72
	var y := deck_y(sp, u) - (3.4 if sp["kind"] != "yacht" else 1.75)
	if sp["kind"] == "ferry":
		size = 2.0
	for sd: float in [-1.0, 1.0]:
		var w := lerpf(half_water(sp, u), half_deck(sp, u), pow(y / deck_y(sp, u), 0.85)) + 0.14
		_word(nm.to_upper(), Vector3(sd * w, y, -float(sp["l"]) * 0.5 + u * float(sp["l"])), PI * 0.5 * sd, size, c, 1200.0)
	_word(nm.to_upper(), Vector3(0, deck_y(sp, 1.0) - (3.0 if sp["kind"] != "yacht" else 1.6), float(sp["l"]) * 0.5 + 0.1), 0.0, size * 0.5, c, 500.0)
	if sp["kind"] == "ferry" and look.has("name"):
		for sd2: float in [-1.0, 1.0]:
			_word(String(look["name"]).to_upper(), Vector3(sd2 * (float(sp["w"]) * 0.5 + 0.06), 4.1, 24.0 if sd2 < 0.0 else 30.0), PI * 0.5 * sd2, 1.9, Color(String(look["line"])), 900.0)

func _word(s: String, p: Vector3, yaw: float, size: float, c: Color, far: float) -> void:
	var l := Label3D.new()
	l.text = s
	l.font = UIStyle.title_font
	l.font_size = 64
	l.pixel_size = size / 64.0
	l.outline_size = 0
	l.modulate = c
	l.shaded = true
	l.double_sided = false
	l.position = p
	l.rotation.y = yaw
	l.visibility_range_end = far
	l.set_meta("name", true)
	add_child(l)

func _wake() -> void:
	var sp: Dictionary = Sea.TYPES[type]
	var L: float = sp["l"]
	var w: float = sp["w"] * 0.5
	var b := MeshBuilder.new()
	var len_ := L * 2.4
	for sd: float in [-1.0, 1.0]:
		b.col = Color(1, 1, 1, 0.75)
		# the bow wave runs out to both sides
		var pts := [[-L * 0.47, 0.0, 0.8], [-L * 0.3, w * 1.02, w * 1.02 + 2.5], [L * 0.1, w * 1.1, w * 1.1 + 5.0], [L * 0.5, w * 1.25, w * 1.25 + 9.0]]
		for i in pts.size() - 1:
			_strip(b, pts[i], pts[i + 1], sd, 0.7 - 0.2 * i, 0.5 - 0.2 * i)
	var n := 8
	for i2 in n:
		var a := float(i2) / n
		var c := float(i2 + 1) / n
		var o := b.vcount()
		for q: Array in [[a, 0.0], [a, 1.0], [c, 1.0], [c, 0.0]]:
			var half := w * (0.75 + 0.9 * float(q[0]))
			b.col = Color(1, 1, 1, 0.62 * (1.0 - float(q[0])))
			b.add_vert(Vector3(lerpf(-half, half, q[1]), 0.12, L * 0.47 + float(q[0]) * len_), Vector3.UP, Vector2(q[1], q[0]))
		b.idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
	wake = MeshInstance3D.new()
	if not Mats._cache.has("wake"):
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment(){
	float a = n(wp.xz * 0.55 + TIME * 0.4) * 0.6 + n(wp.xz * 1.7 - TIME * 0.6) * 0.5;
	ALBEDO = vec3(0.93, 0.97, 1.0); ROUGHNESS = 0.9; SPECULAR = 0.1;
	ALPHA = clamp(COLOR.a * smoothstep(0.25, 0.8, a) * 1.2, 0.0, 0.9);
}"""
		var m := ShaderMaterial.new()
		m.shader = sh
		Mats._cache["wake"] = m
	wake.mesh = b.commit(null, Mats._cache["wake"])
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.visibility_range_end = 2600.0
	wake.visible = false
	add_child(wake)

func _strip(b: MeshBuilder, p: Array, q: Array, sd: float, a0: float, a1: float) -> void:
	var o := b.vcount()
	for v: Array in [[p[1], p[0], a0], [p[2], p[0], 0.0], [q[2], q[0], 0.0], [q[1], q[0], a1]]:
		b.col = Color(1, 1, 1, v[2])
		b.add_vert(Vector3(sd * float(v[0]), 0.14, v[1]), Vector3.UP, Vector2.ZERO)
	b.idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])

func set_speed(v: float) -> void:
	wake.visible = v > 2.0
	if wake.visible:
		wake.scale = Vector3(1.0, 1.0, clampf(v / 12.0, 0.35, 1.2))

## the way from the quay (at the height `qy`, `gap` metres from the side) into the ship
func set_ramp(sd: float, qy: float, gap := 2.0) -> void:
	if sd == 0.0:
		if ramp != null:
			ramp.visible = false
		return
	if ramp == null or float(ramp.get_meta("sd")) != sd or float(ramp.get_meta("qy")) != qy:
		if ramp != null:
			ramp.queue_free()
		var d := door(type, sd)
		var b := MeshBuilder.new()
		var fer: bool = Sea.kind(type) == "ferry"
		var hw := 3.2 if fer else 1.0
		var run := maxf(absf(d.y - qy) * 2.4, gap + 2.5)
		var a := Vector3(d.x - sd * 0.3, d.y, d.z)
		var e := Vector3(d.x + sd * run, qy + 0.05, d.z)
		var mid := (a + e) * 0.5
		var dir := (e - a).normalized()
		b.col = Color(0.35, 0.37, 0.4)
		b.add_box_t(Transform3D(Basis(Vector3(0, 0, 1), atan2(dir.y, dir.x)), mid - Vector3(0, 0.08, 0)), Vector3(a.distance_to(e), 0.14, hw * 2.0))
		b.col = Color(0.95, 0.75, 0.1)
		for s: float in [-1.0, 1.0]:
			for h: float in ([0.55, 1.05] if not fer else [0.35]):
				b.add_box_t(Transform3D(Basis(Vector3(0, 0, 1), atan2(dir.y, dir.x)), mid + Vector3(0, h, s * hw)), Vector3(a.distance_to(e), 0.06, 0.06))
			for i in 5:
				var p := a.lerp(e, i / 4.0) + Vector3(0, 0, s * hw)
				b.add_box(p + Vector3(-0.03, 0, -0.03), p + Vector3(0.03, 1.05 if not fer else 0.38, 0.03))
		ramp = MeshInstance3D.new()
		ramp.mesh = b.commit(null, BuildKit.mat("matte"))
		ramp.set_meta("sd", sd)
		ramp.set_meta("qy", qy)
		add_child(ramp)
	ramp.visible = true

## the foot of the gangway on the quay, in the frame of the ship
func foot(sd: float, qy: float) -> Vector3:
	var d := door(type, sd)
	return Vector3(d.x + sd * (maxf(absf(d.y - qy) * 2.4, 4.5) + 1.2), qy, d.z)

## something solid for boats and swimmers, only while the player is near
func solid(on: bool) -> void:
	if on == (_body != null):
		return
	if not on:
		_body.queue_free()
		_body = null
		return
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	var sp: Dictionary = Sea.TYPES[type]
	var L: float = sp["l"]
	for q: Array in [[Vector3(0, float(sp["h"]) * 0.5 - 2.0, L * 0.1), Vector3(float(sp["w"]) * 0.98, float(sp["h"]) + 4.0, L * 0.8)], [Vector3(0, float(sp["h"]) * 0.5 - 1.0, -L * 0.38), Vector3(float(sp["w"]) * 0.55, float(sp["h"]) + 2.0, L * 0.18)]]:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = q[1]
		c.shape = s
		c.position = q[0]
		_body.add_child(c)
	add_child(_body)
