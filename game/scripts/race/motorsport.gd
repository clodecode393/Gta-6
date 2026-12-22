class_name Motorsport
extends RefCounted
## Motorsport on paper: classes by what a car can really do round the circuit, tracks, the programme of the day,
## championships with drivers and teams, the player's own team (drivers, mechanics, engineer, sponsors) and records.
## Everything saved lives in Game.life["race"]; RaceWorld puts it on the asphalt.

## id: name, index from, to, how much the money is multiplied, hire car, its price
const CLASSES := {
	"road": ["Дорожные", 0, 660, 1.0, "hyundai_i30n", 300],
	"sport": ["Спортивные", 0, 765, 2.2, "porsche_718", 1200],
	"gt": ["GT", 0, 850, 4.5, "kseg_agera", 3500],
	"hyper": ["Гиперкары", 0, 925, 9.0, "bugatti_divo", 9000],
	"x": ["Экстрим", 0, 999999, 20.0, "works_2", 22000],
}
const CLASS_ORDER := ["road", "sport", "gt", "hyper", "x"]
## id: name, usual laps, places on the grid, places the way goes through (city), what kind
const TRACKS := {
	"gp": ["Автодром: большая трасса", 3, 12, []],
	"short": ["Автодром: короткая трасса", 5, 12, []],
	"downtown": ["Кольцо Даунтауна", 2, 8, [Vector3(480, 0, 480), Vector3(480, 0, -480), Vector3(-480, 0, -480), Vector3(-480, 0, 480)]],
	"castillo": ["Улицы Кастильо", 3, 8, [Vector3(-2100, 0, 1440), Vector3(-1500, 0, 1440), Vector3(-1500, 0, 840), Vector3(-2400, 0, 840), Vector3(-2400, 0, 1440)]],
	"laguna": ["Большая петля Лагуны", 1, 8, [Vector3(4080, 0, 0), Vector3(4080, 0, -600), Vector3(4750, 0, -2150), Vector3(5850, 0, -950), Vector3(5850, 0, 900), Vector3(4750, 0, 1950), Vector3(4080, 0, 600)]],
	"pueblo": ["Западный городок", 3, 8, [Vector3(-3480, 0, 240), Vector3(-4080, 0, 240), Vector3(-4080, 0, -240), Vector3(-3480, 0, -240)]],
	"strip": ["Прямая скорости", 1, 2, []],
}
const TRACK_ORDER := ["gp", "short", "downtown", "castillo", "pueblo", "laguna"]
const POINTS := [25, 18, 15, 12, 10, 8, 6, 4, 2, 1]
const SHARE := [1.0, 0.55, 0.35, 0.2, 0.12, 0.08]     # of the prize, by place
const LEVELS := [["Спокойный", -0.11], ["Обычный", -0.05], ["Сильный", -0.015], ["Легенды", 0.02]]
const KINDS := {
	"race": ["Гонка", "Первый на финише — победитель"],
	"elim": ["На выбывание", "Со второго круга последний сходит с трассы"],
	"trial": ["Гонка на время", "Три быстрых круга, медали по времени"],
	"drag": ["Драг-турнир", "Восемь машин, три дуэли на 402 м"],
	"practice": ["Свободные заезды", "Круги с секундомером, сколько угодно"],
}
const TEAMS := [["Лагуна Рейсинг", "0891b2"], ["Торнадо Моторспорт", "ea580c"], ["Север Ойл", "1d4ed8"], ["Кастильо Кастомс", "c81e1e"], ["Рапира", "7c3aed"], ["Пальма Банк", "0f8a5f"], ["Стрела Авто", "e5e7eb"], ["Чёрный Берег", "1f2430"]]
## name, team, skill 0…1, how bold
const DRIVERS := [["Марко Вега", 0, 0.985, 0.6], ["Ирина Сато", 1, 0.98, 0.5], ["Дэн Холлоуэй", 2, 0.97, 0.7], ["Лука Ферраро", 3, 0.965, 0.8], ["Аня Ковач", 4, 0.96, 0.5], ["Тео Барнс", 5, 0.95, 0.4],
	["Нико Рамос", 6, 0.945, 0.7], ["Джейд Уинтерс", 7, 0.94, 0.6], ["Олег Марченко", 0, 0.93, 0.4], ["Сэм Окафор", 1, 0.925, 0.6], ["Клара Линд", 2, 0.92, 0.3], ["Рик Стоун", 3, 0.91, 0.9],
	["Мия Торрес", 4, 0.905, 0.5], ["Виктор Грей", 5, 0.895, 0.6], ["Юна Пак", 6, 0.885, 0.4], ["Билл Картер", 7, 0.87, 0.5]]
