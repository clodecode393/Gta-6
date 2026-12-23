class_name Progress
extends RefCounted
## Development of the character: experience and levels, eight skills that grow with use (or with the points of a
## new level) and really change the game, the reputation in the city, achievements, car collections and life paths.

const SKILLS := {
	"drive": ["Вождение", "сцепление шин +0,8 % и урон машине −4 % за уровень"],
	"stamina": ["Выносливость", "бег тратит силы на 6 % медленнее за уровень"],
	"strength": ["Сила", "удар сильнее на 8 % за уровень"],
	"shoot": ["Стрельба", "разброс меньше на 6 % за уровень"],
	"trade": ["Торговля", "цены −2 %, продажа машин +1,5 % за уровень"],
	"craft": ["Механика", "ремонт и тюнинг дешевле на 4 % за уровень"],
	"med": ["Медицина", "лечение сильнее на 8 % за уровень"],
	"pilot": ["Пилотирование", "урон вертолёту, самолёту и катеру −6 % за уровень"],
}
const SKILL_ORDER := ["drive", "stamina", "strength", "shoot", "trade", "craft", "med", "pilot"]
const SKILL_MAX := 10
const LEVEL_MAX := 60

static func st() -> Dictionary:
	return Game.life["prog"]

# ------------------------------------------------------------------ experience
static func xp() -> int:
	return int(st()["xp"])

## total experience needed for a level (level 1 = 0)
static func xp_for(level: int) -> int:
	return int(120.0 * pow(maxf(level - 1, 0.0), 1.55))

static func level() -> int:
	var x := xp()
	var l := 1
	while l < LEVEL_MAX and x >= xp_for(l + 1):
		l += 1
	return l

static func add_xp(amount: int, why := "") -> void:
	if amount <= 0:
		return
	var l0 := level()
	st()["xp"] = xp() + amount
	var l1 := level()
	if l1 > l0:
		var bonus := 0
		for l in range(l0 + 1, l1 + 1):
			bonus += 150 * l
			st()["points"] = int(st().get("points", 0)) + 1
		Bank.credit(bonus, "Бонус за уровень %d" % l1)
		PhoneData.note("progress", "Новый уровень: %d! +1 очко навыка, премия $%d. Распределите очко в приложении «Развитие»." % [l1, bonus])
		Audio.play("mission_pass", -8.0)
	if why != "":
		count("xp_" + why, amount)

# ------------------------------------------------------------------ skills
static func skill(id: String) -> float:
	return float((st()["skills"] as Dictionary).get(id, 0.0))

static func skill_level(id: String) -> int:
	return clampi(int(skill(id)), 0, SKILL_MAX)

## practice: the higher the skill, the slower it grows
static func train(id: String, amount: float) -> void:
	var s := skill(id)
	if s >= SKILL_MAX:
		return
	var n := minf(SKILL_MAX, s + amount / (1.0 + s * 0.6))
	(st()["skills"] as Dictionary)[id] = n
	if int(n) > int(s):
		PhoneData.note("progress", "Навык «%s» вырос до %d: %s" % [SKILLS[id][0], int(n), SKILLS[id][1]])
		Audio.play("notify", -6.0)

static func points() -> int:
	return int(st().get("points", 0))

static func spend_point(id: String) -> bool:
	if points() <= 0 or skill_level(id) >= SKILL_MAX:
		return false
	st()["points"] = points() - 1
	(st()["skills"] as Dictionary)[id] = minf(SKILL_MAX, floorf(skill(id)) + 1.0 + fmod(skill(id), 1.0) * 0.5)
	return true

# ------------------------------------------------------------------ reputation: -100 (feared) … 100 (loved)
static func reputation() -> int:
	return clampi(int(st()["rep"]), -100, 100)

static func add_rep(d: int) -> void:
	st()["rep"] = clampi(int(st()["rep"]) + d, -100, 100)

