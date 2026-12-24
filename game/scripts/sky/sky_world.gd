class_name SkyWorld
extends Node3D
## Private flying in the world: the VIP terminals of the five airports, the jets of the player on their stands with the
## steps down for him, a hired one with its crew, his hangar, the car park with four floors.

const NEAR := 460.0
const FAR := 640.0
const SEE := 2600.0
const PLACES := 24               # own cars in the car park
const FEE := 40                  # a day for each
const COL := Color(0.75, 0.9, 1.0)

var aw: AirWorld
var world: GameWorld
var kits := {}                   # "vip:<airport>", "hangar", "park" -> {kit, col, id, staff, lamps}
var jets := {}                   # id (-1: the hired one) -> {node, at, g, t, al, col}
var hired := {}                  # {id, t, at, g, name, hire, cond, done}
var _t := 0.0
var _task := -1
var _busy_cars := {}             # bay -> {node, rec, own}
var _want_cars := {}
var _car_col: StaticCollider
var _car_t := 0.0
var _bays: Array = []
var _bar_at := -9.0

func setup(w: AirWorld) -> void:
	aw = w
	world = w.world
	_bays = SkyBuild.bays()
	# (another game may have been played before: its colours are forgotten)
	for k: String in Air.LINES.keys():
		if k == "MY" or k.begins_with("J") and k.substr(1).is_valid_int():
			Airliner.forget(k)
			Air.LINES.erase(k)
	Wings.paint()

func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	for k: String in kits:
		_free_col(kits[k]["col"])
	for id: int in jets:
		_free_col(jets[id]["col"])
	_free_col(_car_col)

func _free_col(c: Variant) -> void:
	if c != null:
		(c as StaticCollider).free_all()
		if world != null and is_instance_valid(world.builder):
			world.builder.colliders.erase(c)

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if world == null or not world.ready_done or world.life == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		refresh()
	var p := world.player.global_position
	for k: String in kits:
		var kit: BuildKit = kits[k]["kit"]
		if float(kits[k]["d"]) > 90.0:
			continue
		for d: Dictionary in kit.doors:
			var at: Vector3 = d["at"]
			var open := Vector2(at.x - p.x, at.z - p.z).length() < float(d["r"]) + 0.6 and absf(at.y - p.y) < 4.0
			var n: Node3D = d["node"]
			var goal: Vector3 = d["open"] if open else d["shut"]
			if not n.position.is_equal_approx(goal):
				n.position = n.position.move_toward(goal, delta * 2.6)
	for id: int in jets:
		var e: Dictionary = jets[id]
		var node: Airliner = e["node"]
		var want := 1.0 if (node.global_transform * Airliner.foot(e["t"])).distance_to(p) < 34.0 and world.player.vehicle == null else 0.0
		if node.door != want:
			node.set_door(move_toward(node.door, want, delta * 0.55))
	if kits.has("park"):
		_cars(delta, p)

func refresh(now := false) -> void:
	if world == null or not world.ready_done or world.life == null:
		return
	if now and kits.has("hangar"):
		_drop("hangar")
	var p := world.player.global_position
	var built := false
	for id: String in aw.ports:
		var o: AirPort = aw.ports[id]
		var there := world.isle.ready(id)
		for k: String in ["vip:" + id, "cargo:" + id] + (["hangar", "park"] if id == "" else []):
			var x := SkyBuild.vip_x(o.a) if k.begins_with("vip") else (Air.gate_x(id, 201) if k.begins_with("cargo") else -330.0)
			var d := (o.fr * Vector3(x, 0, 40.0)).distance_to(p) if there else 1e9
			if kits.has(k):
				kits[k]["d"] = d
				if d > FAR:
					_drop(k)
			elif d < NEAR and (not built or now) and (k != "hangar" or Wings.hangar() > 0):
				_raise(k, id)
				kits[k]["d"] = d
				built = true
	_stands()
	_folk()

## what has to be there at once: the player lands or is put here
func ensure(id: String) -> void:
	for k: String in ["vip:" + id, "cargo:" + id] + (["hangar", "park"] if id == "" else []):
		if not kits.has(k) and world.isle.ready(id) and (k != "hangar" or Wings.hangar() > 0):
			_raise(k, id)
			kits[k]["d"] = 0.0

