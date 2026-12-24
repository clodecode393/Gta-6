class_name RescueWorld
extends Node3D
## The rescue services in the world: a call near the player becomes a scene in the street, crews drive there; what the
## player does with a fire engine, a hose, a ladder, a winch; the orders for building and municipal machines.

const SEE := 240.0
const FAR := 330.0
const TANK := 5000.0
const FLOW := 42.0                 # litres a second
const COL := Color(1.0, 0.55, 0.35)

var world: GameWorld
var rng := RandomNumberGenerator.new()
var scenes := {}                  # call id -> RescueScene
var crews: Array = []
var birds: Array = []             # {node, rotor, tail, t, scene, unit}
var jet: WaterJet = null
var hose: Vehicle = null          # the engine whose hose the player holds
var reel := Vector3.INF           # … or a reel on the wall of the station
var work: MachineWork
var last := {}                    # {kind, pay, own, mine} of the call closed last
var _t := 0.0
var _say := ""
var _say_n := 0
var _city := {}                   # call id -> seconds without anybody
var _up: Vehicle = null           # whose ladder the player climbed
var _aid_day := {}
var _hold := 0.0

func setup(w: GameWorld) -> void:
	world = w
	rng.randomize()
	Rescue._gen = null
	Rescue._last = 0.0
	for c: Dictionary in Rescue.calls():
		c["real"] = false
	work = MachineWork.new()
	work.name = "Work"
	add_child(work)
	work.setup(w)
	w.life.add_point("hose", Vector3(0, -900, 0), 2.4, _hose_text, _take_hose, func() -> bool: return hose == null and world.player.vehicle == null)
	w.life.add_point("climb", Vector3(0, -900, 0), 2.4, func() -> String: return "Подняться по лестнице" if _up == null else "Спуститься по лестнице", _climb, func() -> bool: return world.player.vehicle == null)

func _point_at(id: String, p: Vector3) -> void:
	for q: Dictionary in world.life.points:
		if String(q["id"]) == id:
			q["pos"] = p

func _physics_process(delta: float) -> void:
	if world == null or not world.ready_done or world.player == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		if Rescue.has():
			Rescue.advance()
		refresh()
		_near_truck()
	_fly(delta)
	_hands(delta)
	_drill(delta)

func _process(_d: float) -> void:
	if _say_n > 0:
		_say_n -= 1
		world.hud.prompt_l.text = _say
		if _say_n == 0:
			world.hud.prompt_l.text = ""

func say(text: String) -> void:
	_say = text
	_say_n = 3

func bar(text: String, f: float) -> void:
	var k := clampi(int(f * 14.0), 0, 14)
	say("%s   %s%s" % [text, "█".repeat(k), "░".repeat(14 - k)])

# ------------------------------------------------------------------ calls near the player
func calm() -> bool:
	return world.missions.active == null and Game.wanted == 0 and not world.player.dead and not world.respawning and not Law.jailed() and world.interactions.inside == null and world.player.train_car == null

func refresh() -> void:
	var me := world.map_pos()
	for id: int in scenes.keys():
		var s: RescueScene = scenes[id]
		if not is_instance_valid(s):
			scenes.erase(id)
			continue
		if s.over:
			if (s.t > 0.0 and s.at.distance_to(me) > 150.0) or s.get_meta("closed", 0.0) + 40.0 < Rescue.now():
				s.clear()
				scenes.erase(id)
			continue
		if s.at.distance_to(me) > FAR or s.t > 600.0:
			s.leave()
			if not Rescue.founded() or s.t > 600.0:
				Rescue.calls().erase(s.c)
			s.clear()
			scenes.erase(id)
			continue
		_answer(s)
	if world.interactions.inside == null and world.player.train_car == null:
		for c: Dictionary in Rescue.calls():
			if not bool(c["real"]) and not scenes.has(int(c["id"])) and Rescue.call_pos(c).distance_to(me) < SEE and scenes.size() < 2 and absf(me.y - float(c["y"])) < 60.0:
				_place(c)
	crews = crews.filter(func(x: Variant) -> bool: return is_instance_valid(x) and not (x as Node).is_queued_for_deletion())

