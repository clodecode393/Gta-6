class_name PhoneApps
extends RefCounted
## The service apps of the smartphone: bank, work, cars, real estate, businesses, development, city, free time,
## news, statistics. Every button here really does the thing; PhoneUI only draws the pages.

var ui: PhoneUI
var world: GameWorld

func open(id: String) -> void:
	match id:
		"bank": ui.push("Банк", _bank)
		"jobs": ui.push("Работа", _jobs)
		"cars": ui.push("Авто", _cars)
		"empire": PhoneEmpire.open(ui, world)
		"firm": PhoneFirms.open(ui, world)
		"race": PhoneRace.open(ui, world)
		"air": AirPanel.open(world, Air.nearest(world.map_pos()), "buy" if Air.next_ticket().is_empty() else "mine", {}, true)
		"estate": ui.push("Жильё", _estate)
		"biz": ui.push("Бизнес", _biz)
		"progress": ui.push("Развитие", _progress)
		"city": ui.push("Город", _city)
		"fun": ui.push("Отдых", _fun)
		"news": ui.push("Новости", _news)
		"stats": ui.push("Статистика", _stats)
		"trips": ui.push("Поездки", Late.of("PhoneTrips").at(ui, world).home)
		"camera": ui.push("Камера", Late.of("PhoneTrips").at(ui, world).camera)

## straight to one page of an app: a business, a home, a car
func open_page(app: String, arg: String) -> void:
	match app:
		"biz":
			if arg in Game.owned_properties:
				ui.push(Business.title(arg), _biz_page.bind(arg))
			else:
				ui.push(Business.title(arg), _biz_offer.bind(arg))
		"estate":
			var nm := String(PropertyCatalog.info(arg).get("name", arg))
			ui.push(nm, _home_page.bind(arg) if Game.has_property(arg) else _estate_offer.bind(arg))
		"cars": ui.push(CarMarket.title(Game.get_owned_vehicle(int(arg))), _car.bind(int(arg)))
		"empire": PhoneEmpire.open_page(arg)
		"firm": PhoneFirms.open_page(arg)

static func m(n: int) -> String:
	return ("−$" if n < 0 else "$") + Life.fmt(absi(n))

const DARK := Color(0.16, 0.18, 0.25)
const GREEN := Color(0.13, 0.42, 0.24)
const RED := Color(0.45, 0.14, 0.17)

# ================================================================== bank
func _bank() -> void:
	ui.info(m(Bank.balance()), 38, UIStyle.MONEY)
	ui.info("Счёт %s   •   наличные %s" % [Bank.st()["acc"], m(Game.money)], 15, Color(0.7, 0.74, 0.82))
	ui.info("Капитал: %s — %s" % [m(Game.net_worth()), Progress.wealth_text()], 15, Color(0.7, 0.74, 0.82))
	ui.row("Перевод", "Друзьям и на другие счета", func() -> void: ui.push("Перевод", _transfer))
	ui.row("Карта: %s" % Bank.card()["name"], "Лимит банкомата %s в день" % m(int(Bank.card()["atm"])), func() -> void: ui.push("Карты", _cards), "заблокирована" if not Bank.card_ok() else "")
	ui.row("Кредиты", "Долг %s • платёж в день %s" % [m(Bank.debt_total()), m(Bank.daily_payment())] if Bank.debt_total() > 0 else "Доступно до %s" % m(Bank.credit_limit()), func() -> void: ui.push("Кредиты", _loans))
	ui.row("Вклады", "Открыто: %d" % Bank.deposits().size(), func() -> void: ui.push("Вклады", _deposits))
	ui.row("Ближайший банкомат", "Снять или внести наличные", func() -> void:
		var a := ui.nearest_poi("atm")
		if not a.is_empty():
			ui.go_to(a["pos"], "Банкомат"))
	ui.section("Последние операции")
	if Game.transactions.is_empty():
		ui.info("Операций ещё не было.")
	for t in Game.transactions.slice(0, 25):
		var a := int(t["a"])
		ui.info("%s%s  %s  (%s, %s)" % ["+" if a > 0 else "−", "$" + Life.fmt(absi(a)), t["r"], "счёт" if String(t.get("w", "c")) == "b" else "наличные", PhoneData.when_text(int(t["d"]), float(t["t"]))], 15,
			UIStyle.MONEY if a > 0 else Color(0.85, 0.75, 0.75))

func _transfer() -> void:
	ui.info("На счёте %s" % m(Bank.balance()), 20, UIStyle.MONEY)
	ui.section("Кому")
	for f in PhoneData.FRIENDS:
		var who: String = f
		ui.row(PhoneData.name_of(who), "Дружба %d%%" % PhoneData.friendship(who), func() -> void: ui.push("Перевод: " + PhoneData.name_of(who), _transfer_to.bind(who)))
	ui.row("Благотворительный фонд", "Помощь городу поднимает репутацию", func() -> void: ui.push("Фонд", _transfer_to.bind("fund")))

func _transfer_to(who: String) -> void:
	var top := mini(Bank.balance(), 100000)
	ui.info("На счёте %s" % m(Bank.balance()), 20, UIStyle.MONEY)
	if top < 10:
		ui.info("На счёте нет денег. Внесите наличные в банкомате.")
	ui.amount("Сумма", top, 10, 100, "Перевести", func(sum: int) -> String:
		var nm := "Благотворительный фонд" if who == "fund" else PhoneData.name_of(who)
		var e := Bank.transfer(sum, nm)
		if e == "":
			if who == "fund":
				Progress.add_rep(clampi(sum / 500, 1 if sum >= 100 else 0, 8))
				Progress.count("charity", sum)
			else:
				PhoneData.befriend(who, clampi(sum / 100, 1 if sum >= 50 else 0, 10))
				PhoneData.message(who, "Ого, $%s! Спасибо, это очень кстати." % Life.fmt(sum))
		return e, "Переведено", 10)

func _cards() -> void:
	ui.gauge("Снято сегодня в банкоматах", int(Bank.card()["atm"]) - Bank.atm_left(), int(Bank.card()["atm"]), Color(0.4, 0.75, 1.0), "осталось " + m(Bank.atm_left()))
	for c in Bank.CARD_ORDER:
		var id: String = c
		var d: Dictionary = Bank.CARDS[id]
		var mine := String(Bank.st()["card"]) == id
		ui.row(String(d["name"]), "Лимит %s в день • комиссия %.1f %% • кэшбэк %.1f %%%s" % [m(int(d["atm"])), float(d["fee"]) * 100.0, float(d["back"]) * 100.0,
			"" if int(d["need"]) <= 0 else " • капитал от " + m(int(d["need"]))], func() -> void: ui.act(Bank.order_card(id), "Новая карта готова и уже в телефоне"),
			"ваша" if mine else (m(int(d["price"])) if int(d["price"]) > 0 else "бесплатно"), GREEN if mine else DARK, not mine)
	ui.button("Разблокировать карту" if not Bank.card_ok() else "Заблокировать карту", func() -> void:
		Bank.st()["frozen"] = Bank.card_ok()
		ui.toast("Карта заблокирована: покупки только за наличные" if not Bank.card_ok() else "Карта снова работает")
		ui.refresh(), RED if Bank.card_ok() else GREEN)
	ui.row("Сначала платить картой", "", func() -> void:
		Bank.st()["card_first"] = not bool(Bank.st()["card_first"])
		ui.refresh(), "ВКЛ" if bool(Bank.st()["card_first"]) else "ВЫКЛ")

