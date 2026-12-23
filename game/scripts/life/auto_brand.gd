class_name AutoBrand
extends RefCounted
## AUTOMOTIVE EMPIRE: the player's own car make. A brand (name, logo, colours) and any number of models. A model is
## a "design": a flat dictionary of choices and sliders (saved as it is). spec() turns it into the same kind of
## specification every other car has (VehicleCatalog), so an own car is an ordinary vehicle: it drives, burns
## fuel, takes damage, is parked, insured, tuned and sold like the others. CustomCar builds what is special about it.

static func st() -> Dictionary:
	return Game.life["empire"]

static func brand() -> Dictionary:
	return st()["brand"]

static func has_brand() -> bool:
	return String(brand().get("name", "")) != ""

## goes up with every change of the make or its models (lists on the screen look at it)
static var rev := 0

## everything on file; models that were deleted stay here as long as a car of them exists somewhere
static func filed() -> Array:
	return st()["models"]

## the range as the player sees it
static func models() -> Array:
	return filed().filter(func(m: Dictionary) -> bool: return not bool(m.get("gone", false)))

static func model(id: String) -> Dictionary:
	for m in filed():
		if String(m["id"]) == id:
			return m
	return {}

# ------------------------------------------------------------------ what can be chosen
## body: [name, length, width, height, kg, worth of the bare body $, usual hp, wheel radius, drag area m2]
const BODIES := {
	"hatch": ["Хэтчбек", 4.1, 1.79, 1.46, 1080, 8000, 120, 0.32, 0.66],
	"sedan": ["Седан", 4.75, 1.85, 1.44, 1450, 12000, 200, 0.33, 0.62],
	"wagon": ["Универсал", 4.8, 1.86, 1.47, 1560, 13000, 200, 0.34, 0.67],
	"luxury": ["Лимузин", 5.4, 1.97, 1.50, 2100, 45000, 420, 0.38, 0.70],
	"coupe": ["Купе", 4.6, 1.89, 1.34, 1420, 17000, 300, 0.34, 0.60],
	"roadster": ["Родстер", 4.3, 1.86, 1.24, 1300, 16000, 260, 0.33, 0.62],
	"rear911": ["Спорткар", 4.5, 1.87, 1.29, 1380, 35000, 420, 0.34, 0.58],
	"mid": ["Суперкар", 4.58, 1.96, 1.18, 1390, 105000, 620, 0.35, 0.62],
	"wedge": ["Суперкар-клин", 4.70, 2.00, 1.15, 1430, 115000, 680, 0.35, 0.63],
	"hyper": ["Гиперкар", 4.65, 2.03, 1.15, 1350, 520000, 1200, 0.36, 0.60],
	"proto": ["Гоночный прототип", 4.72, 2.00, 1.06, 980, 340000, 900, 0.35, 0.56],
	"suv": ["Внедорожник", 4.85, 1.97, 1.70, 1950, 18000, 280, 0.39, 0.84],
	"suv_coupe": ["Кросс-купе", 4.85, 2.00, 1.62, 1980, 24000, 330, 0.38, 0.80],
	"boxy": ["Рамный внедорожник", 4.70, 1.93, 1.92, 2150, 24000, 300, 0.42, 1.10],
	"pickup": ["Пикап", 5.50, 2.00, 1.85, 2100, 17000, 310, 0.42, 1.05],
}
const BODY_ORDER := ["hatch", "sedan", "wagon", "coupe", "roadster", "rear911", "mid", "wedge", "hyper", "proto", "suv", "suv_coupe", "boxy", "pickup", "luxury"]

