class_name TestGround
extends RefCounted
## The test ground: eight programmes that measure what a car really does on the road – not what its papers say. The
## player drives them himself or watches a test driver do it; every result goes into the book with the set-up it was
## made with, so that set-ups can be compared.

## id: name, what is done, figures
const PROGS := {
	"strip": ["Разгон, максималка, тормоза", "Прямая 3,1 км: газ в пол до 2,4 км, потом полный тормоз", ["z100", "z200", "z300", "q402", "v402", "km1", "top", "b100", "b200"]],
	"slalom": ["Змейка", "11 конусов через 18 м: управляемость, каждый сбитый +1 с", ["slalom", "hits"]],
	"pad": ["Круг сцепления", "Кольцо 38 м: сколько g держат шины", ["g"]],
	"wet": ["Мокрая полоса", "0–80 и 80–0 км/ч под дождевальными установками", ["w80", "wb80"]],
	"snow": ["Снежный зал", "0–60 и 60–0 км/ч по снегу", ["s60", "sb60"]],
	"dirt": ["Бездорожье", "0–80 и 80–0 км/ч по гравию и кочкам", ["d80", "db80"]],
	"hill": ["Горная дорога", "0–60 и 60–0 км/ч на подъёме 20 %", ["h60", "hb60"]],
	"lap": ["Круг по трассе", "Быстрый круг 3,6 км с ходу", ["lap"]],
}
const ORDER := ["strip", "slalom", "pad", "wet", "snow", "dirt", "hill", "lap"]
## id: name, unit, digits, smaller is better
const FIGS := {
	"z100": ["0–100 км/ч", "с", 2, true], "z200": ["0–200 км/ч", "с", 2, true], "z300": ["0–300 км/ч", "с", 2, true],
	"q402": ["402 м", "с", 2, true], "v402": ["Скорость на 402 м", "км/ч", 0, false], "km1": ["1000 м", "с", 2, true], "top": ["Максимальная скорость", "км/ч", 0, false],
	"b100": ["Тормозной путь со 100", "м", 1, true], "b200": ["Тормозной путь с 200", "м", 1, true],
	"slalom": ["Змейка", "с", 2, true], "hits": ["Сбито конусов", "", 0, true], "g": ["Сцепление в повороте", "g", 2, false],
	"w80": ["Мокрая: 0–80", "с", 2, true], "wb80": ["Мокрая: 80–0", "м", 1, true], "s60": ["Снег: 0–60", "с", 2, true], "sb60": ["Снег: 60–0", "м", 1, true], "d80": ["Гравий: 0–80", "с", 2, true], "db80": ["Гравий: 80–0", "м", 1, true], "h60": ["Подъём: 0–60", "с", 2, true], "hb60": ["Подъём: 60–0", "м", 1, true], "lap": ["Круг по трассе", "", 3, true],
}
const FIG_ORDER := ["z100", "z200", "z300", "q402", "v402", "km1", "top", "b100", "b200", "slalom", "hits", "g", "w80", "wb80", "s60", "sb60", "d80", "db80", "h60", "hb60", "lap"]
const WEATHER := [["clear", "Сухо"], ["heavy_rain", "Ливень"], ["snow", "Снег"]]
const LANE := 5.4                # the speed line is driven in a lane: the tree of lamps stands in the middle
const DRIVER_FEE := 150          # the test driver, per programme

var rw: RaceWorld
var on := ""                     # the programme under way
var auto := false
var car: Vehicle
var fig := {}
var cones: Array = []            # [{node, down}]
var note := ""                   # what to do now (HUD)
var t := 0.0
var _phase := 0
var _v0 := 0.0
var _x0 := 0.0
var _marks := {}
var _slow_t := 0.0
var _best_v := 0.0
var _ai: VehicleAI
var _track: RaceLine
var _ang := 0.0
var _hist: Array = []
var _want_v := 0.0
var _li := 0
var _laps := 0
var _stop_t := 0.0

