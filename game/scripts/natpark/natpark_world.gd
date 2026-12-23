class_name NatParkWorld
extends OpenSite
## The national park near the player: signs and lanterns along the trails, towers to climb, tents, the lodge, the house for
## visitors, a balloon, animals that graze and run away. The player walks the trails by their markers.

const WOOD := Color(0.42, 0.29, 0.18)
const LIGHT := Color(0.62, 0.46, 0.3)
const GREEN := Color(0.16, 0.38, 0.22)
const SIGN := {"whale": Color(0.2, 0.55, 0.85), "village": Color(0.9, 0.65, 0.2), "ridge": Color(0.85, 0.25, 0.2)}
const TOWERS := [Vector2(-11790, -9705), Vector2(-10932, -10386), Vector2(-10158, -10732)]
const GATE := Vector2(-10376, -9086)
const HOUSE := Vector2(-10406, -9088)
const FLIGHT := Vector2(-10384, -9128)
const CAMP := Vector2(-11640, -9884)
const LODGE := Vector2(-11610, -9752)

var walk := {}                   # {t, i, n, secs, mark}
var _beasts: Array = []          # {node, kind, home, p, goal, wait, run, leg}
var _clock := 0.0

func key() -> String:
	return "natpark"

func mid() -> Vector2:
	return Vector2(-10950, -9800)

func near() -> float:
	return 2000.0

func sig() -> String:
	return "%s %s %s" % [NatPark.title(), NatPark.st()["trails"], NatPark.st()["parts"]] if NatPark.has() else ""

func on(q: Vector2, h := 0.0) -> Vector3:
	return Vector3(q.x, gen.surface_at(q.x, q.y) + h, q.y)

func build(k: BuildKit) -> void:
	var c := on(GATE)
	# the gate of the park at the pier
	for sx: float in [-4.0, 4.0]:
		k.cyl(c + Vector3(sx, -0.5, 0), c + Vector3(sx, 5.0, 0), 0.32, WOOD, "matte", 10, true)
	k.box(c + Vector3(-5.2, 4.2, -0.25), c + Vector3(5.2, 5.4, 0.25), LIGHT, false)
	k.text(NatPark.title(), c + Vector3(0, 4.8, 0.3), 0.75, Color(1.0, 0.95, 0.8), 0.0, 110.0, true, 9.8)
	k.text(NatPark.title(), c + Vector3(0, 4.8, -0.3), 0.75, Color(1.0, 0.95, 0.8), PI, 110.0, true, 9.8)
	spot("board", c + Vector3(-6.4, 0, 1.4), 3.6, func() -> String: return "Управление парком" if NatPark.has() else "Купить национальный парк: $%s" % Life.fmt(NatPark.PRICE), func() -> void: world.hud.open_phone("firm", "natpark"))
	k.box(c + Vector3(-7.6, 0, 1.0), c + Vector3(-5.2, 2.4, 1.2), WOOD)
	k.box(c + Vector3(-7.4, 0.9, 1.2), c + Vector3(-5.4, 2.2, 1.26), GREEN, false)
	spot("boat", pier(NatPark.ID) + Vector3(-3, 0, -3), 4.5, "Катер в Сан-Мирадо", func() -> void: FirmTravel.menu("boat", NatPark.ID))
	if not NatPark.has():
		return
	for t: String in NatPark.TORDER:
		if NatPark.open(t):
			_trail(k, t)
	if NatPark.lv("centre") > 0:
		_centre(k, on(HOUSE), NatPark.lv("centre"))
	for i in NatPark.lv("tower"):
		_tower(k, i)
	if NatPark.lv("camp") > 0:
		_camp(k, NatPark.lv("camp"))
	if NatPark.lv("lodge") > 0:
		_lodge(k, NatPark.lv("lodge"))
	if NatPark.lv("shuttle") > 0:
		for s in NatPark.STATIONS.size():
			_station(k, s)
	if NatPark.lv("balloon") > 0:
		var b := on(FLIGHT)
		k.box(b + Vector3(-3, 0, -3), b + Vector3(3, 0.3, 3), LIGHT)
		spot("balloon", b + Vector3(0, 0.3, 4.2), 3.6, "Полететь на воздушном шаре", _fly)
		_balloon(k, b + Vector3(0, 0.3, 0))

