class_name Isles
extends RefCounted
## The archipelago around San Mirado: five big islands, each with a nature and a town of its own, and four small ones
## that can be bought. Every island has its own piece of height map (the old map keeps its own, untouched); the open sea
## between them is only a flat floor. Pure data: shapes, heights, roads, blocks, places and airports. What is drawn of
## it is put up by IsleWorld when somebody comes near.

const D := WorldGen.D
const BS := WorldGen.BS
const RT := WorldGen.RT
const STEP := 8.0
const FLOOR := -41.0
## the edge of the whole world (the old map ends at WorldGen.HALF)
const LIMIT := 15400.0
const VERSION := 1

## c: middle, half: half the side of its height map, r: radii of the coast, wob: bays and capes [times round, metres, phase],
## add / cut: round capes and bays [middle, radius], town: grid lines [i0, i1, j0, j1], air: see airports()
const LIST := [
	{"id": "aurora", "name": "Остров Аврора", "town_name": "Аврора-Сити", "kind": "city", "c": Vector2(-2400, 11640), "half": 2400.0, "r": Vector2(2050, 1700),
		"wob": [[3, 60.0, 0.6], [7, 30.0, 1.9], [13, 14.0, 0.2]], "add": [], "cut": [[Vector2(-4500, 12250), 330.0]], "town": [-28, -12, 88, 100],
		"land": D.ISLE_AURORA, "city": D.AURORA_CITY,
		"air": {"o": Vector2(-2400, 12300), "w": 360.0, "run": [-1000.0, 900.0], "code": "AUR"},
		"roads": [
			["Аэропортовый проспект", RT.AVENUE, 30.0, [Vector2(-2640, 12000), Vector2(-2640, 12258), Vector2(-2160, 12258), Vector2(-2160, 12000)]],
			["Кольцевая набережная", RT.COUNTRY, 170.0, [Vector2(-1440, 10800), Vector2(-960, 10960), Vector2(-660, 11640), Vector2(-820, 12500), Vector2(-1350, 13010),
				Vector2(-2400, 13090), Vector2(-3450, 13010), Vector2(-3900, 12600), Vector2(-3980, 11700), Vector2(-3820, 11000), Vector2(-3360, 10800)]],
			["Портовая улица", RT.COUNTRY, 40.0, [Vector2(-1440, 11520), Vector2(-690, 11520)]]],
		"port": [Vector2(-520, 11520), Vector2(1, 0)]},
	{"id": "sapphire", "name": "Остров Сапфир", "town_name": "Сапфир-Бэй", "kind": "resort", "c": Vector2(12600, -600), "half": 2000.0, "r": Vector2(1550, 1250),
		"wob": [[4, 50.0, 0.0], [9, 28.0, 1.2], [15, 12.0, 2.2]], "add": [[Vector2(13900, -1000), 300.0]], "cut": [[Vector2(11270, -1130), 360.0]], "town": [101, 108, -13, -8],
		"land": D.ISLE_SAPPHIRE, "city": D.SAPPHIRE_TOWN,
		"air": {"o": Vector2(12560, -420), "w": 240.0, "run": [-760.0, 900.0], "code": "SFR"},
		"roads": [
			["Дорога в аэропорт", RT.AVENUE, 30.0, [Vector2(12360, -960), Vector2(12360, -462), Vector2(12720, -462), Vector2(12720, -960)]],
			["Пляжная дорога", RT.COUNTRY, 150.0, [Vector2(12960, -1200), Vector2(13480, -1130), Vector2(13820, -640), Vector2(13640, 130), Vector2(12950, 390), Vector2(12150, 390),
				Vector2(11560, 130), Vector2(11450, -330), Vector2(11700, -780), Vector2(11830, -1140), Vector2(12120, -1200)]],
			["Дорога к причалу", RT.COUNTRY, 40.0, [Vector2(12960, -1440), Vector2(13330, -1500)]]],
		"port": [Vector2(13560, -1540), Vector2(0.94, -0.34)]},
	{"id": "palma", "name": "Остров Санта-Пальма", "town_name": "Пальмейра", "kind": "tropic", "c": Vector2(-11400, 1200), "half": 2000.0, "r": Vector2(1550, 1450),
		"wob": [[3, 80.0, 0.4], [5, 55.0, 1.1], [11, 22.0, 0.3], [17, 10.0, 1.0]], "add": [], "cut": [[Vector2(-9900, 500), 260.0], [Vector2(-12000, -330), 230.0]], "town": [-105, -99, 4, 10],
		"land": D.ISLE_PALMA, "city": D.PALMA_TOWN,
		"air": {"o": Vector2(-11200, 1560), "w": 180.0, "run": [-850.0, 750.0], "code": "SPA"},
		"roads": [
			["Дорога через джунгли", RT.COUNTRY, 150.0, [Vector2(-11880, 720), Vector2(-11420, 640), Vector2(-10950, 330), Vector2(-10480, 560), Vector2(-10270, 1210), Vector2(-10180, 1800),
				Vector2(-10420, 2230), Vector2(-11200, 2370), Vector2(-12150, 2260), Vector2(-12520, 1850), Vector2(-12480, 1200)]],
			["Дорога в аэропорт", RT.COUNTRY, 60.0, [Vector2(-11880, 1200), Vector2(-11640, 1300), Vector2(-11420, 1518), Vector2(-10980, 1518), Vector2(-10640, 1400), Vector2(-10270, 1210)]],
			["Северная дорога", RT.COUNTRY, 120.0, [Vector2(-12240, 480), Vector2(-12080, 200), Vector2(-11500, 30), Vector2(-11060, 80), Vector2(-10950, 330)]]],
		"port": [Vector2(-12800, 840), Vector2(-1, 0)]},
	{"id": "fuego", "name": "Остров Фуэго", "town_name": "Порто-Негро", "kind": "volcano", "c": Vector2(10800, -10440), "half": 2000.0, "r": Vector2(1650, 1500),
		"wob": [[4, 55.0, 2.0], [7, 40.0, 0.7], [13, 20.0, 0.1], [21, 10.0, 0.9]], "add": [], "cut": [[Vector2(9330, -11500), 240.0]], "town": [80, 86, -85, -80],
		"land": D.ISLE_FUEGO, "city": D.FUEGO_TOWN,
		"air": {"o": Vector2(11160, -9740), "w": 180.0, "run": [-700.0, 900.0], "code": "FGO"},
		"roads": [
			["Дорога вокруг вулкана", RT.COUNTRY, 170.0, [Vector2(9960, -10200), Vector2(9800, -10600), Vector2(9900, -11150), Vector2(10400, -11660), Vector2(11150, -11760), Vector2(11850, -11420),
				Vector2(12120, -10750), Vector2(11930, -9900), Vector2(12190, -9600), Vector2(12130, -9180), Vector2(11500, -9110), Vector2(10600, -9110), Vector2(10120, -9250), Vector2(9960, -9600)]],
			["Дорога в аэропорт", RT.COUNTRY, 60.0, [Vector2(10320, -9720), Vector2(10600, -9782), Vector2(11560, -9782), Vector2(11930, -9900)]],
			["Дорога к кратеру", RT.COUNTRY, 0.0, "spiral"]],
		"port": [Vector2(9330, -9900), Vector2(-1, 0)]},
	{"id": "wild", "name": "Остров Туманов", "town_name": "", "kind": "wild", "c": Vector2(-10800, -10200), "half": 1800.0, "r": Vector2(1400, 1350),
		"wob": [[3, 90.0, 1.4], [5, 60.0, 0.2], [9, 34.0, 1.0], [19, 14.0, 0.5]], "add": [[Vector2(-9560, -9500), 230.0]], "cut": [[Vector2(-12080, -10700), 320.0]], "town": [],
		"land": D.ISLE_WILD, "city": -1, "roads": [], "port": [Vector2(-10350, -8860), Vector2(0.1, 1)]},
	{"id": "turtle", "name": "Остров Черепах", "town_name": "", "kind": "private", "c": Vector2(4800, -9960), "half": 800.0, "r": Vector2(440, 370),
		"wob": [[3, 26.0, 0.3], [7, 12.0, 1.0]], "add": [], "cut": [], "town": [], "land": D.ISLE_PRIVATE, "city": -1, "roads": [], "price": 18000000},
	{"id": "heron", "name": "Остров Цапли", "town_name": "", "kind": "private", "c": Vector2(5400, 9960), "half": 1200.0, "r": Vector2(780, 610),
		"wob": [[3, 34.0, 1.3], [5, 22.0, 0.2], [9, 12.0, 1.0]], "add": [], "cut": [], "town": [], "land": D.ISLE_PRIVATE, "city": -1, "roads": [], "price": 45000000},
	{"id": "pearl", "name": "Остров Жемчужный", "town_name": "", "kind": "private", "c": Vector2(-8400, 8400), "half": 800.0, "r": Vector2(470, 420),
		"wob": [[4, 24.0, 0.8], [9, 10.0, 0.0]], "add": [], "cut": [], "town": [], "land": D.ISLE_PRIVATE, "city": -1, "roads": [], "price": 24000000},
	{"id": "magellan", "name": "Остров Магеллана", "town_name": "", "kind": "private", "c": Vector2(9600, -4800), "half": 1200.0, "r": Vector2(720, 650),
		"wob": [[3, 30.0, 2.3], [6, 20.0, 0.6], [11, 10.0, 0.0]], "add": [], "cut": [], "town": [], "land": D.ISLE_PRIVATE, "city": -1, "roads": [], "price": 38000000},
	{"id": "nova", "name": "Остров Надежды", "town_name": "Новый город", "kind": "own", "near": 3900.0, "far": 5300.0, "c": Vector2(-1200, -8700), "half": 1600.0, "r": Vector2(1020, 800),
		"wob": [[4, 26.0, 0.5], [9, 14.0, 1.4]], "add": [], "cut": [], "town": [-16, -4, -77, -68], "land": D.ISLE_NOVA, "city": D.NOVA_CITY,
		"roads": [["Дорога к пристани", RT.COUNTRY, 40.0, [Vector2(-1200, -8160), Vector2(-1200, -7950)]]], "port": [Vector2(-1200, -7960), Vector2(0, 1)]},
	{"id": "orion", "name": "Остров Орион", "town_name": "", "kind": "own", "near": 3900.0, "far": 5300.0, "c": Vector2(2200, -8700), "half": 800.0, "r": Vector2(450, 440),
		"wob": [[3, 16.0, 0.9], [7, 9.0, 0.2]], "add": [], "cut": [], "town": [], "land": D.ISLE_ORION, "city": -1, "roads": [], "port": [Vector2(2200, -8300), Vector2(0, 1)]},
	{"id": "frost", "name": "Белая гора", "town_name": "", "kind": "snow", "near": 4200.0, "far": 5600.0, "c": Vector2(-5900, -9700), "half": 1600.0, "r": Vector2(1190, 1090),
		"wob": [[3, 40.0, 0.2], [5, 26.0, 1.7], [11, 12.0, 0.4]], "add": [], "cut": [], "town": [], "land": D.ISLE_FROST, "city": -1,
		"roads": [["Горная дорога", RT.COUNTRY, 120.0, [Vector2(-5900, -8915), Vector2(-5400, -8960), Vector2(-5010, -9320), Vector2(-4950, -9800), Vector2(-5130, -10270), Vector2(-5560, -10540), Vector2(-6100, -10580),
			Vector2(-6590, -10400), Vector2(-6880, -10000), Vector2(-6870, -9480), Vector2(-6560, -9090), Vector2(-6200, -8925), Vector2(-5900, -8915)]]], "port": [Vector2(-5900, -8800), Vector2(0, 1)]},
	{"id": "coral", "name": "Коралловая бухта", "town_name": "", "kind": "resort", "near": 3900.0, "far": 5300.0, "c": Vector2(-6600, 11400), "half": 1000.0, "r": Vector2(520, 460),
		"wob": [[3, 22.0, 0.7], [5, 13.0, 2.1]], "add": [], "cut": [], "town": [], "land": D.ISLE_CORAL, "city": -1, "roads": [], "port": [Vector2(-6600, 11600), Vector2(0, 1)]},
]
const VOLCANO := Vector2(11000, -10900)
const VOLCANO_R := 1150.0
const VOLCANO_H := 430.0
const CRATER := 150.0
## the business centre of Аврора-Сити and its park, by grid cells
const CBD := Rect2i(-24, 88, 8, 6)
const AURORA_PARK := [Vector2i(-21, 95), Vector2i(-20, 95), Vector2i(-21, 96), Vector2i(-20, 96), Vector2i(-21, 97), Vector2i(-20, 97)]
## level places without a road: [island, middle, radius]
const PADS := [["wild", Vector2(-11720, -9800), 150.0], ["wild", Vector2(-10950, -10350), 55.0], ["wild", Vector2(-10180, -10700), 45.0], ["palma", Vector2(-11240, 420), 60.0],
	["frost", Vector2(-5900, -9060), 130.0], ["coral", Vector2(-6600, 11400), 175.0], ["orion", Vector2(2200, -8700), 370.0], ["fuego", Vector2(10560, -10930), 34.0], ["aurora", Vector2(-3620, 12350), 70.0]]
