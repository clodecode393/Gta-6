class_name Cabin
extends RefCounted
## The inside of an airliner: walls with real holes for the windows, bins, seats of three classes, curtains, galleys,
## lavatories, stairs to an upper deck, passengers and crew. Everything lies in the frame of the aeroplane. Where one may
## walk is a list of rectangles, so nobody can fall out of an aeroplane that flies at 800 km/h.

const PITCH_EXIT := 1.3
const DECK_H := 2.45

var root := Node3D.new()
var type: String
var al: String
var spec: Dictionary
var shape: Airliner.Shape
var plan: Dictionary
var zones: Array                 # [{r: Rect2 (x, z), y0, y1 (heights at its beginning and end)}]
var pax := {}                    # seat id -> [multimesh, index, transform]
var crew: Array = []             # [{h, pos, yaw, act}]
var near: Array = []             # people drawn in full round the player: {h, seat}
var trolley: Node3D
var open_bins: MeshInstance3D
var shut_bins: MeshInstance3D
var leg_scr: Array = []          # the big screens
var _lamp: OmniLight3D
static var _cache := {}

static func forget(airline: String) -> void:
	for t: String in Air.TYPES:
		_cache.erase(t + airline)
	for c: String in ["eco", "biz", "first"]:
		_cache.erase("seat" + c + airline)

static func up_y(sp: Dictionary) -> float:
	return float(sp["sill"]) + DECK_H

