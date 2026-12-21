class_name WorldFX
extends Node3D
## Cheap graphics that make a big difference: soft contact shadows under every nearby car and person
## (one MultiMesh = one draw call), night glow halos around street lamps, and fake light pools on the
## ground under lamps and in front of headlights (no real lights: one draw call each).

const MAX_BLOBS := 96
const MAX_HALOS := 160
const CAR_R := 70.0
const PED_R := 35.0
const HALO_R := 260.0
const MAX_POOLS := 128
const POOL_R := 160.0
const BEAM_R := 110.0
const LAMP_COL := Color(1.0, 0.74, 0.45)
const BEAM_COL := Color(1.0, 0.95, 0.85)

var world: GameWorld
var blobs: MultiMeshInstance3D
var halos: MultiMeshInstance3D
var pools: MultiMeshInstance3D
var _halo_t := 0.0
var _lamp_pools: Array = []        # [ground position] of lamps near the camera without a real light
var _ground_cache := {}            # lamp head position -> ground y under it
var _ray := PhysicsRayQueryParameters3D.new()

func setup(w: GameWorld) -> void:
	world = w
	blobs = _make_mm(PlaneMesh.new(), "res://shaders/contact_shadow.gdshader", MAX_BLOBS, true)
	(blobs.multimesh.mesh as PlaneMesh).size = Vector2(1, 1)
	halos = _make_mm(QuadMesh.new(), "res://shaders/lamp_halo.gdshader", MAX_HALOS, false)
	halos.visible = false
	pools = _make_mm(PlaneMesh.new(), "res://shaders/ground_light.gdshader", MAX_POOLS, true)
	(pools.multimesh.mesh as PlaneMesh).size = Vector2(1, 1)
	pools.visible = false
	_ray.collision_mask = 1   # static world only (not cars passing under the lamp)

func _make_mm(mesh: Mesh, shader_path: String, n: int, custom: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load(shader_path)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0   # instances move every frame: never cull the whole set by a stale AABB
	add_child(mi)
	return mi

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or world.player == null:
		return
	var cp := cam.global_position
	var inside := world.interactions.inside != null
	var cars := get_tree().get_nodes_in_group("vehicles")
	blobs.visible = not inside
	if not inside:
		_update_blobs(cp, cars)
	_halo_t -= delta
	if _halo_t <= 0.0:
		_halo_t = 0.5
		_update_halos(cp, inside)
	_update_pools(cp, inside, cars)

func _update_blobs(cp: Vector3, cars: Array) -> void:
	var mm := blobs.multimesh
	var n := 0
	var shadows_on := int(Settings.g("shadow_quality")) > 0
	var k := 0.58 if shadows_on else 0.7
	for node in cars:
		if n >= MAX_BLOBS:
			break
		var v := node as Vehicle
		if v == null or not v.visible or v.kind in ["boat", "plane"] or v.global_position.distance_squared_to(cp) > CAR_R * CAR_R:
			continue
		if v.kind == "heli" and v.linear_velocity.length() > 1.0:
			continue
		# ground height in the car's frame from the suspension state (wheel rays already done by the car itself)
		var comp := 0.0
		var nw := 0
		for wh in v.wheels:
			if wh["ground"]:
				comp += float(wh["comp"])
				nw += 1
		if v.mode == Vehicle.Mode.DRIVEN and nw == 0:
			continue   # airborne
		var gy := v.rest_len * ((comp / nw if nw > 0 else 0.5) - 0.5) + 0.035 + v.ride_drop
		var sz: Vector3 = v.data.get("size", Vector3(1.9, 1.4, 4.5))
		var b := v.global_basis.orthonormalized()
		var bike := v.kind == "bike"
		var xf := Transform3D(b.scaled_local(Vector3(sz.x * (1.9 if bike else 1.3), 1.0, sz.z * 1.18)), v.global_position + b.y * gy)
		mm.set_instance_transform(n, xf)
		mm.set_instance_custom_data(n, Color(k * (0.7 if bike else 1.0), 0.0 if bike else 1.0, 0, 0))
		n += 1
	var pr2 := PED_R * PED_R
	var pl := world.player
	if pl.vehicle == null and not pl.swimming and n < MAX_BLOBS:
		mm.set_instance_transform(n, Transform3D(Basis().scaled(Vector3(0.95, 1, 0.95)), pl.global_position + Vector3(0, 0.04, 0)))
		mm.set_instance_custom_data(n, Color(k * 0.8, 0, 0, 0))
		n += 1
	for p in world.peds.peds:
		if n >= MAX_BLOBS:
			break
		if not p.visible or p.global_position.distance_squared_to(cp) > pr2:
			continue
		mm.set_instance_transform(n, Transform3D(Basis().scaled(Vector3(0.9, 1, 0.9)), p.global_position + Vector3(0, 0.04, 0)))
		mm.set_instance_custom_data(n, Color(k * 0.75, 0, 0, 0))
		n += 1
	mm.visible_instance_count = n

func _update_halos(cp: Vector3, inside: bool) -> void:
	var on := world.sky.lights_on
	if on < 0.05 or inside:
		halos.visible = false
		_lamp_pools.clear()
		return
	var mm := halos.multimesh
	var n := 0
	var st := world.streamer
	var k0 := world.gen.chunk_of(cp.x, cp.z)
	var r2 := HALO_R * HALO_R
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var key := k0 + Vector2i(dx, dz)
			if not st.loaded.has(key):
				continue
			for l in st.loaded[key]["lamps"]:
				if n >= MAX_HALOS:
					break
				var lp: Vector3 = l
				if lp.distance_squared_to(cp) < r2:
					mm.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * 2.8), lp + Vector3(0, -0.35, 0)))
					n += 1
	mm.visible_instance_count = n
	halos.visible = n > 0
	_refresh_lamp_pools(cp)