func _loans() -> void:
	ui.gauge("Кредитный рейтинг: " + Bank.score_text(), Bank.score() - 300, 550, Color(0.5, 0.85, 0.45), str(Bank.score()))
	for l in Bank.loans():
		var loan: Dictionary = l
		ui.section(String(l["name"]))
		ui.info("Осталось %s • платёж в день %s%s" % [m(int(l["left"])), m(int(l["daily"])), " • ПРОСРОЧЕН %d дн." % int(l["over"]) if int(l["over"]) > 0 else ""], 16,
			Color(1.0, 0.55, 0.5) if int(l["over"]) > 0 else Color(0.85, 0.87, 0.92))
		ui.amount("Погасить досрочно", mini(int(l["left"]), Bank.balance()), 10, mini(int(l["left"]), Bank.balance()), "Погасить", func(s: int) -> String: return Bank.repay(loan, s), "Платёж принят")
	ui.section("Новый кредит")
	var lim := Bank.credit_limit()
	if lim < 500:
		ui.info("Сейчас банк не даёт кредит: поднимите рейтинг и доход, погасите долги.")
		return
	ui.info("Доступно до %s. Платёж списывается каждый день в полночь." % m(lim))
	for k in Bank.LOAN_TERMS.size():
		var t: Array = Bank.LOAN_TERMS[k]
		var kk := k
		ui.amount("%d дней, переплата %d %%" % [int(t[0]), int(float(t[1]) * 100)], lim, 500, mini(lim, 5000), "Взять на %d дней" % int(t[0]), func(s: int) -> String: return Bank.take_loan(s, kk), "Кредит на счёте", 500)

func _deposits() -> void:
	for d in Bank.deposits():
		var dep: Dictionary = d
		ui.row("%s на %d дн." % [m(int(d["sum"])), int(d["days"])], "Осталось дней: %d • вернётся %s" % [int(d["left"]), m(Bank.deposit_payout(d))], func() -> void:
			Bank.close_deposit(dep)
			ui.act("", "Вклад закрыт без процентов"), "закрыть")
	ui.info("Деньги лежат весь срок, проценты — в конце. Досрочно возвращается только сумма вклада.", 15, Color(0.7, 0.74, 0.82))
	for days: int in [3, 7, 14]:
		var dd := days
		var rate := Bank.DEPOSIT_RATE * (1.0 + days / 30.0) * days * 100.0
		ui.amount("%d дн., +%.1f %%" % [days, rate], Bank.balance(), 100, mini(Bank.balance(), 1000), "Открыть на %d дн." % days, func(s: int) -> String: return Bank.open_deposit(s, dd), "Вклад открыт", 100)

# ================================================================== work
func _jobs() -> void:
	if world.jobs.job != "":
		ui.row("Смена: " + String(Jobs.DEFS[world.jobs.job]["name"]), "Заработано %s, заданий %d" % [m(int(world.jobs.shift.get("earned", 0))), int(world.jobs.shift.get("done", 0))], func() -> void:
			world.jobs.end_job("Смена завершена")
			ui.refresh(), "закончить", RED)
	var o := world.life.order
	if not o.is_empty():
		ui.row("Заказ: " + String(Jobs.DEFS[o["job"]]["name"]), "Осталось заданий: %d • премия %s" % [int(o["left"]), m(int(o["bonus"]))], func() -> void: _go_job(String(o["job"])), "GPS", GREEN)
	ui.section("Заказы с премией")
	var orders: Array = PhoneData.st()["orders"]
	if orders.is_empty():
		ui.info("Новых заказов нет.")
	for x in orders:
		var od: Dictionary = x
		ui.row("%s × %d" % [Jobs.DEFS[od["job"]]["name"], int(od["n"])], "до %s" % PhoneData.time_text(fmod(float(od["until"]), 24.0)), func() -> void:
			world.life.accept_order(od)
			ui.toast("Заказ принят")
			ui.refresh(), "+" + m(int(od["bonus"])))
	ui.button("Попросить заказ", func() -> void:
		world.life._new_order()
		ui.refresh(), DARK, orders.size() < 6)
	ui.section("Профессии")
	for id in Jobs.ORDER:
		var j: String = id
		var st := Jobs.stats(j)
		ui.row(String(Jobs.DEFS[j]["name"]), "%s • заданий %d • %s" % [Jobs.LEVELS[Jobs.level(j)], int(st["tasks"]), m(int(st["earned"]))], func() -> void: _go_job(j), "GPS")
	ui.section("Сюжет")
	ui.row("Миссии", "Пройдено %d из %d" % [Game.story_index, MissionManager.STORY.size()], func() -> void: ui.push("Миссии", _missions))

func _go_job(id: String) -> void:
	var p := world.jobs.start_poi(id)
	if not p.is_empty():
		ui.go_to(p["pos"], "Работа: " + String(Jobs.DEFS[id]["name"]))

func _missions() -> void:
	for i in MissionManager.STORY.size():
		var s: Dictionary = MissionManager.STORY[i]
		var cur := i == Game.story_index
		ui.row("%d. %s" % [i + 1, s["title"] if i <= Game.story_index else "???"], "", func() -> void: ui.go_to(world.missions.giver_pos(String(s["giver"])), String(s["title"])),
			"✓" if i < Game.story_index else ("GPS" if cur else ""), GREEN if i < Game.story_index else (Color(0.4, 0.3, 0.08) if cur else DARK), cur)

