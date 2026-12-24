class_name Cheats
extends Node
## Everything the cheat window can do — each call changes the real game state and reports
## success or failure through `message` (and a HUD notification).

signal message(text: String, ok: bool)

const MAX_PEDS := 40
const MAX_CARS := 25
## NPC types: id -> [name, look role, female chance]
const NPC_TYPES := [
	["random", "Случайный прохожий", "", 0.5], ["man", "Прохожий (мужчина)", "", 0.0], ["woman", "Прохожая (женщина)", "", 1.0],
	["rich", "Богач из Эльдорадо-Хиллз", "rich", 0.5], ["beach", "Отдыхающий с пляжа", "beach", 0.5],
	["doctor", "Врач", "doctor", 0.4], ["nurse", "Медсестра", "nurse", 0.8], ["patient", "Пациент", "patient", 0.5],
	["paramedic", "Парамедик", "paramedic", 0.3], ["cop", "Полицейский (NPC)", "cop", 0.2], ["worker", "Строитель", "worker", 0.1],
	["mechanic", "Механик", "mechanic", 0.1], ["taxi_driver", "Таксист", "taxi_driver", 0.2], ["thug", "Бандит", "thug", 0.1],
	["business", "Бизнесмен", "business", 0.3], ["sport", "Спортсмен", "sport", 0.5],
]
const BEHAVIORS := [["friendly", "Дружелюбный (идёт за вами, защищает)"], ["neutral", "Нейтральный (гуляет рядом)"], ["hostile", "Враждебный (нападает на вас)"]]
const PLACES := [
	["autoshop_castillo", "Автомастерская «Кастильо Кастомс»"], ["hospital_castillo", "Больница Святой Марии"],
	["police_castillo", "Полицейский участок «Кастильо»"], ["gas_hub", "Заправка «Петро» (Кастильо)"], ["jobcenter", "Биржа труда"],
	["safehouse_rustside", "Ваша квартира (Ржавый квартал)"], ["hospital_central", "Центральная больница"],
	["police_downtown", "Полиция Даунтауна"], ["kane_tower", "Башня Кейна"], ["bank", "Банк «Сан-Мирадо Траст»"],
	["dealer_midtown", "Автосалон «Премиум Моторс»"], ["mall_mirado", "ТЦ «Мирадо Плаза»"], ["airport", "Аэропорт"],
	["hangar", "Ангар №3 (вертолёты и самолёты)"], ["marina", "Яхт-клуб «Марина»"], ["beach_hideout", "Пляж Корал-Бич (убежище Нины)"],
	["port_warehouse", "Порт: склад №7"],
]

var world: GameWorld
var inf_stamina := false
var invisible := false
var police_off := false
var peds: Array = []       # [Ped, behaviour]
var cars: Array = []       # Vehicle
var last_text := ""
var last_ok := true
var _t := 0.0
var _rng := RandomNumberGenerator.new()

func setup(w: GameWorld) -> void:
	world = w
	_rng.randomize()

# ---------------------------------------------------------------- kept from one evening to the next
## [key, name, the switch]
const KEPT := [["god", "Бессмертие"], ["police_off", "Полиция отключена"], ["stamina", "Бесконечная выносливость"], ["invisible", "Невидимость"], ["time_paused", "Время остановлено"],
	["car_god", "Неуязвимость транспорта"], ["car_speed", "Скорость транспорта"], ["emp_mats", "Бесконечные материалы и краска"], ["emp_room", "Бесконечное место на складах"], ["emp_speed", "Скорость завода"]]
var _quiet := false

## a switch of the window: written to the settings of this computer at once (leaving the game without saving does not lose
## it). In a shared world nothing is kept: there everybody starts with the same
func _keep(key: String, v: Variant) -> void:
	if _quiet or Net.in_session():
		return
	var d: Dictionary = (Settings.g("cheats") as Dictionary).duplicate()
	d[key] = v
	Settings.data["cheats"] = d
	Settings.save_config()

## the next game: everything as it was left. Without the window nothing comes on (nobody could switch it off again)
func restore() -> void:
	var d: Variant = Settings.g("cheats")
	if not d is Dictionary or (d as Dictionary).is_empty() or not bool(Settings.g("cheat_window")) or Net.in_session():
		return
	_quiet = true
	var on := []
	for k: Array in KEPT:
		if not (d as Dictionary).has(k[0]):
			continue
		var v: Variant = d[k[0]]
		match String(k[0]):
			"god": if bool(v): set_god(true)
			"police_off": if bool(v): set_police_off(true)
			"stamina": if bool(v): set_inf_stamina(true)
			"invisible": if bool(v): set_invisible(true)
			"time_paused": if bool(v): set_time_paused(true)
			"car_god": set_car_god(bool(v))
			"car_speed": set_car_speed(float(v))
			"emp_mats": if EmpireCheat.mats() != bool(v): empire_mats(bool(v))
			"emp_room": if EmpireCheat.room() != bool(v): empire_room(bool(v))
			"emp_speed": if EmpireCheat.speed() != int(v): empire_speed(int(v))
		if v is bool and v or not v is bool and float(v) > 1.0:
			on.append(Lang.t(String(k[1])) + ("" if v is bool else " ×%s" % str(snappedf(float(v), 0.1)).trim_suffix(".0")))
	_quiet = false
	if not on.is_empty():
		world.hud.notify(Lang.t("Окно читера, как в прошлый раз:") + " " + ", ".join(on), 6.0, Color(0.45, 1.0, 0.55))

