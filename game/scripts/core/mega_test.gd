extends "res://scripts/core/energo_test.gd"
## Skyscrapers, the corporation, the changing city, the camera and the trips app: --autotest=mega_…

const MEGA := ["mega_tower", "mega_corp", "mega_grow", "mega_ui", "mega_walk", "mega_fest", "mega_photo"]

func _groups() -> Array:
	return MEGA + ([mode] if mode.begins_with("mega_shots") else [])

const BIG := {"flat": 6, "office": 6, "pent": 1, "shops": 1, "deck": 1, "garage": 1}

func _tower_on(id: String, parts := {}) -> Dictionary:
	Land.st()[id] = {"kind": "", "land_paid": 0, "since": 1}
	var b := Firm.new_building("tower", "Вертикаль")
	if not parts.is_empty():
		b["parts"] = parts.duplicate()
	b["staff"] = Firm.need(b)
	Land.build(id, b)
	return Land.site(id)

func _mega_tower() -> void:
	Game.money = 2000000000
	Land.st()["down"] = {"kind": "", "land_paid": 0, "since": 1}
	_check("fits", "tower" in Firm.kinds_for("down"), "")
	_ok(Firm.build("down", Firm.new_building("tower")))
	var b := Land.site("down")
	print("LINE small: cost %d, est %d, want %.0f cap %d" % [Firm.cost(b), Firm.estimate("down"), Firm.want("down", b), Firm.cap(b)])
	_check("pays", Firm.estimate("down") > 0, str(Firm.estimate("down")))
	while Firm.add("down", "office") == "":
		pass
	while Firm.add("down", "flat") == "":
		pass
	for p: String in ["pent", "shops", "deck", "garage"]:
		_ok(Firm.add("down", p))
	b["rep"] = 80.0
	print("LINE big: cost %d, est %d, want %.0f cap %d, floors %d, high %.0f" % [Firm.cost(b), Firm.estimate("down"), Firm.want("down", b), Firm.cap(b), Tower.floors(b), Tower.height(b)])
	var days := float(Firm.cost(b)) / maxf(Firm.estimate("down"), 1.0)
	_check("pays_back", days > 40.0 and days < 260.0, "%d days" % int(days))
	_check("floors", Tower.floors(b) == 61, str(Tower.floors(b)))
	var e0 := Firm.estimate("down")
	for i in 60:
		Tower.daily(b)
	_check("wears", Tower.cond(b) < 40.0 and Firm.estimate("down") < e0, "%.0f" % Tower.cond(b))
	_ok(Tower.repair("down"))
	_check("repaired", Tower.cond(b) == 100.0 and Tower.repair("down") != "", "")
	_ok(Tower.set_style("down", "lux"))
	_check("style", Firm.estimate("down") > e0, "%d > %d" % [Firm.estimate("down"), e0])
	while Firm.remove("down", "office") == "":
		pass
	while Firm.remove("down", "flat") == "":
		pass
	_check("last_stays", Firm.part(b, "flat") + Firm.part(b, "office") == 1, "")
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", Tower.style(Land.site("down")) == "lux" and Firm.estimate("down") != 0, "")
	# the poorest place
	_tower_on("seco2")
	print("LINE desert: est %d" % Firm.estimate("seco2"))

