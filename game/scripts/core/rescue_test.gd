extends "res://scripts/core/sea_test.gd"
## Tests of the rescue services and the special machines: --autotest=resc_… ; resc_shots takes pictures

const RESC := ["resc_num", "resc_scene", "resc_crew", "resc_crew2", "resc_tools", "resc_build", "resc_lift", "resc_city", "resc_station", "resc_ui", "resc_save"]

func _groups() -> Array:
	return RESC + (["resc_shots"] if mode == "resc_shots" else [])

func _until(f: Callable, secs: float) -> bool:
	for i in int(secs * 15.0):
		if f.call():
			return true
		await _frames(4)
	return bool(f.call())

func _service(types: Array) -> void:
	Game.money = 2000000000
	if not Rescue.founded():
		Rescue.found("Щит Мирадо")
	Rescue.co()["auto"] = false
	for t: String in types:
		if t == "heli":
			Rescue.st()["units"].append({"id": Rescue._id(), "t": t, "how": "new", "cond": 100.0, "men": 0, "skill": 0.0, "head": "", "job": {}, "runs": 0, "sum": 0.0, "saved": 0, "back": 0.0})
		else:
			_need(Rescue.buy(t))
		_need(Rescue.hire_all(int(Rescue.units().back()["id"])))

func _need(e: String) -> void:
	if e != "":
		_check("setup", false, e)

func _quiet() -> void:
	(w.life.city as CityLife).events.paused = true
	Game.time_hours = 12.0
	Game.wanted = 0

## the player behind the wheel of this machine, standing at p
func _wheel(model: String, p: Vector3, yaw := 0.0) -> Vehicle:
	if w.player.vehicle != null:
		var old: Vehicle = w.player.vehicle
		w.player.exit_vehicle(true)
		await _secs(0.5)
		if is_instance_valid(old):
			old.queue_free()
	w.teleport(p + Vector3(3, 0.5, 0), 0.0)
	await _secs(0.8)
	var v := w.spawner.spawn(model, p + Vector3(0, 0.3, 0), yaw, Vehicle.Mode.PARKED)
	v.refuel_full()
	await _secs(0.3)
	await _enter(v)
	return v

func _put(v: Vehicle, p: Vector3, yaw: float) -> void:
	v.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, w.gen.height_at(p.x, p.z) + 0.5, p.z))
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	await _secs(1.0)

func _look_at(p: Vector3) -> void:
	var pl := w.player
	var d := p - (pl.vehicle.global_position if pl.vehicle != null else pl.global_position)
	pl.yaw = atan2(-d.x, -d.z)

## as one does with a hose: too far, lower; too short, higher
func _correct(p: Vector3, from: Vector3) -> void:
	_look_at(p)
	var j := w.rescue.jet
	if j == null or j.hit == Vector3.INF:
		return
	var e := _flat(j.hit, from) - _flat(p, from)
	if absf(e) > 0.6 or absf(j.hit.y - p.y) > 1.0:
		w.player.pitch = clampf(w.player.pitch - clampf(e * 0.012 + (j.hit.y - p.y) * 0.03, -0.06, 0.06), -0.7, 0.6)

func _place(kind: String) -> RescueScene:
	for k in 6:
		var c := w.rescue.incident(kind, 30.0, 230.0)
		if not c.is_empty():
			return w.rescue.scenes.get(int(c["id"]))
		var p := Rescue.ring(kind)
		if not p.is_empty():
			Rescue.calls().erase(p)
			w.teleport(Rescue.call_pos(p) + Vector3(0, 0.5, 0), 0.0)
			await _secs(0.8)
	return null

