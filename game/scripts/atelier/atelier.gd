class_name Atelier
extends RefCounted
## The design studio: motorcycles, buses, lorries, aeroplanes, motor boats and yachts of the player's own make (cars are drawn
## in CarStudio). A drawing becomes a model of the catalogue; the model can be built for oneself and sold by partners.
## Saved in Game.life["atelier"].

## style: name, length, width, height, wheel, mass, power, top speed, grip, cost of one, what else the model needs
const KINDS := {
	"moto": ["Мотоцикл", "bike"], "bus": ["Автобус", "car"], "truck": ["Грузовик", "car"], "plane": ["Самолёт", "plane"], "boat": ["Катер", "boat"], "yacht": ["Яхта", "boat"]}
const KORDER := ["moto", "bus", "truck", "plane", "boat", "yacht"]
const STYLES := {
	"moto": {
		"sport": ["Спортбайк", 2.05, 0.7, 1.15, 0.32, 200, 4400, 270, 1.65, 9000, {}],
		"naked": ["Нейкед", 2.1, 0.75, 1.1, 0.32, 195, 4100, 230, 1.6, 7000, {}],
		"adventure": ["Туристический эндуро", 2.25, 0.9, 1.35, 0.34, 245, 4200, 215, 1.5, 10500, {}],
		"cruiser": ["Круизёр", 2.4, 0.85, 1.1, 0.34, 300, 4300, 190, 1.4, 9500, {}],
		"bagger": ["Тяжёлый турист", 2.5, 0.95, 1.35, 0.34, 370, 4600, 185, 1.4, 13500, {}],
		"mx": ["Кроссовый", 2.15, 0.8, 1.25, 0.34, 112, 3200, 140, 1.5, 5200, {}],
		"scooter": ["Скутер", 1.9, 0.7, 1.15, 0.25, 150, 2200, 125, 1.4, 3600, {}]},
	"bus": {
		"city": ["Городской", 12.0, 2.55, 3.1, 0.5, 11000, 34000, 105, 1.1, 62000, {}],
		"long": ["Длинный городской", 14.8, 2.55, 3.15, 0.5, 15000, 44000, 95, 1.1, 95000, {}],
		"mini": ["Микроавтобус", 7.2, 2.2, 2.85, 0.38, 3900, 13500, 125, 1.2, 32000, {}],
		"coach": ["Междугородний", 12.8, 2.55, 3.5, 0.52, 13000, 46000, 135, 1.15, 118000, {}]},
	"truck": {
		"van": ["Фургон", 8.6, 2.5, 3.4, 0.5, 8500, 33000, 115, 1.1, 60000, {}],
		"cool": ["Рефрижератор", 8.7, 2.5, 3.4, 0.5, 8900, 34000, 112, 1.1, 74000, {"bed": "cool"}],
		"flat": ["Бортовой", 9.6, 2.5, 3.3, 0.5, 8200, 34000, 112, 1.1, 56000, {"bed": "flat"}],
		"tank": ["Цистерна", 9.8, 2.5, 3.3, 0.5, 9600, 35000, 105, 1.1, 82000, {"bed": "tank"}],
		"long": ["Дальнобойный", 11.8, 2.55, 3.5, 0.52, 11500, 42000, 118, 1.1, 98000, {"bed": "long"}]},
	"plane": {
		"light": ["Лёгкий", 8.4, 10.8, 2.8, 0.3, 950, 6800, 0, 1.4, 210000, {"wing": "high", "engs": 1, "r": 0.58, "drag": 2.0}],
		"sport": ["Спортивный", 7.4, 8.4, 2.5, 0.28, 820, 9600, 0, 1.5, 340000, {"wing": "low", "engs": 1, "r": 0.5}],
		"twin": ["Двухмоторный", 10.6, 13.6, 3.2, 0.32, 2600, 27500, 0, 1.4, 640000, {"wing": "low", "engs": 2, "r": 0.72, "drag": 1.4}],
		"jet": ["Реактивный бизнес-джет", 13.0, 12.4, 3.8, 0.32, 4800, 60000, 0, 1.4, 1900000, {"wing": "swept", "engs": 0, "r": 0.85, "drag": 0.5}]},
	"boat": {
		"speed": ["Спортивный катер", 7.5, 2.5, 1.5, 0.0, 1500, 25500, 0, 1.4, 36000, {"deck": "speed"}],
		"fish": ["Рыбацкий катер", 8.5, 2.9, 1.7, 0.0, 2600, 26500, 0, 1.4, 52000, {"deck": "fish"}],
		"cabin": ["Катер с каютой", 10.0, 3.2, 2.0, 0.0, 4200, 50000, 0, 1.4, 95000, {"deck": "cabin"}]},
	"yacht": {
		"day": ["Дневная яхта", 16.0, 4.6, 2.9, 0.0, 16000, 109000, 0, 1.4, 640000, {"deck": "yacht", "decks": 1}],
		"cat": ["Катамаран", 18.0, 8.4, 3.0, 0.0, 18000, 131000, 0, 1.4, 1200000, {"deck": "cat", "decks": 1}],
		"fly": ["Яхта с верхней палубой", 24.0, 6.0, 3.8, 0.0, 42000, 227000, 0, 1.4, 2400000, {"deck": "yacht", "decks": 2}],
		"mega": ["Мегаяхта", 36.0, 8.0, 5.2, 0.0, 110000, 484000, 0, 1.4, 9500000, {"deck": "yacht", "decks": 3}]},
}
## engine: name, power, top speed, cost
const ENGINES := {"eco": ["Экономичный", 0.75, 0.88, 0.9], "std": ["Обычный", 1.0, 1.0, 1.0], "strong": ["Мощный", 1.35, 1.12, 1.18], "max": ["Максимальный", 1.8, 1.25, 1.45], "ev": ["Электрический", 1.25, 0.95, 1.25]}
## material: name, mass, cost, how much more people pay
const MATS := {"steel": ["Сталь", 1.0, 1.0, 1.0], "alu": ["Алюминий", 0.88, 1.14, 1.17], "carbon": ["Карбон", 0.76, 1.5, 1.62], "titan": ["Титан", 0.82, 1.85, 1.98]}
## trim: name, cost, what people pay
const TRIMS := {"base": ["Базовая", 1.0, 1.0], "comfort": ["Комфорт", 1.08, 1.15], "lux": ["Люкс", 1.22, 1.38], "top": ["Максимальная", 1.5, 1.8]}
const OPTIONS := {"safe": ["Системы безопасности", 0.05, 0.07, "Тормоза сильнее на 30 %"], "pace": ["Спортивный режим", 0.06, 0.08, "Мощность +8 %"], "tough": ["Усиленный корпус", 0.05, 0.06, "Прочнее на 40 %"], "sound": ["Аудиосистема", 0.02, 0.04, "Покупателям нравится"]}
const DEV := 260000

