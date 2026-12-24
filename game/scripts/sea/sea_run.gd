class_name SeaRun
extends Node3D
## Round the buoys off the marina: a regatta (the player at the wheel of the club's boat against four others) or an
## excursion (the captain steers, one sits and looks). The course is one closed curve; everybody's place on it is a
## distance along it.

const COL := Color(0.6, 0.9, 1.0)
# (west of the piers of the railway over the sea, east of the berths)
const COURSE := [Vector2(196, 0), Vector2(182, -240), Vector2(222, -470), Vector2(306, -545), Vector2(346, -400), Vector2(326, -110), Vector2(344, 190), Vector2(346, 430), Vector2(292, 535), Vector2(212, 440), Vector2(182, 210)]
const WIDE := 46.0
const FEE := 500
const PRIZE := [6000, 2500, 1200]
const RIVALS := [["Марина Вега", "c0392b", 1.0], ["Капитан Ривас", "1d4ed8", 0.955], ["Лола Бриз", "f59e0b", 0.91], ["Старый Нед", "15803d", 0.85]]
const PACE := 17.8
const LINES := [[0.03, "Слева марина и пляж Сан-Мирадо. Держитесь за поручни!"], [0.17, "Впереди мост скоростной железной дороги: шестнадцать метров над водой."], [0.34, "Здесь глубина уже сорок метров. Дельфины приходят утром."],
	[0.52, "Видите буи? Вокруг них проходит регата яхт-клуба."], [0.68, "Дальше только океан и острова: Аврора, Сапфир, Пальма и Фуэго."], [0.86, "Возвращаемся к причалу. Надеюсь, вам понравилось!"]]

var world: GameWorld
var pl: Player
var mode := ""
var curve := Curve3D.new()
var ln := 0.0
var boats: Array = []            # {n, s, v, side, k, name, end}
var mine: Vehicle = null
var node: Node3D
var s := 0.0                     # the player's way so far
var last := 0.0
var t := -4.0
var place := 0
var cam := 0
var firm := ""
var _said := 0
var _count := 4
var _hud := 0.0
var _off := 0.0
var _over := false
var _snd: AudioStreamPlayer3D

static func marina() -> Vector3:
	for q: Dictionary in GameWorld.gen_ref.specials:
		if String(q["type"]) == "marina":
			return Vector3(float(q["x"]), 0, float(q["z"]))
	return Vector3.ZERO

static func pier_end() -> Vector3:
	return marina() + Vector3(114, 1.55, 0)

static func track() -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 4.0
	var o := marina()
	var n := COURSE.size()
	for i in n + 1:
		var p: Vector2 = COURSE[i % n]
		var a: Vector2 = COURSE[(i + n - 1) % n]
		var b: Vector2 = COURSE[(i + 1) % n]
		var h := (b - a) * 0.17
		c.add_point(o + Vector3(p.x, 0, p.y), Vector3(-h.x, 0, -h.y), Vector3(h.x, 0, h.y))
	return c

static func can() -> bool:
	var w := GameWorld.instance
	return not w.interactions.busy() and w.player.ride == null and w.player.vehicle == null and w.missions.active == null and Game.wanted == 0 and not w.activities._race_running

static func begin(what: String, id: String) -> SeaRun:
	var w := GameWorld.instance
	if not can():
		w.hud.notify("Сейчас нельзя.")
		return null
	if Game.weather == "storm":
		w.hud.notify("Шторм: в море никого не выпускают.")
		return null
	var r := SeaRun.new()
	r.world = w
	r.pl = w.player
	r.mode = what
	r.firm = id
	w.add_child(r)
	r._setup()
	return r

func own() -> bool:
	return Land.owned(firm)

func _setup() -> void:
	curve = track()
	ln = curve.get_baked_length()
	_buoys()
	world.activities._race_running = true
	if mode == "race":
		for i in RIVALS.size():
			var n := _boat(RIVALS[i][1])
			add_child(n)
			boats.append({"n": n, "s": -8.0 * (i / 2) + 6.0, "v": 0.0, "side": -12.0 + 8.0 * i, "k": RIVALS[i][2], "name": RIVALS[i][0], "end": -1.0})
		var x := at(0.0, 0.0)
		mine = world.spawner.spawn("mako", x.origin + Vector3(0, 0.6, 0), x.basis.get_euler().y, Vehicle.Mode.PARKED)
		mine.set_meta("mission", "regatta")
		pl.enter_vehicle(mine)
		mine.freeze = true
		world.hud.big_message("РЕГАТА", COL, 2.0)
		world.hud.notify("Один круг вокруг буёв. Держитесь между красными и зелёными буями.", 4.0, COL)
		_hud = 4.0
	else:
		t = 0.0
		node = Node3D.new()
		add_child(node)
		var k := BuildKit.new(Transform3D.IDENTITY, null)
		Late.of("FirmYard").yacht(k, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), 1.25, Color(0.96, 0.96, 0.95), false)
		k.mb("matte").col = Color(0.2, 0.4, 0.5)
		for q: Vector3 in [Vector3(-0.9, 1.25, 3.6), Vector3(0.9, 1.25, 3.6), Vector3(-0.9, 1.25, 5.0), Vector3(0.9, 1.25, 5.0)]:
			k.box(q + Vector3(-0.35, 0, -0.35), q + Vector3(0.35, 0.42, 0.35), Color(0.9, 0.88, 0.8), false)
			if q.x > 0.0 or q.z < 4.0:
				Late.of("FirmYard").dummy(k.mb("matte"), q + Vector3(0, 0.42, 0), Color.from_hsv(q.z * 0.17 + q.x * 0.1 + 0.4, 0.55, 0.85))
		node.add_child(k.finish())
		_pose(node, 0.0, 0.0, 8.0)
		pl.board_train(node, Vector3(-0.9, 1.6, 5.0))
		pl.ride = self
		pl.yaw = 0.0
		pl.pitch = 0.0
		pl.weapon_node.visible = false
		world.hud.notify("Экскурсия: мышь — смотреть, [%s] — вид" % Settings.binding_text("camera_toggle"), 5.0, COL)
	_snd = Audio.make_emitter(node if node != null else self, "engine_boat", -18.0, 160.0)

