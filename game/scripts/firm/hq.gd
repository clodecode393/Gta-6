class_name Hq
extends RefCounted
## The control centre of the whole empire: every company with its profit and its state, where the money comes from and goes to,
## what the empire consists of, what needs attention, the days in a chart; a general director who looks after it; rival
## companies that grow, open new places and can be bought. Saved in Game.life["hq"].

const DIRECTOR := 9000          # a day
const RIVAL_RATE := 0.0055      # what a bought company brings a day of its value
const DUTIES := {
	"staff": ["Нанимать людей", "Инженеры, продавцы и персонал всегда на месте"], "fix": ["Чинить сломанное", "Линии завода и техника не стоят"], "sell": ["Продавать товар", "Со склада завода, когда цена хорошая"],
	"shows": ["Устраивать события", "Выставки, концерты и соревнования"], "price": ["Следить за ценами", "Билеты и номера по честной цене"]}
const DORDER := ["staff", "fix", "sell", "shows", "price"]

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("hq"):
		Game.life["hq"] = {}
	var s: Dictionary = Game.life["hq"]
	for k: Array in [["days", []], ["boss", false], ["duty", {"staff": true, "fix": true, "sell": true, "shows": false, "price": false}], ["did", []], ["bought", {}], ["news", []]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

# ------------------------------------------------------------------ all the companies in one list
static func _last(l: Variant) -> Dictionary:
	return l[0] if l is Array and not (l as Array).is_empty() and l[0] is Dictionary else (l if l is Dictionary else {})

## [{name, group, n, staff, profit, now, page, worth, rev}…]
static func companies() -> Array:
	var out := []
	var put := func(book: Array, group: String, page: String, worth: int, now: int, last: Dictionary) -> void:
		for q: Array in book:
			out.append({"name": q[0], "group": group, "n": int(q[1]), "staff": int(q[2]), "profit": int(q[3]), "now": now, "page": page, "worth": worth if q == book[0] else 0, "last": last})
	put.call(Wings.book(), "move", "sky", Wings.worth(), Wings.estimate() if Wings.founded() else 0, _last(Wings.al()["log"]) if Wings.founded() else {})
	put.call(Rotor.book(), "move", "heli", Rotor.worth(), Rotor.estimate() if Rotor.founded() else 0, _last(Rotor.st()["log"]) if Rotor.founded() else {})
	put.call(Fleet.book(), "move", "sea", Fleet.worth(), Fleet.estimate() if Fleet.founded() else 0, _last(Fleet.co()["log"]) if Fleet.founded() else {})
	put.call(Rail.book(), "move", "rail", Rail.worth(), Rail.estimate() if Rail.founded() else 0, _last(Rail.co()["log"]) if Rail.founded() else {})
	put.call(Transit.book(), "move", "streets", Transit.worth(), Transit.estimate() if Transit.founded() else 0, _last(Transit.co()["log"]) if Transit.founded() else {})
	put.call(Haul.book(), "move", "cargo", Haul.worth(), int(_last(Haul.co()["log"]).get("profit", 0)) if Haul.founded() else 0, _last(Haul.co()["log"]) if Haul.founded() else {})
	put.call(Rescue.book(), "city", "rescue", Rescue.worth(), int(_last(Rescue.co()["log"]).get("profit", 0)) if Rescue.founded() else 0, _last(Rescue.co()["log"]) if Rescue.founded() else {})
	put.call(OwnCity.book(), "city", "city", OwnCity.worth(), int(OwnCity.now()["net"]) if OwnCity.has() else 0, _last(OwnCity.st()["log"]) if OwnCity.has() else {})
	put.call(UnderCity.book(), "city", "under", UnderCity.worth(), int(UnderCity.rent() + UnderCity.toll()) - UnderCity.upkeep() if UnderCity.has() else 0, _last(UnderCity.st()["last"]) if UnderCity.has() else {})
	put.call(Ski.book(), "rest", "ski", Ski.worth(), Ski.net() if Ski.has() else 0, _last(Ski.st()["last"]) if Ski.has() else {})
	put.call(Resort.book(), "rest", "resort", Resort.worth(), Resort.net() if Resort.has() else 0, _last(Resort.st()["last"]) if Resort.has() else {})
	put.call(NatPark.book(), "rest", "natpark", NatPark.worth(), NatPark.net() if NatPark.has() else 0, _last(NatPark.st()["last"]) if NatPark.has() else {})
	put.call(Expo.book(), "rest", "expo", Expo.worth(), int(_last(Expo.st()["last"]).get("profit", 0)) if Expo.has() else 0, _last(Expo.st()["last"]) if Expo.has() else {})
	put.call(Cosmos.book(), "make", "space", Cosmos.worth(), int(Cosmos.income()) - Cosmos.upkeep() if Cosmos.has() else 0, _last(Cosmos.co().get("last", {})) if Cosmos.has() else {})
	put.call(Corp.book(), "trade", "corp", Corp.worth(), Corp.net(), _last(Corp.st()["last"]) if Corp.has() else {})
	put.call(Energo.book(), "make", "energo", Energo.worth(), Energo.net(), _last(Energo.st()["last"]) if Energo.has() else {})
	put.call(Robo.book(), "make", "robo", Robo.worth(), Robo.net() if Robo.has() else 0, _last(Robo.st()["last"]) if Robo.has() else {})
	put.call(Atelier.book(), "make", "atelier", Atelier.total_worth(), Atelier.net() if Atelier.has() else 0, _last(Atelier.st()["last"]) if Atelier.has() else {})
	for id: String in Firm.owned():
		var b := Firm.rec(id)
		var l := _last(b["log"])
		out.append({"name": "%s «%s»" % [Lang.t(String(Firm.KINDS[b["kind"]]["name"])), b["name"]], "group": "make" if String(b["kind"]) in ["film", "tech", "fashion", "lab", "power"] else ("move" if String(b["kind"]) in ["pad", "strip", "depot"] else "rest"), "n": 1, "staff": Firm.staff_n(b), "profit": int(l.get("profit", 0)), "now": Firm.estimate(id), "page": "site_" + id, "worth": 0, "last": l})
	for i: String in Land.of_kind("dealer"):
		var b2 := Dealers.st(i)
		var l2 := _last(b2["log"])
		out.append({"name": "%s «%s»" % [Lang.t("Автосалон"), b2.get("name", "")], "group": "trade", "n": 1, "staff": (b2["staff"] as Array).size(), "profit": int(l2.get("profit", 0)), "now": int(l2.get("profit", 0)), "page": "empire", "worth": 0, "last": l2})
	for i2: String in Land.of_kind("factory"):
		var b3 := Factory.st(i2)
		var l3 := _last(b3["log"])
		out.append({"name": "%s «%s»" % [Lang.t("Автозавод"), b3.get("name", "")], "group": "make", "n": 1, "staff": Firm._heads(b3), "profit": int(l3.get("profit", 0)), "now": Factory.estimate(i2), "page": "empire", "worth": 0, "last": l3})
	for i3 in Business.owned():
		var l4 := _last(Business.st(String(i3))["log"])
		out.append({"name": Business.title(String(i3)), "group": "trade", "n": 1, "staff": Business.staff_count(String(i3)), "profit": int(l4.get("profit", 0)), "now": int(l4.get("profit", 0)), "page": "biz", "worth": 0, "last": l4})
	for nm: String in st()["bought"]:
		out.append({"name": "«%s»" % nm, "group": "trade", "n": 1, "staff": int(float(st()["bought"][nm]["v"]) * 1.5), "profit": int(st()["bought"][nm].get("last", 0)), "now": int(float(st()["bought"][nm]["v"]) * 1e6 * RIVAL_RATE), "page": "", "worth": int(float(st()["bought"][nm]["v"]) * 1e6), "last": {}})
	return out

const GROUPS := {"move": ["Транспорт", "47a6ff"], "make": ["Производство и наука", "ff9f43"], "rest": ["Отдых и туризм", "2ecc9a"], "trade": ["Торговля", "f7d154"], "city": ["Города и службы", "b388ff"]}
const GORDER := ["move", "make", "rest", "trade", "city"]

# ------------------------------------------------------------------ what it consists of, where the money comes from
static func parts() -> Array:
	var cars := 0
	for v: Dictionary in Game.owned_vehicles:
		cars += int(VehicleCatalog.spec(String(v["model"]))["price"]) * 7 / 10
	var homes := Manor.worth()
	for p in Game.owned_properties:
		homes += int(PropertyCatalog.info(String(p)).get("price", 0))
	for i: String in PrivateIsles.st():
		homes += int(PrivateIsles.st()[i].get("paid", 0))
	var land := Land.total_value()
	var fleet := Wings.worth() + Rotor.worth() + Fleet.worth() + Rail.worth() + Transit.worth() + Haul.worth()
	var all := Firm.worth()
	var out := [["Деньги и счета", Game.funds()], ["Дома, квартиры, острова", homes], ["Земля и здания предприятий", land], ["Личный транспорт", cars], ["Самолёты, корабли, поезда", fleet]]
	var s := 0
	for q: Array in out:
		s += int(q[1])
	out.append(["Остальные компании", maxi(all - s, 0)])
	return out

## yesterday's takings by source and what was spent
static func flows() -> Dictionary:
	var o := {"tickets": 0, "sales": 0, "rent": 0, "other": 0, "costs": 0, "wages": 0}
	for c: Dictionary in companies():
		var l: Dictionary = c["last"]
		var got := 0
		match String(c["page"]):
			"sky", "heli", "sea", "rail": o["tickets"] += int(l.get("rev", 0)); got = int(l.get("rev", 0))
			"streets":
				got = int(l.get("rev", 0)) + int(l.get("robo", 0)) + int(l.get("plug", 0))
				o["tickets"] += got
			"ski":
				got = int(l.get("tickets", 0)) + int(l.get("houses", 0)) + int(l.get("cup", 0))
				o["tickets"] += int(l.get("tickets", 0)) + int(l.get("cup", 0))
				o["sales"] += int(l.get("houses", 0))
			"natpark":
				got = int(l.get("tickets", 0)) + int(l.get("more", 0))
				o["tickets"] += int(l.get("tickets", 0))
				o["sales"] += int(l.get("more", 0))
			"resort":
				got = int(l.get("rooms", 0)) + int(l.get("fun", 0)) + int(l.get("show", 0))
				o["rent"] += int(l.get("rooms", 0))
				o["sales"] += int(l.get("fun", 0))
				o["tickets"] += int(l.get("show", 0))
			"expo":
				got = int(l.get("rev", 0))
				o["tickets"] += got
			"under":
				got = int(l.get("rent", 0)) + int(l.get("toll", 0))
				o["rent"] += got
			"city":
				got = int(l.get("in", 0))
				o["rent"] += got
			"robo", "cargo":
				got = int(l.get("rev", 0)) + int(l.get("air", 0))
				o["sales"] += got
			"atelier":
				got = maxi(int(l.get("profit", 0)), 0)
				o["sales"] += got
			_:
				got = int(l.get("rev", maxi(int(c["profit"]), 0)))
				o["sales" if String(c["group"]) in ["trade", "make"] else "other"] += got
		o["wages"] += int(l.get("wage", 0))
		o["costs"] += maxi(got - int(c["profit"]), 0)
	return o

## for the chart: [[day, profit, worth in millions]…], the oldest first
static func days() -> Array:
	return st()["days"]

# ------------------------------------------------------------------ what needs attention
## [[text, page, how bad 1…3]…]
static func alerts() -> Array:
	var out := []
	if Robo.has():
		for i in Robo.lines().size():
			if float(Robo.lines()[i]["down"]) > 0.0:
				out.append([Lang.t("Завод роботов: линия %d сломана") % (i + 1), "robo", 2])
		if int(Robo.st()["men"]) < Robo.lines().size():
			out.append([Lang.t("Завод роботов: не хватает инженеров"), "robo", 2])
		if Robo.pallets() > Robo.room() * 0.95:
			out.append([Lang.t("Завод роботов: склад полон, линии стоят"), "robo", 3])
		for o: Dictionary in Robo.st()["orders"]:
			if int(o["till"]) <= Game.day:
				out.append([Lang.t("Завод роботов: сегодня последний день заказа «%s»") % String(o["who"]), "robo", 2])
	if Ski.has() and Ski.net() < 0:
		out.append([Lang.t("Горнолыжный курорт работает в убыток"), "ski", 2])
	if Resort.has() and Resort.net() < 0:
		out.append([Lang.t("Курорт работает в убыток"), "resort", 2])
	if NatPark.has() and float(NatPark.st()["calm"]) < 45.0:
		out.append([Lang.t("Парк: звери прячутся, нужны лесники"), "natpark", 1])
	if Energo.has():
		for z: String in Energo.st()["lines"]:
			if Energo.down(z) > 0.0:
				out.append([Lang.t("Авария на подстанции: %s без света") % Lang.t(String(Energo.LINES[z][0])), "energo", 3])
		if float(Energo.st()["fed"]) < 0.8:
			out.append([Lang.t("Энергокомпании не хватает мощности"), "energo", 2])
		if int(Energo.st()["men"]) < Energo.need_men():
			out.append([Lang.t("Энергокомпания: мало инженеров"), "energo", 1])
	if Expo.has() and not Expo.running():
		out.append([Lang.t("Выставочный центр пустует"), "expo", 1])
	if Resort.has() and Resort.can_show() == "":
		out.append([Lang.t("На курорте можно устроить концерт"), "resort", 1])
	if Ski.has() and Ski.can_cup() == "":
		out.append([Lang.t("На горе можно провести соревнования"), "ski", 1])
	for id: String in Firm.owned():
		if Firm.estimate(id) < 0:
			out.append([Lang.t("«%s» работает в убыток") % String(Firm.rec(id)["name"]), "site_" + id, 2])
	if OwnCity.has() and int(OwnCity.now()["joy"]) < 40:
		out.append([Lang.t("Жители вашего города недовольны"), "city", 2])
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) > int(b[2]))
	return out

