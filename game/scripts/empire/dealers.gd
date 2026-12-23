class_name Dealers
extends RefCounted
## The player's own dealerships: the building (size, architecture, rooms, look), the cars in the showroom and in
## the yard behind it, prices, discounts and promotions, people working there, and customers. A customer has a
## taste and a budget, looks at several cars, compares them and buys the best one, if its price is right for him.
## When the player is there, EmpireWorld lets the same customers really walk through the showroom.

## id: name, hall width and depth, height, cars on each side of the middle aisle, rows, price, customers an hour, yard, upkeep a day
const SIZES := {
	"s": ["Малый", 21.0, 14.0, 5.0, 2, 1, 340000, 1.1, 8, 380],
	"m": ["Средний", 28.0, 22.0, 5.6, 3, 2, 820000, 2.1, 20, 900],
	"l": ["Большой", 36.0, 22.0, 6.4, 4, 2, 1500000, 3.2, 36, 1600],
	"xl": ["Гигант", 50.0, 30.0, 7.5, 6, 3, 3600000, 5.5, 80, 3400],
}
const SIZE_ORDER := ["s", "m", "l", "xl"]
const ARCHS := [["glass", "Стеклянный павильон", 1.0], ["classic", "Классика с колоннами", 1.15], ["loft", "Кирпичный лофт", 0.95],
	["future", "Футуризм", 1.3], ["cont", "Из контейнеров", 0.85]]
## id: name, width, price, what it is good for
const ROOMS := {
	"office": ["Офис менеджеров", 8.0, 90000, "Менеджеры оформляют быстрее: сделок на 12 % больше"],
	"lounge": ["Зона отдыха с кофе", 10.0, 110000, "Посетители не торопятся: сделок на 10 % больше"],
	"vip": ["VIP-зал", 16.0, 420000, "Ещё 3 места на подиумах, заходят богатые клиенты"],
	"service": ["Сервис и подготовка", 13.0, 230000, "Машины сияют: цену можно держать на 4 % выше"],
	"store": ["Крытый склад", 12.0, 150000, "Ещё 30 машин в запасе"],
}
const ROOM_ORDER := ["office", "lounge", "vip", "service", "store"]
const WALLS := [["f2f2ef", "Белые"], ["d9d4c8", "Бежевые"], ["8f949b", "Серые"], ["2b2e35", "Графит"], ["6d2323", "Бордовые"], ["1f3a5a", "Синие"], ["2f5a42", "Зелёные"], ["9a5b3a", "Кирпич"]]
const FLOORS := [["e4e4e2", "Белый мрамор"], ["b9b2a4", "Песчаный камень"], ["6f7378", "Серый бетон"], ["1c1d21", "Чёрный глянец"], ["8a5f3c", "Дерево"], ["50302a", "Тёмный паркет"], ["25405e", "Синий"], ["7a1b1f", "Красный"]]
const LIGHTS := [["fff4e0", "Тёплый"], ["ffffff", "Нейтральный"], ["dbe9ff", "Холодный"], ["ffd9a0", "Янтарный"], ["c8a8ff", "Фиолетовый"], ["8fe8ff", "Бирюзовый"]]
const FACADES := [["e9ebee", "Белый"], ["2a2d33", "Чёрный"], ["9aa0a8", "Серый"], ["8e4630", "Красный кирпич"], ["c9b38c", "Песочный"], ["23425f", "Синий"], ["b01418", "Красный"], ["2f5a42", "Зелёный"]]
const ACCENTS := ["ffb020", "e02020", "2bb5c8", "3fa34d", "2a62d9", "8a4bd0", "ffffff", "ff6a00", "f0d020", "ff4f8b"]
## id: name, wage a day, how many fit in (of the size), what they do
const ROLES := {
	"seller": ["Продавец", 150, "Говорит с покупателями: один успевает на 2 посетителя в час"],
	"manager": ["Управляющий", 260, "Сам переставляет машины со склада в зал и дозаказывает проданное"],
	"mech": ["Механик", 170, "Готовит машины к выдаче: репутация растёт быстрее"],
	"guard": ["Охранник", 130, "Без охраны из салона иногда воруют"],
	"cleaner": ["Уборщик", 90, "В чистом салоне покупают охотнее"],
}
const ROLE_ORDER := ["seller", "manager", "mech", "guard", "cleaner"]
const PROMOS := {
	"sale10": ["Распродажа −10 %", 0.10, 1.7, 0.03, "Все цены ниже на десятую часть"],
	"sale20": ["Большая распродажа −20 %", 0.20, 2.4, 0.05, "Очередь у дверей, прибыли почти нет"],
	"credit": ["Рассрочка 0 %", 0.035, 1.45, 0.02, "Банку платите вы: 3,5 % цены. Берут и дорогие машины"],
	"gift": ["Подарки: шины и страховка", 0.02, 1.3, 0.01, "Недорого и приятно, помогает репутации"],
	"test": ["Неделя тест-драйвов", 0.01, 1.35, 0.03, "Попробовать может каждый"],
}
const PROMO_ORDER := ["sale10", "sale20", "credit", "gift", "test"]
const OPEN := 9.0
const CLOSE := 21.0
const TAX := 0.08
const M_NAMES := ["Артур", "Диего", "Лукас", "Омар", "Феликс", "Марк", "Рубен", "Тео", "Иван", "Кевин", "Пабло", "Стефан"]
const F_NAMES := ["Анна", "Бьянка", "Вивиан", "Джулия", "Инес", "Клара", "Лаура", "Моника", "Нина", "Софи", "Тереза", "Эмма"]
const LAST := ["Рейес", "Нортон", "Вега", "Каррера", "Линд", "Мейсон", "Ортис", "Паркер", "Сильва", "Томпсон", "Хилл", "Чен", "Эспиноса", "Коваль"]

