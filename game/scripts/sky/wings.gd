class_name Wings
extends RefCounted
## The player's own airline and private jets in numbers. The aeroplanes of the airline fly in the common timetable (Air)
## to real gates in the colours the player has chosen; how full they are follows from the seats of all airlines on the
## line, the fare, the service and the name. Private jets stand where they landed last and wait for their owner.

const START := 1500000             # licence, office, first people
const OFFICE := 5200               # a day
const USED := 0.02                 # a machine out of the desert store costs so much of a new one
const LEASE := 90.0                # the lease a day: the price of a used one divided by this
const MAX_FLEET := 12
const MARKS := {"sun": "Солнце", "star": "Звезда", "gem": "Кристалл", "palm": "Пальма", "peak": "Вершина", "logo": "Свой логотип"}
const NAMES := ["Крылья Мирадо", "Золотой Маршрут", "Южный Экспресс", "Альбатрос", "Бриз Эйр", "Небесный Мост", "Океан Эйр", "Вектор"]
const COLORS := ["f2f2f4", "1b1c20", "c62828", "ef6c00", "f9c22e", "2e8b57", "00a3a3", "1e62c8", "14284f", "6a3fb5", "d81b7a", "8d99a6"]
## [name, dollars a passenger, what the name gains, what the traveller gets]
const SERVICE := [["Без излишеств", 0.0, -8.0, "только вода"], ["Обычный", 7.0, 4.0, "напитки и обед"], ["Отличный", 16.0, 15.0, "горячий обед, фильмы, пледы"], ["Премиум", 34.0, 25.0, "меню шеф-повара и подарки"]]
const HOW := {"new": "новый", "used": "с хранения", "lease": "в лизинге"}

static var rev := 0                # grows whenever the timetable or the colours change

static func st() -> Dictionary:
	if not Game.life.has("sky"):
		Game.life["sky"] = {}
	var s: Dictionary = Game.life["sky"]
	for k: String in ["al", "hangar"]:
		if not s.has(k):
			s[k] = {}
	for k2: String in ["fleet", "jets"]:
		if not s.has(k2):
			s[k2] = []
	if not s.has("next"):
		s["next"] = 1
	return s

static func al() -> Dictionary:
	return st()["al"]

static func founded() -> bool:
	return Game.life.has("sky") and not (st()["al"] as Dictionary).is_empty()

static func fleet() -> Array:
	return st()["fleet"]

static func unit(id: int) -> Dictionary:
	for u: Dictionary in fleet():
		if int(u["id"]) == id:
			return u
	return {}

static func _id() -> int:
	var n := int(st()["next"])
	st()["next"] = n + 1
	return n

# ------------------------------------------------------------------ the airline
static func found(nm: String) -> String:
	if founded():
		return "Авиакомпания уже есть."
	var t := nm.strip_edges().left(18)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(START, "Авиакомпания «%s»" % t):
		return "Нужно $%s." % Life.fmt(START)
	st()["al"] = {"name": t, "code": code_of(t), "body": "f2f2f4", "tail": "1e62c8", "line": "f9c22e", "mark": "star", "k": 1.0, "svc": 1, "rep": 40.0, "ads": 0, "auto": true,
		"since": Game.day, "total": 0, "pax": 0, "day": _zero(), "log": [], "off": 0}
	paint()
	PhoneData.message("biz", "Авиакомпания «%s» получила лицензию. Теперь нужны самолёты и линии: приложение «Империя» — «Авиация»." % t)
	return ""

static func _zero() -> Dictionary:
	return {"n": 0, "off": 0, "pax": 0.0, "seats": 0.0, "rev": 0.0, "cost": 0.0, "svc": 0.0, "fix": 0.0}

