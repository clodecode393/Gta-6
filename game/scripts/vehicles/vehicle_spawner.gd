class_name VehicleSpawner
extends Node3D
## Parked cars, special vehicles (boats, aircraft, bikes), player-owned vehicles and abandoned-car cleanup.

var gen: WorldGen
var streamer: Streamer
var landmarks: Landmarks
var parked := {}          # slot key -> Vehicle
var loose: Array[Vehicle] = []
var specials := {}        # key -> Vehicle
var owned_spawned := {}   # owned id -> Vehicle
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var special_points: Array = []
const MOTO_PARKED := ["yamaha_mt09", "honda_cb650r", "vespa_gts300", "honda_pcx125", "kawasaki_z900", "ktm_390_duke",
	"triumph_bonneville", "yamaha_r3", "kawasaki_ninja400", "yamaha_tmax", "indian_scout", "ducati_monster"]

func setup(g: WorldGen, s: Streamer, lm: Landmarks) -> void:
	gen = g
	streamer = s
	landmarks = lm
	_rng.randomize()
	# fixed special vehicle points
	for i in lm.boat_spawns.size():
		var b: Array = lm.boat_spawns[i]
		special_points.append(["boat_%d" % i, b[0], b[1], "mako" if i % 3 != 2 else "jetski"])
	for i in lm.plane_spawns.size():
		var p: Array = lm.plane_spawns[i]
		special_points.append(["plane_%d" % i, p[0], p[1], "albatros"])
	for i in lm.heli_spawns.size():
		var h: Array = lm.heli_spawns[i]
		special_points.append(["heli_%d" % i, h[0], h[1], "kolibri"])
	var kt: Dictionary = gen.poi_by_id.get("kane_tower", {})
	if kt.has("roof"):
		special_points.append(["heli_kane", (kt["roof"] as Vector3) + Vector3(0, 0.6, 0), 0.0, "kolibri"])
	# bicycles & scooters along the beach and in parks
	var cycles := ["bmx", "trek_marlin7", "specialized_tarmac", "vanmoof_s5", "gt_performer", "brompton_c"]
	for k in 6:
		var z := -1500.0 + k * 520.0
		special_points.append(["bmx_%d" % k, Vector3(WorldGen.coast_x(z) - 132.0, gen.height_at(WorldGen.coast_x(z) - 132.0, z) + 0.3, z), PI * 0.5, cycles[k]])
	# a few bikes / off-roaders at the mountain & farm roads
	special_points.append(["ranger_mtn", Vector3(-2880, gen.height_at(-2880, -1200) + 0.6, -1200), 0.0, "ranger"])
	special_points.append(["skat_farm", Vector3(10, gen.height_at(10, -1800) + 0.6, -1800), 0.0, "skat"])
	# motocross bikes on the mountain and farm tracks
	special_points.append(["mx_mtn", Vector3(-2860, gen.height_at(-2860, -1180) + 0.6, -1180), 0.0, "ktm_450sxf"])
	special_points.append(["mx_farm", Vector3(30, gen.height_at(30, -1800) + 0.6, -1800), 0.0, "honda_crf450r"])
	# service district around Castillo Customs: ambulances, taxis, buses, tow trucks, police cars…
	for hv in gen.hub.get("vehicles", []):
		special_points.append(hv)

## boats at the piers of an island and the like: they are there as long as the island is
func isle_vehicle(id: String, v: Dictionary) -> void:
	special_points.append(["isle_%s_%d" % [id, special_points.size()], v["pos"], float(v["yaw"]), String(v["model"])])

func isle_clear(id: String) -> void:
	var tag := "isle_%s_" % id
	special_points = special_points.filter(func(q: Array) -> bool: return not String(q[0]).begins_with(tag))
	for k: String in specials.keys():
		if k.begins_with(tag):
			var v: Variant = specials[k]
			if is_instance_valid(v) and (v as Vehicle).driver == null:
				(v as Vehicle).queue_free()
			specials.erase(k)

var rest := {}         # parking places nobody takes before this time (see _update_parked)
var _clock := 0.0       # seconds of play (the pause menu and a slow or fast computer do not count)

func _physics_process(delta: float) -> void:
	_clock += delta
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.6
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return
	# inside a building it is the door that counts: the rooms are far off the map, and the car left at the kerb
	# was cleared away as soon as the player went into a shop
	var c := GameWorld.instance.map_pos() if GameWorld.instance != null else pl.global_position
	_update_parked(c)
	_update_specials(c, pl)
	_cleanup_loose(c, pl)
	_sweep_wrecks(pl)
	_thin_out(c, pl)
	_orphan_t -= 0.6
	if _orphan_t <= 0.0:
		_orphan_t = 5.0
		_adopt_orphans(c)

