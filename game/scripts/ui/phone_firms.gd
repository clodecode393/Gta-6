class_name PhoneFirms
extends RefCounted
## The app «Империя»: one place from which everything the player owns is run. What it is worth, what each trade brought,
## the rating of the companies of the city, own enterprises (visitors, prices, people, parts, reports), private islands.

const DARK := PhoneApps.DARK
const GREEN := PhoneApps.GREEN
const RED := PhoneApps.RED
const GREY := Color(0.7, 0.74, 0.82)
const GOLD := Color(0.95, 0.75, 0.3)
const WARN := Color(1.0, 0.7, 0.4)

var ui: PhoneUI
var world: GameWorld

static var _me: PhoneFirms

static func open(u: PhoneUI, w: GameWorld) -> void:
	_me = PhoneFirms.new()
	_me.ui = u
	_me.world = w
	u.push("Империя", _me._home)

## a page of the empire from the control centre
static func open_at(u: PhoneUI, w: GameWorld, arg: String) -> void:
	_me = PhoneFirms.new()
	_me.ui = u
	_me.world = w
	open_page(arg)

static func open_page(arg: String) -> void:
	if _me != null and arg.begins_with("site_"):
		var id := arg.substr(5)
		_me.ui.push(String(Land.site(id).get("name", Land.plot_name(id))), _me._firm.bind(id))
	elif _me != null and arg == "sky":
		_me.ui.push("Авиация", PhoneSky.on(_me.ui, _me.world).home)
	elif _me != null and arg == "heli":
		_me.ui.push("Вертолётная компания", PhoneSky.on(_me.ui, _me.world).heli)
	elif _me != null and arg == "sea":
		_me.ui.push("Море", Late.of("PhoneSea").at(_me.ui, _me.world).home)
	elif _me != null and arg == "rail":
		_me.ui.push("Поезда и метро", Late.of("PhoneRail").at(_me.ui, _me.world).home)
	elif _me != null and arg == "streets":
		_me.ui.push("Городской транспорт", Late.of("PhoneStreets").at(_me.ui, _me.world).home)
	elif _me != null and arg == "cargo":
		_me.ui.push("Грузоперевозки", Late.of("PhoneCargo").at(_me.ui, _me.world).home)
	elif _me != null and arg == "rescue":
		_me.ui.push("Спасательная служба", Late.of("PhoneRescue").at(_me.ui, _me.world).home)
	elif _me != null and arg == "special":
		_me.ui.push("Спецтехника", Late.of("PhoneRescue").at(_me.ui, _me.world).special)
	elif _me != null and arg == "city":
		_me.ui.push("Свой город", Late.of("PhoneCity").at(_me.ui, _me.world).home)
	elif _me != null and arg == "space":
		_me.ui.push("Космос", Late.of("PhoneSpace").at(_me.ui, _me.world).home)
	elif _me != null and arg == "under":
		_me.ui.push("Подземный город", Late.of("PhoneUnder").at(_me.ui, _me.world).home)
	elif _me != null and arg == "corp":
		_me.ui.push("Корпорация", Late.of("PhoneCorp").at(_me.ui, _me.world).home)
	elif _me != null and arg == "energo":
		_me.ui.push("Энергокомпания", Late.of("PhoneEnergo").at(_me.ui, _me.world).home)
	elif _me != null and arg == "regions":
		_me.ui.push("Регионы", Late.of("PhoneRegions").at(_me.ui, _me.world).home)
	elif _me != null and arg == "hq":
		_me.ui.push("Центр управления", Late.of("PhoneHq").at(_me.ui, _me.world).home)
	elif _me != null and arg == "natpark":
		_me.ui.push("Национальный парк", Late.of("PhoneNatPark").at(_me.ui, _me.world).home)
	elif _me != null and arg == "resort":
		_me.ui.push("Курорт", Late.of("PhoneResort").at(_me.ui, _me.world).home)
	elif _me != null and arg == "manor":
		_me.ui.push("Умный особняк", Late.of("PhoneManor").at(_me.ui, _me.world).home)
	elif _me != null and arg == "expo":
		_me.ui.push("Выставочный центр", Late.of("PhoneExpo").at(_me.ui, _me.world).home)
	elif _me != null and arg == "atelier":
		_me.ui.push("Дизайнерская студия", Late.of("PhoneAtelier").at(_me.ui, _me.world).home)
	elif _me != null and arg == "robo":
		_me.ui.push("Завод роботов", Late.of("PhoneRobo").at(_me.ui, _me.world).home)
	elif _me != null and arg == "ski":
		_me.ui.push("Горнолыжный курорт", Late.of("PhoneSki").at(_me.ui, _me.world).home)
	elif _me != null and arg == "trade":
		_me.ui.push("Порт", Late.of("PhoneSea").at(_me.ui, _me.world).trade)
	elif _me != null and arg == "auction":
		PhoneMore.on(_me.ui, _me.world).page("auction", "")
	elif _me != null and (arg.begins_with("works_") or arg.begins_with("courses_")):
		PhoneMore.on(_me.ui, _me.world).page(arg.get_slice("_", 0), arg.substr(arg.find("_") + 1))
	elif _me != null and arg.begins_with("isle_"):
		_me.ui.push(PrivateIsles.isle_name(arg.substr(5)), _me._isle.bind(arg.substr(5)))

