class_name AirWorld
extends Node3D
## The airports and the aeroplanes of the airlines in the world. Where an aeroplane is follows from the timetable and
## the clock alone (it comes in, stands at its gate, is pushed back, takes off), so nothing has to be remembered and a
## jump in time puts everything in its new place. The player's own flight takes one of them over: AirFlight.

const SEE := 5200.0

var world: GameWorld
var gen: WorldGen
var ports := {}                  # id -> AirPort
var planes := {}                 # "airport|flight that leaves" -> {node, f, arr, dep, home, away, port, g, col, sound}
var flight: AirFlight = null
var skip := {}                   # flights whose aeroplane is in the player's hands
var expected := ""               # the flight that waits for the player at the gate
var _paths := {}
var _bridges := {}               # "airport:gate" -> {root, tun, cab, k, col, for}
var _t := 0.0
var _hit := 0.0
var _task := -1
var _cab_task := -1
var heli: HeliWorld              # the player's helicopter company, pads on the roofs
var sky: SkyWorld                # the player's private jets, VIP terminals, his hangar

func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen
	for a: Dictionary in gen.airports:
		var p := AirPort.new()
		p.name = "Port_" + String(a["id"])
		add_child(p)
		p.setup(self, a)
		ports[a["id"]] = p
	sky = SkyWorld.new()
	sky.name = "Sky"
	add_child(sky)
	sky.setup(self)
	heli = HeliWorld.new()
	heli.name = "Heli"
	add_child(heli)
	heli.setup(world)
	# saved in the air: he has landed meanwhile
	for t: Dictionary in Air.tickets():
		if String(t["state"]) == "flying":
			Air.done(t)

func _exit_tree() -> void:
	for tk: int in [_task, _cab_task]:
		if tk >= 0:
			WorkerThreadPool.wait_for_task_completion(tk)
	for k: String in planes:
		_free_col(planes[k])
	for b: String in _bridges:
		_free_col(_bridges[b])

func _free_col(d: Dictionary) -> void:
	if d.get("col") != null:
		(d["col"] as StaticCollider).free_all()
		if world != null and is_instance_valid(world.builder):
			world.builder.colliders.erase(d["col"])
		d["col"] = null

func port(id: String) -> AirPort:
	return ports[id]

## a saved game or a jump into an airport: its floors have to be there
func ensure(p: Vector3) -> void:
	for id: String in ports:
		var q := (ports[id] as AirPort).inv * p
		var o := ports[id] as AirPort
		if absf(q.x) < o.hw + 6.0 and q.z > -12.0 and q.z < 128.0 and q.y > -2.0 and q.y < 14.0 and world.isle.ready(id):
			o.ensure()

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if world == null or not world.ready_done:
		return
	for id: String in ports:
		(ports[id] as AirPort).tick(delta)
	_t -= delta
	if _t <= 0.0:
		_t = 1.0
		refresh()
	_move(delta)
	_bridge_step(delta)
	_enter()

## the aeroplanes that are to be seen now
func refresh() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position if world.interactions == null or world.interactions.inside == null else world.map_pos()
	var want := {}
	var n := Air.now()
	for id: String in ports:
		var o: AirPort = ports[id]
		if not world.isle.ready(id) or o.fr.origin.distance_to(eye) > SEE:
			continue
		for s: Dictionary in stays(id, n):
			want[id + "|" + String(s["f"]["key"])] = s
	for k: String in planes.keys():
		if not want.has(k):
			_away_with(k)
	for k2: String in want:
		if planes.has(k2):
			planes[k2]["dep"] = want[k2]["dep"]
			continue
		var s2: Dictionary = want[k2]
		var f: Dictionary = s2["f"]
		if not Airliner.ready_for(f["type"], f["al"]):
			_prepare(f["type"], f["al"])
			continue
		_put(k2, s2, Airliner.create(f["type"], f["al"]))

func _put(k: String, s: Dictionary, node: Airliner) -> void:
	if node.get_parent() == null:
		add_child(node)
	s["node"] = node
	s["col"] = null
	s["sound"] = Audio.make_emitter(node, "engine_plane", -2.0, 1100.0)
	planes[k] = s

func _away_with(k: String) -> void:
	_free_col(planes[k])
	(planes[k]["node"] as Node).queue_free()
	planes.erase(k)

