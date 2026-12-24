class_name PhoneSky
extends RefCounted
## «Авиация» in the app «Империя»: the own airline (name, colours, aeroplanes, lines, fares, service, reports), private
## jets and the hangar.

const DARK := PhoneApps.DARK
const GREEN := PhoneApps.GREEN
const RED := PhoneApps.RED
const GREY := Color(0.7, 0.74, 0.82)
const GOLD := Color(0.95, 0.75, 0.3)
const WARN := Color(1.0, 0.7, 0.4)

var ui: PhoneUI
var world: GameWorld
var _name := ""
static var _me: PhoneSky

static func on(u: PhoneUI, w: GameWorld) -> PhoneSky:
	if _me != null and is_instance_valid(_me.ui) and _me.ui == u:
		return _me                                                            # (pages of the telephone still belong to it)
	_me = PhoneSky.new()
	_me.ui = u
	_me.world = w
	return _me

static func m(n: int) -> String:
	return PhoneApps.m(n)

static func port(p: String) -> String:
	return Lang.t(String(Air.PORT_NAME[p]))

## an aeroplane from the side in its colours
class Livery extends Control:
	var look := {}
	var jet := false
	func _init(l: Dictionary, j := false) -> void:
		look = l
		jet = j
		custom_minimum_size = Vector2(0, 118)
	func _draw() -> void:
		var w := minf(size.x, 380.0)
		var o := Vector2((size.x - w) * 0.5, 66.0)
		var b := Color(String(look["body"]))
		var t := Color(String(look["tail"]))
		var l := Color(String(look["line"]))
		var h := 15.0
		draw_rect(Rect2(0, 0, size.x, size.y), Color(0.36, 0.56, 0.78, 0.35))
		var fin := PackedVector2Array([o + Vector2(w * 0.82, -h * 0.8), o + Vector2(w * 0.915, -h * 3.5), o + Vector2(w * 0.975, -h * 3.5), o + Vector2(w * 0.95, -h * 0.5)])
		draw_colored_polygon(fin, t)
		var hull := PackedVector2Array()
		for i in 13:
			var a := PI * 0.5 + PI * i / 12.0
			hull.append(o + Vector2(w * 0.1 + cos(a) * w * 0.085, h * sin(-a) * -1.0 * (1.0 if a < PI else 1.0)))
		hull.append(o + Vector2(w * 0.985, -h * 0.75))
		hull.append(o + Vector2(w * 0.985, -h * 0.35))
		hull.append(o + Vector2(w * 0.76, h))
		draw_colored_polygon(hull, b)
		draw_rect(Rect2(o + Vector2(w * 0.05, h * 0.18), Vector2(w * 0.8, 3.4)), l)
		var n := 9 if jet else 24
		for i2 in n:
			draw_rect(Rect2(o + Vector2(w * 0.17 + i2 * w * 0.6 / n, -h * 0.38), Vector2(5.0 if jet else 3.4, 5.4)), Color(0.12, 0.16, 0.24))
		draw_colored_polygon(PackedVector2Array([o + Vector2(w * 0.035, -h * 0.25), o + Vector2(w * 0.075, -h * 0.62), o + Vector2(w * 0.1, -h * 0.55), o + Vector2(w * 0.095, -h * 0.15)]), Color(0.12, 0.16, 0.24))
		draw_colored_polygon(PackedVector2Array([o + Vector2(w * 0.42, h * 0.5), o + Vector2(w * 0.56, h * 0.5), o + Vector2(w * 0.7, h * 2.1), o + Vector2(w * 0.63, h * 2.1)]), Color(0.72, 0.75, 0.8))
		var e := o + (Vector2(w * 0.74, -h * 0.35) if jet else Vector2(w * 0.43, h * 1.25))
		draw_rect(Rect2(e, Vector2(w * 0.1, 9.0)), t)
		draw_rect(Rect2(e, Vector2(4, 9.0)), Color(0.85, 0.87, 0.9))
		if jet:
			draw_line(o + Vector2(w * 0.89, -h * 3.5), o + Vector2(w * 0.995, -h * 3.5), b, 4.0)
		_mark(o + Vector2(w * 0.915, -h * 2.0), 8.0, l)
		var f := UIStyle.title_font if UIStyle.title_font != null else ThemeDB.fallback_font
		draw_string(f, o + Vector2(w * 0.17, -h * 0.5), String(look["name"]).left(20), HORIZONTAL_ALIGNMENT_LEFT, w * 0.55, 11, t)
	func _mark(p: Vector2, r: float, c: Color) -> void:
		match String(look["mark"]):
			"sun":
				draw_circle(p, r * 0.55, c)
				for k in 8:
					draw_line(p + Vector2.from_angle(TAU * k / 8.0) * r * 0.7, p + Vector2.from_angle(TAU * k / 8.0) * r * 1.1, c, 1.8)
			"star":
				var s := PackedVector2Array()
				for k2 in 10:
					s.append(p + Vector2.from_angle(-PI * 0.5 + TAU * k2 / 10.0) * (r if k2 % 2 == 0 else r * 0.42))
				draw_colored_polygon(s, c)
			"gem":
				draw_colored_polygon(PackedVector2Array([p + Vector2(-r, -r * 0.2), p + Vector2(-r * 0.5, -r * 0.8), p + Vector2(r * 0.5, -r * 0.8), p + Vector2(r, -r * 0.2), p + Vector2(0, r)]), c)
			"palm":
				draw_line(p + Vector2(0, r), p + Vector2(0, -r * 0.3), c, 2.2)
				for a: float in [-2.7, -2.1, -1.0, -0.45]:
					draw_line(p + Vector2(0, -r * 0.3), p + Vector2(0, -r * 0.3) + Vector2.from_angle(a) * r, c, 2.4)
			"logo":
				for q: Array in BrandLogo.polys(Wings.logo_of(look)):
					var pg := PackedVector2Array()
					for v: Vector2 in q[0]:
						pg.append(p + Vector2(v.x, -v.y) * r * 1.2)
					draw_colored_polygon(pg, q[1])
			_:
				draw_colored_polygon(PackedVector2Array([p + Vector2(-r, r * 0.7), p + Vector2(0, -r * 0.9), p + Vector2(r, r * 0.7)]), c)

