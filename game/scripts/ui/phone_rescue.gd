class_name PhoneRescue
extends PhoneSky
## «Спасательная служба» in the app «Империя»: calls and who goes there, vehicles and crews, the map, the books;
## and «Спецтехника»: machines built to order and what each of them can do.

static var _it: PhoneRescue

static func at(u: PhoneUI, w: GameWorld) -> PhoneRescue:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneRescue.new()
	_it.ui = u
	_it.world = w
	return _it

## the city from above: calls (red, green when somebody works there), crews on their way
class Chart extends Control:
	const AREA := Rect2(-3100, -2500, 6200, 5000)
	var world: GameWorld
	var only := -1
	var _t := 0.0
	func _init(w: GameWorld, id := -1) -> void:
		world = w
		only = id
		custom_minimum_size = Vector2(0, 270)
		clip_contents = true
	func _process(d: float) -> void:
		_t += d
		if fmod(_t, 0.3) < d:
			queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.2, 0.3))
		var k := maxf(minf(size.x / AREA.size.x, size.y / AREA.size.y), 0.001)
		var o := (size - AREA.size * k) * 0.5 - AREA.position * k
		var tex: Texture2D = world.hud.minimap.tex if world.hud.minimap != null else null
		if tex != null:
			var mpp := MapRenderer.M_PER_PX
			draw_texture_rect_region(tex, Rect2(AREA.position * k + o, AREA.size * k), Rect2((AREA.position + Vector2.ONE * WorldGen.HALF) / mpp, AREA.size / mpp), Color(0.62, 0.62, 0.66))
		for id: String in Rescue.stations():
			var q: Vector3 = Land.frame(id).origin
			draw_rect(Rect2(Vector2(q.x, q.z) * k + o - Vector2(5, 5), Vector2(10, 10)), Color(1.0, 0.55, 0.2))
		for c: Dictionary in Rescue.calls():
			if only >= 0 and int(c["id"]) != only:
				continue
			var p := Vector2(c["x"], c["z"]) * k + o
			var busy := Rescue.sent(c).any(func(u: Dictionary) -> bool: return String(u["job"]["ph"]) == "work")
			var col := Color(0.4, 1.0, 0.55) if busy else Color(1.0, 0.35, 0.25)
			draw_circle(p, 5.0 + 3.0 * absf(sin(_t * 4.0)), Color(col, 0.35))
			draw_circle(p, 4.5, col)
		for u2: Dictionary in Rescue.units():
			if (u2["job"] as Dictionary).is_empty() or only >= 0 and int(u2["job"]["c"]) != only:
				continue
			var w2 := Rescue.where(u2)
			draw_circle(Vector2(w2.x, w2.z) * k + o, 4.5, Color(0.05, 0.05, 0.08))
			draw_circle(Vector2(w2.x, w2.z) * k + o, 3.4, Color(0.45, 0.75, 1.0))
		var me := world.map_pos()
		draw_circle(Vector2(me.x, me.z) * k + o, 4.0, Color(1.0, 0.95, 0.3))

static func kind_name(k: String) -> String:
	return Lang.t(String(Rescue.KINDS[k]["name"]))

static func type_name(t: String) -> String:
	return Lang.t(String(Rescue.TYPES[t]["name"]))

