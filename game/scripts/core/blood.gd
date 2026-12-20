class_name Blood
extends RefCounted
## Blood, scaled by the "violence" setting (0 minimal .. 4 maximal): sprays when people are hit, splats on
## the ground and on walls behind them, pools growing under the dead, red at the screen edges when the
## player is hurt. On the minimal level there is almost none of it and bodies vanish quickly.
## Splats are flat textured quads (they work in every renderer), recycled from a ring buffer.

const SPRAY := [0, 3, 9, 20, 42]           # droplets per hit
const SPLATS := [0, 0, 1, 2, 5]            # ground splats per heavy hit
const POOL_R := [0.0, 0.5, 1.0, 1.5, 2.3]  # blood pool radius under a body (m)
const MAX_DECALS := [0, 16, 40, 90, 180]
const CORPSE_SECS := [6.0, 25.0, 40.0, 70.0, 120.0]
const SCREEN := [0.0, 0.25, 0.45, 0.7, 0.95]

static var _decals: Array[MeshInstance3D] = []
static var _next := 0
static var _mats: Array[StandardMaterial3D] = []
static var _quad: QuadMesh
static var screen := 0.0                   # red screen edges (0..1), read by the HUD

static func level() -> int:
	return clampi(int(Settings.g("violence")), 0, 4)

static func corpse_time() -> float:
	return CORPSE_SECS[level()]

## the level went down: marks beyond the new limit go (on the minimal level all of them)
static func trim() -> void:
	var cap: int = MAX_DECALS[level()]
	while _decals.size() > cap:
		var d: MeshInstance3D = _decals.pop_back()
		if is_instance_valid(d):
			d.queue_free()
	_next = _next % maxi(1, _decals.size())
	if level() == 0:
		screen = 0.0

## a person is hit: a spray of droplets away from the shooter, a splat or two on the floor and on a wall
## right behind, more of everything for heavy hits
static func hit(tree: SceneTree, pos: Vector3, from: Vector3, dmg: float) -> void:
	var lv := level()
	if _decals.size() > MAX_DECALS[lv]:
		trim()
	if lv == 0 or tree == null:
		return
	var away := (pos - from)
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	var heavy := clampf(dmg / 40.0, 0.4, 2.0)
	var n: int = SPRAY[lv] * (2 if dmg >= 45.0 else 1)   # two sizes only: the effect emitters are pooled per kind
	if n > 0:
		Effects.blood_spray(tree, pos + away * 0.15, away + Vector3(0, 0.35, 0), n, 2.2 + 0.7 * lv, 0.03 + 0.008 * lv)
	var splats := int(ceil(SPLATS[lv] * heavy))
	if splats <= 0:
		return
	var space := tree.root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.WORLD | Layers.PROP
	for k in splats:
		var dir := (away + Vector3(randf_range(-0.6, 0.6), randf_range(-0.25, 0.1), randf_range(-0.6, 0.6))).normalized()
		q.from = pos
		q.to = pos + dir * (2.0 + 0.8 * lv)
		var h := space.intersect_ray(q)
		if h.is_empty():
			q.to = pos + Vector3(randf_range(-1.0, 1.0) * (0.4 + 0.3 * lv), -3.0, randf_range(-1.0, 1.0) * (0.4 + 0.3 * lv))
			h = space.intersect_ray(q)
		if not h.is_empty():
			splat(tree, h["position"], h["normal"], randf_range(0.25, 0.45) * (0.7 + 0.25 * lv))

