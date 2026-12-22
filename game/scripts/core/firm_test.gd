extends "res://scripts/core/empire_test.gd"
## Tests of the enterprises and the private islands: --autotest=firm_money | firm_city | … | firm_all; firm_shots takes pictures
## (ONLY=kinds, HOUR=)

const FIRM := ["firm_money", "firm_city", "firm_rides", "firm_isle", "firm_save", "firm_ui"]
const PICS := ["firm_shots"]
const FULL := {
	"hotel": {"std": 5, "lux": 3, "suite": 2, "rest": 1, "pool": 1, "spa": 1, "bar": 1, "conf": 1}, "mall": {"food": 1, "clothes": 1, "tech": 1, "toys": 1, "jewel": 1, "court": 1, "cinema": 1, "sport": 1},
	"museum": {"hall": 4, "rare": 1, "cafe": 1, "gift": 1, "guide": 1, "light": 1}, "park": {"wheel": 1, "coaster": 1, "carousel": 1, "tower": 1, "ship": 1, "splash": 1, "food": 1},
	"cafe": {"terrace": 1, "kitchen": 1, "bar": 1, "music": 1}, "spa": {"pools": 1, "sauna": 1, "massage": 1, "garden": 1}, "villas": {"villa": 4, "pool": 1, "butler": 1},
	"beach": {"bar": 1, "sport": 1, "stage": 1, "lounge": 1}, "power": {"wind": 4, "solar": 4, "store": 2}, "pad": {"taxi": 1, "lounge": 1}, "strip": {"terminal": 1, "hangar": 1, "lights": 1}, "marina": {"berths": 2, "ferry": 1, "club": 1}}
const PLACE := {"hotel": "mid", "mall": "seco2", "museum": "mid2", "park": "", "cafe": "heron.4", "spa": "heron.5", "villas": "heron.7", "beach": "heron.8", "power": "heron.9", "pad": "heron.11", "strip": "heron.13", "marina": "heron.14"}

func _groups() -> Array:
	return FIRM + (PICS if mode == "firm_shots" else [])

func plot_for(k: String) -> String:
	var want := String(PLACE.get(k, ""))
	if want != "" and (PrivateIsles.is_site(want) or not Land.place(want).is_empty()):
		return want
	for i: String in Land.ids():
		if Land.kind_of(i) == "" and Land.offer(i).is_empty() and not Land.place(i).is_empty():
			return i
	return ""

func have(k: String, parts := {}, where := "") -> String:
	var id := where if where != "" else plot_for(k)
	if PrivateIsles.is_site(id) and not PrivateIsles.owned(PrivateIsles.isle_of(id)):
		PrivateIsles.hand_over(PrivateIsles.isle_of(id), 0)
	if not Land.owned(id):
		Land.st()[id] = {"kind": "", "land_paid": 0, "since": 1}
	Land.st()[id]["kind"] = ""
	var b := Firm.new_building(k)
	if not parts.is_empty():
		b["parts"] = parts.duplicate()
	if k == "park":
		b["slots"] = ["wheel", "tower", "splash", "carousel", "food", "ship"] if b["parts"].size() > 2 else ["carousel", "", "", "", "", ""]
	if k == "museum":
		var c := Dealers.catalogue()
		for i in Firm.show_room(b) - 2:
			b["show"].append(c[(i * 11 + 3) % c.size()])
	b["staff"] = Firm.need(b)
	Land.build(id, b)
	return id

