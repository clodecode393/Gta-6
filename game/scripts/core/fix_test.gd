extends "res://scripts/core/mega_test.gd"
## Things players reported: --autotest=fix_rpg (rockets and cars far away) | fix_cheat (the cheat window remembers)

const FIX := ["fix_rpg", "fix_cheat", "fix_look"]
const FIELD := Vector3(-2800, 0, 2160)        # the runway: flat and empty

func _groups() -> Array:
	return FIX

func _aim(at: Vector3) -> void:
	for k in 3:
		var from := pl.camera.global_position
		var d := (at - from).normalized()
		pl.yaw += wrapf(atan2(-d.x, -d.z) - atan2(pl.camera.global_basis.z.x, pl.camera.global_basis.z.z), -PI, PI)
		pl.pitch += asin(d.y) - asin(-pl.camera.global_basis.z.y)
		await _frames(2)

## one rocket at this car; what it hit, and how far from the car it went off
func _rocket(v: Vehicle, lead := false) -> Dictionary:
	var pr := w.projectiles
	Game.give_weapon("rpg", 20)
	Game.current_weapon = "rpg"
	pl.ammo_in_mag["rpg"] = 1
	var h0 := v.health
	var hand := pl.global_position + Vector3(0, 1.45, 0)
	var mid := v.global_position + Vector3(0, 0.75, 0)
	var vel := (mid - hand).normalized() * 60.0
	if lead:
		mid = pl._crosshair_point(400.0)
		vel = (mid - hand).normalized() * 60.0
	pr.launch("rocket", hand, vel, pl)
	var p: Dictionary = pr.list.back()
	var near := 1e9
	var last := hand
	for i in 460:
		await get_tree().physics_frame
		if not pr.list.has(p):
			break
		last = p["pos"]
		if is_instance_valid(v):
			near = minf(near, last.distance_to(v.global_position + Vector3(0, 0.75, 0)))
	return {"hurt": near < 4.0 and (not is_instance_valid(v) or v.health < h0), "near": near, "end": last, "h": v.health if is_instance_valid(v) else 0.0}

func _fix_rpg() -> void:
	w.god_mode = true
	Game.wanted = 0
	(w.life.city as CityLife).events.paused = true
	w.teleport(FIELD + Vector3(0, WorldGen.CITY_Y + 1.0, 0), 0.0)
	await _secs(1.0)
	var y := pl.global_position.y
	for d: float in [20.0, 50.0, 80.0, 120.0, 160.0, 200.0, 260.0, 330.0]:
		for m: int in [Vehicle.Mode.PARKED, Vehicle.Mode.TRAFFIC]:
			var v := w.spawner.spawn("mirado", Vector3(FIELD.x + d, y + 0.3, FIELD.z), 0.0, m)
			await _secs(0.4)
			var r := await _rocket(v)
			print("LINE %3.0f m mode %d hurt %s  closest %.1f m, went off %.1f m from it, health %.0f" % [d, m, r["hurt"], r["near"], (r["end"] as Vector3).distance_to(v.global_position) if is_instance_valid(v) else -1.0, r["h"]])
			if is_instance_valid(v):         # (an ownerless car this far away may be tidied up before the rocket is there)
				_check("standing_%d_%d" % [d, m], r["hurt"], "")
			if is_instance_valid(v):
				v.queue_free()
			await _frames(3)
	# a car that drives away across the line of fire, hit with the sight held in front of it, and one that is locked on
	var c := w.spawner.spawn("mirado", Vector3(FIELD.x + 140.0, y + 0.3, FIELD.z - 20.0), PI, Vehicle.Mode.TRAFFIC)
	await _secs(0.3)
	w.projectiles.launch("rocket", pl.global_position + Vector3(0, 1.45, 0), Vector3(1, 0, 0) * 60.0, pl, c)
	var p2: Dictionary = w.projectiles.list.back()
	for i in 400:
		c.global_position.z += 12.0 / 60.0
		await get_tree().physics_frame
		if not w.projectiles.list.has(p2):
			break
	_check("locked_on_and_moving", c.health < 1000.0, "%.0f" % c.health)
	c.queue_free()
	# it still stops at a wall, does not hit what is well beside its way, and a grenade still falls
	var b := w.spawner.spawn("mirado", Vector3(FIELD.x + 60.0, y + 0.3, FIELD.z + 6.0), 0.0, Vehicle.Mode.PARKED)
	await _secs(0.3)
	w.projectiles.launch("rocket", pl.global_position + Vector3(0, 1.45, 0), Vector3(1, 0, 0) * 60.0, pl)
	p2 = w.projectiles.list.back()
	var past := false
	for i in 200:
		await get_tree().physics_frame
		past = past or (p2["pos"] as Vector3).x > b.global_position.x + 15.0
	_check("beside_is_beside", past and b.health >= 1000.0, "%.0f" % b.health)
	b.queue_free()
	w.projectiles.launch("grenade_l", pl.global_position + Vector3(0, 1.45, 0), Vector3(1, 0, 0) * 34.0, pl)
	p2 = w.projectiles.list.back()
	for i in 200:
		await get_tree().physics_frame
		if not w.projectiles.list.has(p2):
			break
	_check("grenade_falls", (p2["pos"] as Vector3).x < FIELD.x + 60.0, str(p2["pos"]))

