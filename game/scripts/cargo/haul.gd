class_name Haul
extends RefCounted
## The player's haulage company in numbers: trucks and their drivers, orders of the city's businesses, regular contracts,
## own trade with a warehouse, cargo planes to the islands, the books. Every trip has its way over the real roads and its
## time; the trucks themselves are put on the roads by CargoWorld.

const START := 90000
const OFFICE := 320                  # a day
const DAY := 2880.0
## name, where, what is made there, what is wanted there
const PLACES := [["Порт, склад № 7", Vector2(1460, 2560), ["tech", "cloth", "fuel", "parts"], ["steel", "wood"]], ["Аэропорт, грузовой терминал", Vector2(-1700, 1640), ["mail", "med"], ["tech", "mail"]],
	["Северные фермы", Vector2(40, -2200), ["fruit", "food"], ["fuel", "parts"]], ["Пуэбло-Секо, карьер", Vector2(-3560, 0), ["brick"], ["food", "fuel"]],
	["Даунтаун", Vector2(200, 60), ["mail"], ["food", "tech", "cloth", "fish"]], ["Деловой квартал", Vector2(540, -1140), ["mail"], ["wood", "tech", "med", "fish"]],
	["Ржавый квартал, завод", Vector2(-1500, 60), ["steel", "parts"], ["fuel", "food"]], ["Мидтаун, торговый центр", Vector2(1260, 180), ["cloth"], ["fruit", "tech", "food", "cloth"]],
	["Лагуна-Бэй", Vector2(3600, -60), ["fish"], ["food", "fruit", "brick", "med"]], ["Саут-Сайд, фабрика мебели", Vector2(420, 1140), ["wood"], ["food", "steel", "fruit"]],
	["Палм-Вэлли", Vector2(-2580, 60), ["food"], ["wood", "fruit", "mail"]], ["Кастильо, логистический центр", Vector2(-1200, 520), ["mail"], ["parts", "brick", "steel"]],
	["Эльдорадо-Хиллз", Vector2(1260, -1560), [], ["brick", "wood", "med"]]]
const HOME := "11"
## name, dollars a ton, how much a ton moves the price up and down, what body it needs ("" any closed one)
const GOODS := {"fruit": ["Фрукты", 900, 62.0, "cool"], "fish": ["Рыба", 1500, 78.0, "cool"], "food": ["Продукты", 1200, 52.0, ""], "wood": ["Мебель", 1900, 64.0, ""],
	"brick": ["Стройматериалы", 260, 24.0, "flat"], "steel": ["Сталь", 850, 34.0, "flat"], "cloth": ["Одежда", 5200, 92.0, ""], "parts": ["Автозапчасти", 4800, 86.0, ""],
	"tech": ["Электроника", 16000, 140.0, ""], "fuel": ["Топливо", 1100, 42.0, "tank"], "med": ["Лекарства", 12000, 130.0, "cool"], "mail": ["Посылки", 2500, 0.0, ""]}
const TYPES := {
	"van": {"name": "Фургон «Курьер»", "model": "courier", "cap": 1.5, "body": "", "price": 42000, "burn": 0.4, "text": "Посылки и мелкие грузы, везде проедет"},
	"box": {"name": "Грузовик", "model": "hauler", "cap": 8.0, "body": "", "price": 96000, "burn": 1.0, "text": "Закрытый кузов на 8 тонн"},
	"cool": {"name": "Рефрижератор", "model": "frost", "cap": 8.0, "body": "cool", "price": 132000, "burn": 1.15, "text": "Холодный кузов: фрукты, рыба, лекарства — и всё, что возят обычные"},
	"flat": {"name": "Бортовой грузовик", "model": "flatbed", "cap": 14.0, "body": "flat", "price": 124000, "burn": 1.25, "text": "Открытая платформа для стройматериалов и стали"},
	"tank": {"name": "Бензовоз", "model": "tanker", "cap": 16.0, "body": "tank", "price": 168000, "burn": 1.35, "text": "Цистерна: топливо для заправок"},
	"long": {"name": "Магистральный грузовик", "model": "longhaul", "cap": 18.0, "body": "", "price": 214000, "burn": 1.45, "text": "Самый большой кузов: 18 тонн"},
}
const ORDER := ["van", "box", "cool", "flat", "tank", "long"]
const USED := 0.3
const NAMES := ["Мирадо Карго", "Быстрая Миля", "Дальний Свет", "Северный Груз", "Точно в Срок", "Магистраль"]
const CLIENTS := ["Залив Карго", "Паломар Фрут", "Бриз Электроник", "Кейн Холдинг", "Гурман и Ко", "Вега Авто", "Норд Марин", "Отель Лагуна", "Фермы Сан-Мирадо", "Прайм Сити", "Уайт Спа", "Сити Медиа"]
const V := 10.5                      # m/s on the average over city and country
const PLANES := {"b737f": {"cap": 23.0, "burn": 1.0, "crew": 2400}, "b777f": {"cap": 102.0, "burn": 2.7, "crew": 4200}}
const PLANE_USED := 0.02
const AIR_NEED := {"aurora": 260.0, "sapphire": 220.0, "palma": 130.0, "fuego": 225.0}      # tons a day, there and back
const MOST_PLANES := 4
const MOST_ROUTES := 6
const NEED_DAY := 100.0              # tons a contract wants every day

static var rev := 0
static var _gen: WorldGen
static var _spots := {}              # place -> street
static var _ways := {}

static func st() -> Dictionary:
	if not Game.life.has("haul"):
		Game.life["haul"] = {}
	var s: Dictionary = Game.life["haul"]
	for k: String in ["trucks", "people", "offers", "queue", "routes", "planes", "done"]:
		if not s.has(k):
			s[k] = []
	for k2: String in ["co", "stock", "press"]:
		if not s.has(k2):
			s[k2] = {}
	if not s.has("next"):
		s["next"] = 1
	return s

static func has() -> bool:
	return Game.life.has("haul")

static func now() -> float:
	return Game.day * DAY + Game.time_hours * 120.0

static func _id() -> int:
	var n := int(st()["next"])
	st()["next"] = n + 1
	return n

# ------------------------------------------------------------------ places and ways
static func gen() -> WorldGen:
	var g := GameWorld.gen_ref
	if g != _gen:
		_gen = g
		_spots.clear()
		_ways.clear()
	return g

static func is_plot(p: String) -> bool:
	return not p.is_valid_int()

static func place_name(p: String) -> String:
	if not is_plot(p):
		return Lang.t(String(PLACES[int(p)][0]))
	var b := Firm.rec(p)
	return "«%s»" % b["name"] if not b.is_empty() else Lang.t(Land.plot_name(p))