func msg(text: String, ok := true) -> bool:
	if _quiet:
		return ok
	last_text = text
	last_ok = ok
	message.emit(text, ok)
	world.hud.notify(("✔ " if ok else "✖ ") + text, 2.5, Color(0.45, 1.0, 0.55) if ok else Color(1.0, 0.45, 0.4))
	if not ok:
		Audio.play("ui_error", -8.0)
	return ok

# ================================================================ money
func add_money(amount: int) -> bool:
	if amount <= 0:
		return msg("Введите сумму больше нуля", false)
	amount = mini(amount, Game.MAX_MONEY - Game.money)      # the last sum fills up to the limit
	if amount <= 0:
		return msg("Это максимум: $%s" % _fmt(Game.MAX_MONEY), false)
	Game.add_money(amount, "Чит: деньги")
	return msg("Выдано $%s" % _fmt(amount))

func set_money(amount: int) -> bool:
	if amount < 0:
		return msg("Сумма не может быть отрицательной", false)
	amount = mini(amount, Game.MAX_MONEY)
	var delta := amount - Game.money
	Game.money = amount
	Game.money_changed.emit(Game.money, 0)
	return msg("Баланс установлен: $%s (%s$%s)" % [_fmt(amount), "+" if delta >= 0 else "−", _fmt(absi(delta))])

func zero_money() -> bool:
	return set_money(0)

static func parse_amount(t: String) -> int:
	var clean := ""
	for ch in t.strip_edges():
		if ch >= "0" and ch <= "9":
			clean += ch
	if clean.is_empty():
		return -1
	return mini(int(clean), Game.MAX_MONEY) if clean.length() <= 18 else Game.MAX_MONEY

static func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

# ================================================================ where to spawn
## "player" (in front of the player), "marker" (GPS marker) or "aim" (where the camera looks)
func spot(where: String) -> Array:
	var pl := world.player
	match where:
		"marker":
			if world.hud.waypoint == Vector3.INF:
				return []
			var m := world.hud.waypoint
			return [m, pl.yaw]
		"aim":
			var cam := get_viewport().get_camera_3d()
			if cam == null:
				return []
			var from := cam.global_position
			var to := from - cam.global_basis.z * 150.0
			var q := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
			q.exclude = [pl.get_rid()] + ([pl.vehicle.get_rid()] if pl.vehicle else [])
			var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty():
				return []
			return [hit["position"], cam.global_rotation.y]
	var fwd := -pl.global_basis.z if pl.vehicle == null else -pl.vehicle.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var base := (pl.vehicle.global_position if pl.vehicle else pl.global_position) + fwd * (4.0 if pl.vehicle == null else 7.5)
	return [base, atan2(-fwd.x, -fwd.z)]

func _ground(p: Vector3) -> float:
	var g := GameWorld.ground_at(p + Vector3(0, 4.0, 0))
	if is_nan(g):
		g = world.gen.height_at(p.x, p.z)
	return g

# ================================================================ NPC
func npc_name(type_id: String) -> String:
	for t in NPC_TYPES:
		if t[0] == type_id:
			return t[1]
	return type_id

func _npc_look(type_id: String) -> Dictionary:
	for t in NPC_TYPES:
		if t[0] == type_id:
			var role: String = t[2]
			var lk := Humanoid.random_look(_rng, float(t[3]), WorldGen.D.HILLS if role == "rich" else -1)
			match role:
				"":
					pass
				"beach":
					lk["shirt"] = Color.from_hsv(_rng.randf(), 0.6, 0.95)
					lk["sleeves"] = 0
					lk["legs"] = 0
				"thug":
					lk["shirt"] = Color(0.08, 0.08, 0.09)
					lk["pants"] = Color(0.12, 0.12, 0.14)
					lk["hat"] = true
					lk["hat_color"] = Color(0.6, 0.05, 0.05)
				"business":
					lk["shirt"] = Color(0.15, 0.17, 0.22)
					lk["pants"] = Color(0.12, 0.13, 0.16)
					lk["sleeves"] = 2
				"sport":
					lk["shirt"] = Color(0.95, 0.3, 0.1)
					lk["pants"] = Color(0.1, 0.1, 0.12)
					lk["sleeves"] = 0
					lk["legs"] = 0
				"rich":
					pass
				_:
					lk = ServiceHub.look_for(role, _rng)
			return lk
	return Humanoid.random_look(_rng)

