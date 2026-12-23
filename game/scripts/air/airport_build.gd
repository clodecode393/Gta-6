class_name AirportBuild
extends RefCounted
## The terminal of an airport in the airport's own frame: the street in front at z < 0, the hall with check-in 0…44,
## security and the stairs behind it, upstairs the shops and the gates 44…90, the apron behind the glass at z = 90,
## arrivals and the luggage belts below. One plan for all, but every airport has its own roof, materials, colours and
## (mirrored or not) order of things. The hall comes in parts, one a frame, when somebody comes near.

const F0 := 0.15
const F1 := 4.6
const PARTS := ["front", "check", "tickets", "control", "claim", "up", "shops", "lounge", "gates", "wings"]
const GLASS := Color(0.62, 0.8, 0.9, 0.13)
const DARK := Color(0.16, 0.17, 0.2)
const WHITE := Color(0.95, 0.95, 0.94)
const STEEL := Color(0.62, 0.65, 0.7)

## roof: its shape; top / under: its colours; wall, floor, up (floor upstairs), wood; acc the colour of the signs; flip: mirrored
const THEME := {
	"": {"roof": "wave", "top": Color(0.78, 0.8, 0.83), "under": Color(0.9, 0.91, 0.93), "wall": Color(0.86, 0.87, 0.89), "floor": Color(0.7, 0.71, 0.73), "up": Color(0.36, 0.42, 0.52),
		"wood": Color(0.62, 0.45, 0.3), "acc": Color(0.98, 0.55, 0.13), "sign": Color(0.07, 0.2, 0.42), "flip": 1.0, "hotel": "Отель «Транзит»", "cafe": "Кофейня «Взлёт»", "gift": "Сувениры Сан-Мирадо", "tree": "palm"},
	"aurora": {"roof": "fold", "top": Color(0.22, 0.2, 0.32), "under": Color(0.3, 0.27, 0.42), "wall": Color(0.74, 0.74, 0.8), "floor": Color(0.44, 0.44, 0.52), "up": Color(0.24, 0.22, 0.34),
		"wood": Color(0.35, 0.33, 0.42), "acc": Color(0.2, 0.95, 0.88), "sign": Color(0.2, 0.1, 0.36), "flip": -1.0, "hotel": "Капсула-отель «Орбита»", "cafe": "Кофейня «Полюс»", "gift": "Гаджеты Авроры", "tree": "cube"},
	"sapphire": {"roof": "vault", "top": Color(0.93, 0.94, 0.95), "under": Color(0.97, 0.97, 0.96), "wall": Color(0.95, 0.94, 0.91), "floor": Color(0.86, 0.83, 0.77), "up": Color(0.2, 0.34, 0.5),
		"wood": Color(0.78, 0.66, 0.42), "acc": Color(0.9, 0.74, 0.35), "sign": Color(0.05, 0.16, 0.36), "flip": 1.0, "hotel": "Отель «Перламутр»", "cafe": "Кафе «Устрица»", "gift": "Жемчуг и сувениры", "tree": "palm"},
	"palma": {"roof": "thatch", "top": Color(0.56, 0.42, 0.24), "under": Color(0.62, 0.44, 0.26), "wall": Color(0.9, 0.84, 0.7), "floor": Color(0.74, 0.56, 0.4), "up": Color(0.55, 0.38, 0.24),
		"wood": Color(0.5, 0.33, 0.18), "acc": Color(0.98, 0.82, 0.25), "sign": Color(0.07, 0.35, 0.24), "flip": -1.0, "hotel": "Гостиница «Гамак»", "cafe": "Бар «Кокос»", "gift": "Лавка «Алоха»", "tree": "palm"},
	"fuego": {"roof": "slant", "top": Color(0.17, 0.16, 0.17), "under": Color(0.3, 0.25, 0.24), "wall": Color(0.36, 0.34, 0.35), "floor": Color(0.3, 0.29, 0.3), "up": Color(0.42, 0.16, 0.12),
		"wood": Color(0.42, 0.26, 0.18), "acc": Color(1.0, 0.42, 0.18), "sign": Color(0.3, 0.05, 0.04), "flip": 1.0, "hotel": "Отель «Пемза»", "cafe": "Кофейня «Эспрессо-вулкан»", "gift": "Камни и лава", "tree": "none"},
}

static func theme(id: String) -> Dictionary:
	return THEME[id]

# ------------------------------------------------------------------ the roof
static func roof_y(kind: String, x: float, z: float) -> float:
	match kind:
		"wave": return 11.8 + 3.0 * sin(clampf((z + 10.0) / 110.0, 0.0, 1.0) * PI) + 0.9 * sin(x / 26.0)
		"fold": return 11.6 + 2.6 * absf(fposmod(x / 15.0, 2.0) - 1.0) + 0.02 * z
		"vault":
			var u := fposmod(x, 30.0) / 15.0 - 1.0
			return 11.0 + 4.6 * sqrt(maxf(1.0 - u * u, 0.0))
		"thatch": return 11.0 + 7.0 * (1.0 - absf(z - 45.0) / 56.0)
	return 10.8 + 5.0 * (z + 10.0) / 110.0

static func _xs(kind: String, a: float, b: float) -> Array:
	var st: float = {"wave": 7.5, "fold": 15.0, "vault": 2.5, "thatch": 30.0}.get(kind, 30.0)
	var out := [a]
	var x: float = (floorf(a / st) + 1.0) * st
	while x < b - 0.01:
		out.append(x)
		x += st
	out.append(b)
	return out

static func _zs(kind: String) -> Array:
	return {"wave": [-10.0, 2.0, 14.0, 26.0, 38.0, 50.0, 62.0, 74.0, 86.0, 100.0], "thatch": [-10.0, 45.0, 100.0]}.get(kind, [-10.0, 100.0])

static func _roof(mb: MeshBuilder, kind: String, x0: float, x1: float, dy: float, under: bool, c: Color, z0 := -10.0) -> void:
	mb.col = c
	var xs := _xs(kind, x0, x1)
	var zs := _zs(kind)
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var za := maxf(zs[j], z0)
			if zs[j + 1] <= za:
				continue
			var a := Vector3(xs[i], roof_y(kind, xs[i], za) + dy, za)
			var b := Vector3(xs[i + 1], roof_y(kind, xs[i + 1] - 0.001, za) + dy, za)
			var d := Vector3(xs[i], roof_y(kind, xs[i], zs[j + 1]) + dy, zs[j + 1])
			var e := Vector3(xs[i + 1], roof_y(kind, xs[i + 1] - 0.001, zs[j + 1]) + dy, zs[j + 1])
			var n := (d - a).cross(b - a).normalized()
			if under:
				mb.add_quad(a, b, e, d, -n if n.y > 0.0 else n)
			else:
				mb.add_quad(a, b, e, d, n if n.y > 0.0 else -n)

## what is always there: {root, walls (gone once the hall is up)}
static func far(a: Dictionary) -> Dictionary:
	var th := theme(a["id"])
	var hw := float(a["w"]) * 0.5
	var root := Node3D.new()
	root.transform = a["frame"]
	var kind := String(th["roof"])
	var mb := MeshBuilder.new()
	_roof(mb, kind, -hw - 5.0, hw + 5.0, 0.55, false, th["top"])
	# the edge of the roof
	mb.col = (th["top"] as Color).darkened(0.25)
	var xs := _xs(kind, -hw - 5.0, hw + 5.0)
	for i in xs.size() - 1:
		for z: float in [-10.0, 100.0]:
			var y0 := roof_y(kind, xs[i], z)
			var y1 := roof_y(kind, xs[i + 1] - 0.001, z)
			mb.add_quad(Vector3(xs[i], y0 - 0.3, z), Vector3(xs[i + 1], y1 - 0.3, z), Vector3(xs[i + 1], y1 + 0.6, z), Vector3(xs[i], y0 + 0.6, z), Vector3(0, 0, -1 if z < 0.0 else 1))
	var zs := _zs(kind)
	for j in zs.size() - 1:
		for x: float in [-hw - 5.0, hw + 5.0]:
			var x2 := x + (0.001 if x < 0.0 else -0.001)
			var q0 := roof_y(kind, x2, zs[j])
			var q1 := roof_y(kind, x2, zs[j + 1])
			mb.add_quad(Vector3(x, q0 - 0.3, zs[j]), Vector3(x, q1 - 0.3, zs[j + 1]), Vector3(x, q1 + 0.6, zs[j + 1]), Vector3(x, q0 + 0.6, zs[j]), Vector3(-1 if x < 0.0 else 1, 0, 0))
	if kind != "vault":
		pass
	var roof := MeshInstance3D.new()
	roof.mesh = mb.commit(null, BuildKit.mat("matte"))
	root.add_child(roof)
	# the solid blocks of the wings
	var glassy := func(x0: float, x1: float, z0: float, z1: float, top: float, tint: Color) -> MeshInstance3D:
		var w := MeshBuilder.new()
		w.use_uv2 = true
		w.col = tint
		w.uv2 = Vector2(0.3, WorldGen.BS.GLASS)
		w.add_box(Vector3(x0, 0, z0), Vector3(x1, top, z1), false, true, 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = w.commit(null, Mats.get_mat("building"))
		root.add_child(mi)
		return mi
	var tint: Color = (th["wall"] as Color).lerp(Color(0.4, 0.55, 0.65), 0.5)
	if hw > 91.0:
		for sd: float in [-1.0, 1.0]:
			glassy.call(minf(sd * 90.3, sd * hw), maxf(sd * 90.3, sd * hw), 0.0, 43.8, 10.9, tint)
	var walls := glassy.call(-90.0 if hw > 91.0 else -hw, 90.0 if hw > 91.0 else hw, 0.4, 89.6, 10.9, tint) as MeshInstance3D
	var wings: MeshInstance3D = null
	if hw > 91.0:
		wings = glassy.call(-hw, hw, 44.0, 89.5, 10.9, tint)
	# the name on the front
	var l := _name(String(PORT_SIGN[a["id"]]), th)
	l.position = Vector3(0, roof_y(kind, 0.0, -10.0) + 2.6, -9.5)
	root.add_child(l)
	return {"root": root, "walls": walls, "wings": wings}

const PORT_SIGN := {"": "АЭРОПОРТ САН-МИРАДО", "aurora": "AURORA CITY INTERNATIONAL", "sapphire": "SAPPHIRE BAY", "palma": "АЛОХА, ПАЛЬМЕЙРА!", "fuego": "ПОРТО-НЕГРО"}

static func _name(s: String, th: Dictionary) -> Label3D:
	var l := Label3D.new()
	UIStyle.theme()
	l.text = s
	l.font = UIStyle.title_font
	l.font_size = 128
	l.pixel_size = 3.0 / 128.0
	l.outline_size = 0
	l.modulate = th["acc"]
	l.shaded = false
	l.double_sided = true
	l.rotation.y = PI
	l.visibility_range_end = 900.0
	return l

# ------------------------------------------------------------------ the hall
static func build(a: Dictionary, part: String, col: StaticCollider, air: Object) -> BuildKit:
	var k := BuildKit.new(a["frame"], col)
	var th := theme(a["id"])
	k.set_meta("part", part)
	match part:
		"front": _front(k, a, th)
		"check": _check(k, a, th, air)
		"tickets": _tickets(k, a, th, air)
		"control": _control(k, a, th, air)
		"claim": _claim(k, a, th, air)
		"up": _up(k, a, th)
		"shops": _shops(k, a, th, air)
		"lounge": _lounge(k, a, th, air)
		"gates": _gates(k, a, th, air)
		"wings": _wings(k, a, th)
	return k

static func _h(k: BuildKit, mn: Vector3, mx: Vector3, c: Color, solid := true) -> void:
	k.box(mn, mx, c, solid, "hall")

## a shining strip or screen
static func _g(k: BuildKit, mn: Vector3, mx: Vector3, c: Color) -> void:
	k.box(mn, mx, Color(c.r, c.g, c.b, 0.0), false, "hall")

static func _sheet(k: BuildKit, r: Rect2, y: float, c: Color, up := true) -> void:
	var b := k.mb("hall")
	b.col = c
	b.add_quad(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), Vector3.UP if up else Vector3.DOWN)

