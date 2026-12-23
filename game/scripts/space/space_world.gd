class_name SpaceWorld
extends Node3D
## The cosmodrome on the island of Orion: its buildings, the rocket on the pad, starts with fire, smoke and falling stages,
## the first stage that comes back and lands, the way to the station in orbit, satellites passing over at night.

const C := Vector3(2200, 0, -8700)
const PAD := Vector3(130, 0, -250)
const LZ := Vector3(-190, 0, -270)
const HALL := Vector3(130, 0, 20)
const CTRL := Vector3(-95, 0, 110)
const NEAR := 1700.0
const ROOM := Vector3(9600, 700, 11600)

var world: GameWorld
var site := {}                       # {node, col, kit, sig, ped, lamps}
var stand: Node3D                    # the rocket on the pad
var _stand_id := -1
var fly := {}                        # a start that is under way
var lab: Label
var cam: Camera3D
var _t := 0.0
var _dots: Array = []
var _room: Node3D
var _cool := 0.0

func setup(w: GameWorld) -> void:
	world = w
	var cl := CanvasLayer.new()
	cl.layer = 2
	add_child(cl)
	lab = UIStyle.label("", 26, Color(0.75, 0.95, 1.0), true, 8)
	lab.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	lab.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lab.offset_top = 92
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.add_child(lab)

func _exit_tree() -> void:
	_drop_site()
	if is_instance_valid(_room) and _room.get_parent() == null:
		_room.free()

func at(p: Vector3) -> Vector3:
	return C + Vector3(p.x, WorldGen.CITY_Y + 0.1, p.z)

func busy() -> bool:
	return not fly.is_empty() or _cool > 0.0

func pier() -> Vector3:
	var q := IsleBuild.pier(world.gen, Cosmos.ID)
	var p: Vector2 = (q["p"] as Vector2) - (q["d"] as Vector2) * 18.0
	return Vector3(p.x, world.gen.height_at(p.x, p.y) + 0.4, p.y)

func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	_cool = maxf(_cool - delta, 0.0)
	if not fly.is_empty():
		_fly(delta)
	_pass_over()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.4
	var p := world.map_pos()
	var d := Vector2(p.x - C.x, p.z - C.z).length()
	var sig := "%s %s" % [Cosmos.st()["mods"] if Cosmos.has() else {}, Cosmos.has()]
	if d < NEAR and world.is_there(Cosmos.ID) or d < 1200.0:
		if site.is_empty() or String(site["sig"]) != sig:
			_drop_site()
			_build_site(sig)
		_live(d)
	elif d > NEAR + 300.0 and not site.is_empty():
		_drop_site()
	_stand(d)

# ------------------------------------------------------------------ the buildings
const WHITE := Color(0.93, 0.94, 0.95)
const STEEL := Color(0.55, 0.57, 0.6)
const RED := Color(0.78, 0.2, 0.15)
const ASPH := Color(0.22, 0.23, 0.25)

