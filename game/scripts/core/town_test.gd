extends "res://scripts/core/rescue_test.gd"
## Tests of the player's own city: --autotest=town_… ; town_shots takes pictures

const TOWN := ["town_num", "town_world", "town_bus", "town_ui", "town_save"]

func _groups() -> Array:
	return TOWN + (["town_shots"] if mode == "town_shots" else [])

func _ok(e: String) -> void:
	_need(e)

func _finish_all() -> void:
	for q: Dictionary in (OwnCity.st()["lots"] as Dictionary).values():
		q["left"] = minf(float(q["left"]), 0.01)
	OwnCity.tick(0.05)

## a small real city: streets round nine blocks north of the pier and what people need in it
func _start(big := true) -> void:
	Game.money = 2000000000
	_ok(OwnCity.found("Тестоград"))
	for i in range(4, 8):
		_ok(OwnCity.lay(OwnCity.road_key("h", i, 8), 0) if i in [6, 5, 7] else "")
	_ok(OwnCity.lay(OwnCity.road_key("h", 4, 8), 0))
	for i2: int in [4, 5, 7, 8]:
		_ok(OwnCity.lay(OwnCity.road_key("v", i2, 7), 0))
	for i3: int in [6]:
		_ok(OwnCity.lay(OwnCity.road_key("v", i3, 7), 1))
	for i4 in range(4, 8):
		_ok(OwnCity.lay(OwnCity.road_key("h", i4, 7), 0))
	if big:
		for q: Array in [[4, 8, "houses"], [5, 8, "flats"], [6, 8, "shops"], [7, 8, "power"], [4, 7, "flats"], [5, 7, "park"], [6, 7, "office"], [7, 7, "school"]]:
			_ok(OwnCity.build(q[0], q[1], q[2]))

