class_name PhoneAtelier
extends PhoneSky
## «Дизайнерская студия» in the app «Империя».

static var _it: PhoneAtelier

static func at(u: PhoneUI, w: GameWorld) -> PhoneAtelier:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneAtelier.new()
	_it.ui = u
	_it.world = w
	return _it

func _draw(kind: String, id := "") -> void:
	var w := world
	Late.of("AtelierPanel").draw_new(w, kind, id, func() -> void: w.hud.open_phone("firm", "atelier"))

func home() -> void:
	ui.info("Рисуйте технику своей марки: дизайн, размер, двигатель, материалы, комплектацию, цвета и логотип. Готовую модель строят и продают партнёры, а одну можно построить себе.", 16)
	if not AutoBrand.has_brand():
		ui.info("Сначала понадобится своя марка: студия предложит её создать.", 15, WARN)
	ui.section("Новая модель")
	for k: String in Atelier.KORDER:
		ui.button(String(Atelier.KINDS[k][0]), func() -> void: _draw(k), Color(0.45, 0.15, 0.28))
	var w := world
	ui.button("Автомобиль", func() -> void: CarStudio.open(w, "", "", func() -> void: w.hud.open_phone("firm", "atelier")), DARK)
	if Atelier.models().is_empty():
		return
	ui.section("Мои модели")
	ui.row("Доход в день", "Прибыль от продаж партнёров", Callable(), m(Atelier.net()), GREEN)
	for q: Dictionary in Atelier.models():
		var id := String(q["id"])
		ui.row("%s: %s" % [Lang.t(String(Atelier.KINDS[q["kind"]][0])), q["name"]], "%s • продано %d • в день %.1f" % [m(Atelier.price(q)), int(q["sold"]), Atelier.orders(q)] if bool(q["on"]) else "Не продаётся", func() -> void: ui.push(String(q["name"]), _one.bind(id)), m(Atelier.gain(q)))

func _one(id: String) -> void:
	var q := Atelier.model(id)
	if q.is_empty() or bool(q.get("gone", false)):
		return
	var s := VehicleCatalog.spec(id)
	ui.info("%s, %s" % [Lang.t(String(Atelier.KINDS[q["kind"]][0])), Lang.t(String(Atelier.style(q)[0]))], 20, Color.WHITE)
	ui.info("%d км/ч • %s кг • %.1f м • %s" % [Atelier.top_kmh(s), Life.fmt(int(s["mass"])), float(s["len"]), Lang.t(String(Atelier.ENGINES[q["engine"]][0]))], 16)
	ui.info("Продано: %d • в день: %.1f • прибыль в день: %s" % [int(q["sold"]), Atelier.orders(q), m(Atelier.gain(q))], 16, Color(0.6, 0.95, 0.7))
	ui.row("Построить себе", "Появится в вашей коллекции", func() -> void: ui.act(Atelier.build_one(id), "Готово! Смотрите в «Мои машины»."), m(Atelier.own_price(q)), GREEN)
	for rec: Dictionary in Game.owned_vehicles:
		if String(rec["model"]) == id and String(s["kind"]) in ["boat", "plane"]:
			ui.button("Сесть за штурвал", func() -> void:
				var e := Atelier.take(world, int(rec["id"]))
				if e != "":
					ui.toast(e, false), Color(0.15, 0.35, 0.6))
			break
	ui.button("Открыть чертёж", func() -> void: _draw(String(q["kind"]), id), DARK)
	ui.button("Остановить продажи" if bool(q["on"]) else "Снова продавать", func() -> void:
		q["on"] = not bool(q["on"])
		ui.refresh(), DARK)
