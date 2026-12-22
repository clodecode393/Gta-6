class_name LifePlaces
extends RefCounted
## Places of the LIFE & CITY systems on the finished map: cash machines, flats, houses, offices and garages for
## sale, businesses, sports grounds. Ordinary buildings get a door and an owner here - no geometry of the older
## map moves, so everything saved before stays where it was. Runs last, with its own random numbers.

const D := WorldGen.D
const BS := WorldGen.BS

## id, type, name, districts, building styles, wanted footprint (longest side, 0 = any), extra
const PLACES := [
	["studio_rust", "property", "Студия на Ржавой улице", [D.RUSTSIDE], [BS.BRICK, BS.APARTMENT, BS.PLAIN], {"price": 28000, "garage": 0, "kind": "studio"}],
	["flat_south", "property", "Квартира в Саут-Сайде", [D.SOUTHSIDE], [BS.APARTMENT, BS.BRICK, BS.PLAIN], {"price": 48000, "garage": 1, "kind": "flat"}],
	["flat_midtown", "property", "Квартира в Мидтауне", [D.MIDTOWN], [BS.APARTMENT, BS.BRICK, BS.PLAIN], {"price": 92000, "garage": 1, "kind": "flat"}],
	["house_town", "property", "Домик в Пуэбло-Секо", [D.TOWN], [BS.HOUSE, BS.PLAIN, BS.BRICK, BS.APARTMENT], {"price": 42000, "garage": 2, "kind": "house"}],
	["house_magnolia", "property", "Коттедж «Магнолия»", [D.SUBURBS], [BS.HOUSE], {"price": 138000, "garage": 2, "kind": "house"}],
	["house_garden", "property", "Дом с садом", [D.SUBURBS], [BS.HOUSE], {"price": 165000, "garage": 3, "kind": "house"}],
	["flat_lagoon", "property", "Апартаменты «Риф»", [D.ISLE_TOWN], [BS.APARTMENT, BS.PLAIN, BS.BRICK, BS.SHOP], {"price": 240000, "garage": 1, "kind": "flat"}],
	["loft_downtown", "property", "Лофт в Даунтауне", [D.DOWNTOWN], [BS.OFFICE, BS.GLASS], {"price": 310000, "garage": 2, "kind": "flat"}],
	["mansion_panorama", "property", "Особняк «Панорама»", [D.HILLS], [BS.HOUSE], {"price": 980000, "garage": 5, "kind": "mansion"}],
	["mansion_eldorado", "property", "Усадьба «Эльдорадо»", [D.HILLS], [BS.HOUSE], {"price": 2400000, "garage": 8, "kind": "mansion"}],
	["office_small", "office", "Офис над магазином", [D.SOUTHSIDE], [BS.BRICK, BS.PLAIN, BS.SHOP, BS.APARTMENT], {"price": 75000, "garage": 1, "kind": "office"}],
	["office_business", "office", "Офис в Деловом квартале", [D.BUSINESS], [BS.OFFICE, BS.GLASS], {"price": 320000, "garage": 2, "kind": "office"}],
	["office_hq", "office", "Штаб-квартира в Даунтауне", [D.DOWNTOWN], [BS.GLASS, BS.OFFICE], {"price": 1500000, "garage": 4, "kind": "office"}],
	["garage_rust", "garage", "Гаражный бокс на Ржавой", [D.RUSTSIDE], [BS.WAREHOUSE, BS.BRICK, BS.PLAIN, BS.SHOP], {"price": 18000, "garage": 2, "kind": "garage"}],
	["garage_south", "garage", "Гараж «Южный»", [D.SOUTHSIDE], [BS.PLAIN, BS.BRICK, BS.SHOP, BS.WAREHOUSE], {"price": 39000, "garage": 4, "kind": "garage"}],
	["garage_collection", "garage", "Подземный гараж «Коллекция»", [D.MIDTOWN], [BS.PLAIN, BS.SHOP, BS.APARTMENT, BS.BRICK], {"price": 190000, "garage": 10, "kind": "garage"}],
	["biz_cafe", "biz", "Кафе «Луна»", [D.MIDTOWN], [BS.SHOP, BS.PLAIN, BS.BRICK], {"price": 85000, "income": 1100, "biz": "cafe"}],
	["biz_market", "biz", "Магазин «Уголок»", [D.SOUTHSIDE], [BS.SHOP, BS.PLAIN, BS.BRICK], {"price": 52000, "income": 700, "biz": "market"}],
	["biz_service", "biz", "Автосервис «Гайка»", [D.RUSTSIDE], [BS.WAREHOUSE, BS.PLAIN, BS.BRICK, BS.SHOP], {"price": 140000, "income": 1800, "biz": "service"}],
	["biz_gym", "biz", "Фитнес-клуб «Титан»", [D.MIDTOWN, D.SOUTHSIDE], [BS.SHOP, BS.PLAIN, BS.BRICK], {"price": 165000, "income": 2100, "biz": "gym"}],
	["biz_delivery", "biz", "Доставка «Молния»", [D.SOUTHSIDE, D.RUSTSIDE], [BS.PLAIN, BS.BRICK, BS.SHOP, BS.WAREHOUSE], {"price": 98000, "income": 1300, "biz": "delivery"}],
	["fun_strike", "fun", "Развлекательный центр «Страйк»", [D.MIDTOWN], [BS.SHOP, BS.PLAIN, BS.BRICK], {}],
	["fun_south", "fun", "Боулинг «Южный»", [D.SOUTHSIDE], [BS.SHOP, BS.PLAIN, BS.BRICK], {}],
	["cafe_mia", "food", "Кофейня «У Мии»", [D.MIDTOWN], [BS.SHOP, BS.PLAIN, BS.BRICK], {"menu": "coffee"}],
	["cafe_beach", "food", "Ресторан «Маяк»", [D.MIDTOWN], [BS.SHOP, BS.PLAIN, BS.BRICK], {"menu": "fine", "east": true}],
	["cafe_isle", "food", "Рыбный ресторан «Порт»", [D.ISLE_TOWN], [BS.SHOP, BS.PLAIN, BS.BRICK, BS.APARTMENT], {"menu": "fish"}],
]
const KINDS := {"apt_downtown": "flat", "condo_beach": "flat", "safehouse_rustside": "flat", "motel_west": "house", "villa_island": "mansion",
	"house_palm": "house", "mansion_hills": "mansion", "villa_hills": "mansion"}