## the page of an enterprise inside another app
static func site_page(u: PhoneUI, w: GameWorld, id: String) -> void:
	var f := PhoneFirms.new()
	f.ui = u
	f.world = w
	_me = f
	f._firm(id)

static func push_site(u: PhoneUI, w: GameWorld, id: String) -> void:
	var f := PhoneFirms.new()
	f.ui = u
	f.world = w
	_me = f
	u.push(String(Firm.rec(id)["name"]), f._firm.bind(id))

static func m(n: int) -> String:
	return PhoneApps.m(n)

# ------------------------------------------------------------------ the control centre
func _home() -> void:
	var worth := Firm.worth()
	ui.info(m(worth), 34, UIStyle.MONEY)
	var rk := Firm.ranking()
	var place := 1
	for q: Array in rk:
		if bool(q[2]):
			break
		place += 1
	ui.info("Стоимость империи • %d-е место среди компаний города" % place, 15, GREY)
	var books := Firm.books()
	var people := 0
	var last := 0
	for b: Array in books:
		people += int(b[2])
		last += int(b[3])
	ui.info("Предприятий: %d • людей: %d\nПрибыль за вчера: %s" % [books.reduce(func(a: int, b2: Array) -> int: return a + int(b2[1]), 0), people, m(last)], 17)
	var bad := Firm.owned().filter(func(i: String) -> bool: return Firm.estimate(i) < 0)
	if not bad.is_empty():
		ui.info("Работают в убыток: %s" % ", ".join(bad.map(func(i: String) -> String: return "«%s»" % Firm.rec(i)["name"])), 15, WARN)
	ui.row("Центр управления", "Все компании, деньги, проблемы, директор, конкуренты", func() -> void: ui.push("Центр управления", Late.of("PhoneHq").at(ui, world).home), "", Color(0.45, 0.32, 0.05))
	ui.row("Корпорация", ("«%s» • отделов: %d • филиалов: %d" % [Corp.title(), Corp.DORDER.filter(func(d: String) -> bool: return Corp.dep(d) > 0).size(), (Corp.st()["far"] as Dictionary).size()]) if Corp.has() else "Все компании под одним именем: отделы, филиалы, логотип", func() -> void: ui.push("Корпорация", Late.of("PhoneCorp").at(ui, world).home), "", Color(0.3, 0.22, 0.45))
	ui.row("Регионы", "Пять краёв мира: развитие, места, праздники, дорога туда", func() -> void: ui.push("Регионы", Late.of("PhoneRegions").at(ui, world).home), "", Color(0.12, 0.35, 0.42))
	ui.section("Мои предприятия")
	if Firm.owned().is_empty():
		ui.info("Пока ничего. Постройте отель, торговый центр, музей или парк на своём участке или купите целый остров.")
	for id: String in Firm.owned():
		var r := Firm.rec(id)
		var pr := Firm.estimate(id)
		ui.row(String(r["name"]), "%s • %s: %d сейчас • репутация %d" % [Firm.KINDS[r["kind"]]["name"], String(Firm.KINDS[r["kind"]]["who"]).to_lower(), Firm.here(id), int(float(r["rep"]))],
			func() -> void: ui.push(String(r["name"]), _firm.bind(id)), m(pr), GREEN if pr >= 0 else RED)
	ui.row("Построить новое", "Свободные участки: %d" % _free().size(), func() -> void: ui.push("Где строить", _where))
	ui.section("Транспорт")
	ui.row("Авиация", ("«%s» • самолётов: %d • джетов: %d" % [Wings.al()["name"], Wings.fleet().size(), Wings.jets().size()]) if Wings.founded() else "Своя авиакомпания и частные самолёты", func() -> void: ui.push("Авиация", PhoneSky.on(ui, world).home), m(Wings.estimate()) if Wings.founded() else "", GREEN if Wings.founded() and Wings.estimate() >= 0 else Color(0.15, 0.35, 0.6))
	ui.row("Вертолётная компания", ("«%s» • вертолётов: %d • площадок на крышах: %d" % [Rotor.st()["name"], Rotor.units().size(), (Rotor.st()["roofs"] as Dictionary).size()]) if Rotor.founded() else "Линии, экскурсии, частные перелёты, спасатели", func() -> void: ui.push("Вертолётная компания", PhoneSky.on(ui, world).heli), m(Rotor.estimate()) if Rotor.founded() else "", GREEN if Rotor.founded() and Rotor.estimate() >= 0 else Color(0.15, 0.35, 0.6))
	ui.row("Море", ("«%s» • кораблей: %d • яхт: %d" % [Fleet.co()["name"], Fleet.fleet().size(), Fleet.yachts().size()]) if Fleet.founded() else "Паромы, круизы, свои корабли, яхты, порт", func() -> void: ui.push("Море", Late.of("PhoneSea").at(ui, world).home), m(Fleet.estimate()) if Fleet.founded() else "", GREEN if Fleet.founded() and Fleet.estimate() >= 0 else Color(0.15, 0.35, 0.6))
	ui.row("Поезда и метро", ("«%s» • поездов: %d • линий метро: %d" % [Rail.co()["name"], Rail.fleet().size(), Rail.metro().size()]) if Rail.founded() else "Билеты, свои скоростные поезда, линии метро", func() -> void: ui.push("Поезда и метро", Late.of("PhoneRail").at(ui, world).home), m(Rail.estimate()) if Rail.founded() else "", GREEN if Rail.founded() and Rail.estimate() >= 0 else Color(0.15, 0.35, 0.6))
	ui.row("Городской транспорт", ("«%s» • автобусов: %d • роботакси: %d" % [Transit.co()["name"], Transit.buses().size(), Transit.robos().size()]) if Transit.founded() else "Автобусы, роботакси, свои линии и зарядки", func() -> void: ui.push("Городской транспорт", Late.of("PhoneStreets").at(ui, world).home), m(Transit.estimate()) if Transit.founded() else "", GREEN if Transit.founded() and Transit.estimate() >= 0 else Color(0.15, 0.35, 0.6))
	ui.row("Грузоперевозки", ("«%s» • грузовиков: %d • самолётов: %d" % [Haul.co()["name"], Haul.trucks().size(), Haul.planes().size()]) if Haul.founded() else "Свои грузовики, водители, заказы, склады, грузовые самолёты", func() -> void: ui.push("Грузоперевозки", Late.of("PhoneCargo").at(ui, world).home), "", Color(0.45, 0.25, 0.1))
	ui.row("Спасательная служба", ("«%s» • машин: %d • вызовов сейчас: %d" % [Rescue.co()["name"], Rescue.units().size(), Rescue.calls().size()]) if Rescue.founded() else "Пожарные, спасатели, скорая: свои экипажи на вызовах города", func() -> void: ui.push("Спасательная служба", Late.of("PhoneRescue").at(ui, world).home), "", Color(0.5, 0.12, 0.12))
	ui.row("Спецтехника", "Пожарные, краны, экскаваторы, уборочные • коллекция %d из %d" % [Special.had().size(), Special.LIST.size()], func() -> void: ui.push("Спецтехника", Late.of("PhoneRescue").at(ui, world).special), "", Color(0.45, 0.35, 0.08))
	ui.section("Острова")
	ui.row("Национальный парк", ("«%s» • гостей в день: %d • покой природы %d %%" % [NatPark.title(), int(NatPark.guests()), int(float(NatPark.st()["calm"]))]) if NatPark.has() else "Остров Туманов: тропы, вышки, кемпинг, звери", func() -> void: ui.push("Национальный парк", Late.of("PhoneNatPark").at(ui, world).home), m(NatPark.net()) if NatPark.has() else m(NatPark.PRICE), Color(0.12, 0.35, 0.18))
	ui.row("Курорт", ("«%s» • гостей: %s • номеров: %d" % [Resort.title(), Life.fmt(int(Resort.guests())), Resort.rooms()]) if Resort.has() else "Коралловая бухта: гостиницы, бассейны, концерты, экскурсии", func() -> void: ui.push("Курорт", Late.of("PhoneResort").at(ui, world).home), m(Resort.net()) if Resort.has() else m(Resort.PRICE), Color(0.05, 0.4, 0.42))
	ui.row("Умный особняк", ("«%s» • уют %d %%" % [Manor.title(), Manor.comfort()]) if Manor.has() else "Ворота, свет, шторы, камеры, гости: всё с телефона", func() -> void: ui.push("Умный особняк", Late.of("PhoneManor").at(ui, world).home), "" if Manor.has() else m(Manor.PRICE), Color(0.25, 0.3, 0.2))
	ui.row("Выставочный центр", ("«%s» • %s" % [Expo.title(), Lang.t(String(Expo.EVENTS[Expo.st()["now"]["k"]][0])) if Expo.running() else Lang.t("можно объявить выставку")]) if Expo.has() else "Автосалоны, премьеры, форумы: билеты, стенды, слава вашим моделям", func() -> void: ui.push("Выставочный центр", Late.of("PhoneExpo").at(ui, world).home), "" if Expo.has() else m(Expo.PRICE), Color(0.1, 0.25, 0.5))
	ui.row("Дизайнерская студия", ("Моделей: %d • в день %s" % [Atelier.models().size(), m(Atelier.net())]) if Atelier.has() else "Мотоциклы, автобусы, грузовики, самолёты, катера и яхты вашей марки", func() -> void: ui.push("Дизайнерская студия", Late.of("PhoneAtelier").at(ui, world).home), "", Color(0.5, 0.15, 0.3))
	ui.row("Энергокомпания", ("«%s» • станций: %d • подключено: %d" % [Energo.title(), Energo.n("wind") + Energo.n("solar") + Energo.n("gas"), (Energo.st()["lines"] as Dictionary).size()]) if Energo.has() else "Ветер, солнце, газ и накопители: свет для регионов, городов и компаний", func() -> void: ui.push("Энергокомпания", Late.of("PhoneEnergo").at(ui, world).home), "", Color(0.12, 0.35, 0.42))
	ui.row("Завод роботов", ("«%s» • линий: %d • на складе %d из %d паллет" % [Robo.title(), Robo.lines().size(), int(Robo.pallets()), int(Robo.room())]) if Robo.has() else "Детали, двигатели, шины, электроника, техника: всё делают роботы", func() -> void: ui.push("Завод роботов", Late.of("PhoneRobo").at(ui, world).home), m(Robo.net()) if Robo.has() else m(Robo.PRICE), Color(0.45, 0.25, 0.08))
	ui.row("Горнолыжный курорт", ("«%s» • гостей в день: %d • трасс: %d" % [Ski.title(), int(Ski.guests()), Ski.open_runs().size()]) if Ski.has() else "Белая гора: трассы, подъёмники, отель, соревнования", func() -> void: ui.push("Горнолыжный курорт", Late.of("PhoneSki").at(ui, world).home), m(Ski.net()) if Ski.has() else m(Ski.PRICE), Color(0.2, 0.35, 0.5))
	ui.row("Подземный город", ("«%s» • уровней: %d • людей: %d" % [UnderCity.title(), UnderCity.levels().size(), UnderCity.people()]) if UnderCity.has() else "Уровни под островом Надежды и тоннель в Сан-Мирадо", func() -> void: ui.push("Подземный город", Late.of("PhoneUnder").at(ui, world).home), m(int(UnderCity.rent() + UnderCity.toll()) - UnderCity.upkeep()) if UnderCity.has() else m(UnderCity.PRICE), Color(0.3, 0.24, 0.16))
	ui.row("Космос", ("«%s» • спутников: %d • пусков: %d" % [Cosmos.co()["name"], Cosmos.sats().size(), int(Cosmos.co()["runs"])]) if Cosmos.has() else "Остров Орион: космодром, ракеты, спутники, Луна", func() -> void: ui.push("Космос", Late.of("PhoneSpace").at(ui, world).home), m(int(Cosmos.income()) - Cosmos.upkeep()) if Cosmos.has() else m(Cosmos.PRICE), Color(0.16, 0.18, 0.45))
	ui.row("Свой город", ("«%s» • жителей: %s • довольны %d %%" % [OwnCity.title(), Life.fmt(int(OwnCity.st()["pop"])), int(OwnCity.now()["joy"])]) if OwnCity.has() else "Остров Надежды: улицы, дома, небоскрёбы, жители", func() -> void: ui.push("Свой город", Late.of("PhoneCity").at(ui, world).home), m(int(OwnCity.now()["net"])) if OwnCity.has() else m(OwnCity.LAND), Color(0.1, 0.42, 0.38))
	for i: String in PrivateIsles.ORDER:
		var own := PrivateIsles.owned(i)
		ui.row(PrivateIsles.isle_name(i), "Ваш • туристов в день: %d" % int(Firm.tourism(i)) if own else "%d участков • %.1f км" % [PrivateIsles.sites(i).size(), _km(i)], func() -> void: ui.push(PrivateIsles.isle_name(i), _isle.bind(i)), "" if own else m(PrivateIsles.price(i)))
	if not books.is_empty():
		ui.section("Кто сколько принёс вчера")
		for b3: Array in books:
			ui.info("%s: %d • людей %d • %s" % [b3[0], int(b3[1]), int(b3[2]), m(int(b3[3]))], 16, Color(0.7, 0.95, 0.7) if int(b3[3]) >= 0 else Color(1.0, 0.6, 0.55))
	ui.section("Крупнейшие компании")
	for k in rk.size():
		var c: Array = rk[k]
		ui.gauge("%d. %s" % [k + 1, c[0]], float(c[1]), maxf(float(rk[0][1]), 1.0), GOLD if bool(c[2]) else Color(0.45, 0.55, 0.75), "$%s млн" % Life.fmt(int(float(c[1]))))
	ui.section("Спрос сегодня")
	for kd: String in Firm.ORDER:
		var v := float((Firm.st()["market"] as Dictionary).get(kd, 1.0))
		ui.gauge(String(Firm.KINDS[kd]["name"]), v - 0.7, 0.6, Color(0.5, 0.9, 0.55) if v >= 1.0 else Color(0.95, 0.6, 0.35), "%d %%" % roundi(v * 100.0))
	ui.row("Аукционы машин", "Сегодня лотов: %d" % Auction.lots().size(), func() -> void: ui.push("Аукцион", PhoneMore.on(ui, world).auction))
	if not Works.techs().is_empty():
		ui.info("Открытий сделано: %d из %d" % [Works.techs().size(), Works.TREE.size()], 15, GREY)
	if not (Firm.st()["log"] as Array).is_empty():
		ui.section("Новости империи")
		for t: String in (Firm.st()["log"] as Array).slice(0, 5):
			ui.info(t, 15)
	ui.row("Свои машины, салоны и заводы", "Приложение «Автоимперия»", func() -> void: ui.apps.open("empire"))

