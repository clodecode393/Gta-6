class_name Landmarks
extends Node3D
## Bridges, tunnel, airport, port, pier & ferris wheel, marina, wind farm, gas stations, parking lots…

var wb: WorldBuilder
var gen: WorldGen
var spinners: Array = []      # [node, axis, speed]
var concrete := MeshBuilder.new()
var metal := MeshBuilder.new()
var vcol := MeshBuilder.new()
var rock := MeshBuilder.new()
var glow := MeshBuilder.new()  # always-on emissive (tunnel lamps, runway lights)
var roadmb := MeshBuilder.new()
var bldmb := MeshBuilder.new()
var col: StaticCollider
var containers_xf: Array = []
var containers_col: Array = []
var boat_spawns: Array = []   # [pos, yaw]
var plane_spawns: Array = []
var heli_spawns: Array = []
var pump_points: Array = []   # Vector3

## list: what to build (gen.specials for San Mirado, gen.isle_specials[id] for an island)
func build(builder: WorldBuilder, g: WorldGen, list: Array) -> void:
	wb = builder
	gen = g
	col = wb.new_collider(self)
	roadmb.use_uv2 = true
	bldmb.use_uv2 = true
	if list == gen.specials:
		_bridges()
	for s in list:
		match String(s["type"]):
			"tunnel": _tunnel(s)
			"airport": _airport(s)
			"port": _port(s)
			"containers": _containers(s)
			"pier": _pier(s)
			"marina": _marina(s)
			"sign": _sign(s)
			"lighthouse": _lighthouse(s)
			"turbine": _turbine(s)
			"radio_tower": _radio_tower(s)
			"barn": _barn(s)
			"gas": _gas(s)
			"parking": _parking(s)
	_flush()

