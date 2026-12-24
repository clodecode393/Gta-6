class_name RaceEvent
extends RefCounted
## One race from the grid to the results: cars and drivers on their places, the lights, laps and gaps, elimination,
## duels on the speed line, time trials against the clock and against the ghost of the best lap. Runs as a Mission,
## so that dying, quitting, the pause and the police work as everywhere else. RaceWorld calls run() and settles.

var w: GameWorld
var rw: Node                 # RaceWorld
var m: Mission
var cfg := {}
var track: RaceLine
var cars: Array = []         # entries, see _entry()
var rivals: Array = []       # who is entered (Motorsport.field)
var me := {}
var state := "grid"          # grid, lights, run, done
var clock := 0.0
var lamps := 0               # lights that burn
var laps := 3
var fastest := {"t": 0.0, "name": ""}
var trial: Array = []        # times for the medals
var medal := 0
var foul := false            # drag: moved before green
var ghost := {}              # {pts: [[t, pos, yaw]…], node}
var _rec: Array = []         # the lap being driven, for the ghost
var _rec_t := 0.0
var _gone := {}
var _warned := 0.0
var wrong := 0.0
var _order_t := 0.0
var _elim_lap := 0
var quit_t := 0.0            # how long E is held: ends the practice, retires from a race

static func make(world: GameWorld, race_world: Node, config: Dictionary) -> RaceEvent:
	var e := RaceEvent.new()
	e.w = world
	e.rw = race_world
	e.cfg = config
	e.track = Motorsport.track(String(config["track"]))
	e.laps = int(config.get("laps", 3))
	return e

func kind() -> String:
	return String(cfg["kind"])

func _entry(nm: String, team: String, col: Color, v: Vehicle, skill := 1.0) -> Dictionary:
	return {"name": nm, "team": team, "color": col, "v": v, "i": 0, "lap": 0, "seen": 0, "prog": 0.0, "lap_t": 0.0, "last": 0.0, "best": 0.0, "done": 0.0, "pos": 1, "out": false, "ai": null, "skill": skill, "cut": 0.0, "bad": false}

func wet() -> float:
	return w.sky.wetness

func snow() -> float:
	return w.sky.snow_cover

# ------------------------------------------------------------------ the grid
## puts the cars there; the player sits in `car` already
func line_up(car: Vehicle, others: Array, mate := {}, start_place := -1) -> void:
	var n := others.size() + 1 + (0 if mate.is_empty() else 1)
	var mine := clampi(start_place if start_place >= 0 else n - 1, 0, n - 1)
	me = _entry("", Motorsport.team_name(), Motorsport.team_color(), car)
	place_car(car, track.grid(mine))
	var all := others.duplicate()
	if not mate.is_empty():
		all.insert(mini(all.size() / 2, all.size()), {"name": "+", "team": Motorsport.team_name(), "color": Motorsport.team_color().to_html(false), "model": String(mate["rec"]["model"]), "skill": float(mate["skill"]) - 0.01, "bold": 0.4, "rec": mate["rec"], "show": mate["name"]})
	var k := 0
	for f in all:
		if k == mine:
			k += 1
		var g := track.grid(k)
		var c := Color(String(f["color"]))
		var v := m.spawn_vehicle(String(f["model"]), (g[0] as Vector3) + Vector3(0, 0.6, 0), float(g[1]), c)
		v.npc_driver = true
		if f.has("rec"):
			v.apply_upgrades((f["rec"] as Dictionary).get("upgrades", {}))
			v.color1 = Color(String(f["rec"].get("color", "ffffff")))
			v._apply_paint()
		elif bool(cfg.get("tyres", true)) and (wet() > 0.3 or snow() > 0.2):
			v.apply_upgrades(Motorsport.weather_parts(v.model_id, wet(), snow()))     # (they know the forecast too)
		var e := _entry(String(f["name"]), String(f["team"]), c, v, float(f["skill"]))
		e["show"] = f.get("show", f["name"])
		e["bold"] = f.get("bold", 0.5)
		e["model"] = f["model"]
		cars.append(e)
		k += 1
	cars.append(me)
	for e in cars:
		e["i"] = track.find((e["v"] as Vehicle).global_position)
		e["lap"] = 0 if track.closed else 1
		_progress(e)
	_sort()

