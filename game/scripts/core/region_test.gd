extends "res://scripts/core/coast_test.gd"
## Tests of the five regions: --autotest=region_…

const REGION := ["region_num", "region_ui", "region_walk"]

func _groups() -> Array:
	return REGION + (["region_shots"] if mode == "region_shots" else [])

func _region_num() -> void:
	Game.money = 2000000000
	_check("none", Regions.k("snow") == 1.0 and Regions.worth() == 0, "")
	for q: Array in [["metro", Vector2(0, 0)], ["snow", Vector2(-5900, -9090)], ["tropic", Vector2(-6600, 11400)], ["desert", Vector2(-3700, 1385)], ["port", Vector2(-1200, -7900)], ["port", Vector2(1460, 2520)]]:
		_check("at_%s_%d" % [q[0], int((q[1] as Vector2).x)], Regions.at(q[1]) == q[0], Regions.at(q[1]))
	for r: String in Regions.ORDER:
		for pl: Array in Regions.PLACES[r]:
			if Regions.at(pl[1]) != r:
				print("LINE %s lies in %s, not %s" % [pl[0], Regions.at(pl[1]), r])
				_check("place_region", false, String(pl[0]))
	for i in 5:
		_ok(Regions.develop("snow"))
	_check("full", Regions.develop("snow") != "" and Regions.lv("snow") == 5, "")
	_check("gain", absf(Regions.k("snow") - 1.3) < 0.001 and Regions.k("metro") == 1.0, "%.2f" % Regions.k("snow"))
	_check("worth", Regions.worth() == 26500000, str(Regions.worth()))
	Regions.st()["feast"] = {"r": "metro", "till": Game.day + 1}
	_check("feast", absf(Regions.k("metro") - 1.25) < 0.001, "")
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	_check("json", Regions.lv("snow") == 5 and Regions.feast("metro") and absf(Regions.k("snow") - 1.3) < 0.001, "")
	Game.day += 5
	_check("feast_over", not Regions.feast("metro"), "")
	for i2 in 60:
		Game.day += 1
		Regions.daily()
	_check("feasts_come", int(Regions.st()["last"]) > 0, "")
	Regions._found("snow", 0)
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	Regions._found("snow", 1)
	_check("seen_json", Regions.seen("snow").size() == 2 and 0 in Regions.seen("snow") and 1 in Regions.seen("snow"), str(Regions.seen("snow")))
	var broke := Game.money
	Game.money = 0
	_check("poor", broke > 0 and (Regions.develop("port") != "" or Bank.balance() > 0), "")

func _region_ui() -> void:
	Game.money = 2000000000
	_quiet()
	_empire()
	w.hud.open_phone("firm", "regions")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("home", ph.body.get_child_count() >= 7, str(ph.body.get_child_count()))
	var me := PhoneRegions.at(ph, w)
	var mine := 0
	for r: String in Regions.ORDER:
		ph.push(String(Regions.LIST[r][0]), me._one.bind(r))
		await _secs(0.15)
		_check("page_" + r, ph.body.get_child_count() >= 14, str(ph.body.get_child_count()))
		mine += Regions.mine(r).size()
		ph.back()
	_check("enterprises", mine > 3, str(mine))
	w.hud._close_overlay()

## every place can be reached: dry ground under it, and coming near counts it
func _region_walk() -> void:
	_quiet()
	for r: String in Regions.ORDER:
		for i in (Regions.PLACES[r] as Array).size():
			var pl_: Array = Regions.PLACES[r][i]
			var q: Vector2 = pl_[1]
			w.isle.ensure(Vector3(q.x, 0, q.y))
			w.teleport(FirmTravel._ground(w.gen, q), 0.0)
			await _secs(1.4)
			_check("%s_%d" % [r, i], i in Regions.seen(r) and not pl.dead, "%s: at %s, ground %.1f" % [pl_[0], pl.global_position, w.gen.surface_at(q.x, q.y)])
	_check("all_30", Regions.seen_all() == 30, str(Regions.seen_all()))

func _region_shots() -> void:
	Game.time_hours = 15.0
	Game.life["phone"]["dnd"] = true
	_quiet()
	w.teleport(Vector3(-3700, 5, 1290), 0.0)
	await _secs(6.0)
	await _view("00_hill", Vector3(-3690, 30, 1290), Vector3(-3870, 10, 1200), 75.0)
	await _view("01_foot", Vector3(-3738, 6, 1206), Vector3(-3800, 14, 1204), 75.0)
	await _view("02_dirt", Vector3(-3738, 7, 1138), Vector3(-3800, 3, 1136), 75.0)
	await _view("03_top", Vector3(-3890, 34, 1204), Vector3(-4040, 14, 1190), 75.0)
