class_name UnderWorld
extends Node3D
## The underground city while the player is there: the hall and the levels below it, lifts, people, the platform with trains
## to San Mirado, and the motor tunnel with its two portals.

const ORIGIN := Vector3(8700, 760, 11700)          # the levels lie far off the map like all rooms
const TUBE := Vector3(10400, 300, 8500)            # the south end; it runs to +Z
const LONG := 760.0
const HOPE := Vector3(-1166, 4.0, -8060)           # the portal on the island: opens to the road from the pier (west)
const CITY := Vector3(-560, 4.0, -1712)            # the portal at the farm road north of San Mirado (west)
const L := 46.0                                    # half the length of a level
const B := 13.0                                    # half its depth
const H := 5.2

var world: GameWorld
var cur := -9                        # -9 outside, -1 the hall, 0… levels
var root: Node3D
var col: StaticCollider
var gates := {}                      # "hope" / "city" -> {node, col, sig}
var tube: Node3D
var _t := 0.0
var _tcol: StaticCollider
var _from := ""

func setup(w: GameWorld) -> void:
	world = w

func _exit_tree() -> void:
	for k in gates.keys():
		_drop_gate(k)
	_free_room()

func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if world.interactions.inside != null:
		if tube != null and is_instance_valid(tube):
			_in_tube()
		return
	var p := world.player.global_position
	for q: Array in [["hope", HOPE], ["city", CITY]]:
		var d := p.distance_to(q[1])
		var sig := "%s %s %d" % [UnderCity.has(), UnderCity.tunnel_open(), UnderCity.sys("light")]
		if d < 380.0 and (q[0] == "hope" or UnderCity.has() and (UnderCity.tunnel_open() or UnderCity.tunnel_dug())):
			if not gates.has(q[0]) or String(gates[q[0]]["sig"]) != sig:
				_drop_gate(q[0])
				_make_gate(q[0], q[1], sig)
		elif gates.has(q[0]) and (d > 450.0 or q[0] == "city" and not UnderCity.has()):
			_drop_gate(q[0])
	# a car that rolls into the mouth of the tunnel
	var v := world.player.vehicle
	if v != null and UnderCity.tunnel_open() and not world.interactions.busy() and v.kind in ["car", "bike"]:
		for q2: Array in [["hope", HOPE], ["city", CITY]]:
			var at := v.global_position - (q2[1] as Vector3)
			if absf(at.z) < 5.5 and at.x > 3.0 and at.x < 14.0 and absf(at.y) < 4.0:
				_drive_in(q2[0], v)
				return

# ------------------------------------------------------------------ the portals
func _drop_gate(k: String) -> void:
	if not gates.has(k):
		return
	var g: Dictionary = gates[k]
	gates.erase(k)
	if world.life != null:
		world.life.remove_point("under_" + k)
	(g["col"] as StaticCollider).free_all()
	if world.builder != null:
		world.builder.colliders.erase(g["col"])
	if is_instance_valid(g["node"]):
		(g["node"] as Node).queue_free()

