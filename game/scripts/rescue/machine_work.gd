class_name MachineWork
extends Node3D
## Orders for building and municipal machines. At the wheel of one, [E] takes the nearest order, and the machine does what
## it is made for: a tipper brings sand and tips it, a mixer has to come before the concrete sets, a crane puts crates on a
## lorry, a loader fills a tipper with its bucket, a digger digs a trench, a sweeper is paid for every clean metre.

const COL := Color(1.0, 0.78, 0.25)
const NAME := {"dump": "Песок для стройки", "mix": "Бетон для фундамента", "crane": "Погрузка краном", "load": "Погрузка грунта", "dig": "Траншея под трубы"}
const BASE := {"dump": 500.0, "mix": 700.0, "crane": 1300.0, "load": 1100.0, "dig": 1200.0}
const METRE := {"dump": 1.1, "mix": 1.4}
const SAND := Color(0.72, 0.58, 0.38)
const EARTH := Color(0.42, 0.33, 0.22)
const CELL := 5.0                 # metres of a street that are swept at once
const SWEEP := 7                  # dollars for them

var world: GameWorld
var duty := {}                    # {f, step, sp, to, dist, n, done, left, nodes, cars, blocks, parts, m}
var last := {}                    # {f, pay} of the order done last
var brush := false
var swept := {}                   # cell -> time
var earned := 0.0
var metres := 0
var _hold := 0.0
var _key := ""
var _lost := 0.0
var _pour: GPUParticles3D = null

func setup(w: GameWorld) -> void:
	world = w

func _r() -> RescueWorld:
	return get_parent() as RescueWorld

func _ev() -> CityEvents:
	return (world.life.city as CityLife).events

func pay_of(d: Dictionary) -> int:
	var m := String(d["m"])
	return int((float(BASE[d["f"]]) + float(d["dist"]) * float(METRE.get(d["f"], 0.0))) * (1.0 + 0.12 * int(d["kit"]) + 0.02 * mini(Special.done(m), 25)))

func markers() -> Array:
	return [] if duty.is_empty() else [[_goal(), COL, "●", NAME[duty["f"]]]]

func _goal() -> Vector3:
	return (duty["to"] if int(duty["step"]) == 1 and duty.has("to") else duty["sp"])["pos"]

# ------------------------------------------------------------------ taking an order
func _process(delta: float) -> void:
	if world == null or duty.is_empty():
		return
	if world.missions.active != null or world.jobs.active() or world.interactions.inside != null:
		drop("")
		return
	var v: Variant = duty["v"]
	if not is_instance_valid(v) or (v as Vehicle).health <= 0.0:
		drop("Заказ сорван: машина разбита.")
		return
	if duty.has("till"):
		duty["till"] = float(duty["till"]) - delta
		if float(duty["till"]) <= 0.0 and int(duty["step"]) == 1:
			(v as Vehicle).rig.full = false
			(v as Vehicle).rig.spin = 0.0
			drop("Бетон застыл в барабане: заказ сорван.")
			return
	_lost = _lost + delta if world.player.vehicle != v else 0.0
	if _lost > 90.0:
		drop("Заказ отменён: вы ушли от машины.")

func can_take(v: Vehicle) -> bool:
	return duty.is_empty() and world.missions.active == null and not world.jobs.active() and Game.wanted == 0 and _r().scene_at(v.global_position, 60.0) == null

## "" when there is one, else why not
func take(v: Vehicle) -> String:
	var f := _r().func_of(v)
	if not NAME.has(f):
		return "Эта машина для другой работы."
	if not can_take(v):
		return "Сейчас не до заказов."
	var near := f in ["crane", "load", "dig"]
	var sp := _ev()._road_spot(40.0, 280.0 if near else 450.0)
	if sp.is_empty():
		sp = _ev()._road_spot(20.0, 700.0)
	if sp.is_empty():
		return "Заказов поблизости нет: подъезжайте к городским улицам."
	duty = {"f": f, "v": v, "m": v.model_id, "kit": RescueWorld.kit(v), "step": 0, "sp": sp, "dist": 0.0, "n": 1, "done": 0, "nodes": [], "cars": [], "blocks": [], "things": []}
	if f in METRE:
		var to := {}
		for k in 14:
			var q := _ev()._road_spot(180.0, 900.0)
			if not q.is_empty() and (q["pos"] as Vector3).distance_to(sp["pos"]) > 220.0:
				to = q
				break
		if to.is_empty():
			duty = {}
			return "Заказов поблизости нет: подъезжайте к городским улицам."
		duty["to"] = to
		duty["dist"] = (to["pos"] as Vector3).distance_to(sp["pos"])
	call("_lay_" + f, sp)
	_lost = 0.0
	v.rig.full = false
	v.rig.aim = 0.0
	world.hud.set_waypoint(sp["pos"], NAME[f])
	world.hud.notify("%s: %s $%s" % [Lang.t(String(NAME[f])), Lang.t("заказ на"), Life.fmt(pay_of(duty))], 5.0, COL)
	return ""