func _trail(k: BuildKit, t: String) -> void:
	var ln := NatPark.length(t)
	var s := 12.0
	var n := 0
	while s < ln - 6.0:
		var q := NatPark.point(t, s)
		var q2 := NatPark.point(t, minf(s + 4.0, ln))
		var d := (q2 - q).normalized()
		var p := on(q + Vector2(-d.y, d.x) * 2.4)
		k.cyl(p - Vector3(0, 0.3, 0), p + Vector3(0, 1.3, 0), 0.07, WOOD, "matte", 6)
		k.box_t(Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), p + Vector3(0, 1.25, 0)), Vector3(0.12, 0.24, 0.5), SIGN[t])
		if n % 5 == 2:
			k.glow(p + Vector3(-0.08, 1.4, -0.08), p + Vector3(0.08, 1.56, 0.08), Color(1.0, 0.85, 0.5))
		s += 34.0
		n += 1
	var last := on(NatPark.point(t, 0.0))          # the path itself
	for i in int(ln / 7.0):
		var pn := on(NatPark.point(t, minf((i + 1) * 7.0, ln)))
		var v := pn - last
		if v.length() > 0.5:
			k.box_t(Transform3D(Basis.looking_at(v.normalized(), Vector3.UP), (last + pn) * 0.5 + Vector3(0, 0.01, 0)), Vector3(2.0, 0.12, v.length() + 0.5), Color(0.55, 0.45, 0.32))
		last = pn
	var a0 := NatPark.point(t, 3.0)
	var dd := (NatPark.point(t, 9.0) - a0).normalized()
	var a := on(a0 + Vector2(-dd.y, dd.x) * 3.4)          # the board stands beside the way, not in it
	var b := Basis(Vector3.UP, atan2(dd.y, -dd.x))
	k.box_t(Transform3D(b, a + Vector3(0, 1.0, 0)), Vector3(2.8, 3.0, 0.24), WOOD, true)
	k.box_t(Transform3D(b, a + b * Vector3(0, 1.65, 0.15)), Vector3(2.4, 1.3, 0.06), SIGN[t])
	k.text(Lang.t(String(NatPark.TRAILS[t][0])), a + b * Vector3(0, 1.85, 0.22), 0.34, Color.WHITE, b.get_euler().y, 40.0, true, 2.3)
	k.text("%.1f км" % (ln / 1000.0), a + b * Vector3(0, 1.35, 0.22), 0.28, Color(1.0, 0.95, 0.7), b.get_euler().y, 40.0, true)
	a = on(a0)
	spot("trail_" + t, a, 3.6, func() -> String: return "Пройти тропу: %s" % Lang.t(String(NatPark.TRAILS[t][0])) if walk.is_empty() else "", _set_off.bind(t))

func _hut(k: BuildKit, p: Vector3, w: float, d: float, h: float) -> void:
	k.box(p + Vector3(-w, -1.5, -d), p + Vector3(w, 0.3, d), Color(0.5, 0.48, 0.45))
	var y := 0.3
	while y < h:
		k.box(p + Vector3(-w, y, -d), p + Vector3(w, y + 0.3, d), WOOD if int(y / 0.32) % 2 == 0 else LIGHT, y < 1.0)
		y += 0.32
	for i in 5:
		var f := i / 5.0
		k.box(p + Vector3(-w - 0.7, h + f * d * 0.8, -d * (1.0 - f) - 0.6), p + Vector3(w + 0.7, h + (f + 0.2) * d * 0.8, d * (1.0 - f) + 0.6), GREEN, false)
	for s: float in [-1.0, 1.0]:
		k.glow(p + Vector3(s * w * 0.5 - 0.8, 1.2, d), p + Vector3(s * w * 0.5 + 0.8, 2.3, d + 0.05), Color(1.0, 0.85, 0.55))
	k.box(p + Vector3(-0.6, 0.3, d), p + Vector3(0.6, 2.5, d + 0.06), Color(0.3, 0.2, 0.12), false)

