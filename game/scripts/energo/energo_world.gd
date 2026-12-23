class_name EnergoWorld
extends OpenSite
## The energy park in the desert, at the road to Pueblo-Seco: wind turbines that turn with the weather, fields of solar
## panels, gas turbines, storage, a substation with a row for every region that is joined, the control room. The player mends
## what has burnt through, cleans the panels and can ride up to the gondola of the first turbine.

const MID := Vector2(-3240, -160)
const AREA := Rect2(-3378, -266, 276, 212)
const WHITE := Color(0.93, 0.94, 0.95)
const STEEL := Color(0.62, 0.65, 0.69)
const DARK := Color(0.16, 0.18, 0.22)
const PORC := Color(0.55, 0.3, 0.2)          # insulators
const SKY := Color(0.1, 0.42, 0.75)
const HUB := 58.0

var _rotors: Array = []
var _sparks: Array = []
var _washed := -1
var _clock := 0.0

func key() -> String:
	return "energo"

func mid() -> Vector2:
	return MID

func near() -> float:
	return 1500.0

func sig() -> String:
	var s := Energo.st() if Energo.has() else {}
	return "%s %s %s %s" % [Energo.title(), s.get("n", {}), (s.get("lines", {}) as Dictionary).keys(), (s.get("lines", {}) as Dictionary).keys().map(func(z: String) -> bool: return Energo.down(z) > 0.0)]

## the highest ground under a rectangle
func _top(c: Vector2, h: Vector2) -> float:
	var y := -99.0
	for x: float in [-h.x, 0.0, h.x]:
		for z: float in [-h.y, 0.0, h.y]:
			y = maxf(y, at(c + Vector2(x, z)).y)
	return y

## a slab on the ground that evens it out; returns its top in the middle
func _pad(k: BuildKit, c: Vector2, h: Vector2, col := Color(0.6, 0.6, 0.58)) -> Vector3:
	var y := _top(c, h) + 0.12
	var q := MID + c
	k.box(Vector3(q.x - h.x, y - 4.0, q.y - h.y), Vector3(q.x + h.x, y, q.y + h.y), col)
	return Vector3(q.x, y, q.y)

func door() -> Vector3:
	return at(Vector2(0, 90), 0.6)

func build(k: BuildKit) -> void:
	_rotors.clear()
	_sparks.clear()
	_road(k)
	_house(k)
	if not Energo.has():
		_turbine(k, 0)
		_turbine(k, 1)
		return
	for i in Energo.n("wind"):
		_turbine(k, i)
	for i in Energo.n("solar"):
		_solar(k, i)
	for i in Energo.n("gas"):
		_gas(k, i)
	for i in Energo.n("store"):
		_store(k, i)
	_substation(k)

## the drive from the road up to the control room: it lies on the ground
func _road(k: BuildKit) -> void:
	var z := 62.0
	while z < 151.0:
		var a := at(Vector2(0, z), 0.05)
		var b := at(Vector2(0, z + 3.0), 0.05)
		var d := (b - a).normalized()
		k.box_t(Transform3D(Basis(Vector3.RIGHT, asin(clampf(-d.y, -0.9, 0.9))), (a + b) * 0.5 - Vector3(0, 0.1, 0)), Vector3(8.0, 0.3, a.distance_to(b) + 0.2), Color(0.23, 0.23, 0.25), true)
		z += 3.0
	for s: float in [-1.0, 1.0]:
		var p := at(Vector2(s * 5.6, 93))
		k.box(p + Vector3(-0.7, -1, -0.7), p + Vector3(0.7, 4.4, 0.7), WHITE)
		k.lamp(p + Vector3(0, 5.0, 1.0), 16.0, 1.2, Color(0.9, 0.96, 1.0))
	var g := at(Vector2(0, 93))
	k.box(g + Vector3(-6.4, 5.2, -0.25), g + Vector3(6.4, 7.0, 0.25), SKY, false)
	k.text(Energo.title(), g + Vector3(0, 6.1, 0.3), 1.0, Color.WHITE, 0.0, 170.0, true, 12.0)
	k.text(Energo.title(), g + Vector3(0, 6.1, -0.3), 1.0, Color.WHITE, PI, 170.0, true, 12.0)
	# the fence along the road
	for s2: float in [-1.0, 1.0]:
		var x := 7.0
		while x < 126.0:
			var a2 := at(Vector2(s2 * x, 93))
			var b2 := at(Vector2(s2 * (x + 7.0), 93))
			k.cyl(a2 - Vector3(0, 0.4, 0), a2 + Vector3(0, 2.1, 0), 0.06, STEEL, "metal", 6)
			for h: float in [0.6, 1.3, 2.0]:
				k.beam(a2 + Vector3(0, h, 0), b2 + Vector3(0, h, 0), 0.05, STEEL)
			x += 7.0