## two letters of the name for the numbers of the flights
static func code_of(t: String) -> String:
	var out := ""
	for w: String in t.to_upper().split(" ", false):
		var c := _latin(w.left(1))
		if c != "":
			out += c
	if out.length() < 2:
		for i in range(1, t.length()):
			out += _latin(t.to_upper().substr(i, 1))
			if out.length() >= 2:
				break
	out = (out + "XQ").left(2)
	return out if not ["MR", "AJ", "SF", "PC", "VL"].has(out) else out.left(1) + "Q"

static func _latin(c: String) -> String:
	const ABC := "ABVGDEJZIYKLMNOPRSTUFHCCWW Y EUY"             # (for the 32 letters from U+0410 on)
	var n := c.unicode_at(0) if c.length() == 1 else 0
	if n >= 0x410 and n < 0x430:
		return ABC[n - 0x410].strip_edges()
	match n:
		0x401, 0x404: return "E"
		0x406, 0x407: return "I"
		0x490: return "G"
	return c if c.length() == 1 and c >= "A" and c <= "Z" else ""

## the entry among the airlines (Air.LINES) follows from the record
static func paint() -> void:
	rev += 1
	var a: Dictionary = al() if Game.life.has("sky") else {}
	if a.is_empty():
		Air.LINES.erase("MY")
	else:
		Air.LINES["MY"] = {"name": a["name"], "body": Color(String(a["body"])), "tail": Color(String(a["tail"])), "line": Color(String(a["line"])), "k": float(a["k"]), "mark": a["mark"], "text": "ваша авиакомпания", "code": a["code"], "logo": logo_of(a)}
	for k: String in Air.LINES.keys():
		if k.begins_with("J") and k.length() > 1 and k.substr(1).is_valid_int() and jet(int(k.substr(1))).is_empty():
			Air.LINES.erase(k)
	for j: Dictionary in jets():
		Air.LINES["J%d" % int(j["id"])] = {"name": j["name"], "body": Color(String(j["body"])), "tail": Color(String(j["tail"])), "line": Color(String(j["line"])), "k": 1.0, "mark": j["mark"], "text": "ваш частный самолёт", "logo": logo_of(j)}

## the owner's own sign: what he made for this aeroplane, else the badge of his car make
static func logo_of(o: Dictionary) -> Dictionary:
	var l: Dictionary = o.get("logo", {})
	if l.is_empty():
		l = AutoBrand.brand().get("logo", {})
	if l.is_empty():
		l = {"shape": "circle", "sign": "crown", "text": "", "c1": String(o["line"]), "c2": String(o["tail"])}
	return l.duplicate()

static func set_look(key: String, v: Variant) -> void:
	al()[key] = v
	if key == "name":
		al()["code"] = code_of(String(v))
	_repaint("MY")

static func _repaint(k: String) -> void:
	paint()
	Airliner.forget(k)
	if GameWorld.instance != null and GameWorld.instance.air != null:
		GameWorld.instance.air.redo(k)

# ------------------------------------------------------------------ aeroplanes
static func price(t: String, how: String) -> int:
	var p := float(Air.TYPES[t]["price"])
	return int(p) if how == "new" else (int(snappedf(p * USED, 10000.0)) if how == "used" else 0)

static func lease(t: String) -> int:
	return int(snappedf(float(Air.TYPES[t]["price"]) * USED / LEASE, 100.0))

static func buy(t: String, how: String) -> String:
	if not founded():
		return "Сначала создайте авиакомпанию."
	if fleet().size() >= MAX_FLEET:
		return "В парке уже %d самолётов: больше мест на стоянке нет." % MAX_FLEET
	var c := price(t, how) if how != "lease" else lease(t) * 5
	if not Game.spend(c, "%s: %s" % [al()["name"], Air.TYPES[t]["name"]]):
		return "Нужно $%s." % Life.fmt(c)
	fleet().append({"id": _id(), "t": t, "how": how, "paid": c if how != "lease" else 0, "cond": 100.0 if how == "new" else (66.0 + randf() * 12.0 if how == "used" else 88.0), "line": [], "legs": [], "from": 0.0, "hrs": 0.0, "pax": 0, "sum": 0, "day": Game.day})
	return ""