func _flush() -> void:
	var glow_mat := StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.9, 0.7)
	glow_mat.emission_energy_multiplier = 2.0
	var lists := [[concrete, Mats.get_mat("concrete")], [metal, Mats.get_mat("metal")], [vcol, Mats.get_mat("vcolor")],
		[rock, Mats.get_mat("rock")], [glow, glow_mat], [roadmb, Mats.get_mat("road")], [bldmb, Mats.get_mat("building")]]
	for l in lists:
		var mb: MeshBuilder = l[0]
		if mb.is_empty():
			continue
		# one model per material for all landmarks over the whole map: a draw distance would be measured
		# from its middle (the lighthouse at the island's tip is over 5 km from it), so it has none
		var mi := MeshInstance3D.new()
		mi.mesh = mb.commit(null, l[1])
		add_child(mi)
	if not containers_xf.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var cb := MeshBuilder.new()
		_container_mesh(cb)
		mm.mesh = cb.commit(null, _container_mat())
		mm.instance_count = containers_xf.size()
		for i in containers_xf.size():
			mm.set_instance_transform(i, containers_xf[i][0])
			mm.set_instance_color(i, containers_xf[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = 2500.0
		add_child(mmi)

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if lighthouse_beam:
		lighthouse_beam.visible = Game.time_hours < 6.6 or Game.time_hours > 19.2
	for s in spinners:
		var n: Node3D = s[0]
		if n.global_position.distance_squared_to(cam.global_position) < 1500.0 * 1500.0:
			n.rotate_object_local(s[1], s[2] * delta)

# ------------------------------------------------------------------ bridges
func _bridges() -> void:
	for e in gen.home_edges:
		if not gen.live_edge(e):
			continue
		var ed: Dictionary = gen.edges[e]
		if not ed["bridge"]:
			continue
		var a: Vector3 = gen.nodes[ed["a"]]
		var b: Vector3 = gen.nodes[ed["b"]]
		a.y = WorldGen.CITY_Y
		b.y = WorldGen.CITY_Y
		var dir := (b - a).normalized()
		var right := Vector3(-dir.z, 0, dir.x)
		var w := float(ed["width"]) + 5.0
		var len := a.distance_to(b)
		var basis := Basis(right, Vector3.UP, -dir)
		var mid := (a + b) * 0.5
		# deck slab
		concrete.add_box_t(Transform3D(basis, mid + Vector3(0, -0.7, 0)), Vector3(w, 1.4, len + 2.0))
		col.add_box(Transform3D(basis, mid + Vector3(0, -0.5, 0)), Vector3(w, 1.0, len + 2.0))
		# sidewalks + parapets. They stop short of a junction at either end: running across it, the
		# parapet walled off half of the crossing street (cars got stuck on it at the bridge ends).
		var ia := _junction_inset(int(ed["a"]), e, dir)
		var ib := _junction_inset(int(ed["b"]), e, -dir)
		var plen := maxf(len + 2.0 - ia - ib, 1.0)
		var pmid := mid + dir * (ia - ib) * 0.5
		for sd: float in [-1.0, 1.0]:
			var off := right * (w * 0.5 - 1.25) * sd
			concrete.add_box_t(Transform3D(basis, pmid + off + Vector3(0, 0.1, 0)), Vector3(2.5, 0.2, plen))
			concrete.add_box_t(Transform3D(basis, pmid + right * (w * 0.5 - 0.2) * sd + Vector3(0, 0.7, 0)), Vector3(0.4, 1.2, plen))
			col.add_box(Transform3D(basis, pmid + right * (w * 0.5 - 0.2) * sd + Vector3(0, 0.7, 0)), Vector3(0.4, 1.2, plen))
		# piers down to the river bed / the sea floor
		var nseg := maxi(1, int(len / 40.0))
		for k in range(1, nseg + 1):
			var p := a.lerp(b, float(k) / (nseg + 1))
			var bottom := minf(gen.height_at(p.x, p.z) - 1.0, -9.0)
			var top := WorldGen.CITY_Y - 1.2
			if top - bottom < 1.0:
				continue
			concrete.add_box_t(Transform3D(basis, Vector3(p.x, (top + bottom) * 0.5, p.z)), Vector3(w * 0.6, top - bottom, 3.0))
			col.add_box(Transform3D(basis, Vector3(p.x, (top + bottom) * 0.5, p.z)), Vector3(w * 0.6, top - bottom, 3.0))
		# the grand suspension bridge on the main avenue
		if absf(mid.z) < 1.0 and absf(mid.x - WorldGen.RIVER_X) < 70.0:
			_grand_bridge(a, b, w, basis, right)

## how far a bridge's parapets must keep back from `node` so crossing streets stay open
## (`out_dir` points from the node along the bridge); 1 m = the old overhang if nothing crosses
func _junction_inset(node: int, bridge_e: int, out_dir: Vector3) -> float:
	var inset := 0.0
	for e2 in gen.node_edges[node]:
		if e2 == bridge_e or not gen.live_edge(e2):
			continue
		var d2 := gen.edge_dir(e2, node)
		if absf(d2.dot(out_dir)) < 0.7:
			inset = maxf(inset, float(gen.edges[e2]["width"]) * 0.5 + 1.5)
	return inset + 1.0 if inset > 0.0 else 0.0

func _grand_bridge(a: Vector3, b: Vector3, w: float, basis: Basis, right: Vector3) -> void:
	var red := Color(0.72, 0.18, 0.12)
	metal.col = red
	var towers := [a.lerp(b, 0.22), a.lerp(b, 0.78)]
	for t in towers:
		for sd: float in [-1.0, 1.0]:
			var p: Vector3 = t + right * (w * 0.5 + 0.6) * sd
			metal.add_box_t(Transform3D(basis, p + Vector3(0, 28.0, 0)), Vector3(2.2, 64.0, 2.6))
			col.add_box(Transform3D(basis, p + Vector3(0, 28.0, 0)), Vector3(2.2, 64.0, 2.6))
		metal.add_box_t(Transform3D(basis, t + Vector3(0, 52.0, 0)), Vector3(w + 4.0, 2.5, 2.5))
		metal.add_box_t(Transform3D(basis, t + Vector3(0, 30.0, 0)), Vector3(w + 4.0, 1.8, 2.0))
	# main cables as polylines (thin boxes)
	metal.col = Color(0.85, 0.85, 0.8)
	var ext_a: Vector3 = a - (b - a).normalized() * 40.0
	var ext_b: Vector3 = b + (b - a).normalized() * 40.0
	for sd: float in [-1.0, 1.0]:
		var pts := []
		var anchors := [ext_a + Vector3(0, 2, 0), towers[0] + Vector3(0, 60, 0), towers[1] + Vector3(0, 60, 0), ext_b + Vector3(0, 2, 0)]
		for s in 3:
			var p0: Vector3 = anchors[s]
			var p1: Vector3 = anchors[s + 1]
			for k in 10:
				var t := float(k) / 10.0
				var sag := 0.0 if s != 1 else sin(t * PI) * 44.0
				pts.append(p0.lerp(p1, t) - Vector3(0, sag, 0))
		pts.append(anchors[3])
		for k in pts.size() - 1:
			var p0: Vector3 = pts[k] + right * (w * 0.5 + 0.6) * sd
			var p1: Vector3 = pts[k + 1] + right * (w * 0.5 + 0.6) * sd
			metal.add_cylinder(p0, p1, 0.35, 0.35, 5, false)
			# vertical hangers
			if p0.y > WorldGen.CITY_Y + 3.0:
				metal.add_cylinder(p0, Vector3(p0.x, WorldGen.CITY_Y + 1.0, p0.z), 0.08, 0.08, 4, false)

# ------------------------------------------------------------------ tunnel
func _tunnel(s: Dictionary) -> void:
	var x0: float = s["x0"]
	var x1: float = s["x1"]
	var z: float = s["z"]
	var y := WorldGen.CITY_Y
	var hw := 15.0
	var hh := 8.5
	# walls & ceiling
	concrete.add_box(Vector3(x0, y - 0.5, z - hw - 1.0), Vector3(x1, y + hh, z - hw))
	concrete.add_box(Vector3(x0, y - 0.5, z + hw), Vector3(x1, y + hh, z + hw + 1.0))
	concrete.add_box(Vector3(x0, y + hh, z - hw - 1.0), Vector3(x1, y + hh + 1.2, z + hw + 1.0))
	col.add_aabb(Vector3(x0, y - 0.5, z - hw - 1.0), Vector3(x1, y + hh, z - hw))
	col.add_aabb(Vector3(x0, y - 0.5, z + hw), Vector3(x1, y + hh, z + hw + 1.0))
	col.add_aabb(Vector3(x0, y + hh, z - hw - 1.0), Vector3(x1, y + hh + 1.2, z + hw + 1.0))
	# ceiling lamps (always on)
	glow.col = Color(1.0, 0.85, 0.6)
	var x := x0 + 5.0
	while x < x1 - 5.0:
		for lz: float in [-6.0, 6.0]:
			glow.add_box(Vector3(x - 1.5, y + hh - 0.15, z + lz - 0.2), Vector3(x + 1.5, y + hh, z + lz + 0.2))
		x += 14.0
	# mountain cover over the tube, blended into the canyon walls
	var step := 8.0
	var nx := int((x1 - x0 - 16.0) / step)
	var nz := int(100.0 / step)
	var start_idx := rock.idx.size()
	var hs := PackedFloat32Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	hs.resize((nx + 1) * (nz + 1))
	ns.resize(hs.size())
	cs.resize(hs.size())
	for j in nz + 1:
		for i in nx + 1:
			var px := x0 + 8.0 + i * step
			var pz := z - 50.0 + j * step
			var dz := absf(pz - z)
			var edge_w := smoothstep(50.0, 30.0, dz) * smoothstep(0.0, 24.0, minf(px - x0 - 8.0, x1 - 8.0 - px))
			var target := maxf(gen.raw_height(px, pz), y + hh + 3.0)
			var hc := lerpf(gen.height_at(px, pz) - 0.2, target, edge_w)
			if dz <= hw + 1.5:
				# never inside the tube: near the portals the blend used to bring the rock down to the
				# road, a solid ramp that blocked the tunnel (cars crashed into it at any speed)
				hc = maxf(hc, y + hh + 1.4)
			hs[j * (nx + 1) + i] = hc
			ns[j * (nx + 1) + i] = Vector3.UP
			cs[j * (nx + 1) + i] = Color.WHITE
	# recompute normals
	for j in nz + 1:
		for i in nx + 1:
			var hl := hs[j * (nx + 1) + maxi(i - 1, 0)]
			var hr := hs[j * (nx + 1) + mini(i + 1, nx)]
			var hd := hs[maxi(j - 1, 0) * (nx + 1) + i]
			var hu := hs[mini(j + 1, nz) * (nx + 1) + i]
			ns[j * (nx + 1) + i] = Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
	rock.add_grid(x0 + 8.0, z - 50.0, step, nx, nz, hs, ns, cs)
	var faces := PackedVector3Array()
	for k in range(start_idx, rock.idx.size()):
		faces.append(rock.verts[rock.idx[k]])
	col.add_trimesh(faces)
	# portals
	for px2 in [x0, x1]:
		concrete.add_box(Vector3(px2 - 1.5, y + hh, z - hw - 6.0), Vector3(px2 + 1.5, y + hh + 9.0, z + hw + 6.0))
		concrete.add_box(Vector3(px2 - 1.5, y - 0.5, z - hw - 6.0), Vector3(px2 + 1.5, y + hh, z - hw))
		concrete.add_box(Vector3(px2 - 1.5, y - 0.5, z + hw), Vector3(px2 + 1.5, y + hh, z + hw + 6.0))
		col.add_aabb(Vector3(px2 - 1.5, y + hh, z - hw - 6.0), Vector3(px2 + 1.5, y + hh + 9.0, z + hw + 6.0))

# ------------------------------------------------------------------ airport
func _flat_road(r: Rect2, type: int, along_x: bool, y: float) -> void:
	roadmb.uv2 = Vector2(type, r.size.x if along_x else r.size.y)
	var w := r.size.y if along_x else r.size.x
	roadmb.col = Color(w / 40.0, 0, 0, 1)
	var p := [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)]
	if along_x:
		roadmb.add_quad(p[0], p[1], p[2], p[3], Vector3.UP, Vector2(0, 0), Vector2(0, r.size.x), Vector2(w, r.size.x), Vector2(w, 0))
	else:
		roadmb.add_quad(p[0], p[1], p[2], p[3], Vector3.UP, Vector2(0, 0), Vector2(w, 0), Vector2(w, r.size.y), Vector2(0, r.size.y))

## the airfield: runway, two taxiways, the apron with its lines, the tower, hangars. The terminal is built by AirWorld.
## Everything lies in the frame of the airport (see Isles.airport), five airports have the same order of things.
func _airport(s: Dictionary) -> void:
	var a := {}
	for q: Dictionary in gen.airports:
		if String(q["id"]) == String(s.get("id", "")):
			a = q
	var o: Vector3 = (a["frame"] as Transform3D).origin
	var id := String(a["id"])
	var hw := float(a["w"]) * 0.5
	var r0 := float(a["run"][0])
	var r1 := float(a["run"][1])
	var y: float = o.y + 0.05
	var put := func(x0: float, x1: float, z0: float, z1: float, type: int, along: bool, dy: float) -> void:
		_flat_road(Rect2(o.x + x0, o.z + z0, x1 - x0, z1 - z0), type, along, y + dy)
	put.call(r0, r1, 370.0, 430.0, 6, true, 0.0)
	put.call(r0 + 28.0, r1 - 28.0, 242.0, 268.0, 7, true, -0.01)
	put.call(r0 + 28.0, r1 - 28.0, 309.0, 335.0, 7, true, -0.01)
	for x: float in [r0 + 28.0, r1 - 80.0]:
		put.call(x + 13.0, x + 39.0, 268.0, 309.0, 7, false, -0.015)
		put.call(x + 13.0, x + 39.0, 335.0, 370.0, 7, false, -0.015)
	put.call(-hw - 70.0, hw + 70.0, 90.0, 335.0, 4, true, -0.03)
	# a line to every gate, a red one before the runway
	for g: Array in Air.gates(id):
		var gx := float(g[0])
		vcol.col = Color(0.95, 0.78, 0.15)
		vcol.add_box(o + Vector3(gx - 0.2, 0.0, 104.0), o + Vector3(gx + 0.2, 0.07, 242.0))
		vcol.add_box(o + Vector3(gx - 2.0, 0.0, 110.0), o + Vector3(gx + 2.0, 0.07, 110.5))
		vcol.col = Color(0.85, 0.2, 0.15)
		var sp := 38.0 if String(g[1]) == "N" else (68.0 if String(g[1]) == "W" else 82.0)
		for sd: float in [-1.0, 1.0]:
			vcol.add_box(o + Vector3(gx + sd * sp * 0.5 - 0.15, 0.0, 106.0), o + Vector3(gx + sd * sp * 0.5 + 0.15, 0.065, 190.0))
	# lights at the edges
	var x2 := r0
	while x2 < r1 + 1.0:
		glow.col = Color(1, 1, 0.8)
		for zz: float in [369.0, 431.0]:
			glow.add_box(o + Vector3(x2 - 0.2, 0.0, zz - 0.2), o + Vector3(x2 + 0.2, 0.4, zz + 0.2))
		glow.col = Color(0.2, 0.45, 1.0)
		for zz2: float in [241.0, 336.0]:
			if absf(x2) > hw + 60.0 and x2 > r0 + 30.0 and x2 < r1 - 30.0:
				glow.add_box(o + Vector3(x2 - 0.15, 0.0, zz2 - 0.15), o + Vector3(x2 + 0.15, 0.35, zz2 + 0.15))
		x2 += 60.0
	for k in 12:
		glow.col = Color(0.2, 1.0, 0.4)
		glow.add_box(o + Vector3(r0 - 0.3, 0.0, 372.0 + k * 5.1), o + Vector3(r0 + 0.1, 0.35, 372.6 + k * 5.1))
		glow.col = Color(1.0, 0.2, 0.15)
		glow.add_box(o + Vector3(r1 - 0.1, 0.0, 372.0 + k * 5.1), o + Vector3(r1 + 0.3, 0.35, 372.6 + k * 5.1))
	# control tower
	var tw := o + Vector3(300.0 if id == "" else hw + 62.0, 0.05, 60.0)
	concrete.add_cylinder(tw, tw + Vector3(0, 44, 0), 4.0, 3.0, 12)
	bldmb.col = Color(0.3, 0.4, 0.45)
	bldmb.uv2 = Vector2(0.7, WorldGen.BS.GLASS)
	bldmb.add_box(tw + Vector3(-7, 44, -7), tw + Vector3(7, 50, 7), false, true, y + 44.0)
	concrete.add_box(tw + Vector3(-8, 50, -8), tw + Vector3(8, 51, 8))
	col.add_cyl(tw, 4.0, 51.0)
	# hangars (open towards the apron)
	var list: Array = s.get("hangars", [Rect2(o.x - hw - 175.0, o.z + 40.0, 90.0, 70.0)])
	for h in list:
		var r: Rect2 = h
		var hy := y + 16.0
		vcol.col = Color(0.62, 0.64, 0.66)
		vcol.add_box(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, hy, r.position.y + 1.0))
		vcol.add_box(Vector3(r.position.x, y, r.position.y), Vector3(r.position.x + 1.0, hy, r.end.y))
		vcol.add_box(Vector3(r.end.x - 1.0, y, r.position.y), Vector3(r.end.x, hy, r.end.y))
		vcol.col = Color(0.5, 0.52, 0.55)
		vcol.add_box(Vector3(r.position.x - 1, hy, r.position.y - 1), Vector3(r.end.x + 1, hy + 1.5, r.end.y + 1), true)   # the roof, seen from inside too
		vcol.col = Color(0.55, 0.56, 0.57)
		vcol.add_box(Vector3(r.position.x + 1.0, y - 0.3, r.position.y + 1.0), Vector3(r.end.x - 1.0, y + 0.06, r.end.y + 4.0))   # concrete floor, not grass
		col.add_aabb(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, hy, r.position.y + 1.0))
		col.add_aabb(Vector3(r.position.x, y, r.position.y), Vector3(r.position.x + 1.0, hy, r.end.y))
		col.add_aabb(Vector3(r.end.x - 1.0, y, r.position.y), Vector3(r.end.x, hy, r.end.y))
		col.add_aabb(Vector3(r.position.x - 1, hy, r.position.y - 1), Vector3(r.end.x + 1, hy + 1.5, r.end.y + 1))
	# the car park and the drive in front of the terminal
	put.call(-hw + 6.0, hw - 6.0, -32.0, -11.0, 5, true, -0.02)
	for x3: float in [-60.0, 60.0]:
		put.call(x3 - 4.0, x3 + 4.0, -37.0, -30.0, 4, false, -0.025)
	# the helipad
	var hp := o + Vector3(hw + 26.0, 0.05, 200.0)
	var pads := [hp]
	if id == "":
		pads.append(Vector3(-2435.0, y + 0.05, 1935.0))       # (and one by the hangar where helicopters are sold)
	for q: Vector3 in pads:
		vcol.col = Color(0.95, 0.85, 0.2)
		vcol.add_cylinder(q, q + Vector3(0, 0.06, 0), 9.0, 9.0, 20)
		vcol.col = Color(0.95, 0.95, 0.95)
		for b: Array in [[-3.0, -4.0, -1.8, 4.0], [1.8, -4.0, 3.0, 4.0], [-1.8, -0.6, 1.8, 0.6]]:
			vcol.add_box(q + Vector3(b[0], 0.0, b[1]), q + Vector3(b[2], 0.09, b[3]))
	if id == "":
		# the open ground between the hangars and the terminal
		put.call(-690.0, -hw - 70.0, 112.0, 225.0, 4, true, -0.03)
		plane_spawns.append([Vector3(-2475.0, y + 0.5, 1840.0), PI])
		plane_spawns.append([Vector3(-2100.0, y + 0.5, 1900.0), PI * 0.5])
		for q2: Vector3 in pads:
			heli_spawns.append([q2 + Vector3(0, 0.5, 0), 0.0])

