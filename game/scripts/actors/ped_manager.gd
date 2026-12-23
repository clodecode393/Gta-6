class_name PedManager
extends Node3D
## Population of pedestrians around the player with daily schedule, weather reactions and LOD-based ticking.

var gen: WorldGen
var peds: Array[Ped] = []
var pool: Array[Ped] = []
var center := Vector3.ZERO
var _spawn_t := 0.0
var _frame := 0
var _rng := RandomNumberGenerator.new()
var player: Player
var bubbles: Array = []
var raining := false

func setup(g: WorldGen) -> void:
	gen = g
	_rng.randomize()
	add_to_group("ped_manager")

func max_peds() -> int:
	var sched := CityLife.crowd(WorldGen.district_at(center.x, center.z))
	if raining:
		sched *= 0.65
	return int(Settings.ped_count() * sched)

func radius() -> float:
	return 95.0 + Settings.ped_count() * 0.8

func _get_ped() -> Ped:
	var p: Ped
	if pool.is_empty():
		p = Ped.new()
		p.gen = gen
		p.mgr = self
		add_child(p)
	else:
		p = pool.pop_back()
		p.visible = true
		p.process_mode = Node.PROCESS_MODE_INHERIT
	peds.append(p)
	return p

## gives a ped that was put somewhere outside the normal flow (out of the metro, a station, after a
## scene) the sidewalk ring of the block it stands by, so that it can walk on like everyone else; false
## when there is no block close by
func adopt_sidewalk(p: Ped, near: Vector3) -> bool:
	var best: Dictionary = {}
	var bd := 1e9
	var k0 := Vector2i(floori(near.x / WorldGen.GRID), floori(near.z / WorldGen.GRID))
	var n2 := Vector2(near.x, near.z)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var key := k0 + Vector2i(dx, dz)
			if not gen.cells.has(key):
				continue
			var c: Dictionary = gen.cells[key]
			if not c.has("slab"):
				continue
			var r: Rect2 = (c["slab"] as Rect2).grow(-1.8)
			var dd := Vector2(clampf(n2.x, r.position.x, r.end.x), clampf(n2.y, r.position.y, r.end.y)).distance_to(n2)
			if r.has_point(n2):
				dd = minf(minf(n2.x - r.position.x, r.end.x - n2.x), minf(n2.y - r.position.y, r.end.y - n2.y))
			if dd < bd:
				bd = dd
				best = c
	if best.is_empty() or bd > 25.0:
		return false
	p.cell = best
	p.rect = (best["slab"] as Rect2).grow(-1.8)
	p.dir = 1.0 if _rng.randf() < 0.5 else -1.0
	p.speed = _rng.randf_range(1.0, 1.5)
	var per := p.perimeter()
	var bt := 0.0
	var bdd := 1e9
	for k in 64:
		var tt := per * k / 64.0
		var d2 := p.walk_point(tt).distance_squared_to(near)
		if d2 < bdd:
			bdd = d2
			bt = tt
	p.t = bt
	return true

## a ped inside an interior: the ped manager is switched off there (nothing walks or thinks), but the
## people inside should still move — sit, talk, look at their phones — so their animation keeps running
func animate_inside(p: Ped) -> void:
	p.process_mode = Node.PROCESS_MODE_PAUSABLE
	p.body.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	p.body.set_lod(0)

func recycle(p: Ped) -> void:
	if not peds.has(p):
		return
	peds.erase(p)
	if is_instance_valid(p.partner):
		p.partner.partner = null
	p.partner = null
	p.mission_tag = ""
	p.cop = false
	p.armed = false
	p.collision_layer = 0
	p.visible = false
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.global_position = Vector3(0, -2000, 0)
	pool.append(p)

func _physics_process(delta: float) -> void:
	_frame += 1
	player = get_tree().get_first_node_in_group("player") as Player
	if player:
		center = player.global_position
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 0.3
		var civ := 0
		for p in peds:
			if not p.cop and p.mission_tag == "":
				civ += 1
		if civ < max_peds():
			_spawn_one()
		_despawn_far()
	var near_r2 := 60.0 * 60.0
	for i in range(peds.size() - 1, -1, -1):
		if i >= peds.size():
			continue
		var p := peds[i]
		if p.cop:
			continue
		var d2 := p.global_position.distance_squared_to(center)
		p.body.set_lod(0 if d2 < 24.0 * 24.0 else 1)
		if d2 < near_r2 or p.state in [Ped.S.KNOCKED, Ped.S.FLEE, Ped.S.FIGHT]:
			p.body.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
			p.tick(delta, player)
		else:
			p._dt_acc += delta
			if (_frame + i) % 4 == 0:
				p.body.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				p.body.anim.advance(p._dt_acc)
				p.tick(p._dt_acc, player)
				p._dt_acc = 0.0
	_vehicle_hits()
	_player_bumps()
	_update_bubbles(delta)

