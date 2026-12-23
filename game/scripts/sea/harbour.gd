class_name Harbour
extends RefCounted
## Goods by sea: the player's own cargo port (enterprise «port») stores containers, works off orders of other companies,
## buys goods where they are made and sells them where they are wanted, and ships the cars of his own factories overseas.
## Prices follow from the day alone; every sale presses them for a while.

## name, dollars a container
const GOODS := {"fruit": ["Фрукты", 5200], "fish": ["Рыба", 7600], "wood": ["Мебель", 9800], "coffee": ["Кофе", 12500], "cloth": ["Одежда", 17000], "parts": ["Автозапчасти", 26000], "tech": ["Электроника", 41000], "med": ["Лекарства", 58000]}
## where they are cheap (below 1) and dear
const BIAS := {
	"": {"fruit": 1.12, "fish": 1.05, "wood": 1.0, "coffee": 1.1, "cloth": 0.99, "parts": 0.93, "tech": 0.98, "med": 0.94},
	"aurora": {"fruit": 1.1, "fish": 0.84, "wood": 1.08, "coffee": 1.14, "cloth": 1.08, "parts": 1.04, "tech": 1.05, "med": 1.03},
	"sapphire": {"fruit": 0.95, "fish": 0.92, "wood": 1.12, "coffee": 1.03, "cloth": 1.12, "parts": 1.02, "tech": 1.08, "med": 1.05},
	"palma": {"fruit": 0.78, "fish": 0.98, "wood": 0.86, "coffee": 0.88, "cloth": 1.05, "parts": 1.08, "tech": 1.09, "med": 1.08},
	"fuego": {"fruit": 0.9, "fish": 1.02, "wood": 0.95, "coffee": 0.8, "cloth": 1.03, "parts": 1.1, "tech": 1.06, "med": 1.09},
	"deep": {"fruit": 1.06, "fish": 1.12, "wood": 1.02, "coffee": 1.0, "cloth": 0.86, "parts": 1.06, "tech": 0.9, "med": 1.02}}
const PLACES := ["", "aurora", "sapphire", "palma", "fuego", "deep"]
const CLIENTS := ["Залив Карго", "Паломар Фрут", "Бриз Электроник", "Кейн Холдинг", "Гурман и Ко", "Вега Авто", "Норд Марин", "Отель Лагуна", "Фермы Сан-Мирадо", "Сапфир Ритейл"]
const GLUT := 700.0              # so many containers sold at once halve the price

static func st() -> Dictionary:
	var s := Sea.st()
	if not s.has("trade"):
		s["trade"] = {"moves": [], "jobs": [], "offers": [], "glut": {}, "sum": 0, "n": 0, "crane": 0, "day": -1}
	return s["trade"]

static func port() -> Dictionary:
	var l := Firm.of_kind("port")
	return Firm.rec(l[0]) if not l.is_empty() else {}

## what of it stands in the passenger port (it is built anew when this changes)
static func halls() -> String:
	var b := port()
	return "" if b.is_empty() else "%d%d%s%s" % [Firm.part(b, "pass"), Firm.part(b, "cruise"), b["name"], (b.get("look", {}) as Dictionary).get("accent", "")]

static func has() -> bool:
	return Firm.has_kind("port")

static func room() -> int:
	var b := port()
	return 0 if b.is_empty() else 30 + 60 * (Firm.part(b, "box") + Firm.part(b, "store"))

## what stands in the port or is on its way through it
static func used() -> int:
	var n := 0
	for m: Dictionary in st()["moves"]:
		n += int(m["n"]) if not m.has("car") else int(m["n"]) / 4 + 1
	for j: Dictionary in st()["jobs"]:
		n += int(j["n"]) - int(float(j["done"]))
	return n

static func spare() -> int:
	return maxi(room() - used(), 0)

static func place_name(p: String) -> String:
	return "За океаном" if p == Sea.DEEP else Sea.port_name(p)

# ------------------------------------------------------------------ prices
static func _wave(key: String, day: int) -> float:
	var a := float(hash("%s:%d" % [key, day / 4]) % 1000) / 1000.0
	var b := float(hash("%s:%d" % [key, day / 4 + 1]) % 1000) / 1000.0
	return lerpf(a, b, float(day % 4) / 4.0) * 2.0 - 1.0

static func index(g: String, p: String, day := -1) -> float:
	var d := Game.day if day < 0 else day
	return float(BIAS[p][g]) * (1.0 + 0.09 * _wave(g + p, d) + 0.05 * _wave(g, d))