# ------------------------------------------------------------------ the cones
func frame(_delta: float) -> void:
	var want := rw.built() and rw.world.map_pos().distance_to(AutodromeBuild.cone(5)) < 300.0
	if want and cones.is_empty():
		for k in Autodrome.CONES:
			var n := AutodromeBuild.cone_node()
			n.position = AutodromeBuild.cone(k)
			rw.add_child(n)
			cones.append({"node": n, "down": false})
	elif not want and not cones.is_empty() and on == "":
		for c in cones:
			(c["node"] as Node).queue_free()
		cones.clear()

func _cones_up() -> void:
	for k in cones.size():
		var n: Node3D = cones[k]["node"]
		cones[k]["down"] = false
		n.position = AutodromeBuild.cone(k)
		n.rotation = Vector3.ZERO

func _cone_hits(v: Vehicle) -> void:
	var sz: Vector3 = v.data["size"]
	for c in cones:
		if bool(c["down"]):
			continue
		var n: Node3D = c["node"]
		var l := v.to_local(n.global_position + Vector3(0, 0.3, 0))
		if absf(l.x) < sz.x * 0.5 + 0.12 and absf(l.z) < sz.z * 0.5 + 0.12 and l.y > -1.0 and l.y < sz.y:
			c["down"] = true
			var dir := v.linear_velocity
			dir.y = 0.0
			dir = dir.normalized() * clampf(v.linear_velocity.length() * 0.35, 0.5, 9.0) + v.global_basis.x * signf(l.x) * 1.2
			var tw := n.create_tween()
			tw.set_parallel(true)
			tw.tween_property(n, "position", n.position + dir + Vector3(0, 0.12, 0), 0.55).set_ease(Tween.EASE_OUT)
			tw.tween_property(n, "rotation", Vector3(PI * 0.5, randf() * TAU, 0), 0.4)
			Audio.play_at("crash_light", n.global_position, -14.0, 1.6)
			if on == "slalom":
				fig["hits"] = int(fig.get("hits", 0)) + 1

# ------------------------------------------------------------------ a session
## progs: ids; sets: [{name, setup}] to be tried one after the other ([] as it is); returns the records
func go(progs: Array, by_driver: bool, key: Variant, weather := "clear", sets: Array = []) -> Array:
	var w := rw.world
	var e := rw.can_go()
	var c := {}
	for q in rw.cars_for("x"):
		if str(q["key"]) == str(key):
			c = q
	var fee := DRIVER_FEE * progs.size() * maxi(sets.size(), 1) if by_driver else 0
	if e == "" and c.is_empty():
		e = "Нет такой машины."
	if e == "" and str(key) == "hire":
		e = "Прокатные машины уже испытаны."
	if e == "" and not Game.can_afford(fee):
		e = "Испытатель стоит $%d." % fee
	if e != "":
		w.hud.notify(e, 3.0, Color(1, 0.6, 0.5))
		return []
	if fee > 0:
		Game.charge(fee, "Испытания на полигоне")
	rw.busy = true
	var pl := w.player
	var m := Mission.new()
	m.id = "test"
	m.title = "Полигон"
	m.world = w
	m.mm = w.missions
	w.missions.active = m
	w.missions.suppress_police = true
	w.hud.close_all()
	var was := pl.vehicle
	var back := {"pos": pl.global_position, "yaw": pl.yaw, "veh": was, "xf": was.global_transform if was != null else Transform3D()}
	pl.input_enabled = false
	await rw._fade(1.0, 0.3)
	if not is_instance_valid(rw) or not rw.is_inside_tree():
		return []
	var out: Array = []
	rw._make_weather(weather)
	rw.build_now()
	w.teleport(Vector3(-3676, 4, 1300), 0.0)
	car = rw._bring_car(m, key, c, [Vector3(-3676, 4, 1300), 0.0], back)
	frame(0.0)
	var was_up := car.upgrades.duplicate(true)
	rw.hud.show_test(self)
	var list: Array = sets if not sets.is_empty() else [{}]
	for s in list:
		if not (s as Dictionary).is_empty():
			var u := was_up.duplicate(true)
			u["setup"] = (s["setup"] as Dictionary).duplicate()
			u["setup"]["name"] = s["name"]
			u["tyres"] = s["setup"].get("tyre", u.get("tyres", "road"))
			car.apply_upgrades(u)
		for id: String in progs:
			if m.failed:
				break
			var r := await _run(m, id, by_driver)
			if m.failed or r.is_empty():
				break
			var rec := {"car": String(car.spec["name"]), "model": car.model_id, "su": _set_name(car, s), "h": hash(JSON.stringify([car.upgrades.get("setup", {}), car.upgrades.get("engine", 0), car.upgrades.get("turbo", 0), car.upgrades.get("tyres", "road"), weather])),
				"w": weather, "day": Game.day, "auto": by_driver, "v": r}
			Motorsport.add_test(rec)
			out.append(rec)
	if not is_instance_valid(rw) or not rw.is_inside_tree():
		return []
	on = ""
	pl.autopilot = Callable()
	if is_instance_valid(car):
		var wear := float(car.upgrades.get("tyre_wear", 0.0))
		was_up["tyre_wear"] = wear
		car.apply_upgrades(was_up)
	var gone := w.respawning or pl.dead
	if not gone:
		await rw._fade(1.0, 0.3)
	rw.hud.hide_all()
	m.done = true
	var wait := 0.0
	while gone and (w.respawning or pl.dead) and wait < 30.0:
		await w.get_tree().process_frame
		if not is_instance_valid(rw) or not rw.is_inside_tree():
			return out
		wait += rw.get_process_delta_time()
	if gone and pl.vehicle != null:
		pl.exit_vehicle(true)
	if not gone:
		if str(key) != "now":
			if pl.vehicle != null:
				pl.exit_vehicle(true)
			w.teleport(back["pos"], float(back["yaw"]))
		elif is_instance_valid(car):
			w.teleport((back["xf"] as Transform3D).origin, float(back["yaw"]))
			car.global_transform = back["xf"]
			car.linear_velocity = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO
			if pl.vehicle == null and car.health > 0.0:
				pl.enter_vehicle(car)
	rw._put_away(back)
	if not gone and str(key) != "now" and is_instance_valid(back["veh"]) and pl.vehicle == null:
		pl.enter_vehicle(back["veh"])
	m.cleanup()
	w.missions.active = null
	w.missions.suppress_police = false
	rw._old_weather()
	rw.busy = false
	car = null
	_cones_up()
	if not gone:
		pl.input_enabled = not w.hud.menu_open()
		await rw._fade(0.0, 0.3)
		if not rw.fast and not out.is_empty() and rw.is_inside_tree() and rw.can_go() == "":
			RacePanel.open(w, "test")
	return out

