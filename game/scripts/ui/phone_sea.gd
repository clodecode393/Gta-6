class_name PhoneSea
extends PhoneSky
## «Море» in the app «Империя»: timetable and tickets of ferries and cruises, the own shipping company (ships, lines,
## rounds, colours, fares, service, reports), yachts, the trade of the own cargo port.

static var _it: PhoneSea

static func at(u: PhoneUI, w: GameWorld) -> PhoneSea:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneSea.new()
	_it.ui = u
	_it.world = w
	return _it

static func pn(p: String) -> String:
	return Lang.t(Sea.port_name(p))

## a ship from the side in her colours
class Side extends Control:
	var look := {}
	var kd := ""
	func _init(l: Dictionary, k: String) -> void:
		look = l
		kd = k
		custom_minimum_size = Vector2(0, 122)
	func _draw() -> void:
		var w := minf(size.x, 390.0)
		var o := Vector2((size.x - w) * 0.5, 92.0)
		var hull := Color(String(look["hull"]))
		var line := Color(String(look["line"]))
		var fun := Color(String(look["funnel"]))
		draw_rect(Rect2(0, 0, size.x, size.y), Color(0.45, 0.68, 0.86, 0.35))
		draw_rect(Rect2(0, 92, size.x, size.y - 92.0), Color(0.05, 0.25, 0.42, 0.8))
		var h := 24.0 if kd != "yacht" else 16.0
		var glass := Color(0.1, 0.16, 0.26)
		var white := Color(0.95, 0.96, 0.97)
		draw_colored_polygon(PackedVector2Array([o + Vector2(w * 0.03, 0), o + Vector2(w * 0.02, -h), o + Vector2(w * 0.99, -h * 1.12), o + Vector2(w * 0.92, 0)]), hull)
		draw_colored_polygon(PackedVector2Array([o + Vector2(w * 0.022, -h * 0.72), o + Vector2(w * 0.976, -h * 0.76), o + Vector2(w * 0.968, -h * 0.58), o + Vector2(w * 0.024, -h * 0.54)]), line)
		if kd == "cargo":
			draw_rect(Rect2(o + Vector2(w * 0.08, -h - 44), Vector2(w * 0.09, 44)), white)
			for i in 13:
				for j in 3 - int(i % 4 == 3):
					draw_rect(Rect2(o + Vector2(w * (0.2 + i * 0.057), -h - 10.0 * (j + 1)), Vector2(w * 0.054, 9)), Color.from_hsv(float((i * 5 + j * 3) % 9) / 9.0, 0.65, 0.75))
			draw_rect(Rect2(o + Vector2(w * 0.045, -h - 34), Vector2(w * 0.03, 34)), fun)
		else:
			var n: int = {"liner": 6, "ferry": 3, "yacht": 2}[kd]
			var dh: float = {"liner": 8.6, "ferry": 10.0, "yacht": 11.0}[kd]
			for i2 in n:
				var a := 0.08 + 0.018 * i2 + (0.12 if kd == "yacht" else 0.0)
				var e := (0.84 if kd != "yacht" else 0.68) - 0.028 * i2 * (1.8 if kd == "yacht" else 1.0)
				draw_rect(Rect2(o + Vector2(w * a, -h - dh * (i2 + 1)), Vector2(w * (e - a), dh)), white)
				draw_rect(Rect2(o + Vector2(w * (a + 0.015), -h - dh * (i2 + 1) + dh * 0.28), Vector2(w * (e - a - 0.02), dh * 0.42)), glass)
			var t := o + Vector2(w * (0.3 if kd != "yacht" else 0.4), -h - dh * n)
			if kd != "yacht":
				draw_colored_polygon(PackedVector2Array([t, t + Vector2(w * 0.09, 0), t + Vector2(w * 0.075, -17), t + Vector2(-w * 0.01, -17)]), fun)
				if look.has("logo"):
					for q: Array in BrandLogo.polys(look["logo"]):
						var pg := PackedVector2Array()
						for v: Vector2 in q[0]:
							pg.append(t + Vector2(w * 0.038, -8.5) + Vector2(v.x, -v.y) * 7.0)
						draw_colored_polygon(pg, q[1])
			else:
				draw_line(t, t + Vector2(-6, -16), fun, 3.0)
		var f := UIStyle.title_font if UIStyle.title_font != null else ThemeDB.fallback_font
		draw_string(f, o + Vector2(w * 0.3, -3), String(look["name"]).to_upper().left(24), HORIZONTAL_ALIGNMENT_LEFT, w * 0.55, 10, line if hull.get_luminance() > 0.5 else white)