static var rev := 0

static func st() -> Dictionary:
	if not Game.life.has("atelier"):
		Game.life["atelier"] = {}
	var s: Dictionary = Game.life["atelier"]
	for k: Array in [["models", []], ["next", 1], ["spent", 0], ["total", 0], ["day", 0.0], ["last", {}]]:
		if not s.has(k[0]):
			s[k[0]] = k[1]
	return s

static func models() -> Array:
	return (st()["models"] as Array).filter(func(m: Dictionary) -> bool: return not bool(m.get("gone", false)))

static func model(id: String) -> Dictionary:
	for m: Dictionary in st()["models"]:
		if String(m["id"]) == id:
			return m
	return {}

static func has() -> bool:
	return Game.life.has("atelier") and not models().is_empty()

static func new_design(kind := "moto") -> Dictionary:
	return fix({"kind": kind})

## a drawing from an old save, another player or half finished: whatever is missing or wrong gets a usual value
static func fix(d: Dictionary) -> Dictionary:
	if not KINDS.has(str(d.get("kind", ""))):
		d["kind"] = "moto"
	var logo: Dictionary = AutoBrand.brand().get("logo", {})
	if not (STYLES[d["kind"]] as Dictionary).has(str(d.get("style", ""))):
		d["style"] = (STYLES[d["kind"]] as Dictionary).keys()[0]
	for q: Array in [["engine", ENGINES, "std"], ["mat", MATS, "steel"], ["trim", TRIMS, "base"]]:
		if not (q[1] as Dictionary).has(str(d.get(q[0], ""))):
			d[q[0]] = q[2]
	if not str(d.get("finish", "")) in ["gloss", "metallic", "matte", "chrome"]:
		d["finish"] = "gloss"
	for c: Array in [["c1", String(logo.get("c1", "c1121f"))], ["c2", "e5e7eb"]]:
		if not d.get(c[0]) is String or not Color.html_is_valid(d[c[0]]):
			d[c[0]] = c[1]
	if not d.get("opts") is Array:
		d["opts"] = []
	d["opts"] = (d["opts"] as Array).filter(func(o: Variant) -> bool: return OPTIONS.has(str(o)))
	d["name"] = str(d.get("name", "")).left(20)
	d["id"] = str(d.get("id", ""))
	for n: Array in [["size", 0.0, -1.0, 1.0], ["price", 1.0, 0.7, 1.6], ["emblem", 1.0, 0.0, 1.0], ["script", 1.0, 0.0, 1.0], ["made", 0.0, 0.0, 1e9], ["sold", 0.0, 0.0, 1e9], ["day", 0.0, 0.0, 1e9], ["part", 0.0, 0.0, 1.0]]:
		var v: Variant = d.get(n[0], n[1])
		d[n[0]] = clampf(float(v), n[2], n[3]) if v is float or v is int else n[1]
	d["on"] = d.get("on", false) == true
	return d