func _km(i: String) -> float:
	var c: Vector2 = Isles.by_id(i)["c"]
	var q := world.map_pos()
	return Vector2(q.x, q.z).distance_to(c) / 1000.0

func _free() -> Array:
	return Land.all_owned().filter(func(i: String) -> bool: return Land.kind_of(i) == "")

func _where() -> void:
	if _free().is_empty():
		ui.info("Свободной земли нет. Купите участок в городе или остров.")
	for id: String in _free():
		var kinds := Firm.kinds_for(id).map(func(k: String) -> String: return String(Firm.KINDS[k]["name"]).to_lower())
		ui.row(Land.plot_name(id), "Можно: " + ", ".join(kinds), func() -> void: ui.push(Land.plot_name(id), _build.bind(id)))
	ui.button("Купить участок в городе", func() -> void:
		PhoneEmpire.open(ui, world)
		PhoneEmpire.plots(), DARK)

func _build(id: String) -> void:
	if Land.kind_of(id) != "":
		_firm(id)
		return
	for k: String in Firm.kinds_for(id):
		var kd: Dictionary = Firm.KINDS[k]
		ui.row(String(kd["name"]), _about(k), func() -> void: BuildPanel.open(world, id, k), "от " + m(Firm.cost(Firm.new_building(k))))
	ui.button("Маршрут", func() -> void: _route(id), DARK)

