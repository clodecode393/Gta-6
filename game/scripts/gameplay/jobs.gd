class_name Jobs
extends Node3D
## Professions. Every job starts at its own point in the Castillo district, gives the player a work
## vehicle and an endless stream of generated tasks (easy / medium / hard) with real mechanics:
## picking up & dropping passengers, carrying parcels to doors, loading cargo, roadside repairs,
## bus routes with stops, hot food, site work, towing, first aid, police calls, bin rounds, heli tours.
## Pay grows with difficulty, job level, speed, careful driving and streaks; J ends the shift.

const DEFS := {
	"taxi": {"name": "Таксист", "icon": "taxi", "color": Color(1.0, 0.85, 0.15), "vehicle": "taxi",
		"desc": "Подбирайте пассажиров и довозите их вовремя. Чаевые — за аккуратную езду."},
	"courier": {"name": "Курьер", "icon": "box", "color": Color(0.95, 0.5, 0.25), "vehicle": "courier",
		"desc": "Берите посылки из фургона и вручайте их у дверей адресатов."},
	"trucker": {"name": "Водитель грузовика", "icon": "truck", "color": Color(0.9, 0.35, 0.3), "vehicle": "hauler",
		"desc": "Погрузка на складе, доставка груза. Повреждения груза уменьшают оплату."},
	"mechanic": {"name": "Механик", "icon": "wrench", "color": Color(0.95, 0.75, 0.25), "vehicle": "farmer",
		"desc": "Выезжайте к сломанным машинам и чините их на месте (удерживайте E)."},
	"bus": {"name": "Водитель автобуса", "icon": "bus", "color": Color(0.35, 0.65, 1.0), "vehicle": "bus",
		"desc": "Проезжайте маршрут, останавливайтесь на остановках и забирайте пассажиров."},
	"food": {"name": "Доставка еды", "icon": "food", "color": Color(1.0, 0.6, 0.25), "vehicle": "skat",
		"desc": "Забирайте заказы в кафе «Гараж» и везите их горячими."},
	"builder": {"name": "Строитель", "icon": "hardhat", "color": Color(0.98, 0.8, 0.15), "vehicle": "farmer",
		"desc": "Работы на стройке (удерживайте E) и подвоз стройматериалов."},
	"tow": {"name": "Водитель эвакуатора", "icon": "hook", "color": Color(1.0, 0.6, 0.15), "vehicle": "tow",
		"desc": "Цепляйте сломанные и неправильно припаркованные машины и везите на площадку."},
	"paramedic": {"name": "Парамедик", "icon": "medical", "color": Color(1.0, 0.35, 0.35), "vehicle": "ambulance",
		"desc": "Оказывайте первую помощь и везите пациентов в больницу Святой Марии."},
	"fire": {"name": "Пожарный", "icon": "drop", "color": Color(1.0, 0.4, 0.25), "vehicle": "fire",
		"desc": "Выезжайте на вызовы: тушите из ствола или рукавом, вскрывайте машины, помогайте людям."},
	"doctor": {"name": "Врач", "icon": "medical", "color": Color(0.55, 0.95, 0.85), "vehicle": "vw_passat",
		"desc": "Вызовы на дом: осмотрите больного, узнайте болезнь по симптомам и назначьте лечение."},
	"police": {"name": "Полицейский", "icon": "police", "color": Color(0.35, 0.55, 1.0), "vehicle": "police",
		"desc": "Патрулирование, погони за нарушителями, задержание уличных воров."},
	"garbage": {"name": "Мусорщик", "icon": "trash", "color": Color(0.4, 0.85, 0.4), "vehicle": "garbage",
		"desc": "Объезжайте мусорные контейнеры по маршруту и сдайте мусор на базе."},
	"heli": {"name": "Пилот экскурсий", "icon": "heli", "color": Color(0.55, 0.85, 1.0), "vehicle": "kolibri",
		"desc": "Пролетите с туристами над достопримечательностями и аккуратно приземлитесь."},
	"rescue": {"name": "Спасатель", "icon": "medical", "color": Color(1.0, 0.55, 0.2), "vehicle": "h145",
		"desc": "Летите к попавшим в беду, зависните над ними, поднимите лебёдкой и доставьте на крышу больницы."},
}
const ORDER := ["taxi", "courier", "trucker", "mechanic", "bus", "food", "builder", "tow", "paramedic", "fire", "doctor", "police", "garbage", "heli", "rescue"]
const LEVELS := ["Стажёр", "Работник", "Опытный", "Профи", "Мастер"]
const LEVEL_AT := [0, 4, 10, 20, 35]          # completed tasks needed for each level
const LEVEL_BONUS := [0, 300, 800, 2000, 5000]
const DIFF := [["Лёгкое", 1.0, Color(0.55, 1.0, 0.55)], ["Среднее", 1.5, Color(1.0, 0.85, 0.35)], ["Сложное", 2.2, Color(1.0, 0.45, 0.35)]]
const CARGO := [["Продукты", false], ["Стройматериалы", false], ["Мебель", false], ["Электроника (хрупкое)", true], ["Бытовая химия", false], ["Стекло (хрупкое)", true]]

var world: GameWorld
var job := ""                 # active job id ("" = none)
var veh: Vehicle = null       # the job's vehicle
var task := {}
var shift := {}
var near_start := ""          # job start the player is standing at
var _next_t := -1.0
var _away_t := 0.0
var _hold := 0.0
var _hold_key := ""
var _beacons: Array[MeshInstance3D] = []
var _beacon_mat: StandardMaterial3D
var _carry: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _starts: Array = []       # job POIs
var _progress_text := ""
var _progress_frames := 0
var _anim_t := 0.0
var force_kinds: Array = []   # tests: queue of police call types to generate next

func setup(w: GameWorld) -> void:
	world = w
	_rng.randomize()
	for p in world.gen.pois:
		if String(p["type"]) == "job":
			_starts.append(p)
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mat.vertex_color_use_as_albedo = true
	_beacon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 10:
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.0
		cyl.bottom_radius = 1.0
		cyl.height = 1.0
		cyl.radial_segments = 16
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		m.mesh = cyl
		m.material_override = _beacon_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		_beacons.append(m)
	_carry = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.45, 0.35, 0.35)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.7, 0.52, 0.32)
	bm.material = cm
	_carry.mesh = bm
	_carry.visible = false

func _exit_tree() -> void:
	if is_instance_valid(_carry) and _carry.get_parent() == null:
		_carry.free()

# =================================================================== stats & levels
static func stats(id: String) -> Dictionary:
	if not Game.job_stats.has(id):
		Game.job_stats[id] = {"tasks": 0, "earned": 0, "failed": 0}
	return Game.job_stats[id]

static func level(id: String) -> int:
	var n := int(stats(id)["tasks"])
	var l := 0
	for i in LEVEL_AT.size():
		if n >= LEVEL_AT[i]:
			l = i
	return l

static func level_name(id: String) -> String:
	return "%s (уровень %d)" % [LEVELS[level(id)], level(id) + 1]

func start_poi(id: String) -> Dictionary:
	return world.gen.poi_by_id.get("job_" + id, {})

func active() -> bool:
	return job != ""

# =================================================================== start / end
func can_start(id: String) -> String:
	if world.missions.active != null:
		return "Сначала завершите текущую миссию."
	if id == "police" and Game.wanted > 0:
		return "Полиция не берёт на службу тех, кто в розыске!"
	return ""

func start(id: String, use_vehicle: Vehicle = null) -> bool:
	var why := can_start(id)
	if why != "":
		world.hud.notify(why, 3.0, Color(1, 0.5, 0.4))
		return false
	if job != "":
		end_job("Смена «%s» завершена" % DEFS[job]["name"], true)
	job = id
	shift = {"earned": 0, "done": 0, "failed": 0, "streak": 0}
	task = {}
	_away_t = 0.0
	var d: Dictionary = DEFS[id]
	veh = use_vehicle
	if veh == null and id != "builder":
		veh = _spawn_job_vehicle(id)
	elif id == "builder":
		veh = null
	world.hud.big_message(String(d["name"]).to_upper(), d["color"], 2.5)
	world.hud.notify("Смена начата: %s — %s. %s [%s] — закончить смену." % [d["name"], level_name(id), d["desc"], Settings.binding_text("cancel_job")], 6.0, d["color"])
	Audio.play("notify", -4.0)
	_next_t = 1.2
	if id == "rescue" and world.player.global_position.y < veh.global_position.y - 5.0:
		world.air.heli.lift("hosp", true)          # the helicopter stands on the roof
	return true

func _spawn_job_vehicle(id: String) -> Vehicle:
	var sp := start_poi(id)
	var at: Vector3 = sp.get("pos", world.player.global_position)
	var model: String = DEFS[id]["vehicle"]
	var pos: Vector3
	var yaw := 0.0
	if id == "heli" and world.gen.hub.has("helipad"):
		pos = (world.gen.hub["helipad"] as Vector3) + Vector3(0, 0.45, 0)
		# the decorative heli parked on the pad makes room for the work one
		for v in get_tree().get_nodes_in_group("vehicles"):
			if v != world.player.vehicle and (v as Node3D).global_position.distance_to(pos) < 8.0 and (v as Vehicle).driver == null:
				(v as Node).queue_free()
	elif id == "rescue":
		var hp := Rotor.pad("hosp")
		pos = (hp["pos"] as Vector3) + Vector3(0, 0.3, 0)
		yaw = float(hp["yaw"])
		for v2 in get_tree().get_nodes_in_group("vehicles"):
			if v2 != world.player.vehicle and (v2 as Node3D).global_position.distance_to(pos) < 9.0 and (v2 as Vehicle).driver == null:
				(v2 as Node).queue_free()
	else:
		var rr := _road_near(at, 1.0)
		pos = rr[0]
		yaw = rr[1]
	var c1 := Color(-1, 0, 0)
	match model:
		"tow": c1 = Color(0.95, 0.6, 0.1)
		"garbage": c1 = Color(0.2, 0.55, 0.25)
		"bus": c1 = Color(0.15, 0.45, 0.8)
		"hauler": c1 = Color(0.75, 0.15, 0.12)
		"courier": c1 = Color(0.95, 0.95, 0.95)
		"farmer": c1 = Color(0.95, 0.7, 0.1)
		"skat": c1 = Color(0.9, 0.4, 0.1)
		"kolibri": c1 = Color(0.2, 0.5, 0.85)
		"h145": c1 = Color(0.93, 0.42, 0.08)
		"vw_passat": c1 = Color(0.93, 0.95, 0.96)
	var v := world.spawner.spawn(model, pos, yaw, Vehicle.Mode.DRIVEN, c1)
	v.refuel_full()
	v.brake = 1.0
	v.handbrake = true
	v.set_meta("job", id)
	v.set_meta("free", true)
	return v

var ended_at := -1000      # frame in which the last shift ended (the same key starts one in some vehicles)

func end_job(msg := "", silent := false) -> void:
	if job == "":
		return
	ended_at = Engine.get_process_frames()
	var d: Dictionary = DEFS[job]
	_cleanup_task()
	if is_instance_valid(veh):
		veh.remove_meta("job")
		world.spawner.track_loose(veh)
	veh = null
	if not silent or msg != "":
		world.hud.notify("%s. Выполнено заданий: %d, заработано: $%d" % [msg if msg != "" else "Смена завершена", int(shift.get("done", 0)), int(shift.get("earned", 0))], 5.0, UIStyle.MONEY)
	world.hud.set_objective("")
	Game.stats["jobs"] = int(Game.stats["jobs"]) + 1
	job = ""
	task = {}
	_next_t = -1.0
	_set_beacons([])
	_set_carry(false)

