extends "res://scripts/core/life_test.gd"
## Tests of the big updates (own cars, dealerships, factory, parking, racing, islands, air travel, own companies),
## by groups that can run side by side: --autotest=emp_design | emp_drive | … | emp_all; emp_shots takes pictures

const EMP := ["emp_design", "emp_drive", "emp_studio", "emp_lang"]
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
	for g in EMP:
		if (mode == g or mode == "emp_all") and has_method("_" + g):
			Game.money = 100000000
			await call("_" + g)
	if mode == "emp_shots":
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
