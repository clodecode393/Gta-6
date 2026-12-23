class_name IsleWorld
extends Node3D
## Puts an island up when somebody comes near it (over the sea, in the air, or because he wakes up there) and takes it
## away when he is far off: the ground with its collision, the far houses, trees, sights, harbour and airport. The
## heavy counting is done by the worker threads, the meshes come one by one, so a flight does not stutter.

const NEAR := 6200.0          # metres from the island's edge
const FAR := 8600.0
const PIECE := 400.0

var world: GameWorld
var gen: WorldGen
var isles: Isles
var up := {}                  # id -> {root, body, cols, lod0, lod1, hlod, far, landmarks, kits, points}
var _job := {}                # the island that is being put up now
var _t := 0.0
var _water := "main"
var _mats := {}
var _smoke: Array = []

func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen
	isles = w.gen.isles

func _exit_tree() -> void:
	if not _job.is_empty() and int(_job.get("task", -1)) >= 0:
		WorkerThreadPool.wait_for_group_task_completion(int(_job["task"]))
	for id in up.keys():
		_drop(id)

# ------------------------------------------------------------------ what others ask
func ready(id: String) -> bool:
	return id == "" or id == "sea" or up.has(id)

## the ground under a place, at once (a loaded game, a jump there): everything waits for it
func ensure(p: Vector3) -> void:
	var s := Isles.at(p.x, p.z)
	if s.is_empty() or up.has(String(s["id"])):
		return
	if not _job.is_empty() and String(_job["id"]) != String(s["id"]):
		_abort()
	if _job.is_empty():
		_begin(s)
	while not _job.is_empty():
		_step(1 << 30)

func _abort() -> void:
	if int(_job["task"]) >= 0:
		WorkerThreadPool.wait_for_group_task_completion(int(_job["task"]))
	_free_parts(_job["got"])
	_job = {}

func _process(_delta: float) -> void:
	if world == null:
		return
	if not _job.is_empty():
		_step(2500 if Settings.is_lowend() else 4000)
	_t -= _delta
	if _t > 0.0:
		return
	_t = 0.5
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3.ZERO
	if world.interactions != null and world.interactions.inside != null or Isles.is_room(eye):
		return
	_sea(eye)
	_people()
	var here := Isles.land(world.map_pos())
	if here != "sea":
		world.sky.set_frost(here == Ski.ID)
		world.sky.set_tropic(here != "" and here != Ski.ID)
	var best := {}
	var bd := NEAR
	for s: Dictionary in Isles.LIST:
		var id := String(s["id"])
		var c: Vector2 = s["c"]
		var hf: float = s["half"]
		var d := Vector2(maxf(absf(eye.x - c.x) - hf, 0.0), maxf(absf(eye.z - c.y) - hf, 0.0)).length()
		if up.has(id):
			if d > float(s.get("far", FAR)) and not world.is_there(id):
				_drop(id)
		elif d < minf(bd, float(s.get("near", NEAR))):
			bd = d
			best = s
	if not best.is_empty() and _job.is_empty() and world.ready_done:
		_begin(best)

## the water looks up how deep it is in the height map of the land that is nearest
func _sea(eye: Vector3) -> void:
	var want := "main"
	if absf(eye.x) > WorldGen.HALF or absf(eye.z) > WorldGen.HALF:
		var bd := 4500.0
		for id: String in up:
			var s := Isles.by_id(id)
			var c: Vector2 = s["c"]
			var hf: float = s["half"]
			var d := Vector2(maxf(absf(eye.x - c.x) - hf, 0.0), maxf(absf(eye.z - c.y) - hf, 0.0)).length()
			var dm := maxf(absf(eye.x), absf(eye.z)) - WorldGen.HALF
			if d < bd and d < dm:
				bd = d
				want = id
	if want == _water:
		return
	_water = want
	var m := world.builder.water.mesh.surface_get_material(0) as ShaderMaterial
	if want == "main":
		m.set_shader_parameter("height_tex", world.builder.height_tex)
		m.set_shader_parameter("world_half", WorldGen.HALF)
		m.set_shader_parameter("world_mid", Vector2.ZERO)
	else:
		var s2 := Isles.by_id(want)
		m.set_shader_parameter("height_tex", up[want]["tex"])
		m.set_shader_parameter("world_half", float(s2["half"]))
		m.set_shader_parameter("world_mid", s2["c"])

