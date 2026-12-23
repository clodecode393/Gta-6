class_name Factory
extends RefCounted
## The player's car works: halls with assembly lines (seven stations each), materials bought at changing prices,
## people, technology of every line, a store for finished cars and the ways out of it: the player's dealerships,
## other dealers (contracts and wholesale), orders of private customers, his own garage.
## The line moves in real time while the player stands beside it: run() works out everything since the last look.

const STATIONS := ["Кузов", "Покраска", "Двигатель", "Салон", "Колёса", "Контроль", "Отгрузка"]
## id: name, halls, lines, price, cars in the store, tons of material (units), upkeep a day
const SIZES := {
	"s": ["Цех", 1, 2, 2600000, 60, 1500, 3200],
	"m": ["Завод", 1, 4, 6200000, 160, 4500, 7800],
	"l": ["Автокомбинат", 2, 8, 13500000, 420, 14000, 16500],
}
const SIZE_ORDER := ["s", "m", "l"]
## technology of a line: name, price of the step, cars an hour, workers it needs, defects
const TECH := [["Ручная сборка", 0, 1.5, 14, 0.06], ["Полуавтомат", 450000, 2.6, 11, 0.04], ["Роботы", 1400000, 4.2, 8, 0.022], ["Цифровой завод", 3600000, 7.0, 5, 0.01]]
const LINE_PRICE := 600000
const PLANTS := {
	"ware": ["Большой склад", 700000, "Ещё 200 машин и вдвое больше материалов"],
	"lab": ["Инженерный центр", 1200000, "Расход материалов на 7 % меньше, брака вдвое меньше"],
	"paint": ["Новая окрасочная", 850000, "Машины на 3 % дороже, марка растёт быстрее"],
	"solar": ["Солнечные батареи", 600000, "Электричество почти бесплатно"],
	"canteen": ["Столовая и раздевалки", 300000, "Люди работают на 7 % быстрее"],
}
const PLANT_ORDER := ["ware", "lab", "paint", "solar", "canteen"]
## id: name, price of a unit, share of a car
const MATS := {"steel": ["Сталь и алюминий", 1000, 0.38], "parts": ["Моторы и электроника", 1000, 0.36], "plast": ["Пластик, резина, стекло", 1000, 0.18], "paint": ["Краска и химия", 1000, 0.08]}
const MAT_ORDER := ["steel", "parts", "plast", "paint"]
const ROLES := {"worker": ["Рабочий", 130, "Собирает машины: без людей линия стоит"], "eng": ["Инженер", 290, "Один на линию: брака меньше, такт короче"], "check": ["Контролёр", 190, "Ловит брак до отгрузки"],
	"driver": ["Водитель автовоза", 170, "Развозит машины: до 25 в день"]}
const ROLE_ORDER := ["worker", "eng", "check", "driver"]
const SHARE := 0.62          # materials in the cost of a car
const LOOKS := {"wall": [["c9ced4", "Серый профлист"], ["e8eaec", "Белый"], ["3a4450", "Графит"], ["7a3b2a", "Кирпич"], ["2f5a78", "Синий"], ["c9a23a", "Песочный"]],
	"accent": [["ff6a00", "Оранжевый"], ["ffb020", "Жёлтый"], ["2a62d9", "Синий"], ["e02020", "Красный"], ["3fa34d", "Зелёный"], ["2bb5c8", "Бирюзовый"]]}

static func new_building(size := "s", nm := "") -> Dictionary:
	return {"kind": "factory", "name": nm if nm != "" else (String(AutoBrand.brand().get("name", "Мой")) + " Завод" if AutoBrand.has_brand() else "Мой завод"), "size": size,
		"look": {"wall": "c9ced4", "accent": "ff6a00"}, "lines": [new_line()], "rooms": [], "mats": {"steel": 60.0, "parts": 60.0, "plast": 40.0, "paint": 20.0}, "paid": 1.0,
		"staff": {"worker": 14, "eng": 0, "check": 0, "driver": 1}, "wage": 1.0, "night": false, "buy": true, "store": {}, "clock": -1.0,
		"direct": true, "deals": [], "deal_day": -1, "sent": 0, "made": 0, "bad": 0, "total": 0, "till": 0.0, "log": [], "day": _day0()}

static func _day0() -> Dictionary:
	return {"made": 0, "bad": 0, "sold": 0, "rev": 0, "mat": 0}

