class_name SkiWorld
extends Node3D
## The White Mountain near the player: village, lifts with moving chairs, signs and nets of the runs, skiers, the starts of
## the runs; carries the player up and lets him go down.

const NEAR := 1900.0
const V := Vector2(0, 610)            # the village square (from Ski.C)

var world: GameWorld
var gen: WorldGen
var site := {}
var ride: RefCounted = null           # SkiRun or SkiRun.Up
var _chairs: Array = []               # [node, lift, phase]
var _folk: Array = []                 # [node, run, metres, speed, side, phase]
var _t := 0.0
var _clock := 0.0

func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen

func _exit_tree() -> void:
	_drop()

func at(p: Vector2, up := 0.0) -> Vector3:
	var q := Ski.C + p
	return Vector3(q.x, gen.surface_at(q.x, q.y) + up, q.y)

func pier() -> Vector3:
	var q := IsleBuild.pier(gen, Ski.ID)
	var p: Vector2 = (q["p"] as Vector2) - (q["d"] as Vector2) * 18.0
	return Vector3(p.x, gen.height_at(p.x, p.y) + 0.4, p.y)

func _physics_process(delta: float) -> void:
	if ride != null:
		ride.step(delta)
		if ride.over():
			ride = null

func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	_clock += delta
	if not site.is_empty():
		_move(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var p := world.map_pos()
	var d := Vector2(p.x, p.z).distance_to(Ski.C)
	var sig := "%s %s %s %s" % [Ski.has(), Ski.st()["runs"] if Ski.has() else 0, Ski.st()["lifts"] if Ski.has() else 0, Ski.st()["houses"] if Ski.has() else 0]
	if d < NEAR:
		if site.is_empty() or String(site["sig"]) != sig:
			_drop()
			_build(sig)
		_people(p)
	elif d > NEAR + 300.0 and not site.is_empty():
		_drop()

func _drop() -> void:
	if site.is_empty():
		return
	for x in site["ped"]:
		if is_instance_valid(x) and world.peds != null:
			world.peds.recycle(x)
	if world.life != null:
		for id: String in site["points"]:
			world.life.remove_point(id)
	for c: StaticCollider in [site["col"]]:
		c.free_all()
		if world.builder != null:
			world.builder.colliders.erase(c)
	if is_instance_valid(site["node"]):
		(site["node"] as Node).queue_free()
	for q: Array in _chairs + _folk:
		if is_instance_valid(q[0]):
			(q[0] as Node).queue_free()
	_chairs.clear()
	_folk.clear()
	site = {}

const WOOD := Color(0.45, 0.3, 0.18)
const WHITE := Color(0.95, 0.96, 0.98)
const STEEL := Color(0.6, 0.62, 0.66)
const SIGN := {"green": Color(0.15, 0.65, 0.3), "blue": Color(0.15, 0.4, 0.9), "red": Color(0.85, 0.15, 0.12), "black": Color(0.08, 0.08, 0.1), "park": Color(0.95, 0.6, 0.1)}

func _build(sig: String) -> void:
	var col := world.builder.new_collider(self)
	var k := BuildKit.new(Transform3D(), col)
	var ids := []
	var pt := func(id: String, p: Vector3, r: float, txt: Variant, act: Callable) -> void:
		ids.append("ski_" + id)
		world.life.add_point("ski_" + id, p, r, txt, act)
	var own := Ski.has()
	var y := at(V).y
	var o := Vector3(Ski.C.x + V.x, y, Ski.C.y + V.y)
	k.flat(Rect2(o.x - 60, o.z - 26, 120, 52), y + 0.05, Color(0.84, 0.87, 0.92), "matte", 0.05)
	k.flat(Rect2(o.x - 3.5, o.z + 26, 7, 230), y + 0.04, Color(0.5, 0.52, 0.56), "matte", 0.04)
	# the board: buy, plan of the runs
	k.box(o + Vector3(-5, 0, 20), o + Vector3(5, 0.4, 21), WOOD)
	k.box(o + Vector3(-5, 1.0, 20.3), o + Vector3(5, 4.6, 20.6), Color(0.1, 0.25, 0.42))
	k.text(Ski.title(), o + Vector3(0, 4.05, 20.65), 0.6, Color.WHITE, 0.0, 90.0, true, 9.0)
	for i in Ski.RORDER.size():
		var r: String = Ski.RORDER[i]
		var open := own and Ski.run_open(r)
		k.glow(o + Vector3(-4.5, 3.2 - i * 0.48, 20.62), o + Vector3(-4.1, 3.5 - i * 0.48, 20.66), SIGN[r] if open else Color(0.3, 0.32, 0.36))
		k.text(Lang.t(String(Ski.RUNS[r][0])) + "  " + ("" if open else Lang.t("закрыта")), o + Vector3(0.4, 3.34 - i * 0.48, 20.65), 0.3, Color.WHITE if open else Color(0.6, 0.65, 0.7), 0.0, 50.0)
	pt.call("board", o + Vector3(0, 0, 23), 4.0, func() -> String: return "Курорт: трассы и подъёмники" if Ski.has() else "Купить горы: $%s" % Life.fmt(Ski.PRICE), func() -> void: world.hud.open_phone("firm", "ski"))
	pt.call("boat", pier(), 6.0, "Катер на другие острова", func() -> void: FirmTravel.menu("boat", Ski.ID))
	if own:
		_houses(k, o, pt)
	_town(k)
	_tunnel(k)
	for l: String in Ski.LORDER:
		if own and (Ski.st()["lifts"] as Array).has(l):
			_lift(k, l, pt)
	for r2: String in Ski.RORDER:
		if own and Ski.run_open(r2):
			_run(k, r2, pt)
	var n := k.finish()
	add_child(n)
	for lm: OmniLight3D in k.lamps:
		lm.visible = true
		lm.distance_fade_enabled = true
		lm.distance_fade_begin = 220.0
		lm.distance_fade_length = 60.0
	site = {"node": n, "col": col, "sig": sig, "points": ids, "ped": [], "on": false, "kit": k}
	_make_folk()

func _chalet(k: BuildKit, p: Vector3, w: float, d: float, h: float, c: Color) -> void:
	k.box(p + Vector3(-w, 0, -d), p + Vector3(w, h, d), c)
	k.box(p + Vector3(-w - 0.1, 0, -d - 0.1), p + Vector3(w + 0.1, 1.1, d + 0.1), Color(0.55, 0.54, 0.52))
	for i in 5:          # a steep roof with snow on it
		var f := i / 5.0
		k.box(p + Vector3(-w - 1.0, h + f * d * 0.75, -d * (1.0 - f) - 0.9), p + Vector3(w + 1.0, h + (f + 0.2) * d * 0.75, d * (1.0 - f) + 0.9), WHITE if i > 0 else Color(0.35, 0.22, 0.13), i == 0)
	var fl := int(h / 3.2)
	for s: float in [-1.0, 1.0]:
		for y in fl:
			for x in int(w * 2.0 / 4.0):
				var q := p + Vector3(-w + 1.4 + x * 4.0, 1.4 + y * 3.2, s * (d + 0.03))
				k.glow(q + Vector3(0, 0, -0.03), q + Vector3(1.5, 1.3, 0.03), Color(1.0, 0.85, 0.55) if (x + y) % 3 != 0 else Color(0.25, 0.32, 0.42))

## the mountain town along the road in the south-west: it was here before the resort
const TOWN_NAME := "Снежинка"

func _town(k: BuildKit) -> void:
	var road: PackedVector3Array = []
	for r: Dictionary in gen.isles.paths.get(Ski.ID, []):
		road = r["pts"]
	if road.size() < 3:
		return
	var ln := 0.0
	var next := 0.0
	var n := 0
	for i in road.size() - 1:
		var a := road[i]
		var b := road[i + 1]
		var mid_ := (a + b) * 0.5
		if mid_.x > -6060.0 or mid_.x < -6860.0 or mid_.z < -9480.0:
			continue
		var d := (b - a).normalized()
		var side := Vector3(-d.z, 0, d.x)
		var s := 0.0
		var seg := a.distance_to(b)
		while s < seg:
			if ln + s >= next:
				next += 34.0
				for sd: float in [-1.0, 1.0]:
					var q := a + d * s + side * sd * 25.0
					q.y = gen.surface_at(q.x, q.z)
					var up := absf(q.y - a.lerp(b, s / seg).y)
					if up < 7.0 and Vector2(q.x, q.z).distance_to(Ski.C + V) > 175.0 and not Ski.on_run(Vector2(q.x, q.z)):
						var hk := BuildKit.new(Transform3D(Basis(Vector3.UP, atan2(-side.x * sd, -side.z * sd)), q - Vector3(0, 0.6, 0)), k.col)
						hk.box(Vector3(-7, -3, -6), Vector3(7, 0.7, 6), Color(0.5, 0.49, 0.47))
						_chalet(hk, Vector3(0, 0.6, 0), 5.5 + (n % 3), 4.6, 3.6 + (n % 2) * 2.8, [WOOD.lightened(0.1), Color(0.62, 0.32, 0.22), Color(0.72, 0.66, 0.55), Color(0.35, 0.42, 0.5)][n % 4])
						var hn := hk.finish(900.0)
						hn.transform = hk.xf
						k.root.add_child(hn)
						n += 1
				var lp := a + d * s + side * 7.4
				lp.y = gen.surface_at(lp.x, lp.z)
				k.cyl(lp, lp + Vector3(0, 5.4, 0), 0.09, STEEL, "metal", 7)
				k.ball(lp + Vector3(0, 5.6, 0), Vector3(0.3, 0.3, 0.3), Color(1.0, 0.92, 0.7), "gloss")
				if n % 4 == 0:
					k.lamp(lp + Vector3(0, 5.2, 0), 17.0, 1.4, Color(1.0, 0.86, 0.62))
			s += 2.0
		ln += seg
	var g := at(Vector2(-560, 640))          # the board of the town
	k.box(g + Vector3(-3.2, 0, -0.12), g + Vector3(3.2, 3.0, 0.12), Color(0.1, 0.25, 0.42))
	k.text(TOWN_NAME, g + Vector3(0, 2.2, 0.16), 0.8, Color.WHITE, 0.0, 90.0, true, 6.0)
	k.text(TOWN_NAME, g + Vector3(0, 2.2, -0.16), 0.8, Color.WHITE, PI, 90.0, true, 6.0)

func _houses(k: BuildKit, o: Vector3, pt: Callable) -> void:
	var h := Ski.lv("hotel")
	if h > 0:
		var p := o + Vector3(-78, 0, 6)
		_chalet(k, p, 16.0, 11.0, 6.4 + h * 3.2, WOOD.lightened(0.15))
		k.text(Lang.t(String(Ski.HOUSES["hotel"][0])), p + Vector3(0, 5.0 + h * 3.2, 11.2), 1.3, Color(1.0, 0.95, 0.8), 0.0, 220.0, true)
		pt.call("hotel", p + Vector3(0, 0, 13), 4.0, "Отдохнуть в отеле до утра", func() -> void:
			var left := fposmod(8.0 - Game.time_hours, 24.0)
			Game.skip_hours(maxf(left, 1.0))
			Game.heal(200.0)
			world.hud.notify("Доброе утро! Снег свежий, лыжи ждут."))
	var f := Ski.lv("food")
	if f > 0:
		var p2 := o + Vector3(-34, 0, 30)
		_chalet(k, p2, 8.0 + f * 1.5, 7.0, 4.0, Color(0.5, 0.33, 0.2))
		k.text("Ресторан", p2 + Vector3(0, 3.5, 7.2), 1.0, Color(1.0, 0.9, 0.6), 0.0, 160.0, true)
		for i in 3 + f:
			k.cyl(p2 + Vector3(-8 + i * 3.4, 0, 11), p2 + Vector3(-8 + i * 3.4, 0.9, 11), 0.08, STEEL)
			k.cyl(p2 + Vector3(-8 + i * 3.4, 0.9, 11), p2 + Vector3(-8 + i * 3.4, 0.98, 11), 0.8, WOOD, "matte", 12)
		pt.call("food", p2 + Vector3(0, 0, 9.4), 3.6, "Горячий суп — $%d" % 18, func() -> void:
			if Game.spend(18, "Ресторан"):
				Game.heal(60.0)
				world.hud.notify("Согрелись! Здоровье восстановлено."))
	if Ski.lv("rent") > 0:
		var p3 := o + Vector3(36, 0, 32)
		_chalet(k, p3, 8.0, 6.0, 3.8, Color(0.42, 0.5, 0.58))
		k.text("Прокат", p3 + Vector3(0, 3.3, 6.2), 1.0, Color.WHITE, 0.0, 160.0, true)
		for i2 in 12:
			k.box(p3 + Vector3(-6.5 + i2 * 0.5, 0.1, 6.3), p3 + Vector3(-6.35 + i2 * 0.5, 1.9, 6.4), Color.from_hsv(i2 * 0.13, 0.8, 0.9), false)
	for g in Ski.lv("guns") * 3:          # guns beside the green and the red run
		var q := Ski.point(["green", "red", "blue"][g % 3], 120.0 + g * 60.0)
		var side := Vector2(-(q[1] as Vector2).y, (q[1] as Vector2).x) * 19.0
		var gp := (q[0] as Vector2) + side - Ski.C
		var w := at(gp)
		k.cyl(w, w + Vector3(0, 1.8, 0), 0.1, STEEL, "metal")
		k.cyl(w + Vector3(0, 2.1, 0), w + Vector3(-side.x * 0.06, 2.5, -side.y * 0.06), 0.5, Color(0.95, 0.75, 0.1), "gloss", 14)

func lift_end(l: String, up: bool) -> Vector3:
	var a: Vector2 = Ski.LIFTS[l][1]
	var b: Vector2 = Ski.LIFTS[l][2]
	return at((b + (b - a).normalized() * 9.0) if up else a + (a - b).normalized() * 6.0)

func _line(l: String, k: float, side: float) -> Vector3:
	var a: Vector2 = Ski.LIFTS[l][1]
	var b: Vector2 = Ski.LIFTS[l][2]
	var d := (b - a).normalized()
	var p := a.lerp(b, k) + Vector2(-d.y, d.x) * side
	# the rope hangs between the pylons
	var n := float(_pylons(l))
	var f := k * n
	var i := floorf(minf(f, n - 0.001))
	var ha := at(a.lerp(b, i / n)).y + _tall(l)
	var hb := at(a.lerp(b, (i + 1.0) / n)).y + _tall(l)
	var u := f - i
	var q := Ski.C + p
	return Vector3(q.x, lerpf(ha, hb, u) - 1.6 * 4.0 * u * (1.0 - u), q.y)

static func _pylons(l: String) -> int:
	return maxi(int((Ski.LIFTS[l][1] as Vector2).distance_to(Ski.LIFTS[l][2]) / 75.0), 3)

static func _tall(l: String) -> float:
	return {"chair": 9.0, "gondola": 13.0, "drag": 5.0}[l]

## where a chair of the player is after a part k of the way
func lift_at(l: String, k: float) -> Transform3D:
	k = clampf(k, 0.0, 1.0)
	var p := _line(l, k, 2.2)
	var q := _line(l, minf(k + 0.01, 1.0), 2.2) - _line(l, maxf(k - 0.01, 0.0), 2.2)
	var hang := {"chair": 3.4, "gondola": 3.6, "drag": 4.2}[l] as float
	return Transform3D(Basis(Vector3.UP, atan2(-q.x, -q.z)), p - Vector3(0, hang, 0))

func _lift(k: BuildKit, l: String, pt: Callable) -> void:
	var n := _pylons(l)
	var h := _tall(l)
	var a: Vector2 = Ski.LIFTS[l][1]
	var b: Vector2 = Ski.LIFTS[l][2]
	var d := (b - a).normalized()
	var r := Vector3(-d.y, 0, d.x)
	for i in n + 1:
		var p := at(a.lerp(b, i / float(n)))
		k.cyl(p - Vector3(0, 1, 0), p + Vector3(0, h, 0), 0.4 if l != "drag" else 0.2, STEEL, "metal", 10, true)
		k.beam(p + Vector3(0, h, 0) - r * 2.6, p + Vector3(0, h, 0) + r * 2.6, 0.35, STEEL, "metal")
	for s: float in [-2.2, 2.2]:
		for i2 in n * 4:
			k.beam(_line(l, i2 / (n * 4.0), s), _line(l, (i2 + 1) / (n * 4.0), s), 0.05, Color(0.15, 0.15, 0.17))
	for e: Array in [[a, -1.0], [b, 1.0]]:          # the houses at both ends
		var p2 := at((e[0] as Vector2) + d * float(e[1]) * 4.0)
		var ba := Basis(Vector3.UP, atan2(d.x, d.y))
		k.box_t(Transform3D(ba, p2 + Vector3(0, h * 0.5 + 1.0, 0)), Vector3(7.0, 0.5, 9.0), Color(0.75, 0.2, 0.18))
		for c: Vector2 in [Vector2(-3, -4), Vector2(3, -4), Vector2(3, 4), Vector2(-3, 4)]:
			var w := p2 + ba * Vector3(c.x, 0, c.y)
			k.beam(w - Vector3(0, 0.8, 0), w + Vector3(0, h * 0.5 + 1.0, 0), 0.25, STEEL, "metal")
	k.text(Lang.t(String(Ski.LIFTS[l][0])), at(a - d * 4.0, h * 0.5 + 2.1) - Vector3(d.x, 0, d.y) * 4.6, 0.8, Color.WHITE, atan2(-d.x, -d.y), 160.0, true)
	pt.call("up_" + l, lift_end(l, false), 5.5, func() -> String: return "%s — $%d" % [Lang.t("Подняться"), 0 if Ski.has() else 40] if false else "Подняться на гору", _up.bind(l))
	# chairs that go round
	var m := {"chair": 14, "gondola": 10, "drag": 10}[l] as int
	for c2 in m:
		var kc := BuildKit.new(Transform3D(), null)
		var clr: Color = {"chair": Color(0.15, 0.35, 0.7), "gondola": Color(0.85, 0.2, 0.18), "drag": Color(0.2, 0.2, 0.22)}[l]
		kc.beam(Vector3.ZERO, Vector3(0, -3.0, 0), 0.07, STEEL, "metal")
		if l == "gondola":
			kc.box(Vector3(-0.9, -5.0, -1.0), Vector3(0.9, -3.0, 1.0), clr, false, "gloss")
			kc.box(Vector3(-0.93, -4.2, -0.8), Vector3(0.93, -3.3, 0.8), Color(0.2, 0.3, 0.4), false, "gloss")
		elif l == "chair":
			kc.box(Vector3(-1.0, -3.9, -0.3), Vector3(1.0, -3.8, 0.3), clr, false)
			kc.box(Vector3(-1.0, -3.8, 0.25), Vector3(1.0, -3.1, 0.32), clr, false)
			if c2 % 3 == 0:
				_figure(kc, Vector3(-0.4, -4.2, 0), Color.from_hsv(c2 * 0.17, 0.8, 0.85), false)
		else:
			kc.beam(Vector3(0, -3.0, 0), Vector3(0, -3.6, 0.3), 0.05, clr)
		var nd := kc.finish(700.0)
		add_child(nd)
		_chairs.append([nd, l, c2 / float(m)])

static func _figure(k: BuildKit, p: Vector3, c: Color, skis := true) -> void:
	k.cyl(p + Vector3(0, 0.05, 0), p + Vector3(0, 0.75, 0), 0.16, Color(0.12, 0.13, 0.18), "matte", 7)
	k.cyl(p + Vector3(0, 0.75, 0), p + Vector3(0, 1.35, -0.12), 0.22, c, "matte", 8)
	k.ball(p + Vector3(0, 1.55, -0.16), Vector3(0.15, 0.17, 0.16), c.darkened(0.3), "gloss")
	for s: float in [-0.12, 0.12]:
		k.beam(p + Vector3(s * 2.2, 1.2, -0.1), p + Vector3(s * 3.0, 0.75, -0.4), 0.08, c)
		if skis:
			k.box(p + Vector3(s - 0.045, 0.0, -0.9), p + Vector3(s + 0.045, 0.04, 0.8), Color(0.95, 0.8, 0.2), false)

func _run(k: BuildKit, r: String, pt: Callable) -> void:
	var s := 26.0
	var ln := Ski.length(r)
	var w := float(Ski.RUNS[r][2])
	var i := 0
	var dye: Color = (SIGN[r] as Color).lerp(Color(0.75, 0.85, 1.0), 0.35)          # painted lines on the snow, or the run is white on white
	var last := []
	for j in int(ln / 8.0) + 1:
		var qj := Ski.point(r, minf(j * 8.0, ln - 6.0))
		var sj := Vector2(-(qj[1] as Vector2).y, (qj[1] as Vector2).x) * w
		var pair := [at((qj[0] as Vector2) - sj - Ski.C, 0.02), at((qj[0] as Vector2) + sj - Ski.C, 0.02)]
		if not last.is_empty():
			k.beam(last[0], pair[0], 0.3, dye, "matte")
			k.beam(last[1], pair[1], 0.3, dye, "matte")
		last = pair
	while s < ln - 10.0:          # poles in the colour of the run on both sides
		var q := Ski.point(r, s)
		var side := Vector2(-(q[1] as Vector2).y, (q[1] as Vector2).x) * w
		for sd: float in [-1.0, 1.0]:
			var p := at((q[0] as Vector2) + side * sd - Ski.C)
			k.cyl(p, p + Vector3(0, 1.7, 0), 0.06, SIGN[r], "matte", 6)
			k.ball(p + Vector3(0, 1.75, 0), Vector3(0.16, 0.16, 0.16), SIGN[r])
		if Ski.lv("light") > 0 and i % 3 == 0:
			var pl := at((q[0] as Vector2) + side * 1.15 - Ski.C)
			k.cyl(pl, pl + Vector3(0, 8, 0), 0.12, STEEL, "metal", 6)
			k.glow(pl + Vector3(-0.5, 7.8, -0.5), pl + Vector3(0.5, 8.1, 0.5), Color(1.0, 0.96, 0.85))
		s += 32.0
		i += 1
	var a := Ski.point(r, 0.0)
	var d: Vector2 = a[1]
	var p0 := at((a[0] as Vector2) - Ski.C)
	var b := Basis(Vector3.UP, atan2(d.x, d.y))
	for sd2: float in [-3.2, 3.2]:
		var g := p0 + b * Vector3(sd2, 0, 0)
		k.box_t(Transform3D(b, g + Vector3(0, 1.6, 0)), Vector3(0.3, 3.8, 0.3), SIGN[r], true)
	k.box_t(Transform3D(b, p0 + Vector3(0, 3.7, 0)), Vector3(7.0, 1.0, 0.25), SIGN[r])
	k.text(Lang.t(String(Ski.RUNS[r][0])), p0 + Vector3(0, 3.7, 0) - Vector3(d.x, 0, d.y) * 0.15, 0.62, Color.WHITE, atan2(-d.x, -d.y), 120.0, true, 6.5)
	var z := Ski.point(r, ln - 12.0)
	var pf := at((z[0] as Vector2) - Ski.C)
	var bf := Basis(Vector3.UP, atan2((z[1] as Vector2).x, (z[1] as Vector2).y))
	for sd3: float in [-6.0, 6.0]:
		k.box_t(Transform3D(bf, pf + bf * Vector3(sd3, 2.0, 0)), Vector3(0.35, 4.4, 0.35), Color(0.9, 0.9, 0.92))
	for c in 12:
		k.box_t(Transform3D(bf, pf + bf * Vector3(-5.5 + c, 4.2, 0)), Vector3(1.0, 0.9, 0.2), Color(0.08, 0.08, 0.1) if c % 2 == 0 else WHITE)
	if r == "park":
		for kc: Array in Ski.KICKERS:
			for u in 5:
				var q2 := Ski.point("park", float(kc[0]) + (u + 0.5) * Ski.KLONG / 5.0)
				var dd: Vector2 = q2[1]
				var c3: Vector2 = (q2[0] as Vector2) + Vector2(-dd.y, dd.x) * float(kc[1])
				var top := float(kc[2]) * pow((u + 0.9) / 5.0, 1.5)
				k.box_t(Transform3D(Basis(Vector3.UP, atan2(dd.x, dd.y)), at(c3 - Ski.C, top * 0.5 - 0.1)), Vector3(6.0, top + 0.15, Ski.KLONG / 5.0 + 0.05), Color(0.85, 0.9, 0.97))
	pt.call("run_" + r, p0 - Vector3(d.x, 0, d.y) * 3.0, 6.0, func() -> String:
		var best := float((Ski.st()["best"] as Dictionary).get(r, 0.0))
		return "Спуск: %s, %s%s" % [Lang.t(String(Ski.RUNS[r][0])), Lang.t(String(Ski.RUNS[r][1])), "" if best <= 0.0 else " (%.1f с)" % best], _down.bind(r))

# ------------------------------------------------------------------ up and down
func _free() -> bool:
	var pl := world.player
	return ride == null and pl.ride == null and pl.train_car == null and pl.vehicle == null and not pl.dead and not world.interactions.busy() and world.interactions.inside == null

func _up(l: String) -> void:
	if not _free():
		return
	var kc := BuildKit.new(Transform3D(), null)
	kc.beam(Vector3(0, 0.4, 0), Vector3(0, 3.4, 0), 0.07, STEEL, "metal")
	kc.box(Vector3(-1.0, -0.5, -0.3), Vector3(1.0, -0.4, 0.3), Color(0.95, 0.75, 0.15), false)
	kc.box(Vector3(-1.0, -0.4, 0.25), Vector3(1.0, 0.3, 0.32), Color(0.95, 0.75, 0.15), false)
	_figure(kc, Vector3(0, -0.8, -0.1), Color(0.8, 0.2, 0.2))
	var n := kc.finish()
	world.add_child(n)
	n.global_transform = lift_at(l, 0.0)
	var u := SkiRun.Up.new()
	u.begin(world, l, n)
	ride = u

func _down(r: String) -> void:
	if not _free():
		return
	if Game.wanted > 0 or world.missions.active != null:
		world.hud.notify("Сейчас нельзя: закончите дела.")
		return
	var s := SkiRun.new()
	s.begin(world, r)
	ride = s

# ------------------------------------------------------------------ life on the slopes
func _make_folk() -> void:
	var l := Ski.open_runs() if Ski.has() else []
	if l.is_empty():
		return
	var n := clampi(int(Ski.guests() / 60.0), 3, 14 if Settings.ped_count() > 25 else 7)
	for i in n:
		var k := BuildKit.new(Transform3D(), null)
		_figure(k, Vector3.ZERO, Color.from_hsv(i * 0.29, 0.75, 0.9))
		var nd := k.finish(420.0)
		add_child(nd)
		var r: String = l[i % l.size()]
		_folk.append([nd, r, randf() * Ski.length(r), randf_range(7.0, 12.0), randf_range(0.35, 0.75), randf() * TAU])

func _move(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or world.interactions.inside != null:
		return
	for c: Array in _chairs:
		var l: String = c[1]
		var k := fposmod(float(c[2]) + _clock / (float(Ski.LIFTS[l][5]) * 2.0), 1.0)
		var up := k < 0.5
		var u := k * 2.0 if up else 2.0 - k * 2.0
		var p := _line(l, u, 2.2 if up else -2.2)
		var n: Node3D = c[0]
		n.visible = p.distance_squared_to(cam.global_position) < 640000.0
		if n.visible:
			var q := _line(l, minf(u + 0.01, 1.0), 0.0) - _line(l, maxf(u - 0.01, 0.0), 0.0)
			n.global_transform = Transform3D(Basis(Vector3.UP, atan2(-q.x, -q.z) + (0.0 if up else PI)), p)
	var open := Game.time_hours > 8.0 and Game.time_hours < (22.0 if Ski.lv("light") > 0 else 17.5)
	for f: Array in _folk:
		var n2: Node3D = f[0]
		f[2] = float(f[2]) + float(f[3]) * delta
		var ln := Ski.length(f[1])
		if float(f[2]) > ln - 8.0:
			f[2] = 2.0
		var q2 := Ski.point(f[1], float(f[2]))
		var pos: Vector2 = q2[0]
		if not open or Vector2(cam.global_position.x, cam.global_position.z).distance_squared_to(pos) > 200000.0:
			n2.visible = false
			continue
		n2.visible = true
		var d: Vector2 = q2[1]
		var ph := float(f[2]) * 0.09 + float(f[5])
		var sw := sin(ph) * float(Ski.RUNS[f[1]][2]) * float(f[4])
		var p2 := pos + Vector2(-d.y, d.x) * sw - Ski.C
		var turn := cos(ph) * 0.7
		n2.global_transform = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y) - turn) * Basis(Vector3.BACK, -sin(ph) * 0.25), at(p2))