## people of the sights and beaches while one is near them, lamps at night, smoke and steam
func _people() -> void:
	var p := world.player.global_position
	for id in up:
		for kit: BuildKit in up[id]["kits"]:
			var c := kit.xf.origin
			var d := Vector2(c.x - p.x, c.z - p.z).length()
			var st: Dictionary = _crowd.get(kit, {"ped": [], "lamps": false})
			if d > 320.0:
				if not (st["ped"] as Array).is_empty() or bool(st["lamps"]):
					_leave(kit)
				continue
			var burn := (world.sky.lights_on > 0.3 or kit.has_meta("always")) and d < 260.0
			if burn != bool(st["lamps"]):
				st["lamps"] = burn
				for l: OmniLight3D in kit.lamps:
					l.visible = burn
			var here := d < 110.0 and world.interactions.inside == null
			(st["ped"] as Array).assign((st["ped"] as Array).filter(func(q: Variant) -> bool: return is_instance_valid(q) and (q as Ped).mission_tag == "staff"))
			if here and not bool(st.get("on", false)):
				for q: Dictionary in kit.people.slice(0, 7 if int(Settings.ped_count()) > 25 else 4):
					if _abroad(q):
						(st["ped"] as Array).append(world.empire.put_person(kit.xf, q))
				st["on"] = true
			elif not here and d > 135.0 and bool(st.get("on", false)):
				for q2 in st["ped"]:
					world.peds.recycle(q2)
				(st["ped"] as Array).clear()
				st["on"] = false
			_crowd[kit] = st

var _crowd := {}              # BuildKit -> {ped, lamps, on}

## nobody lies on the beach at night or in the rain
func _abroad(q: Dictionary) -> bool:
	return String(q["role"]) != "beach" or (Game.time_hours > 8.0 and Game.time_hours < 20.5 and float(world.sky.cur.get("rain", 0.0)) < 0.1)

func _leave(kit: BuildKit) -> void:
	var st: Dictionary = _crowd.get(kit, {})
	_crowd.erase(kit)
	if st.is_empty() or world.peds == null:
		return
	for q in st["ped"]:
		if is_instance_valid(q):
			world.peds.recycle(q)
	for l in kit.lamps:
		if is_instance_valid(l):
			(l as OmniLight3D).visible = false

# ------------------------------------------------------------------ putting an island up
func _begin(s: Dictionary) -> void:
	var id := String(s["id"])
	var side := int(float(s["half"]) * 2.0 / PIECE)
	var per := int(PIECE / Isles.STEP)
	var a: PackedFloat32Array = isles.h[id]
	var m: int = isles.n[id]
	var jobs: Array = [["body"], ["shell"]]
	for cz in side:
		for cx in side:
			var top := -100.0
			for j in range(cz * per, cz * per + per + 1, 5):
				for i in range(cx * per, cx * per + per + 1, 5):
					top = maxf(top, a[mini(j, m - 1) * m + mini(i, m - 1)])
			if top >= -3.0:
				jobs.append(["ground", Vector2i(cx, cz)])
	# the far houses, one mesh for a square kilometre
	var groups := {}
	for b: Dictionary in gen.buildings_of(id):
		var c := (b["rect"] as Rect2).get_center()
		var k := Vector2i(floori(c.x / WorldBuilder.SUPER), floori(c.y / WorldBuilder.SUPER))
		if not groups.has(k):
			groups[k] = []
		(groups[k] as Array).append(b)
	for k in groups:
		jobs.append(["houses", k, groups[k]])
	# and the far trees of every chunk
	var c0 := gen.chunk_of(float((s["c"] as Vector2).x) - float(s["half"]), float((s["c"] as Vector2).y) - float(s["half"]))
	var c1 := gen.chunk_of(float((s["c"] as Vector2).x) + float(s["half"]), float((s["c"] as Vector2).y) + float(s["half"]))
	for kz in range(c0.y, c1.y + 1):
		for kx in range(c0.x, c1.x + 1):
			jobs.append(["trees", Vector2i(kx, kz)])
	var out: Array = []
	out.resize(jobs.size())
	var root := Node3D.new()
	root.name = "Isle_" + id
	add_child(root)
	_job = {"id": id, "s": s, "jobs": jobs, "out": out, "at": 0, "extra": 0, "t0": Time.get_ticks_msec(), "work": 0,
		"got": {"root": root, "lod0": [], "lod1": [], "hlod": [], "far": [], "cols": [], "points": [], "tex": null, "marks": null, "kits": [], "body": null, "boats": []}}
	_job["task"] = WorkerThreadPool.add_group_task(_count.bind(jobs, out, s), jobs.size(), 3 if Settings.is_lowend() else -1, false, "isle")