## what is set in the cheat window is there again after the game was left without saving
func _fix_cheat() -> void:
	Settings.data["cheat_window"] = true
	Settings.changed.emit()
	var cw := w.hud.cheat_window
	var C := w.cheats
	await _frames(3)
	C.set_god(true)
	C.set_police_off(true)
	C.set_inf_stamina(true)
	C.set_invisible(true)
	C.set_time_paused(true)
	C.set_car_god(true)
	C.set_car_speed(2.0)
	C.empire_mats(true)
	C.empire_speed(5)
	cw.show_tab(3)
	cw._car_list.select(cw._car_ids.find("mirado"))
	cw._car_count.value = 4
	cw._car_where.select(2)
	cw._car_enter.button_pressed = false
	cw._npc_count.value = 7
	cw._ammo_amount.select(1)
	cw._amount.text = "123456"
	await _secs(0.6)
	# the world goes, everything the program kept in its head goes, the settings are read from the file
	await main.return_to_menu()
	Vehicle.cheat_god = false
	Vehicle.cheat_speed = 1.0
	Game.paused_time = false
	Game.reset_new_game({"body": "m", "skin": "a8754f", "hair": "short", "hair_color": "3d2412"}, {"shirt_color": "b3261e", "pants_color": "151515", "shoes_color": "eeeeee", "sleeves": 1, "legs": 1})
	Settings.data["cheats"] = {}
	Settings.data["cheat_ui"] = {}
	Settings.data["cheat_window"] = false
	Settings.load_config()
	await main.start_game()
	w = main.world
	pl = w.player
	C = w.cheats
	cw = w.hud.cheat_window
	await _secs(0.8)
	_check("switches", w.god_mode and C.police_off and w.police.disabled and C.inf_stamina and C.invisible and Game.paused_time and Vehicle.cheat_god and is_equal_approx(Vehicle.cheat_speed, 2.0),
		str([w.god_mode, C.police_off, C.inf_stamina, C.invisible, Game.paused_time, Vehicle.cheat_god, Vehicle.cheat_speed]))
	_check("works", EmpireCheat.mats() and not EmpireCheat.room() and EmpireCheat.speed() == 5, "")
	_check("shown_as_on", (cw._toggles["god"] as Array).all(func(b: CheckButton) -> bool: return b.button_pressed) and not (cw._toggles["emp_room"][0] as CheckButton).button_pressed, "")
	_check("choices", cw.visible and cw.ORDER[cw.tabs.current_tab] == 3 and cw._picked(cw._car_list, cw._car_ids) == "mirado" and int(cw._car_count.value) == 4 and cw._car_where.selected == 2 and not cw._car_enter.button_pressed
		and int(cw._npc_count.value) == 7 and cw._ammo_amount.selected == 1 and cw._amount.text == "123456", str(cw._ui_state()))
	# switched off: that is kept as well, and without the window nothing comes on by itself
	C.set_god(false)
	C.set_car_speed(1.0)
	C.set_time_paused(false)
	cw.close_window()
	await main.return_to_menu()
	Settings.load_config()
	await main.start_game()
	w = main.world
	pl = w.player
	await _secs(0.6)
	_check("off_stays_off", not w.god_mode and is_equal_approx(Vehicle.cheat_speed, 1.0) and not Game.paused_time and w.cheats.police_off, "")
	_check("closed_stays_closed", not w.hud.cheat_window.visible and w.hud.cheat_btn.visible, "")
	Settings.data["cheat_window"] = false
	Settings.save_config()
	await main.return_to_menu()
	await main.start_game()
	w = main.world
	pl = w.player
	await _secs(0.4)
	_check("no_window_no_cheats", not w.cheats.police_off and not w.cheats.invisible, "")
	# the counter of the money reaches the sum
	Settings.data["cheat_window"] = true
	Settings.changed.emit()
	Game.money = 1000
	w.cheats.set_money(Game.MAX_MONEY)
	await _secs(4.0)
	_check("the_most", w.hud.money_l.text == "$10 000 000 000 000 000", w.hud.money_l.text)
	Game.money = Game.MAX_MONEY - 1
	await _secs(1.0)
	_check("to_the_dollar", w.hud.money_l.text == "$9 999 999 999 999 999", w.hud.money_l.text)
	Bank.st()["balance"] = Game.MAX_MONEY - 3
	Game.save_game(3)
	Game.money = 5
	Bank.st()["balance"] = 5
	Game.load_game(3)
	_check("saved_to_the_dollar", Game.money == Game.MAX_MONEY - 1 and Bank.balance() == Game.MAX_MONEY - 3, "%d %d" % [Game.money, Bank.balance()])
	Game.money = 40
	await _secs(3.0)
	_check("small_sums", w.hud.money_l.text == "$40", w.hud.money_l.text)

## a picture of the largest sum and of the window
func _fix_look() -> void:
	Settings.data["cheat_window"] = true
	Settings.changed.emit()
	w.cheats.set_car_speed(2.0)
	w.cheats.set_god(true)
	w.hud.cheat_window.show_tab(3)
	w.cheats.set_money(Game.MAX_MONEY)
	Bank.st()["balance"] = Game.MAX_MONEY
	await _secs(3.5)
	await _shot("money")
