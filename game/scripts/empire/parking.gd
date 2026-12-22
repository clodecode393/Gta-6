class_name Parking
extends RefCounted
## The player's private underground car park: a pavilion with car lifts on the plot, below it as many floors as he
## pays for, places bought in lots, colours, lamps, ceiling, markings, numbers, extras. Every car has its own place
## (rec["garage"] = "park_<plot>", rec["place"] = number); nobody else ever parks here.

## id: name, columns, places on a floor (4 rows), price of a floor, upkeep of a floor a day
const SIZES := {
	"s": ["Компактный", 10, 40, 420000, 160],
	"m": ["Средний", 18, 72, 780000, 270],
	"l": ["Большой", 30, 120, 1300000, 430],
	"xl": ["Мегапаркинг", 46, 184, 2100000, 640],
}
const SIZE_ORDER := ["s", "m", "l", "xl"]
const FLOORS_MAX := 20
const PAVILION := 380000
const PLACE_PRICE := 6500
## id: name, price, what it does
const EXTRAS := {
	"lift": ["Скоростной автолифт", 380000, "Сразу на любой этаж, без спусков по рампе"],
	"gates": ["Автоматические ворота", 90000, "Сами открываются перед вашей машиной"],
	"cctv": ["Видеонаблюдение", 120000, "Камеры на каждом этаже и мониторы у охраны"],
	"guard": ["Пост охраны", 60000, "Охранник на въезде, $240 в день"],
	"vip": ["Зал редких машин", 650000, "Отдельный зал с шестью подиумами и своим светом"],
	"show": ["Выставочный зал", 900000, "Четыре поворотных круга для гордости коллекции"],
}
const EXTRA_ORDER := ["lift", "gates", "cctv", "guard", "vip", "show"]
const VIP0 := 10000          # numbers of the places in the hall of rare cars, and on the turntables
const SHOW0 := 20000
const VIP_N := 6
const SHOW_N := 4
const WALLS := [["d8dadd", "Светло-серые"], ["f2f2ef", "Белые"], ["8f949b", "Бетон"], ["2b2e35", "Графит"], ["1f3a5a", "Синие"], ["6d2323", "Бордовые"], ["2f5a42", "Зелёные"], ["c9b38c", "Песочные"]]
const FLOORS := [["6f7378", "Серый бетон"], ["a9adb2", "Светлый наливной"], ["1c1d21", "Чёрный глянец"], ["25405e", "Синий"], ["2f5a42", "Зелёный"], ["7a1b1f", "Красный"], ["b9b2a4", "Песочный"], ["e4e4e2", "Белый глянец"]]
const LIGHTS := [["ffffff", "Нейтральный"], ["fff0d8", "Тёплый"], ["dbe9ff", "Холодный"], ["ffd9a0", "Янтарный"], ["c8a8ff", "Фиолетовый"], ["8fe8ff", "Бирюзовый"], ["ff9a9a", "Красный"]]
const CEILS := [["plain", "Бетон и трубы"], ["panel", "Гладкие панели"], ["dark", "Чёрный потолок"], ["hex", "Световые соты"], ["lines", "Линии света"]]
const DECORS := [["none", "Без украшений"], ["stripes", "Цветные полосы"], ["art", "Граффити"], ["plants", "Растения и дерево"], ["race", "Гоночный стиль"]]
const LAMPS := [["tubes", "Лампы над проездами"], ["cove", "Подсветка вдоль стен"], ["spots", "Прожектор над каждым местом"]]
const MARKS := ["ffffff", "ffb020", "f0d020", "ff6a00", "e02020", "3fa34d", "2bb5c8", "2a62d9", "8a4bd0", "ff4f8b"]
const GATES := [["center", "По центру"], ["left", "Слева"], ["right", "Справа"]]
const ARCHS := [["glass", "Стекло"], ["stone", "Камень"], ["metal", "Металл"], ["green", "Зелёный холм"]]

static func new_building(size := "s", floors := 1, places := 20, nm := "") -> Dictionary:
	return {"kind": "parking", "name": nm if nm != "" else "Моя коллекция", "size": size, "floors": floors, "places": places, "arch": "glass", "gate": "center",
		"look": {"wall": "d8dadd", "floor": "6f7378", "light": "ffffff", "power": 1.0, "ceil": "plain", "decor": "stripes", "mark": "ffb020", "lamps": "tubes", "numbers": true, "accent": "ffb020"},
		"rooms": [], "total": 0}