static func _solid(k: BuildKit, mn: Vector3, mx: Vector3) -> int:
	return k.col.add_box(k.xf * Transform3D(Basis(), (mn + mx) * 0.5), (mx - mn).abs())

## a wall whose top follows the roof; holes [[from, to, height]]
static func _glass_x(k: BuildKit, x0: float, x1: float, z: float, y0: float, kind: String, holes: Array, frame: Color) -> void:
	var at := x0
	while at < x1 - 0.01:
		var to := minf((floorf(at / 7.5 + 0.001) + 1.0) * 7.5, x1)
		var top := minf(roof_y(kind, at, z), roof_y(kind, to - 0.001, z))
		var cut := []
		for h: Array in holes:
			if float(h[0]) < to - 0.01 and float(h[1]) > at + 0.01:
				cut.append([h[0], h[1], y0 + float(h[2])])      # (the wall counts heights from the ground)
		if cut.is_empty():
			k.pane(Vector3(at, y0, z - 0.04), Vector3(to, top + 0.6, z + 0.04), GLASS, false)
		else:
			k.wall_x(at, to, z, top + 0.6, GLASS, cut, 0.08, y0, "glass")
		k.box(Vector3(at - 0.09, y0, z - 0.14), Vector3(at + 0.09, top + 0.3, z + 0.14), frame, false)
		at = to
	for lv: float in [y0 + 3.4, y0 + 6.6]:
		if lv < 11.0:
			k.box(Vector3(x0, lv, z - 0.1), Vector3(x1, lv + 0.14, z + 0.1), frame, false)
	# solid all along, open only in the doorways
	var list := holes.duplicate()
	list.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var x := x0
	for h2: Array in list + [[x1, x1, 0.0]]:
		if float(h2[0]) > x + 0.01:
			_solid(k, Vector3(x, y0, z - 0.12), Vector3(h2[0], 11.5, z + 0.12))
		if float(h2[2]) > 0.0:
			_solid(k, Vector3(h2[0], y0 + float(h2[2]), z - 0.12), Vector3(h2[1], 11.5, z + 0.12))
		x = float(h2[1])

## a pair of glass leaves that slides aside
static func _doors(k: BuildKit, x: float, z: float, w: float, y: float, h := 3.0) -> void:
	k.slide(Vector3(x - w * 0.5, y, z - 0.05), Vector3(x, y + h, z + 0.05), Vector3(-w * 0.46, 0, 0), Color(0.6, 0.8, 0.9, 0.3), "glass", 4.5)
	k.slide(Vector3(x, y, z - 0.05), Vector3(x + w * 0.5, y + h, z + 0.05), Vector3(w * 0.46, 0, 0), Color(0.6, 0.8, 0.9, 0.3), "glass", 4.5)
	k.box(Vector3(x - w * 0.5 - 0.15, y, z - 0.18), Vector3(x - w * 0.5, y + h + 0.2, z + 0.18), DARK, false)
	k.box(Vector3(x + w * 0.5, y, z - 0.18), Vector3(x + w * 0.5 + 0.15, y + h + 0.2, z + 0.18), DARK, false)
	k.box(Vector3(x - w * 0.5 - 0.15, y + h, z - 0.18), Vector3(x + w * 0.5 + 0.15, y + h + 0.25, z + 0.18), DARK, false)

## a sign that hangs in the hall and can be read from both sides
static func _sign(k: BuildKit, s: String, p: Vector3, w: float, th: Dictionary, both := true, yaw := 0.0, h := 0.62) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	k.box_t(t, Vector3(w, h, 0.12), th["sign"], false, "hall")
	k.box_t(t * Transform3D(Basis(), Vector3(0, -h * 0.5 - 0.03, 0)), Vector3(w, 0.05, 0.13), Color((th["acc"] as Color).r, (th["acc"] as Color).g, (th["acc"] as Color).b, 0.0), false, "hall")
	for f in (2 if both else 1):
		var y2 := yaw + PI * f
		k.text(s, p + Vector3(sin(y2), 0, cos(y2)) * 0.07, h * 0.58, Color(1, 1, 1), y2, 70.0, true, w - 0.4)

static func _bench(k: BuildKit, p: Vector3, n: int, face: float, c: Color) -> void:
	# seats in a row along x that look towards z = face (+1 / -1)
	k.box(p + Vector3(-n * 0.33, 0.3, -0.05), p + Vector3(n * 0.33, 0.36, 0.05), STEEL, false, "hall")
	for e: float in [-1.0, 1.0]:
		k.box(p + Vector3(e * n * 0.27 - 0.04, 0, -0.25), p + Vector3(e * n * 0.27 + 0.04, 0.32, 0.25), STEEL, false, "hall")
	for i in n:
		var x := p.x + (i - (n - 1) * 0.5) * 0.66
		k.box(Vector3(x - 0.29, p.y + 0.38, p.z - 0.24), Vector3(x + 0.29, p.y + 0.45, p.z + 0.24), c, false, "hall")
		k.box(Vector3(x - 0.29, p.y + 0.45, p.z - face * 0.24), Vector3(x + 0.29, p.y + 0.95, p.z - face * 0.3), c, false, "hall")
	_solid(k, p + Vector3(-n * 0.33, 0, -0.3), p + Vector3(n * 0.33, 0.45, 0.3))

static func _tree(k: BuildKit, p: Vector3, th: Dictionary) -> void:
	_h(k, p + Vector3(-0.8, 0, -0.8), p + Vector3(0.8, 0.55, 0.8), (th["wall"] as Color).darkened(0.15))
	match String(th["tree"]):
		"palm":
			var top := p + Vector3(0.25, 4.0, 0)
			k.cyl(p + Vector3(0, 0.5, 0), top, 0.13, Color(0.5, 0.38, 0.25), "hall", 7)
			for i in 9:
				var an := TAU * i / 9.0
				var o := Vector3(cos(an), 0, sin(an))
				var m := top + o * 1.1 + Vector3(0, 0.35, 0)
				var e := top + o * 2.0 + Vector3(0, -0.5, 0)
				var sd := Vector3(-o.z, 0, o.x) * 0.22
				var b := k.mb("hall")
				b.col = Color(0.2, 0.46 + 0.04 * (i % 3), 0.2)
				for f: float in [1.0, -1.0]:
					b.add_quad(top - sd * 0.3, top + sd * 0.3, m + sd, m - sd, Vector3(0, f, 0))
					b.add_quad(m - sd, m + sd, e + sd * 0.2, e - sd * 0.2, Vector3(0, f, 0))
		"cube":
			_h(k, p + Vector3(-0.6, 0.55, -0.6), p + Vector3(0.6, 1.9, 0.6), Color(0.16, 0.42, 0.24), false)
			_g(k, p + Vector3(-0.82, 0.5, -0.82), p + Vector3(0.82, 0.56, 0.82), th["acc"])
		_:
			for i2 in 5:
				var q := p + Vector3(cos(i2 * 1.3) * 0.4, 0.6 + 0.25 * (i2 % 3), sin(i2 * 1.3) * 0.4)
				k.ball(q, Vector3(0.35, 0.3 + 0.1 * (i2 % 2), 0.35), Color(0.2, 0.18, 0.18), "hall")
			_g(k, p + Vector3(-0.3, 1.0, -0.3), p + Vector3(0.3, 1.06, 0.3), th["acc"])

static func _screen(k: BuildKit, p: Vector3, w: float, h: float, yaw: float, c := Color(0.04, 0.09, 0.17)) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	k.box_t(t, Vector3(w + 0.1, h + 0.1, 0.08), DARK, false, "hall")
	k.box_t(t * Transform3D(Basis(), Vector3(0, 0, 0.045)), Vector3(w, h, 0.01), Color(c.r, c.g, c.b, 0.0), false, "hall")

