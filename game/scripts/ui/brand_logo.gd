class_name BrandLogo
extends Control
## A logo the player puts together: plate, sign, letters and two colours. One description draws it on the screen and
## makes the badge in the world (on cars, buildings, aircraft, ships).

const SHAPES := [["circle", "Круг"], ["shield", "Щит"], ["hex", "Шестиугольник"], ["diamond", "Ромб"], ["square", "Квадрат"], ["triangle", "Треугольник"], ["wings", "Крылья"], ["oval", "Овал"], ["none", "Без основы"]]
const SIGNS := [["bolt", "Молния"], ["star", "Звезда"], ["crown", "Корона"], ["arrow", "Стрела"], ["wave", "Волна"], ["mountain", "Горы"], ["gear", "Шестерня"], ["sun", "Солнце"], ["fang", "Клыки"], ["ring", "Кольца"], ["plane", "Самолёт"], ["palm", "Пальма"], ["none", "Без знака"]]

var logo := {}: 
	set(v):
		logo = v
		queue_redraw()

static func standard(c1 := "ff5c8c", c2 := "14141c") -> Dictionary:
	return {"shape": "shield", "sign": "bolt", "text": "", "c1": c1, "c2": c2}

static func _ngon(n: int, r: float, rot := 0.0, sx := 1.0, sy := 1.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := rot + TAU * i / n
		p.append(Vector2(sin(a) * r * sx, cos(a) * r * sy))
	return p

static func _scaled(p: PackedVector2Array, k: float, off := Vector2.ZERO) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v in p:
		o.append(v * k + off)
	return o

## [[polygon (y up, about -1…1), colour]…] from back to front
static func polys(l: Dictionary) -> Array:
	var c1 := Color(String(l.get("c1", "ff5c8c")))
	var c2 := Color(String(l.get("c2", "14141c")))
	var out := []
	var plate := PackedVector2Array()
	match String(l.get("shape", "shield")):
		"circle": plate = _ngon(28, 1.0)
		"oval": plate = _ngon(28, 1.0, 0.0, 1.25, 0.8)
		"hex": plate = _ngon(6, 1.0)
		"diamond": plate = _ngon(4, 1.05)
		"square": plate = PackedVector2Array([Vector2(-0.88, -0.88), Vector2(-0.88, 0.88), Vector2(0.88, 0.88), Vector2(0.88, -0.88)])
		"triangle": plate = PackedVector2Array([Vector2(0, -1.0), Vector2(-1.05, 0.85), Vector2(1.05, 0.85)])
		"shield": plate = PackedVector2Array([Vector2(0, -1.05), Vector2(-0.6, -0.62), Vector2(-0.82, 0.0), Vector2(-0.82, 0.8), Vector2(0, 0.98), Vector2(0.82, 0.8), Vector2(0.82, 0.0), Vector2(0.6, -0.62)])
		"wings":
			for sx: float in [-1.0, 1.0]:
				for k in 3:
					var y := 0.28 - 0.26 * k
					out.append([PackedVector2Array([Vector2(sx * 0.4, y - 0.1), Vector2(sx * 0.4, y + 0.1), Vector2(sx * (1.95 - 0.35 * k), y + 0.2), Vector2(sx * (1.7 - 0.35 * k), y - 0.02)]), c2])
			plate = _ngon(24, 0.72)
	if not plate.is_empty():
		out.append([plate, c2])
		out.append([_scaled(plate, 0.9), c1])
		out.append([_scaled(plate, 0.8), c2])
	var fg := c1 if not plate.is_empty() else c1
	var text := String(l.get("text", "")) != ""
	var k2 := 0.62 if not text else 0.4
	var up := Vector2(0, 0.0 if not text else 0.24)
	if String(l.get("shape", "")) == "none":
		k2 *= 1.4
	for s in _sign(String(l.get("sign", "bolt"))):
		out.append([_scaled(s, k2, up), fg])
	return out

static func _sign(id: String) -> Array:
	match id:
		"bolt": return [PackedVector2Array([Vector2(0.25, 1.0), Vector2(-0.6, -0.1), Vector2(-0.05, -0.1), Vector2(-0.25, -1.0), Vector2(0.6, 0.18), Vector2(0.05, 0.18)])]
		"star":
			var p := PackedVector2Array()
			for i in 10:
				var r := 1.0 if i % 2 == 0 else 0.42
				p.append(Vector2(sin(TAU * i / 10.0), cos(TAU * i / 10.0)) * r)
			return [p]
		"crown": return [PackedVector2Array([Vector2(-0.8, -0.6), Vector2(-0.95, 0.6), Vector2(-0.42, 0.05), Vector2(0, 0.85), Vector2(0.42, 0.05), Vector2(0.95, 0.6), Vector2(0.8, -0.6)])]
		"arrow": return [PackedVector2Array([Vector2(0, 1.0), Vector2(-0.8, -0.8), Vector2(0, -0.35), Vector2(0.8, -0.8)])]
		"mountain": return [PackedVector2Array([Vector2(-1.0, -0.7), Vector2(-0.35, 0.7), Vector2(0.02, 0.0), Vector2(0.1, -0.7)]), PackedVector2Array([Vector2(0.18, -0.7), Vector2(0.1, 0.05), Vector2(0.4, 0.4), Vector2(1.0, -0.7)])]
		"wave":
			var o := []
			for k in 3:
				var y := 0.55 - 0.55 * k
				o.append(PackedVector2Array([Vector2(-0.95, y - 0.12), Vector2(-0.5, y + 0.16), Vector2(0.0, y - 0.1), Vector2(0.5, y + 0.16), Vector2(0.95, y - 0.12), Vector2(0.95, y - 0.34), Vector2(0.5, y - 0.06), Vector2(0.0, y - 0.32), Vector2(-0.5, y - 0.06), Vector2(-0.95, y - 0.34)]))
			return o
		"gear":
			var g := PackedVector2Array()
			for i in 32:
				var r2 := 0.95 if (i / 2) % 2 == 0 else 0.68
				g.append(Vector2(sin(TAU * i / 32.0), cos(TAU * i / 32.0)) * r2)
			return [g]
		"sun":
			var s := [_ngon(18, 0.5)]
			for i in 8:
				var a := TAU * i / 8.0
				var d := Vector2(sin(a), cos(a))
				var n := Vector2(d.y, -d.x) * 0.12
				s.append(PackedVector2Array([d * 0.6 - n, d * 1.0, d * 0.6 + n]))
			return s
		"fang": return [PackedVector2Array([Vector2(-0.9, 0.7), Vector2(-0.15, 0.7), Vector2(-0.45, -0.95)]), PackedVector2Array([Vector2(0.9, 0.7), Vector2(0.15, 0.7), Vector2(0.45, -0.95)])]
		"ring":
			var q := []
			for sx: float in [-0.42, 0.42]:
				for i in 14:
					var a0 := TAU * i / 14.0
					var a1 := TAU * (i + 1) / 14.0
					q.append(PackedVector2Array([Vector2(sx + sin(a0) * 0.55, cos(a0) * 0.55), Vector2(sx + sin(a1) * 0.55, cos(a1) * 0.55), Vector2(sx + sin(a1) * 0.38, cos(a1) * 0.38), Vector2(sx + sin(a0) * 0.38, cos(a0) * 0.38)]))
			return q
		"plane": return [PackedVector2Array([Vector2(0, 1.0), Vector2(-0.14, 0.55), Vector2(-0.14, 0.25), Vector2(-1.0, -0.3), Vector2(-1.0, -0.5), Vector2(-0.14, -0.2), Vector2(-0.12, -0.65), Vector2(-0.4, -0.88), Vector2(-0.4, -1.0), Vector2(0, -0.88),
			Vector2(0.4, -1.0), Vector2(0.4, -0.88), Vector2(0.12, -0.65), Vector2(0.14, -0.2), Vector2(1.0, -0.5), Vector2(1.0, -0.3), Vector2(0.14, 0.25), Vector2(0.14, 0.55)])]
		"palm":
			var t := [PackedVector2Array([Vector2(-0.12, -1.0), Vector2(-0.02, 0.3), Vector2(0.12, 0.3), Vector2(0.14, -1.0)])]
			for i in 5:
				var a2 := -1.9 + 0.95 * i
				var e := Vector2(sin(a2) * 0.95, 0.35 + cos(a2) * 0.6)
				var n2 := Vector2(cos(a2), -sin(a2)) * 0.14
				t.append(PackedVector2Array([Vector2(0.05, 0.25), (e + Vector2(0.05, 0.4)) * 0.55 + n2, e, (e + Vector2(0.05, 0.4)) * 0.55 - n2]))
			return t
	return []

func _draw() -> void:
	if logo.is_empty():
		return
	var wide := String(logo.get("shape", "")) == "wings"
	var k := minf(size.x / (4.1 if wide else 2.6), size.y / 2.3)
	var mid := size * 0.5
	for p in polys(logo):
		var q := PackedVector2Array()
		for v: Vector2 in p[0]:
			q.append(mid + Vector2(v.x, -v.y) * k)
		if Geometry2D.triangulate_polygon(q).size() >= 3:
			draw_colored_polygon(q, p[1])
	var t := String(logo.get("text", ""))
	if t != "":
		UIStyle.theme()
		var fs := int(k * (0.62 if t.length() <= 2 else (0.46 if t.length() <= 4 else 0.34)))
		var w := UIStyle.title_font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(UIStyle.title_font, mid + Vector2(-w * 0.5, k * (0.52 if String(logo.get("sign", "")) != "none" else 0.2)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(String(logo["c1"])))

## flat badge as geometry: faces +Z, about 2*size high
static func badge(l: Dictionary, sz: float) -> Node3D:
	var n := Node3D.new()
	var mb := MeshBuilder.new()
	var z := 0.0
	for p in polys(l):
		mb.col = (p[1] as Color)
		var poly: PackedVector2Array = p[0]
		var t := Geometry2D.triangulate_polygon(poly)
		for i in range(0, t.size(), 3):
			var a := poly[t[i]] * sz
			var b := poly[t[i + 1]] * sz
			var c := poly[t[i + 2]] * sz
			mb.add_tri(Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(c.x, c.y, z), Vector3(0, 0, 1))
		z += 0.006 * maxf(sz, 0.12)
	if not mb.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	var tx := String(l.get("text", ""))
	if tx != "":
		var lb := label3d(tx, sz * (0.62 if tx.length() <= 2 else (0.46 if tx.length() <= 4 else 0.34)), Color(String(l["c1"])))
		lb.position = Vector3(0, sz * (-0.36 if String(l.get("sign", "")) != "none" else 0.0), z + 0.004)
		n.add_child(lb)
	return n

## lettering in the world, "high" metres tall
static func label3d(text: String, high: float, col: Color, far := 60.0) -> Label3D:
	UIStyle.theme()
	var lb := Label3D.new()
	lb.text = text
	lb.font = UIStyle.title_font
	lb.font_size = 48
	lb.outline_size = 0
	lb.pixel_size = high / 40.0
	lb.modulate = col
	lb.double_sided = false
	lb.shaded = true
	lb.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	lb.visibility_range_end = far
	return lb