static func _about(k: String) -> String:
	return {"hotel": "Номера, ресторан, бассейн, спа, бар на крыше", "tower": "Квартиры, офисы, пентхаус и смотровая площадка", "mall": "Магазины, фуд-корт, кинотеатр", "museum": "Ваши машины в залах, билеты, VIP-зал", "park": "Колесо, горки, карусель, башня — можно кататься",
		"cafe": "Кухня, терраса, живая музыка", "spa": "Бассейны, сауны, массаж", "villas": "Дома для отдыха со своими бассейнами", "beach": "Лежаки, бар, сцена, беседки", "power": "Ветряки и солнечные панели: свет для острова и на продажу",
		"pad": "Экскурсии и воздушное такси", "strip": "Полоса, терминал, ангар, рейсы", "marina": "Причалы, паром, яхт-клуб",
		"auction": "Торги каждый день, доля с каждой продажи", "lab": "Открытия, которые помогают всей империи", "workshop": "Ремонт, тюнинг, мойка; свои машины дешевле", "aqua": "Акулы, риф, медузы, дельфины", "garden": "Оранжереи, бабочки, озеро, японский сад",
		"uni": "Факультеты, библиотека, курсы для вас", "film": "Снимайте фильмы, играйте в них, смотрите премьеры", "tv": "Программа передач, рейтинги, интервью", "fashion": "Коллекции, показы, вещи для вас и моды города", "tech": "Приложения, игры, смартфоны, дата-центр",
		"station": "Боксы для спасательных машин, учения, диспетчерская, вертолёт", "hub": "Склады, холодильник, сортировка; больше своих грузовиков", "port": "Краны, склады, торговля с островами, экспорт машин", "yacht": "Причалы, регаты, экскурсии, салон и ремонт яхт"}.get(k, "")

