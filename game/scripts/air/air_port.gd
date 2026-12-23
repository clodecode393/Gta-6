class_name AirPort
extends Node3D
## One airport in the world: its far shape, the hall that is put up part by part when somebody comes near, its people,
## boards, doors and locks, and everything one can do there.

const NEAR := 430.0
const FAR := 580.0
const F0 := AirportBuild.F0
const F1 := AirportBuild.F1

var aw: AirWorld
var world: GameWorld
var id := ""
var a: Dictionary
var fr: Transform3D
var inv: Transform3D
var th: Dictionary
var m := 1.0                     # which way round the hall is
var hw := 180.0
var kits := {}                   # part -> BuildKit
var cols := {}                   # part -> StaticCollider
var security := false            # the glass gates of security stand open for the player
var lounge_paid := -1            # the day for which the business lounge is paid
var gate_open := -1              # the gate at which the player's boarding pass was read
var _shell := {}
var _shell_col: StaticCollider
var _staff := {}                 # key -> Ped
var _walk: Array = []            # passengers who walk about: {h, bag, pts, len, s, v, hold, stops}
var _t := 0.0
var _slow := 0.0
var _boards: Array = []
var _rng := RandomNumberGenerator.new()
var _crowd := Node3D.new()         # (its frame is that of the airport)

func setup(w: AirWorld, d: Dictionary) -> void:
	aw = w
	world = w.world
	a = d
	id = String(a["id"])
	fr = a["frame"]
	inv = fr.affine_inverse()
	th = AirportBuild.theme(id)
	m = float(th["flip"])
	hw = float(a["w"]) * 0.5
	_crowd.transform = fr
	add_child(_crowd)

func _exit_tree() -> void:
	_free_col(_shell_col)
	for k in cols:
		_free_col(cols[k])
	cols.clear()

func _free_col(c: StaticCollider) -> void:
	if c != null:
		c.free_all()
		if world != null and is_instance_valid(world.builder):
			world.builder.colliders.erase(c)

# ------------------------------------------------------------------ where the player is
func here() -> Vector3:
	return inv * world.player.global_position

## metres to the terminal
func dist(p: Vector3) -> float:
	var q := inv * p
	return Vector2(maxf(absf(q.x) - hw, 0.0), maxf(absf(q.z - 45.0) - 55.0, 0.0)).length()

## behind security: upstairs, at the belts, in a jet bridge
func airside() -> bool:
	var q := here()
	return q.z > 47.4 and q.z < 125.0 and absf(q.x) < hw + 1.0 and q.y > -1.0 and q.y < 12.0

func indoors() -> bool:
	var q := here()
	return kits.size() == AirportBuild.PARTS.size() and absf(q.x) < hw and q.z > 0.0 and q.z < 90.0 and q.y > -1.0 and q.y < 14.0

# ------------------------------------------------------------------ up and down
func tick(delta: float) -> void:
	var there := world.isle.ready(id)
	if _shell.is_empty():
		if not there:
			return
		_shell = AirportBuild.far(a)
		add_child(_shell["root"])
		_block()
	(_shell["root"] as Node3D).visible = there
	var d := dist(world.player.global_position)
	if not there or d > FAR:
		if not kits.is_empty():
			_drop()
		return
	if d < NEAR and kits.size() < AirportBuild.PARTS.size():
		_part()
	if kits.is_empty():
		return
	if d < 130.0:
		_doors(delta)
		_walkers(delta)
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		_locks()
		_people(d)
	_slow -= delta
	if _slow <= 0.0 and d < 260.0:
		_slow = 3.0
		_write()

func built() -> bool:
	return kits.size() == AirportBuild.PARTS.size()

func staff_count() -> int:
	return _staff.size()

## the hall at once (a saved game, a jump there, the end of a flight)
func ensure() -> void:
	if _shell.is_empty():
		_shell = AirportBuild.far(a)
		add_child(_shell["root"])
		_block()
	while kits.size() < AirportBuild.PARTS.size():
		_part()
	_write()

func _block() -> void:
	if _shell_col != null:
		return
	_shell_col = world.builder.new_collider(self)
	_shell_col.add_box(fr * Transform3D(Basis(), Vector3(0, 5.5, 45.0)), Vector3(hw * 2.0, 11.0, 89.0))

func _part() -> void:
	var part: String = AirportBuild.PARTS[kits.size()]
	var col := world.builder.new_collider(self)
	var k := AirportBuild.build(a, part, col, self)
	add_child(k.finish())
	kits[part] = k
	cols[part] = col
	for q: Dictionary in k.points:
		world.life.add_point("air_%s_%s" % [id, q["id"]], q["pos"], float(q["r"]), q["text"], q["act"], q["on"])
	if kits.size() == AirportBuild.PARTS.size():
		_free_col(_shell_col)
		_shell_col = null
		_boards_up()
		_shell_seen(false)
		_locks()

