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
	var v0 := CarMarket.value(rec)
	var r2 := rec.duplicate(true)
	r2["health"] = 300.0
	var r3 := rec.duplicate(true)
	r3["upgrades"]["turbo"] = 3
	_check("car_value", CarMarket.value(r2) < v0 and CarMarket.value(r3) > v0, "%d, damaged %d, turbo %d" % [v0, CarMarket.value(r2), CarMarket.value(r3)])
	# a bid on the ad, sold through the message
	CarMarket.advertise(int(rec["id"]), int(v0 * 0.9))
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
	b0 = Bank.balance()
	_check("biz_sell", Estate.sell(id) == "" and not id in Game.owned_properties and Bank.balance() > b0, "")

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
		for i in 140:
			await _secs(0.5)
			Game.set_wanted(0)
			if Game.health > 80.0:
				ok = true
				break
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
		await _play_game(id, 60.0, func(ph: String) -> bool:
			return (ph == "aim" and _mark_near("v", 0.62, 0.05)) or (ph == "dir" and (_mark_near("v", 0.12, 0.04) or _mark_near("v", 0.86, 0.04))) or (ph == "power" and _mark_near("p", 0.72, 0.06)))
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
	var m0 := Game.funds()
	f.start_arcade()
	await _secs(1.0)
	_check("arcade", Game.funds() == m0 - 2 and w.hud.menu_open(), "paid %d, open %s" % [m0 - Game.funds(), w.hud.menu_open()])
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