func _cleanup_task() -> void:
	for p in task.get("npcs", []):
		if is_instance_valid(p) and world.peds.peds.has(p):
			world.peds.recycle(p)
	for c in task.get("cars", []):
		if is_instance_valid(c):
			var cv := c as Vehicle
			if cv.has_meta("towed"):
				_release_tow(cv, cv.global_position)
			if cv.driver == null and cv.global_position.distance_to(world.map_pos()) > 60.0:
				cv.queue_free()
			else:
				world.spawner.track_loose(cv)
	for n in task.get("nodes", []):
		if is_instance_valid(n):
			(n as Node).queue_free()
	task = {}
	_hold = 0.0
	_hold_key = ""
	_set_carry(false)

# =================================================================== task helpers
func _diff() -> int:
	var l := level(job)
	var r := _rng.randf()
	if l == 0:
		return 0 if r < 0.75 else 1
	if l <= 2:
		return 0 if r < 0.35 else (1 if r < 0.8 else 2)
	return 0 if r < 0.2 else (1 if r < 0.6 else 2)

func _new_task_base(kind: String) -> Dictionary:
	var dfi := _diff()
	return {"kind": kind, "diff": dfi, "stage": "", "npcs": [], "cars": [], "nodes": [], "markers": [], "time": -1.0,
		"hp0": veh.health if is_instance_valid(veh) else 0.0, "t": 0.0}

func _road_near(p: Vector3, side := 0.0) -> Array:
	var rp := world.gen.nearest_road_point(p)
	var pos: Vector3 = rp[2]
	var yaw := 0.0
	var e: int = rp[0]
	if e >= 0:
		var ed: Dictionary = world.gen.edges[e]
		var dir := world.gen.edge_dir(e, ed["a"])
		pos += Vector3(-dir.z, 0, dir.x) * (float(ed["width"]) * 0.25 * side)
		yaw = atan2(-dir.x, -dir.z)
		if ed["bridge"] or ed["tunnel"]:
			pos.y = WorldGen.CITY_Y
		else:
			pos.y = world.gen.height_at(pos.x, pos.z)
	pos.y += 0.6
	return [pos, yaw]

## random road point between min_d and max_d from `near` (city streets preferred)
func _road_spot(near: Vector3, min_d: float, max_d: float, city := true) -> Array:
	var best: Array = []
	for k in 40:
		var a := _rng.randf() * TAU
		var dd := _rng.randf_range(min_d, max_d)
		var p := near + Vector3(cos(a), 0, sin(a)) * dd
		if absf(p.x) > 3000.0 or absf(p.z) > 2900.0:
			continue
		if city and not WorldGen.is_city(WorldGen.district_at(p.x, p.z)):
			continue
		var rr := _road_near(p, 1.0)
		var d2 := (rr[0] as Vector3).distance_to(near)
		if d2 > min_d * 0.8 and d2 < max_d * 1.25:
			return rr
		best = rr
	return best if not best.is_empty() else _road_near(near + Vector3(min_d, 0, 0), 1.0)

func _sidewalk(near: Vector3, min_d: float, max_d: float) -> Vector3:
	var gen := world.gen
	for k in 50:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(min_d, max_d)
		var p := near + Vector3(cos(a), 0, sin(a)) * d
		var key := Vector2i(floori(p.x / WorldGen.GRID), floori(p.z / WorldGen.GRID))
		if gen.cells.has(key):
			var c: Dictionary = gen.cells[key]
			var r: Rect2 = (c["slab"] as Rect2).grow(-1.5)
			var q := Vector3(r.position.x + _rng.randf() * r.size.x, 0, r.position.y)
			q.y = gen.height_at(q.x, q.z) + 0.15
			return q
	return near + Vector3(60, 0, 60)

## front door of a residential building between min_d and max_d
func _house_door(near: Vector3, min_d: float, max_d: float) -> Vector3:
	var gen := world.gen
	for k in 60:
		var b: Dictionary = gen.buildings[_rng.randi() % gen.home_buildings]
		if b.has("gone") or not int(b["style"]) in [WorldGen.BS.HOUSE, WorldGen.BS.APARTMENT, WorldGen.BS.BRICK]:
			continue
		var r: Rect2 = b["rect"]
		var f: Vector2 = b.get("face", Vector2(0, -1))
		var c := r.get_center()
		var door := Vector3(c.x + f.x * (r.size.x * 0.5 + 1.2), float(b["y0"]), c.y + f.y * (r.size.y * 0.5 + 1.2))
		var d := door.distance_to(near)
		if d > min_d and d < max_d:
			return door
	return _sidewalk(near, min_d, max_d)

func _spawn_ped(pos: Vector3, look: Dictionary, anim: String, yaw := 0.0) -> Ped:
	var p := world.peds.spawn_npc(pos, look, "job")
	p.rotation.y = yaw
	p.play(anim)
	(task["npcs"] as Array).append(p)
	return p

## is the client still there and well? (hit by a car, shot, or scared away: the task is over)
func _client_ok(v: Variant, at: Vector3, far := 14.0) -> bool:
	if not is_instance_valid(v) or not world.peds.peds.has(v):
		return false
	var p := v as Ped
	return p.mission_tag == "job" and p.is_alive() and _flat_dist(p.global_position, at) < far

func _spawn_car(model: String, rr: Array, mode: int, color := Color(-1, 0, 0)) -> Vehicle:
	var v := world.spawner.spawn(model, rr[0], float(rr[1]), mode, color)
	v.set_meta("mission", "job")
	(task["cars"] as Array).append(v)
	return v

func _player_pos() -> Vector3:
	var pl := world.player
	return pl.vehicle.global_position if pl.vehicle else pl.global_position

func _in_job_vehicle() -> bool:
	return is_instance_valid(veh) and world.player.vehicle == veh

func _speed() -> float:
	var pl := world.player
	return pl.vehicle.linear_velocity.length() if pl.vehicle else Vector2(pl.velocity.x, pl.velocity.z).length()

func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## stop the job vehicle inside `radius` and wait `secs` (loading, boarding…); returns true when done
func _stop_at(key: String, pos: Vector3, radius: float, secs: float, text: String) -> bool:
	if not _in_job_vehicle() or _flat_dist(veh.global_position, pos) > radius:
		if _hold_key == key:
			_hold = 0.0
		return false
	if _speed() > 1.5:
		world.hud.set_prompt("")
		_show_progress("Остановитесь: " + text, 0.0)
		return false
	if _hold_key != key:
		_hold_key = key
		_hold = 0.0
	_hold += get_physics_process_delta_time()
	_show_progress(text, _hold / secs)
	if _hold >= secs:
		_hold = 0.0
		_hold_key = ""
		return true
	return false

## hold E near `pos` (on foot unless in_vehicle); returns true when the action is finished
func _hold_e(key: String, pos: Vector3, radius: float, secs: float, text: String, in_vehicle := false, anim := "") -> bool:
	var pl := world.player
	var here := (pl.vehicle != null) == in_vehicle and _flat_dist(_player_pos(), pos) < radius and absf(_player_pos().y - pos.y) < 4.0
	if not here:
		if _hold_key == key:
			_hold = 0.0
		return false
	if _hold_key != key:
		_hold_key = key
		_hold = 0.0
	if Input.is_action_pressed("interact"):
		_hold += get_physics_process_delta_time()
		pl.work_anim = anim if pl.vehicle == null else ""
		_anim_t = 0.25
	else:
		_hold = maxf(0.0, _hold - get_physics_process_delta_time() * 0.5)
	_show_progress("[%s — удерживайте] %s" % [Settings.binding_text("interact"), text], _hold / secs)
	if _hold >= secs:
		_hold = 0.0
		_hold_key = ""
		pl.work_anim = ""
		return true
	return false

func _show_progress(text: String, frac: float) -> void:
	var n := 14
	var k := clampi(int(frac * n), 0, n)
	_progress_text = "%s   %s%s %d%%" % [text, "█".repeat(k), "░".repeat(n - k), int(clampf(frac, 0.0, 1.0) * 100.0)]
	_progress_frames = 3
	world.hud.prompt_l.text = _progress_text

func _objective(text: String, target: Vector3) -> void:
	var d: Dictionary = DEFS[job]
	var df: Array = DIFF[int(task.get("diff", 0))]
	var t := float(task.get("time", -1.0))
	var tt := ("  ⏱ %d:%02d" % [int(maxf(t, 0.0)) / 60, int(maxf(t, 0.0)) % 60]) if t >= 0.0 else ""
	world.hud.set_objective("[%s • %s • %s] %s%s" % [d["name"], LEVELS[level(job)], df[0], text, tt], target)

func _marker(pos: Vector3, label: String, name: String, col := Color(-1, 0, 0)) -> Array:
	return [pos, DEFS[job]["color"] if col.r < 0.0 else col, label, name]

## world beacons: [[pos, radius, height, color]]
func _set_beacons(list: Array) -> void:
	for i in _beacons.size():
		var m := _beacons[i]
		if i < list.size():
			var b: Array = list[i]
			var r: float = b[1]
			var h: float = b[2]
			var c: Color = b[3]
			m.visible = true
			m.scale = Vector3(r, h, r)
			m.global_position = (b[0] as Vector3) + Vector3(0, h * 0.5, 0)
			m.material_override = _beacon_for(c)
		else:
			m.visible = false