func _shell_seen(on: bool) -> void:
	for k: String in ["walls", "wings"]:
		if _shell.get(k) != null:
			(_shell[k] as Node3D).visible = on

func _drop() -> void:
	for w: Dictionary in _walk:
		(w["h"] as Node).queue_free()
	_walk.clear()
	for k: String in _staff:
		if is_instance_valid(_staff[k]):
			world.peds.recycle(_staff[k])
	_staff.clear()
	_boards.clear()
	_block()
	_shell_seen(true)
	for part: String in kits:
		for q: Dictionary in (kits[part] as BuildKit).points:
			world.life.remove_point("air_%s_%s" % [id, q["id"]])
		(kits[part] as BuildKit).root.queue_free()
		_free_col(cols[part])
	kits.clear()
	cols.clear()
	security = false
	gate_open = -1

# ------------------------------------------------------------------ doors and locks
func _doors(delta: float) -> void:
	var p := here()
	for part: String in kits:
		var k: BuildKit = kits[part]
		for d: Dictionary in k.doors:
			var r := float(d["r"])
			var open := false
			if r > 0.0:
				var at := inv * (d["at"] as Vector3)
				open = Vector2(at.x - p.x, at.z - p.z).length() < r and p.y < 4.0
				if not open:
					for w: Dictionary in _walk:
						var q: Vector3 = (w["h"] as Node3D).position
						if absf(q.x - at.x) < 3.0 and absf(q.z - at.z) < 3.5:
							open = true
							break
			elif r > -1.5:
				open = security
			elif r > -2.5:
				open = _out_open()
			elif r > -3.5:
				open = _lounge_open()
			else:
				open = _gate_free(int(-r - 9.5))
			var n: Node3D = d["node"]
			var goal: Vector3 = d["open"] if open else d["shut"]
			if not n.position.is_equal_approx(goal):
				n.position = n.position.move_toward(goal, delta * 2.8)

## the doors into the city open only from the inside
func _out_open() -> bool:
	var p := here()
	return absf(p.x - m * 68.0) < 4.6 and p.z > 41.5 and p.z < 52.0 and p.y < 3.5 and (p.z > 43.6 or _was_in)

var _was_in := false

func _lounge_open() -> bool:
	var p := here()
	var by := absf(p.x - m * -46.0) < 5.0 and p.z > 59.0 and p.z < 68.0 and p.y > 3.0
	return by and (p.z < 63.9 or lounge_ok())

func _gate_free(g: int) -> bool:
	if g == gate_open:
		return true
	var p := here()
	return absf(p.x - (float(Air.gates(id)[g][0]) - 15.0)) < 14.0 and p.z > 89.5 and p.z < 125.0 and p.y > 1.5

func _locks() -> void:
	var p := here()
	if kits.has("claim"):
		var open := _out_open()
		(cols["claim"] as StaticCollider).set_disabled((kits["claim"] as BuildKit).get_meta("lock")[0], open)
		_was_in = open
	if kits.has("control"):
		if security and p.z > 48.5:
			security = false
		(cols["control"] as StaticCollider).set_disabled((kits["control"] as BuildKit).get_meta("lock")[0], security or (p.z > 46.0 and p.z < 49.0 and absf(p.x) < 9.0 and p.y < 3.5))
	if kits.has("lounge"):
		(cols["lounge"] as StaticCollider).set_disabled((kits["lounge"] as BuildKit).get_meta("lock")[0], _lounge_open())
	if kits.has("gates"):
		var lk: Dictionary = (kits["gates"] as BuildKit).get_meta("locks")
		for g: int in lk:
			(cols["gates"] as StaticCollider).set_disabled(lk[g], _gate_free(g))
	if gate_open >= 0:
		var t := ticket()
		if t.is_empty() or int(t["g0"]) != gate_open or Air.now() > float(t["t0"]) + Air.late_of(t) + Air.HOLD:
			gate_open = -1

# ------------------------------------------------------------------ people
func _budget() -> int:
	return 14 if int(Settings.ped_count()) > 25 else 9

func _people(d: float) -> void:
	var list := []
	if d < 70.0 and world.interactions.inside == null and world.player.vehicle == null:
		var p := here()
		for part: String in kits:
			for q: Dictionary in (kits[part] as BuildKit).people:
				var at: Vector3 = q["pos"]
				if absf(at.y - p.y) < 3.2 or p.z < 40.0 and at.z < 44.0:
					var dd := at.distance_to(p)
					if dd < (60.0 if _staff.has(q["key"]) else 48.0):
						list.append([dd, q])
		list.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
		list = list.slice(0, _budget())
	var keep := {}
	for e: Array in list:
		keep[e[1]["key"]] = e[1]
	for k: String in _staff.keys():
		if not is_instance_valid(_staff[k]) or (_staff[k] as Ped).mission_tag != "staff":
			_staff.erase(k)            # (shot, or the manager took him for something else)
			_gone[k] = Air.now()
		elif not keep.has(k):
			world.peds.recycle(_staff[k])
			_staff.erase(k)
	var made := 0
	for k2: String in keep:
		if _staff.has(k2) or made >= 3 or Air.now() - float(_gone.get(k2, -99.0)) < 1.0:
			continue
		made += 1
		_staff[k2] = world.empire.put_person(fr, _dressed(keep[k2]))

