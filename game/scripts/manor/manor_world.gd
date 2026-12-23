class_name ManorWorld
extends HallWorld
## The smart mansion: the estate behind its gate, the terrace on the roof, the rooms inside, the garage under the house.

const L := 22.0
const B := 13.0
const H := 5.4

var floor_ := "home"          # home / garage
var _guests: Array = []       # where the guests stand (in the frame of the room)
var _rooms: Array = []        # lamps of the room
var _snd: AudioStreamPlayer
var _said := 0.0

func key() -> String:
	return "manor"

func site() -> Vector3:
	return Vector3(-800, 4.0, -2352)

func origin() -> Vector3:
	return Vector3(9000, 1450, 9600) if floor_ == "home" else Vector3(9000, 1450, 9700)

func size() -> Vector2:
	return Vector2(33, 29)

func door() -> Array:
	return [out_pos(Vector3(-4.0, 0.5, -1.6)), 0.0]

func out_pos(p: Vector3) -> Vector3:
	var c := site()
	return Vector3(c.x, float(out["y"]) if out.has("y") else world.gen.height_at(c.x, c.z), c.z) + p

func site_sig() -> String:
	return "%s %s" % [Manor.title() if Manor.has() else "", Manor.st()["parts"]] if Manor.has() else ""

const WHITE := Color(0.94, 0.94, 0.92)
const STONE := Color(0.62, 0.6, 0.57)
const WOOD := Color(0.5, 0.35, 0.22)
const DARK := Color(0.16, 0.17, 0.2)

