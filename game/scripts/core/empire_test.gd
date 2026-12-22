extends "res://scripts/core/life_test.gd"
## Tests of the big updates (own cars, dealerships, factory, parking, racing, islands, air travel, own companies),
## by groups that can run side by side: --autotest=emp_design | emp_drive | … | emp_all; emp_shots takes pictures

const EMP := ["emp_design", "emp_drive", "emp_studio", "emp_lang", "emp_land", "emp_dealer", "emp_shop", "emp_factory", "emp_park", "emp_saves", "emp_mycars", "emp_cheat"]
const RUNWAY := Vector3(-2850, WorldGen.CITY_Y + 0.7, 2160)

func _ready() -> void:
	main = get_parent()
	mode = main.autotest
	await get_tree().process_frame
	Game.reset_new_game({"body": "m", "skin": "a8754f", "hair": "short", "hair_color": "3d2412"}, {"shirt_color": "b3261e", "pants_color": "151515", "shoes_color": "eeeeee", "sleeves": 1, "legs": 1})
	Game.is_new_game = false
	main.start_game()
	while main.world == null or not main.world.ready_done:
		await get_tree().process_frame
	w = main.world
	pl = w.player
	await _secs(1.0)
	for g in _groups():
		if (mode == g or mode.ends_with("_all")) and has_method("_" + g):
			Game.money = 100000000
			await call("_" + g)
	if mode in ["emp_shots", "race_shots", "isle_shots"]:
		await _emp_shots()
	print("==== EMPIRE RESULTS ====")
	var fails := 0
	for r in results:
		if not r[1]:
			print("FAIL %s  %s" % [r[0], r[2]])
			fails += 1
		elif OS.get_environment("VERBOSE") != "":
			print("ok   %s  %s" % [r[0], r[2]])
	print("==== %d passed, %d failed ====" % [results.size() - fails, fails])
	get_tree().quit()

func _groups() -> Array:
	return EMP

func _brand() -> void:
	if not AutoBrand.has_brand():
		AutoBrand.found("Вектор", {"shape": "shield", "sign": "bolt", "text": "", "c1": "ffb020", "c2": "101018"}, "ffb020", "101018", "Быстрее завтра")

func _model(nm: String, body: String, more := {}) -> String:
	var d := AutoBrand.new_design(body)
	d.merge(more, true)
	d["name"] = nm
	var e := AutoBrand.save_model(d)
	if e != "":
		print("model ", nm, ": ", e)
	return String(d["id"])

# ------------------------------------------------------------------ design, prices, saving
func _emp_design() -> void:
	var cash := Game.money
	_check("brand_taken", AutoBrand.found("BMW", {}, "ffffff", "000000") != "", "")
	_check("brand_short", AutoBrand.found("A", {}, "ffffff", "000000") != "", "")
	_brand()
	_check("brand_made", AutoBrand.has_brand() and Game.money == cash - AutoBrand.BRAND_FEE, "%d" % (cash - Game.money))
	var seen := {}
	for b in AutoBrand.BODY_ORDER:
		var id := _model("Т-" + String(b), b)
		var s := VehicleCatalog.spec(id)
		var data := VehicleCatalog.build(id)
		var key := "%.2f %.2f %.2f" % [s["len"], s["wid"], s["hgt"]]
		seen[key] = true
		var tris := 0
		for i in (data["body"] as ArrayMesh).get_surface_count():
			tris += (data["body"] as ArrayMesh).surface_get_array_index_len(i) / 3
		_check("body_" + String(b), s.has("own") and tris > 700 and tris < 6000 and (data["wheels"] as Array).size() == 4 and data.has("salon"), "tris %d, %s, price %d cost %d, 0-100 %.1f, top %d" % [tris, s["name"], s["price"], s["cost"], s["z100"], s["top"]])
		_check("profit_" + String(b), int(s["price"]) > int(s["cost"]), "%d / %d" % [s["price"], s["cost"]])
	_check("bodies_differ", seen.size() >= 13, str(seen.size()))
	# every option of every module builds and changes the mesh or the price
	var base := AutoBrand.new_design("coupe")
	var ref := _verts(base)
	var same := []
	for k in AutoBrand.PARTS.keys():
		for o in AutoBrand.PARTS[k]:
			if String(o[0]) == String(base[k]):
				continue
			var d := base.duplicate(true)
			d[k] = o[0]
			if _verts(d) == ref:
				same.append("%s/%s" % [k, o[0]])
	_check("parts_change_shape", same.is_empty(), str(same))
	for sh in AutoBrand.SHAPE:
		var d2 := base.duplicate(true)
		d2["shape"][sh[0]] = 1.0
		_check("shape_" + String(sh[0]), _verts(d2) != ref, "")
	# name rules, editing, limits
	var d3 := AutoBrand.new_design("sedan")
	d3["name"] = "Т-sedan"
	_check("same_name_refused", AutoBrand.save_model(d3) != "", "")
	var m0 := AutoBrand.models().size()
	var id2 := String(AutoBrand.models()[1]["id"])
	var ed := AutoBrand.model(id2).duplicate(true)
	ed["hp"] = 380
	ed["engine"] = "i4"
	var z0 := float(VehicleCatalog.spec(id2)["z100"])
	_check("edit_saved", AutoBrand.save_model(ed) == "" and AutoBrand.models().size() == m0 and float(VehicleCatalog.spec(id2)["z100"]) < z0, "%.1f -> %.1f" % [z0, VehicleCatalog.spec(id2)["z100"]])
	var lim := _model("Лимит", "coupe", {"ed": "limited", "limit": 2})
	_check("limited_worth", AutoBrand.worth(AutoBrand.model(lim)) > AutoBrand.worth(AutoBrand.new_design("coupe")) * 1.5, "")
	AutoBrand.model(lim)["made"] = 2
	_check("limited_stop", not AutoBrand.can_make(lim), "")
	# an own car is an ordinary car of the game: papers, value, parking, save and load
	var rec := Game.add_owned_vehicle(id2, Color.RED, Color.WHITE)
	_check("own_value", CarMarket.value(rec) > 1000, "%d" % CarMarket.value(rec))
	RaceSetup.put(rec["upgrades"], RaceSetup.preset("wet"))
	var n := AutoBrand.models().size()
	_check("saved", w.try_save(3), "")
	var spec0 := VehicleCatalog.spec(id2).duplicate(true)
	Game.life = LifeState.defaults()
	VehicleCatalog.drop_own()
	_check("catalogue_clean", not VehicleCatalog.all().has(id2), "")
	_check("loaded", Game.load_game(3) and AutoBrand.models().size() == n and AutoBrand.brand()["name"] == "Вектор", "")
	var spec1 := VehicleCatalog.spec(id2)
	_check("spec_kept", is_equal_approx(float(spec0["top"]), float(spec1["top"])) and spec0["name"] == spec1["name"] and int(spec0["price"]) == int(spec1["price"]) and is_equal_approx(float(spec0["mass"]), float(spec1["mass"])), "%s / %s" % [spec0["price"], spec1["price"]])
	var rec2: Dictionary = Game.owned_vehicles.back()
	_check("setup_kept", String(rec2["model"]) == id2 and String(rec2["upgrades"]["setup"]["tyre"]) == "rain", str(rec2["upgrades"].get("tyres")))
	# a save from before the update
	Game.life = LifeState.fix({"bank": {"balance": 5}})
	AutoBrand.register_all()
	_check("old_save", Game.life.has("empire") and not AutoBrand.has_brand() and AutoBrand.models().is_empty(), "")
	Game.load_game(3)
	# tyres: every kind is best somewhere or clearly different
	var line := {}
	for t in Tyres.ORDER:
		line["%.2f %.2f %.2f" % [Tyres.grip(t, 0, 0), Tyres.grip(t, 1, 0), Tyres.grip(t, 1, 1)]] = t
	_check("tyres_differ", line.size() == Tyres.ORDER.size(), str(line.size()))
	var best := func(wet: float, snow: float) -> String:
		var b2 := "road"
		for t in Tyres.ORDER:
			if Tyres.grip(t, wet, snow) > Tyres.grip(b2, wet, snow):
				b2 = t
		return b2
	_check("tyres_best", best.call(0.0, 0.0) == "slick" and best.call(1.0, 0.0) == "rain" and best.call(0.3, 1.0) == "snow", "%s %s %s" % [best.call(0.0, 0.0), best.call(1.0, 0.0), best.call(0.3, 1.0)])
	_check("tyre_wear", Tyres.grip("slick", 0, 0, {"wear": 0.95}) < Tyres.grip("slick", 0, 0, {"wear": 0.4}) and Tyres.grip("slick", 0, 0, {"wear": 0.4}) < Tyres.grip("slick", 0, 0, {"wear": 0.0}), "")
	_check("tyre_cold", Tyres.grip("slick", 0, 0, {"temp": 10.0}) < Tyres.grip("slick", 0, 0, {"temp": 95.0}) - 0.1, "")
	_check("tyre_press", Tyres.grip("slick", 0, 0, {"press": 3.0}) < Tyres.grip("slick", 0, 0, {"press": 1.8}), "")

func _verts(d: Dictionary) -> String:
	var s := AutoBrand.spec(d.duplicate(true))
	var b := CustomCar.build(s)
	var h := 0
	for q in [b["body"], b["wheel"], b["salon"]]:
		var me: ArrayMesh = q
		for i in me.get_surface_count():
			var a := me.surface_get_arrays(i)
			h = hash([h, a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_COLOR]])
	return str(h)

# ------------------------------------------------------------------ on the runway: the figures are real
func _emp_drive() -> void:
	_brand()
	Game.time_hours = 12.0
	w.sky.set_weather("clear") if w.sky.has_method("set_weather") else null
	var slow := _model("Малыш", "hatch", {"engine": "i3", "hp": 70})
	var fast := _model("Гром", "mid", {"engine": "v10", "hp": 800, "drive": "awd", "acc": 0.8, "hand": 0.9, "tyres": "sport"})
	var proto := _model("Р-1", "proto")
	var ex := _model("Импульс", "hyper", {"engine": "x50", "hp": 4000, "drive": "awd", "top": 1.0})
	var a := await _run(slow)
	var b := await _run(fast)
	var c := await _run(proto)
	_check("own_slow", absf(float(a["z"]) - float(VehicleCatalog.spec(slow)["z100"])) < 2.5, "real %.1f, papers %.1f, %s" % [a["z"], VehicleCatalog.spec(slow)["z100"], str(a)])
	_check("own_fast", absf(float(b["z"]) - float(VehicleCatalog.spec(fast)["z100"])) < 1.0, "real %.2f, papers %.1f, %s" % [b["z"], VehicleCatalog.spec(fast)["z100"], str(b)])
	_check("own_differ", float(a["z"]) > float(b["z"]) * 2.0 and float(b["v"]) > float(a["v"]) * 1.5, "%s %s" % [str(a), str(b)])
	_check("own_proto", float(c["stop"]) < float(a["stop"]) * 0.8, "braking %.1f m against %.1f m" % [c["stop"], a["stop"]])
	var x := await _run(ex)
	_check("impulse_50ms", float(x["z"]) <= 0.0501, "0-100 in %d ms" % int(float(x["z"]) * 1000.0))
	_check("impulse_stable", float(x["off"]) < 3.0 and float(x["up"]) < 1.5, "off line %.1f m, height %.1f m, after 6 s %d km/h" % [x["off"], x["up"], x["v"]])
	# tyres on the test ground: braking on wet and on snow
	var res := {}
	for q in [["wet", "slick", 1.0, 0.0], ["wet", "rain", 1.0, 0.0], ["snow", "slick", 0.3, 1.0], ["snow", "snow", 0.3, 1.0], ["dry", "slick", 0.0, 0.0], ["dry", "snow", 0.0, 0.0]]:
		Vehicle.test_surface = {"wet": q[2], "snow": q[3]}
		var su := RaceSetup.preset("dry")
		su["tyre"] = q[1]
		su["press"] = Tyres.DATA[q[1]]["press"]
		res["%s_%s" % [q[0], q[1]]] = await _brake_from(fast, su)
	Vehicle.test_surface = {}
	_check("tyres_wet", float(res["wet_rain"]) < float(res["wet_slick"]) * 0.75, str(res))
	_check("tyres_snow", float(res["snow_snow"]) < float(res["snow_slick"]) * 0.65, str(res))
	_check("tyres_dry", float(res["dry_slick"]) < float(res["dry_snow"]) * 0.88, str(res))

func _put_car(id: String, su := {}) -> Vehicle:
	w.air.set_process(false)          # (the test cars have the runway for themselves)
	var yaw := atan2(-1.0, 0.0)
	w.teleport(RUNWAY + Vector3(0, 0, 6), 0.0)
	await _secs(0.4)
	w.spawner.clear_spot(RUNWAY, 30.0)
	var v := w.spawner.spawn(id, RUNWAY, yaw, Vehicle.Mode.DRIVEN, Color.RED)
	v.brake = 1.0
	v.fuel_l = v.tank_l
	var u := v.upgrades.duplicate()
	if not su.is_empty():
		RaceSetup.put(u, su)
	v.apply_upgrades(u)
	pl.enter_vehicle(v)
	await _secs(0.8)
	return v

