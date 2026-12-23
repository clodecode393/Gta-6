class_name RescueScene
extends Node3D
## A call that is there in the street: flames, wrecks, people - and the things to be done, one by one: fires to put out,
## a car to cut open, a valve to close, somebody to bring down, to treat, a wreck to clear away. Crews and the player do
## them; when nothing is left the call is over.

const WHO := {"fire": ["pump"], "cut": ["rescue", "heli"], "valve": ["rescue", "pump"], "ladder": ["ladder", "heli"], "aid": ["amb", "heli", "pump", "rescue"], "clear": ["tow"]}
const SAY := {"fire": "Потушить огнетушителем", "cut": "Вскрыть машину", "valve": "Перекрыть вентиль", "aid": "Оказать первую помощь", "clear": "Оттолкать с дороги", "ladder": "Нужна автолестница"}
const HAND := {"fire": 5.0, "cut": 9.0, "valve": 5.0, "aid": 4.5, "clear": 8.0}      # seconds with bare hands
const MARK := {"fire": Color(1.0, 0.45, 0.15), "cut": Color(1.0, 0.75, 0.2), "valve": Color(0.4, 0.75, 1.0), "ladder": Color(1.0, 0.5, 0.75), "aid": Color(0.45, 1.0, 0.6), "clear": Color(1.0, 0.7, 0.3)}

var world: GameWorld
var c := {}                       # the call
var kind := ""
var sp := {}
var at := Vector3.ZERO
var tasks: Array = []             # {k, p, left, node, i, after, mine, wet}
var t := 0.0
var over := false
var mine := 0.0                   # what the player did, in tasks
var others := 0.0
var ev := {"id": 0, "peds": [], "cars": [], "nodes": [], "points": [], "pos": Vector3.ZERO}      # (CityEvents looks after them)
var job := false                  # the player's shift counts it, not the premium
var result := ""                  # "" running, "done", "gone"
var pay := {}
var front := {}                   # the front of the building
var _burn := 0.0
var _boom := false
var _blocks: Array = []
var _n := 0

func setup(w: GameWorld, call_: Dictionary) -> void:
	world = w
	c = call_
	kind = c["k"]
	sp = Rescue.spot(int(c["e"]), int(c["from"]), float(c["s"]))
	at = sp["pos"]
	ev["pos"] = at
	ev["id"] = -int(c["id"])
	call("_make_" + kind)
	c["real"] = true
	for x: Dictionary in tasks:
		x["left"] = clampf(float(c["left"]), 0.25, 1.0) if String(x["k"]) == "fire" else 1.0
	_offers()

func events() -> CityEvents:
	return (world.life.city as CityLife).events

func task(k: String, p: Vector3, node: Node3D = null, after := -1) -> Dictionary:
	var x := {"k": k, "p": p, "left": 1.0, "node": node, "i": tasks.size(), "after": after, "wet": 0.0, "by": 0}
	tasks.append(x)
	return x

func open_(x: Dictionary) -> bool:
	return float(x["left"]) > 0.0 and (int(x["after"]) < 0 or float(tasks[int(x["after"])]["left"]) <= 0.0)

func _car(model: String, pos: Vector3, yaw: float) -> Vehicle:
	var v := events()._car(ev, model, pos, yaw)
	v.add_to_group("scene_cars")
	return v

func _kerb(along: float, extra := 0.0) -> Vector3:
	return events()._kerb(sp, along, extra)

func _ped(p: Vector3, face: Vector3, anim: String, look := {}) -> Ped:
	return events()._ped(ev, p, face, anim, look)

func _yaw() -> float:
	var d: Vector3 = sp["dir"]
	return atan2(-d.x, -d.z)

func _shut(back := 9.0) -> void:
	world.traffic.blocks.append([at - (sp["dir"] as Vector3) * back, 1.0])
	_blocks.append(world.traffic.blocks.back())
	(ev["nodes"] as Array).append(events()._tri(at - (sp["dir"] as Vector3) * (back + 4.0)))