static func material() -> ShaderMaterial:
	if not Mats._cache.has("cabin"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/cabin.gdshader")
		Mats._cache["cabin"] = m
	return Mats._cache["cabin"]

func _init(t: String, airline: String, f: Dictionary) -> void:
	type = t
	al = airline
	spec = Air.TYPES[t]
	shape = Airliner.Shape.new(t, airline)
	_ready_made(t, airline)
	var c: Dictionary = _cache[t + airline]
	plan = c["plan"]
	zones = plan["zones"]
	if not bool(c["mesh"]):
		for k: String in ["shell", "bins", "bins_open"]:
			c[k] = (c[k] as MeshBuilder).commit(null, material())
		c["mesh"] = true
	_mesh(c["shell"])
	shut_bins = _mesh(c["bins"])
	open_bins = _mesh(c["bins_open"])
	open_bins.visible = false
	_seats()
	_people(f)
	_lamp = OmniLight3D.new()
	_lamp.omni_range = 7.0
	_lamp.light_energy = 0.7
	_lamp.light_color = Color(1.0, 0.95, 0.88)
	root.add_child(_lamp)

func _ready_made(t: String, airline: String) -> void:
	prepare(t, airline)

func _mesh(m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

func free_all() -> void:
	near.clear()
	crew.clear()

# ------------------------------------------------------------------ where everything stands
static func prepare(t: String, airline: String) -> void:
	if _cache.has(t + airline):
		return
	if Air.TYPES[t].has("jet"):
		Late.of("JetCabin").make(t, airline)
		return
	var s := Airliner.Shape.new(t, airline)
	var p := layout(t)
	_cache[t + airline] = {"plan": p, "shell": _shell(s, p), "bins": _bins(s, p, false), "bins_open": _bins(s, p, true), "mesh": false}

## seats: {id: {x, z, y, cls, up, w}}, zones to walk in, walls between the classes, blocks (galleys, lavatories), stairs
static func layout(t: String) -> Dictionary:
	if _plans.has(t):
		return _plans[t]
	var sp: Dictionary = Air.TYPES[t]
	var sh := Airliner.Shape.new(t, "MR")
	var seats := {}
	var zones := []
	var walls := []            # [z, deck, class behind it]
	var blocks := []           # [x0, x1, z0, z1, deck, kind]
	var secs := []             # [class, z0, z1, deck]
	var stairs := []
	var list := Air.seat_list(t)
	var ix := 0
	var o := -sh.ln
	var d1 := float(sp["d1"])
	var ends := [0.0, 0.0]
	var front := [d1 - 1.3, 0.0]
	for deck in 2:
		var ss: Array = sp["deck" if deck == 0 else "up"]
		if ss.is_empty():
			continue
		var y := sh.sill if deck == 0 else up_y(sp)
		var hw := sh.half_at(d1 + 6.0, y + 0.5) - 0.14
		var z := d1 + 0.75
		if deck == 0:
			# the lobby at the door: a cross aisle and, on the right, the galley
			zones.append({"r": Rect2(-hw + 0.25, o + d1 - 0.75, hw * 2.0 - 0.5, 1.5), "y0": y, "y1": y})
			blocks.append([0.75, hw, o + d1 - 2.1, o + d1 - 0.85, 0, "galley"])
			blocks.append([-hw, -0.75, o + d1 - 2.1, o + d1 - 0.85, 0, "wc"])
			zones.append({"r": Rect2(-0.4, o + d1 - 2.0, 0.8, 1.6), "y0": y, "y1": y})
			front[0] = d1 - 2.1
			if not (sp["up"] as Array).is_empty():
				stairs = [Rect2(-0.6, o + d1 + 1.0, 1.2, 4.4), y, up_y(sp)]
				zones.append({"r": Rect2(-0.35, o + d1 + 0.5, 0.7, 5.3), "y0": y - DECK_H * 0.5 / 4.4, "y1": up_y(sp) + DECK_H * 0.4 / 4.4, "st": true})
				z += 5.2
				# past the stairs on both sides
				for sd: float in [-1.0, 1.0]:
					zones.append({"r": Rect2(1.0 if sd > 0.0 else -1.6, o + d1 + 0.2, 0.6, 5.6), "y0": y, "y1": y})
		else:
			z = d1 + 6.4
			front[1] = d1 + 0.6
			zones.append({"r": Rect2(-hw + 0.3, o + d1 + 5.4, hw * 2.0 - 0.6, 0.9), "y0": y, "y1": y})
			for sd2: float in [-1.0, 1.0]:
				zones.append({"r": Rect2(0.8 if sd2 > 0.0 else -1.4, o + d1 + 0.9, 0.6, 5.0), "y0": y, "y1": y})
		for s: Array in ss:
			var cls := String(s[0])
			var parts := String(s[2]).split("-")
			var n := 0
			for q in parts:
				n += int(q)
			var aw: float = {"eco": 0.52, "biz": 0.66, "first": 0.72}[cls]
			var wi := hw * 2.0 - 0.06
			var sw := minf((wi - aw * (parts.size() - 1)) / n, {"eco": 0.56, "biz": 0.84, "first": 1.15}[cls])
			var gap := (wi - sw * n - aw * (parts.size() - 1)) / maxi(parts.size() - 1, 1)      # (what is left goes to the aisles)
			var pitch: float = s[3]
			var z0 := z
			var rows := int(s[1])
			var half := rows / 2 if cls == "eco" and rows > 24 else -1
			var spans := [[z, 0.0]]
			for r in rows:
				if r == half:
					spans[-1][1] = z
					zones.append({"r": Rect2(-hw + 0.3, o + z + 0.15, hw * 2.0 - 0.6, PITCH_EXIT - 0.4), "y0": y, "y1": y})
					blocks.append([-0.9, 0.9, o + z + PITCH_EXIT * 0.32, o + z + PITCH_EXIT * 0.32, deck, "none"])
					z += PITCH_EXIT
					spans.append([z, 0.0])
				var x := -hw + 0.03
				for g in parts.size():
					for i in int(parts[g]):
						seats[list[ix]["id"]] = {"x": x + sw * 0.5, "z": o + z + pitch * 0.62, "y": y, "cls": cls, "up": deck == 1, "w": sw, "pitch": pitch}
						ix += 1
						x += sw
					x += aw + gap
				z += pitch
			spans[-1][1] = z
			# the aisles
			var x2 := -hw + 0.03
			for g2 in parts.size() - 1:
				x2 += int(parts[g2]) * sw
				var cw := aw + gap
				zones.append({"r": Rect2(x2 + cw * 0.5 - 0.17, o + z0 - 0.5, 0.34, z - z0 + 1.0), "y0": y, "y1": y})
				x2 += cw
			secs.append([cls, o + z0, o + z, deck])
			zones.append({"r": Rect2(-hw + 0.3, o + z + 0.05, hw * 2.0 - 0.6, 0.4), "y0": y, "y1": y})
			walls.append([o + z + 0.25, deck, cls])
			z += 0.55
		# the galley and the lavatories at the end
		zones.append({"r": Rect2(-hw * 0.55, o + z - 0.3, hw * 1.1, 1.5), "y0": y, "y1": y})
		blocks.append([-hw, -hw * 0.62, o + z + 0.1, o + z + 1.3, deck, "wc"])
		blocks.append([hw * 0.62, hw, o + z + 0.1, o + z + 1.3, deck, "wc"])
		blocks.append([-hw * 0.9, hw * 0.9, o + z + 1.35, o + z + 2.0, deck, "galley"])
		ends[deck] = z + 2.0
	_plans[t] = {"seats": seats, "zones": zones, "walls": walls, "blocks": blocks, "secs": secs, "stairs": stairs, "ends": ends, "front": front}
	return _plans[t]

static var _plans := {}

# ------------------------------------------------------------------ walls, floor, ceiling
static func _q(mb: MeshBuilder, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	mb.add_quad(a, b, c, d, n)

static func _shell(s: Airliner.Shape, p: Dictionary) -> MeshBuilder:
	var mb := MeshBuilder.new()
	var o := -s.ln
	var li: Dictionary = Air.LINES[_al_of(s)]
	var wall: Color = s.paint.get("wall", Color(0.93, 0.93, 0.91))
	var low: Color = s.paint.get("low", Color(0.8, 0.81, 0.83))
	var floor_c: Color = s.paint.get("floor", (li["tail"] as Color).lerp(Color(0.3, 0.32, 0.36), 0.6))
	var two: bool = not (p["stairs"] as Array).is_empty()
	for deck in (2 if two else 1):
		var y := s.sill if deck == 0 else up_y(s.s)
		var d0: float = p["front"][deck]
		var d1: float = p["ends"][deck]
		var ceil_y := y + (2.3 if two and deck == 0 else minf(2.32, s.top_at(d0 + 3.0) - y - 0.12))
		var wy0 := y + 0.98
		var wy1 := y + 1.38
		var first_win := float(s.s["d1"]) + (1.4 if not s.rear else 1.3)
		if deck == 1:
			first_win = 8.5
			wy0 = y + 0.95
			wy1 = y + 1.35
		var ds := [d0]
		var d := first_win - s.ws * 0.5
		while d < d1 - 0.3:
			if d > d0 + 0.1:
				ds.append(d)
			d += s.ws
		ds.append(d1)
		var door := float(s.s["d1"])
		var last_win := s.l - s.tl + s.a * (1.1 if not s.rear else 0.2) if deck == 0 else (24.0 if s.hump else s.l - s.tl)
		for i in ds.size() - 1:
			var a0: float = ds[i]
			var a1: float = ds[i + 1]
			var win := a0 >= first_win - s.ws * 0.5 - 0.02 and a0 + s.ws * 0.5 < last_win and a1 - a0 < s.ws + 0.04 and a1 - a0 > s.wh * 2.0 + 0.06
			for left in [false, true]:
				var n := Vector3(1, 0, 0) if left else Vector3(-1, 0, 0)
				var at := func(dd: float, yy: float) -> Vector3:
					var h := s.half_at(dd, yy) - 0.13
					return Vector3(-h if left else h, yy, o + dd)
				# the doorway on the left is left open
				var pieces := [[a0, a1]]
				if deck == 0 and left and a0 < door + 0.5 and a1 > door - 0.5:
					pieces = []
					if a0 < door - 0.5:
						pieces.append([a0, door - 0.5])
					if a1 > door + 0.5:
						pieces.append([door + 0.5, a1])
					mb.col = wall
					_q(mb, at.call(door - 0.5, y + s.dh), at.call(door + 0.5, y + s.dh), at.call(door + 0.5, ceil_y), at.call(door - 0.5, ceil_y), n)
					for e: float in [door - 0.5, door + 0.5]:
						var k := Vector3(0, 0, 1 if e < door else -1)
						var ou := s.half_at(e, y + 1.0)
						_q(mb, Vector3(-ou, y, o + e), Vector3(-ou + 0.15, y, o + e), Vector3(-ou + 0.15, y + s.dh, o + e), Vector3(-ou, y + s.dh, o + e), k)
					mb.col = Color(0.55, 0.57, 0.6)
					var o0 := s.half_at(door, y)
					_q(mb, Vector3(-o0 - 0.03, y + 0.01, o + door - 0.5), Vector3(-o0 + 0.5, y + 0.01, o + door - 0.5), Vector3(-o0 + 0.5, y + 0.01, o + door + 0.5), Vector3(-o0 - 0.03, y + 0.01, o + door + 0.5), Vector3.UP)
				for pc: Array in pieces:
					var b0: float = pc[0]
					var b1: float = pc[1]
					mb.col = low
					_q(mb, at.call(b0, y), at.call(b1, y), at.call(b1, y + 0.3), at.call(b0, y + 0.3), n)
					mb.col = wall
					_q(mb, at.call(b0, y + 0.3), at.call(b1, y + 0.3), at.call(b1, wy0), at.call(b0, wy0), n)
					_q(mb, at.call(b0, wy1), at.call(b1, wy1), at.call(b1, ceil_y), at.call(b0, ceil_y), n)
					if not win:
						_q(mb, at.call(b0, wy0), at.call(b1, wy0), at.call(b1, wy1), at.call(b0, wy1), n)
						continue
					var m0 := (b0 + b1) * 0.5 - s.wh
					var m1 := (b0 + b1) * 0.5 + s.wh
					_q(mb, at.call(b0, wy0), at.call(m0, wy0), at.call(m0, wy1), at.call(b0, wy1), n)
					_q(mb, at.call(m1, wy0), at.call(b1, wy0), at.call(b1, wy1), at.call(m1, wy1), n)
					# the reveal of the window and a blind drawn a little way down on some of them
					mb.col = Color(0.72, 0.73, 0.74)
					var out := Vector3(-0.13 if left else 0.13, 0, 0)
					_q(mb, at.call(m0, wy0), at.call(m1, wy0), at.call(m1, wy0) + out, at.call(m0, wy0) + out, Vector3.UP)
					_q(mb, at.call(m0, wy1), at.call(m1, wy1), at.call(m1, wy1) + out, at.call(m0, wy1) + out, Vector3.DOWN)
					_q(mb, at.call(m0, wy0), at.call(m0, wy0) + out, at.call(m0, wy1) + out, at.call(m0, wy1), Vector3.BACK)
					_q(mb, at.call(m1, wy0), at.call(m1, wy0) + out, at.call(m1, wy1) + out, at.call(m1, wy1), Vector3.FORWARD)
					var bl := absi(hash([i, left, deck])) % 9
					if bl < 3:
						mb.col = Color(0.88, 0.87, 0.84)
						var yb := lerpf(wy1, wy0, [0.3, 0.5, 0.8][bl])
						_q(mb, at.call(m0, yb) + out * 0.5, at.call(m1, yb) + out * 0.5, at.call(m1, wy1) + out * 0.5, at.call(m0, wy1) + out * 0.5, n)
			# floor and ceiling
			var h0 := s.half_at(a0, y) - 0.1
			var h1 := s.half_at(a1, y) - 0.1
			var st: Array = p["stairs"]
			var hole := false
			if deck == 1 and not st.is_empty():
				var r: Rect2 = st[0]
				hole = o + a1 > r.position.y and o + a0 < r.end.y
			mb.col = floor_c
			if hole:
				for sd: float in [-1.0, 1.0]:
					_q(mb, Vector3(sd * 0.62, y, o + a0), Vector3(sd * h0, y, o + a0), Vector3(sd * h1, y, o + a1), Vector3(sd * 0.62, y, o + a1), Vector3.UP)
					mb.col = wall
					_q(mb, Vector3(sd * 0.62, y - 0.2, o + a0), Vector3(sd * 0.62, y - 0.2, o + a1), Vector3(sd * 0.62, y, o + a1), Vector3(sd * 0.62, y, o + a0), Vector3(-sd, 0, 0))
					mb.col = floor_c
			else:
				_q(mb, Vector3(-h0, y, o + a0), Vector3(h0, y, o + a0), Vector3(h1, y, o + a1), Vector3(-h1, y, o + a1), Vector3.UP)
			var c0 := s.half_at(a0, ceil_y) - 0.1
			var c1 := s.half_at(a1, ceil_y) - 0.1
			mb.col = Color(0.97, 0.97, 0.96)
			if deck == 0 and not st.is_empty() and o + a1 > (st[0] as Rect2).position.y + 0.6 and o + a0 < (st[0] as Rect2).end.y:
				for sd2: float in [-1.0, 1.0]:
					_q(mb, Vector3(sd2 * 0.62, ceil_y, o + a0), Vector3(sd2 * c0, ceil_y, o + a0), Vector3(sd2 * c1, ceil_y, o + a1), Vector3(sd2 * 0.62, ceil_y, o + a1), Vector3.DOWN)
					_q(mb, Vector3(sd2 * 0.62, ceil_y, o + a0), Vector3(sd2 * 0.62, ceil_y, o + a1), Vector3(sd2 * 0.62, up_y(s.s) - 0.2, o + a1), Vector3(sd2 * 0.62, up_y(s.s) - 0.2, o + a0), Vector3(-sd2, 0, 0))
			else:
				_q(mb, Vector3(-c0, ceil_y, o + a0), Vector3(c0, ceil_y, o + a0), Vector3(c1, ceil_y, o + a1), Vector3(-c1, ceil_y, o + a1), Vector3.DOWN)
			# the strips of light
			mb.col = Color(1.0, 0.97, 0.9, 0.0)
			for lx: float in ([-0.32, 0.32] if s.a < 2.5 else [-0.5, 0.5]):
				if not (deck == 0 and not st.is_empty() and hole):
					_q(mb, Vector3(lx - 0.05, ceil_y - 0.01, o + a0), Vector3(lx + 0.05, ceil_y - 0.01, o + a0), Vector3(lx + 0.05, ceil_y - 0.01, o + a1), Vector3(lx - 0.05, ceil_y - 0.01, o + a1), Vector3.DOWN)
		# the walls at both ends
		for e2: Array in [[d0, 1.0], [d1, -1.0]]:
			mb.col = wall
			var hh := s.half_at(e2[0], y + 1.1) - 0.05
			var zz: float = o + float(e2[0])
			_q(mb, Vector3(-hh, y, zz), Vector3(hh, y, zz), Vector3(hh, ceil_y, zz), Vector3(-hh, ceil_y, zz), Vector3(0, 0, e2[1]))
			if float(e2[1]) > 0.0:
				# the door of the cockpit
				mb.col = Color(0.72, 0.74, 0.78)
				_q(mb, Vector3(-0.36, y, zz + 0.02), Vector3(0.36, y, zz + 0.02), Vector3(0.36, y + 1.95, zz + 0.02), Vector3(-0.36, y + 1.95, zz + 0.02), Vector3(0, 0, 1))
				mb.col = Color(0.15, 0.16, 0.18)
				mb.add_box(Vector3(0.24, y + 0.95, zz + 0.02), Vector3(0.3, y + 1.1, zz + 0.07), true)
	_fittings(mb, s, p, li)
	return mb

static func _al_of(s: Airliner.Shape) -> String:
	for k: String in Air.LINES:
		if Air.LINES[k] == s.li:
			return k
	return "MR"

## curtains and walls between the classes, galleys, lavatories, stairs
static func _fittings(mb: MeshBuilder, s: Airliner.Shape, p: Dictionary, li: Dictionary) -> void:
	for w: Array in p["walls"]:
		var y := s.sill if int(w[1]) == 0 else up_y(s.s)
		var last := true
		for w2: Array in p["walls"]:
			if int(w2[1]) == int(w[1]) and float(w2[0]) > float(w[0]):
				last = false
		if last:
			continue
		# half-walls over the seats, a curtain tied back at every aisle
		var hw := s.half_at(float(w[0]) + s.ln, y + 1.0) - 0.14
		var gaps := []
		for z: Dictionary in p["zones"]:
			var r: Rect2 = z["r"]
			if absf(float(z["y0"]) - y) < 0.01 and r.size.x < 0.4 and r.position.y < float(w[0]) and r.end.y > float(w[0]):
				gaps.append(r.get_center().x)
		gaps.sort()
		var x := -hw
		for g: float in gaps + [99.0]:
			var to := minf(g - 0.36, hw)
			if to - x > 0.1:
				mb.col = Color(0.88, 0.88, 0.87)
				mb.add_box(Vector3(x, y, float(w[0]) - 0.03), Vector3(to, y + 1.95, float(w[0]) + 0.03))
				mb.col = li["line"]
				mb.add_box(Vector3(x, y + 1.45, float(w[0]) - 0.034), Vector3(to, y + 1.5, float(w[0]) + 0.034))
			if g < 90.0:
				mb.col = (li["tail"] as Color).lerp(Color.WHITE, 0.12)
				for q in 3:
					mb.add_box(Vector3(g - 0.36 + q * 0.035, y + 0.05, float(w[0]) - 0.05 + 0.03 * (q % 2)), Vector3(g - 0.335 + q * 0.035, y + 2.1, float(w[0]) + 0.02 + 0.03 * (q % 2)))
				mb.col = Color(0.6, 0.62, 0.65)
				mb.add_box(Vector3(g - 0.4, y + 2.1, float(w[0]) - 0.02), Vector3(g + 0.4, y + 2.13, float(w[0]) + 0.02), true)
			x = g + 0.36
	for b: Array in p["blocks"]:
		var y2 := s.sill if int(b[4]) == 0 else up_y(s.s)
		var a0 := Vector3(b[0], y2, b[2])
		var a1 := Vector3(b[1], y2 + 2.2, b[3])
		match String(b[5]):
			"wc":
				mb.col = Color(0.86, 0.87, 0.88)
				mb.add_box(a0, a1)
				# the folding door, a sign and a lamp: free
				var fx: float = b[1] if float(b[0]) < 0.0 else b[0]
				var sd := 1.0 if float(b[0]) < 0.0 else -1.0
				var zc := (float(b[2]) + float(b[3])) * 0.5
				mb.col = Color(0.72, 0.74, 0.77)
				mb.add_box(Vector3(fx - 0.02, y2 + 0.02, zc - 0.33), Vector3(fx + 0.02, y2 + 1.95, zc + 0.33))
				mb.col = Color(0.4, 0.42, 0.45)
				mb.add_box(Vector3(fx - 0.025, y2 + 0.02, zc - 0.01), Vector3(fx + 0.025, y2 + 1.95, zc + 0.01))
				mb.col = Color(0.3, 0.95, 0.45, 0.0)
				mb.add_box(Vector3(fx + sd * 0.03 - 0.01, y2 + 1.02, zc + 0.16), Vector3(fx + sd * 0.03 + 0.01, y2 + 1.07, zc + 0.27), true)
			"galley":
				mb.col = Color(0.74, 0.76, 0.79)
				mb.add_box(a0, a1)
				# trolleys below, ovens and drawers above, on the side towards the cabin
				var cabin_side := 1.0 if float(b[2]) + s.ln < float(s.s["d1"]) else -1.0
				var zf: float = b[3] if cabin_side > 0.0 else b[2]
				var x0: float = b[0]
				while x0 + 0.42 <= float(b[1]) + 0.01:
					mb.col = Color(0.55, 0.58, 0.63)
					mb.add_box(Vector3(x0 + 0.03, y2 + 0.05, zf - 0.02), Vector3(x0 + 0.39, y2 + 0.98, zf + 0.02))
					mb.col = Color(0.86, 0.4, 0.2) if int(x0 * 10.0) % 3 == 0 else Color(0.32, 0.35, 0.4)
					mb.add_box(Vector3(x0 + 0.15, y2 + 0.85, zf - 0.035), Vector3(x0 + 0.27, y2 + 0.9, zf + 0.035))
					mb.col = Color(0.62, 0.65, 0.69)
					mb.add_box(Vector3(x0 + 0.03, y2 + 1.35, zf - 0.02), Vector3(x0 + 0.39, y2 + 1.7, zf + 0.02))
					mb.add_box(Vector3(x0 + 0.03, y2 + 1.74, zf - 0.02), Vector3(x0 + 0.39, y2 + 2.1, zf + 0.02))
					x0 += 0.42
				mb.col = Color(0.3, 0.32, 0.36)
				mb.add_box(Vector3(b[0], y2 + 1.0, zf - 0.12), Vector3(b[1], y2 + 1.04, zf + 0.12), true)
	var st: Array = p["stairs"]
	if not st.is_empty():
		var r2: Rect2 = st[0]
		var n := 12
		for i in n:
			var h0 := lerpf(st[1], st[2], float(i + 1) / n)
			var z0 := lerpf(r2.position.y, r2.end.y, float(i) / n)
			var z1 := lerpf(r2.position.y, r2.end.y, float(i + 1) / n)
			mb.col = (li["tail"] as Color).lerp(Color(0.35, 0.36, 0.4), 0.45)
			mb.add_box(Vector3(-0.55, maxf(h0 - 0.45, float(st[1])), z0), Vector3(0.55, h0, z1), true)
			mb.col = Color(1.0, 0.93, 0.75, 0.0)
			mb.add_box(Vector3(-0.5, h0 - 0.03, z0 - 0.006), Vector3(0.5, h0 - 0.01, z0), true)
		for sd3: float in [-1.0, 1.0]:
			mb.col = Color(0.9, 0.9, 0.9)
			var x3 := sd3 * 0.6
			# the side of the stairs, a rail on it
			var lo := Vector3(x3, st[1], r2.position.y)
			var hi := Vector3(x3, st[2], r2.end.y)
			for side: float in [-1.0, 1.0]:
				_q(mb, lo + Vector3(side * 0.03, 0, 0), Vector3(x3 + side * 0.03, st[1], r2.end.y), hi + Vector3(side * 0.03, 0.9, 0), lo + Vector3(side * 0.03, 0.9, 0), Vector3(side, 0, 0))
			mb.col = Color(0.8, 0.68, 0.4)
			mb.add_cylinder(lo + Vector3(0, 0.92, 0), hi + Vector3(0, 0.92, 0), 0.03, 0.03, 6)
		# a rail round the opening upstairs
		mb.col = Color(0.8, 0.68, 0.4)
		mb.add_cylinder(Vector3(-0.6, float(st[2]) + 0.92, r2.position.y), Vector3(0.6, float(st[2]) + 0.92, r2.position.y), 0.03, 0.03, 6)
		for sd4: float in [-1.0, 1.0]:
			mb.add_cylinder(Vector3(sd4 * 0.6, float(st[2]) + 0.92, r2.position.y), Vector3(sd4 * 0.6, float(st[2]) + 0.92, r2.end.y), 0.03, 0.03, 6)
			var zz := r2.position.y
			while zz <= r2.end.y:
				mb.add_cylinder(Vector3(sd4 * 0.6, st[2], zz), Vector3(sd4 * 0.6, float(st[2]) + 0.92, zz), 0.015, 0.015, 5)
				zz += 0.55

## the bins over the seats; when open their doors stand up and one sees the bags
static func _bins(s: Airliner.Shape, p: Dictionary, open: bool) -> MeshBuilder:
	var mb := MeshBuilder.new()
	var two: bool = not (p["stairs"] as Array).is_empty()
	for sec: Array in p["secs"]:
		var deck := int(sec[3])
		if String(sec[0]) == "first" and s.a > 2.5:
			continue          # (first class has wardrobes instead: more air over the heads)
		var y := s.sill if deck == 0 else up_y(s.s)
		var ceil_y := y + (2.3 if two and deck == 0 else minf(2.32, s.top_at(float(p["front"][deck]) + 3.0) - y - 0.12))
		var z := float(sec[1])
		while z + 0.95 <= float(sec[2]):
			var d := z + s.ln + 0.5
			var lanes := [[-1.0, s.half_at(d, y + 1.75) - 0.12], [1.0, s.half_at(d, y + 1.75) - 0.12]]
			if s.a > 2.5 and (deck == 0 or not s.hump):
				lanes.append([0.0, 0.62])
			for ln: Array in lanes:
				var sd := float(ln[0])
				var h := float(ln[1])
				var y0 := y + 1.68
				var y1 := minf(ceil_y - 0.02, y + 2.2)
				if sd == 0.0:
					mb.col = Color(0.95, 0.95, 0.94)
					mb.add_box(Vector3(-h, y0 + 0.08, z + 0.01), Vector3(h, y1, z + 0.97), true)
					mb.col = Color(0.6, 0.62, 0.65)
					for e: float in [-1.0, 1.0]:
						mb.add_box(Vector3(e * h - 0.01, y0 + 0.14, z + 0.4), Vector3(e * h + 0.01, y0 + 0.17, z + 0.58))
					continue
				var xo := sd * h
				var xi := sd * (h - 0.58)
				var n := Vector3(-sd, -0.25, 0).normalized()
				# underneath: lamps and the call button
				mb.col = Color(0.9, 0.9, 0.89)
				_q(mb, Vector3(xo, y0, z), Vector3(xo, y0, z + 0.97), Vector3(xi, y0 + 0.05, z + 0.97), Vector3(xi, y0 + 0.05, z), Vector3.DOWN)
				mb.col = Color(1.0, 0.95, 0.8, 0.0)
				_q(mb, Vector3(sd * (h - 0.32), y0 + 0.015, z + 0.42), Vector3(sd * (h - 0.32), y0 + 0.015, z + 0.52), Vector3(sd * (h - 0.42), y0 + 0.02, z + 0.52), Vector3(sd * (h - 0.42), y0 + 0.02, z + 0.42), Vector3.DOWN)
				var isopen := open and absi(hash([int(z * 3.0), sd, deck])) % 3 != 0
				var xt := sd * (h - 0.48)
				if isopen:
					mb.col = Color(0.35, 0.36, 0.38)
					_q(mb, Vector3(xo - sd * 0.05, y0 + 0.06, z + 0.03), Vector3(xo - sd * 0.05, y0 + 0.06, z + 0.94), Vector3(xo - sd * 0.05, y1, z + 0.94), Vector3(xo - sd * 0.05, y1, z + 0.03), Vector3(-sd, 0, 0))
					mb.col = Color(0.7, 0.71, 0.72)
					_q(mb, Vector3(xo, y0 + 0.06, z), Vector3(xo, y0 + 0.06, z + 0.97), Vector3(xi, y0 + 0.07, z + 0.97), Vector3(xi, y0 + 0.07, z), Vector3.UP)
					for g in 2:
						mb.col = Color.from_hsv(float(absi(hash([z, sd, g])) % 100) / 100.0, 0.5, 0.45)
						mb.add_box(Vector3(minf(xo, xi) + 0.1, y0 + 0.07, z + 0.08 + g * 0.44), Vector3(maxf(xo, xi) - 0.1, y0 + 0.33 + 0.05 * g, z + 0.44 + g * 0.42))
					mb.col = Color(0.95, 0.95, 0.94)      # the raised door
					mb.add_box(Vector3(minf(xt, xt - sd * 0.44), y1 - 0.03, z + 0.01), Vector3(maxf(xt, xt - sd * 0.44), y1, z + 0.96), true)
				else:
					mb.col = Color(0.95, 0.95, 0.94)
					_q(mb, Vector3(xi, y0 + 0.05, z + 0.01), Vector3(xi, y0 + 0.05, z + 0.96), Vector3(xt, y1, z + 0.96), Vector3(xt, y1, z + 0.01), n)
					mb.col = Color(0.55, 0.57, 0.6)
					var hy := y0 + 0.12
					var hx := lerpf(xi, xt, 0.07 / maxf(y1 - y0 - 0.05, 0.1)) - sd * 0.004
					_q(mb, Vector3(hx, hy, z + 0.4), Vector3(hx, hy, z + 0.57), Vector3(hx + sd * 0.006, hy + 0.035, z + 0.57), Vector3(hx + sd * 0.006, hy + 0.035, z + 0.4), n)
			z += 0.98
	return mb

# ------------------------------------------------------------------ seats
static func seat_mesh(cls: String, airline: String) -> ArrayMesh:
	var k := "seat" + cls + airline
	if _cache.has(k):
		return _cache[k]
	var li: Dictionary = Air.LINES[airline]
	var mb := MeshBuilder.new()
	var main := (li["tail"] as Color).lerp(Color(0.35, 0.37, 0.42), 0.35)
	var acc: Color = li["line"]
	var shell := Color(0.82, 0.82, 0.81)
	# one unit wide (stretched to the width of the place), the seat looks along -Z, the origin is on the floor
	match cls:
		"eco":
			mb.col = Color(0.5, 0.52, 0.55)
			mb.add_box(Vector3(-0.42, 0.0, -0.12), Vector3(-0.36, 0.36, 0.2))
			mb.add_box(Vector3(0.36, 0.0, -0.12), Vector3(0.42, 0.36, 0.2))
			mb.col = main
			mb.add_box(Vector3(-0.42, 0.34, -0.26), Vector3(0.42, 0.47, 0.22), true)
			_back(mb, 0.42, 0.44, 1.05, 0.2, 0.34, 0.1)
			mb.col = acc
			_back(mb, 0.3, 1.0, 1.2, 0.325, 0.36, 0.085)
			mb.col = Color(0.3, 0.31, 0.34)
			for sd: float in [-1.0, 1.0]:
				mb.add_box(Vector3(sd * 0.47 - 0.03, 0.6, -0.18), Vector3(sd * 0.47 + 0.03, 0.65, 0.22), true)
			# behind it: a pocket, a folded table, a screen
			mb.col = Color(0.25, 0.26, 0.29)
			mb.add_box(Vector3(-0.32, 0.4, 0.31), Vector3(0.32, 0.62, 0.36), true)
			mb.col = Color(0.7, 0.71, 0.72)
			mb.add_box(Vector3(-0.36, 0.66, 0.355), Vector3(0.36, 0.86, 0.385), true)
			mb.col = Color(0.1, 0.1, 0.12)
			mb.add_box(Vector3(-0.27, 0.9, 0.4), Vector3(0.27, 1.12, 0.43), true)
			mb.col = Color(0.16, 0.42, 0.72, 0.0)
			mb.add_box(Vector3(-0.23, 0.925, 0.425), Vector3(0.23, 1.095, 0.436))
		"biz":
			mb.col = shell
			mb.add_box(Vector3(-0.49, 0.0, 0.42), Vector3(0.49, 1.15, 0.5))
			mb.add_box(Vector3(-0.49, 0.0, -0.3), Vector3(-0.4, 0.68, 0.45))
			mb.add_box(Vector3(0.4, 0.0, -0.3), Vector3(0.49, 0.68, 0.45))
			mb.col = main
			mb.add_box(Vector3(-0.38, 0.2, -0.34), Vector3(0.38, 0.46, 0.24), true)
			_back(mb, 0.38, 0.44, 1.14, 0.22, 0.4, 0.13)
			mb.add_box(Vector3(-0.34, 0.24, -0.72), Vector3(0.34, 0.36, -0.36), true)
			mb.col = acc
			_back(mb, 0.26, 1.02, 1.24, 0.35, 0.4, 0.1)
			mb.add_box(Vector3(-0.25, 0.47, 0.05), Vector3(0.05, 0.72, 0.17), true)
			mb.col = Color(0.1, 0.1, 0.12)
			mb.add_box(Vector3(-0.3, 0.76, 0.5), Vector3(0.3, 1.1, 0.53), true)
			mb.col = Color(0.16, 0.42, 0.72, 0.0)
			mb.add_box(Vector3(-0.27, 0.785, 0.525), Vector3(0.27, 1.075, 0.536))
		"first":
			# a little cabin: walls to the shoulder, a wide chair that becomes a bed, a lamp, a large screen
			mb.col = Color(0.42, 0.3, 0.2)
			mb.add_box(Vector3(-0.5, 0.0, 0.62), Vector3(0.5, 1.3, 0.68))
			mb.add_box(Vector3(-0.5, 0.0, -0.75), Vector3(-0.45, 1.05, 0.64))
			mb.add_box(Vector3(0.45, 0.0, -0.3), Vector3(0.5, 1.05, 0.64))
			mb.col = Color(0.85, 0.72, 0.42)
			mb.add_box(Vector3(-0.505, 1.05, -0.75), Vector3(-0.445, 1.07, 0.64))
			mb.add_box(Vector3(0.445, 1.05, -0.3), Vector3(0.505, 1.07, 0.64))
			mb.col = Color(0.9, 0.87, 0.8)
			mb.add_box(Vector3(-0.33, 0.12, -0.34), Vector3(0.33, 0.46, 0.26), true)
			_back(mb, 0.33, 0.44, 1.12, 0.26, 0.44, 0.15)
			mb.add_box(Vector3(-0.33, 0.12, -1.15), Vector3(0.33, 0.4, -0.72), true)
			mb.col = acc
			mb.add_box(Vector3(-0.28, 0.46, 0.1), Vector3(0.0, 0.74, 0.22), true)
			mb.col = Color(0.42, 0.3, 0.2)
			mb.add_box(Vector3(0.33, 0.0, -0.25), Vector3(0.45, 0.62, 0.5), true)
			mb.col = Color(1.0, 0.85, 0.55, 0.0)
			mb.add_box(Vector3(0.36, 0.8, 0.5), Vector3(0.42, 0.95, 0.6), true)
			mb.col = Color(0.08, 0.08, 0.1)
			mb.add_box(Vector3(-0.36, 0.62, 0.68), Vector3(0.36, 1.2, 0.71), true)
			mb.col = Color(0.12, 0.34, 0.62, 0.0)
			mb.add_box(Vector3(-0.34, 0.645, 0.7), Vector3(0.34, 1.175, 0.716))
	_cache[k] = mb.commit(null, material())
	return _cache[k]

## a back that leans: half width, from y0 to y1, z at the bottom and the top, thickness
static func _back(mb: MeshBuilder, w: float, y0: float, y1: float, z0: float, z1: float, th: float) -> void:
	var a := [Vector3(-w, y0, z0 - th), Vector3(w, y0, z0 - th), Vector3(w, y1, z1 - th), Vector3(-w, y1, z1 - th)]
	var b := [Vector3(-w, y0, z0), Vector3(w, y0, z0), Vector3(w, y1, z1), Vector3(-w, y1, z1)]
	var n := Vector3(0, z1 - z0, -(y1 - y0)).normalized()
	mb.add_quad(a[0], a[1], a[2], a[3], n)
	mb.add_quad(b[0], b[1], b[2], b[3], -n)
	mb.add_quad(a[3], a[2], b[2], b[3], Vector3.UP)
	mb.add_quad(a[0], a[3], b[3], b[0], Vector3.LEFT)
	mb.add_quad(a[1], a[2], b[2], b[1], Vector3.RIGHT)

func seat_xf(id: String) -> Transform3D:
	var q: Dictionary = plan["seats"][id]
	return Transform3D(Basis(), Vector3(q["x"], q["y"], q["z"]))

func _seats() -> void:
	# one group for each piece of the cabin, so what is far or behind is not drawn
	var groups := {}
	for id: String in plan["seats"]:
		var q: Dictionary = plan["seats"][id]
		var k := "%s:%s:%d" % [q["cls"], q["up"], int((float(q["z"]) + 60.0) / 9.0)]
		if not groups.has(k):
			groups[k] = []
		(groups[k] as Array).append(q)
	for k2: String in groups:
		var list: Array = groups[k2]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = seat_mesh(k2.split(":")[0], al)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(float(list[i]["w"]), 1, 1)), Vector3(list[i]["x"], list[i]["y"], list[i]["z"])))
		_mm(mm)

