class_name NatPark
extends RefCounted
## The national park on the Island of Mists in numbers: trails, towers, camp, lodge, guides, rangers, balloon, tickets,
## visitors, the peace of nature, animals the player has photographed. Saved in Game.life["natpark"].

const ID := "wild"
const PRICE := 8000000
## trail: name, text, price, visitors a day
const TRAILS := {          # (found on the height map by nat_find: the shortest ways that are never steep)
	"whale": ["Берег кита", "От причала к ржавому киту", 0, 260],
	"village": ["Забытая деревня", "От старых домов к перевалу", 550000, 210],
	"ridge": ["Хребет радара", "По горам к станции и бункеру", 900000, 250],
}
const TORDER := ["whale", "village", "ridge"]
## part: name, text, prices of the levels, pull, spent by one visitor, a day per level
const PARTS := {
	"centre": ["Дом посетителей", "Карты, музей и кафе у причала", [700000, 1100000], 90.0, 6.0, 1500],
	"tower": ["Смотровые вышки", "Одна на каждом уровне", [300000, 340000, 380000], 60.0, 2.0, 420],
	"camp": ["Кемпинг", "Палатки, костёр и звёзды", [500000, 800000], 80.0, 9.0, 1100],
	"lodge": ["Лесной отель", "Срубы у старой деревни", [1900000, 2900000], 150.0, 24.0, 4200],
	"guide": ["Экскурсоводы", "Группы идут с проводником", [250000, 380000, 520000], 55.0, 7.0, 1300],
	"ranger": ["Лесники", "Берегут зверей и убирают тропы", [220000, 320000, 450000], 0.0, 0.0, 1200],
	"shuttle": ["Электрокары", "Возят между станциями парка", [650000], 70.0, 4.0, 1300],
	"balloon": ["Воздушный шар", "Полёт над островом", [850000], 90.0, 11.0, 1500],
}
const ORDER := ["centre", "tower", "camp", "lodge", "guide", "ranger", "shuttle", "balloon"]
## the way stations (the electric cars go between them)
const STATIONS := [["Причал", Vector2(-10368, -9110)], ["Ржавый кит", Vector2(-11330, -8990)], ["Деревня", Vector2(-11650, -9718)], ["Радар", Vector2(-10975, -10325)], ["Бункер", Vector2(-10205, -10684)]]
## animal: name, where, how many, how shy (metres)
const BEASTS := {
	"deer": ["Олень", Vector2(-10714, -9323), 4, 9.0], "fox": ["Лиса", Vector2(-11285, -9200), 2, 8.0], "bear": ["Медведь", Vector2(-11545, -10015), 1, 7.0],
	"goat": ["Горный козёл", Vector2(-10802, -10378), 3, 9.0], "turtle": ["Морская черепаха", Vector2(-11345, -8968), 2, 0.0]}
