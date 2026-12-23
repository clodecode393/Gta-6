class_name PhoneStreets
extends PhoneSky
## «Городской транспорт» in the app «Империя»: buses and stops, the robotaxi, the own transport company with its lines,
## electric buses, robotaxis and chargers.

static var _it: PhoneStreets

static func at(u: PhoneUI, w: GameWorld) -> PhoneStreets:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneStreets.new()
	_it.ui = u
	_it.world = w
	return _it

## the way of a line from above
class Plan extends Control:
	var stops: Array
	func _init(l: Array) -> void:
		stops = l
		custom_minimum_size = Vector2(0, 190)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.13, 0.17))
		var g := Transit.gen()
		var w := Transit.way(stops) if stops.size() > 1 else {}
		var r := Rect2(Vector2(-3900, -1700), Vector2(7750, 4200))
		var k := minf(size.x / r.size.x, size.y / r.size.y)
		var o := (size - r.size * k) * 0.5 - r.position * k
		if not w.is_empty():
			var pts := PackedVector2Array()
			for i in (w["edges"] as Array).size():
				var p: Vector3 = g.nodes[w["from"][i]]
				pts.append(Vector2(p.x, p.z) * k + o)
			pts.append(pts[0])
			draw_polyline(pts, Color(0.3, 1.0, 0.65), 3.0)
		for i2 in Transit.STOPS.size():
			var p2: Vector2 = (Transit.STOPS[i2][1] as Vector2) * k + o
			var n := stops.map(func(q: Variant) -> int: return int(q)).find(i2)
			draw_circle(p2, 7.0 if n >= 0 else 4.0, Color(1.0, 0.85, 0.3) if n >= 0 else Color(0.5, 0.55, 0.62))
			if n >= 0:
				draw_string(ThemeDB.fallback_font, p2 + Vector2(-4, 4.5), str(n + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.1, 0.1, 0.1))

# ------------------------------------------------------------------ the first page
func home() -> void:
	ui.section("Пассажиру")
	ui.row("Остановки и автобусы", "Когда придёт автобус и куда он едет", func() -> void: ui.push("Остановки", stops_page), "", Color(0.1, 0.4, 0.3))
	ui.row("Роботакси", _cab_text(), func() -> void: ui.push("Роботакси", cab_page), "", Color(0.1, 0.35, 0.45))
	ui.section("Своя транспортная компания")
	if Transit.founded():
		_company()
	else:
		_found_streets()

func _cab_text() -> String:
	var c := world.streets.cab
	return "Приедет само и отвезёт к метке на карте" if c.is_empty() else ("Ждёт вас у обочины" if bool(c["arrived"]) else "Уже едет к вам")

# ------------------------------------------------------------------ passenger
func stops_page() -> void:
	var p := world.map_pos()
	var l := range(Transit.STOPS.size()).filter(func(i: int) -> bool: return Transit.stop_edge(i) >= 0)
	l.sort_custom(func(a: int, b: int) -> bool: return Vector2(p.x, p.z).distance_squared_to(Transit.STOPS[a][1]) < Vector2(p.x, p.z).distance_squared_to(Transit.STOPS[b][1]))
	for i: int in l:
		var d := world.streets.departures(i)
		var nos := []
		for q: Dictionary in d:
			if not String(q["q"]["no"]) in nos:
				nos.append(String(q["q"]["no"]))
		ui.row(Transit.stop_name(i), "Автобусы: %s • ближайший %s" % [", ".join(nos), StreetWorld.in_min(float(d[0]["in"]))] if not d.is_empty() else "Пока без автобусов", func() -> void: ui.push(Transit.stop_name(i), stop_page.bind(i)), "%d м" % int(Vector2(p.x, p.z).distance_to(Transit.STOPS[i][1])), Color(0.1, 0.4, 0.3) if not d.is_empty() else DARK)

func stop_page(i: int) -> void:
	ui.button("Маршрут на остановку", func() -> void: ui.go_to(sign_of(i), Transit.stop_name(i)), DARK)
	ui.section("Ближайшие автобусы")
	var l := world.streets.departures(i)
	if l.is_empty():
		ui.info("Здесь пока не ходит ни один автобус. Можно проложить свою линию.")
	for d: Dictionary in l:
		var q: Dictionary = d["q"]
		ui.info("№ %s • %s\n%s" % [q["no"], StreetWorld.in_min(float(d["in"])), route_text(q["stops"])], 16)