## drivers without a contract: name, skill, wage a day, fee for signing
const AGENTS := [["Паша Орлов", 0.86, 180, 4000], ["Грета Нильсен", 0.89, 340, 9000], ["Хуго Мендес", 0.91, 520, 18000], ["Лия Чен", 0.935, 900, 40000], ["Адам Новак", 0.95, 1500, 90000], ["Соня Белл", 0.965, 2600, 180000], ["Кай Андерсен", 0.98, 4800, 420000], ["Рэй Морган", 0.99, 8000, 900000]]
const SPONSORS := {
	"kola": ["Тропик Кола", 0, 1500, 4000, "f5b301"],
	"tyres": ["Шины Торнадо", 3, 3500, 9000, "111827"],
	"bank": ["Пальма Банк", 8, 9000, 25000, "047857"],
	"oil": ["Север Ойл", 15, 20000, 60000, "1d4ed8"],
	"tv": ["Телеканал 7", 25, 45000, 140000, "be185d"],
}
const SPONSOR_ORDER := ["kola", "tyres", "bank", "oil", "tv"]
const TEAM_FEE := 120000
## championships: name, class, rounds [track, laps, weather], fee, prizes for the drivers' table, races behind you to enter
const SERIES := {
	"cup_road": ["Кубок Сан-Мирадо", "road", [["short", 4, ""], ["pueblo", 2, ""], ["gp", 2, "rain"], ["castillo", 2, ""]], 1500, [30000, 15000, 8000], 0],
	"cup_sport": ["Спортивная серия", "sport", [["gp", 2, ""], ["downtown", 2, ""], ["short", 5, "rain"], ["gp", 3, ""]], 5000, [90000, 45000, 22000], 2],
	"cup_gt": ["GT Мирадо", "gt", [["gp", 3, ""], ["laguna", 1, ""], ["short", 6, ""], ["downtown", 2, "rain"], ["gp", 4, ""]], 15000, [300000, 150000, 80000], 5],
	"cup_hyper": ["Гиперсерия", "hyper", [["gp", 3, ""], ["castillo", 3, ""], ["gp", 3, "rain"], ["laguna", 1, ""], ["short", 8, ""]], 40000, [900000, 450000, 220000], 10],
	"cup_snow": ["Зимний кубок", "sport", [["short", 3, "snow"], ["gp", 2, "blizzard"], ["short", 4, "snow"]], 6000, [110000, 55000, 25000], 3],
	"cup_x": ["Кубок прототипов", "x", [["gp", 4, ""], ["short", 8, ""], ["gp", 4, "rain"], ["laguna", 1, ""], ["gp", 5, ""]], 100000, [3000000, 1500000, 700000], 15],
}
const SERIES_ORDER := ["cup_road", "cup_sport", "cup_snow", "cup_gt", "cup_hyper", "cup_x"]

static func st() -> Dictionary:
	return Game.life["race"]

## cash first, then the account; false (and nothing paid) when both together are not enough
static func _pay(sum: int, why: String) -> bool:
	if sum <= 0:
		return true
	if not Game.can_afford(sum):
		return false
	Game.charge(sum, why)
	return true

# ------------------------------------------------------------------ what a car can do
static var _idx := {}

## 60000 / the time round the big circuit: a Golf 635, a 911 725, a Chiron 917
static func index(model: String, upgrades := {}) -> int:
	var key := model + JSON.stringify([upgrades.get("setup"), upgrades.get("engine"), upgrades.get("turbo"), upgrades.get("suspension"), upgrades.get("brakes"), upgrades.get("tyres")])
	if VehicleCatalog.spec(model).has("own"):
		key += str(VehicleCatalog.spec(model)["power"]) + str(VehicleCatalog.spec(model)["mass"])
	if not _idx.has(key):
		_idx[key] = int(60000.0 / Autodrome.track("gp").lap_time(RaceLine.sheet(VehicleCatalog.spec(model), upgrades)))
	return _idx[key]

static func can_race(model: String) -> bool:
	var s := VehicleCatalog.spec(model)
	return String(s["kind"]) == "car" and not String(s.get("cls", "")) in ["truck", "bus"]

static func class_of(ix: int) -> String:
	for c: String in CLASS_ORDER:
		if ix <= int(CLASSES[c][2]):
			return c
	return "x"

static func fits(cls: String, ix: int) -> bool:
	return ix <= int(CLASSES[cls][2])

static func class_name_of(c: String) -> String:
	return String(CLASSES[c][0])

# ------------------------------------------------------------------ tracks
static var _tracks := {}

static func track(id: String) -> RaceLine:
	if Autodrome.has_track(id):
		return Autodrome.track(id)
	if not _tracks.has(id):
		_tracks[id] = _city_track(id)
	return _tracks[id]

## a circuit on real streets: the way through the road network, corners rounded so that the kerbs stay clear
static func _city_track(id: String) -> RaceLine:
	var g := GameWorld.instance.gen
	var via: Array = TRACKS[id][3]
	var pts := PackedVector3Array()
	for i in via.size():
		var a := g.nodes[g.nearest_node(via[i])]
		var b := g.nodes[g.nearest_node(via[(i + 1) % via.size()])]
		for p in g.route(a, b):
			if pts.is_empty() or Vector2(pts[pts.size() - 1].x - p.x, pts[pts.size() - 1].z - p.z).length() > 4.0:
				pts.append(p)
	while pts.size() > 2 and Vector2(pts[0].x - pts[pts.size() - 1].x, pts[0].z - pts[pts.size() - 1].z).length() < 4.0:
		pts.remove_at(pts.size() - 1)
	# the start in the middle of the longest straight piece
	var n := pts.size()
	var corners: Array = []
	var sharp := {}
	for i in n:
		var u := Vector2(pts[i].x - pts[(i + n - 1) % n].x, pts[i].z - pts[(i + n - 1) % n].z).normalized()
		var v := Vector2(pts[(i + 1) % n].x - pts[i].x, pts[(i + 1) % n].z - pts[i].z).normalized()
		var turn := acos(clampf(u.dot(v), -1.0, 1.0))
		if turn > 0.6:
			sharp[i] = true
		corners.append([pts[i].x, pts[i].z, 15.0 if turn > 0.6 else 70.0])
	var best := 0
	var bl := -1.0
	for i in n:
		var l := 0.0
		var k := i
		while l < 900.0:
			l += Vector2(pts[k].x - pts[(k + 1) % n].x, pts[k].z - pts[(k + 1) % n].z).length()
			k = (k + 1) % n
			if sharp.has(k):
				break
		# (straight behind the line as well, for the grid)
		var back := 0.0
		k = i
		while back < 120.0 and not sharp.has(k):
			var q := (k + n - 1) % n
			back += Vector2(pts[k].x - pts[q].x, pts[k].z - pts[q].z).length()
			k = q
		if back >= 60.0 and l > bl:
			bl = l
			best = i
	corners = corners.slice(best) + corners.slice(0, best)
	var turns: Array = []
	for i in sharp:
		turns.append(pts[i])
	var l2 := RaceLine.new()
	l2.id = id
	var half := func(p: Vector3) -> float:
		var e: int = g.nearest_road_point(p)[0]
		var w := float(g.edges[e]["width"]) * 0.5 - 1.3 if e >= 0 else 4.0
		for t in turns:
			var d := Vector2((t as Vector3).x - p.x, (t as Vector3).z - p.z).length()
			if d < 26.0:
				w = minf(w, lerpf(3.4, 6.0, clampf((d - 12.0) / 14.0, 0.0, 1.0)))
		return clampf(w, 3.0, 6.5)
	l2.build(RaceLine.fillet(corners, 0.0), half)
	for i in l2.size():
		var y := g.surface_at(l2.c[i].x, l2.c[i].z) + 0.05
		l2.c[i].y = y
		l2.line[i].y = y
	return l2

