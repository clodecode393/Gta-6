class_name WorldBuilder
extends Node3D
## Turns WorldGen data into renderable, collidable geometry:
## terrain (2 LODs), per-chunk roads/sidewalks/buildings (+collision, occluders), far HLOD skyline, water, landmarks.

signal progress(fraction: float, text: String)

const SUPER := 1024.0
const TERRAIN_CHUNK := 400.0

var gen: WorldGen
var near_instances: Array[GeometryInstance3D] = []   # chunk-level detail meshes (end = draw distance)
var hlod_instances: Array[GeometryInstance3D] = []   # skyline boxes (begin = draw distance)
var terrain_lod0: Array[GeometryInstance3D] = []
var terrain_lod1: Array[GeometryInstance3D] = []
var colliders: Array[StaticCollider] = []
var height_tex: ImageTexture
var water: MeshInstance3D
var chunk_roots := {}
var occluders: Array[OccluderInstance3D] = []
var chunk_data := {}
var landmarks: Landmarks
## --- city streaming: only districts around the camera/player (and AI-driven cars) are built;
## far ones are freed (meshes, collision, occluders). The far skyline is covered by the HLOD.
var city_root: Node3D
var built := {}             # key -> {"node", "col", "meshes", "occ"}
var stream_enabled := true
var _queue: Array[Vector2i] = []
var _in_progress := {}      # key being built in the background (at most one)
var _epoch := 0
var _stream_t := 0.0
var stats := {"built": 0, "unloaded": 0, "max_build_ms": 0.0, "total_build_ms": 0.0}

var _terrain_task := -1     # the worker threads are building the terrain

func _exit_tree() -> void:
	if _terrain_task >= 0:
		# the window was closed during loading: the threads still read the world, which must not go away under them
		# (the game used to end with a crash message)
		WorkerThreadPool.wait_for_group_task_completion(_terrain_task)
		_terrain_task = -1
	for c in colliders:
		c.free_all()
	colliders.clear()

func space() -> RID:
	return get_world_3d().space

func new_collider(owner: Object = null, layer := 1) -> StaticCollider:
	var c := StaticCollider.new(space(), (owner if owner else self).get_instance_id(), layer)
	colliders.append(c)
	return c

func build(g: WorldGen) -> void:
	gen = g
	progress.emit(0.30, "Рельеф острова...")
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	_build_height_texture()
	_build_terrain_collision()
	var t1 := Time.get_ticks_msec()
	_build_world_shell()
	var t2 := Time.get_ticks_msec()
	await _build_terrain()
	print("[world] terrain collision %d ms, ground shell %d ms (%d boxes), terrain meshes %d ms" % [t1 - t0, t2 - t1, shell_boxes, Time.get_ticks_msec() - t2])
	progress.emit(0.50, "Улицы и кварталы...")
	await get_tree().process_frame
	await _build_city_chunks()
	progress.emit(0.78, "Силуэт города...")
	await get_tree().process_frame
	_build_hlod()
	progress.emit(0.82, "Мосты, порт, аэропорт...")
	await get_tree().process_frame
	landmarks = Landmarks.new()
	landmarks.name = "Landmarks"
	add_child(landmarks)
	landmarks.build(self, gen, gen.specials)
	_build_water()
	apply_settings()
	Settings.changed.connect(apply_settings)

func apply_settings() -> void:
	var dd := Settings.draw_distance()
	for gi in near_instances:
		if is_instance_valid(gi):
			gi.visibility_range_end = dd
			gi.visibility_range_end_margin = 30.0
	for gi in hlod_instances:
		if is_instance_valid(gi):
			gi.visibility_range_begin = dd - 120.0
			gi.visibility_range_end = maxf(dd * 4.0, 3500.0)
	for gi in terrain_lod0:
		gi.visibility_range_end = minf(dd, 700.0)
	for gi in terrain_lod1:
		gi.visibility_range_begin = minf(dd, 700.0) - 20.0
	var so := Settings.g("shadow_quality") as int
	for gi in near_instances:
		if is_instance_valid(gi) and gi.has_meta("shadow"):
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if so > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for o in occluders:
		o.visible = bool(Settings.g("occlusion_culling"))

# ===================================================================== terrain
func _build_height_texture() -> void:
	var img := Image.create_from_data(WorldGen.HM_N, WorldGen.HM_N, false, Image.FORMAT_RF, gen.height.to_byte_array())
	height_tex = ImageTexture.create_from_image(img)

func _build_terrain_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = WorldGen.HM_N
	hm.map_depth = WorldGen.HM_N
	var data := PackedFloat32Array()
	data.resize(gen.height.size())
	var inv := 1.0 / WorldGen.HM_STEP
	for k in gen.height.size():
		data[k] = gen.height[k] * inv
	hm.map_data = data
	cs.shape = hm
	cs.scale = Vector3.ONE * WorldGen.HM_STEP
	body.add_child(cs)
	add_child(body)

## The ground is solid all the way down, so nothing can tunnel through it even at 1000+ km/h:
## under the thin heightmap surface every 128 m tile is a block of rock from 3 m below its lowest
## point down to a 1.4 km thick bedrock slab under the whole world; tall invisible walls stand
## out at sea along the edges of the world, so nothing can leave it either.
const BEDROCK_TOP := -60.0
const BEDROCK_BOTTOM := -1500.0
const WALL_TOP := 2600.0
const WALL_INSET := 40.0
var shell_boxes := 0

func _build_world_shell() -> void:
	var col := new_collider(self, Layers.WORLD)
	var H := WorldGen.HALF
	var L := Isles.LIMIT
	col.add_aabb(Vector3(-L - 300.0, BEDROCK_BOTTOM, -L - 300.0), Vector3(L + 300.0, BEDROCK_TOP, L + 300.0))
	for q: Array in shell_tiles(gen.height, WorldGen.HM_N, Vector2(-H, -H)):
		col.add_aabb(q[0], q[1])
		shell_boxes += 1
	# the open sea around the height map: a flat floor out to the edge of the world (the islands out there stand on it)
	var f := Isles.FLOOR - 0.3
	col.add_aabb(Vector3(-L, BEDROCK_TOP - 1.0, -L), Vector3(L, f, -H))
	col.add_aabb(Vector3(-L, BEDROCK_TOP - 1.0, H), Vector3(L, f, L))
	col.add_aabb(Vector3(-L, BEDROCK_TOP - 1.0, -H), Vector3(-H, f, H))
	col.add_aabb(Vector3(H, BEDROCK_TOP - 1.0, -H), Vector3(L, f, H))
	# walls: inner faces WALL_INSET inside the edge of the world
	var e := L - WALL_INSET
	col.add_aabb(Vector3(-L - 300.0, BEDROCK_BOTTOM, -L - 300.0), Vector3(L + 300.0, WALL_TOP, -e))
	col.add_aabb(Vector3(-L - 300.0, BEDROCK_BOTTOM, e), Vector3(L + 300.0, WALL_TOP, L + 300.0))
	col.add_aabb(Vector3(-L - 300.0, BEDROCK_BOTTOM, -e), Vector3(-e, WALL_TOP, e))
	col.add_aabb(Vector3(e, BEDROCK_BOTTOM, -e), Vector3(L + 300.0, WALL_TOP, e))
	shell_boxes += 9

