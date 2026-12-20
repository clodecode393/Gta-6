class_name Railway
extends Node3D
## Elevated railway along the main avenue (z = 0): from Корал-Бич in the east through Даунтаун, across the
## river between the towers of the grand bridge, through Ржавый квартал and Палм-Вэлли out to Пуэбло-Секо
## in the desert. Two push-pull trains shuttle back and forth on their own tracks and stop at every
## station. On a platform the player can wait for a train, board it, ride and get off at another station.

const DECK_Y := WorldGen.CITY_Y + 9.5       # rail level
const X_EAST := 1960.0
const X_WEST := -4000.0
const TRACKS := [-2.4, 2.4]                 # north track (train 0), south track (train 1)
const DECK_HW := 4.4
const PLAT_IN := 4.0
const PLAT_OUT := 7.6
const PLAT_HALF := 40.0
const PLAT_TOP := DECK_Y + 0.9
const COL_Z := 9.7                          # portal columns stand on the sidewalks
const CAR_LEN := 16.0
const CAR_GAP := 1.0
const CARS := 4
const VMAX := 30.0                          # 108 km/h
const ACC := 0.8
const DWELL := 20.0
const DWELL_END := 30.0
const STAIR_SLOPE := 0.6                    # ~34°, walkable
const STAIR_W := 1.8

var world: GameWorld
var gen: WorldGen
var col: StaticCollider
var trains: Array = []      # {cars: Array[AnimatableBody3D], track: int, offset: float, x, v, stop, snd, horn_t}
var clock := 0.0
var cycle := 0.0
var _segs: Array = []       # [t0, dur, x0, x1, stop index or -1]
var _xs: Array[float] = []
var _names: Array[String] = []
var _ride := {}             # {train: Dictionary, car: Node3D}
var _mat: ShaderMaterial

func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen
	for st in WorldGen.RAIL_STATIONS:
		_xs.append(float(st[0]))
		_names.append(String(st[1]))
	col = w.builder.new_collider(self, Layers.WORLD)
	_mat = Mats.shader_mat("train")
	_build_schedule()
	_build_viaduct()
	_build_stations()
	for k in TRACKS.size():
		trains.append(_make_train(k, cycle * 0.5 * k + 7.0))
	_physics_process(0.0)

# ------------------------------------------------------------------ timetable
## A train runs station to station with a trapezoid speed profile and waits at each of them; one cycle is
## the trip from the east end to the west end and back. Its position is a function of the clock only.
func _build_schedule() -> void:
	var order: Array[int] = []
	for i in _xs.size():
		order.append(i)
	for i in range(_xs.size() - 2, 0, -1):
		order.append(i)
	var t := 0.0
	for k in order.size():
		var si := order[k]
		var dw := DWELL_END if si == 0 or si == _xs.size() - 1 else DWELL
		_segs.append([t, dw, _xs[si], _xs[si], si])
		t += dw
		var nx := order[(k + 1) % order.size()]
		var rt := _run_time(absf(_xs[nx] - _xs[si]))
		_segs.append([t, rt, _xs[si], _xs[nx], -1])
		t += rt
	cycle = t

func _run_time(d: float) -> float:
	var ta := VMAX / ACC
	var da := 0.5 * ACC * ta * ta
	if 2.0 * da >= d:
		return 2.0 * sqrt(d / ACC)
	return 2.0 * ta + (d - 2.0 * da) / VMAX

## distance covered and speed after time t on a run of length d
func _run_at(d: float, t: float) -> Vector2:
	var total := _run_time(d)
	var vpk := minf(VMAX, sqrt(d * ACC))
	var ta := vpk / ACC
	if t < ta:
		return Vector2(0.5 * ACC * t * t, ACC * t)
	if t > total - ta:
		var tr := total - t
		return Vector2(d - 0.5 * ACC * tr * tr, ACC * tr)
	return Vector2(0.5 * ACC * ta * ta + vpk * (t - ta), vpk)

## [x, signed speed, station index while standing (else -1), seconds of standing left]
func state_at(t: float) -> Array:
	var tt := fposmod(t, cycle)
	for sg in _segs:
		var t0: float = sg[0]
		var dur: float = sg[1]
		if tt < t0 + dur:
			var x0: float = sg[2]
			var x1: float = sg[3]
			if int(sg[4]) >= 0:
				return [x0, 0.0, int(sg[4]), t0 + dur - tt]
			var r := _run_at(absf(x1 - x0), tt - t0)
			var sgn := signf(x1 - x0)
			return [x0 + sgn * r.x, sgn * r.y, -1, 0.0]
	return [_xs[0], 0.0, 0, 0.0]