func _build_site(sig: String) -> void:
	var col := world.builder.new_collider(self)
	var k := BuildKit.new(Transform3D(Basis(), at(Vector3.ZERO)), col)
	var own := Cosmos.has()
	var l := func(m: String) -> int: return Cosmos.lv(m) if own else 1
	var nm := String(Cosmos.co()["name"]) if own else Lang.t("Космодром")
	# roads, the way of the rockets, the square
	k.flat(Rect2(-4, 60, 8, 420), 0.05, ASPH, "matte", 0.05)
	k.flat(Rect2(-130, 52, 300, 12), 0.05, ASPH, "matte", 0.05)
	k.flat(Rect2(HALL.x - 13, PAD.z, 26, HALL.z - PAD.z - 20), 0.05, Color(0.62, 0.6, 0.55), "matte", 0.05)
	k.flat(Rect2(PAD.x - 45, PAD.z - 45, 90, 90), 0.08, Color(0.6, 0.6, 0.58), "matte", 0.08)
	for i in 24:
		k.paint(Rect2(-0.15, 66 + i * 17.0, 0.3, 7), 0.06, Color.WHITE)
	# the pad: table, trench, tower, lightning masts, tanks
	k.box(PAD + Vector3(-11, 0, -11), PAD + Vector3(11, 1.6, 11), CONC)
	k.box(PAD + Vector3(-3, 1.6, -11.2), PAD + Vector3(3, 1.7, 11.2), Color(0.1, 0.1, 0.1), false)
	var th: float = [34.0, 58.0, 86.0][l.call("pad") - 1]
	var tx := PAD.x - 13.0
	for sx: float in [-3.0, 3.0]:
		for sz: float in [-3.0, 3.0]:
			k.beam(Vector3(tx + sx, 0, PAD.z + sz), Vector3(tx + sx, th, PAD.z + sz), 0.45, RED, "matte")
	for y in range(4, int(th), 6):
		k.box(Vector3(tx - 3.4, y, PAD.z - 3.4), Vector3(tx + 3.4, y + 0.3, PAD.z + 3.4), STEEL, false)
		k.beam(Vector3(tx - 3, y, PAD.z - 3), Vector3(tx + 3, y + 6, PAD.z - 3), 0.2, RED, "matte")
		k.beam(Vector3(tx + 3, y, PAD.z + 3), Vector3(tx - 3, y + 6, PAD.z + 3), 0.2, RED, "matte")
	k.col.add_aabb(k.xf * Vector3(tx - 3.4, 0, PAD.z - 3.4), k.xf * Vector3(tx + 3.4, th, PAD.z + 3.4))
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		k.cyl(PAD + Vector3(s.x * 40, 0, s.y * 40), PAD + Vector3(s.x * 40, th + 14, s.y * 40), 0.35, STEEL, "metal", 6, true)
	for i2 in 3:
		k.ball(PAD + Vector3(62, 5.5, -22 + i2 * 16.0), Vector3(5, 5, 5), WHITE, "gloss")
		k.cyl(PAD + Vector3(62, 0, -22 + i2 * 16.0), PAD + Vector3(62, 2.4, -22 + i2 * 16.0), 2.2, STEEL, "metal", 10, true)
	# where stages land
	k.cyl(LZ, LZ + Vector3(0, 0.12, 0), 26.0, Color(0.45, 0.46, 0.48), "matte", 28)
	k.cyl(LZ + Vector3(0, 0.12, 0), LZ + Vector3(0, 0.15, 0), 18.0, WHITE, "matte", 28)
	k.cyl(LZ + Vector3(0, 0.15, 0), LZ + Vector3(0, 0.18, 0), 16.5, Color(0.45, 0.46, 0.48), "matte", 28)
	k.box(LZ + Vector3(-7, 0.17, -1), LZ + Vector3(7, 0.2, 1), WHITE, false)
	k.box(LZ + Vector3(-1, 0.17, -7), LZ + Vector3(1, 0.2, 7), WHITE, false)
	# the assembly hall, higher than anything
	var hh: float = [48.0, 66.0, 92.0][l.call("hall") - 1]
	var a := HALL + Vector3(-24, 0, -20)
	k.box(a, HALL + Vector3(24, hh, 30), WHITE)
	k.box(HALL + Vector3(-24.2, hh - 7, -20.2), HALL + Vector3(24.2, hh - 3, 30.2), Color(String(Cosmos.co().get("color", "1d4ed8"))) if own else Color(0.3, 0.35, 0.45), false)
	k.box(HALL + Vector3(-9, 0, -20.3), HALL + Vector3(9, hh * 0.86, -20.1), Color(0.35, 0.38, 0.42), false)
	for y2 in range(3, int(hh * 0.86), 5):
		k.box(HALL + Vector3(-9, y2, -20.4), HALL + Vector3(9, y2 + 0.2, -20.3), Color(0.2, 0.22, 0.25), false)
	k.text(nm, HALL + Vector3(0, hh * 0.62, 30.15), 6.0, Color(0.12, 0.2, 0.4), 0.0, 900.0, false, 42.0)
	k.text("Сборочный цех", HALL + Vector3(0, 6.0, 30.15), 1.6, Color(0.2, 0.25, 0.35), 0.0, 200.0)
	# mission control with a wall of screens, dishes on the roof
	k.box(CTRL + Vector3(-22, 0, -12), CTRL + Vector3(22, 9.0 + 3.0 * l.call("ctrl"), 12), Color(0.82, 0.86, 0.9))
	k.box(CTRL + Vector3(-22.1, 3.2, -12.1), CTRL + Vector3(22.1, 6.4, 12.1), Color(0.15, 0.3, 0.42), false, "gloss")
	k.text("Центр управления", CTRL + Vector3(0, 7.6, 12.15), 1.5, Color(0.1, 0.2, 0.35), 0.0, 220.0)
	for i3 in 2 + l.call("ctrl"):
		_dish(k, CTRL + Vector3(-15 + i3 * 9.0, 9.0 + 3.0 * l.call("ctrl"), 0), 3.0)
	_dish(k, Vector3(-200, 0, 190), 11.0)
	k.box(CTRL + Vector3(26, 0, 6), CTRL + Vector3(35, 4.6, 6.6), Color(0.08, 0.1, 0.16))          # the board in front of it
	if l.call("lab") > 0:
		var b := Vector3(-185, 0, 40)
		k.box(b + Vector3(-18, 0, -12), b + Vector3(18, 7.0 + 3.5 * l.call("lab"), 12), Color(0.9, 0.93, 0.95))
		k.box(b + Vector3(-18.1, 2.6, -12.1), b + Vector3(18.1, 5.4, 12.1), Color(0.2, 0.5, 0.5), false, "gloss")
		k.ball(b + Vector3(0, 7.0 + 3.5 * l.call("lab"), 0), Vector3(7, 6, 7), Color(0.75, 0.88, 0.92), "gloss")
		k.text("Исследовательский центр", b + Vector3(0, 6.3, 12.15), 1.2, Color(0.1, 0.3, 0.35), 0.0, 180.0)
	if l.call("sat") > 0:
		var b2 := Vector3(-185, 0, 110)
		k.box(b2 + Vector3(-20, 0, -14), b2 + Vector3(20, 8.0 + 2.0 * l.call("sat"), 14), Color(0.86, 0.84, 0.8))
		k.text("Завод спутников", b2 + Vector3(0, 6.4, 14.15), 1.3, Color(0.35, 0.25, 0.1), 0.0, 180.0)
		_sat_model(k, b2 + Vector3(28, 0, 8))
	# the place to watch from: steps and a roof
	for r in 5:
		k.box(Vector3(20, 0, 150 + r * 1.4), Vector3(50, 0.5 + r * 0.5, 151.4 + r * 1.4), Color(0.75, 0.76, 0.78))
	k.box(Vector3(19, 6.6, 149), Vector3(51, 6.9, 158), Color(0.25, 0.35, 0.5), false)
	for x: float in [20.0, 50.0]:
		k.beam(Vector3(x, 0, 157.5), Vector3(x, 6.6, 157.5), 0.25, STEEL, "metal")
		k.beam(Vector3(x, 0, 149.5), Vector3(x, 6.6, 149.5), 0.25, STEEL, "metal")
	k.text("Смотровая трибуна", Vector3(35, 7.6, 153), 1.0, Color.WHITE, PI, 160.0, true)
	for q: Array in [[CTRL + Vector3(10, 0.1, 16), "office", 0.0], [HALL + Vector3(-14, 0.1, 36), "worker", 0.5], [HALL + Vector3(8, 0.1, 38), "worker", -0.6], [Vector3(-160, 0.1, 58), "office", 1.0], [Vector3(30, 0.1, 146), "guest", PI], [Vector3(38, 0.1, 146), "guest", PI]]:
		k.person(q[0], q[2], "idle", q[1], "sp%s" % str(q[0]))
	for lp: Vector3 in [CTRL + Vector3(0, 7, 18), HALL + Vector3(0, 9, 38), PAD + Vector3(20, 9, 20), PAD + Vector3(20, 9, -20), Vector3(0, 8, 70)]:
		k.lamp(lp, 38.0, 1.9, Color(1.0, 0.96, 0.88))
	k.point("board", CTRL + Vector3(30, 0, 9), 4.0, _board_text, _board)
	k.point("hall", HALL + Vector3(0, 0, 33), 5.0, func() -> String: return "Сборочный цех: ракеты и спутники" if Cosmos.has() else "", func() -> void: world.hud.open_phone("firm", "space"))
	k.point("orbit", CTRL + Vector3(-12, 0, 15), 3.5, func() -> String: return "Полёт на орбитальную станцию — $%s" % Life.fmt(VISIT) if not Cosmos.sats("stat").is_empty() else "", _visit)
	for i4 in k.points.size():
		k.points[i4]["id"] = "space_" + String(k.points[i4]["id"])
		var pt: Dictionary = k.points[i4]
		world.life.add_point(pt["id"], pt["pos"], float(pt["r"]), pt["text"], pt["act"], pt["on"])
	world.life.add_point("space_boat", pier(), 6.0, "Катер на другие острова", func() -> void: FirmTravel.menu("boat", Cosmos.ID))
	for lm: OmniLight3D in k.lamps:
		lm.visible = false
	var n := k.finish()
	n.transform = k.xf
	add_child(n)
	site = {"node": n, "col": col, "kit": k, "sig": sig, "ped": [], "lamps": false, "on": false}

