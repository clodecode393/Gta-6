class_name Airliner
extends Node3D
## One of the eight aeroplanes: the outside (body, wings, engines, tail with the mark of the airline, gear, door), and,
## while the player is near or in it, the cabin. The origin is on the ground between the main wheels, the nose looks
## along -Z, the first door is on the left. The outer skin is not drawn from inside, so one looks out of every window.

var type := "b737"
var al := "MR"
var spec: Dictionary
var ln := 0.0                   # from the origin to the nose
var cabin: Cabin
var gear: MeshInstance3D
var leaf: Node3D                # the door
var fans: Array = []
var lights: Array = []          # little lamps: [node, "red" | "green" | "strobe" | "beacon"]
var door := 0.0                 # 0 shut, 1 open
var gear_k := 1.0               # 1 down, 0 up
var spin := 0.0                 # how fast the engines turn, 0..1
var stair: Node3D                # the steps of a private jet: they come down with its door
var _t := 0.0

static var _cache := {}

## the colours of an airline have changed: its meshes are made anew
static var _news := 0

static func forget(airline: String) -> void:
	_news += 1                       # (a mesh being worked out right now may still have the old colours)
	for k: String in _cache.keys():
		if k.trim_prefix(k.left(-airline.length())) == airline and Air.TYPES.has(k.left(-airline.length())):
			_cache.erase(k)
	Cabin.forget(airline)

static func create(t: String, airline: String) -> Airliner:
	var o := Airliner.new()
	o.type = t
	o.al = airline
	o.spec = Air.TYPES[t]
	o.ln = AirPath.ln(t)
	o._build()
	return o

## the numbers of a mesh can be worked out on a worker thread beforehand
static func ready_for(t: String, airline: String) -> bool:
	return _cache.has(t + airline)

static func prepare(t: String, airline: String) -> void:
	var k := t + airline
	if _cache.has(k):
		return
	var now := _news
	var s := Shape.new(t, airline)
	var parts := {"body": s.body(false), "far": s.body(true), "gear": s.gear(), "fan": s.fan(), "leaf": s.leaf(), "mesh": false}
	if now == _news:
		_cache[k] = parts

static func skin() -> StandardMaterial3D:
	if Mats._cache.has("airliner"):
		return Mats._cache["airliner"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.32
	m.metallic = 0.12
	Mats._cache["airliner"] = m
	return m

func _build() -> void:
	prepare(type, al)
	var c: Dictionary = _cache[type + al]
	if not bool(c["mesh"]):
		for k: String in ["body", "far", "gear", "fan", "leaf"]:
			c[k] = (c[k] as MeshBuilder).commit(null, skin())
		c["mesh"] = true
	var body := MeshInstance3D.new()
	body.mesh = c["body"]
	body.visibility_range_end = 420.0
	add_child(body)
	var far := MeshInstance3D.new()
	far.mesh = c["far"]
	far.visibility_range_begin = 420.0
	far.visibility_range_end = 9000.0
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)
	gear = MeshInstance3D.new()
	gear.mesh = c["gear"]
	gear.visibility_range_end = 900.0
	add_child(gear)
	leaf = Node3D.new()
	leaf.position = _door_at()
	add_child(leaf)
	var lm := MeshInstance3D.new()
	lm.mesh = c["leaf"]
	lm.position = -leaf.position
	lm.visibility_range_end = 420.0
	leaf.add_child(lm)
	if spec.has("jet"):
		_steps()
	for e: Vector3 in Shape.engines(spec, ln):
		var f := MeshInstance3D.new()
		f.mesh = c["fan"]
		f.position = e
		f.visibility_range_end = 120.0
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(f)
		fans.append(f)
	_titles()
	var hs := float(spec["span"]) * 0.5
	var wy := Shape.wing_y(spec, 1.0)
	var wz := Shape.wing_le(spec, ln, 1.0) + 0.6
	_light(Vector3(-hs, wy, wz), Color(1.0, 0.1, 0.05), "nav")
	_light(Vector3(hs, wy, wz), Color(0.1, 1.0, 0.25), "nav")
	_light(Vector3(0, float(spec["h"]) + float(spec["sill"]) - float(spec["h"]) * 0.36, 0), Color(1.0, 0.15, 0.1), "beacon")
	_light(Vector3(0, float(spec["sill"]) + 1.0, -ln + float(spec["l"]) + 0.1), Color(1, 1, 1), "strobe")

## the steps: they hang on the sill of the door, folded up behind it while it is shut
func _steps() -> void:
	stair = Node3D.new()
	stair.position = _door_at() + Vector3(0.12, -0.04, 0)
	stair.visible = false
	add_child(stair)
	var mb := MeshBuilder.new()
	var l := stair_len(spec)
	var c: Color = (Air.LINES[al]["body"] as Color).lerp(Color(0.7, 0.72, 0.75), 0.4)
	# along +Y while it is folded; it turns about Z until its end is on the ground
	var n := maxi(int(l / 0.33), 4)
	for i in n:
		var y := (i + 0.7) * l / n
		mb.col = Color(0.2, 0.21, 0.24)
		mb.add_box_t(Transform3D(Basis(Vector3.BACK, -PI * 0.25), Vector3(0.02, y, 0)), Vector3(0.05, 0.27, 0.74))
		mb.col = Color(1.0, 0.85, 0.5)
		mb.add_box(Vector3(0.0, y + 0.1, -0.34), Vector3(0.03, y + 0.125, 0.34))
	mb.col = c
	mb.add_box(Vector3(-0.07, 0.0, -0.44), Vector3(-0.03, l, 0.44), true)
	for sd: float in [-1.0, 1.0]:
		mb.add_box(Vector3(-0.05, 0.0, sd * 0.42 - 0.03), Vector3(0.12, l, sd * 0.42 + 0.03), true)
		mb.col = Color(0.8, 0.82, 0.85)
		for q: float in [0.12, 0.88]:
			mb.add_cylinder(Vector3(0.0, l * q, sd * 0.42), Vector3(0.62, l * q + 0.62, sd * 0.42), 0.018, 0.018, 6)
		mb.add_cylinder(Vector3(0.62, l * 0.12 + 0.62, sd * 0.42), Vector3(0.62, l * 0.88 + 0.62, sd * 0.42), 0.022, 0.022, 6)
		mb.col = c
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, skin())
	mi.visibility_range_end = 300.0
	stair.add_child(mi)