## runs on the worker threads: pure numbers, no nodes
func _count(ix: int, jobs: Array, out: Array, s: Dictionary) -> void:
	var j: Array = jobs[ix]
	var id := String(s["id"])
	match String(j[0]):
		"body":
			var a: PackedFloat32Array = isles.h[id]
			var d := PackedFloat32Array()
			d.resize(a.size())
			var inv := 1.0 / Isles.STEP
			for k in a.size():
				d[k] = a[k] * inv
			out[ix] = d
		"shell": out[ix] = WorldBuilder.shell_tiles(isles.h[id], isles.n[id], isles.o[id])
		"ground": out[ix] = _ground(j[1], s)
		"houses":
			var mb := MeshBuilder.new()
			mb.use_uv2 = true
			for b: Dictionary in j[2]:
				mb.col = b["color"]
				mb.uv2 = Vector2(float(b["seed"]), float(b["style"]))
				for p in WorldBuilder.parts_of(b, gen.cells):
					var r: Rect2 = (p[0] as Rect2).grow(-0.35)
					mb.add_box(Vector3(r.position.x, float(p[1]), r.position.y), Vector3(r.end.x, float(p[2]) - 0.3, r.end.y), false, true, float(p[1]))
			out[ix] = mb
		"trees": out[ix] = world.streamer._forest(j[1])

func _ground(key: Vector2i, s: Dictionary) -> Array:
	var id := String(s["id"])
	var a: PackedFloat32Array = isles.h[id]
	var m: int = isles.n[id]
	var p: Vector2 = isles.o[id]
	var per := int(PIECE / Isles.STEP)
	var i0 := key.x * per
	var j0 := key.y * per
	var res: Array = []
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
				var gi := mini(i0 + i * step, m - 1)
				var gj := mini(j0 + j * step, m - 1)
				var x := p.x + gi * Isles.STEP
				var z := p.y + gj * Isles.STEP
				var y := a[gj * m + gi]
				var k := j * (cnt + 1) + i
				ns[k] = Vector3(a[gj * m + maxi(gi - 1, 0)] - a[gj * m + mini(gi + 1, m - 1)], 2.0 * Isles.STEP, a[maxi(gj - 1, 0) * m + gi] - a[mini(gj + 1, m - 1) * m + gi]).normalized()
				cs[k] = _paint(s, x, z, y)
				hs[k] = y - (0.35 if world.builder._terrain_lowered(x, z) else 0.0)
		var mb := MeshBuilder.new()
		mb.add_grid(0.0, 0.0, Isles.STEP * step, cnt, cnt, hs, ns, cs)
		_skirt(mb, cnt, Isles.STEP * step, hs, ns, cs)
		res.append(mb)
	res.append(Vector3(p.x + i0 * Isles.STEP, 0, p.y + j0 * Isles.STEP))
	return res

