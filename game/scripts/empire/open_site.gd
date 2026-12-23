class_name OpenSite
extends Node3D
## A piece of open country that belongs to one of the player's companies (a resort on its island, a national park): it is put
## up while he is near, taken away when he leaves, built anew when something has changed; people stand about in it.

var world: GameWorld
var gen: WorldGen
var up := {}                     # {node, col, sig, points, spots}
var ride: RefCounted = null
var _t := 0.0

func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen

func _exit_tree() -> void:
	_drop()

# to be filled in
func key() -> String:
	return "site"

func mid() -> Vector2:
	return Vector2.ZERO

func near() -> float:
	return 1500.0

func sig() -> String:
	return ""

func build(_k: BuildKit) -> void:
	pass

func alive(_n: Node3D) -> void:
	pass

func work(_d: float) -> void:
	pass

func gone() -> void:
	pass

# the same for all
func at(p: Vector2, h := 0.0) -> Vector3:
	var q := mid() + p
	return Vector3(q.x, gen.surface_at(q.x, q.y) + h, q.y)

func pier(isle: String) -> Vector3:
	var q := IsleBuild.pier(gen, isle)
	var p: Vector2 = (q["p"] as Vector2) - (q["d"] as Vector2) * 18.0
	return Vector3(p.x, gen.height_at(p.x, p.y) + 0.4, p.y)

func _physics_process(delta: float) -> void:
	if ride != null:
		ride.step(delta)
		if ride.over():
			ride = null

