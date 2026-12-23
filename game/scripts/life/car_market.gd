class_name CarMarket
extends RefCounted
## The car market: what a car is worth (age, mileage, condition, tuning), «У Сэла» with used cars, private ads
## found by phone, selling to the dealer at once or by an ad for more, trade-in and swaps, and where the
## player's own cars stand (home garages, bought boxes and parking places, the mechanic's lot).
##
## A record in Game.owned_vehicles additionally has: km, year (days old), garage (place id, "" = the
## mechanic's lot), paid. Older saves do not have them: everything here reads with defaults.

const LOT_SIZE := 9
const ADS := 6
const NAMES := ["Маркус", "Елена", "Дейв", "Кармен", "Олли", "Рита", "Самир", "Грета", "Тони", "Луиза", "Виктор", "Айша"]
const DEFECTS := ["нужна замена масла", "стучит подвеска", "следы ремонта после аварии", "двигатель ест масло", "плохие тормоза", "ржавчина на дне"]

static func st() -> Dictionary:
	return Game.life["market"]

# ------------------------------------------------------------------ worth
static func title(rec: Dictionary) -> String:
	return String(VehicleCatalog.spec(String(rec.get("model", "mirado")))["name"])

static func list_price(model: String) -> int:
	var p := int(VehicleCatalog.spec(model).get("price", 0))
	return p if p > 0 else 35000    # service vehicles are not sold new, but they are worth something

static func km_of(rec: Dictionary) -> float:
	return float(rec.get("km", 0.0))

static func condition(rec: Dictionary) -> float:
	return clampf(float(rec.get("health", 1000.0)) / 1000.0, 0.05, 1.0)

const TUNE_WORTH := {"engine": [0, 2500, 8500, 19500], "turbo": [0, 6000, 18000, 38000], "brakes": [0, 1200, 4200, 10200],
	"suspension": [0, 1500, 5000, 12000], "armor": [0, 3000, 10000, 22000]}

## market price of a car as it stands: a tenth is lost with the first owner, then mileage, damage and age count,
## half of the tuning money comes back
static func value(rec: Dictionary) -> int:
	if rec.is_empty():
		return 0
	var base := float(list_price(String(rec["model"])))
	var km := km_of(rec)
	var v := base * 0.9 * lerpf(1.0, 0.45, clampf(km / 220000.0, 0.0, 1.0)) * lerpf(0.4, 1.0, condition(rec))
	v *= lerpf(1.0, 0.85, clampf(float(Game.day - int(rec.get("year", Game.day))) / 120.0, 0.0, 1.0))
	var u: Dictionary = rec.get("upgrades", {})
	for k in TUNE_WORTH.keys():
		v += 0.5 * float(TUNE_WORTH[k][clampi(int(u.get(k, 0)), 0, 3)])
	return maxi(50, int(v / 10.0) * 10)

static func _seller_factor() -> float:
	return (1.0 + 0.015 * Progress.skill_level("trade")) * (1.1 if Progress.has_perk("collector") else 1.0)

## a dealer pays at once, but less
static func dealer_offer(rec: Dictionary) -> int:
	return int(value(rec) * minf(0.7 * _seller_factor(), 0.95) / 10.0) * 10

static func tradein_offer(rec: Dictionary) -> int:
	return int(value(rec) * minf(0.8 * _seller_factor(), 0.98) / 10.0) * 10

static func models_owned() -> int:
	var s := {}
	for v in Game.owned_vehicles:
		s[String(v["model"])] = true
	return s.size()

## how many models of each make can be bought at all
static var _sizes := {}
static func brand_sizes() -> Dictionary:
	if _sizes.is_empty():
		for id in _pool():
			var b := RealCars.brand_of(VehicleCatalog.spec(id))
			_sizes[b] = int(_sizes.get(b, 0)) + 1
	return _sizes

static func brands_owned() -> Dictionary:
	var out := {}
	for v in Game.owned_vehicles:
		if not String(v["model"]) in _pool():
			continue
		var b := RealCars.brand_of(VehicleCatalog.spec(String(v["model"])))
		if not out.has(b):
			out[b] = {}
		(out[b] as Dictionary)[String(v["model"])] = true
	return out

static func collection_value() -> int:
	var t := 0
	for v in Game.owned_vehicles:
		t += value(v)
	return t

static func condition_text(c: float) -> String:
	return "отличное" if c > 0.9 else ("хорошее" if c > 0.75 else ("среднее" if c > 0.55 else ("плохое" if c > 0.35 else "почти хлам")))

# ------------------------------------------------------------------ the used cars on offer
static func _pool() -> Array:
	var out := []
	for id in VehicleCatalog.ids():
		var sp := VehicleCatalog.spec(id)
		if int(sp.get("price", 0)) > 0 and String(sp["kind"]) in ["car", "bike"] and not sp.has("siren") and not sp.has("func") and not sp.has("own"):
			out.append(id)
	return out