static func reset() -> void:
	_tracks.clear()
	_idx.clear()

# ------------------------------------------------------------------ cars of the others
## works prototypes of the big teams (built by the same rules as the player's own cars)
const WORKS := [
	["works_1", "Лагуна", "LP-1", "proto", "r_v6", 900, 1.0, "0891b2", "f5f5f4"],
	["works_2", "Север", "X-Прото", "proto", "r_v8", 1050, 0.95, "1d4ed8", "f5f5f4"],
	["works_3", "Торнадо", "GTP", "wedge", "r_v10", 1250, 0.95, "ea580c", "111827"],
	["works_4", "Рапира", "Омега", "hyper", "r_v12", 1500, 1.0, "7c3aed", "e5e7eb"],
	["works_5", "Чёрный Берег", "Молния", "proto", "r_el", 1800, 1.0, "111318", "f0b414"],
]

static func ensure_works() -> void:
	if VehicleCatalog.all().has("works_1"):
		return
	for q in WORKS:
		var d := AutoBrand.new_design(String(q[3]))
		d.merge({"id": q[0], "name": q[2], "engine": q[4], "hp": q[5], "hand": q[6], "acc": 0.9, "drive": "awd" if int(q[5]) > 1300 else "rwd", "tyres": "slick", "brakes": "carbon", "pads": "race", "susp": "race", "box": "race6",
			"seat": "race", "trim": "carbon", "wing": ["gt", "swan", "fin", "big", "swan"][int(String(q[0]).right(1)) - 1], "fbump": "race", "fenders": "gt", "rim": "race", "rimm": "magnesium", "stripe": "diag", "doors": "race",
			"c1": q[7], "c2": q[8], "number": String(q[0]).right(1), "emblem": 0, "script": 0}, true)
		d["setup"] = RaceSetup.preset("dry", d)
		d = AutoBrand.fix(d)
		var s := AutoBrand.spec(d)
		s["brand"] = q[1]
		s["model"] = q[2]
		s["name"] = "%s %s" % [q[1], q[2]]
		s["works"] = true
		VehicleCatalog.put(String(q[0]), s)

## models that suit the class, the strongest last
static func class_models(cls: String) -> Array:
	ensure_works()
	var out: Array = []
	if cls == "x":
		for q in WORKS:
			out.append([index(String(q[0])), q[0]])
	else:
		var top := int(CLASSES[cls][2])
		for id: String in VehicleCatalog.ids():
			var s := VehicleCatalog.spec(id)
			if not can_race(id) or s.has("own") or int(s.get("price", 0)) <= 0 or String(s.get("livery", "")) != "":
				continue
			var ix := index(id)
			if ix <= top and ix > top - 76:
				out.append([ix, id])
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	return out

## the field for a race: rivals with name, team, model, colour, skill; the same people for the same seed
static func field(cls: String, count: int, seed_: int, level := -1, my_index := 0) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var models := class_models(cls)
	if cls == "x" and my_index > 0:
		# no use in racing a prototype twice as strong: those nearest to the player's car
		models.sort_custom(func(a: Array, b: Array) -> bool: return absi(int(a[0]) - my_index) < absi(int(b[0]) - my_index))
		models = models.slice(0, 3)
	var lv: float = LEVELS[clampi(level if level >= 0 else int(st().get("level", 1)), 0, LEVELS.size() - 1)][1]
	var team_model := {}
	for t in TEAMS.size():
		team_model[t] = models[r.randi() % models.size()][1]
	var ids := range(DRIVERS.size())
	# the best are always there, the rest take turns
	var pick: Array = ids.slice(0, mini(4, count))
	var rest: Array = ids.slice(4)
	while pick.size() < count and not rest.is_empty():
		pick.append(rest.pop_at(r.randi() % rest.size()))
	var out: Array = []
	for i in pick:
		var d: Array = DRIVERS[i]
		out.append({"name": d[0], "team": TEAMS[d[1]][0], "color": TEAMS[d[1]][1], "model": team_model[d[1]], "skill": clampf(float(d[2]) + lv + r.randf_range(-0.012, 0.012), 0.72, 1.02), "bold": d[3], "drv": i})
	return out