static func glut(key: String) -> float:
	return 1.0 / (1.0 + float((st()["glut"] as Dictionary).get(key, 0.0)) / GLUT)

static func buy_price(g: String, p: String) -> int:
	return int(float(GOODS[g][1]) * index(g, p))

## for the next container sold there
static func sell_price(g: String, p: String, n := 0) -> int:
	return int(float(GOODS[g][1]) * index(g, p) * 0.98 / (1.0 + (float((st()["glut"] as Dictionary).get("%s:%s" % [g, p], 0.0)) + n * 0.5) / GLUT))

static func km(a: String, b: String) -> float:
	return 22.0 if a == Sea.DEEP or b == Sea.DEEP else Sea.km(a, b)

## own cargo ships carry one's own goods at cost
static func freight(n: int, a: String, b: String) -> int:
	return int(n * (90.0 + 14.0 * km(a, b)) * (0.45 if own_ships() > 0 else 1.0))

static func own_ships() -> int:
	return Fleet.fleet().filter(func(u: Dictionary) -> bool: return Fleet.kind(u) == "cargo").size()

## hours: the cranes, then the sea
static func hours(n: int, a: String, b: String) -> float:
	return n / rate() + km(a, b) * 1000.0 / (float(Sea.TYPES["cargo"]["v"]) * Sea.HOUR)

## containers an hour through the hands of the people and the cranes
static func rate() -> float:
	var b := port()
	if b.is_empty():
		return 6.0
	return (6.0 + 9.0 * Firm.part(b, "box") + 4.0 * Firm.part(b, "store")) * clampf(Firm.service(b), 0.25, 1.2)

static func profit(g: String, n: int, a: String, b: String) -> int:
	return (sell_price(g, b, n) - buy_price(g, a)) * n - freight(n, a, b)

## the best that can be done today: [good, from, to, dollars for fifty]
static func ideas(most := 3) -> Array:
	var out := []
	for g: String in GOODS:
		var best := ["", "", "", -1]
		for a: String in PLACES:
			for b: String in PLACES:
				if a == b or a != "" and b != "":
					continue
				var p := profit(g, 50, a, b)
				if p > int(best[3]):
					best = [g, a, b, p]
		if int(best[3]) > 0:
			out.append(best)
	out.sort_custom(func(x: Array, y: Array) -> bool: return int(x[3]) > int(y[3]))
	return out.slice(0, most)

# ------------------------------------------------------------------ own trade
static func send(g: String, n: int, a: String, b: String) -> String:
	if not has():
		return "Для торговли нужен свой грузовой порт."
	if a == b or a != "" and b != "":
		return "Корабль идёт в ваш порт или из него."
	if n < 1 or n > spare():
		return "В порту свободно мест: %d. Постройте склад или терминал." % spare()
	var c := buy_price(g, a) * n + freight(n, a, b)
	if not Game.spend(c, "Груз: %s × %d" % [GOODS[g][0], n]):
		return "Нужно $%s." % Life.fmt(c)
	(st()["moves"] as Array).append({"g": g, "n": n, "from": a, "to": b, "cost": c, "t0": Sea.now() + n / rate(), "t1": Sea.now() + hours(n, a, b)})
	return ""

static func can_export() -> bool:
	return Firm.has_part("port", "auto")

static func car_index(p := Sea.DEEP) -> float:
	return 1.09 + 0.07 * _wave("cars" + p, Game.day)

## cars of one's own make from the stores of one's own factories
static func export(m: String, n: int) -> String:
	if not can_export():
		return "Постройте в порту автотерминал."
	if n < 1 or Factory.in_store(m) < n:
		return "На складах заводов столько нет."
	if n / 4 + 1 > spare():
		return "В порту нет места."
	var one := int(float(VehicleCatalog.spec(m).get("price", 0)) * car_index() * glut("car:" + m))
	var got := Factory.take(m, n)
	(st()["moves"] as Array).append({"car": m, "n": got, "from": "", "to": Sea.DEEP, "cost": 0, "pay": one * got, "t0": Sea.now() + 2.0, "t1": Sea.now() + 2.0 + hours(0, "", Sea.DEEP)})
	press("car:" + m, got * 3.0)
	return ""

static func press(key: String, n: float) -> void:
	var g: Dictionary = st()["glut"]
	g[key] = float(g.get(key, 0.0)) + n

