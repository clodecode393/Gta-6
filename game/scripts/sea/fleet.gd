class_name Fleet
extends RefCounted
## The player's shipping company in numbers: ferries on a line, liners on a round, their crews, fares and books; and his
## private yachts, which lie where they were left and go where he says.

const START := 900000
const OFFICE := 3600             # a day
const USED := {"ferry": 0.12, "liner": 0.08, "yacht": 0.45, "cargo": 0.14}
const LEASE := 80.0
const MOST := {"ferry": 6, "liner": 4, "yacht": 3, "cargo": 2}
const NAMES := ["Южный Крест", "Морская Звезда", "Золотой Берег", "Мирадо Марин", "Синий Горизонт", "Альбатрос"]
const SHIPS := ["Жемчужина", "Виктория", "Лазурит", "Орион", "Изабелла", "Горизонт", "Легенда", "Афродита", "Марианна", "Нептун", "Фортуна", "Скарлетт"]
## [name, dollars a guest, what the name gains, what he gets]
const SERVICE := [["Простой", 4.0, -8.0, "вода и чистая каюта"], ["Обычный", 15.0, 4.0, "шведский стол, музыка"], ["Отличный", 32.0, 15.0, "шеф-повар, шоу, экскурсии"], ["Премиум", 62.0, 25.0, "дворецкие, устрицы, звёзды на сцене"]]

static var rev := 0

static func co() -> Dictionary:
	return Sea.st()["co"]

static func founded() -> bool:
	return Sea.has() and not (Sea.st()["co"] as Dictionary).is_empty()

static func fleet() -> Array:
	return Sea.st()["fleet"] if Sea.has() else []

static func yachts() -> Array:
	return Sea.st()["yachts"] if Sea.has() else []

static func unit(id: int) -> Dictionary:
	for u: Dictionary in fleet() + yachts():
		if int(u["id"]) == id:
			return u
	return {}

static func mine(id: String) -> bool:
	return id.begins_with("m")

static func num(id: String) -> int:
	return int(id.substr(1))

static func _id() -> int:
	var n := int(Sea.st()["next"])
	Sea.st()["next"] = n + 1
	return n

static func _zero() -> Dictionary:
	return {"n": 0, "pax": 0.0, "room": 0.0, "rev": 0.0, "cost": 0.0, "fix": 0.0, "off": 0}

static func found(nm: String) -> String:
	if founded():
		return "Компания уже есть."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(START, "Морская компания «%s»" % t):
		return "Нужно $%s." % Life.fmt(START)
	Sea.st()["co"] = {"name": t, "hull": "f4f5f2", "line": "1e62c8", "funnel": "f9c22e", "k": 1.0, "svc": 1, "rep": 42.0, "ads": 0, "auto": true, "since": Game.day, "total": 0, "pax": 0, "day": _zero(), "log": []}
	rev += 1
	PhoneData.message("biz", "Морская компания «%s» зарегистрирована. Купите паром или лайнер и дайте ему маршрут." % t)
	return ""

static func look(u: Dictionary) -> Dictionary:
	var o := u if kind(u) == "yacht" else co()
	var l := {"name": co().get("name", ""), "hull": String(o["hull"]), "line": String(o["line"]), "funnel": String(o["funnel"]), "trim": u.get("trim", "cream")}
	var g: Dictionary = o.get("logo", {})
	if g.is_empty():
		g = AutoBrand.brand().get("logo", {})
	if not g.is_empty():
		l["logo"] = g.duplicate()
	return l

static func kind(u: Dictionary) -> String:
	return Sea.kind(u["t"])

static func set_look(key: String, v: Variant, id := -1) -> void:
	(unit(id) if id >= 0 else co())[key] = v
	repaint()

static func repaint() -> void:
	rev += 1

# ------------------------------------------------------------------ ships
static func price(t: String, how: String) -> int:
	var p := float(Sea.TYPES[t]["price"])
	if t.begins_with("yacht") and Firm.has_part("yacht", "sale"):
		p *= 0.94
	return int(p) if how == "new" else (int(snappedf(p * float(USED[Sea.kind(t)]), 10000.0)) if how == "used" else 0)