func _house(k: BuildKit) -> void:
	var c := _pad(k, Vector2(0, 50), Vector2(13, 9))
	k.box(c + Vector3(-10, 0, -7), c + Vector3(10, 4.6, -6.7), WHITE)
	for s: float in [-1.0, 1.0]:
		k.box(c + Vector3(minf(s * 10.0, s * 9.7), 0, -7), c + Vector3(maxf(s * 10.0, s * 9.7), 4.6, 6), WHITE)
		k.box(c + Vector3(minf(s * 10.0, s * 2.2), 0, 5.8), c + Vector3(maxf(s * 10.0, s * 2.2), 0.9, 6.0), WHITE)
		k.pane(c + Vector3(minf(s * 10.0, s * 2.2), 0.9, 5.85), c + Vector3(maxf(s * 10.0, s * 2.2), 3.7, 5.95), Color(0.35, 0.6, 0.75, 0.35))
	k.box(c + Vector3(-10, 3.7, 5.75), c + Vector3(10, 4.6, 6.05), WHITE, false)
	k.box(c + Vector3(-10.6, 4.6, -7.6), c + Vector3(10.6, 5.1, 7.6), SKY)
	k.box(c + Vector3(-9.8, 4.45, -6.8), c + Vector3(9.8, 4.58, 5.8), WHITE, false)
	k.flat(Rect2(c.x - 9.7, c.z - 6.7, 19.4, 12.5), c.y + 0.03, Color(0.3, 0.32, 0.37), "matte", 0.03)
	k.lamp(c + Vector3(0, 3.8, 0), 15.0, 1.4, Color(0.92, 0.96, 1.0))
	# the wall of screens and the desk
	k.box(c + Vector3(-8.6, 1.0, -6.7), c + Vector3(8.6, 4.1, -6.55), Color(0.04, 0.06, 0.1), false)
	var zs := Energo.LORDER
	for i in zs.size():
		var x := -7.4 + i * 2.46
		var on := Energo.joined(zs[i])
		var broken := on and Energo.down(zs[i]) > 0.0
		k.glow(c + Vector3(x - 1.05, 1.25, -6.54), c + Vector3(x + 1.05, 2.5, -6.5), Color(0.85, 0.15, 0.1) if broken else (Color(0.1, 0.6, 0.35) if on else Color(0.12, 0.14, 0.18)))
		k.text(Lang.t(String(Energo.LINES[zs[i]][0])), c + Vector3(x, 2.85, -6.48), 0.24, Color.WHITE, 0.0, 22.0, true, 2.2)
	k.text("ДИСПЕТЧЕРСКАЯ", c + Vector3(0, 3.65, -6.48), 0.5, Color(0.6, 0.85, 1.0), 0.0, 40.0, true)
	k.box(c + Vector3(-5.0, 0, -4.2), c + Vector3(5.0, 1.0, -3.2), DARK)
	for i in 5:
		k.box(c + Vector3(-4.4 + i * 2.0, 1.0, -4.0), c + Vector3(-3.4 + i * 2.0, 1.65, -3.92), Color(0.05, 0.07, 0.1), false)
		k.glow(c + Vector3(-4.34 + i * 2.0, 1.06, -3.91), c + Vector3(-3.46 + i * 2.0, 1.6, -3.9), Color(0.25, 0.7, 0.95))
	spot("desk", c + Vector3(0, 0.1, -2.2), 3.4, func() -> String: return "Управление сетью" if Energo.has() else "Купить энергопарк: $%s" % Life.fmt(Energo.PRICE), func() -> void: world.hud.open_phone("firm", "energo"))
	if Energo.has():
		folk(c, [[Vector3(-3.4, 0.08, -2.3), 0.0, "work", "tech"], [Vector3(6.4, 0.08, 2.0), 1.2, "talk", "clerk"], [Vector3(-7.4, 0.08, 1.4), 2.4, "phone", "worker"]])