## the abandoned airstrip on the uninhabited island: middle, half the length, half the width
const STRIP := [Vector2(-10480, -9330), 430.0, 26.0]

const CLEAR := [[Vector2(-11605, -9745), 34.0], [Vector2(-11640, -9884), 16.0], [Vector2(-11790, -9705), 9.0], [Vector2(-10932, -10386), 9.0], [Vector2(-10158, -10732), 9.0], [Vector2(-10390, -9096), 34.0], [Vector2(-11330, -8990), 14.0], [Vector2(-6600, 11400), 170.0], [Vector2(-800, -2358), 50.0], [Vector2(-656, -1660), 48.0], [Vector2(-552, -1655), 44.0], [Vector2(-5900, -9060), 135.0], [Vector2(-1160, -8050), 34.0], [Vector2(-556, -1712), 30.0], [Vector2(2200, -8700), 420.0], [Vector2(-2400, 11580), 33.0], [Vector2(-11720, -9800), 92.0], [Vector2(-10950, -10350), 42.0], [Vector2(-10180, -10700), 26.0], [Vector2(-11240, 420), 48.0], [Vector2(-10700, 830), 26.0],
	[Vector2(10560, -10930), 30.0], [Vector2(-3620, 12350), 26.0], [Vector2(12620, 300), 60.0], [Vector2(-520, 11520), 60.0], [Vector2(13560, -1540), 60.0], [Vector2(-12800, 840), 60.0],
	[Vector2(9330, -9900), 60.0], [Vector2(-10350, -8860), 40.0]]

