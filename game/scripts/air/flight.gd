class_name AirFlight
extends Node
## The player's flight, from the step through the door to the step into the hall of the other airport. The aeroplane
## really goes the whole way (AirPath): pushed back, taxiing, take-off, over the sea, landing, up to the gate. In it one
## sits, walks about when the belt signs are off, eats, looks out, sees the map of the flight, sleeps. One may also be
## at the destination at once. Views: from the seat, in the cabin, the aeroplane from outside.

const CREW := "Бортпроводник"
const CAPT := "Командир"
const COL := Color(0.75, 0.9, 1.0)

var aw: AirWorld
var world: GameWorld
var pl: Player
var t: Dictionary                # the ticket
var type := ""
var node: Airliner
var cabin: Cabin
var way: AirPath
var x := -1.0                    # seconds since the push-back (-1: still boarding)
var arrived := false
var ph := AirPath.DOCKED
var seated := false
var lying := false
var local := Vector3.ZERO
var face := 0.0
var cam := 0                     # 0 eyes, 1 cabin, 2 outside
var dep := 0.0                   # the clock when it leaves
var fed := 0                     # meals had
var served := false
var _said := {}
var _arr_t := 0.0
var _stand_t := 0.0
var _near_t := 0.0
var _walk_v := 0.0
var _over := false
var _wait_t := 0.0
var _busy := false
var _bump := 0.0
var _bump_at := -1.0
var _snd: AudioStreamPlayer3D
var _wind: AudioStreamPlayer3D
var _crew: Array = []            # {h, z, x, y, goal, act}
var _cart: Node3D
var _cart_z := 0.0
var _cart_on := false
var _scr: AirScreen
var _screen := false
var _v := 0.0

func begin(a: AirWorld, ticket: Dictionary, plane: Airliner) -> void:
	aw = a
	world = a.world
	pl = world.player
	t = ticket
	node = plane
	type = t["type"]
	process_priority = -5            # (after AirWorld, before the camera of the player)
	node.global_transform = AirPath.parked(aw.port(t["from"]).a, t["g0"], type)
	node.set_door(1.0)
	node.set_gear(1.0)
	node.spin = 0.0
	way = AirPath.whole(aw.port(t["from"]).a, t["g0"], aw.port(t["to"]).a, t["g1"], type, world.gen)
	dep = maxf(float(t["t0"]) + Air.late_of(t), Air.now() + 0.06)
	cabin = node.cabin_on(Air.by_key(t["key"]))
	cabin.fill(0.35)
	_snd = Audio.make_emitter(node, "engine_plane", -14.0, 160.0)
	_wind = Audio.make_emitter(node, "amb_wind", -40.0, 160.0)
	local = cabin.door_pos()
	face = -PI * 0.5
	pl.board_train(node, local)
	pl.ride = self
	pl.yaw = wrapf(pl.yaw - node.global_rotation.y, -PI, PI)
	pl.body.visible = true
	pl.weapon_node.visible = false
	cam = 0
	_people()
	_place()
	say(CREW, {"eco": "Добро пожаловать на борт! Место %s — дальше по проходу.", "biz": "Здравствуйте! Бизнес-класс, место %s. Позвольте вашу куртку.", "first": "Добро пожаловать! Ваша каюта %s готова. Шампанское или сок?"}[t["cls"]] % t["seat"], 6.0)
	world.hud.notify("Ваше место: %s. Подойдите к нему и сядьте. [%s] — вид" % [t["seat"], Settings.binding_text("camera_toggle")], 7.0, COL)

func _exit_tree() -> void:
	if _scr != null and is_instance_valid(_scr):
		_scr.queue_free()

func say(who: String, text: String, secs := 6.0) -> void:
	world.hud.subtitle(who, text, COL, secs)

func chime() -> void:
	Audio.play("beep_high", -10.0)

func once(k: String) -> bool:
	if _said.has(k):
		return false
	_said[k] = true
	return true

## the gate where a bridge should be at the aeroplane now
func at_gate() -> String:
	if x < 0.0 and Air.now() < dep - 0.01:
		return "%s:%d" % [t["from"], int(t["g0"])]
	return "%s:%d" % [t["to"], int(t["g1"])] if arrived else ""