func spawn_npcs(type_id: String, count: int, behavior: String, where: String) -> bool:
	count = clampi(count, 1, 20)
	_prune()
	if peds.size() + count > MAX_PEDS:
		return msg("Слишком много созданных NPC (максимум %d). Удалите часть." % MAX_PEDS, false)
	if world.interactions.inside != null:
		return msg("Нельзя создавать NPC внутри помещения", false)
	var sp := spot(where)
	if sp.is_empty():
		return msg("Не выбрано место: %s" % ("поставьте метку на карте (M)" if where == "marker" else "наведите камеру на землю"), false)
	var base: Vector3 = sp[0]
	for i in count:
		var a := TAU * i / maxf(count, 1) + _rng.randf() * 0.3
		var r := 0.0 if count == 1 else 1.4 + 0.25 * i
		var p := base + Vector3(cos(a), 0, sin(a)) * r
		p.y = _ground(p) + 0.05
		var ped := world.peds.spawn_npc(p, _npc_look(type_id), "cheat")
		ped.rotation.y = world.player.rotation.y + PI
		ped.set_meta("cheat_behavior", behavior)
		match behavior:
			"hostile":
				ped.set_meta("hostile", true)
				ped.state = Ped.S.FIGHT
				ped.timer = 1e9
				ped.bark("angry")
			"friendly":
				ped.play("wave")
			_:
				ped.play(["idle", "phone", "talk"][_rng.randi() % 3])
		peds.append([ped, behavior])
	return msg("Создано NPC: %d × «%s» (%s)" % [count, npc_name(type_id), _behavior_name(behavior)])

func _behavior_name(b: String) -> String:
	for x in BEHAVIORS:
		if x[0] == b:
			return String(x[1]).split(" (")[0].to_lower()
	return b

func delete_npcs() -> bool:
	_prune()
	var n := peds.size()
	for e in peds:
		world.peds.recycle(e[0])
	peds.clear()
	return msg("Удалено созданных NPC: %d" % n) if n > 0 else msg("Нет созданных NPC", false)

func delete_nearest_npc() -> bool:
	var p := world.peds.nearest_ped(world.player.global_position, 30.0, false)
	if p == null or p.cop and p.mission_tag != "cheat":
		return msg("Рядом нет NPC (30 м)", false)
	if p.mission_tag in ["mission", "job"]:
		return msg("Этот NPC участвует в задании — удалить нельзя", false)
	world.peds.recycle(p)
	_prune()
	return msg("Ближайший NPC удалён")

func _prune() -> void:
	for i in range(peds.size() - 1, -1, -1):
		var p: Ped = peds[i][0]
		if not is_instance_valid(p) or not world.peds.peds.has(p) or p.mission_tag != "cheat":
			peds.remove_at(i)
	for i in range(cars.size() - 1, -1, -1):
		if not is_instance_valid(cars[i]):
			cars.remove_at(i)

## friendly NPCs follow and defend the player, neutral ones stroll nearby, hostile ones keep attacking
func _tick_npcs() -> void:
	var pl := world.player
	if pl == null:
		return
	var pp := pl.global_position
	for e in peds:
		var p: Ped = e[0]
		if not is_instance_valid(p) or not p.is_alive():
			continue
		match String(e[1]):
			"friendly":
				var target: Ped = null
				for o in peds:
					var q: Ped = o[0]
					if String(o[1]) == "hostile" and is_instance_valid(q) and q.is_alive() and q.global_position.distance_to(p.global_position) < 14.0:
						target = q
						break
				if target:
					if target.global_position.distance_to(p.global_position) > 1.4:
						p.state = Ped.S.GOTO
						p.target = target.global_position
						p.speed = 4.5
					else:
						p.state = Ped.S.IDLE
						p.play("punch")
						target.take_hit(8.0, p.global_position, false)
				elif pl.vehicle == null and p.global_position.distance_to(pp) > 4.5:
					p.state = Ped.S.GOTO
					p.target = pp + (p.global_position - pp).normalized() * 2.5
					p.speed = 3.0 if p.global_position.distance_to(pp) < 15.0 else 5.0
			"neutral":
				if p.state == Ped.S.IDLE and _rng.randf() < 0.15:
					p.state = Ped.S.GOTO
					var a := _rng.randf() * TAU
					p.target = p.global_position + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(3.0, 8.0)
					p.target.y = _ground(p.target) + 0.05
					p.speed = 1.3
			"hostile":
				if p.state not in [Ped.S.FIGHT, Ped.S.KNOCKED, Ped.S.DEAD]:
					p.state = Ped.S.FIGHT
					p.timer = 1e9

# ================================================================ vehicles
func vehicle_list() -> Array:
	var out := []
	for id in VehicleCatalog.ids():
		var sp := VehicleCatalog.spec(id)
		out.append([id, String(sp["name"]), String(sp["kind"])])
	out.sort_custom(func(a: Array, b: Array) -> bool: return String(a[1]) < String(b[1]))
	return out