# ------------------------------------------------------------------ the street front
static func _front(k: BuildKit, a: Dictionary, th: Dictionary) -> void:
	var hw := float(a["w"]) * 0.5
	var kind := String(th["roof"])
	var fr := (th["wall"] as Color).darkened(0.35)
	_glass_x(k, -90.0, 90.0, 0.0, 0.0, kind, [[-47.5, -42.5, 3.2], [-2.5, 2.5, 3.2], [42.5, 47.5, 3.2]], fr)
	for x: float in [-45.0, 0.0, 45.0]:
		_doors(k, x, 0.0, 5.0, F0)
	# the floor of the hall
	_sheet(k, Rect2(-90, 0, 180, 44), F0, th["floor"])
	_solid(k, Vector3(-90, F0 - 0.6, -0.2), Vector3(90, F0, 44))
	k.paint(Rect2(-90, -8, 180, 8.0), F0 - 0.02, Color(0.62, 0.62, 0.6))
	_solid(k, Vector3(-90, F0 - 0.6, -8), Vector3(90, F0 - 0.02, 0))
	k.box_t(Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0, F0 - 0.31, -9.6)), Vector3(180, 0.5, 3.6), Color(0.6, 0.6, 0.58), true)
	# a coloured way from the doors to security
	k.box(Vector3(-0.9, F0, 3), Vector3(0.9, F0 + 0.01, 44), (th["acc"] as Color).lerp(th["floor"], 0.35), false, "hall")
	# columns under the roof, benches, trees
	for x2: float in [-75.0, -45.0, -15.0, 15.0, 45.0, 75.0]:
		for z: float in [18.0]:
			var x3 := x2
			var top := roof_y(kind, x3, z)
			k.cyl(Vector3(x3, F0, z), Vector3(x3, top + 0.4, z), 0.42, th["wood"] if kind == "thatch" else (th["wall"] as Color), "hall", 12, true)
			if kind == "wave" or kind == "thatch":
				for e: float in [-1.0, 1.0]:
					k.beam(Vector3(x3, top - 2.6, z), Vector3(x3 + e * 4.0, roof_y(kind, x3 + e * 4.0, z + 1.0) + 0.3, z + 1.0), 0.28, th["wood"] if kind == "thatch" else (th["wall"] as Color), "hall")
			_g(k, Vector3(x3 - 0.44, F0 + 2.6, z - 0.44), Vector3(x3 + 0.44, F0 + 2.68, z + 0.44), th["acc"])
	for x4: float in [-60.0, -30.0, 30.0, 60.0]:
		_tree(k, Vector3(x4, F0, 6.0), th)
	for x5: float in [-22.0, 22.0]:
		for z2: float in [5.2, 6.6]:
			_bench(k, Vector3(x5, F0, z2), 6, -1.0 if z2 < 6.0 else 1.0, (th["sign"] as Color).lerp(Color.WHITE, 0.15))
	# the ceiling with its lamps
	var b := k.mb("hall")
	_roof(b, kind, -hw - 5.0, hw + 5.0, 0.0, true, th["under"])
	var li := -84.0
	while li <= 84.0:
		var pts := _zs(kind)
		for j in pts.size() - 1:
			var z0 := maxf(pts[j], 1.0)
			var z1 := minf(pts[j + 1], 89.0)
			if z1 <= z0:
				continue
			b.col = Color(1.0, 0.98, 0.93, 0.0) if kind != "fold" else Color(0.3, 0.95, 0.95, 0.0)
			b.add_quad(Vector3(li - 0.22, roof_y(kind, li, z0) - 0.08, z0), Vector3(li + 0.22, roof_y(kind, li, z0) - 0.08, z0), Vector3(li + 0.22, roof_y(kind, li, z1) - 0.08, z1), Vector3(li - 0.22, roof_y(kind, li, z1) - 0.08, z1), Vector3.DOWN)
		li += 12.0
	# the side walls of the hall
	for sd: float in [-1.0, 1.0]:
		_h(k, Vector3(sd * 90.0 - 0.2, 0, 0), Vector3(sd * 90.0 + 0.2, 13.5 if kind != "slant" else 12.4, 44), th["wall"])
		if hw < 91.0:
			k.box(Vector3(sd * 90.2, 0, 0), Vector3(sd * 90.45, 11.0, 90), th["wall"], false)
	# lettering for those who come by the street
	k.text("ВЫЛЕТ", Vector3(float(th["flip"]) * -45.0, 4.2, -0.3), 0.9, th["acc"], PI, 160.0, true)
	k.text("ПРИЛЁТ", Vector3(float(th["flip"]) * 45.0, 4.2, -0.3), 0.9, th["acc"], PI, 160.0, true)
	k.text("ВХОД", Vector3(0, 4.2, -0.3), 0.9, th["acc"], PI, 160.0, true)
	k.inside.append(AABB(Vector3(-90, -1, 0), Vector3(180, 16, 90)))

# ------------------------------------------------------------------ check-in
## the middle of the desks of every airline: [code, x]
static func desks(th: Dictionary) -> Array:
	var out := []
	var i := 0
	for al: String in Air.LINES:
		if al == "MY" or al.begins_with("J") or i > 4:
			continue          # (the airline of the player is served at the desk of «Мирадо Эйр»)
		out.append([al, float(th["flip"]) * (-79.0 + i * 15.2)])
		i += 1
	return out

static func _check(k: BuildKit, _a: Dictionary, th: Dictionary, air: Object) -> void:
	var m := float(th["flip"])
	# the wall behind the desks; the luggage goes through it
	_h(k, Vector3(m * -87.0, F0, 33.6), Vector3(m * -10.0, F1 - 0.1, 43.8), th["wall"])
	k.box(Vector3(m * -87.0, F1 - 0.1, 33.4), Vector3(m * -10.0, F1 + 0.05, 43.9), (th["wood"] as Color), false, "hall")
	for i in 5:
		_tree(k, Vector3(m * (-80.0 + i * 15.5), F1 + 0.05, 40.0), th)
	_sign(k, "РЕГИСТРАЦИЯ", Vector3(m * -48.0, 7.4, 28.0), 9.0, th, true, 0.0, 1.0)
	for d: Array in desks(th):
		var li: Dictionary = Air.LINES[d[0]]
		var x: float = d[1]
		_h(k, Vector3(x - 6.6, F1 - 1.4, 33.45), Vector3(x + 6.6, F1 - 0.25, 33.6), li["tail"], false)
		_g(k, Vector3(x - 6.6, F1 - 1.5, 33.4), Vector3(x + 6.6, F1 - 1.42, 33.6), li["line"])
		k.text(String(li["name"]).to_upper(), Vector3(x, F1 - 0.82, 33.42), 0.62, Color.WHITE, PI, 90.0, true, 11.0)
		for i2 in 4:
			var dx := x - 4.8 + i2 * 3.2
			var first := i2 == (0 if m > 0.0 else 3)
			_h(k, Vector3(dx - 0.75, F0, 29.7), Vector3(dx + 0.75, F0 + 1.08, 30.35), (li["tail"] as Color) if not first else Color(0.7, 0.56, 0.28))
			_h(k, Vector3(dx - 0.85, F0 + 1.08, 29.6), Vector3(dx + 0.85, F0 + 1.14, 30.45), WHITE, false)
			_screen(k, Vector3(dx - 0.35, F0 + 1.4, 30.2), 0.45, 0.3, 0.2, Color(0.1, 0.3, 0.5))
			# the belt beside the desk takes the bags to the wall
			_h(k, Vector3(dx + 0.95, F0, 29.6), Vector3(dx + 1.95, F0 + 0.32, 33.5), STEEL)
			_h(k, Vector3(dx + 1.05, F0 + 0.32, 29.7), Vector3(dx + 1.85, F0 + 0.36, 33.5), DARK, false)
			_screen(k, Vector3(dx, F0 + 2.75, 30.1), 1.9, 0.6, PI, Color(0.05, 0.1, 0.2) if not first else Color(0.3, 0.2, 0.04))
			k.text("%s %d" % ["ПЕРВЫЙ / БИЗНЕС" if first else "ЭКОНОМ", i2 + 1], Vector3(dx, F0 + 2.75, 30.0), 0.2, Color(1, 0.9, 0.6) if first else Color(0.75, 0.9, 1), PI, 32.0, true, 1.8)
			k.cyl(Vector3(dx, F0 + 3.05, 30.1), Vector3(dx, F0 + 3.6, 30.1), 0.03, STEEL, "hall", 5)
			if i2 == 1 or first:
				k.people.append({"pos": Vector3(dx, F0, 31.1), "yaw": 0.0, "anim": "idle", "role": "agent", "key": "ag%s%d" % [d[0], i2], "al": d[0]})
		# ropes for the queue
		for q in 3:
			var qx := x - 3.0 + q * 3.2
			for z: float in [24.0, 27.6]:
				k.cyl(Vector3(qx, F0, z), Vector3(qx, F0 + 0.95, z), 0.03, STEEL, "hall", 6)
				k.cyl(Vector3(qx, F0, z), Vector3(qx, F0 + 0.03, z), 0.17, STEEL, "hall", 10)
			_h(k, Vector3(qx - 0.012, F0 + 0.84, 24.0), Vector3(qx + 0.012, F0 + 0.9, 27.6), li["line"], false)
		if air != null:
			k.point("desk_" + String(d[0]), Vector3(x, F0, 28.4), 6.0, air.desk_text.bind(String(d[0])), air.desk.bind(String(d[0])), air.at_desk.bind(x, 25.6, 29.6))