static func _set_name(v: Vehicle, s: Dictionary) -> String:
	if s.has("name"):
		return RaceSetup.title_of(String(s["name"]))
	if v.upgrades.get("setup") is Dictionary:
		return RaceSetup.title_of(String(v.upgrades["setup"].get("name", "")))
	return "Заводские"

func _place(p: Vector3, yaw: float) -> void:
	rw.world.teleport(p, yaw)
	RaceEvent.place_car(car, [p, yaw])
	car.tyre_t = float(Tyres.DATA.get(_tyre(), Tyres.DATA["road"])["t"])

func _tyre() -> String:
	return String(car.upgrades.get("tyres", "road")) if car.rs.is_empty() else String(car.rs["tyre"])

func _run(m: Mission, id: String, by_driver: bool) -> Dictionary:
	var pl := rw.world.player
	pl.autopilot = Callable()
	pl.input_enabled = false
	auto = by_driver
	fig = {}
	t = 0.0
	_phase = 0
	_marks = {}
	_slow_t = 0.0
	_stop_t = 0.0
	_best_v = 0.0
	_hist = []
	_ang = 0.0
	_laps = 0
	_ai = Late.of("RaceAI").new()
	_cones_up()
	match id:
		"strip":
			_track = Autodrome.track("strip")
			_place(Vector3(Autodrome.STRIP_X0 + 2.6, 4, Autodrome.STRIP_Z + LANE), PI * 0.5)
		"wet": _place(Vector3(Autodrome.WET.position.x + 5.0, 4, Autodrome.WET.get_center().y), -PI * 0.5)
		"snow": _place(Vector3(Autodrome.SNOW.position.x + 5.0, 4, Autodrome.SNOW.get_center().y), -PI * 0.5)
		"dirt": _place(Vector3(Autodrome.DIRT.end.x - 5.0, 4, Autodrome.DIRT.get_center().y), PI * 0.5)
		"hill": _place(Vector3(Autodrome.HILL_X + 4.0, 4, Autodrome.HILL_Z), PI * 0.5)
		"slalom": _place(Vector3(-3672, 4, Autodrome.SLALOM_Z), -PI * 0.5)
		"pad": _place(Autodrome.PAD + Vector3(Autodrome.PAD_R - 3.5, 0, 0), 0.0)
		"lap":
			_track = Autodrome.track("gp")
			_li = _track._ix(-40)
			_place(_track.c[_li], _track.yaw(_li))
			_ai.skill = 0.97
			_ai.start(_track, car, rw.world.sky.wetness, rw.world.sky.snow_cover)
	_want_v = 9.0
	await rw._fade(0.0, 0.3)
	rw.world.hud.big_message(String(PROGS[id][0]).to_upper(), Color(0.6, 0.9, 1.0), 1.6)
	if not await m.wait(0.3 if rw.fast else 1.2):
		return {}
	on = id
	if auto:
		pl.autopilot = _drive
	else:
		pl.input_enabled = true
	while on != "":
		if not await m.frame():
			on = ""
			return {}
		if not is_instance_valid(car) or car.health <= 0.0 or pl.vehicle != car:
			_stop_t += rw.get_process_delta_time()
			if _stop_t > 4.0 or not is_instance_valid(car) or car.health <= 0.0:
				on = ""
				m.fail("Испытание прервано")
				return {}
		if t > 240.0:
			on = ""
	pl.autopilot = Callable()
	pl.input_enabled = false
	if is_instance_valid(car):
		car.throttle = 0.0
		car.brake = 1.0
	Audio.play("checkpoint", -4.0)
	if not await m.wait(0.2 if rw.fast else 1.8):
		return {}
	await rw._fade(1.0, 0.25)
	return fig.duplicate()