# ------------------------------------------------------------------ port
func _port(s: Dictionary) -> void:
	var qz: float = s["quay_z"]
	var x0: float = s["x0"]
	var x1: float = s["x1"]
	var y := WorldGen.CITY_Y
	concrete.add_box(Vector3(x0, -14.0, qz - 2.0), Vector3(x1, y + 0.2, qz + 1.0))
	col.add_aabb(Vector3(x0, -14.0, qz - 2.0), Vector3(x1, y + 0.2, qz + 1.0))
	# bollards
	vcol.col = Color(0.15, 0.15, 0.15)
	var bx := x0 + 10.0
	while bx < x1:
		vcol.add_cylinder(Vector3(bx, y + 0.2, qz - 0.5), Vector3(bx, y + 1.0, qz - 0.5), 0.3, 0.35, 8)
		bx += 25.0
	# gantry cranes
	for cx in s["cranes"]:
		_crane(Vector3(cx, y, qz - 14.0))
	# cargo ship
	var sr: Rect2 = s["ship"]
	var hull := PackedVector2Array([Vector2(0, -8), Vector2(sr.size.x * 0.9, -8), Vector2(sr.size.x, 2), Vector2(sr.size.x * 0.98, 9), Vector2(0, 9)])
	vcol.col = Color(0.15, 0.2, 0.35)
	var start := vcol.vcount()
	vcol.add_extruded_profile(hull, -sr.size.y * 0.5, sr.size.y * 0.5, 0.0)
	vcol.transform_from(start, Transform3D(Basis(), Vector3(sr.position.x, 0.0, sr.get_center().y)))
	col.add_aabb(Vector3(sr.position.x, -8.0, sr.position.y), Vector3(sr.end.x, 9.0, sr.end.y))
	vcol.col = Color(0.92, 0.92, 0.9)
	vcol.add_box(Vector3(sr.position.x + 8, 9.0, sr.position.y + 4), Vector3(sr.position.x + 30, 26.0, sr.end.y - 4))
	col.add_aabb(Vector3(sr.position.x + 8, 9.0, sr.position.y + 4), Vector3(sr.position.x + 30, 26.0, sr.end.y - 4))
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var cx2 := sr.position.x + 36.0
	while cx2 < sr.end.x - 30.0:
		for row in 4:
			var stack := rng.randi_range(1, 4)
			for lvl in stack:
				var p := Vector3(cx2, 9.0 + 1.3 + lvl * 2.6, sr.position.y + 6.0 + row * 6.5)
				containers_xf.append([Transform3D(Basis().rotated(Vector3.UP, PI * 0.5), p), _container_color(rng)])
		cx2 += 13.0
	boat_spawns.append([Vector3(sr.position.x - 40.0, 0.5, sr.position.y - 10.0), PI * 0.5])

