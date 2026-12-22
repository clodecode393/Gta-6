class_name Business
extends RefCounted
## Businesses that are really run: staff by position, wages, purchase of goods, price level, advertising,
## equipment level, reputation with the customers, a manager. Every game hour the open ones earn into the till;
## at midnight wages, rent, tax and goods are paid and the rest goes to the bank account (or a loss is taken).
## The base numbers are derived from the POI's `income`, so a business bought in an older save earns as before.

const TAX := 0.08
const MANAGER_WAGE := 220
const KINDS := {
	"club": {"name": "Ночной клуб", "open": [18, 28], "supply": 0.2, "rent": 420, "goods": "напитки",
		"roles": [["bar", "Бармен", 130, 2], ["guard", "Охранник", 120, 1], ["dj", "Диджей", 180, 1]]},
	"carwash": {"name": "Автомойка", "open": [7, 22], "supply": 0.08, "rent": 130, "goods": "автохимия",
		"roles": [["wash", "Мойщик", 85, 3], ["cash", "Кассир", 80, 1]]},
	"taxi_co": {"name": "Таксопарк", "open": [0, 24], "supply": 0.16, "rent": 260, "goods": "топливо и запчасти",
		"roles": [["driver", "Водитель", 120, 4], ["disp", "Диспетчер", 100, 1]]},
	"cafe": {"name": "Кафе", "open": [7, 23], "supply": 0.26, "rent": 160, "goods": "продукты",
		"roles": [["cook", "Повар", 120, 1], ["waiter", "Официант", 80, 2]]},
	"market": {"name": "Магазин", "open": [6, 24], "supply": 0.42, "rent": 130, "goods": "товары",
		"roles": [["cash", "Продавец", 85, 2], ["stock", "Кладовщик", 75, 1]]},
	"service": {"name": "Автосервис", "open": [8, 21], "supply": 0.24, "rent": 190, "goods": "запчасти",
		"roles": [["mech", "Автомеханик", 150, 2], ["paint", "Маляр", 120, 1]]},
	"gym": {"name": "Фитнес-клуб", "open": [6, 24], "supply": 0.05, "rent": 240, "goods": "инвентарь",
		"roles": [["coach", "Тренер", 130, 2], ["admin", "Администратор", 85, 1]]},
	"delivery": {"name": "Служба доставки", "open": [7, 24], "supply": 0.14, "rent": 150, "goods": "упаковка и топливо",
		"roles": [["rider", "Курьер", 95, 4], ["disp", "Диспетчер", 100, 1]]},
}
const LEVEL_NAMES := ["обычное", "современное", "лучшее в городе"]
const LEVEL_COST := [0.0, 0.35, 0.7]      # price of the next equipment level, of the business's own price

static func st(id: String) -> Dictionary:
	var all: Dictionary = Game.life["biz"]
	if not all.has(id):
		var s := {"staff": {}, "wage": 1.0, "price": 1.0, "stock": 80.0, "rep": 60.0, "level": 1, "manager": false, "auto": true, "ads": 0, "till": 0.0,
			"log": [], "shut": 0, "total": 0, "hours": 0.0}
		for r in kind(id)["roles"]:
			(s["staff"] as Dictionary)[r[0]] = int(r[3])
		all[id] = s
	return all[id]

static func kind_id(id: String) -> String:
	var p := PropertyCatalog.info(id)
	var k := String(p.get("biz", p.get("type", "")))
	return k if KINDS.has(k) else "market"

static func kind(id: String) -> Dictionary:
	return KINDS[kind_id(id)]

static func is_business(id: String) -> bool:
	var p := PropertyCatalog.info(id)
	return int(p.get("income", 0)) > 0

static func owned() -> Array:
	return Game.owned_properties.filter(func(p: Variant) -> bool: return is_business(String(p)))

static func title(id: String) -> String:
	return String(PropertyCatalog.info(id).get("name", id))

