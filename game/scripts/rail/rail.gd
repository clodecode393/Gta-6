class_name Rail
extends RefCounted
## The railway in numbers: tickets for the high-speed line, the player's own train company (trains, fares, service, books)
## and the lines of the metro he may take over. Where the trains are: Railway.

const START := 700000
const OFFICE := 3200                 # a day
const SLOTS := [1, 4, 2, 5]          # free places in the timetable between the two trains of the city
const CLS := {"eco": ["Эконом", 1.0, "Кресла по два, розетка, вид в окно"], "biz": ["Бизнес", 2.3, "Широкие кресла, столики, обед"], "first": ["Первый", 4.6, "Отдельные кресла-диваны, экран, личный официант"]}
const TYPES := {
	"strela": {"name": "Поезд «Стрела»", "cars": ["eco", "eco", "bar", "eco", "eco", "eco"], "price": 9200000, "burn": 1.0, "crew": 7, "rep": 0.0, "text": "Пять вагонов эконом-класса и бистро"},
	"panorama": {"name": "Поезд «Панорама»", "cars": ["biz", "biz", "bar", "eco", "eco", "eco"], "price": 14500000, "burn": 1.06, "crew": 11, "rep": 4.0, "text": "Два вагона бизнес-класса, ресторан, три вагона эконом"},
	"imperial": {"name": "Поезд «Империал»", "cars": ["first", "lounge", "bar", "biz", "biz", "eco"], "price": 26000000, "burn": 1.1, "crew": 18, "rep": 9.0, "text": "Первый класс, салон с диванами, ресторан, бизнес"},
}
const SEATS := {"eco": 76, "biz": 40, "first": 16, "lounge": 8, "bar": 0}
const USED := 0.17
const SERVICE := [["Простой", 1.0, -8.0, "вода из автомата"], ["Обычный", 4.0, 4.0, "кофе и сэндвич"], ["Отличный", 9.0, 14.0, "горячий обед, газеты, вай-фай"], ["Премиум", 18.0, 22.0, "меню от шефа, подарки детям"]]
const NAMES := ["Мирадо Экспресс", "Серебряная Линия", "Южный Ветер", "Быстрый Берег", "Лагуна Рейл", "Меридиан"]
const TRAINS := ["Комета", "Сокол", "Молния", "Ласточка", "Вега", "Марлин", "Буревестник", "Аврора"]
const METRO_START := [3400000, 2600000, 2600000, 2600000]
const METRO_TRAIN := 460000
const METRO_MOST := 10

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("rail"):
		Game.life["rail"] = {}
	var s: Dictionary = Game.life["rail"]
	for k: String in ["tix", "fleet"]:
		if not s.has(k):
			s[k] = []
	for k2: String in ["co", "metro"]:
		if not s.has(k2):
			s[k2] = {}
	if not s.has("next"):
		s["next"] = 1
	return s

static func has() -> bool:
	return Game.life.has("rail")

static func way() -> Railway:
	return GameWorld.instance.railway if GameWorld.instance != null else null

# ------------------------------------------------------------------ stations and tickets
static func stations() -> int:
	return WorldGen.HSR_STATIONS.size()

static func station(i: int) -> String:
	return String(WorldGen.HSR_STATIONS[i][1])

static func km(a: int, b: int) -> float:
	var r := way()
	return absf(r._st_s[a] - r._st_s[b]) / 1000.0 if r != null else absf(a - b) * 5.0

static func fare(a: int, b: int, cls := "eco", k := 1.0) -> int:
	return int(roundf((12.0 + km(a, b) * 2.6) * float(CLS[cls][1]) * k))

static func tickets() -> Array:
	return (st()["tix"] as Array).filter(func(t: Dictionary) -> bool: return String(t["state"]) != "used" and int(t["day"]) >= Game.day) if has() else []

static func buy(a: int, b: int, cls: String) -> String:
	if a == b:
		return "Выберите другую станцию."
	var c := fare(a, b, cls)
	if not Game.spend(c, "Билет на поезд: %s — %s" % [station(a), station(b)]):
		return "Нужно $%s." % Life.fmt(c)
	var l: Array = st()["tix"]
	l.push_front({"a": a, "b": b, "cls": cls, "day": Game.day + 1, "paid": c, "state": "paid"})
	if l.size() > 12:
		l.resize(12)
	Progress.count("rail_tix")
	return ""