func view(l: Dictionary, jet: bool) -> void:
	ui.body.add_child(Livery.new(l, jet))

# ------------------------------------------------------------------ the first page
func home() -> void:
	if not Wings.founded():
		_found()
	else:
		_airline()
	ui.section("Частные самолёты")
	for j: Dictionary in Wings.jets():
		ui.row("«%s»" % Lang.t(String(j["name"])), "%s • %s • состояние %d %%" % [Air.TYPES[j["t"]]["name"], where(j), int(j["cond"])], func() -> void: ui.push(Lang.t(String(j["name"])), jet.bind(int(j["id"]))), "", Color(0.2, 0.25, 0.42))
	if Wings.jets().is_empty():
		ui.info("Свой самолёт ждёт у VIP-терминала: садитесь, говорите командиру куда — и летите без расписания.", 15, GREY)
	if Wings.jets().size() < Wings.MAX_JETS:
		ui.row("Купить самолёт", "Четыре модели: от проворной до дома с крыльями", func() -> void: ui.push("Купить самолёт", shop), "от " + m(Wings.jet_price("praetor", "used")))
	ui.section("Аэропорт")
	if Wings.hangar() > 0:
		ui.info("Свой ангар: обслуживание вдвое дешевле, стоянка дешевле, пассажиры доверяют больше.", 15, Color(0.7, 0.95, 0.7))
	else:
		ui.row("Построить ангар", "У VIP-терминала Сан-Мирадо: свои механики, обслуживание вдвое дешевле", func() -> void: ui.act(Wings.build_hangar(), "Ангар построен"), m(Wings.HANGAR), GREEN)
	ui.button("Маршрут к VIP-терминалу", func() -> void: ui.go_to(vip_pos(Air.nearest(world.map_pos())), "VIP-терминал"), DARK)

static func vip_pos(id: String) -> Vector3:
	var a := Air.airport(id)
	return (a["frame"] as Transform3D) * Vector3(SkyBuild.vip_x(a), 0.1, 8.0)

static func where(j: Dictionary) -> String:
	if Wings.flying(int(j["id"])):
		return Lang.t("в полёте")
	if Air.now() < float(j.get("ready", 0.0)):
		return Lang.t("летит: %s") % port(j["at"])
	if not Wings.jet_here(j):
		return Lang.t("возит клиентов до 18:00")
	return "%s, V%d" % [port(j["at"]), int(j.get("g", 100)) - 99]