## where a game saved during the flight begins again
func save_place() -> Vector3:
	if x < 0.0:
		var o := aw.port(t["from"])
		return o.fr * Vector3(Air.gate_x(t["from"], t["g0"]) - 15.0, AirPort.F1 + 0.1, 86.8)
	return aw.port(t["to"]).arrival_spot().origin

# ------------------------------------------------------------------ belts
## the signs are lit
func belts() -> bool:
	if x < 0.0:
		return false
	if arrived:
		return false
	if ph == AirPath.CLIMB:
		return x < way.begin(AirPath.CLIMB) + 22.0
	if ph == AirPath.CRUISE:
		return _bump > 0.0
	if ph == AirPath.DESCENT:
		return x > signs_on()
	return true

## the signs are lit again some time before the landing
func signs_on() -> float:
	return maxf(way.begin(AirPath.BRAKE) - 38.0, way.begin(AirPath.DESCENT) + 5.0)

func airborne() -> bool:
	return ph in [AirPath.CLIMB, AirPath.CRUISE, AirPath.DESCENT]

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if _over:
		return
	if pl.ride != self or pl.train_car != node:
		_gone()
		return
	if x < 0.0:
		_boarding(delta)
	elif not arrived:
		_fly(delta)
	else:
		_docked(delta)
	if _over:
		return
	_step(delta)
	_place()
	_crew_step(delta)
	_near_t -= delta
	if _near_t <= 0.0:
		_near_t = 0.5
		cabin.draw_near(local, 5 if Settings.is_lowend() else 9)
		cabin._lamp.position = local + Vector3(0, 1.9, 0)
	_sound()

func _boarding(delta: float) -> void:
	var left := (dep - Air.now()) * 120.0
	if Game.paused_time:
		_wait_t += delta
		left = 25.0 - _wait_t if seated else 60.0
	cabin.fill(clampf(1.0 - left / 90.0, 0.35, 1.0))
	if left < 14.0 and once("doors"):
		chime()
		say(CREW, "Посадка заканчивается. Пожалуйста, займите свои места и пристегните ремни.")
	if left > 0.0:
		return
	if not seated:
		# they do not leave with somebody in the aisle, yet not for ever
		if once("sit"):
			_stand_t = 0.0
			say(CREW, "Мы ждём только вас. Пожалуйста, сядьте на место %s." % t["seat"])
		_stand_t += delta
		if _stand_t < 30.0:
			return
		sit()
	depart()

## the doors shut, the flight begins; how late it is goes into the timetable
func depart() -> void:
	if x >= 0.0:
		return
	cabin.fill(1.0)
	x = 0.0
	t["state"] = "flying"
	var l := Air.now() - float(t["t0"])
	if l > Air.late_of(t) + 0.02:
		(Air.st()["late"] as Dictionary)[t["key"]] = snappedf(l, 0.01)
	cabin.open_bins.visible = false
	cabin.shut_bins.visible = true
	chime()
	say(CREW, "Двери закрыты. Уберите столики, поднимите спинки кресел и пристегните ремни. Летим в %s, в пути %s." % [Lang.t(Air.PORT_NAME[t["to"]]), _mins(way.total)], 8.0)

func _mins(s: float) -> String:
	return "%d мин" % maxi(int(round(s / 60.0)), 1)

