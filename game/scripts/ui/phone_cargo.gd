class_name PhoneCargo
extends PhoneSky
## «Грузоперевозки» in the app «Империя»: orders, trucks and drivers, contracts, own trade and the warehouse, cargo planes,
## the map with everything that is on the road.

static var _it: PhoneCargo

static func at(u: PhoneUI, w: GameWorld) -> PhoneCargo:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneCargo.new()
	_it.ui = u
	_it.world = w
	return _it

## the island from above with the trucks on it; `only`: the way of this one is drawn
class Chart extends Control:
	const AREA := Rect2(-4500, -2700, 9000, 5600)
	var world: GameWorld
	var only := -1
	var pair: Array = []
	var _t := 0.0
	func _init(w: GameWorld, id := -1, ab: Array = []) -> void:
		world = w
		only = id
		pair = ab
		custom_minimum_size = Vector2(0, 250)
		clip_contents = true
	func _process(d: float) -> void:
		_t += d
		if _t > 0.5:
			_t = 0.0
			queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.2, 0.3))
		var k := maxf(size.x / AREA.size.x, 0.001)
		var o := Vector2(0, (size.y - AREA.size.y * k) * 0.5) - AREA.position * k
		var tex: Texture2D = world.hud.minimap.tex if world.hud.minimap != null else null
		if tex != null:
			var mpp := MapRenderer.M_PER_PX
			draw_texture_rect_region(tex, Rect2(AREA.position * k + o, AREA.size * k), Rect2((AREA.position + Vector2.ONE * WorldGen.HALF) / mpp, AREA.size / mpp), Color(0.62, 0.62, 0.66))
		var g := Haul.gen()
		var lines := []
		if pair.size() == 2:
			lines.append(Haul.way(pair[0], pair[1]))
		for u: Dictionary in Haul.trucks():
			var tr: Dictionary = u["trip"]
			if (only < 0 or int(u["id"]) == only) and not tr.is_empty() and String(tr["ph"]) in ["go", "ride"] and String(tr["a"]) != String(tr["b"]):
				lines.append(Haul.way(tr["a"], tr["b"]))
		for w: Dictionary in lines:
			if w.is_empty() or (w["edges"] as Array).is_empty():
				continue
			var pts := PackedVector2Array()
			for i in (w["edges"] as Array).size():
				var p := g.nodes[w["from"][i]]
				pts.append(Vector2(p.x, p.z) * k + o)
			var e: Vector3 = g.nodes[g.edge_other(int((w["edges"] as Array).back()), int((w["from"] as Array).back()))]
			pts.append(Vector2(e.x, e.z) * k + o)
			draw_polyline(pts, Color(1.0, 0.72, 0.3, 0.75), 2.0)
		for i2 in Haul.PLACES.size():
			draw_circle((Haul.PLACES[i2][1] as Vector2) * k + o, 4.0, Color(0.85, 0.9, 1.0))
		for h: String in Haul.hubs():
			var q := Haul.pos_of(h)
			draw_rect(Rect2(Vector2(q.x, q.z) * k + o - Vector2(5, 5), Vector2(10, 10)), Color(1.0, 0.55, 0.2))
		for u2: Dictionary in Haul.trucks():
			if only >= 0 and int(u2["id"]) != only:
				continue
			var p2 := world.cargo.where(u2)
			var c := Color(0.35, 1.0, 0.5) if not (u2["trip"] as Dictionary).is_empty() else Color(0.75, 0.75, 0.8)
			draw_circle(Vector2(p2.x, p2.z) * k + o, 6.0, Color(0.05, 0.05, 0.08))
			draw_circle(Vector2(p2.x, p2.z) * k + o, 4.5, c)
		var me := world.map_pos()
		draw_circle(Vector2(me.x, me.z) * k + o, 4.0, Color(1.0, 0.95, 0.3))

static func tons(t: float) -> String:
	return ("%.1f т" if absf(t - roundf(t)) > 0.04 else "%.0f т") % t

static func goods(g: String) -> String:
	return Lang.t(String(Haul.GOODS[g][0]))

static func left(t: float) -> String:
	return Lang.t("%d ч") % maxi(int((t - Haul.now()) / 120.0), 0)

