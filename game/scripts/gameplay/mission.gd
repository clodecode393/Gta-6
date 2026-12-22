class_name Mission
extends RefCounted
## Runtime context for one scripted mission. Helpers are awaitable and return false once the mission failed.

var id := ""
var title := ""
var mm: MissionManager
var world: GameWorld
var failed := false
var fail_reason := ""
var done := false
var spawned: Array = []
var markers: Array = []      # [pos, color, label, name]
var checks: Array[Callable] = []
var timer_left := -1.0
var target_node: Node3D = null
var cam: Camera3D
var skip := false
var flags := {}              # set by mission actions (interaction points of a mission: plant a charge, take the cash)
var data := {}               # mission state other code may read (QA auto-play hints)
var on_cleanup: Array[Callable] = []

func tree() -> SceneTree:
	return world.get_tree()

func player() -> Player:
	return world.player

func fail(reason: String) -> void:
	if done or failed:
		return
	failed = true
	fail_reason = reason

func frame() -> bool:
	await _next()
	return not failed

## the next frame of play. While the game is paused (Esc, the map) nothing goes on: dialogue used to run on behind
## the menu, and the target of a chase was "lost" while the player looked at the map
func _next() -> void:
	await tree().process_frame
	while not failed and tree().paused:
		await tree().process_frame

func wait(sec: float, skippable := false) -> bool:
	var t := 0.0
	while t < sec:
		await _next()
		if failed:
			return false
		if skippable and skip:
			skip = false
			Audio.stop_voice()
			return true
		t += world.get_process_delta_time()
	return true

func wait_until(cond: Callable, text := "", target := Vector3.INF, timeout := -1.0) -> bool:
	if text != "":
		world.hud.set_objective(text, target)
	var t := 0.0
	while not cond.call():
		await _next()
		if failed:
			return false
		t += world.get_process_delta_time()
		if timeout > 0.0 and t > timeout:
			return false
	return true

func say(line_id: String) -> bool:
	var lt := Audio.line_text(line_id)
	var dur := Audio.play_voice(line_id)
	if dur <= 0.0:
		dur = 1.5 + String(lt[1]).length() * 0.06
	world.hud.subtitle(lt[0], lt[1], lt[2], dur + 0.3)
	skip = false
	return await wait(dur + 0.35, player().cutscene)

func say_all(ids: Array) -> bool:
	for i in ids:
		if not await say(i):
			return false
	return true

## cinematic: letterbox, free camera framing `look` from `from`, plays lines, restores control
func cutscene(ids: Array, from: Vector3, look: Vector3) -> bool:
	var pl := player()
	pl.cutscene = true
	pl.input_enabled = false
	if pl.vehicle:
		pl.vehicle.throttle = 0.0
		pl.vehicle.brake = 1.0
	world.hud.letterbox_on(true)
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 4000.0
	world.add_child(cam)
	cam.global_position = from
	cam.look_at(look, Vector3.UP)
	cam.make_current()
	var tw := cam.create_tween()
	tw.tween_property(cam, "global_position", from + (look - from).normalized() * 2.0 + Vector3(0, 0.3, 0), 8.0)
	var ok := await say_all(ids)
	end_cutscene()
	return ok

func end_cutscene() -> void:
	if not is_instance_valid(world):
		return   # the player left for the main menu during the scene: nothing to give back
	var pl := player()
	if is_instance_valid(cam):
		cam.queue_free()
	pl.camera.make_current()
	pl.cutscene = false
	pl.input_enabled = not world.hud.menu_open() and not world.respawning
	world.hud.letterbox_on(false)
	world.hud.subtitle("", "", Color.WHITE, 0.0)

func goto(pos: Vector3, radius: float, text: String, need_vehicle := false, label := "●") -> bool:
	markers = [[pos, Color(1.0, 0.85, 0.2), label, text]]
	var ok := await wait_until(func() -> bool:
		var p := player()
		if need_vehicle and p.vehicle == null:
			var near := _nearest_free_vehicle()
			world.hud.set_objective("Сядьте в транспорт (F), затем: " + text, near.global_position if near else pos)
		else:
			world.hud.set_objective(text, pos)
		var at := p.global_position.distance_to(pos) < radius
		return at and (not need_vehicle or p.vehicle != null), "", pos)
	markers = []
	return ok

