class_name PhoneRegions
extends PhoneSky
## «Регионы» in the app «Империя».

static var _it: PhoneRegions

static func at(u: PhoneUI, w: GameWorld) -> PhoneRegions:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneRegions.new()
	_it.ui = u
	_it.world = w
	return _it

func home() -> void:
	var p := world.map_pos()
	var here := Regions.at(Vector2(p.x, p.z))
	ui.info("Пять больших краёв со своей природой и работой. Вы сейчас: %s." % Lang.t(String(Regions.LIST[here][0])), 16)
	ui.gauge("Найдено интересных мест", Regions.seen_all(), 30.0, Color(0.95, 0.8, 0.3), "%d / 30" % Regions.seen_all())
	for r: String in Regions.ORDER:
		var q: Array = Regions.LIST[r]
		ui.row(("★ " if r == here else "") + Lang.t(String(q[0])), "%s%s • мест %d из %d" % [Lang.t(String(Regions.LEVELS[Regions.lv(r)])), " • " + Lang.t("праздник!") if Regions.feast(r) else "", Regions.seen(r).size(), (Regions.PLACES[r] as Array).size()], func() -> void: ui.push(String(q[0]), _one.bind(r)), "+%d %%" % roundi((Regions.k(r) - 1.0) * 100.0), Color(String(q[4])).darkened(0.62))

func _one(r: String) -> void:
	var q: Array = Regions.LIST[r]
	ui.info(Lang.t(String(q[2])), 18, Color.WHITE)
	ui.info(Lang.t(String(q[1])), 15, GREY)
	var lv := Regions.lv(r)
	ui.gauge("Развитие: %s" % Lang.t(String(Regions.LEVELS[lv])), lv, 5.0, Color(String(q[4])), "%d / 5" % lv)
	ui.row("Вложить в регион", "Дороги, реклама, гостиницы: ваши предприятия здесь зарабатывают на 6 % больше", func() -> void: ui.act(Regions.develop(r), "Регион растёт!"), m(int(Regions.COST[lv])) if lv < 5 else "✓", GREEN, lv < 5)
	if Regions.feast(r):
		ui.info("Сейчас праздник: доходы здесь ещё на 25 % выше.", 16, Color(1.0, 0.85, 0.35))
	ui.button("Отправиться туда — $%d" % 450, func() -> void:
		var e := world.city.can_travel()
		if e == "Вы уже на острове.":
			e = ""
		if e != "" or not Game.spend(450, "Поездка в регион"):
			ui.act(e if e != "" else "Не хватает денег", "")
			return
		world.hud._close_overlay()
		FirmTravel.go(FirmTravel._ground(world.gen, _arrive(r)), 1.2, "Добро пожаловать: %s" % Lang.t(String(q[0]))), Color(0.15, 0.35, 0.6))
	ui.section("Интересные места")
	for i in (Regions.PLACES[r] as Array).size():
		var pl: Array = Regions.PLACES[r][i]
		var got := i in Regions.seen(r)
		var at_ := Vector3((pl[1] as Vector2).x, 0, (pl[1] as Vector2).y)
		ui.row(("★ " if got else "☆ ") + Lang.t(String(pl[0])), "Вы здесь были" if got else "Доберитесь туда сами", func() -> void: ui.go_to(FirmTravel._ground(world.gen, pl[1]), String(pl[0])), "%.1f км" % (Vector2(at_.x, at_.z).distance_to(Vector2(world.map_pos().x, world.map_pos().z)) / 1000.0), DARK)
	var l := Regions.mine(r)
	ui.section("Ваши предприятия здесь")
	if l.is_empty():
		ui.info("Пока нет.", 15, GREY)
	for c: Array in l:
		ui.info("%s: %s" % [c[0], m(int(c[1]))], 16, Color(0.7, 0.95, 0.7) if int(c[1]) >= 0 else Color(1.0, 0.6, 0.55))

## where one gets off: the pier of an island or the given place
func _arrive(r: String) -> Vector2:
	var isle: String = {"tropic": Resort.ID, "snow": Ski.ID, "port": OwnCity.ID}.get(r, "")
	if isle == "":
		return Regions.LIST[r][3]
	var q := IsleBuild.pier(world.gen, isle)
	return (q["p"] as Vector2) - (q["d"] as Vector2) * 18.0