# ------------------------------------------------------------------ the building
static func new_building(size := "s", arch := "glass", nm := "") -> Dictionary:
	var b := {"kind": "dealer", "name": nm if nm != "" else (String(AutoBrand.brand().get("name", "")) if AutoBrand.has_brand() else "Мой автосалон"), "size": size, "arch": arch,
		"rooms": [], "look": {"wall": "f2f2ef", "floor": "e4e4e2", "light": "ffffff", "power": 1.0, "facade": "e9ebee", "accent": "ffb020"},
		"slots": [], "stock": [], "staff": [], "wage": 1.0, "promo": {}, "ads": 0, "rep": 50.0, "till": 0.0, "log": [], "sold": 0, "total": 0, "orders": [],
		"queue": 0.0, "day": {"vis": 0, "sold": 0, "rev": 0, "cost": 0}, "auto": true, "why": {}, "best": {}, "uid": 1, "applicants": [], "app_day": -1}
	(b["slots"] as Array).resize(slot_count(b))
	return b

## the buildings that stand ready for sale
static func preset(id: String) -> Dictionary:
	var b: Dictionary
	match id:
		"mid":
			b = new_building("m", "glass", "Мидтаун Моторс")
			b["rooms"] = ["office", "lounge"]
			(b["look"] as Dictionary).merge({"facade": "e9ebee", "accent": "2a62d9"}, true)
		"rust":
			b = new_building("s", "loft", "Старый цех")
			(b["look"] as Dictionary).merge({"facade": "8e4630", "wall": "9a5b3a", "floor": "6f7378", "accent": "ff6a00", "light": "fff4e0"}, true)
		_:
			b = new_building("l", "classic", "Лагуна Авто")
			b["rooms"] = ["office", "vip", "lounge"]
			(b["look"] as Dictionary).merge({"facade": "e9ebee", "wall": "d9d4c8", "floor": "b9b2a4", "accent": "f0d020"}, true)
	(b["slots"] as Array).resize(slot_count(b))
	return b

static func st(id: String) -> Dictionary:
	var s := Land.site(id)
	return s if String(s.get("kind", "")) == "dealer" else {}

static func owned() -> Array:
	return Land.of_kind("dealer")

static func size_row(b: Dictionary) -> Array:
	return SIZES.get(String(b.get("size", "s")), SIZES["s"])

static func arch_row(b: Dictionary) -> Array:
	for a in ARCHS:
		if String(a[0]) == String(b.get("arch", "glass")):
			return a
	return ARCHS[0]

static func has_room(b: Dictionary, r: String) -> bool:
	return r in (b.get("rooms", []) as Array)

static func slot_count(b: Dictionary) -> int:
	var s := size_row(b)
	return int(s[4]) * 2 * int(s[5]) + (3 if has_room(b, "vip") else 0)

static func yard(b: Dictionary) -> int:
	return int(size_row(b)[8]) + (30 if has_room(b, "store") else 0) if not EmpireCheat.room() else EmpireCheat.PLENTY

## width of the whole building with its wings
static func width(b: Dictionary) -> float:
	var w := float(size_row(b)[1])
	for r in b["rooms"]:
		w += float(ROOMS[r][1])
	return w

static func building_cost(b: Dictionary) -> int:
	var c := float(size_row(b)[6]) * float(arch_row(b)[2])
	for r in b["rooms"]:
		c += float(ROOMS[r][2])
	return int(c)

## does it stand on this plot: the wings go left and right in turn, so the longer side counts
static func fits(id: String, b: Dictionary) -> bool:
	var p := Land.place(id)
	if p.is_empty():
		return false
	var side := [0.0, 0.0]
	var k := 0
	for r in b["rooms"]:
		side[k % 2] += float(ROOMS[r][1])
		k += 1
	return float(size_row(b)[1]) * 0.5 + maxf(side[0], side[1]) <= float(p["w"]) * 0.5 - 2.0 and float(size_row(b)[2]) + 24.0 + 12.0 <= float(p["d"])

static func build(id: String, size: String, arch: String, nm := "") -> String:
	if not Land.owned(id):
		return "Сначала купите участок."
	if Land.kind_of(id) != "":
		return "Участок уже занят: сначала снесите старое здание."
	var b := new_building(size, arch, nm)
	if not fits(id, b):
		return "На этом участке такое здание не поместится."
	var c := building_cost(b)
	if not Game.spend(c, "Строительство автосалона"):
		return "Не хватает денег: нужно $%s." % Life.fmt(c)
	b["applicants"] = []
	Land.build(id, b)
	Progress.count("dealers")
	return ""

