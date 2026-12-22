class_name Estate
extends RefCounted
## Real estate: homes, offices, garages. Buying (cash, card or mortgage), selling, renting a home for oneself,
## letting it to tenants, furniture that is really placed in the rooms and makes them cosier, offices that let
## the player run more businesses.

const RENT_RATE := 0.008            # a day's rent for tenants, of the price
const LEASE_RATE := 0.006           # what the player pays a day for a home he rents
const OFFICE_SLOTS := {"office_small": 2, "office_business": 5, "office_hq": 20}

## id: [name, price, size (w, d, h), comfort, look, colour]
const FURNITURE := {
	"plant": ["Фикус", 60, Vector3(0.5, 0.5, 1.3), 1, "plant", Color(0.25, 0.55, 0.3)],
	"palm": ["Пальма в кадке", 140, Vector3(0.7, 0.7, 2.0), 2, "plant", Color(0.2, 0.5, 0.25)],
	"rug": ["Ковёр", 180, Vector3(2.6, 1.8, 0.02), 2, "rug", Color(0.6, 0.2, 0.22)],
	"rug_blue": ["Ковёр «Море»", 260, Vector3(3.0, 2.0, 0.02), 3, "rug", Color(0.2, 0.38, 0.62)],
	"lamp": ["Торшер", 90, Vector3(0.4, 0.4, 1.7), 2, "lamp", Color(1.0, 0.85, 0.6)],
	"chair": ["Кресло", 220, Vector3(0.9, 0.9, 1.0), 2, "chair", Color(0.55, 0.35, 0.25)],
	"chair_green": ["Кресло «Лофт»", 390, Vector3(0.95, 0.9, 1.05), 3, "chair", Color(0.25, 0.42, 0.36)],
	"sofa": ["Диван", 650, Vector3(2.2, 0.95, 0.9), 4, "sofa", Color(0.45, 0.47, 0.55)],
	"sofa_leather": ["Кожаный диван", 1900, Vector3(2.6, 1.0, 0.9), 7, "sofa", Color(0.35, 0.18, 0.12)],
	"table": ["Обеденный стол", 420, Vector3(1.8, 1.0, 0.78), 3, "table", Color(0.6, 0.42, 0.26)],
	"coffee": ["Журнальный столик", 160, Vector3(1.1, 0.6, 0.42), 1, "table", Color(0.35, 0.25, 0.18)],
	"desk": ["Рабочий стол с компьютером", 980, Vector3(1.6, 0.8, 1.25), 4, "desk", Color(0.3, 0.28, 0.27)],
	"shelf": ["Книжный шкаф", 380, Vector3(1.4, 0.4, 2.1), 3, "shelf", Color(0.45, 0.3, 0.2)],
	"kitchen": ["Кухонный гарнитур", 2400, Vector3(3.0, 0.7, 2.1), 7, "kitchen", Color(0.88, 0.88, 0.9)],
	"fridge": ["Холодильник", 850, Vector3(0.8, 0.75, 1.9), 3, "box", Color(0.82, 0.84, 0.87)],
	"tv_big": ["Домашний кинотеатр", 3200, Vector3(2.4, 0.4, 1.6), 8, "tv", Color(0.1, 0.1, 0.12)],
	"bed_king": ["Кровать «Кинг-сайз»", 2600, Vector3(2.1, 2.2, 1.0), 8, "bed", Color(0.75, 0.72, 0.85)],
	"piano": ["Рояль", 14000, Vector3(1.6, 1.9, 1.3), 14, "piano", Color(0.06, 0.06, 0.07)],
	"aquarium": ["Аквариум", 1500, Vector3(1.6, 0.5, 1.3), 6, "aquarium", Color(0.25, 0.65, 0.85)],
	"pool_table": ["Бильярд", 3800, Vector3(2.7, 1.5, 0.85), 9, "pool", Color(0.12, 0.45, 0.25)],
	"bench": ["Скамья со штангой", 900, Vector3(1.4, 1.8, 1.2), 4, "gym", Color(0.2, 0.2, 0.22)],
	"statue": ["Скульптура", 6500, Vector3(0.7, 0.7, 2.0), 10, "statue", Color(0.9, 0.88, 0.84)],
	"picture": ["Картина", 700, Vector3(1.4, 0.08, 2.2), 3, "picture", Color(0.85, 0.55, 0.3)],
	"arcade": ["Игровой автомат", 2700, Vector3(0.8, 0.9, 1.9), 7, "arcade", Color(0.6, 0.2, 0.75)],
}
const F_ORDER := ["plant", "lamp", "coffee", "rug", "palm", "chair", "rug_blue", "shelf", "chair_green", "table", "sofa", "picture", "fridge", "bench", "desk",
	"aquarium", "sofa_leather", "kitchen", "bed_king", "arcade", "tv_big", "pool_table", "statue", "piano"]
