class_name ResortWorld
extends OpenSite
## The Coral Island while the player is near: towers of the hotel, pools with slides, stage with lights and artists, the
## screen under the stars, the big wheel, shops, the beach club, the excursion boat.

const WHITE := Color(0.96, 0.96, 0.94)
const TEAL := Color(0.1, 0.62, 0.65)
const CORAL := Color(1.0, 0.45, 0.38)
const WOOD := Color(0.55, 0.4, 0.26)
const WATER := Color(0.12, 0.65, 0.85)

var wheel: FirmRides.Ride
var _lights: Array = []
var _artists: Array = []
var _clock := 0.0

func key() -> String:
	return "resort"

func mid() -> Vector2:
	return Resort.C

func near() -> float:
	return 1300.0

func sig() -> String:
	return "%s %s %s" % [Resort.title() if Resort.has() else "", Resort.st()["parts"], Resort.show_today()] if Resort.has() else ""

func build(k: BuildKit) -> void:
	var y := at(Vector2.ZERO).y
	var g := func(x: float, z: float, h := 0.0) -> Vector3: return Vector3(Resort.C.x + x, y + h, Resort.C.y + z)
	k.flat(Rect2(Resort.C.x - 60, Resort.C.y + 30, 120, 60), y + 0.06, Color(0.86, 0.82, 0.74), "matte", 0.06)
	k.flat(Rect2(Resort.C.x - 4, Resort.C.y + 90, 8, 150), y + 0.05, Color(0.8, 0.76, 0.68), "matte", 0.05)
	k.flat(Rect2(Resort.C.x - 130, Resort.C.y - 6, 260, 8), y + 0.05, Color(0.8, 0.76, 0.68), "matte", 0.05)
	# the board
	k.box(g.call(-5, 88), g.call(5, 88.5, 4.4), TEAL)
	k.text(Resort.title(), g.call(0, 88.6, 3.3), 0.95, Color.WHITE, 0.0, 130.0, true, 9.5)
	k.text("Курорт", g.call(0, 88.6, 1.9), 0.6, Color(1.0, 0.9, 0.6), 0.0, 80.0, true)
	spot("board", g.call(0, 91, 0.1), 4.5, func() -> String: return "Управление курортом" if Resort.has() else "Купить курортный остров: $%s" % Life.fmt(Resort.PRICE), func() -> void: world.hud.open_phone("firm", "resort"))
	spot("boat", pier(Resort.ID), 6.0, "Катер на другие острова", func() -> void: FirmTravel.menu("boat", Resort.ID))
	for i in 10:
		_palm(k, g.call(-54 + i * 12.0, 27.0))
	for i3 in 9:          # along the way to the pier
		for sx: float in [-7.0, 7.0]:
			_palm(k, g.call(sx, 98.0 + i3 * 15.0))
	for i4 in 11:
		_palm(k, g.call(-128 + i4 * 25.0, -9.0))
	var fo: Vector3 = g.call(0, 60)
	k.cyl(fo, fo + Vector3(0, 0.6, 0), 6.0, Color(0.9, 0.88, 0.82), "matte", 32, true)
	k.cyl(fo + Vector3(0, 0.55, 0), fo + Vector3(0, 0.63, 0), 5.5, WATER, "gloss", 32)
	k.cyl(fo + Vector3(0, 0.6, 0), fo + Vector3(0, 3.0, 0), 0.5, CORAL, "gloss", 14)
	k.ball(fo + Vector3(0, 3.4, 0), Vector3(1.3, 0.8, 1.3), Color(0.8, 0.95, 1.0), "gloss")
	for i5 in 8:
		var fb: Vector3 = g.call(-48 + (i5 % 4) * 32.0, 40.0 if i5 < 4 else 78.0)
		k.box(fb + Vector3(-5, 0, -1.6), fb + Vector3(5, 0.5, 1.6), Color(0.85, 0.83, 0.78))
		for f in 12:
			k.ball(fb + Vector3(-4.4 + f * 0.8, 0.75, 0.5 * (1 if f % 2 == 0 else -1)), Vector3(0.42, 0.34, 0.42), Color.from_hsv(fmod(f * 0.13 + i5 * 0.2, 1.0), 0.65, 0.95) if f % 3 != 0 else Color(0.25, 0.55, 0.22))
	if not Resort.has():
		return
	_hotel(k, g, Resort.lv("hotel"))
	if Resort.lv("pool") > 0:
		_pools(k, g, Resort.lv("pool"))
	if Resort.lv("stage") > 0:
		_stage(k, g, Resort.lv("stage"))
	if Resort.lv("cinema") > 0:
		_cinema(k, g)
	if Resort.lv("food") > 0:
		for i2 in Resort.lv("food"):
			_cafe(k, g, i2)
	if Resort.lv("shops") > 0:
		_shops(k, g, Resort.lv("shops"))
	if Resort.lv("beach") > 0:
		_beach(k)
	if Resort.lv("tour") > 0:
		spot("tour", pier(Resort.ID) + Vector3(9, 0, -6), 5.0, "Экскурсия на катере вокруг острова", _tour)

