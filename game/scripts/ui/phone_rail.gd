class_name PhoneRail
extends PhoneSky
## «Поезда и метро» in the app «Империя»: timetable and tickets of the high-speed line, the own train company, the lines
## of the metro.

static var _it: PhoneRail

static func at(u: PhoneUI, w: GameWorld) -> PhoneRail:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneRail.new()
	_it.ui = u
	_it.world = w
	return _it

## the train from the side in the colours of the company
class Side extends Control:
	var look := {}
	func _init(l: Dictionary) -> void:
		look = l
		custom_minimum_size = Vector2(0, 104)
	func _draw() -> void:
		var w := minf(size.x, 400.0)
		var o := Vector2((size.x - w) * 0.5, 76.0)
		draw_rect(Rect2(0, 0, size.x, size.y), Color(0.45, 0.68, 0.86, 0.35))
		draw_rect(Rect2(0, 84, size.x, size.y - 84.0), Color(0.55, 0.55, 0.57))
		var body := Color(String(look["body"]))
		var band := Color(String(look["band"]))
		var nose := Color(String(look["nose"]))
		draw_colored_polygon(PackedVector2Array([o + Vector2(0, 0), o + Vector2(4, -10), o + Vector2(w * 0.13, -36), o + Vector2(w * 0.2, -42), o + Vector2(w, -42), o + Vector2(w, 0)]), body)
		draw_colored_polygon(PackedVector2Array([o + Vector2(0, 0), o + Vector2(4, -10), o + Vector2(w * 0.1, -30), o + Vector2(w * 0.17, -30), o + Vector2(w * 0.2, -8), o + Vector2(w * 0.2, 0)]), nose)
		draw_colored_polygon(PackedVector2Array([o + Vector2(w * 0.115, -33), o + Vector2(w * 0.16, -39), o + Vector2(w * 0.19, -39), o + Vector2(w * 0.17, -33)]), Color(0.1, 0.13, 0.2))
		draw_rect(Rect2(o + Vector2(w * 0.2, -9), Vector2(w * 0.8, 6)), band)
		for i in 15:
			draw_rect(Rect2(o + Vector2(w * (0.225 + i * 0.052), -33), Vector2(w * 0.04, 13)), Color(0.1, 0.16, 0.26))
		for c: float in [0.12, 0.17, 0.42, 0.47, 0.6, 0.65, 0.92, 0.97]:
			draw_circle(o + Vector2(w * c, 3), 4.5, Color(0.2, 0.2, 0.22))
		draw_line(o + Vector2(w * 0.5, 0), o + Vector2(w * 0.5, -42), Color(0.15, 0.15, 0.17), 2.0)
		var f := UIStyle.title_font if UIStyle.title_font != null else ThemeDB.fallback_font
		draw_string(f, o + Vector2(w * 0.24, -11), String(look["name"]).to_upper().left(22), HORIZONTAL_ALIGNMENT_LEFT, w * 0.6, 9, band)
		if look.has("logo"):
			for q: Array in BrandLogo.polys(look["logo"]):
				var pg := PackedVector2Array()
				for v: Vector2 in q[0]:
					pg.append(o + Vector2(w * 0.86, -13) + Vector2(v.x, -v.y) * 6.0)
				draw_colored_polygon(pg, q[1])

static func foot(i: int) -> Vector3:
	return GameWorld.gen_ref.poi_by_id["station_%d" % i]["pos"]

static func _in(s: float) -> String:
	return Lang.t("стоит на платформе") if s <= 0.0 else Lang.t("через %d мин") % maxi(roundi(s / 2.0), 1)