func _fly(delta: float) -> void:
	x += delta
	if node.door > 0.0:
		node.set_door(node.door - delta * 0.4)
		x = minf(x, 0.5)
	node.spin = move_toward(node.spin, 1.0, delta * 0.12)
	var q := way.at(x)
	node.global_transform = q["xf"]
	_v = q["v"]
	var was := ph
	ph = q["ph"]
	var y := (q["xf"] as Transform3D).origin.y - WorldGen.CITY_Y
	node.set_gear(clampf((95.0 if ph != AirPath.DESCENT else 260.0) - y, 0.0, 45.0) / 45.0)
	if ph != was:
		_phase()
	if ph == AirPath.TAXI and x > way.begin(AirPath.TAXI) + 6.0 and once("safety"):
		say(CREW, "Аварийные выходы — в начале, над крыльями и в хвосте салона. Спасательный жилет — под креслом.", 7.0)
		for c: Dictionary in _crew:
			(c["h"] as Humanoid).play("wave", 0.2)
	if ph == AirPath.CLIMB and x > way.begin(AirPath.CLIMB) + 22.0 and once("belts_off"):
		chime()
		say(CREW, "Табло «Пристегните ремни» погасло. Можно ходить по салону. Скоро начнём обслуживание.")
	if ph == AirPath.CRUISE:
		if once("captain"):
			var min_ := (way.begin(AirPath.DESCENT) - x)
			say(CAPT, "Говорит командир. Летим на высоте %d м, скорость %d км/ч. До снижения %s, в %s сейчас %s." % [int(y), int(_v * 3.6), _mins(min_), Lang.t(Air.PORT_NAME[t["to"]]), PhoneData.time_text(Game.time_hours)], 8.0)
			var w: String = world.sky.weather
			if w in ["rain", "heavy_rain", "storm", "cloudy", "blizzard"] or absi(hash(t["key"])) % 3 == 0:
				_bump_at = lerpf(x, way.begin(AirPath.DESCENT), 0.7)
		if _bump_at > 0.0 and x > _bump_at and once("bump"):
			_bump = 11.0
			chime()
			say(CAPT, "Проходим зону турбулентности. Пожалуйста, вернитесь на места.")
		_bump = maxf(_bump - delta, 0.0)
	else:
		_bump = 0.0
	if airborne() and not served and x > way.begin(AirPath.CLIMB) + 26.0:
		if belts() and x > signs_on():
			_cart_away()
		elif not belts():
			_cart_step(delta)
	if ph == AirPath.DESCENT and x > signs_on() and once("belts_on"):
		chime()
		say(CREW, "Скоро посадка. Вернитесь на места, пристегните ремни, поднимите спинки и шторки иллюминаторов.", 7.0)
		if lying:
			recline()
	if belts() and not seated:
		_stand_t += delta
		if once("stand%d" % ph):
			_stand_t = 0.0
			say(CREW, "Горит табло «Пристегните ремни». Пожалуйста, вернитесь на своё место.")
		if _stand_t > 22.0:
			sit()
	if ph in [AirPath.DESCENT, AirPath.BRAKE] and not world.isle.ready(String(t["to"])):
		var a: Transform3D = aw.port(t["to"]).fr
		if a.origin.distance_to(node.global_position) < 3000.0:
			world.isle.ensure(a.origin)
	if x >= way.total - 0.02:
		_land()

func _phase() -> void:
	match ph:
		AirPath.TAXI:
			chime()
		AirPath.ROLL:
			chime()
			say(CAPT, "Экипажу приготовиться к взлёту.", 4.0)
		AirPath.CLIMB:
			if lying:
				lying = false
		AirPath.DESCENT:
			say(CAPT, "Начинаем снижение. Посадка в %s — через %s." % [Lang.t(Air.PORT_NAME[t["to"]]), _mins(way.begin(AirPath.BRAKE) - x)])
		AirPath.BRAKE:
			pl._shake = maxf(pl._shake, 0.35)
			Audio.play("tire_screech" if Audio.sounds.has("tire_screech") else "land", -10.0)
		AirPath.TAXI_IN:
			chime()
			say(CREW, "Добро пожаловать в %s! Местное время %s. Оставайтесь на местах, пока самолёт не остановится." % [Lang.t(Air.PORT_NAME[t["to"]]), PhoneData.time_text(Game.time_hours)], 7.0)

func _land() -> void:
	arrived = true
	ph = AirPath.DOCKED
	x = way.total
	_v = 0.0
	node.global_transform = AirPath.parked(aw.port(t["to"]).a, t["g1"], type)
	node.set_gear(1.0)
	_arr_t = 0.0
	# (the timetable goes by the clock: nobody is there before the time of arrival)
	var due := float(t["t1"]) + Air.late_of(t)
	if Air.now() < due:
		Game.skip_hours(minf(due - Air.now(), 16.0))
	world.isle.ensure(node.global_position)
	aw.port(t["to"]).ensure()
	Air.done(t)
	chime()
	say(CREW, "Самолёт остановился. Спасибо, что летели с «%s»! Не забывайте вещи на полках." % Air.LINES[t["al"]]["name"], 6.0)
	cabin.open_bins.visible = true
	cabin.shut_bins.visible = false
	Progress.add_xp(120, "life")

