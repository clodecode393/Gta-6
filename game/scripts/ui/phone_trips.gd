class_name PhoneTrips
extends PhoneSky
## Two apps of the phone: «Поездки» (taxi, flights, trains, ships, buses, the metro; every ticket in one place) and
## «Камера» with the gallery.

static var _it: PhoneTrips

static func at(u: PhoneUI, w: GameWorld) -> PhoneTrips:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneTrips.new()
	_it.ui = u
	_it.world = w
	return _it

func home() -> void:
	var p := world.map_pos()
	var mine := _tickets()
	if not mine.is_empty():
		ui.section("Мои билеты")
		for t: Array in mine:
			ui.row(t[0], t[1], t[2], "", Color(0.12, 0.38, 0.3))
	ui.section("Прямо сейчас")
	ui.row("Такси", "Довезёт до метки на карте", func() -> void: world.hud._phone_taxi(), "", Color(0.5, 0.4, 0.06))
	ui.row("Роботакси", Late.of("PhoneStreets").at(ui, world)._cab_text(), func() -> void: ui.push("Роботакси", Late.of("PhoneStreets").at(ui, world).cab_page), "", Color(0.1, 0.35, 0.45))
	ui.section("Расписание и билеты")
	var id := Air.nearest(p)
	var fl := Air.board(id, Air.now(), 1)
	ui.row("Самолёты", "Из аэропорта %s: %s" % [Lang.t(String(Air.PORT_NAME[id])), "%s, %s" % [Air.clock(float(fl[0]["t0"])), Lang.t(String(Air.PORT_NAME[fl[0]["to"]]))] if not fl.is_empty() else "—"], func() -> void: ui.push("Самолёты", flights), "", Color(0.15, 0.3, 0.5))
	ui.row("Скоростные поезда", "Три вокзала, поезд каждые несколько минут", func() -> void: ui.push("Скоростные поезда", Late.of("PhoneRail").at(ui, world).board), "", Color(0.4, 0.15, 0.2))
	ui.row("Паромы и круизы", "Пять портов", func() -> void: ui.push("Паромы и круизы", Late.of("PhoneSea").at(ui, world).board), "", Color(0.08, 0.35, 0.42))
	ui.row("Автобусы", "Когда придёт и куда едет", func() -> void: ui.push("Остановки", Late.of("PhoneStreets").at(ui, world).stops_page), "", Color(0.15, 0.38, 0.2))
	ui.row("Метро", "Ближайшая станция: %s" % _near_metro()[0], func() -> void: ui.push("Метро", metro), "", Color(0.35, 0.25, 0.45))

## every ticket there is: [[what, when, tap]…]
func _tickets() -> Array:
	var out := []
	for t: Dictionary in Air.tickets():
		if not String(t.get("state", "")) in ["done", "void"]:
			var f := Air.by_key(String(t["key"])) if t.has("key") else {}
			out.append([Lang.t("Самолёт: %s") % (Air.title(f) if not f.is_empty() else String(t.get("no", ""))), "%s, %s" % [Air.day_text(int(float(f["t0"]) / 24.0)), Air.clock(float(f["t0"]))] if not f.is_empty() else "", func() -> void: AirPanel.open(world, Air.nearest(world.map_pos()), "mine", {}, true)])
	for t2: Dictionary in Rail.tickets():
		out.append([Lang.t("Поезд: %s") % ("%s — %s" % [Rail.station(int(t2["a"])), Rail.station(int(t2["b"]))]), "Действует сегодня", func() -> void: ui.push("Скоростные поезда", Late.of("PhoneRail").at(ui, world).board)])
	for t3: Dictionary in Sea.tickets():
		out.append([Lang.t("Корабль: %s") % ("%s — %s" % [Late.of("PhoneSea").pn(String(t3["from"])), Late.of("PhoneSea").pn(String(t3["to"]))]), "Посадка в порту", func() -> void: ui.push("Билет", Late.of("PhoneSea").at(ui, world).ticket.bind(t3))])
	return out