## the player has changed the colours or the list of his aeroplanes
func redo(al: String) -> void:
	for k: String in planes.keys():
		if String(planes[k]["f"]["al"]) == al:
			_away_with(k)
	if sky != null:
		sky.refresh(true)

func _prepare(type: String, al: String) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = WorkerThreadPool.add_task(Airliner.prepare.bind(type, al), false, "airliner")

## every stop of an aeroplane at an airport that can be seen at the moment n: from its approach until it has flown away
func stays(id: String, n: float) -> Array:
	var out := []
	for l: Dictionary in Air.legs():
		if String(l["from"]) != id:
			continue
		for d in range(int(n / 24.0) - 1, int(n / 24.0) + 2):
			var dep := d * 24.0 + float(l["dep"])
			if n < dep - float(l["turn"]) - 1.6 or n > dep + 3.4 or dep < float(l.get("since", 0.0)):
				continue
			var f := Air.flight(d, l["ix"])
			if skip.has(f["key"]):
				continue
			var home: AirPath = path(id, l["g0"], l["type"], true)
			var away: AirPath = path(id, l["g0"], l["type"], false)
			var arr := dep - float(l["turn"]) + before(f)
			var go := dep + float(f["late"])
			if expected == String(f["key"]):
				go = maxf(go, minf(n + 0.02, dep + float(f["late"]) + Air.HOLD))
			if n < arr - home.total / 120.0 or n > go + away.total / 120.0:
				continue
			out.append({"f": f, "arr": arr, "dep": go, "home": home, "away": away, "port": id, "g": int(l["g0"]), "type": l["type"]})
	# the freighters of the player's haulage company
	for l2: Dictionary in (Haul.legs() if Haul.founded() else []):
		if String(l2["from"]) != id:
			continue
		for d2 in range(int(n / 24.0) - 1, int(n / 24.0) + 2):
			var dep2 := d2 * 24.0 + float(l2["dep"])
			var arr2 := dep2 - float(l2["turn"])
			if dep2 < float(l2["since"]):
				continue
			var home2: AirPath = path(id, l2["g0"], l2["type"], true)
			var away2: AirPath = path(id, l2["g0"], l2["type"], false)
			if n < arr2 - home2.total / 120.0 or n > dep2 + away2.total / 120.0:
				continue
			out.append({"f": {"key": "H%d:%d:%.2f" % [int(l2["plane"]), d2, float(l2["dep"])], "type": l2["type"], "al": "HC"}, "arr": arr2, "dep": dep2, "home": home2, "away": away2, "port": id, "g": int(l2["g0"]), "type": l2["type"]})
	return out

## how late the same aeroplane came in
func before(f: Dictionary) -> float:
	for l: Dictionary in Air.legs():
		if int(l["ac"]) == int(f["ac"]) and String(l["to"]) == String(f["from"]):
			var t0 := float(f["t0"]) - float(f["turn"]) - float(l["dur"])
			if absf(fposmod(t0 - float(l["dep"]) + 12.0, 24.0) - 12.0) < 0.05:
				return Air.late(int(floorf(t0 / 24.0 + 0.0001)), l["ix"])
	return 0.0

func path(id: String, g: int, type: String, home: bool) -> AirPath:
	var k := "%s:%d:%s:%s" % [id, g, type, home]
	if not _paths.has(k):
		var a := (ports[id] as AirPort).a
		_paths[k] = AirPath.home(a, g, type) if home else AirPath.away(a, g, type)
	return _paths[k]

## missions, contests and lessons that need the runway of San Mirado have it for themselves, and where the player stands
## or drives on a runway nobody lands or takes off
func closed(id: String) -> bool:
	return _on_runway(id) or id == "" and _duty()

func _on_runway(id: String) -> bool:
	var o: AirPort = ports[id]
	var q := o.inv * world.player.global_position
	return world.player.train_car == null and absf(q.z - AirPath.RUN_Z) < 60.0 and absf(q.x) < 1250.0 and q.y < 60.0

func _duty() -> bool:
	var o: AirPort = ports[""]
	return world.missions.active != null or world.life.fun.busy() or world.activities.job != "" or world.activities._race_running \
		or world.player.vehicle != null and world.player.vehicle.kind == "plane" and o.fr.origin.distance_to(world.player.global_position) < 1500.0

