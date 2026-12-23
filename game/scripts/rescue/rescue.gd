class_name Rescue
extends RefCounted
## Rescue services in numbers: the calls of the city, the player's own service with its vehicles, crews and stations, the
## contract with the city, the books. A call has a real place in a real street: far away it is counted here, near the
## player RescueWorld puts it there with flames, wrecks and people, and what is done there counts here.

const START := 140000
const OFFICE := 380
const DAY := 2880.0
const HEAR := 420.0                # seconds a call waits before the city sends its own people
## what can happen. need: vehicle -> how many; work: seconds for one crew; till things get bad: `worse` seconds
const KINDS := {
	"carfire": {"name": "Горит машина", "need": {"pump": 1}, "work": 34.0, "pay": 1900, "icon": "🔥", "text": "Пламя из-под капота, рядом люди", "act": "Потушите огонь, пока машина не взорвалась"},
	"housefire": {"name": "Пожар в здании", "need": {"pump": 2, "ladder": 1}, "work": 80.0, "pay": 11500, "icon": "🔥", "text": "Огонь на фасаде, люди внутри", "act": "Потушите все очаги и помогите людям"},
	"trapped": {"name": "Авария, человек зажат в машине", "need": {"rescue": 1, "amb": 1}, "work": 46.0, "pay": 5400, "icon": "!", "text": "Двери заклинило, нужен инструмент", "act": "Вскройте машину и окажите помощь"},
	"gas": {"name": "Утечка газа", "need": {"rescue": 1}, "work": 30.0, "pay": 3300, "icon": "!", "text": "Газ у дороги: ни искры!", "act": "Перекройте вентиль. Не стреляйте!"},
	"height": {"name": "Человек на крыше", "need": {"ladder": 1}, "work": 36.0, "pay": 3800, "icon": "▲", "text": "Рабочий не может спуститься", "act": "Подгоните автолестницу и снимите человека"},
	"pipe": {"name": "Прорвало водопровод", "need": {"rescue": 1}, "work": 26.0, "pay": 2600, "icon": "●", "text": "Вода заливает улицу", "act": "Перекройте вентиль"},
	"heart": {"name": "Человеку плохо с сердцем", "need": {"amb": 1}, "work": 22.0, "pay": 2200, "icon": "+", "text": "Каждая минута на счету", "act": "Окажите первую помощь"},
	"block": {"name": "Грузовик перегородил дорогу", "need": {"tow": 1}, "work": 24.0, "pay": 2600, "icon": "⚓", "text": "За ним растёт пробка", "act": "Зацепите машину эвакуатором и уберите с дороги"},
}
const ORDER := ["carfire", "housefire", "trapped", "gas", "height", "pipe", "heart", "block"]
## model, price, crew, wage of one, money a day from the city for being ready
const TYPES := {
	"pump": {"name": "Пожарная автоцистерна", "model": "fire", "price": 310000, "crew": 4, "role": "Пожарный", "wage": 165, "ready": 4300, "v": 17.0, "text": "Тушит огонь: 5000 литров воды и лафетный ствол"},
	"ladder": {"name": "Пожарная автолестница", "model": "ladder", "price": 480000, "crew": 3, "role": "Пожарный", "wage": 165, "ready": 4900, "v": 15.0, "text": "Снимает людей с крыш и из окон"},
	"rescue": {"name": "Аварийно-спасательная машина", "model": "rescuer", "price": 260000, "crew": 3, "role": "Спасатель", "wage": 175, "ready": 3700, "v": 18.0, "text": "Режет металл, перекрывает газ и воду"},
	"amb": {"name": "Скорая помощь", "model": "ambulance", "price": 145000, "crew": 2, "role": "Фельдшер", "wage": 180, "ready": 2500, "v": 19.0, "text": "Врачи и носилки: сердце, травмы, аварии"},
	"tow": {"name": "Эвакуатор", "model": "tow", "price": 92000, "crew": 1, "role": "Водитель", "wage": 140, "ready": 1250, "v": 15.0, "text": "Убирает разбитые машины с дороги"},
	"heli": {"name": "Спасательный вертолёт", "model": "h145", "price": 1450000, "crew": 3, "role": "Пилот-спасатель", "wage": 320, "ready": 14500, "v": 48.0, "text": "Летит по прямой: люди на высоте, сердце, тяжёлые аварии"},
}
const TORDER := ["pump", "ladder", "rescue", "amb", "tow", "heli"]
## a helicopter can do the work of these
const HELI := ["ladder", "amb", "rescue"]
const NAMES := ["Служба 01", "Щит Мирадо", "Феникс", "Красный Крест Юга", "Спас-Сити", "Ангелы Залива"]
const FIRST := ["Марк", "Олег", "Нина", "Карлос", "Эмма", "Дэн", "Соня", "Руслан", "Лиза", "Хуан", "Вера", "Тимур", "Алекс", "Майя", "Игорь", "Роза"]
const LAST := ["Стоун", "Рамос", "Орлов", "Вега", "Ковач", "Лин", "Брукс", "Сантос", "Мороз", "Кинг", "Дуарте", "Белый", "Ортега", "Коваль", "Рид", "Фокс"]
const MOST_CALLS := 7