func _field(text: String, most: int, changed: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.max_length = most
	e.text_changed.connect(changed)
	ui.body.add_child(e)
	return e

func _found() -> void:
	ui.section("Своя авиакомпания")
	ui.info("Ваши самолёты полетят по общему расписанию между пятью аэропортами, в ваших цветах. Билеты на них можно купить и самому.", 15)
	if _name == "":
		_name = Lang.t(String(Wings.NAMES[randi() % Wings.NAMES.size()]))
	_field(_name, 18, func(t: String) -> void: _name = t)
	ui.button("Другое название", func() -> void:
		_name = Lang.t(String(Wings.NAMES[randi() % Wings.NAMES.size()]))
		ui.refresh(), DARK)
	ui.button("Основать авиакомпанию: %s" % m(Wings.START), func() -> void: ui.act(Wings.found(_name), "Лицензия получена"), GREEN)

func _airline() -> void:
	var a := Wings.al()
	view(a, false)
	var est := Wings.estimate()
	ui.info("«%s» • код %s" % [a["name"], a["code"]], 20, Color(0.92, 0.95, 1.0))
	ui.info("Прогноз %s в день" % m(est), 20, UIStyle.MONEY if est >= 0 else Color(1.0, 0.55, 0.45))
	ui.gauge("Репутация", float(a["rep"]), 100, GOLD, "%d" % int(float(a["rep"])))
	ui.info("Перевезено пассажиров: %s" % Life.fmt(int(a["pax"])), 15, GREY)
	var idle := Wings.fleet().filter(func(u: Dictionary) -> bool: return (u["line"] as Array).is_empty()).size()
	ui.row("Самолёты и линии", "В парке: %d из %d%s" % [Wings.fleet().size(), Wings.MAX_FLEET, " • без линии: %d" % idle if idle > 0 else ""], func() -> void: ui.push("Самолёты и линии", fleet), "", Color(0.15, 0.35, 0.6))
	ui.row("Спрос на линиях", "Где людям не хватает мест", func() -> void: ui.push("Спрос на линиях", lines))
	ui.row("Ливрея и название", "Цвета, знак на хвосте", func() -> void: ui.push("Ливрея", livery.bind("MY")))
	ui.section("Пассажирам")
	ui.apps._steps("Тарифы", a, "k", 0.6, 1.8, "от обычных; дороже — меньше пассажиров")
	for i in Wings.SERVICE.size():
		var s: Array = Wings.SERVICE[i]
		var on_ := int(a["svc"]) == i
		ui.row("Сервис: %s" % Lang.t(String(s[0])).to_lower(), "%s • $%d на пассажира" % [Lang.t(String(s[3])), int(s[1])], func() -> void:
			a["svc"] = i
			ui.refresh(), "✔" if on_ else "", GREEN if on_ else Color(0.12, 0.13, 0.18))
	ui.row("Реклама на 3 дня", "Пассажиров больше%s" % (" • ещё %d дн." % int(a["ads"]) if int(a["ads"]) > 0 else ""), func() -> void: ui.act(Wings.advertise(), "Реклама запущена"), m(Wings.AD))
	ui.row("Обслуживать самолёты сами", "Механики не ждут приказа: ремонт, когда состояние ниже 62 %", func() -> void:
		a["auto"] = not bool(a["auto"])
		ui.refresh(), "ДА" if bool(a["auto"]) else "нет", GREEN if bool(a["auto"]) else DARK)
	ui.section("Последние дни")
	ui.info("Прибыль за всё время: %s" % m(int(a["total"])), 16)
	if (a["log"] as Array).is_empty():
		ui.info("Первый итог будет в полночь.")
	for d: Dictionary in a["log"]:
		ui.info("День %d: рейсов %d, пассажиров %s, заполнено %d %%, выручка %s − полёты %s − люди %s − лизинг %s − ремонт %s − налог %s, итог %s" % [int(d["d"]), int(d["n"]), Life.fmt(int(d["pax"])), roundi(float(d["load"]) * 100.0), m(int(d["rev"])), m(int(d["cost"])), m(int(d["wage"])), m(int(d["rent"])), m(int(d["fix"])), m(int(d["tax"])), m(int(d["profit"]))], 14,
			Color(0.7, 0.95, 0.7) if int(d["profit"]) >= 0 else Color(1.0, 0.6, 0.55))

# ------------------------------------------------------------------ colours
func livery(k: String) -> void:
	var id := int(k.trim_prefix("J")) if k != "MY" else -1
	var o := Wings.al() if k == "MY" else Wings.jet(id)
	if o.is_empty():
		ui.info("Этого самолёта больше нет.")
		return
	view(o, k != "MY")
	var set_ := func(key: String, v: Variant) -> void:
		if k == "MY":
			Wings.set_look(key, v)
		else:
			Wings.jet_look(id, key, v)
	for q: Array in [["body", "Фюзеляж"], ["tail", "Хвост"], ["line", "Полоса и знак"]]:
		_palette(q[1], String(o[q[0]]), func(c: String) -> void: set_.call(q[0], c))
	ui.info("Знак", 16)
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 6)
	ui.body.add_child(h)
	for mk: String in Wings.MARKS:
		var b2 := UIStyle.button(Lang.t(String(Wings.MARKS[mk])), func() -> void:
			set_.call("mark", mk)
			ui.refresh(), 15)
		b2.disabled = String(o["mark"]) == mk
		h.add_child(b2)
	if String(o["mark"]) == "logo":
		_logo(o, set_)
	if k != "MY":
		ui.section("Салон")
		for t: String in Wings.TRIMS:
			ui.row(String(Wings.TRIMS[t]), "", func() -> void:
				set_.call("trim", t)
				ui.refresh(), "✔" if String(o["trim"]) == t else "", GREEN if String(o["trim"]) == t else Color(0.12, 0.13, 0.18))
	ui.section("Название")
	var nm := [Lang.t(String(o["name"]))]
	_field(nm[0], 18, func(t2: String) -> void: nm[0] = t2)
	ui.button("Сохранить название", func() -> void:
		var t3 := String(nm[0]).strip_edges()
		if t3.length() < 2:
			ui.act("Слишком короткое название.", "")
			return
		set_.call("name", t3)
		ui.act("", "Название изменено"), DARK)