# ------------------------------------------------------------------ the first page
func home() -> void:
	if not Rescue.founded():
		_found()
		return
	Rescue.advance()
	var c := Rescue.co()
	var est := Rescue.estimate()
	ui.info("«%s»" % c["name"], 20, Color(0.92, 0.95, 1.0))
	ui.info("Прогноз %s в день" % m(est), 20, UIStyle.MONEY if est >= 0 else Color(1.0, 0.55, 0.45))
	ui.gauge("Доверие города", float(c["rep"]), 100, GOLD, "%d" % int(float(c["rep"])))
	ui.body.add_child(Chart.new(world))
	ui.section("Вызовы")
	if Rescue.calls().is_empty():
		ui.info("Сейчас в городе спокойно." if not Rescue.units().is_empty() else "Купите машину и наберите экипаж: тогда диспетчер начнёт передавать вызовы.")
	for q: Dictionary in Rescue.calls():
		_call_row(q)
	ui.section("Служба")
	var ok := Rescue.units().filter(func(u: Dictionary) -> bool: return Rescue.ready(u)).size()
	ui.row("Машины и экипажи", "Машин: %d из %d • готовы: %d" % [Rescue.units().size(), Rescue.most(), ok], func() -> void: ui.push("Машины и экипажи", fleet), "", Color(0.45, 0.12, 0.12))
	ui.row("Купить машину", "Пожарные, спасательные, скорые, эвакуаторы, вертолёт", func() -> void: ui.push("Купить машину", shop), "", Color(0.15, 0.4, 0.3))
	if Rescue.stations().is_empty():
		ui.info("Постройте спасательную станцию на своём участке: там больше машин, вертолётная площадка, учения и ремонт.", 15, GREY)
	for id: String in Rescue.stations():
		ui.row(String(Firm.rec(id)["name"]), "Спасательная станция", func() -> void: PhoneFirms.push_site(ui, world, id))
	ui.section("Управление")
	ui.row("Диспетчер сам отправляет машины", "На каждый вызов едут ближайшие свободные экипажи", func() -> void:
		c["auto"] = not bool(c["auto"])
		ui.refresh(), "ДА" if bool(c["auto"]) else "нет", GREEN if bool(c["auto"]) else DARK)
	ui.row("Ремонтировать сами", "Ремонт, когда состояние ниже 60 %", func() -> void:
		c["fixer"] = not bool(c["fixer"])
		ui.refresh(), "ДА" if bool(c["fixer"]) else "нет", GREEN if bool(c["fixer"]) else DARK)
	ui.row("Цвета и название", "", func() -> void: ui.push("Цвета и название", look))
	ui.info("Город платит за готовые экипажи %s в день и отдельно за каждый вызов: чем быстрее приехали, тем больше." % m(int(Rescue.ready_pay())), 15, GREY)
	if Rescue.calm() > 0.0:
		ui.info("В безопасном городе больше гостей: ваши предприятия принимают на %d %% больше людей." % roundi(Rescue.calm() * 100.0), 15, GREEN.lightened(0.4))
	ui.info("Вызовов: %s • спасено людей: %s • прибыль за всё время: %s" % [Life.fmt(int(c["runs"])), Life.fmt(int(c["saved"])), m(int(c["total"]))], 16)
	if not (Rescue.st()["done"] as Array).is_empty():
		ui.section("Последние вызовы")
	for d: Dictionary in (Rescue.st()["done"] as Array).slice(0, 6):
		ui.info("%s, %s • приехали за %d мин • %s" % [kind_name(d["k"]), Rescue.where_text(d), int(d["min"]), m(int(d["pay"]))], 15, Color(0.7, 0.95, 0.7) if float(d["g"]) >= 1.0 else Color(1.0, 0.75, 0.6))
	if not (c["log"] as Array).is_empty():
		ui.section("Итоги дня")
	for d2: Dictionary in c["log"]:
		ui.info("День %d: вызовов %d. Город заплатил %s за вызовы + %s за готовность − топливо %s − зарплаты %s − ремонт %s − налог %s, итог %s" % [int(d2["d"]), int(d2["runs"]), m(int(d2["rev"])), m(int(d2["ready"])), m(int(d2["fuel"])), m(int(d2["wage"])), m(int(d2["fix"])), m(int(d2["tax"])), m(int(d2["profit"]))], 15,
			Color(0.7, 0.95, 0.7) if int(d2["profit"]) >= 0 else Color(1.0, 0.6, 0.55))

func _call_row(q: Dictionary) -> void:
	var miss := Rescue.missing(q)
	var id := int(q["id"])
	ui.row("%s, %s" % [kind_name(q["k"]), Rescue.where_text(q)], "Нужны: %s" % _need(miss) if not miss.is_empty() else "Экипажи в пути или на месте", func() -> void: ui.push("Вызов", call_page.bind(id)), "%d %%" % int((1.0 - float(q["left"])) * 100.0) if float(q["left"]) < 0.995 else "", RED if not miss.is_empty() else GREEN)

func _need(n: Dictionary) -> String:
	var out := []
	for t: String in n:
		out.append(type_name(t) + (" ×%d" % int(n[t]) if int(n[t]) > 1 else ""))
	return ", ".join(out)

var _nm := ""
func _found() -> void:
	ui.info("Пожары, аварии, люди на крышах: своя служба выезжает на настоящие вызовы в городе. Экипажи едут по улицам, тушат, режут металл, спасают. Можно сесть за руль и сделать всё самому.", 17)
	ui.info("Город платит за каждый вызов и за готовые экипажи.", 16, GREY)
	if _nm == "":
		_nm = Lang.t(String(Rescue.NAMES[randi() % Rescue.NAMES.size()]))
	_field(_nm, 20, func(t: String) -> void: _nm = t)
	ui.button("Другое название", func() -> void:
		_nm = Lang.t(String(Rescue.NAMES[randi() % Rescue.NAMES.size()]))
		ui.refresh(), DARK)
	ui.button("Открыть службу: %s" % m(Rescue.START), func() -> void: ui.act(Rescue.found(_nm), "Служба открыта"), GREEN)