static func _arrive(m: Dictionary) -> void:
	var got := 0
	if m.has("car"):
		got = int(m["pay"])
		Bank.credit(got, "Экспорт машин: %d шт." % int(m["n"]))
		_cars_sold(m)
	else:
		var n := int(m["n"])
		got = sell_price(m["g"], m["to"], n) * n
		press("%s:%s" % [m["g"], m["to"]], n)
		Bank.credit(got, "Продажа груза: %s × %d" % [GOODS[m["g"]][0], n])
		var p := got - int(m["cost"])
		st()["sum"] = int(st()["sum"]) + p
		PhoneData.message("biz", "%s × %d проданы (%s) за $%s. Итог сделки: %s$%s." % [GOODS[m["g"]][0], n, place_name(m["to"]), Life.fmt(got), "+" if p >= 0 else "−", Life.fmt(absi(p))])
	st()["n"] = int(st()["n"]) + int(m["n"])
	Progress.count("cargo", int(m["n"]))
	Progress.add_xp(30 + mini(int(m["n"]), 100), "biz")

static func _cars_sold(m: Dictionary) -> void:
	AutoBrand.add_rep(0.6)
	PhoneData.message("biz", "Ваши машины приплыли: %s × %d, выручка $%s." % [CarMarket.title({"model": m["car"]}), int(m["n"]), Life.fmt(int(m["pay"]))])

# ------------------------------------------------------------------ orders of others
static func offers() -> Array:
	var s := st()
	if int(s["day"]) != Game.day:
		s["day"] = Game.day
		s["offers"] = []
		var r := RandomNumberGenerator.new()
		r.seed = hash("cargo%d" % Game.day)
		for i in 4:
			var n: int = [20, 40, 70, 110][i] + r.randi_range(-6, 12)
			var to: String = PLACES[r.randi_range(1, 5)]
			(s["offers"] as Array).append({"who": CLIENTS[(r.randi() + i * 3) % CLIENTS.size()], "g": GOODS.keys()[r.randi() % GOODS.size()], "n": n, "to": to, "days": 1 + i / 2 + r.randi_range(0, 1),
				"pay": int(n * r.randf_range(620.0, 980.0) / 100.0) * 100, "done": 0.0})
	return s["offers"]

static func accept(i: int) -> String:
	var l := offers()
	if i < 0 or i >= l.size():
		return "Этого заказа уже нет."
	if not has():
		return "Для заказов нужен свой грузовой порт."
	if int(l[i]["n"]) > spare():
		return "В порту свободно мест: %d." % spare()
	var j: Dictionary = l[i]
	l.remove_at(i)
	j["by"] = Sea.now() + float(j["days"]) * 24.0
	(st()["jobs"] as Array).append(j)
	return ""

## the first order gets a hand from the player in the crane
static func help(n: float) -> void:
	if not (st()["jobs"] as Array).is_empty():
		st()["jobs"][0]["done"] = float(st()["jobs"][0]["done"]) + n

static func tick(h: float) -> void:
	if not Sea.has() or not Sea.st().has("trade"):
		return
	var s := st()
	for m: Dictionary in (s["moves"] as Array).duplicate():
		if Sea.now() >= float(m["t1"]):
			(s["moves"] as Array).erase(m)
			_arrive(m)
	var hands := rate() * h if has() else 0.0
	for j: Dictionary in (s["jobs"] as Array).duplicate():
		var d := minf(hands, float(j["n"]) - float(j["done"]))
		j["done"] = float(j["done"]) + d
		hands -= d
		if float(j["done"]) >= float(j["n"]) - 0.01:
			(s["jobs"] as Array).erase(j)
			var late := Sea.now() > float(j["by"])
			var pay := int(float(j["pay"]) * (0.6 if late else 1.0))
			Bank.credit(pay, "Портовый заказ: " + String(j["who"]))
			Progress.count("cargo", int(j["n"]))
			Progress.add_xp(60, "biz")
			_rep(-4.0 if late else 2.5)
			PhoneData.message("biz", "%s: контейнеры погружены%s. Вам заплатили $%s." % [j["who"], ", но с опозданием" if late else "", Life.fmt(pay)])

static func _rep(v: float) -> void:
	var b := port()
	if not b.is_empty():
		b["rep"] = clampf(float(b["rep"]) + v, 5.0, 100.0)

static func daily() -> void:
	if not Sea.has() or not Sea.st().has("trade"):
		return
	var g: Dictionary = st()["glut"]
	for k: String in g.keys():
		g[k] = float(g[k]) * 0.72 - 2.0
		if float(g[k]) <= 0.0:
			g.erase(k)

static func worth() -> int:
	if not Sea.has() or not Sea.st().has("trade"):
		return 0
	var t := 0
	for m: Dictionary in st()["moves"]:
		t += maxi(int(m["cost"]), int(m.get("pay", 0)))
	return t
