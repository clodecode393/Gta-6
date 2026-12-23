class_name HeliWorld
extends Node3D
## Helicopters of the player's company in the world: they stand on their pads, fly their lines over the city and to the
## islands by the clock, take the player along, wait for him to fly them himself. Lifts lead to the pads on the roofs.

const SEE := 2400.0
const NEAR := 260.0
const COL := Color(0.65, 0.88, 1.0)

var world: GameWorld
var birds := {}                   # unit id (-1: a private flight) -> {node, rotor, tail, t, look, spin}
var ride: HeliRide = null
var flown := {}                   # unit id -> Vehicle, those that the player flies himself
var _t := 0.0
var _points := {}
var _marks := {}                  # the painted pads at the airports: id -> {node, col}
var _taxi := {}
var _snd: AudioStreamPlayer3D
var _snd_of := -9

func setup(w: GameWorld) -> void:
	world = w
	Rotor._pads = {}
	Rotor._own = 0

func _exit_tree() -> void:
	for id: String in _marks:
		(_marks[id]["col"] as StaticCollider).free_all()

func _process(delta: float) -> void:
	if world == null or not world.ready_done or world.life == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		refresh()
	for id: int in birds:
		_pose(id, delta)
	if ride != null:
		ride.update(delta)
	_noise()

# ------------------------------------------------------------------ what is there
func refresh() -> void:
	var p := world.player.global_position
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else p
	_pads(p)
	var want := {}
	if Rotor.founded():
		for u: Dictionary in Rotor.units():
			var id := int(u["id"])
			if bool(u["out"]):
				_check_out(u)
				continue
			var q := Rotor.now(u, Game.time_hours)
			if not q.is_empty() and ((q["p"] as Vector3).distance_to(eye) < SEE or ride != null and int(ride.unit.get("id", -5)) == id):
				want[id] = u
	if not _taxi.is_empty():
		want[-1] = _taxi
	for id2: int in birds.keys():
		if not want.has(id2) or String(birds[id2]["t"]) != String(want[id2]["t"]) or String(birds[id2]["look"]) != _look(id2):
			_drop(id2)
	for id3: int in want:
		if not birds.has(id3):
			birds[id3] = _make(want[id3]["t"], _look(id3), id3 >= 0)
			_pose(id3, 0.0)

func _look(id: int) -> String:
	if Rotor.founded() and (id >= 0 or bool(_taxi.get("mine", false))):
		return "%s|%s|%s" % [Rotor.st()["body"], Rotor.st()["line"], Rotor.st()["name"]]
	return "f9c22e|1b1c20|TAXI"

func _make(t: String, look: String, solid := true) -> Dictionary:
	var d := VehicleCatalog.build(t)
	var n := Node3D.new()
	add_child(n)
	var c := look.split("|")
	var out := {"node": n, "t": t, "look": look, "spin": 0.0}
	for k: Array in [["body", ""], ["rotor", "rotor_pos"], ["tail_rotor", "tail_pos"]]:
		var mi := MeshInstance3D.new()
		mi.mesh = d[k[0]]
		if k[1] != "":
			mi.position = d[k[1]]
		mi.visibility_range_end = SEE + 300.0
		mi.set_instance_shader_parameter("paint1", Color(c[0]))
		mi.set_instance_shader_parameter("paint2", Color(c[1]))
		mi.set_instance_shader_parameter("dirt", 0.0)
		mi.set_instance_shader_parameter("burnt", 0.0)
		n.add_child(mi)
		out[k[0]] = mi
	var q: Dictionary = VehicleCatalog.spec(t)["heli"]
	for sd: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = Lang.t(c[2]).to_upper()
		l.font = UIStyle.title_font
		l.font_size = 40
		l.pixel_size = 0.0062
		l.modulate = Color(c[1])
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.visibility_range_end = 120.0
		l.position = Vector3(sd * (float(q["h"]) * 0.42 + 0.03), float(q["y"]) + float(q["h"]) * 0.47, float(q["l"]) + float(q["boom"]) * 0.3)
		l.rotation.y = sd * PI * 0.5
		n.add_child(l)
	if solid:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = Layers.VEHICLE
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = d["size"]
		cs.shape = bx
		cs.position = Vector3(0, float(d["center_y"]), 0)
		body.add_child(cs)
		n.add_child(body)
	return out