var _gone := {}

## the uniform of an airline: its colours
func _dressed(q: Dictionary) -> Dictionary:
	var o := q.duplicate()
	if String(q["role"]) != "agent":
		return o
	var al := String(q.get("al", "MR"))
	if al.begins_with("gate:"):
		var f := at_gate(int(al.trim_prefix("gate:")))
		al = String(f.get("al", "MR"))
	var li: Dictionary = Air.LINES[al]
	o["look"] = {"shirt": li["tail"], "pants": Color("1c1d24"), "sleeves": 2, "legs": 1, "hat": false}
	if q.has("lift"):
		o["pos"] = (q["pos"] as Vector3) + Vector3(0, float(q["lift"]), 0)
	return o

# ------------------------------------------------------------------ passengers on their way
## ways through the hall in its own frame: [points, {index: seconds one stands there}]
func _route() -> Array:
	var out: Array[Vector3] = []
	var hold := {}
	var lane := _rng.randf_range(-0.7, 0.7)
	match _rng.randi() % 5:
		0, 1:
			# in from the street, check in, up to a gate
			var dk: Array = AirportBuild.desks(th)[_rng.randi() % 5]
			var x := float(dk[1]) + (1.8 if _rng.randf() < 0.5 else -1.4)
			out.assign([Vector3(m * -45.0 + lane, F0, -6.5), Vector3(m * -45.0 + lane, F0, 3.0), Vector3(m * -45.0 + lane * 2.0, F0, 13.8), Vector3(x, F0, 22.6), Vector3(x, F0, 28.6)])
			hold[4] = _rng.randf_range(5.0, 14.0)
			out.append_array([Vector3(x, F0, 22.4), Vector3(m * -8.0, F0, 22.0 + lane)])
			_up_to_gate(out, hold, lane)
		2:
			out.assign([Vector3(lane, F0, -6.5), Vector3(lane, F0, 3.5), Vector3(lane, F0, 20.0)])
			_up_to_gate(out, hold, lane)
		3:
			# arrived: down the stairs, to the belt, out into the city
			var b := m * (float(AirportBuild.BELTS[_rng.randi() % 2]) + 5.0)
			out.assign([Vector3(m * 34.0 + lane, F1, 55.2), Vector3(m * 34.0 + lane, F1, 56.8), Vector3(m * 34.0 + lane, F0, 72.2), Vector3(m * 34.0 + lane, F0, 76.6), Vector3(b + lane * 6.0, F0, 76.4)])
			hold[4] = _rng.randf_range(4.0, 12.0)
			out.append_array([Vector3(m * 60.0, F0, 78.0), Vector3(m * 60.0, F0, 60.0), Vector3(m * 68.0 + lane, F0, 49.0), Vector3(m * 68.0 + lane, F0, 33.0), Vector3(m * 58.0 + lane, F0, 24.0),
				Vector3(m * 45.0 + lane, F0, 13.0), Vector3(m * 45.0 + lane, F0, 3.0), Vector3(m * 45.0 + lane, F0, -6.5)])
		_:
			# upstairs between the shops and the gates
			var x0 := m * _rng.randf_range(12.0, 84.0)
			var g: Array = Air.gates(id)[_rng.randi() % Air.gates(id).size()]
			out.assign([Vector3(float(g[0]) - 15.0 + lane, F1, 82.5), Vector3(float(g[0]) - 15.0 + lane, F1, 76.0), Vector3(x0, F1, 76.0), Vector3(x0, F1, 74.5)] if absf(x0) > 40.0 or absf(x0) < 30.0 else
				[Vector3(float(g[0]) - 15.0 + lane, F1, 82.5), Vector3(float(g[0]) - 15.0 + lane, F1, 76.0), Vector3(m * -80.0, F1, 76.0)])
			hold[0] = 3.0
			hold[out.size() - 1] = 8.0
	return [out, hold]

func _up_to_gate(out: Array[Vector3], hold: Dictionary, lane: float) -> void:
	var g: Array = Air.gates(id)[_rng.randi() % Air.gates(id).size()]
	var fx := lane * 0.3
	out.append_array([Vector3(fx, F0, 42.0), Vector3(fx, F0, 49.5), Vector3(fx, F0, 56.8), Vector3(fx, F1, 72.4), Vector3(fx, F1, 76.0 + lane * 0.4), Vector3(float(g[0]) - 15.0 + lane, F1, 76.0 + lane * 0.4), Vector3(float(g[0]) - 15.0 + lane, F1, 85.0)])
	hold[out.size() - 6] = 2.5
	hold[out.size() - 1] = 20.0