# ------------------------------------------------------------------ tickets, information, café, hotel, meeting people
static func _tickets(k: BuildKit, a: Dictionary, th: Dictionary, air: Object) -> void:
	var m := float(th["flip"])
	var x0 := m * 14.0
	var x1 := m * 40.0
	_h(k, Vector3(x0, F0, 37.0), Vector3(x1, F1 - 0.1, 43.8), th["wall"])
	k.box(Vector3(x0, F1 - 0.1, 36.8), Vector3(x1, F1 + 0.05, 43.9), th["wood"], false, "hall")
	_sign(k, "АВИАКАССЫ", Vector3((x0 + x1) * 0.5, 3.75, 36.9), 12.0, th, false, PI, 0.9)
	_h(k, Vector3(x0 + m * 2.0, F0, 33.2), Vector3(x1 - m * 2.0, F0 + 1.1, 33.9), th["wood"])
	_h(k, Vector3(x0 + m * 1.9, F0 + 1.1, 33.1), Vector3(x1 - m * 1.9, F0 + 1.16, 34.0), WHITE, false)
	for i in 3:
		var x := x0 + m * (6.0 + i * 7.0)
		_screen(k, Vector3(x - 0.8, F0 + 1.42, 33.7), 0.5, 0.34, 0.15, Color(0.1, 0.3, 0.5))
		k.people.append({"pos": Vector3(x, F0, 34.6), "yaw": 0.0, "anim": "idle" if i != 1 else "phone", "role": "agent", "key": "tk%d" % i, "al": "MR"})
	for i2 in 4:
		_screen(k, Vector3(x0 + m * (4.0 + i2 * 6.0), 2.45, 36.88), 3.6, 1.3, PI, Color(0.03, 0.2, 0.3))
		var to: String = Air.PORTS[(i2 + (1 if Air.PORTS.find(a["id"]) <= i2 else 0)) % 5]
		k.text(String(Air.PORT_NAME[to]), Vector3(x0 + m * (4.0 + i2 * 6.0), 2.45, 36.8), 0.42, Color(1, 0.95, 0.8), PI, 40.0, true, 3.3)
	k.point("tickets", Vector3((x0 + x1) * 0.5, F0, 32.3), 12.0, "Купить авиабилет", air.tickets.bind(), air.at_desk.bind((x0 + x1) * 0.5, 31.0, 33.2, 10.5))
	# machines: tickets and check-in without a queue
	for i3 in 4:
		var xk := m * (17.0 + i3 * 2.6)
		_h(k, Vector3(xk - 0.35, F0, 19.75), Vector3(xk + 0.35, F0 + 1.05, 20.25), th["sign"])
		k.box_t(Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(xk, F0 + 1.35, 20.0)), Vector3(0.6, 0.7, 0.08), DARK, false, "hall")
		k.box_t(Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(xk, F0 + 1.35, 19.95)), Vector3(0.5, 0.58, 0.03), Color(0.15, 0.5, 0.75, 0.0), false, "hall")
	_sign(k, "Самостоятельная регистрация", Vector3(m * 20.9, 3.0, 20.2), 5.2, th, true, 0.0, 0.5)
	k.point("kiosk", Vector3(m * 20.9, F0, 18.9), 5.0, air.kiosk_text, air.kiosk, air.at_desk.bind(m * 20.9, 17.6, 19.7, 5.0))
	# information: a round desk
	var ip := Vector3(m * -11.0, F0, 11.0)
	k.cyl(ip, ip + Vector3(0, 1.05, 0), 1.7, th["sign"], "hall", 18, true)
	k.cyl(ip + Vector3(0, 1.05, 0), ip + Vector3(0, 1.12, 0), 1.85, WHITE, "hall", 18)
	k.cyl(ip + Vector3(0, 2.6, 0), ip + Vector3(0, 3.3, 0), 1.2, th["acc"], "hall", 18)
	for f in 2:
		k.text("i", ip + Vector3(0, 2.95, 1.22 if f == 0 else -1.22), 0.6, Color.WHITE, PI * f, 60.0, true)
	k.people.append({"pos": ip + Vector3(0, 0.0, 0), "yaw": 0.0, "anim": "idle", "role": "agent", "key": "info", "al": "MR", "lift": 0.25})
	k.point("info", ip, 3.0, "Справочная", air.info)
	# the café by the window
	_cafe(k, Vector3(m * 80.0, F0, 14.0), m, th, air)
	# the desk of the airport hotel, its lift goes to the rooms
	var hx := m * -88.0
	_h(k, Vector3(m * -85.6, F0, 8.0), Vector3(m * -84.8, F0 + 1.1, 15.0), th["wood"])
	_h(k, Vector3(m * -89.7, F0, 5.0), Vector3(m * -89.5, F0 + 3.6, 18.0), (th["sign"] as Color), false)
	k.text(String(th["hotel"]), Vector3(m * -89.4, 3.1, 11.5), 0.62, th["acc"], m * PI * 0.5, 60.0, true, 11.0)
	_h(k, Vector3(m * -89.7, F0, 19.5), Vector3(m * -89.45, F0 + 2.4, 21.6), STEEL, false)
	_h(k, Vector3(m * -89.5, F0, 20.52), Vector3(m * -89.42, F0 + 2.4, 20.58), DARK, false)
	k.people.append({"pos": Vector3(m * -86.6, F0, 11.5), "yaw": -m * PI * 0.5, "anim": "idle", "role": "agent", "key": "hot", "al": "SF"})
	k.point("hotel", Vector3(m * -84.0, F0, 11.5), 3.4, "Снять номер в отеле при аэропорте", air.hotel)
	_bench(k, Vector3(m * -80.0, F0, 3.2), 5, 1.0, th["wood"])
	# where the passengers come out: a rail, people with name boards
	var ax := m * 68.0
	_sign(k, "ПРИЛЁТ", Vector3(ax, 4.0, 43.6), 6.0, th, false, PI, 0.9)
	for sd: float in [-1.0, 1.0]:
		k.cyl(Vector3(ax + sd * 4.5, F0 + 1.0, 34.0), Vector3(ax + sd * 4.5, F0 + 1.0, 43.6), 0.04, STEEL, "hall", 6)
		for z: float in [34.0, 38.8, 43.4]:
			k.cyl(Vector3(ax + sd * 4.5, F0, z), Vector3(ax + sd * 4.5, F0 + 1.0, z), 0.04, STEEL, "hall", 6)
		_solid(k, Vector3(ax + sd * 4.5 - 0.06, F0, 34.0), Vector3(ax + sd * 4.5 + 0.06, F0 + 1.05, 43.6))
	for i4 in 4:
		var px := ax + (-6.0 if i4 % 2 == 0 else 6.0) + (0.4 if i4 > 1 else 0.0)
		k.people.append({"pos": Vector3(px, F0, 35.6 + i4 * 1.5), "yaw": -PI * 0.5 if i4 % 2 == 0 else PI * 0.5, "anim": ["idle", "wave", "phone", "idle"][i4], "role": "meet", "key": "meet%d" % i4})
	# taxis, lost luggage
	_h(k, Vector3(m * 52.0, F0, 8.0), Vector3(m * 56.0, F0 + 1.1, 8.8), Color(0.95, 0.75, 0.15))
	_sign(k, "Такси", Vector3(m * 54.0, 2.7, 8.4), 3.0, th, true, 0.0, 0.55)
	k.people.append({"pos": Vector3(m * 54.0, F0, 9.5), "yaw": 0.0, "anim": "idle", "role": "driver", "key": "taxi"})
	k.point("taxi", Vector3(m * 54.0, F0, 7.0), 2.6, "Заказать такси", air.taxi)
	_h(k, Vector3(m * 44.0, F0, 37.0), Vector3(m * 58.0, F1 - 0.1, 43.8), th["wall"])
	k.box(Vector3(m * 44.0, F1 - 0.1, 36.8), Vector3(m * 58.0, F1 + 0.05, 43.9), th["wood"], false, "hall")
	_h(k, Vector3(m * 46.0, F0, 35.6), Vector3(m * 56.0, F0 + 1.1, 36.2), th["sign"])
	_sign(k, "Розыск багажа", Vector3(m * 51.0, 2.9, 36.9), 6.0, th, false, PI, 0.6)
	k.point("lost", Vector3(m * 51.0, F0, 34.9), 3.0, air.lost_text, air.lost)
	# the upper hall looks down over a glass parapet
	_h(k, Vector3(m * 78.0, F0, 43.6), Vector3(m * 90.0, F1 - 0.1, 44.0), th["wall"])
	_h(k, Vector3(m * 58.0, F0, 43.6), Vector3(m * 64.0, F1 - 0.1, 44.0), th["wall"])
	_h(k, Vector3(m * 72.0, F0, 43.6), Vector3(m * 78.0, F1 - 0.1, 44.0), th["wall"])
	_h(k, Vector3(m * 64.0, F0 + 3.0, 43.6), Vector3(m * 72.0, F1 - 0.1, 44.0), th["wall"])
	_h(k, Vector3(m * 40.0, F0, 43.6), Vector3(m * 44.0, F1 - 0.1, 44.0), th["wall"])
	_h(k, Vector3(m * 9.0, F0, 43.6), Vector3(m * 14.0, F1 - 0.1, 44.0), th["wall"])
	_h(k, Vector3(m * -10.0, F0, 43.6), Vector3(m * -9.0, F1 - 0.1, 44.0), th["wall"])
	_h(k, Vector3(m * -90.0, F0, 43.6), Vector3(m * -87.0, F1 - 0.1, 44.0), th["wall"])
	# way signs
	_sign(k, "Кассы  •  Прилёт" if m < 0.0 else "Прилёт  •  Кассы", Vector3(m * 12.0, 4.4, 14.0), 6.0, th, true, 0.0, 0.6)

static func _cafe(k: BuildKit, p: Vector3, m: float, th: Dictionary, air: Object) -> void:
	_h(k, Vector3(p.x + m * 5.0, p.y, 6.0), Vector3(p.x + m * 5.8, p.y + 1.1, 22.0), th["wood"])
	_h(k, Vector3(p.x + m * 4.9, p.y + 1.1, 5.9), Vector3(p.x + m * 5.9, p.y + 1.16, 22.1), WHITE, false)
	_h(k, Vector3(p.x + m * 9.4, p.y, 6.0), Vector3(p.x + m * 9.8, p.y + 3.2, 22.0), (th["wood"] as Color).darkened(0.3), false)
	for i in 6:
		_g(k, Vector3(p.x + m * 9.3, p.y + 2.0, 7.0 + i * 2.5), Vector3(p.x + m * 9.4, p.y + 2.9, 8.8 + i * 2.5), Color(0.95, 0.8, 0.5) if i % 2 == 0 else Color(0.4, 0.2, 0.1))
		k.cyl(Vector3(p.x + m * 8.9, p.y + 1.1, 7.0 + i * 2.5), Vector3(p.x + m * 8.9, p.y + 1.5, 7.0 + i * 2.5), 0.12, [Color(0.8, 0.2, 0.15), Color(0.9, 0.75, 0.3), STEEL][i % 3], "hall", 8)
	_h(k, Vector3(p.x + m * 8.5, p.y, 6.0), Vector3(p.x + m * 9.4, p.y + 1.1, 22.0), DARK)
	k.text(String(th["cafe"]), Vector3(p.x + m * 9.2, p.y + 3.5, 14.0), 0.6, th["acc"], -m * PI * 0.5, 60.0, true, 12.0)
	k.people.append({"pos": Vector3(p.x + m * 7.2, p.y, 13.0), "yaw": m * PI * 0.5, "anim": "work", "role": "barista", "key": "cafe"})
	for t in 6:
		var q := Vector3(p.x + m * (-5.0 + (t % 2) * 4.5), p.y, 8.0 + (t / 2) * 6.0)
		k.cyl(q, q + Vector3(0, 0.74, 0), 0.05, STEEL, "hall", 6)
		k.cyl(q + Vector3(0, 0.74, 0), q + Vector3(0, 0.78, 0), 0.5, WHITE, "hall", 14)
		_solid(k, q + Vector3(-0.35, 0, -0.35), q + Vector3(0.35, 0.78, 0.35))
		for e: float in [-1.0, 1.0]:
			k.box(q + Vector3(-0.22, 0.4, e * 0.95 - 0.22), q + Vector3(0.22, 0.46, e * 0.95 + 0.22), th["wood"], false, "hall")
			k.box(q + Vector3(-0.22, 0.46, e * 1.17 - 0.03), q + Vector3(0.22, 0.95, e * 1.17 + 0.03), th["wood"], false, "hall")
			k.box(q + Vector3(-0.03, 0.0, e * 0.95 - 0.03), q + Vector3(0.03, 0.4, e * 0.95 + 0.03), STEEL, false, "hall")
		if t % 2 == 0:
			k.people.append({"pos": q + Vector3(0, -0.02, 0.95), "yaw": 0.0, "anim": "sit", "role": "guest", "key": "caf%d" % t})
	k.point("cafe", Vector3(p.x + m * 3.9, p.y, 14.0), 8.0, "Кафе: перекусить", air.cafe.bind(String(th["cafe"])), air.at_x.bind(p.x + m * 4.2, 1.6, 6.0, 22.0))