## clock time (from now) until the train on `track` next stands at station `si`
func wait_for(track: int, si: int) -> float:
	var off: float = trains[track]["offset"]
	var tt := fposmod(clock + off, cycle)
	var best := 1e9
	for sg in _segs:
		if int(sg[4]) == si:
			var dt := fposmod(float(sg[0]) - tt, cycle)
			best = minf(best, dt)
	return best

func _physics_process(delta: float) -> void:
	clock += delta
	for tr in trains:
		var st := state_at(clock + float(tr["offset"]))
		var was: int = tr["stop"]
		tr["x"] = st[0]
		tr["v"] = st[1]
		tr["stop"] = st[2]
		var z: float = TRACKS[int(tr["track"])]
		var cars: Array = tr["cars"]
		for i in cars.size():
			var cx: float = float(st[0]) + (i - (CARS - 1) * 0.5) * (CAR_LEN + CAR_GAP)
			(cars[i] as AnimatableBody3D).global_position = Vector3(cx, DECK_Y, z)
		var snd: AudioStreamPlayer3D = tr["snd"]
		if snd:
			var sp := absf(float(st[1]))
			snd.volume_db = lerpf(-30.0, 0.0, clampf(sp / 12.0, 0.0, 1.0))
			snd.pitch_scale = 0.6 + 0.6 * clampf(sp / VMAX, 0.0, 1.0)
		if was >= 0 and int(st[2]) < 0:
			# departure: two blasts of the horn when someone may hear it
			if world.player and world.player.global_position.distance_to(Vector3(float(st[0]), DECK_Y, z)) < 400.0:
				Audio.play_at(_horn_sound(), Vector3(float(st[0]), DECK_Y + 3.0, z), 2.0, 1.0, 600.0)

func _horn_sound() -> String:
	return "train_horn" if ResourceLoader.exists("res://assets/audio/train_horn.ogg") else "horn_truck"

# ------------------------------------------------------------------ player: wait, board, ride, get off
## the platform the player stands on: [station index, track index] or [] (north platform = north track)
func _platform_of(p: Vector3) -> Array:
	if p.y < PLAT_TOP - 1.2 or p.y > PLAT_TOP + 3.0 or absf(p.z) > PLAT_OUT + 0.6 or absf(p.z) < PLAT_IN - 1.5:
		return []
	for i in _xs.size():
		if absf(p.x - _xs[i]) < PLAT_HALF + 1.0:
			return [i, 0 if p.z < 0.0 else 1]
	return []

func riding() -> bool:
	if not _ride.is_empty() and world.player.train_car == null:
		_ride = {}   # the ride ended some other way (death, teleport)
	return not _ride.is_empty()

func prompt_text() -> String:
	var pl := world.player
	if pl == null or pl.dead:
		return ""
	if riding():
		var tr: Dictionary = _ride["train"]
		var si: int = tr["stop"]
		if si >= 0:
			return "Выйти: станция «%s»" % _names[si]
		return ""
	var pf := _platform_of(pl.global_position)
	if pf.is_empty():
		return ""
	var tr2: Dictionary = trains[int(pf[1])]
	if int(tr2["stop"]) == int(pf[0]):
		return "Сесть в поезд — %s" % _direction_text(tr2, int(pf[0]))
	var wt := wait_for(int(pf[1]), int(pf[0]))
	return "Поезд через %d:%02d — подождать" % [int(wt) / 60, int(wt) % 60]

## where the train standing at station si goes next
func _direction_text(tr: Dictionary, si: int) -> String:
	var st := state_at(clock + float(tr["offset"]) + float(state_at(clock + float(tr["offset"]))[3]) + 2.0)
	var dir := signf(float(st[1]))
	if dir == 0.0:
		dir = -1.0 if si == 0 else 1.0
	return "до «%s»" % (_names[_names.size() - 1] if dir < 0.0 else _names[0])