const CONC := Color(0.7, 0.7, 0.68)

static func _dish(k: BuildKit, p: Vector3, r: float) -> void:
	k.cyl(p, p + Vector3(0, r * 0.8, 0), r * 0.12, STEEL, "metal", 8, r > 6.0)
	var c := p + Vector3(0, r * 1.1, 0)
	var up := Vector3(0.35, 0.8, 0.45).normalized()
	for i in 4:
		k.cyl(c + up * r * 0.12 * i, c + up * r * 0.12 * (i + 1), r * (0.45 + 0.18 * i), Color(0.92, 0.93, 0.95), "matte", 18)
	k.beam(c, c + up * r * 0.95, r * 0.05, STEEL, "metal")

static func _sat_model(k: BuildKit, p: Vector3) -> void:
	k.cyl(p, p + Vector3(0, 1.6, 0), 0.6, CONC, "matte", 10, true)
	k.box(p + Vector3(-0.9, 1.6, -0.9), p + Vector3(0.9, 3.8, 0.9), Color(0.85, 0.7, 0.3), false, "gloss")
	for s: float in [-1.0, 1.0]:
		k.box(p + Vector3(minf(s * 1.0, s * 6.0), 2.4, -0.06), p + Vector3(maxf(s * 1.0, s * 6.0), 3.4, 0.06), Color(0.1, 0.16, 0.45), false, "gloss")

func _drop_site() -> void:
	if site.is_empty():
		return
	for x in site["ped"]:
		if is_instance_valid(x) and world.peds != null:
			world.peds.recycle(x)
	if world.life != null:
		for q: Dictionary in (site["kit"] as BuildKit).points:
			world.life.remove_point(q["id"])
		world.life.remove_point("space_boat")
	(site["col"] as StaticCollider).free_all()
	if world.builder != null:
		world.builder.colliders.erase(site["col"])
	if is_instance_valid(site["node"]):
		(site["node"] as Node).queue_free()
	site = {}

func _live(d: float) -> void:
	var kit: BuildKit = site["kit"]
	var burn := world.sky.lights_on > 0.3 and d < 700.0
	if burn != bool(site["lamps"]):
		site["lamps"] = burn
		for l: OmniLight3D in kit.lamps:
			l.visible = burn
	if d < 420.0 and not bool(site["on"]) and world.interactions.inside == null:
		site["on"] = true
		for q: Dictionary in kit.people.slice(0, 6 if Settings.ped_count() > 25 else 3):
			(site["ped"] as Array).append(world.empire.put_person(kit.xf, q))
	elif bool(site["on"]) and d > 480.0:
		site["on"] = false
		for x in site["ped"]:
			if is_instance_valid(x):
				world.peds.recycle(x)
		(site["ped"] as Array).clear()

func _board_text() -> String:
	if not Cosmos.has():
		return "Купить космодром: $%s" % Life.fmt(Cosmos.PRICE)
	if busy():
		return ""
	return "Нажать «Старт»" if not Cosmos.on_pad().is_empty() else "Центр управления: ракеты и пуски"