## engine: [name, hp from, hp to, extra kg, cost $, sound, pitch, fuel use (0: electric), how much the boost does, group, rpm]
const ENGINES := {
	"i3": ["1.0 R3", 60, 130, -40, 1400, "engine_car", 1.12, 0.7, 0.6, "Обычные", 6500],
	"i4": ["2.0 R4 турбо", 110, 380, 0, 2600, "engine_car", 1.0, 1.0, 1.0, "Обычные", 6800],
	"diesel": ["3.0 дизель", 150, 420, 90, 5600, "engine_truck", 1.1, 0.8, 0.8, "Обычные", 4800],
	"el1": ["Электро, 1 мотор", 90, 350, 220, 7000, "engine_car", 1.5, 0.0, 0.2, "Обычные", 14000],
	"i6": ["3.0 R6", 240, 560, 60, 6200, "engine_sport", 1.06, 1.3, 0.8, "Спортивные", 7400],
	"v6": ["3.5 V6 битурбо", 280, 720, 50, 8400, "engine_sport", 0.98, 1.4, 1.0, "Спортивные", 7200],
	"v8": ["5.0 V8", 380, 920, 90, 13000, "engine_sport", 0.84, 1.8, 0.7, "Спортивные", 7600],
	"v10": ["5.2 V10", 520, 880, 80, 26000, "engine_super", 1.1, 2.0, 0.2, "Спортивные", 8700],
	"v12": ["6.5 V12", 580, 1080, 120, 42000, "engine_super", 1.0, 2.3, 0.2, "Спортивные", 8900],
	"w16": ["8.0 W16, 4 турбины", 1000, 1850, 230, 160000, "engine_super", 0.8, 3.0, 1.0, "Спортивные", 6900],
	"el4": ["Электро, 4 мотора", 450, 1950, 380, 38000, "engine_super", 1.6, 0.0, 0.3, "Спортивные", 18000],
	"r_i4": ["Раллийный 1.6 R4 турбо", 300, 680, -20, 48000, "engine_sport", 1.25, 1.7, 1.3, "Гоночные", 8500],
	"r_v6": ["Гоночный 1.6 V6 турбо", 600, 1150, 10, 190000, "engine_super", 1.28, 2.0, 1.2, "Гоночные", 15000],
	"r_v8": ["Гоночный 4.0 V8 битурбо", 560, 1300, 40, 145000, "engine_sport", 0.95, 2.4, 1.1, "Гоночные", 8600],
	"r_v10": ["Гоночный 3.0 V10", 720, 1050, -20, 260000, "engine_super", 1.45, 2.8, 0.1, "Гоночные", 19000],
	"r_v12": ["Гоночный 6.0 V12", 650, 1400, 70, 230000, "engine_super", 1.12, 3.0, 0.3, "Гоночные", 10500],
	"drag_v8": ["Драговый 8.2 V8 с компрессором", 1400, 3200, 160, 210000, "engine_truck", 1.5, 5.0, 1.4, "Гоночные", 9000],
	"r_el": ["Гоночный электро", 600, 2400, 260, 175000, "engine_super", 1.75, 0.0, 0.4, "Электро и гибриды", 24000],
	"hy_v6": ["Гибрид: V6 и 2 мотора", 480, 1050, 150, 92000, "engine_super", 1.08, 1.0, 1.0, "Электро и гибриды", 8500],
	"hy_v8": ["Гибрид: V8 и 3 мотора", 780, 1650, 210, 185000, "engine_super", 0.92, 1.3, 1.0, "Электро и гибриды", 8800],
	"turbine": ["Газовая турбина", 900, 2600, 60, 480000, "turbo_whine", 0.9, 4.0, 0.5, "Экспериментальные", 45000],
	"x50": ["«Импульс-50»: 0–100 за 50 мс", 2000, 5000, 90, 2500000, "engine_super", 1.9, 6.0, 0.6, "Экспериментальные", 60000],
}
const ENGINE_ORDER := ["i3", "i4", "diesel", "el1", "i6", "v6", "v8", "v10", "v12", "w16", "el4", "r_i4", "r_v6", "r_v8", "r_v10", "r_v12", "drag_v8", "hy_v6", "hy_v8", "r_el", "turbine", "x50"]
## [id, name, cost, gears, seconds without pull at a gear change]
const GEARBOX := [["manual", "Механика, 5 передач", 900, 5, 0.32], ["auto", "Автомат, 8 передач", 2200, 8, 0.16], ["sport", "Спортивный робот, 7", 5200, 7, 0.07],
	["race6", "Гоночная кулачковая, 6", 21000, 6, 0.035], ["race8", "Гоночная секвентальная, 8", 38000, 8, 0.018]]
const PADS := [["street", "Обычные", 80, 1.0], ["sport", "Спортивные", 420, 1.12], ["race", "Гоночные", 1500, 1.27]]
## rims: [id, name, cost, kg for the set, how the metal looks]
const RIM_MATS := [["steel", "Сталь", 150, 14], ["alloy", "Литой сплав", 700, 0], ["forged", "Кованый алюминий", 2600, -14], ["magnesium", "Магний", 5200, -20], ["carbon", "Карбон", 11000, -26]]
const RIM_SIZES := [15, 16, 17, 18, 19, 20, 21, 22]

const SOUNDS := [["", "Как у двигателя", 0], ["engine_car", "Спокойный", 200], ["engine_sport", "Спортивный выпуск", 1500], ["engine_super", "Гоночный", 4200], ["engine_truck", "Низкий рокот", 900]]
const BRAKES := [["steel", "Стальные", 500, 0.95], ["vent", "Вентилируемые", 1400, 1.25], ["sport", "Спортивные, 6 поршней", 4200, 1.7], ["carbon", "Карбон-керамика", 11000, 2.4]]
## [id, name, cost, travel m, sport level (stiffer and lower), grip]
const SUSPENSION := [["comfort", "Мягкая", 900, 0.24, 0, 0.97], ["normal", "Обычная", 700, 0.22, 0, 1.0], ["sport", "Спортивная", 3200, 0.2, 1, 1.05],
	["race", "Гоночная", 9500, 0.18, 2, 1.1], ["offroad", "Внедорожная", 2800, 0.32, 0, 0.98]]
const DRIVES := [["fwd", "Передний", 0], ["rwd", "Задний", 600], ["awd", "Полный", 2600]]