func _turbine(k: BuildKit, i: int) -> void:
	var p := Vector2(50.0 + (i % 2) * 58.0, -86.0 + (i / 2) * 36.0)
	var c := _pad(k, p, Vector2(3.6, 3.6))
	var top := c + Vector3(0, HUB, 0)
	var m := k.mb("matte")
	m.col = WHITE
	m.add_cylinder(c, top, 2.0, 1.1, 14)
	k.col.add_box(Transform3D(Basis(), c + Vector3(0, HUB * 0.5, 0)), Vector3(2.9, HUB, 2.9))
	k.box(top + Vector3(-1.3, -0.6, -4.6), top + Vector3(1.3, 2.0, 2.6), WHITE)
	k.ball(top + Vector3(0, 2.3, -3.6), Vector3(0.28, 0.28, 0.28), Color(1.0, 0.2, 0.15), "glow")
	k.box(c + Vector3(-0.7, 0, 1.95), c + Vector3(0.7, 2.2, 2.06), DARK, false)
	var hub := Node3D.new()
	hub.position = top + Vector3(0, 0.7, 3.3)
	var b := MeshBuilder.new()
	b.col = WHITE
	b.add_sphere(Vector3.ZERO, Vector3(1.1, 1.1, 1.3), 10, 6)
	for q in 3:
		var bs := Basis(Vector3(0, 0, 1), TAU * q / 3.0)
		b.col = WHITE
		b.add_box_t(Transform3D(bs * Basis(Vector3.UP, 0.32), bs * Vector3(0, 7.5, 0)), Vector3(1.7, 14.0, 0.22))
		b.add_box_t(Transform3D(bs * Basis(Vector3.UP, 0.16), bs * Vector3(0, 18.5, 0)), Vector3(1.0, 8.4, 0.13))
		b.col = Color(0.85, 0.15, 0.12)
		b.add_box_t(Transform3D(bs * Basis(Vector3.UP, 0.1), bs * Vector3(0, 23.8, 0)), Vector3(0.75, 2.4, 0.11))
	k.part(b, Vector3.ZERO, "matte", hub)
	k.root.add_child(hub)
	hub.rotation.z = i * 0.7
	_rotors.append({"node": hub, "v": 0.9 + 0.05 * i})
	if i == 0:          # one can go up here
		for s: float in [-1.0, 1.0]:
			k.box(top + Vector3(minf(s * 1.3, s * 1.4), 2.0, -4.6), top + Vector3(maxf(s * 1.3, s * 1.4), 3.1, 2.0), STEEL)
		k.box(top + Vector3(-1.3, 2.0, -4.7), top + Vector3(1.3, 3.1, -4.6), STEEL)
		k.box(top + Vector3(-1.3, 2.0, 2.0), top + Vector3(1.3, 3.1, 2.1), STEEL)
		spot("up", c + Vector3(0, 0.1, 3.0), 2.4, "Подняться на лифте на гондолу", lift.bind(top + Vector3(0, 2.4, -1.4), PI))
		spot("down", top + Vector3(0, 2.1, -1.4), 3.0, "Спуститься на лифте", lift.bind(c + Vector3(0, 0.6, 3.2), PI))

func _solar(k: BuildKit, i: int) -> void:
	var o := Vector2(-102.0 + (i % 3) * 46.0, -76.0 + (i / 3) * 46.0)
	for r in 6:
		for s in 4:
			var p := at(o + Vector2(-15.0 + s * 10.2, -17.0 + r * 7.0))
			var q := p + Vector3(0, 1.7, 0)
			var t := Transform3D(Basis(Vector3.RIGHT, 0.5), q)
			k.box_t(t, Vector3(9.8, 0.09, 3.4), Color(0.05, 0.1, 0.27), true, "gloss")
			for g in 5:
				k.box_t(t * Transform3D(Basis(), Vector3(-3.9 + g * 1.95, 0.05, 0)), Vector3(0.05, 0.02, 3.4), Color(0.7, 0.74, 0.8))
			for x: float in [-3.6, 3.6]:
				k.beam(q + Vector3(x, -2.4, 0), q + Vector3(x, -0.05, 0), 0.14, STEEL)
	if i == 0:
		spot("wash", at(o + Vector2(20.0, 21.0), 0.1), 3.4, func() -> String: return "Помыть панели" if _washed != Game.day else "Панели сегодня уже чистые", _wash)

