class_name VehicleCatalog
extends RefCounted
## All vehicle models: handling specs + procedural geometry.

const MODELS := {
	# --- cars ---
	"bee": {"name": "Пчёлка", "kind": "car", "cls": "compact", "price": 12000, "mass": 950.0, "power": 5200.0, "top": 155.0, "grip": 1.35,
		"drive": "fwd", "len": 3.7, "wid": 1.7, "hgt": 1.45, "wr": 0.3, "style": "hatch", "sound": "engine_car", "seats": 4},
	"mirado": {"name": "Мирадо Седан", "kind": "car", "cls": "sedan", "price": 22000, "mass": 1350.0, "power": 7200.0, "top": 185.0, "grip": 1.4,
		"drive": "fwd", "len": 4.7, "wid": 1.85, "hgt": 1.45, "wr": 0.33, "style": "sedan", "sound": "engine_car", "seats": 4},
	"kronos": {"name": "Кронос Люкс", "kind": "car", "cls": "sedan", "price": 68000, "mass": 1650.0, "power": 10500.0, "top": 235.0, "grip": 1.5,
		"drive": "awd", "len": 5.0, "wid": 1.92, "hgt": 1.48, "wr": 0.35, "style": "sedan", "sound": "engine_sport", "seats": 4},
	"grizzly": {"name": "Гризли SUV", "kind": "car", "cls": "suv", "price": 48000, "mass": 2100.0, "power": 11000.0, "top": 195.0, "grip": 1.35,
		"drive": "awd", "len": 4.9, "wid": 2.0, "hgt": 1.8, "wr": 0.4, "style": "suv", "sound": "engine_car", "seats": 4, "susp": 0.24},
	"ranger": {"name": "Рейнджер 4x4", "kind": "car", "cls": "offroad", "price": 39000, "mass": 1900.0, "power": 9500.0, "top": 170.0, "grip": 1.5,
		"drive": "awd", "len": 4.4, "wid": 1.95, "hgt": 1.9, "wr": 0.45, "style": "suv", "sound": "engine_truck", "seats": 4, "susp": 0.32},
	"farmer": {"name": "Фермер Пикап", "kind": "car", "cls": "pickup", "price": 28000, "mass": 1900.0, "power": 8800.0, "top": 175.0, "grip": 1.35,
		"drive": "rwd", "len": 5.2, "wid": 1.95, "hgt": 1.75, "wr": 0.4, "style": "pickup", "sound": "engine_truck", "seats": 2, "susp": 0.25},
	"bison": {"name": "Буйвол", "kind": "car", "cls": "muscle", "price": 54000, "mass": 1600.0, "power": 12500.0, "top": 225.0, "grip": 1.3,
		"drive": "rwd", "len": 4.8, "wid": 1.9, "hgt": 1.32, "wr": 0.35, "style": "coupe", "sound": "engine_sport", "seats": 2},
	"vesper": {"name": "Веспер GT", "kind": "car", "cls": "sport", "price": 115000, "mass": 1400.0, "power": 14000.0, "top": 265.0, "grip": 1.75,
		"drive": "rwd", "len": 4.5, "wid": 1.9, "hgt": 1.25, "wr": 0.34, "style": "sport", "sound": "engine_sport", "seats": 2, "downforce": 1.2},
	"strela": {"name": "Стрела R", "kind": "car", "cls": "sport", "price": 89000, "mass": 1300.0, "power": 12000.0, "top": 250.0, "grip": 1.7,
		"drive": "awd", "len": 4.3, "wid": 1.85, "hgt": 1.28, "wr": 0.33, "style": "sport", "sound": "engine_sport", "seats": 2, "downforce": 1.0},
	"phantom": {"name": "Фантом X", "kind": "car", "cls": "super", "price": 420000, "mass": 1450.0, "power": 19500.0, "top": 330.0, "grip": 2.0,
		"drive": "awd", "len": 4.6, "wid": 2.0, "hgt": 1.12, "wr": 0.35, "style": "super", "sound": "engine_super", "seats": 2, "downforce": 2.0},
	"volt": {"name": "Вольт RS (электро)", "kind": "car", "cls": "super", "price": 260000, "mass": 1900.0, "power": 18000.0, "top": 300.0, "grip": 1.9,
		"drive": "awd", "len": 4.8, "wid": 1.98, "hgt": 1.2, "wr": 0.36, "style": "super", "sound": "engine_car", "seats": 2, "downforce": 1.6},
	"courier": {"name": "Курьер (фургон)", "kind": "car", "cls": "van", "price": 26000, "mass": 2300.0, "power": 8200.0, "top": 150.0, "grip": 1.2,
		"drive": "rwd", "len": 5.3, "wid": 2.0, "hgt": 2.3, "wr": 0.36, "style": "van", "sound": "engine_truck", "seats": 2},
	"hauler": {"name": "Тягач (грузовик)", "kind": "car", "cls": "truck", "price": 70000, "mass": 7000.0, "power": 26000.0, "top": 120.0, "grip": 1.1,
		"drive": "rwd", "len": 8.5, "wid": 2.5, "hgt": 3.4, "wr": 0.5, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.25},
	"bus": {"name": "Городской автобус", "kind": "car", "cls": "bus", "price": 90000, "mass": 11000.0, "power": 34000.0, "top": 105.0, "grip": 1.1,
		"drive": "rwd", "len": 12.0, "wid": 2.55, "hgt": 3.1, "wr": 0.5, "style": "bus", "sound": "engine_truck", "seats": 2, "susp": 0.22},
	"taxi": {"name": "Такси", "kind": "car", "cls": "sedan", "price": 20000, "mass": 1400.0, "power": 7200.0, "top": 180.0, "grip": 1.4,
		"drive": "fwd", "len": 4.8, "wid": 1.85, "hgt": 1.48, "wr": 0.33, "style": "sedan", "sound": "engine_car", "seats": 4, "livery": "taxi"},
	"police": {"name": "Полиция", "kind": "car", "cls": "emergency", "price": 0, "mass": 1650.0, "power": 13000.0, "top": 240.0, "grip": 1.65,
		"drive": "awd", "len": 4.9, "wid": 1.9, "hgt": 1.5, "wr": 0.34, "style": "sedan", "sound": "engine_sport", "seats": 4, "livery": "police", "siren": true},
	"police_suv": {"name": "Полиция SUV", "kind": "car", "cls": "emergency", "price": 0, "mass": 2100.0, "power": 13500.0, "top": 210.0, "grip": 1.5,
		"drive": "awd", "len": 4.95, "wid": 2.0, "hgt": 1.8, "wr": 0.4, "style": "suv", "sound": "engine_truck", "seats": 4, "livery": "police", "siren": true, "susp": 0.24},
	"swat": {"name": "Спецназ", "kind": "car", "cls": "emergency", "price": 0, "mass": 4500.0, "power": 22000.0, "top": 170.0, "grip": 1.3,
		"drive": "awd", "len": 6.0, "wid": 2.3, "hgt": 2.5, "wr": 0.48, "style": "van", "sound": "engine_truck", "seats": 4, "livery": "swat", "siren": true, "armor": 2.5},
	"ambulance": {"name": "Скорая помощь", "kind": "car", "cls": "emergency", "price": 0, "mass": 3200.0, "power": 13000.0, "top": 170.0, "grip": 1.3,
		"drive": "rwd", "len": 6.0, "wid": 2.2, "hgt": 2.6, "wr": 0.42, "style": "van", "sound": "engine_truck", "seats": 2, "livery": "ambulance", "siren": true},
	"tow": {"name": "Эвакуатор", "kind": "car", "cls": "truck", "price": 0, "mass": 5200.0, "power": 21000.0, "top": 135.0, "grip": 1.2,
		"drive": "rwd", "len": 7.4, "wid": 2.4, "hgt": 2.9, "wr": 0.46, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.24, "bed": "tow"},
	"garbage": {"name": "Мусоровоз", "kind": "car", "cls": "truck", "price": 0, "mass": 9000.0, "power": 27000.0, "top": 105.0, "grip": 1.1,
		"drive": "rwd", "len": 8.6, "wid": 2.5, "hgt": 3.5, "wr": 0.5, "style": "truck", "sound": "engine_truck", "seats": 2, "susp": 0.24, "bed": "garbage"},
	"armored": {"name": "Бронированный внедорожник", "kind": "car", "cls": "suv", "price": 0, "mass": 3500.0, "power": 16000.0, "top": 185.0, "grip": 1.4,
		"drive": "awd", "len": 5.2, "wid": 2.1, "hgt": 1.9, "wr": 0.42, "style": "suv", "sound": "engine_truck", "seats": 4, "armor": 3.0, "susp": 0.24},
	# --- two wheelers ---
	"skat": {"name": "Скат 600", "kind": "bike", "cls": "moto", "price": 18000, "mass": 220.0, "power": 4200.0, "top": 230.0, "grip": 1.6,
		"drive": "rwd", "len": 2.1, "wid": 0.7, "hgt": 1.1, "wr": 0.32, "style": "moto", "sound": "engine_moto", "seats": 1},
	"chopper": {"name": "Чоппер", "kind": "bike", "cls": "moto", "price": 24000, "mass": 300.0, "power": 4300.0, "top": 185.0, "grip": 1.4,
		"drive": "rwd", "len": 2.4, "wid": 0.8, "hgt": 1.1, "wr": 0.34, "style": "chopper", "sound": "engine_moto", "seats": 1},
	"bmx": {"name": "Велосипед", "kind": "bike", "cls": "bicycle", "price": 600, "mass": 90.0, "power": 700.0, "top": 40.0, "grip": 1.4,
		"drive": "rwd", "len": 1.7, "wid": 0.6, "hgt": 1.0, "wr": 0.33, "style": "bicycle", "sound": "bicycle", "seats": 1},
	# --- water ---
	"mako": {"name": "Катер «Мако»", "kind": "boat", "cls": "boat", "price": 65000, "mass": 1400.0, "power": 16000.0, "top": 95.0,
		"len": 7.0, "wid": 2.5, "hgt": 1.4, "style": "boat", "sound": "engine_boat", "seats": 2},
	"jetski": {"name": "Гидроцикл", "kind": "boat", "cls": "boat", "price": 15000, "mass": 350.0, "power": 6000.0, "top": 85.0,
		"len": 3.0, "wid": 1.2, "hgt": 1.0, "style": "jetski", "sound": "engine_moto", "seats": 1},
	"police_boat": {"name": "Полицейский катер", "kind": "boat", "cls": "boat", "price": 0, "mass": 1800.0, "power": 19000.0, "top": 100.0,
		"len": 8.0, "wid": 2.7, "hgt": 1.6, "style": "boat", "sound": "engine_boat", "seats": 2, "livery": "police", "siren": true},
	# --- air ---
	"kolibri": {"name": "Вертолёт «Колибри»", "kind": "heli", "cls": "heli", "price": 380000, "mass": 1500.0, "power": 1.0, "top": 260.0,
		"len": 9.0, "wid": 2.2, "hgt": 2.8, "style": "heli", "sound": "engine_heli", "seats": 2},
	"police_heli": {"name": "Полицейский вертолёт", "kind": "heli", "cls": "heli", "price": 0, "mass": 1600.0, "power": 1.0, "top": 260.0,
		"len": 9.5, "wid": 2.3, "hgt": 2.9, "style": "heli", "sound": "engine_heli", "seats": 2, "livery": "police"},
	"albatros": {"name": "Самолёт «Альбатрос»", "kind": "plane", "cls": "plane", "price": 650000, "mass": 1100.0, "power": 9500.0, "top": 320.0,
		"len": 9.0, "wid": 11.0, "hgt": 2.8, "style": "plane", "sound": "engine_plane", "seats": 2},
}
const PALETTE := [Color(0.75, 0.08, 0.08), Color(0.05, 0.05, 0.06), Color(0.92, 0.92, 0.94), Color(0.55, 0.57, 0.6), Color(0.1, 0.22, 0.55),
	Color(0.08, 0.35, 0.18), Color(0.9, 0.55, 0.1), Color(0.95, 0.8, 0.15), Color(0.35, 0.1, 0.35), Color(0.15, 0.4, 0.6), Color(0.45, 0.3, 0.2), Color(0.6, 0.62, 0.65)]