static func lease(t: String) -> int:
	return int(snappedf(float(Sea.TYPES[t]["price"]) * float(USED[Sea.kind(t)]) / (LEASE if Sea.kind(t) != "liner" else 110.0), 100.0))

static func count(kd: String) -> int:
	return (yachts() if kd == "yacht" else fleet()).filter(func(u: Dictionary) -> bool: return kind(u) == kd).size()

static func buy(t: String, how: String) -> String:
	var kd := Sea.kind(t)
	if kd != "yacht" and not founded():
		return "Сначала создайте компанию."
	if count(kd) >= int(MOST[kd]):
		return "Больше кораблей этого вида ваши причалы не примут: предел %d." % int(MOST[kd])
	var c := price(t, how) if how != "lease" else lease(t) * 5
	if not Game.spend(c, "Корабль: " + String(Sea.TYPES[t]["name"])):
		return "Нужно $%s." % Life.fmt(c)
	var used := (fleet() + yachts()).map(func(q: Dictionary) -> String: return q["nm"])
	var free := SHIPS.filter(func(q: String) -> bool: return not used.has(q))
	var u := {"id": _id(), "t": t, "how": how, "paid": c if how != "lease" else 0, "cond": 100.0 if how == "new" else (64.0 + randf() * 14.0 if how == "used" else 86.0), "nm": String(free[0]) if not free.is_empty() else "Мирадо", "pax": 0, "sum": 0, "day": Game.day}
	if kd == "yacht":
		u.merge({"hull": "f7f8fa", "line": "14284f", "funnel": "d4a017", "trim": "cream", "at": "", "b": free_yacht_berth(""), "leg": {}, "rent": false, "till": 0.0, "last": 0, "hrs": 0.0})
		yachts().append(u)
		PhoneData.message("biz", "Ваша яхта «%s» стоит в порту Сан-Мирадо. Экипаж ждёт вас." % u["nm"])
	else:
		u.merge({"line": [], "first": 0.0, "ba": "", "ph": 0, "since": 0.0})
		fleet().append(u)
	rev += 1
	Progress.count("ships")
	return ""

static func resale(u: Dictionary) -> int:
	return 0 if String(u["how"]) == "lease" else int(float(u["paid"]) * (0.5 + 0.32 * float(u["cond"]) / 100.0))

static func sell(id: int) -> String:
	var u := unit(id)
	if u.is_empty():
		return "Этого корабля больше нет."
	if aboard(id):
		return "Вы сейчас на борту."
	var m := resale(u)
	fleet().erase(u)
	yachts().erase(u)
	rev += 1
	if m > 0:
		Game.add_money(m, "Продажа корабля «%s»" % u["nm"])
	return ""

static func aboard(id: int) -> bool:
	var w := GameWorld.instance
	return w != null and w.sea != null and w.sea.voyage != null and w.sea.voyage.id == "m%d" % id

static func rename(id: int, t: String) -> String:
	t = t.strip_edges().left(18)
	if t.length() < 2:
		return "Слишком короткое название."
	unit(id)["nm"] = t
	repaint()
	return ""

static func fix_cost(u: Dictionary) -> int:
	return int((100.0 - float(u["cond"])) * float(Sea.TYPES[u["t"]]["price"]) * 0.00011 * (0.6 if Firm.has_part("port", "dock") or Firm.has_part("yacht", "dock") else 1.0))

static func fix(id: int, told := true) -> String:
	var u := unit(id)
	var c := fix_cost(u)
	if c <= 0:
		return "Корабль в полном порядке."
	if told:
		if not Game.spend(c, "Ремонт: «%s»" % u["nm"]):
			return "Нужно $%s." % Life.fmt(c)
	else:
		co()["day"]["fix"] = float(co()["day"]["fix"]) + c
	u["cond"] = 100.0
	return ""

# ------------------------------------------------------------------ lines and rounds
## [port, berth] of a daily timetable -> how long the ship lies there: [[from, hours], …]
static func _stays(legs: Array) -> Array:
	var out := []
	for i in legs.size():
		var a: Dictionary = legs[i]
		var n: Dictionary = legs[(i + 1) % legs.size()]
		var arr := float(a["dep"]) + float(a["dur"])
		out.append([a["to"], a["bb"], fposmod(arr, 24.0), fposmod(float(n["dep"]) - arr, 24.0)])
	return out