const BORDER := ["deer", "fox", "bear", "goat", "turtle"]

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("natpark"):
		Game.life["natpark"] = {}
	var s: Dictionary = Game.life["natpark"]
	for k: Array in [["name", ""], ["trails", []], ["parts", {}], ["fee", 22], ["fame", 10.0], ["calm", 90.0], ["paid", 0], ["day", {}], ["last", {}], ["total", 0], ["best", {}], ["photos", []]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("natpark") and String(st()["name"]) != ""

static func title() -> String:
	return String(st()["name"]) if has() else "Остров Туманов"

static func lv(p: String) -> int:
	return int((st()["parts"] as Dictionary).get(p, 0)) if Game.life.has("natpark") else 0

static func open(t: String) -> bool:
	return has() and t in (st()["trails"] as Array)

static func _zero() -> Dictionary:
	return {"tickets": 0.0, "more": 0.0, "up": 0.0, "guests": 0.0}

static func found(nm: String) -> String:
	if has():
		return "Парк уже ваш."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(PRICE, "Национальный парк «%s»" % t):
		return "Нужно $%s." % Life.fmt(PRICE)
	var s := st()
	s["name"] = t
	s["paid"] = PRICE
	s["day"] = _zero()
	s["trails"] = ["whale"]
	s["parts"] = {"centre": 1}
	rev += 1
	Progress.add_xp(400, "biz")
	PhoneData.message("biz", "Остров Туманов под вашей защитой! В парке «%s» открыта первая тропа, «Берег кита»." % t)
	return ""

static func _pay(c: int, what: String) -> bool:
	if not Game.spend(c, what):
		return false
	st()["paid"] = int(st()["paid"]) + c
	rev += 1
	Progress.add_xp(80, "biz")
	return true

static func lay(t: String) -> String:
	if not has():
		return "Сначала купите парк."
	if open(t):
		return "Эта тропа уже открыта."
	if not _pay(int(TRAILS[t][2]), "Тропа"):
		return "Нужно $%s." % Life.fmt(int(TRAILS[t][2]))
	(st()["trails"] as Array).append(t)
	return ""

static func build(p: String) -> String:
	if not has():
		return "Сначала купите парк."
	var l: Array = PARTS[p][2]
	if lv(p) >= l.size():
		return "Лучше уже некуда."
	if not _pay(int(l[lv(p)]), String(PARTS[p][0])):
		return "Нужно $%s." % Life.fmt(int(l[lv(p)]))
	st()["parts"][p] = lv(p) + 1
	return ""

static func set_fee(v: int) -> void:
	st()["fee"] = clampi(v, 5, 120)
	rev += 1

# ------------------------------------------------------------------ visitors
static func fair() -> float:
	var n := 0
	for p: String in ORDER:
		n += lv(p)
	return 16.0 + (st()["trails"] as Array).size() * 6.0 + n * 1.5 + (st()["photos"] as Array).size()

static func guests() -> float:
	if not has():
		return 0.0
	var s := 0.0
	for t: String in st()["trails"]:
		s += float(TRAILS[t][3])
	for p: String in ORDER:
		s += float(PARTS[p][3]) * lv(p)
	var season: float = {"summer": 1.2, "autumn": 1.0, "winter": 0.55, "spring": 1.05}[Season.now()]
	return s * Regions.k("tropic") * season * clampf(1.7 - 0.82 * float(st()["fee"]) / fair(), 0.03, 1.35) * (0.7 + float(st()["fame"]) / 120.0) * (0.45 + float(st()["calm"]) / 180.0) * 0.95

static func tickets() -> float:
	return guests() * float(st()["fee"])

static func more() -> float:
	var s := 0.0
	for p: String in ORDER:
		s += float(PARTS[p][4]) * [0.0, 1.0, 1.5, 1.9][lv(p)]
	return guests() * s

static func upkeep() -> int:
	if not has():
		return 0
	var s := 2600 + (st()["trails"] as Array).size() * 700
	for p: String in ORDER:
		s += int(PARTS[p][5]) * lv(p)
	return s

static func net() -> int:
	return int(tickets() + more()) - upkeep()

## where the peace of the forest is heading: crowds disturb it, rangers look after it
static func calm_goal() -> float:
	return clampf(100.0 - guests() / 28.0 + lv("ranger") * 18.0, 5.0, 100.0)

static func tick(h: float) -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	d["tickets"] = float(d["tickets"]) + tickets() * h / 24.0
	d["more"] = float(d["more"]) + more() * h / 24.0
	d["up"] = float(d["up"]) + upkeep() * h / 24.0
	d["guests"] = float(d["guests"]) + guests() * h / 24.0
	s["calm"] = move_toward(float(s["calm"]), calm_goal(), 0.35 * h)
	s["fame"] = move_toward(float(s["fame"]), 12.0 + (s["trails"] as Array).size() * 10.0 + (s["photos"] as Array).size() * 7.0 + lv("centre") * 8.0, 0.12 * h)

static func daily() -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	var p := int(float(d["tickets"]) + float(d["more"]) - float(d["up"]))
	s["last"] = {"guests": int(float(d["guests"])), "tickets": int(float(d["tickets"])), "more": int(float(d["more"])), "up": int(float(d["up"])), "profit": p}
	s["total"] = int(s["total"]) + p
	s["day"] = _zero()
	if p > 0:
		Bank.credit(p, "Прибыль: " + title())
		Progress.count("biz_profit", p)
		Progress.add_xp(15 + mini(p / 400, 120), "biz")
	elif p < 0:
		Game.charge(-p, "Убыток: " + title())
	PhoneData.message("biz", "Парк «%s»: гостей %d, итог дня %s$%s.%s" % [title(), int(s["last"]["guests"]), "+" if p >= 0 else "−", Life.fmt(absi(p)), (" " + Lang.t("Звери прячутся: нужны лесники.")) if float(s["calm"]) < 45.0 else ""])

static func book() -> Array:
	var n := 6
	for p: String in ORDER:
		n += lv(p) * 5
	return [["Национальный парк «%s»" % title(), 1, n, int((st()["last"] as Dictionary).get("profit", 0))]] if has() else []

static func worth() -> int:
	return int(int(st()["paid"]) * 0.8) if has() else 0

# ------------------------------------------------------------------ the trails on the ground
static var _way := {}

static func way(t: String) -> PackedVector2Array:
	if not _way.has(t):
		var c := Curve2D.new()
		var a: Array = NatWays.WAYS[t]
		for i in a.size() / 2:
			c.add_point(Vector2(a[i * 2], a[i * 2 + 1]))
		_way[t] = c.tessellate_even_length(2, 14.0)
	return _way[t]

static func length(t: String) -> float:
	var s := 0.0
	var w := way(t)
	for i in w.size() - 1:
		s += w[i].distance_to(w[i + 1])
	return s

## no tree stands on a trail
static func on_trail(p: Vector2) -> bool:
	for t: String in TORDER:
		var w := way(t)
		for i in w.size() - 1:
			if absf(w[i].x - p.x) < 60.0 and Geometry2D.get_closest_point_to_segment(p, w[i], w[i + 1]).distance_to(p) < 3.2:
				return true
	return false

static func point(t: String, s: float) -> Vector2:
	var w := way(t)
	for i in w.size() - 1:
		var l := w[i].distance_to(w[i + 1])
		if s <= l or i == w.size() - 2:
			return w[i].lerp(w[i + 1], clampf(s / maxf(l, 0.01), 0.0, 1.0))
		s -= l
	return w[0]

static func walked(t: String, secs: float) -> Dictionary:
	var b: Dictionary = st()["best"]
	var first := not b.has(t)
	var rec := first or secs < float(b[t])
	if rec:
		b[t] = snappedf(secs, 0.1)
	Progress.count("park_walks")
	Progress.add_xp(60 if first else 25, "fun")
	Game.heal(60.0)
	if first:
		st()["fame"] = minf(float(st()["fame"]) + 3.0, 100.0)
	return {"first": first, "rec": rec}

static func photo(b: String) -> bool:
	if b in (st()["photos"] as Array):
		return false
	(st()["photos"] as Array).append(b)
	Progress.count("park_photos")
	Progress.add_xp(50, "fun")
	rev += 1
	return true