const VIEW := {
	"hotel": [[Vector3(44, 26, 74), Vector3(0, 14, -20), 60], [Vector3(-7, 2.0, -24), Vector3(4, 2.2, -39), 75], [Vector3(-4, 40.2, -31), Vector3(-3, 38.6, 20), 70], [Vector3(17, 46, -20), Vector3(-10, 42, -34), 70], [Vector3(24, 6, 24), Vector3(22, 0, -2), 70], [Vector3(13.4, 2.2, -22.6), Vector3(18, 1.2, -38), 75]],
	"mall": [[Vector3(50, 24, 74), Vector3(0, 4, 0), 60], [Vector3(0, 2.6, 27), Vector3(0, 2.4, -20), 75], [Vector3(-10, 2.2, 20), Vector3(-22, 1.0, 24), 75], [Vector3(2, 2.4, -26), Vector3(0, 3.0, -44), 75], [Vector3(10, 2.2, 16), Vector3(24, 1.2, 26), 75], [Vector3(-9, 2.2, -4), Vector3(-24, 1.2, -6), 75]],
	"museum": [[Vector3(40, 26, 66), Vector3(0, 3, -4), 60], [Vector3(-22, 3.2, 1), Vector3(-6, 0.8, -14), 75], [Vector3(-20, 2.6, -30), Vector3(-12, 1.0, -44), 75], [Vector3(0, 2.4, 10), Vector3(-3, 1.4, -2), 75]],
	"park": [[Vector3(66, 44, 86), Vector3(0, 10, -6), 62], [Vector3(0, 2.4, 52), Vector3(0, 12, -20), 75], [Vector3(-8, 3, 8), Vector3(-26, 14, -28), 80], [Vector3(6, 3, -4), Vector3(28, 5, -28), 75], [Vector3(12, 4, 24), Vector3(26, 5, 6), 75], [Vector3(-34, 6, 20), Vector3(-43, 3, -10), 75], [Vector3(-14, 3, 20), Vector3(-26, 2, 6), 70]],
	"cafe": [[Vector3(26, 13, 36), Vector3(0, 2, -4), 62], [Vector3(-9, 2.4, -8), Vector3(5, 1.2, -20), 75]],
	"spa": [[Vector3(26, 15, 36), Vector3(0, 1, -2), 62], [Vector3(2, 2.2, -10), Vector3(-6, 1.2, -20), 75]],
	"villas": [[Vector3(32, 18, 38), Vector3(0, 1, -4), 62], [Vector3(-3, 2.6, -14), Vector3(-16, 1.2, -16), 75]],
	"beach": [[Vector3(28, 15, 36), Vector3(0, 1, -6), 62], [Vector3(2, 2.2, -6), Vector3(12, 2.0, -22), 75]],
	"power": [[Vector3(44, 26, 62), Vector3(0, 16, -4), 62], [Vector3(-4, 2.6, 24), Vector3(-10, 1.6, 6), 75]],
	"pad": [[Vector3(16, 9, 24), Vector3(0, 1, -2), 62]],
	"strip": [[Vector3(70, 34, 96), Vector3(-10, 0, 10), 62], [Vector3(-330, 5, -4), Vector3(0, 0, -4), 55], [Vector3(-4, 2.4, 41), Vector3(6, 1.4, 30), 75], [Vector3(-33, 3.4, 18), Vector3(-33, 2, 40), 70]],
	"marina": [[Vector3(60, 30, -30), Vector3(0, 0, 50), 62], [Vector3(-1, 4.2, 6), Vector3(4, 2.4, 60), 75], [Vector3(26, 3.8, 30), Vector3(8, 1.2, 44), 75]]}

func _firm_shots() -> void:
	Game.time_hours = float(OS.get_environment("HOUR")) if OS.get_environment("HOUR") != "" else 13.0
	w.sky.set_weather("clear", true)
	w.hud.visible = false
	var only := OS.get_environment("ONLY").split(",", false)
	for k: String in Firm.ORDER:
		if not only.is_empty() and not k in only:
			continue
		var id := have(k, FULL[k] if OS.get_environment("SMALL") == "" else {})
		var fr := Land.frame(id)
		w.teleport(fr * Vector3(0, 0.5 if k != "marina" else 2.6, float(Land.place(id)["d"]) * 0.5 - 4.0), 0.0)
		var t0 := Time.get_ticks_usec()
		w.empire.rebuild_now(id)
		print("BUILD %s on %s: %.1f ms, spots %d, staff %d, cars %d" % [k, id, (Time.get_ticks_usec() - t0) / 1000.0, (w.empire.sites[id]["info"]["spots"] as Array).size(), (w.empire.sites[id]["info"]["staff"] as Array).size(), (w.empire.sites[id]["want"] as Array).size()])
		await _secs(7.0)
		pl.visible = false
		for i in (VIEW[k] as Array).size():
			var v: Array = VIEW[k][i]
			_cam(fr * (v[0] as Vector3), fr * (v[1] as Vector3), float(v[2]))
			await _secs(1.2)
			await _shot("%s_%d" % [k, i])
	if "ui" in only:
		await _ui_shots()
	if "ride" in only:
		await _ride_shots()
	if "town" in only:
		await _town_shots()
	if only.is_empty() or "isle" in only:
		for i2: String in PrivateIsles.ORDER:
			var c: Vector2 = Isles.by_id(i2)["c"]
			var hf: float = Isles.by_id(i2)["half"]
			w.teleport(Vector3(c.x, 6, c.y), 0.0)
			await _secs(2.0)
			_cam(Vector3(c.x + hf * 0.3, hf * 0.62, c.y + hf * 0.75), Vector3(c.x, 0, c.y + 20.0), 62.0)
			await _secs(1.5)
			await _shot("isle_" + i2)
			_cam(Vector3(c.x + 20, 8, c.y + 40), Vector3(c.x - 100, 3, c.y - 60), 70.0)
			await _secs(1.0)
			await _shot("isle_%s_g" % i2)