func _walkers(delta: float) -> void:
	var p := here()
	var busy := 0.35 if Game.time_hours < 5.0 else 1.0
	var want := int((12.0 if int(Settings.ped_count()) > 25 else 7.0) * busy) if world.player.vehicle == null and world.interactions.inside == null and p.y < 14.0 and kits.size() == AirportBuild.PARTS.size() else 0
	if _walk.size() < want and _rng.randf() < 0.3:
		_new_walker(p)
	for w: Dictionary in _walk.duplicate():
		var h: Humanoid = w["h"]
		var far := h.position.distance_to(p)
		if float(w["s"]) >= float(w["len"]) and float(w["hold"]) <= 0.0 and (far > 16.0 or h.position.z < -5.0 or not _looks(h.global_position)) or far > 80.0 or want == 0:
			h.queue_free()
			_walk.erase(w)
			continue
		if float(w["hold"]) > 0.0:
			w["hold"] = float(w["hold"]) - delta
			continue
		if float(w["s"]) >= float(w["len"]):
			h.play("idle", 0.3)
			continue
		# nobody walks through the player
		var dir := _dir_at(w)
		var to := p - h.position
		if absf(to.y) < 1.0 and Vector2(to.x, to.z).length() < 1.0 and to.dot(dir) > 0.0:
			h.play("idle", 0.25)
			continue
		var s0 := float(w["s"])
		w["s"] = minf(s0 + float(w["v"]) * delta, float(w["len"]))
		var i := int(w["i"])
		var cum: Array = w["cum"]
		while i < cum.size() - 2 and float(cum[i + 1]) < float(w["s"]):
			i += 1
			if (w["stops"] as Dictionary).has(i):
				w["hold"] = float(w["stops"][i])
				h.play("idle", 0.3)
		w["i"] = i
		if float(w["s"]) >= float(w["len"]):
			w["hold"] = float((w["stops"] as Dictionary).get(cum.size() - 1, 0.0))
			h.play("idle", 0.3)
		var pts: Array[Vector3] = w["pts"]
		h.position = pts[i].lerp(pts[i + 1], clampf((float(w["s"]) - float(cum[i])) / maxf(float(cum[i + 1]) - float(cum[i]), 0.01), 0.0, 1.0))
		h.rotation.y = lerp_angle(h.rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 6.0, 0.0, 1.0))
		if float(w["hold"]) <= 0.0:
			h.play("walk", 0.25, float(w["v"]) / 1.5)

func _dir_at(w: Dictionary) -> Vector3:
	var pts: Array[Vector3] = w["pts"]
	var i := mini(int(w["i"]), pts.size() - 2)
	var d := pts[i + 1] - pts[i]
	d.y = 0.0
	return d.normalized()

func _looks(at: Vector3) -> bool:
	var c := world.player.camera
	return c != null and not c.is_position_behind(at)

func _new_walker(p: Vector3) -> void:
	var r := _route()
	var pts: Array[Vector3] = r[0]
	var cum := [0.0]
	for i in range(1, pts.size()):
		cum.append(float(cum[-1]) + pts[i].distance_to(pts[i - 1]))
	var full := float(cum[-1])
	var s := _rng.randf() * full * 0.9
	var ix := 0
	while ix < cum.size() - 2 and float(cum[ix + 1]) < s:
		ix += 1
	var at := pts[ix].lerp(pts[ix + 1], (s - float(cum[ix])) / maxf(float(cum[ix + 1]) - float(cum[ix]), 0.01))
	var d := at.distance_to(p)
	if d > 62.0 or d < 9.0 or d < 26.0 and _looks(fr * at):
		return
	var h := Humanoid.new()
	h.set_look(Humanoid.random_look(_rng, 0.5))
	_crowd.add_child(h)
	h.position = at
	var bag := MeshInstance3D.new()
	bag.mesh = _bag(_rng.randi() % 5)
	bag.position = Vector3(0.32, 0.0, 0.28)
	bag.visibility_range_end = 45.0
	bag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(bag)
	_walk.append({"h": h, "pts": pts, "cum": cum, "len": full, "s": s, "i": ix, "v": _rng.randf_range(1.15, 1.7), "hold": 0.0, "stops": r[1]})
	h.play("walk", 0.0)

static var _bags := {}

