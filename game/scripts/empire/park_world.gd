class_name ParkWorld
extends Node3D
## The underground car park while the player is in it: floors near him, cars near him (a big collection has hundreds),
## lamps that follow him, the lifts, parking and taking cars, the cameras. It lies far off the map like the other rooms.

const ORIGIN := Vector3(9000, 420, 10400)
const LAMPS := 7
const SEE := 62.0

var ew: EmpireWorld
var world: GameWorld
var open_id := ""
var root: Node3D
var floors := {}             # floor -> {kit, col, cars, ccol}
var cur := 0
var watch: Camera3D = null   # looking through a camera of the CCTV
var _gates := {}
var _lamps: Array[OmniLight3D] = []
var _t := 0.0
var _ct := 0.0
var _moving := false         # the game itself is moving him: leaving the seat then does not mean parking
var _warned := -99.0

func setup(e: EmpireWorld) -> void:
	ew = e
	world = e.world
	world.player.exited_vehicle.connect(_left_car)

# ------------------------------------------------------------------ the gate on the street
func gate_open(id: String) -> bool:
	return Time.get_ticks_msec() * 0.001 < float(_gates.get(id, 0.0))

func push_gate(id: String) -> void:
	_gates[id] = Time.get_ticks_msec() * 0.001 + 14.0
	Audio.play("door_open", -4.0)

func gate(id: String, near: bool, own: bool) -> bool:
	if not own:
		return false
	if gate_open(id):
		return true
	var v := world.player.vehicle
	return near and v != null and v.owned_id >= 0 and Parking.has(Land.site(id), "gates")

func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	if open_id != "":
		_inside(delta)
		return
	_t -= delta
	if _t > 0.0 or world.player.vehicle == null or world.interactions.busy() or world.interactions.inside != null:
		return
	_t = 0.15
	# a car standing in one of the bays goes down
	var v := world.player.vehicle
	if absf(v.speed) > 2.5 or not v.kind in ["car", "bike"]:
		return
	for id in ew.sites:
		var s: Dictionary = ew.sites[id]
		if String(s["kind"]) != "parking" or not Land.owned(id):
			continue
		var q := (s["kit"] as BuildKit).xf.affine_inverse() * v.global_position
		for r: Rect2 in s["info"]["bays"]:
			if r.grow(0.3).has_point(Vector2(q.x, q.z)) and absf(q.y) < 2.5:
				if v.owned_id < 0 or v.has_meta("mission"):
					if Factory.now() - _warned > 0.05:
						_warned = Factory.now()
						world.hud.notify("Паркинг частный: лифт опускает только ваши машины.", 3.0)
					return
				if Parking.has(Land.site(id), "lift") and int(Land.site(id)["floors"]) > 1:
					if not world.hud.menu_open():
						_floor_menu(id, func(f: int) -> void: drive_in(id, v, f))
				else:
					drive_in(id, v, 0)
				return

func _floor_menu(id: String, cb: Callable, street := false) -> void:
	var b := Parking.st(id)
	var items := []
	if street:
		items.append({"text": "На улицу", "act": func() -> void:
			world.hud.close_menu()
			cb.call(-1)})
	for f in int(b["floors"]):
		if street and f == cur:
			continue
		var n := 0
		for r in Parking.cars(id):
			n += int(int(r["place"]) < Parking.VIP0 and Parking.floor_of(b, int(r["place"])) == f)
		var cap := clampi(int(b["places"]) - f * Parking.per_floor(b), 0, Parking.per_floor(b))
		items.append({"text": "Этаж −%d (машин %d из %d)" % [f + 1, n, cap], "act": func() -> void:
			world.hud.close_menu()
			cb.call(f)})
	world.hud.open_menu("Лифт", items)

# ------------------------------------------------------------------ in and out
func front(id: String, out_bay := true) -> Array:
	var b := Land.building(id)
	var p := Land.place(id)
	var fr := Land.frame(id)
	var x := ParkBuild.gate_x(b, p) + (-4.45 if out_bay else 0.0)
	return [fr * Vector3(x, 0.4, float(p["d"]) * 0.5 - (16.5 if out_bay else 21.5)), float(p["yaw"]) + PI]