func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	if not up.is_empty():
		work(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var p := world.map_pos()
	var d := Vector2(p.x, p.z).distance_to(mid())
	if d < near():
		var s := sig()
		if up.is_empty() or String(up["sig"]) != s:
			_drop()
			_make(s)
		_people(p)
	elif d > near() + 300.0 and not up.is_empty():
		_drop()

func _drop() -> void:
	if up.is_empty():
		return
	gone()
	for s: Dictionary in up["spots"]:
		_send_home(s)
	if world.life != null:
		for id: String in up["points"]:
			world.life.remove_point(id)
	(up["col"] as StaticCollider).free_all()
	if world.builder != null:
		world.builder.colliders.erase(up["col"])
	if is_instance_valid(up["node"]):
		(up["node"] as Node).queue_free()
	up = {}

func _make(s: String) -> void:
	var col := world.builder.new_collider(self)
	var k := BuildKit.new(Transform3D(), col)
	up = {"node": null, "col": col, "sig": s, "points": [], "spots": []}
	build(k)
	var n := k.finish()
	add_child(n)
	for lm: OmniLight3D in k.lamps:
		lm.visible = true
		lm.distance_fade_enabled = true
		lm.distance_fade_begin = 180.0
		lm.distance_fade_length = 60.0
	up["node"] = n
	alive(n)

func spot(id: String, p: Vector3, r: float, txt: Variant, act: Callable) -> void:
	(up["points"] as Array).append(key() + "_" + id)
	world.life.add_point(key() + "_" + id, p, r, txt, act)

## people of one place: they come when the player is within reach. who: [[offset, yaw, anim, role]…]
func folk(p: Vector3, who: Array) -> void:
	(up["spots"] as Array).append({"p": p, "who": who, "ped": [], "on": false})

func _send_home(s: Dictionary) -> void:
	s["on"] = false
	for x in s["ped"]:
		if is_instance_valid(x) and world.peds != null:
			world.peds.recycle(x)
	(s["ped"] as Array).clear()

func _people(p: Vector3) -> void:
	for s: Dictionary in up["spots"]:
		var d := p.distance_to(s["p"])
		if d < 90.0 and not bool(s["on"]):
			s["on"] = true
			var w: Array = s["who"]
			for i in mini(w.size(), w.size() if Settings.ped_count() > 25 else maxi(w.size() / 2, 1)):
				var q: Array = w[i]
				(s["ped"] as Array).append(world.empire.put_person(Transform3D(Basis(), s["p"]), {"pos": q[0], "yaw": q[1], "anim": q[2], "role": q[3], "key": "%s%d%d" % [key(), i, int(s["p"].x)]}))
		elif d > 120.0 and bool(s["on"]):
			_send_home(s)

## may the player start a journey now?
func can_go() -> bool:
	var pl := world.player
	return ride == null and pl.ride == null and pl.train_car == null and pl.vehicle == null and not pl.dead and not world.interactions.busy() and world.interactions.inside == null and pl.input_enabled


## a lift: up or down in the blink of an eye
func lift(to: Vector3, yaw: float) -> void:
	var it := world.interactions
	if it.busy():
		return
	it.set_busy(true)
	await world.hud.fade(1.0, 0.25)
	if not world.player.dead and not world.respawning:
		world.player.global_position = to
		world.player.velocity = Vector3.ZERO
		world.player.yaw = yaw
	await world.hud.fade(0.0, 0.3)
	it.set_busy(false)


## a journey along a line in a seat that moves by itself: a boat round the island, a balloon, a cable car
class Tour extends RefCounted:
	var pl: Player
	var world: GameWorld
	var seat: Node3D
	var path: Curve3D
	var secs := 60.0
	var t := 0.0
	var says: Array = []          # [[part of the way, text]…]
	var back := Vector3.ZERO
	var eye := Vector3(0, 1.4, 0)
	var far := 7.0
	var cam := 1
	var name_ := ""
	var done := Callable()
	var _over := false
	func begin(w: GameWorld, s: Node3D, pts: Array, how_long: float, home: Vector3) -> void:
		world = w
		pl = w.player
		seat = s
		secs = how_long
		back = home
		path = Curve3D.new()
		path.bake_interval = 1.0
		for i in pts.size():
			var a: Vector3 = pts[maxi(i - 1, 0)]
			var b: Vector3 = pts[mini(i + 1, pts.size() - 1)]
			path.add_point(pts[i], -(b - a) * 0.16, (b - a) * 0.16)
		w.add_child(s)
		_put()
		pl.board_train(s, Vector3.ZERO)
		pl.ride = self
		pl.yaw = 0.0
		pl.pitch = -0.1
	func _put() -> void:
		var ln := path.get_baked_length()
		var k := clampf(t / secs, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k) * 0.3 + k * 0.7
		var p := path.sample_baked(k * ln, true)
		var q := path.sample_baked(minf(k * ln + 2.0, ln), true) - path.sample_baked(maxf(k * ln - 2.0, 0.0), true)
		q.y = 0.0
		seat.global_transform = Transform3D(Basis(Vector3.UP, atan2(-q.x, -q.z)) if q.length() > 0.01 else seat.global_basis, p)
	func prompt() -> Dictionary:
		return {"text": "%s  •  ещё %d с  •  закончить" % [name_, int(maxf(secs - t, 0.0))], "action": "life", "cb": stop}
	func next_camera() -> void:
		cam = 1 - cam
	func step(d: float) -> void:
		if _over:
			return
		t += d
		if pl.ride != self or pl.dead or not is_instance_valid(seat):
			stop()
			return
		_put()
		while not says.is_empty() and t / secs >= float(says[0][0]):
			world.hud.notify(String(says[0][1]), 6.0)
			says.pop_front()
		if t >= secs:
			if done.is_valid():
				done.call()
			stop()
	func update(_d: float) -> void:
		pass
	func camera(_d: float) -> void:
		if _over or not is_instance_valid(seat):
			return
		pl.global_position = seat.global_transform * eye - Vector3(0, 1.0, 0)
		pl.spring.collision_mask = 0
		pl.spring.position = Vector3.ZERO
		pl.spring.spring_length = far if cam == 1 else 0.0
		pl.cam_pivot.global_transform = Transform3D(Basis(Vector3.UP, seat.global_rotation.y + pl.yaw), seat.global_transform * eye)
		pl.cam_pitch.rotation = Vector3(clampf(pl.pitch - (0.15 if cam == 1 else 0.0), -1.3, 0.9), 0, 0)
	func stop() -> void:
		if _over:
			return
		_over = true
		if is_instance_valid(seat):
			seat.queue_free()
		if pl.ride == self:
			pl.leave_train(back, pl.yaw)
	func over() -> bool:
		return _over
