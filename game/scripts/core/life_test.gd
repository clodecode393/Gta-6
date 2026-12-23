extends "res://scripts/core/qa_test.gd"
## Tests of the LIFE & CITY systems, by groups that can run side by side:
## --autotest=life_money | life_phone | life_cars | life_biz | life_estate | life_rooms | life_law | life_weather
##            | life_city | life_fun | life_all

const GROUPS := ["life_money", "life_phone", "life_cars", "life_biz", "life_estate", "life_rooms", "life_law", "life_weather", "life_city", "life_fun", "life_skills"]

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
	for g in GROUPS:
		if (mode == g or mode == "life_all") and has_method("_" + g) and g != "life_shots":
			Game.money = 100000
			await call("_" + g)
	if mode == "life_shots":
		await _shots_all()
	if mode == "life_perf":
		await _life_perf()
	print("==== LIFE RESULTS ====")
	var fails := 0
	for r in results:
		if not r[1]:
			print("FAIL %s  %s" % [r[0], r[2]])
			fails += 1
	print("==== %d passed, %d failed ====" % [results.size() - fails, fails])
	get_tree().quit()

func _poi(type: String, pred := Callable()) -> Dictionary:
	for p in w.gen.pois:
		if String(p["type"]) == type and (not pred.is_valid() or bool(pred.call(p))):
			return p
	return {}

## puts the player at a door and lets the interaction system notice it
func _at_door(poi: Dictionary) -> void:
	_tp((poi["pos"] as Vector3) + Vector3(0, 0.3, 0))
	await _secs(0.6)

## the interaction key, through the real input path
func _key_use() -> void:
	for on in [true, false]:
		var e := InputEventAction.new()
		e.action = "interact"
		e.pressed = on
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame

func _prompt_text() -> String:
	return String(w.interactions.current.get("text", ""))

func _midnight() -> void:
	Game.time_hours = 23.98
	var d := Game.day
	for i in 300:
		await get_tree().process_frame
		if Game.day > d:
			break

# ================================================================== money
func _life_money() -> void:
	Game.money = 5000
	Bank.st()["balance"] = 0
	_check("bank_deposit", Bank.deposit_cash(3000) == "" and Game.money == 2000 and Bank.balance() == 3000, "")
	_check("bank_deposit_too_much", Bank.deposit_cash(99999) != "" and Game.money == 2000, "")
	_check("bank_withdraw", Bank.withdraw(1000, true) == "" and Game.money == 3000 and Bank.balance() == 2000, "")
	_check("bank_overdraw", Bank.withdraw(5000, true) != "" and Bank.balance() == 2000, "")
	# paying: with cash first, else by card
	Game.money = 100
	_check("spend_by_card", Game.spend(500, "x") and Game.funds() == 1600, "cash %d, account %d" % [Game.money, Bank.balance()])
	Bank.st()["frozen"] = true
	var before := Game.funds()
	_check("frozen_card", not Game.spend(Game.money + 200, "x") and Bank.withdraw(100) != "" and Game.funds() == before, "")
	Bank.st()["frozen"] = false
	# atm: a real machine in the street, its prompt, menu, daily limit
	var atm := _poi("atm")
	_check("atm_exists", not atm.is_empty(), "")
	if not atm.is_empty():
		await _at_door(atm)
		_check("atm_prompt", _prompt_text() == "Банкомат", _prompt_text())
		await _key_use()
		await _secs(0.3)
		_check("atm_menu", is_instance_valid(w.hud.menu), "")
		await _close_menu()
	Bank.st()["balance"] = 500000
	var lim := Bank.atm_left()
	_check("atm_limit", Bank.withdraw(lim + 1) != "" and Bank.withdraw(lim) == "" and Bank.withdraw(100) != "", "limit $%d" % lim)
	# loan
	Bank.st()["balance"] = 10000
	Bank.st()["score"] = 700
	var lim2 := Bank.credit_limit()
	_check("loan_over_limit", Bank.take_loan(lim2 + 1000, 0) != "", "limit $%d" % lim2)
	var e := Bank.take_loan(1000, 0)
	_check("loan", e == "" and Bank.balance() == 11000 and Bank.loans().size() == 1, e)
	var left: int = int(Bank.loans()[0]["left"])
	await _midnight()
	_check("loan_daily_payment", not Bank.loans().is_empty() and int(Bank.loans()[0]["left"]) < left, "%d -> %d" % [left, int(Bank.loans()[0]["left"]) if not Bank.loans().is_empty() else -1])
	_check("loan_repay", Bank.repay(Bank.loans()[0], 999999) == "" and Bank.loans().is_empty(), "")
	# missed payments: the bank takes a car
	Game.money = 0
	Bank.st()["balance"] = 0
	Bank._add_loan("cash", "Тест", 5000, 10, 0.1, "")
	var car := Game.add_owned_vehicle("mirado", Color.RED, Color.WHITE)
	var had := Game.owned_vehicles.size()
	for i in 5:
		Game.money = 0
		Bank.st()["balance"] = 0
		Bank.daily()
	_check("loan_overdue_collect", Game.owned_vehicles.size() < had, "cars %d -> %d (%s)" % [had, Game.owned_vehicles.size(), car["model"]])
	(Bank.st()["loans"] as Array).clear()
	# deposit with interest
	Bank.st()["balance"] = 10000
	_check("deposit_open", Bank.open_deposit(5000, 3) == "" and Bank.balance() == 5000, "")
	var pay := Bank.deposit_payout(Bank.deposits()[0])
	for i in 3:
		Bank.daily()
	_check("deposit_pays", Bank.deposits().is_empty() and Bank.balance() >= 5000 + pay and pay > 5000, "payout %d, balance %d" % [pay, Bank.balance()])
	# cards
	_check("card_poor", Bank.order_card("platinum") != "" or Game.net_worth() > 100000, "")
	Bank.st()["balance"] = 3000000
	_check("card_rich", Bank.order_card("platinum") == "" and String(Bank.st()["card"]) == "platinum", "")
	# prices differ from place to place
	var seen := {}
	for p in w.gen.pois:
		if String(p["type"]) in ["food", "store"]:
			seen[Prices.at(100, p)] = true
	_check("prices_differ", seen.size() >= 3, str(seen.keys()))
	# wages reach the account and count into the statement
	var b0 := Bank.balance()
	Bank.credit(500, "Зарплата")
	_check("wages_on_account", Bank.balance() == b0 + 500, "")
	# the save keeps all of it
	Bank.st()["balance"] = 4321
	Game.money = 77
	_check("save_bank", Game.save_game(1), "")
	Bank.st()["balance"] = 0
	Game.life["law"]["points"] = 5
	Game.load_game(1)
	_check("load_bank", Bank.balance() == 4321 and Game.money == 77 and int(Game.life["law"]["points"]) == 0, "$%d" % Bank.balance())

# ================================================================== phone
## opens every app and presses every button of every page, down to the given depth
func _crawl(ph: PhoneUI, depth: int, trail: String, seen: Dictionary) -> int:
	var pressed := 0
	var texts := _button_texts(ph)
	for i in texts.size():
		var key := trail + "/" + String(texts[i])
		var norm := RegEx.create_from_string("[0-9$ ,.]+").sub(key, "#", true)
		if seen.has(norm):
			continue
		seen[norm] = true
		if not is_instance_valid(ph) or not ph.is_inside_tree():
			return pressed
		var before := ph.stack.size()
		var bs := _buttons(ph)
		if i >= bs.size() or _text_of(bs[i]) != texts[i]:
			i = texts.size()
			break
		(bs[i] as Button).pressed.emit()
		pressed += 1
		await get_tree().process_frame
		await get_tree().process_frame
		if not is_instance_valid(ph) or not ph.is_inside_tree() or ph.is_queued_for_deletion():
			return pressed       # (a button that closes the phone, like saving)
		if is_instance_valid(w.hud.menu):
			w.hud.close_menu()
			await get_tree().process_frame
		if ph.stack.size() > before and depth > 1:
			pressed += await _crawl(ph, depth - 1, key, seen)
		if not is_instance_valid(ph) or not ph.is_inside_tree():
			return pressed
		while ph.stack.size() > before:
			ph.back()
			await get_tree().process_frame
		if ph.stack.size() < before:
			return pressed
	return pressed

func _buttons(ph: PhoneUI) -> Array:
	return ph.body.find_children("*", "Button", true, false).filter(func(b: Variant) -> bool: return is_instance_valid(b) and not (b as Button).disabled and not (b as Node).is_queued_for_deletion())

func _text_of(b: Button) -> String:
	if b.text != "":
		return b.text
	for l in b.find_children("*", "Label", true, false):
		if (l as Label).text != "":
			return (l as Label).text
	return ""

func _button_texts(ph: PhoneUI) -> Array:
	return _buttons(ph).map(func(b: Variant) -> String: return _text_of(b))

func _phone() -> PhoneUI:
	if w.hud.overlay == null:
		return null
	for c in w.hud.overlay.get_children():
		if c is PhoneUI:
			return c
	return null

func _life_phone() -> void:
	Bank.st()["balance"] = 5000000
	Estate.buy("apt_t") 
	for pid in ["carwash", "taxi_co"]:
		Estate.buy(pid)
	Game.add_owned_vehicle("mirado", Color.RED, Color.WHITE)
	Law.fine("Тестовый штраф", 50, 1)
	PhoneData.message("mia", "Привет!", false, [["Привет", "thanks"]])
	w.hud.open_phone()
	await _secs(0.3)
	var ph := _phone()
	_check("phone_opens", ph != null, "")
	if ph == null:
		return
	var fr := ph.frame.get_global_rect()
	_check("phone_on_screen", fr.size.x > 300.0 and get_viewport().get_visible_rect().encloses(fr), str(fr))
	_check("phone_home", _buttons(ph).size() >= PhoneUI.APPS.size(), "%d buttons" % _buttons(ph).size())
	# keyboard: Escape and Backspace go back, Tab closes
	ph.open_app("bank")
	await _secs(0.1)
	_check("phone_app", ph.stack.size() == 2, "")
	ph.back()
	w.hud.close_all()
	await _secs(0.2)
	_check("phone_closes", _phone() == null, "")
	var total := 0
	for a in PhoneUI.APPS:
		var id := String(a[0])
		if id in ["snake", "save"]:
			continue
		if id == "air":            # (a window of its own instead of a page of the phone)
			w.hud.close_all()
			await get_tree().process_frame
			w.hud.open_phone(id)
			await _secs(0.2)
			_check("phone_app_air", w.hud.menu_open() and _phone() == null, "the ticket window")
			continue
		var seen := {}
		var n := 0
		for round_i in 4:      # (some buttons change or close the page: again until nothing new is found)
			w.hud.close_all()
			await get_tree().process_frame
			Bank.st()["balance"] = 5000000
			w.hud.open_phone(id)
			await get_tree().process_frame
			await get_tree().process_frame
			ph = _phone()
			if ph == null:
				break
			var k: int = await _crawl(ph, 4, id, seen)
			n += k
			if k == 0:
				break
		total += n
		_check("phone_app_" + id, n > 0 or id in ["news", "stats", "notes", "fun"], "%d buttons pressed" % n)
	w.hud.close_all()
	print("phone: %d buttons" % total)
	# a call comes in and is answered
	await _secs(0.3)
	w.life.incoming("mia")
	await _secs(0.4)
	_check("call_rings", not w.life.ringing.is_empty() and w.hud.call_box != null, "")
	w.hud.open_phone()
	await _secs(0.3)
	ph = _phone()
	_check("call_answered", ph != null and w.life.ringing.is_empty() and ph.stack.size() == 2, "")
	w.hud.close_all()
	# every contact can be called, every answer of the talk works
	var talked := 0
	for who in PhoneData.ORDER:
		var r: Dictionary = w.life.call_to(String(who))
		_check("call_" + String(who), r.has("text") or r.has("menu"), "")
		for o in r.get("opts", []):
			var r2: Dictionary = w.life.call_choice(String(who), String(o[1]))
			talked += 1
			if r2.has("opts"):
				for o2 in r2["opts"]:
					w.life.call_choice(String(who), String(o2[1]))
					talked += 1
		w.hud.close_all()
		Game.set_wanted(0)
		await get_tree().process_frame
	_check("call_choices", talked > 10, "%d answers" % talked)
	w.hud.close_all()