const ATMS := 34

## sports grounds: [cell of the park, what, name]. One quarter of the park, clear of trees and metro stairs
const COURTS := [
	[Vector2i(-2, 1), "basket", "Баскетбол в Центральном парке"], [Vector2i(-1, 2), "football", "Пенальти в Центральном парке"],
	[Vector2i(8, -4), "basket", "Площадка «Восточная»"], [Vector2i(-4, 7), "football", "Поле «Южное»"],
	[Vector2i(-14, 3), "basket", "Площадка в Палм-Вэлли"], [Vector2i(10, 9), "football", "Поле «Набережное»"]]

static func _courts(gen: WorldGen) -> void:
	for k in COURTS:
		var cell: Dictionary = gen.cells.get(k[0], {})
		if cell.is_empty() or String(cell["kind"]) != "park":
			continue
		var b: Rect2 = cell["build"]
		var size := Vector2(16, 15) if String(k[1]) == "basket" else Vector2(20, 18)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var c := b.get_center() + q * (b.size * 0.25 + Vector2(1.5, 1.5))
			var r := Rect2(c - size * 0.5, size)
			if not b.encloses(r):
				continue
			var free := true
			for p in gen.pois:
				free = free and not r.grow(6.0).has_point(Vector2(p["pos"].x, p["pos"].z))
			for e in gen.metro:
				free = free and not r.grow(7.0).has_point(Vector2(e["center"].x, e["center"].z))
			if free:
				cell["court"] = r
				break