# ------------------------------------------------------------------ measuring (every physics step)
func tick(delta: float) -> void:
	var pl := rw.world.player
	if on == "":
		if not cones.is_empty() and pl != null and pl.vehicle != null and pl.vehicle.global_position.distance_to(AutodromeBuild.cone(5)) < 130.0:
			_cone_hits(pl.vehicle)
		return
	if not is_instance_valid(car):
		return
	match on:
		"strip": _tick_line(delta, Vector3(-1, 0, 0), 2380.0, 0.0, "")
		"wet": _tick_line(delta, Vector3(1, 0, 0), 215.0, 80.0, "w")
		"snow": _tick_line(delta, Vector3(1, 0, 0), 215.0, 60.0, "s")
		"dirt": _tick_line(delta, Vector3(-1, 0, 0), 330.0, 80.0, "d")
		"hill": _tick_line(delta, Vector3(-1, 0, 0), 104.0, 60.0, "h")
		"slalom": _tick_slalom(delta)
		"pad": _tick_pad(delta)
		"lap": _tick_lap(delta)
	_v0 = car.speed

## the moment within the last step when the speed passed s
func _when(delta: float, s: float, v: float) -> float:
	return t - delta * clampf((v - s) / maxf(absf(v - _v0), 0.0001) * signf(v - _v0), 0.0, 1.0)