static func pos_of(p: String) -> Vector3:
	if not is_plot(p):
		var q: Vector2 = PLACES[int(p)][1]
		return Vector3(q.x, 0, q.y)
	var pl := Land.place(p)
	return Vector3.ZERO if pl.is_empty() else Land.frame(p) * Vector3(0, 0, float(pl["d"]) * 0.5 + float(pl["apron"]))

## the street where the trucks turn in there
static func edge_of(p: String) -> int:
	var g := gen()
	if _spots.has(p):
		return _spots[p]
	var c := pos_of(p)
	var best := -1
	var bd := 1e12
	for e in g.edges_here(c):
		var ed: Dictionary = g.edges[e]
		if not g.live_edge(e) or bool(ed.get("tunnel", false)) or int(ed["type"]) == WorldGen.RT.HIGHWAY or float(ed["len"]) < 60.0:
			continue
		var a: Vector3 = g.nodes[ed["a"]]
		var b: Vector3 = g.nodes[ed["b"]]
		if absf(a.x + b.x) * 0.5 > WorldGen.HALF or absf(a.z + b.z) * 0.5 > WorldGen.HALF or absf(a.y - b.y) > 6.0:
			continue
		var m := (a + b) * 0.5
		var d := Vector2(m.x - c.x, m.z - c.z).length_squared()
		if d < bd:
			bd = d
			best = e
	_spots[p] = best
	return best

## at the kerb there
static func kerb(p: String) -> Vector3:
	var g := gen()
	var ed: Dictionary = g.edges[edge_of(p)]
	var dir := g.edge_dir(edge_of(p), ed["a"])
	return g.nodes[ed["a"]].lerp(g.nodes[ed["b"]], 0.5) + Vector3(-dir.z, 0, dir.x) * maxf(float(ed["width"]) * 0.5 - 2.4, 1.5)

## from the middle of the street of a to the middle of the street of b, in the form of the plans of the traffic; {}: no way
static func way(a: String, b: String) -> Dictionary:
	var g := gen()
	var key := a + ">" + b
	if _ways.has(key):
		return _ways[key]
	var ea := edge_of(a)
	var eb := edge_of(b)
	var out := {}
	if ea < 0 or eb < 0:
		_ways[key] = out
		return out
	if ea == eb:
		out = {"edges": [], "from": [], "len": 160.0, "time": 160.0 / V}
		_ways[key] = out
		return out
	var best := 1e12
	for from: int in [int(g.edges[ea]["a"]), int(g.edges[ea]["b"])]:
		var cur := g.edge_other(ea, from)
		for enter: int in [int(g.edges[eb]["a"]), int(g.edges[eb]["b"])]:
			var far := g.edge_other(eb, enter)
			var l := Transit._go(cur, enter, from)
			if l.is_empty() or l.size() > 1 and l[l.size() - 2] == far:
				continue
			var d := Transit._length(l) if l.size() > 1 else 0.0
			if d >= best:
				continue
			var es := [ea]
			var fr := [from]
			for i in l.size() - 1:
				var x := Transit.edge_between(l[i], l[i + 1])
				if x < 0:
					es = []
					break
				es.append(x)
				fr.append(int(l[i]))
			if es.is_empty():
				continue
			es.append(eb)
			fr.append(enter)
			best = d
			out = {"edges": es, "from": fr}
	if not out.is_empty():
		var tt := PackedFloat32Array()
		var es2: Array = out["edges"]
		var last := es2.size() - 1
		var s := -float(g.edges[ea]["len"]) * 0.5
		for e2: int in es2:
			tt.append(s / V)
			s += float(g.edges[e2]["len"])
		var half := float(g.edges[eb]["len"]) * 0.5
		out.merge({"at": {last: -2}, "halt": {last: half}, "round": false, "tt": tt, "len": s - half, "time": (s - half) / V})
	_ways[key] = out
	return out

## where one is after t seconds of a way: [index, metres along that street]
static func at_time(w: Dictionary, t: float) -> Array:
	var tt: PackedFloat32Array = w["tt"]
	t = clampf(t, 0.0, float(w["time"]))
	var k := clampi(tt.bsearch(t, false) - 1, 0, tt.size() - 1)
	return [k, minf((t - tt[k]) * V, float(gen().edges[w["edges"][k]]["len"]))]

static func point(w: Dictionary, t: float) -> Vector3:
	if (w["edges"] as Array).is_empty():
		return Vector3.INF
	var g := gen()
	var q := at_time(w, t)
	var e: int = w["edges"][q[0]]
	var a := g.nodes[w["from"][q[0]]]
	return a.lerp(g.nodes[g.edge_other(e, w["from"][q[0]])], clampf(float(q[1]) / float(g.edges[e]["len"]), 0.0, 1.0))

static func km(a: String, b: String) -> float:
	var w := way(a, b)
	return float(w["len"]) / 1000.0 if not w.is_empty() else 0.0

# ------------------------------------------------------------------ the company
static func co() -> Dictionary:
	return st()["co"]

static func founded() -> bool:
	return has() and not (st()["co"] as Dictionary).is_empty()

static func _zero() -> Dictionary:
	return {"runs": 0, "tons": 0.0, "rev": 0.0, "fuel": 0.0, "fix": 0.0, "wage": 0.0, "trade": 0.0, "air": 0.0, "airc": 0.0, "airt": 0.0}

static func found(nm: String) -> String:
	if founded():
		return "Компания уже есть."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(START, "Грузовая компания «%s»" % t):
		return "Нужно $%s." % Life.fmt(START)
	st()["co"] = {"name": t, "body": "ea580c", "line": "f4f5f2", "rep": 40.0, "auto": true, "fixer": true, "since": Game.day, "total": 0, "runs": 0, "tons": 0.0, "day": _zero(), "log": []}
	rev += 1
	restock(12)
	PhoneData.message("biz", "Грузовая компания «%s» открыта. Купите грузовик, наймите водителя — и берите заказы." % t)
	return ""

static func set_look(key: String, v: Variant) -> void:
	co()[key] = v
	rev += 1
	paint()

static func trucks() -> Array:
	return st()["trucks"] if has() else []

static func people() -> Array:
	return st()["people"] if has() else []

static func planes() -> Array:
	return st()["planes"] if has() else []

static func routes() -> Array:
	return st()["routes"] if has() else []

static func _find(l: Array, id: int) -> Dictionary:
	for q: Dictionary in l:
		if int(q["id"]) == id:
			return q
	return {}

static func truck(id: int) -> Dictionary:
	return _find(trucks(), id)

static func person(id: int) -> Dictionary:
	return _find(people(), id)

static func route(id: int) -> Dictionary:
	return _find(routes(), id)

