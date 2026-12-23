class_name PhoneCorp
extends PhoneSky
## «Корпорация» in the app «Империя»: name and sign, head office, departments, branches abroad.

static var _it: PhoneCorp

static func at(u: PhoneUI, w: GameWorld) -> PhoneCorp:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneCorp.new()
	_it.ui = u
	_it.world = w
	return _it

func _sign(px: float) -> void:
	var lg := BrandLogo.new()
	lg.logo = Corp.logo()
	lg.custom_minimum_size = Vector2(0, px)
	ui.body.add_child(lg)

func home() -> void:
	if not Corp.has():
		ui.info(m(Corp.PRICE), 32, UIStyle.MONEY)
		ui.info("Соберите все свои компании под одним именем: логотип, головной офис в своём небоскрёбе, отделы, которые помогают всей империи, и филиалы за границей.", 17)
		var n := Hq.companies().size()
		ui.gauge("Своих компаний", mini(n, Corp.NEED), Corp.NEED, GREEN if n >= Corp.NEED else WARN, "%d / %d" % [n, Corp.NEED])
		var e := LineEdit.new()
		e.placeholder_text = "Название корпорации"
		e.max_length = 22
		ui.body.add_child(e)
		ui.button("Основать корпорацию", func() -> void: ui.act(Corp.found(e.text), "Корпорация создана!"), GREEN)
		return
	_sign(120.0)
	ui.info(Corp.title(), 26, Color.WHITE)
	var est := Corp.net()
	ui.info("Филиалы %s − отделы %s: итого %s в день" % [m(int(Corp.income())), m(Corp.upkeep()), m(est)], 16, UIStyle.MONEY if est >= 0 else WARN)
	ui.info("Компаний: %d • людей в корпорации: %d" % [Hq.companies().size(), Corp.people()], 15, GREY)
	ui.row("Название и логотип", "Как вас узнают в городе", func() -> void: ui.push("Название и логотип", brand), "", DARK)
	ui.section("Головной офис")
	var id := Corp.hq()
	if id != "":
		ui.info("Небоскрёб «%s»: отделы работают на четверть лучше." % String(Land.site(id)["name"]), 16, Color(0.7, 0.95, 0.75))
	else:
		ui.info("Нужен свой небоскрёб: целый этаж займёт корпорация, отделы станут на четверть сильнее.", 15, GREY)
	for t: String in Land.of_kind("tower"):
		if t != id:
			ui.row("Переехать: «%s»" % String(Land.site(t)["name"]), Land.plot_name(t), func() -> void: ui.act(Corp.set_hq(t), "Переезд закончен"), "", GREEN)
	ui.section("Отделы")
	for d: String in Corp.DORDER:
		var q: Array = Corp.DEPS[d]
		var lv := Corp.dep(d)
		ui.row("%s: %d / %d" % [Lang.t(String(q[0])), lv, Corp.MOST], "%s • %s в день" % [Lang.t(String(q[1])), m(int(q[3]))], func() -> void: ui.act(Corp.grow(d), "Отдел вырос"), m(Corp.dep_cost(d)) if lv < Corp.MOST else "✓", DARK, lv < Corp.MOST)
	if Corp.upkeep() > 3000:
		ui.row("Сократить отделы", "Меньше людей и расходов", func() -> void: ui.push("Сократить отделы", cut), "", DARK)
	ui.section("Филиалы за границей")
	ui.info("Открыто %d из %d. Чем больше у вас разных компаний, тем лучше идут дела." % [(Corp.st()["far"] as Dictionary).size(), Corp.far_room()], 15, GREY)
	for c: String in Corp.PORDER:
		var p: Array = Corp.PLACES[c]
		var fl := Corp.far(c)
		var mk := roundi((Corp.market(c) - 1.0) * 100.0)
		ui.row("%s, %s" % [Lang.t(String(p[0])), Lang.t(String(p[1]))], ("Уровень %d • %s в день" % [fl, m(int(Corp.far_income(c)))]) if fl > 0 else "Рынок сегодня %+d %%" % mk, func() -> void: ui.push(String(p[0]), branch.bind(c)), m(Corp.far_cost(c)) if fl == 0 else "%+d %%" % mk, Color(0.12, 0.35, 0.3) if fl > 0 else DARK)