func _spawn_one() -> void:
	var R := radius()
	for attempt in 6:
		var ang := _rng.randf() * TAU
		var dist := _rng.randf_range(35.0, R)
		var pos := center + Vector3(cos(ang), 0, sin(ang)) * dist
		var cam := get_viewport().get_camera_3d()
		if cam and dist < 60.0 and (pos - cam.global_position).normalized().dot(-cam.global_basis.z) > 0.5:
			continue
		var d := WorldGen.district_at(pos.x, pos.z)
		# beach walkers
		if d == WorldGen.D.BEACH and Game.time_hours > 7.0 and Game.time_hours < 20.0 and not raining:
			var p0 := _get_ped()
			p0.setup(_beach_look())
			p0.cell = {}
			p0.state = Ped.S.BEACH
			p0.set_meta("bz0", pos.z)
			p0.set_meta("boff", _rng.randf_range(25.0, 110.0))
			p0.t = 0.0
			p0.dir = 1.0 if _rng.randf() < 0.5 else -1.0
			p0.speed = _rng.randf_range(0.9, 1.4)
			var bx := WorldGen.coast_x(pos.z) - 60.0
			p0.global_position = Vector3(bx, gen.height_at(bx, pos.z), pos.z)   # (the height used to be taken at the spawn point, not here)
			p0.play("walk", p0.speed / 1.3)
			if _rng.randf() < 0.35:
				p0.state = Ped.S.IDLE
				p0.timer = 9999.0
				p0.play("sit_ground" if _rng.randf() < 0.35 else ("sunbathe" if _rng.randf() < 0.5 else "idle"))
			return
		if d >= WorldGen.D.ISLE_AURORA and d != WorldGen.D.ISLE_WILD and d != WorldGen.D.ISLE_PRIVATE and d != WorldGen.D.ISLE_FROST and d != WorldGen.D.ISLE_CORAL:
			if _isle_walker(pos):
				return
		var key := Vector2i(floori(pos.x / WorldGen.GRID), floori(pos.z / WorldGen.GRID))
		if not gen.cells.has(key):
			continue
		var cell: Dictionary = gen.cells[key]
		var dens := 1.0
		match int(cell["district"]):
			WorldGen.D.DOWNTOWN: dens = 1.3
			WorldGen.D.MIDTOWN, WorldGen.D.BUSINESS: dens = 1.1
			WorldGen.D.SUBURBS, WorldGen.D.HILLS: dens = 0.45
			WorldGen.D.PORT: dens = 0.4
			WorldGen.D.AURORA_CBD: dens = 1.3
			WorldGen.D.PALMA_TOWN: dens = 0.8
			WorldGen.D.FUEGO_TOWN: dens = 0.55
			WorldGen.D.NOVA_CITY: dens = 1.3 * OwnCity.crowd()
		if _rng.randf() > dens * 0.8:
			continue
		var p := _get_ped()
		p.setup(Humanoid.random_look(_rng, 0.5, int(cell["district"])))
		p.cell = cell
		p.rect = (cell["slab"] as Rect2).grow(-1.8)
		p.t = _rng.randf() * p.perimeter()
		p.dir = 1.0 if _rng.randf() < 0.5 else -1.0
		p.speed = _rng.randf_range(1.0, 1.5) * (1.5 if raining else 1.0)
		p.global_position = p.walk_point(p.t)
		p.state = Ped.S.WALK
		p.play("walk" if not raining else "run", p.speed / 1.3)
		if raining:
			p.set_umbrella(_rng.randf() < 0.5)
			if p.umbrella and p.umbrella.visible:
				p.speed = 1.3
				p.play("walk", 1.0)
		if (String(cell["kind"]) == "park" and _rng.randf() < 0.45) or _rng.randf() < 0.07:
			p.state = Ped.S.IDLE
			p.timer = _rng.randf_range(10.0, 40.0)
			p.play(["idle", "phone", "lean", "talk"][_rng.randi() % 4])
			if String(cell["kind"]) == "park":
				var b: Rect2 = cell["build"]
				var pp := Vector2(_rng.randf_range(b.position.x + 4, b.end.x - 4), _rng.randf_range(b.position.y + 4, b.end.y - 4))
				p.global_position = Vector3(pp.x, float(cell["y"]) + 0.15, pp.y)
				p.rotation.y = _rng.randf() * TAU
		elif _rng.randf() < 0.18 and peds.size() < max_peds() - 1:
			# a chatting pair
			var q := _get_ped()
			q.setup(Humanoid.random_look(_rng, 0.5, int(cell["district"])))
			q.cell = cell
			q.rect = p.rect
			q.t = p.t
			q.global_position = p.global_position + Vector3(1.0, 0, 0.3)
			p.partner = q
			q.partner = p
			for z in [p, q]:
				z.state = Ped.S.CHAT
				z.timer = _rng.randf_range(15.0, 45.0)
				z.play("talk")
		return