static func refund(t: Dictionary) -> String:
	if String(t["state"]) != "paid":
		return "Этот билет уже недействителен."
	(st()["tix"] as Array).erase(t)
	Game.add_money(int(int(t["paid"]) * 0.8), "Возврат билета на поезд")
	return ""

## the ticket that is good on a train that leaves station a towards `dir`
static func ticket_for(a: int, dir: int) -> Dictionary:
	for t: Dictionary in tickets():
		if String(t["state"]) == "paid" and signi(int(t["b"]) - int(t["a"])) == dir and (a - int(t["a"])) * dir >= 0 and (int(t["b"]) - a) * dir > 0:
			return t
	return {}

# ------------------------------------------------------------------ the company
static func co() -> Dictionary:
	return st()["co"]

static func founded() -> bool:
	return has() and not (st()["co"] as Dictionary).is_empty()

static func fleet() -> Array:
	return st()["fleet"] if has() else []

static func unit(id: int) -> Dictionary:
	for u: Dictionary in fleet():
		if int(u["id"]) == id:
			return u
	return {}

static func _zero() -> Dictionary:
	return {"n": 0, "pax": 0.0, "room": 0.0, "rev": 0.0, "cost": 0.0, "fix": 0.0, "off": 0}

static func found(nm: String) -> String:
	if founded():
		return "Компания уже есть."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(START, "Железнодорожная компания «%s»" % t):
		return "Нужно $%s." % Life.fmt(START)
	st()["co"] = {"name": t, "body": "f4f5f2", "band": "1e62c8", "nose": "1e62c8", "k": 1.0, "svc": 1, "rep": 42.0, "ads": 0, "auto": true, "since": Game.day, "total": 0, "pax": 0, "day": _zero(), "log": []}
	rev += 1
	PhoneData.message("biz", "Железнодорожная компания «%s» зарегистрирована. Купите поезд, и диспетчер даст ему место в расписании." % t)
	return ""

## colours and letters of a train of the company
static func look() -> Dictionary:
	var c := co()
	var l := {"name": c.get("name", ""), "body": c.get("body", "f4f5f2"), "band": c.get("band", "1e62c8"), "nose": c.get("nose", "1e62c8")}
	var g: Dictionary = c.get("logo", {})
	if g.is_empty():
		g = AutoBrand.brand().get("logo", {})
	if not g.is_empty():
		l["logo"] = g.duplicate()
	return l

static func set_look(key: String, v: Variant) -> void:
	co()[key] = v
	rev += 1

static func price(t: String, how: String) -> int:
	var p := float(TYPES[t]["price"])
	return int(p) if how == "new" else (int(snappedf(p * USED, 10000.0)) if how == "used" else 0)

static func lease(t: String) -> int:
	return int(snappedf(float(TYPES[t]["price"]) * USED / 80.0, 100.0))

static func buy_train(t: String, how: String) -> String:
	if not founded():
		return "Сначала создайте компанию."
	if fleet().size() >= SLOTS.size():
		return "На линии больше нет свободного места: предел %d поезда." % SLOTS.size()
	var c := price(t, how) if how != "lease" else lease(t) * 5
	if not Game.spend(c, "Поезд: " + String(TYPES[t]["name"])):
		return "Нужно $%s." % Life.fmt(c)
	var used := fleet().map(func(q: Dictionary) -> String: return q["nm"])
	var names := TRAINS.filter(func(q: String) -> bool: return not used.has(q))
	var slots := fleet().map(func(q: Dictionary) -> int: return int(q["slot"]))
	var slot: int = SLOTS.filter(func(q: int) -> bool: return not slots.has(q))[0]
	var id := int(st()["next"])
	st()["next"] = id + 1
	fleet().append({"id": id, "t": t, "how": how, "paid": c if how != "lease" else 0, "cond": 100.0 if how == "new" else (62.0 + randf() * 16.0 if how == "used" else 86.0),
		"nm": String(names[0]), "slot": slot, "on": true, "acc": 0.0, "leg": 0, "pax": 0, "sum": 0, "day": Game.day})
	rev += 1
	Progress.count("trains")
	return ""

