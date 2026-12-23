class_name PhoneSites
extends RefCounted
## Pages of the app «Автоимперия» about land and buildings: plots for sale, own dealerships (cars, prices, orders,
## people, promotions, reports), own works (lines, materials, people, store, contracts) and own car parks.

const DARK := PhoneApps.DARK
const GREEN := PhoneApps.GREEN
const RED := PhoneApps.RED
const GREY := Color(0.7, 0.74, 0.82)
const ICON := {"dealer": "Автосалон", "factory": "Автозавод", "parking": "Паркинг", "": "Пустой участок"}

static func icon(k: String) -> String:
	return ICON[k] if ICON.has(k) else Land.kind_name(k)

var ui: PhoneUI
var world: GameWorld

func _init(u: PhoneUI, w: GameWorld) -> void:
	ui = u
	world = w

static func m(n: int) -> String:
	return PhoneApps.m(n)

static func car_name(model: String) -> String:
	return CarMarket.title({"model": model})

# ------------------------------------------------------------------ what the app's first page shows
func home_part() -> void:
	ui.section("Мои участки и здания")
	var mine := Land.all_owned().filter(func(i: String) -> bool: return not (PrivateIsles.is_site(i) and Land.kind_of(i) == ""))
	if mine.is_empty():
		ui.info("Пока ничего. Купите участок или готовое здание: автосалон, завод, подземный паркинг.")
	for id: String in mine:
		var b := Land.site(id)
		var k := Land.kind_of(id)
		ui.row(String(b.get("name", Land.plot_name(id))) if k != "" else Land.plot_name(id), "%s • %s" % [icon(k), line(id)], func() -> void: open_site(id))
	ui.button("Участки и здания на продажу", func() -> void: ui.push("Участки", _plots))
	if not Game.owned_vehicles.is_empty():
		ui.row("Вся моя коллекция", "Осмотреть машины одну за другой: %d" % collection().size(), func() -> void: CollectionView.open(world, collection()))

static func collection() -> Array:
	return Game.owned_vehicles.filter(func(r: Dictionary) -> bool: return String(VehicleCatalog.spec(String(r["model"]))["kind"]) in ["car", "bike"])

func line(id: String) -> String:
	var b := Land.site(id)
	match Land.kind_of(id):
		"dealer": return "машин %d, прогноз %s в день" % [Dealers.count(b), m(Dealers.estimate(id))]
		"factory": return "собрано %d, на складе %d" % [int(b["made"]), Factory.stored(b)]
		"parking": return "занято %d из %d мест" % [Parking.cars(id).size(), Parking.capacity(id)]
		"": pass
		_: return "прогноз %s в день" % m(Firm.estimate(id))
	return "можно строить"

func open_site(id: String) -> void:
	ui.push(String(Land.site(id).get("name", Land.plot_name(id))), page.bind(id))

func page(id: String) -> void:
	if not Land.owned(id):
		_plot(id)
		return
	match Land.kind_of(id):
		"dealer": _dealer(id)
		"factory": _factory(id)
		"parking": _parking(id)
		"": _plot(id)
		_: PhoneFirms.site_page(ui, world, id)

func _route(id: String) -> void:
	var p := Land.place(id)
	ui.go_to(Land.frame(id) * Vector3(0, 0, float(p["d"]) * 0.5 + float(p["apron"])), Land.plot_name(id))

# ------------------------------------------------------------------ land
func _plots() -> void:
	ui.info("Нажмите на участок: цена, размер, кто живёт рядом. На карте участки отмечены значком.", 15, GREY)
	for id: String in Land.ids():
		var p := Land.place(id)
		if p.is_empty() or Land.owned(id):
			continue
		var o := Land.offer(id)
		ui.row(Land.plot_name(id), ("%s, готовое здание" % Land.kind_name(String(o["kind"])) if not o.is_empty() else ("Идёт стройка: %d %%" % int(CityGrow.part(id) * 100.0) if CityGrow.busy(id) else "Земля %d × %d м" % [int(p["w"]), int(p["d"])])) + (" • %.1f км" % (world.map_pos().distance_to(p["pos"]) / 1000.0)), func() -> void: ui.push(Land.plot_name(id), page.bind(id)), m(Land.price(id)))

func _plot(id: String) -> void:
	var p := Land.place(id)
	var o := Land.offer(id)
	if not Land.owned(id):
		ui.info(m(Land.price(id)), 30, UIStyle.MONEY)
	ui.info("Участок %d × %d м" % [int(p["w"]), int(p["d"])], 17)
	if not o.is_empty():
		ui.info("Здание уже стоит: %s «%s»" % [Land.kind_name(String(o["kind"])).to_lower(), o["name"]], 17)
	ui.gauge("Достаток жителей", Land.wealth(id), 2.2, Color(0.95, 0.75, 0.3))
	ui.gauge("Проезжает машин и людей", Land.traffic(id), 1.4, Color(0.4, 0.7, 1.0))
	if Land.owned(id):
		for k: String in ([] if p.has("size") else ["dealer", "factory", "parking"]) + Firm.kinds_for(id):
			ui.button("Построить: %s" % Land.kind_name(k).to_lower(), func() -> void: BuildPanel.open(world, id, k), Color(0.2, 0.45, 0.85), k != "factory" or Factory.fits(id, "s"))
		ui.button("Продать участок за %s" % m(Land.value(id)), func() -> void:
			var e := Land.sell(id)
			if e == "":
				ui.stack.pop_back()
			ui.act(e, "Участок продан"), RED)
	else:
		ui.button("Купить", func() -> void: ui.act(Land.buy(id), "Теперь это ваше!"), GREEN)
	ui.button("Маршрут", func() -> void: _route(id), DARK)

