class_name Works
extends RefCounted
## What the makers among the enterprises make: the film studio its films, the technology company its products, the fashion
## house its collections, the research centre its discoveries. A project costs money and days; how good it gets depends on the
## budget, the people, the parts of the building and a little luck. What is sold earns more and more slowly every day;
## what is discovered stays for ever and helps everything else the player owns.

const MAKERS := ["film", "tech", "fashion", "lab"]
## name, money, days, takings of the first day at an ordinary quality, part of the building that is needed
const TYPES := {
	"film": {
		"comedy": ["Комедия", 180000, 2.0, 74000.0, ""], "drama": ["Драма", 150000, 2.2, 66000.0, ""], "action": ["Боевик", 320000, 3.0, 136000.0, "city"],
		"scifi": ["Фантастика", 420000, 3.5, 182000.0, "fx"], "horror": ["Ужасы", 140000, 1.6, 62000.0, ""], "kids": ["Мультфильм", 260000, 3.2, 112000.0, "post"], "hist": ["Исторический фильм", 300000, 3.0, 126000.0, "costume"]},
	"tech": {
		"app": ["Приложение", 90000, 1.2, 38000.0, ""], "game": ["Видеоигра", 240000, 2.6, 106000.0, "game"], "phone": ["Смартфон", 460000, 3.2, 196000.0, "phones"],
		"cloud": ["Облачный сервис", 280000, 2.4, 118000.0, "dc"], "robot": ["Домашний робот", 380000, 3.0, 162000.0, "robot"], "os": ["Операционная система", 340000, 3.4, 148000.0, "soft"]},
	"fashion": {
		"street": ["Уличная коллекция", 70000, 1.0, 31000.0, ""], "classic": ["Классическая коллекция", 110000, 1.4, 47000.0, ""], "sport": ["Спортивная коллекция", 90000, 1.2, 39000.0, ""],
		"evening": ["Вечерняя коллекция", 190000, 1.8, 84000.0, "atelier"], "shoes": ["Коллекция обуви", 120000, 1.3, 52000.0, "shoes"], "jewel": ["Коллекция украшений", 260000, 2.0, 114000.0, "jewel"]},
}
const BUDGETS := [["Скромный", 0.5, -12.0], ["Обычный", 1.0, 0.0], ["Большой", 2.2, 10.0], ["Рекордный", 5.0, 18.0]]
## part of the building -> what it adds to the quality
const HELP := {"film": {"city": 4.0, "fx": 6.0, "post": 6.0, "costume": 4.0, "stage": 2.0}, "tech": {"soft": 3.0, "dc": 4.0, "game": 2.0, "phones": 2.0, "robot": 3.0}, "fashion": {"atelier": 8.0, "shoes": 2.0, "jewel": 3.0, "online": 2.0}, "lab": {}}
const NAMES := {
	"film": [["Последний", "Тихий", "Красный", "Потерянный", "Двойной", "Ночной", "Золотой", "Безумный"], ["рейс", "берег", "свидетель", "патруль", "город", "ветер", "шанс", "отпуск"]],
	"tech": [["Нео", "Аква", "Сигма", "Люмо", "Вокс", "Кибер", "Терра", "Айро"], ["Линк", "Бокс", "Волна", "Старт", "Мастер", "Поток", "Глаз", "Про"]],
	"fashion": [["Летний", "Ночной", "Морской", "Северный", "Свободный", "Яркий", "Лунный", "Городской"], ["бриз", "неон", "шёлк", "ритм", "сад", "мрамор", "закат", "прилив"]]}
