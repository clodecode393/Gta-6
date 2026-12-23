class_name TrainRooms
extends ShipDecks
## One car of a high-speed train from inside, in the frame of the car (Z along the train, the rail at y = 0): seats two and
## two, wide seats with tables, armchairs, a saloon with sofas, a restaurant. The end cars have the driver's cab.

const FY := 1.1                  # the floor, level with the platforms
const TOP := 3.62
const HW := 1.56
const HL := Railway.CAR_LEN * 0.5
var what := ""
var cab := 0.0                   # −1 / 1: the nose is at that end
var z0 := -HL
var z1 := HL
var glass := Color(0.7, 0.82, 0.88, 0.1)

static func room(k: String, nose: float, look: Dictionary) -> TrainRooms:
	var r := TrainRooms.new("", {})
	r.what = k
	r.cab = nose
	r._build(look)
	return r

func _build(look: Dictionary) -> void:
	var tint := Color(String(look.get("band", "c41a1f")))
	if nose_at(-1.0):
		z0 = -1.4
	if nose_at(1.0):
		z1 = 1.4
	var floor_c: Color = {"eco": Color(0.42, 0.45, 0.5), "biz": Color(0.4, 0.33, 0.28), "first": Color(0.5, 0.4, 0.3), "lounge": Color(0.46, 0.34, 0.24), "bar": Color(0.55, 0.42, 0.3)}[what]
	var wall := Color(0.93, 0.93, 0.91)
	var low: Color = {"eco": Color(0.78, 0.8, 0.82), "biz": Color(0.66, 0.52, 0.38), "first": Color(0.5, 0.33, 0.22), "lounge": Color(0.5, 0.33, 0.22), "bar": Color(0.7, 0.55, 0.4)}[what]
	kit.flat(Rect2(-HW, z0 - 0.6, HW * 2.0, z1 - z0 + 1.2), FY, floor_c)
	kit.box(Vector3(-HW, TOP, z0 - 0.6), Vector3(HW, TOP + 0.1, z1 + 0.6), Color(0.95, 0.95, 0.94))
	for sd: float in [-1.0, 1.0]:
		kit.box(Vector3(sd * HW, FY, z0), Vector3(sd * (HW + 0.1), 2.18, z1), low)
		kit.box(Vector3(sd * HW, 3.2, z0), Vector3(sd * (HW + 0.1), TOP, z1), wall)
		kit.box(Vector3(sd * (HW - 0.02), 2.14, z0), Vector3(sd * (HW - 0.05), 2.18, z1), tint, false, "gloss")
		_inv(Vector3(sd * HW, FY, z0), Vector3(sd * (HW + 0.3), TOP, z1))
		var z := z0
		while z < z1 - 0.1:
			var door: bool = absf(absf(z) - 9.5) < 1.0
			kit.box(Vector3(sd * HW, 2.18, z), Vector3(sd * (HW + 0.09), 3.2, z + (0.24 if not door else 1.1)), wall, false)
			z += 2.0
		kit.pane(Vector3(sd * (HW + 0.05), 2.18, z0), Vector3(sd * (HW + 0.06), 3.2, z1), glass, false)
		# luggage racks with cases, a light strip above the seats
		if what in ["eco", "biz"]:
			kit.box(Vector3(sd * HW, 3.24, z0 + 2.2), Vector3(sd * (HW - 0.42), 3.28, z1 - 2.2), Color(0.7, 0.72, 0.75), false, "metal")
			var r := RandomNumberGenerator.new()
			r.seed = hash(what) + int(sd) + int(z0)
			var q := z0 + 2.6
			while q < z1 - 3.2:
				if r.randf() < 0.45:
					kit.box(Vector3(sd * (HW - 0.04), 3.28, q), Vector3(sd * (HW - 0.38), 3.5, q + 0.55), Color.from_hsv(r.randf(), 0.45, 0.45), false)
				q += 0.8
	kit.glow(Vector3(-0.2, TOP - 0.02, z0 + 0.8), Vector3(0.2, TOP, z1 - 0.8), Color(1.0, 0.95, 0.86))
	# the ends: a wall with an opening towards the next car, or the door of the cab
	for e: float in [-1.0, 1.0]:
		var ze := z0 if e < 0.0 else z1
		if nose_at(e):
			kit.box(Vector3(-HW, FY, ze), Vector3(HW, TOP, ze + e * 0.12), wall)
			kit.box(Vector3(-0.42, FY, ze - e * 0.02), Vector3(0.42, 3.15, ze + e * 0.02), Color(0.3, 0.33, 0.38), false, "gloss")
			kit.text("КАБИНА МАШИНИСТА", Vector3(0, 3.3, ze - e * 0.02), 0.1, Color(0.8, 0.2, 0.15), PI if e > 0.0 else 0.0, 12.0)
			act("cab", Vector3(0, FY, ze - e * 0.9), "Кабина машиниста", 1.2)
			continue
		for sd2: float in [-1.0, 1.0]:
			kit.box(Vector3(sd2 * 0.62, FY, ze - e * 0.08), Vector3(sd2 * HW, TOP, ze), wall)
			_inv(Vector3(sd2 * 0.62, FY, ze - e * 0.1), Vector3(sd2 * 0.75, TOP, ze + e * 0.62))
			kit.box(Vector3(sd2 * 0.62, FY, ze), Vector3(sd2 * 0.7, TOP, ze + e * 0.42), Color(0.16, 0.16, 0.18), false)
		kit.box(Vector3(-0.62, 3.2, ze - e * 0.08), Vector3(0.62, TOP, ze), wall, false)
		kit.glow(Vector3(-0.34, 3.27, ze - e * 0.1), Vector3(0.34, 3.4, ze - e * 0.085), Color(1.0, 0.7, 0.2))
	match what:
		"eco": _eco(tint)
		"biz": _biz(tint)
		"first": _first(tint)
		"lounge": _lounge(tint)
		"bar": _bar(tint)
	for k: float in [0.25, 0.75]:
		_lamp(Vector3(0, TOP - 0.4, lerpf(z0, z1, k)), 8.5, 0.8)
	if not nose_at(-1.0):
		strolls.append([Vector3(0, FY, z0 + 0.8), Vector3(0, FY, z1 - 0.8)])
	start = Vector3(0, FY, z1 - 1.4 if not nose_at(1.0) else z0 + 1.4)