func _centre(k: BuildKit, p: Vector3, lv: int) -> void:
	_hut(k, p, 5.0 + lv * 2.0, 4.5, 3.4)
	k.text("Дом посетителей", p + Vector3(0, 3.0, 4.7), 0.55, Color(1.0, 0.95, 0.8), 0.0, 70.0, true, 8.0)
	spot("centre", p + Vector3(0, 0.3, 6.6), 3.2, func() -> String: return "Альбом парка: снято зверей %d из %d" % [(NatPark.st()["photos"] as Array).size(), NatPark.BORDER.size()], func() -> void: world.hud.open_phone("firm", "natpark"))
	folk(p + Vector3(0, 0, 7), [[Vector3(-3, 0.1, 0), 0.4, "talk", "guest"], [Vector3(-2, 0.1, 0.8), 3.4, "idle", "guest"], [Vector3(4, 0.1, 1.0), 1.0, "phone", "guest"]])

func _tower(k: BuildKit, i: int) -> void:
	var p := on(TOWERS[i])
	var h := 12.0
	for c: Vector2 in [Vector2(-1.8, -1.8), Vector2(1.8, -1.8), Vector2(1.8, 1.8), Vector2(-1.8, 1.8)]:
		k.beam(p + Vector3(c.x * 1.25, -0.8, c.y * 1.25), p + Vector3(c.x, h, c.y), 0.3, WOOD, "matte")
	for y in 4:
		var f := 1.0 + 0.2 * (1.0 - y / 4.0)
		k.beam(p + Vector3(-1.8 * f, y * 3.0 + 0.5, -1.8 * f), p + Vector3(1.8, y * 3.0 + 3.2, -1.8), 0.14, LIGHT, "matte")
		k.beam(p + Vector3(1.8 * f, y * 3.0 + 0.5, 1.8 * f), p + Vector3(-1.8, y * 3.0 + 3.2, 1.8), 0.14, LIGHT, "matte")
	k.box(p + Vector3(-2.6, h, -2.6), p + Vector3(2.6, h + 0.2, 2.6), LIGHT)
	for r: Array in [[Vector3(-2.6, h + 0.2, -2.6), Vector3(2.6, h + 1.25, -2.5)], [Vector3(-2.6, h + 0.2, 2.5), Vector3(2.6, h + 1.25, 2.6)], [Vector3(-2.6, h + 0.2, -2.6), Vector3(-2.5, h + 1.25, 2.6)], [Vector3(2.5, h + 0.2, -2.6), Vector3(2.6, h + 1.25, 2.6)]]:
		k.box(p + (r[0] as Vector3), p + (r[1] as Vector3), WOOD)
	for c2: Vector2 in [Vector2(-2.5, -2.5), Vector2(2.5, -2.5), Vector2(2.5, 2.5), Vector2(-2.5, 2.5)]:
		k.beam(p + Vector3(c2.x, h, c2.y), p + Vector3(c2.x, h + 3.2, c2.y), 0.14, WOOD, "matte")
	k.box(p + Vector3(-3.0, h + 3.2, -3.0), p + Vector3(3.0, h + 3.5, 3.0), GREEN, false)
	spot("up%d" % i, p + Vector3(0, 0, 3.4), 3.0, "Подняться на вышку", func() -> void: world.fade_teleport(p + Vector3(0, h + 0.5, 1.4), world.player.yaw))
	spot("top%d" % i, p + Vector3(0, h + 0.2, 0), 2.6, func() -> String: return "Спуститься  •  вид на %d км вокруг" % 6, func() -> void: world.fade_teleport(on(TOWERS[i] + Vector2(0, 4.4), 0.4), world.player.yaw))

