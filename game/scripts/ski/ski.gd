class_name Ski
extends RefCounted
## The ski resort on the White Mountain in numbers: the land, runs, lifts, hotel, restaurant, rental, snow guns, tickets,
## guests, competitions, records. Saved in Game.life["ski"]. SkiWorld shows it, SkiRun is the way down.

const ID := "frost"
const C := Vector2(-5900, -9700)
const PRICE := 15000000
## runs: name, colour of the sign, half width, places from the top to the bottom (from C), price, guests a day it draws, lift, seconds for gold
const RUNS := {
	"green": ["Зайчик", "зелёная", 17.0, [Vector2(105, -205), Vector2(270, -110), Vector2(330, 60), Vector2(210, 220), Vector2(90, 360), Vector2(50, 500)], 900000, 420, "chair", 57.0],
	"blue": ["Панорама", "синяя", 16.0, [Vector2(-40, -395), Vector2(-210, -280), Vector2(-330, -80), Vector2(-270, 130), Vector2(-140, 320), Vector2(-60, 500)], 1500000, 300, "gondola", 62.0],
	"red": ["Комета", "красная", 15.0, [Vector2(35, -390), Vector2(52, -250), Vector2(40, -80), Vector2(95, 120), Vector2(50, 310), Vector2(15, 500)], 2100000, 330, "gondola", 49.0],
	"black": ["Обрыв", "чёрная", 13.0, [Vector2(-10, -400), Vector2(-70, -170), Vector2(-100, 80), Vector2(-70, 300), Vector2(-20, 500)], 2600000, 260, "gondola", 48.0],
	"park": ["Трамплины", "парк", 18.0, [Vector2(-540, -20), Vector2(-425, 118), Vector2(-315, 280), Vector2(-160, 490)], 1800000, 280, "drag", 48.0],
}
const RORDER := ["green", "blue", "red", "black", "park"]
## lifts: name, from, to (from C), price, people an hour, seconds up
const LIFTS := {
	"chair": ["Кресельный подъёмник", Vector2(175, 505), Vector2(105, -175), 2400000, 900, 46.0],
	"gondola": ["Гондольная дорога", Vector2(-25, 515), Vector2(5, -372), 5200000, 1700, 50.0],
	"drag": ["Бугельный подъёмник", Vector2(-232, 505), Vector2(-566, 0), 1300000, 600, 40.0],
}
const LORDER := ["chair", "gondola", "drag"]
## houses: name, text, price of levels, income per guest that uses it, how many of 100 guests do, upkeep a day per level
const HOUSES := {
	"hotel": ["Отель «Белая гора»", "Туристы остаются на ночь", [4200000, 5200000, 7800000], 95.0, [22, 38, 55], 7000],
	"food": ["Ресторан", "Горячий суп и глинтвейн с видом на трассы", [1500000, 1800000, 2600000], 19.0, [45, 65, 85], 3200],
	"rent": ["Прокат", "Лыжи, доски, шлемы", [900000, 1100000, 1500000], 26.0, [40, 55, 65], 1800],
	"guns": ["Снежные пушки", "Снег лежит и летом", [1600000, 2200000, 3000000], 0.0, [0, 0, 0], 3800],
	"light": ["Освещение трасс", "Катаются и вечером", [1200000, 1500000, 2000000], 0.0, [0, 0, 0], 1500],
}
const HORDER := ["hotel", "food", "rent", "guns", "light"]
const CUP := 90000

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("ski"):
		Game.life["ski"] = {}
	var s: Dictionary = Game.life["ski"]
	for k: Array in [["name", ""], ["runs", []], ["lifts", []], ["houses", {}], ["fee", 45], ["fame", 10.0], ["paid", 0], ["day", {}], ["last", {}], ["total", 0], ["best", {}], ["cup", -99], ["skis", -1]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("ski") and String(st()["name"]) != ""

static func title() -> String:
	return String(st()["name"]) if has() else "Белая гора"

static func _zero() -> Dictionary:
	return {"tickets": 0.0, "houses": 0.0, "cup": 0.0, "up": 0.0, "guests": 0.0}

static func found(nm: String) -> String:
	if has():
		return "Курорт уже ваш."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(PRICE, "Горная территория «%s»" % t):
		return "Нужно $%s." % Life.fmt(PRICE)
	var s := st()
	s["name"] = t
	s["paid"] = PRICE
	s["day"] = _zero()
	s["runs"] = ["green"]
	s["lifts"] = ["drag"] if false else ["chair"]
	rev += 1
	Progress.add_xp(400, "biz")
	PhoneData.message("biz", "Горы ваши! Трасса «Зайчик» и кресельный подъёмник уже работают. Стройте новые трассы, отель и прокат. Курорт «%s»." % t)
	return ""

static func run_open(r: String) -> bool:
	return (st()["runs"] as Array).has(r) and (st()["lifts"] as Array).has(RUNS[r][6])

static func open_runs() -> Array:
	return RORDER.filter(run_open)

static func lv(h: String) -> int:
	return int((st()["houses"] as Dictionary).get(h, 0))

static func build_run(r: String) -> String:
	if not has():
		return "Сначала купите горы."
	if (st()["runs"] as Array).has(r):
		return "Эта трасса уже есть."
	if not Game.spend(int(RUNS[r][4]), "Трасса «%s»" % Lang.t(String(RUNS[r][0]))):
		return "Нужно $%s." % Life.fmt(int(RUNS[r][4]))
	(st()["runs"] as Array).append(r)
	st()["paid"] = int(st()["paid"]) + int(RUNS[r][4])
	rev += 1
	Progress.add_xp(120, "biz")
	return ""

static func build_lift(l: String) -> String:
	if not has():
		return "Сначала купите горы."
	if (st()["lifts"] as Array).has(l):
		return "Этот подъёмник уже есть."
	if not Game.spend(int(LIFTS[l][3]), String(LIFTS[l][0])):
		return "Нужно $%s." % Life.fmt(int(LIFTS[l][3]))
	(st()["lifts"] as Array).append(l)
	st()["paid"] = int(st()["paid"]) + int(LIFTS[l][3])
	rev += 1
	Progress.add_xp(120, "biz")
	return ""

static func build_house(h: String) -> String:
	if not has():
		return "Сначала купите горы."
	if lv(h) >= 3:
		return "Лучше уже некуда."
	var c := int(HOUSES[h][2][lv(h)])
	if not Game.spend(c, String(HOUSES[h][0])):
		return "Нужно $%s." % Life.fmt(c)
	st()["houses"][h] = lv(h) + 1
	st()["paid"] = int(st()["paid"]) + c
	rev += 1
	Progress.add_xp(100, "biz")
	return ""

static func set_fee(f: int) -> void:
	st()["fee"] = clampi(f, 10, 150)
	rev += 1

# ------------------------------------------------------------------ guests and money
static func season() -> float:
	var k: float = {"winter": 1.25, "autumn": 0.8, "spring": 0.85, "summer": 0.6}[Season.now()]
	return minf(k + 0.17 * lv("guns") * (1.25 - k) / 0.55, 1.3) if k < 1.2 else k

## guests a day
static func guests() -> float:
	if not has():
		return 0.0
	var pull := 0.0
	for r: String in open_runs():
		pull += float(RUNS[r][5])
	if pull <= 0.0:
		return 0.0
	var room := 0.0
	for l: String in st()["lifts"]:
		room += float(LIFTS[l][4]) * 2.2
	var fair := 38.0 + open_runs().size() * 9.0
	var price := clampf(1.55 - float(st()["fee"]) / fair * 0.62, 0.05, 1.35)
	var g := pull * season() * price * (0.75 + float(st()["fame"]) / 130.0) * (1.0 + 0.1 * lv("light") + 0.07 * lv("rent") + 0.09 * lv("food") + 0.12 * lv("hotel"))
	return minf(g * Regions.k("snow"), room)

static func tickets() -> float:
	return guests() * float(st()["fee"])

static func houses() -> float:
	var s := 0.0
	for h: String in HORDER:
		if lv(h) > 0:
			s += guests() * float(HOUSES[h][4][lv(h) - 1]) / 100.0 * float(HOUSES[h][3])
	return s

static func upkeep() -> int:
	if not has():
		return 0
	var s := 2000 + (st()["runs"] as Array).size() * 1500 + (st()["lifts"] as Array).size() * 3400
	for h: String in HORDER:
		s += int(HOUSES[h][5]) * lv(h)
	return s

static func net() -> int:
	return int(tickets() + houses()) - upkeep()

## a competition: once in three days, brings guests and fame
static func can_cup() -> String:
	if not has():
		return "Сначала купите горы."
	if open_runs().size() < 2:
		return "Для соревнований нужны хотя бы две открытые трассы."
	if Game.day - int(st()["cup"]) < 3:
		return "Следующие соревнования — через %d дн." % (3 - Game.day + int(st()["cup"]))
	return ""

static func hold_cup() -> String:
	var e := can_cup()
	if e != "":
		return e
	if not Game.spend(CUP, "Соревнования на курорте"):
		return "Нужно $%s." % Life.fmt(CUP)
	var s := st()
	s["cup"] = Game.day
	var got := int((guests() * 1.6 + 400.0) * (float(s["fee"]) * 1.4 + 30.0))
	s["day"]["cup"] = float(s["day"]["cup"]) + got
	s["fame"] = minf(float(s["fame"]) + 6.0, 100.0)
	rev += 1
	Progress.add_xp(150, "biz")
	Progress.count("ski_cups")
	PhoneData.message("biz", "Соревнования на курорте «%s» прошли! Зрители принесли $%s, о курорте говорят." % [title(), Life.fmt(got)])
	return ""

## is today a competition day (the player may take part)
static func cup_today() -> bool:
	return has() and int(st()["cup"]) == Game.day

static func tick(h: float) -> void:
	if not has():
		return
	var d: Dictionary = st()["day"]
	d["tickets"] = float(d["tickets"]) + tickets() * h / 24.0
	d["houses"] = float(d["houses"]) + houses() * h / 24.0
	d["up"] = float(d["up"]) + upkeep() * h / 24.0
	d["guests"] = float(d["guests"]) + guests() * h / 24.0
	st()["fame"] = move_toward(float(st()["fame"]), 25.0 + open_runs().size() * 9.0 + (lv("hotel") + lv("food") + lv("rent")) * 3.0, 0.12 * h)

static func daily() -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	var p := int(float(d["tickets"]) + float(d["houses"]) + float(d["cup"]) - float(d["up"]))
	s["last"] = {"guests": int(float(d["guests"])), "tickets": int(float(d["tickets"])), "houses": int(float(d["houses"])), "cup": int(float(d["cup"])), "up": int(float(d["up"])), "profit": p}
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
	var n := 6 + (st()["lifts"] as Array).size() * 5 + (lv("hotel") + lv("food") + lv("rent")) * 9 if has() else 0
	return [["Горнолыжный курорт «%s»" % title(), 1, n, int((st()["last"] as Dictionary).get("profit", 0))]] if has() else []

static func worth() -> int:
	return int(int(st()["paid"]) * 0.8) if has() else 0

# ------------------------------------------------------------------ the ground
static var _way := {}

## a run as a smooth line of points every few metres
static func way(r: String) -> PackedVector2Array:
	if not _way.has(r):
		var c := Curve2D.new()
		var p: Array = RUNS[r][3]
		for i in p.size():
			var a: Vector2 = p[maxi(i - 1, 0)]
			var b: Vector2 = p[mini(i + 1, p.size() - 1)]
			var t := (b - a) * 0.17
			c.add_point(C + (p[i] as Vector2), -t, t)
		_way[r] = c.tessellate_even_length(5, 6.0)
	return _way[r]

static func length(r: String) -> float:
	var w := way(r)
	var s := 0.0
	for i in w.size() - 1:
		s += w[i].distance_to(w[i + 1])
	return s

## [metres down the run, metres beside its middle] of a place
static func at(r: String, p: Vector2) -> Array:
	var w := way(r)
	var best := 1e12
	var s := 0.0
	var out := 0.0
	for i in w.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, w[i], w[i + 1])
		var d := q.distance_squared_to(p)
		if d < best:
			best = d
			out = s + q.distance_to(w[i])
		s += w[i].distance_to(w[i + 1])
	return [out, sqrt(best)]