func nose_at(e: float) -> bool:
	return cab == e

## one seat; `d`: which way it looks (−1: −Z)
func _seat(x: float, z: float, d: float, w: float, c: Color, kind_: String) -> void:
	var big := kind_ != "eco"
	kit.box(Vector3(x - w * 0.5, FY + 0.12, z - 0.24), Vector3(x + w * 0.5, FY + 0.44, z + 0.24), c, false)
	kit.box(Vector3(x - w * 0.5, FY + 0.4, z - d * 0.2), Vector3(x + w * 0.5, FY + (1.12 if big else 1.06), z - d * 0.32), c * 0.92, false)
	kit.box(Vector3(x - w * 0.36, FY + 1.02, z - d * 0.17), Vector3(x + w * 0.36, FY + 1.24, z - d * 0.31), Color(0.94, 0.94, 0.92) if big else c * 1.12, false)
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(x + s * (w * 0.5 + 0.03) - 0.025, FY + 0.52, z - 0.2), Vector3(x + s * (w * 0.5 + 0.03) + 0.025, FY + 0.6, z + 0.2), Color(0.25, 0.26, 0.28), false)
	seats.append({"p": Vector3(x, FY + 0.02, z), "yaw": 0.0 if d < 0.0 else PI, "anim": "sit", "what": "seat", "win": absf(x) > 1.0})

func _rows(pitch: float, l: Array, w: float, c: Color, inner: float) -> void:
	# rows towards the middle of the car: nobody rides backwards the whole way
	var a := z0 + 2.2
	var b := z1 - 2.2
	var n := int((b - a) / pitch)
	var off := (b - a - (n - 1) * pitch) * 0.5
	for i in n:
		var z := a + off + i * pitch
		var d := 1.0 if i < n / 2 else -1.0
		for x: float in l:
			_seat(x, z, d, w, c, what)
	for sd: float in [-1.0, 1.0]:
		_inv(Vector3(sd * inner, FY, a - 0.2), Vector3(sd * HW, FY + 1.2, b + 0.2))

func _eco(tint: Color) -> void:
	_rows(1.0, [-1.26, -0.76, 0.76, 1.26], 0.44, Color(0.2, 0.28, 0.42).lerp(tint, 0.35), 0.5)

func _biz(tint: Color) -> void:
	var c := Color(0.3, 0.24, 0.2).lerp(tint, 0.2)
	_rows(1.4, [-1.24, 0.7, 1.26], 0.52, c, 0.4)
	var z := z0 + 2.9
	while z < z1 - 2.6:
		kit.box(Vector3(-1.5, FY + 0.68, z - 0.14), Vector3(-1.0, FY + 0.72, z + 0.14), Color(0.55, 0.4, 0.27), false, "gloss")
		z += 1.4

func _first(tint: Color) -> void:
	var c := Color(0.86, 0.8, 0.7)
	_rows(2.3, [-1.1, 1.1], 0.72, c, 0.62)
	var z := z0 + 3.3
	while z < z1 - 2.6:
		for sd: float in [-1.0, 1.0]:
			kit.box(Vector3(sd * 0.72, FY, z - 0.04), Vector3(sd * HW, FY + 1.35, z + 0.04), Color(0.45, 0.3, 0.2), false, "gloss")
			kit.box(Vector3(sd * 0.85, FY + 0.8, z - 0.07), Vector3(sd * 1.4, FY + 1.2, z - 0.04), Color(0.03, 0.04, 0.06), false, "gloss")
			kit.glow(Vector3(sd * 1.0, FY + 1.36, z - 0.03), Vector3(sd * 1.3, FY + 1.39, z + 0.03), tint.lerp(Color(1.0, 0.85, 0.6), 0.6))
		z += 2.3