func make_site(k: BuildKit) -> void:
	out["y"] = k.xf.origin.y
	k.box(Vector3(-32, -4, -28), Vector3(32, 0.05, 28), Color(0.3, 0.46, 0.22))
	k.flat(Rect2(-4, -41.0, 8, 13.4), 0.0, Color(0.3, 0.31, 0.33), "matte", 2.0)
	k.flat(Rect2(-14, -28, 20, 29), 0.09, Color(0.58, 0.57, 0.55), "matte", 0.1)
	# wall and gate
	for q: Array in [[Vector3(-32, 0, -28), Vector3(-4, 2.6, -27.6)], [Vector3(4, 0, -28), Vector3(32, 2.6, -27.6)], [Vector3(-32, 0, 27.6), Vector3(32, 2.6, 28)], [Vector3(-32, 0, -28), Vector3(-31.6, 2.6, 28)], [Vector3(31.6, 0, -28), Vector3(32, 2.6, 28)]]:
		k.box(q[0], q[1], WHITE)
		k.box((q[0] as Vector3) + Vector3(-0.08, 2.6, -0.08), Vector3((q[1] as Vector3).x + 0.08, 2.75, (q[1] as Vector3).z + 0.08), STONE, false)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 4.4 - 0.45, 0, -28.4), Vector3(sx * 4.4 + 0.45, 3.4, -27.2), STONE)
		k.glow(Vector3(sx * 4.4 - 0.2, 3.4, -28.0), Vector3(sx * 4.4 + 0.2, 3.8, -27.6), Color(1.0, 0.9, 0.65))
		k.slide(Vector3(minf(0.0, sx * 3.95), 0.1, -27.9), Vector3(maxf(0.0, sx * 3.95), 2.4, -27.75), Vector3(sx * 3.8, 0, 0), DARK, "metal", 13.0)
	k.text(Manor.title() if Manor.has() else "Умный особняк", Vector3(0, 3.9, -28.0), 0.7, Color(1.0, 0.9, 0.65), PI, 120.0, true, 9.0)
	# the house: two storeys of white boxes and glass
	k.box(Vector3(-18, 0.05, 2), Vector3(10, 7.2, 22), WHITE)
	k.box(Vector3(-19, 3.45, 0.4), Vector3(11, 3.85, 2.0), DARK, false)
	k.box(Vector3(-18.05, 0.3, 1.95), Vector3(-9.0, 3.2, 2.05), Color(0.35, 0.37, 0.41), false)
	for i in 6:
		k.box(Vector3(-17.9, 0.6 + i * 0.45, 1.9), Vector3(-9.2, 0.65 + i * 0.45, 1.96), Color(0.25, 0.27, 0.3), false)
	var glass := Color(0.42, 0.6, 0.72)
	for w: Array in [[-1.6, 9.4, 0.4, 3.2], [-17.2, -6.6, 4.3, 6.7], [-5.4, 9.4, 4.3, 6.7]]:
		k.box(Vector3(w[0], w[2], 1.92), Vector3(w[1], w[3], 2.0), glass, false, "gloss")
		for m in 4:
			var mx := lerpf(w[0], w[1], m / 3.0)
			k.box(Vector3(mx - 0.06, w[2], 1.86), Vector3(mx + 0.06, w[3], 1.95), DARK, false)
	k.box(Vector3(10.0, 0.4, 5.0), Vector3(10.08, 6.6, 19.0), glass, false, "gloss")
	for sl: float in [-1.0, 1.0]:
		k.slide(Vector3(-4.0 + minf(0.0, sl * 1.1), 0.1, 1.86), Vector3(-4.0 + maxf(0.0, sl * 1.1), 2.9, 1.94), Vector3(sl * 1.0, 0, 0), Color(0.6, 0.8, 0.9, 0.45), "glass", 4.0)
	k.box(Vector3(-5.6, 2.95, 1.7), Vector3(-2.4, 3.3, 2.0), WOOD, false)
	# the roof: rails, and the terrace if it is there
	for r: Array in [[Vector3(-18, 7.2, 2), Vector3(10, 8.2, 2.15)], [Vector3(-18, 7.2, 21.85), Vector3(10, 8.2, 22)], [Vector3(-18, 7.2, 2), Vector3(-17.85, 8.2, 22)], [Vector3(9.85, 7.2, 2), Vector3(10, 8.2, 22)]]:
		k.box(r[0], r[1], Color(0.75, 0.86, 0.92), true, "gloss")
	if Manor.part("terrace"):
		k.box(Vector3(-17.8, 7.2, 2.2), Vector3(9.8, 7.27, 21.8), WOOD.lightened(0.12), false)
		for i2 in 4:
			var x := -14.0 + i2 * 3.6
			k.box(Vector3(x, 7.27, 4.0), Vector3(x + 1.0, 7.6, 6.2), WHITE)
			k.box(Vector3(x, 7.6, 5.7), Vector3(x + 1.0, 8.1, 6.2), Color(0.2, 0.55, 0.75), false)
		k.box(Vector3(2.0, 7.27, 17.0), Vector3(8.0, 8.35, 18.0), DARK)
		k.box(Vector3(1.8, 8.35, 16.8), Vector3(8.2, 8.45, 18.2), WOOD, false)
		k.cyl(Vector3(-6, 7.27, 14), Vector3(-6, 9.9, 14), 0.07, WHITE, "matte", 8)
		k.cyl(Vector3(-6, 9.8, 14), Vector3(-6, 10.3, 14), 2.4, Color(0.95, 0.75, 0.25), "matte", 14)
		k.lamp(Vector3(-4, 10.5, 12), 18.0, 1.3, Color(1.0, 0.85, 0.6))
		spot(k, "roof_bar", Vector3(5.0, 7.4, 15.6), 3.0, "Коктейль на террасе", func() -> void:
			Game.heal(60.0)
			world.hud.notify("Вид прекрасный, жизнь прекрасна."))
		spot(k, "roof_sun", Vector3(-8.0, 7.4, 7.6), 4.5, "Полежать на солнце", func() -> void:
			Game.skip_hours(1.0)
			Game.heal(100.0)
			world.hud.notify("Час под солнцем: вы отдохнули."))
		spot(k, "roof_down", Vector3(-15.5, 7.4, 19.5), 2.6, "Спуститься в дом", func() -> void: enter("home"))
		k.box(Vector3(-17.6, 7.27, 20.4), Vector3(-13.6, 9.8, 21.8), WHITE)
	if Manor.part("pool"):
		k.box(Vector3(13, 0.05, -10), Vector3(29, 0.5, 8), Color(0.86, 0.87, 0.85))
		k.box(Vector3(14.4, 0.4, -8.6), Vector3(27.6, 0.55, 6.6), Color(0.12, 0.62, 0.82), false, "gloss")
		k.glow(Vector3(14.4, 0.5, -8.7), Vector3(27.6, 0.56, -8.6), Color(0.4, 0.95, 1.0))
		for i3 in 3:
			k.box(Vector3(14.5 + i3 * 4.4, 0.5, 9.2), Vector3(15.5 + i3 * 4.4, 0.9, 11.4), WHITE)
		k.lamp(Vector3(21, 1.6, -1), 14.0, 1.1, Color(0.45, 0.9, 1.0))
		spot(k, "pool", Vector3(12.4, 0.2, -1.0), 3.4, "Искупаться в бассейне", _swim)
	if Manor.part("garden"):
		k.cyl(Vector3(-23, 0.05, -12), Vector3(-23, 0.6, -12), 3.2, STONE, "matte", 24, true)
		k.cyl(Vector3(-23, 0.55, -12), Vector3(-23, 0.62, -12), 2.9, Color(0.2, 0.6, 0.8), "gloss", 24)
		k.cyl(Vector3(-23, 0.6, -12), Vector3(-23, 2.1, -12), 0.3, STONE, "matte", 12)
		k.ball(Vector3(-23, 2.4, -12), Vector3(0.7, 0.4, 0.7), Color(0.75, 0.9, 1.0), "gloss")
		for f in 26:
			var a := f * TAU / 26.0
			var fp := Vector3(-23 + cos(a) * 5.0, 0.05, -12 + sin(a) * 5.0)
			k.cyl(fp, fp + Vector3(0, 0.4, 0), 0.05, Color(0.2, 0.5, 0.2), "matte", 5)
			k.ball(fp + Vector3(0, 0.5, 0), Vector3(0.22, 0.18, 0.22), Color.from_hsv(fmod(f * 0.17, 1.0), 0.7, 0.95))
		for t: Vector3 in [Vector3(-28, 0, 4), Vector3(-28, 0, 14), Vector3(-28, 0, -23), Vector3(18, 0, -22), Vector3(27, 0, 20), Vector3(18, 0, 24)]:
			k.cyl(t, t + Vector3(0, 2.4, 0), 0.22, WOOD, "matte", 8, true)
			k.ball(t + Vector3(0, 3.8, 0), Vector3(1.9, 2.0, 1.9), Color(0.2, 0.45, 0.18))
	if Manor.part("cams"):
		for c: Vector3 in [Vector3(-4.4, 3.5, -28.5), Vector3(4.4, 3.5, -28.5), Vector3(-18, 7.0, 1.7), Vector3(10, 7.0, 1.7)]:
			k.box(c + Vector3(-0.12, -0.1, -0.35), c + Vector3(0.12, 0.12, 0.1), DARK, false)
			k.glow(c + Vector3(-0.04, -0.03, -0.38), c + Vector3(0.04, 0.05, -0.35), Color(1.0, 0.15, 0.1))
	if Manor.part("guard"):
		k.box(Vector3(6.0, 0.05, -26.8), Vector3(9.4, 2.9, -23.6), DARK)
		k.box(Vector3(5.95, 1.2, -26.4), Vector3(6.02, 2.3, -24.0), glass, false, "gloss")
	for lx: float in [-12.0, 6.0]:
		k.cyl(Vector3(lx, 0.05, -14), Vector3(lx, 3.4, -14), 0.07, DARK, "metal", 8)
		k.ball(Vector3(lx, 3.6, -14), Vector3(0.28, 0.28, 0.28), Color(1.0, 0.95, 0.8), "gloss")
		k.lamp(Vector3(lx, 3.8, -14), 16.0, 1.4, Color(1.0, 0.88, 0.66))
	k.lamp(Vector3(-4, 3.2, -1.0), 12.0, 1.3, Color(1.0, 0.88, 0.66))
	spot(k, "door", Vector3(-4.0, 0.15, 0.4), 3.0, func() -> String: return "Войти в дом" if Manor.has() else "Купить умный особняк: $%s" % Life.fmt(Manor.PRICE), func() -> void:
		if Manor.has():
			enter("home")
		else:
			world.hud.open_phone("firm", "manor"))
	if Manor.part("garage"):
		spot(k, "garage", Vector3(-13.5, 0.15, -1.0), 4.5, "Подземный гараж", func() -> void: enter("garage"))