func _docked(delta: float) -> void:
	_arr_t += delta
	node.spin = move_toward(node.spin, 0.0, delta * 0.2)
	if _arr_t > 5.0:
		node.set_door(node.door + delta * 0.5)
	cabin.fill(clampf(1.0 - (_arr_t - 8.0) / 45.0, 0.02, 1.0))
	if _arr_t > 7.0 and once("out"):
		world.hud.notify("Можно выходить: дверь впереди слева", 5.0, COL)

## he is no longer in the aeroplane (teleport, death, a car from the cheat window)
func _gone() -> void:
	_over = true
	if x >= 0.0 and not arrived:
		_lost()
	_finish(arrived)

func _lost() -> void:
	Air.done(t)

func _finish(whole: bool) -> void:
	_over = true
	pl.weapon_node.visible = true
	pl._update_weapon_mesh()
	for c: Dictionary in _crew:
		if is_instance_valid(c["h"]):
			(c["h"] as Node).queue_free()
	_crew.clear()
	if is_instance_valid(_cart):
		_cart.queue_free()
	if is_instance_valid(node):
		node.cabin_off()
		_snd.queue_free()
		_wind.queue_free()
	_give_back(whole)
	queue_free()

func _give_back(whole: bool) -> void:
	aw.finished(t, node, whole)

## out through the door
func leave() -> void:
	if _over or node.door < 0.9:
		return
	var id := String(t["to"] if arrived else t["from"])
	var g := int(t["g1"] if arrived else t["g0"])
	var o := aw.port(id)
	o.ensure()
	aw.dock(id, g, type)
	var d := AirWorld.door_at(Air.gate_x(id, g), type)
	pl.leave_train(o.fr * (d + Vector3(-1.35, 0.06, 0)), node.global_rotation.y + pl.yaw)
	if arrived:
		world.hud.notify("%s. Багаж — внизу, в зале прилёта." % Air.PORT_NAME[id] if int(t.get("bags", 0)) > 0 else "%s. Выход в город — через зал прилёта." % Air.PORT_NAME[id], 6.0, COL)
		_finish(true)
	else:
		aw.expected = t["key"]
		_finish(false)

# ------------------------------------------------------------------ the player in the cabin
func sit() -> void:
	seated = true
	lying = false
	local = cabin.seat_xf(t["seat"]).origin + Vector3(0, Cabin.SIT_Y, -0.02)
	face = 0.0
	pl.yaw = 0.0
	pl.pitch = -0.05
	pl.body.play("sit", 0.2)
	if once("seated") and x < 0.0:
		world.hud.notify("Вы на месте. Нажмите [%s], чтобы открыть меню пассажира." % Settings.binding_text("interact"), 5.0, COL)

func stand() -> void:
	if belts():
		say(CREW, "Горит табло «Пристегните ремни». Пожалуйста, посидите.")
		return
	seated = false
	lying = false
	_stand_t = 0.0
	local = cabin.aisle_of(t["seat"])
	show_screen(false)

func _step(delta: float) -> void:
	if seated:
		pl.yaw = clampf(wrapf(pl.yaw, -PI, PI), -2.3, 2.3) if cam == 0 else wrapf(pl.yaw, -PI, PI)
		return
	var d := pl._input_dir() if cam != 2 and not world.hud.menu_open() else Vector2.ZERO
	var mv := Basis(Vector3.UP, pl.yaw) * Vector3(d.x, 0, d.y)
	_walk_v = lerpf(_walk_v, minf(mv.length(), 1.0) * (2.9 if Input.is_action_pressed("sprint") else 1.7), clampf(delta * 8.0, 0.0, 1.0))
	if mv.length() > 0.05:
		mv = mv.normalized()
		face = lerp_angle(face, atan2(-mv.x, -mv.z), clampf(delta * 10.0, 0.0, 1.0))
		local = cabin.walk(local, mv * _walk_v * delta)
		if node.door > 0.9 and mv.x < -0.4 and at_door() and local.x < cabin.door_pos().x - 0.2:
			leave()
			return
	pl.body.play("walk" if _walk_v > 0.3 else "idle", 0.15, clampf(_walk_v / 1.5, 0.6, 1.7) if _walk_v > 0.3 else 1.0)

func at_door() -> bool:
	var d := cabin.door_pos()
	return absf(local.z - d.z) < 0.75 and absf(local.y - d.y) < 0.6 and local.x < 0.4