# ================================================================== cars
func _cars() -> void:
	ui.info("Машин: %d • моделей: %d • стоимость коллекции %s" % [Game.owned_vehicles.size(), CarMarket.models_owned(), m(CarMarket.collection_value())], 16)
	ui.row("Объявления", "Частные продавцы: дешевле, но проверяйте", func() -> void: ui.push("Объявления", _ads), "%d" % CarMarket.ads().size())
	ui.row("Площадка Сэла", "Подержанные машины с пробегом", func() -> void: ui.push("У Сэла", _lot), "%d" % CarMarket.lot().size())
	ui.row("Коллекция", "Модели по маркам", func() -> void: ui.push("Коллекция", _collection))
	var pv := world.player.vehicle
	if pv != null:
		ui.row("Вы за рулём: " + pv.display_name() if pv.has_method("display_name") else "Вы за рулём: " + String(pv.spec["name"]), "Скорость до %d км/ч • шины %s" % [int(pv.spec["top"]), Season.TYRES.get(String(pv.upgrades.get("tyres", "road")), "дорожные")], func() -> void: pass)
	ui.section("Мои машины")
	if Game.owned_vehicles.is_empty():
		ui.info("Своих машин пока нет. Купите в салоне, у Сэла или по объявлению — или поставьте найденную в свой гараж.")
	for v in Game.owned_vehicles:
		var rec: Dictionary = v
		var out: Variant = world.spawner.owned_spawned.get(int(v["id"]))
		var place := "в городе" if is_instance_valid(out) else CarMarket.place_name(String(v.get("garage", "")))
		ui.row(CarMarket.title(v), "%s • %s • %s" % [place, CarMarket.condition_text(CarMarket.condition(v)), "продаётся" if not CarMarket.sale_of(int(v["id"])).is_empty() else v.get("plate", "")],
			func() -> void: ui.push(CarMarket.title(rec), _car.bind(int(rec["id"]))), m(CarMarket.value(v)))

func _car(id: int) -> void:
	world.spawner.save_owned_state()
	var rec := Game.get_owned_vehicle(id)
	if rec.is_empty():
		ui.info("Этой машины у вас больше нет.")
		return
	var sp := VehicleCatalog.spec(String(rec["model"]))
	var kind := String(sp["kind"])
	ui.gauge("Состояние: " + CarMarket.condition_text(CarMarket.condition(rec)), CarMarket.condition(rec), 1.0, Color(0.5, 0.85, 0.45), "%d%%" % int(CarMarket.condition(rec) * 100))
	ui.info("Пробег %s км • до %d км/ч • номер %s\nРыночная цена: %s" % [Life.fmt(int(CarMarket.km_of(rec))), int(sp["top"]), rec.get("plate", "—"), m(CarMarket.value(rec))], 16)
	var u: Dictionary = rec.get("upgrades", {})
	var tn := []
	for k in ["engine", "turbo", "brakes", "suspension", "armor"]:
		if int(u.get(k, 0)) > 0:
			tn.append("%s %d" % [Interactions.TUNE_INFO[k][0], int(u[k])])
	ui.info("Тюнинг: %s • шины %s" % [", ".join(tn) if not tn.is_empty() else "нет", Season.TYRES.get(String(u.get("tyres", "road")), "дорожные")], 15, Color(0.7, 0.74, 0.82))
	var out: Variant = world.spawner.owned_spawned.get(id)
	if is_instance_valid(out):
		var car: Vehicle = out
		ui.button("Показать на карте (%d м)" % int(car.global_position.distance_to(world.map_pos())), func() -> void:
			if is_instance_valid(car):
				ui.go_to(car.global_position, CarMarket.title(rec)))
	if kind in ["car", "bike"]:
		ui.row("Пригнать ко мне", "Механик привезёт на ближайшую дорогу", func() -> void:
			var v := world.player.vehicle
			if v != null and v.owned_id == id:
				ui.toast("Вы же за её рулём!", false)
			elif world.interactions.inside != null:
				ui.toast("Сначала выйдите на улицу.", false)
			elif not world.spawner.road_here(world.map_pos()):
				ui.toast("Здесь нет дорог: машину не довезти.", false)
			elif Game.spend(50, "Механик"):
				var nv := world.spawner.deliver_owned(id, world.map_pos())
				if nv != null:
					ui.go_to(nv.global_position, CarMarket.title(rec))
			ui.refresh(), "$50")
		ui.row("Где хранится", CarMarket.place_name(String(rec.get("garage", ""))), func() -> void: ui.push("Гараж для машины", _car_place.bind(id)), "изменить")
	else:
		ui.row("Сесть за штурвал", "Судно ждёт на воде, самолёт на стоянке" if kind != "heli" else "Вертолёт ждёт на площадке", func() -> void:
			var e := Atelier.take(world, id)
			if e != "":
				ui.toast(e, false), "")
	if RaceSetup.can_tune(sp):
		ui.row("Гоночные настройки", "Комплекты для сухой трассы, дождя, снега, драга", func() -> void:
			SetupPanel.open(world, rec, out if is_instance_valid(out) else null), "открыть")
	ui.section("Продать")
	var ad := CarMarket.sale_of(id)
	if ad.is_empty():
		var v0 := CarMarket.value(rec)
		ui.amount("Цена в объявлении", int(v0 * 1.4), 50, v0, "Разместить объявление", func(s: int) -> String:
			CarMarket.advertise(id, s)
			return "", "Объявление размещено. Покупатели напишут сами.", int(v0 * 0.5))
	else:
		ui.info("Объявление: %s, откликов: %d" % [m(int(ad["price"])), int(ad["offers"])])
		ui.button("Снять с продажи", func() -> void:
			CarMarket.withdraw_ad(id)
			ui.refresh(), DARK)
	ui.row("Продать дилеру сейчас", "Быстро, но дешевле рынка", func() -> void:
		var e := CarMarket.sell(id, CarMarket.dealer_offer(rec), "Продано дилеру")
		if e == "":
			ui.toast("Машина продана, деньги на счёте")
			ui.back()
		else:
			ui.act(e, ""), "+" + m(CarMarket.dealer_offer(rec)), RED)

func _car_place(id: int) -> void:
	var rec := Game.get_owned_vehicle(id)
	if rec.is_empty():
		return
	if CarMarket.places().is_empty():
		ui.info("Гаражей пока нет: купите дом, квартиру с местом или гаражный бокс.")
	for p in CarMarket.places() + [""]:
		var pid: String = p
		var here := String(rec.get("garage", "")) == pid
		ui.row(CarMarket.place_name(pid), "Занято %d из %d" % [CarMarket.cars_in(pid).size(), CarMarket.capacity(pid)] if pid != "" else "Бесплатно, без лимита мест", func() -> void:
			if CarMarket.park(rec, pid) != pid:
				ui.act("Там нет свободных мест.", "")
			else:
				ui.act("", "Готово"), "здесь" if here else "", GREEN if here else DARK, not here)

func _offer_line(c: Dictionary, cb: Callable) -> void:
	ui.row(CarMarket.title(c), CarMarket.describe(c), cb, m(int(c["price"])))