## the owner's logo: put together here or taken from his car make
func _logo(o: Dictionary, set_: Callable) -> void:
	var l := Wings.logo_of(o)
	var big := BrandLogo.new()
	big.logo = l
	big.custom_minimum_size = Vector2(0, 110)
	ui.body.add_child(big)
	var put := func(key: String, v: String) -> void:
		l[key] = v
		set_.call("logo", l)
		ui.refresh()
	for q: Array in [["shape", "Основа", BrandLogo.SHAPES], ["sign", "Рисунок", BrandLogo.SIGNS]]:
		var at := 0
		var all: Array = q[2]
		for i in all.size():
			if String(all[i][0]) == String(l[q[0]]):
				at = i
		ui.row("%s: %s" % [Lang.t(String(q[1])), Lang.t(String(all[at][1])).to_lower()], "Нажмите, чтобы выбрать другой вариант", func() -> void: put.call(q[0], String(all[(at + 1) % all.size()][0])), "%d / %d" % [at + 1, all.size()])
	_palette("Цвет рисунка", String(l["c1"]), func(c: String) -> void: put.call("c1", c))
	_palette("Цвет основы", String(l["c2"]), func(c: String) -> void: put.call("c2", c))
	var own: Dictionary = AutoBrand.brand().get("logo", {})
	if not own.is_empty() and AutoBrand.has_brand():
		ui.button("Взять логотип марки «%s»" % AutoBrand.brand()["name"], func() -> void:
			set_.call("logo", own.duplicate())
			ui.refresh(), DARK)

## a choice of colours
func _palette(title: String, now_: String, pick: Callable) -> void:
	ui.info(title, 16)
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	ui.body.add_child(f)
	for c: String in Wings.COLORS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 34)
		for st: String in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(c)
			sb.set_corner_radius_all(7)
			sb.set_border_width_all(3 if now_ == c or st == "focus" else 1)
			sb.border_color = Color(1.0, 0.85, 0.4) if now_ == c else Color(1, 1, 1, 0.25 if st == "normal" else 0.8)
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(func() -> void:
			pick.call(c)
			ui.refresh())
		f.add_child(b)

# ------------------------------------------------------------------ the fleet
func fleet() -> void:
	for u: Dictionary in Wings.fleet():
		var l: Array = u["line"]
		var g := Wings.guess(u, l[0], l[1]) if not l.is_empty() else -Wings.crew(u)
		ui.row(String(Air.TYPES[u["t"]]["name"]), "%s • состояние %d %%" % ["%s — %s, рейсов в день: %d" % [port(l[0]), port(l[1]), (u["legs"] as Array).size()] if not l.is_empty() else Lang.t("без линии"), int(float(u["cond"]))],
			func() -> void: ui.push(String(Air.TYPES[u["t"]]["name"]), plane.bind(int(u["id"]))), m(g), GREEN if g >= 0 else RED)
	if Wings.fleet().is_empty():
		ui.info("Самолётов пока нет. Подержанный или взятый в лизинг начнёт летать уже через час.")
	ui.row("Взять самолёт", "Новый, с хранения или в лизинг", func() -> void: ui.push("Взять самолёт", offers), "", Color(0.15, 0.4, 0.3))