func _gas(k: BuildKit, i: int) -> void:
	var c := _pad(k, Vector2(-62.0 + i * 30.0, 32.0), Vector2(13, 11))
	k.box(c + Vector3(-11, 0, -8), c + Vector3(6, 8.5, 6), Color(0.7, 0.74, 0.78))
	k.box(c + Vector3(-11.4, 8.5, -8.4), c + Vector3(6.4, 9.1, 6.4), SKY)
	k.box(c + Vector3(-8, 9.1, -6), c + Vector3(-1, 12.5, 2), STEEL)
	k.cyl(c + Vector3(9.4, 0, -3), c + Vector3(9.4, 26.0, -3), 1.5, WHITE, "matte", 16, true)
	for r in 2:
		k.cyl(c + Vector3(9.4, 20.0 + r * 4.0, -3), c + Vector3(9.4, 21.6 + r * 4.0, -3), 1.54, Color(0.85, 0.2, 0.15), "matte", 16)
	k.beam(c + Vector3(6, 6, -3), c + Vector3(9, 7, -3), 1.7, STEEL)
	for q in 3:
		k.beam(c + Vector3(-9 + q * 4.0, 0.6, 6.0), c + Vector3(-9 + q * 4.0, 0.6, 10.0), 0.45, Color(0.95, 0.75, 0.15), "gloss")
	k.text("ГАЗОВАЯ ТУРБИНА", c + Vector3(-2.5, 6.4, 6.05), 0.8, DARK, 0.0, 90.0, false, 15.0)

func _store(k: BuildKit, i: int) -> void:
	var c := _pad(k, Vector2(34.0 + (i % 3) * 17.0, 66.0 - (i / 3) * 13.0), Vector2(7.4, 3.6))
	k.box(c + Vector3(-6.2, 0, -2.2), c + Vector3(6.2, 3.4, 2.2), WHITE)
	k.box(c + Vector3(-6.3, 2.7, -2.25), c + Vector3(6.3, 2.95, 2.25), SKY, false)
	for q in 5:
		k.box(c + Vector3(-5.6 + q * 2.4, 0.5, 2.2), c + Vector3(-3.9 + q * 2.4, 2.4, 2.24), DARK, false)
	k.glow(c + Vector3(4.9, 0.7, 2.24), c + Vector3(5.6, 2.2, 2.28), Color(0.3, 1.0, 0.45))