func _board() -> void:
	if Cosmos.has() and not Cosmos.on_pad().is_empty():
		var e := launch()
		if e != "":
			world.hud.notify(e)
	else:
		world.hud.open_phone("firm", "space")

# ------------------------------------------------------------------ the rocket
## [node, {s1, up, bo, fair}, height]
static func rocket_node(p: Dictionary) -> Array:
	var root := Node3D.new()
	var sz: Array = Cosmos.SIZES[int(p["size"])]
	var r := float(sz[1]) * 0.5
	var h := float(sz[2])
	var c1 := Color(String(p["c1"]))
	var c2 := Color(String(p["c2"]))
	var dark := Color(0.12, 0.12, 0.14)
	var parts := {}
	var piece := func(name: String, y: float) -> BuildKit:
		var k := BuildKit.new(Transform3D(), null)
		k.root.position = Vector3(0, y, 0)
		parts[name] = k
		root.add_child(k.root)
		return k
	var h1 := h * 1.35
	var y0 := r * 0.9
	var s1: BuildKit = piece.call("s1", y0)
	s1.cyl(Vector3.ZERO, Vector3(0, h1, 0), r, c1, "gloss", 20)
	s1.cyl(Vector3(0, h1 * 0.1, 0), Vector3(0, h1 * 0.2, 0), r * 1.01, c2, "gloss", 20)
	s1.cyl(Vector3(0, h1 * 0.94, 0), Vector3(0, h1, 0), r * 1.02, dark, "matte", 20)
	for i in (1 if int(p["size"]) == 0 else 5):
		var q := Vector3.ZERO if i == 0 else Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0)) * r * 0.62
		s1.cyl(q + Vector3(0, -r * 0.8, 0), q, r * (0.5 if int(p["size"]) == 0 else 0.26), dark, "metal", 10)
	for f in 4:
		var a := TAU * f / 4.0 + PI * 0.25
		var o := Vector3(cos(a), 0, sin(a))
		s1.beam(o * r, o * r * 1.9 + Vector3(0, -r * 0.3, 0), r * 0.16, c2, "matte")
	for i4 in int(h1 / 3.2):          # the name down the side
		if i4 < String(p["name"]).length():
			s1.text(String(p["name"])[i4].to_upper(), Vector3(0, h1 * 0.88 - i4 * r * 1.15, r * 1.03), r * 1.1, c2, 0.0, 900.0)
	var y := y0 + h1
	var up: BuildKit = piece.call("up", y)
	var u := 0.0
	for s in int(p["st"]) - 1:
		var hs := h * 0.62
		var rr := r * (1.0 - 0.1 * (s + 1))
		up.cyl(Vector3(0, u - 0.4, 0), Vector3(0, u, 0), rr * 0.5, dark, "metal", 10)
		up.cyl(Vector3(0, u, 0), Vector3(0, u + hs, 0), rr, c1 if s == 1 else c1.lerp(Color.WHITE, 0.25), "gloss", 18)
		up.cyl(Vector3(0, u + hs * 0.8, 0), Vector3(0, u + hs * 0.88, 0), rr * 1.01, c2, "gloss", 18)
		u += hs
	var rf := r * (1.12 if int(p["st"]) > 1 else 1.0)
	up.cyl(Vector3(0, u, 0), Vector3(0, u + r * 2.0, 0), rf, WHITE, "gloss", 18)
	for c in 4:          # the nose
		up.cyl(Vector3(0, u + r * (2.0 + 0.75 * c), 0), Vector3(0, u + r * (2.0 + 0.75 * (c + 1)), 0), rf * [0.93, 0.76, 0.5, 0.2][c], WHITE if c < 3 else c2, "gloss", 18)
	var bo: BuildKit = piece.call("bo", y0)
	for b in int(p["bo"]):
		var ab := TAU * b / maxf(float(p["bo"]), 1.0)
		var qb := Vector3(cos(ab), 0, sin(ab)) * r * 1.62
		bo.cyl(qb, qb + Vector3(0, h1 * 0.72, 0), r * 0.55, c1, "gloss", 14)
		bo.cyl(qb + Vector3(0, h1 * 0.72, 0), qb + Vector3(0, h1 * 0.8, 0), r * 0.32, c2, "gloss", 14)
		bo.cyl(qb + Vector3(0, -r * 0.6, 0), qb, r * 0.4, dark, "metal", 10)
	var out := {}
	for n: String in parts:
		out[n] = (parts[n] as BuildKit).finish()
	return [root, out, y + u + r * 5.0]

func _stand(d: float) -> void:
	var b := Cosmos.on_pad() if Cosmos.has() else {}
	var want := int(b["id"]) if not b.is_empty() and d < 4500.0 and fly.is_empty() else -1
	if want == _stand_id:
		return
	_stand_id = want
	if is_instance_valid(stand):
		stand.queue_free()
	stand = null
	if want >= 0:
		stand = rocket_node(Cosmos.plan(int(b["p"])))[0]
		stand.position = at(PAD) + Vector3(0, 1.7, 0)
		add_child(stand)