static func offer(id: int) -> Dictionary:
	return _find(st()["offers"], id) if has() else {}

# ------------------------------------------------------------------ the logistics centres
static func hubs() -> Array:
	return Firm.of_kind("hub")

static func hub_part(p: String) -> int:
	var n := 0
	for id: String in hubs():
		n += Firm.part(Firm.rec(id), p)
	return n

static func most() -> int:
	return mini(5 + 8 * hubs().size() + 6 * hub_part("bays"), 40)

static func home() -> String:
	var h := hubs().filter(func(id: String) -> bool: return edge_of(id) >= 0)
	return String(h[0]) if not h.is_empty() else HOME

static func room() -> float:
	return 40.0 * hubs().size() + 80.0 * hub_part("store")

static func stored() -> float:
	var t := 0.0
	for g: String in st()["stock"]:
		t += float(st()["stock"][g]["t"])
	return t

static func _hubs_changed() -> void:
	for id: String in hubs():
		Land.changed(id)

# ------------------------------------------------------------------ trucks
static func price(t: String, how: String) -> int:
	return int(TYPES[t]["price"]) if how == "new" else int(snappedf(float(TYPES[t]["price"]) * USED, 500.0))

static func buy(t: String, how: String) -> String:
	if not founded():
		return "Сначала создайте компанию."
	if trucks().size() >= most():
		return "Больше %d грузовиков ставить негде. Постройте логистический центр." % most()
	var c := price(t, how)
	if not Game.spend(c, "Грузовик: " + String(TYPES[t]["name"])):
		return "Нужно $%s." % Life.fmt(c)
	var u := {"id": _id(), "t": t, "how": how, "paid": c, "cond": 100.0 if how == "new" else randf_range(56.0, 74.0), "man": -1, "route": -1, "place": home(), "free": now(), "km": 0.0, "sum": 0.0, "runs": 0, "trip": {}}
	trucks().append(u)
	for p: Dictionary in people():
		if truck_of(int(p["id"])).is_empty():
			u["man"] = int(p["id"])
			break
	rev += 1
	Progress.count("trucks")
	_hubs_changed()
	return ""

static func resale(u: Dictionary) -> int:
	return int(float(u["paid"]) * (0.5 + 0.34 * float(u["cond"]) / 100.0))

static func sell(id: int) -> String:
	var u := truck(id)
	if u.is_empty():
		return "Этого грузовика больше нет."
	if not (u["trip"] as Dictionary).is_empty() or mine(id):
		return "Грузовик в рейсе."
	trucks().erase(u)
	rev += 1
	Game.add_money(resale(u), "Продажа грузовика")
	_hubs_changed()
	return ""

## the player drives this one himself
static func mine(id: int) -> bool:
	var w := GameWorld.instance
	return w != null and w.cargo != null and not w.cargo.run.is_empty() and int(w.cargo.run["u"]) == id

static func fix_cost(u: Dictionary) -> int:
	return int((100.0 - float(u["cond"])) * float(TYPES[u["t"]]["price"]) * 0.0006 * (0.6 if hub_part("fix") > 0 else 1.0))

static func fix(id: int, told := true) -> String:
	var u := truck(id)
	var c := fix_cost(u)
	if c <= 0:
		return "Грузовик в полном порядке."
	if told:
		if not Game.spend(c, "Ремонт грузовика"):
			return "Нужно $%s." % Life.fmt(c)
	else:
		co()["day"]["fix"] = float(co()["day"]["fix"]) + c
	u["cond"] = 100.0
	rev += 1
	return ""

static func idle(u: Dictionary) -> bool:
	return (u["trip"] as Dictionary).is_empty() and not mine(int(u["id"]))

static func ready(u: Dictionary) -> bool:
	return idle(u) and int(u["man"]) >= 0 and float(u["cond"]) >= 15.0

static func why(u: Dictionary) -> String:
	if mine(int(u["id"])):
		return "За рулём вы"
	if int(u["man"]) < 0 and (u["trip"] as Dictionary).is_empty():
		return "Нет водителя"
	if float(u["cond"]) < 15.0:
		return "Нужен ремонт"
	var tr: Dictionary = u["trip"]
	if tr.is_empty():
		return "Ждёт заказа"
	return {"go": "Едет на погрузку", "load": "Погрузка", "ride": "Везёт груз", "unload": "Разгрузка"}[tr["ph"]]

static func fits(t: String, g: String) -> bool:
	var need := String(GOODS[g][3])
	var body := String(TYPES[t]["body"])
	return body == need or need == "" and body == "cool"

static func can(u: Dictionary, o: Dictionary) -> bool:
	return fits(u["t"], o["g"]) and float(TYPES[u["t"]]["cap"]) >= float(o["t"]) - 0.01

# ------------------------------------------------------------------ drivers
## the four who look for work today: {nm, skill, wage, i}
static func hands() -> Array:
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = hash("haul%d" % Game.day)
	for i in 5:
		var sk := clampi(1 + int(r.randf() * 3.4 + float(co().get("rep", 40.0)) / 60.0), 1, 5)
		var nm := [r.randi() % CityLife.NAMES_M.size(), r.randi() % CityLife.SURNAMES.size()]
		if not (co().get("took", []) as Array).has("%d:%d" % [Game.day, i]):
			out.append({"nm": nm, "skill": sk, "wage": 110 + sk * 38 + r.randi() % 20, "i": i})
	return out

static func man_name(p: Dictionary) -> String:
	return Lang.t(String(CityLife.NAMES_M[int(p["nm"][0]) % CityLife.NAMES_M.size()])) + " " + Lang.t(String(CityLife.SURNAMES[int(p["nm"][1]) % CityLife.SURNAMES.size()]))

static func hire(i: int) -> String:
	for h: Dictionary in hands():
		if int(h["i"]) == i:
			if people().size() >= most() + 2:
				return "Столько водителей не нужно."
			if not Game.spend(int(h["wage"]), "Наём водителя"):
				return "Нужно $%s." % Life.fmt(int(h["wage"]))
			var p := {"id": _id(), "nm": h["nm"], "skill": h["skill"], "wage": h["wage"], "km": 0.0, "runs": 0}
			people().append(p)
			var took: Array = co().get("took", [])
			took.append("%d:%d" % [Game.day, i])
			co()["took"] = took.slice(-12)
			for u: Dictionary in trucks():
				if int(u["man"]) < 0:
					u["man"] = int(p["id"])
					u["free"] = now()
					break
			rev += 1
			return ""
	return "Этот водитель уже нашёл другую работу."

static func truck_of(man: int) -> Dictionary:
	for u: Dictionary in trucks():
		if int(u["man"]) == man:
			return u
	return {}