func _go(id: String, f: int) -> void:
	var it := world.interactions
	_open(id, f)
	it._return_pos = front(id, false)[0]
	it._return_yaw = float(front(id, false)[1])
	it.inside = null
	it._go_in({"root": root, "spawn": ORIGIN + ParkBuild.door_pos(Parking.st(id), f) + Vector3(-1.2, 0.1, 0), "npcs": [], "points": [], "type": "parking", "prompt": prompt, "on_leave": _close,
		"poi": world.gen.poi_by_id["plot_" + id]}, "parking")
	world.player.yaw = PI * 0.5
	world.player.rotation.y = PI * 0.5

func walk_in(id: String, f := 0) -> void:
	var it := world.interactions
	if it.busy() or Parking.st(id).is_empty():
		return
	it.set_busy(true)
	await world.hud.fade(1.0, 0.25)
	if not world.respawning and not world.player.dead:
		_go(id, f)
	await world.hud.fade(0.0, 0.25)
	it.set_busy(false)

func drive_in(id: String, v: Vehicle, f: int) -> void:
	var it := world.interactions
	if it.busy() or not is_instance_valid(v) or world.player.vehicle != v:
		return
	it.set_busy(true)
	Audio.play("door_open", -6.0)
	await world.hud.fade(1.0, 0.5)
	if world.respawning or world.player.dead or not is_instance_valid(v) or world.player.vehicle != v:
		it.set_busy(false)
		await world.hud.fade(0.0, 0.2)
		return
	_moving = true
	world.player.exit_vehicle(true)
	_go(id, f)
	_set_car(v, ORIGIN + ParkBuild.lift_xf(Parking.st(id), f).origin + Vector3(0, 0.35, 0), PI * 0.5)
	world.player.enter_vehicle(v)
	_moving = false
	await world.hud.fade(0.0, 0.4)
	it.set_busy(false)
	var r := Game.get_owned_vehicle(v.owned_id)
	if String(r.get("garage", "")) == Parking.pid(id) and int(r.get("place", -1)) >= 0:
		world.hud.notify("Место этой машины: %s" % Parking.place_text(Parking.st(id), int(r["place"])), 4.0)

func _set_car(v: Vehicle, p: Vector3, yaw: float) -> void:
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	v.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
	v.reset_physics_interpolation()

func drive_out() -> void:
	var it := world.interactions
	var v := world.player.vehicle
	if it.busy() or v == null or open_id == "":
		return
	var id := open_id
	it.set_busy(true)
	Audio.play("door_open", -6.0)
	await world.hud.fade(1.0, 0.45)
	if world.player.vehicle != v or open_id == "":
		it.set_busy(false)
		await world.hud.fade(0.0, 0.2)
		return
	_moving = true
	world.player.exit_vehicle(true)
	it.leave_interior(true)
	var f := front(id)
	world.teleport(f[0], f[1])
	world.spawner.clear_spot(f[0], 3.5)
	_set_car(v, f[0], f[1])
	world.player.enter_vehicle(v)
	_moving = false
	await world.hud.fade(0.0, 0.4)
	it.set_busy(false)

## another floor, on foot or in the car
func to_floor(f: int) -> void:
	var it := world.interactions
	if it.busy() or open_id == "":
		return
	it.set_busy(true)
	await world.hud.fade(1.0, 0.25)
	if open_id != "":
		cur = f
		_floors(true)
		var b := Parking.st(open_id)
		var v := world.player.vehicle
		if v != null:
			_set_car(v, ORIGIN + ParkBuild.lift_xf(b, f).origin + Vector3(0, 0.35, 0), PI * 0.5)
		else:
			_put_player(ParkBuild.door_pos(b, f) + Vector3(-1.2, 0.1, 0), PI * 0.5)
	await world.hud.fade(0.0, 0.25)
	it.set_busy(false)

func _put_player(local: Vector3, yaw: float) -> void:
	var pl := world.player
	pl.global_position = ORIGIN + local
	pl.velocity = Vector3.ZERO
	pl._land_v = 0.0
	pl.yaw = yaw
	pl.rotation.y = yaw
	pl.cam_pivot.global_position = pl.global_position + Vector3(0, 1.6, 0)