# ------------------------------------------------------------------ numbers
static func staff_need(id: String) -> int:
	var n := 0
	for r in kind(id)["roles"]:
		n += int(r[3])
	return n

static func staff_count(id: String) -> int:
	var n := 0
	for v in (st(id)["staff"] as Dictionary).values():
		n += int(v)
	return n

static func staff_total() -> int:
	var n := 0
	for b in owned():
		n += staff_count(String(b)) + int(bool(st(String(b))["manager"]))
	return n

static func wages(id: String) -> int:
	var s := st(id)
	var w := 0.0
	for r in kind(id)["roles"]:
		w += int((s["staff"] as Dictionary).get(r[0], 0)) * int(r[2]) * float(s["wage"])
	if bool(s["manager"]):
		w += MANAGER_WAGE
	return int(w)

static func rent(id: String) -> int:
	return int(float(kind(id)["rent"]) * (1.0 + 0.2 * (int(st(id)["level"]) - 1)))

## a day's takings with the usual staff, price and reputation: what is left after the costs is the POI's income
static func base_revenue(id: String) -> float:
	var k := kind(id)
	var w := 0.0
	for r in k["roles"]:
		w += int(r[3]) * int(r[2])
	return (float(PropertyCatalog.info(id).get("income", 0)) + w + float(k["rent"])) / (1.0 - TAX - float(k["supply"]))

## how well the staff copes: a missing position hurts most, more hands than needed help a little; well paid
## people work better, underpaid ones worse
static func staff_factor(id: String) -> float:
	var s := st(id)
	var f := 0.0
	var roles: Array = kind(id)["roles"]
	for r in roles:
		var n := float(int((s["staff"] as Dictionary).get(r[0], 0))) / float(int(r[3]))
		f += minf(n, 1.0) + 0.18 * clampf(n - 1.0, 0.0, 1.0)
	f /= roles.size()
	return f * clampf(0.55 + 0.45 * float(s["wage"]), 0.6, 1.15)

static func demand(id: String) -> float:
	var s := st(id)
	var d := lerpf(0.45, 1.35, clampf(float(s["rep"]) / 100.0 + 0.011, 0.0, 1.0)) / 0.99
	d *= pow(float(s["price"]), -1.35) * float(s["price"])       # dearer: fewer customers, more from each
	d *= [1.0, 1.35, 1.8][clampi(int(s["level"]) - 1, 0, 2)]
	if int(s["ads"]) > 0:
		d *= 1.25
	if kind_id(id) == "carwash" and Game.weather in ["rain", "heavy_rain", "storm", "snow"]:
		d *= 0.5
	elif kind_id(id) in ["taxi_co", "delivery"] and Game.weather in ["rain", "heavy_rain", "storm", "snow"]:
		d *= 1.25
	if bool(s["manager"]):
		d *= 1.05
	if Estate.has_office():
		d *= 1.05
	if Progress.has_perk("business"):
		d *= 1.15
	return d

static func estimate(id: String) -> int:
	var k := kind(id)
	var rev := base_revenue(id) * staff_factor(id) * demand(id)
	return int(rev * (1.0 - TAX - float(k["supply"]))) - wages(id) - rent(id)

static func total_estimate() -> int:
	var t := 0
	for b in owned():
		t += estimate(String(b))
	return t

static func is_open(id: String, h := -1.0) -> bool:
	var o: Array = kind(id)["open"]
	var t := Game.time_hours if h < 0.0 else h
	return int(st(id)["shut"]) <= 0 and ((t >= float(o[0]) and t < float(o[1])) or t + 24.0 < float(o[1]))

static func open_hours(id: String) -> float:
	var o: Array = kind(id)["open"]
	return float(o[1]) - float(o[0])