static func style(d: Dictionary) -> Array:
	return STYLES[d["kind"]][d["style"]]

# ------------------------------------------------------------------ what comes out of a drawing
static func unit_cost(d: Dictionary) -> int:
	var o := 0.0
	for k: String in d["opts"]:
		o += float(OPTIONS[k][1])
	var c: float = float(style(d)[9]) * float(ENGINES[d["engine"]][3]) * float(MATS[d["mat"]][2]) * float(TRIMS[d["trim"]][1]) * (1.0 + o) * (1.0 + 0.12 * float(d["size"])) * {"gloss": 1.0, "metallic": 1.01, "matte": 1.03, "chrome": 1.08}[d["finish"]]
	return int(c * (1.0 - Works.boost("mats")))

static func worth(d: Dictionary) -> int:
	var o := 0.0
	for k: String in d["opts"]:
		o += float(OPTIONS[k][2])
	var v := float(style(d)[9]) * 1.62 * pow(float(ENGINES[d["engine"]][3]), 1.12) * float(MATS[d["mat"]][3]) * float(TRIMS[d["trim"]][2]) * (1.0 + o) * (1.0 + 0.13 * float(d["size"]))
	return int(v * (0.94 + AutoBrand.rep() / 420.0) / 100.0) * 100

static func price(d: Dictionary) -> int:
	return int(worth(d) * float(d["price"]) / 100.0) * 100

static func develop_cost(d: Dictionary) -> int:
	var c: float = DEV * (0.7 + 0.3 * float(ENGINES[d["engine"]][3]) * float(MATS[d["mat"]][2]) * float(TRIMS[d["trim"]][1])) * {"moto": 1.0, "bus": 1.3, "truck": 1.3, "plane": 2.6, "boat": 1.2, "yacht": 3.0}[d["kind"]]
	return int(c * (1.0 if String(d["id"]) == "" else 0.25) / 1000.0) * 1000

## metres per second an aeroplane or a boat really reaches with the forces of VPhys
static func reach(kind: String, power: float, mass: float, drag := 1.0) -> float:
	var lo := 0.0
	var hi := 400.0
	var top := sqrt(power / (mass * 0.0105))
	for i in 40:          # the push against the drag (0.12: the damping every body has)
		var v := (lo + hi) * 0.5
		var push := power * 1.6 if kind == "plane" else power * (1.0 - v / top)
		if push > mass * (0.12 * v + (0.00045 * drag if kind == "plane" else 0.004) * v * v):
			lo = v
		else:
			hi = v
	return lo