const LOOKS := [["1c1c20", "d4af37", "7a1f2b"], ["2ec4b6", "fdfffc", "ff9f1c"], ["264653", "e9c46a", "e76f51"], ["f72585", "3a0ca3", "4cc9f0"], ["f1faee", "457b9d", "1d3557"], ["606c38", "fefae0", "bc6c25"], ["ff006e", "111111", "fb5607"], ["cdb4db", "a2d2ff", "ffc8dd"]]
const FADE := 0.82
const CROWD := 0.15          # so much less for every work the same house has brought out in the last four days
## name, laboratory, money, days, what it changes, what it is, what has to be known before
const TREE := {
	"engine1": ["Облегчённые поршни", "engine", 120000, 1.5, {"power": 0.03}, "Моторы машин вашей марки мощнее на 3 %", ""],
	"engine2": ["Умный турбонаддув", "engine", 300000, 2.5, {"power": 0.05}, "Моторы машин вашей марки мощнее ещё на 5 %", "engine1"],
	"engine3": ["Керамический блок", "engine", 800000, 4.0, {"power": 0.07}, "Моторы машин вашей марки мощнее ещё на 7 %", "engine2"],
	"aero1": ["Активное антикрыло", "aero", 180000, 1.8, {"grip": 0.02}, "Сцепление машин вашей марки +2 %", ""],
	"aero2": ["Гладкое днище", "aero", 350000, 2.6, {"top": 0.03}, "Максимальная скорость машин вашей марки +3 %", "aero1"],
	"aero3": ["Живой кузов", "aero", 900000, 4.2, {"top": 0.04, "grip": 0.02}, "Скорость ещё +4 %, сцепление +2 %", "aero2"],
	"tyre1": ["Мягкая смесь", "tyre", 110000, 1.4, {"grip": 0.02}, "Сцепление машин вашей марки +2 %", ""],
	"tyre2": ["Шина без воздуха", "tyre", 280000, 2.4, {"grip": 0.03, "fix": 0.15}, "Сцепление ещё +3 %, мастерским дешевле ремонт", "tyre1"],
	"battery1": ["Быстрая батарея", "battery", 200000, 2.0, {"energy": 0.12}, "Ваши электростанции дают на 12 % больше", ""],
	"battery2": ["Твёрдая батарея", "battery", 520000, 3.4, {"energy": 0.18}, "Ваши электростанции дают ещё на 18 % больше", "battery1"],
	"mat1": ["Вторая жизнь стали", "mat", 160000, 1.8, {"mats": 0.06}, "Заводу нужно на 6 % меньше материалов", ""],
	"mat2": ["Дешёвое углеволокно", "mat", 420000, 3.0, {"mats": 0.08, "upkeep": 0.05}, "Материалов ещё на 8 % меньше, содержание зданий −5 %", "mat1"],
	"robot1": ["Робот-сварщик", "robot", 240000, 2.2, {"pace": 0.08}, "Линии ваших заводов быстрее на 8 %", ""],
	"robot2": ["Завод без света", "robot", 650000, 3.6, {"pace": 0.14}, "Линии ваших заводов быстрее ещё на 14 %", "robot1"],
	"robot3": ["Робот-помощник", "robot", 480000, 3.0, {"service": 0.05, "upkeep": 0.07}, "Во всех предприятиях работают лучше, содержание −7 %", "robot1"],
	"sat": ["Спутник связи", "all", 2500000, 6.0, {"want": 0.06, "tv": 0.2}, "Гостей во всех предприятиях +6 %, телевидение видят на 20 % больше людей", ""],
}

# ------------------------------------------------------------------ the records
static func st(b: Dictionary) -> Dictionary:
	if not b.has("works"):
		b["works"] = {"now": [], "done": [], "n": 0}
	return b["works"]

static func techs() -> Dictionary:
	var f := Firm.st()
	if not f.has("tech"):
		f["tech"] = {}
	return f["tech"]

static func known(t: String) -> bool:
	return techs().has(t)

## everything the discoveries give to one thing: 0.08 is eight per cent
static func boost(key: String) -> float:
	var s := 0.0
	var t: Dictionary = Game.life["firm"].get("tech", {})
	for k: String in t:
		if TREE.has(k):
			s += float((TREE[k][4] as Dictionary).get(key, 0.0))
	return s + Robo.help(key)

static func is_maker(b: Dictionary) -> bool:
	return String(b.get("kind", "")) in MAKERS

## how many projects at the same time
static func places(b: Dictionary) -> int:
	match String(b["kind"]):
		"film": return 1 + Firm.part(b, "stage")
		"tech": return 1 + Firm.part(b, "soft")
		"fashion": return 1 + Firm.part(b, "atelier")
	return 1 + int(labs(b) >= 3) + int(labs(b) >= 6)

static func labs(b: Dictionary) -> int:
	var c := 0
	for p: String in Firm.PARTS["lab"]:
		c += mini(Firm.part(b, p), 1)
	return c

## the taste of the city: every trade has its favourites, they change every nine days
static func trend(kind: String, type: String) -> float:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s%s%d" % [kind, type, Game.day / 9])
	return r.randf_range(0.75, 1.3)