func _common() -> String:
	return VehicleCatalog.TRAFFIC_COMMON[world.rescue.rng.randi() % VehicleCatalog.TRAFFIC_COMMON.size()]

## flames and smoke; `size` in metres
func blaze(p: Vector3, size: float, smoke := true) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_position = p
	var f := world.projectiles._emitter(Color(1.0, 0.5, 0.12, 0.9), int(34 + 12 * size), 0.8, 2.6 * size, 1.05 * size, true)
	var pm := f.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.75 * size, 0.15, 0.75 * size)
	f.name = "Fire"
	n.add_child(f)
	if smoke:
		var s := world.projectiles._emitter(Color(0.13, 0.12, 0.12, 0.55), 16, 3.2, 3.0, 2.4 * size, false)
		s.position.y = 1.4 * size
		s.name = "Smoke"
		n.add_child(s)
	return n

func _light(p: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.2)
	l.light_energy = 3.0
	l.omni_range = 14.0
	l.shadow_enabled = false
	add_child(l)
	l.global_position = p
	l.name = "Glow"

# ------------------------------------------------------------------ what it looks like
func _make_carfire() -> void:
	var v := _car(_common(), at, _yaw() + 0.12)
	v._deform(Vector3(0.0, 0.7, -(v.data["size"] as Vector3).z * 0.45), 0.25)
	v.health = v.max_health * 0.5
	v.indicator = 2
	ev["front"] = v
	var nose := at + (sp["dir"] as Vector3) * (v.data["size"] as Vector3).z * 0.3 + Vector3(0, 0.95, 0)
	task("fire", nose, blaze(nose, 1.0))
	_light(nose + Vector3(0, 1.4, 0))
	_shut()
	_ped(_kerb(-7.0, 0.8), at, "wave")
	_ped(_kerb(-9.0, 1.4), at, "phone")

func _make_housefire() -> void:
	front = Rescue.facade(at + (sp["right"] as Vector3) * 5.0, 5.0, 15.0)
	if front.is_empty():
		_make_carfire()
		return
	var p: Vector3 = front["p"]
	var n: Vector3 = front["n"]
	var side := Vector3(-n.z, 0, n.x)
	var wide := minf(float(front["w"]) * 0.36, 6.0)
	var count := 3 + int(float(c["sev"]) * 1.6)
	for i in count:
		var x := lerpf(-wide, wide, float(i) / maxi(count - 1, 1))
		var y := 1.7 if i % 2 == 0 else minf(4.9, float(front["h"]) - 1.2)
		var q := p + side * x + n * 0.35 + Vector3(0, y, 0)
		task("fire", q, blaze(q, 1.15, i % 2 == 1))
	_light(p + n * 2.5 + Vector3(0, 3.0, 0))
	# somebody on the roof, somebody who got out but breathed smoke
	var top := p - n * 1.1 + side * wide * 0.5 + Vector3(0, float(front["h"]) + 0.1, 0)
	var h := _up(top, p + n * 9.0)
	task("ladder", top, h)
	var g := p + n * 7.0 + side * (wide + 2.5)
	g.y = world.gen.height_at(g.x, g.z) + 0.15
	var s := _ped(g, p, "sit_ground")
	s.set_meta("hurt", true)
	task("aid", g, s)
	for k in 3:
		var b := p + n * (10.0 + k * 0.6) + side * (-wide - 1.0 + k * 1.3)
		b.y = world.gen.height_at(b.x, b.z) + 0.15
		_ped(b, p, ["wave", "phone", "talk"][k])

## a person up there who cannot come down
func _up(p: Vector3, face: Vector3) -> Ped:
	var q := _ped(p, face, "wave", ServiceHub.look_for("worker", world.rescue.rng))
	q.set_meta("up", true)
	return q

