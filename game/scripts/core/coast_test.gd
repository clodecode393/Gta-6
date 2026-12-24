extends "res://scripts/core/hq_test.gd"
## Tests of the seaside of the own city: --autotest=coast_…

const COAST := ["coast_num", "coast_walk"]

func _groups() -> Array:
	return COAST + (["coast_shots"] if mode == "coast_shots" else [])

func _coast_all(lv := 2) -> void:
	OwnCity.st()["pop"] = maxf(float(OwnCity.st()["pop"]), 1200.0)
	for p: String in Coast.ORDER:
		while Coast.lv(p) < lv:
			_ok(Coast.build(p))

func _coast_num() -> void:
	Game.money = 2000000000
	_check("none", Coast.lv("walk") == 0 and Coast.build("walk") != "", "")
	_ok(OwnCity.found("Надежда"))
	_check("village", Coast.build("port") != "", "")
	_ok(Coast.build("walk"))
	OwnCity.st()["pop"] = 300.0
	OwnCity.rev += 1
	var n0 := OwnCity.now()
	print("LINE village: coast %d - %d" % [int(n0["in"]["coast"]), int(n0["out"]["coast"])])
	_check("small_pays", float(n0["in"]["coast"]) > float(n0["out"]["coast"]), "")
	_coast_all()
	_check("best", Coast.build("port") != "", "")
	OwnCity.st()["pop"] = 9000.0
	OwnCity.rev += 1
	var net := Coast.income() - Coast.upkeep()
	var paid := 0
	for p: String in Coast.ORDER:
		paid += int(Coast.PARTS[p][2][0]) + int(Coast.PARTS[p][2][1])
	print("LINE city of 9000: %d - %d, paid %d: %d days" % [int(Coast.income()), int(Coast.upkeep()), paid, int(paid / net)])
	_check("pays_back", paid / net > 60.0 and paid / net < 400.0, "")
	OwnCity.st()["day"] = OwnCity._zero()
	OwnCity.tick(24.0)
	_check("in_the_budget", float(OwnCity.st()["day"]["in"]) >= Coast.income() * 0.9, "")
	var bef := Coast.st().duplicate()
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	OwnCity.rev += 1
	_check("json", Coast.lv("grand") == int(bef["grand"]) and OwnCity.now().has("net"), "")

func _coast_walk() -> void:
	_quiet()
	Game.money = 2000000000
	_ok(OwnCity.found("Надежда"))
	_ok(w.city.travel())
	for i in 40:
		await _secs(0.5)
		if w.is_there(OwnCity.ID):
			break
	_coast_all()
	await _secs(2.0)
	var c := w.coast
	_check("there", not c.up.is_empty(), "")
	for q: Array in [["bench", -1290.0, 7.0, 2.6, "моря"], ["sun", -1410.0, 1.0, 1.8, "Позагорать"], ["sail", -1569.0, 16.0, 2.6, "прогулка"], ["fly", -1034.0, 12.0, 2.6, "Гидросамолёт"], ["grand", -1330.0, 36.0, 2.6, "отдохнуть"], ["port", -850.0, 0.0, 0.0, "контейнер"]]:
		var z: Variant = c.shore(q[1], q[3]) - float(q[2])
		var p: Variant = c.on(q[1], z, 0.8)
		if q[0] == "port":
			p = Vector3(-850.0, c.gen.surface_at(-820.0, c.shore(-820.0, 2.4) - 26.0) + 1.0, c.shore(-820.0, 2.4) - 26.0 + 19.0)
		w.teleport(p, 0.0)
		await _secs(1.0)
		_check("at_" + String(q[0]), _prompt_text().contains(q[4]) and pl.is_on_floor(), "%s %s" % [_prompt_text(), pl.global_position])
	await _key_use()
	await _secs(5.0)
	_check("worked", _prompt_text().contains("контейнер") and pl.work_anim == "", "")
	w.teleport(c.on(-1569.0, c.shore(-1569.0, 2.6) - 16.0, 0.8), 0.0)
	await _secs(1.0)
	await _key_use()
	await _secs(1.0)
	var land := 0.0
	for i2 in 84:
		await _secs(1.0)
		if pl.ride == null:
			break
		land = maxf(land, w.gen.surface_at(pl.global_position.x, pl.global_position.z))
	_check("sail", pl.ride == null and land <= 0.0 and pl.is_on_floor(), "ground %.1f under the yacht" % land)
	# the pavilion of the underground city and the road to the pier stay free
	w.teleport(w.under.hall_door() + Vector3(9.5, 0, 0), 0.0)
	await _secs(1.5)
	_check("lifts_free", _prompt_text().contains("одземн"), _prompt_text())

func _coast_shots() -> void:
	Game.time_hours = 17.0
	Game.life["phone"]["dnd"] = true
	Game.money = 2000000000
	_quiet()
	_ok(OwnCity.found("Надежда"))
	_ok(w.city.travel())
	for i in 40:
		await _secs(0.5)
		if w.is_there(OwnCity.ID):
			break
	_coast_all()
	await _secs(3.0)
	var c := w.coast
	await _view("00_all", Vector3(-1250, 110, -7480), Vector3(-1200, 10, -8000), 75.0)
	await _view("01_west", Vector3(-1640, 30, -7800), Vector3(-1480, 6, -7990), 75.0)
	await _view("02_port", Vector3(-900, 32, -7810), Vector3(-815, 8, -7990), 75.0)
	await _view("03_walk", c.on(-1240.0, c.shore(-1240.0, 2.6) - 5.0, 3.0), c.on(-1330.0, c.shore(-1330.0, 2.6) - 8.0, 3.0), 75.0)
	await _view("04_sea", Vector3(-1060, 16, -7840), Vector3(-1015, 3, -7960), 75.0)
	Game.time_hours = 22.0
	await _secs(1.0)
	await _view("05_night", Vector3(-1450, 40, -7780), Vector3(-1300, 14, -8000), 75.0)