func _route(id: String) -> void:
	ui.go_to(PrivateIsles.gate(id) if PrivateIsles.is_site(id) else Land.frame(id) * Vector3(0, 0, float(Land.place(id)["d"]) * 0.5 + float(Land.place(id)["apron"])), Land.plot_name(id))

# ------------------------------------------------------------------ one enterprise
func _firm(id: String) -> void:
	var b := Firm.rec(id)
	if not Land.owned(id) or not Firm.is_kind(Land.kind_of(id)):
		ui.info("Этого предприятия больше нет.")
		return
	var k: Dictionary = Firm.KINDS[b["kind"]]
	var est := Firm.estimate(id)
	ui.info("Прогноз %s в день" % m(est), 20, UIStyle.MONEY if est >= 0 else Color(1.0, 0.55, 0.45))
	ui.info("%s • %s • вложено %s" % [k["name"], ("Открыто" if Firm.is_open(b) else "Сейчас закрыто") if int(k["open"][1]) - int(k["open"][0]) < 24 else "Круглосуточно", m(Firm.cost(b))], 15, GREY)
	if String(b["kind"]) == "power":
		ui.gauge("Выработка сейчас", Firm.energy(b), maxf(Firm.part(b, "wind") * 62.0 + Firm.part(b, "solar") * 44.0, 1.0), Color(0.5, 0.9, 0.6), "%d МВт·ч" % roundi(Firm.energy(b)))
	else:
		ui.info("Сейчас здесь: %d • сегодня: %d • касса %s" % [Firm.here(id), int(float(b["day"]["vis"])), m(int(float(b["till"])))], 16)
		var w := Firm.want(id, b)
		ui.gauge("Хотят прийти за день / места", minf(w, Firm.cap(b)), maxf(Firm.cap(b), 1.0), Color(0.4, 0.7, 1.0), "%d / %d" % [roundi(w), Firm.cap(b)])
		if w > Firm.cap(b) * 1.15:
			ui.info("Мест не хватает: стройте новое или поднимайте цену.", 15, WARN)
	ui.gauge("Репутация", float(b["rep"]), 100, GOLD, "%d" % int(float(b["rep"])))
	var sv := Firm.service(b)
	if sv < 0.8:
		ui.info("Людей мало или им мало платят: гости уходят недовольными.", 15, WARN)
	PhoneMore.on(ui, world).rows(id)
	ui.section("Работа")
	ui.row("Персонал", "Людей: %d • зарплаты %s в день" % [Firm.staff_n(b), m(Firm.wages(b))], func() -> void: ui.push("Персонал", _staff.bind(id)))
	ui.row("Что построено", "Добавить, убрать, увеличить", func() -> void: ui.push("Что построено", _parts.bind(id)))
	if String(b["kind"]) == "museum":
		ui.row("Экспонаты", "%d из %d мест" % [Firm.shown(b).size(), Firm.show_room(b)], func() -> void: ui.push("Экспонаты", _show.bind(id)))
	if String(b["kind"]) == "mall":
		ui.row("Кто торгует", "Арендаторы или свои магазины", func() -> void: ui.push("Кто торгует", _shops.bind(id)))
	ui.apps._steps("Цены (%s)" % String(k["pay"]).to_lower(), b, "price", 0.6, 2.0, "от обычных; выше — меньше гостей")
	ui.row("Реклама на 3 дня", "Гостей на треть больше%s" % (" • ещё %d дн." % int(b["ads"]) if int(b["ads"]) > 0 else ""), func() -> void: ui.act(Firm.advertise(id), "Реклама запущена"), m(Firm.ad_cost(b)))
	ui.row("Управляющий", "%s в день: сам нанимает людей и даёт рекламу, работа идёт лучше" % m(Firm.MANAGER), func() -> void:
		b["manager"] = not bool(b["manager"])
		if bool(b["manager"]):
			b["auto"] = true
			b["staff"] = Firm.need(b)
		ui.refresh(), "ЕСТЬ" if bool(b["manager"]) else "нанять", GREEN if bool(b["manager"]) else DARK)
	ui.section("Последние дни")
	ui.info("Прибыль за всё время: %s" % m(int(b["total"])), 16)
	if (b["log"] as Array).is_empty():
		ui.info("Первый итог будет в полночь.")
	for d: Dictionary in b["log"]:
		ui.info("День %d: %s %d, выручка %s − зарплаты %s − содержание %s − налог %s, итог %s" % [int(d["d"]), String(k["who"]).to_lower(), int(d["vis"]), m(int(d["rev"])), m(int(d["wage"])), m(int(d["up"])), m(int(d["tax"])), m(int(d["profit"]))], 14,
			Color(0.7, 0.95, 0.7) if int(d["profit"]) >= 0 else Color(1.0, 0.6, 0.55))
	ui.section("Здание")
	ui.button("Перестроить и украсить", func() -> void: BuildPanel.open(world, id, String(b["kind"])))
	ui.button("Маршрут", func() -> void: _route(id), DARK)