## straight to a car: from the street through the pavilion, inside at once
func go_to_car(id: String, rec: Dictionary) -> void:
	var b := Parking.st(id)
	var pl := int(rec.get("place", -1))
	if b.is_empty() or pl < 0:
		return
	if open_id != id:
		await walk_in(id, Parking.floor_of(b, pl))
	if open_id != id:
		return
	cur = Parking.floor_of(b, pl)
	_floors(true)
	var x := ParkBuild.place_xf(b, pl)
	var p := x.origin - x.basis.z * 4.0
	if pl >= Parking.SHOW0:
		p = x.origin + (Vector3(ParkBuild.half(b) * -1.0 - 12.0, 0, 8.9) - x.origin).normalized() * 4.0
	p.y = -cur * ParkBuild.H
	_put_player(p + Vector3(0, 0.1, 0), atan2(p.x - x.origin.x, p.z - x.origin.z))

# ------------------------------------------------------------------ building and streaming
func _open(id: String, f: int) -> void:
	_close()
	open_id = id
	cur = f
	root = Node3D.new()
	for k in LAMPS:
		var o := OmniLight3D.new()
		o.omni_range = 15.0
		o.light_specular = 0.25
		o.omni_attenuation = 0.8
		root.add_child(o)
		_lamps.append(o)
	Parking.fix_places()
	_floors(true)

func _close() -> void:
	watch_off()
	for f in floors.keys():
		_drop_floor(f)
	_lamps.clear()
	if root != null and is_instance_valid(root):
		root.queue_free()
	root = null
	open_id = ""

func refresh(id: String) -> void:
	if open_id == id:
		if Parking.st(id).is_empty():
			return
		for f in floors.keys():
			_drop_floor(f)
		cur = mini(cur, int(Parking.st(id)["floors"]) - 1)
		_floors(true)

func _drop_floor(f: int) -> void:
	var fl: Dictionary = floors[f]
	floors.erase(f)
	for c in ["col", "ccol"]:
		if fl[c] != null:
			(fl[c] as StaticCollider).free_all()
			world.builder.colliders.erase(fl[c])
	(fl["kit"].root as Node).queue_free()

## the floor he is on and the ones the ramps lead to
func _floors(now: bool) -> void:
	var b := Parking.st(open_id)
	if b.is_empty():
		return
	for f in floors.keys():
		if absi(f - cur) > 1:
			_drop_floor(f)
	for f2: int in [cur, cur + 1, cur - 1]:
		if f2 < 0 or f2 >= int(b["floors"]) or floors.has(f2):
			continue
		var col := world.builder.new_collider(self)
		var kit := BuildKit.new(Transform3D(Basis(), ORIGIN), col)
		ParkBuild.floor_kit(kit, b, f2)
		root.add_child(kit.finish())
		floors[f2] = {"kit": kit, "col": col, "ccol": null, "cars": {}}
		if not now or f2 != cur:
			return

func eye() -> Vector3:
	return watch.global_position - ORIGIN if watch != null else world.player.global_position - ORIGIN

func _inside(delta: float) -> void:
	var b := Parking.st(open_id)
	if b.is_empty() or world.interactions.inside == null:
		_close()
		return
	var e := eye()
	_t -= delta
	if _t <= 0.0:
		_t = 0.15
		var f := clampi(int(floorf(-(e.y - 0.9) / ParkBuild.H + 0.001)) if e.y < 0.0 else 0, 0, int(b["floors"]) - 1)
		cur = f
		_floors(false)
		_light(b, e)
	_ct -= delta
	if _ct <= 0.0:
		_ct = 0.05
		_cars(b, e)
	# the turntables turn
	if floors.has(0) and cur == 0:
		for id in floors[0]["cars"]:
			var c: Dictionary = floors[0]["cars"][id]
			if int(c["place"]) >= Parking.SHOW0:
				(c["n"] as Node3D).rotation.y += delta * 0.22

func _light(b: Dictionary, e: Vector3) -> void:
	var list := []
	for f in floors:
		if absi(f - cur) > 1:
			continue
		for s: Vector3 in floors[f]["kit"].root.get_meta("spots"):
			var d := s.distance_squared_to(e) + (0.0 if f == cur else 900.0)
			list.append([d, s])
	list.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var c := Color(String(b["look"]["light"]))
	var pw := float(b["look"]["power"])
	for k in _lamps.size():
		var l := _lamps[k]
		l.visible = k < list.size()
		if l.visible:
			l.position = ORIGIN + (list[k][1] as Vector3)
			l.light_color = c
			l.light_energy = 1.25 * pw