## the blocks of rock under a height map of n x n samples whose north-west corner is at o: [[min, max], …]
## (for the old map and every island; runs on worker threads too)
static func shell_tiles(h: PackedFloat32Array, N: int, o: Vector2) -> Array:
	var out: Array = []
	var per := 16                      # heightmap samples per tile side (16 * 8 m = 128 m)
	var tiles := int(ceil(float(N - 1) / per))
	var step := per * WorldGen.HM_STEP
	var x_end := o.x + (N - 1) * WorldGen.HM_STEP
	for tj in tiles:
		var j0 := tj * per
		var j1 := mini(j0 + per, N - 1)
		var run_i := -1
		var run_top := 0.0
		for ti in tiles + 1:
			var top := NAN
			if ti < tiles:
				var i0 := ti * per
				var i1 := mini(i0 + per, N - 1)
				var mn := 1e9
				for j in range(j0, j1 + 1):
					var row := j * N
					for i in range(i0, i1 + 1):
						mn = minf(mn, h[row + i])
				top = floorf(mn - 3.0)
			if run_i >= 0 and top != run_top:
				var x0 := o.x + run_i * step
				var x1 := minf(o.x + ti * step, x_end)
				out.append([Vector3(x0, BEDROCK_TOP - 1.0, o.y + j0 * WorldGen.HM_STEP), Vector3(x1, run_top, o.y + j1 * WorldGen.HM_STEP)])
				run_i = -1
			if ti < tiles and run_i < 0 and top > BEDROCK_TOP:
				run_i = ti
				run_top = top
	return out

func _terrain_color(x: float, z: float, h: float) -> Color:
	# splat weights r=grass g=sand b=rock a=dirt
	var d := WorldGen.district_at(x, z)
	var dc := WorldGen.coast_dist(x, z)
	var c := Color(1, 0, 0, 0)
	if h < 2.5 or (dc < 150.0 and x > 1700.0 and z < 2500.0):
		c = Color(0, 1, 0, 0)
	if d == WorldGen.D.MOUNTAINS:
		var rk := smoothstep(40.0, 160.0, h)
		c = Color(1.0 - rk, 0, rk, 0.2)
	elif d == WorldGen.D.FARMLAND:
		var f := fposmod(floor(x / 90.0) * 7.0 + floor(z / 140.0) * 3.0, 5.0)
		c = Color(0.7, 0, 0, 0.6) if f < 2.0 else Color(1, 0, 0, 0.1)
	elif d == WorldGen.D.PORT or d == WorldGen.D.AIRPORT:
		c = Color(0.6, 0, 0, 0.5)
	elif d == WorldGen.D.DESERT or d == WorldGen.D.TOWN:
		# sand with dusty patches, bare rock up the mesas
		var dust := 0.25 + 0.2 * gen.noise_det.get_noise_2d(x * 0.05, z * 0.05)
		var rk2 := smoothstep(14.0, 24.0, h)
		c = Color(0.0, 1.0 - dust - rk2, rk2, dust)
	if absf(x - WorldGen.RIVER_X) < 62.0:
		c = Color(0.2, 0.3, 0.4, 0.4)
	if h < -0.5:
		c = Color(0, 1, 0.1, 0)
	return c

func _terrain_lowered(x: float, z: float) -> bool:
	var d := WorldGen.district_at(x, z)
	if not WorldGen.is_city(d):
		return false
	return d == WorldGen.D.NOVA_CITY or gen.cells.has(Vector2i(floori(x / WorldGen.GRID), floori(z / WorldGen.GRID)))

func _build_terrain() -> void:
	var mat := Mats.get_mat("terrain")
	var n := int(WorldGen.HALF * 2.0 / TERRAIN_CHUNK)
	var per := int(TERRAIN_CHUNK / WorldGen.HM_STEP)  # samples per chunk side (50)
	var root := Node3D.new()
	root.name = "Terrain"
	add_child(root)
	var keys: Array[Vector2i] = []
	for cz in n:
		for cx in n:
			var maxh := -100.0
			for j in range(cz * per, cz * per + per + 1, 5):
				for i in range(cx * per, cx * per + per + 1, 5):
					maxh = maxf(maxh, gen.height[mini(j, WorldGen.HM_N - 1) * WorldGen.HM_N + mini(i, WorldGen.HM_N - 1)])
			if maxh >= -2.0:
				keys.append(Vector2i(cx, cz))
	# the vertex data of every chunk is computed on all CPU cores; meshes are made on this thread
	var results: Array = []
	for k in keys:
		results.append([])
	var task := WorkerThreadPool.add_group_task(_terrain_chunk_job.bind(keys, results, per), keys.size(), -1, true, "terrain")
	_terrain_task = task
	while not WorkerThreadPool.is_group_task_completed(task):
		progress.emit(0.30 + 0.2 * float(WorkerThreadPool.get_group_processed_element_count(task)) / maxf(keys.size(), 1.0), "Рельеф острова...")
		await get_tree().process_frame
	_terrain_task = -1
	WorkerThreadPool.wait_for_group_task_completion(task)
	for idx in keys.size():
		var res: Array = results[idx]
		for lod in [0, 1]:
			var mb: MeshBuilder = res[lod]
			var mi := MeshInstance3D.new()
			mi.mesh = mb.commit(null, mat)
			mi.position = res[2]
			# UVs from add_grid are local; terrain shader uses world position so that's fine
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if lod == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(mi)
			if lod == 0:
				terrain_lod0.append(mi)
			else:
				mi.visibility_range_end = 9000.0
				terrain_lod1.append(mi)

## one terrain chunk (both LODs) -> results[idx] = [MeshBuilder lod0, MeshBuilder lod1, origin]; runs on worker threads
func _terrain_chunk_job(idx: int, keys: Array[Vector2i], results: Array, per: int) -> void:
	var N := WorldGen.HM_N
	var i0 := keys[idx].x * per
	var j0 := keys[idx].y * per
	var out: Array = results[idx]
	for lod in [0, 1]:
		var step := 1 if lod == 0 else 5
		var cnt := per / step
		var hs := PackedFloat32Array()
		var ns := PackedVector3Array()
		var cs := PackedColorArray()
		hs.resize((cnt + 1) * (cnt + 1))
		ns.resize(hs.size())
		cs.resize(hs.size())
		for j in cnt + 1:
			for i in cnt + 1:
				var gi := mini(i0 + i * step, N - 1)
				var gj := mini(j0 + j * step, N - 1)
				var x := -WorldGen.HALF + gi * WorldGen.HM_STEP
				var z := -WorldGen.HALF + gj * WorldGen.HM_STEP
				var h := gen.height[gj * N + gi]
				# normal straight from the neighbouring samples (cheaper than four bilinear lookups)
				var hl := gen.height[gj * N + maxi(gi - 1, 0)]
				var hr := gen.height[gj * N + mini(gi + 1, N - 1)]
				var hd := gen.height[maxi(gj - 1, 0) * N + gi]
				var hu := gen.height[mini(gj + 1, N - 1) * N + gi]
				if _terrain_lowered(x, z):
					h -= 0.35
				var k := j * (cnt + 1) + i
				hs[k] = h
				ns[k] = Vector3(hl - hr, 2.0 * WorldGen.HM_STEP, hd - hu).normalized()
				cs[k] = _terrain_color(x, z, h)
		var mb := MeshBuilder.new()
		mb.add_grid(0.0, 0.0, WorldGen.HM_STEP * step, cnt, cnt, hs, ns, cs)
		out.append(mb)
	out.append(Vector3(-WorldGen.HALF + i0 * WorldGen.HM_STEP, 0, -WorldGen.HALF + j0 * WorldGen.HM_STEP))