func enter(f: String) -> void:
	if world.player.vehicle != null:
		world.hud.notify("Сначала выйдите из машины.")
		return
	if world.interactions.inside == null:
		floor_ = f
	await _to(f)

func _to(f: String) -> void:
	var it := world.interactions
	if it.busy():
		return
	if it.inside != null:          # (the old room has to go with its own place in mind)
		it.set_busy(true)
		await world.hud.fade(1.0, 0.25)
		it.leave_interior(true)
		it.set_busy(false)
	floor_ = f
	await go()

func _swim() -> void:
	var it := world.interactions
	if it.busy():
		return
	it.set_busy(true)
	await world.hud.fade(1.0, 0.4)
	Audio.play("splash", -6.0)
	Game.skip_hours(0.5)
	Game.heal(120.0)
	Progress.add_xp(5, "fun")
	await world.hud.fade(0.0, 0.5)
	it.set_busy(false)
	world.hud.notify("Полчаса в воде. Как заново родились!")

# ------------------------------------------------------------------ inside
func entry() -> Array:
	return [Vector3(-L + 2.6, 0.15, 0), -PI * 0.5]

func room_sig() -> String:
	var s := Manor.st()
	return "%s %s %s %s %s %d" % [floor_, s["parts"], s["style"], s["light"], s["blinds"], Manor.cars().size() if floor_ == "garage" else 0]