# ------------------------------------------------------------------ the programme of the day
static func prize_of(cls: String, kind: String, laps: int, tr: String) -> int:
	var km := track(tr).length * laps / 1000.0 if kind != "drag" and tr != "strip" else 6.0
	return int((900.0 + km * 210.0) * float(CLASSES[cls][3]) * {"race": 1.0, "elim": 1.15, "trial": 0.6, "drag": 0.8}.get(kind, 1.0) / 100.0) * 100

static func today() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash("races%d" % Game.day)
	var out: Array = []
	var rows := [["race", "road"], ["race", "sport"], ["trial", ""], ["drag", ""], ["race", "gt"], ["elim", ""], ["race", "hyper"], ["race", "x"]]
	var weather := ["", "", "", "rain", "", "fog", "", "heavy_rain"]
	for k in rows.size():
		var kind: String = rows[k][0]
		var cls: String = rows[k][1] if String(rows[k][1]) != "" else CLASS_ORDER[r.randi() % (5 if kind == "drag" else 4)]
		var tr: String = "strip" if kind == "drag" else TRACK_ORDER[r.randi() % (TRACK_ORDER.size() if kind == "race" else 2)]
		var laps: int = 3 if kind == "trial" else (int(TRACKS[tr][1]) + (r.randi() % 3 if tr in ["gp", "short"] else 0))
		var cnt: int = 7 if kind == "elim" else mini(int(TRACKS[tr][2]) - 1, 7 + r.randi() % 3)
		if kind == "elim":
			laps = 0
		var pz := prize_of(cls, kind, maxi(laps, 5 if kind == "elim" else 1), tr)
		out.append({"id": "d%d_%d" % [Game.day, k], "kind": kind, "cls": cls, "track": tr, "laps": laps, "rivals": cnt if kind in ["race", "elim"] else 0, "weather": weather[r.randi() % weather.size()] if kind != "drag" else "",
			"fee": int(pz * 0.08 / 50.0) * 50, "prize": pz, "seed": Game.day * 100 + k})
	return out

static func title(c: Dictionary) -> String:
	return "%s «%s»" % [KINDS[c["kind"]][0], TRACKS[c["track"]][0]]

static func done_today(id: String) -> int:
	return int((st()["done"] as Dictionary).get(id, 0))

# ------------------------------------------------------------------ records
static func best(tr: String, cls: String) -> float:
	return float((st()["best"] as Dictionary).get(tr + ":" + cls, {}).get("t", 0.0))

## true when the lap is a new best of this class
static func lap_done(tr: String, cls: String, t: float, car: String) -> bool:
	var b := best(tr, cls)
	if b > 0.0 and t >= b:
		return false
	st()["best"][tr + ":" + cls] = {"t": snappedf(t, 0.001), "car": car, "day": Game.day}
	return true

## times for gold, silver, bronze on a track in a class: what the best car of the class is worth there
static func medals(tr: String, cls: String, wet := 0.0, snow := 0.0) -> Array:
	var l := class_models(cls)
	var id := String(l[l.size() - 1][1])
	var k := RaceLine.sheet(VehicleCatalog.spec(id), weather_parts(id, wet, snow), wet, snow)
	var t := track(tr).lap_time(k, RaceLine.share(k))
	t *= real(tr)
	return [t * 1.015, t * 1.10, t * 1.235]

static func time_text(t: float) -> String:
	if t <= 0.0:
		return "—"
	var ms := int(round(t * 1000.0))
	if ms < 60000:
		return "%d,%03d" % [ms / 1000, ms % 1000]
	return "%d:%02d,%03d" % [ms / 60000, (ms / 1000) % 60, ms % 1000]

# ------------------------------------------------------------------ results and money
## after a race: money, points, sponsors. cfg as from today(); place 1…, of how many; returns the lines for the table
static func settle(cfg: Dictionary, place: int, total: int, best_lap: float, clean := true) -> Array:
	var s := st()
	var out: Array = []
	s["starts"] = int(s["starts"]) + 1
	Progress.count("race_start")
	var pay := 0
	if place >= 1 and place <= SHARE.size() and place < maxi(total, 2):
		pay = int(int(cfg.get("prize", 0)) * float(SHARE[place - 1]))
	if place == 1:
		s["wins"] = int(s["wins"]) + 1
		Progress.count("race_win")
		s["done"][String(cfg.get("id", ""))] = 1
	if pay > 0:
		Bank.credit(pay, "Приз: " + title(cfg))
		out.append(["Призовые", pay])
	if place >= 1 and place <= 3:
		s["podiums"] = int(s["podiums"]) + 1
	var fans := maxi(0, (total - place + 1)) * int(ceil(float(CLASSES[cfg["cls"]][3]))) * 3
	s["fans"] = int(s["fans"]) + fans
	Progress.add_xp(20 + maxi(0, total - place) * 9, "drive")
	Progress.train("drive", 0.06)
	if has_team():
		for sp in sponsors():
			var q: Array = SPONSORS[sp["id"]]
			var sum := int(q[2]) + (int(q[3]) if place <= 3 else 0)
			Bank.credit(sum, "Спонсор: " + String(q[0]))
			out.append([String(q[0]), sum])
			sp["left"] = int(sp["left"]) - 1
		(team()["spons"] as Array).assign(sponsors().filter(func(x: Dictionary) -> bool: return int(x["left"]) > 0))
	log_line("%s: %d-е место из %d%s" % [title(cfg), place, total, ", круг " + time_text(best_lap) if best_lap > 0.0 else ""], pay)
	if clean and place == 1:
		AutoBrand.add_rep(0.4)
	return out