## what one gets for it
static func resale(u: Dictionary) -> int:
	if String(u["how"]) == "lease":
		return 0
	return int(float(u["paid"]) * (0.45 + 0.35 * float(u["cond"]) / 100.0))

static func sell(id: int) -> String:
	var u := unit(id)
	if u.is_empty():
		return "Этого самолёта больше нет."
	var m := resale(u)
	assign(id, "", "")
	fleet().erase(u)
	if m > 0:
		Game.add_money(m, "Продажа самолёта: " + String(Air.TYPES[u["t"]]["name"]))
	return ""

## points that fall every flight, dollars for one point
static func wear(u: Dictionary) -> float:
	return {"new": 0.16, "used": 0.42, "lease": 0.28}[u["how"]]

static func fix_cost(u: Dictionary) -> int:
	return int((100.0 - float(u["cond"])) * float(Air.TYPES[u["t"]]["price"]) * USED * 0.0013 * (0.5 if hangar() > 0 else 1.0))

static func fix(id: int, told := true) -> String:
	var u := unit(id)
	var c := fix_cost(u)
	if c <= 0:
		return "Самолёт в полном порядке."
	if told:
		if not Game.spend(c, "Ремонт: " + String(Air.TYPES[u["t"]]["name"])):
			return "Нужно $%s." % Life.fmt(c)
	else:
		al()["day"]["fix"] = float(al()["day"]["fix"]) + c
	u["cond"] = 100.0
	return ""

static func hangar() -> int:
	return int((st()["hangar"] as Dictionary).get("lv", 0)) if Game.life.has("sky") else 0

const HANGAR := 1900000
static func build_hangar() -> String:
	if hangar() > 0:
		return "Ангар уже построен."
	if not Game.spend(HANGAR, "Ангар в аэропорту"):
		return "Нужно $%s." % Life.fmt(HANGAR)
	st()["hangar"] = {"lv": 1, "day": Game.day}
	if GameWorld.instance != null and GameWorld.instance.air != null:
		GameWorld.instance.air.sky.refresh(true)
	return ""

# ------------------------------------------------------------------ lines
## every pair of airports once
static func pairs() -> Array:
	var out := []
	for i in Air.PORTS.size():
		for j in range(i + 1, Air.PORTS.size()):
			out.append([Air.PORTS[i], Air.PORTS[j]])
	return out

## puts an aeroplane on a line ("" = none): it needs gates and a free runway at every stop
static func assign(id: int, a: String, b: String) -> String:
	var u := unit(id)
	if a == b:
		u["line"] = []
		u["legs"] = []
		_changed(u)
		return ""
	var got := Air.plan(String(u["t"]), a, b, id)
	if got.is_empty():
		return "Для этого самолёта на линии нет свободных выходов или взлётного времени. Выберите другую линию или самолёт поменьше."
	u["line"] = [a, b]
	u["legs"] = got
	# the first flight leaves when the aeroplane is there and the seats are on sale
	u["from"] = Air.now() + 1.0
	_changed(u)
	return ""

static func _changed(u: Dictionary) -> void:
	# tickets for flights that are not any more: the owner has paid nothing for them
	for t: Dictionary in Air.tickets():
		if String(t["al"]) == "MY" and String(t["state"]) in ["paid", "checked"] and int(t["key"].get_slice(":", 1)) / 20 == 50 + int(u["id"]):
			t["state"] = "refunded"
	rev += 1

## the flights of a day of all own aeroplanes, in the form of Air.legs()
static func legs() -> Array:
	var out := []
	if not founded():
		return out
	for u: Dictionary in fleet():
		var i := 0
		for l: Dictionary in u["legs"]:
			var n: int = (u["legs"] as Array).size()
			out.append({"ac": 1000 + int(u["id"]), "leg": i, "al": "MY", "type": u["t"], "from": l["from"], "to": l["to"], "dep": float(l["dep"]), "dur": float(l["dur"]), "turn": float(l["turn"]), "g0": int(l["g0"]),
				"g1": int(u["legs"][(i + 1) % n]["g0"]), "no": "%s %d%d%d" % [al()["code"], Air.PORTS.find(l["from"]) + 1, int(u["id"]) % 100, i + 1], "ix": 1000 + int(u["id"]) * 20 + i, "own": int(u["id"]), "since": float(u["from"])})
			i += 1
	return out