# ------------------------------------------------------------------ numbers
func _resc_num() -> void:
	_quiet()
	Game.money = 1000
	_check("no_money", Rescue.found("Щит") != "" and not Rescue.founded())
	Game.money = 2000000000
	_check("found", Rescue.found("Щит Мирадо") == "" and Rescue.founded())
	_check("no_pad", Rescue.buy("heli") != "")
	var m0 := Game.funds()
	_check("buy", Rescue.buy("pump") == "" and m0 - Game.funds() == Rescue.price("pump", "new"))
	var u: Dictionary = Rescue.units()[0]
	_check("no_crew", not Rescue.ready(u) and Rescue.train(int(u["id"])) != "")
	_check("hire", Rescue.hire_all(int(u["id"])) == "" and Rescue.ready(u) and Rescue.hire(int(u["id"])) != "")
	var s0 := float(u["skill"])
	_check("train", Rescue.train(int(u["id"])) == "" and float(u["skill"]) > s0 and not Rescue.idle(u))
	u["back"] = 0.0
	_check("streets", Rescue.streets().size() > 100, str(Rescue.streets().size()))
	var none := []
	for k: String in Rescue.ORDER:
		var c := Rescue.ring(k)
		if c.is_empty():
			none.append(k)
		else:
			Rescue.calls().erase(c)
	_check("rings", none.is_empty(), str(none))
	Rescue.co()["auto"] = false
	w.teleport(Vector3(-3500, 60, -3500), 0.0)
	var c2 := Rescue.ring("carfire")
	_check("send", Rescue.send(int(u["id"]), int(c2["id"])) == "" and not Rescue.ready(u) and Rescue.missing(c2).is_empty(), str(u["job"]))
	_check("way", float(u["job"]["eta"]) > 8.0 and float(u["job"]["eta"]) < 420.0, str(u["job"]["eta"]))
	_check("sell_busy", Rescue.sell(int(u["id"])) != "")
	var rep0 := float(Rescue.co()["rep"])
	for i in 40:
		Game.skip_hours(0.15)
		Rescue.advance()
		if not c2 in Rescue.calls():
			break
	_check("done", int(Rescue.co()["runs"]) == 1 and float(Rescue.co()["day"]["rev"]) > 700.0 and float(u["cond"]) < 100.0 and int(u["runs"]) == 1, "%s %s" % [Rescue.co()["day"], Rescue.st()["done"]])
	_check("trust", absf(float(Rescue.co()["rep"]) - rep0) > 0.1)
	# nobody goes: it is lost
	var c3 := Rescue.ring("carfire")
	var r1 := float(Rescue.co()["rep"])
	Game.skip_hours(6.0)
	Rescue.advance()
	_check("lost", not c3 in Rescue.calls() and float(Rescue.co()["rep"]) < r1)
	# alone it is not enough for a burning house, the others are missed
	var c4 := Rescue.ring("housefire")
	u["back"] = 0.0
	Rescue.send(int(u["id"]), int(c4["id"]))
	_check("missing", Rescue.missing(c4) == {"pump": 1, "ladder": 1}, str(Rescue.missing(c4)))
	Rescue.recall(int(u["id"]))
	_check("recall", (u["job"] as Dictionary).is_empty())
	Rescue.calls().clear()
	# a week with a whole service
	_service(["pump", "ladder", "rescue", "amb", "tow", "amb", "pump"].slice(0, Rescue.most() - 1))
	Rescue.co()["auto"] = true
	var est := Rescue.estimate()
	var t0 := int(Rescue.co()["total"])
	var runs := int(Rescue.co()["runs"])
	Game.skip_hours(24.0 * 7.0)
	var got := (int(Rescue.co()["total"]) - t0) / 7.0
	_check("week", int(Rescue.co()["runs"]) - runs > 40, "%d calls, %d a day, estimate %d" % [int(Rescue.co()["runs"]) - runs, int(got), est])
	_check("profit", got > 2500.0 and absf(got - est) < maxf(absf(est), 4000.0) * 0.6, "%d a day, estimate %d, %s" % [int(got), est, Rescue.co()["log"][0]])
	_check("books", Rescue.book().size() == 1 and Rescue.worth() > 500000 and Firm.books().any(func(q: Array) -> bool: return q[0] == "Спасательная служба"))
	print("LINE week: %d calls, %d a day, estimate %d, rep %.0f, late %s" % [int(Rescue.co()["runs"]) - runs, int(got), est, float(Rescue.co()["rep"]), Rescue.co()["log"].map(func(q: Dictionary) -> int: return int(q["late"]))])

# ------------------------------------------------------------------ every kind of incident, done by hand and with water
func _resc_scene() -> void:
	_quiet()
	Game.money = 100000
	for k: String in Rescue.ORDER:
		var s: RescueScene = await _place(k)
		_check("scene_" + k, s != null and not s.tasks.is_empty(), "" if s == null else str(s.tasks.map(func(x: Dictionary) -> String: return x["k"])))
		if s == null:
			continue
		var p := s.at
		w.teleport(p + (s.sp["right"] as Vector3) * 7.0 + Vector3(0, 0.6, 0), 0.0)
		await _secs(0.7)
		_check("marked_" + k, w.rescue.markers().size() >= 1 + s.tasks.filter(func(x: Dictionary) -> bool: return s.open_(x)).size())
		var m0 := Game.funds()
		var hands := 0
		for turn in 40:
			if s.over:
				break
			for x: Dictionary in s.tasks:
				if not s.open_(x):
					continue
				if String(x["k"]) == "fire":
					for i in 60:
						s.wet(x["p"], 0.02, true)
				elif String(x["k"]) == "ladder":
					s.did(x, 1.0, true)
				else:
					var id := "city_%d_t%d" % [int(s.ev["id"]), int(x["i"])]
					var pt: Array = w.life.points.filter(func(q: Dictionary) -> bool: return String(q["id"]) == id)
					if pt.is_empty():
						s.did(x, 1.0, true)
						_check("point_" + k, false, id)
						continue
					w.player.global_position = (pt[0]["pos"] as Vector3) + Vector3(0.6, 0.3, 0)
					w.player.velocity = Vector3.ZERO
					await _secs(0.2)
					(pt[0]["act"] as Callable).call()
					hands += 1
					await _until(func() -> bool: return not s.events().busy(), 14.0)
			await _secs(0.3)
		_check("done_" + k, s.over and s.result == "done" and Game.funds() > m0, "over %s, tasks %s, +%d, hands %d" % [s.over, s.tasks.map(func(x: Dictionary) -> String: return "%s %.1f" % [x["k"], x["left"]]), Game.funds() - m0, hands])
		s.clear()
		w.rescue.scenes.clear()
		await _secs(0.2)
	_check("streets_free", w.traffic.blocks.is_empty(), str(w.traffic.blocks))

# ------------------------------------------------------------------ crews
func _resc_crew() -> void:
	await _crews(["carfire", "housefire", "trapped", "bird"])