## a strip hanging down along the edge of a hilly piece: near and far pieces do not fit each other exactly there, and the
## sky shone through between them
static func _skirt(mb: MeshBuilder, cnt: int, st: float, hs: PackedFloat32Array, ns: PackedVector3Array, cs: PackedColorArray) -> void:
	var row := cnt + 1
	for side in 4:
		for i in cnt:
			var a := i if side == 0 else (cnt * row + i if side == 1 else (i * row if side == 2 else i * row + cnt))
			var b := a + (1 if side < 2 else row)
			if maxf(hs[a], hs[b]) < 9.0:
				continue
			var pa := Vector3((a % row) * st, hs[a], (a / row) * st)
			var pb := Vector3((b % row) * st, hs[b], (b / row) * st)
			var down := Vector3(0, -16.0, 0)
			mb.col = cs[a]
			var n := (ns[a] + ns[b]).normalized()
			mb.add_tri(pa, pb, pb + down, n)
			mb.add_tri(pa, pb + down, pa + down, n)
			mb.add_tri(pb, pa, pb + down, n)
			mb.add_tri(pb + down, pa, pa + down, n)

## what the ground is: r grass, g sand, b rock, a bare earth
func _paint(s: Dictionary, x: float, z: float, y: float) -> Color:
	var d := Isles.dist(s, x, z)
	var c := Color(1, 0, 0, 0.05)
	if y < -0.5:
		return Color(0, 1, 0.1, 0)
	if s.has("air") and Isles.air_rect(s).grow(20.0).has_point(Vector2(x, z)):
		return Color(0.8, 0, 0, 0.3)
	match String(s["kind"]):
		"private":
			var rd := PrivateIsles.road_dist(String(s["id"]), x, z)
			return _sandy(Color(1, 0, 0, 0.1), 3.4 - y, 95.0 - d) if rd > 9.0 else Color(0.35, 0.5, 0, 0.5)
		"tropic": return _sandy(Color(1, 0, 0, 0.1), 3.4 - y, 95.0 - d)
		"resort": return _sandy(c, 3.6 - y, 130.0 - d)
		"city", "own": return _sandy(c, 3.0 - y, 70.0 - d)
		"wild":
			var rk := smoothstep(110.0, 210.0, y)
			c = _sandy(Color(1.0 - rk, 0, rk, 0.25), 3.0 - y, 40.0 - d)
			var t := path_dist(x, z)
			if t < 5.0:
				c = Color(0.25, 0.1, 0, 0.9)
		"volcano":
			# green foot, grey ash and black rock above, black sand on the beaches (the material is tinted)
			var up_ := smoothstep(60.0, 170.0, y)
			c = _sandy(Color(1.0 - up_, 0, up_, 0.35 + 0.3 * up_), 3.2 - y, 45.0 - d)
	return c

## sand by the height over the sea or by the way to the water, with a soft edge (the far ground has a sample every 40 m)
static func _sandy(c: Color, low: float, near: float) -> Color:
	var k := clampf(0.5 + maxf(low * 0.6, near / 70.0), 0.0, 1.0)
	return Color(c.r * (1.0 - k), k, c.b * (1.0 - k), c.a * (1.0 - k))

## metres to the nearest forgotten path of the uninhabited island
static func path_dist(x: float, z: float) -> float:
	var best := 1e9
	var q := Vector2(x, z)
	if x > -9000.0 or z > -8400.0:
		return best
	const PATHS := [[Vector2(-11720, -9800), Vector2(-11400, -9500), Vector2(-10900, -9330)], [Vector2(-11720, -9800), Vector2(-11350, -10050), Vector2(-10950, -10350)],
		[Vector2(-10950, -10350), Vector2(-10500, -10500), Vector2(-10180, -10700)], [Vector2(-10500, -9300), Vector2(-10350, -8900)], [Vector2(-11400, -9500), Vector2(-11280, -8960)]]
	for p: Array in PATHS:
		for k in p.size() - 1:
			best = minf(best, Geometry2D.get_closest_point_to_segment(q, p[k], p[k + 1]).distance_to(q))
	return best