var gen: WorldGen
var h := {}            # id -> PackedFloat32Array
var n := {}            # id -> samples a side
var o := {}            # id -> Vector2, the north-west corner
var paths := {}        # id -> [{name, type, pts: PackedVector3Array}]
var airports: Array = []
var sights: Array = []

func _init(g: WorldGen) -> void:
	gen = g

# ================================================================= geography
static func at(x: float, z: float) -> Dictionary:
	for s: Dictionary in LIST:
		var c: Vector2 = s["c"]
		var hf: float = s["half"]
		if absf(x - c.x) < hf and absf(z - c.y) < hf:
			return s
	return {}

static func by_id(id: String) -> Dictionary:
	for s: Dictionary in LIST:
		if String(s["id"]) == id:
			return s
	return {}

static func town_rect(s: Dictionary) -> Rect2:
	var t: Array = s["town"]
	if t.is_empty():
		return Rect2()
	return Rect2(float(t[0]) * WorldGen.GRID, float(t[2]) * WorldGen.GRID, float(int(t[1]) - int(t[0])) * WorldGen.GRID, float(int(t[3]) - int(t[2])) * WorldGen.GRID)

## all the level ground of an airport: road, terminal, apron, taxiway, runway
static func air_rect(s: Dictionary) -> Rect2:
	if not s.has("air"):
		return Rect2()
	var a: Dictionary = s["air"]
	var p: Vector2 = a["o"]
	return Rect2(p.x + float(a["run"][0]) - 60.0, p.y - 60.0, float(a["run"][1]) - float(a["run"][0]) + 120.0, 530.0)