func _palm(k: BuildKit, p: Vector3) -> void:
	k.cyl(p, p + Vector3(0.4, 6.4, 0), 0.2, WOOD, "matte", 7, true)
	for a in 7:
		var d := Vector3(cos(a * TAU / 7.0), -0.18, sin(a * TAU / 7.0))
		k.beam(p + Vector3(0.4, 6.4, 0), p + Vector3(0.4, 6.7, 0) + d * 1.5, 0.34, Color(0.2, 0.5, 0.18), "matte")
		k.beam(p + Vector3(0.4, 6.7, 0) + d * 1.5, p + Vector3(0.4, 6.1, 0) + d * 2.9, 0.26, Color(0.24, 0.56, 0.2), "matte")

func _hotel(k: BuildKit, g: Callable, lv: int) -> void:
	for t in lv:
		var x := -95.0 + t * 36.0
		var fl: int = [8, 13, 19][t]
		var h := fl * 3.3 + 4.5
		k.box(g.call(x - 13, -62), g.call(x + 13, -46, h), WHITE)
		k.box(g.call(x - 14, -63, h), g.call(x + 14, -44.5, h + 0.8), TEAL, false)
		for f in fl:
			var fy := 4.6 + f * 3.3
			k.box(g.call(x - 13.2, -46, fy), g.call(x + 13.2, -44.4, fy + 0.16), Color(0.86, 0.87, 0.86), false)
			k.box(g.call(x - 13.2, -44.5, fy + 0.16), g.call(x + 13.2, -44.4, fy + 1.05), Color(0.55, 0.8, 0.85), false, "gloss")
			for w in 7:
				var lit := (w * 5 + f * 3 + t) % 4 == 0
				k.glow(g.call(x - 12.4 + w * 3.6, -46.0, fy + 0.3), g.call(x - 10.0 + w * 3.6, -45.94, fy + 2.6), Color(1.0, 0.85, 0.55) if lit else Color(0.2, 0.34, 0.42))
		k.box(g.call(x - 6, -46), g.call(x + 6, -39, 4.2), TEAL, true)
		k.box(g.call(x - 5, -39.05, 0.1), g.call(x + 5, -38.95, 3.5), Color(0.4, 0.65, 0.75), false, "gloss")
	k.text(Resort.title(), g.call(-95.0, -44.3, 8 * 3.3 + 5.6 + 1.6), 2.4, CORAL, 0.0, 380.0, true, 25.0)
	k.lamp(g.call(-95, -36, 4.5), 18.0, 1.4, Color(1.0, 0.9, 0.7))
	spot("sleep", g.call(-95, -36.5, 0.1), 4.5, "Гостиница: отдохнуть до утра", func() -> void:
		Game.skip_hours(maxf(fposmod(8.0 - Game.time_hours, 24.0), 1.0))
		Game.heal(200.0)
		world.hud.notify("Доброе утро! Море тёплое, завтрак накрыт."))
	folk(g.call(-95, -32), [[Vector3(-4, 0.1, 0), 0.4, "talk", "guest"], [Vector3(-3, 0.1, 1.2), 3.4, "talk", "guest"], [Vector3(6, 0.1, 2), 1.0, "phone", "guest"], [Vector3(1.8, 0.1, -3.4), 3.14, "idle", "clerk"]])