static func define(gen: WorldGen) -> void:
	_courts(gen)
	var r := RandomNumberGenerator.new()
	r.seed = 20261
	for id in KINDS.keys():
		if gen.poi_by_id.has(id):
			gen.poi_by_id[id]["kind"] = KINDS[id]
	var by_d := {}
	for i in gen.buildings.size():
		var b: Dictionary = gen.buildings[i]
		if String(b["poi"]) != "":
			continue
		var d := int(b["district"])
		if not by_d.has(d):
			by_d[d] = []
		(by_d[d] as Array).append(i)
	for p in PLACES:
		var extra: Dictionary = (p[5] as Dictionary).duplicate()
		var bi := _pick(gen, r, by_d, p[3], p[4], bool(extra.get("east", false)))
		if bi < 0:
			push_warning("LifePlaces: no building for " + String(p[0]))
			continue
		_open(gen, bi, String(p[0]), String(p[1]), String(p[2]), extra)
	# after loading a game the player wakes up at the door of his home
	for q in gen.pois:
		if String(q["type"]) == "property" and not gen.spawn_points.has(String(q["id"])):
			var f: Vector2 = q.get("face", Vector2(0, 1))
			gen.spawn_points[String(q["id"])] = [(q["pos"] as Vector3) + Vector3(f.x, 0.4, f.y) * 2.5, float(q["yaw"])]
	_atms(gen, r, by_d)
	_parking_places(gen)

## the side of a building that looks at a street (its door goes there), and how far the street is
static func street_face(gen: WorldGen, b: Dictionary) -> Array:
	var rect: Rect2 = b["rect"]
	if b.has("face"):
		return [b["face"], 1.0]
	var cell: Dictionary = gen.cells.get(b["cell"], {})
	if cell.is_empty():
		return [Vector2(0, -1), 99.0]
	var s: Rect2 = cell["slab"]
	var roads: Array = cell["roads"]     # n, s, w, e
	var best := Vector2(0, -1)
	var bd := 1e9
	for o in [[Vector2(0, -1), rect.position.y - s.position.y, 0], [Vector2(0, 1), s.end.y - rect.end.y, 1],
			[Vector2(-1, 0), rect.position.x - s.position.x, 2], [Vector2(1, 0), s.end.x - rect.end.x, 3]]:
		if int(roads[int(o[2])]) >= 0 and float(o[1]) < bd:
			bd = float(o[1])
			best = o[0]
	return [best, bd]

## the entrance of an ordinary building: [foot of the door on the wall, the way it looks (Vector2), glass door?]
## or [] when the building has no street near enough (or it is a place with a door of its own)
static func street_door(gen: WorldGen, b: Dictionary) -> Array:
	if String(b["poi"]) != "" or b.has("podium") or int(b["style"]) in [WorldGen.BS.WAREHOUSE, WorldGen.BS.ROOF, WorldGen.BS.TILEROOF]:
		return []
	var rect: Rect2 = b["rect"]
	if minf(rect.size.x, rect.size.y) < 5.0:
		return []
	var f := street_face(gen, b)
	if float(f[1]) > (26.0 if b.has("lot") else 14.0):
		return []
	var fv: Vector2 = f[0]
	var c := rect.get_center()
	var q := Vector2(c.x + fv.x * rect.size.x * 0.5, c.y + fv.y * rect.size.y * 0.5)
	return [Vector3(q.x, float(b["y0"]), q.y), fv, int(b["style"]) in [WorldGen.BS.GLASS, WorldGen.BS.OFFICE, WorldGen.BS.SHOP]]

static func _pick(gen: WorldGen, r: RandomNumberGenerator, by_d: Dictionary, dists: Array, styles: Array, east := false) -> int:
	var list := []
	for d in dists:
		list.append_array(by_d.get(d, []))
	if list.is_empty():
		return -1
	for pass_n in 3:
		for k in 260:
			var bi: int = list[r.randi() % list.size()]
			var b: Dictionary = gen.buildings[bi]
			if String(b["poi"]) != "" or b.has("podium"):
				continue
			if pass_n == 0 and not int(b["style"]) in styles:
				continue
			var rect: Rect2 = b["rect"]
			if east and rect.position.x < 1500.0:
				continue
			if minf(rect.size.x, rect.size.y) < 7.0:
				continue
			var f := street_face(gen, b)
			if float(f[1]) > 14.0:
				continue
			# not wall to wall with another door
			var c := rect.get_center()
			var near := false
			for q in gen.pois:
				if absf((q["pos"] as Vector3).x - c.x) < 45.0 and absf((q["pos"] as Vector3).z - c.y) < 45.0:
					near = true
					break
			if near and pass_n < 2:
				continue
			return bi
	return -1