## a suitcase on wheels
static func _bag(k: int) -> ArrayMesh:
	if not _bags.has(k):
		var b := MeshBuilder.new()
		b.col = [Color(0.12, 0.13, 0.16), Color(0.55, 0.12, 0.12), Color(0.1, 0.25, 0.42), Color(0.75, 0.6, 0.3), Color(0.3, 0.42, 0.34)][k]
		b.add_box(Vector3(-0.2, 0.06, -0.12), Vector3(0.2, 0.62, 0.12), true)
		b.col = Color(0.5, 0.52, 0.55)
		for e: float in [-0.12, 0.12]:
			b.add_box(Vector3(e - 0.012, 0.62, 0.08), Vector3(e + 0.012, 0.98, 0.1), true)
		b.add_box(Vector3(-0.13, 0.96, 0.07), Vector3(0.13, 0.99, 0.11), true)
		_bags[k] = b.commit(null, BuildKit.mat("hall"))
	return _bags[k]

# ------------------------------------------------------------------ boards
func _boards_up() -> void:
	var dark := Color(0.03, 0.05, 0.09)
	for e: Array in [["ВЫЛЕТ", Vector3(0, 8.3, 41.0), 19.0, 9, false], ["ПРИЛЁТ", Vector3(m * 68.0, 6.7, 39.0), 15.0, 6, true]]:
		var rows: int = e[3]
		var h := 0.5 * rows + 0.95
		var w: float = e[2]
		var at: Vector3 = e[1]
		var mb := MeshBuilder.new()
		mb.col = dark
		mb.add_box(at + Vector3(-w * 0.5, -h * 0.5, -0.12), at + Vector3(w * 0.5, h * 0.5, 0.12), true)
		mb.col = Color(0.4, 0.42, 0.45)
		for x: float in [-w * 0.4, w * 0.4]:
			mb.add_box(at + Vector3(x - 0.04, h * 0.5, -0.04), at + Vector3(x + 0.04, h * 0.5 + 3.4, 0.04), true)
		var mi := MeshInstance3D.new()
		mi.mesh = mb.commit(null, BuildKit.mat("hall"))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(kits["front"] as BuildKit).root.add_child(mi)
		for yaw: float in ([PI, 0.0] if not bool(e[4]) else [PI]):
			var s := 1.0 if yaw > 1.0 else -1.0        # (from the street the board is read with +x on the left)
			var face := Vector3(0, 0, -0.14 if yaw > 1.0 else 0.14)
			var k: BuildKit = kits["front"]
			k.text(e[0], at + face + Vector3(s * (w * 0.5 - 1.7), h * 0.5 - 0.45, 0), 0.55, th["acc"], yaw, 110.0, true)
			var lines := []
			for r in rows:
				var y := at.y + h * 0.5 - 1.05 - r * 0.5
				var cells := []
				for cx: float in [0.05, 0.16, 0.4, 0.62, 0.71]:
					var l := k.text("", Vector3(at.x + s * (w * 0.5 - cx * w), y, at.z + face.z), 0.34, Color(0.95, 0.9, 0.7), yaw, 70.0, true)
					l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
					cells.append(l)
				lines.append(cells)
			_boards.append([bool(e[4]), lines])

## the clock hands of the timetable go on: boards, screens over the gates and the belts
func _write() -> void:
	if kits.size() < AirportBuild.PARTS.size():
		return
	var n := Air.now()
	for b: Array in _boards:
		var lines: Array = b[1]
		var fl := Air.board(id, n - 0.2, lines.size(), b[0])
		for r in lines.size():
			var c: Array = lines[r]
			if r >= fl.size():
				continue
			var f: Dictionary = fl[r]
			var st := Air.status(f, n, b[0])
			(c[0] as Label3D).text = Air.clock(float(f["t1"] if b[0] else f["t0"]))
			(c[1] as Label3D).text = "%s  %s" % [f["no"], Air.LINES[f["al"]]["name"]]
			(c[2] as Label3D).text = Air.PORT_NAME[f["from"] if b[0] else f["to"]]
			(c[3] as Label3D).text = Air.gate_name(id, f["g1"] if b[0] else f["g0"])
			(c[4] as Label3D).text = st[0]
			(c[4] as Label3D).modulate = st[1]
	var lab: Dictionary = (kits["gates"] as BuildKit).get_meta("labels")
	for g: int in lab:
		var f2 := at_gate(g)
		var two: Array = lab[g]
		if f2.is_empty():
			(two[0] as Label3D).text = Air.gate_name(id, g)
			(two[1] as Label3D).text = ""
			continue
		(two[0] as Label3D).text = "%s  %s  %s" % [f2["no"], Air.PORT_NAME[f2["to"]], Air.clock(f2["t0"])]
		var s2 := Air.status(f2, n)
		(two[1] as Label3D).text = s2[0]
		(two[1] as Label3D).modulate = s2[1]
	var belts: Dictionary = (kits["claim"] as BuildKit).get_meta("belts")
	var came := Air.board(id, n - 0.9, 6, true).filter(func(q: Dictionary) -> bool: return float(q["t1"]) + float(q["late"]) < n)
	came.reverse()
	for i: int in belts:
		var tx := "%s  %s" % [came[i]["no"], Air.PORT_NAME[came[i]["from"]]] if i < came.size() else "—"
		for l2: Label3D in belts[i]:
			l2.text = tx

