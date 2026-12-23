class_name WorldGen
extends RefCounted
## Deterministic procedural layout of the San Mirado island: districts, terrain, road graph,
## city blocks, buildings, landmarks and points of interest. Pure data — no scene nodes.

const VERSION := 15
const GRID := 120.0
const IMIN := -25
const IMAX := 18
const JMIN := -25
const JMAX := 22
const HALF := 7000.0
const HM_STEP := 8.0
const HM_N := 1751
const CITY_Y := 4.0
const SEA := 0.0
const RIVER_X := -900.0
const CHUNK := 256.0
const LANE_W := 3.5
## The west, added later: the desert «Аренас» with the town of Пуэбло-Секо. Everything there is generated
## after the old city (roads, blocks, landmarks), so all that was already on the island keeps its place.
const TOWN_I := Vector2i(-35, -29)
const TOWN_J := Vector2i(-3, 4)
const TOWN_RECT := Rect2(-4260.0, -420.0, 840.0, 960.0)
## The east, added after the desert: the island «Лагуна» with the resort town of Лагуна-Бэй, jungle hills,
## beaches and a lighthouse, joined to the main island by a bridge along the main avenue (z = 0).
## Generated after everything else, like the west, so nothing older moves.
const ISLE_C := Vector2(4700.0, -100.0)
const ISLE_R := Vector2(1500.0, 2300.0)
const ISLE_I := Vector2i(28, 34)
const ISLE_J := Vector2i(-5, 5)
const ISLE_TOWN_RECT := Rect2(3300.0, -660.0, 840.0, 1320.0)
const LIGHTHOUSE := Vector2(6170.0, -120.0)
## flat-topped rock mesas in the desert: [centre, radius, height]
const MESAS := [[Vector2(-3700, -2300), 150.0, 40.0], [Vector2(-4120, -1300), 115.0, 30.0], [Vector2(-3420, -1050), 80.0, 24.0],
	[Vector2(-3950, 2250), 150.0, 42.0], [Vector2(-3420, 2050), 95.0, 28.0], [Vector2(-4250, 900), 90.0, 26.0]]

enum D {OCEAN, DOWNTOWN, BUSINESS, MIDTOWN, BEACH, HILLS, RUSTSIDE, SOUTHSIDE, PORT, AIRPORT, SUBURBS, MOUNTAINS, FARMLAND, RIVER, DESERT, TOWN, ISLAND, ISLE_TOWN,
	ISLE_AURORA, AURORA_CITY, AURORA_CBD, ISLE_SAPPHIRE, SAPPHIRE_TOWN, ISLE_PALMA, PALMA_TOWN, ISLE_FUEGO, FUEGO_TOWN, ISLE_WILD, ISLE_PRIVATE, ISLE_NOVA, NOVA_CITY, ISLE_ORION, ISLE_FROST, ISLE_CORAL}
const DISTRICT_NAMES := ["Океан", "Даунтаун", "Деловой квартал", "Мидтаун", "Корал-Бич", "Эльдорадо-Хиллз", "Ржавый квартал",
	"Саут-Сайд", "Порт Сан-Мирадо", "Аэропорт", "Палм-Вэлли", "Сьерра-Верде", "Северные фермы", "Река Мирадо", "Пустыня Аренас", "Пуэбло-Секо", "Остров Лагуна", "Лагуна-Бэй",
	"Остров Аврора", "Аврора-Сити", "Полярис — деловой центр", "Остров Сапфир", "Сапфир-Бэй", "Остров Санта-Пальма", "Пальмейра", "Остров Фуэго", "Порто-Негро", "Остров Туманов", "Частный остров", "Остров Надежды", "Ваш город", "Остров Орион", "Белая гора", "Коралловая бухта"]

enum RT {STREET, AVENUE, HIGHWAY, COUNTRY}
const ROAD_WIDTH := [12.0, 17.0, 26.0, 9.0]
const ROAD_SPEED := [13.0, 16.0, 27.0, 18.0]   # m/s speed limits (~47, 58, 97, 65 km/h)
const LANES := [1, 2, 3, 1]

# building styles (match building.gdshader)
enum BS {GLASS, OFFICE, APARTMENT, HOUSE, SHOP, WAREHOUSE, ROOF, TILEROOF, PLAIN, BRICK}

var height := PackedFloat32Array()
var noise_hill := FastNoiseLite.new()
var noise_mtn := FastNoiseLite.new()
var noise_det := FastNoiseLite.new()

# road graph
var nodes: Array[Vector3] = []
var node_grid := {}           # Vector2i -> node id
var node_edges: Array = []    # node id -> Array[int]
var node_signal: PackedByteArray = PackedByteArray()  # 1 = traffic light
var edges: Array = []         # Dictionary per edge
var astar := AStar3D.new()
# blocks / buildings / pois
var cells := {}               # Vector2i -> Dictionary
var buildings: Array = []     # Dictionary per building
var pois: Array = []          # Dictionary per point of interest
var poi_by_id := {}
var parks: Array = []         # Rect2
var highways: Array = []      # Array of PackedVector2Array polylines (+ meta)
var corridor_dist := PackedFloat32Array()
var plots := {}               # building land for sale: id -> {id, pos, w, d, yaw, face, apron, rect} (see Land.PLOTS)
var driveways: Array = []     # Rect2: no lamps, trees or parked cars there
var specials: Array = []      # misc landmark descriptors consumed by WorldBuilder
var spawn_points := {}        # name -> [pos, yaw]
var hub := {}                 # service district around Castillo Customs (lots, parked vehicles, npcs, job points)
var collectibles: Array = []  # Vector3
var stunt_jumps: Array = []   # {pos, yaw}
var parking_spots: Array = [] # {pos, yaw, district}
var isles: Isles              # the islands far out, each with a height map of its own
var isle_specials := {}       # island -> landmark descriptors (gas stations, car parks), built when somebody is near
var airports: Array = []      # {id, name, code, frame, w, run, gates} (see Isles.airport)
var _by_isle := {}            # island -> its buildings
var tunnel_x := Vector2(-1980.0, -1260.0)
var tunnel_z := -2400.0

func _init() -> void:
	noise_hill.seed = 11; noise_hill.frequency = 0.0022; noise_hill.fractal_octaves = 3
	noise_mtn.seed = 23; noise_mtn.frequency = 0.0016; noise_mtn.fractal_type = FastNoiseLite.FRACTAL_RIDGED; noise_mtn.fractal_octaves = 5
	noise_det.seed = 37; noise_det.frequency = 0.01; noise_det.fractal_octaves = 2

# ================================================================= geography
static func coast_x(z: float) -> float:
	return 2300.0 + 35.0 * sin(z / 260.0) + 20.0 * sin(z / 97.0)
static func south_coast_z(x: float) -> float:
	return 2700.0 + 25.0 * sin(x / 210.0)
static func west_coast_x(z: float) -> float:
	return -4420.0 + 45.0 * sin(z / 340.0) + 20.0 * sin(z / 97.0)
## where the island's west coast used to be: the old city layout still ends there, the desert begins
static func old_west_x(z: float) -> float:
	return -3080.0 + 30.0 * sin(z / 230.0)
static func north_coast_z(x: float) -> float:
	return -3060.0 + 30.0 * sin(x / 190.0)

## signed distance inland from the nearest coastline (positive = land)
static func coast_dist(x: float, z: float) -> float:
	return minf(minf(coast_x(z) - x, south_coast_z(x) - z), minf(x - west_coast_x(z), z - north_coast_z(x)))

## signed distance to the island's coast (positive on the island): an ellipse with a ragged shore
static func island_dist(x: float, z: float) -> float:
	var dx := x - ISLE_C.x
	var dz := z - ISLE_C.y
	var f := (dx * dx) / (ISLE_R.x * ISLE_R.x) + (dz * dz) / (ISLE_R.y * ISLE_R.y)
	var gx := 2.0 * dx / (ISLE_R.x * ISLE_R.x)
	var gz := 2.0 * dz / (ISLE_R.y * ISLE_R.y)
	var d := (1.0 - f) / maxf(sqrt(gx * gx + gz * gz), 0.0004)
	var a := atan2(dz, dx)
	return d + 45.0 * sin(a * 5.0) + 25.0 * sin(a * 11.0 + 1.3) + 12.0 * sin(a * 23.0)

static func district_at(x: float, z: float) -> int:
	if absf(x) >= HALF or absf(z) >= HALF:
		return Isles.district(x, z)
	# borders lie between grid lines (multiples of 120 + 60) so streets never sit exactly on a border
	if x > 2700.0 and island_dist(x, z) > 0.0:
		return D.ISLE_TOWN if ISLE_TOWN_RECT.has_point(Vector2(x, z)) else D.ISLAND
	if coast_dist(x, z) < 0.0:
		return D.OCEAN
	if x < old_west_x(z):
		return D.TOWN if TOWN_RECT.has_point(Vector2(x, z)) else D.DESERT
	if absf(x - RIVER_X) < 60.0 and z < south_coast_z(x):
		return D.RIVER
	if x > coast_x(z) - 140.0:
		return D.BEACH
	if x < -1020.0 and z > 1500.0:
		return D.AIRPORT
	if x > -60.0 and z > 1740.0:
		return D.PORT
	if x < -1020.0 and z < -660.0:
		return D.MOUNTAINS
	if z < -2520.0 and x < 540.0:
		return D.MOUNTAINS
	if x > 540.0 and z < -1380.0:
		return D.HILLS
	if z < -1380.0:
		return D.FARMLAND
	if x < -2100.0:
		return D.SUBURBS
	if x < -960.0:
		return D.RUSTSIDE
	if z < -660.0:
		return D.BUSINESS
	if x > 540.0 or x < -660.0:
		return D.MIDTOWN
	if z > 540.0:
		return D.SOUTHSIDE
	return D.DOWNTOWN

static func is_city(d: int) -> bool:
	return d in [D.DOWNTOWN, D.BUSINESS, D.MIDTOWN, D.RUSTSIDE, D.SOUTHSIDE, D.SUBURBS, D.HILLS, D.PORT, D.TOWN, D.ISLE_TOWN,
		D.AURORA_CITY, D.AURORA_CBD, D.SAPPHIRE_TOWN, D.PALMA_TOWN, D.FUEGO_TOWN, D.NOVA_CITY]

func mountain_mask(x: float, z: float) -> float:
	var a := minf(-1080.0 - x, -720.0 - z)
	var b := minf(-2560.0 - z, 480.0 - x)
	var river := smoothstep(60.0, 260.0, absf(x - RIVER_X))
	# the mountains end where the old coast was: west of it they sink into the desert
	return maxf(smoothstep(0.0, 450.0, a), smoothstep(0.0, 350.0, b)) * river * smoothstep(-3450.0, -3080.0, x)

func hill_mask(x: float, z: float) -> float:
	return smoothstep(620.0, 900.0, x) * smoothstep(-1400.0, -1700.0, z) * smoothstep(0.0, 200.0, coast_x(z) - 140.0 - x)

func raw_height(x: float, z: float) -> float:
	var land := CITY_Y
	var mm := mountain_mask(x, z)
	if mm > 0.0:
		var r := (noise_mtn.get_noise_2d(x, z) * 0.5 + 0.5)
		land += mm * (r * r * 260.0 + 30.0 * (noise_hill.get_noise_2d(x * 2.0, z * 2.0) * 0.5 + 0.5))
	var hm := hill_mask(x, z)
	if hm > 0.0:
		land += hm * (18.0 + 26.0 * noise_hill.get_noise_2d(x, z))
	if z < -1400.0 and x > -1080.0 and x < 600.0:
		land += 2.5 * noise_det.get_noise_2d(x * 0.3, z * 0.3) * smoothstep(-1400.0, -1550.0, z)
	# the west desert: long dunes and flat-topped mesas (the town and the roads stay flat)
	var ow := old_west_x(z)
	var dw := smoothstep(ow + 60.0, ow - 220.0, x)
	if dw > 0.0:
		land += dw * (_desert_open(x, z) * _dunes(x, z) + _mesas(x, z))
	# river channel
	var dr := absf(x - RIVER_X)
	if dr < 62.0:
		land = minf(land, lerpf(-5.0, CITY_Y, smoothstep(30.0, 60.0, dr)))
	# coastline
	var dc := coast_dist(x, z)
	var d := district_at(x, z)
	var shore: float
	var is_port := x > -120.0 and z > 1500.0 and x < 2100.0
	if is_port:
		dc = minf(coast_x(z) - x, 2690.0 - z)
	if is_port:
		# vertical quay wall, a dredged harbour, then the ordinary sea floor further out
		shore = CITY_Y if dc > 0.0 else minf(-14.0 * (1.0 - smoothstep(250.0, 900.0, -dc)), _seabed(-dc, -1.0))
	elif x > 1800.0 and z < 2500.0:
		shore = _beach_profile(dc)                      # sandy beach
	else:
		# the old island's rocky shores; the desert's long sandy beaches further west
		shore = lerpf(_rocky_profile(dc), _beach_profile(dc), smoothstep(old_west_x(z) - 40.0, old_west_x(z) - 220.0, x))
	var w := smoothstep(0.0, 170.0, dc) if not is_port else (1.0 if dc > 2.0 else 0.0)
	var h := lerpf(shore, land, w)
	if d == D.OCEAN:
		h = minf(h, shore)
	# the island: its own beaches and sea floor, jungle hills east of the town
	if x > 2300.0:
		var di := island_dist(x, z)
		if di > -2500.0:
			var hi := lerpf(_beach_profile(di), CITY_Y + _island_hills(x, z, di), smoothstep(0.0, 170.0, di))
			h = maxf(h, hi)
	return h

func _island_hills(x: float, z: float, di: float) -> float:
	var core := smoothstep(150.0, 700.0, di) * smoothstep(4250.0, 4800.0, x)
	if core <= 0.0:
		return 0.0
	var n := noise_hill.get_noise_2d(x * 1.3 + 500.0, z * 1.3) * 0.5 + 0.5
	return core * (14.0 + 48.0 * n * n) + 3.0 * noise_det.get_noise_2d(x * 0.4, z * 0.4) * core

func _beach_profile(dc: float) -> float:
	if dc > 140.0:
		return CITY_Y
	if dc > 0.0:
		return lerpf(-0.6, CITY_Y, pow(dc / 140.0, 1.4))
	return _seabed(-dc, -0.6)

func _rocky_profile(dc: float) -> float:
	if dc > 60.0:
		return CITY_Y
	if dc > 0.0:
		return lerpf(-1.0, CITY_Y, dc / 60.0)
	return _seabed(-dc, -1.0)

## Sandy sea floor all around the island: it rises gently towards the shore like at a real beach and
## keeps sinking slowly out to the edge of the world (about 35 m deep two kilometres out).
static func _seabed(d: float, shore_y: float) -> float:
	return shore_y - 14.0 * (1.0 - exp(-d / 260.0)) - 26.0 * (1.0 - exp(-d / 1400.0))

## 1 in the open desert, 0 in and around the town and the railway station, so those stay flat
func _desert_open(x: float, z: float) -> float:
	var r := TOWN_RECT.grow(20.0)
	var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
	var st := Rect2(-3990.0, 720.0, 260.0, 80.0)
	var sx := maxf(maxf(st.position.x - x, x - st.end.x), 0.0)
	var sz := maxf(maxf(st.position.y - z, z - st.end.y), 0.0)
	return smoothstep(0.0, 140.0, sqrt(dx * dx + dz * dz)) * smoothstep(0.0, 90.0, sqrt(sx * sx + sz * sz))

## long parallel dunes, 2-8 m high, ~130 m apart, bent by low-frequency noise
func _dunes(x: float, z: float) -> float:
	var n := noise_hill.get_noise_2d(x * 0.7 + 1000.0, z * 0.7)
	var ridge := 1.0 - absf(sin((x * 0.6 + z * 0.8) / 42.0 + n * 3.0))
	return ridge * ridge * (3.0 + 5.0 * (n * 0.5 + 0.5)) + 1.2 * noise_det.get_noise_2d(x * 0.5, z * 0.5)