func _town_num() -> void:
	_check("none", not OwnCity.has() and OwnCity.worth() == 0 and OwnCity.book().is_empty(), "")
	Game.money = 1000
	Bank.st()["balance"] = 0
	_check("poor", OwnCity.found("Город") != "", "")
	_check("not_founded", not OwnCity.has(), "")
	Game.money = 2000000000
	_check("no_name", OwnCity.found(" ") != "", "")
	var m0 := Game.funds()
	_ok(OwnCity.found("Тестоград"))
	_check("found", OwnCity.has() and absi(m0 - Game.funds() - OwnCity.LAND) < 5000 and OwnCity.title() == "Тестоград", "%d" % (m0 - Game.funds()))
	_check("twice", OwnCity.found("Ещё") != "", "")
	_check("no_street", OwnCity.build(4, 8, "houses") != "", "")
	_check("foreign_land", OwnCity.build(0, 0, "houses") != "" and OwnCity.lay("h0.0", 0) != "", "")
	_check("not_joined", OwnCity.lay("h5.7", 0) != "", OwnCity.lay("h5.7", 0))
	_check("far_zone", OwnCity.buy_zone(1) != "" and OwnCity.buy_zone(7) != "", "")
	_ok(OwnCity.lay("h6.8", 0))
	_check("street", OwnCity.has_road("h6.8") and OwnCity.lay("h6.8", 0) != "", "")
	_check("locked_kind", OwnCity.build(6, 8, "sky") != "", OwnCity.can_build(6, 8, "sky"))
	_ok(OwnCity.build(6, 8, "houses"))
	_check("taken", OwnCity.build(6, 8, "park") != "", "")
	OwnCity.tick(0.5)
	_check("is_being_built", not OwnCity.ready(OwnCity.lot("102")) and float(OwnCity.now()["rooms"]) == 0.0, str(OwnCity.lot("102")))
	OwnCity.tick(0.6)
	_check("is_built", OwnCity.ready(OwnCity.lot("102")) and float(OwnCity.now()["rooms"]) == 64.0, str(OwnCity.now()["rooms"]))
	_check("needed_street", OwnCity.tear("v6.8") != "" and OwnCity.tear("h5.5") != "", OwnCity.tear("v6.8"))
	var b0 := Game.funds()
	_ok(OwnCity.raze("102"))
	_check("raze_pays_half", Game.funds() - b0 == 190000 and OwnCity.lot("102").is_empty(), str(Game.funds() - b0))
	# a whole city, day after day, without gifts
	Game.life.erase("mycity")
	OwnCity._seen = -1
	OwnCity.rev += 1
	_start()
	_finish_all()
	for h in 24 * 6:
		OwnCity.tick(1.0)
	var m := OwnCity.now()
	print("LINE village: pop %d of %d, joy %d, jobs %d, net %d, paid %d, needs %s" % [int(m["pop"]), int(m["rooms"]), int(m["joy"]), int(m["jobs"]), int(m["net"]), int(OwnCity.st()["paid"]), m["need"]])
	_check("people_come", float(m["pop"]) > 500.0, str(m["pop"]))
	_check("earns", float(m["net"]) > 0.0, str(m["net"]))
	var pay := float(int(OwnCity.st()["paid"]) - OwnCity.LAND) / maxf(float(m["net"]), 1.0)
	print("LINE village pays back in %.0f days (without the land)" % pay)
	_check("pay_village", pay > 60.0 and pay < 330.0, "%.0f days" % pay)
	_check("rank", int(OwnCity.st()["rank"]) >= 2, str(OwnCity.st()["rank"]))
	# high taxes drive people away, none bring them
	var j0 := float(m["joy"])
	OwnCity.set_tax(20)
	_check("taxes_hurt", float(OwnCity.now()["joy"]) < j0 - 15.0, "%s -> %s" % [j0, OwnCity.now()["joy"]])
	for h2 in 72:
		OwnCity.tick(1.0)
	_check("people_leave", float(OwnCity.st()["pop"]) < float(m["pop"]) - 30.0, "%s -> %s" % [m["pop"], OwnCity.st()["pop"]])
	OwnCity.set_tax(99)
	_check("tax_limit", int(OwnCity.st()["tax"]) == OwnCity.TAX_MAX, "")
	OwnCity.set_tax(10)
	# noise, greenery, transport
	for z: int in [4, 6, 8, 3, 5, 1, 0, 2]:
		_ok(OwnCity.buy_zone(z))
	_check("all_land", (OwnCity.st()["zones"] as Array).size() == 9, "")
	for r: String in OwnCity.all_roads():
		pass
	var todo := OwnCity.all_roads().filter(func(r2: String) -> bool: return not OwnCity.has_road(r2))
	for again in 24:
		for r3: String in todo.duplicate():
			if OwnCity.can_road(r3) == "":
				_ok(OwnCity.lay(r3, 1 if r3[0] == "v" and int(r3.substr(1).get_slice(".", 0)) % 4 == 2 else 0))
				todo.erase(r3)
	_check("whole_grid", todo.is_empty() and (OwnCity.st()["roads"] as Dictionary).size() == 237, str(todo.size()))
	OwnCity.st()["top"] = 30000
	var plan := ["flats", "tower", "park", "flats", "shops", "office", "tower", "school", "station", "sky", "flats", "clinic", "flats", "police", "mall", "park", "flats", "fire", "power", "office", "tower", "hotel", "shops", "sport", "sky", "power", "park", "tower", "works"]
	var n := 0
	for j in OwnCity.H:
		for i in OwnCity.W:
			if OwnCity.lot(OwnCity.lot_key(i, j)).is_empty():
				_ok(OwnCity.build(i, j, plan[(n * 7) % plan.size()]))
				n += 1
	_finish_all()
	_ok(OwnCity.buy_bus(mini(OwnCity.bus_room(), 30)))
	for h3 in 24 * 40:
		OwnCity.tick(1.0)
	m = OwnCity.now()
	print("LINE metropolis: pop %d of %d, joy %d, jobs %d of %d, jam %.2f, riders %d, in %s out %s net %d, paid %d, needs %s" % [int(m["pop"]), int(m["rooms"]), int(m["joy"]), int(m["work"]), int(m["jobs"]), m["jam"], int(m["riders"]), m["in"], m["out"], int(m["net"]), int(OwnCity.st()["paid"]), m["need"]])
	pay = float(int(OwnCity.st()["paid"])) / maxf(float(m["net"]), 1.0)
	print("LINE metropolis pays back in %.0f days" % pay)
	_check("pay_metropolis", pay > 60.0 and pay < 260.0, "%.0f days" % pay)
	_check("megapolis", int(OwnCity.st()["rank"]) == 5, str(OwnCity.st()["rank"]))
	var t0 := Time.get_ticks_usec()
	for k in 20:
		OwnCity.rev += 1
		OwnCity.now()
	var ms := (Time.get_ticks_usec() - t0) / 20000.0
	print("LINE one count of the whole city %.2f ms" % ms)
	_check("quick", ms < 30.0, "%.2f ms" % ms)
	var f0 := Game.funds()
	Game.life["phone"]["dnd"] = false
	OwnCity.daily()
	_check("day_paid", Game.funds() > f0 and (OwnCity.st()["log"] as Array).size() == 1, str(Game.funds() - f0))
	_check("in_the_books", OwnCity.book().size() == 1 and OwnCity.worth() > 100000000, "")