func call_page(id: int) -> void:
	Rescue.advance()
	var c := Rescue.call_of(id)
	if c.is_empty():
		ui.info("Этот вызов уже закрыт.")
		return
	var k: Dictionary = Rescue.KINDS[c["k"]]
	ui.info(kind_name(c["k"]), 22, Color(1.0, 0.75, 0.6))
	ui.info("%s • %s" % [Rescue.where_text(c), Lang.t(String(k["text"]))], 17)
	ui.info("Оплата до %s" % m(int(Rescue.reward(c) * 1.3)), 18, UIStyle.MONEY)
	ui.body.add_child(Chart.new(world, id))
	if float(c["left"]) < 0.995:
		ui.gauge("Сделано", (1.0 - float(c["left"])) * 100.0, 100, GOLD, "%d %%" % int((1.0 - float(c["left"])) * 100.0))
	var miss := Rescue.missing(c)
	for u: Dictionary in Rescue.sent(c):
		var uid := int(u["id"])
		ui.row(type_name(u["t"]), "%s • %s" % [Lang.t(Rescue.why(u)), u["head"]], func() -> void:
			Rescue.recall(uid)
			ui.refresh(), "отозвать", RED)
	if not miss.is_empty():
		ui.info("Не хватает: %s" % _need(miss), 16, WARN)
		ui.button("Отправить ближайших", func() -> void:
			ui.act("" if Rescue.dispatch(c) > 0 else "Свободных экипажей для этого вызова нет.", "Экипажи выехали"), GREEN)
	ui.section("Свободные экипажи")
	for u2: Dictionary in Rescue.units():
		if not Rescue.ready(u2) or not (Rescue.needs(c) as Dictionary).keys().any(func(n: String) -> bool: return Rescue.does(u2["t"], n)):
			continue
		var uid2 := int(u2["id"])
		ui.row(type_name(u2["t"]), "%s • в пути %d с • мастерство %d" % [u2["head"], int(Rescue.seconds(u2, Rescue.call_pos(c))), int(float(u2["skill"]))], func() -> void: ui.act(Rescue.send(uid2, id), "Экипаж выехал"), "отправить", GREEN)
	ui.button("Поехать самому", func() -> void: ui.go_to(Rescue.call_pos(c), String(k["name"])), DARK)
	ui.info(String(k["act"]), 15, GREY)

# ------------------------------------------------------------------ vehicles and crews
func shop() -> void:
	ui.info("Мест для машин: %d из %d" % [Rescue.units().size(), Rescue.most()], 17)
	for t: String in Rescue.TORDER:
		var ty: Dictionary = Rescue.TYPES[t]
		ui.section(String(ty["name"]))
		ui.info(String(ty["text"]), 15, GREY)
		ui.info("Экипаж: %d чел. • зарплата каждому %s в день • город платит за готовность %s в день" % [int(ty["crew"]), m(int(ty["wage"])), m(int(ty["ready"]))], 15)
		for how: String in ["new", "used"]:
			ui.row("Новая" if how == "new" else "С пробегом", "" if how == "new" else "Изнашивается в полтора раза быстрее", func() -> void: ui.act(Rescue.buy(t, how), "Машина ваша. Наберите экипаж"), m(Rescue.price(t, how)), GREEN if Game.funds() >= Rescue.price(t, how) else DARK)

func fleet() -> void:
	if Rescue.units().is_empty():
		ui.info("Машин пока нет.")
		ui.button("Купить машину", func() -> void: ui.push("Купить машину", shop), GREEN)
	for u: Dictionary in Rescue.units():
		var id := int(u["id"])
		ui.row(type_name(u["t"]), "%s • экипаж %d из %d • состояние %d %%" % [Lang.t(Rescue.why(u)), int(u["men"]), int(Rescue.TYPES[u["t"]]["crew"]), int(float(u["cond"]))], func() -> void: ui.push(String(Rescue.TYPES[u["t"]]["name"]), one.bind(id)), "", GREEN if Rescue.ready(u) else DARK)