func side(u: Dictionary) -> void:
	ui.body.add_child(Side.new(Fleet.look(u), Fleet.kind(u)))

func _none(u: Dictionary) -> bool:
	if u.is_empty():
		ui.info("Этого корабля больше нет.")
	return u.is_empty()

# ------------------------------------------------------------------ the first page
func home() -> void:
	ui.section("Пассажиру")
	ui.row("Паромы и круизы", "Расписание и билеты", func() -> void: ui.push("Паромы и круизы", board), "", Color(0.15, 0.35, 0.6))
	for t: Dictionary in Sea.tickets():
		if String(t["state"]) in ["paid", "aboard"]:
			ui.row("Билет: %s — %s" % [pn(t["from"]), pn(t["to"])], "«%s», %s%s" % [Lang.t(String(Sea.ship(t["ship"]).get("nm", ""))), Sea.when(t["t0"]), " • с машиной" if bool(t.get("car", false)) else (" • " + Lang.t(String(Sea.CABINS[t["cab"]][0])).to_lower() if String(t["cab"]) != "" else "")], func() -> void: ui.push("Билет", ticket.bind(t)), "", Color(0.35, 0.3, 0.12))
	ui.section("Своя морская компания")
	if not Fleet.founded():
		_found_sea()
	else:
		_company()
	ui.section("Яхты")
	for y: Dictionary in Fleet.yachts():
		ui.row("«%s»" % y["nm"], "%s • %s • состояние %d %%" % [Lang.t(String(Sea.TYPES[y["t"]]["name"])), place(y), int(float(y["cond"]))], func() -> void: ui.push(String(y["nm"]), yacht.bind(int(y["id"]))), "", Color(0.2, 0.25, 0.42))
	if Fleet.yachts().is_empty():
		ui.info("Своя яхта с экипажем придёт в любой порт. На борту можно гулять, спать, плавать — и самому говорить капитану, куда идти.", 15, GREY)
	if Fleet.count("yacht") < int(Fleet.MOST["yacht"]):
		ui.row("Купить яхту", "Две модели: 52 и 78 метров", func() -> void: ui.push("Купить яхту", offers_sea.bind(["yacht", "yacht_xl"])), "от " + m(Fleet.price("yacht", "used")))
	ui.section("Берег")
	for q: Array in [["port", "Грузовой порт", "Краны, склады, свои перевозки и торговля"], ["yacht", "Яхт-клуб", "Причалы, регаты, экскурсии, салон яхт"]]:
		var l := Firm.of_kind(q[0])
		if l.is_empty():
			var spot := "quay1" if q[0] == "port" else "club1"
			ui.row(String(q[1]), String(q[2]), func() -> void: ui.push(Land.plot_name(spot), land.bind(spot, q[0])), m(Land.price(spot)) if not Land.owned(spot) else "участок ваш")
		else:
			ui.row(String(Firm.rec(l[0])["name"]), "%s • прогноз %s в день" % [Lang.t(String(q[1])), m(Firm.estimate(l[0]))], func() -> void: ui.push(String(Firm.rec(l[0])["name"]), func() -> void: PhoneFirms.site_page(ui, world, l[0])), "", GREEN)
	ui.button("Маршрут в морской порт", func() -> void: ui.go_to(gate(""), "Морской порт"), DARK)

func land(id: String, k: String) -> void:
	if Land.kind_of(id) != "":
		PhoneFirms.site_page(ui, world, id)
		return
	var p := Land.place(id)
	ui.info("Участок %d × %d м" % [int(p["w"]), int(p["d"])], 17)
	if Land.owned(id):
		ui.button("Построить: %s" % Lang.t(String(Firm.KINDS[k]["name"])).to_lower(), func() -> void: BuildPanel.open(world, id, k), GREEN)
	else:
		ui.info(m(Land.price(id)), 30, UIStyle.MONEY)
		ui.button("Купить", func() -> void: ui.act(Land.buy(id), "Теперь это ваше!"), GREEN)
	ui.button("Маршрут", func() -> void: ui.go_to(Land.frame(id) * Vector3(0, 0, float(p["d"]) * 0.5 + float(p["apron"])), Land.plot_name(id)), DARK)

## where one walks in from the street
static func gate(p: String) -> Vector3:
	return Sea.frame(p) * (Vector3(1540, Sea.QUAY_Y, -40.0) if p == "" else Vector3(0, Sea.PIER_Y, -24.0))