# ------------------------------------------------------------------ the general director
static func hire_boss(on: bool) -> void:
	st()["boss"] = on
	rev += 1

static func set_duty(k: String, on: bool) -> void:
	st()["duty"][k] = on
	rev += 1

static func _note(t: String) -> void:
	(st()["did"] as Array).push_front("%s %d. %s" % [Lang.t("День"), Game.day, t])
	if (st()["did"] as Array).size() > 12:
		(st()["did"] as Array).resize(12)

## what the director (or the button «Навести порядок») does; returns how many things were put right
static func tidy(duty: Dictionary) -> int:
	var n := 0
	if bool(duty.get("staff", false)):
		if Robo.has() and int(Robo.st()["men"]) < Robo.lines().size():
			Robo.hire(Robo.lines().size() - int(Robo.st()["men"]))
			_note(Lang.t("Инженеры на заводе роботов наняты."))
			n += 1
		if Expo.has() and int(Expo.st()["men"]) < 4 + int(Expo.st()["lv"]) * 4:
			Expo.hire(4 + int(Expo.st()["lv"]) * 4 - int(Expo.st()["men"]))
			_note(Lang.t("Продавцы выставочного центра наняты."))
			n += 1
		if Energo.has() and int(Energo.st()["men"]) < Energo.need_men():
			Energo.hire(Energo.need_men() - int(Energo.st()["men"]))
			_note(Lang.t("Инженеры энергокомпании наняты."))
			n += 1
		for id: String in Firm.owned():
			var b := Firm.rec(id)
			if JSON.stringify(b["staff"]) != JSON.stringify(Firm.need(b)) and Firm.staff_n(b) < _sum(Firm.need(b)):
				b["staff"] = Firm.need(b)
				_note(Lang.t("Персонал набран: «%s».") % String(b["name"]))
				n += 1
	if bool(duty.get("fix", false)) and Robo.has():
		for l: Dictionary in Robo.lines():
			if float(l["down"]) > 0.0 and Game.spend(2500, "Срочный ремонт линии"):
				l["down"] = 0.0
				Robo.rev += 1
				n += 1
		if n > 0:
			_note(Lang.t("Сломанные линии починены."))
	if bool(duty.get("sell", false)) and Robo.has():
		var got := 0
		for k: String in Robo.ORDER:
			var free := Robo.count(k) - Robo._promised(k)
			if free > 0 and (Robo.index(k) >= 1.05 or Robo.pallets() > Robo.room() * 0.8):
				got += int(Robo.price(k) * free)
				Robo.sell(k, free)
		if got > 0:
			_note(Lang.t("Товар завода продан за $%s.") % Life.fmt(got))
			n += 1
	if bool(duty.get("shows", false)):
		if Resort.has() and Resort.can_show() == "":
			if Resort.hold_show(Resort.lv("stage") - 1) == "":
				_note(Lang.t("На курорте прошёл концерт."))
				n += 1
		if Ski.has() and Ski.can_cup() == "":
			if Ski.hold_cup() == "":
				_note(Lang.t("На горе прошли соревнования."))
				n += 1
		if Expo.has() and not Expo.running():
			for ev: String in ["auto", "tech", "sea", "air", "forum"]:
				if Expo.why_not(ev) == "" and Expo.hold(ev, 1, int(Expo.EVENTS[ev][5])) == "":
					_note(Lang.t("Открыта выставка: %s.") % Lang.t(String(Expo.EVENTS[ev][0])))
					n += 1
					break
	if bool(duty.get("price", false)):
		n += _best(Ski.has(), func(v: int) -> void: Ski.set_fee(v), func() -> int: return Ski.net(), int(Ski.st()["fee"]) if Ski.has() else 0, range(10, 151, 5), "Горнолыжный курорт")
		n += _best(Resort.has(), func(v: int) -> void: Resort.set_room(v), func() -> int: return Resort.net(), int(Resort.st()["room"]) if Resort.has() else 0, range(30, 401, 10), "Курорт")
		n += _best(NatPark.has(), func(v: int) -> void: NatPark.set_fee(v), func() -> int: return NatPark.net(), int(NatPark.st()["fee"]) if NatPark.has() else 0, range(5, 121, 5), "Национальный парк")
	if n > 0:
		rev += 1
	return n