func _run(id: String) -> Dictionary:
	var v := await _put_car(id)
	var p0 := v.global_position
	var out := {"z": 99.0, "up": 0.0, "off": 0.0}
	Input.action_press("move_forward")
	var t := 0.0
	var started := false
	for i in 60 * 6:
		await get_tree().physics_frame
		if not started and v.speed > 0.05:
			started = true
			t = 1.0 / 60.0
		elif started:
			t += 1.0 / 60.0
		if float(out["z"]) > 90.0 and v.speed >= 27.77:
			out["z"] = t
		out["up"] = maxf(out["up"], v.global_position.y - p0.y)
		out["off"] = maxf(out["off"], absf(v.global_position.z - p0.z))
	var lim := 60 * 14
	while float(out["z"]) > 90.0 and lim > 0:
		lim -= 1
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if v.speed >= 27.77:
			out["z"] = t
	Input.action_release("move_forward")
	out["v"] = v.kmh()
	out["stop"] = await _stop_from(v, 27.78)
	pl.exit_vehicle(true)
	v.queue_free()
	await _secs(0.3)
	return out

func _stop_from(v: Vehicle, ms: float) -> float:
	v.linear_velocity = v.linear_velocity.normalized() * ms if v.linear_velocity.length() > 1.0 else -v.global_basis.z * ms
	await get_tree().physics_frame
	var p := v.global_position
	Input.action_press("move_back")
	for i in 60 * 14:
		await get_tree().physics_frame
		if v.speed < 0.6:
			break
	Input.action_release("move_back")
	return p.distance_to(v.global_position)

func _brake_from(id: String, su: Dictionary) -> float:
	var v := await _put_car(id, su)
	v.linear_velocity = -v.global_basis.z * 27.78
	v.tyre_t = float(Tyres.DATA[String(su["tyre"])]["t"])
	await _secs(0.7)
	var m := await _stop_from(v, 27.78)
	pl.exit_vehicle(true)
	v.queue_free()
	await _secs(0.2)
	return m

# ------------------------------------------------------------------ pictures
## every page and every button of the constructor, the set-up sheet of a car and the phone app
func _emp_studio() -> void:
	var st := CarStudio.open(w)
	await _frames(3)
	_check("studio_brand_first", st.page == "brand", st.page)
	st._bname = "Проба"
	st._save()
	_check("studio_no_brand_no_model", AutoBrand.models().is_empty() and st.page == "brand", "")
	_brand()
	st.close()
	st = CarStudio.open(w)
	await _frames(3)
	var pressed := 0
	var bad := ""
	for pg in CarStudio.PAGES:
		if String(pg[0]) == "brand":
			continue
		st._go(String(pg[0]))
		await _frames(2)
		var n := _pressable(st._list).size()
		if n + st._list.find_children("*", "HSlider", true, false).size() + st._list.find_children("*", "LineEdit", true, false).size() == 0:
			bad += " empty:" + String(pg[0])
		for k in n:
			var list := _pressable(st._list)
			if k >= list.size():
				break
			(list[k] as BaseButton).pressed.emit()
			pressed += 1
			await get_tree().process_frame
			if AutoBrand.figures(AutoBrand.spec(st.d))["top"] < 60.0:
				bad += " %s/%d" % [pg[0], k]
		for sl in st._list.find_children("*", "HSlider", true, false):
			if is_instance_valid(sl):
				(sl as HSlider).value = (sl as HSlider).max_value
				(sl as HSlider).value = lerpf((sl as HSlider).min_value, (sl as HSlider).max_value, 0.4)
		await _secs(0.15)
	_check("studio_buttons", pressed > 150 and bad == "", "%d pressed%s" % [pressed, bad])
	_check("studio_model_shown", is_instance_valid(st._model) and st._model.get_child_count() > 0 and st._turn.get_child_count() <= 2, "%d" % st._turn.get_child_count())
	st.d["name"] = ""
	st._save()
	_check("studio_needs_name", AutoBrand.models().is_empty() and st.page == "text", "")
	st.d["name"] = "Стрела"
	_check("studio_draft", AutoBrand.save_draft(st.d) == "" and AutoBrand.drafts().size() == 1, "")
	var did := String(st.d["id"])
	st.close()
	st = CarStudio.open(w, did)
	await _frames(2)
	_check("studio_draft_opens", String(st.d["name"]) == "Стрела", "")
	st._save()
	_check("studio_draft_to_model", AutoBrand.drafts().is_empty() and AutoBrand.models().size() == 1 and String(st.d["id"]).begins_with("own_"), str(st._msg.text))
	var id := String(st.d["id"])
	st.d["hp"] = int(AutoBrand.ENGINES[st.d["engine"]][2])
	st._save()
	_check("studio_edit_same_model", AutoBrand.models().size() == 1 and int(VehicleCatalog.spec(id)["hp"]) == int(st.d["hp"]), "")
	st.close()
	_check("studio_closed", w.hud.overlay == null and not get_tree().paused, "")
	# prototype
	if not AutoBrand.can_make(id):
		AutoBrand.model(id)["limit"] = 0
	var cars := Game.owned_vehicles.size()
	var cash := Game.funds()
	var cost := AutoBrand.prototype_cost(id)
	_check("prototype", AutoBrand.build_prototype(id) == "" and Game.owned_vehicles.size() == cars + 1 and cash - Game.funds() == cost, "$%d" % cost)
	var rec: Dictionary = Game.owned_vehicles[-1]
	# the set-up sheet: on the car standing outside, and on papers only; for a real make too
	var real := Game.add_owned_vehicle("mirado", Color.RED, Color.WHITE)
	for q in [rec, real]:
		w.teleport(RUNWAY + Vector3(60, 0, 0), 0.0)
		await _secs(0.5)
		var v := w.spawner.spawn_owned(int(q["id"]), RUNWAY + Vector3(80, 0, 0), 0.0)
		await _secs(0.5)
		for with_car: bool in [true, false]:
			var sp := SetupPanel.open(w, q, v if with_car else null)
			await _frames(2)
			var tag := "%s_%s" % ["own" if q == rec else "real", "car" if with_car else "papers"]
			sp.su = RaceSetup.preset("wet" if with_car else "snow", {})
			sp.su["wing"] = 0.83
			cash = Game.funds()
			var had := sp.has_tyres(String(sp.su["tyre"]))
			_check("setup_apply_" + tag, sp.apply() == "" and (cash > Game.funds()) != had, "%d" % (cash - Game.funds()))
			cash = Game.funds()
			_check("setup_tyres_once_" + tag, sp.apply() == "" and cash == Game.funds(), "")
			_check("setup_keep_" + tag, sp.keep("Мой " + tag) == "", "")
			sp.su = RaceSetup.factory(sp.spec)
			sp._draw_all()
			await _frames(2)
			for b in _pressable(sp._mid):
				if is_instance_valid(b) and not b is CheckButton:
					(b as BaseButton).pressed.emit()
					break
			sp.close()
			if with_car:
				_check("setup_on_car_" + tag, not v.rs.is_empty() and String(v.rs["tyre"]) == "rain" and absf(float(q["upgrades"]["setup"]["wing"]) - 0.83) < 0.01, str(v.rs.get("tyre")))
			else:
				_check("setup_on_papers_" + tag, String(q["upgrades"]["setup"]["tyre"]) == "snow" and (q["upgrades"]["setups"] as Dictionary).size() == 2, str((q["upgrades"]["setups"] as Dictionary).keys()))
		v.queue_free()
		await _frames(3)
	# saved and loaded
	Game.save_game(7)
	real["upgrades"] = {}
	AutoBrand.st()["models"] = []
	Game.load_game(7)
	var back := Game.get_owned_vehicle(int(real["id"]))
	_check("setup_saved", (back["upgrades"].get("setups", {}) as Dictionary).size() == 2 and AutoBrand.models().size() == 1 and VehicleCatalog.spec(id).has("own"), "")
	# phone
	w.hud.open_phone("empire")
	await _frames(3)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("phone_empire", ph.stack.size() >= 2, "%d" % ph.stack.size())
	ph.push("m", PhoneEmpire._me._model.bind(id))
	await _frames(2)
	_check("phone_model", ph.body.get_child_count() > 4, "%d" % ph.body.get_child_count())
	w.hud.close_all()
	# own cars never turn up in shops, adverts and among rivals
	var pool: Array = CarMarket._pool() + w.interactions._dealer_stock("dealer_midtown") + w.interactions._dealer_stock("dealer_rust")
	_check("own_not_in_shops", not id in pool and pool.size() > 50, "%d" % pool.size())
	Game.reset_new_game(Game.appearance, Game.outfit)
	_check("new_game_without_own", not VehicleCatalog.ids().has(id), "")

func _frames(n: int) -> void:
	for k in n:
		await get_tree().process_frame

func _pressable(root: Node) -> Array:
	return root.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return not b is ColorPickerButton and not b is OptionButton and not b.is_queued_for_deletion() and not (b as Button).disabled)

func _shot_studio() -> void:
	_brand()
	var id := _model("Гранит", "mid", {"wing": "gt", "stripe": "double", "number": "7", "fbump": "race", "c1": "d01c1c"})
	for pg in ["brand", "shape", "wheels", "engine", "setup"]:
		var st := CarStudio.open(w, id, pg)
		await _secs(0.6)
		await _pic("studio_" + pg)
		st.close()
	AutoBrand.build_prototype(id)
	SetupPanel.open(w, Game.owned_vehicles[-1])
	await _secs(0.4)
	await _pic("setup")
	w.hud.close_all()
	w.hud.open_phone("empire")
	await _secs(0.4)
	await _pic("phone")

func _emp_shots() -> void:
	shots_dir = OS.get_environment("AUTOTEST_SHOTS")
	if not shots_dir.ends_with("/"):
		shots_dir += "/"
	DirAccess.make_dir_recursive_absolute(shots_dir)
	Game.money = 1000000000
	Game.time_hours = 13.0
	var want := OS.get_environment("SHOTS").split(",", false)
	for k in want:
		if has_method("_shot_" + k):
			await call("_shot_" + k)

func _cam(from: Vector3, to: Vector3, fov := 45.0) -> Camera3D:
	var c := get_node_or_null("shotcam") as Camera3D
	if c == null:
		c = Camera3D.new()
		c.name = "shotcam"
		c.set_meta("world", true)
		add_child(c)
	c.fov = fov
	c.global_position = from
	c.look_at(to)
	c.make_current()
	return c

func _shot_cars() -> void:
	_brand()
	w.hud.visible = false
	w.teleport(RUNWAY + Vector3(30, 0, 40), 0.0)
	await _secs(1.0)
	var i := 0
	var only := OS.get_environment("BODIES").split(",", false)
	for b in AutoBrand.BODY_ORDER:
		if not only.is_empty() and not b in only:
			continue
		var more := {"c1": AutoBrand.COLORS[i % 16]}
		if i % 3 == 1:
			more.merge({"stripe": "double", "wing": "gt", "fbump": "race", "rbump": "diffuser", "number": "7", "fenders": "wide", "hood": "scoop", "sticker": "ВЕКТОР СПОРТ"})
		elif i % 3 == 2:
			more.merge({"lights": "blade", "tail": "blade", "hood": "vents", "fbump": "splitter", "exhaust": "quad", "roof": "second", "finish": "matte"})
		var id := _model("М%d" % i, b, more)
		var v := w.spawner.spawn(id, RUNWAY + Vector3(30, 0, 0), 0.0, Vehicle.Mode.PARKED, Color(String(AutoBrand.model(id)["c1"])), Color(String(AutoBrand.model(id)["c2"])))
		await _secs(0.3)
		var p := v.global_position + Vector3(0, 0.4, 0)
		_cam(p + Vector3(-4.2, 1.3, -5.0), p, 38.0)
		await _pic("%s_a" % b)
		_cam(p + Vector3(4.2, 1.5, 5.0), p, 38.0)
		await _pic("%s_b" % b)
		v.queue_free()
		i += 1

# ------------------------------------------------------------------ land and what is built on it
## the pressed door, desk or board at a spot of a plot
func _point(id: String, name_: String) -> Dictionary:
	for q in w.life.points:
		if String(q["id"]) == "emp_%s_%s" % [id, name_] or String(q["id"]) == name_:
			return q
	return {}