func _mm(mm: MultiMesh) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

# ------------------------------------------------------------------ passengers
## a sitting person of few triangles; eight kinds differ in skin, hair and trousers, the shirt takes the colour of the place
static func pax_mesh(kind: int) -> ArrayMesh:
	var k := "pax%d" % kind
	if _cache.has(k):
		return _cache[k]
	var mb := MeshBuilder.new()
	var skin: Color = Humanoid.SKIN_TONES[(kind * 3) % Humanoid.SKIN_TONES.size()]
	var hair: Color = Humanoid.HAIR_COLORS[kind % Humanoid.HAIR_COLORS.size()]
	var tr_ := [Color(0.16, 0.18, 0.26), Color(0.25, 0.25, 0.27), Color(0.35, 0.3, 0.24), Color(0.12, 0.12, 0.14)]
	var cloth := Color.from_hsv(fposmod(kind * 0.37, 1.0), 0.18 + 0.12 * (kind % 4), 0.45 + 0.07 * (kind % 6))
	var fem := kind % 2 == 1
	mb.col = cloth
	mb.add_cylinder(Vector3(0, 0.46, 0.06), Vector3(0, 0.86, 0.12), 0.17, 0.2, 8, true, 1.0)
	mb.add_sphere(Vector3(0, 0.88, 0.12), Vector3(0.22, 0.1, 0.13), 8, 4)
	for sd: float in [-1.0, 1.0]:
		mb.col = cloth
		mb.add_cylinder(Vector3(sd * 0.21, 0.88, 0.12), Vector3(sd * 0.25, 0.64, 0.02), 0.055, 0.045, 6)
		mb.col = skin
		mb.add_cylinder(Vector3(sd * 0.25, 0.64, 0.02), Vector3(sd * 0.12, 0.6, -0.2), 0.042, 0.035, 6)
		mb.col = tr_[kind % 4]
		mb.add_cylinder(Vector3(sd * 0.1, 0.53, 0.05), Vector3(sd * 0.11, 0.5, -0.36), 0.085, 0.065, 6)
		mb.add_cylinder(Vector3(sd * 0.11, 0.5, -0.36), Vector3(sd * 0.11, 0.08, -0.32), 0.062, 0.05, 6)
		mb.col = Color(0.1, 0.1, 0.1)
		mb.add_box(Vector3(sd * 0.11 - 0.05, 0.0, -0.5), Vector3(sd * 0.11 + 0.05, 0.09, -0.25))
	mb.col = skin
	mb.add_cylinder(Vector3(0, 0.92, 0.12), Vector3(0, 1.03, 0.11), 0.055, 0.05, 6)
	mb.add_sphere(Vector3(0, 1.13, 0.1), Vector3(0.09, 0.125, 0.11), 8, 6)
	mb.col = hair
	if kind % 5 != 4:
		mb.add_sphere(Vector3(0, 1.17, 0.125), Vector3(0.1, 0.105, 0.115), 8, 5)
	if fem:
		mb.add_sphere(Vector3(0, 1.04, 0.18), Vector3(0.11, 0.18, 0.06), 7, 5)
	_cache[k] = mb.commit(null, material())
	return _cache[k]