func _move(delta: float) -> void:
	var n := Air.now()
	var pp := world.player.global_position
	_hit -= delta
	var check := _hit <= 0.0
	if check:
		_hit = 0.1
	var work := _duty()
	var shut := {}
	for id: String in ports:
		shut[id] = closed(id)
	for k: String in planes:
		var s: Dictionary = planes[k]
		var node: Airliner = s["node"]
		var arr := float(s["arr"])
		var dep := float(s["dep"])
		var home: AirPath = s["home"]
		var away: AirPath = s["away"]
		var q: Dictionary
		if n < arr:
			q = home.at((n - arr) * 120.0 + home.total)
		elif n < dep:
			q = {"xf": AirPath.parked((ports[s["port"]] as AirPort).a, s["g"], s["type"]), "v": 0.0, "ph": AirPath.DOCKED}
		else:
			q = away.at((n - dep) * 120.0)
		var docked := int(q["ph"]) == AirPath.DOCKED
		# (nothing vanishes or appears before one's eyes: what is near already goes on)
		var hide_: bool = not docked and shut[s["port"]]
		var duty: bool = String(s["port"]) == "" and work
		if hide_ != bool(s.get("hid", false)) and (docked or hide_ and duty or n < arr - home.total / 120.0 + 0.05 or (q["xf"] as Transform3D).origin.distance_to(pp) > 900.0):
			s["hid"] = hide_
		node.visible = not bool(s.get("hid", false))
		node.global_transform = q["xf"]
		s["docked"] = docked
		s["v"] = q["v"]
		node.spin = 0.0 if docked else 1.0
		var y := (q["xf"] as Transform3D).origin.y - WorldGen.CITY_Y
		if docked or y < 90.0 or y > 40.0 and absf(node.gear_k - 1.0) > 0.01:
			node.set_gear(clampf((90.0 - y) / 40.0, 0.0, 1.0))
		elif y >= 90.0 and node.gear_k > 0.0:
			node.set_gear(0.0)
		var open := docked and n > arr + 0.04 and n < dep - 0.03
		if node.door != (1.0 if open else 0.0):
			node.set_door(move_toward(node.door, 1.0 if open else 0.0, delta * 0.5))
		var snd: AudioStreamPlayer3D = s["sound"]
		var d := node.global_position.distance_to(pp)
		var loud: bool = not docked and node.visible and d < 1100.0
		if loud != snd.playing:
			snd.playing = loud
		if loud:
			snd.pitch_scale = 0.45 + 0.2 * clampf(float(q["v"]) / 90.0, 0.0, 1.0)
		if check:
			if docked and d < 420.0 and s["col"] == null:
				var c := world.builder.new_collider(self)
				for b: Array in Airliner.boxes(s["type"]):
					c.add_box((q["xf"] as Transform3D) * Transform3D(Basis(), b[0]), b[1])
				s["col"] = c
			elif s["col"] != null and (not docked or d > 520.0):
				_free_col(s)
			if not docked and node.visible and d < 60.0:
				_strike(node, s)

## whoever stands in the way of an aeroplane is thrown aside
func _strike(node: Airliner, s: Dictionary) -> void:
	var pl := world.player
	if pl.train_car != null or pl.dead or float(s["v"]) < 0.4:
		return
	var at := node.global_transform.affine_inverse() * (pl.vehicle.global_position if pl.vehicle != null else pl.global_position + Vector3(0, 0.9, 0))
	for b: Array in Airliner.boxes(s["type"]):
		var hf := (b[1] as Vector3) * 0.5 + Vector3.ONE * (1.2 if pl.vehicle != null else 0.35)
		var q := at - (b[0] as Vector3)
		if absf(q.x) < hf.x and absf(q.y) < hf.y and absf(q.z) < hf.z:
			var side := node.global_basis.x * (1.0 if at.x > 0.0 else -1.0)
			var v := float(s["v"])
			if pl.vehicle != null:
				pl.vehicle.linear_velocity = side * (5.0 + v * 0.25) + Vector3(0, 3.0, 0) - node.global_basis.z * v * 0.4
			else:
				pl.take_damage(10.0 + v * 2.0, null)
				pl.velocity = side * (5.0 + v * 0.15) + Vector3(0, 3.5, 0)
				pl.fling(clampf(v, 4.0, 20.0))
			return

# ------------------------------------------------------------------ jet bridges
static var _tun: ArrayMesh
static var _cab: ArrayMesh