var race_way: RaceLine = null        # streets that belong to a race: nobody parks there (RaceWorld)

func on_race(p: Vector3) -> bool:
	if race_way == null:
		return false
	var i := race_way.find(p)
	return absf(race_way.c[i].y - p.y) < 6.0 and Vector2(race_way.c[i].x - p.x, race_way.c[i].z - p.z).length() < race_way.half[i] + 3.4

func _update_parked(c: Vector3) -> void:
	var limit := int(Settings.car_count() * 0.6) + 4
	var cam := get_viewport().get_camera_3d()
	# despawn far ones
	for k0 in rest.keys():
		if _clock > float(rest[k0]):
			rest.erase(k0)
	for k in parked.keys():
		var v_v: Variant = parked[k]
		if not is_instance_valid(v_v):
			parked.erase(k)
			continue
		var v: Vehicle = v_v
		if v.mode != Vehicle.Mode.PARKED:
			# hit, or driven away: nobody takes the place for a while. (A new car used to be put there within a second,
			# into the one that was hit: they pushed each other apart, the place was free again, and so on: where there
			# are few places, a heap of hundreds of cars grew out of one crash.)
			parked.erase(k)
			rest[k] = _clock + 180.0
			track_loose(v)
			if v.driver == null and v.mode == Vehicle.Mode.WRECK:
				v.set_meta("hit_at", _clock)
			continue
		if v.global_position.distance_to(c) > 170.0:
			v.queue_free()
			parked.erase(k)
	if parked.size() >= limit:
		return
	var slots := streamer.parking_slots_near(c, 140.0)
	for s in gen.parking_spots:
		if (s["pos"] as Vector3).distance_to(c) < 140.0:
			slots.append([s["pos"], s["yaw"]])
	slots.shuffle()
	var added := 0
	for s in slots:
		if parked.size() >= limit or added >= 3:
			break
		var pos: Vector3 = s[0]
		var key := "%d_%d" % [roundi(pos.x * 2.0), roundi(pos.z * 2.0)]
		if parked.has(key) or rest.has(key) or on_race(pos):
			continue
		var d := pos.distance_to(c)
		if d < 35.0:
			continue
		if cam and d < 90.0 and (pos - cam.global_position).normalized().dot(-cam.global_basis.z) > 0.4:
			continue
		if _rng.randf() < 0.45:
			rest[key] = _clock + 90.0          # (this one stays empty)
			continue
		if not spot_clear(pos, 5.5):
			rest[key] = _clock + 20.0          # (somebody stands there or lies there)
			continue
		var model: String = VehicleCatalog.TRAFFIC_COMMON[_rng.randi() % VehicleCatalog.TRAFFIC_COMMON.size()]
		var dist := WorldGen.district_at(pos.x, pos.z)
		if dist == WorldGen.D.HILLS or dist == WorldGen.D.BUSINESS:
			model = VehicleCatalog.TRAFFIC_RICH[_rng.randi() % VehicleCatalog.TRAFFIC_RICH.size()]
		if model == "taxi":
			model = "mirado"
		if _rng.randf() < 0.1:
			# now and then a motorcycle or scooter in the parking slot
			model = MOTO_PARKED[_rng.randi() % MOTO_PARKED.size()]
		var v2 := spawn(model, pos + Vector3(0, 0.05, 0), float(s[1]), Vehicle.Mode.PARKED)
		parked[key] = v2
		added += 1

func _update_specials(c: Vector3, pl: Player) -> void:
	for sp in special_points:
		var key: String = sp[0]
		var pos: Vector3 = sp[1]
		var d := pos.distance_to(c)
		if key.begins_with("hub_") and _hub_skip(key):
			continue
		if d < 220.0 and not specials.has(key):
			if not spot_clear(pos, 5.0):
				continue   # a bought boat / plane, a mission's boat or a test helicopter stands there: not on top of it
			var model: String = sp[3]
			if model in ["mako", "albatros"]:          # boats and aeroplanes of the player's make lie among the others
				var own := Atelier.met(["boat"] if model == "mako" else ["plane"], absf(sin(hash(key) * 0.37 + Game.day)))
				if own != "" and hash(key) % 2 == 0:
					model = own
			var c1 := Color(-1, 0, 0)
			match model:
				"tow": c1 = Color(0.95, 0.6, 0.1)
				"garbage": c1 = Color(0.2, 0.55, 0.25)
				"bus": c1 = Color(0.15, 0.45, 0.8)
				"hauler": c1 = Color(0.75, 0.15, 0.12)
			var v := spawn(model, pos, float(sp[2]), Vehicle.Mode.PARKED if VehicleCatalog.spec(model)["kind"] != "boat" else Vehicle.Mode.WRECK, c1)
			v.set_meta("free", VehicleCatalog.spec(model).get("cls", "") == "bicycle")
			specials[key] = v
		elif d > 320.0 and specials.has(key):
			var v2 = specials[key]   # untyped: may have been freed (e.g. taken over by a job)
			if is_instance_valid(v2) and (v2 as Vehicle).driver == null and (v2 as Vehicle).global_position.distance_to(c) > 300.0:
				(v2 as Vehicle).queue_free()
			specials.erase(key)