## parts that change the shape: key -> [[value, name, cost $]…]
const PARTS := {
	"grille": [["mesh", "Сетка", 200], ["bar", "Хромированная планка", 320], ["upright", "Классическая вертикальная", 1500], ["upright_mesh", "Высокая сетка", 900],
		["trident", "Вертикальные рёбра", 700], ["aston", "Овал с рёбрами", 750], ["frame", "Большая в рамке", 500], ["horseshoe", "Подкова", 1200], ["none", "Без решётки", 100]],
	"lights": [["slim", "Узкие", 600], ["round", "Круглые", 420], ["quad", "Четыре круглые", 700], ["strip", "Световая линия", 1200], ["blade", "Лезвия", 1500], ["vert", "Вертикальные", 800]],
	"fbump": [["std", "Обычный", 300], ["sport", "Спортивный", 900], ["splitter", "Со сплиттером", 2400], ["race", "Гоночный с крылышками", 4800], ["bar", "С кенгурятником", 700], ["ducts", "С воздуховодами", 1700]],
	"hood": [["flat", "Гладкий", 0], ["scoop", "С воздухозаборником", 600], ["vents", "С жабрами", 900], ["ribs", "С рёбрами", 350], ["power", "С горбом", 500], ["race", "Гоночный: заборник и жабры", 3200]],
	"tail": [["split", "Раздельные", 400], ["bar", "Сплошная линия", 900], ["round", "Четыре круглых", 500], ["vertical", "Вертикальные", 450], ["blade", "Лезвия", 1100]],
	"rbump": [["std", "Обычный", 300], ["sport", "Спортивный", 800], ["diffuser", "С диффузором", 2600], ["offroad", "С защитой", 600]],
	"wing": [["", "Без спойлера", 0], ["lip", "Кромка", 300], ["small", "Утиный хвост", 700], ["roof", "На крыше", 600], ["big", "Антикрыло", 3200], ["gt", "Гоночное двойное", 7800], ["swan", "На «лебединых шеях»", 9500], ["fin", "С плавником", 6800]],
	"exhaust": [["", "Скрытый", 0], ["twin", "Две трубы", 500], ["quad", "Четыре трубы", 1400], ["center", "По центру", 1100], ["side", "Боковой", 1300]],
	"skirts": [["std", "Обычные", 0], ["sport", "Спортивные", 900], ["steps", "Подножки", 500]],
	"fenders": [["", "Обычные", 0], ["wide", "Широкие", 1500], ["gt", "Гоночные с жалюзи", 4200], ["plastic", "Чёрные накладки", 400]],
	"doors": [["std", "Обычные", 0], ["smooth", "Гладкие без ручек", 700], ["carbon", "Карбоновые", 4200], ["race", "Гоночные с сеткой", 3600]],
	"roof": [["body", "В цвет кузова", 0], ["second", "Второго цвета", 400], ["black", "Чёрная", 300], ["glass", "Стеклянная", 1800], ["rails", "С рейлингами", 350]],
	"stripe": [["", "Без полос", 0], ["double", "Две гоночные полосы", 500], ["single", "Широкая полоса", 400], ["side", "Полосы по бокам", 400], ["lower", "Нижняя часть", 700], ["nose", "Нос и корма", 900], ["diag", "Гоночные диагонали", 1200], ["check", "Клетка", 1300]],
	"rim": [["five", "Пять спиц", 800], ["multi", "Много спиц", 1100], ["disc", "Диск", 700], ["turbine", "Турбина", 1500], ["split", "Двойные спицы", 1400], ["mesh", "Паутина", 1700], ["star", "Звезда", 1200], ["aero", "Аэродинамические", 2600], ["deep", "Глубокая полка", 2100], ["race", "Гоночные, одна гайка", 3400], ["steel", "Стальной штамп", 200]],
}
## [key, name, what the slider does]
const SHAPE := [["l", "Длина"], ["w", "Ширина"], ["h", "Высота"], ["hood_len", "Длина капота"], ["nose", "Высота носа"], ["belt", "Линия окон"], ["roofline", "Длина крыши"], ["deck", "Высота кормы"], ["wheel", "Размер колёс"]]
const FINISH := [["gloss", "Глянец", 0], ["metallic", "Металлик", 600], ["matte", "Матовая", 1800], ["chrome", "Хром", 5500]]
## salon: [value, name, cost, comfort]
const SEATS := [["fabric", "Ткань", 500, 0], ["eco", "Эко-кожа", 1100, 1], ["leather", "Кожа", 3200, 2], ["alcantara", "Алькантара", 4600, 3], ["race", "Гоночные ковши", 5200, 2]]
const TRIMS := [["plastic", "Пластик", 200, 0], ["metal", "Алюминий", 900, 1], ["wood", "Дерево", 1800, 2], ["carbon", "Карбон", 3800, 3]]
const EDITIONS := [["std", "Обычная", 1.0, 1.0], ["sport", "Спортивная", 1.05, 1.1], ["premium", "Премиальная", 1.14, 1.24], ["limited", "Ограниченная серия", 1.12, 1.45]]

## paints offered in the designer (any colour can be mixed too)
const COLORS := ["b01418", "e8e8ea", "0c0c0e", "8e9196", "14387c", "0f5c3a", "f0b414", "f2690c", "2bb5c8", "5a2486", "6a4a30", "d8c9a8", "ff4f8b", "7ccf2a", "34404c", "7a0f1e"]
const SALON_COLORS := ["15151a", "3a2a20", "7a4a2a", "c8b490", "e6e2da", "7a1216", "1c2c50", "24443a", "5a5c62", "c06a20"]

