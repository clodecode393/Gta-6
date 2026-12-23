class_name Land
extends RefCounted
## Building land: the plots that can be bought, what stands on them (own dealerships, factories, underground
## parkings; some buildings are for sale ready made) and the money side of it. The places are prepared by
## WorldGen (level ground, no trees, no lamp in the driveway), the buildings are put up by EmpireWorld.
##
## In a plot's own frame the street is at +Z, X runs along it, the origin is the middle of the plot.
## Saved in Game.life["empire"]["land"]: {plot id: {"kind": "" | "dealer" | "factory" | "parking", …}}

## id, name, block of the city or rectangle beside a road, the side with the street, price of the land,
## the building that stands there for sale ([kind, preset, its price] or [])
const PLOTS := [
	["down", "Даунтаун, у башни Кейна", Vector2i(2, -2), Vector2(0, 1), 1900000, []],
	["biz", "Деловой квартал", Vector2i(2, -11), Vector2(0, 1), 2300000, []],
	["mid", "Мидтаун, центр", Vector2i(8, -2), Vector2(0, 1), 880000, ["dealer", "mid", 1650000]],
	["mid2", "Мидтаун, восток", Vector2i(15, -5), Vector2(1, 0), 940000, []],
	["rust", "Ржавый квартал", Vector2i(-16, -1), Vector2(0, 1), 290000, ["dealer", "rust", 420000]],
	["south", "Саут-Сайд", Vector2i(1, 7), Vector2(0, -1), 380000, ["parking", "south", 1250000]],
	["palm", "Палм-Вэлли", Vector2i(-21, 1), Vector2(0, -1), 620000, []],
	["seco", "Пуэбло-Секо, центр", Vector2i(-31, 0), Vector2(0, 1), 210000, []],
	["lag", "Лагуна-Бэй, центр", Vector2i(30, -1), Vector2(0, 1), 990000, ["dealer", "lag", 3400000]],
	["air1", "Промзона у аэропорта", Rect2(-1653, 1736, 150, 110), Vector2(0, -1), 460000, ["factory", "air1", 5200000]],
	["air2", "Аэропорт, грузовой терминал", Rect2(-1424, 1569, 110, 150), Vector2(-1, 0), 470000, []],
	["air3", "Аэропорт, северная сторона", Rect2(-1893, 1594, 150, 110), Vector2(0, 1), 450000, []],
	["farm1", "Северные фермы, у реки", Rect2(-126, -1824, 110, 150), Vector2(1, 0), 190000, []],
	["farm2", "Северные фермы, шоссе", Rect2(-469, -2384, 150, 110), Vector2(0, -1), 170000, []],
	["farm3", "Северные фермы, юг", Rect2(-726, -1596, 110, 150), Vector2(1, 0), 200000, []],
	["seco2", "Пустыня у Пуэбло-Секо", Rect2(-3464, 81, 110, 150), Vector2(-1, 0), 120000, []],
	["seco3", "Пуэбло-Секо, северный въезд", Rect2(-3639, -486, 150, 110), Vector2(0, 1), 130000, []],
	["isle1", "Лагуна, у пляжа", Rect2(4096, -159, 110, 150), Vector2(-1, 0), 560000, []],
	["isle2", "Лагуна, южный берег", Rect2(3585, 616, 150, 110), Vector2(0, -1), 520000, []],
	["down2", "Даунтаун, запад", Vector2i(-3, -5), Vector2(0, 1), 1750000, []],
	["biz2", "Деловой квартал, восток", Vector2i(9, -11), Vector2(0, 1), 1600000, []],
	["mid3", "Мидтаун, север", Vector2i(10, -5), Vector2(0, 1), 860000, []],
	["mid4", "Мидтаун, парк", Vector2i(6, -4), Vector2(0, 1), 900000, []],
	["rust2", "Ржавый квартал, склады", Vector2i(-12, -4), Vector2(0, 1), 260000, []],
	["south2", "Саут-Сайд, площадь", Vector2i(0, 7), Vector2(0, -1), 360000, []],
	["palm2", "Палм-Вэлли, запад", Vector2i(-23, -3), Vector2(0, 1), 560000, []],
	["farm4", "Северные фермы, правый берег", Rect2(16, -1824, 110, 150), Vector2(-1, 0), 185000, []],
	["farm5", "Северные фермы, поля", Rect2(-233, -2526, 150, 110), Vector2(0, 1), 160000, []],
	["farm6", "Северные фермы, запад", Rect2(-1119, -2384, 150, 110), Vector2(0, -1), 160000, []],
	["farm7", "Северные фермы, развилка", Rect2(-584, -1596, 110, 150), Vector2(-1, 0), 195000, []],
	["air4", "Аэропорт, напротив промзоны", Rect2(-1653, 1594, 150, 110), Vector2(0, 1), 440000, []],
	["seco4", "Пуэбло-Секо, у холмов", Rect2(-3999, -486, 150, 110), Vector2(0, 1), 125000, []],
	["seco5", "Пуэбло-Секо, западный въезд", Rect2(-4326, -279, 110, 150), Vector2(1, 0), 115000, []],
	["seco7", "Пустыня, старая дорога", Rect2(-3165, 16, 150, 110), Vector2(0, -1), 110000, []],
	["isle3", "Лагуна, северный берег", Rect2(3561, -726, 150, 110), Vector2(0, 1), 540000, []],
	["isle4", "Лагуна, восточный пляж", Rect2(4096, 201, 110, 150), Vector2(-1, 0), 550000, []],
	["port1", "Порт, складская сторона", Rect2(2176, 1905, 110, 150), Vector2(-1, 0), 430000, []],
	# (on the water: size, metres from the edge to the road)
	["quay1", "Порт, грузовой причал", Rect2(770, 2653, 220, 34), Vector2(0, -1), 1400000, [], "quay", 6.0],
	["club1", "Набережная у марины", Rect2(2085, 1290, 80, 60), Vector2(-1, 0), 1100000, [], "club", 38.0],
]
## how wealthy the neighbourhood is (people's budgets) and how many pass by
const PLACE := {"quay1": [1.0, 1.0], "club1": [1.8, 1.0], "down": [1.9, 1.35], "biz": [2.1, 1.25], "mid": [1.15, 1.25], "mid2": [1.3, 1.15], "rust": [0.55, 0.9], "south": [0.75, 1.0],
	"palm": [1.2, 0.8], "seco": [0.6, 0.65], "lag": [1.7, 0.95], "air1": [0.9, 0.7], "air2": [0.95, 0.75], "air3": [0.9, 0.65],
	"farm1": [0.8, 0.5], "farm2": [0.8, 0.55], "farm3": [0.8, 0.5], "seco2": [0.6, 0.45], "seco3": [0.6, 0.55], "isle1": [1.8, 0.8], "isle2": [1.6, 0.75],
	"down2": [1.7, 1.3], "biz2": [1.9, 1.2], "mid3": [1.15, 1.2], "mid4": [1.2, 1.25], "rust2": [0.55, 0.85], "south2": [0.75, 1.0], "palm2": [1.15, 0.8], "farm4": [0.8, 0.5], "farm5": [0.8, 0.45],
	"farm6": [0.8, 0.45], "farm7": [0.8, 0.5], "air4": [0.9, 0.65], "seco4": [0.6, 0.5], "seco5": [0.6, 0.5], "seco7": [0.6, 0.45], "isle3": [1.7, 0.8], "isle4": [1.8, 0.8], "port1": [0.9, 0.75]}
