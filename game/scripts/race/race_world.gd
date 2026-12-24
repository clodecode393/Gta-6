class_name RaceWorld
extends Node3D
## Motorsport in the world: the autodrome is put up step by step when the player comes near and taken away when he is
## far; races, time trials, duels and tests run here from the entry fee to the results. For a race the weather of the
## round is made, streets are closed, and afterwards everything and everybody is back where it was.

const NEAR := 850.0
const FAR := 1050.0

var world: GameWorld
var gen: WorldGen
var lights: Array = []            # the start lamps on the gantry
var tree: Array = []              # the lamps of the drag races
var board: Label3D
var crowds: Array = []
var sprays: GPUParticles3D
var _roll: VehicleAI
var ev: RaceEvent                 # the running race
var test: TestGround
var hud: RaceHud
var busy := false
var last := {}                    # what the last race ended with (panel, tests)
var fast := false                 # tests: no fades, no waiting for the results to be read
var _col: StaticCollider
var _kits: Array = []             # {kit, col}
var _step := 0
var _cars := {}
var _car_cols: Array = []
var _staff: Array = []
var _lamps_on := false
var _t := 0.0
var _slow := 0.0
var _crowd := -1.0
var _bulbs: Array = []            # those of the running race (the city start has its own)
var _city := {}                   # the closed streets: {kit, col, ramps}
var _sky := {}
var _board_t := 0.0
var _team_sig := ""
var _ground: Node3D
var _lift := 0.0

func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen
	Motorsport.reset()
	Motorsport.ensure_works()
	_col = w.builder.new_collider(self)
	_ground = AutodromeBuild.ground(_col)
	add_child(_ground)
	test = TestGround.new()
	test.rw = self
	hud = RaceHud.new()
	hud.rw = self
	w.hud.root.add_child(hud)
	w.hud.root.move_child(hud, 0)
	Game.day_passed.connect(_new_day)

func _exit_tree() -> void:
	Signals.race = false
	if world != null and world.traffic != null:
		world.traffic.closed = false
	_free(_col)
	_col = null
	_drop()
	_open_streets()

func _new_day(_d: int) -> void:
	Motorsport.daily()

func _free(c: Variant) -> void:
	if c != null:
		(c as StaticCollider).free_all()
		if world != null and world.builder != null:
			world.builder.colliders.erase(c)

# ------------------------------------------------------------------ the place
func built() -> bool:
	return _step >= AutodromeBuild.STEPS.size()

static func dist_to(p: Vector3) -> float:
	var r := Autodrome.BOUNDS
	return Vector2(maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0), maxf(maxf(r.position.y - p.z, p.z - r.end.y), 0.0)).length()

func _build_step() -> void:
	var f := String(AutodromeBuild.STEPS[_step])
	_step += 1
	var col := world.builder.new_collider(self)
	var kit := BuildKit.new(Transform3D.IDENTITY, col)
	Callable(AutodromeBuild, f).call(kit, self)
	add_child(kit.finish({"_circuit": 900.0, "_barriers_gp": 800.0, "_barriers_link": 700.0}.get(f, 1500.0)))
	for q in kit.points:
		world.life.add_point("ad_" + String(q["id"]), q["pos"], float(q["r"]), q["text"], q["act"], q["on"])
		(world.life.points.back() as Dictionary)["car"] = true
	_kits.append({"kit": kit, "col": col})

## seen from an aeroplane the asphalt lies three centimetres above the sand: too little for the depth buffer, it
## flickers. The higher the camera, the higher everything is drawn (nobody can tell from up there).
func _raise() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var h := clampf((cam.global_position.y - Autodrome.Y - 14.0) * 0.003, 0.0, 0.9)
	if absf(h - _lift) < 0.004 and not (h == 0.0 and _lift > 0.0):
		return
	_lift = h
	_ground.position.y = h
	for k in _kits:
		if is_instance_valid((k["kit"] as BuildKit).root):
			(k["kit"] as BuildKit).root.position.y = h

func build_now() -> void:
	while not built():
		_build_step()
	_team_sig = _sig()
	_crowd = -1.0

func _drop() -> void:
	for k in _kits:
		for q in (k["kit"] as BuildKit).points:
			if world.life:
				world.life.remove_point("ad_" + String(q["id"]))
		_free(k["col"])
		if is_instance_valid((k["kit"] as BuildKit).root):
			(k["kit"] as BuildKit).root.queue_free()
	_kits.clear()
	for c in _car_cols:
		_free(c)
	_car_cols.clear()
	_cars.clear()
	for p in _staff:
		if is_instance_valid(p) and world.peds != null and is_instance_valid(world.peds):
			world.peds.recycle(p)
	_staff.clear()
	lights.clear()
	tree.clear()
	crowds.clear()
	board = null
	sprays = null
	_lamps_on = false
	_step = 0