func _staff(id: String) -> void:
	var b := Firm.rec(id)
	var nd := Firm.need(b)
	ui.gauge("Качество работы", Firm.service(b), 1.2, Color(0.5, 0.9, 0.6), "%d %%" % roundi(Firm.service(b) * 100.0))
	ui.row("Нанимать самим по нужде", "Каждую ночь — сколько требуется", func() -> void:
		b["auto"] = not bool(b["auto"])
		if bool(b["auto"]):
			b["staff"] = nd
		ui.refresh(), "ВКЛ" if bool(b["auto"]) else "ВЫКЛ", GREEN if bool(b["auto"]) else DARK)
	for r: String in nd:
		var have := int((b["staff"] as Dictionary).get(r, 0))
		ui.info("%s: %d из %d • %s в день каждому" % [Firm.ROLES[r][0], have, int(nd[r]), m(int(int(Firm.ROLES[r][1]) * float(b["wage"])))], 16, Color(0.85, 0.87, 0.92) if have >= int(nd[r]) else WARN)
		var h := HBoxContainer.new()
		ui.body.add_child(h)
		for by: int in [-1, 1]:
			var bt := UIStyle.button("уволить" if by < 0 else "нанять", func() -> void: ui.act(Firm.hire(id, r, by), "Готово"), 16)
			bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bt.disabled = have <= 0 if by < 0 else have >= int(nd[r])
			h.add_child(bt)
	ui.apps._steps("Зарплата", b, "wage", 0.7, 1.5, "от обычной; выше — работают лучше")