func _town_world() -> void:
	_quiet()
	Game.money = 2000000000
	var g := w.gen
	_check("no_streets_yet", (g.node_edges[g.node_grid[CityGround.world_ij(6, 5)]] as Array).is_empty(), "")
	_ok(w.city.travel())
	await _secs(2.0)
	_check("on_the_island", w.is_there(OwnCity.ID) and w.player.global_position.y > 1.5, str(w.player.global_position))
	var pt := w.life.prompt(w.player.global_position, true)
	_check("pier_boat", String(pt.get("text", "")).contains("Катер"), str(pt))
	_start()
	await _secs(2.0)
	var c := CityGround.centre(5, 8)
	w.teleport(Vector3(c.x + 60.0, 5.0, c.z), 0.0)
	await _secs(6.0)
	var site: Dictionary = w.city.kits.get(OwnCity.lot_key(5, 8), {})
	_check("building_site", not site.is_empty() and site["sign"] != null, str(w.city.kits.keys()))
	_check("site_sign", not site.is_empty() and (site["sign"] as Label3D).text.contains("2"), (site["sign"] as Label3D).text if not site.is_empty() else "")
	var h0 := _roof(c)
	# whoever stands there is put on the street
	var b0 := g.buildings.size()
	w.teleport(c + Vector3(18, 1.0, 0), 0.0)
	await _secs(0.5)
	_finish_all()
	await _secs(1.5)
	var pp := w.player.global_position
	_check("not_walled_in", not g.buildings_of(OwnCity.ID).any(func(b: Dictionary) -> bool: return (b["rect"] as Rect2).has_point(Vector2(pp.x, pp.z))), str(pp))
	_check("houses_there", g.buildings.size() > b0 + 15 and _roof(CityGround.centre(5, 8)) != h0 or g.buildings_of(OwnCity.ID).size() > 15, "%d" % g.buildings_of(OwnCity.ID).size())
	var solid := 0
	var all := 0
	for b2: Dictionary in g.buildings_of(OwnCity.ID):
		var ctr := (b2["rect"] as Rect2).get_center()
		all += 1
		var q := PhysicsRayQueryParameters3D.create(Vector3(ctr.x, 400, ctr.y), Vector3(ctr.x, 4.3, ctr.y), 1)
		var hit := w.player.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and float((hit["position"] as Vector3).y) > 6.0:
			solid += 1
	_check("houses_solid", solid >= all - 1, "%d of %d" % [solid, all])
	# streets: flat, solid, known to the navigator
	var bad := []
	for r: String in OwnCity.st()["roads"]:
		var e: Dictionary = g.edges[CityGround.edge[r]]
		var m := (g.nodes[e["a"]] + g.nodes[e["b"]]) * 0.5
		var y := GameWorld.ground_at(m + Vector3(0, 3, 0))
		if is_nan(y) or absf(y - 4.0) > 0.25:
			bad.append([r, y])
	_check("streets_flat", bad.is_empty(), str(bad))
	var way := g.route(w.city.pier(), CityGround.centre(4, 7))
	_check("navigator", way.size() >= 3, str(way.size()))
	_check("blocks_walkable", g.cells.has(CityGround.world_ij(4, 8)) and not g.cells.has(CityGround.world_ij(1, 1)), "")
	# an empty city has empty streets; a full one lives
	OwnCity.st()["pop"] = 0.0
	OwnCity.rev += 1
	await _secs(4.0)
	OwnCity.st()["pop"] = 5200.0
	OwnCity.st()["top"] = 5200
	OwnCity.rev += 1
	w.teleport(g.nodes[g.node_grid[CityGround.world_ij(6, 8)]] + Vector3(12, 0.5, 12), 0.0)
	var seen := await _until(func() -> bool: return w.traffic.cars.size() >= 4 and w.peds.peds.size() >= 6, 40.0)
	_check("streets_live", seen, "cars %d, people %d" % [w.traffic.cars.size(), w.peds.peds.size()])
	var off := 0
	for k in 40:
		await _secs(0.5)
		for car: Dictionary in w.traffic.cars:
			var p2 := (car["v"] as Vehicle).global_position
			var rp := g.nearest_road_point(p2)
			if Vector2(p2.x - (rp[2] as Vector3).x, p2.z - (rp[2] as Vector3).z).length() > 14.0 or p2.y < 2.0:
				off += 1
	_check("cars_on_streets", off < 12, str(off))
	# doors of the shops
	var names := g.pois.filter(func(p3: Dictionary) -> bool: return p3.has("own_lot")).map(func(p4: Dictionary) -> String: return String(p4["type"]))
	_check("shops_open", "store" in names and "food" in names, str(names))
	for ty: String in ["store", "food"]:
		var l := g.pois.filter(func(p5: Dictionary) -> bool: return p5.has("own_lot") and String(p5["type"]) == ty)
		var poi: Dictionary = l[0]
		var f: Vector2 = poi["face"]
		w.teleport((poi["pos"] as Vector3) + Vector3(f.x, 0.3, f.y) * 0.8, 0.0)
		await _secs(0.8)
		await _key_use()
		var inn := await _until(func() -> bool: return w.interactions.inside != null, 4.0)
		_check("inside_" + ty, inn, _prompt_text())
		if inn:
			await _secs(0.6)
			w.interactions.leave_interior(true)
			await _secs(0.6)
	# bigger, then gone
	var was := _height_of(5, 8)
	_ok(OwnCity.upgrade(OwnCity.lot_key(5, 8)))
	_check("still_open", OwnCity.ready(OwnCity.lot(OwnCity.lot_key(5, 8))), "")
	OwnCity.tick(3.0)
	await _secs(1.0)
	_check("grew", _height_of(5, 8) > was + 5.0 and int(OwnCity.lot(OwnCity.lot_key(5, 8))["l"]) == 2, "%s -> %s" % [was, _height_of(5, 8)])
	_ok(OwnCity.raze(OwnCity.lot_key(6, 8)))
	await _secs(1.0)
	_check("razed", _height_of(6, 8) == 0.0 and not g.pois.any(func(p6: Dictionary) -> bool: return p6.get("own_lot", Vector2i(9, 0)) == Vector2i(6, 8)), "")
	_ok(OwnCity.lay("h8.8", 0) if false else "")
	_ok(OwnCity.raze(OwnCity.lot_key(7, 7)))
	_ok(OwnCity.tear("h7.7"))
	await _secs(1.0)
	_check("street_gone", not g.live_edge(CityGround.edge["h7.7"]) and not w.traffic.cars.any(func(c3: Dictionary) -> bool: return int(c3["e"]) == int(CityGround.edge["h7.7"])), "")
	_check("far_city", not (w.isle.up[OwnCity.ID]["hlod"] as Array).is_empty(), "")
	for kd: String in ["sport", "station", "clinic", "police", "fire", "works", "hotel", "tower", "mall", "sky"]:
		OwnCity.st()["top"] = 9000
		_ok(OwnCity.build(6, 8, kd))
		_finish_all()
		w.teleport(CityGround.centre(6, 8) + Vector3(-54, 1.0, 40), 0.0)
		await _secs(2.6)
		_check("kind_" + kd, w.city.kits.has(OwnCity.lot_key(6, 8)) and w.player.global_position.y > 3.5 and w.player.global_position.y < 6.5, "%s %s" % [w.city.kits.keys(), w.player.global_position])
		if kd in ["clinic", "police", "hotel", "mall"]:
			var pk := g.pois.filter(func(p7: Dictionary) -> bool: return p7.get("own_lot", Vector2i(9, 0)) == Vector2i(6, 8))
			_check("poi_" + kd, pk.size() == 1, str(pk.size()))
		_ok(OwnCity.raze(OwnCity.lot_key(6, 8)))
		await _secs(0.6)