static func suggest(kind: String) -> String:
	var l: Array = NAMES[kind]
	return "%s %s" % [Lang.t(String((l[0] as Array).pick_random())), Lang.t(String((l[1] as Array).pick_random()))]

## the quality that is to be expected (the luck comes on top: 12 points up or down)
static func expect(b: Dictionary, budget: int) -> float:
	var q := 44.0 + float(BUDGETS[budget][2]) + 26.0 * (Firm.service(b) - 0.85) + float(b["rep"]) * 0.12
	for p: String in HELP[b["kind"]]:
		q += float(HELP[b["kind"]][p]) * mini(Firm.part(b, p), 2)
	if Firm.has_part("uni", {"film": "econ", "tech": "it", "fashion": "econ"}.get(b["kind"], "eng")):
		q += 5.0
	return clampf(q, 8.0, 96.0)

static func price(b: Dictionary, type: String, budget: int) -> int:
	return int(int(TYPES[b["kind"]][type][1]) * float(BUDGETS[budget][1]))

static func days(b: Dictionary, base: float) -> float:
	var f := clampf(Firm.service(b), 0.4, 1.15)
	if String(b["kind"]) == "lab":
		f *= 1.0 + 0.06 * labs(b) + (0.25 if Firm.has_part("uni", "eng") else 0.0)
	elif String(b["kind"]) == "film":
		f *= 1.15 if Firm.part(b, "post") > 0 else 1.0
	return base / maxf(f, 0.3)

static func why_not(b: Dictionary, type: String) -> String:
	if (st(b)["now"] as Array).size() >= places(b):
		return "Все заняты: дождитесь конца работы или стройте ещё."
	var need := String(TYPES[b["kind"]][type][4])
	if need != "" and Firm.part(b, need) == 0:
		return "Нужно построить: %s." % Firm.PARTS[b["kind"]][need][0]
	return ""

static func start(id: String, type: String, budget: int, name: String) -> String:
	var b := Firm.rec(id)
	var e := why_not(b, type)
	if e != "":
		return e
	name = name.strip_edges().left(24)
	if name.length() < 2:
		return "Слишком короткое название."
	var c := price(b, type, budget)
	if not Game.spend(c, "%s: %s" % [b["name"], name]):
		return "Не хватает денег: нужно $%s." % Life.fmt(c)
	var s := st(b)
	s["n"] = int(s["n"]) + 1
	var d := days(b, float(TYPES[b["kind"]][type][2]))
	(s["now"] as Array).append({"n": s["n"], "name": name, "type": type, "budget": budget, "q": expect(b, budget), "days": d, "left": d, "cost": c,
		"look": LOOKS[(int(s["n"]) + hash(id)) % LOOKS.size()]})
	return ""

# ------------------------------------------------------------------ discoveries
static func can_study(b: Dictionary, t: String) -> String:
	var r: Array = TREE[t]
	if known(t):
		return "Это уже открыто."
	if (st(b)["now"] as Array).any(func(w: Dictionary) -> bool: return w["type"] == t):
		return "Над этим уже работают."
	if String(r[6]) != "" and not known(String(r[6])):
		return "Сначала нужно открыть: %s." % TREE[r[6]][0]
	if String(r[1]) == "all":
		if labs(b) < 6:
			return "Нужны все шесть лабораторий."
	elif Firm.part(b, String(r[1])) == 0:
		return "Нужно построить: %s." % Firm.PARTS["lab"][r[1]][0]
	if (st(b)["now"] as Array).size() >= places(b):
		return "Все учёные заняты."
	return ""

static func study(id: String, t: String) -> String:
	var b := Firm.rec(id)
	var e := can_study(b, t)
	if e != "":
		return e
	var r: Array = TREE[t]
	if not Game.spend(int(r[2]), "%s: %s" % [b["name"], r[0]]):
		return "Не хватает денег: нужно $%s." % Life.fmt(int(r[2]))
	var d := days(b, float(r[3]))
	var s := st(b)
	s["n"] = int(s["n"]) + 1
	(s["now"] as Array).append({"n": s["n"], "name": r[0], "type": t, "budget": 1, "q": 0.0, "days": d, "left": d, "cost": int(r[2]), "look": LOOKS[0]})
	return ""

# ------------------------------------------------------------------ time
static func tick(id: String, b: Dictionary, h: float) -> void:
	if not is_maker(b) or not b.has("works"):
		return
	for w: Dictionary in (st(b)["now"] as Array).duplicate():
		w["left"] = float(w["left"]) - h / 24.0
		if float(w["left"]) <= 0.0:
			(st(b)["now"] as Array).erase(w)
			finish(id, b, w)