func interact() -> void:
	var pl := world.player
	if riding():
		var tr: Dictionary = _ride["train"]
		var si: int = tr["stop"]
		if si < 0:
			return
		var z: float = TRACKS[int(tr["track"])]
		var side := signf(z)
		var car: Node3D = _ride["car"]
		_ride = {}
		pl.leave_train(Vector3(car.global_position.x, PLAT_TOP + 0.2, side * (PLAT_IN + 1.8)), PI * 0.5 if side < 0.0 else -PI * 0.5)
		world.hud.notify("Станция «%s»" % _names[si], 2.5)
		return
	var pf := _platform_of(pl.global_position)
	if pf.is_empty():
		return
	var tr2: Dictionary = trains[int(pf[1])]
	if int(tr2["stop"]) == int(pf[0]):
		# the car nearest to the player
		var best: Node3D = null
		var bd := 1e9
		for c in tr2["cars"]:
			var d := absf((c as Node3D).global_position.x - pl.global_position.x)
			if d < bd:
				bd = d
				best = c
		_ride = {"train": tr2, "car": best}
		pl.board_train(best)
		world.hud.notify("Вы в поезде. На станциях: [%s] — выйти" % Settings.binding_text("interact"), 3.5)
		return
	# wait for the next train (the time passes in a blink)
	var wt := wait_for(int(pf[1]), int(pf[0]))
	await world.hud.fade(1.0, 0.35)
	clock += wt + 1.0
	Game.time_hours = fmod(Game.time_hours + wt * 24.0 / Game.DAY_LENGTH_SEC, 24.0)
	_physics_process(0.0)
	await world.hud.fade(0.0, 0.35)

# ------------------------------------------------------------------ trains
func _make_train(track: int, offset: float) -> Dictionary:
	var cars: Array = []
	var cab := _car_mesh(true)
	var mid := _car_mesh(false)
	for i in CARS:
		var b := AnimatableBody3D.new()
		b.name = "Train%d_%d" % [track, i]
		b.sync_to_physics = true
		b.collision_layer = Layers.VEHICLE
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.0, 3.3, CAR_LEN)
		cs.shape = box
		cs.position = Vector3(0, 2.55, 0)
		cs.rotation.y = PI * 0.5
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		var end := i == 0 or i == CARS - 1
		mi.mesh = cab if end else mid
		mi.material_override = _mat
		# the cars run along x; the mesh is modelled along z with the cab at -z
		mi.rotation.y = PI * 0.5 if i == 0 else -PI * 0.5
		mi.visibility_range_end = 1600.0
		b.add_child(mi)
		add_child(b)
		b.global_position = Vector3(0, DECK_Y, TRACKS[track])
		cars.append(b)
	var snd := Audio.make_emitter(cars[1], "train_loop" if ResourceLoader.exists("res://assets/audio/train_loop.ogg") else "engine_truck", -30.0, 260.0)
	snd.play()
	return {"cars": cars, "track": track, "offset": offset, "x": 0.0, "v": 0.0, "stop": -1, "snd": snd}