func _ads() -> void:
	ui.info("Продавец может умолчать о дефектах. Проверка механиком — $60.", 15, Color(0.7, 0.74, 0.82))
	for a in CarMarket.ads():
		var uid := int(a["uid"])
		_offer_line(a, func() -> void: ui.push(CarMarket.title(CarMarket.find(CarMarket.ads(), uid)), _used_car.bind(uid, "ads")))

func _lot() -> void:
	ui.info("Сэл проверяет машины сам и берёт за это чуть дороже. Можно купить отсюда или приехать на площадку.", 15, Color(0.7, 0.74, 0.82))
	ui.button("Маршрут к Сэлу", _go_sal, DARK)
	for c in CarMarket.lot():
		var uid := int(c["uid"])
		_offer_line(c, func() -> void: ui.push(CarMarket.title(CarMarket.find(CarMarket.lot(), uid)), _used_car.bind(uid, "lot")))

func _sal() -> Dictionary:
	for p in world.gen.pois:
		if String(p["type"]) == "dealer" and String(p["id"]) != "dealer_midtown":
			return p
	return {}

func _go_sal() -> void:
	if not _sal().is_empty():
		ui.go_to(_sal()["pos"], String(_sal()["name"]))

func _used_car(uid: int, from: String) -> void:
	var list := CarMarket.ads() if from == "ads" else CarMarket.lot()
	var c := CarMarket.find(list, uid)
	if c.is_empty():
		ui.info("Эту машину уже продали.")
		return
	ui.info(m(int(c["price"])), 32, UIStyle.MONEY)
	ui.info(CarMarket.describe(c) + ("\nПродавец: " + String(c["seller"]) if c.has("seller") else "\nНовая стоит " + m(CarMarket.list_price(String(c["model"])))), 16)
	if from == "ads" and not bool(c["checked"]):
		ui.row("Проверить с механиком", "Покажет скрытые дефекты и настоящее состояние", func() -> void:
			if Game.spend(60, "Проверка машины"):
				c["checked"] = true
				if String(c["defect"]) != "":
					c["health"] = c["real"]
					c["floor"] = int(mini(int(c["floor"]), CarMarket.value(c)) * 0.92)
					ui.toast("Есть скрытый дефект: " + String(c["defect"]), false)
				else:
					ui.toast("Машина честная, без сюрпризов")
			ui.refresh(), "$60")
	ui.amount("Предложить", int(c["price"]), 50, int(int(c["price"]) * 0.92), "Торговаться", func(s: int) -> String:
		var r := CarMarket.haggle(c, s)
		return "Продавец обиделся и больше не уступит." if r == "insult" else ("Сошлись на %s?" % m(int(c["price"])) if r == "meet" else ""), "По рукам! Цена снижена", int(int(c["price"]) * 0.5))
	ui.button("Купить за " + m(int(c["price"])), func() -> void: _buy_used(c, "pay"), GREEN)
	var terms: Array = Bank.CAR_LOAN
	if int(c["price"]) >= 5000:
		ui.button("В кредит: взнос %s" % m(Bank.down_payment(int(c["price"]), terms)), func() -> void: _buy_used(c, "credit"))
	var swaps := Game.owned_vehicles.filter(func(v: Dictionary) -> bool: return String(VehicleCatalog.spec(String(v["model"]))["kind"]) in ["car", "bike"])
	if (from == "lot" or bool(c.get("swap", false))) and not swaps.is_empty():
		ui.section("Обмен с доплатой")
		for v in swaps.slice(0, 12):
			var mine: Dictionary = v
			var diff := int(c["price"]) - CarMarket.tradein_offer(mine)
			ui.row("Отдать " + CarMarket.title(mine), "Оценка %s" % m(CarMarket.tradein_offer(mine)), func() -> void: _swap(c, int(mine["id"])), ("доплата " if diff > 0 else "вам ") + m(absi(diff)))

func _buy_used(c: Dictionary, how: String) -> void:
	var price := int(c["price"])
	if how == "credit":
		var e := Bank.buy_on_credit("auto", price, CarMarket.title(c), "pending")
		if e != "":
			ui.act(e, "")
			return
	elif not Game.spend(price, "Покупка: " + CarMarket.title(c)):
		ui.act("Нужно %s." % m(price), "")
		return
	_got_car(c, how == "credit")

func _swap(c: Dictionary, mine: int) -> void:
	var rec := Game.get_owned_vehicle(mine)
	var give := CarMarket.tradein_offer(rec)
	var diff := int(c["price"]) - give
	if Bank.settle_ref("car_%d" % mine) > 0:
		ui.act("За эту машину ещё не выплачен кредит.", "")
		return
	if diff > 0 and not Game.can_afford(diff):
		ui.act("Нужна доплата %s." % m(diff), "")
		return
	if not Game.remove_owned_vehicle(mine):
		ui.act("Сначала выйдите из этой машины.", "")
		return
	CarMarket.withdraw_ad(mine)
	if diff > 0:
		Game.spend(diff, "Обмен с доплатой: " + CarMarket.title(c))
	elif diff < 0:
		Bank.credit(-diff, "Обмен машин: доплата вам", false)
	Progress.count("swaps")
	_got_car(c, false)

## the bought car waits at the seller's (a private ad) or in front of Sal's lot
func _got_car(c: Dictionary, credit: bool) -> void:
	var rec := CarMarket.take(c)
	if credit:
		for l in Bank.loans():
			if String(l["ref"]) == "pending":
				l["ref"] = "car_%d" % int(rec["id"])
	Progress.add_xp(30, "cars")
	var from := world.map_pos()
	if c.has("seller") and world.spawner.road_here(from):
		var a := randf() * TAU
		from += Vector3(cos(a), 0, sin(a)) * randf_range(250.0, 600.0)
	else:
		from = _sal().get("pos", from)
	var v := world.spawner.deliver_owned(int(rec["id"]), from)
	ui.stack.pop_back()
	if v != null:
		ui.go_to(v.global_position, CarMarket.title(rec))
	PhoneData.message("sal", "%s теперь ваш(а)! Машина стоит у %s, точка на карте. Состояние: %s." % [CarMarket.title(rec), "продавца" if c.has("seller") else "площадки", CarMarket.condition_text(CarMarket.condition(rec))])
	ui.refresh()

func _collection() -> void:
	var mine := CarMarket.brands_owned()
	var all := CarMarket.brand_sizes()
	var names := all.keys()
	names.sort_custom(func(a: Variant, b: Variant) -> bool:
		var x := (mine.get(a, {}) as Dictionary).size()
		var y := (mine.get(b, {}) as Dictionary).size()
		return x > y if x != y else String(a) < String(b))
	for b in names:
		var n := (mine.get(b, {}) as Dictionary).size()
		ui.gauge(String(b), n, float(all[b]), Color(0.95, 0.7, 0.3) if n < int(all[b]) else Color(0.4, 0.95, 0.5), "%d / %d" % [n, int(all[b])])
	ui.info("Соберите все модели марки — премия $10 000 и опыт.", 14, Color(0.6, 0.63, 0.7))