func _sig() -> String:
	return JSON.stringify([Motorsport.team_name(), Motorsport.team_color().to_html(), Motorsport.team_cars()])

func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	test.frame(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	if world.interactions.inside != null:
		return
	_raise()
	var p := world.map_pos()
	var d := dist_to(p)
	if d < NEAR or (ev != null and Autodrome.has_track(ev.track.id)):
		if not built():
			_build_step()
			if built():
				_team_sig = _sig()
				_crowd = -1.0
			return
	elif d > FAR and _step > 0:
		_drop()
		return
	if _step == 0:
		_slow_tick(p)
		return
	_cars_step(p)
	if built():
		_people(p, d)
		_board_t -= 0.1
		if _board_t <= 0.0:
			_board_t = 0.5
			_board_text()
	_slow_tick(p)

func _slow_tick(p: Vector3) -> void:
	_slow -= 0.1
	if _slow > 0.0:
		return
	_slow = 2.0
	Motorsport.back_home()
	if built() and not busy and _team_sig != _sig() and p.distance_to(Vector3(-3720, 4, 1455)) > 30.0:
		_drop()          # the team has a new name or other cars: its boxes look different

func _physics_process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	if ev != null:
		ev.tick(delta)
	test.tick(delta)
	var pl := world.player
	if pl == null or pl.vehicle == null:
		return
	var v := pl.vehicle
	if v.kind == "car" and Autodrome.BOUNDS.has_point(Vector2(v.global_position.x, v.global_position.z)):
		v.loose = _gravel(v)
	elif v.loose != 1.0:
		v.loose = 1.0

## beside the asphalt it is deep gravel in the corners and sand elsewhere: 1 firm … 0.55 gravel
var _gi := -1
func _gravel(v: Vehicle) -> float:
	var p := v.global_position
	if p.z < 1490.0:
		return 0.66 if Autodrome.DIRT.has_point(Vector2(p.x, p.z)) else 1.0
	var t := Autodrome.track("gp")
	_gi = t.find(p, _gi)
	var sd := t.side(p, _gi)
	var over := absf(sd) - t.half[_gi]
	if over < 1.6:
		return 1.0
	var s := Autodrome.track("short")
	var j := s.find(p)
	if absf(s.side(p, j)) < s.half[j] + 1.6:
		return 1.0
	return 0.58 if absf(t.bend[_gi]) > 0.0065 and signf(sd) != signf(t.bend[_gi]) and over < 20.4 else 0.8

# ------------------------------------------------------------------ cars, people, lamps, crowd
func _want_cars() -> Array:
	var out: Array = []
	for k in _kits:
		for c in (k["kit"] as BuildKit).cars:
			out.append(c)
	var i := 0
	for id in Motorsport.team_cars():
		var v: Variant = world.spawner.owned_spawned.get(id)
		if is_instance_valid(v) or busy:
			i += 1
			continue       # (the car is out in the world)
		out.append({"pos": Vector3(Autodrome.box_x(i), Autodrome.Y + 0.08, 1455.5), "yaw": PI, "rec": Game.get_owned_vehicle(id), "key": "team%d" % id})
		i += 1
	return out

func _cars_step(p: Vector3) -> void:
	if p.distance_to(Vector3(-3720, 4, 1420)) > 260.0 or not built():
		return
	var keep := {}
	for c in _want_cars():
		var key := String(c["key"])
		keep[key] = true
		if _cars.has(key):
			continue
		var n := EmpireWorld.car_node(c["rec"], true)
		n.position = c["pos"]
		n.rotation.y = float(c["yaw"])
		add_child(n)
		var col := world.builder.new_collider(self)
		var sz: Vector3 = VehicleCatalog.build(String(c["rec"]["model"]))["size"]
		col.add_box(Transform3D(Basis(Vector3.UP, float(c["yaw"])), (c["pos"] as Vector3) + Vector3(0, sz.y * 0.5 + 0.1, 0)), sz)
		_cars[key] = {"node": n, "col": col}
		_car_cols.append(col)
		return
	for k in _cars.keys():
		if not keep.has(k):
			(_cars[k]["node"] as Node).queue_free()
			_car_cols.erase(_cars[k]["col"])
			_free(_cars[k]["col"])
			_cars.erase(k)

func _people(p: Vector3, d: float) -> void:
	var lamps := d < 90.0
	if lamps != _lamps_on:
		_lamps_on = lamps
		for k in _kits:
			for l: OmniLight3D in (k["kit"] as BuildKit).lamps:
				l.visible = lamps
	if is_instance_valid(sprays):
		sprays.emitting = p.distance_to(sprays.global_position) < 230.0
	var near := p.distance_to(Vector3(-3700, 4, 1390)) < 200.0
	if near and _staff.is_empty():
		for k in _kits:
			for q in (k["kit"] as BuildKit).people:
				_staff.append(world.empire.put_person(Transform3D.IDENTITY, q))
		for m in int(Motorsport.team().get("mech", 0)):
			_staff.append(world.empire.put_person(Transform3D.IDENTITY, {"pos": Vector3(-3795.0 + m * 8.0, Autodrome.Y + 0.06, 1449.5), "yaw": PI, "anim": "idle", "role": "mech", "key": "tm%d" % m}))
	elif not near and not _staff.is_empty():
		for q in _staff:
			if is_instance_valid(q) and (q as Ped).mission_tag == "staff":
				world.peds.recycle(q)
		_staff.clear()
	var racing := ev != null and Autodrome.has_track(ev.track.id) and ev.kind() != "practice"
	var want := (1.0 if racing else 0.12) * (0.35 if Settings.ped_count() < 12 else 1.0) * (0.3 if Game.is_night() and not racing else 1.0)
	if want != _crowd:
		_crowd = want
		for c in crowds:
			if is_instance_valid(c):
				var mm := (c as MultiMeshInstance3D).multimesh
				mm.visible_instance_count = int(mm.instance_count * want)

func _board_text() -> void:
	if not is_instance_valid(board):
		return
	var t := ""
	if ev != null and Autodrome.has_track(ev.track.id) and not ev.cars.is_empty():
		var lead: Dictionary = ev.cars[0]
		t = "КРУГ %d/%d" % [clampi(int(lead["lap"]), 1, ev.laps), ev.laps] if ev.kind() == "race" else String(Motorsport.KINDS[ev.kind()][0]).to_upper()
		for e in ev.cars.slice(0, 8):
			t += "\n%d  %s" % [e["pos"], short_name(e)]
	else:
		t = "РЕКОРДЫ КРУГА"
		for c: String in Motorsport.CLASS_ORDER:
			t += "\n%s  %s" % [Motorsport.class_name_of(c), Motorsport.time_text(Motorsport.best("gp", c))]
		t += "\n\n" + Game.time_string()
	if board.text != t:
		board.text = t

func short_name(e: Dictionary) -> String:
	if String(e["name"]) == "":
		return "ВЫ"
	return String(e.get("show", e["name"]))

# ------------------------------------------------------------------ what AutodromeBuild asks for
func box_color(k: int) -> Color:
	if k < 4 and Motorsport.has_team():
		return Motorsport.team_color()
	return Color(String(Motorsport.TEAMS[(k / 2) % Motorsport.TEAMS.size()][1]))

func box_name(k: int) -> String:
	if k < 4:
		return Motorsport.team_name() if Motorsport.has_team() else "СВОБОДНЫЙ БОКС"
	return String(Motorsport.TEAMS[(k / 2) % Motorsport.TEAMS.size()][0]).to_upper()

func track_text() -> String:
	return "Выехать на трассу" if ev == null and not busy else ""

func track_menu() -> void:
	panel("races")

func team_text() -> String:
	if busy:
		return ""
	return "Боксы команды «%s»" % Motorsport.team_name() if Motorsport.has_team() else "Свободные боксы: основать гоночную команду"

func team_menu() -> void:
	panel("team")

func strip_menu() -> void:
	panel("strip")

func eat() -> void:
	if world.player.vehicle != null:
		world.hud.notify("Выйдите из машины: еду в окно не подают.", 2.5)
		return
	if not Game.spend(18, "Бургер и кофе"):
		return
	world.player.play_emote("eat", 2.5)
	Progress.visit("ate", "autodrome")
	world.hud.notify("Горячий бургер: +%d здоровья" % Game.heal(35.0), 2.5)

func panel(tab := "races") -> void:
	if busy:
		return
	RacePanel.open(world, tab)

# ------------------------------------------------------------------ lamps
func set_lights(n: int, green: bool) -> void:
	var all := lights + (_city.get("bulbs", []) as Array)
	for i in all.size():
		var k := i % 5
		AutodromeBuild.bulb_set(all[i], Color(0.1, 1.0, 0.25) if green else (Color(1.0, 0.06, 0.04) if k < n else Color(0.16, 0.03, 0.03)))
	hud.lamps = -1 if green else n

## the drag tree: 1…3 yellow, 4 the last yellow, 5 green, -1 red (moved too early)
func set_tree(n: int) -> void:
	for i in tree.size():
		var row := i / 2
		var c := Color(0.12, 0.1, 0.05)
		if row < 3 and n > row and n <= 4:
			c = Color(1.0, 0.72, 0.1)
		elif row == 3 and n == 5:
			c = Color(0.1, 1.0, 0.25)
		elif row == 4 and n == -1:
			c = Color(1.0, 0.06, 0.04)
		AutodromeBuild.bulb_set(tree[i], c)
	hud.tree = n

# ------------------------------------------------------------------ the weather of the race
func _make_weather(w: String) -> void:
	var s := world.sky
	if w == "":
		# today's weather, but it stays as it is until the finish: with rain coming on half-way everybody was on the
		# wrong tyres and off the road. If it rains already, the road is properly wet from the start
		_sky = {"next": s.next_change}
		s.next_change = 999.0
		if s.weather in ["rain", "heavy_rain", "storm"]:
			s.wetness = maxf(s.wetness, 0.75 if s.weather == "rain" else 1.0)
		return
	_sky = {"weather": s.weather, "cur": s.cur.duplicate(), "wet": s.wetness, "snow": s.snow_cover, "next": s.next_change}
	s.set_weather(w, true)
	s.next_change = 999.0
	match w:
		"rain": s.wetness = 0.75
		"heavy_rain", "storm": s.wetness = 1.0
		"snow", "blizzard":
			s.snow_cover = 0.75
			s.wetness = 0.0
		_:
			s.wetness = 0.0
			s.snow_cover = 0.0

func _old_weather() -> void:
	if _sky.is_empty():
		return
	var s := world.sky
	if not _sky.has("weather"):
		s.next_change = float(_sky["next"])
		_sky = {}
		return
	s.set_weather(String(_sky["weather"]), true)
	s.cur = _sky["cur"]
	s.wetness = float(_sky["wet"])
	s.snow_cover = float(_sky["snow"])
	s.next_change = float(_sky["next"])
	_sky = {}

# ------------------------------------------------------------------ closed streets
## no traffic, nobody crosses, barriers across the side streets, a start gate; ramps and road works are cleared away
func _close_streets(t: RaceLine) -> void:
	Signals.race = true
	world.traffic.closed = true
	if world.life.city != null:
		var evs: CityEvents = (world.life.city as CityLife).events
		for e in evs.list.duplicate():
			evs._end(e)
	var away := _clear_way(t)
	var col := world.builder.new_collider(self)
	var kit := BuildKit.new(Transform3D.IDENTITY, col)
	var ramps: Array = []
	for r: StaticBody3D in world.activities.ramps:
		var i := t.find(r.global_position)
		if absf(t.side(r.global_position, i)) < 16.0 and t.c[i].distance_to(r.global_position) < 30.0:
			ramps.append(r)
			r.visible = false
			r.collision_layer = 0
	var bulbs: Array = []
	for e in gen.home_edges:
		if not gen.live_edge(e):
			continue
		var ed: Dictionary = gen.edges[e]
		for nd: int in [ed["a"], ed["b"]]:
			var n := gen.nodes[nd]
			var i := t.find(n)
			if Vector2(t.c[i].x - n.x, t.c[i].z - n.z).length() > 16.0 or absf(t.c[i].y - n.y) > 4.0:
				continue
			var dir := gen.edge_dir(e, nd)
			var q := n + dir * (gen.node_radius(nd) + 26.0)
			var j := t.find(q)
			if absf(t.side(q, j)) < t.half[j] + 9.0:
				continue          # (this street belongs to the track)
			_block(kit, n + dir * (gen.node_radius(nd) + 7.0), dir, float(ed["width"]), t, i)
	# the gate over the start line
	var y := t.yaw(0)
	var g := t.c[0] + t.fwd(0) * 13.0
	var w := t.half[0] + 1.6
	var fr := Transform3D(Basis(Vector3.UP, y), g)
	for sd: float in [-1.0, 1.0]:
		kit.box_t(fr * Transform3D(Basis(), Vector3(sd * w, 3.3, 0)), Vector3(0.5, 6.6, 0.5), Color(0.24, 0.26, 0.3), true)
	kit.box_t(fr * Transform3D(Basis(), Vector3(0, 6.7, 0)), Vector3(w * 2.0 + 1.0, 1.3, 0.7), Color(0.1, 0.12, 0.18))
	kit.text("СТАРТ • ФИНИШ", fr * Vector3(0, 6.7, 0.4), 0.95, Color.WHITE, y, 400.0, true, w * 1.9)
	for k in 5:
		bulbs.append(AutodromeBuild._bulb(kit, fr * Vector3((k - 2) * 1.0, 5.7, 0.2), 0.32))
	var mb := kit.mb("matte")
	for a in 2:
		for b in int(t.half[0] * 2.0):
			mb.col = Color(0.93, 0.93, 0.92) if (a + b) % 2 == 0 else Color(0.06, 0.06, 0.07)
			var o := t.c[0] - t.rt[0] * (t.half[0] - b) + t.fwd(0) * (a - 1) * 0.9 + Vector3(0, 0.05, 0)
			mb.add_quad(o, o + t.rt[0], o + t.rt[0] + t.fwd(0) * 0.9, o + t.fwd(0) * 0.9, Vector3.UP)
	add_child(kit.finish(900.0))
	_city = {"kit": kit, "col": col, "ramps": ramps, "bulbs": bulbs, "away": away}

## tows away what stands on the track: strangers' cars for good, the player's and other people's until it is over
func _clear_way(t: RaceLine) -> Array:
	var sp := world.spawner
	sp.race_way = t
	for k in sp.parked.keys():
		if is_instance_valid(sp.parked[k]) and sp.on_race((sp.parked[k] as Vehicle).global_position):
			(sp.parked[k] as Vehicle).queue_free()
			sp.parked.erase(k)
	var away: Array = []
	for n in world.find_children("*", "RigidBody3D", true, false):
		if n is Vehicle and not n.is_queued_for_deletion() and n != world.player.vehicle and (n as Vehicle).collision_layer != 0 and sp.on_race((n as Vehicle).global_position):
			var v: Vehicle = n
			away.append([v, v.global_transform, v.collision_layer, v.freeze])
			v.visible = false
			v.collision_layer = 0
			v.freeze = true
	return away

func _block(kit: BuildKit, at: Vector3, dir: Vector3, width: float, t: RaceLine, i: int) -> void:
	var y := gen.surface_at(at.x, at.z)
	var side := Vector3(-dir.z, 0, dir.x)
	var yaw := atan2(dir.x, dir.z)
	var n := int((width + 3.0) / 1.6)
	for k in n:
		var p := at + side * ((k - (n - 1) * 0.5) * 1.6)
		p.y = maxf(y, gen.surface_at(p.x, p.z))
		kit.box_t(Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.45, 0)), Vector3(1.56, 0.9, 0.5), Color(0.85, 0.12, 0.1) if k % 2 == 0 else Color(0.93, 0.93, 0.92))
	kit.col.add_box(Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, y + 0.9, at.z)), Vector3(n * 1.6, 2.6, 0.6))
	# straight ahead the road is closed: arrows show where it goes on
	var come := t.fwd(t._ix(i - 8))
	if dir.dot(come) > 0.8:
		var turn := t.fwd(t._ix(i + 8)).dot(t.rt[t._ix(i - 8)])
		if absf(turn) > 0.5:
			var bt := Transform3D(Basis(Vector3.UP, yaw + PI), Vector3(at.x, y, at.z) - dir * 0.4)
			kit.box_t(bt.translated_local(Vector3(0, 2.0, 0)), Vector3(minf(width, 9.0), 1.6, 0.12), Color(0.85, 0.12, 0.1))
			kit.text("› › › ›" if turn > 0.0 else "‹ ‹ ‹ ‹", Vector3(at.x, y + 2.05, at.z) - dir * 0.52, 2.4, Color.WHITE, yaw + PI, 260.0, true)

