class_name Cosmos
extends RefCounted
## The player's space company in numbers: the cosmodrome on the island of Orion and what is built there, rockets of his own
## design, satellites that earn money, orders of clients, research. Saved in Game.life["space"]. SpaceWorld shows it.

const ID := "orion"
const PRICE := 45000000
const NAMES := ["Мирадо Космос", "Орион", "Звёздная Верфь", "Новый Горизонт"]
## what stands on the cosmodrome: name, text, price of level 1, 2, 3, upkeep a day per level
const MODS := {
	"pad": ["Стартовый комплекс", "Уровень 1: малые ракеты, 2: средние, 3: тяжёлые", [0, 14000000, 42000000], 6000],
	"hall": ["Сборочный цех", "Сколько ракет собирают одновременно", [0, 10000000, 24000000], 4000],
	"ctrl": ["Центр управления", "Опытная смена: пуски надёжнее", [0, 8000000, 19000000], 4000],
	"lab": ["Исследовательский центр", "Новые технологии. Чем выше уровень, тем быстрее", [12000000, 18000000, 30000000], 7000],
	"sat": ["Завод спутников", "Спутники дешевле на 12 % за уровень", [9000000, 16000000, 26000000], 5000],
}
const MORDER := ["pad", "hall", "ctrl", "lab", "sat"]
## size: name, metres across, height of a stage, tonnes to a low orbit, price, hours to build, level of the pad
const SIZES := [["Малая", 2.4, 9.0, 1.3, 2200000, 2.0, 1], ["Средняя", 3.9, 14.0, 8.5, 8800000, 4.0, 2], ["Тяжёлая", 6.0, 19.0, 33.0, 29000000, 6.0, 3]]
const STAGES := [[0.4, 0.75], [1.0, 1.0], [1.3, 1.22]]            # lift, price
const FUELS := {"kero": ["Керосин", 1.0, 1.0, ""], "gas": ["Метан", 1.12, 1.15, ""], "hydro": ["Водород", 1.38, 1.42, "hydro"]}
const FORDER := ["kero", "gas", "hydro"]
## orbit: name, part of the lift that is left
const ORBITS := {"low": ["Низкая орбита", 1.0], "high": ["Стационарная орбита", 0.36], "moon": ["Луна", 0.21]}
## satellite: name, orbit, tonnes, price, income a day, days it works, technology, text
const SATS := {
	"nav": ["Навигация", "low", 0.8, 4000000, 54000, 190, "", "Точные маршруты для такси, грузовиков и кораблей"],
	"met": ["Погода", "low", 0.9, 3400000, 46000, 200, "", "Прогнозы покупают аэропорты и порты"],
	"eye": ["Съёмка Земли", "low", 1.6, 7000000, 100000, 170, "", "Снимки островов для карт и фермеров"],
	"com": ["Связь", "high", 1.1, 6000000, 135000, 170, "", "Телевидение и телефон для всех островов"],
	"net": ["Спутниковый интернет", "low", 5.0, 12500000, 185000, 190, "", "Целая стая маленьких спутников"],
	"tel": ["Телескоп", "low", 6.5, 25000000, 300000, 200, "", "Учёные платят за время наблюдений"],
	"stat": ["Орбитальная станция", "low", 14.0, 60000000, 820000, 180, "stat", "Туристы и опыты. Туда можно слетать самому"],
	"moon": ["Лунная экспедиция", "moon", 3.0, 46000000, 680000, 170, "moon", "Луноход, грунт и слава на весь мир"],
}
const SORDER := ["nav", "met", "eye", "com", "net", "tel", "stat", "moon"]
## technology: name, text, price, hours, needs
const TECHS := {
	"hydro": ["Водородный двигатель", "Ракета поднимает на 38 % больше", 8000000, 10.0, ""],
	"test": ["Стенд для испытаний", "Надёжность пусков +5 %", 9000000, 8.0, ""],
	"light": ["Лёгкие сплавы", "Ракеты дешевле на 12 %", 14000000, 12.0, ""],
	"back": ["Возврат первой ступени", "Ступень садится сама, следующая такая ракета дешевле на 40 %", 20000000, 18.0, "test"],
	"long": ["Солнечные панели", "Спутники работают в полтора раза дольше", 12000000, 12.0, ""],
	"stat": ["Орбитальная станция", "Модули станции и стыковка", 26000000, 20.0, "test"],
	"moon": ["Лунная программа", "Посадка на Луну", 40000000, 26.0, "stat"],
}
const TORDER := ["test", "hydro", "light", "long", "back", "stat", "moon"]
const CLIENTS := ["Телеком Аврора", "Университет Сапфира", "Служба погоды", "Картографы Палмейры", "Банк «Полярис»", "Морское агентство", "Институт вулканов", "Небо-ТВ"]
const COLORS := ["f4f5f7", "1b1d22", "c1121f", "1d4ed8", "f59e0b", "0f766e", "7c3aed", "d1d5db"]
const MOST_DESIGNS := 8

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("space"):
		Game.life["space"] = {}
	var s: Dictionary = Game.life["space"]
	for k: Array in [["co", {}], ["mods", {}], ["tech", []], ["study", {}], ["plans", []], ["built", []], ["sats", []], ["orders", []], ["log", []], ["next", 1], ["paid", 0]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("space") and not (st()["co"] as Dictionary).is_empty()

static func co() -> Dictionary:
	return st()["co"]

static func _id() -> int:
	st()["next"] = int(st()["next"]) + 1
	return int(st()["next"]) - 1

static func _zero() -> Dictionary:
	return {"sats": 0.0, "orders": 0.0, "visits": 0.0, "up": 0.0}

static func found(nm: String) -> String:
	if has():
		return "Космодром уже ваш."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(PRICE, "Космодром на острове Орион"):
		return "Нужно $%s." % Life.fmt(PRICE)
	var s := st()
	s["co"] = {"name": t, "since": Game.day, "runs": 0, "ok": 0, "total": 0, "day": _zero(), "fame": 10.0}
	s["mods"] = {"pad": 1, "hall": 1, "ctrl": 1, "lab": 0, "sat": 0}
	s["paid"] = PRICE
	s["plans"] = [{"id": _id(), "name": "Искра", "size": 0, "st": 2, "fuel": "kero", "bo": 0, "c1": "f4f5f7", "c2": "c1121f", "fly": 0, "ok": 0, "back": 0}]
	_fill_orders()
	rev += 1
	Progress.add_xp(700, "biz")
	PhoneData.message("biz", "Космодром ваш! Соберите ракету «Искра», поставьте на неё спутник или груз клиента и нажмите «Старт». Компания «%s»." % t)
	return ""

# ------------------------------------------------------------------ the cosmodrome
static func lv(k: String) -> int:
	return int((st()["mods"] as Dictionary).get(k, 0))

static func up_price(k: String) -> int:
	var l := lv(k)
	return int(MODS[k][2][l]) if l < 3 else 0

static func upgrade(k: String) -> String:
	if not has():
		return "Сначала купите космодром."
	if lv(k) >= 3:
		return "Лучше уже некуда."
	var c := up_price(k)
	if not Game.spend(c, "Космодром: " + String(MODS[k][0])):
		return "Нужно $%s." % Life.fmt(c)
	st()["mods"][k] = lv(k) + 1
	st()["paid"] = int(st()["paid"]) + c
	rev += 1
	Progress.add_xp(200, "biz")
	return ""

static func upkeep() -> int:
	var s := 0
	for k: String in MORDER:
		s += int(MODS[k][3]) * lv(k)
	return s

# ------------------------------------------------------------------ research
static func knows(t: String) -> bool:
	return t == "" or (st()["tech"] as Array).has(t)

static func study(t: String) -> String:
	if lv("lab") == 0:
		return "Нужен исследовательский центр."
	if knows(t):
		return "Это уже изучено."
	if not (st()["study"] as Dictionary).is_empty():
		return "Учёные заняты."
	if not knows(TECHS[t][4]):
		return "Сначала изучите: %s." % Lang.t(String(TECHS[TECHS[t][4]][0]))
	if not Game.spend(int(TECHS[t][2]), "Исследование: " + String(TECHS[t][0])):
		return "Нужно $%s." % Life.fmt(int(TECHS[t][2]))
	st()["study"] = {"t": t, "left": float(TECHS[t][3]), "all": float(TECHS[t][3])}
	rev += 1
	return ""

# ------------------------------------------------------------------ rockets
static func plan(id: int) -> Dictionary:
	for p: Dictionary in st()["plans"]:
		if int(p["id"]) == id:
			return p
	return {}

static func lift(p: Dictionary, orbit := "low") -> float:
	return float(SIZES[int(p["size"])][3]) * float(STAGES[int(p["st"]) - 1][0]) * float(FUELS[p["fuel"]][1]) * (1.0 + 0.12 * int(p["bo"])) * float(ORBITS[orbit][1])

static func cost(p: Dictionary) -> int:
	var c := float(SIZES[int(p["size"])][4]) * float(STAGES[int(p["st"]) - 1][1]) * float(FUELS[p["fuel"]][2]) * (1.0 + 0.09 * int(p["bo"]))
	if knows("light"):
		c *= 0.88
	if int(p.get("back", 0)) > 0:
		c *= 0.6
	return int(c / 1000.0) * 1000

static func height(p: Dictionary) -> float:
	var s: Array = SIZES[int(p["size"])]
	return float(s[2]) * (1.35 + 0.62 * (int(p["st"]) - 1)) + float(s[1]) * 2.6

## how sure a start is, 0…1
static func safe(p: Dictionary) -> float:
	return minf(0.84 + 0.025 * mini(int(p["ok"]), 4) + 0.025 * (lv("ctrl") - 1) + (0.05 if knows("test") else 0.0) - 0.015 * (int(p["st"]) - 2) - 0.008 * int(p["bo"]), 0.985)

static func check(p: Dictionary) -> String:
	if not knows(FUELS[p["fuel"]][3]):
		return "Этот двигатель ещё не изучен."
	return ""

static func save_plan(d: Dictionary) -> String:
	var nm := String(d["name"]).strip_edges().left(16)
	if nm.length() < 2:
		return "Нужно название."
	var e := check(d)
	if e != "":
		return e
	var l: Array = st()["plans"]
	var old := plan(int(d.get("id", 0)))
	d["name"] = nm
	if old.is_empty():
		if l.size() >= MOST_DESIGNS:
			return "Слишком много чертежей: удалите старый."
		d.merge({"id": _id(), "fly": 0, "ok": 0, "back": 0}, true)
		l.append(d)
	else:
		if (st()["built"] as Array).any(func(b: Dictionary) -> bool: return int(b["p"]) == int(old["id"])):
			return "Такая ракета сейчас собирается или стоит на старте."
		var other: bool = [old["size"], old["st"], old["fuel"], old["bo"]] != [d["size"], d["st"], d["fuel"], d["bo"]]
		old.merge(d, true)
		if other:          # (another machine: what was learnt about the old one does not count)
			old.merge({"fly": 0, "ok": 0, "back": 0}, true)
	rev += 1
	return ""

static func drop_plan(id: int) -> String:
	if (st()["plans"] as Array).size() <= 1:
		return "Это последний чертёж."
	if (st()["built"] as Array).any(func(b: Dictionary) -> bool: return int(b["p"]) == id):
		return "Такая ракета сейчас собирается или стоит на старте."
	st()["plans"] = (st()["plans"] as Array).filter(func(p: Dictionary) -> bool: return int(p["id"]) != id)
	rev += 1
	return ""

# ------------------------------------------------------------------ satellites
static func sat_price(t: String) -> int:
	return int(float(SATS[t][3]) * (1.0 - 0.12 * lv("sat")) / 1000.0) * 1000

static func sats(t := "") -> Array:
	return (st()["sats"] as Array).filter(func(s: Dictionary) -> bool: return t == "" or String(s["t"]) == t)

## what one more of a kind brings (many of the same earn less each)
static func sat_income(t: String, nth: int) -> float:
	return float(SATS[t][4]) * pow(0.82, nth)

static func income() -> float:
	var s := 0.0
	var n := {}
	for q: Dictionary in st()["sats"]:
		var t := String(q["t"])
		s += sat_income(t, int(n.get(t, 0)))
		n[t] = int(n.get(t, 0)) + 1
	return s

static func sat_days(t: String) -> int:
	return int(int(SATS[t][5]) * (1.5 if knows("long") else 1.0))

# ------------------------------------------------------------------ orders of clients
static func _fill_orders() -> void:
	var l: Array = st()["orders"]
	while l.size() < 4:
		var size := randi() % (lv("pad") if randf() < 0.75 else mini(lv("pad") + 1, 3))
		var m := snappedf(float(SIZES[size][3]) * randf_range(0.35, 0.95), 0.1)
		var orbit := "low" if randf() < 0.7 else "high"
		if orbit == "high":
			m = snappedf(m * 0.36, 0.1)
		m = maxf(m, 0.2)
		var eq := m / float(ORBITS[orbit][1])
		l.append({"id": _id(), "who": CLIENTS[randi() % CLIENTS.size()], "m": m, "o": orbit, "pay": int((2700000.0 + 1420000.0 * pow(eq, 0.96)) * randf_range(0.95, 1.15) * (0.9 + float(co().get("fame", 10.0)) / 250.0) / 10000.0) * 10000, "till": Game.day + 4 + randi() % 4, "b": 0})

static func order(id: int) -> Dictionary:
	for o: Dictionary in st()["orders"]:
		if int(o["id"]) == id:
			return o
	return {}

# ------------------------------------------------------------------ building and starting
static func rocket(id: int) -> Dictionary:
	for b: Dictionary in st()["built"]:
		if int(b["id"]) == id:
			return b
	return {}

static func on_pad() -> Dictionary:
	for b: Dictionary in st()["built"]:
		if String(b["at"]) == "pad":
			return b
	return {}

## load: "sat:nav" or "order:12"
static func load_of(what: String) -> Dictionary:
	var k := what.get_slice(":", 1)
	if what.begins_with("sat:"):
		return {"m": float(SATS[k][2]), "o": String(SATS[k][1]), "name": String(SATS[k][0]), "price": sat_price(k)}
	var o := order(int(k))
	return {} if o.is_empty() else {"m": float(o["m"]), "o": String(o["o"]), "name": String(o["who"]), "price": 0}

static func can_build(pid: int, what: String) -> String:
	var p := plan(pid)
	var g := load_of(what)
	if p.is_empty() or g.is_empty():
		return "Выберите ракету и груз."
	if check(p) != "":
		return check(p)
	if int(SIZES[int(p["size"])][6]) > lv("pad"):
		return "Для такой ракеты нужен стартовый комплекс уровня %d." % int(SIZES[int(p["size"])][6])
	if what.begins_with("sat:") and not knows(SATS[what.get_slice(":", 1)][6]):
		return "Сначала изучите: %s." % Lang.t(String(TECHS[SATS[what.get_slice(":", 1)][6]][0]))
	if what.begins_with("order:") and int(order(int(what.get_slice(":", 1)))["b"]) != 0:
		return "Для этого заказа ракета уже собирается."
	if lift(p, g["o"]) < float(g["m"]) - 0.001:
		return "Слишком тяжело: ракета поднимет туда только %.1f т." % lift(p, g["o"])
	if (st()["built"] as Array).filter(func(b: Dictionary) -> bool: return String(b["at"]) != "pad").size() >= lv("hall"):
		return "Сборочный цех занят."
	return ""

static func build(pid: int, what: String) -> String:
	var e := can_build(pid, what)
	if e != "":
		return e
	var p := plan(pid)
	var g := load_of(what)
	var c := cost(p) + int(g["price"])
	if not Game.spend(c, "Ракета «%s»" % p["name"]):
		return "Нужно $%s." % Life.fmt(c)
	if int(p.get("back", 0)) > 0:
		p["back"] = int(p["back"]) - 1
	var h := float(SIZES[int(p["size"])][5])
	var b := {"id": _id(), "p": pid, "what": what, "at": "hall", "left": h, "all": h, "paid": c}
	(st()["built"] as Array).append(b)
	if what.begins_with("order:"):
		order(int(what.get_slice(":", 1)))["b"] = int(b["id"])
	rev += 1
	return ""

static func roll_out(id: int) -> String:
	var b := rocket(id)
	if b.is_empty() or float(b["left"]) > 0.0:
		return "Ракета ещё собирается."
	if not on_pad().is_empty():
		return "На стартовом столе уже стоит ракета."
	if GameWorld.instance != null and GameWorld.instance.space != null and GameWorld.instance.space.busy():
		return "Стартовый стол остывает после пуска."
	b["at"] = "pad"
	rev += 1
	return ""

static func scrap(id: int) -> String:
	var b := rocket(id)
	if b.is_empty():
		return "Ракеты нет."
	(st()["built"] as Array).erase(b)
	var o := order(int(String(b["what"]).get_slice(":", 1))) if String(b["what"]).begins_with("order:") else {}
	if not o.is_empty():
		o["b"] = 0
	Bank.credit(int(int(b["paid"]) * 0.5), "Ракета разобрана")
	rev += 1
	return ""

## the button. Returns {} if there is nothing to start, else how it will go: {b, p, ok, at (second of the accident)}
static func start() -> Dictionary:
	var b := on_pad()
	if b.is_empty():
		return {}
	var p := plan(int(b["p"]))
	var ok := randf() < safe(p)
	return {"b": b, "p": p, "ok": ok, "at": 0.0 if ok else randf_range(6.0, 24.0)}

## it is up there, or it is not
static func finish(f: Dictionary) -> void:
	var b: Dictionary = f["b"]
	var p: Dictionary = f["p"]
	if not (st()["built"] as Array).has(b):
		return
	(st()["built"] as Array).erase(b)
	var c := co()
	c["runs"] = int(c["runs"]) + 1
	p["fly"] = int(p["fly"]) + 1
	var what := String(b["what"])
	var g := load_of(what)
	var o := order(int(what.get_slice(":", 1))) if what.begins_with("order:") else {}
	var text := ""
	if f["ok"]:
		c["ok"] = int(c["ok"]) + 1
		p["ok"] = int(p["ok"]) + 1
		c["fame"] = minf(float(c["fame"]) + 3.0, 100.0)
		if knows("back") and int(p["st"]) >= 2:
			p["back"] = int(p.get("back", 0)) + 1
		Progress.count("launches")
		Progress.add_xp(150 + int(float(g.get("m", 1.0)) * 20.0), "biz")
		if what.begins_with("sat:"):
			var t := what.get_slice(":", 1)
			(st()["sats"] as Array).append({"id": _id(), "t": t, "till": Game.day + sat_days(t), "day": Game.day})
			text = "Пуск удался! %s: спутник на орбите, доход пошёл." % Lang.t(String(SATS[t][0]))
			if t == "moon":
				Progress.count("moon")
		elif not o.is_empty():
			c["day"]["orders"] = float(c["day"]["orders"]) + int(o["pay"])
			(st()["orders"] as Array).erase(o)
			text = "Пуск удался! %s платит $%s." % [o["who"], Life.fmt(int(o["pay"]))]
	else:
		c["fame"] = maxf(float(c["fame"]) - 8.0, 0.0)
		var back := int(int(b["paid"]) * 0.45)
		Bank.credit(back, "Страховка за ракету")
		if not o.is_empty():
			o["b"] = 0
		text = "Авария ракеты «%s». Страховка вернула $%s. С каждым удачным пуском ракета надёжнее." % [p["name"], Life.fmt(back)]
	(st()["log"] as Array).push_front({"d": Game.day, "n": String(p["name"]), "g": String(g.get("name", "")), "ok": bool(f["ok"])})
	if (st()["log"] as Array).size() > 12:
		(st()["log"] as Array).resize(12)
	_fill_orders()
	rev += 1
	PhoneData.message("biz", text)

# ------------------------------------------------------------------ time
static func tick(h: float) -> void:
	if not has():
		return
	var d: Dictionary = co()["day"]
	d["sats"] = float(d["sats"]) + income() * h / 24.0
	d["up"] = float(d["up"]) + upkeep() * h / 24.0
	for b: Dictionary in st()["built"]:
		if String(b["at"]) == "hall" and float(b["left"]) > 0.0:
			b["left"] = maxf(float(b["left"]) - h, 0.0)
			if float(b["left"]) <= 0.0:
				rev += 1
				PhoneData.message("biz", "Ракета «%s» собрана. Вывозите на старт!" % plan(int(b["p"])).get("name", ""))
	var s: Dictionary = st()["study"]
	if not s.is_empty():
		s["left"] = float(s["left"]) - h * (1.0 + 0.4 * (lv("lab") - 1))
		if float(s["left"]) <= 0.0:
			(st()["tech"] as Array).append(String(s["t"]))
			st()["study"] = {}
			rev += 1
			Progress.add_xp(250, "biz")
			PhoneData.message("biz", "Исследование закончено: %s." % Lang.t(String(TECHS[s["t"]][0])))

static func daily() -> void:
	if not has():
		return
	var c := co()
	var d: Dictionary = c["day"]
	var got := int(float(d["sats"]) + float(d["orders"]) + float(d["visits"]))
	var p := got - int(float(d["up"]))
	c["last"] = {"sats": int(float(d["sats"])), "orders": int(float(d["orders"])), "visits": int(float(d["visits"])), "up": int(float(d["up"])), "profit": p}
	c["total"] = int(c["total"]) + p
	c["day"] = _zero()
	if p > 0:
		Bank.credit(p, "Прибыль: " + String(c["name"]))
		Progress.count("biz_profit", p)
		Progress.add_xp(15 + mini(p / 400, 120), "biz")
	elif p < 0:
		Game.charge(-p, "Убыток: " + String(c["name"]))
	var gone := (st()["sats"] as Array).filter(func(s: Dictionary) -> bool: return int(s["till"]) <= Game.day)
	for q: Dictionary in gone:
		(st()["sats"] as Array).erase(q)
		PhoneData.message("biz", "Спутник отработал свой срок: %s. Запустите новый." % Lang.t(String(SATS[q["t"]][0])))
	for o: Dictionary in (st()["orders"] as Array).duplicate():
		if int(o["till"]) < Game.day and int(o["b"]) == 0:
			(st()["orders"] as Array).erase(o)
	_fill_orders()
	rev += 1
	if got > 0:
		PhoneData.message("biz", "Космос «%s»: спутников %d, итог дня %s$%s." % [c["name"], sats().size(), "+" if p >= 0 else "−", Life.fmt(absi(p))])

static func staff() -> int:
	var n := 0
	for k: String in MORDER:
		n += lv(k) * 14
	return n

static func book() -> Array:
	return [["Космос «%s»" % co()["name"], 1, staff(), int((co().get("last", {}) as Dictionary).get("profit", 0))]] if has() else []

static func worth() -> int:
	return int(int(st()["paid"]) * 0.8) if has() else 0

## what satellites do for the player's other companies (the driver knows the shortest way, the customers have the net)
static func boost(k: String) -> float:
	return 0.0 if not has() or sats(k).is_empty() else 0.06