## the hall is rebuilt larger, smaller or in another style: the difference is paid (a third of it comes back)
static func rebuild(id: String, size: String, arch: String) -> String:
	var b := st(id)
	if b.is_empty():
		return "Здесь нет автосалона."
	var e := Land.can_leave(id)
	if e != "" and size != String(b["size"]):
		return e
	var n := b.duplicate()
	n["size"] = size
	n["arch"] = arch
	if not fits(id, n):
		return "На этом участке такое здание не поместится."
	var diff := building_cost(n) - building_cost(b)
	if diff > 0 and not Game.spend(diff, "Перестройка: " + String(b["name"])):
		return "Не хватает денег: нужно $%s." % Life.fmt(diff)
	if diff < 0:
		Bank.credit(-diff / 3, "Перестройка: остаток материалов")
	b["size"] = size
	b["arch"] = arch
	_fit_slots(b)
	Land.changed(id)
	return ""

static func add_room(id: String, room: String) -> String:
	var b := st(id)
	if b.is_empty() or not ROOMS.has(room):
		return "Такого помещения нет."
	if has_room(b, room):
		return "Такое помещение уже есть."
	var n := b.duplicate()
	n["rooms"] = (b["rooms"] as Array).duplicate()
	(n["rooms"] as Array).append(room)
	if not fits(id, n):
		return "Не хватает места: участок слишком узкий."
	var c := int(ROOMS[room][2])
	if not Game.spend(c, "Пристройка: %s" % ROOMS[room][0]):
		return "Не хватает денег: нужно $%s." % Life.fmt(c)
	(b["rooms"] as Array).append(room)
	_fit_slots(b)
	Progress.add_xp(60, "biz")
	Land.changed(id)
	return ""

static func drop_room(id: String, room: String) -> String:
	var b := st(id)
	if not has_room(b, room):
		return "Такого помещения нет."
	var e := Land.can_leave(id)
	if e != "":
		return e
	(b["rooms"] as Array).erase(room)
	Bank.credit(int(ROOMS[room][2]) / 3, "Снос пристройки: %s" % ROOMS[room][0])
	_fit_slots(b)
	Land.changed(id)
	return ""

## as many places as the building has now; cars without one go to the yard
static func _fit_slots(b: Dictionary) -> void:
	var s: Array = b["slots"]
	var n := slot_count(b)
	while s.size() > n:
		var c: Variant = s.pop_back()
		if c != null:
			(b["stock"] as Array).append(c)
	while s.size() < n:
		s.append(null)

static func set_look(id: String, key: String, v: Variant) -> void:
	var b := st(id)
	if b.is_empty():
		return
	(b["look"] as Dictionary)[key] = v
	Land.changed(id)

static func rename(id: String, nm: String) -> String:
	nm = nm.strip_edges().left(24)
	if nm.length() < 2:
		return "Слишком короткое название."
	st(id)["name"] = nm
	Land.changed(id)
	return ""

# ------------------------------------------------------------------ cars
static func maker_price(model: String, n := 1) -> int:
	var sp := VehicleCatalog.spec(model)
	if sp.has("own"):
		return int(float(sp["cost"]) * 1.25)       # another works builds it to the player's drawings
	return int(CarMarket.list_price(model) * (0.82 if n < 5 else (0.8 if n < 10 else 0.78)))

static func market_price(model: String) -> int:
	return CarMarket.list_price(model)

## makes that can be ordered: every real one and the player's own models
static func catalogue(brand := "") -> Array:
	var out := []
	if brand == "own":
		for m: Dictionary in AutoBrand.models():
			if not m.get("retired", false):
				out.append(String(m["id"]))
		return out
	for m2 in CarMarket._pool():
		if not fits_hall(String(m2)):
			continue
		if brand == "" or RealCars.brand_of(VehicleCatalog.spec(String(m2))) == brand:
			out.append(String(m2))
	out.sort_custom(func(a: String, b: String) -> bool: return market_price(a) < market_price(b))
	return out

## bicycles and buses are not sold in a showroom
static func fits_hall(model: String) -> bool:
	var sp := VehicleCatalog.spec(model)
	return String(sp["kind"]) == "car" and not String(sp.get("cls", "")) in ["bus", "truck"]

static func count(b: Dictionary) -> int:
	var n := (b["stock"] as Array).size()
	for s in b["slots"]:
		n += int(s != null)
	for o in b["orders"]:
		n += int(o["n"])
	return n

static func shown(b: Dictionary) -> int:
	var n := 0
	for s in b["slots"]:
		n += int(s != null)
	return n

static func room_for(b: Dictionary) -> int:
	return maxi(0, yard(b) + slot_count(b) - count(b))

static func new_car(b: Dictionary, model: String, color: String, cost: int) -> Dictionary:
	b["uid"] = int(b["uid"]) + 1
	var sp := VehicleCatalog.spec(model)
	var c2 := String((sp.get("design", {}) as Dictionary).get("c2", "e5e5e5")) if sp.has("own") else "e5e5e5"
	return {"u": int(b["uid"]), "m": model, "color": color, "color2": c2, "price": usual_price(b, model), "disc": 0.0, "cost": cost, "day": Game.day}