func _roof(c: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 400, 0), c, 1)
	var h := w.player.get_world_3d().direct_space_state.intersect_ray(q)
	return float((h["position"] as Vector3).y) if not h.is_empty() else 0.0

func _height_of(i: int, j: int) -> float:
	var t := 0.0
	for b: Dictionary in w.gen.buildings_of(OwnCity.ID):
		if b["cell"] == CityGround.world_ij(i, j):
			t = maxf(t, float(b["h"]))
	return t

func _town_bus() -> void:
	_quiet()
	_ok(w.city.travel())
	await _secs(1.5)
	_start(false)
	OwnCity.st()["top"] = 9000
	OwnCity.st()["pop"] = 3000.0
	_check("no_station_no_bus", OwnCity.buy_bus() != "", "")
	for q: Array in [[4, 8, "station"], [7, 7, "station"], [5, 8, "flats"], [5, 7, "flats"]]:
		_ok(OwnCity.build(q[0], q[1], q[2]))
	_finish_all()
	_ok(OwnCity.buy_bus(4))
	var r := w.city._route()
	_check("route", not r.is_empty() and float(r["len"]) > 400.0, "%s m" % r.get("len", 0))
	w.teleport(w.gen.nodes[w.gen.node_grid[CityGround.world_ij(6, 7)]] + Vector3(13, 0.5, 13), 0.0)
	var on := await _until(func() -> bool: return not w.city.buses.is_empty(), 60.0)
	_check("bus_in_the_street", on, str(w.traffic.cars.size()))
	if on:
		var v: Vehicle = w.city.buses[0]["v"]
		var a := v.global_position
		await _secs(20.0)
		_check("bus_drives", not is_instance_valid(v) or v.global_position.distance_to(a) > 25.0, "")
	# to the other station
	var fr := w.city.frame(Vector2i(4, 8)) * Vector3(0, 0.6, -14)
	w.teleport(fr, 0.0)
	await _secs(3.0)
	await _key_use()
	await _secs(0.3)
	_check("station_menu", w.hud.menu_open() and w.hud.menu.items.size() == 2, _prompt_text())
	if w.hud.menu_open():
		(w.hud.menu.items[0]["act"] as Callable).call()
		await _secs(1.8)
		var to := w.city.frame(Vector2i(7, 7)).origin
		_check("ride_there", w.player.global_position.distance_to(to) < 40.0, str(w.player.global_position.distance_to(to)))
	_check("riders_pay", float(OwnCity.now()["in"]["fare"]) > 0.0, str(OwnCity.now()["riders"]))