## one car modelled along z (cab end at -z): white body, red stripe, window band (lit at night, see
## train.gdshader: COLOR.a 0 = window, 0.5 = lamp), doors, roof gear, bogies
func _car_mesh(cab: bool) -> ArrayMesh:
	var mb := MeshBuilder.new()
	var L := CAR_LEN
	var W := 3.0
	var hl := L * 0.5
	var nose := 2.2 if cab else 0.0
	mb.col = Color(0.92, 0.92, 0.9)
	mb.add_box(Vector3(-W * 0.5, 0.9, -hl + nose), Vector3(W * 0.5, 4.1, hl))
	mb.col = Color(0.55, 0.57, 0.6)
	mb.add_box(Vector3(-W * 0.5 + 0.25, 4.1, -hl + nose + 0.3), Vector3(W * 0.5 - 0.25, 4.35, hl - 0.3))
	mb.add_box(Vector3(-0.6, 4.35, -1.5), Vector3(0.6, 4.7, 1.5))
	# red stripe and the window band on both sides
	for sd: float in [-1.0, 1.0]:
		var x0 := sd * (W * 0.5 + 0.015)
		mb.col = Color(0.78, 0.12, 0.1)
		mb.add_box(Vector3(minf(x0, x0 - sd * 0.03), 1.55, -hl + nose + 0.2), Vector3(maxf(x0, x0 - sd * 0.03), 1.85, hl - 0.2))
		mb.col = Color(0.12, 0.15, 0.2, 0.0)
		mb.add_box(Vector3(minf(x0, x0 - sd * 0.03), 2.25, -hl + nose + 0.8), Vector3(maxf(x0, x0 - sd * 0.03), 3.35, hl - 0.8))
		mb.col = Color(0.42, 0.44, 0.48)
		for dz: float in [-L * 0.25, L * 0.25]:
			mb.add_box(Vector3(minf(x0, x0 - sd * 0.035) - sd * 0.005, 1.1, dz - 0.75), Vector3(maxf(x0, x0 - sd * 0.035) + sd * 0.005, 3.5, dz + 0.75))
	# gangway at the inner ends
	mb.col = Color(0.2, 0.2, 0.22)
	mb.add_box(Vector3(-0.9, 1.0, hl), Vector3(0.9, 3.6, hl + 0.5))
	if not cab:
		mb.add_box(Vector3(-0.9, 1.0, -hl - 0.5), Vector3(0.9, 3.6, -hl))
	else:
		# sloped nose with a windscreen, headlights and a red stripe
		mb.col = Color(0.92, 0.92, 0.9)
		mb.add_box(Vector3(-W * 0.5, 0.9, -hl + 0.6), Vector3(W * 0.5, 2.4, -hl + nose))
		mb.col = Color(0.1, 0.12, 0.15)
		mb.add_quad(Vector3(-W * 0.5 + 0.1, 2.4, -hl + 0.6), Vector3(W * 0.5 - 0.1, 2.4, -hl + 0.6), Vector3(W * 0.5 - 0.1, 4.0, -hl + nose),
			Vector3(-W * 0.5 + 0.1, 4.0, -hl + nose), Vector3(0, 0.6, -1).normalized())
		mb.col = Color(0.92, 0.92, 0.9)
		for sd2: float in [-1.0, 1.0]:
			mb.add_tri(Vector3(sd2 * W * 0.5, 2.4, -hl + 0.6), Vector3(sd2 * W * 0.5, 4.1, -hl + nose), Vector3(sd2 * W * 0.5, 2.4, -hl + nose), Vector3(sd2, 0, 0))
		mb.col = Color(0.78, 0.12, 0.1)
		mb.add_box(Vector3(-W * 0.5 - 0.01, 1.55, -hl + 0.58), Vector3(W * 0.5 + 0.01, 1.85, -hl + nose))
		mb.col = Color(1.0, 0.97, 0.85, 0.5)
		for sd3: float in [-1.0, 1.0]:
			mb.add_box(Vector3(sd3 * 1.0 - 0.22, 1.2, -hl + 0.55), Vector3(sd3 * 1.0 + 0.22, 1.45, -hl + 0.6))
	# bogies with wheels
	for bz: float in [-hl + 3.0, hl - 3.0]:
		mb.col = Color(0.16, 0.16, 0.17)
		mb.add_box(Vector3(-1.1, 0.25, bz - 1.4), Vector3(1.1, 0.9, bz + 1.4))
		mb.col = Color(0.3, 0.3, 0.32)
		for wz: float in [-0.9, 0.9]:
			for wx: float in [-0.78, 0.78]:
				mb.add_cylinder(Vector3(wx - 0.08, 0.45, bz + wz), Vector3(wx + 0.08, 0.45, bz + wz), 0.45, 0.45, 10)
	return mb.commit(null, null)

# ------------------------------------------------------------------ viaduct
func _station_near(x: float, r: float) -> int:
	for i in _xs.size():
		if absf(x - _xs[i]) < r:
			return i
	return -1