## a tunnel one metre long (it is drawn out to its length) and the cabin at its end
static func _meshes() -> void:
	if _tun != null:
		return
	var c := Color(0.86, 0.87, 0.89)
	var b := MeshBuilder.new()
	b.col = c
	b.add_box(Vector3(-1.45, -0.3, 0), Vector3(1.45, -0.02, 1), true)
	b.add_box(Vector3(-1.45, 2.55, 0), Vector3(1.45, 2.8, 1), true)
	for sd: float in [-1.0, 1.0]:
		b.add_box(Vector3(sd * 1.38 - 0.07, -0.02, 0), Vector3(sd * 1.38 + 0.07, 0.95, 1), true)
		b.add_box(Vector3(sd * 1.38 - 0.07, 1.95, 0), Vector3(sd * 1.38 + 0.07, 2.56, 1), true)
		b.col = Color(0.35, 0.5, 0.6)
		b.add_box(Vector3(sd * 1.38 - 0.03, 0.95, 0), Vector3(sd * 1.38 + 0.03, 1.95, 1), true)
		b.col = c
	b.col = Color(0.27, 0.29, 0.33)
	b.add_box(Vector3(-1.31, -0.02, 0), Vector3(1.31, 0.0, 1), true)
	b.col = Color(1, 0.98, 0.92, 0.0)
	b.add_box(Vector3(-0.12, 2.5, 0), Vector3(0.12, 2.54, 1), true)
	_tun = b.commit(null, BuildKit.mat("hall"))
	var k := MeshBuilder.new()
	k.col = Color(0.27, 0.29, 0.33)
	k.add_box(Vector3(-1.6, -0.25, -1.6), Vector3(1.45, 0.0, 1.6), true)
	k.col = c
	k.add_box(Vector3(-1.6, 2.6, -1.6), Vector3(1.45, 2.85, 1.6), true)
	k.add_box(Vector3(-1.6, 0.0, 1.5), Vector3(1.1, 2.6, 1.6), true)
	k.add_box(Vector3(-0.2, 0.0, -1.6), Vector3(1.1, 2.6, -1.5), true)
	k.add_box(Vector3(-1.6, 0.0, 0.9), Vector3(-1.5, 2.6, 1.6), true)
	# the black bellows against the body
	k.col = Color(0.09, 0.09, 0.1)
	k.add_box(Vector3(1.0, 2.2, -1.65), Vector3(1.5, 2.9, 1.65), true)
	for sd2: float in [-1.0, 1.0]:
		k.add_box(Vector3(1.0, -0.25, sd2 * 1.4 - 0.25), Vector3(1.5, 2.3, sd2 * 1.4 + 0.25), true)
	k.col = Color(0.95, 0.75, 0.1)
	k.add_box(Vector3(-1.62, -0.35, -1.62), Vector3(1.46, -0.24, 1.62), true)
	_cab = k.commit(null, BuildKit.mat("hall"))

## the door of a type at a gate, in the frame of the airport
static func door_at(gx: float, type: String) -> Vector3:
	var sp: Dictionary = Air.TYPES[type]
	return Vector3(gx - float(sp["w"]) * 0.5, float(sp["sill"]) + 0.05, AirPath.NOSE_Z + float(sp["d1"]))

func _bridge(id: String, g: int) -> Dictionary:
	var k := "%s:%d" % [id, g]
	if not _bridges.has(k):
		_meshes()
		var o: AirPort = ports[id]
		var root := Node3D.new()
		add_child(root)
		root.global_transform = o.fr * Transform3D(Basis(), Vector3(float(Air.gates(id)[g][0]) - 15.0, AirPort.F1, 97.0))
		var tun := MeshInstance3D.new()
		tun.mesh = _tun
		var cab := MeshInstance3D.new()
		cab.mesh = _cab
		var leg := MeshInstance3D.new()
		var lb := MeshBuilder.new()
		lb.col = Color(0.55, 0.57, 0.6)
		lb.add_box(Vector3(-0.16, 0.0, -0.16), Vector3(0.16, 1.0, 0.16), true)
		leg.mesh = lb.commit(null, BuildKit.mat("hall"))
		var foot := MeshInstance3D.new()
		var fb := MeshBuilder.new()
		fb.col = Color(0.12, 0.12, 0.13)
		for sd: float in [-1.0, 1.0]:
			fb.add_cylinder(Vector3(sd * 0.75 - 0.18, 0.5, 0), Vector3(sd * 0.75 + 0.18, 0.5, 0), 0.5, 0.5, 14, true)
		fb.col = Color(0.95, 0.75, 0.1)
		fb.add_box(Vector3(-0.9, 0.55, -0.2), Vector3(0.9, 0.85, 0.2), true)
		foot.mesh = fb.commit(null, BuildKit.mat("hall"))
		for mi: MeshInstance3D in [tun, cab, leg, foot]:
			mi.visibility_range_end = 900.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		_bridges[k] = {"root": root, "tun": tun, "cab": cab, "leg": leg, "foot": foot, "k": -1.0, "col": null, "type": "", "id": id, "g": g}
	return _bridges[k]