static func _open(gen: WorldGen, bi: int, id: String, type: String, name: String, extra: Dictionary) -> void:
	var b: Dictionary = gen.buildings[bi]
	var rect: Rect2 = b["rect"]
	var f: Vector2 = street_face(gen, b)[0]
	var c := rect.get_center()
	b["poi"] = id
	b["face"] = f
	var door := Vector2(c.x + f.x * rect.size.x * 0.5, c.y + f.y * rect.size.y * 0.5) + f * 1.2
	extra["building"] = bi
	extra["face"] = f
	extra["lot"] = b.get("lot", rect)
	gen.add_poi(id, type, name, Vector3(door.x, float(b["y0"]), door.y), atan2(f.x, f.y), extra)

static func _atms(gen: WorldGen, r: RandomNumberGenerator, by_d: Dictionary) -> void:
	var list := []
	for d in [D.DOWNTOWN, D.BUSINESS, D.MIDTOWN, D.RUSTSIDE, D.SOUTHSIDE, D.SUBURBS, D.TOWN, D.ISLE_TOWN]:
		list.append_array(by_d.get(d, []))
	atms_for(gen, r, list, ATMS, "atm_", "")

## `want` cash machines on the walls of the houses in the list, not near one another
static func atms_for(gen: WorldGen, r: RandomNumberGenerator, list: Array, want: int, prefix: String, isle: String) -> void:
	var n := 0
	for k in 2600:
		if n >= want or list.is_empty():
			break
		var b: Dictionary = gen.buildings[int(list[r.randi() % list.size()])]
		if b.has("podium") or int(b["style"]) == BS.HOUSE:
			continue
		var rect: Rect2 = b["rect"]
		var ff := street_face(gen, b)
		if float(ff[1]) > 12.0:
			continue
		var f: Vector2 = ff[0]
		var along := Vector2(-f.y, f.x)
		var half := (rect.size.x if absf(f.y) > 0.5 else rect.size.y) * 0.5
		if half < 5.5:
			continue
		var c := rect.get_center() + Vector2(f.x * rect.size.x * 0.5, f.y * rect.size.y * 0.5) + along * (half - 2.0)
		var p := Vector3(c.x, float(b["y0"]), c.y)
		var ok := true
		for q in gen.pois:
			var dq := (q["pos"] as Vector3).distance_to(p)
			if dq < (330.0 if String(q["type"]) == "atm" else 9.0):
				ok = false
				break
		if not ok or absf(gen.height_at(p.x + f.x * 1.5, p.z + f.y * 1.5) - p.y) > 0.5:
			continue
		var ex := {"face": f, "wall": p}
		if isle != "":
			ex["isle"] = isle
		gen.add_poi(prefix + str(n), "atm", "Банкомат", p + Vector3(f.x, 0, f.y) * 1.25, atan2(f.x, f.y), ex)
		n += 1

## two private places on every public car park
static func _parking_places(gen: WorldGen) -> void:
	for k in 6:
		var pk: Dictionary = gen.poi_by_id.get("parking_%d" % k, {})
		if pk.is_empty():
			continue
		var rect: Rect2 = pk["rect"]
		var y := (pk["pos"] as Vector3).y
		var q := Vector3(rect.position.x + 5.0, y, rect.position.y + 10.0)
		var cell_f := Vector2(0, 1)
		var stalls := [[Vector3(rect.position.x + 3.5, y, rect.position.y + 4.6), 0.0], [Vector3(rect.position.x + 6.5, y, rect.position.y + 4.6), 0.0]]
		gen.add_poi("place_%d" % k, "garage", "Личное место на парковке №%d" % (k + 1), q, 0.0, {"face": cell_f, "price": 6500 + k * 1500, "garage": 2, "kind": "garage",
			"open": true, "stalls": stalls, "lot": rect})
