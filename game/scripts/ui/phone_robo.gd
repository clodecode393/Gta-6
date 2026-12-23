class_name PhoneRobo
extends PhoneSky
## «Завод роботов» in the app «Империя».

static var _it: PhoneRobo

static func at(u: PhoneUI, w: GameWorld) -> PhoneRobo:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneRobo.new()
	_it.ui = u
	_it.world = w
	return _it

func home() -> void:
	if not Robo.has():
		ui.info(m(Robo.PRICE), 32, UIStyle.MONEY)
		ui.info("Цех у Фермерской дороги, в котором работают роботы. До шести линий на выбор: детали, двигатели, диски, шины, электроника, бытовая техника, стройматериалы, запчасти. Свои детали удешевляют и ваш автозавод.", 16)
		var e := LineEdit.new()
		e.placeholder_text = "Название завода"
		e.max_length = 20
		ui.body.add_child(e)
		ui.button("Купить завод", func() -> void: ui.act(Robo.found(e.text), "Завод ваш!"), GREEN)
	else:
		var s := Robo.st()
		ui.info("«%s» • линий: %d из %d • имя на рынке: %d" % [Robo.title(), Robo.lines().size(), Robo.MOST, int(float(s["fame"]))], 17)
		ui.row("Доход в день", "По сегодняшним ценам, брак %.1f %%, содержание %s" % [Robo.rejects() * 100.0, m(Robo.upkeep())], Callable(), m(Robo.net()), GREEN if Robo.net() >= 0 else RED)
		ui.gauge("Склад", Robo.pallets(), Robo.room(), Color(0.3, 0.6, 0.95), "%d / %d" % [int(Robo.pallets()), int(Robo.room())])
		ui.section("Линии")
		for i in Robo.lines().size():
			var l: Dictionary = Robo.lines()[i]
			var state := Lang.t("сломана") if float(l["down"]) > 0.0 else (Lang.t("стоит") if not bool(l["on"]) else Lang.t("%d шт. в день") % int(Robo.rate(l)))
			ui.row("%d. %s" % [i + 1, Lang.t(String(Robo.GOODS[l["k"]][0]))], "%s • %s" % [Lang.t(String(Robo.ROBOTS[int(l["lv"]) - 1])), state], func() -> void: ui.push("Линия", _one.bind(i)), "", RED if float(l["down"]) > 0.0 else DARK)
		if Robo.lines().size() < Robo.MOST:
			ui.row("Поставить линию", "Восемь видов товаров", func() -> void: ui.push("Новая линия", _new.bind(-1)), "", Color(0.15, 0.35, 0.6))
		ui.section("Товар на складе")
		ui.button("Продавать сразу: %s" % Lang.t("да" if bool(s["auto"]) else "нет, жду хорошей цены"), func() -> void:
			s["auto"] = not bool(s["auto"])
			ui.refresh(), GREEN if bool(s["auto"]) else DARK)
		for k: String in Robo.ORDER:
			var n := Robo.count(k)
			if n > 0:
				ui.row(Robo.GOODS[k][0], "%d шт. по $%d • цена %d %% от обычной, завтра %d %%" % [n, int(Robo.price(k)), int(Robo.index(k) * 100.0), int(Robo.index(k, Game.day + 1) * 100.0)], func() -> void: ui.act(Robo.sell(k, n), "Продано"), m(int(Robo.price(k) * n)), GREEN)
		ui.section("Заказы")
		for i2 in (s["orders"] as Array).size():
			var o: Dictionary = s["orders"][i2]
			ui.row(String(o["who"]), "%s: %d из %d шт. • до дня %d" % [Lang.t(String(Robo.GOODS[o["k"]][0])), Robo.count(o["k"]), int(o["n"]), int(o["till"])], func() -> void: ui.act(Robo.deliver(i2), "Заказ сдан!"), m(int(o["pay"])), GREEN, Robo.count(o["k"]) >= int(o["n"]))
		for i3 in Robo.offers().size():
			var f: Dictionary = Robo.offers()[i3]
			ui.row(String(f["who"]), "Просят: %s, %d шт. • до дня %d • цена +%d %%" % [Lang.t(String(Robo.GOODS[f["k"]][0])), int(f["n"]), int(f["till"]), int(round((float(f["k2"]) - 1.0) * 100.0))], func() -> void: ui.act(Robo.accept(i3), "Заказ ваш"), m(int(f["pay"])), DARK)
		ui.section("Люди и контроль")
		ui.info("Инженеров: %d. На каждую линию нужен один: без него поломку чинят сутки." % int(s["men"]), 15, GREY if int(s["men"]) >= Robo.lines().size() else WARN)
		ui.button("Нанять инженера: %s в день" % m(Robo.WAGE), func() -> void:
			Robo.hire(1)
			ui.refresh(), DARK)
		ui.button("Уволить инженера", func() -> void:
			Robo.hire(-1)
			ui.refresh(), DARK)
		var c := int(s["check"])
		ui.row("Контроль качества", "%s • брак %.1f %%" % [Lang.t(String(Robo.CHECK[c][0])), float(Robo.CHECK[c][2]) * 100.0], func() -> void: ui.act(Robo.better_check(), "Готово"), m(int(Robo.CHECK[c + 1][1])) if c < 3 else "✓", DARK, c < 3)
		var st := int(s["store"])
		ui.row("Склад", "%s • паллет: %d" % [Lang.t(String(Robo.STORE[st][0])), int(Robo.STORE[st][2])], func() -> void: ui.act(Robo.better_store(), "Готово"), m(int(Robo.STORE[st + 1][1])) if st < 2 else "✓", DARK, st < 2)
		if Robo.help("mats") > 0.0 or Robo.help("fix") > 0.0 or Robo.help("upkeep") > 0.0:
			ui.info("Помощь империи: автозаводу материалов нужно на %d %% меньше, ремонт в мастерских дешевле на %d %%, содержание зданий на %d %%." % [int(round(Robo.help("mats") * 100.0)), int(round(Robo.help("fix") * 100.0)), int(round(Robo.help("upkeep") * 100.0))], 15, Color(0.6, 0.95, 0.7))
	ui.section("Дорога")
	ui.button("Маршрут к заводу", func() -> void: ui.go_to(world.robo.door(), "Завод роботов"), DARK)