func _place() -> void:
	if _over:
		return
	var b := Basis(Vector3.UP, face)
	pl.global_transform = node.global_transform * Transform3D(b, local)
	pl.train_local = local

func next_camera() -> void:
	cam = (cam + 1) % 3
	pl.yaw = 0.0 if cam != 2 else 2.4
	pl.pitch = -0.05 if cam == 0 else -0.18
	world.hud.notify(["Вид: из кресла" if seated else "Вид: своими глазами", "Вид: в салоне", "Вид: самолёт снаружи"][cam], 1.8, COL)

## called by the player instead of his own camera
func camera(_delta: float) -> void:
	if _over:
		return
	var up := Vector3(0, 1.16 if seated else 1.6, 0)
	if lying:
		up = Vector3(0, 0.95, 0.35)
	var piv := local + up
	var rot := Basis(Vector3.UP, pl.yaw)
	var len := 0.0
	if cam == 1:
		piv = local + Vector3(0, 1.45 if seated else 1.6, 0)
		var dir := rot * Basis(Vector3.RIGHT, pl.pitch) * Vector3(0, 0, 1)
		while len < 2.6 and _inside(piv + dir * (len + 0.35)):
			len += 0.1
	elif cam == 2:
		piv = Vector3(0, float(type_()["sill"]) + 1.0, 0)
		len = float(type_()["l"]) * 1.05
	pl.spring.collision_mask = 0
	pl.spring.position = Vector3.ZERO
	pl.spring.spring_length = len
	var g := node.global_transform
	# from outside the horizon stays level
	pl.cam_pivot.global_transform = Transform3D((g.basis if cam != 2 else Basis(Vector3.UP, g.basis.get_euler().y)) * rot, g * piv)
	pl.cam_pitch.rotation = Vector3(clampf(pl.pitch, -1.2, 0.9 if cam != 2 or node.global_position.y > 60.0 else 0.02), 0, 0)
	pl.camera.fov = float(Settings.g("fov"))
	if cam == 2:
		pl.camera.remove_meta("close")
	else:
		pl.camera.set_meta("close", true)
	pl.body.visible = cam != 0
	cabin.root.visible = cam != 2       # (from outside the galleys would show through the nose)
	if _bump > 0.0:
		pl._shake = maxf(pl._shake, 0.12)
	elif ph == AirPath.ROLL or ph == AirPath.BRAKE:
		pl._shake = maxf(pl._shake, 0.05)

func type_() -> Dictionary:
	return Air.TYPES[type]

func _inside(p: Vector3) -> bool:
	var hw := float(type_()["w"]) * 0.41
	return absf(p.x) < hw and p.y > local.y + 0.25 and p.y < local.y + 2.02 and p.z > -node.ln + float(type_()["d1"]) - 1.6 and p.z < -node.ln + float(type_()["l"]) * 0.8

func _sound() -> void:
	var out := cam == 2
	_snd.position = Vector3(0, 2.0, 0) if out else local
	_wind.position = _snd.position
	if node.spin > 0.02 and not _snd.playing:
		_snd.playing = true
		_wind.playing = true
	elif node.spin <= 0.02 and _snd.playing:
		_snd.playing = false
		_wind.playing = false
	var k: float = {AirPath.ROLL: 1.0, AirPath.CLIMB: 0.85, AirPath.CRUISE: 0.6, AirPath.BRAKE: 0.8}.get(ph, 0.35)
	_snd.pitch_scale = lerpf(_snd.pitch_scale, 0.4 + 0.35 * k, 0.03)
	_snd.volume_db = lerpf(_snd.volume_db, (-4.0 if out else -15.0) + 5.0 * k, 0.05)
	_wind.volume_db = lerpf(_wind.volume_db, -38.0 + 24.0 * clampf(_v / 200.0, 0.0, 1.0), 0.05)