# ------------------------------------------------------------------ the first page
func home() -> void:
	ui.section("Пассажиру")
	ui.row("Скоростные поезда", "Расписание и билеты", func() -> void: ui.push("Скоростные поезда", board), "", Color(0.15, 0.35, 0.6))
	for t: Dictionary in Rail.tickets():
		ui.row("Билет: %s — %s" % [Rail.station(int(t["a"])), Rail.station(int(t["b"]))], "%s • до конца дня %d" % [Lang.t(String(Rail.CLS[t["cls"]][0])), int(t["day"])], func() -> void: ui.push("Билет", ticket.bind(t)), "", Color(0.35, 0.3, 0.12))
	ui.section("Своя железнодорожная компания")
	if not Rail.founded():
		_found_rail()
	else:
		_company()
	ui.section("Метро")
	for l in WorldGen.METRO_LINES.size():
		var own := Rail.metro_own(l)
		var text := "%d станций" % Rail.metro_stations(l)
		if own:
			text += " • поездов: %d • пассажиров вчера: %s" % [int(Rail.metro()[str(l)]["cars"]), Life.fmt(int(Rail.metro()[str(l)]["lastpax"]))]
		ui.row(Rail.metro_name(l), text, func() -> void: ui.push(Rail.metro_name(l), line.bind(l)), m(Rail.metro_guess(l)) if own else m(Rail.METRO_START[l]), Rail.metro_color(l).darkened(0.45))

# ------------------------------------------------------------------ tickets
var _st := 1

func board() -> void:
	ui.row("Вокзал: %s" % Rail.station(_st), "Нажмите, чтобы выбрать другой вокзал", func() -> void:
		_st = (_st + 1) % Rail.stations()
		ui.refresh(), "%d / %d" % [_st + 1, Rail.stations()], Color(0.15, 0.35, 0.6))
	ui.button("Маршрут на вокзал", func() -> void: ui.go_to(foot(_st), Rail.station(_st)), DARK)
	ui.section("Ближайшие поезда")
	for d: Dictionary in Rail.way().departures(_st, 900.0).slice(0, 7):
		var tr: Dictionary = d["tr"]
		var who := Lang.t("Скоростной поезд города") if int(tr["own"]) < 0 else "«%s», %s" % [Lang.t(String(tr["look"]["nm"])), tr["look"]["name"]]
		ui.info("%s → %s • путь %d\n%s" % [_in(float(d["in"])), Rail.station(int(d["to"])), int(d["track"]) + 1, who], 16)
	for j in Rail.stations():
		if j == _st:
			continue
		ui.section("До «%s»" % Rail.station(j))
		for cls: String in Rail.CLS:
			ui.row(String(Rail.CLS[cls][0]), String(Rail.CLS[cls][2]), func() -> void: ui.act(Rail.buy(_st, j, cls), "Билет куплен. Он действует сегодня и завтра в любом поезде."), m(Rail.fare(_st, j, cls)))

func ticket(t: Dictionary) -> void:
	ui.info("%s → %s" % [Rail.station(int(t["a"])), Rail.station(int(t["b"]))], 20)
	ui.info("%s • до конца дня %d" % [Lang.t(String(Rail.CLS[t["cls"]][0])), int(t["day"])], 17)
	if String(t["state"]) != "paid":
		ui.info("Вы уже едете по этому билету.", 16, GREY)
		return
	ui.button("Маршрут на вокзал", func() -> void: ui.go_to(foot(int(t["a"])), Rail.station(int(t["a"]))), DARK)
	ui.button("Сдать билет: вернут %s" % m(int(int(t["paid"]) * 0.8)), func() -> void:
		var e := Rail.refund(t)
		if e == "":
			ui.back()
		ui.act(e, "Билет сдан"), RED)

# ------------------------------------------------------------------ the company
var _co := ""
func _found_rail() -> void:
	ui.info("Купите скоростной поезд: он выйдет на линию вместе с городскими, в ваших цветах. На нём можно ехать, гулять по вагонам и вести его самому.", 15)
	if _co == "":
		_co = Lang.t(String(Rail.NAMES[randi() % Rail.NAMES.size()]))
	_field(_co, 20, func(t: String) -> void: _co = t)
	ui.button("Другое название", func() -> void:
		_co = Lang.t(String(Rail.NAMES[randi() % Rail.NAMES.size()]))
		ui.refresh(), DARK)
	ui.button("Основать компанию: %s" % m(Rail.START), func() -> void: ui.act(Rail.found(_co), "Компания зарегистрирована"), GREEN)