## a fresh design for a body type
static func new_design(body := "sedan") -> Dictionary:
	var b: Array = BODIES[body]
	var fast: bool = body in ["mid", "wedge", "hyper", "rear911", "proto"]
	var tall: bool = body in ["suv", "suv_coupe", "boxy", "pickup"]
	var d := {"id": "", "name": "", "ed": "std", "limit": 0, "made": 0, "sold": 0, "body": body,
		"grille": "none" if fast else ("bar" if tall else "mesh"), "lights": "blade" if fast else "slim", "fbump": "splitter" if fast else "std", "hood": "flat",
		"tail": "bar" if fast else "split", "rbump": "diffuser" if fast else "std", "wing": "big" if body == "hyper" else "gt" if body == "proto" else ("small" if fast else ""),
		"exhaust": "center" if fast else "twin", "skirts": "sport" if fast else ("steps" if tall else "std"), "fenders": "plastic" if body in ["boxy", "pickup"] else "",
		"roof": "body", "stripe": "", "rim": "split" if fast else "five", "finish": "metallic",
		"c1": COLORS[4], "c2": COLORS[1], "rimc": "c8cad0", "seatc": SALON_COLORS[0], "trimc": SALON_COLORS[0], "seat": "leather" if fast or body == "luxury" else "fabric",
		"trim": "carbon" if fast else ("wood" if body == "luxury" else "plastic"), "emblem": 1, "script": 1, "tint": 0,
		"engine": "v8" if fast else ("v6" if tall or body == "luxury" else "i4"), "hp": int(b[6]), "top": 0.9, "acc": 0.5, "hand": 0.75 if fast else 0.45,
		"brakes": "sport" if fast else "vent", "susp": "sport" if fast else ("offroad" if body == "boxy" else "normal"), "drive": "awd" if fast or tall else "rwd", "sound": "",
		"box": "sport" if fast else "auto", "pads": "sport" if fast else "street", "rimm": "forged" if fast else "alloy", "rimd": 20 if fast else 18,
		"doors": "std", "number": "", "numc": "ffffff", "sticker": "", "tyres": "sport" if fast else "road", "shape": {}, "setup": {}}
	if body == "hyper":
		d["engine"] = "w16"
	elif body in ["mid", "wedge"]:
		d["engine"] = "v10"
	elif body == "proto":
		d.merge({"engine": "r_v8", "hp": 900, "box": "race6", "pads": "race", "brakes": "carbon", "susp": "race", "seat": "race", "trim": "carbon", "tyres": "slick", "rim": "race", "rimm": "magnesium", "wing": "gt",
			"fbump": "race", "fenders": "gt", "doors": "race", "number": "27", "stripe": "diag", "hood": "vents"}, true)
	elif body == "hatch":
		d["drive"] = "fwd"
	return fix(d)

## keeps a design inside what is possible (also those from older saves): unknown values fall back, hp fits the engine
static func fix(d: Dictionary) -> Dictionary:
	if not BODIES.has(String(d.get("body", ""))):
		d["body"] = "sedan"
	if not ENGINES.has(String(d.get("engine", ""))):
		d["engine"] = "i4"
	for k in PARTS.keys():
		if not d.has(k) or row(PARTS[k], String(d[k])).is_empty():
			d[k] = PARTS[k][0][0]
	for t in [["finish", FINISH], ["seat", SEATS], ["trim", TRIMS], ["ed", EDITIONS], ["brakes", BRAKES], ["susp", SUSPENSION], ["drive", DRIVES], ["sound", SOUNDS], ["box", GEARBOX], ["pads", PADS], ["rimm", RIM_MATS]]:
		if row(t[1], String(d.get(t[0], "?"))).is_empty():
			d[t[0]] = t[1][0][0]
	for t2 in [["c1", "14387c"], ["c2", "e8e8ea"], ["rimc", "c8cad0"], ["seatc", "15151a"], ["trimc", "15151a"], ["name", ""], ["id", ""], ["made", 0], ["sold", 0], ["limit", 0], ["emblem", 1], ["script", 1], ["tint", 0], ["rimd", 18], ["number", ""], ["numc", "ffffff"], ["sticker", ""], ["tyres", "road"],
			["top", 0.9], ["acc", 0.5], ["hand", 0.5]]:
		if not d.has(t2[0]):
			d[t2[0]] = t2[1]
	if not d.get("shape") is Dictionary:
		d["shape"] = {}
	if not Tyres.has(String(d["tyres"])):
		d["tyres"] = "road"
	d["rimd"] = clampi(int(d["rimd"]), 15, 22)
	if not d.get("setup") is Dictionary or (d["setup"] as Dictionary).is_empty():
		d["setup"] = RaceSetup.standard(d["tyres"])
	(d["setup"] as Dictionary)["tyre"] = d["tyres"]
	RaceSetup.fix(d["setup"], d["tyres"])
	for s in SHAPE:
		d["shape"][s[0]] = clampf(float((d["shape"] as Dictionary).get(s[0], 0.0)), -1.0, 1.0)
	var e: Array = ENGINES[d["engine"]]
	d["hp"] = clampi(int(d.get("hp", e[1])), int(e[1]), int(e[2]))
	for k2 in ["top", "acc", "hand"]:
		d[k2] = clampf(float(d[k2]), 0.0, 1.0)
	return d