func _resc_crew2() -> void:
	await _crews(["gas", "height", "pipe", "heart", "block"])

func _crews(kinds: Array) -> void:
	_quiet()
	_service(["pump", "pump", "ladder", "rescue"])
	Rescue.st()["units"].append_array([])
	for t: String in ["amb", "tow", "heli"]:
		Rescue.st()["units"].append({"id": Rescue._id(), "t": t, "how": "new", "cond": 100.0, "men": 3, "skill": 60.0, "head": "Нина Вега", "job": {}, "runs": 0, "sum": 0.0, "saved": 0, "back": 0.0})
	for k: String in kinds:
		var s: RescueScene = await _place("height" if k == "bird" else k)
		if s == null:
			_check("crew_" + k, false, "no place")
			continue
		w.teleport(s.at + (s.sp["right"] as Vector3) * 9.0 - (s.sp["dir"] as Vector3) * 16.0 + Vector3(0, 0.6, 0), 0.0)
		for u: Dictionary in Rescue.units():
			u["job"] = {}
			u["back"] = 0.0
			u["cond"] = 100.0
		var c := s.c
		if k == "bird":
			for u2: Dictionary in Rescue.units():
				if String(u2["t"]) == "heli":
					Rescue.send(int(u2["id"]), int(c["id"]))
		else:
			Rescue.dispatch(c)
		_check("sent_" + k, Rescue.missing(c).is_empty(), str(Rescue.missing(c)))
		for u3: Dictionary in Rescue.sent(c):
			u3["job"]["eta"] = 10.0
		var t0 := s.t
		var ok := await _until(func() -> bool: return s.over, 150.0)
		_check("crew_" + k, ok and s.result == "done" and int(w.rescue.last.get("pay", 0)) > 0, "%.0f s, left %s, crews %s, pay %s" % [s.t - t0, s.tasks.map(func(x: Dictionary) -> String: return "%s %.2f" % [x["k"], x["left"]]), w.rescue.crews.map(func(q: RescueCrew) -> String: return "%s %d %.0f" % [q.kind, q.state, q.car.global_position.distance_to(s.at) if is_instance_valid(q.car) else -1.0]), w.rescue.last])
		var gone := await _until(func() -> bool: return not w.rescue.crews.any(func(q: Variant) -> bool: return is_instance_valid(q) and (q as RescueCrew).state in [ServiceUnit.St.WALK, ServiceUnit.St.WORK]), 20.0)
		_check("leave_" + k, gone)
		s.clear()
		w.rescue.scenes.clear()
		for q2 in w.rescue.crews:
			if is_instance_valid(q2):
				(q2 as Node).queue_free()
		w.rescue.crews.clear()
		await _secs(0.4)

