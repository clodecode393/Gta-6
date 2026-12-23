extends "res://scripts/core/manor_test.gd"
## Tests of the resort: --autotest=resort_…

const RESORT := ["resort_num", "resort_walk", "resort_ui"]

func _groups() -> Array:
	return RESORT + (["resort_shots"] if mode == "resort_shots" else [])

func _resort_all(lv := 3) -> void:
	for p: String in Resort.ORDER:
		while Resort.lv(p) < lv:
			_ok(Resort.build(p))

func _resort_num() -> void:
	_check("none", not Resort.has() and Resort.worth() == 0 and Resort.book().is_empty() and Resort.upkeep() == 0 and Resort.guests() == 0.0, "")
	Resort.tick(1.0)
	Resort.daily()
	Game.money = 1000
	Bank.st()["balance"] = 0
	_check("poor", Resort.found("Коралл") != "" and not Resort.has(), "")
	Game.money = 2000000000
	_ok(Resort.found("Коралл"))
	print("LINE start: guests %d, net %d of %d" % [int(Resort.guests()), Resort.net(), int(Resort.st()["paid"])])
	_check("start_pays", Resort.net() > 0, str(Resort.net()))
	_check("no_stage", Resort.hold_show(0) != "", "")
	_resort_all()
	_check("best", Resort.build("hotel") != "", "")
	for h in 700:
		Resort.tick(1.0)
	var top := 0
	var at_ := 0
	for r in range(30, 401, 10):
		Resort.set_room(r)
		if Resort.net() > top:
			top = Resort.net()
			at_ = r
	Resort.set_room(at_)
	var days := int(Resort.st()["paid"]) / maxi(top, 1)
	print("LINE all: room %d (fair %d), guests %d, rooms %d of %d, net %d, paid %d: %d days" % [at_, int(Resort.fair()), int(Resort.guests()), int(Resort.sleepers() * 0.5), Resort.rooms(), top, int(Resort.st()["paid"]), days])
	_check("price_matters", at_ > 60 and at_ < 390, str(at_))
	_check("pays_back", days > 70 and days < 230, str(days))
	Resort.st()["day"] = Resort._zero()
	var f0 := float(Resort.st()["fame"])
	for k in 3:
		Resort.st()["show"] = -99
		Resort.st()["day"] = Resort._zero()
		_ok(Resort.hold_show(k))
		var got := int(float(Resort.st()["day"]["show"]))
		print("LINE show %d: %d for %d" % [k, got, int(Resort.STARS[k][1])])
		_check("show_%d" % k, got > int(Resort.STARS[k][1]) and got < int(Resort.STARS[k][1]) * 5, "")
	_check("show_rest", Resort.hold_show(0) != "" and Resort.show_today() and float(Resort.st()["fame"]) >= f0, "")
	Resort.tick(24.0)
	var m0 := Game.funds()
	Resort.daily()
	_check("paid_out", Game.funds() > m0 + 100000, str(Game.funds() - m0))
	var bef := [Resort.worth(), Resort.rooms(), int(Resort.guests())]
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", bef == [Resort.worth(), Resort.rooms(), int(Resort.guests())], str(bef))

func _to_isle(isle: String, s: OpenSite) -> void:
	_quiet()
	Game.money = 2000000000
	FirmTravel.go(s.pier(isle), 0.8, "")
	for i in 60:
		await _secs(0.5)
		if w.is_there(isle) and not s.up.is_empty():
			break
	await _secs(1.0)