func _light() -> Array:
	var id := String(Manor.st()["light"])
	if id == "auto":
		return [Color("fff1dc"), 1.25] if Game.is_night() else [Color("fbfcff"), 1.0]
	return [Color(String(Manor.LIGHTS[id][1])), float(Manor.LIGHTS[id][2])]

func make_room(k: BuildKit, npcs: Array) -> void:
	_guests.clear()
	if floor_ == "garage":
		_garage(k)
		return
	var st: Array = Manor.STYLES[Manor.st()["style"]]
	var wall := Color(String(st[1]))
	var fl := Color(String(st[2]))
	var fur := Color(String(st[3]))
	var acc := Color(String(st[4]))
	var li := _light()
	shell(k, L, B, H, fl, wall, li[0], float(li[1]), Color(0.8, 0.81, 0.83))
	k.box(Vector3(-L, 0, B - 0.06), Vector3(L, 0.18, B), acc.darkened(0.3), false)
	# windows to the pool; the blinds come down by phone
	for i in 5:
		var x := -17.0 + i * 7.0
		if bool(Manor.st()["blinds"]):
			for s in 14:
				k.box(Vector3(x, 0.8 + s * 0.24, -B + 0.02), Vector3(x + 5.6, 0.98 + s * 0.24, -B + 0.1), Color(0.86, 0.85, 0.82), false)
		else:
			k.glow(Vector3(x, 0.8, -B + 0.02), Vector3(x + 5.6, 4.2, -B + 0.05), Color(0.55, 0.78, 0.98) if not Game.is_night() else Color(0.05, 0.08, 0.18))
			k.box(Vector3(x, 0.8, -B + 0.04), Vector3(x + 5.6, 1.7, -B + 0.07), Color(0.28, 0.5, 0.25) if not Game.is_night() else Color(0.05, 0.1, 0.07), false)
	k.box(Vector3(-L, 0, -1.3), Vector3(-L + 0.1, 2.9, 1.3), WOOD, false)
	k.text(Manor.title(), Vector3(-L + 0.12, 3.8, 0), 0.8, acc, PI * 0.5, 60.0)
	# living room
	k.paint(Rect2(-11, -7.5, 10, 8), 0.02, acc.lerp(wall, 0.35))
	for q: Array in [[Vector3(-10, 0, -7), Vector3(-2, 0.45, -5.6), Vector3(-10, 0.45, -7.3), Vector3(-2, 1.05, -6.7)], [Vector3(-10.9, 0, -5.4), Vector3(-9.6, 0.45, -0.6), Vector3(-11.2, 0.45, -5.4), Vector3(-10.6, 1.05, -0.6)]]:
		k.box(q[0], q[1], fur)
		k.box(q[2], q[3], fur.lightened(0.08), false)
	k.box(Vector3(-7.4, 0, -4.2), Vector3(-4.6, 0.42, -2.6), WOOD)
	k.plant(Vector3(-0.9, 0, -7.0), true)
	k.plant(Vector3(-L + 1.2, 0, 5.4), true)
	# kitchen
	k.box(Vector3(4, 0, -B + 0.4), Vector3(17, 0.95, -B + 1.3), fur)
	k.box(Vector3(4, 0.95, -B + 0.36), Vector3(17, 1.02, -B + 1.36), Color(0.9, 0.9, 0.88), false, "gloss")
	k.box(Vector3(6, 0, -9.2), Vector3(14, 0.98, -8.0), Color(0.92, 0.92, 0.9))
	k.box(Vector3(5.8, 0.98, -9.4), Vector3(14.2, 1.06, -7.8), WOOD, false)
	for s2 in 4:
		k.cyl(Vector3(7.2 + s2 * 1.8, 0, -7.0), Vector3(7.2 + s2 * 1.8, 0.7, -7.0), 0.24, acc, "gloss", 12)
	# bedroom corner behind a low wall
	k.box(Vector3(-13.0, 0, 5.2), Vector3(-12.7, 3.0, B), wall.darkened(0.08))
	k.box(Vector3(-20.6, 0, 7.4), Vector3(-16.4, 0.5, 11.8), WOOD)
	k.box(Vector3(-20.5, 0.5, 7.5), Vector3(-16.5, 0.72, 11.7), WHITE, false)
	k.box(Vector3(-19.0, 0.72, 7.5), Vector3(-16.5, 0.8, 11.7), acc, false)
	k.box(Vector3(-21.0, 0, 7.4), Vector3(-20.6, 1.5, 11.8), fur)
	# the panel of the house and the lift
	k.box(Vector3(-L, 1.0, 2.4), Vector3(-L + 0.12, 2.0, 3.8), Color(0.05, 0.05, 0.07), false)
	k.glow(Vector3(-L + 0.12, 1.06, 2.46), Vector3(-L + 0.15, 1.94, 3.74), acc)
	k.box(Vector3(L - 0.5, 0, -1.6), Vector3(L, 3.3, 1.6), Color(0.72, 0.74, 0.77))
	k.box(Vector3(L - 0.55, 0, -1.2), Vector3(L - 0.5, 2.7, 1.2), Color(0.45, 0.5, 0.55), false, "metal")
	k.glow(Vector3(L - 0.56, 2.85, -0.3), Vector3(L - 0.5, 3.05, 0.3), Color(0.4, 1.0, 0.6))
	if Manor.part("cinema"):
		k.box(Vector3(2.0, 0, 3.2), Vector3(2.2, H, B), Color(0.12, 0.1, 0.15))
		k.box(Vector3(2.0, 0, 3.0), Vector3(12.5, H, 3.2), Color(0.12, 0.1, 0.15))
		k.box(Vector3(2.2, 0.0, 3.2), Vector3(18.5, 0.04, B), Color(0.3, 0.07, 0.12), false)
		k.box(Vector3(18.5, 0, 3.0), Vector3(18.7, H, B), Color(0.12, 0.1, 0.15))
		var scr := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(7.4, 3.6)
		scr.mesh = qm
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/cinema.gdshader")
		scr.material_override = sm
		scr.position = Vector3(2.3, 2.7, 8.2)
		scr.rotation.y = PI * 0.5
		k.root.add_child(scr)
		for r in 2:
			for s3 in 4:
				var cx := 9.5 + r * 3.0
				var cz := 5.4 + s3 * 1.8
				k.box(Vector3(cx, 0, cz), Vector3(cx + 1.1, 0.5, cz + 1.3), Color(0.5, 0.1, 0.15))
				k.box(Vector3(cx + 0.9, 0.5, cz), Vector3(cx + 1.2, 1.25, cz + 1.3), Color(0.42, 0.08, 0.12), false)
	# guests of a party
	var p := Manor.party()
	if not p.is_empty():
		for g in int(Manor.PARTIES[int(p["k"])][2]):
			var gp := Vector3(-9.0 + fmod(g * 4.7, 16.0), 0.05, -2.0 + fmod(g * 2.9, 4.4) - (1.0 if g % 3 == 0 else 0.0))
			_guests.append(gp)
			npcs.append([origin() + gp, g * 1.9, ["dance", "talk", "idle"][g % 3] if int(p["k"]) == 1 else ["talk", "idle", "phone"][g % 3], "guest"])
		k.box(Vector3(-1.5, 0, 1.2), Vector3(3.5, 0.8, 2.2), WHITE)
		for d in 7:
			k.cyl(Vector3(-1.1 + d * 0.7, 0.8, 1.7), Vector3(-1.1 + d * 0.7, 1.05, 1.7), 0.09, Color.from_hsv(d * 0.13, 0.7, 0.95), "gloss", 8)
	if Manor.part("cook"):
		npcs.append([origin() + Vector3(10.0, 0.05, -10.4), PI, "idle", "clerk"])