## somebody strolling or sunbathing on the beach of an island
func _isle_walker(pos: Vector3) -> bool:
	if Game.time_hours < 7.0 or Game.time_hours > 20.0 or raining:
		return false
	var s := Isles.at(pos.x, pos.z)
	var d := Isles.dist(s, pos.x, pos.z)
	var y := gen.height_at(pos.x, pos.z)
	if d < 6.0 or d > 70.0 or y < 0.5 or y > 4.6 or Isles.cleared(pos.x, pos.z) or gen.cells.has(Vector2i(floori(pos.x / WorldGen.GRID), floori(pos.z / WorldGen.GRID))):
		return false
	var p := _get_ped()
	p.setup(_beach_look())
	p.cell = {}
	p.global_position = Vector3(pos.x, y, pos.z)
	p.rotation.y = _rng.randf() * TAU
	if _rng.randf() < 0.55:
		p.state = Ped.S.IDLE
		p.timer = 9999.0
		p.play(["sunbathe", "sit_ground", "sunbathe", "idle"][_rng.randi() % 4])
		return true
	p.set_meta("isle", s)
	p.set_meta("boff", d)
	p.t = 0.0
	p.dir = 1.0 if _rng.randf() < 0.5 else -1.0
	p.speed = _rng.randf_range(0.9, 1.4)
	p.state = Ped.S.BEACH
	p.play("walk", p.speed / 1.3)
	return true

func _beach_look() -> Dictionary:
	var l := Humanoid.random_look(_rng)
	l["sleeves"] = 0
	l["legs"] = 0
	l["shoes"] = l["skin"]
	if _rng.randf() < 0.5:
		l["shirt"] = l["skin"]
	return l

func _despawn_far() -> void:
	var R := radius() + 25.0
	for i in range(peds.size() - 1, -1, -1):
		var p := peds[i]
		if p.cop or p.mission_tag != "":
			continue
		if p.global_position.distance_to(center) > R:
			recycle(p)

var traffic_hits: Array = []      # who was run over by the traffic (the tests look at it)

func _vehicle_hits() -> void:
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Vehicle
		var vel := v.linear_velocity if v.mode != Vehicle.Mode.TRAFFIC else -v.global_basis.z * v.speed
		var sp := vel.length()
		if sp < 4.5 or v.global_position.distance_squared_to(center) > 120.0 * 120.0:
			continue
		var sz: Vector3 = v.data["size"]
		for p in peds:
			if p.state == Ped.S.DEAD or p.state == Ped.S.KNOCKED:
				continue
			if p.global_position.distance_squared_to(v.global_position) > 64.0:
				continue
			var lp := v.to_local(p.global_position + Vector3(0, 0.9, 0))
			if absf(lp.x) < sz.x * 0.5 + 0.3 and absf(lp.z) < sz.z * 0.5 + 0.3 and lp.y < sz.y + 1.2:
				var by_player := v.driver != null
				if v.mode == Vehicle.Mode.TRAFFIC:
					traffic_hits.append([p.state, p.mission_tag, sp, p.global_position, v.model_id])
				p.knock(vel, by_player)
				if by_player:
					GameWorld.instance.report_crime("hit_pedestrian", p.global_position, 0.5)
				v.linear_velocity *= 0.97 if v.mode != Vehicle.Mode.TRAFFIC else 1.0