static func _box(r: Rect2, x: float, z: float) -> float:
	var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)

## metres inland from the coast (negative: out at sea)
static func dist(s: Dictionary, x: float, z: float) -> float:
	var c: Vector2 = s["c"]
	var r: Vector2 = s["r"]
	var dx := x - c.x
	var dz := z - c.y
	var f := (dx * dx) / (r.x * r.x) + (dz * dz) / (r.y * r.y)
	var gx := 2.0 * dx / (r.x * r.x)
	var gz := 2.0 * dz / (r.y * r.y)
	var d := (1.0 - f) / maxf(sqrt(gx * gx + gz * gz), 0.0004)
	var a := atan2(dz, dx)
	for w: Array in s["wob"]:
		d += float(w[1]) * sin(a * float(w[0]) + float(w[2]))
	for q: Array in s["add"]:
		d = maxf(d, float(q[1]) - Vector2(x, z).distance_to(q[0]))
	for q2: Array in s["cut"]:
		d = minf(d, Vector2(x, z).distance_to(q2[0]) - float(q2[1]))
	if s.has("air"):
		d = maxf(d, 190.0 - _box(air_rect(s), x, z))
	if not (s["town"] as Array).is_empty():
		d = maxf(d, 190.0 - _box(town_rect(s), x, z))
	return d

static func district(x: float, z: float) -> int:
	var s := at(x, z)
	if s.is_empty() or dist(s, x, z) <= 0.0:
		return D.OCEAN
	if s.has("air") and air_rect(s).has_point(Vector2(x, z)):
		return D.AIRPORT
	if int(s["city"]) >= 0 and town_rect(s).has_point(Vector2(x, z)):
		if String(s["id"]) == "aurora" and CBD.has_point(Vector2i(floori(x / WorldGen.GRID), floori(z / WorldGen.GRID))):
			return D.AURORA_CBD
		return int(s["city"])
	return int(s["land"])

## which land a place belongs to: "" is San Mirado with Laguna, else the id of the island ("sea" on the open water)
static func land(p: Vector3) -> String:
	if absf(p.x) < WorldGen.HALF and absf(p.z) < WorldGen.HALF:
		return ""
	var s := at(p.x, p.z)
	return "sea" if s.is_empty() else String(s["id"])

static func same_land(a: Vector3, b: Vector3) -> bool:
	return land(a) == land(b)

## a place one can really be at (the rooms of the houses lie high above the empty corner of the sea)
static func in_world(p: Vector3) -> bool:
	return is_finite(p.x) and is_finite(p.y) and is_finite(p.z) and absf(p.x) < LIMIT - 60.0 and absf(p.z) < LIMIT - 60.0 and not is_room(p)

static func is_room(p: Vector3) -> bool:
	return p.x > 8000.0 and p.z > 8000.0 and p.y > 200.0 and p.x < 10600.0 and p.z < 12200.0

## places in the open country where no tree grows: sights, harbours, the old airstrip, bought land that is built on
static func cleared(x: float, z: float) -> bool:
	var q := Vector2(x, z)
	for c: Array in CLEAR:
		if q.distance_squared_to(c[0]) < float(c[1]) * float(c[1]):
			return true
	if x > -1740.0 and x < -660.0 and z > -8130.0 and z < -7860.0:          # the seaside of the own city
		return true
	if x < -4700.0 and x > -7100.0 and z < -8600.0 and z > -10900.0 and (Ski.on_run(q) or SkiWorld.TUNNEL.has_point(q)):
		return true
	if x < -10100.0 and z < -8900.0 and z > -10800.0 and NatPark.on_trail(q):
		return true
	var st: Vector2 = STRIP[0]
	if absf(x - st.x) < float(STRIP[1]) + 20.0 and absf(z - st.y) < 62.0:
		return true
	return IsleWorld.path_dist(x, z) < 4.0