func _place(c: Dictionary) -> RescueScene:
	var s := RescueScene.new()
	s.name = "Call%d" % int(c["id"])
	add_child(s)
	s.setup(world, c)
	scenes[int(c["id"])] = s
	return s

## something happens near the player: {} or the call. `lo`, `hi`: metres
func incident(kind := "", lo := 60.0, hi := 170.0) -> Dictionary:
	if kind == "":
		kind = Rescue.ORDER[rng.randi() % Rescue.ORDER.size()]
	var c := Rescue.ring(kind, world.map_pos(), lo, hi)
	if c.is_empty():
		return {}
	if hi <= SEE and world.interactions.inside == null:
		_place(c)
	if Rescue.founded() and bool(Rescue.co()["auto"]):
		Rescue.dispatch(c)
	return c

## crews for a scene: the player's own, when they are due; the city's when nobody else comes
func _answer(s: RescueScene) -> void:
	var c := s.c
	for u: Dictionary in Rescue.sent(c):
		var j: Dictionary = u["job"]
		if bool(j.get("here", false)) or String(j["ph"]) != "go" or Rescue.now() < float(j["t0"]) + float(j["eta"]) - 14.0:
			continue
		j["here"] = true
		if String(u["t"]) == "heli":
			_bird(s, u)
		else:
			_send(s, u["t"], u)
	var need := Rescue.missing(c) if Rescue.founded() else (Rescue.needs(c) as Dictionary).duplicate()
	var wait := float(_city.get(int(c["id"]), 0.0)) + 0.4
	_city[int(c["id"])] = wait
	if s.job and s.t < 240.0 or wait < (45.0 if not Rescue.founded() else 100.0):
		return
	# (a fire that spread to a car needs an engine too)
	if s.fires() > 0.0 and not need.has("pump"):
		need["pump"] = 1
	for t: String in need:
		if s.has_later([t]) and not crews.any(func(x: ServiceUnit) -> bool: return x.kind == t and x.scene == s):
			_send(s, t, {})

func _send(s: RescueScene, type: String, u: Dictionary) -> ServiceUnit:
	var x: ServiceUnit = Late.of("RescueCrew").new()
	add_child(x)
	if x.begin(s, type, u) != "":
		x.queue_free()
		if not u.is_empty():
			(u["job"] as Dictionary).erase("here")
		return null
	crews.append(x)
	return x

func closed(s: RescueScene, me: float) -> void:
	s.set_meta("closed", Rescue.now())
	_city.erase(int(s.c["id"]))
	last = {"kind": s.kind, "pay": int(s.pay.get("pay", 0)), "own": int(s.pay.get("own", 0)), "mine": me}
	if s.at.distance_to(world.map_pos()) > 160.0:
		return
	var nm := Lang.t(String(Rescue.KINDS[s.kind]["name"]))
	if me > 0.0:
		var n := Rescue.saves(s.c)
		s.events().helped(3 + n * 2, 60 + 40 * n)
		Progress.count("rescues")
		world.hud.big_message("Спасено!" if n > 0 else "Справились!", Color(0.6, 1.0, 0.7), 2.5)
	if int(last["own"]) > 0:
		world.hud.notify("%s: %s $%s" % [nm, Lang.t("премия города"), Life.fmt(int(last["own"]))], 5.0, UIStyle.MONEY)
	elif int(last["pay"]) > 0:
		world.hud.notify("%s: %s $%s" % [nm, Lang.t("ваша служба справилась"), Life.fmt(int(last["pay"]))], 5.0, UIStyle.MONEY)
	elif me <= 0.0:
		world.hud.notify("%s: %s" % [nm, Lang.t("спасатели справились")], 3.5, Color(0.7, 0.95, 0.8))

