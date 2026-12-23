class_name Resort
extends RefCounted
## The entertainment resort on the Coral Island in numbers: hotels, restaurants, stage, open-air cinema, pools, beach club,
## fun centre, shops, excursions; guests, prices, concerts. Saved in Game.life["resort"].

const ID := "coral"
const C := Vector2(-6600, 11400)
const PRICE := 12000000
## part: name, text, prices of the three levels, rooms per level, pull (guests a day it draws), spent by one guest, a day per level
const PARTS := {
	"hotel": ["Гостиница", "Номера для туристов", [3500000, 5200000, 8800000], [160, 420, 900], 260.0, 0.0, 9000],
	"food": ["Рестораны", "Рыба, пицца и коктейли", [1200000, 1800000, 2700000], [0, 0, 0], 120.0, 21.0, 3300],
	"pool": ["Бассейны", "Горки, лежаки и бар в воде", [1400000, 1900000, 2600000], [0, 0, 0], 190.0, 9.0, 3000],
	"beach": ["Пляжный клуб", "Зонтики, лежаки, катамараны", [900000, 1300000, 1900000], [0, 0, 0], 180.0, 10.0, 1900],
	"stage": ["Концертная площадка", "Здесь поют по вечерам", [1700000, 2300000, 3300000], [0, 0, 0], 150.0, 8.0, 3100],
	"cinema": ["Кино под звёздами", "Большой экран на пляже", [800000, 1100000, 1500000], [0, 0, 0], 90.0, 7.0, 1400],
	"fun": ["Центр развлечений", "Колесо обозрения, автоматы, боулинг", [2200000, 3000000, 4100000], [0, 0, 0], 230.0, 13.0, 4300],
	"shops": ["Магазины", "Сувениры, мода, подарки", [1000000, 1500000, 2100000], [0, 0, 0], 70.0, 14.0, 2200],
	"tour": ["Экскурсии", "Катер вокруг острова и к китам", [600000, 900000, 1400000], [0, 0, 0], 80.0, 12.0, 1500],
}
const ORDER := ["hotel", "food", "pool", "beach", "stage", "cinema", "fun", "shops", "tour"]
const STARS := [["Местная группа", 40000, 700.0], ["Звезда радио", 160000, 1900.0], ["Мировая звезда", 520000, 4600.0]]

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("resort"):
		Game.life["resort"] = {}
	var s: Dictionary = Game.life["resort"]
	for k: Array in [["name", ""], ["parts", {}], ["room", 95], ["fame", 12.0], ["paid", 0], ["day", {}], ["last", {}], ["total", 0], ["show", -99], ["star", 0]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("resort") and String(st()["name"]) != ""

static func title() -> String:
	return String(st()["name"]) if has() else "Коралловая бухта"

static func lv(p: String) -> int:
	return int((st()["parts"] as Dictionary).get(p, 0)) if Game.life.has("resort") else 0

static func _zero() -> Dictionary:
	return {"rooms": 0.0, "fun": 0.0, "show": 0.0, "up": 0.0, "guests": 0.0}

static func found(nm: String) -> String:
	if has():
		return "Курорт уже ваш."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(PRICE, "Курортный остров «%s»" % t):
		return "Нужно $%s." % Life.fmt(PRICE)
	var s := st()
	s["name"] = t
	s["paid"] = PRICE
	s["day"] = _zero()
	s["parts"] = {"hotel": 1, "beach": 1}
	rev += 1
	Progress.add_xp(400, "biz")
	PhoneData.message("biz", "Остров ваш! Первая гостиница и пляж курорта «%s» уже принимают гостей. Стройте бассейны, сцену, рестораны." % t)
	return ""

static func build(p: String) -> String:
	if not has():
		return "Сначала купите остров."
	if lv(p) >= 3:
		return "Лучше уже некуда."
	var c := int(PARTS[p][2][lv(p)])
	if not Game.spend(c, String(PARTS[p][0])):
		return "Нужно $%s." % Life.fmt(c)
	st()["parts"][p] = lv(p) + 1
	st()["paid"] = int(st()["paid"]) + c
	rev += 1
	Progress.add_xp(110, "biz")
	return ""

static func set_room(v: int) -> void:
	st()["room"] = clampi(v, 30, 400)
	rev += 1

# ------------------------------------------------------------------ guests and money
static func rooms() -> int:
	return int(PARTS["hotel"][3][lv("hotel") - 1]) if lv("hotel") > 0 else 0

## how many different things there are to do: 0…1
static func choice() -> float:
	var n := 0.0
	for p: String in ORDER:
		n += lv(p)
	return n / 27.0

static func fair() -> float:
	return 70.0 + 190.0 * choice()

## guests who would like to come
static func wish() -> float:
	var s := 0.0
	for p: String in ORDER:
		s += float(PARTS[p][4]) * lv(p)
	var season: float = {"summer": 1.15, "autumn": 0.95, "winter": 0.9, "spring": 1.0}[Season.now()]
	return s * Regions.k("tropic") * season * clampf(1.72 - 0.86 * float(st()["room"]) / fair(), 0.03, 1.35) * (0.7 + float(st()["fame"]) / 120.0)

## hotel guests, two in a room, and one-day visitors by boat
static func sleepers() -> float:
	return minf(wish() * 0.8, rooms() * 2.0)

static func guests() -> float:
	return sleepers() + wish() * 0.25 if has() else 0.0

static func room_money() -> float:
	return sleepers() * 0.5 * float(st()["room"])

static func fun_money() -> float:
	var s := 0.0
	for p: String in ORDER:
		s += float(PARTS[p][5]) * [0.0, 1.0, 1.45, 1.8][lv(p)]
	return guests() * s

static func upkeep() -> int:
	if not has():
		return 0
	var s := 2600
	for p: String in ORDER:
		s += int(PARTS[p][6]) * lv(p)
	return s

static func net() -> int:
	return int(room_money() + fun_money()) - upkeep()

static func can_show() -> String:
	if lv("stage") < 1:
		return "Нужна концертная площадка."
	if Game.day - int(st()["show"]) < 2:
		return "Сцене нужно время: следующий концерт через %d дн." % (2 - Game.day + int(st()["show"]))
	return ""

static func hold_show(k: int) -> String:
	var e := can_show()
	if e != "":
		return e
	if k >= lv("stage"):
		return "Для такой звезды сцена маловата."
	if not Game.spend(int(STARS[k][1]), "Концерт"):
		return "Нужно $%s." % Life.fmt(int(STARS[k][1]))
	var s := st()
	s["show"] = Game.day
	s["star"] = k
	var people := float(STARS[k][2]) * (0.6 + float(s["fame"]) / 100.0) + guests() * 0.5
	var got := int(people * [48.0, 62.0, 84.0][k])
	s["day"]["show"] = float(s["day"]["show"]) + got
	s["fame"] = minf(float(s["fame"]) + 3.0 + k * 3.0, 100.0)
	rev += 1
	Progress.count("resort_shows")
	Progress.add_xp(80 + k * 60, "biz")
	PhoneData.message("biz", "Концерт на курорте «%s»: зрителей %s, билеты принесли $%s. Приходите к сцене, артисты ещё там." % [title(), Life.fmt(int(people)), Life.fmt(got)])
	return ""

static func show_today() -> bool:
	return has() and int(st()["show"]) == Game.day

static func tick(h: float) -> void:
	if not has():
		return
	var d: Dictionary = st()["day"]
	d["rooms"] = float(d["rooms"]) + room_money() * h / 24.0
	d["fun"] = float(d["fun"]) + fun_money() * h / 24.0
	d["up"] = float(d["up"]) + upkeep() * h / 24.0
	d["guests"] = float(d["guests"]) + guests() * h / 24.0
	st()["fame"] = move_toward(float(st()["fame"]), 15.0 + 75.0 * choice(), 0.1 * h)

static func daily() -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	var p := int(float(d["rooms"]) + float(d["fun"]) + float(d["show"]) - float(d["up"]))
	s["last"] = {"guests": int(float(d["guests"])), "rooms": int(float(d["rooms"])), "fun": int(float(d["fun"])), "show": int(float(d["show"])), "up": int(float(d["up"])), "profit": p}
	s["total"] = int(s["total"]) + p
	s["day"] = _zero()
	if p > 0:
		Bank.credit(p, "Прибыль: " + title())
		Progress.count("biz_profit", p)
		Progress.add_xp(15 + mini(p / 400, 120), "biz")
	elif p < 0:
		Game.charge(-p, "Убыток: " + title())
	PhoneData.message("biz", "Курорт «%s»: гостей %d, итог дня %s$%s." % [title(), int(s["last"]["guests"]), "+" if p >= 0 else "−", Life.fmt(absi(p))])

static func book() -> Array:
	var n := 10
	for p: String in ORDER:
		n += lv(p) * 14
	return [["Курорт «%s»" % title(), 1, n, int((st()["last"] as Dictionary).get("profit", 0))]] if has() else []

static func worth() -> int:
	return int(int(st()["paid"]) * 0.8) if has() else 0
