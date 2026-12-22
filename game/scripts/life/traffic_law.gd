class_name TrafficLaw
extends Node3D
## Traffic rules for the player: speed and red-light cameras on poles at the big junctions, patrols that see an
## offence and make a traffic stop (pull over: a fine; drive away: wanted), a suspended licence, debtors.

const CAM_COUNT := 26
const CAM_R := 34.0

var world: GameWorld
var cams: Array = []            # {pos, node, limit}
var stop := {}                  # running traffic stop: {car, t, what, sum, points, slow}
var _t := 0.0
var _cool := 0.0
var _speed_t := 0.0
var _node := -1                 # the junction the car is about to enter
var _axis := 0
var _was_red := false
var flash: OmniLight3D

func setup(w: GameWorld) -> void:
	world = w
	_pick_cameras()
	_build_cameras()
	flash = OmniLight3D.new()
	flash.omni_range = 16.0
	flash.light_color = Color(1, 1, 1)
	flash.light_energy = 0.0
	flash.visible = false
	add_child(flash)

## limit of the road under a point (km/h)
func limit_at(p: Vector3) -> float:
	var rp := world.gen.nearest_road_point(p)
	if int(rp[0]) < 0 or Vector2((rp[2] as Vector3).x - p.x, (rp[2] as Vector3).z - p.z).length() > 16.0:
		return 0.0
	match int(world.gen.edges[int(rp[0])]["type"]):
		WorldGen.RT.HIGHWAY: return Law.LIMIT_HIGHWAY
		WorldGen.RT.AVENUE, WorldGen.RT.COUNTRY: return Law.LIMIT_AVENUE
	return Law.LIMIT_CITY

func _pick_cameras() -> void:
	var gen := world.gen
	var rng := RandomNumberGenerator.new()
	rng.seed = 77123
	var list := []
	for n in gen.nodes.size():
		if gen.node_signal[n] == 1:
			var w := 0.0
			for e in gen.node_edges[n]:
				if gen.live_edge(e) and not gen.edges[e]["tunnel"] and not gen.edges[e]["bridge"]:
					w = maxf(w, float(gen.edges[e]["width"]))
			if w >= 15.0:
				list.append([rng.randf() - w * 0.01, n])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for it in list:
		if cams.size() >= CAM_COUNT:
			break
		var p := gen.nodes[int(it[1])]
		if cams.any(func(c: Dictionary) -> bool: return (c["pos"] as Vector3).distance_to(p) < 330.0):
			continue
		cams.append({"pos": p, "node": int(it[1]), "limit": 0.0})

func _build_cameras() -> void:
	if cams.is_empty():
		return
	var mb := MeshBuilder.new()
	mb.col = Color(0.35, 0.37, 0.4)
	mb.add_cylinder(Vector3(0, 0, 0), Vector3(0, 5.6, 0), 0.09, 0.07, 8)
	mb.add_box(Vector3(-0.05, 5.45, -1.4), Vector3(0.05, 5.55, 0.0), false)
	mb.col = Color(0.9, 0.75, 0.15)
	mb.add_box(Vector3(-0.2, 5.15, -1.75), Vector3(0.2, 5.5, -1.2), false)
	mb.col = Color(0.05, 0.05, 0.07)
	mb.add_box(Vector3(-0.12, 5.22, -1.79), Vector3(0.12, 5.42, -1.75), false)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	mm.instance_count = cams.size()
	for i in cams.size():
		var p: Vector3 = cams[i]["pos"]
		var r := world.gen.node_radius(int(cams[i]["node"])) + 1.6
		var q := Vector3(p.x + r, 0, p.z + r)
		q.y = world.gen.height_at(q.x, q.z) + 0.1
		cams[i]["pole"] = q
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * 0.25), q))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 0.0
	add_child(mi)

