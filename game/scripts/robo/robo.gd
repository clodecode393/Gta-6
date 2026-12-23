class_name Robo
extends RefCounted
## The robot plant in numbers: lines that make one of eight goods, robots, engineers, quality control, a store, prices that
## change every day, orders. Saved in Game.life["robo"]. RoboWorld shows it.

const PRICE := 5000000
const MOST := 6
## goods: name, price of a line, pieces a day, cost of a piece, price of a piece, pieces on a pallet, colour
const GOODS := {
	"parts": ["Автомобильные детали", 900000, 240.0, 60, 135, 20, "9aa3ad"],
	"engine": ["Двигатели", 2400000, 36.0, 1500, 2950, 1, "5b6470"],
	"disc": ["Диски", 1100000, 160.0, 120, 245, 8, "c9ced6"],
	"tyre": ["Шины", 1000000, 220.0, 70, 155, 8, "1c1d20"],
	"chip": ["Электроника", 2000000, 300.0, 90, 215, 40, "1f8a5b"],
	"home": ["Бытовая техника", 1700000, 70.0, 380, 760, 2, "eef1f4"],
	"build": ["Строительные материалы", 800000, 400.0, 28, 68, 30, "b5583a"],
	"spare": ["Запасные части", 900000, 200.0, 75, 165, 20, "d49a2a"],
}
const ORDER := ["parts", "engine", "disc", "tyre", "chip", "home", "build", "spare"]
const SPEED := [1.0, 1.5, 2.1]
const ROBOTS := ["Манипуляторы", "Быстрые роботы", "Роботы с ИИ"]
## quality control: name, price, part of rejects
const CHECK := [["Без контроля", 0, 0.09], ["Проверка на столе", 250000, 0.05], ["Камеры над лентой", 700000, 0.025], ["Рентген и ИИ", 1600000, 0.008]]
const STORE := [["Малый склад", 0, 220], ["Склад со стеллажами", 600000, 520], ["Автоматический склад", 1500000, 1200]]
const WAGE := 280
const FIRMS := ["Мотор-Сити", "Норт-Бэй Трейд", "Порт Сервис", "СтройДом", "Пасифик Групп", "Электра", "Дом колеса", "Восток-Снаб"]

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("robo"):
		Game.life["robo"] = {}
	var s: Dictionary = Game.life["robo"]
	for k: Array in [["name", ""], ["lines", []], ["check", 0], ["store", 0], ["men", 1], ["stock", {}], ["auto", true], ["fame", 40.0], ["care", 0.0], ["paid", 0], ["day", {}], ["last", {}], ["total", 0],
			["offers", []], ["orders", []], ["od", -1], ["sold", {}], ["made", 0]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("robo") and String(st()["name"]) != ""

static func title() -> String:
	return String(st()["name"]) if has() else "Завод роботов"

static func _zero() -> Dictionary:
	return {"rev": 0.0, "mat": 0.0, "up": 0.0, "n": 0.0, "bad": 0.0}

static func lines() -> Array:
	return st()["lines"]

static func found(nm: String) -> String:
	if has():
		return "Завод уже есть."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(PRICE, "Завод роботов «%s»" % t):
		return "Нужно $%s." % Life.fmt(PRICE)
	var s := st()
	s["name"] = t
	s["paid"] = PRICE
	s["day"] = _zero()
	rev += 1
	Progress.add_xp(300, "biz")
	PhoneData.message("biz", "Цех «%s» ваш! Поставьте первую линию: роботы начнут работать сразу." % t)
	return ""

static func _pay(c: int, what: String) -> bool:
	if not Game.spend(c, what):
		return false
	st()["paid"] = int(st()["paid"]) + c
	rev += 1
	return true

static func add_line(kind: String) -> String:
	if not has():
		return "Сначала купите завод."
	if lines().size() >= MOST:
		return "Для новой линии нет места."
	var g: Array = GOODS[kind]
	if not _pay(int(g[1]), "Линия: %s" % Lang.t(String(g[0]))):
		return "Нужно $%s." % Life.fmt(int(g[1]))
	lines().append({"k": kind, "lv": 1, "part": 0.0, "down": 0.0, "on": true})
	Progress.add_xp(120, "biz")
	return ""

static func better_price(l: Dictionary) -> int:
	return int(float(GOODS[l["k"]][1]) * (0.45 if int(l["lv"]) == 1 else 0.7))

static func better(i: int) -> String:
	var l: Dictionary = lines()[i]
	if int(l["lv"]) >= 3:
		return "Лучше уже некуда."
	var c := better_price(l)
	if not _pay(c, "Новые роботы на линию"):
		return "Нужно $%s." % Life.fmt(c)
	l["lv"] = int(l["lv"]) + 1
	Progress.add_xp(80, "biz")
	return ""

## another product on the same line: a quarter of the price of the new one
static func change(i: int, kind: String) -> String:
	var l: Dictionary = lines()[i]
	if String(l["k"]) == kind:
		return "Линия уже делает это."
	var c := int(GOODS[kind][1]) / 4
	if not _pay(c, "Переналадка линии"):
		return "Нужно $%s." % Life.fmt(c)
	l["k"] = kind
	l["part"] = 0.0
	return ""

static func better_check() -> String:
	var n := int(st()["check"]) + 1
	if n >= CHECK.size():
		return "Лучше уже некуда."
	if not _pay(int(CHECK[n][1]), String(CHECK[n][0])):
		return "Нужно $%s." % Life.fmt(int(CHECK[n][1]))
	st()["check"] = n
	return ""

static func better_store() -> String:
	var n := int(st()["store"]) + 1
	if n >= STORE.size():
		return "Лучше уже некуда."
	if not _pay(int(STORE[n][1]), String(STORE[n][0])):
		return "Нужно $%s." % Life.fmt(int(STORE[n][1]))
	st()["store"] = n
	return ""

static func hire(n: int) -> void:
	st()["men"] = clampi(int(st()["men"]) + n, 0, 12)
	rev += 1

# ------------------------------------------------------------------ prices
## what a piece costs today compared with its usual price: 0.72 … 1.34, a slow wave with a jump now and then
static func index(kind: String, day := -99) -> float:
	var d := Game.day if day == -99 else day
	var k := ORDER.find(kind)
	var a := sin(d * 0.55 + k * 1.9) * 0.13 + sin(d * 0.21 + k * 0.7) * 0.09
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s %d" % [kind, d])
	return clampf(1.02 + a + r.randf_range(-0.08, 0.08), 0.72, 1.34)

static func price(kind: String) -> float:
	var norm := float(GOODS[kind][2]) * 2.0
	var s := float((st()["sold"] as Dictionary).get(kind, 0.0))
	return float(GOODS[kind][4]) * index(kind) * (0.9 + float(st()["fame"]) / 400.0) * (1.0 - clampf(s / norm - 1.0, 0.0, 2.0) * 0.12)

static func count(kind: String) -> int:
	return int(float((st()["stock"] as Dictionary).get(kind, 0.0)))

static func pallets() -> float:
	var s := 0.0
	for k: String in st()["stock"]:
		s += float(st()["stock"][k]) / float(GOODS[k][5])
	return s

static func room() -> float:
	return float(STORE[int(st()["store"])][2])

static func sell(kind: String, n: int) -> String:
	n = mini(n, count(kind))
	if n <= 0:
		return "На складе этого нет."
	var got := int(price(kind) * n)
	_out(kind, n)
	st()["sold"][kind] = float((st()["sold"] as Dictionary).get(kind, 0.0)) + n
	Bank.credit(got, "Продажа: %s" % Lang.t(String(GOODS[kind][0])))
	st()["total"] = int(st()["total"]) + got
	rev += 1
	Progress.add_xp(clampi(got / 20000, 1, 60), "biz")
	return ""

static func _out(kind: String, n: int) -> void:
	st()["stock"][kind] = maxf(float((st()["stock"] as Dictionary).get(kind, 0.0)) - n, 0.0)

static func stock_worth() -> int:
	var s := 0.0
	for k: String in st()["stock"]:
		s += float(st()["stock"][k]) * float(GOODS[k][3])
	return int(s)

# ------------------------------------------------------------------ work
static func rejects() -> float:
	return float(CHECK[int(st()["check"])][2]) * (0.4 if float(st()["care"]) > 0.0 else 1.0)

## pieces a day of a line now
static func rate(l: Dictionary) -> float:
	if not bool(l["on"]) or float(l["down"]) > 0.0:
		return 0.0
	return float(GOODS[l["k"]][2]) * SPEED[int(l["lv"]) - 1] * (1.0 + Works.boost("pace"))

static func upkeep() -> int:
	if not has():
		return 0
	var s := 3500 + int(st()["men"]) * WAGE + int(st()["store"]) * 1400 + int(st()["check"]) * 900
	for l: Dictionary in lines():
		s += 3000 + int(l["lv"]) * 2200
	return s

## about what a day brings if everything is sold at today's prices
static func net() -> int:
	var s := 0.0
	for l: Dictionary in lines():
		var g: Array = GOODS[l["k"]]
		s += rate(l) * ((1.0 - rejects()) * price(l["k"]) - float(g[3]))
	return int(s) - upkeep()

static func tick(h: float) -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	s["care"] = maxf(float(s["care"]) - h, 0.0)
	var men := int(s["men"])
	var i := 0
	for l: Dictionary in lines():
		i += 1
		if float(l["down"]) > 0.0:          # an engineer needs three hours, without one it takes a day
			l["down"] = maxf(float(l["down"]) - h * (1.0 if men >= i else 0.15), 0.0)
			if float(l["down"]) <= 0.0:
				rev += 1
			continue
		if not bool(l["on"]):
			continue
		var g: Array = GOODS[l["k"]]
		var free := (room() - pallets()) * float(g[5])
		var n := minf(rate(l) * h / 24.0, maxf(free, 0.0))
		if n <= 0.0:
			continue
		var bad := n * rejects()
		s["stock"][l["k"]] = float((s["stock"] as Dictionary).get(l["k"], 0.0)) + n - bad
		d["mat"] = float(d["mat"]) + n * float(g[3])
		d["n"] = float(d["n"]) + n - bad
		d["bad"] = float(d["bad"]) + bad
		s["made"] = int(s["made"]) + int(n) if n >= 1.0 else int(s["made"])
		if randf() < h * (0.004 if men >= i else 0.03):
			l["down"] = 3.0
			rev += 1
			if men < i:
				PhoneData.message("biz", "Завод «%s»: линия %d встала, инженеров не хватает. Почините её сами или наймите людей." % [title(), i])
	d["up"] = float(d["up"]) + upkeep() * h / 24.0
	s["fame"] = move_toward(float(s["fame"]), 100.0 - rejects() * 900.0, 0.25 * h)
	if bool(s["auto"]):
		for k: String in (s["stock"] as Dictionary).keys():
			var keep := _promised(k)
			var n2 := count(k) - keep
			if n2 > 0 and n2 >= int(float(GOODS[k][2]) * 0.1):
				d["rev"] = float(d["rev"]) + n2 * price(k) * 0.96
				_out(k, n2)
				s["sold"][k] = float((s["sold"] as Dictionary).get(k, 0.0)) + n2

static func _promised(k: String) -> int:
	var n := 0
	for o: Dictionary in st()["orders"]:
		if String(o["k"]) == k:
			n += int(o["n"])
	return n

static func daily() -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	var p := int(float(d["rev"]) - float(d["mat"]) - float(d["up"]))
	s["last"] = {"rev": int(float(d["rev"])), "mat": int(float(d["mat"])), "up": int(float(d["up"])), "n": int(float(d["n"])), "bad": int(float(d["bad"])), "profit": p}
	s["total"] = int(s["total"]) + p
	s["day"] = _zero()
	s["sold"] = {}
	if p > 0:
		Bank.credit(p, "Прибыль: " + title())
		Progress.count("biz_profit", p)
		Progress.add_xp(15 + mini(p / 400, 120), "biz")
	elif p < 0:
		Game.charge(-p, "Расходы: " + title())
	for o: Dictionary in (s["orders"] as Array).duplicate():
		if int(o["till"]) < Game.day:
			(s["orders"] as Array).erase(o)
			s["fame"] = maxf(float(s["fame"]) - 8.0, 0.0)
			PhoneData.message("biz", "%s: заказ сорван, вас ждали до вчерашнего дня." % String(o["who"]))
	if not lines().is_empty():
		PhoneData.message("biz", "Завод «%s»: сделано %d шт., брак %d, итог дня %s$%s." % [title(), int(s["last"]["n"]), int(s["last"]["bad"]), "+" if p >= 0 else "−", Life.fmt(absi(p))])

# ------------------------------------------------------------------ orders
static func offers() -> Array:
	var s := st()
	if int(s["od"]) != Game.day:
		s["od"] = Game.day
		s["offers"] = []
		var r := RandomNumberGenerator.new()
		r.seed = hash("robo %d %s" % [Game.day, s["name"]])
		var made := []
		for l: Dictionary in lines():
			made.append(l["k"])
		for i in 3:
			var k: String = made[r.randi() % made.size()] if not made.is_empty() and r.randf() < 0.8 else ORDER[r.randi() % ORDER.size()]
			(s["offers"] as Array).append({"who": FIRMS[r.randi() % FIRMS.size()], "k": k, "n": maxi(int(float(GOODS[k][2]) * r.randf_range(0.8, 2.6)), 5), "pay": 0, "till": Game.day + r.randi_range(2, 4), "k2": snappedf(r.randf_range(1.22, 1.5), 0.01)})
			var o: Dictionary = s["offers"][-1]
			o["pay"] = int(int(o["n"]) * float(GOODS[k][4]) * float(o["k2"]))
	return s["offers"]

static func accept(i: int) -> String:
	if i >= offers().size():
		return "Этого заказа уже нет."
	if (st()["orders"] as Array).size() >= 4:
		return "Сначала выполните взятые заказы."
	(st()["orders"] as Array).append(offers()[i])
	(st()["offers"] as Array).remove_at(i)
	rev += 1
	return ""

static func deliver(i: int) -> String:
	var o: Dictionary = st()["orders"][i]
	if count(o["k"]) < int(o["n"]):
		return "На складе %d из %d." % [count(o["k"]), int(o["n"])]
	_out(o["k"], int(o["n"]))
	(st()["orders"] as Array).remove_at(i)
	Bank.credit(int(o["pay"]), "Заказ: " + String(o["who"]))
	st()["total"] = int(st()["total"]) + int(o["pay"])
	st()["fame"] = minf(float(st()["fame"]) + 4.0, 100.0)
	rev += 1
	Progress.count("robo_orders")
	Progress.add_xp(60, "biz")
	return ""

# ------------------------------------------------------------------ what the rest of the empire has from it
static func makes(kind: String) -> bool:
	for l: Dictionary in lines():
		if String(l["k"]) == kind and bool(l["on"]):
			return true
	return false

static func help(key: String) -> float:
	if not has():
		return 0.0
	match key:
		"mats":
			var s := 0.0
			for k: String in ["parts", "engine", "disc", "tyre", "chip"]:
				s += 0.03 if makes(k) else 0.0
			return s
		"fix": return 0.12 if makes("spare") else 0.0
		"upkeep": return 0.04 if makes("build") else 0.0
	return 0.0

static func book() -> Array:
	return [["Завод роботов «%s»" % title(), 1, int(st()["men"]) + 2, int((st()["last"] as Dictionary).get("profit", 0))]] if has() else []

static func worth() -> int:
	return int(int(st()["paid"]) * 0.8) + stock_worth() if has() else 0

## the player's own hour at the quality table: more right answers, fewer rejects for a day
static func checked(right: int, all: int) -> int:
	var part := float(right) / maxf(all, 1.0)
	if part >= 0.7:
		st()["care"] = 24.0
		st()["fame"] = minf(float(st()["fame"]) + 3.0, 100.0)
	var pay := int(right * 120)
	Bank.credit(pay, "Контроль качества")
	Progress.count("robo_checks")
	Progress.add_xp(right * 3, "work")
	rev += 1
	return pay