static func fire(id: int) -> String:
	var u := truck_of(id)
	if not u.is_empty():
		if not (u["trip"] as Dictionary).is_empty():
			return "Водитель в рейсе. Подождите, пока вернётся."
		u["man"] = -1
	people().erase(person(id))
	rev += 1
	return ""

static func seat(uid: int, man: int) -> String:
	var u := truck(uid)
	if not (u["trip"] as Dictionary).is_empty():
		return "Грузовик в рейсе."
	var o := truck_of(man) if man >= 0 else {}
	if not o.is_empty():
		if not (o["trip"] as Dictionary).is_empty():
			return "Водитель в рейсе. Подождите, пока вернётся."
		o["man"] = -1
	u["man"] = man
	u["free"] = now()
	rev += 1
	return ""

static func speed(u: Dictionary) -> float:
	var p := person(int(u["man"]))
	return V * (0.86 + 0.05 * int(p.get("skill", 3))) * (0.94 if float(TYPES[u["t"]]["cap"]) > 12.0 else 1.0) * (0.8 if Game.weather in ["snow", "blizzard", "storm"] else 1.0)

# ------------------------------------------------------------------ orders
static func pay_for(g: String, t: float, a: String, b: String) -> float:
	return (150.0 + km(a, b) * 34.0 * pow(t, 0.72)) * (1.18 if String(GOODS[g][3]) in ["cool", "tank"] else 1.0)

static func fuel_cost(t: String, k: float) -> float:
	return k * 3.4 * float(TYPES[t]["burn"]) * (0.72 if hub_part("fuel") > 0 else 1.0)

static func makes(p: String) -> Array:
	return PLACES[int(p)][2] if not is_plot(p) else []

static func wants(p: String) -> Array:
	return PLACES[int(p)][3] if not is_plot(p) else []

## `kind`: an order that fills this sort of truck ("": anything)
static func _new_offer(kind := "") -> Dictionary:
	for tries in 40:
		var a := str(randi() % PLACES.size())
		if makes(a).is_empty():
			continue
		var g: String = makes(a)[randi() % makes(a).size()]
		var to := range(PLACES.size()).filter(func(i: int) -> bool: return str(i) != a and (wants(str(i)).has(g) or randf() < 0.12))
		if to.is_empty():
			continue
		var b := str(to[randi() % to.size()])
		if way(a, b).is_empty():
			continue
		var ts := ORDER.filter(func(t: String) -> bool: return fits(t, g) and (String(TYPES[t]["body"]) == String(GOODS[g][3])))
		if kind != "" and not fits(kind, g):
			continue
		var tp: String = ts[randi() % ts.size()] if kind == "" else kind
		# (the owner of small vans is not offered freight for giants alone)
		if not trucks().any(func(u: Dictionary) -> bool: return fits(u["t"], g)) and randf() < 0.5:
			continue
		return _offer(a, b, g, snappedf(float(TYPES[tp]["cap"]) * randf_range(0.55, 1.0), 0.5), String(CLIENTS[randi() % CLIENTS.size()]))
	return {}

static func _offer(a: String, b: String, g: String, t: float, client: String) -> Dictionary:
	var hot := randf() < 0.18
	var trip := float(way(a, b)["time"])
	return {"id": _id(), "client": client, "g": g, "t": maxf(t, 0.5), "a": a, "b": b, "pay": int(snappedf(pay_for(g, t, a, b) * randf_range(0.86, 1.2) * (1.4 if hot else 1.0) * (0.85 + float(co()["rep"]) / 330.0), 10.0)),
		"till": now() + trip * (2.4 if hot else 4.0) + (420.0 if hot else randf_range(1200.0, 3600.0)), "hot": hot, "own": ""}

static func want_offers() -> int:
	return 7 + int(float(co()["rep"]) / 9.0) + mini(trucks().size() / 2, 8)

static func restock(n := 3) -> void:
	var l: Array = st()["offers"]
	var t := now()
	for o: Dictionary in l.duplicate():
		if t > float(o["till"]) - float(way(o["a"], o["b"]).get("time", 0.0)) * 1.1:
			l.erase(o)
	for i in n:
		if l.size() >= want_offers():
			break
		var o2 := _new_offer()
		if not o2.is_empty():
			l.append(o2)
	# (the customers know what one can carry: a truck does not wait long for a load of its size)
	for tp: String in ORDER:
		var own := trucks().filter(func(u: Dictionary) -> bool: return String(u["t"]) == tp and int(u["route"]) < 0).size()
		var cap := float(TYPES[tp]["cap"])
		var fit := l.filter(func(o3: Dictionary) -> bool: return fits(tp, o3["g"]) and float(o3["t"]) <= cap and float(o3["t"]) > cap * 0.5).size()
		for i2 in clampi(own + 1 - fit, 0, 3) if own > 0 else 0:
			var o4 := _new_offer(tp)
			if not o4.is_empty():
				l.append(o4)

## one's own enterprises order supplies: they pay less, but well supplied they draw more people
const SUPPLY := {"mall": ["cloth", "tech", "food"], "hotel": ["food", "fruit"], "fashion": ["cloth"], "workshop": ["parts"], "tech": ["tech"], "lab": ["parts", "steel"], "aqua": ["fish"], "park": ["food"],
	"garden": ["brick"], "museum": ["mail"], "auction": ["mail"], "uni": ["tech", "food"], "film": ["wood", "tech"], "tv": ["tech"], "hub": ["mail"]}
static func _own_orders() -> void:
	for id: String in Firm.owned():
		var b := Firm.rec(id)
		if PrivateIsles.is_site(id) or not SUPPLY.has(b["kind"]) or edge_of(id) < 0 or (st()["offers"] as Array).any(func(o: Dictionary) -> bool: return String(o["own"]) == id):
			continue
		var g: String = SUPPLY[b["kind"]][randi() % (SUPPLY[b["kind"]] as Array).size()]
		var from := range(PLACES.size()).filter(func(i: int) -> bool: return makes(str(i)).has(g))
		var a := str(from[randi() % from.size()])
		if way(a, id).is_empty():
			continue
		var o2 := _offer(a, id, g, [1.5, 6.0, 8.0][randi() % 3], String(b["name"]))
		o2["own"] = id
		o2["hot"] = false
		o2["pay"] = int(int(o2["pay"]) * 0.7)
		o2["till"] = now() + DAY
		(st()["offers"] as Array).append(o2)

## seconds a truck needs for an order, the way there included
static func time_for(u: Dictionary, o: Dictionary) -> float:
	var w := way(u["place"], o["a"])
	return (float(w.get("time", 0.0)) + float(way(o["a"], o["b"])["time"])) * V / speed(u) + handling(o) * 2.0