static func place_car(v: Vehicle, g: Array) -> void:
	v.global_transform = Transform3D(Basis(Vector3.UP, float(g[1])), (g[0] as Vector3) + Vector3(0, 0.6, 0))
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	if v.driver is Player:
		(v.driver as Player).yaw = float(g[1])

func _give_drivers() -> void:
	for e in cars:
		if is_same(e, me):
			continue
		var ai: VehicleAI = Late.of("RaceAI").new()
		ai.skill = float(e["skill"])
		ai.bold = float(e.get("bold", 0.5))
		ai.field = cars
		ai.me = e
		ai.start(track, e["v"], wet(), snow())
		(e["v"] as Vehicle).ai = ai
		e["ai"] = ai

# ------------------------------------------------------------------ laps, order, gaps (called from the physics step)
func tick(delta: float) -> void:
	if state != "run":
		return
	clock += delta
	for e in cars:
		if not is_instance_valid(e["v"]) or bool(e["out"]) or float(e["done"]) > 0.0:
			continue
		if not is_same(e, me) and (e["v"] as Vehicle).health <= 0.0 and kind() != "drag":
			e["out"] = true                  # retired with a wrecked car
			e["done"] = clock
			w.hud.notify("Сход: %s" % e.get("show", e["name"]), 3.0, Color(1, 0.7, 0.4))
			_retire(e)
			continue
		_step(e, delta)
	_order_t -= delta
	if _order_t <= 0.0:
		_order_t = 0.2
		_sort()
		if kind() == "elim":
			_eliminate()
	if not me.is_empty() and float(me["done"]) <= 0.0:
		_player_line(delta)

func _step(e: Dictionary, delta: float) -> void:
	var v: Vehicle = e["v"]
	e["lap_t"] = float(e["lap_t"]) + delta
	var old := int(e["i"])
	var i := track.find(v.global_position, old)
	var n := track.size()
	e["i"] = i
	if track.closed:
		# quarters of the lap in their order: nobody wins by driving a circle round the line
		var quarter := i * 4 / n
		if quarter == (int(e["seen"]) + 1) % 4 and quarter != 0:
			e["seen"] = quarter
		if old > n * 3 / 4 and i < n / 4:
			if int(e["seen"]) == 3 or int(e["lap"]) == 0:
				_crossed(e)
			e["seen"] = 0
		elif old < n / 4 and i > n * 3 / 4 and int(e["lap"]) > 0:
			e["lap"] = int(e["lap"]) - 1       # (backwards over the line)
			e["seen"] = 3
	_progress(e)
	if not track.closed and not me.is_empty() and float(e["prog"]) >= float(cfg.get("dist", track.length)) and float(e["done"]) <= 0.0:
		e["done"] = clock
		e["speed"] = v.speed * 3.6

func _progress(e: Dictionary) -> void:
	var p := (e["v"] as Vehicle).global_position
	var i := int(e["i"])
	if track.closed:
		var a := track.along(p, i)
		e["prog"] = (int(e["lap"]) - 1) * track.length + a
		if int(e["lap"]) == 0:
			e["prog"] = a - track.length
	else:
		e["prog"] = track.fwd(0).dot(p - track.c[0])

func _crossed(e: Dictionary) -> void:
	if int(e["lap"]) > 0:
		var t := float(e["lap_t"])
		e["last"] = t
		var ok := not bool(e["bad"])
		if ok and (float(e["best"]) <= 0.0 or t < float(e["best"])):
			e["best"] = t
		if ok and (float(fastest["t"]) <= 0.0 or t < float(fastest["t"])):
			fastest = {"t": t, "name": e["name"]}
		if is_same(e, me):
			rw.lap_of_player(self, t, ok)
			if ok:
				_keep_ghost(t)
	e["lap_t"] = 0.0
	e["bad"] = false
	e["lap"] = int(e["lap"]) + 1
	if is_same(e, me):
		_rec = []
		_rec_t = 0.0
	if kind() == "race" and int(e["lap"]) > laps or kind() == "trial" and int(e["lap"]) > laps:
		e["done"] = clock
	elif kind() == "race" and _winner_in() and int(e["lap"]) > 1:
		e["done"] = clock + (laps + 1 - int(e["lap"])) * 1000.0      # lapped: flagged off behind all who went the distance

func _winner_in() -> bool:
	for e in cars:
		if float(e["done"]) > 0.0 and int(e["lap"]) > laps:
			return true
	return false