static func resale(u: Dictionary) -> int:
	return 0 if String(u["how"]) == "lease" else int(float(u["paid"]) * (0.5 + 0.32 * float(u["cond"]) / 100.0))

static func aboard(id: int) -> bool:
	var r := way()
	return r != null and r.trip != null and int(r.trip.tr.get("own", -1)) == id

static func sell(id: int) -> String:
	var u := unit(id)
	if u.is_empty():
		return "Этого поезда больше нет."
	if aboard(id):
		return "Вы сейчас в этом поезде."
	var m := resale(u)
	fleet().erase(u)
	rev += 1
	if m > 0:
		Game.add_money(m, "Продажа поезда «%s»" % u["nm"])
	return ""

static func rename(id: int, t: String) -> String:
	t = t.strip_edges().left(18)
	if t.length() < 2:
		return "Слишком короткое название."
	unit(id)["nm"] = t
	rev += 1
	return ""

static func run(id: int, on: bool) -> String:
	if not on and aboard(id):
		return "Вы сейчас в этом поезде."
	unit(id)["on"] = on
	rev += 1
	return ""

static func fix_cost(u: Dictionary) -> int:
	return int((100.0 - float(u["cond"])) * float(TYPES[u["t"]]["price"]) * 0.00013)

static func fix(id: int, told := true) -> String:
	var u := unit(id)
	var c := fix_cost(u)
	if c <= 0:
		return "Поезд в полном порядке."
	if told:
		if not Game.spend(c, "Ремонт поезда «%s»" % u["nm"]):
			return "Нужно $%s." % Life.fmt(c)
	else:
		co()["day"]["fix"] = float(co()["day"]["fix"]) + c
	u["cond"] = 100.0
	return ""

# ------------------------------------------------------------------ money
static func rides(u: Dictionary) -> float:
	var r := way()
	return (stations() - 1) * 2.0 / maxf((r.cycle if r != null else 570.0) / 120.0, 0.5) * 24.0      # legs a day

static func liking(k := -1.0) -> float:
	var c := co()
	var f := float(c["k"]) if k < 0.0 else k
	return pow(clampf(float(c["rep"]), 5.0, 100.0) / 50.0, 0.6) * pow(f, -1.35) * (1.0 + 0.05 * int(c["svc"])) * (1.18 if int(c["ads"]) > 0 else 1.0)

## how many people travel at this hour (1: the average of a day)
static func rush(h: float) -> float:
	return 0.35 + 1.25 * exp(-pow((h - 8.2) / 1.9, 2.0)) + 1.3 * exp(-pow((h - 17.8) / 2.3, 2.0)) + 0.5 * exp(-pow((h - 13.0) / 3.0, 2.0))

static func load_of(u: Dictionary, k := -1.0) -> float:
	var n := fleet().filter(func(q: Dictionary) -> bool: return bool(q["on"])).size()
	return clampf(0.6 * Fleet.season_k() * liking(k) * (1.0 + 0.01 * float(TYPES[u["t"]]["rep"])) / (1.0 + 0.09 * maxi(n - 1, 0)), 0.04, 0.98)

## one leg between two stations: [passengers, takings, costs]
static func leg(u: Dictionary, a: int, b: int, ld: float, k: float) -> Array:
	var pax := 0.0
	var got := 0.0
	for c: String in TYPES[u["t"]]["cars"]:
		var cls := c if CLS.has(c) else ("first" if c == "lounge" else "")
		if cls != "":
			var n: float = float(SEATS[c]) * ld * {"eco": 1.0, "biz": 0.92, "first": 0.85}[cls]
			pax += n
			got += n * fare(a, b, cls, k) * 0.62
		else:
			got += 420.0 * ld + 60.0 * float(co().get("svc", 1))
	var old: float = {"new": 0.92, "used": 1.14, "lease": 1.0}[u["how"]]
	var cost := 380.0 + km(a, b) * 165.0 * float(TYPES[u["t"]]["burn"]) * old + pax * float(SERVICE[int(co().get("svc", 1))][1])
	return [pax, got, cost]