func _pools(k: BuildKit, g: Callable, lv: int) -> void:
	for i in lv:
		var x := -16.0 + i * 30.0
		k.box(g.call(x - 13, -40), g.call(x + 13, -14, 0.45), Color(0.9, 0.9, 0.87))
		k.box(g.call(x - 11, -38, 0.3), g.call(x + 11, -16, 0.5), WATER, false, "gloss")
		for s in 5:
			k.box(g.call(x - 11 + s * 4.8, -12.6, 0.0), g.call(x - 9.8 + s * 4.8, -10.4, 0.5), WHITE)
			k.box(g.call(x - 11 + s * 4.8, -10.9, 0.5), g.call(x - 9.8 + s * 4.8, -10.4, 1.0), CORAL, false)
	# a slide
	var last: Vector3 = Vector3.ZERO
	var top: Vector3 = g.call(-16, -52, 8.6)
	for q in 26:
		var a := q / 25.0
		var p: Vector3 = g.call(-16 + sin(a * TAU * 1.1) * 7.0, -52 + a * 20.0, 8.4 * pow(1.0 - a, 0.8) + 0.7)
		if q > 0:
			k.beam(last, p, 1.1, CORAL, "gloss")
		last = p
	k.box(top + Vector3(-1.6, -8.6, -1.6), top + Vector3(1.6, 0, 1.6), WHITE)
	spot("swim", g.call(-30.6, -26, 0.1), 3.6, "Искупаться и прокатиться с горки", func() -> void: _dip("Вжух! С горки прямо в воду."))
	folk(g.call(-16, -10), [[Vector3(-10, 0.5, -1.5), 0.0, "sunbathe", "guest"], [Vector3(-5.2, 0.5, -1.5), 0.0, "sunbathe", "guest"], [Vector3(4, 0.1, 1), 2.2, "talk", "guest"], [Vector3(5, 0.1, 2), 5.0, "talk", "guest"]])

func _dip(t: String) -> void:
	var it := world.interactions
	if it.busy():
		return
	it.set_busy(true)
	await world.hud.fade(1.0, 0.35)
	Audio.play("splash", -4.0)
	Game.skip_hours(0.5)
	Game.heal(120.0)
	Progress.add_xp(5, "fun")
	await world.hud.fade(0.0, 0.45)
	it.set_busy(false)
	world.hud.notify(t)