# ------------------------------------------------------------------ security and the stairs
static func _control(k: BuildKit, _a: Dictionary, th: Dictionary, air: Object) -> void:
	_sheet(k, Rect2(-14, 44, 28, 30), F0, th["floor"])
	_solid(k, Vector3(-14, F0 - 0.6, 44), Vector3(14, F0, 74))
	_sheet(k, Rect2(-14, 44, 28, 13), F1 - 0.4, WHITE, false)
	for x: float in [-8.0, 0.0, 8.0]:
		_g(k, Vector3(x - 0.15, F1 - 0.44, 45), Vector3(x + 0.15, F1 - 0.4, 56.5), Color(1, 0.98, 0.93))
	for sd: float in [-1.0, 1.0]:
		_h(k, Vector3(sd * 14.0, F0, 44.0), Vector3(sd * 14.3, F1 - 0.05, 74.0), th["wall"])
		_h(k, Vector3(sd * 9.0, F0, 57.0), Vector3(sd * 14.0, F1 - 0.05, 57.3), th["wall"])
	_h(k, Vector3(-9.0, F1 - 1.2, 43.7), Vector3(9.0, F1 - 0.1, 44.0), th["sign"], false)
	k.text("КОНТРОЛЬ БЕЗОПАСНОСТИ  •  ВЫХОДЫ", Vector3(0, F1 - 0.65, 43.6), 0.52, Color.WHITE, PI, 90.0, true)
	# the gates that read the boarding pass
	for x2: float in [-7.5, -4.5, -1.5, 1.5, 4.5, 7.5]:
		_h(k, Vector3(x2 - 0.25, F0, 45.6), Vector3(x2 + 0.25, F0 + 1.05, 47.2), STEEL)
		_g(k, Vector3(x2 - 0.2, F0 + 1.05, 45.7), Vector3(x2 + 0.2, F0 + 1.07, 46.1), Color(0.2, 0.9, 0.5))
	for e: float in [-1.0, 1.0]:
		_h(k, Vector3(e * 7.75, F0, 46.2), Vector3(e * 14.0, F0 + 1.4, 46.6), GLASS.lerp(WHITE, 0.6))
	for i in 5:
		var gx := -6.0 + i * 3.0
		k.slide(Vector3(gx - 1.25, F0 + 0.2, 46.35), Vector3(gx, F0 + 1.3, 46.42), Vector3(-1.15, 0, 0), Color(0.9, 0.35, 0.3, 0.45), "glass", -1.0)
		k.slide(Vector3(gx, F0 + 0.2, 46.35), Vector3(gx + 1.25, F0 + 1.3, 46.42), Vector3(1.15, 0, 0), Color(0.9, 0.35, 0.3, 0.45), "glass", -1.0)
	k.set_meta("lock", [_solid(k, Vector3(-7.75, F0, 46.2), Vector3(7.75, F0 + 2.6, 46.6))])
	k.point("pass", Vector3(0, F0, 44.9), 7.0, air.pass_text, air.pass_gate, air.at_desk.bind(0.0, 43.0, 46.2, 7.0))
	# frames and X-ray belts
	for i2 in 3:
		var fx := -5.0 + i2 * 5.0
		for e2: float in [-1.0, 1.0]:
			_h(k, Vector3(fx + e2 * 0.5 - 0.09, F0, 51.2), Vector3(fx + e2 * 0.5 + 0.09, F0 + 2.2, 51.8), WHITE)
		_h(k, Vector3(fx - 0.6, F0 + 2.2, 51.2), Vector3(fx + 0.6, F0 + 2.45, 51.8), WHITE, false)
		_g(k, Vector3(fx - 0.4, F0 + 2.28, 51.17), Vector3(fx + 0.4, F0 + 2.36, 51.2), Color(0.3, 0.95, 0.4))
		_h(k, Vector3(fx + 1.1, F0, 48.6), Vector3(fx + 1.95, F0 + 0.75, 54.6), STEEL)
		_h(k, Vector3(fx + 1.2, F0 + 0.75, 48.6), Vector3(fx + 1.85, F0 + 0.78, 54.6), DARK, false)
		_h(k, Vector3(fx + 1.05, F0 + 0.75, 50.6), Vector3(fx + 2.0, F0 + 1.6, 52.4), Color(0.82, 0.84, 0.86))
		for t in 3:
			_h(k, Vector3(fx + 1.25, F0 + 0.79, 48.9 + t * 0.55), Vector3(fx + 1.8, F0 + 0.92, 49.35 + t * 0.55), Color(0.45, 0.47, 0.5), false)
		k.people.append({"pos": Vector3(fx - 1.1, F0, 52.6), "yaw": PI if i2 == 1 else 2.6, "anim": "idle", "role": "guard", "key": "sec%d" % i2})
	k.people.append({"pos": Vector3(9.6, F0, 47.6), "yaw": 0.4, "anim": "idle", "role": "guard", "key": "sec9"})
	_flight_up(k, 0.0, 9.0, 57.3, 72.0, 1.0, th)

## stairs between two moving ones: from z0 (one end) to z1; way 1: they rise with z, -1: they fall
static func _flight_up(k: BuildKit, x: float, half: float, z0: float, z1: float, way: float, th: Dictionary) -> void:
	var n := 27
	var lo := F0 if way > 0.0 else F1
	var hi := F1 if way > 0.0 else F0
	var step := (z1 - z0) / n
	var lane := minf(half * 0.36, 1.1)
	for i in n:
		var y := lerpf(lo, hi, (float(i) + (1.0 if way > 0.0 else 0.0)) / n)
		_h(k, Vector3(x - half + lane * 2.0 + 0.3, y - 0.17, z0 + i * step), Vector3(x + half - lane * 2.0 - 0.3, y, z0 + (i + 1) * step), th["floor"], false)
		_h(k, Vector3(x - half + lane * 2.0 + 0.3, y - 0.03, z0 + (i if way > 0.0 else i + 1) * step - 0.03), Vector3(x + half - lane * 2.0 - 0.3, y + 0.004, z0 + (i if way > 0.0 else i + 1) * step + 0.03), th["acc"], false)
		for sd: float in [-1.0, 1.0]:
			var cx := x + sd * (half - lane)
			_h(k, Vector3(cx - lane + 0.18, y - 0.16, z0 + i * step), Vector3(cx + lane - 0.18, y, z0 + (i + 1) * step), DARK if i % 2 == 0 else Color(0.24, 0.25, 0.28), false)
	for sd2: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			var ex := x + sd2 * (half - lane) + e * (lane - 0.09)
			var mid := Vector3(ex, (lo + hi) * 0.5 + 0.35, (z0 + z1) * 0.5)
			var l := sqrt((z1 - z0) * (z1 - z0) + (hi - lo) * (hi - lo))
			var ang := -atan2(hi - lo, z1 - z0)
			k.box_t(Transform3D(Basis(Vector3.RIGHT, ang), mid), Vector3(0.16, 1.1, l), STEEL, true, "hall")
			k.box_t(Transform3D(Basis(Vector3.RIGHT, ang), mid + Vector3(0, 0.6, 0)), Vector3(0.2, 0.09, l), DARK, false, "hall")
	# one even ramp to walk on
	var len := sqrt((z1 - z0) * (z1 - z0) + (hi - lo) * (hi - lo))
	var t2 := Transform3D(Basis(Vector3.RIGHT, -atan2(hi - lo, z1 - z0)), Vector3(x, (lo + hi) * 0.5, (z0 + z1) * 0.5))
	k.col.add_box(k.xf * t2 * Transform3D(Basis(), Vector3(0, -0.2, 0)), Vector3(half * 2.0, 0.4, len + 0.3))
	# the walls beside and under it
	for sd3: float in [-1.0, 1.0]:
		_h(k, Vector3(x + sd3 * half, F0, z0), Vector3(x + sd3 * (half + 0.2), F1 - 0.02, z1), th["wall"])

# ------------------------------------------------------------------ arrivals and luggage
const BELTS := [44.0, 74.0]