func _bridge_step(delta: float) -> void:
	var pp := world.player.global_position
	var busy := {}
	for k: String in planes:
		var s: Dictionary = planes[k]
		if bool(s.get("docked", false)) and Air.now() > float(s["arr"]) + 0.02 and Air.now() < float(s["dep"]) - 0.015:
			busy["%s:%d" % [s["port"], int(s["g"])]] = s["type"]
	if flight != null and flight.at_gate() != "":
		busy[flight.at_gate()] = flight.type
	for id: String in ports:
		var o: AirPort = ports[id]
		var see := world.isle.ready(id) and o.dist(pp) < 900.0
		for g in Air.gates(id).size():
			var key := "%s:%d" % [id, g]
			if not see:
				if _bridges.has(key):
					_free_col(_bridges[key])
					(_bridges[key]["root"] as Node).queue_free()
					_bridges.erase(key)
				continue
			var b := _bridge(id, g)
			var goal := 1.0 if busy.has(key) else 0.0
			if busy.has(key):
				b["type"] = busy[key]
			var was := float(b["k"])
			if was < 0.0 or was != goal:
				b["k"] = goal if was < 0.0 else move_toward(was, goal, delta / 5.0)
				_pose(b)
			var solid: bool = float(b["k"]) >= 1.0 and o.dist(pp) < 120.0
			if solid and b["col"] == null:
				_solid(b)
			elif not solid and b["col"] != null:
				_push_back(b, o)
				_free_col(b)

## at once in its place (the player is about to step out)
func dock(id: String, g: int, type: String) -> void:
	var b := _bridge(id, g)
	b["type"] = type
	b["k"] = 1.0
	_pose(b)
	_free_col(b)
	_solid(b)

## where the cabin of a bridge is, seen from its round head: docked or turned away
func _end(b: Dictionary, k: float) -> Vector3:
	var gx := float(Air.gates(b["id"])[b["g"]][0])
	var rest := Vector3(2.6, 0.0, 9.5)
	if String(b["type"]) == "":
		return rest
	var d := door_at(gx, b["type"]) - Vector3(gx - 15.0, AirPort.F1, 97.0) - Vector3(1.5, 0, 0)
	return rest.lerp(d, smoothstep(0.0, 1.0, k))

func _pose(b: Dictionary) -> void:
	var e := _end(b, maxf(float(b["k"]), 0.0))
	var flat_ := Vector2(e.x, e.z).length()
	var yaw := atan2(e.x, e.z)
	var l := e.length() - 1.2
	var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -atan2(e.y, flat_))
	(b["tun"] as Node3D).transform = Transform3D(bs * Basis().scaled(Vector3(1, 1, l)), bs * Vector3(0, 0, 0.2))
	(b["cab"] as Node3D).position = e
	var q := e * 0.72
	var ground := -AirPort.F1 + 0.05
	(b["foot"] as Node3D).transform = Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), Vector3(q.x, ground, q.z))
	(b["leg"] as Node3D).transform = Transform3D(Basis().scaled(Vector3(1, q.y - 0.3 - ground - 0.7, 1)), Vector3(q.x, ground + 0.7, q.z))

