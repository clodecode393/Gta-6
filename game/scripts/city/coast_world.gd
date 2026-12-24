class_name CoastWorld
extends OpenSite
## The seaside of the player's city as one sees it: the promenade follows the shore, piers and cranes stand out in the water.

const WHITE := Color(0.95, 0.95, 0.93)
const STONE := Color(0.78, 0.74, 0.67)
const WOOD := Color(0.52, 0.38, 0.25)
const DARK := Color(0.17, 0.18, 0.22)
const X0 := -1690.0
const X1 := -700.0

var _cranes: Array = []
var _clock := 0.0

func key() -> String:
	return "coast"

func mid() -> Vector2:
	return Vector2(-1200, -7980)

func near() -> float:
	return 1300.0

func sig() -> String:
	return str(Coast.st()) if OwnCity.has() else "-"

## where the land ends at this x: the place whose height is h
func shore(x: float, h := 1.5) -> float:
	var z := -8150.0
	while z < -7700.0 and gen.surface_at(x, z) > h:
		z += 4.0
	return z

func on(x: float, z: float, h := 0.0) -> Vector3:
	return Vector3(x, gen.surface_at(x, z) + h, z)

func build(k: BuildKit) -> void:
	_cranes.clear()
	if not OwnCity.has():
		return
	if Coast.lv("walk") > 0:
		_walk(k, Coast.lv("walk"))
	if Coast.lv("beach") > 0:
		_beach(k, Coast.lv("beach"))
	if Coast.lv("yacht") > 0:
		_yacht(k, Coast.lv("yacht"))
	if Coast.lv("port") > 0:
		_port(k, Coast.lv("port"))
	if Coast.lv("sea") > 0:
		_sea(k, Coast.lv("sea"))
	if Coast.lv("bridge") > 0:
		_bridge(k, Coast.lv("bridge"))
	if Coast.lv("grand") > 0:
		_grand(k, Coast.lv("grand"))

func _walk(k: BuildKit, lv: int) -> void:
	var last := Vector3.ZERO
	var i := 0
	var x := X0
	while x < X1:
		var z := shore(x, 2.6) - 7.0
		var p := on(x, z, 0.06)
		if i > 0:
			var v := p - last
			k.box_t(Transform3D(Basis.looking_at(v.normalized(), Vector3.UP), (last + p) * 0.5), Vector3(7.0, 0.3, v.length() + 0.8), STONE, true)
			var side := Vector3(-v.z, 0, v.x).normalized()
			if side.z < 0.0:
				side = -side
			k.beam(last + side * 3.3 + Vector3(0, 1.05, 0), p + side * 3.3 + Vector3(0, 1.05, 0), 0.08, WHITE, "matte")
			k.beam(p + side * 3.3, p + side * 3.3 + Vector3(0, 1.05, 0), 0.08, WHITE, "matte")
			if i % 3 == 0:
				k.cyl(p - side * 2.8, p - side * 2.8 + Vector3(0, 4.6, 0), 0.08, DARK, "metal", 8)
				k.ball(p - side * 2.8 + Vector3(0, 4.8, 0), Vector3(0.3, 0.3, 0.3), Color(1.0, 0.93, 0.75), "gloss")
				if i % 9 == 0:
					k.lamp(p - side * 2.4 + Vector3(0, 4.4, 0), 15.0, 1.3, Color(1.0, 0.88, 0.66))
			elif i % 3 == 1:
				var t := p - side * 5.6
				t.y = gen.surface_at(t.x, t.z)
				k.cyl(t, t + Vector3(0.3, 6.0, 0), 0.2, WOOD, "matte", 7, true)
				for a in 7:
					var d := Vector3(cos(a * TAU / 7.0), -0.2, sin(a * TAU / 7.0))
					k.beam(t + Vector3(0.3, 6.1, 0), t + Vector3(0.3, 6.0, 0) + d * 2.6, 0.32, Color(0.2, 0.52, 0.2), "matte")
			elif lv > 1:
				k.box_t(Transform3D(Basis.looking_at(v.normalized(), Vector3.UP), p - side * 2.6 + Vector3(0, 0.4, 0)), Vector3(0.5, 0.1, 2.0), WOOD)
		last = p
		x += 14.0
		i += 1
	var c := on(-1290.0, shore(-1290.0, 2.6) - 7.0, 0.2)
	if lv > 1:          # a stage for musicians
		k.cyl(c + Vector3(0, 0, -7.5), c + Vector3(0, 0.6, -7.5), 3.4, WHITE, "matte", 20, true)
		for a2 in 6:
			var q := c + Vector3(cos(a2 * TAU / 6.0) * 3.0, 0.6, -7.5 + sin(a2 * TAU / 6.0) * 3.0)
			k.cyl(q, q + Vector3(0, 2.8, 0), 0.1, WHITE, "matte", 8)
		k.cyl(c + Vector3(0, 3.4, -7.5), c + Vector3(0, 4.3, -7.5), 3.9, Color(0.2, 0.5, 0.6), "matte", 20)
	k.text(OwnCity.title(), c + Vector3(0, 3.4 if lv < 2 else 5.4, -7.5), 1.2, Color(1.0, 0.9, 0.65), 0.0, 160.0, true)
	spot("bench", c, 4.5, "Посидеть у моря", func() -> void:
		Game.skip_hours(0.5)
		Game.heal(50.0)
		world.hud.notify("Волны, чайки и огни вашего города."))
	for w in 2 + lv:
		var fx := -1540.0 + w * 210.0
		folk(on(fx, shore(fx, 2.6) - 7.0, 0.2), [[Vector3(-3, 0.1, 0), 0.4, "talk", "guest"], [Vector3(-2, 0.1, 0.8), 3.5, "talk", "guest"], [Vector3(4, 0.1, -1), 1.2, "idle", "guest"]])