func _camp(k: BuildKit, lv: int) -> void:
	var c := on(CAMP)
	for i in 3 + lv * 2:
		var a := i * TAU / (3.0 + lv * 2.0) + 0.4
		var p := on(Vector2(c.x + cos(a) * 9.0, c.z + sin(a) * 9.0))
		var col := Color.from_hsv(fmod(i * 0.19 + 0.05, 1.0), 0.7, 0.85)
		for s in 6:
			var f := s / 6.0
			k.box_t(Transform3D(Basis(Vector3.UP, -a), p + Vector3(0, f * 1.7 + 0.14, 0)), Vector3(2.6, 0.3, 2.4 * (1.0 - f)), col)
	for l in 6:
		var b := l * TAU / 6.0
		k.beam(c + Vector3(cos(b) * 0.7, 0.05, sin(b) * 0.7), c + Vector3(0, 0.7, 0), 0.16, WOOD, "matte")
	k.ball(c + Vector3(0, 0.55, 0), Vector3(0.35, 0.6, 0.35), Color(1.0, 0.55, 0.15), "glow")
	k.lamp(c + Vector3(0, 1.4, 0), 14.0, 1.6, Color(1.0, 0.62, 0.3))
	for s2 in 4:
		var e := s2 * TAU / 4.0 + 0.7
		k.box_t(Transform3D(Basis(Vector3.UP, -e), c + Vector3(cos(e) * 2.9, 0.22, sin(e) * 2.9)), Vector3(0.45, 0.44, 2.0), LIGHT, true)
	spot("camp", c + Vector3(1.6, 0, 1.6), 3.4, "Посидеть у костра до утра", func() -> void:
		Game.skip_hours(maxf(fposmod(7.0 - Game.time_hours, 24.0), 1.0))
		Game.heal(200.0)
		Progress.count("park_nights")
		world.hud.notify("Звёзды, тишина и чай из котелка. Утро!"))
	folk(c, [[Vector3(2.9, 0.4, 1.0), -PI * 0.6, "sit", "guest"], [Vector3(-2.4, 0.4, 1.9), PI * 0.6, "sit", "guest"], [Vector3(-4.4, 0.1, -3.0), 2.0, "idle", "guest"]])

func _lodge(k: BuildKit, lv: int) -> void:
	var c := LODGE
	for i in 2 + lv * 2:
		var p := on(c + Vector2((i % 3) * 15.0 - 8.0, (i / 3) * 14.0))
		_hut(k, p, 4.2, 3.4, 3.0)
	var d := on(c + Vector2(-8, 8.0))
	spot("lodge", d, 4.0, "Лесной отель: выспаться", func() -> void:
		Game.skip_hours(maxf(fposmod(8.0 - Game.time_hours, 24.0), 1.0))
		Game.heal(200.0)
		world.hud.notify("Доброе утро! За окном туман и птицы."))
	folk(d, [[Vector3(2, 0.1, 1), 0.4, "talk", "guest"], [Vector3(3, 0.1, 1.6), 3.5, "talk", "guest"], [Vector3(-3, 0.1, 2), 1.7, "idle", "guest"]])