static func _boat(c: String) -> Node3D:
	var n := Node3D.new()
	LifeInteriors.show_car(n, {"model": "mako", "color": c, "color2": "f4f4f4"}, Vector3.ZERO, 0.0)
	return n

func _buoys() -> void:
	var m := MeshBuilder.new()
	m.col = Color.WHITE
	m.add_cylinder(Vector3(0, -0.4, 0), Vector3(0, 0.7, 0), 0.9, 0.8, 10)
	m.add_cylinder(Vector3(0, 0.7, 0), Vector3(0, 3.0, 0), 0.6, 0.12, 8)
	m.add_sphere(Vector3(0, 3.2, 0), Vector3(0.32, 0.32, 0.32), 8, 5)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m.commit(null, BuildKit.mat("matte"))
	var n := int(ln / 75.0)
	mm.instance_count = n * 2
	for i in n:
		for k in 2:
			mm.set_instance_transform(i * 2 + k, Transform3D(Basis(), at(ln * i / n, (-1.0 if k == 0 else 1.0) * (WIDE - 16.0)).origin))
			mm.set_instance_color(i * 2 + k, Color(0.95, 0.12, 0.08) if k == 0 else Color(0.08, 0.75, 0.25))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)

## a place on the course: `d` metres along it, `side` metres to the right
func at(d: float, side: float) -> Transform3D:
	var p := curve.sample_baked(fposmod(d, ln))
	var f := curve.sample_baked(fposmod(d + 6.0, ln)) - p
	f.y = 0.0
	var b := Basis.looking_at(f.normalized())
	return Transform3D(b, p + b.x * side)

func _pose(n: Node3D, d: float, side: float, v: float) -> void:
	var x := at(d, side)
	x.origin.y = VPhys.water_height(x.origin.x, x.origin.z) * 0.8 + 0.12
	x.basis = x.basis * Basis(Vector3.RIGHT, clampf(v * 0.003, 0.0, 0.07) + sin(d * 0.11 + side) * 0.02) * Basis(Vector3.BACK, sin(d * 0.07) * 0.03)
	n.global_transform = x

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if _over:
		return
	if mode == "tour":
		_tour(delta)
	else:
		_race(delta)

func _tour(delta: float) -> void:
	if pl.ride != self or pl.dead:
		_end(false)
		return
	t += delta
	var v := 13.0 * clampf(minf(t / 5.0, (ln - s) / 40.0 + 0.15), 0.0, 1.0)
	s += v * delta
	_pose(node, s, 0.0, v)
	pl.global_position = node.global_transform * Vector3(-0.9, 1.6, 5.0)
	_snd.pitch_scale = 0.6 + v * 0.03
	if _said < LINES.size() and s / ln > float(LINES[_said][0]):
		world.hud.subtitle("Капитан", LINES[_said][1], COL, 6.5)
		_said += 1
	if s >= ln - 2.0:
		Progress.count("tours")
		Progress.add_xp(60, "life")
		Game.heal(20.0)
		_end(true)