## no vehicle within r of p
func spot_clear(p: Vector3, r: float) -> bool:
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v != null and not v.is_queued_for_deletion() and v.global_position.distance_to(p) < r:
			return false
	return true

## take away the parked, ownerless vehicles within r of p (a boat moored at the marina's first berth, a plane
## at the hangar) so a vehicle can be put there; owned, driven and mission vehicles stay
func clear_spot(p: Vector3, r: float) -> void:
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v == null or v.is_queued_for_deletion() or v.driver != null or v.owned_id >= 0 or v.has_meta("mission") or v.npc_driver:
			continue
		if v.global_position.distance_to(p) < r:
			for k in specials.keys():
				if specials[k] == v:
					specials.erase(k)
			for k2 in parked.keys():
				if parked[k2] == v:
					parked[k2] = null
			loose.erase(v)
			v.queue_free()

## the free spot nearest to `near` of a list of [pos, yaw] (berths, hangar stands, helipads); with none free
## within 800 m the nearest one, cleared. A bought boat used to appear on the first berth of the list (inside
## the boat moored there, or on the island kilometres away)
func free_spot(spots: Array, near: Vector3, r := 6.0) -> Array:
	if spots.is_empty():
		return []
	var order := spots.duplicate()
	order.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector3).distance_to(near) < (b[0] as Vector3).distance_to(near))
	for sp in order:
		if (sp[0] as Vector3).distance_to(near) > 800.0:
			break
		if spot_clear(sp[0], r):
			return sp
	clear_spot(order[0][0], r)
	return order[0]

## a place for a car on the road nearest to `near`: in the right-hand lane, on the deck of a bridge (not in the
## river under it), clear of other vehicles and of the player -> [pos, yaw]
func road_spot(near: Vector3) -> Array:
	var rp := gen.nearest_road_point(near)
	var e: int = rp[0]
	var base: Vector3 = rp[2]
	if e < 0:
		return [base + Vector3(0, 0.6, 0), 0.0]
	var ed: Dictionary = gen.edges[e]
	var dir := gen.edge_dir(e, ed["a"])
	var side := Vector3(-dir.z, 0, dir.x) * 4.0
	var a: Vector3 = gen.nodes[ed["a"]]
	var len := (gen.nodes[ed["b"]] as Vector3).distance_to(a)
	var t0 := a.distance_to(base)
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var first := []
	for k in 11:
		var t := t0 + ((k + 1) / 2) * 8.0 * (1.0 if k % 2 == 1 else -1.0)   # here, 8 m on, 8 m back, 16 m on…
		if k > 0 and (t < 6.0 or t > len - 6.0):
			continue
		var p := a + dir * t + side
		p.y = (WorldGen.CITY_Y if ed["bridge"] or ed["tunnel"] else gen.height_at(p.x, p.z)) + 0.6
		var sp := [p, atan2(-dir.x, -dir.z)]
		if first.is_empty():
			first = sp
		if spot_clear(p, 6.5) and (pl == null or pl.global_position.distance_to(p) > 4.0):
			return sp
	return first

## is there room for this vehicle (its box, a little above the ground) between walls, props and other vehicles?
func fits(model: String, pos: Vector3, yaw: float) -> bool:
	var sz: Vector3 = VehicleCatalog.build(model)["size"]
	var bs := BoxShape3D.new()
	bs.size = Vector3(sz.x + 0.3, maxf(sz.y - 0.3, 0.6), sz.z + 0.3)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = bs
	q.transform = Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 0.5 + bs.size.y * 0.5, 0))
	q.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PROP
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## low presets keep one service vehicle of each kind in the Castillo district (fewer draw calls)
func _hub_skip(key: String) -> bool:
	if int(Settings.g("traffic_density")) >= 2:
		return false
	return key.begins_with("hub_impound") or key.ends_with("_1") or key.ends_with("_2")