func _tick_line(delta: float, dir: Vector3, far: float, goal: float, k: String) -> void:
	var v := car.speed
	var x := dir.dot(car.global_position)
	if _phase == 0:
		_x0 = x
		note = "Газ!" if auto else "Полный газ!"
		if v > 0.25:
			_phase = 1
			t = 0.0
		return
	t += delta
	var gone := x - _x0
	if _phase == 1:
		_best_v = maxf(_best_v, v)
		if goal <= 0.0:
			for s: int in [100, 200, 300]:
				if not fig.has("z%d" % s) and v >= s / 3.6:
					fig["z%d" % s] = snappedf(_when(delta, s / 3.6, v), 0.01)
			for q in [["q402", 402.3], ["km1", 1000.0]]:
				if not fig.has(q[0]) and gone >= float(q[1]):
					fig[q[0]] = snappedf(t - (gone - float(q[1])) / maxf(v, 1.0), 0.01)
					if String(q[0]) == "q402":
						fig["v402"] = roundf(v * 3.6)
			fig["top"] = roundf(_best_v * 3.6)
		elif not fig.has(k + str(int(goal))) and v >= goal / 3.6:
			fig[k + str(int(goal))] = snappedf(_when(delta, goal / 3.6, v), 0.01)
		_slow_t = _slow_t + delta if v < _marks.get("vmax", 0.0) + 0.06 else 0.0
		if _slow_t == 0.0:
			_marks["vmax"] = v
		var enough := gone > far or (goal > 0.0 and v > goal / 3.6 + 1.0) or (goal <= 0.0 and _slow_t > 1.5 and t > 6.0)
		if enough:
			_phase = 2
			rw.world.hud.big_message("ТОРМОЗ!", Color(1, 0.4, 0.3), 1.2)
		elif not auto and car.brake > 0.6 and car.throttle < 0.1 and v > 8.0:
			_phase = 2
	if _phase == 2:
		note = "Полный тормоз!"
		var marks: Array = [100.0, 200.0] if goal <= 0.0 else [goal]
		var braking := car.brake > 0.6 and car.throttle < 0.1
		for s2: float in marks:
			if v <= s2 / 3.6 and _v0 > s2 / 3.6 and braking:
				_marks[s2] = x
			elif not braking and v > s2 / 3.6:
				_marks.erase(s2)
		if v < 0.4:
			for s3: float in marks:
				if _marks.has(s3):
					fig[("b%d" % int(s3)) if goal <= 0.0 else ("%sb%d" % [k, int(s3)])] = snappedf(x - float(_marks[s3]), 0.1)
			on = ""

func _tick_slalom(delta: float) -> void:
	_cone_hits(car)
	var x := car.global_position.x
	var a := -3640.0
	var b := AutodromeBuild.cone(Autodrome.CONES - 1).x + 18.0
	note = "Змейка: объезжайте конусы по очереди, первый — слева"
	if _phase == 0 and x >= a:
		_phase = 1
		t = 0.0
		_marks = {}
	if _phase == 1:
		t += delta
		# on the right side of every cone?
		for k in Autodrome.CONES:
			var cx := AutodromeBuild.cone(k).x
			if x >= cx and not _marks.has(k):
				var way := -1.0 if k % 2 == 0 else 1.0
				_marks[k] = (car.global_position.z - Autodrome.SLALOM_Z) * way > 0.0
		if x >= b:
			var missed := 0
			for k2 in _marks:
				if not bool(_marks[k2]):
					missed += 1
			fig["hits"] = int(fig.get("hits", 0))
			fig["slalom"] = snappedf(t + int(fig["hits"]) + missed * 2.0, 0.01)
			_phase = 2
			if missed > 0:
				rw.world.hud.notify("Пропущено ворот: %d (+%d с)" % [missed, missed * 2], 3.0, Color(1, 0.7, 0.4))
	if _phase == 2 and (car.speed < 1.0 or x > b + 40.0):
		on = ""
	if _phase == 1 and car.speed < 0.5:
		_slow_t += delta
		if _slow_t > 8.0:
			fig.clear()
			on = ""

func _tick_pad(delta: float) -> void:
	t += delta
	note = "Держитесь между жёлтой и белой линиями и разгоняйтесь"
	var q := car.global_position - Autodrome.PAD
	var r := Vector2(q.x, q.z).length()
	var ang := atan2(q.z, q.x)
	var turn := wrapf(ang - _marks.get("a", ang), -PI, PI)
	_marks["a"] = ang
	if r < Autodrome.PAD_R - 7.6 or r > Autodrome.PAD_R + 0.8:
		_hist.clear()
		_ang = 0.0
		_marks["out"] = float(_marks.get("out", 0.0)) + delta
	else:
		_marks["out"] = 0.0
		_ang += turn
		_hist.append([_ang, t])
		# the last half turn
		while _hist.size() > 2 and absf(_ang - float(_hist[1][0])) > PI:
			_hist.pop_front()
		if absf(_ang - float(_hist[0][0])) > PI * 0.98:
			var sp := absf(_ang - float(_hist[0][0])) * r / maxf(t - float(_hist[0][1]), 0.01)
			var g := sp * sp / r / 9.81
			if g > float(fig.get("g", 0.0)):
				fig["g"] = snappedf(g, 0.01)
				_marks["best_t"] = t
	# enough: it does not get better, or the car has slid off
	if fig.has("g") and (float(_marks["out"]) > (0.4 if auto else 2.5) or t - float(_marks["best_t"]) > (3.0 if auto else 9.0)):
		on = ""
	elif float(_marks["out"]) > 12.0:
		on = ""