# ===================================================================== city chunks
func _chunk_key(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / WorldGen.CHUNK), floori(z / WorldGen.CHUNK))

func _build_city_chunks() -> void:
	var by_chunk := {}
	var add := func(k: Vector2i, kind: String, v: Variant) -> void:
		if not by_chunk.has(k):
			by_chunk[k] = {"edges": [], "nodes": [], "cells": [], "buildings": []}
		(by_chunk[k][kind] as Array).append(v)
	for e in gen.edges.size():
		if not gen.live_edge(e):
			continue
		var ed: Dictionary = gen.edges[e]
		var m := (gen.nodes[ed["a"]] + gen.nodes[ed["b"]]) * 0.5
		add.call(_chunk_key(m.x, m.z), "edges", e)
	for n in gen.nodes.size():
		if not (gen.node_edges[n] as Array).is_empty():
			add.call(_chunk_key(gen.nodes[n].x, gen.nodes[n].z), "nodes", n)
	for c in gen.cells.keys():
		var cell: Dictionary = gen.cells[c]
		var ctr := (cell["slab"] as Rect2).get_center()
		add.call(_chunk_key(ctr.x, ctr.y), "cells", cell)
	for i in gen.buildings.size():
		var b: Dictionary = gen.buildings[i]
		if b.has("gone"):
			continue
		var ctr2 := (b["rect"] as Rect2).get_center()
		add.call(_chunk_key(ctr2.x, ctr2.y), "buildings", i)
	city_root = Node3D.new()
	city_root.name = "City"
	add_child(city_root)
	chunk_data = by_chunk
	print("[world] city: %d chunks, streamed around the player" % by_chunk.size())

## distance (XZ) from a point to a city chunk's square
static func chunk_dist(k: Vector2i, p: Vector3) -> float:
	var x0 := k.x * WorldGen.CHUNK
	var z0 := k.y * WorldGen.CHUNK
	var dx := maxf(maxf(x0 - p.x, p.x - (x0 + WorldGen.CHUNK)), 0.0)
	var dz := maxf(maxf(z0 - p.z, p.z - (z0 + WorldGen.CHUNK)), 0.0)
	return sqrt(dx * dx + dz * dz)

func load_radius() -> float:
	return maxf(Settings.draw_distance(), 300.0) + 180.0

## Builds every chunk around `pos` right now (loading screen, teleports).
func force_load(pos: Vector3, radius := -1.0) -> void:
	if chunk_data.is_empty():
		return
	var r := load_radius() if radius < 0.0 else radius
	_epoch += 1   # abort a chunk that is being built in the background
	_in_progress.clear()
	var keys: Array = []
	for k in chunk_data.keys():
		if not built.has(k):
			var d := chunk_dist(k, pos)
			if d < r:
				keys.append([d, k])
	keys.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for e in keys:
		_build_chunk(city_root, e[1], chunk_data[e[1]], 0)
	_queue.clear()
	_stream_t = 0.0

func _process(delta: float) -> void:
	if not stream_enabled or chunk_data.is_empty():
		return
	_stream_t -= delta
	if _stream_t <= 0.0:
		_stream_t = 0.35
		_update_stream()
	if _in_progress.is_empty() and not _queue.is_empty():
		_build_next()

func _stream_points() -> Array:
	var pts: Array = []
	var cam := get_viewport().get_camera_3d()
	if cam:
		pts.append(cam.global_position)
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl:
		pts.append(pl.global_position)
	return pts

func _update_stream() -> void:
	var main := _stream_points()
	if main.is_empty():
		return
	# AI-driven cars (police chases, race rivals, mission cars) keep collision around them
	var ai_pts: Array = []
	for v in get_tree().get_nodes_in_group("vehicles"):
		var veh := v as Vehicle
		if veh and veh.mode == Vehicle.Mode.DRIVEN and (veh.ai != null or veh.npc_driver):
			ai_pts.append(veh.global_position)
	var R := load_radius()
	var want: Array = []
	for k in chunk_data.keys():
		var d := INF
		for p in main:
			d = minf(d, chunk_dist(k, p))
		var dai := INF
		for p in ai_pts:
			dai = minf(dai, chunk_dist(k, p))
		if built.has(k):
			if d > R + 220.0 and dai > 380.0:
				_unload_chunk(k)
		elif d < R or dai < 160.0:
			want.append([minf(d, dai + 200.0), k])
	want.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_queue.clear()
	for e in want:
		_queue.append(e[1])

func _build_next() -> void:
	var k: Vector2i = _queue.pop_front()
	if built.has(k) or not chunk_data.has(k):
		return
	_in_progress[k] = true
	var budget := 1500 if Settings.is_lowend() else 2500
	await _build_chunk(city_root, k, chunk_data[k], budget)
	_in_progress.erase(k)

func _unload_chunk(k: Vector2i) -> void:
	var c: Dictionary = built[k]
	built.erase(k)
	chunk_roots.erase(k)
	for mi in c["meshes"]:
		near_instances.erase(mi)
	if c["occ"] != null:
		occluders.erase(c["occ"])
	var col: StaticCollider = c["col"]
	col.free_all()
	colliders.erase(col)
	(c["node"] as Node).queue_free()
	stats["unloaded"] = int(stats["unloaded"]) + 1

func _add_mesh(parent: Node3D, mb: MeshBuilder, mat: Material, origin: Vector3, shadow := true, near := true) -> MeshInstance3D:
	if mb.is_empty():
		return null
	for i in mb.verts.size():
		mb.verts[i] -= origin
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, mat)
	mi.position = origin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shadow:
		mi.set_meta("shadow", true)
	parent.add_child(mi)
	if near:
		near_instances.append(mi)
	return mi