func _people(f: Dictionary) -> void:
	var by := {}
	for id: String in Air.taken(f):
		var kind := absi(hash([f["key"], id])) % 12
		if not by.has(kind):
			by[kind] = []
		(by[kind] as Array).append(id)
	for kind2: int in by:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pax_mesh(kind2)
		mm.instance_count = (by[kind2] as Array).size()
		for i in mm.instance_count:
			var id2: String = by[kind2][i]
			var t := seat_xf(id2) * Transform3D(Basis(Vector3.UP, (float(absi(hash(id2 + "y")) % 100) / 100.0 - 0.5) * 0.3), Vector3.ZERO)
			mm.set_instance_transform(i, t)
			pax[id2] = [mm, i, t]
		_mm(mm)

## the share of the passengers who are in already (they come in from the front, those at the back first)
var _in := 1.0
func fill(k: float) -> void:
	if is_equal_approx(k, _in):
		return
	_in = k
	for id: String in pax:
		var here := float(absi(hash(id + "in")) % 1000) / 1000.0 < k
		var e: Array = pax[id]
		(e[0] as MultiMesh).set_instance_transform(e[1], (e[2] as Transform3D) if here and not _full(id) else Transform3D(Basis().scaled(Vector3.ZERO), (e[2] as Transform3D).origin))