static func _sum(d: Dictionary) -> int:
	var s := 0
	for k in d:
		s += int(d[k])
	return s

static func _best(on: bool, put: Callable, net: Callable, was: int, tries: Array, what: String) -> int:
	if not on:
		return 0
	var top := int(net.call())
	var top0 := top
	var at := was
	for v: int in tries:
		put.call(v)
		if int(net.call()) > top:
			top = int(net.call())
			at = v
	put.call(at)
	if at != was and top > top0 + 500:
		_note(Lang.t("Новая цена: %s, $%d.") % [Lang.t(what), at])
		return 1
	return 0

# ------------------------------------------------------------------ rivals that can be bought
static func rival_price(nm: String) -> int:
	return int(float(Firm.rivals().get(nm, 0.0)) * 1.35 * (1.0 - Corp.boost("deal"))) * 1000000

static func buy_rival(nm: String) -> String:
	if not Firm.rivals().has(nm) or (st()["bought"] as Dictionary).has(nm):
		return "Эта компания уже ваша."
	var c := rival_price(nm)
	if not Game.spend(c, "Покупка компании «%s»" % nm):
		return "Нужно $%s." % Life.fmt(c)
	st()["bought"][nm] = {"v": float(Firm.rivals()[nm]), "day": Game.day, "last": 0}
	Progress.count("rivals_bought")
	Progress.add_xp(500, "biz")
	PhoneData.message("biz", "Компания «%s» теперь ваша. Её люди работают на вас, прибыль приходит каждый день." % nm)
	rev += 1
	return ""