func offers() -> void:
	ui.info("Новый тратит меньше топлива и редко ломается. С хранения стоит в пятьдесят раз дешевле. Лизинг: платите за каждый день.", 15, GREY)
	for t: String in Air.TYPE_ORDER:
		var sp: Dictionary = Air.TYPES[t]
		ui.section(String(sp["name"]))
		ui.info("%s • кресел %d • лучшая линия: %s" % [Lang.t(String(sp["text"])), Air.seat_list(t).size(), _best(t)], 14, GREY)
		for how: String in ["used", "lease", "new"]:
			var c := Wings.price(t, how) if how != "lease" else Wings.lease(t) * 5
			ui.row(String({"new": "Новый", "used": "С хранения", "lease": "В лизинг"}[how]), "%s в день, задаток за 5 дней" % m(Wings.lease(t)) if how == "lease" else "", func() -> void: ui.act(Wings.buy(t, how), "Самолёт в вашем парке: назначьте ему линию"), m(c))

## the line on which this type would earn most
func _best(t: String) -> String:
	var u := {"t": t, "how": "used", "line": [], "legs": []}
	var best := -999999999999
	var out := Lang.t("все выходы заняты")
	for q: Array in Wings.pairs():
		if Air.turns(q[0], q[1]) < 1:
			continue
		var g := Wings.guess(u, q[0], q[1])
		if g > best and not Air.plan(t, q[0], q[1]).is_empty():
			best = g
			out = "%s — %s (%s)" % [port(q[0]), port(q[1]), m(g)]
	return out

func plane(id: int) -> void:
	var u := Wings.unit(id)
	if u.is_empty():
		ui.info("Этого самолёта больше нет.")
		return
	var sp: Dictionary = Air.TYPES[u["t"]]
	ui.info("%s • %s • налёт %.0f ч • пассажиров %s" % [sp["name"], Lang.t(String(Wings.HOW[u["how"]])), float(u["hrs"]), Life.fmt(int(u["pax"]))], 15, GREY)
	ui.gauge("Состояние", float(u["cond"]), 100, Color(0.5, 0.9, 0.55) if float(u["cond"]) > 50.0 else WARN, "%d %%" % int(float(u["cond"])))
	if Wings.cancelled(u):
		ui.info("Самолёт не допущен к полётам: нужен ремонт.", 16, WARN)
	if Wings.fix_cost(u) > 0:
		ui.row("Обслужить", "Механики сделают за час", func() -> void: ui.act(Wings.fix(id), "Самолёт обслужен"), m(Wings.fix_cost(u)))
	ui.info("Заработал за всё время: %s" % m(int(u["sum"])), 16)
	if not (u["legs"] as Array).is_empty():
		ui.section("Расписание")
		for l: Dictionary in Wings.legs():
			if int(l["own"]) == id:
				ui.info("%s  %s → %s  %s, выход %s, заполнен на %d %%" % [Air.clock(float(l["dep"])), port(l["from"]), port(l["to"]), l["no"], Air.gate_name(l["from"], int(l["g0"])), roundi(Wings.load_leg(l) * 100.0)], 14)
	ui.section("Линия")
	for q: Array in Wings.pairs():
		var on_: bool = (u["line"] as Array) == q
		var n := Air.turns(q[0], q[1])
		if n < 1:
			continue
		var g := Wings.guess(u, q[0], q[1])
		if not on_ and Air.plan(u["t"], q[0], q[1], id).is_empty():
			ui.row("%s — %s" % [port(q[0]), port(q[1])], "Нет свободного выхода или времени на полосе", func() -> void: pass, "", Color(0.12, 0.13, 0.18), false)
			continue
		ui.row("%s — %s" % [port(q[0]), port(q[1])], "%d км • рейсов в день: %d" % [roundi(Air.km(q[0], q[1])), n], func() -> void:
			ui.act(Wings.assign(id, q[0], q[1]), "Самолёт вышел на линию") if not on_ else ui.act(Wings.assign(id, "", ""), "Самолёт снят с линии"), "✔ " + m(g) if on_ else m(g), GREEN if on_ else Color(0.12, 0.13, 0.18))
	ui.button("Вернуть лизинговой компании" if String(u["how"]) == "lease" else "Продать за %s" % m(Wings.resale(u)), func() -> void:
		var e := Wings.sell(id)
		if e == "":
			ui.back()
		ui.act(e, "Самолёта больше нет в парке"), RED)

func lines() -> void:
	ui.info("Сколько людей хочет лететь за день и сколько кресел у всех авиакомпаний. Отели, парки и музеи на островах приводят своих пассажиров.", 15, GREY)
	for q: Array in Wings.pairs():
		var k := Wings.market(q[0], q[1])
		var seats := float(k[0]) + float(k[1])
		ui.gauge("%s — %s" % [port(q[0]), port(q[1])], float(k[2]), maxf(float(k[2]), seats) * 1.05 + 1.0, Color(0.5, 0.9, 0.55) if float(k[2]) > seats else Color(0.95, 0.6, 0.35), "%d / %d" % [roundi(float(k[2])), roundi(seats)])
		if float(k[1]) > 0.0:
			ui.info("Ваших кресел: %d, заполнено %d %%" % [roundi(float(k[1])), roundi(Wings.load_of(q[0], q[1]) * 100.0)], 14, Color(0.7, 0.9, 1.0))