## a pool of blood slowly spreading under a body
static func pool(tree: SceneTree, body_pos: Vector3) -> void:
	var lv := level()
	if lv == 0 or tree == null:
		return
	var space := tree.root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(body_pos + Vector3(0, 1.0, 0), body_pos - Vector3(0, 2.0, 0), Layers.WORLD | Layers.PROP)
	var h := space.intersect_ray(q)
	if h.is_empty():
		return
	var d := splat(tree, h["position"], h["normal"], 0.2)
	if d == null:
		return
	var tw := d.create_tween()
	tw.tween_property(d, "scale", Vector3.ONE * POOL_R[lv] * 2.0, 6.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	d.set_meta("tw", tw)

## the player is hurt: red at the edges of the screen (and a spray, seen from behind)
static func player_hit(tree: SceneTree, pos: Vector3, dmg: float) -> void:
	var lv := level()
	screen = clampf(screen + dmg / 45.0 * SCREEN[lv], 0.0, SCREEN[lv])
	if lv >= 2 and dmg > 4.0:
		hit(tree, pos + Vector3(0, 1.2, 0), pos + Vector3(randf_range(-1, 1), 1.2, randf_range(-1, 1)), dmg * 0.6)

## a big blast: blood thrown around the people it caught
static func blast(tree: SceneTree, pos: Vector3, victims: int) -> void:
	var lv := level()
	if lv < 3 or victims <= 0 or tree == null:
		return
	var space := tree.root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.WORLD | Layers.PROP
	for k in mini(victims * (lv - 1) * 2, 16):
		var a := randf() * TAU
		var r := randf_range(1.0, 6.0)
		q.from = pos + Vector3(cos(a) * r, 2.0, sin(a) * r)
		q.to = q.from - Vector3(0, 6.0, 0)
		var h := space.intersect_ray(q)
		if not h.is_empty():
			splat(tree, h["position"], h["normal"], randf_range(0.4, 0.9))

## one flat blood mark on a surface (floor or wall); null when blood is off
static func splat(tree: SceneTree, p: Vector3, nrm: Vector3, size: float) -> MeshInstance3D:
	var lv := level()
	var cap: int = MAX_DECALS[lv]
	if cap <= 0:
		return null
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(1, 1)
		_quad.orientation = PlaneMesh.FACE_Y
		for v in 3:
			_mats.append(_make_mat(v))
	var d: MeshInstance3D
	if _decals.size() < cap:
		d = MeshInstance3D.new()
		d.mesh = _quad
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Effects._container(tree).add_child(d)
		_decals.append(d)
	else:
		_next = (_next + 1) % _decals.size()
		d = _decals[_next]
		if not is_instance_valid(d):
			d = MeshInstance3D.new()
			d.mesh = _quad
			Effects._container(tree).add_child(d)
			_decals[_next] = d
	if d.has_meta("tw"):          # a recycled pool must stop growing
		var old: Tween = d.get_meta("tw")
		if old != null and old.is_valid():
			old.kill()
		d.remove_meta("tw")
	d.material_override = _mats[randi() % _mats.size()]
	var up := nrm.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var basis := Basis(side, up, side.cross(up)).rotated(up, randf() * TAU)
	d.global_transform = Transform3D(basis, p + up * (0.015 + randf() * 0.01))
	d.scale = Vector3.ONE * size
	d.visible = true
	d.visibility_range_end = 120.0
	return d

## a blood-splat texture: a dark red blob with droplets around it
static func _make_mat(seed: int) -> StandardMaterial3D:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234 + seed * 77
	var blobs := [[Vector2(64, 64), 30.0]]
	for k in 7:
		var a := rng.randf() * TAU
		var r := rng.randf_range(18.0, 40.0)
		blobs.append([Vector2(64, 64) + Vector2(cos(a), sin(a)) * r, rng.randf_range(6.0, 16.0)])
	for k in 14:
		var a2 := rng.randf() * TAU
		var r2 := rng.randf_range(30.0, 60.0)
		blobs.append([Vector2(64, 64) + Vector2(cos(a2), sin(a2)) * r2, rng.randf_range(1.5, 4.5)])
	for y in 128:
		for x in 128:
			var p := Vector2(x, y)
			var best := 0.0
			for b in blobs:
				var dd := p.distance_to(b[0]) / float(b[1])
				best = maxf(best, clampf(1.25 - dd, 0.0, 1.0))
			if best > 0.0:
				img.set_pixel(x, y, Color(0.5 + 0.12 * best, 0.02, 0.03, clampf(best * 1.6, 0.0, 0.94)))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.25
	m.metallic_specular = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