# ------------------------------------------------------------------ how many fly
static var _seen := {}
static var _seen_key := ""

## [seats of the others on a line in a day, own seats, travellers who would fly with whom they like]
static func market(a: String, b: String) -> Array:
	Air.legs()
	var key := "%d:%d:%d" % [Game.day, rev, Air.stamp]
	if key != _seen_key:
		_seen.clear()
		_seen_key = key
	var k := a + "|" + b if a < b else b + "|" + a
	if not _seen.has(k):
		var other := 0.0
		var own := 0.0
		for l: Dictionary in Air.legs():
			if String(l["from"]) == a and String(l["to"]) == b or String(l["from"]) == b and String(l["to"]) == a:
				var n := float(Air.seat_list(l["type"]).size())
				if l.has("own"):
					own += n
				else:
					other += n
		var f := {"to": b, "from": a, "day": Game.day}
		var want := other * 1.24 * Air.season_k(f) * (1.06 if CityLife.weekend(Game.day) else 1.0)
		# who has hotels and parks there brings his guests along
		want += guests(a) + guests(b)
		_seen[k] = [other, own, want]
	return _seen[k]

## travellers a day who come because of the player's enterprises at an airport's land
static func guests(p: String) -> float:
	var n := 0.0
	for id: String in Firm.owned():
		var kd := String(Firm.rec(id)["kind"])
		if kd in ["hotel", "park", "aqua", "museum", "beach", "villas", "spa"] and _by_airport(Firm.isle(id)) == p:
			n += 22.0
	return minf(n, 160.0)

## the airport from which guests go on to a private island ("" = the city itself)
static func _by_airport(isle: String) -> String:
	if isle == "":
		return ""
	var c: Vector2 = Isles.by_id(isle)["c"]
	var best := ""
	for q: String in Air.PORTS:
		if (Air.AT[q] as Vector2).distance_to(c) < (Air.AT[best] as Vector2).distance_to(c):
			best = q
	return best

## how much they like the player's airline: 1 = as the others
static func liking(k := -1.0) -> float:
	var a := al()
	var f := float(a["k"]) if k < 0.0 else k
	return pow(clampf(float(a["rep"]), 5.0, 100.0) / 50.0, 0.7) * pow(f, -1.55) * (1.0 + 0.05 * int(a["svc"])) * (1.18 if int(a["ads"]) > 0 else 1.0)

## the share of the seats that is sold on a line
static func load_of(a: String, b: String, k := -1.0, more := 0.0) -> float:
	var m := market(a, b)
	var own := float(m[1]) + more
	if own < 1.0:
		return 0.0
	var w := own * liking(k)
	return clampf(float(m[2]) * w / (w + float(m[0])) / own, 0.04, 0.97)

## the same for one flight: mornings and evenings are fuller than the night
static func load_leg(l: Dictionary) -> float:
	var h := float(l["dep"])
	var t := 0.98 + 0.1 * sin((h - 6.0) / 24.0 * TAU)
	return clampf(load_of(l["from"], l["to"]) * t, 0.03, 0.99)

static func classes(t: String) -> Dictionary:
	if not _cls.has(t):
		_cls[t] = {"eco": Air.seats_of(t, "eco"), "biz": Air.seats_of(t, "biz"), "first": Air.seats_of(t, "first")}
	return _cls[t]
static var _cls := {}