static func _busy(but: int) -> Array:
	var out := []
	for f: Array in Sea.FERRIES:
		out.append_array(_stays(Sea.plan(f[0])["l"]))
	for u: Dictionary in fleet():
		if kind(u) == "ferry" and int(u["id"]) != but and not (u["line"] as Array).is_empty():
			out.append_array(_stays(Sea.plan("m%d" % int(u["id"]))["l"]))
	return out

static func _free(stays: Array, busy: Array) -> bool:
	for s: Array in stays:
		for b: Array in busy:
			if s[0] == b[0] and s[1] == b[1] and (fposmod(float(b[2]) - float(s[2]), 24.0) < float(s[3]) + 0.35 or fposmod(float(s[2]) - float(b[2]), 24.0) < float(b[3]) + 0.35):
				return false
	return true

## hours and berths for a ferry on a line: {first, ba} or {} when the quays are taken
static func room_for(t: String, a: String, b: String, but := -1) -> Dictionary:
	var busy := _busy(but)
	for i in Sea.berths(a, "F"):
		for h in 48:
			var first := fposmod(6.0 + h * 0.5, 24.0)
			var l := Sea.ferry_legs(t, a, b, first, "F%d" % i, "F0")
			if _free(_stays(l), busy):
				return {"first": first, "ba": "F%d" % i}
	return {}

## a ferry between two ports, a liner on a round of up to five ([] = she stays in the roads)
static func assign(id: int, stops: Array) -> String:
	var u := unit(id)
	if stops.is_empty():
		u["line"] = []
		rev += 1
		return ""
	if stops.size() < 2:
		return "Нужно хотя бы два порта."
	if kind(u) == "ferry":
		var r := room_for(u["t"], stops[0], stops[1], id)
		if r.is_empty():
			return "На этой линии нет свободных причалов. Выберите другую."
		u["first"] = r["first"]
		u["ba"] = r["ba"]
	elif kind(u) == "cargo":
		var other := fleet().filter(func(q: Dictionary) -> bool: return kind(q) == "cargo" and int(q["id"]) != id and not (q["line"] as Array).is_empty())
		u["ph"] = Game.day % 2 if other.is_empty() else 1 - int(other[0]["ph"])
	else:
		u["ph"] = posmod(-Game.day - (1 if Game.time_hours > Sea.CAST_OFF - 1.0 else 0), stops.size())
	u["line"] = stops.duplicate()
	u["since"] = Sea.now() + 0.5
	rev += 1
	return ""

static func plan(id: String) -> Dictionary:
	var u := unit(num(id))
	var out := {"p": 1, "l": [], "ph": 0}
	if u.is_empty() or kind(u) == "yacht" or (u["line"] as Array).is_empty():
		return out
	var l: Array = u["line"]
	if kind(u) == "ferry":
		out["l"] = Sea.ferry_legs(u["t"], l[0], l[1], float(u["first"]), u["ba"], "F0")
	elif kind(u) == "cargo":
		out = Sea.freighter(u["t"], "G1", int(u["ph"]))
	else:
		var nr := fleet().filter(func(q: Dictionary) -> bool: return kind(q) == "liner").find(u)
		out = Sea.round_trip(u["t"], l, int(u["ph"]), func(p: String, _i: int) -> String: return "L1" if p == "" and nr == 0 else "A%d" % nr)
	out["since"] = float(u["since"])
	return out

## all own ships for the list of everybody
static func ships() -> Array:
	var out := []
	for u: Dictionary in fleet() + yachts():
		out.append({"id": "m%d" % int(u["id"]), "t": u["t"], "nm": u["nm"], "line": "MY", "look": look(u), "own": int(u["id"])})
	return out