func _make_gate(id: String, c: Vector3, sig: String) -> void:
	var cl := world.builder.new_collider(self)
	var y := world.gen.height_at(c.x, c.z)
	var k := BuildKit.new(Transform3D(Basis(), Vector3(c.x, y + 0.02, c.z)), cl)
	var conc := Color(0.66, 0.67, 0.69)
	var dark := Color(0.05, 0.05, 0.06)
	var open := UnderCity.tunnel_open()
	var w0 := -29.2 if id == "hope" else -35.2          # (as far as the edge of the road, not onto it)
	k.flat(Rect2(w0, -5, 4.0 - w0, 10), 0.06, Color(0.22, 0.23, 0.25), "matte", 0.06)          # the drive from the road
	for s: float in [-1.0, 1.0]:          # the mouth: walls, roof, a hill of concrete over it
		k.box(Vector3(2, 0, minf(s * 5.4, s * 6.6)), Vector3(22, 6.2, maxf(s * 5.4, s * 6.6)), conc)
		k.box(Vector3(-4, 0, minf(s * 5.4, s * 6.0)), Vector3(2, 1.0, maxf(s * 5.4, s * 6.0)), conc)
	k.box(Vector3(2, 5.6, -6.6), Vector3(22, 6.6, 6.6), conc)
	k.box(Vector3(20, 0, -6.6), Vector3(22, 5.6, 6.6), dark)
	k.flat(Rect2(4, -5.4, 16, 10.8), 0.06, dark, "matte", 0.06)
	k.box(Vector3(1.6, 5.4, -7), Vector3(2.0, 8.2, 7), Color(0.08, 0.2, 0.3), false)
	k.text(("Тоннель: Сан-Мирадо" if id == "hope" else "Тоннель: остров Надежды") if open else "Тоннель", Vector3(1.55, 6.9, 0), 0.95, Color(0.75, 0.95, 1.0), -PI * 0.5, 180.0, true, 13.0)
	if not open:
		k.box(Vector3(1.9, 0, -5.4), Vector3(2.2, 3.4, 5.4), Color(0.85, 0.65, 0.15))
		for i in 5:
			k.box(Vector3(1.86, 0.4 + i * 0.6, -5.4), Vector3(1.92, 0.65 + i * 0.6, 5.4), Color(0.12, 0.12, 0.12), false)
	else:
		for s2: float in [-3.4, 0.0, 3.4]:
			k.glow(Vector3(3, 5.5, s2 - 0.3), Vector3(19, 5.58, s2 + 0.3), Color(1.0, 0.9, 0.65))
	k.lamp(Vector3(-2, 5.0, 0), 22.0, 1.8, Color(1.0, 0.92, 0.75))
	var pt := Vector3.ZERO
	if id == "hope":          # the pavilion with the lifts for people
		k.box(Vector3(-4, 0, 14), Vector3(8, 0.2, 26), Color(0.75, 0.76, 0.78))
		k.box(Vector3(-4.4, 4.2, 13.6), Vector3(8.4, 4.6, 26.4), Color(0.1, 0.28, 0.36), false)
		for cn: Vector2 in [Vector2(-3.8, 14.2), Vector2(7.8, 14.2), Vector2(7.8, 25.8), Vector2(-3.8, 25.8)]:
			k.box(Vector3(cn.x - 0.2, 0, cn.y - 0.2), Vector3(cn.x + 0.2, 4.2, cn.y + 0.2), Color(0.9, 0.91, 0.93))
		for s3: float in [17.0, 20.0, 23.0]:
			k.box(Vector3(5.2, 0.2, s3 - 1.1), Vector3(7.4, 3.2, s3 + 1.1), Color(0.7, 0.72, 0.75))
			k.box(Vector3(5.12, 0.2, s3 - 0.8), Vector3(5.2, 2.6, s3 + 0.8), Color(0.35, 0.5, 0.58), false, "gloss")
		k.pane(Vector3(-4, 0.2, 13.95), Vector3(8, 4.2, 14.05))
		k.pane(Vector3(-4, 0.2, 25.95), Vector3(8, 4.2, 26.05))
		k.text(UnderCity.title() if UnderCity.has() else "Подземный город", Vector3(-4.46, 4.42, 20), 0.6, Color(0.7, 0.95, 1.0), -PI * 0.5, 160.0, true, 11.0)
		k.lamp(Vector3(1, 3.8, 20), 14.0, 1.6, Color(0.9, 0.97, 1.0))
		pt = k.xf * Vector3(2.5, 0.2, 20)
		world.life.add_point("under_hope", pt, 5.0, func() -> String: return "Лифт в подземный город" if UnderCity.has() else "Купить подземный город: $%s" % Life.fmt(UnderCity.PRICE), func() -> void:
			if UnderCity.has():
				_lift_menu()
			else:
				world.hud.open_phone("firm", "under"))
	var n := k.finish()
	n.transform = k.xf
	add_child(n)
	for l: OmniLight3D in k.lamps:
		l.visible = true
	gates[id] = {"node": n, "col": cl, "sig": sig}

func hall_door() -> Vector3:
	return Vector3(HOPE.x - 7.0, world.gen.height_at(HOPE.x, HOPE.z) + 0.4, HOPE.z + 20.0)

# ------------------------------------------------------------------ the levels
func _lift_menu() -> void:
	var items := []
	if cur != -9:
		items.append({"text": "На улицу", "act": func() -> void:
			world.hud.close_menu()
			leave()})
	if cur != -1:
		items.append({"text": "Вестибюль", "act": func() -> void:
			world.hud.close_menu()
			go(-1)})
	for i in UnderCity.levels().size():
		var l: Dictionary = UnderCity.levels()[i]
		if i == cur:
			continue
		var ready := float(l["left"]) <= 0.0
		items.append({"text": "Уровень −%d: %s%s" % [i + 1, Lang.t(String(UnderCity.KINDS[l["k"]][0])), "" if ready else " (" + Lang.t("строится") + ")"], "disabled": not ready, "act": func() -> void:
			world.hud.close_menu()
			go(i)})
	world.hud.open_menu("Лифт", items)

