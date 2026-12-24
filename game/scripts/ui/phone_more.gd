class_name PhoneMore
extends RefCounted
## Pages of the app «Империя» for the enterprises that do more than receive guests: projects of the film studio, the
## technology company and the fashion house, discoveries, the programme of the television, courses of the university,
## the car auctions.

const DARK := PhoneApps.DARK
const GREEN := PhoneApps.GREEN
const RED := PhoneApps.RED
const GREY := Color(0.7, 0.74, 0.82)
const GOLD := Color(0.95, 0.75, 0.3)
const WARN := Color(1.0, 0.7, 0.4)
## name, faculty, skill, dollars, what one learns
const COURSES := [["Экстремальное вождение", "eng", "drive", 1800], ["Устройство машин", "eng", "craft", 1600], ["Первая помощь", "med", "med", 1500], ["Анатомия спорта", "med", "strength", 1400],
	["Переговоры и продажи", "econ", "trade", 1700], ["Лётная школа", "air", "pilot", 3200], ["Бег и дыхание", "sport", "stamina", 900], ["Точность и внимание", "it", "shoot", 1500]]
const LESSON := 0.55

var ui: PhoneUI
var world: GameWorld

static var _me: PhoneMore

static func on(u: PhoneUI, w: GameWorld) -> PhoneMore:
	_me = PhoneMore.new()
	_me.ui = u
	_me.world = w
	return _me

static func m(n: int) -> String:
	return PhoneApps.m(n)

## what the page of an enterprise shows in addition
func rows(id: String) -> void:
	var b := Firm.rec(id)
	match String(b["kind"]):
		"tower":
			ui.gauge("Состояние помещений", Tower.cond(b), 100.0, GREEN if Tower.cond(b) > 60.0 else WARN, "%d %%" % int(Tower.cond(b)))
			ui.row("Ремонт", "Изношенное жильё сдаётся дешевле", func() -> void: ui.act(Tower.repair(id), "Всё как новое"), m(Tower.repair_cost(b)))
			ui.row("Интерьер", "%s • аренда выше на %d %%" % [Lang.t(String(Tower.STYLES[Tower.style(b)][0])), roundi((float(Tower.STYLES[Tower.style(b)][1]) - 1.0) * 100.0)], func() -> void: ui.push("Интерьер", styles.bind(id)))
			var who := Tower.people(id)
			if not who.is_empty():
				ui.info("Здесь живут и работают: %s" % ", ".join(who.map(func(t: String) -> String: return Lang.t(t))), 14, GREY)
		"film", "tech", "fashion":
			ui.row({"film": "Снять фильм", "tech": "Новый продукт", "fashion": "Новая коллекция"}[b["kind"]], "%s • продажи %s в день" % [Works.board_line(id), m(int(Works.income(b)))], func() -> void: ui.push("Проекты", works.bind(id)), "", Color(0.35, 0.25, 0.5))
		"lab":
			ui.row("Исследования", "%s • открытий: %d из %d" % [Works.board_line(id), Works.techs().size(), Works.TREE.size()], func() -> void: ui.push("Исследования", study.bind(id)), "", Color(0.15, 0.4, 0.5))
		"tv":
			ui.row("Программа передач", "Зрителей в день: %s • реклама %s" % [Life.fmt(TvShow.all_viewers(b)), m(int(TvShow.income(b)))], func() -> void: ui.push("Программа", tv.bind(id)), "", Color(0.45, 0.2, 0.3))
		"uni":
			ui.row("Курсы для вас", "Занятия повышают навыки", func() -> void: ui.push("Курсы", courses.bind(id)), "", Color(0.2, 0.35, 0.55))
		"auction":
			ui.row("Торги", "Сегодня лотов: %d" % Auction.lots().size(), func() -> void: ui.push("Аукцион", auction), "", Color(0.5, 0.35, 0.12))
		"port":
			ui.row("Торговля и заказы порта", "Груз: %d / %d • заказов в работе: %d" % [Harbour.used(), Harbour.room(), (Harbour.st()["jobs"] as Array).size()], func() -> void: ui.push("Порт", Late.of("PhoneSea").at(ui, world).trade), "", Color(0.15, 0.35, 0.6))
			ui.row("Свои корабли", "Приложение «Море»", func() -> void: ui.push("Море", Late.of("PhoneSea").at(ui, world).home))
		"hub":
			ui.row("Грузоперевозки", "Грузовиков: %d из %d • на складе %d из %d т" % [Haul.trucks().size(), Haul.most(), int(Haul.stored()), int(Haul.room())], func() -> void: ui.push("Грузоперевозки", Late.of("PhoneCargo").at(ui, world).home), "", Color(0.45, 0.25, 0.1))
		"station":
			ui.row("Спасательная служба", "Машин: %d из %d • вызовов сейчас: %d" % [Rescue.units().size(), Rescue.most(), Rescue.calls().size()], func() -> void: ui.push("Спасательная служба", Late.of("PhoneRescue").at(ui, world).home), "", Color(0.5, 0.12, 0.12))
		"yacht":
			ui.info("Регата вокруг буёв: победителю %s, а клубу — добрая слава. Экскурсия отходит от конца пирса." % m(SeaRun.PRIZE[0]), 15, GREY)
			ui.button("Маршрут к пирсу", func() -> void: ui.go_to(SeaRun.pier_end(), "Пирс яхт-клуба"), DARK)
			ui.row("Свои яхты", "Приложение «Море»", func() -> void: ui.push("Море", Late.of("PhoneSea").at(ui, world).home))
		"workshop":
			ui.info("Мастерских в сети: %d. Каждая следующая приводит клиентов и к остальным. Свои машины здесь чинят почти вдвое дешевле." % Firm.of_kind("workshop").size(), 15, GREY)