func _mega_corp() -> void:
	Game.money = 2000000000
	_check("alone", Corp.found("Мирадо Групп") != "" and Corp.boost("want") == 0.0 and Corp.worth() == 0, "")
	_ok(Robo.found("Искра"))
	_ok(Energo.found("Свет"))
	_tower_on("down", BIG)
	_ok(Corp.found("Мирадо Групп"))
	_check("no_branch", Corp.open("norvik") != "", "")
	var w0 := Firm.want("down", Land.site("down"))
	var u0 := Firm.upkeep("down", Land.site("down"))
	var r0 := Hq.rival_price("Кейн Холдинг")
	for d: String in Corp.DORDER:
		while Corp.grow(d) == "":
			pass
	_check("full", Corp.dep("mark") == 3 and Corp.far_room() == 9, "")
	_ok(Corp.set_hq("down"))
	_check("helps", Firm.want("down", Land.site("down")) > w0 * 1.15 and Firm.upkeep("down", Land.site("down")) < u0 and Hq.rival_price("Кейн Холдинг") < r0, "%.0f>%.0f %d<%d" % [Firm.want("down", Land.site("down")), w0, Firm.upkeep("down", Land.site("down")), u0])
	_check("hq_floor", Corp.lives_in(Land.site("down")), "")
	for c: String in Corp.PORDER:
		while Corp.open(c) == "":
			pass
	print("LINE all branches: %d a day - %d, paid %d" % [int(Corp.income()), Corp.upkeep(), int(Corp.st()["paid"])])
	var days := float(Corp.st()["paid"]) / maxf(Corp.net(), 1.0)
	_check("pays_back", days > 40.0 and days < 300.0, "%d days" % int(days))
	var got := int(Corp.st()["total"])
	for i in 30:
		Corp.tick(24.0)
		Corp.daily()
		Game.day += 1
	_check("month", int(Corp.st()["total"]) > got and Corp.market("rashid") >= 0.45, "%d" % int(Corp.st()["total"]))
	_ok(Corp.close("west"))
	_check("closed", Corp.far("west") == 0 and Corp.close("west") != "", "")
	Corp.set_logo("sign", "crown")
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", Corp.dep("sci") == 3 and Corp.far("tokai") == 3 and String(Corp.logo()["sign"]) == "crown" and Corp.hq() == "down" and Corp.lives_in(Land.site("down")), "")
	Land.demolish("down")
	_check("hq_gone", Corp.hq() == "" and Corp.power() == 1.0, "")

func _mega_grow() -> void:
	seed(11)
	Game.money = 2000000000
	_check("free", CityGrow.vacant().size() > 25, str(CityGrow.vacant().size()))
	var fests := 0
	for i in 90:
		Game.day += 1
		var had := not CityGrow.fest().is_empty()
		CityGrow.daily()
		if not had and not CityGrow.fest().is_empty():
			fests += 1
	var works := CityGrow.works()
	print("LINE after 90 days: %d houses, %d festivals, %d free plots: %s" % [works.size(), fests, CityGrow.vacant().size(), works.map(func(q: Array) -> String: return "%s %s %.2f" % [q[0], q[1]["b"]["kind"], q[2]])])
	_check("grows", works.size() >= 5 and works.size() <= CityGrow.MOST, "")
	_check("keeps", CityGrow.vacant().size() >= CityGrow.KEEP, "")
	_check("parties", fests >= 5, str(fests))
	var done := works.filter(func(q: Array) -> bool: return float(q[2]) >= 1.0)
	var id := String(done[0][0])
	var cost := Land.price(id)
	_check("dear", cost > int(Land.row(id)[4]) and String(Land.offer(id)["kind"]) != "", str(cost))
	var m0 := Game.money + int(Bank.balance())
	_ok(Land.buy(id))
	_check("bought", Firm.is_kind(Land.kind_of(id)) and absi(m0 - Game.money - int(Bank.balance()) - cost) < 60000 and Firm.estimate(id) != 0, "%s %d" % [Land.kind_of(id), Firm.estimate(id)])
	CityGrow.daily()
	_check("off_the_list", CityGrow.site(id).is_empty(), "")
	var f := String(CityGrow.vacant()[0])
	_ok("" if CityGrow.start(f, "tower") else "no start")
	Game.day += 2
	_check("busy", CityGrow.busy(f) and Land.buy(f) != "" and Land.offer(f).is_empty(), "")
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", CityGrow.busy(f), "")