static func _used(rng: RandomNumberGenerator, max_price: int, where: String) -> Dictionary:
	var pool := _pool()
	var model := "mirado"
	for k in 30:
		model = String(pool[rng.randi() % pool.size()])
		if list_price(model) <= max_price:
			break
	var km := rng.randf_range(8000.0, 190000.0)
	var shown := rng.randf_range(0.55, 0.98)
	var hidden := 0.0 if rng.randf() < 0.65 else rng.randf_range(0.12, 0.35)     # what the seller keeps quiet about
	var rec := {"uid": int(st()["next"]), "model": model, "km": snappedf(km, 100.0), "health": 1000.0 * shown, "real": maxf(1000.0 * (shown - hidden), 180.0),
		"color": VehicleCatalog.pick_color(model, rng).to_html(false), "year": Game.day - rng.randi_range(20, 110), "where": where,
		"defect": DEFECTS[rng.randi() % DEFECTS.size()] if hidden > 0.0 else "", "checked": false, "upgrades": {}}
	st()["next"] = int(st()["next"]) + 1
	if rng.randf() < 0.18 and String(VehicleCatalog.spec(model)["kind"]) == "car":
		rec["upgrades"] = {"engine": rng.randi_range(0, 2), "turbo": rng.randi_range(0, 1), "brakes": rng.randi_range(0, 2), "suspension": rng.randi_range(0, 2), "armor": 0}
	return rec

static func lot() -> Array:
	var s := st()
	if (s["lot"] as Array).is_empty() or Game.day - int(s["lot_day"]) >= 2:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var l := []
		for k in LOT_SIZE:
			var c := _used(rng, 60000 if k < 4 else (160000 if k < 7 else 700000), "lot")
			c["price"] = int(value(c) * rng.randf_range(1.0, 1.18) / 10.0) * 10
			l.append(c)
		s["lot"] = l
		s["lot_day"] = Game.day
	return s["lot"]

## private ads: cheaper than Sal, but nobody checks the car and it has to be fetched
static func ads() -> Array:
	var s := st()
	if (s["ads"] as Array).is_empty() or Game.day - int(s["ads_day"]) >= 1:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var keep := (s["ads"] as Array).filter(func(a: Dictionary) -> bool: return bool(a.get("agreed", false)) or rng.randf() < 0.5)
		while keep.size() < ADS:
			var c := _used(rng, 45000 if rng.randf() < 0.5 else 300000, "ad")
			c["price"] = int(value(c) * rng.randf_range(0.82, 1.08) / 10.0) * 10
			c["seller"] = NAMES[rng.randi() % NAMES.size()]
			c["floor"] = int(float(c["price"]) * rng.randf_range(0.82, 0.96))
			c["swap"] = rng.randf() < 0.35
			keep.append(c)
		s["ads"] = keep
		s["ads_day"] = Game.day
	return s["ads"]

static func find(list: Array, uid: int) -> Dictionary:
	for c in list:
		if int(c["uid"]) == uid:
			return c
	return {}

## haggling: works better with the skill «Торговля»; an insult ends the talk
static func haggle(c: Dictionary, offer: int) -> String:
	var floor_p := int(int(c.get("floor", int(c["price"]) * 0.93)) * (1.0 - 0.01 * Progress.skill_level("trade")))
	Progress.train("trade", 0.12)
	if offer >= floor_p:
		c["price"] = offer
		c["floor"] = offer
		return "ok"
	if offer < floor_p * 0.8:
		c["floor"] = int(c["price"])
		return "insult"
	c["price"] = maxi(floor_p, int((int(c["price"]) + floor_p) / 2.0))
	return "meet"

static func describe(c: Dictionary) -> String:
	var sp := VehicleCatalog.spec(String(c["model"]))
	return "%s км • состояние %s (%d%%) • %d км/ч%s" % [Life.fmt(int(km_of(c))), condition_text(condition(c)), int(condition(c) * 100.0), int(sp["top"]),
		(" • дефект: " + String(c["defect"])) if bool(c.get("checked", false)) and String(c.get("defect", "")) != "" else (" • проверена, скрытых дефектов нет" if bool(c.get("checked", false)) else "")]

## the car becomes the player's: what was hidden shows now
static func take(c: Dictionary) -> Dictionary:
	var rec := Game.add_owned_vehicle(String(c["model"]), Color(String(c["color"])), Color(0.9, 0.9, 0.9))
	rec["km"] = km_of(c)
	rec["year"] = int(c.get("year", Game.day))
	rec["health"] = float(c.get("real", c.get("health", 1000.0)))
	rec["paid"] = int(c.get("price", 0))
	var u: Dictionary = c.get("upgrades", {})
	for k in u.keys():
		(rec["upgrades"] as Dictionary)[k] = u[k]
	st()["bought"] = int(st()["bought"]) + 1
	for l in ["lot", "ads"]:
		(st()[l] as Array).erase(c)
	return rec