## Builds one city chunk. With budget_usec > 0 the work is spread over several frames
## (returns false if it was aborted by force_load); with 0 it runs synchronously.
func _build_chunk(root: Node3D, key: Vector2i, data: Dictionary, budget_usec := 0) -> bool:
	var epoch := _epoch
	var t_begin := Time.get_ticks_usec()
	var t0 := t_begin
	var work_us := 0
	var node := Node3D.new()
	node.name = "C_%d_%d" % [key.x, key.y]
	var origin := Vector3((key.x + 0.5) * WorldGen.CHUNK, WorldGen.CITY_Y, (key.y + 0.5) * WorldGen.CHUNK)
	var col := new_collider(node)
	var roads := MeshBuilder.new()
	roads.use_uv2 = true
	var ground := MeshBuilder.new()
	ground.use_uv2 = true
	var bld := MeshBuilder.new()
	bld.use_uv2 = true
	var deco := MeshBuilder.new()   # small vertex-coloured details (parapets, AC units, awnings)
	var pools := MeshBuilder.new()
	var occ_v := PackedVector3Array()
	var occ_i := PackedInt32Array()
	var items: Array = []
	for e in data["edges"]:
		items.append([0, e])
	for n in data["nodes"]:
		items.append([1, n])
	for cell in data["cells"]:
		items.append([2, cell])
	for bi in data["buildings"]:
		items.append([3, bi])
	for it in items:
		match int(it[0]):
			0: _road_edge(roads, deco, col, int(it[1]))
			1: _road_node(roads, int(it[1]))
			2: _cell_slab(ground, col, it[1])
			3: _building(bld, deco, pools, col, gen.buildings[int(it[1])], occ_v, occ_i)
		if budget_usec > 0 and Time.get_ticks_usec() - t0 > budget_usec:
			work_us += Time.get_ticks_usec() - t0
			await get_tree().process_frame
			t0 = Time.get_ticks_usec()
			if epoch != _epoch or built.has(key) or not is_inside_tree():
				col.free_all()
				colliders.erase(col)
				node.free()
				return false
	root.add_child(node)
	chunk_roots[key] = node
	var meshes: Array = []
	for m in [_add_mesh(node, roads, Mats.get_mat("road"), origin, false), _add_mesh(node, ground, Mats.get_mat("ground"), origin, false),
			_add_mesh(node, bld, Mats.get_mat("building"), origin, true), _add_mesh(node, deco, Mats.get_mat("vcolor"), origin, true),
			_add_mesh(node, pools, Mats.get_mat("water_pool"), origin, false)]:
		if m != null:
			meshes.append(m)
	var oi: OccluderInstance3D = null
	if not occ_i.is_empty():
		oi = OccluderInstance3D.new()
		var ao := ArrayOccluder3D.new()
		ao.set_arrays(occ_v, occ_i)
		oi.occluder = ao
		node.add_child(oi)
		occluders.append(oi)
	built[key] = {"node": node, "col": col, "meshes": meshes, "occ": oi}
	_apply_chunk_settings(meshes, oi)
	work_us += Time.get_ticks_usec() - t0
	stats["built"] = int(stats["built"]) + 1
	stats["total_build_ms"] = float(stats["total_build_ms"]) + work_us / 1000.0
	stats["max_build_ms"] = maxf(float(stats["max_build_ms"]), work_us / 1000.0 if budget_usec == 0 else float(budget_usec) / 1000.0)
	return true

func _apply_chunk_settings(meshes: Array, oi: OccluderInstance3D) -> void:
	var dd := Settings.draw_distance()
	var so := int(Settings.g("shadow_quality"))
	for gi in meshes:
		var g := gi as GeometryInstance3D
		g.visibility_range_end = dd
		g.visibility_range_end_margin = 30.0
		if g.has_meta("shadow"):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if so > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if oi:
		oi.visible = bool(Settings.g("occlusion_culling"))

# ----------------------------------------------------------------- roads
func _edge_sloped(ed: Dictionary) -> bool:
	var a: Vector3 = gen.nodes[ed["a"]]
	var b: Vector3 = gen.nodes[ed["b"]]
	if ed["bridge"] or ed["tunnel"]:
		return false
	var m := (a + b) * 0.5
	return absf(a.y - WorldGen.CITY_Y) > 0.05 or absf(b.y - WorldGen.CITY_Y) > 0.05 or absf(gen.height_at(m.x, m.z) - WorldGen.CITY_Y) > 0.05

func road_y(ed: Dictionary, p: Vector3) -> float:
	if ed["bridge"] or ed["tunnel"]:
		return WorldGen.CITY_Y
	return gen.height_at(p.x, p.z)

func _road_edge(mb: MeshBuilder, deco: MeshBuilder, col: StaticCollider, e: int) -> void:
	var ed: Dictionary = gen.edges[e]
	var a: Vector3 = gen.nodes[ed["a"]]
	var b: Vector3 = gen.nodes[ed["b"]]
	var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var right := Vector3(-dir.z, 0, dir.x)
	var w: float = ed["width"]
	var ra := gen.node_radius(ed["a"])
	var rb := gen.node_radius(ed["b"])
	var p0 := Vector3(a.x, 0, a.z) + dir * ra
	var p1 := Vector3(b.x, 0, b.z) - dir * rb
	var length := Vector3(p0.x, 0, p0.z).distance_to(Vector3(p1.x, 0, p1.z))
	if length < 0.5:
		return
	var type: int = ed["type"]
	mb.uv2 = Vector2(type, length)
	mb.col = Color(w / 40.0, 0, 0, 1)
	var segs := 1
	if _edge_sloped(ed):
		segs = maxi(1, int(length / 10.0))
	var hw := w * 0.5
	if segs > 1 and not WorldGen.is_city(WorldGen.district_at((a.x + b.x) * 0.5, (a.z + b.z) * 0.5)):
		_road_cloth(mb, p0, p1, right, _mitre(int(ed["a"]), e, right), _mitre(int(ed["b"]), e, right), hw, length)
		segs = 0
	for s in segs:
		var t0 := float(s) / segs
		var t1 := float(s + 1) / segs
		var c0 := p0.lerp(p1, t0)
		var c1 := p0.lerp(p1, t1)
		c0.y = road_y(ed, c0) + 0.03
		c1.y = road_y(ed, c1) + 0.03
		var m0 := _mitre(int(ed["a"]), e, right) if s == 0 else right
		var m1 := _mitre(int(ed["b"]), e, right) if s == segs - 1 else right
		var l0 := c0 - m0 * hw
		var r0 := c0 + m0 * hw
		var l1 := c1 - m1 * hw
		var r1 := c1 + m1 * hw
		var n := (c1 - c0).cross(right).normalized()
		if n.y < 0:
			n = -n
		mb.add_quad(l0, r0, r1, l1, n, Vector2(0, t0 * length), Vector2(w, t0 * length), Vector2(w, t1 * length), Vector2(0, t1 * length))
	if type == WorldGen.RT.HIGHWAY and not ed["bridge"]:
		# central concrete barrier
		deco.col = Color(0.72, 0.71, 0.68)
		var y0 := road_y(ed, a)
		var y1 := road_y(ed, b)
		var q0 := Vector3(p0.x, y0, p0.z)
		var q1 := Vector3(p1.x, y1, p1.z)
		_wall_strip(deco, q0, q1, 0.5, 0.85)
		var mid := (q0 + q1) * 0.5 + Vector3(0, 0.45, 0)
		var xf := Transform3D(Basis.looking_at(dir, Vector3.UP), mid)
		col.add_box(xf, Vector3(0.5, 0.9, length))
	if type == WorldGen.RT.COUNTRY or (type == WorldGen.RT.HIGHWAY and not WorldGen.is_city(WorldGen.district_at((a.x + b.x) * 0.5, (a.z + b.z) * 0.5))):
		if not ed["bridge"] and not ed["tunnel"]:
			deco.col = Color(0.75, 0.76, 0.78)
			for sd: float in [-1.0, 1.0]:
				var o := right * (hw + 0.4) * sd
				_wall_strip(deco, Vector3(p0.x, road_y(ed, a), p0.z) + o, Vector3(p1.x, road_y(ed, b), p1.z) + o, 0.12, 0.75, 0.45)