## three timed laps: money for the medal, every medal is kept
static func settle_trial(cfg: Dictionary, medal: int, best_lap: float) -> Array:
	var s := st()
	s["starts"] = int(s["starts"]) + 1
	Progress.count("race_start")
	var pay := int(int(cfg.get("prize", 0)) * [0.0, 0.3, 0.55, 1.0][medal])
	var id := String(cfg.get("id", ""))
	if medal > 0:
		var k := "%s:%s" % [cfg["track"], cfg["cls"]]
		s["medals"][k] = maxi(medal, int((s["medals"] as Dictionary).get(k, 0)))
		if id != "" and done_today(id) != 0:
			pay = 0            # (the prize of the day only once)
		if medal == 3:
			s["done"][id] = 1
	Progress.add_xp(15 + medal * 15, "drive")
	Progress.train("drive", 0.05)
	log_line("%s: %s, %s" % [title(cfg), ["без медали", "бронза", "серебро", "золото"][medal], time_text(best_lap)], pay)
	if pay <= 0:
		return []
	Bank.credit(pay, "Приз: " + title(cfg))
	return [["Призовые", pay]]

## what a rival would drive in qualifying
static func quali_time(f: Dictionary, t: RaceLine, wet: float, snow: float, seed_: int) -> float:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s%d" % [f["name"], seed_])
	return lap_guess(t, String(f["model"]), weather_parts(String(f["model"]), wet, snow), wet, snow, float(f["skill"])) * r.randf_range(0.99, 1.02)

## the tyres (or the whole set-up of a racing car) for wet and for snow; {} when the road is dry
static func weather_parts(model: String, wet: float, snow: float) -> Dictionary:
	if wet < 0.3 and snow < 0.2:
		return {}
	var s := VehicleCatalog.spec(model)
	if s.has("eng"):
		return {"setup": RaceSetup.preset("wet" if snow < 0.2 else "snow", s.get("design", {}))}
	return {"tyres": "rain" if snow < 0.2 else "wsport"}

## how much slower a real lap is than the pure sums (measured with race drivers): street corners cost more
static func real(tr: String) -> float:
	return 1.035 if Autodrome.has_track(tr) else 1.10

## a flying lap as a driver really does it
static func lap_guess(t: RaceLine, model: String, up: Dictionary, wet: float, snow: float, skill: float) -> float:
	var k := RaceLine.sheet(VehicleCatalog.spec(model), up, wet, snow)
	return t.lap_time(k, RaceLine.share(k)) * real(t.id) / sqrt(skill)

## seconds from a standstill over so many metres
static func sprint(k: Dictionary, dist: float) -> float:
	var v := 0.5
	var x := 0.0
	var t := 0.0
	while x < dist and t < 90.0:
		v += maxf(RaceLine.push(k, v), 0.02) * 0.05
		x += v * 0.05
		t += 0.05
	return t