func _station(k: BuildKit, i: int) -> void:
	var q: Vector2 = NatPark.STATIONS[i][1]
	var p := on(q + Vector2(-7.0, 5.0))
	for c: Vector2 in [Vector2(-1.8, -1.2), Vector2(1.8, -1.2), Vector2(1.8, 1.2), Vector2(-1.8, 1.2)]:
		k.cyl(p + Vector3(c.x, -0.4, c.y), p + Vector3(c.x, 2.6, c.y), 0.09, WOOD, "matte", 7)
	k.box(p + Vector3(-2.3, 2.6, -1.7), p + Vector3(2.3, 2.85, 1.7), GREEN, false)
	k.box(p + Vector3(-1.5, 0, -1.0), p + Vector3(1.5, 0.45, -0.5), LIGHT)
	k.text(Lang.t(String(NatPark.STATIONS[i][0])), p + Vector3(0, 3.15, 0), 0.5, Color(1.0, 0.95, 0.8), 0.0, 60.0, true)
	# the little electric car
	var e := p + Vector3(4.6, 0.0, 0)
	e.y = gen.surface_at(e.x, e.z)
	k.box(e + Vector3(-0.8, 0.35, -1.7), e + Vector3(0.8, 0.75, 1.7), Color(0.95, 0.95, 0.92), true, "gloss")
	k.box(e + Vector3(-0.85, 1.95, -1.5), e + Vector3(0.85, 2.05, 1.6), GREEN, false)
	for w: Vector2 in [Vector2(-0.8, -1.1), Vector2(0.8, -1.1), Vector2(-0.8, 1.1), Vector2(0.8, 1.1)]:
		k.cyl(e + Vector3(w.x - 0.1, 0.3, w.y), e + Vector3(w.x + 0.1, 0.3, w.y), 0.3, Color(0.1, 0.1, 0.1), "matte", 12)
		k.beam(e + Vector3(w.x * 0.95, 0.75, w.y * 1.2), e + Vector3(w.x * 0.95, 1.95, w.y * 1.2), 0.06, Color(0.3, 0.3, 0.32))
	spot("car%d" % i, p + Vector3(0, 0, 1.6), 3.4, "Электрокар: %s" % Lang.t(String(NatPark.STATIONS[i][0])), _ride_menu.bind(i))

func _ride_menu(i: int) -> void:
	var items := []
	for s in NatPark.STATIONS.size():
		if s == i:
			continue
		var q: Vector2 = NatPark.STATIONS[s][1]
		items.append({"text": String(NatPark.STATIONS[s][0]), "act": func() -> void:
			world.hud.close_menu()
			if not walk.is_empty():
				_give_up()
			Game.skip_hours(0.2)
			world.fade_teleport(on(q + Vector2(-7.0, 7.4), 0.4), 0.0)})
	world.hud.open_menu("Куда едем?", items)

func _balloon(k: BuildKit, p: Vector3) -> void:
	k.box(p + Vector3(-1.1, 0, -1.1), p + Vector3(1.1, 0.12, 1.1), LIGHT, false)
	for q: Array in [[Vector3(-1.1, 0.1, -1.1), Vector3(1.1, 1.15, -1.0)], [Vector3(-1.1, 0.1, 1.0), Vector3(1.1, 1.15, 1.1)], [Vector3(-1.1, 0.1, -1.1), Vector3(-1.0, 1.15, 1.1)], [Vector3(1.0, 0.1, -1.1), Vector3(1.1, 1.15, 1.1)]]:
		k.box(p + (q[0] as Vector3), p + (q[1] as Vector3), LIGHT, false)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		k.beam(p + Vector3(c.x, 1.1, c.y), p + Vector3(c.x * 1.7, 5.2, c.y * 1.7), 0.05, WOOD, "matte")
	k.ball(p + Vector3(0, 9.6, 0), Vector3(5.2, 5.4, 5.2), Color(0.9, 0.3, 0.2), "matte")
	k.cyl(p + Vector3(0, 9.0, 0), p + Vector3(0, 10.4, 0), 5.27, Color(1.0, 0.85, 0.35), "matte", 28)
	k.cyl(p + Vector3(0, 4.7, 0), p + Vector3(0, 5.6, 0), 1.9, Color(0.95, 0.75, 0.2), "matte", 20)

