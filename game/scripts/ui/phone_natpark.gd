class_name PhoneNatPark
extends PhoneSky
## «Национальный парк» in the app «Империя».

static var _it: PhoneNatPark

static func at(u: PhoneUI, w: GameWorld) -> PhoneNatPark:
	if _it != null and is_instance_valid(_it.ui) and _it.ui == u:
		return _it
	_it = PhoneNatPark.new()
	_it.ui = u
	_it.world = w
	return _it

func home() -> void:
	if not NatPark.has():
		ui.info(m(NatPark.PRICE), 32, UIStyle.MONEY)
		ui.info("Остров Туманов: горы, лес, старые тайны и звери. Прокладывайте тропы, ставьте вышки и кемпинг, нанимайте лесников и продавайте билеты. И берегите тишину: звери её любят.", 16)
		var e := LineEdit.new()
		e.placeholder_text = "Название парка"
		e.max_length = 20
		ui.body.add_child(e)
		ui.button("Купить парк", func() -> void: ui.act(NatPark.found(e.text), "Парк ваш!"), GREEN)
	else:
		var s := NatPark.st()
		ui.info("«%s» • гостей в день: %s • известность %d" % [NatPark.title(), Life.fmt(int(NatPark.guests())), int(float(s["fame"]))], 17)
		ui.row("Доход в день", "Билеты %s + услуги %s − содержание %s" % [m(int(NatPark.tickets())), m(int(NatPark.more())), m(NatPark.upkeep())], Callable(), m(NatPark.net()), GREEN if NatPark.net() >= 0 else RED)
		ui.gauge("Покой природы", float(s["calm"]), 100.0, GREEN if float(s["calm"]) > 45.0 else RED, "%d %%" % int(float(s["calm"])))
		ui.info("Билет: $%d (гости ждут около $%d)" % [int(s["fee"]), int(NatPark.fair())], 18, Color.WHITE)
		ui.button("Дешевле на $2", func() -> void:
			NatPark.set_fee(int(s["fee"]) - 2)
			ui.refresh(), DARK)
		ui.button("Дороже на $2", func() -> void:
			NatPark.set_fee(int(s["fee"]) + 2)
			ui.refresh(), DARK)
		ui.section("Тропы")
		for t: String in NatPark.TORDER:
			var q: Array = NatPark.TRAILS[t]
			var on := NatPark.open(t)
			var b := float((s["best"] as Dictionary).get(t, 0.0))
			ui.row(q[0], "%s • %.1f км%s" % [Lang.t(String(q[1])), NatPark.length(t) / 1000.0, " • " + (Lang.t("ваше время %d:%02d") % [int(b) / 60, int(b) % 60]) if b > 0.0 else ""], func() -> void: ui.act(NatPark.lay(t), "Тропа открыта"), "✓" if on else m(int(q[2])), GREEN if on else DARK, not on)
		ui.section("Развитие")
		for p: String in NatPark.ORDER:
			var r: Array = NatPark.PARTS[p]
			var lv := NatPark.lv(p)
			var most := (r[2] as Array).size()
			ui.row(r[0], "%s • %s" % [Lang.t("уровень %d") % lv if lv > 0 else Lang.t("не построен"), Lang.t(String(r[1]))], func() -> void: ui.act(NatPark.build(p), "Готово"), m(int(r[2][lv])) if lv < most else "✓", DARK, lv < most)
		ui.section("Альбом зверей")
		for a: String in NatPark.BORDER:
			var got: bool = a in (s["photos"] as Array)
			ui.info("%s %s" % ["★" if got else "☆", Lang.t(String(NatPark.BEASTS[a][0])) if got else Lang.t("ещё не сфотографирован")], 16, Color(1.0, 0.85, 0.35) if got else GREY)
	ui.section("Дорога")
	ui.button("Катер на Остров Туманов — $%d" % 190, func() -> void:
		var e3 := world.city.can_travel() if not world.is_there(NatPark.ID) else "Вы уже на острове."
		if world.is_there(OwnCity.ID) and e3 == "Вы уже на острове.":
			e3 = ""
		if e3 != "" or not Game.spend(190, "Катер на остров"):
			ui.act(e3 if e3 != "" else "Не хватает денег", "")
			return
		world.hud._close_overlay()
		FirmTravel.go(world.natpark.pier(NatPark.ID), 0.8, "Катер прибыл на Остров Туманов"), DARK)