static var rev := 0
static var _gen: WorldGen
static var _streets: Array = []
static var _rng := RandomNumberGenerator.new()

static func st() -> Dictionary:
	if not Game.life.has("rescue"):
		Game.life["rescue"] = {}
	var s: Dictionary = Game.life["rescue"]
	for k: String in ["units", "calls", "done"]:
		if not s.has(k):
			s[k] = []
	if not s.has("co"):
		s["co"] = {}
	if not s.has("next"):
		s["next"] = 1
	return s

static func has() -> bool:
	return Game.life.has("rescue")

static func now() -> float:
	return Game.day * DAY + Game.time_hours * 120.0

static func _id() -> int:
	var n := int(st()["next"])
	st()["next"] = n + 1
	return n

static func co() -> Dictionary:
	return st()["co"]

static func founded() -> bool:
	return has() and not (st()["co"] as Dictionary).is_empty()

static func units() -> Array:
	return st()["units"] if has() else []

static func calls() -> Array:
	return st()["calls"] if has() else []

static func unit(id: int) -> Dictionary:
	for u: Dictionary in units():
		if int(u["id"]) == id:
			return u
	return {}

static func call_of(id: int) -> Dictionary:
	for c: Dictionary in calls():
		if int(c["id"]) == id:
			return c
	return {}

static func _zero() -> Dictionary:
	return {"rev": 0.0, "ready": 0.0, "fuel": 0.0, "fix": 0.0, "runs": 0, "late": 0}

static func found(nm: String) -> String:
	if founded():
		return "Служба уже есть."
	var t := nm.strip_edges().left(20)
	if t.length() < 2:
		return "Нужно название."
	if not Game.spend(START, "Спасательная служба «%s»" % t):
		return "Нужно $%s." % Life.fmt(START)
	st()["co"] = {"name": t, "body": "c1121f", "line": "f4f5f2", "rep": 45.0, "auto": true, "fixer": true, "since": Game.day, "total": 0, "saved": 0, "runs": 0, "best": 0.0, "day": _zero(), "log": []}
	rev += 1
	PhoneData.message("biz", "Служба «%s» заключила договор с городом. Купите машину, наберите экипаж — диспетчер начнёт передавать вызовы." % t)
	return ""

static func set_look(key: String, v: Variant) -> void:
	co()[key] = v
	rev += 1

# ------------------------------------------------------------------ stations, vehicles, crews
static func stations() -> Array:
	return Firm.of_kind("station")

static func _parts(p: String) -> int:
	var n := 0
	for id: String in stations():
		n += Firm.part(Firm.rec(id), p)
	return n

static func most() -> int:
	return 4 + stations().size() * 4 + _parts("bays") * 3

static func price(t: String, how: String) -> int:
	return int(float(TYPES[t]["price"]) * (1.0 if how == "new" else 0.56))

static func buy(t: String, how := "new") -> String:
	if not founded():
		return "Сначала откройте службу."
	if units().size() >= most():
		return "Нет места: постройте спасательную станцию или добавьте боксы."
	if t == "heli" and _parts("pad") == 0:
		return "Нужна вертолётная площадка на станции."
	var c := price(t, how)
	if not Game.spend(c, "Спасательная техника"):
		return "Нужно $%s." % Life.fmt(c)
	st()["units"].append({"id": _id(), "t": t, "how": how, "cond": 100.0 if how == "new" else 72.0, "men": 0, "skill": 0.0, "head": "", "job": {}, "runs": 0, "sum": 0.0, "saved": 0, "back": 0.0})
	rev += 1
	return ""

static func resale(u: Dictionary) -> int:
	return int(float(TYPES[u["t"]]["price"]) * (0.62 if String(u["how"]) == "new" else 0.4) * lerpf(0.45, 1.0, float(u["cond"]) / 100.0))

