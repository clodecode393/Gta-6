class_name Regions
extends RefCounted
## The five regions of the world: each with its climate, places worth seeing, enterprises, a level of development the player
## can pay for (roads, hotels, advertising: everything he owns there earns more), a festival now and then and a quick way
## there. Saved in Game.life["regions"].

## id: name, climate, what it lives on, where one arrives, colour
const LIST := {
	"metro": ["Большой Сан-Мирадо", "Мягкий климат, четыре времени года", "Небоскрёбы, метро, скоростные поезда, аэропорт", Vector2(-2435, 1955), "4aa3ff"],
	"tropic": ["Тропические острова", "Тепло круглый год, снега не бывает", "Пляжи, джунгли, курорты, яхты", Vector2(-6600, 11600), "1fbf9f"],
	"snow": ["Снежные горы", "Снег лежит всегда, бывают метели", "Лыжи, горный городок, зимняя дорога", Vector2(-5900, -8780), "b9d8f2"],
	"desert": ["Пустыня", "Сухо и жарко, ветер с песком", "Автодром, полигон, каньоны, Пуэбло-Секо", Vector2(-3700, 1385), "e0a040"],
	"port": ["Портовый край", "Море, туманы и огни кораблей", "Порты, космодром, вулкан, свой город", Vector2(-1200, -7900), "8f7bff"],
}
const ORDER := ["metro", "tropic", "snow", "desert", "port"]
## places to be found: name, where, how near one has to come
const PLACES := {
	"metro": [["Башня «Аврора»", Vector2(-2400, 11609), 90.0], ["Смотровая гора", Vector2(-3620, 12350), 80.0], ["Аэропорт Сан-Мирадо", Vector2(-1820, 1730), 140.0], ["Кастильо Кастомс", Vector2(-1200, 520), 120.0], ["Тоннель под морем", Vector2(-560, -1712), 60.0], ["Северный мост через реку", Vector2(0, -2400), 90.0]],
	"tropic": [["Храм Солнца", Vector2(-11240, 456), 80.0], ["Водопад Санта-Пальма", Vector2(-10700, 830), 80.0], ["Лагуна с виллами", Vector2(11690, -1120), 120.0], ["Яхтенная гавань Сапфира", Vector2(13500, -1520), 120.0], ["Коралловая бухта", Vector2(-6600, 11400), 130.0], ["Берег кита", Vector2(-11285, -8992), 90.0]],
	"snow": [["Вершина Белой горы", Vector2(-5900, -10100), 90.0], ["Лыжная деревня", Vector2(-5900, -9090), 80.0], ["Снежинка", Vector2(-6460, -9030), 110.0], ["Северный перевал", Vector2(-5830, -10560), 120.0], ["Восточный берег", Vector2(-4950, -9800), 110.0], ["Старт «Трамплинов»", Vector2(-6440, -9720), 60.0]],
	"desert": [["Пуэбло-Секо", Vector2(-3720, 60), 130.0], ["Автодром Сан-Мирадо", Vector2(-3720, 1430), 110.0], ["Горка полигона", Vector2(-3960, 1204), 60.0], ["Большая меса", Vector2(-3700, -2300), 260.0], ["Каньон у меси", Vector2(-3420, -1050), 180.0], ["Мост в никуда", Vector2(-6800, 1290), 120.0]],
	"port": [["Кратер Фуэго", Vector2(11000, -11300), 190.0], ["Горячие источники", Vector2(10560, -10930), 70.0], ["Космодром Орион", Vector2(2200, -8700), 230.0], ["Набережная Надежды", Vector2(-1290, -7930), 90.0], ["Склад №7", Vector2(1460, 2520), 90.0], ["Порто-Негро", Vector2(10080, -10080), 260.0]],
}
const COST := [2500000, 4500000, 8000000, 14000000, 24000000]
const LEVELS := ["нетронутый край", "первые дороги", "известное место", "развитый регион", "любимец туристов", "гордость страны"]
const GAIN := 0.06          # a level brings everything there so much more
const FEAST := 0.25

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("regions"):
		Game.life["regions"] = {}
	var s: Dictionary = Game.life["regions"]
	for k: Array in [["lv", {}], ["seen", {}], ["feast", {}], ["paid", 0], ["last", -9]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func lv(r: String) -> int:
	return int((st()["lv"] as Dictionary).get(r, 0)) if Game.life.has("regions") else 0

static func feast(r: String) -> bool:
	return Game.life.has("regions") and String((st()["feast"] as Dictionary).get("r", "")) == r and int(st()["feast"]["till"]) >= Game.day

## what everything the player owns in this region is multiplied with
static func k(r: String) -> float:
	return 1.0 + GAIN * lv(r) + (FEAST if feast(r) else 0.0)

static func develop(r: String) -> String:
	if lv(r) >= COST.size():
		return "Лучше уже некуда."
	var c: int = COST[lv(r)]
	if not Game.spend(c, "Развитие региона"):
		return "Нужно $%s." % Life.fmt(c)
	st()["lv"][r] = lv(r) + 1
	st()["paid"] = int(st()["paid"]) + c
	rev += 1
	Progress.add_xp(200, "biz")
	return ""

## which region a place of the map belongs to
static func at(p: Vector2) -> String:
	match Isles.land(Vector3(p.x, 0, p.y)):
		"aurora": return "metro"
		"frost": return "snow"
		"palma", "sapphire", "coral", "turtle", "heron", "pearl", "magellan", "wild": return "tropic"
		"fuego", "orion", "nova": return "port"
	if p.x < -2900.0:
		return "desert"
	if p.x > 1100.0 and p.y > 1900.0:
		return "port"
	return "metro"

static func of_site(id: String) -> String:
	var q: Vector3 = Land.place(id)["pos"]
	return at(Vector2(q.x, q.z))

# ------------------------------------------------------------------ places
static func seen(r: String) -> Array:
	return ((st()["seen"] as Dictionary).get(r, []) as Array).map(func(x: Variant) -> int: return int(x))          # (a loaded save has 1.0 for 1)

static func seen_all() -> int:
	var n := 0
	for r: String in ORDER:
		n += seen(r).size()
	return n

static var _t := 0.0

## called often: has the player come to a place he has not seen?
static func look(p: Vector3, delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	var q := Vector2(p.x, p.z)
	for r: String in ORDER:
		for i in (PLACES[r] as Array).size():
			var pl: Array = PLACES[r][i]
			if q.distance_to(pl[1]) < float(pl[2]) and not i in seen(r):
				_found(r, i)
				return

static func _found(r: String, i: int) -> void:
	if not (st()["seen"] as Dictionary).has(r):
		st()["seen"][r] = []
	(st()["seen"][r] as Array).append(i)
	rev += 1
	Progress.count("places_seen")
	Progress.add_xp(25, "explore")
	var n := seen(r).size()
	Game.notify.emit("%s: %s (%d/%d)" % [Lang.t("Новое место"), Lang.t(String(PLACES[r][i][0])), n, (PLACES[r] as Array).size()], 4.0)
	if n == (PLACES[r] as Array).size():
		Bank.credit(250000, "Исследователь региона")
		PhoneData.message("biz", "Регион «%s» исследован полностью! Премия путешественника: $250 000." % Lang.t(String(LIST[r][0])))

# ------------------------------------------------------------------ days
static func daily() -> void:
	if not Game.life.has("regions"):
		return
	var s := st()
	if Game.day - int(s["last"]) >= 6 and randf() < 0.35:
		var r: String = ORDER[randi() % ORDER.size()]
		s["last"] = Game.day
		s["feast"] = {"r": r, "till": Game.day + 2}
		rev += 1
		PhoneData.message("biz", "Праздник региона: %s! Три дня гостей больше обычного, ваши предприятия там зарабатывают на 25 %% больше." % Lang.t(String(LIST[r][0])))

static func worth() -> int:
	return int(int(st()["paid"]) * 0.5) if Game.life.has("regions") else 0

## the player's enterprises in a region: [[name, profit now]…]
static func mine(r: String) -> Array:
	var out := []
	for c: Dictionary in Hq.companies():
		var pg := String(c["page"])
		var where: String = {"ski": "snow", "resort": "tropic", "natpark": "tropic", "expo": "metro", "corp": "metro", "energo": "desert", "robo": "metro", "atelier": "metro", "space": "port", "under": "port", "city": "port", "sky": "metro", "heli": "metro", "rail": "metro", "streets": "metro", "rescue": "metro", "sea": "port", "cargo": "port"}.get(pg, "")
		if pg.begins_with("site_"):
			where = of_site(pg.substr(5))
		if where == r:
			out.append([c["name"], int(c["now"])])
	return out