func drop(why: String) -> void:
	if duty.is_empty():
		return
	var v: Variant = duty["v"]
	if is_instance_valid(v) and (v as Vehicle).rig != null:
		(v as Vehicle).rig.aim = 0.0
		(v as Vehicle).rig.full = false
		if duty["f"] == "mix":
			(v as Vehicle).rig.spin = 0.0
	_end(why, Color(1, 0.6, 0.45), 4.0)

func _end(why: String, c: Color, keep: float) -> void:
	for b in duty["blocks"]:
		world.traffic.blocks.erase(b)
	for x in duty["cars"]:
		if is_instance_valid(x):
			(x as Vehicle).remove_meta("mission")
			world.spawner.track_loose(x)
	var nodes: Array = duty["nodes"]
	get_tree().create_timer(keep).timeout.connect(func() -> void:
		for n: Variant in nodes:
			if is_instance_valid(n):
				(n as Node).queue_free())
	duty = {}
	world.hud.set_objective("")
	world.hud.set_waypoint(Vector3.INF)
	if _pour != null:
		_pour.queue_free()
		_pour = null
	if why != "":
		world.hud.notify(why, 3.5, c)

func _done() -> void:
	var p := pay_of(duty)
	var m := String(duty["m"])
	last = {"f": duty["f"], "pay": p}
	(Special.st()["done"] as Dictionary)[m] = Special.done(m) + 1
	Bank.credit(p, NAME[duty["f"]])
	Progress.count("machine_jobs")
	Progress.add_xp(50, "work")
	world.hud.big_message("Заказ выполнен!", COL, 2.2)
	_end("%s: +$%s" % [Lang.t(String(NAME[duty["f"]])), Life.fmt(p)], UIStyle.MONEY, 60.0)

# ------------------------------------------------------------------ what stands there
func _put(n: Node3D, p: Vector3, yaw := 0.0) -> Node3D:
	add_child(n)
	n.global_position = p
	n.rotation.y = yaw
	(duty["nodes"] as Array).append(n)
	return n

func _shape(draw: Callable, p: Vector3, yaw := 0.0) -> MeshInstance3D:
	var mb := MeshBuilder.new()
	draw.call(mb)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit()
	mi.material_override = Mats.get_mat("vcolor")
	mi.visibility_range_end = 220.0
	_put(mi, p, yaw)
	return mi