static func idle(u: Dictionary) -> bool:
	return (u["job"] as Dictionary).is_empty() and now() >= float(u["back"])

static func sell(id: int) -> String:
	var u := unit(id)
	if u.is_empty():
		return "Этой машины больше нет."
	if not idle(u):
		return "Машина на вызове."
	Bank.credit(resale(u), "Продажа спасательной техники")
	units().erase(u)
	rev += 1
	return ""

static func hire_cost(u: Dictionary) -> int:
	return int(TYPES[u["t"]]["wage"]) * 4

## one more person for the crew
static func hire(id: int) -> String:
	var u := unit(id)
	var ty: Dictionary = TYPES[u["t"]]
	if int(u["men"]) >= int(ty["crew"]):
		return "Экипаж полный."
	var c := hire_cost(u)
	if not Game.spend(c, "Набор в экипаж"):
		return "Нужно $%s." % Life.fmt(c)
	var n := int(u["men"])
	u["skill"] = (float(u["skill"]) * n + _rng.randf_range(18.0, 46.0)) / (n + 1)
	u["men"] = n + 1
	if String(u["head"]) == "":
		u["head"] = "%s %s" % [FIRST[_rng.randi() % FIRST.size()], LAST[_rng.randi() % LAST.size()]]
	rev += 1
	return ""

static func hire_all(id: int) -> String:
	var u := unit(id)
	while int(u["men"]) < int(TYPES[u["t"]]["crew"]):
		var e := hire(id)
		if e != "":
			return e
	return ""

static func dismiss(id: int) -> String:
	var u := unit(id)
	if not idle(u):
		return "Экипаж на вызове."
	if int(u["men"]) <= 0:
		return "Экипажа нет."
	u["men"] = int(u["men"]) - 1
	if int(u["men"]) == 0:
		u["skill"] = 0.0
		u["head"] = ""
	rev += 1
	return ""

static func train_cost(u: Dictionary) -> int:
	return int((900 + 60 * float(u["skill"])) * (0.6 if _parts("train") > 0 else 1.0))

static func train(id: int) -> String:
	var u := unit(id)
	if int(u["men"]) == 0:
		return "Сначала наберите экипаж."
	if not idle(u):
		return "Экипаж на вызове."
	if float(u["skill"]) >= 100.0:
		return "Учить их больше нечему."
	var c := train_cost(u)
	if not Game.spend(c, "Учения экипажа"):
		return "Нужно $%s." % Life.fmt(c)
	u["skill"] = minf(float(u["skill"]) + (12.0 if _parts("train") > 0 else 7.0), 100.0)
	u["back"] = now() + 90.0
	rev += 1
	return ""

static func fix_cost(u: Dictionary) -> int:
	return int(float(TYPES[u["t"]]["price"]) * 0.0009 * (100.0 - float(u["cond"])) * (0.6 if _parts("fix") > 0 else 1.0))

static func fix(id: int, told := true) -> String:
	var u := unit(id)
	var c := fix_cost(u)
	if c <= 0:
		return "Машина в полном порядке."
	if told:
		if not Game.spend(c, "Ремонт спасательной техники"):
			return "Нужно $%s." % Life.fmt(c)
	else:
		co()["day"]["fix"] = float(co()["day"]["fix"]) + c
	u["cond"] = 100.0
	rev += 1
	return ""

static func ready(u: Dictionary) -> bool:
	return idle(u) and int(u["men"]) >= int(TYPES[u["t"]]["crew"]) and float(u["cond"]) >= 20.0

static func why(u: Dictionary) -> String:
	var j: Dictionary = u["job"]
	if not j.is_empty():
		return {"go": "Едет на вызов", "work": "Работает на месте"}.get(String(j["ph"]), "На вызове")
	if int(u["men"]) < int(TYPES[u["t"]]["crew"]):
		return "Не хватает людей"
	if float(u["cond"]) < 20.0:
		return "Нужен ремонт"
	return "Готов к выезду" if idle(u) else "Возвращается на базу"

# ------------------------------------------------------------------ places
static func gen() -> WorldGen:
	var g := GameWorld.gen_ref
	if g != _gen:
		_gen = g
		_streets.clear()
	return g