static func _claim(k: BuildKit, _a: Dictionary, th: Dictionary, air: Object) -> void:
	var m := float(th["flip"])
	var r := Rect2(minf(m * 24.0, m * 90.0), 44, 66, 45.8)
	_sheet(k, r, F0, (th["floor"] as Color).darkened(0.08))
	_solid(k, Vector3(r.position.x, F0 - 0.6, 44), Vector3(r.end.x, F0, 89.8))
	# (the ceiling is open over the stairs)
	for q: Rect2 in [Rect2(minf(m * 38.0, m * 90.0), 44, 52, 45.8), Rect2(minf(m * 24.0, m * 38.0), 44, 14, 13), Rect2(minf(m * 24.0, m * 38.0), 72, 14, 17.8), Rect2(minf(m * 24.0, m * 30.0), 57, 6, 15)]:
		_sheet(k, q, F1 - 0.4, WHITE, false)
	for x: float in [42.0, 50.0, 58.0, 66.0, 74.0, 82.0]:
		_g(k, Vector3(m * x - 0.18, F1 - 0.45, 46), Vector3(m * x + 0.18, F1 - 0.4, 88), Color(1, 0.98, 0.93))
	_h(k, Vector3(m * 23.8, F0, 44), Vector3(m * 24.0, F1 - 0.1, 90), th["wall"])
	_h(k, Vector3(m * 90.0, F0, 44), Vector3(m * 90.2, F1 - 0.1, 90), th["wall"])
	_h(k, Vector3(m * 24.0, F0, 89.6), Vector3(m * 90.0, F1 - 0.1, 90.0), th["wall"])
	_flight_up(k, m * 34.0, 4.0, 57.0, 72.0, -1.0, th)
	for i in BELTS.size():
		var c := Vector3(m * float(BELTS[i]) + m * 5.0, F0, 72.0)
		_h(k, c + Vector3(-5.6, 0, -1.0), c + Vector3(5.6, 1.5, 1.0), STEEL)
		_h(k, c + Vector3(-7.2, 0, -2.6), c + Vector3(7.2, 0.38, 2.6), (th["sign"] as Color))
		_h(k, c + Vector3(-7.0, 0.38, -2.4), c + Vector3(7.0, 0.42, 2.4), DARK, false)
		_screen(k, c + Vector3(0, 2.4, 0), 4.6, 0.9, 0.0)
		_screen(k, c + Vector3(0, 2.4, -0.1), 4.6, 0.9, PI)
		k.cyl(c + Vector3(0, 1.5, 0), c + Vector3(0, 2.0, 0), 0.08, STEEL, "hall", 6)
	var bl := {}
	for i2 in BELTS.size():
		var c2 := Vector3(m * float(BELTS[i2]) + m * 5.0, F0 + 2.4, 72.0)
		bl[i2] = [k.text("", c2 + Vector3(0, 0, 0.06), 0.3, Color(0.95, 0.9, 0.6), 0.0, 40.0, true), k.text("", c2 + Vector3(0, 0, -0.16), 0.3, Color(0.95, 0.9, 0.6), PI, 40.0, true)]
	k.set_meta("belts", bl)
	k.point("belt", Vector3(m * 64.0, F0, 72.0), 19.0, air.belt_text, air.belt, air.at_belt)
	# trolleys, benches
	for i3 in 8:
		var t := Vector3(m * 86.5, F0, 50.0 + i3 * 0.7)
		k.box(t + Vector3(-0.35, 0.18, -0.4), t + Vector3(0.35, 0.24, 0.5), STEEL, false, "hall")
		k.box(t + Vector3(-0.35, 0.24, 0.45), t + Vector3(0.35, 1.0, 0.5), Color(0.75, 0.77, 0.8), false, "hall")
	_solid(k, Vector3(m * 86.0, F0, 49.5), Vector3(m * 87.0, F0 + 1.0, 56.0))
	_bench(k, Vector3(m * 42.0, F0, 50.0), 6, 1.0, (th["sign"] as Color).lerp(Color.WHITE, 0.15))
	_sign(k, "Выдача багажа", Vector3(m * 34.0, 3.2, 74.0), 5.0, th, false, 0.0, 0.6)
	_sign(k, "← Выход в город →", Vector3(m * 68.0, 3.7, 46.0), 6.0, th, false, 0.0, 0.7)
	# the doors to the hall open only towards the city
	for sd: float in [-1.0, 1.0]:
		k.slide(Vector3(m * 68.0 + minf(sd * 4.0, 0.0), F0, 43.75), Vector3(m * 68.0 + maxf(sd * 4.0, 0.0), F0 + 3.0, 43.85), Vector3(sd * 3.7, 0, 0), Color(0.55, 0.62, 0.68, 0.75), "glass", -2.0)
	k.set_meta("lock", [_solid(k, Vector3(m * 68.0 - 4.0, F0, 43.7), Vector3(m * 68.0 + 4.0, F0 + 3.0, 43.9))])
	k.people.append({"pos": Vector3(m * 61.8, F0, 47.0), "yaw": PI, "anim": "idle", "role": "guard", "key": "customs"})
	_sign(k, "Таможня: зелёный коридор", Vector3(m * 58.0, 3.0, 45.0), 5.0, {"sign": Color(0.05, 0.4, 0.2), "acc": Color(0.3, 0.9, 0.5)}, false, 0.0, 0.5)

# ------------------------------------------------------------------ upstairs
static func _up(k: BuildKit, a: Dictionary, th: Dictionary) -> void:
	var hw := float(a["w"]) * 0.5
	var m := float(th["flip"])
	var kind := String(th["roof"])
	# the slab, open over both stairs
	var c: Color = th["up"]
	var stone: Color = th["floor"]
	var sx0 := minf(m * 30.0, m * 38.0)
	var cuts := [[-9.0, 9.0], [sx0, sx0 + 8.0]]
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var pieces := [Rect2(-hw, 44, hw * 2.0, 13.0), Rect2(-hw, 72, hw * 2.0, 18.0)]
	var x := -hw
	for cu: Array in cuts:
		pieces.append(Rect2(x, 57, float(cu[0]) - x, 15))
		x = float(cu[1])
	pieces.append(Rect2(x, 57, hw - x, 15))
	for r: Rect2 in pieces:
		if r.size.x < 0.1:
			continue
		_solid(k, Vector3(r.position.x, F1 - 0.4, r.position.y), Vector3(r.end.x, F1, r.end.y))
		if r.position.y > 70.0:
			_sheet(k, Rect2(r.position.x, 72, r.size.x, 4.5), F1, stone)
			_sheet(k, Rect2(r.position.x, 76.5, r.size.x, 13.5), F1, c)
		elif r.position.y > 50.0:
			var za := 66.0
			_sheet(k, Rect2(r.position.x, 57, r.size.x, za - 57.0), F1, c.lerp(stone, 0.55))
			_sheet(k, Rect2(r.position.x, za, r.size.x, 72.0 - za), F1, stone)
		else:
			_sheet(k, r, F1, c.lerp(stone, 0.55))
	# parapets: over the hall below and round the stairs
	var rail := func(p: Vector3, q: Vector3) -> void:
		var lo := Vector3(minf(p.x, q.x) - 0.04, F1, minf(p.z, q.z) - 0.04)
		var hi := Vector3(maxf(p.x, q.x) + 0.04, F1 + 1.15, maxf(p.z, q.z) + 0.04)
		k.pane(lo, hi, Color(0.6, 0.8, 0.88, 0.2), false)
		_h(k, Vector3(lo.x, F1 + 1.13, lo.z), Vector3(hi.x, F1 + 1.2, hi.z), STEEL, false)
		_solid(k, lo - Vector3(0.05, 0, 0.05), hi + Vector3(0.05, 1.2, 0.05))
	rail.call(Vector3(-90, F1, 44.0), Vector3(90, F1, 44.0))
	_h(k, Vector3(-90, F1 - 0.45, 43.8), Vector3(90, F1 + 0.02, 44.05), th["wall"], false)
	for cu2: Array in cuts:
		var up_first := absf(float(cu2[0]) + 9.0) < 0.1       # (those from security arrive at z = 72, the others leave at 57)
		rail.call(Vector3(cu2[0], F1, 57), Vector3(cu2[0], F1, 72))
		rail.call(Vector3(cu2[1], F1, 57), Vector3(cu2[1], F1, 72))
		var ze := 57.0 if up_first else 72.0
		rail.call(Vector3(cu2[0], F1, ze), Vector3(cu2[1], F1, ze))
	# the glass towards the apron with a doorway at every gate
	var holes := []
	for g: Array in Air.gates(a["id"]):
		holes.append([float(g[0]) - 16.3, float(g[0]) - 13.7, 2.7])
	_glass_x(k, -hw, hw, 90.0, F1, kind, holes, (th["wall"] as Color).darkened(0.35))
	k.box(Vector3(-hw, 0, 89.8), Vector3(hw, F1 - 0.005, 90.2), (th["wall"] as Color).darkened(0.12))
	for g2 in int(hw * 2.0 / 15.0):
		var dx := -hw + 7.5 + g2 * 15.0
		k.box(Vector3(dx - 2.2, 0.1, 90.15), Vector3(dx + 2.2, 3.2, 90.3), Color(0.35, 0.37, 0.4), false)
	for sd: float in [-1.0, 1.0]:
		_h(k, Vector3(sd * hw - 0.2, F1, 44), Vector3(sd * hw + 0.2, 13.5 if kind != "slant" else 15.0, 90), th["wall"])
		k.box(Vector3(sd * hw + sd * 0.2, 0, 44), Vector3(sd * hw + sd * 0.5, 11.0, 90), th["wall"], false)
	for x2: float in [-75.0, -45.0, -22.0, 22.0, 45.0, 75.0]:
		var z := 74.2
		k.cyl(Vector3(x2, F1, z), Vector3(x2, roof_y(kind, x2, z) + 0.4, z), 0.36, th["wood"] if kind == "thatch" else (th["wall"] as Color), "hall", 12, true)
	_sign(k, "← Прилёт, багаж" if m > 0.0 else "Прилёт, багаж →", Vector3(m * 34.0, F1 + 3.0, 56.6), 6.0, th, true, 0.0, 0.6)
	var gl := Air.gates(a["id"])
	_sign(k, "← %s–%s    Выходы    %s →" % [Air.gate_name(a["id"], gl.size() - 1), Air.gate_name(a["id"], gl.size() / 2), Air.gate_name(a["id"], 0) if gl.size() < 4 else "%s–%s" % [Air.gate_name(a["id"], gl.size() / 2 - 1), Air.gate_name(a["id"], 0)]], Vector3(0, F1 + 3.6, 76.0), 10.0, th, false, PI, 0.75)

# ------------------------------------------------------------------ duty free, shops, restaurant
const SHOPS := [["duty", 12.0, 28.0], ["food", 42.0, 58.0], ["gift", 60.0, 72.0], ["books", 74.0, 86.0]]