func spawn_vehicles(model: String, count: int, where: String, enter: bool) -> bool:
	if not VehicleCatalog.all().has(model):
		return msg("Такой модели нет", false)
	count = clampi(count, 1, 10)
	_prune()
	if cars.size() + count > MAX_CARS:
		return msg("Слишком много созданного транспорта (максимум %d). Удалите часть." % MAX_CARS, false)
	if world.interactions.inside != null:
		return msg("Нельзя создавать транспорт внутри помещения", false)
	var sp := spot(where)
	if sp.is_empty():
		return msg("Не выбрано место: %s" % ("поставьте метку на карте (M)" if where == "marker" else "наведите камеру на землю"), false)
	var spec := VehicleCatalog.spec(model)
	var kind := String(spec["kind"])
	var base: Vector3 = sp[0]
	var yaw := float(sp[1])
	var vsize: Vector3 = VehicleCatalog.build(model).get("size", Vector3(2, 1.5, 4.5))
	if where == "player":
		# far enough in front that the new vehicle does not touch the player (or the player's car)
		var pl0 := world.player
		var me := pl0.vehicle.global_position if pl0.vehicle else pl0.global_position
		var my_len := float(pl0.vehicle.data.get("size", Vector3(2, 1.5, 4.5)).z) * 0.5 if pl0.vehicle else 0.5
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
		base = me + fwd * (my_len + vsize.z * 0.5 + (2.5 if kind not in ["heli", "plane"] else 8.0))
	if where == "marker":
		# on a road next to the marker, aligned with it
		var rp := world.gen.nearest_road_point(base)
		if int(rp[0]) >= 0 and (rp[2] as Vector3).distance_to(base) < 60.0 and kind != "boat":
			base = rp[2]
			var dir := world.gen.edge_dir(int(rp[0]), world.gen.edges[int(rp[0])]["a"])
			yaw = atan2(-dir.x, -dir.z)
	if kind == "boat" and world.gen.height_at(base.x, base.z) > -0.8:
		return msg("Лодку можно создать только на воде: поставьте метку на воде или наведите камеру на воду", false)
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var width := vsize.x + (1.6 if kind not in ["heli", "plane"] else 12.0)
	# the whole row must fit on free, level ground; otherwise use the nearest road
	if kind not in ["boat"] and not _row_free(base, yaw, right, width, count, vsize):
		var rp := world.gen.nearest_road_point(base)
		if int(rp[0]) >= 0 and (rp[2] as Vector3).distance_to(base) < 120.0:
			base = rp[2]
			var dir := world.gen.edge_dir(int(rp[0]), world.gen.edges[int(rp[0])]["a"])
			yaw = atan2(-dir.x, -dir.z)
			right = Vector3(cos(yaw), 0, -sin(yaw))
			if not _row_free(base, yaw, right, width, count, vsize):
				return msg("Здесь нет места для транспорта — выберите другое место", false)
		else:
			return msg("Здесь нет места для транспорта — выберите другое место", false)
	var made: Array = []
	for i in count:
		var off := (i - (count - 1) * 0.5) * width
		var p := base + right * off
		var y := 0.25 if kind == "boat" else _ground(p) + (0.6 if kind != "heli" else 0.4)
		p.y = y
		var v := world.spawner.spawn(model, p, yaw, Vehicle.Mode.DRIVEN if kind != "boat" else Vehicle.Mode.WRECK)
		v.set_mode(Vehicle.Mode.DRIVEN)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		v.throttle = 0.0
		v.brake = 1.0
		v.handbrake = true
		v.refuel_full()
		v.set_meta("free", true)
		v.set_meta("mission", "cheat")
		cars.append(v)
		made.append(v)
	if enter and not made.is_empty():
		var pl := world.player
		if pl.vehicle:
			pl.exit_vehicle(true)
		var first: Vehicle = made[0]
		pl.global_position = first.global_position - first.global_basis.x * 2.5 + Vector3(0, 0.3, 0)
		pl.enter_vehicle(first)
	return msg("Создано: %d × %s%s" % [count, spec["name"], " — вы за рулём" if enter else ""])

## true if every vehicle of the row has room (no walls / props) and the ground is not too steep
func _row_free(base: Vector3, yaw: float, right: Vector3, width: float, count: int, vsize: Vector3) -> bool:
	var space := world.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(vsize.x * 0.9, maxf(vsize.y - 0.4, 0.6), vsize.z * 0.9)
	for i in count:
		var p := base + right * ((i - (count - 1) * 0.5) * width)
		var g := _ground(p)
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
		var gf := _ground(p + fwd * vsize.z * 0.45)
		var gb := _ground(p - fwd * vsize.z * 0.45)
		if absf(gf - gb) > vsize.z * 0.25:
			return false   # too steep
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, g + 0.55 + box.size.y * 0.5, p.z))
		q.collision_mask = Layers.WORLD | Layers.PROP
		q.exclude = [world.player.get_rid()]
		if not space.intersect_shape(q, 1).is_empty():
			return false
	return true

# ================================================================ the player's own make («Мои машины»)
## the called car of a model (there is only one of each: a new call brings it again)
func called(id: String) -> Vehicle:
	for v in cars:
		if is_instance_valid(v) and not (v as Vehicle).is_queued_for_deletion() and String((v as Vehicle).get_meta("mine", "")) == id:
			return v
	return null

func called_count() -> int:
	return cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and not (v as Vehicle).is_queued_for_deletion() and (v as Vehicle).has_meta("mine")).size()

