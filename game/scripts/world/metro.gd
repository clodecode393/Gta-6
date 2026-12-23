class_name Metro
extends Node3D
## Underground metro (WorldGen.METRO_LINES): an entrance pavilion on the sidewalk at every station. Inside
## (an interior, like the shops): a station hall where trains come and go and passengers get on and off;
## buy a token, pick any station, ride in a car full of passengers through the dark tunnel and come out
## of that station's pavilion. Passers-by walk into the entrances and come out of them.

const FARE := 5
const SPEED := 30.0          # average including stops (m/s, as the crow flies)

var world: GameWorld
var gen: WorldGen
var col: StaticCollider
var ride := {}               # {from, to, t, dur, lights}
var _flow_t := 0.0
var _mat: ShaderMaterial

func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen
	col = w.builder.new_collider(self, Layers.WORLD)
	_mat = Mats.shader_mat("train")
	_build_pavilions()

## is p close to a metro pavilion (street props keep away from them)
func near_pavilion(p: Vector3, r: float) -> bool:
	for e in gen.metro:
		if (e["center"] as Vector3).distance_to(p) < r:
			return true
	return false

# ------------------------------------------------------------------ entrances on the street
## Every entrance is a stairwell going down under the sidewalk: an opening with steps into the dark,
## tiled walls with the line's colour, railings on three sides, a light canopy and the big «М» on a post.
## The sidewalk and the ground are cut open above it in their shaders (see _update_holes); walking down
## the steps takes the player into the station. One model per entrance, so each is drawn when near.
const HOLE_ALONG := 3.0      # half length of the opening (along the street)
const HOLE_ACROSS := 1.2     # half width
const DEPTH := 4.1