static func rep_text() -> String:
	var r := reputation()
	return "любимец города" if r >= 80 else ("уважаемый человек" if r >= 45 else ("доброе имя" if r >= 15 else ("обычный житель" if r > -15 else
		("сомнительная личность" if r > -45 else ("гроза района" if r > -80 else "враг города")))))

## wages: a good name earns a little more
static func pay_factor() -> float:
	return 1.1 if reputation() >= 60 else (1.05 if reputation() >= 30 else (0.95 if reputation() <= -45 else 1.0))

# ------------------------------------------------------------------ counters
static func count(key: String, n := 1) -> void:
	var c: Dictionary = st()["counters"]
	c[key] = int(c.get(key, 0)) + n

static func counter(key: String) -> int:
	return int((st()["counters"] as Dictionary).get(key, 0))

# ------------------------------------------------------------------ achievements
## id: [name, what to do, goal, value getter, reward $, reward xp]
static func defs() -> Array:
	return [
		["story_1", "С возвращением", "Пройдите первую миссию", 1, func() -> int: return Game.story_index, 200, 50],
		["story_10", "Компромат на миллион", "Пройдите первую главу", 10, func() -> int: return Game.story_index, 5000, 400],
		["story_20", "Город спит спокойно", "Пройдите весь сюжет", 20, func() -> int: return Game.story_index, 20000, 1500],
		["jobs_1", "Первая зарплата", "Выполните 1 рабочее задание", 1, _tasks, 100, 40],
		["jobs_25", "Трудяга", "Выполните 25 рабочих заданий", 25, _tasks, 2500, 300],
		["jobs_100", "Незаменимый", "Выполните 100 рабочих заданий", 100, _tasks, 15000, 1200],
		["jobs_all", "Мастер на все руки", "Попробуйте 8 профессий", 8, _professions, 5000, 400],
		["bank_10k", "Копилка", "$10 000 на счёте", 10000, func() -> int: return Bank.balance(), 300, 80],
		["bank_1m", "Миллион на счёте", "$1 000 000 на счёте", 1000000, func() -> int: return Bank.balance(), 25000, 1500],
		["worth_100k", "Встал на ноги", "Капитал $100 000", 100000, func() -> int: return Game.net_worth(), 2000, 200],
		["worth_5m", "Магнат", "Капитал $5 000 000", 5000000, func() -> int: return Game.net_worth(), 100000, 3000],
		["loan_done", "Чистая кредитная история", "Рейтинг 750", 750, func() -> int: return Bank.score(), 1500, 200],
		["car_1", "Свои колёса", "Купите или сохраните первую машину", 1, func() -> int: return Game.owned_vehicles.size(), 200, 60],
		["car_10", "Коллекционер", "10 разных моделей в гараже", 10, func() -> int: return CarMarket.models_owned(), 10000, 600],
		["car_25", "Музей на колёсах", "25 разных моделей в гараже", 25, func() -> int: return CarMarket.models_owned(), 50000, 2000],
		["car_deal", "Делец", "Продайте 5 машин", 5, func() -> int: return int(Game.life["market"]["sold"]), 3000, 250],
		["home_2", "Домовладелец", "Купите жильё", 2, func() -> int: return Estate.homes_owned(), 1000, 150],
		["home_5", "Рантье", "5 объектов недвижимости", 5, func() -> int: return Game.owned_properties.size(), 15000, 800],
		["tenant", "Арендодатель", "Сдайте жильё в аренду", 1, func() -> int: return counter("rented_out"), 500, 120],
		["furn", "Уют", "Поставьте 10 предметов мебели", 10, func() -> int: return counter("furniture"), 800, 150],
		["biz_1", "Предприниматель", "Купите первый бизнес", 1, func() -> int: return Business.owned().size(), 1000, 200],
		["biz_4", "Холдинг", "Управляйте 4 предприятиями", 4, func() -> int: return Business.owned().size(), 20000, 1200],
		["staff_10", "Работодатель", "10 сотрудников", 10, func() -> int: return Business.staff_total(), 5000, 400],
		["friend", "Лучший друг", "Дружба 80 с кем-нибудь", 80, _best_friend, 500, 200],
		["help_10", "Добрый самаритянин", "Помогите 10 людям на улице", 10, func() -> int: return counter("helped"), 2000, 300],
		["med_10", "Спаситель", "Вылечите 10 пациентов", 10, func() -> int: return counter("healed"), 2500, 300],
		["race_4", "Король улиц", "Выиграйте все уличные гонки", 4, func() -> int: return Game.races_won.size(), 5000, 500],
		["contest_3", "Чемпион", "Победите в 3 автосоревнованиях", 3, func() -> int: return counter("contest_won"), 4000, 400],
		["track_1", "Первый подиум", "Поднимитесь на подиум автодрома", 1, func() -> int: return int(Game.life["race"]["podiums"]), 1500, 150],
		["track_20", "Гонщик", "Выиграйте 20 гонок", 20, func() -> int: return int(Game.life["race"]["wins"]), 40000, 1200],
		["cup_1", "Обладатель кубка", "Выиграйте чемпионат", 1, _cups, 25000, 800],
		["cup_6", "Легенда автоспорта", "Выиграйте все шесть кубков", 6, _cups, 1000000, 5000],
		["medals_6", "Золотой круг", "6 золотых медалей в гонках на время", 6, _golds, 30000, 1000],
		["tester", "Испытатель", "Испытайте на полигоне 5 машин или настроек", 5, func() -> int: return (Game.life["race"]["tests"] as Array).size(), 5000, 300],
		["firm_1", "Открытие", "Постройте отель, торговый центр, музей или парк", 1, func() -> int: return Firm.owned().size(), 5000, 300],
		["firm_10", "Строитель империи", "Управляйте 10 крупными предприятиями", 10, func() -> int: return Firm.owned().size(), 250000, 3000],
		["line_5", "Крылья империи", "5 самолётов вашей авиакомпании на линиях", 5, func() -> int: return (Wings.fleet() if Wings.founded() else []).filter(func(u: Dictionary) -> bool: return not (u["line"] as Array).is_empty()).size(), 300000, 2500],
		["jet_1", "Свой борт", "Купите частный самолёт", 1, func() -> int: return Wings.jets().size(), 50000, 700],
		["jet_fly", "Выше облаков", "Слетайте на своём самолёте 5 раз", 5, _jet_flights, 80000, 900],
		["heli_1", "Вертикальный взлёт", "Откройте вертолётную компанию и купите вертолёт", 1, func() -> int: return Rotor.units().size() if Rotor.founded() else 0, 15000, 400],
		["heli_roofs", "Крыши мира", "Арендуйте 4 площадки на небоскрёбах", 4, func() -> int: return (Rotor.st()["roofs"] as Dictionary).size() if Rotor.founded() else 0, 60000, 900],
		["rescued_5", "Ангел-хранитель", "Спасите 5 человек на вертолёте", 5, func() -> int: return counter("rescued"), 12000, 700],
		["isle_1", "Свой остров", "Купите частный остров", 1, func() -> int: return PrivateIsles.st().size(), 50000, 800],
		["isle_4", "Архипелаг", "Купите все четыре частных острова", 4, func() -> int: return PrivateIsles.st().size(), 500000, 4000],
		["museum_20", "Хранитель", "20 машин в залах вашего музея", 20, _exhibits, 40000, 900],
		["rides_6", "Без страха", "Прокатитесь на аттракционах 6 раз", 6, func() -> int: return counter("rides"), 600, 150],
		["top_1", "Номер один", "Обгоните все компании города", 1, func() -> int: return int(bool(Firm.ranking()[0][2])), 1000000, 5000],
		["auc_3", "Ваша, продано!", "Выиграйте 3 лота на аукционе", 3, func() -> int: return counter("auc_won"), 8000, 400],
		["works_5", "Творец", "Выпустите 5 фильмов, продуктов, коллекций или открытий", 5, func() -> int: return counter("works"), 60000, 1200],
		["tech_all", "Гений века", "Сделайте все открытия исследовательского центра", Works.TREE.size(), func() -> int: return Works.techs().size(), 2000000, 6000],
		["roles_3", "Восходящая звезда", "Сыграйте в кино 3 раза", 3, func() -> int: return counter("roles"), 5000, 300],
		["lessons_5", "Вечный студент", "Пройдите 5 занятий в своём университете", 5, func() -> int: return counter("lessons"), 3000, 300],
		["sea_1", "Билет на море", "Проплывите 3 раза на пароме или лайнере", 3, func() -> int: return counter("voyages"), 1000, 200],
		["ships_1", "Судовладелец", "Купите свой корабль", 1, func() -> int: return counter("ships"), 25000, 800],
		["ships_6", "Адмирал", "Соберите флот из 6 кораблей", 6, func() -> int: return Fleet.fleet().size() + Fleet.yachts().size(), 400000, 3500],
		["crane_20", "Рука крановщика", "Поставьте на грузовики 20 контейнеров", 20, func() -> int: return counter("containers"), 10000, 700],
		["cargo_1000", "Морская торговля", "Проведите через порт 1000 контейнеров", 1000, func() -> int: return counter("cargo"), 250000, 3000],
		["regatta_3", "Победитель регат", "Выиграйте 3 регаты", 3, func() -> int: return counter("regatta_won"), 20000, 900],
		["rail_5", "Пассажир «Молнии»", "Проедьте 5 перегонов на скоростном поезде", 5, func() -> int: return counter("rail_legs"), 1000, 200],
		["rail_own", "Железный король", "Купите свой поезд", 1, func() -> int: return counter("trains"), 30000, 900],
		["rail_drive", "Точно по расписанию", "Проведите поезд на пять звёзд 3 раза", 3, func() -> int: return counter("rail_perfect"), 15000, 900],
		["bus_own", "Свой маршрут", "Откройте автобусную линию", 1, func() -> int: return counter("bus_lines"), 40000, 700],
		["cargo_own", "Своя колонна", "Соберите десять грузовиков", 10, func() -> int: return Haul.trucks().size(), 60000, 900],
		["cargo_runs", "Дальнобойщик", "Выполните 100 грузовых рейсов", 100, func() -> int: return counter("cargo_runs"), 80000, 1200],
		["cargo_me", "Сам себе водитель", "Отвезите 5 грузов сами на своём грузовике", 5, func() -> int: return counter("cargo_me"), 25000, 700],
		["cargo_air", "Небесный грузчик", "Купите грузовой самолёт", 1, func() -> int: return Haul.planes().size(), 100000, 1200],
		["bus_ride", "Пассажир", "Проедьте 10 остановок на автобусе", 10, func() -> int: return counter("bus_stops"), 5000, 400],
		["rescue_5", "Герой города", "Помогите на пяти вызовах спасателей своими руками", 5, func() -> int: return counter("rescues"), 15000, 800],
		["rescue_own", "Служба спасения", "Соберите десять спасательных машин", 10, func() -> int: return Rescue.units().size(), 200000, 2500],
		["rescue_100", "Сто спасённых", "Ваша служба спасла сто человек", 100, func() -> int: return int(Rescue.co().get("saved", 0)) if Rescue.founded() else 0, 300000, 3500],
		["machines_10", "Мастер машин", "Выполните десять заказов на строительной технике", 10, func() -> int: return counter("machine_jobs"), 25000, 900],
		["places_30", "Весь мир", "Найдите все интересные места пяти регионов", 30, func() -> int: return counter("places_seen"), 2000000, 8000],
		["region_5", "Гордость страны", "Доведите один регион до высшего уровня", 5, func() -> int: return Regions.ORDER.reduce(func(a: int, r: String) -> int: return maxi(a, Regions.lv(r)), 0), 1000000, 5000],
		["corp", "Под одним именем", "Создайте корпорацию", 1, func() -> int: return 1 if Corp.has() else 0, 300000, 2500],
		["corp_far", "По всему миру", "Откройте девять филиалов за границей", 9, func() -> int: return (Corp.st()["far"] as Dictionary).size() if Corp.has() else 0, 3000000, 9000],
		["tower_60", "До облаков", "Постройте небоскрёб выше шестидесяти этажей", 60, func() -> int: return Land.of_kind("tower").reduce(func(a: int, i: String) -> int: return maxi(a, Tower.floors(Land.site(i))), 0), 2000000, 6000],
		["fests", "Душа компании", "Побывайте на пяти праздниках", 5, func() -> int: return counter("fests"), 60000, 900],
		["photos", "Фотоальбом", "Сделайте двадцать снимков", 20, func() -> int: return counter("photos"), 15000, 500],
		["sights", "Объектив мира", "Снимите все тридцать мест", 30, func() -> int: return counter("sights_shot"), 400000, 5000],
		["energo_7", "Свет для всех", "Подключите к своей сети всех: регионы, город и компании", 7, func() -> int: return (Energo.st()["lines"] as Dictionary).size() if Energo.has() else 0, 1500000, 6000],
		["energo_fix", "Искры не страшны", "Почините пять подстанций своими руками", 5, func() -> int: return counter("energo_fixed"), 120000, 1200],
		["coast_6", "Морской фасад", "Постройте всё побережье своего города", 7, func() -> int: return Coast.ORDER.reduce(func(a: int, x: String) -> int: return a + (1 if Coast.lv(x) > 0 else 0), 0) if OwnCity.has() else 0, 500000, 3000],
		["rival_1", "Поглощение", "Купите компанию конкурента", 1, func() -> int: return counter("rivals_bought"), 500000, 3000],
		["park_5", "Фотограф природы", "Снимите всех зверей национального парка", 5, func() -> int: return counter("park_photos"), 200000, 1500],
		["park_3", "По всем тропам", "Пройдите все тропы парка", 3, func() -> int: return (NatPark.st()["best"] as Dictionary).size() if NatPark.has() else 0, 200000, 1500],
		["resort_27", "Рай на земле", "Все постройки курорта третьего уровня", 27, func() -> int: return Resort.ORDER.reduce(func(a: int, x: String) -> int: return a + Resort.lv(x), 0) if Resort.has() else 0, 2000000, 8000],
		["manor_8", "Дом мечты", "Умный особняк со всеми улучшениями", 8, func() -> int: return (Manor.st()["parts"] as Array).size() if Manor.has() else 0, 500000, 3000],
		["manor_p", "Душа компании", "Пять вечеров с гостями в особняке", 5, func() -> int: return counter("manor_parties"), 100000, 1000],
		["expo_6", "Человек-праздник", "Проведите 10 выставок", 10, func() -> int: return counter("expo_events"), 500000, 3000],
		["atl_kinds", "Суша, вода и небо", "Нарисуйте мотоцикл, автобус, грузовик, самолёт, катер и яхту", 6, func() -> int: return Atelier.models().reduce(func(a: Dictionary, m: Dictionary) -> Dictionary: return a.merged({m["kind"]: 1}), {}).size() if Atelier.has() else 0, 1000000, 5000],
		["robo_6", "Завод без людей", "Шесть линий на заводе роботов", 6, func() -> int: return Robo.lines().size() if Robo.has() else 0, 1000000, 5000],
		["robo_qc", "Острый глаз", "Пять смен за столом контроля качества", 5, func() -> int: return counter("robo_checks"), 50000, 600],
		["ski_5", "Золотой склон", "Золотые медали на всех пяти трассах", 5, func() -> int: return counter("ski_gold"), 1000000, 5000],
		["ski_air", "Человек-птица", "20 больших прыжков на лыжах", 20, func() -> int: return counter("ski_air"), 200000, 1500],
		["under_8", "До самого дна", "Постройте 8 уровней подземного города", 8, func() -> int: return counter("under_levels"), 1500000, 5000],
		["space_1", "Поехали!", "Запустите первую ракету", 1, func() -> int: return counter("launches"), 250000, 1500],
		["space_20", "Главный конструктор", "20 удачных пусков", 20, func() -> int: return counter("launches"), 2000000, 6000],
		["space_moon", "На Луне", "Отправьте экспедицию на Луну", 1, func() -> int: return counter("moon"), 5000000, 8000],
		["space_st", "Вид сверху", "Побывайте на орбитальной станции", 1, func() -> int: return counter("orbit"), 500000, 2000],
		["town_600", "Отец города", "Пусть в вашем городе живёт 600 человек", 600, func() -> int: return OwnCity.best_pop() if OwnCity.has() else 0, 400000, 2500],
		["town_8000", "Большие планы", "8000 жителей в вашем городе", 8000, func() -> int: return OwnCity.best_pop() if OwnCity.has() else 0, 3000000, 8000],
		["town_blocks", "Градостроитель", "Постройте 40 кварталов в своём городе", 40, func() -> int: return counter("city_blocks"), 1000000, 5000],
		["robo_10", "Без водителя", "Соберите парк из десяти роботакси", 10, func() -> int: return Transit.robos().size(), 100000, 1500],
		["metro_3", "Хозяин подземки", "Возьмите все линии метро", WorldGen.METRO_LINES.size(), func() -> int: return Rail.metro().size(), 300000, 3000],
		["hoops", "Снайпер под кольцом", "15 очков в баскетболе", 15, func() -> int: return best("basket"), 500, 120],
		["goals", "Бомбардир", "5 голов из 5 пенальти", 5, func() -> int: return best("penalty"), 500, 120],
		["fish", "Рыбак", "Поймайте 10 рыб", 10, func() -> int: return counter("fish"), 800, 150],
		["bowl", "Страйк!", "120 очков в боулинге", 120, func() -> int: return best("bowling"), 600, 150],
		["gym", "Атлет", "Сила 5", 5, func() -> int: return skill_level("strength"), 600, 150],
		["cafe", "Гурман", "Поешьте в 6 разных заведениях", 6, func() -> int: return places("ate"), 400, 100],
		["shells", "Ловец ракушек", "Найдите 15 ракушек", 15, func() -> int: return Game.collectibles.size(), 5000, 400],
		["stunt", "Каскадёр", "5 трюков-прыжков", 5, func() -> int: return Game.stunts_done.size(), 2000, 250],
		["km_100", "Дальнобой", "Проедьте 100 км", 100, func() -> int: return int(float(Game.stats["distance_driven"]) / 1000.0), 1500, 250],
		["walk_20", "Пешеход", "Пройдите 20 км пешком", 20, func() -> int: return int(float(Game.stats["distance_walked"]) / 1000.0), 1000, 200],
		["season", "Круглый год", "Застаньте все 4 времени года", 4, func() -> int: return places("season"), 1000, 250],
		["skill_10", "Предел", "Доведите навык до 10", 10, _best_skill, 5000, 600],
	]