func markers() -> Array:
	var out := []
	var me := world.map_pos()
	for s: RescueScene in scenes.values():
		if is_instance_valid(s) and not s.over:
			out.append([s.at, COL, String(Rescue.KINDS[s.kind]["icon"]) if s.kind != "carfire" and s.kind != "housefire" else "!", Rescue.KINDS[s.kind]["name"]])
			if s.at.distance_to(me) < 70.0:
				for x: Dictionary in s.tasks:
					if s.open_(x):
						out.append([x["p"], RescueScene.MARK[x["k"]], "▲" if String(x["k"]) == "ladder" else "●", RescueScene.SAY[x["k"]]])
	if Rescue.founded():
		for c: Dictionary in Rescue.calls():
			if not scenes.has(int(c["id"])):
				out.append([Rescue.call_pos(c), COL, "!", Rescue.KINDS[c["k"]]["name"]])
	return out + work.markers()

func scene_at(p: Vector3, r: float) -> RescueScene:
	for s: RescueScene in scenes.values():
		if is_instance_valid(s) and not s.over and s.at.distance_to(p) < r:
			return s
	return null

## is one of these vehicles standing near there?
func truck_near(p: Vector3, models: Array, r: float) -> bool:
	for v in get_tree().get_nodes_in_group("vehicles"):
		if (v as Vehicle).model_id in models and (v as Vehicle).health > 0.0 and (v as Vehicle).global_position.distance_to(p) < r:
			return true
	return false

# ------------------------------------------------------------------ the drill on the station
var drill := {}                   # {t, list: [{p, left, node}]}

func drill_start(at: Array) -> void:
	if not drill.is_empty() or not calm():
		return
	drill = {"t": 0.0, "list": []}
	for p: Vector3 in at:
		var s := RescueScene.new()       # (only its flames are wanted)
		s.world = world
		s.over = true
		add_child(s)
		(drill["list"] as Array).append({"p": p, "left": 1.0, "node": s.blaze(p, 0.8), "host": s})
	take_reel(world.player.global_position)
	world.hud.notify("Рукав в руках: потушите три очага как можно быстрее!", 4.0, COL)

func _drill(delta: float) -> void:
	if drill.is_empty():
		return
	drill["t"] = float(drill["t"]) + delta
	var left := 0
	for x: Dictionary in drill["list"]:
		if float(x["left"]) > 0.0:
			left += 1
			var s := lerpf(0.4, 1.0, float(x["left"]))
			(x["node"] as Node3D).scale = Vector3(s, s, s)
		else:
			(x["node"].get_node("Fire") as GPUParticles3D).emitting = false
	var t := float(drill["t"])
	world.hud.set_objective("Очагов: %d • %.1f с" % [left, t])
	var far := world.player.global_position.distance_to((drill["list"] as Array)[0]["p"]) > 70.0
	if left > 0 and t < 120.0 and not far:
		return
	world.hud.set_objective("")
	for x2: Dictionary in drill["list"]:
		(x2["host"] as Node).queue_free()
	drill = {}
	if reel != Vector3.INF:
		drop_hose()
	if left > 0:
		world.hud.notify("Учения не окончены.", 3.0)
		return
	var best := float(Rescue.st().get("drill", 0.0))
	var rec := best <= 0.0 or t < best
	if rec:
		Rescue.st()["drill"] = snappedf(t, 0.1)
	if int(Rescue.st().get("drill_day", -1)) != Game.day:
		Rescue.st()["drill_day"] = Game.day
		for u: Dictionary in Rescue.units():
			if int(u["men"]) > 0:
				u["skill"] = minf(float(u["skill"]) + 3.0, 100.0)
		Progress.add_xp(60, "help")
	world.hud.big_message(("Рекорд: %.1f с" if rec else "Учения пройдены: %.1f с") % t, Color(0.6, 1.0, 0.7), 3.0)

## the player drives one of his own service vehicles himself: a real one is brought out into the yard
func take_out(p: Vector3, yaw: float) -> void:
	var items := []
	var seen := {}
	for u: Dictionary in Rescue.units():
		if seen.has(u["t"]) or String(u["t"]) == "heli" or not Rescue.idle(u):
			continue
		seen[u["t"]] = true
		var t := String(u["t"])
		items.append({"text": String(Rescue.TYPES[t]["name"]), "act": func() -> void: bring(t, p, yaw)})
	if items.is_empty():
		world.hud.notify("Свободных машин нет.", 2.5)
		return
	world.hud.open_menu("На какой машине поедете?", items)