## the steps reach the ground at 45 degrees
static func stair_len(sp: Dictionary) -> float:
	return (float(sp["sill"]) - 0.05) / sin(PI * 0.25)

## where one stands at the foot of the steps, in the frame of the aeroplane
static func foot(t: String) -> Vector3:
	var sp: Dictionary = Air.TYPES[t]
	return Vector3(-float(sp["w"]) * 0.5 - float(sp["sill"]) - 0.45, 0.0, -AirPath.ln(t) + float(sp["d1"]))

func _door_at() -> Vector3:
	return Vector3(-float(spec["w"]) * 0.5, float(spec["sill"]), -ln + float(spec["d1"]))

func _light(p: Vector3, c: Color, kind: String) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.3, 1.3)
	mi.mesh = q
	var key := "airlight_" + c.to_html()
	if not Mats._cache.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_color = c
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.width = 32
		g.height = 32
		var gr := Gradient.new()
		gr.set_color(0, Color.WHITE)
		gr.set_color(1, Color(1, 1, 1, 0))
		gr.add_point(0.25, Color(1, 1, 1, 0.55))
		g.gradient = gr
		m.albedo_texture = g
		Mats._cache[key] = m
	mi.material_override = Mats._cache[key]
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 4000.0
	add_child(mi)
	lights.append([mi, kind])

func _titles() -> void:
	var li: Dictionary = Air.LINES[al]
	var h := float(spec["h"])
	var sh := Shape.new(type, al)
	var two: bool = not (spec["up"] as Array).is_empty()
	var y := float(spec["sill"]) + (2.42 if two else 1.52 + h * 0.105)      # (over the windows, or between the two rows of them)
	UIStyle.theme()
	for sd: float in [-1.0, 1.0]:
		for it: Array in [[String(li["name"]).to_upper(), y, -ln + float(spec["d1"]) + float(spec["l"]) * (0.15 if two else 0.13), 1.15 if two else h * 0.165, li["tail"], 700.0],
				[String(spec["name"]), float(spec["sill"]) + 1.95, -ln + float(spec["l"]) * 0.72, minf(h * 0.075, 0.42), Color(0.25, 0.27, 0.3), 160.0]]:
			var l := Label3D.new()
			l.text = it[0]
			l.font = UIStyle.title_font
			l.font_size = 96
			l.outline_size = 0
			l.pixel_size = float(it[3]) / 70.0
			l.modulate = it[4]
			l.shaded = true
			l.double_sided = false
			l.visibility_range_end = it[5]
			var dd := float(it[2]) + ln
			var x := sh.half_at(dd, it[1]) + 0.05
			var sl := atan2(sh.half_at(dd, float(it[1]) - 0.3) - sh.half_at(dd, float(it[1]) + 0.3), 0.6)
			l.transform = Transform3D(Basis(Vector3.UP, sd * PI * 0.5) * Basis(Vector3.RIGHT, -sl), Vector3(sd * x, it[1], it[2]))
			add_child(l)

# ------------------------------------------------------------------ what moves
func _process(delta: float) -> void:
	_t += delta
	if spin > 0.01:
		for f: MeshInstance3D in fans:
			f.rotation.z += delta * (2.0 + spin * 26.0)
	var blink := fmod(_t, 1.3)
	var dark := GameWorld.instance != null and GameWorld.instance.sky != null and float(GameWorld.instance.sky.lights_on) > 0.25
	for l: Array in lights:
		match String(l[1]):
			"nav": (l[0] as Node3D).visible = dark and spin > 0.0
			"beacon": (l[0] as Node3D).visible = spin > 0.0 and blink < 0.16
			_: (l[0] as Node3D).visible = spin > 0.0 and (blink > 0.6 and blink < 0.68 or blink > 0.76 and blink < 0.84)

## 0 shut … 1 open: the door swings out and stays in front of the opening
func set_door(k: float) -> void:
	door = clampf(k, 0.0, 1.0)
	if stair != null:
		# the door of a jet goes in and forward, the steps come down
		leaf.position = _door_at() + Vector3(0.14 * smoothstep(0.0, 0.3, door), 0, -1.05 * smoothstep(0.2, 0.7, door))
		leaf.visible = door < 0.7
		stair.visible = door > 0.3
		var u := smoothstep(0.3, 1.0, door)
		stair.rotation.z = PI * 0.75 * u
		stair.scale = Vector3(1, lerpf(minf(1.0, 1.6 / stair_len(spec)), 1.0, u), 1)
		return
	leaf.position = _door_at() + Vector3(-0.75 * smoothstep(0.0, 0.4, door), 0, -1.25 * smoothstep(0.25, 1.0, door))

func set_gear(k: float) -> void:
	gear_k = clampf(k, 0.0, 1.0)
	gear.visible = gear_k > 0.02
	gear.position.y = (1.0 - gear_k) * (float(spec["sill"]) * 0.62)
	gear.scale = Vector3(1, lerpf(0.35, 1.0, gear_k), 1)