# ------------------------------------------------------------------ the crew
func _people() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(t["key"])
	var li: Dictionary = Air.LINES[t["al"]]
	var d := cabin.door_pos()
	var lane := cabin.aisle_of(t["seat"])
	for i in 3:
		var h := Humanoid.new()
		var fem := i != 1
		var look := Humanoid.random_look(r, 1.0 if fem else 0.0)
		look.merge({"shirt": li["tail"], "pants": Color("1c1d24"), "sleeves": 2, "legs": 1, "hat": false}, true)
		h.set_look(look)
		cabin.root.add_child(h)
		var c := {"h": h, "p": Vector3(float(type_()["w"]) * 0.42 - 0.75, d.y, d.z + 0.2), "face": PI * 0.5, "goal": Vector3.INF, "act": "idle"}
		if i == 1:
			for dz: float in [4.0, 2.5, -2.5, -1.4]:
				c["p"] = lane + Vector3(0, 0, dz)
				if cabin.floor_at(c["p"], lane.y) > -900.0:
					break
			c["face"] = 0.0
		elif i == 2:
			c["p"] = Vector3(-0.35, d.y, d.z - 1.3)
			c["face"] = -PI * 0.5
		c["home"] = c["p"]
		h.position = c["p"]
		h.rotation.y = c["face"]
		h.play("idle", 0.0)
		_crew.append(c)

func _crew_step(delta: float) -> void:
	for i in _crew.size():
		var c: Dictionary = _crew[i]
		var h: Humanoid = c["h"]
		var goal: Vector3 = c["goal"]
		# while everybody must sit, they are in the galley in front
		if belts() and i == 1 and goal == Vector3.INF and x >= 0.0 and ph != AirPath.PUSH and ph != AirPath.TAXI:
			h.visible = false
		else:
			h.visible = true
		if goal != Vector3.INF:
			var p: Vector3 = c["p"]
			var step := (goal - p).limit_length(delta * 1.1)
			c["p"] = p + step
			if step.length() > 0.0001:
				h.rotation.y = lerp_angle(h.rotation.y, atan2(-step.x, -step.z), clampf(delta * 6.0, 0.0, 1.0))
				h.play("walk", 0.2, 0.8)
			if (goal - (c["p"] as Vector3)).length() < 0.03:
				c["goal"] = Vector3.INF
				h.play("idle", 0.2)
			h.position = c["p"]
			cabin.root.force_update_transform()

# ------------------------------------------------------------------ the trolley
static var _cart_mesh: ArrayMesh

func _cart_step(delta: float) -> void:
	var lane := cabin.aisle_of(t["seat"])
	if not _cart_on:
		_cart_on = true
		if _cart_mesh == null:
			var mb := MeshBuilder.new()
			mb.col = Color(0.75, 0.77, 0.8)
			mb.add_box(Vector3(-0.15, 0.1, -0.4), Vector3(0.15, 1.0, 0.4), true)
			mb.col = Color(0.3, 0.32, 0.36)
			mb.add_box(Vector3(-0.17, 1.0, -0.42), Vector3(0.17, 1.03, 0.42), true)
			for k in 6:
				mb.col = [Color(0.95, 0.5, 0.15), Color(0.5, 0.75, 0.95), Color(0.85, 0.2, 0.2)][k % 3]
				mb.add_box(Vector3(-0.1 + 0.12 * (k % 2), 1.03, -0.3 + 0.11 * k), Vector3(-0.03 + 0.12 * (k % 2), 1.22, -0.23 + 0.11 * k), true)
			_cart_mesh = mb.commit(null, Cabin.material())
		_cart = Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = _cart_mesh
		_cart.add_child(mi)
		cabin.root.add_child(_cart)
		_cart_z = _front(lane)
		(_crew[1]["h"] as Humanoid).play("walk", 0.2, 0.7)
		say(CREW, "Дамы и господа, начинаем обслуживание: напитки и еда.")
	var stop := lane.z - 0.55
	var c: Dictionary = _crew[1]
	if _cart_z < stop:
		_cart_z = minf(_cart_z + delta * (1.1 if stop - _cart_z > 7.0 else 0.5), stop)
	elif not _said.has("offer"):
		_said["offer"] = true
		(c["h"] as Humanoid).play("idle", 0.2)
		if not seated or world.hud.menu_open() or _busy:
			say(CREW, "Ваш обед? Нажмите [%s], когда будете на месте." % Settings.binding_text("interact"))
		else:
			food()
		_wait_t = 0.0
	else:
		_wait_t += delta
		if _wait_t > 16.0:
			_cart_away()
			return
	if not is_instance_valid(_cart):
		return
	_cart.position = Vector3(lane.x, lane.y, _cart_z)
	c["p"] = Vector3(lane.x, lane.y, _cart_z - 0.75)
	c["goal"] = Vector3.INF
	(c["h"] as Humanoid).position = c["p"]
	(c["h"] as Humanoid).rotation.y = PI