static func place(y: Dictionary) -> String:
	var g: Dictionary = y["leg"]
	if not g.is_empty():
		return Lang.t("идёт в порт %s, будет %s") % [pn(g["to"]), Sea.when(g["t1"])]
	if Fleet.away(y):
		return Lang.t("возит клиентов до 18:00")
	return pn(y["at"])

# ------------------------------------------------------------------ tickets
var _port := "?"

func board() -> void:
	if _port == "?":
		_port = ""
	ui.row("Из порта: %s" % pn(_port), "Нажмите, чтобы выбрать другой порт", func() -> void:
		_port = Sea.PORTS[(Sea.PORTS.find(_port) + 1) % Sea.PORTS.size()]
		ui.refresh(), "%d / %d" % [Sea.PORTS.find(_port) + 1, Sea.PORTS.size()], Color(0.15, 0.35, 0.6))
	ui.button("Маршрут в этот порт", func() -> void: ui.go_to(gate(_port), pn(_port)), DARK)
	var l := Sea.board(_port, Sea.now(), 48.0)
	ui.section("Паромы")
	for c: Dictionary in l.filter(func(q: Dictionary) -> bool: return Sea.kind(q["t"]) == "ferry"):
		ui.row("%s → %s" % [Sea.when(c["t0"]), pn(c["to"])], "«%s» • в пути %s • машина %s" % [Lang.t(String(Sea.ship(c["ship"])["nm"])), PhoneData.time_text(float(c["dur"])), m(Sea.fare(c, true))], func() -> void: ui.push("Билет на паром", ferry.bind(c)), m(Sea.fare(c)))
	ui.section("Круизы")
	for c2: Dictionary in l.filter(func(q: Dictionary) -> bool: return Sea.kind(q["t"]) == "liner"):
		ui.row("«%s», %s" % [Lang.t(String(Sea.ship(c2["ship"])["nm"])), Sea.when(c2["t0"])], " → ".join(Sea.stops(c2).map(func(q: Dictionary) -> String: return pn(q["port"]))), func() -> void: ui.push("Круиз", cruise.bind(c2)), "от " + m(Sea.cruise_price(c2, 1, "in")))
	if l.is_empty():
		ui.info("В ближайшие двое суток отсюда никто не уходит.")

func ferry(c: Dictionary) -> void:
	ui.info("%s → %s" % [pn(c["from"]), pn(c["to"])], 20)
	ui.info("«%s» • отправление %s • прибытие %s • %s" % [Lang.t(String(Sea.ship(c["ship"])["nm"])), Sea.when(c["t0"]), Sea.when(c["t1"]), Lang.t(SeaWorld.place_name(c["from"], c["ba"]))], 16)
	ui.row("Билет пешеходу", "Салон, кафе, солнечная палуба", func() -> void: ui.act(Sea.buy(c), "Билет куплен. Посадка у трапа."), m(Sea.fare(c)))
	ui.row("Билет с машиной", "Заезжайте на нижнюю палубу", func() -> void: ui.act(Sea.buy(c, true), "Билет куплен. Подъезжайте к рампе."), m(Sea.fare(c, true)))
	ui.button("Маршрут в порт", func() -> void: ui.go_to(gate(c["from"]), pn(c["from"])), DARK)

var _nights := 2
func cruise(c: Dictionary) -> void:
	var st := Sea.stops(c)
	_nights = clampi(_nights, 1, st.size())
	ui.info("«%s» • %s, %s" % [Lang.t(String(Sea.ship(c["ship"])["nm"])), pn(c["from"]), Sea.when(c["t0"])], 18)
	ui.info("Лайнер идёт ночью, а утром вы на новом острове. На борту: ресторан, бассейны, театр, казино.", 15, GREY)
	ui.row("Ночей: %d" % _nights, " → ".join(st.slice(0, _nights).map(func(q: Dictionary) -> String: return "%s (%s)" % [pn(q["port"]), Sea.when(q["t"])])), func() -> void:
		_nights = _nights % st.size() + 1
		ui.refresh(), "изменить", Color(0.15, 0.35, 0.6))
	for k: String in Sea.CABINS:
		ui.row(String(Sea.CABINS[k][0]), String(Sea.CABINS[k][2]), func() -> void: ui.act(Sea.book(c, _nights, k), "Круиз забронирован. Посадка до отправления."), m(Sea.cruise_price(c, _nights, k)))