func _mega_ui() -> void:
	Game.money = 2000000000
	_quiet()
	w.hud.open_phone("firm", "corp")
	await _secs(0.3)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("offer", ph.body.get_child_count() >= 5, "")
	_ok(Robo.found("Искра"))
	_ok(Energo.found("Свет"))
	_tower_on("down", BIG)
	_ok(Corp.found("Мирадо Групп"))
	_ok(Corp.grow("int"))
	_ok(Corp.open("luna"))
	ph.refresh()
	await _secs(0.3)
	_check("home", ph.body.get_child_count() > 22, str(ph.body.get_child_count()))
	var me := PhoneCorp.at(ph, w)
	for q: Array in [["brand", me.brand, 9], ["branch", me.branch.bind("luna"), 5], ["cut", me.cut, 1]]:
		ph.push("x", q[1])
		await _secs(0.2)
		_check("page_" + String(q[0]), ph.body.get_child_count() >= int(q[2]), str(ph.body.get_child_count()))
		ph.back()
	w.hud._close_overlay()
	w.hud.open_phone("firm", "site_down")
	await _secs(0.3)
	ph = w.hud.overlay.get_child(0)
	_check("tower_page", ph.body.get_child_count() > 12, str(ph.body.get_child_count()))
	ph.push("x", PhoneMore.on(ph, w).styles.bind("down"))
	await _secs(0.2)
	_check("styles", ph.body.get_child_count() >= 5, "")
	w.hud._close_overlay()
	CityGrow.start("mid4", "tower")
	CityGrow.hold("music", "mid")
	w.hud.open_phone("city")
	await _secs(0.4)
	w.hud._close_overlay()
	w.hud.open_phone("trips")
	await _secs(0.4)
	ph = w.hud.overlay.get_child(0)
	_check("trips", ph.body.get_child_count() >= 9, str(ph.body.get_child_count()))
	var tr := PhoneTrips.at(ph, w)
	for q2: Array in [["flights", tr.flights, 9], ["metro", tr.metro, 8]]:
		ph.push("x", q2[1])
		await _secs(0.3)
		_check("page_" + String(q2[0]), ph.body.get_child_count() >= int(q2[2]), str(ph.body.get_child_count()))
		ph.back()
	w.hud._close_overlay()
	w.hud.open_phone("camera")
	await _secs(0.3)
	w.hud._close_overlay()

func _ride_to(name_: String) -> bool:
	await _key_use()
	await _secs(0.6)
	if not is_instance_valid(w.hud.menu):
		return false
	for i in w.hud.menu.items.size():
		if String(w.hud.menu.items[i]["text"]) == name_:
			(w.hud.menu.items[i]["act"] as Callable).call()
			await _secs(1.5)
			return true
	return false

func _mega_walk() -> void:
	_quiet()
	Game.money = 2000000000
	Game.time_hours = 14.0
	_ok(Robo.found("Искра"))
	_ok(Energo.found("Свет"))
	_tower_on("down", BIG)
	_ok(Corp.found("Мирадо Групп"))
	for d: String in Corp.DORDER:
		_ok(Corp.grow(d))
	_ok(Corp.set_hq("down"))
	var fr := Land.frame("down")
	var hd := float(Land.place("down")["d"]) * 0.5
	w.teleport(fr * Vector3(0, 0.6, hd - 6.0), fr.basis.get_euler().y)
	w.empire.rebuild_now("down")
	await _secs(2.0)
	# in through the door on foot
	pl.yaw = fr.basis.get_euler().y
	Input.action_press("move_forward")
	for i in 50:
		await _secs(0.4)
		if (fr.affine_inverse() * pl.global_position).z < -hd + 24.0:
			break
	Input.action_release("move_forward")
	var q := fr.affine_inverse() * pl.global_position
	_check("walked_in", q.z < -hd + 25.0 and absf(q.x) < 3.0, str(q))
	w.teleport(fr * Vector3(7.6, 0.5, -hd + 10.4), 0.0)
	await _secs(1.0)
	_check("lift", _prompt_text().contains("Лифт"), _prompt_text())
	for f: Array in [["Этаж корпорации", 210.0], ["Пентхаус", 215.0], ["Смотровая площадка", 218.0], ["Холл", 0.0]]:
		var went := await _ride_to(f[0])
		var y := (fr.affine_inverse() * pl.global_position).y
		_check("to_" + String(f[0]), went and pl.is_on_floor() and y > float(f[1]) - 1.0 and (float(f[1]) > 0.0 or y < 3.0) and _prompt_text().contains("Лифт"), "%s %.1f %s" % [went, y, _prompt_text()])
	# far away the plain block stands there
	w.teleport(fr * Vector3(0, 1.0, hd + 700.0), 0.0)
	await _secs(3.0)
	_check("far_block", w.empire._far.has("down") and (w.empire._far["down"][1] as Node3D).visible and not w.empire.sites.has("down"), "")