const TRAFFIC_COMMON := ["mirado", "mirado", "bee", "bee", "kronos", "grizzly", "farmer", "courier", "taxi", "bison", "ranger"]
const TRAFFIC_RICH := ["kronos", "vesper", "strela", "grizzly", "phantom", "volt", "kronos"]
const TRAFFIC_POOR := ["bee", "mirado", "farmer", "courier", "bee", "bison", "chopper"]

static var _cache := {}

static func spec(id: String) -> Dictionary:
	return MODELS.get(id, MODELS["mirado"])

static func paint_mat() -> ShaderMaterial:
	if not _cache.has("paint"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/vehicle_paint.gdshader")
		m.set_shader_parameter("noise_tex", Mats.tex("noise"))
		_cache["paint"] = m
	return _cache["paint"]

static func lights_mat() -> ShaderMaterial:
	if not _cache.has("lights"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/vehicle_lights.gdshader")
		_cache["lights"] = m
	return _cache["lights"]

static func glass_mat() -> StandardMaterial3D:
	if not _cache.has("glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.06, 0.08, 0.1, 0.82)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.9
		m.roughness = 0.04
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_cache["glass"] = m
	return _cache["glass"]

## Returns {body: ArrayMesh (paint+glass+lights surfaces), wheel: ArrayMesh, wheels: [[pos, steer, drive, radius]], seat: Vector3, extra:{}}
static func build(id: String) -> Dictionary:
	if _cache.has("m_" + id):
		return _cache["m_" + id]
	var s := spec(id)
	var res := {}
	match String(s["kind"]):
		"car": res = _car(s)
		"bike": res = _bike(s)
		"boat": res = _boat(s)
		"heli": res = _heli(s)
		"plane": res = _plane(s)
	_cache["m_" + id] = res
	return res

static func _part(mb: MeshBuilder, part: int, secondary := false) -> void:
	mb.col = Color(part / 10.0, 1.0 if secondary else 0.0, 0, 1)

static func _profile(style: String, L: float, H: float, clearance: float) -> Dictionary:
	## returns {lower: PackedVector2Array (x fwd, y up), cabin: PackedVector2Array, belt: float}
	var r := L * 0.5
	var c := clearance
	var belt := c + (H - c) * 0.5
	var lower: PackedVector2Array
	var cabin: PackedVector2Array
	match style:
		"sport", "super":
			belt = c + (H - c) * 0.48
			lower = PackedVector2Array([Vector2(-r, c + 0.1), Vector2(r - 0.15, c), Vector2(r, c + 0.18), Vector2(r - 0.2, belt - 0.12),
				Vector2(0.25 * L, belt), Vector2(-r + 0.1, belt + 0.05), Vector2(-r, belt - 0.1)])
			cabin = PackedVector2Array([Vector2(-0.3 * L, belt), Vector2(0.22 * L, belt), Vector2(0.02 * L, H), Vector2(-0.2 * L, H - 0.02)])
			if style == "super":
				cabin = PackedVector2Array([Vector2(-0.28 * L, belt), Vector2(0.2 * L, belt), Vector2(-0.02 * L, H), Vector2(-0.2 * L, H - 0.03)])
		"coupe":
			lower = PackedVector2Array([Vector2(-r, c + 0.08), Vector2(r - 0.1, c), Vector2(r, c + 0.25), Vector2(r - 0.05, belt),
				Vector2(-r + 0.05, belt + 0.03), Vector2(-r, belt - 0.15)])
			cabin = PackedVector2Array([Vector2(-0.3 * L, belt), Vector2(0.12 * L, belt), Vector2(-0.04 * L, H), Vector2(-0.24 * L, H)])
		"hatch":
			lower = PackedVector2Array([Vector2(-r, c + 0.05), Vector2(r - 0.1, c), Vector2(r, c + 0.25), Vector2(r - 0.15, belt),
				Vector2(-r, belt + 0.02)])
			cabin = PackedVector2Array([Vector2(-r + 0.05, belt), Vector2(0.2 * L, belt), Vector2(0.02 * L, H), Vector2(-r + 0.2, H - 0.03)])
		"suv":
			belt = c + (H - c) * 0.52
			lower = PackedVector2Array([Vector2(-r, c + 0.05), Vector2(r - 0.1, c), Vector2(r, c + 0.35), Vector2(r - 0.08, belt),
				Vector2(-r, belt + 0.02)])
			cabin = PackedVector2Array([Vector2(-r + 0.08, belt), Vector2(0.25 * L, belt), Vector2(0.12 * L, H), Vector2(-r + 0.12, H)])
		"pickup":
			belt = c + (H - c) * 0.55
			lower = PackedVector2Array([Vector2(-r, c + 0.05), Vector2(r - 0.1, c), Vector2(r, c + 0.35), Vector2(r - 0.08, belt),
				Vector2(-r, belt)])
			cabin = PackedVector2Array([Vector2(-0.05 * L, belt), Vector2(0.24 * L, belt), Vector2(0.12 * L, H), Vector2(-0.04 * L, H)])
		"van":
			belt = c + (H - c) * 0.45
			lower = PackedVector2Array([Vector2(-r, c), Vector2(r - 0.1, c), Vector2(r, c + 0.4), Vector2(r - 0.05, belt), Vector2(-r, belt)])
			cabin = PackedVector2Array([Vector2(-r, belt), Vector2(r - 0.15, belt), Vector2(r - 0.55, H), Vector2(-r, H)])
		"truck", "bus":
			belt = c + (H - c) * 0.42
			lower = PackedVector2Array([Vector2(-r, c), Vector2(r, c), Vector2(r, belt), Vector2(-r, belt)])
			cabin = PackedVector2Array([Vector2(-r, belt), Vector2(r, belt), Vector2(r - 0.15, H), Vector2(-r, H)])
		_:  # sedan
			lower = PackedVector2Array([Vector2(-r, c + 0.08), Vector2(r - 0.1, c), Vector2(r, c + 0.22), Vector2(r - 0.1, belt - 0.03),
				Vector2(0.28 * L, belt), Vector2(-r + 0.05, belt + 0.03), Vector2(-r, belt - 0.12)])
			cabin = PackedVector2Array([Vector2(-0.3 * L, belt), Vector2(0.2 * L, belt), Vector2(0.06 * L, H), Vector2(-0.2 * L, H)])
	return {"lower": lower, "cabin": cabin, "belt": belt}

static func _ccw(p: PackedVector2Array) -> PackedVector2Array:
	var a := 0.0
	for i in p.size():
		var q := p[i]
		var w := p[(i + 1) % p.size()]
		a += q.x * w.y - w.x * q.y
	if a < 0.0:
		p.reverse()
	return p

## extrude profile (x fwd -> -Z) across width
static func _extrude(mb: MeshBuilder, prof: PackedVector2Array, w: float, inset: float) -> void:
	var start := mb.vcount()
	mb.add_extruded_profile(_ccw(prof), -w * 0.5, w * 0.5, inset)
	# map profile space (x fwd, y up, z across) -> vehicle space (x right, y up, -z fwd)
	for i in range(start, mb.verts.size()):
		var v := mb.verts[i]
		mb.verts[i] = Vector3(v.z, v.y, -v.x)
		var n := mb.norms[i]
		mb.norms[i] = Vector3(n.z, n.y, -n.x)

static func _car(s: Dictionary) -> Dictionary:
	var L: float = s["len"]
	var W: float = s["wid"]
	var H: float = s["hgt"]
	var wr: float = s["wr"]
	var style: String = s["style"]
	var livery: String = s.get("livery", "")
	var clearance := wr * 0.75
	var pr := _profile(style, L, H, clearance)
	var paint := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	var belt: float = pr["belt"]
	# lower body
	_part(paint, 0, false)
	var start := paint.vcount()
	_extrude(paint, pr["lower"], W, 0.0)
	if livery == "police" or livery == "ambulance":
		for i in range(start, paint.vcount()):
			var v := paint.verts[i]
			if absf(v.z) < L * 0.22 and v.y > clearance + 0.1:
				paint.cols[i] = Color(0, 1, 0, 1)
	# cabin: glass greenhouse + painted roof
	var cab: PackedVector2Array = pr["cabin"]
	var cw := W * (0.86 if style not in ["truck", "bus", "van"] else 0.98)
	_extrude(glass, cab, cw, 0.02 if style not in ["truck", "bus", "van"] else 0.0)
	var roof_y := H
	var top_pts := []
	for p in cab:
		if p.y > H - 0.06:
			top_pts.append(p)
	if top_pts.size() >= 2:
		var x0 := minf(top_pts[0].x, top_pts[1].x)
		var x1 := maxf(top_pts[0].x, top_pts[1].x)
		_part(paint, 0, livery == "police")
		paint.add_box(Vector3(-cw * 0.5 + 0.03, H - 0.02, -x1 - 0.02), Vector3(cw * 0.5 - 0.03, H + 0.04, -x0 + 0.02))
	if style in ["truck", "bus", "van"]:
		# boxy: mostly painted with window band
		_part(paint, 0, livery == "ambulance")
		paint.add_box(Vector3(-W * 0.5, belt + (H - belt) * 0.7, -L * 0.5 + 0.02), Vector3(W * 0.5, H, L * 0.5 - (0.6 if style != "bus" else 0.1)))
		if style == "truck":
			_part(paint, 0, true)
			match String(s.get("bed", "")):
				"tow":
					# flatbed + boom with a hook at the back, amber beacon on the cab
					paint.add_box(Vector3(-W * 0.5, clearance + 0.55, -L * 0.5 + 2.6), Vector3(W * 0.5, clearance + 0.8, L * 0.5 - 0.2))
					_part(paint, 1)
					paint.add_box(Vector3(-0.25, clearance + 0.8, L * 0.5 - 1.6), Vector3(0.25, clearance + 2.6, L * 0.5 - 1.1))
					paint.add_box(Vector3(-0.18, clearance + 2.2, L * 0.5 - 1.5), Vector3(0.18, clearance + 2.5, L * 0.5 + 0.6))
					paint.add_box(Vector3(-0.05, clearance + 1.0, L * 0.5 + 0.45), Vector3(0.05, clearance + 2.2, L * 0.5 + 0.55))
					paint.add_box(Vector3(-0.3, clearance + 0.85, L * 0.5 + 0.35), Vector3(0.3, clearance + 1.05, L * 0.5 + 0.65))
					lights.col = Color(0.4, 0, 0)
					lights.add_box(Vector3(-0.6, H + 0.02, -L * 0.5 + 1.0), Vector3(-0.15, H + 0.18, -L * 0.5 + 1.25))
					lights.col = Color(0.6, 0, 0)
					lights.add_box(Vector3(0.15, H + 0.02, -L * 0.5 + 1.0), Vector3(0.6, H + 0.18, -L * 0.5 + 1.25))
				"garbage":
					paint.add_box(Vector3(-W * 0.5, clearance + 0.1, -L * 0.5 + 2.5), Vector3(W * 0.5, H + 0.5, L * 0.5 - 1.2))
					_part(paint, 1)
					paint.add_box(Vector3(-W * 0.5 + 0.05, clearance + 0.3, L * 0.5 - 1.2), Vector3(W * 0.5 - 0.05, H + 0.2, L * 0.5 + 0.1))
					_part(paint, 0, false)
					paint.add_box(Vector3(-W * 0.5 - 0.02, clearance + 0.9, -L * 0.5 + 2.6), Vector3(W * 0.5 + 0.02, clearance + 1.2, L * 0.5 - 1.3))
				_:
					paint.add_box(Vector3(-W * 0.5, clearance + 0.1, -L * 0.5 + 2.4), Vector3(W * 0.5, H + 0.4, L * 0.5))
	# bumpers & trim
	_part(paint, 1)
	paint.add_box(Vector3(-W * 0.5 - 0.02, clearance, -L * 0.5 - 0.06), Vector3(W * 0.5 + 0.02, clearance + 0.16, -L * 0.5 + 0.25))
	paint.add_box(Vector3(-W * 0.5 - 0.02, clearance, L * 0.5 - 0.25), Vector3(W * 0.5 + 0.02, clearance + 0.16, L * 0.5 + 0.06))
	paint.add_box(Vector3(-W * 0.5 - 0.03, clearance + 0.02, -L * 0.3), Vector3(-W * 0.5 + 0.01, clearance + 0.12, L * 0.3))
	paint.add_box(Vector3(W * 0.5 - 0.01, clearance + 0.02, -L * 0.3), Vector3(W * 0.5 + 0.03, clearance + 0.12, L * 0.3))
	# grille
	paint.add_box(Vector3(-W * 0.25, clearance + 0.18, -L * 0.5 - 0.02), Vector3(W * 0.25, clearance + 0.32, -L * 0.5 + 0.05))
	# mirrors
	_part(paint, 0)
	for sd: float in [-1.0, 1.0]:
		paint.add_box(Vector3(sd * (cw * 0.5) - 0.06 + sd * 0.1, belt + 0.05, -L * 0.18), Vector3(sd * (cw * 0.5) + 0.06 + sd * 0.1, belt + 0.16, -L * 0.18 + 0.1))
	# wheel arches (dark) to hide the wheel tops
	_part(paint, 1)
	var wb := L * (0.62 if style not in ["bus", "truck"] else 0.66)
	var wx := W * 0.5 - wr * 0.55
	var axles := [-wb * 0.5, wb * 0.5]
	if style == "truck" or style == "bus":
		axles = [-wb * 0.5, wb * 0.35, wb * 0.5]
	for az in axles:
		for sd2: float in [-1.0, 1.0]:
			paint.add_box(Vector3(sd2 * (W * 0.5) - 0.02 * sd2 - (0.04 if sd2 < 0 else 0.0), wr * 1.75, az - wr * 1.05), Vector3(sd2 * (W * 0.5) + (0.04 if sd2 > 0 else 0.0), wr * 1.9, az + wr * 1.05))
	# lights: head (front = -Z), tail, indicators, reverse
	var fz := -L * 0.5 - 0.03
	var rz := L * 0.5 + 0.03
	var ly := clearance + 0.38 if style not in ["truck", "bus", "van"] else clearance + 0.5
	for sd3: float in [-1.0, 1.0]:
		lights.col = Color(0.0, 0, 0)
		lights.add_box(Vector3(sd3 * W * 0.36 - 0.17, ly - 0.06, fz), Vector3(sd3 * W * 0.36 + 0.17, ly + 0.06, fz + 0.06))
		lights.col = Color(0.2, 0, 0)
		lights.add_box(Vector3(sd3 * W * 0.38 - 0.16, ly - 0.05, rz - 0.06), Vector3(sd3 * W * 0.38 + 0.16, ly + 0.07, rz))
		lights.col = Color(0.4 if sd3 < 0 else 0.6, 0, 0)
		lights.add_box(Vector3(sd3 * W * 0.47 - 0.05, ly - 0.05, fz + 0.02), Vector3(sd3 * W * 0.47 + 0.05, ly + 0.05, fz + 0.08))
		lights.add_box(Vector3(sd3 * W * 0.47 - 0.05, ly - 0.05, rz - 0.08), Vector3(sd3 * W * 0.47 + 0.05, ly + 0.05, rz - 0.02))
		lights.col = Color(0.8, 0, 0)
		lights.add_box(Vector3(sd3 * W * 0.22 - 0.06, ly - 0.04, rz - 0.05), Vector3(sd3 * W * 0.22 + 0.06, ly + 0.03, rz))
	if s.get("siren", false):
		var by := H + 0.04
		var bz := -L * 0.05
		if style in ["van"]:
			by = H
			bz = -L * 0.4
		lights.col = Color(1.0, 0.0, 0)
		lights.add_box(Vector3(-0.55, by, bz - 0.12), Vector3(-0.05, by + 0.13, bz + 0.12))
		lights.col = Color(1.0, 1.0, 0)
		lights.add_box(Vector3(0.05, by, bz - 0.12), Vector3(0.55, by + 0.13, bz + 0.12))
	if livery == "taxi":
		_part(paint, 0, true)
		paint.add_box(Vector3(-0.25, H + 0.04, -0.1), Vector3(0.25, H + 0.22, 0.1))
	var mesh := paint.commit(null, paint_mat())
	glass.commit(mesh, glass_mat())
	lights.commit(mesh, lights_mat())
	# wheels
	var wheels := []
	for i in axles.size():
		var az2: float = axles[i]
		for sd4: float in [-1.0, 1.0]:
			wheels.append({"pos": Vector3(sd4 * wx, wr + 0.12, az2), "steer": i == 0, "drive": (s["drive"] == "awd") or (s["drive"] == "fwd" and i == 0) or (s["drive"] == "rwd" and i > 0),
				"r": wr})
	var res := {"body": mesh, "wheel": _wheel_mesh(wr, wr * 0.75), "wheels": wheels, "seat": Vector3(-W * 0.22, clearance + 0.1, -L * 0.05 + (0.0 if style not in ["bus", "truck"] else -L * 0.35)),
		"exit": Vector3(-W * 0.5 - 0.9, 0.3, -L * 0.05), "size": Vector3(W, H - clearance, L), "center_y": clearance + (H - clearance) * 0.5,
		"lod": _lod_mesh(s, pr, clearance, axles, wr), "head_y": ly}
	return res

static func _lod_mesh(s: Dictionary, pr: Dictionary, clearance: float, axles: Array, wr: float) -> ArrayMesh:
	## low-detail: body + cabin as two boxes + static wheel boxes, single surface
	var mb := MeshBuilder.new()
	var L: float = s["len"]
	var W: float = s["wid"]
	var H: float = s["hgt"]
	_part(mb, 0)
	mb.add_box(Vector3(-W * 0.5, clearance, -L * 0.5), Vector3(W * 0.5, float(pr["belt"]), L * 0.5))
	_part(mb, 5)
	mb.add_box(Vector3(-W * 0.42, float(pr["belt"]), -L * 0.22), Vector3(W * 0.42, H, L * 0.22))
	_part(mb, 3)
	for az in axles:
		for sd: float in [-1.0, 1.0]:
			mb.add_box(Vector3(sd * W * 0.5 - 0.15, 0.0, float(az) - wr), Vector3(sd * W * 0.5 + 0.15, wr * 2.0, float(az) + wr))
	return mb.commit(null, paint_mat())

static func _wheel_mesh(r: float, w: float) -> ArrayMesh:
	var key := "wheel_%.2f_%.2f" % [r, w]
	if _cache.has(key):
		return _cache[key]
	# ~70 triangles (was 280): 10-sided tyre, rim discs, 3 spokes on each face
	var mb := MeshBuilder.new()
	_part(mb, 3)
	mb.add_cylinder(Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0), r, r, 10, false)
	_part(mb, 4)
	mb.add_cylinder(Vector3(w * 0.5, 0, 0), Vector3(w * 0.5 + 0.01, 0, 0), r * 0.62, r * 0.62, 8, true)
	mb.add_cylinder(Vector3(-w * 0.5 - 0.01, 0, 0), Vector3(-w * 0.5, 0, 0), r * 0.62, r * 0.62, 8, true)
	for k in 3:
		var a := TAU * k / 3.0
		for sx: float in [1.0, -1.0]:
			var x := sx * (w * 0.5 + 0.015)
			var dir := Vector3(0, cos(a), sin(a)) * r * 0.58
			var side := Vector3(0, -sin(a), cos(a)) * 0.03
			mb.add_quad(Vector3(x, 0, 0) - side, Vector3(x, 0, 0) + side, Vector3(x, 0, 0) + dir + side, Vector3(x, 0, 0) + dir - side, Vector3(sx, 0, 0))
	var m := mb.commit(null, paint_mat())
	_cache[key] = m
	return m

static func _bike(s: Dictionary) -> Dictionary:
	var L: float = s["len"]
	var wr: float = s["wr"]
	var style: String = s["style"]
	var mb := MeshBuilder.new()
	var lights := MeshBuilder.new()
	var y := wr + 0.1
	var fz := -L * 0.5 + wr
	var rz := L * 0.5 - wr
	if style == "bicycle":
		_part(mb, 0)
		var seat := Vector3(0, y + 0.55, rz * 0.2)
		var bb := Vector3(0, y + 0.05, 0.05)
		var head := Vector3(0, y + 0.6, fz + 0.12)
		mb.add_cylinder(Vector3(0, y, rz), bb, 0.025, 0.025, 6)
		mb.add_cylinder(bb, seat, 0.025, 0.025, 6)
		mb.add_cylinder(seat, head, 0.025, 0.025, 6)
		mb.add_cylinder(bb, head, 0.03, 0.03, 6)
		mb.add_cylinder(head, Vector3(0, y, fz), 0.022, 0.022, 6)
		mb.add_cylinder(Vector3(0, y, rz), seat, 0.02, 0.02, 6)
		_part(mb, 1)
		mb.add_box(Vector3(-0.08, seat.y, seat.z - 0.12), Vector3(0.08, seat.y + 0.05, seat.z + 0.1))
		mb.add_box(Vector3(-0.3, head.y + 0.1, head.z - 0.03), Vector3(0.3, head.y + 0.14, head.z + 0.03))
	else:
		_part(mb, 1)
		mb.add_cylinder(Vector3(0, y + 0.1, rz), Vector3(0, y + 0.25, 0.0), 0.06, 0.06, 6)
		mb.add_cylinder(Vector3(0, y + 0.6, fz + 0.15), Vector3(0, y, fz), 0.04, 0.04, 6)
		_part(mb, 2)
		mb.add_box(Vector3(-0.18, y, -0.3), Vector3(0.18, y + 0.35, 0.25))   # engine
		_part(mb, 0)
		mb.add_sphere(Vector3(0, y + 0.55, -0.15), Vector3(0.2, 0.15, 0.35), 10, 6)  # tank
		if style == "moto":
			mb.add_box(Vector3(-0.22, y + 0.35, fz - 0.05), Vector3(0.22, y + 0.75, fz + 0.45))  # fairing
			mb.add_box(Vector3(-0.15, y + 0.4, rz - 0.4), Vector3(0.15, y + 0.62, rz + 0.1))   # tail
		_part(mb, 1)
		mb.add_box(Vector3(-0.15, y + 0.55, 0.05), Vector3(0.15, y + 0.65, 0.55))   # seat
		mb.add_box(Vector3(-0.35, y + 0.72, fz + 0.15), Vector3(0.35, y + 0.76, fz + 0.2))  # handlebar
		lights.col = Color(0, 0, 0)
		lights.add_box(Vector3(-0.08, y + 0.55, fz - 0.1), Vector3(0.08, y + 0.65, fz - 0.05))
		lights.col = Color(0.2, 0, 0)
		lights.add_box(Vector3(-0.07, y + 0.5, rz + 0.1), Vector3(0.07, y + 0.57, rz + 0.14))
	var mesh := mb.commit(null, paint_mat())
	lights.commit(mesh, lights_mat())
	var wheels := [{"pos": Vector3(0, wr + 0.12, fz), "steer": true, "drive": false, "r": wr},
		{"pos": Vector3(0, wr + 0.12, rz), "steer": false, "drive": true, "r": wr}]
	var tw := 0.12 if style != "bicycle" else 0.04
	return {"body": mesh, "wheel": _wheel_mesh(wr, tw), "wheels": wheels, "seat": Vector3(0, y + 0.05 if style != "bicycle" else y + 0.1, 0.2),
		"exit": Vector3(-0.9, 0.3, 0.0), "size": Vector3(0.6, 1.0, L), "center_y": y + 0.3, "lod": mesh, "head_y": y + 0.6}

static func _hull(mb: MeshBuilder, L: float, W: float, H: float) -> void:
	# deck outline (top view), bow at -Z
	var pts := []
	for k in 9:
		var t := float(k) / 8.0
		pts.append(Vector2(W * 0.5 * sin(t * PI * 0.5), -L * 0.5 + L * 0.35 * (1.0 - cos(t * PI * 0.5))))
	pts.append(Vector2(W * 0.5, L * 0.5))
	var outline := []
	for p in pts:
		outline.append(p)
	for i in range(pts.size() - 1, -1, -1):
		outline.append(Vector2(-pts[i].x, pts[i].y))
	var deck_y := H * 0.6
	var keel_y := -H * 0.4
	# sides: from deck outline down to a narrower keel outline
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		var top_a := Vector3(a.x, deck_y, a.y)
		var top_b := Vector3(b.x, deck_y, b.y)
		var bot_a := Vector3(a.x * 0.25, keel_y + (0.3 if a.y < -L * 0.3 else 0.0), a.y * 0.95)
		var bot_b := Vector3(b.x * 0.25, keel_y + (0.3 if b.y < -L * 0.3 else 0.0), b.y * 0.95)
		var n := (top_b - top_a).cross(bot_a - top_a).normalized()
		if n.dot(Vector3(a.x + b.x, 0, a.y + b.y)) < 0:
			n = -n
		mb.add_quad(top_a, top_b, bot_b, bot_a, n)
	# deck
	var c := Vector3(0, deck_y, 0)
	for i in outline.size():
		var a2: Vector2 = outline[i]
		var b2: Vector2 = outline[(i + 1) % outline.size()]
		mb.add_tri(c, Vector3(a2.x, deck_y, a2.y), Vector3(b2.x, deck_y, b2.y), Vector3.UP)

static func _boat(s: Dictionary) -> Dictionary:
	var L: float = s["len"]
	var W: float = s["wid"]
	var H: float = s["hgt"]
	var mb := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	_part(mb, 0, false)
	_hull(mb, L, W, H)
	_part(mb, 0, true)
	mb.add_box(Vector3(-W * 0.5, H * 0.45, -L * 0.1), Vector3(W * 0.5, H * 0.62, L * 0.5))
	if s["style"] == "boat":
		_part(mb, 5)
		mb.add_box(Vector3(-W * 0.35, H * 0.6, L * 0.05), Vector3(W * 0.35, H * 0.85, L * 0.4))
		glass.add_extruded_profile(PackedVector2Array([Vector2(0, 0), Vector2(0.8, 0), Vector2(0.2, 0.55), Vector2(0, 0.55)]), -W * 0.4, W * 0.4, 0.0)
		for i in glass.verts.size():
			var v := glass.verts[i]
			glass.verts[i] = Vector3(v.z, v.y + H * 0.6, -v.x - L * 0.05)
			var n := glass.norms[i]
			glass.norms[i] = Vector3(n.z, n.y, -n.x)
	else:
		_part(mb, 1)
		mb.add_box(Vector3(-0.15, H * 0.6, 0.0), Vector3(0.15, H * 0.85, L * 0.35))
		mb.add_box(Vector3(-0.4, H * 0.95, -0.35), Vector3(0.4, H * 1.0, -0.3))
	if s.get("siren", false):
		lights.col = Color(1, 0, 0)
		lights.add_box(Vector3(-0.4, H * 1.1, 0.0), Vector3(0.0, H * 1.2, 0.2))
		lights.col = Color(1, 1, 0)
		lights.add_box(Vector3(0.0, H * 1.1, 0.0), Vector3(0.4, H * 1.2, 0.2))
	lights.col = Color(0, 0, 0)
	lights.add_box(Vector3(-0.1, H * 0.6, -L * 0.5 + 0.2), Vector3(0.1, H * 0.66, -L * 0.5 + 0.3))
	var mesh := mb.commit(null, paint_mat())
	glass.commit(mesh, glass_mat())
	lights.commit(mesh, lights_mat())
	return {"body": mesh, "wheels": [], "seat": Vector3(0, H * 0.45, L * 0.2), "exit": Vector3(-W * 0.5 - 0.8, 0.8, 0), "size": Vector3(W, H, L),
		"center_y": 0.0, "lod": mesh, "head_y": H * 0.6}

static func _heli(s: Dictionary) -> Dictionary:
	var mb := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	_part(mb, 0)
	mb.add_sphere(Vector3(0, 1.4, 0.3), Vector3(1.05, 1.0, 1.9), 14, 8)
	mb.add_cylinder(Vector3(0, 1.6, 1.8), Vector3(0, 1.9, 6.5), 0.38, 0.16, 8)
	_part(mb, 0, true)
	mb.add_box(Vector3(-0.05, 1.7, 6.0), Vector3(0.05, 2.9, 6.7))
	_part(mb, 1)
	for sd: float in [-1.0, 1.0]:
		mb.add_box(Vector3(sd * 0.95 - 0.05, 0.0, -1.2), Vector3(sd * 0.95 + 0.05, 0.08, 1.8))
		mb.add_box(Vector3(sd * 0.85 - 0.04, 0.05, -0.6), Vector3(sd * 0.85 + 0.04, 0.6, -0.5))
		mb.add_box(Vector3(sd * 0.85 - 0.04, 0.05, 1.0), Vector3(sd * 0.85 + 0.04, 0.6, 1.1))
	mb.add_cylinder(Vector3(0, 2.3, 0.3), Vector3(0, 2.7, 0.3), 0.15, 0.15, 6)
	glass.add_sphere(Vector3(0, 1.55, -0.85), Vector3(0.9, 0.8, 0.95), 12, 6)
	lights.col = Color(1, 0, 0)
	lights.add_sphere(Vector3(0, 0.45, 0.3), Vector3(0.12, 0.12, 0.12), 6, 3)
	var mesh := mb.commit(null, paint_mat())
	glass.commit(mesh, glass_mat())
	lights.commit(mesh, lights_mat())
	var rotor := MeshBuilder.new()
	_part(rotor, 1)
	for k in 4:
		var a := TAU * k / 4.0
		rotor.add_box_t(Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 2.6, 0, -sin(a) * 2.6)), Vector3(5.2, 0.05, 0.25))
	var tail := MeshBuilder.new()
	_part(tail, 1)
	tail.add_box(Vector3(-0.04, -0.7, -0.08), Vector3(0.04, 0.7, 0.08))
	return {"body": mesh, "wheels": [], "seat": Vector3(-0.35, 0.95, -0.4), "exit": Vector3(-1.8, 0.2, 0.0), "size": Vector3(2.0, 2.0, 4.0),
		"center_y": 1.2, "lod": mesh, "rotor": rotor.commit(null, paint_mat()), "rotor_pos": Vector3(0, 2.75, 0.3),
		"tail_rotor": tail.commit(null, paint_mat()), "tail_pos": Vector3(0.15, 2.0, 6.5), "head_y": 1.0}