func ticket(t: Dictionary) -> void:
	ui.info("%s → %s" % [pn(t["from"]), pn(t["to"])], 20)
	ui.info("«%s»\nОтправление: %s\nПрибытие: %s" % [Lang.t(String(Sea.ship(t["ship"]).get("nm", ""))), Sea.when(t["t0"]), Sea.when(t["t1"])], 17)
	if String(t["cab"]) != "":
		ui.info("%s • №%d" % [Lang.t(String(Sea.CABINS[t["cab"]][0])), int(t["no"])], 16)
	if not String(t["state"]) in ["paid", "aboard"]:
		ui.info("Этот билет уже недействителен.", 16, WARN)
		return
	ui.button("Маршрут в порт", func() -> void: ui.go_to(gate(t["from"]), pn(t["from"])), DARK)
	if String(t["state"]) == "paid":
		ui.button("Сдать билет: вернут %s" % m(int(int(t["paid"]) * 0.8)), func() -> void: ui.act(Sea.cancel(t), "Билет сдан"), RED)

# ------------------------------------------------------------------ the company
var _co := ""
func _found_sea() -> void:
	ui.info("Паромы с машинами, круизные лайнеры, контейнеровозы: ваши корабли ходят между островами по расписанию, и на каждый можно подняться.", 15)
	if _co == "":
		_co = Lang.t(String(Fleet.NAMES[randi() % Fleet.NAMES.size()]))
	_field(_co, 20, func(t: String) -> void: _co = t)
	ui.button("Другое название", func() -> void:
		_co = Lang.t(String(Fleet.NAMES[randi() % Fleet.NAMES.size()]))
		ui.refresh(), DARK)
	ui.button("Основать компанию: %s" % m(Fleet.START), func() -> void: ui.act(Fleet.found(_co), "Компания зарегистрирована"), GREEN)

func _company() -> void:
	var c := Fleet.co()
	var est := Fleet.estimate()
	ui.info("«%s»" % c["name"], 20, Color(0.92, 0.95, 1.0))
	ui.info("Прогноз %s в день" % m(est), 20, UIStyle.MONEY if est >= 0 else Color(1.0, 0.55, 0.45))
	ui.gauge("Репутация", float(c["rep"]), 100, GOLD, "%d" % int(float(c["rep"])))
	ui.info("Перевезено пассажиров: %s" % Life.fmt(int(c["pax"])), 15, GREY)
	for u: Dictionary in Fleet.fleet():
		var g := Fleet.guess(u, u["line"])
		ui.row("«%s»" % u["nm"], "%s • %s • состояние %d %%" % [Lang.t(String(Sea.TYPES[u["t"]]["name"])), way_text(u), int(float(u["cond"]))], func() -> void: ui.push(String(u["nm"]), ship.bind(int(u["id"]))), m(g), GREEN if g >= 0 else RED)
	if Fleet.fleet().is_empty():
		ui.info("Кораблей пока нет. Подержанный паром окупается быстрее всего.")
	ui.row("Взять корабль", "Паромы, лайнеры, контейнеровоз: новые, с пробегом, в лизинг", func() -> void: ui.push("Взять корабль", offers_sea.bind(["ferry", "ferry_xl", "liner_s", "liner", "cargo"])), "", Color(0.15, 0.4, 0.3))
	ui.row("Цвета, логотип и название", "", func() -> void: ui.push("Цвета и название", sea_look.bind(-1)))
	ui.apps._steps("Тарифы", c, "k", 0.6, 1.8, "от обычных; дороже — меньше пассажиров")
	for i in Fleet.SERVICE.size():
		var s: Array = Fleet.SERVICE[i]
		var on_ := int(c["svc"]) == i
		ui.row("Сервис: %s" % Lang.t(String(s[0])).to_lower(), "%s • $%d на пассажира" % [Lang.t(String(s[3])), int(s[1])], func() -> void:
			c["svc"] = i
			ui.refresh(), "✔" if on_ else "", GREEN if on_ else Color(0.12, 0.13, 0.18))
	ui.row("Реклама на 3 дня", "Пассажиров больше%s" % (" • ещё %d дн." % int(c["ads"]) if int(c["ads"]) > 0 else ""), func() -> void: ui.act(Fleet.advertise(), "Реклама запущена"), m(Fleet.AD))
	ui.row("Ремонтировать корабли сами", "Механики не ждут приказа: ремонт, когда состояние ниже 60 %", func() -> void:
		c["auto"] = not bool(c["auto"])
		ui.refresh(), "ДА" if bool(c["auto"]) else "нет", GREEN if bool(c["auto"]) else DARK)
	ui.info("Прибыль за всё время: %s" % m(int(c["total"])), 16)
	if (c["log"] as Array).is_empty():
		ui.info("Первый итог будет в полночь.")
	for d: Dictionary in c["log"]:
		ui.info("День %d: рейсов %d, пассажиров %s, заполнено %d %%, выручка %s − рейсы %s − люди %s − лизинг %s − ремонт %s − налог %s, итог %s" % [int(d["d"]), int(d["n"]), Life.fmt(int(d["pax"])), roundi(float(d["load"]) * 100.0), m(int(d["rev"])), m(int(d["cost"])), m(int(d["wage"])), m(int(d["rent"])), m(int(d["fix"])), m(int(d["tax"])), m(int(d["profit"]))], 14,
			Color(0.7, 0.95, 0.7) if int(d["profit"]) >= 0 else Color(1.0, 0.6, 0.55))