## a ship without a timetable: a yacht at her berth or on her way, a new ship in the roads
static func idle(id: String) -> Dictionary:
	var u := unit(num(id)) if mine(id) else {}
	if u.is_empty():
		return {}
	if kind(u) != "yacht":
		var n := fleet().find(u)
		var b := "A%d" % (n % 5)
		return {"leg": {}, "x": -1.0, "at": "", "b": b, "xf": Sea.moored("", b, u["t"], 260.0), "v": 0.0, "until": 1e18}
	var g: Dictionary = u["leg"]
	if not g.is_empty():
		var x := (Sea.now() - float(g["t0"])) * Sea.HOUR
		var w := Sea.way(g["from"], g["ba"], g["to"], g["bb"], u["t"])
		if x >= 0.0 and x < Sea.secs(w, g["v"]):
			var s := Sea.sail(w, g["v"], x)
			return {"leg": g, "x": x, "at": "", "b": "", "xf": s["xf"], "v": s["v"], "until": g["t1"], "s": s["s"]}
		if x >= 0.0:
			u["at"] = g["to"]
			u["b"] = g["bb"]
			u["leg"] = {}
	if away(u):
		return {}
	return {"leg": u["leg"], "x": -1.0, "at": u["at"], "b": u["b"], "xf": Sea.moored(u["at"], u["b"], u["t"]), "v": 0.0, "until": 1e18 if (u["leg"] as Dictionary).is_empty() else float(g["t0"])}

# ------------------------------------------------------------------ money
static func liking(k := -1.0) -> float:
	var c := co()
	var f := float(c["k"]) if k < 0.0 else k
	return pow(clampf(float(c["rep"]), 5.0, 100.0) / 50.0, 0.6) * pow(f, -1.35) * (1.0 + 0.05 * int(c["svc"])) * (1.18 if int(c["ads"]) > 0 else 1.0)

static func season_k() -> float:
	return Firm.season(true) * (1.12 if CityLife.weekend(Game.day) else 1.0)

## the share of the places that is sold
static func load_of(u: Dictionary, a: String, b: String, k := -1.0) -> float:
	var kd := kind(u)
	if kd == "cargo":
		return clampf(0.62 * liking(k) * (1.12 if Harbour.has() else 1.0), 0.1, 0.98)
	var same := 0
	for q: Dictionary in fleet():
		if q != u and kind(q) == kd and (q["line"] as Array).has(a) and (q["line"] as Array).has(b):
			same += 1
	var g := (Wings.guests(a) + Wings.guests(b)) / 700.0
	var port := 0.05 if Firm.has_part("port", "pass" if kd == "ferry" else "cruise") else 0.0
	return clampf(((0.56 if kd == "ferry" else 0.68) * season_k() * liking(k) + g + port) / (1.0 + same * (0.4 if kd == "ferry" else 0.22)), 0.04, 0.98)

## one passage: [passengers, takings, costs]
static func passage(u: Dictionary, a: String, b: String, ld: float, k: float) -> Array:
	var sp: Dictionary = Sea.TYPES[u["t"]]
	var d := Harbour.km(a, b)
	var pax := float(sp["pax"]) * ld
	var svc := float(SERVICE[int(co().get("svc", 1))][1])
	var old: float = {"new": 0.9, "used": 1.15, "lease": 1.0}[u["how"]]
	if Firm.has_part("port", "fuel"):
		old *= 0.85
	if kind(u) == "cargo":
		var boxes := 1100.0 * ld
		return [0.0, boxes * 92.0 * k, 15000.0 * old + 2400.0]
	if kind(u) == "ferry":
		var got := pax * (14.0 + d * 2.4) * k * 0.93 + float(sp["cars"]) * ld * (30.0 + d * 5.0) * k
		return [pax, got, (900.0 + d * 240.0) * float(sp["burn"]) * old + 1100.0 + pax * svc * 0.14]
	var night := 165.0 if String(u["t"]) == "liner" else 155.0
	return [pax, pax * (night * 1.42 * k + 46.0), (9000.0 + d * 1300.0) * float(sp["burn"]) * old + 5200.0 + pax * (22.0 + svc)]

static func crew(u: Dictionary) -> int:
	return int(Sea.TYPES[u["t"]]["crew"]) * (118 if kind(u) == "liner" else 150)

static func wear(u: Dictionary) -> float:
	return {"new": 0.14, "used": 0.4, "lease": 0.26}[u["how"]] * (2.0 if kind(u) == "liner" else 1.0)