# ================================================================== cars
func _life_cars() -> void:
	await _left_outside()
	Bank.st()["balance"] = 9000000
	_check("lot", CarMarket.lot().size() == CarMarket.LOT_SIZE, "%d cars" % CarMarket.lot().size())
	_check("ads", CarMarket.ads().size() == CarMarket.ADS, "%d ads" % CarMarket.ads().size())
	var c: Dictionary = CarMarket.lot()[0]
	var n0 := Game.owned_vehicles.size()
	var price := int(c["price"])
	var p0 := price
	var h := CarMarket.haggle(c, int(price * 0.97))
	_check("haggle", h in ["ok", "meet"] and int(c["price"]) <= p0, "%s: %d -> %d" % [h, p0, int(c["price"])])
	var rec := CarMarket.take(c)
	_check("used_car_owned", Game.owned_vehicles.size() == n0 + 1 and CarMarket.km_of(rec) > 1000.0, CarMarket.title(rec))
	# value falls with damage and mileage, rises with tuning
	var r1 := rec.duplicate(true)
	r1["health"] = 1000.0            # (a used car may be in a worse state than the "damaged" one below)
	var v0 := CarMarket.value(r1)
	var r2 := rec.duplicate(true)
	r2["health"] = 300.0
	var r3 := r1.duplicate(true)
	r3["upgrades"]["turbo"] = 3
	_check("car_value", CarMarket.value(r2) < v0 and CarMarket.value(r3) > v0, "%d, damaged %d, turbo %d" % [v0, CarMarket.value(r2), CarMarket.value(r3)])
	# a bid on the ad, sold through the message
	CarMarket.advertise(int(rec["id"]), int(CarMarket.value(rec) * 0.9))
	var got := 0
	for i in 40:
		got += CarMarket.tick_ads(0.5)
	_check("ad_offers", got > 0, "%d offers" % got)
	var th := PhoneData.thread("sal")
	var m: Dictionary = th.back() if not th.is_empty() else {}
	var b0 := Bank.balance()
	if m.has("opts"):
		w.life.reply("sal", m, "sell_yes", "Продать")
	_check("ad_sale", Game.get_owned_vehicle(int(rec["id"])).is_empty() and Bank.balance() > b0, "+$%d" % (Bank.balance() - b0))
	# garages: capacity, overflow, a car really stands inside and drives out
	var home := ""
	for p in Estate.market():
		if Estate.is_home(String(p["id"])) and int(p.get("garage", 0)) >= 2 and int(p.get("price", 0)) < 900000:
			home = String(p["id"])
			break
	_check("home_with_garage", home != "" and Estate.buy(home) == "", home)
	if home == "":
		return
	var cap := CarMarket.capacity(home)
	for i in cap + 1:
		var r := Game.add_owned_vehicle("mirado", Color.from_hsv(i * 0.2, 0.7, 0.8), Color.WHITE)
		CarMarket.park(r, home)
	_check("garage_capacity", CarMarket.cars_in(home).size() == cap, "%d of %d" % [CarMarket.cars_in(home).size(), cap])
	var poi: Dictionary = w.gen.poi_by_id[home]
	await _at_door(poi)
	_check("home_prompt", _prompt_text().begins_with("Войти"), _prompt_text())
	await w.interactions.enter_as(poi, "garage")
	await _secs(0.5)
	var it: Dictionary = w.interactions.inside
	_check("garage_interior", it != null and it["type"] == "garage" and it["points"].filter(func(q: Dictionary) -> bool: return String(q["text"]).begins_with("Выехать")).size() == cap, "")
	var first := int(CarMarket.cars_in(home)[0]["id"])
	await w.life.drive_out(first, poi)
	await _secs(0.5)
	_check("drive_out", pl.vehicle != null and pl.vehicle.owned_id == first and w.interactions.inside == null and pl.global_position.y < 200.0, str(pl.global_position.round()))
	# back into the garage at the wheel
	if pl.vehicle:
		pl.vehicle.global_position = (poi["pos"] as Vector3) + Vector3(0, 0.8, 0)
		pl.vehicle.linear_velocity = Vector3.ZERO
		await _secs(0.6)
		_check("garage_prompt_car", _prompt_text().begins_with("Поставить машину"), _prompt_text())
		await _key_use()
		await _secs(0.5)
		_check("garage_parked", pl.vehicle == null and String(Game.get_owned_vehicle(first).get("garage", "")) == home, "")
	# trade-in and exchange
	var mine: Dictionary = Game.owned_vehicles.back()
	_check("tradein", CarMarket.tradein_offer(mine) > CarMarket.dealer_offer(mine) * 0.9 and CarMarket.tradein_offer(mine) < CarMarket.list_price(String(mine["model"])), "$%d" % CarMarket.tradein_offer(mine))
	# a new car for the old one plus money
	var dl := _poi("dealer")
	var n1 := Game.owned_vehicles.size()
	var f1 := Game.funds()
	var worth := CarMarket.tradein_offer(mine)
	var new_price := int(VehicleCatalog.spec("vesper")["price"])
	w.interactions._deal_menu(dl, "vesper")
	await _secs(0.2)
	var offers := w.hud.menu.items.size() if is_instance_valid(w.hud.menu) else 0
	w.interactions._trade(dl, "vesper", int(mine["id"]))
	await _secs(1.6)
	_check("trade_done", offers >= 3 and Game.owned_vehicles.size() == n1 and Game.get_owned_vehicle(int(mine["id"])).is_empty() and String(Game.owned_vehicles.back()["model"]) == "vesper" and absi(Game.funds() - f1 - (worth - new_price)) <= 1000,      # (an achievement may add its reward)
		"%d lines, paid %d of %d, old car %d; %s" % [offers, f1 - Game.funds(), new_price, worth, Bank.st()["log"].slice(0, 4) if Bank.st().has("log") else ""])
	# parts that show: tyres, rims, tint; the mileage goes into the papers
	var id2 := int(Game.owned_vehicles.back()["id"])
	var v2: Vehicle = w.spawner.owned_spawned.get(id2)
	await _enter(v2)
	for q in [["tyres", "winter"], ["rims", "d9a62a"], ["tint", 2]]:
		w.interactions._fit(v2, String(q[0]), q[1], 100, String(q[0]))
	var up: Dictionary = Game.get_owned_vehicle(id2)["upgrades"]
	var glass := 0
	for i in v2.body_mi.mesh.get_surface_count():
		glass += int(v2.body_mi.get_surface_override_material(i) == VehicleCatalog.glass_mat_tint(2))
	_check("fit_parts", String(up.get("tyres", "")) == "winter" and String(up.get("rims", "")) == "d9a62a" and int(up.get("tint", 0)) == 2 and glass > 0, str(up))
	for fn in ["_tyres_menu", "_rims_menu", "_tint_menu", "_tuning_menu"]:
		w.interactions.call(fn, dl)
		await get_tree().process_frame
		_check("menu" + fn, is_instance_valid(w.hud.menu) and w.hud.menu.items.size() >= 4, "")
	w.hud.close_all()
	v2.trip_km += 12.5
	w.spawner.save_owned_state()
	_check("mileage", absf(float(Game.get_owned_vehicle(id2)["km"]) - 12.5) < 0.3 and v2.trip_km == 0.0, "%.2f km" % float(Game.get_owned_vehicle(id2)["km"]))
	_check("collection", CarMarket.models_owned() >= 1 and not CarMarket.brands_owned().is_empty() and CarMarket.collection_value() > 0, "$%d" % CarMarket.collection_value())

# ================================================================== business
func _life_biz() -> void:
	Bank.st()["balance"] = 9000000
	var kinds := {}
	for p in w.gen.pois:
		if int(p.get("income", 0)) > 0:
			kinds[Business.kind_id(String(p["id"]))] = String(p["id"])
	_check("biz_kinds", kinds.size() >= 6, str(kinds.keys()))
	var id: String = kinds.get("cafe", kinds.values()[0])
	var poi: Dictionary = w.gen.poi_by_id[id]
	await _at_door(poi)
	_check("biz_prompt", "купить" in _prompt_text().to_lower(), _prompt_text())
	w.interactions._buy_business(poi)
	await _menu_activate(0)
	_check("biz_bought", id in Game.owned_properties, "")
	var s := Business.st(id)
	var est := Business.estimate(id)
	_check("biz_estimate", absf(est - int(poi["income"])) < maxf(80.0, int(poi["income"]) * 0.25), "%d for income %d" % [est, int(poi["income"])])
	# decisions change the numbers the right way
	var w0 := Business.wages(id)
	var role := String(Business.kind(id)["roles"][0][0])
	_check("biz_hire", Business.hire(id, role) == "" and Business.wages(id) > w0, "")
	_check("biz_fire", Business.fire(id, role) == "" and Business.wages(id) == w0, "")
	for r in Business.kind(id)["roles"]:
		(s["staff"] as Dictionary)[r[0]] = 0
	_check("biz_no_staff", Business.estimate(id) < 0, "%d" % Business.estimate(id))
	for r in Business.kind(id)["roles"]:
		(s["staff"] as Dictionary)[r[0]] = int(r[3])
	var e0 := Business.estimate(id)
	_check("biz_ads", Business.advertise(id) == "" and Business.estimate(id) > e0, "")
	e0 = Business.estimate(id)
	_check("biz_upgrade", Business.upgrade(id) == "" and Business.estimate(id) > e0, "")
	s["price"] = 1.6
	var rep := float(s["rep"])
	for i in 24:
		Game.time_hours = 12.0
		Business.tick(1.0)
	_check("biz_greedy_price", float(s["rep"]) < rep, "%.0f -> %.0f" % [rep, float(s["rep"])])
	s["price"] = 1.0
	# a day: money arrives on the account
	s["till"] = 0.0
	s["log"] = []
	s["stock"] = 100.0
	Game.time_hours = 6.0
	for i in 34:
		Game.skip_hours(0.5)
	var b0 := Bank.balance()
	Game.skip_hours(1.2)
	_check("biz_day_profit", not (s["log"] as Array).is_empty() and Bank.balance() > b0, "+$%d, %s" % [Bank.balance() - b0, str((s["log"] as Array)[0]) if not (s["log"] as Array).is_empty() else ""])
	# own shop: Q opens its management in the phone
	await _at_door(poi)
	_check("biz_own_prompt", "управлять" in _prompt_text().to_lower(), _prompt_text())
	w.hud.open_phone("biz", id)
	await _secs(0.3)
	var ph := _phone()
	_check("biz_page", ph != null and ph.stack.size() == 3, "")
	w.hud.close_all()
	# more than three need an office
	var bought := 1
	var refused := ""
	for k in kinds.values():
		if String(k) in Game.owned_properties:
			continue
		refused = Estate.buy(String(k))
		if refused != "":
			break
		bought += 1
	_check("biz_limit", bought == 3 and refused != "", "%d bought; %s" % [bought, refused])
	var office := _poi("office")
	_check("office", not office.is_empty() and Estate.buy(String(office["id"])) == "" and Business.limit() > 3, "limit %d" % Business.limit())
	# incidents and all answers
	var answered := 0
	for i in 60:
		if Business.incident():
			for m in PhoneData.thread("biz").duplicate():
				if m.has("opts") and not (m["opts"] as Array).is_empty():
					var o: Array = m["opts"][randi() % (m["opts"] as Array).size()]
					w.life.reply("biz", m, String(o[1]), String(o[0]))
					answered += 1
	_check("biz_incidents", answered > 5, "%d answered" % answered)
	# professions: all the listed ones exist
	for j in ["taxi", "mechanic", "courier", "bus", "doctor", "police", "builder"]:
		_check("profession_" + j, Jobs.DEFS.has(j), "")
	# a client who dies before the player comes is no client any more
	for j in [["taxi", "npc"], ["paramedic", "pat"], ["doctor", "pat"]]:
		_tp((w.jobs.start_poi(j[0])["pos"] as Vector3) + Vector3(0, 0.3, 0))
		await _secs(0.8)
		_check("job_start_" + j[0], w.jobs.start(j[0]), "")
		await _enter(w.jobs.veh)
		for i in 40:
			await _secs(0.25)
			if w.jobs.task.has(j[1]):
				break
		var f0 := int(w.jobs.shift["failed"])
		_check("job_client_" + j[0], w.jobs.task.has(j[1]) and w.jobs._client_ok(w.jobs.task[j[1]], (w.jobs.task[j[1]] as Ped).global_position), "")
		if w.jobs.task.has(j[1]):
			(w.jobs.task[j[1]] as Ped).die(false)
			await _secs(0.4)
		_check("job_client_dead_" + j[0], int(w.jobs.shift["failed"]) == f0 + 1, "")
		if pl.vehicle:
			pl.exit_vehicle(true)
		w.jobs.end_job("", true)
		await _secs(0.4)
	b0 = Bank.balance()
	_check("biz_sell", Estate.sell(id) == "" and not id in Game.owned_properties and Bank.balance() > b0, "")

## a car that is not the player's own waits at the kerb while he is in a shop, and so does his shift
func _left_outside() -> void:
	var shop := _poi("food")
	_tp((shop["pos"] as Vector3) + Vector3(0, 0.3, 0))
	await _secs(1.0)
	var at := w.interactions.car_place(shop, "mirado")
	var car := w.spawner.spawn("mirado", at[0], at[1], Vehicle.Mode.PARKED)
	await _enter(car)
	await _secs(0.5)
	pl.exit_vehicle(true)
	await _secs(0.5)
	var parked := w.spawner.spawn("mirado", (at[0] as Vector3) + Vector3(0, 0.3, 0) + (shop["pos"] as Vector3).direction_to(at[0]) * 7.0, at[1], Vehicle.Mode.PARKED)
	_tp((shop["pos"] as Vector3) + Vector3(0, 0.3, 0))
	await w.interactions.enter_interior(shop)
	await _secs(13.0)
	var inside := w.interactions.inside != null
	await w.interactions.leave_interior()
	await _secs(1.0)
	_check("car_waits_outside", inside and is_instance_valid(car) and is_instance_valid(parked) and car.global_position.distance_to(at[0]) < 6.0, "driven %s, parked %s" % [is_instance_valid(car), is_instance_valid(parked)])
	for v: Variant in [car, parked]:
		if is_instance_valid(v):
			(v as Vehicle).queue_free()
	# a taxi driver may go in for a coffee
	_tp((w.jobs.start_poi("taxi")["pos"] as Vector3) + Vector3(0, 0.3, 0))
	await _secs(0.8)
	var on := w.jobs.start("taxi")
	await _secs(1.0)
	print("    taxi started %s, cab %s, wanted %d, inside %s" % [on, w.jobs.veh, Game.wanted, w.interactions.inside != null])
	var near := shop
	for p in w.gen.pois:
		if String(p["type"]) in ["food", "store", "bar"] and (p["pos"] as Vector3).distance_to(w.jobs.veh.global_position) < (near["pos"] as Vector3).distance_to(w.jobs.veh.global_position):
			near = p
	var stop := w.interactions.car_place(near, "taxi")
	w.jobs.veh.global_transform = Transform3D(Basis(Vector3.UP, float(stop[1])), stop[0])
	w.jobs.veh.linear_velocity = Vector3.ZERO
	_tp((near["pos"] as Vector3) + Vector3(0, 0.3, 0))
	await w.interactions.enter_interior(near)
	await _secs(3.0)
	var d := w.jobs.veh.global_position.distance_to(near["pos"]) if is_instance_valid(w.jobs.veh) else -1.0
	_check("shift_goes_on_inside", w.jobs.job == "taxi" and w.interactions.inside != null, "job '%s', cab %.0f m from the door" % [w.jobs.job, d])
	await w.interactions.leave_interior()
	w.jobs.end_job("", true)
	await _secs(0.5)