# ------------------------------------------------------------------ the first page
func home() -> void:
	if not Haul.founded():
		_found_cargo()
		return
	var c := Haul.co()
	var est := Haul.estimate()
	ui.info("«%s»" % c["name"], 20, Color(0.92, 0.95, 1.0))
	if not world.cargo.run.is_empty():
		var o: Dictionary = world.cargo.run["o"]
		ui.info("Вы за рулём: %s, %s → %s" % [goods(o["g"]), Haul.place_name(o["a"]), Haul.place_name(o["b"])], 17, GOLD)
		ui.button("Отказаться от рейса", func() -> void:
			world.cargo.give_up()
			ui.refresh(), RED)
	ui.info("Прогноз %s в день" % m(est), 20, UIStyle.MONEY if est >= 0 else Color(1.0, 0.55, 0.45))
	ui.gauge("Репутация", float(c["rep"]), 100, GOLD, "%d" % int(float(c["rep"])))
	ui.body.add_child(Chart.new(world))
	var out := Haul.trucks().filter(func(u: Dictionary) -> bool: return not (u["trip"] as Dictionary).is_empty()).size()
	ui.section("Работа")
	ui.row("Заказы", "Свободных заказов: %d" % (Haul.st()["offers"] as Array).size(), func() -> void: ui.push("Заказы", offers), "", Color(0.45, 0.28, 0.1))
	ui.row("Грузовики", "Всего: %d из %d • в рейсе: %d" % [Haul.trucks().size(), Haul.most(), out], func() -> void: ui.push("Грузовики", fleet), "", Color(0.4, 0.25, 0.12))
	ui.row("Водители", "Работают: %d • без машины: %d" % [Haul.people().size(), Haul.people().filter(func(p: Dictionary) -> bool: return Haul.truck_of(int(p["id"])).is_empty()).size()], func() -> void: ui.push("Водители", crew), "", Color(0.2, 0.32, 0.42))
	ui.row("Постоянные маршруты", "Договоров: %d из %d" % [Haul.routes().size(), Haul.MOST_ROUTES], func() -> void: ui.push("Постоянные маршруты", contracts), "", Color(0.15, 0.38, 0.32))
	ui.row("Своя торговля и склад", "На складе %d из %d т • в пути %d т" % [int(Haul.stored()), int(Haul.room()), int(_moving())], func() -> void: ui.push("Торговля", trade), "", Color(0.38, 0.32, 0.1))
	ui.row("Грузовые самолёты", "Самолётов: %d из %d" % [Haul.planes().size(), Haul.MOST_PLANES], func() -> void: ui.push("Грузовые самолёты", air), "", Color(0.15, 0.28, 0.5))
	ui.row("Контейнеровозы и порт", "Приложение «Море»", func() -> void: ui.push("Море", Late.of("PhoneSea").at(ui, world).home), "", Color(0.1, 0.3, 0.42))
	if Haul.hubs().is_empty():
		ui.info("Постройте логистический центр на своём участке: там помещается больше грузовиков, есть склад, ремонт и своя заправка.", 15, GREY)
	else:
		for id: String in Haul.hubs():
			ui.row(String(Firm.rec(id)["name"]), "Логистический центр", func() -> void: PhoneFirms.push_site(ui, world, id))
	ui.section("Управление")
	ui.row("Диспетчер сам раздаёт заказы", "Свободный грузовик берёт самый выгодный заказ", func() -> void:
		c["auto"] = not bool(c["auto"])
		ui.refresh(), "ДА" if bool(c["auto"]) else "нет", GREEN if bool(c["auto"]) else DARK)
	ui.row("Ремонтировать сами", "Механики не ждут приказа: ремонт, когда состояние ниже 55 %", func() -> void:
		c["fixer"] = not bool(c["fixer"])
		ui.refresh(), "ДА" if bool(c["fixer"]) else "нет", GREEN if bool(c["fixer"]) else DARK)
	ui.row("Цвета и название", "", func() -> void: ui.push("Цвета и название", look))
	ui.info("Рейсов: %s • перевезено %s т • прибыль за всё время: %s" % [Life.fmt(int(c["runs"])), Life.fmt(int(float(c["tons"]))), m(int(c["total"]))], 16)
	if not (Haul.st()["done"] as Array).is_empty():
		ui.section("Последние рейсы")
	for d: Dictionary in (Haul.st()["done"] as Array).slice(0, 6):
		ui.info("%s, %s: %s → %s • %s%s" % [goods(d["g"]), tons(float(d["t"])), Haul.place_name(d["a"]), Haul.place_name(d["b"]), m(int(d["pay"])), " • " + Lang.t("опоздал") if bool(d["late"]) else ""], 15, Color(1.0, 0.75, 0.6) if bool(d["late"]) or float(d["care"]) < 0.95 else GREY)
	if (c["log"] as Array).is_empty():
		ui.info("Первый итог будет в полночь.")
	else:
		ui.section("Итоги дня")
	for d2: Dictionary in c["log"]:
		ui.info("День %d: рейсов %d, %d т. Заказы %s + самолёты %s − топливо %s − зарплаты %s − ремонт %s − налог %s, итог %s; торговля %s" % [int(d2["d"]), int(d2["runs"]), int(float(d2["tons"])), m(int(d2["rev"])), m(int(d2["air"])), m(int(d2["fuel"])), m(int(d2["wage"])), m(int(d2["fix"])), m(int(d2["tax"])), m(int(d2["profit"])), m(int(d2["trade"]))], 15,
			Color(0.7, 0.95, 0.7) if int(d2["profit"]) >= 0 else Color(1.0, 0.6, 0.55))