static func row(list: Array, value: String) -> Array:
	for r in list:
		if String(r[0]) == value:
			return r
	return []

static func option_name(key: String, value: String) -> String:
	var r := row(PARTS.get(key, []), value)
	return String(r[1]) if not r.is_empty() else value

# ------------------------------------------------------------------ design -> car
static func mass_of(d: Dictionary) -> float:
	var b: Array = BODIES[d["body"]]
	var sh: Dictionary = d["shape"]
	var m := float(b[4]) * (1.0 + 0.09 * float(sh["l"]) + 0.05 * float(sh["w"]) + 0.03 * float(sh["h"])) + float(ENGINES[d["engine"]][3])
	m += 60.0 if d["drive"] == "awd" else 0.0
	m -= 45.0 if d["brakes"] == "carbon" else 0.0
	m -= 60.0 if d["seat"] == "race" else 0.0
	m -= 40.0 if d["trim"] == "carbon" else 0.0
	m += 45.0 if d["ed"] == "premium" else 0.0
	m += float(row(RIM_MATS, d["rimm"])[3]) + 1.5 * (int(d["rimd"]) - 18)
	m -= {"carbon": 25.0, "race": 38.0}.get(String(d["doors"]), 0.0)
	return m

## the fastest this body can go with this power (air drag), km/h
static func top_limit(d: Dictionary) -> float:
	var b: Array = BODIES[d["body"]]
	var sh: Dictionary = d["shape"]
	var cda := float(b[8]) * (1.0 + 0.06 * float(sh["w"]) + 0.09 * float(sh["h"]))
	cda *= {"big": 1.06, "gt": 1.12, "swan": 1.09, "fin": 1.07}.get(String(d["wing"]), 1.0)
	cda *= {"race": 1.05, "bar": 1.08, "ducts": 1.02}.get(String(d["fbump"]), 1.0)
	var watts := float(d["hp"]) * 745.7 * 0.86
	return clampf(3.6 * pow(watts / (0.5 * 1.2 * cda), 1.0 / 3.0) * (1.0 - 0.05 * float(d["acc"])), 90.0, 620.0 if d["engine"] == "x50" else 480.0)

static func top_of(d: Dictionary) -> float:
	return roundf(top_limit(d) * lerpf(0.55, 1.0, float(d["top"])))

static func downforce_of(d: Dictionary) -> float:
	var f := 0.0
	f += {"lip": 0.15, "small": 0.35, "roof": 0.2, "big": 1.0, "gt": 1.7, "swan": 2.0, "fin": 1.6}.get(String(d["wing"]), 0.0)
	f += {"splitter": 0.35, "race": 0.7, "sport": 0.1, "ducts": 0.3}.get(String(d["fbump"]), 0.0)
	f += 0.45 if d["rbump"] == "diffuser" else 0.0
	f += 0.4 if d["body"] in ["mid", "wedge", "hyper"] else (0.9 if d["body"] == "proto" else 0.0)
	f += 0.15 if d["hood"] in ["vents", "race"] else 0.0
	f += 0.2 if d["fenders"] == "gt" else 0.0
	return f

static func shape_of(d: Dictionary) -> Dictionary:
	var b: Dictionary = VehicleCatalog.BODY[d["body"]]
	var sh: Dictionary = d["shape"]
	var o := {}
	o["hood"] = clampf(float(b["hood"]) + 0.05 * float(sh["hood_len"]), 0.17, 0.5)
	o["rf"] = clampf(float(b["rf"]) + 0.045 * float(sh["hood_len"]), float(o["hood"]) + 0.05, 0.62)
	o["nose"] = clampf(float(b["nose"]) + 0.07 * float(sh["nose"]), 0.25, 0.72)
	o["belt"] = clampf(float(b["belt"]) + 0.05 * float(sh["belt"]), 0.46, 0.7)
	o["deck"] = clampf(float(b["deck"]) + 0.07 * float(sh["deck"]), 0.44, 0.74)
	var tx := float(b.get("tx", 0.97))
	o["rr"] = clampf(float(b["rr"]) + 0.07 * float(sh["roofline"]), float(o["rf"]) + 0.09, (tx - 0.05) if String(b["tail"]) in ["notch", "fast", "mid", "pickup"] else 0.985)
	return o