static func is_bought(nm: String) -> bool:
	return Game.life.has("hq") and (st()["bought"] as Dictionary).has(nm)

static func worth() -> int:
	if not Game.life.has("hq"):
		return 0
	var s := 0
	for nm: String in st()["bought"]:
		s += int(float(st()["bought"][nm]["v"]) * 1e6)
	return s

const DEEDS := ["открыла новый филиал", "купила небольшую фирму", "наняла сто человек", "выиграла городской заказ", "построила новый офис"]

static func _rivals_day() -> void:
	var free := Firm.rivals().keys().filter(func(n: String) -> bool: return not is_bought(n))
	if free.is_empty() or randf() > 0.35:
		return
	var nm := String(free[randi() % free.size()])
	Firm.rivals()[nm] = float(Firm.rivals()[nm]) * randf_range(1.03, 1.09)
	(st()["news"] as Array).push_front({"d": Game.day, "n": nm, "k": randi() % DEEDS.size()})
	if (st()["news"] as Array).size() > 10:
		(st()["news"] as Array).resize(10)

static func busy() -> bool:
	return Firm.books().size() > 0 or not (st()["bought"] as Dictionary).is_empty()

static func daily() -> void:
	var s := st()
	_rivals_day()
	var got := 0
	for nm: String in s["bought"]:
		var b: Dictionary = s["bought"][nm]
		b["last"] = int(float(b["v"]) * 1e6 * RIVAL_RATE * randf_range(0.7, 1.3))
		b["v"] = float(b["v"]) * randf_range(0.996, 1.007)
		Firm.rivals()[nm] = float(b["v"])
		got += int(b["last"])
	if got > 0:
		Bank.credit(got, "Прибыль купленных компаний")
	if not busy():
		return
	if bool(s["boss"]):
		if Game.charge(DIRECTOR, "Генеральный директор") > 0:
			s["boss"] = false
			PhoneData.message("biz", "Генеральный директор ушёл: ему нечем было заплатить.")
		else:
			tidy(s["duty"])
	var p := got
	for q: Array in Firm.books():
		p += int(q[3])
	(s["days"] as Array).append([Game.day, p, int(Firm.worth() / 1000000)])
	if (s["days"] as Array).size() > 30:
		s["days"] = (s["days"] as Array).slice(-30)
	rev += 1