## a transformer with its frame for every line; wires run from one frame to the next and out to the road
func _substation(k: BuildKit) -> void:
	var zs := (Energo.st()["lines"] as Dictionary).keys()
	for i in zs.size():
		var z := String(zs[i])
		var c := _pad(k, Vector2(-30.0 - i * 13.0, 68.0), Vector2(5.6, 9.0), Color(0.5, 0.5, 0.49))
		k.box(c + Vector3(-1.9, 0.3, -1.4), c + Vector3(1.9, 3.0, 1.4), Color(0.42, 0.5, 0.46))
		for f in 7:
			for s: float in [-1.0, 1.0]:
				k.box(c + Vector3(-1.7 + f * 0.52, 0.6, minf(s * 1.4, s * 2.0)), c + Vector3(-1.5 + f * 0.52, 2.7, maxf(s * 1.4, s * 2.0)), Color(0.36, 0.44, 0.4), false)
		for q in 3:
			var x := -1.2 + q * 1.2
			for r in 5:
				k.cyl(c + Vector3(x, 3.0 + r * 0.28, 0), c + Vector3(x, 3.16 + r * 0.28, 0), 0.2, PORC, "gloss", 10)
			k.beam(c + Vector3(x, 4.4, 0), c + Vector3(x, 8.6, 6.0), 0.05, DARK)
			if i > 0:
				k.beam(c + Vector3(x, 8.6, 6.0), Vector3(c.x + x + 13.0, c.y + 8.6, c.z + 6.0), 0.04, DARK)
		for s2: float in [-4.6, 4.6]:
			k.box(c + Vector3(s2 - 0.18, 0, 5.8), c + Vector3(s2 + 0.18, 9.4, 6.2), STEEL)
		k.box(c + Vector3(-4.8, 8.9, 5.8), c + Vector3(4.8, 9.3, 6.2), STEEL, false)
		k.box(c + Vector3(-2.6, 1.0, 7.6), c + Vector3(2.6, 2.0, 7.7), SKY, false)
		for l: float in [-2.2, 2.2]:
			k.cyl(c + Vector3(l, 0, 7.6), c + Vector3(l, 1.0, 7.6), 0.05, STEEL, "metal", 6)
		k.text(Lang.t(String(Energo.LINES[z][0])), c + Vector3(0, 1.5, 7.74), 0.42, Color.WHITE, 0.0, 45.0, true, 5.0)
		var broken := Energo.down(z) > 0.0
		k.ball(c + Vector3(1.4, 3.3, 1.2), Vector3(0.2, 0.2, 0.2), Color(1.0, 0.15, 0.1) if broken else Color(0.2, 1.0, 0.4), "glow")
		if broken:
			var lamp := OmniLight3D.new()
			lamp.position = c + Vector3(0, 4.2, 0)
			lamp.light_color = Color(0.7, 0.85, 1.0)
			lamp.omni_range = 14.0
			lamp.shadow_enabled = false
			k.root.add_child(lamp)
			var b := MeshBuilder.new()
			b.col = Color(0.75, 0.9, 1.0)
			for q2 in 9:
				var a := Vector3(cos(q2 * 2.4), 0.4 + fmod(q2 * 0.37, 1.0), sin(q2 * 2.4)) * (0.5 + 0.12 * q2)
				b.add_box(a - Vector3(0.05, 0.22, 0.05), a + Vector3(0.05, 0.22, 0.05))
			_sparks.append({"lamp": lamp, "node": k.part(b, c + Vector3(0, 3.4, 0), "glow"), "at": c})
		spot("line_" + z, c + Vector3(0, 0.1, 4.6), 3.2, func() -> String: return ("Починить подстанцию: %s" % Lang.t(String(Energo.LINES[z][0]))) if Energo.down(z) > 0.0 else "%s: %d МВт сейчас" % [Lang.t(String(Energo.LINES[z][0])), roundi(Energo.wants(z, Game.time_hours))], _fix.bind(z))
	folk(at(Vector2(-38, 80), 0.1), [[Vector3.ZERO, 0.4, "work", "tech"], [Vector3(3, 0.0, 1), 2.8, "talk", "worker"]])

func work(delta: float) -> void:
	_clock += delta
	var wind: float = Energo.WIND.get(Game.weather, 0.6)
	for r: Dictionary in _rotors:
		if is_instance_valid(r["node"]):
			(r["node"] as Node3D).rotation.z += float(r["v"]) * (0.25 + wind) * delta
	for s: Dictionary in _sparks:
		if is_instance_valid(s["node"]):
			var on := sin(_clock * 31.0) + sin(_clock * 17.0) > 0.7
			(s["node"] as Node3D).visible = on
			(s["node"] as Node3D).rotation.y = _clock * 9.0
			(s["lamp"] as OmniLight3D).light_energy = 3.0 if on else 0.0

func gone() -> void:
	_rotors.clear()
	_sparks.clear()

# ------------------------------------------------------------------ the player's own hands
func _toil(secs: float) -> bool:
	var it := world.interactions
	if it.busy() or world.player.dead:
		return false
	it.set_busy(true)
	world.player.work_anim = "work"
	Audio.play("ui_click", -4.0)
	await get_tree().create_timer(secs).timeout
	world.player.work_anim = ""
	it.set_busy(false)
	return not world.player.dead

func _fix(z: String) -> void:
	if Energo.down(z) <= 0.0:
		world.hud.open_phone("firm", "energo")
		return
	if await _toil(5.0) and Energo.down(z) > 0.0:
		Energo.mend(z)
		Audio.play("checkpoint", -4.0)
		world.hud.notify("Подстанция снова работает! Известность компании растёт.", 4.0, UIStyle.MONEY)

func _wash() -> void:
	if _washed == Game.day:
		world.hud.notify("Панели сегодня уже чистые")
		return
	if await _toil(4.0):
		_washed = Game.day
		Energo.care(12.0)
		Progress.add_xp(20, "work")
		world.hud.notify("Панели блестят: станции работают лучше.", 3.0, UIStyle.MONEY)