func _parts(id: String) -> void:
	var b := Firm.rec(id)
	var now := Firm.estimate(id)
	for p: String in Firm.PARTS[b["kind"]]:
		var r: Array = Firm.PARTS[b["kind"]][p]
		var have := Firm.part(b, p)
		var more := ""
		if Firm.can_add(id, p) == "":
			var plan := b.duplicate(true)
			plan["parts"][p] = have + 1
			plan["staff"] = Firm.need(plan)
			var e := int(Firm.gross(id, plan) * (1.0 - Firm.TAX)) - Firm.wages(plan) - Firm.upkeep(id, plan) - now
			more = "\nПрогноз: %s%s в день" % ["+" if e >= 0 else "", m(e)]
		ui.row("%s%s" % [r[0], " × %d" % have if have > 0 and int(r[2]) > 1 else (" ✓" if have > 0 else "")], String(r[7]) + more, func() -> void: ui.act(Firm.add(id, p), "Построено: %s" % r[0]), m(int(r[1])) if Firm.can_add(id, p) == "" else "есть",
			GREEN if have > 0 else DARK, Firm.can_add(id, p) == "")
		if have > 0:
			ui.button("Убрать: %s (вернут %s)" % [String(r[0]).to_lower(), m(int(r[1]) / 2)], func() -> void: ui.act(Firm.remove(id, p), "Убрано"), Color(0.25, 0.14, 0.16))

# ------------------------------------------------------------------ the museum's cars
func _show(id: String) -> void:
	var b := Firm.rec(id)
	var list: Array = b["show"]
	var full := Firm.shown(b).size() >= Firm.show_room(b)
	ui.info("Дорогие, редкие и разные машины привлекают больше гостей. Сейчас: +%d к притяжению." % roundi(Firm.show_pull(b)), 15, GREY)
	if full:
		ui.info("Все места заняты: постройте ещё зал или уберите машину.", 15, WARN)
	ui.section("В залах")
	if list.is_empty():
		ui.info("Залы пусты.")
	for k in list.size():
		var md := String(list[k])
		ui.row(CarMarket.title({"model": md}), "%s • $%s%s" % [Firm.car_line(md), Life.fmt(int(VehicleCatalog.spec(md)["price"])), " • VIP-зал" if k >= Firm.part(b, "hall") * 6 else ""], func() -> void:
			list.remove_at(k)
			Land.changed(id)
			ui.refresh(), "убрать")
	ui.section("Мои машины и модели")
	var have := {}
	for v: Dictionary in Game.owned_vehicles:
		have[String(v["model"])] = true
	for q: Dictionary in AutoBrand.models():
		have[String(q["id"])] = true
	for md2: String in have:
		if not md2 in list and String(VehicleCatalog.spec(md2)["kind"]) in ["car", "bike"]:
			ui.row(CarMarket.title({"model": md2}), "Выставить", func() -> void: _put(id, md2, 0), "бесплатно", GREEN, not full)
	ui.section("Взять у коллекционеров")
	var r := RandomNumberGenerator.new()
	r.seed = Game.day / 3 + hash(id)
	var cat := Dealers.catalogue()
	for k2 in 8:
		var md3 := String(cat[r.randi() % cat.size()])
		if not md3 in list:
			var fee := maxi(800, int(VehicleCatalog.spec(md3)["price"]) / 25)
			ui.row(CarMarket.title({"model": md3}), "%s • страховка за всё время" % Firm.car_line(md3), func() -> void: _put(id, md3, fee), m(fee), DARK, not full)

func _put(id: String, md: String, fee: int) -> void:
	if fee > 0 and not Game.spend(fee, "Музей: " + CarMarket.title({"model": md})):
		ui.act("Не хватает денег", "")
		return
	(Firm.rec(id)["show"] as Array).append(md)
	Land.changed(id)
	ui.act("", "Машина в зале")