func _build_pavilions() -> void:
	for e in gen.metro:
		var c: Vector3 = e["center"]
		var d: Vector2 = e["dir"]
		var basis := Basis(Vector3.UP, atan2(d.x, d.y))   # local +z along the street, towards the open end
		var xf := Transform3D(basis, c)
		var lc: Color = e["color"]
		var mb := MeshBuilder.new()
		var steps := 24
		var run := HOLE_ALONG * 2.0 / steps
		var rise := DEPTH / steps
		for i in steps:
			var z1 := HOLE_ALONG - i * run
			var top := -(i + 1) * rise
			var shade := lerpf(1.0, 0.35, float(i) / steps)
			mb.col = (Color(0.36, 0.36, 0.38) if i % 2 == 0 else Color(0.42, 0.42, 0.44)) * shade
			mb.col.a = 1.0
			mb.add_box_t(xf * Transform3D(Basis(), Vector3(0, (top - DEPTH - 0.3) * 0.5, z1 - run * 0.5)), Vector3(HOLE_ACROSS * 2.0, top + DEPTH + 0.3, run))
		# the walls, darker further down, a stripe in the line's colour, the dark way on at the bottom
		var bands := [[-1.3, -0.02, 0.85], [-2.7, -1.3, 0.6], [-DEPTH - 0.4, -2.7, 0.36]]   # tops just under the sidewalk
		for bnd in bands:
			var y0: float = bnd[0]
			var y1: float = bnd[1]
			mb.col = Color(0.86, 0.86, 0.82) * float(bnd[2])
			mb.col.a = 1.0
			for sx: float in [-1.0, 1.0]:
				mb.add_box_t(xf * Transform3D(Basis(), Vector3(sx * (HOLE_ACROSS + 0.12), (y0 + y1) * 0.5, -0.1)), Vector3(0.24, y1 - y0, HOLE_ALONG * 2.0 + 0.2))
			mb.add_box_t(xf * Transform3D(Basis(), Vector3(0, (y0 + y1) * 0.5, -HOLE_ALONG - 0.12)), Vector3(HOLE_ACROSS * 2.0 + 0.48, y1 - y0, 0.24))
		mb.col = lc
		for sx2: float in [-1.0, 1.0]:
			mb.add_box_t(xf * Transform3D(Basis(), Vector3(sx2 * (HOLE_ACROSS - 0.005), -0.8, 0.0)), Vector3(0.02, 0.25, HOLE_ALONG * 2.0))
		mb.add_box_t(xf * Transform3D(Basis(), Vector3(0, -0.8, -HOLE_ALONG + 0.005)), Vector3(HOLE_ACROSS * 2.0, 0.25, 0.02))
		mb.col = Color(0.02, 0.02, 0.025)
		mb.add_box_t(xf * Transform3D(Basis(), Vector3(0, -DEPTH + 1.1, -HOLE_ALONG + 0.01)), Vector3(1.6, 2.2, 0.02))
		# railings on both sides and at the back (the open end is where people go down)
		mb.col = Color(0.55, 0.57, 0.6)
		for sx3: float in [-1.0, 1.0]:
			var x := sx3 * (HOLE_ACROSS + 0.15)
			mb.add_box_t(xf * Transform3D(Basis(), Vector3(x, 1.0, -0.1)), Vector3(0.07, 0.07, HOLE_ALONG * 2.0 + 0.2))
			mb.add_box_t(xf * Transform3D(Basis(), Vector3(x, 0.5, -0.1)), Vector3(0.04, 0.04, HOLE_ALONG * 2.0 + 0.2))
			var pz := -HOLE_ALONG - 0.15
			while pz <= HOLE_ALONG + 0.01:
				mb.add_box_t(xf * Transform3D(Basis(), Vector3(x, 0.5, pz)), Vector3(0.06, 1.0, 0.06))
				pz += 1.5
			col.add_box(xf * Transform3D(Basis(), Vector3(x, 0.6, -0.1)), Vector3(0.2, 1.2, HOLE_ALONG * 2.0 + 0.3))
		mb.add_box_t(xf * Transform3D(Basis(), Vector3(0, 1.0, -HOLE_ALONG - 0.15)), Vector3(HOLE_ACROSS * 2.0 + 0.3, 0.07, 0.07))
		mb.add_box_t(xf * Transform3D(Basis(), Vector3(0, 0.5, -HOLE_ALONG - 0.15)), Vector3(HOLE_ACROSS * 2.0 + 0.3, 0.04, 0.04))
		col.add_box(xf * Transform3D(Basis(), Vector3(0, 0.6, -HOLE_ALONG - 0.15)), Vector3(HOLE_ACROSS * 2.0 + 0.5, 1.2, 0.2))
		# the canopy: four posts and a roof in the line's colour
		mb.col = Color(0.3, 0.3, 0.32)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var pp := Vector3(corner.x * (HOLE_ACROSS + 0.15), 1.5, corner.y * (HOLE_ALONG - 0.1) - 0.1)
			mb.add_box_t(xf * Transform3D(Basis(), pp), Vector3(0.1, 3.0, 0.1))
		mb.col = lc
		mb.add_box_t(xf * Transform3D(Basis(), Vector3(0, 3.05, -0.1)), Vector3(HOLE_ACROSS * 2.0 + 0.8, 0.14, HOLE_ALONG * 2.0 + 0.9))
		mb.col = Color(0.95, 0.95, 0.9)
		mb.add_box_t(xf * Transform3D(Basis(), Vector3(0, 2.97, -0.1)), Vector3(0.5, 0.03, HOLE_ALONG * 2.0 - 0.5))
		# the big M on a post at the open end, in the line colour, and the station's name
		var post: Vector3 = xf * Vector3(1.7, 0, 3.2)
		mb.col = Color(0.3, 0.3, 0.32)
		mb.add_box(post + Vector3(-0.07, 0, -0.07), post + Vector3(0.07, 3.6, 0.07))
		var mi := MeshInstance3D.new()
		mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
		mi.visibility_range_end = 600.0
		add_child(mi)
		var m := Label3D.new()
		m.text = "М"
		m.font_size = 220
		m.pixel_size = 0.006
		m.outline_size = 24
		m.outline_modulate = Color.WHITE
		m.modulate = lc
		m.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		m.position = post + Vector3(0, 4.1, 0)
		m.visibility_range_end = 260.0
		add_child(m)
		var nl := Label3D.new()
		nl.text = String(e["name"])
		nl.font_size = 64
		nl.pixel_size = 0.008
		nl.outline_size = 10
		nl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		nl.position = post + Vector3(0, 3.35, 0)
		nl.visibility_range_end = 120.0
		add_child(nl)