## three opponents for the duels: cars about as quick as the player's, each round a better one
static func drag_rivals(cls: String, model: String, up: Dictionary, dist: float, seed_: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_ + 77
	var mine := sprint(RaceLine.sheet(VehicleCatalog.spec(model), up), dist)
	var l: Array = []
	for q in class_models(cls):
		l.append([sprint(RaceLine.sheet(VehicleCatalog.spec(String(q[1]))), dist), q[1]])
	var out: Array = []
	for k in 3:
		var want: float = mine * [1.05, 1.02, 1.0][k]
		l.sort_custom(func(a: Array, b: Array) -> bool: return absf(float(a[0]) - want) < absf(float(b[0]) - want))
		var d: Array = DRIVERS[[r.randi() % 5 + 11, r.randi() % 6 + 5, r.randi() % 5][k]]
		out.append({"name": d[0], "team": TEAMS[d[1]][0], "color": TEAMS[d[1]][1], "model": l[mini(r.randi() % 3, l.size() - 1)][1], "skill": clampf(float(d[2]) + float(LEVELS[int(st()["level"])][1]), 0.75, 1.0), "bold": 0.5, "drv": d[1]})
	return out

static func log_line(text: String, money: int) -> void:
	var l: Array = st()["log"]
	l.push_front({"d": Game.day, "t": text, "m": money})
	while l.size() > 30:
		l.pop_back()

# ------------------------------------------------------------------ championships
static func season() -> Dictionary:
	return st()["champ"]

static func in_season() -> bool:
	return not season().is_empty()

static func can_enter(id: String) -> String:
	var q: Array = SERIES[id]
	if in_season():
		return "Сначала закончите или бросьте «%s»." % SERIES[season()["id"]][0]
	if int(st()["starts"]) < int(q[5]):
		return "Нужен опыт: %d гонок, у вас %d." % [q[5], int(st()["starts"])]
	return ""

static func enter(id: String) -> String:
	var e := can_enter(id)
	if e != "":
		return e
	var q: Array = SERIES[id]
	if not _pay(int(q[3]), "Взнос: " + String(q[0])):
		return "Взнос — $%s." % Life.fmt(int(q[3]))
	var sd := randi() % 100000
	var names: Array = []
	for f in field(String(q[1]), 7, sd):
		names.append({"n": f["name"], "tm": f["team"], "c": f["color"], "m": f["model"], "p": 0, "w": 0, "drv": f["drv"]})
	st()["champ"] = {"id": id, "seed": sd, "round": 0, "me": 0, "mw": 0, "mate": 0, "field": names, "res": []}
	return ""

static func quit_season() -> void:
	st()["champ"] = {}

## the race of the next round as a cfg
static func round_cfg() -> Dictionary:
	var c := season()
	var q: Array = SERIES[c["id"]]
	var i := int(c["round"])
	var r: Array = q[2][i]
	return {"id": "", "kind": "race", "cls": q[1], "track": r[0], "laps": r[1], "rivals": (c["field"] as Array).size(), "weather": r[2], "fee": 0, "prize": int(int(q[4][0]) * 0.08), "seed": int(c["seed"]), "champ": true, "round": i + 1, "of": (q[2] as Array).size()}

static func rivals_of_season(my_index: int) -> Array:
	var c := season()
	var out := field(String(SERIES[c["id"]][1]), (c["field"] as Array).size(), int(c["seed"]), -1, my_index)
	# the same people in the same cars all season
	for f in out:
		for q in c["field"]:
			if String(q["n"]) == String(f["name"]) and VehicleCatalog.all().has(String(q["m"])):
				f["model"] = q["m"]
	return out

## order: names from first to last; "" is the player, "+" his team mate. Returns the final table after the last round
static func round_done(order: Array, fastest: String) -> Dictionary:
	var c := season()
	var pts := {}
	for i in order.size():
		var p: int = POINTS[i] if i < POINTS.size() else 0
		if String(order[i]) == fastest and i < 10:
			p += 1
		pts[order[i]] = p
	c["me"] = int(c["me"]) + int(pts.get("", 0))
	c["mate"] = int(c["mate"]) + int(pts.get("+", 0))
	if not order.is_empty() and String(order[0]) == "":
		c["mw"] = int(c["mw"]) + 1
	for q in c["field"]:
		q["p"] = int(q["p"]) + int(pts.get(q["n"], 0))
		if not order.is_empty() and String(order[0]) == String(q["n"]):
			q["w"] = int(q["w"]) + 1
	(c["res"] as Array).append(order.find("") + 1)
	c["round"] = int(c["round"]) + 1
	var s: Array = SERIES[c["id"]]
	if int(c["round"]) < (s[2] as Array).size():
		return {}
	var tab := table()
	var place := 1
	for i in tab.size():
		if bool(tab[i]["me"]):
			place = i + 1
	var pay := int(s[4][place - 1]) if place <= 3 else 0
	if pay > 0:
		Bank.credit(pay, "%s: %d-е место" % [s[0], place])
	var cups: Dictionary = st()["cups"]
	if place <= 3:
		cups[c["id"]] = mini(place, int(cups.get(c["id"], 9)))
	if place == 1:
		Progress.count("champ_win")
		st()["fans"] = int(st()["fans"]) + 200 * int(ceil(float(CLASSES[s[1]][3])))
	var teams := team_table()
	var team_pay := 0
	if has_team() and not teams.is_empty() and bool(teams[0]["me"]):
		team_pay = int(int(s[4][0]) * 0.5)
		Bank.credit(team_pay, "Командный зачёт: " + String(s[0]))
	log_line("%s: итог сезона — %d-е место" % [s[0], place], pay + team_pay)
	var out := {"place": place, "pay": pay, "team_pay": team_pay, "name": s[0], "table": tab}
	st()["champ"] = {}
	return out

static func table() -> Array:
	var c := season()
	if c.is_empty():
		return []
	var out: Array = [{"name": "Вы", "team": team_name(), "p": int(c["me"]), "w": int(c["mw"]), "me": true}]
	var mate := lineup_mate(String(SERIES[c["id"]][1])) if has_team() else {}
	if has_team() and (int(c["mate"]) > 0 or not mate.is_empty()):
		out.append({"name": String(mate.get("name", "Второй пилот")), "team": team_name(), "p": int(c["mate"]), "w": 0, "me": false})
	for q in c["field"]:
		out.append({"name": q["n"], "team": q["tm"], "p": int(q["p"]), "w": int(q["w"]), "me": false})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["p"]) > int(b["p"]) if int(a["p"]) != int(b["p"]) else int(a["w"]) > int(b["w"]))
	return out

static func team_table() -> Array:
	var sum := {}
	for t in table():
		sum[t["team"]] = int(sum.get(t["team"], 0)) + int(t["p"])
	var out: Array = []
	for k in sum:
		out.append({"name": k, "p": sum[k], "me": k == team_name()})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["p"]) > int(b["p"]))
	return out

# ------------------------------------------------------------------ the player's own team
static func team() -> Dictionary:
	return st()["team"]

static func has_team() -> bool:
	return String(team().get("name", "")) != ""

static func team_name() -> String:
	return String(team()["name"]) if has_team() else "Частный участник"

static func team_color() -> Color:
	return Color(String(team().get("color", "ffb020")))

static func found_team(nm: String, color: String) -> String:
	nm = nm.strip_edges()
	if has_team():
		team()["name"] = nm if nm.length() >= 2 else team()["name"]
		team()["color"] = color
		return ""
	if nm.length() < 2 or nm.length() > 22:
		return "Название — от 2 до 22 букв."
	for t in TEAMS:
		if String(t[0]).to_lower() == nm.to_lower():
			return "Такая команда уже есть."
	if not _pay(TEAM_FEE, "Гоночная команда"):
		return "Регистрация команды стоит $%s." % Life.fmt(TEAM_FEE)
	st()["team"] = {"name": nm, "color": color, "drivers": [], "cars": [], "mech": 0, "eng": 0, "spons": [], "away": [], "unpaid": 0}
	return ""

