extends "res://scripts/core/sea_test.gd"
## Tests of the rescue services and the special machines: --autotest=resc_… ; resc_shots takes pictures

const RESC := []

func _groups() -> Array:
	return RESC + (["resc_shots"] if mode == "resc_shots" else [])

func _until(f: Callable, secs: float) -> bool:
	for i in int(secs * 15.0):
		if f.call():
			return true
		await _frames(4)
	return bool(f.call())

func _view(nm: String, from: Vector3, at: Vector3, fov := 70.0) -> void:
	w.player.visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(from, at)
	cam.fov = fov
	cam.make_current()
	await _secs(0.6)
	await _shot(nm)
	cam.queue_free()
	w.player.visible = true

func _resc_shots() -> void:
	Game.time_hours = 13.0
	var only := OS.get_environment("ONLY")
	if only in ["", "cars", "cars2"]:
		w.teleport(Land.frame("air2") * Vector3(0, 0.5, 0), 0.0)
		await _secs(2.0)
		var fr := Land.frame("air2")
		var vs := []
		var i := 0
		for m: String in ["fire", "ladder", "rescuer", "sweeper", "dump", "mixer", "crane", "loader", "digger"]:
			var v := w.spawner.spawn(m, fr * Vector3(-26 + i * 6.4, 0.8, -4), atan2(fr.basis.z.x, fr.basis.z.z) + 2.6, Vehicle.Mode.PARKED)
			vs.append(v)
			i += 1
		await _secs(1.0)
		if only != "cars2":
			await _view("front1", fr * Vector3(-19, 4.5, 14), fr * Vector3(-15, 1.0, -6))
			await _view("front2", fr * Vector3(14, 4.5, 14), fr * Vector3(12, 1.0, -6))
			await _view("back", fr * Vector3(0, 9.0, -26), fr * Vector3(0, 1.0, -4), 80.0)
		for v2: Vehicle in vs:
			v2.rig.aim = 1.0
			v2.rig.full = true
			v2.rig.spin = 2.0
		await _secs(4.0)
		await _view("work1", fr * Vector3(-19, 7.5, 19), fr * Vector3(-15, 4.0, -6), 80.0)
		await _view("work2", fr * Vector3(14, 7.5, 19), fr * Vector3(12, 4.0, -6), 80.0)
