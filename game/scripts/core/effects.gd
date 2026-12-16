class_name Effects
extends RefCounted
## One-shot visual effects (explosions, muzzle flashes, sparks, blood-free hit puffs).

static func _burst(tree: SceneTree, pos: Vector3, color: Color, amount: int, life: float, speed: float, size: float, emissive: bool) -> void:
	var g := GPUParticles3D.new()
	g.one_shot = true
	g.amount = amount
	g.lifetime = life
	g.explosiveness = 0.95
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
	tree.current_scene.add_child(g)
	g.global_position = pos
	g.emitting = true
	tree.create_timer(life + 0.5).timeout.connect(g.queue_free)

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

static func muzzle(parent: Node3D, local: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.4)
	l.light_energy = 4.0
	l.omni_range = 6.0
	l.position = local
	parent.add_child(l)
	parent.get_tree().create_timer(0.05).timeout.connect(l.queue_free)