# ------------------------------------------------------------------ jets
func shop() -> void:
	for t: String in Air.JET_ORDER:
		var sp: Dictionary = Air.TYPES[t]
		ui.section(String(sp["name"]))
		ui.info("%s • %d км/ч • салон %.0f м: %s" % [Lang.t(String(sp["text"])), int(sp["kmh"]), float(sp["room"]), ", ".join((Late.of("JetCabin").ROOMS[t] as Array).map(func(r: Array) -> String: return Lang.t(String(ROOM[r[0]]))))], 14, GREY)
		for how: String in ["new", "used"]:
			ui.row("Новый" if how == "new" else "С пробегом", "", func() -> void: ui.act(Wings.buy_jet(t, how), "Самолёт ждёт у VIP-терминала"), m(Wings.jet_price(t, how)))

const ROOM := {"galley": "кухня", "club": "кресла", "dine": "столовая", "sofa": "диваны и экран", "office": "кабинет", "bed": "спальня", "bath": "ванная"}

func jet(id: int) -> void:
	var j := Wings.jet(id)
	if j.is_empty():
		ui.info("Этого самолёта больше нет.")
		return
	view(j, true)
	ui.info("%s • %s" % [Air.TYPES[j["t"]]["name"], where(j)], 17)
	ui.info("Полётов: %d • налёт %.0f ч • содержание %s в день" % [int(j["n"]), float(j["hrs"]), m(Wings.jet_keep(j))], 15, GREY)
	ui.gauge("Состояние", float(j["cond"]), 100, Color(0.5, 0.9, 0.55) if float(j["cond"]) > 40.0 else WARN, "%d %%" % int(float(j["cond"])))
	if Wings.jet_fix_cost(j) > 0:
		ui.row("Обслужить", "", func() -> void: ui.act(Wings.jet_fix(id), "Самолёт обслужен"), m(Wings.jet_fix_cost(j)))
	ui.row("Сдавать, пока не нужен", "С 9 до 18 возит клиентов: около %s в день" % m(Wings.jet_income(j)), func() -> void:
		j["rent"] = not bool(j["rent"])
		ui.refresh(), "ДА" if bool(j["rent"]) else "нет", GREEN if bool(j["rent"]) else DARK)
	if int(j["last"]) != 0:
		ui.info("Вчера: %s" % m(int(j["last"])), 15)
	if not Wings.flying(id):
		ui.section("Перегнать без вас")
		for p: String in Air.PORTS:
			if p != String(j["at"]):
				ui.row(port(p), "", func() -> void: ui.act(Wings.call_jet(id, p), "Самолёт вылетел"), m(Wings.fuel(j["t"], j["at"], p)))
	ui.section("Самолёт")
	ui.row("Цвета, салон, имя", "", func() -> void: ui.push("Ливрея", livery.bind("J%d" % id)))
	ui.button("Маршрут к самолёту", func() -> void: ui.go_to(vip_pos(j["at"]), "«%s»" % Lang.t(String(j["name"]))), DARK)
	ui.button("Продать за %s" % m(Wings.jet_resale(j)), func() -> void:
		var e := Wings.sell_jet(id)
		if e == "":
			ui.back()
		ui.act(e, "Самолёт продан"), RED)