func _company() -> void:
	var c := Rail.co()
	var est := Rail.estimate()
	ui.info("«%s»" % c["name"], 20, Color(0.92, 0.95, 1.0))
	ui.info("Прогноз %s в день" % m(est), 20, UIStyle.MONEY if est >= 0 else Color(1.0, 0.55, 0.45))
	ui.gauge("Репутация", float(c["rep"]), 100, GOLD, "%d" % int(float(c["rep"])))
	ui.info("Перевезено пассажиров: %s" % Life.fmt(int(c["pax"])), 15, GREY)
	for u: Dictionary in Rail.fleet():
		var g := Rail.guess(u)
		ui.row("«%s»" % u["nm"], "%s • %s • состояние %d %%" % [Lang.t(String(Rail.TYPES[u["t"]]["name"])), Lang.t("на линии") if bool(u["on"]) else Lang.t("в депо"), int(float(u["cond"]))], func() -> void: ui.push(String(u["nm"]), train.bind(int(u["id"]))), m(g), GREEN if g >= 0 else RED)
	if Rail.fleet().is_empty():
		ui.info("Поездов пока нет. Подержанный поезд окупается быстрее всего.")
	if Rail.fleet().size() < Rail.SLOTS.size():
		ui.row("Взять поезд", "Свободных мест в расписании: %d" % (Rail.SLOTS.size() - Rail.fleet().size()), func() -> void: ui.push("Взять поезд", offers_rail), "", Color(0.15, 0.4, 0.3))
	ui.row("Цвета, логотип и название", "", func() -> void: ui.push("Цвета и название", look))
	ui.apps._steps("Тарифы", c, "k", 0.6, 1.8, "от обычных; дороже — меньше пассажиров")
	for i in Rail.SERVICE.size():
		var s: Array = Rail.SERVICE[i]
		var on_ := int(c["svc"]) == i
		ui.row("Сервис: %s" % Lang.t(String(s[0])).to_lower(), "%s • $%d на пассажира" % [Lang.t(String(s[3])), int(s[1])], func() -> void:
			c["svc"] = i
			ui.refresh(), "✔" if on_ else "", GREEN if on_ else Color(0.12, 0.13, 0.18))
	ui.row("Реклама на 3 дня", "Пассажиров больше%s" % (" • ещё %d дн." % int(c["ads"]) if int(c["ads"]) > 0 else ""), func() -> void: ui.act(Rail.advertise(), "Реклама запущена"), m(Rail.AD))
	ui.row("Ремонтировать поезда сами", "Механики не ждут приказа: ремонт, когда состояние ниже 60 %", func() -> void:
		c["auto"] = not bool(c["auto"])
		ui.refresh(), "ДА" if bool(c["auto"]) else "нет", GREEN if bool(c["auto"]) else DARK)
	ui.info("Прибыль за всё время: %s" % m(int(c["total"])), 16)
	if (c["log"] as Array).is_empty():
		ui.info("Первый итог будет в полночь.")
	for d: Dictionary in c["log"]:
		ui.info("День %d: рейсов %d, пассажиров %s, заполнено %d %%, выручка %s − рейсы %s − люди %s − лизинг %s − ремонт %s − налог %s, итог %s" % [int(d["d"]), int(d["n"]), Life.fmt(int(d["pax"])), roundi(float(d["load"]) * 100.0), m(int(d["rev"])), m(int(d["cost"])), m(int(d["wage"])), m(int(d["rent"])), m(int(d["fix"])), m(int(d["tax"])), m(int(d["profit"]))], 14,
			Color(0.7, 0.95, 0.7) if int(d["profit"]) >= 0 else Color(1.0, 0.6, 0.55))

