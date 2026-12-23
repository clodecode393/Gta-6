class_name RoboWorld
extends Node3D
## The robot plant: the building at the farm road and the hall inside with belts, arms that move, things that turn into goods,
## the quality table and the store.

const SITE := Vector3(-548, 4.0, -1655)          # the gate looks west, at the road
const ORIGIN := Vector3(9000, 900, 9000)
const L := 40.0
const B := 25.0
const H := 9.0
const X0 := -25.0                                # belts from here
const X1 := 25.0                                 # to here
const STEP := 7.6

var world: GameWorld
var out := {}                                    # {node, col, sig} the building
var root: Node3D
var col: StaticCollider
var _t := 0.0
var _clock := 0.0
var _arms: Array = []                            # [upper, fore, line, phase]
var _belt: Array = []                            # [MeshInstance3D, line, metres]
var _sig := ""
var _looks := {}                                 # goods -> [raw, thing, box]
var check := {}                                  # the quality table at work

func setup(w: GameWorld) -> void:
	world = w

func _exit_tree() -> void:
	_drop_site()
	_free_room()

static func line_z(i: int) -> float:
	return (i - 2.5) * STEP

func _sig_now() -> String:
	var s := "%s %d %d %d" % [Robo.title(), int(Robo.st()["check"]), int(Robo.st()["store"]), int(Robo.st()["men"])] if Robo.has() else ""
	for l: Dictionary in Robo.lines() if Robo.has() else []:
		s += " %s%d%s%s" % [l["k"], int(l["lv"]), bool(l["on"]), float(l["down"]) > 0.0]
	return s

