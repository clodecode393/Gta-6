class_name Projectiles
extends Node3D
## Everything that flies or lies around and goes bang: RPG rockets (homing onto a locked target),
## launcher grenades, thrown grenades (frag, molotov, smoke, flash), C4 charges that stick where they land
## (on cars too) and go off together at one button, and proximity mines.

const GRAV := Vector3(0, -9.8, 0)
const MAX_C4 := 10
const ROCKET_TOP := 130.0      # m/s, reached after a second and a half
const ROCKET_ACC := 50.0

var world: GameWorld
var list: Array = []     # {kind, node, pos, vel, owner, t, fuse, target, stuck, stuck_to, local, armed}
var fires: Array = []    # {pos, t, node, tick}
var smokes: Array = []   # {node, t}
var _ray := PhysicsRayQueryParameters3D.new()
var _meshes := {}

func setup(w: GameWorld) -> void:
	world = w
	_ray.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PED | Layers.PROP

func c4_count() -> int:
	var n := 0
	for p in list:
		if p["kind"] == "c4":
			n += 1
	return n

## start a projectile; kinds: rocket, grenade_l, grenade, molotov, smoke, flash, c4, mine
func launch(kind: String, from: Vector3, vel: Vector3, owner: Node3D, target: Node3D = null) -> void:
	if kind == "c4" and c4_count() >= MAX_C4:
		world.hud.notify("Больше %d мин C4 одновременно не заложить — взорвите старые ([%s])" % [MAX_C4, Settings.binding_text("detonate")], 3.0)
		return
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	add_child(n)
	n.global_position = from
	var fuse := {"rocket": 7.0, "grenade_l": 6.0, "grenade": 3.0, "molotov": 6.0, "smoke": 1.6, "flash": 1.6, "c4": 1e9, "mine": 1e9}.get(kind, 5.0)
	var p := {"kind": kind, "node": n, "pos": from, "vel": vel, "owner": owner, "t": 0.0, "fuse": fuse, "target": target,
		"stuck": false, "stuck_to": null, "local": Vector3.ZERO, "armed": 0.0, "bounces": 0}
	if kind == "rocket":
		n.add_child(_trail())
	if kind == "mine":
		p["stuck"] = true
		p["vel"] = Vector3.ZERO
		_settle(p)
	if kind in ["c4", "mine"]:
		var lamp := MeshInstance3D.new()
		lamp.mesh = _mesh("lamp")
		lamp.position = Vector3(0, 0.05, 0)
		lamp.name = "Lamp"
		n.add_child(lamp)
	list.append(p)

func _physics_process(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	for i in range(list.size() - 1, -1, -1):
		var p: Dictionary = list[i]
		var n: Node3D = p["node"]
		if not is_instance_valid(n):
			list.remove_at(i)
			continue
		p["t"] = float(p["t"]) + delta
		var kind: String = p["kind"]
		if p["stuck"]:
			_stuck_update(p, delta)
			if p.get("boom", false):
				list.remove_at(i)
			continue
		if float(p["t"]) >= float(p["fuse"]):
			_finish(p)
			list.remove_at(i)
			continue
		var vel: Vector3 = p["vel"]
		if kind == "rocket":
			# it flies where the sight points, without falling: it used to come down to the road after a hundred metres and
			# went under the cars before that. It also gets faster, so that a car on the move is still there
			vel = _rocket_steer(p, vel, delta)
			vel = vel.normalized() * minf(vel.length() + ROCKET_ACC * delta, maxf(ROCKET_TOP, vel.length()))
		else:
			vel += GRAV * delta
		var from: Vector3 = p["pos"]
		var to := from + vel * delta
		_ray.from = from
		_ray.to = to
		var ex := []
		if p["owner"] is CollisionObject3D and float(p["t"]) < 0.4:
			ex.append((p["owner"] as CollisionObject3D).get_rid())
		var ow: Node = p["owner"]
		if ow == world.player and world.player.vehicle:
			ex.append(world.player.vehicle.get_rid())
		_ray.exclude = ex
		var hit := space.intersect_ray(_ray)
		if hit.is_empty() and kind == "rocket":
			hit = _graze(space, from, to, float(p["t"]))
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			var hn: Vector3 = hit["normal"]
			var col: Object = hit["collider"]
			match kind:
				"rocket", "grenade_l":
					p["pos"] = hp
					_finish(p)
					list.remove_at(i)
					continue
				"molotov":
					p["pos"] = hp
					_finish(p)
					list.remove_at(i)
					continue
				"c4":
					p["stuck"] = true
					p["pos"] = hp + hn * 0.03
					if col is Vehicle:
						p["stuck_to"] = col
						p["local"] = (col as Vehicle).to_local(p["pos"])
					n.global_position = p["pos"]
					n.look_at(n.global_position + hn, Vector3.UP if absf(hn.y) < 0.95 else Vector3.FORWARD)
					n.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
					Audio.play_at("grenade_bounce", hp, -6.0, 0.7)
					continue
				_:
					# bounce and roll (frag, smoke, flash)
					vel = vel.bounce(hn) * 0.35
					to = hp + hn * 0.05
					p["bounces"] = int(p["bounces"]) + 1
					if vel.length() > 2.0:
						Audio.play_at("grenade_bounce", hp, -8.0, randf_range(0.9, 1.1))
					if kind == "grenade" and (col is Vehicle or col is Ped):
						p["fuse"] = minf(float(p["fuse"]), float(p["t"]) + 0.6)
		p["vel"] = vel
		p["pos"] = to
		n.global_position = to
		if kind == "rocket" and vel.length() > 0.1:
			n.look_at(to + vel, Vector3.UP if absf(vel.normalized().y) < 0.98 else Vector3.FORWARD)
		elif vel.length() > 0.5:
			n.rotate_x(delta * 9.0)
	_update_fires(delta)
	_update_smokes(delta)

## a rocket is no thin line: what it passes close by is hit as well, cars and people only (the further away, the more so)
func _graze(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, t: float) -> Dictionary:
	var dir := (to - from).normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT).normalized()
	var up := side.cross(dir)
	var r := 0.35 + clampf(t * 0.25, 0.0, 0.55)
	var hit := {}
	_ray.collision_mask = Layers.VEHICLE | Layers.PED
	for o: Vector3 in [up, -up, side, -side]:
		_ray.from = from + o * r
		_ray.to = to + o * r
		hit = space.intersect_ray(_ray)
		if not hit.is_empty():
			break
	_ray.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PED | Layers.PROP
	return hit

