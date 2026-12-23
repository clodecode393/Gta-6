class_name Corp
extends RefCounted
## The player's corporation above all his companies: a name and a sign, the head office on top of one of his skyscrapers,
## departments that help every company, branches in cities abroad. Saved in Game.life["corp"].

const PRICE := 4000000
const NEED := 3            # companies there must be
## department: name, what it does, a level costs, a day costs a level, people a level
const DEPS := {
	"mark": ["Маркетинг", "Гостей и покупателей у всех предприятий на 5 % больше", 900000, 5200, 12],
	"fin": ["Финансы", "Содержание зданий на 6 % дешевле", 800000, 4200, 9],
	"hr": ["Кадры", "Люди работают на 3 % лучше", 700000, 3600, 8],
	"sci": ["Развитие", "Филиалы зарабатывают на 12 % больше", 1000000, 5000, 14],
	"law": ["Юристы", "Чужие компании дешевле на 5 %", 750000, 3800, 7],
	"int": ["Международный отдел", "Ещё три филиала за границей", 1200000, 5600, 11],
}
const DORDER := ["mark", "fin", "hr", "sci", "law", "int"]
const MOST := 3
const GROW := [1.0, 1.7, 2.8]          # the second and the third level cost more
## city abroad: name, country, to open, a day at the first level, how much the market jumps
const PLACES := {
	"norvik": ["Норвик", "Северные фьорды", 1500000, 19000.0, 0.15],
	"paulina": ["Сан-Паулина", "Южный материк", 1900000, 25000.0, 0.3],
	"keldar": ["Кёльдар", "Старая Европа", 2400000, 30000.0, 0.12],
	"tokai": ["Токаяма", "Восточные острова", 3400000, 44000.0, 0.22],
	"rashid": ["Аль-Рашид", "Город в дюнах", 4200000, 56000.0, 0.35],
	"luna": ["Порт-Луна", "Мыс двух океанов", 1700000, 22000.0, 0.28],
	"west": ["Вестминд", "Туманный залив", 5200000, 66000.0, 0.14],
	"astella": ["Астелла", "Столица моды", 3000000, 38000.0, 0.2],
	"maple": ["Мейпл-Сити", "Страна озёр", 2100000, 27000.0, 0.12],
}
const PORDER := ["norvik", "luna", "paulina", "maple", "keldar", "astella", "tokai", "rashid", "west"]

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("corp"):
		Game.life["corp"] = {}
	var s: Dictionary = Game.life["corp"]
	for k: Array in [["name", ""], ["logo", {}], ["hq", ""], ["dep", {}], ["far", {}], ["mkt", {}], ["paid", 0], ["day", {}], ["last", {}], ["total", 0], ["since", 0]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func has() -> bool:
	return Game.life.has("corp") and String(st()["name"]) != ""

static func title() -> String:
	return String(st()["name"]) if has() else "Корпорация"

static func logo() -> Dictionary:
	var l: Dictionary = st()["logo"]
	return l if not l.is_empty() else BrandLogo.standard("3fa9ff", "10151f")

static func _zero() -> Dictionary:
	return {"rev": 0.0, "up": 0.0}

static func found(nm: String) -> String:
	if has():
		return "Корпорация уже создана."
	var t := nm.strip_edges().left(22)
	if t.length() < 2:
		return "Нужно название."
	if Hq.companies().size() < NEED:
		return "Нужно хотя бы %d своих компании." % NEED
	if not Game.spend(PRICE, "Корпорация «%s»" % t):
		return "Нужно $%s." % Life.fmt(PRICE)
	var s := st()
	s["name"] = t
	s["paid"] = PRICE
	s["since"] = Game.day
	s["day"] = _zero()
	s["logo"] = BrandLogo.standard("3fa9ff", "10151f")
	s["logo"]["text"] = t.left(1).to_upper()
	rev += 1
	Progress.add_xp(500, "biz")
	PhoneData.message("biz", "Корпорация «%s» основана: %d компаний под одним именем. Откройте отделы и филиалы." % [t, Hq.companies().size()])
	return ""

static func rename(nm: String) -> String:
	var t := nm.strip_edges().left(22)
	if t.length() < 2:
		return "Слишком короткое название."
	st()["name"] = t
	_moved()
	return ""

static func set_logo(k: String, v: Variant) -> void:
	st()["logo"][k] = v
	_moved()

static func _moved() -> void:
	rev += 1
	if String(st()["hq"]) != "":
		Land.changed(String(st()["hq"]))

# ------------------------------------------------------------------ the head office
static func hq() -> String:
	if not has():
		return ""
	var id := String(st()["hq"])
	return id if id != "" and Land.kind_of(id) == "tower" else ""

static func set_hq(id: String) -> String:
	if not has():
		return "Сначала создайте корпорацию."
	if Land.kind_of(id) != "tower":
		return "Головному офису нужен свой небоскрёб."
	var old := hq()
	st()["hq"] = id
	rev += 1
	if old != "" and old != id:
		Land.changed(old)
	Land.changed(id)
	return ""

static func lives_in(b: Dictionary) -> bool:
	var id := hq()
	return id != "" and is_same(Land.site(id), b)

## the head office makes every department stronger
static func power() -> float:
	return 1.25 if hq() != "" else 1.0

# ------------------------------------------------------------------ departments
static func dep(d: String) -> int:
	return int((st()["dep"] as Dictionary).get(d, 0)) if has() else 0

static func dep_cost(d: String) -> int:
	return int(DEPS[d][2] * GROW[mini(dep(d), MOST - 1)])

static func grow(d: String) -> String:
	if not has():
		return "Сначала создайте корпорацию."
	if dep(d) >= MOST:
		return "Лучше уже некуда."
	if not Game.spend(dep_cost(d), "Отдел: " + String(DEPS[d][0])):
		return "Нужно $%s." % Life.fmt(dep_cost(d))
	st()["paid"] = int(st()["paid"]) + dep_cost(d)
	st()["dep"][d] = dep(d) + 1
	Progress.add_xp(120, "biz")
	_moved()
	return ""

static func shut(d: String) -> String:
	if dep(d) <= 0:
		return "Этого отдела нет."
	st()["dep"][d] = dep(d) - 1
	_moved()
	return ""

static func boost(what: String) -> float:
	if not has():
		return 0.0
	match what:
		"want": return 0.05 * dep("mark") * power()
		"upkeep": return 0.06 * dep("fin") * power()
		"service": return 0.03 * dep("hr") * power()
		"abroad": return 0.12 * dep("sci") * power()
		"deal": return 0.05 * dep("law") * power()
	return 0.0

static func people() -> int:
	var n := 6
	for d: String in DORDER:
		n += dep(d) * int(DEPS[d][4])
	for c: String in st()["far"]:
		n += int(st()["far"][c]) * 25
	return n

static func upkeep() -> int:
	var t := 3000
	for d: String in DORDER:
		t += dep(d) * int(DEPS[d][3])
	return t

# ------------------------------------------------------------------ branches abroad
static func far(c: String) -> int:
	return int((st()["far"] as Dictionary).get(c, 0)) if has() else 0

static func far_room() -> int:
	return dep("int") * 3

static func far_cost(c: String) -> int:
	return int(PLACES[c][2] * [1.0, 1.4, 2.0][mini(far(c), 2)])

static func open(c: String) -> String:
	if not has():
		return "Сначала создайте корпорацию."
	if far(c) >= 3:
		return "Лучше уже некуда."
	if far(c) == 0 and (st()["far"] as Dictionary).size() >= far_room():
		return "Нужен международный отдел побольше."
	if not Game.spend(far_cost(c), "Филиал: " + String(PLACES[c][0])):
		return "Нужно $%s." % Life.fmt(far_cost(c))
	st()["paid"] = int(st()["paid"]) + far_cost(c)
	st()["far"][c] = far(c) + 1
	rev += 1
	Progress.add_xp(150, "biz")
	if far(c) == 1:
		PhoneData.message("biz", "Филиал открыт: %s, %s. Дела корпорации теперь идут и за границей." % [Lang.t(String(PLACES[c][0])), Lang.t(String(PLACES[c][1]))])
	return ""

static func close(c: String) -> String:
	if far(c) <= 0:
		return "Здесь нет филиала."
	var back := 0
	for i in far(c):
		back += int(PLACES[c][2] * [1.0, 1.4, 2.0][i] * 0.5)
	(st()["far"] as Dictionary).erase(c)
	st()["paid"] = maxi(int(st()["paid"]) - back * 2, 0)
	Bank.credit(back, "Филиал закрыт: " + String(PLACES[c][0]))
	rev += 1
	return ""

static func market(c: String) -> float:
	return float((st()["mkt"] as Dictionary).get(c, 1.0))

## a branch sells what the companies at home make: the more trades there are, the better
static func far_income(c: String) -> float:
	if far(c) <= 0:
		return 0.0
	return float(PLACES[c][3]) * [0.0, 1.0, 2.1, 3.6][far(c)] * market(c) * (1.0 + boost("abroad")) * range_k()

static func range_k() -> float:
	return clampf(0.7 + 0.03 * Firm.books().size(), 0.7, 1.45)          # (not Hq.companies(): that asks for the profit of the corporation again)

static func income() -> float:
	var t := 0.0
	for c: String in st()["far"]:
		t += far_income(c)
	return t

static func net() -> int:
	return int(income()) - upkeep() if has() else 0

# ------------------------------------------------------------------ days
static func tick(h: float) -> void:
	if not has():
		return
	var d: Dictionary = st()["day"]
	d["rev"] = float(d["rev"]) + income() * h / 24.0
	d["up"] = float(d["up"]) + upkeep() * h / 24.0

static func daily() -> void:
	if not has():
		return
	var s := st()
	var d: Dictionary = s["day"]
	var p := int(float(d["rev"]) - float(d["up"]))
	s["last"] = {"rev": int(float(d["rev"])), "up": int(float(d["up"])), "profit": p}
	s["total"] = int(s["total"]) + p
	s["day"] = _zero()
	for c: String in PORDER:
		s["mkt"][c] = clampf(lerpf(market(c), 1.0, 0.25) + randf_range(-1.0, 1.0) * float(PLACES[c][4]), 0.45, 1.7)
	if p > 0:
		Bank.credit(p, "Прибыль: " + title())
		Progress.count("biz_profit", p)
	elif p < 0:
		Game.charge(-p, "Расходы: " + title())

static func book() -> Array:
	return [["Корпорация «%s»" % title(), 1 + (st()["far"] as Dictionary).size(), people(), int((st()["last"] as Dictionary).get("profit", 0))]] if has() else []

static func worth() -> int:
	return int(int(st()["paid"]) * 0.7) if has() else 0