static func spec(d0: Dictionary) -> Dictionary:
	var d := fix(d0)
	var q := style(d)
	var e: Array = ENGINES[d["engine"]]
	var k := 1.0 + 0.1 * float(d["size"])
	var kind := String(KINDS[d["kind"]][1])
	var bn := String(AutoBrand.brand().get("name", ""))
	var m := float(q[5]) * float(MATS[d["mat"]][1]) * (1.0 + 0.16 * float(d["size"]))
	var p := float(q[6]) * float(e[1]) * (1.08 if "pace" in d["opts"] else 1.0)
	var s := {"name": ("%s %s" % [bn if bn != "" else "Своя марка", d["name"]]).strip_edges(), "brand": bn, "model": d["name"], "kind": kind, "own": d["id"], "atl": d,
		"len": float(q[1]) * k, "wid": float(q[2]) * (1.0 + 0.04 * float(d["size"])), "hgt": float(q[3]) * (1.0 + 0.03 * float(d["size"])), "wr": float(q[4]), "mass": m, "power": p, "top": float(q[7]) * float(e[2]), "grip": float(q[8]),
		"finish": d["finish"], "paint": d["c1"], "seats": {"moto": 1, "bus": 2, "truck": 2, "plane": 2, "boat": 2, "yacht": 2}[d["kind"]], "price": worth(d), "cost": unit_cost(d), "ev": d["engine"] == "ev"}
	if d["kind"] == "yacht" or d["kind"] == "bus" and d["style"] != "mini":
		s["wid"] = float(q[2])
	s["style"] = {"moto": d["style"], "bus": "bus", "truck": "truck", "plane": "plane", "boat": "boat", "yacht": "boat"}[d["kind"]]
	s["cls"] = {"moto": "moto", "bus": "bus", "truck": "truck", "plane": "plane", "boat": "boat", "yacht": "boat"}[d["kind"]]
	s["sound"] = {"moto": "engine_moto", "bus": "engine_truck", "truck": "engine_truck", "plane": "engine_plane", "boat": "engine_boat", "yacht": "engine_boat"}[d["kind"]]
	if d["engine"] == "ev" and kind == "car":
		s["sound"] = "engine_car"
	if d["engine"] == "ev":
		s["tank"] = 0.0
	if kind in ["car", "bike"]:
		s["drive"] = "rwd"
	if d["kind"] in ["bus", "truck"]:
		s["susp"] = 0.24
	if "safe" in d["opts"]:
		s["brk"] = 1.3
	if "tough" in d["opts"]:
		s["armor"] = 1.4
	s.merge(q[10] as Dictionary)
	if kind == "plane":
		s["top"] = reach("plane", p, m, float(s.get("drag", 1.0))) * 3.6
	elif kind == "boat":
		s["helm"] = 2.6
		var v := reach("boat", p, m)
		s["top"] = sqrt(p / (m * 0.0105)) * 3.6          # (what the propeller could do without water)
		s["real_top"] = v * 3.6
	return s

static func top_kmh(s: Dictionary) -> int:
	return int(s.get("real_top", s["top"]))

# ------------------------------------------------------------------ models
static func register(d: Dictionary) -> void:
	VehicleCatalog.put(String(d["id"]), spec(d))
	rev += 1

## does the player still own one, wherever it is kept?
static func _about(id: String) -> bool:
	var l := Game.life.duplicate(false)
	l.erase("atelier")
	return JSON.stringify([Game.owned_vehicles, l]).contains("\"%s\"" % id)

static func register_all() -> void:
	if not Game.life.has("atelier"):
		return
	for m: Dictionary in (st()["models"] as Array).duplicate():
		if bool(m.get("gone", false)) and not _about(String(m["id"])):
			(st()["models"] as Array).erase(m)
		else:
			register(m)

static func save_model(d: Dictionary) -> String:
	if not AutoBrand.has_brand():
		return "Сначала создайте свою марку."
	fix(d)
	d["name"] = String(d["name"]).strip_edges()
	if String(d["name"]) == "":
		return "Дайте модели имя."
	for m: Dictionary in models():
		if String(m["id"]) != String(d["id"]) and String(m["name"]).to_lower() == String(d["name"]).to_lower():
			return "Модель с таким именем у вас уже есть."
	var old := model(String(d["id"]))
	if String(d["id"]) != "" and old.is_empty():
		return "Этой модели больше нет."
	if not old.is_empty() and String(old["kind"]) != String(d["kind"]):
		return "Это уже другая техника: сделайте новую модель."
	var fee := develop_cost(d)
	if not Game.spend(fee, "Разработка «%s»" % d["name"]):
		return "Разработка стоит $%s." % Life.fmt(fee)
	st()["spent"] = int(st()["spent"]) + fee
	if old.is_empty():
		d["id"] = "atl_%d" % int(st()["next"])
		st()["next"] = int(st()["next"]) + 1
		d["day"] = float(Game.day)
		d["on"] = true
		(st()["models"] as Array).append(d.duplicate(true))
		Progress.count("atelier_models")
		Progress.add_xp(120, "biz")
	else:
		for k in ["made", "sold", "part"]:
			d[k] = old[k]
		d["day"] = minf(float(old["day"]) + 14.0, float(Game.day))          # (a facelift makes it younger)
		(st()["models"] as Array)[(st()["models"] as Array).find(old)] = d.duplicate(true)
	register(model(String(d["id"])))
	return ""