## one car in, or one out, at a time: the nearest first
func _cars(b: Dictionary, e: Vector3) -> void:
	var best := {}
	var bd := SEE * SEE
	var where := {}
	for r in Parking.cars(open_id):
		var id := int(r["id"])
		var pl := int(r.get("place", -1))
		if pl < 0 or _out(id):
			continue
		var f := Parking.floor_of(b, pl)
		if not floors.has(f):
			continue
		where[id] = pl
		if (floors[f]["cars"] as Dictionary).has(id):
			continue
		var d := ParkBuild.place_xf(b, pl).origin.distance_squared_to(e) + (0.0 if f == cur else 400.0)
		if d < bd:
			bd = d
			best = r
	for f2 in floors:
		var cars: Dictionary = floors[f2]["cars"]
		for id2 in cars.keys():
			if int(where.get(id2, -1)) != int(cars[id2]["place"]) or (cars[id2]["at"] as Vector3).distance_squared_to(e) > SEE * SEE * 1.6:
				(cars[id2]["n"] as Node).queue_free()
				cars.erase(id2)
				_col(b, f2)
				break
	if best.is_empty():
		return
	var pl2 := int(best["place"])
	var fl: Dictionary = floors[Parking.floor_of(b, pl2)]
	var n := EmpireWorld.car_node(best, true)
	var x := ParkBuild.place_xf(b, pl2)
	n.transform = Transform3D(x.basis, ORIGIN + x.origin)
	root.add_child(n)
	(fl["cars"] as Dictionary)[int(best["id"])] = {"n": n, "place": pl2, "at": x.origin, "rec": best}
	_col(b, Parking.floor_of(b, pl2))

func _out(id: int) -> bool:
	return is_instance_valid(world.spawner.owned_spawned.get(id))

func _col(b: Dictionary, f: int) -> void:
	var fl: Dictionary = floors[f]
	if fl["ccol"] != null:
		(fl["ccol"] as StaticCollider).free_all()
		world.builder.colliders.erase(fl["ccol"])
		fl["ccol"] = null
	if (fl["cars"] as Dictionary).is_empty():
		return
	var c := world.builder.new_collider(self)
	for id in fl["cars"]:
		var q: Dictionary = fl["cars"][id]
		var x := ParkBuild.place_xf(b, int(q["place"]))
		var sz: Vector3 = VehicleCatalog.build(String(q["rec"]["model"]))["size"]
		c.add_box(Transform3D(x.basis, ORIGIN + x.origin + Vector3(0, sz.y * 0.5 + 0.1, 0)), sz)
	fl["ccol"] = c

# ------------------------------------------------------------------ what can be done there
## the place under a point: its number, or -1
func place_at(b: Dictionary, q: Vector3) -> int:
	var f := clampi(roundi(-q.y / ParkBuild.H), 0, int(b["floors"]) - 1)
	var n := int(Parking.size_row(b)[1])
	var c := floori(q.x / ParkBuild.COL + n * 0.5)
	if c >= 0 and c < n and absf(q.z) <= ParkBuild.ZB:
		var r := -1
		if q.z < -ParkBuild.ZB + ParkBuild.DEEP:
			r = 0
		elif q.z > -ParkBuild.DEEP and q.z < 0.0:
			r = 1
		elif q.z >= 0.0 and q.z < ParkBuild.DEEP:
			r = 2
		elif q.z > ParkBuild.ZB - ParkBuild.DEEP:
			r = 3
		if r >= 0:
			var pl := f * n * 4 + r * n + c
			return pl if Parking.valid(b, pl) else -1
	if f == 0 and q.x < -ParkBuild.half(b):
		for k in Parking.VIP_N + Parking.SHOW_N:
			var pl2 := Parking.VIP0 + k if k < Parking.VIP_N else Parking.SHOW0 + k - Parking.VIP_N
			if Parking.valid(b, pl2):
				var o := ParkBuild.place_xf(b, pl2).origin
				if Vector2(q.x - o.x, q.z - o.z).length() < 2.4:
					return pl2
	return -1

