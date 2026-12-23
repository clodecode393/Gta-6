class_name HallWorld
extends Node3D
## A building of the player's that stands at one place of the map and has a hall inside (the hall lies far off the map like
## all rooms): puts the building up when the player is near, takes him in and out, builds the hall anew when something in it
## has changed. ExpoWorld and others fill in what it looks like.

var world: GameWorld
var out := {}                                    # {node, col, sig} the building
var root: Node3D
var col: StaticCollider
var kit: BuildKit
var _t := 0.0
var _sig := ""
var leaves: Array = []

func setup(w: GameWorld) -> void:
	world = w

func _exit_tree() -> void:
	_drop_site()
	_free_room()

# ------------------------------------------------------------------ to be filled in
func key() -> String:
	return "hall"

## middle of the building on the ground
func site() -> Vector3:
	return Vector3.ZERO

func origin() -> Vector3:
	return Vector3(9000, 1200, 9000)

## half of the ground it covers (x, z)
func size() -> Vector2:
	return Vector2(24, 20)

func site_sig() -> String:
	return ""

func make_site(_k: BuildKit) -> void:
	pass

func room_sig() -> String:
	return ""

func make_room(_k: BuildKit, _npcs: Array) -> void:
	pass

## after the hall has been put together: things that move
func alive(_n: Node3D) -> void:
	pass

func room_prompt(_q: Vector3) -> Dictionary:
	return {}

## [place in the hall, looking which way]
func entry() -> Array:
	return [Vector3(0, 0.15, 0), 0.0]

## [place outside, looking which way]
func door() -> Array:
	return [site(), 0.0]

func busy_now() -> bool:
	return false

## the building is being looked at from afar
func keep_site() -> bool:
	return false

func work(_delta: float) -> void:
	pass

func left() -> void:
	pass

# ------------------------------------------------------------------ the same for all of them
func inside() -> bool:
	return root != null and is_instance_valid(root)