# ------------------------------------------------------------------ what the player does with the vehicles
func _resc_tools() -> void:
	_quiet()
	Game.money = 100000
	# the cannon
	var s: RescueScene = await _place("carfire")
	var d: Vector3 = s.sp["dir"]
	var at := s.at - d * 17.0
	var v := await _wheel("fire", at, atan2(-d.x, -d.z))
	_check("at_wheel", w.player.vehicle == v)
	_look_at(s.tasks[0]["p"])
	w.player.pitch = -0.02
	var w0 := RescueWorld.water(v)
	Input.action_press("attack")
	var out := false
	for i in 90:
		_correct(s.tasks[0]["p"], v.global_position)
		await _secs(0.25)
		if s.over:
			out = true
			break
	Input.action_release("attack")
	_check("cannon", out and s.mine > 0.5, "left %.2f, mine %.2f, hit %s, fire %s" % [s.fires(), s.mine, w.rescue.jet.hit if w.rescue.jet != null else "no", s.tasks[0]["p"]])
	_check("water_used", RescueWorld.water(v) < w0 - 50.0, str(RescueWorld.water(v)))
	await _secs(0.3)
	_check("jet_off", not w.rescue.jet.on)
	Input.action_press("interact")
	await _secs(2.0)
	Input.action_release("interact")
	_check("refill", RescueWorld.water(v) > w0 - 400.0, str(RescueWorld.water(v)))
	s.clear()
	w.rescue.scenes.clear()
	# the hose
	s = await _place("carfire")
	d = s.sp["dir"]
	v = await _wheel("fire", s.at - d * 15.0, atan2(-d.x, -d.z))
	w.player.exit_vehicle(true)
	await _secs(1.2)
	_check("on_foot", w.player.vehicle == null)
	w.rescue._near_truck()
	w.rescue._take_hose()
	_check("hose", w.rescue.hose != null)
	w.player.global_position = s.at - d * 8.0 + Vector3(0, 0.4, 0)
	Input.action_press("attack")
	out = false
	for i2 in 90:
		if i2 % 25 == 24 and w.rescue.jet.hit.distance_to(s.tasks[0]["p"]) > 2.5:          # (a passing car stopped in the way: from another side)
			var side := (s.at - w.player.global_position).slide(Vector3.UP).normalized().rotated(Vector3.UP, PI * 0.5)
			w.player.global_position = s.at + side * 7.0 + Vector3(0, 0.6, 0)
		_correct(s.tasks[0]["p"], w.player.global_position)
		await _secs(0.25)
		if s.over:
			out = true
			break
	Input.action_release("attack")
	_check("hose_out", out and s.mine > 0.5, "left %.2f, mine %.2f, hit %s, fire %s, me %s, pitch %.2f" % [s.fires(), s.mine, w.rescue.jet.hit, s.tasks[0]["p"], w.player.global_position, w.player.pitch])
	w.rescue.drop_hose()
	_check("hose_down", not w.player.hands_full)
	s.clear()
	w.rescue.scenes.clear()
	# the ladder
	s = await _place("height")
	d = s.sp["dir"]
	v = await _wheel("ladder", s.at, atan2(-d.x, -d.z))
	var high: Vector3 = (s.next_task(["ladder"], v.global_position) as Dictionary).get("p", s.at)
	for near_ in 6:          # (a wide house: the place to park may be out of the ladder's reach, a driver goes nearer)
		var gap := (high - v.global_position).slide(Vector3.UP)
		if gap.length() < 20.0:
			break
		v.global_position += gap.normalized() * minf(gap.length() - 19.0, 3.0)
		await _secs(0.3)
	await _secs(0.5)
	await _press_once("interact")
	_check("ladder_up", v.rig.aim > 0.5, w.hud.prompt_l.text)
	var ok := await _until(func() -> bool: return s.over, 25.0)
	_check("ladder_saved", ok and s.mine > 0.5, "k %.2f, left %s" % [v.rig.k, s.tasks.map(func(x: Dictionary) -> float: return x["left"])])
	w.player.exit_vehicle(true)
	await _secs(1.2)
	v.rig.aim = 1.0
	await _until(func() -> bool: return v.rig.k > 0.95, 6.0)
	w.rescue._near_truck()
	w.rescue._climb()
	await _secs(1.0)
	_check("climbed", w.player.global_position.y > v.global_position.y + 3.0, "%.1f over the lorry" % (w.player.global_position.y - v.global_position.y))
	w.rescue._climb()
	await _secs(0.8)
	_check("down_again", absf(w.player.global_position.y - v.global_position.y) < 2.0 and not w.player.dead)
	# the winch
	v = await _wheel("rescuer", s.at, atan2(-d.x, -d.z))
	var q := w.spawner.spawn("vw_passat", v.global_transform * Vector3(0, 1.2, -13.0), 0.0, Vehicle.Mode.PARKED)
	q.global_transform = Transform3D(Basis(Vector3.BACK, PI), q.global_position)
	await _secs(1.5)
	_check("on_its_roof", q.global_basis.y.y < 0.5, "%.2f" % q.global_basis.y.y)
	await _until(func() -> bool: return w.hud.prompt_l.text != "", 8.0)          # (the lorry has to stand still first)
	await _press_once("interact")
	await _secs(1.5)
	_check("winch", q.global_basis.y.y > 0.8, "%.2f %s" % [q.global_basis.y.y, w.hud.prompt_l.text])
	# the ambulance
	v = await _wheel("ambulance", s.at, atan2(-d.x, -d.z))
	Game.health = 30.0
	await _secs(0.4)
	await _press_once("interact")
	_check("aid", Game.health > 60.0, "%.0f" % Game.health)

func _order(f: String, model: String) -> Vehicle:
	var sp := {}
	for k in 8:
		sp = (w.life.city as CityLife).events._road_spot(20.0, 400.0)
		if not sp.is_empty():
			break
		w.teleport(Rescue.call_pos(Rescue.ring("block")) + Vector3(0, 0.6, 0), 0.0)
		Rescue.calls().clear()
		await _secs(0.6)
	var v := await _wheel(model, sp["pos"], atan2(-(sp["dir"] as Vector3).x, -(sp["dir"] as Vector3).z))
	await _secs(1.0)
	await _press_once("interact")
	await _secs(0.2)
	if w.rescue.work.duty.is_empty():
		_need(w.rescue.work.take(v))
	_check("order_" + f, not w.rescue.work.duty.is_empty() and w.rescue.work.duty["f"] == f, "%s | %s" % [w.hud.prompt_l.text, w.rescue.func_of(v)])
	return v

func _side(sp: Dictionary, along: float, right: float) -> Vector3:
	return (sp["pos"] as Vector3) + (sp["dir"] as Vector3) * along + (sp["right"] as Vector3) * right

func _yaw_at(sp: Dictionary) -> float:
	return atan2(-(sp["dir"] as Vector3).x, -(sp["dir"] as Vector3).z)