func _beach(k: BuildKit, lv: int) -> void:
	for i in 10 + lv * 8:
		var x := -1480.0 + i * 8.5
		var p := on(x, shore(x, 1.5) - 1.5 - (i % 2) * 2.2)
		k.cyl(p, p + Vector3(0, 2.3, 0), 0.04, WHITE, "matte", 6)
		k.cyl(p + Vector3(0, 2.2, 0), p + Vector3(0, 2.8, 0), 1.5, Color.from_hsv(fmod(i * 0.21, 1.0), 0.6, 0.95), "matte", 12)
		k.box(p + Vector3(0.8, 0.1, -0.9), p + Vector3(1.4, 0.35, 0.9), WHITE)
	var t := on(-1440.0, shore(-1440.0, 1.2))
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		k.beam(t + Vector3(c.x * 1.3, 0, c.y * 1.3), t + Vector3(c.x, 3.2, c.y), 0.14, WOOD, "matte")
	k.box(t + Vector3(-1.3, 3.2, -1.3), t + Vector3(1.3, 3.35, 1.3), WHITE)
	k.box(t + Vector3(-1.2, 3.35, -1.2), t + Vector3(1.2, 5.2, 0.2), Color(0.9, 0.2, 0.18), false)
	spot("sun", on(-1410.0, shore(-1410.0, 1.8) - 1.0), 5.0, "Позагорать на пляже", func() -> void:
		Game.skip_hours(1.0)
		Game.heal(100.0)
		world.hud.notify("Час под солнцем: вы отдохнули."))
	folk(on(-1410.0, shore(-1410.0, 1.8) - 1.0), [[Vector3(4, 0.1, 0), 0.3, "sunbathe", "guest"], [Vector3(-4, 0.1, -0.6), 2.0, "idle", "guest"], [Vector3(-7, 0.1, 0), 0.0, "sunbathe", "guest"]])

## a pier of boards from the shore into the sea; returns where it begins and where it ends
func _pier(k: BuildKit, x: float, ln: float, w: float) -> Array:
	var z := shore(x, 2.2) - 2.0
	var y := maxf(gen.surface_at(x, z), 1.7)
	k.box(Vector3(x - w, y - 0.25, z), Vector3(x + w, y, z + ln), WOOD)
	var s := 6.0
	while s < ln:
		for sx: float in [-1.0, 1.0]:
			k.cyl(Vector3(x + sx * (w - 0.2), -6.0, z + s), Vector3(x + sx * (w - 0.2), y + 0.7, z + s), 0.18, DARK, "matte", 7)
		s += 9.0
	return [Vector3(x, y, z), Vector3(x, y, z + ln)]