## the price a new car of a model gets: what the player asked for the last one, else the maker's
static func usual_price(b: Dictionary, model: String) -> int:
	var own: Dictionary = b.get("prices", {})
	return int(own.get(model, market_price(model)))

static func any_color(model: String) -> String:
	var sp := VehicleCatalog.spec(model)
	if sp.has("own"):
		var d: Dictionary = sp["design"]
		return String(d.get("c1", "b01418")) if randf() < 0.45 else String(AutoBrand.COLORS[randi() % AutoBrand.COLORS.size()])
	var r := RandomNumberGenerator.new()
	r.randomize()
	return VehicleCatalog.pick_color(model, r).to_html(false)

## cars ordered from the maker: paid at once, brought by a lorry some hours later
static func order(id: String, model: String, n: int, color := "", src := "maker") -> String:
	var b := st(id)
	if b.is_empty():
		return "Здесь нет автосалона."
	n = clampi(n, 1, 50 if not EmpireCheat.room() else 1000)
	if room_for(b) < n:
		return "Столько не поместится: свободных мест %d." % room_for(b)
	var cost := 0
	var each := 0
	if src == "factory":
		if Factory.in_store(model) < n:
			return "На складе завода столько нет: %d." % Factory.in_store(model)
		each = Factory.unit_cost(model)
		cost = 400 * n        # only the way there
	else:
		if VehicleCatalog.spec(model).has("own") and not AutoBrand.can_make(model):
			return "Серия закончилась или модель снята с производства."
		each = maker_price(model, n)
		cost = each * n
	if not Game.spend(cost, "Заказ машин: %s × %d" % [CarMarket.title({"model": model}), n]):
		return "Не хватает денег: нужно $%s." % Life.fmt(cost)
	if src == "factory":
		Factory.take(model, n)
	elif VehicleCatalog.spec(model).has("own"):
		var md := AutoBrand.model(model)
		md["made"] = int(md["made"]) + n
	(b["orders"] as Array).append({"m": model, "n": n, "c": color, "cost": each, "at": Game.day * 24.0 + Game.time_hours + (2.0 if src == "factory" else randf_range(4.0, 9.0)), "src": src})
	return ""

static func _arrive(id: String, b: Dictionary, o: Dictionary) -> void:
	for k in int(o["n"]):
		var c := String(o["c"]) if String(o["c"]) != "" else any_color(String(o["m"]))
		(b["stock"] as Array).append(new_car(b, String(o["m"]), c, int(o["cost"])))
	PhoneData.message("biz", "«%s»: привезли %s × %d." % [b["name"], CarMarket.title({"model": o["m"]}), int(o["n"])])
	if bool(b["auto"]) or has_staff(b, "manager"):
		fill(b)
	Land.changed(id)

## cars from the yard into the empty places of the showroom, different models first
static func fill(b: Dictionary) -> int:
	var n := 0
	var seen := {}
	for s in b["slots"]:
		if s != null:
			seen[String(s["m"])] = int(seen.get(String(s["m"]), 0)) + 1
	for i in (b["slots"] as Array).size():
		if b["slots"][i] != null or (b["stock"] as Array).is_empty():
			continue
		var best := 0
		var bn := 1 << 30
		for k in (b["stock"] as Array).size():
			var c := int(seen.get(String(b["stock"][k]["m"]), 0))
			if c < bn:
				bn = c
				best = k
		var car: Dictionary = (b["stock"] as Array).pop_at(best)
		b["slots"][i] = car
		seen[String(car["m"])] = bn + 1
		n += 1
	return n

static func fill_hall(id: String) -> int:
	var n := fill(st(id))
	if n > 0:
		Land.changed(id)
	return n

static func to_yard(id: String, slot: int) -> void:
	var b := st(id)
	if slot >= 0 and slot < (b["slots"] as Array).size() and b["slots"][slot] != null:
		(b["stock"] as Array).append(b["slots"][slot])
		b["slots"][slot] = null
		Land.changed(id)

static func to_slot(id: String, uid: int, slot: int) -> void:
	var b := st(id)
	for k in (b["stock"] as Array).size():
		if int(b["stock"][k]["u"]) == uid:
			var c: Dictionary = (b["stock"] as Array).pop_at(k)
			if b["slots"][slot] != null:
				(b["stock"] as Array).append(b["slots"][slot])
			b["slots"][slot] = c
			Land.changed(id)
			return

## the player's own car goes on sale here (it leaves his garage)
static func offer_own(id: String, car_id: int) -> String:
	var b := st(id)
	var rec := Game.get_owned_vehicle(car_id)
	if rec.is_empty():
		return "Этой машины у вас нет."
	if not fits_hall(String(rec["model"])):
		return "В салоне продаются только легковые автомобили."
	if room_for(b) < 1:
		return "Мест больше нет."
	var worth := CarMarket.value(rec)
	if not Game.remove_owned_vehicle(car_id):
		return "Сначала выйдите из этой машины."
	var c := new_car(b, String(rec["model"]), String(rec["color"]), int(worth * 0.8))
	c["color2"] = String(rec.get("color2", "e5e5e5"))
	c["price"] = worth
	c["rec"] = rec
	(b["stock"] as Array).append(c)
	fill(b)
	Land.changed(id)
	return ""