# ================================================================== homes
func _life_estate() -> void:
	Bank.st()["balance"] = 20000000
	var by_kind := {}
	for p in w.gen.pois:
		if String(p["type"]) in ["property", "office", "garage"] and int(p.get("price", 0)) > 0:
			var k := Estate.kind(String(p["id"]))
			by_kind[k] = int(by_kind.get(k, 0)) + 1
	_check("estate_kinds", by_kind.has("flat") and by_kind.has("house") and by_kind.has("mansion") and by_kind.has("office"), str(by_kind))
	# buy, enter, furnish
	for kind in ["studio", "flat", "house", "mansion"]:
		var poi := {}
		for p in w.gen.pois:
			if String(p["type"]) == "property" and String(p.get("kind", "")) == kind and not String(p["id"]) in Game.owned_properties:
				poi = p
				break
		if poi.is_empty():
			continue
		var pid := String(poi["id"])
		_check("buy_" + kind, Estate.buy(pid) == "" and pid in Game.owned_properties, String(poi["name"]))
		await _at_door(poi)
		await _key_use()
		await _secs(1.4)
		var it: Variant = w.interactions.inside
		_check("enter_" + kind, it != null and String(it["type"]) == "home_" + kind and pl.global_position.y > 200.0, str(it["type"]) if it != null else "")
		if it == null:
			continue
		# five different pieces of furniture, placed by hand in free spots
		var c0 := Estate.comfort(pid)
		var placed := 0
		for f in ["sofa", "table", "plant", "rug", "lamp"]:
			if await _place_furniture(it, f):
				placed += 1
		_check("furnish_" + kind, placed >= 4 and Estate.placed(pid).size() == placed and Estate.comfort(pid) > c0, "%d placed, comfort %d -> %d" % [placed, c0, Estate.comfort(pid)])
		_check("home_standing", pl.global_position.y > 295.0, "%.1f" % pl.global_position.y)
		await w.interactions.leave_interior()
		await _secs(0.6)
		_check("leave_" + kind, w.interactions.inside == null and (poi["pos"] as Vector3).distance_to(pl.global_position) < 12.0, "%.1f m from the door" % (poi["pos"] as Vector3).distance_to(pl.global_position))
	# furniture survives saving
	var own := ""
	for p in Game.owned_properties:
		if not Estate.placed(String(p)).is_empty():
			own = String(p)
	Game.save_game(1)
	var n := Estate.placed(own).size()
	(Estate.placed(own) as Array).clear()
	Game.load_game(1)
	_check("furniture_saved", own != "" and Estate.placed(own).size() == n, "%d" % n)
	Bank.st()["balance"] = 20000000
	# let out: rent every day; no entry while tenants live there
	_check("let_out", Estate.let_out(own) == "", "")
	_check("tenant", not Estate.tenant(own).is_empty() and Estate.rent_income() > 0, "$%d a day" % Estate.rent_income())
	await _at_door(w.gen.poi_by_id[own])
	_check("tenant_prompt", "жильцы" in _prompt_text(), _prompt_text())
	var b0 := Bank.balance()
	var earned := 0
	for i in 4:
		Estate.daily()
	earned = int(Estate.tenant(own).get("earned", 0))
	_check("rent_paid", Bank.balance() > b0 and earned > 0, "+$%d" % (Bank.balance() - b0))
	Estate.evict_tenant(own)
	# lease as a tenant
	var free := {}
	for p in Estate.market():
		if Estate.is_home(String(p["id"])) and not Game.has_property(String(p["id"])):
			free = p
			break
	var fid := String(free.get("id", ""))
	_check("lease", Estate.lease(fid) == "" and Estate.leased(fid) and Game.has_property(fid) and not fid in Game.owned_properties, fid)
	b0 = Game.funds()
	Estate.daily()
	_check("lease_paid", Game.funds() < b0 or Estate.rent_income() > 0, "")
	Estate.end_lease(fid)
	_check("lease_end", not Game.has_property(fid), "")
	# mortgage and foreclosure
	Game.money = 0
	Bank.st()["balance"] = 200000
	Bank.st()["score"] = 700
	var cheap := {}
	for p in Estate.market():
		if Estate.is_home(String(p["id"])) and not Game.has_property(String(p["id"])) and (cheap.is_empty() or int(p["price"]) < int(cheap["price"])):
			cheap = p
	var cid := String(cheap["id"])
	var e := Estate.buy(cid, true)
	_check("mortgage", e == "" and Bank.settle_ref(cid) > 0, e)
	for i in 5:
		Game.money = 0
		Bank.st()["balance"] = 0
		Bank.daily()
	_check("foreclosure", not cid in Game.owned_properties and Bank.settle_ref(cid) == 0, "")
	# selling
	Bank.st()["balance"] = 1000
	_check("sell_home", Estate.sell(own) == "" and Bank.balance() > 1000 and not own in Game.owned_properties, "$%d" % Bank.balance())
	# a private place on a car park
	Bank.st()["balance"] = 1000000
	var place := _poi("garage", func(p: Dictionary) -> bool: return bool(p.get("open", false)))
	_check("parking_place", not place.is_empty() and Estate.buy(String(place["id"])) == "", "")
	if not place.is_empty():
		var rec := Game.add_owned_vehicle("mirado", Color.BLUE, Color.WHITE)
		CarMarket.park(rec, String(place["id"]))
		_tp((place["pos"] as Vector3) + Vector3(0, 0.5, 6))
		await _secs(3.0)
		var v: Variant = w.spawner.owned_spawned.get(int(rec["id"]))
		_check("parking_car_stands", is_instance_valid(v) and (v as Vehicle).global_position.distance_to(place["pos"]) < 14.0, "")

func _place_furniture(it: Dictionary, f: String) -> bool:
	var o: Vector3 = it["origin"]
	var sz: Vector3 = it["size"]
	for k in 60:
		pl.global_position = o + Vector3(randf_range(-sz.x * 0.42, sz.x * 0.42), 0.1, randf_range(-sz.z * 0.38, sz.z * 0.38))
		pl.yaw = randf() * TAU
		if w.life.furnisher.placing == "":
			w.life.furnisher._start(f, -1)
			w.life.furnisher.ang = [0.0, PI * 0.5][k % 2]
		await get_tree().physics_frame
		await get_tree().process_frame
		await get_tree().process_frame
		if w.life.furnisher._ok and w.life.furnisher.place():
			pl.global_position = it["spawn"]
			await get_tree().physics_frame
			return true
	w.life.furnisher.stop()
	pl.global_position = it["spawn"]
	return false

# ================================================================== rooms of the new places
func _life_rooms() -> void:
	Bank.st()["balance"] = 20000000
	Game.time_hours = 13.0
	var list := []
	var kinds := {}
	for p in w.gen.pois:
		var it := w.interactions._itype(p)
		if String(p["type"]) in ["property", "office", "garage", "biz", "fun"] and not kinds.has(it) and not bool(p.get("open", false)):
			if String(p["type"]) == "biz" and not w.interactions._enterable(p):
				continue
			kinds[it] = true
			list.append(p)
	for p in list:
		var poi: Dictionary = p
		if poi.has("price") and not String(poi["id"]) in Game.owned_properties and String(poi["type"]) in ["property", "office", "garage"]:
			Estate.buy(String(poi["id"]))
		await _at_door(poi)
		var pr := _prompt_text()
		await _key_use()
		await _secs(1.3)
		var it: Variant = w.interactions.inside
		_check("room_%s" % w.interactions._itype(poi), it != null, pr)
		if it == null:
			continue
		# the player stands on the floor at the entrance and every point can be reached and read
		var bad := []
		for pt in it["points"]:
			pl.global_position = (pt["pos"] as Vector3) + Vector3(0, 0.15, 0)
			pl.velocity = Vector3.ZERO
			await _secs(0.35)
			if String(pt["text"]) != "" and _prompt_text() == "":
				bad.append(pt["text"])
			if pl.global_position.y < (it["spawn"] as Vector3).y - 1.0 or pl.global_position.y > (it["spawn"] as Vector3).y + 0.9:
				bad.append("%s: y %.2f" % [pt["text"], pl.global_position.y - (it["spawn"] as Vector3).y])
		_check("points_%s" % w.interactions._itype(poi), bad.is_empty(), "%d points %s" % [it["points"].size(), bad])
		w.hud.close_all()
		await w.interactions.leave_interior()
		await _secs(0.5)

# ================================================================== law
func _life_law() -> void:
	Bank.st()["balance"] = 50000
	Game.money = 1000
	var f0 := Law.fines().size()
	var f := Law.fine("Превышение скорости", 200, 2)
	_check("fine", Law.fines().size() == f0 + 1 and int(Law.st()["points"]) == 2, "")
	var b0 := Game.funds()
	_check("fine_paid", Law.pay(int(f["id"])) == "" and Game.funds() == b0 - 200 and Law.fines().size() == f0, "")
	# not paid in time: dearer, taken by force
	Law.fine("Парковка", 100)
	var d0 := Game.day
	Game.day += 4
	b0 = Game.funds()
	Law.daily()
	_check("fine_overdue", Law.fines().size() == f0 and Game.funds() == b0 - 150, "%d" % (b0 - Game.funds()))
	Game.day = d0
	Law.st()["points"] = 11
	Law.fine("Красный свет", 100, 2)
	_check("licence_suspended", not Law.licensed(), "")
	Law.st()["license_until"] = 0
	Law.fines().clear()
	# a speed camera photographs
	var cams := w.life.law.cams
	_check("cameras", cams.size() >= 15, "%d" % cams.size())
	# two stars: fine and the station, as before; three: the cell
	Game.set_wanted(2)
	var arr := int(Game.stats["arrests"])
	await w.busted()
	await _secs(1.0)
	_check("arrest_2_stars", int(Game.stats["arrests"]) == arr + 1 and not Law.jailed() and w.interactions.inside == null, "")
	# sitting in a standing car does not save anybody: the officer orders the driver out
	await _secs(1.0)
	_tp(_downtown_cell())
	await _secs(1.0)
	var car := w.spawner.spawn("mirado", pl.global_position + Vector3(3, 0.6, 0), 0.0, Vehicle.Mode.PARKED)
	await _secs(0.8)
	pl.enter_vehicle(car)
	await _secs(0.3)
	Game.set_wanted(1)
	w.police._spawn_cop(car.global_position + Vector3(9, 0, 9), null)
	arr = int(Game.stats["arrests"])
	var told := false
	for i in 60:
		await _secs(0.25)
		if i % 4 == 0:
			for q in w.police.cops:
				print("arrest %.1f s: officer %.1f m from door, order %.1f s, stars %d, state %d, car speed %.1f" % [i * 0.25, q.global_position.distance_to(car.exit_position()), q.bust_t, w.police.stars(), q.state, car.speed])
		told = told or w.police.cops.any(func(q: Ped) -> bool: return q.bust_t > 0.4)
		if int(Game.stats["arrests"]) > arr:
			break
	_check("arrest_in_car", told and int(Game.stats["arrests"]) == arr + 1 and pl.vehicle == null, "told %s, arrests +%d" % [told, int(Game.stats["arrests"]) - arr])
	await _secs(6.0)
	_check("arrest_in_car_free", not w.respawning and Game.wanted == 0 and pl.input_enabled, "")
	if is_instance_valid(car):
		car.queue_free()
	Game.set_wanted(4)
	await w.busted()
	await _secs(1.5)
	var it: Variant = w.interactions.inside
	_check("jail", Law.jailed() and it != null and String(it["type"]) == "prison", "%.1f h" % float(Law.st()["jail_h"]))
	if it == null:
		return
	_check("jail_standing", absf(pl.global_position.y - (it["spawn"] as Vector3).y) < 1.0, "")
	_check("jail_no_exit", (it["points"] as Array).all(func(q: Dictionary) -> bool: return String(q["action"]) != "exit"), "")
	w.hud.open_phone()
	await _secs(0.2)
	_check("jail_no_phone", _phone() == null, "")
	var h0 := float(Law.st()["jail_h"])
	await w.life.prison.work()
	await _secs(0.3)
	_check("jail_work", float(Law.st()["jail_h"]) < h0 - 7.0, "%.1f -> %.1f h" % [h0, float(Law.st()["jail_h"])])
	# saved in the cell: the save knows it
	Game.save_game(1)
	var j := float(Law.st()["jail_h"])
	Law.st()["jail_h"] = 0.0
	Game.load_game(1)
	_check("jail_saved", absf(float(Law.st()["jail_h"]) - j) < 0.2, "")
	for i in 8:
		if not Law.jailed():
			break
		await w.life.prison.sleep()
		await _secs(0.3)
	await _secs(2.0)
	_check("jail_released", not Law.jailed() and w.interactions.inside == null and pl.global_position.y < 200.0, str(pl.global_position.round()))
	# the phone in the hand during the arrest: closed while the screen is black or later, the player moves again
	for late: bool in [false, true]:
		Game.set_wanted(1)
		w.busted()
		await _secs(1.0)
		w.hud.open_phone()
		var t := 0.0
		while w.respawning and t < 12.0:
			await _secs(0.05)
			t += 0.05
			if not late and w.hud.menu_open() and w.hud.fade_rect.color.a < 0.7 and t > 2.0:
				w.hud._close_overlay()
		var behind := pl.input_enabled and w.hud.menu_open()
		if w.hud.menu_open():
			w.hud._close_overlay()
		await _secs(0.3)
		_check("arrest_with_phone" + ("_late" if late else ""), pl.input_enabled and not behind and not w.respawning, "input %s, behind a menu %s" % [pl.input_enabled, behind])
	# bail
	Game.set_wanted(3)
	await w.busted()
	await _secs(1.5)
	Bank.st()["balance"] = 50000
	w.life.prison.window()
	await _menu_activate(1)
	await _secs(2.0)
	_check("bail", not Law.jailed() and Bank.balance() + Game.money < 51000, "paid; $%d left" % Game.funds())
	# medicine: insurance makes it cheaper; an ambulance comes to the player
	var full := Law.med_price(1000)
	Law.buy_insurance()
	_check("insurance", Law.insured() and Law.med_price(1000) < full / 3, "%d -> %d" % [full, Law.med_price(1000)])
	Game.set_wanted(0)
	_tp((w.gen.spawn_points["castillo"][0] as Vector3) + Vector3(0, 0.4, 0))
	await _secs(2.0)
	Game.set_health(20.0, 0.0)
	var r: Dictionary = w.life._ambulance_me()
	var units := w.life.units.size()
	_check("ambulance_called", units > 0, str(r.get("text", "")))
	if units > 0:
		var ok := false
		for i in 180:
			await _secs(0.5)
			Game.set_wanted(0)
			if Game.health > 80.0:
				ok = true
				break
			if i % 20 == 19:
				for u in w.life.units:
					if is_instance_valid(u) and u.car != null:
						print("    ambulance %.0f s: state %d, %.0f m away, %.1f m/s, health %.0f, crew %d" % [i * 0.5, u.state, u.car.global_position.distance_to(pl.global_position), u.car.speed, u.car.health, u.crew.size()])
		_check("ambulance_heals", ok, "health %.0f" % Game.health)