## the sign on the side where the lines stop
func sign_of(i: int) -> Vector3:
	var best := Vector3.INF
	for s: Array in world.streets.signs:
		if int(s[0]) == i and (best == Vector3.INF or (s[2] as Label3D).text != "BUS"):
			best = s[1]
	return best

static func route_text(l: Array) -> String:
	return " → ".join(l.map(func(x: Variant) -> String: return Lang.t(Transit.stop_name(int(x)))))

func cab_page() -> void:
	var sw := world.streets
	ui.info("Машина без водителя приедет на вашу улицу и сама довезёт до метки. В пути можно смотреть город, сменить вид или перемотать время.", 15)
	if not sw.cab.is_empty():
		ui.info(_cab_text(), 20, GOLD)
		if sw.ride == null:
			ui.button("Отменить заказ", func() -> void:
				sw.cancel_cab()
				ui.refresh(), RED)
		return
	var hud := world.hud
	if hud.waypoint == Vector3.INF:
		ui.info("Сначала поставьте метку на карте: туда машина и поедет.", 17, WARN)
	else:
		var d := world.map_pos().distance_to(hud.waypoint) * 1.25
		ui.info("До метки примерно %d м по улицам" % int(d), 18)
		ui.button("Вызвать роботакси: бесплатно, оно ваше" if Transit.founded() and not Transit.robos().is_empty() else "Вызвать роботакси: примерно %s" % m(Transit.robo_fare(d)), func() -> void:
			var e := sw.call_cab(hud.waypoint)
			if e == "":
				hud.close_all()
			else:
				ui.act(e, ""), GREEN)

# ------------------------------------------------------------------ the company
var _co := ""
func _found_streets() -> void:
	ui.info("Проложите свои автобусные линии по улицам города, купите электробусы, зарядки и роботакси. Автобусы ездят по-настоящему: в них можно сесть и поехать.", 15)
	if _co == "":
		_co = Lang.t(String(Transit.NAMES[randi() % Transit.NAMES.size()]))
	_field(_co, 20, func(t: String) -> void: _co = t)
	ui.button("Другое название", func() -> void:
		_co = Lang.t(String(Transit.NAMES[randi() % Transit.NAMES.size()]))
		ui.refresh(), DARK)
	ui.button("Основать компанию: %s" % m(Transit.START), func() -> void: ui.act(Transit.found(_co), "Компания зарегистрирована"), GREEN)