# ------------------------------------------------------------------ time
static func tick(hours: float) -> void:
	for b in owned():
		var id := String(b)
		var s := st(id)
		s["hours"] = float(s.get("hours", 0.0)) + hours
		if not is_open(id):
			continue
		var rev := base_revenue(id) * staff_factor(id) * demand(id) * hours / open_hours(id) * randf_range(0.8, 1.2)
		if float(s["stock"]) <= 0.0:
			rev *= 0.15       # nothing to sell
		s["till"] = float(s["till"]) + rev
		s["stock"] = clampf(float(s["stock"]) - 45.0 * hours / open_hours(id) * minf(rev / maxf(base_revenue(id) * hours / open_hours(id), 1.0), 2.0), 0.0, 100.0)
		# the name grows with service, goods and fair prices and suffers without them
		var target := 50.0 + 45.0 * (staff_factor(id) - 0.6) + (10.0 if int(s["level"]) > 1 else 0.0) - 60.0 * (float(s["price"]) - 1.0) - (25.0 if float(s["stock"]) <= 0.0 else 0.0)
		s["rep"] = clampf(move_toward(float(s["rep"]), target, hours * 0.35), 5.0, 100.0)

static func stock_cost(id: String, percent := 100.0) -> int:
	return int(base_revenue(id) * float(kind(id)["supply"]) * percent / 45.0)

static func daily() -> void:
	for b in owned():
		var id := String(b)
		var s := st(id)
		var till := int(float(s["till"]))
		var part := clampf(float(s.get("hours", 24.0)) / 24.0, 0.0, 1.0)    # (the day it was bought counts from the purchase)
		s["hours"] = 0.0
		var w := int(wages(id) * part)
		var r := int(rent(id) * part)
		var tax := int(till * TAX)
		var goods := 0
		if bool(s["auto"]) and float(s["stock"]) < 70.0:
			goods = stock_cost(id, 100.0 - float(s["stock"]))
			s["stock"] = 100.0
		var profit := till - w - r - tax - goods
		s["till"] = 0.0
		s["total"] = int(s["total"]) + profit
		(s["log"] as Array).push_front({"d": Game.day - 1, "rev": till, "wage": w, "rent": r, "tax": tax, "goods": goods, "profit": profit})
		if (s["log"] as Array).size() > 7:
			(s["log"] as Array).resize(7)
		if int(s["ads"]) > 0:
			s["ads"] = int(s["ads"]) - 1
		if int(s["shut"]) > 0:
			s["shut"] = int(s["shut"]) - 1
		if profit > 0:
			Bank.credit(profit, "Прибыль: " + title(id))
			Progress.count("biz_profit", profit)
			Progress.add_xp(10 + mini(profit / 100, 60), "biz")
		elif profit < 0:
			var left := Game.charge(-profit, "Убыток: " + title(id))
			if left > 0:
				# nothing to pay the wages with: people leave
				var staff: Dictionary = s["staff"]
				for k in staff.keys():
					if int(staff[k]) > 0:
						staff[k] = int(staff[k]) - 1
						break
				s["rep"] = maxf(5.0, float(s["rep"]) - 10.0)
				PhoneData.message("biz", "«%s»: нечем платить зарплату — ушёл сотрудник." % title(id), true)
	if not owned().is_empty():
		var t := 0
		for b2 in owned():
			t += int(((st(String(b2))["log"] as Array)[0] as Dictionary)["profit"])
		PhoneData.message("biz", "Итог дня по %d предпр.: %s$%s." % [owned().size(), "+" if t >= 0 else "−", Life.fmt(absi(t))])

# ------------------------------------------------------------------ decisions
static func hire(id: String, role: String) -> String:
	var s := st(id)
	for r in kind(id)["roles"]:
		if String(r[0]) == role:
			var n := int((s["staff"] as Dictionary).get(role, 0))
			if n >= int(r[3]) * 2:
				return "Больше людей здесь не поместится."
			if not Game.spend(int(r[2]), "Наём: %s" % r[1]):
				return "Не хватает денег на подбор сотрудника ($%d)." % int(r[2])
			(s["staff"] as Dictionary)[role] = n + 1
			Progress.add_xp(8, "biz")
			return ""
	return "Нет такой должности."