func _open_streets() -> void:
	Signals.race = false
	if world != null and world.traffic != null and is_instance_valid(world.traffic):
		world.traffic.closed = false
	world.spawner.race_way = null
	if _city.is_empty():
		return
	for q in _city["away"]:
		if is_instance_valid(q[0]):
			var v: Vehicle = q[0]
			v.global_transform = q[1]
			v.visible = true
			v.collision_layer = q[2]
			v.freeze = q[3]
	for r in _city["ramps"]:
		if is_instance_valid(r):
			(r as StaticBody3D).visible = true
			(r as StaticBody3D).collision_layer = Layers.WORLD
	_free(_city["col"])
	if is_instance_valid((_city["kit"] as BuildKit).root):
		(_city["kit"] as BuildKit).root.queue_free()
	_city = {}

# ------------------------------------------------------------------ which car
## what the player could race in: [{key, name, ix, ok, why}]; key: an id, "now" the car he sits in, "hire"
func cars_for(cls: String) -> Array:
	var out: Array = []
	var pl := world.player
	var here := -1
	if pl.vehicle != null and pl.vehicle.kind == "car" and Motorsport.can_race(pl.vehicle.model_id):
		var v := pl.vehicle
		here = v.owned_id
		var ix := Motorsport.index(v.model_id, v.upgrades)
		out.append({"key": "now", "name": String(v.spec["name"]), "ix": ix, "ok": Motorsport.fits(cls, ix), "model": v.model_id, "up": v.upgrades})
	for r in Game.owned_vehicles:
		if int(r["id"]) == here or not Motorsport.can_race(String(r["model"])):
			continue
		var ix2 := Motorsport.index(String(r["model"]), r.get("upgrades", {}))
		out.append({"key": int(r["id"]), "name": CarMarket.title(r), "ix": ix2, "ok": Motorsport.fits(cls, ix2), "model": r["model"], "up": r.get("upgrades", {})})
	# those that suit the class best first
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["ix"]) > int(b["ix"]) if bool(a["ok"]) == bool(b["ok"]) else bool(a["ok"]))
	Motorsport.ensure_works()
	var hm := String(Motorsport.CLASSES[cls][4])
	out.append({"key": "hire", "name": "Прокат: " + String(VehicleCatalog.spec(hm)["name"]), "ix": Motorsport.index(hm), "ok": true, "model": hm, "up": {}, "price": int(Motorsport.CLASSES[cls][5])})
	return out