const KINDS := {"dealer": "Автосалон", "factory": "Автозавод", "parking": "Подземный паркинг"}

static func st() -> Dictionary:
	return Game.life["empire"]["land"]

static func row(id: String) -> Array:
	for p in PLOTS:
		if String(p[0]) == id:
			return p
	if PrivateIsles.is_site(id) and not PrivateIsles.row(id).is_empty():
		return [id, PrivateIsles.site_name(id), null, PrivateIsles.row(id)[2], 0, []]      # (a site on a private island)
	return []

static func ids() -> Array:
	return PLOTS.map(func(p: Array) -> String: return String(p[0]))

static func plot_name(id: String) -> String:
	var r := row(id)
	return String(r[1]) if not r.is_empty() else id

## the prepared place in the world: {id, pos (the ground in the middle), w (along the street), d, yaw, face, apron}
static func place(id: String) -> Dictionary:
	return GameWorld.gen_ref.plots.get(id, {}) if GameWorld.gen_ref else {}

static func frame(id: String) -> Transform3D:
	var p := place(id)
	return Transform3D(Basis(Vector3.UP, float(p["yaw"])), p["pos"]) if not p.is_empty() else Transform3D()

static func kind_name(k: String) -> String:
	return String(Firm.KINDS[k]["name"]) if Firm.is_kind(k) else String(KINDS.get(k, "Участок земли"))

static func wealth(id: String) -> float:
	return float((PLACE.get(id, [1.0, 1.0]) as Array)[0])

static func traffic(id: String) -> float:
	return float((PLACE.get(id, [1.0, 1.0]) as Array)[1])

static func owned(id: String) -> bool:
	return st().has(id)

static func all_owned() -> Array:
	return ids().filter(func(i: String) -> bool: return owned(i)) + st().keys().filter(func(i: String) -> bool: return PrivateIsles.is_site(i))

## what the player has built (or bought) there; {} when the land is not his
static func site(id: String) -> Dictionary:
	return st().get(id, {})

static func kind_of(id: String) -> String:
	return String(site(id).get("kind", ""))

## own places of a kind, in the order of the list
static func of_kind(kind: String) -> Array:
	return ids().filter(func(i: String) -> bool: return kind_of(i) == kind)