func _raise(k: String, id: String) -> void:
	var a: Dictionary = (aw.ports[id] as AirPort).a
	var col := world.builder.new_collider(self)
	var kit: BuildKit
	match k:
		"hangar": kit = SkyBuild.hangar(a, col, self)
		"park": kit = SkyBuild.car_park(a, col, self)
		_: kit = SkyBuild.cargo(a, col) if k.begins_with("cargo") else SkyBuild.vip(a, col, self)
	add_child(kit.finish(900.0))
	for q: Dictionary in kit.points:
		world.life.add_point("sky_%s_%s" % [k, q["id"]], q["pos"], float(q["r"]), q["text"], q["act"], q["on"])
		if String(q["id"]) == "leave":
			(world.life.points.back() as Dictionary)["car"] = true
	kits[k] = {"kit": kit, "col": col, "id": id, "staff": [], "lamps": false, "d": 1e9}
	if k == "park":
		_plan_cars()

func _drop(k: String) -> void:
	var e: Dictionary = kits[k]
	kits.erase(k)
	for q: Dictionary in (e["kit"] as BuildKit).points:
		world.life.remove_point("sky_%s_%s" % [k, q["id"]])
	_home(e)
	_free_col(e["col"])
	(e["kit"] as BuildKit).root.queue_free()
	if k == "park":
		for b: int in _busy_cars:
			(_busy_cars[b]["node"] as Node).queue_free()
		_busy_cars.clear()
		_want_cars.clear()
		_free_col(_car_col)
		_car_col = null

func _home(e: Dictionary) -> void:
	for q: Variant in e["staff"]:
		if is_instance_valid(q) and (q as Ped).mission_tag == "staff":
			world.peds.recycle(q)
	(e["staff"] as Array).clear()

func _folk() -> void:
	for k: String in kits:
		var e: Dictionary = kits[k]
		var d := float(e["d"])
		var kit: BuildKit = e["kit"]
		var burn := d < 150.0 and (k != "park" or world.sky.lights_on > 0.2 or d < 60.0)
		if burn != bool(e["lamps"]):
			e["lamps"] = burn
			for l: OmniLight3D in kit.lamps:
				l.visible = burn
		var near := d < 85.0 and world.interactions.inside == null and aw.flight == null
		if near and (e["staff"] as Array).is_empty():
			for q: Dictionary in kit.people.slice(0, 8 if int(Settings.ped_count()) > 25 else 5):
				(e["staff"] as Array).append(world.empire.put_person(kit.xf, q))
		elif not near and d > 110.0 and not (e["staff"] as Array).is_empty():
			_home(e)

# ------------------------------------------------------------------ the jets on their stands
func _al(id: int) -> String:
	return "MR" if id < 0 else "J%d" % id

func pose(at: String, g: int, t: String) -> Transform3D:
	return AirPath.parked((aw.ports[at] as AirPort).a, g, t)

func _stands() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position if world.interactions.inside == null else world.map_pos()
	var p := world.player.global_position
	var want := {}
	for j: Dictionary in Wings.jets():
		if Wings.jet_here(j):
			want[int(j["id"])] = j
	if not hired.is_empty():
		if bool(hired.get("done", false)) and pose(hired["at"], hired["g"], hired["t"]).origin.distance_to(p) > 260.0:
			hired = {}
		else:
			want[-1] = hired
	for id: int in want.keys():
		var j: Dictionary = want[id]
		if Wings.flying(id) or not world.isle.ready(j["at"]) or pose(j["at"], int(j.get("g", 100)), j["t"]).origin.distance_to(eye) > SEE:
			want.erase(id)
	for id: int in jets.keys():
		var e: Dictionary = jets[id]
		if not want.has(id) or String(want[id]["at"]) != String(e["at"]) or int(want[id].get("g", 100)) != int(e["g"]) or not Airliner.ready_for(e["t"], e["al"]):
			_leave(id)
	for id: int in want:
		var j: Dictionary = want[id]
		if not jets.has(id):
			if not Airliner.ready_for(j["t"], _al(id)):
				aw._prepare(j["t"], _al(id))
				continue
			var node := Airliner.create(j["t"], _al(id))
			add_child(node)
			_stand(id, node, j)
		var e: Dictionary = jets[id]
		var d := (e["node"] as Node3D).global_position.distance_to(p)
		if d < 300.0 and e["col"] == null:
			var c := world.builder.new_collider(self)
			for b: Array in Airliner.boxes(e["t"]):
				c.add_box((e["node"] as Node3D).global_transform * Transform3D(Basis(), b[0]), b[1])
			e["col"] = c
		elif d > 380.0 and e["col"] != null:
			_free_col(e["col"])
			e["col"] = null
		if d < 110.0 and _task < 0 and not Cabin._cache.has(String(e["t"]) + String(e["al"])):
			_task = WorkerThreadPool.add_task(Cabin.prepare.bind(e["t"], e["al"]), false, "cabin")
		elif _task >= 0 and WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1