# ------------------------------------------------------------------ the start
func launch() -> String:
	if not Cosmos.has() or Cosmos.on_pad().is_empty():
		return "На стартовом столе нет ракеты."
	if busy():
		return "Стартовый стол остывает после пуска."
	var pl := world.player
	if world.interactions.inside == null and pl.global_position.distance_to(at(PAD)) < 95.0:
		return "Отойдите от стартового стола: рядом опасно."
	fly = Cosmos.start()
	var d := world.map_pos().distance_to(at(PAD))
	fly["see"] = d < 5600.0 and world.interactions.inside == null
	fly["t"] = -8.0 if fly["see"] else -1.0
	fly["said"] = 99
	if fly["see"]:
		_stand_id = -2
		if is_instance_valid(stand):
			stand.queue_free()
		stand = null
		var q := rocket_node(fly["p"])
		fly.merge({"node": q[0], "parts": q[1], "h": q[2], "base": at(PAD) + Vector3(0, 1.7, 0), "loose": []})
		(q[0] as Node3D).position = fly["base"]
		add_child(q[0])
		world.hud.notify("Пуск! [%s] — вид с камеры на ракету" % Settings.binding_text("camera_toggle"), 6.0)
	return ""

func _flame(r: float, parent: Node3D, y: float) -> Dictionary:
	var g := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 7.0
	pm.initial_velocity_min = r * 14.0
	pm.initial_velocity_max = r * 22.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.7
	pm.scale_max = 1.4
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = r * 0.5
	g.process_material = pm
	g.amount = 40
	g.lifetime = 0.55
	g.local_coords = true
	g.draw_pass_1 = _puff(r * 2.0, Color(1.0, 0.5, 0.08, 0.95), false)
	g.position = Vector3(0, y, 0)
	g.visibility_aabb = AABB(Vector3(-40, -80, -40), Vector3(80, 100, 80))
	parent.add_child(g)
	var core := g.duplicate() as GPUParticles3D          # the white-hot middle
	core.draw_pass_1 = _puff(r * 1.1, Color(1.0, 0.93, 0.6, 0.9), true)
	core.lifetime = 0.32
	g.add_child(core)
	core.position = Vector3.ZERO
	var s := GPUParticles3D.new()
	var ps := pm.duplicate() as ParticleProcessMaterial
	ps.spread = 24.0
	ps.initial_velocity_min = r * 3.0
	ps.initial_velocity_max = r * 9.0
	ps.gravity = Vector3(1.0, 0.6, 0.0)
	ps.damping_min = 2.0
	ps.damping_max = 6.0
	ps.scale_min = 1.0
	ps.scale_max = 2.6
	s.process_material = ps
	s.amount = 110 if not Settings.is_lowend() else 60
	s.lifetime = 7.0
	s.local_coords = false
	s.draw_pass_1 = _puff(r * 4.0, Color(0.86, 0.86, 0.88, 0.42), false)
	s.position = Vector3(0, y - r * 5.0, 0)
	s.visibility_aabb = AABB(Vector3(-900, -2500, -900), Vector3(1800, 5000, 1800))
	parent.add_child(s)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 9.0
	l.omni_range = 160.0
	l.position = Vector3(0, y - r * 2.0, 0)
	parent.add_child(l)
	return {"g": g, "s": s, "l": l}

static func _puff(size: float, c: Color, glow: bool) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	var gr := GradientTexture2D.new()
	gr.fill = GradientTexture2D.FILL_RADIAL
	gr.fill_from = Vector2(0.5, 0.5)
	gr.fill_to = Vector2(0.5, 0.0)
	gr.width = 48
	gr.height = 48
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	gr.gradient = g
	m.albedo_texture = gr
	if glow:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	return q

## how high and how far east it is after t seconds
static func path(t: float) -> Vector3:
	var y := 1.7 * t * t if t < 20.0 else 680.0 + 68.0 * (t - 20.0) + 1.1 * (t - 20.0) * (t - 20.0)
	return Vector3(0.0 if t < 8.0 else 0.55 * (t - 8.0) * (t - 8.0), y, 0)

func _fly(delta: float) -> void:
	fly["t"] = float(fly["t"]) + delta
	var t: float = fly["t"]
	if not fly["see"]:
		if t > 0.0:
			_over()
		return
	var node: Node3D = fly["node"]
	var p: Dictionary = fly["p"]
	var r := float(Cosmos.SIZES[int(p["size"])][1]) * 0.5
	if t < 0.0:
		var n := int(ceilf(-t))
		lab.text = "Т−%d" % n
		if n != int(fly["said"]):
			fly["said"] = n
			Audio.play("beep_low" if n > 1 else "beep_high", -4.0)
		if t > -1.6 and not fly.has("fire"):
			fly["fire"] = _flame(r, node, r * 0.4)
			Audio.play_at("rocket_launch", node.global_position, 10.0, 0.45, 5000.0)
			fly["roar"] = 0.0
			_cloud(fly["base"], r)
		_shake(node.global_position, 0.25)
		_watch()
		return
	node.position = (fly["base"] as Vector3) + path(t)
	var v := (path(t + 0.1) - path(t)) * 10.0
	var lean := atan2(v.x, maxf(v.y, 0.1))
	node.rotation = Vector3(0, 0, -lean)
	fly["roar"] = float(fly["roar"]) - delta
	if float(fly["roar"]) <= 0.0:
		fly["roar"] = 1.7
		Audio.play_at("thunder_%d" % (randi() % 2), node.global_position, 6.0 - t * 0.12, randf_range(0.4, 0.55), 5000.0)
	if t < 14.0:
		_shake(fly["base"], 0.5 * (1.0 - t / 14.0))
	var parts: Dictionary = fly["parts"]
	if int(p["bo"]) > 0 and t > 15.0 and parts.has("bo"):
		_let_fall(parts["bo"], v, false)
		parts.erase("bo")
	if int(p["st"]) > 1 and t > 26.0 and parts.has("s1"):
		_let_fall(parts["s1"], v, Cosmos.knows("back") and bool(fly["ok"]))
		parts.erase("s1")
		var f: Dictionary = fly["fire"]
		var y := (parts["up"] as Node3D).position.y
		(f["g"] as Node3D).position.y = y
		(f["s"] as Node3D).position.y = y - r * 4.0
		(f["l"] as Node3D).position.y = y
	lab.text = "%s  •  %d м  •  %d км/ч  •  %s" % ["Т+%d с" % int(t), int(node.position.y - 4.0) * 12, int(v.length() * 3.6 * 4.0), Lang.t("ступень %d") % (1 if parts.has("s1") else 2)]
	if not fly["ok"] and t > float(fly["at"]):
		for i in 5:
			Effects.explosion(get_tree(), node.global_position + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * r * 6.0)
		Audio.play_at("explosion", node.global_position, 8.0, 0.6, 5000.0)
		_boom(node.global_position, r)
		lab.text = "Авария!"
		_over()
		return
	_watch()
	if t > 44.0:
		_over()

