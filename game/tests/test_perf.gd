extends SceneTree
func _init() -> void:
	var w := WorldGen.new()
	w._define_highways()
	var t0 := Time.get_ticks_usec()
	var s := 0.0
	for k in 20000:
		s += w.raw_height(randf_range(-3000, 3000), randf_range(-3000, 3000))
	var t1 := Time.get_ticks_usec()
	print("raw_height us/sample: ", (t1 - t0) / 20000.0)
	t0 = Time.get_ticks_usec()
	for k in 20000:
		s += WorldGen.district_at(randf_range(-3000, 3000), randf_range(-3000, 3000))
	print("district us: ", (Time.get_ticks_usec() - t0) / 20000.0)
	t0 = Time.get_ticks_usec()
	for k in 20000:
		s += w.noise_mtn.get_noise_2d(randf(), randf())
	print("noise us: ", (Time.get_ticks_usec() - t0) / 20000.0)
	t0 = Time.get_ticks_usec()
	w._compute_corridors()
	print("corridors ms: ", (Time.get_ticks_usec() - t0) / 1000.0)
	quit()