func _moving() -> float:
	var t := 0.0
	for o: Dictionary in Haul.moving():
		t += float(o["t"])
	return t

var _nm := ""
func _found_cargo() -> void:
	ui.info("Свои грузовики, водители и заказы со всего города. Машины по-настоящему едут по дорогам: их видно на улицах и на карте. Можно сесть за руль и отвезти груз самому, торговать своим товаром и отправлять грузовые самолёты на острова.", 16)
	if _nm == "":
		_nm = Lang.t(String(Haul.NAMES[randi() % Haul.NAMES.size()]))
	_field(_nm, 20, func(t: String) -> void: _nm = t)
	ui.button("Другое название", func() -> void:
		_nm = Lang.t(String(Haul.NAMES[randi() % Haul.NAMES.size()]))
		ui.refresh(), DARK)
	ui.button("Основать компанию: %s" % m(Haul.START), func() -> void: ui.act(Haul.found(_nm), "Компания зарегистрирована"), GREEN)

# ------------------------------------------------------------------ orders
func offers() -> void:
	var l: Array = (Haul.st()["offers"] as Array).duplicate()
	if Haul.trucks().is_empty():
		ui.info("Сначала купите грузовик.", 17, WARN)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["pay"]) > int(b["pay"]))
	if l.is_empty():
		ui.info("Сейчас заказов нет. Новые появляются каждый час.")
	for o: Dictionary in l:
		var ok := Haul.trucks().any(func(u: Dictionary) -> bool: return Haul.can(u, o))
		ui.row("%s%s, %s" % ["⚡ " if bool(o["hot"]) else "", goods(o["g"]), tons(float(o["t"]))], "%s → %s • %.1f км • ещё %s%s" % [Haul.place_name(o["a"]), Haul.place_name(o["b"]), Haul.km(o["a"], o["b"]), left(float(o["till"])), "" if ok else " • " + _needs(o)],
			func() -> void: ui.push("Заказ", order.bind(int(o["id"]))), m(int(o["pay"])), GREEN if ok else DARK)

func _needs(o: Dictionary) -> String:
	var body := String(Haul.GOODS[o["g"]][3])
	return Lang.t({"cool": "нужен рефрижератор", "flat": "нужен бортовой", "tank": "нужен бензовоз"}.get(body, "нужен грузовик больше"))