func _tail(id: String) -> void:
	ui.section("Здание")
	ui.button("Перестроить, расширить, украсить", func() -> void: BuildPanel.open(world, id, Land.kind_of(id)))
	ui.button("Маршрут", func() -> void: _route(id), DARK)

func _toggle(text: String, sub: String, d: Dictionary, key: String, before := Callable()) -> void:
	ui.row(text, sub, func() -> void:
		if before.is_valid():
			before.call()
		d[key] = not bool(d.get(key, false))
		ui.refresh(), "ВКЛ" if bool(d.get(key, false)) else "ВЫКЛ", GREEN if bool(d.get(key, false)) else DARK)

# ------------------------------------------------------------------ dealership
func _dealer(id: String) -> void:
	var b := Dealers.st(id)
	var d: Dictionary = b["day"]
	ui.info("Прогноз %s в день" % m(Dealers.estimate(id)), 20, UIStyle.MONEY)
	ui.info("%s • 09:00–21:00 • продано всего: %d" % ["Открыто" if Dealers.is_open() else "Сейчас закрыто", int(b["sold"])], 15, GREY)
	ui.info("Сегодня: посетителей %d, продано %d, выручка %s" % [int(d["vis"]), int(d["sold"]), m(int(d["rev"]))], 16)
	ui.gauge("Репутация", float(b["rep"]), 100, Color(0.95, 0.75, 0.3), "%d" % int(float(b["rep"])))
	ui.gauge("Зал", Dealers.shown(b), Dealers.slot_count(b), Color(0.4, 0.7, 1.0), "%d из %d" % [Dealers.shown(b), Dealers.slot_count(b)])
	ui.gauge("Склад за зданием", (b["stock"] as Array).size(), Dealers.yard(b), Color(0.5, 0.85, 0.6), "%d из %s" % [(b["stock"] as Array).size(), EmpireCheat.num(Dealers.yard(b))])
	for o in b["orders"]:
		ui.info("Едут: %s × %d, через %d ч" % [car_name(String(o["m"])), int(o["n"]), maxi(1, ceili(float(o["at"]) - Factory.now()))], 14, GREY)
	if Dealers.staff_n(b, "seller") == 0:
		ui.info("Нет продавцов: покупатели уходят, не дождавшись. Наймите хотя бы одного или продавайте сами.", 15, Color(1.0, 0.7, 0.4))
	if Dealers.count(b) == 0:
		ui.info("В салоне пусто. Закажите машины у производителей, на своём заводе или выставьте свою.", 15, Color(1.0, 0.7, 0.4))
	ui.section("Работа")
	ui.row("Машины и цены", "Зал, склад, скидки", func() -> void: ui.push("Машины и цены", _cars.bind(id)))
	ui.row("Заказать машины", "Свободных мест: %s" % EmpireCheat.num(Dealers.room_for(b)), func() -> void: ui.push("Заказ", _brands.bind(id)))
	ui.row("Выставить свою машину", "Из вашего гаража", func() -> void: ui.push("Выставить", _offer_own.bind(id)))
	ui.row("Персонал", "Людей: %d • зарплаты %s в день" % [(b["staff"] as Array).size(), m(Dealers.wages(b))], func() -> void: ui.push("Персонал", _staff.bind(id)))
	var pr := Dealers.promo(b)
	ui.row("Акции и реклама", "Идёт: %s, ещё %d дн." % [pr[0], int(b["promo"]["days"])] if not pr.is_empty() else ("Реклама ещё %d дн." % int(b["ads"]) if int(b["ads"]) > 0 else "Сейчас ничего не идёт"), func() -> void: ui.push("Акции", _promos.bind(id)))
	ui.row("Отчёты", "По дням, почему уходят, что берут", func() -> void: ui.push("Отчёты", _reports.bind(id)))
	_toggle("Сами выставлять со склада", "Проданную машину сразу заменяет другая", b, "auto")
	if Dealers.has_staff(b, "manager"):
		_toggle("Управляющий дозаказывает", "Взамен каждой проданной, с вашего завода или у производителя", b, "reorder")
	_tail(id)