## the flight that boards next at a gate
func at_gate(g: int) -> Dictionary:
	for f: Dictionary in Air.board(id, Air.now() - 0.02, 14):
		if int(f["g0"]) == g:
			return f
	return {}

# ------------------------------------------------------------------ what one can do: tests of place
func at_desk(x: float, z0: float, z1: float, half := 6.0) -> bool:
	var p := here()
	return absf(p.x - x) < half and p.z > z0 and p.z < z1

func at_x(x: float, half: float, z0: float, z1: float) -> bool:
	var p := here()
	return absf(p.x - x) < half and p.z > z0 and p.z < z1

func at_belt() -> bool:
	var p := here()
	return p.y < 3.5 and p.z > 60.0 and p.z < 82.0 and absf(p.x - m * 64.0) < 27.0

func say(t: String, good := true, secs := 4.0) -> void:
	world.hud.notify(t, secs, Color(0.6, 1.0, 0.7) if good else Color(1.0, 0.6, 0.5))
	if not good:
		Audio.play("ui_error", -6.0)

func talk(who: String, t: String, secs := 5.0) -> void:
	world.hud.subtitle(who, t, Color(0.7, 0.9, 1.0), secs)

## the ticket one flies with next from here
func ticket() -> Dictionary:
	Air.tidy_told(world)
	return Air.next_ticket(id)

# ------------------------------------------------------------------ check-in
func desk_text(al: String) -> String:
	var t := ticket()
	if not t.is_empty() and _desk_of(t) == al:
		return "Зарегистрироваться на рейс %s" % t["no"] if String(t["state"]) == "paid" else "Стойка: ваш рейс %s" % t["no"]
	return "Стойка «%s»" % Air.LINES[al]["name"]

func _desk_of(t: Dictionary) -> String:
	return "MR" if String(t["al"]) == "MY" else String(t["al"])

func desk(al: String) -> void:
	var t := ticket()
	if t.is_empty() or _desk_of(t) != al:
		AirPanel.open(world, id, "buy", {"al": al})
		return
	AirPanel.open(world, id, "check", {"t": t, "queue": String(t["cls"]) == "eco" and Air.status_of() == ""})

func kiosk_text() -> String:
	return "Автомат: регистрация и билеты"

func kiosk() -> void:
	var t := ticket()
	if t.is_empty() or String(t["state"]) != "paid":
		AirPanel.open(world, id, "buy" if t.is_empty() else "mine", {})
	else:
		AirPanel.open(world, id, "check", {"t": t, "queue": false})

func tickets() -> void:
	AirPanel.open(world, id, "buy", {})

func transfer_text() -> String:
	var t := ticket()
	return "Регистрация на рейс %s (стыковка)" % t["no"] if not t.is_empty() and String(t["state"]) == "paid" else "Стыковочные рейсы: билеты"

func transfer() -> void:
	var t := ticket()
	AirPanel.open(world, id, "check" if not t.is_empty() and String(t["state"]) == "paid" else "buy", {"t": t, "queue": false})

func info() -> void:
	var t := ticket()
	var items := []
	if t.is_empty():
		talk("Справочная", "Билеты продают в авиакассах справа от входа, вылеты — на большом табло. Счастливого пути!" if m > 0.0 else "Билеты продают в авиакассах слева от входа, вылеты — на большом табло. Счастливого пути!")
	else:
		var st := Air.status(Air.by_key(t["key"]))
		talk("Справочная", "Ваш рейс %s в %s, выход %s. Сейчас: %s." % [t["no"], Air.clock(float(t["t0"]) + Air.late_of(t)), Air.gate_name(id, t["g0"]), Lang.t(String(st[0])).to_lower()], 7.0)
	items.append({"text": "Расписание и билеты", "act": func() -> void:
		world.hud.close_menu()
		AirPanel.open(world, id, "buy", {})})
	if not t.is_empty():
		items.append({"text": "Мои билеты", "act": func() -> void:
			world.hud.close_menu()
			AirPanel.open(world, id, "mine", {})})
	items.append({"text": "Подождать один час", "act": func() -> void:
		world.hud.close_menu()
		wait(1.0)})
	world.hud.open_menu("Справочная", items)

## time goes by behind a black screen
func wait(h: float) -> void:
	if world.interactions.busy() or h <= 0.0:
		return
	if world.missions.active != null or Game.wanted > 0:
		say("Сейчас не до ожидания.", false)
		return
	world.interactions.set_busy(true)
	await world.hud.fade(1.0, 0.5)
	Game.skip_hours(h)
	aw.refresh()
	await get_tree().create_timer(0.25).timeout
	_write()
	await world.hud.fade(0.0, 0.5)
	world.interactions.set_busy(false)

