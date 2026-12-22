class_name FuelSystem
extends Node3D
## Gas stations, the realistic way: park at a pump, get out, hold E — litres flow into that car's own
## tank while the screen shows level, litres and cost — then pay at the kiosk. Payment is never taken
## automatically; driving off unpaid is fuel theft: the station calls the police (one star), once per fill-up.

const PRICE := 1.6          # $ per litre
const FLOW := 8.0           # litres per second (big tanks pump twice as fast)
const PUMP_R := 2.6         # player must stand this close to a pump
const CAR_R := 6.5          # the car must be parked this close to the pump
const LEAVE_CAR := 75.0     # driving this far from the station with an unpaid bill = theft
const LEAVE_FOOT := 260.0   # walking away this far = theft too

var world: GameWorld
var stations: Array = []    # {"poi", "pumps": Array[Vector3], "center"}
var debt := {}              # unpaid bill: {"station", "name", "pos", "shop", "amount", "liters", "veh"}
var session := {}           # current pumping: {"veh", "liters", "cost"}
var thefts := 0
var _t := 0.0
var _hose: MeshInstance3D
var _info := ""
var _prompt := ""
var _prompt_frames := 0

func setup(w: GameWorld) -> void:
	world = w
	for p in world.gen.pois:
		if String(p["type"]) == "gas":
			stations.append({"poi": p, "pumps": [], "center": p["pos"]})
	add_pumps(world.builder.landmarks.pump_points)
	_hose = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.035
	cyl.bottom_radius = 0.035
	cyl.height = 1.0
	cyl.radial_segments = 6
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.08, 0.08, 0.09)
	cyl.material = m
	_hose.mesh = cyl
	_hose.visible = false
	_hose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_hose)

## pumps belong to the station they stand at (those of an island come when the island is put up)
func add_pumps(list: Array) -> void:
	for pp in list:
		var best: Dictionary = {}
		var bd := 90.0
		for st in stations:
			var d := (st["center"] as Vector3).distance_to(pp)
			if d < bd:
				bd = d
				best = st
		if not best.is_empty() and not (best["pumps"] as Array).has(pp):
			(best["pumps"] as Array).append(pp)

