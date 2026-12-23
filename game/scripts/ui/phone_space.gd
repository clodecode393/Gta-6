class_name PhoneSpace
extends PhoneSky
## «Космос» in the app «Империя»: the cosmodrome, the rocket constructor, satellites, orders, research, starts.

static var _it: PhoneSpace
var _d := {}                         # the drawing that is being changed
var _p := -1                         # rocket and load chosen for the hall
var _w := ""

static func at(u: PhoneUI, w: GameWorld) -> PhoneSpace:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneSpace.new()
	_it.ui = u
	_it.world = w
	return _it

## the rocket from the side
class Draft extends Control:
	var p: Dictionary
	func _init(d: Dictionary) -> void:
		p = d
		custom_minimum_size = Vector2(0, 170)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.16))
		for i in 26:
			draw_circle(Vector2(fposmod(i * 97.3, size.x), fposmod(i * 53.7, size.y)), 1.0, Color(1, 1, 1, 0.5))
		var s: Array = Cosmos.SIZES[int(p["size"])]
		var k := 150.0 / Cosmos.height({"size": 2, "st": 3})
		var r := float(s[1]) * 0.5 * k
		var c1 := Color(String(p["c1"]))
		var c2 := Color(String(p["c2"]))
		var x := size.x * 0.5
		var y := size.y - 12.0
		var h1 := float(s[2]) * 1.35 * k
		for b in int(p["bo"]) / 2:
			for sd: float in [-1.0, 1.0]:
				draw_rect(Rect2(x + sd * (r * (1.6 + b * 1.05)) - r * 0.5, y - h1 * 0.75, r, h1 * 0.75), c1.darkened(0.15))
		draw_colored_polygon(PackedVector2Array([Vector2(x - r * 1.9, y), Vector2(x - r, y - r * 2.0), Vector2(x + r, y - r * 2.0), Vector2(x + r * 1.9, y)]), c2)
		draw_rect(Rect2(x - r, y - h1, r * 2, h1), c1)
		draw_rect(Rect2(x - r, y - h1 * 0.2, r * 2, h1 * 0.1), c2)
		y -= h1
		for i in int(p["st"]) - 1:
			var h2 := float(s[2]) * 0.62 * k
			var r2 := r * (1.0 - 0.1 * (i + 1))
			draw_rect(Rect2(x - r2, y - h2, r2 * 2, h2), c1.lerp(Color.WHITE, 0.25))
			draw_rect(Rect2(x - r2, y - h2 * 0.9, r2 * 2, h2 * 0.1), c2)
			y -= h2
		draw_rect(Rect2(x - r * 1.12, y - r * 2, r * 2.24, r * 2), Color(0.93, 0.94, 0.95))
		draw_colored_polygon(PackedVector2Array([Vector2(x - r * 1.12, y - r * 2), Vector2(x, y - r * 5), Vector2(x + r * 1.12, y - r * 2)]), Color(0.93, 0.94, 0.95))
		draw_string(UIStyle.title_font, Vector2(10, 26), String(p["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)

func _entry(t: String, hint: String, n: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = t
	e.placeholder_text = hint
	e.max_length = n
	ui.body.add_child(e)
	return e

func _hours(h: float) -> String:
	return Lang.t("%d ч %02d мин") % [int(h), int(fposmod(h, 1.0) * 60.0)]

func home() -> void:
	if not Cosmos.has():
		ui.info(m(Cosmos.PRICE), 32, UIStyle.MONEY)
		ui.info("Космодром на острове Орион: стартовый стол, сборочный цех и центр управления. Стройте свои ракеты, запускайте спутники и грузы клиентов, доберитесь до Луны.", 16)
		var e := _entry("", "Название компании", 20)
		ui.button("Купить космодром", func() -> void: ui.act(Cosmos.found(e.text), "Космодром ваш!"), GREEN)
	else:
		var c := Cosmos.co()
		ui.info("%s • пусков: %d • удачных: %d" % [c["name"], int(c["runs"]), int(c["ok"])], 17)
		var net := int(Cosmos.income()) - Cosmos.upkeep()
		ui.row("Доход в день", "Спутники %s − содержание %s" % [m(int(Cosmos.income())), m(Cosmos.upkeep())], Callable(), m(net), GREEN if net >= 0 else RED)
		var b := Cosmos.on_pad()
		if not b.is_empty():
			var p := Cosmos.plan(int(b["p"]))
			ui.info("На старте: %s, груз: %s" % [p["name"], Lang.t(String(Cosmos.load_of(b["what"]).get("name", "")))], 18, GOLD)
			ui.gauge("Надёжность", Cosmos.safe(p) * 100.0, 100.0, GREEN, "%d %%" % int(Cosmos.safe(p) * 100.0))
			ui.button("СТАРТ", _go, RED)
		for q: Dictionary in Cosmos.st()["built"]:
			if String(q["at"]) == "pad":
				continue
			var id := int(q["id"])
			var ready := float(q["left"]) <= 0.0
			ui.row(String(Cosmos.plan(int(q["p"])).get("name", "")), "%s • %s" % [Lang.t(String(Cosmos.load_of(q["what"]).get("name", ""))), Lang.t("собрана, можно вывозить") if ready else Lang.t("ещё %s") % _hours(float(q["left"]))],
				func() -> void: ui.push("Ракета", _one.bind(id)), "", GREEN if ready else DARK)
		ui.row("Собрать ракету", "Чертёж и груз • свободных мест в цехе: %d" % maxi(Cosmos.lv("hall") - (Cosmos.st()["built"] as Array).filter(func(x: Dictionary) -> bool: return String(x["at"]) != "pad").size(), 0), func() -> void: ui.push("Сборка", assemble), "", Color(0.15, 0.35, 0.6))
		ui.row("Чертежи ракет", "Чертежей: %d" % (Cosmos.st()["plans"] as Array).size(), func() -> void: ui.push("Чертежи", plans))
		ui.row("Спутники", "На орбите: %d" % Cosmos.sats().size(), func() -> void: ui.push("Спутники", sats))
		ui.row("Заказы клиентов", "Ждут: %d" % (Cosmos.st()["orders"] as Array).size(), func() -> void: ui.push("Заказы", orders))
		ui.row("Космодром", "Стартовый стол, цех, центр, заводы", func() -> void: ui.push("Космодром", mods))
		ui.row("Исследования", "Изучено: %d из %d" % [(Cosmos.st()["tech"] as Array).size(), Cosmos.TORDER.size()], func() -> void: ui.push("Исследования", techs))
		if not (Cosmos.st()["log"] as Array).is_empty():
			ui.section("Последние пуски")
			for l: Dictionary in (Cosmos.st()["log"] as Array).slice(0, 5):
				ui.info("День %d: %s, %s — %s" % [int(l["d"]), l["n"], Lang.t(String(l["g"])), Lang.t("удача") if l["ok"] else Lang.t("авария")], 15, Color(0.7, 0.95, 0.7) if l["ok"] else Color(1.0, 0.6, 0.55))
	ui.section("Дорога")
	ui.button("Катер на остров Орион — $180", func() -> void:
		var e2 := world.city.can_travel() if not world.is_there(Cosmos.ID) else "Вы уже на острове."
		if world.is_there(OwnCity.ID) and e2 == "Вы уже на острове.":
			e2 = ""
		if e2 != "" or not Game.spend(180, "Катер на остров"):
			ui.act(e2 if e2 != "" else "Не хватает денег", "")
			return
		world.hud._close_overlay()
		FirmTravel.go(world.space.pier(), 0.6, "Катер прибыл на остров Орион"), DARK)
	ui.button("Маршрут к пристани", func() -> void: ui.go_to(world.space.pier(), "Остров Орион"), DARK)

func _go() -> void:
	var e := world.space.launch()
	if e == "":
		world.hud._close_overlay()
		if not bool(world.space.fly.get("see", false)):
			world.hud.notify("Пуск идёт. Результат придёт сообщением.", 4.0)
	else:
		ui.act(e, "")

func _one(id: int) -> void:
	var b := Cosmos.rocket(id)
	if b.is_empty():
		return
	var p := Cosmos.plan(int(b["p"]))
	ui.body.add_child(Draft.new(p))
	if float(b["left"]) > 0.0:
		ui.gauge("Сборка", float(b["all"]) - float(b["left"]), float(b["all"]), GREEN, _hours(float(b["left"])))
	else:
		ui.button("Вывезти на старт", func() -> void: ui.act(Cosmos.roll_out(id), "Ракета на стартовом столе"), GREEN)
	ui.button("Разобрать, вернётся %s" % m(int(int(b["paid"]) * 0.5)), func() -> void:
		var e := Cosmos.scrap(id)
		ui.back()
		ui.act(e, "Ракета разобрана"), RED)

# ------------------------------------------------------------------ rocket + load
func assemble() -> void:
	ui.section("Ракета")
	for p: Dictionary in Cosmos.st()["plans"]:
		var id := int(p["id"])
		ui.row(String(p["name"]), "До %.1f т на низкую орбиту • надёжность %d %%" % [Cosmos.lift(p), int(Cosmos.safe(p) * 100.0)], func() -> void:
			_p = id
			ui.refresh(), m(Cosmos.cost(p)), Color(0.15, 0.4, 0.6) if _p == id else DARK)
	ui.section("Свой спутник")
	for t: String in Cosmos.SORDER:
		var s: Array = Cosmos.SATS[t]
		_load_row("sat:" + t, String(s[0]), "%s • %.1f т • %s в день" % [Lang.t(String(Cosmos.ORBITS[s[1]][0])), float(s[2]), m(int(Cosmos.sat_income(t, Cosmos.sats(t).size())))], m(Cosmos.sat_price(t)), Cosmos.knows(s[6]))
	ui.section("Груз клиента")
	for o: Dictionary in Cosmos.st()["orders"]:
		if int(o["b"]) == 0:
			_load_row("order:%d" % int(o["id"]), String(o["who"]), "%s • %.1f т" % [Lang.t(String(Cosmos.ORBITS[o["o"]][0])), float(o["m"])], "+" + m(int(o["pay"])), true)
	if _p >= 0 and _w != "" and not Cosmos.plan(_p).is_empty() and not Cosmos.load_of(_w).is_empty():
		var e := Cosmos.can_build(_p, _w)
		if e != "":
			ui.info(Lang.t(e), 16, WARN)
		ui.button("Собрать за %s" % m(Cosmos.cost(Cosmos.plan(_p)) + int(Cosmos.load_of(_w)["price"])), func() -> void:
			var r := Cosmos.build(_p, _w)
			ui.act(r, "Сборка началась")
			if r == "":
				_w = "", GREEN, e == "")

func _load_row(w: String, t: String, s: String, price: String, on: bool) -> void:
	ui.row(t, s if on else Lang.t("нужно исследование"), func() -> void:
		_w = w
		ui.refresh(), price, Color(0.15, 0.4, 0.6) if _w == w else DARK, on)

# ------------------------------------------------------------------ the constructor
func plans() -> void:
	for p: Dictionary in Cosmos.st()["plans"]:
		ui.row(String(p["name"]), "%s, ступеней %d • пусков %d, удачных %d%s" % [Lang.t(String(Cosmos.SIZES[int(p["size"])][0])), int(p["st"]), int(p["fly"]), int(p["ok"]), Lang.t(" • ступень вернулась") if int(p.get("back", 0)) > 0 else ""], func() -> void:
			_d = p.duplicate()
			ui.push("Конструктор", draw), m(Cosmos.cost(p)))
	ui.button("Новая ракета", func() -> void:
		_d = {"id": 0, "name": "", "size": 0, "st": 2, "fuel": "kero", "bo": 0, "c1": "f4f5f7", "c2": "1d4ed8", "ok": 0, "back": 0}
		ui.push("Конструктор", draw), GREEN)

func _choice(t: String, key: String, opts: Array) -> void:
	ui.section(t)
	for o: Array in opts:
		var v: Variant = o[0]
		ui.row(o[1], o[2], func() -> void:
			_d[key] = v
			ui.refresh(), "", Color(0.15, 0.4, 0.6) if _d[key] == v else DARK, bool(o[3]) if o.size() > 3 else true)

func draw() -> void:
	ui.body.add_child(Draft.new(_d))
	ui.info("Поднимет: %.1f т на низкую, %.1f т на стационарную, %.1f т к Луне" % [Cosmos.lift(_d), Cosmos.lift(_d, "high"), Cosmos.lift(_d, "moon")], 16, Color.WHITE)
	ui.info("Цена %s • надёжность %d %% • высота %d м" % [m(Cosmos.cost(_d)), int(Cosmos.safe(_d) * 100.0), int(Cosmos.height(_d))], 16)
	var e := _entry(String(_d["name"]), "Название ракеты", 16)
	e.text_changed.connect(func(t: String) -> void: _d["name"] = t)
	_choice("Размер", "size", range(3).map(func(i: int) -> Array: return [i, Cosmos.SIZES[i][0], Lang.t("%.1f м в поперечнике, стартовый комплекс уровня %d") % [Cosmos.SIZES[i][1], Cosmos.SIZES[i][6]]]))
	_choice("Ступени", "st", [[1, "Одна", "Дёшево, но поднимает мало"], [2, "Две", "Хорошо почти для всего"], [3, "Три", "Для тяжёлых грузов и дальних орбит"]])
	_choice("Топливо", "fuel", Cosmos.FORDER.map(func(f: String) -> Array: return [f, Cosmos.FUELS[f][0], Lang.t("Тяга ×%.2f, цена ×%.2f") % [Cosmos.FUELS[f][1], Cosmos.FUELS[f][2]], Cosmos.knows(Cosmos.FUELS[f][3])]))
	_choice("Ускорители", "bo", [[0, "Без ускорителей", ""], [2, "Два", "Поднимает на 24 % больше"], [4, "Четыре", "Поднимает на 48 % больше"]])
	for q: Array in [["Цвет корпуса", "c1"], ["Цвет полос", "c2"]]:
		ui.section(q[0])
		var h := HBoxContainer.new()
		ui.body.add_child(h)
		for c: String in Cosmos.COLORS:
			var b := ColorPickerButton.new() if false else Button.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(c)
			sb.set_corner_radius_all(4)
			if String(_d[q[1]]) == c:
				sb.set_border_width_all(3)
				sb.border_color = UIStyle.ACCENT2
			for st: String in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(st, sb)
			b.custom_minimum_size = Vector2(34, 30)
			var key: String = q[1]
			b.pressed.connect(func() -> void:
				_d[key] = c
				ui.refresh())
			h.add_child(b)
	ui.button("Сохранить чертёж", func() -> void:
		var r := Cosmos.save_plan(_d.duplicate())
		if r == "":
			ui.back()
		ui.act(r, "Чертёж сохранён"), GREEN)
	if int(_d["id"]) > 0:
		ui.button("Удалить чертёж", func() -> void:
			var r2 := Cosmos.drop_plan(int(_d["id"]))
			if r2 == "":
				ui.back()
			ui.act(r2, "Чертёж удалён"), RED)

# ------------------------------------------------------------------ the rest
func sats() -> void:
	if Cosmos.sats().is_empty():
		ui.info("На орбите пока пусто.", 17, GREY)
	for q: Dictionary in Cosmos.sats():
		ui.row(String(Cosmos.SATS[q["t"]][0]), "Проработает ещё %d дн." % maxi(int(q["till"]) - Game.day, 0), Callable(), m(int(Cosmos.SATS[q["t"]][4])))
	ui.section("Что можно запустить")
	for t: String in Cosmos.SORDER:
		var s: Array = Cosmos.SATS[t]
		ui.info("%s: %s" % [Lang.t(String(s[0])), Lang.t(String(s[7]))], 15, GREY if not Cosmos.knows(s[6]) else Color.WHITE)
	ui.info("Несколько одинаковых спутников зарабатывают меньше каждый: запускайте разные.", 15, GREY)

func orders() -> void:
	for o: Dictionary in Cosmos.st()["orders"]:
		ui.row(String(o["who"]), "%s • %.1f т • %s" % [Lang.t(String(Cosmos.ORBITS[o["o"]][0])), float(o["m"]), Lang.t("ракета собирается") if int(o["b"]) != 0 else Lang.t("до дня %d") % int(o["till"])], Callable(), m(int(o["pay"])), DARK)
	ui.info("Чтобы взять заказ, соберите ракету с этим грузом. Чем больше удачных пусков, тем щедрее клиенты.", 15, GREY)

func mods() -> void:
	for k: String in Cosmos.MORDER:
		var l := Cosmos.lv(k)
		ui.info("%s • %s" % [Lang.t(String(Cosmos.MODS[k][0])), Lang.t("уровень %d") % l if l > 0 else Lang.t("не построен")], 18, Color.WHITE)
		ui.info(Cosmos.MODS[k][1], 14, GREY)
		if l < 3:
			ui.button("%s за %s" % [Lang.t("Построить") if l == 0 else Lang.t("Расширить"), m(Cosmos.up_price(k))], func() -> void: ui.act(Cosmos.upgrade(k), "Готово"), Color(0.15, 0.35, 0.6))

func techs() -> void:
	var s: Dictionary = Cosmos.st()["study"]
	if not s.is_empty():
		ui.gauge(String(Cosmos.TECHS[s["t"]][0]), float(s["all"]) - float(s["left"]), float(s["all"]), GREEN, _hours(float(s["left"])))
	if Cosmos.lv("lab") == 0:
		ui.info("Сначала постройте исследовательский центр.", 16, WARN)
	for t: String in Cosmos.TORDER:
		var q: Array = Cosmos.TECHS[t]
		if Cosmos.knows(t):
			ui.info("✓ %s" % Lang.t(String(q[0])), 17, Color(0.6, 0.95, 0.7))
		else:
			ui.row(q[0], q[1], func() -> void: ui.act(Cosmos.study(t), "Исследование началось"), m(int(q[2])), DARK, Cosmos.lv("lab") > 0 and s.is_empty())