static func drivers() -> Array:
	return team().get("drivers", [])

static func hire(k: int) -> String:
	var a: Array = AGENTS[k]
	if not has_team():
		return "Сначала зарегистрируйте команду."
	if drivers().size() >= 2:
		return "В команде уже два пилота."
	for d in drivers():
		if String(d["name"]) == String(a[0]):
			return "Этот пилот уже у вас."
	if not _pay(int(a[3]), "Контракт: " + String(a[0])):
		return "Подписание стоит $%s." % Life.fmt(int(a[3]))
	drivers().append({"name": a[0], "skill": a[1], "wage": a[2]})
	return ""

static func fire(nm: String) -> void:
	(team()["drivers"] as Array).assign(drivers().filter(func(d: Dictionary) -> bool: return String(d["name"]) != nm))

## mechanics and the engineer: 0…3; cost of the next step
static func staff_price(role: String) -> int:
	return ([15000, 45000, 120000] if role == "mech" else [25000, 80000, 220000])[int(team()[role])] if int(team().get(role, 0)) < 3 else 0

static func staff_up(role: String) -> String:
	if not has_team():
		return "Сначала зарегистрируйте команду."
	var pr := staff_price(role)
	if pr == 0:
		return "Лучше уже некуда."
	if not _pay(pr, "Команда: " + ("механики" if role == "mech" else "инженер")):
		return "Нужно $%s." % Life.fmt(pr)
	team()[role] = int(team()[role]) + 1
	return ""

static func wages() -> int:
	if not has_team():
		return 0
	var w := int(team()["mech"]) * 220 + int(team()["eng"]) * 340
	for d in drivers():
		w += int(d["wage"])
	return w

static func sponsors() -> Array:
	return team().get("spons", [])

static func sponsor_state(id: String) -> String:
	for s in sponsors():
		if String(s["id"]) == id:
			return "on"
	return "open" if int(st()["podiums"]) >= int(SPONSORS[id][1]) else "locked"

static func sign_sponsor(id: String) -> String:
	if not has_team():
		return "Спонсоры говорят только с командами."
	if sponsor_state(id) != "open":
		return "Нужно %d подиумов, у вас %d." % [SPONSORS[id][1], int(st()["podiums"])]
	if sponsors().size() >= 3:
		return "На машине место для трёх спонсоров."
	sponsors().append({"id": id, "left": 10})
	return ""

## cars in the team's boxes: ids of owned vehicles
static func team_cars() -> Array:
	var out: Array = []
	for id in team().get("cars", []):
		if not Game.get_owned_vehicle(int(id)).is_empty():
			out.append(int(id))
	return out

static func set_car(id: int, on: bool) -> String:
	var l: Array = team_cars()
	if on and not id in l:
		if l.size() >= 4:
			return "В боксах команды четыре места."
		l.append(id)
	elif not on:
		l.erase(id)
	team()["cars"] = l
	return ""

## the team mate for a race: {name, skill, rec} or {}
static func lineup_mate(cls: String, not_car := -1) -> Dictionary:
	if not has_team() or drivers().is_empty():
		return {}
	var d: Dictionary = drivers()[0]
	for id in team_cars():
		var rec := Game.get_owned_vehicle(id)
		if id != not_car and fits(cls, index(String(rec["model"]), rec.get("upgrades", {}))):
			return {"name": d["name"], "skill": d["skill"], "rec": rec}
	return {}

# ------------------------------------------------------------------ the engineer
## looks for the set-up with which this car is fastest on this track; the better he is, the finer he works
static func tune(spec: Dictionary, upgrades: Dictionary, tr: String, wet: float, snow: float, level: int) -> Dictionary:
	var t := track(tr)
	var tyres: Array = ["slick", "semi", "sport", "allsport"]
	if wet > 0.3:
		tyres = ["rain", "inter", "allsport", "road"]
	if snow > 0.2:
		tyres = ["snow", "wsport", "winter", "allsport"]
	var best_s := RaceSetup.of(spec, upgrades).duplicate()
	var bt := t.lap_time(RaceLine.sheet(spec, _with(upgrades, best_s), wet, snow))
	var base := RaceSetup.preset("wet" if wet > 0.3 else ("snow" if snow > 0.2 else "dry"), spec.get("design", {}))
	for ty in tyres:
		if not Tyres.has(ty):
			continue
		for from in [best_s, base]:
			var q: Dictionary = (from as Dictionary).duplicate()
			q["tyre"] = ty
			q["press"] = float(Tyres.DATA[ty]["press"])
			var x := t.lap_time(RaceLine.sheet(spec, _with(upgrades, q), wet, snow))
			if x < bt:
				bt = x
				best_s = q
	var keys := ["wing", "split", "final", "boost", "width", "height", "camber", "bpow", "press", "revs", "spread", "torque", "arbf", "arbr", "cool"]
	for pass_ in clampi(level, 1, 3):
		for k in RaceSetup.KEYS:
			if not String(k[0]) in keys:
				continue
			var span: float = (float(k[4]) - float(k[3])) * [0.34, 0.16, 0.07][pass_]
			for sd: float in [-1.0, 1.0]:
				for n in 3:
					var q2 := best_s.duplicate()
					q2[k[0]] = clampf(float(best_s[k[0]]) + sd * span, float(k[3]), float(k[4]))
					var y := t.lap_time(RaceLine.sheet(spec, _with(upgrades, q2), wet, snow))
					if y >= bt - 0.001:
						break
					bt = y
					best_s = q2
	best_s["name"] = "Инженер: " + String(TRACKS[tr][0])
	return {"setup": best_s, "time": bt}

