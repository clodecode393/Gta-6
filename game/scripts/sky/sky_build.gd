class_name SkyBuild
extends RefCounted
## What stands beside the airports for those who do not queue: the VIP terminal at all five, in San Mirado also the
## hangar of the player and the car park with four floors. Everything in the frame of the airport (see Isles.airport).

const F := 0.12
const WHITE := Color(0.95, 0.95, 0.94)
const DARK := Color(0.13, 0.14, 0.17)
const WOOD := Color(0.42, 0.28, 0.18)
const GOLD := Color(0.85, 0.68, 0.38)
const STEEL := Color(0.6, 0.63, 0.68)
const LEATHER := Color(0.86, 0.8, 0.7)
const ASPHALT := Color(0.2, 0.205, 0.22)
const CONCRETE := Color(0.62, 0.62, 0.6)

static func hw(a: Dictionary) -> float:
	return float(a["w"]) * 0.5

## the middle of the VIP terminal along the street
static func vip_x(a: Dictionary) -> float:
	return -hw(a) - 42.0

# ------------------------------------------------------------------ the VIP terminal: 40 × 24 metres
static func vip(a: Dictionary, col: StaticCollider, sw: SkyWorld) -> BuildKit:
	var id := String(a["id"])
	var fr: Transform3D = a["frame"]
	var k := BuildKit.new(fr * Transform3D(Basis(), Vector3(vip_x(a), 0, 28.0)), col)
	# (its own frame: x −20…20, z −12 the street … 12 the apron)
	var h := 6.2
	k.flat(Rect2(-20, -12, 40, 24), F, Color(0.86, 0.83, 0.78), "gloss", 0.3)
	k.paint(Rect2(-6, -11.6, 12, 23.2), F + 0.006, Color(0.3, 0.24, 0.2), "gloss")
	# the drive from the street, a roof over it
	k.paint(Rect2(-15, -66, 30, 9), 0.055, ASPHALT)
	k.paint(Rect2(-15, -57, 7, 40), 0.05, ASPHALT)
	k.paint(Rect2(8, -57, 7, 40), 0.05, ASPHALT)
	k.paint(Rect2(-15, -22, 30, 8), 0.056, ASPHALT)
	k.paint(Rect2(-7, -14, 14, 2.2), 0.09, Color(0.55, 0.08, 0.1))
	for x: float in [-9.0, 9.0]:
		k.cyl(Vector3(x, 0, -21.6), Vector3(x, 4.7, -21.6), 0.28, GOLD, "metal", 14, true)
	k.box(Vector3(-13, 4.7, -23), Vector3(13, 5.15, -11.8), DARK, false)
	k.glow(Vector3(-12.6, 4.66, -22.6), Vector3(12.6, 4.7, -22.4), Color(1.0, 0.86, 0.6))
	# walls: stone at the sides, glass to the street and to the apron
	k.wall_z(-12, 12, -20, h, WHITE)
	k.wall_z(-12, 12, 20, h, WHITE)
	for z: float in [-12.0, 12.0]:
		for sd: float in [-1.0, 1.0]:
			k.wall_x(minf(sd * 20.0, sd * 16.5), maxf(sd * 20.0, sd * 16.5), z, h, WOOD)
			k.pane(Vector3(minf(sd * 2.0, sd * 16.5), F, z - 0.05), Vector3(maxf(sd * 2.0, sd * 16.5), h - 0.6, z + 0.05), Color(0.6, 0.78, 0.86, 0.2))
			for i in 5:
				var px := sd * (2.0 + i * 3.6)
				k.box(Vector3(px - 0.06, F, z - 0.1), Vector3(px + 0.06, h - 0.6, z + 0.1), DARK, false, "metal")
			k.slide(Vector3(minf(0, sd * 1.95), F, z - 0.04), Vector3(maxf(0, sd * 1.95), 3.1, z + 0.04), Vector3(sd * 1.85, 0, 0), Color(0.6, 0.78, 0.86, 0.3))
		k.box(Vector3(-2, 3.1, z - 0.1), Vector3(2, h - 0.6, z + 0.1), DARK, true, "metal")
		k.box(Vector3(-20, h - 0.6, z - 0.15), Vector3(20, h, z + 0.15), WHITE)
	k.box(Vector3(-21, h, -13), Vector3(21, h + 0.45, 13), DARK)
	k.box(Vector3(-21.05, h + 0.1, -13.05), Vector3(21.05, h + 0.2, 13.05), GOLD, false, "metal")
	k.glow(Vector3(-19.5, h - 0.03, -0.1), Vector3(19.5, h - 0.01, 0.1), Color(1.0, 0.9, 0.72))
	for z2: float in [-7.0, 7.0]:
		k.glow(Vector3(-19.5, h - 0.03, z2 - 0.05), Vector3(19.5, h - 0.01, z2 + 0.05), Color(1.0, 0.9, 0.72))
	k.inside.append(AABB(Vector3(-20, -0.5, -12), Vector3(40, h + 0.5, 24)))
	k.text("VIP-ТЕРМИНАЛ", Vector3(0, 5.65, -13.1), 0.9, GOLD, PI, 260.0, true, 14.0)
	k.text("ЧАСТНАЯ АВИАЦИЯ", Vector3(0, 5.35, 12.4), 0.62, GOLD, 0.0, 220.0, true, 12.0)
	# reception: a dark desk under the name of the city
	k.box(Vector3(9.2, F, -3.4), Vector3(10.1, 1.12, 3.4), WOOD)
	k.box(Vector3(9.05, 1.12, -3.5), Vector3(10.2, 1.18, 3.5), WHITE, false, "gloss")
	k.glow(Vector3(9.16, 0.3, -3.2), Vector3(9.18, 0.34, 3.2), GOLD)
	k.box(Vector3(13.0, F, -4.6), Vector3(13.3, 4.4, 4.6), DARK)
	k.text(String(Air.PORT_NAME[id]).to_upper(), Vector3(12.96, 3.2, 0), 0.6, GOLD, -PI * 0.5, 70.0, true, 8.0)
	k.person(Vector3(11.4, F, -1.3), PI * 0.5, "idle", "manager", "vip_a")
	k.person(Vector3(11.4, F, 1.5), PI * 0.5, "idle", "manager", "vip_b")
	k.point("desk", Vector3(8.4, F, 0), 2.4, sw.desk_text.bind(id), sw.desk.bind(id))
	# the sofas by the windows towards the apron, low tables
	for sx: float in [-14.6, -8.6]:
		for sz: float in [4.0, 8.6]:
			_sofa(k, Vector3(sx, F, sz), 0.0 if sz < 6.0 else PI)
		k.box(Vector3(sx - 0.7, F, 5.9), Vector3(sx + 0.7, 0.5, 6.7), WOOD)
		k.ball(Vector3(sx, 0.62, 6.3), Vector3(0.18, 0.14, 0.18), Color(0.85, 0.3, 0.25))
	k.paint(Rect2(-18.4, 2.6, 13.4, 7.6), F + 0.012, Color(0.24, 0.3, 0.42))
	k.person(Vector3(-14.2, F, 4.05), PI, "sit", "guest", "vip_g1")
	k.person(Vector3(-9.0, F, 8.55), 0.0, "sit", "guest", "vip_g2")
	k.point("rest", Vector3(-11.6, F, 6.3), 2.2, "Отдохнуть до вылета", sw.rest.bind(id))
	# the bar
	k.box(Vector3(-18.6, F, -5.4), Vector3(-12.0, 1.1, -4.7), DARK)
	k.box(Vector3(-18.7, 1.1, -5.5), Vector3(-11.9, 1.16, -4.6), WHITE, false, "gloss")
	k.box(Vector3(-19.7, F, -11.4), Vector3(-19.2, 3.0, -4.9), WOOD)
	for i2 in 4:
		k.box(Vector3(-19.2, 1.1 + i2 * 0.5, -11.0), Vector3(-18.95, 1.14 + i2 * 0.5, -5.2), WOOD, false)
		for j in 10:
			k.cyl(Vector3(-19.05, 1.14 + i2 * 0.5, -10.8 + j * 0.58), Vector3(-19.05, 1.42 + i2 * 0.5, -10.8 + j * 0.58), 0.045, Color.from_hsv(fposmod(i2 * 0.31 + j * 0.13, 1.0), 0.6, 0.55), "gloss", 7)
	for i3 in 4:
		var bx := -17.8 + i3 * 1.7
		k.cyl(Vector3(bx, F, -4.0), Vector3(bx, 0.78, -4.0), 0.05, STEEL, "metal", 6)
		k.cyl(Vector3(bx, 0.74, -4.0), Vector3(bx, 0.84, -4.0), 0.22, LEATHER, "matte", 12)
	k.person(Vector3(-15.2, F, -6.4), PI, "idle", "barista", "vip_bar")
	k.point("bar", Vector3(-15.2, F, -3.8), 2.4, "Бар: угощение для гостей VIP-терминала", sw.bar.bind(id))
	# a model of a jet on a stand: here they are sold
	k.cyl(Vector3(14.8, F, 8.0), Vector3(14.8, 0.95, 8.0), 0.9, DARK, "gloss", 20, true)
	_model(k, Vector3(14.8, 1.5, 8.0))
	k.person(Vector3(17.2, F, 6.4), PI * 0.75, "idle", "seller", "vip_s")
	k.point("shop", Vector3(14.6, F, 6.6), 2.2, "Купить или заказать самолёт", sw.shop.bind(id))
	# the doors to the apron and the carpet
	k.box(Vector3(2.9, F, 8.8), Vector3(3.3, 2.5, 10.6), STEEL, true, "metal")
	k.box(Vector3(5.0, F, 8.8), Vector3(5.4, 2.5, 10.6), STEEL, true, "metal")
	k.box(Vector3(2.9, 2.5, 8.8), Vector3(5.4, 2.8, 10.6), STEEL, false, "metal")
	k.glow(Vector3(3.3, 2.46, 9.6), Vector3(5.0, 2.5, 9.8), Color(0.3, 1.0, 0.45))
	k.person(Vector3(6.5, F, 9.6), PI * 0.5, "idle", "guard", "vip_guard")
	k.paint(Rect2(-1.5, 12.2, 3.0, 62.0), 0.075, Color(0.55, 0.08, 0.1))
	k.paint(Rect2(-22, 12.4, 44, 50.0), 0.045, CONCRETE)
	for p: Vector3 in [Vector3(-19, F, 11), Vector3(19, F, -11), Vector3(-19, F, 1.2), Vector3(7.8, F, -10.8), Vector3(-7.8, F, -10.8)]:
		k.plant(p, true)
	for p2: Vector3 in [Vector3(-11, 5.2, 5), Vector3(8, 5.2, 0), Vector3(-14, 4.6, -6), Vector3(0, 4.2, -17)]:
		k.lamp(p2, 13.0, 1.5, Color(1.0, 0.88, 0.7))
	_stands(k, a)
	return k

