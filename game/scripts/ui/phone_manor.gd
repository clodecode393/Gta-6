class_name PhoneManor
extends PhoneSky
## «Умный дом» in the app «Империя».

static var _it: PhoneManor

static func at(u: PhoneUI, w: GameWorld) -> PhoneManor:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneManor.new()
	_it.ui = u
	_it.world = w
	return _it

func _put(k: String, v: Variant) -> void:
	Manor.put(k, v)
	ui.refresh()

func home() -> void:
	if not Manor.has():
		ui.info(m(Manor.PRICE), 32, UIStyle.MONEY)
		ui.info("Поместье у северной дороги, которое слушается телефона: ворота открываются сами, свет и шторы меняются по кнопке. Добавьте бассейн, террасу, кинозал, подземный гараж, камеры и охрану. И зовите гостей.", 16)
		var e := LineEdit.new()
		e.placeholder_text = "Название поместья"
		e.max_length = 20
		ui.body.add_child(e)
		ui.button("Купить особняк", func() -> void: ui.act(Manor.found(e.text), "Особняк ваш!"), GREEN)
	else:
		var s := Manor.st()
		ui.info("«%s» • содержание в день: %s" % [Manor.title(), m(Manor.upkeep())], 17)
		ui.gauge("Уют", Manor.comfort(), 100.0, GREEN, "%d %%" % Manor.comfort())
		ui.section("Управление домом")
		for k: String in Manor.LIGHTS:
			ui.button(("● " if String(s["light"]) == k else "") + Lang.t("Свет: %s") % Lang.t(String(Manor.LIGHTS[k][0])), func() -> void: _put("light", k), Color(0.35, 0.28, 0.1) if String(s["light"]) == k else DARK)
		ui.button("Поднять шторы" if bool(s["blinds"]) else "Опустить шторы", func() -> void: _put("blinds", not bool(s["blinds"])), DARK)
		ui.button("Выключить музыку" if bool(s["music"]) else "Включить музыку", func() -> void: _put("music", not bool(s["music"])), DARK)
		ui.button("Снять дом с охраны" if bool(s["locked"]) else "Поставить дом на охрану", func() -> void: _put("locked", not bool(s["locked"])), GREEN if bool(s["locked"]) else DARK)
		ui.row("Камеры", "Ворота, двор, бассейн, сад" if Manor.part("cams") else "Сначала поставьте видеонаблюдение", func() -> void: world.manor.cams(), "", DARK, Manor.part("cams"))
		ui.section("Гости")
		var p := Manor.party()
		if not p.is_empty():
			ui.info("Идёт: %s. Ещё %.1f ч. Поговорили с гостями: %d из %d." % [Lang.t(String(Manor.PARTIES[int(p["k"])][0])), float(p["left"]), (p["talk"] as Array).size(), int(Manor.PARTIES[int(p["k"])][2])], 16, Color(0.6, 0.95, 0.7))
		else:
			for i in Manor.PARTIES.size():
				var q: Array = Manor.PARTIES[i]
				ui.row(q[0], "Гостей: %d • %d ч" % [int(q[2]), int(q[3])], func() -> void: _invite(i), m(int(q[1])), Color(0.45, 0.15, 0.35))
		ui.section("Обустройство")
		for k2: String in Manor.ORDER:
			var r: Array = Manor.PARTS[k2]
			var on := Manor.part(k2)
			ui.row(r[0], "%s • %s в день" % [Lang.t(String(r[1])), m(int(r[3]))], func() -> void: ui.act(Manor.add(k2), "Готово"), "✓" if on else m(int(r[2])), GREEN if on else DARK, not on)
		ui.section("Интерьер")
		for k3: String in Manor.STYLES:
			var now := String(s["style"]) == k3
			ui.row(Manor.STYLES[k3][0], "Стены, пол и мебель", func() -> void: ui.act(Manor.restyle(k3), "Мастера закончили"), "✓" if now else m(Manor.STYLE_PRICE), GREEN if now else DARK, not now)
		if not (s["log"] as Array).is_empty():
			ui.section("Журнал охраны")
			for l: Dictionary in s["log"]:
				ui.info("День %d. %s" % [int(l["day"]), l["t"]], 14, GREY)
	ui.section("Дорога")
	ui.button("Маршрут к особняку", func() -> void: ui.go_to(world.manor.site() + Vector3(0, 0, -38), "Умный особняк"), DARK)

func _invite(i: int) -> void:
	var e := Manor.invite(i)
	ui.act(e, "Гости едут!")
	if e == "" and world.manor.inside() and world.manor.floor_ == "home":
		world.hud._close_overlay()
		world.manor._to("home")