func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	if root != null and is_instance_valid(root):
		_clock += delta
		_work(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if world.interactions.inside != null:
		if root != null and is_instance_valid(root) and _sig_now() != _sig and check.is_empty() and not world.interactions.busy():
			_rebuild()
		return
	var d := world.player.global_position.distance_to(SITE)
	var sig := "%s %d" % [Robo.has(), Robo.lines().size() if Robo.has() else 0]
	if d < 420.0:
		if out.is_empty() or String(out["sig"]) != sig:
			_drop_site()
			_make_site(sig)
	elif d > 480.0:
		_drop_site()

# ------------------------------------------------------------------ outside
func _drop_site() -> void:
	if out.is_empty():
		return
	if world.life != null:
		world.life.remove_point("robo_door")
	(out["col"] as StaticCollider).free_all()
	if world.builder != null:
		world.builder.colliders.erase(out["col"])
	if is_instance_valid(out["node"]):
		(out["node"] as Node).queue_free()
	out = {}

func _make_site(sig: String) -> void:
	var cl := world.builder.new_collider(self)
	var y := -99.0
	for x: float in [-22.0, 0.0, 26.0]:
		for z: float in [-22.0, 0.0, 22.0]:
			y = maxf(y, world.gen.height_at(SITE.x + x, SITE.z + z))
	var k := BuildKit.new(Transform3D(Basis(), Vector3(SITE.x, y + 0.05, SITE.z)), cl)
	var wall := Color(0.86, 0.88, 0.9)
	var acc := Color(0.95, 0.5, 0.1)
	k.box(Vector3(-14, -3, -20), Vector3(26, 0.15, 20), Color(0.55, 0.56, 0.58))
	k.box(Vector3(-12, 0.15, -18), Vector3(24, 10, 18), wall)
	k.box(Vector3(-12.3, 8.2, -18.3), Vector3(24.3, 9.2, 18.3), acc, false)
	k.box(Vector3(-12.6, 10, -18.6), Vector3(24.6, 10.5, 18.6), Color(0.3, 0.32, 0.36))
	for i in 4:          # saw roof, the sign of a plant
		k.box_t(Transform3D(Basis(Vector3.BACK, 0.35), Vector3(-8.0 + i * 9.0, 11.2, 0)), Vector3(7.5, 0.4, 34), Color(0.4, 0.44, 0.5))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(-12.15, 0.15, s * 11.0 - 2.6), Vector3(-11.95, 5.0, s * 11.0 + 2.6), Color(0.4, 0.43, 0.48), false)
		for j in 6:
			k.box(Vector3(-12.2, 0.7 + j * 0.75, s * 11.0 - 2.5), Vector3(-12.14, 0.78 + j * 0.75, s * 11.0 + 2.5), Color(0.3, 0.32, 0.36), false)
	k.box(Vector3(-14.4, 0.15, -3), Vector3(-12, 3.4, 3), Color(0.2, 0.3, 0.38))
	k.box(Vector3(-14.5, 0.15, -1.2), Vector3(-14.38, 2.7, 1.2), Color(0.5, 0.75, 0.85), false, "gloss")
	k.text(Robo.title(), Vector3(-12.4, 6.7, 0), 1.7, Color(1.0, 0.75, 0.35), -PI * 0.5, 260.0, true, 26.0)
	for t in 3:
		k.cyl(Vector3(20.0 - t * 5.0, 0.15, 21.6), Vector3(20.0 - t * 5.0, 9.0, 21.6), 1.6, Color(0.8, 0.82, 0.85), "metal", 16, true)
	k.box(Vector3(6, -3, 19.6), Vector3(23, 0.15, 23.6), Color(0.55, 0.56, 0.58))
	k.flat(Rect2(-46.2, -4, 32.4, 8), 0.02, Color(0.24, 0.25, 0.27), "matte", 2.0)
	if Robo.has() and not Robo.lines().is_empty():
		for v: float in [-11.0, 11.0]:
			var n0 := EmpireWorld.car_node({"model": "hauler", "color": "e5e7eb"}, true)
			n0.position = Vector3(-18.5, 0.05, v)
			n0.rotation.y = PI * 0.5
			k.root.add_child(n0)
			k.col.add_box(k.xf * Transform3D(Basis(), Vector3(-18.5, 1.4, v)), Vector3(6.5, 2.8, 2.4))
		k.box(Vector3(-26, -3, -13.5), Vector3(-14, 0.03, 13.5), Color(0.32, 0.33, 0.35))
	k.lamp(Vector3(-16, 5, 0), 20.0, 1.7, Color(1.0, 0.92, 0.78))
	var pt := k.xf * Vector3(-16.4, 0.2, 0)
	world.life.add_point("robo_door", pt, 4.0, func() -> String: return "Войти на завод" if Robo.has() else "Купить завод роботов: $%s" % Life.fmt(Robo.PRICE), func() -> void:
		if Robo.has():
			go()
		else:
			world.hud.open_phone("firm", "robo"))
	var n := k.finish()
	n.transform = k.xf
	add_child(n)
	for l: OmniLight3D in k.lamps:
		l.visible = true
	out = {"node": n, "col": cl, "sig": sig, "y": y}

func door() -> Vector3:
	return Vector3(SITE.x - 18.0, world.gen.height_at(SITE.x - 18.0, SITE.z) + 0.5, SITE.z)

# ------------------------------------------------------------------ inside
func go() -> void:
	var it := world.interactions
	if it.busy() or world.player.dead or world.respawning:
		return
	it.set_busy(true)
	Audio.play("door_open", -6.0)
	await world.hud.fade(1.0, 0.3)
	if not world.respawning and not world.player.dead:
		_enter()
	await world.hud.fade(0.0, 0.35)
	it.set_busy(false)

func _enter() -> void:
	var it := world.interactions
	_free_room()
	var npcs := []
	root = _make_hall(npcs)
	it._return_pos = door()
	it._return_yaw = PI * 0.5
	it.inside = null
	it._go_in({"root": root, "spawn": ORIGIN + Vector3(-L + 4.0, 0.15, 0), "npcs": npcs, "points": [], "type": "parking", "prompt": _prompt, "on_leave": _free_room,
		"poi": world.gen.poi_by_id["port_" + OwnCity.ID]}, "parking")
	world.player.yaw = -PI * 0.5
	world.player.rotation.y = -PI * 0.5

