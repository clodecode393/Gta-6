extends "res://scripts/core/robo_test.gd"
## Tests of the design studio: --autotest=atl_…

const ATL := ["atl_num", "atl_road", "atl_sea", "atl_air", "atl_ui"]

func _groups() -> Array:
	return ATL + (["atl_shots"] if mode == "atl_shots" else [])

func _brand() -> void:
	Game.money = 2000000000
	if not AutoBrand.has_brand():
		_ok(AutoBrand.found("Комета", BrandLogo.standard(), "c1121f", "f5f5f5"))

func _made(kind: String, style: String, nm: String, more := {}) -> String:
	var d := Atelier.fix({"kind": kind, "style": style, "name": nm}.merged(more))
	_ok(Atelier.save_model(d))
	return String(d["id"])

func _atl_num() -> void:
	_check("none", not Atelier.has() and Atelier.total_worth() == 0 and Atelier.book().is_empty() and Atelier.met(["moto"], 0.5) == "", "")
	Atelier.tick(1.0)
	Atelier.daily()
	_check("needs_brand", Atelier.save_model(Atelier.new_design("moto")) != "", "")
	_brand()
	_check("needs_name", Atelier.save_model(Atelier.new_design("moto")) != "", "")
	# every drawing gives a body with sensible figures
	var bad := 0
	var n := 0
	for k: String in Atelier.KORDER:
		for st: String in Atelier.STYLES[k]:
			for e: String in Atelier.ENGINES:
				var d := Atelier.fix({"kind": k, "style": st, "engine": e, "size": -1.0 if e == "eco" else 1.0, "mat": "carbon" if e == "max" else "steel", "trim": "top" if e == "max" else "base", "name": "x"})
				var s := Atelier.spec(d)
				var c := Atelier.unit_cost(d)
				var top := Atelier.top_kmh(s)
				var most: int = {"moto": 360, "bus": 180, "truck": 160, "plane": 900, "boat": 190, "yacht": 110}[k]
				n += 1
				if Atelier.worth(d) < c * 1.3 or Atelier.worth(d) > c * 3.2 or top < 30 or top > most or float(s["mass"]) <= 0.0 or Atelier.own_price(d) < int(Atelier.worth(d) * 0.9):
					bad += 1
					print("LINE odd %s %s %s: cost %d worth %d top %d" % [k, st, e, c, Atelier.worth(d), top])
			var d2 := Atelier.fix({"kind": k, "style": st, "name": "x"})
			var data := VehicleCatalog.body_of(Atelier.spec(d2))
			var bb := (data["body"] as ArrayMesh).get_aabb()
			_check("body_%s_%s" % [k, st], bb.size.z > float(Atelier.style(d2)[1]) * 0.72 and bb.size.z < float(Atelier.style(d2)[1]) * 1.35 and data.has("seat"), str(bb.size))
			print("LINE %s %s: %d km/h, cost %d, worth %d, develop %d" % [k, st, Atelier.top_kmh(Atelier.spec(d2)), Atelier.unit_cost(d2), Atelier.worth(d2), Atelier.develop_cost(d2)])
	_check("figures", bad == 0, "%d of %d odd" % [bad, n])
	Bank.st()["balance"] = 0
	Game.money = 100
	_check("poor", Atelier.save_model(Atelier.fix({"kind": "moto", "name": "Искра"})) != "" and not Atelier.has(), "")
	Game.money = 2000000000
	var id := _made("moto", "sport", "Искра")
	_check("saved", Atelier.has() and VehicleCatalog.all().has(id) and VehicleCatalog.spec(id)["name"] == "Комета Искра", str(VehicleCatalog.spec(id)["name"]))
	_check("same_name", Atelier.save_model(Atelier.fix({"kind": "bus", "name": "искра"})) != "", "")
	var gain := 0
	for i in 60:          # what one motorcycle brings in two months
		gain += Atelier.gain(Atelier.model(id))
		Game.day += 1
	print("LINE motorcycle: development %d, two months bring %d" % [int(Atelier.st()["spent"]), gain])
	_check("pays_back", gain > int(Atelier.st()["spent"]) * 1.5 and gain < int(Atelier.st()["spent"]) * 9, "")
	Game.day -= 60
	var best := 0
	var at := 0.0
	for p in 10:
		Atelier.model(id)["price"] = 0.7 + p * 0.1
		if Atelier.gain(Atelier.model(id)) > best:
			best = Atelier.gain(Atelier.model(id))
			at = 0.7 + p * 0.1
	_check("price_matters", at > 0.85 and at < 1.4, str(at))
	Atelier.model(id)["price"] = 1.0
	for h in 24:
		Atelier.tick(1.0)
	_check("sold", int(Atelier.model(id)["sold"]) > 0 and Atelier.met(["moto"], 0.3) == id and Atelier.met(["bus"], 0.3) == "", str(Atelier.model(id)["sold"]))
	var m0 := Game.funds()
	Atelier.daily()
	_check("paid_out", Game.funds() > m0, str(Game.funds() - m0))
	var c0 := Game.owned_vehicles.size()
	_ok(Atelier.build_one(id))
	_check("collection", Game.owned_vehicles.size() == c0 + 1 and String(Game.owned_vehicles[-1]["model"]) == id, "")
	_check("no_free_money", CarMarket.value(Game.owned_vehicles[-1]) < Atelier.own_price(Atelier.model(id)), "%d %d" % [CarMarket.value(Game.owned_vehicles[-1]), Atelier.own_price(Atelier.model(id))])
	var id2 := _made("yacht", "mega", "Волна")
	Atelier.drop(id2)
	Atelier.drop(id)
	Game.life = LifeState.fix(JSON.parse_string(JSON.stringify(Game.life)))
	AutoBrand.register_all()
	_check("deleted", not VehicleCatalog.all().has(id2) and VehicleCatalog.all().has(id) and Atelier.models().is_empty(), "")
	# nonsense from a broken save or another player
	var r := Atelier.spec({"kind": "plane", "style": 5, "engine": [], "c1": "zz", "size": "big", "opts": {"a": 1}, "name": null})
	_check("nonsense", String(r["kind"]) == "plane" and float(r["mass"]) > 0.0, "")