func _mega_fest() -> void:
	_quiet()
	Game.money = 100000
	Game.time_hours = 21.5
	for k: String in CityGrow.FORDER:
		CityGrow.hold(k, "mid4")
		Game.life["grow"]["fest"]["joined"] = false
		var fr := Land.frame("mid4")
		var hd := float(Land.place("mid4")["d"]) * 0.5
		w.teleport(fr * Vector3(0, 0.6, maxf(-hd + 4.0, hd - 66.0) + 14.0), 0.0)
		w.empire.rebuild_now("mid4")
		await _secs(3.0)
		_check(k + "_there", String(w.empire.sites["mid4"]["kind"]) == "fest" and _prompt_text().contains("Танцевать") and pl.is_on_floor(), _prompt_text())
		if k == "music":
			_check("crowd", (w.empire.sites["mid4"]["staff"] as Array).size() >= 6, str((w.empire.sites["mid4"]["staff"] as Array).size()))
			await _key_use()
			await _secs(1.0)
			_check("danced", bool(CityGrow.fest()["joined"]) and Progress.counter("fests") == 1, "")
	# a building site
	Game.life["grow"]["fest"] = {}
	Game.time_hours = 12.0
	CityGrow.start("mid4", "tower")
	for d in [0, 3, 6]:
		Game.life["grow"]["sites"]["mid4"]["day"] = Game.day - d
		w.empire.rebuild_now("mid4")
		await _secs(1.5)
		_check("stage_%d" % d, String(w.empire.sites["mid4"]["kind"]) == ("works" if d < 6 else "tower"), String(w.empire.sites["mid4"]["kind"]))
	Game.money = 200000000
	_ok(Land.buy("mid4"))
	await _secs(1.0)
	_check("mine", Land.kind_of("mid4") == "tower" and w.empire.sites.has("mid4"), "")

func _mega_photo() -> void:
	_quiet()
	w.teleport(Vector3(-3720, 5, 1420), 0.0)
	await _secs(1.5)
	_check("may", PhotoMode.can(w) == "", PhotoMode.can(w))
	w.hud.open_phone("camera")
	await _secs(0.3)
	var p := PhotoMode.open(w)
	await _secs(0.3)
	_check("open", not w.hud.visible and not pl.input_enabled and p.cam.current, "")
	await p.snap()
	_check("one", PhotoMode.list().size() == 1 and FileAccess.file_exists(PhotoMode.dir() + String(PhotoMode.list()[0]["f"])), str(PhotoMode.list()))
	_check("sight", PhotoMode.shot().size() == 1, str(PhotoMode.shot()))
	await p.snap()
	_check("sight_once", PhotoMode.shot().size() == 1 and PhotoMode.list().size() == 2, "")
	var there := OS.get_user_data_dir() + "/moved/"
	SaveTransfer.take_config(Settings.base_dir, there)
	_check("moves", FileAccess.file_exists(there + "photos/" + String(PhotoMode.list()[0]["f"])), there)
	p.selfie = true
	await _secs(0.3)
	_check("selfie", p.cam.global_position.distance_to(pl.global_position + Vector3(0, 1.6, 0)) > 0.8, "")
	p.close()
	await _secs(0.3)
	_check("closed", w.hud.visible and pl.input_enabled and pl.camera.current, "")
	w.hud.open_phone("camera")
	await _secs(0.3)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	ph.push("x", PhoneTrips.at(ph, w).photo.bind(0))
	await _secs(0.2)
	_check("photo_page", ph.body.get_child_count() >= 3, "")
	w.hud._close_overlay()
	var p2 := PhotoMode.open(w)
	await _secs(0.2)
	pl.take_damage(9999.0, null)
	await _secs(1.0)
	_check("dies_with_camera", w.hud.visible and not is_instance_valid(p2), "")