func _rebuild() -> void:
	var old := root
	var c := col
	_arms.clear()
	_belt.clear()
	root = _make_hall([])
	if is_instance_valid(old) and old.get_parent() != null:
		old.get_parent().add_child(root)          # (or the new hall would never be seen)
	world.interactions.inside["root"] = root
	if is_instance_valid(old):
		old.queue_free()
	if c != null:
		c.free_all()
		world.builder.colliders.erase(c)

func _free_room() -> void:
	check = {}
	_arms.clear()
	_belt.clear()
	if col != null:
		col.free_all()
		if world != null and world.builder != null:
			world.builder.colliders.erase(col)
	col = null
	if root != null and is_instance_valid(root):
		root.queue_free()
	root = null

const TABLE := Vector3(-30.0, 0, 17.0)

func _prompt(p: Vector3) -> Dictionary:
	var q := p - ORIGIN
	if not check.is_empty():
		return {"text": "Брак? Снять с ленты!  •  %d из %d  •  верно: %d" % [mini(int(check["i"]) + 1, 14), 14, int(check["right"])], "action": "life", "cb": _throw_out}
	if q.x < -L + 3.0 and absf(q.z) < 3.0:
		return {"text": "На улицу", "action": "life", "cb": func() -> void: world.interactions.leave_interior()}
	if q.distance_to(TABLE + Vector3(0, 0, -2.2)) < 3.0:
		return {"text": "Встать к столу контроля качества" if not Robo.lines().is_empty() else "Контроль качества: сначала нужна линия", "action": "life", "cb": _start_check}
	if q.x < -L + 9.0 and absf(q.z) > 6.0 and q.z < 0.0:
		return {"text": "Пульт управления заводом", "action": "life", "cb": func() -> void: world.hud.open_phone("firm", "robo")}
	for i in Robo.lines().size():
		if absf(q.z - line_z(i)) < 2.6 and absf(q.x - X0 + 2.0) < 3.0:
			var l: Dictionary = Robo.lines()[i]
			if float(l["down"]) > 0.0:
				return {"text": "Починить линию %d" % (i + 1), "action": "life", "cb": _repair.bind(i)}
			return {"text": "Линия %d: %s  •  %s" % [i + 1, Lang.t(String(Robo.GOODS[l["k"]][0])), Lang.t("остановить" if bool(l["on"]) else "запустить")], "action": "life", "cb": func() -> void:
				l["on"] = not bool(l["on"])
				Robo.rev += 1
				Audio.play("ui_click", -8.0)}
	if q.x > X1 + 3.0:
		return {"text": "Склад: %d из %d паллет. Продать товар" % [int(Robo.pallets()), int(Robo.room())], "action": "life", "cb": func() -> void: world.hud.open_phone("firm", "robo")}
	return {}

func _repair(i: int) -> void:
	if world.interactions.busy():
		return
	var pl := world.player
	world.interactions.set_busy(true)
	pl.input_enabled = false
	pl.work_anim = "work"
	Audio.play("ui_click", -6.0)
	await get_tree().create_timer(3.0).timeout
	pl.work_anim = ""
	pl.input_enabled = true
	world.interactions.set_busy(false)
	if i < Robo.lines().size() and root != null:
		Robo.lines()[i]["down"] = 0.0
		Robo.rev += 1
		Progress.add_xp(20, "work")
		world.hud.notify("Линия снова работает!", 3.0, UIStyle.MONEY)