func _make_trapped() -> void:
	var a := _car(_common(), at, _yaw() + 0.4)
	var la: float = (a.data["size"] as Vector3).z
	var m := _common()
	var lb: float = (VehicleCatalog.build(m)["size"] as Vector3).z
	var b := _car(m, at - (sp["dir"] as Vector3) * ((la + lb) * 0.5 - 0.5) - (sp["right"] as Vector3) * 0.7, _yaw() - 0.2)
	a._deform(Vector3(0.4, 0.75, la * 0.42), 0.5)
	b._deform(Vector3(-0.2, 0.7, -lb * 0.46), 0.55)
	a.damage(a.max_health * 0.5)
	b.damage(b.max_health * 0.7)
	a.indicator = 2
	ev["front"] = a
	var d := a.global_transform * Vector3(-(a.data["size"] as Vector3).x * 0.5 - 0.7, 0.4, 0.0)
	d.y = world.gen.height_at(d.x, d.z) + 0.1
	task("cut", d)
	task("aid", d + (sp["dir"] as Vector3) * 0.6, null, 0)
	if world.rescue.rng.randf() < 0.45:
		var q := at - (sp["dir"] as Vector3) * (la * 0.5 + 0.2) + Vector3(0, 0.9, 0)
		task("fire", q, blaze(q, 0.7))
	_shut(11.0)
	_ped(_kerb(2.0, 0.8), at, "wave")
	_ped(_kerb(-3.0, 1.2), at, "phone")

func _make_gas() -> void:
	var p := _kerb(0.0, -0.6)
	var mb := MeshBuilder.new()
	mb.col = Color(0.9, 0.75, 0.1)
	mb.add_box(Vector3(-0.5, 0, -0.35), Vector3(0.5, 1.1, 0.35))
	mb.col = Color(0.75, 0.1, 0.08)
	mb.add_cylinder(Vector3(0, 0.75, 0.36), Vector3(0, 0.75, 0.48), 0.22, 0.22, 12)
	(ev["nodes"] as Array).append(events()._mesh(mb, p))
	var g := world.projectiles._emitter(Color(0.75, 0.85, 0.65, 0.35), 40, 2.6, 3.4, 1.7, false)
	add_child(g)
	g.global_position = p + Vector3(0, 1.0, 0)
	task("valve", p, g)
	_shut()
	_ped(_kerb(-12.0, 1.0), p, "wave")

func _make_pipe() -> void:
	var p := _kerb(0.0, -0.7)
	var mb := MeshBuilder.new()
	mb.col = Color(0.8, 0.12, 0.1)
	mb.add_cylinder(Vector3.ZERO, Vector3(0, 0.75, 0), 0.17, 0.15, 12)
	mb.add_cylinder(Vector3(-0.28, 0.5, 0), Vector3(0.28, 0.5, 0), 0.09, 0.09, 10)
	(ev["nodes"] as Array).append(events()._mesh(mb, p))
	var g := world.projectiles._emitter(Color(0.82, 0.92, 1.0, 0.55), 130, 1.7, 11.5, 0.6, false)
	(g.process_material as ParticleProcessMaterial).gravity = Vector3(0, -12.0, 0)
	(g.process_material as ParticleProcessMaterial).spread = 9.0
	add_child(g)
	g.global_position = p + Vector3(0, 0.7, 0)
	var pud := MeshBuilder.new()
	pud.col = Color(0.45, 0.6, 0.72)
	pud.add_cylinder(Vector3(0, 0.0, 0), Vector3(0, 0.012, 0), 3.6, 3.6, 22)
	var mi := MeshInstance3D.new()
	mi.mesh = pud.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.65, 0.78, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.metallic = 0.3
	mi.material_override = m
	add_child(mi)
	mi.global_position = p - (sp["right"] as Vector3) * 2.6 - Vector3(0, 0.08, 0)
	task("valve", p, g)
	_ped(_kerb(-6.0, 1.2), p, "phone")