## what she should earn a day on this line
static func guess(u: Dictionary, stops: Array, k := -1.0) -> int:
	var fixed := crew(u) + (lease(u["t"]) if String(u["how"]) == "lease" else 0)
	if stops.size() < 2:
		return -fixed
	var kk := float(co()["k"]) if k < 0.0 else k
	var sum := 0.0
	var n := 0.0
	if kind(u) == "ferry":
		var s := passage(u, stops[0], stops[1], load_of(u, stops[0], stops[1], kk), kk)
		n = Sea.ferry_legs(u["t"], stops[0], stops[1], 6.0, "F0", "F0").size()
		sum = (float(s[1]) - float(s[2])) * n
	else:
		for i in stops.size():
			var a := String(stops[i])
			var b := String(stops[(i + 1) % stops.size()])
			var s2 := passage(u, a, b, load_of(u, a, b, kk), kk)
			sum += float(s2[1]) - float(s2[2])
		sum /= stops.size()
		n = 1.0
	return int(sum) - fixed - int(wear(u) * n * float(Sea.TYPES[u["t"]]["price"]) * 0.00011)

static func estimate() -> int:
	if not founded():
		return 0
	var s := -OFFICE
	for u: Dictionary in fleet():
		s += guess(u, u["line"])
	return s

const AD := 15000
static func advertise() -> String:
	if int(co()["ads"]) >= 9:
		return "Реклама уже оплачена на %d дней вперёд." % int(co()["ads"])
	if not Game.spend(AD, "Реклама морской компании"):
		return "Нужно $%s." % Life.fmt(AD)
	co()["ads"] = int(co()["ads"]) + 3
	return ""

static func tick(h: float) -> void:
	if not Sea.has():
		return
	Sea.sweep()
	for y: Dictionary in yachts():
		idle("m%d" % int(y["id"]))
		if away(y):
			y["till"] = float(y["till"]) + yacht_income(y) * h / 9.0
			y["cond"] = maxf(float(y["cond"]) - 0.08 * h, 0.0)
			if float(y["cond"]) < 25.0:
				y["rent"] = false
				PhoneData.message("biz", "Яхта «%s» больше не сдаётся: ей нужен ремонт." % y["nm"])
	if not founded():
		return
	var n := Sea.now()
	var c := co()
	var d: Dictionary = c["day"]
	for u: Dictionary in fleet():
		if (u["line"] as Array).is_empty():
			continue
		for g: Dictionary in Sea.calls("m%d" % int(u["id"]), n - h, 3 + int(h / 3.0)):
			var t0: float = g["t0"]
			if t0 <= n - h or t0 > n:
				continue
			if float(u["cond"]) < 22.0:
				d["off"] = int(d["off"]) + 1
				c["rep"] = maxf(float(c["rep"]) - 1.0, 5.0)
				continue
			var s := passage(u, g["from"], g["to"], clampf(load_of(u, g["from"], g["to"]) * randf_range(0.92, 1.08), 0.02, 1.0), float(c["k"]))
			d["n"] = int(d["n"]) + 1
			d["pax"] = float(d["pax"]) + float(s[0])
			d["room"] = float(d["room"]) + float(Sea.TYPES[u["t"]]["pax"])
			d["rev"] = float(d["rev"]) + float(s[1])
			d["cost"] = float(d["cost"]) + float(s[2])
			u["cond"] = maxf(float(u["cond"]) - wear(u), 0.0)
			u["pax"] = int(u["pax"]) + int(s[0])
			u["sum"] = int(u["sum"]) + int(float(s[1]) - float(s[2]))
			c["pax"] = int(c["pax"]) + int(s[0])
	var goal := 45.0 + float(SERVICE[int(c["svc"])][2]) - 32.0 * (float(c["k"]) - 1.0) + minf(fleet().size() * 1.5, 9.0)
	for u2: Dictionary in fleet():
		if float(u2["cond"]) < 45.0:
			goal -= 6.0
	c["rep"] = clampf(move_toward(float(c["rep"]), goal, h * 0.35), 5.0, 100.0)

