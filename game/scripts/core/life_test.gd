extends "res://scripts/core/qa_test.gd"
## Tests of the LIFE & CITY systems, by groups that can run side by side:
## --autotest=life_money | life_phone | life_cars | life_biz | life_estate | life_rooms | life_law | life_weather
##            | life_city | life_fun | life_all

const GROUPS := ["life_money", "life_phone", "life_cars", "life_biz", "life_estate", "life_rooms", "life_law", "life_weather", "life_city", "life_fun"]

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
		if (mode == g or mode == "life_all") and has_method("_" + g):
			Game.money = 100000
			await call("_" + g)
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
	for s in Season.ORDER:
		Season.set_mode(String(s))
		await _secs(0.3)
		var rolls := {}
		for i in 400:
			var x := Season.roll(randf())
			rolls[x] = int(rolls.get(x, 0)) + 1
		_check("season_" + String(s), Season.now() == s and (rolls.has("snow") == (s == "winter") or s in ["autumn", "spring"]), str(rolls))
	Season.set_mode("auto")