func order(id: int) -> void:
	var o := Haul.offer(id)
	if o.is_empty():
		ui.info("Этот заказ уже забрали.")
		return
	ui.info("%s, %s" % [goods(o["g"]), tons(float(o["t"]))], 22)
	ui.info("Заказчик: %s" % (Lang.t(String(o["client"])) if String(o["own"]) == "" else "«%s»" % o["client"]), 16)
	if String(o["own"]) != "":
		ui.info("Это ваше предприятие: платит меньше, зато три дня туда приходит больше людей.", 15, GOLD)
	if bool(o["hot"]):
		ui.info("Срочно: платят больше, времени меньше.", 15, WARN)
	ui.info("%s → %s, %.1f км" % [Haul.place_name(o["a"]), Haul.place_name(o["b"]), Haul.km(o["a"], o["b"])], 17)
	ui.info("Плата %s • доставить за %s" % [m(int(o["pay"])), left(float(o["till"]))], 19, UIStyle.MONEY)
	ui.body.add_child(Chart.new(world, 0, [o["a"], o["b"]]))
	ui.section("Кто повезёт")
	var some := false
	for u: Dictionary in Haul.trucks():
		if not Haul.can(u, o) or not Haul.idle(u):
			continue
		some = true
		var nm := String(Haul.TYPES[u["t"]]["name"])
		if Haul.ready(u):
			ui.row("Отправить: %s" % Lang.t(nm), "%s • останется %s" % [Haul.man_name(Haul.person(int(u["man"]))), m(int(Haul.gain(u, o)))], func() -> void:
				var e := Haul.give(int(u["id"]), id)
				if e == "":
					ui.back()
				ui.act(e, "Грузовик выехал"), "", GREEN)
		ui.row("Повезти самому: %s" % Lang.t(nm), "Плата на 35 % выше: %s" % m(int(int(o["pay"]) * CargoWorld.BONUS)), func() -> void:
			var e2 := world.cargo.start(int(u["id"]), id)
			if e2 == "":
				world.hud.close_all()
			else:
				ui.act(e2, ""), "", Color(0.5, 0.35, 0.1))
	if not some:
		ui.info(("Подходящие грузовики сейчас в рейсе." if Haul.trucks().any(func(u2: Dictionary) -> bool: return Haul.can(u2, o)) else Lang.t("Не подходит ни один ваш грузовик:") + " " + _needs(o)), 16, WARN)
		ui.row("Купить грузовик", "", func() -> void: ui.push("Купить грузовик", shop_trucks))

# ------------------------------------------------------------------ trucks
func fleet() -> void:
	ui.row("Купить грузовик", "Новый или подержанный", func() -> void: ui.push("Купить грузовик", shop_trucks), "", Color(0.15, 0.4, 0.3))
	for u: Dictionary in Haul.trucks():
		var tr: Dictionary = u["trip"]
		ui.row(String(Haul.TYPES[u["t"]]["name"]), "%s%s • %d %%" % [Lang.t(Haul.why(u)), "" if tr.is_empty() else ": %s → %s" % [goods(tr["o"]["g"]), Haul.place_name(tr["o"]["b"])], int(float(u["cond"]))], func() -> void: ui.push("Грузовик", truck.bind(int(u["id"]))), m(int(float(u["sum"]))), GREEN if not tr.is_empty() else (RED if int(u["man"]) < 0 or float(u["cond"]) < 30.0 else DARK))

func shop_trucks() -> void:
	ui.info("Мест: %d из %d" % [Haul.trucks().size(), Haul.most()], 16)
	for t: String in Haul.ORDER:
		var ty: Dictionary = Haul.TYPES[t]
		ui.section(String(ty["name"]))
		ui.info("%s • до %s" % [Lang.t(String(ty["text"])), tons(float(ty["cap"]))], 15)
		for how: String in ["new", "used"]:
			ui.row("Новый" if how == "new" else "Подержанный", "Ломается реже" if how == "new" else "Дёшево, но ремонт чаще", func() -> void: ui.act(Haul.buy(t, how), "Грузовик ваш"), m(Haul.price(t, how)))