static func way_text(u: Dictionary) -> String:
	var l: Array = u["line"]
	if l.is_empty():
		return Lang.t("стоит на рейде")
	if Fleet.kind(u) == "cargo":
		return Lang.t("ходит за океан")
	return " — ".join(l.map(func(p: String) -> String: return pn(p)))

func offers_sea(types: Array) -> void:
	for t: String in types:
		var sp: Dictionary = Sea.TYPES[t]
		var kd := Sea.kind(t)
		ui.section(String(sp["name"]))
		ui.info("%s • длина %d м • экипаж %d" % [Lang.t(String(sp["text"])), int(sp["l"]), int(sp["crew"])], 14, GREY)
		for how: String in (["new", "used"] if kd == "yacht" else ["used", "lease", "new"]):
			var c := Fleet.price(t, how) if how != "lease" else Fleet.lease(t) * 5
			ui.row(String({"new": "Новый корабль", "used": "С пробегом", "lease": "В лизинг"}[how]), "%s в день, задаток за 5 дней" % m(Fleet.lease(t)) if how == "lease" else "", func() -> void: ui.act(Fleet.buy(t, how), "Корабль ваш" if kd == "yacht" else "Корабль ваш: назначьте ему маршрут"), m(c))

# ------------------------------------------------------------------ one ship
var _round := {}                 # ship id -> the ports chosen for her round

func ship(id: int) -> void:
	var u := Fleet.unit(id)
	if _none(u):
		return
	var kd := Fleet.kind(u)
	side(u)
	ui.info("%s • %s" % [Lang.t(String(Sea.TYPES[u["t"]]["name"])), way_text(u)], 17)
	ui.info("Пассажиров: %s • заработал %s" % [Life.fmt(int(u["pax"])), m(int(u["sum"]))], 15, GREY)
	ui.gauge("Состояние", float(u["cond"]), 100, Color(0.5, 0.9, 0.55) if float(u["cond"]) > 45.0 else WARN, "%d %%" % int(float(u["cond"])))
	if float(u["cond"]) < 22.0:
		ui.info("Корабль не выпускают в море: нужен ремонт.", 16, WARN)
	if Fleet.fix_cost(u) > 0:
		ui.row("Отремонтировать", "", func() -> void: ui.act(Fleet.fix(id), "Корабль как новый"), m(Fleet.fix_cost(u)))
	var cs := Sea.calls("m%d" % id, Sea.now(), 3)
	if not cs.is_empty():
		ui.section("Ближайшие рейсы")
		for c: Dictionary in cs:
			ui.info("%s: %s → %s" % [Sea.when(c["t0"]), Lang.t(Harbour.place_name(c["from"])), Lang.t(Harbour.place_name(c["to"]))], 15)
		if kd != "cargo":
			ui.info("Подняться на свой корабль можно бесплатно: билет возьмите в расписании.", 14, GREY)
	match kd:
		"ferry":
			ui.section("Линия")
			for i in Sea.PORTS.size():
				for j in range(i + 1, Sea.PORTS.size()):
					var l := [Sea.PORTS[i], Sea.PORTS[j]]
					var on_: bool = (u["line"] as Array) == l
					var free := on_ or not Fleet.room_for(u["t"], l[0], l[1], id).is_empty()
					ui.row("%s — %s" % [pn(l[0]), pn(l[1])], "%d км • заполнится на %d %%" % [roundi(Sea.km(l[0], l[1])), roundi(Fleet.load_of(u, l[0], l[1]) * 100.0)] if free else "Причалы заняты", func() -> void: ui.act(Fleet.assign(id, [] if on_ else l), "Маршрут изменён"), ("✔ " if on_ else "") + m(Fleet.guess(u, l)) if free else "", GREEN if on_ else Color(0.12, 0.13, 0.18), free)
		"liner":
			ui.section("Круиз")
			var r: Array = _round.get(id, (u["line"] as Array).duplicate())
			if r.is_empty():
				r = [""]
			_round[id] = r
			ui.info("Выберите порты по порядку. Каждую ночь лайнер идёт в следующий, потом возвращается в первый.", 15, GREY)
			for p: String in Sea.PORTS:
				var k := r.find(p)
				ui.row(pn(p), "", func() -> void:
					if k >= 0:
						r.remove_at(k)
					else:
						r.append(p)
					ui.refresh(), "%d" % (k + 1) if k >= 0 else "", Color(0.15, 0.35, 0.6) if k >= 0 else Color(0.12, 0.13, 0.18))
			if r.size() > 1:
				ui.info("Прогноз %s в день" % m(Fleet.guess(u, r)), 17)
				ui.button("Отправить по этому кругу", func() -> void: ui.act(Fleet.assign(id, r), "Маршрут изменён"), GREEN, r != u["line"])
			if not (u["line"] as Array).is_empty():
				ui.button("Вернуть на рейд", func() -> void: ui.act(Fleet.assign(id, []), "Лайнер ждёт на рейде"), DARK)
		"cargo":
			ui.section("Работа")
			var on3 := not (u["line"] as Array).is_empty()
			ui.row("Рейсы за океан", "Двое суток на круг: чужие контейнеры за деньги, ваши — по себестоимости", func() -> void: ui.act(Fleet.assign(id, [] if on3 else ["", Sea.DEEP]), "Маршрут изменён"), ("✔ " if on3 else "") + m(Fleet.guess(u, ["", Sea.DEEP])), GREEN if on3 else Color(0.12, 0.13, 0.18))
	_name_row(id, u)
	ui.button("Вернуть лизинговой компании" if String(u["how"]) == "lease" else "Продать за %s" % m(Fleet.resale(u)), func() -> void:
		var e := Fleet.sell(id)
		if e == "":
			ui.back()
		ui.act(e, "Корабля больше нет в вашем флоте"), RED)