static func _with(u: Dictionary, s: Dictionary) -> Dictionary:
	var c := u.duplicate()
	c["setup"] = s
	c["tyres"] = s["tyre"]
	return c

# ------------------------------------------------------------------ the team races without its owner
## sends a hired driver with a team car; the result comes some hours later
static func send(cfg: Dictionary, drv: String, car: int) -> String:
	if not has_team():
		return "Сначала зарегистрируйте команду."
	var rec := Game.get_owned_vehicle(car)
	if rec.is_empty() or not car in team_cars():
		return "Выберите машину из боксов команды."
	var d := {}
	for x in drivers():
		if String(x["name"]) == drv:
			d = x
	if d.is_empty():
		return "Нет такого пилота."
	for a in team()["away"]:
		if String(a["drv"]) == drv or int(a["car"]) == car:
			return "Пилот или машина уже на гонке."
	if not fits(String(cfg["cls"]), index(String(rec["model"]), rec.get("upgrades", {}))):
		return "Машина слишком быстрая для этого класса."
	if done_today(String(cfg["id"])) != 0:
		return "Эта гонка уже прошла."
	if not _pay(int(cfg["fee"]), "Взнос: " + title(cfg)):
		return "Взнос — $%s." % Life.fmt(int(cfg["fee"]))
	st()["done"][String(cfg["id"])] = 2
	var c := cfg.duplicate()
	(team()["away"] as Array).append({"drv": drv, "car": car, "cfg": c, "at": Game.day * 24.0 + Game.time_hours + 3.0})
	return ""

## who would win: every car's pace on this track, the drivers' skill and a little luck
static func simulate(cfg: Dictionary, skill: float, rec: Dictionary, r: RandomNumberGenerator) -> Array:
	var tr := track(String(cfg["track"]))
	var wet := 0.8 if String(cfg.get("weather", "")) in ["rain", "heavy_rain", "storm"] else 0.0
	var snow := 0.7 if String(cfg.get("weather", "")) in ["snow", "blizzard"] else 0.0
	var ix := index(String(rec["model"]), rec.get("upgrades", {}))
	var times: Array = [[lap_guess(tr, String(rec["model"]), rec.get("upgrades", {}), wet, snow, skill) * r.randf_range(0.985, 1.045), ""]]
	for f in field(String(cfg["cls"]), maxi(int(cfg["rivals"]), 7), int(cfg["seed"]), -1, ix):
		times.append([lap_guess(tr, String(f["model"]), weather_parts(String(f["model"]), wet, snow), wet, snow, float(f["skill"])) * r.randf_range(0.985, 1.045), f["name"]])
	times.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return times

## called now and then: teams that have come back
static func back_home() -> void:
	if not has_team():
		return
	var now := Game.day * 24.0 + Game.time_hours
	var l: Array = team()["away"]
	for i in range(l.size() - 1, -1, -1):
		var a: Dictionary = l[i]
		if now < float(a["at"]):
			continue
		l.remove_at(i)
		var rec := Game.get_owned_vehicle(int(a["car"]))
		if rec.is_empty():
			continue
		var skill := 0.86
		for d in drivers():
			if String(d["name"]) == String(a["drv"]):
				skill = float(d["skill"])
				d["skill"] = minf(skill + 0.002, 0.995)
		var r := RandomNumberGenerator.new()
		r.randomize()
		var t := simulate(a["cfg"], skill, rec, r)
		var place := 1
		for k in t.size():
			if String(t[k][1]) == "":
				place = k + 1
		settle(a["cfg"], place, t.size(), float(t[place - 1][0]), false)
		rec["km"] = float(rec.get("km", 0.0)) + 40.0
		PhoneData.note("race", "%s: %s — %d-е место из %d." % [a["drv"], title(a["cfg"]), place, t.size()])

## wages, once a day
static func daily() -> void:
	var s := st()
	var keep := {}
	for k: String in s["done"]:
		if k.begins_with("d%d_" % Game.day):
			keep[k] = s["done"][k]
	s["done"] = keep
	var w := wages()
	if w <= 0:
		return
	if _pay(w, "Зарплаты гоночной команды"):
		team()["unpaid"] = 0
		return
	team()["unpaid"] = int(team().get("unpaid", 0)) + 1
	PhoneData.note("race", "Нечем заплатить гоночной команде ($%s)." % Life.fmt(w))
	if int(team()["unpaid"]) >= 3:
		(team()["drivers"] as Array).clear()
		team()["mech"] = maxi(int(team()["mech"]) - 1, 0)
		team()["eng"] = maxi(int(team()["eng"]) - 1, 0)
		team()["unpaid"] = 0
		PhoneData.note("race", "Три дня без зарплаты: пилоты и часть команды ушли.")

# ------------------------------------------------------------------ the test ground's book
static func add_test(rec: Dictionary) -> void:
	var l: Array = st()["tests"]
	# the same car with the same set-up: newer figures replace the old ones
	for q in l:
		if String(q["car"]) == String(rec["car"]) and String(q["su"]) == String(rec["su"]) and int(q["h"]) == int(rec["h"]):
			(q["v"] as Dictionary).merge(rec["v"], true)
			q["day"] = Game.day
			l.erase(q)
			l.push_front(q)
			return
	l.push_front(rec)
	while l.size() > 24:
		l.pop_back()