## a whole island built up, from the air and on the map
func _town_shots() -> void:
	Game.money = 2000000000
	PrivateIsles.buy("heron")
	var want := ["hotel", "park", "museum", "hotel", "spa", "cafe", "villas", "beach", "villas", "power", "cafe", "pad", "pad", "strip", "marina"]
	var ids := PrivateIsles.sites("heron")
	for i in ids.size():
		have(want[i], FULL[want[i]], String(ids[i]))
	var c: Vector2 = Isles.by_id("heron")["c"]
	w.teleport(Vector3(c.x, 6, c.y), 0.0)
	await _secs(14.0)
	pl.visible = false
	var i2 := 0
	for v: Array in [[Vector3(160, 190, 330), Vector3(-40, 0, 0)], [Vector3(-60, 26, 20), Vector3(-330, 6, -40)], [Vector3(60, 14, 10), Vector3(260, 5, -30)], [Vector3(-300, 90, -300), Vector3(0, 0, 60)]]:
		_cam(Vector3(c.x, 0, c.y) + (v[0] as Vector3), Vector3(c.x, 0, c.y) + (v[1] as Vector3), 62.0)
		await _secs(1.5)
		await _shot("town_%d" % i2)
		i2 += 1
	w.hud.visible = true
	w.hud.open_map()
	await _frames(20)
	for q in w.hud.overlay.get_children():
		if q is Minimap:
			q.zoom = 560.0 / (float(Isles.by_id("heron")["half"]) * 2.0 / MapRenderer.M_PER_PX)
			q.pan = MapRenderer.world_to_map(Vector3(c.x, 0, c.y))
	await _secs(0.5)
	await _shot("town_map")

# ------------------------------------------------------------------ the money
func _firm_money() -> void:
	Game.money = 2000000000
	for i: String in PrivateIsles.ORDER:
		PrivateIsles.hand_over(i, 0)
	have("marina", FULL["marina"])
	have("strip", FULL["strip"])
	# every kind on every plot it fits: a small one and a full one, with what it brings in a day
	for k: String in Firm.ORDER:
		var small := have(k)
		var e0 := Firm.estimate(small)
		var c0 := Firm.cost(Firm.rec(small))
		Land.st()[small]["kind"] = ""
		var full := have(k, FULL[k])
		var e1 := Firm.estimate(full)
		var c1 := Firm.cost(Firm.rec(full))
		print("MONEY %-7s small $%d → %d a day (%.0f days), full $%d → %d a day (%.0f days), staff %d, want %d cap %d" % [k, c0, e0, float(c0) / maxf(e0, 1), c1, e1, float(c1) / maxf(e1, 1), Firm.staff_n(Firm.rec(full)), Firm.want(full, Firm.rec(full)), Firm.cap(Firm.rec(full))])
		_check("money_start_" + k, k in ["pad", "strip", "marina", "power"] or e0 > -c0 / 60, "%d" % e0)
		_check("money_grows_" + k, e1 > e0 and e1 > 0 and float(c1) / maxf(e1, 1) < 160.0, "%d → %d" % [e0, e1])
	var id := String(PLACE["hotel"])
	var b := Firm.rec(id)
	# a day passes: what the tick gathers is what the estimate says
	b["till"] = 0.0
	b["day"] = {"vis": 0.0, "rev": 0.0}
	var rep0: Variant = b["rep"]
	var g := Firm.gross(id, b)
	for h in 240:
		Game.time_hours = fposmod(h * 0.1, 24.0)
		Firm.tick(0.1)
		b["rep"] = rep0
	_check("money_day", absf(float(b["till"]) / g - 1.0) < 0.12, "%.0f of %.0f" % [b["till"], g])
	var had := Game.funds()
	Firm.daily()
	_check("money_booked", (b["log"] as Array).size() == 1 and float(b["till"]) == 0.0 and Game.funds() > had, "%d" % (Game.funds() - had))
	_check("money_sum", int(b["log"][0]["profit"]) == int(b["log"][0]["rev"]) - int(b["log"][0]["wage"]) - int(b["log"][0]["up"]) - int(b["log"][0]["tax"]))
	# price, people, advertisements
	var w0 := Firm.want(id, b)
	b["price"] = 1.6
	_check("money_price", Firm.want(id, b) < w0 * 0.6)
	b["price"] = 1.0
	_check("money_ads", Firm.advertise(id) == "" and Firm.want(id, b) > w0 * 1.3 and Firm.advertise(id) == "" and Firm.advertise(id) == "" and Firm.advertise(id) != "")
	var s0 := Firm.service(b)
	for r: String in Firm.need(b):
		while Firm.hire(id, r, -1) == "":
			pass
	_check("money_nobody", Firm.staff_n(b) == 0 and Firm.service(b) < s0 * 0.4 and not bool(b["auto"]))
	_check("money_hire", Firm.hire(id, Firm.need(b).keys()[0], 1) == "" and Firm.staff_n(b) == 1)
	b["manager"] = true
	Firm.daily()
	_check("money_manager", Firm.staff_n(b) >= Firm.staff_n({"staff": Firm.need(b), "manager": false}))
	# parts
	var f0 := Firm.floors(b)
	_check("money_part_limit", Firm.add(id, "pool") != "")
	_check("money_part_off", Firm.remove(id, "pool") == "" and Firm.part(b, "pool") == 0 and Firm.add(id, "pool") == "")
	while Firm.can_add(id, "std") == "":
		Firm.add(id, "std")
	_check("money_floors", Firm.floors(b) <= Firm.max_floors(id) and Firm.floors(b) >= f0, "%d" % Firm.floors(b))
	Game.money = 0
	Bank.st()["balance"] = 0
	_check("money_poor", Firm.add(id, "suite") != "" and Firm.build("palm", Firm.new_building("mall")) != "" and PrivateIsles.buy("turtle") != "")
	# rivals and the rating
	var rk := Firm.ranking()
	_check("money_ranking", rk.size() >= 5 and float(rk[0][1]) >= float(rk[-1][1]) and rk.any(func(q: Array) -> bool: return bool(q[2])))
	for d in 40:
		Game.day += 1
		Firm.market_day()
	var mk: Dictionary = Firm.st()["market"]
	_check("money_market", mk.size() == Firm.ORDER.size() and mk.values().all(func(v: float) -> bool: return v > 0.5 and v < 1.6), str(mk))
	_check("money_books", Firm.books().size() >= Firm.ORDER.size(), "%d" % Firm.books().size())
	# a loss that cannot be paid is told, nothing breaks
	var mm := String(PLACE["mall"])
	Firm.rec(mm)["price"] = 2.0
	Firm.rec(mm)["rep"] = 5.0
	for d2 in 3:
		Firm.daily()
	_check("money_loss", float(Firm.rec(mm)["rep"]) >= 5.0)
	Game.money = 100000000
	# all is sold
	var v := Land.value(id)
	had = Game.funds()
	_check("money_sell", Land.sell(id) == "" and not Land.owned(id) and Game.funds() > had, "%d of %d" % [Game.funds() - had, v])
	_check("money_demolish", Land.demolish(mm) == "" and Land.kind_of(mm) == "" and Land.owned(mm))