func _make_hall(npcs: Array) -> Node3D:
	_sig = _sig_now()
	col = world.builder.new_collider(self)
	var k := BuildKit.new(Transform3D(Basis(), ORIGIN), col)
	k.indoor = true
	var steel := Color(0.6, 0.63, 0.67)
	k.box(Vector3(-L, -0.3, -B), Vector3(L, 0.0, B), Color(0.52, 0.55, 0.58))
	k.box(Vector3(-L, H, -B), Vector3(L, H + 0.3, B), Color(0.32, 0.35, 0.4), false)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(-L, 0, minf(s * B, s * (B + 0.4))), Vector3(L, H, maxf(s * B, s * (B + 0.4))), Color(0.86, 0.88, 0.9))
		k.box(Vector3(minf(s * L, s * (L + 0.4)), 0, -B), Vector3(maxf(s * L, s * (L + 0.4)), H, B), Color(0.86, 0.88, 0.9))
		k.box(Vector3(-L, 2.6, minf(s * (B - 0.05), s * B)), Vector3(L, 3.0, maxf(s * (B - 0.05), s * B)), Color(0.95, 0.5, 0.1), false)
	for x in range(-32, 33, 16):
		k.beam(Vector3(x, H - 0.5, -B), Vector3(x, H - 0.5, B), 0.5, Color(0.25, 0.27, 0.3))
		for z: float in [-15.0, 0.0, 15.0]:
			k.glow(Vector3(x - 3.0, H - 0.9, z - 0.3), Vector3(x + 3.0, H - 0.8, z + 0.3), Color(0.95, 0.98, 1.0))
	for lx: float in [-28.0, -6.0, 16.0, 34.0]:
		k.lamp(Vector3(lx, H - 2.0, 0), 26.0, 1.5, Color(0.96, 0.98, 1.0))
	k.box(Vector3(-L, 0, -1.4), Vector3(-L + 0.1, 3.0, 1.4), Color(0.45, 0.65, 0.75), false, "gloss")
	k.text(Robo.title(), Vector3(-L + 0.12, 5.4, 0), 1.3, Color(0.95, 0.5, 0.1), PI * 0.5, 90.0)
	k.paint(Rect2(-L + 1.0, -B + 1.0, 0.15, B * 2.0 - 2.0), 0.02, Color(0.95, 0.8, 0.2))
	# the control desk
	k.box(Vector3(-L + 2.0, 0, -15), Vector3(-L + 4.0, 1.1, -7), Color(0.25, 0.28, 0.33))
	for m in 3:
		k.box(Vector3(-L + 1.0, 1.7, -14.6 + m * 2.6), Vector3(-L + 1.1, 3.2, -12.4 + m * 2.6), Color(0.05, 0.05, 0.07), false)
		k.glow(Vector3(-L + 1.1, 1.8, -14.5 + m * 2.6), Vector3(-L + 1.14, 3.1, -12.5 + m * 2.6), [Color(0.2, 0.7, 0.95), Color(0.25, 0.85, 0.5), Color(0.95, 0.65, 0.2)][m])
	var ls := Robo.lines()
	for i in Robo.MOST:
		_line(k, i, ls[i] if i < ls.size() else {}, steel)
	_store(k, steel)
	# the quality table with its short belt
	k.box(TABLE + Vector3(-4.5, 0, -0.6), TABLE + Vector3(4.5, 0.95, 0.6), Color(0.2, 0.22, 0.25))
	k.box(TABLE + Vector3(-4.5, 0.95, -0.45), TABLE + Vector3(4.5, 1.0, 0.45), Color(0.08, 0.08, 0.09), false)
	k.box(TABLE + Vector3(-0.8, 1.0, 0.6), TABLE + Vector3(0.8, 2.6, 0.75), Color(0.75, 0.78, 0.82))
	k.glow(TABLE + Vector3(-0.7, 2.3, 0.4), TABLE + Vector3(0.7, 2.4, 0.6), Color(0.8, 1.0, 0.9))
	k.text("Контроль качества", TABLE + Vector3(0, 3.1, 0.7), 0.5, Color(0.1, 0.35, 0.3), PI, 45.0)
	var men := int(Robo.st()["men"])
	for e in mini(men, 5):
		npcs.append([ORIGIN + Vector3(-18.0 + e * 9.0, 0.05, line_z(e % 5) + STEP * 0.5), e * 1.3, "idle", "worker"])
	npcs.append([ORIGIN + Vector3(-L + 5.2, 0.05, -11.0), -PI * 0.5 + PI, "idle", "clerk"])
	var n := k.finish()
	n.position = ORIGIN
	for lm: OmniLight3D in k.lamps:
		lm.visible = true
	for i2 in ls.size():
		_machines(n, i2, ls[i2])
	return n