func _garage(k: BuildKit) -> void:
	shell(k, L, B, 3.8, Color(0.24, 0.25, 0.28), Color(0.85, 0.86, 0.88), Color(0.95, 0.98, 1.0), 1.3)
	k.box(Vector3(L - 0.5, 0, -1.6), Vector3(L, 3.3, 1.6), Color(0.72, 0.74, 0.77))
	k.glow(Vector3(L - 0.56, 2.85, -0.3), Vector3(L - 0.5, 3.05, 0.3), Color(0.4, 1.0, 0.6))
	k.text(Manor.title(), Vector3(-L + 0.05, 2.9, 0), 0.7, Color(0.1, 0.65, 0.8), PI * 0.5, 50.0)
	var cs := Manor.cars()
	for i in 8:
		var p := _bay(i)
		k.glow(p + Vector3(-1.7, 0.01, -2.9), p + Vector3(-1.62, 0.03, 2.9), Color(0.1, 0.75, 0.95))
		k.glow(p + Vector3(1.62, 0.01, -2.9), p + Vector3(1.7, 0.03, 2.9), Color(0.1, 0.75, 0.95))
		if i < cs.size():
			var n := EmpireWorld.car_node(cs[i], false, false)
			n.position = p + Vector3(0, 0.02, 0)
			n.rotation.y = 0.0 if i < 4 else PI
			k.root.add_child(n)
			k.col.add_box(k.xf * Transform3D(Basis(), p + Vector3(0, 0.7, 0)), Vector3(1.9, 1.4, 4.4))