## puts a car of the player's own make beside the player, ready to drive, with everything the constructor saved
func call_own(id: String, enter := false) -> bool:
	var d := AutoBrand.model(id)
	if d.is_empty() or bool(d.get("gone", false)):
		return msg("Этой машины больше нет в конструкторе", false)
	var pl := world.player
	if pl.dead:
		return msg("Сначала придите в себя", false)
	if world.interactions.inside != null:
		return msg("Выйдите на улицу: в помещении машине нет места", false)
	if pl.train_car != null:
		return msg("Сначала сойдите: на ходу машину не поставить", false)
	_prune()
	var old := called(id)
	if old == null and cars.size() >= MAX_CARS:
		return msg("Слишком много созданного транспорта (максимум %d). Удалите часть." % MAX_CARS, false)
	var size: Vector3 = VehicleCatalog.build(id)["size"]
	var at := _place_near(size, old)
	if at.is_empty():
		return msg("Рядом нет ровного свободного места для машины — отойдите немного", false)
	var drives := old != null and pl.vehicle == old
	if old != null:
		if drives:
			pl.exit_vehicle(true)
		old.collision_layer = 0
		old.collision_mask = 0
		cars.erase(old)
		old.queue_free()
	var xf: Transform3D = at["xf"]
	var v := world.spawner.spawn(id, xf.origin, xf.basis.get_euler().y, Vehicle.Mode.DRIVEN, Color(String(d["c1"])), Color(String(d["c2"])))
	v.global_transform = xf
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	v.throttle = 0.0
	v.brake = 1.0
	v.handbrake = true
	v.refuel_full()
	v.set_meta("free", true)
	v.set_meta("mission", "cheat")
	v.set_meta("mine", id)
	v.set_meta("born", Engine.get_physics_frames())
	cars.append(v)
	AutoBrand.st()["last_call"] = id
	if enter or drives:
		if pl.vehicle:
			pl.exit_vehicle(true)
		pl.enter_vehicle(v)
	var far := int(xf.origin.distance_to(pl.global_position))
	return msg("%s %s%s" % [VehicleCatalog.spec(id)["name"], "снова рядом" if old != null else "ждёт вас", " — вы за рулём" if enter or drives else " (%d м)" % far])

## called cars whose model was deleted in the constructor go with it (not from under the driver)
func drop_deleted() -> void:
	for v: Variant in cars.duplicate():
		if is_instance_valid(v) and (v as Vehicle).has_meta("mine") and v != world.player.vehicle:
			var m := AutoBrand.model(String((v as Vehicle).get_meta("mine")))
			if m.is_empty() or bool(m.get("gone", false)):
				cars.erase(v)
				(v as Vehicle).queue_free()

## takes the called car of a model away ("" = all of them)
func remove_own(id := "") -> bool:
	_prune()
	var n := 0
	for v: Vehicle in cars.duplicate():
		if v.has_meta("mine") and (id == "" or String(v.get_meta("mine")) == id):
			if v == world.player.vehicle:
				world.player.exit_vehicle(true)
			cars.erase(v)
			v.queue_free()
			n += 1
	if n == 0:
		return msg("Эта машина сейчас не вызвана" if id != "" else "Вызванных машин нет", false)
	return msg("Машина убрана: %s" % VehicleCatalog.spec(id)["name"] if id != "" else "Убрано машин: %d" % n)

## a free level place near the player, in sight, not in a wall, a car, a person or the water: {xf}
# ================================================================ the player's companies
## cars of the own make straight into a dealership; plot "" = all dealerships in turn, model "" = every model in turn
func stock_dealers(plot: String, model: String, n: int) -> bool:
	var to := Dealers.owned() if plot == "" else [plot]
	var what := Dealers.catalogue("own").filter(func(m: String) -> bool: return Dealers.fits_hall(m)) if model == "" else [model]
	if to.is_empty() or Dealers.st(String(to[0])).is_empty():
		return msg("Своего автосалона ещё нет: купите его или нажмите «Подарить автосалон»", false)
	if what.is_empty():
		return msg("Моделей своей марки ещё нет: создайте первую в конструкторе", false)
	if model != "" and (AutoBrand.model(model).is_empty() or not Dealers.fits_hall(model)):
		return msg("Эту машину в салоне не продать", false)
	var got := 0
	var full := 0
	var k := 0
	while got < n and full < to.size():
		var b := Dealers.st(String(to[k % to.size()]))
		k += 1
		if Dealers.room_for(b) < 1:
			full += 1
			continue
		full = 0
		var m := String(what[got % what.size()])
		(b["stock"] as Array).append(Dealers.new_car(b, m, Dealers.any_color(m), 0))
		got += 1
	for id: String in to:
		Dealers.fill(Dealers.st(id))
		Land.changed(id)
	if got == 0:
		return msg("В салоне нет мест. Включите «Бесконечное место»", false)
	return msg("В автосалон поставлено машин: %d" % got if got == n else "Поместилось машин: %d из %d. Включите «Бесконечное место»" % [got, n])

## everything that stands finished at the works goes to the dealership at once
func stock_from_works(plot: String) -> bool:
	var to := Dealers.owned() if plot == "" else [plot]
	if to.is_empty() or Dealers.st(String(to[0])).is_empty():
		return msg("Своего автосалона ещё нет: купите его или нажмите «Подарить автосалон»", false)
	var got := 0
	var k := 0
	for f: String in Factory.owned():
		Factory.run(f)
		var s: Dictionary = Factory.st(f)["store"]
		for m: String in s.keys():
			var cost := int(s[m]["cost"])
			while s.has(m) and Dealers.fits_hall(m):
				var b := {}
				for q in to.size():
					if Dealers.room_for(Dealers.st(String(to[(k + q) % to.size()]))) > 0:
						b = Dealers.st(String(to[(k + q) % to.size()]))
						k += q + 1
						break
				if b.is_empty():
					break
				Factory._drop(Factory.st(f), m, 1)
				(b["stock"] as Array).append(Dealers.new_car(b, m, Dealers.any_color(m), cost))
				got += 1
		Land.changed(f)
	for id: String in to:
		Dealers.fill(Dealers.st(id))
		Land.changed(id)
	return msg("С завода в автосалон привезено машин: %d" % got) if got > 0 else msg("На складе завода нет готовых машин или в салоне нет мест", false)