# ------------------------------------------------------------------ who trades in the mall
func _shops(id: String) -> void:
	var b := Firm.rec(id)
	ui.info("Арендатор платит 62 % прибыли и сам нанимает людей. Свой магазин приносит всё, но зарплаты ваши.", 15, GREY)
	for p: String in Firm.PARTS["mall"]:
		if Firm.part(b, p) == 0:
			continue
		var own := bool((b["own"] as Dictionary).get(p, false))
		ui.row(String(Firm.PARTS["mall"][p][0]), "Свой магазин" if own else "Сдаётся арендатору", func() -> void:
			b["own"][p] = not own
			b["staff"] = Firm.need(b)
			ui.refresh(), "свой" if own else "аренда", GREEN if own else DARK)

# ------------------------------------------------------------------ an island
func _isle(i: String) -> void:
	var s := Isles.by_id(i)
	if not PrivateIsles.owned(i):
		ui.info(m(PrivateIsles.price(i)), 32, UIStyle.MONEY)
		ui.info("%s. Участков: %d%s. Постройте курорт, и поедут туристы: чем больше способов добраться, тем больше гостей." % [s["name"], PrivateIsles.sites(i).size(), ", есть место для аэродрома" if i in ["heron", "magellan"] else ""], 16)
		ui.button("Купить остров", func() -> void: ui.act(PrivateIsles.buy(i), "Остров ваш!"), GREEN)
		ui.button("Маршрут", func() -> void: ui.go_to(_pier(i), String(s["name"])), DARK)
		return
	var g := Firm.grid(i)
	ui.gauge("Туристов в день", Firm.tourism(i), 900.0, Color(0.4, 0.8, 1.0), "%d" % int(Firm.tourism(i)))
	ui.gauge("Энергия", minf(g.x, g.y), maxf(g.y, 1.0), Color(0.5, 0.95, 0.6), "%d из %d МВт·ч" % [roundi(g.x), roundi(g.y)])
	if g.x < g.y:
		ui.info("Не хватает своей энергии: дизель дорогой. Постройте ветряки и панели.", 15, WARN)
	var ways := []
	for q: Array in [["marina", "марина"], ["pad", "вертолёты"], ["strip", "аэродром"]]:
		if PrivateIsles.sites(i).any(func(x: String) -> bool: return Land.kind_of(x) == q[0]):
			ways.append(q[1])
	ui.info("Гости платят в %.1f раза больше обычного: чем больше на острове всего, тем дороже отдых." % Firm.premium(i), 15, GREY)
	ui.info("Как добраться: причал%s" % ("" if ways.is_empty() else ", " + ", ".join(ways)), 15, GREY)
	ui.section("Участки")
	for id: String in PrivateIsles.sites(i):
		var k := Land.kind_of(id)
		if k == "":
			ui.row("Участок %d" % (int(id.get_slice(".", 1)) + 1), "Свободен • " + String(PrivateIsles.SIZE_NAMES[PrivateIsles.row(id)[0]]), func() -> void: ui.push(Land.plot_name(id), _build.bind(id)), "строить")
		else:
			ui.row(String(Land.site(id)["name"]), String(Firm.KINDS[k]["name"]), func() -> void: ui.push(String(Land.site(id)["name"]), _firm.bind(id)), m(Firm.estimate(id)), GREEN)
	ui.section("Остров")
	var e := LineEdit.new()
	e.text = PrivateIsles.isle_name(i)
	e.max_length = 22
	ui.body.add_child(e)
	ui.button("Назвать остров", func() -> void:
		var t := e.text.strip_edges()
		if t.length() < 2:
			ui.act("Слишком короткое название.", "")
			return
		PrivateIsles.st()[i]["name"] = t
		ui.act("", "Остров назван: %s" % t), DARK)
	ui.button("Маршрут", func() -> void: ui.go_to(_pier(i), PrivateIsles.isle_name(i)), DARK)
	ui.button("Продать остров за %s…" % m(int(PrivateIsles.value(i) * 0.9)), func() -> void: ui.push("Продать?", _sell.bind(i)), RED)

func _sell(i: String) -> void:
	if not PrivateIsles.owned(i):
		ui.info("Остров продан.")
		return
	ui.info("Продать остров вместе со всем, что на нём построено?")
	ui.button("Да, продать", func() -> void:
		var e := PrivateIsles.sell(i)
		if e == "":
			ui.back()
		ui.act(e, "Остров продан"), RED)
	ui.button("Нет, оставить", func() -> void: ui.back(), DARK)

func _pier(i: String) -> Vector3:
	return Land.frame("%s.%d" % [i, PrivateIsles.sites(i).size() - 1]).origin
