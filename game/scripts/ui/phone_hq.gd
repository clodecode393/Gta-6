class_name PhoneHq
extends PhoneSky
## «Центр управления»: the whole empire on a few pages. Numbers and a chart, what needs attention, all companies by trade, where
## the money comes from, the general director, rivals.

static var _it: PhoneHq

static func at(u: PhoneUI, w: GameWorld) -> PhoneHq:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneHq.new()
	_it.ui = u
	_it.world = w
	return _it


class Chart extends Control:
	var days: Array = []
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.08, 0.1, 0.15))
		if days.size() < 2:
			return
		var lo := 0.0
		var hi := 1.0
		for d: Array in days:
			lo = minf(lo, float(d[1]))
			hi = maxf(hi, float(d[1]))
		var y := func(v: float) -> float: return size.y - 10.0 - (v - lo) / maxf(hi - lo, 1.0) * (size.y - 20.0)
		var w := size.x / days.size()
		for i in days.size():
			var v := float(days[i][1])
			var a: float = y.call(maxf(v, 0.0))
			var b: float = y.call(minf(v, 0.0))
			draw_rect(Rect2(i * w + 1.5, a, maxf(w - 3.0, 1.0), maxf(b - a, 1.5)), Color(0.3, 0.85, 0.55) if v >= 0.0 else Color(0.95, 0.4, 0.35))
		draw_line(Vector2(0, y.call(0.0)), Vector2(size.x, y.call(0.0)), Color(1, 1, 1, 0.35), 1.0)


func home() -> void:
	var all := Hq.companies()
	var now := 0
	var men := 0
	for c: Dictionary in all:
		now += int(c["now"])
		men += int(c["staff"])
	ui.info(m(Firm.worth()), 34, UIStyle.MONEY)
	ui.info("Стоимость всей империи", 15, GREY)
	ui.info("Компаний: %d • людей: %s • сегодня зарабатывают около %s" % [all.size(), Life.fmt(men), m(now)], 17)
	if Hq.days().size() >= 2:
		var ch := Chart.new()
		ch.days = Hq.days()
		ch.custom_minimum_size = Vector2(0, 110)
		ui.body.add_child(ch)
		ui.info("Прибыль по дням, последние %d" % Hq.days().size(), 13, GREY)
	var al := Hq.alerts()
	ui.section("Требует внимания")
	if al.is_empty():
		ui.info("Всё в порядке." if not all.is_empty() else "Пока компаний нет. Начните с приложения «Империя».", 16, Color(0.6, 0.95, 0.7))
	for q: Array in al.slice(0, 8):
		ui.row(String(q[0]), "Открыть и решить" if int(q[2]) > 1 else "Можно заработать больше", func() -> void: _open(String(q[1])), "!", [Color(0.2, 0.3, 0.45), Color(0.5, 0.35, 0.08), Color(0.55, 0.12, 0.12)][int(q[2]) - 1])
	if not all.is_empty():
		ui.button("Навести порядок везде", func() -> void:
			var n := Hq.tidy({"staff": true, "fix": true, "sell": true})
			ui.toast(Lang.t("Исправлено: %d") % n if n > 0 else Lang.t("Исправлять нечего"))
			ui.refresh(), GREEN)
	ui.section("Разделы")
	ui.row("Все компании", "По направлениям: прибыль, люди, состояние", func() -> void: ui.push("Все компании", _all), "", DARK)
	ui.row("Доходы и расходы", "Билеты, продажи, аренда, производство", func() -> void: ui.push("Доходы и расходы", _flows), "", DARK)
	ui.row("Из чего состоит империя", "Деньги, недвижимость, транспорт, компании", func() -> void: ui.push("Из чего состоит империя", _parts), "", DARK)
	ui.row("Генеральный директор", "Работает" if bool(Hq.st()["boss"]) else "Пусть кто-то следит за всем каждый день", func() -> void: ui.push("Генеральный директор", _boss), "", GREEN if bool(Hq.st()["boss"]) else DARK)
	ui.row("Конкуренты", "Куплено компаний: %d" % (Hq.st()["bought"] as Dictionary).size(), func() -> void: ui.push("Конкуренты", _rivals), "", DARK)

func _open(page: String) -> void:
	if page == "":
		return
	if page in ["empire", "biz"]:
		ui.apps.open(page)
		return
	PhoneFirms.open_at(ui, world, page)