## flat-topped mesas with steep, ragged sides
func _mesas(x: float, z: float) -> float:
	var h := 0.0
	for m in MESAS:
		var c: Vector2 = m[0]
		var rad: float = m[1]
		var d := Vector2(x, z).distance_to(c)
		if d > rad + 60.0:
			continue
		var rag := 14.0 * noise_det.get_noise_2d(x * 0.6, z * 0.6)
		h = maxf(h, float(m[2]) * smoothstep(rad + 30.0, rad - 5.0, d + rag) + 1.5 * noise_det.get_noise_2d(x * 2.0, z * 2.0) * smoothstep(rad + 30.0, rad, d))
	return h

# ================================================================= heightmap
func height_at(x: float, z: float) -> float:
	var fx := (x + HALF) / HM_STEP
	var fz := (z + HALF) / HM_STEP
	if fx < 0.0 or fz < 0.0 or fx >= HM_N - 1 or fz >= HM_N - 1:
		return isles.height_at(x, z)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var k := j * HM_N + i
	var h00 := height[k]
	var h10 := height[k + 1]
	var h01 := height[k + HM_N]
	var h11 := height[k + HM_N + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

## the height of the drawn and solid ground: two triangles in every square of the height map, where height_at rounds
## the square off (up to a metre of difference where a road bed meets a steep bank)
func surface_at(x: float, z: float) -> float:
	var fx := (x + HALF) / HM_STEP
	var fz := (z + HALF) / HM_STEP
	if fx < 0.0 or fz < 0.0 or fx >= HM_N - 1 or fz >= HM_N - 1:
		return isles.surface_at(x, z)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var k := j * HM_N + i
	if tx + tz <= 1.0:
		return height[k] + (height[k + 1] - height[k]) * tx + (height[k + HM_N] - height[k]) * tz
	var h11 := height[k + HM_N + 1]
	return h11 + (height[k + HM_N] - h11) * (1.0 - tx) + (height[k + 1] - h11) * (1.0 - tz)

func normal_at(x: float, z: float) -> Vector3:
	var e := 4.0
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()

func build_heightmap(cache_path: String) -> void:
	_define_highways()
	if _load_heightmap(cache_path):
		return
	_compute_corridors()
	height.resize(HM_N * HM_N)
	for j in HM_N:
		var z := -HALF + j * HM_STEP
		for i in HM_N:
			var x := -HALF + i * HM_STEP
			var h := raw_height(x, z)
			var cd := corridor_dist[j * HM_N + i]
			if cd < 90.0:
				h = lerpf(h, CITY_Y, 1.0 - smoothstep(16.0, 80.0, cd))
			height[j * HM_N + i] = h
	# tunnel: restore the mountain above the tunnel tube (canyon is covered by the tunnel mesh)
	_save_heightmap(cache_path)

func _load_heightmap(path: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	var ver := f.get_32()
	var n := f.get_32()
	if ver != VERSION or n != HM_N:
		return false
	height = f.get_buffer(HM_N * HM_N * 4).to_float32_array()
	return height.size() == HM_N * HM_N

func _save_heightmap(path: String) -> void:
	if path.is_empty():
		return
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_32(VERSION)
	f.store_32(HM_N)
	f.store_buffer(height.to_byte_array())

func _compute_corridors() -> void:
	corridor_dist.resize(HM_N * HM_N)
	corridor_dist.fill(1e6)
	var pad := 90.0
	for hw in highways:
		if hw.get("bridge_road", false):
			continue   # the island bridge: the strait under it stays sea
		var pts: PackedVector2Array = hw["pts"]
		for s in pts.size() - 1:
			var a := pts[s]
			var b := pts[s + 1]
			var i0 := int((minf(a.x, b.x) - pad + HALF) / HM_STEP)
			var i1 := int((maxf(a.x, b.x) + pad + HALF) / HM_STEP) + 1
			var j0 := int((minf(a.y, b.y) - pad + HALF) / HM_STEP)
			var j1 := int((maxf(a.y, b.y) + pad + HALF) / HM_STEP) + 1
			for j in range(maxi(j0, 0), mini(j1, HM_N)):
				for i in range(maxi(i0, 0), mini(i1, HM_N)):
					var p := Vector2(-HALF + i * HM_STEP, -HALF + j * HM_STEP)
					var d := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
					var k := j * HM_N + i
					if d < corridor_dist[k]:
						corridor_dist[k] = d

# ================================================================= highways
func _fillet(pts: Array, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(pts[0])
	for i in range(1, pts.size() - 1):
		var p: Vector2 = pts[i]
		var a: Vector2 = (pts[i - 1] - p).normalized()
		var b: Vector2 = (pts[i + 1] - p).normalized()
		var p0 := p + a * r
		var p1 := p + b * r
		for k in 7:
			var t := float(k) / 6.0
			out.append((p0.lerp(p, t)).lerp(p.lerp(p1, t), t))
	out.append(pts[pts.size() - 1])
	return out

func _define_highways() -> void:
	highways.clear()
	highways.append({"name": "Северное шоссе", "type": RT.HIGHWAY,
		"pts": _fillet([Vector2(0, -1320), Vector2(0, -2400), Vector2(-2880, -2400), Vector2(-2880, -600)], 140.0)})
	highways.append({"name": "Холмистая дорога", "type": RT.COUNTRY,
		"pts": _fillet([Vector2(0, -2220), Vector2(300, -2280), Vector2(600, -2400)], 80.0)})
	highways.append({"name": "Аэропортовое шоссе", "type": RT.AVENUE,
		"pts": _fillet([Vector2(-1440, 1440), Vector2(-1440, 1720), Vector2(-2040, 1720)], 60.0)})
	highways.append({"name": "Фермерская дорога", "type": RT.COUNTRY,
		"pts": _fillet([Vector2(-600, -1320), Vector2(-600, -1900), Vector2(-240, -2100), Vector2(0, -2100)], 90.0)})
	# the west (built after the old network)
	highways.append({"name": "Шоссе Пуэбло", "type": RT.AVENUE, "west": true,
		"pts": PackedVector2Array([Vector2(-3000, 0), Vector2(-3480, 0)])})
	highways.append({"name": "Пустынная дорога", "type": RT.COUNTRY, "west": true,
		"pts": _fillet([Vector2(-3720, -360), Vector2(-3720, -1500), Vector2(-2880, -1500)], 120.0)})
	highways.append({"name": "Дорога на автодром", "type": RT.COUNTRY, "west": true,
		"pts": PackedVector2Array([Vector2(-3720, 480), Vector2(-3720, 1336)])})
	# the east (built last): the bridge to the island, the island's ring road and the lighthouse road
	highways.append({"name": "Мост Лагуна", "type": RT.AVENUE, "east": true, "bridge_road": true,
		"pts": PackedVector2Array([Vector2(2160, 0), Vector2(3360, 0)])})
	highways.append({"name": "Кольцевая дорога Лагуны", "type": RT.COUNTRY, "east": true,
		"pts": _fillet([Vector2(4080, -600), Vector2(4350, -1500), Vector2(4750, -2150), Vector2(5350, -1880), Vector2(5850, -950),
			Vector2(5980, -120), Vector2(5850, 900), Vector2(5350, 1750), Vector2(4750, 1950), Vector2(4300, 1400), Vector2(4080, 600)], 160.0)})
	highways.append({"name": "Дорога к маяку", "type": RT.COUNTRY, "east": true,
		"pts": PackedVector2Array([Vector2(5980, -120), Vector2(6110, -120)])})

# ================================================================= road graph
func _add_node(p: Vector3) -> int:
	nodes.append(p)
	node_edges.append([])
	return nodes.size() - 1

func _grid_node(i: int, j: int) -> int:
	var key := Vector2i(i, j)
	if node_grid.has(key):
		return node_grid[key]
	var x := i * GRID
	var z := j * GRID
	var y := height_at(x, z)
	if y > CITY_Y and y < CITY_Y + 2.0:
		# a junction at the foot of the hill belongs to the level town: the street climbs behind it
		for o: Vector2 in [Vector2(-60, -60), Vector2(60, -60), Vector2(-60, 60), Vector2(60, 60)]:
			var d := district_at(x + o.x, z + o.y)
			if is_city(d) and d != D.HILLS:
				y = CITY_Y
				break
	var id := _add_node(Vector3(x, y, z))
	node_grid[key] = id
	return id

func _add_edge(a: int, b: int, type: int, extra := {}) -> int:
	for e in node_edges[a]:
		var ed: Dictionary = edges[e]
		if (ed["a"] == a and ed["b"] == b) or (ed["a"] == b and ed["b"] == a):
			return e
	var pa := nodes[a]
	var pb := nodes[b]
	var ed2 := {"a": a, "b": b, "type": type, "width": ROAD_WIDTH[type], "lanes": LANES[type], "speed": ROAD_SPEED[type],
		"len": Vector2(pa.x, pa.z).distance_to(Vector2(pb.x, pb.z)), "bridge": false, "tunnel": false, "name": ""}
	for k in extra.keys():
		ed2[k] = extra[k]
	var mid := (pa + pb) * 0.5
	if not extra.has("isle") and (district_at(mid.x, mid.z) == D.RIVER or (absf(mid.x - RIVER_X) < 58.0)):
		ed2["bridge"] = true
	if extra.get("bridge_road", false):
		ed2["bridge"] = true   # the sea bridge to the island: one deck from shore to shore
	if not extra.has("isle") and absf(mid.z - tunnel_z) < 30.0 and mid.x > tunnel_x.x and mid.x < tunnel_x.y:
		ed2["tunnel"] = true
	edges.append(ed2)
	var id := edges.size() - 1
	node_edges[a].append(id)
	node_edges[b].append(id)
	return id

func _grid_edge_ok(i0: int, j0: int, i1: int, j1: int) -> bool:
	var x0 := i0 * GRID
	var z0 := j0 * GRID
	var x1 := i1 * GRID
	var z1 := j1 * GRID
	var horiz := j0 == j1
	var d0 := district_at(x0, z0)
	var d1 := district_at(x1, z1)
	var mx := (x0 + x1) * 0.5
	var mz := (z0 + z1) * 0.5
	var dm := district_at(mx, mz)
	for d in [d0, d1]:
		if d in [D.OCEAN, D.AIRPORT, D.MOUNTAINS, D.FARMLAND, D.BEACH, D.DESERT, D.ISLAND]:
			return false
	if maxf(x0, x1) > coast_x(mz) - 130.0 and dm != D.ISLE_TOWN:
		return false
	match dm:
		D.OCEAN, D.AIRPORT, D.MOUNTAINS, D.FARMLAND, D.BEACH, D.DESERT, D.ISLAND:
			return false
		D.RIVER:
			return horiz and posmod(j0, 3) == 0 and d0 != D.RIVER and d1 != D.RIVER
		D.HILLS, D.SUBURBS:
			return horiz or posmod(i0, 2) == 0
		D.PORT:
			return (horiz and posmod(j0, 2) == 0) or (not horiz and posmod(i0, 2) == 0)
	if d0 == D.RIVER or d1 == D.RIVER:
		return false
	return true

func _grid_road_type(i0: int, j0: int, i1: int, j1: int) -> int:
	var horiz := j0 == j1
	var line := j0 if horiz else i0
	var d := district_at((i0 + i1) * GRID * 0.5, (j0 + j1) * GRID * 0.5)
	if line == 0 or posmod(line, 4) == 0:
		if d in [D.SUBURBS, D.HILLS] and line != 0:
			return RT.STREET
		return RT.AVENUE
	return RT.STREET

func build_roads() -> void:
	nodes.clear(); node_grid.clear(); node_edges.clear(); edges.clear()
	for j in range(JMIN, JMAX + 1):
		for i in range(IMIN, IMAX + 1):
			if i < IMAX and _grid_edge_ok(i, j, i + 1, j):
				_add_edge(_grid_node(i, j), _grid_node(i + 1, j), _grid_road_type(i, j, i + 1, j))
			if j < JMAX and _grid_edge_ok(i, j, i, j + 1):
				_add_edge(_grid_node(i, j), _grid_node(i, j + 1), _grid_road_type(i, j, i, j + 1))
	# highways & country roads as chains of short edges
	for hw in highways:
		if not hw.get("west", false) and not hw.get("east", false):
			_build_highway(hw)
	# the west: the town's grid and its roads come after the old network (old node/edge ids stay)
	for j in range(TOWN_J.x, TOWN_J.y + 1):
		for i in range(TOWN_I.x, TOWN_I.y + 1):
			if i < TOWN_I.y and _grid_edge_ok(i, j, i + 1, j):
				_add_edge(_grid_node(i, j), _grid_node(i + 1, j), _grid_road_type(i, j, i + 1, j), {"west": true})
			if j < TOWN_J.y and _grid_edge_ok(i, j, i, j + 1):
				_add_edge(_grid_node(i, j), _grid_node(i, j + 1), _grid_road_type(i, j, i, j + 1), {"west": true})
	for hw in highways:
		if hw.get("west", false):
			_build_highway(hw)
	# the east: the island town's grid and its roads (the bridge, the ring road) come last
	for j in range(ISLE_J.x, ISLE_J.y + 1):
		for i in range(ISLE_I.x, ISLE_I.y + 1):
			if i < ISLE_I.y and _grid_edge_ok(i, j, i + 1, j):
				_add_edge(_grid_node(i, j), _grid_node(i + 1, j), _grid_road_type(i, j, i + 1, j), {"west": true, "east": true})
			if j < ISLE_J.y and _grid_edge_ok(i, j, i, j + 1):
				_add_edge(_grid_node(i, j), _grid_node(i, j + 1), _grid_road_type(i, j, i, j + 1), {"west": true, "east": true})
	for hw in highways:
		if hw.get("east", false):
			_build_highway(hw)
	_prune_components()
	_setup_signals()
	_build_astar()

func _build_highway(hw: Dictionary) -> void:
	var pts: PackedVector2Array = hw["pts"]
	var dense := PackedVector2Array()
	for s in pts.size() - 1:
		var a := pts[s]
		var b := pts[s + 1]
		var n := maxi(1, int(ceil(a.distance_to(b) / 60.0)))
		for k in n:
			dense.append(a.lerp(b, float(k) / n))
	dense.append(pts[pts.size() - 1])
	var prev := -1
	for k in dense.size():
		var p := dense[k]
		var id := -1
		var gi := Vector2i(roundi(p.x / GRID), roundi(p.y / GRID))
		if node_grid.has(gi) and Vector2(gi.x * GRID, gi.y * GRID).distance_to(p) < 1.0:
			id = node_grid[gi]
		if id == -1 and (k == 0 or k == dense.size() - 1):
			var best_d := 70.0
			for n2 in nodes.size():
				var dd := Vector2(nodes[n2].x, nodes[n2].z).distance_to(p)
				if dd < best_d and not (node_edges[n2] as Array).is_empty():
					best_d = dd
					id = n2
		if id == -1:
			id = _add_node(Vector3(p.x, height_at(p.x, p.y), p.y))
			if k == 0 or k == dense.size() - 1:
				node_grid[gi] = id
		if prev >= 0 and prev != id:
			_add_edge(prev, id, int(hw["type"]), {"name": hw["name"], "west": hw.get("west", false) or hw.get("east", false), "east": hw.get("east", false),
				"bridge_road": hw.get("bridge_road", false)})
		prev = id

func _prune_components() -> void:
	var comp := PackedInt32Array()
	comp.resize(nodes.size())
	comp.fill(-1)
	var best := -1
	var best_size := 0
	var c := 0
	for s in nodes.size():
		if comp[s] != -1 or (node_edges[s] as Array).is_empty():
			continue
		var stack := [s]
		comp[s] = c
		var size := 0
		while not stack.is_empty():
			var n: int = stack.pop_back()
			size += 1
			for e in node_edges[n]:
				var ed: Dictionary = edges[e]
				var o: int = ed["b"] if ed["a"] == n else ed["a"]
				if comp[o] == -1:
					comp[o] = c
					stack.append(o)
		if size > best_size:
			best_size = size
			best = c
		c += 1
	# mark edges of small components as removed (keep indices stable)
	for e in edges.size():
		var ed: Dictionary = edges[e]
		if comp[ed["a"]] != best:
			ed["dead"] = true
	for n in nodes.size():
		if comp[n] != best:
			node_edges[n] = []
		else:
			var keep := []
			for e in node_edges[n]:
				if not edges[e].get("dead", false):
					keep.append(e)
			node_edges[n] = keep

func _setup_signals() -> void:
	node_signal.resize(nodes.size())
	for n in nodes.size():
		var deg: int = (node_edges[n] as Array).size()
		var sig := 0
		if deg >= 3:
			var d := district_at(nodes[n].x, nodes[n].z)
			if d in [D.DOWNTOWN, D.BUSINESS, D.MIDTOWN, D.SOUTHSIDE, D.RUSTSIDE] :
				sig = 1
			for e in node_edges[n]:
				if int(edges[e]["type"]) == RT.HIGHWAY:
					sig = 1
		node_signal[n] = sig

func _build_astar() -> void:
	astar.clear()
	for n in nodes.size():
		if not (node_edges[n] as Array).is_empty():
			astar.add_point(n, nodes[n])
	for e in edges.size():
		var ed: Dictionary = edges[e]
		if ed.get("dead", false):
			continue
		astar.connect_points(ed["a"], ed["b"], true)

func live_edge(e: int) -> bool:
	return not edges[e].get("dead", false)

func edge_other(e: int, n: int) -> int:
	var ed: Dictionary = edges[e]
	return ed["b"] if ed["a"] == n else ed["a"]

func edge_dir(e: int, from_node: int) -> Vector3:
	var ed: Dictionary = edges[e]
	var to := edge_other(e, from_node)
	var d := nodes[to] - nodes[from_node]
	d.y = 0.0
	return d.normalized()

## half-size of the intersection square at node n
func node_radius(n: int) -> float:
	var r := 0.0
	var deg: int = (node_edges[n] as Array).size()
	for e in node_edges[n]:
		r = maxf(r, float(edges[e]["width"]) * 0.5)
	if deg <= 2:
		var straight := true
		if deg == 2:
			var d0 := edge_dir(node_edges[n][0], n)
			var d1 := edge_dir(node_edges[n][1], n)
			straight = d0.dot(d1) < -0.95
		if straight:
			return 0.0
		return r * 0.6
	return r

func nearest_node(p: Vector3) -> int:
	var n := astar.get_closest_point(p)
	if n >= 0 and maxf(absf(p.x), absf(p.z)) > HALF:
		var l := Isles.land(p)
		if l != "sea" and l != Isles.land(nodes[n]):
			return -1            # (an island without roads: the nearest one lies beyond the sea)
	return n

## Returns closest point on the road network: [edge, t(0..1 from a), position]
func nearest_road_point(p: Vector3) -> Array:
	var n := nearest_node(p)
	if n < 0:
		return [-1, 0.0, p]
	var best_e := -1
	var best_t := 0.0
	var best_d := 1e12
	var best_p := nodes[n]
	for e in node_edges[n]:
		var ed: Dictionary = edges[e]
		var a := nodes[ed["a"]]
		var b := nodes[ed["b"]]
		var q := Geometry3D.get_closest_point_to_segment(p, a, b)
		var d := q.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best_e = e
			best_p = q
			var l := a.distance_to(b)
			best_t = a.distance_to(q) / maxf(l, 0.001)
	return [best_e, best_t, best_p]

func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := astar.get_closest_point(from)
	var b := astar.get_closest_point(to)
	if a < 0 or b < 0:
		return PackedVector3Array()
	if not Isles.same_land(nodes[a], nodes[b]):
		return PackedVector3Array()      # (no road goes over the sea; it searched the whole map for one)
	var ids := astar.get_id_path(a, b)
	if ids.is_empty():
		return PackedVector3Array()
	# The closest node may lie behind: if `from` is on the road between the first two nodes of the
	# path, start at the second one (no driving back to a junction and turning round there).
	# Same at the end: do not run past `to` to the far junction and come back.
	var s := 0
	var e := ids.size()
	if e >= 2:
		var rs := nearest_road_point(from)
		if int(rs[0]) >= 0 and _edge_joins(int(rs[0]), ids[0], ids[1]):
			s = 1
	if e - s >= 2:
		var re := nearest_road_point(to)
		if int(re[0]) >= 0 and _edge_joins(int(re[0]), ids[e - 1], ids[e - 2]):
			e -= 1
	var out := PackedVector3Array()
	for i in range(s, e):
		out.append(astar.get_point_position(ids[i]))
	return out

func _edge_joins(e: int, n1: int, n2: int) -> bool:
	var ed: Dictionary = edges[e]
	return (int(ed["a"]) == n1 and int(ed["b"]) == n2) or (int(ed["a"]) == n2 and int(ed["b"]) == n1)

# ================================================================= blocks & buildings
func _edge_between(i0: int, j0: int, i1: int, j1: int) -> int:
	var ka := Vector2i(i0, j0)
	var kb := Vector2i(i1, j1)
	if not node_grid.has(ka) or not node_grid.has(kb):
		return -1
	var a: int = node_grid[ka]
	var b: int = node_grid[kb]
	for e in node_edges[a]:
		if edge_other(e, a) == b:
			return e
	return -1

func cell_rng(c: Vector2i, salt := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(c.x, c.y, salt + 99))
	return r

## roads that run along a grid line without joining its junctions (a highway or a country road coming into
## town through junctions of its own in between): Vector3i(0, line i, row j) for x = i*GRID, Vector3i(1, line j,
## column i) for z = j*GRID -> edge. The blocks beside them keep clear of them (their lawns, lots and trees lay
## over the asphalt).
var _side_roads := {}

func _index_side_roads() -> void:
	_side_roads.clear()
	for e in edges.size():
		var ed: Dictionary = edges[e]
		if not live_edge(e) or ed["bridge"] or ed["tunnel"]:
			continue
		var a: Vector3 = nodes[ed["a"]]
		var b: Vector3 = nodes[ed["b"]]
		for ax in 2:
			var c0 := a.x if ax == 0 else a.z     # the coordinate that must sit on a grid line
			var c1 := b.x if ax == 0 else b.z
			if absf(c0 - c1) > 0.5 or absf(c0 - roundf(c0 / GRID) * GRID) > 0.5:
				continue
			var li := roundi(c0 / GRID)
			var lo := minf(a.z, b.z) if ax == 0 else minf(a.x, b.x)
			var hi := maxf(a.z, b.z) if ax == 0 else maxf(a.x, b.x)
			for k in range(floori(lo / GRID), floori(hi / GRID) + 1):
				if minf(hi, (k + 1) * GRID) - maxf(lo, k * GRID) < 4.0:
					continue
				var key := Vector3i(ax, li, k)
				if not _side_roads.has(key) or float(ed["width"]) > float(edges[int(_side_roads[key])]["width"]):
					_side_roads[key] = e

func build_blocks() -> void:
	cells.clear(); buildings.clear(); parks.clear()
	_index_side_roads()
	for j in range(JMIN, JMAX):
		for i in range(IMIN, IMAX):
			_make_cell(i, j)
	_place_landmarks()
	for c in cells.keys():
		var cell: Dictionary = cells[c]
		if cell["kind"] == "block":
			_fill_block(cell)
	# the west: the town's blocks, its shops and landmarks come last (the old city keeps its random draws)
	var town := []
	for j in range(TOWN_J.x, TOWN_J.y):
		for i in range(TOWN_I.x, TOWN_I.y):
			var tc := _make_cell(i, j)
			if not tc.is_empty():
				town.append(tc)
	_place_town()
	for tc in town:
		if tc["kind"] == "block":
			_fill_block(tc)
	# the east: the island town's blocks and landmarks
	var isle := []
	for j in range(ISLE_J.x, ISLE_J.y):
		for i in range(ISLE_I.x, ISLE_I.y):
			var ic := _make_cell(i, j)
			if not ic.is_empty():
				isle.append(ic)
	_place_island()
	for ic in isle:
		if ic["kind"] == "block":
			_fill_block(ic)

func _make_cell(i: int, j: int) -> Dictionary:
	var c := Vector2i(i, j)
	var x0 := i * GRID
	var z0 := j * GRID
	var cx := x0 + GRID * 0.5
	var cz := z0 + GRID * 0.5
	var d := district_at(cx, cz)
	if not is_city(d):
		return {}
	# road on each side: N (z0), S (z0+G), W (x0), E (x0+G)
	var eN := _edge_between(i, j, i + 1, j)
	var eS := _edge_between(i, j + 1, i + 1, j + 1)
	var eW := _edge_between(i, j, i, j + 1)
	var eE := _edge_between(i + 1, j, i + 1, j + 1)
	var road_count := int(eN >= 0) + int(eS >= 0) + int(eW >= 0) + int(eE >= 0)
	if road_count == 0:
		return {}
	var hw := func(e: int) -> float: return float(edges[e]["width"]) * 0.5 if e >= 0 else 0.0
	# a road along a side that does not join the block's corners counts as well (see _side_roads)
	var sN := eN if eN >= 0 else int(_side_roads.get(Vector3i(1, j, i), -1))
	var sS := eS if eS >= 0 else int(_side_roads.get(Vector3i(1, j + 1, i), -1))
	var sW := eW if eW >= 0 else int(_side_roads.get(Vector3i(0, i, j), -1))
	var sE := eE if eE >= 0 else int(_side_roads.get(Vector3i(0, i + 1, j), -1))
	var slab := Rect2(x0 + hw.call(sW), z0 + hw.call(sN), GRID - hw.call(sW) - hw.call(sE), GRID - hw.call(sN) - hw.call(sS))
	var sw := 2.5 if d in [D.SUBURBS, D.HILLS, D.PORT] else 4.0
	var build := Rect2(slab.position.x + (sw if sW >= 0 else 0.0), slab.position.y + (sw if sN >= 0 else 0.0), 0, 0)
	build.size.x = slab.end.x - (sw if sE >= 0 else 0.0) - build.position.x
	build.size.y = slab.end.y - (sw if sS >= 0 else 0.0) - build.position.y
	var hills := d == D.HILLS
	var cell := {"key": c, "district": d, "slab": slab, "build": build, "roads": [eN, eS, eW, eE], "kind": "block",
		"y": height_at(cx, cz), "sloped": hills, "sidewalk": sw}
	cells[c] = cell
	return cell

func _add_building(cell: Dictionary, rect: Rect2, h: float, style: int, extra := {}) -> Dictionary:
	var cx := rect.get_center().x
	var cz := rect.get_center().y
	var y0 := float(cell["y"])
	if cell["sloped"]:
		y0 = minf(minf(height_at(rect.position.x, rect.position.y), height_at(rect.end.x, rect.end.y)),
			minf(height_at(rect.position.x, rect.end.y), height_at(rect.end.x, rect.position.y)))
	var r := cell_rng(cell["key"], buildings.size())
	var b := {"rect": rect, "y0": y0 + 0.15, "h": h, "style": style, "seed": r.randf(), "district": cell["district"],
		"tiers": [], "roof": "flat", "color": Color.WHITE, "poi": "", "cell": cell["key"]}
	for k in extra.keys():
		b[k] = extra[k]
	buildings.append(b)
	return b

func _palette(d: int, r: RandomNumberGenerator) -> Color:
	if d >= D.ISLE_AURORA:
		return IsleTowns.palette(d, r)
	match d:
		D.DOWNTOWN, D.BUSINESS:
			return [Color(0.55, 0.62, 0.70), Color(0.40, 0.48, 0.58), Color(0.62, 0.66, 0.68), Color(0.30, 0.38, 0.45), Color(0.70, 0.68, 0.62)][r.randi() % 5]
		D.RUSTSIDE:
			return [Color(0.55, 0.32, 0.25), Color(0.48, 0.36, 0.30), Color(0.62, 0.50, 0.40), Color(0.45, 0.42, 0.40), Color(0.58, 0.28, 0.22)][r.randi() % 5]
		D.SUBURBS, D.HILLS:
			return [Color(0.95, 0.93, 0.86), Color(0.92, 0.85, 0.72), Color(0.82, 0.88, 0.90), Color(0.96, 0.80, 0.70), Color(0.88, 0.92, 0.82), Color(0.98, 0.97, 0.95)][r.randi() % 6]
		D.PORT:
			return [Color(0.55, 0.57, 0.6), Color(0.45, 0.5, 0.48), Color(0.6, 0.5, 0.42)][r.randi() % 3]
		D.ISLE_TOWN:
			return [Color(0.98, 0.86, 0.86), Color(0.70, 0.90, 0.88), Color(0.98, 0.95, 0.80), Color(0.95, 0.97, 0.98),
				Color(0.85, 0.92, 0.98), Color(1.0, 0.80, 0.65)][r.randi() % 6]
		D.TOWN:
			return [Color(0.86, 0.72, 0.55), Color(0.80, 0.62, 0.45), Color(0.92, 0.84, 0.70), Color(0.75, 0.55, 0.42),
				Color(0.95, 0.90, 0.80), Color(0.70, 0.78, 0.74)][r.randi() % 6]
	return [Color(0.86, 0.80, 0.70), Color(0.95, 0.78, 0.62), Color(0.80, 0.86, 0.88), Color(0.98, 0.92, 0.80), Color(0.90, 0.70, 0.62), Color(0.75, 0.80, 0.70)][r.randi() % 6]

func _split_rect(rect: Rect2, n: int, along_x: bool) -> Array:
	var out := []
	for k in n:
		if along_x:
			var w := rect.size.x / n
			out.append(Rect2(rect.position.x + k * w, rect.position.y, w, rect.size.y))
		else:
			var hgt := rect.size.y / n
			out.append(Rect2(rect.position.x, rect.position.y + k * hgt, rect.size.x, hgt))
	return out

func _fill_block(cell: Dictionary) -> void:
	var d: int = cell["district"]
	var r := cell_rng(cell["key"])
	var b: Rect2 = cell["build"]
	if b.size.x < 12.0 or b.size.y < 12.0:
		return
	var key: Vector2i = cell["key"]
	var dist_center := Vector2(b.get_center()).length()
	if d >= D.ISLE_AURORA:
		IsleTowns.fill(self, cell, r)
		return
	match d:
		D.DOWNTOWN, D.BUSINESS:
			var tall := clampf(1.0 - dist_center / 1500.0, 0.25, 1.0)
			var n := 1 if r.randf() < 0.45 else (2 if r.randf() < 0.6 else 4)
			var parts := [b] if n == 1 else (_split_rect(b, 2, r.randf() < 0.5) if n == 2 else _quarter(b))
			for p in parts:
				var pr := (p as Rect2).grow(-r.randf_range(1.0, 5.0))
				var h := r.randf_range(35.0, 80.0) + tall * tall * r.randf_range(40.0, 190.0)
				if d == D.BUSINESS:
					h *= 0.75
				var style := BS.GLASS if r.randf() < 0.55 else BS.OFFICE
				var bd := _add_building(cell, pr, h, style, {"color": _palette(d, r)})
				# setback tiers
				if h > 70.0 and r.randf() < 0.7:
					var t1 := pr.grow(-pr.size.x * r.randf_range(0.1, 0.2))
					bd["tiers"] = [[t1, h * r.randf_range(0.15, 0.3)]]
					if h > 140.0 and r.randf() < 0.6:
						bd["tiers"].append([t1.grow(-t1.size.x * 0.15), h * r.randf_range(0.08, 0.15)])
				if r.randf() < 0.35:
					bd["podium"] = r.randf_range(6.0, 14.0)
				if h > 120.0 and r.randf() < 0.3:
					bd["helipad"] = true
				if r.randf() < 0.5:
					bd["antenna"] = r.randf_range(8.0, 30.0)
		D.MIDTOWN, D.SOUTHSIDE:
			_fill_perimeter(cell, r, d)
		D.RUSTSIDE:
			if absf(b.get_center().x - (RIVER_X - 60.0)) < 90.0 and r.randf() < 0.5:
				_add_building(cell, b.grow(-4.0), r.randf_range(9.0, 14.0), BS.WAREHOUSE, {"color": _palette(D.PORT, r)})
			else:
				_fill_perimeter(cell, r, d)
		D.SUBURBS:
			_fill_houses(cell, r, 18.0, Vector2(10, 13), false)
		D.HILLS:
			_fill_houses(cell, r, 38.0, Vector2(20, 26), true)
		D.TOWN, D.ISLE_TOWN:
			_fill_perimeter(cell, r, d)
		D.PORT:
			if r.randf() < 0.45:
				_add_building(cell, b.grow(-6.0), r.randf_range(10.0, 16.0), BS.WAREHOUSE, {"color": _palette(D.PORT, r)})
			else:
				cell["kind"] = "containers"
				specials.append({"type": "containers", "rect": b.grow(-4.0), "y": cell["y"], "seed": r.randi()})

func _quarter(b: Rect2) -> Array:
	var hx := b.size.x * 0.5
	var hz := b.size.y * 0.5
	return [Rect2(b.position, Vector2(hx, hz)), Rect2(b.position + Vector2(hx, 0), Vector2(hx, hz)),
		Rect2(b.position + Vector2(0, hz), Vector2(hx, hz)), Rect2(b.position + Vector2(hx, hz), Vector2(hx, hz))]

## Buildings along the block perimeter facing streets, courtyard in the middle.
func _fill_perimeter(cell: Dictionary, r: RandomNumberGenerator, d: int) -> void:
	var b: Rect2 = cell["build"]
	var depth := r.randf_range(14.0, 22.0)
	var roads: Array = cell["roads"]
	var sides := []  # [rect, facing dir]
	if roads[0] >= 0: sides.append([Rect2(b.position.x, b.position.y, b.size.x, depth), Vector2(0, -1)])
	if roads[1] >= 0: sides.append([Rect2(b.position.x, b.end.y - depth, b.size.x, depth), Vector2(0, 1)])
	if roads[2] >= 0: sides.append([Rect2(b.position.x, b.position.y + depth, depth, maxf(b.size.y - depth * 2.0, 0.0)), Vector2(-1, 0)])
	if roads[3] >= 0: sides.append([Rect2(b.end.x - depth, b.position.y + depth, depth, maxf(b.size.y - depth * 2.0, 0.0)), Vector2(1, 0)])
	for s in sides:
		var rect: Rect2 = s[0]
		var face: Vector2 = s[1]
		var along_x := absf(face.y) > 0.5
		var length := rect.size.x if along_x else rect.size.y
		if length < 10.0:
			continue
		var pos := 0.0
		while pos < length - 8.0:
			var w := minf(r.randf_range(14.0, 30.0), length - pos)
			if length - pos - w < 9.0:
				w = length - pos
			var sub: Rect2
			if along_x:
				sub = Rect2(rect.position.x + pos, rect.position.y, w, rect.size.y)
			else:
				sub = Rect2(rect.position.x, rect.position.y + pos, rect.size.x, w)
			pos += w
			if r.randf() < 0.08:
				continue
			var floors := r.randi_range(2, 6) if d != D.SOUTHSIDE else r.randi_range(3, 9)
			if d == D.MIDTOWN and r.randf() < 0.15:
				floors = r.randi_range(10, 22)
			var style := BS.SHOP if r.randf() < 0.6 else BS.APARTMENT
			if d == D.RUSTSIDE and r.randf() < 0.6:
				style = BS.BRICK
			if d == D.TOWN:
				# a low adobe-coloured desert town
				floors = r.randi_range(1, 3)
				style = BS.SHOP if r.randf() < 0.55 else BS.PLAIN
			elif d == D.ISLE_TOWN:
				# a pastel resort town: shops and apartments, a few hotel towers
				floors = r.randi_range(2, 5) if r.randf() < 0.85 else r.randi_range(8, 14)
				style = BS.SHOP if r.randf() < 0.5 else BS.APARTMENT
			elif d >= D.ISLE_AURORA:
				var st := IsleTowns.street(d, r)
				floors = st[0]
				style = st[1]
			var bd := _add_building(cell, sub.grow(-0.4), floors * 3.3 + 1.0, style, {"color": _palette(d, r), "face": face})
			if r.randf() < 0.3:
				bd["roof_items"] = true

func _fill_houses(cell: Dictionary, r: RandomNumberGenerator, lot_w: float, size: Vector2, mansion: bool) -> void:
	var b: Rect2 = cell["build"]
	var roads: Array = cell["roads"]
	# houses face north/south streets
	for row in [0, 1]:
		var face := Vector2(0, -1) if row == 0 else Vector2(0, 1)
		if roads[row] < 0:
			continue
		var n := maxi(1, int(b.size.x / lot_w))
		var lw := b.size.x / n
		for k in n:
			var lot := Rect2(b.position.x + k * lw, b.position.y if row == 0 else b.position.y + b.size.y * 0.5, lw, b.size.y * 0.5)
			var hw := minf(size.x * r.randf_range(0.85, 1.15), lw - 4.0)
			var hd := minf(size.y * r.randf_range(0.85, 1.15), lot.size.y - 10.0)
			if hw < 6.0 or hd < 6.0:
				continue
			var setback := r.randf_range(6.0, 9.0) if not mansion else r.randf_range(9.0, 14.0)
			var hz := lot.position.y + setback if row == 0 else lot.end.y - setback - hd
			var hx := lot.position.x + (lw - hw) * 0.5 + r.randf_range(-1.5, 1.5)
			var floors := 1 if r.randf() < 0.5 else 2
			if mansion:
				floors = 2 if r.randf() < 0.7 else 3
			var bd := _add_building(cell, Rect2(hx, hz, hw, hd), floors * 3.2 + 0.5, BS.HOUSE,
				{"color": _palette(cell["district"], r), "roof": "gable" if (not mansion or r.randf() < 0.3) else "flat", "face": face, "lot": lot})
			if mansion:
				bd["pool"] = r.randf() < 0.75
				bd["wing"] = r.randf() < 0.6

# ================================================================= landmarks & POIs
func _find_cell(pred: Callable, r: RandomNumberGenerator) -> Dictionary:
	var keys := cells.keys()
	keys.sort()
	var cands := []
	for k in keys:
		var cell: Dictionary = cells[k]
		if cell["kind"] == "block" and pred.call(cell):
			cands.append(cell)
	if cands.is_empty():
		return {}
	return cands[r.randi() % cands.size()]

func _street_side(cell: Dictionary) -> Vector2:
	var roads: Array = cell["roads"]
	var order := [[0, Vector2(0, -1)], [3, Vector2(1, 0)], [1, Vector2(0, 1)], [2, Vector2(-1, 0)]]
	var best := Vector2(0, -1)
	var best_w := -1.0
	for o in order:
		var e: int = roads[o[0]]
		if e >= 0 and float(edges[e]["width"]) > best_w:
			best_w = float(edges[e]["width"])
			best = o[1]
	return best

func add_poi(id: String, type: String, name: String, pos: Vector3, yaw: float, extra := {}) -> Dictionary:
	var p := {"id": id, "type": type, "name": name, "pos": pos, "yaw": yaw}
	for k in extra.keys():
		p[k] = extra[k]
	pois.append(p)
	poi_by_id[id] = p
	return p

## Special building with a door POI on its street side.
func _poi_building(cell: Dictionary, id: String, type: String, name: String, h: float, style: int, color: Color, extra := {}) -> Dictionary:
	cell["kind"] = "special"
	var b: Rect2 = cell["build"]
	var face := _street_side(cell)
	var rect := b.grow(-3.0)
	var depth := minf(rect.size.y if absf(face.y) > 0.5 else rect.size.x, float(extra.get("depth", 40.0)))
	if absf(face.y) > 0.5:
		var w := minf(rect.size.x, float(extra.get("width", 50.0)))
		var x0 := rect.get_center().x - w * 0.5
		rect = Rect2(x0, rect.position.y if face.y < 0 else rect.end.y - depth, w, depth)
	else:
		var w2 := minf(rect.size.y, float(extra.get("width", 50.0)))
		var z0 := rect.get_center().y - w2 * 0.5
		rect = Rect2(rect.position.x if face.x < 0 else rect.end.x - depth, z0, depth, w2)
	var bd := _add_building(cell, rect, h, style, {"color": color, "poi": id, "face": face, "sign": name})
	var c := rect.get_center()
	var door := Vector2(c.x + face.x * rect.size.x * 0.5, c.y + face.y * rect.size.y * 0.5) + face * 1.2
	var yaw := atan2(face.x, face.y)
	var p := add_poi(id, type, name, Vector3(door.x, float(bd["y0"]), door.y), yaw, extra)
	p["building"] = buildings.size() - 1
	p["lot"] = b
	p["face"] = face
	# fill the rest of the block with smaller buildings / parking
	return p

## door of the kiosk at the back of a gas station (matches Landmarks._gas), facing the pumps
static func gas_shop_door(r: Rect2, f: Vector2, y: float) -> Vector3:
	var c := r.get_center()
	var kc := c - f * (r.size.y * 0.35 if absf(f.y) > 0.5 else r.size.x * 0.35)
	var d := Vector2(kc.x, kc.y + signf(f.y) * 7.2) if absf(f.y) > 0.5 else Vector2(kc.x + signf(f.x) * 10.2, kc.y)
	return Vector3(d.x, y, d.y)

func _place_landmarks() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var in_d := func(ds: Array) -> Callable:
		return func(cell: Dictionary) -> bool: return int(cell["district"]) in ds
	# Kane Tower: tallest building, downtown core
	var kc: Dictionary = cells.get(Vector2i(0, -1), {})
	if not kc.is_empty():
		kc["kind"] = "special"
		var kb: Rect2 = (kc["build"] as Rect2).grow(-8.0)
		var bd := _add_building(kc, kb, 310.0, BS.GLASS, {"color": Color(0.25, 0.32, 0.42), "poi": "kane_tower", "helipad": true,
			"tiers": [[kb.grow(-9.0), 50.0], [kb.grow(-18.0), 30.0]], "sign": "KANE", "podium": 14.0})
		var face := Vector2(0, 1)
		var door := kb.get_center() + Vector2(0, kb.size.y * 0.5 + 1.5)
		add_poi("kane_tower", "tower", "Башня Кейна", Vector3(door.x, float(bd["y0"]), door.y), 0.0, {"building": buildings.size() - 1,
			"roof": Vector3(kb.get_center().x, float(bd["y0"]) + 310.3, kb.get_center().y)})
	# City hall plaza / central park
	for pk in [Vector2i(-2, 1), Vector2i(-1, 1), Vector2i(-2, 2), Vector2i(-1, 2), Vector2i(8, -4), Vector2i(-4, 7), Vector2i(-14, 3), Vector2i(10, 9)]:
		if cells.has(pk):
			var cell: Dictionary = cells[pk]
			cell["kind"] = "park"
			parks.append(cell["slab"])
	var defs := [
		# id, type, name, districts, height, style, color, count, extra
		["police_downtown", "police", "Полицейский участок", [D.DOWNTOWN], 22.0, BS.OFFICE, Color(0.75, 0.78, 0.85), {}],
		["police_rustside", "police", "Полиция Ржавого квартала", [D.RUSTSIDE], 14.0, BS.BRICK, Color(0.6, 0.5, 0.45), {}],
		["police_hills", "police", "Полиция Эльдорадо", [D.MIDTOWN], 16.0, BS.OFFICE, Color(0.85, 0.85, 0.8), {}],
		["hospital_central", "hospital", "Центральная больница", [D.SOUTHSIDE], 36.0, BS.OFFICE, Color(0.92, 0.94, 0.95), {"width": 80.0, "depth": 50.0}],
		["hospital_west", "hospital", "Больница Палм-Вэлли", [D.RUSTSIDE], 24.0, BS.OFFICE, Color(0.9, 0.92, 0.9), {"width": 70.0}],
		["mall_mirado", "mall", "ТЦ «Мирадо Плаза»", [D.MIDTOWN], 18.0, BS.SHOP, Color(0.9, 0.86, 0.8), {"width": 90.0, "depth": 70.0}],
		["mall_south", "mall", "ТЦ «Южный»", [D.SOUTHSIDE], 14.0, BS.SHOP, Color(0.85, 0.8, 0.75), {"width": 80.0, "depth": 60.0}],
		["hotel_grand", "hotel", "Гранд-отель «Корал»", [D.MIDTOWN], 80.0, BS.GLASS, Color(0.8, 0.75, 0.65), {"width": 50.0, "depth": 30.0}],
		["hotel_downtown", "hotel", "Отель «Метрополь»", [D.DOWNTOWN], 95.0, BS.OFFICE, Color(0.7, 0.65, 0.6), {"width": 40.0, "depth": 35.0}],
		["bank", "bank", "Банк «Сан-Мирадо Траст»", [D.BUSINESS], 60.0, BS.OFFICE, Color(0.85, 0.82, 0.75), {"width": 50.0}],
		["dealer_midtown", "dealer", "Автосалон «Премиум Моторс»", [D.MIDTOWN], 9.0, BS.SHOP, Color(0.9, 0.9, 0.92), {"width": 70.0, "depth": 30.0}],
		["dealer_rust", "dealer", "Подержанные авто «У Сэла»", [D.RUSTSIDE], 7.0, BS.SHOP, Color(0.8, 0.7, 0.5), {"width": 50.0, "depth": 20.0}],
		["autoshop_castillo", "autoshop", "Кастильо Кастомс", [D.RUSTSIDE], 8.0, BS.WAREHOUSE, Color(0.55, 0.45, 0.35), {"width": 40.0, "depth": 25.0}],
		["autoshop_midtown", "autoshop", "Тюнинг «Неон Гараж»", [D.MIDTOWN, D.SOUTHSIDE], 8.0, BS.WAREHOUSE, Color(0.4, 0.42, 0.5), {"width": 40.0, "depth": 25.0}],
		["autoshop_hills", "autoshop", "Мастерская «Хиллз»", [D.SUBURBS], 7.0, BS.WAREHOUSE, Color(0.6, 0.6, 0.55), {"width": 36.0, "depth": 22.0}],
		["clothes_downtown", "clothes", "Бутик «Велвет»", [D.DOWNTOWN], 10.0, BS.SHOP, Color(0.95, 0.9, 0.9), {"width": 30.0, "depth": 20.0}],
		["clothes_midtown", "clothes", "Магазин одежды «Бинко»", [D.MIDTOWN], 8.0, BS.SHOP, Color(0.85, 0.9, 0.95), {"width": 30.0, "depth": 20.0}],
		["clothes_rust", "clothes", "Секонд-хенд «Рваный»", [D.RUSTSIDE], 7.0, BS.SHOP, Color(0.7, 0.6, 0.6), {"width": 26.0, "depth": 18.0}],
		["guns_south", "guns", "Оружейный «Ствол и Ко»", [D.SOUTHSIDE], 8.0, BS.SHOP, Color(0.6, 0.6, 0.55), {"width": 26.0, "depth": 18.0}],
		["guns_rust", "guns", "Оружейная лавка", [D.RUSTSIDE], 7.0, BS.BRICK, Color(0.5, 0.4, 0.35), {"width": 26.0, "depth": 18.0}],
		["bar_neon", "club", "Ночной клуб «Неон»", [D.MIDTOWN], 12.0, BS.SHOP, Color(0.3, 0.25, 0.35), {"width": 40.0, "depth": 30.0, "price": 180000, "income": 2500}],
		["bar_rust", "bar", "Бар «Ржавый якорь»", [D.RUSTSIDE], 8.0, BS.BRICK, Color(0.45, 0.3, 0.25), {"width": 26.0, "depth": 20.0}],
		["carwash", "carwash", "Автомойка «Блеск»", [D.SOUTHSIDE, D.MIDTOWN], 6.0, BS.PLAIN, Color(0.4, 0.6, 0.85), {"width": 34.0, "depth": 20.0, "price": 60000, "income": 900}],
		["taxi_company", "taxi_co", "Таксопарк «Жёлтый»", [D.RUSTSIDE, D.SOUTHSIDE], 9.0, BS.WAREHOUSE, Color(0.9, 0.75, 0.2), {"width": 40.0, "depth": 25.0, "price": 120000, "income": 1600}],
		["apt_downtown", "property", "Пентхаус «Скайлайн»", [D.DOWNTOWN], 140.0, BS.GLASS, Color(0.5, 0.55, 0.6), {"width": 34.0, "depth": 34.0, "price": 450000, "garage": 4}],
		["condo_beach", "property", "Апартаменты у моря", [D.MIDTOWN], 40.0, BS.APARTMENT, Color(0.95, 0.9, 0.82), {"width": 34.0, "depth": 24.0, "price": 220000, "garage": 2, "east": true}],
		["safehouse_rustside", "property", "Квартира над мастерской", [D.RUSTSIDE], 12.0, BS.BRICK, Color(0.6, 0.42, 0.32), {"width": 22.0, "depth": 16.0, "price": 0, "garage": 2}],
	]
	for dd in defs:
		var dists: Array = dd[3]
		var extra: Dictionary = dd[7]
		var pred := in_d.call(dists)
		if extra.get("east", false):
			pred = func(cell: Dictionary) -> bool: return int(cell["district"]) in dists and (cell["build"] as Rect2).position.x > 1700.0
		var cell := _find_cell(pred, r)
		if cell.is_empty():
			continue
		_poi_building(cell, dd[0], dd[1], dd[2], dd[4], dd[5], dd[6], extra)
	# small shops / restaurants as storefront POIs inside regular blocks (doors placed later)
	var shop_defs := [
		["food", "Бургерная «Бургер Шот»"], ["food", "Пиццерия «Нонна»"], ["food", "Кафе «Пальма»"], ["food", "Суши-бар «Волна»"],
		["food", "Тако «Эль Соль»"], ["food", "Закусочная «66»"], ["store", "Маркет 24/7"], ["store", "Маркет 24/7"],
		["store", "Магазин «Всё рядом»"], ["store", "Маркет 24/7"], ["food", "Кофейня «Бобы»"], ["store", "Маркет «Холмы»"],
	]
	var sidx := 0
	for sd in shop_defs:
		var dists2 := [D.MIDTOWN, D.SOUTHSIDE, D.RUSTSIDE, D.DOWNTOWN]
		var cell2 := _find_cell(func(cell: Dictionary) -> bool: return int(cell["district"]) in dists2, r)
		if cell2.is_empty():
			continue
		_poi_building(cell2, "%s_%d" % [sd[0], sidx], sd[0], sd[1], r.randf_range(7.0, 11.0), BS.SHOP, _palette(cell2["district"], r),
			{"width": 24.0, "depth": 16.0})
		sidx += 1
	# gas stations & parking lots replace whole blocks next to avenues
	for g in 7:
		var cell3 := _find_cell(func(cell: Dictionary) -> bool:
			var rs: Array = cell["roads"]
			var big := false
			for e in rs:
				if e >= 0 and int(edges[e]["type"]) >= RT.AVENUE:
					big = true
			return big and int(cell["district"]) in [D.MIDTOWN, D.SOUTHSIDE, D.RUSTSIDE, D.SUBURBS, D.BUSINESS], r)
		if cell3.is_empty():
			continue
		cell3["kind"] = "gas"
		var face := _street_side(cell3)
		var b3: Rect2 = cell3["build"]
		specials.append({"type": "gas", "rect": b3, "y": cell3["y"], "face": face})
		var c3 := b3.get_center()
		add_poi("gas_%d" % g, "gas", "Заправка «Петро»", Vector3(c3.x, float(cell3["y"]) + 0.15, c3.y), atan2(face.x, face.y),
			{"rect": b3, "face": face, "shop": gas_shop_door(b3, face, float(cell3["y"]) + 0.15)})
	for p in 6:
		var cell4 := _find_cell(in_d.call([D.DOWNTOWN, D.MIDTOWN, D.BUSINESS, D.SOUTHSIDE]), r)
		if cell4.is_empty():
			continue
		cell4["kind"] = "parking"
		var b4: Rect2 = cell4["build"]
		specials.append({"type": "parking", "rect": b4, "y": cell4["y"]})
		var c4 := b4.get_center()
		add_poi("parking_%d" % p, "parking", "Парковка", Vector3(c4.x, float(cell4["y"]) + 0.15, c4.y), 0.0, {"rect": b4})
	# service district (hospital, police, gas, shops, transit, tow yard, depot…) around Castillo Customs
	_build_service_hub()
	# houses for sale in suburbs & hills (picked among house buildings later)
	_define_outdoor_landmarks()

# ================================================================= the west: town of Пуэбло-Секо
func _place_town() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9191
	var in_town := func(cell: Dictionary) -> bool: return int(cell["district"]) == D.TOWN
	# gas station on the main avenue
	var gc := _find_cell(func(cell: Dictionary) -> bool:
		var big := false
		for e in cell["roads"]:
			if e >= 0 and int(edges[e]["type"]) >= RT.AVENUE:
				big = true
		return big and int(cell["district"]) == D.TOWN, r)
	if not gc.is_empty():
		gc["kind"] = "gas"
		var face := _street_side(gc)
		var gb: Rect2 = gc["build"]
		specials.append({"type": "gas", "rect": gb, "y": gc["y"], "face": face})
		var c3 := gb.get_center()
		add_poi("gas_west", "gas", "Заправка «Петро» (Пуэбло-Секо)", Vector3(c3.x, float(gc["y"]) + 0.15, c3.y), atan2(face.x, face.y),
			{"rect": gb, "face": face, "shop": gas_shop_door(gb, face, float(gc["y"]) + 0.15)})
	var defs := [
		["guns_west", "guns", "Оружейная «Дикий Запад»", 8.0, BS.PLAIN, Color(0.62, 0.45, 0.32), {"width": 26.0, "depth": 18.0}],
		["food_west", "food", "Закусочная «Кактус»", 6.0, BS.SHOP, Color(0.9, 0.78, 0.55), {"width": 24.0, "depth": 16.0}],
		["store_west", "store", "Маркет «Оазис»", 6.0, BS.SHOP, Color(0.85, 0.88, 0.8), {"width": 24.0, "depth": 16.0}],
		["bar_west", "bar", "Салун «Мираж»", 8.0, BS.PLAIN, Color(0.55, 0.38, 0.26), {"width": 26.0, "depth": 20.0}],
		["motel_west", "property", "Мотель «Пыльная звезда»", 7.0, BS.PLAIN, Color(0.92, 0.72, 0.5), {"width": 40.0, "depth": 18.0, "price": 85000, "garage": 2}],
		["clothes_west", "clothes", "Ковбойская лавка «Шпора»", 7.0, BS.SHOP, Color(0.75, 0.55, 0.4), {"width": 24.0, "depth": 16.0}],
	]
	for dd in defs:
		var cell := _find_cell(in_town, r)
		if cell.is_empty():
			continue
		_poi_building(cell, dd[0], dd[1], dd[2], dd[3], dd[4], dd[5], dd[6])
	add_poi("desert_town", "landmark", "Пуэбло-Секо", Vector3(TOWN_RECT.get_center().x, CITY_Y, TOWN_RECT.get_center().y), 0.0)

# ================================================================= the east: island «Лагуна»
func _place_island() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5151
	var in_isle := func(cell: Dictionary) -> bool: return int(cell["district"]) == D.ISLE_TOWN
	var gc := _find_cell(func(cell: Dictionary) -> bool:
		var big := false
		for e in cell["roads"]:
			if e >= 0 and int(edges[e]["type"]) >= RT.AVENUE:
				big = true
		return big and int(cell["district"]) == D.ISLE_TOWN, r)
	if not gc.is_empty():
		gc["kind"] = "gas"
		var face := _street_side(gc)
		var gb: Rect2 = gc["build"]
		specials.append({"type": "gas", "rect": gb, "y": gc["y"], "face": face})
		var c3 := gb.get_center()
		add_poi("gas_island", "gas", "Заправка «Петро» (Лагуна)", Vector3(c3.x, float(gc["y"]) + 0.15, c3.y), atan2(face.x, face.y),
			{"rect": gb, "face": face, "shop": gas_shop_door(gb, face, float(gc["y"]) + 0.15)})
	var defs := [
		["hotel_lagoon", "hotel", "Отель «Лагуна Палас»", 46.0, BS.GLASS, Color(0.92, 0.96, 0.98), {"width": 44.0, "depth": 28.0}],
		["club_surf", "club", "Клуб «Прибой»", 10.0, BS.SHOP, Color(0.2, 0.6, 0.7), {"width": 36.0, "depth": 26.0, "price": 210000, "income": 2900}],
		["food_island", "food", "Кафе «Кокос»", 6.0, BS.SHOP, Color(0.98, 0.9, 0.7), {"width": 24.0, "depth": 16.0}],
		["store_island", "store", "Маркет «Риф»", 6.0, BS.SHOP, Color(0.8, 0.95, 0.9), {"width": 24.0, "depth": 16.0}],
		["clothes_island", "clothes", "Пляжная лавка «Бриз»", 7.0, BS.SHOP, Color(0.98, 0.8, 0.85), {"width": 24.0, "depth": 16.0}],
		["guns_island", "guns", "Оружейная «Гарпун»", 7.0, BS.PLAIN, Color(0.55, 0.6, 0.65), {"width": 26.0, "depth": 18.0}],
		["villa_island", "property", "Вилла «Лагуна»", 9.0, BS.APARTMENT, Color(0.98, 0.98, 0.95), {"width": 30.0, "depth": 22.0, "price": 650000, "garage": 2}],
	]
	for dd in defs:
		var cell := _find_cell(in_isle, r)
		if cell.is_empty():
			continue
		_poi_building(cell, dd[0], dd[1], dd[2], dd[3], dd[4], dd[5], dd[6])
	add_poi("island_town", "landmark", "Лагуна-Бэй", Vector3(ISLE_TOWN_RECT.get_center().x, CITY_Y, ISLE_TOWN_RECT.get_center().y), 0.0)
	specials.append({"type": "lighthouse", "pos": Vector3(LIGHTHOUSE.x, height_at(LIGHTHOUSE.x, LIGHTHOUSE.y), LIGHTHOUSE.y)})
	add_poi("lighthouse", "landmark", "Маяк Лагуны", Vector3(LIGHTHOUSE.x - 14.0, height_at(LIGHTHOUSE.x - 14.0, LIGHTHOUSE.y), LIGHTHOUSE.y), 0.0)

# ================================================================= service district ("Кастильо")
## Blocks around Castillo Customs (where Ray gives the story missions) become a compact service
## district: every important building and every job start is within ~250 m of the autoshop.
const HUB_ROLES := [
	["hospital", [Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)]],
	["police", [Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1)]],
	["gas", [Vector2i(1, -1), Vector2i(2, -1), Vector2i(-1, -1)]],
	["shops", [Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(0, -2)]],
	["transit", [Vector2i(0, 1), Vector2i(-1, 1), Vector2i(1, 1)]],
	["construction", [Vector2i(1, 1), Vector2i(2, 1), Vector2i(-1, 1)]],
	["depot", [Vector2i(2, 0), Vector2i(2, -1), Vector2i(2, 1)]],
]

func _build_service_hub() -> void:
	var cc: Dictionary = poi_by_id.get("autoshop_castillo", {})
	if cc.is_empty() or not cc.has("building"):
		return
	var home_key: Vector2i = buildings[int(cc["building"])]["cell"]
	hub = {"cell": home_key, "center": cc["pos"], "vehicles": [], "npcs": [], "lots": [], "work_points": [], "labels": []}
	var used := {home_key: true}
	for role in HUB_ROLES:
		for off in role[1]:
			var k: Vector2i = home_key + (off as Vector2i)
			if used.has(k) or not cells.has(k) or String(cells[k]["kind"]) != "block" or bool(cells[k]["sloped"]):
				continue
			used[k] = true
			call("_hub_" + String(role[0]), cells[k])
			break
	_hub_tow_yard(cells[home_key], cc)
	# mechanic job: next to the workshop door
	var f: Vector2 = cc["face"]
	var side := Vector2(-f.y, f.x)
	var mp := (cc["pos"] as Vector3) + Vector3(side.x, 0, side.y) * 12.0
	_hub_job("mechanic", "Механик: выездной ремонт (Кастильо Кастомс)", mp, float(cc["yaw"]))
	hub["npcs"].append([(cc["pos"] as Vector3) + Vector3(side.x, 0, side.y) * 4.0 + Vector3(f.x, 0, f.y) * 1.0, float(cc["yaw"]), "lean", "mechanic"])

func _hub_job(id: String, name: String, pos: Vector3, yaw: float) -> Dictionary:
	return add_poi("job_" + id, "job", name, pos, yaw, {"job": id})

func _hub_vehicle(id: String, model: String, x: float, z: float, y: float, yaw: float) -> void:
	hub["vehicles"].append(["hub_" + id, Vector3(x, y + 0.05, z), yaw, model])

func _hub_label(text: String, pos: Vector3, yaw: float, size := 64) -> void:
	hub["labels"].append([text, pos, yaw, size])

## yaw that makes a vehicle (nose = -Z) point along `dir`
static func _yaw_of(dir: Vector2) -> float:
	return atan2(-dir.x, -dir.y)

func _hub_hospital(cell: Dictionary) -> void:
	cell["kind"] = "special"
	var B: Rect2 = cell["build"]
	var y := float(cell["y"]) + 0.15
	var w := minf(72.0, B.size.y - 20.0)
	var rect := Rect2(B.position.x + 1.0, B.get_center().y - w * 0.5 + 4.0, 40.0, w)
	var face := Vector2(-1, 0)
	var bd := _add_building(cell, rect, 23.0, BS.OFFICE, {"color": Color(0.93, 0.95, 0.96), "poi": "hospital_castillo", "face": face,
		"sign": "Больница Святой Марии", "helipad": true})
	hub["lots"].append({"kind": "hospital_marks", "rect": rect, "y": float(bd["y0"]), "h": 23.0})
	var door := Vector2(rect.position.x - 1.2, rect.get_center().y)
	add_poi("hospital_castillo", "hospital", "Больница Святой Марии", Vector3(door.x, float(bd["y0"]), door.y), atan2(face.x, face.y),
		{"building": buildings.size() - 1, "face": face, "lot": B, "big": true})
	# emergency department on the north side, ambulance bay in front of it
	var er := Vector2(rect.end.x - 8.0, rect.position.y - 1.2)
	hub["er"] = Vector3(er.x, y, er.y)
	hub["lots"].append({"kind": "er", "pos": Vector3(er.x, y, er.y), "face": Vector2(0, -1)})
	_hub_job("paramedic", "Скорая помощь: работа парамедиком", Vector3(er.x - 6.0, y, er.y - 1.0), PI)
	_hub_job("doctor", "Поликлиника: работа врачом", Vector3(er.x - 14.0, y, er.y - 1.0), PI)
	_hub_job("rescue", "Санитарная авиация: работа спасателем", Vector3(er.x - 22.0, y, er.y - 1.0), PI)
	_hub_label("ПРИЁМНОЕ ОТДЕЛЕНИЕ", Vector3(er.x, y + 4.4, rect.position.y - 0.4), PI, 48)
	var strip_z := (B.position.y + rect.position.y) * 0.5
	for k in 2:
		_hub_vehicle("amb_%d" % k, "ambulance", rect.end.x - 24.0 - k * 9.0, strip_z, y, _yaw_of(Vector2(1, 0)))
	# visitor & staff parking behind the hospital
	var pr := Rect2(rect.end.x + 6.0, B.position.y + 2.0, B.end.x - rect.end.x - 8.0, B.size.y - 4.0)
	if pr.size.x > 14.0:
		specials.append({"type": "parking", "rect": pr, "y": cell["y"]})
		add_poi("parking_hospital", "parking", "Парковка больницы", Vector3(pr.get_center().x, y, pr.get_center().y), 0.0, {"rect": pr})
	# staff and patients at the entrance
	var dz := 3.5
	hub["npcs"].append([Vector3(door.x - 3.0, y, door.y - dz), PI * 0.5, "talk", "doctor"])
	hub["npcs"].append([Vector3(door.x - 3.8, y, door.y - dz + 1.0), -PI * 0.5, "talk", "nurse"])
	hub["npcs"].append([Vector3(door.x - 2.2, y, door.y + 6.0), PI * 0.5, "sit", "patient"])
	hub["npcs"].append([Vector3(door.x - 2.2, y, door.y + 7.2), PI * 0.5, "phone", "patient"])
	hub["npcs"].append([Vector3(er.x + 3.0, y, er.y - 3.0), PI, "idle", "paramedic"])
	hub["lots"].append({"kind": "benches", "pos": Vector3(door.x - 0.7, y, door.y + 6.6), "face": face})

func _hub_police(cell: Dictionary) -> void:
	cell["kind"] = "special"
	var B: Rect2 = cell["build"]
	var y := float(cell["y"]) + 0.15
	var face := Vector2(0, 1)   # faces the workshop across the street
	var w := minf(46.0, B.size.x - 10.0)
	var rect := Rect2(B.get_center().x - w * 0.5, B.end.y - 27.0, w, 26.0)
	var bd := _add_building(cell, rect, 15.0, BS.OFFICE, {"color": Color(0.72, 0.76, 0.86), "poi": "police_castillo", "face": face,
		"sign": "Полиция «Кастильо»"})
	var door := Vector2(rect.get_center().x, rect.end.y + 1.2)
	add_poi("police_castillo", "police", "Полицейский участок «Кастильо»", Vector3(door.x, float(bd["y0"]), door.y), atan2(face.x, face.y),
		{"building": buildings.size() - 1, "face": face, "lot": B})
	_hub_job("police", "Полиция: служба патрульным", Vector3(door.x + w * 0.5 + 3.0, y, door.y), 0.0)
	var lot := Rect2(B.position.x + 2.0, B.position.y + 2.0, B.size.x - 4.0, rect.position.y - B.position.y - 6.0)
	hub["lots"].append({"kind": "police_lot", "rect": lot, "y": y})
	_hub_label("ПОЛИЦИЯ", Vector3(rect.get_center().x, y + 13.0, rect.end.y + 0.3), 0.0, 96)
	for k in 3:
		_hub_vehicle("cop_%d" % k, "police" if k < 2 else "police_suv", lot.get_center().x - 10.0 + k * 10.0, lot.end.y - 6.0, y, _yaw_of(Vector2(0, -1)))
	hub["npcs"].append([Vector3(door.x - 3.0, y, door.y + 1.5), 0.0, "idle", "cop"])
	hub["npcs"].append([Vector3(door.x + 3.0, y, door.y + 1.8), PI, "talk", "cop"])

func _hub_gas(cell: Dictionary) -> void:
	cell["kind"] = "gas"
	var face := _street_side(cell)
	var b3: Rect2 = cell["build"]
	specials.append({"type": "gas", "rect": b3, "y": cell["y"], "face": face})
	var c3 := b3.get_center()
	add_poi("gas_hub", "gas", "Заправка «Петро» (Кастильо)", Vector3(c3.x, float(cell["y"]) + 0.15, c3.y), atan2(face.x, face.y),
		{"rect": b3, "face": face, "shop": gas_shop_door(b3, face, float(cell["y"]) + 0.15)})

func _hub_shops(cell: Dictionary) -> void:
	cell["kind"] = "special"
	var B: Rect2 = cell["build"]
	var y := float(cell["y"]) + 0.15
	var face := Vector2(0, 1)
	var units := [["store_hub", "store", "Маркет 24/7 «Кастильо»", Color(0.86, 0.9, 0.84)],
		["food_hub", "food", "Кафе «Гараж»", Color(0.95, 0.82, 0.62)],
		["courier_hub", "courier", "Мирадо Экспресс", Color(0.85, 0.35, 0.2)],
		["jobcenter", "jobcenter", "Биржа труда «Работа рядом»", Color(0.55, 0.7, 0.9)]]
	var uw := (B.size.x - 6.0) / units.size()
	for i in units.size():
		var u: Array = units[i]
		var rect := Rect2(B.position.x + 3.0 + i * uw, B.end.y - 17.0, uw - 1.5, 16.0)
		var bd := _add_building(cell, rect, 7.5 + (i % 2) * 1.5, BS.SHOP, {"color": u[3], "poi": u[0], "face": face, "sign": u[2]})
		var door := Vector2(rect.get_center().x, rect.end.y + 1.2)
		var dp := Vector3(door.x, float(bd["y0"]), door.y)
		match String(u[1]):
			"courier":
				_hub_job("courier", "Курьер: «Мирадо Экспресс»", dp, 0.0)
			"jobcenter":
				add_poi("jobcenter", "jobcenter", String(u[2]), dp, 0.0, {"building": buildings.size() - 1, "face": face})
			_:
				add_poi(String(u[0]), String(u[1]), String(u[2]), dp, 0.0, {"building": buildings.size() - 1, "face": face, "lot": B})
		if String(u[1]) == "food":
			_hub_job("food", "Доставка еды из кафе «Гараж»", dp + Vector3(uw * 0.5 - 1.0, 0, 0.6), 0.0)
			_hub_vehicle("scooter_0", "honda_pcx125", rect.end.x - 2.0, rect.end.y + 3.0, y, _yaw_of(Vector2(0, 1)))
	# a block of flats behind the shops, small car park between
	var flats := Rect2(B.position.x + 6.0, B.position.y + 3.0, B.size.x - 12.0, 24.0)
	_add_building(cell, flats, 5 * 3.3 + 1.0, BS.APARTMENT, {"color": Color(0.88, 0.84, 0.76), "face": Vector2(0, -1), "roof_items": true})
	var pr := Rect2(B.position.x + 3.0, flats.end.y + 5.0, B.size.x - 6.0, B.end.y - 19.0 - flats.end.y - 7.0)
	if pr.size.y > 12.0:
		specials.append({"type": "parking", "rect": pr, "y": cell["y"]})

func _hub_transit(cell: Dictionary) -> void:
	cell["kind"] = "special"
	var B: Rect2 = cell["build"]
	var y := float(cell["y"]) + 0.15
	var depot := Rect2(B.position.x + 2.0, B.position.y + 2.0, 32.0, B.size.y - 4.0)
	hub["lots"].append({"kind": "bus_depot", "rect": depot, "y": y})
	for k in 2:
		_hub_vehicle("bus_%d" % k, "bus", depot.position.x + 8.0 + k * 13.0, depot.get_center().y + 4.0, y, _yaw_of(Vector2(0, -1)))
	var rank := Rect2(B.end.x - 30.0, B.position.y + 2.0, 28.0, B.size.y - 4.0)
	hub["lots"].append({"kind": "taxi_rank", "rect": rank, "y": y})
	for k in 3:
		_hub_vehicle("taxi_%d" % k, "taxi", rank.position.x + 7.0, rank.position.y + 10.0 + k * 7.5, y, _yaw_of(Vector2(0, -1)))
	var mid := Rect2(depot.end.x + 4.0, B.position.y + 2.0, rank.position.x - depot.end.x - 8.0, B.size.y - 4.0)
	if mid.size.x > 14.0:
		specials.append({"type": "parking", "rect": mid, "y": cell["y"]})
		add_poi("parking_hub", "parking", "Общественная парковка", Vector3(mid.get_center().x, y, mid.get_center().y), 0.0, {"rect": mid})
	# bus stop shelter and taxi stand on the north sidewalk (street shared with the tow yard)
	var slab: Rect2 = cell["slab"]
	var stop := Vector3(depot.get_center().x, y, slab.position.y + 1.6)
	hub["bus_stop"] = stop
	hub["lots"].append({"kind": "bus_shelter", "pos": stop, "face": Vector2(0, -1)})
	_hub_job("bus", "Автобусный парк: водитель автобуса", stop + Vector3(5.0, 0, 0), PI)
	_hub_job("taxi", "Стоянка такси: работа таксистом", Vector3(rank.get_center().x, y, slab.position.y + 1.6), PI)
	_hub_job("fire", "Пожарный пост: работа пожарным", Vector3(mid.get_center().x, y, slab.position.y + 1.6), PI)
	_hub_label("ПОЖАРНЫЙ ПОСТ", Vector3(mid.get_center().x, y + 3.6, B.position.y + 1.0), PI, 56)
	_hub_label("СТОЯНКА ТАКСИ", Vector3(rank.get_center().x, y + 3.6, B.position.y + 1.0), PI, 56)
	_hub_label("АВТОБУСНЫЙ ПАРК", Vector3(depot.get_center().x, y + 4.4, B.position.y + 1.0), PI, 56)
	for k in 3:
		hub["npcs"].append([stop + Vector3(-2.5 + k * 1.6, 0, 1.2), PI, ["idle", "phone", "idle"][k], "commuter"])
	hub["npcs"].append([Vector3(rank.position.x + 14.0, y, rank.position.y + 12.0), PI * 0.5, "talk", "taxi_driver"])
	hub["npcs"].append([Vector3(rank.position.x + 15.2, y, rank.position.y + 12.0), -PI * 0.5, "talk", "taxi_driver"])

func _hub_construction(cell: Dictionary) -> void:
	cell["kind"] = "yard"
	var B: Rect2 = cell["build"]
	var y := float(cell["y"]) + 0.15
	var frame := Rect2(B.get_center().x - 15.0, B.get_center().y - 8.0, 30.0, 24.0)
	hub["lots"].append({"kind": "construction", "rect": B, "y": y, "frame": frame, "floors": 4})
	var gate := Vector3(B.get_center().x, y, B.position.y - 1.4)
	_hub_job("builder", "Стройка «Новый Кастильо»: строитель", gate, PI)
	_hub_label("СТРОЙКА «НОВЫЙ КАСТИЛЬО»", gate + Vector3(0, 3.8, 1.0), PI, 56)
	hub["site_drop"] = Vector3(B.position.x + 12.0, y, B.position.y + 14.0)
	var wp := [["Заливка бетона", frame.position + Vector2(-4, 6)], ["Арматура", frame.position + Vector2(10, -4)],
		["Кладка блоков", Vector2(frame.end.x + 4, frame.get_center().y)], ["Сварка каркаса", Vector2(frame.get_center().x, frame.end.y + 4)],
		["Разгрузка поддонов", Vector2(B.position.x + 8.0, B.end.y - 10.0)], ["Монтаж опалубки", Vector2(frame.position.x - 4, frame.end.y - 2)],
		["Уборка мусора", Vector2(B.end.x - 10.0, B.position.y + 10.0)], ["Резка труб", Vector2(B.end.x - 10.0, B.end.y - 12.0)]]
	for w in wp:
		hub["work_points"].append({"pos": Vector3((w[1] as Vector2).x, y, (w[1] as Vector2).y), "text": w[0]})
	for k in 3:
		var p: Vector2 = (wp[k][1] as Vector2) + Vector2(1.5, 1.0)
		hub["npcs"].append([Vector3(p.x, y, p.y), k * 2.1, ["punch", "idle", "talk"][k], "worker"])
	_hub_vehicle("pickup_site", "farmer", B.position.x + 10.0, B.position.y + 24.0, y, _yaw_of(Vector2(0, -1)))

func _hub_depot(cell: Dictionary) -> void:
	cell["kind"] = "special"
	var B: Rect2 = cell["build"]
	var y := float(cell["y"]) + 0.15
	var wh := Rect2(B.position.x + 4.0, B.position.y + 3.0, B.size.x - 8.0, 30.0)
	_add_building(cell, wh, 11.0, BS.WAREHOUSE, {"color": Color(0.62, 0.6, 0.55), "face": Vector2(0, -1), "sign": "Логистический центр «Кастильо»", "poi": "depot_hub"})
	add_poi("depot_hub", "depot", "Логистический центр «Кастильо»", Vector3(wh.get_center().x, y, wh.position.y - 1.2), PI,
		{"building": buildings.size() - 1, "face": Vector2(0, -1)})
	var yard := Rect2(B.position.x + 2.0, wh.end.y + 6.0, B.size.x - 4.0, B.end.y - wh.end.y - 8.0)
	hub["lots"].append({"kind": "depot", "rect": yard, "y": y})
	hub["depot"] = Vector3(yard.get_center().x - 10.0, y, yard.get_center().y)
	var pad := Vector3(yard.end.x - 13.0, y, yard.end.y - 13.0)
	hub["helipad"] = pad
	hub["lots"].append({"kind": "helipad", "pos": pad, "r": 9.0})
	_hub_vehicle("heli", "kolibri", pad.x, pad.z, y, PI)
	for k in 2:
		_hub_vehicle("hauler_%d" % k, "hauler", yard.position.x + 8.0 + k * 9.0, yard.get_center().y, y, _yaw_of(Vector2(0, -1)))
		_hub_vehicle("garbage_%d" % k, "garbage", yard.position.x + 30.0 + k * 9.0, yard.get_center().y, y, _yaw_of(Vector2(0, -1)))
	var gx := B.position.x - 1.4
	_hub_job("trucker", "Грузоперевозки: водитель грузовика", Vector3(gx, y, yard.get_center().y - 6.0), -PI * 0.5)
	_hub_job("garbage", "Коммунальная служба: мусоровоз", Vector3(gx, y, yard.get_center().y + 6.0), -PI * 0.5)
	_hub_job("heli", "«Небо Мирадо»: пилот экскурсий", pad + Vector3(-11.0, 0, -6.0), 0.0)
	_hub_label("ВЕРТОЛЁТНЫЕ ЭКСКУРСИИ", pad + Vector3(-11.0, 3.2, -6.0), -PI * 0.5, 48)

func _hub_tow_yard(cell: Dictionary, cc: Dictionary) -> void:
	var B: Rect2 = cell["build"]
	var y := float(cell["y"]) + 0.15
	var shop: Rect2 = buildings[int(cc["building"])]["rect"]
	var yard := Rect2(B.position.x + 2.0, shop.end.y + 8.0, B.size.x - 4.0, B.end.y - shop.end.y - 10.0)
	if yard.size.y < 20.0:
		return
	hub["lots"].append({"kind": "tow_yard", "rect": yard, "y": y})
	hub["tow_drop"] = Vector3(yard.get_center().x, y, yard.get_center().y)
	var gate := Vector3(yard.get_center().x + 18.0, y, B.end.y + 1.6)
	_hub_job("tow", "Эвакуаторная площадка: водитель эвакуатора", gate, 0.0)
	_hub_label("ЭВАКУАТОРНАЯ ПЛОЩАДКА", Vector3(yard.get_center().x, y + 3.4, yard.end.y + 0.6), 0.0, 56)
	for k in 2:
		_hub_vehicle("tow_%d" % k, "tow", yard.end.x - 8.0 - k * 6.0, yard.get_center().y, y, _yaw_of(Vector2(0, 1)))
	var wrecks := ["mirado", "bee", "bison"]
	for k in 3:
		_hub_vehicle("impound_%d" % k, wrecks[k], yard.position.x + 8.0 + k * 6.0, yard.get_center().y - 4.0, y, _yaw_of(Vector2(0, 1)))

func _define_outdoor_landmarks() -> void:
	# airport
	specials.append({"type": "airport", "runway": Rect2(-2900, 2130, 1600, 60), "taxi": Rect2(-2872, 2002, 1544, 26),
		"apron": Rect2(-2400, 1872, 700, 144), "terminal": Rect2(-2000, 1760, 360, 90), "tower": Vector2(-1520, 1820),
		"hangars": [Rect2(-2760, 1800, 90, 70), Rect2(-2640, 1800, 90, 70), Rect2(-2520, 1800, 90, 70)], "y": CITY_Y})
	add_poi("airport", "airport", "Международный аэропорт Сан-Мирадо", Vector3(-1820, CITY_Y, 1730), PI)
	add_poi("hangar", "hangar", "Ангар №3", Vector3(-2475, CITY_Y, 1870), 0.0)
	# port: quay cranes, cargo ship
	specials.append({"type": "port", "quay_z": 2690.0, "x0": 0.0, "x1": 2050.0, "cranes": [300.0, 520.0, 760.0, 1000.0, 1250.0],
		"ship": Rect2(380, 2715, 230, 34), "y": CITY_Y})
	add_poi("port_warehouse", "warehouse", "Склад №7 (Порт)", Vector3(1460, CITY_Y, 2520), 0.0)
	# beach pier with ferris wheel, marina
	specials.append({"type": "pier", "x0": coast_x(-240.0) - 120.0, "len": 260.0, "z": -240.0, "w": 22.0})
	specials.append({"type": "marina", "x": coast_x(1300.0) - 20.0, "z": 1300.0})
	add_poi("marina", "marina", "Яхт-клуб «Марина»", Vector3(coast_x(1300.0) - 60.0, height_at(coast_x(1300.0) - 60.0, 1300.0), 1300.0), PI * 0.5)
	add_poi("beach_hideout", "hideout", "Убежище Нины (пляж)", Vector3(coast_x(700.0) - 175.0, CITY_Y + 0.2, 700.0), PI * 0.5)
	# hills sign
	specials.append({"type": "sign", "text": "SAN MIRADO", "pos": Vector3(1250.0, 0.0, -2650.0), "yaw": 0.0})
	# wind farm in the north
	for k in 8:
		var wp := Vector2(-700.0 + k * 140.0, -2700.0 + (k % 2) * 90.0)
		specials.append({"type": "turbine", "pos": Vector3(wp.x, 0.0, wp.y)})
	# tunnel
	specials.append({"type": "tunnel", "x0": tunnel_x.x, "x1": tunnel_x.y, "z": tunnel_z})
	# observatory / radio tower on the mountain
	specials.append({"type": "radio_tower", "pos": Vector3(-2200.0, 0.0, -1500.0)})
	# farm barns
	for k in 4:
		specials.append({"type": "barn", "pos": Vector3(-900.0 + k * 260.0, 0.0, -1700.0 - (k % 2) * 300.0), "yaw": k * 0.7})

# ================================================================= gameplay points
func build_gameplay_points() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 777
	# houses for sale
	var house_ids := []
	for i in buildings.size():
		var b: Dictionary = buildings[i]
		if int(b["style"]) == BS.HOUSE and String(b["poi"]).is_empty():
			house_ids.append(i)
	var sale := [["house_palm", "Дом в Палм-Вэлли", 95000, D.SUBURBS], ["mansion_hills", "Особняк в Эльдорадо-Хиллз", 750000, D.HILLS],
		["villa_hills", "Вилла «Закат»", 1200000, D.HILLS]]
	for s in sale:
		for t in 200:
			var bi: int = house_ids[r.randi() % house_ids.size()]
			var b2: Dictionary = buildings[bi]
			if int(b2["district"]) == s[3] and String(b2["poi"]).is_empty():
				b2["poi"] = s[0]
				var rect: Rect2 = b2["rect"]
				var face: Vector2 = b2.get("face", Vector2(0, -1))
				var c := rect.get_center()
				var door := Vector2(c.x + face.x * rect.size.x * 0.5, c.y + face.y * rect.size.y * 0.5) + face * 1.2
				add_poi(s[0], "property", s[1], Vector3(door.x, float(b2["y0"]), door.y), atan2(face.x, face.y),
					{"price": s[2], "garage": 3 if s[2] > 500000 else 2, "building": bi, "face": face, "lot": b2.get("lot", rect)})
				break
	# player start (near the bus station in Rustside, by Castillo Customs)
	var cc: Dictionary = poi_by_id.get("autoshop_castillo", {})
	if not cc.is_empty():
		var start := (cc["pos"] as Vector3) + Vector3(0, 0.5, 0) + Vector3((cc["face"] as Vector2).x, 0, (cc["face"] as Vector2).y) * 16.0
		spawn_points["castillo"] = [start, float(cc["yaw"])]
	var sh: Dictionary = poi_by_id.get("safehouse_rustside", {})
	if not sh.is_empty():
		var f2: Vector2 = sh["face"]
		spawn_points["safehouse_rustside"] = [(sh["pos"] as Vector3) + Vector3(f2.x, 0.4, f2.y) * 3.0, float(sh["yaw"])]
	# hidden collectibles: golden shells across the whole island
	var tries := 0
	while collectibles.size() < 30 and tries < 5000:
		tries += 1
		var x := r.randf_range(-3000.0, 2350.0)
		var z := r.randf_range(-2950.0, 2650.0)
		var d := district_at(x, z)
		if d == D.OCEAN or d == D.RIVER:
			continue
		var h := height_at(x, z)
		if h < 0.5:
			continue
		var ok := true
		for c2 in collectibles:
			if (c2 as Vector3).distance_to(Vector3(x, h, z)) < 250.0:
				ok = false
		if ok:
			collectibles.append(Vector3(x, h + 1.0, z))
	# stunt jumps on long straight roads
	var cand := []
	for e in edges.size():
		var ed: Dictionary = edges[e]
		if ed.get("dead", false) or ed["bridge"] or ed["tunnel"] or ed.get("west", false):
			continue
		if int(ed["type"]) == RT.AVENUE and float(ed["len"]) > 100.0:
			cand.append(e)
	for k in 10:
		if cand.is_empty():
			break
		var e2: int = cand[r.randi() % cand.size()]
		cand.erase(e2)
		var ed2: Dictionary = edges[e2]
		var a := nodes[ed2["a"]]
		var b3 := nodes[ed2["b"]]
		var dir := (b3 - a).normalized()
		var p := a.lerp(b3, 0.5) + Vector3(-dir.z, 0, dir.x) * 2.0
		stunt_jumps.append({"pos": p, "yaw": atan2(dir.x, dir.z)})
	# desert jumps on the dunes beside the west roads (after the old ones: their indices stay)
	for dj in [[Vector2(-3330.0, 30.0), Vector2(-1, 0)], [Vector2(-3740.0, -900.0), Vector2(0, -1)], [Vector2(-3300.0, -1520.0), Vector2(1, 0)],
			[Vector2(-3700.0, 900.0), Vector2(0, 1)]]:
		var q: Vector2 = dj[0]
		var dd2: Vector2 = dj[1]
		stunt_jumps.append({"pos": Vector3(q.x, height_at(q.x, q.y), q.y), "yaw": atan2(dd2.x, dd2.y)})
	for ij in [[Vector2(5935.0, -560.0), Vector2(0.1, 1).normalized()], [Vector2(5100.0, 1850.0), Vector2(-1, 0.2).normalized()]]:
		var q2: Vector2 = ij[0]
		var d3: Vector2 = ij[1]
		stunt_jumps.append({"pos": Vector3(q2.x, height_at(q2.x, q2.y), q2.y), "yaw": atan2(d3.x, d3.y)})

## High-speed railway (see Railway) on its own viaduct, never above a street: from the desert past the
## airport, offshore along the south and east coasts and over the strait to the island.
const HSR_PTS := [Vector2(-4140, 760), Vector2(-3300, 760), Vector2(-3200, 2380), Vector2(-1100, 2380), Vector2(-1100, 2950),
	Vector2(2650, 2950), Vector2(2650, 800), Vector2(3950, 800)]
const HSR_R := 250.0
## [centre of the platforms (on a straight stretch along x), name]
const HSR_STATIONS := [[Vector2(-3860, 760), "Пуэбло-Секо"], [Vector2(-1750, 2380), "Аэропорт"], [Vector2(3640, 800), "Лагуна"]]

## station POIs at the foot of the south stairs (added last: nothing else moves)
func _define_railway() -> void:
	for k in HSR_STATIONS.size():
		var c: Vector2 = HSR_STATIONS[k][0]
		add_poi("station_%d" % k, "station", "Вокзал «%s» (скоростной поезд)" % HSR_STATIONS[k][1], Vector3(c.x + 104.0, height_at(c.x + 104.0, c.y + 10.6), c.y + 10.6), -PI * 0.5, {"x": c.x})

## Metro (see Metro): three underground lines; each station has an entrance pavilion on the sidewalk of
## the street nearest to its point. [line name, colour, [[station name, point], ...]]
const METRO_LINES := [
	["Красная линия", Color(0.9, 0.2, 0.2), [["Пуэбло-Секо", Vector2(-3780, 60)], ["Палм-Вэлли", Vector2(-2580, 60)], ["Ржавый квартал", Vector2(-1380, 60)],
		["Даунтаун", Vector2(180, 60)], ["Корал-Бич", Vector2(1860, 60)], ["Лагуна-Бэй", Vector2(3720, 60)]]],
	["Синяя линия", Color(0.25, 0.5, 1.0), [["Деловой квартал", Vector2(540, -1140)], ["Центральная", Vector2(540, -180)],
		["Саут-Сайд", Vector2(540, 1140)], ["Порт", Vector2(540, 2340)]]],
	["Зелёная линия", Color(0.25, 0.8, 0.35), [["Аэропорт", Vector2(-1560, 1500)], ["Кастильо", Vector2(-1200, 520)],
		["Мидтаун", Vector2(1260, 300)], ["Эльдорадо-Хиллз", Vector2(1260, -1560)]]],
]
var metro: Array = []   # {line, name, color, pos (entrance), center, dir (along the street), side}

func _define_metro() -> void:
	var cc: Dictionary = poi_by_id.get("autoshop_castillo", {})
	for li in METRO_LINES.size():
		var line: Array = METRO_LINES[li]
		for st in line[2]:
			var want: Vector2 = st[1]
			if String(st[0]) == "Кастильо" and not cc.is_empty():
				var cp: Vector3 = cc["pos"]
				want = Vector2(cp.x + 60.0, cp.z + 40.0)
			# by a park when there is one close by: the entrance goes on the street beside it
			want = _park_near(want, 450.0)
			var e := _metro_spot(want)
			if e.is_empty():
				continue
			e["line"] = li
			e["name"] = st[0]
			e["color"] = line[1]
			metro.append(e)
			var k := metro.size() - 1
			var face: Vector2 = e["dir"]
			add_poi("metro_%d" % k, "metro", "Метро «%s» (%s)" % [st[0], line[0]], e["pos"], atan2(face.x, face.y), {"metro": k, "face": face})

## the middle of the park block nearest to p within r (p itself when there is none)
func _park_near(p: Vector2, r: float) -> Vector2:
	var best := p
	var bd := r
	for c in cells.values():
		if String(c.get("kind", "")) != "park":
			continue
		var m: Vector2 = (c["slab"] as Rect2).get_center()
		var dd := m.distance_to(p)
		if dd < bd:
			bd = dd
			best = m
	return best

## a free spot for a 2.6 x 6 m pavilion on the sidewalk (or just behind it) of the street nearest to p
func _metro_spot(p: Vector2) -> Dictionary:
	var rp := nearest_road_point(Vector3(p.x, 0, p.y))
	var e: int = rp[0]
	if e < 0:
		return {}
	var ed: Dictionary = edges[e]
	var a := nodes[ed["a"]]
	var b := nodes[ed["b"]]
	var d := Vector2(b.x - a.x, b.z - a.z).normalized()
	var n := Vector2(-d.y, d.x)
	var q := Vector2((rp[2] as Vector3).x, (rp[2] as Vector3).z)
	var side := signf((p - q).dot(n))
	if side == 0.0:
		side = 1.0
	var hw := float(ed["width"]) * 0.5
	var len_e := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
	var t0 := Vector2(a.x, a.z).distance_to(q)
	for off: float in [hw + 2.0, hw + 3.6, hw + 5.5]:
		for slide: float in [0.0, 12.0, -12.0, 24.0, -24.0, 36.0, -36.0]:
			var t := clampf(t0 + slide, 22.0, len_e - 22.0)
			var c := Vector2(a.x, a.z) + d * t + n * side * off
			# the pavilion's own footprint (6.8 along the street, 3.2 across)
			var foot := Rect2(c, Vector2.ZERO)
			for cs: Vector2 in [d * 3.4 + n * 1.6, d * 3.4 - n * 1.6, -d * 3.4 + n * 1.6, -d * 3.4 - n * 1.6]:
				foot = foot.expand(c + cs)
			var blocked := false
			for bd in buildings:
				if (bd["rect"] as Rect2).grow(0.6).intersects(foot):
					blocked = true
					break
			if blocked:
				continue
			var y := height_at(c.x, c.y)
			var cell: Dictionary = cells.get(Vector2i(floori(c.x / GRID), floori(c.y / GRID)), {})
			if not cell.is_empty() and not bool(cell["sloped"]):
				y = float(cell["y"]) + 0.15
			# the open end of the pavilion (where people go in) faces along the street
			return {"center": Vector3(c.x, y, c.y), "pos": Vector3(c.x + d.x * 3.4, y, c.y + d.y * 3.4), "dir": d, "side": side, "gap": off - hw}
	return {}

## the sidewalk walk of a block can pass where a metro pavilion stands: such points are moved round the
## pavilion on its back (block) side, easing in and out, so people walk round it, not through its walls
func metro_detour(p: Vector2) -> Vector2:
	for e in metro:
		var c: Vector3 = e["center"]
		var rx := p.x - c.x
		var rz := p.y - c.z
		if rx * rx + rz * rz > 49.0:
			continue
		var d: Vector2 = e["dir"]
		var n: Vector2 = Vector2(-d.y, d.x) * float(e["side"])   # from the road towards the block
		var rel := Vector2(rx, rz)
		var along := absf(rel.dot(d))
		var across := rel.dot(n)
		if along > 5.6 or across > 2.2 or across < -2.4:
			continue
		var k := 1.0 - smoothstep(3.8, 5.6, along)
		return p + n * maxf(2.2 - across, 0.0) * k
	return p

## is p within r of a metro pavilion (street props keep away from them)
func near_metro(p: Vector3, r: float) -> bool:
	for e in metro:
		var c: Vector3 = e["center"]
		if absf(c.x - p.x) < r and absf(c.z - p.z) < r:
			return true
	return false

## the old elevated line over the avenue is gone: nothing is under a railway any more
func under_rail(_e: int) -> bool:
	return false

# ================================================================= roads & houses on slopes
## On hillsides the road surface used to be a flat strip laid across a slope: half of it hung in the air
## above the real (collision) ground and half was buried in it, so cars sank through the asphalt. The
## heightmap is now levelled under every sloped street (flat across its width, following the hill along
## it) and around its junctions; houses on slopes get a flat pad instead of sinking into the hill.
## Applied after loading the cached raw heightmap, so it is the same on every start.
var _bed := PackedByteArray()      # 1 where a road bed fixed the ground height exactly

func _h_of(arr: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf((x + HALF) / HM_STEP, 0.0, HM_N - 1.001)
	var fz := clampf((z + HALF) / HM_STEP, 0.0, HM_N - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var k := j * HM_N + i
	return lerpf(lerpf(arr[k], arr[k + 1], tx), lerpf(arr[k + HM_N], arr[k + HM_N + 1], tx), tz)

func _level_roadbeds() -> void:
	var orig := height.duplicate()
	var best_w := PackedFloat32Array()
	best_w.resize(HM_N * HM_N)
	best_w.fill(0.0)
	var best_h := PackedFloat32Array()
	best_h.resize(HM_N * HM_N)
	_bed.resize(HM_N * HM_N)
	_bed.fill(0)
	var band := 7.0
	var touched := {}
	var level := []
	for e in edges.size():
		var ed: Dictionary = edges[e]
		if ed.get("dead", false) or ed["bridge"] or ed["tunnel"]:
			continue
		var a := nodes[ed["a"]]
		var b := nodes[ed["b"]]
		var a2 := Vector2(a.x, a.z)
		var b2 := Vector2(b.x, b.z)
		var hw := float(ed["width"]) * 0.5 + 1.2
		# only where the ground across or along the road is not flat already
		var dir := (b2 - a2).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		var vary := absf(a.y - b.y)
		for t: float in [0.15, 0.5, 0.85]:
			var c := a2.lerp(b2, t)
			var hc := _h_of(orig, c.x, c.y)
			vary = maxf(vary, maxf(absf(_h_of(orig, c.x + nrm.x * hw, c.y + nrm.y * hw) - hc), absf(_h_of(orig, c.x - nrm.x * hw, c.y - nrm.y * hw) - hc)))
		if vary < 0.25:
			continue
		touched[ed["a"]] = true
		touched[ed["b"]] = true
		level.append(e)
	# junctions first: flat at the junction's height under the junction patch (they win ties)
	for n in touched.keys():
		var np := nodes[n]
		var r := maxf(node_radius(n), 4.0) + 1.0
		var c2 := Vector2(np.x, np.z)
		var hn := np.y
		_bed_area(orig, best_w, best_h, Rect2(c2, Vector2.ZERO).grow(r + HM_STEP + band), func(p: Vector2) -> Vector2:
			return Vector2(p.distance_to(c2), hn), r + HM_STEP * 0.5, band)
	# streets: an even grade from junction to junction, flat across the road (one heightmap cell, 8 m,
	# beyond the shoulder, or the ground between the samples would still tilt)
	for e in level:
		var ed2: Dictionary = edges[e]
		var a3 := nodes[ed2["a"]]
		var b3 := nodes[ed2["b"]]
		var pa := Vector2(a3.x, a3.z)
		var pb := Vector2(b3.x, b3.z)
		var ra := maxf(node_radius(ed2["a"]), 4.0) + 1.0
		var rb := maxf(node_radius(ed2["b"]), 4.0) + 1.0
		var ln := pa.distance_to(pb)
		var hw2 := float(ed2["width"]) * 0.5 + 1.2
		_bed_area(orig, best_w, best_h, Rect2(pa, Vector2.ZERO).expand(pb).grow(hw2 + HM_STEP + band), func(p: Vector2) -> Vector2:
			var q := Geometry2D.get_closest_point_to_segment(p, pa, pb)
			var s := pa.distance_to(q)
			var t := clampf((s - ra) / maxf(ln - ra - rb, 1.0), 0.0, 1.0)
			return Vector2(p.distance_to(q), lerpf(a3.y, b3.y, t)), hw2 + HM_STEP, band)
	var changed := 0
	for k in best_w.size():
		if best_w[k] > 0.0:
			height[k] = best_h[k]
			changed += 1
			if best_w[k] >= 0.999:
				_bed[k] = 1
	print("[world] road beds levelled on slopes: %d streets, %d ground samples" % [level.size(), changed])

## level the samples in `area`: `f(p)` gives [distance from the road/pad, wanted height]
func _bed_area(orig: PackedFloat32Array, best_w: PackedFloat32Array, best_h: PackedFloat32Array, area: Rect2, f: Callable, inner: float, band: float) -> void:
	var i0 := maxi(int((area.position.x + HALF) / HM_STEP), 0)
	var i1 := mini(int((area.end.x + HALF) / HM_STEP) + 1, HM_N - 1)
	var j0 := maxi(int((area.position.y + HALF) / HM_STEP), 0)
	var j1 := mini(int((area.end.y + HALF) / HM_STEP) + 1, HM_N - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var p := Vector2(-HALF + i * HM_STEP, -HALF + j * HM_STEP)
			var dh: Vector2 = f.call(p)
			if dh.x > inner + band:
				continue
			var w := 1.0 if dh.x <= inner else 1.0 - smoothstep(inner, inner + band, dh.x)
			var k := j * HM_N + i
			if w > best_w[k]:
				best_w[k] = w
				best_h[k] = lerpf(orig[k], dh.y, w)

## houses on slopes (the hills): one flat pad under the house, its wing and its pool
func _level_pads() -> void:
	var orig := height.duplicate()
	var best_w := PackedFloat32Array()
	best_w.resize(HM_N * HM_N)
	best_w.fill(0.0)
	var best_h := PackedFloat32Array()
	best_h.resize(HM_N * HM_N)
	var n := 0
	for b in buildings:
		var ck: Vector2i = b["cell"]
		var cell: Dictionary = cells.get(ck, {})
		if cell.is_empty() or not cell["sloped"]:
			continue
		var rect: Rect2 = b["rect"]
		var pad := rect
		if b.get("wing", false):
			pad = pad.merge(Rect2(rect.position.x - rect.size.x * 0.45, rect.position.y + rect.size.y * 0.3, rect.size.x * 0.5, rect.size.y * 0.6))
		if b.get("pool", false):
			var f2: Vector2 = b.get("face", Vector2(0, -1))
			var pz2 := rect.end.y + 3.0 if f2.y < 0 else rect.position.y - 11.0
			pad = pad.merge(Rect2(rect.get_center().x - 6.8, pz2 - 0.8, 13.6, 8.6))
		pad = pad.grow(1.5)
		var y := (_h_of(orig, pad.position.x, pad.position.y) + _h_of(orig, pad.end.x, pad.position.y) + _h_of(orig, pad.position.x, pad.end.y)
			+ _h_of(orig, pad.end.x, pad.end.y) + 2.0 * _h_of(orig, pad.get_center().x, pad.get_center().y)) / 6.0
		b["y0"] = y + 0.15
		n += 1
		_bed_area(orig, best_w, best_h, pad.grow(HM_STEP + 8.0), func(p: Vector2) -> Vector2:
			var dx := maxf(maxf(pad.position.x - p.x, p.x - pad.end.x), 0.0)
			var dz := maxf(maxf(pad.position.y - p.y, p.y - pad.end.y), 0.0)
			return Vector2(sqrt(dx * dx + dz * dz), y), HM_STEP, 8.0)
	for k in best_w.size():
		if best_w[k] > 0.0 and _bed[k] == 0:
			height[k] = best_h[k]
	# what is left of the slope (next to a steep street): the floor goes on the highest ground under the
	# house, a stone foundation fills the gap down to the lowest - never a wall buried in the hill
	for b2 in buildings:
		var cell2: Dictionary = cells.get(b2["cell"], {})
		if cell2.is_empty() or not cell2["sloped"]:
			continue
		var r2: Rect2 = b2["rect"]
		var hi := -1e9
		var lo := 1e9
		for c3: Vector2 in [r2.position, Vector2(r2.end.x, r2.position.y), Vector2(r2.position.x, r2.end.y), r2.end, r2.get_center(),
				Vector2(r2.get_center().x, r2.position.y), Vector2(r2.get_center().x, r2.end.y), Vector2(r2.position.x, r2.get_center().y), Vector2(r2.end.x, r2.get_center().y)]:
			var hh := height_at(c3.x, c3.y)
			hi = maxf(hi, hh)
			lo = minf(lo, hh)
		b2["y0"] = hi + 0.15
		if hi - lo > 0.2:
			b2["plinth"] = lo - 0.4
	print("[world] %d houses on slopes stand on levelled pads" % n)

## a level block whose streets climb the hill next to it follows the ground like the blocks of the hills: its
## pavement lay up to 1.3 m under the bank of the street
func _slope_edge_blocks() -> void:
	var taken := {}
	for b in buildings:
		if String(b["poi"]) != "":
			taken[b["cell"]] = true
	for ck: Vector2i in cells:
		var cell: Dictionary = cells[ck]
		if bool(cell["sloped"]) or not cell.has("slab") or String(cell["kind"]) != "block" or taken.has(ck):
			continue
		for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var n: int = node_grid.get(ck + o, -1)
			if n >= 0 and absf(nodes[n].y - float(cell["y"])) > 0.25:
				cell["sloped"] = true
				break

## on a side of a block without a road the houses stood right on the path that runs round the block, and people
## walked into their walls. A strip is left free there (the houses keep their number, place and door)
const BACK_PATH := 2.7

func _clear_back_paths() -> void:
	var n := 0
	for b in buildings:
		var cell: Dictionary = cells.get(b["cell"], {})
		if cell.is_empty() or String(b["poi"]) != "":
			continue
		var room := (cell["slab"] as Rect2).grow(-BACK_PATH)
		var r: Rect2 = b["rect"]
		if room.encloses(r):
			continue
		var c := r.intersection(room)
		if c.size.x < 5.0 or c.size.y < 5.0:
			continue
		b["rect"] = c
		var tiers: Array = b.get("tiers", [])
		for t in tiers:
			t[0] = (t[0] as Rect2).intersection(c)
		n += 1
	print("[world] %d houses moved off the paths behind the blocks" % n)

## the hillside next to a level block does not stick out of its pavement or car park
func _flatten_flat_blocks() -> void:
	for ck: Vector2i in cells:
		var cell: Dictionary = cells[ck]
		if bool(cell["sloped"]) or not cell.has("slab"):
			continue
		var s := (cell["slab"] as Rect2).grow(HM_STEP)
		var y := float(cell["y"])
		for j in range(ceili((s.position.y + HALF) / HM_STEP), floori((s.end.y + HALF) / HM_STEP) + 1):
			for i in range(ceili((s.position.x + HALF) / HM_STEP), floori((s.end.x + HALF) / HM_STEP) + 1):
				var k := j * HM_N + i
				if height[k] > y and _bed[k] == 0:
					height[k] = y

## a golden shell inside a house or on a cliff could never be picked up: it moves to the nearest open, level place
func _free_shells() -> void:
	for i in collectibles.size():
		var p: Vector3 = collectibles[i]
		if _open_ground(p.x, p.z):
			continue
		for k in range(1, 400):
			var r := 1.5 * sqrt(k) * 1.6
			var q := Vector2(p.x, p.z) + Vector2.from_angle(k * 2.39996) * r
			if _open_ground(q.x, q.y):
				collectibles[i] = Vector3(q.x, surface_at(q.x, q.y) + 1.0, q.y)
				break

func _open_ground(x: float, z: float) -> bool:
	if height_at(x, z) < 0.5 or normal_at(x, z).y < 0.8:
		return false
	for o: Vector2 in [Vector2(2.5, 0), Vector2(-2.5, 0), Vector2(0, 2.5), Vector2(0, -2.5)]:
		if absf(height_at(x + o.x, z + o.y) - height_at(x, z)) > 1.3:
			return false
	for b in buildings:
		if (b["rect"] as Rect2).grow(2.0).has_point(Vector2(x, z)):
			return false
	return true

func chunk_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CHUNK), floori(z / CHUNK))

func generate(cache_path: String) -> void:
	isles = Isles.new(self)
	isles.generate(cache_path.get_basename() + "_isles.bin" if cache_path != "" else "")
	build_heightmap(cache_path)
	build_roads()
	_level_roadbeds()
	build_blocks()
	_slope_edge_blocks()
	_clear_back_paths()
	_level_pads()
	_flatten_flat_blocks()
	build_gameplay_points()
	_level_plots()
	_track_mask = Autodrome.level(self)
	for i in nodes.size():
		if Autodrome.BOUNDS.has_point(Vector2(nodes[i].x, nodes[i].z)):
			nodes[i].y = height_at(nodes[i].x, nodes[i].z)
	_free_shells()
	_define_railway()
	_define_metro()
	LifePlaces.define(self)
	_define_plots()
	add_poi("autodrome", "race", "Автодром Сан-Мирадо", Vector3(-3720, Autodrome.Y, 1324), 0.0, {"face": Vector2(0, -1)})
	home_buildings = buildings.size()
	home_nodes = nodes.size()
	home_edges = edges.size()
	IsleTowns.build(self, isles)
	PrivateIsles.define(self)
	for i in range(home_buildings, buildings.size()):
		var c := (buildings[i]["rect"] as Rect2).get_center()
		var id := Isles.land(Vector3(c.x, 0, c.y))
		if not _by_isle.has(id):
			_by_isle[id] = []
		(_by_isle[id] as Array).append(buildings[i])

# ===================================================================== the lands
var home_buildings := 0       # the buildings, junctions and roads of San Mirado itself come first in their lists
var home_nodes := 0
var home_edges := 0

## numbers of the roads on the land p is on (out at sea: those of San Mirado)
func edges_here(p: Vector3) -> Array:
	var l := Isles.land(p)
	var r: Vector2i = isle_edges.get(l, Vector2i(0, home_edges))
	return range(r.x, r.y).filter(live_edge) if l == OwnCity.ID else range(r.x, r.y)

var isle_edges := {}          # island -> Vector2i(first road, end)

func buildings_of(id: String) -> Array:
	return _by_isle.get(id, [])

## places of a type on the same land as p (nobody drives across the sea to the next shop)
func pois_near(p: Vector3, type := "") -> Array:
	var l := Isles.land(p)
	if l == "sea":
		l = ""
	return pois.filter(func(q: Dictionary) -> bool: return (type == "" or String(q["type"]) == type) and String(q.get("isle", "")) == l)

# ===================================================================== building land
## the ground of the plots beside the roads is level with the road (before anything is placed on it)
func _level_plots() -> void:
	for p in Land.PLOTS:
		if not p[2] is Rect2:
			continue
		var r: Rect2 = p[2]
		var f: Vector2 = p[3]
		var y := height_at(r.get_center().x + f.x * (r.size.x * 0.5 + 16.0), r.get_center().y + f.y * (r.size.y * 0.5 + 16.0))
		var a := r.grow(28.0)
		for j in range(ceili((a.position.y + HALF) / HM_STEP), floori((a.end.y + HALF) / HM_STEP) + 1):
			for i in range(ceili((a.position.x + HALF) / HM_STEP), floori((a.end.x + HALF) / HM_STEP) + 1):
				var k := j * HM_N + i
				if _bed[k] != 0:
					continue
				var q := Vector2(-HALF + i * HM_STEP, -HALF + j * HM_STEP)
				var dx := maxf(maxf(r.position.x - q.x, q.x - r.end.x), 0.0)
				var dz := maxf(maxf(r.position.y - q.y, q.y - r.end.y), 0.0)
				height[k] = lerpf(y, height[k], smoothstep(9.0, 28.0, sqrt(dx * dx + dz * dz)))

## the plots as places in the world. The blocks in the city become empty land: their old houses are marked
## `gone` (they stay in the list, because places and people refer to buildings by their number).
func _define_plots() -> void:
	for p in Land.PLOTS:
		var id := String(p[0])
		var f: Vector2 = p[3]
		var r: Rect2
		var y := 0.0
		var apron := 0.0
		if p[2] is Vector2i:
			var cell: Dictionary = cells.get(p[2], {})
			if cell.is_empty():
				push_warning("no block for the plot " + id)
				continue
			r = cell["build"]
			y = float(cell["y"]) + 0.15
			apron = float(cell["sidewalk"]) + 0.6
			cell["kind"] = "plot"
			for b in buildings:
				if b["cell"] == p[2]:
					b["gone"] = true
		else:
			r = p[2]
			y = height_at(r.get_center().x, r.get_center().y)
			var e := _edge_under(r.get_center() + f * ((r.size.x if absf(f.x) > 0.5 else r.size.y) * 0.5 + 16.0))
			apron = 16.0 - float(edges[e]["width"]) * 0.5 + 0.6 if e >= 0 else 8.0
			if p.size() > 6:
				apron = float(p[7])
			# (the lawns of the blocks lie a kerb above the ground: a floor under them grew grass)
			var on := cells.get(Vector2i(floori(r.get_center().x / GRID), floori(r.get_center().y / GRID)), {}) as Dictionary
			if not on.is_empty():
				y = float(on["y"]) + 0.15
		var along := r.size.x if absf(f.y) > 0.5 else r.size.y
		var deep := r.size.y if absf(f.y) > 0.5 else r.size.x
		var c := r.get_center()
		plots[id] = {"id": id, "pos": Vector3(c.x, y, c.y), "w": along, "d": deep, "yaw": atan2(f.x, f.y), "face": f, "apron": apron, "rect": r, "city": p[2] is Vector2i}
		if p.size() > 6:
			plots[id]["size"] = String(p[6])
		var g := c + f * (deep * 0.5 + apron * 0.5)
		var half := Vector2(9.0, apron * 0.5 + 3.0) if absf(f.y) > 0.5 else Vector2(apron * 0.5 + 3.0, 9.0)
		driveways.append(Rect2(g - half, half * 2.0))
		var gate := c + f * (deep * 0.5 + 1.0)
		add_poi("plot_" + id, "plot", String(p[1]), Vector3(gate.x, y, gate.y), atan2(f.x, f.y), {"face": f, "plot": id})

func _edge_under(p: Vector2) -> int:
	var best := -1
	var bd := 40.0
	for e in edges.size():
		if not live_edge(e):
			continue
		var a: Vector3 = nodes[edges[e]["a"]]
		var b: Vector3 = nodes[edges[e]["b"]]
		var d := Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(p)
		if d < bd:
			bd = d
			best = e
	return best

func on_driveway(p: Vector3) -> bool:
	for r: Rect2 in driveways:
		if r.has_point(Vector2(p.x, p.z)):
			return true
	return false

var _track_mask := PackedByteArray()     # where the autodrome is: nothing grows there

func on_plot(x: float, z: float) -> bool:
	if Autodrome.BOUNDS.grow(60.0).has_point(Vector2(x, z)):
		var k := int(round((z + HALF) / HM_STEP)) * HM_N + int(round((x + HALF) / HM_STEP))
		if k >= 0 and k < _track_mask.size() and _track_mask[k] != 0:
			return true
	for id in plots:
		if (plots[id]["rect"] as Rect2).grow(3.0).has_point(Vector2(x, z)):
			return true
	return false
