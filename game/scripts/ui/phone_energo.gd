class_name PhoneEnergo
extends PhoneSky
## «Энергокомпания» in the app «Империя».

static var _it: PhoneEnergo

static func at(u: PhoneUI, w: GameWorld) -> PhoneEnergo:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneEnergo.new()
	_it.ui = u
	_it.world = w
	return _it


## a day in 24 columns: what is made (sun and wind, gas, storage) and the line of what is wanted
class Chart extends Control:
	var plan: Array = []
	var now := 0.0
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.1, 0.15))
		var top := 1.0
		for q: Dictionary in plan:
			top = maxf(top, maxf(float(q["want"]) * 1.1, float(q["free"]) + float(q["gas"]) + float(q["give"])))
		var w := size.x / 24.0
		var line := PackedVector2Array()
		for i in plan.size():
			var y := size.y
			for part: Array in [["free", Color(0.3, 0.8, 0.5)], ["gas", Color(0.95, 0.6, 0.25)], ["give", Color(0.35, 0.65, 1.0)]]:
				var h := float(plan[i][part[0]]) / top * (size.y - 8.0)
				draw_rect(Rect2(i * w + 1.0, y - h, w - 2.0, h), part[1])
				y -= h
			line.append(Vector2((i + 0.5) * w, size.y - float(plan[i]["want"]) / top * (size.y - 8.0)))
		if line.size() > 1:
			draw_polyline(line, Color.WHITE, 2.5)
		draw_line(Vector2(now / 24.0 * size.x, 0), Vector2(now / 24.0 * size.x, size.y), Color(1, 1, 0.4, 0.8), 1.5)


func home() -> void:
	if not Energo.has():
		ui.info(m(Energo.PRICE), 32, UIStyle.MONEY)
		ui.info("Энергопарк в пустыне у Шоссе Пуэбло: два ветряка, диспетчерская и линия в Пуэбло-Секо. Стройте солнечные поля, турбины и накопители, продавайте свет регионам, своему городу и своим компаниям.", 17)
		var e := LineEdit.new()
		e.placeholder_text = "Название компании"
		e.max_length = 20
		ui.body.add_child(e)
		ui.button("Купить энергопарк", func() -> void: ui.act(Energo.found(e.text), "Компания ваша!"), GREEN)
		ui.button("Маршрут к энергопарку", func() -> void: ui.go_to(world.energo.door(), "Энергопарк"), DARK)
		return
	var s := Energo.st()
	var h := Game.time_hours
	var q := Energo.hour(h, 1.0, float(s["bank"]))
	var plan := Energo.plan()
	var est := Energo.net()
	ui.info("Прогноз %s в день" % m(est), 22, UIStyle.MONEY if est >= 0 else Color(1.0, 0.55, 0.45))
	ui.info("«%s» • известность %d • состояние техники %d %%" % [Energo.title(), int(float(s["fame"])), int(float(s["cond"]))], 15, GREY)
	for z: String in s["lines"]:
		if Energo.down(z) > 0.0:
			ui.info("Авария: %s без света ещё около %d ч. Почините сами на подстанции!" % [Lang.t(String(Energo.LINES[z][0])), ceili(Energo.down(z) / (0.35 + clampf(float(s["men"]) / Energo.need_men(), 0.0, 1.5)))], 16, WARN)
	ui.gauge("Света хватает", float(q["fed"]) * 100.0, 100.0, GREEN if float(q["fed"]) > 0.95 else Color(0.95, 0.5, 0.3), "%d %%" % roundi(float(q["fed"]) * 100.0))
	ui.info("Нужно %d МВт • солнце и ветер %d • газ %d • накопители %d" % [roundi(float(q["want"])), roundi(float(q["free"])), roundi(float(q["gas"])), roundi(float(q["give"]))], 16)
	if Energo.n("store") > 0:
		ui.gauge("Запас", float(s["bank"]), Energo.n("store") * Energo.CELL, Color(0.35, 0.65, 1.0), "%d МВт·ч" % roundi(float(s["bank"])))
	var ch := Chart.new()
	ch.plan = plan
	ch.now = h
	ch.custom_minimum_size = Vector2(0, 130)
	ui.body.add_child(ch)
	ui.info("Сутки по часам: зелёное — солнце и ветер, оранжевое — газ, синее — накопители, белая линия — спрос.", 14, GREY)
	ui.section("Цена света")
	ui.info("%s за МВт·ч: дешевле — больше покупателей" % m(int(Energo.tariff())), 15)
	var hb := HBoxContainer.new()
	ui.body.add_child(hb)
	for d: float in [-0.1, 0.1]:
		var b := UIStyle.button("− 10 %" if d < 0.0 else "+ 10 %", func() -> void:
			Energo.set_tariff(float(Energo.st()["tariff"]) + d)
			ui.refresh(), 17)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(b)
	ui.section("Станции")
	for p: String in Energo.PORDER:
		var r: Array = Energo.PLANTS[p]
		var full := Energo.n(p) >= int(r[5])
		ui.row("%s: %d" % [Lang.t(String(r[0])), Energo.n(p)], String(r[1]), func() -> void: ui.act(Energo.build(p), "Построено"), "✓" if full else m(int(r[2])), DARK, not full)
	if Energo.n("gas") > 0:
		ui.button("Газ: включается, когда не хватает" if bool(s["gas"]) else "Газ выключен", func() -> void:
			Energo.set_gas(not bool(Energo.st()["gas"]))
			ui.refresh(), DARK)
	ui.section("Подстанции")
	for z2: String in Energo.LORDER:
		var l: Array = Energo.LINES[z2]
		var on := Energo.joined(z2)
		ui.row(l[0], (Lang.t("берёт %d МВт") % roundi(Energo.wants(z2, h)) + (" • " + Lang.t("экономия %s в день") % m(Energo.saves()) if z2 == "own" else "")) if on else String(l[3]), func() -> void: ui.act(Energo.join(z2), "Подключено"), "✓" if on else m(int(l[2])), DARK, not on)
	ui.section("Сеть и люди")
	var i := int(s["net"])
	ui.info("%s: в проводах теряется %d %%" % [Lang.t(String(Energo.NETS[i][0])), roundi(Energo.loss() * 100.0)], 15, GREY)
	if i + 1 < Energo.NETS.size():
		ui.row(Energo.NETS[i + 1][0], "Потери %d %%, аварий меньше" % roundi(float(Energo.NETS[i + 1][2]) * 100.0), func() -> void: ui.act(Energo.better_net(), "Готово"), m(int(Energo.NETS[i + 1][1])))
	ui.info("Инженеров: %d (нужно %d) • зарплаты %s в день" % [int(s["men"]), Energo.need_men(), m(Energo.wages())], 15, GREY if int(s["men"]) >= Energo.need_men() else WARN)
	ui.button("Нанять", func() -> void:
		Energo.hire(1)
		ui.refresh(), DARK)
	ui.button("Уволить", func() -> void:
		Energo.hire(-1)
		ui.refresh(), DARK)
	var la: Dictionary = s["last"]
	if not la.is_empty():
		ui.section("Вчера")
		ui.info("Продано %s МВт·ч, на биржу %s, не хватило %s" % [Life.fmt(int(la["sold"])), Life.fmt(int(la["spot"])), Life.fmt(int(la["short"]))], 15)
		ui.info("Выручка %s • зарплаты %s • содержание %s • газ %s" % [m(int(la["rev"])), m(int(la["wage"])), m(int(la["up"])), m(int(la["fuel"]))], 15)
	ui.button("Маршрут к энергопарку", func() -> void: ui.go_to(world.energo.door(), "Энергопарк"), DARK)