func _full(id: String) -> bool:
	return near.any(func(n: Dictionary) -> bool: return String(n["seat"]) == id)

## the nearest few are real people who move
func draw_near(at: Vector3, most := 7) -> void:
	var want := []
	for id: String in pax:
		var p: Vector3 = (pax[id][2] as Transform3D).origin
		if absf(p.y - at.y) < 1.2 and p.distance_squared_to(at) < 9.0 and float(absi(hash(id + "in")) % 1000) / 1000.0 < _in:
			want.append([p.distance_squared_to(at), id])
	want.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var ids := want.slice(0, most).map(func(q: Array) -> String: return q[1])
	for n: Dictionary in near.duplicate():
		if not ids.has(n["seat"]):
			near.erase(n)
			(n["h"] as Node).queue_free()
			var e: Array = pax[n["seat"]]
			(e[0] as MultiMesh).set_instance_transform(e[1], e[2])
	for id2: String in ids:
		if _full(id2):
			continue
		var r := RandomNumberGenerator.new()
		r.seed = hash(id2 + al)
		var h := Humanoid.new()
		h.set_look(Humanoid.random_look(r, 0.5))
		root.add_child(h)
		h.transform = (pax[id2][2] as Transform3D) * Transform3D(Basis(), Vector3(0, SIT_Y, -0.02))
		h.play("sit", 0.0)
		near.append({"h": h, "seat": id2})
		var e2: Array = pax[id2]
		(e2[0] as MultiMesh).set_instance_transform(e2[1], Transform3D(Basis().scaled(Vector3.ZERO), (e2[2] as Transform3D).origin))