func _yacht(k: BuildKit, lv: int) -> void:
	for n in lv:
		var x := -1600.0 + n * 62.0
		var q := _pier(k, x, 92.0, 1.8)
		for i in 5:
			var side := -1.0 if i % 2 == 0 else 1.0
			var st: String = ["day", "speed", "cat", "cabin", "fly"][i]
			var kind := "yacht" if st in ["day", "cat", "fly"] else "boat"
			var d := Atelier.fix({"kind": kind, "style": st, "c1": "f8fafc", "c2": ["0f172a", "0369a1", "b91c1c", "0f766e", "1e3a8a"][(i + n) % 5], "script": 0, "emblem": 0})
			var sp := Atelier.spec(d)
			var b := AtelierBuild.statue(sp, Color("f8fafc"), Color(String(d["c2"])))
			b.position = Vector3(x + side * (3.0 + float(sp["wid"]) * 0.5), 0.25, (q[0] as Vector3).z + 34.0 + i * 12.5)
			b.rotation.y = side * -PI * 0.5 if float(sp["len"]) < 14.0 else (0.0 if i % 2 == 0 else PI)
			k.root.add_child(b)
	var h := on(-1569.0, shore(-1569.0, 2.6) - 24.0)
	k.box(h + Vector3(-10, -1, -5), h + Vector3(10, 4.4, 5), WHITE)
	k.box(h + Vector3(-11, 4.4, -6), h + Vector3(11, 4.8, 6), Color(0.12, 0.35, 0.6), false)
	for w in 5:
		k.glow(h + Vector3(-9 + w * 3.8, 0.8, 5.0), h + Vector3(-6.4 + w * 3.8, 3.4, 5.06), Color(1.0, 0.88, 0.62))
	k.text("Яхт-клуб", h + Vector3(0, 5.7, 5.2), 1.5, Color(0.8, 0.95, 1.0), 0.0, 200.0, true)
	spot("sail", h + Vector3(0, 0.1, 8.0), 4.5, "Морская прогулка", _sail)
	folk(h + Vector3(0, 0, 8), [[Vector3(-4, 0.1, 0), 0.6, "talk", "guest"], [Vector3(-3, 0.1, 1), 3.7, "talk", "guest"], [Vector3(5, 0.1, 0.4), 1.4, "phone", "guest"]])

func _sail() -> void:
	if not can_go():
		return
	var pts := []
	for q: Vector2 in [Vector2(-1569, 90), Vector2(-1500, 220), Vector2(-1200, 330), Vector2(-850, 300), Vector2(-700, 420), Vector2(-1100, 560), Vector2(-1560, 420), Vector2(-1620, 220), Vector2(-1569, 110)]:
		pts.append(Vector3(q.x, 0.5, shore(clampf(q.x, X0, X1), 0.0) + q.y))
	var d := Atelier.fix({"kind": "yacht", "style": "day", "c1": "f8fafc", "c2": "0369a1"})
	var t := Tour.new()
	t.name_ = Lang.t("Морская прогулка")
	t.eye = Vector3(0, 5.2, 1.0)
	t.far = 19.0
	t.says = [[0.04, "Капитан: «Отдаём швартовы. Посмотрите на свой город с воды.»"], [0.4, "Капитан: «Такой берег был пустым, пока вы не взялись за дело.»"], [0.8, "Капитан: «Возвращаемся. Ветер сегодня добрый.»"]]
	t.done = func() -> void:
		Progress.count("coast_sails")
		Progress.add_xp(25, "fun")
		Game.heal(50.0)
	t.begin(world, AtelierBuild.statue(Atelier.spec(d), Color("f8fafc"), Color("0369a1")), pts, 80.0, on(-1569.0, shore(-1569.0, 2.6) - 15.0, 0.4))
	ride = t