func go(i: int) -> void:
	var it := world.interactions
	if it.busy() or world.player.dead or world.respawning:
		return
	it.set_busy(true)
	Audio.play("door_open", -6.0)
	await world.hud.fade(1.0, 0.3)
	if not world.respawning and not world.player.dead:
		if it.inside != null:
			it.leave_interior(true)
		_enter(i)
	await world.hud.fade(0.0, 0.35)
	it.set_busy(false)
	if i >= 0:
		world.hud.notify("Уровень −%d: %s" % [i + 1, Lang.t(String(UnderCity.KINDS[UnderCity.levels()[i]["k"]][0]))], 3.0)

func _enter(i: int) -> void:
	var it := world.interactions
	_free_room()
	cur = i
	var npcs := []
	root = _make_level(i, npcs)
	it._return_pos = hall_door()
	it._return_yaw = PI * 0.5
	it.inside = null
	it._go_in({"root": root, "spawn": ORIGIN + Vector3(-L + 5.0, 0.15, 0), "npcs": npcs, "points": [], "type": "parking", "prompt": _prompt, "on_leave": func() -> void: _free_room(),
		"poi": world.gen.poi_by_id["port_" + OwnCity.ID]}, "parking")
	world.player.yaw = -PI * 0.5
	world.player.rotation.y = -PI * 0.5

func leave() -> void:
	world.interactions.leave_interior()

func _free_room() -> void:
	cur = -9
	for c: Variant in [col, _tcol]:
		if c != null:
			(c as StaticCollider).free_all()
			if world != null and world.builder != null:
				world.builder.colliders.erase(c)
	col = null
	_tcol = null
	for n: Variant in [root, tube]:
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	root = null
	tube = null

func _prompt(p: Vector3) -> Dictionary:
	var q := p - ORIGIN
	if q.x < -L + 6.5:
		return {"text": "Лифт", "action": "life", "cb": _lift_menu}
	if cur < 0:
		if q.x > L - 8.0:
			return {"text": "Управление подземным городом", "action": "life", "cb": func() -> void: world.hud.open_phone("firm", "under")}
		return {}
	match String(UnderCity.levels()[cur]["k"]) if cur < UnderCity.levels().size() else "":
		"shops":
			if absf(q.z) > 5.0:
				var k := clampi(int((q.x + L) / 11.5), 0, 7)
				if k % 2 == 0:
					return {"text": "Перекусить — $%d" % 14, "action": "life", "cb": func() -> void:
						if Game.spend(14, "Кафе"):
							Game.heal(35.0)
							world.hud.notify("Вкусно! Здоровье восстановлено.")}
				return {"text": "Аптечка — $%d" % 80, "action": "life", "cb": func() -> void:
					if Game.spend(80, "Аптека"):
						Game.heal(100.0)
						world.hud.notify("Вы здоровы.")}
		"metro":
			if q.z < -2.0:
				return {"text": "Поезд в Сан-Мирадо — $%d" % 3, "action": "life", "cb": _train}
		"garden":
			if q.length() < 7.0:
				return {"text": "Отдохнуть у фонтана", "action": "life", "cb": func() -> void:
					Game.skip_hours(1.0)
					Game.heal(60.0)
					world.hud.notify("Час в тишине. Вы отдохнули.")}
	return {}

func _train() -> void:
	var items := []
	for m: Dictionary in world.gen.metro:
		var to: Vector3 = m["pos"]
		var dv: Vector2 = m["dir"]
		items.append({"text": String(m["name"]), "act": func() -> void:
			world.hud.close_menu()
			if world.interactions.busy() or not Game.spend(3, "Билет на метро"):
				return
			world.interactions.set_busy(true)
			Audio.play("train_loop", -8.0)
			await world.hud.fade(1.0, 0.6)
			world.interactions.leave_interior(true)
			Game.skip_hours(0.4)
			var g := GameWorld.ground_at(to + Vector3(0, 3, 0))
			world.teleport(Vector3(to.x, (g if not is_nan(g) else to.y) + 0.4, to.z) + Vector3(dv.x, 0, dv.y) * 5.5, 0.0)
			await world.hud.fade(0.0, 0.6)
			world.interactions.set_busy(false)
			Progress.count("metro_rides")})
	world.hud.open_menu("Куда поедем?", items)