func _make_height() -> void:
	front = Rescue.facade(at + (sp["right"] as Vector3) * 5.0, 5.0, 15.0)
	if front.is_empty():
		_make_heart()
		return
	var p: Vector3 = front["p"]
	var n: Vector3 = front["n"]
	var top := p - n * 1.0 + Vector3(0, float(front["h"]) + 0.1, 0)
	task("ladder", top, _up(top, p + n * 9.0))
	for k in 2:
		var b := p + n * (8.0 + k) + Vector3(-n.z, 0, n.x) * (2.0 + k * 1.4)
		b.y = world.gen.height_at(b.x, b.z) + 0.15
		_ped(b, p, ["wave", "phone"][k])

func _make_heart() -> void:
	var p := _kerb(0.0, 1.0)
	var h := _ped(p, at, "dead")
	events()._lie(h)
	h.set_meta("aid_tried", true)      # (treated here, not by the ordinary first aid)
	task("aid", p, h)
	_ped(_kerb(1.4, 1.2), p, "crouch")
	_ped(_kerb(-2.0, 1.4), p, "wave")

func _make_block() -> void:
	var v := _car(["hauler", "flatbed", "frost"][world.rescue.rng.randi() % 3], at, _yaw() + 0.55)
	v.indicator = 2
	v.health = v.max_health * 0.4
	ev["front"] = v
	task("clear", at, v)
	_shut(12.0)
	_ped(_kerb(-5.0, 0.8), at, "phone")

# ------------------------------------------------------------------ what one can do with one's hands
func _offers() -> void:
	for x: Dictionary in tasks:
		if String(x["k"]) == "ladder" or String(x["k"]) == "fire" and (x["p"] as Vector3).y - world.gen.height_at((x["p"] as Vector3).x, (x["p"] as Vector3).z) > 3.0:
			continue
		var y := x
		var p: Vector3 = x["p"]
		var g := Vector3(p.x, world.gen.height_at(p.x, p.z) + 0.15, p.z)
		if String(x["k"]) == "fire" and not front.is_empty():
			g += (front["n"] as Vector3) * 2.4
		events()._point(ev, "t%d" % int(x["i"]), g, 4.2 if String(x["k"]) in ["fire", "clear"] else 2.6, func() -> String: return Lang.t(String(SAY[y["k"]])) if open_(y) and not events().busy() else "", func() -> void: by_hand(y),
			func() -> bool: return open_(y) and world.player.vehicle == null)

func quick() -> float:
	return 0.35 if world.rescue.truck_near(at, ["rescuer"], 45.0) else 1.0

func by_hand(x: Dictionary) -> void:
	var k := String(x["k"])
	var secs := float(HAND[k]) * (quick() if k in ["cut", "valve"] else 1.0)
	events().work(secs, Lang.t(String(SAY[k])), "crouch" if k in ["aid", "valve"] else "work", func() -> void:
		if not is_instance_valid(self) or over or not open_(x):
			return
		did(x, 0.5 if k == "fire" else 1.0, true))

## a part of a task is done
func did(x: Dictionary, part: float, by_me: bool) -> void:
	if float(x["left"]) <= 0.0:
		return
	var got := minf(part, float(x["left"]))
	x["left"] = float(x["left"]) - got
	if float(x["left"]) < 0.02:
		x["left"] = 0.0
	if by_me:
		mine += got
	else:
		others += got
	if float(x["left"]) <= 0.0:
		_solved(x, by_me)