func bring(t: String, p: Vector3, yaw: float) -> Vehicle:
	world.hud.close_menu()
	for n in get_tree().get_nodes_in_group("vehicles"):
		if (n as Node3D).global_position.distance_to(p) < 6.0:
			if (n as Vehicle).has_meta("mine_out") and world.player.vehicle != n:
				(n as Node).queue_free()
			else:
				world.hud.notify("Место занято: отгоните машину.", 2.5)
				return null
	var v := world.spawner.spawn(String(Rescue.TYPES[t]["model"]), p + Vector3(0, 0.4, 0), yaw, Vehicle.Mode.PARKED)
	Late.of("RescueCrew").dress(v)
	v.refuel_full()
	v.set_meta("free", true)
	v.set_meta("mine_out", true)
	world.spawner.track_loose(v)
	return v

# ------------------------------------------------------------------ the helicopter comes from above
func _bird(s: RescueScene, u: Dictionary) -> void:
	var look := "%s|%s|%s" % [Rescue.co()["body"], Rescue.co()["line"], Rescue.co()["name"]]
	var b: Dictionary = world.air.heli._make("h145", look, false)
	(b["node"] as Node).reparent(self)
	b["scene"] = s
	b["unit"] = u
	b["age"] = 0.0
	b["from"] = s.at + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * 220.0 + Vector3(0, 90, 0)
	(b["node"] as Node3D).global_position = b["from"]
	b["snd"] = Audio.make_emitter(b["node"], "engine_heli", 2.0, 260.0)
	if b["snd"] != null:
		(b["snd"] as AudioStreamPlayer3D).play()
	var man := world.peds.spawn_npc(s.at, ServiceHub.look_for("rescuer", rng), "service")
	man.play("jump")
	man.state = Ped.S.IDLE
	man.timer = 1e9
	b["man"] = man
	birds.append(b)

func _fly(delta: float) -> void:
	for b: Dictionary in birds.duplicate():
		var n: Node3D = b["node"]
		b["age"] = float(b["age"]) + delta
		(b["rotor"] as Node3D).rotate_y(delta * 38.0)
		(b["tail_rotor"] as Node3D).rotate_x(delta * 50.0)
		var s: Variant = b["scene"]
		var there: bool = is_instance_valid(s) and not (s as RescueScene).over
		var x: Dictionary = (s as RescueScene).next_task(["heli"], (s as RescueScene).at) if there else {}
		var goal: Vector3 = (x["p"] as Vector3) + Vector3(0, 24.0, 0) if not x.is_empty() else (Vector3((s as RescueScene).at) + Vector3(0, 34.0, 0) if there and (s as RescueScene).has_later(["heli"]) else Vector3(b["from"]))
		var d := goal - n.global_position
		var v := minf(d.length() * 0.7, 32.0)
		if d.length() > 0.2:
			n.global_position += d.normalized() * v * delta
		var flat := Vector3(d.x, 0, d.z)
		if flat.length() > 6.0:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-flat.x, -flat.z), clampf(delta * 1.6, 0.0, 1.0))
		n.rotation.x = lerpf(n.rotation.x, -clampf(flat.length() * 0.02, 0.0, 0.25), clampf(delta * 2.0, 0.0, 1.0))
		var down := 0.0
		if not x.is_empty() and flat.length() < 1.6 and absf(d.y) < 2.0:
			if String((b["unit"]["job"] as Dictionary).get("ph", "")) == "go":
				Rescue.arrive(b["unit"], (s as RescueScene).c)
			b["low"] = minf(float(b.get("low", 0.0)) + delta * 0.25, 1.0)
			down = float(b["low"])
			if down >= 1.0:
				(s as RescueScene).did(x, 0.2 * (0.75 + float(b["unit"]["skill"]) / 160.0) * delta, false)
		else:
			b["low"] = maxf(float(b.get("low", 0.0)) - delta * 0.4, 0.0)
			down = float(b["low"])
		var man: Variant = b["man"]
		if is_instance_valid(man) and world.peds.peds.has(man):
			(man as Ped).visible = down > 0.02
			(man as Ped).global_position = n.global_position + Vector3(0, -1.0 - 21.5 * down, 0)
			_rope(b, n.global_position, (man as Ped).global_position + Vector3(0, 1.5, 0), down > 0.02)
		if not there and n.global_position.distance_to(b["from"]) < 12.0 or float(b["age"]) > 260.0:
			if is_instance_valid(man) and world.peds.peds.has(man):
				world.peds.recycle(man)
			n.queue_free()
			birds.erase(b)