func _people(p: Vector3) -> void:
	var o := at(V)
	var d := p.distance_to(o)
	if d < 160.0 and not bool(site["on"]) and Ski.has():
		site["on"] = true
		for q: Array in [[Vector3(-20, 0.1, 4), 0.4], [Vector3(-14, 0.1, 6), 2.6], [Vector3(12, 0.1, -4), 1.2], [Vector3(24, 0.1, 9), -0.8], [Vector3(4, 0.1, 16), 3.0]].slice(0, 5 if Settings.ped_count() > 25 else 3):
			(site["ped"] as Array).append(world.empire.put_person(Transform3D(Basis(), o), {"pos": q[0], "yaw": q[1], "anim": "idle", "role": "guest", "key": "sk%s" % str(q[1])}))
	elif d > 200.0 and bool(site["on"]):
		site["on"] = false
		for x in site["ped"]:
			if is_instance_valid(x):
				world.peds.recycle(x)
		(site["ped"] as Array).clear()

# ------------------------------------------------------------------ the road tunnel on the north side of the mountain
const TUNNEL := Rect2(-5985, -10610, 270, 100)          # (no poles and trees here)
const TX := [-5722.0, -5974.0]

## a point of the mountain road at this x on its north side
func _road_at(road: PackedVector3Array, x: float) -> Vector3:
	for i in road.size() - 1:
		if road[i].z < -10400.0 and road[i].x >= x and road[i + 1].x <= x and road[i].x > road[i + 1].x:
			return road[i].lerp(road[i + 1], (road[i].x - x) / (road[i].x - road[i + 1].x))
	return Vector3.ZERO