const TENANTS := ["Семья Морено", "Студентка Лина", "Инженер Пол", "Музыкант Джей", "Учитель Хорхе", "Семья Ким", "Дизайнер Оля", "Моряк Стив", "Пенсионерка Роза", "Программист Адам"]

static func st() -> Dictionary:
	return Game.life["estate"]

static func kind(pid: String) -> String:
	var p := PropertyCatalog.info(pid)
	if p.is_empty() or Business.is_business(pid):
		return ""
	return String(p.get("kind", "home"))

static func is_home(pid: String) -> bool:
	return kind(pid) in ["home", "studio", "flat", "house", "mansion"]

static func homes_owned() -> int:
	return Game.owned_properties.filter(func(p: Variant) -> bool: return is_home(String(p))).size()

static func market() -> Array:
	var out := []
	if PropertyCatalog.gen == null:
		return out
	for p in PropertyCatalog.gen.pois:
		if String(p["type"]) in ["property", "garage", "office"] and int(p.get("price", 0)) > 0:
			out.append(p)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["price"]) < int(b["price"]))
	return out

static func kind_text(p: Dictionary) -> String:
	return {"studio": "студия", "flat": "квартира", "house": "дом", "mansion": "особняк", "office": "офис", "garage": "гараж"}.get(String(p.get("kind", "")), "жильё")

# ------------------------------------------------------------------ buying, selling, renting
static func value(pid: String) -> int:
	return int(int(PropertyCatalog.info(pid).get("price", 0)) * 0.9)

## buys a home, an office, a garage or a business: at once (cash / card) or with a mortgage
static func buy(pid: String, credit := false) -> String:
	if pid in Game.owned_properties:
		return "Это уже ваше."
	var p := PropertyCatalog.info(pid)
	var price := int(p.get("price", 0))
	if p.is_empty() or price <= 0:
		return "Это не продаётся."
	if Business.is_business(pid):
		var no := Business.can_buy(pid)
		if no != "":
			return no
	var nm := String(p["name"])
	if credit:
		var e := Bank.buy_on_credit("estate", price, nm, pid)
		if e != "":
			return e
	elif not Game.spend(price, ("Бизнес: " if Business.is_business(pid) else "Недвижимость: ") + nm):
		return "Нужно $%s." % Life.fmt(price)
	(st()["lease"] as Dictionary).erase(pid)
	Game.owned_properties.append(pid)
	Progress.add_xp(40 + mini(price / 1500, 400), "estate")
	if is_home(pid):
		Game.spawn_point = pid
	return ""

static func sell(pid: String) -> String:
	if not pid in Game.owned_properties or pid == "safehouse_rustside":
		return "Это нельзя продать."
	var price := Business.sale_price(pid) if Business.is_business(pid) else value(pid)
	var owed := Bank.settle_ref(pid)
	if owed > price and Game.funds() < owed - price:
		return "Ипотека ($%d) больше цены — сначала погасите часть." % owed
	var nm := String(PropertyCatalog.info(pid).get("name", pid))
	Game.lose_property(pid)
	Bank.credit(price, "Продажа: " + nm)
	if owed > 0:
		Bank.debit(mini(owed, Bank.balance()), "Погашена ипотека")
		Bank.close_ref(pid)
	return ""

static func leased(pid: String) -> bool:
	return (st()["lease"] as Dictionary).has(pid)

static func lease_cost(pid: String) -> int:
	return maxi(20, int(int(PropertyCatalog.info(pid).get("price", 0)) * LEASE_RATE / 5.0) * 5)

static func lease(pid: String) -> String:
	if Game.has_property(pid):
		return "Это жильё уже ваше."
	var c := lease_cost(pid)
	if not Game.spend(c * 2, "Аренда: первый день и залог"):
		return "Нужно $%d: первый день и залог." % (c * 2)
	(st()["lease"] as Dictionary)[pid] = {"rent": c, "since": Game.day, "late": 0}
	Progress.count("leases")
	return ""

static func end_lease(pid: String, evicted := false) -> void:
	var l: Dictionary = (st()["lease"] as Dictionary).get(pid, {})
	(st()["lease"] as Dictionary).erase(pid)
	CarMarket.evict(pid)
	if not l.is_empty() and not evicted:
		Bank.credit(int(l["rent"]), "Возврат залога", false)
	if Game.spawn_point == pid:
		Game.spawn_point = "safehouse_rustside"