func _fly() -> void:
	if not can_go():
		return
	var k := BuildKit.new(Transform3D(), null)
	_balloon(k, Vector3.ZERO)
	var b := k.finish()
	var pts := [on(FLIGHT, 0.5)]
	for q: Array in [[Vector2(-10600, -9330), 95.0], [Vector2(-11200, -9420), 110.0], [Vector2(-11700, -9800), 100.0], [Vector2(-11300, -10150), 90.0], [Vector2(-10950, -10300), 80.0], [Vector2(-10450, -10300), 90.0], [Vector2(-10250, -9700), 100.0], [Vector2(-10340, -9260), 60.0]]:
		pts.append(on(q[0], float(q[1])))
	pts.append(on(FLIGHT, 0.5))
	var t := Tour.new()
	t.name_ = Lang.t("Воздушный шар")
	t.eye = Vector3(0, 1.75, 0)
	t.far = 14.0
	t.cam = 0
	t.says = [[0.05, "V — посмотреть на шар со стороны, мышь — оглядеться."], [0.22, "Внизу старый аэродром. Полосу построили сто лет назад."], [0.42, "Забытая деревня: жители уплыли, а яблони остались."], [0.62, "Радарная станция. Говорят, по ночам она всё ещё слушает небо."]]
	t.done = func() -> void:
		Progress.count("park_flights")
		Progress.add_xp(30, "fun")
	t.begin(world, b, pts, 100.0, on(FLIGHT + Vector2(0, 5), 0.4))
	ride = t

# ------------------------------------------------------------------ on foot along a trail
func _set_off(t: String) -> void:
	if not walk.is_empty() or world.player.vehicle != null:
		return
	var n := maxi(int(NatPark.length(t) / 90.0), 4)
	walk = {"t": t, "i": 0, "n": n, "secs": 0.0, "mark": null}
	world.hud.notify("Идите по столбикам своего цвета. Отметки светятся.", 5.0)
	_next_mark()

func _mark_at(i: int) -> Vector2:
	return NatPark.point(walk["t"], NatPark.length(walk["t"]) * (i + 1.0) / float(walk["n"]) - 2.0)

func _next_mark() -> void:
	if walk["mark"] != null and is_instance_valid(walk["mark"]):
		(walk["mark"] as Node).queue_free()
	var p := on(_mark_at(int(walk["i"])))
	var k := BuildKit.new(Transform3D(), null)
	var c: Color = SIGN[walk["t"]]
	k.glow(Vector3(-0.1, 0, -0.1), Vector3(0.1, 9.0, 0.1), Color(c.r, c.g, c.b).lightened(0.3))
	k.ball(Vector3(0, 1.4, 0), Vector3(0.6, 0.6, 0.6), c, "glow")
	var n := k.finish()
	world.add_child(n)
	n.global_position = p
	walk["mark"] = n

func _give_up() -> void:
	if not walk.is_empty() and walk["mark"] != null and is_instance_valid(walk["mark"]):
		(walk["mark"] as Node).queue_free()
	walk = {}

func _step_walk(d: float) -> void:
	var pl := world.player
	if pl.dead or pl.vehicle != null or world.interactions.inside != null:
		_give_up()
		world.hud.notify("Прогулка прервана.")
		return
	walk["secs"] = float(walk["secs"]) + d
	var m := _mark_at(int(walk["i"]))
	var q := Vector2(pl.global_position.x, pl.global_position.z)
	if q.distance_to(m) < 7.0:
		walk["i"] = int(walk["i"]) + 1
		Audio.play("checkpoint", -10.0)
		if int(walk["i"]) >= int(walk["n"]):
			var t: String = walk["t"]
			var r := NatPark.walked(t, walk["secs"])
			var s := int(float(walk["secs"]))
			_give_up()
			Audio.play("mission_pass", -6.0)
			world.hud.notify("Тропа «%s» пройдена за %d:%02d%s" % [Lang.t(String(NatPark.TRAILS[t][0])), s / 60, s % 60, " • " + Lang.t("личный рекорд!") if bool(r["rec"]) else ""], 6.0, UIStyle.MONEY)
			return
		world.hud.notify("Отметка %d из %d" % [int(walk["i"]), int(walk["n"])], 1.6)
		_next_mark()
	elif q.distance_to(m) > 420.0:
		_give_up()
		world.hud.notify("Вы ушли далеко от тропы.")