func branch(c: String) -> void:
	var p: Array = Corp.PLACES[c]
	var fl := Corp.far(c)
	ui.info("%s, %s" % [Lang.t(String(p[0])), Lang.t(String(p[1]))], 22, Color.WHITE)
	ui.gauge("Рынок сегодня", Corp.market(c), 1.7, GREEN if Corp.market(c) >= 1.0 else WARN, "%d %%" % roundi(Corp.market(c) * 100.0))
	ui.info("Обычный доход первого уровня: %s в день. Рынок здесь %s." % [m(int(float(p[3]))), Lang.t("спокойный") if float(p[4]) < 0.16 else (Lang.t("переменчивый") if float(p[4]) < 0.26 else Lang.t("бурный"))], 16)
	if fl > 0:
		ui.info("Филиал уровня %d приносит %s в день." % [fl, m(int(Corp.far_income(c)))], 17, Color(0.7, 0.95, 0.7))
	if fl < 3:
		ui.button(("Открыть филиал за %s" if fl == 0 else "Расширить за %s") % m(Corp.far_cost(c)), func() -> void: ui.act(Corp.open(c), "Готово"), GREEN)
	if fl > 0:
		ui.button("Закрыть филиал", func() -> void: ui.act(Corp.close(c), "Филиал закрыт"), RED)

func cut() -> void:
	for d: String in Corp.DORDER:
		if Corp.dep(d) > 0:
			ui.row("%s: %d" % [Lang.t(String(Corp.DEPS[d][0])), Corp.dep(d)], "Уменьшить на один уровень", func() -> void: ui.act(Corp.shut(d), "Отдел сокращён"), "−%s" % m(int(Corp.DEPS[d][3])), RED)

func brand() -> void:
	_sign(170.0)
	var e := LineEdit.new()
	e.text = Corp.title()
	e.max_length = 22
	ui.body.add_child(e)
	ui.button("Переименовать", func() -> void: ui.act(Corp.rename(e.text), "Новое имя"), DARK)
	var l := Corp.logo()
	for q: Array in [["Основа логотипа", "shape", BrandLogo.SHAPES], ["Знак", "sign", BrandLogo.SIGNS]]:
		var all: Array = q[2]
		var i := all.map(func(x: Array) -> String: return String(x[0])).find(String(l.get(q[1], "")))
		ui.row(q[0], all[maxi(i, 0)][1], func() -> void:
			Corp.set_logo(q[1], all[(i + 1) % all.size()][0])
			ui.refresh(), "изменить", DARK)
	var le := LineEdit.new()
	le.text = String(l.get("text", ""))
	le.max_length = 4
	le.placeholder_text = "Буквы на логотипе"
	ui.body.add_child(le)
	ui.button("Поставить буквы", func() -> void:
		Corp.set_logo("text", le.text.strip_edges())
		ui.refresh(), DARK)
	for c: Array in [["Цвет знака", "c1"], ["Цвет основы", "c2"]]:
		ui.info(c[0], 15, GREY)
		var h := HFlowContainer.new()
		ui.body.add_child(h)
		for col: String in ["3fa9ff", "ff5c8c", "f7c948", "2ecc71", "ff7a1a", "b388ff", "ffffff", "10151f", "7a1020", "0f4c3a", "1b2a5e", "8a939c"]:
			var b := Button.new()
			b.custom_minimum_size = Vector2(44, 34)
			for sn in ["normal", "hover", "pressed", "focus"]:
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color(col)
				sb.set_corner_radius_all(7)
				if sn != "normal" or String(l.get(c[1], "")) == col:
					sb.set_border_width_all(3)
					sb.border_color = Color.WHITE
				b.add_theme_stylebox_override(sn, sb)
			b.pressed.connect(func() -> void:
				Corp.set_logo(c[1], col)
				ui.refresh())
			h.add_child(b)