func _make_level(i: int, npcs: Array) -> Node3D:
	col = world.builder.new_collider(self)
	var k := BuildKit.new(Transform3D(Basis(), ORIGIN), col)
	k.indoor = true
	var l: Dictionary = UnderCity.levels()[i] if i >= 0 else {"k": "hall"}
	var kind := String(l["k"])
	var light := UnderCity.sys("light")
	var floor_c: Color = {"hall": Color(0.55, 0.56, 0.6), "live": Color(0.62, 0.56, 0.48), "shops": Color(0.78, 0.77, 0.74), "office": Color(0.42, 0.46, 0.52), "store": Color(0.5, 0.5, 0.48), "garage": Color(0.35, 0.36, 0.38), "metro": Color(0.6, 0.6, 0.62), "garden": Color(0.6, 0.58, 0.52)}[kind]
	var wall := Color(0.82, 0.83, 0.85) if kind != "store" else Color(0.62, 0.61, 0.58)
	k.box(Vector3(-L, -0.3, -B), Vector3(L, 0.0, B), floor_c)
	k.box(Vector3(-L, H, -B), Vector3(L, H + 0.3, B), Color(0.5, 0.52, 0.55), false)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(-L, 0, minf(s * B, s * (B + 0.4))), Vector3(L, H, maxf(s * B, s * (B + 0.4))), wall)
		k.box(Vector3(minf(s * L, s * (L + 0.4)), 0, -B), Vector3(maxf(s * L, s * (L + 0.4)), H, B), wall)
	# lamps: the better the lighting, the more daylight there is
	var c: Color = [Color(1.0, 0.86, 0.62), Color(1.0, 0.95, 0.85), Color(0.95, 0.98, 1.0)][light - 1]
	for x in range(int(-L) + 5, int(L), 10 if light == 1 else 7):
		k.glow(Vector3(x - 1.6, H - 0.06, -0.35 * light), Vector3(x + 1.6, H - 0.02, 0.35 * light), c)
	for x2: float in [-36.0, -18.0, 0.0, 18.0, 36.0]:
		k.lamp(Vector3(x2, H - 0.8, 0), 17.0, 0.85 + 0.45 * light, c)
	# lifts, the board, cameras and the guard
	for z: float in [-3.4, 0.0, 3.4]:
		k.box(Vector3(-L, 0, z - 1.3), Vector3(-L + 0.5, 3.2, z + 1.3), Color(0.7, 0.72, 0.75))
		k.box(Vector3(-L + 0.5, 0, z - 1.0), Vector3(-L + 0.55, 2.6, z + 1.0), Color(0.45, 0.5, 0.55), false, "metal")
		k.glow(Vector3(-L + 0.5, 2.8, z - 0.25), Vector3(-L + 0.56, 3.0, z + 0.25), Color(0.4, 1.0, 0.6))
	k.text(UnderCity.title() if i < 0 else "−%d  %s" % [i + 1, Lang.t(String(UnderCity.KINDS[kind][0]))], Vector3(-L + 0.6, 4.2, 0), 0.62, Color(0.12, 0.3, 0.42), PI * 0.5, 70.0)
	for cc in UnderCity.sys("guard") * 2:
		k.box(Vector3(-30 + cc * 14.0, H - 0.7, B - 0.5), Vector3(-29.6 + cc * 14.0, H - 0.4, B), Color(0.15, 0.15, 0.17), false)
		k.glow(Vector3(-29.86 + cc * 14.0, H - 0.6, B - 0.52), Vector3(-29.74 + cc * 14.0, H - 0.5, B - 0.5), Color(1.0, 0.2, 0.15))
	var who := func(x: float, z: float, yaw: float, anim := "idle", role := "guest") -> void: npcs.append([ORIGIN + Vector3(x, 0.05, z), yaw, anim, role])
	if UnderCity.sys("guard") >= 2:
		who.call(-L + 5.0, 8.0, PI * 0.5, "idle", "cop")
	var busy := int(ceilf(UnderCity.fill() * 6.0))
	match kind:
		"hall": _hall(k, who)
		"live": _homes(k, who, busy)
		"shops": _shops(k, who, busy)
		"office": _offices(k, who, busy)
		"store": _stores(k, who)
		"garage": _garage(k, who)
		"metro": _metro(k, who, busy)
		"garden": _garden(k, who, busy)
	var n := k.finish()
	n.position = ORIGIN
	for lm: OmniLight3D in k.lamps:
		lm.visible = true
	return n

const WOOD := Color(0.5, 0.35, 0.22)