func _port(k: BuildKit, lv: int) -> void:
	var x := -820.0
	var z := shore(x, 2.4) - 26.0
	var y := gen.surface_at(x, z)
	k.box(Vector3(x - 60, y - 6, z), Vector3(x + 60, y + 0.25, z + 46), Color(0.55, 0.56, 0.58))
	for i in 18 * lv:
		var c := Color.from_hsv(fmod(i * 0.137, 1.0), 0.6, 0.75)
		var cx := x - 54.0 + (i % 6) * 13.4
		var cz := z + 4.0 + (int(i / 6) % 3) * 3.4
		var cy := y + 0.25 + int(i / 18) * 2.6
		k.box(Vector3(cx, cy, cz), Vector3(cx + 12.2, cy + 2.55, cz + 2.5), c, i < 18)
	for n in lv:
		var gx := x - 24.0 + n * 46.0
		for sx: float in [-7.0, 7.0]:
			for sz: float in [24.0, 40.0]:
				k.box(Vector3(gx + sx - 0.5, y, z + sz - 0.5), Vector3(gx + sx + 0.5, y + 22.0, z + sz + 0.5), Color(0.9, 0.45, 0.1), true)
		k.box(Vector3(gx - 1.2, y + 22.0, z + 12.0), Vector3(gx + 1.2, y + 24.0, z + 82.0), Color(0.9, 0.45, 0.1), false)
		k.box(Vector3(gx - 7.5, y + 20.5, z + 23.5), Vector3(gx + 7.5, y + 22.0, z + 40.5), Color(0.9, 0.45, 0.1), false)
	# the ship at the quay
	var s := Vector3(x + 2.0, 0.0, z + 62.0)
	k.box(s + Vector3(-52, -3, -8), s + Vector3(44, 5.0, 8), Color(0.15, 0.22, 0.38))
	k.box(s + Vector3(-52, -3, -8.1), s + Vector3(44, -0.2, 8.1), Color(0.55, 0.13, 0.12), false)
	for b in 4:
		k.box(s + Vector3(44 + b * 3.0, -2.0 + b * 1.0, -8 + b * 1.8), s + Vector3(47 + b * 3.0, 5.4, 8 - b * 1.8), Color(0.15, 0.22, 0.38), false)
	k.box(s + Vector3(-50, 5.0, -7), s + Vector3(-38, 17.0, 7), WHITE)
	for f in 3:
		k.glow(s + Vector3(-37.98, 8.0 + f * 3.0, -6), s + Vector3(-37.9, 9.4 + f * 3.0, 6), Color(0.6, 0.85, 1.0))
	for q in 21:
		k.box(s + Vector3(-34 + (q % 7) * 10.6, 5.0 + int(q / 7) * 2.6, -7), s + Vector3(-24 + (q % 7) * 10.6, 7.5 + int(q / 7) * 2.6, 7), Color.from_hsv(fmod(q * 0.19 + 0.3, 1.0), 0.55, 0.75), false)
	k.text("Порт", Vector3(x, y + 6.4, z - 0.2), 2.0, Color(1.0, 0.85, 0.4), PI, 220.0, true)
	k.lamp(Vector3(x, y + 9, z + 12), 34.0, 1.6, Color(1.0, 0.93, 0.8))
	spot("port", Vector3(x - 30.0, y + 0.25, z + 19.0), 5.0, "Помочь крановщику: погрузить контейнер", _load)
	folk(Vector3(x - 26.0, y + 0.25, z + 20.0), [[Vector3(-3, 0.05, 0), 0.6, "idle", "worker"], [Vector3(4, 0.05, 1), 2.6, "talk", "worker"]])

var _worked := -1

func _load() -> void:
	var it := world.interactions
	if it.busy():
		return
	if _worked == Game.day:
		world.hud.notify("На сегодня погрузка окончена. Приходите завтра.")
		return
	_worked = Game.day
	it.set_busy(true)
	world.player.work_anim = "work"
	Audio.play("ui_click", -4.0)
	await get_tree().create_timer(4.0).timeout
	world.player.work_anim = ""
	it.set_busy(false)
	Bank.credit(1200, "Работа в порту")
	Progress.add_xp(20, "work")
	world.hud.notify("Контейнер на борту! +$1 200", 3.0, UIStyle.MONEY)