func page(what: String, id: String) -> void:
	if what == "auction":
		ui.push("Аукцион", auction)
		return
	if not Firm.is_kind(Land.kind_of(id)):
		return
	match what:
		"courses": ui.push("Курсы", courses.bind(id))
		"works":
			match Land.kind_of(id):
				"lab": ui.push("Исследования", study.bind(id))
				"tv": ui.push("Программа", tv.bind(id))
				_: ui.push("Проекты", works.bind(id))

func _gone(id: String) -> bool:
	if Land.owned(id) and Firm.is_kind(Land.kind_of(id)):
		return false
	ui.info("Этого предприятия больше нет.")
	return true

# ------------------------------------------------------------------ films, products, collections
func works(id: String) -> void:
	if _gone(id):
		return
	var b := Firm.rec(id)
	var s := Works.st(b)
	var kind := String(b["kind"])
	ui.info("Проектов одновременно: %d из %d" % [(s["now"] as Array).size(), Works.places(b)], 15, GREY)
	for w: Dictionary in s["now"]:
		ui.gauge("«%s»" % w["name"], float(w["days"]) - float(w["left"]), maxf(float(w["days"]), 0.01), Color(0.6, 0.5, 1.0), "ещё %.1f дн." % maxf(float(w["left"]), 0.0))
	ui.section("Начать новое")
	for t: String in Works.TYPES[kind]:
		var r: Array = Works.TYPES[kind][t]
		var tr := Works.trend(kind, t)
		var no := Works.why_not(b, t)
		ui.row(String(r[0]), "%s • спрос %d %%%s" % ["от %.1f дн." % Works.days(b, float(r[2])), roundi(tr * 100.0), "\n" + Lang.t(no) if no != "" else ""], func() -> void: ui.push(String(r[0]), start.bind(id, t)), m(int(r[1])), GREEN if tr > 1.1 else DARK, no == "")
	ui.section("Уже вышло")
	if (s["done"] as Array).is_empty():
		ui.info("Пока ничего.")
	for d: Dictionary in s["done"]:
		ui.info("«%s» • %s • оценка %d • заработано %s%s" % [d["name"], Lang.t(String(Works.TYPES[kind][d["type"]][0])).to_lower(), int(d["q"]), m(int(d["sum"])), " • сегодня %s" % m(int(Works.day_of(d))) if Works.day_of(d) > 1.0 else ""], 15,
			Color(0.7, 0.95, 0.7) if int(d["sum"]) >= int(d.get("cost", 0)) else Color(0.85, 0.87, 0.92))

var _name := ""
func start(id: String, type: String) -> void:
	if _gone(id):
		return
	var b := Firm.rec(id)
	var kind := String(b["kind"])
	if not Works.TYPES[kind].has(type):
		return
	if _name == "":
		_name = Works.suggest(kind)
	var e := LineEdit.new()
	e.text = _name
	e.max_length = 24
	e.text_changed.connect(func(t: String) -> void: _name = t)
	ui.body.add_child(e)
	ui.button("Другое название", func() -> void:
		_name = Works.suggest(kind)
		ui.refresh(), DARK)
	ui.info("Качество зависит от бюджета, людей, репутации и того, что построено. Чуть-чуть решает удача.", 15, GREY)
	if Works.fresh(b) > 0:
		ui.info("За последние дни уже вышло: %d. Чем чаще премьеры, тем меньше денег приносит каждая." % Works.fresh(b), 15, WARN)
	for k in Works.BUDGETS.size():
		var q := Works.expect(b, k)
		var c := Works.price(b, type, k)
		var back := Works.first_day(b, type, k, q) / (1.0 - Works.FADE)
		ui.row("%s бюджет" % Lang.t(String(Works.BUDGETS[k][0])), "Качество около %d • заработает около %s" % [roundi(q), m(int(back))], func() -> void:
			var err := Works.start(id, type, k, _name)
			if err == "":
				_name = ""
				ui.back()
			ui.act(err, "Работа началась"), m(c), GREEN if back > c * 1.3 else DARK)

