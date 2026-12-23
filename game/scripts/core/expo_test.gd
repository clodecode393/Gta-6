extends "res://scripts/core/atelier_test.gd"
## Tests of the exhibition centre: --autotest=expo_…

const EXPO := ["expo_num", "expo_hall", "expo_ui"]

func _groups() -> Array:
	return EXPO + (["expo_shots"] if mode == "expo_shots" else [])

func _models() -> void:
	_brand()
	for q: Array in [["moto", "sport", "Искра", {"c1": "1d4ed8"}], ["bus", "coach", "Мост", {"c1": "0f766e"}], ["truck", "tank", "Титан", {"c1": "7c3aed"}], ["plane", "jet", "Крыло", {"c1": "f8fafc", "c2": "0369a1"}], ["yacht", "mega", "Королева", {"c1": "f8fafc", "c2": "1e3a8a"}], ["boat", "speed", "Стрела", {"c1": "dc2626"}]]:
		_made(q[0], q[1], q[2], q[3])
	var d := AutoBrand.new_design("coupe")
	d["name"] = "Комета-1"
	_ok(AutoBrand.save_model(d))

func _expo_num() -> void:
	_check("none", not Expo.has() and Expo.worth() == 0 and Expo.book().is_empty() and Expo.upkeep() == 0 and Expo.hype("x") == 1.0, "")
	Expo.tick(1.0)
	Expo.daily()
	Game.money = 1000
	Bank.st()["balance"] = 0
	_check("poor", Expo.found("Мир") != "" and not Expo.has(), "")
	Game.money = 2000000000
	_ok(Expo.found("Мир"))
	for k: String in ["auto", "air", "sea", "launch", "tech"]:
		_check("nothing_to_show_" + k, Expo.hold(k, 0, 20) != "", "")
	_models()
	_check("shown", Expo.shown("auto").size() == 4 and Expo.shown("air").size() == 1 and Expo.shown("sea").size() == 2 and Expo.shown("launch").size() == 7, "%d %d %d" % [Expo.shown("auto").size(), Expo.shown("air").size(), Expo.shown("sea").size()])
	_ok(Robo.found("Искра"))
	_check("no_star", Expo.hold("launch", 1, 20) != "", "")
	Expo.hire(6)
	for lv in 3:
		for k2: String in Expo.ORDER:
			var best := -999999999
			var at := []
			for ads in 4:
				var star := String(Expo.shown("launch")[0][0])
				for f in [0.6, 0.8, 1.0, 1.3]:
					Expo.st()["now"] = {}
					Expo.st()["fame"] = 40.0
					var fee := int(float(Expo.EVENTS[k2][5]) * f)
					_ok_quiet(Expo.hold(k2, ads, fee, star))
					var n: Dictionary = Expo.st()["now"]
					var got := (Expo.guests() * fee + Expo.stands()) * float(n["left"]) / 24.0 - int(n["cost"])
					if got > best:
						best = int(got)
						at = [ads, f, int(Expo.guests())]
			print("LINE level %d %s: best profit %d with ads %d, ticket x%.1f, %d guests a day" % [lv, k2, best, at[0], at[1], at[2]])
			_check("profit_%d_%s" % [lv, k2], best > (-120000 if lv == 0 else 0) and best < 3500000, "")
		Expo.st()["now"] = {}
		if lv < 2:
			_ok(Expo.enlarge())
	_check("biggest", Expo.enlarge() != "", "")
	Expo.st()["day"] = Expo._zero()
	Expo.st()["fame"] = 40.0
	var id := String(Atelier.models()[0]["id"])
	var o0 := Atelier.orders(Atelier.model(id))
	_ok(Expo.hold("launch", 2, 20, id))
	_check("one_at_a_time", Expo.hold("forum", 0, 100) != "", "")
	var g0 := Expo.guests()
	Expo.said(3)
	_check("speech_helps", Expo.guests() > g0 * 1.1, "%.0f -> %.0f" % [g0, Expo.guests()])
	for h in 20:
		Expo.tick(1.0)
	_check("over", not Expo.running() and Expo.hype(id) > 1.0 and Atelier.orders(Atelier.model(id)) > o0 * 1.4, "")
	var m0 := Game.funds()
	Expo.daily()
	_check("paid_out", Game.funds() > m0 + 50000, str(Game.funds() - m0))
	for h2 in 260:
		Expo.tick(1.0)
	_check("hype_ends", Expo.hype(id) == 1.0, "")
	var bef := [Expo.worth(), (Expo.st()["past"] as Array).size(), Expo.upkeep()]
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", bef == [Expo.worth(), (Expo.st()["past"] as Array).size(), Expo.upkeep()], str(bef))
	Expo.tick(1.0)

func _ok_quiet(e: String) -> void:
	if e != "":
		_check("ok", false, e)