func _rope(b: Dictionary, p: Vector3, q: Vector3, on: bool) -> void:
	if not b.has("rope"):
		var mi := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.025
		cy.bottom_radius = 0.025
		cy.height = 1.0
		cy.radial_segments = 6
		mi.mesh = cy
		mi.top_level = true
		(b["node"] as Node).add_child(mi)
		b["rope"] = mi
	var r: MeshInstance3D = b["rope"]
	r.visible = on
	r.global_transform = Transform3D(Basis().scaled(Vector3(1, maxf(p.y - q.y, 0.1), 1)), Vector3(q.x, (p.y + q.y) * 0.5, q.z))

# ------------------------------------------------------------------ water: cannon and hose
static func water(v: Vehicle) -> float:
	return float(v.get_meta("water", TANK * tank_k(v)))

## the kit of a machine built to order: its tank, pump and hydraulics are better
static func kit(v: Vehicle) -> int:
	return clampi(int(v.upgrades.get("kit", 0)), 0, 3)

static func tank_k(v: Vehicle) -> float:
	return 1.0 + 0.4 * kit(v)

func _near_truck() -> void:
	var pl := world.player
	var best: Vehicle = null
	var bd := 9.0
	var lad: Vehicle = null
	for v in get_tree().get_nodes_in_group("vehicles"):
		var q := v as Vehicle
		if q.health <= 0.0 or q.rig == null:
			continue
		var d := q.global_position.distance_to(pl.global_position)
		if q.model_id == "fire" and d < bd and absf(q.speed) < 1.0:
			bd = d
			best = q
		if q.model_id == "ladder" and d < 40.0 and q.rig.k > 0.9 and _up == null:
			lad = q
	_point_at("hose", best.global_transform * Vector3(0, 0.3, float(best.spec["len"]) * 0.5 + 0.9) if best != null else Vector3(0, -900, 0))
	if best != null:
		_near = best
	if _up != null and (not is_instance_valid(_up) or _up.rig.k < 0.5):
		_up = null
	if _up == null:
		_climb_v = lad
		_point_at("climb", lad.global_transform * Vector3(0, 0.2, float(lad.spec["len"]) * 0.5 + 0.9) if lad != null else Vector3(0, -900, 0))

var _near: Vehicle = null
var _climb_v: Vehicle = null

func _hose_text() -> String:
	return "Взять пожарный рукав (вода: %d л)" % int(water(_near)) if is_instance_valid(_near) else ""

func _take_hose() -> void:
	if not is_instance_valid(_near):
		return
	hose = _near
	world.player.hands_full = true
	world.player._update_weapon_mesh()
	world.hud.notify("Рукав в руках: наводите камерой, [%s] — вода, [%s] — положить." % [Settings.binding_text("attack"), Settings.binding_text("reload")], 5.0)

func take_reel(p: Vector3) -> void:
	hose = null
	reel = p
	world.player.hands_full = true
	world.player._update_weapon_mesh()

func drop_hose() -> void:
	hose = null
	reel = Vector3.INF
	world.player.hands_full = false
	world.player._update_weapon_mesh()
	world.player.work_anim = ""
	_off()

func _off() -> void:
	if jet != null:
		jet.stop()