func _cars(id: String) -> void:
	var b := Dealers.st(id)
	var by := {}
	for l in [["slots", 0], ["stock", 1]]:
		for c in b[l[0]]:
			if c != null:
				var k := String(c["m"]) + ("#%d" % int(c["u"]) if c.has("rec") else "")
				if not by.has(k):
					by[k] = [0, 0, c]
				by[k][l[1]] += 1
	if by.is_empty():
		ui.info("Машин нет.")
	ui.button("Заполнить зал со склада", func() -> void:
		var n := Dealers.fill_hall(id)
		ui.act("" if n > 0 else "Свободных мест в зале или машин на складе нет.", "В зал выставлено: %d" % n), DARK)
	for k2: String in by:
		var c2: Dictionary = by[k2][2]
		var off := roundi(float(c2["disc"]) * 100.0)
		ui.row(car_name(String(c2["m"])) + (" (ваша)" if c2.has("rec") else ""), "Зал %d, склад %d%s • рынок %s" % [by[k2][0], by[k2][1], " • скидка %d %%" % off if off > 0 else "", m(CarMarket.value(c2["rec"]) if c2.has("rec") else Dealers.market_price(String(c2["m"])))],
			func() -> void: ui.push(car_name(String(c2["m"])), _car.bind(id, String(c2["m"]), int(c2["u"]) if c2.has("rec") else -1)), m(Dealers.ask(b, c2)))

func _car(id: String, model: String, uid: int) -> void:
	var b := Dealers.st(id)
	var hall := []
	var yard := []
	for i in (b["slots"] as Array).size():
		var c: Variant = b["slots"][i]
		if c != null and String(c["m"]) == model and (int(c["u"]) == uid if uid >= 0 else not c.has("rec")):
			hall.append(i)
	for c2 in b["stock"]:
		if String(c2["m"]) == model and (int(c2["u"]) == uid if uid >= 0 else not c2.has("rec")):
			yard.append(c2)
	if hall.is_empty() and yard.is_empty():
		ui.info("Таких машин в салоне больше нет.")
		return
	var one: Dictionary = b["slots"][hall[0]] if not hall.is_empty() else yard[0]
	var market := CarMarket.value(one["rec"]) if one.has("rec") else Dealers.market_price(model)
	ui.info("В зале %d, на складе %d\nРыночная цена %s • вам обошлась в %s" % [hall.size(), yard.size(), m(market), m(int(one["cost"]))], 16)
	var step := 50 if market < 20000 else (500 if market < 200000 else 5000)
	ui.amount("Цена", maxi(int(market * 1.6 / step) * step, step * 4), step, int(one["price"]), "Поставить цену", func(v: int) -> String:
		if uid >= 0:
			one["price"] = v
			Dealers._retag(id)
		else:
			Dealers.set_price(id, model, v)
		return "", "Ценники обновлены", step)
	ui.info("Дороже рынка больше чем на 20 % не берут.", 14, GREY)
	ui.section("Скидка на эту модель")
	var h := HBoxContainer.new()
	ui.body.add_child(h)
	for off: int in [0, 5, 10, 15, 25]:
		var bt := UIStyle.button("%d %%" % off, func() -> void:
			Dealers.set_discount(id, model, off / 100.0)
			ui.act("", "Скидка: %d %%" % off), 16)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if roundi(float(one["disc"]) * 100.0) == off:
			bt.add_theme_color_override("font_color", UIStyle.ACCENT2)
		h.add_child(bt)
	ui.section("Что ещё")
	if not hall.is_empty():
		ui.button("Убрать одну из зала на склад", func() -> void:
			Dealers.to_yard(id, int(hall[0]))
			ui.act("", "Машина на складе"), DARK)
	if not yard.is_empty():
		ui.button("Поставить одну в зал", func() -> void:
			var at := (b["slots"] as Array).find(null)
			if at < 0:
				ui.act("В зале нет свободных мест.", "")
			else:
				Dealers.to_slot(id, int(yard[0]["u"]), at)
				ui.act("", "Машина в зале"), DARK)
	ui.button("Забрать одну себе", func() -> void:
		var rec := Dealers.take_out(id, int((yard[0] if not yard.is_empty() else one)["u"]))
		ui.act("" if not rec.is_empty() else "Машины уже нет.", "Машина ваша и ждёт у механика"), DARK)

func _brands(id: String) -> void:
	var b := Dealers.st(id)
	ui.info("Свободных мест: %s. Привезут через несколько часов." % EmpireCheat.num(Dealers.room_for(b)), 15, GREY)
	if AutoBrand.has_brand():
		ui.row(String(AutoBrand.brand()["name"]), "Ваша марка: моделей %d" % Dealers.catalogue("own").size(), func() -> void: ui.push("Своя марка", _models.bind(id, "own")), "", GREEN)
	var seen := {}
	for md in Dealers.catalogue():
		var br := RealCars.brand_of(VehicleCatalog.spec(String(md)))
		seen[br] = int(seen.get(br, 0)) + 1
	var names := seen.keys()
	names.sort()
	for br2: String in names:
		if br2 != "":
			ui.row(br2, "Моделей: %d" % int(seen[br2]), func() -> void: ui.push(br2, _models.bind(id, br2)))