func _sea(k: BuildKit, lv: int) -> void:
	var x := -1010.0
	var q := _pier(k, x, 78.0, 3.0)
	var h := on(x - 24.0, shore(x - 24.0, 2.6) - 20.0)
	k.box(h + Vector3(-9, -1, -5), h + Vector3(9, 5.0, 5), Color(0.9, 0.93, 0.95))
	k.box(h + Vector3(-9.5, 5.0, -5.5), h + Vector3(9.5, 5.5, 5.5), Color(0.95, 0.75, 0.2), false)
	k.box(h + Vector3(-8, 0.6, 5.0), h + Vector3(8, 3.8, 5.08), Color(0.4, 0.62, 0.75), false, "gloss")
	k.text("Гидроаэропорт", h + Vector3(0, 6.4, 5.2), 1.3, Color(1.0, 0.85, 0.35), 0.0, 200.0, true)
	for i in 1 + lv:
		var side := -1.0 if i % 2 == 0 else 1.0
		var d := Atelier.fix({"kind": "plane", "style": "light", "c1": "f5f5f5", "c2": ["c1121f", "0369a1", "ca8a04"][i % 3], "script": 0, "emblem": 0})
		var b := AtelierBuild.statue(Atelier.spec(d), Color("f5f5f5"), Color(String(d["c2"])))
		var bp := Vector3(x + side * 10.5, 0.9, (q[0] as Vector3).z + 38.0 + i * 15.0)
		b.position = bp
		k.root.add_child(b)
		for s: float in [-1.0, 1.0]:          # floats
			k.cyl(bp + Vector3(s * 1.3, -0.3, -3.2), bp + Vector3(s * 1.3, -0.3, 2.4), 0.42, WHITE, "gloss", 10)
	spot("fly", h + Vector3(0, 0.1, 8.0), 4.5, "Гидросамолёт: лететь…", func() -> void: FirmTravel.menu("plane", OwnCity.ID))
	folk(h + Vector3(0, 0, 8), [[Vector3(-4, 0.1, 0), 0.4, "phone", "guest"], [Vector3(3, 0.1, 1), 2.8, "idle", "guest"]])

func _grand(k: BuildKit, lv: int) -> void:
	var x := -1330.0
	var c := on(x, shore(x, 2.6) - 52.0)
	var fl := 20 + lv * 9
	k.box(c + Vector3(-26, -2, -13), c + Vector3(26, 6.0, 13), Color(0.92, 0.88, 0.8))
	for t in 3:
		var w := 20.0 - t * 5.0
		var y0 := 6.0 + t * fl * 1.1
		var y1 := 6.0 + (t + 1) * fl * 1.1
		k.box(c + Vector3(-w, y0, -9 + t), c + Vector3(w, y1, 9 - t), WHITE, t == 0)
		var f := y0 + 0.8
		while f < y1 - 1.5:
			k.box(c + Vector3(-w - 0.05, f, 9.0 - t), c + Vector3(w + 0.05, f + 1.7, 9.06 - t), Color(0.35, 0.55, 0.7), false, "gloss")
			k.box(c + Vector3(-w - 0.05, f, -9.06 + t), c + Vector3(w + 0.05, f + 1.7, -9.0 + t), Color(0.35, 0.55, 0.7), false, "gloss")
			f += 3.2
		k.box(c + Vector3(-w - 0.6, y1, -9.6 + t), c + Vector3(w + 0.6, y1 + 0.8, 9.6 - t), Color(0.85, 0.68, 0.3), false)
	k.cyl(c + Vector3(0, 6.0 + fl * 3.3, 0), c + Vector3(0, 6.0 + fl * 3.3 + 12.0, 0), 0.5, Color(0.85, 0.68, 0.3), "metal", 10)
	k.text("Гранд-отель", c + Vector3(0, 7.6, 13.2), 2.2, Color(1.0, 0.85, 0.45), 0.0, 320.0, true)
	k.box(c + Vector3(-4, 0, 13.0), c + Vector3(4, 4.2, 13.1), Color(0.4, 0.6, 0.7), false, "gloss")
	k.lamp(c + Vector3(0, 5, 17), 20.0, 1.6, Color(1.0, 0.88, 0.62))
	spot("grand", c + Vector3(0, 0.1, 16.0), 4.5, "Гранд-отель: отдохнуть до утра", func() -> void:
		Game.skip_hours(maxf(fposmod(8.0 - Game.time_hours, 24.0), 1.0))
		Game.heal(200.0)
		world.hud.notify("Доброе утро! Весь берег у ваших ног."))
	folk(c + Vector3(0, 0, 17), [[Vector3(-3, 0.1, 0), 0.5, "talk", "guest"], [Vector3(-2, 0.1, 1), 3.6, "talk", "guest"], [Vector3(4, 0.1, 0), 3.1, "idle", "guard"]])