## an airport in its own frame: the road at z = -42, the terminal 0…90, the apron 90…250, the taxiway at 273, the runway at 400
static func airport(s: Dictionary) -> Dictionary:
	var a: Dictionary = s["air"]
	var p: Vector2 = a["o"]
	return {"id": String(s["id"]), "name": String(s["town_name"]), "code": String(a["code"]), "w": float(a["w"]), "run": a["run"],
		"frame": Transform3D(Basis(), Vector3(p.x, WorldGen.CITY_Y, p.y))}

# ================================================================= heights
func height_at(x: float, z: float) -> float:
	var s := at(x, z)
	if s.is_empty():
		return FLOOR
	var id := String(s["id"])
	var a: PackedFloat32Array = h.get(id, PackedFloat32Array())
	if a.is_empty():
		return FLOOR
	var m: int = n[id]
	var p: Vector2 = o[id]
	var fx := clampf((x - p.x) / STEP, 0.0, m - 1.001)
	var fz := clampf((z - p.y) / STEP, 0.0, m - 1.001)
	var i := int(fx)
	var j := int(fz)
	var k := j * m + i
	var tx := fx - i
	return lerpf(lerpf(a[k], a[k + 1], tx), lerpf(a[k + m], a[k + m + 1], tx), fz - j)

