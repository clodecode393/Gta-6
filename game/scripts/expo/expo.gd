class_name Expo
extends RefCounted
## The exhibition centre in numbers: motor, air and boat shows, technology days, first nights of new models, business
## forums; tickets, stands let to other firms, sellers, advertising, what a show does for the sales. Game.life["expo"].

const PRICE := 7000000
## event: name, what it is about, cost, hours, visitors a day, usual ticket, what is shown
const EVENTS := {
	"auto": ["Автосалон", "Машины и мотоциклы вашей марки", 260000, 48.0, 5200, 24, ["car", "moto", "bus", "truck"]],
	"air": ["Авиасалон", "Самолёты вашей марки", 230000, 48.0, 3900, 32, ["plane"]],
	"sea": ["Выставка яхт", "Катера и яхты вашей марки", 230000, 48.0, 3600, 34, ["boat", "yacht"]],
	"tech": ["Технологическая неделя", "Роботы, гаджеты и открытия ваших компаний", 250000, 60.0, 4300, 26, []],
	"launch": ["Премьера модели", "Весь вечер одной модели: её начнут покупать чаще", 110000, 18.0, 5600, 20, ["car", "moto", "bus", "truck", "plane", "boat", "yacht"]],
	"forum": ["Международный бизнес-форум", "Дорогие билеты, важные гости, выгодные заказы", 270000, 36.0, 1300, 160, []],
}
const ORDER := ["auto", "air", "sea", "tech", "launch", "forum"]
const LEVELS := [["Павильон", 0, 1.0, 6], ["Большой павильон", 3200000, 1.7, 10], ["Мировой выставочный центр", 7500000, 2.8, 14]]
const ADS := [["Без рекламы", 0, 0.8], ["Афиши и радио", 60000, 1.0], ["Телевидение", 180000, 1.3], ["Реклама по всему миру", 450000, 1.7]]
const WAGE := 210
const HYPE := 5.0          # days a shown model sells better

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("expo"):
		Game.life["expo"] = {}
	var s: Dictionary = Game.life["expo"]
	for k: Array in [["name", ""], ["lv", 0], ["men", 6], ["paid", 0], ["now", {}], ["past", []], ["fame", 15.0], ["hype", {}], ["day", {}], ["last", {}], ["total", 0], ["n", 0]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("expo") and String(st()["name"]) != ""

static func title() -> String:
	return String(st()["name"]) if has() else "Экспоцентр"

static func _zero() -> Dictionary:
	return {"rev": 0.0, "up": 0.0, "guests": 0.0}

static func found(nm: String) -> String:
	if has():
		return "Выставочный центр уже ваш."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(PRICE, "Выставочный центр «%s»" % t):
		return "Нужно $%s." % Life.fmt(PRICE)
	var s := st()
	s["name"] = t
	s["paid"] = PRICE
	s["day"] = _zero()
	rev += 1
	Progress.add_xp(300, "biz")
	PhoneData.message("biz", "Выставочный центр «%s» открыт! Объявите первую выставку: телефон → «Империя»." % t)
	return ""

static func enlarge() -> String:
	if not has():
		return "Сначала купите выставочный центр."
	var n := int(st()["lv"]) + 1
	if n >= LEVELS.size():
		return "Лучше уже некуда."
	if not Game.spend(int(LEVELS[n][1]), String(LEVELS[n][0])):
		return "Нужно $%s." % Life.fmt(int(LEVELS[n][1]))
	st()["lv"] = n
	st()["paid"] = int(st()["paid"]) + int(LEVELS[n][1])
	rev += 1
	return ""

static func hire(n: int) -> void:
	st()["men"] = clampi(int(st()["men"]) + n, 0, 40)
	rev += 1

# ------------------------------------------------------------------ what can be shown
## [[id, name, kind]…] the player's own models that suit an event
static func shown(ev: String) -> Array:
	var out := []
	var kinds: Array = EVENTS[ev][6]
	if "car" in kinds:
		for m: Dictionary in AutoBrand.models():
			out.append([String(m["id"]), String(m["name"]), "car"])
	for q: Dictionary in Atelier.models():
		if String(q["kind"]) in kinds:
			out.append([String(q["id"]), String(q["name"]), String(q["kind"])])
	return out

static func room() -> int:
	return int(LEVELS[int(st()["lv"])][3])

static func running() -> bool:
	return has() and not (st()["now"] as Dictionary).is_empty()

static func why_not(ev: String) -> String:
	if not has():
		return "Сначала купите выставочный центр."
	if running():
		return "Сейчас уже идёт выставка."
	if ev in ["auto", "air", "sea", "launch"] and shown(ev).is_empty():
		return "Нечего показать: сначала создайте такую модель."
	if ev == "tech" and Works.techs().is_empty() and not Robo.has():
		return "Нужны открытия исследовательского центра или завод роботов."
	return ""

static func hold(ev: String, ads: int, fee: int, star := "") -> String:
	var e := why_not(ev)
	if e != "":
		return e
	if ev == "launch":
		if not shown(ev).any(func(m: Array) -> bool: return String(m[0]) == star):
			return "Выберите модель для премьеры."
	var c := int(EVENTS[ev][2]) + int(ADS[ads][1])
	if not Game.spend(c, String(EVENTS[ev][0])):
		return "Нужно $%s." % Life.fmt(c)
	var ids := [star] if ev == "launch" else shown(ev).slice(-room()).map(func(m: Array) -> String: return m[0])
	st()["now"] = {"k": ev, "ads": ads, "fee": clampi(fee, 5, 400), "left": float(EVENTS[ev][3]), "ids": ids, "guests": 0.0, "rev": 0.0, "cost": c, "talk": 0}
	rev += 1
	Progress.add_xp(100, "biz")
	PhoneData.message("biz", "%s в центре «%s» открыта! Приходите и проведите презентацию сами: гостей станет больше." % [Lang.t(String(EVENTS[ev][0])), title()])
	return ""

# ------------------------------------------------------------------ guests and money
## how good the show is: 0.5 … 2
static func quality() -> float:
	var n: Dictionary = st()["now"]
	if n.is_empty():
		return 0.0
	var q := 0.7 + float(st()["fame"]) / 130.0
	match String(n["k"]):
		"auto", "air", "sea": q += minf((n["ids"] as Array).size(), 8) * 0.075
		"tech": q += minf(Works.techs().size() * 0.03, 0.4) + (0.15 if Robo.has() else 0.0)
		"launch": q += AutoBrand.rep() / 250.0
		"forum": q += minf(Firm.books().size() * 0.04, 0.35)
	return q + float(n["talk"]) * 0.12

## visitors a day
static func guests() -> float:
	var n: Dictionary = st()["now"]
	if n.is_empty():
		return 0.0
	var e: Array = EVENTS[n["k"]]
	var price := clampf(1.7 - 0.7 * float(n["fee"]) / float(e[5]), 0.04, 1.45)
	var men := clampf(float(st()["men"]) / (4.0 + int(st()["lv"]) * 4.0), 0.35, 1.0)
	return Regions.k("metro") * float(e[4]) * float(LEVELS[int(st()["lv"])][2]) * float(ADS[int(n["ads"])][2]) * quality() * price * (0.6 + 0.4 * men)

## what the stands let to other firms bring a day
static func stands() -> float:
	return guests() * 5.5

static func upkeep() -> int:
	return 4200 + int(st()["lv"]) * 3800 + int(st()["men"]) * WAGE if has() else 0

static func tick(h: float) -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	d["up"] = float(d["up"]) + upkeep() * h / 24.0
	for id: String in (s["hype"] as Dictionary).keys():
		s["hype"][id] = float(s["hype"][id]) - h / 24.0
		if float(s["hype"][id]) <= 0.0:
			(s["hype"] as Dictionary).erase(id)
	var n: Dictionary = s["now"]
	if n.is_empty():
		return
	var t := minf(h, float(n["left"]))
	var g := guests() * t / 24.0
	var r := g * float(n["fee"]) + stands() * t / 24.0
	n["guests"] = float(n["guests"]) + g
	n["rev"] = float(n["rev"]) + r
	d["rev"] = float(d["rev"]) + r
	d["guests"] = float(d["guests"]) + g
	n["left"] = float(n["left"]) - t
	if float(n["left"]) <= 0.0:
		_finish()

static func _finish() -> void:
	var s := st()
	var n: Dictionary = s["now"]
	var ev := String(n["k"])
	var q := quality()
	s["now"] = {}
	s["n"] = int(s["n"]) + 1
	s["fame"] = clampf(float(s["fame"]) + q * 4.0, 0.0, 100.0)
	for id: String in n["ids"]:
		s["hype"][id] = HYPE * (2.0 if ev == "launch" else 1.0)
	if ev in ["auto", "air", "sea", "launch"]:
		AutoBrand.add_rep(q * 2.0)
	if ev == "forum" and Robo.has():
		Robo.st()["fame"] = minf(float(Robo.st()["fame"]) + 10.0, 100.0)
	(s["past"] as Array).push_front({"k": ev, "day": Game.day, "guests": int(float(n["guests"])), "rev": int(float(n["rev"])), "cost": int(n["cost"])})
	if (s["past"] as Array).size() > 12:
		(s["past"] as Array).resize(12)
	rev += 1
	Progress.count("expo_events")
	Progress.add_xp(150, "biz")
	PhoneData.message("biz", "%s закрыта: гостей %s, выручка $%s при затратах $%s." % [Lang.t(String(EVENTS[ev][0])), Life.fmt(int(float(n["guests"]))), Life.fmt(int(float(n["rev"]))), Life.fmt(int(n["cost"]))])

static func daily() -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	var p := int(float(d["rev"]) - float(d["up"]))
	s["last"] = {"rev": int(float(d["rev"])), "up": int(float(d["up"])), "guests": int(float(d["guests"])), "profit": p}
	s["total"] = int(s["total"]) + p
	s["day"] = _zero()
	if p > 0:
		Bank.credit(p, "Прибыль: " + title())
		Progress.count("biz_profit", p)
	elif p < 0:
		Game.charge(-p, "Расходы: " + title())

## a model that has been shown sells better for some days
static func hype(id: String) -> float:
	if not Game.life.has("expo"):
		return 1.0
	return 1.5 if float((st()["hype"] as Dictionary).get(id, 0.0)) > 0.0 else 1.0

static func book() -> Array:
	return [["Выставочный центр «%s»" % title(), 1, int(st()["men"]), int((st()["last"] as Dictionary).get("profit", 0))]] if has() else []

static func worth() -> int:
	return int(int(st()["paid"]) * 0.8) if has() else 0

# ------------------------------------------------------------------ the speech of the player on the stage
## what the public wants to hear, what can be said; the right answer is always the first
const MOODS := [
	["Зал шепчется: «Сколько же это стоит?»", ["Рассказать о честной цене и гарантии", "Показать график мощности", "Рассказать анекдот"]],
	["Журналисты спрашивают про природу.", ["Рассказать об электрических моделях и чистом производстве", "Пообещать мотор погромче", "Сменить тему"]],
	["Дети в первом ряду скучают.", ["Включить свет, музыку и показать модель вживую", "Прочитать таблицу характеристик", "Попросить тишины"]],
	["Инженеры хотят подробностей.", ["Рассказать о материалах и испытаниях", "Сказать, что это секрет", "Показать только рекламный ролик"]],
	["Банкиры смотрят на часы.", ["Коротко назвать прибыль и планы", "Начать историю с детства", "Пригласить их потанцевать"]],
	["Гости издалека не понимают шуток.", ["Говорить просто и показывать картинки", "Шутить ещё быстрее", "Говорить громче"]],
]

static func said(right: int) -> void:
	var n: Dictionary = st()["now"]
	if n.is_empty():
		return
	n["talk"] = maxi(int(n["talk"]), right)
	st()["fame"] = minf(float(st()["fame"]) + right, 100.0)
	rev += 1
	Progress.add_xp(right * 25, "biz")
