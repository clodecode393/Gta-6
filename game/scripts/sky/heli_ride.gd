class_name HeliRide
extends RefCounted
## The player as a passenger in a helicopter: on a regular flight (it goes by the clock) or on a private one, which
## waits only for him. He looks out of the window, from outside, or lets the time pass.

var hw: HeliWorld
var pl: Player
var node: Node3D
var t := "kolibri"
var to := ""                      # the pad at the end
var unit := {}                    # the company's helicopter of a regular flight ({} = private)
var way := {}
var s := -2.0
var cam := 0
var over := false
var _eye := Vector3.ZERO

func begin(w: HeliWorld, n: Node3D, type: String, goal: String) -> void:
	hw = w
	pl = w.world.player
	node = n
	t = type
	to = goal
	var q: Dictionary = VehicleCatalog.spec(t)["heli"]
	_eye = Vector3(float(q["w"]) * 0.48, float(q["y"]) + 0.12, _window(float(q["l"])))
	_room = _cabin(q)
	node.add_child(_room)
	pl.board_train(node, _eye)
	pl.ride = self
	pl.yaw = 0.0
	pl.pitch = 0.0
	pl.work_anim = "sit"
	pl.weapon_node.visible = false
	pl.body.play("sit", 0.1)
	update(0.0)

func prompt() -> Dictionary:
	return {"text": "Меню пассажира", "action": "life", "cb": menu}

func menu() -> void:
	var hud := hw.world.hud
	var left := maxf(remaining(), 0.0)
	var items := [
		{"text": "Вид: %s" % ["из кабины", "вертолёт снаружи"][cam], "act": func() -> void:
			hud.close_menu()
			next_camera()},
		{"text": "Пропустить полёт", "act": func() -> void:
			hud.close_menu()
			skip()}]
	if standing():
		items.append({"text": "Выйти из вертолёта", "act": func() -> void:
			hud.close_menu()
			stop(true)})
	items.append({"text": "Закрыть", "act": func() -> void: hud.close_menu()})
	hud.open_menu("Летим: %s, ещё %s" % [Lang.t(Rotor.pad_name(to)), PhoneData.time_text(left / 120.0)], items)

## still on the pad where he got in
func standing() -> bool:
	return s <= 0.0 if unit.is_empty() else String(Rotor.now(unit, Game.time_hours).get("on", "")) != ""

func remaining() -> float:
	if unit.is_empty():
		return float(way["total"]) - maxf(s, 0.0)
	var q := Rotor.now(unit, Game.time_hours)
	if String(q.get("on", "")) != "":
		return float(q["left"]) * 120.0 + float(Rotor.hours(unit)) * 120.0
	if q.get("loop", false):
		return float(q["end"]) - float(q["s"])
	return float((q["way"] as Dictionary)["total"]) - float(q["s"]) if q.has("way") else 0.0

func skip() -> void:
	if over or hw.world.interactions.busy():
		return
	hw.world.interactions.set_busy(true)
	await hw.world.hud.fade(1.0, 0.4)
	if not over:
		Game.skip_hours(maxf(remaining(), 0.0) / 120.0 + 0.02)
		stop()
	await hw.world.hud.fade(0.0, 0.5)
	hw.world.interactions.set_busy(false)

func next_camera() -> void:
	cam = (cam + 1) % 2

func update(d: float) -> void:
	if over:
		return
	if pl.ride != self or pl.dead or not is_instance_valid(node):
		_done()
		return
	if unit.is_empty():
		s += d
		if s > float(way["total"]) + 1.2:
			stop()
			return
	else:
		var q := Rotor.now(unit, Game.time_hours)
		if q.is_empty() or String(q.get("on", "")) == to and not _waiting:
			stop()
			return
		if String(q.get("on", "")) == "":
			_waiting = false
	pl.global_position = node.global_transform * _eye - Vector3(0, 1.0, 0)
	camera(d)                       # (the helicopter has just moved: the eye goes with it in the same frame)

var _waiting := true               # (a round trip ends on the pad where it began)

func camera(_d: float) -> void:
	if over or not is_instance_valid(node):
		return
	var g := node.global_transform.orthonormalized()
	var rot := Basis(Vector3.UP, pl.yaw)
	pl.spring.collision_mask = 0
	pl.spring.position = Vector3.ZERO
	_inside(cam == 0)
	if cam == 0:
		pl.spring.spring_length = 0.0
		pl.cam_pivot.global_transform = Transform3D(g.basis * rot, g * _eye)
		pl.cam_pitch.rotation = Vector3(clampf(pl.pitch, -1.2, 1.0), 0, 0)
		pl.camera.set_meta("close", true)
	else:
		pl.spring.spring_length = 17.0
		pl.cam_pivot.global_transform = Transform3D(Basis(Vector3.UP, g.basis.get_euler().y) * rot, g * Vector3(0, 2.0, 0))
		pl.cam_pitch.rotation = Vector3(clampf(pl.pitch - 0.25, -1.2, 0.3), 0, 0)
		pl.camera.remove_meta("close")
	pl.camera.fov = float(Settings.g("fov"))
	pl.body.visible = false

func stop(early := false) -> void:
	if over:
		return
	var id := to
	if early:
		id = hw.nearest(node.global_position)
	var p := Rotor.pad(id)
	_done()
	pl.weapon_node.visible = true
	pl._update_weapon_mesh()
	var b := Basis(Vector3.UP, float(p["yaw"]))
	hw.world.isle.ensure(p["pos"])
	pl.leave_train((p["pos"] as Vector3) + b * Vector3(4.6, 0.12, 1.5), float(p["yaw"]) - PI * 0.5)
	hw.world.teleport(pl.global_position, pl.yaw)
	if not early:
		hw.world.hud.notify("Прилетели: %s" % Lang.t(String(p["name"])), 4.0, HeliWorld.COL)
		Progress.add_xp(25, "life")