func prompt(p: Vector3) -> Dictionary:
	var b := Parking.st(open_id)
	if b.is_empty():
		return {}
	var q := p - ORIGIN
	var v := world.player.vehicle
	if v != null:
		if absf(v.speed) > 3.0:
			return {}
		q = v.global_position - ORIGIN
		if (cur == 0 or Parking.has(b, "lift")) and q.distance_to(ParkBuild.lift_xf(b, cur).origin) < 3.4:
			var many := Parking.has(b, "lift") and int(b["floors"]) > 1
			return {"text": "Автолифт: улица или этаж" if many else "Подняться на улицу", "action": "life", "cb": func() -> void:
				if many:
					_floor_menu(open_id, func(f: int) -> void:
						if f < 0:
							drive_out()
						else:
							to_floor(f), true)
				else:
					drive_out()}
		var pl := place_at(b, q)
		if pl >= 0:
			var who := Parking.car_at(open_id, pl)
			if who.is_empty() or int(who["id"]) == v.owned_id:
				return {"text": "Поставить машину: %s" % Parking.place_text(b, pl), "action": "life", "cb": func() -> void: world.player.exit_vehicle(true)}
		return {}
	if q.distance_to(ParkBuild.door_pos(b, cur)) < 2.4:
		return {"text": "Лифт", "action": "life", "cb": func() -> void: _floor_menu(open_id, func(f: int) -> void:
			if f < 0:
				world.interactions.leave_interior()
			else:
				to_floor(f), true)}
	if Parking.has(b, "cctv") and q.distance_to(ParkBuild.door_pos(b, cur) + Vector3(0, 0, -5.0)) < 2.4:
		return {"text": "Посмотреть камеры", "action": "life", "cb": cctv}
	var best := {}
	var bd := 3.0
	if floors.has(cur):
		for id in floors[cur]["cars"]:
			var c: Dictionary = floors[cur]["cars"][id]
			var x := ParkBuild.place_xf(b, int(c["place"]))
			var l := x.affine_inverse() * q
			var d := Vector2(maxf(absf(l.x) - 0.95, 0.0), maxf(absf(l.z) - 2.3, 0.0)).length()
			if d < 1.6 and d < bd:
				bd = d
				best = c["rec"]
	if not best.is_empty():
		var rec := best
		return {"text": CarMarket.title(rec), "action": "life", "cb": func() -> void: car_menu(rec)}
	return {}

func car_menu(rec: Dictionary) -> void:
	var b := Parking.st(open_id)
	var id := int(rec["id"])
	var items := [{"text": "%s • %s" % [Parking.place_text(b, int(rec["place"])), String(rec.get("plate", ""))], "act": Callable(), "disabled": true},
		{"text": "Сесть за руль", "act": func() -> void:
			world.hud.close_menu()
			sit(id)},
		{"text": "Осмотреть со всех сторон", "act": func() -> void:
			world.hud.close_menu()
			CollectionView.open(world, Parking.cars(open_id), Parking.cars(open_id).find(rec))},
		{"text": "Поменять место", "act": func() -> void: _place_menu(rec)},
		{"text": "Стоит $%s, пробег %d км" % [Life.fmt(CarMarket.value(rec)), int(CarMarket.km_of(rec))], "act": Callable(), "disabled": true}]
	world.hud.open_menu(CarMarket.title(rec), items)

func _place_menu(rec: Dictionary) -> void:
	var b := Parking.st(open_id)
	var id := open_id
	var items := []
	var seen := 0
	var list := []
	for k in Parking.VIP_N:
		list.append(Parking.VIP0 + k)
	for k2 in Parking.SHOW_N:
		list.append(Parking.SHOW0 + k2)
	for k3 in int(b["places"]):
		list.append(k3)
	for pl: int in list:
		if seen >= 60 or not Parking.valid(b, pl):
			continue
		var o := Parking.car_at(id, pl)
		if not o.is_empty() and (pl < Parking.VIP0 or int(o["id"]) == int(rec["id"])):
			continue
		seen += 1
		items.append({"text": Parking.place_text(b, pl) + ("" if o.is_empty() else " (поменять с %s)" % CarMarket.title(o)), "act": func() -> void:
			world.hud.close_menu()
			Parking.move(id, rec, pl)
			world.hud.notify("%s: %s" % [CarMarket.title(rec), Parking.place_text(b, pl)], 3.0)})
	world.hud.open_menu("Новое место", items)