func _race(delta: float) -> void:
	if pl.dead or not is_instance_valid(mine):
		_end(false)
		return
	t += delta
	if t < 0.0:
		var c := ceili(-t)
		if c < _count and c <= 3:
			_count = c
			world.hud.big_message(str(c), Color.WHITE, 0.9)
			Audio.play("beep_low", -2.0)
	elif _count > 0:
		_count = 0
		mine.freeze = false
		world.hud.big_message("СТАРТ!", Color(0.3, 1.0, 0.4), 1.2)
		Audio.play("beep_high", -2.0)
	if pl.vehicle != mine:
		_off += delta
		if _off > 7.0:
			world.hud.big_message("РЕГАТА ПРЕРВАНА", Color(1, 0.4, 0.4), 3.0)
			_end(pl.vehicle == null and pl.ride == null and pl.global_position.y < 0.5)   # in the water: the club fetches him
			return
	for b: Dictionary in boats:
		if t > 0.0:
			var top: float = PACE * float(b["k"]) * clampf(1.0 + (s - float(b["s"])) / 700.0, 0.86, 1.1)
			b["v"] = move_toward(float(b["v"]), top * (0.94 + 0.06 * sin(t * 0.3 + float(b["side"]))), delta * 5.0)
			b["s"] = float(b["s"]) + float(b["v"]) * delta
			if float(b["s"]) >= ln and float(b["end"]) < 0.0:
				b["end"] = t
		_pose(b["n"], b["s"], float(b["side"]) * (1.0 + 0.2 * sin(float(b["s"]) * 0.02)), b["v"])
	var o := Vector3(mine.global_position.x, 0, mine.global_position.z)
	var near := curve.get_closest_offset(o)
	var away := curve.sample_baked(near).distance_to(o)
	var step := fposmod(near - fposmod(last, ln) + ln * 0.5, ln) - ln * 0.5
	if t > 0.0 and away < WIDE and absf(step) < 160.0:
		s += step
		last = near
	_hud -= delta
	if _hud <= 0.0:
		_hud = 0.2
		place = 1 + boats.filter(func(b: Dictionary) -> bool: return float(b["s"]) > s or float(b["end"]) >= 0.0).size()
		if away >= WIDE:
			world.hud.set_objective("Вернитесь на трассу между буями", at(last, 0.0).origin)
		else:
			world.hud.set_objective("%s %d/%d • %d %% • %s" % [Lang.t("Регата: место"), place, boats.size() + 1, int(clampf(s / ln, 0.0, 1.0) * 100.0), "%d:%02d" % [int(maxf(t, 0.0)) / 60, int(maxf(t, 0.0)) % 60]])
	if s >= ln - 6.0:
		place = 1 + boats.filter(func(b: Dictionary) -> bool: return float(b["end"]) >= 0.0).size()
		_result()

func _result() -> void:
	var p: int = PRIZE[place - 1] if place <= PRIZE.size() else 0
	if own():
		Firm.rec(firm)["rep"] = minf(float(Firm.rec(firm)["rep"]) + 1.5, 100.0)
	Progress.count("regattas")
	Progress.add_xp(140 if place == 1 else 60, "race")
	if place == 1:
		Progress.count("regatta_won")
	if p > 0:
		Game.add_money(p, "Регата: %d-е место" % place)
	world.hud.big_message("ПОБЕДА В РЕГАТЕ!" if place == 1 else "%d-Е МЕСТО" % place, Color(0.3, 1.0, 0.4) if place == 1 else Color(1, 0.75, 0.35), 3.5)
	Audio.play("mission_pass" if place <= 3 else "mission_fail", -3.0)
	_end(true)

func save_place() -> Vector3:
	return pier_end()

# ------------------------------------------------------------------ the ride of the player (excursion)
func next_camera() -> void:
	cam = (cam + 1) % 2

func camera(_d: float) -> void:
	if _over or node == null:
		return
	var g := node.global_transform.orthonormalized()
	var rot := Basis(Vector3.UP, pl.yaw)
	pl.spring.collision_mask = 0
	pl.spring.position = Vector3.ZERO
	pl.spring.spring_length = 0.0 if cam == 0 else 17.0
	pl.cam_pivot.global_transform = Transform3D(g.basis * rot, g * Vector3(-0.9, 2.75, 5.0)) if cam == 0 else Transform3D(Basis(Vector3.UP, g.basis.get_euler().y) * rot, g * Vector3(0, 2.4, 0))
	pl.cam_pitch.rotation = Vector3(clampf(pl.pitch - (0.0 if cam == 0 else 0.2), -1.2, 0.9 if cam == 0 else -0.04), 0, 0)
	pl.camera.fov = float(Settings.g("fov"))
	if cam == 0:
		pl.camera.set_meta("close", true)
	else:
		pl.camera.remove_meta("close")
	pl.body.visible = false

func prompt() -> Dictionary:
	return {"text": "Попросить капитана вернуться", "action": "life", "cb": func() -> void: _end(true)}

## back to the end of the pier; the club's boat stays there no longer
func _end(back: bool) -> void:
	if _over:
		return
	_over = true
	world.activities._race_running = false
	world.hud.set_objective("")
	if back:
		await world.hud.fade(1.0, 0.5)
	if is_instance_valid(mine):
		mine.freeze = false
		if pl.vehicle == mine:
			pl.exit_vehicle(true)
		mine.queue_free()
	if pl.ride == self:
		pl.leave_train(pier_end(), -PI * 0.5)
		pl.weapon_node.visible = true
		pl._update_weapon_mesh()
	elif back and not pl.dead:
		world.teleport(pier_end(), -PI * 0.5)
	if back:
		world.hud.fade(0.0, 0.5)
	queue_free()