static func preset(_id: String) -> Dictionary:
	var b := new_building("m", 1, 48, "Подземный гараж «Саут»")
	b["arch"] = "stone"
	b["look"]["mark"] = "f0d020"
	return b

static func st(id: String) -> Dictionary:
	var s := Land.site(id)
	return s if String(s.get("kind", "")) == "parking" else {}

static func owned() -> Array:
	return Land.of_kind("parking")

## names for the garages of the game: "park_<plot>"
static func pid(id: String) -> String:
	return "park_" + id

static func of_pid(p: String) -> String:
	return p.substr(5) if p.begins_with("park_") else ""

static func size_row(b: Dictionary) -> Array:
	return SIZES.get(String(b.get("size", "s")), SIZES["s"])

static func per_floor(b: Dictionary) -> int:
	return int(size_row(b)[2])

static func has(b: Dictionary, x: String) -> bool:
	return x in (b.get("rooms", []) as Array)

static func max_places(b: Dictionary) -> int:
	return per_floor(b) * int(b["floors"])

static func capacity(id: String) -> int:
	var b := st(id)
	if b.is_empty():
		return 0
	return int(b["places"]) + (VIP_N if has(b, "vip") else 0) + (SHOW_N if has(b, "show") else 0)

static func building_cost(b: Dictionary) -> int:
	var c := PAVILION + int(size_row(b)[3]) * int(b["floors"]) + PLACE_PRICE * int(b["places"])
	for r in b["rooms"]:
		c += int(EXTRAS[r][1])
	return c

## deeper floors cost more to dig
static func floor_price(b: Dictionary, n: int) -> int:
	return int(float(size_row(b)[3]) * (1.0 + 0.04 * n))

static func price_new(size: String, floors: int, places: int) -> int:
	var b := new_building(size, floors, places)
	var c := PAVILION + PLACE_PRICE * places
	for k in floors:
		c += floor_price(b, k)
	return c

static func build(id: String, size: String, floors: int, places: int, nm := "") -> String:
	if not Land.owned(id):
		return "Сначала купите участок."
	if Land.kind_of(id) != "":
		return "Участок уже занят: сначала снесите старое здание."
	floors = clampi(floors, 1, FLOORS_MAX)
	places = clampi(places, 4, int(SIZES[size][2]) * floors)
	var c := price_new(size, floors, places)
	if not Game.spend(c, "Строительство подземного паркинга"):
		return "Не хватает денег: нужно $%s." % Life.fmt(c)
	Land.build(id, new_building(size, floors, places, nm))
	Progress.count("parkings")
	return ""

static func buy_places(id: String, n: int) -> String:
	var b := st(id)
	n = mini(n, max_places(b) - int(b["places"]))
	if n <= 0:
		return "На этих этажах свободной площади больше нет: постройте ещё этаж."
	if not Game.spend(PLACE_PRICE * n, "Паркинг: ещё %d мест" % n):
		return "Не хватает денег: нужно $%s." % Life.fmt(PLACE_PRICE * n)
	b["places"] = int(b["places"]) + n
	Land.changed(id)
	return ""

static func add_floor(id: String) -> String:
	var b := st(id)
	if int(b["floors"]) >= FLOORS_MAX:
		return "Глубже копать нельзя: %d этажей — предел." % FLOORS_MAX
	var c := floor_price(b, int(b["floors"]))
	if not Game.spend(c, "Паркинг: новый этаж"):
		return "Не хватает денег: нужно $%s." % Life.fmt(c)
	b["floors"] = int(b["floors"]) + 1
	Progress.add_xp(80, "biz")
	Land.changed(id)
	return ""

## wider floors: the cars keep their numbers
static func enlarge(id: String, size: String) -> String:
	var b := st(id)
	if SIZE_ORDER.find(size) <= SIZE_ORDER.find(String(b["size"])):
		return "Паркинг уже не меньше."
	var e := Land.can_leave(id)
	if e != "":
		return e
	var c := (int(SIZES[size][3]) - int(size_row(b)[3])) * int(b["floors"])
	if not Game.spend(c, "Паркинг: расширение этажей"):
		return "Не хватает денег: нужно $%s." % Life.fmt(c)
	b["size"] = size
	Land.changed(id)
	return ""