func _models(id: String, brand: String) -> void:
	var list := Dealers.catalogue(brand)
	if list.is_empty():
		ui.info("Пока нет ни одной модели. Нарисуйте первую в конструкторе.")
	for md: String in list:
		var sp := VehicleCatalog.spec(md)
		var st := Factory.in_store(md)
		ui.row(car_name(md), "%d км/ч • рынок %s%s" % [int(sp["top"]), m(Dealers.market_price(md)), " • на заводе %d" % st if st > 0 else ""], func() -> void: ui.push(car_name(md), _order.bind(id, md)), m(Dealers.maker_price(md)))

func _order(id: String, md: String) -> void:
	var b := Dealers.st(id)
	var sp := VehicleCatalog.spec(md)
	ui.info("%d км/ч • рыночная цена %s" % [int(sp["top"]), m(Dealers.market_price(md))], 16)
	ui.info("Свободных мест: %s" % EmpireCheat.num(Dealers.room_for(b)), 15, GREY)
	var st := Factory.in_store(md)
	if sp.has("own"):
		ui.section("Со своего завода")
		if st > 0:
			for n: int in [1, 5, 10, st]:
				if n <= st:
					ui.row("Привезти %d" % n, "Себестоимость %s, доставка $400 за машину" % m(Factory.unit_cost(md)), func() -> void: ui.act(Dealers.order(id, md, n, "", "factory"), "Автовоз выехал"), m(400 * n), GREEN)
				if n == st:
					break
		else:
			ui.info("На складах ваших заводов этой модели нет.", 15, GREY)
		ui.section("Чужой завод соберёт по вашим чертежам")
	for n2: int in [1, 3, 5, 10, 20] if not EmpireCheat.room() else [1, 5, 20, 100, 500]:
		ui.row("Заказать %d" % n2, "По %s за машину" % m(Dealers.maker_price(md, n2)), func() -> void: ui.act(Dealers.order(id, md, n2), "Заказ принят, скоро привезут"), m(Dealers.maker_price(md, n2) * n2), DARK, Dealers.room_for(b) >= n2)

func _offer_own(id: String) -> void:
	ui.info("Машина уйдёт из вашего гаража и встанет в салон. Непроданную можно забрать обратно.", 15, GREY)
	var n := 0
	for r in Game.owned_vehicles:
		if not Dealers.fits_hall(String(r["model"])):
			continue
		n += 1
		var cid := int(r["id"])
		ui.row(CarMarket.title(r), "%s • %d км" % [r.get("plate", ""), int(CarMarket.km_of(r))], func() -> void: ui.act(Dealers.offer_own(id, cid), "Машина выставлена"), m(CarMarket.value(r)))
	if n == 0:
		ui.info("Своих автомобилей у вас нет.")

func _staff(id: String) -> void:
	var b := Dealers.st(id)
	for r: String in Dealers.ROLE_ORDER:
		ui.info("%s: %d из %d" % [Dealers.ROLES[r][0], Dealers.staff_n(b, r), Dealers.staff_max(b, r)], 15, Color(0.85, 0.87, 0.92) if Dealers.staff_n(b, r) > 0 else GREY)
	_steps("Зарплата", b, "wage", 0.7, 1.5, "от обычной; выше — работают лучше")
	ui.section("Работают у вас")
	if (b["staff"] as Array).is_empty():
		ui.info("Пока никого.")
	for k in (b["staff"] as Array).size():
		var p: Dictionary = b["staff"][k]
		ui.row("%s, %s" % [p["n"], String(Dealers.ROLES[p["r"]][0]).to_lower()], "Мастерство %s • %s в день" % [_stars(int(p["sk"])), m(Dealers.wage_of(b, p))], func() -> void:
			Dealers.fire(id, k)
			ui.act("", "%s больше здесь не работает" % p["n"]), "уволить")
	ui.section("Ищут работу сегодня")
	var list := Dealers.applicants(id)
	for k2 in list.size():
		var q: Dictionary = list[k2]
		ui.row("%s, %s" % [q["n"], String(Dealers.ROLES[q["r"]][0]).to_lower()], "Мастерство %s • %s в день\n%s" % [_stars(int(q["sk"])), m(int(q["w"])), Dealers.ROLES[q["r"]][2]], func() -> void: ui.act(Dealers.hire(id, k2), "Нанят: %s" % q["n"]), "нанять")

