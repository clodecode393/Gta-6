class_name Gunmen
extends Node
## Armed enemies of the story missions (the «Ла Сомбра» gang). They stand guard until alerted (a shot
## hits one of them, the player comes close, alert() from the mission), then advance on the player and
## shoot. The hit chance falls with distance and with the player's speed; a player in a car is hit
## through the car. The guns they hold are taken off again when they are released (peds are pooled).

const RANGE := 48.0            # they open fire this close
const KEEP := 13.0             # and stop advancing this close

var world: GameWorld
var list: Array[Ped] = []
var alerted := false
var notice := 28.0             # a guard notices the player this close
var dmg_mult := 1.0
var _rng := RandomNumberGenerator.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _mission: Mission

func _init(w: GameWorld, m: Mission) -> void:
	world = w
	_mission = m
	name = "Gunmen"
	_rng.randomize()
	_ray.collision_mask = Layers.WORLD | Layers.PROP | Layers.VEHICLE

static func gang_look(rng: RandomNumberGenerator) -> Dictionary:
	var l := Humanoid.random_look(rng, 0.15)
	l["shirt"] = [Color(0.06, 0.06, 0.07), Color(0.3, 0.04, 0.05), Color(0.13, 0.13, 0.15), Color(0.2, 0.2, 0.22)][rng.randi() % 4]
	l["pants"] = [Color(0.07, 0.07, 0.09), Color(0.16, 0.14, 0.12)][rng.randi() % 2]
	l["shoes"] = Color(0.05, 0.05, 0.05)
	l["hat"] = rng.randf() < 0.55
	l["hat_color"] = Color(0.55, 0.04, 0.05)
	l["sleeves"] = 2 if rng.randf() < 0.6 else 1
	l["legs"] = 1
	return l

## one gunman standing at `pos` (on the ground there unless `snap` is off) with a weapon from Weapons.DATA
func add(pos: Vector3, weapon := "smg", look := {}, snap := true) -> Ped:
	if snap:
		pos.y = world.gen.height_at(pos.x, pos.z) + 0.05
	var p := _mission.spawn_npc(pos, look if not look.is_empty() else gang_look(_rng))
	p.set_meta("gunman", weapon)
	p.armed = true
	p.state = Ped.S.COP_CHASE      # an inert state for non-police peds: this node drives them
	p.play("idle")
	p.speed = 3.8
	p.fire_cd = _rng.randf_range(0.4, 1.6)
	var ba := BoneAttachment3D.new()
	ba.bone_name = "hand_r"
	p.body.skeleton.add_child(ba)
	var gun := MeshInstance3D.new()
	gun.mesh = Weapons.mesh(weapon)
	gun.position = Vector3(0, -0.08, -0.02)
	gun.rotation = Vector3(-PI * 0.5, 0, 0)
	ba.add_child(gun)
	p.set_meta("gun_ba", ba)
	list.append(p)
	return p

func alert() -> void:
	if alerted:
		return
	alerted = true
	for p in list:
		if is_instance_valid(p) and p.is_alive():
			var txt := p.bark("angry")
			if txt != "":
				world.peds.show_bubble(p, txt)
			break

func alive() -> int:
	var n := 0
	for p in list:
		if _valid(p) and p.is_alive():
			n += 1
	return n

func nearest(to: Vector3) -> Ped:
	var best: Ped = null
	var bd := 1e9
	for p in list:
		if _valid(p) and p.is_alive():
			var d := p.global_position.distance_to(to)
			if d < bd:
				bd = d
				best = p
	return best

## red dots on the minimap for the living
func markers() -> Array:
	var out := []
	for p in list:
		if _valid(p) and p.is_alive():
			out.append([p.global_position, Color(1.0, 0.2, 0.2), "•", "Враг"])
	return out

func kill_all() -> void:
	for p in list:
		if _valid(p) and p.is_alive():
			p.take_hit(999.0, world.player.global_position, true)

func _valid(p: Ped) -> bool:
	return is_instance_valid(p) and p.has_meta("gunman") and world.peds.peds.has(p)