func _nearest_free_vehicle() -> Vehicle:
	var best: Vehicle = null
	var bd := 1e9
	for s in spawned:
		if s is Vehicle and is_instance_valid(s) and (s as Vehicle).health > 0.0:
			var d := (s as Vehicle).global_position.distance_to(player().global_position)
			if d < bd:
				bd = d
				best = s
	return best

func spawn_vehicle(model: String, pos: Vector3, yaw: float, color := Color(-1, 0, 0)) -> Vehicle:
	# the district may not be streamed in yet (missions spawn cars far from the player):
	# load its roads/collision first so the car rests on the real street, not on bare terrain
	world.builder.force_load(pos, 140.0)
	var v := world.spawner.spawn(model, pos, yaw, Vehicle.Mode.DRIVEN, color)
	v.set_meta("mission", id)
	v.brake = 1.0
	spawned.append(v)
	return v

func spawn_npc(pos: Vector3, look: Dictionary) -> Ped:
	var p := world.peds.spawn_npc(pos, look, "mission")
	spawned.append(p)
	return p

func road_near(p: Vector3, offset := 0.0) -> Array:
	var rp := world.gen.nearest_road_point(p)
	var pos: Vector3 = rp[2]
	var yaw := 0.0
	var e: int = rp[0]
	if e >= 0:
		var ed: Dictionary = world.gen.edges[e]
		var dir := world.gen.edge_dir(e, ed["a"])
		pos += Vector3(-dir.z, 0, dir.x) * (float(ed["width"]) * 0.25 + offset)
		yaw = atan2(-dir.x, -dir.z)
	pos.y = (world.builder.road_y(world.gen.edges[e], pos) if e >= 0 else world.gen.height_at(pos.x, pos.z)) + 0.7
	return [pos, yaw]

## like road_near, but on the lane and facing the direction of the route to `dest`,
## so an AI car starts off without a U-turn or a sharp turn at a junction
func road_toward(p: Vector3, dest: Vector3) -> Array:
	var rp := world.gen.nearest_road_point(p)
	var pos: Vector3 = rp[2]
	var e: int = rp[0]
	if e < 0:
		return road_near(p)
	var ed: Dictionary = world.gen.edges[e]
	var dir := world.gen.edge_dir(e, ed["a"])
	var path := world.gen.route(pos, dest)
	for q in path:
		var to := q - pos
		to.y = 0.0
		if to.length() > 10.0:
			if to.dot(dir) < 0.0:
				dir = -dir
			break
	# back from the junction ahead so the car has room to turn there
	pos += Vector3(-dir.z, 0, dir.x) * float(ed["width"]) * 0.25
	pos.y = world.builder.road_y(ed, pos) + 0.7
	return [pos, atan2(-dir.x, -dir.z)]

func poi_pos(id: String) -> Vector3:
	var p: Dictionary = world.gen.poi_by_id.get(id, {})
	return p.get("pos", player().global_position)

func poi_front(id: String, dist := 6.0) -> Vector3:
	var p: Dictionary = world.gen.poi_by_id.get(id, {})
	var f: Vector2 = p.get("face", Vector2(0, 1))
	return (p.get("pos", player().global_position) as Vector3) + Vector3(f.x, 0.2, f.y) * dist

## a mission interaction point inside the interior the player is in (or will enter): E there sets flags[name]
func add_point(it: Dictionary, pos: Vector3, text: String, name: String) -> Dictionary:
	var pt := {"pos": pos, "text": text, "action": "mission_" + name}
	(it["points"] as Array).append(pt)
	on_cleanup.append(func() -> void: (it["points"] as Array).erase(pt))
	return pt

func cleanup() -> void:
	for c in on_cleanup:
		if c.is_valid():
			c.call()
	on_cleanup.clear()
	for s in spawned:
		if not is_instance_valid(s):
			continue
		if s is Ped:
			world.peds.recycle(s)
		elif s is Vehicle:
			var v := s as Vehicle
			if v.driver == null:
				v.queue_free()
			else:
				v.remove_meta("mission")
				world.spawner.track_loose(v)
		elif s is Node:
			(s as Node).queue_free()
	spawned.clear()
	markers = []
	timer_left = -1.0
	world.hud.set_objective("")