func _name_row(id: int, u: Dictionary) -> void:
	ui.section("Имя корабля")
	var nm := [String(u["nm"])]
	_field(nm[0], 18, func(t: String) -> void: nm[0] = t)
	ui.button("Сохранить название", func() -> void: ui.act(Fleet.rename(id, nm[0]), "Название изменено"), DARK)

func sea_look(id: int) -> void:
	var u := Fleet.unit(id) if id >= 0 else Fleet.co()
	if _none(u):
		return
	if id >= 0:
		side(u)
	else:
		ui.body.add_child(Side.new(Fleet.look({"t": "liner"}), "liner"))
	for q: Array in [["hull", "Корпус"], ["line", "Полоса"], ["funnel", "Труба и мачта" if id < 0 else "Мачта и детали"]]:
		_palette(q[1], String(u[q[0]]), func(c: String) -> void: Fleet.set_look(q[0], c, id))
	if id >= 0:
		ui.section("Салон")
		for t: String in Wings.TRIMS:
			ui.row(String(Wings.TRIMS[t]), "", func() -> void:
				Fleet.set_look("trim", t, id)
				ui.refresh(), "✔" if String(u["trim"]) == t else "", GREEN if String(u["trim"]) == t else Color(0.12, 0.13, 0.18))
		return
	ui.section("Логотип на трубе")
	_logo(u, func(key: String, v: Variant) -> void: Fleet.set_look(key, v))
	ui.section("Название")
	var nm := [String(u["name"])]
	_field(nm[0], 20, func(t2: String) -> void: nm[0] = t2)
	ui.button("Сохранить название", func() -> void:
		var t3 := String(nm[0]).strip_edges()
		if t3.length() < 2:
			ui.act("Слишком короткое название.", "")
			return
		Fleet.set_look("name", t3)
		ui.act("", "Название изменено"), DARK)