func _own(id: String) -> int:
	_ok(Atelier.build_one(id))
	return int(Game.owned_vehicles[-1]["id"])

func _atl_road() -> void:
	_quiet()
	_brand()
	for q: Array in [["moto", "sport", "Искра", 90.0], ["moto", "scooter", "Оса", 50.0], ["moto", "cruiser", "Дорога", 70.0], ["bus", "coach", "Экспресс", 45.0], ["bus", "mini", "Мост", 55.0], ["truck", "tank", "Титан", 45.0], ["truck", "van", "Куб", 45.0]]:
		var id := _made(q[0], q[1], q[2])
		var own := _own(id)
		w.teleport(Vector3(0, 0, 0) + w.gen.nodes[w.gen.nearest_node(Vector3(0, 0, -1700))] + Vector3(0, 1.0, 0), 0.0)
		await _secs(0.6)
		var v := w.spawner.deliver_owned(own, pl.global_position)
		await _secs(0.8)
		v.refuel_full()
		await _enter(v)
		# the long straight of the test ground: in a street a parked car or a tree stood in the way now and then
		var lane := Vector3(Autodrome.STRIP_X0 - 60.0, 4.8, Autodrome.STRIP_Z)
		v.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), lane)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		await _secs(1.5)
		Input.action_press("move_forward")
		var top := 0.0
		for i in 420:
			await get_tree().physics_frame
			top = maxf(top, v.kmh())
			if top > float(q[3]) + 15.0:
				break
		Input.action_release("move_forward")
		_check("drives_" + String(q[1]), top > float(q[3]) and pl.vehicle == v, "%.0f km/h" % top)
		pl.exit_vehicle(true) if pl.vehicle != null else null
		v.queue_free()
		await _secs(0.4)

