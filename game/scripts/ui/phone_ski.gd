class_name PhoneSki
extends PhoneSky
## «Горнолыжный курорт» in the app «Империя».

static var _it: PhoneSki

static func at(u: PhoneUI, w: GameWorld) -> PhoneSki:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneSki.new()
	_it.ui = u
	_it.world = w
	return _it

func home() -> void:
	if not Ski.has():
		ui.info(m(Ski.PRICE), 32, UIStyle.MONEY)
		ui.info("Белая гора: снег круглый год и пять трасс, которые ждут хозяина. Стройте подъёмники, отель, ресторан и прокат, продавайте билеты, проводите соревнования. И катайтесь сами.", 16)
		var e := LineEdit.new()
		e.placeholder_text = "Название курорта"
		e.max_length = 20
		ui.body.add_child(e)
		ui.button("Купить горы", func() -> void: ui.act(Ski.found(e.text), "Горы ваши!"), GREEN)
	else:
		ui.info("«%s» • гостей в день: %s • известность %d" % [Ski.title(), Life.fmt(int(Ski.guests())), int(float(Ski.st()["fame"]))], 17)
		ui.row("Доход в день", "Билеты %s + дома %s − содержание %s" % [m(int(Ski.tickets())), m(int(Ski.houses())), m(Ski.upkeep())], Callable(), m(Ski.net()), GREEN if Ski.net() >= 0 else RED)
		var fee := int(Ski.st()["fee"])
		ui.info("Билет на день: $%d" % fee, 18, Color.WHITE)
		ui.button("Дешевле на $5", func() -> void:
			Ski.set_fee(fee - 5)
			ui.refresh(), DARK)
		ui.button("Дороже на $5", func() -> void:
			Ski.set_fee(fee + 5)
			ui.refresh(), DARK)
		var e2 := Ski.can_cup()
		ui.row("Соревнования", e2 if e2 != "" else "Зрители, слава и призы. В день соревнований медали приносят деньги и вам", func() -> void: ui.act(Ski.hold_cup(), "Соревнования объявлены!"), m(Ski.CUP), Color(0.5, 0.35, 0.1), e2 == "")
		ui.section("Трассы")
		for r: String in Ski.RORDER:
			var q: Array = Ski.RUNS[r]
			var b := float((Ski.st()["best"] as Dictionary).get(r, 0.0))
			if (Ski.st()["runs"] as Array).has(r):
				ui.row("%s, %s" % [Lang.t(String(q[0])), Lang.t(String(q[1]))], ("%d м • %s" % [int(Ski.length(r)), (Lang.t("рекорд %.1f с") % b) if b > 0.0 else Lang.t("золото за %d с") % int(q[7])]) if Ski.run_open(r) else Lang.t("нужен подъёмник: %s") % Lang.t(String(Ski.LIFTS[q[6]][0])), Callable(), "✓" if Ski.run_open(r) else "!", GREEN if Ski.run_open(r) else Color(0.45, 0.3, 0.1))
			else:
				ui.row("%s, %s" % [Lang.t(String(q[0])), Lang.t(String(q[1]))], "Проложить: %d м" % int(Ski.length(r)), func() -> void: ui.act(Ski.build_run(r), "Трасса готова"), m(int(q[4])))
		ui.section("Подъёмники")
		for l: String in Ski.LORDER:
			var has: bool = (Ski.st()["lifts"] as Array).has(l)
			ui.row(Ski.LIFTS[l][0], "Людей в час: %d" % int(Ski.LIFTS[l][4]), func() -> void: ui.act(Ski.build_lift(l), "Подъёмник работает"), "✓" if has else m(int(Ski.LIFTS[l][3])), GREEN if has else DARK, not has)
		ui.section("Посёлок")
		for h: String in Ski.HORDER:
			var lv := Ski.lv(h)
			ui.row(Ski.HOUSES[h][0], "%s • %s" % [Lang.t("уровень %d") % lv if lv > 0 else Lang.t("не построен"), Lang.t(String(Ski.HOUSES[h][1]))], func() -> void: ui.act(Ski.build_house(h), "Готово"), m(int(Ski.HOUSES[h][2][lv])) if lv < 3 else "✓", DARK, lv < 3)
	ui.section("Дорога")
	ui.button("Катер на Белую гору — $180", func() -> void:
		var e3 := world.city.can_travel() if not world.is_there(Ski.ID) else "Вы уже на острове."
		if world.is_there(OwnCity.ID) and e3 == "Вы уже на острове.":
			e3 = ""
		if e3 != "" or not Game.spend(180, "Катер на остров"):
			ui.act(e3 if e3 != "" else "Не хватает денег", "")
			return
		world.hud._close_overlay()
		FirmTravel.go(world.ski.pier(), 0.8, "Катер прибыл к Белой горе"), DARK)
	ui.button("Маршрут к посёлку", func() -> void: ui.go_to(world.ski.at(SkiWorld.V), "Белая гора"), DARK)