func cabin_on(f: Dictionary) -> Cabin:
	if cabin == null:
		cabin = Cabin.new(type, al, f) if not spec.has("jet") else Late.of("JetCabin").new(type, al, f)
		add_child(cabin.root)
	return cabin

func cabin_off() -> void:
	if cabin != null:
		cabin.free_all()
		cabin.root.queue_free()
		cabin = null

## solid boxes of a standing aeroplane in its own frame: [centre, size]
static func boxes(t: String) -> Array:
	var s: Dictionary = Air.TYPES[t]
	var l := AirPath.ln(t)
	var out := [[Vector3(0, Shape.axis(s), -l + float(s["l"]) * 0.5), Vector3(float(s["w"]) * 0.86, float(s["h"]) * 0.84, float(s["l"]) * 0.9)],
		[Vector3(0, float(s["sill"]) * 0.3, -l + float(s["l"]) * (0.13 if s.has("jet") else 0.09)), Vector3(0.7, float(s["sill"]) * 0.6, 1.0)], [Vector3(0, float(s["sill"]) * 0.35, 0.5), Vector3(float(s["w"]) * 1.35, float(s["sill"]) * 0.7, 2.4)]]
	for e: Vector3 in Shape.engines(s, l):
		out.append([e + Vector3(0, 0, float(s["er"]) * 1.4), Vector3(float(s["er"]) * 1.9, float(s["er"]) * 1.9, float(s["er"]) * 3.2)])
	return out