func _drop(id: int) -> void:
	if ride != null and ride.node == birds[id]["node"]:
		ride.stop()
	if birds.has(id):
		(birds[id]["node"] as Node).queue_free()
		birds.erase(id)

func _pose(id: int, delta: float) -> void:
	var b: Dictionary = birds[id]
	var n: Node3D = b["node"]
	var q := {}
	if id < 0:
		if _taxi.is_empty():
			return
		q = Rotor._fly(_taxi["way"], maxf(ride.s, 0.0), 0) if ride != null else {"on": _taxi["to"], "p": Rotor.pad(_taxi["to"])["pos"], "left": 9.0}
	else:
		q = Rotor.now(Rotor.unit(id), Game.time_hours)
		if q.is_empty():
			return
	var on := String(q.get("on", ""))
	if on != "":
		n.global_transform = Transform3D(Basis(Vector3.UP, float(Rotor.pad(on)["yaw"])), q["p"])
		var soon: bool = float(q["left"]) < 0.11 or id < 0 and ride != null
		b["spin"] = move_toward(float(b["spin"]), 26.0 if soon else 0.0, delta * (9.0 if soon else 4.0))
	else:
		var dir: Vector3 = q["dir"]
		var sp := float(q["sp"])
		var yaw := atan2(-dir.x, -dir.z)
		# (it turns into the wind of its way while it climbs, and on to the pad while it comes down)
		var s := float(q["s"])
		var total := float((q["way"] as Dictionary)["total"]) if q.has("way") else float(q["end"])
		var up := clampf((s - 1.0) / 6.0, 0.0, 1.0)
		var down := clampf((total - s - 1.0) / 6.0, 0.0, 1.0)
		var y0 := _yaw_at(id, q, true)
		var y1 := _yaw_at(id, q, false)
		var yy := lerp_angle(y0, yaw, smoothstep(0.0, 1.0, up))
		yy = lerp_angle(y1, yy, smoothstep(0.0, 1.0, down))
		var want := Basis(Vector3.UP, yy) * Basis(Vector3.RIGHT, clampf(-sp * 0.0016 - float(q["a"]) * 0.045, -0.25, 0.2))
		n.global_transform = Transform3D(want if delta <= 0.0 else n.global_basis.orthonormalized().slerp(want, clampf(delta * 3.0, 0.0, 1.0)), q["p"])
		b["spin"] = 28.0
	if float(b["spin"]) > 0.1:
		(b["rotor"] as Node3D).rotate_y(float(b["spin"]) * delta)
		(b["tail_rotor"] as Node3D).rotate_object_local(Vector3.RIGHT, float(b["spin"]) * 2.0 * delta)

func _yaw_at(id: int, q: Dictionary, start: bool) -> float:
	var a := ""
	if id < 0:
		a = _taxi["from"] if start else _taxi["to"]
	else:
		var u := Rotor.unit(id)
		a = u["a"] if String(u["work"]) != "line" or start == (int(q["leg"]) == 0) else u["b"]
	return float(Rotor.pad(a).get("yaw", 0.0))

## the engine of the nearest one
func _noise() -> void:
	var best := -9
	var bd := 420.0
	var p := world.player.global_position
	for id: int in birds:
		var d := (birds[id]["node"] as Node3D).global_position.distance_to(p)
		if d < bd and float(birds[id]["spin"]) > 3.0:
			bd = d
			best = id
	if best != _snd_of or best != -9 and not is_instance_valid(_snd):
		if is_instance_valid(_snd):
			_snd.queue_free()
		_snd = null
		_snd_of = best
		if best != -9:
			_snd = Audio.make_emitter(birds[best]["node"], "engine_heli", -8.0, 420.0)
	if is_instance_valid(_snd):
		_snd.pitch_scale = clampf(float(birds[best]["spin"]) / 28.0, 0.3, 1.0)

# ------------------------------------------------------------------ pads and lifts
func nearest(p: Vector3) -> String:
	var best := ""
	var bd := 1e9
	for id: String in Rotor.pads():
		var d := (Rotor.pad(id)["pos"] as Vector3).distance_to(p)
		if d < bd:
			bd = d
			best = id
	return best