static func daily() -> void:
	if not Sea.has():
		return
	for y: Dictionary in yachts():
		var p0 := int(float(y["till"])) - yacht_keep(y)
		y["till"] = 0.0
		y["last"] = p0
		if p0 > 0:
			Bank.credit(p0, "Аренда яхты «%s»" % y["nm"])
		else:
			Game.charge(-p0, "Экипаж и стоянка: «%s»" % y["nm"])
	if not founded():
		return
	var c := co()
	if bool(c["auto"]):
		for u: Dictionary in fleet():
			if float(u["cond"]) < 60.0 and not aboard(int(u["id"])):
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
		PhoneData.message("biz", "Морская компания «%s»: рейсов %d, пассажиров %s, итог дня %s$%s." % [c["name"], int(d["n"]), Life.fmt(int(float(d["pax"]))), "+" if p >= 0 else "−", Life.fmt(absi(p))])

static func book() -> Array:
	var out := []
	if founded():
		var heads := 9
		for u: Dictionary in fleet():
			heads += int(Sea.TYPES[u["t"]]["crew"])
		out.append(["Морская компания", fleet().size(), heads, int((co()["log"][0] as Dictionary)["profit"]) if not (co()["log"] as Array).is_empty() else 0])
	if not yachts().is_empty():
		var s := 0
		var h := 0
		for y: Dictionary in yachts():
			s += int(y["last"])
			h += int(Sea.TYPES[y["t"]]["crew"])
		out.append(["Яхты", yachts().size(), h, s])
	return out

static func worth() -> int:
	if not Sea.has():
		return 0
	var t := START / 2 if founded() else 0
	for u: Dictionary in fleet() + yachts():
		t += resale(u)
	return t

# ------------------------------------------------------------------ private yachts
static func yacht_keep(y: Dictionary) -> int:
	return int(Sea.TYPES[y["t"]]["crew"]) * 160 + int(float(Sea.TYPES[y["t"]]["price"]) * 0.00006)

static func yacht_income(y: Dictionary) -> int:
	return int(float(Sea.TYPES[y["t"]]["price"]) * 0.00052 * (0.55 + 0.45 * float(y["cond"]) / 100.0) * season_k() * (1.2 if Firm.has_kind("yacht") else 1.0))

## let out to others she is at sea from nine to six
static func away(y: Dictionary) -> bool:
	return bool(y["rent"]) and Game.time_hours >= 9.0 and Game.time_hours < 18.0 and (y["leg"] as Dictionary).is_empty() and not aboard(int(y["id"]))

static func free_yacht_berth(p: String, but := -1) -> String:
	var used := {}
	for y: Dictionary in yachts():
		if int(y["id"]) != but:
			var g: Dictionary = y["leg"]
			if String(y["at"]) == p:
				used[y["b"]] = true
			if not g.is_empty() and String(g["to"]) == p:
				used[g["bb"]] = true
	for i in 3:
		if not used.has("Y%d" % i):
			return "Y%d" % i
	return ""

static func fuel(t: String, a: String, b: String) -> int:
	return int((600.0 + Sea.km(a, b) * 210.0) * float(Sea.TYPES[t]["burn"]) * 4.0)

## she casts off for another port; the crew alone or with the owner
static func sail_to(id: int, to: String) -> String:
	var y := unit(id)
	if y.is_empty():
		return "Этой яхты больше нет."
	if not (y["leg"] as Dictionary).is_empty():
		return "Яхта уже идёт в другой порт."
	if String(y["at"]) == to:
		return "Яхта уже там."
	if away(y):
		return "Яхта сдана до 18:00."
	if float(y["cond"]) < 20.0:
		return "Яхте нужен ремонт."
	var b := free_yacht_berth(to, id)
	if b == "":
		return "Все места там заняты."
	var c := fuel(y["t"], y["at"], to)
	if not Game.spend(c, "Топливо: яхта «%s»" % y["nm"]):
		return "Нужно $%s." % Life.fmt(c)
	var v: float = Sea.TYPES[y["t"]]["v"]
	var t0 := Sea.now() + 0.05
	y["leg"] = {"from": y["at"], "ba": y["b"], "to": to, "bb": b, "t0": t0, "t1": t0 + Sea.secs(Sea.way(y["at"], y["b"], to, b, y["t"]), v) / Sea.HOUR, "v": v, "t": y["t"], "ship": "m%d" % id, "key": "m%d:y%d" % [id, int(t0 * 100.0)]}
	y["cond"] = maxf(float(y["cond"]) - 0.5, 0.0)
	return ""