func _player_bumps() -> void:
	if player == null or player.vehicle != null:
		return
	var pv := Vector2(player.velocity.x, player.velocity.z).length()
	for p in peds:
		if p.state in [Ped.S.WALK, Ped.S.IDLE, Ped.S.CHAT, Ped.S.WAIT_CROSS] and p.global_position.distance_squared_to(player.global_position) < 0.7:
			if pv > 3.0:
				p.body.play("hit", 0.05)
				p.body.anim.seek(0.0)
				p.body.current = "hit"
				var txt := p.bark("bump")
				if txt != "":
					show_bubble(p, txt)
			# step aside
			var away := (p.global_position - player.global_position)
			away.y = 0
			p.global_position += away.normalized() * 0.05

## crime/threat event: nearby peds react (flee, cower, call police)
func alarm(pos: Vector3, radius: float, severity: float, by_player := true) -> void:
	for p in peds:
		if p.cop or p.state in [Ped.S.DEAD, Ped.S.KNOCKED, Ped.S.FIGHT] or p.mission_tag == "station":
			continue
		var d := p.global_position.distance_to(pos)
		if d > radius:
			continue
		p.threat = pos
		var r := _rng.randf()
		if r < 0.25:
			p.state = Ped.S.COWER
			p.timer = _rng.randf_range(3.0, 7.0)
		elif r < 0.25 + 0.2 * severity and not p.crime_reported:
			p.crime_reported = true
			p.state = Ped.S.CALL
			p.timer = 4.0
			p.play("phone")
		else:
			p.state = Ped.S.FLEE
			p.timer = _rng.randf_range(8.0, 16.0)
		if _rng.randf() < 0.35:
			var txt := p.bark("scared")
			if txt != "" and d < 30.0:
				show_bubble(p, txt)

func on_police_called(p: Ped, at: Vector3) -> void:
	if GameWorld.instance:
		GameWorld.instance.police.civilian_report(at)

func on_ped_died(p: Ped, by_player: bool) -> void:
	if by_player and GameWorld.instance:
		GameWorld.instance.report_crime("murder" if not p.cop else "cop_murder", p.global_position, 0.8)
		GameWorld.instance.on_ped_killed(p)

func nearest_ped(pos: Vector3, radius: float, alive_only := true) -> Ped:
	var best: Ped = null
	var bd := radius * radius
	for p in peds:
		if alive_only and not p.is_alive():
			continue
		var d := p.global_position.distance_squared_to(pos)
		if d < bd:
			bd = d
			best = p
	return best

func talk_to(p: Ped, line := "") -> String:
	p.state = Ped.S.TALK
	p.timer = 4.0
	p.play("talk")
	if line != "":
		p.bark("greet")
		return line
	var cat := "greet"
	if Game.wanted > 0 or (player and Game.current_weapon != "fists" and player.aiming):
		cat = "scared"
	elif Game.weather in ["rain", "heavy_rain", "storm"]:
		cat = "rain" if _rng.randf() < 0.5 else "greet"
	var txt := p.bark(cat)
	if txt == "":
		txt = "..."
	show_bubble(p, txt)
	return txt

func on_aimed_at(p: Ped) -> void:
	if p.state in [Ped.S.WALK, Ped.S.IDLE, Ped.S.CHAT, Ped.S.TALK, Ped.S.WAIT_CROSS] and not p.cop:
		p.state = Ped.S.HANDS_UP if _rng.randf() < 0.6 else Ped.S.FLEE
		p.timer = _rng.randf_range(3.0, 6.0)
		p.threat = player.global_position if player else p.global_position
		show_bubble(p, p.bark("scared"))

func show_bubble(p: Ped, txt: String) -> void:
	if txt == "":
		return
	var l := Label3D.new()
	l.text = txt
	l.font_size = 40
	l.pixel_size = 0.006
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = Color(1, 1, 0.9)
	l.position = Vector3(0, 2.1, 0)
	p.add_child(l)
	bubbles.append([l, 3.0])

func _update_bubbles(delta: float) -> void:
	for i in range(bubbles.size() - 1, -1, -1):
		var b: Array = bubbles[i]
		b[1] = float(b[1]) - delta
		var l: Label3D = b[0]
		if float(b[1]) <= 0.0 or not is_instance_valid(l):
			if is_instance_valid(l):
				l.queue_free()
			bubbles.remove_at(i)

## spawn a scripted NPC (missions, carjack victims)
func spawn_npc(pos: Vector3, look: Dictionary, tag := "") -> Ped:
	var p := _get_ped()
	p.setup(look)
	p.cell = {}
	p.global_position = pos
	p.mission_tag = tag
	p.state = Ped.S.IDLE
	p.timer = 1e9
	p.play("idle")
	return p