# ------------------------------------------------------------------ animals
static func beast(kind: String) -> Node3D:
	var root := Node3D.new()
	var k := BuildKit.new(Transform3D(), null)
	if kind == "turtle":
		k.ball(Vector3(0, 0.28, 0), Vector3(0.5, 0.3, 0.62), Color(0.3, 0.42, 0.22))
		k.ball(Vector3(0, 0.22, -0.72), Vector3(0.15, 0.13, 0.2), Color(0.45, 0.5, 0.3))
		for s: Vector2 in [Vector2(-0.5, -0.4), Vector2(0.5, -0.4), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
			k.ball(Vector3(s.x, 0.1, s.y), Vector3(0.26, 0.06, 0.16), Color(0.45, 0.5, 0.3))
		root.add_child(k.finish())
		return root
	var q: Array = {"deer": [Color(0.55, 0.36, 0.2), 1.0, 0.26, 0.62, 0.9], "fox": [Color(0.85, 0.42, 0.14), 0.42, 0.13, 0.36, 0.34], "bear": [Color(0.25, 0.17, 0.12), 1.15, 0.5, 0.85, 0.7], "goat": [Color(0.86, 0.84, 0.78), 0.72, 0.24, 0.46, 0.55]}[kind]
	var c: Color = q[0]
	var h := float(q[1])
	var r := float(q[2])
	var l := float(q[3])
	var leg := float(q[4])
	k.ball(Vector3(0, h, 0), Vector3(r, r * 1.05, l), c)
	k.ball(Vector3(0, h, -l * 0.6), Vector3(r * 0.9, r * 1.1, r * 1.1), c)
	k.beam(Vector3(0, h + r * 0.4, -l * 0.8), Vector3(0, h + r * 0.4 + leg * 0.6, -l * 1.15), r * 0.8, c, "matte")
	k.ball(Vector3(0, h + r * 0.5 + leg * 0.65, -l * 1.35), Vector3(r * 0.42, r * 0.42, r * 0.85), c.lightened(0.06))
	k.ball(Vector3(0, h + r * 0.2, l * 0.98), Vector3(r * 0.2, r * 0.24, r * 0.2) if kind != "fox" else Vector3(0.09, 0.09, 0.3), c.lightened(0.35))
	for s2: float in [-1.0, 1.0]:
		k.ball(Vector3(s2 * r * 0.34, h + r * 0.85 + leg * 0.7, -l * 1.2), Vector3(r * 0.13, r * 0.28, r * 0.08), c.darkened(0.2))
		if kind == "deer":
			k.beam(Vector3(s2 * 0.08, h + 0.95, -l * 1.2), Vector3(s2 * 0.4, h + 1.5, -l * 1.1), 0.04, Color(0.75, 0.65, 0.5), "matte")
			k.beam(Vector3(s2 * 0.26, h + 1.25, -l * 1.15), Vector3(s2 * 0.2, h + 1.6, -l * 1.4), 0.03, Color(0.75, 0.65, 0.5), "matte")
		elif kind == "goat":
			k.beam(Vector3(s2 * 0.07, h + 0.62, -l * 1.2), Vector3(s2 * 0.16, h + 0.95, -l * 0.8), 0.05, Color(0.4, 0.35, 0.3), "matte")
	root.add_child(k.finish(260.0))
	for s3: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var lk := BuildKit.new(Transform3D(), null)
		lk.cyl(Vector3(0, -h + 0.02, 0), Vector3(0, 0.05, 0), maxf(r * 0.2, 0.05), c.darkened(0.25), "matte", 6)
		var ln := lk.finish(180.0)
		root.add_child(ln)
		ln.position = Vector3(s3.x * r * 0.6, h, s3.y * l * 0.62)
	return root

func alive(n: Node3D) -> void:
	_beasts.clear()
	for b: String in NatPark.BORDER:
		var q: Array = NatPark.BEASTS[b]
		for i in int(q[2]):
			var node := beast(b)
			n.add_child(node)
			var home: Vector2 = (q[1] as Vector2) + Vector2(cos(i * 2.4), sin(i * 2.4)) * (6.0 + i * 4.0)
			_beasts.append({"node": node, "kind": b, "home": home, "p": home, "goal": home, "wait": randf() * 6.0, "run": 0.0, "yaw": randf() * TAU, "ph": randf() * 5.0})
			node.global_position = on(home)

func gone() -> void:
	_beasts.clear()

func _near_beast() -> Dictionary:
	var p := world.player.global_position
	var best := {}
	var bd := 17.0
	for b: Dictionary in _beasts:
		var d := (b["node"] as Node3D).global_position.distance_to(p)
		if d < bd:
			bd = d
			best = b
	return best

func work(d: float) -> void:
	_clock += d
	if not walk.is_empty():
		_step_walk(d)
	var me := Vector2(world.player.global_position.x, world.player.global_position.z)
	for b: Dictionary in _beasts:
		var n: Node3D = b["node"]
		var p: Vector2 = b["p"]
		var dist := p.distance_to(me)
		n.visible = dist < 280.0
		if not n.visible:
			continue
		var shy := float(NatPark.BEASTS[b["kind"]][3])
		if dist < shy and float(b["run"]) <= 0.0 and not world.player.crouching:
			b["run"] = 4.5
			b["goal"] = p + (p - me).normalized() * 45.0
		b["run"] = maxf(float(b["run"]) - d, 0.0)
		var sp := 7.5 if float(b["run"]) > 0.0 else (0.9 if b["kind"] != "turtle" else 0.12)
		var to: Vector2 = (b["goal"] as Vector2) - p
		if to.length() > 0.6 and (float(b["wait"]) <= 0.0 or float(b["run"]) > 0.0):
			var st := to.normalized() * minf(sp * d, to.length())
			var np := p + st
			if gen.surface_at(np.x, np.y) < 0.7:          # not into the sea
				b["goal"] = b["home"]
				b["run"] = 0.0
			else:
				b["p"] = np
				b["yaw"] = lerp_angle(float(b["yaw"]), atan2(-to.x, -to.y), 1.0 - exp(-5.0 * d))
			b["ph"] = float(b["ph"]) + sp * d * 2.6
		else:
			b["wait"] = float(b["wait"]) - d
			if float(b["wait"]) < -0.5:
				b["wait"] = randf_range(3.0, 11.0)
				b["goal"] = (b["home"] as Vector2) + Vector2(randf_range(-22.0, 22.0), randf_range(-22.0, 22.0))
		n.global_transform = Transform3D(Basis(Vector3.UP, float(b["yaw"])), on(b["p"]))
		for i in range(1, n.get_child_count()):          # the legs swing
			(n.get_child(i) as Node3D).rotation.x = sin(float(b["ph"]) + (0.0 if i in [1, 4] else PI)) * (0.55 if to.length() > 0.6 and (float(b["wait"]) <= 0.0 or float(b["run"]) > 0.0) else 0.0)
	_photo_point()

var _snap := false

## a point that follows the nearest animal: take its picture
func _photo_point() -> void:
	var b := _near_beast()
	if b.is_empty() or world.interactions.inside != null or world.player.ride != null:
		if _snap:
			world.life.remove_point("natpark_photo")
			(up["points"] as Array).erase("natpark_photo")
			_snap = false
		return
	var kind := String(b["kind"])
	var new_ := not kind in (NatPark.st()["photos"] as Array)
	if _snap:
		world.life.remove_point("natpark_photo")
		(up["points"] as Array).erase("natpark_photo")
	_snap = true
	spot("photo", world.player.global_position, 3.0, "Сфотографировать: %s%s" % [Lang.t(String(NatPark.BEASTS[kind][0])), "" if new_ else " ✓"], func() -> void:
		Audio.play("ui_click", -2.0)
		if NatPark.photo(kind):
			world.hud.notify("Новое фото в альбоме парка: %s! О парке заговорят." % Lang.t(String(NatPark.BEASTS[kind][0])), 5.0, UIStyle.MONEY)
		else:
			world.hud.notify("Красивый кадр!"))