# ------------------------------------------------------------------ the helicopter company
func heli() -> void:
	if not Rotor.founded():
		ui.info("Вертолёты возят пассажиров с крыши на крышу и на острова, катают туристов, дежурят у спасателей — и ждут вас: летите пассажиром или садитесь за штурвал.", 15)
		if _heli_name == "":
			_heli_name = Lang.t(String(Rotor.NAMES[randi() % Rotor.NAMES.size()]))
		_field(_heli_name, 18, func(t: String) -> void: _heli_name = t)
		ui.button("Основать компанию: %s" % m(Rotor.START), func() -> void: ui.act(Rotor.found(_heli_name), "Лицензия получена"), GREEN)
		return
	var s := Rotor.st()
	var est := Rotor.estimate()
	ui.info("«%s»" % s["name"], 20, Color(0.92, 0.95, 1.0))
	ui.info("Прогноз %s в день" % m(est), 20, UIStyle.MONEY if est >= 0 else Color(1.0, 0.55, 0.45))
	ui.gauge("Репутация", float(s["rep"]), 100, GOLD, "%d" % int(float(s["rep"])))
	ui.info("Перевезено пассажиров: %s • спасено людей: %d" % [Life.fmt(int(s["pax"])), int(s["saved"])], 15, GREY)
	ui.section("Вертолёты")
	for u: Dictionary in Rotor.units():
		var g := Rotor.guess(u)
		ui.row(String(VehicleCatalog.spec(u["t"])["name"]), "%s • состояние %d %%" % [_work(u), int(float(u["cond"]))], func() -> void: ui.push(String(VehicleCatalog.spec(u["t"])["name"]), bird.bind(int(u["id"]))), m(g), GREEN if g >= 0 else RED)
	if Rotor.units().size() < Rotor.MAX_UNITS:
		ui.row("Купить вертолёт", "На базе: %d из %d" % [Rotor.units().size(), Rotor.MAX_UNITS], func() -> void: ui.push("Купить вертолёт", heli_shop), "", Color(0.15, 0.4, 0.3))
	ui.row("Площадки", "На крышах, в аэропортах, на ваших островах", func() -> void: ui.push("Площадки", pads), "%d" % Rotor.pads().keys().filter(func(p: String) -> bool: return Rotor.open_pad(p)).size(), Color(0.15, 0.35, 0.6))
	ui.row("Цвета и название", "", func() -> void: ui.push("Цвета и название", heli_look))
	ui.apps._steps("Тарифы", s, "k", 0.6, 1.8, "от обычных; дороже — меньше пассажиров")
	ui.row("Обслуживать вертолёты сами", "Механики не ждут приказа: ремонт, когда состояние ниже 60 %", func() -> void:
		s["auto"] = not bool(s["auto"])
		ui.refresh(), "ДА" if bool(s["auto"]) else "нет", GREEN if bool(s["auto"]) else DARK)
	ui.section("Последние дни")
	ui.info("Прибыль за всё время: %s" % m(int(s["total"])), 16)
	if (s["log"] as Array).is_empty():
		ui.info("Первый итог будет в полночь.")
	for d: Dictionary in s["log"]:
		ui.info("День %d: рейсов %d, пассажиров %s, выручка %s − полёты %s − люди %s − аренда крыш %s − налог %s, итог %s" % [int(d["d"]), int(d["n"]), Life.fmt(int(d["pax"])), m(int(d["rev"])), m(int(d["cost"])), m(int(d["wage"])), m(int(d["rent"])), m(int(d["tax"])), m(int(d["profit"]))], 14,
			Color(0.7, 0.95, 0.7) if int(d["profit"]) >= 0 else Color(1.0, 0.6, 0.55))

var _heli_name := ""
var _from := {}                  # helicopter id -> the pad chosen for it

func _work(u: Dictionary) -> String:
	if bool(u["out"]):
		return Lang.t("летаете вы")
	match String(u["work"]):
		"": return Lang.t("без работы")
		"line": return "%s — %s" % [Lang.t(Rotor.pad_name(u["a"])), Lang.t(Rotor.pad_name(u["b"]))]
	return "%s: %s" % [Lang.t(String(Rotor.WORK[u["work"]])), Lang.t(Rotor.pad_name(u["a"]))]

func heli_shop() -> void:
	for t: String in Rotor.ORDER:
		var q: Dictionary = Rotor.TYPES[t]
		ui.section(String(VehicleCatalog.spec(t)["name"]))
		ui.info("%s • пассажиров %d • %d км/ч • пилотов %d" % [Lang.t(String(q["text"])), int(q["seats"]), roundi(float(q["v"]) * 3.6), int(q["crew"])], 14, GREY)
		ui.row("Купить", "", func() -> void: ui.act(Rotor.buy(t), "Вертолёт на базе: дайте ему работу"), m(Rotor.price(t)))

func pads() -> void:
	ui.info("Площадки аэропортов, больницы и ваших островов открыты всегда. Крыши небоскрёбов сдаются: чем их больше, тем больше частных заказов. Наверх ведёт лифт с улицы.", 15, GREY)
	for id: String in Rotor.pads():
		var p := Rotor.pad(id)
		if Rotor.ROOFS.has(id):
			var on_ := Rotor.open_pad(id)
			var r: Array = Rotor.ROOFS[id]
			ui.row(String(p["name"]), "Ваша • аренда %s в день" % m(int(r[3])) if on_ else "Аренда %s в день" % m(int(r[3])), func() -> void: ui.act(Rotor.rent_roof(id), "Площадка ваша" if not on_ else "Аренда закончена"), "✔" if on_ else m(int(r[2])), GREEN if on_ else Color(0.12, 0.13, 0.18))
			if on_:
				ui.button("Маршрут к лифту", func() -> void: ui.go_to(world.air.heli.street(id), String(p["name"])), DARK)
		else:
			ui.row(String(p["name"]), "", func() -> void: ui.go_to(world.air.heli.street(id) if String(p["kind"]) == "hosp" else p["pos"], String(p["name"])), "GPS")