# ================================================================== real estate
func _estate() -> void:
	ui.info("Доход от аренды: %s в день • вы платите за аренду: %s" % [m(Estate.rent_income()), m(Estate.lease_total())], 15, Color(0.7, 0.74, 0.82))
	ui.section("Моё")
	for p in Game.all_properties():
		var pid := String(p)
		if Business.is_business(pid):
			continue
		var info := PropertyCatalog.info(pid)
		if info.is_empty():
			continue
		var t := Estate.tenant(pid)
		ui.row(String(info["name"]), "%s%s%s" % [Estate.kind_text(info), " • снимаете за %s/день" % m(int((Estate.st()["lease"] as Dictionary)[pid]["rent"])) if Estate.leased(pid) else "",
			" • жильцы: %s" % t["name"] if not t.is_empty() else ""], func() -> void: ui.push(String(info["name"]), _home_page.bind(pid)), "дом" if Game.spawn_point == pid else "")
	for f in [["Жильё в продаже и аренду", ["studio", "flat", "house", "mansion", "home"]], ["Офисы", ["office"]], ["Гаражи и парковки", ["garage"]]]:
		ui.section(String(f[0]))
		for p2 in Estate.market():
			var q: Dictionary = p2
			var pid2 := String(q["id"])
			if Game.has_property(pid2) or not String(q.get("kind", "home")) in (f[1] as Array):
				continue
			ui.row(String(q["name"]), "%s, %s%s" % [Estate.kind_text(q), WorldGen.DISTRICT_NAMES[WorldGen.district_at(q["pos"].x, q["pos"].z)], ", мест для машин: %d" % int(q["garage"]) if int(q.get("garage", 0)) > 0 else ""],
				func() -> void: ui.push(String(q["name"]), _estate_offer.bind(pid2)), m(int(q["price"])))

func _estate_offer(pid: String) -> void:
	var p := PropertyCatalog.info(pid)
	var price := int(p.get("price", 0))
	ui.info(m(price), 32, UIStyle.MONEY)
	var more := []
	if int(p.get("garage", 0)) > 0:
		more.append("мест для машин: %d" % int(p["garage"]))
	if Estate.OFFICE_SLOTS.has(pid):
		more.append("бизнесов сверх трёх: +%d, прибыль +5 %%" % int(Estate.OFFICE_SLOTS[pid]))
	ui.info("%s, %s. %s" % [Estate.kind_text(p).capitalize(), WorldGen.DISTRICT_NAMES[WorldGen.district_at(p["pos"].x, p["pos"].z)], ", ".join(more)], 16)
	ui.button("Посмотреть на карте", func() -> void: ui.go_to(p["pos"], String(p["name"])), DARK)
	ui.button("Купить", func() -> void: _bought(pid, false), GREEN)
	var terms: Array = Bank.MORTGAGE
	ui.button("Ипотека: взнос %s, потом %s в день" % [m(Bank.down_payment(price, terms)), m(ceili(Bank.loan_total(price - Bank.down_payment(price, terms), float(terms[1])) / float(terms[0])))], func() -> void: _bought(pid, true))
	if Estate.is_home(pid) and not Estate.leased(pid):
		ui.button("Снять за %s в день (сейчас: день + залог)" % m(Estate.lease_cost(pid)), func() -> void:
			var e := Estate.lease(pid)
			if e == "":
				ui.stack.pop_back()
			ui.act(e, "Договор подписан. Дом открыт для вас."))

func _bought(pid: String, credit: bool) -> void:
	var e := Estate.buy(pid, credit)
	if e == "":
		ui.stack.pop_back()
		Audio.play("mission_pass", -8.0)
	ui.act(e, "Поздравляем! Ключи у вас.")

func _home_page(pid: String) -> void:
	var p := PropertyCatalog.info(pid)
	var own := pid in Game.owned_properties
	var t := Estate.tenant(pid)
	if own and not Game.has_property(pid) or (not own and not Estate.leased(pid)):
		ui.info("Это больше не ваше.")
		return
	if Estate.is_home(pid):
		var c := Estate.comfort(pid)
		ui.gauge("Уют: " + Estate.comfort_text(c), c, 80, Color(0.95, 0.7, 0.4), str(c))
		ui.info("Мебель покупают и ставят внутри (точка «Обустроить»).", 14, Color(0.6, 0.63, 0.7))
	ui.button("Маршрут", func() -> void: ui.go_to(p["pos"], String(p["name"])), DARK)
	if Estate.is_home(pid) and t.is_empty() and Game.spawn_point != pid:
		ui.button("Сделать своим домом", func() -> void:
			Game.spawn_point = pid
			ui.act("", "Теперь вы просыпаетесь здесь"), DARK)
	if CarMarket.capacity(pid) > 0:
		ui.section("Гараж: %d из %d" % [CarMarket.cars_in(pid).size(), CarMarket.capacity(pid)])
		for v in CarMarket.cars_in(pid):
			var id := int(v["id"])
			ui.row(CarMarket.title(v), CarMarket.condition_text(CarMarket.condition(v)), func() -> void: ui.push(CarMarket.title(Game.get_owned_vehicle(id)), _car.bind(id)))
	if not own:
		ui.button("Расторгнуть договор аренды", func() -> void:
			Estate.end_lease(pid)
			ui.stack.pop_back()
			ui.act("", "Договор закрыт, залог вернулся"), RED)
		return
	if pid == "safehouse_rustside":
		return
	if Estate.is_home(pid):
		ui.section("Сдать в аренду")
		if t.is_empty():
			ui.button("Найти жильцов: %s в день" % m(Estate.rent_estimate(pid)), func() -> void: ui.act(Estate.let_out(pid), "Жильцы заехали. Деньги будут приходить каждый день."), GREEN)
			ui.info("Чем уютнее дом, тем выше плата. Пока живут жильцы, войти нельзя.", 14, Color(0.6, 0.63, 0.7))
		else:
			ui.info("%s платит %s в день, всего принёс(ла) %s" % [t["name"], m(int(t["rent"])), m(int(t["earned"]))])
			ui.button("Попросить жильцов съехать", func() -> void:
				Estate.evict_tenant(pid)
				ui.act("", "Дом снова ваш"), DARK)
	ui.button("Продать за %s" % m(Estate.value(pid)), func() -> void:
		var e := Estate.sell(pid)
		if e == "":
			ui.stack.pop_back()
		ui.act(e, "Продано, деньги на счёте"), RED)