func _atl_sea() -> void:
	_quiet()
	_brand()
	var lm: Landmarks = w.builder.landmarks
	w.teleport((lm.boat_spawns[0][0] as Vector3) + Vector3(6, 2, 0), 0.0)
	await _secs(1.5)
	for q: Array in [["boat", "speed", "Стрела"], ["boat", "cabin", "Чайка"], ["yacht", "cat", "Два"], ["yacht", "mega", "Королева"]]:
		var id := _made(q[0], q[1], q[2])
		var own := _own(id)
		_ok(Atelier.take(w, own))
		await _until(func() -> bool: return not w.interactions.busy() and pl.vehicle != null, 6.0)
		var v := pl.vehicle
		_check("aboard_" + String(q[1]), v != null and v.owned_id == own, "")
		if v == null:
			continue
		await _secs(2.0)
		var up := v.global_basis.y.y
		var y := v.global_position.y
		Input.action_press("move_forward")
		var top := 0.0
		var p0 := v.global_position
		await _secs(14.0)
		if OS.get_environment("TR") != "":
			print("AT %s went %.0f m from %s to %s" % [q[1], v.global_position.distance_to(p0), p0, v.global_position])
		top = v.speed * 3.6
		var y0 := v.global_rotation.y
		Input.action_press("move_left")
		await _secs(8.0)
		var turn := absf(angle_difference(y0, v.global_rotation.y))
		Input.action_release("move_left")
		Input.action_release("move_forward")
		var want := float(VehicleCatalog.spec(id)["real_top"])
		_check("floats_" + String(q[1]), up > 0.9 and v.global_basis.y.y > 0.85 and absf(y) < 3.5, "up %.2f y %.1f" % [up, y])
		_check("sails_" + String(q[1]), top > want * 0.6 and top < want * 1.15 and turn > 0.4, "%.0f of %.0f km/h, turn %.1f" % [top, want, turn])
		if OS.get_environment("TR") != "":
			print("AT %s at %s yaw %.1f v %.1f" % [q[1], v.global_position, v.global_rotation.y, v.speed])
		var here := v.global_position
		pl.exit_vehicle(true)
		await _secs(0.5)
		_check("leaves_" + String(q[1]), pl.vehicle == null and pl.global_position.distance_to(here) < 60.0, str(pl.global_position - here))
		v.queue_free()
		w.teleport((lm.boat_spawns[0][0] as Vector3) + Vector3(6, 2, 0), 0.0)
		await _secs(1.0)

func _atl_air() -> void:
	_quiet()
	_brand()
	for st: String in ["light", "sport", "twin", "jet"]:
		var id := _made("plane", st, "Крыло " + st)
		var own := _own(id)
		w.teleport(Vector3(-2800, WorldGen.CITY_Y + 1.2, 2168), 0.0)
		await _secs(1.0)
		var v := w.spawner.spawn_owned(own, Vector3(-2800, WorldGen.CITY_Y + 1.2, 2160), -PI * 0.5)
		await _secs(1.0)
		await _enter(v)
		await _secs(0.5)
		var y := v.global_position.y
		_check("stands_" + st, v.global_basis.y.y > 0.95, "%.2f" % v.global_basis.y.y)
		Input.action_press("sprint")
		var high := 0.0
		for i in 1500:
			await get_tree().physics_frame
			var up := v.speed > 38.0
			if up and v.global_basis.z.y > -0.22:
				Input.action_press("move_back")
			else:
				Input.action_release("move_back")
			high = maxf(high, v.global_position.y - y)
			if i % 90 == 0 and OS.get_environment("TR") != "":
				print("AT %s %d x %.0f v %.1f thr %.2f pitch %.2f y %.1f" % [st, i, v.global_position.x, v.speed, v.plane_throttle, -v.global_basis.z.y, v.global_position.y - y])
			if high > 60.0 or v.health <= 0.0:
				break
		Input.action_release("move_back")
		Input.action_release("sprint")
		_check("flies_" + st, high > 60.0 and v.health > 0.0, "%.0f m up at %.0f km/h, health %.0f" % [high, v.speed * 3.6, v.health])
		pl.exit_vehicle(true) if pl.vehicle != null else null
		v.queue_free()
		Game.set_health(100.0, 0.0)
		await _secs(0.3)