func _stand(id: int, node: Airliner, j: Dictionary) -> void:
	var g := int(j.get("g", 100))
	node.global_transform = pose(j["at"], g, j["t"])
	node.spin = 0.0
	node.set_gear(1.0)
	jets[id] = {"node": node, "at": j["at"], "g": g, "t": j["t"], "al": _al(id), "col": null}
	world.life.add_point("sky_jet_%d" % id, node.global_transform * Airliner.foot(j["t"]) + Vector3(0, 0.1, 0), 2.4, _board_text.bind(id), board.bind(id), func() -> bool: return jets.has(id) and (jets[id]["node"] as Airliner).door > 0.85)

func _leave(id: int, keep := false) -> Airliner:
	var e: Dictionary = jets[id]
	jets.erase(id)
	world.life.remove_point("sky_jet_%d" % id)
	_free_col(e["col"])
	if keep:
		return e["node"]
	(e["node"] as Node).queue_free()
	return null

func rec(id: int) -> Dictionary:
	return hired if id < 0 else Wings.jet(id)

func _board_text(id: int) -> String:
	return "Подняться на борт: %s" % ("«%s»" % Lang.t(String(rec(id)["name"])) if id >= 0 else String(Air.TYPES[rec(id)["t"]]["name"]))

func board(id: int) -> void:
	if aw.flight != null or not jets.has(id) or world.interactions.busy() or world.player.dead:
		return
	if Game.wanted > 0:
		world.hud.notify("Вас ищет полиция: экипаж не пустит на борт.", 3.5, Color(1, 0.6, 0.5))
		return
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	var g := int(jets[id]["g"])
	var node := _leave(id, true)
	var fl: AirFlight = Late.of("JetFlight").new()
	fl.name = "Flight"
	aw.flight = fl
	aw.add_child(fl)
	fl.board(aw, rec(id), node, _al(id), g)

## he has got off (or was taken away from it): the aeroplane stands where it is and waits
func take_back(fl: AirFlight) -> void:
	var id: Variant = fl.jet_id
	var j := rec(id)
	if j.is_empty() or not is_instance_valid(fl.node):
		if is_instance_valid(fl.node):
			fl.node.queue_free()
		return
	if id < 0 and fl.flown:
		hired["done"] = true
	fl.node.cabin_off()
	_stand(id, fl.node, j)
	refresh()

# ------------------------------------------------------------------ the VIP terminal
func _say(who: String, t: String, secs := 5.0) -> void:
	world.hud.subtitle(who, t, COL, secs)

func _note(t: String, good := true, secs := 4.0) -> void:
	world.hud.notify(t, secs, COL if good else Color(1, 0.6, 0.5))

func _shut(act: Callable) -> Callable:
	return func() -> void:
		world.hud.close_menu()
		act.call()

func desk_text(_id: String) -> String:
	return "Стойка частной авиации"