func _company() -> void:
	var c := Transit.co()
	var est := Transit.estimate()
	ui.info("«%s»" % c["name"], 20, Color(0.92, 0.95, 1.0))
	ui.info("Прогноз %s в день" % m(est), 20, UIStyle.MONEY if est >= 0 else Color(1.0, 0.55, 0.45))
	ui.gauge("Репутация", float(c["rep"]), 100, GOLD, "%d" % int(float(c["rep"])))
	ui.section("Линии")
	for l: Dictionary in Transit.lines():
		var d := Transit.day_of(l)
		var g := Transit.guess(l)
		ui.row("Линия %s" % l["no"], route_text(l["stops"]), func() -> void: ui.push("Линия %s" % l["no"], line.bind(int(l["id"]))), m(g) if float(d["room"]) > 0.0 else Lang.t("нет автобусов"), (GREEN if g >= 0 else RED) if float(d["room"]) > 0.0 else DARK)
	if Transit.lines().size() < Transit.MOST_LINES:
		ui.row("Проложить линию", "Линий: %d из %d" % [Transit.lines().size(), Transit.MOST_LINES], func() -> void:
			_pick = []
			ui.push("Новая линия", plan.bind(-1)), "", Color(0.15, 0.4, 0.3))
	ui.section("Парк")
	ui.row("Электробусы", "В парке: %d • без линии: %d" % [Transit.buses().size(), Transit.on_line(-1).size()], func() -> void: ui.push("Электробусы", depot), "", Color(0.1, 0.4, 0.3))
	ui.row("Роботакси", "Машин: %d из %d • одна приносит около %s в день" % [Transit.robos().size(), Transit.MOST_ROBO, m(int(Transit.robo_day()))], func() -> void: ui.push("Парк роботакси", robo), "", Color(0.1, 0.35, 0.45))
	ui.gauge("Зарядки: занято", minf(Transit.need(), Transit.plugs()), maxf(Transit.plugs(), 1.0), WARN if Transit.charged() < 1.0 else Color(0.4, 0.9, 0.65), "%.1f / %d" % [Transit.need(), Transit.plugs()])
	if Transit.charged() < 1.0:
		ui.info("Зарядок не хватает: на линии выходит только %d %% парка." % int(Transit.charged() * 100.0), 15, WARN)
	ui.row("Ещё одна зарядная станция", "Одна — на 3 автобуса или 8 роботакси; свободные продают энергию водителям", func() -> void: ui.act(Transit.buy_plug(), "Станция установлена в депо"), m(Transit.CHARGER))
	ui.info("Энергия вдвое дешевле: её даёт ваша электростанция." if Transit.energy() < 1.0 else "Своя электростанция сделает энергию вдвое дешевле.", 14, GREY)
	ui.section("Управление")
	ui.row("Цвета и название", "", func() -> void: ui.push("Цвета и название", look))
	ui.apps._steps("Тарифы", c, "k", 0.6, 2.0, "от обычных; дороже — меньше пассажиров")
	ui.apps._steps("Цена роботакси", c, "rk", 0.6, 2.0, "от обычной")
	for i in Transit.SERVICE.size():
		var s: Array = Transit.SERVICE[i]
		var on_ := int(c["svc"]) == i
		ui.row("Сервис: %s" % Lang.t(String(s[0])).to_lower(), "%s • $%.2f на пассажира" % [Lang.t(String(s[3])), float(s[1])], func() -> void:
			c["svc"] = i
			ui.refresh(), "✔" if on_ else "", GREEN if on_ else Color(0.12, 0.13, 0.18))
	ui.row("Реклама на 3 дня", "Пассажиров больше%s" % (" • ещё %d дн." % int(c["ads"]) if int(c["ads"]) > 0 else ""), func() -> void: ui.act(Transit.advertise(), "Реклама запущена"), m(Transit.AD))
	ui.row("Ремонтировать автобусы сами", "Механики не ждут приказа: ремонт, когда состояние ниже 55 %", func() -> void:
		c["auto"] = not bool(c["auto"])
		ui.refresh(), "ДА" if bool(c["auto"]) else "нет", GREEN if bool(c["auto"]) else DARK)
	ui.info("Перевезено: %s • прибыль за всё время: %s" % [Life.fmt(int(c["pax"])), m(int(c["total"]))], 16)
	if (c["log"] as Array).is_empty():
		ui.info("Первый итог будет в полночь.")
	for d2: Dictionary in c["log"]:
		ui.info("День %d: пассажиров %s, заполнено %d %%, билеты %s + роботакси %s + зарядки %s − расходы %s − ремонт %s − налог %s, итог %s" % [int(d2["d"]), Life.fmt(int(d2["pax"])), roundi(float(d2["load"]) * 100.0), m(int(d2["rev"])), m(int(d2["robo"])), m(int(d2["plug"])), m(int(d2["cost"])), m(int(d2["fix"])), m(int(d2["tax"])), m(int(d2["profit"]))], 14,
			Color(0.7, 0.95, 0.7) if int(d2["profit"]) >= 0 else Color(1.0, 0.6, 0.55))

# ------------------------------------------------------------------ a line
var _pick: Array = []