## the guns come off and the peds go back to being ordinary pooled peds
func release(p: Ped) -> void:
	if not is_instance_valid(p):
		return
	if p.has_meta("gun_ba"):
		var ba: Node = p.get_meta("gun_ba")
		if is_instance_valid(ba):
			ba.queue_free()
		p.remove_meta("gun_ba")
	if p.has_meta("gunman"):
		p.remove_meta("gunman")
	p.armed = false

func release_all() -> void:
	for p in list:
		release(p)
	list.clear()

func _physics_process(dt: float) -> void:
	var pl := world.player
	if pl == null:
		return
	for i in range(list.size() - 1, -1, -1):
		var p := list[i]
		if not is_instance_valid(p):
			list.remove_at(i)
			continue
		if not world.peds.peds.has(p):
			# a dead one was taken away (and may come back as somebody else): let go of it
			release(p)
			_mission.spawned.erase(p)
			list.remove_at(i)
			continue
		if not p.is_alive():
			if not alerted:
				alert()          # one of them dropped (a sniper's one-shot): the rest are up at once
			continue
		if p.state == Ped.S.KNOCKED:
			continue
		p.state = Ped.S.COP_CHASE
		if pl.cutscene:          # nobody shoots while the scene plays
			p.play("idle")
			continue
		var d := p.global_position.distance_to(pl.global_position)
		if d > 1000.0 and world.interactions.inside != null:
			p.play("idle")       # the player has gone indoors: they wait here for him
			continue
		if not alerted:
			if d < notice or p.health < 100.0:
				alert()
			else:
				if p.body.current != "idle":
					p.play("idle")
				continue
		p.fire_cd -= dt
		if pl.dead:
			p.play("idle")
			continue
		var flank := float(p.get_meta("flank_t", 0.0))
		if flank > 0.0:
			p.set_meta("flank_t", flank - dt)
		if d < RANGE and flank <= 0.0:
			p._face(pl.global_position - p.global_position)
			p.play("aim")
			if p.fire_cd <= 0.0:
				_fire(p, d, pl)
			if d > KEEP:
				p.move_to(pl.global_position, 1.6, dt)
		elif d > KEEP * 0.6:
			p.play("run")
			p.move_to(pl.global_position, p.speed, dt)
		else:
			# close in but no line of fire: hold here, facing the player, and try again soon
			p._face(pl.global_position - p.global_position)
			p.play("aim")
			p.set_meta("flank_t", 0.0)

func _fire(p: Ped, d: float, pl: Player) -> void:
	var wid := String(p.get_meta("gunman", "smg"))
	var wd: Dictionary = Weapons.DATA.get(wid, Weapons.DATA["pistol"])
	p.fire_cd = _rng.randf_range(0.6, 1.1) if wd.get("auto", false) else _rng.randf_range(1.0, 1.7)
	var eye := p.global_position + Vector3(0, 1.45, 0)
	Audio.play_at(String(wd.get("sound", "gun_pistol")), eye, -2.0)
	Effects.muzzle(p, Vector3(0.2, 1.35, -0.7))
	var tgt := pl.global_position + Vector3(0, 1.1, 0)
	_ray.from = eye
	_ray.to = tgt
	_ray.exclude = [pl.vehicle.get_rid()] if pl.vehicle else []
	if not world.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
		p.set_meta("flank_t", 1.6)      # no line of fire: move round for a moment
		return
	var moving := pl.velocity.length() if pl.vehicle == null else absf(pl.vehicle.speed)
	var chance := clampf(0.42 - d * 0.007 - moving * 0.02, 0.05, 0.42)
	if _rng.randf() < chance:
		if pl.vehicle:
			pl.vehicle.damage(12.0 * dmg_mult, "bullet")
			if _rng.randf() < 0.25:
				pl.take_damage(3.0 * dmg_mult, p)
		else:
			pl.take_damage(4.5 * dmg_mult, p)
	else:
		Audio.play_at("bullet_impact", pl.global_position + Vector3(_rng.randf_range(-2, 2), 0.4, _rng.randf_range(-2, 2)), -6.0)