## what is for sale there ready made: {} once the plot belongs to the player
static func offer(id: String) -> Dictionary:
	if owned(id):
		return {}
	if CityGrow.done(id):
		return CityGrow.house(id)
	var r := row(id)
	if r.is_empty() or (r[5] as Array).is_empty():
		return {}
	match String(r[5][0]):
		"dealer": return Dealers.preset(String(r[5][1]))
		"factory": return Factory.preset(String(r[5][1]))
		"parking": return Parking.preset(String(r[5][1]))
	return {}

## what stands on the plot now, the player's or somebody else's
static func building(id: String) -> Dictionary:
	return site(id) if owned(id) else offer(id)

static func price(id: String) -> int:
	var r := row(id)
	return 0 if r.is_empty() else int(r[4]) + CityGrow.price(id) + (0 if (r[5] as Array).is_empty() else int(r[5][2]))

static func buy(id: String) -> String:
	if row(id).is_empty():
		return "Такого участка нет."
	if owned(id):
		return "Этот участок уже ваш."
	if PrivateIsles.is_site(id):
		return PrivateIsles.buy(PrivateIsles.isle_of(id))
	if CityGrow.busy(id):
		return "Здесь идёт стройка: участок продадут, когда дом достроят."
	var o := offer(id)
	if not Game.spend(price(id), "Покупка: " + plot_name(id)):
		return "Не хватает денег: нужно $%s." % Life.fmt(price(id))
	_hand_over(id, o, price(id))
	return ""

static func _hand_over(id: String, o: Dictionary, paid: int) -> void:
	var s := o.duplicate(true) if not o.is_empty() else {"kind": ""}
	s["land_paid"] = paid
	s["since"] = Game.day
	st()[id] = s
	Progress.add_xp(120, "biz")
	Progress.count("land")
	changed(id)

## a building with its land for nothing (the cheat window): one that stands ready, else a new one on free land.
## Returns the plot or "" when there is no land left
static func gift(kind: String) -> String:
	for id: String in ids():
		if not owned(id) and String(offer(id).get("kind", "")) == kind:
			_hand_over(id, offer(id), 0)
			return id
	for id2: String in ids():
		if kind_of(id2) == "" and (owned(id2) or offer(id2).is_empty()) and not place(id2).is_empty() and not place(id2).has("size"):
			if kind == "factory" and not Factory.fits(id2, "s"):
				continue
			_hand_over(id2, Dealers.new_building("s") if kind == "dealer" else Factory.new_building("s"), 0)
			return id2
	return ""

## what the land and the building bring when sold: the land its price, the building most of what was put into it
static func value(id: String) -> int:
	if not owned(id):
		return price(id)
	var r := row(id)
	var s := site(id)
	var v := float(r[4])
	match kind_of(id):
		"dealer": v += Dealers.building_cost(s) * 0.75 + Dealers.goods_value(s)
		"factory": v += Factory.building_cost(s) * 0.75 + Factory.goods_value(s)
		"parking": v += Parking.building_cost(s) * 0.75
		_:
			if Firm.is_kind(kind_of(id)):
				v += Firm.cost(s) * 0.75
	return int(v)

static func total_value() -> int:
	var t := 0
	for i in all_owned():
		t += value(String(i))
	return t

static func sell(id: String) -> String:
	if not owned(id):
		return "Это не ваш участок."
	if PrivateIsles.is_site(id):
		return "Участки острова продаются только вместе с островом."
	var e := can_leave(id)
	if e != "":
		return e
	var v := value(id)
	Dealers.clear_out(id)
	Parking.clear_out(id)
	st().erase(id)
	Bank.credit(v, "Продажа: " + plot_name(id))
	changed(id)
	return ""

## the building goes, the land stays
static func demolish(id: String) -> String:
	if kind_of(id) == "":
		return "Здесь ничего не построено."
	var e := can_leave(id)
	if e != "":
		return e
	Dealers.clear_out(id)
	Parking.clear_out(id)
	var s := site(id)
	if Firm.is_kind(kind_of(id)):
		Bank.credit(int(Firm.cost(s) * 0.4), "Снос, материалы: " + String(s["name"]))
	st()[id] = {"kind": "", "land_paid": int(s.get("land_paid", 0)), "since": int(s.get("since", Game.day))}
	changed(id)
	return ""

static func can_leave(id: String) -> String:
	var w := GameWorld.instance
	if w != null and w.empire != null and w.empire.player_inside(id):
		return "Сначала выйдите оттуда."
	return ""

## a new building of the player's: the kind's own class has already taken the money and made the record
static func build(id: String, s: Dictionary) -> void:
	var old := site(id)
	s["land_paid"] = int(old.get("land_paid", 0))
	s["since"] = Game.day
	st()[id] = s
	Progress.add_xp(200, "biz")
	changed(id)

## the building in the world is out of date
static func changed(id: String) -> void:
	var w := GameWorld.instance
	if w != null and w.empire != null:
		w.empire.refresh(id)

static func income_estimate() -> int:
	return Dealers.total_estimate() + Factory.total_estimate() + Parking.total_estimate() + Firm.total_estimate()