## from the seat one sees the cabin, from outside the hull
func _inside(on: bool) -> void:
	if not is_instance_valid(_room) or _room.visible == on:
		return
	_room.visible = on
	(node.get_child(0) as Node3D).visible = not on
	for c in node.get_children():
		if c is Label3D:
			(c as Label3D).visible = not on

var _room: MeshInstance3D

## the middle of a window near the centre of the cabin: there is the seat
static func _window(l: float) -> float:
	var n := maxi(int(l / 0.9), 1) + 1
	var z := -l * 0.5 + l * 0.5 / n
	while z < -0.02:
		z += l / n
	return z

## floor, ceiling, posts between the windows, seats, the two pilots at their panel
static func _cabin(q: Dictionary) -> MeshInstance3D:
	var w := float(q["w"]) - 0.05
	var h: float = q["h"]
	var l: float = q["l"]
	var y: float = q["y"]
	var lo := y - h * 0.68
	var hi := y + h * 0.66
	var sill := y - h * 0.16
	var z0 := -l * 0.8
	var z1 := l * 0.62
	var m := MeshBuilder.new()
	var box := func(a: Vector3, b: Vector3, c: Color) -> void:
		m.col = c
		m.add_box(a, b, true)
	var trim := Color(0.78, 0.76, 0.72)
	var dark := Color(0.13, 0.14, 0.16)
	box.call(Vector3(-w, lo - 0.05, z0), Vector3(w, lo, z1), Color(0.24, 0.25, 0.28))
	box.call(Vector3(-w, hi, z0 + 0.35), Vector3(w, hi + 0.05, z1), trim)
	box.call(Vector3(-w, lo, z1), Vector3(w, hi, z1 + 0.05), trim)
	var nw := maxi(int(l / 0.9), 1) + 1
	for sd: float in [-1.0, 1.0]:
		var x0 := sd * w
		var x1 := sd * (w + 0.05)
		box.call(Vector3(minf(x0, x1), lo, z0), Vector3(maxf(x0, x1), sill, z1), trim)
		box.call(Vector3(minf(x0, x1), hi - 0.12, z0 + 0.35), Vector3(maxf(x0, x1), hi, z1), trim)
		for k in nw + 1:
			var z := lerpf(-l * 0.5, l * 0.5, float(k) / nw)
			box.call(Vector3(minf(x0, x1), sill, z - 0.05), Vector3(maxf(x0, x1), hi, z + 0.05), trim)
		# the frame of the windscreen
		m.col = dark
		m.add_cylinder(Vector3(sd * w * 0.9, sill, z0), Vector3(sd * w * 0.8, hi, z0 + 0.4), 0.035, 0.035, 6)
	m.add_cylinder(Vector3(0, sill, z0 - 0.1), Vector3(0, hi, z0 + 0.4), 0.025, 0.025, 6)
	# the panel
	box.call(Vector3(-w * 0.8, lo, z0), Vector3(w * 0.8, sill - 0.02, z0 + 0.22), dark)
	for i in 4:
		var x := lerpf(-w * 0.6, w * 0.6, i / 3.0)
		box.call(Vector3(x - 0.13, sill - 0.28, z0 + 0.22), Vector3(x + 0.13, sill - 0.07, z0 + 0.235), [Color(0.15, 0.5, 0.75), Color(0.2, 0.62, 0.35), Color(0.62, 0.45, 0.2), Color(0.15, 0.5, 0.75)][i])
	# the crew, then the seats of the passengers
	var seat := func(x: float, z: float, c: Color) -> void:
		box.call(Vector3(x - 0.24, lo, z - 0.24), Vector3(x + 0.24, lo + 0.3, z + 0.24), c)
		box.call(Vector3(x - 0.24, lo + 0.3, z + 0.16), Vector3(x + 0.24, lo + 0.98, z + 0.28), c)
	for sx: float in [-w * 0.48, w * 0.48]:
		var zp := -l * 0.42
		seat.call(sx, zp, dark)
		if sx < 0.0 or l > 2.0:
			m.col = Color(0.93, 0.94, 0.96)
			m.add_cylinder(Vector3(sx, lo + 0.3, zp), Vector3(sx, lo + 0.86, zp + 0.05), 0.17, 0.21, 10)
			m.add_sphere(Vector3(sx, lo + 1.08, zp - 0.02), Vector3(0.14, 0.16, 0.15), 10, 6)
			m.col = Color(0.1, 0.1, 0.12)
			m.add_sphere(Vector3(sx, lo + 1.12, zp + 0.01), Vector3(0.165, 0.155, 0.16), 10, 6)
	var zz := _window(l) + 0.1
	while zz < z1 - 0.25:
		for sx2: float in [-w * 0.48, w * 0.48]:
			seat.call(sx2, zz, Color(0.32, 0.22, 0.16))
		zz += 0.95
	var mi := MeshInstance3D.new()
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.vertex_color_is_srgb = true
	mt.roughness = 0.8
	mi.mesh = m.commit(null, mt)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi

func _done() -> void:
	over = true
	if is_instance_valid(node):
		_inside(false)
	if is_instance_valid(_room):
		_room.queue_free()
	hw.ride_over(self)
