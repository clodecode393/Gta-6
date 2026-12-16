extends Node3D
func _ready() -> void:
	var sky := SkyWeather.new()
	add_child(sky)
	Game.time_hours = 15.0
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 40)
	floor_mi.mesh = pm
	add_child(floor_mi)
	var anims := ["idle", "walk", "run", "sprint", "crouch_walk", "jump", "sit", "phone", "punch", "aim", "cower", "dance"]
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for i in anims.size():
		var h := Humanoid.new()
		add_child(h)
		h.set_look(Humanoid.random_look(rng))
		h.position = Vector3((i % 6) * 1.1 - 2.75, 0, -float(i / 6) * 1.6)
		h.rotation.y = PI + 0.5
		h.play(anims[i], 0.0)
		h.anim.seek(0.23, true)
		var l := Label3D.new(); l.text = anims[i]; l.pixel_size = 0.004; l.position = h.position + Vector3(0, 2.1, 0); add_child(l)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 1.6, 4.2)
	cam.look_at(Vector3(0, 0.9, -0.8))
	cam.make_current()
	for i in 10:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/claude-0/s/706041016735/scratchpad/shots/humans.jpg", 0.9)
	cam.position = Vector3(-2.2, 1.7, 1.2)
	cam.look_at(Vector3(-2.75, 1.55, 0))
	cam.fov = 30
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/claude-0/s/706041016735/scratchpad/shots/face.jpg", 0.9)
	get_tree().quit()