## which way a road is cut off at its end: in a gentle bend halfway to the next piece, so that no gap gapes on the outside
func _mitre(n: int, e: int, right: Vector3) -> Vector3:
	var all: Array = gen.node_edges[n]
	if all.size() != 2 or gen.node_radius(n) > 0.0:
		return right
	var o: int = all[1] if int(all[0]) == e else all[0]
	var ed: Dictionary = gen.edges[o]
	if ed["bridge"] or absf(float(ed["width"]) - float(gen.edges[e]["width"])) > 0.1:
		return right
	var d := gen.edge_dir(o, n)
	var r2 := Vector3(-d.z, 0, d.x)
	if r2.dot(right) < 0.0:
		r2 = -r2
	var m := (r2 + right).normalized()
	return m / maxf(m.dot(right), 0.5)

## a country road on hilly ground: a fine net that lies on it everywhere (in long flat pieces the bumps came through)
func _road_cloth(mb: MeshBuilder, p0: Vector3, p1: Vector3, right: Vector3, m0: Vector3, m1: Vector3, hw: float, length: float) -> void:
	var rows := maxi(1, ceili(length / 3.0))
	const ACROSS := 4
	var pts := PackedVector3Array()
	for i in rows + 1:
		var c := p0.lerp(p1, float(i) / rows)
		for j in ACROSS + 1:
			var p := c + (m0 if i == 0 else (m1 if i == rows else right)) * (float(j) / ACROSS * 2.0 - 1.0) * hw
			p.y = gen.surface_at(p.x, p.z) + 0.07
			pts.append(p)
	for i2 in rows:
		for j2 in ACROSS:
			var k := i2 * (ACROSS + 1) + j2
			var l0 := pts[k]
			var r0 := pts[k + 1]
			var l1 := pts[k + ACROSS + 1]
			var r1 := pts[k + ACROSS + 2]
			var n := (l1 - l0).cross(r0 - l0).normalized()
			if n.y < 0.0:
				n = -n
			var u0 := float(j2) / ACROSS * hw * 2.0
			var u1 := float(j2 + 1) / ACROSS * hw * 2.0
			var v0 := float(i2) / rows * length
			var v1 := float(i2 + 1) / rows * length
			mb.add_quad(l0, r0, r1, l1, n, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))

## a thin wall/barrier strip from a to b (base at a.y/b.y), optional raised gap
func _wall_strip(mb: MeshBuilder, a: Vector3, b: Vector3, thick: float, hgt: float, lift := 0.0) -> void:
	var dir := (b - a)
	dir.y = 0
	dir = dir.normalized()
	var r := Vector3(-dir.z, 0, dir.x) * thick * 0.5
	var up0 := Vector3(0, lift, 0)
	var up1 := Vector3(0, lift + hgt - (0.0 if lift == 0.0 else hgt * 0.6), 0)
	var top := hgt if lift == 0.0 else hgt * 0.4
	up1 = Vector3(0, lift + top, 0)
	mb.add_quad(a - r + up0, b - r + up0, b - r + up1, a - r + up1, -r.normalized())
	mb.add_quad(a + r + up0, b + r + up0, b + r + up1, a + r + up1, r.normalized())
	mb.add_quad(a - r + up1, b - r + up1, b + r + up1, a + r + up1, Vector3.UP)

func _road_node(mb: MeshBuilder, n: int) -> void:
	var r := gen.node_radius(n)
	if r <= 0.0:
		return
	var p := gen.nodes[n]
	var y := p.y + 0.045
	var deg: int = (gen.node_edges[n] as Array).size()
	mb.uv2 = Vector2(4, 0)
	mb.col = Color(r * 2.0 / 40.0, 0, 0, 1)
	var axis_aligned := true
	for e in gen.node_edges[n]:
		var d := gen.edge_dir(e, n)
		if absf(d.x) > 0.05 and absf(d.z) > 0.05:
			axis_aligned = false
	if deg >= 3 and axis_aligned:
		mb.add_quad(Vector3(p.x - r, y, p.z - r), Vector3(p.x + r, y, p.z - r), Vector3(p.x + r, y, p.z + r), Vector3(p.x - r, y, p.z + r),
			Vector3.UP, Vector2(0, 0), Vector2(2 * r, 0), Vector2(2 * r, 2 * r), Vector2(0, 2 * r))
	else:
		# octagon patch for bends / non-grid junctions
		var rr := r * 1.12
		var c := Vector3(p.x, y, p.z)
		var hill := absf(p.y - WorldGen.CITY_Y) > 0.05 and not WorldGen.is_city(WorldGen.district_at(p.x, p.z))
		if hill:
			c.y = gen.surface_at(p.x, p.z) + 0.085
		for k in 8:
			var a0 := TAU * k / 8.0
			var a1 := TAU * (k + 1) / 8.0
			var q0 := c + Vector3(cos(a0), 0, sin(a0)) * rr
			var q1 := c + Vector3(cos(a1), 0, sin(a1)) * rr
			if hill:
				q0.y = gen.surface_at(q0.x, q0.z) + 0.085
				q1.y = gen.surface_at(q1.x, q1.z) + 0.085
			mb.add_tri(c, q0, q1, Vector3.UP,
				Vector2(rr, rr), Vector2(rr + cos(a0) * rr, rr + sin(a0) * rr), Vector2(rr + cos(a1) * rr, rr + sin(a1) * rr))

# ----------------------------------------------------------------- sidewalks / slabs
func _ground_kind(cell: Dictionary) -> int:
	match String(cell["kind"]):
		"park": return 2
		"parking", "gas": return 5
		"containers", "yard": return 4
	if String(cell.get("own", "")) in ["shops", "mall", "office", "sky", "works", "station", "clinic", "police", "fire"]:
		return 1
	var d: int = cell["district"]
	match d:
		WorldGen.D.SUBURBS, WorldGen.D.HILLS, WorldGen.D.PALMA_TOWN: return 2
		WorldGen.D.PORT: return 4
		WorldGen.D.TOWN: return 3
		WorldGen.D.DOWNTOWN, WorldGen.D.BUSINESS, WorldGen.D.AURORA_CBD: return 1
	return 1 if String(cell["kind"]) == "special" else 2