func _boom(p: Vector3, r: float) -> void:
	for q: Array in [[Color(1.0, 0.6, 0.2, 0.9), r * 9.0, true, 1.6], [Color(0.3, 0.3, 0.32, 0.6), r * 12.0, false, 6.0]]:
		var g := GPUParticles3D.new()
		var pm := ParticleProcessMaterial.new()
		pm.spread = 180.0
		pm.initial_velocity_min = r * 3.0
		pm.initial_velocity_max = r * 16.0
		pm.gravity = Vector3(0, -3, 0)
		pm.damping_min = 4.0
		pm.damping_max = 9.0
		g.process_material = pm
		g.one_shot = true
		g.explosiveness = 1.0
		g.amount = 40
		g.lifetime = q[3]
		g.draw_pass_1 = _puff(q[1], q[0], q[2])
		g.visibility_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
		add_child(g)
		g.global_position = p
		g.emitting = true
		get_tree().create_timer(float(q[3]) + 1.0).timeout.connect(g.queue_free)

## the white clouds that roll over the ground from under the table
func _cloud(p: Vector3, r: float) -> void:
	var g := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(1, 0.12, 0)
	pm.spread = 180.0
	pm.flatness = 0.86
	pm.initial_velocity_min = r * 6.0
	pm.initial_velocity_max = r * 17.0
	pm.gravity = Vector3(0, 0.9, 0)
	pm.damping_min = 2.5
	pm.damping_max = 5.0
	pm.scale_min = 0.8
	pm.scale_max = 2.2
	g.process_material = pm
	g.amount = 130 if not Settings.is_lowend() else 70
	g.lifetime = 9.0
	g.draw_pass_1 = _puff(r * 7.0, Color(0.93, 0.93, 0.94, 0.55), false)
	g.visibility_aabb = AABB(Vector3(-250, -20, -250), Vector3(500, 160, 500))
	add_child(g)
	g.global_position = p + Vector3(0, 1.0, 0)
	get_tree().create_timer(8.0).timeout.connect(func() -> void:
		if is_instance_valid(g):
			g.emitting = false)
	get_tree().create_timer(18.0).timeout.connect(func() -> void:
		if is_instance_valid(g):
			g.queue_free())

func _shake(p: Vector3, k: float) -> void:
	var d := world.player.global_position.distance_to(p)
	if d < 1400.0 and k > 0.02 and world.interactions.inside == null:
		world.player.shake(k * (1.0 - d / 1400.0) * 0.5)

## a stage that is empty: falls into the sea, or comes back and lands
func _let_fall(n: Node3D, v: Vector3, back: bool) -> void:
	var xf := n.global_transform
	n.get_parent().remove_child(n)
	add_child(n)
	n.global_transform = xf
	var tw := n.create_tween()
	if not back:
		var to := xf.origin + v * 6.0 + Vector3(60, -xf.origin.y - 30.0, 40)
		tw.set_parallel(true)
		tw.tween_method(func(k: float) -> void: n.global_position = xf.origin.lerp(xf.origin + v * 2.0, k * (1.0 - k) * 2.0).lerp(to, k * k), 0.0, 1.0, 13.0)
		tw.tween_property(n, "rotation", n.rotation + Vector3(3.0, 1.0, 5.0), 13.0)
		tw.chain().tween_callback(n.queue_free)
		return
	var land := at(LZ) + Vector3(0, float(Cosmos.SIZES[int(fly["p"]["size"])][1]) * 0.55, 0)
	var r := float(Cosmos.SIZES[int(fly["p"]["size"])][1]) * 0.5
	var fire := [{}]
	tw.tween_method(func(k: float) -> void:
		var e := 1.0 - pow(1.0 - k, 2.2)
		n.global_position = xf.origin.lerp(land, e) + Vector3(0, sin(k * PI) * 260.0 * (1.0 - k), 0)
		n.rotation = xf.basis.get_euler().lerp(Vector3.ZERO, clampf(k * 2.0, 0.0, 1.0))
		if k > 0.62 and (fire[0] as Dictionary).is_empty():
			fire[0] = _flame(r * 0.6, n, 0.0), 0.0, 1.0, 24.0)
	tw.tween_callback(func() -> void:
		for q in (fire[0] as Dictionary).values():
			(q as Node).queue_free()
		Audio.play_at("jump_land", land, 8.0, 0.5, 900.0)
		if world.map_pos().distance_to(land) < 3000.0:
			world.hud.notify("Первая ступень вернулась и села на площадку!", 4.0))
	tw.tween_interval(50.0)
	tw.tween_callback(n.queue_free)