# ================================================================== businesses
func _biz() -> void:
	ui.info("Предприятий %d из %d • сотрудников %d • прибыль ≈ %s в день" % [Business.owned().size(), Business.limit(), Business.staff_total(), m(Business.total_estimate())], 16)
	for b in Business.owned():
		var id := String(b)
		ui.row(Business.title(id), "%s • персонал %d/%d • репутация %d" % ["открыто" if Business.is_open(id) else "закрыто", Business.staff_count(id), Business.staff_need(id), int(float(Business.st(id)["rep"]))],
			func() -> void: ui.push(Business.title(id), _biz_page.bind(id)), m(Business.estimate(id)))
	ui.section("Купить бизнес")
	var any := false
	for p in world.gen.pois:
		var pid := String(p["id"])
		if int(p.get("income", 0)) <= 0 or pid in Game.owned_properties:
			continue
		any = true
		var q: Dictionary = p
		ui.row(String(p["name"]), "%s • чистая прибыль ≈ %s в день" % [Business.kind(pid)["name"], m(int(p["income"]))], func() -> void: ui.push(String(q["name"]), _biz_offer.bind(pid)), m(int(p["price"])))
	if not any:
		ui.info("Весь город уже ваш!")

func _biz_offer(id: String) -> void:
	var p := PropertyCatalog.info(id)
	var k := Business.kind(id)
	ui.info(m(int(p["price"])), 32, UIStyle.MONEY)
	ui.info("%s. Часы работы %02d:00–%02d:00. Персонал: %d. Обычная чистая прибыль — %s в день." % [k["name"], int(k["open"][0]), int(k["open"][1]) % 24, Business.staff_need(id), m(int(p["income"]))], 16)
	ui.button("Посмотреть на карте", func() -> void: ui.go_to(p["pos"], String(p["name"])), DARK)
	ui.button("Купить", func() -> void: _bought(id, false), GREEN)
	ui.button("В кредит: взнос " + m(Bank.down_payment(int(p["price"]), Bank.MORTGAGE)), func() -> void: _bought(id, true))

func _biz_page(id: String) -> void:
	if not id in Game.owned_properties:
		ui.info("Это предприятие больше не ваше.")
		return
	var s := Business.st(id)
	var k := Business.kind(id)
	ui.info("%s в кассе • прогноз %s в день" % [m(int(float(s["till"]))), m(Business.estimate(id))], 18, UIStyle.MONEY)
	ui.info(("Открыто" if Business.is_open(id) else ("Закрыто на ремонт" if int(s["shut"]) > 0 else "Сейчас закрыто")) + " • %02d:00–%02d:00 • оборудование %s" % [int(k["open"][0]), int(k["open"][1]) % 24, Business.LEVEL_NAMES[int(s["level"]) - 1]], 15, Color(0.7, 0.74, 0.82))
	ui.gauge("Репутация у клиентов", float(s["rep"]), 100, Color(0.95, 0.75, 0.3), "%d" % int(float(s["rep"])))
	ui.gauge("Запас: " + String(k["goods"]), float(s["stock"]), 100, Color(0.4, 0.7, 1.0), "%d%%" % int(float(s["stock"])))
	ui.section("Сотрудники (зарплаты %s в день)" % m(Business.wages(id)))
	for r in k["roles"]:
		var role := String(r[0])
		var have := int((s["staff"] as Dictionary).get(role, 0))
		ui.row("%s: %d (нужно %d)" % [r[1], have, int(r[3])], "%s в день каждому" % m(int(int(r[2]) * float(s["wage"]))), func() -> void: ui.act(Business.hire(id, role), "Нанят: " + String(r[1]).to_lower()), "нанять")
		if have > 0:
			ui.button("Уволить: " + String(r[1]).to_lower(), func() -> void: ui.act(Business.fire(id, role), "Уволен"), Color(0.25, 0.14, 0.16))
	_steps("Зарплата", s, "wage", 0.7, 1.5, "от обычной; выше — работают лучше")
	_steps("Цены", s, "price", 0.7, 1.5, "от обычных; выше — меньше клиентов")
	ui.section("Развитие")
	ui.row("Управляющий", "%s в день, сам закупает товар, +5 %% выручки" % m(Business.MANAGER_WAGE), func() -> void:
		s["manager"] = not bool(s["manager"])
		if bool(s["manager"]):
			s["auto"] = true
		ui.refresh(), "ЕСТЬ" if bool(s["manager"]) else "нанять", GREEN if bool(s["manager"]) else DARK)
	ui.row("Автозакупка", "Каждую ночь, если склад пустеет", func() -> void:
		s["auto"] = not bool(s["auto"])
		ui.refresh(), "ВКЛ" if bool(s["auto"]) else "ВЫКЛ")
	ui.row("Закупить товар", "До полного склада", func() -> void: ui.act(Business.restock(id), "Склад полон"), m(Business.stock_cost(id, 100.0 - float(s["stock"]))))
	ui.row("Реклама на 3 дня", "+25 %% клиентов%s" % (" • ещё %d дн." % int(s["ads"]) if int(s["ads"]) > 0 else ""), func() -> void: ui.act(Business.advertise(id), "Реклама запущена"), m(Business.ad_cost(id)))
	if Business.level_cost(id) > 0:
		ui.row("Новое оборудование", "Выручка выше на треть", func() -> void: ui.act(Business.upgrade(id), "Установлено!"), m(Business.level_cost(id)))
	ui.section("Последние дни")
	if (s["log"] as Array).is_empty():
		ui.info("Первый итог будет в полночь.")
	for d in s["log"]:
		ui.info("День %d: выручка %s − зарплаты %s − аренда %s − налог %s − товар %s = %s" % [int(d["d"]), m(int(d["rev"])), m(int(d["wage"])), m(int(d["rent"])), m(int(d["tax"])), m(int(d["goods"])), m(int(d["profit"]))], 14,
			Color(0.7, 0.95, 0.7) if int(d["profit"]) >= 0 else Color(1.0, 0.6, 0.55))
	ui.button("Маршрут", func() -> void: ui.go_to(PropertyCatalog.info(id)["pos"], Business.title(id)), DARK)
	ui.button("Продать за " + m(Business.sale_price(id)), func() -> void:
		var e := Estate.sell(id)
		if e == "":
			ui.stack.pop_back()
		ui.act(e, "Продано, деньги на счёте"), RED)

func _steps(name_t: String, d: Dictionary, key: String, low: float, top: float, sub: String) -> void:
	ui.info("%s: %d %% %s" % [name_t, roundi(float(d[key]) * 100.0), sub], 15)
	var h := HBoxContainer.new()
	ui.body.add_child(h)
	for st: float in [-0.1, 0.1]:
		var b := UIStyle.button("− 10 %" if st < 0.0 else "+ 10 %", func() -> void:
			d[key] = clampf(snappedf(float(d[key]) + st, 0.1), low, top)
			ui.refresh(), 17)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)