## what a flight brings and costs with a share `ld` of its seats sold: [passengers, takings, costs]
static func flight_sum(t: String, a: String, b: String, ld: float, k: float, how: String) -> Array:
	var c := classes(t)
	var d := Air.km(a, b)
	var pax := 0.0
	var got := 0.0
	var all := 0
	for cl: String in c:
		var n := float(c[cl]) * clampf(ld * {"eco": 1.0, "biz": 0.94, "first": 0.82}[cl], 0.0, 1.0)
		pax += n
		all += int(c[cl])
		got += n * (48.0 + d * 13.0) * float(Air.CLASS_K[cl]) * k * 0.93
	var burn: float = all * (12.0 + d * 2.5) * float({"new": 0.86, "used": 1.12, "lease": 1.0}[how]) * (1.18 if t in ["b747", "a380"] else 1.0)
	var costs := burn + all * 19.0 + pax * (11.0 + float(SERVICE[int(al().get("svc", 1))][1]))
	return [pax, got, costs]

## people who fly and repair one aeroplane, a day
static func crew(u: Dictionary) -> int:
	return int(1500 + Air.seat_list(u["t"]).size() * 17.0)

## what an aeroplane should earn a day on a line (nothing assigned: on that one)
static func guess(u: Dictionary, a: String, b: String, k := -1.0) -> int:
	var here: bool = (u["line"] as Array) == [a, b]
	var n: int = (u["legs"] as Array).size() if here else Air.turns(a, b)
	var more := 0.0 if here else float(Air.seat_list(u["t"]).size() * n)
	var kk := float(al()["k"]) if k < 0.0 else k
	var s := flight_sum(u["t"], a, b, load_of(a, b, kk, more), kk, u["how"])
	return int((float(s[1]) - float(s[2])) * n) - crew(u) - (lease(u["t"]) if String(u["how"]) == "lease" else 0) - int(wear(u) * n * float(Air.TYPES[u["t"]]["price"]) * USED * 0.0013)

static func estimate() -> int:
	if not founded():
		return 0
	var s := -OFFICE
	for u: Dictionary in fleet():
		s += guess(u, u["line"][0], u["line"][1]) if not (u["line"] as Array).is_empty() else -crew(u) - (lease(u["t"]) if String(u["how"]) == "lease" else 0)
	return s

const AD := 18000
static func advertise() -> String:
	if int(al()["ads"]) >= 9:
		return "Реклама уже оплачена на %d дней вперёд." % int(al()["ads"])
	if not Game.spend(AD, "Реклама авиакомпании"):
		return "Нужно $%s." % Life.fmt(AD)
	al()["ads"] = int(al()["ads"]) + 3
	return ""

# ------------------------------------------------------------------ hours and days
## does this flight fall out? (no money for repairs: worn-out aeroplanes stay on the ground)
static func cancelled(u: Dictionary) -> bool:
	return float(u["cond"]) < 22.0

static func tick(h: float) -> void:
	if not Game.life.has("sky"):
		return
	_jet_tick(h)
	if not founded():
		return
	var n := Air.now()
	var a := al()
	var d: Dictionary = a["day"]
	for l: Dictionary in legs():
		for day in [Game.day - 1, Game.day]:
			var t0: float = day * 24.0 + float(l["dep"])
			if t0 <= n - h or t0 > n or t0 < float(l["since"]):
				continue
			var u := unit(int(l["own"]))
			if cancelled(u):
				d["off"] = int(d["off"]) + 1
				a["rep"] = maxf(float(a["rep"]) - 0.7, 5.0)
				continue
			var s := flight_sum(u["t"], l["from"], l["to"], clampf(load_leg(l) * randf_range(0.92, 1.08), 0.02, 1.0), float(a["k"]), u["how"])
			d["n"] = int(d["n"]) + 1
			d["pax"] = float(d["pax"]) + float(s[0])
			d["seats"] = float(d["seats"]) + Air.seat_list(u["t"]).size()
			d["rev"] = float(d["rev"]) + float(s[1])
			d["cost"] = float(d["cost"]) + float(s[2])
			u["cond"] = maxf(float(u["cond"]) - wear(u), 0.0)
			u["hrs"] = float(u["hrs"]) + float(l["dur"])
			u["pax"] = int(u["pax"]) + int(s[0])
			u["sum"] = int(u["sum"]) + int(float(s[1]) - float(s[2]))
			a["pax"] = int(a["pax"]) + int(s[0])
	var goal := 44.0 + float(SERVICE[int(a["svc"])][2]) - 34.0 * (float(a["k"]) - 1.0) + (6.0 if hangar() > 0 else 0.0) + minf(fleet().size() * 1.2, 10.0)
	for u2: Dictionary in fleet():
		if float(u2["cond"]) < 45.0:
			goal -= 6.0
	a["rep"] = clampf(move_toward(float(a["rep"]), goal, h * 0.35), 5.0, 100.0)