func _hall(k: BuildKit, who: Callable) -> void:
	for x: float in [-24.0, 0.0, 24.0]:
		for z: float in [-7.0, 7.0]:
			k.cyl(Vector3(x, 0, z), Vector3(x, H, z), 0.7, Color(0.88, 0.89, 0.9), "gloss", 14, true)
	k.box(Vector3(L - 10, 0, -3), Vector3(L - 9, 1.1, 3), WOOD)
	k.box(Vector3(L - 0.6, 1.2, -9), Vector3(L - 0.5, 4.4, 9), Color(0.05, 0.08, 0.12), false)
	for i in UnderCity.MOST:          # the wall that shows the levels
		var l: Array = UnderCity.levels()
		var c := Color(0.16, 0.2, 0.26) if i >= l.size() else (Color(0.9, 0.7, 0.2) if float(l[i]["left"]) > 0.0 else Color(0.3, 0.85, 0.55))
		k.glow(Vector3(L - 0.66, 4.1 - i * 0.36, -8), Vector3(L - 0.6, 4.36 - i * 0.36, 1.5), c)
		if i < l.size():
			k.text("−%d  %s" % [i + 1, Lang.t(String(UnderCity.KINDS[l[i]["k"]][0]))], Vector3(L - 0.7, 4.23 - i * 0.36, 5.2), 0.24, Color.WHITE, -PI * 0.5, 40.0)
	for b in 5:
		k.box(Vector3(-20 + b * 9.0, 0, 9.5), Vector3(-17 + b * 9.0, 0.5, 10.4), WOOD)
		k.plant(Vector3(-15.5 + b * 9.0, 0, 10.0), true)
	who.call(L - 8.2, 0.0, -PI * 0.5, "idle", "clerk")
	who.call(-6.0, 3.0, 1.0)
	who.call(10.0, -4.0, 2.2)

func _homes(k: BuildKit, who: Callable, busy: int) -> void:
	for s: float in [-1.0, 1.0]:
		for i in 8:
			var x := -L + 9.0 + i * 10.5
			var z := s * (B - 4.0)
			k.box(Vector3(x, 0, minf(z, z + s * 0.2)), Vector3(x + 9.6, 3.4, maxf(z, z + s * 0.2)), [Color(0.85, 0.78, 0.68), Color(0.7, 0.78, 0.8), Color(0.82, 0.72, 0.7), Color(0.74, 0.8, 0.7)][(i + int(s + 1)) % 4])
			k.box(Vector3(x + 1.0, 0, z - s * 0.05), Vector3(x + 2.1, 2.2, z), WOOD, false)
			var lit := (i * 3 + int(s)) % 5 < busy
			k.glow(Vector3(x + 3.6, 1.0, z - s * 0.04), Vector3(x + 8.4, 2.4, z - s * 0.01), Color(1.0, 0.85, 0.55) if lit else Color(0.12, 0.14, 0.18))
			k.text(str(i + 1 + (8 if s > 0.0 else 0)), Vector3(x + 2.6, 1.8, z - s * 0.06), 0.3, Color(0.2, 0.2, 0.2), PI if s > 0.0 else 0.0, 25.0)
			k.plant(Vector3(x + 0.4, 0, z - s * 0.7))
			k.box(Vector3(x - 0.45, 3.4, minf(z, z + s * 4.0)), Vector3(x + 9.6, 3.6, maxf(z, z + s * 4.0)), Color(0.35, 0.36, 0.4), false)
	for b in 5:
		k.box(Vector3(-26 + b * 14.0, 0, -0.5), Vector3(-23 + b * 14.0, 0.48, 0.5), WOOD)
	for p in busy:
		who.call(-24.0 + p * 11.0, 2.4 if p % 2 == 0 else -2.4, p * 1.7)

func _shops(k: BuildKit, who: Callable, busy: int) -> void:
	var names := ["Кафе «Глубина»", "Аптека", "Пекарня", "Электроника", "Суши", "Книги", "Кофе", "Подарки"]
	for s: float in [-1.0, 1.0]:
		for i in 8:
			var x := -L + 4.0 + i * 11.0
			if i == 0:
				continue
			var z := s * (B - 5.0)
			var c: Color = [Color(0.95, 0.45, 0.35), Color(0.3, 0.75, 0.5), Color(0.95, 0.75, 0.3), Color(0.35, 0.6, 0.95)][(i + int(s + 1)) % 4]
			k.box(Vector3(x - 0.2, 0, minf(z, s * B)), Vector3(x + 0.2, H, maxf(z, s * B)), Color(0.86, 0.86, 0.84))
			k.box(Vector3(x, 3.2, minf(z, z + s * 0.3)), Vector3(x + 11.0, 4.1, maxf(z, z + s * 0.3)), c, false)
			k.text(names[(i + (3 if s > 0.0 else 0)) % 8], Vector3(x + 5.5, 3.65, z - s * 0.04), 0.5, Color.WHITE, PI if s > 0.0 else 0.0, 45.0, true, 10.0)
			k.box(Vector3(x + 1.0, 0, minf(s * (B - 1.2), s * (B - 0.6))), Vector3(x + 10.0, 2.2, maxf(s * (B - 1.2), s * (B - 0.6))), Color(0.75, 0.72, 0.66))
			for g in 6:
				k.box(Vector3(x + 1.4 + g * 1.4, 1.2, minf(s * (B - 1.5), s * (B - 1.2))), Vector3(x + 2.2 + g * 1.4, 1.7, maxf(s * (B - 1.5), s * (B - 1.2))), Color.from_hsv(fposmod(g * 0.17 + i * 0.31, 1.0), 0.6, 0.9), false)
			k.box(Vector3(x + 3.0, 0, s * (B - 3.0) - 0.4), Vector3(x + 7.0, 1.05, s * (B - 3.0) + 0.4), WOOD)
	for p in busy + 2:
		who.call(-26.0 + p * 8.0, 4.0 if p % 2 == 0 else -4.0, 0.0 if p % 2 == 0 else PI)