func _expo_hall() -> void:
	_quiet()
	Game.money = 2000000000
	w.teleport(w.expo.door()[0], 0.0)
	await _secs(2.0)
	var lo := 99.0
	var hi := -99.0
	for x: float in [-26.0, 0.0, 30.0]:
		for z: float in [-24.0, 0.0, 24.0]:
			var y := w.gen.height_at(w.expo.site().x + x, w.expo.site().z + z)
			lo = minf(lo, y)
			hi = maxf(hi, y)
	_check("level_ground", hi - lo < 2.6, "%.1f … %.1f" % [lo, hi])
	var own := Rect2(w.expo.site().x - 27.0, w.expo.site().z - 25.0, 56.0, 50.0)
	for id: String in w.gen.plots:
		_check("not_on_plot", not own.intersects(w.gen.plots[id]["rect"]), id) if own.grow(200.0).intersects(w.gen.plots[id]["rect"]) else null
	w.teleport(w.expo.site() + Vector3(21.5, 0.9, 0), 0.0)
	await _secs(0.8)
	_check("for_sale", _prompt_text().contains("7 000 000"), _prompt_text())
	_ok(Expo.found("Мир"))
	_models()
	_ok(Expo.hold("auto", 1, 24))
	await _secs(1.2)
	_check("door", _prompt_text().contains("Войти"), _prompt_text())
	await _key_use()
	await _secs(1.5)
	_check("inside", w.expo.inside() and pl.is_on_floor() and w.expo._stages.size() == 4, "%s %d" % [pl.global_position, w.expo._stages.size()])
	var o := w.expo.origin()
	pl.global_position = o + Vector3(-ExpoWorld.dims().x + 5.0, 1.0, 2.0)
	await _secs(0.8)
	_check("stage", _prompt_text().contains("Выступить") and pl.is_on_floor(), _prompt_text())
	await _key_use()
	for q in 3:
		await _secs(0.4)
		var menu: MenuPanel = w.hud.menu
		_check("question", menu != null and is_instance_valid(menu), str(q))
		var right := Lang.t(String(w.expo._moods[q][1][0]))
		var hit := false
		for b: Button in menu.find_children("*", "Button", true, false):
			if b.text.contains(right) or b.text.contains(String(w.expo._moods[q][1][0])):
				b.pressed.emit()
				hit = true
				break
		_check("answer", hit, right)
	await _secs(0.8)
	_check("spoken", int(Expo.st()["now"]["talk"]) == 3 and not w.expo.busy_now(), str(Expo.st()["now"]["talk"]))
	Expo.st()["now"]["left"] = 0.01
	Expo.tick(0.1)
	await _secs(1.4)
	_check("hall_empty", w.expo.inside() and w.expo.root.is_inside_tree() and w.expo._stages.is_empty() and w.interactions.inside != null, "")
	pl.global_position = o + Vector3(ExpoWorld.dims().x - 1.6, 0.2, 0)
	await _secs(0.5)
	await _key_use()
	await _secs(1.5)
	_check("out", w.interactions.inside == null and not w.expo.inside() and pl.global_position.distance_to(w.expo.door()[0]) < 4.0, str(pl.global_position))

func _expo_ui() -> void:
	_quiet()
	Game.money = 2000000000
	w.hud.open_phone("firm", "expo")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("shop_page", ph.body.get_child_count() >= 5, str(ph.body.get_child_count()))
	_ok(Expo.found("Мир"))
	_models()
	w.hud.open_phone("firm", "expo")
	await _secs(0.4)
	ph = w.hud.overlay.get_child(0)
	_check("page", ph.body.get_child_count() > 14, str(ph.body.get_child_count()))
	var me := PhoneExpo.at(ph, w)
	for k: String in Expo.ORDER:
		ph.push("x", me._plan.bind(k))
		await _secs(0.1)
		_check("plan_" + k, ph.body.get_child_count() >= 5, str(ph.body.get_child_count()))
		ph.back()
	ph.push("x", me._plan.bind("forum"))
	me._go("forum")
	await _secs(0.2)
	_check("runs", Expo.running() and ph.body.get_child_count() > 8, "")
	w.hud._close_overlay()

func _expo_shots() -> void:
	Game.time_hours = 12.0
	Game.life["phone"]["dnd"] = true
	Game.money = 2000000000
	w.teleport(w.expo.door()[0], 0.0)
	await _secs(1.5)
	_ok(Expo.found("Мир техники"))
	_models()
	_ok(Expo.hold("auto", 1, 24))
	await _secs(1.5)
	var c := w.expo.site()
	await _view("00_out", c + Vector3(62, 14, 34), c + Vector3(10, 5, 0), 65.0)
	await w.expo.go()
	await _secs(1.0)
	var o := w.expo.origin()
	await _view("01_hall", o + Vector3(26, 6.5, 0), o + Vector3(-10, 1.0, 0), 80.0)
	await _view("02_stand", o + Vector3(8, 2.4, 1.0), o + Vector3(16, 1.0, -11), 70.0)
	Expo.st()["now"] = {}
	_ok(Expo.hold("sea", 1, 30))
	await _secs(1.5)
	await _view("03_sea", o + Vector3(24, 5.0, 3), o + Vector3(6, 1.0, -4), 80.0)
	Expo.st()["now"] = {}
	_ok(Robo.found("Искра"))
	_ok(Expo.hold("tech", 1, 30))
	await _secs(1.5)
	await _view("04_tech", o + Vector3(24, 5.0, -3), o + Vector3(6, 1.0, 5), 80.0)
	pl.global_position = o + Vector3(-ExpoWorld.dims().x + 5.0, 1.0, 1.4)
	await _secs(0.6)
	await _key_use()
	await _secs(0.8)
	await _shot("05_speech")