static func spec(d0: Dictionary) -> Dictionary:
	var d := fix(d0)
	var b: Array = BODIES[d["body"]]
	var sh: Dictionary = d["shape"]
	var e: Array = ENGINES[d["engine"]]
	var hp := int(d["hp"])
	var kg := mass_of(d)
	var L := float(b[1]) * (1.0 + 0.09 * float(sh["l"]))
	var W := float(b[2]) * (1.0 + 0.05 * float(sh["w"]))
	var H := float(b[3]) * (1.0 + 0.07 * float(sh["h"]))
	var su := row(SUSPENSION, d["susp"])
	var br := row(BRAKES, d["brakes"])
	var ev := float(e[7]) == 0.0
	var s := RealCars.make_spec(String(brand().get("name", "Своя марка")), String(d["name"]) if String(d["name"]) != "" else "Модель", String(d["body"]), L, W, H, hp, int(kg), 400.0, 0.0, 1, String(d["drive"]), {})
	s["name"] = ("%s %s" % [s["brand"], s["model"]]).strip_edges()
	s["top"] = top_of(d)
	s["power"] = (3500.0 + hp * 25.0) * lerpf(0.86, 1.2, float(d["acc"]))
	s["grip"] = clampf(lerpf(1.2, 1.95, float(d["hand"])) * float(su[5]) + minf(hp, 1500.0) / 6000.0 + (0.12 if d["body"] == "proto" else 0.0) - (0.12 if d["body"] in ["suv", "suv_coupe", "boxy", "pickup"] else 0.0), 1.05, 2.4)
	# what the player's own research centre has found out
	s["top"] = float(s["top"]) * (1.0 + Works.boost("top"))
	s["power"] = float(s["power"]) * (1.0 + Works.boost("power"))
	s["grip"] = float(s["grip"]) * (1.0 + Works.boost("grip"))
	s["brk"] = float(br[3]) * float(row(PADS, d["pads"])[3])
	var gb := row(GEARBOX, d["box"])
	s["eng"] = {"turbo": float(e[8]), "gears": int(gb[3]), "gap": float(gb[4]), "rpm": int(e[10]), "x": d["engine"] == "x50"}
	s["setup"] = (d["setup"] as Dictionary).duplicate()
	s["fuel_use"] = maxf(float(e[7]), 0.2)
	s["susp"] = float(su[3])
	s["susp_lvl"] = int(su[4])
	s["downforce"] = downforce_of(d)
	s["wr"] = float(b[7]) * (1.0 + 0.1 * float(sh["wheel"]))
	s["sound"] = String(d["sound"]) if String(d["sound"]) != "" else String(e[5])
	s["pitch"] = float(e[6])
	s["ev"] = ev
	if ev:
		s["tank"] = 0.0
	s["own"] = String(d["id"])
	s["design"] = d
	s["shape"] = shape_of(d)
	s["seats"] = 2 if d["body"] in ["coupe", "mid", "wedge", "hyper", "roadster", "rear911", "proto"] else 4
	for k in ["grille", "lights", "tail", "wing", "exhaust", "tyres"]:
		s[k] = d[k]
	s["scoop"] = d["hood"] == "scoop"
	s["intakes"] = d["body"] in ["mid", "wedge", "hyper", "proto"]
	s["rails"] = d["roof"] == "rails"
	s["fenders"] = d["fenders"] == "plastic"
	s["tint"] = int(d["tint"])
	s["z100"] = snappedf(zero_100(s), 0.1)
	s["cost"] = unit_cost(d)
	s["price"] = worth(d)
	return s

## 0-100 km/h by the same forces Vehicle uses: the figure in the papers is what the car really does
static func zero_100(s: Dictionary, setup := {}) -> float:
	var c := RaceSetup.coeff(s, RaceSetup.fix(setup.duplicate() if not setup.is_empty() else RaceSetup.factory(s)))
	if bool(c["x"]):
		return 0.05
	var m := float(s["mass"])
	var top := float(s["top"]) / 3.6 * float(c["top"])
	var pw := float(s["power"]) * float(c["pull"])
	var drag := pw * 0.3 / (top * top)
	var driven := 1.0 if String(s.get("drive", "rwd")) == "awd" else 0.54
	var mu := float(s["grip"]) * 0.9 * 1.05 * Tyres.grip(String(c["tyre"]), 0.0, 0.0, {"width": c["width"], "press": c["press"]})
	var v := 0.0
	var t := 0.0
	var g := 1
	var gap := 0.0
	while v < 27.78 and t < 60.0:
		var gc := RaceSetup.gear_curve(c, v, top)
		if int(gc[0]) > g:
			g = int(gc[0])
			gap = float(c["gap"])
		var f := pw * clampf(1.0 - pow(v / top, 3.0), 0.0, 1.0) * (1.0 + 0.6 * clampf(1.0 - v / 8.0, 0.0, 1.0)) * float(gc[2])
		if gap > 0.0:
			gap -= 0.02
			f *= 0.15
		f = minf(f, mu * (m * 9.81 * driven + v * v * float(c["aero"]) * 0.8 * driven))
		f -= v * v * drag * 0.5 + v * m * 0.02
		v += maxf(f, 1.0) / m * 0.02
		t += 0.02
	return t

## what a car with this set-up does: {top, z100, brake (m from 100), grip, down (kg at 200 km/h)}
static func figures(s: Dictionary, setup := {}) -> Dictionary:
	var su := RaceSetup.fix(setup.duplicate() if not setup.is_empty() else RaceSetup.factory(s))
	var c := RaceSetup.coeff(s, su)
	var ty := Tyres.grip(String(c["tyre"]), 0.0, 0.0, {"width": c["width"], "press": c["press"]})
	var g := float(s["grip"]) * 0.9 * ty
	var dec := minf(9.0 * float(s.get("brk", 1.0)) * float(c["bpow"]), g * 1.05 * float(c["brake_c"]) * 9.81)
	return {"top": float(s["top"]) * float(c["top"]), "z100": zero_100(s, su), "brake": 27.78 * 27.78 * 0.5 / dec, "grip": g * float(c["corner"]), "down": 55.6 * 55.6 * float(c["aero"]) * 0.8 / 9.81}