static func add_extra(id: String, x: String) -> String:
	var b := st(id)
	if not EXTRAS.has(x) or has(b, x):
		return "Это уже есть."
	if not Game.spend(int(EXTRAS[x][1]), "Паркинг: %s" % EXTRAS[x][0]):
		return "Не хватает денег: нужно $%s." % Life.fmt(int(EXTRAS[x][1]))
	(b["rooms"] as Array).append(x)
	Land.changed(id)
	return ""

static func set_look(id: String, key: String, v: Variant) -> void:
	var b := st(id)
	if key in ["arch", "gate"]:
		b[key] = v
	else:
		b["look"][key] = v
	Land.changed(id)

static func rename(id: String, nm: String) -> String:
	nm = nm.strip_edges().left(24)
	if nm.length() < 2:
		return "Слишком короткое название."
	st(id)["name"] = nm
	Land.changed(id)
	return ""

# ------------------------------------------------------------------ cars and places
static func cars(id: String) -> Array:
	return CarMarket.cars_in(pid(id))

static func car_at(id: String, place: int) -> Dictionary:
	for r in cars(id):
		if int(r.get("place", -1)) == place:
			return r
	return {}

static func valid(b: Dictionary, place: int) -> bool:
	return (place >= 0 and place < int(b["places"])) or (has(b, "vip") and place >= VIP0 and place < VIP0 + VIP_N) or (has(b, "show") and place >= SHOW0 and place < SHOW0 + SHOW_N)

static func free_place(id: String) -> int:
	var b := st(id)
	var used := {}
	for r in cars(id):
		used[int(r.get("place", -1))] = true
	for k in int(b["places"]):
		if not used.has(k):
			return k
	return -1

static func place_text(b: Dictionary, place: int) -> String:
	if place >= SHOW0:
		return "Выставка, круг %d" % (place - SHOW0 + 1)
	if place >= VIP0:
		return "VIP-зал, место %d" % (place - VIP0 + 1)
	return "Этаж −%d, место %d" % [place / per_floor(b) + 1, place + 1]

static func floor_of(b: Dictionary, place: int) -> int:
	return 0 if place >= VIP0 else place / per_floor(b)

## a car gets the wished place (if it is free) or the first free one; -1: no room
static func put(id: String, rec: Dictionary, place := -1) -> int:
	var b := st(id)
	if b.is_empty():
		return -1
	if place < 0 or not valid(b, place) or (not car_at(id, place).is_empty() and int(car_at(id, place)["id"]) != int(rec["id"])):
		place = int(rec["place"]) if String(rec.get("garage", "")) == pid(id) and valid(b, int(rec.get("place", -1))) else free_place(id)
	if place < 0:
		return -1
	rec["garage"] = pid(id)
	rec["place"] = place
	return place

## two cars change places, or one moves to a free one
static func move(id: String, rec: Dictionary, place: int) -> void:
	var other := car_at(id, place)
	if not other.is_empty() and int(other["id"]) != int(rec["id"]):
		other["place"] = int(rec.get("place", -1))
	rec["place"] = place

## after loading: every car has a valid place of its own
static func fix_places() -> void:
	for id: String in owned():
		var b := st(id)
		var used := {}
		for r in cars(id):
			var p := int(r.get("place", -1))
			if not valid(b, p) or used.has(p):
				r["place"] = -1
				p = free_place(id)
				if p < 0:
					r["garage"] = ""
					continue
				r["place"] = p
			used[p] = true

static func clear_out(id: String) -> void:
	for r in cars(id):
		r["garage"] = ""
		r.erase("place")

static func costs(b: Dictionary) -> int:
	return int(size_row(b)[4]) * int(b["floors"]) + (240 if has(b, "guard") else 0) + 60

static func daily() -> void:
	for id: String in owned():
		var b := st(id)
		b["total"] = int(b["total"]) - costs(b)
		Game.charge(costs(b), "Паркинг «%s»" % b["name"])

static func total_estimate() -> int:
	var t := 0
	for id: String in owned():
		t -= costs(st(id))
	return t