func _heap(size: Vector3, c: Color, p: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = SpecialRig.heap(size, c)
	mi.visibility_range_end = 220.0
	_put(mi, p)
	return mi

## a place `along` the street, in the lane next to the kerb (extra < 0) or on the pavement
func _at(sp: Dictionary, along: float, extra: float) -> Vector3:
	var p := _ev()._kerb(sp, along, extra)
	return p - Vector3(0, 0.12, 0)

func _yaw(sp: Dictionary) -> float:
	var d: Vector3 = sp["dir"]
	return atan2(-d.x, -d.z)

func _cones(sp: Dictionary, from: float, to: float) -> void:
	for k in 5:
		var p := _at(sp, lerpf(from, to, k / 4.0), -3.1)
		p.y = world.gen.height_at(p.x, p.z) + 0.02
		_shape(func(mb: MeshBuilder) -> void:
			mb.col = Color(0.95, 0.35, 0.08)
			mb.add_cylinder(Vector3.ZERO, Vector3(0, 0.6, 0), 0.17, 0.03, 10, true)
			mb.col = Color(0.95, 0.95, 0.95)
			mb.add_cylinder(Vector3(0, 0.25, 0), Vector3(0, 0.38, 0), 0.115, 0.085, 10, true)
			mb.col = Color(0.1, 0.1, 0.1)
			mb.add_box(Vector3(-0.2, 0, -0.2), Vector3(0.2, 0.04, 0.2)), p)
	world.traffic.blocks.append([(sp["pos"] as Vector3) + (sp["dir"] as Vector3) * (from - 6.0), 1.0])
	(duty["blocks"] as Array).append(world.traffic.blocks.back())

func _sign(text: String, p: Vector3) -> void:
	var l := Label3D.new()
	l.text = Lang.t(text)
	l.font = UIStyle.title_font
	l.font_size = 64
	l.pixel_size = 0.008
	l.outline_size = 14
	l.modulate = COL
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.visibility_range_end = 90.0
	_put(l, p)

func _lay_dump(sp: Dictionary) -> void:
	(duty["things"] as Array).append(_heap(Vector3(5.0, 2.2, 5.0), SAND, _at(sp, 0.0, 1.0)))
	_sign("ПЕСОК", _at(sp, 0.0, 1.0) + Vector3(0, 3.4, 0))

func _lay_mix(sp: Dictionary) -> void:
	_shape(func(mb: MeshBuilder) -> void:
		mb.col = Color(0.75, 0.77, 0.78)
		mb.add_cylinder(Vector3(0, 3.6, 0), Vector3(0, 8.0, 0), 1.25, 1.25, 18, true)
		mb.add_cylinder(Vector3(0, 2.3, 0), Vector3(0, 3.6, 0), 0.3, 1.25, 18, true)
		mb.col = Color(0.35, 0.37, 0.4)
		for k in 4:
			var a := PI * 0.25 + k * PI * 0.5
			mb.add_cylinder(Vector3(cos(a) * 1.15, 0, sin(a) * 1.15), Vector3(cos(a) * 1.15, 4.0, sin(a) * 1.15), 0.08, 0.08, 8), _at(sp, 0.0, 1.6))
	_sign("БЕТОН", _at(sp, 0.0, 1.6) + Vector3(0, 9.0, 0))
	var to: Dictionary = duty["to"]
	_shape(func(mb: MeshBuilder) -> void:
		mb.col = Color(0.62, 0.45, 0.25)
		for s: float in [-1.0, 1.0]:
			mb.add_box(Vector3(s * 1.5 - 0.05, 0, -2.5), Vector3(s * 1.5 + 0.05, 0.6, 2.5))
			mb.add_box(Vector3(-1.5, 0, s * 2.5 - 0.05), Vector3(1.5, 0.6, s * 2.5 + 0.05)), _at(to, 0.0, 1.8), _yaw(to))
	var slab := _shape(func(mb: MeshBuilder) -> void:
		mb.col = Color(0.62, 0.62, 0.6)
		mb.add_box(Vector3(-1.45, 0, -2.45), Vector3(1.45, 0.5, 2.45)), _at(to, 0.0, 1.8), _yaw(to))
	slab.scale.y = 0.04
	(duty["things"] as Array).append(slab)
	_sign("ФУНДАМЕНТ", _at(to, 0.0, 1.8) + Vector3(0, 2.6, 0))

func _lorry(sp: Dictionary, model: String, along: float) -> Vehicle:
	var p := (sp["pos"] as Vector3) + (sp["dir"] as Vector3) * along
	p.y = world.gen.height_at(p.x, p.z) + 0.1
	var v := world.spawner.spawn(model, p, _yaw(sp), Vehicle.Mode.PARKED)
	v.set_meta("mission", "work")
	v.handbrake = true
	(duty["cars"] as Array).append(v)
	return v

func _lay_crane(sp: Dictionary) -> void:
	duty["n"] = 2
	_lorry(sp, "flatbed", 13.0)
	for k in 2:
		var c := [Color(0.16, 0.38, 0.62), Color(0.7, 0.24, 0.14)][k] as Color
		(duty["things"] as Array).append(_shape(func(mb: MeshBuilder) -> void:
			mb.col = c
			mb.add_box(Vector3(-0.95, 0.05, -1.2), Vector3(0.95, 1.55, 1.2))
			mb.col = c.darkened(0.35)
			for q in 5:
				for s: float in [-1.0, 1.0]:
					mb.add_box(Vector3(s * 0.95 - 0.04, 0.12, -1.0 + q * 0.45), Vector3(s * 0.95 + 0.04, 1.48, -0.85 + q * 0.45))
			mb.col = Color(0.2, 0.2, 0.22)
			mb.add_cylinder(Vector3(0, 1.55, 0), Vector3(0, 1.8, 0), 0.1, 0.05, 8), _at(sp, -4.0 + k * 3.2, 0.9), _yaw(sp)))
	_cones(sp, -7.0, 17.0)

func _lay_load(sp: Dictionary) -> void:
	duty["n"] = 4
	_lorry(sp, "dump", 16.0)
	(duty["things"] as Array).append(_heap(Vector3(4.6, 2.0, 4.6), EARTH, _at(sp, 0.0, 0.2)))
	_cones(sp, -5.0, 21.0)

func _lay_dig(sp: Dictionary) -> void:
	duty["n"] = 4
	for k in 4:
		var p := _at(sp, k * 3.4 - 5.0, -0.6)
		p.y = world.gen.height_at(p.x, p.z) + 0.03
		(duty["things"] as Array).append(_shape(func(mb: MeshBuilder) -> void:
			mb.col = Color(1.0, 0.85, 0.2)
			for s: float in [-1.0, 1.0]:
				mb.add_box(Vector3(s * 0.7 - 0.05, 0, -1.5), Vector3(s * 0.7 + 0.05, 0.03, 1.5))
			mb.add_box(Vector3(-0.7, 0, -1.55), Vector3(0.7, 0.03, -1.45)), p, _yaw(sp)))
	_cones(sp, -9.0, 9.0)

# ------------------------------------------------------------------ at the wheel
func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## [E] held for `secs`; the bar shows how far it is
func _press(key: String, secs: float, text: String, delta: float) -> bool:
	if _key != key:
		_key = key
		_hold = 0.0
	_hold = _hold + delta if Input.is_action_pressed("interact") else maxf(_hold - delta * 0.5, 0.0)
	_r().bar("[%s] %s" % [Settings.binding_text("interact"), Lang.t(text)], _hold / secs)
	if _hold < secs:
		return false
	_hold = 0.0
	_key = ""
	return true

func _held() -> bool:
	return Input.is_action_pressed("interact")

func drive(v: Vehicle, delta: float) -> void:
	var f := _r().func_of(v)
	if f == "sweep":
		_sweep(v)
		return
	if f in ["water", "ladder", "winch"] or f == "" or f == "aid":
		_shift(v)
		return
	if f == "crane":
		_r().plant(v)
	if duty.is_empty():
		if v.rig != null and absf(v.speed) < 1.0 and can_take(v) and _r()._say_n <= 0 and world.hud.prompt_l.text == "":
			_r().say("[%s] %s" % [Settings.binding_text("interact"), Lang.t("Взять заказ")])
			_offer = 6
		_offer -= 1
		if _offer > 0 and Input.is_action_just_pressed("interact"):
			var e := take(v)
			if e != "":
				world.hud.notify(e, 3.0)
		return
	if duty["v"] != v:
		return
	if Input.is_action_just_pressed("cancel_job"):
		drop("Вы отказались от заказа.")
		return
	call("_do_" + f, v, delta)

var _offer := 0

func _aim_at(text: String, p: Vector3) -> void:
	var extra := ""
	if duty.has("till") and int(duty["step"]) == 1:
		extra = "  ⏱ %d:%02d" % [int(duty["till"]) / 60, int(duty["till"]) % 60]
	elif int(duty["n"]) > 1:
		extra = "  %d/%d" % [int(duty["done"]), int(duty["n"])]
	world.hud.set_objective(Lang.t(text) + extra, p)

## stops within r metres of the place
func _here(v: Vehicle, p: Vector3, r: float) -> bool:
	return _flat(v.global_position, p) < r and absf(v.speed) < 0.8

func _do_dump(v: Vehicle, delta: float) -> void:
	var rig := v.rig
	if int(duty["step"]) == 0:
		var p: Vector3 = duty["sp"]["pos"]
		_aim_at("Загрузите песок", p)
		if _here(v, p, 11.0) and _press("dl", 3.0, "Загрузить песок", delta):
			rig.full = true
			((duty["things"] as Array)[0] as Node3D).scale = Vector3(0.62, 0.45, 0.62)
			duty["step"] = 1
			Audio.play_at("crash_light", v.global_position, -8.0, 0.5)
			world.hud.set_waypoint(duty["to"]["pos"], NAME["dump"])
		return
	var q: Vector3 = duty["to"]["pos"]
	_aim_at("Везите песок и поднимите кузов на месте", q)
	if absf(v.speed) > 1.5:
		rig.aim = 0.0
	if not _here(v, q, 11.0):
		return
	if rig.aim < 0.5:
		_r().say("[%s] Поднять кузов" % Settings.binding_text("interact"))
		if Input.is_action_just_pressed("interact"):
			rig.aim = 1.0
	elif rig.k < 0.92:
		_r().bar(Lang.t("Кузов поднимается"), rig.k)
	else:
		rig.full = false
		rig.aim = 0.0
		var t := rig.tip()
		var h := _heap(Vector3(4.2, 1.5, 4.2), SAND, Vector3(t.x, world.gen.height_at(t.x, t.z) + 0.02, t.z))
		h.scale = Vector3(0.3, 0.2, 0.3)
		h.create_tween().tween_property(h, "scale", Vector3.ONE, 1.2)
		Audio.play_at("crash_light", t, -6.0, 0.45)
		_done()

func _do_mix(v: Vehicle, delta: float) -> void:
	var rig := v.rig
	if int(duty["step"]) == 0:
		var p: Vector3 = duty["sp"]["pos"]
		_aim_at("Наберите бетон под бункером", p)
		if _here(v, p, 10.0) and _press("ml", 3.0, "Набрать бетон", delta):
			rig.spin = 2.2
			duty["step"] = 1
			duty["till"] = 70.0 + float(duty["dist"]) / 7.0
			world.hud.notify("Бетон в барабане. Успейте, пока он не застыл!", 4.0, COL)
			world.hud.set_waypoint(duty["to"]["pos"], NAME["mix"])
		return
	var q: Vector3 = duty["to"]["pos"]
	_aim_at("Везите бетон, пока не застыл", q)
	if not _here(v, q, 10.0):
		_flow(v, false)
		return
	var slab: Node3D = (duty["things"] as Array)[0]
	_flow(v, _held())
	rig.spin = -3.5 if _held() else 2.2
	if _press("mp", 4.0, "Залить фундамент", delta):
		slab.scale.y = 1.0
		rig.spin = 0.0
		_done()
	elif _key == "mp":
		slab.scale.y = maxf(slab.scale.y, 0.04 + 0.96 * _hold / 4.0)

func _flow(v: Vehicle, on: bool) -> void:
	if on and _pour == null:
		_pour = world.projectiles._emitter(Color(0.6, 0.6, 0.58, 0.9), 40, 0.6, 1.4, 0.35, false)
		(_pour.process_material as ParticleProcessMaterial).gravity = Vector3(0, -9, 0)
		add_child(_pour)
	if _pour != null:
		_pour.emitting = on
		_pour.global_position = v.rig.tip()

## the boom follows the camera, its reach the thing that is looked for
func _do_crane(v: Vehicle, delta: float) -> void:
	var rig := v.rig
	var things: Array = duty["things"]
	var i := int(duty["done"])
	var box: Node3D = things[i]
	var cars: Array = duty["cars"]
	if not is_instance_valid(cars[0]):
		drop("Заказ сорван: машина разбита.")
		return
	var lorry: Vehicle = cars[0]
	var held := bool(duty.get("held", false))
	var bed := lorry.global_transform * Vector3(0, _bed(lorry), -0.4 + i * 2.6)
	var goal := bed if held else box.global_position
	_aim_at("Поставьте ящики на грузовик" if held else "Зацепите ящик крюком", goal)
	var a := _flat(v.global_position, box.global_position) if not held else 0.0
	var far := maxf(a, _flat(v.global_position, bed))
	if absf(v.speed) > 1.0:
		if not held:
			rig.aim = 0.0
		return
	if rig.aim < 0.5:
		if far > 15.0:
			if a < 40.0:
				_r().say("Встаньте между ящиками и грузовиком (%d м)" % int(far))
			return
		_r().say("[%s] Выдвинуть стрелу" % Settings.binding_text("interact"))
		if Input.is_action_just_pressed("interact"):
			rig.aim = 1.0
		return
	if rig.k < 0.97:
		_r().bar(Lang.t("Стрела поднимается"), rig.k)
		return
	var look := (v.global_basis.inverse() * -world.player.camera.global_basis.z).normalized()
	rig.turn_aim = atan2(-look.x, -look.z)
	# (near enough: the crane man helps)
	var l := v.global_transform.affine_inverse() * goal - v.global_transform.affine_inverse() * rig.foot()
	var want := atan2(-l.x, -l.z)
	if absf(angle_difference(want, rig.turn_aim)) < 0.45:
		rig.turn_aim = want
	rig.reach_aim = clampf(_flat(rig.foot(), goal), 3.5, 15.5)
	var tip := rig.tip()
	var off := _flat(tip, goal)
	if held:
		box.global_position = tip - Vector3(0, 1.75, 0)
		box.rotation.y = lerp_angle(box.rotation.y, lorry.rotation.y, clampf(delta * 1.5, 0.0, 1.0))
	if off > 1.3:
		rig.hook = move_toward(rig.hook, 2.0, delta * 3.0)
		_r().say("Поверните камерой стрелу к цели: %d м" % ceili(off))
		_key = ""
		return
	if not _held():
		rig.hook = move_toward(rig.hook, 2.0, delta * 2.0)
		_r().say("[%s] %s" % [Settings.binding_text("interact"), Lang.t("Опустить груз" if held else "Опустить крюк")])
		return
	var need := rig.head().y - goal.y - (0.7 + 1.75)
	rig.hook = move_toward(rig.hook, need, delta * 4.0)
	_r().bar(Lang.t("Крюк опускается"), clampf(rig.hook / maxf(need, 0.1), 0.0, 1.0))
	if absf(rig.hook - need) > 0.08:
		return
	Audio.play_at("crash_light", tip, -8.0, 0.8)
	if not held:
		duty["held"] = true
		return
	box.reparent(lorry)
	box.global_transform = Transform3D(lorry.global_basis, bed)
	duty["held"] = false
	duty["done"] = i + 1
	if i + 1 >= int(duty["n"]):
		rig.aim = 0.0
		rig.hook = 1.2
		_done()

func _bed(lorry: Vehicle) -> float:
	return float(lorry.spec["wr"]) * 0.75 + 0.62

func _do_load(v: Vehicle, delta: float) -> void:
	var rig := v.rig
	var heap: Node3D = (duty["things"] as Array)[0]
	var cars: Array = duty["cars"]
	if not is_instance_valid(cars[0]):
		drop("Заказ сорван: машина разбита.")
		return
	var lorry: Vehicle = cars[0]
	var tip := rig.tip()
	if not rig.full:
		_aim_at("Наберите грунт ковшом", heap.global_position)
		if _flat(tip, heap.global_position) < 3.6:
			rig.aim = 0.0
			if absf(v.speed) < 1.6 and rig.k < 0.1 and _press("lb", 0.9, "Зачерпнуть", delta):
				rig.full = true
				rig.aim = 1.0
				var s := 1.0 - 0.17 * (int(duty["done"]) + 1)
				heap.scale = Vector3(s, s * 0.9, s)
				Audio.play_at("crash_light", tip, -8.0, 0.55)
		return
	_aim_at("Высыпьте грунт в самосвал", lorry.global_position)
	rig.aim = 1.0
	var l := lorry.global_transform.affine_inverse() * tip
	var sz: Vector3 = lorry.data["size"]
	if absf(l.x) < sz.x * 0.5 + 1.3 and absf(l.z - 0.8) < sz.z * 0.5 + 0.6 and absf(v.speed) < 1.6 and _press("ld", 0.9, "Высыпать в кузов", delta):
		rig.full = false
		duty["done"] = int(duty["done"]) + 1
		lorry.rig.full = true
		if lorry.rig._load != null:
			lorry.rig._load.scale.y = 0.3 + 0.18 * int(duty["done"])
		Audio.play_at("crash_light", tip, -6.0, 0.5)
		if int(duty["done"]) >= int(duty["n"]):
			rig.aim = 0.0
			_done()

func _do_dig(v: Vehicle, delta: float) -> void:
	var rig := v.rig
	var i := int(duty["done"])
	var mark: Node3D = (duty["things"] as Array)[i]
	var p := mark.global_position
	_aim_at("Выкопайте траншею по разметке", p)
	if _flat(rig.foot(), p) > 6.0 or absf(v.speed) > 0.8:
		rig.aim = 0.0
		return
	rig.face(p)
	if _press("dg%d" % i, 3.4, "Копать", delta):
		rig.aim = 0.0
		rig.full = false
		var up := Vector3(0, 0.02, 0)
		_shape(func(mb: MeshBuilder) -> void:
			mb.col = Color(0.16, 0.12, 0.09)
			mb.add_box(Vector3(-0.62, 0, -1.72), Vector3(0.62, 0.02, 1.72))
			mb.col = Color(0.36, 0.28, 0.2)
			for s: float in [-1.0, 1.0]:
				mb.add_box(Vector3(s * 0.7 - 0.1, 0, -1.72), Vector3(s * 0.7 + 0.1, 0.12, 1.72)), p + up, mark.rotation.y)
		var side: Vector3 = duty["sp"]["right"]
		var h := p + side * 2.0
		_heap(Vector3(2.0, 0.9, 2.4), EARTH, Vector3(h.x, world.gen.height_at(h.x, h.z) + 0.1, h.z))
		mark.visible = false
		duty["done"] = i + 1
		Audio.play_at("crash_light", p, -7.0, 0.5)
		if i + 1 >= int(duty["n"]):
			_done()
	elif _held():
		var w := fposmod(_hold, 1.7) / 1.7
		rig.aim = 1.0 if w < 0.5 else 0.15
		rig.full = w > 0.5
	else:
		rig.aim = 0.35

# ------------------------------------------------------------------ the sweeper
func _sweep(v: Vehicle) -> void:
	if Input.is_action_just_pressed("interact"):
		brush = not brush
		if not brush:
			cash()
	v.rig.spin = 2.0 if brush else 0.0
	if not brush:
		if _r()._say_n <= 1:
			_r().say("[%s] %s" % [Settings.binding_text("interact"), Lang.t("Включить щётки")])
		return
	var kmh := absf(v.speed) * 3.6
	if kmh > 32.0:
		_r().say(Lang.t("Слишком быстро: щётки не успевают") + " • $%s" % Life.fmt(int(earned)))
		return
	_r().say("%s • $%s • [%s] %s" % [Lang.t("Убрано: %d м") % metres, Life.fmt(int(earned)), Settings.binding_text("interact"), Lang.t("Выключить щётки")])
	if kmh < 2.0:
		return
	var p := v.global_position
	var rp := world.gen.nearest_road_point(p)
	if int(rp[0]) < 0 or _flat(rp[2], p) > float(world.gen.edges[rp[0]]["width"]) * 0.5 + 1.0:
		return
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	var now := Rescue.now()
	if now - float(swept.get(c, -1e9)) < 1440.0:
		return          # (clean for half a day)
	swept[c] = now
	if swept.size() > 4000:
		swept.clear()
	metres += int(CELL)
	earned += SWEEP * (1.0 + 0.12 * RescueWorld.kit(v))
	if earned >= 500.0:
		cash()

func cash() -> void:
	if earned < 1.0:
		return
	(Special.st()["done"] as Dictionary)["sweeper"] = Special.done("sweeper") + 1
	Bank.credit(int(earned), "Уборка улиц")
	Progress.count("swept", int(earned / SWEEP * CELL))
	Progress.add_xp(int(earned / 25.0), "work")
	world.hud.notify("%s: +$%s" % [Lang.t("Уборка улиц"), Life.fmt(int(earned))], 3.0, UIStyle.MONEY)
	earned = 0.0
	metres = 0

# ------------------------------------------------------------------ the machines that belong to a profession
func _shift(v: Vehicle) -> void:
	var j := String(Special.JOBS.get(v.model_id, ""))
	if j == "" or v.owned_id < 0 and not v.has_meta("free") or absf(v.speed) > 0.6 or world.jobs.active() or not can_take(v) or _r()._say_n > 1 or world.jobs.near_start != "":
		return
	if world.hud.prompt_l.text != "" and _offer <= 0:
		return
	_r().say("[%s] %s: %s" % [Settings.binding_text("cancel_job"), Lang.t("Начать смену"), Lang.t(String(Jobs.DEFS[j]["name"]))])
	_offer = 3
	if Input.is_action_just_pressed("cancel_job") and Engine.get_process_frames() - world.jobs.ended_at > 30:
		_offer = 0
		world.jobs.start(j, v)