static func daily() -> void:
	if not Game.life.has("sky"):
		return
	for j: Dictionary in jets():
		_jet_day(j)
	if not founded():
		return
	var a := al()
	if bool(a["auto"]):
		for u: Dictionary in fleet():
			if float(u["cond"]) < 62.0:
				fix(int(u["id"]), false)
	var d: Dictionary = a["day"]
	var wages := OFFICE
	for u2: Dictionary in fleet():
		wages += crew(u2)
	var rent := 0
	for u3: Dictionary in fleet():
		if String(u3["how"]) == "lease":
			rent += lease(u3["t"])
	var rev_ := int(float(d["rev"]))
	var tax := int(maxi(rev_ - int(float(d["cost"])) - wages - rent, 0) * Firm.TAX)
	var p := rev_ - int(float(d["cost"])) - wages - rent - int(float(d["fix"])) - tax
	(a["log"] as Array).push_front({"d": Game.day - 1, "n": int(d["n"]), "off": int(d["off"]), "pax": int(float(d["pax"])), "load": float(d["pax"]) / maxf(float(d["seats"]), 1.0), "rev": rev_, "cost": int(float(d["cost"])), "wage": wages, "rent": rent, "fix": int(float(d["fix"])), "tax": tax, "profit": p})
	if (a["log"] as Array).size() > 7:
		(a["log"] as Array).resize(7)
	a["total"] = int(a["total"]) + p
	a["ads"] = maxi(int(a["ads"]) - 1, 0)
	a["day"] = _zero()
	if fleet().is_empty() and p > -OFFICE - 1 and Game.day - int(a["since"]) < 2:
		return
	if p > 0:
		Bank.credit(p, "Прибыль: " + String(a["name"]))
		Progress.count("biz_profit", p)
		Progress.add_xp(20 + mini(p / 400, 120), "biz")
	elif p < 0 and Game.charge(-p, "Убыток: " + String(a["name"])) > 0:
		a["rep"] = maxf(5.0, float(a["rep"]) - 8.0)
	PhoneData.message("biz", "Авиакомпания «%s»: рейсов %d, пассажиров %s, итог дня %s$%s.%s" % [a["name"], int(d["n"]), Life.fmt(int(float(d["pax"]))), "+" if p >= 0 else "−", Life.fmt(absi(p)),
		" Отменено рейсов: %d, самолётам нужен ремонт." % int(d["off"]) if int(d["off"]) > 0 else ""])

## for the books of the empire: [what, how many, people, profit of the last day]
static func book() -> Array:
	var out := []
	if founded():
		var heads := 14
		for u: Dictionary in fleet():
			heads += 10 + Air.seat_list(u["t"]).size() / 12
		out.append(["Авиакомпания", fleet().size(), heads, int((al()["log"][0] as Dictionary)["profit"]) if not (al()["log"] as Array).is_empty() else 0])
	if not jets().is_empty():
		var s := 0
		for j: Dictionary in jets():
			s += int(j.get("last", 0))
		out.append(["Частные самолёты", jets().size(), jets().size() * 3, s])
	return out