static func drop(id: String) -> void:
	var m := model(id)
	if not m.is_empty():
		m["gone"] = true          # (the ones already built keep their looks)
		m["on"] = false
		rev += 1

static func own_price(d: Dictionary) -> int:
	return int(maxf(unit_cost(d) * 1.35, worth(d) * 0.95) / 100.0) * 100          # (never cheaper than it can be sold for)

## one for the player himself: into the collection
static func build_one(id: String) -> String:
	var m := model(id)
	if m.is_empty():
		return "Этой модели больше нет."
	if not Game.spend(own_price(m), "Постройка «%s»" % m["name"]):
		return "Постройка стоит $%s." % Life.fmt(own_price(m))
	m["made"] = int(m["made"]) + 1
	Game.add_owned_vehicle(id, Color(String(m["c1"])), Color(String(m["c2"])))
	Progress.count("atelier_built")
	return ""

# ------------------------------------------------------------------ sales: partners build and sell it, the margin is the player's
## how many a day
static func orders(d: Dictionary) -> float:
	if not bool(d["on"]):
		return 0.0
	var same := 0
	for m: Dictionary in models():
		if bool(m["on"]) and String(m["kind"]) == String(d["kind"]):
			same += 1
	var fresh := maxf(1.0 - (Game.day - float(d["day"])) / 45.0, 0.22)
	return 40000.0 * (0.6 + AutoBrand.rep() / 125.0) / (float(style(d)[9]) * 0.65) * exp(-2.2 * (float(d["price"]) - 1.0)) * fresh / sqrt(maxf(same, 1.0)) * Expo.hype(String(d["id"]))

static func gain(d: Dictionary) -> int:
	return int(orders(d) * (price(d) - unit_cost(d)))

static func net() -> int:
	var s := 0
	for m: Dictionary in models():
		s += gain(m)
	return s

static func tick(h: float) -> void:
	if not has():
		return
	for m: Dictionary in models():
		var n := orders(m) * h / 24.0
		if n <= 0.0:
			continue
		st()["day"] = float(st()["day"]) + n * (price(m) - unit_cost(m))
		m["part"] = float(m["part"]) + n
		if float(m["part"]) >= 1.0:
			var w := int(float(m["part"]))
			m["part"] = float(m["part"]) - w
			m["sold"] = int(m["sold"]) + w
			m["made"] = int(m["made"]) + w

static func daily() -> void:
	if not has():
		return
	var p := int(float(st()["day"]))
	st()["day"] = 0.0
	st()["last"] = {"profit": p}
	st()["total"] = int(st()["total"]) + p
	if p > 0:
		Bank.credit(p, "Дизайнерская студия")
		AutoBrand.add_rep(minf(p / 60000.0, 1.5))
		Progress.count("biz_profit", p)
		PhoneData.message("biz", "Студия: техника вашей марки принесла $%s за день." % Life.fmt(p))
	elif p < 0:
		Game.charge(-p, "Дизайнерская студия")

static func book() -> Array:
	return [["Дизайнерская студия", models().size(), 6 + models().size() * 2, int((st()["last"] as Dictionary).get("profit", 0))]] if has() else []

static func total_worth() -> int:
	return int(int(st()["spent"]) * 0.5) if has() else 0

## a model that is met in the world: in the streets, at the piers, on the airfield; "" = none
static func met(kinds: Array, r: float) -> String:
	if not Game.life.has("atelier"):
		return ""
	var l := models().filter(func(m: Dictionary) -> bool: return bool(m["on"]) and String(m["kind"]) in kinds and int(m["sold"]) > 0)
	return String((l[int(r * 9973.0) % l.size()] as Dictionary)["id"]) if not l.is_empty() else ""