func _line(k: BuildKit, i: int, l: Dictionary, steel: Color) -> void:
	var z := line_z(i)
	if l.is_empty():
		k.paint(Rect2(X0, z - 1.4, X1 - X0, 0.12), 0.02, Color(0.95, 0.8, 0.2))
		k.paint(Rect2(X0, z + 1.3, X1 - X0, 0.12), 0.02, Color(0.95, 0.8, 0.2))
		k.text("Место для линии", Vector3(X0 + 1.0, 1.6, z), 0.5, Color(0.5, 0.45, 0.2), -PI * 0.5, 40.0)
		return
	var g: Array = Robo.GOODS[l["k"]]
	var c := Color.html(String(g[6]))
	k.box(Vector3(X0, 0, z - 0.7), Vector3(X1, 0.75, z + 0.7), Color(0.3, 0.33, 0.37))
	k.box(Vector3(X0, 0.75, z - 0.6), Vector3(X1, 0.8, z + 0.6), Color(0.07, 0.07, 0.08), false)
	for s: float in [-0.68, 0.68]:
		k.box(Vector3(X0, 0.75, z + s - 0.06), Vector3(X1, 0.92, z + s + 0.06), Color(0.95, 0.5, 0.1), false)
	# the press that shapes, the oven that paints, the box that packs
	for q: Array in [[-13.0, 2.4, Color(0.25, 0.4, 0.6)], [3.0, 3.4, Color(0.75, 0.78, 0.8)], [17.0, 2.0, Color(0.3, 0.55, 0.4)]]:
		var x: float = q[0]
		var w: float = q[1]
		k.box(Vector3(x - w, 0, z - 1.5), Vector3(x + w, 3.0, z - 0.72), q[2])
		k.box(Vector3(x - w, 0, z + 0.72), Vector3(x + w, 3.0, z + 1.5), q[2])
		k.box(Vector3(x - w, 1.9, z - 0.72), Vector3(x + w, 3.0, z + 0.72), q[2], false)
		k.glow(Vector3(x - w - 0.02, 2.2, z - 0.4), Vector3(x - w, 2.5, z + 0.4), Color(0.3, 1.0, 0.5) if float(l["down"]) <= 0.0 and bool(l["on"]) else Color(1.0, 0.25, 0.15))
	for a: float in [-20.0, -7.0, 10.0]:          # the feet of the arms
		k.cyl(Vector3(a, 0, z + 1.9), Vector3(a, 0.7, z + 1.9), 0.45, Color(0.2, 0.2, 0.23), "metal", 14, true)
	k.box(Vector3(X0 - 1.1, 0, z - 0.4), Vector3(X0 - 0.6, 1.3, z + 0.4), steel)
	k.glow(Vector3(X0 - 1.14, 0.95, z - 0.3), Vector3(X0 - 1.1, 1.25, z + 0.3), Color(0.35, 0.8, 1.0) if float(l["down"]) <= 0.0 else Color(1.0, 0.3, 0.2))
	k.text("%d  %s" % [i + 1, Lang.t(String(g[0]))], Vector3(-9.0, 4.2, z), 0.75, c.lerp(Color.WHITE, 0.35), -PI * 0.5, 60.0, true)
	k.box(Vector3(X1, 0, z - 1.0), Vector3(X1 + 2.0, 0.5, z + 1.0), Color(0.6, 0.45, 0.28))