static func worth() -> int:
	if not Game.life.has("sky"):
		return 0
	var t := START / 2 if founded() else 0
	for u: Dictionary in fleet():
		t += resale(u)
	for j: Dictionary in jets():
		t += jet_resale(j)
	return t + (HANGAR / 2 if hangar() > 0 else 0)

# ------------------------------------------------------------------ private jets
const TRIMS := {"cream": "Сливочная кожа и орех", "night": "Чёрная кожа и карбон", "ocean": "Синий бархат и клён", "ruby": "Бордо и золото"}
const JET_NAMES := ["Мечта", "Чайка", "Комета", "Аврора", "Стриж", "Полярная Звезда"]

const MAX_JETS := 6
const STANDS := 7

static func jets() -> Array:
	return st()["jets"] if Game.life.has("sky") else []

static func jet(id: int) -> Dictionary:
	for j: Dictionary in jets():
		if int(j["id"]) == id:
			return j
	return {}

static func jet_price(t: String, how: String) -> int:
	return int(Air.TYPES[t]["price"]) if how == "new" else int(snappedf(float(Air.TYPES[t]["price"]) * 0.24, 10000.0))

## pilots, parking, insurance: a day
static func jet_keep(j: Dictionary) -> int:
	return int(float(Air.TYPES[j["t"]]["price"]) * 0.00004) + 900 - (400 if hangar() > 0 else 0)

static func fuel(t: String, a: String, b: String) -> int:
	return int((160.0 + Air.km(a, b) * 42.0) * float(Air.TYPES[t]["burn"]))

static func buy_jet(t: String, how: String, at := "") -> String:
	if jets().size() >= MAX_JETS or free_stand(at) < 0:
		return "Шесть самолётов — больше стоянок нет."
	var c := jet_price(t, how)
	if not Game.spend(c, "Самолёт " + String(Air.TYPES[t]["name"])):
		return "Нужно $%s." % Life.fmt(c)
	var used := jets().map(func(q: Dictionary) -> String: return q["name"])
	var nm: String = JET_NAMES.filter(func(q: String) -> bool: return not used.has(q))[0]
	jets().append({"id": _id(), "g": free_stand(at), "seq": next_seq(), "t": t, "how": how, "paid": c, "name": nm, "at": at, "body": "f2f2f4", "tail": "14284f", "line": "f9c22e", "mark": "star", "trim": "cream", "cond": 100.0 if how == "new" else 72.0, "hrs": 0.0, "n": 0, "rent": false, "till": 0.0, "last": 0, "day": Game.day})
	paint()
	PhoneData.message("air", "Ваш %s «%s» стоит у VIP-терминала (%s). Экипаж ждёт вас." % [Air.TYPES[t]["name"], Lang.t(nm), Lang.t(Air.PORT_NAME[at])])
	return ""

static func jet_resale(j: Dictionary) -> int:
	return int(float(j["paid"]) * (0.5 + 0.35 * float(j["cond"]) / 100.0))

static func sell_jet(id: int) -> String:
	var j := jet(id)
	if j.is_empty():
		return "Этого самолёта больше нет."
	if flying(id):
		return "Самолёт сейчас в полёте."
	jets().erase(j)
	Game.add_money(jet_resale(j), "Продажа самолёта: " + String(Air.TYPES[j["t"]]["name"]))
	_repaint("J%d" % id)
	return ""

static func jet_look(id: int, key: String, v: Variant) -> void:
	jet(id)[key] = v
	_repaint("J%d" % id)

static func jet_fix_cost(j: Dictionary) -> int:
	return int((100.0 - float(j["cond"])) * float(Air.TYPES[j["t"]]["price"]) * 0.000035 * (0.5 if hangar() > 0 else 1.0))

static func jet_fix(id: int) -> String:
	var j := jet(id)
	var c := jet_fix_cost(j)
	if c <= 0:
		return "Самолёт в полном порядке."
	if not Game.spend(c, "Обслуживание: " + String(Air.TYPES[j["t"]]["name"])):
		return "Нужно $%s." % Life.fmt(c)
	j["cond"] = 100.0
	return ""