func _over() -> void:
	var f := fly
	if f.has("node") and is_instance_valid(f["node"]):
		(f["node"] as Node).queue_free()
	fly = {}
	_cool = 25.0
	_stand_id = -1
	_look(false)
	lab.text = ""
	Cosmos.finish(f)
	if f["see"]:
		world.hud.notify("Выход на орбиту подтверждён!" if f["ok"] else "Авария ракеты. Причину ищут.", 5.0, UIStyle.MONEY if f["ok"] else Color(1.0, 0.5, 0.4))
		Audio.play("mission_pass" if f["ok"] else "mission_fail", -6.0)

# ------------------------------------------------------------------ the camera that follows it
func _unhandled_input(e: InputEvent) -> void:
	if not fly.is_empty() and bool(fly.get("see", false)) and e.is_action_pressed("camera_toggle") and world.hud.overlay == null and world.player.vehicle == null:
		get_viewport().set_input_as_handled()
		_look(cam == null)

func _look(on: bool) -> void:
	if on and cam == null:
		cam = Camera3D.new()
		cam.far = 7000.0
		cam.fov = 62.0
		add_child(cam)
		cam.global_position = at(PAD + Vector3(-70, 0, 120)) + Vector3(0, 9, 0)
		cam.make_current()
		world.player.input_enabled = false
	elif not on and cam != null:
		cam.queue_free()
		cam = null
		world.player.input_enabled = true
		world.player.camera.make_current()

func _watch() -> void:
	if cam == null or not fly.has("node"):
		return
	var q := (fly["node"] as Node3D).global_position + Vector3(0, float(fly["h"]) * 0.4, 0)
	var t: float = fly["t"]
	if t > 9.0:
		var k := clampf((t - 9.0) / 5.0, 0.0, 1.0)
		cam.global_position = cam.global_position.lerp(q + Vector3(-60, -34, 95) * (0.7 + float(fly["h"]) / 70.0), k * 0.2 + 0.02)
	if cam.global_position.distance_to(q) > 1.0:
		cam.look_at(q, Vector3.UP)

# ------------------------------------------------------------------ satellites over the city at night
func _pass_over() -> void:
	var n := mini(Cosmos.sats().size(), 6) if Cosmos.has() and world.sky.lights_on > 0.6 and world.interactions.inside == null else 0
	while _dots.size() > n:
		(_dots.pop_back() as Node).queue_free()
	while _dots.size() < n:
		var m := MeshInstance3D.new()
		m.mesh = _puff(26.0, Color(1.0, 1.0, 0.95, 0.95), true)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_dots.append(m)
	if n == 0:
		return
	var c := get_viewport().get_camera_3d()
	if c == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	for i in n:
		var a := fposmod(t * (0.012 + 0.002 * i) + i * 1.9, PI)
		var dir := Vector3(cos(a), sin(a), 0).rotated(Vector3.UP, i * 1.1)
		(_dots[i] as Node3D).global_position = c.global_position + dir * 3600.0

# ------------------------------------------------------------------ the station
const VISIT := 250000

func _visit() -> void:
	if Cosmos.sats("stat").is_empty() or world.interactions.busy():
		return
	if world.missions.active != null or Game.wanted > 0 or world.jobs.active():
		world.hud.notify("Сейчас нельзя: закончите дела.")
		return
	if not Game.spend(VISIT, "Полёт на станцию"):
		world.hud.notify("Не хватает денег")
		return
	var it := world.interactions
	it.set_busy(true)
	Audio.play("rocket_launch", 0.0, 0.5)
	await world.hud.fade(1.0, 0.8)
	Game.skip_hours(3.0)
	if not is_instance_valid(_room):
		_room = _make_room()
	it._return_pos = at(CTRL + Vector3(-12, 0.4, 17))
	it._return_yaw = 0.0
	it.inside = null
	it._go_in({"root": _room, "spawn": ROOM + Vector3(0, 0.1, 9), "npcs": [[ROOM + Vector3(-1.4, 0.1, -3), PI * 0.5, "idle", "cosmonaut"], [ROOM + Vector3(1.4, 0.1, -7), -PI * 0.5, "idle", "cosmonaut"]], "points": [], "type": "parking", "prompt": _in_orbit,
		"on_leave": func() -> void: pass, "poi": world.gen.poi_by_id["port_" + Cosmos.ID]}, "parking")
	Progress.count("orbit")
	Progress.add_xp(120)
	await world.hud.fade(0.0, 0.8)
	it.set_busy(false)
	world.hud.notify("Орбитальная станция. Земля под вами!", 5.0)

func _in_orbit(p: Vector3) -> Dictionary:
	var q := p - ROOM
	if q.z > 9.6:
		return {"text": "Вернуться на Землю", "action": "life", "cb": func() -> void: world.interactions.leave_interior()}
	if q.z < -8.6:
		return {"text": "Смотреть на Землю в телескоп", "action": "life", "cb": _peek}
	if absf(q.z + 1.0) < 1.6 and q.x > 0.6:
		return {"text": "Провести опыт в невесомости", "action": "life", "cb": _test}
	return {}

func _peek() -> void:
	world.hud.notify("Видно весь архипелаг: Сан-Мирадо, Аврору и огни вашего космодрома.", 4.0)
	Progress.add_xp(5)