func yacht(id: int) -> void:
	var y := Fleet.unit(id)
	if _none(y):
		return
	side(y)
	ui.info("%s • %s" % [Lang.t(String(Sea.TYPES[y["t"]]["name"])), place(y)], 17)
	ui.info("Экипаж и стоянка %s в день" % m(Fleet.yacht_keep(y)), 15, GREY)
	ui.gauge("Состояние", float(y["cond"]), 100, Color(0.5, 0.9, 0.55) if float(y["cond"]) > 40.0 else WARN, "%d %%" % int(float(y["cond"])))
	if Fleet.fix_cost(y) > 0:
		ui.row("Отремонтировать", "", func() -> void: ui.act(Fleet.fix(id), "Яхта как новая"), m(Fleet.fix_cost(y)))
	ui.row("Сдавать, пока не нужна", "С 9 до 18 возит клиентов: около %s в день" % m(Fleet.yacht_income(y)), func() -> void:
		y["rent"] = not bool(y["rent"])
		ui.refresh(), "ДА" if bool(y["rent"]) else "нет", GREEN if bool(y["rent"]) else DARK)
	if int(y["last"]) != 0:
		ui.info("Вчера: %s" % m(int(y["last"])), 15)
	if (y["leg"] as Dictionary).is_empty():
		ui.section("Отправить в порт")
		for p: String in Sea.PORTS:
			if p != String(y["at"]):
				ui.row(pn(p), "%d км" % roundi(Sea.km(y["at"], p)), func() -> void: ui.act(Fleet.sail_to(id, p), "Яхта вышла в море"), m(Fleet.fuel(y["t"], y["at"], p)))
		ui.button("Маршрут к яхте", func() -> void: ui.go_to(Sea.frame(y["at"]) * Vector3(Sea.berth(y["at"], y["b"]).x, Sea.QUAY_Y, -6.0), "«%s»" % y["nm"]), DARK)
	ui.row("Цвета и отделка", "", func() -> void: ui.push("Цвета и отделка", sea_look.bind(id)))
	_name_row(id, y)
	ui.button("Продать за %s" % m(Fleet.resale(y)), func() -> void:
		var e := Fleet.sell(id)
		if e == "":
			ui.back()
		ui.act(e, "Яхта продана"), RED)

# ------------------------------------------------------------------ the trade of the port
var _good := "fruit"
var _to := "aurora"
var _out := false                # from the port of the city, or into it
var _n := 20

func trade() -> void:
	if not Harbour.has():
		ui.info("Для торговли нужен свой грузовой порт.")
		return
	var s := Harbour.st()
	ui.gauge("Груз в порту и в пути", Harbour.used(), Harbour.room(), Color(0.4, 0.7, 1.0), "%d / %d" % [Harbour.used(), Harbour.room()])
	ui.info("Погрузка: %d контейнеров в час • на торговле заработано %s" % [int(Harbour.rate()), m(int(s["sum"]))], 15, GREY)
	if Harbour.own_ships() > 0:
		ui.info("Свои контейнеровозы: ваши грузы идут по себестоимости.", 15, Color(0.7, 0.95, 0.7))
	ui.row("Крановщик", "Смена из %d контейнеров, $%d за каждый и премия за скорость" % [CraneJob.PIECES, CraneJob.PAY], func() -> void: _go_crane(), "GPS")
	ui.section("Лучшие сделки сегодня (за 50 контейнеров)")
	for q: Array in Harbour.ideas(4):
		ui.row(String(Harbour.GOODS[q[0]][0]), "%s → %s" % [Lang.t(Harbour.place_name(q[1])), Lang.t(Harbour.place_name(q[2]))], func() -> void:
			_good = q[0]
			_out = String(q[1]) == ""
			_to = q[2] if _out else q[1]
			ui.push("Своя сделка", deal), m(int(q[3])), GREEN)
	ui.row("Своя сделка", "Товар, направление и число контейнеров", func() -> void: ui.push("Своя сделка", deal), "", Color(0.15, 0.35, 0.6))
	if Harbour.can_export():
		ui.row("Экспорт своих машин", "За океаном платят %d %% от цены" % roundi(Harbour.car_index() * 100.0), func() -> void: ui.push("Экспорт машин", cars_out), "", Color(0.15, 0.35, 0.6))
	ui.section("Заказы других компаний")
	for i in Harbour.offers().size():
		var o: Dictionary = Harbour.offers()[i]
		ui.row("%s: %s × %d" % [o["who"], Lang.t(String(Harbour.GOODS[o["g"]][0])), int(o["n"])], "→ %s • срок: %d дн." % [Lang.t(Harbour.place_name(o["to"])), int(o["days"])], func() -> void: ui.act(Harbour.accept(i), "Заказ принят: краны начинают погрузку"), m(int(o["pay"])))
	if not (s["jobs"] as Array).is_empty():
		ui.section("В работе")
		for j: Dictionary in s["jobs"]:
			ui.gauge("%s, до %s" % [j["who"], Sea.when(j["by"])], float(j["done"]), float(j["n"]), GOLD, "%d / %d" % [int(float(j["done"])), int(j["n"])])
	if not (s["moves"] as Array).is_empty():
		ui.section("В пути")
		for g: Dictionary in s["moves"]:
			ui.info("%s × %d: %s → %s, %s" % [Lang.t(String(Harbour.GOODS[g["g"]][0])) if g.has("g") else CarMarket.title({"model": g["car"]}), int(g["n"]), Lang.t(Harbour.place_name(g["from"])), Lang.t(Harbour.place_name(g["to"])), Sea.when(g["t1"])], 15)