func _pads(p: Vector3) -> void:
	var all := Rotor.pads()
	for id: String in all:
		var pos: Vector3 = all[id]["pos"]
		var flat := Vector2(pos.x - p.x, pos.z - p.z).length()
		var there: bool = flat < NEAR and (String(all[id]["port"]).begins_with("-") or world.isle.ready(all[id]["port"]))
		if String(all[id]["kind"]) == "port":
			if there and not _marks.has(id):
				_mark(id, pos, float(all[id]["yaw"]))
			elif not there and _marks.has(id) and flat > NEAR + 80.0:
				(_marks[id]["node"] as Node).queue_free()
				(_marks[id]["col"] as StaticCollider).free_all()
				world.builder.colliders.erase(_marks[id]["col"])
				_marks.erase(id)
		var use := there and (Rotor.open_pad(id) or String(all[id]["kind"]) in ["port", "hosp"])
		if use == _points.has(id):
			continue
		if not use:
			for k: String in ["pad", "car", "up", "down"]:
				world.life.remove_point("heli_%s_%s" % [k, id])
			_points.erase(id)
			continue
		_points[id] = true
		var on_foot := func() -> bool: return world.player.vehicle == null and world.player.ride == null
		world.life.add_point("heli_pad_" + id, pos + Vector3(0, 0.1, 0), 7.5, _pad_text.bind(id), menu.bind(id), on_foot)
		world.life.add_point("heli_car_" + id, pos + Vector3(0, 0.6, 0), 11.0, "Сдать вертолёт компании", hand_in, _own_flown)
		(world.life.points.back() as Dictionary)["car"] = true
		if String(all[id]["kind"]) in ["roof", "hosp"]:
			var door := street(id)
			world.life.add_point("heli_up_" + id, door, 2.2, "Лифт на вертолётную площадку", lift.bind(id, true), on_foot)
			world.life.add_point("heli_down_" + id, roof_spot(id), 1.8, "Лифт на улицу", lift.bind(id, false), on_foot)

## a pad beside the apron: asphalt, a circle, an H, lamps round it
func _mark(id: String, pos: Vector3, yaw: float) -> void:
	var col := world.builder.new_collider(self)
	var k := BuildKit.new(Transform3D(Basis(Vector3.UP, yaw), pos - Vector3(0, 0.06, 0)), col)
	k.cyl(Vector3(0, -0.2, 0), Vector3(0, 0.05, 0), 9.6, Color(0.27, 0.28, 0.3), "matte", 32)
	for i in 40:
		var a := TAU * i / 40.0
		if i % 2 == 0:
			k.box_t(Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 8.2, 0.055, sin(a) * 8.2)), Vector3(0.4, 0.02, 0.95), Color(0.95, 0.95, 0.95))
		if i % 5 == 0:
			k.ball(Vector3(cos(a) * 9.3, 0.1, sin(a) * 9.3), Vector3(0.13, 0.1, 0.13), Color(0.35, 1.0, 0.55), "glow")
	for r: Rect2 in [Rect2(-2.6, -3.2, 1.0, 6.4), Rect2(1.6, -3.2, 1.0, 6.4), Rect2(-1.6, -0.5, 3.2, 1.0)]:
		k.paint(r, 0.058, Color(1.0, 0.85, 0.2))
	var n := k.finish(420.0)
	add_child(n)
	_marks[id] = {"node": n, "col": col}

## the door of the lift: in the middle of the side of the building that is nearest to a street
func street(id: String) -> Vector3:
	var b := Rotor.house(id)
	var r: Rect2 = b["rect"]
	var c := r.get_center()
	var best := Vector3.ZERO
	var bd := 1e9
	for d: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
		var q := c + d * (r.size * 0.5 + Vector2(1.5, 1.5))
		var p := Vector3(q.x, float(b["y0"]) + 0.1, q.y)
		var e := (world.gen.nearest_road_point(p)[2] as Vector3).distance_to(p)
		if e < bd - 0.5:
			bd = e
			best = p
	return best

func roof_spot(id: String) -> Vector3:
	return (Rotor.pad(id)["pos"] as Vector3) + Vector3(-6.0, 0.1, 5.2)