## grip on a dry road, in the rain and on snow
static func surfaces(s: Dictionary, setup := {}) -> Array:
	var su := RaceSetup.fix(setup.duplicate() if not setup.is_empty() else RaceSetup.factory(s))
	var c := RaceSetup.coeff(s, su)
	var g := float(s["grip"]) * 0.9 * float(c["corner"])
	var cond := {"width": c["width"], "press": c["press"]}
	return [g * Tyres.grip(String(c["tyre"]), 0.0, 0.0, cond), g * Tyres.grip(String(c["tyre"]), 1.0, 0.0, cond), g * Tyres.grip(String(c["tyre"]), 0.0, 1.0, cond)]

# ------------------------------------------------------------------ money
static func _options_cost(d: Dictionary) -> float:
	var c := 0.0
	for k in PARTS.keys():
		c += float(row(PARTS[k], d[k])[2])
	for t in [["finish", FINISH], ["seat", SEATS], ["trim", TRIMS], ["brakes", BRAKES], ["susp", SUSPENSION], ["drive", DRIVES], ["sound", SOUNDS], ["box", GEARBOX], ["pads", PADS], ["rimm", RIM_MATS]]:
		c += float(row(t[1], d[t[0]])[2])
	c += float(Tyres.DATA[d["tyres"]]["price"]) + 60.0 * (int(d["rimd"]) - 15)
	return c + 150.0 * int(d["emblem"]) + 90.0 * int(d["script"])

## what the materials and parts of one car cost the factory
static func unit_cost(d: Dictionary) -> int:
	var b: Array = BODIES[d["body"]]
	var hp := float(d["hp"])
	var c := float(b[5]) * 0.42 + float(ENGINES[d["engine"]][4]) + hp * 22.0 + pow(maxf(hp - 300.0, 0.0), 1.5) * 2.6 + _options_cost(d) * 0.8
	c += float(d["acc"]) * hp * 9.0 + float(d["hand"]) * (900.0 + hp * 6.0)
	c *= float(row(EDITIONS, d["ed"])[2])
	return int(c / 10.0) * 10

## salon and finish, 0…1
static func quality(d: Dictionary) -> float:
	return clampf((float(row(SEATS, d["seat"])[3]) + float(row(TRIMS, d["trim"])[3]) + (1.0 if d["finish"] != "gloss" else 0.0) + (1.5 if d["ed"] == "premium" else 0.0)) / 8.5, 0.0, 1.0)

static func rep() -> float:
	return clampf(float(brand().get("rep", 20.0)), 0.0, 100.0)

## what buyers think a new one is worth: power, class, finish, the good name of the make and how rare it is
static func worth(d: Dictionary) -> int:
	var b: Array = BODIES[d["body"]]
	var hp := float(d["hp"])
	var v := float(b[5]) + hp * 78.0 + pow(maxf(hp - 300.0, 0.0), 1.5) * 7.0 + _options_cost(d) * 1.15 + float(d["hand"]) * (1500.0 + hp * 9.0) + float(d["acc"]) * hp * 14.0
	v *= lerpf(0.94, 1.24, quality(d)) * float(row(EDITIONS, d["ed"])[3])
	if d["ed"] == "limited" and int(d["limit"]) > 0:
		v *= lerpf(1.35, 1.0, clampf((float(d["limit"]) - 10.0) / 190.0, 0.0, 1.0))
	v *= lerpf(0.9, 1.35, rep() / 100.0)
	return int(maxf(v, unit_cost(d) * 1.06) / 100.0) * 100

## drawings, prototypes and crash tests before the first car can be built; a restyling costs a fifth
static func develop_cost(d: Dictionary) -> int:
	var c := 12000.0 + unit_cost(d) * 1.6
	if String(d["id"]) != "":
		c *= 0.2
	return int(c / 100.0) * 100

const BRAND_FEE := 25000

## "" or what is wrong
static func found(nm: String, logo: Dictionary, c1: String, c2: String, slogan := "") -> String:
	nm = nm.strip_edges().left(18)
	if nm.length() < 2:
		return "Придумайте название: от 2 до 18 букв."
	for r in RealCars.CARS:
		if String(r[1]).to_lower() == nm.to_lower():
			return "Марка «%s» уже существует. Придумайте свою." % r[1]
	var new := not has_brand()
	if new and not Game.spend(BRAND_FEE, "Регистрация марки «%s»" % nm):
		return "Регистрация марки стоит $%s." % Life.fmt(BRAND_FEE)
	var b := brand()
	b["name"] = nm
	b["logo"] = logo.duplicate(true)
	b["c1"] = c1
	b["c2"] = c2
	b["slogan"] = slogan.strip_edges().left(40)
	if new:
		b["day"] = Game.day
		b["rep"] = 20.0
	register_all()
	return ""