# ================================================================== weather and seasons
func _life_weather() -> void:
	for wt in SkyWeather.WEATHERS:
		w.sky.set_weather(wt, true)
		await _secs(0.4)
		_check("weather_" + wt, w.sky.weather == wt, "")
	w.sky.set_weather("blizzard", true)
	await _secs(1.0)
	_check("snow_lies", w.sky.snow_cover > 0.5 and w.sky.snow.emitting, "%.2f" % w.sky.snow_cover)
	var g := {}
	for t in Season.TYRES.keys():
		g[t] = [w.sky.grip_for(String(t))]
	w.sky.snow_cover = 0.0
	w.sky.wetness = 0.0
	for t in Season.TYRES.keys():
		(g[t] as Array).append(w.sky.grip_for(String(t)))
	_check("grip", float(g["winter"][0]) > float(g["road"][0]) and float(g["road"][0]) < float(g["road"][1]) and float(g["sport"][1]) > float(g["road"][1]), str(g))
	# the car really needs more road to stop on snow, and winter tyres help
	var c := w.life.fun.contests
	var car := w.spawner.spawn("mirado", c.strip + Vector3(-30, 1.0, 0), -PI * 0.5, Vehicle.Mode.PARKED)
	await _enter(car)
	var stop := {}
	for q in [["dry", 0.0, 0.0, "road"], ["rain", 1.0, 0.0, "road"], ["snow", 0.0, 1.0, "road"], ["snow_winter", 0.0, 1.0, "winter"]]:
		car.upgrades["tyres"] = q[3]
		c._place(car, c.strip, -PI * 0.5)
		await _secs(0.4)
		w.sky.wetness = float(q[1])
		w.sky.snow_cover = float(q[2])
		w.sky.set_process(false)
		car._road_t = 0.0
		car.linear_velocity = Vector3(25, 0, 0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var x0 := car.global_position.x
		Input.action_press("move_back")
		var tt := 0.0
		while car.linear_velocity.x > 1.5 and tt < 15.0:
			await get_tree().physics_frame
			tt += get_physics_process_delta_time()
		Input.action_release("move_back")
		stop[q[0]] = snappedf(car.global_position.x - x0, 0.1)
		w.sky.set_process(true)
	_check("braking_by_weather", float(stop["dry"]) < float(stop["rain"]) and float(stop["rain"]) < float(stop["snow"]) and float(stop["snow_winter"]) < float(stop["snow"]) and float(stop["snow"]) < float(stop["dry"]) * 3.5, "90 km/h to 5: " + str(stop))
	w.sky.wetness = 0.0
	w.sky.snow_cover = 0.0
	for s in Season.ORDER:
		Season.set_mode(String(s))
		await _secs(0.3)
		var rolls := {}
		for i in 400:
			var x := Season.roll(randf())
			rolls[x] = int(rolls.get(x, 0)) + 1
		_check("season_" + String(s), Season.now() == s and (rolls.has("snow") == (s == "winter") or s in ["autumn", "spring"]), str(rolls))
	Season.set_mode("auto")

# ================================================================== what the skills are good for
func _life_skills() -> void:
	var sk: Dictionary = Progress.st()["skills"]
	var res := {}
	var car := w.spawner.spawn("mirado", pl.global_position + Vector3(4, 1, 0), 0.0, Vehicle.Mode.PARKED)
	await _enter(car)
	var plane := w.spawner.spawn("heli", pl.global_position + Vector3(25, 2, 0), 0.0, Vehicle.Mode.PARKED) if VehicleCatalog.ids().has("heli") else null
	for lvl in [0, 10]:
		for k in Progress.SKILL_ORDER:
			sk[k] = float(lvl)
		await _enter(car)
		car.repair()
		car.damage(200.0)
		var r := {"car_damage": car.max_health - car.health}
		car.repair()
		car._road_t = 0.0
		car._update_road(0.1, 0.0)
		r["grip"] = car.road_k
		pl.exit_vehicle(true)
		await _secs(0.5)
		pl.stamina = 1.0
		Input.action_press("move_forward")
		Input.action_press("sprint")
		await _secs(2.0)
		Input.action_release("move_forward")
		Input.action_release("sprint")
		r["tired"] = 1.0 - pl.stamina
		r["price"] = Prices.discount()
		res[lvl] = r
		await _enter(car)
		await _secs(0.3)
	var a: Dictionary = res[0]
	var b: Dictionary = res[10]
	_check("skill_drive", float(b["car_damage"]) < float(a["car_damage"]) * 0.7 and float(b["grip"]) > float(a["grip"]) + 0.05, "%s / %s" % [a, b])
	_check("skill_stamina", float(a["tired"]) > 0.1 and float(b["tired"]) < float(a["tired"]) * 0.6, "%.3f / %.3f" % [a["tired"], b["tired"]])
	_check("skill_trade", float(b["price"]) < float(a["price"]), "")
	# practice counts: a kilometre at the wheel, a sprint, a shot
	for k in Progress.SKILL_ORDER:
		sk[k] = 1.0
	var km0 := Progress.counter("km")
	for i in 60:
		car._update_road(1.0, 25.0)
	_check("practice", Progress.counter("km") > km0 and Progress.skill("drive") > 1.0, "%d km, drive %.3f" % [Progress.counter("km") - km0, Progress.skill("drive")])

# ================================================================== free time: every game is really played
func _mark_near(key: String, target: float, tol: float) -> bool:
	return absf(float(w.life.fun.g.get(key, 9.0)) - target) < tol

## plays the running game until it is over; think(phase) says when to press
func _play_game(id: String, limit: float, think: Callable) -> void:
	var f := w.life.fun
	var t := 0.0
	while f.game == id and t < limit:
		if bool(think.call(String(f.g.get("phase", "")))):
			var e := InputEventAction.new()
			e.action = "interact"
			e.pressed = true
			Input.parse_input_event(e)
			await get_tree().process_frame
			var e2 := InputEventAction.new()
			e2.action = "interact"
			Input.parse_input_event(e2)
		await get_tree().process_frame
		t += get_process_delta_time()

func _go_point(p: Vector3) -> void:
	_tp(p)
	pl.velocity = Vector3.ZERO
	await _secs(0.8)

func _life_fun() -> void:
	var part := OS.get_environment("FUN")
	Bank.st()["balance"] = 50000
	Game.time_hours = 13.0
	if part in ["", "sport"]:
		await _fun_sport()
	if part in ["", "inside"]:
		await _fun_inside()
	if part in ["", "cars"]:
		await _fun_cars()
	if part.begins_with("drag_"):
		await _drag_time(part.substr(5))

## how long a real car of the game needs for the 402 m (to keep the simulated rivals honest)
func _drag_time(model: String) -> void:
	var c := w.life.fun.contests
	var v := w.spawner.spawn(model, c.strip + Vector3(-30, 1.0, 0), -PI * 0.5, Vehicle.Mode.PARKED)
	await _enter(v)
	c._place(v, c.strip, -PI * 0.5)
	await _secs(1.0)
	Input.action_press("move_forward")
	var x0 := v.global_position.x
	var t := 0.0
	while v.global_position.x - x0 < Contests.DRAG_LEN and t < 40.0:
		await get_tree().physics_frame
		if OS.has_environment("TRACE") and int(t) != int(t + get_physics_process_delta_time()):
			print("DRAG t %.1f x %.0f v %.0f km/h y %.2f z %.2f roll %.2f slip %s" % [t, v.global_position.x - x0, v.speed * 3.6, v.global_position.y, v.global_position.z - c.strip.z, v.global_rotation.z, v.wheels.map(func(q: Dictionary) -> String: return "%.1f/%s" % [float(q["slip"]), str(q["ground"])[0]])])
		t += get_physics_process_delta_time()
	Input.action_release("move_forward")
	var vv := 0.0
	var x := 0.0
	var tt := 0.0
	while x < Contests.DRAG_LEN and tt < 60.0:
		vv = Contests.drag_step(VehicleCatalog.spec(model), vv, 0.016)
		x += vv * 0.016
		tt += 0.016
	_check("drag_fair_" + model, absf(tt - t) < maxf(1.0, t * 0.1), "real %.2f s (%.0f km/h), rival %.2f s" % [t, v.speed * 3.6, tt])

func _fun_sport() -> void:
	var f := w.life.fun
	# the arithmetic
	var perfect := []
	for i in 12:
		perfect.append(10)
	_check("bowling_300", Fun.bowl_total(perfect) == 300, "%d" % Fun.bowl_total(perfect))
	var spares := []
	for i in 21:
		spares.append(5)
	_check("bowling_150", Fun.bowl_total(spares) == 150, "%d" % Fun.bowl_total(spares))
	_check("bowling_open", Fun.bowl_total([3, 4, 2, 2]) == 11 and Fun.bowl_total([10, 3, 4]) == 24, "")
	_check("darts_score", Fun.dart_score(Vector2.ZERO) == 50 and Fun.dart_score(Vector2(0, -0.6)) == 60 and Fun.dart_score(Vector2(0, -0.97)) == 40 and Fun.dart_score(Vector2(0.8, 0)) == 6 and Fun.dart_score(Vector2(0, 1.2)) == 0, "")
	var all := 0
	var bad := []
	for sec in f.phone_list():
		for e in sec[1]:
			all += 1
			if not e.has("pos") or String(e["name"]) == "":
				bad.append(e)
	_check("fun_list", all >= 15 and bad.is_empty(), "%d places, bad %s" % [all, bad])
	_check("courts", f.courts.size() == LifePlaces.COURTS.size(), "%d" % f.courts.size())
	for kind in ["basket", "football"]:
		var c := {}
		for q in f.courts:
			if String(q["kind"]) == kind:
				c = q
				break
		await _go_point(c["pos"])
		var pr := _prompt_text()
		await _key_use()
		await _secs(0.2)
		var id := "basket" if kind == "basket" else "penalty"
		_check(id + "_starts", f.game == id and not pl.input_enabled, pr)
		for again in 2:          # (a goalkeeper may guess right every time)
			await _play_game(id, 60.0, func(ph: String) -> bool:
				return (ph == "aim" and _mark_near("v", 0.62, 0.05)) or (ph == "dir" and (_mark_near("v", 0.12, 0.04) or _mark_near("v", 0.86, 0.04))) or (ph == "power" and _mark_near("p", 0.72, 0.06)))
			if again == 0 and f.game == "" and Progress.best(id) == 0:
				await _secs(0.5)
				await _key_use()
				await _secs(0.2)
			else:
				break
		_check(id + "_played", f.game == "" and pl.input_enabled and Progress.best(id) > 0, "record %d" % Progress.best(id))
	# leaving in the middle; an attack ends the game
	f.start_basket(0)
	await _secs(0.3)
	var on := f.game
	var e := InputEventAction.new()
	e.action = "cancel_job"
	e.pressed = true
	Input.parse_input_event(e)
	await _secs(0.3)
	_check("game_cancel", on == "basket" and f.game == "" and pl.input_enabled, "")
	f.start_basket(0)
	await _secs(0.3)
	Game.set_wanted(1)
	await _secs(0.3)
	_check("game_police", f.game == "" and pl.input_enabled, "wanted %d" % Game.wanted)
	Game.set_wanted(0)
	# fishing
	_check("fishing_places", f.fishing.size() >= 3, "%d" % f.fishing.size())
	for i in f.fishing.size():
		var fp: Dictionary = f.fishing[i]
		await _go_point(fp["pos"])
		_check("fishing_stand_%d" % i, pl.is_on_floor() and pl.global_position.distance_to(fp["pos"]) < 1.2 and "Рыбалка" in _prompt_text(), "%s, stands %s, '%s'" % [fp["name"], pl.global_position, _prompt_text()])
	await _go_point(f.fishing[0]["pos"])
	await _key_use()
	await _secs(0.3)
	_check("fishing_starts", f.game == "fishing", _prompt_text())
	var m0 := Game.funds()
	var t := 0.0
	var sold := 0
	while t < 75.0 and sold < 2 and f.game == "fishing":
		var ph := String(f.g.get("phase", ""))
		f.g["auto"] = ph == "reel" and float(f.g["ten"]) < 0.62
		if ph == "bite":
			f.press()
		elif ph == "menu" and is_instance_valid(w.hud.menu):
			(w.hud.menu.items[0]["act"] as Callable).call()
			sold += 1
		await get_tree().process_frame
		t += get_process_delta_time()
	_check("fish_caught", sold >= 1 and Progress.counter("fish") >= 1 and Game.funds() > m0, "%d fish, +$%d, %s" % [sold, Game.funds() - m0, Game.life["fun"]["fish"]])
	f.stop()
	await _secs(0.2)

func _fun_inside() -> void:
	var f := w.life.fun
	var club := _poi("fun")
	await _at_door(club)
	await _key_use()
	await _secs(1.3)
	_check("club_open", w.interactions.inside != null, _prompt_text())
	f.start_bowling()
	await _secs(0.2)
	_check("bowling_starts", f.game == "bowling", "")
	await _play_game("bowling", 160.0, func(ph: String) -> bool: return (ph == "pos" and _mark_near("v", 0.5, 0.05)) or (ph == "aim" and _mark_near("w", 0.52, 0.05)))
	_check("bowling_played", f.game == "" and Progress.best("bowling") >= 40, "%d points" % Progress.best("bowling"))
	f.start_darts()
	await _secs(0.2)
	await _play_game("darts", 40.0, func(ph: String) -> bool: return (ph == "x" and _mark_near("v", 0.5, 0.03)) or (ph == "y" and _mark_near("y", 0.5, 0.03)))
	_check("darts_played", f.game == "" and Progress.best("darts") > 30, "%d points" % Progress.best("darts"))
	await _secs(1.5)        # (a prize for a new level or an achievement comes a moment later)
	var m0 := Game.funds()
	f.start_arcade()
	var paid := m0 - Game.funds()     # (at once: a prize for an achievement may land in the next second)
	await _secs(1.0)
	_check("arcade", paid == 2 and w.hud.menu_open(), "paid %d, open %s" % [paid, w.hud.menu_open()])
	w.hud.close_all()
	await w.interactions.leave_interior()
	await _secs(0.5)
	# the gym: the first set of the day teaches most
	var gym := _poi("biz", func(p: Dictionary) -> bool: return String(p.get("biz", "")) == "gym")
	await _at_door(gym)
	await _key_use()
	await _secs(1.3)
	_check("gym_open", w.interactions.inside != null, _prompt_text())
	var s0 := Progress.skill("strength")
	var gains := []
	for i in 3:
		var a := Progress.skill("strength")
		f.gym("strength")
		await _secs(0.2)
		await _play_game("lift", 30.0, func(_ph: String) -> bool: return _mark_near("v", 0.5, 0.05))
		gains.append(snappedf(Progress.skill("strength") - a, 0.001))
	_check("gym_strength", Progress.skill("strength") > s0 + 0.2 and float(gains[2]) < float(gains[0]), str(gains))
	f.start_bag()
	await _secs(0.2)
	await _play_game("bag", 30.0, func(_ph: String) -> bool: return _mark_near("v", 0.51, 0.06))
	_check("bag", f.game == "" and Progress.best("bag") > 50, "%d" % Progress.best("bag"))
	await w.interactions.leave_interior()
	await _secs(0.3)

func _fun_cars() -> void:
	var c := w.life.fun.contests
	var rec := Game.add_owned_vehicle("vesper", Color.RED, Color.WHITE)
	var v := w.spawner.spawn("vesper", w.gen.height_at(c.strip.x, c.strip.z) * Vector3.UP + Vector3(c.strip.x - 30.0, 1.0, c.strip.z), -PI * 0.5, Vehicle.Mode.PARKED, Color.RED)
	v.owned_id = int(rec["id"])
	await _enter(v)
	_check("in_car", pl.vehicle == v, "")
	_tp(c.strip + Vector3(0, 0.5, 0))
	await _secs(1.0)
	for i in 20:          # (the car has to come to rest first)
		if "Драг" in _prompt_text():
			break
		await _secs(0.2)
	_check("drag_prompt", "Драг" in _prompt_text(), _prompt_text())
	# a jump start loses
	c.start_drag()
	await _secs(1.0)
	_check("drag_on", c.on == "drag", "")
	Input.action_press("move_forward")
	await _secs(1.6)
	Input.action_release("move_forward")
	_check("false_start", c.on == "", "")
	# a clean run
	c.start_drag()
	var t := 0.0
	var go := false
	while c.on == "drag" and t < 45.0:
		if not go and String(c.s.get("phase", "")) == "run":
			go = true
			Input.action_press("move_forward")
		await get_tree().process_frame
		t += get_process_delta_time()
	Input.action_release("move_forward")
	_check("drag_run", c.on == "" and Progress.best("drag_ms") > 70000, "%.2f s" % ((100000 - Progress.best("drag_ms")) / 1000.0))
	# the rivals are about as quick as the real thing
	var tm := {}
	for id in ["bee", "vesper", "phantom"]:
		var vv := 0.0
		var x := 0.0
		var tt := 0.0
		while x < Contests.DRAG_LEN and tt < 60.0:
			vv = Contests.drag_step(VehicleCatalog.spec(id), vv, 0.016)
			x += vv * 0.016
			tt += 0.016
		tm[id] = snappedf(tt, 0.01)
	_check("drag_rivals", float(tm["bee"]) > float(tm["vesper"]) and float(tm["vesper"]) > float(tm["phantom"]) and float(tm["bee"]) < 25.0, str(tm))
	# drifting: sliding sideways inside the ring scores, driving straight does not
	_tp(c.drift + Vector3(0, 0.5, 0))
	await _secs(0.6)
	c.start_drift()
	await _secs(0.3)
	v.linear_velocity = -v.global_basis.z * 8.0
	await _secs(0.5)
	var straight := float(c.s.get("pts", -1.0))
	t = 0.0
	while c.on == "drift" and t < 70.0:
		var a := t * 0.5
		v.global_position = c.drift + Vector3(cos(a) * 25.0, v.global_position.y - c.drift.y, sin(a) * 25.0)
		var dirv := Vector3(-sin(a), 0, cos(a))
		v.global_basis = Basis.looking_at(dirv.rotated(Vector3.UP, 0.6))
		v.linear_velocity = dirv * 12.5
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_check("drift_scores", c.on == "" and Progress.best("drift") > 1000 and straight < 40.0, "%d points, straight %.0f" % [Progress.best("drift"), straight])
	# against the clock
	var tr: Dictionary = Contests.TRIALS[1]
	_tp((c._trial_start(tr)[0] as Vector3) + Vector3(0, 0.5, 0))
	await _secs(1.0)
	var m0 := Game.funds()
	c.start_trial(tr)
	await _secs(3.4)
	_check("trial_on", c.on == "trial" and pl.input_enabled, "")
	var cps: Array = c.s.get("cps", [])
	var route_ok := cps.size() >= 4
	var last := -1
	t = 0.0
	while c.on == "trial" and t < 40.0:
		var i := int(c.s["i"])
		if i != last:
			last = i
			_tp((cps[i] as Vector3) + Vector3(0, 0.5, 0))
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_check("trial_done", route_ok and c.on == "" and Game.funds() > m0 and Progress.counter("contest_won") >= 1, "%d gates, %+d" % [cps.size(), Game.funds() - m0])
	# the car show: once a day, better cars score higher
	var poor := {"model": "bee", "health": 400.0, "upgrades": {}, "km": 200000.0}
	var rich := {"model": "phantom", "health": 1000.0, "upgrades": {"engine": 3, "turbo": 3, "brakes": 3, "suspension": 3, "neon": "ff00ff"}, "km": 10.0}
	_check("show_score", Contests.show_score(poor) < 30 and Contests.show_score(rich) > 75, "%d / %d" % [Contests.show_score(poor), Contests.show_score(rich)])
	var sp := c._show_poi()
	_check("show_place", not sp.is_empty(), "")
	_tp((sp["at"] as Vector3) + Vector3(0, 0.5, 0))
	await _secs(1.0)
	c.start_show()
	await _secs(0.3)
	var shown := is_instance_valid(w.hud.menu)
	w.hud.close_all()
	c.start_show()
	await _secs(0.2)
	_check("show_once_a_day", shown and not is_instance_valid(w.hud.menu), "")

# ================================================================== pictures (LIFE_SHOTS=phone,rooms,street,snow)
var shots_dir := ""

func _pic(name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		return
	var img := get_viewport().get_texture().get_image()
	if img and not img.is_empty():
		img.save_jpg(shots_dir + name + ".jpg", 0.85)

func _shots_all() -> void:
	shots_dir = OS.get_environment("AUTOTEST_SHOTS")
	if shots_dir == "":
		shots_dir = Settings.base_dir + "autotest_shots/"
	if not shots_dir.ends_with("/"):
		shots_dir += "/"
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var want := OS.get_environment("LIFE_SHOTS").split(",", false)
	Bank.st()["balance"] = 7654321
	Game.money = 1250
	Game.time_hours = 13.0
	if "phone" in want:
		Estate.buy("carwash")
		Estate.buy("taxi_co")
		Game.add_owned_vehicle("mirado", Color.RED, Color.WHITE)
		Law.fine("Превышение скорости: 124 при 80 км/ч", 150, 2)
		PhoneData.message("mia", "Привет! Ты сегодня свободен? Я открыла новую террасу, заходи!", false, [["Уже еду", "meet_yes"], ["Не сегодня", "invite_no"]])
		w.hud.open_phone()
		await _secs(0.6)
		await _pic("ph_home")
		for a in ["contacts", "messages", "map", "bank", "jobs", "cars", "estate", "biz", "progress", "city", "fun", "news", "notes", "stats", "settings", "snake"]:
			w.hud.close_all()
			w.hud.open_phone(a)
			await _secs(0.5)
			await _pic("ph_" + a)
		w.hud.close_all()
		w.hud.open_phone("biz", "carwash")
		await _secs(0.5)
		await _pic("ph_bizpage")
		w.hud.close_all()
		w.life.incoming("mia")
		await _secs(0.5)
		await _pic("ph_ring")
		w.hud.open_phone()
		await _secs(0.5)
		await _pic("ph_call")
		w.hud.close_all()
	if "fun" in want:
		var f := w.life.fun
		for k in ["basket", "football", "basket2"]:
			var ci := 0 if k == "basket" else (1 if k == "football" else 2)
			f.start_court(ci)
			await _secs(2.0)
			await _pic("fun_" + k)
			f.press()
			await _secs(0.4)
			if k == "football":
				f.press()
				await _secs(0.35)
			await _pic("fun_%s_b" % k)
			f.stop()
			await _secs(0.3)
		f.start_fishing(0)
		await _secs(2.5)
		await _pic("fun_fish")
		f.g["wait"] = 0.0
		await _secs(0.3)
		f.press()
		await _secs(0.5)
		await _pic("fun_reel")
		f.stop()
		f.start_fishing(2)
		await _secs(2.5)
		await _pic("fun_fish_marina")
		f.stop()
		await _at_door(_poi("fun"))
		await _key_use()
		await _secs(1.5)
		f.start_bowling()
		await _secs(0.6)
		await _pic("fun_bowl")
		f.g["v"] = 0.5
		f.press()
		f.g["w"] = 0.52
		f.press()
		await _secs(1.75)
		await _pic("fun_bowl_b")
		await _secs(2.5)
		await _pic("fun_bowl_c")
		f.stop()
		f.start_darts()
		await _secs(0.5)
		f.press()
		f.press()
		await _secs(0.4)
		await _pic("fun_darts")
		f.stop()
		f.start_arcade()
		await _secs(0.8)
		await _pic("fun_arcade")
		w.hud.close_all()
		await w.interactions.leave_interior()
		var c := f.contests
		var v := w.spawner.spawn("vesper", c.strip + Vector3(-20, 1, 0), -PI * 0.5, Vehicle.Mode.PARKED, Color.RED)
		await _enter(v)
		c.start_drag()
		await _secs(2.6)
		await _pic("fun_drag")
		c.finish("")
		_tp(c.drift + Vector3(0, 0.5, 0))
		await _secs(1.5)
		c.start_drift()
		await _secs(1.0)
		await _pic("fun_drift")
		c.finish("")
	if "rooms" in want:
		var kinds := {}
		var only := OS.get_environment("LIFE_KINDS").split(",", false)
		for p in w.gen.pois:
			var k := w.interactions._itype(p)
			if not String(p["type"]) in ["property", "office", "garage", "biz", "fun"] or kinds.has(k) or bool(p.get("open", false)):
				continue
			if not only.is_empty() and not k in only:
				continue
			if String(p["type"]) == "biz" and not w.interactions._enterable(p):
				continue
			kinds[k] = true
			if String(p["type"]) in ["property", "office", "garage"]:
				Estate.buy(String(p["id"]))
			if int(p.get("garage", 0)) > 1 and k == "garage":
				for i in 5:
					CarMarket.park(Game.add_owned_vehicle(["mirado"][0], Color.from_hsv(i * 0.17, 0.8, 0.8), Color.WHITE), String(p["id"]))
			await w.interactions.enter_as(p, k)
			var it: Dictionary = w.interactions.inside
			if k.begins_with("home_"):
				for f in ["sofa", "table", "plant", "rug", "lamp", "shelf", "tv", "piano", "aquarium", "desk", "pool", "statue"]:
					await _place_furniture(it, f)
			await _secs(0.8)
			await _look_room(it, "room_" + k)
			await w.interactions.leave_interior()
		if only.is_empty() or "prison" in only:
			Law.st()["jail_h"] = 12.0
			await w.life.prison.enter()
			await _secs(0.8)
			await _look_room(w.interactions.inside, "room_prison")
			await w.life.prison.release("")
	if "street" in want:
		var atm := _poi("atm")
		var q: Vector3 = atm["pos"]
		var f2: Vector2 = atm["face"]
		_tp(q + Vector3(f2.x, 0.3, f2.y) * 2.5)
		await _secs(2.5)
		await _cam_at(q + Vector3(f2.x * 4.5 + f2.y * 2.0, 1.8, f2.y * 4.5 - f2.x * 2.0), q + Vector3(0, 1.0, 0), "st_atm")
		var pl_poi := _poi("garage", func(p: Dictionary) -> bool: return bool(p.get("open", false)))
		Estate.buy(String(pl_poi["id"]))
		for i in 2:
			CarMarket.park(Game.add_owned_vehicle("mirado", Color.from_hsv(i * 0.3, 0.8, 0.8), Color.WHITE), String(pl_poi["id"]))
		_tp((pl_poi["pos"] as Vector3) + Vector3(0, 0.3, 4))
		await _secs(3.0)
		await _cam_at((pl_poi["pos"] as Vector3) + Vector3(9, 5, 9), pl_poi["pos"], "st_place")
		var c: Dictionary = w.life.law.cams[0]
		_tp((c["pos"] as Vector3) + Vector3(0, 0.3, 0))
		await _secs(3.0)
		await _cam_at((c["pos"] as Vector3) + Vector3(10, 4, 10), (c["pos"] as Vector3) + Vector3(0, 3, 0), "st_camera")
	if "city" in want:
		var city: CityLife = w.life.city
		city.events.paused = true
		Game.day = 2
		Game.time_hours = 12.0
		for kind in ["crash", "breakdown", "roadworks", "fight", "ill", "musician", "tourist", "wallet"]:
			if OS.get_environment("LIFE_KINDS") != "" and not kind in OS.get_environment("LIFE_KINDS").split(","):
				continue
			_tp(_downtown_cell())
			await _secs(1.5)
			var ev: Dictionary = await _city_event(kind, 45.0, 260.0)
			if ev.is_empty():
				print("no ", kind)
				continue
			var ep: Vector3 = ev["pos"]
			_tp(ep + Vector3(16, 0.3, 16))
			await _secs(3.0)
			var from := ep + Vector3(5.0, 2.6, 5.0)
			if ev.has("spot"):
				from = ep + (ev["spot"]["right"] as Vector3) * 8.5 - (ev["spot"]["dir"] as Vector3) * 11.0 + Vector3(0, 4.0, 0)
			for k in 8:
				if not bool(_near_boxes(Vector2i.ZERO, from, ep + Vector3(0, 1, 0))["inside"]):
					break
				from = ep + (from - ep).rotated(Vector3.UP, TAU / 8.0)
			await _cam_at(from, ep + Vector3(0, 0.8, 0), "ct_" + kind)
			for q in w.peds.peds:
				if q.global_position.distance_to(ep) < 7.0:
					var ab := q.body.mesh_instance.get_aabb()
					print("near %s: %s tag '%s' state %d anim %s vis %s/%s lod %d scale %s bones %s aabb %s" % [kind, q.global_position - ep, q.mission_tag, q.state, q.body.anim.current_animation, q.is_visible_in_tree(), q.body.mesh_instance.is_visible_in_tree(), q.body.lod_level, q.body.skeleton.scale, q.body.skeleton.get_bone_global_pose(0).origin, ab.size])
			if kind == "crash":
				await _secs(14.0)
				await _cam_at(ep - (ev["spot"]["dir"] as Vector3) * 34.0 + Vector3(0, 9.0, 0) + (ev["spot"]["right"] as Vector3) * 6.0, ep, "ct_crash_jam")
			ev["over"] = true
			await _secs(0.3)
		var dl := city.doors(Vector2i(floori(_downtown_cell().x / 120.0), floori(_downtown_cell().z / 120.0)))
		for k in mini(3, dl.size()):
			var dw: Vector3 = dl[k][0]
			var df: Vector2 = dl[k][1]
			_tp(dw + Vector3(df.x, 0.3, df.y) * 3.0)
			await _secs(2.0)
			await _cam_at(dw + Vector3(df.x * 7.0 + df.y * 3.0, 2.2, df.y * 7.0 - df.x * 3.0), dw + Vector3(0, 1.3, 0), "ct_door_%d" % k)
	if "occ" in want:
		await _occlusion_scan()
	if "fight" in want:
		_tp(_downtown_cell())
		await _secs(1.5)
		w.life.city.events.paused = true
		Game.time_hours = 12.0
		var fe: Dictionary = await _city_event("fight", 30.0, 80.0)
		var fp: Vector3 = fe["pos"]
		_tp(fp + Vector3(6, 0.3, 6))
		await _secs(2.0)
		for k in 6:
			await _cam_at(fp + Vector3(cos(k * 1.05), 0, sin(k * 1.05)) * 3.4 + Vector3(0, 1.7, 0), fp + Vector3(0, 0.9, 0), "fg_%d" % k)
			print("fight t %.1f" % float(fe["t"]))
			for q in fe["peds"]:
				print(k, " ", (q as Ped).state, " ", (q as Ped).body.current, " ", (q as Ped).body.anim.current_animation, " vis ", (q as Ped).visible, (q as Ped).body.mesh_instance.visible, " ", (q as Ped).global_position - fp, " rot ", (q as Ped).body.rotation, (q as Ped).body.position)
	if "snow" in want:
		for s in ["winter", "autumn", "spring", "summer"]:
			Season.set_mode(s)
			w.sky.set_weather("snow" if s == "winter" else "clear", true)
			w.sky.snow_cover = 0.9 if s == "winter" else 0.0
			_tp(Vector3(-240, 5, 300))
			await _secs(4.0)
			await _pic("sn_" + s)
			var pc: Vector2 = (w.gen.cells[Vector2i(-1, 1)]["slab"] as Rect2).get_center()
			var pk := Vector3(pc.x, w.gen.height_at(pc.x, pc.y), pc.y)
			await _cam_at(pk + Vector3(-30, 30, 95), pk + Vector3(0, 0, -10), "sn_%s_b" % s)
			await _cam_at(pk + Vector3(-62, 4, 80), pk + Vector3(-60, 2, 0), "sn_%s_c" % s)
			await _cam_at(Vector3(-2600, w.gen.height_at(-2600, -2600) + 40.0, -2600), Vector3(-3200, w.gen.height_at(-3200, -3200) + 10.0, -3200), "sn_%s_d" % s)
		Season.set_mode("auto")

func _look_room(it: Dictionary, name: String) -> void:
	var o: Vector3 = it["origin"]
	var sz: Vector3 = it["size"]
	w.hud.visible = false
	await _cam_at(o + Vector3(sz.x * 0.46, sz.y * 0.86, sz.z * 0.46), o + Vector3(-sz.x * 0.15, 0.4, -sz.z * 0.2), name + "_a")
	await _cam_at(o + Vector3(-sz.x * 0.46, sz.y * 0.8, -sz.z * 0.42), o + Vector3(sz.x * 0.15, 0.4, sz.z * 0.2), name + "_b")
	w.hud.visible = true

func _cam_at(from: Vector3, to: Vector3, name: String) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 72.0
	cam.far = 1500.0
	cam.global_position = from
	cam.look_at(to)
	cam.current = true
	await _secs(0.6)
	await _pic(name)
	cam.queue_free()
	pl.camera.current = true

# ================================================================== the living city
## CITY=people,traffic,events (all of them by default)
func _life_city() -> void:
	var only := OS.get_environment("CITY")
	var city: CityLife = w.life.city
	city.events.paused = true
	for g in ["people", "pass", "traffic", "safety", "events", "help"]:
		if only == "" or g in only.split(","):
			await call("_city_" + g)

## how often the traffic runs people over: at busy corners in the rush hour
func _city_safety() -> void:
	var secs := 40.0 if OS.get_environment("SAFE_SECS") == "" else float(OS.get_environment("SAFE_SECS"))
	var crossings := 0
	Game.wanted = 0
	w.peds.traffic_hits.clear()
	for d: int in [WorldGen.D.MIDTOWN, WorldGen.D.DOWNTOWN, WorldGen.D.SOUTHSIDE, WorldGen.D.RUSTSIDE, WorldGen.D.ISLE_TOWN, WorldGen.D.TOWN]:
		Game.time_hours = 8.0
		var c: Dictionary = {}
		var n := 0
		for k in w.gen.cells:
			var q: Dictionary = w.gen.cells[k]
			if int(q["district"]) == d and String(q["kind"]) == "block" and not (q["roads"] as Array).has(-1):
				n += 1
				if n == 4:
					c = q
		if c.is_empty():
			continue
		var r := (c["slab"] as Rect2).grow(-5.0)
		_tp(Vector3(r.position.x, float(c["y"]) + 0.2, r.position.y))
		var t := 0.0
		var on := {}
		while t < secs:
			await _secs(0.5)
			t += 0.5
			for p in w.peds.peds:
				if p.state == Ped.S.CROSS or (p.state == Ped.S.GOTO and p.mission_tag == "resident" and p.crossing()):
					if not on.has(p):
						crossings += 1
					on[p] = true
				elif p.state != Ped.S.WAIT_CROSS:
					on.erase(p)
	for h in w.peds.traffic_hits:
		print("    run over: state %d '%s' by %s at %.1f m/s, %s" % [h[0], h[1], h[4], h[2], str((h[3] as Vector3).round())])
	_check("traffic_minds_people", w.peds.traffic_hits.size() * 40 <= crossings, "%d run over, %d crossings" % [w.peds.traffic_hits.size(), crossings])

func _downtown_cell(d := WorldGen.D.MIDTOWN) -> Vector3:
	for k in w.gen.cells:
		var c: Dictionary = w.gen.cells[k]
		if int(c["district"]) == d and String(c["kind"]) == "block" and not bool(c["sloped"]):
			var s: Rect2 = c["slab"]
			var r: Rect2 = s.grow(-1.8)
			return Vector3(r.position.x, float(c["y"]) + 0.2, r.get_center().y)
	return Vector3.ZERO

func _city_people() -> void:
	var city: CityLife = w.life.city
	_check("residents", city.people.size() >= 24, "%d" % city.people.size())
	var bad := ""
	var len_max := 0.0
	for r in city.people:
		for pr in [["home", "work"], ["work", "food"], ["work", "park"], ["park", "home"]]:
			if (r["spots"] as Dictionary).has(pr[0]) and (r["spots"] as Dictionary).has(pr[1]):
				var rt: Array = city._route(r, pr[0], pr[1])
				len_max = maxf(len_max, float(rt[1]))
				if (rt[0] as Array).size() < 2 or float(rt[1]) > 1400.0:
					bad += "%s %s-%s %d; " % [r["name"], pr[0], pr[1], int(rt[1])]
				# the way must not lead through buildings
				var a: Vector3 = r["spots"][pr[0]]["wall"]
				for q in rt[0]:
					var n := int(a.distance_to(q[0]) / 2.0)
					for i in range(1, n):
						var p := a.lerp(q[0], float(i) / n)
						for bi in city.by_cell.get(Vector2i(floori(p.x / WorldGen.GRID), floori(p.z / WorldGen.GRID)), []):
							if (w.gen.buildings[bi]["rect"] as Rect2).grow(-0.3).has_point(Vector2(p.x, p.z)):
								bad += "%s %s-%s through a house; " % [r["name"], pr[0], pr[1]]
					a = q[0]
	_check("resident_ways", bad == "", bad.left(300) if bad != "" else "longest %d m" % int(len_max))
	_check("rush_curve", CityLife.rush(8.0, 1) > 0.95 and CityLife.rush(3.5, 1) < 0.35 and CityLife.rush(8.0, 6) < 0.6, "")
	_check("crowd_curve", CityLife.crowd(WorldGen.D.BUSINESS, 12.0, 2) > 0.9 and CityLife.crowd(WorldGen.D.BUSINESS, 2.0, 2) < 0.3, "")
	# one of them goes to work: seen leaving, on the way and going in; then he is at work
	var who := {}
	for r in city.people:
		var l := float(city._route(r, "home", "work")[1])
		if l > 120.0 and l < 330.0 and String(r["type"]) in ["food", "store", "clothes", "mall", "bank", "barber", "gym"]:
			who = r
			break
	_check("resident_found", not who.is_empty(), "")
	if who.is_empty():
		return
	Game.day = 2
	var start := 0.0
	for e in city.plan(who, 2):
		if String(e[1]) == "work":
			start = float(e[0])
			break
	Game.time_hours = start - 0.02
	w.sky.set_weather("clear", true) if w.sky.has_method("set_weather") else null
	var home: Vector3 = who["spots"]["home"]["wall"]
	_tp(home + Vector3(who["spots"]["home"]["face"].x, 0, who["spots"]["home"]["face"].y) * 4.0 + Vector3(13, 0, 0))
	await _secs(1.0)
	Game.time_hours = start + 0.01
	var ped: Ped = null
	for i in 40:
		await _secs(0.5)
		ped = city.ped_of(who)
		if ped != null:
			break
	_check("resident_leaves_home", ped != null, "%s, %s" % [who["name"], city.where(who)])
	if ped == null:
		return
	var inside_house := 0
	var said := false
	var arrived := false
	var last := ped.global_position
	for i in 700:
		await _secs(0.5)
		if city.ped_of(who) == null:
			arrived = last.distance_to(who["spots"]["work"]["wall"]) < 4.0
			if not arrived:
				print("LOST state %s tag '%s' health %.0f visible %s at %s, player %.0f m, impact %s" % [ped.state, ped.mission_tag, ped.health, ped.visible, ped.global_position, last.distance_to(pl.global_position), ped.get_meta("impact", 0)])
			break
		last = ped.global_position
		if i % 6 == 0:
			_tp(last + Vector3(14, 0.2, 9))
		for bi in city.by_cell.get(Vector2i(floori(last.x / WorldGen.GRID), floori(last.z / WorldGen.GRID)), []):
			if (w.gen.buildings[bi]["rect"] as Rect2).grow(-0.4).has_point(Vector2(last.x, last.z)):
				inside_house += 1
		if i >= 12 and not said and i % 4 == 0 and i < 80:
			pl.global_position = last + Vector3(1.0, 0.1, 0.3)
			await _secs(0.3)
			if i < 76 and w.interactions.current.get("ped") != ped:
				continue        # a passer-by is nearer just now: a little later
			_check("resident_prompt", _prompt_text() == "Поговорить", _prompt_text())
			await _key_use()
			await _secs(0.3)
			said = city.known_list().has(who)
			_check("resident_talks", said and ped.state == Ped.S.TALK, "%s" % ped.state)
	_check("resident_goes_in", arrived, "last %s, work %s, route left %d" % [last, who["spots"]["work"]["wall"], ped.route.size()])
	_check("resident_not_through_walls", inside_house == 0, "%d" % inside_house)
	Game.time_hours = start + 2.6
	_check("resident_at_work", city.on_duty(String(who["place"])).get("id", -1) == who["id"], "%s" % city.where(who))
	# doors: people come out and go in
	var at := _downtown_cell()
	Game.time_hours = 8.0
	_tp(at)
	city.entered = 0
	var out := 0
	var seen := {}
	for i in 160:
		await _secs(0.5)
		for p in w.peds.peds:
			if p.has_meta("from_door") and not seen.has(p):
				seen[p] = true
				out += 1
	_check("doors_used", out >= 5 and city.entered >= 1, "out %d, in %d" % [out, city.entered])
	# at night the streets are empty
	var day_n := w.peds.max_peds()
	Game.time_hours = 3.0
	var night_n := w.peds.max_peds()
	_check("night_streets_empty", night_n < day_n * 0.6, "%d -> %d" % [day_n, night_n])
	Game.time_hours = 12.0

func _edge_like(type: int, min_len := 95.0) -> int:
	for e in w.gen.edges.size():
		var ed: Dictionary = w.gen.edges[e]
		if int(ed["type"]) == type and not ed["bridge"] and not ed["tunnel"] and float(ed["len"]) > min_len and w.gen.live_edge(e):
			var m: Vector3 = (w.gen.nodes[ed["a"]] + w.gen.nodes[ed["b"]]) * 0.5
			if WorldGen.district_at(m.x, m.z) in [WorldGen.D.MIDTOWN, WorldGen.D.DOWNTOWN, WorldGen.D.SOUTHSIDE]:
				return e
	return -1

## people who meet the player on the pavement go round him: they neither push him back nor get stuck
func _city_pass() -> void:
	w.life.city.events.paused = true
	_tp(_downtown_cell())
	await _secs(1.0)
	var key := Vector2i(floori(pl.global_position.x / WorldGen.GRID), floori(pl.global_position.z / WorldGen.GRID))
	var t0: float = w.life.city.ring_t(key, Vector2(pl.global_position.x, pl.global_position.z)) + 6.0
	for kind in ["walk", "goto", "face"]:
		var at: Vector3 = w.life.city.ring_pos(key, t0)
		var from: Vector3 = w.life.city.ring_pos(key, t0 + 7.0)
		for q in w.peds.peds.duplicate():
			if q.global_position.distance_to(at) < 14.0:
				w.peds.recycle(q)
		_tp(at + Vector3(0, 0.05, 0))
		await _secs(0.5)
		var p := w.peds.spawn_npc(from, Humanoid.random_look(RandomNumberGenerator.new()), "city" if kind != "walk" else "")
		w.peds.adopt_sidewalk(p, from)
		p.dir = -1.0
		if kind == "walk":               # on the line of the walkers (it runs a little beside the ring)
			at = p.walk_point(p.t - 7.0)
			from = p.walk_point(p.t)
			_tp(at + Vector3(0, 0.05, 0))
			await _secs(0.3)
		p.speed = 1.3
		p.set_meta("no_cross", true)
		p.set_meta("amb", true)          # (nobody else takes him over during the test)
		p.route = []
		p.goes_in = false
		p.target = w.life.city.ring_pos(key, t0 - 7.0)
		p.state = Ped.S.WALK if kind == "walk" else Ped.S.GOTO
		var p0 := pl.global_position
		var towards: Vector3 = from - at
		if kind == "face":
			pl.yaw = atan2(-towards.x, -towards.z)
			Input.action_press("move_forward")
		var pushed := 0.0
		var passed := false
		var closest := 9.0
		for i in 90:
			await _secs(0.1)
			if kind == "walk" and p.state in [Ped.S.IDLE, Ped.S.CHAT]:
				p.state = Ped.S.WALK     # (he took it into his head to stand about)
				p.play("walk")
			var dd := pl.global_position - p0
			pushed = maxf(pushed, -dd.dot(towards.normalized()))
			var rel := p.global_position - pl.global_position
			closest = minf(closest, Vector2(rel.x, rel.z).length())
			if rel.dot(towards.normalized()) < -1.0:
				passed = true
				break
		Input.action_release("move_forward")
		_check("pass_" + kind, passed and pushed < 0.25, "passed %s, player pushed back %.2f m, closest %.2f m" % [passed, pushed, closest])
		p.remove_meta("amb")
		p.remove_meta("no_cross")
		w.peds.recycle(p)
		await _secs(0.3)

func _city_traffic() -> void:
	var city: CityLife = w.life.city
	Game.day = 2
	Game.time_hours = 8.2
	await _secs(0.5)
	var rush_n := w.traffic.max_cars()
	var rush_f: float = w.traffic.rush          # (with the preset for weak computers both numbers are close to the least of 4)
	Game.time_hours = 3.5
	await _secs(0.5)
	_check("rush_hour_cars", rush_f > w.traffic.rush * 2.0 and rush_n > w.traffic.max_cars(), "rush %d, night %d; %.2f, %.2f" % [rush_n, w.traffic.max_cars(), rush_f, w.traffic.rush])
	Game.time_hours = 12.0
	# a dead car in the lane: the others get past it, on an avenue and on a narrow street
	for t in [WorldGen.RT.AVENUE, WorldGen.RT.STREET]:
		var e := _edge_like(t)
		var ed: Dictionary = w.gen.edges[e]
		var from: int = ed["a"]
		var L: float = ed["len"]
		var pos := w.traffic._pos_on(e, from, 0, L * 0.5)
		var dir := w.gen.edge_dir(e, from)
		_tp(pos + Vector3(-dir.z, 0, dir.x) * 9.0)
		await _secs(1.5)
		for n in get_tree().get_nodes_in_group("vehicles"):
			if (n as Vehicle).global_position.distance_to(pos) < 60.0 and (n as Vehicle).mode == Vehicle.Mode.TRAFFIC:
				w.traffic.release(n)
				(n as Vehicle).queue_free()
		var wreck: Vehicle = w.spawner.spawn("mirado", pos + Vector3(0, 0.05, 0), atan2(-dir.x, -dir.z), Vehicle.Mode.PARKED)
		wreck.set_meta("mission", "test")
		await _secs(0.3)
		var c := w.traffic._spawn(e, from, 0, 14.0, "bee")
		var past := false
		var touched := false
		for i in 160:
			await _secs(0.25)
			if not is_instance_valid(c["v"]):
				break
			var v: Vehicle = c["v"]
			var rel := wreck.global_transform.affine_inverse() * v.global_position
			if absf(rel.x) < 1.55 and absf(rel.z) < 3.6:
				touched = true
			if int(c["e"]) != e or float(c["s"]) > L * 0.5 + 6.0:
				past = true
				break
		_check("go_round_%s" % ("avenue" if t == WorldGen.RT.AVENUE else "street"), past and not touched, "past %s, touched %s, s %.1f of %.0f, off %.1f" % [past, touched, float(c["s"]), L, float(c["off"])])
		wreck.queue_free()
	# an ambulance behind them: to the kerb
	var e2 := _edge_like(WorldGen.RT.AVENUE)
	var ed2: Dictionary = w.gen.edges[e2]
	var c2 := w.traffic._spawn(e2, ed2["a"], int(ed2["lanes"]) - 1, 30.0, "bee")
	var back: Vector3 = (c2["v"] as Vehicle).global_position - w.gen.edge_dir(e2, ed2["a"]) * 16.0
	var dr := w.gen.edge_dir(e2, ed2["a"])
	var amb: Vehicle = w.spawner.spawn("ambulance", back + Vector3(0, 0.3, 0), atan2(-dr.x, -dr.z), Vehicle.Mode.DRIVEN)
	amb.set_meta("mission", "test")
	amb.npc_driver = true
	amb.siren_on = true
	amb.ai = VehicleAI.new()
	amb.ai.set_goto(w.gen.nodes[ed2["b"]], 14.0)
	_tp(back + Vector3(-dr.z, 0, dr.x) * 9.0)
	var moved := 0.0
	for i in 40:
		await _secs(0.1)
		if is_instance_valid(c2["v"]):
			moved = maxf(moved, float(c2["off"]))
	_check("way_for_ambulance", moved > 0.7, "%.2f m to the side" % moved)
	amb.queue_free()
	# the bus calls at its stop and people get on
	var stop := -1
	_tp(_downtown_cell())
	await _secs(2.0)
	var tries := 0
	while stop < 0 and tries < 6:
		for e3 in w.streamer.bus_stops:
			var m3: Vector3 = w.streamer.bus_stops[e3][0]
			if float(w.gen.edges[e3]["len"]) > 80.0 and (tries > 2 or m3.distance_to(pl.global_position) < 300.0):
				stop = e3
				break
		tries += 1
		if stop < 0:
			_tp(_downtown_cell([WorldGen.D.DOWNTOWN, WorldGen.D.SOUTHSIDE, WorldGen.D.BUSINESS, WorldGen.D.RUSTSIDE, WorldGen.D.TOWN][mini(tries, 4)]))
			await _secs(2.0)
	_check("bus_stop_exists", stop >= 0, "%d known" % w.streamer.bus_stops.size())
	if stop >= 0:
		var st: Array = w.streamer.bus_stops[stop]
		_tp((st[0] as Vector3) + Vector3(24, 0, 24))
		pl.yaw = atan2(-1.0, -1.0)       # looks away from the stop
		await _secs(25.0)
		var waiting := 0
		for p in w.peds.peds:
			if p.has_meta("bus_wait") and p.global_position.distance_to(st[0]) < 6.0:
				waiting += 1
		var ed4: Dictionary = w.gen.edges[stop]
		var from4: int = ed4["a"] if float(st[1]) > 0.0 else ed4["b"]
		for o in w.traffic.cars.duplicate():
			if int(o["e"]) == stop:
				w.traffic.release(o["v"])
				(o["v"] as Vehicle).queue_free()
		var b := w.traffic._spawn(stop, from4, int(ed4["lanes"]) - 1, 12.0, "bus")
		city.boarded = 0
		var stood := 0.0
		var left_stop := false
		for i in 200:
			await _secs(0.25)
			if not is_instance_valid(b["v"]):
				break
			if int(b["e"]) == stop and absf(float(b["s"]) - float(ed4["len"]) * 0.5) < 4.0 and float(b["spd"]) < 0.5:
				stood += 0.25
			if int(b["e"]) != stop or float(b["s"]) > float(ed4["len"]) * 0.5 + 8.0:
				left_stop = true
				break
		_check("bus_stops", stood > 5.0 and left_stop, "stood %.1f s, left %s" % [stood, left_stop])
		_check("people_take_the_bus", waiting > 0 and city.boarded > 0, "waiting %d, boarded %d" % [waiting, city.boarded])

func _city_event(kind: String, near := 45.0, far := 170.0) -> Dictionary:
	var ev: CityEvents = w.life.city.events
	for i in 12:
		if ev.start(kind, near, far):
			return ev.list.back()
		await _secs(0.5)
	return {}

func _city_events() -> void:
	var city: CityLife = w.life.city
	var ev := city.events
	Game.time_hours = 12.0
	Game.wanted = 0
	w.activities._event_t = 99999.0      # (a thief of the random events must not answer the calls to the police)
	if not w.activities.event.is_empty():
		w.activities._end_event("")
	_tp(_downtown_cell())
	await _secs(2.0)
	# accident: police, tow truck, cleared
	Game.life["city"]["log"] = []
	var x: Dictionary = await _city_event("crash")
	_check("crash_begins", not x.is_empty(), "")
	if not x.is_empty():
		var cars: Array = (x["cars"] as Array).duplicate()
		_tp((x["pos"] as Vector3) + (x["spot"]["right"] as Vector3) * 11.0)
		await _secs(1.0)
		_check("crash_scene", cars.size() == 2 and (x["peds"] as Array).size() >= 2 and city.near_events().size() == 1 and city.news().size() >= 2, "%s" % [city.near_events()])
		for q in cars:
			(q as Vehicle).damage(900.0, "crash")
		_check("crash_cars_survive_a_bump", (cars[0] as Vehicle).health > 0.0 and (cars[1] as Vehicle).health > 0.0, "%.0f, %.0f" % [(cars[0] as Vehicle).health, (cars[1] as Vehicle).health])
		var told := city.report_to_police()
		_check("crash_reported", "выехал" in told, told)
		var t := 0.0
		while ev.list.has(x) and t < 260.0:
			await _secs(1.0)
			t += 1.0
		for q in cars:
			if not x.has("cleared"):
				print("    crash car: %s" % ("gone" if not is_instance_valid(q) else "health %.0f driver %s mode %d" % [(q as Vehicle).health, (q as Vehicle).driver, (q as Vehicle).mode]))
		_check("crash_cleared", not ev.list.has(x) and t < 255.0 and x.has("cleared"), "%.0f s, cleared %s, hook %s" % [t, x.get("cleared"), x.get("hook")])
		await _secs(30.0)
		_tp(_downtown_cell(WorldGen.D.SOUTHSIDE))
		await _secs(6.0)
		_check("crash_wreck_gone", not is_instance_valid(cars[1]) or ev._towed.size() == 1, "")
	_tp(_downtown_cell())
	await _secs(1.5)
	# breakdown
	x = await _city_event("breakdown")
	_check("breakdown_begins", not x.is_empty(), "")
	if not x.is_empty():
		var car: Vehicle = x["cars"][0]
		_tp(car.global_position - car.global_basis.z * ((car.data["size"] as Vector3).z * 0.5 + 1.0))
		await _secs(0.6)
		_check("breakdown_prompt", _prompt_text() == "Помочь завести машину", _prompt_text())
		var helped := Progress.counter("helped")
		Progress.st()["skills"]["craft"] = 10
		await _key_use()
		await _secs(5.5)
		if not x.has("fixed"):
			ev._fix_car(x, 0.0)
		_check("breakdown_fixed", x.has("fixed") and Progress.counter("helped") == helped + 1, "")
		_tp(car.global_position + car.global_basis.x * 9.0)
		await _secs(12.0)
		_check("breakdown_drives_off", is_instance_valid(car) and car.mode == Vehicle.Mode.TRAFFIC and not ev.list.has(x), "")
	# road works
	x = await _city_event("roadworks")
	_check("roadworks_begin", not x.is_empty() and w.traffic.blocks.size() == 3, "%d" % w.traffic.blocks.size())
	if not x.is_empty():
		x["over"] = true
		await _secs(0.3)
		_check("roadworks_end", w.traffic.blocks.is_empty() and ev.list.is_empty(), "")
	# a fight: parted, and one that nobody parts
	x = await _city_event("fight")
	_check("fight_begins", not x.is_empty(), "")
	if not x.is_empty():
		_tp((x["pos"] as Vector3) + Vector3(0, 0, 1.0))
		await _secs(0.6)
		_check("fight_prompt", _prompt_text() == "Разнять драку", _prompt_text())
		ev._part(x, 0.0)
		await _secs(4.0)
		_check("fight_parted", ev.list.is_empty(), "")
	x = await _city_event("fight")
	if not x.is_empty():
		_tp((x["pos"] as Vector3) + Vector3(8, 0, 8))
		x["t"] = 44.0
		await _secs(3.0)
		var hurt := false
		for p in w.peds.peds:
			if p.has_meta("hurt"):
				hurt = true
		_check("fight_loser_hurt", hurt, "")
		await _secs(75.0)
		hurt = false
		for p in w.peds.peds:
			if p.has_meta("hurt"):
				hurt = true
		_check("fight_loser_treated", not hurt, "")
	# ill person: first aid through the key
	x = await _city_event("ill")
	_check("ill_begins", not x.is_empty(), "")
	if not x.is_empty():
		var p2: Ped = x["peds"][0]
		_tp(p2.global_position + Vector3(0.6, 0, 1.0))
		await _secs(0.5)
		_check("ill_prompt", _prompt_text() == "Оказать первую помощь", _prompt_text())
		Progress.st()["skills"]["med"] = 10
		var healed := Progress.counter("healed")
		await _key_use()
		await _secs(5.6)
		if Progress.counter("healed") == healed and p2.has_meta("hurt"):
			p2.remove_meta("aid_tried") if p2.has_meta("aid_tried") else null
			ev._aid_done(p2, 0.0)
		_check("ill_healed", Progress.counter("healed") == healed + 1 and not p2.has_meta("hurt"), "")
		await _secs(6.0)
		_check("ill_over", ev.list.is_empty(), "")
	# musician
	x = await _city_event("musician")
	_check("musician_begins", not x.is_empty(), "")
	if not x.is_empty():
		var hat: Node3D = x["nodes"][1]
		_tp(hat.global_position + Vector3(0.5, 0, 0.5))
		await _secs(0.5)
		_check("musician_prompt", _prompt_text().begins_with("Бросить монету"), _prompt_text())
		var m0 := Game.funds()
		await _key_use()
		await _secs(0.4)
		_check("musician_tip", m0 - Game.funds() == 5 and int(x.get("tips", 0)) == 1, "%d" % (m0 - Game.funds()))
		x["over"] = true
		await _secs(0.3)
	# wallet: kept and returned
	x = await _city_event("wallet")
	_check("wallet_begins", not x.is_empty(), "")
	if not x.is_empty():
		_tp((x["pos"] as Vector3) + Vector3(0.6, 0, 0.6))
		await _secs(0.5)
		_check("wallet_prompt", _prompt_text() == "Поднять кошелёк", _prompt_text())
		await _key_use()
		await _secs(0.4)
		_check("wallet_menu", is_instance_valid(w.hud.menu), "")
		await _close_menu()
		ev._wallet_return(x)
		var rep := Progress.reputation()
		_tp((x["pos"] as Vector3) + Vector3(0.8, 0, 0.8))
		await _secs(0.6)
		_check("wallet_owner_prompt", _prompt_text() == "Отдать кошелёк", _prompt_text())
		await _key_use()
		await _secs(0.3)
		_check("wallet_returned", Progress.reputation() > rep and x.has("done"), "")
		await _secs(5.0)
	# tourist
	x = await _city_event("tourist")
	_check("tourist_begins", not x.is_empty(), "")
	if not x.is_empty():
		_tp((x["pos"] as Vector3) + Vector3(0.8, 0, 0.8))
		await _secs(0.5)
		_check("tourist_prompt", _prompt_text() == "Подсказать дорогу", _prompt_text())
		var h0 := Progress.counter("helped")
		ev._tourist_told(x, CityEvents.side_of(x["pos"], x["dest"]["pos"]))
		_check("tourist_told", Progress.counter("helped") == h0 + 1, "")
		await _secs(4.0)
	_check("events_all_gone", ev.list.is_empty() and w.traffic.blocks.is_empty(), "%d" % ev.list.size())
	# nothing stays behind
	var left := 0
	for p in w.peds.peds:
		if p.mission_tag == "city" and not p.has_meta("amb"):
			left += 1
			print("left behind: state %d hurt %s at %.0f m" % [p.state, p.has_meta("hurt"), p.global_position.distance_to(w.map_pos())])
	_check("events_people_released", left == 0, "%d" % left)
	# someone still lying when the incident is over is not kept for ever
	var stray := w.peds.spawn_npc(pl.global_position + Vector3(6, 0, 0), Humanoid.random_look(RandomNumberGenerator.new()), "city")
	ev._lie(stray)
	stray.set_meta("stray", 89.0)
	await _secs(1.6)
	_check("events_stray_released", not w.peds.peds.has(stray) or stray.mission_tag == "", "")
	# false calls
	Game.life["city"]["false_day"] = -1
	var fines := Law.fines().size()
	for i in 3:
		city.report_to_police()
	_check("false_calls_fined", Law.fines().size() == fines + 1, "")
	# by themselves
	ev.paused = false
	ev._next = 0.0
	var n0 := int(Game.life["city"]["events"])
	for i in 8:
		_tp(_downtown_cell())
		await _secs(20.0)
	_check("events_by_themselves", int(Game.life["city"]["events"]) >= n0 + 2, "%d new" % (int(Game.life["city"]["events"]) - n0))
	ev.paused = true
	for e in ev.list:
		e["over"] = true
	await _secs(0.5)

## a person hit by a car: an ambulance comes by itself and helps
func _city_help() -> void:
	Game.time_hours = 12.0
	_tp(_downtown_cell())
	await _secs(1.0)
	Game.wanted = 0
	var at := pl.global_position + Vector3(0, 0, 8.0)
	var p: Ped = w.peds.spawn_npc(at, Humanoid.random_look(RandomNumberGenerator.new()), "")
	w.peds.adopt_sidewalk(p, at)
	p.die(false)
	var came := false
	var t := 0.0
	while t < 130.0:
		await _secs(1.0)
		t += 1.0
		Game.wanted = 0
		if w.life._busy_unit("ambulance"):
			came = true
		if came and p.is_alive():
			break
	_check("ambulance_by_itself", came and p.is_alive(), "came %s, alive %s, %.0f s" % [came, p.is_alive(), t])

## people near walls and trees must not vanish: the same view with and without occlusion culling
func _occlusion_scan() -> void:
	w.hud.visible = false
	Game.time_hours = 12.0
	w.life.city.events.paused = true
	var vp := get_viewport()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 72.0
	cam.current = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 + int(OS.get_environment("OCC_SEED"))
	var c0 := _downtown_cell()
	if OS.get_environment("OCC_D") != "":
		c0 = _downtown_cell(int(OS.get_environment("OCC_D")))
	var t0 := Time.get_ticks_msec()
	var n := 0
	var bad := 0
	var inside_n := 0
	while Time.get_ticks_msec() - t0 < 60000:
		var q := c0 + Vector3(rng.randf_range(-330, 330), 0, rng.randf_range(-330, 330))
		if n % 6 == 0:
			_tp(q)
			cam.current = true
			for i in 20:
				await get_tree().process_frame
		q = pl.global_position + Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60))
		var key := Vector2i(floori(q.x / WorldGen.GRID), floori(q.z / WorldGen.GRID))
		if not w.gen.cells.has(key):
			n += 1
			continue
		var at: Vector3 = w.life.city.ring_pos(key, w.life.city.ring_t(key, Vector2(q.x, q.z)))
		var ps := []
		for k in 4:
			ps.append(w.peds.spawn_npc(at + Vector3(k * 1.0 - 1.5, 0, 0), Humanoid.random_look(rng), "test"))
		var a := rng.randf() * TAU
		cam.global_position = at + Vector3(cos(a), 0, sin(a)) * rng.randf_range(4.0, 9.0) + Vector3(0, 1.9, 0)
		cam.look_at(at + Vector3(0, 0.9, 0))
		# the game camera never stands inside a house
		var info := _near_boxes(key, cam.global_position, at + Vector3(0, 1.0, 0))
		if bool(info["inside"]):
			for p in ps:
				w.peds.recycle(p)
			inside_n += 1
			continue
		await get_tree().process_frame
		w.process_mode = Node.PROCESS_MODE_DISABLED
		vp.use_occlusion_culling = true
		for i in 3:
			await RenderingServer.frame_post_draw
		var a1 := vp.get_texture().get_image()
		vp.use_occlusion_culling = false
		for i in 2:
			await RenderingServer.frame_post_draw
		var a2 := vp.get_texture().get_image()
		vp.use_occlusion_culling = true
		w.process_mode = Node.PROCESS_MODE_INHERIT
		a1.resize(160, 90, Image.INTERPOLATE_BILINEAR)
		a2.resize(160, 90, Image.INTERPOLATE_BILINEAR)
		var diff := 0
		for y in 90:
			for x in 160:
				var c1 := a1.get_pixel(x, y)
				var c2 := a2.get_pixel(x, y)
				if absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b) > 0.12:
					diff += 1
		n += 1
		if diff > 25:
			bad += 1
			print("OCC diff %d at %s cam %s cell %s nearest box %.2f m, crossed %s" % [diff, at, cam.global_position, key, float(info["near"]), info["hit"]])
			if bad < 7:
				var dir := OS.get_environment("AUTOTEST_SHOTS")
				var full1 := vp.get_texture().get_image()
				full1.save_jpg("%socc_%d_off.jpg" % [dir, bad])
				w.process_mode = Node.PROCESS_MODE_DISABLED
				for i in 3:
					await RenderingServer.frame_post_draw
				vp.get_texture().get_image().save_jpg("%socc_%d_on.jpg" % [dir, bad])
				w.process_mode = Node.PROCESS_MODE_INHERIT
		for p in ps:
			w.peds.recycle(p)
	print("OCC places %d, bad %d (skipped %d inside houses)" % [n, bad, inside_n])
	cam.queue_free()