## the player takes a car out of the dealership for himself
static func take_out(id: String, uid: int) -> Dictionary:
	var b := st(id)
	for list in ["stock", "slots"]:
		var l: Array = b[list]
		for k in l.size():
			if l[k] != null and int(l[k]["u"]) == uid:
				var c: Dictionary = l[k]
				if list == "stock":
					l.remove_at(k)
				else:
					l[k] = null
				var rec: Dictionary
				if c.has("rec"):
					rec = c["rec"]
					Game.owned_vehicles.append(rec)
				else:
					rec = Game.add_owned_vehicle(String(c["m"]), Color(String(c["color"])), Color(String(c["color2"])))
					rec["paid"] = int(c["cost"])
				Land.changed(id)
				return rec
	return {}

static func find(b: Dictionary, uid: int) -> Dictionary:
	for l in [b["slots"], b["stock"]]:
		for c in l:
			if c != null and int(c["u"]) == uid:
				return c
	return {}

## the price of a model in this dealership (for all its cars here and the ones still to come)
static func set_price(id: String, model: String, price: int) -> void:
	var b := st(id)
	if not b.has("prices"):
		b["prices"] = {}
	price = clampi(price, 500, 100000000)
	b["prices"][model] = price
	for l in [b["slots"], b["stock"]]:
		for c in l:
			if c != null and String(c["m"]) == model and not c.has("rec"):
				c["price"] = price
	_retag(id)

static func set_discount(id: String, model: String, disc: float) -> void:
	var b := st(id)
	for l in [b["slots"], b["stock"]]:
		for c in l:
			if c != null and String(c["m"]) == model:
				c["disc"] = clampf(disc, 0.0, 0.5)
	_retag(id)

static func _retag(id: String) -> void:
	var w := GameWorld.instance
	if w != null and w.empire != null:
		w.empire.retag(id)

static func promo(b: Dictionary) -> Array:
	var p: Dictionary = b.get("promo", {})
	return PROMOS.get(String(p.get("id", "")), []) if int(p.get("days", 0)) > 0 else []

## what the customer pays now
static func ask(b: Dictionary, c: Dictionary) -> int:
	var p := promo(b)
	var off := float(c.get("disc", 0.0))
	if not p.is_empty() and String(b["promo"]["id"]).begins_with("sale"):
		off = 1.0 - (1.0 - off) * (1.0 - float(p[1]))
	return int(float(c["price"]) * (1.0 - off))

static func goods_value(b: Dictionary) -> int:
	var t := 0
	for l in [b["slots"], b["stock"]]:
		for c in l:
			if c != null:
				t += int(c["cost"])
	for o in b["orders"]:
		t += int(o["cost"]) * int(o["n"])
	return t

static func clear_out(id: String) -> void:
	var b := st(id)
	if b.is_empty():
		return
	for l in [b["slots"], b["stock"]]:
		for c in l:
			if c != null and c.has("rec"):
				Game.owned_vehicles.append(c["rec"])       # his own cars go back to him

# ------------------------------------------------------------------ people
static func has_staff(b: Dictionary, role: String) -> bool:
	return staff_n(b, role) > 0

static func staff_n(b: Dictionary, role: String) -> int:
	var n := 0
	for p in b["staff"]:
		n += int(String(p["r"]) == role)
	return n

static func staff_max(b: Dictionary, role: String) -> int:
	var k := SIZE_ORDER.find(String(b["size"]))
	return {"seller": [2, 4, 6, 10], "manager": [1, 1, 1, 2], "mech": [1, 2, 3, 5], "guard": [1, 1, 2, 3], "cleaner": [1, 1, 2, 3]}[role][k]

static func wage_of(b: Dictionary, p: Dictionary) -> int:
	return int(float(p["w"]) * float(b["wage"]))

static func wages(b: Dictionary) -> int:
	var t := 0
	for p in b["staff"]:
		t += wage_of(b, p)
	return t

## people looking for a job here: new faces every day
static func applicants(id: String) -> Array:
	var b := st(id)
	if int(b.get("app_day", -1)) != Game.day or (b["applicants"] as Array).is_empty():
		b["app_day"] = Game.day
		b["applicants"] = []
		for k in 8:
			(b["applicants"] as Array).append(person(ROLE_ORDER[k % 5] if k < 5 else "seller"))
	return b["applicants"]

static func person(role: String) -> Dictionary:
	var f := randf() < 0.5
	var sk := clampi(1 + int(randf() * randf() * 5.0), 1, 5)
	return {"n": "%s %s" % [(F_NAMES if f else M_NAMES)[randi() % 12], LAST[randi() % LAST.size()]], "r": role, "sk": sk, "x": 0.0,
		"w": int(int(ROLES[role][1]) * (0.75 + 0.22 * sk) / 5.0) * 5, "f": f, "seed": randi() % 100000}

static func hire(id: String, k: int) -> String:
	var b := st(id)
	var list := applicants(id)
	if k < 0 or k >= list.size():
		return "Этот человек уже нашёл другую работу."
	var p: Dictionary = list[k]
	if staff_n(b, String(p["r"])) >= staff_max(b, String(p["r"])):
		return "Больше людей на этой должности здесь не нужно."
	if not Game.spend(int(p["w"]), "Наём: " + String(p["n"])):
		return "Не хватает денег."
	list.remove_at(k)
	(b["staff"] as Array).append(p)
	Progress.add_xp(8, "biz")
	Land.changed(id)
	return ""