static func point(r: String, s: float) -> Array:
	var w := way(r)
	for i in w.size() - 1:
		var l := w[i].distance_to(w[i + 1])
		if s <= l or i == w.size() - 2:
			return [w[i].lerp(w[i + 1], clampf(s / maxf(l, 0.01), 0.0, 1.0)), (w[i + 1] - w[i]).normalized()]
		s -= l
	return [w[0], Vector2(0, 1)]

## no tree grows on a run or under a lift (whether it is built or not: the glades have always been there)
static func on_run(p: Vector2) -> bool:
	for r: String in RORDER:
		if float(at(r, p)[1]) < float(RUNS[r][2]) + 5.0:
			return true
	for l: String in LORDER:
		var a: Vector2 = C + (LIFTS[l][1] as Vector2)
		var b: Vector2 = C + (LIFTS[l][2] as Vector2)
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 9.0:
			return true
	return false

## the ramps of the park: [metres down the run, metres to the side, height]
const KICKERS := [[110.0, -5.0, 1.7], [190.0, 5.0, 2.1], [285.0, 0.0, 2.6], [385.0, -4.0, 2.2]]
const KLONG := 9.0

static func ground(gen: WorldGen, x: float, z: float) -> float:
	var y := gen.surface_at(x, z)
	if x < C.x - 120.0 and run_open("park"):
		var q := at("park", Vector2(x, z))
		for k: Array in KICKERS:
			var s := float(q[0]) - float(k[0])
			if s > 0.0 and s < KLONG:
				var c := point("park", float(q[0]))
				var side := (Vector2(x, z) - (c[0] as Vector2)).dot(Vector2(-(c[1] as Vector2).y, (c[1] as Vector2).x))
				if absf(side - float(k[1])) < 3.0:
					y += float(k[2]) * pow(s / KLONG, 1.5)
	return y

# ------------------------------------------------------------------ the player's own runs
static func gold(r: String) -> float:
	return float(RUNS[r][7])

## medal for a time: 3 gold, 2 silver, 1 bronze, 0 none
static func medal(r: String, t: float) -> int:
	var g := gold(r)
	return 3 if t <= g else (2 if t <= g * 1.18 else (1 if t <= g * 1.45 else 0))

static func done(r: String, t: float) -> Dictionary:
	var b: Dictionary = st()["best"]
	var old := float(b.get(r, 9999.0))
	var rec := t < old
	if rec:
		b[r] = snappedf(t, 0.01)
	Progress.count("ski_runs")
	var m := medal(r, t)
	if m == 3 and medal(r, old) < 3:
		Progress.count("ski_gold")
	var prize := 0
	Progress.add_xp(15 + 20 * m, "fun")
	if cup_today() and m > 0:
		prize = [0, 15000, 40000, 100000][m]
		Bank.credit(prize, "Приз соревнований")
	return {"rec": rec, "old": old, "medal": m, "prize": prize}