func _offices(k: BuildKit, who: Callable, busy: int) -> void:
	for s: float in [-1.0, 1.0]:
		for i in 9:
			var x := -L + 10.0 + i * 9.0
			for r in 2:
				var z := s * (4.0 + r * 4.4)
				k.box(Vector3(x, 0.7, z - 0.5), Vector3(x + 3.0, 0.78, z + 0.5), Color(0.85, 0.83, 0.8))
				k.box(Vector3(x + 0.1, 0, z - 0.4), Vector3(x + 0.2, 0.7, z + 0.4), Color(0.3, 0.3, 0.33))
				k.box(Vector3(x + 2.8, 0, z - 0.4), Vector3(x + 2.9, 0.7, z + 0.4), Color(0.3, 0.3, 0.33))
				k.box(Vector3(x + 1.1, 0.78, z - 0.06), Vector3(x + 1.9, 1.3, z), Color(0.1, 0.1, 0.12), false)
				k.glow(Vector3(x + 1.15, 0.84, z - 0.08), Vector3(x + 1.85, 1.25, z - 0.06), Color(0.35, 0.7, 1.0))
				k.box(Vector3(x + 1.2, 0.4, z - 1.3), Vector3(x + 1.8, 0.5, z - 0.8), Color(0.2, 0.22, 0.28), false)
			k.pane(Vector3(x - 1.2, 0, minf(s * 2.6, s * 2.65)), Vector3(x + 5.4, 1.5, maxf(s * 2.6, s * 2.65)))
	for p in busy + 1:
		who.call(-30.0 + p * 9.0, -3.0 if p % 2 == 0 else 3.0, PI if p % 2 == 0 else 0.0)

func _stores(k: BuildKit, who: Callable) -> void:
	for s: float in [-1.0, 1.0]:
		for i in 8:
			var x := -L + 9.0 + i * 10.0
			for lv in 3:
				k.box(Vector3(x, 1.3 + lv * 1.3, minf(s * 5.0, s * 11.5)), Vector3(x + 8.0, 1.38 + lv * 1.3, maxf(s * 5.0, s * 11.5)), Color(0.9, 0.5, 0.15), false)
				for c in 3:
					if (i + lv + c) % 4 != 3:
						var bx := x + 0.4 + c * 2.6
						k.box(Vector3(bx, (1.38 + (lv - 1) * 1.3) if lv > 0 else 0.0, minf(s * 5.6, s * 10.6)), Vector3(bx + 2.1, (2.35 + (lv - 1) * 1.3) if lv > 0 else 1.1, maxf(s * 5.6, s * 10.6)), [Color(0.72, 0.55, 0.36), Color(0.62, 0.64, 0.66), Color(0.35, 0.5, 0.65)][(i + c) % 3], lv == 0)
			for e: float in [0.0, 7.9]:
				k.box(Vector3(x + e, 0, s * 5.0 - 0.06), Vector3(x + e + 0.12, 4.2, s * 5.0 + 0.06), Color(0.2, 0.35, 0.6))
	who.call(-10.0, 1.5, 0.6, "idle", "worker")
	who.call(18.0, -1.5, 2.4, "idle", "worker")

func _garage(k: BuildKit, who: Callable) -> void:
	var models := VehicleCatalog.TRAFFIC_COMMON
	for s: float in [-1.0, 1.0]:
		for i in 15:
			var x := -L + 9.0 + i * 5.2
			k.paint(Rect2(x, minf(s * 5.0, s * 11.5), 0.12, 6.5), 0.02, Color.WHITE)
			if (i * 7 + int(s) * 3) % 10 < int(UnderCity.fill() * 9.0) and i % 2 == 0:
				var n := EmpireWorld.car_node({"model": models[(i + int(s + 1)) % models.size()], "color": ["1b1d22", "c1121f", "e5e7eb", "1d4ed8", "9ca3af"][(i + int(s + 1)) % 5]}, true)
				n.position = Vector3(x + 2.6, 0.05, s * 8.3)
				n.rotation.y = 0.0 if s < 0.0 else PI
				k.root.add_child(n)
				k.col.add_box(k.xf * Transform3D(Basis(), Vector3(x + 2.6, 0.75, s * 8.3)), Vector3(1.9, 1.5, 4.6))
	k.box(Vector3(-L + 8, 0.02, -0.12), Vector3(L - 2, 0.03, 0.12), Color(0.95, 0.75, 0.2), false)
	who.call(0.0, 2.0, 1.0, "idle", "worker")