static func _jet_flights() -> int:
	var n := 0
	for j: Dictionary in Wings.jets():
		n += int(j["n"])
	return n

static func _exhibits() -> int:
	var n := 0
	for id: String in Firm.owned():
		if Land.kind_of(id) == "museum":
			n = maxi(n, Firm.shown(Firm.rec(id)).size())
	return n

static func _cups() -> int:
	var n := 0
	for p in (Game.life["race"]["cups"] as Dictionary).values():
		n += int(int(p) == 1)
	return n

static func _golds() -> int:
	var n := 0
	for p in (Game.life["race"]["medals"] as Dictionary).values():
		n += int(int(p) == 3)
	return n

static func _tasks() -> int:
	var t := 0
	for j in Game.job_stats.values():
		t += int(j.get("tasks", 0))
	return t

static func _professions() -> int:
	var t := 0
	for j in Game.job_stats.values():
		t += int(int(j.get("tasks", 0)) > 0)
	return t

static func _best_friend() -> int:
	var b := 0
	for f in PhoneData.FRIENDS:
		b = maxi(b, PhoneData.friendship(f))
	return b

static func _best_skill() -> int:
	var b := 0
	for s in SKILL_ORDER:
		b = maxi(b, skill_level(s))
	return b

## best result in a game or contest
static func best(id: String) -> int:
	return int((Game.life["fun"]["records"] as Dictionary).get(id, 0))