func _build_viaduct() -> void:
	var conc_mat := Mats.get_mat("concrete")
	var x := X_WEST
	while x < X_EAST - 0.5:
		var x1 := minf(x + 480.0, X_EAST)
		var conc := MeshBuilder.new()
		var bed := MeshBuilder.new()
		conc.col = Color(1, 1, 1)
		# deck girder
		conc.add_box(Vector3(x, DECK_Y - 1.3, -DECK_HW), Vector3(x1, DECK_Y - 0.1, DECK_HW))
		col.add_aabb(Vector3(x, DECK_Y - 1.3, -DECK_HW), Vector3(x1, DECK_Y - 0.1, DECK_HW))
		# parapets, open where the platforms are
		var runs := [[x, x1]]
		for sx in _xs:
			var nr := []
			for r in runs:
				var a: float = r[0]
				var b: float = r[1]
				if sx + PLAT_HALF <= a or sx - PLAT_HALF >= b:
					nr.append(r)
				else:
					if sx - PLAT_HALF > a:
						nr.append([a, sx - PLAT_HALF])
					if sx + PLAT_HALF < b:
						nr.append([sx + PLAT_HALF, b])
			runs = nr
		for r in runs:
			for sd: float in [-1.0, 1.0]:
				var z0 := sd * (DECK_HW - 0.3)
				var z1 := sd * DECK_HW
				conc.add_box(Vector3(r[0], DECK_Y - 0.1, minf(z0, z1)), Vector3(r[1], DECK_Y + 1.0, maxf(z0, z1)))
				col.add_aabb(Vector3(r[0], DECK_Y - 0.1, minf(z0, z1)), Vector3(r[1], DECK_Y + 1.0, maxf(z0, z1)))
		# ballast beds and rails
		for tz: float in TRACKS:
			bed.col = Color(0.33, 0.31, 0.29)
			bed.add_box(Vector3(x, DECK_Y - 0.1, tz - 1.5), Vector3(x1, DECK_Y + 0.12, tz + 1.5))
			bed.col = Color(0.42, 0.4, 0.38)
			for rz: float in [-0.75, 0.75]:
				bed.add_box(Vector3(x, DECK_Y + 0.12, tz + rz - 0.05), Vector3(x1, DECK_Y + 0.3, tz + rz + 0.05))
			# sleepers every 1.2 m are a single texture-free strip pattern: short dark boxes
			bed.col = Color(0.25, 0.22, 0.2)
			var sx2 := x + 0.6
			while sx2 < x1:
				bed.add_box(Vector3(sx2 - 0.13, DECK_Y + 0.12, tz - 1.3), Vector3(sx2 + 0.13, DECK_Y + 0.2, tz + 1.3))
				sx2 += 1.2
		# lights under the deck edges (the avenue below has no street lamps of its own)
		bed.col = Color(1.0, 0.86, 0.62, 0.5)
		var lx := x + 15.0
		while lx < x1:
			for sd2: float in [-1.0, 1.0]:
				bed.add_box(Vector3(lx - 0.6, DECK_Y - 1.36, sd2 * (DECK_HW - 0.4) - 0.15), Vector3(lx + 0.6, DECK_Y - 1.3, sd2 * (DECK_HW - 0.4) + 0.15))
			lx += 30.0
		var mi := MeshInstance3D.new()
		mi.mesh = conc.commit(null, conc_mat)
		mi.visibility_range_end = 2600.0
		add_child(mi)
		var mi2 := MeshInstance3D.new()
		mi2.mesh = bed.commit(null, _mat)
		mi2.visibility_range_end = 900.0
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi2)
		x = x1
	# portal frames: two columns on the sidewalks and a cross beam, two per block, none on the junctions
	var cols: Array[float] = []
	for k in range(floori(X_WEST / WorldGen.GRID), ceili(X_EAST / WorldGen.GRID) + 1):
		for off: float in [30.0, 90.0]:
			var cx := k * WorldGen.GRID + off
			if cx < X_WEST + 8.0 or cx > X_EAST - 8.0 or absf(cx - WorldGen.RIVER_X) < 110.0 or _station_near(cx, 46.0) >= 0:
				continue
			cols.append(cx)
	for sx3 in _xs:
		cols.append(sx3 - 30.0)
		cols.append(sx3 + 10.0)
	var pc := MeshBuilder.new()
	pc.col = Color(1, 1, 1)
	for cx in cols:
		for sd: float in [-1.0, 1.0]:
			var g := gen.height_at(cx, sd * COL_Z)
			pc.add_box(Vector3(cx - 0.45, g - 0.5, sd * COL_Z - 0.45), Vector3(cx + 0.45, DECK_Y - 2.3, sd * COL_Z + 0.45))
			col.add_aabb(Vector3(cx - 0.45, g - 0.5, sd * COL_Z - 0.45), Vector3(cx + 0.45, DECK_Y - 2.3, sd * COL_Z + 0.45))
		pc.add_box(Vector3(cx - 0.6, DECK_Y - 2.3, -COL_Z - 0.5), Vector3(cx + 0.6, DECK_Y - 1.3, COL_Z + 0.5))
		col.add_aabb(Vector3(cx - 0.6, DECK_Y - 2.3, -COL_Z - 0.5), Vector3(cx + 0.6, DECK_Y - 1.3, COL_Z + 0.5))
	# buffer stops at both ends
	for ex: float in [X_WEST, X_EAST]:
		var s := -1.0 if ex == X_WEST else 1.0
		pc.add_box(Vector3(minf(ex, ex - s * 1.2), DECK_Y - 0.1, -DECK_HW), Vector3(maxf(ex, ex - s * 1.2), DECK_Y + 1.6, DECK_HW))
		col.add_aabb(Vector3(minf(ex, ex - s * 1.2), DECK_Y - 0.1, -DECK_HW), Vector3(maxf(ex, ex - s * 1.2), DECK_Y + 1.6, DECK_HW))
	var pmi := MeshInstance3D.new()
	pmi.mesh = pc.commit(null, Mats.get_mat("concrete"))
	pmi.visibility_range_end = 2600.0
	add_child(pmi)