## let out to others it flies from nine to six and is not on its stand
static func jet_here(j: Dictionary) -> bool:
	return not (bool(j["rent"]) and Game.time_hours >= 9.0 and Game.time_hours < 18.0) and Air.now() >= float(j.get("ready", 0.0))

static func jet_income(j: Dictionary) -> int:
	return int(float(Air.TYPES[j["t"]]["price"]) * 0.00021 * (0.55 + 0.45 * float(j["cond"]) / 100.0) * (1.15 if founded() and float(al()["rep"]) > 60.0 else 1.0)) + 2100

static func _jet_tick(h: float) -> void:
	for j: Dictionary in jets():
		if bool(j["rent"]) and Game.time_hours >= 9.0 and Game.time_hours < 18.0:
			if float(j["cond"]) < 25.0:
				j["rent"] = false
				PhoneData.message("air", "«%s» больше не возит клиентов: самолёту нужно обслуживание." % Lang.t(String(j["name"])))
				continue
			j["till"] = float(j["till"]) + jet_income(j) * h / 9.0
			j["cond"] = maxf(float(j["cond"]) - 0.09 * h, 0.0)
			j["hrs"] = float(j["hrs"]) + h * 0.5

static func _jet_day(j: Dictionary) -> void:
	var p := int(float(j["till"])) - jet_keep(j)
	j["till"] = 0.0
	j["last"] = p
	if p > 0:
		Bank.credit(p, "Аренда самолёта «%s»" % Lang.t(String(j["name"])))
	elif p < 0:
		Game.charge(-p, "Экипаж и стоянка: «%s»" % Lang.t(String(j["name"])))

## another airport: the crew brings it there alone
static func call_jet(id: int, to: String) -> String:
	var j := jet(id)
	if String(j["at"]) == to:
		return "Самолёт уже там."
	if flying(id):
		return "Самолёт сейчас в полёте."
	var g := free_stand(to, id)
	if g < 0:
		return "Все стоянки там заняты."
	var c := fuel(j["t"], j["at"], to)
	if not Game.spend(c, "Перегон самолёта"):
		return "Нужно $%s." % Life.fmt(c)
	j["ready"] = Air.now() + Air.block(j["at"], to) * 0.6
	j["at"] = to
	j["g"] = g
	j["cond"] = maxf(float(j["cond"]) - 0.4, 0.0)
	return ""

## the player is in this one just now
static func flying(id: int) -> bool:
	var w := GameWorld.instance
	return w != null and w.air != null and w.air.flight != null and "jet_id" in w.air.flight and int(w.air.flight.get("jet_id")) == id

static func next_seq() -> int:
	var n := int(st().get("seq", 0)) + 1
	st()["seq"] = n
	return n

## a free stand by the VIP terminal: 100 before its door, then the two of one's own hangar, then the others (-1: all taken)
static func free_stand(to: String, but := -1) -> int:
	var used := {}
	for j: Dictionary in jets():
		if String(j["at"]) == to and int(j["id"]) != but:
			used[int(j.get("g", 100))] = true
	var w := GameWorld.instance
	if w != null and w.air != null and w.air.sky != null:
		var h: Dictionary = w.air.sky.hired
		if not h.is_empty() and String(h["at"]) == to:
			used[int(h["g"])] = true
	for i in STANDS:
		if not used.has(100 + i):
			return 100 + i
	return -1

## a hired one with its crew: dollars for the way
static func hire_price(t: String, a: String, b: String) -> int:
	return int(snappedf(fuel(t, a, b) * 1.7 + float(Air.TYPES[t]["price"]) * 0.00011 + 2400.0, 50.0))

## no private flights in the middle of a mission or with the police behind one
static func may_fly(w: GameWorld) -> bool:
	return Game.wanted == 0 and w.missions.active == null and not w.life.fun.busy() and not w.activities._race_running and w.race.ev == null