func _stage(k: BuildKit, g: Callable, lv: int) -> void:
	var w := 10.0 + lv * 3.0
	k.box(g.call(100 - w, -76), g.call(100 + w, -62, 1.4), Color(0.15, 0.15, 0.18))
	k.box(g.call(100 - w, -76, 1.4), g.call(100 + w, -75.4, 11.0), Color(0.08, 0.08, 0.1))
	for sx: float in [-1.0, 1.0]:
		k.box(g.call(100 + sx * w - 0.4, -76, 0), g.call(100 + sx * w + 0.4, -61.6, 11.0), Color(0.3, 0.31, 0.35))
		k.box(g.call(100 + sx * (w - 2.0) - 1.2, -63.4, 1.4), g.call(100 + sx * (w - 2.0) + 1.2, -62.2, 5.2), Color(0.05, 0.05, 0.06))
	k.box(g.call(100 - w - 0.6, -77, 11.0), g.call(100 + w + 0.6, -61, 11.6), CORAL, false)
	k.glow(g.call(100 - w + 1.5, -75.38, 3.0), g.call(100 + w - 1.5, -75.3, 9.6), Color(0.35, 0.1, 0.55) if Resort.show_today() else Color(0.07, 0.07, 0.12))
	k.text(Lang.t(String(Resort.STARS[int(Resort.st()["star"])][0])) if Resort.show_today() else Resort.title(), g.call(100, -75.2, 6.4), 1.8, Color(1.0, 0.85, 0.4), 0.0, 200.0, true, w * 1.7)
	for r in 3 + lv:
		for c in 10:
			k.box(g.call(100 - 9 + c * 1.9, -54 + r * 2.2, 0.0), g.call(100 - 7.9 + c * 1.9, -53.3 + r * 2.2, 0.5), TEAL)
	spot("show", g.call(100, -56.6, 0.1), 5.0, func() -> String: return "Смотреть концерт" if Resort.show_today() else "Сцена ждёт артистов: устроить концерт", func() -> void:
		if Resort.show_today():
			FirmSeat.watch(g.call(100.4, -49.2, 0.1), g.call(100, -66, 3.4))
			Progress.add_xp(6, "fun")
		else:
			world.hud.open_phone("firm", "resort"))
	if Resort.show_today():
		folk(g.call(100, -50), [[Vector3(-6, 0.1, -3), PI * 0.0, "dance", "guest"], [Vector3(-3, 0.1, -4), 0.2, "dance", "guest"], [Vector3(4, 0.1, -4), -0.2, "dance", "guest"], [Vector3(7, 0.1, -2.6), 0.0, "wave", "guest"], [Vector3(0, 0.1, -5), 0.1, "dance", "guest"]])
		folk(g.call(100, -66, 1.4), [[Vector3(0, 0.05, 1), PI, "dance", "guest"], [Vector3(-3.4, 0.05, 0), PI, "dance", "guest"], [Vector3(3.4, 0.05, 0), PI, "dance", "guest"]])

func _cinema(k: BuildKit, g: Callable) -> void:
	k.box(g.call(98, 58), g.call(99, 82, 10.6), Color(0.1, 0.1, 0.12))
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(21.0, 8.4)
	scr.mesh = qm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/cinema.gdshader")
	scr.material_override = sm
	scr.position = g.call(97.9, 70, 5.8)
	scr.rotation.y = -PI * 0.5
	scr.visibility_range_end = 260.0
	k.root.add_child(scr)
	for r in 4:
		for c in 6:
			k.box(g.call(70 + r * 4.0, 61 + c * 3.2, 0), g.call(71.5 + r * 4.0, 62.6 + c * 3.2, 0.42), Color.from_hsv(fmod(r * 0.3 + c * 0.14, 1.0), 0.55, 0.9))
	spot("film", g.call(75, 70, 0.1), 5.0, "Смотреть кино под звёздами", func() -> void: FirmSeat.watch(g.call(76.6, 70.2, 0.1), g.call(97.9, 70, 5.8)))
	folk(g.call(75, 70), [[Vector3(-3.5, 0.45, -3.4), -PI * 0.5, "sit", "guest"], [Vector3(0.6, 0.45, 5.0), -PI * 0.5, "sit", "guest"]])