func _exempt() -> bool:
	# on a mission, chased, or on duty with the siren on: other rules apply
	if world.missions.active != null or Game.wanted > 0 or world.respawning or not bool(Law.st()["cams"]):
		return true
	if world.activities._race_running or (world.life != null and world.life.fun != null and world.life.fun.busy()):
		return true
	var v := world.player.vehicle
	return v == null or not v.kind in ["car", "bike"] or String(v.spec.get("cls", "")) == "bicycle" or (v.siren_on and world.jobs.active())

func _physics_process(delta: float) -> void:
	if world == null or not world.ready_done or world.interactions.inside != null:
		return
	if flash.visible:
		flash.light_energy = maxf(0.0, flash.light_energy - delta * 60.0)
		flash.visible = flash.light_energy > 0.01
	_cool -= delta
	if not stop.is_empty():
		_tick_stop(delta)
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.12
	if _exempt():
		_node = -1
		_speed_t = 0.0
		return
	var v := world.player.vehicle
	var p := v.global_position
	var kmh := absf(v.speed) * 3.6
	_red_light(v, p, kmh)
	if _cool > 0.0:
		return
	# --- speed
	var lim := limit_at(p)
	if lim <= 0.0 or kmh < lim + 25.0:
		_speed_t = 0.0
		if not Law.licensed() or Law.debtor():
			var pc := _patrol(p, 30.0)
			if pc != null and _cool <= 0.0:
				_begin_stop(pc, "управление без прав" if not Law.licensed() else "неоплаченные штрафы", 900 if not Law.licensed() else 150, 0)
		return
	_speed_t += 0.12
	var over := kmh - lim
	var sum := 60 if over < 45.0 else (140 if over < 90.0 else 320)
	var pts := 1 if over < 45.0 else (2 if over < 90.0 else 4)
	var what := "скорость %d км/ч при разрешённых %d" % [int(kmh), int(lim)]
	for c in cams:
		if (c["pos"] as Vector3).distance_squared_to(p) < CAM_R * CAM_R:
			_photo(c)
			Law.fine(what, sum, pts)
			_cool = 25.0
			return
	if _speed_t > 0.8:
		var car := _patrol(p, 55.0)
		if car != null:
			_begin_stop(car, what, int(sum * 1.5), pts)

func _photo(c: Dictionary) -> void:
	flash.global_position = (c.get("pole", c["pos"]) as Vector3) + Vector3(0, 5.4, 0)
	flash.visible = true
	flash.light_energy = 9.0
	Audio.play("camera" if Audio.has_sound("camera") else "beep_high", -8.0)

func _red_light(v: Vehicle, p: Vector3, kmh: float) -> void:
	var n := world.gen.nearest_node(p)
	if n < 0 or world.gen.node_signal[n] != 1:
		_node = -1
		return
	var np := world.gen.nodes[n]
	var d := Vector2(np.x - p.x, np.z - p.z).length()
	var r := world.gen.node_radius(n)
	if d > r + 14.0 or d < 1.0:
		if d > r + 14.0:
			_node = -1
		return
	var dir := v.linear_velocity
	dir.y = 0.0
	if d > r + 1.0:
		# still before the stop line: what does the light show this car?
		if dir.length() > 2.0 and dir.normalized().dot(Vector3(np.x - p.x, 0, np.z - p.z).normalized()) > 0.6:
			_node = n
			_axis = Signals.axis_of(dir)
			_was_red = Signals.state(n, _axis) == 0.0
	elif _node == n:
		# over the line
		_node = -1
		if _was_red and Signals.state(n, _axis) == 0.0 and kmh > 14.0 and _cool <= 0.0:
			for c in cams:
				if int(c["node"]) == n:
					_photo(c)
					Law.fine("проезд на красный свет", 120, 2)
					_cool = 25.0
					return
			var car := _patrol(p, 45.0)
			if car != null:
				_begin_stop(car, "проезд на красный свет", 180, 2)