## straight city streets of the home island
static func streets() -> Array:
	var g := gen()
	if _streets.is_empty():
		for e in g.home_edges:
			var ed: Dictionary = g.edges[e]
			if int(ed["type"]) > WorldGen.RT.AVENUE or bool(ed["bridge"]) or bool(ed["tunnel"]) or float(ed["len"]) < 75.0 or not g.live_edge(e):
				continue
			var m: Vector3 = (g.nodes[ed["a"]] + g.nodes[ed["b"]]) * 0.5
			if absf(m.x) < WorldGen.HALF - 200.0 and absf(m.z) < WorldGen.HALF - 200.0 and WorldGen.is_city(WorldGen.district_at(m.x, m.z)):
				_streets.append(e)
	return _streets

## the kerb lane of a street: like CityEvents._road_spot
static func spot(e: int, from: int, s: float) -> Dictionary:
	var g := gen()
	var ed: Dictionary = g.edges[e]
	var lane := int(ed["lanes"]) - 1
	var dir := g.edge_dir(e, from)
	var right := Vector3(-dir.z, 0, dir.x)
	var tm := GameWorld.instance.traffic
	return {"e": e, "from": from, "lane": lane, "s": s, "pos": tm._pos_on(e, from, lane, s), "dir": dir, "right": right, "kerb": float(ed["width"]) * 0.5 - tm._lane_offset(ed, lane) + 1.1}

static func call_pos(c: Dictionary) -> Vector3:
	return Vector3(c["x"], c["y"], c["z"])

static func where_text(c: Dictionary) -> String:
	return Lang.t(String(WorldGen.DISTRICT_NAMES[WorldGen.district_at(float(c["x"]), float(c["z"]))]))

## the front of a low building near this street: {face pos, n (out of the wall), h, w}; {} = none
static func facade(at: Vector3, low: float, high: float) -> Dictionary:
	var g := gen()
	var best := {}
	var bd := 46.0
	for b: Dictionary in g.buildings:
		var r: Rect2 = b["rect"]
		var c := r.get_center()
		if absf(c.x - at.x) > 90.0 or absf(c.y - at.z) > 90.0 or b.has("gone"):
			continue
		if float(b["h"]) < low or float(b["h"]) > high or not (b["tiers"] as Array).is_empty() or minf(r.size.x, r.size.y) < 9.0 or String(b["roof"]) != "flat":
			continue
		# the wall that looks at the street
		var p := Vector2(clampf(at.x, r.position.x, r.end.x), clampf(at.z, r.position.y, r.end.y))
		var d := p.distance_to(Vector2(at.x, at.z))
		if d >= bd or d < 4.0:
			continue
		var n := Vector2(at.x, at.z) - p
		n = Vector2(signf(n.x), 0) if absf(n.x) > absf(n.y) else Vector2(0, signf(n.y))
		var mid := Vector2(p.x, p.y)
		var wide := r.size.y if n.x != 0.0 else r.size.x
		if n.x != 0.0:
			mid.y = clampf(p.y, r.position.y + minf(wide * 0.4, 7.0), r.end.y - minf(wide * 0.4, 7.0))
		else:
			mid.x = clampf(p.x, r.position.x + minf(wide * 0.4, 7.0), r.end.x - minf(wide * 0.4, 7.0))
		bd = d
		best = {"p": Vector3(mid.x, float(b["y0"]), mid.y), "n": Vector3(n.x, 0, n.y), "h": float(b["h"]), "w": wide, "d": d}
	return best

# ------------------------------------------------------------------ calls
## a new call somewhere in the city (or at a given street); {} when there is no good place
static func ring(kind: String, near := Vector3.INF, lo := 0.0, hi := 1e9, id_edge := -1) -> Dictionary:
	var g := gen()
	var all := streets()
	if near != Vector3.INF and hi < 1e8:
		all = all.filter(func(q: int) -> bool:
			var m: Vector3 = (g.nodes[g.edges[q]["a"]] + g.nodes[g.edges[q]["b"]]) * 0.5
			var far := Vector2(m.x - near.x, m.z - near.z).length()
			return far > lo - 60.0 and far < hi + 60.0)
	if all.is_empty():
		return {}
	for k in 40:
		var e: int = id_edge if id_edge >= 0 else all[_rng.randi() % all.size()]
		var ed: Dictionary = g.edges[e]
		var from: int = ed["a"] if _rng.randf() < 0.5 else ed["b"]
		var sp := spot(e, from, float(ed["len"]) * _rng.randf_range(0.42, 0.58))
		var p: Vector3 = sp["pos"]
		if near != Vector3.INF:
			var d := Vector2(p.x - near.x, p.z - near.z).length()
			if d < lo or d > hi:
				continue
		if calls().any(func(c: Dictionary) -> bool: return call_pos(c).distance_to(p) < 160.0):
			continue
		if kind in ["housefire", "height"] and facade(p + (sp["right"] as Vector3) * 5.0, 5.0, 15.0).is_empty():
			continue
		var sev := _rng.randf_range(0.8, 1.35)
		var c2 := {"id": _id(), "k": kind, "x": p.x, "y": p.y, "z": p.z, "e": e, "from": from, "s": float(sp["s"]), "t0": now(), "till": now() + HEAR * _rng.randf_range(0.9, 1.3), "sev": sev, "left": 1.0, "first": 0.0, "me": false, "real": false, "city": false}
		calls().append(c2)
		rev += 1
		return c2
	return {}