func _cafe(k: BuildKit, g: Callable, i: int) -> void:
	var x := -100.0 + i * 24.0
	k.box(g.call(x - 9, 14), g.call(x + 9, 24, 4.2), [WHITE, Color(0.95, 0.85, 0.6), Color(0.75, 0.9, 0.9)][i])
	k.box(g.call(x - 10, 13.4, 4.2), g.call(x + 10, 28, 4.6), [CORAL, TEAL, Color(0.95, 0.75, 0.2)][i], false)
	for w in 4:
		k.glow(g.call(x - 8 + w * 4.2, 24.0, 1.0), g.call(x - 5 + w * 4.2, 24.06, 3.2), Color(1.0, 0.86, 0.6))
	k.text(["Рыбный дворик", "Пицца у моря", "Манго-бар"][i], g.call(x, 28.1, 4.4), 0.95, Color.WHITE, 0.0, 120.0, true, 17.0)
	for t in 4:
		var p: Vector3 = g.call(x - 7 + t * 4.6, 32.0)
		k.cyl(p, p + Vector3(0, 0.75, 0), 0.07, WHITE, "matte", 7)
		k.cyl(p + Vector3(0, 0.75, 0), p + Vector3(0, 0.82, 0), 0.75, WOOD, "matte", 14)
		k.cyl(p + Vector3(0, 0.8, 0), p + Vector3(0, 2.5, 0), 0.04, WHITE, "matte", 6)
		k.cyl(p + Vector3(0, 2.4, 0), p + Vector3(0, 2.9, 0), 1.5, [CORAL, TEAL, Color(0.95, 0.75, 0.2)][i], "matte", 12)
	spot("eat%d" % i, g.call(x, 28.6, 0.1), 3.4, "Пообедать — $%d" % (16 + i * 4), func() -> void:
		if Game.spend(16 + i * 4, "Ресторан курорта"):
			Game.heal(80.0)
			world.hud.notify("Вкусно и с видом на океан!"))
	folk(g.call(x, 32), [[Vector3(-7, 0.1, 1.3), PI, "eat", "guest"], [Vector3(-2.4, 0.1, -1.2), 0.0, "talk", "guest"], [Vector3(6.6, 0.1, 1.2), PI, "eat", "guest"]])

func _shops(k: BuildKit, g: Callable, lv: int) -> void:
	for i in 2 + lv * 2:
		var x := 8.0 + i * 11.0
		var c := Color.from_hsv(fmod(i * 0.21 + 0.05, 1.0), 0.45, 0.95)
		k.box(g.call(x, 10), g.call(x + 10, 19, 4.0), c)
		k.box(g.call(x - 0.2, 19, 2.9), g.call(x + 10.2, 21.4, 3.2), c.darkened(0.3), false)
		k.glow(g.call(x + 1, 19.0, 0.6), g.call(x + 9, 19.06, 2.7), Color(1.0, 0.95, 0.85))
		k.text(["Сувениры", "Мода", "Игрушки", "Подарки", "Сладости", "Очки", "Книги", "Шляпы"][i % 8], g.call(x + 5, 19.1, 3.5), 0.6, Color.WHITE, 0.0, 70.0, true, 9.0)
	spot("shop", g.call(18, 22.6, 0.1), 4.0, "Купить сувенир — $%d" % 25, func() -> void:
		if Game.spend(25, "Сувенир"):
			Progress.count("resort_gifts")
			Progress.add_xp(4, "fun")
			world.hud.notify("Ракушка с надписью «Коралловая бухта». Друзьям понравится."))
	folk(g.call(24, 24), [[Vector3(-6, 0.1, 0), 3.0, "idle", "guest"], [Vector3(2, 0.1, 1), 0.7, "phone", "guest"], [Vector3(8, 0.1, -0.4), 2.7, "talk", "guest"]])

func _shore() -> Dictionary:
	return IsleBuild.pier(gen, Resort.ID)