# ====================================================================== the outside
class Shape:
	var s: Dictionary
	var li: Dictionary
	var ln: float
	var l: float
	var a: float               # half the width
	var b: float               # half the height
	var cy: float              # height of the axis
	var sill: float
	var hump := false
	var blunt := 1.0
	var rear := false          # a private jet: engines at the tail, the tailplane on top of the fin
	var ws := 0.56             # from window to window
	var wh := 0.14             # half a window
	var dh := 2.0              # height of the door
	var tl := 0.0              # length of the tail cone
	var paint := {}            # colours of the walls inside, when they are not the usual ones

	func _init(type: String, al: String) -> void:
		s = Air.TYPES[type]
		li = Air.LINES[al]
		ln = AirPath.ln(type)
		l = s["l"]
		a = float(s["w"]) * 0.5
		b = float(s["h"]) * 0.5
		sill = s["sill"]
		cy = axis(s)
		hump = type == "b747"
		blunt = 1.18 if type.begins_with("a") else 1.42
		rear = s.has("ax")
		tl = a * 5.0
		if rear:
			blunt = 1.95
			ws = 0.94
			wh = 0.23
			dh = 1.72
			tl = minf(a * 6.0, l - float(s["d1"]) - float(s["room"]) - 0.9)

	static func axis(sp: Dictionary) -> float:
		return float(sp["sill"]) + (1.1 if float(sp["h"]) > 8.0 else float(sp["h"]) * float(sp.get("ax", 0.1)))

	static func half_width(sp: Dictionary, y: float) -> float:
		var u := (y - axis(sp)) / (float(sp["h"]) * 0.5)
		return float(sp["w"]) * 0.5 * sqrt(maxf(1.0 - u * u, 0.02))

	## how much the side leans inwards at a height
	static func slope(sp: Dictionary, y: float) -> float:
		var u := clampf((y - axis(sp)) / (float(sp["h"]) * 0.5), -0.95, 0.95)
		return atan(u / sqrt(1.0 - u * u) * float(sp["w"]) / float(sp["h"]))

	# d = metres from the nose, g = angle: 0 right, PI/2 up, PI left
	func point(d: float, g: float, off := 0.0) -> Vector3:
		var nl := a * 2.0 * blunt
		var k := 1.0
		var oy := 0.0
		if d < nl:
			var u := clampf(1.0 - d / nl, 0.0, 1.0)
			k = pow(maxf(1.0 - u * u, 0.0), 0.62)
			oy = -u * u * b * 0.42
		elif d > l - tl:
			var u2 := clampf((d - (l - tl)) / tl, 0.0, 1.0)
			k = 1.0 - 0.91 * pow(u2, 1.6)
			oy = pow(u2, 1.6) * b * 0.72
		var c := cos(g)
		var si := sin(g)
		var up := b
		if hump and si > 0.0:
			up += 1.95 * smoothstep(1.5, 7.5, d) * (1.0 - smoothstep(19.0, 27.0, d))
		return Vector3(c * (a * k + off), cy + oy + si * ((up if si > 0.0 else b) * k + off), -ln + d)

	func normal(d: float, g: float) -> Vector3:
		var p := point(d, g)
		var q := point(d + 0.05, g) - p
		var r := point(d, g + 0.02) - p
		var n := q.cross(r).normalized()
		return n if n.dot(Vector3(cos(g), sin(g), 0)) >= 0.0 else -n

	## a piece of the skin
	func patch(mb: MeshBuilder, d0: float, d1: float, g0: float, g1: float, off: float, c: Color, nd := 1, ng := 1) -> void:
		mb.col = c
		for i in nd:
			for j in ng:
				var x0 := lerpf(d0, d1, float(i) / nd)
				var x1 := lerpf(d0, d1, float(i + 1) / nd)
				var y0 := lerpf(g0, g1, float(j) / ng)
				var y1 := lerpf(g0, g1, float(j + 1) / ng)
				var n := normal((x0 + x1) * 0.5, (y0 + y1) * 0.5)
				var v0 := mb.add_vert(point(x0, y0, off), normal(x0, y0), Vector2.ZERO)
				var v1 := mb.add_vert(point(x1, y0, off), normal(x1, y0), Vector2.ZERO)
				var v2 := mb.add_vert(point(x1, y1, off), normal(x1, y1), Vector2.ZERO)
				var v3 := mb.add_vert(point(x0, y1, off), normal(x0, y1), Vector2.ZERO)
				mb.tri_idx(v0, v1, v2, n)
				mb.tri_idx(v0, v2, v3, n)

	func angle_at(y: float, left: bool) -> float:
		var u := clampf((y - cy) / b, -0.999, 0.999)
		var g := asin(u)
		return PI - g if left else g

	func body(far: bool) -> MeshBuilder:
		var mb := MeshBuilder.new()
		var nl := a * 2.0 * blunt
		var ds: Array = []
		for u: float in ([0.0, 0.25, 0.6, 1.0] if far else [0.0, 0.03, 0.09, 0.18, 0.3, 0.45, 0.62, 0.8, 1.0]):
			ds.append(nl * u)
		if hump:
			ds += [12.0, 19.0, 21.0, 23.0, 25.0, 27.0] if not far else [12.0, 19.0, 27.0]
		if not far:
			ds += [float(s["d1"]) - 0.5, float(s["d1"]) + 0.5]
		for u2: float in ([0.0, 0.4, 0.8, 1.0] if far else [0.0, 0.15, 0.3, 0.45, 0.6, 0.75, 0.88, 1.0]):
			ds.append(l - tl + tl * u2)
		ds.sort()
		var gs: Array = []
		var n := 8 if far else 22
		for i in n:
			gs.append(TAU * i / n - PI * 0.5)
		var belly := cy - b * 0.42
		var st0 := sill + 0.12
		var st1 := sill + 0.62
		for y: float in [belly, st0, st1]:
			gs.append(angle_at(y, false))
			gs.append(angle_at(y, true))
		var gf := angle_at(sill, true)
		var gt := angle_at(sill + dh, true)
		if not far:
			gs += [gf, gt]
		gs.sort()
		var gl: Array = []
		for g: float in gs:
			if gl.is_empty() or g - float(gl[-1]) > 0.012:
				gl.append(g)
			elif absf(g - gf) < 0.001 or absf(g - gt) < 0.001:
				gl[-1] = g
		var white: Color = li["body"]
		var line: Color = li["line"]
		var tail: Color = li["tail"]
		for i2 in ds.size() - 1:
			var d0: float = ds[i2]
			var d1: float = ds[i2 + 1]
			if d1 - d0 < 0.005:
				continue
			for j in gl.size():
				var g0: float = gl[j]
				var g1: float = gl[(j + 1) % gl.size()] + (TAU if j == gl.size() - 1 else 0.0)
				var gm := (g0 + g1) * 0.5
				var ym := cy + sin(gm) * b
				if not far and absf(d0 - float(s["d1"]) + 0.5) < 0.01 and gm > gt and gm < gf:
					continue          # (the doorway)
				var c := white
				if ym < belly:
					c = Color(0.62, 0.64, 0.67)
				elif ym > st0 and ym < st1 and d0 > nl * 0.4:
					c = line
				if d0 >= l - tl * (0.62 if not rear else 0.35) and ym > belly:
					c = tail
				patch(mb, d0, d1, g0, g1, 0.0, c)
		if not far:
			_windows(mb)
		else:
			for sd in [false, true]:
				patch(mb, nl, l - tl, angle_at(sill + 0.95, sd), angle_at(sill + 1.35, sd), 0.03, Color(0.2, 0.23, 0.28), 1, 1)
		# the windows of the cockpit
		var glass := Color(0.06, 0.08, 0.1)
		var gy := 0.62 if not hump else 1.0
		var c0 := nl * (0.16 if not hump else 0.42)
		var c1 := nl * (0.36 if not hump else 0.6)
		for sd2 in [false, true]:
			for w in 3:
				var q0 := lerpf(PI * 0.5 - 0.03, gy - 0.18, float(w) / 3.0 + 0.012)
				var q1 := lerpf(PI * 0.5 - 0.03, gy - 0.18, float(w + 1) / 3.0 - 0.012)
				if sd2:
					q0 = PI - q0
					q1 = PI - q1
				patch(mb, c0 + 0.22 * w, c1 + 0.28 * w, q0, q1, 0.025, glass, 2, 2)
		_wings(mb, far)
		_tail(mb, far)
		_engines(mb, far)
		return mb

	func _windows(mb: MeshBuilder) -> void:
		var glass := Color(0.09, 0.11, 0.14)
		var frame := Color(0.75, 0.77, 0.8)
		var from := float(s["d1"]) + (1.4 if not rear else 1.3)
		var to := l - tl + a * (1.1 if not rear else 0.2)
		for deck in (0 if s.has("freight") else (2 if not (s["up"] as Array).is_empty() else 1)):
			var y := sill + (0.98 if deck == 0 else Cabin.up_y(s) - sill + 0.95)
			var d := from if deck == 0 else 8.5
			var e := to if deck == 0 else (24.0 if hump else l - tl)
			while d < e:
				for left in [false, true]:
					var g0 := _ang(d, y, left)
					var g1 := _ang(d, y + 0.4, left)
					if rear:
						patch(mb, d - wh - 0.04, d + wh + 0.04, _ang(d, y - 0.05, left), _ang(d, y + 0.45, left), 0.008, frame)
					patch(mb, d - wh, d + wh, g0, g1, 0.012, glass)
				d += ws
		# the seams of the doors
		for dd: float in ([float(s["d1"]), l - tl - 0.6] if not rear else [float(s["d1"])]) + ([l * 0.45] if a > 2.5 else []):
			for left2 in [false, true]:
				var f0 := angle_at(sill, left2)
				if rear and not left2:
					continue
				var f1 := angle_at(sill + dh, left2)
				var t := 0.02 if not left2 else -0.02
				for e2: Array in [[dd - 0.54, dd - 0.5, f0, f1], [dd + 0.5, dd + 0.54, f0, f1], [dd - 0.54, dd + 0.54, f1, f1 + t], [dd - 0.54, dd + 0.54, f0 - t, f0]]:
					patch(mb, e2[0], e2[1], e2[2], e2[3], 0.01, frame)

	## the angle at which the skin has the height y (the hump changes it)
	func _ang(d: float, y: float, left: bool) -> float:
		var up := b
		if hump:
			up += 1.95 * smoothstep(1.5, 7.5, d) * (1.0 - smoothstep(19.0, 27.0, d))
		var u := clampf((y - cy) / (up if y > cy else b), -0.99, 0.99)
		return PI - asin(u) if left else asin(u)

	## half the inner width at a height, d metres from the nose
	func half_at(d: float, y: float) -> float:
		var g := _ang(d, y, false)
		return point(d, g).x

	## the highest point of the body there
	func top_at(d: float) -> float:
		return point(d, PI * 0.5).y

	# ---------------------------------------------------------------- wings
	static func wing_c(sp: Dictionary, u: float) -> float:
		var c0 := float(sp["l"]) * (0.185 if float(sp["h"]) < 8.0 else 0.235)
		return lerpf(c0, c0 * 0.52, u / 0.36) if u < 0.36 else lerpf(c0 * 0.52, c0 * 0.17, (u - 0.36) / 0.64)

	static func wing_le(sp: Dictionary, ln_: float, u: float) -> float:
		var sw := tan(deg_to_rad(27.0 if float(sp["w"]) < 5.0 else 34.0))
		return -ln_ + float(sp["l"]) * ((0.33 if float(sp["h"]) < 8.0 else 0.29) if not sp.has("ax") else 0.4) + u * float(sp["span"]) * 0.5 * sw

	static func wing_y(sp: Dictionary, u: float) -> float:
		var bend: float = {"raked": 0.045, "curved": 0.045}.get(String(sp["tip"]), 0.02)
		return axis(sp) - float(sp["h"]) * 0.5 * (0.66 if not sp.has("ax") else 0.87) + u * float(sp["span"]) * 0.5 * 0.095 + u * u * float(sp["span"]) * 0.5 * bend

	func _wings(mb: MeshBuilder, far: bool) -> void:
		var us: Array = [0.02, 0.36, 1.0] if far else [0.02, 0.12, 0.24, 0.36, 0.55, 0.78, 1.0]
		var hs := float(s["span"]) * 0.5
		for sd: float in [-1.0, 1.0]:
			for i in us.size() - 1:
				var u0: float = us[i]
				var u1: float = us[i + 1]
				_panel(mb, Vector3(sd * u0 * hs, wing_y(s, u0), wing_le(s, ln, u0)), wing_c(s, u0), Vector3(sd * u1 * hs, wing_y(s, u1), wing_le(s, ln, u1)), wing_c(s, u1), 0.115, Color(0.7, 0.72, 0.75), Vector3.UP, far)
			_tip(mb, sd, hs, far)
			if not far:
				# the fairings of the flaps
				for f: float in [0.2, 0.42, 0.6]:
					var z := wing_le(s, ln, f) + wing_c(s, f)
					mb.col = Color(0.62, 0.64, 0.67)
					mb.add_sphere(Vector3(sd * f * hs, wing_y(s, f) - 0.22, z - 0.2), Vector3(0.2, 0.24, a * 0.75), 6, 4)
		# the fairing under the belly where the wings meet
		mb.col = Color(0.62, 0.64, 0.67)
		# (in a private jet the floor lies low: it stays under it)
		mb.add_sphere(Vector3(0, cy - b * (0.72 if not rear else 0.93), wing_le(s, ln, 0.0) + wing_c(s, 0.0) * 0.52), Vector3(a * 1.06, b * (0.42 if not rear else 0.36), wing_c(s, 0.0) * 0.72), 6 if far else 12, 4 if far else 7)

	func _tip(mb: MeshBuilder, sd: float, hs: float, far: bool) -> void:
		var p := Vector3(sd * hs, wing_y(s, 1.0), wing_le(s, ln, 1.0))
		var c := wing_c(s, 1.0)
		var col: Color = li["tail"]
		var k := hs / 30.0
		match String(s["tip"]):
			"winglet", "sharklet":
				var h := 2.3 * maxf(k, 0.85)
				_panel(mb, p, c, p + Vector3(sd * 0.55, h, c * 0.9), c * 0.4, 0.09, col, Vector3(-sd, 0.2, 0), far)
			"scimitar":
				_panel(mb, p, c, p + Vector3(sd * 0.5, 2.2, c * 0.9), c * 0.35, 0.09, col, Vector3(-sd, 0.2, 0), far)
				_panel(mb, p + Vector3(0, 0, c * 0.25), c * 0.6, p + Vector3(sd * 0.35, -0.8, c * 0.85), c * 0.25, 0.09, col, Vector3(-sd, 0.2, 0), far)
			"curved":
				_panel(mb, p, c, p + Vector3(sd * 1.0, 1.0, c * 0.7), c * 0.7, 0.09, Color(0.7, 0.72, 0.75), Vector3(-sd * 0.7, 0.7, 0), far)
				_panel(mb, p + Vector3(sd * 1.0, 1.0, c * 0.7), c * 0.7, p + Vector3(sd * 1.3, 2.7, c * 1.6), c * 0.2, 0.08, col, Vector3(-sd, 0.1, 0), far)
			"raked":
				_panel(mb, p, c, p + Vector3(sd * 2.4, 0.5, 3.1), c * 0.15, 0.09, Color(0.7, 0.72, 0.75), Vector3.UP, far)
			"fence":
				_panel(mb, p, c, p + Vector3(0, 1.3, c * 0.75), c * 0.3, 0.07, col, Vector3(-sd, 0, 0), far)
				_panel(mb, p, c, p + Vector3(0, -1.2, c * 0.75), c * 0.3, 0.07, col, Vector3(-sd, 0, 0), far)

	## a piece of a wing between two profiles; `up` = the side that is curved
	func _panel(mb: MeshBuilder, p0: Vector3, c0: float, p1: Vector3, c1: float, th: float, c: Color, up: Vector3, far := false) -> void:
		var prof: Array = [[0.0, 0.0], [0.3, 0.6], [1.0, 0.0], [0.3, -0.4]] if far else [[0.0, 0.0], [0.03, 0.3], [0.12, 0.5], [0.35, 0.6], [0.7, 0.32], [1.0, 0.02], [0.7, -0.16], [0.35, -0.36], [0.1, -0.32]]
		var n := prof.size()
		var u := up.normalized()
		mb.col = c
		var r0 := PackedVector3Array()
		var r1 := PackedVector3Array()
		for q: Array in prof:
			r0.append(p0 + Vector3(0, 0, float(q[0]) * c0) + u * float(q[1]) * th * c0)
			r1.append(p1 + Vector3(0, 0, float(q[0]) * c1) + u * float(q[1]) * th * c1)
		var mid := (p0 + p1) * 0.5 + Vector3(0, 0, (c0 + c1) * 0.2)
		for i in n:
			var j := (i + 1) % n
			var nn := (r1[i] - r0[i]).cross(r0[j] - r0[i]).normalized()
			if nn.dot((r0[i] + r0[j] + r1[i] + r1[j]) * 0.25 - mid) < 0.0:
				nn = -nn
			mb.add_quad(r0[i], r0[j], r1[j], r1[i], nn)
		for i2 in range(1, n - 1):      # the end
			var ne := (p1 - p0).normalized()
			mb.add_tri(r1[0], r1[i2], r1[i2 + 1], ne)

	# ---------------------------------------------------------------- tail
	func _tail(mb: MeshBuilder, far: bool) -> void:
		var white: Color = li["body"]
		var c: Color = li["tail"]
		var top := float(s["tail"])
		var y0 := cy + b * 0.86
		var h := top - y0
		var rc := h * 0.95
		var z0 := -ln + l - rc - h * 0.42
		_panel(mb, Vector3(0, y0, z0), rc, Vector3(0, top, z0 + h * 0.82), rc * 0.38, 0.1, c, Vector3.RIGHT, far)
		_panel(mb, Vector3(0, y0, z0), rc, Vector3(0, top, z0 + h * 0.82), rc * 0.38, 0.1, c, Vector3.LEFT, far)
		_panel(mb, Vector3(0, y0 - 0.4, z0 - h * 0.45), h * 0.6, Vector3(0, y0 + h * 0.12, z0 + h * 0.08), h * 0.5, 0.06, c, Vector3.RIGHT, far)
		# the tailplane
		var hs := float(s["span"]) * 0.185
		if rear:
			# on top of the fin
			for sd2: float in [-1.0, 1.0]:
				_panel(mb, Vector3(sd2 * 0.05, top - 0.1, z0 + h * 0.8), rc * 0.5, Vector3(sd2 * hs, top + 0.02, z0 + h * 0.8 + hs * 0.55), rc * 0.24, 0.08, c, Vector3.UP, far)
			mb.col = c
			mb.add_sphere(Vector3(0, top - 0.1, z0 + h * 0.8 + rc * 0.25), Vector3(0.12, 0.13, rc * 0.34), 7, 5)
			_mark(mb, Vector3(0, y0 + h * 0.5, z0 + h * 0.78), h * 0.24)
			return
		for sd: float in [-1.0, 1.0]:
			_panel(mb, Vector3(sd * a * 0.18, cy + b * 0.42, -ln + l - a * 2.3 - hs * 0.28), hs * 0.52, Vector3(sd * hs, cy + b * 0.42 + hs * 0.11, -ln + l - a * 2.3 + hs * 0.42), hs * 0.2, 0.09, Color(0.7, 0.72, 0.75) if white.r > 0.5 else white, Vector3.UP, far)
		_mark(mb, Vector3(0, y0 + h * 0.52, z0 + h * 0.86), h * 0.23)

	## the emblem on the fin: every airline has its own simple shape
	func _mark(mb: MeshBuilder, p: Vector3, r: float) -> void:
		for sd: float in [-1.0, 1.0]:
			var x := sd * (r * 0.42)
			var at := func(u: float, v: float) -> Vector3: return Vector3(x, p.y + v * r, p.z - sd * u * r)
			var n := Vector3(sd, 0, 0)
			mb.col = li["line"]
			match String(li["mark"]):
				"sun":
					for i in 12:
						var g0 := TAU * i / 12.0
						var g1 := TAU * (i + 1) / 12.0
						mb.add_tri(at.call(0, 0), at.call(cos(g0) * 0.55, sin(g0) * 0.55), at.call(cos(g1) * 0.55, sin(g1) * 0.55), n)
						mb.add_tri(at.call(cos(g0) * 0.66, sin(g0) * 0.66), at.call(cos(g1) * 0.66, sin(g1) * 0.66), at.call(cos((g0 + g1) * 0.5), sin((g0 + g1) * 0.5)), n)
				"star":
					for i2 in 5:
						var h0 := TAU * i2 / 5.0 + PI * 0.5
						mb.add_quad(at.call(0, 0), at.call(cos(h0 - 0.62) * 0.42, sin(h0 - 0.62) * 0.42), at.call(cos(h0), sin(h0)), at.call(cos(h0 + 0.62) * 0.42, sin(h0 + 0.62) * 0.42), n)
				"gem":
					mb.add_quad(at.call(-0.8, 0.25), at.call(-0.45, 0.7), at.call(0.45, 0.7), at.call(0.8, 0.25), n)
					mb.add_tri(at.call(-0.8, 0.17), at.call(0.8, 0.17), at.call(0.0, -0.9), n)
				"palm":
					mb.add_quad(at.call(-0.08, -0.9), at.call(0.1, -0.9), at.call(0.14, 0.2), at.call(0.02, 0.2), n)
					for i3 in 6:
						var q := PI * (i3 + 0.1) / 5.4 - 0.15
						mb.add_tri(at.call(0.08, 0.2), at.call(0.08 + cos(q) * 0.95, 0.2 + sin(q) * 0.7), at.call(0.08 + cos(q + 0.3) * 0.6, 0.2 + sin(q + 0.3) * 0.6), n)
				"logo":
					var k := 0
					for q: Array in BrandLogo.polys(li["logo"]):
						k += 1
						var pg: PackedVector2Array = q[0]
						mb.col = q[1]
						var ids := Geometry2D.triangulate_polygon(pg)
						var up := Vector3(sd * k * 0.012, 0, 0)
						for t in ids.size() / 3:
							var v: Array = [pg[ids[t * 3]] * 1.15, pg[ids[t * 3 + 1]] * 1.15, pg[ids[t * 3 + 2]] * 1.15]
							mb.add_tri(at.call(v[0].x, v[0].y) + up, at.call(v[1].x, v[1].y) + up, at.call(v[2].x, v[2].y) + up, n)
				"peak":
					mb.add_quad(at.call(-0.95, -0.6), at.call(-0.22, 0.42), at.call(0.22, 0.42), at.call(0.95, -0.6), n)
					mb.col = Color(1.0, 0.55, 0.15)
					mb.add_tri(at.call(-0.16, 0.5), at.call(0.16, 0.5), at.call(0.0, 0.98), n)

	# ---------------------------------------------------------------- engines
	static func engines(sp: Dictionary, ln_: float) -> Array:
		var out := []
		if sp.has("ax"):
			for sd0: float in [-1.0, 1.0]:
				var e0: float = sp["er"]
				out.append(Vector3(sd0 * (float(sp["w"]) * 0.5 + e0 * 1.12), axis(sp) + float(sp["h"]) * 0.2, -ln_ + float(sp["l"]) * 0.685))
			return out
		var us: Array = [0.315] if int(sp["eng"]) == 2 else [0.366, 0.644]
		for u: float in us:
			for sd: float in [-1.0, 1.0]:
				var er: float = sp["er"]
				out.append(Vector3(sd * u * float(sp["span"]) * 0.5, maxf(wing_y(sp, u) - er * 0.98, er * 1.06 + 0.42), wing_le(sp, ln_, u) - er * 1.75))
		return out

	func _engines(mb: MeshBuilder, far: bool) -> void:
		var er: float = s["er"]
		var seg := 8 if far else 18
		for e: Vector3 in engines(s, ln):
			var prof: Array = [[0.0, 0.93], [0.12, 1.0], [0.9, 1.05], [2.0, 0.98], [3.0, 0.8]]
			var last := Vector2.ZERO
			for i in prof.size() - 1:
				mb.col = Color(0.82, 0.84, 0.86) if i == 0 else (li["tail"] if i < 3 else Color(0.55, 0.57, 0.6))
				mb.add_cylinder(e + Vector3(0, 0, float(prof[i][0]) * er), e + Vector3(0, 0, float(prof[i + 1][0]) * er), float(prof[i][1]) * er, float(prof[i + 1][1]) * er, seg, false)
			mb.col = Color(0.35, 0.34, 0.33)
			mb.add_cylinder(e + Vector3(0, 0, 2.9 * er), e + Vector3(0, 0, 3.7 * er), 0.55 * er, 0.4 * er, seg, false)
			mb.add_cylinder(e + Vector3(0, 0, 3.6 * er), e + Vector3(0, 0, 4.3 * er), 0.28 * er, 0.03 * er, seg, true)
			mb.col = Color(0.09, 0.09, 0.1)
			_ring(mb, e + Vector3(0, 0, 0.02 * er), 0.93 * er, e + Vector3(0, 0, 0.72 * er), 0.86 * er, seg)
			mb.add_cylinder(e + Vector3(0, 0, 0.74 * er), e + Vector3(0, 0, 0.76 * er), 0.87 * er, 0.87 * er, seg, true)
			_disc(mb, e + Vector3(0, 0, 3.0 * er), 0.8 * er, seg)
			# the pylon
			var u := absf(e.x) / (float(s["span"]) * 0.5)
			mb.col = Color(0.7, 0.72, 0.75)
			if rear:
				var ix := signf(e.x) * a * 0.55
				mb.add_box(Vector3(minf(ix, e.x), e.y - 0.1, e.z + er * 0.9), Vector3(maxf(ix, e.x), e.y + 0.1, e.z + er * 2.9), true)
				continue
			mb.add_box(Vector3(e.x - er * 0.1, e.y + er * 0.7, e.z + er * 0.9), Vector3(e.x + er * 0.1, wing_y(s, u) + 0.05, wing_le(s, ln, u) + wing_c(s, u) * 0.5), true)

	## the inside of a tube
	static func _ring(mb: MeshBuilder, p0: Vector3, r0: float, p1: Vector3, r1: float, seg: int) -> void:
		for i in seg:
			var g0 := TAU * i / seg
			var g1 := TAU * (i + 1) / seg
			var a0 := Vector3(cos(g0), sin(g0), 0)
			var a1 := Vector3(cos(g1), sin(g1), 0)
			mb.add_quad(p0 + a0 * r0, p0 + a1 * r0, p1 + a1 * r1, p1 + a0 * r1, -(a0 + a1).normalized())

	static func _disc(mb: MeshBuilder, p: Vector3, r: float, seg: int) -> void:
		for i in seg:
			var g0 := TAU * i / seg
			var g1 := TAU * (i + 1) / seg
			mb.add_tri(p, p + Vector3(cos(g0), sin(g0), 0) * r, p + Vector3(cos(g1), sin(g1), 0) * r, Vector3.BACK)

	func fan() -> MeshBuilder:
		var mb := MeshBuilder.new()
		var er: float = s["er"]
		var z := 0.68 * er
		mb.col = Color(0.4, 0.42, 0.46)
		for i in 18:
			var g := TAU * i / 18.0
			var u := Vector3(cos(g), sin(g), 0)
			var w := Vector3(-sin(g), cos(g), 0)
			mb.add_quad(u * er * 0.25 + Vector3(0, 0, z) - w * er * 0.03, u * er * 0.85 + Vector3(0, 0, z) - w * er * 0.05, u * er * 0.85 + Vector3(0, 0, z + er * 0.05) + w * er * 0.07, u * er * 0.25 + Vector3(0, 0, z + er * 0.05) + w * er * 0.04, Vector3.FORWARD)
		mb.col = Color(0.2, 0.2, 0.22)
		mb.add_cylinder(Vector3(0, 0, z - er * 0.38), Vector3(0, 0, z), 0.02 * er, 0.27 * er, 12, false)
		mb.col = Color(0.95, 0.95, 0.95)
		mb.add_box(Vector3(er * 0.05, -er * 0.02, z - er * 0.2), Vector3(er * 0.2, er * 0.05, z - er * 0.13))
		return mb

	func gear() -> MeshBuilder:
		var mb := MeshBuilder.new()
		var big := a > 2.5
		var r := 0.62 if big else (0.52 if not rear else 0.3 + float(s["l"]) * 0.003)
		var strut := func(p: Vector3, wheels: int, axles: int, top: float) -> void:
			mb.col = Color(0.75, 0.77, 0.8)
			mb.add_cylinder(Vector3(p.x, r, p.z), Vector3(p.x, top, p.z), 0.13, 0.17, 8)
			for k in axles:
				var z := p.z + (k - (axles - 1) * 0.5) * r * 2.25
				for w in wheels:
					var x := p.x + (w - (wheels - 1) * 0.5) * (0.95 if not rear else 0.52)
					mb.col = Color(0.07, 0.07, 0.08)
					var tw := 0.19 if not rear else 0.11
					mb.add_cylinder(Vector3(x - tw, r, z), Vector3(x + tw, r, z), r, r, 14)
					mb.col = Color(0.7, 0.72, 0.74)
					mb.add_cylinder(Vector3(x - tw - 0.01, r, z), Vector3(x + tw + 0.01, r, z), r * 0.42, r * 0.42, 8)
				if axles > 1:
					mb.col = Color(0.6, 0.62, 0.65)
					mb.add_box(Vector3(p.x - 0.1, r - 0.1, p.z - (axles - 1) * r * 1.15), Vector3(p.x + 0.1, r + 0.12, p.z + (axles - 1) * r * 1.15))
		var top_ := cy - b * 0.6
		strut.call(Vector3(0, 0, -ln + l * (0.12 if big else 0.13)), 2, 1, top_)
		var ax := 1 if not big else (3 if is_equal_approx(l, 73.9) or float(s["h"]) > 8.0 else 2)
		for sd: float in [-1.0, 1.0]:
			strut.call(Vector3(sd * a * 1.5, 0, 0.4), 2, ax, top_ + 0.3)
			if int(s["eng"]) == 4:
				strut.call(Vector3(sd * a * 0.62, 0, 3.4), 2, 2, top_)
		return mb

	func leaf() -> MeshBuilder:
		var mb := MeshBuilder.new()
		var d: float = s["d1"]
		var g0 := angle_at(sill, true)
		var g1 := angle_at(sill + dh, true)
		patch(mb, d - 0.5, d + 0.5, g0, g1, 0.0, li["body"], 1, 4)
		patch(mb, d - 0.5, d + 0.5, angle_at(sill + 0.12, true), angle_at(sill + 0.62, true), 0.008, li["line"], 1, 1)
		patch(mb, d - 0.14, d + 0.14, angle_at(sill + 1.15, true), angle_at(sill + 1.5, true), 0.012, Color(0.09, 0.11, 0.14))
		patch(mb, d + 0.24, d + 0.42, angle_at(sill + 0.95, true), angle_at(sill + 1.05, true), 0.03, Color(0.3, 0.3, 0.32))
		# and the inner side
		mb.col = Color(0.9, 0.9, 0.88)
		for i in 4:
			var h0 := lerpf(g0, g1, i / 4.0)
			var h1 := lerpf(g0, g1, (i + 1) / 4.0)
			mb.add_quad(point(d - 0.5, h0, -0.09), point(d + 0.5, h0, -0.09), point(d + 0.5, h1, -0.09), point(d - 0.5, h1, -0.09), Vector3.RIGHT)
		return mb