static func _shops(k: BuildKit, _a: Dictionary, th: Dictionary, air: Object) -> void:
	var m := float(th["flip"])
	for s: Array in SHOPS:
		var x0 := minf(m * float(s[1]), m * float(s[2]))
		var x1 := maxf(m * float(s[1]), m * float(s[2]))
		var id := String(s[0])
		var nm := String({"duty": "DUTY FREE", "food": "Ресторан «Горизонт»", "gift": th["gift"], "books": "Книги и пресса"}[id])
		var tone: Color = {"duty": Color(0.12, 0.12, 0.16), "food": (th["wood"] as Color).darkened(0.2), "gift": th["sign"], "books": Color(0.16, 0.3, 0.26)}[id]
		_h(k, Vector3(x0, F1, 45.6), Vector3(x1, F1 + 3.6, 45.9), tone)
		for x: float in [x0, x1]:
			_h(k, Vector3(x - 0.12, F1, 45.6), Vector3(x + 0.12, F1 + 3.6, 64.0), tone)
		_h(k, Vector3(x0, F1 + 3.0, 63.8), Vector3(x1, F1 + 3.9, 64.1), tone, false)
		_g(k, Vector3(x0, F1 + 2.95, 63.75), Vector3(x1, F1 + 3.0, 64.12), th["acc"])
		k.text(nm, Vector3((x0 + x1) * 0.5, F1 + 3.45, 64.15), 0.62, th["acc"] if id != "duty" else Color(1.0, 0.82, 0.4), 0.0, 70.0, true, x1 - x0 - 1.0)
		var ym := F1 + 3.6
		for lx in int((x1 - x0) / 3.0):
			_g(k, Vector3(x0 + 1.4 + lx * 3.0, ym - 0.05, 47.0), Vector3(x0 + 1.5 + lx * 3.0, ym, 63.0), Color(1.0, 0.95, 0.85))
		if id == "food":
			for t in 6:
				var q := Vector3(x0 + 3.0 + (t % 3) * 4.8, F1, 54.0 + (t / 3) * 5.0)
				_h(k, q + Vector3(-0.6, 0.72, -0.45), q + Vector3(0.6, 0.78, 0.45), WHITE, false)
				k.cyl(q, q + Vector3(0, 0.72, 0), 0.06, STEEL, "hall", 6)
				_solid(k, q + Vector3(-0.6, 0, -0.45), q + Vector3(0.6, 0.78, 0.45))
				for e: float in [-1.0, 1.0]:
					_h(k, q + Vector3(e * 1.05 - 0.24, 0.1, -0.24), q + Vector3(e * 1.05 + 0.24, 0.46, 0.24), th["acc"], false)
					_h(k, q + Vector3(e * 1.28 - 0.04, 0.46, -0.24), q + Vector3(e * 1.28 + 0.04, 0.98, 0.24), th["acc"], false)
				if t % 2 == 0:
					k.people.append({"pos": q + Vector3(1.05, -0.02, 0), "yaw": PI * 0.5, "anim": "sit", "role": "guest", "key": "rst%d" % t})
			_h(k, Vector3(x0 + 1.0, F1, 48.6), Vector3(x1 - 1.0, F1 + 1.1, 49.4), th["wood"])
			k.people.append({"pos": Vector3((x0 + x1) * 0.5, F1, 47.8), "yaw": PI, "anim": "work", "role": "barista", "key": "chef"})
			k.point("food", Vector3((x0 + x1) * 0.5, F1, 50.6), 6.5, "Ресторан: меню", air.cafe.bind(nm))
			continue
		# shelves along the walls and islands of goods
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		for sh in 3:
			_h(k, Vector3(x0 + 0.4, F1 + 0.5 + sh * 0.75, 45.95), Vector3(x1 - 0.4, F1 + 0.55 + sh * 0.75, 46.6), WHITE, false)
			var gx := x0 + 0.6
			while gx < x1 - 0.7:
				var w := rng.randf_range(0.16, 0.4)
				_h(k, Vector3(gx, F1 + 0.55 + sh * 0.75, 46.05), Vector3(gx + w, F1 + 0.55 + sh * 0.75 + rng.randf_range(0.18, 0.5), 46.45), Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.8), rng.randf_range(0.5, 0.95)), false)
				gx += w + 0.07
		_solid(k, Vector3(x0 + 0.4, F1, 45.9), Vector3(x1 - 0.4, F1 + 2.4, 46.7))
		for isl in int((x1 - x0 - 2.0) / 4.4):
			var ix := x0 + 3.0 + isl * 4.4
			for iz: float in [50.5, 55.5]:
				_h(k, Vector3(ix - 0.9, F1, iz - 0.7), Vector3(ix + 0.9, F1 + 0.8, iz + 0.7), tone.lightened(0.25))
				_g(k, Vector3(ix - 0.92, F1 + 0.74, iz - 0.72), Vector3(ix + 0.92, F1 + 0.8, iz + 0.72), th["acc"])
				for gd in 8:
					var gp := Vector3(ix - 0.7 + (gd % 4) * 0.46, F1 + 0.8, iz - 0.35 + (gd / 4) * 0.7)
					if id == "duty":
						k.cyl(gp, gp + Vector3(0, rng.randf_range(0.2, 0.42), 0), 0.07, Color.from_hsv(rng.randf(), 0.5, 0.8), "hall", 7)
					else:
						_h(k, gp + Vector3(-0.12, 0, -0.1), gp + Vector3(0.12, rng.randf_range(0.1, 0.35), 0.1), Color.from_hsv(rng.randf(), 0.6, 0.85), false)
		var tx := x1 - 2.2
		_h(k, Vector3(tx - 1.2, F1, 60.0), Vector3(tx + 1.2, F1 + 1.05, 60.7), tone.lightened(0.15))
		k.people.append({"pos": Vector3(tx, F1, 59.2), "yaw": PI, "anim": "idle", "role": "seller", "key": "sh" + id})
		k.point("shop_" + id, Vector3(tx, F1, 61.6), 2.8, {"duty": "Duty Free: купить", "gift": "Сувениры: выбрать", "books": "Книги и пресса: выбрать"}[id], air.shop.bind(id, nm))

# ------------------------------------------------------------------ business lounge and the café upstairs
static func _lounge(k: BuildKit, _a: Dictionary, th: Dictionary, air: Object) -> void:
	var m := float(th["flip"])
	var x0 := minf(m * -62.0, m * -30.0)
	var x1 := maxf(m * -62.0, m * -30.0)
	var wall := Color(0.24, 0.2, 0.18)
	var gold := Color(0.85, 0.7, 0.4)
	_h(k, Vector3(x0, F1, 45.6), Vector3(x1, F1 + 3.4, 45.85), wall)
	for x: float in [x0, x1]:
		_h(k, Vector3(x - 0.12, F1, 45.6), Vector3(x + 0.12, F1 + 3.4, 64.0), wall)
	k.wall_x(x0, x1, 64.0, F1 + 3.4, wall, [[m * -46.0 - 1.3, m * -46.0 + 1.3, F1 + 2.5]], 0.25, F1, "hall")
	_g(k, Vector3(x0, F1 + 3.3, 63.8), Vector3(x1, F1 + 3.4, 64.2), gold)
	k.text("БИЗНЕС-ЗАЛ", Vector3(m * -46.0, F1 + 2.95, 64.2), 0.55, gold, 0.0, 70.0, true)
	for sd: float in [-1.0, 1.0]:
		k.slide(Vector3(m * -46.0 + minf(sd * 1.3, 0.0), F1, 63.95), Vector3(m * -46.0 + maxf(sd * 1.3, 0.0), F1 + 2.5, 64.05), Vector3(sd * 1.2, 0, 0), Color(0.3, 0.25, 0.2, 0.8), "glass", -3.0)
	k.set_meta("lock", [_solid(k, Vector3(m * -46.0 - 1.3, F1, 63.9), Vector3(m * -46.0 + 1.3, F1 + 2.5, 64.1))])
	k.point("lounge", Vector3(m * -46.0, F1, 65.4), 2.4, air.lounge_text, air.lounge)
	_sheet(k, Rect2(x0 + 0.1, 45.9, x1 - x0 - 0.2, 18.0), F1 + 0.012, Color(0.42, 0.33, 0.27))
	for i in 3:
		for j in 2:
			var c := Vector3(x0 + 5.0 + i * 8.4, F1, 52.0 + j * 7.0)
			_h(k, c + Vector3(-0.5, 0.0, -0.5), c + Vector3(0.5, 0.42, 0.5), wall)
			_g(k, c + Vector3(-0.08, 0.42, -0.08), c + Vector3(0.08, 0.66, 0.08), Color(1.0, 0.85, 0.55))
			for e: float in [-1.0, 1.0]:
				var s := c + Vector3(e * 1.7, 0, 0)
				_h(k, s + Vector3(-0.5, 0.12, -0.9), s + Vector3(0.5, 0.45, 0.9), Color(0.8, 0.76, 0.68))
				_h(k, s + Vector3(e * 0.38 - 0.14, 0.4, -0.9), s + Vector3(e * 0.38 + 0.14, 1.0, 0.9), Color(0.74, 0.69, 0.6), false)
			if (i + j) % 2 == 0:
				k.people.append({"pos": c + Vector3(1.6, 0, 0.35), "yaw": PI * 0.5, "anim": "sit", "role": "office", "key": "lng%d%d" % [i, j]})
	_h(k, Vector3(m * -58.0, F1, 47.4), Vector3(m * -38.0, F1 + 1.05, 48.2), Color(0.36, 0.26, 0.18))
	_h(k, Vector3(m * -58.1, F1 + 1.05, 47.3), Vector3(m * -37.9, F1 + 1.1, 48.3), WHITE, false)
	for b in 14:
		var bx := m * (-57.2 + b * 1.4)
		if b % 3 == 0:
			k.cyl(Vector3(bx, F1 + 1.1, 47.8), Vector3(bx, F1 + 1.15, 47.8), 0.28, Color(0.9, 0.9, 0.92), "hall", 12)
			k.ball(Vector3(bx, F1 + 1.2, 47.8), Vector3(0.2, 0.1, 0.2), [Color(0.9, 0.5, 0.2), Color(0.7, 0.2, 0.2), Color(0.4, 0.6, 0.25)][b % 9 / 3], "hall")
		else:
			k.cyl(Vector3(bx, F1 + 1.1, 47.75), Vector3(bx, F1 + 1.42, 47.75), 0.05, Color(0.2, 0.35, 0.2) if b % 2 == 0 else Color(0.7, 0.2, 0.2), "hall", 7)
	k.people.append({"pos": Vector3(m * -48.0, F1, 46.7), "yaw": PI, "anim": "idle", "role": "seller", "key": "lngbar"})
	k.point("buffet", Vector3(m * -48.0, F1, 49.2), 7.0, "Буфет бизнес-зала: угоститься", air.buffet, air.at_desk.bind(m * -48.0, 48.2, 50.4, 10.0))
	# the open café next to it
	for t in 4:
		var q := Vector3(m * (-26.0 + (t % 2) * 7.0), F1, 50.0 + (t / 2) * 7.0)
		k.cyl(q, q + Vector3(0, 0.74, 0), 0.05, STEEL, "hall", 6)
		k.cyl(q + Vector3(0, 0.74, 0), q + Vector3(0, 0.78, 0), 0.5, WHITE, "hall", 14)
		_solid(k, q + Vector3(-0.35, 0, -0.35), q + Vector3(0.35, 0.78, 0.35))
		for e2: float in [-1.0, 1.0]:
			k.box(q + Vector3(-0.22, 0.0, e2 * 0.95 - 0.22), q + Vector3(0.22, 0.46, e2 * 0.95 + 0.22), th["acc"], false, "hall")
	_h(k, Vector3(m * -27.0, F1, 45.8), Vector3(m * -13.0, F1 + 1.1, 46.6), th["wood"])
	k.point("cafe2", Vector3(m * -20.0, F1, 47.6), 6.0, "Кафе: перекусить", air.cafe.bind("Кофейня у выхода"), air.at_desk.bind(m * -20.0, 46.6, 48.6, 7.0))
	# those who change aeroplanes check in here
	_h(k, Vector3(m * -76.0, F1, 47.0), Vector3(m * -68.0, F1 + 1.1, 47.8), th["sign"])
	_sign(k, "Стыковочные рейсы", Vector3(m * -72.0, F1 + 2.8, 47.4), 5.6, th, false, 0.0, 0.6)
	k.people.append({"pos": Vector3(m * -72.0, F1, 46.2), "yaw": PI, "anim": "idle", "role": "agent", "key": "transfer", "al": "MR"})
	k.point("transfer", Vector3(m * -72.0, F1, 48.8), 3.4, air.transfer_text, air.transfer)

