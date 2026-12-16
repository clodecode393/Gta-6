extends Node3D
## Builds the world with sky/weather/streaming and saves screenshots + render stats.
var out_dir := "/tmp/claude-0/s/706041016735/scratchpad/shots/"
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Settings.apply_preset(OS.get_environment("PRESET") if OS.get_environment("PRESET") != "" else "medium")
	var t0 := Time.get_ticks_msec()
	var gen := WorldGen.new()
	gen.generate("user://hm_test.bin")
	var t1 := Time.get_ticks_msec()
	var wb := WorldBuilder.new()
	add_child(wb)
	await wb.build(gen)
	var sky := SkyWeather.new()
	add_child(sky)
	var st := Streamer.new()
	add_child(st)
	st.setup(gen, wb)
	sky.lamp_positions_cb = st.nearest_lamps
	var t2 := Time.get_ticks_msec()
	print("gen ms=", t1 - t0, " build ms=", t2 - t1)
	var cam := Camera3D.new()
	cam.far = 6000
	cam.fov = 70
	add_child(cam)
	cam.make_current()
	var views := [
		["d_street", 13.0, "clear", Vector3(-150, 6, 410), Vector3(-150, 6, 200)],
		["d_downtown_air", 15.0, "clear", Vector3(250, 160, 500), Vector3(0, 60, -100)],
		["d_suburbs", 10.0, "clear", Vector3(-2450, 25, 650), Vector3(-2400, 5, 450)],
		["d_beach", 17.5, "clear", Vector3(2100, 12, -300), Vector3(2350, 3, -240)],
		["e_sunset_city", 19.6, "cloudy", Vector3(900, 90, 900), Vector3(0, 40, 0)],
		["n_night_street", 23.0, "clear", Vector3(-150, 6, 410), Vector3(-150, 6, 200)],
		["n_night_air", 22.5, "clear", Vector3(400, 220, 700), Vector3(0, 0, -200)],
		["r_rain_street", 12.0, "heavy_rain", Vector3(500, 5, 130), Vector3(500, 4, -100)],
		["f_fog_hills", 8.0, "fog", Vector3(1300, 70, -1500), Vector3(1250, 40, -2100)],
		["m_mountain", 9.0, "clear", Vector3(-600, 60, -2300), Vector3(-1500, 50, -2400)],
	]
	for v in views:
		Game.time_hours = v[1]
		sky.set_weather(v[2], true)
		sky.wetness = 1.0 if String(v[2]).contains("rain") else 0.0
		cam.global_position = v[3]
		cam.look_at(v[4])
		sky.player_pos = cam.global_position
		st.force_load(cam.global_position)
		wb.update_water(cam.global_position)
		for i in 8:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_jpg(out_dir + String(v[0]) + ".jpg", 0.85)
		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var prim := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var obj := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		print("shot %s draws=%d objects=%d prims=%dk loaded_chunks=%d" % [v[0], dc, obj, prim / 1000, st.loaded.size()])
	print("vram MB=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, " static MB=", OS.get_static_memory_usage() / 1048576)
	get_tree().quit()