static func _plane(s: Dictionary) -> Dictionary:
	var mb := MeshBuilder.new()
	var glass := MeshBuilder.new()
	var lights := MeshBuilder.new()
	_part(mb, 0)
	mb.add_cylinder(Vector3(0, 1.5, -3.6), Vector3(0, 1.5, 1.5), 0.55, 0.62, 12)
	mb.add_cylinder(Vector3(0, 1.5, 1.5), Vector3(0, 1.75, 5.0), 0.62, 0.16, 12)
	mb.add_sphere(Vector3(0, 1.5, -3.6), Vector3(0.55, 0.55, 0.6), 10, 6)
	_part(mb, 0, true)
	mb.add_box(Vector3(-5.5, 1.75, -1.3), Vector3(5.5, 1.85, 0.2))           # main wing (high wing)
	mb.add_box(Vector3(-1.9, 1.7, 4.2), Vector3(1.9, 1.76, 5.0))             # tailplane
	mb.add_box(Vector3(-0.05, 1.75, 4.1), Vector3(0.05, 3.1, 5.0))           # fin
	_part(mb, 1)
	for sd: float in [-1.0, 1.0]:
		mb.add_cylinder(Vector3(sd * 0.3, 1.1, -0.2), Vector3(sd * 1.0, 0.35, -0.2), 0.04, 0.04, 5)
	mb.add_cylinder(Vector3(0, 1.0, -2.8), Vector3(0, 0.35, -2.8), 0.04, 0.04, 5)
	glass.add_sphere(Vector3(0, 2.0, -1.9), Vector3(0.48, 0.35, 0.8), 10, 5)
	lights.col = Color(0, 0, 0)
	lights.add_box(Vector3(-5.2, 1.7, -1.35), Vector3(-4.9, 1.8, -1.3))
	lights.add_box(Vector3(4.9, 1.7, -1.35), Vector3(5.2, 1.8, -1.3))
	var mesh := mb.commit(null, paint_mat())
	glass.commit(mesh, glass_mat())
	lights.commit(mesh, lights_mat())
	var prop := MeshBuilder.new()
	_part(prop, 1)
	prop.add_box(Vector3(-0.08, -1.0, -0.03), Vector3(0.08, 1.0, 0.03))
	var wheels := [{"pos": Vector3(-1.0, 0.75, -0.2), "steer": false, "drive": false, "r": 0.3}, {"pos": Vector3(1.0, 0.75, -0.2), "steer": false, "drive": false, "r": 0.3},
		{"pos": Vector3(0, 0.75, -2.8), "steer": true, "drive": false, "r": 0.25}]
	return {"body": mesh, "wheel": _wheel_mesh(0.3, 0.15), "wheels": wheels, "seat": Vector3(0, 1.15, -1.8), "exit": Vector3(-1.6, 0.2, -1.5),
		"size": Vector3(2.0, 1.5, 9.0), "center_y": 1.4, "lod": mesh, "prop": prop.commit(null, paint_mat()), "prop_pos": Vector3(0, 1.5, -4.25), "head_y": 1.5}