func _resc_build() -> void:
	_quiet()
	Game.money = 5000
	var wk := w.rescue.work
	for f: Array in [["dump", "dump"], ["mix", "mixer"], ["dig", "digger"]]:
		var v := await _order(f[0], f[1])
		if wk.duty.is_empty():
			continue
		var m0 := Game.funds()
		var sp: Dictionary = wk.duty["sp"]
		if f[0] == "dig":
			for k in 4:
				var p: Vector3 = (wk.duty["things"][k] as Node3D).global_position
				await _put(v, p - (sp["dir"] as Vector3) * 6.4, _yaw_at(sp))
				Input.action_press("interact")
				await _secs(3.9)
				Input.action_release("interact")
				if wk.duty.is_empty():
					break
				_check("dig_%d" % k, int(wk.duty["done"]) == k + 1, "%s %s" % [wk.duty["done"], w.hud.prompt_l.text])
		else:
			await _put(v, _side(sp, 1.0, 0.0), _yaw_at(sp))
			Input.action_press("interact")
			await _secs(3.6)
			Input.action_release("interact")
			_check("loaded_" + f[0], int(wk.duty["step"]) == 1 and (v.rig.full or v.rig.spin > 0.0), w.hud.prompt_l.text)
			var to: Dictionary = wk.duty["to"]
			await _put(v, _side(to, 0.0, 0.0), _yaw_at(to))
			if f[0] == "dump":
				await _press_once("interact")
				await _until(func() -> bool: return wk.duty.is_empty(), 6.0)
			else:
				Input.action_press("interact")
				await _secs(4.8)
				Input.action_release("interact")
		_check("paid_" + f[0], wk.duty.is_empty() and Game.funds() - m0 >= 500 and Special.done(f[1]) == 1, "+%d %s %s" % [Game.funds() - m0, wk.last, w.hud.prompt_l.text])
	# concrete does not wait
	var v2 := await _order("mix", "mixer")
	await _put(v2, _side(wk.duty["sp"], 1.0, 0.0), _yaw_at(wk.duty["sp"]))
	Input.action_press("interact")
	await _secs(3.6)
	Input.action_release("interact")
	wk.duty["till"] = 0.5
	await _secs(1.2)
	_check("hard", wk.duty.is_empty() and Special.done("mixer") == 1)
	# the sweeper
	var sw := await _wheel("sweeper", _side(await _straight(), -20.0, 0.0), 0.0)
	var sp2: Dictionary = _st
	await _put(sw, _side(sp2, -24.0, 0.0), _yaw_at(sp2))
	await _press_once("interact")
	_check("brushes", wk.brush, w.hud.prompt_l.text)
	Input.action_press("accelerate" if InputMap.has_action("accelerate") else "move_forward")
	for i in 40:
		await _secs(0.15)
		if sw.speed > 7.0:
			sw.linear_velocity = sw.linear_velocity.normalized() * 6.0
	Input.action_release("accelerate" if InputMap.has_action("accelerate") else "move_forward")
	_check("swept", wk.metres >= 15 and wk.earned > 15.0, "%d m, $%.0f, %s" % [wk.metres, wk.earned, sw.speed])
	var m1 := Game.funds()
	await _press_once("interact")
	_check("sweep_paid", Game.funds() > m1 and not wk.brush, "+%d" % (Game.funds() - m1))

var _st := {}
func _straight() -> Dictionary:
	_st = (w.life.city as CityLife).events._road_spot(20.0, 500.0)
	return _st