# ------------------------------------------------------------------ where a boat, a yacht or an aeroplane is handed over
## [position, yaw] or [] if there is no place
static func berth(w: GameWorld, id: String) -> Array:
	var s := VehicleCatalog.spec(id)
	var me := w.map_pos()
	var lm: Landmarks = w.builder.landmarks
	if String(s["kind"]) == "plane":
		var best := []
		for a: Array in lm.plane_spawns:
			if best.is_empty() or (a[0] as Vector3).distance_to(me) < (best[0] as Vector3).distance_to(me):
				best = a
		if best.is_empty():
			return []
		return w.spawner.free_spot(lm.plane_spawns, best[0], 9.0)
	var l := float(s["len"])
	var from := me
	var d0 := 1e9
	for b: Array in lm.boat_spawns:
		if (b[0] as Vector3).distance_to(me) < d0:
			d0 = (b[0] as Vector3).distance_to(me)
			from = b[0]
	# open water near the pier (or near the player when he stands at the sea himself)
	for start: Vector3 in ([me, from] if w.gen.height_at(me.x, me.z) < 14.0 else [from]):
		for r in range(int(l * 0.6) + 6, 420, 9):
			for i in 16:
				var a := i * TAU / 16.0
				var p := Vector3(start.x + cos(a) * r, 0.4, start.z + sin(a) * r)
				if _deep(w, p, l * 0.5 + 5.0) and w.spawner.spot_clear(p, l * 0.5 + 3.0):
					return [p, _heading(w, p, l)]
	return []

## the bow points where the water is open the farthest
static func _heading(w: GameWorld, p: Vector3, l: float) -> float:
	var best := 0.0
	var far := -1.0
	var sp := w.get_world_3d().direct_space_state
	for i in 24:
		var a := i * TAU / 24.0
		var f := Vector3(-sin(a), 0, -cos(a))
		var free := 0.0
		while free < 900.0 and w.gen.height_at(p.x + f.x * (free + l), p.z + f.z * (free + l)) < -2.0:
			free += 15.0
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0) + f * minf(free, 500.0), Layers.WORLD | Layers.PROP)
		var h := sp.intersect_ray(q)
		if not h.is_empty():
			free = minf(free, p.distance_to(h["position"]))
		if free > far:
			far = free
			best = a
	return best

static func _deep(w: GameWorld, p: Vector3, r: float) -> bool:
	if w.gen.height_at(p.x, p.z) > -2.2:
		return false
	for i in 12:
		var a := i * TAU / 12.0
		if w.gen.height_at(p.x + cos(a) * r, p.z + sin(a) * r) > -2.0:
			return false
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(r * 1.8, 5.0, r * 1.8)
	q.shape = b
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.collision_mask = Layers.WORLD | Layers.PROP
	return w.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## takes the player to the boat or the aeroplane and puts him at the wheel
static func take(w: GameWorld, id: int) -> String:
	var rec := Game.get_owned_vehicle(id)
	if rec.is_empty():
		return "Этой машины у вас больше нет."
	var pl := w.player
	if w.interactions.inside != null or w.interactions.busy() or pl.ride != null or pl.train_car != null:
		return "Сначала выйдите на улицу."
	if pl.vehicle != null:
		return "Сначала выйдите из машины."
	if w.missions.active != null or Game.wanted > 0:
		return "Сейчас нельзя: закончите дела."
	var out: Variant = w.spawner.owned_spawned.get(id)
	var at := []
	if not is_instance_valid(out):
		at = berth(w, String(rec["model"]))
		if at.is_empty():
			return "Рядом нет подходящего места."
	_go(w, id, at)
	return ""

static func _go(w: GameWorld, id: int, at: Array) -> void:
	var pl := w.player
	w.interactions.set_busy(true)
	w.hud._close_overlay()
	await w.hud.fade(1.0, 0.35)
	var v: Vehicle = w.spawner.owned_spawned.get(id) if at.is_empty() else w.spawner.spawn_owned(id, at[0], at[1])
	if v != null and is_instance_valid(v) and not pl.dead:
		w.teleport(v.global_position + Vector3(0, 2.5, 0), 0.0)
		for i in 20:
			await w.get_tree().physics_frame
		if is_instance_valid(v) and pl.vehicle == null:
			pl.enter_vehicle(v)
	w.interactions.set_busy(false)
	await w.hud.fade(0.0, 0.4)