func _go_crane() -> void:
	var id: String = Firm.of_kind("port")[0]
	ui.go_to(Land.frame(id) * Vector3(-50, 0.1, -4.2), "Кран")

func deal() -> void:
	var a := "" if _out else _to
	var b := _to if _out else ""
	var gs := Harbour.GOODS.keys()
	ui.row("Товар: %s" % Lang.t(String(Harbour.GOODS[_good][0])), "Нажмите, чтобы выбрать другой вариант", func() -> void:
		_good = gs[(gs.find(_good) + 1) % gs.size()]
		ui.refresh(), "%d / %d" % [gs.find(_good) + 1, gs.size()])
	ui.row("Порт: %s" % Lang.t(Harbour.place_name(_to)), "Нажмите, чтобы выбрать другой порт", func() -> void:
		var l := Harbour.PLACES.slice(1)
		_to = l[(l.find(_to) + 1) % l.size()]
		ui.refresh())
	ui.row("Вывезти из Сан-Мирадо" if _out else "Привезти в Сан-Мирадо", "%s → %s" % [Lang.t(Harbour.place_name(a)), Lang.t(Harbour.place_name(b))], func() -> void:
		_out = not _out
		ui.refresh(), "изменить")
	_n = clampi(_n, 1, maxi(Harbour.spare(), 1))
	var steps := HFlowContainer.new()
	steps.add_theme_constant_override("h_separation", 6)
	ui.info("Контейнеров: %d (свободно мест %d)" % [_n, Harbour.spare()], 18)
	ui.body.add_child(steps)
	for d: int in [-50, -10, -1, 1, 10, 50]:
		steps.add_child(UIStyle.button("%+d" % d, func() -> void:
			_n = clampi(_n + d, 1, maxi(Harbour.spare(), 1))
			ui.refresh(), 16))
	var bp := Harbour.buy_price(_good, a)
	var sp := Harbour.sell_price(_good, b, _n)
	ui.info("Покупка: %s за контейнер\nПродажа: %s за контейнер\nФрахт: %s\nВ пути: %s" % [m(bp), m(sp), m(Harbour.freight(_n, a, b)), PhoneData.time_text(minf(Harbour.hours(_n, a, b), 23.9)) if Harbour.hours(_n, a, b) < 24.0 else "%d дн." % ceili(Harbour.hours(_n, a, b) / 24.0)], 16)
	var p := Harbour.profit(_good, _n, a, b)
	ui.info("Ожидаемая прибыль: %s" % m(p), 20, UIStyle.MONEY if p > 0 else Color(1.0, 0.55, 0.45))
	ui.info("Большая партия сбивает цену на несколько дней.", 14, GREY)
	ui.button("Купить и отправить за %s" % m(bp * _n + Harbour.freight(_n, a, b)), func() -> void: ui.act(Harbour.send(_good, _n, a, b), "Груз в пути"), GREEN, Harbour.spare() > 0)

func cars_out() -> void:
	ui.info("Машины со складов ваших заводов уходят за океан. Чем больше одной модели, тем ниже цена на неё.", 15, GREY)
	var any := false
	for md: Dictionary in AutoBrand.models():
		var id := String(md["id"])
		var n := Factory.in_store(id)
		if n < 1:
			continue
		any = true
		var one := int(float(VehicleCatalog.spec(id).get("price", 0)) * Harbour.car_index() * Harbour.glut("car:" + id))
		ui.section(CarMarket.title({"model": id}))
		ui.info("На складах: %d • %s за штуку" % [n, m(one)], 15)
		for k: int in [1, 5, 20, n]:
			if k <= n and (k != n or not n in [1, 5, 20]):
				ui.row("Отправить %d шт." % k, "", func() -> void: ui.act(Harbour.export(id, k), "Машины грузят на корабль"), m(one * k))
	if not any:
		ui.info("На складах заводов нет готовых машин.")