func desk(id: String) -> void:
	if Game.wanted > 0:
		_say("Администратор", "Простите, вас ищет полиция. Мы не можем вас обслужить.")
		return
	var items := []
	for j: Dictionary in Wings.jets():
		var jid := int(j["id"])
		var nm := "«%s», %s" % [Lang.t(String(j["name"])), Air.TYPES[j["t"]]["name"]]
		if not Wings.jet_here(j):
			items.append({"text": "%s: %s" % [nm, Lang.t("возит клиентов до 18:00") if bool(j["rent"]) and Air.now() >= float(j.get("ready", 0.0)) else Lang.t("уже летит сюда") if String(j["at"]) == id else Lang.t("в пути")], "disabled": true, "act": func() -> void: pass})
		elif String(j["at"]) == id:
			items.append({"text": "%s: лимузин к самолёту" % nm, "act": _shut(ride.bind(jid))})
		else:
			items.append({"text": "%s: вызвать сюда (%s)" % [nm, Lang.t(Air.PORT_NAME[j["at"]])], "price": Wings.fuel(j["t"], j["at"], id), "act": _shut(_call.bind(jid, id))})
	if not hired.is_empty() and String(hired["at"]) == id and not bool(hired.get("done", false)):
		items.append({"text": "Заказанный %s: лимузин к самолёту" % Air.TYPES[hired["t"]]["name"], "act": _shut(ride.bind(-1))})
	items.append({"text": "Заказать самолёт с экипажем", "act": _shut(charter.bind(id))})
	var t := Air.next_ticket(id)
	if not t.is_empty() and String(t["state"]) in ["paid", "checked"]:
		items.append({"text": "Рейс %s в %s: пройти здесь, без очередей" % [t["no"], Air.clock(float(t["t0"]) + Air.late_of(t))], "price": 0 if String(t["cls"]) == "first" else VIP, "act": _shut(vip_flight.bind(id))})
	items.append({"text": "Подождать один час", "act": _shut(func() -> void: (aw.ports[id] as AirPort).wait(1.0))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Частная авиация: %s" % Lang.t(Air.PORT_NAME[id]), items)

const VIP := 350

func _call(jid: int, id: String) -> void:
	var e := Wings.call_jet(jid, id)
	_note(e if e != "" else "Самолёт вылетел к вам и скоро будет на стоянке.", e == "")

## a hired aeroplane: which one, from this airport
func charter(id: String) -> void:
	var items := []
	for t: String in Air.JET_ORDER:
		var sp: Dictionary = Air.TYPES[t]
		var least := 1 << 40
		for p: String in Air.PORTS:
			if p != id:
				least = mini(least, Wings.hire_price(t, id, p))
		items.append({"text": "%s — %s (рейс от $%s)" % [sp["name"], Lang.t(String(sp["text"])), Life.fmt(least)], "act": _shut(order.bind(t, id))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Самолёт с экипажем", items)

func order(t: String, id: String) -> bool:
	if Wings.flying(-1):
		return false
	if jets.has(-1):
		_leave(-1)
	hired = {}
	var g := Wings.free_stand(id)
	if g < 0:
		_note("Все стоянки заняты.", false)
		return false
	hired = {"id": -1, "t": t, "at": id, "g": g, "name": Air.TYPES[t]["name"], "hire": true, "cond": 100.0, "done": false}
	refresh()
	_say("Администратор", "Ваш %s ждёт на стоянке V%d. Маршрут скажете командиру, оплата при вылете." % [Air.TYPES[t]["name"], g - 99], 6.0)
	return true

## the limousine: to the steps of the aeroplane
func ride(id: int) -> void:
	if world.interactions.busy() or aw.flight != null:
		return
	var j := rec(id)
	if j.is_empty():
		return
	world.interactions.set_busy(true)
	await world.hud.fade(1.0, 0.4)
	Audio.play("car_door" if Audio.sounds.has("car_door") else "pickup", -6.0)
	var xf := pose(j["at"], int(j["g"]), j["t"])
	world.teleport(xf * (Airliner.foot(j["t"]) + Vector3(-2.6, 0.1, 0.4)), -PI * 0.5)
	var t0 := Time.get_ticks_msec()
	while not jets.has(id) and Time.get_ticks_msec() - t0 < 4000:
		refresh()
		await get_tree().process_frame
	if jets.has(id):
		(jets[id]["node"] as Airliner).set_door(1.0)
	await world.hud.fade(0.0, 0.4)
	world.interactions.set_busy(false)

## a flight of an airline without the hall: checked in here, driven to the aeroplane when it is time
func vip_flight(id: String) -> void:
	var t := Air.next_ticket(id)
	if t.is_empty() or world.interactions.busy() or aw.flight != null:
		return
	var dep := float(t["t0"]) + Air.late_of(t)
	if Air.now() < dep - Air.BOARD:
		world.hud.open_menu("Посадка начнётся в %s" % Air.clock(dep - Air.BOARD), [
			{"text": "Подождать до посадки (%s)" % PhoneData.time_text(dep - Air.BOARD - Air.now()), "act": _shut(_vip_wait.bind(id, dep - Air.BOARD - Air.now() + 0.01))},
			{"text": "Отдохнуть в VIP-терминале", "act": func() -> void: world.hud.close_menu()}])
		return
	if Game.weapons.size() > int(Game.weapons.has("fists")):
		Air.pack(t)
		world.player._update_weapon_mesh()
		_note("Оружие сдано в багаж.")
	if String(t["cls"]) != "first" and not bool(t.get("vip", false)):
		if not Game.spend(VIP, "VIP-терминал"):
			return
		t["vip"] = true
	t["state"] = "checked"
	world.interactions.set_busy(true)
	await world.hud.fade(1.0, 0.4)
	aw.expected = String(t["key"])
	world.player.global_position = (aw.ports[id] as AirPort).fr * (AirWorld.door_at(Air.gate_x(id, int(t["g0"])), t["type"]) + Vector3(0.3, 0, 0))
	aw.refresh()
	Cabin.prepare(String(t["type"]), String(t["al"]))
	aw.start(t)
	await world.hud.fade(0.0, 0.4)
	world.interactions.set_busy(false)

func _vip_wait(id: String, h: float) -> void:
	await (aw.ports[id] as AirPort).wait(h)
	vip_flight(id)

func shop(id: String) -> void:
	var items := []
	for t: String in Air.JET_ORDER:
		var sp: Dictionary = Air.TYPES[t]
		for how: String in ["new", "used"]:
			items.append({"text": "%s, %s — %s" % [sp["name"], Lang.t(String(Wings.HOW[how]) if how == "new" else "с пробегом"), Lang.t(String(sp["text"]))], "price": Wings.jet_price(t, how), "act": _shut(_buy.bind(t, how, id))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Салон деловой авиации", items)

func _buy(t: String, how: String, id: String) -> void:
	var e := Wings.buy_jet(t, how, id)
	if e != "":
		_note(e, false)
		return
	world.hud.big_message("САМОЛЁТ КУПЛЕН", Color(1.0, 0.85, 0.45), 3.5)
	Audio.play("cash", -2.0)
	refresh()

func rest(id: String) -> void:
	var items := []
	for h: float in [1.0, 3.0]:
		items.append({"text": "Подождать один час" if h == 1.0 else "Подремать три часа", "act": _shut(func() -> void:
			await (aw.ports[id] as AirPort).wait(h)
			Game.heal(12.0 * h))})
	items.append({"text": "Встать", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Диваны у окна", items)

func bar(_id: String) -> void:
	world.player.play_emote("eat", 2.0)
	Audio.play("pickup", -6.0)
	if absf(Air.now() - _bar_at) < 0.5:
		_say("Бармен", "Ещё кофе? Конечно.")
		return
	_bar_at = Air.now()
	_note("Завтрак от шефа и свежий сок: +%d здоровья" % Game.heal(45.0))

# ------------------------------------------------------------------ the hangar
func office() -> void:
	world.hud.open_phone("firm", "sky")

func service() -> void:
	var items := []
	for j: Dictionary in Wings.jets():
		var jid := int(j["id"])
		items.append({"text": "«%s», %s: состояние %d %%" % [Lang.t(String(j["name"])), Air.TYPES[j["t"]]["name"], int(j["cond"])], "price": Wings.jet_fix_cost(j), "disabled": Wings.jet_fix_cost(j) <= 0, "act": _shut(func() -> void:
			var e := Wings.jet_fix(jid)
			_note(e if e != "" else "Самолёт обслужен: как новый.", e == ""))})
	for u: Dictionary in Wings.fleet():
		var uid := int(u["id"])
		if Wings.fix_cost(u) > 0:
			items.append({"text": "%s, %s: состояние %d %%" % [Air.TYPES[u["t"]]["name"], Lang.t("авиакомпания"), int(u["cond"])], "price": Wings.fix_cost(u), "act": _shut(func() -> void:
				var e := Wings.fix(uid)
				_note(e if e != "" else "Самолёт обслужен: как новый.", e == ""))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Механики", items)

# ------------------------------------------------------------------ the car park
static func own_cars() -> Array:
	return Game.owned_vehicles.filter(func(r: Dictionary) -> bool: return String(r.get("garage", "")) == "airport")

## strangers' cars stand there too, others every day; the own ones on the first floor up
func _plan_cars() -> void:
	_want_cars.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.day * 977 + 5
	var few: Array = []
	for i in 9:
		few.append(VehicleCatalog.TRAFFIC_COMMON[rng.randi() % VehicleCatalog.TRAFFIC_COMMON.size()])
	var cols := ["e8e8ea", "15161a", "8d939c", "9b1c1c", "1f3f77", "3a4a3a", "c9b48a", "5b6570"]
	var first := 0
	while first < _bays.size() and int(_bays[first][0]) < 1:
		first += 1
	var n := 0
	for r: Dictionary in own_cars():
		_want_cars[first + n] = {"rec": r, "own": true}
		n += 1
	for i in 34 if not Settings.is_lowend() else 20:
		var b := rng.randi() % _bays.size()
		if b >= first and b < first + PLACES or _want_cars.has(b):
			continue
		_want_cars[b] = {"rec": {"model": few[rng.randi() % few.size()], "color": cols[rng.randi() % cols.size()], "id": -b - 2}, "own": false}
	for b: int in _busy_cars.keys():
		if not _want_cars.has(b) or JSON.stringify(_want_cars[b]["rec"]["id"]) != JSON.stringify(_busy_cars[b]["rec"]["id"]):
			(_busy_cars[b]["node"] as Node).queue_free()
			_busy_cars.erase(b)
	var board_: Label3D = (kits["park"]["kit"] as BuildKit).get_meta("board")
	board_.text = "СВОБОДНО МЕСТ: %d" % (_bays.size() - _want_cars.size() - int(_bays.size() * 0.45 * sin(clampf((Game.time_hours - 5.0) / 18.0, 0.0, 1.0) * PI)))
	_solid_cars()

func _solid_cars() -> void:
	_free_col(_car_col)
	_car_col = null
	if _busy_cars.is_empty():
		return
	var fr: Transform3D = (kits["park"]["kit"] as BuildKit).xf
	_car_col = world.builder.new_collider(self)
	for b: int in _busy_cars:
		var sz: Vector3 = VehicleCatalog.build(String(_busy_cars[b]["rec"]["model"]))["size"]
		_car_col.add_box(fr * Transform3D(Basis(Vector3.UP, float(_bays[b][2])), (_bays[b][1] as Vector3) + Vector3(0, sz.y * 0.5 + 0.1, 0)), sz)

## one after the other, the nearest first
func _cars(delta: float, p: Vector3) -> void:
	_car_t -= delta
	if _car_t > 0.0 or float(kits["park"]["d"]) > 170.0 or _busy_cars.size() >= _want_cars.size():
		return
	_car_t = 0.12
	var fr: Transform3D = (kits["park"]["kit"] as BuildKit).xf
	var best := -1
	var bd := 1e9
	for b: int in _want_cars:
		if not _busy_cars.has(b):
			var d := (fr * (_bays[b][1] as Vector3)).distance_squared_to(p)
			if d < bd:
				bd = d
				best = b
	var n := EmpireWorld.car_node(_want_cars[best]["rec"], not bool(_want_cars[best]["own"]))
	add_child(n)
	n.global_transform = fr * Transform3D(Basis(Vector3.UP, float(_bays[best][2])), _bays[best][1])
	_busy_cars[best] = {"node": n, "rec": _want_cars[best]["rec"]}
	if _busy_cars.size() == _want_cars.size() or _busy_cars.size() % 6 == 0:
		_solid_cars()

func park_text() -> String:
	var v := world.player.vehicle
	if v == null or not v.kind in ["car", "bike"] or v.has_meta("mission") or v.has_meta("job"):
		return ""
	return "Оставить машину на парковке: $%d в день (занято %d из %d)" % [FEE, own_cars().size(), PLACES]

func park_car() -> void:
	var v := world.player.vehicle
	if park_text() == "":
		return
	if own_cars().size() >= PLACES:
		_note("Ваши места на парковке заняты.", false)
		return
	if v.owned_id < 0:
		_note("Парковка только для ваших машин: чужую сначала сделайте своей.", false)
		return
	world.spawner.save_owned_state()
	var r := Game.get_owned_vehicle(v.owned_id)
	r.erase("place")
	r["garage"] = "airport"
	world.player.exit_vehicle(true)
	world.spawner.owned_spawned.erase(v.owned_id)
	v.queue_free()
	_plan_cars()
	_note("Машина на парковке аэропорта. Забрать её можно у будки на въезде.")

func park_take() -> void:
	var l := own_cars()
	if l.is_empty():
		_note("Ваших машин здесь нет. Приезжайте: место стоит $%d в день." % FEE)
		return
	var items := []
	for r: Dictionary in l:
		items.append({"text": CarMarket.title(r), "act": _shut(take_car.bind(int(r["id"])))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Парковка аэропорта", items)

func take_car(id: int) -> Vehicle:
	var r := Game.get_owned_vehicle(id)
	if r.is_empty():
		return null
	r["garage"] = ""
	var fr: Transform3D = (kits["park"]["kit"] as BuildKit).xf
	var v := world.spawner.spawn_owned(id, fr * Vector3(38.4, 0.6, -9.0), fr.basis.get_euler().y)
	_plan_cars()
	_note("Машина подана к въезду. Счастливого пути!")
	return v

## the cars pay every day
static func daily() -> void:
	var n := own_cars().size()
	if n > 0:
		Game.charge(n * FEE, "Парковка аэропорта")