func _mega_shots() -> void:
	Game.time_hours = 15.0
	Game.life["phone"]["dnd"] = true
	Game.money = 2000000000
	_quiet()
	if OS.get_environment("FEST") != "":
		await _fest_views()
		return
	_ok(Robo.found("Искра"))
	_ok(Energo.found("Свет"))
	var b := _tower_on("down", BIG)
	b["style"] = "lux"
	_ok(Corp.found("Мирадо Групп"))
	for d: String in Corp.DORDER:
		_ok(Corp.grow(d))
	_ok(Corp.set_hq("down"))
	CityGrow.start("down2", "tower")
	Game.life["grow"]["sites"]["down2"]["day"] = Game.day - 4
	w.hud.visible = false
	var fr := Land.frame("down")
	var hd := float(Land.place("down")["d"]) * 0.5
	w.teleport(fr * Vector3(0, 0.6, hd - 6.0), 0.0)
	w.empire.rebuild_now("down")
	await _secs(5.0)
	pl.visible = false
	var y := float(w.empire.sites["down"]["info"]["top"])
	await _view("00_all", fr * Vector3(110, 90, 190), fr * Vector3(0, 100, -30), 75.0)
	await _view("01_foot", fr * Vector3(26, 7, 34), fr * Vector3(0, 8, -hd + 30.0), 78.0)
	await _view("02_hall", fr * Vector3(-14, 3.6, -hd + 34.0), fr * Vector3(4, 2.0, -hd + 12.0), 85.0)
	await _view("03_corp", fr * Vector3(9, y - 7.0 + 2.6, -hd + 34.0), fr * Vector3(-3, y - 7.0 + 1.4, -hd + 12.0), 85.0)
	await _view("04_roof", fr * Vector3(-11, y + 2.6, -hd + 13.0), fr * Vector3(6, y + 1.6, -hd + 36.0), 85.0)
	var f2 := Land.frame("down2")
	w.teleport(f2 * Vector3(0, 0.6, 30.0), 0.0)
	w.empire.rebuild_now("down2")
	await _secs(4.0)
	await _view("05_works", f2 * Vector3(-46, 26, 70), f2 * Vector3(4, 24, -20), 78.0)
	await _fest_views()

func _fest_views() -> void:
	w.hud.visible = false
	CityGrow.hold("music", "mid4")
	var f3 := Land.frame("mid4")
	w.teleport(f3 * Vector3(0, 0.6, 10.0), 0.0)
	w.empire.rebuild_now("mid4")
	await _secs(4.0)
	await _view("06_fest", f3 * Vector3(26, 16, 50), f3 * Vector3(0, 3, -20), 75.0)
	Game.time_hours = 21.5
	await _secs(4.0)
	await _view("07_night", f3 * Vector3(4, 3.4, 14), f3 * Vector3(0, 7, -40), 80.0)