func _spray(from: Vector3, dir: Vector3, delta: float, v: Vehicle, k: float) -> void:
	if jet == null:
		jet = WaterJet.make(world, 27.0, 1.0)
	var left := water(v) if v != null else 1.0
	if left <= 0.0:
		_off()
		say("Вода кончилась: встаньте у гидранта на улице или у воды")
		return
	var skip := [world.player.get_rid()]
	if v != null:
		v.set_meta("water", maxf(left - FLOW * k * delta, 0.0))
		skip.append(v.get_rid())
	var hit := jet.update(from, dir, delta, skip)
	splash(hit, delta * 0.3 * k * (1.0 + 0.25 * (kit(v) if v != null else 0)), true)

## what water does where it falls
func splash(p: Vector3, amount: float, by_me: bool) -> void:
	for s: RescueScene in scenes.values():
		if is_instance_valid(s) and not s.over:
			s.wet(p, amount, by_me)
	for x: Dictionary in drill.get("list", []):
		if (x["p"] as Vector3).distance_to(p) < 3.0:
			x["left"] = float(x["left"]) - amount * 1.4
	for f: Dictionary in world.projectiles.fires:
		if (f["pos"] as Vector3).distance_to(p) < 4.0:
			f["t"] = float(f["t"]) - amount * 12.0
	for v in get_tree().get_nodes_in_group("vehicles"):
		var q := v as Vehicle
		if q.global_position.distance_to(p) < 3.5:
			if q.fire != null:
				(q.fire as GPUParticles3D).emitting = false
	for pd: Ped in world.peds.peds:
		if pd.mission_tag == "" and pd.is_alive() and pd.state != Ped.S.FLEE and pd.global_position.distance_to(p) < 1.6:
			pd.state = Ped.S.FLEE
			pd.threat = world.player.global_position
			pd.timer = 4.0

# ------------------------------------------------------------------ what the player does
func func_of(v: Vehicle) -> String:
	return "" if v == null else String(v.spec.get("func", {"ambulance": "aid"}.get(v.model_id, "")))

func _hands(delta: float) -> void:
	var pl := world.player
	var v: Vehicle = pl.vehicle
	if hose != null or reel != Vector3.INF:
		if reel == Vector3.INF and (not is_instance_valid(hose) or hose.health <= 0.0) or v != null or pl.dead or pl.swimming or world.interactions.inside != null or pl.train_car != null:
			drop_hose()
		elif (reel if reel != Vector3.INF else hose.global_position).distance_to(pl.global_position) > 48.0:
			world.hud.notify("Рукав дальше не тянется.", 2.0)
			drop_hose()
		elif pl.input_enabled and not world.hud.menu_open() and Input.is_action_just_pressed("reload"):
			drop_hose()
		else:
			_with_hose(delta)
		return
	if v == null or not pl.input_enabled or world.hud.menu_open() or pl.cutscene or world.interactions.inside != null:
		_off()
		_hold = 0.0
		return
	match func_of(v):
		"water": _cannon(v, delta)
		"ladder": _ladder(v, delta)
		"winch": _winch(v)
		"aid": _aid(v)
		_: _off()
	work.drive(v, delta)

func _with_hose(delta: float) -> void:
	var pl := world.player
	if pl.input_enabled and not world.hud.menu_open() and Input.is_action_pressed("attack"):
		var dir := -pl.camera.global_basis.z
		pl.rotation.y = lerp_angle(pl.rotation.y, pl.yaw, clampf(delta * 14.0, 0.0, 1.0))
		pl.work_anim = "aim"
		_spray(pl.global_position + Vector3(0, 1.3, 0) + Basis(Vector3.UP, pl.yaw) * Vector3(0.15, 0, -0.6), (dir + Vector3(0, 0.16, 0)).normalized(), delta, hose, 0.6)
	else:
		pl.work_anim = ""
		_off()
	if _say_n <= 0:
		say("Вода: %d л" % int(water(hose)) if hose != null else "[%s] Вода • [%s] Положить рукав" % [Settings.binding_text("attack"), Settings.binding_text("reload")])