static func handling(o: Dictionary) -> float:
	return (18.0 + float(o["t"]) * 1.4) * (0.7 if is_plot(o["a"]) or is_plot(o["b"]) else 1.0)

## what is left of the money for an order with this truck
static func gain(u: Dictionary, o: Dictionary) -> float:
	var k := km(u["place"], o["a"]) + km(o["a"], o["b"])
	return float(o["pay"]) - fuel_cost(u["t"], k) - k * 0.12 * float(TYPES[u["t"]]["price"]) * 0.0006

static func give(uid: int, oid: int) -> String:
	var u := truck(uid)
	var o := offer(oid)
	if o.is_empty():
		return "Этот заказ уже забрали."
	if not idle(u):
		return "Грузовик в рейсе."
	if not ready(u):
		return why(u) + "."
	if not can(u, o):
		return "Этот груз сюда не поместится."
	(st()["offers"] as Array).erase(o)
	_start(u, o, now())
	rev += 1
	return ""

static func _start(u: Dictionary, o: Dictionary, t: float) -> void:
	var tr := {"o": o, "ph": "go", "a": u["place"], "b": o["a"], "t0": t, "dur": 0.0, "km": 0.0}
	u["trip"] = tr
	_ride(u, tr)

## the times of a drive
static func _ride(u: Dictionary, tr: Dictionary) -> void:
	var w := way(tr["a"], tr["b"])
	tr["dur"] = maxf(float(w.get("time", 0.0)) * V / speed(u), 1.0) if String(tr["a"]) != String(tr["b"]) else 0.0
	if String(tr["a"]) != String(tr["b"]):
		tr["km"] = float(tr["km"]) + km(tr["a"], tr["b"])

static func t1(tr: Dictionary) -> float:
	return float(tr["t0"]) + float(tr["dur"])

## the trucks go on to their next step as soon as it is time (also after hours that were skipped)
static func advance() -> void:
	if not founded():
		return
	var n := now()
	for u: Dictionary in trucks():
		var guard := 0
		while not (u["trip"] as Dictionary).is_empty() and n >= t1(u["trip"]) and guard < 40:
			guard += 1
			step(u)
			if (u["trip"] as Dictionary).is_empty():
				_next(u)
		if ready(u) and guard == 0:
			_next(u)

static func step(u: Dictionary) -> void:
	var tr: Dictionary = u["trip"]
	var o: Dictionary = tr["o"]
	var t := t1(tr)
	tr["t0"] = t
	match String(tr["ph"]):
		"go":
			tr["ph"] = "load"
			tr["dur"] = handling(o)
		"load":
			tr["ph"] = "ride"
			tr["a"] = o["a"]
			tr["b"] = o["b"]
			_ride(u, tr)
			if float(u["cond"]) < 45.0 and randf() < 0.12:
				tr["dur"] = float(tr["dur"]) + 260.0
				PhoneData.message("biz", "Грузовик «%s» сломался в пути: груз опоздает. Отремонтируйте машину." % Lang.t(String(TYPES[u["t"]]["name"])))
		"ride":
			tr["ph"] = "unload"
			tr["dur"] = handling(o)
		_:
			u["place"] = o["b"]
			u["free"] = t
			u["trip"] = {}
			var p := person(int(u["man"]))
			var sk := int(p.get("skill", 3))
			var care := 1.0
			if randf() < 0.075 - 0.013 * sk:
				care = randf_range(0.55, 0.9)
			if not p.is_empty():
				p["km"] = float(p["km"]) + float(tr["km"])
				p["runs"] = int(p["runs"]) + 1
				if sk < 5 and int(p["runs"]) % 30 == 0:
					p["skill"] = sk + 1
					p["wage"] = int(p["wage"]) + 30
			delivered(u, o, float(tr["km"]), t, care)

## the money for a finished trip
static func delivered(u: Dictionary, o: Dictionary, k: float, t: float, care := 1.0, extra := 1.0) -> int:
	var c := co()
	var d: Dictionary = c["day"]
	var late := t > float(o["till"]) + 5.0
	var got := float(o["pay"]) * care * extra * (0.6 if late else 1.0)
	var f := fuel_cost(u["t"], k)
	u["km"] = float(u["km"]) + k
	u["runs"] = int(u["runs"]) + 1
	u["cond"] = maxf(float(u["cond"]) - k * (0.12 if String(u["how"]) == "new" else 0.2), 0.0)
	match String(o["own"]):
		"trade":
			got = _sold(o, care)
			d["trade"] = float(d["trade"]) + got
		"route":
			var r := route(int(o["r"]))
			if not r.is_empty():
				r["t"] = float(r["t"]) + float(o["t"])
				r["sum"] = float(r["sum"]) + got
				r["n"] = int(r["n"]) + 1
			d["rev"] = float(d["rev"]) + got
		_:
			d["rev"] = float(d["rev"]) + got
			if String(o["own"]) != "":
				var b := Firm.rec(o["own"])
				if not b.is_empty():
					b["fed"] = Game.day + 3
					b["rep"] = minf(float(b["rep"]) + 1.5, 100.0)
	c["rep"] = clampf(float(c["rep"]) + (-1.8 if late else (0.35 if care > 0.95 else -0.8)) * (1.0 if String(o["own"]) in ["", "route"] else 0.3), 3.0, 100.0)
	d["fuel"] = float(d["fuel"]) + f
	d["runs"] = int(d["runs"]) + 1
	d["tons"] = float(d["tons"]) + float(o["t"])
	u["sum"] = float(u["sum"]) + got - f
	c["runs"] = int(c["runs"]) + 1
	c["tons"] = float(c["tons"]) + float(o["t"])
	(st()["done"] as Array).push_front({"g": o["g"], "t": o["t"], "a": o["a"], "b": o["b"], "pay": int(got), "d": Game.day, "h": Game.time_hours, "late": late, "care": care, "u": int(u["id"])})
	if (st()["done"] as Array).size() > 14:
		(st()["done"] as Array).resize(14)
	Progress.count("cargo_runs")
	rev += 1
	return int(got)