# ------------------------------------------------------------------ the bridge to the island with the lighthouse
const BX := -1120.0
const SPAN := 190.0
var wheel: FirmRides.Ride

func _foot() -> Vector3:
	return on(BX, shore(BX, 2.8) - 14.0)

func isle_mid() -> Vector3:
	var a := _foot()
	return Vector3(a.x, 2.8, a.z + SPAN + 30.0)

func _bridge(k: BuildKit, lv: int) -> void:
	var a := _foot()
	var c := isle_mid()
	var n := 38
	var last := a
	for i in n + 1:
		var t := float(i) / n
		var p := Vector3(a.x, lerpf(a.y, c.y, t) + 9.0 * sin(PI * t) + 0.06, a.z + SPAN * t)
		if i > 0:
			var v := p - last
			k.box_t(Transform3D(Basis.looking_at(v.normalized(), Vector3.UP), (last + p) * 0.5 - Vector3(0, 0.3, 0)), Vector3(10.0, 0.6, v.length() + 0.3), Color(0.25, 0.26, 0.29), true)
			for s: float in [-1.0, 1.0]:
				k.box_t(Transform3D(Basis.looking_at(v.normalized(), Vector3.UP), (last + p) * 0.5 + Vector3(s * 4.9, 0.5, 0)), Vector3(0.18, 1.0, v.length() + 0.3), WHITE, true)
			if i % 2 == 0:
				k.box_t(Transform3D(Basis.looking_at(v.normalized(), Vector3.UP), (last + p) * 0.5 + Vector3(0, 0.02, 0)), Vector3(0.18, 0.03, 2.6), WHITE)
		last = p
	# two pylons and their cables
	for q: float in [0.3, 0.7]:
		var z := a.z + SPAN * q
		var y := lerpf(a.y, c.y, q) + 9.0 * sin(PI * q)
		for s2: float in [-1.0, 1.0]:
			k.beam(Vector3(a.x + s2 * 7.4, -9.0, z), Vector3(a.x + s2 * 5.6, y + 34.0, z), 1.5, WHITE, "matte")
			k.col.add_box(Transform3D(Basis(), Vector3(a.x + s2 * 6.6, y + 4.0, z)), Vector3(1.8, 26.0, 1.8))
			for m in 6:
				for d: float in [-1.0, 1.0]:
					var zz := z + d * (8.0 + m * 5.4)
					var tt := clampf((zz - a.z) / SPAN, 0.0, 1.0)
					k.beam(Vector3(a.x + s2 * 5.7, y + 33.0 - m * 2.2, z), Vector3(a.x + s2 * 4.9, lerpf(a.y, c.y, tt) + 9.0 * sin(PI * tt) + 0.9, zz), 0.09, Color(0.85, 0.87, 0.9))
		k.box(Vector3(a.x - 6.6, y + 31.6, z - 0.6), Vector3(a.x + 6.6, y + 33.0, z + 0.6), WHITE, false)
		k.ball(Vector3(a.x, y + 35.0, z), Vector3(0.4, 0.4, 0.4), Color(1.0, 0.25, 0.2), "glow")
		k.lamp(Vector3(a.x, y + 8.0, z), 34.0, 1.4, Color(0.8, 0.9, 1.0))
	# the island
	k.cyl(Vector3(c.x, -14.0, c.z), c, 33.0, STONE, "matte", 40, true)
	k.cyl(c, c + Vector3(0, 0.05, 0), 31.0, Color(0.36, 0.55, 0.28), "matte", 40)
	k.flat(Rect2(c.x - 5.0, c.z - 32.6, 10.0, 34.0), c.y + 0.09, STONE.lightened(0.1), "matte", 0.04)
	for i2 in 36:
		var g := i2 * TAU / 36.0
		if absf(angle_difference(g, -PI * 0.5)) > 0.2:
			var g2 := g + TAU / 36.0
			var pa := c + Vector3(cos(g), 0, sin(g)) * 32.4
			k.beam(pa + Vector3(0, 1.0, 0), c + Vector3(cos(g2), 0, sin(g2)) * 32.4 + Vector3(0, 1.0, 0), 0.09, WHITE)
			k.beam(pa, pa + Vector3(0, 1.0, 0), 0.09, WHITE)
	# the lighthouse
	var h := c + Vector3(-14.0, 0, 8.0)
	for f in 6:
		k.cyl(h + Vector3(0, f * 6.0, 0), h + Vector3(0, f * 6.0 + 6.0, 0), 3.6 - f * 0.22, WHITE if f % 2 == 0 else Color(0.85, 0.2, 0.16), "matte", 20, f < 2)
	k.col.add_box(Transform3D(Basis(), h + Vector3(0, 24.0, 0)), Vector3(4.2, 24.0, 4.2))
	k.cyl(h + Vector3(0, 36.0, 0), h + Vector3(0, 36.4, 0), 5.2, DARK, "matte", 24, true)
	for i3 in 18:
		var e := i3 * TAU / 18.0
		k.beam(h + Vector3(cos(e) * 5.0, 36.4, sin(e) * 5.0), h + Vector3(cos(e) * 5.0, 37.5, sin(e) * 5.0), 0.07, WHITE)
		k.beam(h + Vector3(cos(e) * 5.0, 37.5, sin(e) * 5.0), h + Vector3(cos(e + TAU / 18.0) * 5.0, 37.5, sin(e + TAU / 18.0) * 5.0), 0.07, WHITE)
		k.col.add_box(Transform3D(Basis(Vector3.UP, -e), h + Vector3(cos(e) * 5.0, 37.0, sin(e) * 5.0)), Vector3(0.1, 1.2, 1.9))
	k.cyl(h + Vector3(0, 36.4, 0), h + Vector3(0, 40.0, 0), 1.6, Color(1.0, 0.95, 0.7), "glow", 14, true)
	k.cyl(h + Vector3(0, 40.0, 0), h + Vector3(0, 41.8, 0), 2.2, Color(0.85, 0.2, 0.16), "matte", 14)
	k.lamp(h + Vector3(0, 38.0, 3.0), 40.0, 2.0, Color(1.0, 0.95, 0.75))
	k.box(h + Vector3(-0.8, 0, 3.5), h + Vector3(0.8, 2.3, 3.66), DARK, false)
	spot("lamp_up", h + Vector3(0, 0.1, 5.0), 2.6, "Подняться на маяк", lift.bind(h + Vector3(0, 36.9, 3.4), PI))
	spot("lamp_down", h + Vector3(0, 36.4, 3.4), 2.4, "Спуститься с маяка", lift.bind(h + Vector3(0, 0.4, 5.4), PI))
	folk(c, [[Vector3(4, 0.1, -9), 0.3, "talk", "guest"], [Vector3(5, 0.1, -8), 3.4, "talk", "guest"], [Vector3(-3, 0.1, 17), 0.0, "phone", "guest"]])
	if lv < 2:
		k.box(c + Vector3(8, 0, -6), c + Vector3(20, 0.35, 6), STONE)

func alive(n: Node3D) -> void:
	wheel = null
	if Coast.lv("bridge") < 2:
		return
	var o := isle_mid() + Vector3(12.0, 0.05, -2.0)
	wheel = Late.of("ResortWorld").make_wheel(n, up["col"], o)
	spot("wheel", o + Vector3(0, 0.6, 4.6), 3.6, func() -> String: return wheel.prompt() if wheel != null else "", func() -> void:
		if wheel != null:
			wheel.board())

func work(d: float) -> void:
	if wheel != null:
		wheel.step(minf(d, 0.1))
		if wheel.rider != null:
			wheel.rider.update(d)

func gone() -> void:
	if wheel != null and wheel.rider != null:
		wheel.rider.stop()
	wheel = null
