class_name PhoneEmpire
extends RefCounted
## The app «Автоимперия»: the player's own car make in the phone. Brand, models, drafts, prototypes; the pages about
## land, dealerships, the works and the underground car parks are in PhoneSites.

var ui: PhoneUI
var world: GameWorld
var sites: PhoneSites

static var _me: PhoneEmpire

static func open(u: PhoneUI, w: GameWorld) -> void:
	_me = PhoneEmpire.new()
	_me.ui = u
	_me.world = w
	_me.sites = PhoneSites.new(u, w)
	u.push("Автоимперия", _me._home)

## straight to one building: "site_<plot>"
static func open_page(arg: String) -> void:
	if _me != null and arg.begins_with("site_"):
		_me.sites.open_site(arg.substr(5))

static func plots() -> void:
	_me.ui.push("Участки", _me.sites._plots)

func _studio(id := "", page := "") -> void:
	var w := world
	CarStudio.open(w, id, page, func() -> void: w.hud.open_phone("empire"))

func _home() -> void:
	if not AutoBrand.has_brand():
		ui.info("Своя автомобильная марка: имя, логотип и машины, которые вы придумаете сами. Регистрация стоит $%s." % Life.fmt(AutoBrand.BRAND_FEE))
		ui.button("Придумать марку", func() -> void: _studio("", "brand"))
		ui.button("Просто посмотреть конструктор", func() -> void: _studio("", "body"), PhoneApps.DARK)
		sites.home_part()
		return
	var b := AutoBrand.brand()
	var lv := BrandLogo.new()
	lv.logo = b["logo"]
	lv.custom_minimum_size = Vector2(0, 110)
	ui.body.add_child(lv)
	ui.section(String(b["name"]))
	if String(b.get("slogan", "")) != "":
		ui.info("«%s»" % b["slogan"], 16)
	ui.gauge("Известность: " + AutoBrand.rep_text(), AutoBrand.rep(), 100.0, Color(0.95, 0.75, 0.2), "%d" % int(AutoBrand.rep()))
	var st := AutoBrand.st()
	ui.info("Продано машин: %d • выручка %s • расходы %s" % [int(st["sold"]), PhoneApps.m(int(st["income"])), PhoneApps.m(int(st["spent"]))], 16)
	ui.button("Новая модель", func() -> void: _studio())
	ui.button("Изменить марку и логотип", func() -> void: _studio("", "brand"), PhoneApps.DARK)
	sites.home_part()
	ui.section("Модели")
	if AutoBrand.models().is_empty():
		ui.info("Пока ни одной. Нарисуйте первую в конструкторе.")
	for m: Dictionary in AutoBrand.models():
		var id := String(m["id"])
		var s := VehicleCatalog.spec(id)
		ui.row(String(m["name"]) + ("" if not m.get("retired", false) else " (снята)"), "%s • %d л.с. • %d км/ч • $%s" % [AutoBrand.BODIES[m["body"]][0], int(m["hp"]), int(s["top"]), Life.fmt(int(s["price"]))],
			func() -> void: ui.push(String(m["name"]), _model.bind(id)))
	if not AutoBrand.drafts().is_empty():
		ui.section("Черновики")
		for d: Dictionary in AutoBrand.drafts():
			var did := String(d["id"])
			ui.row(String(d["name"]) if String(d["name"]) != "" else "Без имени", "%s • %d л.с." % [AutoBrand.BODIES[d["body"]][0], int(d["hp"])], func() -> void: ui.push("Черновик", _draft.bind(did)))

func _draft(id: String) -> void:
	if AutoBrand.draft(id).is_empty():
		ui.info("Этого черновика больше нет.")
		return
	ui.button("Продолжить работу", func() -> void: _studio(id))
	ui.button("Удалить черновик", func() -> void:
		AutoBrand.drop_draft(id)
		ui.back(), PhoneApps.RED)

func _model(id: String) -> void:
	var m := AutoBrand.model(id)
	if m.is_empty() or bool(m.get("gone", false)):
		ui.info("Этой модели больше нет.")
		return
	var s := VehicleCatalog.spec(id)
	var f := AutoBrand.figures(s)
	ui.info("%s • %s\n%d л.с. • %d км/ч • 0–100 за %.2f с\nТормозит со 100 за %d м • %d кг" % [AutoBrand.BODIES[m["body"]][0], AutoBrand.row(AutoBrand.EDITIONS, m["ed"])[1], int(s["hp"]), int(f["top"]), float(f["z100"]), roundi(f["brake"]), int(s["mass"])], 17)
	ui.info("Себестоимость $%s • цена $%s\nВыпущено %d%s • продано %d" % [Life.fmt(int(s["cost"])), Life.fmt(int(s["price"])), int(m["made"]), " из %d" % int(m["limit"]) if int(m["limit"]) > 0 else "", int(m["sold"])], 16)
	ui.button("Изменить в конструкторе", func() -> void: _studio(id))
	ui.row("Собрать прототип для себя", "Ручная сборка без завода, машина сразу у вас", func() -> void:
		ui.act(AutoBrand.build_prototype(id), "Прототип готов и ждёт у механика: приложение «Авто»"), "$" + Life.fmt(AutoBrand.prototype_cost(id)), PhoneApps.GREEN, AutoBrand.can_make(id))
	var off := bool(m.get("retired", false))
	ui.button("Вернуть в производство" if off else "Снять с производства", func() -> void:
		AutoBrand.retire(id, not off)
		ui.refresh(), PhoneApps.DARK if off else PhoneApps.RED)
	ui.button("Удалить модель…", func() -> void: ui.push("Удалить?", _delete.bind(id)), PhoneApps.RED)

func _delete(id: String) -> void:
	var m := AutoBrand.model(id)
	if m.is_empty() or bool(m.get("gone", false)):
		ui.info("Эта модель удалена.")
		return
	ui.info("Удалить «%s» из конструктора навсегда? Чертежи вернуть нельзя.\nУже выпущенные машины останутся у владельцев." % m["name"])
	ui.button("Да, удалить", func() -> void:
		AutoBrand.delete_model(id)
		ui.back()
		ui.back()
		ui.toast("Модель удалена"), PhoneApps.RED)
	ui.button("Нет, оставить", func() -> void: ui.back(), PhoneApps.DARK)
