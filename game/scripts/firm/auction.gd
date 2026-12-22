class_name Auction
extends RefCounted
## Car auctions of the city. Six lots a day (more in an own auction house): used, rare, tuned, forgotten in a barn. Bidders
## have their own purses and tempers. The player bids in the hall or by phone, puts up his own cars and, if the house
## is his, gets a share of every sale. AuctionSale is one lot under the hammer, step by step.

const FEE := 0.08            # the house takes this from the seller
const SHARE := 0.03          # what an own house has left of a stranger's sale, a day's work of the hall
const NOTES := [["стояла в сарае 20 лет", 0.55], ["одна из трёх в городе", 1.35], ["выиграла городскую гонку", 1.25], ["снималась в кино", 1.2], ["от первого владельца", 1.05], ["", 1.0], ["", 1.0], ["после реставрации", 1.12]]

static func st() -> Dictionary:
	var f := Firm.st()
	if not f.has("auc"):
		f["auc"] = {"day": -1, "lots": [], "hist": [], "n": 100}
	return f["auc"]

## own auction houses
static func houses() -> Array:
	return Firm.owned().filter(func(i: String) -> bool: return String(Firm.rec(i)["kind"]) == "auction")

static func has(p: String) -> bool:
	return houses().any(func(i: String) -> bool: return Firm.part(Firm.rec(i), p) > 0)

static func count() -> int:
	return 6 + (1 if not houses().is_empty() else 0) + (3 if has("yard") else 0) + (2 if has("hall") else 0)

static func lots() -> Array:
	var s := st()
	if int(s["day"]) != Game.day:
		_new_day(s)
	return s["lots"]

## every midnight: the sales of the day are over, also when nobody watched
static func midnight() -> void:
	var f := Firm.st()
	if f.has("auc") or not houses().is_empty():
		lots()

static func _new_day(s: Dictionary) -> void:
	# what nobody has looked at was sold without the player: his own cars, too
	for l: Dictionary in s["lots"]:
		if String(l["end"]) == "":
			AuctionSale.new(l).play_out()
	var mine: Array = (s["lots"] as Array).filter(func(l: Dictionary) -> bool: return int(l["own"]) >= 0 and String(l["end"]) in ["", "back"] and not Game.get_owned_vehicle(int(l["own"])).is_empty() and bool(l.get("again", false)))
	s["day"] = Game.day
	s["lots"] = []
	var r := RandomNumberGenerator.new()
	r.randomize()
	for l2: Dictionary in mine:
		l2["end"] = ""
		l2["again"] = false
		(s["lots"] as Array).append(l2)
	while (s["lots"] as Array).size() < count():
		(s["lots"] as Array).append(_lot(s, r, (s["lots"] as Array).size()))

static func _lot(s: Dictionary, r: RandomNumberGenerator, k: int) -> Dictionary:
	var rec := CarMarket._used(r, 60000 if k % 3 == 2 else (250000 if k % 3 == 1 else 5000000), "auction")
	if k % 3 == 0:
		# the pearls of the day: dear cars in a good state
		for t in 12:
			if CarMarket.list_price(String(rec["model"])) > 150000:
				break
			rec = CarMarket._used(r, 5000000, "auction")
		rec["km"] = snappedf(r.randf_range(500.0, 40000.0), 100.0)
		rec["health"] = r.randf_range(860.0, 1000.0)
		rec["real"] = rec["health"]
		rec["defect"] = ""
	var note: Array = NOTES[r.randi() % NOTES.size()]
	if String(note[0]).begins_with("стояла"):
		rec["health"] = r.randf_range(250.0, 420.0)
		rec["real"] = rec["health"]
	if has("expert"):
		rec["real"] = rec["health"]
		rec["checked"] = true
		rec["defect"] = ""
	rec["note"] = note[0]
	rec["worth"] = maxi(500, int(CarMarket.value(rec) * float(note[1])))
	rec["start"] = int(int(rec["worth"]) * r.randf_range(0.35, 0.55) / 100.0) * 100
	rec["own"] = -1
	rec["end"] = ""
	rec["sold"] = 0
	s["n"] = int(s["n"]) + 1
	rec["n"] = s["n"]
	return rec