func _crane(base: Vector3) -> void:
	metal.col = Color(0.85, 0.45, 0.1)
	var h := 42.0
	for lx: float in [-10.0, 10.0]:
		for lz: float in [-8.0, 8.0]:
			metal.add_box(base + Vector3(lx - 0.8, 0, lz - 0.8), base + Vector3(lx + 0.8, h, lz + 0.8))
			col.add_aabb(base + Vector3(lx - 0.8, 0, lz - 0.8), base + Vector3(lx + 0.8, h, lz + 0.8))
	metal.add_box(base + Vector3(-11, h, -60), base + Vector3(11, h + 3.0, 25))
	metal.add_box(base + Vector3(-11, h * 0.5, -9), base + Vector3(11, h * 0.5 + 1.5, 9))
	metal.col = Color(0.9, 0.9, 0.88)
	metal.add_box(base + Vector3(-4, h - 6, 8), base + Vector3(4, h, 16))

func _container_color(rng: RandomNumberGenerator) -> Color:
	return [Color(0.7, 0.15, 0.1), Color(0.1, 0.3, 0.6), Color(0.15, 0.5, 0.25), Color(0.85, 0.55, 0.1), Color(0.6, 0.6, 0.6), Color(0.45, 0.2, 0.5)][rng.randi() % 6]