func _mega_shots2() -> void:
	Game.time_hours = 15.0
	Game.life["phone"]["dnd"] = true
	Game.money = 2000000000
	_quiet()
	_ok(Robo.found("Искра"))
	_ok(Energo.found("Свет"))
	_tower_on("down", BIG)
	_ok(Corp.found("Мирадо Групп"))
	for d: String in Corp.DORDER:
		_ok(Corp.grow(d))
	_ok(Corp.open("luna"))
	_ok(Corp.open("tokai"))
	_ok(Corp.set_hq("down"))
	CityGrow.start("mid3", "tower")
	CityGrow.hold("food", "mid4")
	await _secs(2.0)
	for q: Array in [["firm", "corp"], ["firm", "energo"], ["firm", "site_down"], ["city", ""], ["trips", ""], ["", ""]]:
		w.hud.open_phone(q[0], q[1])
		await get_tree().create_timer(0.7, true).timeout
		await _shot("ph_%s_%s" % [q[0], q[1]])
		if q[1] == "corp":
			var ph: PhoneUI = w.hud.overlay.get_child(0)
			ph.push("x", PhoneCorp.at(ph, w).brand)
			await get_tree().create_timer(0.5, true).timeout
			await _shot("ph_brand")
		w.hud._close_overlay()
	w.teleport(Vector3(-3720, 5, 1420), 0.4)
	await _secs(3.0)
	var p := PhotoMode.open(w)
	await _secs(0.5)
	await _shot("cam")
	await p.snap()
	p.selfie = true
	await _secs(0.4)
	await _shot("cam_self")
	await p.snap()
	p.close()
	w.hud.open_phone("camera")
	await get_tree().create_timer(0.7, true).timeout
	await _shot("ph_cam")
	w.hud._close_overlay()

## how much work the new places are against the middle of the city (relative numbers: this machine has no graphics card)
func _mega_shots_speed() -> void:
	Game.time_hours = 15.0
	Game.life["phone"]["dnd"] = true
	Game.money = 2000000000
	Game.weather = "clear"
	_quiet()
	_full()
	_coast_all()
	_tower_on("down", BIG)
	_ok(Corp.found("Мирадо Групп"))
	for d: String in Corp.DORDER:
		_ok(Corp.grow(d))
	_ok(Corp.set_hq("down"))
	CityGrow.hold("music", "mid4")
	var road: PackedVector3Array = w.gen.isles.paths[Ski.ID][0]["pts"]
	var fr := Land.frame("down")
	var hd := float(Land.place("down")["d"]) * 0.5
	var top := Vector3(0, Tower.height(Land.site("down")) + 1.2, -hd + 20.0)
	for q: Array in [["reference: downtown street", Vector3(200, 5, 60), 0.6], ["reference: midtown", Vector3(1260, 5, 180), 0.6], ["energy park gate", w.energo.at(Vector2(0, 120), 1.0), 0.0], ["energy park substation", w.energo.at(Vector2(-60, 82), 1.0), 0.0],
			["mountain road", road[69] + Vector3(0, 1, 0), 1.5], ["own city shore", w.coast._foot() + Vector3(0, 1, -10), PI], ["own city shore along", w.coast.on(-1240.0, w.coast.shore(-1240.0, 2.6) - 10.0, 1.0), 1.4],
			["skyscraper from the street", fr * Vector3(0, 0.6, hd - 4.0), fr.basis.get_euler().y], ["roof of the skyscraper", fr * top, fr.basis.get_euler().y + 2.2], ["festival", Land.frame("mid4") * Vector3(0, 0.6, float(Land.place("mid4")["d"]) * 0.5 - 6.0), Land.frame("mid4").basis.get_euler().y]]:
		if OS.get_environment("ONLY") != "" and not String(q[0]).contains(OS.get_environment("ONLY")):
			continue
		w.isle.ensure(q[1])
		w.teleport(q[1], q[2])
		await _secs(6.0)
		pl.yaw = q[2]
		pl.pitch = -0.05
		await _secs(0.5)
		var dc := 0.0
		var pr := 0.0
		var ms := 0.0
		var ph := 0.0
		for i in 40:
			await get_tree().process_frame
			dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		print("SPEED %-28s calls %5d  triangles %4dk  scripts %.1f ms  physics %.1f ms  at %s" % [q[0], dc / 40, pr / 40000.0, ms / 40.0, ph / 40.0, pl.global_position.round()])