func _mat(s: Dictionary) -> Material:
	var kind := String(s["kind"])
	if not _mats.has(kind):
		var m := (Mats.get_mat("terrain") as ShaderMaterial).duplicate() as ShaderMaterial
		m.set_shader_parameter("hole_count", 0)
		match kind:
			"volcano":
				m.set_shader_parameter("tint_sand", Vector3(0.2, 0.19, 0.2))
				m.set_shader_parameter("tint_rock", Vector3(0.42, 0.36, 0.35))
				m.set_shader_parameter("tint_grass", Vector3(0.8, 0.88, 0.7))
			"tropic": m.set_shader_parameter("tint_grass", Vector3(0.72, 1.1, 0.62))
			"resort", "private": m.set_shader_parameter("tint_sand", Vector3(1.18, 1.14, 1.08))
			"wild": m.set_shader_parameter("tint_grass", Vector3(0.78, 0.86, 0.72))
			"snow": m.set_shader_parameter("own_snow", 1.0)
		_mats[kind] = m
	return _mats[kind]

func _step(budget: int) -> void:
	var task := int(_job["task"])
	if task >= 0:
		if budget < 1 << 29 and not WorkerThreadPool.is_group_task_completed(task):
			return
		WorkerThreadPool.wait_for_group_task_completion(task)
		_job["task"] = -1
	var t0 := Time.get_ticks_usec()
	var jobs: Array = _job["jobs"]
	while int(_job["at"]) < jobs.size() and Time.get_ticks_usec() - t0 < budget:
		var ix := int(_job["at"])
		_put(jobs[ix], _job["out"][ix])
		_job["out"][ix] = null
		_job["at"] = ix + 1
	if int(_job["at"]) >= jobs.size() and Time.get_ticks_usec() - t0 < budget:
		if not _finish(int(_job["extra"]), t0, budget):
			_job["work"] = int(_job["work"]) + Time.get_ticks_usec() - t0
			return
		var id := String(_job["id"])
		up[id] = _job["got"]
		print("[world] %s is there after %d ms, %d ms of them on the main thread" % [_job["s"]["name"], Time.get_ticks_msec() - int(_job["t0"]), (int(_job["work"]) + Time.get_ticks_usec() - t0) / 1000])
		_job = {}
		world.builder.apply_settings()
		world.streamer._on_settings()
		return
	_job["work"] = int(_job["work"]) + Time.get_ticks_usec() - t0

func _put(j: Array, res: Variant) -> void:
	var s: Dictionary = _job["s"]
	var id := String(s["id"])
	var got: Dictionary = _job["got"]
	var root: Node3D = got["root"]
	match String(j[0]):
		"body":
			var body := StaticBody3D.new()
			body.collision_layer = 1
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			var hm := HeightMapShape3D.new()
			hm.map_width = isles.n[id]
			hm.map_depth = isles.n[id]
			hm.map_data = res
			cs.shape = hm
			cs.scale = Vector3.ONE * Isles.STEP
			body.add_child(cs)
			body.position = Vector3((s["c"] as Vector2).x, 0, (s["c"] as Vector2).y)
			root.add_child(body)
			var img := Image.create_from_data(isles.n[id], isles.n[id], false, Image.FORMAT_RF, (isles.h[id] as PackedFloat32Array).to_byte_array())
			got["tex"] = ImageTexture.create_from_image(img)
		"shell":
			var col := world.builder.new_collider(self)
			for q: Array in res:
				col.add_aabb(q[0], q[1])
			(got["cols"] as Array).append(col)
		"ground":
			for lod in 2:
				var mi := MeshInstance3D.new()
				mi.mesh = (res[lod] as MeshBuilder).commit(null, _mat(s))
				mi.position = res[2]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if lod == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				root.add_child(mi)
				(got["lod%d" % lod] as Array).append(mi)
				if lod == 1:
					mi.visibility_range_end = 9000.0
				(world.builder.terrain_lod0 if lod == 0 else world.builder.terrain_lod1).append(mi)
		"houses":
			var k: Vector2i = j[1]
			var mi2 := world.builder._add_mesh(root, res, Mats.get_mat("building"), Vector3((k.x + 0.5) * WorldBuilder.SUPER, 0, (k.y + 0.5) * WorldBuilder.SUPER), false, false)
			if mi2:
				(got["hlod"] as Array).append(mi2)
				world.builder.hlod_instances.append(mi2)
		"trees":
			if (res as Array).is_empty():
				return
			var mmi: MultiMeshInstance3D = world.streamer.far_node(j[1], res)
			mmi.visibility_range_end = world.streamer.far_range()
			root.add_child(mmi)
			world.streamer.far_nodes[j[1]] = mmi
			(got["far"] as Array).append(j[1])