static func fire(id: String, k: int) -> void:
	var b := st(id)
	if k >= 0 and k < (b["staff"] as Array).size():
		(b["staff"] as Array).remove_at(k)
		Land.changed(id)

static func skill(b: Dictionary, role: String) -> float:
	var t := 0.0
	var n := 0
	for p in b["staff"]:
		if String(p["r"]) == role:
			t += float(p["sk"])
			n += 1
	return t / n if n > 0 else 0.0

# ------------------------------------------------------------------ customers
static func is_open(h := -1.0) -> bool:
	var t := Game.time_hours if h < 0.0 else h
	return t >= OPEN and t < CLOSE

static func hour_curve(h: float) -> float:
	if h < OPEN or h >= CLOSE:
		return 0.0
	return 0.55 + 0.75 * exp(-pow((h - 13.0) / 2.2, 2.0)) + 0.85 * exp(-pow((h - 18.0) / 1.8, 2.0))

## customers an hour with what the place offers now
static func rate(id: String, b: Dictionary) -> float:
	var kinds := {}
	for s in b["slots"]:
		if s != null:
			kinds[String(s["m"])] = true
	if kinds.is_empty():
		return 0.0
	var r := float(size_row(b)[7]) * Land.traffic(id) * (0.45 + 1.1 * float(b["rep"]) / 100.0) * clampf(0.45 + 0.09 * kinds.size(), 0.0, 1.6)
	if int(b["ads"]) > 0:
		r *= 1.5
	var p := promo(b)
	if not p.is_empty():
		r *= float(p[2])
	if Game.weather in ["storm", "heavy_rain", "snow"]:
		r *= 0.6
	return r

const WANTS := [["city", 0.3], ["family", 0.24], ["sport", 0.17], ["lux", 0.13], ["work", 0.16]]
## which wishes a car fits: 0…1
static func suits(sp: Dictionary, want: String) -> float:
	var cls := String(sp.get("cls", "sedan"))
	var top := float(sp.get("top", 180.0))
	var price := float(sp.get("price", 30000))
	match want:
		"city": return 1.0 if cls in ["compact", "hatch", "city", "sedan"] else (0.6 if cls in ["suv", "wagon", "crossover"] else 0.3)
		"family": return 1.0 if cls in ["suv", "wagon", "crossover", "sedan", "van", "minivan"] else 0.3
		"sport": return clampf((top - 190.0) / 90.0, 0.1, 1.0)
		"lux": return clampf((price - 40000.0) / 80000.0, 0.1, 1.0)
		"work": return 1.0 if cls in ["pickup", "van", "offroad", "suv", "truck"] else 0.35
	return 0.5

static func budget(id: String, b: Dictionary, r: RandomNumberGenerator) -> float:
	var m := 34000.0 * Land.wealth(id) * exp(r.randfn(0.0, 0.62))
	if has_room(b, "vip") and r.randf() < 0.16:
		m *= r.randf_range(4.0, 14.0)
	elif r.randf() < 0.04:
		m *= r.randf_range(4.0, 9.0)
	return m