# ================================================================== development
func _progress() -> void:
	var l := Progress.level()
	ui.info("Уровень %d" % l, 32, Color(1.0, 0.85, 0.35))
	ui.gauge("Опыт", Progress.xp() - Progress.xp_for(l), Progress.xp_for(l + 1) - Progress.xp_for(l), Color(1.0, 0.8, 0.3), "%d / %d" % [Progress.xp(), Progress.xp_for(l + 1)])
	ui.gauge("Репутация: " + Progress.rep_text(), Progress.reputation() + 100, 200, Color(0.45, 0.8, 1.0), "%+d" % Progress.reputation())
	ui.info("Капитал %s: %s" % [m(Game.net_worth()), Progress.wealth_text()], 16, UIStyle.MONEY)
	var got := (Progress.st()["ach"] as Dictionary).size()
	ui.row("Достижения", "Получено %d из %d" % [got, Progress.defs().size()], func() -> void: ui.push("Достижения", _achievements))
	ui.row("Путь жизни", String(Progress.paths()[Progress.path()][0]) if Progress.path() != "" else "Ещё не выбран", func() -> void: ui.push("Путь жизни", _paths))
	ui.section("Навыки%s" % (" • свободных очков: %d" % Progress.points() if Progress.points() > 0 else ""))
	for s in Progress.SKILL_ORDER:
		var id: String = s
		var d: Array = Progress.SKILLS[id]
		ui.gauge(String(d[0]), Progress.skill(id), 10, Color(0.55, 0.85, 0.5), "%d / 10" % Progress.skill_level(id))
		if Progress.points() > 0 and Progress.skill_level(id) < Progress.SKILL_MAX:
			ui.button("+1 «%s»: %s" % [d[0], d[1]], func() -> void:
				Progress.spend_point(id)
				ui.act("", "Навык повышен"))
		else:
			ui.info(String(d[1]), 13, Color(0.6, 0.63, 0.7))

func _achievements() -> void:
	for a in Progress.defs():
		var done := Progress.has_ach(String(a[0]))
		var now := int((a[4] as Callable).call())
		ui.row(String(a[1]), "%s • награда %s" % [a[2], m(int(a[5]))], func() -> void: pass, "✓" if done else "%s/%s" % [Life.fmt(maxi(0, mini(now, int(a[3])))), Life.fmt(int(a[3]))], GREEN if done else DARK)

func _paths() -> void:
	ui.info("Выберите, кем стать. Путь можно сменить, но шаги начнутся с того, что уже сделано.", 15, Color(0.7, 0.74, 0.82))
	for p in Progress.paths().keys():
		var id := String(p)
		var d: Array = Progress.paths()[id]
		var cur := Progress.path() == id
		ui.row(String(d[0]), "%s\nНаграда: %s и %s" % [d[1], m(int(d[4])), String(d[2]).to_lower()], func() -> void:
			Progress.choose_path(id)
			ui.act("", "Ваш путь: " + String(d[0])), "✓ пройден" if Progress.has_perk(id) else ("идёте" if cur else ""), GREEN if cur or Progress.has_perk(id) else DARK, not cur)
		if cur and not Progress.has_perk(id):
			var steps: Array = d[3]
			for i in steps.size():
				var st: Array = steps[i]
				var now := int((st[2] as Callable).call())
				ui.gauge("%d. %s" % [i + 1, st[0]], mini(now, int(st[1])), int(st[1]), Color(0.5, 0.9, 0.5) if i < int(Progress.st()["path_step"]) else Color(0.9, 0.75, 0.35), "%s / %s" % [Life.fmt(mini(now, int(st[1]))), Life.fmt(int(st[1]))])