func truck(id: int) -> void:
	var u := Haul.truck(id)
	if u.is_empty():
		ui.info("Этого грузовика больше нет.")
		return
	var ty: Dictionary = Haul.TYPES[u["t"]]
	ui.info(String(ty["name"]), 20)
	ui.info(Haul.why(u), 18, GOLD)
	var tr: Dictionary = u["trip"]
	if not tr.is_empty():
		var o: Dictionary = tr["o"]
		ui.info("%s, %s: %s → %s" % [goods(o["g"]), tons(float(o["t"])), Haul.place_name(o["a"]), Haul.place_name(o["b"])], 16)
		ui.gauge("Этап рейса", clampf((Haul.now() - float(tr["t0"])) / maxf(float(tr["dur"]), 0.1), 0.0, 1.0), 1.0, Color(1.0, 0.72, 0.3), "ещё %d мин" % maxi(roundi((Haul.t1(tr) - Haul.now()) / 2.0), 0))
	ui.body.add_child(Chart.new(world, id))
	ui.button("Где он: маршрут к грузовику", func() -> void: ui.go_to(world.cargo.where(u), Lang.t(String(ty["name"]))), DARK)
	ui.gauge("Состояние", float(u["cond"]), 100, Color(0.5, 0.9, 0.55) if float(u["cond"]) > 45.0 else WARN, "%d %%" % int(float(u["cond"])))
	ui.info("Пробег %s км • рейсов %d • заработал %s" % [Life.fmt(int(float(u["km"]))), int(u["runs"]), m(int(float(u["sum"])))], 16)
	if Haul.fix_cost(u) > 0:
		ui.row("Отремонтировать", "Двигатель, тормоза, шины", func() -> void: ui.act(Haul.fix(id), "Грузовик как новый"), m(Haul.fix_cost(u)))
	ui.section("Водитель")
	var p := Haul.person(int(u["man"]))
	if p.is_empty():
		ui.info("Без водителя грузовик ездит только с вами.", 16, WARN)
	else:
		ui.info("%s • мастерство %d из 5" % [Haul.man_name(p), int(p["skill"])], 17)
	for q: Dictionary in Haul.people():
		if Haul.truck_of(int(q["id"])).is_empty():
			ui.row("Посадить за руль: %s" % Haul.man_name(q), "Мастерство %d из 5" % int(q["skill"]), func() -> void: ui.act(Haul.seat(id, int(q["id"])), "Готово"))
	if p.is_empty():
		ui.row("Нанять водителя", "", func() -> void: ui.push("Водители", crew))
	ui.section("Постоянный маршрут")
	if Haul.routes().is_empty():
		ui.info("Договоров пока нет.", 15, GREY)
	for r: Dictionary in Haul.routes():
		var on_ := int(u["route"]) == int(r["id"])
		var ok := Haul.fits(u["t"], r["g"])
		ui.row("%s: %s → %s" % [goods(r["g"]), Haul.place_name(r["a"]), Haul.place_name(r["b"])], "Примерно %s в день" % m(int(Haul.route_day(u, r))) if ok else Lang.t("Этот груз сюда не поместится."), func() -> void:
			if ok:
				u["route"] = -1 if on_ else int(r["id"])
				ui.refresh(), "✔" if on_ else "", GREEN if on_ else DARK)
	ui.button("Продать за %s" % m(Haul.resale(u)), func() -> void:
		var e := Haul.sell(id)
		if e == "":
			ui.back()
		ui.act(e, "Грузовик продан"), RED)

# ------------------------------------------------------------------ drivers
func crew() -> void:
	ui.section("Ищут работу сегодня")
	if Haul.hands().is_empty():
		ui.info("Сегодня больше никого. Завтра придут другие.", 16)
	for h: Dictionary in Haul.hands():
		ui.row(Haul.man_name(h), "Мастерство %d из 5 • %s в день" % [int(h["skill"]), m(int(h["wage"]))], func() -> void: ui.act(Haul.hire(int(h["i"])), "Водитель принят"), "нанять", GREEN)
	ui.info("Опытный водитель едет быстрее и реже портит груз. Мастерство растёт с каждым рейсом.", 14, GREY)
	if not Haul.people().is_empty():
		ui.section("Ваши водители")
	for p: Dictionary in Haul.people():
		var u := Haul.truck_of(int(p["id"]))
		ui.row(Haul.man_name(p), "%s • мастерство %d • рейсов %d • %s в день" % [Lang.t(String(Haul.TYPES[u["t"]]["name"])) if not u.is_empty() else Lang.t("без машины"), int(p["skill"]), int(p["runs"]), m(int(p["wage"]))], func() -> void: ui.act(Haul.fire(int(p["id"])), "Водитель уволен"), "уволить", RED if u.is_empty() else DARK)

# ------------------------------------------------------------------ contracts
func contracts() -> void:
	ui.info("Договор — это работа каждый день: грузовики сами ездят между двумя местами. Чем больше тонн за день, тем ниже плата за последние.", 15)
	for r: Dictionary in Haul.routes():
		var n := Haul.on_route(int(r["id"])).size()
		ui.row("%s: %s → %s" % [goods(r["g"]), Haul.place_name(r["a"]), Haul.place_name(r["b"])], "Грузовиков: %d • вчера %d т • заработано %s" % [n, int(r["last"]), m(int(float(r["sum"])))], func() -> void: ui.push("Маршрут", contract.bind(int(r["id"]))), "", GREEN if n > 0 else DARK)
	if Haul.routes().size() < Haul.MOST_ROUTES:
		ui.row("Новый договор", "Выберите груз и место", func() -> void: ui.push("Новый договор", new_goods), "", Color(0.15, 0.4, 0.3))

