class_name OwnCity
extends RefCounted
## The player's own city on the island of Hope in numbers: territory, streets, blocks, the people who move in, what they
## need, taxes and expenses. Saved in Game.life["mycity"]. How it looks: CityGround (streets and houses) and CityWorld.

const ID := "nova"
const I0 := -16                      # the first grid line of the town (see Isles.LIST)
const J0 := -77
const W := 12                        # blocks from west to east
const H := 9
const GATE := Vector2i(6, 9)         # the crossing where the road from the pier comes in
const FIRST := 7                     # the territory by the pier
const LAND := 12000000
const MORE := 9000000
const STREET := [90000, 190000]      # a street, an avenue
const KINDS := {
	"houses": {"name": "Коттеджи", "group": "home", "price": 380000, "up": 260, "h": 1.0, "res": 64, "jobs": 0, "from": 0, "text": "Тихий квартал с садами"},
	"flats": {"name": "Жилой квартал", "group": "home", "price": 1900000, "up": 1500, "h": 2.0, "res": 420, "jobs": 0, "from": 0, "text": "Многоэтажные дома с двором"},
	"tower": {"name": "Жилой небоскрёб", "group": "home", "price": 8200000, "up": 6800, "h": 4.0, "res": 1700, "jobs": 0, "from": 1500, "text": "Башня с видом на океан"},
	"shops": {"name": "Магазины", "group": "work", "price": 900000, "up": 650, "h": 1.0, "res": 0, "jobs": 100, "from": 0, "text": "Маркет, кафе и одежда: туда можно зайти"},
	"mall": {"name": "Торговый центр", "group": "work", "price": 6400000, "up": 5200, "h": 3.0, "res": 0, "jobs": 520, "from": 2000, "text": "Обслуживает 5000 жителей"},
	"office": {"name": "Офисы", "group": "work", "price": 3000000, "up": 1900, "h": 2.0, "res": 0, "jobs": 520, "from": 0, "text": "Деловой квартал средней высоты"},
	"sky": {"name": "Деловой небоскрёб", "group": "work", "price": 12500000, "up": 8200, "h": 4.0, "res": 0, "jobs": 2000, "from": 3000, "text": "Башня из стекла для больших компаний"},
	"works": {"name": "Технопарк", "group": "work", "price": 2400000, "up": 1500, "h": 2.0, "res": 0, "jobs": 460, "from": 0, "text": "Много рабочих мест, но рядом шумно"},
	"hotel": {"name": "Гостиница", "group": "work", "price": 4200000, "up": 2600, "h": 2.0, "res": 0, "jobs": 140, "from": 600, "text": "Туристы платят за номера"},
	"school": {"name": "Школа", "group": "care", "price": 1600000, "up": 2100, "h": 2.0, "res": 0, "jobs": 60, "from": 0, "text": "На 2500 жителей, 4 квартала вокруг"},
	"clinic": {"name": "Больница", "group": "care", "price": 3400000, "up": 4200, "h": 2.0, "res": 0, "jobs": 160, "from": 0, "text": "На 6000 жителей, 5 кварталов вокруг"},
	"police": {"name": "Полиция", "group": "care", "price": 1500000, "up": 1900, "h": 1.0, "res": 0, "jobs": 60, "from": 0, "text": "Порядок на 5 кварталов вокруг"},
	"fire": {"name": "Пожарная часть", "group": "care", "price": 1400000, "up": 1700, "h": 1.0, "res": 0, "jobs": 45, "from": 0, "text": "Защита на 5 кварталов вокруг"},
	"power": {"name": "Энергостанция", "group": "care", "price": 2600000, "up": 2200, "h": 2.0, "res": 0, "jobs": 40, "from": 0, "text": "Ветряки и солнечные панели: свет на 4000 жителей"},
	"park": {"name": "Парк", "group": "rest", "price": 420000, "up": 420, "h": 0.5, "res": 0, "jobs": 6, "from": 0, "text": "Зелень для 2 кварталов вокруг"},
	"sport": {"name": "Стадион", "group": "rest", "price": 5200000, "up": 3900, "h": 3.0, "res": 0, "jobs": 90, "from": 1200, "text": "Матчи и концерты на 8 кварталов вокруг"},
	"station": {"name": "Транспортный узел", "group": "move", "price": 2100000, "up": 1500, "h": 1.0, "res": 0, "jobs": 40, "from": 150, "text": "Автобусы на 3 квартала вокруг, до 8 машин"},
}
const ORDER := ["houses", "flats", "tower", "shops", "mall", "office", "sky", "works", "hotel", "school", "clinic", "police", "fire", "power", "park", "sport", "station"]
const LV := [1.0, 1.7, 2.6]          # what a block of level 1, 2, 3 holds
const UP := [0.0, 0.62, 0.95]        # what the next level costs, of the price
## need: [name, weight, blocks around, people one block of level 1 serves]
const NEEDS := {
	"jobs": ["Работа", 18.0, 0, 0], "power": ["Электричество", 14.0, 0, 4000], "shops": ["Магазины", 12.0, 3, 0], "school": ["Школы", 11.0, 4, 2500], "clinic": ["Больницы", 11.0, 5, 6000],
	"police": ["Порядок", 8.0, 5, 7000], "green": ["Зелень", 8.0, 2, 0], "move": ["Транспорт", 7.0, 3, 0], "fire": ["Пожарная защита", 6.0, 5, 7000], "fun": ["Отдых", 5.0, 8, 0]}