func _front(lane: Vector3) -> float:
	var z := lane.z
	while cabin.floor_at(Vector3(lane.x, lane.y, z - 0.3), lane.y) > -900.0 and lane.z - z < 14.0:
		z -= 0.3
	return z

func _cart_away() -> void:
	served = true
	if _cart_on and is_instance_valid(_cart):
		_cart.queue_free()
		_crew[1]["goal"] = _crew[1]["home"]

# ------------------------------------------------------------------ what one can do
const FOOD := {
	"eco": [["Вода", 0, 5], ["Апельсиновый сок", 0, 8], ["Кофе", 0, 8], ["Курица с рисом", 0, 30], ["Паста с сыром", 0, 30], ["Плитка шоколада", 3, 10]],
	"biz": [["Свежевыжатый сок", 0, 10], ["Капучино", 0, 10], ["Салат с креветками", 0, 25], ["Стейк с овощами", 0, 55], ["Лосось на гриле", 0, 55], ["Чизкейк", 0, 20]],
	"first": [["Чай из коллекции шефа", 0, 12], ["Игристое без алкоголя", 0, 12], ["Икра и блины", 0, 40], ["Вагю с трюфелем", 0, 90], ["Лобстер", 0, 90], ["Десерт «Закат над океаном»", 0, 35]],
}

