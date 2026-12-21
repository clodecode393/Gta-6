class_name Effects
extends RefCounted
## One-shot visual effects (explosions, muzzle flashes, sparks, blood-free hit puffs).

## Pools: emitters, materials and meshes are made once and reused. Every shot and bullet hit used to create a
## new GPUParticles3D + ParticleProcessMaterial + QuadMesh + StandardMaterial3D (8x per shotgun blast, ~12x per
## second with an SMG) and free them a second later — constant GPU resource churn in shoot-outs.
const POOL_CAP := 12
static var _root: Node3D = null
static var _pools := {}

static func _container(tree: SceneTree) -> Node3D:
	if _root == null or not is_instance_valid(_root) or not _root.is_inside_tree():
		_root = Node3D.new()
		_root.name = "EffectsPool"
		tree.current_scene.add_child(_root)
		_pools.clear()
	return _root

static func _make_emitter(color: Color, amount: int, life: float, speed: float, size: float, emissive: bool) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.one_shot = true
	g.amount = amount
	g.lifetime = life
	g.explosiveness = 0.95
	g.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = speed * 0.4
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -4.0, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	pm.damping_min = 2.0
	pm.damping_max = 4.0
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if emissive else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.albedo_color = color
	q.material = m
	g.draw_pass_1 = q
	g.visibility_aabb = AABB(Vector3(-12, -12, -12), Vector3(24, 24, 24))
	return g

static func _burst(tree: SceneTree, pos: Vector3, color: Color, amount: int, life: float, speed: float, size: float, emissive: bool) -> void:
	var root := _container(tree)
	var key := "%s|%d|%.2f|%.2f|%.2f|%s" % [color.to_html(), amount, life, speed, size, str(emissive)]
	if not _pools.has(key):
		_pools[key] = {"list": [], "next": 0}
	var pool: Dictionary = _pools[key]
	var list: Array = pool["list"]
	var g: GPUParticles3D = null
	for e in list:
		if is_instance_valid(e) and not (e as GPUParticles3D).emitting:
			g = e
			break
	if g == null and list.size() < POOL_CAP:
		g = _make_emitter(color, amount, life, speed, size, emissive)
		root.add_child(g)
		list.append(g)
	if g == null:
		g = list[int(pool["next"]) % list.size()]   # all busy: reuse the oldest
		pool["next"] = int(pool["next"]) + 1
	g.global_position = pos
	g.restart()

## a spray of blood droplets thrown along `dir` (small red drops falling under gravity, pooled like the rest)
static func blood_spray(tree: SceneTree, pos: Vector3, dir: Vector3, amount: int, speed: float, size: float) -> void:
	var root := _container(tree)
	var key := "blood|%d|%.2f|%.3f" % [amount, speed, size]
	if not _pools.has(key):
		_pools[key] = {"list": [], "next": 0}
	var pool: Dictionary = _pools[key]
	var list: Array = pool["list"]
	var g: GPUParticles3D = null
	for e in list:
		if is_instance_valid(e) and not (e as GPUParticles3D).emitting:
			g = e
			break
	if g == null and list.size() < POOL_CAP:
		g = GPUParticles3D.new()
		g.one_shot = true
		g.amount = amount
		g.lifetime = 0.9
		g.explosiveness = 0.9
		g.emitting = false
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 0, -1)          # along the emitter's -Z, which is turned to face `dir`
		pm.spread = 32.0
		pm.initial_velocity_min = speed * 0.35
		pm.initial_velocity_max = speed
		pm.gravity = Vector3(0, -9.8, 0)
		pm.damping_min = 0.5
		pm.damping_max = 1.5
		pm.scale_min = 0.5
		pm.scale_max = 1.4
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.12
		g.process_material = pm
		var sm := SphereMesh.new()
		sm.radius = size * 0.5
		sm.height = size
		sm.radial_segments = 6
		sm.rings = 3
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.5, 0.02, 0.03)
		m.roughness = 0.25
		m.emission_enabled = true                  # reads as red even in shade, not as black specks
		m.emission = Color(0.3, 0.0, 0.01)
		m.emission_energy_multiplier = 0.6
		sm.material = m
		g.draw_pass_1 = sm
		g.visibility_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
		root.add_child(g)
		list.append(g)
	if g == null:
		g = list[int(pool["next"]) % list.size()]
		pool["next"] = int(pool["next"]) + 1
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
	g.global_transform = Transform3D(Basis.looking_at(d, up), pos)
	g.restart()

static func explosion(tree: SceneTree, pos: Vector3) -> void:
	_burst(tree, pos, Color(1.0, 0.6, 0.15, 0.95), 40, 0.8, 9.0, 2.2, true)
	_burst(tree, pos, Color(0.2, 0.2, 0.2, 0.7), 30, 3.0, 4.0, 3.0, false)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.25)
	l.light_energy = 12.0
	l.omni_range = 30.0
	tree.current_scene.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

static func sparks(tree: SceneTree, pos: Vector3) -> void:
	_burst(tree, pos, Color(1.0, 0.85, 0.4, 1.0), 10, 0.3, 6.0, 0.08, true)

static func dust(tree: SceneTree, pos: Vector3) -> void:
	_burst(tree, pos, Color(0.6, 0.55, 0.5, 0.6), 8, 0.6, 2.0, 0.3, false)

## one flash light per shooter, shown for 50 ms per shot (was a new light node per shot)
static func muzzle(parent: Node3D, local: Vector3) -> void:
	var l := parent.get_node_or_null("MuzzleFlash") as OmniLight3D
	if l == null:
		l = OmniLight3D.new()
		l.name = "MuzzleFlash"
		l.light_color = Color(1.0, 0.8, 0.4)
		l.light_energy = 4.0
		l.omni_range = 6.0
		l.shadow_enabled = false
		parent.add_child(l)
	l.position = local
	l.visible = true
	l.set_meta("until", Time.get_ticks_msec() + 50)
	var wl := weakref(l)
	parent.get_tree().create_timer(0.06).timeout.connect(func() -> void:
		var o := wl.get_ref() as OmniLight3D
		if o != null and Time.get_ticks_msec() >= int(o.get_meta("until", 0)):
			o.visible = false)