static func next_lot() -> Dictionary:
	for l: Dictionary in lots():
		if String(l["end"]) == "":
			return l
	return {} if lots().is_empty() else lots()[0]

static func board_line(k: int) -> String:
	var l := next_lot()
	if l.is_empty() or String(l["end"]) != "":
		return "Торги завтра с 10:00" if k == 0 else ""
	return "Лот %d: %s" % [int(l["n"]), CarMarket.title(l)] if k == 0 else "Старт: $%s" % Life.fmt(int(l["start"]))

## the player puts up a car of his own; reserve: he does not let it go for less
static func offer(id: int, reserve: int) -> String:
	var rec := Game.get_owned_vehicle(id)
	if rec.is_empty():
		return "Этой машины у вас уже нет."
	if lots().any(func(l: Dictionary) -> bool: return int(l["own"]) == id and String(l["end"]) == ""):
		return "Эта машина уже в списке."
	if lots().size() >= count() + 4:
		return "Сегодня больше лотов не принимают."
	var s := st()
	s["n"] = int(s["n"]) + 1
	var w := CarMarket.value(rec)
	(s["lots"] as Array).append({"n": s["n"], "model": rec["model"], "color": String(rec.get("color", "ffffff")), "km": CarMarket.km_of(rec), "health": float(rec.get("health", 1000.0)), "real": float(rec.get("health", 1000.0)),
		"upgrades": (rec.get("upgrades", {}) as Dictionary).duplicate(), "year": int(rec.get("year", Game.day)), "note": "из коллекции владельца империи" if Firm.owned().size() >= 5 else "", "worth": maxi(500, int(w * (1.15 if Firm.owned().size() >= 5 else 1.0))),
		"start": maxi(reserve, 100), "own": id, "end": "", "sold": 0, "defect": "", "checked": true, "again": false})
	return ""

static func withdraw(l: Dictionary) -> void:
	if int(l["own"]) >= 0 and String(l["end"]) == "":
		(st()["lots"] as Array).erase(l)

## the hammer has fallen. Gives a line about what has happened.
static func settle(l: Dictionary, who: String, price: int) -> String:
	l["sold"] = price
	var nm := CarMarket.title(l)
	var out := ""
	if who == "":
		l["end"] = "back"
		out = "Лот %d: никто не дал нужной цены." % int(l["n"])
	elif who == "me":
		if not Game.spend(price, "Аукцион: " + nm):
			l["end"] = "back"
			return "Не хватает денег: лот снят."
		l["end"] = "me"
		var c := l.duplicate(true)
		c["price"] = price
		CarMarket.take(c)
		Progress.count("auc_won")
		Progress.add_xp(60, "trade")
		Progress.train("trade", 0.3)
		out = "Ваша! %s за $%s." % [nm, Life.fmt(price)]
	else:
		l["end"] = who
		if int(l["own"]) >= 0:
			var fee := 0 if not houses().is_empty() else int(price * FEE)
			var e := CarMarket.sell(int(l["own"]), price - fee, "Аукцион")
			if e != "":
				l["end"] = "back"
				return e
			Progress.count("auc_sold")
			out = "Продано! %s забирает %s за $%s%s." % [nm, who, Life.fmt(price), " (сбор $%s)" % Life.fmt(fee) if fee > 0 else ""]
			PhoneData.message("sal", "Аукцион: " + out, true)
		else:
			for i: String in houses().slice(0, 1):
				var b := Firm.rec(i)
				var cut := int(price * SHARE)
				b["till"] = float(b["till"]) + cut
				b["day"]["rev"] = float(b["day"]["rev"]) + cut
			out = "Продано: %s за $%s." % [who, Life.fmt(price)]
	var h: Array = st()["hist"]
	h.push_front({"d": Game.day, "nm": nm, "p": price, "w": l["end"]})
	if h.size() > 20:
		h.resize(20)
	return out

## what an own house takes in a day, about
static func commission(b: Dictionary) -> float:
	var n := 7 + (3 if Firm.part(b, "yard") > 0 else 0) + (2 if Firm.part(b, "hall") > 0 else 0)
	return n * 130000.0 * SHARE * (1.15 if Firm.part(b, "online") > 0 else 1.0)