static func new_line() -> Dictionary:
	return {"m": "", "tech": 0, "on": true, "left": -1, "done": 0.0, "wip": [], "made": 0}

static func preset(_id: String) -> Dictionary:
	var b := new_building("m", "Аэропорт-Моторс")
	(b["lines"] as Array).append(new_line())
	b["lines"][0]["tech"] = 1
	b["look"] = {"wall": "7a3b2a", "accent": "ffb020"}
	return b

static func st(id: String) -> Dictionary:
	var s := Land.site(id)
	return s if String(s.get("kind", "")) == "factory" else {}

static func owned() -> Array:
	return Land.of_kind("factory")

static func size_row(b: Dictionary) -> Array:
	return SIZES.get(String(b.get("size", "s")), SIZES["s"])

static func has(b: Dictionary, plant: String) -> bool:
	return plant in (b["rooms"] as Array)

static func fits(id: String, size: String) -> bool:
	var p := Land.place(id)
	return not p.is_empty() and float(p["w"]) >= (76.0 if size != "l" else 148.0) and float(p["d"]) >= 90.0

static func building_cost(b: Dictionary) -> int:
	var c := int(size_row(b)[3])
	for l in b["lines"]:
		for t in int(l["tech"]) + 1:
			c += int(TECH[t][1])
	c += LINE_PRICE * maxi((b["lines"] as Array).size() - 1, 0)
	for r in b["rooms"]:
		c += int(PLANTS[r][1])
	return c

static func goods_value(b: Dictionary) -> int:
	var t := 0.0
	for k in b["mats"]:
		t += float(b["mats"][k]) * 1000.0 * 0.9
	for m in b["store"]:
		t += float(b["store"][m]["cost"]) * int(b["store"][m]["n"])
	return int(t)

static func build(id: String, size: String, nm := "") -> String:
	if not Land.owned(id):
		return "Сначала купите участок."
	if Land.kind_of(id) != "":
		return "Участок уже занят: сначала снесите старое здание."
	if not fits(id, size):
		return "На этом участке такое здание не поместится."
	if not AutoBrand.has_brand():
		return "Сначала придумайте свою марку: завод строит только ваши модели."
	var c := int(SIZES[size][3])
	if not Game.spend(c, "Строительство автозавода"):
		return "Не хватает денег: нужно $%s." % Life.fmt(c)
	Land.build(id, new_building(size, nm))
	Progress.count("factories")
	return ""

static func enlarge(id: String, size: String) -> String:
	var b := st(id)
	if SIZE_ORDER.find(size) <= SIZE_ORDER.find(String(b["size"])):
		return "Завод уже не меньше."
	if not fits(id, size):
		return "На этом участке такое здание не поместится."
	var e := Land.can_leave(id)
	if e != "":
		return e
	var c := int(SIZES[size][3]) - int(size_row(b)[3])
	if not Game.spend(c, "Расширение завода"):
		return "Не хватает денег: нужно $%s." % Life.fmt(c)
	b["size"] = size
	Land.changed(id)
	return ""

static func add_line(id: String) -> String:
	var b := st(id)
	if (b["lines"] as Array).size() >= int(size_row(b)[2]):
		return "В этих цехах больше линий не поместится: расширьте завод."
	if not Game.spend(LINE_PRICE, "Новая сборочная линия"):
		return "Не хватает денег: нужно $%s." % Life.fmt(LINE_PRICE)
	(b["lines"] as Array).append(new_line())
	Land.changed(id)
	return ""

static func upgrade(id: String, k: int) -> String:
	var b := st(id)
	var l: Dictionary = b["lines"][k]
	var t := int(l["tech"]) + 1
	if t >= TECH.size():
		return "Это уже самая современная линия."
	if not Game.spend(int(TECH[t][1]), "Модернизация линии %d" % (k + 1)):
		return "Не хватает денег: нужно $%s." % Life.fmt(int(TECH[t][1]))
	l["tech"] = t
	Progress.add_xp(80, "biz")
	Land.changed(id)
	return ""

static func add_plant(id: String, room: String) -> String:
	var b := st(id)
	if not PLANTS.has(room) or has(b, room):
		return "Это уже построено."
	if not Game.spend(int(PLANTS[room][1]), "Завод: %s" % PLANTS[room][0]):
		return "Не хватает денег: нужно $%s." % Life.fmt(int(PLANTS[room][1]))
	(b["rooms"] as Array).append(room)
	Land.changed(id)
	return ""