## homing: the rocket turns towards a locked target (a helicopter, a car)
func _rocket_steer(p: Dictionary, vel: Vector3, delta: float) -> Vector3:
	var tg: Node3D = p["target"]
	if tg == null or not is_instance_valid(tg):
		return vel
	if tg is Vehicle and (tg as Vehicle).health <= 0.0:
		return vel
	var want := ((tg.global_position + Vector3(0, 1.0, 0)) - (p["pos"] as Vector3)).normalized()
	var cur := vel.normalized()
	var ang := cur.angle_to(want)
	if ang < 0.0001:
		return vel
	var turn := minf(ang, 2.2 * delta * maxf(vel.length() / 60.0, 1.0))      # (faster: the same circle)
	var axis := cur.cross(want)
	if axis.length() < 0.0001:
		return vel
	return cur.rotated(axis.normalized(), turn) * maxf(vel.length(), 60.0)

func _settle(p: Dictionary) -> void:
	var pos: Vector3 = p["pos"]
	_ray.from = pos + Vector3(0, 1.0, 0)
	_ray.to = pos - Vector3(0, 3.0, 0)
	_ray.exclude = [world.player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty():
		pos = (hit["position"] as Vector3) + Vector3(0, 0.02, 0)
	p["pos"] = pos
	(p["node"] as Node3D).global_position = pos

## C4 riding on a car, blinking; proximity mines arming and watching for victims
func _stuck_update(p: Dictionary, delta: float) -> void:
	var n: Node3D = p["node"]
	var host: Variant = p["stuck_to"]
	if host != null:
		if is_instance_valid(host):
			n.global_position = (host as Vehicle).to_global(p["local"])
			p["pos"] = n.global_position
		else:
			p["stuck_to"] = null
	var lamp := n.get_node_or_null("Lamp") as Node3D
	if lamp:
		lamp.visible = fmod(float(p["t"]), 1.0) < 0.15
	if p["kind"] == "mine":
		p["armed"] = float(p["armed"]) + delta
		if float(p["armed"]) < 2.0:
			return
		var pos: Vector3 = p["pos"]
		var trig := false
		for v in get_tree().get_nodes_in_group("vehicles"):
			if (v as Node3D).global_position.distance_to(pos) < 3.0 and (v as Vehicle).linear_velocity.length() + absf((v as Vehicle).traffic_speed) > 0.5:
				trig = true
				break
		if not trig:
			var ped := world.peds.nearest_ped(pos, 1.6)
			if ped != null:
				trig = true
		if not trig and world.player.global_position.distance_to(pos) < 1.2 and float(p["armed"]) > 6.0:
			trig = true
		if trig:
			Audio.play_at("detonator", pos, 0.0)
			_finish(p)
			p["boom"] = true

## blow up every C4 charge of this owner; returns how many went off
func detonate_all(owner: Node) -> int:
	var n := 0
	for i in range(list.size() - 1, -1, -1):
		var p: Dictionary = list[i]
		if p["kind"] == "c4" and p["owner"] == owner:
			_finish(p)
			list.remove_at(i)
			n += 1
	return n

func _finish(p: Dictionary) -> void:
	var pos: Vector3 = p["pos"]
	var ow: Node = p["owner"]
	match String(p["kind"]):
		"rocket":
			world.explode(pos, 9.0, 340.0, ow)
		"grenade_l":
			world.explode(pos, 7.5, 260.0, ow)
		"grenade":
			world.explode(pos, 8.0, 280.0, ow)
		"c4":
			world.explode(pos, 10.0, 420.0, ow)
		"mine":
			world.explode(pos, 7.0, 380.0, ow)
		"molotov":
			_fire_at(pos, ow)
		"smoke":
			_smoke_at(pos)
		"flash":
			_flash_at(pos, ow)
	if is_instance_valid(p["node"]):
		(p["node"] as Node3D).queue_free()

# ------------------------------------------------------------------ molotov fire
func _fire_at(pos: Vector3, ow: Node) -> void:
	Audio.play_at("glass_break", pos, 0.0)
	var root := Node3D.new()
	add_child(root)
	root.global_position = pos
	var g := _emitter(Color(1.0, 0.5, 0.12, 0.95), 70, 0.9, 2.2, 1.1, true)
	(g.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	(g.process_material as ParticleProcessMaterial).emission_sphere_radius = 2.6
	root.add_child(g)
	var sm := _emitter(Color(0.15, 0.13, 0.12, 0.6), 24, 2.5, 2.0, 2.0, false)
	sm.position.y = 1.2
	root.add_child(sm)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 3.0
	light.omni_range = 9.0
	light.position.y = 1.0
	root.add_child(light)
	fires.append({"pos": pos, "t": 9.0, "node": root, "tick": 0.0, "owner": ow})
	if ow == world.player:
		world.report_crime("explosion", pos, 0.8)

func _update_fires(delta: float) -> void:
	for i in range(fires.size() - 1, -1, -1):
		var f: Dictionary = fires[i]
		f["t"] = float(f["t"]) - delta
		f["tick"] = float(f["tick"]) - delta
		if float(f["t"]) <= 0.0:
			if is_instance_valid(f["node"]):
				(f["node"] as Node3D).queue_free()
			fires.remove_at(i)
			continue
		if float(f["tick"]) > 0.0:
			continue
		f["tick"] = 0.5
		var pos: Vector3 = f["pos"]
		var by_pl: bool = f["owner"] == world.player
		for pd in get_tree().get_nodes_in_group("peds"):
			var ped := pd as Ped
			if ped.is_alive() and ped.global_position.distance_to(pos) < 3.2:
				ped.take_hit(22.0, pos, by_pl)
				if ped.is_alive() and ped.state != Ped.S.FLEE:
					ped.state = Ped.S.FLEE
					ped.threat = pos
					ped.timer = 8.0
		if world.player.global_position.distance_to(pos) < 2.8 and world.player.vehicle == null:
			world.player.take_damage(9.0, null)
		for v in get_tree().get_nodes_in_group("vehicles"):
			if (v as Node3D).global_position.distance_to(pos) < 3.5:
				(v as Vehicle).damage(45.0, "fire")

# ------------------------------------------------------------------ smoke & flash
func _smoke_at(pos: Vector3) -> void:
	Audio.play_at("skid", pos, -10.0, 0.6)
	var g := _emitter(Color(0.78, 0.78, 0.76, 0.55), 90, 6.0, 1.6, 5.0, false)
	var pm := g.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 2.0
	pm.gravity = Vector3(0, 0.25, 0)
	add_child(g)
	g.global_position = pos + Vector3(0, 0.5, 0)
	smokes.append({"node": g, "t": 16.0})
	world.peds.alarm(pos, 18.0, 0.3, true)

func _update_smokes(delta: float) -> void:
	for i in range(smokes.size() - 1, -1, -1):
		var s: Dictionary = smokes[i]
		s["t"] = float(s["t"]) - delta
		var g: GPUParticles3D = s["node"]
		if float(s["t"]) < 6.0 and is_instance_valid(g):
			g.emitting = false
		if float(s["t"]) <= 0.0:
			if is_instance_valid(g):
				g.queue_free()
			smokes.remove_at(i)

## does a smoke cloud hide this point (police lose sight of the player inside one)
func in_smoke(p: Vector3) -> bool:
	for s in smokes:
		var g: GPUParticles3D = s["node"]
		if is_instance_valid(g) and float(s["t"]) > 3.0 and g.global_position.distance_to(p) < 7.0:
			return true
	return false

func _flash_at(pos: Vector3, ow: Node) -> void:
	Audio.play_at("explosion", pos, -2.0, 1.8, 300.0)
	Effects._burst(get_tree(), pos + Vector3(0, 0.5, 0), Color(1, 1, 0.95), 40, 0.25, 9.0, 0.5, true)
	var light := OmniLight3D.new()
	light.light_energy = 16.0
	light.omni_range = 22.0
	add_child(light)
	light.global_position = pos + Vector3(0, 1.0, 0)
	get_tree().create_timer(0.12).timeout.connect(light.queue_free)
	for pd in get_tree().get_nodes_in_group("peds"):
		var ped := pd as Ped
		if ped.is_alive() and ped.global_position.distance_to(pos) < 14.0:
			ped.state = Ped.S.COWER
			ped.timer = 6.0
			ped.play("cower")
	var pl := world.player
	if pl.global_position.distance_to(pos) < 10.0 and ow != pl:
		world.hud.fade(0.85, 0.05)
		get_tree().create_timer(0.4).timeout.connect(func() -> void: world.hud.fade(0.0, 1.5))

# ------------------------------------------------------------------ visuals
func _emitter(c: Color, amount: int, life: float, speed: float, size: float, emissive: bool) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = amount
	g.lifetime = life
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 25.0
	pm.initial_velocity_min = speed * 0.5
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, 1.2, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	pm.color = c
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_tex()
	if emissive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	g.draw_pass_1 = q
	g.visibility_aabb = AABB(Vector3(-15, -5, -15), Vector3(30, 30, 30))
	return g

static var _soft: GradientTexture2D
## round soft puff for smoke and flames
static func _soft_tex() -> Texture2D:
	if _soft == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		_soft = GradientTexture2D.new()
		_soft.gradient = gr
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 64
		_soft.height = 64
	return _soft

func _trail() -> GPUParticles3D:
	var g := _emitter(Color(0.85, 0.85, 0.82, 0.5), 60, 1.2, 0.6, 0.9, false)
	(g.process_material as ParticleProcessMaterial).gravity = Vector3(0, 0.4, 0)
	g.local_coords = false
	g.position = Vector3(0, 0, 0.5)
	return g

func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var mb := MeshBuilder.new()
	match kind:
		"rocket":
			mb.col = Color(0.3, 0.33, 0.25)
			mb.add_cylinder(Vector3(0, 0, 0.35), Vector3(0, 0, -0.25), 0.045, 0.045, 8)
			mb.add_cylinder(Vector3(0, 0, -0.25), Vector3(0, 0, -0.45), 0.06, 0.01, 8)
			mb.col = Color(1.0, 0.7, 0.3, 0.0)
			mb.add_cylinder(Vector3(0, 0, 0.35), Vector3(0, 0, 0.5), 0.05, 0.02, 6)
		"grenade", "grenade_l":
			mb.col = Color(0.25, 0.3, 0.18)
			mb.add_sphere(Vector3.ZERO, Vector3(0.05, 0.06, 0.05), 8, 5)
		"molotov":
			mb.col = Color(0.35, 0.5, 0.25)
			mb.add_cylinder(Vector3(0, -0.06, 0), Vector3(0, 0.12, 0), 0.04, 0.02, 8)
			mb.col = Color(1.0, 0.6, 0.2, 0.0)
			mb.add_box(Vector3(-0.015, 0.12, -0.015), Vector3(0.015, 0.18, 0.015))
		"smoke", "flash":
			mb.col = Color(0.35, 0.37, 0.4) if kind == "smoke" else Color(0.2, 0.22, 0.25)
			mb.add_cylinder(Vector3(0, -0.06, 0), Vector3(0, 0.06, 0), 0.033, 0.033, 8)
		"c4":
			mb.col = Color(0.72, 0.68, 0.55)
			mb.add_box(Vector3(-0.08, 0.0, -0.11), Vector3(0.08, 0.05, 0.11))
			mb.col = Color(0.1, 0.1, 0.1)
			mb.add_box(Vector3(-0.035, 0.05, -0.035), Vector3(0.035, 0.07, 0.035))
		"mine":
			mb.col = Color(0.25, 0.3, 0.2)
			mb.add_cylinder(Vector3(0, 0.0, 0), Vector3(0, 0.06, 0), 0.16, 0.14, 12)
			mb.col = Color(0.15, 0.15, 0.15)
			mb.add_cylinder(Vector3(0, 0.06, 0), Vector3(0, 0.08, 0), 0.04, 0.04, 8)
		"lamp":
			mb.col = Color(1.0, 0.1, 0.05, 0.0)
			mb.add_sphere(Vector3.ZERO, Vector3(0.025, 0.025, 0.025), 6, 3)
	var m := mb.commit(null, Mats.get_mat("prop"))
	_meshes[kind] = m
	return m