# ------------------------------------------------------------------ stations
func _build_stations() -> void:
	var conc := MeshBuilder.new()
	var deco := MeshBuilder.new()
	conc.col = Color(1, 1, 1)
	for k in _xs.size():
		var cx := _xs[k]
		for sd: float in [-1.0, 1.0]:
			var zi := sd * PLAT_IN
			var zo := sd * PLAT_OUT
			# platform slab with a yellow safety line
			_solid(conc, Vector3(cx - PLAT_HALF, DECK_Y - 1.3, minf(zi, zo)), Vector3(cx + PLAT_HALF, PLAT_TOP, maxf(zi, zo)))
			deco.col = Color(0.95, 0.8, 0.1)
			deco.add_box(Vector3(cx - PLAT_HALF, PLAT_TOP, minf(zi, zi + sd * 0.35)), Vector3(cx + PLAT_HALF, PLAT_TOP + 0.01, maxf(zi, zi + sd * 0.35)))
			# back railing, open at the stair landing (east end)
			_solid(conc, Vector3(cx - PLAT_HALF, PLAT_TOP, minf(zo, zo - sd * 0.15)), Vector3(cx + 21.0, PLAT_TOP + 1.1, maxf(zo, zo - sd * 0.15)))
			_solid(conc, Vector3(cx + 27.0, PLAT_TOP, minf(zo, zo - sd * 0.15)), Vector3(cx + PLAT_HALF, PLAT_TOP + 1.1, maxf(zo, zo - sd * 0.15)))
			_solid(conc, Vector3(cx - PLAT_HALF - 0.15, PLAT_TOP, minf(zi, zo)), Vector3(cx - PLAT_HALF, PLAT_TOP + 1.1, maxf(zi, zo)))
			# canopy on posts with lamps underneath
			deco.col = Color(0.35, 0.37, 0.4)
			var px := cx - PLAT_HALF + 4.0
			while px < cx + PLAT_HALF:
				deco.add_box(Vector3(px - 0.1, PLAT_TOP, sd * (PLAT_OUT - 0.5) - 0.1), Vector3(px + 0.1, PLAT_TOP + 3.3, sd * (PLAT_OUT - 0.5) + 0.1))
				px += 9.0
			deco.add_box(Vector3(cx - PLAT_HALF + 2.0, PLAT_TOP + 3.3, minf(sd * 3.9, zo)), Vector3(cx + PLAT_HALF - 2.0, PLAT_TOP + 3.5, maxf(sd * 3.9, zo)))
			deco.col = Color(1.0, 0.92, 0.75, 0.5)
			var lx := cx - PLAT_HALF + 6.0
			while lx < cx + PLAT_HALF - 4.0:
				deco.add_box(Vector3(lx - 1.0, PLAT_TOP + 3.24, sd * 5.8 - 0.12), Vector3(lx + 1.0, PLAT_TOP + 3.3, sd * 5.8 + 0.12))
				lx += 8.0
			# benches
			deco.col = Color(0.45, 0.3, 0.2)
			for bx: float in [-24.0, -8.0, 8.0]:
				deco.add_box(Vector3(cx + bx - 1.0, PLAT_TOP + 0.42, sd * 6.9 - 0.25), Vector3(cx + bx + 1.0, PLAT_TOP + 0.5, sd * 6.9 + 0.25))
				deco.add_box(Vector3(cx + bx - 1.0, PLAT_TOP, sd * 6.9 - 0.05), Vector3(cx + bx + 1.0, PLAT_TOP + 0.42, sd * 6.9 + 0.05))
			# landing from the platform over the sidewalk, and the stairs down to the street (east)
			var zl0 := sd * PLAT_OUT
			var zl1 := sd * (COL_Z + 1.2)
			_solid(conc, Vector3(cx + 21.0, DECK_Y - 1.0, minf(zl0, zl1)), Vector3(cx + 27.0, PLAT_TOP, maxf(zl0, zl1)))
			_stairs(conc, cx + 27.0, sd * (COL_Z + 0.1), sd)
			# station name: on the platform facing the track, and above the foot of the stairs
			_sign(Vector3(cx - 12.0, PLAT_TOP + 2.6, sd * (PLAT_OUT - 0.1)), PI if sd > 0.0 else 0.0, "🚉 " + _names[k], 120)
			var foot := cx + 27.0 + (PLAT_TOP - (gen.height_at(cx + 40.0, sd * 10.0) + 0.15)) / tan(STAIR_SLOPE)
			_sign(Vector3(foot + 2.5, WorldGen.CITY_Y + 4.2, sd * (COL_Z + 2.4)), PI * 0.5 if sd < 0.0 else -PI * 0.5, "🚉 Станция «%s»" % _names[k], 80)
	var mi := MeshInstance3D.new()
	mi.mesh = conc.commit(null, Mats.get_mat("concrete"))
	mi.visibility_range_end = 2000.0
	add_child(mi)
	var mi2 := MeshInstance3D.new()
	mi2.mesh = deco.commit(null, _mat)
	mi2.visibility_range_end = 900.0
	add_child(mi2)