static func fire(id: String, role: String) -> String:
	var staff: Dictionary = st(id)["staff"]
	if int(staff.get(role, 0)) <= 0:
		return "Увольнять некого."
	staff[role] = int(staff[role]) - 1
	return ""

static func level_cost(id: String) -> int:
	var l := int(st(id)["level"])
	return 0 if l >= 3 else int(int(PropertyCatalog.info(id).get("price", 0)) * float(LEVEL_COST[l]))

static func upgrade(id: String) -> String:
	var c := level_cost(id)
	if c <= 0:
		return "Оборудование уже лучшее."
	if not Game.spend(c, "Оборудование: " + title(id)):
		return "Нужно $%d." % c
	st(id)["level"] = int(st(id)["level"]) + 1
	Progress.add_xp(60, "biz")
	return ""

static func ad_cost(id: String) -> int:
	return int(base_revenue(id) * 0.25)

static func advertise(id: String) -> String:
	if not Game.spend(ad_cost(id), "Реклама: " + title(id)):
		return "Нужно $%d." % ad_cost(id)
	st(id)["ads"] = maxi(int(st(id)["ads"]), 0) + 3
	return ""

static func restock(id: String) -> String:
	var c := stock_cost(id, 100.0 - float(st(id)["stock"]))
	if float(st(id)["stock"]) > 95.0:
		return "Склад полон."
	if not Game.spend(c, "Закупка: " + title(id)):
		return "Нужно $%d." % c
	st(id)["stock"] = 100.0
	return ""

## how many businesses one person can run: an office with people in it takes the paperwork away
static func limit() -> int:
	return 3 + Estate.office_slots()

static func can_buy(id: String) -> String:
	if owned().size() >= limit():
		return "Больше %d предприятий без офиса не вытянуть: купите офис (приложение «Недвижимость»)." % limit() if not Estate.has_office() else "Ваш офис справляется только с %d предприятиями — нужен больший." % limit()
	return ""

static func sale_price(id: String) -> int:
	var s := st(id)
	return int(int(PropertyCatalog.info(id).get("price", 0)) * (0.75 + 0.2 * (int(s["level"]) - 1) + 0.15 * float(s["rep"]) / 100.0))

# ------------------------------------------------------------------ things that happen
static func incident() -> bool:
	var list := owned()
	if list.is_empty():
		return false
	var id := String(list[randi() % list.size()])
	var nm := title(id)
	var base := int(base_revenue(id))
	match randi() % 5:
		0:
			PhoneData.message("biz", "«%s»: сломалось оборудование. Ремонт $%d — или день простоя." % [nm, base / 3], true, [["Оплатить ремонт", "biz_fix"], ["Закрыться на день", "biz_shut"]], {"id": id, "cost": base / 3})
		1:
			PhoneData.message("biz", "«%s»: сотрудники просят прибавку 10 %%." % nm, true, [["Поднять зарплату", "biz_raise"], ["Отказать", "biz_noraise"]], {"id": id})
		2:
			PhoneData.message("biz", "«%s»: проверка нашла нарушения, штраф $%d." % [nm, base / 5], true, [["Заплатить", "biz_fine"], ["Спорить", "biz_argue"]], {"id": id, "cost": base / 5})
		3:
			PhoneData.message("biz", "«%s»: крупный заказ! Нужен запас товара 40 %% — принесёт $%d." % [nm, base / 2], true, [["Взять заказ", "biz_order"], ["Отказаться", "biz_no"]], {"id": id, "cost": base / 2})
		4:
			var loss := int(float(st(id)["till"]) * 0.6)
			if loss < 50 or int((st(id)["staff"] as Dictionary).get("guard", 0)) > 0:
				return false
			st(id)["till"] = float(st(id)["till"]) - loss
			PhoneData.message("biz", "«%s»: кассу ограбили, унесли $%d. Охранник бы помог." % [nm, loss], true)
	return true