## behind the wheel: the exhibit becomes a real car
func sit(id: int) -> void:
	var b := Parking.st(open_id)
	var rec := Game.get_owned_vehicle(id)
	if b.is_empty() or rec.is_empty() or world.player.vehicle != null:
		return
	var f := Parking.floor_of(b, int(rec["place"]))
	if floors.has(f) and (floors[f]["cars"] as Dictionary).has(id):
		(floors[f]["cars"][id]["n"] as Node).queue_free()
		(floors[f]["cars"] as Dictionary).erase(id)
		_col(b, f)
	var x := ParkBuild.place_xf(b, int(rec["place"]))
	var v := world.spawner.spawn_owned(id, ORIGIN + x.origin + Vector3(0, 0.35, 0), x.basis.get_euler().y)
	if v != null:
		world.player.enter_vehicle(v)

## he got out: the car stays on the place it stands on; from anywhere else the valet takes it to a free one
func _left_car(v: Vehicle) -> void:
	if open_id == "" or _moving or not is_instance_valid(v) or v.owned_id < 0:
		return
	var id := open_id
	var b := Parking.st(id)
	var rec := Game.get_owned_vehicle(v.owned_id)
	if rec.is_empty():
		return
	var at := place_at(b, v.global_position - ORIGIN)
	var got := Parking.put(id, rec, at)
	world.spawner.save_owned_state()
	world.spawner.owned_spawned.erase(v.owned_id)
	v.queue_free()
	if got < 0:
		rec["garage"] = ""
		rec.erase("place")
		world.hud.notify("Мест больше нет: машину забрал механик. Купите ещё места в приложении «Автоимперия».", 5.0)
	elif got == at:
		world.hud.notify("Машина на месте: %s" % Parking.place_text(b, got), 3.0)
	else:
		world.hud.notify("Парковщик поставил машину: %s" % Parking.place_text(b, got), 3.5)

# ------------------------------------------------------------------ cameras
var _cam_k := 0
func cctv() -> void:
	var o := world.hud._open_overlay(false)
	watch = Camera3D.new()
	watch.fov = 82.0
	root.add_child(watch)
	watch.current = true
	var bar := PanelContainer.new()
	bar.theme = UIStyle.theme()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -70
	o.add_child(bar)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	bar.add_child(h)
	var l := UIStyle.label("", 22, Color(0.5, 1.0, 0.6), true)
	l.custom_minimum_size = Vector2(320, 0)
	h.add_child(UIStyle.button("◀", func() -> void: _cam(-1, l), 22))
	h.add_child(l)
	h.add_child(UIStyle.button("▶", func() -> void: _cam(1, l), 22))
	h.add_child(UIStyle.button("Закрыть", func() -> void: world.hud._close_overlay(), 20))
	o.tree_exiting.connect(watch_off)
	_cam_k = cur * 4
	_cam(0, l)

func _cam(step: int, l: Label) -> void:
	var b := Parking.st(open_id)
	if b.is_empty() or watch == null:
		return
	_cam_k = posmod(_cam_k + step, int(b["floors"]) * 4)
	var f := _cam_k / 4
	var L := ParkBuild.half(b)
	var c: Vector3 = [Vector3(-L + 0.6, 3.1, -ParkBuild.ZB + 0.6), Vector3(L - 0.6, 3.1, -ParkBuild.ZB + 0.6), Vector3(-L + 0.6, 3.1, ParkBuild.ZB - 0.6), Vector3(L - 0.6, 3.1, ParkBuild.ZB - 1.2)][_cam_k % 4]
	watch.position = ORIGIN + c + Vector3(0, -f * ParkBuild.H, 0)
	watch.look_at(ORIGIN + Vector3(c.x * 0.2, -f * ParkBuild.H + 0.4, -c.z * 0.15))
	l.text = "КАМЕРА %d • ЭТАЖ −%d" % [_cam_k % 4 + 1, f + 1]
	cur = f
	_floors(true)

func watch_off() -> void:
	if watch != null and is_instance_valid(watch):
		watch.queue_free()
		if world.player.camera:
			world.player.camera.current = true
	watch = null