func _container_mesh(mb: MeshBuilder) -> void:
	mb.col = Color.WHITE
	mb.add_box(Vector3(-6.0, -1.3, -1.22), Vector3(6.0, 1.3, 1.22), true)

func _container_mat() -> Material:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
global uniform float wetness;
void fragment(){
	vec3 c = COLOR.rgb;
	float rib = 0.5 + 0.5 * sin(UV.x * 18.0);
	ALBEDO = c * (0.75 + 0.25 * rib) * (1.0 - wetness * 0.2);
	ROUGHNESS = mix(0.6, 0.3, wetness); METALLIC = 0.4;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

func _containers(s: Dictionary) -> void:
	var r: Rect2 = s["rect"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s["seed"])
	var y: float = float(s["y"]) + 0.15
	var z := r.position.y + 2.0
	while z < r.end.y - 3.0:
		var x := r.position.x + 7.0
		while x < r.end.x - 7.0:
			var stack := rng.randi_range(0, 4)
			for lvl in stack:
				containers_xf.append([Transform3D(Basis(), Vector3(x, y + 1.3 + lvl * 2.6, z + 1.22)), _container_color(rng)])
			if stack > 0:
				col.add_aabb(Vector3(x - 6.0, y, z), Vector3(x + 6.0, y + stack * 2.6, z + 2.44))
			x += 12.6
		z += rng.randf_range(5.5, 9.0)

# ------------------------------------------------------------------ beach pier & ferris wheel
func _pier(s: Dictionary) -> void:
	var x0: float = s["x0"]
	var len: float = s["len"]
	var z: float = s["z"]
	var w: float = s["w"]
	var y := 5.2
	# the deck lay a metre thick across the beach promenade: a step nobody could walk up, and people waded through
	# it. It begins behind the pavement now, with a ramp
	var x_end := x0 + len
	for k in 200:
		var c0: Dictionary = gen.cells.get(Vector2i(floori(x0 / WorldGen.GRID), floori((z - 4.0) / WorldGen.GRID)), {})
		if not c0.has("slab") or not (c0["slab"] as Rect2).has_point(Vector2(x0, z - 4.0)):
			break
		x0 += 0.25
	var y1 := WorldGen.CITY_Y + 0.15
	var up := atan2(y - y1, 8.0)
	var ramp := Transform3D(Basis(Vector3(0, 0, 1), up), Vector3(x0 + 4.0, (y + y1) * 0.5, z) - Vector3(-sin(up), cos(up), 0) * 0.25)
	vcol.col = Color(0.55, 0.4, 0.28)
	vcol.add_box_t(ramp, Vector3(8.0 / cos(up) + 0.1, 0.5, w))
	col.add_box(ramp, Vector3(8.0 / cos(up) + 0.1, 0.5, w))
	x0 += 8.0
	len = x_end - x0
	vcol.col = Color(0.55, 0.4, 0.28)
	vcol.add_box(Vector3(x0, y - 0.5, z - w * 0.5), Vector3(x0 + len, y, z + w * 0.5))
	col.add_aabb(Vector3(x0, y - 0.5, z - w * 0.5), Vector3(x0 + len, y, z + w * 0.5))
	vcol.col = Color(0.5, 0.36, 0.25)
	var x := x0 + 6.0
	while x < x0 + len:
		for zz in [z - w * 0.5 + 1.0, z + w * 0.5 - 1.0]:
			vcol.add_cylinder(Vector3(x, -8.0, zz), Vector3(x, y - 0.5, zz), 0.35, 0.35, 6, false)
		x += 12.0
	for sd: float in [-1.0, 1.0]:
		vcol.add_box(Vector3(x0, y, z + sd * w * 0.5 - 0.15), Vector3(x0 + len, y + 1.1, z + sd * w * 0.5 + 0.15))
		col.add_aabb(Vector3(x0, y, z + sd * w * 0.5 - 0.15), Vector3(x0 + len, y + 1.1, z + sd * w * 0.5 + 0.15))
	# ferris wheel near the end
	var c := Vector3(x0 + len - 40.0, y + 32.0, z)
	metal.col = Color(0.85, 0.85, 0.9)
	for sd: float in [-1.0, 1.0]:
		metal.add_cylinder(Vector3(c.x - 14, y, c.z + sd * 4.0), Vector3(c.x, c.y, c.z + sd * 2.0), 0.6, 0.6, 6)
		metal.add_cylinder(Vector3(c.x + 14, y, c.z + sd * 4.0), Vector3(c.x, c.y, c.z + sd * 2.0), 0.6, 0.6, 6)
	var wheel := MeshBuilder.new()
	var R := 28.0
	for k in 24:
		var a0 := TAU * k / 24.0
		var a1 := TAU * (k + 1) / 24.0
		for sd2: float in [-1.5, 1.5]:
			wheel.col = Color(0.95, 0.95, 1.0)
			wheel.add_cylinder(Vector3(cos(a0) * R, sin(a0) * R, sd2), Vector3(cos(a1) * R, sin(a1) * R, sd2), 0.4, 0.4, 5, false)
		wheel.col = Color(0.8, 0.8, 0.85)
		wheel.add_cylinder(Vector3.ZERO, Vector3(cos(a0) * R, sin(a0) * R, 0), 0.15, 0.15, 4, false)
		if k % 2 == 0:
			wheel.col = Color.from_hsv(k / 24.0, 0.7, 0.9)
			wheel.add_box(Vector3(cos(a0) * R - 1.5, sin(a0) * R - 3.5, -1.3), Vector3(cos(a0) * R + 1.5, sin(a0) * R - 0.5, 1.3))
		wheel.col = Color(1.0, 0.4, 0.8, 0.0)
		wheel.add_sphere(Vector3(cos(a0) * R, sin(a0) * R, 1.7), Vector3(0.35, 0.35, 0.35), 4, 3)
	var wn := MeshInstance3D.new()
	wn.mesh = wheel.commit(null, Mats.get_mat("prop"))
	wn.position = c
	add_child(wn)
	spinners.append([wn, Vector3(0, 0, 1), 0.08])

func _marina(s: Dictionary) -> void:
	var x: float = s["x"]
	var z: float = s["z"]
	var y := 1.4
	vcol.col = Color(0.6, 0.5, 0.4)
	vcol.add_box(Vector3(x - 60, y - 0.4, z - 3), Vector3(x + 120, y, z + 3))
	col.add_aabb(Vector3(x - 60, y - 0.4, z - 3), Vector3(x + 120, y, z + 3))
	for k in 5:
		var fx := x + k * 24.0
		vcol.add_box(Vector3(fx - 1.5, y - 0.4, z + 3), Vector3(fx + 1.5, y, z + 30))
		vcol.add_box(Vector3(fx - 1.5, y - 0.4, z - 30), Vector3(fx + 1.5, y, z - 3))
		col.add_aabb(Vector3(fx - 1.5, y - 0.4, z + 3), Vector3(fx + 1.5, y, z + 30))
		col.add_aabb(Vector3(fx - 1.5, y - 0.4, z - 30), Vector3(fx + 1.5, y, z - 3))
		for dz: float in [16.0, -16.0]:
			if gen.height_at(fx + 12.0, z + dz) < -0.9:      # (at the first jetty the boats sat on the sand)
				boat_spawns.append([Vector3(fx + 12.0, 0.4, z + dz), PI * 0.5])
	# ramp from shore down to the floating dock
	vcol.add_box(Vector3(x - 90, 0.0, z - 3), Vector3(x - 60, y, z + 3))

# ------------------------------------------------------------------ misc
## the island's lighthouse: white tower with red bands, gallery, lantern; a beam turns at night
func _lighthouse(s: Dictionary) -> void:
	var p: Vector3 = s["pos"]
	var base := p.y - 0.5
	var hgt := 34.0
	var bands := 6
	for k in bands:
		var y0 := base + hgt * k / bands
		var y1 := base + hgt * (k + 1) / bands
		vcol.col = Color(0.95, 0.95, 0.93) if k % 2 == 0 else Color(0.8, 0.12, 0.1)
		vcol.add_cylinder(Vector3(p.x, y0, p.z), Vector3(p.x, y1, p.z), lerpf(4.2, 2.6, float(k) / bands), lerpf(4.2, 2.6, float(k + 1) / bands), 16)
	col.add_cyl(Vector3(p.x, base, p.z), 4.0, hgt)
	metal.col = Color(0.15, 0.15, 0.16)
	metal.add_cylinder(Vector3(p.x, base + hgt, p.z), Vector3(p.x, base + hgt + 0.4, p.z), 3.6, 3.6, 16)
	for k in 12:
		var a := TAU * k / 12.0
		metal.add_cylinder(Vector3(p.x + cos(a) * 3.4, base + hgt + 0.4, p.z + sin(a) * 3.4), Vector3(p.x + cos(a) * 3.4, base + hgt + 1.4, p.z + sin(a) * 3.4), 0.05, 0.05, 4, false)
	glow.col = Color(1.0, 0.95, 0.7)
	glow.add_cylinder(Vector3(p.x, base + hgt + 0.4, p.z), Vector3(p.x, base + hgt + 3.2, p.z), 1.8, 1.8, 12)
	metal.col = Color(0.8, 0.12, 0.1)
	metal.add_cylinder(Vector3(p.x, base + hgt + 3.2, p.z), Vector3(p.x, base + hgt + 5.0, p.z), 2.2, 0.2, 12)
	# keeper's house
	vcol.col = Color(0.95, 0.95, 0.92)
	vcol.add_box(Vector3(p.x - 14.0, base, p.z - 4.0), Vector3(p.x - 6.0, base + 4.5, p.z + 4.0))
	col.add_aabb(Vector3(p.x - 14.0, base, p.z - 4.0), Vector3(p.x - 6.0, base + 4.5, p.z + 4.0))
	# the beam: two long soft cones turning around the lantern (visible at night)
	var beam := MeshInstance3D.new()
	var bm := MeshBuilder.new()
	bm.col = Color(1.0, 0.95, 0.75, 0.0)
	for sd: float in [-1.0, 1.0]:
		bm.add_cylinder(Vector3.ZERO, Vector3(sd * 160.0, 0, 0), 0.6, 9.0, 10, false)
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.albedo_color = Color(1.0, 0.92, 0.7, 0.18)
	beam.mesh = bm.commit(null, bmat)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(p.x, base + hgt + 1.8, p.z)
	beam.name = "LighthouseBeam"
	add_child(beam)
	spinners.append([beam, Vector3.UP, 0.6])
	lighthouse_beam = beam

var lighthouse_beam: MeshInstance3D

func _sign(s: Dictionary) -> void:
	var p: Vector3 = s["pos"]
	p.y = gen.height_at(p.x, p.z) + 4.0
	var l := Label3D.new()
	l.text = String(s["text"])
	l.font_size = 256
	l.pixel_size = 0.12
	l.outline_size = 0
	l.modulate = Color(0.97, 0.97, 0.95)
	l.double_sided = true
	l.no_depth_test = false
	l.shaded = true
	l.position = p + Vector3(0, 14, 0)
	l.rotation.x = -0.25
	add_child(l)
	vcol.col = Color(0.3, 0.3, 0.3)
	for k in 10:
		var lx := p.x - 140.0 + k * 31.0
		vcol.add_cylinder(Vector3(lx, gen.height_at(lx, p.z) - 1.0, p.z + 2.0), Vector3(lx, p.y + 22.0, p.z + 4.0), 0.4, 0.4, 5, false)

func _turbine(s: Dictionary) -> void:
	var p: Vector3 = s["pos"]
	p.y = gen.height_at(p.x, p.z)
	concrete.add_cylinder(p, p + Vector3(0, 70, 0), 2.2, 1.3, 10)
	concrete.add_box(p + Vector3(-1.5, 69, -5), p + Vector3(1.5, 72, 2))
	col.add_cyl(p, 2.0, 70.0)
	var blades := MeshBuilder.new()
	blades.col = Color(0.95, 0.95, 0.95)
	for k in 3:
		var a := TAU * k / 3.0
		var tip := Vector3(cos(a), sin(a), 0) * 34.0
		blades.add_cylinder(Vector3.ZERO, tip, 1.2, 0.25, 4)
	blades.add_sphere(Vector3.ZERO, Vector3(1.5, 1.5, 2.0), 8, 5)
	var bn := MeshInstance3D.new()
	bn.mesh = blades.commit(null, Mats.get_mat("vcolor"))
	bn.position = p + Vector3(0, 70.5, -5.5)
	add_child(bn)
	spinners.append([bn, Vector3(0, 0, 1), 0.6 + randf() * 0.3])

func _radio_tower(s: Dictionary) -> void:
	var p: Vector3 = s["pos"]
	p.y = gen.height_at(p.x, p.z)
	metal.col = Color(0.8, 0.2, 0.15)
	metal.add_cylinder(p, p + Vector3(0, 90, 0), 3.0, 0.4, 4)
	col.add_cyl(p, 2.0, 90.0)
	glow.col = Color(1, 0.1, 0.1)
	glow.add_sphere(p + Vector3(0, 91, 0), Vector3(0.8, 0.8, 0.8), 6, 4)

func _barn(s: Dictionary) -> void:
	var p: Vector3 = s["pos"]
	p.y = gen.height_at(p.x, p.z)
	var r := Rect2(p.x - 10, p.z - 15, 20, 30)
	bldmb.col = Color(0.62, 0.18, 0.14)
	bldmb.uv2 = Vector2(0.4, WorldGen.BS.HOUSE)
	bldmb.add_box(Vector3(r.position.x, p.y - 1.0, r.position.y), Vector3(r.end.x, p.y + 8.0, r.end.y), false, true, p.y)
	col.add_aabb(Vector3(r.position.x, p.y - 1.0, r.position.y), Vector3(r.end.x, p.y + 8.0, r.end.y))
	metal.col = Color(0.75, 0.75, 0.72)
	metal.add_cylinder(Vector3(r.end.x + 6, p.y - 1, p.z), Vector3(r.end.x + 6, p.y + 16, p.z), 3.5, 3.5, 12)
	metal.add_sphere(Vector3(r.end.x + 6, p.y + 16, p.z), Vector3(3.5, 2.5, 3.5), 12, 5)
	col.add_cyl(Vector3(r.end.x + 6, p.y - 1, p.z), 3.5, 18.0)

func _gas(s: Dictionary) -> void:
	var r: Rect2 = s["rect"]
	var y: float = float(s["y"]) + 0.15
	var c := r.get_center()
	# canopy
	var cw := minf(r.size.x * 0.6, 40.0)
	var cd := minf(r.size.y * 0.45, 22.0)
	vcol.col = Color(0.95, 0.95, 0.95)
	vcol.add_box(Vector3(c.x - cw * 0.5, y + 5.5, c.y - cd * 0.5), Vector3(c.x + cw * 0.5, y + 6.5, c.y + cd * 0.5))
	vcol.col = Color(0.85, 0.15, 0.1)
	vcol.add_box(Vector3(c.x - cw * 0.5 - 0.1, y + 6.0, c.y - cd * 0.5 - 0.1), Vector3(c.x + cw * 0.5 + 0.1, y + 6.6, c.y + cd * 0.5 + 0.1))
	glow.col = Color(1, 1, 0.95)
	glow.add_box(Vector3(c.x - cw * 0.4, y + 5.45, c.y - cd * 0.35), Vector3(c.x + cw * 0.4, y + 5.5, c.y + cd * 0.35))
	for px in [c.x - cw * 0.3, c.x + cw * 0.3]:
		for pz in [c.y - cd * 0.25, c.y + cd * 0.25]:
			vcol.col = Color(0.8, 0.8, 0.8)
			vcol.add_box(Vector3(px - 0.3, y, pz - 0.3), Vector3(px + 0.3, y + 5.5, pz + 0.3))
			col.add_aabb(Vector3(px - 0.3, y, pz - 0.3), Vector3(px + 0.3, y + 5.5, pz + 0.3))
			# pumps
			vcol.col = Color(0.2, 0.35, 0.7)
			vcol.add_box(Vector3(px - 1.6, y, pz - 0.5), Vector3(px - 0.6, y + 1.8, pz + 0.5))
			vcol.add_box(Vector3(px + 0.6, y, pz - 0.5), Vector3(px + 1.6, y + 1.8, pz + 0.5))
			col.add_aabb(Vector3(px - 1.6, y, pz - 0.5), Vector3(px + 1.6, y + 1.8, pz + 0.5))
			pump_points.append(Vector3(px, y, pz))
	# small kiosk at the back
	var f: Vector2 = s["face"]
	var kc := c - f * (r.size.y * 0.35 if absf(f.y) > 0.5 else r.size.x * 0.35)
	bldmb.col = Color(0.9, 0.88, 0.82)
	bldmb.uv2 = Vector2(0.2, WorldGen.BS.SHOP)
	bldmb.add_box(Vector3(kc.x - 9, y, kc.y - 6), Vector3(kc.x + 9, y + 4.5, kc.y + 6), false, true, y)
	col.add_aabb(Vector3(kc.x - 9, y, kc.y - 6), Vector3(kc.x + 9, y + 4.5, kc.y + 6))
	# price sign
	var sp := c + f * (r.size.y * 0.42 if absf(f.y) > 0.5 else r.size.x * 0.42) + Vector2(r.size.x * 0.4 * absf(f.y), r.size.y * 0.4 * absf(f.x))
	vcol.col = Color(0.3, 0.3, 0.3)
	vcol.add_box(Vector3(sp.x - 0.25, y, sp.y - 0.25), Vector3(sp.x + 0.25, y + 8.0, sp.y + 0.25))
	vcol.col = Color(0.85, 0.15, 0.1)
	vcol.add_box(Vector3(sp.x - 2.0, y + 8.0, sp.y - 0.3), Vector3(sp.x + 2.0, y + 11.0, sp.y + 0.3))

func _parking(s: Dictionary) -> void:
	var r: Rect2 = s["rect"]
	var y: float = float(s["y"]) + 0.16
	# stall lines
	vcol.col = Color(0.9, 0.9, 0.9)
	var rows := int(r.size.y / 14.0)
	for row in rows:
		var z := r.position.y + 2.0 + row * 14.0
		var x := r.position.x + 2.0
		while x < r.end.x - 3.0:
			vcol.add_box(Vector3(x, y, z), Vector3(x + 0.12, y + 0.01, z + 5.2))
			gen.parking_spots.append({"pos": Vector3(x + 1.5, y, z + 2.6), "yaw": 0.0 if row % 2 == 0 else PI})
			x += 3.0