func spawn(model: String, pos: Vector3, yaw: float, mode: int, c1 := Color(-1, 0, 0), c2 := Color(0.9, 0.9, 0.9)) -> Vehicle:
	var v := Vehicle.new()
	var col: Color = c1 if c1.r >= 0.0 else VehicleCatalog.pick_color(model, _rng)
	v.setup(model, col, c2 if c1.r >= 0.0 else VehicleCatalog.second_color(model))
	v.add_to_group("vehicles")
	add_child(v)
	v.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	v.set_mode(mode)
	return v

var _orphan_t := 5.0
## Safety net: a standing / wrecked car nobody manages any more (not a parking-slot car, special, owned,
## mission, police or traffic car) is handed to the loose list, which frees it when the player is far away.
func _adopt_orphans(c: Vector3) -> void:
	var managed := {}
	for v in parked.values():
		if is_instance_valid(v):
			managed[v] = true
	for v in specials.values():
		if is_instance_valid(v):
			managed[v] = true
	for v in owned_spawned.values():
		if is_instance_valid(v):
			managed[v] = true
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v == null or v.net_driven or v.has_meta("net_id") or managed.has(v) or loose.has(v) or v.driver != null or v.owned_id >= 0:
			continue
		if v.mode != Vehicle.Mode.PARKED and v.mode != Vehicle.Mode.WRECK:
			continue
		if v.has_meta("mission") or v.is_in_group("police_units") or v.is_in_group("player_vehicle") or v.is_police or v.ai != null:
			continue   # police (roadblocks too) and AI cars are cleaned up by their own managers
		if v.global_position.distance_to(c) > 320.0:
			track_loose(v)

## Broken cars do not stay in the streets: a burnt-out wreck goes 15 s after it blew up, a badly smashed
## car nobody drives after a minute, once the camera is not looking at it (if it still is 20 s later,
## the wreck sinks into the ground). The player's own cars are not touched; mission cars only once the
## mission no longer needs them (it frees its own).
const WRECK_GONE_S := 15.0
const SMASHED_GONE_S := 60.0
func _sweep_wrecks(pl: Player) -> void:
	var now := _clock
	var cam := get_viewport().get_camera_3d()
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		if v == null or not is_instance_valid(v) or v.is_queued_for_deletion() or v.driver != null or v.owned_id >= 0:
			continue
		if v.has_meta("mission") or v == pl.vehicle:
			continue
		var broken := v.health <= 0.0
		var smashed := not broken and v.mode == Vehicle.Mode.WRECK and v.health < v.max_health * 0.45 and v.ai == null and not v.npc_driver
		if not broken and not smashed:
			if v.has_meta("smashed_at"):
				v.remove_meta("smashed_at")
			continue
		var key := "wreck_at" if broken else "smashed_at"
		if not v.has_meta(key):
			v.set_meta(key, now)
		var age := now - float(v.get_meta(key))
		if age < (WRECK_GONE_S if broken else SMASHED_GONE_S):
			continue
		var seen := cam != null and cam.is_position_in_frustum(v.global_position) and cam.global_position.distance_to(v.global_position) < 90.0
		if not seen:
			_remove_wreck(v)
		elif age > (WRECK_GONE_S if broken else SMASHED_GONE_S) + 20.0 and not v.has_meta("sinking"):
			_sink(v)

## However it came about: never more than so many abandoned cars round the player. The oldest go first, out of sight if
## there are such, else they sink away before one's eyes. Own, driven, mission and called cars are not counted.
func most_loose() -> int:
	return 10 + int(Settings.car_count() * 0.25)