static func crew(u: Dictionary) -> int:
	return int(TYPES[u["t"]]["crew"]) * 260 * 2

static func wear(u: Dictionary) -> float:
	return {"new": 0.07, "used": 0.19, "lease": 0.12}[u["how"]]

static func guess(u: Dictionary, k := -1.0) -> int:
	var fixed := crew(u) + (lease(u["t"]) if String(u["how"]) == "lease" else 0)
	if not bool(u["on"]):
		return -fixed
	var kk := float(co()["k"]) if k < 0.0 else k
	var n := rides(u)
	var sum := 0.0
	for i in stations() - 1:
		var s := leg(u, i, i + 1, load_of(u, kk), kk)
		sum += (float(s[1]) - float(s[2])) * n / (stations() - 1)
	return int(sum) - fixed - int(wear(u) * n * float(TYPES[u["t"]]["price"]) * 0.00013)

static func estimate() -> int:
	if not founded():
		return 0
	var s := -OFFICE
	for u: Dictionary in fleet():
		s += guess(u)
	return s

const AD := 9000
static func advertise() -> String:
	if int(co()["ads"]) >= 9:
		return "Реклама уже оплачена на %d дней вперёд." % int(co()["ads"])
	if not Game.spend(AD, "Реклама железной дороги"):
		return "Нужно $%s." % Life.fmt(AD)
	co()["ads"] = int(co()["ads"]) + 3
	return ""

static func tick(h: float) -> void:
	if not has():
		return
	_metro_tick(h)
	if not founded():
		return
	var c := co()
	var d: Dictionary = c["day"]
	for u: Dictionary in fleet():
		if not bool(u["on"]):
			continue
		u["acc"] = float(u["acc"]) + h * rides(u) / 24.0
		while float(u["acc"]) >= 1.0:
			u["acc"] = float(u["acc"]) - 1.0
			if float(u["cond"]) < 22.0:
				d["off"] = int(d["off"]) + 1
				c["rep"] = maxf(float(c["rep"]) - 0.4, 5.0)
				continue
			var i := int(u["leg"]) % (stations() - 1)
			u["leg"] = int(u["leg"]) + 1
			var s := leg(u, i, i + 1, clampf(load_of(u) * rush(Game.time_hours) * 1.12 * randf_range(0.92, 1.08), 0.02, 1.0), float(c["k"]))
			d["n"] = int(d["n"]) + 1
			d["pax"] = float(d["pax"]) + float(s[0])
			for q: String in TYPES[u["t"]]["cars"]:
				d["room"] = float(d["room"]) + float(SEATS[q])
			d["rev"] = float(d["rev"]) + float(s[1])
			d["cost"] = float(d["cost"]) + float(s[2])
			u["cond"] = maxf(float(u["cond"]) - wear(u), 0.0)
			u["pax"] = int(u["pax"]) + int(s[0])
			u["sum"] = int(u["sum"]) + int(float(s[1]) - float(s[2]))
			c["pax"] = int(c["pax"]) + int(s[0])
	var goal := 45.0 + float(SERVICE[int(c["svc"])][2]) - 32.0 * (float(c["k"]) - 1.0)
	for u2: Dictionary in fleet():
		goal += float(TYPES[u2["t"]]["rep"]) * 0.6
		if float(u2["cond"]) < 45.0:
			goal -= 6.0
	c["rep"] = clampf(move_toward(float(c["rep"]), goal, h * 0.35), 5.0, 100.0)