static func finish(id: String, b: Dictionary, w: Dictionary) -> void:
	var kind := String(b["kind"])
	if kind == "lab":
		techs()[w["type"]] = Game.day
		AutoBrand.register_all()
		b["rep"] = minf(100.0, float(b["rep"]) + 5.0)
		(st(b)["done"] as Array).push_front({"name": w["name"], "type": w["type"], "day": Game.day, "q": 100, "sum": 0, "first": 0.0})
		PhoneData.message("biz", "«%s»: открытие! %s. %s." % [b["name"], w["name"], TREE[w["type"]][5]], true)
		news("Учёные «%s» совершили открытие: %s" % [b["name"], w["name"]])
	else:
		var q := clampf(float(w["q"]) + randf_range(-12.0, 12.0) + float(w.get("extra", 0.0)), 3.0, 100.0)
		var t: Array = TYPES[kind][w["type"]]
		var first := first_day(b, String(w["type"]), int(w["budget"]), q)
		(st(b)["done"] as Array).push_front({"name": w["name"], "type": w["type"], "day": Game.day, "q": roundi(q), "sum": 0, "first": first, "cost": w["cost"], "look": w["look"]})
		if (st(b)["done"] as Array).size() > 12:
			(st(b)["done"] as Array).resize(12)
		b["rep"] = clampf(float(b["rep"]) + (q - 55.0) * 0.2, 5.0, 100.0)
		var say := "шедевр!" if q >= 85.0 else ("все хвалят" if q >= 65.0 else ("неплохо" if q >= 45.0 else "критики ругают"))
		PhoneData.message("biz", "«%s»: вышло «%s» (%s). Оценка %d из 100, %s." % [b["name"], w["name"], String(t[0]).to_lower(), roundi(q), say], true)
		news({"film": "Премьера: «%s»", "tech": "Новинка в магазинах: «%s»", "fashion": "Новая коллекция: «%s»"}[kind] % w["name"])
		if kind == "fashion" and q >= 45.0:
			Firm.st()["trend"] = {"colors": w["look"], "until": Game.day + 14, "k": clampf(q / 250.0, 0.1, 0.35)}
	Progress.count("works")
	Progress.add_xp(150, "biz")
	Land.changed(id)

## the takings of the first day
static func first_day(b: Dictionary, type: String, budget: int, q: float) -> float:
	var kind := String(b["kind"])
	var f := 0.62 * float(TYPES[kind][type][3]) * pow(float(BUDGETS[budget][1]), 0.92) * pow(q / 58.0, 1.4) * trend(kind, type) * (1.0 + 0.004 * (float(b["rep"]) - 50.0))
	if kind == "film" and Firm.part(b, "premiere") > 0:
		f *= 1.12
	if Firm.has_kind("tv"):
		f *= 1.08              # (the player's own channel talks about it)
	return f / (1.0 + CROWD * fresh(b))

## how many works came out in the last four days: people cannot see everything at once
static func fresh(b: Dictionary) -> int:
	return ((b.get("works", {}) as Dictionary).get("done", []) as Array).filter(func(d: Dictionary) -> bool: return Game.day - int(d["day"]) < 4).size()

## money a day from everything that is on sale now
static func income(b: Dictionary) -> float:
	if not b.has("works"):
		return 0.0
	var t := 0.0
	for d: Dictionary in b["works"]["done"]:
		t += day_of(d)
	return t

static func day_of(d: Dictionary) -> float:
	var a := Game.day - int(d["day"])
	return float(d["first"]) * pow(FADE, a) if a < 25 else 0.0

static func daily(b: Dictionary) -> void:
	if b.has("works"):
		for d: Dictionary in b["works"]["done"]:
			d["sum"] = int(d["sum"]) + int(day_of(d) / FADE)

# ------------------------------------------------------------------ what others see of it
static func colors(b: Dictionary) -> Array:
	for d: Dictionary in (b.get("works", {}) as Dictionary).get("done", []):
		if d.has("look"):
			return d["look"]
	return LOOKS[1]

static func best_titles(b: Dictionary) -> Array:
	var l: Array = ((b.get("works", {}) as Dictionary).get("done", []) as Array).duplicate()
	l.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return int(a["q"]) > int(c["q"]))
	return l.map(func(d: Dictionary) -> String: return String(d["name"]))