func offers_rail() -> void:
	for t: String in Rail.TYPES:
		var sp: Dictionary = Rail.TYPES[t]
		var seats := 0
		for q: String in sp["cars"]:
			seats += int(Rail.SEATS[q])
		ui.section(String(sp["name"]))
		ui.info("%s • мест: %d • бригада: %d" % [Lang.t(String(sp["text"])), seats, int(sp["crew"])], 14, GREY)
		for how: String in ["used", "lease", "new"]:
			var c := Rail.price(t, how) if how != "lease" else Rail.lease(t) * 5
			ui.row(String({"new": "Новый поезд", "used": "С пробегом", "lease": "В лизинг"}[how]), "%s в день, задаток за 5 дней" % m(Rail.lease(t)) if how == "lease" else "", func() -> void: ui.act(Rail.buy_train(t, how), "Поезд ваш и уже вышел на линию"), m(c))

func train(id: int) -> void:
	var u := Rail.unit(id)
	if u.is_empty():
		ui.info("Этого поезда больше нет.")
		return
	ui.body.add_child(Side.new(Rail.look()))
	ui.info("%s • пассажиров: %s • заработал %s" % [Lang.t(String(Rail.TYPES[u["t"]]["name"])), Life.fmt(int(u["pax"])), m(int(u["sum"]))], 16)
	ui.gauge("Состояние", float(u["cond"]), 100, Color(0.5, 0.9, 0.55) if float(u["cond"]) > 45.0 else WARN, "%d %%" % int(float(u["cond"])))
	if float(u["cond"]) < 22.0:
		ui.info("Поезд не выпускают на линию с пассажирами: нужен ремонт.", 16, WARN)
	if Rail.fix_cost(u) > 0:
		ui.row("Отремонтировать", "", func() -> void: ui.act(Rail.fix(id), "Поезд как новый"), m(Rail.fix_cost(u)))
	ui.info("Рейсов в день: %d • заполнен на %d %%" % [roundi(Rail.rides(u)), roundi(Rail.load_of(u) * 100.0)], 15)
	ui.row("Работает на линии", "Когда поезд в депо, он не зарабатывает", func() -> void: ui.act(Rail.run(id, not bool(u["on"])), "Готово"), "ДА" if bool(u["on"]) else "нет", GREEN if bool(u["on"]) else DARK)
	if bool(u["on"]):
		ui.section("Где поезд")
		var w := Rail.way()
		for tr: Dictionary in w.trains:
			if int(tr["own"]) != id:
				continue
			var nx := w.next_stop(tr)
			ui.info("Стоит на вокзале «%s»" % Rail.station(int(tr["stop"])) if int(tr["stop"]) >= 0 else "Едет на «%s»: %d км/ч, будет %s" % [Rail.station(nx), int(absf(float(tr["v"])) * 3.6), _in(w.time_to_next(tr))], 16)
			ui.button("Встретить поезд: «%s»" % Rail.station(nx), func() -> void: ui.go_to(foot(nx), Rail.station(nx)), DARK)
		ui.info("В своём поезде вы едете бесплатно. Дойдите до головного вагона, и вас пустят за управление.", 14, GREY)
	ui.section("Имя поезда")
	var nm := [String(u["nm"])]
	_field(nm[0], 18, func(t: String) -> void: nm[0] = t)
	ui.button("Сохранить название", func() -> void: ui.act(Rail.rename(id, nm[0]), "Название изменено"), DARK)
	ui.button("Вернуть лизинговой компании" if String(u["how"]) == "lease" else "Продать за %s" % m(Rail.resale(u)), func() -> void:
		var e := Rail.sell(id)
		if e == "":
			ui.back()
		ui.act(e, "Поезда больше нет в вашем парке"), RED)