# ------------------------------------------------------------------ security
func pass_text() -> String:
	if here().z > 46.3:
		return ""
	var t := ticket()
	return "Приложить посадочный талон" if not t.is_empty() and String(t["state"]) == "checked" else "Контроль безопасности"

func pass_gate() -> void:
	var t := ticket()
	if Game.wanted > 0:
		say("Вас ищет полиция: охрана не пропустит.", false)
	elif t.is_empty():
		say("Сюда только с посадочным талоном. Билеты продают в авиакассах.", false)
	elif String(t["state"]) != "checked":
		say("Сначала зарегистрируйтесь на рейс %s у стойки или в автомате." % t["no"], false)
	elif Game.weapons.size() > 1 or not Game.weapons.has("fists") and not Game.weapons.is_empty():
		world.hud.open_menu("Контроль: в ручной клади оружие", [
			{"text": "Сдать оружие в багаж (вернут на ленте в аэропорту прилёта)", "act": func() -> void:
				world.hud.close_menu()
				Air.pack(t)
				world.player._update_weapon_mesh()
				_through(t)},
			{"text": "Вернуться", "act": func() -> void: world.hud.close_menu()}])
	else:
		_through(t)

func _through(t: Dictionary) -> void:
	security = true
	Audio.play("beep_high", -4.0)
	talk("Охрана", "Проходите. Рейс %s, выход %s — вверх по лестнице." % [t["no"], Air.gate_name(id, t["g0"])])

# ------------------------------------------------------------------ luggage
func belt_text() -> String:
	if Air.bags_at(id).is_empty():
		return ""
	return "Забрать свой багаж (%d)" % Air.bags_at(id).size()

func belt() -> void:
	var n := Air.take_bags(id)
	if n > 0:
		world.player._update_weapon_mesh()
		world.player.play_emote("lift", 1.2)
		Audio.play("pickup")
		say("Багаж получен: %d" % n)

func lost_text() -> String:
	return "Розыск багажа: забрать свой" if not Air.bags_at(id).is_empty() else "Розыск багажа"

func lost() -> void:
	if Air.bags_at(id).is_empty():
		talk("Розыск багажа", "Вашего багажа у нас нет. Проверьте ленту в зале прилёта.")
	else:
		belt()

# ------------------------------------------------------------------ gates
func gate_text(g: int) -> String:
	var t := ticket()
	if t.is_empty() or int(t["g0"]) != g:
		var f := at_gate(g)
		return "Выход %s: рейс %s" % [Air.gate_name(id, g), f["no"]] if not f.is_empty() else ""
	if gate_open == g:
		return ""
	return "Посадка на рейс %s: показать талон" % t["no"]

func gate(g: int) -> void:
	var t := ticket()
	if t.is_empty() or int(t["g0"]) != g:
		var f := at_gate(g)
		if not f.is_empty():
			talk("Дежурный у выхода", "Здесь рейс %s, %s. Ваш выход — другой." % [f["no"], Air.PORT_NAME[f["to"]]] if not t.is_empty() else "Здесь рейс %s, %s. Нужен посадочный талон." % [f["no"], Air.PORT_NAME[f["to"]]])
		return
	if String(t["state"]) != "checked":
		say("Сначала зарегистрируйтесь: стойка «Стыковочные рейсы» здесь, наверху.", false)
		return
	var dep := float(t["t0"]) + Air.late_of(t)
	var opens := dep - Air.BOARD + board_turn(t)
	if Air.now() < opens:
		world.hud.open_menu("Посадка начнётся в %s" % Air.clock(opens), [
			{"text": "Подождать до посадки (%s)" % PhoneData.time_text(opens - Air.now()), "act": func() -> void:
				world.hud.close_menu()
				wait(opens - Air.now() + 0.01)},
			{"text": "Погулять по аэропорту", "act": func() -> void: world.hud.close_menu()}])
		return
	gate_open = g
	aw.expect(t)
	Audio.play("beep_high", -4.0)
	talk("Дежурный у выхода", {"eco": "Место %s. Приятного полёта!", "biz": "Добро пожаловать! Ваше место %s, бизнес-класс.", "first": "Рады вас видеть! Ваша каюта %s, первый класс."}[t["cls"]] % t["seat"])

## those of the first class go in first, then business and the holders of cards, then everybody
func board_turn(t: Dictionary) -> float:
	if String(t["cls"]) == "first":
		return 0.0
	return 0.08 if String(t["cls"]) == "biz" or Air.status_of() != "" else 0.2