static func _sofa(k: BuildKit, p: Vector3, yaw: float) -> void:
	var b := Transform3D(Basis(Vector3.UP, yaw), p)
	k.box_t(b * Transform3D(Basis(), Vector3(0, 0.23, 0)), Vector3(3.4, 0.42, 1.0), LEATHER, true)
	k.box_t(b * Transform3D(Basis(), Vector3(0, 0.62, -0.4)), Vector3(3.4, 0.5, 0.22), LEATHER)
	for sd: float in [-1.0, 1.0]:
		k.box_t(b * Transform3D(Basis(), Vector3(sd * 1.66, 0.4, 0)), Vector3(0.2, 0.6, 1.0), WOOD)
		k.box_t(b * Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(sd * 1.1, 0.6, -0.2)), Vector3(0.42, 0.36, 0.13), GOLD)

## a little aeroplane of white lacquer
static func _model(k: BuildKit, p: Vector3) -> void:
	k.cyl(p + Vector3(0, -0.55, 0), p + Vector3(0, -0.1, 0), 0.03, STEEL, "metal", 6)
	k.cyl(p + Vector3(0, 0, -0.85), p + Vector3(0, 0, 0.65), 0.12, WHITE, "gloss", 14)
	k.ball(p + Vector3(0, 0, -0.85), Vector3(0.12, 0.12, 0.26), WHITE, "gloss")
	k.ball(p + Vector3(0, 0.03, 0.65), Vector3(0.12, 0.1, 0.45), WHITE, "gloss")
	for sd: float in [-1.0, 1.0]:
		k.beam(p + Vector3(0, -0.05, -0.1), p + Vector3(sd * 0.95, 0.03, 0.42), 0.045, WHITE, "gloss")
		k.beam(p + Vector3(0, 0.42, 0.95), p + Vector3(sd * 0.36, 0.43, 1.1), 0.03, Color("14284f"), "gloss")
		k.cyl(p + Vector3(sd * 0.21, 0.07, 0.4), p + Vector3(sd * 0.21, 0.07, 0.75), 0.07, STEEL, "metal", 10)
	k.beam(p + Vector3(0, 0.08, 0.7), p + Vector3(0, 0.43, 1.0), 0.05, Color("14284f"), "gloss")