func look() -> void:
	var c := Rail.co()
	ui.body.add_child(Side.new(Rail.look()))
	for q: Array in [["body", "Кузов"], ["band", "Полоса"], ["nose", "Нос"]]:
		_palette(q[1], String(c[q[0]]), func(v: String) -> void: Rail.set_look(q[0], v))
	ui.section("Логотип")
	_logo(c, func(key: String, v: Variant) -> void: Rail.set_look(key, v))
	ui.section("Название")
	var nm := [String(c["name"])]
	_field(nm[0], 20, func(t2: String) -> void: nm[0] = t2)
	ui.button("Сохранить название", func() -> void:
		var t3 := String(nm[0]).strip_edges()
		if t3.length() < 2:
			ui.act("Слишком короткое название.", "")
			return
		Rail.set_look("name", t3)
		ui.act("", "Название изменено"), DARK)

# ------------------------------------------------------------------ a line of the metro
func line(l: int) -> void:
	ui.info(" — ".join((WorldGen.METRO_LINES[l][2] as Array).map(func(q: Array) -> String: return Lang.t(String(q[0])))), 16, Rail.metro_color(l).lightened(0.35))
	if not Rail.metro_own(l):
		ui.info("Город отдаёт линию в концессию: вы решаете, сколько поездов ходит, сколько стоит жетон и как часто убирают станции. Проезд для вас станет бесплатным.", 15)
		ui.info(m(Rail.METRO_START[l]), 30, UIStyle.MONEY)
		ui.button("Взять линию", func() -> void: ui.act(Rail.metro_take(l), "Линия теперь ваша"), GREEN)
		return
	var r: Dictionary = Rail.metro()[str(l)]
	var g := Rail.metro_guess(l)
	var f := Rail.metro_flow(l)
	ui.info("Прогноз %s в день" % m(g), 20, UIStyle.MONEY if g >= 0 else Color(1.0, 0.55, 0.45))
	ui.info("Вчера: %s • пассажиров %s • всего %s" % [m(int(r["last"])), Life.fmt(int(r["lastpax"])), Life.fmt(int(r["all"]))], 15, GREY)
	ui.gauge("Хотят ехать", float(f[0]), maxf(float(f[1]), float(f[0])), GOLD, "%s / %s" % [Life.fmt(int(f[0])), Life.fmt(int(f[1]))])
	if float(f[0]) > float(f[1]):
		ui.info("Поезда переполнены: добавьте ещё один.", 15, WARN)
	ui.gauge("Состояние", float(r["cond"]), 100, Color(0.5, 0.9, 0.55) if float(r["cond"]) > 45.0 else WARN, "%d %%" % int(float(r["cond"])))
	if Rail.metro_fix_cost(l) > 0:
		ui.row("Отремонтировать", "Рельсы, эскалаторы, свет", func() -> void: ui.act(Rail.metro_fix(l), "Линия как новая"), m(Rail.metro_fix_cost(l)))
	ui.row("Ещё один поезд", "Поездов: %d • один каждые %.1f мин" % [int(r["cars"]), Rail.metro_every(l)], func() -> void: ui.act(Rail.metro_train(l), "Поезд вышел на линию"), m(Rail.METRO_TRAIN))
	ui.row("Жетон: $%d" % int(r["fare"]), "Дороже — меньше пассажиров", func() -> void:
		r["fare"] = int(r["fare"]) % 12 + 1
		ui.refresh(), "изменить")
	for i in Rail.CLEAN.size():
		var on_ := int(r["svc"]) == i
		ui.row("Уборка: %s" % Lang.t(String(Rail.CLEAN[i][0])).to_lower(), "%s • %s на станцию" % [Lang.t(String(Rail.CLEAN[i][2])), m(int(Rail.CLEAN[i][1]))], func() -> void:
			r["svc"] = i
			ui.refresh(), "✔" if on_ else "", GREEN if on_ else Color(0.12, 0.13, 0.18))
	_palette("Цвет линии", Rail.metro_color(l).to_html(false), func(c: String) -> void:
		r["color"] = c
		Rail.rev += 1)
	ui.button("Вернуть линию городу", func() -> void:
		Rail.metro_drop(l)
		ui.back()
		ui.act("", "Линия снова городская"), RED)