var _dbg := Vector3.ZERO
func _resc_lift() -> void:
	_quiet()
	var wk := w.rescue.work
	var v := await _order("crane", "crane")
	if not wk.duty.is_empty():
		var sp: Dictionary = wk.duty["sp"]
		var m0 := Game.funds()
		await _put(v, _side(sp, 3.4, -4.6), _yaw_at(sp))
		await _press_once("interact")
		_check("boom_up", v.rig.aim > 0.5, w.hud.prompt_l.text)
		await _until(func() -> bool: return v.rig.k > 0.98, 6.0)
		for i in 2:
			for held in [false, true]:
				var ok := false
				for t in 100:
					if wk.duty.is_empty():
						ok = true
						break
					var lorry: Vehicle = wk.duty["cars"][0]
					var goal: Vector3 = lorry.global_transform * Vector3(0, 1.0, -0.4 + i * 2.6) if held else (wk.duty["things"][i] as Node3D).global_position
					var f := v.rig.foot()
					_dbg = goal
					w.player.yaw = atan2(-(goal.x - f.x), -(goal.z - f.z))
					Input.action_press("interact")
					await _secs(0.2)
					if bool(wk.duty.get("held", false)) != held or wk.duty.is_empty():
						ok = true
						break
				_check("crane_%d_%s" % [i, "put" if held else "hook"], ok, "hook %.1f, tip %s foot %s goal %s reach %.1f/%.1f turn %.2f/%.2f, %s" % [v.rig.hook, v.rig.tip(), v.rig.foot(), _dbg, v.rig.reach, v.rig.reach_aim, v.rig.turn, v.rig.turn_aim, w.hud.prompt_l.text])
		Input.action_release("interact")
		await _secs(0.3)
		_check("paid_crane", wk.duty.is_empty() and Game.funds() > m0, "+%d %s" % [Game.funds() - m0, w.hud.prompt_l.text])
	var v2 := await _order("load", "loader")
	if wk.duty.is_empty():
		return
	var sp2: Dictionary = wk.duty["sp"]
	var m1 := Game.funds()
	for i2 in 4:
		var heap: Vector3 = (wk.duty["things"][0] as Node3D).global_position
		await _put(v2, heap - (sp2["dir"] as Vector3) * 6.6, _yaw_at(sp2))
		await _until(func() -> bool: return v2.rig.k < 0.05, 5.0)
		Input.action_press("interact")
		await _secs(1.5)
		Input.action_release("interact")
		_check("scoop_%d" % i2, v2.rig.full, "tip %.1f from the heap, %s" % [_flat(v2.rig.tip(), heap), w.hud.prompt_l.text])
		var lorry2: Vehicle = wk.duty["cars"][0]
		for again in 2:          # (a passing car may push the loader aside)
			var side := lorry2.global_transform * Vector3(-6.4, 0, 0.8)
			await _put(v2, side, lorry2.rotation.y - PI * 0.5)
			await _until(func() -> bool: return v2.rig.k > 0.95, 5.0)
			Input.action_press("interact")
			await _secs(1.5)
			Input.action_release("interact")
			if not v2.rig.full:
				break
		_check("tipped_%d" % i2, not v2.rig.full, "%s %s" % [lorry2.to_local(v2.rig.tip()), w.hud.prompt_l.text])
	_check("paid_load", wk.duty.is_empty() and Game.funds() > m1, "+%d" % (Game.funds() - m1))

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# ------------------------------------------------------------------ the city without a service of one's own, the shift, the gas
func _resc_city() -> void:
	_quiet()
	Game.money = 1000
	var s: RescueScene = await _place("carfire")
	_check("own_nothing", not Rescue.founded())
	w.teleport(s.at + (s.sp["right"] as Vector3) * 12.0 + Vector3(0, 0.6, 0), 0.0)
	var ok := await _until(func() -> bool: return s.over, 170.0)
	_check("city_helps", ok and s.result == "done" and s.mine < 0.01, "%.0f s, %s, crews %d" % [s.t, s.result, w.rescue.crews.size()])
	s.clear()
	w.rescue.scenes.clear()
	# nobody there for a long time: the car blows up
	s = await _place("carfire")
	s.t = 104.0
	await _secs(2.0)
	_check("explodes", s._boom and s.tasks.size() >= 3, "%s %d" % [s._boom, s.tasks.size()])
	s.clear()
	w.rescue.scenes.clear()
	Game.health = Game.max_health
	s = await _place("gas")
	s._bang()
	await _secs(0.5)
	_check("gas_bang", s.fires() > 1.0 and float(s.tasks[0]["left"]) <= 0.0)
	s.clear()
	w.rescue.scenes.clear()
	Game.health = Game.max_health
	# going away
	s = await _place("heart")
	var c := s.c
	w.teleport(s.at + Vector3(900, 0, 0), 0.0)
	await _secs(1.5)
	_check("left_behind", w.rescue.scenes.is_empty() and not c in Rescue.calls())
	_check("blocks_gone", w.traffic.blocks.is_empty(), str(w.traffic.blocks))
	# the shift
	w.teleport(w.jobs.start_poi("fire")["pos"], 0.0)
	await _secs(1.0)
	_check("post", not w.jobs.start_poi("fire").is_empty() and w.jobs.start("fire"))
	var J := w.jobs
	await _until(func() -> bool: return not J.task.is_empty(), 12.0)
	_check("shift_call", not J.task.is_empty() and J.task.has("call"), str(J.task.get("name")))
	if J.task.has("call"):
		await _drive(J.veh, Rescue.call_pos(J.task["call"]) + Vector3(4, 0.6, 4))
		await _secs(1.5)
		var s2: RescueScene = w.rescue.scenes.get(int(J.task["call"]["id"]))
		_check("shift_scene", s2 != null and s2.job, "%s, scenes %s, me %s, inside %s, calls %d, at %s" % [J.task.get("call"), w.rescue.scenes.keys(), w.map_pos(), w.interactions.inside != null, Rescue.calls().size(), J.task.get("name")])
		if s2 != null:
			for r in 3:
				for x: Dictionary in s2.tasks:
					if s2.open_(x):
						s2.did(x, 1.0, true)
			await _secs(1.0)
			_check("shift_paid", int(J.shift.get("done", 0)) == 1 and int(J.shift["earned"]) > 400, str(J.shift))
	J.end_job("")
	_check("shift_end", not J.active())

func hd_of(id: String) -> float:
	return float(Land.place(id)["d"]) * 0.5

func _resc_station() -> void:
	_quiet()
	_service(["pump", "ladder", "rescue", "amb"])
	var id := _have("station")
	_check("built", Land.kind_of(id) == "station" and Rescue.stations().size() == 1 and Rescue.most() == 17, str(Rescue.most()))
	_need(Rescue.buy("heli"))
	Rescue.hire_all(int(Rescue.units().back()["id"]))
	w.teleport(Land.frame(id) * Vector3(0, 0.6, 26), 0.0)
	await _secs(3.0)
	var fr := Land.frame(id)
	var out := w.rescue.bring("pump", fr * Vector3(-13.9, 0.1, -hd_of(id) + 33.0), fr.basis.get_euler().y + PI)
	await _secs(1.0)
	_check("brought", out != null and out.has_node("Name") and out.global_position.distance_to(fr.origin) < 60.0)
	var pts := w.life.points.filter(func(q: Dictionary) -> bool: return (q["pos"] as Vector3).distance_to(Land.frame(id).origin) < 80.0).map(func(q: Dictionary) -> String: return String(q["id"]).get_slice(".", String(q["id"]).get_slice_count(".") - 1))
	var miss := []
	for p: String in ["rescue", "drill", "fixmine", "office", "ride"]:
		if not pts.any(func(q: String) -> bool: return q.contains(p)):
			miss.append(p)
	_check("points", miss.is_empty(), "%s of %s" % [miss, pts])
	# the drill with the hose
	for q: Dictionary in w.life.points:
		if String(q["id"]).contains("drill"):
			w.player.global_position = (q["pos"] as Vector3) + Vector3(0, 0.4, 0)
			await _secs(0.5)
			(q["act"] as Callable).call()
			break
	_check("drill", (w.rescue.drill.get("list", []) as Array).size() == 3)
	var sk := float(Rescue.units()[0]["skill"])
	await _secs(1.0)
	_check("drill_hose", w.rescue.reel != Vector3.INF and w.player.hands_full)
	for x: Dictionary in (w.rescue.drill.get("list", []) as Array).duplicate():
		for i in 60:
			w.rescue.splash(x["p"], 0.02, true)
	await _secs(0.5)
	_check("drill_done", w.rescue.drill.is_empty() and float(Rescue.st().get("drill", 0.0)) > 0.0 and float(Rescue.units()[0]["skill"]) > sk, "%s, best %s, skill %.1f → %.1f" % [w.rescue.drill.get("list"), Rescue.st().get("drill"), sk, float(Rescue.units()[0]["skill"])])
	w.rescue.drop_hose()