static func needs(c: Dictionary) -> Dictionary:
	return KINDS[c["k"]]["need"]

static func sent(c: Dictionary) -> Array:
	return units().filter(func(u: Dictionary) -> bool: return not (u["job"] as Dictionary).is_empty() and int(u["job"]["c"]) == int(c["id"]))

static func does(t: String, need: String) -> bool:
	return t == need or t == "heli" and need in HELI

## what is still missing there: vehicle type -> how many
static func missing(c: Dictionary) -> Dictionary:
	var out := (needs(c) as Dictionary).duplicate()
	for u: Dictionary in sent(c):
		for n: String in out.keys():
			if does(u["t"], n) and int(out[n]) > 0:
				out[n] = int(out[n]) - 1
				break
	for n2: String in out.keys():
		if int(out[n2]) <= 0:
			out.erase(n2)
	return out

static func reward(c: Dictionary) -> int:
	return int(0.7 * float(KINDS[c["k"]]["pay"]) * float(c["sev"]) * lerpf(0.85, 1.25, float(co().get("rep", 45.0)) / 100.0))

static func base(u: Dictionary) -> Vector3:
	var l := stations()
	if l.is_empty() or String(u["t"]) == "":
		var h: Vector3 = gen().hub.get("er", Vector3.ZERO)
		return h
	var id: String = l[int(u["id"]) % l.size()]
	return Land.frame(id) * Vector3(0, 0, float(Land.place(id)["d"]) * 0.5)

static func seconds(u: Dictionary, to: Vector3) -> float:
	var a := base(u)
	var v := float(TYPES[u["t"]]["v"]) * (1.12 if _parts("radio") > 0 else 1.0)
	if String(u["t"]) == "heli":
		return 12.0 + a.distance_to(to) / v
	var way := gen().route(a, to)
	var ln := 0.0
	for i in way.size() - 1:
		ln += way[i].distance_to(way[i + 1])
	return 8.0 + maxf(ln, a.distance_to(to)) / v

static func send(uid: int, cid: int) -> String:
	var u := unit(uid)
	var c := call_of(cid)
	if c.is_empty():
		return "Этот вызов уже закрыт."
	if u.is_empty() or not ready(u):
		return "Эта машина сейчас не может выехать."
	u["job"] = {"c": cid, "ph": "go", "t0": now(), "eta": seconds(u, call_pos(c))}
	rev += 1
	return ""

## the best free ones for what is missing; how many went
static func dispatch(c: Dictionary) -> int:
	var n := 0
	var need := missing(c)
	for t: String in need:
		for i in int(need[t]):
			var best := {}
			var bs := 1e9
			for u: Dictionary in units():
				if ready(u) and does(u["t"], t):
					var s := seconds(u, call_pos(c)) + (40.0 if String(u["t"]) != t else 0.0)
					if s < bs:
						bs = s
						best = u
			if not best.is_empty() and send(int(best["id"]), int(c["id"])) == "":
				n += 1
	return n

static func recall(uid: int) -> void:
	var u := unit(uid)
	if u.is_empty() or (u["job"] as Dictionary).is_empty():
		return
	u["job"] = {}
	u["back"] = now() + 45.0
	rev += 1