func one(id: int) -> void:
	var u := Rescue.unit(id)
	if u.is_empty():
		ui.info("Этой машины больше нет.")
		return
	var ty: Dictionary = Rescue.TYPES[u["t"]]
	ui.info(Rescue.why(u), 20, Color(0.7, 0.95, 0.7) if Rescue.ready(u) else WARN)
	ui.info(String(ty["text"]), 15, GREY)
	ui.gauge("Состояние", float(u["cond"]), 100, GREEN, "%d %%" % int(float(u["cond"])))
	ui.gauge("Мастерство экипажа", float(u["skill"]), 100, GOLD, "%d" % int(float(u["skill"])))
	ui.info("Экипаж: %d из %d%s" % [int(u["men"]), int(ty["crew"]), " • " + Lang.t("старший") + ": " + String(u["head"]) if String(u["head"]) != "" else ""], 17)
	if int(u["men"]) < int(ty["crew"]):
		ui.button("Набрать весь экипаж: %s" % m(Rescue.hire_cost(u) * (int(ty["crew"]) - int(u["men"]))), func() -> void: ui.act(Rescue.hire_all(id), "Экипаж в сборе"), GREEN)
	else:
		ui.button("Учения: %s" % m(Rescue.train_cost(u)), func() -> void: ui.act(Rescue.train(id), "Экипаж стал опытнее"), GREEN)
	if Rescue.fix_cost(u) > 0:
		ui.button("Починить: %s" % m(Rescue.fix_cost(u)), func() -> void: ui.act(Rescue.fix(id), "Машина исправна"), DARK)
	ui.info("Вызовов: %d • спасено людей: %d • принесла %s" % [int(u["runs"]), int(u["saved"]), m(int(float(u["sum"])))], 16)
	if int(u["men"]) > 0:
		ui.button("Уволить одного", func() -> void: ui.act(Rescue.dismiss(id), "Человек уволен"), DARK)
	ui.button("Продать за %s" % m(Rescue.resale(u)), func() -> void:
		var e := Rescue.sell(id)
		if e == "":
			ui.back()
		ui.act(e, "Машина продана"), RED)

func look() -> void:
	var c := Rescue.co()
	for q: Array in [["body", "Кузов"], ["line", "Полоса и надпись"]]:
		_palette(q[1], String(c[q[0]]), func(v: String) -> void: Rescue.set_look(q[0], v))
	ui.section("Название")
	var nm := [String(c["name"])]
	_field(nm[0], 20, func(t2: String) -> void: nm[0] = t2)
	ui.button("Сохранить название", func() -> void:
		var t3 := String(nm[0]).strip_edges()
		if t3.length() < 2:
			ui.act("Слишком короткое название.", "")
			return
		Rescue.set_look("name", t3)
		ui.act("", "Название изменено"), DARK)

# ------------------------------------------------------------------ special vehicles
func special() -> void:
	ui.info("Машины строят на заказ: цвет, комплектация, и у каждой своя работа. Готовую пригонят к вам.", 16)
	ui.gauge("Коллекция", Special.had().size(), Special.LIST.size(), GOLD, "%d / %d" % [Special.had().size(), Special.LIST.size()])
	if not bool(Special.st()["prize"]):
		ui.info("За всю коллекцию: %s" % m(Special.PRIZE), 15, GREY)
	for g: String in Special.GROUPS:
		ui.section(String(Special.GROUPS[g]))
		for md: String in Special.LIST:
			if String(Special.LIST[md][1]) != g:
				continue
			var nm := String(VehicleCatalog.spec(md)["name"])
			ui.row(nm, "%s%s" % [Lang.t(String(Special.LIST[md][2])), " • " + Lang.t("в гараже: %d") % Special.mine(md) if Special.mine(md) > 0 else ""], func() -> void: ui.push(nm, machine.bind(md)), m(Special.price(md)), GREEN if md in Special.had() else DARK)

var _c1 := {}
var _c2 := {}
var _kit := {}
func machine(md: String) -> void:
	var sp := VehicleCatalog.spec(md)
	if not _c1.has(md):
		_c1[md] = String(sp.get("paint", "f4f5f2"))
		_c2[md] = "f4f5f2"
		_kit[md] = 0
	ui.info(String(Special.LIST[md][2]), 17)
	ui.info("Мощность %d л.с. • до %d км/ч • масса %.1f т" % [int(float(sp["power"]) * 0.006), int(float(sp["top"])), float(sp["mass"]) / 1000.0], 15, GREY)
	_palette("Цвет кузова", _c1[md], func(v: String) -> void: _c1[md] = v)
	_palette("Второй цвет", _c2[md], func(v: String) -> void: _c2[md] = v)
	ui.section("Комплектация")
	for k in Special.KITS.size():
		ui.row(String(Special.KITS[k]), _kit_text(md, k), func() -> void:
			_kit[md] = k
			ui.refresh(), m(Special.price(md, k)), GREEN if int(_kit[md]) == k else DARK)
	ui.button("Заказать: %s" % m(Special.price(md, _kit[md])), func() -> void: ui.act(Special.order(world, md, Color(String(_c1[md])), Color(String(_c2[md])), _kit[md]), "Машину пригнали: место отмечено на карте"), GREEN)
	ui.info("Выполнено заказов: %d" % Special.done(md), 15, GREY)

func _kit_text(md: String, k: int) -> String:
	if k == 0:
		return "Заводская"
	match String(VehicleCatalog.spec(md).get("func", "")):
		"water": return "Двигатель сильнее, бак %d л, напор +%d %%" % [int(5000 * (1.0 + 0.4 * k)), 25 * k]
		"sweep", "dump", "mix", "crane", "load", "dig": return "Двигатель сильнее, за заказы платят на %d %% больше" % (12 * k)
	return "Сильнее двигатель и тормоза"