static func _stars(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(5 - n)

func _steps(name_t: String, d: Dictionary, key: String, low: float, top: float, sub: String) -> void:
	ui.apps._steps(name_t, d, key, low, top, sub)

func _promos(id: String) -> void:
	var b := Dealers.st(id)
	var now := Dealers.promo(b)
	if not now.is_empty():
		ui.info("Сейчас идёт: %s, ещё %d дн." % [now[0], int(b["promo"]["days"])], 17, Color(0.6, 1.0, 0.65))
		ui.button("Остановить акцию", func() -> void:
			b["promo"] = {}
			Dealers._retag(id)
			ui.act("", "Акция остановлена"), RED)
	ui.section("Акция на 3 дня")
	for p: String in Dealers.PROMO_ORDER:
		var r: Array = Dealers.PROMOS[p]
		ui.row(String(r[0]), "%s • посетителей в %.1f раза больше" % [r[4], float(r[2])], func() -> void: ui.act(Dealers.start_promo(id, p), "Акция началась"), m(Dealers.promo_cost(id, p, 3)))
	ui.section("Реклама")
	ui.row("Реклама в городе на 3 дня", "Посетителей в полтора раза больше%s" % (" • ещё %d дн." % int(b["ads"]) if int(b["ads"]) > 0 else ""), func() -> void: ui.act(Dealers.advertise(id), "Реклама запущена"), m(Dealers.ad_cost(b)))

func _reports(id: String) -> void:
	var b := Dealers.st(id)
	ui.info("Всего продано %d, прибыль за всё время %s" % [int(b["sold"]), m(int(b["total"]))], 17)
	ui.info("Расходы в день: зарплаты %s, здание %s" % [m(Dealers.wages(b)), m(Dealers.costs(b) - Dealers.wages(b))], 15, GREY)
	var all := 0
	for k in b["why"]:
		all += int(b["why"][k])
	if all > 0:
		ui.section("Чем кончаются визиты")
		for k2: String in Dealers.WHY:
			var n := int((b["why"] as Dictionary).get(k2, 0))
			if n > 0:
				ui.gauge(String(Dealers.WHY[k2]), n, all, Color(0.5, 0.9, 0.55) if k2 == "bought" else Color(0.9, 0.55, 0.4), "%d %%" % roundi(100.0 * n / all))
	if not (b["best"] as Dictionary).is_empty():
		ui.section("Лучше всего продаются")
		var ks := (b["best"] as Dictionary).keys()
		ks.sort_custom(func(x: String, y: String) -> bool: return int(b["best"][x]) > int(b["best"][y]))
		for k3: String in ks.slice(0, 5):
			ui.info("%s — %d" % [car_name(k3), int(b["best"][k3])], 16)
	ui.section("Последние дни")
	if (b["log"] as Array).is_empty():
		ui.info("Первый итог будет в полночь.")
	for d in b["log"]:
		ui.info("День %d: посетителей %d, продано %d, выручка %s − машины %s − расходы %s − налог %s = %s" % [int(d["d"]), int(d["vis"]), int(d["sold"]), m(int(d["rev"])), m(int(d["cost"])), m(int(d["run"])), m(int(d["tax"])), m(int(d["profit"]))], 14,
			Color(0.7, 0.95, 0.7) if int(d["profit"]) >= 0 else Color(1.0, 0.6, 0.55))

# ------------------------------------------------------------------ the works
func _factory(id: String) -> void:
	Factory.run(id)
	var b := Factory.st(id)
	var d: Dictionary = b["day"]
	ui.info("Прогноз %s в день" % m(Factory.estimate(id)), 20, UIStyle.MONEY)
	ui.info("Собрано %d, продано %d, брак %d" % [int(b["made"]), int(b["sent"]), int(b["bad"])], 15, GREY)
	ui.info("Сегодня: собрано %d, продано %d на %s" % [int(d["made"]), int(d["sold"]), m(int(d["rev"]))], 16)
	ui.gauge("Склад готовых машин", Factory.stored(b), Factory.store_room(b), Color(0.4, 0.7, 1.0), "%d из %s" % [Factory.stored(b), EmpireCheat.num(Factory.store_room(b))])
	if not AutoBrand.has_brand() or AutoBrand.models().is_empty():
		ui.info("Заводу нечего собирать: нарисуйте модель в конструкторе.", 15, Color(1.0, 0.7, 0.4))
	ui.section("Линии")
	for k in (b["lines"] as Array).size():
		var l: Dictionary = b["lines"][k]
		var why := Factory.why_idle(b, l)
		var nm := car_name(String(l["m"])) if String(l["m"]) != "" else "модель не выбрана"
		ui.row("Линия %d: %s" % [k + 1, nm], "%s • %s" % [String(Factory.TECH[int(l["tech"])][0]).to_lower(), "работает, %.1f машин в час" % Factory.pace(b, l) if why == "" else "стоит: " + why], func() -> void: ui.push("Линия %d" % (k + 1), _line.bind(id, k)), "", DARK if why == "" else Color(0.32, 0.2, 0.12))
	ui.section("Работа")
	ui.row("Материалы", "Хватит на %s" % _mats_text(b), func() -> void: ui.push("Материалы", _mats.bind(id)))
	ui.row("Люди", "Рабочих %d (нужно %d) • зарплаты %s в день" % [int(b["staff"]["worker"]), Factory.workers_needed(b), m(Factory.wages(b))], func() -> void: ui.push("Люди", _workers.bind(id)))
	ui.row("Склад и продажа", "Оптом, в свои салоны, себе", func() -> void: ui.push("Склад завода", _store.bind(id)))
	var on := Factory.deals(id).filter(func(q: Dictionary) -> bool: return bool(q["on"])).size()
	ui.row("Заказы дилеров", "Новых: %d, в работе: %d" % [Factory.deals(id).size() - on, on], func() -> void: ui.push("Заказы дилеров", _deals.bind(id)))
	ui.row("Отчёты", "По дням", func() -> void: ui.push("Отчёты", _factory_log.bind(id)))
	_toggle("Ночная смена", "Линии не стоят ночью, зарплаты и ток в полтора раза дороже", b, "night", func() -> void: Factory.run(id))
	_toggle("Продажа с завода", "Частные покупатели забирают машины прямо со склада", b, "direct")
	_tail(id)

func _mats_text(b: Dictionary) -> String:
	var least := 1 << 20
	if EmpireCheat.mats():
		return "∞ машин"
	for l in b["lines"]:
		if String(l["m"]) != "":
			least = mini(least, Factory.enough_for(b, String(l["m"])))
	return "%d машин" % least if least < 1 << 20 else "первые машины"

func _line(id: String, k: int) -> void:
	Factory.run(id)
	var b := Factory.st(id)
	if k >= (b["lines"] as Array).size():
		return
	var l: Dictionary = b["lines"][k]
	var t := int(l["tech"])
	var why := Factory.why_idle(b, l)
	ui.info("Работает" if why == "" else "Стоит: " + why, 18, Color(0.6, 1.0, 0.65) if why == "" else Color(1.0, 0.7, 0.4))
	ui.info("%s • до %.1f машин в час • рабочих нужно %d • брак %.1f %%" % [Factory.TECH[t][0], float(Factory.TECH[t][2]), int(Factory.TECH[t][3]), Factory.defects(b, l) * 100.0], 15, GREY)
	ui.info("Собрано на этой линии: %d" % int(l["made"]), 15, GREY)
	for c in l["wip"]:
		ui.info("%s: %s" % [Factory.STATIONS[clampi(int(c["s"]), 0, 6)], car_name(String(c["m"]))], 14)
	if String(l["m"]) != "":
		ui.row("Линия", "Остановить или запустить", func() -> void:
			Factory.run(id)
			l["on"] = not bool(l["on"])
			ui.refresh(), "ВКЛ" if bool(l["on"]) else "ВЫКЛ", GREEN if bool(l["on"]) else DARK)
		ui.section("Сколько выпустить")
		ui.info("Осталось: %s" % ("без ограничения" if int(l["left"]) < 0 else str(int(l["left"]))), 15)
		var h := HBoxContainer.new()
		ui.body.add_child(h)
		for n: int in [1, 5, 10, 50, 200, -1]:
			var bt := UIStyle.button("∞" if n < 0 else str(n), func() -> void: ui.act(Factory.set_job(id, k, String(l["m"]), n), "Задание линии изменено"), 16)
			bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(bt)
	ui.section("Какую модель собирать")
	var list := Dealers.catalogue("own")
	if list.is_empty():
		ui.info("Своих моделей ещё нет. Нарисуйте первую в конструкторе.")
	for md: String in list:
		ui.row(car_name(md), "Себестоимость около %s • цена %s" % [m(Factory.car_cost(b, md)), m(int(VehicleCatalog.spec(md)["price"]))], func() -> void: ui.act(Factory.set_job(id, k, md, -1), "Линия собирает: %s" % car_name(md)), "● собирает" if String(l["m"]) == md else "выбрать", GREEN if String(l["m"]) == md else DARK, AutoBrand.can_make(md))
	if t + 1 < Factory.TECH.size():
		ui.section("Модернизация")
		ui.row(String(Factory.TECH[t + 1][0]), "До %.1f машин в час, рабочих %d, брак %.1f %%" % [float(Factory.TECH[t + 1][2]), int(Factory.TECH[t + 1][3]), float(Factory.TECH[t + 1][4]) * 100.0], func() -> void: ui.act(Factory.upgrade(id, k), "Линия обновлена"), m(int(Factory.TECH[t + 1][1])))

func _mats(id: String) -> void:
	Factory.run(id)
	var b := Factory.st(id)
	ui.info("Место на складе: ещё %s т. Цены меняются каждый день: выгодно брать впрок, когда дёшево." % EmpireCheat.num(Factory.mat_room(b)), 15, GREY)
	_toggle("Закупать автоматически", "Как только материалов остаётся мало", b, "buy")
	for k: String in Factory.MAT_ORDER:
		var ix := Factory.mat_index(k)
		var next := Factory.mat_index(k, Game.day + 1)
		ui.section(String(Factory.MATS[k][0]))
		ui.info("Есть %d т • цена %d %% от обычной, завтра %s" % [int(float(b["mats"][k])), roundi(ix * 100.0), "дороже" if next > ix + 0.01 else ("дешевле" if next < ix - 0.01 else "такая же")], 15, Color(0.6, 1.0, 0.65) if ix < 0.95 else (Color(1.0, 0.7, 0.5) if ix > 1.08 else GREY))
		var h := HBoxContainer.new()
		ui.body.add_child(h)
		for n: int in [20, 100, 500] if not EmpireCheat.room() else [500, 5000, 50000]:
			var bt := UIStyle.button("+%d т\n%s" % [n, m(int(n * 1000.0 * ix * (0.95 if n >= 500 else 1.0)))], func() -> void: ui.act(Factory.buy_mat(id, k, n), "Материалы на складе"), 15)
			bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(bt)

func _workers(id: String) -> void:
	var b := Factory.st(id)
	_steps("Зарплата", b, "wage", 0.7, 1.5, "от обычной; выше — работают быстрее")
	for r: String in Factory.ROLE_ORDER:
		var q: Array = Factory.ROLES[r]
		ui.section("%s: %d%s" % [q[0], int(b["staff"][r]), " (нужно %d)" % Factory.workers_needed(b) if r == "worker" else ""])
		ui.info("%s • %s в день" % [q[2], m(int(float(q[1]) * float(b["wage"])))], 14, GREY)
		var h := HBoxContainer.new()
		ui.body.add_child(h)
		for n: int in ([-10, -1, 1, 10] if r == "worker" else [-1, 1]):
			var bt := UIStyle.button("%+d" % n, func() -> void: ui.act(Factory.hire(id, r, n) if int(b["staff"][r]) + n >= 0 else "Столько людей здесь не работает.", "Готово"), 17)
			bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(bt)

func _store(id: String) -> void:
	Factory.run(id)
	var b := Factory.st(id)
	if (b["store"] as Dictionary).is_empty():
		ui.info("Готовых машин на складе нет.")
	for md: String in b["store"]:
		var n := int(b["store"][md]["n"])
		ui.section("%s: %d" % [car_name(md), n])
		ui.info("Себестоимость %s • цена в салоне %s" % [m(int(b["store"][md]["cost"])), m(int(VehicleCatalog.spec(md)["price"]))], 14, GREY)
		for q: int in [1, 5, 20, n]:
			if q <= n:
				ui.row("Продать оптом: %d" % q, "По %s, чем больше за день, тем дешевле" % m(Factory.wholesale_price(b, md, q) / q), func() -> void: ui.act(Factory.wholesale(id, md, q), "Продано"), m(Factory.wholesale_price(b, md, q)))
				if q == n:
					break
		for did: String in Dealers.owned():
			var room := Dealers.room_for(Dealers.st(did))
			var k := mini(mini(n, room), 10 if not EmpireCheat.room() else 1000)
			if k > 0:
				ui.row("В салон «%s»: %d" % [Dealers.st(did)["name"], k], "Свободных мест %s" % EmpireCheat.num(room), func() -> void: ui.act(Dealers.order(did, md, k, "", "factory"), "Автовоз выехал"), m(400 * k), GREEN)
		ui.button("Забрать одну себе", func() -> void: ui.act("" if not Factory.take_out(id, md).is_empty() else "Машины уже нет.", "Машина ваша и ждёт у механика"), DARK)

func _deals(id: String) -> void:
	Factory.run(id)
	var l := Factory.deals(id)
	ui.info("Дилеры города заказывают партии. Успеете в срок — марку узнают лучше, нет — репутация упадёт. Машины уходят со склада сами, один водитель везёт до 25 в день.", 15, GREY)
	if l.is_empty():
		ui.info("Сегодня заказов нет.")
	for k in l.size():
		var q: Dictionary = l[k]
		var sum := m(int(q["p"]) * int(q["n"]))
		if bool(q["on"]):
			ui.gauge("«%s»: %s, до дня %d" % [q["who"], car_name(String(q["m"])), int(q["by"])], int(q["sent"]), int(q["n"]), Color(0.5, 0.9, 0.55), "%d из %d" % [int(q["sent"]), int(q["n"])])
		else:
			ui.row("«%s»: %s × %d" % [q["who"], car_name(String(q["m"])), int(q["n"])], "По %s • до дня %d (сегодня %d) • принять" % [m(int(q["p"])), int(q["by"]), Game.day], func() -> void: ui.act(Factory.accept(id, k), "Заказ принят"), sum)

func _factory_log(id: String) -> void:
	var b := Factory.st(id)
	ui.info("Прибыль за всё время: %s" % m(int(b["total"])), 17)
	ui.info("Расходы в день: зарплаты %s, ток %s, здание %s" % [m(Factory.wages(b)), m(Factory.energy(b)), m(int(Factory.size_row(b)[6]))], 15, GREY)
	if (b["log"] as Array).is_empty():
		ui.info("Первый итог будет в полночь.")
	for d in b["log"]:
		ui.info("День %d: собрано %d, брак %d, продано %d, выручка %s − материалы %s − расходы %s = %s" % [int(d["d"]), int(d["made"]), int(d["bad"]), int(d["sold"]), m(int(d["rev"])), m(int(d["mat"])), m(int(d["run"])), m(int(d["profit"]))], 14,
			Color(0.7, 0.95, 0.7) if int(d["profit"]) >= 0 else Color(1.0, 0.6, 0.55))

# ------------------------------------------------------------------ the car park
func _parking(id: String) -> void:
	var b := Parking.st(id)
	var cars := Parking.cars(id)
	ui.info("Этажей: %d • содержание %s в день" % [int(b["floors"]), m(Parking.costs(b))], 16)
	ui.gauge("Занято", cars.size(), Parking.capacity(id), Color(0.4, 0.7, 1.0), "%d из %d" % [cars.size(), Parking.capacity(id)])
	var worth := 0
	for r in cars:
		worth += CarMarket.value(r)
	ui.info("Стоимость машин здесь: %s" % m(worth), 15, GREY)
	if not cars.is_empty():
		ui.row("Осмотреть коллекцию", "Машины одна за другой, со всех сторон", func() -> void: CollectionView.open(world, cars), "", GREEN)
	ui.row("Поставить сюда машину", "Перегонит парковщик", func() -> void: ui.push("Поставить машину", _bring.bind(id)))
	ui.section("Машины")
	if cars.is_empty():
		ui.info("Пока пусто. Заезжайте в павильон на своей машине, и лифт опустит её вниз.")
	var list := cars.duplicate()
	list.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.get("place", 0)) < int(y.get("place", 0)))
	for r2 in list.slice(0, 120):
		var cid := int(r2["id"])
		ui.row(CarMarket.title(r2), Parking.place_text(b, int(r2.get("place", 0))), func() -> void: ui.push(CarMarket.title(r2), _parked.bind(id, cid)))
	if list.size() > 120:
		ui.info("…и ещё %d" % (list.size() - 120), 15, GREY)
	_tail(id)