## the next work of a free truck: goods of one's own, its contract, the best order
static func _next(u: Dictionary) -> void:
	if not ready(u):
		return
	var t := maxf(float(u["free"]), now() - 1800.0)
	for q: Dictionary in st()["queue"]:
		if can(u, q):
			(st()["queue"] as Array).erase(q)
			_start(u, q, t)
			rev += 1
			return
	var r := route(int(u["route"]))
	if not r.is_empty():
		var back := String(r["back"]) != "" and String(u["place"]) == String(r["b"]) and fits(u["t"], r["back"])
		var g := String(r["back"]) if back else String(r["g"])
		if fits(u["t"], g):
			var tn := float(TYPES[u["t"]]["cap"])
			var a := String(r["b"]) if back else String(r["a"])
			var b := String(r["a"]) if back else String(r["b"])
			_start(u, {"id": 0, "client": "", "g": g, "t": tn, "a": a, "b": b, "pay": int(route_pay(r, g, tn, a, b)), "till": t + DAY, "hot": false, "own": "route", "r": int(r["id"])}, t)
			rev += 1
			return
	if not bool(co()["auto"]):
		return
	var best := {}
	var bv := 0.12
	for o: Dictionary in st()["offers"]:
		if not can(u, o):
			continue
		var tf := time_for(u, o)
		if t + tf > float(o["till"]):
			continue
		var v := gain(u, o) / tf * (1.25 if String(o["own"]) != "" else 1.0)
		if v > bv:
			bv = v
			best = o
	if not best.is_empty():
		(st()["offers"] as Array).erase(best)
		_start(u, best, t)
		rev += 1

# ------------------------------------------------------------------ regular contracts
static func route_pay(r: Dictionary, g: String, t: float, a: String, b: String) -> float:
	return pay_for(g, t, a, b) * 0.84 * (0.85 + float(co()["rep"]) / 330.0) * clampf(1.25 - 0.5 * float(r["t"]) / NEED_DAY, 0.4, 1.0)

static func add_route(a: String, b: String, g: String, back := "") -> String:
	if routes().size() >= MOST_ROUTES:
		return "Больше %d договоров компании не дают." % MOST_ROUTES
	if a == b or way(a, b).is_empty():
		return "Между этими местами дороги нет."
	if not makes(a).has(g) and not GOODS.has(g):
		return "Там этого не грузят."
	routes().append({"id": _id(), "a": a, "b": b, "g": g, "back": back, "t": 0.0, "n": 0, "sum": 0.0, "last": 0})
	rev += 1
	Progress.count("cargo_routes")
	return ""

static func drop_route(id: int) -> void:
	for u: Dictionary in trucks():
		if int(u["route"]) == id:
			u["route"] = -1
	routes().erase(route(id))
	rev += 1

static func on_route(id: int) -> Array:
	return trucks().filter(func(u: Dictionary) -> bool: return int(u["route"]) == id)

## what a truck makes on a contract in a day
static func route_day(u: Dictionary, r: Dictionary) -> float:
	var w := way(r["a"], r["b"])
	if w.is_empty() or not fits(u["t"], r["g"]):
		return 0.0
	var cap := float(TYPES[u["t"]]["cap"])
	var both := String(r["back"]) != "" and fits(u["t"], r["back"])
	var o := {"a": r["a"], "b": r["b"], "t": cap}
	var trip := (float(w["time"]) + float(way(r["b"], r["a"]).get("time", w["time"]))) * V / speed(u) + handling(o) * (4.0 if both else 2.0)
	var n := DAY / trip
	var sat := clampf(1.25 - 0.25 * n * cap * maxi(on_route(int(r["id"])).size(), 1) / NEED_DAY, 0.4, 1.0)
	var one := pay_for(r["g"], cap, r["a"], r["b"]) + (pay_for(r["back"], cap, r["b"], r["a"]) if both else 0.0)
	return n * (one * 0.84 * (0.85 + float(co()["rep"]) / 330.0) * sat - fuel_cost(u["t"], km(r["a"], r["b"]) * 2.0))

# ------------------------------------------------------------------ own trade
static func _wave(key: String, day: int) -> float:
	var a := float(hash("%s:%d" % [key, day / 3]) % 1000) / 1000.0
	var b := float(hash("%s:%d" % [key, day / 3 + 1]) % 1000) / 1000.0
	return lerpf(a, b, float(day % 3) / 3.0) * 2.0 - 1.0

## dollars a ton of these goods there today; more sold there lately: cheaper
static func ton_price(g: String, p: String, more := 0.0) -> float:
	var role := -1.0 if makes(p).has(g) else (1.0 if wants(p).has(g) else 0.1)
	var press := float((st()["press"] as Dictionary).get(g + p, 0.0)) + more * 0.5
	return float(GOODS[g][1]) + float(GOODS[g][2]) * (role + 0.75 * _wave(g + p, Game.day) - minf(press / 45.0, 3.0))

static func loads(g: String) -> Array:
	return ORDER.filter(func(t: String) -> bool: return fits(t, g) and trucks().any(func(u: Dictionary) -> bool: return String(u["t"]) == t))

## buys goods at a, takes them to b ("store": into one's own warehouse); `t` tons, in loads of the largest own truck that can
static func trade(g: String, t: float, a: String, b: String) -> String:
	var from_store := a == "store"
	if loads(g).is_empty():
		return "Для этого груза нет подходящего грузовика."
	if from_store and float((st()["stock"] as Dictionary).get(g, {"t": 0.0})["t"]) < t - 0.01:
		return "На складе столько нет."
	if b == "store" and coming() + stored() + t > room():
		return "На складе мало места: свободно %d т." % int(room() - stored() - coming())
	if b == "store" and String(GOODS[g][3]) == "cool" and hub_part("cool") == 0:
		return "Нужна холодильная камера в логистическом центре."
	var pa := home() if from_store else a
	var pb := home() if b == "store" else b
	if way(pa, pb).is_empty():
		return "Между этими местами дороги нет."
	var paid := 0.0
	if from_store:
		var s: Dictionary = st()["stock"][g]
		paid = float(s["paid"]) * t / float(s["t"])
		s["paid"] = float(s["paid"]) - paid
		s["t"] = float(s["t"]) - t
		if float(s["t"]) < 0.05:
			(st()["stock"] as Dictionary).erase(g)
	else:
		paid = ton_price(g, a) * t
		if not Game.spend(int(paid), "Товар: %s, %d т" % [Lang.t(String(GOODS[g][0])), int(t)]):
			return "Нужно $%s." % Life.fmt(int(paid))
	var one := float(TYPES[loads(g).back()]["cap"])
	for tp: String in loads(g):
		one = maxf(one, float(TYPES[tp]["cap"]))
	var left := t
	while left > 0.01:
		var q := minf(one, left)
		(st()["queue"] as Array).append({"id": _id(), "client": "", "g": g, "t": q, "a": pa, "b": pb, "pay": 0, "till": now() + DAY * 30.0, "hot": false, "own": "trade", "to": b, "paid": paid * q / t})
		left -= q
	rev += 1
	advance()
	return ""

static func coming() -> float:
	var t := 0.0
	for o: Dictionary in moving():
		if String(o.get("to", "")) == "store":
			t += float(o["t"])
	return t