func can_go() -> String:
	if busy:
		return "Гонка уже идёт."
	if world.missions.active != null:
		return "Сначала закончите миссию."
	if world.jobs.active() or world.activities.job != "" or world.activities._race_running or (world.life.fun != null and world.life.fun.busy()):
		return "Сначала закончите то, что начали."
	if Game.wanted > 0:
		return "Вас ищет полиция: к старту не допустят."
	if world.player.dead or world.respawning or Law.jailed():
		return "Сейчас не получится."
	if world.interactions.inside != null or world.player.train_car != null:
		return "Выйдите на улицу."
	if world.fuel and not world.fuel.debt.is_empty():
		return "Сначала оплатите топливо."
	return ""

# ------------------------------------------------------------------ a race from the fee to the results
func go(cfg: Dictionary, key: Variant, quali := false) -> Dictionary:
	var e := can_go()
	var cls := String(cfg["cls"])
	var c := {}
	for q in cars_for(cls):
		if str(q["key"]) == str(key):
			c = q
	if e == "" and (c.is_empty() or not bool(c["ok"])):
		e = "Эта машина не подходит для класса «%s»." % Motorsport.class_name_of(cls)
	var fee := int(cfg.get("fee", 0)) + (int(c.get("price", 0)) if not bool(cfg.get("free_hire", false)) else 0)
	if e == "" and not Game.can_afford(fee):
		e = "Нужно $%s: взнос и прокат." % Life.fmt(fee)
	if e != "":
		world.hud.notify(e, 3.5, Color(1, 0.6, 0.5))
		return {"error": e}
	if fee > 0:
		Game.charge(fee, "Взнос: " + Motorsport.title(cfg))
	busy = true
	var pl := world.player
	var m := Mission.new()
	m.id = "race"
	m.title = Motorsport.title(cfg)
	m.world = world
	m.mm = world.missions
	world.missions.active = m
	world.missions.suppress_police = true
	world.hud.close_all()
	var was := pl.vehicle
	var back := {"pos": pl.global_position, "yaw": pl.yaw, "veh": was, "xf": was.global_transform if was != null else Transform3D()}
	pl.input_enabled = false
	await _fade(1.0, 0.35)
	if not is_instance_valid(self) or not is_inside_tree():
		return {}
	var res := {}
	if not m.failed:
		_make_weather(String(cfg.get("weather", "")))
		var t := Motorsport.track(String(cfg["track"]))
		if Autodrome.has_track(t.id):
			build_now()
		else:
			_close_streets(t)
		var g := t.grid(0)
		world.teleport(g[0], float(g[1]))
		var car := _bring_car(m, key, c, g, back)
		ev = RaceEvent.make(world, self, cfg)
		ev.m = m
		if bool(cfg.get("champ", false)):
			ev.rivals = Motorsport.rivals_of_season(int(c["ix"]))
		else:
			ev.rivals = Motorsport.field(cls, int(cfg.get("rivals", 0)), int(cfg.get("seed", 1)), -1, int(c["ix"]))
		res = await _run(m, car, quali, t)
	if not is_instance_valid(self) or not is_inside_tree():
		return {}
	return await _after(m, cfg, res, back, key)

