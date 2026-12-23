class_name UnderCity
extends RefCounted
## The underground city below the island of Hope in numbers: levels, lighting, guards, lifts, the motor tunnel to San Mirado,
## rents. Saved in Game.life["under"]. UnderWorld shows it.

const PRICE := 9000000
const TUNNEL := 16000000
const MOST := 8
## level: name, text, price, hours, rent a day when it is full, places (people or cars), comfort it adds
const KINDS := {
	"live": ["Жилой уровень", "Квартиры под землёй: тихо и всегда +22", 5200000, 3.0, 73000, 160, 0.0],
	"shops": ["Торговая галерея", "Магазины и кафе для жителей и гостей", 5800000, 3.0, 80000, 40, 7.0],
	"office": ["Офисный уровень", "Компании любят тишину и прохладу", 6000000, 3.0, 83000, 220, 0.0],
	"store": ["Склады", "Сухие камеры для товаров", 3600000, 2.0, 50000, 90, 0.0],
	"garage": ["Гараж", "Шестьдесят мест и мойка", 3400000, 2.0, 46000, 60, 4.0],
	"metro": ["Станция метро", "Поезд до любой станции Сан-Мирадо", 8800000, 5.0, 56000, 900, 12.0],
	"garden": ["Подземный сад", "Деревья под лампами и фонтан: всем живётся лучше", 2800000, 2.0, 0, 0, 14.0],
}
const ORDER := ["live", "shops", "office", "store", "garage", "metro", "garden"]
## system: name, text, price of level 2 and 3
const SYSTEMS := {
	"light": ["Освещение", "Дневной свет вместо тусклых ламп", [2200000, 4600000]],
	"guard": ["Безопасность", "Камеры, пост охраны, пожарные двери", [1900000, 4200000]],
	"lift": ["Лифты", "Скоростные кабины, меньше ждать", [2400000, 5000000]],
}
const SORDER := ["light", "guard", "lift"]

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("under"):
		Game.life["under"] = {}
	var s: Dictionary = Game.life["under"]
	for k: Array in [["name", ""], ["levels", []], ["sys", {}], ["tunnel", -1.0], ["fill", 0.0], ["day", {}], ["last", {}], ["paid", 0], ["total", 0]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("under") and String(st()["name"]) != ""

static func title() -> String:
	return String(st()["name"])

static func found(nm: String) -> String:
	if has():
		return "Подземный город уже есть."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(PRICE, "Подземный город «%s»" % t):
		return "Нужно $%s." % Life.fmt(PRICE)
	var s := st()
	s["name"] = t
	s["sys"] = {"light": 1, "guard": 1, "lift": 1}
	s["paid"] = PRICE
	s["day"] = {"rent": 0.0, "toll": 0.0, "up": 0.0}
	rev += 1
	Progress.add_xp(400, "biz")
	PhoneData.message("biz", "Подземный город «%s»: вестибюль готов. Стройте уровни вниз: жильё, магазины, офисы, метро." % t)
	return ""

static func levels() -> Array:
	return st()["levels"]

static func open_levels(k := "") -> Array:
	return levels().filter(func(l: Dictionary) -> bool: return float(l["left"]) <= 0.0 and (k == "" or String(l["k"]) == k))

static func sys(k: String) -> int:
	return int((st()["sys"] as Dictionary).get(k, 1))

static func dig(k: String) -> String:
	if not has():
		return "Сначала купите подземный город."
	if levels().size() >= MOST:
		return "Глубже нельзя: дальше вода."
	if k == "metro" and levels().any(func(l: Dictionary) -> bool: return String(l["k"]) == "metro"):
		return "Станция уже есть."
	if levels().any(func(l2: Dictionary) -> bool: return float(l2["left"]) > 0.0):
		return "Проходчики ещё заняты предыдущим уровнем."
	var c := price(k)
	if not Game.spend(c, "Подземный уровень: " + String(KINDS[k][0])):
		return "Нужно $%s." % Life.fmt(c)
	levels().append({"k": k, "left": float(KINDS[k][3]), "all": float(KINDS[k][3]), "paid": c})
	st()["paid"] = int(st()["paid"]) + c
	rev += 1
	return ""

## the deeper, the dearer
static func price(k: String) -> int:
	return int(float(KINDS[k][2]) * (1.0 + 0.05 * levels().size()) / 10000.0) * 10000

static func rebuild(i: int, k: String) -> String:
	if i < 0 or i >= levels().size() or float(levels()[i]["left"]) > 0.0:
		return "Ещё строится."
	if String(levels()[i]["k"]) == k:
		return "Этот уровень уже такой."
	if k == "metro" and levels().any(func(l: Dictionary) -> bool: return String(l["k"]) == "metro"):
		return "Станция уже есть."
	var c := int(float(KINDS[k][2]) * 0.6)
	if not Game.spend(c, "Подземный уровень: " + String(KINDS[k][0])):
		return "Нужно $%s." % Life.fmt(c)
	levels()[i] = {"k": k, "left": float(KINDS[k][3]), "all": float(KINDS[k][3]), "paid": int(levels()[i]["paid"]) + c}
	st()["paid"] = int(st()["paid"]) + c
	rev += 1
	return ""

static func better(k: String) -> String:
	var l := sys(k)
	if l >= 3:
		return "Лучше уже некуда."
	var c := int(SYSTEMS[k][2][l - 1])
	if not Game.spend(c, "Подземный город: " + String(SYSTEMS[k][0])):
		return "Нужно $%s." % Life.fmt(c)
	st()["sys"][k] = l + 1
	st()["paid"] = int(st()["paid"]) + c
	rev += 1
	return ""

static func tunnel_open() -> bool:
	return has() and float(st()["tunnel"]) == 0.0

static func tunnel_dug() -> bool:
	return has() and float(st()["tunnel"]) > 0.0

static func dig_tunnel() -> String:
	if not has():
		return "Сначала купите подземный город."
	if tunnel_open() or tunnel_dug():
		return "Тоннель уже строится или готов."
	if not Game.spend(TUNNEL, "Тоннель в Сан-Мирадо"):
		return "Нужно $%s." % Life.fmt(TUNNEL)
	st()["tunnel"] = 6.0
	st()["paid"] = int(st()["paid"]) + TUNNEL
	rev += 1
	return ""

# ------------------------------------------------------------------ people and money
## how pleasant it is down there, 0…100
static func comfort() -> float:
	var c := 30.0 + sys("light") * 8.0 + sys("guard") * 5.0 + sys("lift") * 5.0 - maxf(levels().size() - 2, 0) * 2.0
	var seen := {}
	for l: Dictionary in open_levels():
		if not seen.has(l["k"]):
			seen[l["k"]] = true
			c += float(KINDS[l["k"]][6])
	if tunnel_open():
		c += 8.0
	return clampf(c, 0.0, 100.0)

static func goal() -> float:
	return clampf((comfort() - 25.0) / 60.0, 0.1, 1.0)

static func fill() -> float:
	return float(st()["fill"])

static func rent() -> float:
	var s := 0.0
	var homes := open_levels("live").size() + open_levels("office").size()
	var n := {}
	for l: Dictionary in open_levels():
		var k := String(l["k"])
		var r := float(KINDS[k][4])
		if k == "shops":          # (customers are needed: people who live and work there, and those who come by tunnel or train)
			r *= clampf(0.45 + 0.25 * homes + (0.2 if tunnel_open() else 0.0) + (0.2 if not open_levels("metro").is_empty() else 0.0), 0.0, 1.35) * pow(0.85, int(n.get(k, 0)))
		n[k] = int(n.get(k, 0)) + 1
		s += r
	return s * fill()

static func toll() -> float:
	return 78000.0 * (0.5 + 0.5 * fill()) if tunnel_open() else 0.0

static func upkeep() -> int:
	return 1800 + levels().size() * 2600 + (sys("light") + sys("guard") + sys("lift") - 3) * 1500 + (6000 if tunnel_open() else 0) if has() else 0

static func people() -> int:
	var n := 0
	for l: Dictionary in open_levels():
		if String(l["k"]) in ["live", "office"]:
			n += int(KINDS[l["k"]][5])
	return int(n * fill())

static func tick(h: float) -> void:
	if not has():
		return
	var s := st()
	for l: Dictionary in levels():
		if float(l["left"]) > 0.0:
			l["left"] = maxf(float(l["left"]) - h, 0.0)
			if float(l["left"]) <= 0.0:
				rev += 1
				Progress.count("under_levels")
				Progress.add_xp(120, "biz")
				PhoneData.message("biz", "Подземный уровень открыт: %s." % Lang.t(String(KINDS[l["k"]][0])))
	if float(s["tunnel"]) > 0.0:
		s["tunnel"] = maxf(float(s["tunnel"]) - h, 0.0)
		if float(s["tunnel"]) <= 0.0:
			rev += 1
			Progress.add_xp(300, "biz")
			PhoneData.message("biz", "Тоннель открыт! Въезды: у дороги к пристани на острове Надежды и у Фермерской дороги в Сан-Мирадо.")
	s["fill"] = move_toward(fill(), goal() if not open_levels().is_empty() else 0.0, 0.035 * h)
	var d: Dictionary = s["day"]
	d["rent"] = float(d["rent"]) + rent() * h / 24.0
	d["toll"] = float(d["toll"]) + toll() * h / 24.0
	d["up"] = float(d["up"]) + upkeep() * h / 24.0

static func daily() -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	var p := int(float(d["rent"]) + float(d["toll"]) - float(d["up"]))
	s["last"] = {"rent": int(float(d["rent"])), "toll": int(float(d["toll"])), "up": int(float(d["up"])), "profit": p}
	s["total"] = int(s["total"]) + p
	s["day"] = {"rent": 0.0, "toll": 0.0, "up": 0.0}
	if p > 0:
		Bank.credit(p, "Прибыль: " + title())
		Progress.count("biz_profit", p)
		Progress.add_xp(15 + mini(p / 400, 120), "biz")
		PhoneData.message("biz", "Подземный город «%s»: людей %d, итог дня +$%s." % [title(), people(), Life.fmt(p)])
	elif p < 0:
		Game.charge(-p, "Убыток: " + title())

static func book() -> Array:
	return [["Подземный город «%s»" % title(), levels().size(), 6 + levels().size() * 9, int((st()["last"] as Dictionary).get("profit", 0))]] if has() else []

static func worth() -> int:
	return int(int(st()["paid"]) * 0.8) if has() else 0