func food() -> void:
	var items := []
	for f: Array in FOOD[t["cls"]]:
		var meal := int(f[2]) >= 25
		if meal and fed >= {"eco": 1, "biz": 2, "first": 9}[t["cls"]]:
			continue
		items.append({"text": String(f[0]), "price": int(f[1]), "act": func() -> void:
			if int(f[1]) > 0 and not Game.spend(int(f[1]), "Самолёт: " + String(f[0])):
				world.hud.notify("Не хватает денег", 2.0)
				return
			world.hud.close_menu()
			fed += int(meal)
			world.hud.notify("%s: +%d здоровья" % [f[0], Game.heal(float(f[2]))], 3.0, Color(0.6, 1.0, 0.7))
			_eat()})
	items.append({"text": "Спасибо, ничего не нужно", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu({"eco": "Обед в эконом-классе", "biz": "Меню бизнес-класса", "first": "Меню шеф-повара"}[t["cls"]], items)

func _eat() -> void:
	if not served:
		_cart_away()
	if cam == 1:
		pl.body.play("eat", 0.2)
		await get_tree().create_timer(3.0).timeout
		if not _over and seated:
			pl.body.play("sit", 0.3)

func own_near() -> bool:
	return cabin.aisle_of(t["seat"]).distance_to(local) < 0.95

func prompt() -> Dictionary:
	if _over or _busy:
		return {}
	if seated:
		return {"text": "Меню пассажира", "action": "life", "cb": menu}
	if node.door > 0.9 and at_door():
		return {"text": "Выйти в аэропорт" if arrived else "Выйти из самолёта", "action": "life", "cb": leave}
	if own_near():
		return {"text": "Сесть на своё место %s" % t["seat"], "action": "life", "cb": sit}
	if x < 0.0 or arrived:
		return {"text": "Меню пассажира", "action": "life", "cb": menu}
	for b: Array in cabin.plan["blocks"]:
		var y := cabin.shape.sill if int(b[4]) == 0 else Cabin.up_y(cabin.spec)
		var r := Rect2(minf(b[0], b[1]), b[2], absf(float(b[1]) - float(b[0])), float(b[3]) - float(b[2])).grow(0.75)
		if String(b[5]) in ["wc", "galley"] and absf(y - local.y) < 0.6 and r.has_point(Vector2(local.x, local.z)):
			if String(b[5]) == "wc":
				return {"text": "Умыться", "action": "life", "cb": wash}
			return {"text": "Попросить что-нибудь на кухне", "action": "life", "cb": food}
	for c: Dictionary in _crew:
		if (c["p"] as Vector3).distance_to(local) < 1.3 and (c["h"] as Node3D).visible:
			return {"text": "Поговорить с бортпроводником", "action": "life", "cb": talk}
	return {"text": "Меню пассажира", "action": "life", "cb": menu}

func wash() -> void:
	Audio.play("splash" if Audio.sounds.has("splash") else "pickup", -10.0)
	world.hud.notify("Вы умылись: +%d здоровья" % Game.heal(6.0), 2.5, Color(0.6, 1.0, 0.7))

func talk() -> void:
	var li: Dictionary = Air.LINES[t["al"]]
	var sp := type_()
	var lines := ["«%s» — %s." % [li["name"], Lang.t(String(li["text"]))], "Мы летим на %s. %s." % [sp["name"], Lang.t(String(sp["text"]))], "На борту %d мест, сегодня занято %d." % [Air.seat_list(type).size(), cabin.pax.size() + 1],
		"До прилёта в %s — %s." % [Lang.t(Air.PORT_NAME[t["to"]]), _mins(way.total - maxf(x, 0.0))]]
	say(CREW, lines[_said.get("talk", 0) % lines.size()])
	_said["talk"] = int(_said.get("talk", 0)) + 1

## what one can do in the seat
func menu() -> void:
	if _busy:
		return
	var items := []
	var shut := func(act: Callable) -> Callable:
		return func() -> void:
			world.hud.close_menu()
			act.call()
	if arrived:
		items.append({"text": "Встать и выйти" if seated else "К выходу", "act": shut.call(_out)})
	elif seated:
		items.append({"text": "Встать", "disabled": belts(), "act": shut.call(stand)})
	else:
		items.append({"text": "Вернуться на место %s" % t["seat"], "act": shut.call(sit)})
	items.append({"text": "Вид: %s" % ["в салоне", "самолёт снаружи", "из кресла"][cam], "act": shut.call(next_camera)})
	if x < 0.0:
		if seated:
			items.append({"text": "Готов к вылету (не ждать)", "act": shut.call(hurry)})
		items.append({"text": "Выйти из самолёта", "act": shut.call(leave)})
	elif not arrived:
		items.append({"text": "Экран: выключить" if _screen else "Экран: карта полёта", "act": shut.call(show_screen.bind(not _screen))})
		if seated:
			items.append({"text": "Еда и напитки", "disabled": belts() and _bump <= 0.0, "act": shut.call(food)})
			if t["cls"] != "eco":
				items.append({"text": "Поднять спинку" if lying else ("Разложить кровать" if t["cls"] == "first" else "Разложить кресло"), "disabled": belts(), "act": shut.call(recline)})
		if x < signs_on() - 20.0:
			items.append({"text": "Спать до посадки", "act": shut.call(skip_to.bind(false))})
		items.append({"text": "Пропустить полёт", "act": shut.call(skip_to.bind(true))})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("%s, место %s" % [t["no"], t["seat"]], items)

func _out() -> void:
	if node.door < 0.9:
		node.set_door(1.0)
	leave()

func recline() -> void:
	lying = not lying
	pl.body.play("lie" if lying else "sit", 0.4)

func show_screen(on: bool) -> void:
	_screen = on
	if on and _scr == null:
		_scr = AirScreen.new()
		_scr.flight = self
		world.hud.root.add_child(_scr)
	if _scr != null:
		_scr.visible = on

## no more waiting at the gate
func hurry() -> void:
	if x >= 0.0 or _busy:
		return
	_busy = true
	await world.hud.fade(1.0, 0.5)
	if not _over:
		if Air.now() < dep and not Game.paused_time:
			Game.skip_hours(dep - Air.now())
		cabin.fill(1.0)
		depart()
	await world.hud.fade(0.0, 0.5)
	_busy = false

## sleep until the descent, or be there at once
func skip_to(end: bool) -> void:
	if x < 0.0 or arrived or _busy:
		return
	_busy = true
	if not seated:
		sit()
	await world.hud.fade(1.0, 0.8)
	if not _over:
		var to := way.total - 0.05 if end else maxf(signs_on() - 3.0, x)
		if not Game.paused_time:
			Game.skip_hours((to - x) / 120.0)
		Game.heal(20.0 if not end else 0.0)
		x = to
		served = true
		_cart_away()
		node.set_door(0.0)
		node.spin = 1.0
		_place()
		if end:
			world.isle.ensure(aw.port(t["to"]).fr.origin)
			_fly(0.06)
			_place()
			world.builder.force_load(node.global_position)
			world.streamer.force_load(node.global_position)
		await get_tree().create_timer(0.4).timeout
	await world.hud.fade(0.0, 0.8)
	_busy = false