func _town_ui() -> void:
	_quiet()
	Game.money = 2000000000
	w.hud.open_phone("firm", "city")
	await _secs(0.4)
	_check("phone_page", w.hud.overlay != null, "")
	w.hud._close_overlay()
	w.hud.open_city()
	await _secs(0.3)
	_check("not_yet_a_plan", not w.hud.overlay.get_children().any(func(c: Node) -> bool: return c is CityPanel), "")
	w.hud._close_overlay()
	_ok(OwnCity.found("Тестоград"))
	w.hud.open_city()
	await _secs(0.6)
	var p: CityPanel = w.hud.overlay.get_child(0)
	_check("plan_open", p is CityPanel, "")
	p.pick("road0")
	var press := func(at: Vector2) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = at
		p.plan._gui_input(e)
		var e2 := e.duplicate() as InputEventMouseButton
		e2.pressed = false
		p.plan._gui_input(e2)
	press.call(Vector2(10, 10) + Vector2(6.5, 8.05) * CityPanel.CELL)
	_check("street_by_mouse", OwnCity.has_road("h6.8"), str(OwnCity.st()["roads"]))
	p.pick("houses")
	press.call(Vector2(10, 10) + Vector2(6.5, 8.5) * CityPanel.CELL)
	_check("house_by_mouse", String(OwnCity.lot(OwnCity.lot_key(6, 8)).get("k", "")) == "houses", "")
	press.call(Vector2(10, 10) + Vector2(4.5, 8.5) * CityPanel.CELL)
	_check("told_why_not", p.note.text != "", p.note.text)
	for t: String in ["life", "money", "build"]:
		p.tab = t
		p.draw_side()
		await _secs(0.2)
		_check("tab_" + t, p.side.get_child_count() > 8, str(p.side.get_child_count()))
	p.pick("")
	press.call(Vector2(10, 10) + Vector2(6.5, 8.5) * CityPanel.CELL)
	_check("block_page", p.sel == OwnCity.lot_key(6, 8), p.sel)
	p.close()
	await _secs(0.3)
	_check("closed", w.hud.overlay == null and w.player.input_enabled, "")
	w.hud.open_phone("firm", "city")
	await _secs(0.4)
	w.hud._close_overlay()