static func set_look(id: String, key: String, v: Variant) -> void:
	st(id)["look"][key] = v
	Land.changed(id)

static func rename(id: String, nm: String) -> String:
	nm = nm.strip_edges().left(24)
	if nm.length() < 2:
		return "Слишком короткое название."
	st(id)["name"] = nm
	Land.changed(id)
	return ""

## which model a line builds, and how many (-1: until it is stopped)
static func set_job(id: String, k: int, model: String, n := -1) -> String:
	var b := st(id)
	if model != "" and not AutoBrand.can_make(model):
		return "Серия закончилась или модель снята с производства."
	run(id)
	var l: Dictionary = b["lines"][k]
	l["m"] = model
	l["left"] = n
	l["on"] = true
	if (l["wip"] as Array).is_empty():
		l["done"] = 0.0
	Land.changed(id)
	return ""

# ------------------------------------------------------------------ materials
## today's price of a material against the usual one: every material has its own waves
static func mat_index(k: String, day := -1) -> float:
	var d := float(Game.day if day < 0 else day)
	var i := MAT_ORDER.find(k)
	return snappedf(1.0 + 0.16 * sin(d * 0.61 + i * 1.7) + 0.09 * sin(d * 1.37 + i * 2.9), 0.01)

static func mat_room(b: Dictionary) -> float:
	var t := 0.0
	for k in b["mats"]:
		t += float(b["mats"][k])
	return maxf(0.0, float(size_row(b)[5]) * (2.0 if has(b, "ware") else 1.0) - t) if not EmpireCheat.room() else float(EmpireCheat.PLENTY)

static func buy_mat(id: String, k: String, n: float) -> String:
	var b := st(id)
	n = minf(n, mat_room(b))
	if n < 1.0:
		return "Склад материалов полон."
	var c := int(n * 1000.0 * mat_index(k) * (0.95 if n >= 500.0 else 1.0) * Haul.mats_k())
	if not Game.spend(c, "Материалы: %s" % MATS[k][0]):
		return "Не хватает денег: нужно $%s." % Life.fmt(c)
	b["mats"][k] = float(b["mats"][k]) + n
	b["day"]["mat"] = int(b["day"]["mat"]) + c
	b["paid"] = lerpf(float(b["paid"]), mat_index(k), clampf(n / 400.0, 0.05, 0.5))
	return ""

## units of a material in one car
static func need(b: Dictionary, model: String, k: String) -> float:
	var sp := VehicleCatalog.spec(model)
	var u := float(sp.get("cost", 20000)) * SHARE / 1000.0 * float(MATS[k][2])
	if bool(sp.get("ev", false)):
		u *= {"steel": 0.85, "parts": 1.25, "plast": 0.95, "paint": 1.0}[k]
	return u * (0.93 if has(b, "lab") else 1.0) * (1.0 - Works.boost("mats"))

static func enough_for(b: Dictionary, model: String) -> int:
	var n := 1 << 20
	if EmpireCheat.mats():
		return n
	for k in MAT_ORDER:
		n = mini(n, int(float(b["mats"][k]) / maxf(need(b, model, k), 0.001)))
	return n

# ------------------------------------------------------------------ people
static func wages(b: Dictionary) -> int:
	var t := 0.0
	for r in ROLE_ORDER:
		t += int(b["staff"][r]) * float(ROLES[r][1])
	return int(t * float(b["wage"]) * (1.5 if bool(b["night"]) else 1.0))

static func energy(b: Dictionary) -> int:
	var t := 0.0
	for l in b["lines"]:
		if bool(l["on"]) and String(l["m"]) != "":
			t += 700.0 + 900.0 * int(l["tech"])
	return int(t * (0.15 if has(b, "solar") else 1.0) * (1.5 if bool(b["night"]) else 1.0) * Energo.own_price())

static func costs(b: Dictionary) -> int:
	return wages(b) + energy(b) + int(size_row(b)[6])

static func workers_needed(b: Dictionary) -> int:
	var n := 0
	for l in b["lines"]:
		if bool(l["on"]) and String(l["m"]) != "":
			n += int(TECH[int(l["tech"])][3])
	return n