# ------------------------------------------------------------------ buildings in the city: built, walked in, visited
func _hop(id: String, z := 0.0) -> void:
	w.teleport(Land.frame(id) * Vector3(0, 0.6, float(Land.place(id)["d"]) * 0.5 - 3.0 + z), 0.0)
	w.empire.rebuild_now(id)

func _firm_city() -> void:
	Game.money = 2000000000
	Game.time_hours = 14.0
	w.sky.set_weather("clear", true)
	for k in ["hotel", "mall", "museum", "park", "cafe", "spa", "villas", "beach", "power", "pad", "strip", "marina"]:
		for full: bool in [false, true]:
			var id := have(k, FULL[k] if full else {})
			_hop(id)
			var s: Dictionary = w.empire.sites[id]
			var info: Dictionary = s["info"]
			var kit: BuildKit = s["kit"]
			var tag := "%s_%s" % [k, "full" if full else "small"]
			var nav: AStar3D = info["nav"]
			# the net of paths is one: every spot can be reached from the gate, on foot and through no wall
			var lost := []
			for i in (info["spots"] as Array).size():
				if nav.get_point_path(int(info["gate"]), int(info["spots"][i]["n"])).is_empty():
					lost.append(info["spots"][i]["k"])
			_check("city_net_" + tag, lost.is_empty(), str(lost))
			for wt in 60:
				await _frames(4)
				if (s["want"] as Array).is_empty():
					break
			await _secs(0.2)
			var walls := []
			var fr := kit.xf
			var sp := w.get_world_3d().direct_space_state
			for a in nav.get_point_ids():
				for b in nav.get_point_connections(a):
					if b < a:
						continue
					var q := PhysicsRayQueryParameters3D.create(fr * (nav.get_point_position(a) + Vector3(0, 1.0, 0)), fr * (nav.get_point_position(b) + Vector3(0, 1.0, 0)), Layers.WORLD)
					var hit := sp.intersect_ray(q)
					if not hit.is_empty():
						walls.append("%s→%s at %s" % [nav.get_point_position(a), nav.get_point_position(b), fr.affine_inverse() * (hit["position"] as Vector3)])
			_check("city_ways_" + tag, walls.is_empty(), "%d: %s" % [walls.size(), str(walls.slice(0, 3))])
			for sp2: Dictionary in info["spots"]:
				if absf((sp2["p"] as Vector3).x) > float(Land.place(id)["w"]) * 0.5 + (0.0 if k != "strip" and k != "marina" else 90.0):
					lost.append(sp2["p"])
			_check("city_inside_" + tag, lost.is_empty(), str(lost))
			if full and k != "power":
				await _secs(6.0)
				var gs: Array = s["guests"]
				_check("city_guests_" + k, gs.size() >= mini(2, Firm.here(id)), "%d of %d" % [gs.size(), Firm.here(id)])
				var t := 0.0
				var moved := 0
				while t < 40.0:
					await _secs(4.0)
					t += 4.0
					moved = maxi(moved, gs.filter(func(g: Dictionary) -> bool: return g["mode"] == "go").size())
				var under := gs.filter(func(g: Dictionary) -> bool: return is_instance_valid(g["ped"]) and absf((fr.affine_inverse() * (g["ped"] as Ped).global_position).y) > 40.0)
				_check("city_walk_" + k, moved > 0 and under.is_empty(), "walking %d, lost %d, of %d" % [moved, under.size(), gs.size()])
			Land.st()[id]["kind"] = ""
			Land.changed(id)
	# the board by the road: the enterprise's page
	var id2 := have("cafe")
	_hop(id2)
	await _secs(1.0)
	w.empire.land_menu(id2)
	await _frames(3)
	_check("city_board", w.hud.menu_open(), "")
	w.hud.close_all()