static func daily() -> void:
	if not has():
		return
	_metro_daily()
	if not founded():
		return
	var c := co()
	if bool(c["auto"]):
		for u: Dictionary in fleet():
			if float(u["cond"]) < 60.0:
				fix(int(u["id"]), false)
	var d: Dictionary = c["day"]
	var wage := OFFICE
	var rent := 0
	for u2: Dictionary in fleet():
		wage += crew(u2)
		if String(u2["how"]) == "lease":
			rent += lease(u2["t"])
	var r := int(float(d["rev"]))
	var cost := int(float(d["cost"]))
	var tax := int(maxi(r - cost - wage - rent, 0) * Firm.TAX)
	var p := r - cost - wage - rent - int(float(d["fix"])) - tax
	var log_: Array = c["log"]
	log_.push_front({"d": Game.day - 1, "n": int(d["n"]), "off": int(d["off"]), "pax": int(float(d["pax"])), "load": float(d["pax"]) / maxf(float(d["room"]), 1.0), "rev": r, "cost": cost, "wage": wage, "rent": rent, "fix": int(float(d["fix"])), "tax": tax, "profit": p})
	if log_.size() > 7:
		log_.resize(7)
	c["total"] = int(c["total"]) + p
	c["ads"] = maxi(int(c["ads"]) - 1, 0)
	c["day"] = _zero()
	if p > 0:
		Bank.credit(p, "Прибыль: " + String(c["name"]))
		Progress.count("biz_profit", p)
		Progress.add_xp(20 + mini(p / 400, 120), "biz")
	elif p < 0 and Game.charge(-p, "Убыток: " + String(c["name"])) > 0:
		c["rep"] = maxf(5.0, float(c["rep"]) - 8.0)
	if not fleet().is_empty():
		PhoneData.message("biz", "Поезда «%s»: рейсов %d, пассажиров %s, итог дня %s$%s." % [c["name"], int(d["n"]), Life.fmt(int(float(d["pax"]))), "+" if p >= 0 else "−", Life.fmt(absi(p))])

static func book() -> Array:
	var out := []
	if founded():
		var heads := 8
		for u: Dictionary in fleet():
			heads += int(TYPES[u["t"]]["crew"]) * 2
		out.append(["Железнодорожная компания", fleet().size(), heads, int((co()["log"][0] as Dictionary)["profit"]) if not (co()["log"] as Array).is_empty() else 0])
	var ml := metro()
	if not ml.is_empty():
		var s := 0
		var h := 0
		for k: String in ml:
			s += int(ml[k]["last"])
			h += int(ml[k]["cars"]) * 9 + metro_stations(int(k)) * 8
		out.append(["Линии метро", ml.size(), h, s])
	return out

static func worth() -> int:
	if not has():
		return 0
	var t := START / 2 if founded() else 0
	for u: Dictionary in fleet():
		t += resale(u)
	for k: String in metro():
		t += int(METRO_START[int(k)] * 0.7) + int(metro()[k]["cars"]) * METRO_TRAIN / 2
	return t

# ------------------------------------------------------------------ the metro
static func metro() -> Dictionary:
	return st()["metro"] if has() else {}

static func metro_own(line: int) -> bool:
	return metro().has(str(line))

static func metro_name(line: int) -> String:
	return String(WorldGen.METRO_LINES[line][0])

static func metro_stations(line: int) -> int:
	return (WorldGen.METRO_LINES[line][2] as Array).size()

static func metro_color(line: int) -> Color:
	var m: Dictionary = metro().get(str(line), {})
	return Color(String(m["color"])) if m.has("color") else WorldGen.METRO_LINES[line][1]

## what the passenger pays at the machine: nothing on his own line
static func metro_fare(line: int) -> int:
	return 0 if metro_own(line) else Metro.FARE

static func metro_take(line: int) -> String:
	if metro_own(line):
		return "Эта линия уже ваша."
	var c: int = METRO_START[line]
	if not Game.spend(c, "Концессия метро: " + metro_name(line)):
		return "Нужно $%s." % Life.fmt(c)
	st()["metro"][str(line)] = {"since": Game.day, "cars": 2, "fare": 5, "svc": 1, "cond": 70.0, "pax": 0.0, "rev": 0.0, "cost": 0.0, "last": 0, "lastpax": 0, "total": 0, "all": 0}
	rev += 1
	Progress.count("metro_lines")
	PhoneData.message("biz", "Метро: «%s» теперь ваша. Добавляйте поезда, следите за чистотой и ценой жетона." % metro_name(line))
	return ""