static func record(id: String, v: int) -> bool:
	if v <= best(id):
		return false
	(Game.life["fun"]["records"] as Dictionary)[id] = v
	return true

## different places / seasons / … seen: a set kept in the counters as "set:key:item"
static func visit(key: String, item: String) -> void:
	(st()["counters"] as Dictionary)["set:%s:%s" % [key, item]] = 1

static func places(key: String) -> int:
	var n := 0
	for k in (st()["counters"] as Dictionary).keys():
		n += int(String(k).begins_with("set:%s:" % key))
	return n

static func has_ach(id: String) -> bool:
	return (st()["ach"] as Dictionary).has(id)

static func check_achievements() -> int:
	var got := 0
	for a in defs():
		if has_ach(String(a[0])):
			continue
		if int((a[4] as Callable).call()) >= int(a[3]):
			(st()["ach"] as Dictionary)[String(a[0])] = Game.day
			got += 1
			Game.achievement.emit(String(a[1]), String(a[2]))
			Bank.credit(int(a[5]), "Достижение: " + String(a[1]))
			PhoneData.note("progress", "Достижение «%s»: %s. Награда $%d и %d опыта." % [a[1], a[2], int(a[5]), int(a[6])], true)
			add_xp(int(a[6]))
	return got

# ------------------------------------------------------------------ life paths
## id: [name, text, perk when finished, steps [[what, goal, getter], ...], reward $]
static func paths() -> Dictionary:
	return {
		"worker": ["Труженик", "Честный труд: от стажёра до мастера", "Зарплата на 15 % выше", [
			["Рабочих заданий", 5, _tasks], ["Рабочих заданий", 20, _tasks], ["Разных профессий", 5, _professions], ["Рабочих заданий", 50, _tasks], ["Уровень «Мастер» в одной профессии", 5, _best_job]], 30000],
		"business": ["Бизнесмен", "Своё дело, сотрудники, прибыль", "Прибыль бизнеса на 15 % выше", [
			["Предприятий", 1, func() -> int: return Business.owned().size()], ["Сотрудников", 5, func() -> int: return Business.staff_total()],
			["Предприятий", 3, func() -> int: return Business.owned().size()], ["Прибыли за всё время, $", 50000, func() -> int: return counter("biz_profit")],
			["Капитал, $", 1000000, func() -> int: return Game.net_worth()]], 60000],
		"racer": ["Гонщик", "Скорость, трюки и победы", "Тюнинг на 20 % дешевле", [
			["Выиграно гонок", 1, func() -> int: return Game.races_won.size()], ["Трюков-прыжков", 3, func() -> int: return Game.stunts_done.size()],
			["Побед в автосоревнованиях", 2, func() -> int: return counter("contest_won")], ["Навык «Вождение»", 4, func() -> int: return skill_level("drive")],
			["Выиграно гонок", 4, func() -> int: return Game.races_won.size()]], 30000],
		"hero": ["Защитник города", "Полиция, медицина, помощь людям", "Больница и страховка бесплатно", [
			["Помощи людям", 3, func() -> int: return counter("helped")], ["Заданий в полиции", 4, func() -> int: return _job_tasks("police")],
			["Спасённых пациентов", 6, func() -> int: return counter("healed")], ["Репутация", 45, reputation], ["Помощи людям", 12, func() -> int: return counter("helped")]], 30000],
		"crime": ["Вольная жизнь", "Угоны, погони и лёгкие деньги", "Адвокат: залог вдвое дешевле", [
			["Угнано машин", 5, func() -> int: return int(Game.stats["cars_stolen"])], ["Розыск, звёзд", 3, func() -> int: return int(Game.stats["wanted_max"])],
			["Ушли от полиции, раз", 5, func() -> int: return counter("escaped")], ["Угнано машин", 25, func() -> int: return int(Game.stats["cars_stolen"])],
			["Розыск, звёзд", 5, func() -> int: return int(Game.stats["wanted_max"])]], 25000],
		"collector": ["Ценитель", "Коллекция машин и красивый дом", "Продажа машин на 10 % дороже", [
			["Моделей в гараже", 3, func() -> int: return CarMarket.models_owned()], ["Предметов мебели", 8, func() -> int: return counter("furniture")],
			["Моделей в гараже", 10, func() -> int: return CarMarket.models_owned()], ["Ракушек", 10, func() -> int: return Game.collectibles.size()],
			["Моделей в гараже", 20, func() -> int: return CarMarket.models_owned()]], 50000],
	}