func _cell_slab(mb: MeshBuilder, col: StaticCollider, cell: Dictionary) -> void:
	var s: Rect2 = cell["slab"]
	var b: Rect2 = cell["build"]
	var inner_kind := _ground_kind(cell)
	var curb := 0.15
	if cell["sloped"]:
		# terrain-following slab: grid of quads; ring = sidewalk, rest = lawn
		# (cut along the lines of the height map and the edge of the lawn: with quads of 10 m the pavement hung
		# up to a metre above the ground, and people waded through it)
		var xs := _slab_cuts(s.position.x, s.end.x, b.position.x, b.end.x)
		var zs := _slab_cuts(s.position.y, s.end.y, b.position.y, b.end.y)
		var start_idx := mb.idx.size()
		for j in zs.size() - 1:
			for i in xs.size() - 1:
				var x0 := xs[i]
				var x1 := xs[i + 1]
				var z0 := zs[j]
				var z1 := zs[j + 1]
				var ctr := Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5)
				mb.uv2 = Vector2(inner_kind if b.has_point(ctr) else 0, 0)
				var p: Array[Vector3] = [Vector3(x0, gen.surface_at(x0, z0) + curb, z0), Vector3(x1, gen.surface_at(x1, z0) + curb, z0),
					Vector3(x1, gen.surface_at(x1, z1) + curb, z1), Vector3(x0, gen.surface_at(x0, z1) + curb, z1)]
				var n := ((p[1] - p[0]).cross(p[3] - p[0])).normalized()
				if n.y < 0:
					n = -n
				# (the same diagonal as the ground below has)
				mb.add_quad(p[1], p[2], p[3], p[0], n, Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1), Vector2(x0, z0))
		var faces := PackedVector3Array()
		for k in range(start_idx, mb.idx.size()):
			faces.append(mb.verts[mb.idx[k]])
		col.add_trimesh(faces)
		return
	var y: float = cell["y"]
	var top := y + curb
	var sw: float = cell["sidewalk"]
	# ring (sidewalk) as up to 4 strips + interior
	mb.uv2 = Vector2(0, 0)
	_flat_rect(mb, Rect2(s.position.x, s.position.y, s.size.x, b.position.y - s.position.y), top)
	_flat_rect(mb, Rect2(s.position.x, b.end.y, s.size.x, s.end.y - b.end.y), top)
	_flat_rect(mb, Rect2(s.position.x, b.position.y, b.position.x - s.position.x, b.size.y), top)
	_flat_rect(mb, Rect2(b.end.x, b.position.y, s.end.x - b.end.x, b.size.y), top)
	mb.uv2 = Vector2(inner_kind, 0)
	_flat_rect(mb, b, top)
	# curb faces
	mb.uv2 = Vector2(0, 0)
	var c := [Vector3(s.position.x, 0, s.position.y), Vector3(s.end.x, 0, s.position.y), Vector3(s.end.x, 0, s.end.y), Vector3(s.position.x, 0, s.end.y)]
	var ns := [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	for i in 4:
		var a: Vector3 = c[i]
		var bb: Vector3 = c[(i + 1) % 4]
		mb.add_quad(Vector3(a.x, y - 0.3, a.z), Vector3(bb.x, y - 0.3, bb.z), Vector3(bb.x, top, bb.z), Vector3(a.x, top, a.z), ns[i])
	col.add_aabb(Vector3(s.position.x, y - 0.6, s.position.y), Vector3(s.end.x, top, s.end.y))

func _slab_cuts(from: float, to: float, in0: float, in1: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([from])
	var all := [in0, in1]
	var g := ceilf(from / WorldGen.HM_STEP) * WorldGen.HM_STEP
	while g < to:
		all.append(g)
		g += WorldGen.HM_STEP
	all.sort()
	for v: float in all:
		if v > out[out.size() - 1] + 0.4 and v < to - 0.4:
			out.append(v)
	out.append(to)
	return out

func _flat_rect(mb: MeshBuilder, r: Rect2, y: float) -> void:
	if r.size.x <= 0.01 or r.size.y <= 0.01:
		return
	mb.add_quad(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y),
		Vector3.UP, Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y))

# ----------------------------------------------------------------- buildings
## returns [[Rect2, y_bottom, y_top], ...] — the massing boxes of a building
func building_parts(b: Dictionary) -> Array:
	return parts_of(b, gen.cells)

static func parts_of(b: Dictionary, cells: Dictionary) -> Array:
	var rect: Rect2 = b["rect"]
	var y0: float = b["y0"]
	var h: float = b["h"]
	var parts := []
	var tiers: Array = b.get("tiers", [])
	var tier_total := 0.0
	for t in tiers:
		tier_total += float(t[1])
	var base_rect := rect
	var y := y0
	if b.has("podium"):
		var ph: float = b["podium"]
		parts.append([rect, y, y + ph])
		y += ph
		base_rect = rect.grow(-minf(rect.size.x, rect.size.y) * 0.12)
	var base_h := maxf(h - tier_total - (y - y0), 3.0)
	parts.append([base_rect, y, y + base_h])
	y += base_h
	for t in tiers:
		parts.append([t[0], y, y + float(t[1])])
		y += float(t[1])
	if b.get("wing", false):
		var w := Rect2(rect.position.x - rect.size.x * 0.45, rect.position.y + rect.size.y * 0.3, rect.size.x * 0.5, rect.size.y * 0.6)
		var lot: Rect2 = b.get("lot", rect)
		if lot.encloses(w):
			var cell: Dictionary = cells.get(b["cell"], {})
			if cell.has("slab"):
				w = w.intersection((cell["slab"] as Rect2).grow(-WorldGen.BACK_PATH))      # not across the path round the block
			if w.size.x > 3.0 and w.size.y > 3.0:
				parts.append([w, y0, y0 + 3.5])
	return parts