static func metro_drop(line: int) -> String:
	var m: Dictionary = metro()[str(line)]
	var back := int(METRO_START[line] * 0.7) + int(m["cars"]) * METRO_TRAIN / 2
	metro().erase(str(line))
	rev += 1
	Game.add_money(back, "Продажа линии метро")
	return ""

static func metro_train(line: int) -> String:
	var m: Dictionary = metro()[str(line)]
	if int(m["cars"]) >= METRO_MOST:
		return "Больше поездов на линии не поместится: предел %d." % METRO_MOST
	if not Game.spend(METRO_TRAIN, "Поезд метро"):
		return "Нужно $%s." % Life.fmt(METRO_TRAIN)
	m["cars"] = int(m["cars"]) + 1
	return ""

const CLEAN := [["Редко", 0.0, "мусор на платформах"], ["Каждый день", 900.0, "чисто"], ["Круглые сутки", 2100.0, "как в музее"]]     # dollars a station

static func metro_fix_cost(line: int) -> int:
	return int((100.0 - float(metro()[str(line)]["cond"])) * 1150.0)

static func metro_fix(line: int) -> String:
	var c := metro_fix_cost(line)
	if c <= 0:
		return "Линия в полном порядке."
	if not Game.spend(c, "Ремонт линии метро"):
		return "Нужно $%s." % Life.fmt(c)
	metro()[str(line)]["cond"] = 100.0
	return ""

## passengers who want to go on a day, and how many the trains can carry
static func metro_flow(line: int) -> Array:
	var m: Dictionary = metro()[str(line)]
	var want: float = metro_stations(line) * 5600.0 * pow(float(m["fare"]) / 5.0, -1.15) * [0.8, 1.0, 1.14][int(m["svc"])] * (0.6 + 0.4 * float(m["cond"]) / 100.0) * (0.86 if CityLife.weekend(Game.day) else 1.0)
	# seldom trains: fewer people wait for them
	want *= clampf(0.62 + 0.07 * int(m["cars"]), 0.6, 1.12)
	return [want, int(m["cars"]) * 11500.0]

static func metro_cost(line: int) -> int:
	var m: Dictionary = metro()[str(line)]
	return int(int(m["cars"]) * 7800 + metro_stations(line) * (5200.0 + float(CLEAN[int(m["svc"])][1])))

static func metro_guess(line: int) -> int:
	var f := metro_flow(line)
	return int((minf(f[0], f[1]) * float(metro()[str(line)]["fare"]) - metro_cost(line)) * (1.0 - Firm.TAX))

## minutes between two trains
static func metro_every(line: int) -> float:
	return clampf(metro_stations(line) * 4.6 / float(maxi(int(metro()[str(line)]["cars"]), 1)), 1.5, 30.0)

static func _metro_tick(h: float) -> void:
	for k: String in metro():
		var m: Dictionary = metro()[k]
		var f := metro_flow(int(k))
		var n: float = minf(float(f[0]) / 24.0 * rush(Game.time_hours) * 1.12, float(f[1]) / 24.0 * 1.6) * h
		m["pax"] = float(m["pax"]) + n
		m["rev"] = float(m["rev"]) + n * float(m["fare"])
		m["cost"] = float(m["cost"]) + metro_cost(int(k)) * h / 24.0
		m["cond"] = maxf(float(m["cond"]) - h * 0.09, 0.0)

static func _metro_daily() -> void:
	for k: String in metro():
		var m: Dictionary = metro()[k]
		var g := float(m["rev"]) - float(m["cost"])
		var p := int(g * (1.0 - Firm.TAX) if g > 0.0 else g)
		m["last"] = p
		m["lastpax"] = int(float(m["pax"]))
		m["all"] = int(m["all"]) + int(float(m["pax"]))
		m["total"] = int(m["total"]) + p
		m["pax"] = 0.0
		m["rev"] = 0.0
		m["cost"] = 0.0
		if p > 0:
			Bank.credit(p, "Метро: " + metro_name(int(k)))
			Progress.count("biz_profit", p)
		elif p < 0:
			Game.charge(-p, "Метро: " + metro_name(int(k)))