## the drawn and solid ground (two triangles in every square)
func surface_at(x: float, z: float) -> float:
	var s := at(x, z)
	if s.is_empty():
		return FLOOR
	var id := String(s["id"])
	var a: PackedFloat32Array = h[id]
	var m: int = n[id]
	var p: Vector2 = o[id]
	var fx := clampf((x - p.x) / STEP, 0.0, m - 1.001)
	var fz := clampf((z - p.y) / STEP, 0.0, m - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var k := j * m + i
	if tx + tz <= 1.0:
		return a[k] + (a[k + 1] - a[k]) * tx + (a[k + m] - a[k]) * tz
	var q := a[k + m + 1]
	return q + (a[k + m] - q) * (1.0 - tx) + (a[k + 1] - q) * (1.0 - tz)

func _raw(s: Dictionary, x: float, z: float) -> float:
	var d := dist(s, x, z)
	var c: Vector2 = s["c"]
	var hf: float = s["half"]
	var edge := smoothstep(hf - 330.0, hf - 24.0, maxf(absf(x - c.x), absf(z - c.y)))
	var kind := String(s["kind"])
	var out: float
	if d <= 0.0:
		out = gen._beach_profile(d)
	else:
		var land := WorldGen.CITY_Y + _hills(s, kind, x, z, d)
		var shore := gen._beach_profile(d)
		if kind in ["wild", "volcano"]:
			# rocks and cliffs between the beaches
			var rough := smoothstep(-0.05, 0.25, gen.noise_hill.get_noise_2d(x * 1.7 + 300.0, z * 1.7))
			shore = lerpf(shore, gen._rocky_profile(d), rough)
			out = lerpf(shore, land, lerpf(smoothstep(0.0, 170.0, d), smoothstep(0.0, 60.0, d), rough))
		else:
			out = lerpf(shore, land, smoothstep(0.0, 170.0, d))
	return lerpf(out, FLOOR, edge)

func _hills(s: Dictionary, kind: String, x: float, z: float, d: float) -> float:
	var flat := 1.0
	if s.has("air"):
		flat *= smoothstep(10.0, 170.0, _box(air_rect(s), x, z))
	if not (s["town"] as Array).is_empty():
		flat *= smoothstep(20.0, 190.0, _box(town_rect(s), x, z))
	if flat <= 0.0:
		return 0.0
	var a := gen.noise_hill.get_noise_2d(x * 1.2 + 900.0, z * 1.2) * 0.5 + 0.5
	var v := 0.0
	match kind:
		"tropic":
			var m := gen.noise_mtn.get_noise_2d(x * 1.4 - 700.0, z * 1.4) * 0.5 + 0.5
			v = smoothstep(140.0, 760.0, d) * (10.0 + 80.0 * a * a + 95.0 * m * m)
		"wild":
			var m2 := gen.noise_mtn.get_noise_2d(x * 1.3 + 4000.0, z * 1.3) * 0.5 + 0.5
			v = smoothstep(60.0, 720.0, d) * (18.0 + 40.0 * a + 250.0 * m2 * m2)
		"volcano":
			v = smoothstep(80.0, 500.0, d) * (4.0 + 22.0 * a * a)
			var q := Vector2(x, z).distance_to(VOLCANO)
			if q < VOLCANO_R + 160.0:
				var ang := atan2(z - VOLCANO.y, x - VOLCANO.x)
				var w := gen.noise_det.get_noise_2d(x * 0.8, z * 0.8)
				var t := clampf(1.0 - q / VOLCANO_R, 0.0, 1.0)
				var rib := (sin(ang * 11.0 + 2.4 * w) * 9.0 + sin(ang * 23.0) * 4.0) * smoothstep(0.02, 0.3, t) * smoothstep(0.95, 0.7, t)
				var cone := VOLCANO_H * pow(t, 1.55) + rib + 5.0 * w * smoothstep(0.0, 0.2, t)
				if q < CRATER:
					var rim := VOLCANO_H * pow(1.0 - CRATER / VOLCANO_R, 1.55)
					cone = rim - 74.0 + 74.0 * smoothstep(CRATER * 0.42, CRATER * 0.96, q)
				v = maxf(v * smoothstep(0.35, 0.0, t), cone)
		"resort": v = smoothstep(120.0, 420.0, d) * (1.0 + 12.0 * a * a)
		"city":
			v = smoothstep(120.0, 420.0, d) * 3.0 * a
			# the look-out hill in the west
			v += 58.0 * smoothstep(300.0, 60.0, Vector2(x, z).distance_to(Vector2(-3620, 12350)))
		"snow":
			# one mountain: smooth on the south side where the runs are, rocky ridges on the others
			var pk := Vector2(x + 5900.0, z + 10130.0)
			var e := Vector2(pk.x * 1.05, pk.y * (0.96 if pk.y > 0.0 else 1.5)).length()
			v = 262.0 * pow(clampf(1.0 - e / 1000.0, 0.0, 1.0), 1.28)
			var south := smoothstep(0.15, 0.6, pk.normalized().y) if e > 1.0 else 1.0
			var m3 := gen.noise_mtn.get_noise_2d(x * 1.6 + 2200.0, z * 1.6)
			v += (1.0 - south) * smoothstep(60.0, 260.0, d) * smoothstep(0.0, 120.0, v) * smoothstep(0.0, 140.0, e) * m3 * 46.0
			# a spur in the west for the park with the jumps
			var pa := (x + 6440.0) * 0.607 + (z + 9720.0) * 0.794
			var pb := (x + 6440.0) * 0.794 - (z + 9720.0) * 0.607
			v += 52.0 * clampf(1.0 - pa / 580.0, 0.0, 1.0) * exp(-pow(pb / 92.0, 4.0)) * (exp(-pow(pa / 80.0, 2.0)) if pa < 0.0 else 1.0)
			v = maxf(v, 0.0)
		"private": v = smoothstep(90.0, 330.0, d) * (2.0 + 26.0 * a * a)
	return v * flat

func generate(cache: String) -> void:
	for s: Dictionary in LIST:
		var id := String(s["id"])
		n[id] = int(float(s["half"]) * 2.0 / STEP) + 1
		o[id] = (s["c"] as Vector2) - Vector2.ONE * float(s["half"])
	if _load(cache):
		return
	var t0 := Time.get_ticks_msec()
	for s: Dictionary in LIST:
		var id := String(s["id"])
		var m: int = n[id]
		var rows: Array = []
		rows.resize(m)
		var task := WorkerThreadPool.add_group_task(_row.bind(s, rows, m, o[id]), m, -1, true, "isles")
		WorkerThreadPool.wait_for_group_task_completion(task)
		var a := PackedFloat32Array()
		for r: PackedFloat32Array in rows:
			a.append_array(r)
		_pads(s, a, m)
		paths[id] = _lay_roads(s, a, m)
		h[id] = a
	print("[world] islands made in %d ms" % (Time.get_ticks_msec() - t0))
	_save(cache)

func _row(j: int, s: Dictionary, rows: Array, m: int, p: Vector2) -> void:
	var r := PackedFloat32Array()
	r.resize(m)
	for i in m:
		r[i] = _raw(s, p.x + i * STEP, p.y + j * STEP)
	rows[j] = r

func _pads(s: Dictionary, a: PackedFloat32Array, m: int) -> void:
	var p: Vector2 = o[String(s["id"])]
	for q: Array in PADS:
		if q[0] != s["id"]:
			continue
		var c: Vector2 = q[1]
		var y := maxf(_raw(s, c.x, c.y), WorldGen.CITY_Y)
		_level(a, m, p, Rect2(c, Vector2.ZERO).grow(float(q[2])), y, 26.0, true)
	if PrivateIsles.DATA.has(String(s["id"])):
		_level(a, m, p, PrivateIsles.level_rect(String(s["id"])), PrivateIsles.Y, 70.0, false)
	if String(s["id"]) == "wild":
		var c2: Vector2 = STRIP[0]
		_level(a, m, p, Rect2(c2 - Vector2(STRIP[1], STRIP[2]), Vector2(STRIP[1], STRIP[2]) * 2.0), WorldGen.CITY_Y + 1.0, 60.0, false)
		for t: String in NatWays.WAYS:
			_grade(a, m, p, NatPark.way(t))

## a foot path through the mountains: cut into the slope and filled up where it would be steeper than one can walk
static func _grade(a: PackedFloat32Array, m: int, p: Vector2, w: PackedVector2Array) -> void:
	var ys := PackedFloat32Array()
	for q: Vector2 in w:
		var fx := (q.x - p.x) / STEP
		var fz := (q.y - p.y) / STEP
		var i := int(fx)
		var j := int(fz)
		ys.append(lerpf(lerpf(a[j * m + i], a[j * m + i + 1], fx - i), lerpf(a[(j + 1) * m + i], a[(j + 1) * m + i + 1], fx - i), fz - j))
	for turn in 2500:
		var worst := 0.0
		for k in w.size() - 1:
			var most := w[k].distance_to(w[k + 1]) * 0.4
			var over := absf(ys[k + 1] - ys[k]) - most
			if over > 0.05:
				worst = maxf(worst, over)
				var half := over * 0.5 * signf(ys[k + 1] - ys[k])
				if k > 0:
					ys[k] += half
				if k + 1 < w.size() - 1:
					ys[k + 1] -= half
		if worst < 0.1:
			break
	var best := {}
	for k2 in w.size() - 1:
		var box := Rect2(w[k2], Vector2.ZERO).expand(w[k2 + 1]).grow(26.0)
		for j2 in range(maxi(int((box.position.y - p.y) / STEP), 0), mini(int((box.end.y - p.y) / STEP) + 1, m - 1) + 1):
			for i2 in range(maxi(int((box.position.x - p.x) / STEP), 0), mini(int((box.end.x - p.x) / STEP) + 1, m - 1) + 1):
				var q2 := Vector2(p.x + i2 * STEP, p.y + j2 * STEP)
				var c := Geometry2D.get_closest_point_to_segment(q2, w[k2], w[k2 + 1])
				var d := q2.distance_to(c)
				var id := j2 * m + i2
				if d < 26.0 and (not best.has(id) or d < float(best[id][0])):
					best[id] = [d, lerpf(ys[k2], ys[k2 + 1], w[k2].distance_to(c) / maxf(w[k2].distance_to(w[k2 + 1]), 0.1))]
	for id2: int in best:
		a[id2] = lerpf(float(best[id2][1]), a[id2], smoothstep(STEP * 0.9, 26.0, float(best[id2][0])))

static func _level(a: PackedFloat32Array, m: int, p: Vector2, r: Rect2, y: float, band: float, round_: bool) -> void:
	var g := r.grow(band + STEP)
	var c := r.get_center()
	for j in range(maxi(int((g.position.y - p.y) / STEP), 0), mini(int((g.end.y - p.y) / STEP) + 1, m - 1) + 1):
		for i in range(maxi(int((g.position.x - p.x) / STEP), 0), mini(int((g.end.x - p.x) / STEP) + 1, m - 1) + 1):
			var q := Vector2(p.x + i * STEP, p.y + j * STEP)
			var d := maxf(q.distance_to(c) - r.size.x * 0.5, 0.0) if round_ else _box(r, q.x, q.y)
			var k := j * m + i
			a[k] = lerpf(y, a[k], smoothstep(STEP, STEP + band, d))

# ================================================================= roads
static func _spiral() -> Array:
	var out := []
	for k in 31:
		var t := k / 30.0
		var ang := PI + t * PI * 1.5
		out.append(VOLCANO + Vector2.from_angle(ang) * lerpf(1120.0, 420.0, pow(t, 0.55)))
	return out

## the roads of an island as points every 40 m at most, with a gentle climb; the ground is cut and filled to fit them
func _lay_roads(s: Dictionary, a: PackedFloat32Array, m: int) -> Array:
	var out: Array = []
	var p: Vector2 = o[String(s["id"])]
	var best := PackedFloat32Array()
	best.resize(a.size())
	best.fill(1e6)
	var want := PackedFloat32Array()
	want.resize(a.size())
	var town := town_rect(s).grow(14.0) if not (s["town"] as Array).is_empty() else Rect2()
	var fixed := {}            # points of roads already laid: Vector2i (m) -> height
	for rd: Array in s["roads"]:
		var raw_pts: Array = _spiral() if rd[3] is String else (rd[3] as Array).duplicate()
		# an end that is not on the town's grid joins the nearest point of a road that is there already
		for e in [0, raw_pts.size() - 1]:
			var q: Vector2 = raw_pts[e]
			if _on_grid(s, q):
				continue
			var nb := Vector2.INF
			for f: Vector2i in fixed:
				if Vector2(f).distance_to(q) < 90.0 and Vector2(f).distance_to(q) < nb.distance_to(q):
					nb = Vector2(f)
			if nb != Vector2.INF:
				raw_pts[e] = nb
		var poly := gen._fillet(raw_pts, float(rd[2])) if float(rd[2]) > 0.0 else PackedVector2Array(raw_pts)
		var pts := PackedVector2Array()
		for k in poly.size() - 1:
			var seg := poly[k].distance_to(poly[k + 1])
			if seg < 3.0:
				continue
			var cnt := maxi(1, int(ceil(seg / 40.0)))
			for t in cnt:
				pts.append(poly[k].lerp(poly[k + 1], float(t) / cnt).round())
		pts.append(poly[poly.size() - 1].round())
		var ys := PackedFloat32Array()
		for q2 in pts:
			var i := clampi(int(round((q2.x - p.x) / STEP)), 0, m - 1)
			var j := clampi(int(round((q2.y - p.y) / STEP)), 0, m - 1)
			ys.append(maxf(a[j * m + i], WorldGen.CITY_Y))
		var pin := {}
		for k2 in pts.size():
			var key := Vector2i(pts[k2])
			if fixed.has(key):
				pin[k2] = fixed[key]
			elif town.has_point(pts[k2]):
				pin[k2] = WorldGen.CITY_Y
		for it in 40:
			for k3 in pin:
				ys[k3] = pin[k3]
			var c := ys.duplicate()
			for k4 in range(1, ys.size() - 1):
				c[k4] = (ys[k4 - 1] + ys[k4] * 2.0 + ys[k4 + 1]) * 0.25
			ys = c
		for k3 in pin:
			ys[k3] = pin[k3]
		for it2 in 30:
			for k5 in range(1, ys.size()):
				var g := pts[k5].distance_to(pts[k5 - 1]) * 0.095
				if not pin.has(k5):
					ys[k5] = clampf(ys[k5], ys[k5 - 1] - g, ys[k5 - 1] + g)
			for k6 in range(ys.size() - 2, -1, -1):
				var g2 := pts[k6].distance_to(pts[k6 + 1]) * 0.095
				if not pin.has(k6):
					ys[k6] = clampf(ys[k6], ys[k6 + 1] - g2, ys[k6 + 1] + g2)
		var p3 := PackedVector3Array()
		for k7 in pts.size():
			p3.append(Vector3(pts[k7].x, ys[k7], pts[k7].y))
			fixed[Vector2i(pts[k7])] = ys[k7]
		out.append({"name": rd[0], "type": rd[1], "pts": p3})
		var hw: float = float(WorldGen.ROAD_WIDTH[int(rd[1])]) * 0.5
		for k8 in p3.size() - 1:
			var pa := pts[k8]
			var pb := pts[k8 + 1]
			var ln := maxf(pa.distance_to(pb), 0.1)
			var box := Rect2(pa, Vector2.ZERO).expand(pb).grow(48.0)
			for j2 in range(maxi(int((box.position.y - p.y) / STEP), 0), mini(int((box.end.y - p.y) / STEP) + 1, m - 1) + 1):
				for i2 in range(maxi(int((box.position.x - p.x) / STEP), 0), mini(int((box.end.x - p.x) / STEP) + 1, m - 1) + 1):
					var q3 := Vector2(p.x + i2 * STEP, p.y + j2 * STEP)
					var c3 := Geometry2D.get_closest_point_to_segment(q3, pa, pb)
					var d := maxf(q3.distance_to(c3) - hw, 0.0)
					var kk := j2 * m + i2
					if d < best[kk]:
						best[kk] = d
						want[kk] = lerpf(p3[k8].y, p3[k8 + 1].y, pa.distance_to(c3) / ln)
	for kk2 in a.size():
		if best[kk2] < 46.0 and not town.has_point(Vector2(p.x + (kk2 % m) * STEP, p.y + (kk2 / m) * STEP)):
			a[kk2] = lerpf(want[kk2], a[kk2], smoothstep(10.0, 46.0, best[kk2]))
	return out

static func _on_grid(s: Dictionary, q: Vector2) -> bool:
	var t: Array = s["town"]
	if t.is_empty():
		return false
	var g := Vector2i(roundi(q.x / WorldGen.GRID), roundi(q.y / WorldGen.GRID))
	return Vector2(g * int(WorldGen.GRID)).distance_to(q) < 1.0 and g.x >= int(t[0]) and g.x <= int(t[1]) and g.y >= int(t[2]) and g.y <= int(t[3])

# ================================================================= the cache on the disk
func _load(path: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or f.get_32() != VERSION or f.get_32() != _shape():
		return false
	for s: Dictionary in LIST:
		var id := String(s["id"])
		var want: int = int(n[id]) * int(n[id])
		var a := f.get_buffer(want * 4).to_float32_array()
		if a.size() != want:
			return false
		h[id] = a
		var rs := []
		for k in f.get_32():
			var rd: Array = (s["roads"] as Array)[k]
			var cnt := f.get_32()
			var pts := f.get_buffer(cnt * 12).to_vector3_array()
			if pts.size() != cnt:
				return false
			rs.append({"name": rd[0], "type": rd[1], "pts": pts})
		paths[id] = rs
	return true

func _save(path: String) -> void:
	if path.is_empty():
		return
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_32(VERSION)
	f.store_32(_shape())
	for s: Dictionary in LIST:
		var id := String(s["id"])
		f.store_buffer((h[id] as PackedFloat32Array).to_byte_array())
		f.store_32((paths[id] as Array).size())
		for r: Dictionary in paths[id]:
			f.store_32((r["pts"] as PackedVector3Array).size())
			f.store_buffer((r["pts"] as PackedVector3Array).to_byte_array())

## changes with every change of the table above, so an old file is never taken for a new one
static func _shape() -> int:
	return hash(str(LIST) + str(PADS) + str(STRIP) + str(PrivateIsles.DATA) + str(NatWays.WAYS)) & 0x7fffffff