func _bounds(n: Node, fr: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	for g in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (fr.affine_inverse() * (g as MeshInstance3D).global_transform) * (g as MeshInstance3D).get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out

## choose the entry of the open menu that starts with a text
func _press(txt: String) -> bool:
	if not w.hud.menu_open():
		return false
	for it in w.hud.menu.items:
		if String(it["text"]).begins_with(txt) and (it["act"] as Callable).is_valid():
			(it["act"] as Callable).call()
			return true
	return false

func _emp_land() -> void:
	var gen := w.gen
	_check("land_all_placed", gen.plots.keys().filter(func(q: String) -> bool: return not PrivateIsles.is_site(q)).size() == Land.PLOTS.size(), "%d of %d" % [gen.plots.size(), Land.PLOTS.size()])
	for id: String in Land.ids():
		var p := Land.place(id)
		var fr := Land.frame(id)
		var hw := float(p["w"]) * 0.5
		var hd := float(p["d"]) * 0.5
		var worst := 0.0
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
			var g := fr * Vector3(q.x * (hw - 1.0), 0, q.y * (hd - 1.0))
			worst = maxf(worst, absf(gen.surface_at(g.x, g.z) - g.y))
		_check("land_level_" + id, worst < 0.45, "%.2f m" % worst)
		var hit := ""
		var rect := (p["rect"] as Rect2).grow(-1.0)
		for bl in gen.buildings:
			if not bool(bl.get("gone", false)):
				if rect.intersects(bl["rect"]):
					hit = "building at %s" % (bl["rect"] as Rect2).get_center().round()
		for poi in gen.pois:
			if String(poi["type"]) != "plot" and rect.has_point(Vector2((poi["pos"] as Vector3).x, (poi["pos"] as Vector3).z)):
				hit = "poi %s" % poi["id"]
		_check("land_free_" + id, hit == "", hit)
		_check("land_poi_" + id, gen.poi_by_id.has("plot_" + id))
		# the way in leads to a road
		var out := fr * Vector3(0, 0, hd + float(p["apron"]) + 2.5)
		_check("land_road_" + id, gen._edge_under(Vector2(out.x, out.z)) >= 0, "no road at %s" % out.round())
		_check("land_step_" + id, absf(gen.surface_at(out.x, out.z) - fr.origin.y) < 0.5, "%.2f" % (gen.surface_at(out.x, out.z) - fr.origin.y))
	# buying and selling
	Game.money = 1000
	Bank.st()["bal"] = 0 if Bank.st().has("bal") else Bank.st().get("bal", 0)
	_check("land_poor", Land.buy("seco2") != "" and not Land.owned("seco2"))
	Game.money = 100000000
	var before := Game.funds()
	var e0 := Land.buy("seco2")
	_check("land_buy", e0 == "" and Land.owned("seco2") and absi(before - Game.funds() - Land.price("seco2")) <= 5000, "%s paid %d, price %d" % [e0, before - Game.funds(), Land.price("seco2")])
	_check("land_twice", Land.buy("seco2") != "")
	_check("land_build_first", Dealers.build("palm", "s", "glass") != "")
	_check("land_ready_made", Land.buy("mid") == "" and Land.kind_of("mid") == "dealer" and String(Land.site("mid")["name"]) == "Мидтаун Моторс")
	_check("land_value", Land.value("mid") > 0 and Game.net_worth() >= Land.total_value())
	Game.save_game(9)
	Land.sell("mid")
	_check("land_sold", not Land.owned("mid"))
	Game.load_game(9)
	_check("land_saved", Land.owned("mid") and Land.owned("seco2") and Land.kind_of("mid") == "dealer", str(Land.all_owned()))
	Game.money = 1000000000
	# every building on every plot it fits: inside its borders, the way in is free, the board can be reached
	var n := 0
	var bad := ""
	for id2: String in Land.ids():
		if not Land.owned(id2):
			Land.buy(id2)
		for k in ["dealer", "factory", "parking"]:
			if Land.kind_of(id2) != "":
				Land.demolish(id2)
			var e := ""
			match k:
				"dealer":
					var sz: String = Dealers.SIZE_ORDER[n % 4]
					var arch: String = Dealers.ARCHS[n % 5][0]
					if not Dealers.fits(id2, Dealers.new_building(sz, arch)):
						continue
					e = Dealers.build(id2, sz, arch)
					for r in Dealers.ROOM_ORDER:
						Dealers.add_room(id2, r)
				"factory":
					_brand()
					e = "small" if not Factory.fits(id2, "s") else Factory.build(id2, "l" if Factory.fits(id2, "l") else "m")
					if e == "small":
						continue
				"parking": e = Parking.build(id2, "s", 1, 10)
			if e != "":
				bad += "%s %s: %s; " % [id2, k, e]
				continue
			w.empire.rebuild_now(id2)
			var s: Dictionary = w.empire.sites[id2]
			var bb := _bounds(s["root"], Land.frame(id2))
			var pl := Land.place(id2)
			var over := maxf(maxf(-float(pl["w"]) * 0.5 - bb.position.x, bb.end.x - float(pl["w"]) * 0.5), maxf(-float(pl["d"]) * 0.5 - bb.position.z, bb.end.z - float(pl["d"]) * 0.5 - float(pl["apron"])))
			if over > 0.6:
				bad += "%s %s sticks out %.1f; " % [id2, k, over]
			n += 1
			if n % 8 == 0:
				await get_tree().process_frame
		w.empire._drop(id2)
	_check("land_buildings", bad == "" and n > 40, "%d built. %s" % [n, bad])

# ------------------------------------------------------------------ the dealership as a business
func _emp_dealer() -> void:
	_brand()
	Game.money = 500000000
	Land.buy("mid2")
	_check("dl_build", Dealers.build("mid2", "m", "glass", "Проверка") == "" and Land.kind_of("mid2") == "dealer")
	var b := Dealers.st("mid2")
	_check("dl_rooms", Dealers.add_room("mid2", "vip") == "" and (b["slots"] as Array).size() == 15 and Dealers.add_room("mid2", "vip") != "")
	# order, delivery, showroom
	var cat := Dealers.catalogue()
	_check("dl_catalogue", cat.size() > 90 and cat.all(func(m: String) -> bool: return Dealers.fits_hall(m)), str(cat.size()))
	_check("dl_empty_no_customers", Dealers.rate("mid2", b) == 0.0)
	for k in 6:
		_check("dl_order%d" % k, Dealers.order("mid2", String(cat[20 + k * 9]), 3) == "")
	_check("dl_too_many", Dealers.order("mid2", String(cat[0]), 50) != "")
	_check("dl_on_the_way", Dealers.count(b) == 18 and Dealers.shown(b) == 0)
	for o in b["orders"]:
		o["at"] = 0.0
	Dealers.tick(0.1)
	_check("dl_arrived", Dealers.shown(b) == 15 and (b["stock"] as Array).size() == 3 and (b["orders"] as Array).is_empty(), "%d + %d" % [Dealers.shown(b), (b["stock"] as Array).size()])
	# people
	_check("dl_no_seller", Dealers.staff_n(b, "seller") == 0)
	var tries := 0
	while Dealers.staff_n(b, "seller") < 3 and tries < 40:
		tries += 1
		var l := Dealers.applicants("mid2")
		for q in l.size():
			if String(l[q]["r"]) == "seller":
				Dealers.hire("mid2", q)
				break
		b["app_day"] = -1
	for r in ["manager", "guard", "cleaner", "mech"]:
		(b["staff"] as Array).append(Dealers.person(r))
	_check("dl_staff", Dealers.staff_n(b, "seller") == 3 and Dealers.wages(b) > 500, "%d people, %d a day" % [(b["staff"] as Array).size(), Dealers.wages(b)])
	# prices decide
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	Game.time_hours = 13.0
	var sold := func(n: int) -> int:
		var c := 0
		for k2 in n:
			c += int(int(Dealers.customer("mid2", b, rng)["buy"]) >= 0)
		return c
	var usual: int = sold.call(600)
	for s in b["slots"]:
		s["disc"] = 0.15
	var cheap: int = sold.call(600)
	for s2 in b["slots"]:
		s2["disc"] = 0.0
		s2["price"] = int(s2["price"]) * 2
	var dear: int = sold.call(600)
	for s3 in b["slots"]:
		s3["price"] = int(s3["price"]) / 2
	_check("dl_prices", cheap > usual and usual > 20 and dear < usual / 6, "of 600: discount %d, usual %d, double %d" % [cheap, usual, dear])
	# a promotion brings people
	var r0 := Dealers.rate("mid2", b)
	_check("dl_promo", Dealers.start_promo("mid2", "sale10") == "" and Dealers.rate("mid2", b) > r0 * 1.5 and Dealers.ask(b, b["slots"][0]) < int(b["slots"][0]["price"]))
	b["promo"] = {}
	_check("dl_ads", Dealers.advertise("mid2") == "" and Dealers.rate("mid2", b) > r0 * 1.4)
	b["ads"] = 0
	# a whole day passes while the player is elsewhere
	b["reorder"] = true
	var est := Dealers.estimate("mid2")
	var bank0 := Game.funds()
	for k3 in 48:
		Game.time_hours = 9.0 + k3 * 0.25
		Dealers.tick(0.25)
		for o2 in b["orders"]:
			o2["at"] = 0.0
	var day: Dictionary = (b["day"] as Dictionary).duplicate()
	_check("dl_day", int(day["vis"]) >= 8 and int(day["sold"]) >= 1 and int(day["rev"]) > int(day["cost"]), str(day))
	_check("dl_reorder", Dealers.count(b) == 18, "%d cars" % Dealers.count(b))
	Dealers.daily()
	_check("dl_report", (b["log"] as Array).size() == 1 and int(b["log"][0]["sold"]) == int(day["sold"]) and Game.funds() != bank0, "profit %d, forecast %d" % [int(b["log"][0]["profit"]), est])
	# ten days: the forecast is about right
	var sum := 0
	for d in 10:
		for k4 in 48:
			Game.time_hours = 9.0 + k4 * 0.25
			Dealers.tick(0.25)
			for o3 in b["orders"]:
				o3["at"] = 0.0
		Dealers.daily()
		sum += int(b["log"][0]["profit"])
	_check("dl_forecast", est > 0 and sum / 10 > est * 0.35 and sum / 10 < est * 2.5, "ten days: %d a day, forecast %d" % [sum / 10, est])
	# own cars: on sale and back
	var rec := Game.add_owned_vehicle(String(cat[30]), Color.RED, Color.WHITE)
	var cid := int(rec["id"])
	Dealers.to_yard("mid2", 0)
	while Dealers.room_for(b) < 1:
		(b["stock"] as Array).pop_back()
	_check("dl_own_in", Dealers.offer_own("mid2", cid) == "" and Game.get_owned_vehicle(cid).is_empty())
	var uid := -1
	for l2 in [b["slots"], b["stock"]]:
		for c2 in l2:
			if c2 != null and c2.has("rec"):
				uid = int(c2["u"])
	_check("dl_own_back", not Dealers.take_out("mid2", uid).is_empty() and not Game.get_owned_vehicle(cid).is_empty())
	# own make through the dealership
	var id_ := _model("Заря", "hatch")
	_check("dl_own_make", Dealers.order("mid2", id_, 1) == "" and int(AutoBrand.model(id_)["made"]) == 1)
	# another size, another style
	_check("dl_rebuild", Dealers.rebuild("mid2", "l", "future") == "" and (b["slots"] as Array).size() == 19, str((b["slots"] as Array).size()))
	_check("dl_smaller", Dealers.rebuild("mid2", "s", "loft") == "" and (b["slots"] as Array).size() == 7)
	Dealers.rename("mid2", "Новое имя")
	Dealers.set_look("mid2", "wall", "1f3a5a")
	Game.save_game(9)
	var j := JSON.stringify(b).length()
	Dealers.rename("mid2", "Другое")
	Game.load_game(9)
	b = Dealers.st("mid2")
	_check("dl_saved", String(b["name"]) == "Новое имя" and String(b["look"]["wall"]) == "1f3a5a" and String(b["size"]) == "s" and absi(JSON.stringify(b).length() - j) < 900, "%s %s %s %d/%d" % [b["name"], b["look"]["wall"], b["size"], JSON.stringify(b).length(), j])
	# no money for wages
	Game.money = 0
	Bank.debit(Bank.balance(), "проба")
	(b["slots"] as Array).fill(null)
	b["stock"] = []
	var st0 := (b["staff"] as Array).size()
	Dealers.daily()
	_check("dl_broke", (b["staff"] as Array).size() == st0 - 1, "%d → %d" % [st0, (b["staff"] as Array).size()])

# ------------------------------------------------------------------ customers that can be seen
func _emp_shop() -> void:
	_brand()
	Game.money = 500000000
	Game.time_hours = 13.0
	_mk_dealer("mid", "m", "glass", ["office", "lounge"])
	var b := Dealers.st("mid")
	await _stand("mid", Vector3(6.0, 1.0, 20.0))
	await _secs(3.0)
	var s: Dictionary = w.empire.sites["mid"]
	_check("sh_cars", (s["cars"] as Dictionary).size() == (s["want"] as Array).size() and (s["cars"] as Dictionary).size() > 20, "%d of %d" % [(s["cars"] as Dictionary).size(), (s["want"] as Array).size()])
	_check("sh_staff", (s["staff"] as Array).size() >= 6, str((s["staff"] as Array).size()))
	_check("sh_desk", not _point("mid", "desk").is_empty())
	# into the hall on foot through the sliding doors
	var fr := Land.frame("mid")
	w.teleport(fr * ((s["info"]["door"] as Vector3) + Vector3(0, 0.3, 1.5)), Land.place("mid")["yaw"])
	await _secs(1.2)
	var z_in := float((s["info"]["in"] as Vector3).z) - 1.0
	pl.yaw = float(Land.place("mid")["yaw"])
	Input.action_press("move_forward")
	await _secs(2.6)
	Input.action_release("move_forward")
	var q := fr.affine_inverse() * pl.global_position
	_check("sh_walk_in", q.z < z_in and absf(q.y) < 0.5, "at %s, hall from %.1f" % [q.round(), z_in])
	_check("sh_inside", w.empire.player_inside("mid"))
	# customers come, walk from car to car, somebody buys and drives away
	var seen := {}
	var far_y := 0.0
	var stuck := {}
	var modes := {}
	var cars_out := 0
	var sold0 := int(b["sold"])
	for k in 150:
		b["queue"] = maxf(float(b["queue"]), 2.0)
		await _secs(0.4)
		for g in s["guests"]:
			var p: Variant = g["ped"]
			if not is_instance_valid(p):
				continue
			var ped := p as Ped
			seen[ped.get_instance_id()] = true
			modes[String(g["mode"])] = true
			far_y = maxf(far_y, absf((fr.affine_inverse() * ped.global_position).y - DealerBuild.FY))
			var last: Array = stuck.get(ped.get_instance_id(), [ped.global_position, 0])
			if String(g["mode"]) == "walk" and (last[0] as Vector3).distance_to(ped.global_position) < 0.05:
				last[1] = int(last[1]) + 1
			else:
				last = [ped.global_position, 0]
			stuck[ped.get_instance_id()] = last
			if int(last[1]) > 20:
				modes["STUCK"] = true
		cars_out = maxi(cars_out, w.empire.shoppers._gone.size())
		if cars_out > 0 and seen.size() >= 6 and modes.has("deal"):
			break
	_check("sh_customers", seen.size() >= 4 and modes.has("walk") and modes.has("look"), "%d people, %s" % [seen.size(), str(modes.keys())])
	_check("sh_not_stuck", not modes.has("STUCK"))
	_check("sh_on_floor", far_y < 0.35, "%.2f m" % far_y)
	# a sure buyer: the car is handed over and joins the traffic
	if cars_out == 0:
		var car: Dictionary = b["slots"][0] if b["slots"][0] != null else b["slots"][1]
		w.teleport(fr * Vector3(-12, 1.0, 20.0), 0.0)
		var g2 := w.empire.shoppers._deliver("mid", Land.place("mid"), car)
		_check("sh_deliver", not g2.is_empty())
		if not g2.is_empty():
			w.empire.shoppers._gone.append(g2)
	var v: Vehicle = null
	if not w.empire.shoppers._gone.is_empty():
		v = w.empire.shoppers._gone[0]["v"]
	w.teleport(fr * Vector3(-14, 1.0, 22.0), 0.0)
	for k2 in 70:
		await _secs(0.5)
		if w.empire.shoppers._gone.is_empty():
			break
	_check("sh_drove_off", v != null and is_instance_valid(v) and w.empire.shoppers._gone.is_empty() and v.mode == Vehicle.Mode.TRAFFIC, "sold %d" % (int(b["sold"]) - sold0))
	# the player sells himself
	b["queue"] = 3.0
	var guest := {}
	for k3 in 80:
		await _secs(0.25)
		# somebody who is free: another one may be signing at the desk just now
		for g0: Dictionary in s["guests"]:
			if w.empire.shoppers.can_talk(g0["ped"]):
				guest = g0
				break
		if not guest.is_empty():
			break
		if k3 == 40:
			w.empire.shoppers._come("mid", s, b, true)
	w.teleport((guest["ped"] as Ped).global_position + Vector3(1.2, 0.2, 0), 0.0)
	await _secs(0.2)
	w.empire.shoppers.talk(guest["ped"])
	await _secs(0.3)
	_check("sh_talk", w.hud.menu_open() and String(guest["mode"]) == "player")
	guest["v"]["purse"] = 9000000.0
	guest["mood"] = 1.0
	var made := false
	for k4 in 12:
		var n0 := int(b["sold"])
		var slot := (b["slots"] as Array).find_custom(func(c: Variant) -> bool: return c != null)
		w.empire.shoppers._offer("mid", guest, guest["ped"], slot, 0.15)
		await _secs(0.2)
		_press("По рукам")
		await _secs(0.2)
		if int(b["sold"]) > n0 or guest.has("done"):
			made = true
			break
	w.hud.close_menu()
	_check("sh_sell_myself", made)
	# he goes away: nobody is left behind, the business goes on
	w.teleport(fr * Vector3(0, 1.0, 420.0), 0.0)
	await _secs(1.5)
	_check("sh_leave", (s["guests"] as Array).is_empty())
	w.teleport(fr * Vector3(0, 1.0, 900.0), 0.0)
	await _secs(1.5)
	_check("sh_dropped", not w.empire.sites.has("mid"))

# ------------------------------------------------------------------ the works
func _emp_factory() -> void:
	Game.money = 1000000000
	Land.buy("air1")
	_check("fa_ready_made", Land.kind_of("air1") == "factory")
	Land.buy("air3")
	_check("fa_no_brand", Factory.build("air3", "l") != "")
	_brand()
	var md := _model("Комета", "mid", {"c1": "e02020"})
	var m2 := _model("Лимит", "coupe", {"ed": "limited", "limit": 5})
	_check("fa_build", Factory.build("air3", "m", "Проверка") == "")
	var b := Factory.st("air3")
	Game.day = 5
	Game.time_hours = 8.0
	b["clock"] = Factory.now()
	_check("fa_job", Factory.set_job("air3", 0, md) == "" and String(b["lines"][0]["m"]) == md)
	# hours pass
	for k in 24:
		Game.time_hours = 8.0 + k * 0.5
		Factory.run("air3")
	_check("fa_makes", int(b["made"]) >= 2 and Factory.stored(b) == int(b["made"]) and (b["lines"][0]["wip"] as Array).size() == 7, "%d made, %d stored, pace %.2f an hour" % [int(b["made"]), Factory.stored(b), Factory.pace(b, b["lines"][0])])
	var c: Dictionary = b["store"][md]
	var sp := VehicleCatalog.spec(md)
	_check("fa_cost", int(c["cost"]) > int(sp["cost"]) * 0.5 and int(c["cost"]) < int(sp["price"]), "cost %d, plan %d, price %d" % [int(c["cost"]), int(sp["cost"]), int(sp["price"])])
	# the better the line, the faster; without people nothing goes
	var p0 := Factory.pace(b, b["lines"][0])
	_check("fa_tech", Factory.upgrade("air3", 0) == "" and Factory.pace(b, b["lines"][0]) > p0 * 1.4)
	b["staff"]["worker"] = 0
	_check("fa_no_people", Factory.pace(b, b["lines"][0]) == 0.0 and Factory.why_idle(b, b["lines"][0]) == "нет рабочих")
	_check("fa_hire", Factory.hire("air3", "worker", 40) == "" and Factory.hire("air3", "eng", 2) == "" and Factory.hire("air3", "driver", 1) == "")
	_check("fa_night", Factory.shift(b, 3.0) == false and Factory.shift(b, 12.0))
	# materials
	b["buy"] = false
	for k2 in Factory.MAT_ORDER:
		b["mats"][k2] = 0.0
	var before := int(b["made"])
	Game.day = 6
	for k3 in 20:
		Game.time_hours = 6.5 + k3 * 0.5
		Factory.run("air3")
	_check("fa_no_material", (b["lines"][0]["wip"] as Array).is_empty() and int(b["made"]) <= before + 7, "wip %d" % (b["lines"][0]["wip"] as Array).size())
	_check("fa_buy_mat", Factory.buy_mat("air3", "steel", 200) == "" and float(b["mats"]["steel"]) == 200.0)
	b["buy"] = true
	# a limited series ends by itself, a batch too
	_check("fa_line2", Factory.add_line("air3") == "" and Factory.set_job("air3", 1, m2) == "")
	b["lines"][1]["tech"] = 3
	_check("fa_batch", Factory.set_job("air3", 0, md, 4) == "")
	Game.day = 7
	for d in 4:
		for k4 in 32:
			Game.day = 7 + d
			Game.time_hours = 6.0 + k4 * 0.5
			Factory.run("air3")
	_check("fa_limited", int(AutoBrand.model(m2)["made"]) <= 5 and not AutoBrand.can_make(m2) and (b["lines"][1]["wip"] as Array).is_empty(), "made %d of 5" % int(AutoBrand.model(m2)["made"]))
	_check("fa_batch_done", int(b["lines"][0]["left"]) == 0 and Factory.why_idle(b, b["lines"][0]) == "партия готова", Factory.why_idle(b, b["lines"][0]))
	# the ways out
	Factory.put(b, md, 30, 20000)
	var f0 := float(b["till"])
	var n0 := int(b["store"][md]["n"])
	_check("fa_wholesale", Factory.wholesale("air3", md, 5) == "" and float(b["till"]) > f0 and int(b["store"][md]["n"]) == n0 - 5)
	_check("fa_flood", Factory.wholesale_price(b, md, 5) / 5 < Factory.wholesale_price({"rooms": b["rooms"]}, md, 5) / 5)
	var dl := Factory.deals("air3")
	_check("fa_deals", dl.size() >= 1)
	if dl.size() >= 1:
		dl[0]["m"] = md
		dl[0]["n"] = 6
		var till := float(b["till"])
		_check("fa_deal_kept", Factory.accept("air3", 0) == "" and float(b["till"]) >= till + int(dl[0]["p"] if not dl.is_empty() else 1) * 1 and int(b["day"].get("moved", 0)) >= 6, str(b["day"]))
	Land.buy("rust")
	_check("fa_to_dealer", Dealers.order("rust", md, 3, "", "factory") == "" and int(Dealers.st("rust")["orders"][0]["n"]) == 3)
	_check("fa_for_me", not Factory.take_out("air3", md).is_empty())
	Game.time_hours = 12.0
	AutoBrand.add_rep(60.0)
	var sent := int(b["sent"])
	for k5 in 40:
		Factory.tick(0.25)
	_check("fa_direct", int(b["sent"]) > sent, "%d sold from the gate" % (int(b["sent"]) - sent))
	Factory.daily()
	_check("fa_report", (b["log"] as Array).size() == 1 and int(b["log"][0]["rev"]) > 0, str(b["log"][0]))
	# to see it
	for q in ["lab", "canteen", "ware", "paint", "solar"]:
		Factory.add_plant("air3", q)
	_check("fa_plants", (b["rooms"] as Array).size() == 5 and Factory.store_room(b) == 360)
	Factory.set_job("air3", 0, md, -1)
	Game.time_hours = 10.0
	b["clock"] = Factory.now() - 1.0
	b["night"] = false
	await _stand("air3", Vector3(0, 1.0, 40.0))
	await _secs(2.0)
	var s: Dictionary = w.empire.sites["air3"]
	_check("fa_people", (s["staff"] as Array).size() >= 6, str((s["staff"] as Array).size()))
	var cars: Dictionary = s["info"]["lines"][0]["cars"]
	_check("fa_on_belt", cars.size() >= 1, str(cars.size()))
	var x0 := {}
	for k6 in cars:
		x0[k6] = (cars[k6]["n"] as Node3D).position.x
	b["lines"][0]["tech"] = 3
	for k7 in 40:
		await _secs(0.5)
		Game.time_hours += 0.05
	var moved := 0
	for k8 in x0:
		if not cars.has(k8) or (cars[k8]["n"] as Node3D).position.x > float(x0[k8]) + 5.0:
			moved += 1
	_check("fa_belt_moves", moved == x0.size() and not x0.is_empty(), "%d of %d" % [moved, x0.size()])
	Game.save_game(9)
	var made := int(b["made"])
	b["made"] = 0
	Game.load_game(9)
	b = Factory.st("air3")
	Factory.run("air3")
	_check("fa_saved", int(b["made"]) >= made and int(b["lines"][0]["tech"]) == 3 and String(b["name"]) == "Проверка", "%d, %d" % [int(b["made"]), made])

# ------------------------------------------------------------------ the underground car park
func _emp_park() -> void:
	Game.money = 2000000000
	Game.time_hours = 12.0
	var id := "mid2"
	Land.buy(id)
	_check("pk_build", Parking.build(id, "m", 2, 100, "Коллекция") == "" and Parking.capacity(id) == 100)
	var b := Parking.st(id)
	var g := w.empire.garage
	for x in ["gates", "vip", "show", "cctv", "guard"]:
		_check("pk_extra_" + x, Parking.add_extra(id, x) == "")
	_check("pk_places", Parking.buy_places(id, 20) == "" and int(b["places"]) == 120 and Parking.capacity(id) == 130 and Parking.buy_places(id, 500) == "" and Parking.buy_places(id, 1) != "")
	_check("pk_floor", Parking.add_floor(id) == "" and int(b["floors"]) == 3)
	_check("pk_more_places", Parking.buy_places(id, 500) == "" and Parking.capacity(id) >= 216, str(Parking.capacity(id)))
	var cat := Dealers.catalogue()
	var mine := Game.add_owned_vehicle(String(cat[60]), Color.RED, Color.WHITE)
	await _stand(id, Vector3(0, 1.0, float(Land.place(id)["d"]) * 0.5 + 9.0))
	# drive in: the gate opens, the lift takes the car down
	var fr := Land.frame(id)
	var hd := float(Land.place(id)["d"]) * 0.5
	var v := w.spawner.spawn_owned(int(mine["id"]), fr * Vector3(4.45, 0.4, hd - 8.0), Land.place(id)["yaw"])
	await _secs(0.5)
	pl.enter_vehicle(v)
	await _secs(1.8)
	Input.action_press("move_forward")
	var down := false
	for k in 120:
		await _secs(0.1)
		if absf(v.speed) > 3.0:
			Input.action_release("move_forward")
		elif (fr.affine_inverse() * v.global_position).z > hd - 27.0:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
			Input.action_press("move_back")
		if g.open_id == id:
			down = true
			break
	Input.action_release("move_forward")
	Input.action_release("move_back")
	await _secs(2.0)
	_check("pk_drive_in", down and pl.vehicle == v and w.interactions.inside != null, "at %s" % (fr.affine_inverse() * v.global_position).round())
	if not down:
		g._go(id, 0)
		g._moving = true
		pl.exit_vehicle(true)
		g._set_car(v, ParkWorld.ORIGIN + ParkBuild.lift_xf(b, 0).origin + Vector3(0, 0.4, 0), PI * 0.5)
		pl.enter_vehicle(v)
		g._moving = false
	_check("pk_on_floor", absf(v.global_position.y - ParkWorld.ORIGIN.y) < 1.0, "%.2f" % (v.global_position.y - ParkWorld.ORIGIN.y))
	# down the ramp under its own power
	var top := ParkWorld.ORIGIN + Vector3(-ParkBuild.RAMP - 6.0, 0.4, ParkBuild.ZB + 0.3 + ParkBuild.STRIP * 0.5)
	g._set_car(v, top, -PI * 0.5)
	Input.action_press("move_forward")
	var low := 0.0
	for k2 in 90:
		await _secs(0.1)
		low = v.global_position.y - ParkWorld.ORIGIN.y
		if v.speed > 6.0:
			Input.action_release("move_forward")
		elif v.speed < 4.0:
			Input.action_press("move_forward")
		if v.global_position.x - ParkWorld.ORIGIN.x > ParkBuild.RAMP + 3.0:
			break
	Input.action_release("move_forward")
	_check("pk_ramp", absf(low + ParkBuild.H) < 0.8, "%.2f m" % low)
	await _secs(0.6)
	_check("pk_floor2", g.cur == 1 and g.floors.has(0) and g.floors.has(2), "floor %d, built %s" % [g.cur, str(g.floors.keys())])
	# park it on a place of the second floor
	var place := 72 + 5
	var x := ParkBuild.place_xf(b, place)
	g._set_car(v, ParkWorld.ORIGIN + x.origin + Vector3(0, 0.35, 0), x.basis.get_euler().y)
	await _secs(0.4)
	_check("pk_place_known", g.place_at(b, v.global_position - ParkWorld.ORIGIN) == place)
	var pr := g.prompt(pl.global_position)
	_check("pk_prompt", String(pr.get("text", "")).contains("место 78"), str(pr.get("text", "")))
	pl.exit_vehicle(true)
	await _secs(0.6)
	_check("pk_parked", int(mine["place"]) == place and String(mine["garage"]) == "park_mid2" and pl.vehicle == null, str(mine.get("place", -1)))
	_check("pk_stands", (g.floors[1]["cars"] as Dictionary).has(int(mine["id"])))
	_check("pk_player_ok", absf(pl.global_position.y - ParkWorld.ORIGIN.y + ParkBuild.H) < 0.6, "%.2f" % (pl.global_position.y - ParkWorld.ORIGIN.y))
	# a big collection: only what is near is there
	for k3 in 200:
		var r := Game.add_owned_vehicle(String(cat[(k3 * 7) % cat.size()]), Color(Dealers.any_color(String(cat[(k3 * 7) % cat.size()]))), Color.WHITE)
		Parking.put(id, r)
	await _secs(6.0)
	var here := 0
	for f in g.floors:
		here += (g.floors[f]["cars"] as Dictionary).size()
	_check("pk_streaming", Parking.cars(id).size() == 201 and here > 25 and here < 170, "%d of 201 cars, floors %s" % [here, str(g.floors.keys())])
	var used := {}
	var twice := 0
	for r2 in Parking.cars(id):
		twice += int(used.has(int(r2["place"])))
		used[int(r2["place"])] = true
	_check("pk_own_place", twice == 0, "%d" % twice)
	# straight to another car, sit in it, up to the street
	var other: Dictionary = Parking.cars(id)[150]
	await g.go_to_car(id, other)
	await _secs(2.5)
	_check("pk_go_to", pl.global_position.distance_to(ParkWorld.ORIGIN + ParkBuild.place_xf(b, int(other["place"])).origin) < 6.0 and g.cur == Parking.floor_of(b, int(other["place"])))
	var pr2 := g.prompt(ParkWorld.ORIGIN + ParkBuild.place_xf(b, int(other["place"])).origin + Vector3(1.5, 0, 0))
	_check("pk_car_prompt", String(pr2.get("text", "")) != "", str(pr2.get("text", "")))
	g.sit(int(other["id"]))
	await _secs(0.8)
	_check("pk_sit", pl.vehicle != null and pl.vehicle.owned_id == int(other["id"]))
	await g.drive_out()
	await _secs(1.0)
	_check("pk_out", g.open_id == "" and w.interactions.inside == null and pl.vehicle != null and pl.global_position.distance_to(fr * Vector3(0, 0, hd - 16.0)) < 15.0 and g.floors.is_empty(), "%s" % (fr.affine_inverse() * pl.global_position).round())
	# left on the street the place stays his
	_check("pk_place_kept", int(other["place"]) >= 0 and Parking.car_at(id, int(other["place"])) == other)
	pl.exit_vehicle(true)
	# on foot, cameras, halls, floors
	await g.walk_in(id)
	await _secs(1.0)
	_check("pk_walk_in", g.open_id == id and w.interactions.inside != null and pl.global_position.distance_to(ParkWorld.ORIGIN + ParkBuild.door_pos(b, 0)) < 4.0)
	g.cctv()
	await _secs(0.4)
	_check("pk_cctv", g.watch != null and g.watch.current)
	w.hud._close_overlay()
	await _secs(0.3)
	_check("pk_cctv_off", g.watch == null and pl.camera.current)
	Parking.move(id, mine, Parking.VIP0)
	_check("pk_vip", int(mine["place"]) == Parking.VIP0 and Parking.place_text(b, int(mine["place"])).begins_with("VIP"))
	await g.to_floor(2)
	await _secs(0.6)
	_check("pk_lift", g.cur == 2 and absf(pl.global_position.y - ParkWorld.ORIGIN.y + 2.0 * ParkBuild.H) < 0.7, "%.2f" % (pl.global_position.y - ParkWorld.ORIGIN.y))
	# a save made down there
	w.store_player_pos()
	Game.save_game(9)
	_check("pk_save_pos", Game.player_pos.distance_to(fr.origin) < 90.0, str(Game.player_pos.round()))
	await w.interactions.leave_interior()
	await _secs(0.6)
	_check("pk_leave", g.open_id == "" and pl.global_position.distance_to(fr.origin) < 90.0 and g.root == null, "%s %.0f" % [g.open_id, pl.global_position.distance_to(fr.origin)])
	Game.load_game(9)
	b = Parking.st(id)
	_check("pk_saved", Parking.cars(id).size() == 201 and int(b["floors"]) == 3 and int(Game.get_owned_vehicle(int(mine["id"]))["place"]) == Parking.VIP0, "%d cars" % Parking.cars(id).size())
	# nobody else's car goes down, a full car park says so
	var t := w.spawner.spawn(String(cat[3]), fr * Vector3(4.45, 0.4, hd - 27.0), Land.place(id)["yaw"], Vehicle.Mode.PARKED, Color.BLUE, Color.WHITE)
	pl.enter_vehicle(t)
	await _secs(1.5)
	_check("pk_private", g.open_id == "" and pl.vehicle == t)
	pl.exit_vehicle(true)
	_check("pk_limits", Parking.add_floor(id) == "" and Parking.max_places(b) == 288)
	# everything goes: the cars stay his
	var n0 := Game.owned_vehicles.size()
	_check("pk_not_from_inside", Land.sell(id) != "")
	w.teleport(fr * Vector3(0, 1.0, hd + 14.0), 0.0)
	await _secs(0.4)
	var e := Land.sell(id)
	_check("pk_sold", e == "" and Game.owned_vehicles.size() == n0 and String(Game.get_owned_vehicle(int(mine["id"])).get("garage", "")) == "", e)

# ------------------------------------------------------------------ saves between versions of the game
func _emp_saves() -> void:
	var root := OS.get_user_data_dir().path_join("versions_test").simplify_path() + "/"
	_wipe(root)
	var put := func(dir: String, slot: int, money: int, game: String) -> void:
		DirAccess.make_dir_recursive_absolute(dir + "saves")
		var d := Game.to_dict()
		d["money"] = money
		d["game"] = game
		if game == "":
			d.erase("game")
		var f := FileAccess.open(dir + "saves/save_%d.json" % slot, FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()
	var home0 := SaveTransfer.home
	SaveTransfer.home = root + "appdata/"
	var old := root + "Downloads/SanMirado_Windows_x64/Game/"
	var new_ := root + "Downloads/SanMirado_Windows_x64 (1)/Game/"
	DirAccess.make_dir_recursive_absolute(new_ + "saves")
	DirAccess.make_dir_recursive_absolute(new_ + "config")
	_check("sv_nothing", not SaveTransfer.first_start(new_) and SaveTransfer.find(new_).is_empty())
	put.call(old, 0, 111, "")
	put.call(old, 2, 222, "")
	DirAccess.make_dir_recursive_absolute(old + "config")
	DirAccess.make_dir_recursive_absolute(old + "lang")
	for q in [["config/settings.cfg", "[settings]\nlanguage=\"pl\"\n"], ["lang/my.csv", "a,b"]]:
		var f2 := FileAccess.open(old + String(q[0]), FileAccess.WRITE)
		f2.store_string(String(q[1]))
		f2.close()
	_check("sv_first_start", SaveTransfer.first_start(new_) and SaveTransfer.saves_in(new_ + "saves").size() == 2 and int(SaveTransfer.read(new_ + "saves/save_2.json")["money"]) == 222, str(SaveTransfer.taken))
	_check("sv_settings_too", FileAccess.get_file_as_string(new_ + "config/settings.cfg").contains("pl") and FileAccess.file_exists(new_ + "lang/my.csv"))
	_check("sv_source_untouched", SaveTransfer.saves_in(old + "saves").size() == 2)
	_check("sv_once", not SaveTransfer.first_start(new_))
	# the mirror: the old folder is deleted, the player's own copy is still there
	put.call(new_, 3, 333, "3.0")
	SaveTransfer.mirror(3, new_ + "saves", new_, "3.0")
	_wipe(old)
	_wipe(new_)
	var far := root + "Games/SM3/"
	DirAccess.make_dir_recursive_absolute(far + "saves")
	_check("sv_mirror", SaveTransfer.first_start(far) and int(SaveTransfer.read(far + "saves/save_3.json")["money"]) == 333 and bool(SaveTransfer.taken["mirror"]), str(SaveTransfer.taken))
	# a slot that is taken is kept in backup
	put.call(old, 3, 444, "2.5")
	_check("sv_take_over", SaveTransfer.take(old + "saves/save_3.json", far + "saves", 3) and int(SaveTransfer.read(far + "saves/save_3.json")["money"]) == 444 and DirAccess.get_files_at(far + "saves/backup").size() == 1)
	var r := SaveTransfer.take_all({"saves": SaveTransfer.saves_in(old + "saves")}, far + "saves")
	_check("sv_same_twice", int(r[0]) == 0 and int(r[1]) == 0)
	# broken files are not taken for saves
	var f3 := FileAccess.open(old + "saves/save_4.json", FileAccess.WRITE)
	f3.store_string("{ \"money\": 5, ")
	f3.close()
	_check("sv_broken", not SaveTransfer.take(old + "saves/save_4.json", far + "saves", 4) and not SaveTransfer.saves_in(old + "saves").has(4) and not FileAccess.file_exists(far + "saves/save_4.json"))
	for k in 16:
		SaveTransfer.backup(far + "saves", 3)
	_check("sv_backup_limit", DirAccess.get_files_at(far + "saves/backup").size() == SaveTransfer.KEEP)
	var out := SaveTransfer.export_to(root + "Documents", far)
	_check("sv_export", out != "" and SaveTransfer.saves_in(out + "saves").size() == 1, out)
	# (such a folder beside a game is found)
	var list := SaveTransfer.find(root + "Documents/x/Game/", PackedStringArray([root + "Documents"]))
	_check("sv_export_found", list.any(func(s: Dictionary) -> bool: return String(s["base"]) == out), str(list.size()))
	_wipe(root)
	SaveTransfer.home = home0
	# an older save without the empire part loads and gets everything
	var d2 := Game.to_dict()
	(d2["life"] as Dictionary).erase("empire")
	d2.erase("game")
	var f4 := FileAccess.open(Game.save_path(5), FileAccess.WRITE)
	f4.store_string(JSON.stringify(d2))
	f4.close()
	_check("sv_old_loads", Game.load_game(5) and (Game.life["empire"] as Dictionary).has("land") and Land.all_owned().is_empty())
	_brand()
	Game.money = 100000000
	_check("sv_old_goes_on", Land.buy("mid") == "" and Dealers.st("mid").has("slots"))
	# the window
	var tp := TransferPanel.open(w.hud.root)
	await _secs(0.3)
	_check("sv_window", tp.is_inside_tree())
	tp.close()

## empties a folder this test has made
func _wipe(dir: String) -> void:
	if not dir.contains("versions_test") or not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(d))
	DirAccess.remove_absolute(dir)

## a view of a plot from its own frame
func _pcam(id: String, from: Vector3, to: Vector3, fov := 50.0) -> void:
	var fr := Land.frame(id)
	_cam(fr * from, fr * to, fov)

func _stand(id: String, at := Vector3(0, 1.0, 20.0)) -> void:
	w.teleport(Land.frame(id) * at, 0.0)
	await _secs(0.8)
	w.empire.rebuild_now(id)
	await _secs(2.5)

## a dealership with cars and people on every plot of the list: [plot, size, arch, rooms, look]
func _mk_dealer(id: String, size: String, arch: String, rooms: Array, look := {}) -> void:
	if not Land.owned(id):
		Land.buy(id)
	if Land.kind_of(id) != "":
		Land.demolish(id)
	var e := Dealers.build(id, size, arch, "Вектор " + arch)
	if e != "":
		print("build ", id, " ", e)
		return
	for r in rooms:
		e = Dealers.add_room(id, r)
		if e != "":
			print("room ", id, " ", r, " ", e)
	var b := Dealers.st(id)
	(b["look"] as Dictionary).merge(look, true)
	var cat := Dealers.catalogue()
	var k := 0
	while Dealers.room_for(b) > 3:
		var m := String(cat[(k * 17 + 3) % cat.size()])
		(b["stock"] as Array).append(Dealers.new_car(b, m, Dealers.any_color(m), Dealers.maker_price(m)))
		k += 1
	Dealers.fill(b)
	for r2 in Dealers.ROLE_ORDER:
		for j in Dealers.staff_max(b, r2):
			(b["staff"] as Array).append(Dealers.person(r2))
	Land.changed(id)

func _shot_dealers() -> void:
	w.hud.visible = false
	_brand()
	var only := OS.get_environment("ONLY").split(",", false)
	for q in [["mid", "m", "glass", ["office", "lounge"], {}], ["rust", "s", "loft", ["office"], {"facade": "8e4630", "wall": "9a5b3a", "floor": "6f7378", "accent": "ff6a00"}],
			["lag", "l", "classic", ["vip", "service"], {"wall": "d9d4c8", "floor": "b9b2a4", "accent": "f0d020"}], ["air3", "xl", "future", ["vip", "office", "store"], {"facade": "2a2d33", "accent": "2bb5c8"}],
			["farm2", "m", "cont", ["lounge", "store"], {"facade": "23425f", "accent": "ff6a00"}]]:
		var id := String(q[0])
		if not only.is_empty() and not id in only:
			continue
		_mk_dealer(id, q[1], q[2], q[3], q[4])
		await _stand(id)
		var p := Land.place(id)
		var d := float(p["d"]) * 0.5
		await _secs(3.0)
		_pcam(id, Vector3(26, 7, d + 14), Vector3(-2, 3, 0))
		await _pic("%s_a" % id)
		_pcam(id, Vector3(-60, 45, d + 20), Vector3(0, 0, -6), 60.0)
		await _pic("%s_b" % id)
		var s: Dictionary = w.empire.sites[id]
		var zc := float(s["info"]["zc"])
		var hw := float(s["info"]["w"]) * 0.5
		var hd := float(Dealers.size_row(Dealers.st(id))[2]) * 0.5
		_pcam(id, Vector3(hw - 1.5, 3.4, zc + hd - 1.5), Vector3(-hw * 0.4, 0.6, zc - hd * 0.4), 70.0)
		await _secs(0.5)
		await _pic("%s_c" % id)
		_pcam(id, Vector3(0.0, 1.8, zc - 1.0), Vector3(0.0, 1.2, zc - hd), 70.0)
		await _pic("%s_d" % id)
		_pcam(id, Vector3(hw + 24.0, 14.0, -float(p["d"]) * 0.5 - 6.0), Vector3(0, 2, zc - hd), 60.0)
		await _pic("%s_e" % id)

func _shot_wheels() -> void:
	w.hud.visible = false
	var o := RUNWAY + Vector3(30, 0, 0)
	w.teleport(o + Vector3(0, 0, 40), 0.0)
	await _secs(1.0)
	var m := String(Dealers.catalogue()[40])
	w.spawner.spawn(m, o, 0.0, Vehicle.Mode.PARKED, Color.RED, Color.WHITE)
	var n := EmpireWorld.car_node({"model": m, "color": "2a62d9"})
	add_child(n)
	n.global_position = Vector3(o.x + 3.5, GameWorld.ground_at(o), o.z)
	await _secs(1.0)
	_cam(o + Vector3(-3.0, 1.2, -5.0), o + Vector3(1.8, 0.3, 0), 50.0)
	await _pic("wheels")
	# one of every shape, both sides
	var seen := {}
	var k := 0
	for id in VehicleCatalog.ids():
		var sp := VehicleCatalog.spec(id)
		var key := String(sp.get("body", sp.get("style", "")))
		if String(sp["kind"]) != "car" or seen.has(key):
			continue
		seen[key] = id
		w.spawner.spawn(id, o + Vector3(-12.0 + (k % 6) * 4.2, 0, -14.0 - (k / 6) * 8.5), 0.5 if k % 2 == 0 else 2.6, Vehicle.Mode.PARKED, Color(Dealers.any_color(id)), Color.WHITE)
		k += 1
	print(seen)
	await _secs(1.0)
	for r in (k + 5) / 6:
		_cam(o + Vector3(-1.5, 2.6, -14.0 - r * 8.5 + 9.0), o + Vector3(-1.5, 0.3, -14.0 - r * 8.5), 75.0)
		await _pic("row%d" % r)

func _shot_factory() -> void:
	w.hud.visible = false
	_brand()
	Game.money = 2000000000
	var md := _model("Комета", "mid", {"c1": "e02020"})
	var m2 := _model("Караван", "suv", {"c1": "2a62d9"})
	var id := OS.get_environment("ONLY") if OS.get_environment("ONLY") != "" else "farm2"
	Land.buy(id)
	if Land.kind_of(id) == "":
		var e := Factory.build(id, "l" if Factory.fits(id, "l") else "m", "Вектор")
		if e != "":
			print("factory ", e)
	var b := Factory.st(id)
	while (b["lines"] as Array).size() < int(Factory.size_row(b)[2]):
		Factory.add_line(id)
	for k in (b["lines"] as Array).size():
		b["lines"][k]["tech"] = k % 4
		b["lines"][k]["m"] = md if k % 2 == 0 else m2
	for r in Factory.PLANT_ORDER:
		Factory.add_plant(id, r)
	b["staff"] = {"worker": 120, "eng": 4, "check": 3, "driver": 2}
	for k2 in Factory.MAT_ORDER:
		b["mats"][k2] = 600.0
	Factory.run(id)
	b["clock"] = Factory.now() - 8.0
	Factory.run(id)
	print("made ", b["made"], " bad ", b["bad"], " wip ", (b["lines"][0]["wip"] as Array).size(), " store ", b["store"])
	await _stand(id)
	await _secs(4.0)
	var p := Land.place(id)
	var dd := float(p["d"]) * 0.5
	_pcam(id, Vector3(60, 24, dd + 34), Vector3(0, 3, 0), 55.0)
	await _pic("f_a")
	_pcam(id, Vector3(-90, 70, -dd - 30), Vector3(0, 0, 0), 60.0)
	await _pic("f_b")
	var s: Dictionary = w.empire.sites[id]
	var c: Vector3 = s["info"]["lines"][0]["at"]
	for q in [["f_c", Vector3(5.0, 3.2, 26.0), Vector3(0, 1.0, 0.0)], ["f_d", Vector3(6.0, 2.4, -16.0), Vector3(0, 1.0, -28.0)], ["f_e", Vector3(5.5, 2.2, 4.0), Vector3(0, 1.0, -4.0)], ["f_f", Vector3(5.0, 2.4, 30.0), Vector3(0, 0.8, 22.0)]]:
		_pcam(id, c + (q[1] as Vector3), c + (q[2] as Vector3), 65.0)
		w.teleport(Land.frame(id) * (c + (q[1] as Vector3)) , 0.0)
		await _secs(1.5)
		await _pic(q[0])

func _shot_park() -> void:
	w.hud.visible = false
	Game.money = 2000000000
	var cat := Dealers.catalogue()
	var sets := [["mid2", "s", "glass", {"decor": "stripes"}], ["down", "m", "stone", {"wall": "2b2e35", "floor": "1c1d21", "ceil": "hex", "lamps": "cove", "decor": "race", "accent": "2bb5c8", "mark": "ffffff"}],
		["palm", "m", "green", {"wall": "f2f2ef", "floor": "e4e4e2", "ceil": "panel", "lamps": "spots", "decor": "plants", "mark": "3fa34d", "accent": "3fa34d"}], ["seco", "l", "metal", {"wall": "8f949b", "floor": "25405e", "ceil": "lines", "decor": "art", "accent": "ff6a00"}]]
	var only := OS.get_environment("ONLY").split(",", false)
	for q in sets:
		var id := String(q[0])
		if not only.is_empty() and not id in only:
			continue
		Land.buy(id)
		print(Parking.build(id, q[1], 3, 60, "Коллекция"))
		var b := Parking.st(id)
		b["arch"] = q[2]
		(b["look"] as Dictionary).merge(q[3], true)
		for x in Parking.EXTRA_ORDER:
			Parking.add_extra(id, x)
		for k in 46:
			var m := String(cat[(k * 13 + 5) % cat.size()])
			var r := Game.add_owned_vehicle(m, Color(Dealers.any_color(m)), Color("e5e5e5"))
			Parking.put(id, r, Parking.VIP0 + k if k < 5 else (Parking.SHOW0 + k - 5 if k < 9 else -1))
		await _stand(id)
		var d := float(Land.place(id)["d"]) * 0.5
		_pcam(id, Vector3(22, 6, d + 12), Vector3(-2, 2.5, d - 24), 55.0)
		await _pic("%s_a" % id)
		await w.empire.garage.walk_in(id)
		await _secs(5.0)
		var L := ParkBuild.half(b)
		for v in [["b", Vector3(L - 3.0, 2.2, 8.9), Vector3(-L, 0.4, 7.0)], ["c", Vector3(-L + 2.0, 2.4, -9.0), Vector3(L, 0.4, -10.0)], ["d", Vector3(-L - 1.0, 2.4, -8.9), Vector3(-L - 24.0, 0.6, -8.9)], ["e", Vector3(-L - 1.0, 2.6, 8.9), Vector3(-L - 24.0, 0.8, 8.9)], ["f", Vector3(-12.0, 2.6, 21.6), Vector3(12.0, -2.0, 21.6)], ["g", Vector3(L - 14.0, 2.6, 21.6), Vector3(L, 1.0, 21.0)]]:
			_cam(ParkWorld.ORIGIN + (v[1] as Vector3), ParkWorld.ORIGIN + (v[2] as Vector3), 70.0)
			w.player.global_position = ParkWorld.ORIGIN + (v[1] as Vector3) - Vector3(0, 2.0, 0)
			await _secs(2.0)
			await _pic("%s_%s" % [id, v[0]])
		w.interactions.leave_interior(true)
		await _secs(0.5)

func _shot_panel() -> void:
	_brand()
	Game.money = 2000000000
	_mk_dealer("mid", "m", "glass", ["office"])
	Land.buy("mid2")
	Land.buy("farm2")
	for q in [["mid", "dealer", "size", "out"], ["mid", "dealer", "rooms", "top"], ["mid", "dealer", "look", "in"], ["mid2", "parking", "size", "out"], ["mid2", "parking", "marks", "in"], ["farm2", "factory", "size", "out"]]:
		var bp := BuildPanel.open(w, q[0], q[1])
		await get_tree().create_timer(0.4, true).timeout
		bp._go(q[2])
		await get_tree().create_timer(0.2, true).timeout
		bp.look_from(q[3])
		await get_tree().create_timer(1.0, true).timeout
		await _pic("p_%s_%s" % [q[1], q[2]])
		bp.close()
		await _secs(0.2)
	for a in ["", "site_mid"]:
		w.hud.open_phone("empire", a)
		await _secs(0.5)
		await _pic("ph_%s" % (a if a != "" else "home"))
		w.hud._close_overlay()
	Game.owned_vehicles.clear()
	Game.add_owned_vehicle(String(Dealers.catalogue()[40]), Color("b01418"), Color("e5e5e5"))
	CollectionView.open(w, PhoneSites.collection())
	await get_tree().create_timer(1.0, true).timeout
	await _pic("coll")
	w.hud._close_overlay()

# ------------------------------------------------------------------ languages
func _emp_lang() -> void:
	var was := Lang.code
	var keys: Array = JSON.parse_string(FileAccess.get_file_as_string("res://lang/keys.json"))
	var ph := RegEx.create_from_string("%[-+0-9.]*[sdf]")
	var many := keys.filter(func(k: String) -> bool: return ph.search(k) != null)
	var broken := []
	var slow := 0.0
	for x: Array in Lang.built_in():
		var c := String(x[0])
		if c == "ru":
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://lang/%s.json" % c))
		if not d is Dictionary or (d["t"] as Array).size() != keys.size():
			broken.append(c)
			continue
		# every number and name of a sentence has its place in the translation
		for i in keys.size():
			var n := ph.search_all(String(keys[i])).size()
			for q in n:
				if not String(d["t"][i]).contains("{%d}" % (q + 1)):
					broken.append("%s: %s" % [c, keys[i]])
			if String(d["t"][i]).strip_edges() == "" and String(keys[i]) != "а":
				broken.append("%s empty: %s" % [c, keys[i]])
		var t0 := Time.get_ticks_msec()
		Lang.use(c)
		slow = maxf(slow, Time.get_ticks_msec() - t0)
		if Lang.t("Настройки") == "Настройки" and c != "bg":
			broken.append(c + " no settings")
	_check("every language loads, nothing is lost in %d texts with numbers" % many.size(), broken.is_empty(), "%d languages, slowest %d ms  %s" % [Lang.built_in().size(), slow, broken.slice(0, 5)])
	Lang.use("en")
	for q in [["Продолжить", "Continue"], ["НАСТРОЙКИ", "SETTINGS"], ["Гонка: Береговой спринт ($1500)", "$1500"], ["Скорость: 90 км/ч", "90 km/h"], ["[E] Войти: Кафе «Луна»", "Cafe \"Luna\""], ["Мощность: 550 л.с.", "550 hp"]]:
		_check("«%s» in English" % q[0], Lang.t(q[0]).contains(q[1]) and RegEx.create_from_string("[А-Яа-я]").search(Lang.t(q[0])) == null, Lang.t(q[0]))
	_check("names of the player are left alone", Lang.t("Zorro 77") == "Zorro 77")
	# the texts on the screen change at once, without a restart
	var p := LanguagePanel.open(w)
	await _frames(3)
	var shown := func(text: String) -> bool:
		for b in p.find_children("*", "Button", true, false):
			if (b as Button).atr((b as Button).text) == text and (b as Button).is_visible_in_tree():
				return true
		return false
	_check("the window is in English", shown.call("Close"))
	p.choose("pl")
	await _frames(2)
	_check("a click on Polski: everything is in Polish", shown.call("Zamknij") or not shown.call("Close"), Lang.t("Закрыть"))
	var cf := ConfigFile.new()
	cf.load(Settings.config_dir.path_join("settings.cfg"))
	_check("the choice is saved", str(Settings.g("language")) == "pl" and FileAccess.get_file_as_string(Settings.config_dir.path_join("settings.cfg")).contains("\"pl\""))
	p._find.text = "ukr"
	p._fill()
	await _frames(2)
	_check("search finds Ukrainian", p._list.get_child_count() == 1 and p._list.get_child(0).get_meta("code") == "uk", str(p._list.get_child_count()))
	# a language of one's own
	var file := Lang.dir().path_join("Клингонский.csv")
	if FileAccess.file_exists(file):
		DirAccess.remove_absolute(file)
	p._find.text = ""
	p._name.text = "Клингонский"
	p._make()
	_check("a table for a new language is made", FileAccess.file_exists(file) and FileAccess.get_file_as_string(file).count("\n") > keys.size())
	_check("the same language twice: refused", Lang.make_template("Клингонский") != "")
	var tab := FileAccess.get_file_as_string(file).replace("Настройки;Settings;", "Настройки;Settings;SeH 100%")
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(tab)
	f.close()
	p.choose("own_Клингонский")
	_check("the own language works, the rest is English", Lang.t("Настройки") == "SeH 100%" and Lang.t("Продолжить") == "Continue", Lang.t("Настройки"))
	DirAccess.remove_absolute(file)
	Lang.use("own_Клингонский")
	_check("the file is gone: back to Russian", Lang.code == "ru" and Lang.t("Настройки") == "Настройки")
	# reading from right to left does not turn the screen round
	Lang.use("ar")
	await _frames(2)
	_check("Arabic keeps the layout", not p.is_layout_rtl() and Lang.t("Настройки") != "Настройки")
	p.close()
	await _frames(2)
	# what it costs: the texts of a drive
	Lang.use("en")
	var t1 := Time.get_ticks_usec()
	for i in 500:
		Lang.t("GPS → Больница Святой Марии: %.1f км" % (i * 0.1))
	var us := (Time.get_ticks_usec() - t1) / 500.0
	_check("a new text costs less than a millisecond", us < 1000.0, "%.0f us" % us)
	Settings.set_value("language", was, false)
	Settings.save_config()
	Lang.use(was)
	_check("back in Russian nothing is translated", Lang.t("Гонка: x") == "Гонка: x" or was != "ru")

## LANGS=pl,de: the main screens in several languages
func _shot_lang() -> void:
	w.teleport(Vector3(-150, 5, 410), 0.0)
	await _secs(1.5)
	for l in OS.get_environment("LANGS").split(",", false):
		Lang.use(l)
		w.hud.objective("Гонка: Береговой спринт ($1500)") if w.hud.has_method("objective") else null
		w.hud.open_phone()
		await _secs(0.8)
		await _shot("phone_" + l)
		w.hud.open_phone("bank")
		await _secs(0.8)
		await _shot("bank_" + l)
		w.hud.close_all()
		CarStudio.open(w, "", "engine")
		await _secs(0.8)
		await _shot("studio_" + l)
		w.hud.close_all()
		var sp := SettingsPanel.new()
		var cl := CanvasLayer.new()
		cl.layer = 80
		add_child(cl)
		cl.add_child(sp)
		await _secs(0.4)
		await _shot("settings_" + l)
		cl.queue_free()
		var p := LanguagePanel.open(w)
		await _secs(0.4)
		await _shot("lang_" + l)
		p.close()
		await _secs(0.3)
	main.show_menu()
	for l in OS.get_environment("LANGS").split(",", false):
		Lang.use(l)
		main.show_menu()
		await _secs(0.5)
		await _shot("menu_" + l)

## own cars from the driver's seat
func _shot_inside() -> void:
	_brand()
	var i := 0
	for b in ["hatch", "mid", "suv", "hyper"]:
		if not b in AutoBrand.BODY_ORDER:
			continue
		var id := _model("И%d" % i, b, {})
		var v := w.spawner.spawn(id, RUNWAY + Vector3(i * 9.0, 0, 0), 0.0, Vehicle.Mode.PARKED)
		await _secs(0.5)
		pl.enter_vehicle(v)
		pl._cam_mode = 2
		pl.yaw = v.global_rotation.y
		await _secs(1.2)
		await _shot("in_%s" % b)
		pl._cam_mode = 0
		pl.exit_vehicle(true)
		await _secs(0.3)
		i += 1

# ------------------------------------------------------------------ «Мои машины» in the cheat window
func _find_btn(n: Node, text: String) -> Button:
	if n is Button and (n as Button).is_visible_in_tree():
		if (n as Button).text == text or n.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == text):
			return n
	for c in n.get_children():
		var r := _find_btn(c, text)
		if r != null:
			return r
	return null