func _town_save() -> void:
	if not OwnCity.has():
		_start()
		_finish_all()
		OwnCity.st()["pop"] = 700.0
	var d: Variant = JSON.parse_string(JSON.stringify(Game.life))
	var pop := float(OwnCity.st()["pop"])
	var net := float(OwnCity.now()["net"])
	var houses := w.gen.buildings_of(OwnCity.ID).size()
	Game.life = LifeState.fix(d)
	OwnCity._seen = -1
	OwnCity.rev += 1
	_check("json", OwnCity.has() and absf(float(OwnCity.st()["pop"]) - pop) < 0.01 and absf(float(OwnCity.now()["net"]) - net) < 1.0, "%s %s" % [OwnCity.now()["net"], net])
	# the world is made anew from the save
	var g := WorldGen.new()
	g.generate(Settings.config_dir + "/terrain_cache.bin")
	_check("same_houses", g.buildings_of(OwnCity.ID).size() == houses, "%d / %d" % [g.buildings_of(OwnCity.ID).size(), houses])
	var live := OwnCity.all_roads().filter(func(r: String) -> bool: return g.live_edge(CityGround.edge[r])).size()
	_check("same_streets", live == (OwnCity.st()["roads"] as Dictionary).size(), "%d" % live)
	_check("way_from_pier", g.route(w.city.pier(), CityGround.centre(4, 7)).size() >= 3, "")
	Game.life.erase("mycity")
	OwnCity._seen = -1
	OwnCity.rev += 1
	var g2 := WorldGen.new()
	g2.generate(Settings.config_dir + "/terrain_cache.bin")
	_check("old_save", not OwnCity.has() and g2.buildings_of(OwnCity.ID).is_empty() and g2.home_buildings == g.home_buildings, "")
	var same := true
	for id: String in ["", "aurora", "sapphire", "palma", "fuego"]:
		same = same and g2.buildings_of(id).size() == g.buildings_of(id).size() and g2.isle_edges.get(id, Vector2i.ZERO) == g.isle_edges.get(id, Vector2i.ZERO)
	_check("others_as_before", same, "")
	OwnCity.tick(1.0)
	OwnCity.daily()
	_check("nothing_without_city", not OwnCity.has(), "")