func _metro(k: BuildKit, who: Callable, busy: int) -> void:
	k.box(Vector3(-L + 8, 0.0, -3.4), Vector3(L, 0.03, -3.0), Color(0.95, 0.8, 0.2), false)          # the edge of the platform
	k.box(Vector3(-L + 8, 0, -12.6), Vector3(L - 1, 0.7, -4.0), Color(0.12, 0.12, 0.14), false)
	k.box(Vector3(-28, 0.2, -7.0), Vector3(34, 3.4, -3.7), Color(0.85, 0.87, 0.9))
	k.box(Vector3(-28, 0.9, -3.72), Vector3(34, 1.25, -3.66), Color(0.1, 0.5, 0.75), false)
	for i in 12:
		k.glow(Vector3(-26.6 + i * 5.1, 1.6, -3.72), Vector3(-23.6 + i * 5.1, 2.6, -3.68), Color(1.0, 0.95, 0.8))
	for d in 4:
		k.box(Vector3(-22.6 + d * 15.0, 0.25, -3.76), Vector3(-21.0 + d * 15.0, 2.9, -3.7), Color(0.3, 0.35, 0.4), false)
	k.text("Метро: %s" % UnderCity.title(), Vector3(0, 4.0, B - 0.1), 1.0, Color(0.1, 0.4, 0.6), PI, 70.0)
	for x: float in [-20.0, 0.0, 20.0]:
		k.box(Vector3(x - 1.5, 0, 5.0), Vector3(x + 1.5, 0.48, 6.0), WOOD)
		k.cyl(Vector3(x + 8, 0, 3.0), Vector3(x + 8, H, 3.0), 0.45, Color(0.88, 0.89, 0.92), "gloss", 12, true)
	for p in busy + 2:
		who.call(-22.0 + p * 7.0, 0.5 + (p % 3), PI)

func _garden(k: BuildKit, who: Callable, busy: int) -> void:
	for s: float in [-1.0, 1.0]:
		k.flat(Rect2(-L + 9, 3.2 if s > 0.0 else -B + 0.4, L * 2.0 - 10.0, B - 3.6), 0.06, Color(0.22, 0.45, 0.2), "matte", 0.06)
		for i in 9:
			ParkBuild.tree(k, Vector3(-L + 13.0 + i * 9.0, 0, s * (6.5 + (i % 3) * 1.6)), 0.62)
	k.cyl(Vector3.ZERO, Vector3(0, 0.6, 0), 3.0, Color(0.75, 0.75, 0.73), "matte", 20, true)
	k.cyl(Vector3(0, 0.6, 0), Vector3(0, 0.64, 0), 2.7, Color(0.25, 0.65, 0.85), "gloss", 20)
	k.cyl(Vector3(0, 0.6, 0), Vector3(0, 1.8, 0), 0.25, Color(0.8, 0.8, 0.78), "matte", 10)
	k.ball(Vector3(0, 1.9, 0), Vector3(0.6, 0.35, 0.6), Color(0.5, 0.8, 0.95), "gloss")
	for x: float in [-24.0, -12.0, 12.0, 24.0]:
		k.box(Vector3(x - 1.5, 0, 1.9), Vector3(x + 1.5, 0.48, 2.6), WOOD)
	for p in busy + 1:
		who.call(-22.0 + p * 8.0, 1.0 if p % 2 == 0 else -1.6, p * 2.1)

# ------------------------------------------------------------------ the motor tunnel
func _drive_in(from: String, v: Vehicle) -> void:
	var it := world.interactions
	it.set_busy(true)
	await world.hud.fade(1.0, 0.25)
	if world.player.vehicle != v or world.respawning:
		it.set_busy(false)
		await world.hud.fade(0.0, 0.2)
		return
	var sp := clampf(v.speed, 6.0, 25.0)
	_from = from
	_free_room()
	tube = _make_tube()
	world.player.exit_vehicle(true)
	it._return_pos = front(from)[0]
	it._return_yaw = front(from)[1]
	it.inside = null
	var yaw := PI if from == "hope" else 0.0          # (from the island towards +Z)
	var at := TUBE + Vector3(-2.4 if from == "hope" else 2.4, 0.4, 14.0 if from == "hope" else LONG - 14.0)
	it._go_in({"root": tube, "spawn": at + Vector3(0, 0, 0), "npcs": [], "points": [], "type": "parking", "prompt": func(_p: Vector3) -> Dictionary: return {}, "on_leave": func() -> void: _free_room(),
		"poi": world.gen.poi_by_id["port_" + OwnCity.ID]}, "parking")
	_put_car(v, at, yaw)
	world.player.enter_vehicle(v)
	v.linear_velocity = -v.global_basis.z * sp
	await world.hud.fade(0.0, 0.3)
	it.set_busy(false)