func _solid(mb: MeshBuilder, mn: Vector3, mx: Vector3) -> void:
	mb.add_box(mn, mx)
	col.add_aabb(mn, mx)

## straight stairs going down eastwards from x_top (platform level) to the sidewalk, centred on zc
func _stairs(mb: MeshBuilder, x_top: float, zc: float, sd: float) -> void:
	var bottom := gen.height_at(x_top + 12.0, zc) + 0.15
	var rise := PLAT_TOP - bottom
	var run := rise / tan(STAIR_SLOPE)
	var n := int(ceil(rise / 0.18))
	var tread := run / n
	for i in n:
		var top := PLAT_TOP - (i + 1) * (rise / n)
		var x0 := x_top + i * tread
		mb.add_box(Vector3(x0, top - 0.3, zc - STAIR_W * 0.5), Vector3(x0 + tread, top, zc + STAIR_W * 0.5))
	# walkable slope for the physics (the steps are only a look)
	var tp := Vector2(x_top, PLAT_TOP)
	var bp := Vector2(x_top + run, bottom)
	var d := (bp - tp).normalized()
	var nrm := Vector2(-d.y, d.x)
	if nrm.y < 0.0:
		nrm = -nrm
	var length := tp.distance_to(bp)
	var th := 0.4
	var c := (tp + bp) * 0.5 - nrm * th * 0.5
	var basis := Basis(Vector3(d.x, d.y, 0), Vector3(nrm.x, nrm.y, 0), Vector3(0, 0, 1))
	col.add_box(Transform3D(basis, Vector3(c.x, c.y, zc)), Vector3(length, th, STAIR_W))
	# hand rails
	for e: float in [-1.0, 1.0]:
		var z := zc + e * (STAIR_W * 0.5 + 0.05)
		mb.add_box_t(Transform3D(basis, Vector3((tp.x + bp.x) * 0.5, (tp.y + bp.y) * 0.5 + 0.9, z)), Vector3(length, 0.06, 0.06))

func _sign(pos: Vector3, yaw: float, text: String, size: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.012
	l.outline_size = 12
	l.modulate = Color(1.0, 0.95, 0.75)
	l.position = pos
	l.rotation.y = yaw
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y   # readable from both sides (never mirrored)
	l.visibility_range_end = 160.0
	add_child(l)