func _building(mb: MeshBuilder, deco: MeshBuilder, pools: MeshBuilder, col: StaticCollider, b: Dictionary,
		occ_v: PackedVector3Array, occ_i: PackedInt32Array) -> void:
	var style: int = b["style"]
	var seed: float = b["seed"]
	var tint: Color = b["color"]
	var y0: float = b["y0"]
	mb.col = tint
	mb.uv2 = Vector2(seed, style)
	var parts := building_parts(b)
	var top_y := y0
	for p in parts:
		var r: Rect2 = p[0]
		var yb: float = p[1]
		var yt: float = p[2]
		top_y = maxf(top_y, yt)
		var gable: bool = String(b.get("roof", "flat")) == "gable" and p == parts[0]
		var foundation := yb - (1.5 if b["district"] == WorldGen.D.HILLS else 0.2)
		mb.add_box(Vector3(r.position.x, foundation, r.position.y), Vector3(r.end.x, yt, r.end.y), false, not gable, yb)
		col.add_aabb(Vector3(r.position.x, foundation, r.position.y), Vector3(r.end.x, yt, r.end.y))
		if gable:
			_gable_roof(mb, r, yt, col)
		elif yt - yb > 14.0:
			# parapet
			deco.col = tint.darkened(0.25)
			_parapet(deco, r, yt)
		if yt - yb > 12.0 and minf(r.size.x, r.size.y) > 12.0:
			_occluder_box(occ_v, occ_i, Vector3(r.position.x + 0.6, yb, r.position.y + 0.6), Vector3(r.end.x - 0.6, yt - 0.5, r.end.y - 0.6))
	var top_rect: Rect2 = parts[parts.size() - 1][0] if parts.size() > 0 else b["rect"]
	if b.get("wing", false) and parts.size() > 1:
		top_rect = parts[parts.size() - 2][0]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed * 100000.0)
	# roof clutter
	if String(b.get("roof", "flat")) == "flat" and style != WorldGen.BS.HOUSE:
		var nitems := 0
		if top_y - y0 > 9.0:
			nitems = rng.randi_range(1, 4)
		for k in nitems:
			var s := Vector3(rng.randf_range(1.5, 4.0), rng.randf_range(1.0, 2.5), rng.randf_range(1.5, 4.0))
			var px := rng.randf_range(top_rect.position.x + 2.0, maxf(top_rect.end.x - 2.0 - s.x, top_rect.position.x + 2.0))
			var pz := rng.randf_range(top_rect.position.y + 2.0, maxf(top_rect.end.y - 2.0 - s.z, top_rect.position.y + 2.0))
			if b.get("helipad", false) and Rect2(px, pz, s.x, s.z).grow(9.0).has_point(top_rect.get_center()):
				continue                                      # (the pad stays free)
			deco.col = Color(0.55, 0.56, 0.58) if k % 2 == 0 else Color(0.4, 0.42, 0.45)
			deco.add_box(Vector3(px, top_y, pz), Vector3(px + s.x, top_y + s.y, pz + s.z))
		if rng.randf() < 0.25 and style in [WorldGen.BS.APARTMENT, WorldGen.BS.BRICK, WorldGen.BS.SHOP]:
			# water tank on legs
			var c := top_rect.get_center()
			deco.col = Color(0.45, 0.33, 0.25)
			deco.add_cylinder(Vector3(c.x, top_y + 2.5, c.y), Vector3(c.x, top_y + 5.5, c.y), 1.8, 1.8, 10)
			deco.add_cylinder(Vector3(c.x, top_y + 5.5, c.y), Vector3(c.x, top_y + 6.6, c.y), 1.8, 0.2, 10, false)
			deco.col = Color(0.3, 0.3, 0.3)
			for lx: float in [-1.2, 1.2]:
				for lz: float in [-1.2, 1.2]:
					deco.add_box(Vector3(c.x + lx - 0.1, top_y, c.y + lz - 0.1), Vector3(c.x + lx + 0.1, top_y + 2.5, c.y + lz + 0.1))
	if b.has("antenna"):
		var c2 := top_rect.get_center()
		deco.col = Color(0.75, 0.75, 0.78)
		deco.add_cylinder(Vector3(c2.x + 3, top_y, c2.y + 3), Vector3(c2.x + 3, top_y + float(b["antenna"]), c2.y + 3), 0.35, 0.12, 6)
		deco.col = Color(1, 0.1, 0.1, 0.0)  # emissive red beacon
		deco.add_sphere(Vector3(c2.x + 3, top_y + float(b["antenna"]), c2.y + 3), Vector3(0.5, 0.5, 0.5), 6, 4)
	if b.get("helipad", false):
		var c3 := top_rect.get_center()
		deco.col = Color(0.25, 0.27, 0.3)
		deco.add_cylinder(Vector3(c3.x, top_y, c3.y), Vector3(c3.x, top_y + 0.25, c3.y), minf(top_rect.size.x, top_rect.size.y) * 0.4, minf(top_rect.size.x, top_rect.size.y) * 0.4, 16)
		deco.col = Color(0.95, 0.85, 0.2)
		var hs := 3.0
		deco.add_box(Vector3(c3.x - hs, top_y + 0.26, c3.y - 0.5), Vector3(c3.x + hs, top_y + 0.3, c3.y + 0.5))
		deco.add_box(Vector3(c3.x - hs, top_y + 0.26, c3.y - 4), Vector3(c3.x - hs + 1, top_y + 0.3, c3.y + 4))
		deco.add_box(Vector3(c3.x + hs - 1, top_y + 0.26, c3.y - 4), Vector3(c3.x + hs, top_y + 0.3, c3.y + 4))
		col.add_aabb(Vector3(c3.x - 8, top_y, c3.y - 8), Vector3(c3.x + 8, top_y + 0.25, c3.y + 8))
	# storefront awnings
	if style == WorldGen.BS.SHOP and b.has("face") and rng.randf() < 0.7:
		var f: Vector2 = b["face"]
		var r2: Rect2 = parts[0][0]
		var aw := Color.from_hsv(rng.randf(), 0.6, 0.75)
		deco.col = aw
		var ay := y0 + 3.6
		if absf(f.y) > 0.5:
			var z := r2.position.y if f.y < 0 else r2.end.y
			deco.add_box(Vector3(r2.position.x + 1, ay, minf(z, z + f.y * 2.0)), Vector3(r2.end.x - 1, ay + 0.25, maxf(z, z + f.y * 2.0)))
		else:
			var x := r2.position.x if f.x < 0 else r2.end.x
			deco.add_box(Vector3(minf(x, x + f.x * 2.0), ay, r2.position.y + 1), Vector3(maxf(x, x + f.x * 2.0), ay + 0.25, r2.end.y - 1))
	# stone foundation of a house on a slope (the floor sits on the highest ground under it)
	if b.has("plinth"):
		var pr0: Rect2 = b["rect"]
		var py: float = b["plinth"]
		deco.col = Color(0.55, 0.52, 0.48)
		deco.add_box(Vector3(pr0.position.x - 0.15, py, pr0.position.y - 0.15), Vector3(pr0.end.x + 0.15, y0 + 0.05, pr0.end.y + 0.15))
		col.add_aabb(Vector3(pr0.position.x, py, pr0.position.y), Vector3(pr0.end.x, y0, pr0.end.y))
	# mansion pool + garden walls
	if b.get("pool", false):
		var lot: Rect2 = b.get("lot", b["rect"])
		var rr: Rect2 = b["rect"]
		var f2: Vector2 = b.get("face", Vector2(0, -1))
		var pz2 := rr.end.y + 3.0 if f2.y < 0 else rr.position.y - 11.0
		var pr := Rect2(rr.get_center().x - 6.0, pz2, 12.0, 7.0)
		if lot.encloses(pr):
			deco.col = Color(0.9, 0.9, 0.88)
			deco.add_box(Vector3(pr.position.x - 0.8, y0 - 0.1, pr.position.y - 0.8), Vector3(pr.end.x + 0.8, y0 + 0.1, pr.end.y + 0.8))
			pools.add_quad(Vector3(pr.position.x, y0 + 0.12, pr.position.y), Vector3(pr.end.x, y0 + 0.12, pr.position.y),
				Vector3(pr.end.x, y0 + 0.12, pr.end.y), Vector3(pr.position.x, y0 + 0.12, pr.end.y), Vector3.UP)