func _bay(i: int) -> Vector3:
	return Vector3(-15.0 + (i % 4) * 9.0, 0, -8.6 if i < 4 else 8.6)

func left() -> void:
	_guests.clear()
	if _snd != null and is_instance_valid(_snd):
		_snd.queue_free()
	_snd = null

func work(delta: float) -> void:
	_said = maxf(_said - delta, 0.0)
	var want := floor_ == "home" and (bool(Manor.st()["music"]) or not Manor.party().is_empty())
	if want and _snd == null:
		_snd = AudioStreamPlayer.new()
		var f: String = Audio.MUSIC_DIR + "radio_neon_0.ogg"
		if ResourceLoader.exists(f):
			_snd.stream = load(f)
		_snd.bus = "Radio"
		_snd.volume_db = -12.0
		add_child(_snd)
		_snd.play()
	elif not want and _snd != null:
		_snd.queue_free()
		_snd = null

const WORDS := ["Какой чудесный дом!", "Шторы сами закрываются? Хочу такие же.", "Познакомлю вас с нужными людьми.", "Где вы нашли такого повара?", "Отличный вечер, спасибо, что позвали!", "В вашем кинозале лучше, чем в городе.", "Давайте как-нибудь поговорим о делах."]

func room_prompt(q: Vector3) -> Dictionary:
	if q.x > L - 3.4 and absf(q.z) < 2.6:
		return {"text": "Лифт", "action": "life", "cb": _lift}
	if floor_ == "garage":
		var cs := Manor.cars()
		for i in cs.size():
			if q.distance_to(_bay(i)) < 3.4:
				return {"text": "Выехать на «%s»" % CarMarket.title(cs[i]), "action": "life", "cb": _drive.bind(int(cs[i]["id"]))}
		return {}
	if q.x < -L + 2.4 and absf(q.z) < 2.0:
		return {"text": "На улицу", "action": "life", "cb": leave}
	if q.x < -L + 2.6 and q.z > 2.0 and q.z < 4.6:
		return {"text": "Умный дом", "action": "life", "cb": func() -> void: world.hud.open_phone("firm", "manor")}
	for g in _guests.size():
		if q.distance_to(_guests[g]) < 1.7 and not Manor.party().is_empty() and not g in (Manor.party()["talk"] as Array):
			return {"text": "Поговорить с гостем", "action": "life", "cb": func() -> void:
				if Manor.greet(g):
					world.hud.notify("— " + Lang.t(String(WORDS[(g + Game.day) % WORDS.size()])), 4.0)}
	if q.distance_to(Vector3(-15.5, 0, 9.6)) < 3.0:
		return {"text": "Лечь спать до утра", "action": "life", "cb": func() -> void:
			Game.skip_hours(maxf(fposmod(8.0 - Game.time_hours, 24.0), 1.0))
			Game.heal(200.0)
			world.hud.notify("Доброе утро! Дом поднял шторы и сварил кофе.")}
	if q.distance_to(Vector3(10.0, 0, -6.6)) < 3.2:
		return {"text": "Завтрак от повара" if Manor.part("cook") else "Перекусить", "action": "life", "cb": func() -> void:
			if Manor.part("cook"):
				var e := Manor.breakfast()
				world.hud.notify(e if e != "" else "Очень вкусно! Вы полны сил.")
			else:
				Game.heal(25.0)
				world.hud.notify("Бутерброд из холодильника.")}
	if Manor.part("cinema") and q.x > 7.5 and q.x < 15.0 and q.z > 4.0:
		return {"text": "Смотреть фильм", "action": "life", "cb": func() -> void: FirmSeat.watch(origin() + Vector3(10.0, 0.05, 8.0), origin() + Vector3(2.3, 2.7, 8.2))}
	return {}