## concrete and yellow lines under the stands of the private jets, one sheet to the taxiway
static func _stands(k: BuildKit, a: Dictionary) -> void:
	var o := Vector3(vip_x(a), 0, 28.0)
	for i in Wings.STANDS:
		var x := Air.gate_x(a["id"], 100 + i) - o.x
		k.paint(Rect2(x - 20.0, 94.0 - o.z, 40.0, 148.5), 0.035, CONCRETE)
		k.paint(Rect2(x - 0.15, 104.0 - o.z, 0.3, 138.0), 0.06, Color(0.95, 0.78, 0.15))
		k.paint(Rect2(x - 1.6, 112.0 - o.z, 3.2, 0.35), 0.06, Color(0.95, 0.78, 0.15))
		k.text("V%d" % (i + 1), Vector3(x, 0.09, 98.0 - o.z), 2.2, Color(0.95, 0.78, 0.15), 0.0, 130.0).rotation = Vector3(-PI * 0.5, PI, 0)

# ------------------------------------------------------------------ the cargo apron on the other side of the terminal
static func cargo(a: Dictionary, col: StaticCollider) -> BuildKit:
	var id := String(a["id"])
	var x0 := Air.gate_x(id, 200)
	var k := BuildKit.new((a["frame"] as Transform3D) * Transform3D(Basis(), Vector3(x0, 0, 0)), col)
	var yellow := Color(0.95, 0.78, 0.15)
	var wide := 58.0 * (Haul.MOST_PLANES - 1) + 64.0
	k.paint(Rect2(-32.0, 87.6, wide, 154.9), 0.034, CONCRETE)
	for i in Haul.MOST_PLANES:
		var x := i * 58.0
		k.paint(Rect2(x - 0.15, 104.0, 0.3, 138.0), 0.06, yellow)
		k.paint(Rect2(x - 1.6, 112.0, 3.2, 0.35), 0.06, yellow)
		k.text("C%d" % (i + 1), Vector3(x, 0.09, 100.0), 2.2, yellow, 0.0, 130.0).rotation = Vector3(-PI * 0.5, PI, 0)
	# the shed with its gates to the apron
	var x1 := wide - 40.0
	k.box(Vector3(-24.0, 0, 88.0), Vector3(x1, 7.4, 94.0), WHITE)
	k.box(Vector3(-24.6, 7.4, 87.6), Vector3(x1 + 0.6, 7.9, 96.4), DARK, false)
	k.box(Vector3(-24.1, 6.2, 94.0), Vector3(x1 + 0.1, 7.0, 94.12), Color(0.9, 0.42, 0.1), false)
	for g in int((x1 + 24.0) / 9.0) - 1:
		var gx := -18.0 + g * 9.0
		k.box(Vector3(gx - 2.6, 0, 94.0), Vector3(gx + 2.6, 4.8, 94.08), Color(0.55, 0.58, 0.62), false, "metal")
		for y in 8:
			k.box(Vector3(gx - 2.6, 0.4 + y * 0.55, 94.08), Vector3(gx + 2.6, 0.45 + y * 0.55, 94.11), Color(0.38, 0.4, 0.44), false)
		k.glow(Vector3(gx - 0.8, 5.2, 94.1), Vector3(gx + 0.8, 5.35, 94.3), Color(1.0, 0.92, 0.75))
	k.text("ГРУЗОВОЙ ТЕРМИНАЛ", Vector3((x1 - 24.0) * 0.5, 8.9, 95.8), 2.0, Color(1.0, 0.75, 0.4), 0.0, 420.0, true)
	# pallets under nets and the lifts that raise them to the door
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cargo" + id)
	for i2 in 22:
		var p := Vector3(-20.0 + i2 * (x1 + 16.0) / 21.0, 0, 98.0)
		if absf(fposmod(p.x + 29.0, 58.0) - 29.0) < 6.0:
			continue
		var ht := rng.randf_range(0.8, 2.0)
		k.box(p + Vector3(-1.2, 0.05, -1.2), p + Vector3(1.2, 0.2, 1.2), Color(0.72, 0.74, 0.77), false, "metal")
		k.box(p + Vector3(-1.1, 0.2, -1.1), p + Vector3(1.1, 0.2 + ht, 1.1), [Color(0.72, 0.56, 0.36), Color(0.82, 0.78, 0.68), Color(0.25, 0.42, 0.62), Color(0.4, 0.42, 0.45)][rng.randi() % 4])
	for i3 in Haul.MOST_PLANES:
		var q := Vector3(i3 * 58.0 - 24.0, 0, 112.0)
		k.box(q + Vector3(-1.7, 0.5, -4.0), q + Vector3(1.7, 1.0, 4.0), yellow)
		k.box(q + Vector3(-1.6, 1.5, -3.4), q + Vector3(1.6, 1.7, 4.0), Color(0.35, 0.37, 0.4), false, "metal")
		k.box(q + Vector3(-1.7, 1.0, -4.0), q + Vector3(-0.8, 2.5, -2.8), yellow, false)
		for wz: float in [-2.8, 2.8]:
			for sx: float in [-1.5, 1.5]:
				k.cyl(q + Vector3(sx - 0.2, 0.5, wz), q + Vector3(sx + 0.2, 0.5, wz), 0.5, DARK, "matte", 12)
	return k