func _solved(x: Dictionary, by_me: bool) -> void:
	var n: Variant = x["node"]
	match String(x["k"]):
		"fire":
			if is_instance_valid(n):
				(n.get_node("Fire") as GPUParticles3D).emitting = false
				if n.has_node("Smoke"):
					((n.get_node("Smoke") as GPUParticles3D).process_material as ParticleProcessMaterial).color = Color(0.85, 0.85, 0.86, 0.4)
			Audio.play_at("skid", x["p"], -14.0, 0.5)
		"valve":
			if is_instance_valid(n):
				(n as GPUParticles3D).emitting = false
			Audio.play_at("crash_light", x["p"], -10.0, 1.4)
		"cut":
			Audio.play_at("crash_heavy", x["p"], -6.0, 1.3)
			Effects.sparks(get_tree(), (x["p"] as Vector3) + Vector3(0, 0.8, 0))
			for y: Dictionary in tasks:
				if int(y["after"]) == int(x["i"]):
					var h := _ped(y["p"], at, "dead")
					events()._lie(h)
					h.set_meta("aid_tried", true)
					y["node"] = h
		"aid", "ladder":
			if is_instance_valid(n) and events()._ok(n):
				var p := n as Ped
				p.remove_meta("hurt")
				p.remove_meta("aid_tried")
				p.body.rotation.x = 0.0
				p.body.position.y = 0.0
				if p.has_meta("up"):
					p.remove_meta("up")
					var q: Vector3 = front["p"] + (front["n"] as Vector3) * 6.0
					q.y = world.gen.height_at(q.x, q.z) + 0.15
					p.global_position = q
				p.play("talk")
				events()._say(p, ["Спасибо! Я уже не надеялся…", "Вы спасли мне жизнь!", "Спасибо вам огромное!"][world.rescue.rng.randi() % 3])
		"clear":
			_open_road()
			if is_instance_valid(n) and by_me and not bool((n as Vehicle).get_meta("towed", false)):
				# pushed to the kerb
				var v := n as Vehicle
				v.global_transform = Transform3D(Basis(Vector3.UP, _yaw()), at + (sp["right"] as Vector3) * (float(sp["kerb"]) + 1.0) + Vector3(0, 0.3, 0))

func _open_road() -> void:
	world.traffic.blocks = world.traffic.blocks.filter(func(b: Array) -> bool: return not b in _blocks)
	_blocks.clear()

## water falls on a place
func wet(p: Vector3, amount: float, by_me: bool) -> bool:
	var some := false
	for x: Dictionary in tasks:
		if String(x["k"]) == "fire" and float(x["left"]) > 0.0:
			var d := (x["p"] as Vector3).distance_to(p)
			if d < 3.4:
				x["wet"] = 1.6
				some = true
				did(x, amount * (1.0 if d < 2.0 else 0.6), by_me)
	return some

func fires() -> float:
	var s := 0.0
	for x: Dictionary in tasks:
		if String(x["k"]) == "fire":
			s += float(x["left"])
	return s

func progress() -> float:
	var s := 0.0
	for x: Dictionary in tasks:
		s += float(x["left"])
	return 1.0 - s / maxf(tasks.size(), 1.0)

func next_task(types: Array, from: Vector3) -> Dictionary:
	var best := {}
	var bd := 1e9
	for x: Dictionary in tasks:
		if not open_(x) or not types.any(func(q: String) -> bool: return q in (WHO[x["k"]] as Array)):
			continue
		var d := (x["p"] as Vector3).distance_to(from) + 6.0 * int(x["by"])
		if d < bd:
			bd = d
			best = x
	return best

func has_later(types: Array) -> bool:
	return tasks.any(func(x: Dictionary) -> bool: return float(x["left"]) > 0.0 and types.any(func(q: String) -> bool: return q in (WHO[x["k"]] as Array)))