func _atl_ui() -> void:
	_quiet()
	_brand()
	w.hud.open_phone("firm", "atelier")
	await _secs(0.4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("page", ph.body.get_child_count() >= 9, str(ph.body.get_child_count()))
	for k: String in Atelier.KORDER:
		var p := AtelierPanel.draw_new(w, k)
		await _secs(0.2)
		for q: Array in AtelierPanel.OWN_PAGES:
			p._go(q[0])
			await get_tree().process_frame
			_check("p_%s_%s" % [k, q[0]], p._list.get_child_count() >= 1, "") if p._list.get_child_count() < 1 else null
		p.d["name"] = "Модель " + k
		p._save()
		await get_tree().process_frame
		_check("save_" + k, Atelier.models().size() == Atelier.KORDER.find(k) + 1 and is_instance_valid(p._model), p._msg.text)
		p._ask_delete()
		await get_tree().process_frame
		_check("asks", is_instance_valid(p._ask), "")
		p.close()
		await _secs(0.1)
	var p2 := AtelierPanel.draw_new(w, "moto", String(Atelier.models()[0]["id"]))
	await _secs(0.2)
	p2._ask_delete()
	await get_tree().process_frame
	for b: Button in p2._ask.find_children("*", "Button", true, false):
		if b.text == "Да, удалить":
			b.pressed.emit()
			break
	await _secs(0.3)
	_check("deleted", Atelier.models().size() == 5, str(Atelier.models().size()))
	CarStudio.open(w)
	await _secs(0.3)
	_check("cars_still_drawn", w.hud.overlay.get_child(0) is CarStudio, "")
	w.hud._close_overlay()

func _atl_shots() -> void:
	Game.life["phone"]["dnd"] = true
	_brand()
	var i := 0
	for q: Array in [["moto", "sport", {"c1": "1d4ed8", "finish": "metallic"}], ["moto", "bagger", {"c1": "0f172a"}], ["bus", "coach", {"c1": "0f766e"}], ["truck", "van", {"c1": "ea580c"}], ["truck", "tank", {"c1": "7c3aed"}], ["plane", "light", {"c1": "f5f5f5", "c2": "c1121f"}], ["plane", "twin", {"c1": "f8fafc", "c2": "0369a1"}], ["plane", "jet", {"c1": "f8fafc", "c2": "111827"}],
			["boat", "speed", {"c1": "dc2626", "c2": "f5f5f5"}], ["boat", "fish", {"c1": "f5f5f5", "c2": "1d4ed8"}], ["boat", "cabin", {"c1": "f5f5f5", "c2": "0f172a"}], ["yacht", "day", {"c1": "f8fafc", "c2": "0f172a"}], ["yacht", "cat", {"c1": "f8fafc", "c2": "0369a1"}], ["yacht", "fly", {"c1": "f8fafc", "c2": "0f172a"}], ["yacht", "mega", {"c1": "f8fafc", "c2": "1e3a8a"}]]:
		var p := AtelierPanel.draw_new(w, q[0])
		p.d = Atelier.fix({"kind": q[0], "style": q[1], "name": "Искра"}.merged(q[2]))
		p._go("kind")
		p._rebuild()
		p._spin = false
		p._yaw = 0.8
		await _secs(0.4)
		await _shot("%02d_%s_%s" % [i, q[0], q[1]])
		p.close()
		await _secs(0.1)
		i += 1