var _port_of := "?"
func flights() -> void:
	var ports: Array = Air.PORT_NAME.keys()
	if _port_of == "?":
		_port_of = Air.nearest(world.map_pos())
	ui.row("Из аэропорта: %s" % Lang.t(String(Air.PORT_NAME[_port_of])), "Нажмите, чтобы выбрать другой аэропорт", func() -> void:
		_port_of = ports[(ports.find(_port_of) + 1) % ports.size()]
		ui.refresh(), "%d / %d" % [ports.find(_port_of) + 1, ports.size()], Color(0.15, 0.35, 0.6))
	for f: Dictionary in Air.board(_port_of, Air.now(), 9):
		var s: Array = Air.status(f)
		ui.row("%s  %s" % [Air.clock(float(f["t0"])), Lang.t(String(Air.PORT_NAME[f["to"]]))], "%s • %s • от %s" % [f["no"], Lang.t(String(s[0])), m(Air.fare(f, "eco"))], func() -> void: AirPanel.open(world, _port_of, "buy", {}, true), Air.day_text(int(float(f["t0"]) / 24.0)), DARK)
	ui.button("Купить билет", func() -> void: AirPanel.open(world, _port_of, "buy", {}, true), GREEN)

## [name, place, metres] of the metro station that is nearest
func _near_metro() -> Array:
	var p := world.map_pos()
	var best := ["—", Vector2.ZERO, 1e9]
	for l: Array in WorldGen.METRO_LINES:
		for s: Array in l[2]:
			var d := Vector2(p.x, p.z).distance_to(s[1])
			if d < float(best[2]):
				best = [Lang.t(String(s[0])), s[1], d]
	return best

func metro() -> void:
	for l: Array in WorldGen.METRO_LINES:
		ui.section(String(l[0]))
		for s: Array in l[2]:
			var d := Vector2(world.map_pos().x, world.map_pos().z).distance_to(s[1])
			ui.row(s[0], "Нажмите, чтобы проложить маршрут", func() -> void: ui.go_to(FirmTravel._ground(world.gen, s[1]), String(s[0])), "%.1f км" % (d / 1000.0), (l[1] as Color).darkened(0.62))

# ------------------------------------------------------------------ the camera
func camera() -> void:
	ui.button("Открыть камеру", func() -> void:
		var e := PhotoMode.can(world)
		if e != "":
			ui.toast(e, false)
			return
		PhotoMode.open(world), GREEN)
	ui.info("Снимайте интересные места: журнал платит $1 500 за каждое новое. Снято: %d из 30." % PhotoMode.shot().size(), 15, GREY)
	var l := PhotoMode.list()
	if l.is_empty():
		ui.info("Здесь появятся ваши снимки.", 16)
		return
	ui.info("Снимков: %d. Они лежат в папке photos рядом с игрой." % l.size(), 14, GREY)
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.body.add_child(g)
	for i in mini(l.size(), 24):
		var b := TextureButton.new()
		b.texture_normal = _pic(l[i], 240)
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
		b.custom_minimum_size = Vector2(0, 104)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: ui.push("Снимок", photo.bind(i)))
		g.add_child(b)

static func _pic(q: Dictionary, w: int) -> Texture2D:
	var path := PhotoMode.dir() + String(q["f"])
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load(path) != OK or img.is_empty():
		return null
	img.resize(w, maxi(int(float(w) * img.get_height() / img.get_width()), 1), Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)

func photo(i: int) -> void:
	var l := PhotoMode.list()
	if i >= l.size():
		return
	var q: Dictionary = l[i]
	var t := _pic(q, 640)
	if t != null:
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.custom_minimum_size = Vector2(0, 250)
		ui.body.add_child(r)
	else:
		ui.info("Файла снимка больше нет.")
	ui.info("%s • день %d, %s" % [Lang.t(String(q["p"])), int(q["d"]), Air.clock(float(q["h"]))], 16)
	ui.button("Убрать из телефона", func() -> void:
		l.remove_at(i)
		ui.back(), RED)