func _emp_cheat() -> void:
	Settings.set_value("cheat_window", true, false)
	Settings.changed.emit()
	var cw := w.hud.cheat_window
	var ch := w.cheats
	cw.open_window()
	cw.show_tab(10)
	await _secs(0.5)
	_check("ec_tab", cw.tabs.get_current_tab_control().name == "Завод и салон", "")
	_check("ec_nothing", not ch.stock_dealers("", "", 5) and not ch.gift_building("factory") and not ch.parking_max() and not ch.stock_from_works(""), ch.last_text)
	_brand()
	_check("ec_gift_dealer", ch.gift_building("dealer") and Dealers.owned().size() == 1 and not (Dealers.st(Dealers.owned()[0])["staff"] as Array).is_empty(), ch.last_text)
	_check("ec_no_models", not ch.stock_dealers("", "", 5), ch.last_text)
	var a := _model("Стрела", "coupe")
	var c := _model("Буйвол", "suv")
	var d := String(Dealers.owned()[0])
	var b := Dealers.st(d)
	var cash := Game.money
	cw.stock_model(a)
	await _secs(0.4)
	cw._e_count.value = 3
	_find_btn(cw, "▶ Поставить в салон").pressed.emit()
	var mine := func(m: String) -> int: return ((b["stock"] as Array) + (b["slots"] as Array)).filter(func(q: Variant) -> bool: return q != null and String(q["m"]) == m).size()
	_check("ec_stock_one", mine.call(a) == 3 and mine.call(c) == 0 and Dealers.shown(b) == 3 and Game.money == cash, "%d / %d, %s" % [mine.call(a), Dealers.shown(b), ch.last_text])
	cw._e_model.select(0)
	_find_btn(cw, "▶ Поставить в салон").pressed.emit()
	_check("ec_stock_turn", mine.call(a) == 5 and mine.call(c) == 1, "%d / %d" % [mine.call(a), mine.call(c)])
	# as many as there is room for, then without an end
	ch.stock_dealers(d, a, 1000)
	var full := Dealers.count(b)
	_check("ec_full", full == Dealers.yard(b) + Dealers.slot_count(b) and not ch.stock_dealers(d, a, 1), "%d, %s" % [full, ch.last_text])
	ch.empire_room(true)
	ch.stock_dealers(d, a, 1000)
	_check("ec_endless_room", Dealers.count(b) == full + 1000 and EmpireCheat.num(Dealers.room_for(b)) == "∞", "%d" % Dealers.count(b))
	# they really stand there
	var fr := Land.frame(d)
	w.teleport(fr * Vector3(0, 1.0, float(Land.place(d)["d"]) * 0.5 - 4.0), Land.place(d)["yaw"])
	await _secs(4.0)
	var seen: int = (w.empire.sites[d]["cars"] as Dictionary).size() if w.empire.sites.has(d) else 0
	_check("ec_seen", seen > 20, "%d cars, %.1f ms a frame" % [seen, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	# the works: speed, materials, room
	_check("ec_gift_works", ch.gift_building("factory") and Factory.owned().size() == 1, ch.last_text)
	var f := String(Factory.owned()[0])
	var fb := Factory.st(f)
	fb["staff"]["worker"] = 60
	fb["night"] = true
	fb["direct"] = false
	Factory.set_job(f, 0, a)
	ch.empire_room(false)
	var p1 := Factory.pace(fb, fb["lines"][0])
	var made := {}
	for k: int in [1, 10]:
		ch.empire_speed(k)
		fb["mats"] = {"steel": 9000.0, "parts": 9000.0, "plast": 9000.0, "paint": 9000.0}
		fb["store"] = {}
		Factory.run(f)
		var m0 := int(fb["made"]) + int(fb["bad"])
		Game.skip_hours(6.0)
		Factory.run(f)
		made[k] = int(fb["made"]) + int(fb["bad"]) - m0
	_check("ec_speed", absf(Factory.pace(fb, fb["lines"][0]) - p1 * 10.0) < 0.01 and int(made[10]) >= int(made[1]) * 6 and int(made[10]) > 20, str(made) + " %.1f" % p1)
	fb["mats"] = {"steel": 0.0, "parts": 0.0, "plast": 0.0, "paint": 0.0}
	fb["lines"][0]["wip"] = []
	fb["buy"] = false
	fb["store"] = {}
	var m1 := int(fb["made"])
	Game.skip_hours(2.0)
	Factory.run(f)
	_check("ec_no_mats", int(fb["made"]) == m1 and Factory.why_idle(fb, fb["lines"][0]) == "нет материалов", Factory.why_idle(fb, fb["lines"][0]))
	ch.empire_mats(true)
	Game.skip_hours(4.0)
	Factory.run(f)
	_check("ec_endless_mats", int(fb["made"]) > m1 + 10 and float(fb["mats"]["paint"]) == 0.0, "%d" % (int(fb["made"]) - m1))
	Game.skip_hours(20.0)
	Factory.run(f)
	_check("ec_store_full", Factory.stored(fb) == Factory.store_room(fb), "%d" % Factory.stored(fb))
	ch.empire_room(true)
	Game.skip_hours(6.0)
	Factory.run(f)
	_check("ec_store_endless", Factory.stored(fb) > int(Factory.size_row(fb)[4]) + 50 and Factory.buy_mat(f, "paint", 50000.0) == "" and float(fb["mats"]["paint"]) == 50000.0, "%d, paint %.0f" % [Factory.stored(fb), float(fb["mats"]["paint"])])
	var n0 := Dealers.count(b)
	var st0 := Factory.stored(fb)
	_check("ec_from_works", ch.stock_from_works("") and Factory.stored(fb) == 0 and Dealers.count(b) == n0 + st0, "%s" % ch.last_text)
	# the line at ten times the speed while one looks at it
	w.teleport(Land.frame(f) * Vector3(0, 1.0, float(Land.place(f)["d"]) * 0.5 - 6.0), Land.place(f)["yaw"])
	await _secs(5.0)
	var m2 := int(fb["made"]) + int(fb["bad"])
	var worst := 0.0
	var tm := Game.time_hours
	for i in 1800:
		await get_tree().physics_frame
		worst = maxf(worst, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	_check("ec_line_seen", int(fb["made"]) + int(fb["bad"]) > m2, "%d cars in %.2f h, worst frame %.1f ms" % [int(fb["made"]) + int(fb["bad"]) - m2, Game.time_hours - tm, worst])
	# phone, parking, saving
	w.hud.open_phone("empire")
	await _secs(0.3)
	w.hud.close_all()
	Land._hand_over("south", Land.offer("south"), 0)
	_check("ec_parking", ch.parking_max() and Parking.capacity("south") >= 1440, "%d" % Parking.capacity("south"))
	_check("ec_save", w.try_save(3), "")
	var js := JSON.stringify(Game.life["empire"]["cheat"])
	Game.life["empire"]["cheat"] = {}
	_check("ec_load", Game.load_game(3) and EmpireCheat.mats() and EmpireCheat.room() and EmpireCheat.speed() == 10, js)
	await _secs(0.6)
	_check("ec_toggles", (cw._toggles["emp_mats"][0] as CheckButton).button_pressed and (cw._toggles["emp_room"][0] as CheckButton).button_pressed, "")
	_check("ec_width", cw.content_min_width() <= 400.0, "%.0f" % cw.content_min_width())
	Settings.set_value("cheat_window", false, false)
	Settings.changed.emit()

func _emp_mycars() -> void:
	Settings.set_value("cheat_window", true, false)
	Settings.changed.emit()
	var cw := w.hud.cheat_window
	cw.open_window()
	cw.show_tab(9)
	await _secs(0.5)
	var my: MyCars = cw.mine
	_check("mc_tab", cw.tabs.get_current_tab_control().name == "Мои машины" and w.hud.find_children("*", "CheatWindow", true, false).size() == 1, "")
	_check("mc_empty", my.cards.is_empty() and my._none.visible, my._none.text)
	_brand()
	var a := _model("Стрела", "coupe", {"hp": 400, "engine": "v8", "rimd": 21, "tyres": "slick", "rimm": "carbon", "c1": "ff0000", "c2": "00ff00"})
	var b := _model("Буйвол", "suv", {"hp": 300, "engine": "v6"})
	var c := _model("Молния", "proto", {})
	var dr := AutoBrand.new_design("sedan")
	dr["name"] = "Черновик"
	AutoBrand.save_draft(dr)
	await _secs(0.6)
	_check("mc_listed", my.cards.size() == 3 and my.cards.has(a) and my.cards.has(b) and my.cards.has(c), "%d" % my.cards.size())
	var all := ""
	for l in (my.cards[a]["root"] as Control).find_children("*", "Label", true, false):
		all += (l as Label).text + "|"
	var f := AutoBrand.figures(VehicleCatalog.spec(a))
	_check("mc_facts", all.contains("Вектор Стрела") and all.contains("Купе") and all.contains("400 л.с.") and all.contains("%d км/ч" % int(f["top"])) and all.contains("0–100") and all.contains("R21") and all.contains("Карбон".to_lower())
		and all.contains(String(Tyres.DATA["slick"]["name"])) and (my.cards[a]["root"] as Control).find_children("*", "BrandLogo", true, false).size() == 1, all)
	# order, search, favourites
	_check("mc_sort_hp", MyCars.pick("", "hp") == [c, a, b], str(MyCars.pick("", "hp")))
	var tops := MyCars.pick("", "top").map(func(i: String) -> float: return float(MyCars.figures(i)["top"]))
	_check("mc_sort_top", tops[0] >= tops[1] and tops[1] >= tops[2], str(tops))
	_check("mc_sort_type", MyCars.pick("", "type") == [b, c, a], "")
	_check("mc_sort_new", MyCars.pick("", "new") == [c, b, a] and MyCars.pick("", "name") == [b, c, a], "")
	my.find.text = "буй"
	my.find.text_changed.emit("буй")
	_check("mc_search", my.cards.keys() == [b], str(my.cards.keys()))
	my.find.text = ""
	my.rebuild()
	_find_btn(my.cards[b]["root"], "★").pressed.emit()
	await _secs(0.5)
	_check("mc_fav", MyCars.pick("", "hp") == [b, c, a] and MyCars.pick("", "hp", true) == [b], "")
	# into the world: in the street, on a slope, beside a wall, between cars, from a driver's seat
	var rd: Vector3 = w.gen.nearest_road_point(Vector3(-150, 5, 410))[2]
	var spots := {"street": rd + Vector3(0, 0.6, 0), "beach": Vector3(2150, 5, -300), "suburb": Vector3(-2450, 5, 650), "home": w.player.global_position, "isle": Vector3(-2400, 6, 12240)}
	var bad := []
	for k: String in spots:
		w.teleport(spots[k], 0.7)
		await _secs(1.2)
		var from := w.player.global_position
		_find_btn(my.cards[a]["root"], (my.cards[a]["call"] as Button).text).pressed.emit()
		var v := w.cheats.called(a)
		if v == null:
			bad.append("%s: none (%s)" % [k, w.cheats.last_text])
			continue
		var p0 := v.global_position
		var d0 := p0.distance_to(from)
		await _secs(1.5)
		var rest := v.global_position
		var g := GameWorld.ground_at(rest + Vector3(0, 2, 0))
		var tilt := v.global_basis.y.y
		if d0 > 40.0 or absf(rest.y - p0.y) > 0.6 or Vector2(rest.x - p0.x, rest.z - p0.z).length() > 0.7 or absf(rest.y - g) > 0.7 or tilt < 0.9 or v.health < v.max_health * 0.98:
			bad.append("%s: %.1f m, sank %.2f, moved %.2f, over ground %.2f, up %.2f, health %.0f" % [k, d0, p0.y - rest.y, Vector2(rest.x - p0.x, rest.z - p0.z).length(), rest.y - g, tilt, v.health])
		# one of each only
		var n := 0
		for q in w.cheats.cars:
			if is_instance_valid(q) and not (q as Node).is_queued_for_deletion() and (q as Vehicle).model_id == a:
				n += 1
		if n != 1:
			bad.append("%s: %d copies" % [k, n])
	_check("mc_spawn_places", bad.is_empty(), str(bad))
	# everything the constructor saved is on it, and it drives
	w.teleport(RUNWAY, -PI * 0.5)
	await _secs(1.0)
	my.drive.button_pressed = true
	w.cheats.call_own(a, my.drive.button_pressed)
	await _secs(1.0)
	var car := w.player.vehicle
	_check("mc_at_wheel", car != null and car == w.cheats.called(a) and car.model_id == a, "")
	var m := AutoBrand.model(a)
	_check("mc_parts", car.color1.is_equal_approx(Color(String(m["c1"]))) and car.color2.is_equal_approx(Color(String(m["c2"]))) and String(RaceSetup.of(VehicleCatalog.spec(a), car.upgrades)["tyre"]) == "slick"
		and is_equal_approx(car.mass, float(VehicleCatalog.spec(a)["mass"])), "%s mass %.0f / %.0f" % [car.color1, car.mass, VehicleCatalog.spec(a)["mass"]])
	var start := car.global_position
	Input.action_press("move_forward")
	await _secs(6.0)
	Input.action_release("move_forward")
	_check("mc_drives", car.global_position.distance_to(start) > 80.0, "%.0f m, %.0f km/h" % [car.global_position.distance_to(start), car.linear_velocity.length() * 3.6])
	# called again while driving it: a fresh one, still at the wheel
	car.health = 300.0
	w.cheats.call_own(a, false)
	await _secs(0.5)
	_check("mc_again_driving", w.player.vehicle != null and w.player.vehicle != car and w.player.vehicle.model_id == a and w.player.vehicle.health > 300.0, "")
	my.tick()
	_check("mc_again_button", my.again.visible and my.again.text.contains("Стрела"), my.again.text)
	# edited in the constructor: the card follows, the next call is the new car
	var e := AutoBrand.model(a).duplicate(true)
	e["hp"] = 520
	e["name"] = "Стрела II"
	_check("mc_edit", AutoBrand.save_model(e) == "", "")
	await _secs(0.6)
	all = ""
	for l2 in (my.cards[a]["root"] as Control).find_children("*", "Label", true, false):
		all += (l2 as Label).text + "|"
	_check("mc_follows", all.contains("Стрела II") and all.contains("520 л.с.") and my.cards.size() == 3, all)
	_find_btn(my.cards[a]["root"], "Убрать").pressed.emit()
	await _secs(0.5)
	_check("mc_removed", w.cheats.called(a) == null and w.player.vehicle == null and not (my.cards[a]["off"] as Button).visible, "")
	w.cheats.call_own(b)
	w.cheats.call_own(c)
	await _secs(0.3)
	_check("mc_two", w.cheats.called_count() == 2 and w.cheats.called(b).global_position.distance_to(w.cheats.called(c).global_position) > 2.0, "%d, %s" % [w.cheats.called_count(), w.cheats.last_text])
	_find_btn(my, "Убрать все").pressed.emit()
	await _secs(0.3)
	_check("mc_all_gone", w.cheats.called_count() == 0, "")
	# refused politely where there is no room
	w.cheats.call_own("own_999")
	_check("mc_unknown", not w.cheats.last_ok, w.cheats.last_text)
	# deleting asks first; a car that was built keeps its papers, the list forgets the model
	Game.add_owned_vehicle(b, Color.RED, Color.WHITE)
	w.cheats.call_own(b)
	_find_btn(my.cards[b]["root"], "Изменить").pressed.emit()
	await _secs(0.3)
	var st := w.hud.find_children("*", "CarStudio", true, false)[0] as CarStudio
	st._ask_delete()
	await _secs(0.1)
	_check("mc_asks", is_instance_valid(st._ask) and AutoBrand.models().size() == 3, "")
	_find_btn(st._ask, "Нет, оставить").pressed.emit()
	await _secs(0.2)
	_check("mc_kept", AutoBrand.models().size() == 3 and not is_instance_valid(st._ask), "")
	st._ask_delete()
	await _secs(0.1)
	_find_btn(st._ask, "Да, удалить").pressed.emit()
	await _secs(0.7)
	_check("mc_deleted", AutoBrand.models().size() == 2 and not my.cards.has(b) and not AutoBrand.favs().has(b) and w.cheats.called(b) == null and VehicleCatalog.all().has(b) and not AutoBrand.can_make(b), "a built one keeps the drawings on file")
	w.hud.open_phone("empire")
	await _secs(0.2)
	PhoneEmpire._me.ui.push("x", PhoneEmpire._me._model.bind(c))
	await _secs(0.2)
	_find_btn(w.hud, "Удалить модель…").pressed.emit()
	await _secs(0.2)
	_check("mc_phone_asks", AutoBrand.models().size() == 2 and _find_btn(w.hud, "Да, удалить") != null, "")
	_find_btn(w.hud, "Да, удалить").pressed.emit()
	await _secs(0.6)
	_check("mc_phone_deleted", AutoBrand.models().size() == 1 and not my.cards.has(c), "")
	w.hud.close_all()
	# after a restart
	AutoBrand.set_fav(a, true)
	w.cheats.call_own(a)
	_check("mc_save", w.try_save(3), w.cheats.last_text)
	Game.life = LifeState.defaults()
	AutoBrand.register_all()
	await _secs(0.5)
	_check("mc_new_game", my.cards.is_empty(), "")
	Game.load_game(3)
	await _secs(0.6)
	_check("mc_loaded", my.cards.keys() == [a] and AutoBrand.favs() == [a] and VehicleCatalog.all().has(b) and not VehicleCatalog.all().has(c) and String(AutoBrand.st()["last_call"]) == a, "%s last %s" % [my.cards.keys(), AutoBrand.st().get("last_call")])
	Game.owned_vehicles = Game.owned_vehicles.filter(func(r: Dictionary) -> bool: return String(r["model"]) != b)
	AutoBrand.register_all()
	_check("mc_last_gone", not VehicleCatalog.all().has(b), "")
	# very many
	for i in 150:
		var d := AutoBrand.new_design(AutoBrand.BODY_ORDER[i % AutoBrand.BODY_ORDER.size()])
		d["name"] = "Серия %d" % i
		Game.money = 100000000
		AutoBrand.save_model(d)
	var t0 := Time.get_ticks_usec()
	my.rebuild()
	var t1 := Time.get_ticks_usec()
	await _secs(1.0)
	var t2 := Time.get_ticks_usec()
	my.tick()
	_check("mc_many", my._ids.size() == 151 and my.cards.size() < 60, "%d in the list, %d cards, first %.1f ms, tick %.2f ms" % [my._ids.size(), my.cards.size(), (t1 - t0) / 1000.0, (Time.get_ticks_usec() - t2) / 1000.0])
	for i2 in 60:
		my._scroll.scroll_vertical = 1000000
		await _secs(0.3)
	_check("mc_scrolls_to_end", my.cards.size() == 151, "%d" % my.cards.size())

func _shot_empcheat() -> void:
	Settings.set_value("cheat_window", true, false)
	Settings.changed.emit()
	_brand()
	var a := _model("Стрела", "coupe", {"c1": "b01418"})
	_model("Буйвол", "suv", {"c1": "0f5c3a"})
	w.cheats.gift_building("dealer")
	w.cheats.empire_room(true)
	w.cheats.stock_dealers("", "", 200)
	var d := String(Dealers.owned()[0])
	w.teleport(Land.frame(d) * Vector3(0, 1.0, float(Land.place(d)["d"]) * 0.5 - 2.0), Land.place(d)["yaw"])
	var cw := w.hud.cheat_window
	cw.open_window()
	cw.stock_model(a)
	await _secs(9.0)
	await _pic("empcheat")
	cw.size = Vector2(390, 640)
	cw.position = Vector2(870, 40)
	w.cheats.gift_building("factory")
	var f := String(Factory.owned()[0])
	Factory.st(f)["staff"]["worker"] = 60
	Factory.st(f)["night"] = true
	for i in (Factory.st(f)["lines"] as Array).size():
		Factory.set_job(f, i, a)
	w.cheats.empire_mats(true)
	w.cheats.empire_speed(10)
	w.teleport(Land.frame(f) * Vector3(0, 1.0, -6.0), Land.place(f)["yaw"])
	await _secs(12.0)
	await _pic("empcheat_works")
	cw.show_tab(9)
	await _secs(2.0)
	await _pic("empcheat_card")

func _shot_mycars() -> void:
	Settings.set_value("cheat_window", true, false)
	Settings.changed.emit()
	_brand()
	_model("Стрела", "coupe", {"hp": 400, "engine": "v8", "rimd": 21, "tyres": "slick", "rimm": "carbon", "c1": "b01418"})
	var b := _model("Буйвол", "suv", {"hp": 300, "engine": "v6", "c1": "0f5c3a"})
	_model("Молния", "proto", {"c1": "f0b414"})
	var h := _model("Империал Гранд Лимузин", "luxury", {"c1": "0c0c0e"})
	AutoBrand.set_fav(b, true)
	w.teleport((w.gen.nearest_road_point(Vector3(-150, 5, 410))[2] as Vector3) + Vector3(0, 0.6, 0), 0.7)
	var cw := w.hud.cheat_window
	cw.open_window()
	cw.show_tab(9)
	await _secs(1.0)
	w.cheats.call_own(h)
	await _secs(6.0)
	await _pic("mycars")
	cw.size = Vector2(420, 640)
	cw.position = Vector2(850, 40)
	await _secs(2.0)
	await _pic("mycars_tall")
	(cw.mine._scroll).scroll_vertical = 100000
	await _secs(1.5)
	await _pic("mycars_end")
	CarStudio.open(w, b)
	await _secs(1.5)
	(w.hud.find_children("*", "CarStudio", true, false)[0] as CarStudio)._ask_delete()
	await _secs(0.5)
	await _pic("mycars_studio")