static func _best_job() -> int:
	var b := 0
	for id in Game.job_stats.keys():
		if Jobs.DEFS.has(id):
			b = maxi(b, Jobs.level(String(id)) + 1)
	return b

static func _job_tasks(id: String) -> int:
	return int((Game.job_stats.get(id, {}) as Dictionary).get("tasks", 0))

static func path() -> String:
	return String(st()["path"])

static func has_perk(id: String) -> bool:
	return id in (st()["rewards"] as Array)

static func choose_path(id: String) -> void:
	st()["path"] = id
	st()["path_step"] = 0
	_check_path()

static func _check_path() -> void:
	var p := path()
	if p == "" or not paths().has(p) or has_perk(p):
		return
	var def: Array = paths()[p]
	var steps: Array = def[3]
	while int(st()["path_step"]) < steps.size():
		var s: Array = steps[int(st()["path_step"])]
		if int((s[2] as Callable).call()) < int(s[1]):
			return
		st()["path_step"] = int(st()["path_step"]) + 1
		var n := int(st()["path_step"])
		add_xp(100 * n)
		if n < steps.size():
			PhoneData.note("progress", "Путь «%s»: шаг %d из %d пройден." % [def[0], n, steps.size()])
	(st()["rewards"] as Array).append(p)
	Bank.credit(int(def[4]), "Путь «%s» пройден" % def[0])
	PhoneData.note("progress", "Путь «%s» пройден! Награда $%d, навсегда: %s." % [def[0], int(def[4]), String(def[2]).to_lower()])
	Game.achievement.emit("Путь: " + String(def[0]), String(def[2]))

## wealth in words: the player sees that he is getting richer
static func wealth_text() -> String:
	var w := Game.net_worth()
	for t in [[10000000, "мультимиллионер"], [1000000, "миллионер"], [300000, "богач"], [80000, "состоятельный"], [20000, "средний класс"], [5000, "стоит на ногах"]]:
		if w >= int(t[0]):
			return String(t[1])
	return "начинающий"

## every model of a make in the garage: a bonus, once for each make
static func check_brands() -> void:
	var mine := CarMarket.brands_owned()
	if mine.is_empty():
		return
	var all := CarMarket.brand_sizes()
	for b in mine:
		if int(all.get(b, 0)) > 0 and (mine[b] as Dictionary).size() >= int(all[b]) and not b in st()["brands"]:
			(st()["brands"] as Array).append(b)
			Bank.credit(10000, "Коллекция «%s» собрана" % b)
			add_xp(400, "collection")
			PhoneData.note("progress", "Коллекция «%s» собрана полностью: +$10 000 и 400 опыта." % b, true)
			Game.achievement.emit("Коллекция: " + String(b), "Все модели марки в гараже")

static func check() -> void:
	check_achievements()
	check_brands()
	_check_path()