func _sort() -> void:
	cars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["out"]) != bool(b["out"]):
			return not bool(a["out"])
		if bool(a["out"]):
			return float(a["done"]) > float(b["done"])
		var da := float(a["done"])
		var db := float(b["done"])
		if da > 0.0 or db > 0.0:
			return da > 0.0 and (db <= 0.0 or da < db)
		return float(a["prog"]) > float(b["prog"]))
	for k in cars.size():
		cars[k]["pos"] = k + 1

func running() -> int:
	var n := 0
	for e in cars:
		if not bool(e["out"]):
			n += 1
	return n

## the last one after every lap of the leader leaves the race
func _eliminate() -> void:
	var lead := int(cars[0]["lap"])
	if lead <= 2 or lead - 1 <= _elim_lap:      # (the first lap is for finding one's place)
		return
	_elim_lap = lead - 1
	for k in range(cars.size() - 1, 0, -1):
		if not bool(cars[k]["out"]):
			var e: Dictionary = cars[k]
			e["out"] = true
			e["done"] = clock
			if not is_same(e, me):
				w.hud.notify("Выбывает: %s" % e.get("show", e["name"]), 3.0, Color(1, 0.7, 0.4))
				_retire(e)
			break
	_sort()

func _retire(e: Dictionary) -> void:
	if is_instance_valid(e["v"]):
		var v: Vehicle = e["v"]
		v.collision_layer = 0
		v.collision_mask = Layers.WORLD
		if v.ai != null:
			v.ai.goal = VehicleAI.Goal.STOP
		var tw := v.create_tween()
		tw.tween_interval(2.5)
		tw.tween_callback(v.queue_free)

## what the player's wheels do: gravel, short cuts, the wrong way
func _player_line(delta: float) -> void:
	var v: Vehicle = me["v"]
	var i := int(me["i"])
	var beside := absf(track.side(v.global_position, i)) - track.half[i]
	if beside > 2.2 and track.closed:
		me["cut"] = float(me["cut"]) + delta
		if not bool(me["bad"]) and float(me["cut"]) > 0.6 and kind() in ["trial", "practice"] and int(me["lap"]) > 0:
			me["bad"] = true
			w.hud.notify("Круг не засчитан: срезка", 2.5, Color(1, 0.6, 0.4))
	else:
		me["cut"] = 0.0
	wrong = wrong + delta if track.fwd(i).dot(v.linear_velocity) < -4.0 and v.speed > 3.0 else 0.0
	if wrong > 1.2 and clock > _warned:
		_warned = clock + 3.0
		w.hud.big_message("РАЗВЕРНИТЕСЬ!", Color(1, 0.35, 0.3), 1.4)
	if kind() in ["trial", "practice"] and int(me["lap"]) > 0:
		_rec_t -= delta
		if _rec_t <= 0.0:
			_rec_t = 0.1
			_rec.append([v.global_position, v.global_rotation.y])

# ------------------------------------------------------------------ the ghost of the best lap
func _keep_ghost(t: float) -> void:
	if not kind() in ["trial", "practice"] or _rec.size() < 20:
		return
	if ghost.is_empty() or t < float(ghost["t"]):
		var node: Node3D = ghost.get("node")
		ghost = {"t": t, "pts": _rec.duplicate(), "node": node}
		if node == null:
			ghost["node"] = _ghost_node()

func _ghost_node() -> Node3D:
	var v: Vehicle = me["v"]
	var mi := MeshInstance3D.new()
	mi.mesh = VehicleCatalog.build(v.model_id)["lod"]
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.4, 0.85, 1.0, 0.28)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.6, 0.9)
	mat.emission_energy_multiplier = 0.4
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(mi)
	m.spawned.append(mi)
	return mi

func show_ghost() -> void:
	if ghost.is_empty() or not is_instance_valid(ghost["node"]):
		return
	var n: Node3D = ghost["node"]
	var pts: Array = ghost["pts"]
	var x := float(me["lap_t"]) / 0.1
	var k := int(x)
	n.visible = state == "run" and int(me["lap"]) > 0 and k < pts.size() - 1
	if n.visible:
		var a: Array = pts[k]
		var b: Array = pts[k + 1]
		n.global_position = (a[0] as Vector3).lerp(b[0], x - k)
		n.rotation.y = lerp_angle(float(a[1]), float(b[1]), x - k)