## pays for the development and puts the model into the catalogue (or restyles an existing one)
static func save_model(d: Dictionary) -> String:
	if not has_brand():
		return "Сначала создайте свою марку."
	fix(d)
	d["name"] = String(d["name"]).strip_edges().left(20)
	if String(d["name"]) == "":
		return "Дайте модели имя."
	for m in models():
		if String(m["id"]) != String(d["id"]) and String(m["name"]).to_lower() == String(d["name"]).to_lower():
			return "Модель с таким именем у вас уже есть."
	if d["ed"] == "limited" and int(d["limit"]) < 1:
		d["limit"] = 100
	if d["ed"] != "limited":
		d["limit"] = 0
	if String(d["id"]).begins_with("draft_"):
		d["id"] = ""
	var fee := develop_cost(d)
	if not Game.spend(fee, "Разработка «%s»" % d["name"]):
		return "Разработка стоит $%s." % Life.fmt(fee)
	if String(d["id"]) == "":
		d["id"] = "own_%d" % int(st()["next"])
		st()["next"] = int(st()["next"]) + 1
		d["day"] = Game.day
		filed().append(d.duplicate(true))
		Progress.count("own_models")
	else:
		var i := filed().find(model(String(d["id"])))
		if i < 0 or bool(filed()[i].get("gone", false)):
			return "Этой модели больше нет."
		d["made"] = filed()[i]["made"]
		d["sold"] = filed()[i]["sold"]
		filed()[i] = d.duplicate(true)
	register(model(String(d["id"])))
	return ""

## unfinished projects: free, any number up to 40
static func drafts() -> Array:
	if not st().has("drafts"):
		st()["drafts"] = []
	return st()["drafts"]

static func draft(id: String) -> Dictionary:
	for x in drafts():
		if String(x["id"]) == id:
			return x
	return {}

static func save_draft(d: Dictionary) -> String:
	if not draft(String(d["id"])).is_empty():
		drafts()[drafts().find(draft(String(d["id"])))] = d.duplicate(true)
		return ""
	if drafts().size() >= 40:
		return "Черновиков уже 40: удалите лишние."
	var c := d.duplicate(true)
	c["id"] = "draft_%d" % int(st()["next"])
	st()["next"] = int(st()["next"]) + 1
	if String(d["id"]) == "":
		d["id"] = c["id"]
	drafts().append(c)
	return ""

static func drop_draft(id: String) -> void:
	drafts().erase(draft(id))

## one car built by hand in the workshop, without a factory: dear, but at once in the player's collection
static func prototype_cost(id: String) -> int:
	return int(unit_cost(model(id)) * 1.6 / 100.0) * 100 + 5000

static func build_prototype(id: String) -> String:
	if not can_make(id):
		return "Эта серия уже выпущена полностью."
	if not Game.spend(prototype_cost(id), "Сборка прототипа"):
		return "Сборка прототипа стоит $%s." % Life.fmt(prototype_cost(id))
	var m := model(id)
	m["made"] = int(m["made"]) + 1
	Game.add_owned_vehicle(id, Color(String(m["c1"])), Color(String(m["c2"])))
	return ""

## a model leaves the range; it stays in the catalogue as long as cars of it exist
static func retire(id: String, on := true) -> void:
	model(id)["retired"] = on

## a car of this model stands somewhere: bought, in a showroom, on the assembly line, in a race team…
static func in_use(id: String) -> bool:
	var all := {"cars": Game.owned_vehicles, "life": Game.life.duplicate(false)}
	var e := st().duplicate(false)
	for k in ["models", "drafts", "favs", "last_call"]:
		e.erase(k)
	(all["life"] as Dictionary)["empire"] = e
	return JSON.stringify(all).contains("\"%s\"" % id)

## takes a model out of the constructor for good. Cars that were built already keep their papers and looks.
static func delete_model(id: String) -> bool:
	var m := model(id)
	if m.is_empty() or bool(m.get("gone", false)):
		return false
	favs().erase(id)
	if String(st().get("last_call", "")) == id:
		st()["last_call"] = ""
	# the drawings stay on file while a car of it is about (one may be driving in the street right now);
	# register_all clears them away when the game is loaded the next time
	m["gone"] = true
	m["retired"] = true
	rev += 1
	return true

# ------------------------------------------------------------------ favourites (the cheat window)
static func favs() -> Array:
	if not st().get("favs") is Array:
		st()["favs"] = []
	return st()["favs"]

static func set_fav(id: String, on: bool) -> void:
	favs().erase(id)
	if on:
		favs().append(id)
	rev += 1

static func register(d: Dictionary) -> void:
	VehicleCatalog.put(String(d["id"]), spec(d))
	rev += 1

## after loading a save, for a new game and when the brand changes
static func register_all() -> void:
	VehicleCatalog.drop_own()
	for m: Dictionary in filed().duplicate():
		if bool(m.get("gone", false)) and not in_use(String(m["id"])):
			filed().erase(m)          # the last car of a deleted model is gone too
		else:
			register(m)
	Atelier.register_all()
	rev += 1

static func can_make(id: String) -> bool:
	var m := model(id)
	return not m.is_empty() and not bool(m.get("retired", false)) and (int(m["limit"]) <= 0 or int(m["made"]) < int(m["limit"]))

static func add_rep(x: float) -> void:
	brand()["rep"] = clampf(rep() + x, 0.0, 100.0)

static func rep_text() -> String:
	var r := rep()
	return "никому не известна" if r < 15 else ("начинающая" if r < 35 else ("известная в городе" if r < 60 else ("уважаемая" if r < 85 else "легендарная")))