# ------------------------------------------------------------------ selling
static func sale_of(id: int) -> Dictionary:
	for s in st()["selling"]:
		if int(s["id"]) == id:
			return s
	return {}

static func advertise(id: int, price: int) -> void:
	withdraw_ad(id)
	(st()["selling"] as Array).append({"id": id, "price": price, "day": Game.day, "t": 0.0, "offers": 0})

static func withdraw_ad(id: int) -> void:
	st()["selling"] = (st()["selling"] as Array).filter(func(s: Dictionary) -> bool: return int(s["id"]) != id)

## buyers answer an ad within hours: the nearer the price is to the worth, the sooner. Returns the messages sent.
static func tick_ads(hours: float) -> int:
	var n := 0
	for s in (st()["selling"] as Array).duplicate():
		var rec := Game.get_owned_vehicle(int(s["id"]))
		if rec.is_empty():
			withdraw_ad(int(s["id"]))
			continue
		s["t"] = float(s["t"]) + hours
		var ratio := float(s["price"]) / maxf(value(rec) * _seller_factor(), 1.0)
		var wait := 1.5 + maxf(ratio - 0.75, 0.0) * 14.0        # game hours between offers
		if float(s["t"]) < wait or ratio > 1.6:
			continue
		s["t"] = 0.0
		s["offers"] = int(s["offers"]) + 1
		var bid := int(minf(float(s["price"]), value(rec) * _seller_factor() * randf_range(0.8, 1.1)) / 10.0) * 10
		var who := String(NAMES[randi() % NAMES.size()])
		PhoneData.message("sal", "%s по вашему объявлению: «%s — даю $%s, забираю сегодня. По рукам?»" % [who, title(rec), Life.fmt(bid)], true,
			[["Продать за $%s" % Life.fmt(bid), "sell_yes"], ["Отказать", "sell_no"]], {"id": int(s["id"]), "bid": bid, "who": who})
		n += 1
	return n

## the car leaves the player's hands; a loan on it is paid off from the price first
static func sell(id: int, price: int, how: String) -> String:
	var rec := Game.get_owned_vehicle(id)
	if rec.is_empty():
		return "Этой машины у вас уже нет."
	var ref := "car_%d" % id
	var owed := Bank.settle_ref(ref)
	var nm := title(rec)
	if owed > price and Game.funds() < owed - price:
		return "За машину ещё не выплачен кредит $%d — цены не хватает, чтобы его закрыть." % owed
	if not Game.remove_owned_vehicle(id):
		return "Сначала выйдите из этой машины."
	withdraw_ad(id)
	Bank.credit(price, "%s: %s" % [how, nm])
	if owed > 0:
		if not Bank.debit(mini(owed, Bank.balance()), "Погашен автокредит"):
			pass
		Bank.close_ref(ref)
	st()["sold"] = int(st()["sold"]) + 1
	Progress.train("trade", 0.35)
	Progress.add_xp(20 + mini(price / 2000, 120), "trade")
	return ""

# ------------------------------------------------------------------ where the cars stand
static func capacity(pid: String) -> int:
	if pid == "":
		return 9999
	if pid.begins_with("park_"):
		return Parking.capacity(Parking.of_pid(pid))
	if pid == "airport":
		return SkyWorld.PLACES
	return int(PropertyCatalog.info(pid).get("garage", 0)) if Game.has_property(pid) else 0

static func cars_in(pid: String) -> Array:
	return Game.owned_vehicles.filter(func(v: Dictionary) -> bool: return String(v.get("garage", "")) == pid)

static func places() -> Array:
	var out := []
	for p in Game.all_properties():
		if capacity(String(p)) > 0:
			out.append(String(p))
	for q in Parking.owned():
		out.append(Parking.pid(q))
	return out

static func place_name(pid: String) -> String:
	if pid.begins_with("park_"):
		return "паркинг «%s»" % String(Parking.st(Parking.of_pid(pid)).get("name", ""))
	if pid == "airport":
		return "парковка аэропорта"
	return "стоянка механика" if pid == "" else String(PropertyCatalog.info(pid).get("name", pid))

static func free_place(pid: String) -> bool:
	return cars_in(pid).size() < capacity(pid)

## puts the record into a garage; a full one sends it to the mechanic's lot (as before there were places)
static func park(rec: Dictionary, pid: String) -> String:
	if String(rec.get("garage", "")) == pid and pid != "":
		return pid
	if pid.begins_with("park_"):
		return pid if Parking.put(Parking.of_pid(pid), rec) >= 0 else park(rec, "")
	rec.erase("place")
	rec["garage"] = pid if pid == "" or free_place(pid) else ""
	return String(rec["garage"])

## garages that were sold or lost: their cars go to the mechanic
static func evict(pid: String) -> void:
	for v in cars_in(pid):
		v["garage"] = ""