const SERVE := {"shops": {"shops": 700, "mall": 5000}, "fun": {"sport": 9000, "mall": 2500, "park": 900, "hotel": 600}}
const RANKS := [[0, "Стройплощадка", 0], [100, "Посёлок", 150000], [600, "Городок", 500000], [2500, "Город", 1500000], [8000, "Большой город", 4000000], [20000, "Мегаполис", 12000000]]
const BUS := 240000
const BUS_COST := 230                # a day
const PER_BUS := 260                 # riders a day
const PER_STATION := 8
const HOME_TAX := 640.0              # what 100 % would bring from one resident a day
const WORK_TAX := 560.0              # and from one filled job
const ROOM := 95.0                   # a guest of a hotel a day
const TAX_MAX := 20

static var rev := 0                  # changes with everything that is built
static var shape := 0                # and with streets and houses only
static var _seen := -1
static var _m := {}

static func st() -> Dictionary:
	if not Game.life.has("mycity"):
		Game.life["mycity"] = {}
	var s: Dictionary = Game.life["mycity"]
	for k: Array in [["zones", []], ["roads", {}], ["lots", {}], ["pop", 0.0], ["tax", 10], ["name", ""], ["buses", 0], ["fare", 2], ["rank", 0], ["paid", 0], ["log", []], ["total", 0], ["since", 0], ["day", {}], ["ask", -9]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("mycity") and not (st()["zones"] as Array).is_empty()

static func title() -> String:
	return String(st()["name"]) if has() and String(st()["name"]) != "" else String(Isles.by_id(ID)["name"])

# ------------------------------------------------------------------ the grid
static func lot_key(i: int, j: int) -> String:
	return str(j * W + i)

static func lot_ij(k: String) -> Vector2i:
	return Vector2i(int(k) % W, int(k) / W)

static func inside(i: int, j: int) -> bool:
	return i >= 0 and j >= 0 and i < W and j < H

static func zone_of(i: int, j: int) -> int:
	return (j / 3) * 3 + i / 4

static func owned(z: int) -> bool:
	return (st()["zones"] as Array).any(func(q: Variant) -> bool: return int(q) == z)

static func mine(i: int, j: int) -> bool:
	return inside(i, j) and owned(zone_of(i, j))

static func zone_name(z: int) -> String:
	return ["Северо-запад", "Север", "Северо-восток", "Запад", "Центр", "Восток", "Юго-запад", "Пристань", "Юго-восток"][z]

static func road_key(ax: String, i: int, j: int) -> String:
	return "%s%d.%d" % [ax, i, j]

## the ends of a street: grid crossings
static func ends(r: String) -> Array:
	var i := int(r.substr(1).get_slice(".", 0))
	var j := int(r.get_slice(".", 1))
	return [Vector2i(i, j), Vector2i(i + 1, j) if r[0] == "h" else Vector2i(i, j + 1)]

static func all_roads() -> Array:
	var out := []
	for j in H + 1:
		for i in W:
			out.append(road_key("h", i, j))
	for j2 in H:
		for i2 in W + 1:
			out.append(road_key("v", i2, j2))
	return out

## the blocks on both sides of a street
static func beside(r: String) -> Array:
	var e: Vector2i = ends(r)[0]
	return ([e + Vector2i(0, -1), e] if r[0] == "h" else [e + Vector2i(-1, 0), e]).filter(func(q: Vector2i) -> bool: return inside(q.x, q.y))

## the four streets round a block: north, south, west, east
static func around(i: int, j: int) -> Array:
	return [road_key("h", i, j), road_key("h", i, j + 1), road_key("v", i, j), road_key("v", i + 1, j)]

static func has_road(r: String) -> bool:
	return (st()["roads"] as Dictionary).has(r)

## crossings that can be reached from the pier
static func reached(without := "") -> Dictionary:
	var seen := {GATE: true}
	var by := {}
	for r: String in st()["roads"]:
		if r != without:
			for e: Vector2i in ends(r):
				if not by.has(e):
					by[e] = []
				(by[e] as Array).append(r)
	var todo := [GATE]
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		for r2: String in by.get(p, []):
			for q: Vector2i in ends(r2):
				if not seen.has(q):
					seen[q] = true
					todo.append(q)
	return seen

static func linked(i: int, j: int, seen := {}) -> bool:
	var s: Dictionary = seen if not seen.is_empty() else reached()
	return around(i, j).any(func(r: String) -> bool: return has_road(r) and s.has(ends(r)[0]))

# ------------------------------------------------------------------ buying and building
static func found(nm: String) -> String:
	if has():
		return "Город уже основан."
	var t := nm.strip_edges().left(22)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(LAND, "Земля под город «%s»" % t):
		return "Нужно $%s." % Life.fmt(LAND)
	var s := st()
	s["zones"] = [FIRST]
	s["name"] = t
	s["since"] = Game.day
	s["paid"] = LAND
	s["day"] = _zero()
	s["roads"] = {road_key("v", GATE.x, GATE.y - 1): 1}      # (the avenue from the pier belongs to the land)
	_changed([road_key("v", GATE.x, GATE.y - 1)], [])
	Progress.add_xp(500, "biz")
	PhoneData.message("biz", "Город «%s» основан! Проложите улицы, постройте дома, магазины и энергостанцию — и приедут первые жители." % t)
	return ""

static func buy_zone(z: int) -> String:
	if not has():
		return "Сначала основайте город."
	if owned(z):
		return "Эта территория уже ваша."
	var near := (st()["zones"] as Array).any(func(q: Variant) -> bool: return absi(int(q) % 3 - z % 3) + absi(int(q) / 3 - z / 3) == 1)
	if not near:
		return "Сначала купите соседнюю территорию."
	if not Game.spend(MORE, "Территория: " + zone_name(z)):
		return "Нужно $%s." % Life.fmt(MORE)
	(st()["zones"] as Array).append(z)
	st()["paid"] = int(st()["paid"]) + MORE
	rev += 1
	return ""

static func road_price(t: int) -> int:
	return STREET[clampi(t, 0, 1)]

static func can_road(r: String) -> String:
	if not beside(r).any(func(q: Vector2i) -> bool: return mine(q.x, q.y)):
		return "Это не ваша территория."
	var s := reached()
	if not s.has(ends(r)[0]) and not s.has(ends(r)[1]):
		return "Улица должна начинаться от другой улицы."
	return ""

static func lay(r: String, t: int) -> String:
	var old := int((st()["roads"] as Dictionary).get(r, -1))
	if old == t:
		return "Здесь уже есть улица."
	var e := can_road(r)
	if e != "":
		return e
	var c := road_price(t) - (road_price(old) / 2 if old >= 0 else 0)
	if c > 0 and not Game.spend(c, "Строительство улицы"):
		return "Нужно $%s." % Life.fmt(c)
	st()["roads"][r] = t
	st()["paid"] = int(st()["paid"]) + maxi(c, 0)
	_changed([r], [])
	return ""

static func tear(r: String) -> String:
	if not has_road(r):
		return "Здесь нет улицы."
	var s := reached(r)
	for r2: String in st()["roads"]:
		if r2 != r and not s.has(ends(r2)[0]):
			return "Без этой улицы другие останутся отрезанными."
	for k: String in st()["lots"]:
		var p := lot_ij(k)
		if not around(p.x, p.y).any(func(q: String) -> bool: return q != r and has_road(q) and s.has(ends(q)[0])):
			return "Без этой улицы к постройке не подъехать."
	var back := road_price(int(st()["roads"][r])) / 2
	(st()["roads"] as Dictionary).erase(r)
	Bank.credit(back, "Разобрана улица")
	_changed([r], [])
	return ""

static func lot(k: String) -> Dictionary:
	return (st()["lots"] as Dictionary).get(k, {})

static func ready(q: Dictionary) -> bool:
	return not q.is_empty() and float(q["left"]) <= 0.0

static func open_kind(k: String) -> bool:
	return best_pop() >= int(KINDS[k]["from"])

static func best_pop() -> int:
	return maxi(int(st().get("top", 0)), int(st()["pop"]))

static func can_build(i: int, j: int, k: String) -> String:
	if not mine(i, j):
		return "Это не ваша территория."
	if not lot(lot_key(i, j)).is_empty():
		return "Место занято."
	if not open_kind(k):
		return "Откроется, когда в городе будет %s жителей." % Life.fmt(int(KINDS[k]["from"]))
	if not linked(i, j):
		return "Сначала проложите сюда улицу."
	return ""

static func build(i: int, j: int, k: String) -> String:
	var e := can_build(i, j, k)
	if e != "":
		return e
	var c := int(KINDS[k]["price"])
	if not Game.spend(c, "Строительство: " + String(KINDS[k]["name"])):
		return "Нужно $%s." % Life.fmt(c)
	st()["lots"][lot_key(i, j)] = {"k": k, "l": 1, "left": float(KINDS[k]["h"]), "all": float(KINDS[k]["h"]), "s": randi() % 100000, "paid": c, "day": Game.day}
	st()["paid"] = int(st()["paid"]) + c
	_changed([], [lot_key(i, j)])
	return ""

static func up_price(q: Dictionary) -> int:
	var l := int(q["l"])
	return int(float(KINDS[q["k"]]["price"]) * UP[l]) if l < 3 else 0

static func upgrade(k: String) -> String:
	var q := lot(k)
	if q.is_empty():
		return "Здесь ничего нет."
	if not ready(q):
		return "Ещё строится."
	if int(q["l"]) >= 3:
		return "Лучше уже некуда."
	var c := up_price(q)
	if not Game.spend(c, "Расширение: " + String(KINDS[q["k"]]["name"])):
		return "Нужно $%s." % Life.fmt(c)
	# (it goes on working while it is being built on; the new part counts when it is ready)
	q["grow"] = float(KINDS[q["k"]]["h"]) * 0.8
	q["paid"] = int(q["paid"]) + c
	st()["paid"] = int(st()["paid"]) + c
	rev += 1
	return ""

static func raze(k: String) -> String:
	var q := lot(k)
	if q.is_empty():
		return "Здесь ничего нет."
	var back := int(int(q["paid"]) * 0.5)
	(st()["lots"] as Dictionary).erase(k)
	Bank.credit(back, "Снесено: " + String(KINDS[q["k"]]["name"]))
	_changed([], [k])
	return ""

static func buy_bus(n := 1) -> String:
	if int(st()["buses"]) + n > bus_room():
		return "Нет места: постройте транспортный узел или расширьте его."
	if not Game.spend(BUS * n, "Городские автобусы"):
		return "Нужно $%s." % Life.fmt(BUS * n)
	st()["buses"] = int(st()["buses"]) + n
	st()["paid"] = int(st()["paid"]) + BUS * n
	rev += 1
	return ""

static func sell_bus() -> String:
	if int(st()["buses"]) <= 0:
		return "Автобусов нет."
	st()["buses"] = int(st()["buses"]) - 1
	Bank.credit(BUS / 2, "Продан городской автобус")
	rev += 1
	return ""

static func bus_room() -> int:
	return int(_sum("station", func(q: Dictionary) -> float: return PER_STATION * LV[int(q["l"]) - 1]))

static func set_tax(t: int) -> void:
	st()["tax"] = clampi(t, 0, TAX_MAX)
	rev += 1

static func set_fare(t: int) -> void:
	st()["fare"] = clampi(t, 0, 6)
	rev += 1

## [streets, blocks] that look different now
static func _changed(roads: Array, lots: Array) -> void:
	rev += 1
	shape += 1
	if GameWorld.instance != null and GameWorld.instance.city != null:
		GameWorld.instance.city.changed(roads, lots)

# ------------------------------------------------------------------ how the city lives
static func _sum(kind: String, f: Callable) -> float:
	var s := 0.0
	for q: Dictionary in (st()["lots"] as Dictionary).values():
		if String(q["k"]) == kind and ready(q):
			s += float(f.call(q))
	return s

## how much of a need the houses get: share of the people with such a block around × is there enough for everybody
static func _cover(homes: Array, by: Dictionary, r: int, people: float) -> float:
	var at := []
	var room := 0.0
	for k: String in st()["lots"]:
		var q := lot(k)
		if ready(q) and by.has(q["k"]):
			at.append(lot_ij(k))
			room += float(by[q["k"]]) * LV[int(q["l"]) - 1]
	if at.is_empty() or homes.is_empty():
		return 0.0
	var all := 0.0
	var got := 0.0
	for h: Array in homes:
		all += h[1]
		if at.any(func(p: Vector2i) -> bool: return maxi(absi(p.x - h[0].x), absi(p.y - h[0].y)) <= r):
			got += h[1]
	return got / maxf(all, 1.0) * clampf(room / maxf(people, 1.0), 0.0, 1.0)

## everything there is to know about the city now
static func now() -> Dictionary:
	if _seen == rev and not _m.is_empty():
		return _m
	var s := st()
	var pop := float(s["pop"])
	var homes := []
	var rooms := 0.0
	var jobs := 0.0
	var up := 0.0
	var beds := 0.0
	var plants := []
	var seen := reached()
	for k: String in s["lots"]:
		var q := lot(k)
		if not ready(q):
			continue
		var p := lot_ij(k)
		var kd: Dictionary = KINDS[q["k"]]
		var lv: float = LV[int(q["l"]) - 1]
		up += float(kd["up"]) * lv
		if not linked(p.x, p.y, seen):
			continue
		jobs += float(kd["jobs"]) * lv
		if int(kd["res"]) > 0:
			homes.append([p, float(kd["res"]) * lv])
			rooms += float(kd["res"]) * lv
		if String(q["k"]) == "hotel":
			beds += 180.0 * lv
		if String(q["k"]) == "works":
			plants.append(p)
	jobs += Coast.jobs()
	var n := {}
	var hands := pop * 0.52
	n["jobs"] = clampf(jobs / maxf(hands, 1.0), 0.0, 1.0)
	n["power"] = clampf((Energo.city_people() + _sum("power", func(q2: Dictionary) -> float: return 4000.0 * LV[int(q2["l"]) - 1])) / maxf(pop + jobs * 0.25, 1.0), 0.0, 1.0)
	n["shops"] = _cover(homes, SERVE["shops"], 3, pop)
	for t: String in ["school", "clinic", "police", "fire"]:
		n[t] = _cover(homes, {t: NEEDS[t][3]}, int(NEEDS[t][2]), pop)
	n["green"] = _cover(homes, {"park": 2600}, 2, pop)
	n["fun"] = _cover(homes, SERVE["fun"], 8, pop)
	var riders := minf(pop * 0.42 * clampf(1.25 - int(s["fare"]) * 0.14, 0.2, 1.2), float(s["buses"]) * PER_BUS) if bus_room() > 0 else 0.0
	n["move"] = _cover(homes, {"station": 1000000}, 3, pop) * clampf(riders / maxf(pop * 0.36, 1.0), 0.0, 1.0)
	# a village does without a hospital for a while
	var easy := {"school": 500.0, "clinic": 1400.0, "police": 1000.0, "fire": 1000.0, "green": 400.0, "move": 1600.0, "fun": 1200.0, "shops": 60.0}
	var cars := pop * 0.2 * (1.0 - 0.75 * clampf(riders / maxf(pop * 0.42, 1.0), 0.0, 1.0)) + jobs * 0.05
	var lanes := 0.0
	for t2 in (s["roads"] as Dictionary).values():
		lanes += 110.0 if int(t2) == 0 else 260.0
	var jam := clampf((cars / maxf(lanes, 1.0) - 0.55) / 0.9, 0.0, 1.0)
	var noise := 0.0
	for h: Array in homes:
		if plants.any(func(p2: Vector2i) -> bool: return maxi(absi(p2.x - h[0].x), absi(p2.y - h[0].y)) <= 1):
			noise += h[1] / maxf(rooms, 1.0)
	var joy := 0.0
	var feel := {}
	for t3: String in NEEDS:
		var v := float(n[t3])
		if easy.has(t3):
			v = lerpf(maxf(v, 0.8), v, clampf(pop / float(easy[t3]), 0.0, 1.0))
		feel[t3] = v
		joy += v * float(NEEDS[t3][1])
	joy -= jam * 16.0 + noise * 12.0 + (int(s["tax"]) - 10) * (2.4 if int(s["tax"]) > 10 else 1.0)
	joy = clampf(joy + Coast.joy(), 0.0, 100.0)
	var work := minf(jobs, hands)
	var tax := int(s["tax"]) / 100.0
	var guests := beds * clampf(0.35 + pop / 9000.0, 0.0, 0.85) * (0.6 + joy / 250.0)
	var inc := {"home": pop * HOME_TAX * tax, "work": work * WORK_TAX * tax, "hotel": guests * ROOM, "fare": riders * int(s["fare"]), "coast": Coast.income()}
	var out := {"up": up, "bus": float(s["buses"]) * BUS_COST, "road": (s["roads"] as Dictionary).size() * 35.0, "coast": Coast.upkeep()}
	_seen = rev
	_m = {"pop": pop, "rooms": rooms, "jobs": jobs, "work": work, "idle": maxf(hands - jobs, 0.0), "need": n, "feel": feel, "jam": jam, "noise": noise, "joy": joy, "riders": riders, "guests": guests,
		"in": inc, "out": out, "net": inc["home"] + inc["work"] + inc["hotel"] + inc["fare"] + inc["coast"] - up - out["bus"] - out["road"] - out["coast"], "goal": rooms * clampf((joy - 18.0) / 52.0, 0.0, 1.0)}
	return _m

static func _zero() -> Dictionary:
	return {"in": 0.0, "out": 0.0, "came": 0.0, "left": 0.0}

static func rank() -> int:
	var r := 0
	for k in RANKS.size():
		if best_pop() >= int(RANKS[k][0]) and best_pop() > 0:
			r = k
	return r

static func tick(h: float) -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	var done := []
	for k: String in s["lots"]:
		var q := lot(k)
		if float(q["left"]) > 0.0:
			q["left"] = maxf(float(q["left"]) - h, 0.0)
			if float(q["left"]) <= 0.0:
				done.append(k)
		elif q.has("grow"):
			q["grow"] = float(q["grow"]) - h
			if float(q["grow"]) <= 0.0:
				q.erase("grow")
				q["l"] = int(q["l"]) + 1
				done.append(k)
	if not done.is_empty():
		_changed([], done)
		for k2: String in done:
			var kd: Dictionary = KINDS[lot(k2)["k"]]
			Progress.count("city_blocks")
			Progress.add_xp(30 + int(int(kd["price"]) / 60000), "biz")
			if GameWorld.instance != null and GameWorld.instance.is_there(ID):
				Game.notify.emit("%s: %s" % [title(), Lang.t("%s готово к работе") % Lang.t(String(kd["name"]))], 4.0)
	var m := now()
	d["in"] = float(d["in"]) + (float(m["in"]["home"]) + float(m["in"]["work"]) + float(m["in"]["hotel"]) + float(m["in"]["fare"]) + float(m["in"]["coast"])) * h / 24.0
	d["out"] = float(d["out"]) + (float(m["out"]["up"]) + float(m["out"]["bus"]) + float(m["out"]["road"]) + float(m["out"]["coast"])) * h / 24.0
	var pop := float(s["pop"])
	var goal := float(m["goal"])
	var by := minf(goal - pop, (24.0 + pop * 0.07) * h) if goal > pop else maxf(goal - pop, -(8.0 + pop * 0.05) * h)
	if absf(by) > 0.01:
		s["pop"] = maxf(pop + by, 0.0)
		d["came" if by > 0.0 else "left"] = float(d["came" if by > 0.0 else "left"]) + absf(by)
		rev += 1
	s["top"] = maxi(int(s.get("top", 0)), int(s["pop"]))
	if rank() > int(s["rank"]):
		s["rank"] = rank()
		var r: Array = RANKS[rank()]
		Bank.credit(int(r[2]), "Премия за рост города")
		Progress.add_xp(200 * rank(), "biz")
		PhoneData.message("biz", "«%s» теперь %s! Жителей: %s. Премия: $%s." % [title(), Lang.t(String(r[1])), Life.fmt(int(s["pop"])), Life.fmt(int(r[2]))])

## what the people miss most
static func wish() -> String:
	var worst := ""
	var bad := 0.0
	for t: String in NEEDS:
		var v := (1.0 - float(now()["feel"][t])) * float(NEEDS[t][1])
		if v > bad:
			bad = v
			worst = t
	return worst if bad > 2.0 else ""

static func daily() -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	var got := int(float(d["in"]))
	var cost := int(float(d["out"]))
	var p := got - cost
	var l: Array = s["log"]
	l.push_front({"d": Game.day - 1, "in": got, "out": cost, "profit": p, "pop": int(s["pop"]), "came": int(float(d["came"])), "left": int(float(d["left"])), "joy": int(now()["joy"])})
	if l.size() > 14:
		l.resize(14)
	s["total"] = int(s["total"]) + p
	s["day"] = _zero()
	if p > 0:
		Bank.credit(p, "Бюджет города: " + title())
		Progress.count("biz_profit", p)
		Progress.add_xp(15 + mini(p / 400, 120), "biz")
	elif p < 0 and Game.charge(-p, "Бюджет города: " + title()) > 0:
		s["pop"] = float(s["pop"]) * 0.96          # (unpaid staff, dark streets: people leave)
		rev += 1
	if (s["lots"] as Dictionary).is_empty():
		return
	PhoneData.message("biz", "Город «%s»: жителей %s, итог дня %s$%s." % [title(), Life.fmt(int(s["pop"])), "+" if p >= 0 else "−", Life.fmt(absi(p))])
	var w := wish()
	if w != "" and int(s["pop"]) > 60 and Game.day - int(s["ask"]) >= 3:
		s["ask"] = Game.day
		PhoneData.message("biz", "Жители города «%s» просят: %s." % [title(), Lang.t(String(NEEDS[w][0])).to_lower()])

static func staff() -> int:
	var n := 0.0
	for q: Dictionary in (st()["lots"] as Dictionary).values():
		if ready(q) and String(KINDS[q["k"]]["group"]) in ["care", "rest", "move"]:
			n += float(KINDS[q["k"]]["jobs"]) * LV[int(q["l"]) - 1]
	return int(n)

static func book() -> Array:
	return [["Город «%s»" % title(), 1, staff(), int((st()["log"][0] as Dictionary)["profit"]) if not (st()["log"] as Array).is_empty() else 0]] if has() else []

static func worth() -> int:
	return int(int(st()["paid"]) * 0.8) if has() else 0

## how full the streets are, 0…1
static func crowd() -> float:
	return clampf(sqrt(float(st()["pop"]) / 6000.0), 0.0, 1.0) if has() else 0.0