## where a unit is by now on the straight way of the roads
static func where(u: Dictionary) -> Vector3:
	var j: Dictionary = u["job"]
	if j.is_empty():
		return base(u)
	var c := call_of(int(j["c"]))
	if c.is_empty():
		return base(u)
	var to := call_pos(c)
	if String(j["ph"]) != "go":
		return to
	var f := clampf((now() - float(j["t0"])) / maxf(float(j["eta"]), 1.0), 0.0, 1.0)
	var a := base(u)
	if String(u["t"]) == "heli":
		return a.lerp(to, f) + Vector3(0, 60.0 * sin(f * PI), 0)
	var way := gen().route(a, to)
	if way.size() < 2:
		return a.lerp(to, f)
	var ln := 0.0
	for i in way.size() - 1:
		ln += way[i].distance_to(way[i + 1])
	var s := ln * f
	for i2 in way.size() - 1:
		var d := way[i2].distance_to(way[i2 + 1])
		if s <= d:
			return way[i2].lerp(way[i2 + 1], s / maxf(d, 0.01))
		s -= d
	return to

static var _last := 0.0
## the calls go on
static func advance() -> void:
	if not has():
		return
	var n := now()
	var dt := clampf(n - _last, 0.0, 60.0) if _last > 0.0 and n >= _last else 0.0
	_last = n
	for c: Dictionary in calls().duplicate():
		var here := 0
		var kinds := {}
		for u: Dictionary in sent(c):
			var j: Dictionary = u["job"]
			if String(j["ph"]) == "go" and n >= float(j["t0"]) + float(j["eta"]) and not bool(c["real"]):
				arrive(u, c)
			if String(j["ph"]) == "work":
				here += 1
				kinds[u["t"]] = true
				if not bool(c["real"]):
					c["left"] = float(c["left"]) - dt * (0.7 + float(u["skill"]) / 125.0) / (float(KINDS[c["k"]]["work"]) * float(c["sev"]) * float(count(c)))
		if bool(c["real"]):
			continue          # (it is there in the street: RescueScene says when it is over)
		var need := missing(c)
		if here > 0 and not need.is_empty():
			c["left"] = maxf(float(c["left"]), 0.35 if n < float(c["till"]) + 120.0 else 0.0)      # (without the others it is not finished, the city sends them in the end)
		if here > 0 and float(c["left"]) <= 0.0:
			finish(c)
		elif here == 0 and n > float(c["till"]) and sent(c).is_empty():
			_lost(c)

static func count(c: Dictionary) -> int:
	var s := 0
	for k: String in needs(c):
		s += int(needs(c)[k])
	return maxi(s, 1)

static func arrive(u: Dictionary, c: Dictionary) -> void:
	# (while the hours are skipped the clock jumps: the time of the arrival counts, not when it was noticed)
	var t := now() if bool(c["real"]) else minf(float(u["job"]["t0"]) + float(u["job"]["eta"]), now())
	u["job"]["ph"] = "work"
	u["job"]["t0"] = t
	if float(c["first"]) <= 0.0:
		c["first"] = maxf(t - float(c["t0"]), 1.0)

## 1.3 for a quick answer … 0.6 for a slow one
static func grade(c: Dictionary) -> float:
	var s := float(c["first"])
	return 1.3 if s < 90.0 else (1.0 if s < 200.0 else (0.8 if s < 330.0 else 0.6))

static func minutes(s: float) -> int:
	return maxi(1, int(roundf(s / 2.0)))

## done; `mine`: how much of it the player did with his own hands (0..1)
static func finish(c: Dictionary, mine := 0.0) -> Dictionary:
	if not c in calls():
		return {}
	var l := sent(c)
	calls().erase(c)
	rev += 1
	var out := {"pay": 0, "own": 0}
	var g := grade(c) if float(c["first"]) > 0.0 else 1.0
	if founded() and not l.is_empty():
		var part := clampf(float(l.size()) / count(c), 0.34, 1.0)
		var pay := int(reward(c) * g * part)
		out["pay"] = pay
		var d: Dictionary = co()["day"]
		d["rev"] = float(d["rev"]) + pay
		d["runs"] = int(d["runs"]) + 1
		if g < 0.9:
			d["late"] = int(d["late"]) + 1
		co()["runs"] = int(co()["runs"]) + 1
		co()["saved"] = int(co()["saved"]) + saves(c)
		co()["rep"] = clampf(float(co()["rep"]) + (2.2 if g > 1.0 else (1.0 if g >= 1.0 else -0.6)), 3.0, 100.0)
		if float(co()["best"]) <= 0.0 or float(c["first"]) < float(co()["best"]):
			co()["best"] = float(c["first"])
		for u: Dictionary in l:
			var far := base(u).distance_to(call_pos(c)) * 1.3
			d["fuel"] = float(d["fuel"]) + 20.0 + far * (0.35 if String(u["t"]) == "heli" else 0.03)
			u["runs"] = int(u["runs"]) + 1
			u["sum"] = float(u["sum"]) + float(pay) / l.size()
			u["saved"] = int(u["saved"]) + saves(c)
			u["skill"] = minf(float(u["skill"]) + 1.6, 100.0)
			u["cond"] = maxf(float(u["cond"]) - _rng.randf_range(1.2, 3.2) * (1.0 if String(u["how"]) == "new" else 1.5), 0.0)
			u["job"] = {}
			u["back"] = now() + minf(seconds(u, call_pos(c)) * 0.7, 160.0)
		st()["done"].push_front({"k": c["k"], "x": c["x"], "z": c["z"], "pay": pay, "min": minutes(float(c["first"])), "g": g, "day": Game.day})
		if (st()["done"] as Array).size() > 12:
			(st()["done"] as Array).resize(12)
	if mine > 0.0:
		out["own"] = int(float(KINDS[c["k"]]["pay"]) * float(c["sev"]) * clampf(mine, 0.15, 1.0) * 0.6)
		Bank.credit(int(out["own"]), "Премия города: " + String(KINDS[c["k"]]["name"]))
		st()["mine"] = int(st().get("mine", 0)) + 1
	return out