func _fade(a: float, secs: float) -> void:
	if fast:
		await get_tree().process_frame
		return
	await world.hud.fade(a, secs)

## the car on the grid with the player in it
func _bring_car(m: Mission, key: Variant, c: Dictionary, g: Array, back: Dictionary) -> Vehicle:
	var pl := world.player
	var car: Vehicle
	if str(key) == "now":
		car = pl.vehicle
	else:
		if pl.vehicle != null:
			pl.exit_vehicle(true)
			if is_instance_valid(back["veh"]):
				(back["veh"] as Vehicle).global_transform = back["xf"]
				(back["veh"] as Vehicle).linear_velocity = Vector3.ZERO
		if str(key) == "hire":
			car = m.spawn_vehicle(String(c["model"]), (g[0] as Vector3) + Vector3(0, 0.6, 0), float(g[1]), Color(0.95, 0.72, 0.1))
			back["hired"] = car
			car.apply_upgrades(Motorsport.weather_parts(car.model_id, world.sky.wetness, world.sky.snow_cover))
		else:
			var old: Variant = world.spawner.owned_spawned.get(int(key))
			if is_instance_valid(old):
				back["own_xf"] = (old as Vehicle).global_transform
			else:
				back["own_away"] = true
			car = world.spawner.spawn_owned(int(key), (g[0] as Vector3) + Vector3(0, 0.6, 0), float(g[1]))
			back["own"] = car
		pl.enter_vehicle(car)
	RaceEvent.place_car(car, g)
	car.fuel_l = car.tank_l             # (the marshals fill it up; the fee pays for it)
	car.health = maxf(car.health, car.max_health * 0.6)
	return car