func _resc_ui() -> void:
	_quiet()
	Game.money = 2000000000
	w.hud.open_phone("firm", "rescue")
	await _frames(4)
	var ph: PhoneUI = w.hud.overlay.get_child(0)
	_check("ui_start", ph.stack.size() >= 3 and ph.body.get_child_count() > 3 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
	_service(["pump", "ladder", "rescue"])
	Rescue.st()["units"][2]["men"] = 1
	for k: String in ["housefire", "trapped", "block"]:
		Rescue.ring(k)
	Rescue.dispatch(Rescue.calls()[1])
	Game.skip_hours(24.0)
	for k2: String in ["housefire", "heart", "carfire"]:
		Rescue.ring(k2)
	var f := PhoneRescue.at(ph, w)
	for p: Array in [["home", f.home], ["call_page", f.call_page.bind(int(Rescue.calls()[0]["id"]))], ["shop", f.shop], ["fleet", f.fleet], ["one", f.one.bind(int(Rescue.units()[0]["id"]))], ["look", f.look], ["special", f.special],
		["machine", f.machine.bind("fire")], ["machine", f.machine.bind("digger")]]:
		if not is_instance_valid(ph) or ph.is_queued_for_deletion() or w.hud.overlay.get_child_count() == 0:
			w.hud.open_phone("firm", "rescue")
			await _frames(4)
			ph = w.hud.overlay.get_child(0)
		ph.push(String(p[0]), Callable(PhoneRescue.at(ph, w), (p[1] as Callable).get_method()).bindv((p[1] as Callable).get_bound_arguments()))
		await _frames(4)
		_check("ui_" + String(p[0]), ph.body.get_child_count() >= 2 and _wide(ph) == "", "%d %s" % [ph.body.get_child_count(), _wide(ph)])
		for b in _pressable(ph.body).slice(0, 14):
			if is_instance_valid(b):
				(b as BaseButton).pressed.emit()
				await _frames(2)
	w.hud.close_all()
	# every machine can be ordered
	for md: String in Special.LIST:
		var e := Special.order(w, md, Color.RED, Color.WHITE, 2)
		if e != "":
			_check("order_" + md, false, e)
		await _frames(3)
	_check("collection", Special.had().size() == Special.LIST.size() and bool(Special.st()["prize"]))
	_check("kit", int(Game.owned_vehicles.back()["upgrades"]["kit"]) == 2)

func _resc_save() -> void:
	_quiet()
	Game.money = 2000000000
	Game.life.erase("rescue")
	Game.life.erase("special")
	_check("empty", not Rescue.founded() and Rescue.worth() == 0 and Rescue.book().is_empty() and Rescue.units().is_empty() and Rescue.calm() == 0.0 and Special.had().is_empty())
	Game.skip_hours(26.0)
	await _secs(0.6)
	_check("still_empty", not Rescue.founded())
	_service(["pump", "amb", "tow"])
	Rescue.co()["auto"] = true
	Special.order(w, "dump", Color.RED, Color.WHITE, 3)
	Rescue.ring("heart")
	Game.skip_hours(1.0)
	var bef := [Rescue.units().size(), Rescue.calls().size(), Rescue.worth(), Special.had().size()]
	for k: String in ["rescue", "special"]:
		Game.life[k] = JSON.parse_string(JSON.stringify(Game.life[k]))
	_check("json", bef == [Rescue.units().size(), Rescue.calls().size(), Rescue.worth(), Special.had().size()], str(bef))
	var r0 := int(Rescue.co()["runs"])
	Game.skip_hours(50.0)
	await _secs(1.0)
	_check("goes_on", int(Rescue.co()["runs"]) > r0 and (Rescue.co()["log"] as Array).size() >= 2, "%d → %d" % [r0, int(Rescue.co()["runs"])])
	_check("slot", w.try_save(3))

func _view(nm: String, from: Vector3, at: Vector3, fov := 70.0) -> void:
	w.player.visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(from, at)
	cam.fov = fov
	cam.make_current()
	await _secs(0.6)
	await _shot(nm)
	cam.queue_free()
	w.player.visible = true

func _shot_scene(k: String, types: Array, secs: float, from := Vector3(-9, 5.0, -15)) -> void:
	var s: RescueScene = await _place(k)
	if s == null:
		return
	var r: Vector3 = s.sp["right"]
	var d: Vector3 = s.sp["dir"]
	w.teleport(s.at - r * 14.0 - d * 24.0 + Vector3(0, 0.6, 0), 0.0)
	for u: Dictionary in Rescue.units():
		u["job"] = {}
		u["back"] = 0.0
	if not types.is_empty():
		for u2: Dictionary in Rescue.units():
			if String(u2["t"]) in types:
				Rescue.send(int(u2["id"]), int(s.c["id"]))
				u2["job"]["eta"] = 4.0
	await _secs(secs)
	var f := s.at + r * from.x + d * from.z + Vector3(0, from.y, 0)
	await _view("sc_" + k, f, s.at + r * 3.0 + Vector3(0, 2.0, 0), 75.0)
	s.clear()
	w.rescue.scenes.clear()

func _resc_shots() -> void:
	if OS.get_environment("ONLY") in ["scenes", "scenes2", "station", "work", "ui"]:
		await _more_shots(OS.get_environment("ONLY"))
		return
	Game.time_hours = 13.0
	var only := OS.get_environment("ONLY")
	if only in ["", "cars", "cars2"]:
		w.teleport(Land.frame("air2") * Vector3(0, 0.5, 0), 0.0)
		await _secs(2.0)
		var fr := Land.frame("air2")
		var vs := []
		var i := 0
		for m: String in ["fire", "ladder", "rescuer", "sweeper", "dump", "mixer", "crane", "loader", "digger"]:
			var v := w.spawner.spawn(m, fr * Vector3(-26 + i * 6.4, 0.8, -4), atan2(fr.basis.z.x, fr.basis.z.z) + 2.6, Vehicle.Mode.PARKED)
			vs.append(v)
			i += 1
		await _secs(1.0)
		if only != "cars2":
			await _view("front1", fr * Vector3(-19, 4.5, 14), fr * Vector3(-15, 1.0, -6))
			await _view("front2", fr * Vector3(14, 4.5, 14), fr * Vector3(12, 1.0, -6))
			await _view("back", fr * Vector3(0, 9.0, -26), fr * Vector3(0, 1.0, -4), 80.0)
		for v2: Vehicle in vs:
			v2.rig.aim = 1.0
			v2.rig.full = true
			v2.rig.spin = 2.0
		await _secs(4.0)
		await _view("work1", fr * Vector3(-19, 7.5, 19), fr * Vector3(-15, 4.0, -6), 80.0)
		await _view("work2", fr * Vector3(14, 7.5, 19), fr * Vector3(12, 4.0, -6), 80.0)

func _more_shots(what: String) -> void:
	_quiet()
	Game.time_hours = 13.0 if what != "scenes" else 18.5
	_service(["pump", "ladder", "rescue"])
	for t: String in ["amb", "tow", "heli"]:
		Rescue.st()["units"].append({"id": Rescue._id(), "t": t, "how": "new", "cond": 100.0, "men": 3, "skill": 5.0, "head": "Нина Вега", "job": {}, "runs": 0, "sum": 0.0, "saved": 0, "back": 0.0})
	match what:
		"scenes":
			await _shot_scene("housefire", ["pump", "ladder"], 21.0, Vector3(-15, 7.0, -17))
			await _shot_scene("carfire", ["pump"], 17.0)
			await _shot_scene("trapped", ["rescue", "amb"], 17.0)
		"scenes2":
			await _shot_scene("height", ["heli"], 17.0, Vector3(-14, 9.0, -20))
			await _shot_scene("pipe", [], 1.5)
			await _shot_scene("block", ["tow"], 15.0)
			await _shot_scene("gas", [], 1.0)
		"station":
			var id := _have("station")
			w.teleport(Land.frame(id) * Vector3(0, 0.6, 30), 0.0)
			await _secs(3.0)
			var i := 0
			for q: Array in FT.VIEW["station"]:
				await _view("st_%d" % i, Land.frame(id) * (q[0] as Vector3), Land.frame(id) * (q[1] as Vector3), q[2])
				i += 1
		"work":
			for f: Array in [["crane", "crane"], ["load", "loader"], ["dig", "digger"], ["dump", "dump"], ["mix", "mixer"]]:
				var v := await _order(f[0], f[1])
				var sp: Dictionary = w.rescue.work.duty["sp"]
				await _put(v, _side(sp, {"crane": 3.4, "dig": -11.0}.get(f[0], -8.0), -4.6 if f[0] == "crane" else 0.0), _yaw_at(sp))
				if f[0] in ["crane", "dig"]:
					v.rig.aim = 1.0
					await _secs(3.0)
				await _view("wk_" + f[0], _side(sp, -16.0, -10.0) + Vector3(0, 6, 0), _side(sp, 2.0, 1.0) + Vector3(0, 1.5, 0), 75.0)
				w.rescue.work.drop("")
		"ui":
			for k: String in ["housefire", "trapped", "block"]:
				Rescue.ring(k)
			Rescue.dispatch(Rescue.calls()[1])
			w.hud.open_phone("firm", "rescue")
			await _secs(0.6)
			await _shot("ui_home")
			var ph: PhoneUI = w.hud.overlay.get_child(0)
			ph.push("Спецтехника", PhoneRescue.at(ph, w).special)
			await _secs(0.4)
			await _shot("ui_special")
			ph.push("Кран", PhoneRescue.at(ph, w).machine.bind("crane"))
			await _secs(0.4)
			await _shot("ui_machine")