## ahead of the ghost (−) or behind it (+), seconds
func ghost_gap() -> float:
	if ghost.is_empty() or int(me["lap"]) <= 0:
		return 0.0
	var pts: Array = ghost["pts"]
	var p := (me["v"] as Vehicle).global_position
	var k0 := clampi(int(float(me["lap_t"]) / 0.1), 0, pts.size() - 1)
	var best := k0
	var bd := INF
	for k in range(maxi(k0 - 80, 0), mini(k0 + 80, pts.size())):
		var d := (pts[k][0] as Vector3).distance_squared_to(p)
		if d < bd:
			bd = d
			best = k
	return float(me["lap_t"]) - best * 0.1

## E held for a second: enough of it
func _enough() -> bool:
	var on := Input.is_action_pressed("interact") and not w.hud.menu_open() and w.player.input_enabled and w.interactions.current.is_empty()
	quit_t = quit_t + w.get_process_delta_time() if on else 0.0
	return quit_t > 1.1

# ------------------------------------------------------------------ the race itself
## five red lights, then all out
func lights() -> bool:
	state = "lights"
	var pl := w.player
	pl.input_enabled = false
	rw.set_lights(0, false)
	if not await m.wait(1.2):
		return false
	for k in 5:
		lamps = k + 1
		rw.set_lights(lamps, false)
		Audio.play("beep_low", -3.0)
		if not await m.wait(0.85):
			return false
	if not await m.wait(randf_range(0.4, 1.8)):
		return false
	lamps = 0
	rw.set_lights(0, true)
	Audio.play("beep_high", -2.0)
	w.hud.big_message("СТАРТ!", Color(0.3, 1.0, 0.4), 1.0)
	go()
	return true

func go() -> void:
	_give_drivers()
	state = "run"
	clock = 0.0
	w.player.input_enabled = not w.hud.menu_open()

## {place, total, best, table} or {} when it was broken off
func race() -> Dictionary:
	if not await lights():
		return {}
	var still := 0.0
	while float(me["done"]) <= 0.0 and not bool(me["out"]):
		if not await m.frame():
			return {}
		still = _guard(still)
		if still > 25.0 or _enough():
			m.fail("Вы сошли с дистанции")
			return {}
		if kind() == "elim" and running() <= 1:
			break
		_next_marks()
	_sort()
	var place := int(me["pos"])
	state = "finish"
	rw.roll_out(self)
	return {"place": place, "total": cars.size(), "best": float(me["best"]), "time": float(me["done"]), "order": cars.map(func(e: Dictionary) -> String: return String(e["name"]))}

## out of the car, or the car is dead: a warning, then it is over
func _guard(still: float) -> float:
	var pl := w.player
	if not is_instance_valid(me["v"]) or (me["v"] as Vehicle).health <= 0.0:
		m.fail("Машина уничтожена")
		return still
	var v: Vehicle = me["v"]
	if pl.vehicle != v:
		w.hud.set_objective("Вернитесь в машину (F): %d с" % int(25.0 - still), v.global_position)
		return still + w.get_process_delta_time()
	return 0.0

func _next_marks() -> void:
	if Autodrome.has_track(track.id):
		m.markers = []
		return
	# in the city the way is shown: two points ahead
	var i := int(me["i"])
	var a := track.c[track._ix(i + int(90.0 / track.ds))]
	var b := track.c[track._ix(i + int(190.0 / track.ds))]
	m.markers = [[a, Color(1.0, 0.85, 0.2), "", ""], [b, Color(1.0, 0.85, 0.2, 0.5), "", ""]]

## three flying laps against the clock; {best, medal}
func time_trial() -> Dictionary:
	trial = Motorsport.medals(track.id, String(cfg["cls"]), wet(), snow())
	laps = int(cfg.get("laps", 3))
	state = "run"
	w.player.input_enabled = not w.hud.menu_open()
	w.hud.big_message("ПРОГРЕВОЧНЫЙ КРУГ", Color(1, 0.9, 0.5), 2.0)
	var still := 0.0
	while float(me["done"]) <= 0.0:
		if not await m.frame():
			return {}
		show_ghost()
		still = _guard(still)
		if still > 25.0 or _enough():
			m.fail("Вы сошли с дистанции")
			return {}
		_next_marks()
	state = "finish"
	var b := float(me["best"])
	medal = 0
	for k in 3:
		if b > 0.0 and b <= float(trial[k]) and medal == 0:
			medal = 3 - k
	return {"best": b, "medal": medal}