func contract(id: int) -> void:
	var r := Haul.route(id)
	if r.is_empty():
		ui.info("Этого договора больше нет.")
		return
	ui.body.add_child(Chart.new(world, 0, [r["a"], r["b"]]))
	ui.info("%s: %s → %s, %.1f км" % [goods(r["g"]), Haul.place_name(r["a"]), Haul.place_name(r["b"]), Haul.km(r["a"], r["b"])], 18)
	if String(r["back"]) != "":
		ui.info("Обратно: %s" % goods(r["back"]), 16, GOLD)
	ui.gauge("Сегодня перевезено", minf(float(r["t"]), Haul.NEED_DAY), Haul.NEED_DAY, Color(1.0, 0.72, 0.3), "%d / %d т" % [int(float(r["t"])), int(Haul.NEED_DAY)])
	ui.section("Грузовики")
	for u: Dictionary in Haul.trucks():
		if not Haul.fits(u["t"], r["g"]):
			continue
		var on_ := int(u["route"]) == id
		ui.row(String(Haul.TYPES[u["t"]]["name"]), "%s • примерно %s в день" % [Lang.t(Haul.why(u)), m(int(Haul.route_day(u, r)))], func() -> void:
			u["route"] = -1 if on_ else id
			ui.refresh(), "✔" if on_ else "", GREEN if on_ else DARK)
	ui.button("Расторгнуть договор", func() -> void:
		Haul.drop_route(id)
		ui.back()
		ui.act("", "Договор расторгнут"), RED)

func new_goods() -> void:
	ui.info("Что возить?", 17)
	for g: String in Haul.GOODS:
		var froms := range(Haul.PLACES.size()).filter(func(i: int) -> bool: return Haul.makes(str(i)).has(g))
		var has := Haul.trucks().any(func(u: Dictionary) -> bool: return Haul.fits(u["t"], g))
		for a: int in froms:
			ui.row(goods(g), Haul.place_name(str(a)) + ("" if has else " • " + _needs({"g": g})), func() -> void: ui.push("Куда", new_where.bind(g, str(a))), "", GREEN if has else DARK)

func new_where(g: String, a: String) -> void:
	ui.info("%s: %s" % [goods(g), Haul.place_name(a)], 18)
	for i in Haul.PLACES.size():
		var b := str(i)
		if b == a or Haul.way(a, b).is_empty() or not Haul.wants(b).has(g):
			continue
		var back := ""
		for q: String in Haul.makes(b):
			if String(Haul.GOODS[q][3]) == String(Haul.GOODS[g][3]) and Haul.wants(a).has(q):
				back = q
		ui.row(Haul.place_name(b), "%.1f км%s" % [Haul.km(a, b), " • " + Lang.t("обратно: %s") % goods(back) if back != "" else ""], func() -> void:
			var e := Haul.add_route(a, b, g, back)
			if e == "":
				ui.back()
				ui.back()
			ui.act(e, "Договор подписан. Поставьте на него грузовики."), m(int(Haul.pay_for(g, 8.0, a, b) * 0.84)), GREEN)
	ui.info("Справа — плата за рейс на 8 тонн.", 14, GREY)