func _run(m: Mission, car: Vehicle, quali: bool, t: RaceLine) -> Dictionary:
	var kind := ev.kind()
	hud.show_for(ev)
	if kind == "drag":
		return await _tournament(m, car)
	if kind in ["trial", "practice"]:
		ev.line_up(car, [])
		await _fade(0.0, 0.4)
		if kind == "practice":
			await ev.practice()
			return {"best": float(ev.me.get("best", 0.0)), "practice": true}
		return await ev.time_trial()
	var place := -1
	if quali:
		var q := await _qualify(m, car, t)
		if q.is_empty():
			return {}
		place = int(q["place"])
		await _fade(1.0, 0.3)
	var mate := Motorsport.lineup_mate(String(ev.cfg["cls"]), car.owned_id) if bool(ev.cfg.get("champ", false)) else {}
	ev.cars = []
	ev.line_up(car, ev.rivals, mate, place)
	await _fade(0.0, 0.4)
	return await ev.race()

## one flying lap for the place on the grid; the others' times come from what their cars can do
func _qualify(m: Mission, car: Vehicle, t: RaceLine) -> Dictionary:
	var q := RaceEvent.make(world, self, {"kind": "trial", "cls": ev.cfg["cls"], "track": t.id, "laps": 1, "quali": true})
	q.m = m
	var race := ev
	ev = q
	hud.show_for(q)
	q.line_up(car, [])
	await _fade(0.0, 0.4)
	var r := await q.time_trial()
	ev = race
	hud.show_for(race)
	if r.is_empty():
		return {}
	var place := 0
	var rows: Array = []
	for f in race.rivals:
		var x := Motorsport.quali_time(f, t, world.sky.wetness, world.sky.snow_cover, int(race.cfg.get("seed", 1)))
		rows.append([f["name"], x])
		if float(r["best"]) <= 0.0 or x < float(r["best"]):
			place += 1
	world.hud.big_message("КВАЛИФИКАЦИЯ: %d-Е МЕСТО" % (place + 1), Color(1, 0.9, 0.5), 2.5)
	if not await m.wait(0.1 if fast else 2.0):
		return {}
	return {"place": place, "rows": rows, "best": r["best"]}