func _solid(b: Dictionary) -> void:
	var c := world.builder.new_collider(self)
	var fr := (b["root"] as Node3D).global_transform
	var e := _end(b, 1.0)
	var yaw := atan2(e.x, e.z)
	var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -atan2(e.y, Vector2(e.x, e.z).length()))
	var mid := e * 0.5
	var l := e.length()
	var tr_ := fr * Transform3D(bs, mid)
	c.add_box(tr_ * Transform3D(Basis(), Vector3(0, -0.2, 0)), Vector3(2.9, 0.4, l + 0.4))
	for sd: float in [-1.0, 1.0]:
		c.add_box(tr_ * Transform3D(Basis(), Vector3(sd * 1.4, 1.3, 0.3)), Vector3(0.2, 2.6, l - 3.6))
	var cab := fr * Transform3D(Basis(), e)
	c.add_box(cab * Transform3D(Basis(), Vector3(0.2, -0.2, 0)), Vector3(3.9, 0.4, 3.3))
	c.add_box(cab * Transform3D(Basis(), Vector3(0.1, 1.3, 1.6)), Vector3(3.6, 2.8, 0.2))
	c.add_box(cab * Transform3D(Basis(), Vector3(0.75, 1.3, -1.6)), Vector3(2.0, 2.8, 0.2))
	c.add_box(cab * Transform3D(Basis(), Vector3(-1.65, 1.3, 1.1)), Vector3(0.2, 2.8, 1.2))
	b["col"] = c

## the bridge leaves: who is still in it goes back to the gate
func _push_back(b: Dictionary, o: AirPort) -> void:
	var q := o.here()
	var gx := float(Air.gates(b["id"])[b["g"]][0])
	if world.player.train_car == null and world.player.vehicle == null and q.z > 95.0 and q.z < 125.0 and q.y > 2.0 and q.x > gx - 17.5 and q.x < gx + 1.0:
		world.teleport(o.fr * Vector3(gx - 15.0, AirPort.F1 + 0.1, 86.8), 0.0)
		o.say("Посадка закончена, трап отъезжает.", false)

# ------------------------------------------------------------------ the player gets on
## his boarding pass was read at the gate: the aeroplane waits, its cabin is made ready
func expect(t: Dictionary) -> void:
	expected = String(t["key"])
	if _cab_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_cab_task)
	_cab_task = WorkerThreadPool.add_task(Cabin.prepare.bind(String(t["type"]), String(t["al"])), false, "cabin")
	refresh()

func _enter() -> void:
	if expected == "" or flight != null:
		return
	var t := {}
	for q: Dictionary in Air.tickets():
		if String(q["key"]) == expected:
			t = q
	if t.is_empty() or String(t["state"]) != "checked":
		expected = ""
		return
	var o: AirPort = ports[t["from"]]
	var p := o.here()
	var d := door_at(float(Air.gates(t["from"])[int(t["g0"])][0]), t["type"])
	if world.player.vehicle == null and world.player.train_car == null and not world.player.dead and p.x > d.x - 0.75 and p.x < d.x + 1.5 and absf(p.z - d.z) < 1.3 and absf(p.y - d.y) < 1.2:
		start(t)

func start(t: Dictionary) -> void:
	var k := String(t["from"]) + "|" + String(t["key"])
	var node: Airliner = null
	if planes.has(k):
		node = planes[k]["node"]
		_free_col(planes[k])
		(planes[k]["sound"] as Node).queue_free()
		planes.erase(k)
	else:
		node = Airliner.create(t["type"], t["al"])
		add_child(node)
	if _cab_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_cab_task)
		_cab_task = -1
	skip[t["key"]] = true
	var nx := next_of(t)
	if nx != "":
		skip[nx] = true
	expected = ""
	flight = AirFlight.new()
	flight.name = "Flight"
	add_child(flight)
	flight.begin(self, t, node)

## the flight the same aeroplane makes after this one
func next_of(t: Dictionary) -> String:
	var f := Air.by_key(t["key"])
	if f.is_empty():
		return ""
	var dep := float(f["t1"]) + float(f["turn"])
	for l: Dictionary in Air.legs():
		if int(l["ac"]) == int(f["ac"]) and String(l["from"]) == String(f["to"]) and absf(fposmod(dep - float(l["dep"]) + 12.0, 24.0) - 12.0) < 0.05:
			return "%d:%d" % [int(floorf((dep - float(l["dep"])) / 24.0 + 0.5)), int(l["ix"])]
	return ""

## the flight is over: its aeroplane stands at the gate and belongs to the timetable again
func finished(t: Dictionary, node: Airliner, whole: bool) -> void:
	skip.clear()
	flight = null
	if is_instance_valid(node):
		if whole:
			var nx := next_of(t)
			for s: Dictionary in stays(t["to"], Air.now()):
				if String(s["f"]["key"]) == nx:
					node.set_door(1.0)
					_put(String(t["to"]) + "|" + nx, s, node)
					return
		node.queue_free()
	refresh()