static func hire(id: String, role: String, n: int) -> String:
	var b := st(id)
	var v := int(b["staff"][role]) + n
	if v < 0 or v > 400:
		return "Больше нельзя."
	if n > 0 and not Game.spend(int(ROLES[role][1]) * n, "Наём на завод"):
		return "Не хватает денег."
	run(id)
	b["staff"][role] = v
	Land.changed(id)
	return ""

# ------------------------------------------------------------------ production
static func shift(b: Dictionary, h: float) -> bool:
	return bool(b["night"]) or (h >= 6.0 and h < 22.0)

## cars an hour a line makes now
static func pace(b: Dictionary, l: Dictionary) -> float:
	if String(l["m"]) == "" or not bool(l["on"]):
		return 0.0
	var t: Array = TECH[int(l["tech"])]
	var sp := VehicleCatalog.spec(String(l["m"]))
	var f := clampf(sqrt(32000.0 / maxf(float(sp.get("cost", 30000)), 1000.0)), 0.12, 1.4)
	f *= clampf(float(int(b["staff"]["worker"])) / maxf(workers_needed(b), 1.0), 0.0, 1.0)
	f *= 1.0 + 0.08 * clampf(float(int(b["staff"]["eng"])) / maxf((b["lines"] as Array).size(), 1.0), 0.0, 1.0)
	f *= clampf(0.7 + 0.3 * float(b["wage"]), 0.75, 1.15) * (1.07 if has(b, "canteen") else 1.0)
	return float(t[2]) * f * EmpireCheat.speed() * (1.0 + Works.boost("pace"))

static func stored(b: Dictionary) -> int:
	var n := 0
	for m in b["store"]:
		n += int(b["store"][m]["n"])
	return n

static func store_room(b: Dictionary) -> int:
	return int(size_row(b)[4]) + (200 if has(b, "ware") else 0) if not EmpireCheat.room() else EmpireCheat.PLENTY

static func why_idle(b: Dictionary, l: Dictionary) -> String:
	if String(l["m"]) == "":
		return "модель не выбрана"
	if not bool(l["on"]):
		return "остановлена"
	if int(b["staff"]["worker"]) <= 0:
		return "нет рабочих"
	if (l["wip"] as Array).is_empty():
		if int(l["left"]) == 0:
			return "партия готова"
		if not AutoBrand.can_make(String(l["m"])):
			return "серия закончена"
	if stored(b) >= store_room(b):
		return "склад машин полон"
	if (l["wip"] as Array).is_empty():
		if enough_for(b, String(l["m"])) < 1:
			return "нет материалов"
	if not shift(b, Game.time_hours):
		return "ночь, смена отдыхает"
	return ""

static func now() -> float:
	return Game.day * 24.0 + Game.time_hours

## everything that happened since the last look
static func run(id: String) -> void:
	var b := st(id)
	if b.is_empty():
		return
	var t1 := now()
	var t0 := float(b["clock"])
	b["clock"] = t1
	if t0 < 0.0 or t0 >= t1:
		return
	# in steps, so that nights and empty stores count
	t0 = maxf(t0, t1 - 72.0)
	while t0 < t1 - 0.00001:
		var dt := minf(0.5, t1 - t0)
		if shift(b, fmod(t0 + dt * 0.5, 24.0)):
			for l in b["lines"]:
				_line(id, b, l, dt)
		t0 += dt

static func _line(id: String, b: Dictionary, l: Dictionary, dt: float) -> void:
	var v := pace(b, l) * dt
	var wip: Array = l["wip"]
	while v > 0.0:
		if stored(b) >= store_room(b):
			return
		if wip.is_empty() and not _feed(id, b, l):
			return
		var need_ := 1.0 - float(l["done"])
		if v < need_:
			l["done"] = float(l["done"]) + v
			return
		v -= need_
		l["done"] = 0.0
		# the belt moves on by one station
		for c in wip:
			c["s"] = int(c["s"]) + 1
		if int(wip[0]["s"]) >= STATIONS.size():
			_ready_car(b, l, wip.pop_front())
		_feed(id, b, l)