## lamps that already have one of the few real OmniLights get no fake pool
func _refresh_lamp_pools(cp: Vector3) -> void:
	_lamp_pools.clear()
	var real: Array = []
	for l in world.sky.street_lights:
		if l.visible:
			real.append(l.global_position)
	var st := world.streamer
	var k0 := world.gen.chunk_of(cp.x, cp.z)
	var r2 := POOL_R * POOL_R
	var space := get_world_3d().direct_space_state
	if _ground_cache.size() > 4000:
		_ground_cache.clear()
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var key := k0 + Vector2i(dx, dz)
			if not st.loaded.has(key):
				continue
			for l in st.loaded[key]["lamps"]:
				var lp: Vector3 = l
				if lp.distance_squared_to(cp) > r2 or _lamp_pools.size() >= MAX_POOLS - 24:
					continue
				var has_real := false
				for rp: Vector3 in real:
					if rp.distance_squared_to(lp) < 0.5:
						has_real = true
						break
				if has_real:
					continue
				if not _ground_cache.has(lp):
					_ray.from = lp + Vector3(0, -1.0, 0)
					_ray.to = lp + Vector3(0, -14.0, 0)
					var hit := space.intersect_ray(_ray)
					_ground_cache[lp] = (hit["position"] as Vector3).y if not hit.is_empty() else lp.y - 8.0
				_lamp_pools.append(Vector3(lp.x, float(_ground_cache[lp]) + 0.06, lp.z))

var neon_drawn := 0   # underglow pools laid this frame

func _update_pools(cp: Vector3, inside: bool, cars: Array) -> void:
	var on := world.sky.lights_on
	neon_drawn = 0
	if on < 0.05 or inside:
		pools.visible = false
		return
	var mm := pools.multimesh
	var n := 0
	var lc := Color(LAMP_COL.r, LAMP_COL.g, LAMP_COL.b, 0.0) * 0.42 * on
	lc.a = 0.0
	var pool_basis := Basis().scaled(Vector3(16.0, 1.0, 16.0))
	for gp: Vector3 in _lamp_pools:
		mm.set_instance_transform(n, Transform3D(pool_basis, gp))
		mm.set_instance_custom_data(n, lc)
		n += 1
	var bc := Color(BEAM_COL.r, BEAM_COL.g, BEAM_COL.b, 0.0) * 0.4 * on   # bright enough to drive by
	bc.a = 1.0
	var br2 := BEAM_R * BEAM_R
	for node in cars:
		if n >= MAX_POOLS:
			break
		var v := node as Vehicle
		if v == null or not v.visible or v.kind in ["boat", "plane", "heli"]:
			continue
		if v.global_position.distance_squared_to(cp) > br2:
			continue
		if v.neon_color().a > 0.0 and n < MAX_POOLS - 1:
			# underglow: a pool of the neon's colour on the road under the car
			var nsz: Vector3 = v.data.get("size", Vector3(1.9, 1.4, 4.5))
			var nb := v.global_transform.basis.orthonormalized().scaled_local(Vector3(nsz.x * 2.8, 1.0, nsz.z * 1.6))
			var ncol := v.neon_color() * 2.2 * maxf(on, 0.35)
			ncol.a = 0.0
			mm.set_instance_transform(n, Transform3D(nb, v.global_position + v.global_transform.basis.y * (v.ground_y() + 0.07)))
			mm.set_instance_custom_data(n, ncol)
			n += 1
			neon_drawn += 1
		if not v.head_on or v.has_real_beams():
			continue
		var sz: Vector3 = v.data.get("size", Vector3(1.9, 1.4, 4.5))
		# the beam lies on the road ahead whatever the body does (a bike on its back wheel lit the sky);
		# wide enough to see by, a bike's too
		var flat := Basis(Vector3.UP, v.global_rotation.y)
		var length := 19.0
		# a little over the road (it was laid 6 cm over the car's origin: under the asphalt, never seen)
		var c := v.global_position + Vector3.UP * 0.3 - flat.z * (sz.z * 0.5 + length * 0.5)
		mm.set_instance_transform(n, Transform3D(flat.scaled_local(Vector3(maxf(sz.x * 3.4, 4.2), 1.0, length)), c))
		mm.set_instance_custom_data(n, bc)
		n += 1
	mm.visible_instance_count = n
	pools.visible = n > 0
