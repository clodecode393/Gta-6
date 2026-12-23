class_name PhoneUnder
extends PhoneSky
## «Подземный город» in the app «Империя».

static var _it: PhoneUnder

static func at(u: PhoneUI, w: GameWorld) -> PhoneUnder:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneUnder.new()
	_it.ui = u
	_it.world = w
	return _it

func _hours(h: float) -> String:
	return Lang.t("%d ч %02d мин") % [int(h), int(fposmod(h, 1.0) * 60.0)]

func home() -> void:
	if not UnderCity.has():
		ui.info(m(UnderCity.PRICE), 32, UIStyle.MONEY)
		ui.info("Комплекс под островом Надежды: до восьми уровней вниз. Жильё, магазины, офисы, склады, гараж, сад и своя станция метро. А тоннель свяжет остров с Сан-Мирадо, и туда можно будет ездить на машине.", 16)
		var e := LineEdit.new()
		e.placeholder_text = "Название"
		e.max_length = 20
		ui.body.add_child(e)
		ui.button("Купить подземный город", func() -> void: ui.act(UnderCity.found(e.text), "Подземный город ваш!"), GREEN)
	else:
		var net := int(UnderCity.rent() + UnderCity.toll()) - UnderCity.upkeep()
		ui.info("«%s» • людей: %d" % [UnderCity.title(), UnderCity.people()], 18)
		ui.row("Доход в день", "Аренда %s + тоннель %s − содержание %s" % [m(int(UnderCity.rent())), m(int(UnderCity.toll())), m(UnderCity.upkeep())], Callable(), m(net), GREEN if net >= 0 else RED)
		ui.gauge("Уют", UnderCity.comfort(), 100.0, GREEN, "%d %%" % int(UnderCity.comfort()))
		ui.gauge("Занято помещений", UnderCity.fill() * 100.0, 100.0, Color(0.3, 0.6, 0.95), "%d %%" % int(UnderCity.fill() * 100.0))
		ui.section("Уровни")
		for i in UnderCity.levels().size():
			var l: Dictionary = UnderCity.levels()[i]
			var left := float(l["left"])
			ui.row("−%d  %s" % [i + 1, Lang.t(String(UnderCity.KINDS[l["k"]][0]))], Lang.t("строится, ещё %s") % _hours(left) if left > 0.0 else Lang.t(String(UnderCity.KINDS[l["k"]][1])), func() -> void: ui.push("Перестроить", _again.bind(i)), "", DARK, left <= 0.0)
		if UnderCity.levels().size() < UnderCity.MOST:
			ui.row("Копать глубже", "Новый уровень −%d" % (UnderCity.levels().size() + 1), func() -> void: ui.push("Новый уровень", _new), "", Color(0.15, 0.35, 0.6))
		ui.section("Системы")
		for k: String in UnderCity.SORDER:
			var s: Array = UnderCity.SYSTEMS[k]
			var lv := UnderCity.sys(k)
			ui.row(s[0], "%s • %s" % [Lang.t("уровень %d") % lv, Lang.t(String(s[1]))], func() -> void: ui.act(UnderCity.better(k), "Готово"), m(int(s[2][lv - 1])) if lv < 3 else "✓", DARK, lv < 3)
		ui.section("Тоннель в Сан-Мирадо")
		if UnderCity.tunnel_open():
			ui.info("Открыт. Въезжайте прямо на машине.", 16, Color(0.6, 0.95, 0.7))
			ui.button("Маршрут к въезду в Сан-Мирадо", func() -> void: ui.go_to(UnderWorld.CITY, "Тоннель"), DARK)
		elif UnderCity.tunnel_dug():
			ui.info("Щит идёт под морем, ещё %s" % _hours(float(UnderCity.st()["tunnel"])), 16, WARN)
		else:
			ui.info("Дорога под морем: машины поедут на остров, водители заплатят за проезд.", 15, GREY)
			ui.button("Построить тоннель за %s" % m(UnderCity.TUNNEL), func() -> void: ui.act(UnderCity.dig_tunnel(), "Щит пошёл"), Color(0.15, 0.35, 0.6))
	ui.section("Дорога")
	ui.button("Маршрут к лифтам", func() -> void: ui.go_to(world.under.hall_door(), "Подземный город"), DARK)
	ui.button("Катер на остров — $180", func() -> void:
		var e2 := world.city.can_travel()
		if e2 != "":
			ui.act(e2, "")
			return
		world.hud._close_overlay()
		var e3 := world.city.travel()
		if e3 != "":
			world.hud.notify(e3), DARK)

func _new() -> void:
	for k: String in UnderCity.ORDER:
		var q: Array = UnderCity.KINDS[k]
		ui.row(q[0], q[1], func() -> void:
			var e := UnderCity.dig(k)
			if e == "":
				ui.back()
			ui.act(e, "Проходчики начали работу"), m(UnderCity.price(k)))

func _again(i: int) -> void:
	for k: String in UnderCity.ORDER:
		var q: Array = UnderCity.KINDS[k]
		if String(UnderCity.levels()[i]["k"]) != k:
			ui.row(q[0], q[1], func() -> void:
				var e := UnderCity.rebuild(i, k)
				if e == "":
					ui.back()
				ui.act(e, "Перестройка началась"), m(int(float(q[2]) * 0.6)))