func _new(at_line: int) -> void:
	for k: String in Robo.ORDER:
		var g: Array = Robo.GOODS[k]
		var c := int(g[1]) if at_line < 0 else int(g[1]) / 4
		ui.row(g[0], "%d шт. в день • себестоимость $%d • цена $%d" % [int(g[2]), int(g[3]), int(float(g[4]) * Robo.index(k))], func() -> void:
			var err := Robo.add_line(k) if at_line < 0 else Robo.change(at_line, k)
			ui.act(err, "Линия готова")
			if err == "":
				ui.back(), m(c), DARK)

func _one(i: int) -> void:
	if i >= Robo.lines().size():
		return
	var l: Dictionary = Robo.lines()[i]
	ui.info(Lang.t(String(Robo.GOODS[l["k"]][0])), 22, Color.WHITE)
	ui.info("%s • %d шт. в день" % [Lang.t(String(Robo.ROBOTS[int(l["lv"]) - 1])), int(Robo.rate(l))], 16)
	if float(l["down"]) > 0.0:
		ui.info("Линия сломана. Почините её у пульта в цехе или ждите инженера.", 15, WARN)
	ui.button("Остановить линию" if bool(l["on"]) else "Запустить линию", func() -> void:
		l["on"] = not bool(l["on"])
		Robo.rev += 1
		ui.refresh(), DARK)
	if int(l["lv"]) < 3:
		ui.row("Роботы лучше", "%s: быстрее в %.1f раза" % [Lang.t(String(Robo.ROBOTS[int(l["lv"])])), Robo.SPEED[int(l["lv"])] / Robo.SPEED[int(l["lv"]) - 1]], func() -> void: ui.act(Robo.better(i), "Готово"), m(Robo.better_price(l)), Color(0.15, 0.35, 0.6))
	ui.row("Делать другое", "Переналадка стоит четверть цены линии", func() -> void: ui.push("Переналадка", _new.bind(i)), "", DARK)
