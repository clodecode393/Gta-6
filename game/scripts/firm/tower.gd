class_name Tower
extends RefCounted
## What is special about skyscrapers among the enterprises: rooms wear and are done up again, their style sets the rent,
## who lives there. The rest (floors, people, money) is in Firm like for all others.

## style: name, rent, how dear the work is
const GLASS := Color(0.12, 0.2, 0.3)
const STYLES := {
	"plain": ["Простая отделка", 1.0, 0.0],
	"loft": ["Лофт", 1.14, 0.05],
	"eco": ["Живые стены", 1.24, 0.08],
	"lux": ["Мрамор и латунь", 1.38, 0.13],
}
const SORDER := ["plain", "loft", "eco", "lux"]
const WEAR := 1.1          # a day

static func is_one(b: Dictionary) -> bool:
	return String(b.get("kind", "")) == "tower"

static func cond(b: Dictionary) -> float:
	return float(b.get("cond", 100.0))

static func style(b: Dictionary) -> String:
	return String(b.get("style", "plain"))

## what the rent is multiplied with
static func k(b: Dictionary) -> float:
	return float(STYLES[style(b)][1]) * (0.55 + 0.45 * clampf(cond(b) / 85.0, 0.0, 1.0)) if is_one(b) else 1.0

static func floors(b: Dictionary) -> int:
	return (Firm.part(b, "flat") + Firm.part(b, "office")) * 5 + Firm.part(b, "pent")

## metres from the ground to the roof
static func height(b: Dictionary) -> float:
	return 6.4 + (floors(b) + (1 if Corp.lives_in(b) else 0)) * 3.5

static func repair_cost(b: Dictionary) -> int:
	return int(Firm.cost(b) * 0.035 * (100.0 - cond(b)) / 100.0) + 2000

static func repair(id: String) -> String:
	var b := Firm.rec(id)
	if cond(b) > 97.0:
		return "Здесь всё и так как новое."
	if not Game.spend(repair_cost(b), "Ремонт: " + String(b["name"])):
		return "Нужно $%s." % Life.fmt(repair_cost(b))
	b["cond"] = 100.0
	Progress.add_xp(40, "biz")
	return ""

static func style_cost(b: Dictionary, s: String) -> int:
	return int(Firm.cost(b) * float(STYLES[s][2])) + 5000

static func set_style(id: String, s: String) -> String:
	var b := Firm.rec(id)
	if style(b) == s:
		return "Так уже отделано."
	if not Game.spend(style_cost(b, s), "Интерьер: " + String(b["name"])):
		return "Нужно $%s." % Life.fmt(style_cost(b, s))
	b["style"] = s
	b["cond"] = 100.0
	Land.changed(id)
	return ""

static func daily(b: Dictionary) -> void:
	if is_one(b):
		b["cond"] = maxf(cond(b) - WEAR * (0.5 if bool(b.get("manager", false)) else 1.0), 5.0)

const FOLK := ["Семья Морено", "Архитектор Лу", "Скрипачка Анна", "Капитан Орлов", "Доктор Санчес", "Программист Кай", "Пекарь Томас", "Семья Чен", "Журналистка Эва", "Студенты с юга"]
const FIRMS := ["Юристы «Право и точка»", "Студия «Пиксель»", "Турагентство «Компас»", "Бюро «Линия»", "Клиника «Улыбка»", "Банк «Залив»", "Радио «Волна»", "Школа танцев «Шаг»"]

## who lives and works in the house: some names
static func people(id: String) -> Array:
	var b := Firm.rec(id)
	var out := []
	var n := Firm.here(id)
	var h := absi(hash(id))
	for i in mini(Firm.part(b, "flat"), 4) if n > 0 else 0:
		out.append(FOLK[(h + i * 3) % FOLK.size()])
	for i2 in mini(Firm.part(b, "office"), 4) if n > 0 else 0:
		out.append(FIRMS[(h + i2 * 5) % FIRMS.size()])
	return out