func _lounge(tint: Color) -> void:
	var c := Color(0.72, 0.62, 0.5)
	for q: float in [-6.0, -2.0, 2.0, 6.0]:
		if q < z0 + 1.6 or q > z1 - 1.6:
			continue
		sofa(Vector3(-1.05, FY, q), -PI * 0.5, 2.4, c if absf(q) > 3.0 else c.lerp(tint, 0.4))
		_table_low(Vector3(0.95, FY, q))
	bar_side(-9.0, tint)

func _table_low(p: Vector3) -> void:
	kit.cyl(p, p + Vector3(0, 0.7, 0), 0.05, Color(0.3, 0.3, 0.32), "metal")
	kit.cyl(p + Vector3(0, 0.7, 0), p + Vector3(0, 0.74, 0), 0.34, Color(0.45, 0.3, 0.2), "gloss", 14, true)
	for s: float in [-1.0, 1.0]:
		chair(p + Vector3(0.1, 0, s * 0.82), 0.0 if s > 0.0 else PI, Color(0.6, 0.25, 0.2))

func bar_side(z: float, tint: Color) -> void:
	# a short counter along the window
	kit.box(Vector3(0.75, FY, z - 1.2), Vector3(1.15, FY + 1.05, z + 1.2), Color(0.35, 0.22, 0.14))
	kit.box(Vector3(0.7, FY + 1.05, z - 1.25), Vector3(1.2, FY + 1.1, z + 1.25), Color(0.12, 0.12, 0.14), false, "gloss")
	kit.glow(Vector3(0.74, FY + 0.95, z - 1.2), Vector3(0.75, FY + 0.99, z + 1.2), tint.lerp(Color(1.0, 0.8, 0.5), 0.5))
	act("bar", Vector3(0.3, FY, z), "Бар", 1.4)

func _bar(tint: Color) -> void:
	# the counter in the middle, tables at both ends
	kit.box(Vector3(0.35, FY, -3.4), Vector3(0.75, FY + 1.05, 3.4), Color(0.5, 0.34, 0.22))
	kit.box(Vector3(0.28, FY + 1.05, -3.45), Vector3(0.82, FY + 1.1, 3.45), Color(0.92, 0.92, 0.9), false, "gloss")
	kit.box(Vector3(1.4, FY, -3.4), Vector3(HW, FY + 2.0, 3.4), Color(0.4, 0.27, 0.18))
	kit.glow(Vector3(0.33, FY + 0.12, -3.4), Vector3(0.35, FY + 0.16, 3.4), tint.lerp(Color(1.0, 0.8, 0.5), 0.5))
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 26:
		for h: float in [1.25, 1.62]:
			var z := -3.2 + i * 0.25
			kit.box(Vector3(1.28, FY + h, z - 0.04), Vector3(1.37, FY + h + 0.22, z + 0.04), Color.from_hsv(r.randf(), 0.55, 0.6), false, "gloss")
	kit.box(Vector3(0.4, FY + 1.1, -1.2), Vector3(0.7, FY + 1.42, 0.2), Color(0.8, 0.9, 0.95), false, "gloss")
	for j in 3:
		kit.box(Vector3(0.45, FY + 1.14, -1.1 + j * 0.45), Vector3(0.65, FY + 1.24, -0.8 + j * 0.45), [Color(0.85, 0.6, 0.3), Color(0.8, 0.3, 0.25), Color(0.4, 0.6, 0.25)][j], false)
	spots.append({"p": Vector3(1.08, FY, 1.2), "yaw": PI * 0.5, "anim": "idle", "role": "barista"})
	act("eat", Vector3(-0.3, FY, 0.0), "Заказать", 2.6)
	kit.text("БИСТРО", Vector3(1.38, FY + 2.02, 0.0), 0.2, Color(1.0, 0.85, 0.5), -PI * 0.5, 14.0, true)
	for e: float in [-1.0, 1.0]:
		for k in 2:
			var z2 := e * (5.4 + k * 2.4)
			for sd: float in [-1.0, 1.0]:
				kit.box(Vector3(sd * 0.72, FY + 0.7, z2 - 0.34), Vector3(sd * HW, FY + 0.74, z2 + 0.34), Color(0.95, 0.95, 0.93), false, "gloss")
				kit.glow(Vector3(sd * 1.42, FY + 0.74, z2 - 0.04), Vector3(sd * 1.5, FY + 0.92, z2 + 0.04), Color(1.0, 0.8, 0.5))
				_seat(sd * 1.12, z2 - 0.78, 1.0, 0.7, Color(0.62, 0.2, 0.17), "biz")
				_seat(sd * 1.12, z2 + 0.78, -1.0, 0.7, Color(0.62, 0.2, 0.17), "biz")
				_inv(Vector3(sd * 0.62, FY, z2 - 1.1), Vector3(sd * HW, FY + 1.2, z2 + 1.1))