func _gable_roof(mb: MeshBuilder, r: Rect2, y: float, col: StaticCollider) -> void:
	var along_x := r.size.x >= r.size.y
	var rise := minf(r.size.x, r.size.y) * 0.35
	var o := 0.5
	mb.uv2 = Vector2(mb.uv2.x, WorldGen.BS.TILEROOF)
	var ry := y + rise
	if along_x:
		var zm := r.get_center().y
		var a := Vector3(r.position.x - o, y - 0.2, r.position.y - o)
		var bq := Vector3(r.end.x + o, y - 0.2, r.position.y - o)
		var c := Vector3(r.end.x + o, ry, zm)
		var d := Vector3(r.position.x - o, ry, zm)
		var n1 := (bq - a).cross(d - a).normalized()
		if n1.y < 0:
			n1 = -n1
		mb.add_quad(a, bq, c, d, n1)
		var a2 := Vector3(r.position.x - o, y - 0.2, r.end.y + o)
		var b2 := Vector3(r.end.x + o, y - 0.2, r.end.y + o)
		var n2 := (b2 - a2).cross(d - a2).normalized()
		if n2.y < 0:
			n2 = -n2
		mb.add_quad(a2, b2, c, d, n2)
		mb.uv2 = Vector2(mb.uv2.x, WorldGen.BS.HOUSE)
		mb.add_tri(Vector3(r.position.x, y, r.position.y), Vector3(r.position.x, y, r.end.y), Vector3(r.position.x, ry, zm), Vector3.LEFT,
			Vector2(0, 0), Vector2(r.size.y, 0), Vector2(r.size.y * 0.5, rise))
		mb.add_tri(Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.end.x, ry, zm), Vector3.RIGHT,
			Vector2(0, 0), Vector2(r.size.y, 0), Vector2(r.size.y * 0.5, rise))
	else:
		var xm := r.get_center().x
		var a3 := Vector3(r.position.x - o, y - 0.2, r.position.y - o)
		var b3 := Vector3(r.position.x - o, y - 0.2, r.end.y + o)
		var c3 := Vector3(xm, ry, r.end.y + o)
		var d3 := Vector3(xm, ry, r.position.y - o)
		var n3 := (b3 - a3).cross(d3 - a3).normalized()
		if n3.y < 0:
			n3 = -n3
		mb.add_quad(a3, b3, c3, d3, n3)
		var a4 := Vector3(r.end.x + o, y - 0.2, r.position.y - o)
		var b4 := Vector3(r.end.x + o, y - 0.2, r.end.y + o)
		var n4 := (b4 - a4).cross(d3 - a4).normalized()
		if n4.y < 0:
			n4 = -n4
		mb.add_quad(a4, b4, c3, d3, n4)
		mb.uv2 = Vector2(mb.uv2.x, WorldGen.BS.HOUSE)
		mb.add_tri(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(xm, ry, r.position.y), Vector3.FORWARD,
			Vector2(0, 0), Vector2(r.size.x, 0), Vector2(r.size.x * 0.5, rise))
		mb.add_tri(Vector3(r.position.x, y, r.end.y), Vector3(r.end.x, y, r.end.y), Vector3(xm, ry, r.end.y), Vector3.BACK,
			Vector2(0, 0), Vector2(r.size.x, 0), Vector2(r.size.x * 0.5, rise))
	mb.uv2 = Vector2(mb.uv2.x, WorldGen.BS.HOUSE)
	col.add_aabb(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y + rise * 0.5, r.end.y))

func _parapet(mb: MeshBuilder, r: Rect2, y: float) -> void:
	var t := 0.35
	var h := 1.1
	mb.add_box(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y + h, r.position.y + t))
	mb.add_box(Vector3(r.position.x, y, r.end.y - t), Vector3(r.end.x, y + h, r.end.y))
	mb.add_box(Vector3(r.position.x, y, r.position.y + t), Vector3(r.position.x + t, y + h, r.end.y - t))
	mb.add_box(Vector3(r.end.x - t, y, r.position.y + t), Vector3(r.end.x, y + h, r.end.y - t))

func _occluder_box(v: PackedVector3Array, ind: PackedInt32Array, mn: Vector3, mx: Vector3) -> void:
	var b := v.size()
	for z in [mn.z, mx.z]:
		for y in [mn.y, mx.y]:
			for x in [mn.x, mx.x]:
				v.append(Vector3(x, y, z))
	# 12 triangles (corner index = xi + yi*2 + zi*4)
	var f := [0, 1, 3, 0, 3, 2, 4, 6, 7, 4, 7, 5, 0, 2, 6, 0, 6, 4, 1, 5, 7, 1, 7, 3, 2, 3, 7, 2, 7, 6, 0, 4, 5, 0, 5, 1]
	for i in f:
		ind.append(b + i)

# ===================================================================== far skyline (HLOD)
func _build_hlod() -> void:
	var root := Node3D.new()
	root.name = "HLOD"
	add_child(root)
	var groups := {}
	for bi in gen.home_buildings:      # (the islands' own silhouettes come and go with them, see IsleWorld)
		var b: Dictionary = gen.buildings[bi]
		if b.has("gone"):
			continue
		var c := (b["rect"] as Rect2).get_center()
		var k := Vector2i(floori(c.x / SUPER), floori(c.y / SUPER))
		if not groups.has(k):
			var mb := MeshBuilder.new()
			mb.use_uv2 = true
			groups[k] = mb
		var mbk: MeshBuilder = groups[k]
		mbk.col = b["color"]
		mbk.uv2 = Vector2(float(b["seed"]), float(b["style"]))
		for p in building_parts(b):
			var r: Rect2 = (p[0] as Rect2).grow(-0.35)
			mbk.add_box(Vector3(r.position.x, float(p[1]), r.position.y), Vector3(r.end.x, float(p[2]) - 0.3, r.end.y), false, true, float(p[1]))
	for k in groups.keys():
		var origin := Vector3((k.x + 0.5) * SUPER, 0, (k.y + 0.5) * SUPER)
		var mi := _add_mesh(root, groups[k], Mats.get_mat("building"), origin, false, false)
		if mi:
			hlod_instances.append(mi)

# ===================================================================== water
func _build_water() -> void:
	var mat := Mats.shader_mat("water", {"height_tex": height_tex, "noise_tex": Mats.tex("noise"), "world_half": WorldGen.HALF})
	water = MeshInstance3D.new()
	water.name = "Water"
	# dense centre grid + coarse skirt so the ocean reaches the horizon
	var mb := MeshBuilder.new()
	var n := 96
	var step := 12.0
	var hs := PackedFloat32Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	hs.resize((n + 1) * (n + 1)); hs.fill(0.0)
	ns.resize(hs.size()); ns.fill(Vector3.UP)
	cs.resize(hs.size()); cs.fill(Color.WHITE)
	mb.add_grid(-n * step * 0.5, -n * step * 0.5, step, n, n, hs, ns, cs)
	var inner := n * step * 0.5
	var outer := 26000.0
	var y := 0.0
	for q in [[-outer, -outer, outer, -inner], [-outer, inner, outer, outer], [-outer, -inner, -inner, inner], [inner, -inner, outer, inner]]:
		mb.add_quad(Vector3(q[0], y, q[1]), Vector3(q[2], y, q[1]), Vector3(q[2], y, q[3]), Vector3(q[0], y, q[3]), Vector3.UP)
	water.mesh = mb.commit(null, mat)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.custom_aabb = AABB(Vector3(-outer, -5, -outer), Vector3(outer * 2, 10, outer * 2))
	add_child(water)

var _sea_low: Shader
var _sea_high: Shader

## the same sea, for a camera high up in the air (see the shader)
func _sea_from(high: bool) -> void:
	var m := water.mesh.surface_get_material(0) as ShaderMaterial
	if _sea_low == null:
		_sea_low = m.shader
		_sea_high = Shader.new()
		_sea_high.code = _sea_low.code.replace("render_mode diffuse_lambert", "#define HIGH\nrender_mode diffuse_lambert")
	var want := _sea_high if high else _sea_low
	if m.shader != want:
		m.shader = want

func update_water(cam_pos: Vector3) -> void:
	if water:
		if cam_pos.y > 170.0 or cam_pos.y < 130.0:
			_sea_from(cam_pos.y > 170.0 and not Isles.is_room(cam_pos))
		water.global_position = Vector3(snappedf(cam_pos.x, 12.0), 0.0, snappedf(cam_pos.z, 12.0))