const SIT_Y := 0.0

# ------------------------------------------------------------------ walking
## a step inside: only where there is a floor to stand on
func walk(from: Vector3, step: Vector3) -> Vector3:
	for tryd: Vector3 in [step, Vector3(step.x, 0, 0), Vector3(0, 0, step.z)]:
		var to := from + tryd
		var y := floor_at(to, from.y)
		if y > -900.0:
			return Vector3(to.x, y, to.z)
	return from

func floor_at(p: Vector3, y: float) -> float:
	var best := -999.0
	for z: Dictionary in zones:
		var r: Rect2 = z["r"]
		if p.x < r.position.x - 0.002 or p.x > r.end.x + 0.002 or p.z < r.position.y - 0.002 or p.z > r.end.y + 0.002:
			continue
		var h := lerpf(z["y0"], z["y1"], clampf((p.z - r.position.y) / r.size.y, 0.0, 1.0))
		h = clampf(h, shape.sill, up_y(spec))
		if absf(h - y) < 0.5 and (best < -900.0 or absf(h - y) < absf(best - y)):
			best = h
	return best

## the nearest free floor beside a seat
func aisle_of(id: String) -> Vector3:
	var s := seat_xf(id).origin
	var best := s
	var bd := 1e9
	for z: Dictionary in zones:
		var r: Rect2 = z["r"]
		if z.has("st") or absf(float(z["y0"]) - s.y) > 0.1 or r.size.y < 2.0 or s.z - 0.35 < r.position.y or s.z - 0.35 > r.end.y:
			continue          # (only the aisle along the row, not the gap at the curtain)
		var q := Vector3(clampf(s.x, r.position.x + 0.05, r.end.x - 0.05), s.y, clampf(s.z - 0.35, r.position.y + 0.02, r.end.y - 0.02))
		if q.distance_to(s) < bd:
			bd = q.distance_to(s)
			best = q
	return best

func door_pos() -> Vector3:
	return Vector3(-0.9, shape.sill, -shape.ln + float(spec["d1"]))