# ------------------------------------------------------------------ the rides
func _firm_rides() -> void:
	Game.money = 2000000000
	Game.time_hours = 14.0
	w.sky.set_weather("clear", true)
	var id := have("park", FULL["park"])
	_hop(id)
	await _secs(1.0)
	var rides: FirmRides = w.empire.sites[id]["info"]["rides"]
	_check("rides_all", rides.list.size() == 6, "%d" % rides.list.size())
	for r: FirmRides.Ride in rides.list:
		var had := Game.money
		var lo := Vector3(1e9, 1e9, 1e9)
		var hi := -lo
		var top := 0.0
		var p0 := Vector3.ZERO
		var jump := 0.0
		r.board()
		_check("ride_on_" + r.kind, pl.ride != null and r.rider != null, "")
		var t := 0.0
		p0 = pl.global_position
		while pl.ride != null and t < 220.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if pl.ride != null:
				var q := pl.global_position
				lo = lo.min(q)
				hi = hi.max(q)
				var sp := q.distance_to(p0) * 60.0
				jump = maxf(jump, q.distance_to(p0))
				top = maxf(top, sp)
				p0 = q
			if int(t * 60.0) == 600:
				r.rider.next_camera()
		var gr := Land.frame(id).origin.y
		print("RIDE %s: %.0f s, height %.1f–%.1f, fastest %.1f m/s, longest step %.2f" % [r.kind, t, lo.y - gr, hi.y - gr, top, jump])
		_check("ride_ends_" + r.kind, pl.ride == null and r.rider == null and t < 200.0, "%.0f s" % t)
		_check("ride_smooth_" + r.kind, jump < 0.75 and lo.y - gr > -0.9, "step %.2f, lowest %.1f" % [jump, lo.y - gr])
		_check("ride_high_" + r.kind, hi.y - lo.y > float({"wheel": 25.0, "carousel": 0.3, "tower": 28.0, "ship": 2.0, "splash": 6.0, "coaster": 14.0}[r.kind]), "%.1f" % (hi.y - lo.y))
		await _secs(1.0)
		_check("ride_off_" + r.kind, pl.global_position.distance_to(r.exit) < 3.0 and pl.body.visible and absf(pl.global_position.y - gr) < 2.2, "%s, %s" % [pl.global_position.round(), r.exit.round()])
		_check("ride_free_" + r.kind, Game.money == had, "")
	# off in the middle; the building changes under the player
	var c: FirmRides.Ride = rides.list.filter(func(q2: FirmRides.Ride) -> bool: return q2.kind == "coaster")[0]
	c.board()
	await _secs(14.0)
	(pl.ride as FirmSeat).stop()
	await _secs(1.0)
	_check("ride_break", pl.ride == null and pl.global_position.distance_to(c.exit) < 3.0)
	c.board()
	await _secs(8.0)
	Firm.set_look(id, "accent", "c0392b")
	w.empire.rebuild_now(id)
	await _secs(1.0)
	_check("ride_rebuilt", pl.ride == null and pl.body.visible and pl.global_position.y > 0.0, str(pl.global_position.round()))
	# places are changed
	var sl: Array = Firm.rec(id)["slots"]
	var a := String(sl[0])
	Firm.swap(id, 0, 3)
	_check("ride_swap", String(sl[3]) == a)
	# the cinema
	Land.st()[id]["kind"] = ""
	var m := have("mall", FULL["mall"])
	_hop(m)
	await _secs(1.0)
	var film: Vector3 = w.empire.sites[m]["info"]["film"]
	pl.global_position = film + Vector3(0, -3.0, 12.0)
	FirmSeat.watch(film + Vector3(0, -3.4, 14.0), film)
	await _secs(2.0)
	_check("cinema_sit", pl.ride != null and pl.camera.global_position.distance_to(film) < 20.0 and (film - pl.camera.global_position).normalized().dot(-pl.camera.global_basis.z) > 0.95, "%.2f" % (film - pl.camera.global_position).normalized().dot(-pl.camera.global_basis.z))
	(pl.ride as FirmSeat).stop()
	await _secs(0.5)
	_check("cinema_up", pl.ride == null and pl.body.visible)