func _beach(k: BuildKit) -> void:
	var s := _shore()
	var p: Vector2 = s["p"]
	var d: Vector2 = s["d"]
	var side := Vector2(-d.y, d.x)
	for i in 6 + Resort.lv("beach") * 6:
		var q := p + side * (22.0 + (i / 2) * 7.5) * (1.0 if i % 2 == 0 else -1.0) - d * (9.0 + (i % 3) * 4.0)
		var y := gen.surface_at(q.x, q.y)
		if y < 0.6:
			continue
		var w := Vector3(q.x, y, q.y)
		k.cyl(w, w + Vector3(0, 2.3, 0), 0.04, WHITE, "matte", 6)
		k.cyl(w + Vector3(0, 2.2, 0), w + Vector3(0, 2.8, 0), 1.6, Color.from_hsv(fmod(i * 0.17, 1.0), 0.65, 0.95), "matte", 12)
		k.box(w + Vector3(0.7, 0.1, -0.9), w + Vector3(1.4, 0.35, 0.9), WHITE)
	var at_ := p - d * 12.0 + side * 16.0
	var b := Vector3(at_.x, gen.surface_at(at_.x, at_.y), at_.y)
	spot("sun", b, 5.0, "Позагорать на пляже", func() -> void:
		Game.skip_hours(1.0)
		Game.heal(100.0)
		world.hud.notify("Час под солнцем: вы отдохнули."))
	folk(b, [[Vector3(4, 0.1, 2), 0.3, "sunbathe", "guest"], [Vector3(-3, 0.1, 1), 2.0, "idle", "guest"], [Vector3(-4.2, 0.1, 1.6), 5.2, "talk", "guest"]])

## the big wheel with twelve seats: builds it into n, returns the ride (the seaside of the own city has one too)
static func make_wheel(n: Node3D, col: StaticCollider, o: Vector3) -> FirmRides.Ride:
	var k := BuildKit.new(Transform3D(), col)
	for sx: float in [-1.0, 1.0]:
		k.beam(o + Vector3(sx * 9.0, 0, -2.2), o + Vector3(0, 20.0, -2.2), 0.6, WHITE)
		k.beam(o + Vector3(sx * 9.0, 0, 2.2), o + Vector3(0, 20.0, 2.2), 0.6, WHITE)
	k.beam(o + Vector3(0, 20, -2.6), o + Vector3(0, 20, 2.6), 0.8, TEAL)
	k.box(o + Vector3(-3, 0, 2.6), o + Vector3(3, 0.5, 6), Color(0.85, 0.85, 0.83))
	n.add_child(k.finish())
	var hub := Node3D.new()
	n.add_child(hub)
	hub.position = o + Vector3(0, 20, 0)
	var rim := BuildKit.new(Transform3D(), null)
	for z: float in [-1.3, 1.3]:
		for i in 24:
			var a := i * TAU / 24.0
			var b := (i + 1) * TAU / 24.0
			rim.beam(Vector3(cos(a) * 17.0, sin(a) * 17.0, z), Vector3(cos(b) * 17.0, sin(b) * 17.0, z), 0.28, CORAL)
			if i % 2 == 0:
				rim.beam(Vector3(0, 0, z), Vector3(cos(a) * 17.0, sin(a) * 17.0, z), 0.12, WHITE)
	hub.add_child(rim.finish())
	var r := FirmRides.Ride.new()
	r.kind = "wheel"
	r.title = Lang.t("Колесо обозрения")
	r.node = hub
	for c in 12:
		var arm := Node3D.new()
		n.add_child(arm)
		var ck := BuildKit.new(Transform3D(), null)
		var hue := Color.from_hsv(c / 12.0, 0.6, 0.95)
		ck.box(Vector3(-1.1, -2.6, -1.0), Vector3(1.1, -2.4, 1.0), hue, false)
		ck.box(Vector3(-1.1, -2.4, -1.0), Vector3(1.1, -1.6, -0.92), hue, false)
		ck.box(Vector3(-1.1, -2.4, 0.92), Vector3(1.1, -1.6, 1.0), hue, false)
		ck.box(Vector3(-1.2, -0.3, -1.1), Vector3(1.2, -0.1, 1.1), WHITE, false)
		for q: Vector2 in [Vector2(-1, -0.9), Vector2(1, -0.9), Vector2(-1, 0.9), Vector2(1, 0.9)]:
			ck.beam(Vector3(q.x, -1.6, q.y), Vector3(q.x, -0.2, q.y), 0.07, WHITE)
		var seat := ck.finish()
		arm.add_child(seat)
		r.seats.append(seat)
	r.eye = Vector3(0, -1.0, 0)
	r.exit = o + Vector3(0, 0.7, 5.0)
	r.step(0.0)
	return r