# ------------------------------------------------------------------ own trade
func trade() -> void:
	ui.info("Покупайте товар там, где его делают, и везите туда, где он нужен. Цены меняются каждые три дня.", 15)
	ui.gauge("Склад", minf(Haul.stored(), Haul.room()), maxf(Haul.room(), 1.0), Color(1.0, 0.72, 0.3), "%d / %d т" % [int(Haul.stored()), int(Haul.room())])
	if Haul.room() <= 0.0:
		ui.info("Склада нет: он появится вместе с логистическим центром. Возить товар сразу покупателю можно и без него.", 15, GREY)
	ui.section("Выгодно сегодня")
	for q: Array in Haul.ideas(5):
		ui.row(goods(q[0]), "%s → %s" % [Haul.place_name(q[1]), Haul.place_name(q[2])], func() -> void: ui.push("Сделка", deal.bind(q[0], q[1], q[2])), "+%s/т" % m(int(float(q[3]))), GREEN)
	var st: Dictionary = Haul.st()["stock"]
	if not st.is_empty():
		ui.section("На вашем складе")
	for g: String in st:
		var t := float(st[g]["t"])
		ui.row("%s, %s" % [goods(g), tons(t)], "Куплено по %s за тонну" % m(int(float(st[g]["paid"]) / maxf(t, 0.1))), func() -> void: ui.push("Продать", sell_from.bind(g)))
	ui.section("Все товары")
	for g2: String in Haul.GOODS:
		if g2 != "mail":
			ui.row(goods(g2), "Цена за тонну около %s" % m(int(Haul.GOODS[g2][1])), func() -> void: ui.push(goods(g2), market.bind(g2)))
	if not Haul.moving().is_empty():
		ui.section("Ваш товар в пути")
	for o: Dictionary in Haul.moving():
		ui.info("%s, %s: %s → %s" % [goods(o["g"]), tons(float(o["t"])), Haul.place_name(o["a"]), Lang.t("свой склад") if String(o["to"]) == "store" else Haul.place_name(o["b"])], 15)

func market(g: String) -> void:
	ui.section("Где купить")
	for i in Haul.PLACES.size():
		if Haul.makes(str(i)).has(g):
			ui.row(Haul.place_name(str(i)), "Здесь это делают", func() -> void: ui.push("Куда везти", market_to.bind(g, str(i))), m(int(Haul.ton_price(g, str(i)))), GREEN)
	ui.section("Где нужно")
	for i2 in Haul.PLACES.size():
		if Haul.wants(str(i2)).has(g):
			ui.info("%s: %s" % [Haul.place_name(str(i2)), m(int(Haul.ton_price(g, str(i2))))], 16)

func market_to(g: String, a: String) -> void:
	var p := Haul.ton_price(g, a)
	if Haul.room() > 0.0:
		ui.row("На свой склад", "Продать потом, когда цена выше", func() -> void: ui.push("Сделка", deal.bind(g, a, "store")), "", Color(0.45, 0.28, 0.1))
	for i in Haul.PLACES.size():
		var b := str(i)
		if b != a and not Haul.way(a, b).is_empty():
			var d := int(Haul.ton_price(g, b, 8.0) - p)
			ui.row(Haul.place_name(b), "%.1f км" % Haul.km(a, b), func() -> void: ui.push("Сделка", deal.bind(g, a, b)), ("+%s/т" if d >= 0 else "%s/т") % m(d), GREEN if d > 0 else DARK)

var _t := 8.0
func deal(g: String, a: String, b: String) -> void:
	var here := Haul.place_name(b) if b != "store" else Lang.t("свой склад")
	ui.info("%s: %s → %s" % [goods(g), Haul.place_name(a), here], 18)
	var l := Haul.loads(g)
	if l.is_empty():
		ui.info("Для этого груза нет подходящего грузовика.", 17, WARN)
		return
	var cap := float(Haul.TYPES[l.back()]["cap"])
	for n: float in [1.0, 2.0, 3.0, 5.0]:
		var t := cap * n
		var cost := int(Haul.ton_price(g, a) * t)
		var win := 0
		if b != "store":
			win = int(Haul.ton_price(g, b, t) * t) - cost
		ui.row("%s за %s" % [tons(t), m(cost)], "Рейсов: %d%s" % [int(n), " • " + Lang.t("прибыль около %s") % m(win) if b != "store" else ""], func() -> void: ui.act(Haul.trade(g, t, a, b), "Куплено. Свободные грузовики уже едут."), "", GREEN if win > 0 or b == "store" else DARK)
	ui.info("Топливо платите отдельно. Много товара сразу — цена у покупателя падает.", 14, GREY)

func sell_from(g: String) -> void:
	var s: Dictionary = (Haul.st()["stock"] as Dictionary).get(g, {})
	if s.is_empty():
		ui.info("Этого товара на складе больше нет.")
		return
	var t := float(s["t"])
	var paid := float(s["paid"]) / maxf(t, 0.1)
	ui.info("%s, %s" % [goods(g), tons(t)], 20)
	var l := range(Haul.PLACES.size())
	l.sort_custom(func(x: int, y: int) -> bool: return Haul.ton_price(g, str(x)) > Haul.ton_price(g, str(y)))
	for i: int in l.slice(0, 8):
		var b := str(i)
		if Haul.way(Haul.home(), b).is_empty():
			continue
		var p := Haul.ton_price(g, b, t)
		ui.row(Haul.place_name(b), "Прибыль около %s" % m(int((p - paid) * t)), func() -> void:
			var e := Haul.trade(g, t, "store", b)
			if e == "":
				ui.back()
			ui.act(e, "Товар едет к покупателю"), m(int(p)) + "/т", GREEN if p > paid else DARK)

