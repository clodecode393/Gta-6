class_name PhoneExpo
extends PhoneSky
## «Выставочный центр» in the app «Империя».

static var _it: PhoneExpo
var _ads := 1
var _fee := {}

static func at(u: PhoneUI, w: GameWorld) -> PhoneExpo:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneExpo.new()
	_it.ui = u
	_it.world = w
	return _it

func home() -> void:
	if not Expo.has():
		ui.info(m(Expo.PRICE), 32, UIStyle.MONEY)
		ui.info("Стеклянный выставочный центр у Фермерской дороги. Показывайте свои машины, самолёты и яхты, проводите премьеры, технологические недели и бизнес-форумы. После показа модель покупают чаще.", 16)
		var e := LineEdit.new()
		e.placeholder_text = "Название центра"
		e.max_length = 20
		ui.body.add_child(e)
		ui.button("Купить выставочный центр", func() -> void: ui.act(Expo.found(e.text), "Центр ваш!"), GREEN)
	else:
		var s := Expo.st()
		ui.info("«%s» • %s • известность %d" % [Expo.title(), Lang.t(String(Expo.LEVELS[int(s["lv"])][0])), int(float(s["fame"]))], 17)
		ui.info("Содержание в день: %s • всего заработано: %s" % [m(Expo.upkeep()), m(int(s["total"]))], 15, GREY)
		if Expo.running():
			var n: Dictionary = s["now"]
			ui.section("Сейчас идёт")
			ui.info(Lang.t(String(Expo.EVENTS[n["k"]][0])), 24, UIStyle.ACCENT2)
			ui.info("Осталось %d ч • гостей %s • выручка %s • затраты %s" % [int(ceilf(float(n["left"]))), Life.fmt(int(float(n["guests"]))), m(int(float(n["rev"]))), m(int(n["cost"]))], 16)
			ui.gauge("Качество выставки", Expo.quality(), 2.0, GREEN, "%d %%" % int(Expo.quality() * 100.0))
			ui.info("Выступите на сцене сами: за верные ответы гостей больше." if int(n["talk"]) == 0 else "Ваше выступление: %d из 3" % int(n["talk"]), 15, WARN if int(n["talk"]) == 0 else Color(0.6, 0.95, 0.7))
		else:
			ui.section("Объявить выставку")
			ui.button("Реклама: %s (%s)" % [Lang.t(String(Expo.ADS[_ads][0])), m(int(Expo.ADS[_ads][1]))], func() -> void:
				_ads = (_ads + 1) % Expo.ADS.size()
				ui.refresh(), DARK)
			for k: String in Expo.ORDER:
				var q: Array = Expo.EVENTS[k]
				var no := Expo.why_not(k)
				ui.row(q[0], Lang.t(no) if no != "" else "%s • %d ч" % [Lang.t(String(q[1])), int(q[3])], func() -> void: ui.push(String(q[0]), _plan.bind(k)), m(int(q[2]) + int(Expo.ADS[_ads][1])), DARK, no == "")
		ui.section("Здание и люди")
		var lv := int(s["lv"])
		if lv < 2:
			ui.row("Расширить", "%s: мест для стендов %d" % [Lang.t(String(Expo.LEVELS[lv + 1][0])), int(Expo.LEVELS[lv + 1][3])], func() -> void: ui.act(Expo.enlarge(), "Готово"), m(int(Expo.LEVELS[lv + 1][1])), Color(0.15, 0.35, 0.6), not Expo.running())
		ui.info("Продавцов и кассиров: %d (нужно %d)" % [int(s["men"]), 4 + lv * 4], 15, GREY)
		ui.button("Нанять", func() -> void:
			Expo.hire(1)
			ui.refresh(), DARK)
		ui.button("Уволить", func() -> void:
			Expo.hire(-1)
			ui.refresh(), DARK)
		if not (s["past"] as Array).is_empty():
			ui.section("Прошедшие выставки")
			for p: Dictionary in (s["past"] as Array).slice(0, 6):
				ui.row(Expo.EVENTS[p["k"]][0], "День %d • гостей %s • выручка %s" % [int(p["day"]), Life.fmt(int(p["guests"])), m(int(p["rev"]))], Callable(), m(int(p["rev"]) - int(p["cost"])), GREEN if int(p["rev"]) > int(p["cost"]) else RED)
	ui.section("Дорога")
	ui.button("Маршрут к выставочному центру", func() -> void: ui.go_to(world.expo.door()[0], "Выставочный центр"), DARK)

func _plan(k: String) -> void:
	var q: Array = Expo.EVENTS[k]
	if not _fee.has(k):
		_fee[k] = int(q[5])
	ui.info(Lang.t(String(q[1])), 17)
	ui.info("Билет: $%d (обычно $%d)" % [int(_fee[k]), int(q[5])], 20, Color.WHITE)
	var by := maxi(int(q[5]) / 10, 1)
	ui.button("Дешевле", func() -> void:
		_fee[k] = maxi(int(_fee[k]) - by, 5)
		ui.refresh(), DARK)
	ui.button("Дороже", func() -> void:
		_fee[k] = int(_fee[k]) + by
		ui.refresh(), DARK)
	if k == "launch":
		ui.section("Чья премьера?")
		for s: Array in Expo.shown("launch"):
			ui.button(String(s[1]), func() -> void: _go(k, String(s[0])), GREEN)
		return
	if k in ["auto", "air", "sea"]:
		ui.info("Покажем моделей: %d из %d мест. Чем больше своих моделей, тем интереснее." % [mini(Expo.shown(k).size(), Expo.room()), Expo.room()], 15, GREY)
	ui.button("Открыть выставку за %s" % m(int(q[2]) + int(Expo.ADS[_ads][1])), func() -> void: _go(k), GREEN)

func _go(k: String, star := "") -> void:
	var e := Expo.hold(k, _ads, int(_fee[k]), star)
	ui.act(e, "Выставка открыта!")
	if e == "":
		ui.back()
