class_name TvShow
extends RefCounted
## The player's television: four slots of the day are filled with programmes, every programme has its best hour, viewers get
## tired of what they see too often. Viewers bring advertisers. The channel also helps the rest: own films are shown at
## night, own enterprises are advertised, their name shines on the big screens of the city.

const SLOTS := [["morning", "Утро", 0.7], ["day", "День", 0.55], ["evening", "Вечер", 1.4], ["night", "Ночь", 0.8]]
## name, money a day, how well it goes in the morning, by day, in the evening, at night; part of the building that is needed
const SHOWS := {
	"news": ["Новости города", 6000, [1.2, 0.8, 1.0, 0.5], ""], "cook": ["Кухня у моря", 4000, [1.0, 1.1, 0.6, 0.3], ""], "series": ["Сериал «Залив»", 14000, [0.6, 1.2, 1.2, 0.8], ""],
	"kids": ["Мультфильмы", 5000, [1.3, 0.9, 0.4, 0.1], ""], "show": ["Вечернее шоу", 18000, [0.4, 0.6, 1.7, 1.1], "show"], "quiz": ["Викторина", 9000, [0.5, 1.0, 1.3, 0.5], "show"],
	"sport": ["Спорт", 12000, [0.7, 0.9, 1.4, 0.9], "sport"], "race": ["Гонки в прямом эфире", 15000, [0.4, 0.8, 1.3, 1.2], "sport"], "film": ["Кино", 11000, [0.3, 0.6, 1.1, 1.5], ""],
	"shop": ["Магазин на диване", 0, [0.3, 0.4, 0.2, 0.3], ""]}
const GRID := {"morning": "news", "day": "cook", "evening": "series", "night": "film"}
const TIRED := 0.045          # so much is lost every day the same programme runs in the same slot
const VIEWER := 0.078         # dollars from the advertisers for one viewer

static func st(b: Dictionary) -> Dictionary:
	if not b.has("tv"):
		b["tv"] = {"grid": GRID.duplicate(), "since": {}, "peak": 0}
	return b["tv"]

static func pick(id: String, slot: String, show: String) -> String:
	var b := Firm.rec(id)
	var need := String(SHOWS[show][3])
	if need != "" and Firm.part(b, need) == 0:
		return "Нужно построить: %s." % Firm.PARTS["tv"][need][0]
	var s := st(b)
	if String(s["grid"][slot]) != show:
		s["grid"][slot] = show
		(s["since"] as Dictionary)[slot] = Game.day
	return ""

## 1 is an ordinary programme at an ordinary hour
static func rating(b: Dictionary, k: int) -> float:
	var s := st(b)
	var slot: Array = SLOTS[k]
	var show := String(s["grid"][slot[0]])
	var r := float((SHOWS[show][2] as Array)[k])
	r *= maxf(1.0 - TIRED * (Game.day - int((s["since"] as Dictionary).get(slot[0], Game.day))), 0.45)
	if show == "film":
		r *= 1.0 + 0.6 * best_film() / 100.0
	elif show == "race" and not (Game.life["race"].get("cars", []) as Array).is_empty():
		r *= 1.1
	elif show == "news":
		r *= 1.0 + 0.03 * mini((Firm.st()["log"] as Array).size(), 8)
	return r

## the best film of the player's studio
static func best_film() -> float:
	var q := 0.0
	for id: String in Firm.owned():
		var b := Firm.rec(id)
		if String(b["kind"]) == "film" and b.has("works"):
			for d: Dictionary in b["works"]["done"]:
				q = maxf(q, float(d["q"]))
	return q

static func viewers(b: Dictionary, k: int) -> int:
	var n := 210000.0 * rating(b, k) * float(SLOTS[k][2])
	n *= lerpf(0.45, 1.5, clampf(float(b["rep"]) / 100.0, 0.0, 1.0)) * clampf(Firm.service(b), 0.3, 1.15)
	n *= (1.3 if Firm.part(b, "sat") > 0 else 1.0) * (1.12 if Firm.part(b, "screens") > 0 else 1.0) * (1.0 + Works.boost("tv"))
	return int(n)

static func all_viewers(b: Dictionary) -> int:
	var n := 0
	for k in 4:
		n += viewers(b, k)
	return n

static func spending(b: Dictionary) -> int:
	var c := 0
	for sl: Array in SLOTS:
		c += int(SHOWS[st(b)["grid"][sl[0]]][1])
	return c

## money of the advertisers a day, the programmes paid
static func income(b: Dictionary) -> float:
	var t := 0.0
	for k in 4:
		t += viewers(b, k) * VIEWER * (1.35 if String(st(b)["grid"][SLOTS[k][0]]) == "shop" else 1.0)
	return t * (1.25 if Firm.part(b, "ads") > 0 else 1.0) * lerpf(1.0, float(b["price"]), 0.5) - spending(b)

static func now(b: Dictionary) -> int:
	var h := Game.time_hours
	return 0 if h >= 6.0 and h < 11.0 else (1 if h >= 11.0 and h < 17.0 else (2 if h >= 17.0 and h < 23.0 else 3))

static func board_line(id: String) -> String:
	var b := Firm.rec(id)
	if String(b.get("kind", "")) != "tv":
		return ""
	var k := now(b)
	return "В эфире: %s" % SHOWS[st(b)["grid"][SLOTS[k][0]]][0]

## more guests for everything the player owns
static func push() -> float:
	var f := 0.0
	for id: String in Firm.owned():
		var b := Firm.rec(id)
		if String(b["kind"]) == "tv":
			f = maxf(f, 0.03 + 0.05 * Firm.part(b, "ads") + 0.04 * Firm.part(b, "screens"))
	return f

# ------------------------------------------------------------------ the player in front of the camera
const TALKS := [["Ведущая: «Как вы начинали?»", ["С одной машины и большой мечты", "Не ваше дело", "Уже не помню"], 0], ["Ведущий: «Что вы дадите городу?»", ["Пока ничего", "Работу и новые парки", "Счёт за свет"], 1],
	["Ведущая: «Говорят, вы любите скорость?»", ["Обожаю нарушать правила", "Без комментариев", "Люблю — на гоночной трассе"], 2], ["Ведущий: «Ваш совет молодым?»", ["Учиться и не бояться ошибок", "Спать до обеда", "Занять денег у меня"], 0],
	["Ведущая: «Конкуренты вас боятся?»", ["Пусть дрожат!", "Мы делаем город лучше вместе", "А кто это?"], 1]]

static func interview(id: String) -> void:
	var w := GameWorld.instance
	var b := Firm.rec(id)
	if b.is_empty():
		return
	if int(b.get("talk_day", -1)) == Game.day:
		w.hud.notify("Редактор: «Одного интервью в день хватит. До завтра!»", 3.0)
		return
	var q: Array = TALKS[(Game.day * 3 + hash(id)) % TALKS.size()]
	var items := []
	for k in 3:
		items.append({"text": q[1][k], "act": func() -> void:
			w.hud.close_menu()
			b["talk_day"] = Game.day
			var good := k == int(q[2])
			w.player.play_emote("talk", 3.0)
			Progress.count("talks")
			Progress.add_rep(2 if good else -1)
			for i: String in Firm.owned():
				var f := Firm.rec(i)
				f["rep"] = clampf(float(f["rep"]) + (1.5 if good else -1.0), 5.0, 100.0)
			w.hud.notify("Весь город смотрел! Репутация выросла" if good else "Зрители недовольны ответом", 3.5)})
	w.hud.open_menu(String(q[0]), items)