# ------------------------------------------------------------------ planes
func air() -> void:
	ui.info("Самолёты летают по расписанию между Сан-Мирадо и островами. Их видно на грузовой стоянке аэропорта и в небе.", 15)
	for p: Dictionary in Haul.planes():
		var d := Haul.plane_day(p)
		var g := Haul.plane_guess(p)
		ui.section(String(Air.TYPES[p["t"]]["name"]))
		ui.info("%s ↔ %s • рейсов в день: %d • %d т • заполнен на %d %%" % [Lang.t(String(Air.PORT_NAME[""])), Lang.t(String(Air.PORT_NAME[p["isle"]])), (p["legs"] as Array).size(), int(float(d["tons"])), int(float(d["load"]) * 100.0)], 16)
		ui.info("Прогноз %s в день • заработал %s" % [m(g), m(int(float(p["sum"])))], 17, UIStyle.MONEY if g >= 0 else Color(1.0, 0.55, 0.45))
		var next := _next(p)
		if next != "":
			ui.info(next, 15, GREY)
		ui.gauge("Состояние", float(p["cond"]), 100, Color(0.5, 0.9, 0.55) if float(p["cond"]) > 45.0 else WARN, "%d %%" % int(float(p["cond"])))
		if Haul.plane_fix_cost(p) > 100:
			ui.row("Обслужить", "Двигатели и планер", func() -> void: ui.act(Haul.fix_plane(int(p["id"])), "Самолёт готов"), m(Haul.plane_fix_cost(p)))
		ui.button("Продать за %s" % m(Haul.plane_resale(p)), func() -> void: ui.act(Haul.sell_plane(int(p["id"])), "Самолёт продан"), RED)
	if Haul.planes().size() < Haul.MOST_PLANES:
		ui.section("Купить")
		for t: String in Haul.PLANES:
			ui.row(String(Air.TYPES[t]["name"]), String(Air.TYPES[t]["text"]), func() -> void: ui.push(String(Air.TYPES[t]["name"]), buy_air.bind(t)), "от " + m(Haul.plane_price(t, "used")))

func _next(p: Dictionary) -> String:
	var best := 99.0
	var out := ""
	for l: Dictionary in p["legs"]:
		var d := fposmod(float(l["dep"]) - Game.time_hours, 24.0)
		if d < best:
			best = d
			out = Lang.t("Следующий вылет: %s, %02d:%02d") % [Lang.t(String(Air.PORT_NAME[l["from"]])), int(float(l["dep"])), int(fposmod(float(l["dep"]), 1.0) * 60.0)]
	return out

func buy_air(t: String) -> void:
	ui.info(String(Air.TYPES[t]["text"]), 16)
	for i: String in Haul.AIR_NEED:
		ui.section(String(Air.PORT_NAME[i]))
		for how: String in ["used", "new"]:
			var fake := {"t": t, "how": how, "isle": i, "cond": 100.0, "legs": range(Air.turns("", i))}
			ui.row("С хранения" if how == "used" else "Новый", "%.0f км • примерно %s в день" % [Air.km("", i), m(Haul.plane_guess(fake))], func() -> void:
				var e := Haul.buy_plane(t, how, i)
				if e == "":
					ui.back()
				ui.act(e, "Самолёт вышел на линию"), m(Haul.plane_price(t, how)))

func look() -> void:
	var c := Haul.co()
	for q: Array in [["body", "Кузов"], ["line", "Полоса и надпись"]]:
		_palette(q[1], String(c[q[0]]), func(v: String) -> void: Haul.set_look(q[0], v))
	ui.section("Название")
	var nm := [String(c["name"])]
	_field(nm[0], 20, func(t2: String) -> void: nm[0] = t2)
	ui.button("Сохранить название", func() -> void:
		var t3 := String(nm[0]).strip_edges()
		if t3.length() < 2:
			ui.act("Слишком короткое название.", "")
			return
		Haul.set_look("name", t3)
		ui.act("", "Название изменено"), DARK)