func _bring(id: String) -> void:
	var n := 0
	for r in collection():
		if String(r.get("garage", "")) == Parking.pid(id):
			continue
		n += 1
		ui.row(CarMarket.title(r), CarMarket.place_name(String(r.get("garage", ""))), func() -> void: ui.act(bring(world, id, r), "Машина на месте: %s" % Parking.place_text(Parking.st(id), int(r.get("place", 0)))), "$50")
	if n == 0:
		ui.info("Все ваши машины уже здесь.")
	elif n > 1:
		ui.button("Перегнать все ($%d)" % (n * 50), func() -> void:
			var done := 0
			var e := ""
			for r2 in collection():
				if String(r2.get("garage", "")) != Parking.pid(id):
					e = bring(world, id, r2)
					if e == "":
						done += 1
			ui.act(e if done == 0 else "", "Перегнали машин: %d" % done), DARK)

## the valet fetches a car, wherever it stands
static func bring(w: GameWorld, id: String, r: Dictionary) -> String:
	var cid := int(r["id"])
	var out: Variant = w.spawner.owned_spawned.get(cid)
	if is_instance_valid(out) and (out as Vehicle) == w.player.vehicle:
		return "Вы сейчас за рулём этой машины."
	if Parking.free_place(id) < 0:
		return "Свободных мест нет."
	if not Game.spend(50, "Парковщик"):
		return "Не хватает денег."
	if is_instance_valid(out):
		w.spawner.save_owned_state()
		w.spawner.owned_spawned.erase(cid)
		(out as Node).queue_free()
	Parking.put(id, r)
	return ""