static func saves(c: Dictionary) -> int:
	return {"housefire": 2, "trapped": 1, "height": 1, "heart": 1}.get(c["k"], 0)

## nobody came: the city's own people did it
static func _lost(c: Dictionary) -> void:
	calls().erase(c)
	rev += 1
	if founded() and able(c["k"]):
		co()["rep"] = maxf(float(co()["rep"]) - 1.2, 3.0)
		co()["day"]["late"] = int(co()["day"]["late"]) + 1

## has the service somebody at all for calls like this?
static func able(k: String) -> bool:
	for n: String in KINDS[k]["need"]:
		if units().any(func(u: Dictionary) -> bool: return does(u["t"], n) and int(u["men"]) >= int(TYPES[u["t"]]["crew"])):
			return true
	return false

# ------------------------------------------------------------------ the day
## how many calls at once this service can look after, about
static func crews() -> int:
	return units().filter(func(u: Dictionary) -> bool: return int(u["men"]) >= int(TYPES[u["t"]]["crew"])).size()

## calls an hour for one's own service: the city trusts a bigger and a better one with more
static func rate() -> float:
	var h := Game.time_hours
	return _rate(h > 7.0 and h < 23.0)

static func _rate(day: bool) -> float:
	var r := 1.0 if day else 0.5
	if Game.weather in ["storm", "heavy_rain", "blizzard", "snow"]:
		r *= 1.35
	return r * lerpf(0.75, 1.2, float(co().get("rep", 45.0)) / 100.0) * clampf(crews() * 0.13, 0.12, 1.7)

## how much of what a call needs is there: 0..1
static func cover(k: String) -> float:
	var n := 0
	var all := 0
	for t: String in KINDS[k]["need"]:
		var want := int(KINDS[k]["need"][t])
		all += want
		n += mini(want, units().filter(func(u: Dictionary) -> bool: return does(u["t"], t) and int(u["men"]) >= int(TYPES[u["t"]]["crew"])).size())
	return float(n) / maxi(all, 1)

static func weights() -> Dictionary:
	var w := {"carfire": 1.3, "housefire": 0.8, "trapped": 1.1, "gas": 0.7, "height": 0.8, "pipe": 0.8, "heart": 1.6, "block": 1.2}
	if Game.weather in ["storm", "heavy_rain", "snow", "blizzard"]:
		w["trapped"] = 2.2
		w["block"] = 1.9
		w["housefire"] = 0.5
	# (the dispatcher hands over what this service can do)
	if founded():
		for k: String in w:
			w[k] = float(w[k]) * maxf(pow(cover(k), 2.0), 0.02)
	return w

static func pick() -> String:
	var w := weights()
	var sum := 0.0
	for k2: String in w:
		sum += float(w[k2])
	var r := _rng.randf() * sum
	for k3: String in w:
		r -= float(w[k3])
		if r <= 0.0:
			return k3
	return "heart"