## the next body on the first station
static func _feed(id: String, b: Dictionary, l: Dictionary) -> bool:
	var m := String(l["m"])
	var wip: Array = l["wip"]
	if m == "" or int(l["left"]) == 0 or not AutoBrand.can_make(m):
		return not wip.is_empty()
	if not wip.is_empty() and int(wip.back()["s"]) == 0:
		return true
	if enough_for(b, m) < 1 and bool(b["buy"]):
		_order_mats(id, b, m)
	if enough_for(b, m) < 1:
		return not wip.is_empty()
	for k in MAT_ORDER if not EmpireCheat.mats() else []:
		b["mats"][k] = maxf(float(b["mats"][k]) - need(b, m, k), 0.0)
	wip.append({"m": m, "c": Dealers.any_color(m), "s": 0, "k": randi() % 1000000})
	if int(l["left"]) > 0:
		l["left"] = int(l["left"]) - 1
	# counted from the start, so that a limited series never gets too long
	var md := AutoBrand.model(m)
	md["made"] = int(md["made"]) + 1
	return true

## the works buy for about a day ahead by themselves
static func _order_mats(id: String, b: Dictionary, m: String) -> void:
	for k in MAT_ORDER:
		var want := maxf(need(b, m, k) * 24.0, 10.0)
		if float(b["mats"][k]) < want * 0.3:
			var e := buy_mat(id, k, want)
			if e != "" and int(b.get("told", -1)) != Game.day:
				b["told"] = Game.day
				PhoneData.message("biz", "Завод «%s»: не на что купить материалы, линии стоят." % b["name"], true)

static func defects(b: Dictionary, l: Dictionary) -> float:
	var d := float(TECH[int(l["tech"])][4])
	if has(b, "lab"):
		d *= 0.5
	d *= 1.0 - 0.5 * clampf(float(int(b["staff"]["eng"])) / maxf((b["lines"] as Array).size(), 1.0), 0.0, 1.0)
	return d

static func _ready_car(b: Dictionary, l: Dictionary, c: Dictionary) -> void:
	var m := String(c["m"])
	l["made"] = int(l["made"]) + 1
	if randf() < defects(b, l):
		b["bad"] = int(b["bad"]) + 1
		b["day"]["bad"] = int(b["day"]["bad"]) + 1
		# a caught one is scrapped, a missed one costs the good name
		if randf() > 0.25 + 0.7 * minf(float(int(b["staff"]["check"])) / maxf((b["lines"] as Array).size(), 1.0), 1.0):
			AutoBrand.add_rep(-0.4)
		else:
			var md := AutoBrand.model(m)
			md["made"] = maxi(int(md["made"]) - 1, 0)
			return
	put(b, m, 1, car_cost(b, m))
	b["made"] = int(b["made"]) + 1
	b["day"]["made"] = int(b["day"]["made"]) + 1
	AutoBrand.add_rep(0.01 if has(b, "paint") else 0.005)

static func car_cost(b: Dictionary, m: String) -> int:
	var t := 0.0
	for k in MAT_ORDER if not EmpireCheat.mats() else []:
		t += need(b, m, k) * 1000.0
	var per := 0.0
	for l in b["lines"]:
		per += pace(b, l)
	per *= 24.0 if bool(b["night"]) else 16.0
	return int(t * float(b["paid"]) + costs(b) / maxf(per, 6.0))

static func put(b: Dictionary, m: String, n: int, cost: int) -> void:
	var s: Dictionary = b["store"]
	if not s.has(m):
		s[m] = {"n": 0, "cost": 0}
	var e: Dictionary = s[m]
	e["cost"] = (float(e["cost"]) * int(e["n"]) + float(cost) * n) / maxf(int(e["n"]) + n, 1)
	e["n"] = int(e["n"]) + n

# ------------------------------------------------------------------ the way out
static func in_store(m: String) -> int:
	var n := 0
	for id: String in owned():
		n += int((st(id)["store"] as Dictionary).get(m, {"n": 0})["n"])
	return n

static func unit_cost(m: String) -> int:
	for id: String in owned():
		var e: Dictionary = (st(id)["store"] as Dictionary).get(m, {})
		if not e.is_empty() and int(e["n"]) > 0:
			return int(e["cost"])
	return int(float(VehicleCatalog.spec(m).get("cost", 0)))

static func take(m: String, n: int) -> int:
	var got := 0
	for id: String in owned():
		var s: Dictionary = st(id)["store"]
		if s.has(m):
			var k := mini(int(s[m]["n"]), n - got)
			s[m]["n"] = int(s[m]["n"]) - k
			got += k
			if int(s[m]["n"]) <= 0:
				s.erase(m)
			Land.changed(id)
		if got >= n:
			break
	return got