var _beacon_cache := {}
func _beacon_for(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _beacon_cache.has(key):
		var m := _beacon_mat.duplicate() as StandardMaterial3D
		m.vertex_color_use_as_albedo = false
		m.albedo_color = Color(c.r, c.g, c.b, 0.32)
		_beacon_cache[key] = m
	return _beacon_cache[key]

func _set_carry(on: bool) -> void:
	if on and _carry.get_parent() == null and world.player:
		world.player.body.add_child(_carry)
		_carry.position = Vector3(0, 1.05, -0.38)
	_carry.visible = on

# =================================================================== completion & rewards
func _complete(base: float, note := "") -> void:
	var dfi := int(task.get("diff", 0))
	var lvl := level(job)
	var pay := base * float(DIFF[dfi][1]) * (1.0 + 0.15 * lvl)
	var parts := []
	var t := float(task.get("time", -1.0))
	if t > 0.0:
		var tb := mini(int(t * 0.8 * float(DIFF[dfi][1])), int(pay * 0.5))
		pay += tb
		parts.append("за скорость +$%d" % tb)
	if is_instance_valid(veh) and float(task.get("hp0", 0.0)) > 0.0:
		var dmg := (float(task["hp0"]) - veh.health) / maxf(veh.max_health, 1.0)
		if dmg < 0.03:
			pay *= 1.15
			parts.append("аккуратно +15%")
	shift["streak"] = int(shift["streak"]) + 1
	if int(shift["streak"]) % 3 == 0:
		var sb := 100 * (lvl + 1)
		pay += sb
		parts.append("серия ×%d +$%d" % [int(shift["streak"]), sb])
	var amount := maxi(10, int(pay * Progress.pay_factor() * (1.15 if Progress.has_perk("worker") else 1.0)))
	Bank.credit(amount, "Работа: " + String(DEFS[job]["name"]))     # wages arrive on the account
	shift["earned"] = int(shift["earned"]) + amount
	shift["done"] = int(shift["done"]) + 1
	var st := stats(job)
	var old_level := level(job)
	st["tasks"] = int(st["tasks"]) + 1
	st["earned"] = int(st["earned"]) + amount
	Audio.play("cash", -3.0)
	world.hud.big_message("+$%d" % amount, UIStyle.MONEY, 2.2)
	world.hud.notify("Задание выполнено%s%s" % [(": " + note) if note != "" else "", ("  (" + ", ".join(parts) + ")") if not parts.is_empty() else ""], 4.0, UIStyle.MONEY)
	var new_level := level(job)
	if new_level > old_level:
		var bonus: int = LEVEL_BONUS[new_level]
		Bank.credit(bonus, "Повышение: " + String(DEFS[job]["name"]))
		world.hud.notify("ПОВЫШЕНИЕ! %s — %s. Премия $%d, задания станут сложнее и дороже." % [DEFS[job]["name"], LEVELS[new_level], bonus], 6.0, Color(1, 0.85, 0.3))
		Audio.play("mission_pass", -6.0)
	if world.life != null:
		world.life.on_job_task(job, int(task.get("diff", 0)), amount)
	_cleanup_task()
	_set_beacons([])
	_next_t = 2.5

func _fail(reason: String) -> void:
	shift["failed"] = int(shift["failed"]) + 1
	shift["streak"] = 0
	var st := stats(job)
	st["failed"] = int(st["failed"]) + 1
	world.hud.notify("Задание провалено: %s. Следующий заказ скоро." % reason, 4.0, Color(1, 0.45, 0.4))
	Audio.play("mission_fail", -8.0)
	_cleanup_task()
	_set_beacons([])
	_next_t = 4.0

# =================================================================== main loop
func _physics_process(delta: float) -> void:
	var pl := world.player
	if pl == null:
		return
	if job == "":
		return
	_tow_follow()
	if pl.dead:
		end_job("Смена прервана")
		return
	if world.missions.active != null:
		end_job("Смена прервана: началась миссия")
		return
	# the work vehicle must stay usable
	if job != "builder":
		if not is_instance_valid(veh) or veh.health <= 0.0:
			end_job("Рабочий транспорт уничтожен")
			return
		if pl.vehicle != veh:
			var far := veh.global_position.distance_to(world.map_pos())      # (in a shop: from its door)
			_away_t += delta
			# on-foot stages (chasing a thief, carrying parcels, first aid) may take the player further away
			var on_foot := bool(task.get("on_foot", false))
			if far > (450.0 if on_foot else 150.0) or _away_t > (480.0 if on_foot else 240.0):
				end_job("Вы бросили рабочий транспорт")
				return
		else:
			_away_t = 0.0
	if job == "police" and Game.wanted > 0:
		end_job("Вы уволены из полиции за нарушение закона")
		return
	if _next_t > 0.0:
		_next_t -= delta
		if _next_t <= 0.0:
			_next_t = -1.0
			call("_gen_" + job)
		else:
			var need_veh := job != "builder" and pl.vehicle != veh
			if need_veh:
				_objective("Сядьте в рабочий транспорт (%s)" % VehicleCatalog.spec(DEFS[job]["vehicle"])["name"], veh.global_position)
			else:
				_objective("Ожидайте новый заказ…", Vector3.INF)
		return
	if task.is_empty():
		return
	task["t"] = float(task["t"]) + delta
	if float(task["time"]) >= 0.0:
		task["time"] = float(task["time"]) - delta
		if float(task["time"]) <= 0.0 and bool(task.get("strict", true)):
			_fail("время вышло")
			return
	if job != "builder" and pl.vehicle != veh and not bool(task.get("on_foot", false)):
		_objective("Вернитесь в рабочий транспорт", veh.global_position)
		_set_beacons([[veh.global_position, 1.6, 3.0, DEFS[job]["color"]]])
		return
	call("_tick_" + job, delta)

func _process(delta: float) -> void:
	var pl := world.player
	near_start = ""
	if pl == null:
		return
	if _progress_frames > 0:
		_progress_frames -= 1
		world.hud.prompt_l.text = _progress_text
	if _anim_t > 0.0:
		_anim_t -= delta
		if _anim_t <= 0.0:
			pl.work_anim = ""
	if pl.dead or world.missions.active != null or world.interactions.inside != null or pl.vehicle != null:
		return
	for p in _starts:
		if (p["pos"] as Vector3).distance_to(pl.global_position) < 3.0:
			var id := String(p["job"])
			near_start = id
			if job == id:
				world.hud.set_prompt("%s: вы на смене. [%s] — завершить смену" % [DEFS[id]["name"], Settings.binding_text("cancel_job")])
			else:
				var st := stats(id)
				world.hud.set_prompt("%s %s — начать смену (%s, заработано $%d)" % ["Сменить работу:" if job != "" else "Работа:", DEFS[id]["name"], level_name(id), int(st["earned"])])
			break

func _unhandled_input(event: InputEvent) -> void:
	var pl := world.player
	if pl == null or not pl.input_enabled or world.hud.menu_open():
		return
	if event.is_action_pressed("interact") and near_start != "" and near_start != job:
		get_viewport().set_input_as_handled()
		start(near_start)
	elif event.is_action_pressed("cancel_job"):
		if job != "":
			get_viewport().set_input_as_handled()
			end_job("Смена завершена")
		elif pl.vehicle and pl.vehicle.model_id == "taxi" and world.missions.active == null:
			get_viewport().set_input_as_handled()
			start("taxi", pl.vehicle)

func map_markers() -> Array:
	if job == "" or task.is_empty():
		if job != "" and is_instance_valid(veh) and world.player.vehicle != veh:
			return [_marker(veh.global_position, "▲", "Рабочий транспорт")]
		return []
	return task.get("markers", [])

func phone_items() -> Array:
	var items := []
	if job != "":
		items.append({"text": "■ Завершить смену «%s» (заработано $%d)" % [DEFS[job]["name"], int(shift.get("earned", 0))], "act": func() -> void:
			world.hud.close_menu()
			end_job("Смена завершена")})
	for id in ORDER:
		var st := stats(id)
		var jid: String = id
		items.append({"text": "%s %s — %s, заданий %d, $%d" % ["▶" if id == job else "•", DEFS[id]["name"], LEVELS[level(id)], int(st["tasks"]), int(st["earned"])],
			"act": func() -> void:
				world.hud.close_menu()
				var p := start_poi(jid)
				if not p.is_empty():
					world.hud.set_waypoint(p["pos"], "Работа: " + String(DEFS[jid]["name"]))})
	return items

# =================================================================== 1. taxi
func _gen_taxi() -> void:
	task = _new_task_base("fare")
	var dfi := int(task["diff"])
	var pick := _sidewalk(_player_pos(), 90.0, 260.0)
	var npc := _spawn_ped(pick, Humanoid.random_look(_rng), "wave")
	task["npc"] = npc
	task["pick"] = pick
	task["stage"] = "pickup"
	task["dist_range"] = [[300.0, 650.0], [650.0, 1300.0], [1300.0, 2300.0]][dfi]
	task["markers"] = [_marker(pick, "П", "Пассажир")]
	world.hud.notify("Новый вызов такси: пассажир ждёт на тротуаре.", 3.0, DEFS["taxi"]["color"])

func _tick_taxi(_dt: float) -> void:
	var pl := world.player
	match String(task["stage"]):
		"pickup":
			var pick: Vector3 = task["pick"]
			if not _client_ok(task["npc"], pick):
				_fail("пассажир не дождался вас")
				return
			_objective("Заберите пассажира", pick)
			_set_beacons([[pick, 2.0, 4.0, DEFS["taxi"]["color"]]])
			if _stop_at("board", pick, 11.0, 1.2, "Пассажир садится…"):
				var npc: Ped = task["npc"]
				if is_instance_valid(npc):
					world.peds.recycle(npc)
					(task["npcs"] as Array).erase(npc)
				var rng_d: Array = task["dist_range"]
				var dest := _sidewalk(pl.global_position, rng_d[0], rng_d[1])
				var dist := dest.distance_to(pl.global_position)
				task["dest"] = dest
				task["dist"] = dist
				task["time"] = 25.0 + dist / [10.0, 11.5, 13.0][int(task["diff"])]
				task["hp0"] = veh.health
				task["stage"] = "drive"
				task["markers"] = [_marker(dest, "Т", "Пункт назначения")]
				world.hud.subtitle("Пассажир", "В %s, пожалуйста. Не гоните слишком сильно!" % WorldGen.DISTRICT_NAMES[WorldGen.district_at(dest.x, dest.z)], Color(0.9, 0.9, 0.7), 3.0)
		"drive":
			var dest: Vector3 = task["dest"]
			_objective("Довезите пассажира (%d м)" % int(_flat_dist(_player_pos(), dest)), dest)
			_set_beacons([[dest, 3.0, 5.0, DEFS["taxi"]["color"]]])
			if _stop_at("drop", dest, 13.0, 1.0, "Пассажир расплачивается…"):
				var dmg := (float(task["hp0"]) - veh.health) / veh.max_health
				var tip := 0.0 if dmg > 0.08 else (25.0 if dmg > 0.02 else 50.0)
				_complete(30.0 + float(task["dist"]) * 0.05 + tip, "поездка %d м%s" % [int(task["dist"]), (", чаевые $%d" % int(tip)) if tip > 0.0 else ", без чаевых (тряска)"])

# =================================================================== 2. courier
func _gen_courier() -> void:
	task = _new_task_base("parcels")
	var dfi := int(task["diff"])
	var n: int = [2, 3, 5][dfi]
	var addr := []
	var base := _player_pos()
	for i in n:
		addr.append(_house_door(base, 150.0, [700.0, 1000.0, 1400.0][dfi]))
	task["addr"] = addr
	task["left"] = addr.duplicate()
	task["carrying"] = -1
	task["fragile"] = dfi == 2
	task["time"] = 70.0 + n * 55.0
	task["on_foot"] = true
	task["stage"] = "run"
	world.hud.notify("Новый маршрут: %d посылок%s. Подъезжайте к адресу, возьмите посылку из фургона (E сзади) и отнесите к двери." % [n, " (хрупкие!)" if task["fragile"] else ""], 5.0, DEFS["courier"]["color"])

func _tick_courier(_dt: float) -> void:
	var left: Array = task["left"]
	var pl := world.player
	var mk := []
	for a in left:
		mk.append(_marker(a, "□", "Адрес доставки"))
	task["markers"] = mk
	if left.is_empty():
		var dmg := (float(task["hp0"]) - veh.health) / veh.max_health
		var base := 35.0 * (task["addr"] as Array).size()
		var note := "%d посылок" % (task["addr"] as Array).size()
		if bool(task["fragile"]) and dmg > 0.1:
			base *= 0.5
			note += ", хрупкий груз повреждён (−50%)"
		_complete(base, note)
		return
	var nearest: Vector3 = left[0]
	for a in left:
		if (a as Vector3).distance_to(_player_pos()) < nearest.distance_to(_player_pos()):
			nearest = a
	var bcn := []
	for a in left:
		bcn.append([a, 1.0, 2.6, DEFS["courier"]["color"]])
	if int(task["carrying"]) < 0:
		# take a parcel from the van's back doors when close to an address
		var rear := veh.global_position + veh.global_basis.z * 3.2
		if pl.vehicle == null and _flat_dist(veh.global_position, nearest) < 60.0:
			_objective("Возьмите посылку из фургона", rear)
			bcn.append([rear, 0.8, 1.2, Color(1, 1, 1)])
			if _hold_e("take", rear, 2.2, 0.6, "Взять посылку"):
				task["carrying"] = left.find(nearest)
				_set_carry(true)
		elif pl.vehicle == null:
			_objective("Вернитесь в фургон и подъезжайте к адресу", veh.global_position)
		elif _flat_dist(veh.global_position, nearest) < 60.0:
			_objective("Выйдите из фургона (%s) и возьмите посылку у задних дверей" % Settings.binding_text("enter_vehicle"), nearest)
		else:
			_objective("Подъезжайте к адресу (%d осталось)" % left.size(), nearest)
	else:
		var tgt: Vector3 = left[int(task["carrying"])] if int(task["carrying"]) < left.size() else nearest
		_objective("Отнесите посылку к двери", tgt)
		if _hold_e("give", tgt, 2.6, 1.2, "Вручить посылку"):
			left.erase(tgt)
			task["carrying"] = -1
			_set_carry(false)
			Audio.play("pickup", -6.0)
			world.hud.notify("Посылка вручена (%d осталось)" % left.size(), 2.0)
	_set_beacons(bcn)

# =================================================================== 3. trucker
func _gen_trucker() -> void:
	task = _new_task_base("cargo")
	var dfi := int(task["diff"])
	var places := _cargo_places()
	var here := _player_pos()
	var src: Array = places[_rng.randi() % places.size()]
	var dst: Array = src
	for k in 30:
		var c: Array = places[_rng.randi() % places.size()]
		var d := (c[1] as Vector3).distance_to(src[1])
		if c != src and d > [300.0, 900.0, 1600.0][dfi] and d < [1300.0, 2400.0, 4500.0][dfi]:
			dst = c
			break
	if dst == src:
		dst = places[(places.find(src) + 1) % places.size()]
	var cg: Array = CARGO[_rng.randi() % CARGO.size()]
	if dfi == 2 and not bool(cg[1]):
		cg = CARGO[3]
	task["src"] = src
	task["dst"] = dst
	task["cargo"] = cg
	task["stage"] = "load"
	task["dist"] = (src[1] as Vector3).distance_to(dst[1])
	task["markers"] = [_marker(src[1], "▼", "Погрузка: " + String(src[0]))]
	world.hud.notify("Заказ: %s — из «%s» в «%s» (%.1f км)" % [cg[0], src[0], dst[0], float(task["dist"]) / 1000.0], 5.0, DEFS["trucker"]["color"])

func _cargo_places() -> Array:
	var out := []
	var g := world.gen
	for id in ["port_warehouse", "depot_hub", "airport", "mall_mirado", "mall_south", "hangar"]:
		if g.poi_by_id.has(id):
			out.append([g.poi_by_id[id]["name"], _road_near(g.poi_by_id[id]["pos"])[0]])
	for sp in g.specials:
		if String(sp["type"]) == "barn":
			out.append(["Ферма", _road_near(sp["pos"])[0]])
	if g.hub.has("site_drop"):
		out.append(["Стройка «Новый Кастильо»", _road_near(g.hub["site_drop"])[0]])
	return out

func _tick_trucker(_dt: float) -> void:
	match String(task["stage"]):
		"load":
			var p: Vector3 = task["src"][1]
			_objective("Погрузка: подъезжайте к «%s»" % task["src"][0], p)
			_set_beacons([[p, 5.0, 4.0, DEFS["trucker"]["color"]]])
			if _stop_at("load", p, 14.0, 3.5, "Погрузка: " + String(task["cargo"][0])):
				task["stage"] = "deliver"
				task["hp0"] = veh.health
				task["time"] = 60.0 + float(task["dist"]) / [11.0, 12.5, 14.0][int(task["diff"])]
				task["markers"] = [_marker(task["dst"][1], "▲", "Разгрузка: " + String(task["dst"][0]))]
				world.hud.notify("Груз принят. Везите аккуратно!", 2.5)
		"deliver":
			var q: Vector3 = task["dst"][1]
			_objective("Доставьте «%s» в «%s»" % [task["cargo"][0], task["dst"][0]], q)
			_set_beacons([[q, 5.0, 4.0, DEFS["trucker"]["color"]]])
			if _stop_at("unload", q, 14.0, 3.5, "Разгрузка…"):
				var dmg := (float(task["hp0"]) - veh.health) / veh.max_health
				var k := clampf(1.0 - dmg * (3.0 if bool(task["cargo"][1]) else 1.5), 0.3, 1.0)
				_complete((90.0 + float(task["dist"]) * 0.07) * k, "%s, сохранность груза %d%%" % [task["cargo"][0], int(k * 100.0)])

# =================================================================== 4. mechanic
func _gen_mechanic() -> void:
	task = _new_task_base("repair")
	var dfi := int(task["diff"])
	var rr := _road_spot(_player_pos(), [200.0, 500.0, 900.0][dfi], [500.0, 1000.0, 1600.0][dfi])
	var models := ["mirado", "bee", "grizzly", "kronos", "farmer", "courier", "bison"]
	var car := _spawn_car(models[_rng.randi() % models.size()], rr, Vehicle.Mode.PARKED)
	car.health = car.max_health * 0.35
	car.indicator = 2
	task["car"] = car
	var side := car.global_basis.x
	var owner := _spawn_ped(car.global_position - side * 2.6 + Vector3(0, -0.4, 0), Humanoid.random_look(_rng), "wave", car.rotation.y)
	task["owner"] = owner
	var spots := [["Двигатель", -car.global_basis.z * 2.9], ["Колесо", -side * 1.6 - car.global_basis.z * 1.4], ["Аккумулятор", side * 1.7 - car.global_basis.z * 1.8]]
	task["spots"] = spots.slice(0, dfi + 1)
	task["stage"] = "drive"
	task["time"] = 90.0 + rr[0].distance_to(_player_pos()) / 10.0
	task["markers"] = [_marker(car.global_position, "!", "Сломанная машина")]
	world.hud.notify("Вызов техпомощи: сломалась машина (%d неисправн.)." % (dfi + 1), 3.5, DEFS["mechanic"]["color"])

func _tick_mechanic(_dt: float) -> void:
	var car_v: Variant = task["car"]
	if not is_instance_valid(car_v):
		_fail("машина клиента пропала")
		return
	var car: Vehicle = car_v
	var cp := car.global_position
	if String(task["stage"]) == "drive":
		_objective("Приезжайте к сломанной машине", cp)
		_set_beacons([[cp, 3.0, 3.0, DEFS["mechanic"]["color"]]])
		if _flat_dist(_player_pos(), cp) < 25.0:
			task["stage"] = "fix"
			task["on_foot"] = true
			task["strict"] = false
			world.hud.notify("Выйдите из машины и устраните неисправности (удерживайте E у отметок).", 3.5)
		return
	var spots: Array = task["spots"]
	if spots.is_empty():
		car.health = car.max_health
		car.indicator = 0
		var owner: Ped = task.get("owner")
		if is_instance_valid(owner):
			world.peds.show_bubble(owner, "Спасибо, мастер! Выручили!")
			owner.play("wave")
		_complete(45.0 + 40.0 * (int(task["diff"]) + 1), "машина на ходу")
		return
	var bcn := []
	var mk := []
	for s in spots:
		var p: Vector3 = cp + (s[1] as Vector3)
		p.y = cp.y
		bcn.append([p, 0.7, 1.4, DEFS["mechanic"]["color"]])
		mk.append(_marker(p, "+", String(s[0])))
	task["markers"] = mk
	_set_beacons(bcn)
	var s0: Array = spots[0]
	var p0: Vector3 = cp + (s0[1] as Vector3)
	p0.y = cp.y
	_objective("Ремонт: %s (%d осталось)" % [s0[0], spots.size()], p0)
	if _hold_e("fix", p0, 2.4, [3.0, 4.0, 5.0][int(task["diff"])], "Ремонт: " + String(s0[0]), false, "crouch"):
		spots.pop_front()
		Audio.play("pickup", -8.0)

# =================================================================== 5. bus
func _gen_bus() -> void:
	task = _new_task_base("route")
	var dfi := int(task["diff"])
	var n: int = [3, 5, 7][dfi]
	var hubp: Vector3 = world.gen.hub.get("bus_stop", _player_pos())
	var stops := []
	var cur := hubp
	for i in n:
		var rr := _road_spot(cur, 220.0, 520.0)
		var sp: Vector3 = rr[0]
		if sp.distance_to(hubp) > 1500.0:
			rr = _road_spot(hubp, 250.0, 900.0)
			sp = rr[0]
		stops.append(sp)
		cur = sp
	stops.append(_road_near(hubp, 1.0)[0])
	task["stops"] = stops
	task["i"] = 0
	task["pax"] = 0
	task["boarded"] = 0
	task["time"] = 90.0 + n * 70.0
	task["stage"] = "drive"
	task["waiting"] = []
	world.hud.notify("Маршрут №%d: %d остановок. Останавливайтесь у каждой и ждите посадку." % [_rng.randi_range(10, 99), n], 4.0, DEFS["bus"]["color"])

func _tick_bus(_dt: float) -> void:
	var stops: Array = task["stops"]
	var i: int = task["i"]
	var stop: Vector3 = stops[i]
	var last := i == stops.size() - 1
	var mk := []
	for k in range(i, stops.size()):
		mk.append(_marker(stops[k], "Б" if k < stops.size() - 1 else "Д", "Остановка %d" % (k + 1) if k < stops.size() - 1 else "Автобусный парк"))
	task["markers"] = mk
	_set_beacons([[stop, 3.0, 3.5, DEFS["bus"]["color"]]])
	# waiting passengers appear when the bus approaches
	var waiting: Array = task["waiting"]
	if not last and waiting.is_empty() and _flat_dist(_player_pos(), stop) < 140.0:
		var cnt := _rng.randi_range(1, 3 + int(task["diff"]))
		for k in cnt:
			var off := Vector3(_rng.randf_range(-3.0, 3.0), -0.4, _rng.randf_range(-3.0, 3.0))
			var sw := _sidewalk(stop, 3.0, 8.0)
			waiting.append(_spawn_ped(sw + off * 0.3, Humanoid.random_look(_rng), "idle"))
	_objective(("Остановка %d из %d • пассажиров: %d" % [i + 1, stops.size() - 1, int(task["pax"])]) if not last else "Возвращайтесь в автобусный парк", stop)
	if _stop_at("stop%d" % i, stop, 12.0, 3.0 if not last else 2.0, "Посадка пассажиров…" if not last else "Конец маршрута"):
		if last:
			_complete(25.0 * (stops.size() - 1) + 7.0 * int(task["boarded"]), "маршрут пройден, перевезено %d пасс." % int(task["boarded"]))
			return
		var got := waiting.size()
		for p in waiting:
			if is_instance_valid(p):
				world.peds.recycle(p)
				(task["npcs"] as Array).erase(p)
		waiting.clear()
		var off_n := mini(int(task["pax"]), _rng.randi_range(0, 2))
		task["pax"] = int(task["pax"]) - off_n + got
		task["boarded"] = int(task["boarded"]) + got
		task["i"] = i + 1
		Audio.play("pickup", -10.0)
		world.hud.notify("Вошло: %d, вышло: %d" % [got, off_n], 2.0)

# =================================================================== 6. food delivery
func _gen_food() -> void:
	task = _new_task_base("food")
	var dfi := int(task["diff"])
	var cafe: Dictionary = world.gen.poi_by_id.get("food_hub", world.gen.poi_by_id.get("food_0", {}))
	var cp: Vector3 = cafe.get("pos", _player_pos())
	var f: Vector2 = cafe.get("face", Vector2(0, 1))
	task["cafe"] = cp + Vector3(f.x, 0, f.y) * 5.0
	var n: int = [1, 2, 3][dfi]
	var orders := []
	for k in n:
		var d := _house_door(cp, 250.0, [800.0, 1100.0, 1400.0][dfi])
		# the scooter hands the order over from the street in front of the house
		orders.append({"pos": d, "stop": _road_near(d, 1.0)[0], "time": 40.0 + d.distance_to(cp) / [8.0, 9.0, 10.0][dfi]})
	task["orders"] = orders
	task["stage"] = "pickup"
	task["markers"] = [_marker(task["cafe"], "Е", "Кафе «Гараж»: забрать заказ")]
	world.hud.notify("Новый заказ: %d %s. Заберите в кафе «Гараж»." % [n, "доставка" if n == 1 else "доставки"], 3.5, DEFS["food"]["color"])

func _tick_food(dt: float) -> void:
	if String(task["stage"]) == "pickup":
		var c: Vector3 = task["cafe"]
		_objective("Заберите заказ в кафе", c)
		_set_beacons([[c, 2.0, 3.0, DEFS["food"]["color"]]])
		if _stop_at("pick", c, 9.0, 1.5, "Повар упаковывает заказ…"):
			task["stage"] = "deliver"
			task["hp0"] = veh.health
			world.hud.notify("Заказ в багажнике. Еда остывает — поторопитесь!", 2.5)
		return
	var orders: Array = task["orders"]
	var mk := []
	var bcn := []
	var nearest: Dictionary = orders[0]
	for o in orders:
		o["time"] = float(o["time"]) - dt
		mk.append(_marker(o["stop"], "Е", "Заказ (%d с)" % maxi(int(o["time"]), 0)))
		bcn.append([o["stop"], 2.0, 2.6, DEFS["food"]["color"]])
		if (o["stop"] as Vector3).distance_to(_player_pos()) < (nearest["stop"] as Vector3).distance_to(_player_pos()):
			nearest = o
	task["markers"] = mk
	_set_beacons(bcn)
	_objective("Доставьте заказ (%d с, осталось заказов: %d)" % [maxi(int(nearest["time"]), 0), orders.size()], nearest["stop"])
	if float(nearest["time"]) < -45.0:
		_fail("заказ остыл, клиент отказался")
		return
	if _stop_at("give%d" % orders.find(nearest), nearest["stop"], 12.0, 1.0, "Передаём заказ…"):
		var tip := clampi(int(float(nearest["time"]) * 0.8), 0, 50)
		task["tips"] = int(task.get("tips", 0)) + tip
		orders.erase(nearest)
		Audio.play("pickup", -8.0)
		if orders.is_empty():
			_complete(30.0 * (int(task["diff"]) + 1) + float(task.get("tips", 0)), "чаевые $%d" % int(task.get("tips", 0)))

# =================================================================== 7. builder
func _gen_builder() -> void:
	task = _new_task_base("site")
	var dfi := int(task["diff"])
	var wps: Array = world.gen.hub.get("work_points", [])
	task["on_foot"] = true
	var want_materials := (dfi >= 1 and _rng.randf() < 0.5) or wps.is_empty()
	if not force_kinds.is_empty():
		want_materials = String(force_kinds.pop_front()) == "materials"
	if want_materials:
		# materials run with the site pickup
		task["kind"] = "materials"
		var sup := []
		for id in ["depot_hub", "port_warehouse", "store_hub", "mall_south"]:
			if world.gen.poi_by_id.has(id):
				sup.append([world.gen.poi_by_id[id]["name"], _road_near(world.gen.poi_by_id[id]["pos"])[0]])
		if sup.is_empty():
			sup.append(["Склад", _road_spot(_player_pos(), 300.0, 800.0)[0]])
		task["sup"] = sup[_rng.randi() % sup.size()]
		task["drop"] = _road_near(world.gen.hub.get("site_drop", _player_pos()))[0]
		if not is_instance_valid(veh):
			veh = _spawn_job_vehicle("builder")
			veh.set_meta("job", "builder")
		task["hp0"] = veh.health
		task["stage"] = "to_supplier"
		task["time"] = 120.0 + (task["sup"][1] as Vector3).distance_to(_player_pos()) / 6.0
		task["markers"] = [_marker(task["sup"][1], "▼", "Забрать материалы: " + String(task["sup"][0]))]
		world.hud.notify("Нужны стройматериалы: съездите на пикапе в «%s» и привезите на стройку." % task["sup"][0], 4.0, DEFS["builder"]["color"])
	else:
		var n: int = [2, 3, 5][dfi]
		var pts := wps.duplicate()
		pts.shuffle()
		task["points"] = pts.slice(0, mini(n, pts.size()))
		task["stage"] = "work"
		task["time"] = 40.0 + n * 22.0
		world.hud.notify("Задание прораба: %d работ на площадке (удерживайте E на жёлтых отметках)." % n, 4.0, DEFS["builder"]["color"])

func _tick_builder(_dt: float) -> void:
	match String(task["stage"]):
		"work":
			var pts: Array = task["points"]
			if pts.is_empty():
				_complete(30.0 + 22.0 * [2, 3, 5][int(task["diff"])], "работы выполнены")
				return
			var mk := []
			var bcn := []
			for w in pts:
				mk.append(_marker(w["pos"], "⚒", String(w["text"])))
				bcn.append([w["pos"], 0.9, 1.6, DEFS["builder"]["color"]])
			task["markers"] = mk
			_set_beacons(bcn)
			var near: Dictionary = pts[0]
			for w in pts:
				if (w["pos"] as Vector3).distance_to(_player_pos()) < (near["pos"] as Vector3).distance_to(_player_pos()):
					near = w
			_objective("%s (%d осталось)" % [near["text"], pts.size()], near["pos"])
			if _hold_e("w%d" % pts.find(near), near["pos"], 2.2, [3.0, 3.5, 4.5][int(task["diff"])], String(near["text"]), false, "punch"):
				pts.erase(near)
				Audio.play("pickup", -10.0)
		"to_supplier", "to_site" when not is_instance_valid(veh):          # (sunk, blown up or taken away)
			_fail("Рабочий транспорт уничтожен")
		"to_supplier":
			var sp: Vector3 = task["sup"][1]
			task["on_foot"] = world.player.vehicle != veh
			_objective("Заберите материалы в «%s» (на пикапе)" % task["sup"][0], sp if world.player.vehicle == veh else veh.global_position)
			_set_beacons([[sp, 4.0, 3.0, DEFS["builder"]["color"]]])
			if _stop_at("sup", sp, 13.0, 3.0, "Погрузка материалов…"):
				task["stage"] = "to_site"
				task["markers"] = [_marker(task["drop"], "▲", "Стройка: разгрузка")]
		"to_site":
			var dp: Vector3 = task["drop"]
			task["on_foot"] = false
			_objective("Привезите материалы на стройку", dp)
			_set_beacons([[dp, 4.0, 3.0, DEFS["builder"]["color"]]])
			if _stop_at("drop", dp, 14.0, 3.0, "Разгрузка материалов…"):
				var dmg := (float(task["hp0"]) - veh.health) / veh.max_health
				_complete((110.0 + (task["sup"][1] as Vector3).distance_to(dp) * 0.05) * clampf(1.0 - dmg, 0.4, 1.0), "материалы доставлены")

# =================================================================== 8. tow truck
func _gen_tow() -> void:
	task = _new_task_base("tow")
	var dfi := int(task["diff"])
	var rr := _road_spot(_player_pos(), [250.0, 600.0, 1100.0][dfi], [600.0, 1200.0, 1900.0][dfi])
	var models := ["mirado", "bee", "kronos", "bison", "grizzly", "strela"]
	var car := _spawn_car(models[_rng.randi() % models.size()], rr, Vehicle.Mode.PARKED)
	car.indicator = 2
	task["car"] = car
	task["stage"] = "reach"
	task["reason"] = ["Сломалась на дороге", "Неправильная парковка", "После ДТП"][_rng.randi() % 3]
	task["drop"] = world.gen.hub.get("tow_drop", _road_near(world.gen.poi_by_id.get("autoshop_castillo", {}).get("pos", _player_pos()))[0])
	task["dist"] = (rr[0] as Vector3).distance_to(task["drop"])
	task["time"] = -1.0 if dfi == 0 else 80.0 + rr[0].distance_to(_player_pos()) / 9.0 + rr[0].distance_to(task["drop"]) / 8.0
	task["markers"] = [_marker(car.global_position, "⚓", "Эвакуировать: " + String(task["reason"]))]
	world.hud.notify("Заявка на эвакуацию: %s." % task["reason"], 3.5, DEFS["tow"]["color"])

func _tick_tow(_dt: float) -> void:
	var car_v: Variant = task["car"]
	if not is_instance_valid(car_v):
		_fail("машина пропала")
		return
	var car: Vehicle = car_v
	if String(task["stage"]) == "reach":
		_objective("Подъезжайте задом к машине и нажмите E, чтобы зацепить", car.global_position)
		_set_beacons([[car.global_position, 3.0, 3.0, DEFS["tow"]["color"]]])
		var hook := veh.global_position + veh.global_basis.z * (float(veh.data.get("size", Vector3(2, 2, 7.4)).z) * 0.5 + 0.8)
		var d := minf(_flat_dist(hook, car.global_position + car.global_basis.z * 2.2), _flat_dist(hook, car.global_position - car.global_basis.z * 2.2))
		if d < 4.5 and _in_job_vehicle() and _speed() < 2.0:
			_show_progress("[%s] Зацепить машину" % Settings.binding_text("interact"), 0.0)
			if Input.is_action_just_pressed("interact"):
				_attach_tow(car)
				task["stage"] = "deliver"
				task["hp0"] = veh.health
				task["markers"] = [_marker(task["drop"], "⚓", "Эвакуаторная площадка")]
				world.hud.notify("Машина на крюке. Везите на эвакуаторную площадку.", 3.0)
		return
	var dp: Vector3 = task["drop"]
	_objective("Отвезите машину на эвакуаторную площадку", dp)
	_set_beacons([[dp, 6.0, 3.0, DEFS["tow"]["color"]]])
	if _in_job_vehicle() and _flat_dist(veh.global_position, dp) < 16.0 and _speed() < 1.5:
		_show_progress("[%s] Отцепить машину" % Settings.binding_text("interact"), 0.0)
		if Input.is_action_just_pressed("interact"):
			var place := veh.global_position + veh.global_basis.z * 8.0
			_release_tow(car, place)
			_complete(70.0 + float(task["dist"]) * 0.06, String(task["reason"]).to_lower())

func _attach_tow(car: Vehicle) -> void:
	car.set_meta("towed", veh)
	car.set_mode(Vehicle.Mode.TRAFFIC)
	car.set_meta("tow_layer", [car.collision_layer, car.collision_mask])
	car.collision_layer = 0
	car.collision_mask = 0
	Audio.play_at("crash_light", car.global_position, -10.0, 0.6)

func _release_tow(car: Vehicle, place: Vector3) -> void:
	if not car.has_meta("towed"):
		return
	car.remove_meta("towed")
	var lm: Array = car.get_meta("tow_layer", [1, 1])
	car.collision_layer = int(lm[0])
	car.collision_mask = int(lm[1])
	var g := world.gen.height_at(place.x, place.z)
	car.global_transform = Transform3D(Basis(Vector3.UP, car.rotation.y), Vector3(place.x, maxf(g, place.y - 1.0) + 0.1, place.z))
	car.indicator = 0
	car.set_mode(Vehicle.Mode.PARKED)

func _tow_follow() -> void:
	if job != "tow" or task.is_empty() or String(task.get("stage", "")) != "deliver" or not is_instance_valid(veh):
		return
	var car_v: Variant = task.get("car")
	if not is_instance_valid(car_v):
		return
	var car: Vehicle = car_v
	# towed car hangs behind the boom: front wheels lifted, rear wheels on the road
	var back := veh.global_basis.z
	var len_t := float(veh.data.get("size", Vector3(2, 2, 7.4)).z)
	var len_c := float(car.data.get("size", Vector3(1.9, 1.4, 4.6)).z)
	var pos := veh.global_position + back * (len_t * 0.5 + len_c * 0.5 + 0.6)
	pos.y = veh.global_position.y + 0.35
	var basis := Basis(Vector3.UP, veh.rotation.y) * Basis(Vector3.RIGHT, -0.12)
	car.global_transform = Transform3D(basis, pos)
	car.traffic_speed = veh.speed

# =================================================================== 9. paramedic
## fires, wrecks, leaks near the city: RescueScene is the task, the shift pays instead of the city
func _gen_fire() -> void:
	task = _new_task_base("fire")
	var dfi := int(task["diff"])
	var m := veh.model_id if is_instance_valid(veh) else "fire"
	var kinds: Array = {"ladder": ["height", "housefire"], "rescuer": ["trapped", "gas", "pipe"]}.get(m, [["carfire", "gas"], ["carfire", "housefire", "pipe"], ["housefire", "trapped"]][dfi])
	var c := {}
	for k in 4:
		c = world.rescue.incident(kinds[_rng.randi() % kinds.size()], [120.0, 220.0, 350.0][dfi], [500.0, 800.0, 1200.0][dfi])
		if not c.is_empty():
			break
	if c.is_empty():
		task = {}
		_next_t = 4.0
		world.hud.notify("Пока тихо: вызовов рядом нет. Подъезжайте ближе к городу.", 3.0)
		return
	task["call"] = c
	c["sev"] = [0.85, 1.05, 1.3][dfi]
	task["name"] = String(Rescue.KINDS[c["k"]]["name"])
	task["markers"] = [_marker(Rescue.call_pos(c), "!", task["name"])]
	world.hud.notify("Вызов: %s. %s" % [Lang.t(task["name"]), Lang.t(String(Rescue.KINDS[c["k"]]["text"]))], 4.0, DEFS["fire"]["color"])

func _tick_fire(_dt: float) -> void:
	var c: Dictionary = task["call"]
	var p := Rescue.call_pos(c)
	var s: Variant = world.rescue.scenes.get(int(c["id"]))
	if s != null and is_instance_valid(s):
		var sc := s as RescueScene
		sc.job = true
		task["seen"] = true
		if sc.over:
			_set_beacons([])
			if sc.share() > 0.25:
				_complete(420.0 + sc.mine * 90.0, "вызов закрыт")
			else:
				_fail("другие справились раньше")
			return
		var near := _flat_dist(_player_pos(), p) < 45.0
		_objective("%s • %d %%" % [Lang.t(String(Rescue.KINDS[c["k"]]["act"])), int(sc.progress() * 100.0)] if near else "Спешите на вызов", p)
		task["on_foot"] = near
		_set_beacons([] if near else [[p, 3.0, 4.0, DEFS["fire"]["color"]]])
		return
	if task.get("seen", false) or not c in Rescue.calls():
		_fail("вы уехали с вызова")
		return
	task["on_foot"] = false
	_objective("Спешите на вызов", p)
	_set_beacons([[p, 3.0, 4.0, DEFS["fire"]["color"]]])

func _gen_paramedic() -> void:
	task = _new_task_base("patient")
	var dfi := int(task["diff"])
	var pos := _sidewalk(_player_pos(), [250.0, 500.0, 900.0][dfi], [600.0, 1100.0, 1700.0][dfi])
	var pat := _spawn_ped(pos, Humanoid.random_look(_rng), "dead", _rng.randf() * TAU)
	task["pat"] = pat
	task["ppos"] = pos
	var by := _spawn_ped(pos + Vector3(1.6, 0, 1.2), Humanoid.random_look(_rng), "wave")
	world.peds.show_bubble(by, "Сюда! Человеку плохо!")
	task["cond"] = 100.0
	task["drain"] = [0.35, 0.6, 0.9][dfi]
	task["stage"] = "reach"
	task["markers"] = [_marker(pos, "+", "Пострадавший")]
	world.hud.notify("Вызов 911: %s. Включите сирену (H)." % ["лёгкая травма", "перелом", "тяжёлое состояние"][dfi], 3.5, DEFS["paramedic"]["color"])

func _tick_paramedic(dt: float) -> void:
	task["cond"] = float(task["cond"]) - float(task["drain"]) * dt
	if is_instance_valid(veh) and float(task.get("hp_last", veh.health)) - veh.health > 20.0:
		task["cond"] = float(task["cond"]) - 8.0
		world.hud.notify("Пациента трясёт! Состояние ухудшается.", 2.0, Color(1, 0.5, 0.4))
	task["hp_last"] = veh.health
	if float(task["cond"]) <= 0.0:
		_fail("пациента не удалось спасти")
		return
	var cond := "  ♥ %d%%" % int(task["cond"])
	if String(task["stage"]) in ["reach", "aid"] and not _client_ok(task["pat"], task["ppos"]):
		_fail("пострадавший погиб до приезда врачей")
		return
	match String(task["stage"]):
		"reach":
			var p: Vector3 = task["ppos"]
			_objective("Приезжайте к пострадавшему" + cond, p)
			_set_beacons([[p, 2.0, 3.0, DEFS["paramedic"]["color"]]])
			if _flat_dist(_player_pos(), p) < 30.0:
				task["stage"] = "aid"
				task["on_foot"] = true
				world.hud.notify("Выйдите и окажите первую помощь (удерживайте E у пострадавшего).", 3.0)
		"aid":
			var p2: Vector3 = task["ppos"]
			_objective("Окажите первую помощь" + cond, p2)
			_set_beacons([[p2, 1.2, 2.0, DEFS["paramedic"]["color"]]])
			if _hold_e("aid", p2, 2.4, [3.0, 4.0, 5.0][int(task["diff"])], "Первая помощь", false, "crouch"):
				var pat: Ped = task["pat"]
				if is_instance_valid(pat):
					world.peds.recycle(pat)
					(task["npcs"] as Array).erase(pat)
				task["cond"] = minf(100.0, float(task["cond"]) + 25.0)
				task["stage"] = "hospital"
				task["on_foot"] = false
				task["er"] = _road_near(world.gen.hub.get("er", world.gen.poi_by_id.get("hospital_castillo", {}).get("pos", _player_pos())), 1.0)[0]
				task["markers"] = [_marker(task["er"], "+", "Приёмное отделение")]
				world.hud.notify("Пациент стабилизирован и в машине. Везите в больницу!", 3.0)
		"hospital":
			var er: Vector3 = task["er"]
			_objective("Доставьте пациента в приёмное отделение" + cond, er)
			_set_beacons([[er, 4.0, 3.0, DEFS["paramedic"]["color"]]])
			if _stop_at("er", er, 16.0, 2.0, "Передача пациента врачам…"):
				_complete(60.0 + float(task["cond"]) * 0.9, "пациент спасён (состояние %d%%)" % int(task["cond"]))

# =================================================================== 10. police
# =================================================================== 9b. doctor
## what the patient complains of -> the right treatment first, then the wrong ones. Difficulty 0..2.
const CASES := [
	[0, "Кашель и насморк второй день, температура 37,3", "Обычная простуда: покой, тёплое питьё, капли", ["Срочная операция", "Антибиотики внутривенно", "Гипс"]],
	[0, "Обгорел на пляже: кожа красная и горячая", "Охладить кожу и нанести мазь от ожогов", ["Горячий компресс", "Гипс", "Антибиотики"]],
	[0, "Порезал палец на кухне, кровь почти остановилась", "Промыть рану и наложить повязку", ["Жгут на плечо", "Капельница", "Массаж сердца"]],
	[0, "После рыбного салата болит живот и тошнит", "Пить воду маленькими глотками, сорбент, диета", ["Обильный ужин", "Обезболивающее и спорт", "Гипс"]],
	[0, "Подвернул ногу на пробежке, лодыжка опухла, наступать может", "Холод, тугая повязка и покой", ["Горячая ванна", "Пробежать ещё раз", "Капли в нос"]],
	[1, "Сыпь и зуд после укуса пчелы, дышит свободно", "Антигистаминное и холод, наблюдать час", ["Антибиотики на месяц", "Согревающая мазь", "Отпустить без лечения"]],
	[1, "Высокая температура 39,5, ломит всё тело, эпидемия в районе", "Грипп: противовирусное, жаропонижающее, постель", ["Капли от насморка и на работу", "Гипс", "Слабительное"]],
	[1, "Упал с лестницы: предплечье согнуто, рукой не шевелит", "Перелом: шина, обезболить и на рентген", ["Вправить рывком на месте", "Растереть мазью", "Горячий компресс"]],
	[1, "Диабетик: дрожит, бледный, холодный пот, давно не ел", "Дать сладкое питьё и проверить сахар", ["Сделать ещё укол инсулина", "Уложить спать", "Обезболивающее"]],
	[1, "На солнце весь день: голова кружится, кожа сухая, 39,0", "Тепловой удар: в тень, охлаждать, поить", ["Укутать одеялом", "Крепкий кофе", "Антибиотики"]],
	[2, "Давящая боль за грудиной, отдаёт в левую руку, холодный пот", "Инфаркт: аспирин, покой, срочно в больницу", ["Таблетка от желудка", "Лёгкая гимнастика", "Отложить до утра"]],
	[2, "Боль внизу живота справа, 38,2, живот твёрдый", "Аппендицит: в операционную, не есть и не пить", ["Грелка на живот", "Слабительное", "Обезболить и ждать неделю"]],
	[2, "Перекосило лицо, речь невнятная, рука не слушается", "Инсульт: срочно в больницу, каждая минута важна", ["Дать поспать", "Массаж лица", "Витамины"]],
	[2, "После ореха отекло горло, хрипит, задыхается", "Анафилаксия: адреналин немедленно и в больницу", ["Капли в нос", "Чай с мёдом", "Подождать, пройдёт само"]],
]

static func medical_case(dfi: int, rng: RandomNumberGenerator) -> Array:
	var list := CASES.filter(func(c: Array) -> bool: return int(c[0]) == dfi)
	return list[rng.randi() % list.size()]

## asks for the treatment; done(right: bool) is called with the answer
func ask_treatment(c: Array, title: String, done: Callable) -> void:
	var opts := [[c[2], true]]
	for x in c[3]:
		opts.append([x, false])
	opts.shuffle()
	var items := [{"text": "Жалобы: " + String(c[1]), "disabled": true, "act": func() -> void: pass}]
	for o in opts:
		var right: bool = o[1]
		items.append({"text": String(o[0]), "right": right, "act": func() -> void:
			world.hud.close_menu()
			done.call(right)})
	world.hud.open_menu(title, items)

func _gen_doctor() -> void:
	task = _new_task_base("call")
	var dfi := int(task["diff"])
	var door := _house_door(_player_pos(), [150.0, 350.0, 600.0][dfi], [700.0, 1300.0, 2000.0][dfi])
	task["ppos"] = door
	task["road"] = _road_near(door, 1.0)[0]
	task["pat"] = _spawn_ped(door, Humanoid.random_look(_rng), "sit" if dfi < 2 else "dead", _rng.randf() * TAU)
	task["case"] = medical_case(dfi, _rng)
	task["cond"] = 100.0
	task["drain"] = [0.12, 0.25, 0.5][dfi]
	task["stage"] = "reach"
	task["markers"] = [_marker(door, "+", "Больной")]
	world.hud.notify("Вызов на дом: %s" % ["ничего срочного", "больному плохо", "очень срочно!"][dfi], 3.5, DEFS["doctor"]["color"])

func _tick_doctor(dt: float) -> void:
	task["cond"] = float(task["cond"]) - float(task["drain"]) * dt
	if float(task["cond"]) <= 0.0:
		_fail("больному стало хуже — его забрала скорая")
		return
	var cond := "  ♥ %d%%" % int(task["cond"])
	var c: Array = task["case"]
	if String(task["stage"]) in ["reach", "exam"] and not _client_ok(task["pat"], task["ppos"]):
		_fail("больного больше нет на месте")
		return
	match String(task["stage"]):
		"reach":
			var p: Vector3 = task["ppos"]
			_objective("Приезжайте к больному" + cond, p)
			_set_beacons([[p, 1.6, 3.0, DEFS["doctor"]["color"]]])
			if _flat_dist(_player_pos(), p) < 45.0:
				task["stage"] = "exam"
				task["on_foot"] = true
		"exam":
			var p2: Vector3 = task["ppos"]
			_objective("Подойдите и осмотрите больного" + cond, p2)
			_set_beacons([[p2, 1.2, 2.0, DEFS["doctor"]["color"]]])
			if world.hud.menu_open():
				return
			if _hold_e("exam", p2, 2.6, 2.5, "Осмотр", false, "crouch"):
				var tid := int(task["diff"])
				var mine := task
				ask_treatment(c, "Осмотр: что назначить?", func(right: bool) -> void:
					if job != "doctor" or task != mine or tid < 0:
						return
					_doctor_answer(right))
		"hospital":
			var er: Vector3 = task["er"]
			_objective("Везите больного в приёмное отделение" + cond, er)
			_set_beacons([[er, 4.0, 3.0, DEFS["doctor"]["color"]]])
			if _stop_at("er", er, 16.0, 2.0, "Передача больного…"):
				_complete(90.0 + float(task["cond"]) * 0.9, "диагноз верный, больной спасён")

func _doctor_answer(right: bool) -> void:
	if not right:
		task["cond"] = float(task["cond"]) - 35.0
		task["wrong"] = int(task.get("wrong", 0)) + 1
		world.hud.notify("Больному стало хуже. Осмотрите его ещё раз и подумайте.", 3.5, Color(1, 0.5, 0.4))
		return
	if int(task["diff"]) < 2:
		_complete((70.0 + float(task["cond"]) * 0.8) * (0.6 if task.has("wrong") else 1.0), "диагноз верный")
		return
	var pat: Variant = task["pat"]
	if is_instance_valid(pat):
		world.peds.recycle(pat)
		(task["npcs"] as Array).erase(pat)
	task["stage"] = "hospital"
	task["on_foot"] = false
	task["er"] = _road_near(world.gen.hub.get("er", world.gen.poi_by_id.get("hospital_castillo", {}).get("pos", _player_pos())), 1.0)[0]
	task["markers"] = [_marker(task["er"], "+", "Приёмное отделение")]
	world.hud.notify("Верно! Больной в вашей машине — в больницу!", 3.0)

func _gen_police() -> void:
	task = _new_task_base("call")
	var dfi := int(task["diff"])
	var r := _rng.randf()
	if not force_kinds.is_empty():
		r = {"patrol": 0.1, "pursuit": 0.5, "thief": 0.9}[String(force_kinds.pop_front())]
	if r < 0.4:
		task["kind"] = "patrol"
		var n: int = [3, 4, 6][dfi]
		var pts := []
		var cur := _player_pos()
		for k in n:
			var rr := _road_spot(cur, 200.0, 450.0)
			pts.append(rr[0])
			cur = rr[0]
		task["pts"] = pts
		task["time"] = 60.0 + n * 40.0
		world.hud.notify("Диспетчер: патрулирование района, %d точек." % n, 3.0, DEFS["police"]["color"])
	elif r < 0.75:
		task["kind"] = "pursuit"
		var rr2 := _road_spot(_player_pos(), 120.0, 260.0)
		var crook := _spawn_car(["bison", "strela", "kronos"][dfi], rr2, Vehicle.Mode.DRIVEN, Color(0.15, 0.15, 0.15))
		crook.npc_driver = true
		var ai := VehicleAI.new()
		ai.set_flee(world.player, [20.0, 26.0, 32.0][dfi])
		crook.ai = ai
		task["crook"] = crook
		task["slow_t"] = 0.0
		task["time"] = 150.0
		world.hud.notify("Диспетчер: всем постам — угнанная машина! Остановите её (тараньте, пока не заглохнет).", 4.0, DEFS["police"]["color"])
	else:
		task["kind"] = "thief"
		var pos := _sidewalk(_player_pos(), 150.0, 400.0)
		var victim := _spawn_ped(pos, Humanoid.random_look(_rng, 1.0), "cower")
		var thief := _spawn_ped(pos + Vector3(2, 0, 0), Humanoid.random_look(_rng, 0.0), "run")
		thief.state = Ped.S.FLEE
		thief.threat = pos
		thief.timer = 9999.0
		thief.speed = [3.2, 3.8, 4.4][dfi]
		task["thief"] = thief
		task["victim"] = victim
		task["on_foot"] = true
		task["time"] = 120.0
		world.peds.show_bubble(victim, "Помогите! Он украл мою сумку!")
		world.hud.notify("Диспетчер: уличная кража. Задержите вора (догоните и нажмите E).", 4.0, DEFS["police"]["color"])

func _tick_police(_dt: float) -> void:
	match String(task["kind"]):
		"patrol":
			var pts: Array = task["pts"]
			if pts.is_empty():
				_complete(40.0 + 15.0 * [3, 4, 6][int(task["diff"])], "район патрулирован")
				return
			var p: Vector3 = pts[0]
			var mk := []
			for q in pts:
				mk.append(_marker(q, "★", "Точка патрулирования"))
			task["markers"] = mk
			_set_beacons([[p, 4.0, 4.0, DEFS["police"]["color"]]])
			_objective("Патрулирование: точка %d" % (int([3, 4, 6][int(task["diff"])]) - pts.size() + 1), p)
			if _in_job_vehicle() and _flat_dist(veh.global_position, p) < 18.0:
				pts.pop_front()
				Audio.play("pickup", -10.0)
		"pursuit":
			var c_v: Variant = task["crook"]
			if not is_instance_valid(c_v):
				_fail("нарушитель скрылся")
				return
			var c: Vehicle = c_v
			task["markers"] = [_marker(c.global_position, "!", "Нарушитель", Color(1, 0.3, 0.3))]
			_set_beacons([[c.global_position + Vector3(0, 2.5, 0), 1.0, 2.0, Color(1, 0.2, 0.2)]])
			var d := c.global_position.distance_to(_player_pos())
			_objective("Остановите нарушителя (%d м, повреждения %d%%)" % [int(d), int(100.0 - c.health / c.max_health * 100.0)], c.global_position)
			if d > 450.0:
				_fail("нарушитель ушёл от погони")
				return
			var stopped := c.health < c.max_health * 0.45 or (c.linear_velocity.length() < 2.0 and d < 25.0)
			task["slow_t"] = float(task["slow_t"]) + get_physics_process_delta_time() if stopped else 0.0
			if float(task["slow_t"]) > 1.5:
				c.ai = null
				c.throttle = 0.0
				c.brake = 1.0
				c.handbrake = true
				c.npc_driver = false
				_complete(130.0, "нарушитель задержан")
		"thief":
			var th: Ped = task["thief"]
			if not is_instance_valid(th) or not world.peds.peds.has(th):
				_fail("вор скрылся")
				return
			task["markers"] = [_marker(th.global_position, "!", "Вор", Color(1, 0.3, 0.3))]
			_set_beacons([[th.global_position + Vector3(0, 2.2, 0), 0.6, 1.0, Color(1, 0.2, 0.2)]])
			var d2 := th.global_position.distance_to(_player_pos())
			_objective("Задержите вора (%d м)" % int(d2), th.global_position)
			if d2 > 250.0:
				_fail("вор скрылся")
				return
			if (world.player.vehicle == null and d2 < 2.2 and Input.is_action_just_pressed("interact")) or th.health < 100.0:
				th.state = Ped.S.HANDS_UP
				th.timer = 9999.0
				th.play("hands_up")
				world.peds.show_bubble(th, "Ладно, ладно! Сдаюсь!")
				_complete(80.0, "вор задержан")
			elif world.player.vehicle == null and d2 < 2.2:
				_show_progress("[%s] Задержать" % Settings.binding_text("interact"), 0.0)

# =================================================================== 11. garbage
func _gen_garbage() -> void:
	task = _new_task_base("bins")
	var dfi := int(task["diff"])
	var n: int = [4, 6, 9][dfi]
	var bins := []
	var cur := _player_pos()
	for k in n:
		var rr := _road_spot(cur, 120.0, 300.0)
		var p: Vector3 = rr[0]
		var yaw := float(rr[1])
		var side := Vector3(cos(yaw), 0, -sin(yaw))
		var bp := p + side * 3.0
		bp.y = world.gen.height_at(bp.x, bp.z) + 0.15
		bins.append(bp)
		task["nodes"].append(_bin_mesh(bp, yaw))
		cur = p
	task["bins"] = bins
	task["done_bins"] = 0
	task["stage"] = "collect"
	task["time"] = 80.0 + n * 45.0
	task["base"] = _road_near(world.gen.hub.get("depot", _player_pos()), 1.0)[0]
	world.hud.notify("Маршрут вывоза мусора: %d контейнеров. Останавливайтесь рядом с каждым." % n, 3.5, DEFS["garbage"]["color"])

func _bin_mesh(p: Vector3, yaw: float) -> MeshInstance3D:
	var mb := MeshBuilder.new()
	mb.col = Color(0.15, 0.45, 0.2)
	mb.add_box(Vector3(-0.9, 0.1, -0.6), Vector3(0.9, 1.3, 0.6))
	mb.col = Color(0.1, 0.3, 0.12)
	mb.add_box(Vector3(-0.95, 1.3, -0.65), Vector3(0.95, 1.4, 0.65))
	mb.col = Color(0.1, 0.1, 0.1)
	for sx: float in [-0.7, 0.7]:
		mb.add_box(Vector3(sx - 0.08, 0.0, -0.5), Vector3(sx + 0.08, 0.16, -0.3))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	mi.visibility_range_end = 250.0
	add_child(mi)
	mi.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
	return mi

func _tick_garbage(_dt: float) -> void:
	var bins: Array = task["bins"]
	if String(task["stage"]) == "collect":
		if bins.is_empty():
			task["stage"] = "unload"
			task["markers"] = [_marker(task["base"], "♻", "База: выгрузка")]
			world.hud.notify("Кузов полон. Возвращайтесь на базу для выгрузки.", 3.0)
			return
		var mk := []
		var bcn := []
		var near: Vector3 = bins[0]
		for b in bins:
			mk.append(_marker(b, "♻", "Контейнер"))
			bcn.append([b, 1.3, 2.2, DEFS["garbage"]["color"]])
			if (b as Vector3).distance_to(_player_pos()) < near.distance_to(_player_pos()):
				near = b
		task["markers"] = mk
		_set_beacons(bcn)
		_objective("Заберите мусор: контейнеров осталось %d" % bins.size(), near)
		if _stop_at("bin%d" % int(near.x * 10.0), near, 9.0, 2.0, "Погрузка контейнера…"):
			var idx := bins.find(near)
			bins.remove_at(idx)
			task["done_bins"] = int(task["done_bins"]) + 1
			for n in task["nodes"]:
				if is_instance_valid(n) and (n as Node3D).global_position.distance_to(near) < 0.5:
					(n as Node3D).rotation.z = 0.0
					(n as Node3D).scale = Vector3(1.0, 0.75, 1.0)
			Audio.play("crash_light", -14.0)
	else:
		var b0: Vector3 = task["base"]
		_objective("Выгрузите мусор на базе", b0)
		_set_beacons([[b0, 5.0, 3.0, DEFS["garbage"]["color"]]])
		if _stop_at("unload", b0, 16.0, 3.5, "Выгрузка…"):
			_complete(40.0 + 16.0 * int(task["done_bins"]), "%d контейнеров" % int(task["done_bins"]))

# =================================================================== 12. heli tours
func _gen_heli() -> void:
	task = _new_task_base("tour")
	var dfi := int(task["diff"])
	var sights := _sights()
	sights.shuffle()
	var n: int = [2, 3, 5][dfi]
	task["sights"] = sights.slice(0, mini(n, sights.size()))
	task["pad"] = world.gen.hub.get("helipad", _player_pos())
	task["stage"] = "fly"
	task["time"] = 120.0 + n * 70.0
	task["bumps"] = 0
	world.hud.notify("Экскурсия для %d туристов: %d достопримечательностей. Пролетите сквозь отметки и посадите вертолёт на площадку." % [_rng.randi_range(2, 4), n], 5.0, DEFS["heli"]["color"])

func _sights() -> Array:
	var g := world.gen
	var out := []
	var kt: Dictionary = g.poi_by_id.get("kane_tower", {})
	if kt.has("roof"):
		out.append(["Башня Кейна", (kt["roof"] as Vector3) + Vector3(0, 40.0, 0)])
	for sp in g.specials:
		match String(sp["type"]):
			"sign": out.append(["Надпись SAN MIRADO", (sp["pos"] as Vector3) + Vector3(0, g.height_at((sp["pos"] as Vector3).x, (sp["pos"] as Vector3).z) + 60.0, 0)])
			"pier": out.append(["Пирс и колесо обозрения", Vector3(float(sp["x0"]) + 120.0, 70.0, float(sp["z"]))])
			"port": out.append(["Портовые краны", Vector3(760.0, 80.0, float(sp["quay_z"]))])
			"radio_tower": out.append(["Радиовышка Сьерра-Верде", (sp["pos"] as Vector3) + Vector3(0, g.height_at((sp["pos"] as Vector3).x, (sp["pos"] as Vector3).z) + 90.0, 0)])
	out.append(["Ветряная ферма", Vector3(-200.0, g.height_at(-200.0, -2650.0) + 90.0, -2650.0)])
	out.append(["Аэропорт", Vector3(-2000.0, 70.0, 1900.0)])
	return out

func _tick_heli(_dt: float) -> void:
	if veh.kind != "heli":
		return
	if float(task.get("hp_last", veh.health)) - veh.health > 15.0:
		task["bumps"] = int(task["bumps"]) + 1
		world.hud.notify("Туристы в ужасе! Летите плавнее.", 2.0, Color(1, 0.5, 0.4))
	task["hp_last"] = veh.health
	var sights: Array = task["sights"]
	if String(task["stage"]) == "fly":
		if sights.is_empty():
			task["stage"] = "land"
			task["markers"] = [_marker(task["pad"], "H", "Вертолётная площадка")]
			world.hud.notify("Экскурсия окончена. Посадите вертолёт на площадку.", 3.0)
			return
		var s: Array = sights[0]
		var p: Vector3 = s[1]
		var mk := []
		for q in sights:
			mk.append(_marker(q[1], "◎", String(q[0])))
		task["markers"] = mk
		_set_beacons([[Vector3(p.x, p.y - 30.0, p.z), 30.0, 60.0, DEFS["heli"]["color"]]])
		_objective("Пролетите над: %s (%d м)" % [s[0], int(veh.global_position.distance_to(p))], p)
		if _flat_dist(veh.global_position, p) < 45.0 and absf(veh.global_position.y - p.y) < 55.0:
			sights.pop_front()
			world.hud.notify("Туристы фотографируют: «%s»!" % s[0], 2.5, DEFS["heli"]["color"])
			Audio.play("pickup", -6.0)
	else:
		var pad: Vector3 = task["pad"]
		_objective("Посадите вертолёт на площадку", pad)
		_set_beacons([[pad, 9.0, 2.0, DEFS["heli"]["color"]]])
		if _flat_dist(veh.global_position, pad) < 14.0 and veh.global_position.y - pad.y < 3.0 and veh.linear_velocity.length() < 2.0:
			var k := clampf(1.0 - int(task["bumps"]) * 0.2, 0.4, 1.0)
			_complete((100.0 + 60.0 * [2, 3, 5][int(task["diff"])]) * k, "экскурсия%s" % ("" if int(task["bumps"]) == 0 else ", туристы недовольны тряской"))

# =================================================================== 14. rescue by helicopter
const HOVER := 26.0                # the rope of the winch is that long

func _gen_rescue() -> void:
	task = _new_task_base("rescue")
	var dfi := int(task["diff"])
	var from: Vector3 = Rotor.pad("hosp")["pos"]
	var q := _trouble(from, [500.0, 1200.0, 2200.0][dfi], [1500.0, 2600.0, 4200.0][dfi])
	var pos: Vector3 = q[0]
	task["ppos"] = pos
	task["sea"] = q[1]
	task["cond"] = 100.0
	task["drain"] = [0.22, 0.32, 0.42][dfi]
	task["stage"] = "reach"
	task["rope"] = 0.0
	task["markers"] = [_marker(pos, "+", "Пострадавший")]
	var n := Node3D.new()
	world.add_child(n)
	n.global_position = pos
	(task["nodes"] as Array).append(n)
	if bool(q[1]):
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 1.5
		sh.height = 0.4
		cs.shape = sh
		cs.position.y = -0.2
		body.add_child(cs)
		n.add_child(body)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.15
		tm.outer_radius = 1.65
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(1.0, 0.42, 0.05)
		tm.material = mt
		ring.mesh = tm
		n.add_child(ring)
		var flo := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.3
		cm.bottom_radius = 1.3
		cm.height = 0.08
		var mt2 := StandardMaterial3D.new()
		mt2.albedo_color = Color(0.15, 0.17, 0.2)
		cm.material = mt2
		flo.mesh = cm
		flo.position.y = -0.04
		n.add_child(flo)
	var rope := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.05
	rm.bottom_radius = 0.05
	rm.height = 1.0
	rm.radial_segments = 5
	var rmt := StandardMaterial3D.new()
	rmt.albedo_color = Color(0.95, 0.8, 0.2)
	rm.material = rmt
	rope.mesh = rm
	rope.visible = false
	n.add_child(rope)
	task["line"] = rope
	task["pat"] = _spawn_ped(pos + Vector3(0, 0.02, 0), Humanoid.random_look(_rng), "wave", _rng.randf() * TAU)
	world.hud.notify(["Вызов 911: турист сорвался на склоне.", "Сигнал SOS: человек на спасательном плоту."][int(bool(q[1]))], 4.0, DEFS["rescue"]["color"])

## a place where people get into trouble: [position, is it at sea]
func _trouble(from: Vector3, min_d: float, max_d: float) -> Array:
	var g := world.gen
	var sea := _rng.randf() < 0.5
	if not force_kinds.is_empty():
		sea = String(force_kinds.pop_front()) == "sea"
	for k in 400:
		if k == 300:
			sea = not sea
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(min_d, max_d + 12.0 * (k % 300))          # (farther and farther until there is a place)
		var x := from.x + cos(a) * d
		var z := from.z + sin(a) * d
		if absf(x) > WorldGen.HALF - 150.0 or absf(z) > WorldGen.HALF - 150.0:
			continue
		var h := g.height_at(x, z)
		if sea and h < -5.0:
			var free := true
			for i in 8:
				free = free and g.height_at(x + cos(i * PI * 0.25) * 60.0, z + sin(i * PI * 0.25) * 60.0) < -2.5
			if free:
				return [Vector3(x, 0.32, z), true]
		elif not sea and h > 45.0 and not WorldGen.is_city(WorldGen.district_at(x, z)):
			var steep := maxf(absf(g.height_at(x + 3.0, z) - h), absf(g.height_at(x, z + 3.0) - h)) / 3.0
			if steep < 0.4 and (g.nearest_road_point(Vector3(x, h, z))[2] as Vector3).distance_to(Vector3(x, h, z)) > 45.0:
				return [Vector3(x, h, z), false]
	return [_sidewalk(from, min_d, max_d), false]

func _tick_rescue(dt: float) -> void:
	task["cond"] = float(task["cond"]) - float(task["drain"]) * dt
	if float(task.get("hp_last", veh.health)) - veh.health > 20.0:
		task["cond"] = float(task["cond"]) - 8.0
	task["hp_last"] = veh.health
	if float(task["cond"]) <= 0.0:
		_fail("помощь пришла слишком поздно")
		return
	var cond := "  ♥ %d%%" % int(task["cond"])
	if String(task["stage"]) == "reach":
		var p: Vector3 = task["ppos"]
		if not _client_ok(task["pat"], p):
			_fail("пострадавший погиб")
			return
		var at := veh.global_position
		var up := at.y - p.y
		_set_beacons([[p, 3.0, 40.0, DEFS["rescue"]["color"]]])
		var rope: MeshInstance3D = task["line"]
		var over := _flat_dist(at, p) < 7.0 and up > 4.0 and up < HOVER and veh.linear_velocity.length() < 5.0
		task["rope"] = clampf(float(task["rope"]) + dt * (0.28 if over else -0.5), 0.0, 1.0)
		var r: float = task["rope"]
		if over:
			_set_beacons([])
			_objective("Держитесь на месте: лебёдка работает" + cond, p)
			_show_progress("Лебёдка", r)
		elif _flat_dist(at, p) < 60.0:
			_objective(("Зависните над человеком, высота от 4 до %d м (сейчас %d)" % [int(HOVER), int(up)]) + cond, p)
		else:
			_objective("Летите к пострадавшему" + cond, p)
		# down with the rope, up with the man
		var pat := task["pat"] as Ped
		var down := minf(r * 2.0, 1.0)
		var lift := clampf(r * 2.0 - 1.0, 0.0, 1.0)
		var foot := lerpf(up - 0.4, 1.9, down) if lift <= 0.0 else lerpf(1.9, up - 0.6, lift)
		rope.visible = r > 0.01 and up > 2.0
		if rope.visible:
			var top := at + Vector3(0, 0.6, 0)
			var low := Vector3(p.x, p.y + foot, p.z)
			rope.global_position = (top + low) * 0.5
			var v := top - low
			rope.global_basis = Basis(Quaternion(Vector3.UP, v.normalized())) * Basis.from_scale(Vector3(1, maxf(v.length(), 0.1), 1))
		if lift > 0.0:
			pat.global_position = p + Vector3(0, foot - 1.9, 0)
		if r >= 1.0:
			world.peds.recycle(pat)
			(task["npcs"] as Array).erase(pat)
			for n in task["nodes"]:
				if is_instance_valid(n):
					(n as Node).queue_free()
			(task["nodes"] as Array).clear()
			task["cond"] = minf(100.0, float(task["cond"]) + 20.0)
			task["stage"] = "hospital"
			task["markers"] = [_marker(Rotor.pad("hosp")["pos"], "+", "Крыша больницы")]
			Audio.play("pickup", -6.0)
			world.hud.notify("Пострадавший на борту. На крышу больницы, скорее!", 3.0)
	else:
		var pad: Vector3 = Rotor.pad("hosp")["pos"]
		_objective("Посадите вертолёт на крышу больницы" + cond, pad)
		_set_beacons([[pad, 9.0, 2.0, DEFS["rescue"]["color"]]])
		if absf(veh.global_position.y - pad.y) < 2.5 and _stop_at("roof", pad, 9.0, 1.5, "Передача пациента врачам…"):
			Progress.count("rescued")
			_complete(260.0 + 140.0 * int(task["diff"]) + float(task["cond"]) * 1.6 + _flat_dist(task["ppos"], pad) * 0.05, "человек спасён (состояние %d%%)" % int(task["cond"]))