# ------------------------------------------------------------------ letting to tenants
static func rent_estimate(pid: String) -> int:
	return int(int(PropertyCatalog.info(pid).get("price", 0)) * RENT_RATE * (1.0 + minf(comfort(pid) * 0.012, 0.6)) / 5.0) * 5

static func tenant(pid: String) -> Dictionary:
	return (st()["tenants"] as Dictionary).get(pid, {})

static func let_out(pid: String) -> String:
	if not pid in Game.owned_properties or Business.is_business(pid) or pid == "safehouse_rustside":
		return "Это жильё сдать нельзя."
	if not tenant(pid).is_empty():
		return "Жильцы уже есть."
	if Game.spawn_point == pid:
		Game.spawn_point = "safehouse_rustside"
	CarMarket.evict(pid)
	(st()["tenants"] as Dictionary)[pid] = {"name": TENANTS[randi() % TENANTS.size()], "rent": rent_estimate(pid), "since": Game.day, "late": 0, "earned": 0}
	Progress.count("rented_out")
	return ""

static func evict_tenant(pid: String) -> void:
	(st()["tenants"] as Dictionary).erase(pid)

static func rent_income() -> int:
	var t := 0
	for p in (st()["tenants"] as Dictionary).keys():
		t += int(tenant(String(p))["rent"])
	return t

static func lease_total() -> int:
	var t := 0
	for l in (st()["lease"] as Dictionary).values():
		t += int(l["rent"])
	return t

static func daily() -> void:
	for p in (st()["tenants"] as Dictionary).keys():
		var pid := String(p)
		var t := tenant(pid)
		if not pid in Game.owned_properties:
			evict_tenant(pid)
			continue
		var r := randf()
		if r < 0.07:
			t["late"] = int(t["late"]) + 1
			PhoneData.message("realtor", "%s («%s»): «Задержу оплату на день, извините!»" % [t["name"], PropertyCatalog.info(pid).get("name", pid)])
		else:
			var pay := int(t["rent"]) * (1 + int(t["late"]))
			t["late"] = 0
			t["earned"] = int(t["earned"]) + pay
			Bank.credit(pay, "Аренда: " + String(PropertyCatalog.info(pid).get("name", pid)))
		if r > 0.95:
			var c := int(int(t["rent"]) * randf_range(0.5, 1.2))
			PhoneData.message("realtor", "%s: «У нас протёк кран, нужен ремонт за $%d.»" % [t["name"], c], true, [["Оплатить ремонт", "rent_fix"], ["Отказать", "rent_nofix"]], {"id": pid, "cost": c})
	for p2 in (st()["lease"] as Dictionary).keys():
		var pid2 := String(p2)
		var l: Dictionary = (st()["lease"] as Dictionary)[pid2]
		if Game.charge(int(l["rent"]), "Аренда жилья: " + String(PropertyCatalog.info(pid2).get("name", pid2))) > 0:
			l["late"] = int(l["late"]) + 1
			if int(l["late"]) >= 3:
				end_lease(pid2, true)
				PhoneData.message("realtor", "За неуплату договор аренды «%s» расторгнут." % PropertyCatalog.info(pid2).get("name", pid2), true)
			else:
				PhoneData.message("realtor", "Аренда «%s» не оплачена (%d-й день). На третий день договор расторгнут." % [PropertyCatalog.info(pid2).get("name", pid2), int(l["late"])], true)
		else:
			l["late"] = 0

# ------------------------------------------------------------------ furniture
static func placed(pid: String) -> Array:
	var f: Dictionary = st()["furniture"]
	if not f.has(pid):
		f[pid] = []
	return f[pid]

static func comfort(pid: String) -> int:
	var c := 0
	var seen := {}
	for f in (st()["furniture"] as Dictionary).get(pid, []):
		var id := String(f["f"])
		if FURNITURE.has(id):
			seen[id] = int(seen.get(id, 0)) + 1
			c += int(FURNITURE[id][3]) if int(seen[id]) == 1 else 1       # ten equal sofas are not cosy
	return c

static func comfort_text(c: int) -> String:
	return "роскошно" if c >= 60 else ("очень уютно" if c >= 35 else ("уютно" if c >= 18 else ("скромно" if c >= 6 else "пусто")))

# ------------------------------------------------------------------ offices
static func office() -> String:
	var best := ""
	for p in Game.owned_properties:
		if kind(String(p)) == "office" and (best == "" or int(OFFICE_SLOTS.get(String(p), 2)) > int(OFFICE_SLOTS.get(best, 0))):
			best = String(p)
	return best

static func has_office() -> bool:
	return office() != ""

static func office_slots() -> int:
	return int(OFFICE_SLOTS.get(office(), 0)) if has_office() else 0