func _lift() -> void:
	var items := []
	if floor_ != "home":
		items.append({"text": "Дом", "act": func() -> void:
			world.hud.close_menu()
			_to("home")})
	if floor_ != "garage":
		items.append({"text": "Подземный гараж", "disabled": not Manor.part("garage"), "act": func() -> void:
			world.hud.close_menu()
			_to("garage")})
	items.append({"text": "Терраса на крыше", "disabled": not Manor.part("terrace"), "act": func() -> void:
		world.hud.close_menu()
		_roof()})
	items.append({"text": "Во двор", "act": func() -> void:
		world.hud.close_menu()
		leave()})
	world.hud.open_menu("Лифт", items)

func _roof() -> void:
	var it := world.interactions
	if it.busy():
		return
	it.set_busy(true)
	await world.hud.fade(1.0, 0.3)
	it.leave_interior(true)
	world.teleport(out_pos(Vector3(-12.0, 7.6, 18.0)), 0.0)
	await world.hud.fade(0.0, 0.4)
	it.set_busy(false)

func _drive(id: int) -> void:
	var it := world.interactions
	if it.busy():
		return
	it.set_busy(true)
	Audio.play("car_door", -4.0)
	await world.hud.fade(1.0, 0.3)
	it.leave_interior(true)
	var p := out_pos(Vector3(0.0, 0.7, -13.0))
	world.teleport(p + Vector3(3, 0, 0), 0.0)
	for i in 6:
		await get_tree().physics_frame
	var v := world.spawner.spawn_owned(id, p, 0.0)
	if v != null and world.player.vehicle == null and not world.player.dead:
		world.player.enter_vehicle(v)
	await world.hud.fade(0.0, 0.4)
	it.set_busy(false)

# ------------------------------------------------------------------ the cameras
const CAMS := [["Ворота", Vector3(-4.4, 5.0, -20.0), Vector3(0, 0.5, -34.0)], ["Двор", Vector3(-18, 7.4, 0.5), Vector3(0, 0.0, -20.0)], ["Бассейн", Vector3(11, 7.4, 1.0), Vector3(22, 0.0, -4.0)], ["Сад", Vector3(-6, 7.0, 0.5), Vector3(-25, 0.0, -13.0)]]
var _watching := false

func keep_site() -> bool:
	return _watching

func cams() -> void:
	if _watching or world.player.vehicle != null:
		return
	_watching = true
	world.hud._close_overlay()
	if out.is_empty():
		_make_site(site_sig())
	var pl := world.player
	pl.input_enabled = false
	var c := Camera3D.new()
	c.fov = 78.0
	add_child(c)
	for q: Array in CAMS:
		if not is_inside_tree() or pl.dead:
			break
		c.look_at_from_position(out_pos(q[1]), out_pos(q[2]))
		c.make_current()
		world.hud.notify("Камера: %s" % Lang.t(String(q[0])), 2.4)
		await get_tree().create_timer(2.6).timeout
	pl.camera.make_current()
	c.queue_free()
	pl.input_enabled = true
	_watching = false
