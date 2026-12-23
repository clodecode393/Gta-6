class_name PhoneResort
extends PhoneSky
## «Курорт» in the app «Империя».

static var _it: PhoneResort

static func at(u: PhoneUI, w: GameWorld) -> PhoneResort:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneResort.new()
	_it.ui = u
	_it.world = w
	return _it

func home() -> void:
	if not Resort.has():
		ui.info(m(Resort.PRICE), 32, UIStyle.MONEY)
		ui.info("Коралловая бухта: белый песок и место для большого курорта. Гостиницы, рестораны, бассейны с горками, сцена, кино под звёздами, колесо обозрения, магазины и экскурсии.", 16)
		var e := LineEdit.new()
		e.placeholder_text = "Название курорта"
		e.max_length = 20
		ui.body.add_child(e)
		ui.button("Купить остров", func() -> void: ui.act(Resort.found(e.text), "Остров ваш!"), GREEN)
	else:
		var s := Resort.st()
		ui.info("«%s» • гостей: %s • известность %d" % [Resort.title(), Life.fmt(int(Resort.guests())), int(float(s["fame"]))], 17)
		ui.row("Доход в день", "Номера %s + развлечения %s − содержание %s" % [m(int(Resort.room_money())), m(int(Resort.fun_money())), m(Resort.upkeep())], Callable(), m(Resort.net()), GREEN if Resort.net() >= 0 else RED)
		ui.gauge("Занято номеров", Resort.sleepers() * 0.5, maxf(Resort.rooms(), 1.0), Color(0.3, 0.6, 0.95), "%d / %d" % [int(Resort.sleepers() * 0.5), Resort.rooms()])
		ui.info("Номер на ночь: $%d (гости ждут около $%d)" % [int(s["room"]), int(Resort.fair())], 18, Color.WHITE)
		ui.button("Дешевле на $5", func() -> void:
			Resort.set_room(int(s["room"]) - 5)
			ui.refresh(), DARK)
		ui.button("Дороже на $5", func() -> void:
			Resort.set_room(int(s["room"]) + 5)
			ui.refresh(), DARK)
		ui.section("Концерт")
		var e2 := Resort.can_show()
		if e2 != "":
			ui.info(e2, 15, GREY)
		else:
			for i in Resort.STARS.size():
				ui.row(Resort.STARS[i][0], "Зрители приедут со всех островов" if i < Resort.lv("stage") else "Нужна сцена побольше", func() -> void: ui.act(Resort.hold_show(i), "Концерт объявлен!"), m(int(Resort.STARS[i][1])), Color(0.45, 0.15, 0.4), i < Resort.lv("stage"))
		ui.section("Строительство")
		for p: String in Resort.ORDER:
			var q: Array = Resort.PARTS[p]
			var lv := Resort.lv(p)
			ui.row(q[0], "%s • %s" % [Lang.t("уровень %d") % lv if lv > 0 else Lang.t("не построен"), Lang.t(String(q[1]))], func() -> void: ui.act(Resort.build(p), "Готово"), m(int(q[2][lv])) if lv < 3 else "✓", DARK, lv < 3)
	ui.section("Дорога")
	ui.button("Катер на Коралловый остров — $%d" % 160, func() -> void:
		var e3 := world.city.can_travel() if not world.is_there(Resort.ID) else "Вы уже на острове."
		if world.is_there(OwnCity.ID) and e3 == "Вы уже на острове.":
			e3 = ""
		if e3 != "" or not Game.spend(160, "Катер на остров"):
			ui.act(e3 if e3 != "" else "Не хватает денег", "")
			return
		world.hud._close_overlay()
		FirmTravel.go(world.resort.pier(Resort.ID), 0.8, "Катер прибыл на Коралловый остров"), DARK)