func alive(n: Node3D) -> void:
	wheel = null
	if Resort.lv("fun") < 1:
		return
	# the big wheel turns, one may get on
	var o := Vector3(Resort.C.x + 104.0, at(Vector2.ZERO).y, Resort.C.y + 6.0)
	var k := BuildKit.new(Transform3D(), up["col"])
	if Resort.lv("fun") > 1:
		k.box(o + Vector3(-34, 0, -10), o + Vector3(-14, 6.0, 6), Color(0.4, 0.2, 0.55))
		k.text("Игровой зал", o + Vector3(-24, 4.6, 6.1), 1.4, Color(1.0, 0.85, 0.3), 0.0, 130.0, true, 18.0)
		for j in 5:
			k.glow(o + Vector3(-33 + j * 4.0, 0.5, 6.0), o + Vector3(-30.4 + j * 4.0, 3.4, 6.06), Color.from_hsv(fmod(j * 0.2, 1.0), 0.6, 1.0))
	n.add_child(k.finish())
	wheel = make_wheel(n, up["col"], o)
	spot("wheel", o + Vector3(0, 0.6, 4.6), 3.6, func() -> String: return wheel.prompt() if wheel != null else "", func() -> void:
		if wheel != null:
			wheel.board())
	folk(o + Vector3(0, 0, 8), [[Vector3(-3, 0.1, 0), 0.2, "idle", "guest"], [Vector3(2.4, 0.1, 1), 0.5, "talk", "guest"], [Vector3(3.4, 0.1, 1.4), 3.6, "talk", "guest"]])

func work(d: float) -> void:
	_clock += d
	if wheel != null:
		wheel.step(minf(d, 0.1))
		if wheel.rider != null:
			wheel.rider.update(d)

func gone() -> void:
	if wheel != null and wheel.rider != null:
		wheel.rider.stop()
	wheel = null

func _tour() -> void:
	if not can_go():
		return
	var s: Dictionary = Isles.by_id(Resort.ID)
	var c: Vector2 = s["c"]
	var r: Vector2 = s["r"]
	var pts := []
	var a0 := atan2(float((_shore()["d"] as Vector2).y), float((_shore()["d"] as Vector2).x))
	for i in 25:
		var a := a0 + i * TAU / 24.0
		var k := 1.0
		var q := c + Vector2(cos(a), sin(a)) * Vector2(r.x, r.y) * k
		while gen.height_at(q.x, q.y) > -4.0 and k < 1.8:
			k += 0.04
			q = c + Vector2(cos(a), sin(a)) * Vector2(r.x, r.y) * k
		pts.append(Vector3(q.x, 0.5, q.y))
	var d := Atelier.fix({"kind": "boat", "style": "cabin", "c1": "f8fafc", "c2": "0f766e"})
	var b := AtelierBuild.statue(Atelier.spec(d), Color("f8fafc"), Color("0f766e"))
	var t := Tour.new()
	t.name_ = Lang.t("Экскурсия")
	t.eye = Vector3(0, 2.6, 0.8)
	t.far = 13.0
	t.says = [[0.02, "Капитан: «Добро пожаловать на борт! Обойдём остров за полторы минуты.»"], [0.3, "Капитан: «Слева рифы. Там живёт старая черепаха, ей больше ста лет.»"], [0.55, "Капитан: «В этих водах весной видят китов.»"], [0.82, "Капитан: «А вот и огни вашего курорта. Красиво, правда?»"]]
	t.done = func() -> void:
		Progress.count("resort_tours")
		Progress.add_xp(25, "fun")
		Game.heal(40.0)
	t.begin(world, b, pts, 90.0, pier(Resort.ID))
	ride = t