# ------------------------------------------------------------------ it goes on
func _process(delta: float) -> void:
	if world == null or over or world.interactions.inside != null:
		return
	t += delta
	var hot := 0.0
	for x: Dictionary in tasks:
		if String(x["k"]) != "fire" or float(x["left"]) <= 0.0:
			continue
		x["wet"] = float(x["wet"]) - delta
		if float(x["wet"]) <= 0.0:
			x["left"] = minf(float(x["left"]) + delta * 0.008 * float(c["sev"]), 1.0)
		hot += float(x["left"])
		var n: Variant = x["node"]
		if is_instance_valid(n):
			var s := lerpf(0.45, 1.1, float(x["left"]))
			(n as Node3D).scale = Vector3(s, s, s)
	var gl := get_node_or_null("Glow") as OmniLight3D
	if gl != null:
		gl.light_energy = clampf(hot, 0.0, 1.6) * (1.6 + 0.5 * sin(t * 11.0) + 0.3 * sin(t * 23.0))
		gl.visible = hot > 0.02
	_burn -= delta
	if _burn <= 0.0:
		_burn = 0.5
		_hurt()
	_worse()
	if tasks.all(func(x2: Dictionary) -> bool: return float(x2["left"]) <= 0.0):
		_done()

func _hurt() -> void:
	var pl := world.player
	for x: Dictionary in tasks:
		if String(x["k"]) == "fire" and float(x["left"]) > 0.15 and pl.vehicle == null and not pl.dead and pl.global_position.distance_to(x["p"]) < 1.9:
			pl.take_damage(6.0, null)
	# a shot next to the leak
	if kind == "gas" and not _boom and pl.vehicle == null and pl.is_armed() and pl._fire_cd > 0.0 and pl.global_position.distance_to(at) < 22.0 and float(tasks[0]["left"]) > 0.0:
		_bang()

func _worse() -> void:
	if _boom:
		return
	var v: Variant = ev.get("front")
	if kind == "carfire" and t > 105.0 and fires() > 0.55 and is_instance_valid(v):
		_boom = true
		(v as Vehicle)._explode()
		for k in 2:
			var q := at + Vector3(world.rescue.rng.randf_range(-3, 3), 0.3, world.rescue.rng.randf_range(-3, 3))
			q.y = world.gen.height_at(q.x, q.z) + 0.3
			task("fire", q, blaze(q, 0.8))
		world.hud.notify("Машина взорвалась, огонь пошёл дальше!", 3.5, Color(1.0, 0.6, 0.4))

func _bang() -> void:
	_boom = true
	var p: Vector3 = tasks[0]["p"]
	world.explode(p + Vector3(0, 0.6, 0), 9.0, 120.0, null)
	did(tasks[0], 1.0, false)
	for k in 3:
		var q := p + Vector3(world.rescue.rng.randf_range(-4, 4), 0.3, world.rescue.rng.randf_range(-4, 4))
		q.y = world.gen.height_at(q.x, q.z) + 0.3
		task("fire", q, blaze(q, 1.0))
	world.hud.notify("Газ взорвался от выстрела! Тушите огонь.", 4.0, Color(1.0, 0.5, 0.4))

func share() -> float:
	return clampf(mine / maxf(mine + others, 0.01), 0.0, 1.0)

func _done() -> void:
	over = true
	result = "done"
	var me := share() if mine > 0.2 else 0.0
	if float(c["first"]) <= 0.0:
		c["first"] = maxf(Rescue.now() - float(c["t0"]), 1.0)
	c["real"] = false
	pay = Rescue.finish(c, 0.0 if job else me)
	world.rescue.closed(self, me)

## the player went away: the rest is counted again
func leave() -> void:
	if over:
		return
	over = true
	result = "gone"
	c["real"] = false
	c["left"] = clampf(1.0 - progress(), 0.05, 1.0)

func clear() -> void:
	over = true
	_open_road()
	for v in ev["cars"]:
		if is_instance_valid(v) and (v as Vehicle).health <= 0.0:
			(v as Vehicle).queue_free()
	for p in ev["peds"]:
		if is_instance_valid(p) and (p as Ped).has_meta("up"):
			(p as Ped).remove_meta("up")
			world.peds.recycle(p)
	events()._clear(ev)
	queue_free()