# ------------------------------------------------------------------ private islands
func _firm_isle() -> void:
	Game.money = 2000000000
	Game.time_hours = 12.0
	var g := w.gen
	for i: String in PrivateIsles.ORDER:
		var low := 0.0
		var hits := []
		for id: String in PrivateIsles.sites(i):
			var p := Land.place(id)
			var fr := Land.frame(id)
			if String(p["size"]) == "pier":
				continue
			var hw := float(p["w"]) * 0.5
			var hd := float(p["d"]) * 0.5
			for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, 0), Vector2(0, 1), Vector2(0, -1)]:
				var at := fr * Vector3(q.x * hw, 0, q.y * hd)
				low = maxf(low, absf(g.height_at(at.x, at.z) - at.y))
			for id2: String in PrivateIsles.sites(i):
				if id2 > id and String(Land.place(id2)["size"]) != "pier" and (p["rect"] as Rect2).grow(-0.5).intersects(Land.place(id2)["rect"]):
					hits.append(id + "/" + id2)
			var gate := fr * Vector3(0, 0, hd + float(p["apron"]))
			if PrivateIsles.road_dist(i, gate.x, gate.z) > 4.5:
				hits.append("%s: road %.0f m" % [id, PrivateIsles.road_dist(i, gate.x, gate.z)])
		_check("isle_level_" + i, low < 0.7, "%.2f" % low)
		_check("isle_plan_" + i, hits.is_empty(), str(hits))
	_check("isle_buy", PrivateIsles.buy("heron") == "" and PrivateIsles.owned("heron") and PrivateIsles.buy("heron") != "")
	_check("isle_sites", PrivateIsles.sites("heron").all(func(q: String) -> bool: return Land.owned(q)))
	_check("isle_not_mine", Firm.build("turtle.0", Firm.new_building("cafe")) != "")
	var t0 := Firm.tourism("heron")
	for k in ["hotel", "marina", "pad", "strip", "power", "beach", "cafe", "villas"]:
		var id3: String = String(PLACE[k]) if k != "hotel" else "heron.0"
		var plan := Firm.new_building(k)
		plan["parts"] = (FULL[k] as Dictionary).duplicate()
		if k == "hotel":
			plan["parts"] = {"std": 2, "lux": 1, "rest": 1, "pool": 1}
		var e := Firm.build(id3, plan)
		_check("isle_build_" + k, e == "" and Land.kind_of(id3) == k, e)
	_check("isle_tourism", Firm.tourism("heron") > t0 * 3.0, "%.0f → %.0f" % [t0, Firm.tourism("heron")])
	_check("isle_power", Firm.grid("heron").x > 50.0, str(Firm.grid("heron")))
	var sum := 0
	for id4: String in PrivateIsles.sites("heron"):
		if Land.kind_of(id4) != "":
			sum += Firm.estimate(id4)
			print("ISLE %s %s: %d a day, want %d cap %d" % [id4, Land.kind_of(id4), Firm.estimate(id4), Firm.want(id4, Firm.rec(id4)), Firm.cap(Firm.rec(id4))])
	_check("isle_profit", sum > 0, "%d a day, worth %d" % [sum, PrivateIsles.value("heron")])
	# all of it stands, the frame time is bearable, the player can walk
	_hop("heron.0")
	await _secs(6.0)
	_check("isle_stands", w.empire.sites.size() >= 5, "%d" % w.empire.sites.size())
	var t1 := Time.get_ticks_usec()
	for k2 in 120:
		await get_tree().physics_frame
	print("ISLE frame %.1f ms" % ((Time.get_ticks_usec() - t1) / 120000.0))
	_check("isle_ground", pl.global_position.y > 3.0, "%.1f" % pl.global_position.y)
	# journeys: helicopter, aeroplane, ferry
	for q2: Array in [["heli", "heron.11"], ["plane", "heron.13"], ["boat", "heron.14"]]:
		var goals := FirmTravel.goals(q2[0], q2[1])
		_check("isle_goals_" + String(q2[0]), goals.size() >= 2, "%d" % goals.size())
		for gl: Array in goals:
			FirmTravel.go(gl[1], 0.2, String(gl[0]))
			await _secs(1.5)
			var hh := g.height_at(pl.global_position.x, pl.global_position.z)
			_check("isle_go_%s_%s" % [q2[0], gl[0]], pl.global_position.y > 0.3 and absf(pl.global_position.y - maxf(hh, g.surface_at(pl.global_position.x, pl.global_position.z))) < 3.5, "%.1f, ground %.1f" % [pl.global_position.y, hh])
	# own helicopter and aeroplane stand there
	_hop("heron.13")
	await _secs(2.0)
	var near: Array = get_tree().get_nodes_in_group("vehicles").filter(func(v: Vehicle) -> bool: return is_instance_valid(v) and v.global_position.distance_to(Land.frame("heron.13").origin) < 120.0)
	_check("isle_plane", not near.is_empty(), "%d" % near.size())
	_check("isle_name", PrivateIsles.isle_name("heron") != "")
	_check("isle_sell", PrivateIsles.sell("heron") == "" and not PrivateIsles.owned("heron") and not Land.owned("heron.0"))
	await _secs(1.0)
	_check("isle_empty", w.empire.sites.keys().filter(func(q3: String) -> bool: return Land.kind_of(q3) != "").is_empty())