func _cannon(v: Vehicle, delta: float) -> void:
	var dir := -world.player.camera.global_basis.z
	var l := (v.global_basis.inverse() * dir).normalized()
	v.rig.turn_aim = atan2(-l.x, -l.z)
	v.rig.tilt = clampf(asin(clampf(l.y, -1.0, 1.0)) + 0.2, -0.3, 1.2)
	if Input.is_action_pressed("attack") and Player.pad_axis(JOY_AXIS_TRIGGER_RIGHT) == 0.0:      # (the right trigger is the gas pedal here)
		_spray(v.rig.tip(), v.rig.muzzle(), delta, v, 1.0)
	else:
		_off()
	if water(v) < TANK * tank_k(v) - 1.0 and absf(v.speed) < 0.7 and _hydrant(v) and not Input.is_action_pressed("attack"):
		if Input.is_action_pressed("interact"):
			v.set_meta("water", minf(water(v) + TANK * 0.22 * delta, TANK * tank_k(v)))
			bar(Lang.t("Набираем воду"), water(v) / (TANK * tank_k(v)))
		else:
			say("[%s] Набрать воду • %d л" % [Settings.binding_text("interact"), int(water(v))])
	elif _say_n <= 0 and (jet != null and jet.on or scene_at(v.global_position, 60.0) != null):
		say("[%s] Лафетный ствол • вода %d л" % [Settings.binding_text("attack"), int(water(v))])

## a street of the city has hydrants; the sea and a river will do as well
func _hydrant(v: Vehicle) -> bool:
	var p := v.global_position
	var rp := world.gen.nearest_road_point(p)
	if int(rp[0]) >= 0 and (rp[2] as Vector3).distance_to(p) < 14.0 and WorldGen.is_city(WorldGen.district_at(p.x, p.z)):
		return true
	for k in 8:
		var q := p + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 18.0
		if VPhys.water_height(q.x, q.z) > world.gen.height_at(q.x, q.z) + 0.3:
			return true
	return false

## outriggers: while the boom or the ladder is out the lorry stands like a rock; stepping on the gas takes it in first
func plant(v: Vehicle) -> bool:
	var r := v.rig
	if r.aim > 0.5 and (v.throttle > 0.3 or Input.is_action_pressed("move_back")):
		r.aim = 0.0
	var on := r.aim > 0.5 or r.k > 0.06
	if v.freeze != on and v.mode == Vehicle.Mode.DRIVEN:
		if on and absf(v.speed) > 1.0:
			return false
		v.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		v.freeze = on
		v.linear_velocity = Vector3.ZERO
	return on

func _ladder(v: Vehicle, delta: float) -> void:
	var r := v.rig
	plant(v)
	var s := scene_at(v.global_position, 45.0)
	var x := s.next_task(["ladder"], v.global_position) if s != null else {}
	if absf(v.speed) > 1.2:
		r.aim = 0.0
		if r.k > 0.05:
			v.brake = maxf(v.brake, 0.4)
		return
	if not x.is_empty():
		var d := Vector2((x["p"] as Vector3).x - v.global_position.x, (x["p"] as Vector3).z - v.global_position.z).length()
		if d > 24.0:
			say("Подъезжайте ближе к зданию: %d м" % int(d))
			return
		r.face(x["p"])
		if r.aim < 0.5:
			say("[%s] Поднять лестницу к человеку" % Settings.binding_text("interact"))
		elif r.k > 0.95:
			s.did(x, delta * 0.3, true)
			bar(Lang.t("Снимаем человека"), 1.0 - float(x["left"]))
		else:
			bar(Lang.t("Лестница поднимается"), r.k)
	else:
		if r.aim > 0.5:
			var l := (v.global_basis.inverse() * -world.player.camera.global_basis.z).normalized()
			r.turn_aim = atan2(-l.x, -l.z)
		if _say_n <= 0:
			say("[%s] %s" % [Settings.binding_text("interact"), Lang.t("Поднять лестницу" if r.aim < 0.5 else "Опустить лестницу")])
	if Input.is_action_just_pressed("interact"):
		r.aim = 0.0 if r.aim > 0.5 else 1.0