func station_near(pos: Vector3, radius: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := radius
	for st in stations:
		var d := Vector2(pos.x - (st["center"] as Vector3).x, pos.z - (st["center"] as Vector3).z).length()
		if d < bd:
			bd = d
			best = st
	return best

func debt_amount() -> int:
	return int(ceil(float(debt.get("amount", 0.0)))) if not debt.is_empty() else 0

func pay_text() -> String:
	if debt.is_empty():
		return "Касса: оплатить топливо (долга нет)"
	return "Касса: оплатить топливо — $%d (%.1f л)" % [debt_amount(), float(debt["liters"])]

## Pays the fuel bill at the kiosk. Fails (nothing charged) if there is no bill or not enough money.
func pay_debt() -> bool:
	if debt.is_empty():
		Game.notify.emit("За топливо платить нечего.", 2.5)
		return false
	var amount := debt_amount()
	if not Game.can_afford(amount):
		Game.notify.emit("Недостаточно денег: нужно $%d, у вас $%d. Топливо не оплачено." % [amount, Game.funds()], 4.0)
		Audio.play("ui_error", -6.0)
		return false
	Game.spend(amount, "Топливо (%.1f л)" % float(debt["liters"]))
	Game.notify.emit("Топливо оплачено: $%d (%.1f л). Счастливого пути!" % [amount, float(debt["liters"])], 3.5)
	debt = {}
	_stop_pump()
	return true

## Forget the bill without consequences (death, arrest, loading a game).
func clear_debt() -> void:
	debt = {}
	_stop_pump()

func _physics_process(delta: float) -> void:
	var pl := world.player
	if pl == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		_check_flee()
	_update_pump(delta)
	_update_info()

func _update_pump(delta: float) -> void:
	var pl := world.player
	if pl.dead or world.interactions.inside != null or world.hud.menu_open():
		_stop_pump()
		return
	if pl.vehicle != null:
		_stop_pump()
		var v := pl.vehicle
		if v.tank_l > 0.0:
			var st0 := station_near(v.global_position, 45.0)
			if not st0.is_empty() and _nearest_pump(st0, v.global_position, CAR_R) != Vector3.INF:
				world.hud.set_prompt("")
				_say("⛽ Заглушите двигатель и выйдите из машины (%s), чтобы заправиться у колонки" % Settings.binding_text("enter_vehicle"))
		return
	var st := station_near(pl.global_position, 45.0)
	if st.is_empty():
		_stop_pump()
		return
	var pump := _nearest_pump(st, pl.global_position, PUMP_R)
	if pump == Vector3.INF:
		_stop_pump()
		return
	var car := _car_at(pump)
	if car == null:
		_stop_pump()
		_say("⛽ Поставьте машину рядом с колонкой, чтобы заправить её")
		return
	var name := String(VehicleCatalog.spec(car.model_id)["name"])
	if car.fuel_l >= car.tank_l - 0.05:
		_stop_pump()
		_say("⛽ Бак полон: %s (%.0f л)" % [name, car.tank_l])
		return
	if Input.is_action_pressed("interact"):
		if session.get("veh") != car:
			session = {"veh": car, "liters": 0.0, "cost": 0.0}
		var rate := FLOW * (2.0 if car.tank_l > 150.0 else 1.0)
		var add := minf(rate * delta, car.tank_l - car.fuel_l)
		car.fuel_l += add
		session["liters"] = float(session["liters"]) + add
		session["cost"] = float(session["cost"]) + add * PRICE
		_add_debt(st, add, car)
		_show_hose(pump, car)
		pl.work_anim = "idle"
		_say("⛽ Заправка: %s… (отпустите %s, чтобы остановить)" % [name, Settings.binding_text("interact")])
		if car.fuel_l >= car.tank_l - 0.05:
			Audio.play("pickup", -10.0)
	else:
		_hose.visible = false
		_say("[%s — удерживайте] Заправить %s: %.1f / %.0f л, $%.2f за литр" % [Settings.binding_text("interact"), name, car.fuel_l, car.tank_l, PRICE])

func _say(t: String) -> void:
	_prompt = t
	_prompt_frames = 3
	world.hud.prompt_l.text = t

func _process(_d: float) -> void:
	if _prompt_frames > 0:
		_prompt_frames -= 1
		world.hud.prompt_l.text = _prompt

func _nearest_pump(st: Dictionary, pos: Vector3, r: float) -> Vector3:
	var best := Vector3.INF
	var bd := r
	for pp in st["pumps"]:
		var d := Vector2(pos.x - (pp as Vector3).x, pos.z - (pp as Vector3).z).length()
		if d < bd:
			bd = d
			best = pp
	return best

## the car parked at this pump (own tank, not in traffic, not wrecked)
func _car_at(pump: Vector3) -> Vehicle:
	var best: Vehicle = null
	var bd := CAR_R
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v == null or v.tank_l <= 0.0 or v.health <= 0.0 or v.mode == Vehicle.Mode.TRAFFIC or v.kind not in ["car", "bike"]:
			continue
		var d := Vector2(v.global_position.x - pump.x, v.global_position.z - pump.z).length()
		if d < bd:
			bd = d
			best = v
	return best

func _add_debt(st: Dictionary, liters: float, car: Vehicle) -> void:
	var poi: Dictionary = st["poi"]
	if debt.is_empty() or debt["station"] != poi["id"]:
		debt = {"station": poi["id"], "name": poi["name"], "pos": st["center"], "shop": poi.get("shop", poi["pos"]), "amount": 0.0, "liters": 0.0, "veh": 0}
	debt["amount"] = float(debt["amount"]) + liters * PRICE
	debt["liters"] = float(debt["liters"]) + liters
	debt["veh"] = car.get_instance_id()

func _show_hose(pump: Vector3, car: Vehicle) -> void:
	var a := pump + Vector3(0, 1.25, 0)
	var side := car.global_basis.x
	var cap := car.global_position + side * (float(car.data.get("size", Vector3(1.9, 1.4, 4.6)).x) * 0.5 * (1.0 if side.dot(pump - car.global_position) > 0.0 else -1.0)) + car.global_basis.z * 0.9 + Vector3(0, 0.9, 0)
	var mid := (a + cap) * 0.5
	var len := a.distance_to(cap)
	if len < 0.05:
		return
	_hose.visible = true
	var up := (cap - a).normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(up).normalized()
	_hose.global_transform = Transform3D(Basis(x, up * len, z), mid)

func _stop_pump() -> void:
	if not session.is_empty():
		session = {}
	if _hose:
		_hose.visible = false
	var pl := world.player if world else null
	if pl and pl.work_anim == "idle":
		pl.work_anim = ""

## Leaving with an unpaid bill = fuel theft (reported once).
func _check_flee() -> void:
	if debt.is_empty():
		return
	var pl := world.player
	if pl.dead or world.interactions.inside != null or world.respawning:
		return
	var c: Vector3 = debt["pos"]
	var p := pl.vehicle.global_position if pl.vehicle else pl.global_position
	var d := Vector2(p.x - c.x, p.z - c.z).length()
	var fled := (pl.vehicle != null and d > LEAVE_CAR) or (pl.vehicle == null and d > LEAVE_FOOT)
	var car := instance_from_id(int(debt.get("veh", 0))) as Vehicle
	if car != null and car.driver != null and Vector2(car.global_position.x - c.x, car.global_position.z - c.z).length() > LEAVE_CAR:
		fled = true
	if not fled:
		return
	var amount := debt_amount()
	var liters := float(debt["liters"])
	debt = {}
	_stop_pump()
	thefts += 1
	Game.stats["fuel_thefts"] = int(Game.stats.get("fuel_thefts", 0)) + 1
	var reported := world.police.report_fuel_theft(c)
	world.hud.big_message("НЕ ОПЛАЧЕНО!", Color(1.0, 0.4, 0.3), 2.5)
	world.hud.notify("Вы уехали, не заплатив за топливо (%.1f л, $%d). %s" % [liters, amount,
		"Заправка сообщила в полицию — вы в розыске!" if reported else "Полиция отключена (чит)."], 5.0, Color(1, 0.5, 0.4))

func _update_info() -> void:
	var txt := ""
	var car: Vehicle = session.get("veh") if not session.is_empty() else null
	if car != null and is_instance_valid(car):
		txt = "⛽ %s: %.1f / %.0f л (%d%%)   •   залито: %.1f л   •   к оплате: $%.2f\nОплатите топливо в магазине заправки (касса) — без оплаты не уезжайте!" % [
			VehicleCatalog.spec(car.model_id)["name"], car.fuel_l, car.tank_l, int(car.fuel_frac() * 100.0), float(debt.get("liters", 0.0)), float(debt.get("amount", 0.0))]
	elif not debt.is_empty():
		txt = "⛽ Долг за топливо: $%d (%.1f л) — оплатите в магазине «%s». Уехать без оплаты = ★ розыск" % [debt_amount(), float(debt["liters"]), debt["name"]]
	if txt != _info:
		_info = txt
		world.hud.fuel_info_l.text = txt