## all loads of own goods that wait or are on the road
static func moving() -> Array:
	var out: Array = (st()["queue"] as Array).duplicate()
	for u: Dictionary in trucks():
		if not (u["trip"] as Dictionary).is_empty() and String(u["trip"]["o"]["own"]) == "trade":
			out.append(u["trip"]["o"])
	return out

## arrived: into the warehouse, or sold on the spot. Gives the profit
static func _sold(o: Dictionary, care: float) -> float:
	var g := String(o["g"])
	var t := float(o["t"]) * care
	if String(o["to"]) == "store":
		var s: Dictionary = (st()["stock"] as Dictionary).get(g, {"t": 0.0, "paid": 0.0})
		s["t"] = float(s["t"]) + t
		s["paid"] = float(s["paid"]) + float(o["paid"])
		st()["stock"][g] = s
		return 0.0
	var p := ton_price(g, o["b"], t) * t
	var k := g + String(o["b"])
	st()["press"][k] = float((st()["press"] as Dictionary).get(k, 0.0)) + t
	Bank.credit(int(p), "Товар продан: %s" % Lang.t(String(GOODS[g][0])))
	Progress.count("cargo_trade", maxi(int(p - float(o["paid"])), 0))
	return p - float(o["paid"])

## the best things to buy today: [goods, from, to, dollars a ton]
static func ideas(most_ := 4) -> Array:
	var out := []
	for g: String in GOODS:
		if g == "mail":
			continue
		var best := ["", "", "", 0.0]
		for a in PLACES.size():
			if not makes(str(a)).has(g):
				continue
			for b in PLACES.size():
				if a == b:
					continue
				var p := ton_price(g, str(b), 8.0) - ton_price(g, str(a))
				if p > float(best[3]):
					best = [g, str(a), str(b), p]
		if float(best[3]) > 0.0:
			out.append(best)
	out.sort_custom(func(x: Array, y: Array) -> bool: return float(x[3]) > float(y[3]))
	return out.slice(0, most_)

# ------------------------------------------------------------------ cargo planes
static func plane_price(t: String, how: String) -> int:
	return int(Air.TYPES[t]["price"]) if how == "new" else int(snappedf(float(Air.TYPES[t]["price"]) * PLANE_USED, 10000.0))

static func buy_plane(t: String, how: String, isle: String) -> String:
	if not founded():
		return "Сначала создайте компанию."
	if planes().size() >= MOST_PLANES:
		return "На грузовом перроне только %d стоянки." % MOST_PLANES
	var g := range(MOST_PLANES).filter(func(i: int) -> bool: return not planes().any(func(p: Dictionary) -> bool: return int(p["g"]) == i))
	var l := _times(t, "", isle, int(g[0]))
	if l.is_empty():
		return "В расписании нет свободных окон."
	var c := plane_price(t, how)
	if not Game.spend(c, "Грузовой самолёт " + String(Air.TYPES[t]["name"])):
		return "Нужно $%s." % Life.fmt(c)
	planes().append({"id": _id(), "t": t, "how": how, "paid": c, "cond": 100.0 if how == "new" else 74.0, "isle": isle, "g": int(g[0]), "legs": l, "since": Air.now() + 0.2, "sum": 0.0, "tons": 0.0})
	paint()
	rev += 1
	Progress.count("cargo_planes")
	return ""

## the day of a plane between two airports: the runways have to be free
static func _times(t: String, a: String, b: String, g: int) -> Array:
	Air.legs()
	var strip := {a: [], b: []}
	for l: Dictionary in Air.legs() + legs():
		for q: Array in [[l["from"], float(l["dep"]) + 0.75], [l["to"], float(l["dep"]) + float(l["dur"]) - 0.45]]:
			if strip.has(q[0]):
				(strip[q[0]] as Array).append(q[1])
	var bl := Air.block(a, b)
	var n := Air.turns(a, b)
	while n >= 2:
		var turn := (24.0 - n * bl) / n
		for step_ in 160:
			var t0 := fposmod(7.0 + step_ * 0.15, 24.0)
			var ok := true
			for i in n:
				var dep := t0 + i * (bl + turn)
				for q2: Array in [[a if i % 2 == 0 else b, dep + 0.75], [b if i % 2 == 0 else a, dep + bl - 0.45]]:
					for h: float in strip[q2[0]]:
						var d := fposmod(float(q2[1]) - h, 24.0)
						if minf(d, 24.0 - d) < 0.16:
							ok = false
			if ok:
				var out := []
				for i2 in n:
					out.append({"from": a if i2 % 2 == 0 else b, "to": b if i2 % 2 == 0 else a, "dep": fposmod(t0 + i2 * (bl + turn), 24.0), "dur": bl, "turn": turn, "g0": 200 + g, "type": t})
				return out
		n -= 2
	return []

static func legs() -> Array:
	var out := []
	for p: Dictionary in planes():
		if float(p["cond"]) >= 20.0:
			for l: Dictionary in p["legs"]:
				out.append(l.merged({"plane": int(p["id"]), "since": p["since"], "al": "HC"}))
	return out

static func paint() -> void:
	if founded():
		var c := co()
		Air.LINES["HC"] = {"name": c["name"], "body": Color("f4f5f7"), "tail": Color(String(c["body"])), "line": Color(String(c["line"])).darkened(0.25), "k": 1.0, "mark": "star", "text": "ваши грузы", "code": "HC", "logo": Wings.logo_of(c.merged({"tail": c["body"]}))}
		Airliner.forget("HC")
		if GameWorld.instance != null and GameWorld.instance.air != null:
			GameWorld.instance.air.redo("HC")

static func plane_day(p: Dictionary) -> Dictionary:
	if float(p["cond"]) < 20.0:
		return {"tons": 0.0, "load": 0.0, "rev": 0.0, "cost": 0.0}
	var sp: Dictionary = PLANES[p["t"]]
	var n := (p["legs"] as Array).size()
	var offered := 0.0
	for q: Dictionary in planes():
		if String(q["isle"]) == String(p["isle"]) and float(q["cond"]) >= 20.0:
			offered += float(PLANES[q["t"]]["cap"]) * (q["legs"] as Array).size()
	var need := float(AIR_NEED[p["isle"]]) * (0.6 + float(co()["rep"]) / 110.0)
	var ld := clampf(need / maxf(offered, 1.0), 0.05, 0.96)
	var dist := Air.km("", p["isle"])
	var tons := float(sp["cap"]) * n * ld
	return {"tons": tons, "load": ld, "rev": tons * (300.0 + 17.0 * dist), "cost": n * (700.0 + 230.0 * dist) * float(sp["burn"]) * (1.0 if String(p["how"]) == "new" else 1.15) + int(sp["crew"]) * 2.0 + 1500.0}