# ------------------------------------------------------------------ saves
func _firm_save() -> void:
	Game.money = 2000000000
	for k in ["hotel", "museum", "park", "marina"]:
		have(k, FULL[k])
	var h := Firm.rec(String(PLACE["hotel"]))
	h["name"] = "Проверка"
	h["price"] = 1.3
	Firm.daily()
	var worth := Firm.worth()
	var js := JSON.stringify(h)
	Game.save_game(9)
	Game.life["empire"]["land"] = {}
	Game.life["isles"]["own"] = {}
	Game.life["firm"] = {"rivals": {}, "market": {}, "log": []}
	_check("save_load", Game.load_game(9))
	var b := Firm.rec(String(PLACE["hotel"]))
	_check("save_same", not b.is_empty() and String(b["name"]) == "Проверка" and absf(float(b["price"]) - 1.3) < 0.001 and (b["log"] as Array).size() == 1 and PrivateIsles.owned("heron"), js.left(80))
	_check("save_worth", absi(Firm.worth() - worth) < 50000, "%d / %d" % [worth, Firm.worth()])
	Firm.tick(1.0)
	Firm.daily()
	for id: String in Firm.owned():
		_hop(id)
		await _secs(1.5)
	_check("save_builds", w.empire.sites.size() >= 1)
	# a save of an older version has none of it
	var d := Game.to_dict()
	(d["life"] as Dictionary).erase("firm")
	((d["life"] as Dictionary)["isles"] as Dictionary).erase("own")
	((d["life"] as Dictionary)["empire"] as Dictionary)["land"] = {}
	d["game"] = "3.2"
	var f := FileAccess.open(Game.save_path(9), FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	_check("save_old", Game.load_game(9) and Game.life.has("firm") and Game.life["isles"].has("own") and Firm.owned().is_empty())
	Firm.tick(1.0)
	Firm.daily()
	_check("save_old_lives", Firm.ranking().size() > 3 and PrivateIsles.buy("turtle") == "")

# ------------------------------------------------------------------ the phone and the builder
func _wide(ph: PhoneUI) -> String:
	for c in ph.body.find_children("*", "Control", true, false):
		var q := c as Control
		if q.is_visible_in_tree() and q.get_global_rect().end.x > ph.body.get_global_rect().end.x + 3.0:
			return "%s %s" % [q.get_class(), q.get("text") if q.get("text") != null else ""]
	return ""

func _firm_ui() -> void:
	Game.money = 2000000000
	for k in ["hotel", "mall", "museum", "park", "power", "strip", "marina"]:
		have(k, FULL[k])
	Firm.daily()
	w.hud.open_phone("firm")
	await _frames(4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	var f := PhoneFirms._me
	var pages := [["home", f._home], ["where", f._where], ["isle_own", f._isle.bind("heron")], ["isle", f._isle.bind("magellan")], ["sell", f._sell.bind("heron")], ["build", f._build.bind("heron.1")]]
	for id: String in Firm.owned():
		var kd := String(Firm.rec(id)["kind"])
		pages.append([kd, f._firm.bind(id)])
		pages.append([kd + "_staff", f._staff.bind(id)])
		pages.append([kd + "_parts", f._parts.bind(id)])
		if kd == "museum":
			pages.append(["show", f._show.bind(id)])
		if kd == "mall":
			pages.append(["shops", f._shops.bind(id)])
	for p: Array in pages:
		ph.push(String(p[0]), p[1])
		await _frames(4)
		_check("ui_" + String(p[0]), ph.body.get_child_count() >= 3 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
		if String(p[0]).ends_with("_staff") or String(p[0]) in ["show", "shops"]:
			for b in _pressable(ph.body).slice(0, 6):
				if is_instance_valid(b):
					(b as BaseButton).pressed.emit()
					await _frames(1)
		ph.back()
	w.hud.close_all()
	w.hud.open_phone("firm", "site_" + String(PLACE["hotel"]))
	await _frames(3)
	_check("ui_direct", (w.hud.overlay.get_child(0) as PhoneUI).stack.size() >= 3)
	w.hud.close_all()
	w.hud.open_phone("empire")
	await _frames(3)
	ph = w.hud.overlay.get_child(0)
	ph.push("s", PhoneEmpire._me.sites._plots)
	await _frames(2)
	_check("ui_plots", ph.body.get_child_count() > 6)
	w.hud.close_all()
	# building something new in the window, every page, then a real one is changed
	for k2: String in Firm.ORDER:
		var place := ""
		for q: String in Land.all_owned() + ["farm2"]:
			if place == "" and Land.kind_of(q) == "" and k2 in Firm.kinds_for(q):
				place = q
		if place == "" and k2 == "strip":
			PrivateIsles.hand_over("magellan", 0)
			place = "magellan.11"
		if place == "":
			place = "farm2"
			Land.st()[place] = {"kind": "", "land_paid": 0, "since": 1}
		if not Land.owned(place):
			Land.st()[place] = {"kind": "", "land_paid": 0, "since": 1}
		var bp := BuildPanel.open(w, place, k2)
		await _frames(3)
		var had := Game.funds()
		var c0 := bp.price()
		for part: String in (Firm.PARTS[k2] as Dictionary).keys().slice(0, 3):
			bp._firm_add(part, 1)
		await get_tree().create_timer(0.3, true).timeout
		_check("ui_plan_" + k2, bp.price() > c0 and Game.funds() == had, "%d → %d" % [c0, bp.price()])
		for pg: Array in BuildPanel.pages(k2):
			bp._go(pg[0])
			await _frames(2)
		var cost := bp.price()
		bp.build()
		await _frames(3)
		_check("ui_built_" + k2, Land.kind_of(place) == k2 and absi(had - Game.funds() - cost) < cost / 100, "%s, %d for %d" % [Land.kind_of(place), had - Game.funds(), cost])
		if is_instance_valid(bp):
			bp._apply("accent", Firm.LOOKS["accent"][2])
			await get_tree().create_timer(0.3, true).timeout
			_check("ui_look_" + k2, String(Firm.rec(place)["look"]["accent"]) == String(Firm.LOOKS["accent"][2]))
			bp.close()
		await _frames(3)
	w.hud.close_all()

func _ui_shots() -> void:
	Game.money = 780000000
	for k: String in Firm.ORDER:
		have(k, FULL[k])
	for d in 5:
		for h in 24:
			Game.time_hours = h
			Firm.tick(1.0)
		Game.day += 1
		Firm.daily()
	Game.time_hours = 14.0
	w.hud.visible = true
	w.hud.open_phone("firm")
	var f := PhoneFirms._me
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	await _secs(0.5)
	await _shot("ph_home")
	for q: Array in [["hotel", f._firm.bind(PLACE["hotel"])], ["parts", f._parts.bind(PLACE["hotel"])], ["staff", f._staff.bind(PLACE["mall"])], ["show", f._show.bind(PLACE["museum"])], ["isle", f._isle.bind("heron")], ["build", f._build.bind("heron.1")]]:
		ph.push(String(q[0]), q[1])
		await _secs(0.4)
		await _shot("ph_" + String(q[0]))
	w.hud.close_all()
	for q2: Array in [["mid", "hotel", "parts", "out"], [plot_for("park"), "park", "slots", "out"], ["mid2", "museum", "look", "in"], ["heron.14", "marina", "parts", "out"], ["heron.13", "strip", "parts", "out"], ["seco2", "mall", "parts", "top"]]:
		var id := String(q2[0])
		if String(q2[1]) == "park":
			for i: String in Firm.owned():
				if Firm.rec(i)["kind"] == "park":
					id = i
		var bp := BuildPanel.open(w, id, q2[1])
		await get_tree().create_timer(0.5, true).timeout
		bp._go(q2[2])
		bp.look_from(q2[3])
		await get_tree().create_timer(1.0, true).timeout
		await _shot("bp_" + String(q2[1]))
		bp.close()
		await _secs(0.2)

func _ride_shots() -> void:
	var id := have("park", FULL["park"])
	_hop(id)
	await _secs(3.0)
	w.hud.visible = true
	await _shot("ride_gate")
	var rides: FirmRides = w.empire.sites[id]["info"]["rides"]
	for r: FirmRides.Ride in rides.list:
		pl.camera.make_current()
		r.board()
		await _secs({"wheel": 24.0, "tower": 18.0, "ship": 22.0, "splash": 6.0, "coaster": 13.0}.get(r.kind, 4.0))
		await _shot("ride_%s_in" % r.kind)
		r.rider.next_camera()
		await _secs(0.6)
		await _shot("ride_%s_out" % r.kind)
		if r.rider != null:
			r.rider.stop()
		await _secs(0.5)