func gift_building(kind: String) -> bool:
	if kind == "factory" and not AutoBrand.has_brand():
		return msg("Сначала придумайте свою марку: телефон → «Автоимперия»", false)
	var id := Land.gift(kind)
	if id == "":
		return msg("Свободной земли больше нет", false)
	if kind == "dealer":
		# with people, so that it sells from the first day
		var b := Dealers.st(id)
		for r: String in ["seller", "seller", "manager"]:
			if Dealers.staff_n(b, r) < Dealers.staff_max(b, r):
				(b["staff"] as Array).append(Dealers.person(r))
		Land.changed(id)
	return msg("Ваш новый %s: %s" % ["автосалон" if kind == "dealer" else "завод", Land.plot_name(id)])

func empire_mats(on: bool) -> bool:
	EmpireCheat.put("mats", on)
	_keep("emp_mats", on)
	return msg("Бесконечные материалы: " + ("включены" if on else "выключены"))

func empire_room(on: bool) -> bool:
	EmpireCheat.put("room", on)
	_keep("emp_room", on)
	return msg("Бесконечное место на складах: " + ("включено" if on else "выключено"))

func empire_speed(k: int) -> bool:
	EmpireCheat.put("speed", k)
	_keep("emp_speed", k)
	return msg("Завод собирает машины в %d раз быстрее" % k if k > 1 else "Завод работает с обычной скоростью")

## all floors and all places of the underground car parks
func parking_max() -> bool:
	if Parking.owned().is_empty():
		return msg("Своего подземного паркинга ещё нет", false)
	var n := 0
	for id: String in Parking.owned():
		var b := Parking.st(id)
		b["floors"] = Parking.FLOORS_MAX
		b["places"] = Parking.max_places(b)
		n += int(b["places"])
		Land.changed(id)
	return msg("Мест в паркинге теперь: %d" % n)

func _place_near(size: Vector3, old: Vehicle) -> Dictionary:
	var pl := world.player
	var me := pl.vehicle.global_position if pl.vehicle else pl.global_position
	var yaw := pl.vehicle.global_rotation.y if pl.vehicle else pl.yaw
	var gap := size.z * 0.5 + 1.8 + (float((pl.vehicle.data["size"] as Vector3).z) * 0.5 if pl.vehicle and pl.vehicle != old else 0.0)
	for more: float in [0.0, 2.0, 5.0, 9.0, 14.0, 20.0, 28.0]:
		for a: float in [0.0, -0.6, 0.6, -1.2, 1.2, -1.9, 1.9, -2.6, 2.6, PI]:
			var dir := Vector3(-sin(yaw + a), 0, -cos(yaw + a))
			for turn: float in [0.0, PI * 0.5]:
				var got := _stand(me + dir * (gap + more), yaw + turn, size, me, old)
				if not got.is_empty():
					return got
	# nothing here (a roof, a jetty, a dense yard): the nearest road
	var rp := world.gen.nearest_road_point(me)
	if int(rp[0]) >= 0 and (rp[2] as Vector3).distance_to(me) < 150.0:
		var e: Dictionary = world.gen.edges[int(rp[0])]
		var way := world.gen.edge_dir(int(rp[0]), e["a"])
		for k in 9:
			var got2 := _stand((rp[2] as Vector3) + way * ((k + 1) / 2 * 8.0 * (1.0 if k % 2 == 0 else -1.0)), atan2(-way.x, -way.z), size, Vector3.INF, old)
			if not got2.is_empty():
				return got2
	return {}

func _stand(p: Vector3, yaw: float, size: Vector3, from: Vector3, old: Vehicle) -> Dictionary:
	var space := world.get_world_3d().direct_space_state
	var bs := Basis(Vector3.UP, yaw)
	var h: Array[Vector3] = []
	for c: Vector3 in [Vector3(0, 0, -size.z * 0.46), Vector3(0, 0, size.z * 0.46), Vector3(-size.x * 0.46, 0, 0), Vector3(size.x * 0.46, 0, 0), Vector3.ZERO]:
		var q := p + bs * c
		var ray := PhysicsRayQueryParameters3D.create(q + Vector3(0, 3.0, 0), q - Vector3(0, 6.0, 0), Layers.WORLD | Layers.PROP)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.85 or (hit["position"] as Vector3).y < WorldGen.SEA + 0.15:
			return {}
		h.append(hit["position"])
	var mid := (h[0] + h[1] + h[2] + h[3]) * 0.25
	if absf(h[4].y - mid.y) > 0.22 or absf((h[0].y + h[1].y) - (h[2].y + h[3].y)) > 0.4:
		return {}          # (an edge, a kerb under one side, a step)
	var z := (h[1] - h[0]).normalized()
	var x := (h[3] - h[2]).normalized()
	var up := z.cross(x).normalized()
	if up.y < 0.94:
		return {}          # too steep
	var tilt := Basis(up.cross(z).normalized(), up, z).orthonormalized()
	for v in cars:
		# (a car called a moment ago: the physics does not know it before its next step)
		if is_instance_valid(v) and v != old and Engine.get_physics_frames() - int((v as Vehicle).get_meta("born", -9)) < 3 \
				and (v as Vehicle).global_position.distance_to(h[4]) < (size.z + float(((v as Vehicle).data["size"] as Vector3).z)) * 0.5 + 0.3:
			return {}
	var box := BoxShape3D.new()
	box.size = Vector3(size.x + 0.3, maxf(size.y - 0.25, 0.7), size.z + 0.3)
	var s := PhysicsShapeQueryParameters3D.new()
	s.shape = box
	s.transform = Transform3D(tilt, h[4] + up * (0.35 + box.size.y * 0.5))
	s.collision_mask = Layers.WORLD | Layers.PROP | Layers.VEHICLE | Layers.PED | Layers.PLAYER
	if old != null:
		s.exclude = [old.get_rid()]
	if not space.intersect_shape(s, 1).is_empty():
		return {}
	if from != Vector3.INF:
		# nothing solid between the player and the car: not behind a wall or a fence
		var see := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.1, 0), h[4] + up * 1.1, Layers.WORLD | Layers.PROP)
		if not space.intersect_ray(see).is_empty():
			return {}
	return {"xf": Transform3D(tilt, maxf_pos(h[4], mid) + up * 0.12)}