## laps as long as the player likes (ends by the menu)
func practice() -> void:
	state = "run"
	w.player.input_enabled = not w.hud.menu_open()
	var still := 0.0
	while not bool(cfg.get("end", false)):
		if not await m.frame():
			return
		show_ghost()
		still = _guard(still)
		if still > 40.0 or _enough():
			break
		_next_marks()
	state = "finish"

# ------------------------------------------------------------------ duels on the speed line
## one duel over `dist` metres; {won, me, he, react, foul}
func duel(car: Vehicle, rival: Dictionary, dist: float) -> Dictionary:
	cars = []
	w.player.autopilot = Callable()
	cfg["dist"] = dist
	var side := 5.4
	var base := track.c[0]
	var right := track.rt[0]
	for v in m.spawned.duplicate():
		if v is Vehicle and is_instance_valid(v) and v != car:
			(v as Vehicle).queue_free()
			m.spawned.erase(v)
	var y := track.yaw(0)
	place_car(car, [base + right * side - track.fwd(0) * 2.6, y])
	me = _entry("", Motorsport.team_name(), Motorsport.team_color(), car)
	var rv := m.spawn_vehicle(String(rival["model"]), base - right * side - track.fwd(0) * 2.6 + Vector3(0, 0.6, 0), y, Color(String(rival["color"])))
	rv.npc_driver = true
	var he := _entry(String(rival["name"]), String(rival["team"]), Color(String(rival["color"])), rv, float(rival["skill"]))
	he["show"] = rival["name"]
	cars = [me, he]
	for e in cars:
		e["lap"] = 1
	state = "lights"
	foul = false
	w.player.input_enabled = false
	rw.set_tree(0)
	if not await m.wait(1.4):
		return {}
	var x0 := car.global_position
	# the driver may hold the throttle, but the car must stand until green
	w.player.input_enabled = not w.hud.menu_open()
	for k in 4:
		rw.set_tree(k + 1)
		Audio.play("beep_low", -4.0)
		var t := 0.0
		while t < (0.5 if k > 0 else 0.9 + randf() * 0.6):
			if not await m.frame():
				return {}
			t += w.get_process_delta_time()
			if track.fwd(0).dot(car.global_position - x0) > 0.45:
				foul = true
		if foul:
			break
	rw.set_tree(-1 if foul else 5)
	Audio.play("beep_high" if not foul else "ui_error", -2.0)
	var ai: VehicleAI = Late.of("RaceAI").new()
	ai.skill = 1.0
	ai.field = []
	ai.start(track, rv, wet(), snow())
	ai.side = -side - track.off[0]
	ai.side_want = ai.side
	state = "run"
	clock = 0.0
	var lag := lerpf(0.55, 0.14, clampf((float(rival["skill"]) - 0.75) / 0.25, 0.0, 1.0)) + randf() * 0.08
	var react := -1.0
	while float(me["done"]) <= 0.0 or float(he["done"]) <= 0.0:
		if not await m.frame():
			return {}
		ai.side_want = -side
		if clock > lag and rv.ai == null and is_instance_valid(rv):
			rv.ai = ai
		if react < 0.0 and track.fwd(0).dot(car.global_position - x0) > 0.4:
			react = clock
		if float(he["done"]) > 0.0 and float(me["done"]) <= 0.0 and (clock > float(he["done"]) + 14.0 or w.player.vehicle != car):
			break
		if float(me["done"]) > 0.0 and clock > float(me["done"]) + 14.0:
			break
		if w.player.vehicle != car and clock > 12.0:
			break
	state = "finish"
	if is_instance_valid(rv) and rv.ai is VehicleAI and (rv.ai as VehicleAI).racer:
		(rv.ai as VehicleAI).top = 0.0
	var mt := float(me["done"])
	var ht := float(he["done"])
	var won := not foul and mt > 0.0 and (ht <= 0.0 or mt < ht)
	return {"won": won, "me": mt, "he": ht, "react": react, "foul": foul, "speed": float(me.get("speed", 0.0)), "rival": rival["name"]}