## on foot: up the ladder to the roof next to it, and down again
func _climb() -> void:
	var pl := world.player
	if _up != null:
		var v := _up
		_up = null
		pl.global_position = v.global_transform * Vector3(0, 0.5, float(v.spec["len"]) * 0.5 + 1.2)
		pl.velocity = Vector3.ZERO
		return
	if not is_instance_valid(_climb_v):
		return
	var tip := _climb_v.rig.tip()
	var best := {}
	var bd := 14.0
	for b: Dictionary in world.gen.buildings:
		var r: Rect2 = b["rect"]
		if b.has("gone") or absf(r.get_center().x - tip.x) > 60.0 or absf(r.get_center().y - tip.z) > 60.0:
			continue
		var q := Vector2(clampf(tip.x, r.position.x + 1.4, r.end.x - 1.4), clampf(tip.z, r.position.y + 1.4, r.end.y - 1.4))
		var d := q.distance_to(Vector2(tip.x, tip.z))
		var top := float(b["y0"]) + float(b["h"])
		if d < bd and top < tip.y + 3.0 and top > _climb_v.global_position.y + 3.0:
			bd = d
			best = {"p": Vector3(q.x, top, q.y)}
	if best.is_empty():
		world.hud.notify("Рядом с лестницей нет крыши: разверните её камерой к зданию.", 3.5)
		return
	var ray := PhysicsRayQueryParameters3D.create((best["p"] as Vector3) + Vector3(0, 6, 0), (best["p"] as Vector3) - Vector3(0, 4, 0), Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var to: Vector3 = hit["position"] if not hit.is_empty() else best["p"]
	_up = _climb_v
	pl.global_position = to + Vector3(0, 0.3, 0)
	pl.velocity = Vector3.ZERO
	_point_at("climb", to + Vector3(0, 0.2, 0))
	world.hud.notify("Вы на крыше. Спуститься — здесь же.", 3.0)

## pulls out what lies on its side or in the water
func _winch(v: Vehicle) -> void:
	if absf(v.speed) > 0.8:
		v.rig.aim = 0.0
		return
	var best: Vehicle = null
	var bd := 26.0
	for n in get_tree().get_nodes_in_group("vehicles"):
		var q := n as Vehicle
		if q == v or not q.kind in ["car", "bike"] or q.health <= 0.0 or q.mode == Vehicle.Mode.TRAFFIC:
			continue
		if q.global_basis.y.y > 0.5 and not q.in_water and not q.flooded:
			continue
		var d := q.global_position.distance_to(v.global_position)
		if d < bd:
			bd = d
			best = q
	v.rig.aim = 1.0 if best != null or scene_at(v.global_position, 45.0) != null else 0.0
	if best == null:
		return
	say("[%s] Вытащить лебёдкой" % Settings.binding_text("interact"))
	if Input.is_action_just_pressed("interact"):
		var p := v.global_transform * Vector3(0, 0, float(v.spec["len"]) * 0.5 + 4.5)
		p.y = maxf(world.gen.height_at(p.x, p.z), v.global_position.y - 1.0) + 0.6
		best.global_transform = Transform3D(Basis(Vector3.UP, v.rotation.y), p)
		best.linear_velocity = Vector3.ZERO
		best.angular_velocity = Vector3.ZERO
		if best.flooded:
			best.repair()
		Audio.play_at("crash_light", p, -4.0, 0.7)
		Bank.credit(250, "Помощь на дороге")
		Progress.add_xp(15, "help")
		world.hud.notify("Машина снова на колёсах: +$250", 3.0, UIStyle.MONEY)

## the ambulance: treats somebody lying near it, or the driver himself (three times a day)
func _aid(v: Vehicle) -> void:
	if absf(v.speed) > 0.8 or world.jobs.active() and world.jobs.veh == v:
		return
	if Game.health > Game.max_health - 1.0:
		return
	var used := int(_aid_day.get(Game.day, 0))
	if used >= 3:
		return
	say("[%s] Перевязать себя (аптечек: %d)" % [Settings.binding_text("interact"), 3 - used])
	if Input.is_action_just_pressed("interact"):
		_aid_day = {Game.day: used + 1}
		Game.heal(60.0)
		Audio.play("notify", -8.0)