func lift(id: String, up: bool) -> void:
	if world.interactions.busy():
		return
	world.interactions.set_busy(true)
	await world.hud.fade(1.0, 0.3)
	Audio.play("elevator" if Audio.sounds.has("elevator") else "door", -6.0)
	if up:
		world.teleport(roof_spot(id) + Vector3(1.6, 0.1, -1.2), -PI * 0.25)
	else:
		world.teleport(street(id), world.player.yaw)
	await get_tree().create_timer(0.5).timeout
	await world.hud.fade(0.0, 0.3)
	world.interactions.set_busy(false)

# ------------------------------------------------------------------ at the pad
## the company's helicopter that stands here now
func here(id: String) -> Dictionary:
	for u: Dictionary in Rotor.units():
		if String(Rotor.now(u, Game.time_hours).get("on", "")) == id:
			return u
	return {}

func _pad_text(id: String) -> String:
	var u := here(id)
	if not u.is_empty() and String(u["work"]) == "line":
		return "Вертолёт: %s" % Lang.t(Rotor.pad_name(u["b"] if String(u["a"]) == id else u["a"]))
	return "Вертолётная площадка"

func menu(id: String) -> void:
	if Game.wanted > 0:
		world.hud.notify("Вас ищет полиция: никто не повезёт.", 3.5, Color(1, 0.6, 0.5))
		return
	var items := []
	var shut := func(act: Callable) -> Callable:
		return func() -> void:
			world.hud.close_menu()
			act.call()
	var u := here(id)
	if not u.is_empty() and String(u["work"]) != "duty":
		var q := Rotor.now(u, Game.time_hours)
		var goal: String = id if String(u["work"]) != "line" else (u["b"] if String(u["a"]) == id else u["a"])
		items.append({"text": ("Сесть пассажиром: %s, вылет через %s" % [Lang.t(Rotor.pad_name(goal)), PhoneData.time_text(float(q["left"]))]) if goal != id else "Полететь с туристами: вылет через %s" % PhoneData.time_text(float(q["left"])), "act": shut.call(join.bind(id, u, goal))})
	items.append({"text": "Частный перелёт…", "act": shut.call(private.bind(id))})
	var sp := u if not u.is_empty() else Rotor.spare()
	if not sp.is_empty():
		items.append({"text": "За штурвал: %s" % VehicleCatalog.spec(sp["t"])["name"], "act": shut.call(pilot.bind(id, sp))})
	if Rotor.founded():
		items.append({"text": "Управление компанией", "act": shut.call(func() -> void: world.hud.open_phone("firm", "heli"))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu(Lang.t(Rotor.pad_name(id)), items)

func join(id: String, u: Dictionary, goal: String) -> void:
	if ride != null or here(id) != u or world.interactions.busy():
		world.hud.notify("Вертолёт уже улетел.", 3.0, Color(1, 0.6, 0.5))
		return
	if not birds.has(int(u["id"])):
		refresh()
	if not birds.has(int(u["id"])):
		return
	ride = HeliRide.new()
	ride.unit = u
	ride.begin(self, birds[int(u["id"])]["node"], u["t"], goal)

## where to: the company flies its owner for the fuel, everybody else takes the air taxi of the city
func private(id: String) -> void:
	var items := []
	var sp := here(id)
	if sp.is_empty() or String(sp["work"]) == "duty":
		sp = Rotor.spare()
	var from: Vector3 = Rotor.pad(id)["pos"]
	for to: String in Rotor.pads():
		if to == id or String(Rotor.pad(to)["kind"]) == "roof" and not Rotor.open_pad(to):
			continue
		var t := String(sp.get("t", "kolibri"))
		var w := Rotor.path(id, to, t)
		var c := Rotor.taxi(from, Rotor.pad(to)["pos"]) if sp.is_empty() else int(float(w["total"]) / 120.0 * float(Rotor.TYPES[t]["hour"]) * 1.9 + 60.0)
		items.append({"text": "%s • %s в пути" % [Lang.t(Rotor.pad_name(to)), PhoneData.time_text(float(w["total"]) / 120.0)], "price": c, "act": func() -> void:
			world.hud.close_menu()
			fly(id, to, t, c, not sp.is_empty())})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Свой вертолёт: куда летим?" if not sp.is_empty() else "Воздушное такси: куда летим?", items)

func fly(id: String, to: String, t: String, cost: int, mine: bool) -> bool:
	if ride != null or world.interactions.busy() or world.player.ride != null:
		return false
	if not here(id).is_empty() and not mine:
		world.hud.notify("Площадка занята: такси прилетит, когда она освободится.", 3.5, Color(1, 0.6, 0.5))
		return false
	if not Game.spend(cost, "Перелёт: %s" % Rotor.pad_name(to)):
		world.hud.notify("Нужно $%s." % Life.fmt(cost), 3.0, Color(1, 0.6, 0.5))
		return false
	_taxi = {"t": t, "from": id, "to": to, "way": Rotor.path(id, to, t), "mine": mine}
	if birds.has(-1):
		_drop(-1)
	birds[-1] = _make(t, _look(-1), false)
	ride = HeliRide.new()
	ride.way = _taxi["way"]
	ride.s = -3.0
	var b: Dictionary = birds[-1]
	(b["node"] as Node3D).global_transform = Transform3D(Basis(Vector3.UP, float(Rotor.pad(id)["yaw"])), Rotor.pad(id)["pos"])
	b["spin"] = 14.0
	ride.begin(self, b["node"], t, to)
	return true

func ride_over(r: HeliRide) -> void:
	if ride == r:
		ride = null
	if not _taxi.is_empty() and r.unit.is_empty():
		_taxi = {}
		var n: Node3D = birds[-1]["node"] if birds.has(-1) else null
		birds.erase(-1)
		if is_instance_valid(n):
			# it lifts off again without him
			var tw := n.create_tween()
			tw.tween_interval(3.0)
			tw.tween_property(n, "global_position", n.global_position + Vector3(0, 130, 0), 13.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(n.queue_free)

# ------------------------------------------------------------------ the owner flies himself
func pilot(id: String, u: Dictionary) -> void:
	if bool(u["out"]) or world.interactions.busy():
		return
	var uid := int(u["id"])
	u["out"] = true
	if birds.has(uid):
		_drop(uid)
	var p := Rotor.pad(id)
	var st := Rotor.st()
	var v := world.spawner.spawn(u["t"], (p["pos"] as Vector3) + Vector3(0, 0.25, 0), float(p["yaw"]), Vehicle.Mode.DRIVEN, Color(String(st["body"])), Color(String(st["line"])))
	v.set_meta("rotor", uid)
	v.set_meta("free", true)
	v.refuel_full()
	v.health = v.max_health * clampf(0.4 + float(u["cond"]) / 160.0, 0.4, 1.0)
	flown[uid] = v
	world.player.enter_vehicle(v)
	world.hud.notify("Вертолёт компании ваш. Сдать его можно на любой площадке.", 5.0, COL)

func _own_flown() -> bool:
	var v := world.player.vehicle
	return v != null and v.has_meta("rotor") and v.linear_velocity.length() < 2.0

func hand_in() -> void:
	var v := world.player.vehicle
	if v == null or not v.has_meta("rotor"):
		return
	var u := Rotor.unit(int(v.get_meta("rotor")))
	world.player.exit_vehicle()
	if not u.is_empty():
		u["out"] = false
		u["cond"] = clampf(float(u["cond"]) - (1.0 - v.health / v.max_health) * 40.0, 5.0, 100.0)
		u["from"] = Air.now()
	flown.erase(int(v.get_meta("rotor")))
	v.queue_free()
	world.hud.notify("Вертолёт снова в распоряжении компании.", 3.5, COL)

## the one he took: left somewhere or wrecked, the mechanics fetch it
func _check_out(u: Dictionary) -> void:
	var uid := int(u["id"])
	var v: Variant = flown.get(uid)
	var gone: bool = v == null or not is_instance_valid(v)
	if not gone:
		var c := v as Vehicle
		if c.health > 0.0 and (c == world.player.vehicle or c.global_position.distance_to(world.player.global_position) < 500.0):
			return
		if c.health <= 0.0:
			u["cond"] = 8.0
		elif c != world.player.vehicle:
			c.queue_free()
	flown.erase(uid)
	u["out"] = false
	u["from"] = Air.now() + 2.0
	PhoneData.message("biz", "Механики забрали вертолёт %s на базу.%s" % [VehicleCatalog.spec(u["t"])["name"], " Нужен серьёзный ремонт." if float(u["cond"]) < 20.0 else ""])