# ------------------------------------------------------------------ the hangar of the player: over the stands V2 and V3
const HX := Vector2(-376.0, -284.0)
static func hangar(a: Dictionary, col: StaticCollider, sw: SkyWorld) -> BuildKit:
	var fr: Transform3D = a["frame"]
	var mid := (HX.x + HX.y) * 0.5
	var k := BuildKit.new(fr * Transform3D(Basis(), Vector3(mid, 0, 92.0)), col)
	var w := (HX.y - HX.x) * 0.5
	var d := 56.0
	var h := 15.5
	k.flat(Rect2(-w, 0, w * 2.0, d), 0.07, Color(0.72, 0.73, 0.74), "gloss", 0.2)
	for i in 5:
		k.paint(Rect2(-w + 2.0 + i * 18.0, 1.5, 0.2, d - 3.0), 0.078, Color(0.95, 0.78, 0.15))
	k.wall_x(-w, w, 0.2, h, WHITE, [[-2.0, 2.0, 3.0]], 0.4)
	k.wall_z(0, d, -w + 0.2, h, WHITE, [], 0.4)
	k.wall_z(0, d, w - 0.2, h, WHITE, [], 0.4)
	for sd: float in [-1.0, 1.0]:
		k.slide(Vector3(minf(0, sd * 2.0), 0.07, 0.16), Vector3(maxf(0, sd * 2.0), 3.0, 0.24), Vector3(sd * 1.9, 0, 0), Color(0.3, 0.34, 0.4), "metal")
		# the great door stands open at the sides
		k.box(Vector3(minf(sd * w, sd * (w - 4.0)), 0, d - 0.5), Vector3(maxf(sd * w, sd * (w - 4.0)), h, d), Color(0.3, 0.42, 0.6))
	k.box(Vector3(-w, h - 1.6, d - 0.5), Vector3(w, h, d), Color(0.3, 0.42, 0.6))
	k.box(Vector3(-w - 0.6, h, -0.6), Vector3(w + 0.6, h + 0.5, d + 0.8), Color(0.42, 0.45, 0.5))
	for i2 in 8:
		var z := 3.0 + i2 * 7.0
		k.beam(Vector3(-w, h - 0.3, z), Vector3(w, h - 0.3, z), 0.35, STEEL)
		for j in 8:
			k.beam(Vector3(-w + j * 11.5, h - 1.6, z), Vector3(-w + (j + 0.5) * 11.5, h - 0.3, z), 0.12, STEEL)
			k.beam(Vector3(-w + (j + 0.5) * 11.5, h - 0.3, z), Vector3(-w + (j + 1.0) * 11.5, h - 1.6, z), 0.12, STEEL)
		k.beam(Vector3(-w, h - 1.6, z), Vector3(w, h - 1.6, z), 0.2, STEEL)
		if i2 % 2 == 0:
			for x: float in [-30.0, -10.0, 10.0, 30.0]:
				k.glow(Vector3(x - 1.2, h - 1.85, z - 0.2), Vector3(x + 1.2, h - 1.78, z + 0.2), Color(0.95, 0.98, 1.0))
	k.inside.append(AABB(Vector3(-w, -0.5, 0), Vector3(w * 2.0, h, d)))
	var al := Wings.al()
	var nm := String(al["name"]) if Wings.founded() else Lang.t("ЧАСТНЫЙ АНГАР")
	k.text(nm.to_upper(), Vector3(0, h - 0.8, d + 0.06), 1.3, WHITE, 0.0, 700.0, true, 60.0)
	k.text(nm.to_upper(), Vector3(0, 9.6, -0.06), 1.6, Color("14284f"), PI, 500.0, false, 60.0)
	# the workshop along the back wall: benches, tool chests, an engine on a stand, shelves
	for x2: float in [-40.0, -34.0, 34.0, 40.0]:
		k.box(Vector3(x2 - 2.4, 0.07, 0.8), Vector3(x2 + 2.4, 0.95, 1.7), Color(0.65, 0.16, 0.14), true, "metal")
		k.box(Vector3(x2 - 2.5, 0.95, 0.7), Vector3(x2 + 2.5, 1.02, 1.8), STEEL, false, "metal")
		for j2 in 5:
			k.box(Vector3(x2 - 2.0 + j2 * 0.9, 1.5, 0.45), Vector3(x2 - 1.9 + j2 * 0.9, 1.95 + 0.1 * (j2 % 3), 0.5), STEEL, false, "metal")
	k.cyl(Vector3(-18, 1.6, 2.2), Vector3(-18, 1.6, 4.8), 0.95, STEEL, "metal", 20, true)
	k.cyl(Vector3(-18, 1.6, 4.8), Vector3(-18, 1.6, 5.0), 0.86, DARK, "metal", 20)
	k.cyl(Vector3(-18, 1.6, 4.9), Vector3(-18, 1.6, 5.15), 0.24, WHITE, "gloss", 12)
	for sd2: float in [-1.0, 1.0]:
		k.beam(Vector3(-18 + sd2 * 0.9, 0.1, 3.5), Vector3(-18 + sd2 * 0.5, 0.9, 3.5), 0.14, Color(0.95, 0.75, 0.1))
	# the office of the airline: a table with a plan of the lines, a board of the fleet
	k.box(Vector3(6.0, 0.07, 1.2), Vector3(17.0, 0.12, 8.0), Color(0.26, 0.3, 0.4), false)
	k.box(Vector3(9.0, 0.12, 3.6), Vector3(13.6, 0.9, 5.0), WOOD)
	k.box(Vector3(6.6, 1.4, 0.44), Vector3(16.4, 5.2, 0.52), DARK, false)
	var y := 4.75
	k.text("АВИАПАРК" if Wings.founded() else "МОИ САМОЛЁТЫ", Vector3(11.5, y, 0.56), 0.42, GOLD, 0.0, 60.0, true, 9.0)
	for u: Dictionary in (Wings.fleet() if Wings.founded() else Wings.jets()).slice(0, 7):
		y -= 0.45
		var line := "«%s»  %s" % [Lang.t(String(u["name"])), Air.TYPES[u["t"]]["name"]] if u.has("name") else "%s  %s" % [Air.TYPES[u["t"]]["name"], "%s — %s" % [Lang.t(Air.PORT_NAME[u["a"]]), Lang.t(Air.PORT_NAME[u["b"]])] if String(u.get("a", "*")) != String(u.get("b", "*")) else ""]
		k.text(line, Vector3(11.5, y, 0.56), 0.3, WHITE, 0.0, 45.0, true, 9.2)
	k.person(Vector3(11.4, 0.12, 2.6), PI, "idle", "manager", "hg_boss")
	k.person(Vector3(-34.0, 0.07, 2.6), 0.0, "work", "mech", "hg_m1")
	k.person(Vector3(-17.0, 0.07, 6.2), 0.0, "work", "mech", "hg_m2")
	k.person(Vector3(36.0, 0.07, 2.6), 0.0, "work", "mech", "hg_m3")
	k.point("office", Vector3(11.4, 0.12, 6.0), 2.6, "Управление авиацией", sw.office)
	k.point("mech", Vector3(-34.0, 0.07, 3.6), 3.0, "Механики: обслужить самолёты", sw.service)
	for x3: float in [-28.0, 0.0, 28.0]:
		k.lamp(Vector3(x3, 10.0, 22.0), 34.0, 2.2, Color(0.95, 0.97, 1.0))
	return k