static func plane_guess(p: Dictionary) -> int:
	var d := plane_day(p)
	return int(float(d["rev"]) - float(d["cost"]))

static func plane_resale(p: Dictionary) -> int:
	return int(float(p["paid"]) * (0.5 + 0.35 * float(p["cond"]) / 100.0))

static func sell_plane(id: int) -> String:
	var p := _find(planes(), id)
	if p.is_empty():
		return "Этого самолёта больше нет."
	planes().erase(p)
	rev += 1
	Game.add_money(plane_resale(p), "Продажа самолёта")
	return ""

static func plane_fix_cost(p: Dictionary) -> int:
	return int((100.0 - float(p["cond"])) * float(Air.TYPES[p["t"]]["price"]) * 0.0000155)

static func fix_plane(id: int, told := true) -> String:
	var p := _find(planes(), id)
	var c := plane_fix_cost(p)
	if c <= 0:
		return "Самолёт в полном порядке."
	if told:
		if not Game.spend(c, "Обслуживание самолёта"):
			return "Нужно $%s." % Life.fmt(c)
	else:
		co()["day"]["fix"] = float(co()["day"]["fix"]) + c
	p["cond"] = 100.0
	rev += 1
	return ""

# ------------------------------------------------------------------ the books
static func wages() -> int:
	var t := 0
	for p: Dictionary in people():
		t += int(p["wage"])
	return t

## what a truck makes in a day by free orders, from what is usual
static func truck_day(u: Dictionary) -> float:
	if int(u["man"]) < 0 or float(u["cond"]) < 15.0:
		return 0.0
	var r := route(int(u["route"]))
	if not r.is_empty():
		return route_day(u, r)
	if not bool(co()["auto"]):
		return 0.0
	var cap := float(TYPES[u["t"]]["cap"]) * 0.8
	var trip := (4200.0 + 2300.0) / speed(u) + 2.0 * (18.0 + cap * 1.4)
	var one := (150.0 + 4.2 * 34.0 * pow(cap, 0.72)) * 1.05 * (0.85 + float(co()["rep"]) / 330.0)
	return DAY / trip * (one - fuel_cost(u["t"], 6.5)) * 0.92

static func estimate() -> int:
	if not founded():
		return 0
	var s := -float(OFFICE) - wages()
	for u: Dictionary in trucks():
		s += truck_day(u)
	for p: Dictionary in planes():
		s += plane_guess(p)
	return int(s)

static func tick(h: float) -> void:
	if not founded():
		return
	restock()
	advance()
	var d: Dictionary = co()["day"]
	var f := h / 24.0
	for p: Dictionary in planes():
		var q := plane_day(p)
		d["air"] = float(d["air"]) + float(q["rev"]) * f
		d["airc"] = float(d["airc"]) + float(q["cost"]) * f
		d["airt"] = float(d["airt"]) + float(q["tons"]) * f
		p["tons"] = float(p["tons"]) + float(q["tons"]) * f
		p["sum"] = float(p["sum"]) + (float(q["rev"]) - float(q["cost"])) * f
		if float(p["cond"]) >= 20.0:
			p["cond"] = maxf(float(p["cond"]) - h * (0.13 if String(p["how"]) == "new" else 0.2), 0.0)

static func daily() -> void:
	if not founded():
		return
	var c := co()
	if bool(c["fixer"]):
		for u: Dictionary in trucks():
			if float(u["cond"]) < 55.0:
				fix(int(u["id"]), false)
		for p: Dictionary in planes():
			if float(p["cond"]) < 50.0:
				fix_plane(int(p["id"]), false)
	for r: Dictionary in routes():
		r["last"] = int(float(r["t"]))
		r["t"] = 0.0
	for k: String in (st()["press"] as Dictionary).keys():
		st()["press"][k] = float(st()["press"][k]) * 0.55
		if float(st()["press"][k]) < 0.5:
			(st()["press"] as Dictionary).erase(k)
	_own_orders()
	var d: Dictionary = c["day"]
	var w := wages()
	var got := int(float(d["rev"]) + float(d["air"]))
	var cost := int(float(d["fuel"]) + float(d["airc"])) + OFFICE + w
	var tax := int(maxi(got - cost, 0) * Firm.TAX)
	var p2 := got - cost - int(float(d["fix"])) - tax
	var log_: Array = c["log"]
	log_.push_front({"d": Game.day - 1, "runs": int(d["runs"]), "tons": float(d["tons"]), "rev": int(float(d["rev"])), "air": int(float(d["air"])), "fuel": int(float(d["fuel"]) + float(d["airc"])), "wage": w + OFFICE, "fix": int(float(d["fix"])), "tax": tax, "trade": int(float(d["trade"])), "profit": p2})
	if log_.size() > 7:
		log_.resize(7)
	c["total"] = int(c["total"]) + p2 + int(float(d["trade"]))
	c["day"] = _zero()
	if p2 > 0:
		Bank.credit(p2, "Прибыль: " + String(c["name"]))
		Progress.count("biz_profit", p2)
		Progress.add_xp(15 + mini(p2 / 400, 120), "biz")
	elif p2 < 0 and Game.charge(-p2, "Убыток: " + String(c["name"])) > 0:
		c["rep"] = maxf(3.0, float(c["rep"]) - 8.0)
	if not trucks().is_empty() or not planes().is_empty():
		PhoneData.message("biz", "Грузы «%s»: рейсов %d, перевезено %d т, итог дня %s$%s." % [c["name"], int(d["runs"]), int(float(d["tons"]) + float(d["airt"])), "+" if p2 >= 0 else "−", Life.fmt(absi(p2))])

static func book() -> Array:
	if not founded():
		return []
	return [["Грузоперевозки", trucks().size() + planes().size(), 2 + people().size() + planes().size() * 4, int((co()["log"][0] as Dictionary)["profit"]) if not (co()["log"] as Array).is_empty() else 0]]

static func worth() -> int:
	if not founded():
		return 0
	var t := START / 2
	for u: Dictionary in trucks():
		t += resale(u)
	for p: Dictionary in planes():
		t += plane_resale(p)
	for g: String in st()["stock"]:
		t += int(float(st()["stock"][g]["paid"]))
	for o: Dictionary in moving():
		t += int(float(o["paid"]))
	return t

## own trucks bring the materials for one's own factories: a little cheaper
static func mats_k() -> float:
	return 0.95 if founded() and trucks().filter(func(u: Dictionary) -> bool: return int(u["man"]) >= 0).size() >= 3 else 1.0