func _tick_lap(delta: float) -> void:
	t += delta
	var n := _track.size()
	var old := _li
	_li = _track.find(car.global_position, _li)
	note = "Разгон до линии старта" if _laps == 0 else "Круг: " + Motorsport.time_text(t)
	if old > n * 3 / 4 and _li < n / 4:
		_laps += 1
		if _laps == 1:
			t = 0.0
		elif t > 20.0:
			fig["lap"] = snappedf(t, 0.001)
			Motorsport.lap_done("gp", Motorsport.class_of(Motorsport.index(car.model_id, car.upgrades)), t, String(car.spec["name"]))
			on = ""

# ------------------------------------------------------------------ the test driver
func _drive(v: Vehicle, delta: float) -> void:
	v.handbrake = false
	v.reverse_request = false
	var p := v.global_position
	var sp := absf(v.speed)
	match on:
		"strip", "wet", "snow", "dirt", "hill":
			var d := -1.0 if on in ["strip", "dirt", "hill"] else 1.0
			var z: float = {"strip": Autodrome.STRIP_Z + LANE, "wet": Autodrome.WET.get_center().y, "snow": Autodrome.SNOW.get_center().y, "dirt": Autodrome.DIRT.get_center().y, "hill": Autodrome.HILL_Z}[on]
			v.steer = clampf(_ai._steer_to(v, Vector3(p.x + d * (14.0 + sp * 0.6), p.y, z)), -1.0, 1.0)
			v.throttle = 1.0 if _phase < 2 else 0.0
			v.brake = 1.0 if _phase == 2 else 0.0
		"slalom":
			var amp := (v.data["size"] as Vector3).x * 0.5 + 0.95
			var look := p.x + 4.0 + sp * 0.32
			var c0 := AutodromeBuild.cone(0).x
			var z2 := Autodrome.SLALOM_Z
			var ph := (look - c0) / Autodrome.CONE_GAP
			if ph > -0.5 and ph < Autodrome.CONES - 0.5:
				z2 -= amp * cos(PI * ph)
			elif ph <= -0.5 and ph > -1.5:
				z2 -= 0.0
			v.steer = clampf(_ai._steer_to(v, Vector3(look, p.y, z2)) * 1.1, -1.0, 1.0)
			var mu := float(v.grip) * float(v.road_k) * 0.9 * (float(v.rs["corner"]) if not v.rs.is_empty() else 1.0)
			var want := sqrt(mu * 9.81 * 0.8 / amp) * Autodrome.CONE_GAP / PI
			want = minf(want, 16.0)          # (no hands are quicker than that)
			if _phase == 2:
				want = 0.0
			v.throttle = clampf((want - sp) * 0.6, 0.0, 1.0)
			v.brake = clampf((sp - want - 0.5) * 0.5, 0.0, 1.0)
		"pad":
			var q := p - Autodrome.PAD
			var a := atan2(q.z, q.x) - (5.0 + sp * 0.3) / (Autodrome.PAD_R - 3.5)
			var r := Autodrome.PAD_R - 3.5
			_want_v += delta * (1.9 if _want_v < 15.0 else 0.8)
			v.steer = clampf(_ai._steer_to(v, Autodrome.PAD + Vector3(cos(a) * r, p.y - Autodrome.PAD.y, sin(a) * r)) * 1.12, -1.0, 1.0)
			v.throttle = clampf((_want_v - sp) * 0.8 + 0.2, 0.0, 1.0)
			v.brake = 0.0
		"lap":
			_ai.update(v, delta)

## a figure with its unit
static func show_fig(k: String, v: float) -> String:
	var f: Array = FIGS[k]
	if k == "lap":
		return Motorsport.time_text(v)
	var s := ("%." + str(int(f[2])) + "f") % v
	return s.replace(".", ",") + (" " + Lang.t(String(f[1])) if String(f[1]) != "" else "")