static func _count_sale(b: Dictionary, m: String, n: int, money: int) -> void:
	b["day"]["sold"] = int(b["day"]["sold"]) + n
	b["day"]["rev"] = int(b["day"]["rev"]) + money
	b["sent"] = int(b["sent"]) + n
	b["till"] = float(b["till"]) + money
	var md := AutoBrand.model(m)
	if not md.is_empty():
		md["sold"] = int(md["sold"]) + n
	var e := AutoBrand.st()
	e["sold"] = int(e["sold"]) + n
	e["income"] = int(e["income"]) + money

## what other dealers pay at once for n cars: the more in a day, the less for each
static func wholesale_price(b: Dictionary, m: String, n: int) -> int:
	var fresh := float((b.get("flood", {}) as Dictionary).get(m, 0.0))
	var base := float(VehicleCatalog.spec(m).get("price", 0)) * 0.8 * (1.03 if has(b, "paint") else 1.0)
	return int(base * clampf(1.0 - (fresh + n * 0.5) * 0.012, 0.45, 1.0)) * n

static func wholesale(id: String, m: String, n: int) -> String:
	var b := st(id)
	var s: Dictionary = b["store"]
	if not s.has(m) or int(s[m]["n"]) < n or n < 1:
		return "Столько машин на складе нет."
	var p := wholesale_price(b, m, n)
	_drop(b, m, n)
	if not b.has("flood"):
		b["flood"] = {}
	b["flood"][m] = float(b["flood"].get(m, 0.0)) + n
	_count_sale(b, m, n, p)
	Land.changed(id)
	return ""

static func _drop(b: Dictionary, m: String, n: int) -> void:
	var s: Dictionary = b["store"]
	s[m]["n"] = int(s[m]["n"]) - n
	if int(s[m]["n"]) <= 0:
		s.erase(m)

const DEALERS := ["Мотор-Сити", "Автодом Каррера", "Норт-Бэй Авто", "Пасифик Карс", "Дом колеса", "Сан-Мирадо Трейд", "Ривера Моторс", "Лагуна Драйв"]
## orders of other dealers: so many cars by such a day, for a better price; not kept in time costs the good name
static func deals(id: String) -> Array:
	var b := st(id)
	if int(b.get("deal_day", -1)) != Game.day:
		b["deal_day"] = Game.day
		b["deals"] = (b["deals"] as Array).filter(func(d: Dictionary) -> bool: return bool(d["on"]))
		var models := AutoBrand.models().filter(func(m: Dictionary) -> bool: return not bool(m.get("retired", false)))
		var k := 0
		while not models.is_empty() and k < 1 + int(AutoBrand.rep() / 30.0):
			var m: Dictionary = models[randi() % models.size()]
			var n := (3 + randi() % 8) * (1 + int(AutoBrand.rep() / 35.0))
			if int(m["limit"]) > 0:
				n = mini(n, maxi(int(m["limit"]) / 4, 1))
			(b["deals"] as Array).append({"who": DEALERS[randi() % DEALERS.size()], "m": String(m["id"]), "n": n, "sent": 0, "by": Game.day + 2 + randi() % 3,
				"p": int(float(VehicleCatalog.spec(String(m["id"])).get("price", 0)) * randf_range(0.84, 0.95) / 100.0) * 100, "on": false})
			k += 1
	return b["deals"]

static func accept(id: String, k: int) -> String:
	var l := deals(id)
	if k < 0 or k >= l.size():
		return "Этого заказа уже нет."
	l[k]["on"] = true
	_ship(id, st(id))
	return ""

static func _ship(id: String, b: Dictionary) -> void:
	var can := int(b["staff"]["driver"]) * 25 - int(b["day"].get("moved", 0))
	for d in (b["deals"] as Array).duplicate():
		if not bool(d["on"]):
			continue
		var s: Dictionary = b["store"]
		var m := String(d["m"])
		var n := mini(mini(int(d["n"]) - int(d["sent"]), int((s.get(m, {"n": 0}) as Dictionary)["n"])), can)
		if n > 0:
			_drop(b, m, n)
			d["sent"] = int(d["sent"]) + n
			can -= n
			b["day"]["moved"] = int(b["day"].get("moved", 0)) + n
			_count_sale(b, m, n, int(d["p"]) * n)
			Land.changed(id)
		if int(d["sent"]) >= int(d["n"]):
			(b["deals"] as Array).erase(d)
			AutoBrand.add_rep(1.2)
			PhoneData.message("biz", "«%s» получил все машины: %s × %d. Спасибо!" % [d["who"], CarMarket.title({"model": m}), int(d["n"])])