func _store(k: BuildKit, _steel: Color) -> void:
	var full := clampf(Robo.pallets() / Robo.room(), 0.0, 1.0)
	var lv := int(Robo.st()["store"])
	var kinds: Array = (Robo.st()["stock"] as Dictionary).keys()
	for i in 6:
		var z := -21.0 + i * 8.4
		for lvl in lv + 1:
			var y := lvl * 2.0
			k.box(Vector3(L - 6.0, y + 1.86, z - 3.0), Vector3(L - 1.0, y + 1.94, z + 3.0), Color(0.95, 0.5, 0.1), false)
			for c in 2:
				if (i * 2 + c + lvl * 12) / (12.0 * (lv + 1)) < full:
					var g := Color.html(String(Robo.GOODS[kinds[(i + c) % kinds.size()]][6])) if not kinds.is_empty() else Color(0.7, 0.55, 0.35)
					k.box(Vector3(L - 5.6, y, z - 2.7 + c * 2.8), Vector3(L - 1.4, y + 1.4, z - 0.3 + c * 2.8), Color(0.7, 0.55, 0.35).lerp(g, 0.35), lvl == 0)
		for e: float in [-3.0, 3.0]:
			k.box(Vector3(L - 6.0, 0, z + e - 0.08), Vector3(L - 5.84, 2.0 * (lv + 1), z + e + 0.08), Color(0.15, 0.3, 0.55))
	k.text(Lang.t(String(Robo.STORE[lv][0])), Vector3(L - 0.1, H - 1.4, 0), 1.0, Color(0.2, 0.3, 0.45), -PI * 0.5, 70.0)

# ------------------------------------------------------------------ what moves
func _mesh_of(kind: String) -> Array:
	if _looks.has(kind):
		return _looks[kind]
	var c := Color.html(String(Robo.GOODS[kind][6]))
	var r := []
	for s in 3:
		var k := BuildKit.new(Transform3D(), null)
		if s == 0:
			k.box(Vector3(-0.3, 0, -0.3), Vector3(0.3, 0.35, 0.3), Color(0.55, 0.57, 0.6), false, "metal")
		elif s == 2:
			k.box(Vector3(-0.42, 0, -0.42), Vector3(0.42, 0.6, 0.42), Color(0.72, 0.55, 0.36), false)
			k.box(Vector3(-0.43, 0.05, -0.08), Vector3(0.43, 0.61, 0.08), Color(0.95, 0.5, 0.1), false)
		else:
			match kind:
				"engine":
					k.box(Vector3(-0.35, 0, -0.25), Vector3(0.35, 0.4, 0.25), c, false, "metal")
					for i in 4:
						k.cyl(Vector3(-0.26 + i * 0.17, 0.4, 0), Vector3(-0.26 + i * 0.17, 0.58, 0), 0.07, Color(0.85, 0.3, 0.2), "gloss")
				"disc":
					k.cyl(Vector3(0, 0, 0), Vector3(0, 0.2, 0), 0.36, c, "metal", 16)
					k.cyl(Vector3(0, 0.2, 0), Vector3(0, 0.23, 0), 0.12, Color(0.2, 0.2, 0.2), "metal", 10)
				"tyre":
					k.cyl(Vector3(0, 0, 0), Vector3(0, 0.26, 0), 0.4, c, "matte", 18)
					k.cyl(Vector3(0, 0.26, 0), Vector3(0, 0.27, 0), 0.22, Color(0.5, 0.5, 0.52), "metal", 14)
				"chip":
					k.box(Vector3(-0.36, 0, -0.28), Vector3(0.36, 0.05, 0.28), c, false)
					for i2 in 6:
						k.box(Vector3(-0.3 + (i2 % 3) * 0.22, 0.05, -0.2 + (i2 / 3) * 0.22), Vector3(-0.16 + (i2 % 3) * 0.22, 0.12, -0.06 + (i2 / 3) * 0.22), Color(0.08, 0.08, 0.1), false)
				"home":
					k.box(Vector3(-0.3, 0, -0.3), Vector3(0.3, 0.85, 0.3), c, false, "gloss")
					k.cyl(Vector3(-0.3, 0.42, 0), Vector3(-0.33, 0.42, 0), 0.2, Color(0.25, 0.4, 0.55), "gloss", 16)
				"build":
					for i3 in 6:
						k.box(Vector3(-0.38 + (i3 % 3) * 0.26, (i3 / 3) * 0.16, -0.3), Vector3(-0.15 + (i3 % 3) * 0.26, (i3 / 3) * 0.16 + 0.14, 0.3), c, false)
				_:
					k.cyl(Vector3(-0.3, 0.16, 0), Vector3(0.3, 0.16, 0), 0.15, c, "metal", 12)
					k.box(Vector3(-0.12, 0, -0.32), Vector3(0.12, 0.3, 0.32), c.darkened(0.2), false, "metal")
		r.append(k.finish())
	_looks[kind] = r
	for n: Node3D in r:          # (kept as patterns, they are never shown themselves)
		add_child(n)
		n.visible = false
	return r