# ------------------------------------------------------------------ the car park: four floors one drives up to
const PX := -372.0            # its corner in the frame of the airport
const PZ := -24.0
const PW := 84.0
const PD := 44.0
const LV := 3.4
const LEVELS := 4
const R0 := 22.0              # the ramps go up from here …
const R1 := 62.0              # … to here
const BAY := 2.8

static func park_frame(a: Dictionary) -> Transform3D:
	return (a["frame"] as Transform3D) * Transform3D(Basis(), Vector3(PX, 0, PZ))

## all bays: [level, place, yaw]
static func bays() -> Array:
	var out := []
	for l in LEVELS:
		var y := l * LV + 0.1
		for row: Array in [[2.7, 0.0, 10.0, 74.0], [15.0, PI, 10.0, 74.0], [29.0, 0.0, 10.0, 74.0], [PD - 2.7, PI, 10.0, 74.0]]:
			var x: float = row[2] + BAY * 0.5
			while x < float(row[3]):
				if not (l == 0 and float(row[0]) < 3.0 and absf(x - 42.0) < 8.0):
					out.append([l, Vector3(x, y, row[0]), row[1]])
				x += BAY
	return out

static func car_park(a: Dictionary, col: StaticCollider, sw: SkyWorld) -> BuildKit:
	var k := BuildKit.new(park_frame(a), col)
	var gy := 0.06
	# the way from the street
	k.paint(Rect2(34, -22, 16, 22), 0.05, ASPHALT)
	k.paint(Rect2(34, -23, 122, 12), 0.045, ASPHALT)
	k.paint(Rect2(41.9, -12, 0.2, 12), 0.062, WHITE)
	for l in LEVELS:
		var y := l * LV + (gy if l == 0 else 0.0)
		if l == 0:
			k.paint(Rect2(0, 0, PW, PD), y, CONCRETE.darkened(0.25))
		else:
			# the floor: whole at the sides, open over the ramps
			for r: Rect2 in [Rect2(0, 0, PW, 18.0), Rect2(0, 26.0, PW, PD - 26.0), Rect2(0, 18.0, R0, 8.0), Rect2(R1, 18.0, PW - R1, 8.0)]:
				k.box(Vector3(r.position.x, y - 0.3, r.position.y), Vector3(r.end.x, y, r.end.y), CONCRETE.darkened(0.12))
		# lanes, arrows, the lines between the bays
		for z: float in [5.6, 31.9]:
			k.paint(Rect2(2, z, PW - 4, 6.6), y + 0.012, ASPHALT)
		for x: float in [1.5, PW - 7.5]:
			k.paint(Rect2(x, 5.6, 6.0, 32.9), y + 0.014, ASPHALT)
		for row: Array in [[0.3, 5.4], [12.4, 17.6], [26.4, 31.7], [38.6, PD - 0.3]]:
			var x2 := 10.0
			while x2 < 74.5:
				if not (l == 0 and float(row[0]) < 1.0 and absf(x2 - 42.0) < 8.2):
					k.paint(Rect2(x2 - 0.05, row[0], 0.1, float(row[1]) - float(row[0])), y + 0.016, WHITE)
				x2 += BAY
		# parapets: a wall as high as a bonnet all round, on the ground a gate in it
		var c := Color(0.86, 0.87, 0.86)
		var holes := [[36.0, 48.0, 0.0]] if l == 0 else []
		if l > 0 or true:
			_rail(k, 0.0, PW, 0.12, y, c, holes)
			_rail(k, 0.0, PW, PD - 0.12, y, c, [[78.5, 81.5, 0.0]] if l == 0 else [])
			k.box(Vector3(0, y, 0), Vector3(0.24, y + 1.05, PD), c)
			k.box(Vector3(PW - 0.24, y, 0), Vector3(PW, y + 1.05, PD), c)
		# beside the ramps nobody falls down, and nobody drives in from the side
		for z2: float in [17.9, 26.1]:
			k.box(Vector3(R0, y, z2 - 0.1), Vector3(R1, y + 1.0, z2 + 0.1), c)
		if l == LEVELS - 1:
			k.box(Vector3(R0 - 0.1, y, 18.0), Vector3(R0 + 0.1, y + 1.0, 26.0), Color(0.95, 0.75, 0.1))
		if l < LEVELS - 1:
			var len_ := Vector2(R1 - R0, LV).length()
			var t := Transform3D(Basis(Vector3.BACK, atan2(LV, R1 - R0)), Vector3((R0 + R1) * 0.5, y + (LV - (gy if l == 0 else 0.0)) * 0.5, 22.0))
			k.box_t(t * Transform3D(Basis(), Vector3(0, -0.15, 0)), Vector3(len_ + 0.1, 0.3, 7.8), CONCRETE.darkened(0.3), true)
			k.box_t(t * Transform3D(Basis(), Vector3(0, 0.012, 0)), Vector3(len_, 0.01, 0.16), Color(0.95, 0.78, 0.15))
		# pillars, lights, numbers
		for x3: float in [9.0, 26.0, 42.0, 58.0, 75.0]:
			for z3: float in [12.2, 31.8]:
				if l < LEVELS - 1:
					k.box(Vector3(x3 - 0.25, y, z3 - 0.25), Vector3(x3 + 0.25, y + LV - 0.3, z3 + 0.25), CONCRETE)
					k.box(Vector3(x3 - 0.27, y + 0.6, z3 - 0.27), Vector3(x3 + 0.27, y + 1.5, z3 + 0.27), _tone(l), false)
		if l < LEVELS - 1:
			for x4 in 5:
				for z4: float in [8.9, 35.2]:
					k.glow(Vector3(10.0 + x4 * 15.0, y + LV - 0.36, z4 - 0.1), Vector3(12.4 + x4 * 15.0, y + LV - 0.31, z4 + 0.1), Color(0.95, 0.98, 1.0))
		else:
			for x5: float in [12.0, 42.0, 72.0]:
				k.cyl(Vector3(x5, y, 13.0), Vector3(x5, y + 6.0, 13.0), 0.09, STEEL, "metal", 8)
				k.glow(Vector3(x5 - 0.9, y + 5.95, 12.8), Vector3(x5 + 0.9, y + 6.05, 13.2), Color(1.0, 0.95, 0.85))
		k.text("УРОВЕНЬ %d" % (l + 1), Vector3(8.7, y + 2.2, 15.0) if l < LEVELS - 1 else Vector3(0.3, y + 0.55, 22.0), 0.55, WHITE, -PI * 0.5 if l < LEVELS - 1 else PI * 0.5, 60.0)
	# the front: bands of colour, the great P, the gate with its booth
	for l2 in LEVELS:
		k.box(Vector3(-0.1, l2 * LV + 1.05, -0.1), Vector3(PW + 0.1, l2 * LV + 1.2, 0.26), _tone(l2), false)
	k.box(Vector3(2.0, 0, -1.6), Vector3(2.6, 19.0, -1.0), DARK)
	k.box(Vector3(0.6, 15.0, -1.75), Vector3(4.0, 19.0, -0.85), Color(0.1, 0.3, 0.75))
	k.text("P", Vector3(2.3, 17.0, -1.8), 3.4, WHITE, PI, 700.0, true)
	k.text("ПАРКОВКА АЭРОПОРТА", Vector3(42, 4.75, -0.14), 0.8, WHITE, PI, 260.0, true, 24.0)
	k.box(Vector3(28.0, 4.2, -0.12), Vector3(56.0, 5.3, 0.0), Color(0.1, 0.3, 0.75), false)
	k.box(Vector3(41.2, 0, -4.4), Vector3(42.8, 0.2, 0.6), CONCRETE)
	k.box(Vector3(41.45, 0.2, -3.8), Vector3(42.55, 2.5, -1.4), Color(0.95, 0.75, 0.1))
	for sd: float in [-1.0, 1.0]:
		k.pane(Vector3(42 + sd * 0.56 - 0.01, 1.1, -3.5), Vector3(42 + sd * 0.56 + 0.01, 2.2, -1.7), Color(0.4, 0.6, 0.7, 0.4), false)
	var board := k.text("", Vector3(42.0, 3.55, -0.16), 0.42, Color(0.4, 1.0, 0.5), PI, 120.0, true, 16.0)
	board.set_meta("free", true)
	k.set_meta("board", board)
	k.point("leave", Vector3(42.0, 0, 8.8), 9.0, sw.park_text, sw.park_car, func() -> bool: return GameWorld.instance.player.vehicle != null)
	k.point("take", Vector3(42.0, 0, -5.4), 2.6, "Парковка: забрать свою машину", sw.park_take)
	for x6: float in [20.0, 64.0]:
		for z6: float in [9.0, 35.0]:
			k.lamp(Vector3(x6, 2.8, z6), 16.0, 1.2, Color(0.95, 0.97, 1.0))
	return k

static func _tone(l: int) -> Color:
	return [Color(0.1, 0.42, 0.78), Color(0.16, 0.6, 0.35), Color(0.92, 0.55, 0.12), Color(0.72, 0.18, 0.3)][l]

static func _rail(k: BuildKit, x0: float, x1: float, z: float, y: float, c: Color, holes: Array) -> void:
	var at := x0
	for o: Array in holes:
		k.box(Vector3(at, y, z - 0.12), Vector3(o[0], y + 1.05, z + 0.12), c)
		at = float(o[1])
	k.box(Vector3(at, y, z - 0.12), Vector3(x1, y + 1.05, z + 0.12), c)