# ------------------------------------------------------------------ the lounge
func lounge_ok() -> bool:
	if lounge_paid == Game.day or Air.status_of() in ["gold", "platinum"]:
		return true
	var t := Air.next_ticket(id)
	return not t.is_empty() and String(t["cls"]) != "eco"

func lounge_text() -> String:
	return "" if lounge_ok() or here().z < 64.0 else "Бизнес-зал: войти за $%s" % Life.fmt(LOUNGE)

const LOUNGE := 60

func lounge() -> void:
	if Game.spend(LOUNGE, "Бизнес-зал"):
		lounge_paid = Game.day
		say("Добро пожаловать в бизнес-зал!")
		Audio.play("cash", -4.0)
	else:
		say("Не хватает денег.", false)

func buffet() -> void:
	world.player.play_emote("eat", 2.0)
	say("Угощение за счёт заведения: +%d здоровья" % Game.heal(40.0))

# ------------------------------------------------------------------ cafés, shops, hotel, taxi
const MENU := [["Кофе", 4, 10], ["Круассан", 5, 15], ["Сэндвич с тунцом", 9, 25], ["Паста", 16, 40], ["Стейк дня", 32, 70], ["Свежий сок", 6, 15]]
const GOODS := {
	"duty": [["Духи «Бриз»", 85, "perfume"], ["Шоколад «Семь морей»", 18, "choco"], ["Солнечные очки", 120, "shades"], ["Наручные часы «Аэро»", 950, "watch"], ["Чемодан «Глобус»", 260, "case"]],
	"books": [["Газета «Вестник Мирадо»", 2, "news"], ["Журнал «Небо»", 6, "sky"], ["Роман «Последний рейс»", 14, "novel"], ["Карта островов", 9, "chart"], ["Подушка для полёта", 22, "pillow"]],
}
const MAGNET := {"": "Мост Сан-Мирадо", "aurora": "Башня Авроры", "sapphire": "Лагуна Сапфир-Бэй", "palma": "Пальма Пальмейры", "fuego": "Вулкан Фуэго"}

func cafe(nm: String) -> void:
	world.interactions._food_menu(nm, MENU)

func bought() -> Dictionary:
	var s := Air.st()
	if not s.has("things"):
		s["things"] = {}
	return s["things"]

func shop(which: String, nm: String) -> void:
	var items := []
	var list: Array = GOODS.get(which, [])
	if which == "gift":
		list = [["Магнит «%s»" % MAGNET[id], 12, "magnet_" + id], ["Открытка: %s" % Air.PORT_NAME[id], 4, "card_" + id], ["Футболка: %s" % Air.PORT_NAME[id], 28, "shirt_" + id], ["Модель самолёта", 65, "model_" + id]]
	for g: Array in list:
		var n := int(bought().get(g[2], 0))
		items.append({"text": "%s%s" % [g[0], "  (есть: %d)" % n if n > 0 else ""], "price": int(g[1]), "act": func() -> void:
			if Game.spend(int(g[1]), String(g[0])):
				bought()[g[2]] = n + 1
				Audio.play("cash", -4.0)
				if String(g[2]).begins_with("magnet_"):
					var have := MAGNET.keys().filter(func(q: String) -> bool: return bought().has("magnet_" + q)).size()
					say("Магнитов в коллекции: %d из %d" % [have, MAGNET.size()])
					if have == MAGNET.size() and not bool(Air.st().get("magnets", false)):
						Air.st()["magnets"] = true
						Game.add_money(5000, "Коллекция магнитов")
						say("Вся коллекция собрана! Журнал «Небо» платит $5 000 за историю о ней.", true, 6.0)
						Progress.add_xp(400, "life")
				else:
					say("Куплено: %s" % g[0])
				world.hud.close_menu()
				shop(which, nm)
			else:
				say("Не хватает денег.", false)})
	world.hud.open_menu(nm, items)

const HOTEL := 140

func hotel() -> void:
	world.hud.open_menu(String(th["hotel"]), [
		{"text": "Номер на 8 часов: выспаться и сохраниться", "price": HOTEL, "act": func() -> void:
			if Game.wanted > 0:
				say("В розыске номер не сдадут.", false)
			elif Game.spend(HOTEL, "Отель в аэропорту"):
				world.hud.close_menu()
				world.interactions._sleep_and_save()
			else:
				say("Не хватает денег.", false)},
		{"text": "Капсула на 3 часа: отдохнуть", "price": 45, "act": func() -> void:
			if Game.spend(45, "Отель в аэропорту"):
				world.hud.close_menu()
				Game.heal(60.0)
				wait(3.0)
			else:
				say("Не хватает денег.", false)}])

func taxi() -> void:
	world.hud._phone_taxi()

## the place where those who come by air appear when no bridge can be used: the hall of arrivals
func arrival_spot() -> Transform3D:
	return fr * Transform3D(Basis(Vector3.UP, PI), Vector3(m * 34.0, F1 + 0.1, 54.0))