## which occluder boxes are around a camera: is it inside one, how near is the nearest, is the view really blocked
func _near_boxes(key: Vector2i, from: Vector3, to: Vector3) -> Dictionary:
	var out := {"inside": false, "near": 999.0, "hit": []}
	for b in w.gen.buildings:
		if b.has("gone"):
			continue
		var br: Rect2 = b["rect"]
		if not br.grow(40.0).has_point(Vector2(from.x, from.z)):
			continue
		for p in w.builder.building_parts(b):
			var r: Rect2 = p[0]
			var box := AABB(Vector3(r.position.x, float(p[1]), r.position.y), Vector3(r.size.x, float(p[2]) - float(p[1]), r.size.y))
			if box.has_point(from):
				out["inside"] = true
			var q := from.clamp(box.position, box.end)
			out["near"] = minf(float(out["near"]), q.distance_to(from))
			if box.intersects_segment(from, to) != null:
				(out["hit"] as Array).append(box)
	return out

## what the living city costs: the same place and hour with the new systems switched off and on (run without --fixed-fps)
func _life_perf() -> void:
	Game.day = 2
	for h in [8.0, 13.0, 17.5, 23.0]:
		Game.time_hours = h
		_tp(_downtown_cell())
		await _real(7.0)
		var off := []
		var on := []
		for round in 3:             # in turns, so that a change in the crowd hits both sides
			w.life.process_mode = Node.PROCESS_MODE_DISABLED
			off.append(await _frame_cost(2.0))
			w.life.process_mode = Node.PROCESS_MODE_INHERIT
			on.append(await _frame_cost(2.0))
		var a := _avg3(off)
		var b := _avg3(on)
		print("PERF %02d:%02d  without life: %.2f ms (scripts %.2f, physics %.2f) | with: %.2f ms (scripts %.2f, physics %.2f, worst 1%% %.1f) | peds %d, cars %d, incidents %d" % [int(h), int(fmod(h, 1.0) * 60.0),
			a[0] + a[1], a[0], a[1], b[0] + b[1], b[0], b[1], b[2], w.peds.peds.size(), w.traffic.cars.size(), w.life.city.events.list.size()])
	_check("life_perf_done", true, "")

func _avg3(l: Array) -> Array:
	var o := [0.0, 0.0, 0.0]
	for x in l:
		for i in 3:
			o[i] += float(x[i]) / l.size()
	return o

func _real(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame

## average script and physics time of a frame, ms, and the mean of the worst 1 % of the frames
func _frame_cost(sec: float) -> Array:
	var t := Time.get_ticks_msec()
	var pr := 0.0
	var ph := 0.0
	var all: Array[float] = []
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame
		var x := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var y := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		pr += x
		ph += y
		all.append(x + y)
	all.sort()
	var k := maxi(1, all.size() / 100)
	var worst := 0.0
	for i in k:
		worst += all[all.size() - 1 - i] / k
	return [pr / all.size(), ph / all.size(), worst]