static func maxf_pos(a: Vector3, b: Vector3) -> Vector3:
	return Vector3(a.x, maxf(a.y, b.y), a.z)

func delete_cars() -> bool:
	_prune()
	var n := 0
	for v in cars:
		if is_instance_valid(v):
			if v == world.player.vehicle:
				world.player.exit_vehicle(true)
			(v as Vehicle).queue_free()
			n += 1
	cars.clear()
	return msg("Удалено созданного транспорта: %d" % n) if n > 0 else msg("Нет созданного транспорта", false)

func delete_nearest_car() -> bool:
	var pl := world.player
	var best: Vehicle = null
	var bd := 30.0
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v == null or v == pl.vehicle or v.is_queued_for_deletion():
			continue
		if v.has_meta("job") or (v.has_meta("mission") and String(v.get_meta("mission")) not in ["cheat", "job"]):
			continue
		var d := v.global_position.distance_to(pl.global_position)
		if d < bd:
			bd = d
			best = v
	if best == null:
		return msg("Рядом нет транспорта (30 м), который можно удалить", false)
	var name := String(VehicleCatalog.spec(best.model_id)["name"])
	if best.mode == Vehicle.Mode.TRAFFIC:
		world.traffic.release(best)
	best.queue_free()
	return msg("Удалён ближайший транспорт: %s (%d м)" % [name, int(bd)])

func _target_vehicle() -> Vehicle:
	var pl := world.player
	if pl.vehicle:
		return pl.vehicle
	var best: Vehicle = null
	var bd := 12.0
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v and v.global_position.distance_to(pl.global_position) < bd:
			bd = v.global_position.distance_to(pl.global_position)
			best = v
	return best

func repair_vehicle() -> bool:
	var v := _target_vehicle()
	if v == null:
		return msg("Сядьте в машину или подойдите к ней (12 м)", false)
	v.repair()
	return msg("Транспорт отремонтирован: %s" % VehicleCatalog.spec(v.model_id)["name"])

func refuel_vehicle() -> bool:
	var v := _target_vehicle()
	if v == null:
		return msg("Сядьте в машину или подойдите к ней (12 м)", false)
	if v.tank_l <= 0.0:
		return msg("Этому транспорту топливо не нужно", false)
	v.refuel_full()
	Game.fuel = 1.0
	return msg("Бак заправлен: %.0f л (бесплатно)" % v.tank_l)

func set_car_god(on: bool) -> bool:
	Vehicle.cheat_god = on
	_keep("car_god", on)
	return msg("Неуязвимость транспорта: %s" % ("ВКЛ" if on else "выкл"))

func set_car_speed(mult: float) -> bool:
	Vehicle.cheat_speed = clampf(mult, 1.0, 4.0)
	_keep("car_speed", Vehicle.cheat_speed)
	return msg("Мощность и скорость транспорта: ×%s" % str(snappedf(Vehicle.cheat_speed, 0.1)))

# ================================================================ player
## weapons that fire or throw something (not fists, knife or bat)
static func uses_ammo(w: String) -> bool:
	return w != "fists" and Weapons.DATA.has(w) and not Weapons.DATA[w].get("melee", false)

## the player's weapons that take ammunition, in the weapon wheel's order
func ammo_weapons() -> Array:
	var out := []
	for w in Weapons.ORDER:
		if Game.weapons.has(w) and uses_ammo(w):
			out.append(w)
	return out

## `amount` more rounds (grenades, charges…) for one weapon the player has, or for all of them (id "")
func add_ammo(id: String, amount: int) -> bool:
	if amount <= 0:
		return msg("Укажите количество больше нуля", false)
	var ids := ammo_weapons()
	if ids.is_empty():
		return msg("У вас нет оружия с боеприпасами: сначала купите или выдайте оружие", false)
	if id != "":
		if not ids.has(id):
			return msg("Этого оружия у вас нет", false)
		ids = [id]
	for w in ids:
		Game.ammo[w] = int(Game.ammo.get(w, 0)) + amount
	if ids.size() == 1:
		return msg("+%s: %s (теперь %s)" % [_fmt_n(amount), String(Weapons.DATA[ids[0]]["name"]), _fmt_n(int(Game.ammo[ids[0]]))])
	return msg("+%s боеприпасов ко всему оружию (%d видов)" % [_fmt_n(amount), ids.size()])

