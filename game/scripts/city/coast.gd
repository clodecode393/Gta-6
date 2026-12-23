class_name Coast
extends RefCounted
## The seaside of the player's own city: promenade, beach, yacht harbour, sea port, seaplane station, a great hotel. They bring
## tourists and money into the budget of the city and make its people happier. Saved with the city: life["mycity"]["coast"].

## part: name, text, price of the two levels, a day (income in a big city), upkeep, joy, people in work
const PARTS := {
	"walk": ["Набережная", "Фонари, пальмы и музыканты у воды", [3200000, 3900000], 12000.0, 2600, 3.0, 30],
	"beach": ["Городской пляж", "Песок, зонтики, спасатели", [1900000, 2400000], 11000.0, 2000, 3.0, 24],
	"yacht": ["Яхт-клуб", "Причалы, яхты и прогулки по морю", [4600000, 5600000], 24000.0, 4300, 1.5, 40],
	"port": ["Морской порт", "Контейнеры, краны и корабли", [9000000, 11000000], 56000.0, 12500, -1.0, 260],
	"sea": ["Гидроаэропорт", "Самолёты на поплавках до всех островов", [6200000, 7500000], 33000.0, 7000, 2.0, 70],
	"bridge": ["Вантовый мост", "Мост к острову с маяком, потом колесо обозрения", [7800000, 5200000], 41000.0, 6800, 4.0, 60],
	"grand": ["Гранд-отель", "Башня с номерами и видом на закат", [11500000, 14000000], 68000.0, 14500, 1.0, 190],
}
const ORDER := ["walk", "beach", "yacht", "port", "sea", "bridge", "grand"]

static func st() -> Dictionary:
	var s := OwnCity.st()
	if not s.get("coast") is Dictionary:
		s["coast"] = {}
	return s["coast"]

static func lv(p: String) -> int:
	return int(st().get(p, 0)) if OwnCity.has() else 0

static func build(p: String) -> String:
	if not OwnCity.has():
		return "Сначала купите землю для города."
	if lv(p) >= 2:
		return "Лучше уже некуда."
	if p in ["port", "grand"] and int(OwnCity.st()["pop"]) < 1000:
		return "Нужно хотя бы 1000 жителей: иначе некому работать."
	var c := int(PARTS[p][2][lv(p)])
	if not Game.spend(c, String(PARTS[p][0])):
		return "Нужно $%s." % Life.fmt(c)
	st()[p] = lv(p) + 1
	OwnCity.st()["paid"] = int(OwnCity.st()["paid"]) + c
	OwnCity.rev += 1
	Progress.add_xp(140, "biz")
	return ""

## how much of the full income a city of this size gives: visitors come to see a big one
static func pull() -> float:
	return clampf(0.3 + float(OwnCity.st()["pop"]) / 11000.0, 0.3, 1.0)

static func income() -> float:
	var s := 0.0
	for p: String in ORDER:
		s += float(PARTS[p][3]) * [0.0, 1.0, 1.75][lv(p)]
	return s * Regions.k("port") * pull() * (1.0 + 0.05 * maxi(_n() - 1, 0))          # (together they are worth more)

static func _n() -> int:
	return ORDER.reduce(func(a: int, p: String) -> int: return a + (1 if lv(p) > 0 else 0), 0)

static func upkeep() -> float:
	var s := 0.0
	for p: String in ORDER:
		s += float(PARTS[p][4]) * [0.0, 1.0, 1.7][lv(p)]
	return s

static func joy() -> float:
	var s := 0.0
	for p: String in ORDER:
		s += float(PARTS[p][5]) * lv(p)
	return s

static func jobs() -> float:
	var s := 0.0
	for p: String in ORDER:
		s += float(PARTS[p][6]) * lv(p)
	return s