func _put_car(v: Vehicle, p: Vector3, yaw: float) -> void:
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	v.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
	v.reset_physics_interpolation()

## [place in front of a portal, looking away from it]
func front(id: String) -> Array:
	var c := HOPE if id == "hope" else CITY
	var p := c + Vector3(-9.0, 0, 0)
	p.y = world.gen.height_at(p.x, p.z) + 0.5
	return [p, PI * 0.5]

func _in_tube() -> void:
	var pl := world.player
	var it := world.interactions
	if it.busy():
		return
	var v := pl.vehicle
	var z := (v.global_position if v != null else pl.global_position).z - TUBE.z
	if z > 5.0 and z < LONG - 5.0:
		return
	var out := "hope" if z <= 5.0 else "city"
	it.set_busy(true)
	await world.hud.fade(1.0, 0.25)
	var sp := v.speed if v != null else 0.0
	if v != null:
		pl.exit_vehicle(true)
	it.leave_interior(true)
	var f := front(out)
	world.teleport(f[0], f[1])
	if v != null and is_instance_valid(v):
		world.spawner.clear_spot(f[0], 3.5)
		_put_car(v, f[0], f[1])
		pl.enter_vehicle(v)
		v.linear_velocity = -v.global_basis.z * clampf(sp, 0.0, 9.0)
	Progress.count("tunnel_trips")
	await world.hud.fade(0.0, 0.3)
	it.set_busy(false)
	world.hud.notify("Остров Надежды" if out == "hope" else "Сан-Мирадо, северные фермы", 3.0)

func _make_tube() -> Node3D:
	_tcol = world.builder.new_collider(self)
	var k := BuildKit.new(Transform3D(Basis(), TUBE), _tcol)
	k.indoor = true
	var conc := Color(0.6, 0.61, 0.63)
	k.box(Vector3(-6, -0.4, 0), Vector3(6, 0.0, LONG), Color(0.2, 0.21, 0.23))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(minf(s * 5.4, s * 6.4), 0, 0), Vector3(maxf(s * 5.4, s * 6.4), 5.2, LONG), conc)
		k.box(Vector3(minf(s * 5.0, s * 5.4), 0, 0), Vector3(maxf(s * 5.0, s * 5.4), 0.7, LONG), Color(0.85, 0.85, 0.83))
		k.box(Vector3(minf(s * 5.36, s * 5.4), 1.4, 0), Vector3(maxf(s * 5.36, s * 5.4), 1.7, LONG), Color(0.1, 0.5, 0.7), false)
	k.box(Vector3(-6, 5.2, 0), Vector3(6, 5.6, LONG), conc)
	for z0: float in [-1.0, LONG]:
		k.box(Vector3(-6, 0, z0), Vector3(6, 5.2, z0 + 1.0), Color(0.75, 0.85, 0.95))
	for i in int(LONG / 8.0):
		k.box(Vector3(-0.1, 0.0, i * 8.0), Vector3(0.1, 0.02, i * 8.0 + 4.0), Color.WHITE, false)
	for i2 in int(LONG / 12.0):
		for s2: float in [-1.0, 1.0]:
			k.glow(Vector3(s2 * 3.2 - 0.2, 5.12, i2 * 12.0 + 2.0), Vector3(s2 * 3.2 + 0.2, 5.18, i2 * 12.0 + 6.0), Color(1.0, 0.86, 0.55))
	for z in range(20, int(LONG), 44):
		k.lamp(Vector3(0, 4.6, z), 30.0, 1.5, Color(1.0, 0.88, 0.62))
	for z2 in range(100, int(LONG), 220):
		k.text("Сан-Мирадо  %d м" % int(LONG - z2), Vector3(-2.6, 4.4, z2), 0.7, Color.WHITE, PI, 90.0, true)
		k.text("Остров Надежды  %d м" % z2, Vector3(2.6, 4.4, z2), 0.7, Color.WHITE, 0.0, 90.0, true)
	var n := k.finish()
	n.position = TUBE
	for l: OmniLight3D in k.lamps:
		l.visible = true
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 30.0
	return n