## what is built by hand: one thing a step
func _finish(k: int, _t0: int, _budget: int) -> bool:
	var s: Dictionary = _job["s"]
	var id := String(s["id"])
	var got: Dictionary = _job["got"]
	match k:
		0:
			if not (gen.isle_specials.get(id, []) as Array).is_empty():
				var lm := Landmarks.new()
				(got["root"] as Node3D).add_child(lm)
				lm.build(world.builder, gen, gen.isle_specials[id])
				got["marks"] = lm
				(got["cols"] as Array).append(lm.col)
				if world.fuel != null:
					world.fuel.add_pumps(lm.pump_points)
				world.builder.landmarks.pump_points.append_array(lm.pump_points)
		_:
			var list := IsleBuild.parts(id)
			if k - 1 >= list.size():
				for q in got["points"]:
					world.life.add_point(q["id"], q["pos"], float(q["r"]), q["text"], q["act"], q["on"])
				for v in got["boats"]:
					world.spawner.isle_vehicle(id, v)
				return true
			var col := world.builder.new_collider(self)
			var kit := IsleBuild.build(id, String(list[k - 1]), gen, world, col)
			(got["cols"] as Array).append(col)
			var kn := kit.finish()
			(got["root"] as Node3D).add_child(kn)
			for l: OmniLight3D in kit.lamps:
				l.visible = false
			for e: Dictionary in kit.moving:
				for w: String in ["smoke", "steam", "spray"]:
					if e.has(w):
						kn.add_child(IsleBuild.puffs(w, e[w]))
			(got["kits"] as Array).append(kit)
			for q2 in kit.points:
				q2["id"] = "isle_%s_%d_%s" % [id, k, q2["id"]]
				(got["points"] as Array).append(q2)
			(got["boats"] as Array).append_array(kit.moving.filter(func(e: Dictionary) -> bool: return e.has("model")))
	_job["extra"] = k + 1
	return false

func _drop(id: String) -> void:
	var g: Dictionary = up[id]
	up.erase(id)
	if _water == id:
		_water = ""
	if world.life != null:
		for q in g["points"]:
			world.life.remove_point(q["id"])
	if world.spawner != null:
		world.spawner.isle_clear(id)
	if g["marks"] != null and world.builder != null:
		for pp in (g["marks"] as Landmarks).pump_points:
			world.builder.landmarks.pump_points.erase(pp)
	_free_parts(g)

func _free_parts(g: Dictionary) -> void:
	for kit: BuildKit in g["kits"]:
		_leave(kit)
	for c: StaticCollider in g["cols"]:
		c.free_all()
		if world.builder != null:
			world.builder.colliders.erase(c)
	if world.builder != null:
		for m in g["lod0"]:
			world.builder.terrain_lod0.erase(m)
		for m in g["lod1"]:
			world.builder.terrain_lod1.erase(m)
		for m in g["hlod"]:
			world.builder.hlod_instances.erase(m)
	if world.streamer != null:
		for k in g["far"]:
			world.streamer.far_nodes.erase(k)
	(g["root"] as Node).queue_free()