static func tick(h: float) -> void:
	if not founded():
		return
	advance()
	if units().any(func(u: Dictionary) -> bool: return int(u["men"]) > 0) and calls().size() < MOST_CALLS and GameWorld.instance != null:
		if _rng.randf() < 1.0 - exp(-rate() * h):
			# (each station looks after the streets around it)
			var k := pick()
			var c := ring(k, base(units()[_rng.randi() % units().size()]), 0.0, 1900.0)
			if c.is_empty():
				c = ring(k)
			if not c.is_empty() and not bool(co()["auto"]):
				PhoneData.message("biz", "Вызов: %s, %s. Отправьте машину в приложении." % [Lang.t(String(KINDS[c["k"]]["name"])), where_text(c)])
	if bool(co()["auto"]):
		for c2: Dictionary in calls():
			if not missing(c2).is_empty():
				dispatch(c2)
	var d: Dictionary = co()["day"]
	d["ready"] = float(d["ready"]) + ready_pay() * h / 24.0

## what the city pays a day for the crews that stand ready
static func ready_pay() -> float:
	var s := 0.0
	for u: Dictionary in units():
		if int(u["men"]) >= int(TYPES[u["t"]]["crew"]) and float(u["cond"]) >= 20.0:
			s += float(TYPES[u["t"]]["ready"])
	return s * lerpf(0.6, 1.25, float(co()["rep"]) / 100.0)

static func wages() -> int:
	var s := 0
	for u: Dictionary in units():
		s += int(u["men"]) * int(float(TYPES[u["t"]]["wage"]) * (1.0 + float(u["skill"]) / 250.0))
	return s

static func estimate() -> int:
	if not founded():
		return 0
	var w := weights()
	var sum := 0.0
	var avg := 0.0
	for k: String in w:
		sum += float(w[k])
		avg += float(w[k]) * float(KINDS[k]["pay"]) * cover(k)
	var n := _rate(true) * 16.0 + _rate(false) * 8.0
	var calls_ := 0.0 if crews() == 0 else n * 0.65 * avg / sum * lerpf(0.85, 1.25, float(co()["rep"]) / 100.0) * 1.1
	var got := ready_pay() + calls_
	var cost := wages() + OFFICE + units().size() * 160.0
	return int((got - cost) * (1.0 - Firm.TAX if got > cost else 1.0))

static func daily() -> void:
	if not founded():
		return
	var c := co()
	if bool(c["fixer"]):
		for u: Dictionary in units():
			if float(u["cond"]) < 60.0:
				fix(int(u["id"]), false)
	var d: Dictionary = c["day"]
	var w := wages()
	var got := int(float(d["rev"]) + float(d["ready"]))
	var cost := int(float(d["fuel"])) + OFFICE + w
	var tax := int(maxi(got - cost, 0) * Firm.TAX)
	var p := got - cost - int(float(d["fix"])) - tax
	var log_: Array = c["log"]
	log_.push_front({"d": Game.day - 1, "runs": int(d["runs"]), "late": int(d["late"]), "rev": int(float(d["rev"])), "ready": int(float(d["ready"])), "fuel": int(float(d["fuel"])), "wage": w + OFFICE, "fix": int(float(d["fix"])), "tax": tax, "profit": p})
	if log_.size() > 7:
		log_.resize(7)
	c["total"] = int(c["total"]) + p
	c["day"] = _zero()
	if p > 0:
		Bank.credit(p, "Прибыль: " + String(c["name"]))
		Progress.count("biz_profit", p)
		Progress.add_xp(15 + mini(p / 400, 120), "biz")
	elif p < 0 and Game.charge(-p, "Убыток: " + String(c["name"])) > 0:
		c["rep"] = maxf(3.0, float(c["rep"]) - 8.0)
	if not units().is_empty():
		PhoneData.message("biz", "Служба «%s»: вызовов %d, итог дня %s$%s." % [c["name"], int(d["runs"]), "+" if p >= 0 else "−", Life.fmt(absi(p))])

static func book() -> Array:
	if not founded():
		return []
	var men := 0
	for u: Dictionary in units():
		men += int(u["men"])
	return [["Спасательная служба", units().size(), 2 + men, int((co()["log"][0] as Dictionary)["profit"]) if not (co()["log"] as Array).is_empty() else 0]]

static func worth() -> int:
	if not founded():
		return 0
	var t := START / 2
	for u: Dictionary in units():
		t += resale(u)
	return t

## the safer the city, the more guests come: up to 6 % for one's own enterprises
static func calm() -> float:
	if not founded() or units().is_empty():
		return 0.0
	return clampf((float(co()["rep"]) - 50.0) / 50.0, 0.0, 1.0) * 0.06