func _all() -> void:
	var all := Hq.companies()
	if all.is_empty():
		ui.info("Пока компаний нет. Начните с приложения «Империя».")
	for g: String in Hq.GORDER:
		var l := all.filter(func(c: Dictionary) -> bool: return String(c["group"]) == g)
		if l.is_empty():
			continue
		var s := 0
		for c2: Dictionary in l:
			s += int(c2["now"])
		ui.section("%s • %s" % [Lang.t(String(Hq.GROUPS[g][0])), m(s)])
		l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["now"]) > int(b["now"]))
		for c: Dictionary in l:
			var pg := String(c["page"])
			ui.row(String(c["name"]), "Вчера %s • людей %d" % [m(int(c["profit"])), int(c["staff"])], func() -> void: _open(pg), m(int(c["now"])), GREEN if int(c["now"]) >= 0 else RED)

func _flows() -> void:
	var f := Hq.flows()
	var most := 1.0
	for k: String in f:
		most = maxf(most, float(f[k]))
	ui.info("Вчерашний день", 15, GREY)
	ui.section("Доходы")
	for q: Array in [["tickets", "Билеты"], ["sales", "Продажи"], ["rent", "Аренда и налоги"], ["other", "Гости и услуги"]]:
		ui.gauge(q[1], float(f[q[0]]), most, Color(0.3, 0.8, 0.55), m(int(f[q[0]])))
	ui.section("Расходы")
	ui.gauge("Производство и содержание", float(f["costs"]), most, Color(0.9, 0.5, 0.35), m(int(f["costs"])))
	ui.gauge("В том числе зарплаты", float(f["wages"]), most, Color(0.85, 0.65, 0.3), m(int(f["wages"])))
	var p := int(f["tickets"]) + int(f["sales"]) + int(f["rent"]) + int(f["other"]) - int(f["costs"])
	ui.info("Итог: %s" % m(p), 24, UIStyle.MONEY if p >= 0 else Color(1.0, 0.5, 0.45))

func _parts() -> void:
	var l := Hq.parts()
	var all := 1.0
	for q: Array in l:
		all += float(q[1])
	for i in l.size():
		ui.gauge(l[i][0], float(l[i][1]), all, [Color(0.95, 0.8, 0.3), Color(0.4, 0.75, 0.95), Color(0.6, 0.5, 0.35), Color(0.85, 0.35, 0.4), Color(0.35, 0.6, 0.95), Color(0.45, 0.85, 0.6)][i], "%s • %d %%" % [m(int(l[i][1])), roundi(float(l[i][1]) / all * 100.0)])
	ui.info("Всего: %s" % m(Firm.worth()), 24, UIStyle.MONEY)

func _boss() -> void:
	var s := Hq.st()
	ui.info("Каждое утро директор обходит все компании и делает то, что вы ему поручили. Зарплата: %s в день." % m(Hq.DIRECTOR), 16)
	ui.button("Уволить директора" if bool(s["boss"]) else "Нанять директора", func() -> void:
		Hq.hire_boss(not bool(s["boss"]))
		ui.refresh(), RED if bool(s["boss"]) else GREEN)
	ui.section("Поручения")
	for k: String in Hq.DORDER:
		var on := bool(s["duty"].get(k, false))
		ui.row(Hq.DUTIES[k][0], Hq.DUTIES[k][1], func() -> void:
			Hq.set_duty(k, not on)
			ui.refresh(), "✓" if on else "—", GREEN if on else DARK)
	if not (s["did"] as Array).is_empty():
		ui.section("Что сделано")
		for t: String in s["did"]:
			ui.info(t, 14, GREY)

func _rivals() -> void:
	ui.info("Другие компании города тоже растут, покупают фирмы и борются за клиентов. Любую можно купить: её прибыль станет вашей.", 15, GREY)
	for q: Array in Firm.ranking():
		if bool(q[2]):
			ui.info("★ Ваша империя: $%s млн" % Life.fmt(int(float(q[1]))), 18, GOLD)
			continue
		var nm := String(q[0])
		if Hq.is_bought(nm):
			ui.row(nm, "Ваша • вчера %s" % m(int(Hq.st()["bought"][nm]["last"])), Callable(), "✓", GREEN)
		else:
			ui.row(nm, "$%s млн • принесёт около %s в день" % [Life.fmt(int(float(q[1]))), m(int(float(q[1]) * 1e6 * Hq.RIVAL_RATE))], func() -> void: ui.act(Hq.buy_rival(nm), "Компания ваша!"), m(Hq.rival_price(nm)), DARK)
	if not (Hq.st()["news"] as Array).is_empty():
		ui.section("Новости рынка")
		for n: Dictionary in Hq.st()["news"]:
			ui.info("День %d. «%s» %s" % [int(n["d"]), n["n"], Lang.t(String(Hq.DEEDS[int(n["k"])]))], 14)