static func board_line(id: String) -> String:
	var b := Firm.rec(id)
	if not is_maker(b):
		return ""
	var s := st(b)
	if not (s["now"] as Array).is_empty():
		var w: Dictionary = s["now"][0]
		return "«%s»: готово на %d %%" % [w["name"], int(100.0 * (1.0 - float(w["left"]) / maxf(float(w["days"]), 0.01)))]
	if not (s["done"] as Array).is_empty():
		return "Вышло: «%s»" % s["done"][0]["name"] if String(b["kind"]) != "lab" else "Открыто: %s" % s["done"][0]["name"]
	return "Ждём новых идей"

static func news(t: String) -> void:
	var l: Array = Firm.st()["log"]
	l.push_front(t)
	if l.size() > 12:
		l.resize(12)

# ------------------------------------------------------------------ the player himself
const SCENES := [["Погоня под дождём: герой выскакивает из машины. Что делать?", ["Бежать и оглядываться", "Поправить причёску", "Позвонить маме"], 0, "wave"],
	["Сцена прощания на вокзале. Как сыграть?", ["Громко рассмеяться", "Молча помахать рукой", "Станцевать"], 1, "wave"], ["Комедия: герой поскользнулся на торте. Что дальше?", ["Уйти со сцены", "Плакать всерьёз", "Встать и поклониться"], 2, "dance"],
	["Главный злодей требует сдаться. Ваш ответ?", ["Поднять руки и подмигнуть", "Уснуть", "Спросить дорогу"], 0, "hands_up"], ["Финал: праздник во всём городе!", ["Стоять столбом", "Танцевать со всеми", "Искать ключи"], 1, "dance"],
	["Герой впервые видит море. Как показать?", ["Замереть и долго смотреть", "Проверить почту", "Почесать нос"], 0, "talk"]]

static func play_a_part(id: String) -> void:
	var w := GameWorld.instance
	var b := Firm.rec(id)
	if b.is_empty():
		return
	if int(b.get("part_day", -1)) == Game.day:
		w.hud.notify("Режиссёр: «На сегодня вы сняты. Приходите завтра!»", 3.0)
		return
	var sc: Array = SCENES[(Game.day + hash(id)) % SCENES.size()]
	var items := []
	for k in 3:
		items.append({"text": sc[1][k], "act": func() -> void:
			w.hud.close_menu()
			b["part_day"] = Game.day
			var good := k == int(sc[2])
			w.player.play_emote(String(sc[3]) if good else "idle", 3.0)
			var fee := 1500 if good else 400
			Game.add_money(fee, "Роль в кино")
			Progress.count("roles")
			for q: Dictionary in st(b)["now"]:
				q["extra"] = float(q.get("extra", 0.0)) + (3.0 if good else -1.0)
			if good:
				Progress.add_rep(1)
			w.hud.notify("Режиссёр: «Снято! Гениально!» Гонорар $%d" % fee if good else "Режиссёр: «Ну… вырежем». Гонорар $%d" % fee, 4.0)})
	w.hud.open_menu(String(sc[0]), items)

static func wear(id: String) -> void:
	var w := GameWorld.instance
	var b := Firm.rec(id)
	var list: Array = ((b.get("works", {}) as Dictionary).get("done", []) as Array).filter(func(d: Dictionary) -> bool: return d.has("look"))
	if list.is_empty():
		list = [{"name": "Первая линия", "look": LOOKS[1]}]
	var items := []
	var was := Game.outfit.duplicate()
	for d: Dictionary in list.slice(0, 6):
		var c: Array = d["look"]
		items.append({"text": "Надеть: «%s»" % d["name"], "color": Color(String(c[0])), "hover": func() -> void:
			_dress(c)
			w.player.apply_look(), "act": func() -> void:
			_dress(c)
			w.player.apply_look()
			was.merge(Game.outfit, true)
			w.hud.close_menu()
			Audio.play("cash", -6.0)
			w.hud.notify("Вам очень идёт!", 2.5)})
	w.hud.open_menu("Коллекции «%s»" % b["name"], items, func() -> void:
		Game.outfit = was
		w.player.apply_look())

static func _dress(c: Array) -> void:
	Game.outfit["shirt_color"] = c[0]
	Game.outfit["pants_color"] = c[1]
	Game.outfit["shoes_color"] = c[2]