func _thin_out(c: Vector3, pl: Player) -> void:
	var l: Array = []
	for v in loose:
		if is_instance_valid(v) and not v.is_queued_for_deletion() and v.driver == null and v != pl.vehicle and v.owned_id < 0 and not v.has_meta("mission") \
				and not v.has_meta("net_id") and not v.has_meta("sinking") and v.ai == null and not v.npc_driver and v.global_position.distance_to(c) < 300.0:
			l.append(v)
	var cam := get_viewport().get_camera_3d()
	var unseen := func(q: Vehicle) -> bool: return cam == null or not cam.is_position_in_frustum(q.global_position) or cam.global_position.distance_to(q.global_position) > 120.0
	# cars that were run into are towed away after two minutes; what the player himself left standing stays the longest
	for v0: Vehicle in l.duplicate():
		if v0.has_meta("hit_at") and _clock - float(v0.get_meta("hit_at")) > 120.0 and unseen.call(v0) and v0.global_position.distance_to(c) > 20.0:
			l.erase(v0)
			_remove_wreck(v0)
	var over := l.size() - most_loose()
	if over <= 0:
		return
	l = l.filter(func(q3: Vehicle) -> bool: return q3.has_meta("hit_at")) + l.filter(func(q4: Vehicle) -> bool: return not q4.has_meta("hit_at"))
	var hidden := l.filter(unseen)
	for v2: Vehicle in hidden.slice(0, over):
		_remove_wreck(v2)
	over -= hidden.size()
	if over > 0:
		for v3: Vehicle in l.filter(func(q2: Vehicle) -> bool: return not hidden.has(q2)).slice(0, mini(over, 3)):
			_sink(v3)

func _sink(v: Vehicle) -> void:
	v.set_meta("sinking", true)
	v.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	v.freeze = true
	v.collision_layer = 0
	var tw := v.create_tween()
	tw.tween_property(v, "global_position", v.global_position - Vector3(0, 2.6, 0), 2.5)
	tw.tween_callback(_remove_wreck.bind(v))

func _remove_wreck(v: Vehicle) -> void:
	if not is_instance_valid(v) or v.is_queued_for_deletion():
		return
	loose.erase(v)
	if GameWorld.instance and GameWorld.instance.traffic:
		GameWorld.instance.traffic.release(v)   # a traffic car shot to pieces is still on the traffic list
	for k in parked.keys():
		if parked[k] == v:
			parked[k] = null     # the slot is free again (a fresh car may park there later)
			break
	v.queue_free()

func track_loose(v: Vehicle) -> void:
	if not loose.has(v) and v.owned_id < 0:
		loose.append(v)
	if v.get_parent() != self and v.get_parent() != null and not v.is_in_group("police_units"):
		pass

func _cleanup_loose(c: Vector3, pl: Player) -> void:
	for i in range(loose.size() - 1, -1, -1):
		var v := loose[i]
		if not is_instance_valid(v):
			loose.remove_at(i)
			continue
		if v.driver != null:
			continue
		if v.mode == Vehicle.Mode.DRIVEN and v.ai == null:
			v.throttle = 0.0
			v.brake = 0.5
		if v.global_position.distance_to(c) > 280.0 and not v.has_meta("mission"):
			v.queue_free()
			loose.remove_at(i)

# ------------------------------------------------------------------ owned vehicles
func spawn_owned(id: int, pos: Vector3, yaw: float) -> Vehicle:
	var d := Game.get_owned_vehicle(id)
	if d.is_empty():
		return null
	if owned_spawned.has(id) and is_instance_valid(owned_spawned[id]):
		var old: Vehicle = owned_spawned[id]
		if old.driver == null:
			old.queue_free()
		else:
			return old
	var v := spawn(String(d["model"]), pos, yaw, Vehicle.Mode.DRIVEN, Color(String(d["color"])), Color(String(d["color2"])))
	v.owned_id = id
	v.apply_upgrades(d.get("upgrades", {}))
	v.health = float(d.get("health", 1000.0))
	v.fuel_l = v.tank_l * float(d.get("fuel", Game.fuel))
	v.set_meta("plate", d.get("plate", ""))
	owned_spawned[id] = v
	v.brake = 1.0
	return v

func save_owned_state() -> void:
	for id in owned_spawned.keys():
		var ov2: Variant = owned_spawned[id]
		if is_instance_valid(ov2):
			var v: Vehicle = ov2
			var d := Game.get_owned_vehicle(int(id))
			if not d.is_empty():
				d["health"] = maxf(v.health, 300.0)
				d["fuel"] = v.fuel_frac()
				d["km"] = float(d.get("km", 0.0)) + v.trip_km
				v.trip_km = 0.0
				d["color"] = v.color1.to_html(false)
				d["color2"] = v.color2.to_html(false)
				d["upgrades"] = v.upgrades.duplicate()

## Mechanic delivers an owned car to the nearest road near the player
## can a car be brought there at all? (there are islands without a single road)
func road_here(p: Vector3) -> bool:
	return gen.nearest_node(p) >= 0

func deliver_owned(id: int, near: Vector3) -> Vehicle:
	var sp := road_spot(near + Vector3(15, 0, 15))
	return spawn_owned(id, sp[0], sp[1])