## choose the stops one after another
func plan(id: int) -> void:
	ui.body.add_child(Plan.new(_pick))
	var e := Transit.line_error(_pick)
	ui.info("Нажимайте остановки в том порядке, в котором поедет автобус. Он ходит по кругу.", 15)
	if e == "":
		var w := Transit.way(_pick)
		ui.info("Круг %.1f км • один автобус проходит его за %d мин" % [float(w["len"]) / 1000.0, roundi(float(w["time"]) / 2.0)], 18, GOLD)
		ui.button("Открыть линию" if id < 0 else "Изменить маршрут", func() -> void:
			var r := Transit.add_line(_pick) if id < 0 else Transit.set_stops(id, _pick)
			if r == "":
				ui.back()
			ui.act(r, "Маршрут готов"), GREEN)
	elif _pick.size() > 1:
		ui.info(e, 16, WARN)
	for i in Transit.STOPS.size():
		if Transit.stop_edge(i) < 0:
			continue
		var n := _pick.find(i)
		ui.row(Transit.stop_name(i), "Пассажиров: %s" % Lang.t("много" if float(Transit.STOPS[i][2]) > 1.25 else ("обычно" if float(Transit.STOPS[i][2]) > 0.85 else "мало")), func() -> void:
			if n >= 0:
				_pick.erase(i)
			elif _pick.size() < 7:
				_pick.append(i)
			ui.refresh(), str(n + 1) if n >= 0 else "+", GREEN if n >= 0 else DARK)

func line(id: int) -> void:
	var l := Transit.line(id)
	if l.is_empty():
		ui.info("Этой линии больше нет.")
		return
	ui.body.add_child(Plan.new(l["stops"]))
	ui.info(route_text(l["stops"]), 16, Color(0.7, 1.0, 0.85))
	var d := Transit.day_of(l)
	var w := Transit.way(l["stops"])
	if float(d["room"]) > 0.0:
		var g := Transit.guess(l)
		ui.info("Прогноз %s в день" % m(g), 20, UIStyle.MONEY if g >= 0 else Color(1.0, 0.55, 0.45))
		ui.gauge("Хотят ехать / места", minf(float(d["want"]), float(d["room"])), float(d["room"]), GOLD, "%s / %s" % [Life.fmt(int(d["want"])), Life.fmt(int(d["room"]))])
		ui.info("Автобус каждые %d мин • вчера пассажиров: %s" % [roundi(float(d["every"])), Life.fmt(int(l["last"]))], 15, GREY)
		if float(d["want"]) > float(d["room"]):
			ui.info("Автобусы переполнены: добавьте ещё один или больший.", 15, WARN)
	else:
		ui.info("На линии нет автобусов.", 17, WARN)
	ui.info("Круг %.1f км" % (float(w["len"]) / 1000.0), 15, GREY)
	ui.section("Автобусы линии")
	for u: Dictionary in Transit.on_line(id):
		ui.row(String(Transit.TYPES[u["t"]]["name"]), "Состояние %d %%" % int(float(u["cond"])), func() -> void: ui.push("Электробус", bus.bind(int(u["id"]))), "", GREEN if float(u["cond"]) > 40.0 else RED)
	var free := Transit.on_line(-1)
	if not free.is_empty():
		ui.row("Поставить автобус из депо", "Свободных: %d" % free.size(), func() -> void: ui.act(Transit.assign(int((Transit.on_line(-1)[0] as Dictionary)["id"]), id), "Автобус вышел на линию"), "+", GREEN)
	ui.row("Купить автобус на эту линию", "", func() -> void: ui.push("Купить автобус", bus_shop.bind(id)), "", Color(0.15, 0.4, 0.3))
	ui.button("Изменить маршрут", func() -> void:
		_pick = (l["stops"] as Array).map(func(q: Variant) -> int: return int(q))
		ui.push("Маршрут", plan.bind(id)), DARK)
	ui.button("Закрыть линию", func() -> void:
		Transit.drop_line(id)
		ui.back()
		ui.act("", "Линия закрыта, автобусы в депо"), RED)

# ------------------------------------------------------------------ the depot
func depot() -> void:
	ui.row("Купить автобус", "Новый или подержанный", func() -> void: ui.push("Купить автобус", bus_shop.bind(-1)), "", Color(0.15, 0.4, 0.3))
	for u: Dictionary in Transit.buses():
		var l := Transit.line(int(u["line"]))
		ui.row(String(Transit.TYPES[u["t"]]["name"]), "%s • состояние %d %%" % [Lang.t("Линия %s") % l["no"] if not l.is_empty() else Lang.t("в депо"), int(float(u["cond"]))], func() -> void: ui.push("Электробус", bus.bind(int(u["id"]))), "", (GREEN if float(u["cond"]) > 40.0 else RED) if not l.is_empty() else DARK)

