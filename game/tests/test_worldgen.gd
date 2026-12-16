extends SceneTree
func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var w := WorldGen.new()
	w.build_heightmap("")
	var t1 := Time.get_ticks_msec()
	w.build_roads()
	var t2 := Time.get_ticks_msec()
	w.build_blocks()
	w.build_gameplay_points()
	var t3 := Time.get_ticks_msec()
	var live := 0
	for e in w.edges.size():
		if w.live_edge(e): live += 1
	var sig := 0
	for s in w.node_signal: sig += s
	print("heightmap ms=", t1 - t0, " roads ms=", t2 - t1, " blocks ms=", t3 - t2)
	print("nodes=", w.nodes.size(), " edges=", w.edges.size(), " live=", live, " signals=", sig)
	print("cells=", w.cells.size(), " buildings=", w.buildings.size(), " pois=", w.pois.size(), " specials=", w.specials.size())
	print("collectibles=", w.collectibles.size(), " stunts=", w.stunt_jumps.size(), " spawns=", w.spawn_points.keys())
	var types := {}
	for p in w.pois: types[p["type"]] = types.get(p["type"], 0) + 1
	print(types)
	var bridges := 0
	var tunnels := 0
	for e in w.edges:
		if e.get("dead", false): continue
		if e["bridge"]: bridges += 1
		if e["tunnel"]: tunnels += 1
	print("bridge edges=", bridges, " tunnel edges=", tunnels)
	# heightmap stats & picture
	var img := Image.create(801, 801, false, Image.FORMAT_RGB8)
	for j in 801:
		for i in 801:
			var h := w.height[j * 801 + i]
			var c := Color(0.1, 0.2, 0.5) if h < 0.0 else Color(0.3 + h / 300.0, 0.5 + h / 400.0, 0.3)
			var x := -3200.0 + i * 8.0
			var z := -3200.0 + j * 8.0
			var d := WorldGen.district_at(x, z)
			if h >= 0.0:
				c = c.lerp(Color.from_hsv(float(d) / 14.0, 0.6, 0.9), 0.35)
			img.set_pixel(i, j, c)
	for e in w.edges:
		if e.get("dead", false): continue
		var a: Vector3 = w.nodes[e["a"]]
		var b: Vector3 = w.nodes[e["b"]]
		var col := Color.WHITE if not e["bridge"] else Color.ORANGE
		if e["tunnel"]: col = Color.RED
		for k in 20:
			var p := a.lerp(b, k / 20.0)
			img.set_pixel(clampi(int((p.x + 3200) / 8), 0, 800), clampi(int((p.z + 3200) / 8), 0, 800), col)
	for b in w.buildings:
		var r: Rect2 = b["rect"]
		var c2 := Color(0.15, 0.15, 0.15) if b["poi"] == "" else Color.MAGENTA
		img.set_pixel(clampi(int((r.get_center().x + 3200) / 8), 0, 800), clampi(int((r.get_center().y + 3200) / 8), 0, 800), c2)
	img.save_png("/tmp/claude-0/s/706041016735/scratchpad/map.png")
	quit()