# ------------------------------------------------------------------ the gates
static func _gates(k: BuildKit, a: Dictionary, th: Dictionary, air: Object) -> void:
	var gl := Air.gates(a["id"])
	var hw := float(a["w"]) * 0.5
	var lab := {}
	var lock := {}
	var cloth := (th["sign"] as Color).lerp(Color.WHITE, 0.12)
	for g in gl.size():
		var gx := float(gl[g][0])
		var dx := gx - 15.0
		var nm := Air.gate_name(a["id"], g)
		# a tall post with the number, the desk, the screen over the door
		_h(k, Vector3(dx - 3.1, F1, 88.6), Vector3(dx - 2.1, F1 + 3.6, 89.6), th["sign"])
		_g(k, Vector3(dx - 3.12, F1 + 3.4, 88.58), Vector3(dx - 2.08, F1 + 3.5, 89.62), th["acc"])
		k.text(nm, Vector3(dx - 2.6, F1 + 2.6, 88.55), 0.8, Color.WHITE, PI, 110.0, true)
		_h(k, Vector3(dx + 2.4, F1, 86.0), Vector3(dx + 5.0, F1 + 1.1, 86.7), th["wood"])
		_h(k, Vector3(dx + 2.3, F1 + 1.1, 85.9), Vector3(dx + 5.1, F1 + 1.16, 86.8), WHITE, false)
		_screen(k, Vector3(dx + 4.2, F1 + 1.42, 86.4), 0.45, 0.3, 0.0, Color(0.1, 0.3, 0.5))
		_screen(k, Vector3(dx + 1.4, F1 + 3.55, 89.4), 6.4, 1.15, PI)
		lab[g] = [k.text("", Vector3(dx + 1.4, F1 + 3.78, 89.3), 0.34, Color(1, 1, 1), PI, 60.0, true, 6.2), k.text("", Vector3(dx + 1.4, F1 + 3.32, 89.3), 0.34, Color(0.5, 0.9, 0.6), PI, 60.0, true, 6.2)]
		k.people.append({"pos": Vector3(dx + 3.4, F1, 87.5), "yaw": 0.0, "anim": "idle", "role": "agent", "key": "gate%d" % g, "al": "gate:%d" % g})
		# the door to the bridge
		for sd: float in [-1.0, 1.0]:
			k.slide(Vector3(dx + minf(sd * 1.3, 0.0), F1, 89.95), Vector3(dx + maxf(sd * 1.3, 0.0), F1 + 2.7, 90.05), Vector3(sd * 1.25, 0, 0), Color(0.5, 0.65, 0.75, 0.55), "glass", -10.0 - g)
		lock[g] = _solid(k, Vector3(dx - 1.3, F1, 89.9), Vector3(dx + 1.3, F1 + 2.7, 90.1))
		if air != null:
			k.point("gate_%d" % g, Vector3(dx, F1, 88.2), 2.8, air.gate_text.bind(g), air.gate.bind(g))
		# the seats: rows between this gate and the next
		var x := dx + 9.0
		var end := (float(gl[g + 1][0]) - 15.0 - 5.0) if g + 1 < gl.size() else hw - 3.0
		var rows := 0
		while x + 2.4 < end and rows < 4:
			for z: float in [78.6, 80.0, 84.6, 86.0]:
				_bench(k, Vector3(x + 1.6, F1, z), 6, -1.0 if z in [78.6, 84.6] else 1.0, cloth)
			if rows < 2:
				k.people.append({"pos": Vector3(x + 0.6, F1 - 0.02, 84.6), "yaw": 0.0, "anim": "sit", "role": "guest", "key": "gs%d%d" % [g, rows]})
				k.people.append({"pos": Vector3(x + 2.6, F1 - 0.02, 80.0), "yaw": PI, "anim": "sit", "role": "guest", "key": "gt%d%d" % [g, rows]})
			x += 6.6
			rows += 1
		_rotunda(k, dx, th)
	k.set_meta("labels", lab)
	k.set_meta("locks", lock)

## the fixed part of a jet bridge: a short corridor, a round head on a column
static func _rotunda(k: BuildKit, dx: float, th: Dictionary) -> void:
	var c: Color = th["wall"]
	_sheet(k, Rect2(dx - 1.3, 90, 2.6, 5.2), F1, Color(0.3, 0.32, 0.36))
	_solid(k, Vector3(dx - 1.6, F1 - 0.4, 90), Vector3(dx + 1.6, F1, 95.2))
	_solid(k, Vector3(dx - 2.4, F1 - 0.4, 94.8), Vector3(dx + 2.4, F1, 99.4))
	for sd: float in [-1.0, 1.0]:
		_h(k, Vector3(dx + sd * 1.3, F1 - 0.3, 90.2), Vector3(dx + sd * 1.45, F1 + 2.8, 95.4), c)
	_sheet(k, Rect2(dx - 1.3, 90, 2.6, 5.2), F1 + 2.6, WHITE, false)
	_g(k, Vector3(dx - 0.1, F1 + 2.56, 90.3), Vector3(dx + 0.1, F1 + 2.6, 95), Color(1, 0.98, 0.92))
	k.box(Vector3(dx - 1.5, F1 + 2.62, 90.0), Vector3(dx + 1.5, F1 + 2.9, 95.4), c.darkened(0.1), false)
	k.box(Vector3(dx - 1.5, F1 - 0.42, 90.0), Vector3(dx + 1.5, F1 - 0.02, 95.4), c.darkened(0.25), false)
	var o := Vector3(dx, 0, 97.0)
	k.cyl(o, o + Vector3(0, F1 - 0.4, 0), 0.6, Color(0.6, 0.62, 0.65), "matte", 14, true)
	k.cyl(o + Vector3(0, F1 - 0.45, 0), o + Vector3(0, F1 - 0.02, 0), 2.5, c.darkened(0.2), "matte", 20)
	k.cyl(o + Vector3(0, F1 + 2.62, 0), o + Vector3(0, F1 + 2.95, 0), 2.5, c.darkened(0.1), "matte", 20)
	var b := k.mb("hall")
	b.col = Color(0.3, 0.32, 0.36)
	b.add_cylinder(o + Vector3(0, F1 - 0.05, 0), o + Vector3(0, F1 + 0.003, 0), 2.35, 2.35, 20, true)
	# the round wall is open towards the building and towards the aeroplane
	for i in 20:
		var a0 := TAU * i / 20.0
		var a1 := TAU * (i + 1) / 20.0
		var am := (a0 + a1) * 0.5
		var dir := Vector3(sin(am), 0, cos(am))
		if dir.z < -0.78 or (dir.x > 0.15 and dir.z > -0.3):
			continue
		var p0 := o + Vector3(sin(a0), 0, cos(a0)) * 2.35
		var p1 := o + Vector3(sin(a1), 0, cos(a1)) * 2.35
		b.col = WHITE
		b.add_quad(p0 + Vector3(0, F1, 0), p1 + Vector3(0, F1, 0), p1 + Vector3(0, F1 + 2.7, 0), p0 + Vector3(0, F1 + 2.7, 0), -dir)
		var e := k.mb("matte")
		e.col = c
		var q0 := o + Vector3(sin(a0), 0, cos(a0)) * 2.5
		var q1 := o + Vector3(sin(a1), 0, cos(a1)) * 2.5
		e.add_quad(q0 + Vector3(0, F1 - 0.05, 0), q1 + Vector3(0, F1 - 0.05, 0), q1 + Vector3(0, F1 + 2.7, 0), q0 + Vector3(0, F1 + 2.7, 0), dir)
		k.col.add_box(k.xf * Transform3D(Basis(Vector3.UP, am), o + dir * 2.45 + Vector3(0, F1 + 1.35, 0)), Vector3(0.85, 2.7, 0.2))

# ------------------------------------------------------------------ the wings of the two large airports
static func _wings(k: BuildKit, a: Dictionary, th: Dictionary) -> void:
	var hw := float(a["w"]) * 0.5
	if hw < 91.0:
		return
	var kind := String(th["roof"])
	for sd: float in [-1.0, 1.0]:
		var x0 := minf(sd * 90.0, sd * hw)
		var x1 := maxf(sd * 90.0, sd * hw)
		_h(k, Vector3(x0, F1, 43.8), Vector3(x1, 11.0, 44.2), th["wall"])
		k.box(Vector3(x0, 0, 44.0), Vector3(x1, 0.1, 89.8), Color(0.3, 0.3, 0.32), false)
		# a moving walkway, machines, pictures of the islands
		_h(k, Vector3(sd * 94.0, F1, 69.4), Vector3(sd * (hw - 8.0), F1 + 0.04, 71.4), DARK, false)
		for z: float in [69.2, 71.5]:
			k.pane(Vector3(sd * 94.0, F1, z - 0.04), Vector3(sd * (hw - 8.0), F1 + 1.0, z + 0.04), Color(0.6, 0.8, 0.88, 0.2), false)
			_h(k, Vector3(sd * 94.0, F1 + 0.98, z - 0.07), Vector3(sd * (hw - 8.0), F1 + 1.06, z + 0.07), DARK, false)
			_solid(k, Vector3(sd * 94.0, F1, z - 0.05), Vector3(sd * (hw - 8.0), F1 + 1.0, z + 0.05))
		var n := int((hw - 96.0) / 14.0)
		for i in n:
			var x := sd * (98.0 + i * 14.0)
			_screen(k, Vector3(x, F1 + 2.6, 44.3), 9.0, 3.2, 0.0, [Color(0.1, 0.5, 0.65), Color(0.75, 0.4, 0.15), Color(0.15, 0.45, 0.25), Color(0.35, 0.2, 0.55)][i % 4])
			k.text(String(Air.PORT_NAME[Air.PORTS[(i + (1 if sd > 0.0 else 3)) % 5]]), Vector3(x, F1 + 2.6, 44.42), 0.9, Color.WHITE, 0.0, 80.0, true, 8.0)
			_bench(k, Vector3(x, F1, 48.0), 8, 1.0, (th["sign"] as Color).lerp(Color.WHITE, 0.12))
			_tree(k, Vector3(x + sd * 7.0, F1, 58.0), th)
			k.cyl(Vector3(x, F1, 74.2), Vector3(x, roof_y(kind, x, 74.2) + 0.4, 74.2), 0.36, th["wood"] if kind == "thatch" else (th["wall"] as Color), "hall", 12, true)
		_g(k, Vector3(x0 + 2.0, roof_y(kind, (x0 + x1) * 0.5, 60.0) - 2.6, 59.9), Vector3(x1 - 2.0, roof_y(kind, (x0 + x1) * 0.5, 60.0) - 2.5, 60.1), Color(1, 0.98, 0.93))