func bus_shop(id: int) -> void:
	for t: String in Transit.TYPES:
		var ty: Dictionary = Transit.TYPES[t]
		ui.section(String(ty["name"]))
		ui.info("%s • мест: %d" % [Lang.t(String(ty["text"])), int(ty["seats"])], 15)
		for how: String in ["new", "used"]:
			ui.row("Новый" if how == "new" else "Подержанный", "Ломается реже, энергии меньше" if how == "new" else "Дёшево, но ремонт чаще", func() -> void: ui.act(Transit.buy(t, how, id), "Автобус вышел на линию" if id >= 0 else "Автобус в депо"), m(Transit.price(t, how)))

func bus(id: int) -> void:
	var u := Transit.bus(id)
	if u.is_empty():
		ui.info("Этого автобуса больше нет.")
		return
	ui.info(String(Transit.TYPES[u["t"]]["name"]), 20)
	ui.gauge("Состояние", float(u["cond"]), 100, Color(0.5, 0.9, 0.55) if float(u["cond"]) > 45.0 else WARN, "%d %%" % int(float(u["cond"])))
	ui.info("Перевёз пассажиров: %s • заработал %s" % [Life.fmt(int(float(u["pax"]))), m(int(float(u["sum"])))], 16)
	if Transit.fix_cost(u) > 0:
		ui.row("Отремонтировать", "Батарея, двери, салон", func() -> void: ui.act(Transit.fix(id), "Автобус как новый"), m(Transit.fix_cost(u)))
	ui.section("Линия")
	for l: Dictionary in Transit.lines():
		var on_ := int(l["id"]) == int(u["line"])
		ui.row("Линия %s" % l["no"], route_text(l["stops"]), func() -> void: ui.act(Transit.assign(id, -1 if on_ else int(l["id"])), "Готово"), "✔" if on_ else "", GREEN if on_ else DARK)
	ui.button("Продать за %s" % m(Transit.resale(u)), func() -> void:
		var e := Transit.sell(id)
		if e == "":
			ui.back()
		ui.act(e, "Автобус продан"), RED)

func robo() -> void:
	ui.info("Роботакси сами возят людей по городу. Чем их больше, тем меньше заказов на каждую машину. Ездить на своих можно бесплатно.", 15)
	if Transit.robos().size() >= 5:
		var sum := 0.0
		for r: Dictionary in Transit.robos():
			sum += float(r["sum"])
		ui.info("Весь парк заработал %s" % m(int(sum)), 17)
	ui.section("Купить")
	for md: String in Transit.robo_models():
		ui.row(String(VehicleCatalog.spec(md)["name"]), "Вместе с датчиками и компьютером", func() -> void: ui.act(Transit.buy_robo(md), "Роботакси вышло в город"), m(Transit.robo_price(md)))
	if not Transit.robos().is_empty():
		ui.section("Ваши машины")
	for r2: Dictionary in Transit.robos():
		ui.row(String(VehicleCatalog.spec(r2["m"])["name"]) if VehicleCatalog.all().has(r2["m"]) else String(r2["m"]), "Заработала %s" % m(int(float(r2["sum"]))), func() -> void: ui.act(Transit.sell_robo(int(r2["id"])), "Машина продана"), "продать", DARK)

func look() -> void:
	var c := Transit.co()
	for q: Array in [["body", "Кузов"], ["line", "Полоса и надпись"]]:
		_palette(q[1], String(c[q[0]]), func(v: String) -> void: Transit.set_look(q[0], v))
	ui.section("Название")
	var nm := [String(c["name"])]
	_field(nm[0], 20, func(t2: String) -> void: nm[0] = t2)
	ui.button("Сохранить название", func() -> void:
		var t3 := String(nm[0]).strip_edges()
		if t3.length() < 2:
			ui.act("Слишком короткое название.", "")
			return
		Transit.set_look("name", t3)
		ui.act("", "Название изменено"), DARK)