## the stairwells near the camera: their openings are cut in the sidewalk and ground shaders
var _holes_t := 0.0
var _near_k := -1
var _entering := false
func _update_holes(delta: float) -> void:
	_holes_t -= delta
	if _holes_t > 0.0:
		return
	_holes_t = 0.3
	var cam := get_viewport().get_camera_3d()
	var cp := cam.global_position if cam else world.player.global_position
	var near := []
	for k in gen.metro.size():
		var dd := (gen.metro[k]["center"] as Vector3).distance_to(cp)
		if dd < 350.0:
			near.append([dd, k])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var arr := PackedVector4Array()
	arr.resize(4)
	var n := mini(near.size(), 4)
	for i in n:
		var e: Dictionary = gen.metro[int(near[i][1])]
		var c: Vector3 = e["center"]
		var d: Vector2 = e["dir"]
		arr[i] = Vector4(c.x, c.z, d.x, d.y)
	for mname in ["ground", "terrain"]:
		var mat := Mats.get_mat(mname) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("holes", arr)
			mat.set_shader_parameter("hole_count", n)
	_near_k = int(near[0][1]) if not near.is_empty() and float(near[0][0]) < 12.0 else -1

## walking down the steps of an entrance takes the player into the station
func _check_walk_in() -> void:
	if _entering or _near_k < 0:
		return
	var pl := world.player
	if pl == null or pl.vehicle != null or pl.dead or not pl.input_enabled or pl.cutscene or world.interactions.inside != null:
		return
	var e: Dictionary = gen.metro[_near_k]
	var c: Vector3 = e["center"]
	var d: Vector2 = e["dir"]
	var rel := Vector2(pl.global_position.x - c.x, pl.global_position.z - c.z)
	var along := rel.dot(d)
	var across := rel.dot(Vector2(-d.y, d.x))
	if absf(across) < HOLE_ACROSS - 0.1 and along < HOLE_ALONG - 0.4 and along > -HOLE_ALONG and absf(pl.global_position.y - c.y) < 1.5:
		var poi: Dictionary = gen.poi_by_id.get("metro_%d" % _near_k, {})
		if poi.is_empty():
			return
		_entering = true
		await world.interactions.enter_interior(poi)
		_entering = false

func _part(mb: MeshBuilder, xf: Transform3D, p: Vector3, size: Vector3, solid: bool) -> void:
	var t := xf * Transform3D(Basis(), p)
	mb.add_box_t(t, size)
	if solid:
		col.add_box(t, size)

# ------------------------------------------------------------------ passers-by use the metro
func _process(delta: float) -> void:
	if not ride.is_empty():
		_ride_update(delta)
		return
	if world.player:
		_update_holes(delta)
		_check_walk_in()
	_flow_t -= delta
	if _flow_t > 0.0 or world.player == null or world.interactions.inside != null:
		return
	_flow_t = 2.5
	var pp := world.player.global_position
	for e in gen.metro:
		var c: Vector3 = e["center"]
		if c.distance_to(pp) > 110.0:
			continue
		var door: Vector3 = e["pos"]
		# someone walks in and goes down
		if randf() < 0.35:
			var best: Ped = null
			for pd in world.peds.peds:
				if pd.mission_tag == "" and not pd.cop and pd.state in [Ped.S.WALK, Ped.S.IDLE] and pd.global_position.distance_to(door) < 35.0:
					best = pd
					break
			if best:
				best.target = door
				best.state = Ped.S.VANISH
				best.play("walk", best.speed / 1.3)
				world.set_meta("metro_in", int(world.get_meta("metro_in", 0)) + 1)
		# someone comes up and walks off along the street
		if randf() < 0.35 and world.peds.peds.size() < world.peds.max_peds() + 8 and door.distance_to(pp) > 2.0:
			var d: Vector2 = e["dir"]
			var np := world.peds.spawn_npc(door, Humanoid.random_look(RandomNumberGenerator.new(), randf()), "")
			if np:
				if world.peds.adopt_sidewalk(np, door):
					np.t += np.dir * randf_range(12.0, 25.0)     # off along the sidewalk ring of this block
					np.target = np.walk_point(np.t)
				else:
					np.target = door + Vector3(d.x, 0, d.y) * randf_range(12.0, 25.0)
				_way_out(np, e)
				np.door = door
				np.state = Ped.S.GOTO
				np.set_meta("from_door", true)
				np.play("walk", np.speed / 1.3)
				world.set_meta("metro_out", int(world.get_meta("metro_out", 0)) + 1)

## from the open end of the stairwell to `target`: round it on the side of the block. Straight on, somebody
## going back past the entrance went down into the opening and stood at its rear railing for good.
func _way_out(p: Ped, e: Dictionary) -> void:
	var c: Vector3 = e["center"]
	var d2: Vector2 = e["dir"]
	var d := Vector3(d2.x, 0, d2.y)
	var n := Vector3(-d2.y, 0, d2.x) * float(e["side"])      # from the road towards the block
	var goal := p.target
	var along := (goal - c).dot(d)
	if along > HOLE_ALONG + 0.4:
		return
	var way := [c + d * (HOLE_ALONG + 1.5) + n * 2.3]
	if along < -HOLE_ALONG:
		way.append(c - d * (HOLE_ALONG + 1.5) + n * 2.3)
	p.target = way[0]
	p.route = []
	for i in range(1, way.size()):
		p.route.append([way[i], -1, 0])
	p.route.append([goal, -1, 0])