func _machines(n: Node3D, i: int, l: Dictionary) -> void:
	var z := line_z(i)
	var clr := [Color(0.95, 0.5, 0.1), Color(0.95, 0.78, 0.15), Color(0.93, 0.95, 0.97)][int(l["lv"]) - 1] as Color
	for a: float in [-20.0, -7.0, 10.0]:
		var up := BuildKit.new(Transform3D(), null)
		up.cyl(Vector3(0, -0.1, 0), Vector3(0, 0.35, 0), 0.36, clr, "gloss", 14)
		up.beam(Vector3(0, 0.3, 0), Vector3(0, 1.7, 0.3), 0.3, clr, "gloss")
		up.ball(Vector3(0, 1.7, 0.3), Vector3(0.24, 0.24, 0.24), Color(0.2, 0.2, 0.23), "metal")
		var u := up.finish()
		var fo := BuildKit.new(Transform3D(), null)
		fo.beam(Vector3.ZERO, Vector3(0, -0.1, -1.6), 0.22, clr, "gloss")
		fo.beam(Vector3(0, -0.1, -1.6), Vector3(0, -0.7, -1.7), 0.12, Color(0.2, 0.2, 0.23))
		for s: float in [-0.1, 0.1]:
			fo.beam(Vector3(s, -0.7, -1.7), Vector3(s, -0.95, -1.7), 0.05, Color(0.75, 0.77, 0.8))
		var f := fo.finish()
		n.add_child(u)
		u.position = Vector3(a, 0.75, z + 1.9)
		u.add_child(f)
		f.position = Vector3(0, 1.7, 0.3)
		_arms.append([u, f, i, a * 0.7 + i])
	var looks := _mesh_of(l["k"])
	var many := 9
	for m in many:
		var holder := Node3D.new()
		n.add_child(holder)
		for s2 in 3:
			var c := (looks[s2] as Node3D).duplicate()
			holder.add_child(c)
		_belt.append([holder, i, m * (X1 - X0) / many])

func _work(delta: float) -> void:
	var ls := Robo.lines()
	for a: Array in _arms:
		if int(a[2]) >= ls.size():
			continue
		var l: Dictionary = ls[a[2]]
		if not bool(l["on"]) or float(l["down"]) > 0.0:
			continue
		var t: float = _clock * float(Robo.SPEED[int(l["lv"]) - 1]) * 1.5 + float(a[3])
		(a[0] as Node3D).rotation.y = sin(t) * 0.75
		(a[1] as Node3D).rotation.x = -0.22 + sin(t * 2.0 + 0.6) * 0.2
	for b: Array in _belt:
		var i: int = b[1]
		if i >= ls.size():
			continue
		var l2: Dictionary = ls[i]
		if bool(l2["on"]) and float(l2["down"]) <= 0.0:
			b[2] = fposmod(float(b[2]) + delta * 1.5 * Robo.SPEED[int(l2["lv"]) - 1], X1 - X0)
		var x := X0 + float(b[2])
		var n: Node3D = b[0]
		n.position = Vector3(x, 0.8, line_z(i))
		var s := 0 if x < -13.0 else (1 if x < 17.0 else 2)
		for c in 3:
			(n.get_child(c) as Node3D).visible = c == s
	if not check.is_empty():
		_check_step(delta)