func _test() -> void:
	if int(Cosmos.co().get("test", -1)) == Game.day:
		world.hud.notify("Сегодня опыт уже проведён. Образцам нужно время.")
		return
	Cosmos.co()["test"] = Game.day
	var got := 60000 + randi() % 60000
	Cosmos.co()["day"]["visits"] = float(Cosmos.co()["day"]["visits"]) + got
	Progress.add_xp(80)
	world.hud.notify("Опыт удался: учёные заплатят $%s." % Life.fmt(got), 4.0, UIStyle.MONEY)

func _make_room() -> Node3D:
	var col := world.builder.new_collider(self)
	var k := BuildKit.new(Transform3D(Basis(), ROOM), col)
	k.indoor = true
	var wall := Color(0.86, 0.88, 0.9)
	k.box(Vector3(-2.4, -0.3, -11), Vector3(2.4, 0.0, 11), Color(0.4, 0.43, 0.48))
	k.box(Vector3(-2.4, 2.8, -11), Vector3(2.4, 3.0, 11), wall)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(minf(s * 2.4, s * 2.6), 0, -11), Vector3(maxf(s * 2.4, s * 2.6), 0.9, 11), wall)
		k.box(Vector3(minf(s * 2.4, s * 2.6), 2.2, -11), Vector3(maxf(s * 2.4, s * 2.6), 2.9, 11), wall)
		for i in 8:
			var z := -11.0 + i * 3.0
			k.box(Vector3(minf(s * 2.4, s * 2.6), 0.9, z), Vector3(maxf(s * 2.4, s * 2.6), 2.2, z + 1.0), wall)
		k.pane(Vector3(minf(s * 2.45, s * 2.5), 0.9, -11), Vector3(maxf(s * 2.45, s * 2.5), 2.2, 11), Color(0.6, 0.8, 1.0, 0.08))
		k.glow(Vector3(s * 1.5 - 0.1, 2.74, -10), Vector3(s * 1.5 + 0.1, 2.78, 10), Color(0.95, 0.98, 1.0))
	k.box(Vector3(-2.6, 0, 11), Vector3(2.6, 3, 11.2), wall)
	k.box(Vector3(-1, 0, 10.9), Vector3(1, 2.2, 11), Color(0.25, 0.3, 0.38), false)
	k.text("Спускаемый аппарат", Vector3(0, 2.45, 10.88), 0.22, Color(0.9, 0.5, 0.2), PI, 20.0)
	k.pane(Vector3(-2.4, 0.0, -11.1), Vector3(2.4, 2.8, -11.0), Color(0.6, 0.8, 1.0, 0.06))
	k.cyl(Vector3(0, 0, -10.2), Vector3(0, 1.1, -10.2), 0.09, STEEL, "metal")
	k.cyl(Vector3(0, 1.1, -10.0), Vector3(0, 1.3, -10.7), 0.13, WHITE, "gloss")
	for z2: float in [-1.8, 4.0]:          # racks with screens
		k.box(Vector3(1.75, 0, z2), Vector3(2.4, 1.9, z2 + 1.6), Color(0.7, 0.72, 0.75))
		k.glow(Vector3(1.72, 1.1, z2 + 0.15), Vector3(1.75, 1.6, z2 + 0.75), Color(0.3, 0.8, 1.0))
		k.glow(Vector3(1.72, 1.1, z2 + 0.85), Vector3(1.75, 1.6, z2 + 1.45), Color(0.4, 1.0, 0.6))
	for z3: float in [-6.0, 0.0, 6.0]:
		k.lamp(Vector3(0, 2.5, z3), 7.0, 1.2, Color(0.95, 0.98, 1.0))
	var n := k.finish()
	n.position = ROOM
	for l: OmniLight3D in k.lamps:
		l.visible = true
	# the sky without air, the earth below
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
float h(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
varying vec3 d;
void vertex() { d = normalize(VERTEX); }
void fragment() { vec3 q = floor(normalize(d) * 190.0); float s = step(0.9985, h(q)); ALBEDO = vec3(s) * (0.4 + 0.6 * h(q + 7.0)) + vec3(0.004, 0.006, 0.014); }"""
	_ball(n, 560.0, Vector3.ZERO, sh)
	var eh := Shader.new()
	eh.code = """shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
varying vec3 d;
float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y), mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
float fb(vec3 p) { return n(p) * 0.5 + n(p * 2.1) * 0.25 + n(p * 4.3) * 0.13 + n(p * 8.7) * 0.07; }
void vertex() { d = normalize(VERTEX); }
void fragment() {
	float a = TIME * 0.006; vec3 q = vec3(d.x * cos(a) - d.z * sin(a), d.y, d.x * sin(a) + d.z * cos(a));
	float l = smoothstep(0.5, 0.54, fb(q * 5.0));
	vec3 c = mix(mix(vec3(0.02, 0.1, 0.32), vec3(0.05, 0.3, 0.5), fb(q * 9.0)), mix(vec3(0.16, 0.36, 0.14), vec3(0.62, 0.54, 0.34), fb(q * 14.0)), l);
	c = mix(c, vec3(0.97), smoothstep(0.47, 0.66, fb(q * 7.0 + vec3(TIME * 0.01, 3.0, 0.0))) * 0.9);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(c, vec3(0.45, 0.7, 1.0), rim * 0.85);
}"""
	_ball(n, 200.0, Vector3(-139, -206, -168), eh)
	return n

static func _ball(parent: Node3D, r: float, p: Vector3, sh: Shader) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 64
	s.rings = 40
	m.mesh = s
	var mt := ShaderMaterial.new()
	mt.shader = sh
	m.material_override = mt
	m.position = p
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