# ================================================================== city services
func _city() -> void:
	ui.info("%s, %s • район: %s" % [Season.name_now(), world.sky.weather_name().to_lower(), WorldGen.DISTRICT_NAMES[WorldGen.district_at(world.map_pos().x, world.map_pos().z)]], 16)
	if Game.wanted > 0:
		ui.row("Вы в розыске: %d ★" % Game.wanted, "Сдаться полиции — срок будет меньше", func() -> void: world.life._surrender(), "сдаться", RED)
	var fest := CityGrow.fest()
	if not fest.is_empty():
		var fp := String(fest["plot"])
		ui.section("Праздник")
		ui.row(CityGrow.FESTS[fest["k"]][0], "%s • %s" % [Lang.t(Land.plot_name(fp)), Lang.t(String(CityGrow.FESTS[fest["k"]][1]))], func() -> void: ui.go_to(Land.frame(fp) * Vector3(0, 0, float(Land.place(fp)["d"]) * 0.5 + 2.0), String(CityGrow.FESTS[fest["k"]][0])), "", Color(0.45, 0.2, 0.4))
	var grow := CityGrow.works() if CityGrow.has() else []
	if not grow.is_empty():
		ui.section("Город строится")
		for g: Array in grow:
			var gp := String(g[0])
			ui.row("%s «%s»" % [Lang.t(String(Firm.KINDS[g[1]["b"]["kind"]]["name"])), g[1]["b"]["name"]], "%s • %s" % [Lang.t(Land.plot_name(gp)), String(g[1]["who"])], func() -> void: ui.go_to(Land.frame(gp) * Vector3(0, 0, float(Land.place(gp)["d"]) * 0.5 + 2.0), Land.plot_name(gp)), "%d %%" % int(float(g[2]) * 100.0) if float(g[2]) < 1.0 else m(Land.price(gp)), DARK)
	ui.section("Права и штрафы")
	ui.info("Права %s • штрафные баллы %d из %d" % ["действуют" if Law.licensed() else "приостановлены до дня %d" % int(Law.st()["license_until"]), int(Law.st()["points"]), Law.POINTS_MAX], 16,
		Color(0.85, 0.87, 0.92) if Law.licensed() else Color(1.0, 0.6, 0.55))
	ui.info("Ограничения: город %d, проспекты %d, шоссе %d км/ч." % [int(Law.LIMIT_CITY), int(Law.LIMIT_AVENUE), int(Law.LIMIT_HIGHWAY)], 14, Color(0.6, 0.63, 0.7))
	for f in Law.fines():
		var id := int(f["id"])
		ui.row(String(f["what"]), "до дня %d%s" % [int(f["due"]), " • просрочен" if bool(f["late"]) else ""], func() -> void: ui.act(Law.pay(id), "Оплачено"), m(int(f["sum"])), RED if bool(f["late"]) else DARK)
	if Law.fines().size() > 1:
		ui.button("Оплатить все: " + m(Law.total()), func() -> void: ui.act(Law.pay_all(), "Все штрафы оплачены"), GREEN)
	elif Law.fines().is_empty():
		ui.info("Неоплаченных штрафов нет.")
	ui.section("Здоровье")
	ui.gauge("Состояние", Game.health, Game.max_health, Color(0.95, 0.35, 0.35), "%d%%" % int(Game.health / Game.max_health * 100))
	ui.row("Медицинская страховка", "Оплачивает 80 %% лечения и скорой, %d дней" % Law.INSURANCE_DAYS if not Law.insured() else "Действует до дня %d" % int(Game.life["med"]["insured_until"]),
		func() -> void: ui.act(Law.buy_insurance(), "Полис оформлен"), m(Law.INSURANCE_PRICE), GREEN if Law.insured() else DARK)
	ui.row("Вызвать скорую", "Врачи приедут к вам", func() -> void: ui.dial("emergency"), m(Law.med_price(280)))
	if world.life.city != null and world.life.city.has_method("near_events"):
		var cl := world.life.city as CityLife
		ui.section("Дороги")
		ui.gauge("Пробки: " + CityLife.jam_text(cl.jam_score()), cl.jam_score(), 10, Color(1.0, 0.75, 0.3) if cl.jam_score() < 7 else Color(1.0, 0.4, 0.35), "%d / 10" % cl.jam_score())
		ui.info("Час пик по будням: 7–9:30 и 16:30–19. Сегодня %s." % CityLife.WEEKDAYS[CityLife.weekday()], 14, Color(0.6, 0.63, 0.7))
		ui.section("Происшествия рядом")
		var ev: Array = world.life.city.call("near_events")
		if ev.is_empty():
			ui.info("В районе спокойно.")
		for e in ev:
			var x: Dictionary = e
			ui.row(String(x["name"]), String(x.get("text", "")), func() -> void: ui.go_to(x["pos"], String(x["name"])), "%d м" % int((x["pos"] as Vector3).distance_to(world.map_pos())))
	if world.life.city != null:
		ui.section("Знакомые в городе")
		var known := (world.life.city as CityLife).known_list()
		if known.is_empty():
			ui.info("Поговорите с людьми на улице: у жителей есть имена, работа и привычки.", 15)
		for r in known:
			var q: Dictionary = r
			var now := (world.life.city as CityLife).where(q)
			ui.row(String(q["name"]), "%s • сейчас %s" % [String((q["trade"] as Array)[4]), (world.life.city as CityLife).place_text(q, now)], func() -> void:
				ui.go_to((world.life.city as CityLife)._pos_now(q, now), String(q["name"])))
	ui.section("Личное дело")
	if (Law.st()["record"] as Array).is_empty():
		ui.info("Чистая биография.")
	for r in Law.st()["record"]:
		ui.info("День %d: %s" % [int(r["day"]), r["what"]], 15)

func season_setting() -> void:
	ui.section("Время года")
	for o in ["auto"] + Season.ORDER:
		var id: String = o
		var cur := String(Season.st()["mode"]) == id
		ui.row("Само меняется" if id == "auto" else String(Season.NAMES[id]), "Каждые %d дня; сейчас %s" % [Season.DAYS, Season.name_now().to_lower()] if id == "auto" else "", func() -> void:
			Season.set_mode(id)
			ui.refresh(), "✓" if cur else "", GREEN if cur else DARK)

# ================================================================== free time
func _fun() -> void:
	if world.life.fun != null and world.life.fun.has_method("phone_list"):
		for g in world.life.fun.call("phone_list"):
			ui.section(String(g[0]))
			for it in g[1]:
				var x: Dictionary = it
				ui.row(String(x["name"]), String(x.get("text", "")), func() -> void: ui.go_to(x["pos"], String(x["name"])), String(x.get("right", "GPS")))
	ui.section("Уличные гонки")
	for r in Activities.RACES:
		var rr: Dictionary = r
		ui.row(String(r["name"]), "Взнос %s • приз %s" % [m(int(r["fee"])), m(int(r["prize"]))], func() -> void: ui.go_to(world.activities._race_start(rr)[0], String(rr["name"])), "✓" if String(r["id"]) in Game.races_won else "GPS")
	ui.section("Кафе и рестораны")
	var food := world.gen.pois_near(world.map_pos()).filter(func(p: Dictionary) -> bool: return String(p["type"]) in ["food", "bar"])
	food.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["pos"] as Vector3).distance_squared_to(world.map_pos()) < (b["pos"] as Vector3).distance_squared_to(world.map_pos()))
	for p in food.slice(0, 8):
		var q: Dictionary = p
		ui.row(String(p["name"]), Prices.level_text(p), func() -> void: ui.go_to(q["pos"], String(q["name"])), "%d м" % int((p["pos"] as Vector3).distance_to(world.map_pos())))
	ui.section("Тайники и трюки")
	ui.info("Золотые ракушки: %d / %d • трюки-прыжки: %d / %d" % [Game.collectibles.size(), world.gen.collectibles.size(), Game.stunts_done.size(), world.gen.stunt_jumps.size()], 15)

func _news() -> void:
	for n in CityNews.today(world):
		ui.section(String(n[0]))
		ui.info(String(n[1]), 17)

func _stats() -> void:
	var s := Game.stats
	for x in [["Дней в городе", str(Game.day)], ["Время в игре", "%d ч %d мин" % [int(float(s.get("play_time", 0.0)) / 3600.0), int(fmod(float(s.get("play_time", 0.0)) / 60.0, 60.0))]],
			["Заработано всего", m(int(s["money_earned"]))], ["Миссий пройдено", str(int(s["missions"]))], ["Рабочих заданий", str(int(s["jobs"]))],
			["На машине", "%.1f км" % (float(s["distance_driven"]) / 1000.0)], ["Пешком", "%.1f км" % (float(s["distance_walked"]) / 1000.0)],
			["Угнано машин", str(int(s["cars_stolen"]))], ["Максимальный розыск", "%d ★" % int(s["wanted_max"])], ["Ушли от полиции", str(Progress.counter("escaped"))],
			["Задержаний", str(int(s["arrests"]))], ["Попаданий в больницу", str(int(s["deaths"]))], ["Помощи людям", str(Progress.counter("helped"))],
			["Вылечено пациентов", str(Progress.counter("healed"))], ["Поймано рыбы", str(Progress.counter("fish"))], ["Штрафов получено", str(Progress.counter("fines"))]]:
		var h := HBoxContainer.new()
		ui.body.add_child(h)
		var l := UIStyle.label(String(x[0]), 17, Color(0.8, 0.83, 0.9))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UIStyle.label(String(x[1]), 17))
