extends "res://scripts/core/natpark_test.gd"
## Tests of the control centre: --autotest=hq_…

const HQ := ["hq_num", "hq_ui"]

func _groups() -> Array:
	return HQ + (["hq_shots"] if mode == "hq_shots" else [])

func _empire() -> void:
	Game.money = 9000000000
	_brand()
	_ok(Ski.found("Склон"))
	_ok(Resort.found("Коралл"))
	_ok(Resort.build("stage"))
	_ok(NatPark.found("Туман"))
	_ok(Expo.found("Мир"))
	_ok(Robo.found("Искра"))
	_ok(Robo.add_line("tyre"))
	_ok(Robo.add_line("engine"))
	_ok(Robo.add_line("chip"))
	_ok(UnderCity.found("Глубина"))
	_ok(Manor.found("Сосны"))
	_made("moto", "sport", "Искра")

func _hq_num() -> void:
	Hq.daily()
	_check("empty", Hq.companies().is_empty() and Hq.alerts().is_empty() and Hq.days().is_empty() and Hq.tidy({"staff": true, "fix": true, "sell": true, "shows": true, "price": true}) == 0, "%d" % Hq.companies().size())
	_empire()
	var all := Hq.companies()
	for c: Dictionary in all:
		print("LINE %s | %s | staff %d now %d page %s" % [c["name"], c["group"], c["staff"], c["now"], c["page"]])
	_check("companies", all.size() == 7, str(all.size()))
	var s := 0
	for q: Array in Hq.parts():
		s += int(q[1])
	_check("parts_add_up", absi(s - Firm.worth()) < 5, "%d %d" % [s, Firm.worth()])
	Robo.lines()[0]["down"] = 3.0
	var a := Hq.alerts()
	_check("alerts", a.size() >= 4 and int(a[0][2]) >= 2, str(a))
	Robo.st()["stock"] = {"tyre": 1200.0}
	var fixed := Hq.tidy({"staff": true, "fix": true, "sell": true, "shows": true})
	_check("tidy", fixed >= 4 and float(Robo.lines()[0]["down"]) <= 0.0 and int(Robo.st()["men"]) == 3 and Expo.running(), "%d %s" % [fixed, Hq.st()["did"]])
	Ski.set_fee(145)
	Resort.set_room(390)
	_check("prices", Hq.tidy({"price": true}) >= 2 and int(Ski.st()["fee"]) < 120 and int(Resort.st()["room"]) < 300, "%d %d" % [int(Ski.st()["fee"]), int(Resort.st()["room"])])
	for d in 34:
		for h in 4:
			Ski.tick(6.0)
			Resort.tick(6.0)
			NatPark.tick(6.0)
			Expo.tick(6.0)
			Robo.tick(6.0)
			Atelier.tick(6.0)
		Game.day += 1
		Ski.daily()
		Resort.daily()
		NatPark.daily()
		Expo.daily()
		Robo.daily()
		Atelier.daily()
		if d == 2:
			Hq.hire_boss(true)
			for k: String in Hq.DORDER:
				Hq.set_duty(k, true)
		Hq.daily()
	_check("days", Hq.days().size() == 30, str(Hq.days().size()))
	var pl_ := 0
	for d2: Array in Hq.days():
		pl_ += int(d2[1])
	print("LINE a month brought %d, director did %s" % [pl_, Hq.st()["did"]])
	_check("month", pl_ > 1000000 and not (Hq.st()["did"] as Array).is_empty(), "")
	var f := Hq.flows()
	print("LINE flows %s" % f)
	_check("flows", int(f["tickets"]) > 0 and int(f["sales"]) > 0 and int(f["rent"]) > 0 and int(f["costs"]) > 0, "")
	var nm := String(Firm.rivals().keys()[0])
	var w0 := Firm.worth()
	_ok(Hq.buy_rival(nm))
	_check("bought", Hq.is_bought(nm) and Hq.buy_rival(nm) != "" and Firm.worth() < w0 and Hq.companies().size() == 8, "")
	var m0 := Game.funds()
	Hq.daily()
	_check("brings", int(Hq.st()["bought"][nm]["last"]) > 0 and Game.funds() > m0, "%d a day for %d: %d days" % [int(Hq.st()["bought"][nm]["last"]), Hq.rival_price(nm), Hq.rival_price(nm) / maxi(int(Hq.st()["bought"][nm]["last"]), 1)])
	Bank.st()["balance"] = 0
	Game.money = 10
	Hq.daily()
	_check("boss_unpaid", not bool(Hq.st()["boss"]) or Game.funds() > 0, "")
	_check("too_dear", Hq.buy_rival(String(Firm.rivals().keys()[1])) != "", "")
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", Hq.is_bought(nm) and Hq.days().size() == 30 and Hq.companies().size() == 8, "")
	Hq.daily()

func _hq_ui() -> void:
	_quiet()
	_empire()
	for d in 5:
		Game.day += 1
		Hq.daily()
	w.hud.open_phone("firm", "hq")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("home", ph.body.get_child_count() > 14, str(ph.body.get_child_count()))
	var me := PhoneHq.at(ph, w)
	for q: Array in [["all", me._all, 8], ["flows", me._flows, 8], ["parts", me._parts, 7], ["boss", me._boss, 8], ["rivals", me._rivals, 12]]:
		ph.push("x", q[1])
		await _secs(0.15)
		_check("page_" + String(q[0]), ph.body.get_child_count() >= int(q[2]), str(ph.body.get_child_count()))
		ph.back()
	for c: Dictionary in Hq.companies():
		var n := ph.stack.size()
		me._open(String(c["page"]))
		await _secs(0.1)
		_check("opens_" + String(c["page"]), ph.stack.size() == n + 1, str(ph.stack.size()))
		ph.back()
	w.hud._close_overlay()

func _hq_shots() -> void:
	Game.life["phone"]["dnd"] = true
	_empire()
	for d in 24:
		for h in 4:
			Ski.tick(6.0)
			Resort.tick(6.0)
			NatPark.tick(6.0)
			Robo.tick(6.0)
			Atelier.tick(6.0)
		Game.day += 1
		Ski.daily()
		Resort.daily()
		NatPark.daily()
		Robo.daily()
		Atelier.daily()
		Hq.daily()
	await _secs(6.0)
	w.hud.open_phone("firm", "hq")
	await _secs(0.6)
	await _shot("00_home")
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	var me := PhoneHq.at(ph, w)
	var i := 1
	for q: Callable in [me._all, me._flows, me._parts, me._boss, me._rivals]:
		ph.push("Центр управления", q)
		await _secs(0.4)
		await _shot("0%d_page" % i)
		ph.back()
		i += 1