static func _fmt_n(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = " " + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out

func give_all_weapons() -> bool:
	for id in Weapons.ORDER:
		if id == "fists":
			continue
		var d: Dictionary = Weapons.DATA[id]
		Game.give_weapon(id, int(d.get("ammo_pack", 1)) * 5)
	world.player._update_weapon_mesh()
	return msg("Всё оружие и боеприпасы выданы (колесо мыши / 1, 3 — выбор, [%s] — взорвать C4)" % Settings.binding_text("detonate"))

func set_god(on: bool) -> bool:
	world.god_mode = on
	_keep("god", on)
	return msg("Бессмертие: %s" % ("ВКЛ" if on else "выкл"))

func heal() -> bool:
	Game.set_health(Game.max_health, Game.armor)
	return msg("Здоровье восстановлено (%d)" % int(Game.max_health))

func max_health() -> bool:
	Game.max_health = 200.0
	Game.set_health(200.0, 100.0)
	return msg("Максимум: здоровье 200, броня 100")

func set_inf_stamina(on: bool) -> bool:
	inf_stamina = on
	_keep("stamina", on)
	return msg("Бесконечная выносливость: %s" % ("ВКЛ" if on else "выкл"))

func set_invisible(on: bool) -> bool:
	invisible = on
	_keep("invisible", on)
	var mi := world.player.body.mesh_instance
	mi.transparency = 0.72 if on else 0.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if on and Game.wanted > 0:
		world.police.seen = false
	return msg("Невидимость: %s" % ("ВКЛ — полиция и прохожие вас не замечают" if on else "выкл"))

# ================================================================ teleport
func teleport_to(p: Vector3, name := "") -> bool:
	if world.interactions.inside != null:
		world.interactions.leave_interior(true)
	var pl := world.player
	if pl.vehicle and pl.vehicle.kind in ["car", "bike"]:
		var v := pl.vehicle
		world.builder.force_load(p)
		world.streamer.force_load(p)
		var rp := world.gen.nearest_road_point(p)
		var q: Vector3 = rp[2] if (int(rp[0]) >= 0 and (rp[2] as Vector3).distance_to(p) < 80.0) else p
		v.global_position = Vector3(q.x, _ground(q) + 1.0, q.z)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
	else:
		if pl.vehicle:
			pl.exit_vehicle(true)
		world.teleport(p + Vector3(0, 0.3, 0), pl.yaw)
	return msg("Телепорт: %s" % (name if name != "" else "%d, %d" % [int(p.x), int(p.z)]))

func teleport_place(poi_id: String) -> bool:
	var poi: Dictionary = world.gen.poi_by_id.get(poi_id, {})
	if poi.is_empty():
		return msg("Место не найдено", false)
	var p: Vector3 = poi["pos"]
	if poi_id == "gas_hub" or String(poi["type"]) == "gas":
		p = poi.get("shop", p)
	var f: Vector2 = poi.get("face", Vector2(0, 1))
	return teleport_to(p + Vector3(f.x, 0, f.y) * 3.0, String(poi["name"]))

func teleport_marker() -> bool:
	if world.hud.waypoint == Vector3.INF:
		return msg("Метка GPS не установлена — поставьте её на карте (M)", false)
	return teleport_to(world.hud.waypoint, world.hud.waypoint_name if world.hud.waypoint_name != "" else "метка GPS")

func teleport_pick_on_map() -> bool:
	world.hud.open_map()
	world.hud.map_pick = func(p: Vector3) -> void:
		world.hud._close_overlay()
		teleport_to(p)
	world.hud.notify("Кликните по карте — вы переместитесь в эту точку (Esc — отмена)", 4.0, Color(0.6, 0.85, 1.0))
	return true

# ================================================================ world
func set_time(h: float) -> bool:
	Game.time_hours = fposmod(h, 24.0)
	return msg("Время: %s" % Game.time_string())

func set_weather(w: String) -> bool:
	if not w in SkyWeather.WEATHERS:
		return msg("Нет такой погоды", false)
	world.sky.set_weather(w, true)
	Game.weather = w
	return msg("Погода: %s" % SkyWeather.WEATHER_NAMES[w])

func set_time_paused(on: bool) -> bool:
	Game.paused_time = on
	_keep("time_paused", on)
	return msg("Время %s" % ("остановлено" if on else "снова идёт"))

# ================================================================ police
func set_wanted(level: int) -> bool:
	level = clampi(level, 0, 5)
	if level == 0:
		return clear_wanted()
	if police_off:
		return msg("Полиция отключена — сначала включите её", false)
	if level > Game.wanted:
		world.police._raise(level)
	else:
		Game.set_wanted(level)
	return msg("Уровень розыска: %d ★" % level)

func clear_wanted() -> bool:
	world.police.reset_all()
	return msg("Розыск снят")

func set_police_off(on: bool) -> bool:
	police_off = on
	_keep("police_off", on)
	world.police.disabled = on
	if on:
		world.police.reset_all()
	return msg("Полиция: %s" % ("ОТКЛЮЧЕНА — преследования нет" if on else "снова работает"))

# ================================================================ tick
func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	if inf_stamina:
		world.player.stamina = 1.0
	if invisible and world.police.seen:
		world.police.seen = false
	_t -= delta
	if _t <= 0.0:
		_t = 0.3
		_prune()
		_tick_npcs()