# ------------------------------------------------------------------ discoveries
func study(id: String) -> void:
	if _gone(id):
		return
	var b := Firm.rec(id)
	var s := Works.st(b)
	ui.info("Лабораторий: %d из 6 • тем одновременно: %d из %d" % [Works.labs(b), (s["now"] as Array).size(), Works.places(b)], 15, GREY)
	for w: Dictionary in s["now"]:
		ui.gauge(String(w["name"]), float(w["days"]) - float(w["left"]), maxf(float(w["days"]), 0.01), Color(0.4, 0.85, 1.0), "ещё %.1f дн." % maxf(float(w["left"]), 0.0))
	for p: String in Firm.PARTS["lab"].keys() + ["all"]:
		var some := false
		for t: String in Works.TREE:
			var r: Array = Works.TREE[t]
			if String(r[1]) != p:
				continue
			if not some:
				some = true
				ui.section(String(Firm.PARTS["lab"][p][0]) if p != "all" else "Все вместе")
			if Works.known(t):
				ui.row(String(r[0]), String(r[5]), func() -> void: pass, "открыто", Color(0.12, 0.3, 0.2), false)
				continue
			var no := Works.can_study(b, t)
			ui.row(String(r[0]), "%s\n%s" % [Lang.t(String(r[5])), "%.1f дн." % Works.days(b, float(r[3])) if no == "" else Lang.t(no)], func() -> void: ui.act(Works.study(id, t), "Учёные взялись за работу"), m(int(r[2])), DARK, no == "")

# ------------------------------------------------------------------ television
func tv(id: String) -> void:
	if _gone(id):
		return
	var b := Firm.rec(id)
	ui.info(m(int(TvShow.income(b))), 28, UIStyle.MONEY)
	ui.info("в день от рекламы, передачи оплачены (%s)" % m(TvShow.spending(b)), 15, GREY)
	ui.info("Сейчас: %s" % Lang.t(TvShow.board_line(id)), 16)
	for k in 4:
		var sl: Array = TvShow.SLOTS[k]
		var show := String(TvShow.st(b)["grid"][sl[0]])
		ui.gauge("%s: %s" % [Lang.t(String(sl[1])), Lang.t(String(TvShow.SHOWS[show][0]))], TvShow.viewers(b, k), 900000.0, GOLD if TvShow.now(b) == k else Color(0.45, 0.6, 0.95), Life.fmt(TvShow.viewers(b, k)))
		ui.button("Сменить передачу", func() -> void: ui.push(String(sl[1]), _slot.bind(id, k)), DARK)
	ui.info("Одна и та же передача в одно и то же время надоедает: меняйте программу каждые несколько дней. Фильмы вашей киностудии поднимают рейтинг кино.", 15, GREY)
	var up := TvShow.push()
	ui.info("Канал приводит гостей во все ваши предприятия: +%d %%" % roundi(up * 100.0), 16, Color(0.7, 0.95, 0.7))

func _slot(id: String, k: int) -> void:
	if _gone(id):
		return
	var b := Firm.rec(id)
	var slot := String(TvShow.SLOTS[k][0])
	var cur := String(TvShow.st(b)["grid"][slot])
	for show: String in TvShow.SHOWS:
		var r: Array = TvShow.SHOWS[show]
		var ok := String(r[3]) == "" or Firm.part(b, String(r[3])) > 0
		var f := float((r[2] as Array)[k])
		ui.row(String(r[0]), ("Подходит отлично" if f >= 1.2 else ("Подходит" if f >= 0.8 else "Почти никто не посмотрит")) if ok else "Нужно построить: %s." % Firm.PARTS["tv"][r[3]][0], func() -> void:
			ui.act(TvShow.pick(id, slot, show), "Программа изменена"), "сейчас" if show == cur else m(int(r[1])), GREEN if show == cur else DARK, ok)