## one customer: which cars he looks at, what he thinks and whether he buys. Nothing is changed here.
static func customer(id: String, b: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var roll := r.randf()
	var want := "city"
	for w in WANTS:
		roll -= float(w[1])
		if roll <= 0.0:
			want = String(w[0])
			break
	var purse := budget(id, b, r)
	var p := promo(b)
	if not p.is_empty() and String(b["promo"]["id"]) == "credit":
		purse *= 1.35
	var list := []
	for i in (b["slots"] as Array).size():
		var c: Variant = b["slots"][i]
		if c == null:
			continue
		var sp := VehicleCatalog.spec(String(c["m"]))
		var pr := float(ask(b, c))
		var fair := float(CarMarket.value(c["rec"])) if c.has("rec") else float(market_price(String(c["m"])))
		if has_room(b, "service"):
			fair *= 1.04
		var ratio := pr / maxf(fair, 1.0)
		var like := suits(sp, want) * 0.6 + 0.25 * clampf(pr / maxf(purse, 1.0), 0.0, 1.0) + r.randf_range(0.0, 0.35)
		if sp.has("own"):
			like += 0.12 * (AutoBrand.rep() - 40.0) / 60.0 + (0.2 if Expo.hype(String(c["m"])) > 1.0 else 0.0)          # (seen at a show)
		like += clampf((1.0 - ratio) * 1.6, -0.6, 0.45)
		list.append([like, i, pr, ratio])
	list.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var look := []
	for k in mini(list.size(), r.randi_range(2, 4)):
		look.append(int(list[k][1]))
	var out := {"want": want, "purse": purse, "look": look, "buy": -1, "why": "empty", "price": 0}
	if list.is_empty():
		return out
	var top: Array = list[0]
	for q in list:
		if float(q[2]) <= purse * 1.08:
			top = q
			break
	if float(top[2]) > purse * 1.08:
		out["why"] = "purse"
		return out
	out["price"] = int(top[2])
	if int(top[1]) not in look:
		look[look.size() - 1] = int(top[1])
	if float(top[3]) > 1.22:
		out["why"] = "dear"
		return out
	# somebody must have time for him
	var sellers := staff_n(b, "seller")
	var busy := rate(id, b) * hour_curve(clampf(Game.time_hours, OPEN, CLOSE - 0.1)) / maxf(sellers * 2.0, 0.01)
	if sellers == 0 or (busy > 1.0 and r.randf() > 1.0 / busy):
		if r.randf() < (0.85 if sellers == 0 else 0.7):
			out["why"] = "nobody"
			return out
	var chance := 0.34 * clampf(0.35 + float(top[0]), 0.2, 1.4) * clampf(1.9 - 0.95 * float(top[3]), 0.1, 1.5)
	chance *= 0.8 + 0.1 * skill(b, "seller")
	chance *= clampf(0.75 + 0.3 * float(b["wage"]), 0.8, 1.15)
	chance *= 1.12 if has_room(b, "office") else 1.0
	chance *= 1.1 if has_room(b, "lounge") else 1.0
	chance *= 1.06 if has_staff(b, "cleaner") else 0.92
	chance *= 1.0 + 0.012 * Progress.skill_level("trade")
	if r.randf() < chance:
		out["buy"] = int(top[1])
		out["uid"] = int(b["slots"][int(top[1])]["u"])
		out["why"] = "bought"
	else:
		out["why"] = "thinks"
	return out

const WHY := {"empty": "нечего смотреть", "purse": "дорого для кошелька", "dear": "цена выше рынка", "nobody": "не дождались продавца", "thinks": "ушли подумать", "bought": "купили"}

## the visit is over: counted, and the car changes hands
static func settle(id: String, b: Dictionary, v: Dictionary) -> bool:
	var d: Dictionary = b["day"]
	d["vis"] = int(d["vis"]) + 1
	b["visits"] = int(b.get("visits", 0)) + 1
	var why: Dictionary = b["why"]
	var bought := false
	if String(v["why"]) == "bought":
		var i := int(v["buy"])
		var c: Variant = b["slots"][i] if i >= 0 and i < (b["slots"] as Array).size() else null
		if c != null and int(c["u"]) == int(v.get("uid", -1)):
			_sold(id, b, i, c)
			bought = true
		else:
			v["why"] = "thinks"       # somebody was faster, or the player took it away
	why[String(v["why"])] = int(why.get(String(v["why"]), 0)) + 1
	match String(v["why"]):
		"bought": b["rep"] = minf(100.0, float(b["rep"]) + 0.35 + 0.1 * skill(b, "mech"))
		"nobody": b["rep"] = maxf(5.0, float(b["rep"]) - 0.3)
		"dear": b["rep"] = maxf(5.0, float(b["rep"]) - 0.12)
	return bought

static func _sold(id: String, b: Dictionary, slot: int, c: Dictionary) -> void:
	var pr := ask(b, c)
	var p := promo(b)
	if not p.is_empty() and not String(b["promo"]["id"]).begins_with("sale"):
		pr = int(pr * (1.0 - float(p[1])))
	b["slots"][slot] = null
	b["till"] = float(b["till"]) + pr
	b["sold"] = int(b["sold"]) + 1
	var d: Dictionary = b["day"]
	d["sold"] = int(d["sold"]) + 1
	d["rev"] = int(d["rev"]) + pr
	d["cost"] = int(d["cost"]) + int(c["cost"])
	var best: Dictionary = b["best"]
	best[String(c["m"])] = int(best.get(String(c["m"]), 0)) + 1
	for q in b["staff"]:
		if String(q["r"]) == "seller":
			q["x"] = float(q.get("x", 0.0)) + 1.0 / maxf(staff_n(b, "seller"), 1.0)
			if float(q["x"]) > 14.0 * float(q["sk"]) and int(q["sk"]) < 5:
				q["sk"] = int(q["sk"]) + 1
				q["x"] = 0.0
	if VehicleCatalog.spec(String(c["m"])).has("own"):
		var e := AutoBrand.st()
		var md := AutoBrand.model(String(c["m"]))
		if not md.is_empty():
			md["sold"] = int(md["sold"]) + 1
			e["sold"] = int(e["sold"]) + 1
			e["income"] = int(e["income"]) + pr
			AutoBrand.add_rep(0.25 + 0.5 * AutoBrand.quality(md))
	Progress.count("dealer_sales")
	Progress.train("trade", 0.1)
	# the next one from the yard takes its place
	if bool(b["auto"]) or has_staff(b, "manager"):
		fill(b)
	if bool(b.get("reorder", false)) and has_staff(b, "manager") and not c.has("rec"):
		var src := "factory" if Factory.in_store(String(c["m"])) > 0 else "maker"
		order(id, String(c["m"]), 1, "", src)

# ------------------------------------------------------------------ time
static func tick(hours: float) -> void:
	var now := Game.day * 24.0 + Game.time_hours
	for id: String in owned():
		var b := st(id)
		for o in (b["orders"] as Array).duplicate():
			if now >= float(o["at"]):
				(b["orders"] as Array).erase(o)
				_arrive(id, b, o)
		if not is_open():
			b["queue"] = 0.0
			continue
		b["queue"] = float(b["queue"]) + rate(id, b) * hour_curve(Game.time_hours) * hours
		var w := GameWorld.instance
		var live := w != null and w.empire != null and w.empire.live(id)
		var keep := 3.0 if live else 0.0        # these really walk in, as the player is there
		var r := RandomNumberGenerator.new()
		r.randomize()
		var n0 := int(b["sold"])
		while float(b["queue"]) >= 1.0 + keep:
			b["queue"] = float(b["queue"]) - 1.0
			settle(id, b, customer(id, b, r))
		if live and int(b["sold"]) != n0:
			Land.changed(id)
		if not has_staff(b, "guard") and shown(b) > 0 and randf() < 0.0012 * hours:
			_theft(id, b)

static func _theft(id: String, b: Dictionary) -> void:
	for i in (b["slots"] as Array).size():
		var c: Variant = b["slots"][i]
		if c != null and not c.has("rec"):
			b["slots"][i] = null
			PhoneData.message("biz", "«%s»: ночью угнали %s. Охраны не было…" % [b["name"], CarMarket.title({"model": c["m"]})], true)
			Land.changed(id)
			return

static func costs(b: Dictionary) -> int:
	return wages(b) + int(size_row(b)[9]) + 120 * (b["rooms"] as Array).size()

static func daily() -> void:
	for id: String in owned():
		var b := st(id)
		var d: Dictionary = b["day"]
		var till := int(float(b["till"]))
		var run := costs(b)
		var tax := int(maxf(till - int(d["cost"]), 0.0) * TAX)
		var net := till - run - tax
		b["till"] = 0.0
		var profit := till - int(d["cost"]) - run - tax
		b["total"] = int(b["total"]) + profit
		(b["log"] as Array).push_front({"d": Game.day - 1, "vis": int(d["vis"]), "sold": int(d["sold"]), "rev": till, "cost": int(d["cost"]), "run": run, "tax": tax, "profit": profit})
		if (b["log"] as Array).size() > 14:
			(b["log"] as Array).resize(14)
		b["day"] = {"vis": 0, "sold": 0, "rev": 0, "cost": 0}
		if net > 0:
			Bank.credit(net, "Автосалон «%s»" % b["name"])
			Progress.count("biz_profit", maxi(profit, 0))
		elif net < 0:
			if Game.charge(-net, "Расходы автосалона «%s»" % b["name"]) > 0 and not (b["staff"] as Array).is_empty():
				var gone: Dictionary = (b["staff"] as Array).pop_back()
				PhoneData.message("biz", "«%s»: нечем платить зарплату — %s уволился." % [b["name"], gone["n"]], true)
		if int(d["vis"]) > 0:
			PhoneData.message("biz", "«%s» за день: посетителей %d, продано %d, прибыль $%s." % [b["name"], int(d["vis"]), int(d["sold"]), Life.fmt(profit)])
		var pr: Dictionary = b["promo"]
		if int(pr.get("days", 0)) > 0:
			pr["days"] = int(pr["days"]) - 1
			if int(pr["days"]) == 0:
				PhoneData.message("biz", "«%s»: акция «%s» закончилась." % [b["name"], PROMOS[pr["id"]][0]])
		if int(b["ads"]) > 0:
			b["ads"] = int(b["ads"]) - 1
		b["rep"] = move_toward(float(b["rep"]), 50.0, 0.6)

## what a usual day brings at the present prices
static func estimate(id: String) -> int:
	var b := st(id)
	if b.is_empty():
		return 0
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var got := 0.0
	const N := 60
	for k in N:
		var v := customer(id, b, r)
		if int(v["buy"]) >= 0:
			got += ask(b, b["slots"][int(v["buy"])]) - int(b["slots"][int(v["buy"])]["cost"])
	var visits := rate(id, b) * 11.0
	return int(got / N * visits * (1.0 - TAX)) - costs(b)

static func total_estimate() -> int:
	var t := 0
	for id: String in owned():
		t += estimate(id)
	return t

static func start_promo(id: String, pid: String, days := 3) -> String:
	var b := st(id)
	if not PROMOS.has(pid):
		return "Такой акции нет."
	var c := promo_cost(id, pid, days)
	if not Game.spend(c, "Акция: %s" % PROMOS[pid][0]):
		return "Не хватает денег: нужно $%s." % Life.fmt(c)
	b["promo"] = {"id": pid, "days": days}
	b["rep"] = minf(100.0, float(b["rep"]) + 100.0 * float(PROMOS[pid][3]))
	_retag(id)
	return ""

static func promo_cost(id: String, pid: String, days: int) -> int:
	return int(float(size_row(st(id))[6]) * 0.0025 * days * (1.0 + float(PROMOS[pid][3]) * 8.0))

static func ad_cost(b: Dictionary) -> int:
	return int(float(size_row(b)[6]) * 0.012)

static func advertise(id: String) -> String:
	var b := st(id)
	if not Game.spend(ad_cost(b), "Реклама автосалона"):
		return "Не хватает денег: нужно $%s." % Life.fmt(ad_cost(b))
	b["ads"] = int(b["ads"]) + 3
	return ""