## private customers order from the works: only what stands in the store
static func _direct(id: String, b: Dictionary, hours: float) -> void:
	if not bool(b["direct"]) or (b["store"] as Dictionary).is_empty() or int(b["staff"]["driver"]) < 1:
		return
	var h := Game.time_hours
	if h < 8.0 or h > 22.0:
		return
	var rate := (0.25 + AutoBrand.rep() * 0.022) * hours
	var n := int(rate) + int(randf() < fmod(rate, 1.0))
	for k in n:
		var ms := (b["store"] as Dictionary).keys()
		if ms.is_empty():
			return
		var m := String(ms[randi() % ms.size()])
		_drop(b, m, 1)
		_count_sale(b, m, 1, int(float(VehicleCatalog.spec(m).get("price", 0)) * 0.97 * (1.03 if has(b, "paint") else 1.0)))
		Land.changed(id)

## one for the player himself
static func take_out(id: String, m: String) -> Dictionary:
	var b := st(id)
	if int((b["store"] as Dictionary).get(m, {"n": 0})["n"]) < 1:
		return {}
	var d := AutoBrand.model(m)
	var c := int(b["store"][m]["cost"])
	_drop(b, m, 1)
	var rec := Game.add_owned_vehicle(m, Color(String(d.get("c1", "b01418"))), Color(String(d.get("c2", "e5e5e5"))))
	rec["paid"] = c
	Land.changed(id)
	return rec

# ------------------------------------------------------------------ time
static func tick(hours: float) -> void:
	for id: String in owned():
		run(id)
		var b := st(id)
		_ship(id, b)
		_direct(id, b, hours)

static func daily() -> void:
	for id: String in owned():
		run(id)
		var b := st(id)
		var d: Dictionary = b["day"]
		var till := int(float(b["till"]))
		var c := costs(b)
		b["till"] = 0.0
		var profit := till - c - int(d["mat"])
		b["total"] = int(b["total"]) + profit
		(b["log"] as Array).push_front({"d": Game.day - 1, "made": int(d["made"]), "bad": int(d["bad"]), "sold": int(d["sold"]), "rev": till, "mat": int(d["mat"]), "run": c, "profit": profit})
		if (b["log"] as Array).size() > 14:
			(b["log"] as Array).resize(14)
		b["day"] = _day0()
		if till >= c:
			if till > c:
				Bank.credit(till - c, "Автозавод «%s»" % b["name"])
		elif Game.charge(c - till, "Расходы завода «%s»" % b["name"]) > 0:
			b["staff"]["worker"] = int(int(b["staff"]["worker"]) * 0.7)
			PhoneData.message("biz", "Завод «%s»: зарплату выплатить нечем, часть рабочих ушла." % b["name"], true)
		if int(d["made"]) > 0:
			PhoneData.message("biz", "Завод «%s»: собрано %d, продано %d, прибыль $%s." % [b["name"], int(d["made"]), int(d["sold"]), Life.fmt(profit)])
		var fl: Dictionary = b.get("flood", {})
		for m in fl.keys():
			fl[m] = float(fl[m]) * 0.4
		for q in (b["deals"] as Array).duplicate():
			if bool(q["on"]) and Game.day > int(q["by"]):
				(b["deals"] as Array).erase(q)
				AutoBrand.add_rep(-2.5)
				PhoneData.message("biz", "«%s» не дождался машин и отменил заказ. Марке это не на пользу." % q["who"], true)

static func estimate(id: String) -> int:
	var b := st(id)
	var got := 0.0
	for l in b["lines"]:
		if String(l["m"]) != "":
			var n := pace(b, l) * (24.0 if bool(b["night"]) else 16.0)
			got += n * (float(VehicleCatalog.spec(String(l["m"])).get("price", 0)) * 0.72 - float(VehicleCatalog.spec(String(l["m"])).get("cost", 0)) * SHARE * float(b["paid"]))
	return int(got) - costs(b)

static func total_estimate() -> int:
	var t := 0
	for id: String in owned():
		t += estimate(id)
	return t