func _tunnel(k: BuildKit) -> void:
	var road: PackedVector3Array = []
	for r: Dictionary in gen.isles.paths.get(Ski.ID, []):
		road = r["pts"]
	if road.size() < 3:
		return
	const W := 7.4
	const H := 6.4
	var snow := Color(0.9, 0.93, 0.97)
	var wall := Color(0.62, 0.62, 0.6)
	var n := 21
	var pts := []
	for i in n + 1:
		pts.append(_road_at(road, lerpf(TX[0], TX[1], float(i) / n)))
	var ribs := []
	for i2 in n + 1:
		var c: Vector3 = pts[i2]
		var d: Vector3 = ((pts[mini(i2 + 1, n)] as Vector3) - (pts[maxi(i2 - 1, 0)] as Vector3))
		d.y = 0.0
		d = d.normalized()
		var up_ := Vector3(d.z, 0, -d.x)          # uphill
		if up_.z < 0.0:
			up_ = -up_
		var rib := []
		for q: Array in [[38.0, -99.0], [22.0, 13.5], [8.4, 9.4], [-8.4, 8.6], [-15.0, 4.0], [-21.0, -99.0]]:
			var p := c + up_ * float(q[0])
			var g := gen.surface_at(p.x, p.z)
			p.y = g - 0.6 if float(q[1]) < -50.0 else maxf(c.y + float(q[1]), g - 0.6)
			rib.append(p)
		ribs.append([c, d, up_, rib])
	var b := k.mb("matte")
	for i3 in n:
		var a: Array = ribs[i3]
		var e: Array = ribs[i3 + 1]
		var ca: Vector3 = a[0]
		var ce: Vector3 = e[0]
		var v := ce - ca
		var bs := Basis.looking_at(v.normalized(), Vector3.UP)
		var m := (ca + ce) * 0.5
		var sd := bs.x
		for s2: float in [-1.0, 1.0]:
			k.box_t(Transform3D(bs, m + sd * s2 * (W + 0.4) + Vector3(0, H * 0.5 - 0.5, 0)), Vector3(0.8, H + 1.0, v.length() + 0.5), wall, true)
			k.box_t(Transform3D(bs, m + sd * s2 * (W - 0.03) + Vector3(0, 1.0, 0)), Vector3(0.05, 0.35, v.length() + 0.1), Color(0.95, 0.75, 0.2))
		k.box_t(Transform3D(bs, m + Vector3(0, H + 0.45, 0)), Vector3(W * 2.0 + 1.6, 0.9, v.length() + 0.5), wall.darkened(0.25), true)
		k.box_t(Transform3D(bs, m + Vector3(0, H - 0.06, 0)), Vector3(0.5, 0.1, v.length() * 0.6), Color(1.0, 0.92, 0.72), false, "glow")
		if i3 % 3 == 1:
			k.lamp(m + Vector3(0, H - 0.9, 0), 20.0, 1.5, Color(1.0, 0.88, 0.62))
		# the snow above: from the slope over the roof down to the outside
		for j in 5:
			var p0: Vector3 = a[3][j]
			var p1: Vector3 = a[3][j + 1]
			var p2: Vector3 = e[3][j + 1]
			var p3: Vector3 = e[3][j]
			var nr := (p1 - p0).cross(p3 - p0).normalized()
			b.col = snow if j != 4 else snow.darkened(0.06)
			if nr.y < 0.0:
				nr = -nr
				b.add_quad(p3, p2, p1, p0, nr)
			else:
				b.add_quad(p0, p1, p2, p3, nr)
			var mid4 := (p0 + p1 + p2 + p3) * 0.25
			var ax := ((p3 + p2) - (p0 + p1)).normalized()
			var zz := nr
			var bs2 := Basis(ax, zz, ax.cross(zz)).orthonormalized()
			k.col.add_box(Transform3D(bs2, mid4 - zz * 0.35), Vector3(((p3 + p2) - (p0 + p1)).length() * 0.5 + 0.3, 0.7, ((p1 + p2) - (p0 + p3)).length() * 0.5 + 0.3))
	# the two mouths
	for end in [0, n]:
		var r2: Array = ribs[end]
		var c2: Vector3 = r2[0]
		var out_: Vector3 = (r2[1] as Vector3) * (-1.0 if end == 0 else 1.0)
		var up2: Vector3 = r2[2]
		var face := Basis(out_.cross(Vector3.UP).normalized() * -1.0, Vector3.UP, out_)
		var stone := Color(0.72, 0.71, 0.68)
		k.box_t(Transform3D(face, c2 + out_ * 0.3 + Vector3(0, H + 2.0, 0)), Vector3(W * 2.0 + 4.0, 3.6, 1.4), stone, true)
		for s3: float in [-1.0, 1.0]:
			k.box_t(Transform3D(face, c2 + out_ * 0.3 + up2 * s3 * (W + 1.1) + Vector3(0, H * 0.5 - 0.5, 0)), Vector3(1.9, H + 1.6, 1.4), stone, true)
		k.text("Тоннель «Белый»", c2 + out_ * 1.05 + Vector3(0, H + 2.1, 0), 1.3, Color(0.12, 0.25, 0.4), atan2(out_.x, out_.z), 200.0, false, 15.0)
		# the snow bank is closed with stone beside the mouth
		var rib2: Array = r2[3]
		b.col = stone.darkened(0.1)
		for j2 in 5:
			var t0: Vector3 = rib2[j2]
			var t1: Vector3 = rib2[j2 + 1]
			var g0 := Vector3(t0.x, minf(c2.y, t0.y) - 3.0, t0.z)
			var g1 := Vector3(t1.x, minf(c2.y, t1.y) - 3.0, t1.z)
			if j2 == 2:          # the opening itself
				g0.y = c2.y + H
				g1.y = c2.y + H
			var o2 := out_ * 0.05
			if (t1 - t0).cross(g0 - t0).dot(out_) > 0.0:
				b.add_quad(t0 + o2, t1 + o2, g1 + o2, g0 + o2, out_)
			else:
				b.add_quad(g0 + o2, g1 + o2, t1 + o2, t0 + o2, out_)
			if j2 != 2:
				var mm := (t0 + t1) * 0.5
				var hh := maxf(mm.y - c2.y + 3.0, 0.5)
				k.col.add_box(Transform3D(face, Vector3(mm.x, mm.y - hh * 0.5 - 0.5, mm.z) - out_ * 0.4), Vector3(Vector2(t0.x, t0.z).distance_to(Vector2(t1.x, t1.z)), maxf(hh - 1.0, 0.4), 0.6))