func heli_look() -> void:
	var s := Rotor.st()
	_palette("Корпус", String(s["body"]), func(c: String) -> void: s["body"] = c)
	_palette("Второй цвет", String(s["line"]), func(c: String) -> void: s["line"] = c)
	ui.section("Название")
	var nm := [String(s["name"])]
	_field(nm[0], 18, func(t: String) -> void: nm[0] = t)
	ui.button("Сохранить название", func() -> void:
		var t2 := String(nm[0]).strip_edges()
		if t2.length() < 2:
			ui.act("Слишком короткое название.", "")
			return
		s["name"] = t2
		ui.act("", "Название изменено"), DARK)

func bird(id: int) -> void:
	var u := Rotor.unit(id)
	if u.is_empty():
		ui.info("Этого вертолёта больше нет.")
		return
	var spec := VehicleCatalog.spec(u["t"])
	ui.info("%s • %s" % [spec["name"], _work(u)], 17)
	ui.info("Налёт %.0f ч • заработал %s" % [float(u["hrs"]), m(int(u["sum"]))], 15, GREY)
	ui.gauge("Состояние", float(u["cond"]), 100, Color(0.5, 0.9, 0.55) if float(u["cond"]) > 40.0 else WARN, "%d %%" % int(float(u["cond"])))
	if float(u["cond"]) < 20.0:
		ui.info("Вертолёт не допущен к полётам: нужен ремонт.", 16, WARN)
	if Rotor.fix_cost(u) > 0:
		ui.row("Обслужить", "", func() -> void: ui.act(Rotor.fix(id), "Вертолёт обслужен"), m(Rotor.fix_cost(u)))
	if String(u["work"]) in ["line", "tour"]:
		ui.info("Рейсов в день: %d • заполнен на %d %%" % [Rotor.flights(u), roundi(Rotor.load_of(u) * 100.0)], 15)
	if String(u["work"]) != "":
		ui.button("Снять с работы", func() -> void: ui.act(Rotor.assign(id, ""), "Вертолёт свободен"), DARK)
	var open := Rotor.pads().keys().filter(func(p: String) -> bool: return Rotor.open_pad(p))
	var a := String(_from.get(id, u["a"] if String(u["a"]) != "" else open[0]))
	if not a in open:
		a = open[0]
	ui.section("Откуда")
	ui.row(Rotor.pad_name(a), "Нажмите, чтобы выбрать другую площадку", func() -> void:
		_from[id] = open[(open.find(a) + 1) % open.size()]
		ui.refresh(), "%d / %d" % [open.find(a) + 1, open.size()], Color(0.15, 0.35, 0.6))
	ui.section("Работа")
	for w: String in ["tour", "vip", "duty"]:
		var can: bool = w != "duty" or int(Rotor.TYPES[u["t"]]["duty"]) > 0
		var on_: bool = String(u["work"]) == w and String(u["a"]) == a
		var g := Rotor.guess_for(u, w, a) if can else 0
		ui.row(String(Rotor.WORK[w]), String({"tour": "Круг над городом и берегом для туристов", "vip": "Клиенты летят, куда захотят: больше крыш — больше заказов", "duty": "Город платит за готовность круглые сутки" if can else "Нужен вертолёт с лебёдкой: H145 или AW139"}[w]), func() -> void: ui.act(Rotor.assign(id, w, a), "Вертолёт взялся за работу"), ("✔ " if on_ else "") + m(g) if can else "", GREEN if on_ else Color(0.12, 0.13, 0.18), can)
	ui.section("Линия")
	for b: String in open:
		if b == a:
			continue
		var on2: bool = String(u["work"]) == "line" and (String(u["a"]) == a and String(u["b"]) == b or String(u["a"]) == b and String(u["b"]) == a)
		var g2 := Rotor.guess_for(u, "line", a, b)
		ui.row(Rotor.pad_name(b), "%s в пути • билет %s" % [PhoneData.time_text(float(Rotor.path(a, b, u["t"])["total"]) / 120.0), m(int(Rotor.fare(a, b) * float(Rotor.st()["k"])))], func() -> void: ui.act(Rotor.assign(id, "line", a, b), "Вертолёт вышел на линию"), ("✔ " if on2 else "") + m(g2), GREEN if on2 else Color(0.12, 0.13, 0.18))
	ui.button("Продать за %s" % m(Rotor.resale(u)), func() -> void:
		var e := Rotor.sell(id)
		if e == "":
			ui.back()
		ui.act(e, "Вертолёт продан"), RED)