## eight cars, three duels
func _tournament(m: Mission, car: Vehicle) -> Dictionary:
	var dist := float(ev.cfg.get("dist", 402.3))
	var riv := Motorsport.drag_rivals(String(ev.cfg["cls"]), car.model_id, car.upgrades, dist, int(ev.cfg.get("seed", 1)))
	var rounds: Array = []
	for k in riv.size():
		world.hud.set_objective("%s: %s • %s" % [["Четвертьфинал", "Полуфинал", "Финал"][mini(k + 3 - riv.size(), 2)], riv[k]["name"], VehicleCatalog.spec(String(riv[k]["model"]))["name"]])
		if k > 0:
			await _fade(1.0, 0.25)
		await _fade(0.0, 0.3)
		var d := await ev.duel(car, riv[k], dist)
		if d.is_empty():
			return {}
		rounds.append(d)
		if bool(d["foul"]):
			world.hud.big_message("ФАЛЬСТАРТ", Color(1, 0.35, 0.3), 2.5)
		else:
			world.hud.big_message("%s  %.2f с" % ["ПОБЕДА!" if d["won"] else "ПРОИГРЫШ", float(d["me"])], Color(0.4, 1, 0.5) if d["won"] else Color(1, 0.6, 0.4), 2.5)
		if not await m.wait(0.2 if fast else 2.6):
			return {}
		if not bool(d["won"]):
			return {"place": [5, 3, 2][mini(k, 2)], "total": 8, "best": 0.0, "rounds": rounds, "order": []}
	return {"place": 1, "total": 8, "best": 0.0, "rounds": rounds, "order": []}