func _grid_all() -> void:
	OwnCity.st()["zones"] = range(9)
	OwnCity.st()["top"] = 30000
	var rs := {}
	for r: String in OwnCity.all_roads():
		rs[r] = 1 if r[0] == "v" and int(r.substr(1).get_slice(".", 0)) % 4 == 2 else 0
	OwnCity.st()["roads"] = rs
	var plan := ["flats", "tower", "park", "flats", "shops", "office", "houses", "school", "station", "sky", "flats", "clinic", "hotel", "police", "mall", "park", "flats", "fire", "power", "office", "tower", "hotel", "shops", "sport", "sky", "houses", "park", "tower", "works"]
	var n := 0
	for j in OwnCity.H:
		for i in OwnCity.W:
			var c := Vector2(i - 5.5, (j - 4.0) * 1.3).length()
			var k := String(plan[(n * 7) % plan.size()])
			if k in ["tower", "sky"] and c > 3.6:
				k = "flats"
			elif k in ["houses", "works"] and c < 2.6:
				k = "sky"
			OwnCity.st()["lots"][OwnCity.lot_key(i, j)] = {"k": k, "l": 1 + n % 3, "left": 0.0, "all": 1.0, "s": n * 77, "paid": 1000000, "day": 1}
			n += 1
	OwnCity.st()["pop"] = 24000.0
	OwnCity.st()["buses"] = 6
	OwnCity._changed(rs.keys(), (OwnCity.st()["lots"] as Dictionary).keys())

func _town_shots() -> void:
	_quiet()
	Game.time_hours = 13.0
	Game.life["phone"]["dnd"] = true
	_ok(w.city.travel())
	await _secs(1.5)
	await _view("01_empty", Vector3(-1200, 40, -7980), Vector3(-1200, 0, -8300), 75.0)
	_start()
	await _secs(3.0)
	var c := CityGround.centre(5, 8)
	w.teleport(CityGround.centre(6, 8) + Vector3(-56, 1, 50), 0.0)
	await _secs(6.0)
	await _view("02_sites", CityGround.centre(6, 8) + Vector3(20, 34, 130), CityGround.centre(5, 7), 75.0)
	_finish_all()
	OwnCity.st()["pop"] = 900.0
	await _secs(5.0)
	await _view("03_village", CityGround.centre(6, 8) + Vector3(20, 50, 150), CityGround.centre(5, 7), 75.0)
	await _view("04_street", CityGround.centre(6, 8) + Vector3(-52, 2.6, 62), CityGround.centre(4, 7) + Vector3(0, 6, 0), 75.0)
	await _view("05_yard", c + Vector3(0, 9, 48), c, 75.0)
	w.hud.open_city()
	await _secs(0.8)
	await _shot("06_plan")
	var p: CityPanel = w.hud.overlay.get_child(0)
	p.pick("flats")
	p.tab = "life"
	p.layer = "school"
	p.draw_side()
	await _secs(0.7)
	await _shot("07_life")
	p.tab = "money"
	p.draw_side()
	await _secs(0.5)
	await _shot("08_money")
	p.close()
	w.hud.open_phone("firm", "city")
	await _secs(0.8)
	await _shot("09_phone")
	w.hud._close_overlay()
	_grid_all()
	await _secs(8.0)
	await _view("10_city", Vector3(-1200, 170, -7850), Vector3(-1200, 40, -8700), 75.0)
	await _view("11_city_side", Vector3(-250, 120, -8450), Vector3(-1200, 40, -8750), 75.0)
	for q: Array in [["12_stadium", "sport"], ["13_power", "power"], ["14_station", "station"], ["15_school", "school"], ["16_fire", "fire"], ["17_clinic", "clinic"], ["18_hotel", "hotel"], ["19_park", "park"], ["20_shops", "shops"]]:
		for k: String in OwnCity.st()["lots"]:
			if String(OwnCity.lot(k)["k"]) == q[1]:
				var ij := OwnCity.lot_ij(k)
				var f := w.city.frame(ij)
				w.teleport(f * Vector3(52, 0.6, 52), 0.0)
				await _secs(4.0)
				await _view(q[0], f * Vector3(20, 30, 58), f * Vector3(0, 3, 0), 75.0)
				break
	w.hud.open_map()
	await _secs(1.0)
	await _shot("21_map")
	w.hud._close_overlay()
	Game.time_hours = 22.0
	await _secs(2.0)
	await _view("22_night", Vector3(-1200, 170, -7850), Vector3(-1200, 40, -8700), 75.0)