func _resort_walk() -> void:
	await _to_isle(Resort.ID, w.resort)
	_check("there", w.is_there(Resort.ID), str(pl.global_position))
	_check("boat", _prompt_text().contains("Катер"), _prompt_text())
	w.teleport(w.resort.at(Vector2(0, 91.5), 0.4), 0.0)
	await _secs(1.0)
	_check("for_sale", _prompt_text().contains("12 000 000"), _prompt_text())
	_ok(Resort.found("Коралл"))
	_resort_all()
	_ok(Resort.hold_show(1))
	await _secs(1.5)
	for q: Array in [["board", Vector2(0, 91), "Управление"], ["sleep", Vector2(-95, -36), "отдохнуть"], ["swim", Vector2(-31, -26), "горки"], ["show", Vector2(100, -56), "концерт"], ["film", Vector2(75, 70), "звёздами"], ["eat", Vector2(-100, 29), "Пообедать"], ["shop", Vector2(18, 23), "сувенир"], ["wheel", Vector2(104, 11), "Колесо"]]:
		w.teleport(w.resort.at(q[1], 0.9), 0.0)
		await _secs(0.9)
		_check("at_" + String(q[0]), _prompt_text().contains(q[2]) and pl.is_on_floor(), "%s %s" % [_prompt_text(), pl.global_position])
	await _key_use()
	await _secs(6.0)
	_check("on_the_wheel", pl.ride != null and pl.global_position.y > w.resort.at(Vector2.ZERO).y + 1.0, str(pl.global_position.y))
	await _key_use()
	await _secs(0.8)
	_check("off_the_wheel", pl.ride == null and pl.is_on_floor(), str(pl.global_position))
	w.teleport(w.resort.at(Vector2(100, -56), 0.9), 0.0)
	await _secs(0.9)
	await _key_use()
	await _secs(1.0)
	_check("watches", pl.ride != null, "")
	await _key_use()
	await _secs(0.8)
	w.teleport(w.resort.pier(Resort.ID) + Vector3(9, 0.6, -6), 0.0)
	await _secs(0.9)
	_check("tour_prompt", _prompt_text().contains("Экскурсия"), _prompt_text())
	await _key_use()
	await _secs(2.0)
	var far := 0.0
	var low := 0.0
	for i in 95:
		await _secs(1.0)
		if pl.ride == null:
			break
		far = maxf(far, pl.global_position.distance_to(w.resort.pier(Resort.ID)))
		low = maxf(low, w.gen.height_at(pl.global_position.x, pl.global_position.z))
	_check("tour", far > 700.0 and pl.ride == null and pl.global_position.distance_to(w.resort.pier(Resort.ID)) < 6.0 and low <= 0.0, "%.0f m away, ground %.1f" % [far, low])

func _resort_ui() -> void:
	_quiet()
	Game.money = 2000000000
	w.hud.open_phone("firm", "resort")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("shop_page", ph.body.get_child_count() >= 5, "")
	_ok(Resort.found("Коралл"))
	_ok(Resort.build("stage"))
	w.hud.open_phone("firm", "resort")
	await _secs(0.4)
	ph = w.hud.overlay.get_child(0)
	_check("page", ph.body.get_child_count() > 20, str(ph.body.get_child_count()))
	w.hud._close_overlay()

func _resort_shots() -> void:
	Game.time_hours = 15.0
	Game.life["phone"]["dnd"] = true
	await _to_isle(Resort.ID, w.resort)
	_ok(Resort.found("Коралл"))
	_resort_all()
	_ok(Resort.hold_show(2))
	await _secs(2.0)
	await _view("00_all", w.resort.at(Vector2(60, 230), 60.0), w.resort.at(Vector2(0, -10), 6.0), 75.0)
	await _view("01_pools", w.resort.at(Vector2(-60, 8), 14.0), w.resort.at(Vector2(0, -30), 1.0), 75.0)
	await _view("02_stage", w.resort.at(Vector2(80, -30), 6.0), w.resort.at(Vector2(102, -70), 4.0), 75.0)
	await _view("03_wheel", w.resort.at(Vector2(60, 50), 9.0), w.resort.at(Vector2(100, 10), 12.0), 80.0)
	await _view("04_cafe", w.resort.at(Vector2(-50, 52), 5.0), w.resort.at(Vector2(-84, 22), 2.0), 75.0)
	Game.time_hours = 21.5
	await _secs(1.0)
	await _view("05_night", w.resort.at(Vector2(20, 120), 30.0), w.resort.at(Vector2(20, -20), 8.0), 80.0)