## results, money, points; and everything back to where it was
func _after(m: Mission, cfg: Dictionary, res: Dictionary, back: Dictionary, _key: Variant) -> Dictionary:
	var pl := world.player
	var e := ev
	var kind := e.kind() if e != null else ""
	var out := res.duplicate()
	var ok := not res.is_empty() and not m.failed
	out["ok"] = ok
	out["cfg"] = cfg
	out["pay"] = []
	if ok and e != null:
		out["cars"] = e.cars.map(func(x: Dictionary) -> Dictionary: return {"name": x["name"], "show": x.get("show", ""), "team": x["team"], "best": x["best"], "done": x["done"], "out": x["out"], "part": clampf(float(x["prog"]) / maxf(e.track.length * e.laps, 1.0), 0.0, 1.0), "model": (x["v"] as Vehicle).model_id if is_instance_valid(x["v"]) else String(x.get("model", ""))})
		match kind:
			"race", "elim", "drag":
				out["pay"] = Motorsport.settle(cfg, int(res["place"]), int(res["total"]), float(res["best"]), String(cfg.get("id", "")) != "")
				if bool(cfg.get("champ", false)):
					out["season"] = Motorsport.round_done(res["order"], String(e.fastest["name"]))
			"trial":
				out["pay"] = Motorsport.settle_trial(cfg, int(res["medal"]), float(res["best"]))
		var place := int(res.get("place", 0))
		if place == 1 or int(res.get("medal", 0)) == 3:
			world.hud.big_message("ПОБЕДА!", Color(0.3, 1.0, 0.4), 3.0)
			Audio.play("mission_pass", -2.0)
		elif place > 1:
			world.hud.big_message("%d-Е МЕСТО" % place, Color(1, 0.8, 0.4), 3.0)
			Audio.play("notify", -4.0)
	elif not ok:
		world.hud.big_message("ЗАЕЗД ПРЕРВАН", Color(1, 0.4, 0.4), 3.0)
		if m.fail_reason != "":
			world.hud.notify(m.fail_reason, 4.0, Color(1, 0.6, 0.6))
	last = out
	var gone := world.respawning or pl.dead
	if not fast and not gone:
		await get_tree().create_timer(2.2 if ok and kind != "practice" else 1.0).timeout
		if not is_inside_tree():
			return out
		gone = world.respawning or pl.dead
		if not gone:
			await _fade(1.0, 0.35)
	pl.autopilot = Callable()
	hud.hide_all()
	m.done = true
	# (hospital or police station: the cars go only when he is out of them)
	var wait := 0.0
	while gone and (world.respawning or pl.dead) and wait < 30.0:
		await get_tree().process_frame
		if not is_inside_tree():
			return out
		wait += get_process_delta_time()
	if gone and pl.vehicle != null:
		pl.exit_vehicle(true)
	# back to where it began
	var hired: Variant = back.get("hired")
	if not gone:
		if not back.get("veh") is Vehicle or not is_instance_valid(back["veh"]) or pl.vehicle != back["veh"]:
			if pl.vehicle != null:
				pl.exit_vehicle(true)
			world.teleport(back["pos"], float(back["yaw"]))
	_put_away(back)
	if not gone and is_instance_valid(back.get("veh")) and (back["veh"] as Vehicle).health > 0.0:
		var v: Vehicle = back["veh"]
		world.teleport((back["xf"] as Transform3D).origin, float(back["yaw"]))
		v.global_transform = back["xf"]
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		if pl.vehicle == null:
			pl.enter_vehicle(v)
	ev = null
	m.cleanup()
	if is_instance_valid(hired):
		(hired as Vehicle).queue_free()
	world.missions.active = null
	world.missions.suppress_police = false
	_old_weather()
	_open_streets()
	busy = false
	if not gone:
		pl.input_enabled = not world.hud.menu_open()
		await _fade(0.0, 0.4)
		if ok and not fast and is_inside_tree() and kind != "practice" and can_go() == "":
			RacePanel.results(world, out)
	return out

## the player's own car that raced: patched up by the team's mechanics, back in its garage or where it stood
func _put_away(back: Dictionary) -> void:
	var own: Variant = back.get("own")
	var car: Variant = own if is_instance_valid(own) else back.get("veh")
	if is_instance_valid(car) and (car as Vehicle).health > 0.0 and Motorsport.has_team():
		var v: Vehicle = car
		v.health = minf(v.max_health, v.health + (v.max_health - v.health) * [0.0, 0.4, 0.7, 1.0][int(Motorsport.team()["mech"])])
	if not is_instance_valid(own):
		return
	var o: Vehicle = own
	world.spawner.save_owned_state()
	if back.has("own_xf") and o.health > 0.0:
		o.global_transform = back["own_xf"]
		o.linear_velocity = Vector3.ZERO
		o.angular_velocity = Vector3.ZERO
	else:
		world.spawner.owned_spawned.erase(o.owned_id)
		o.queue_free()

## a lap of a player's car was completed
func lap_of_player(e: RaceEvent, t: float, ok: bool) -> void:
	hud.lap(t, ok)
	if not ok or bool(e.cfg.get("quali", false)):
		return
	var v: Vehicle = e.me["v"]
	if Motorsport.lap_done(e.track.id, Motorsport.class_of(Motorsport.index(v.model_id, v.upgrades)), t, String(v.spec["name"])):
		world.hud.notify("Новый рекорд трассы в вашем классе: " + Motorsport.time_text(t), 4.0, Color(0.5, 1, 0.6))
		Audio.play("checkpoint", -3.0)

## after the flag the car rolls on by itself
func roll_out(e: RaceEvent) -> void:
	var v: Vehicle = e.me["v"]
	if not is_instance_valid(v) or world.player.vehicle != v:
		return
	var ai: VehicleAI = Late.of("RaceAI").new()
	ai.field = e.cars
	ai.me = e.me
	ai.start(e.track, v)
	ai.top = 24.0
	_roll = ai                       # (a Callable alone does not keep him alive)
	world.player.autopilot = ai.update