# ------------------------------------------------------------------ the player at the quality table
func _start_check() -> void:
	if Robo.lines().is_empty() or not check.is_empty():
		return
	var pl := world.player
	pl.global_position = ORIGIN + TABLE + Vector3(0, 0.1, -1.7)
	pl.yaw = PI
	pl.rotation.y = PI
	pl.pitch = -0.25
	var on := []
	for l: Dictionary in Robo.lines():
		on.append(l["k"])
	check = {"i": -1, "x": 9.0, "node": null, "bad": false, "right": 0, "out": false, "kinds": on, "v": 3.0}
	world.hud.notify("Бракованные вещи помяты и с красной меткой. Снимайте их кнопкой E, хорошие не трогайте.", 6.0)

func _next_thing() -> void:
	if check["node"] != null and is_instance_valid(check["node"]):
		(check["node"] as Node).queue_free()
	check["i"] = int(check["i"]) + 1
	check["out"] = false
	check["x"] = -4.6
	check["v"] = 2.7 + int(check["i"]) * 0.17
	if int(check["i"]) >= 14:
		var pay := Robo.checked(int(check["right"]), 14)
		var good := int(check["right"]) >= 10
		check = {}
		world.hud.notify("Отличная смена! Брака сутки будет меньше. +$%d" % pay if good else "Смена окончена: +$%d. Нужно 10 верных из 14, чтобы брака стало меньше." % pay, 5.0, UIStyle.MONEY if good else Color.WHITE)
		return
	check["bad"] = randf() < 0.42
	var kind: String = check["kinds"][int(check["i"]) % (check["kinds"] as Array).size()]
	var h := Node3D.new()
	var c := (_mesh_of(kind)[1] as Node3D).duplicate() as Node3D
	c.visible = true
	h.add_child(c)
	if bool(check["bad"]):
		c.rotation = Vector3(0.25, 0.4, -0.3)
		c.scale = Vector3(1.0, 0.65, 1.12)
		var k := BuildKit.new(Transform3D(), null)
		k.box(Vector3(-0.1, 0.12, -0.46), Vector3(0.1, 0.3, -0.42), Color(0.95, 0.12, 0.1), false)
		h.add_child(k.finish())
	root.add_child(h)
	check["node"] = h
	h.position = TABLE + Vector3(-4.6, 1.0, 0)

func _check_step(delta: float) -> void:
	var pl := world.player
	if pl.global_position.distance_to(ORIGIN + TABLE + Vector3(0, 0, -1.7)) > 3.6 or pl.dead:
		if check["node"] != null and is_instance_valid(check["node"]):
			(check["node"] as Node).queue_free()
		check = {}
		world.hud.notify("Вы отошли от стола.")
		return
	check["x"] = float(check["x"]) + delta * float(check["v"])
	if float(check["x"]) > 4.6:
		if int(check["i"]) >= 0 and not bool(check["out"]):
			if bool(check["bad"]):
				Audio.play("ui_error", -10.0)
			else:
				check["right"] = int(check["right"]) + 1
		_next_thing()
		return
	var n: Node3D = check["node"]
	if n == null or not is_instance_valid(n):
		return
	if bool(check["out"]):
		n.position += Vector3(0, 2.0, 3.5) * delta
		n.rotation.x += 6.0 * delta
	else:
		n.position = TABLE + Vector3(-float(check["x"]), 1.0, 0)

func _throw_out() -> void:
	if check.is_empty() or int(check["i"]) < 0 or bool(check["out"]):
		return
	check["out"] = true
	if bool(check["bad"]):
		check["right"] = int(check["right"]) + 1
		Audio.play("checkpoint", -10.0)
	else:
		Audio.play("ui_error", -8.0)