## a police car of the ordinary traffic that can see this point
func _patrol(p: Vector3, r: float) -> Vehicle:
	for c in world.traffic.cars:
		var v: Variant = c["v"]
		if is_instance_valid(v) and (v as Vehicle).is_police and (v as Vehicle).global_position.distance_squared_to(p) < r * r:
			return v
	return null

# ------------------------------------------------------------------ the traffic stop
func _begin_stop(car: Vehicle, what: String, sum: int, points: int) -> void:
	world.police._activate_patrol(car)
	if car.ai:
		car.ai.aggressive = 0.2
		car.ai.desired = 40.0
	stop = {"car": car, "t": 0.0, "what": what, "sum": sum, "points": points, "slow": 0.0}
	world.hud.big_message("ОСТАНОВИТЕСЬ!", Color(0.4, 0.6, 1.0), 2.5)
	world.hud.notify("Патруль: «%s. Примите вправо и остановитесь!»" % what.capitalize(), 6.0, Color(0.6, 0.75, 1.0))
	Audio.play("wanted_up", -8.0)

func _tick_stop(delta: float) -> void:
	var car: Variant = stop["car"]
	stop["t"] = float(stop["t"]) + delta
	if not is_instance_valid(car) or Game.wanted > 0 or world.missions.active != null:
		_end_stop(false)      # it became something more serious (or the patrol is gone)
		return
	var pc := car as Vehicle
	var v := world.player.vehicle
	var p := world.player.global_position if v == null else v.global_position
	var d := pc.global_position.distance_to(p)
	var spd := 0.0 if v == null else absf(v.speed)
	if pc.ai:
		if d < 13.0 and spd < 4.0:
			pc.ai.goal = VehicleAI.Goal.STOP
		elif pc.ai.goal == VehicleAI.Goal.STOP and d > 20.0:
			pc.ai.set_pursue(v if v != null else world.player, 40.0)
	if spd < 1.5 and d < 45.0:
		stop["slow"] = float(stop["slow"]) + delta
		if float(stop["slow"]) > 2.5:
			_write_fine()
			return
	else:
		stop["slow"] = 0.0
	if float(stop["t"]) > 28.0 or (d > 190.0 and float(stop["t"]) > 6.0):
		world.hud.notify("Вы не остановились по требованию полиции!", 4.0, Color(1, 0.5, 0.4))
		_end_stop(false)
		world.police._raise(1)

func _write_fine() -> void:
	var sum := int(stop["sum"])
	if String(stop["what"]) == "неоплаченные штрафы":
		var left := Game.charge(Law.total(), "Долг по штрафам")
		if left > 0:
			Law.fines().clear()
			world.hud.notify("Патруль: «Денег нет? Тогда поедете с нами».", 4.0)
			Law.add_record("неуплата штрафов")
			_end_stop(true)
			world.busted()
			return
		Law.fines().clear()
		world.hud.notify("Патруль: «Долг погашен. Счастливого пути».", 4.0)
	elif Game.charge(sum, "Штраф: " + String(stop["what"])) > 0:
		Law.fine(String(stop["what"]), sum, int(stop["points"]))
		world.hud.notify("Патруль выписал штраф $%d. Оплатите его в телефоне («Город»)." % sum, 5.0)
	else:
		Law.st()["points"] = int(Law.st()["points"]) + int(stop["points"])
		Progress.count("fines")
		world.hud.notify("Патруль: «Штраф $%d оплачен на месте. Соблюдайте правила»." % sum, 5.0)
	_end_stop(true)

func _end_stop(leave: bool) -> void:
	var car: Variant = stop.get("car")
	stop = {}
	_cool = 40.0
	if leave and is_instance_valid(car) and (car as Vehicle).ai:
		var pc := car as Vehicle
		pc.siren_on = false
		pc.handbrake = false
		pc.ai.goal = VehicleAI.Goal.WANDER
		pc.ai.desired = 13.0