# ------------------------------------------------------------------ courses
func courses(id: String) -> void:
	if _gone(id):
		return
	var b := Firm.rec(id)
	var n := int(b.get("lessons", 0)) if int(b.get("lesson_day", -1)) == Game.day else 0
	ui.info("Занятие длится два часа. Сегодня: %d из 3." % n, 16, GREY)
	for c: Array in COURSES:
		var ok := Firm.part(b, String(c[1])) > 0
		var lv := Progress.skill_level(String(c[2]))
		ui.row(String(c[0]), "%s: уровень %d • %s" % [Lang.t(String(Progress.SKILLS[c[2]][0])), lv, Lang.t(String(Progress.SKILLS[c[2]][1]))] if ok else "Нужно построить: %s." % Firm.PARTS["uni"][c[1]][0],
			func() -> void: ui.act(learn(id, c), "Занятие прошло с пользой"), m(int(c[3]) / 4), DARK, ok and n < 3 and lv < Progress.SKILL_MAX)
	ui.section("Что даёт университет")
	ui.info("Экономисты лучше управляют: все ваши предприятия работают на 3 % лучше. Инженеры ускоряют исследования, программисты и экономисты повышают качество проектов, врачи лечат вас вдвое дешевле.", 15, GREY)

static func learn(id: String, c: Array) -> String:
	var b := Firm.rec(id)
	if int(b.get("lesson_day", -1)) != Game.day:
		b["lesson_day"] = Game.day
		b["lessons"] = 0
	if int(b["lessons"]) >= 3:
		return "На сегодня хватит: голова идёт кругом."
	if not Game.spend(int(c[3]) / 4, "Курс: " + String(c[0])):
		return "Не хватает денег."
	b["lessons"] = int(b["lessons"]) + 1
	Progress.train(String(c[2]), LESSON)
	Progress.count("lessons")
	Progress.add_xp(40)
	Game.skip_hours(2.0)
	return ""

# ------------------------------------------------------------------ the auctions
func auction() -> void:
	var l := Auction.lots()
	ui.info("Торги идут каждый день. Делайте ставки в зале или по телефону.", 16, GREY)
	ui.button("Войти в зал торгов", func() -> void: AuctionPanel.open(world), Color(0.6, 0.42, 0.12))
	ui.section("Лоты сегодня")
	for q: Dictionary in l:
		var end := String(q["end"])
		ui.row("%d. %s" % [int(q["n"]), CarMarket.title(q)], CarMarket.describe(q) + ("\n" + Lang.t(String(q["note"])) if String(q["note"]) != "" else ""), func() -> void: AuctionPanel.open(world, int(q["n"])),
			"куплена" if end == "me" else ("не продана" if end == "back" else (m(int(q["sold"])) if end != "" else "от " + m(int(q["start"])))), GREEN if end == "me" else DARK, end == "")
	ui.section("Продать свою машину")
	for v: Dictionary in Game.owned_vehicles:
		var id := int(v["id"])
		if String(VehicleCatalog.spec(String(v["model"]))["kind"]) in ["car", "bike"]:
			ui.row(CarMarket.title(v), CarMarket.describe(v), func() -> void: ui.push("На аукцион", _offer.bind(id)), m(CarMarket.value(v)))
	var h: Array = Auction.st()["hist"]
	if not h.is_empty():
		ui.section("Последние торги")
		for d: Dictionary in h.slice(0, 8):
			ui.info("%s • %s" % [d["nm"], m(int(d["p"])) + " • " + ("вы" if String(d["w"]) == "me" else Lang.t(String(d["w"]))) if String(d["w"]) != "back" else Lang.t("не продана")], 15, GOLD if String(d["w"]) == "me" else Color(0.85, 0.87, 0.92))

func _offer(id: int) -> void:
	var v := Game.get_owned_vehicle(id)
	if v.is_empty():
		ui.info("Этой машины у вас уже нет.")
		return
	var w := CarMarket.value(v)
	ui.info(CarMarket.title(v), 22, Color.WHITE)
	ui.info("Рыночная цена %s. %s" % [m(w), Lang.t("В своём доме торгов сбора нет.") if not Auction.houses().is_empty() else Lang.t("Дом торгов берёт 8 % сбора.")], 15, GREY)
	for f: Array in [[0.5, "Низкий старт: азарта больше, риск тоже"], [0.75, "Обычный старт"], [1.0, "Не дешевле рыночной цены"]]:
		var start_p := int(w * float(f[0]) / 100.0) * 100
		ui.row("Начать с %s" % m(maxi(start_p, 100)), String(f[1]), func() -> void:
			var e := Auction.offer(id, start_p)
			if e == "":
				ui.back()
			ui.act(e, "Машина в списке торгов"))

func styles(id: String) -> void:
	var b := Firm.rec(id)
	ui.info("Новый интерьер сразу обновляет и ремонт.", 15, GREY)
	for s: String in Tower.SORDER:
		var on := Tower.style(b) == s
		ui.row(Tower.STYLES[s][0], "Аренда выше на %d %%" % roundi((float(Tower.STYLES[s][1]) - 1.0) * 100.0), func() -> void: ui.act(Tower.set_style(id, s), "Готово"), "✓" if on else m(Tower.style_cost(b, s)), DARK, not on)