# ------------------------------------------------------------------ inside: the hall and the car
## the underground station (built far away like every interior): platform, track, trains coming and
## going, waiting passengers; and a metro car for the ride
static func build_interior(o: Vector3, root: Node3D, col2: StaticCollider, poi: Dictionary) -> Dictionary:
	var gen2 := GameWorld.instance.gen
	var k: int = poi.get("metro", 0)
	var e: Dictionary = gen2.metro[k] if k < gen2.metro.size() else {"name": "?", "color": Color.RED, "line": 0}
	var lc: Color = Rail.metro_color(int(e["line"]))
	var own := Rail.metro_own(int(e["line"]))
	var mb := MeshBuilder.new()
	var glow := MeshBuilder.new()
	var L := 64.0
	# hall: floor (platform), ceiling, walls; the track pit along +z
	mb.col = Color(0.62, 0.6, 0.57)
	mb.add_box(o + Vector3(-L * 0.5, -0.3, -9.0), o + Vector3(L * 0.5, 0.0, 1.0))
	col2.add_aabb(o + Vector3(-L * 0.5 - 1.0, -1.0, -10.0), o + Vector3(L * 0.5 + 1.0, 0.0, 1.0))
	mb.col = Color(0.25, 0.24, 0.23)
	mb.add_box(o + Vector3(-L * 0.5 - 60.0, -1.5, 1.0), o + Vector3(L * 0.5 + 60.0, -1.2, 7.0))
	col2.add_aabb(o + Vector3(-L * 0.5 - 60.0, -2.5, 1.0), o + Vector3(L * 0.5 + 60.0, -1.2, 7.0))
	mb.col = Color(0.5, 0.5, 0.52)
	for rz: float in [3.25, 4.75]:
		mb.add_box(o + Vector3(-L * 0.5 - 60.0, -1.2, rz - 0.05), o + Vector3(L * 0.5 + 60.0, -1.05, rz + 0.05))
	# platform edge
	mb.col = Color(0.95, 0.8, 0.15)
	mb.add_box(o + Vector3(-L * 0.5, 0.0, 0.5), o + Vector3(L * 0.5, 0.01, 1.0))
	# walls: tiles with a stripe in the line colour; the far wall beyond the track
	for wz: float in [-9.0, 7.0]:
		mb.col = Color(0.9, 0.9, 0.87)
		mb.add_box(o + Vector3(-L * 0.5, -1.5, wz - 0.2), o + Vector3(L * 0.5, 6.0, wz + 0.2))
		mb.col = lc
		mb.add_box(o + Vector3(-L * 0.5, 1.6, wz - 0.22), o + Vector3(L * 0.5, 2.0, wz + 0.22))
		col2.add_aabb(o + Vector3(-L * 0.5 - 1.0, -2.0, wz - 0.5), o + Vector3(L * 0.5 + 1.0, 6.0, wz + 0.5))
	mb.col = Color(0.82, 0.82, 0.8)
	mb.add_box(o + Vector3(-L * 0.5, 6.0, -9.0), o + Vector3(L * 0.5, 6.3, 7.0), true)   # the ceiling: its underside is what shows
	col2.add_aabb(o + Vector3(-L * 0.5, 6.0, -10.0), o + Vector3(L * 0.5, 7.0, 8.0))
	# ends: the platform ends in walls, the track runs on into dark tunnel mouths
	for ex: float in [-L * 0.5, L * 0.5]:
		var sx := signf(ex)
		mb.col = Color(0.85, 0.85, 0.82)
		mb.add_box(o + Vector3(ex - 0.2 * sx, -0.3, -9.0), o + Vector3(ex + 0.2 * sx, 6.0, 1.0))
		col2.add_aabb(o + Vector3(minf(ex, ex + sx), -1.0, -10.0), o + Vector3(maxf(ex, ex + sx), 6.0, 1.0))
		mb.col = Color(0.03, 0.03, 0.035)
		mb.add_box(o + Vector3(ex - 0.1 * sx, -1.2, 1.0), o + Vector3(ex + 0.1 * sx, 4.0, 7.0))
	# columns, benches, the turnstiles and the exit stairs
	var cx := -L * 0.5 + 8.0
	while cx < L * 0.5 - 4.0:
		mb.col = Color(0.85, 0.84, 0.8)
		mb.add_box(o + Vector3(cx - 0.4, 0.0, -4.4), o + Vector3(cx + 0.4, 6.0, -3.6))
		col2.add_aabb(o + Vector3(cx - 0.4, 0.0, -4.4), o + Vector3(cx + 0.4, 6.0, -3.6))
		mb.col = Color(0.45, 0.3, 0.2)
		mb.add_box(o + Vector3(cx + 2.0, 0.42, -8.6), o + Vector3(cx + 4.0, 0.5, -8.0))
		cx += 8.0
	for tx in 4:
		mb.col = Color(0.3, 0.3, 0.33)
		mb.add_box(o + Vector3(-21.0, 0.0, -8.7 + tx * 1.6), o + Vector3(-20.6, 1.0, -8.3 + tx * 1.6))
	mb.col = Color(0.55, 0.55, 0.56)
	for st in 10:
		mb.add_box(o + Vector3(-31.0 + st * 0.35, st * 0.3, -8.8), o + Vector3(-30.65 + st * 0.35, st * 0.3 + 0.3, -6.6))
	# lights
	glow.col = Color(1.0, 0.96, 0.88)
	var lx := -L * 0.5 + 4.0
	while lx < L * 0.5:
		glow.add_box(o + Vector3(lx - 1.5, 5.85, -6.5), o + Vector3(lx + 1.5, 5.95, -6.1), true)
		glow.add_box(o + Vector3(lx - 1.5, 5.85, -1.4), o + Vector3(lx + 1.5, 5.95, -1.0), true)
		lx += 7.0
	for lp in [Vector3(-20, 5, -4), Vector3(0, 5, -4), Vector3(20, 5, -4)]:
		Interiors._light(root, o + lp, Color(1.0, 0.95, 0.85), 2.2, 26.0)
	# signs
	var line_name: String = WorldGen.METRO_LINES[int(e["line"])][0]
	_label(root, o + Vector3(0, 3.6, 6.7), "%s\n%s" % [e["name"], line_name + (" • %s" % (Rail.co()["name"] if Rail.founded() else Lang.t("ваша линия")) if own else "")], 150, lc, PI)
	_label(root, o + Vector3(-27.0, 3.2, -8.7), "↑ Выход в город", 90, Color.WHITE, 0.0)
	_label(root, o + Vector3(-17.0, 3.2, -8.7), "Жетон — $%d. Любая станция" % (FARE if not own else int(Rail.metro()[str(int(e["line"]))]["fare"])), 70, Color(1.0, 0.95, 0.7), 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	root.add_child(mi)
	var mi2 := MeshInstance3D.new()
	mi2.mesh = glow.commit(null, Mats.shader_mat("train"))
	root.add_child(mi2)
	# a train that comes in, stands and leaves again
	var hall_train := HallTrain.new()
	hall_train.name = "HallTrain"
	hall_train.o = o
	hall_train.color = lc
	root.add_child(hall_train)
	# the car for the ride (out of sight next to the hall)
	var car_o := o + Vector3(0, 0, 60.0)
	var car := _build_car(root, col2, car_o, lc)
	var npcs := []
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in 9:
		npcs.append([o + Vector3(rng.randf_range(-24.0, 26.0), 0.0, rng.randf_range(-6.5, -1.0)), 0.0, ["idle", "phone", "idle"][rng.randi() % 3], "metro"])
	for s in car["seats"]:
		if rng.randf() < 0.6:
			npcs.append([s[0], s[1], "sit", "metro"])
	for i in 3:
		npcs.append([car_o + Vector3(rng.randf_range(-7.0, 7.0), 0.0, rng.randf_range(-0.3, 0.3)), PI * 0.5, "idle", "metro"])
	var points := [
		{"pos": o + Vector3(-17.0, 0.0, -5.5), "text": "Купить жетон ($%d) и выбрать станцию" % FARE if not own else "Служебный проход: выбрать станцию", "action": "metro"},
		{"pos": o + Vector3(-28.0, 0.0, -7.5), "text": "Выход в город", "action": "exit"},
	]
	return {"root": root, "spawn": o + Vector3(-26.5, 0.1, -6.0), "exit": o + Vector3(-28.0, 0.0, -7.5), "points": points, "npcs": npcs,
		"type": "metro", "car": car_o + Vector3(0, 0.1, 0.6), "lights": car["lights"], "hall_train": hall_train}

static func _label(root: Node3D, p: Vector3, text: String, size: int, c: Color, yaw: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.outline_size = 14
	l.modulate = c
	l.position = p
	l.rotation.y = yaw
	l.double_sided = false
	root.add_child(l)

## a metro car seen from inside: seats along both sides, poles, light strips, dark windows with the tunnel
## lights flashing past outside
static func _build_car(root: Node3D, col2: StaticCollider, o: Vector3, lc: Color) -> Dictionary:
	var mb := MeshBuilder.new()
	var L := 20.0
	var W := 3.0
	var H := 2.7
	mb.col = Color(0.35, 0.36, 0.38)
	mb.add_box(o + Vector3(-L * 0.5, -0.2, -W * 0.5), o + Vector3(L * 0.5, 0.0, W * 0.5))
	col2.add_aabb(o + Vector3(-L * 0.5, -1.0, -W * 0.5), o + Vector3(L * 0.5, 0.0, W * 0.5))
	mb.col = Color(0.88, 0.88, 0.86)
	mb.add_box(o + Vector3(-L * 0.5, H, -W * 0.5), o + Vector3(L * 0.5, H + 0.2, W * 0.5), true)
	col2.add_aabb(o + Vector3(-L * 0.5, H, -W * 0.5), o + Vector3(L * 0.5, H + 1.0, W * 0.5))   # keeps the camera under the roof
	for sz: float in [-1.0, 1.0]:
		var wz := sz * W * 0.5
		mb.col = Color(0.85, 0.85, 0.83)
		mb.add_box(o + Vector3(-L * 0.5, 0.0, wz - 0.06), o + Vector3(L * 0.5, 0.9, wz + 0.06))
		mb.add_box(o + Vector3(-L * 0.5, 1.9, wz - 0.06), o + Vector3(L * 0.5, H, wz + 0.06))
		col2.add_aabb(o + Vector3(-L * 0.5, 0.0, minf(wz, wz + sz * 0.5)), o + Vector3(L * 0.5, H, maxf(wz, wz + sz * 0.5)))
		mb.col = lc
		mb.add_box(o + Vector3(-L * 0.5, 0.88, wz - 0.07), o + Vector3(L * 0.5, 0.95, wz + 0.07))
	for ex: float in [-L * 0.5, L * 0.5]:
		mb.col = Color(0.8, 0.8, 0.78)
		mb.add_box(o + Vector3(ex - 0.06, 0.0, -W * 0.5), o + Vector3(ex + 0.06, H, W * 0.5))
		col2.add_aabb(o + Vector3(ex - 0.3, 0.0, -W * 0.5), o + Vector3(ex + 0.3, H, W * 0.5))
	var seats := []
	var x := -L * 0.5 + 1.5
	while x < L * 0.5 - 1.0:
		for sz2: float in [-1.0, 1.0]:
			mb.col = Color(0.25, 0.35, 0.55)
			mb.add_box(o + Vector3(x - 0.3, 0.42, sz2 * 1.15 - 0.22), o + Vector3(x + 0.3, 0.5, sz2 * 1.15 + 0.22))
			seats.append([o + Vector3(x, 0.02, sz2 * 1.05), PI if sz2 > 0.0 else 0.0])
		x += 1.3
	mb.col = Color(0.75, 0.75, 0.78)
	var px := -L * 0.5 + 3.0
	while px < L * 0.5:
		mb.add_cylinder(o + Vector3(px, 0.0, 0.0), o + Vector3(px, H, 0.0), 0.03, 0.03, 6)
		px += 4.0
	var glow := MeshBuilder.new()
	glow.col = Color(1.0, 0.97, 0.9)
	glow.add_box(o + Vector3(-L * 0.5 + 0.5, H - 0.04, -0.3), o + Vector3(L * 0.5 - 0.5, H, 0.3), true)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	root.add_child(mi)
	var mi2 := MeshInstance3D.new()
	mi2.mesh = glow.commit(null, Mats.shader_mat("train"))
	root.add_child(mi2)
	Interiors._light(root, o + Vector3(-5, 2.1, 0), Color(1.0, 0.97, 0.9), 1.4, 10.0)
	Interiors._light(root, o + Vector3(5, 2.1, 0), Color(1.0, 0.97, 0.9), 1.4, 10.0)
	# the tunnel outside: dark walls, lamps that rush past the windows during the ride
	var tun := MeshBuilder.new()
	tun.col = Color(0.05, 0.05, 0.06)
	for sz3: float in [-1.0, 1.0]:
		tun.add_box(o + Vector3(-40.0, -1.0, sz3 * 3.2 - 0.1), o + Vector3(40.0, 4.0, sz3 * 3.2 + 0.1))
	var tmi := MeshInstance3D.new()
	tmi.mesh = tun.commit(null, Mats.get_mat("vcolor"))
	root.add_child(tmi)
	var lights := []
	var lm := MeshBuilder.new()
	lm.col = Color(1.0, 0.85, 0.55, 0.5)
	lm.add_box(Vector3(-0.4, -0.06, -0.06), Vector3(0.4, 0.06, 0.06))
	var lmesh := lm.commit(null, Mats.shader_mat("train"))
	for i in 16:
		var lmi := MeshInstance3D.new()
		lmi.mesh = lmesh
		lmi.position = o + Vector3(-40.0 + i * 5.0, 1.5, (3.05 if i % 2 == 0 else -3.05))
		root.add_child(lmi)
		lights.append(lmi)
	return {"seats": seats, "lights": lights}

class HallTrain extends Node3D:
	## a metro train in the hall: comes out of the tunnel, stands with open doors, leaves; every 40 s
	var o := Vector3.ZERO
	var color := Color.RED
	var t := 12.0
	var cars: Array = []
	var boarded := 0
	func _ready() -> void:
		var mb := MeshBuilder.new()
		for i in 4:
			var z0 := 4.0
			var x0 := -36.0 + i * 18.2
			mb.col = Color(0.78, 0.8, 0.84)
			mb.add_box(Vector3(x0, -1.0, z0 - 1.45), Vector3(x0 + 17.6, 2.6, z0 + 1.45))
			mb.col = Color(0.12, 0.15, 0.2, 0.0)
			mb.add_box(Vector3(x0 + 0.8, 0.6, z0 - 1.47), Vector3(x0 + 16.8, 1.7, z0 - 1.44))
			mb.col = color
			mb.add_box(Vector3(x0, 0.2, z0 - 1.48), Vector3(x0 + 17.6, 0.42, z0 - 1.45))
			mb.col = Color(0.35, 0.36, 0.4)
			for dx: float in [4.0, 12.0]:
				mb.add_box(Vector3(x0 + dx - 0.7, -0.8, z0 - 1.49), Vector3(x0 + dx + 0.7, 1.9, z0 - 1.46))
		var mi := MeshInstance3D.new()
		mi.mesh = mb.commit(null, Mats.shader_mat("train"))
		add_child(mi)
		position = o + Vector3(200.0, 0, 0)
	func _process(delta: float) -> void:
		t += delta
		var cyc := fmod(t, 40.0)
		var x := 0.0
		if cyc < 6.0:
			x = 140.0 * pow(1.0 - cyc / 6.0, 2.0)            # comes in, braking
		elif cyc < 20.0:
			x = 0.0                                          # stands
			if cyc - delta < 7.0 and cyc >= 7.0:
				_swap_passengers()
		elif cyc < 26.0:
			x = -140.0 * pow((cyc - 20.0) / 6.0, 2.0)       # leaves, accelerating
		else:
			x = 200.0
		position = o + Vector3(x, 0, 0)
		visible = cyc < 26.0
	## some waiting passengers get on, some others get off
	func _swap_passengers() -> void:
		var w := GameWorld.instance
		if w == null or w.interactions.inside == null:
			return
		var list: Array = w.interactions._interior_npcs
		for i in range(list.size() - 1, -1, -1):
			var p: Ped = list[i]
			if is_instance_valid(p) and p.global_position.z < o.z + 1.5 and p.global_position.z > o.z - 7.0 and absf(p.global_position.x - o.x) < 30.0 and randf() < 0.45:
				w.peds.recycle(p)
				list.remove_at(i)
				boarded += 1
		for k in randi_range(2, 4):
			var np := w.peds.spawn_npc(o + Vector3(randf_range(-24.0, 26.0), 0.0, randf_range(-2.5, -0.8)), Humanoid.random_look(RandomNumberGenerator.new(), randf()), "interior")
			if np:
				w.peds.animate_inside(np)
				np.y_off = 0.0
				np.play(["idle", "phone"][randi() % 2])
				list.append(np)
		w.set_meta("metro_boarded", int(w.get_meta("metro_boarded", 0)) + boarded)
		boarded = 0

# ------------------------------------------------------------------ the ride
## the destination menu (from the token machine in a station hall)
func open_menu() -> void:
	var it: Dictionary = world.interactions.inside
	if it == null or it.get("type", "") != "metro":
		return
	var here: int = (it["poi"] as Dictionary).get("metro", 0)
	var items := []
	var fare := Rail.metro_fare(int(gen.metro[here]["line"]))
	for k in gen.metro.size():
		if k == here:
			continue
		var e: Dictionary = gen.metro[k]
		var line_name: String = WorldGen.METRO_LINES[int(e["line"])][0]
		var dur := ride_time(here, k)
		var kk := k
		items.append({"text": "%s — %s (%d с)" % [e["name"], line_name, int(dur)], "price": fare, "act": func() -> void:
			if fare == 0 or Game.spend(fare, "Жетон метро"):
				world.hud.close_menu()
				start_ride(here, kk)})
	world.hud.open_menu("Метро: куда едем?", items)

func ride_time(a: int, b: int) -> float:
	var pa: Vector3 = gen.metro[a]["center"]
	var pb: Vector3 = gen.metro[b]["center"]
	var transfer := 8.0 if int(gen.metro[a]["line"]) != int(gen.metro[b]["line"]) else 0.0
	return clampf(pa.distance_to(pb) / SPEED + transfer, 10.0, 75.0)

func start_ride(a: int, b: int) -> void:
	if world.interactions.inside == null or world.interactions.busy() or riding_metro():
		return
	var it: Dictionary = world.interactions.inside
	var pl := world.player
	world.interactions.set_busy(true)   # E at the token machine again would sell a second ride
	await world.hud.fade(1.0, 0.35)
	world.interactions.set_busy(false)
	if world.interactions.inside == null:
		await world.hud.fade(0.0, 0.35)
		return   # taken away meanwhile
	pl.global_position = it["car"]
	pl.velocity = Vector3.ZERO
	pl.yaw = PI * 0.5
	pl.pitch = -0.1
	ride = {"from": a, "to": b, "t": 0.0, "dur": ride_time(a, b), "lights": it["lights"], "said": false}
	var e: Dictionary = gen.metro[b]
	world.hud.set_objective("Метро → «%s». [%s] — пропустить поездку" % [e["name"], Settings.binding_text("interact")])
	Audio.play_at("train_loop" if ResourceLoader.exists("res://assets/audio/train_loop.ogg") else "engine_truck", it["car"], -6.0, 0.8, 50.0)
	await world.hud.fade(0.0, 0.35)

func riding_metro() -> bool:
	return not ride.is_empty()

func skip() -> void:
	if not ride.is_empty():
		ride["t"] = float(ride["dur"])

func _ride_update(delta: float) -> void:
	if world.interactions.inside == null:
		# teleported out of the train (cheats, a taxi): the ride is over, not still shaking the camera
		ride = {}
		world.hud.set_objective("")
		return
	ride["t"] = float(ride["t"]) + delta
	var car_x := (world.interactions.inside["car"] as Vector3).x
	for lmi in ride["lights"]:
		var n := lmi as Node3D
		if not is_instance_valid(n):
			continue
		n.position.x -= 45.0 * delta
		if n.position.x < car_x - 40.0:
			n.position.x += 80.0
	if world.player and world.player.camera:
		world.player.shake(0.06)
	if float(ride["t"]) > float(ride["dur"]) * 0.5 and not bool(ride["said"]):
		ride["said"] = true
		world.hud.notify("«Следующая станция — %s»" % gen.metro[int(ride["to"])]["name"], 3.0)
	if Input.is_action_just_pressed("interact"):
		skip()
	if float(ride["t"]) >= float(ride["dur"]):
		_arrive()

func _arrive() -> void:
	var b: int = ride["to"]
	ride = {}
	world.hud.set_objective("")
	var e: Dictionary = gen.metro[b]
	var d: Vector2 = e["dir"]
	var door: Vector3 = e["pos"]
	world.interactions._return_pos = door + Vector3(d.x, 0.3, d.y) * 2.0
	world.interactions._return_yaw = atan2(-d.x, -d.y)   # facing the street, the stairs behind
	await world.interactions.leave_interior()
	world.hud.notify("Метро «%s» — %s" % [e["name"], WorldGen.METRO_LINES[int(e["line"])][0]], 3.0)