func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	if inside():
		work(delta)
	if not leaves.is_empty() and world.interactions.inside == null:
		_doors(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if world.interactions.inside != null:
		if inside() and room_sig() != _sig and not busy_now() and not world.interactions.busy():
			_again()
		return
	var d := world.player.global_position.distance_to(site())
	if d < 420.0:
		var sig := site_sig()
		if out.is_empty() or String(out["sig"]) != sig:
			_drop_site()
			_make_site(sig)
	elif d > 480.0 and not keep_site():
		_drop_site()

func _drop_site() -> void:
	if out.is_empty():
		return
	if world.life != null:
		for id: String in out["points"]:
			world.life.remove_point(id)
	(out["col"] as StaticCollider).free_all()
	if world.builder != null:
		world.builder.colliders.erase(out["col"])
	if is_instance_valid(out["node"]):
		(out["node"] as Node).queue_free()
	out = {}
	leaves = []

func _make_site(sig: String) -> void:
	var cl := world.builder.new_collider(self)
	var c := site()
	var h := size()
	var y := -99.0
	for x: float in [-h.x, 0.0, h.x]:
		for z: float in [-h.y, 0.0, h.y]:
			y = maxf(y, world.gen.height_at(c.x + x, c.z + z))
	var k := BuildKit.new(Transform3D(Basis(), Vector3(c.x, y + 0.05, c.z)), cl)
	out = {"node": null, "col": cl, "sig": sig, "points": []}
	make_site(k)
	var n := k.finish()
	n.transform = k.xf
	add_child(n)
	for l: OmniLight3D in k.lamps:
		l.visible = true
	out["node"] = n
	leaves = k.doors

## leaves of doors and gates slide aside for whoever comes near
func _doors(delta: float) -> void:
	var p := world.player.global_position
	for d: Dictionary in leaves:
		var n: Node3D = d["node"]
		if is_instance_valid(n):
			n.position = n.position.move_toward(d["open"] if p.distance_to(d["at"]) < float(d["r"]) + absf(world.player.vehicle.speed if world.player.vehicle != null else 0.0) * 0.8 else d["shut"], delta * 4.5)

## a place outside with an action (in the frame of the building)
func spot(k: BuildKit, id: String, p: Vector3, r: float, txt: Variant, act: Callable) -> void:
	var full := key() + "_" + id
	(out["points"] as Array).append(full)
	world.life.add_point(full, k.xf * p, r, txt, act)

func go() -> void:
	var it := world.interactions
	if it.busy() or world.player.dead or world.respawning:
		return
	it.set_busy(true)
	Audio.play("door_open", -6.0)
	await world.hud.fade(1.0, 0.3)
	if not world.respawning and not world.player.dead:
		if it.inside != null:          # (from one room of the house into another)
			it.leave_interior(true)
		_free_room()
		var npcs := []
		_build(npcs)
		var d := door()
		it._return_pos = d[0]
		it._return_yaw = d[1]
		it.inside = null
		var e := entry()
		it._go_in({"root": root, "spawn": origin() + (e[0] as Vector3), "npcs": npcs, "points": [], "type": "parking", "prompt": func(p: Vector3) -> Dictionary: return room_prompt(p - origin()), "on_leave": _free_room,
			"poi": world.gen.poi_by_id["port_" + OwnCity.ID]}, "parking")
		world.player.yaw = float(e[1])
		world.player.rotation.y = float(e[1])
	await world.hud.fade(0.0, 0.35)
	it.set_busy(false)

func leave() -> void:
	world.interactions.leave_interior()

func _build(npcs: Array) -> void:
	_sig = room_sig()
	col = world.builder.new_collider(self)
	kit = BuildKit.new(Transform3D(Basis(), origin()), col)
	kit.indoor = true
	make_room(kit, npcs)
	root = kit.finish()
	root.position = origin()
	for lm: OmniLight3D in kit.lamps:
		lm.visible = true
	alive(root)

func _again() -> void:
	var old := root
	var c := col
	left()
	_build([])
	if is_instance_valid(old) and old.get_parent() != null:
		old.get_parent().add_child(root)
	world.interactions.inside["root"] = root
	if is_instance_valid(old):
		old.queue_free()
	if c != null:
		c.free_all()
		world.builder.colliders.erase(c)

func _free_room() -> void:
	left()
	if col != null:
		col.free_all()
		if world != null and world.builder != null:
			world.builder.colliders.erase(col)
	col = null
	kit = null
	if root != null and is_instance_valid(root):
		root.queue_free()
	root = null

## walls, floor, ceiling and lamps of a plain hall
func shell(k: BuildKit, l: float, b: float, h: float, floor_c: Color, wall_c: Color, light: Color, power := 1.4, ceil_c := Color(0.25, 0.27, 0.32)) -> void:
	k.box(Vector3(-l, -0.3, -b), Vector3(l, 0.0, b), floor_c)
	k.box(Vector3(-l, h, -b), Vector3(l, h + 0.3, b), ceil_c, false)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(-l, 0, minf(s * b, s * (b + 0.4))), Vector3(l, h, maxf(s * b, s * (b + 0.4))), wall_c)
		k.box(Vector3(minf(s * l, s * (l + 0.4)), 0, -b), Vector3(maxf(s * l, s * (l + 0.4)), h, b), wall_c)
	var nx := maxi(int(l * 2.0 / 20.0), 1)
	for i in nx:
		var x := -l + (i + 0.5) * l * 2.0 / nx
		k.lamp(Vector3(x, h - 1.6, 0), maxf(b * 1.3, 18.0), power, light)
		for z: float in [-b * 0.55, 0.0, b * 0.55]:
			k.glow(Vector3(x - 2.5, h - 0.12, z - 0.25), Vector3(x + 2.5, h - 0.04, z + 0.25), light)
