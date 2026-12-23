class_name PhoneCity
extends PhoneSky
## «Свой город» in the app «Империя»: buying the land, the state of the city, the way there, the plan.

static var _it: PhoneCity

static func at(u: PhoneUI, w: GameWorld) -> PhoneCity:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneCity.new()
	_it.ui = u
	_it.world = w
	return _it

func home() -> void:
	if not OwnCity.has():
		ui.info(m(OwnCity.LAND), 32, UIStyle.MONEY)
		ui.info("Остров Надежды: 108 кварталов на берегу океана, и всё ваше. Прокладывайте улицы, стройте дома, небоскрёбы, школы, больницы, парки. Люди приедут, если им будет удобно, и будут платить налоги.", 16)
		ui.info("Первая территория у пристани входит в цену, остальные восемь докупаются.", 15, GREY)
		var e := LineEdit.new()
		e.placeholder_text = "Название города"
		e.max_length = 22
		ui.body.add_child(e)
		ui.button("Основать город", func() -> void: ui.act(OwnCity.found(e.text), "Город основан!"), GREEN)
	else:
		var n := OwnCity.now()
		ui.info(Life.fmt(int(n["pop"])), 34, UIStyle.ACCENT2)
		ui.info("%s • жителей из %s возможных" % [Lang.t(String(OwnCity.RANKS[OwnCity.rank()][1])), Life.fmt(int(n["rooms"]))], 16, GREY)
		ui.gauge("Довольны городом", float(n["joy"]), 100.0, GREEN if float(n["joy"]) > 60.0 else RED, "%d %%" % int(n["joy"]))
		var w := OwnCity.wish()
		if w != "":
			ui.info("Больше всего не хватает: %s" % Lang.t(String(OwnCity.NEEDS[w][0])).to_lower(), 16, Color(1.0, 0.8, 0.45))
		ui.row("Бюджет", "Доход минус расходы в день", Callable(), m(int(n["net"])), GREEN if float(n["net"]) >= 0.0 else RED)
		ui.button("План города", func() -> void: world.hud.open_city(), GREEN)
		ui.row("Побережье", "Набережная, пляж, яхт-клуб, порт, гидроаэропорт, отель", func() -> void: ui.push("Побережье", _coast), m(int(Coast.income() - Coast.upkeep())), Color(0.08, 0.35, 0.5))
	ui.section("Дорога")
	ui.button("Катер на остров — $180", func() -> void:
		var e2 := world.city.can_travel()
		if e2 != "":
			ui.act(e2, "")
			return
		world.hud._close_overlay()
		var e3 := world.city.travel()
		if e3 != "":
			world.hud.notify(e3), DARK)
	ui.button("Маршрут к пристани", func() -> void: ui.go_to(world.city.pier(), "Остров Надежды"), DARK)

func _coast() -> void:
	ui.info("Море кормит город: сюда приезжают туристы. Чем больше жителей, тем больше гостей. Всё вместе приносит больше, чем по отдельности.", 16)
	ui.row("Доход в день", "Гости и порт %s − содержание %s" % [m(int(Coast.income())), m(int(Coast.upkeep()))], Callable(), m(int(Coast.income() - Coast.upkeep())), GREEN if Coast.income() >= Coast.upkeep() else RED)
	for k: String in Coast.ORDER:
		var q: Array = Coast.PARTS[k]
		var lv := Coast.lv(k)
		ui.row(q[0], "%s • %s" % [Lang.t("уровень %d") % lv if lv > 0 else Lang.t("не построен"), Lang.t(String(q[1]))], func() -> void: ui.act(Coast.build(k), "Готово"), m(int(q[2][lv])) if lv < 2 else "✓", DARK, lv < 2)
	ui.button("Маршрут к берегу", func() -> void: ui.go_to(world.coast.on(-1290.0, world.coast.shore(-1290.0, 2.6) - 10.0), "Побережье"), DARK)
