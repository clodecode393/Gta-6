class_name Energo
extends RefCounted
## The power company in numbers: power stations, storage, substations that join regions, the player's own city and his own
## enterprises to the network; demand by the hour and the weather, tariff, wear and breakdowns. Game.life["energo"].
## Power in MW, energy in MWh, prices in dollars for a MWh.

const AREA := Rect2(-3378, -266, 276, 212)      # the energy park in the desert
const PRICE := 6500000
## station: name, what it is, cost, MW at best, upkeep a day, how many at most
const PLANTS := {
	"wind": ["Ветряк", "25 МВт при сильном ветре, работает и ночью", 2200000, 25.0, 2600, 8],
	"solar": ["Солнечное поле", "40 МВт в ясный полдень, ночью спит", 2600000, 40.0, 1900, 6],
	"gas": ["Газовая турбина", "90 МВт в любое время, но газ стоит денег", 7800000, 90.0, 9500, 2],
	"store": ["Накопитель", "Запасает 120 МВт·ч и отдаёт, когда не хватает", 1500000, 0.0, 700, 6],
}
const PORDER := ["wind", "solar", "gas", "store"]
const GAS := 58.0          # fuel for a MWh
const CELL := 120.0        # MWh in one storage unit
const RATE := 40.0         # MW a storage unit takes or gives
## who is joined by a substation: name, MW at the usual tariff, cost, what it is
const LINES := {
	"desert": ["Пустыня", 42.0, 0, "Пуэбло-Секо и автодром"],
	"own": ["Свои предприятия", 0.0, 1200000, "Свой ток вместо покупного: расходы компаний меньше"],
	"metro": ["Большой Сан-Мирадо", 210.0, 6000000, "Миллионы окон, метро и лифты"],
	"port": ["Портовый край", 85.0, 3600000, "Краны, склады и доки"],
	"tropic": ["Тропические острова", 65.0, 4200000, "Кабель по дну моря до курортов"],
	"snow": ["Снежные горы", 40.0, 2900000, "Подъёмники и тёплые дома"],
	"city": ["Свой город", 0.0, 1500000, "Ваши жители платят за свет вам, электростанции в городе не нужны"],
}
const LORDER := ["desert", "own", "metro", "port", "tropic", "snow", "city"]
const BASE := 112.0
const SPOT := 34.0         # the exchange takes what is left over
const NETS := [["Старая сеть", 0, 0.14], ["Новые провода", 1800000, 0.09], ["Умная сеть", 4200000, 0.05], ["Сверхпроводники", 9000000, 0.02]]
const WAGE := 260
const WIND := {"clear": 0.5, "cloudy": 0.68, "rain": 0.82, "heavy_rain": 0.95, "storm": 1.0, "fog": 0.22, "snow": 0.65, "blizzard": 1.0}
const SUN := {"clear": 1.0, "cloudy": 0.6, "rain": 0.32, "heavy_rain": 0.18, "storm": 0.12, "fog": 0.42, "snow": 0.4, "blizzard": 0.12}

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("energo"):
		Game.life["energo"] = {}
	var s: Dictionary = Game.life["energo"]
	for k: Array in [["name", ""], ["n", {}], ["lines", {}], ["tariff", 1.0], ["men", 4], ["net", 0], ["bank", 0.0], ["cond", 100.0], ["fame", 40.0], ["paid", 0], ["fed", 1.0], ["day", {}], ["last", {}], ["total", 0], ["hours", []], ["gas", true], ["calm", 0]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("energo") and String(st()["name"]) != ""

static func title() -> String:
	return String(st()["name"]) if has() else "Энергопарк"

static func n(p: String) -> int:
	return int((st()["n"] as Dictionary).get(p, 0)) if Game.life.has("energo") else 0

static func joined(z: String) -> bool:
	return has() and (st()["lines"] as Dictionary).has(z)

## hours until a broken substation works again; 0 = in order
static func down(z: String) -> float:
	return float((st()["lines"] as Dictionary).get(z, 0.0))

static func units() -> int:
	return n("wind") + n("solar") + n("gas") * 2 + n("store") + (st()["lines"] as Dictionary).size()

static func need_men() -> int:
	return 2 + ceili(units() / 2.0)

static func _zero() -> Dictionary:
	return {"rev": 0.0, "up": 0.0, "wage": 0.0, "fuel": 0.0, "made": 0.0, "sold": 0.0, "spot": 0.0, "short": 0.0}

# ------------------------------------------------------------------ buying
static func found(nm: String) -> String:
	if has():
		return "Энергокомпания уже ваша."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(PRICE, "Энергокомпания «%s»" % t):
		return "Нужно $%s." % Life.fmt(PRICE)
	var s := st()
	s["name"] = t
	s["n"] = {"wind": 2}
	s["lines"] = {"desert": 0.0}
	s["paid"] = PRICE
	s["day"] = _zero()
	rev += 1
	Progress.add_xp(300, "biz")
	PhoneData.message("biz", "Энергокомпания «%s» работает! Первый ток уже идёт в Пуэбло-Секо. Стройте станции и подключайте регионы." % t)
	return ""

static func build(p: String) -> String:
	if not has():
		return "Сначала купите энергопарк."
	if n(p) >= int(PLANTS[p][5]):
		return "Для этого больше нет места."
	var c := int(PLANTS[p][2])
	if not Game.spend(c, String(PLANTS[p][0])):
		return "Нужно $%s." % Life.fmt(c)
	st()["n"][p] = n(p) + 1
	_paid(c)
	Progress.count("energo_built")
	return ""

static func join(z: String) -> String:
	if not has():
		return "Сначала купите энергопарк."
	if joined(z):
		return "Уже подключено."
	if z == "city" and not OwnCity.has():
		return "Сначала постройте свой город."
	if z == "own" and own_mw() <= 0.0:
		return "У вас пока нет других предприятий."
	var c := int(LINES[z][2])
	if not Game.spend(c, "Подстанция"):
		return "Нужно $%s." % Life.fmt(c)
	st()["lines"][z] = 0.0
	_paid(c)
	OwnCity.rev += 1
	PhoneData.message("biz", "Подстанция готова: %s теперь получает ток от «%s»." % [Lang.t(String(LINES[z][0])), title()])
	return ""

static func better_net() -> String:
	if not has():
		return "Сначала купите энергопарк."
	var i := int(st()["net"]) + 1
	if i >= NETS.size():
		return "Лучше уже некуда."
	if not Game.spend(int(NETS[i][1]), String(NETS[i][0])):
		return "Нужно $%s." % Life.fmt(int(NETS[i][1]))
	st()["net"] = i
	_paid(int(NETS[i][1]))
	return ""

static func _paid(c: int) -> void:
	st()["paid"] = int(st()["paid"]) + c
	rev += 1
	Progress.add_xp(80, "biz")

static func hire(d: int) -> void:
	st()["men"] = clampi(int(st()["men"]) + d, 0, 40)
	rev += 1

static func set_tariff(v: float) -> void:
	st()["tariff"] = clampf(snappedf(v, 0.1), 0.5, 2.0)
	rev += 1

static func set_gas(on: bool) -> void:
	st()["gas"] = on
	rev += 1

# ------------------------------------------------------------------ what is made and what is wanted, MW at an hour
static func _good() -> float:
	return (0.55 + 0.45 * clampf(float(st()["cond"]) / 80.0, 0.0, 1.0)) * (1.0 + Works.boost("energy"))

static func sun(h: float) -> float:
	return maxf(sin((fposmod(h, 24.0) - 6.0) / 12.0 * PI), 0.0) if h >= 6.0 and h <= 18.0 else 0.0

static func free_mw(h: float) -> float:
	var wind := float(WIND.get(Game.weather, 0.6)) * (0.92 + 0.08 * sin(h * 0.9))
	return (n("wind") * float(PLANTS["wind"][3]) * wind + n("solar") * float(PLANTS["solar"][3]) * sun(h) * float(SUN.get(Game.weather, 0.6))) * _good()

static func gas_mw() -> float:
	return n("gas") * float(PLANTS["gas"][3]) * _good() if bool(st()["gas"]) else 0.0

## how people live: they sleep at night, cook and watch television in the evening
static func curve(h: float) -> float:
	var t := fposmod(h, 24.0)
	if t < 6.0:
		return 0.62
	if t < 9.0:
		return lerpf(0.62, 1.05, (t - 6.0) / 3.0)
	if t < 17.0:
		return 1.0
	if t < 22.0:
		return 1.3
	return lerpf(1.3, 0.62, (t - 22.0) / 2.0)

## which part of the people buys here: the price and the name decide
static func share() -> float:
	return clampf(1.75 - 0.95 * float(st()["tariff"]), 0.0, 1.15) * (0.45 + float(st()["fame"]) / 180.0)

static func own_mw() -> float:
	var t := 0.0
	for id: String in Firm.owned():
		if String(Firm.rec(id)["kind"]) != "power" and Firm.isle(id) == "":
			t += Firm.used(Firm.rec(id)) / 24.0
	for i: String in Land.of_kind("factory"):
		t += Factory.energy(Factory.st(i)) / own_price() / BASE / 24.0
	if Transit.founded():
		t += 1.5 + Transit.lines().size() * 0.4
	if Robo.has():
		t += 1.0 + Robo.lines().size() * 0.8
	return t

static func wants(z: String, h: float) -> float:
	if not joined(z):
		return 0.0
	var cold: float = {"snow": 1.2, "blizzard": 1.3, "storm": 1.08, "heavy_rain": 1.05}.get(Game.weather, 1.0)
	match z:
		"own": return own_mw()
		"city": return float(OwnCity.st()["pop"]) * 0.0034 * curve(h) * cold if OwnCity.has() else 0.0
	return float(LINES[z][1]) * curve(h) * share() * cold * (1.0 + (Regions.k(z) - 1.0) * 0.5)

static func demand(h: float) -> float:
	var t := 0.0
	for z: String in st()["lines"]:
		if down(z) <= 0.0:
			t += wants(z, h)
	return t

static func tariff() -> float:
	return BASE * float(st()["tariff"])

static func loss() -> float:
	return float(NETS[int(st()["net"])][2])

static func upkeep() -> int:
	var t := 3200.0
	for p: String in PORDER:
		t += n(p) * float(PLANTS[p][4])
	return int(t + (st()["lines"] as Dictionary).size() * 900.0)

static func wages() -> int:
	return int(st()["men"]) * WAGE

## one hour (or a part of it): who gets what. Changes the store only if "real". Returns figures for that time
static func hour(h: float, dt: float, bank: float) -> Dictionary:
	var want := demand(h)
	var gross_need := want / (1.0 - loss())
	var free := free_mw(h)
	var left := free - gross_need
	var gas := 0.0
	var give := 0.0
	var take := 0.0
	var room := n("store") * CELL
	if left < 0.0:
		give = minf(minf(-left, n("store") * RATE), bank / maxf(dt, 0.001))
		left += give
		if left < 0.0 and tariff() > GAS:
			gas = minf(-left, gas_mw())
			left += gas
	else:
		take = minf(minf(left, n("store") * RATE), (room - bank) / maxf(dt, 0.001))
		left -= take
	var fed := clampf(1.0 - maxf(-left, 0.0) / maxf(gross_need, 0.001), 0.0, 1.0)
	var paid := 0.0
	for z: String in st()["lines"]:
		if z != "own" and down(z) <= 0.0:
			paid += wants(z, h) * fed
	return {"want": want, "free": free, "gas": gas, "give": give, "take": take, "fed": fed, "spot": maxf(left, 0.0), "sold": want * fed, "paid": paid,
		"rev": (paid * tariff() + maxf(left, 0.0) * SPOT) * dt, "fuel": gas * GAS * dt, "bank": bank + (take - give) * dt, "made": (free + gas) * dt}

## a usual day from midnight to midnight with the weather as it is: 24 hours for the chart
static func plan() -> Array:
	var out := []
	var b := float(st()["bank"])
	for i in 48:          # the first day only fills the store
		var q := hour(i % 24 + 0.5, 1.0, b)
		b = float(q["bank"])
		if i >= 24:
			out.append(q)
	return out

static func net() -> int:
	if not has():
		return 0
	var t := 0.0
	for q: Dictionary in plan():
		t += float(q["rev"]) - float(q["fuel"])
	return int(t) - upkeep() - wages()

# ------------------------------------------------------------------ time
static func tick(h: float) -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	d["up"] = float(d["up"]) + upkeep() * h / 24.0
	d["wage"] = float(d["wage"]) + wages() * h / 24.0
	var men := clampf(float(s["men"]) / need_men(), 0.0, 1.5)
	s["cond"] = clampf(float(s["cond"]) + (men * 9.0 - 6.0) * h / 24.0, 5.0, 100.0)
	for z: String in s["lines"]:
		if down(z) > 0.0:
			s["lines"][z] = maxf(down(z) - h * (0.35 + men), 0.0)
			if down(z) <= 0.0:
				rev += 1
				OwnCity.rev += 1
	var done := 0.0
	while done < h - 0.001:
		var dt := minf(h - done, 1.0)
		var q := hour(fposmod(Game.time_hours - h + done + dt * 0.5, 24.0), dt, float(s["bank"]))
		done += dt
		s["bank"] = q["bank"]
		s["fed"] = lerpf(float(s["fed"]), float(q["fed"]), minf(dt * 0.35, 1.0))
		s["fame"] = clampf(float(s["fame"]) + ((float(q["fed"]) - 0.93) * 60.0 if float(q["fed"]) < 0.93 else 5.0 - float(s["fame"]) * 0.045) * dt / 24.0, 0.0, 100.0)
		for k: String in ["rev", "fuel", "made"]:
			d[k] = float(d[k]) + float(q[k])
		d["sold"] = float(d["sold"]) + float(q["sold"]) * dt
		d["spot"] = float(d["spot"]) + float(q["spot"]) * dt
		d["short"] = float(d["short"]) + float(q["want"]) * (1.0 - float(q["fed"])) * dt
	# something burns through: more often in old, badly kept plant and in a storm
	var risk := (0.02 + (100.0 - float(s["cond"])) * 0.004) * (2.5 if Game.weather in ["storm", "blizzard"] else 1.0) * (1.0 - int(s["net"]) * 0.2) * h / 24.0 * (s["lines"] as Dictionary).size()
	if Game.day > int(s["calm"]) and randf() < risk:
		var up := (s["lines"] as Dictionary).keys().filter(func(z2: String) -> bool: return down(z2) <= 0.0)
		if not up.is_empty():
			break_line(up[randi() % up.size()])

static func break_line(z: String) -> void:
	st()["lines"][z] = 14.0
	st()["calm"] = Game.day
	rev += 1
	OwnCity.rev += 1
	PhoneData.message("biz", "Авария на подстанции: %s без света! Инженеры уже едут, но вы можете починить её сами в энергопарке." % Lang.t(String(LINES[z][0])))

## the player has mended it himself
static func mend(z: String) -> void:
	st()["lines"][z] = 0.0
	st()["fame"] = minf(float(st()["fame"]) + 3.0, 100.0)
	rev += 1
	OwnCity.rev += 1
	Progress.count("energo_fixed")
	Progress.add_xp(60, "biz")

static func care(v: float) -> void:
	st()["cond"] = minf(float(st()["cond"]) + v, 100.0)

static func daily() -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	var p := int(float(d["rev"]) - float(d["up"]) - float(d["wage"]) - float(d["fuel"]))
	s["last"] = {"rev": int(float(d["rev"])), "up": int(float(d["up"])), "wage": int(float(d["wage"])), "fuel": int(float(d["fuel"])), "made": int(float(d["made"])), "sold": int(float(d["sold"])), "spot": int(float(d["spot"])), "short": int(float(d["short"])), "profit": p}
	s["total"] = int(s["total"]) + p
	s["day"] = _zero()
	Progress.count("energo_mwh", int(float(d["sold"])))
	if p > 0:
		Bank.credit(p, "Прибыль: " + title())
		Progress.count("biz_profit", p)
	elif p < 0:
		Game.charge(-p, "Расходы: " + title())

# ------------------------------------------------------------------ what it does for the others
## 0…1: how well this line is fed at present
static func fed(z: String) -> float:
	return float(st()["fed"]) if joined(z) and down(z) <= 0.0 else 0.0

## what the player's own enterprises pay for their current: 1 = the usual price
static func own_price() -> float:
	return 1.0 - 0.6 * fed("own")

## residents of the own city who have light from here
static func city_people() -> float:
	return fed("city") * 200000.0

static func saves() -> int:
	if fed("own") <= 0.0:
		return 0
	return int(own_mw() * 24.0 * BASE * 0.6 * fed("own"))

static func book() -> Array:
	return [["Энергокомпания «%s»" % title(), units(), int(st()["men"]), int((st()["last"] as Dictionary).get("profit", 0))]] if has() else []

static func worth() -> int:
	return int(int(st()["paid"]) * 0.8) if has() else 0