func _parked(id: String, cid: int) -> void:
	var r := Game.get_owned_vehicle(cid)
	if r.is_empty() or String(r.get("garage", "")) != Parking.pid(id):
		ui.info("Этой машины здесь уже нет.")
		return
	var b := Parking.st(id)
	ui.info("%s • %s • %d км" % [Parking.place_text(b, int(r["place"])), r.get("plate", ""), int(CarMarket.km_of(r))], 16)
	ui.info("Стоит %s" % m(CarMarket.value(r)), 18, UIStyle.MONEY)
	var here := world.empire.garage.open_id == id
	var near := here or (world.map_pos().distance_to(Land.place(id)["pos"]) < 130.0 and world.interactions.inside == null)
	ui.button("Перейти к машине", func() -> void:
		if world.player.vehicle != null:
			ui.toast("Сначала выйдите из машины.", false)
			return
		world.hud._close_overlay()
		world.empire.garage.go_to_car(id, r), GREEN, near)
	if not near:
		ui.info("Быстрый переход работает рядом с паркингом и внутри него.", 14, GREY)
	ui.row("Вызвать к себе", "Механик пригонит на ближайшую дорогу", func() -> void:
		if here:
			ui.toast("Вы уже в паркинге: садитесь за руль прямо здесь.", false)
		elif is_instance_valid(world.spawner.owned_spawned.get(cid)):
			ui.toast("Машина уже на улице.", false)
		elif not world.spawner.road_here(world.map_pos()):
			ui.toast("Здесь нет дорог: машину не довезти.", false)
		elif Game.spend(50, "Механик"):
			world.spawner.deliver_owned(cid, world.map_pos())
			ui.toast("Машина ждёт на ближайшей дороге"), "$50")
	ui.button("Осмотреть со всех сторон", func() -> void: CollectionView.open(world, Parking.cars(id), Parking.cars(id).find(r)), DARK)
