class_name Railway
extends Node3D
## High-speed railway (WorldGen.HSR_PTS) on its own viaduct, never above a street: from Пуэбло-Секо in the
## desert past the airport, out over the sea along the south and east coasts and across the strait to the
## island Лагуна. Sharp-nosed bullet trains (up to 350 km/h) go round: out on the right-hand track, back on the
## other one, changing over before or behind the last platforms. Two are the city's, up to four the player's (Rail).
## On a platform the player can wait for a train, ride it and get off at another station - or hang on to
## the outside of a car like a train surfer (and very likely slip off).

const DECK_Y := 16.0                 # rail level: 12 m over the land, 16 m over the sea
const TRACKS := [-2.4, 2.4]          # left / right of the direction of travel (train 0, train 1)
const DECK_HW := 4.6
const PLAT_IN := 4.1
const PLAT_OUT := 7.8
const PLAT_HALF := 80.0              # 160 m platforms
const PLAT_TOP := DECK_Y + 1.1
const CAR_LEN := 25.0
const CAR_GAP := 0.8
const CARS := 6
const NOSE := 11.0                   # the long pointed nose of the end cars
const VMAX := 97.0                   # 350 km/h
const ACC := 1.9
const DWELL := 25.0
const DWELL_END := 35.0
const STAIR_SLOPE := 0.6             # ~34°, walkable
const STAIR_W := 2.0
const PIER_STEP := 40.0
const PLACES := 6                    # so many trains fit into the timetable at even distances
const X_NEAR := 92.0                 # the cross-over: so far from the middle of the last platforms
const X_FAR := 262.0

var world: GameWorld
var gen: WorldGen
var col: StaticCollider
var trains: Array = []      # {cars, slot, offset, s, v, stop, seg, snd, own, look, kinds, hand}
var trip: RailTrip = null   # the player's ride
var clock := 0.0
var cycle := 0.0
var length := 0.0
var _segs: Array = []       # [t0, dur, s0, s1, stop index or -1]
var _pts := PackedVector2Array()
var _cum := PackedFloat32Array()
var _st_s: Array[float] = []
var _st_c: Array[Vector2] = []
var _names: Array[String] = []
var _hang := {}             # train surfing: {train, car, local, grip, jolt_in, jolt_left}
var _mat: ShaderMaterial
var _rev := -1
var _tick_n := 0
var _boards: Array = []     # [Label3D, station, side]
var _station_npcs: Array = []
var _npc_t := 0.0

func setup(w: GameWorld) -> void:
	world = w
	gen = w.gen
	_build_path()
	for st in WorldGen.HSR_STATIONS:
		var c: Vector2 = st[0]
		_st_c.append(c)
		_st_s.append(project(c))
		_names.append(String(st[1]))
	col = w.builder.new_collider(self, Layers.WORLD)
	_mat = Mats.shader_mat("train")
	_build_schedule()
	_build_viaduct()
	_build_stations()
	_build_switches()
	for k in 2:
		trains.append(_make_train(k * PLACES / 2))
	_sync_own()
	_physics_process(0.0)

# ------------------------------------------------------------------ the track
## the corner points rounded off with smooth curves; arc lengths along it
func _build_path() -> void:
	var src: Array = WorldGen.HSR_PTS
	var out := PackedVector2Array()
	out.append(src[0])
	for i in range(1, src.size() - 1):
		var p: Vector2 = src[i]
		var pa: Vector2 = src[i - 1]
		var pb: Vector2 = src[i + 1]
		var r := minf(WorldGen.HSR_R, minf(p.distance_to(pa), p.distance_to(pb)) * 0.45)
		var p0 := p + (pa - p).normalized() * r
		var p1 := p + (pb - p).normalized() * r
		var n := maxi(8, int(r * 1.6 / 8.0))
		for k in n + 1:
			var t := float(k) / n
			out.append(p0.lerp(p, t).lerp(p.lerp(p1, t), t))
	out.append(src[src.size() - 1])
	_pts = out
	_cum.resize(_pts.size())
	_cum[0] = 0.0
	for i in range(1, _pts.size()):
		_cum[i] = _cum[i - 1] + _pts[i].distance_to(_pts[i - 1])
	length = _cum[_cum.size() - 1]

func _seg(s: float) -> int:
	var lo := 0
	var hi := _cum.size() - 2
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if _cum[mid] <= s:
			lo = mid
		else:
			hi = mid - 1
	return lo

func at(s: float) -> Vector2:
	s = clampf(s, 0.0, length)
	var i := _seg(s)
	var l := maxf(_cum[i + 1] - _cum[i], 0.001)
	return _pts[i].lerp(_pts[i + 1], (s - _cum[i]) / l)

func dir_at(s: float) -> Vector2:
	var i := _seg(clampf(s, 0.0, length))
	return (_pts[i + 1] - _pts[i]).normalized()

## arc length of the track point closest to p
func project(p: Vector2) -> float:
	var best := 0.0
	var bd := 1e18
	for i in _pts.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, _pts[i], _pts[i + 1])
		var d := q.distance_squared_to(p)
		if d < bd:
			bd = d
			best = _cum[i] + _pts[i].distance_to(q)
	return best

## world transform of a point on a track (local +z = direction of travel along the line); `f` 0 … 1: between the tracks
func track_xf(s: float, f: float, y := DECK_Y, turn := 0.0) -> Transform3D:
	var d := dir_at(s)
	var p := at(s) + Vector2(-d.y, d.x) * lerpf(TRACKS[0], TRACKS[1], f)
	return Transform3D(Basis(Vector3.UP, atan2(d.x, d.y) - turn), Vector3(p.x, y, p.y))

# ------------------------------------------------------------------ which track
## the platform of a last station where trains of this parity stop: every other one changes over before it, the
## others behind it, so that both platforms are served
func end_track(si: int, par: int) -> float:
	return float(par) if si == 0 else 1.0 - par

## on which track a train on this part of its round is at s: 0, 1, or on its way from one to the other
func track_at(sg: int, par: int, s: float) -> float:
	var q: Array = _segs[sg]
	var last := _st_s.size() - 1
	if int(q[4]) >= 0:
		return end_track(q[4], par) if int(q[4]) in [0, last] else _way_of(sg)
	var f := _way_of(sg)
	for e: int in [0, last]:
		var d := absf(s - _st_s[e])
		if (float(q[2]) == _st_s[e] or float(q[3]) == _st_s[e]) and d < X_FAR:
			f = lerpf(end_track(e, par), f, smoothstep(X_NEAR, X_FAR, d))
	return f

## the right-hand track of the way a train goes (or will go, while it stands)
func _way_of(sg: int) -> float:
	var q: Array = _segs[sg] if int(_segs[sg][4]) < 0 else _segs[(sg + 1) % _segs.size()]
	return 1.0 if float(q[3]) > float(q[2]) else 0.0

# ------------------------------------------------------------------ timetable
## A train runs station to station with a trapezoid speed profile and waits at each; one cycle is the trip
## from one end to the other and back. Its position is a function of the clock only.
func _build_schedule() -> void:
	var order: Array[int] = []
	for i in _st_s.size():
		order.append(i)
	for i in range(_st_s.size() - 2, 0, -1):
		order.append(i)
	var t := 0.0
	for k in order.size():
		var si := order[k]
		var dw := DWELL_END if si == 0 or si == _st_s.size() - 1 else DWELL
		_segs.append([t, dw, _st_s[si], _st_s[si], si])
		t += dw
		var nx := order[(k + 1) % order.size()]
		var rt := _run_time(absf(_st_s[nx] - _st_s[si]))
		_segs.append([t, rt, _st_s[si], _st_s[nx], -1])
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

## [s, signed speed, station index while standing (else -1), seconds of standing left, which part of the round]
func state_at(t: float) -> Array:
	var tt := fposmod(t, cycle)
	for i in _segs.size():
		var sg: Array = _segs[i]
		var t0: float = sg[0]
		var dur: float = sg[1]
		if tt < t0 + dur:
			var s0: float = sg[2]
			var s1: float = sg[3]
			if int(sg[4]) >= 0:
				return [s0, 0.0, int(sg[4]), t0 + dur - tt, i]
			var r := _run_at(absf(s1 - s0), tt - t0)
			var sgn := signf(s1 - s0)
			return [s0 + sgn * r.x, sgn * r.y, -1, 0.0, i]
	return [_st_s[0], 0.0, 0, 0.0, 0]

## clock time (from now) until a train next stands at station `si` on `track`
func wait_for(track: int, si: int) -> float:
	var best := 1e9
	for d: Dictionary in departures(si, 0.0):
		if int(d["track"]) == track:
			best = minf(best, float(d["in"]))
	return best

## the trains that stop at a station: {in (seconds until it is there), out (until it leaves), to, track, tr}
func departures(si: int, within := 900.0) -> Array:
	var out := []
	for tr: Dictionary in trains:
		var tt := fposmod(clock + float(tr["offset"]), cycle)
		for i in _segs.size():
			var sg: Array = _segs[i]
			if int(sg[4]) != si:
				continue
			var to := _st_s.size() - 1 if _way_of(i) > 0.5 else 0
			var w := fposmod(float(sg[0]) - tt, cycle)
			var o := fposmod(float(sg[0]) + float(sg[1]) - tt, cycle)
			out.append({"in": 0.0 if o < w else w, "out": o, "to": to, "track": roundi(track_at(i, int(tr["slot"]) % 2, sg[2])), "tr": tr})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["out"]) < float(b["out"]))
	return out if within <= 0.0 else out.filter(func(q: Dictionary) -> bool: return float(q["out"]) < within)

## the train that stands at a platform now ({}: none)
func train_at(si: int, track: int) -> Dictionary:
	for tr: Dictionary in trains:
		if int(tr["stop"]) == si and roundi(float(tr["f"])) == track:
			return tr
	return {}

## which way it goes on: 1 to the last station, -1 to the first
func heading(tr: Dictionary) -> int:
	return 1 if _way_of(int(tr["seg"])) > 0.5 else -1

## the station where it stops next (while standing: the one after this)
func next_stop(tr: Dictionary) -> int:
	var i := int(tr["seg"])
	return int(_segs[(i + (2 if int(_segs[i][4]) >= 0 else 1)) % _segs.size()][4])

## seconds until it stands there
func time_to_next(tr: Dictionary) -> float:
	var i := int(tr["seg"])
	var j := (i + (2 if int(_segs[i][4]) >= 0 else 1)) % _segs.size()
	return fposmod(float(_segs[j][0]) - (clock + float(tr["offset"])), cycle)

func slot_offset(slot: int) -> float:
	return cycle / PLACES * slot + 9.0

func _physics_process(delta: float) -> void:
	clock += delta
	_tick_n += 1
	if Rail.rev != _rev:
		_sync_own()
	var eye := world.player.global_position if world.player != null else Vector3.ZERO
	for k in trains.size():
		var tr: Dictionary = trains[k]
		var st := state_at(clock + float(tr["offset"]))
		if tr.has("hand"):
			st = _by_hand(tr, st, delta)
		var was: int = tr["stop"]
		tr["s"] = st[0]
		tr["v"] = st[1]
		tr["stop"] = st[2]
		tr["seg"] = st[4]
		var par := int(tr["slot"]) % 2
		tr["f"] = track_at(st[4], par, st[0])
		# far away a train jumps ten times a second: nobody sees it
		var hp := at(float(st[0]))
		var far := Vector2(eye.x, eye.z).distance_to(hp) > 2700.0
		if far and delta > 0.0 and (_tick_n + k) % 6 != 0:
			continue
		var cars: Array = tr["cars"]
		for i in cars.size():
			var si: float = float(st[0]) + (i - (CARS - 1) * 0.5) * (CAR_LEN + CAR_GAP)
			var f0 := track_at(st[4], par, si - 9.0)
			var f1 := track_at(st[4], par, si + 9.0)
			(cars[i] as AnimatableBody3D).global_transform = track_xf(si, (f0 + f1) * 0.5, DECK_Y, (f1 - f0) * (float(TRACKS[1]) - float(TRACKS[0])) / 18.0)
		var snd: AudioStreamPlayer3D = tr["snd"]
		if snd:
			var sp := absf(float(st[1]))
			snd.volume_db = lerpf(-30.0, 3.0, clampf(sp / 30.0, 0.0, 1.0))
			snd.pitch_scale = 0.6 + 0.9 * clampf(sp / VMAX, 0.0, 1.0)
		if was >= 0 and int(st[2]) < 0 and not far:
			if world.player and world.player.global_position.distance_to(Vector3(hp.x, DECK_Y, hp.y)) < 500.0:
				Audio.play_at(_horn_sound(), Vector3(hp.x, DECK_Y + 3.0, hp.y), 3.0, 1.0, 700.0)
		if was < 0 and int(st[2]) >= 0:
			_passengers_change(int(st[2]), roundi(float(tr["f"])))
	_hang_update(delta)

## the player's own trains: one for each that runs, in the place the dispatcher gave it
func _sync_own() -> void:
	_rev = Rail.rev
	var want := {}
	for u: Dictionary in Rail.fleet():
		if bool(u["on"]):
			want[int(u["id"])] = u
	for i in range(trains.size() - 1, 1, -1):
		var tr: Dictionary = trains[i]
		var u2: Dictionary = want.get(int(tr["own"]), {})
		var same: bool = not u2.is_empty() and String(tr["key"]) == _own_key(u2)
		if same or (trip != null and trip.tr == tr and not u2.is_empty()):
			want.erase(int(tr["own"]))      # (repainted once he has got off)
			if not same:
				_rev = -1
			continue
		if not _hang.is_empty() and _hang["train"] == tr:
			_let_go(false)
		if trip != null and trip.tr == tr:
			trip.leave(true)
		for c: Node in tr["cars"]:
			c.queue_free()
		trains.remove_at(i)
	for id: int in want:
		var u3: Dictionary = want[id]
		var l := Rail.look()
		l["nm"] = u3["nm"]
		var tr3 := _make_train(int(u3["slot"]), l, Rail.TYPES[u3["t"]]["cars"])
		tr3["own"] = id
		tr3["key"] = _own_key(u3)
		trains.append(tr3)

func _own_key(u: Dictionary) -> String:
	return "%d%s%s%s" % [int(u["slot"]), u["t"], u["nm"], hash(str(Rail.look()))]

# ------------------------------------------------------------------ the player at the controls
const HAND_LATE := 22.0              # seconds behind the timetable: the dispatcher takes over
## a train the player drives: {s, v, u (lever −1 … 1), goal, done}; it is still bound to the timetable
func _by_hand(tr: Dictionary, st: Array, delta: float) -> Array:
	var h: Dictionary = tr["hand"]
	var dir := float(h["dir"])
	var v := float(h["v"])
	var u := float(h["u"])
	if bool(h.get("stood", false)):
		# at the platform: until the timetable stands there too
		if int(st[2]) == int(h["goal"]):
			tr.erase("hand")
			return st
		return [h["s"], 0.0, int(h["goal"]), 0.0, h["seg"]]
	if u > 0.0:
		v += ACC * 1.3 * u * (1.0 - 0.45 * v / VMAX) * delta
	elif u < 0.0:
		v += 3.0 * u * delta
	v = clampf(v - 0.012 * delta * (1.0 + v * 0.05), 0.0, VMAX * 1.04)
	h["v"] = v
	h["s"] = clampf(float(h["s"]) + v * dir * delta, 0.5 * CARS * CAR_LEN, length - 0.5 * CARS * CAR_LEN)
	return [h["s"], v * dir, -1, 0.0, h["seg"]]

func hand_limit(tr: Dictionary) -> float:
	var h: Dictionary = tr["hand"]
	var last := _st_s.size() - 1
	for e: int in [0, last]:
		if absf(float(h["s"]) - _st_s[e]) < X_FAR + 90.0:
			return 42.0
	return VMAX

func _process(delta: float) -> void:
	_npc_t -= delta
	if _npc_t <= 0.0:
		_npc_t = 2.0
		_update_station_npcs()
		_write_boards()

func _horn_sound() -> String:
	return "train_horn" if ResourceLoader.exists("res://assets/audio/train_horn.ogg") else "horn_truck"

func train_speed(tr: Dictionary) -> float:
	return absf(float(tr.get("v", 0.0)))

# ------------------------------------------------------------------ people on the platforms
## a few passengers wait on the platforms of a station the player is near; when a train stops some of
## them board (and leave) and new ones get off it
func _update_station_npcs() -> void:
	var pl := world.player
	if pl == null:
		return
	for i in range(_station_npcs.size() - 1, -1, -1):
		var e: Array = _station_npcs[i]
		var p: Ped = e[0]
		if not is_instance_valid(p) or not p.is_alive() or p.mission_tag != "station" or p.global_position.distance_to(pl.global_position) > 260.0:
			if is_instance_valid(p) and p.mission_tag == "station":
				world.peds.recycle(p)
			_station_npcs.remove_at(i)
	for k in _st_c.size():
		var c := _st_c[k]
		if pl.global_position.distance_to(Vector3(c.x, PLAT_TOP, c.y)) > 220.0:
			continue
		var n := 0
		for e2 in _station_npcs:
			if int(e2[1]) == k:
				n += 1
		while n < 6:
			_spawn_waiting(k)
			n += 1

func _spawn_waiting(k: int) -> void:
	var c := _st_c[k]
	var sd := -1.0 if randf() < 0.5 else 1.0
	var pos := Vector3(c.x + randf_range(-PLAT_HALF + 8.0, PLAT_HALF - 10.0), PLAT_TOP + 0.05, c.y + sd * randf_range(PLAT_IN + 1.6, PLAT_OUT - 0.8))
	var p := world.peds.spawn_npc(pos, Humanoid.random_look(RandomNumberGenerator.new(), randf()), "station")
	if p == null:
		return
	p.state = Ped.S.IDLE
	p.timer = 9999.0
	p.rotation.y = 0.0 if sd > 0.0 else PI
	p.play(["idle", "phone", "idle"][randi() % 3])
	_station_npcs.append([p, k, sd])

func _passengers_change(k: int, track: int) -> void:
	var side := signf(float(TRACKS[track]) * signf(dir_at(_st_s[k]).x))
	var boarded := 0
	for i in range(_station_npcs.size() - 1, -1, -1):
		var e: Array = _station_npcs[i]
		if int(e[1]) == k and signf(float(e[2])) == side and randf() < 0.6 and is_instance_valid(e[0]):
			world.peds.recycle(e[0])
			_station_npcs.remove_at(i)
			boarded += 1
	world.set_meta("hsr_boarded", int(world.get_meta("hsr_boarded", 0)) + boarded)

# ------------------------------------------------------------------ player: wait, board, ride, get off
## the platform the player stands on: [station index, track index] or []
func _platform_of(p: Vector3) -> Array:
	if p.y < PLAT_TOP - 1.2 or p.y > PLAT_TOP + 3.0 or world.player.vehicle != null:
		return []   # (a helicopter landed on the platform: E took him into the train and left him in its seat as well)
	for i in _st_c.size():
		var c := _st_c[i]
		var dz := p.z - c.y
		if absf(p.x - c.x) < PLAT_HALF + 1.0 and absf(dz) < PLAT_OUT + 0.6 and absf(dz) > PLAT_IN - 1.5:
			# the track on the platform's side
			var side := signf(dz)
			for t in TRACKS.size():
				if signf(float(TRACKS[t]) * signf(dir_at(_st_s[i]).x)) == side:
					return [i, t]
	return []

func riding() -> bool:
	return trip != null

func hanging() -> bool:
	if not _hang.is_empty() and world.player.train_car == null:
		_hang = {}
	return not _hang.is_empty()

func prompt_text() -> String:
	var pl := world.player
	if pl == null or pl.dead:
		return ""
	if hanging():
		return "Отпустить поезд"
	if riding():
		return "Выйти: вокзал «%s»" % _names[int(trip.tr["stop"])] if int(trip.tr["stop"]) >= 0 else ""
	var pf := _platform_of(pl.global_position)
	if pf.is_empty():
		return ""
	if _at_desk(pf):
		return "Билеты и расписание"
	var tr2 := train_at(pf[0], pf[1])
	if not tr2.is_empty():
		return "Сесть в скоростной поезд — %s   ([%s] — зацепиться снаружи)" % [_direction_text(tr2, int(pf[0])), Settings.binding_text("enter_vehicle")]
	var wt := wait_for(int(pf[1]), int(pf[0]))
	return "Поезд через %d:%02d — подождать" % [int(wt) / 60, int(wt) % 60]

func _at_desk(pf: Array) -> bool:
	return desk(pf[0], signf(world.player.global_position.z - _st_c[int(pf[0])].y)).distance_to(world.player.global_position) < 1.9

## the ticket machine of a platform
func desk(k: int, sd: float) -> Vector3:
	return Vector3(_st_c[k].x + PLAT_HALF - 14.0, PLAT_TOP, _st_c[k].y + sd * (PLAT_OUT - 0.75))

func _direction_text(tr: Dictionary, _si: int) -> String:
	return "до «%s»" % (_names[_names.size() - 1] if heading(tr) > 0 else _names[0])

func interact() -> void:
	var pl := world.player
	if hanging():
		_let_go(false)
		return
	if riding():
		if int(trip.tr["stop"]) >= 0:
			trip.leave()
		return
	var pf := _platform_of(pl.global_position)
	if pf.is_empty():
		return
	if _at_desk(pf):
		desk_menu(pf[0])
		return
	var tr2 := train_at(pf[0], pf[1])
	if not tr2.is_empty():
		board(tr2)
		return
	if world.interactions.busy():
		return
	world.interactions.set_busy(true)   # E pressed twice waited twice: past the train
	await world.hud.fade(1.0, 0.35)
	var wt := wait_for(int(pf[1]), int(pf[0]))
	clock += wt + 1.0
	Game.skip_hours(wt * 24.0 / Game.DAY_LENGTH_SEC)
	_physics_process(0.0)
	await world.hud.fade(0.0, 0.35)
	world.interactions.set_busy(false)

func board(tr: Dictionary) -> void:
	trip = RailTrip.new()
	trip.name = "RailTrip"
	add_child(trip)
	trip.begin(self, tr)

## where one stands after getting off a car at a station
func off_at(car: Node3D, si: int, z := 0.0) -> Transform3D:
	var c := _st_c[si]
	var side := signf(car.global_position.z - c.y)
	var x := (car.global_transform * Vector3(0, 0, z)).x
	return Transform3D(Basis(Vector3.UP, PI * 0.5 if side < 0.0 else -PI * 0.5), Vector3(clampf(x, c.x - PLAT_HALF + 4.0, c.x + PLAT_HALF - 4.0), PLAT_TOP + 0.2, c.y + side * (PLAT_IN + 1.8)))

## tickets at the machine: every station, every class
func desk_menu(si: int) -> void:
	var items := []
	for d: Dictionary in departures(si, 700.0).slice(0, 4):
		items.append({"text": "%s → %s, путь %d" % [_in(d), _names[int(d["to"])], int(d["track"]) + 1], "disabled": true, "act": func() -> void: pass})
	for j in _st_c.size():
		if j == si:
			continue
		for cls: String in Rail.CLS:
			var c := Rail.fare(si, j, cls)
			items.append({"text": "Билет до «%s», %s" % [_names[j], Lang.t(String(Rail.CLS[cls][0])).to_lower()], "price": c, "act": func() -> void:
				var e := Rail.buy(si, j, cls)
				world.hud.close_menu()
				world.hud.notify(e if e != "" else "Билет куплен. Он действует сегодня и завтра в любом поезде.", 4.0)})
	items.append({"text": "Закрыть", "act": func() -> void: world.hud.close_menu()})
	world.hud.open_menu("Вокзал «%s»" % _names[si], items)

func _in(d: Dictionary) -> String:
	return "стоит" if float(d["in"]) <= 0.0 else "%d:%02d" % [int(d["in"]) / 60, int(d["in"]) % 60]

func _write_boards() -> void:
	var p := world.player.global_position if world.player != null else Vector3.ZERO
	for b: Array in _boards:
		var l: Label3D = b[0]
		if l.global_position.distance_to(p) > 90.0:
			continue
		var t := ""
		for d: Dictionary in departures(int(b[1]), 900.0).filter(func(q: Dictionary) -> bool: return _side_of(int(b[1]), int(q["track"])) == int(b[2])).slice(0, 3):
			var own := int(d["tr"]["own"]) >= 0
			t += "%s   %s%s\n" % [Lang.t(_in(d)), Lang.t(_names[int(d["to"])]), " • " + String(d["tr"]["look"]["name"]) if own else ""]
		l.text = t if t != "" else Lang.t("Поездов нет")

func _side_of(si: int, track: int) -> int:
	return int(signf(float(TRACKS[track]) * signf(dir_at(_st_s[si]).x)))

# ------------------------------------------------------------------ train surfing
## a train car whose side the player is standing right next to (or on top of): [train, car, local point]
func _surf_target() -> Array:
	var pl := world.player
	if pl.vehicle != null or pl.swimming:
		return []
	for tr in trains:
		for c in tr["cars"]:
			var car := c as Node3D
			var lp := car.to_local(pl.global_position)
			if absf(lp.z) < CAR_LEN * 0.5 - 1.0 and lp.y > -0.5 and lp.y < 5.5 and absf(lp.x) < 3.2:
				return [tr, car, lp]
	return []

## F next to a train car: hang on to it from the outside (returns false when no car is close)
func try_grab() -> bool:
	if hanging() or riding():
		return false
	var t := _surf_target()
	if t.is_empty():
		return false
	_grab(t)
	return true

func _grab(t: Array) -> void:
	var pl := world.player
	var lp: Vector3 = t[2]
	var on_roof := lp.y > 3.6
	var local := Vector3(0.0, 4.3, lp.z) if on_roof else Vector3(signf(lp.x if lp.x != 0.0 else 1.0) * 1.95, 1.2, lp.z)
	_hang = {"train": t[0], "car": t[1], "local": local, "grip": 1.0, "jolt_in": randf_range(1.5, 3.0), "jolt_left": -1.0, "roof": on_roof, "t": 0.0}
	pl.board_train(t[1], local)
	pl.body.visible = true
	pl.body.play("cower", 0.15)
	world.hud.notify("Вы зацепились за поезд! Shift — держаться крепче, Пробел — когда трясёт, %s — отпустить. Чем быстрее поезд, тем легче сорваться" % Settings.binding_text("enter_vehicle"), 4.5, Color(1.0, 0.75, 0.3))

func _hang_update(delta: float) -> void:
	if not hanging():
		return
	var pl := world.player
	var car: Node3D = _hang["car"]
	if not is_instance_valid(car):
		_let_go(true)
		return
	var local: Vector3 = _hang["local"]
	pl.body.global_rotation.y = car.global_rotation.y + (PI * 0.5 if local.x < 0.0 else -PI * 0.5)
	var sp := train_speed(_hang["train"])
	var k := clampf(sp / VMAX, 0.0, 1.0)
	# the grip wears out, much faster at speed; holding Shift helps a little
	var drain := 0.012 + 0.3 * k * k
	if Input.is_action_pressed("sprint"):
		drain *= 0.6
	_hang["grip"] = float(_hang["grip"]) - drain * delta
	# jolts: press Space in time or lose a lot of grip
	if sp > 12.0:
		if float(_hang["jolt_left"]) < 0.0:
			_hang["jolt_in"] = float(_hang["jolt_in"]) - delta
			if float(_hang["jolt_in"]) <= 0.0:
				_hang["jolt_left"] = lerpf(0.9, 0.45, k)
				world.hud.big_message("ТРЯСЁТ! ЖМИ ПРОБЕЛ!", Color(1.0, 0.4, 0.2), 0.6)
		else:
			_hang["jolt_left"] = float(_hang["jolt_left"]) - delta
			if Input.is_action_just_pressed("jump"):
				_hang["jolt_left"] = -1.0
				_hang["jolt_in"] = randf_range(1.2, 3.2) * lerpf(1.6, 0.8, k)
				_hang["grip"] = float(_hang["grip"]) - 0.04
			elif float(_hang["jolt_left"]) <= 0.0:
				_hang["jolt_left"] = -1.0
				_hang["jolt_in"] = randf_range(1.2, 3.2) * lerpf(1.6, 0.8, k)
				_hang["grip"] = float(_hang["grip"]) - 0.45
				Audio.play_at("hit_body", pl.global_position, -4.0)
	world.hud.trick_live("Хватка: %d%%   %d км/ч" % [maxi(int(float(_hang["grip"]) * 100.0), 0), int(sp * 3.6)])
	_hang["t"] = float(_hang["t"]) + delta
	if float(_hang["grip"]) <= 0.0:
		_let_go(true)
	elif Input.is_action_just_pressed("enter_vehicle") and float(_hang["t"]) > 0.3:
		# the press that grabbed the car is the same key: it must not let go again in that frame
		_let_go(false)

## the player comes off the train: flies on with its speed, falls, gets hurt the faster it was going
func _let_go(slipped: bool) -> void:
	var pl := world.player
	var tr: Dictionary = _hang.get("train", {})
	var car: Node3D = _hang.get("car", null)
	var local: Vector3 = _hang.get("local", Vector3.ZERO)
	_hang = {}
	world.hud.trick_live("")
	if pl.train_car == null:
		return
	var sp := train_speed(tr) if not tr.is_empty() else 0.0
	var fwd := Vector3.ZERO
	var out := Vector3.ZERO
	if is_instance_valid(car):
		var sgn := signf(float(tr.get("v", 0.0)))
		fwd = car.global_basis.z * sgn
		out = car.global_basis.x * (signf(local.x) if local.x != 0.0 else 1.0)
	var pos := pl.global_position + out * 1.2 + Vector3(0, 0.3, 0)
	pl.leave_train(pos, pl.yaw)
	if sp < 2.0:
		# the train stands (or barely moves): the player just steps down, nothing happens
		pl.velocity = out * 1.5
		Game.notify.emit("Вы слезли с поезда", 2.0)
		return
	pl.velocity = fwd * sp * 0.85 + out * (3.0 + sp * 0.06) + Vector3(0, 3.0 + sp * 0.04, 0)
	pl.fling(sp)
	if slipped:
		world.hud.big_message("СОРВАЛСЯ!", Color(1.0, 0.3, 0.2), 2.0)
		Game.notify.emit("Сорвался с поезда на %d км/ч" % int(sp * 3.6), 2.5)
	else:
		Game.notify.emit("Спрыгнули с поезда на %d км/ч" % int(sp * 3.6), 2.5)

# ------------------------------------------------------------------ trains
func _make_train(slot: int, look := {}, kinds: Array = Rail.TYPES["panorama"]["cars"]) -> Dictionary:
	var track := slot
	var cars: Array = []
	var cab := _car_mesh(true, look)
	var mid := _car_mesh(false, look)
	for i in CARS:
		var b := AnimatableBody3D.new()
		b.name = "HSR%d_%d" % [track, i]
		b.sync_to_physics = true
		b.collision_layer = Layers.VEHICLE
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.4, 3.4, CAR_LEN - (NOSE * 0.5 if i == 0 or i == CARS - 1 else 0.0))
		cs.shape = box
		cs.position = Vector3(0, 2.6, (NOSE * 0.25 if i == 0 else (-NOSE * 0.25 if i == CARS - 1 else 0.0)))
		b.add_child(cs)
		if i < CARS - 1:
			# the gangway to the next car (a rubber bellows): closes the gap between the cars, so nobody
			# walks through between them on a platform
			var gs := CollisionShape3D.new()
			var gb := BoxShape3D.new()
			gb.size = Vector3(2.9, 3.3, CAR_GAP + 0.6)
			gs.shape = gb
			gs.position = Vector3(0, 2.45, CAR_LEN * 0.5 + CAR_GAP * 0.5)
			b.add_child(gs)
			var gm := MeshInstance3D.new()
			gm.mesh = _gangway_mesh()
			gm.position = Vector3(0, 0, CAR_LEN * 0.5 + CAR_GAP * 0.5)
			gm.visibility_range_end = 400.0
			b.add_child(gm)
		var mi := MeshInstance3D.new()
		var end := i == 0 or i == CARS - 1
		mi.mesh = cab if end else mid
		mi.material_override = _mat
		# modelled with the nose at -z; the last car looks the other way
		mi.rotation.y = PI if i == CARS - 1 else 0.0
		mi.visibility_range_end = 2400.0
		mi.name = "Shell"
		b.add_child(mi)
		if not look.is_empty():
			_letters(b, look, i)
		add_child(b)
		cars.append(b)
	var snd := Audio.make_emitter(cars[CARS / 2], "train_loop" if ResourceLoader.exists("res://assets/audio/train_loop.ogg") else "engine_truck", -30.0, 450.0)
	snd.play()
	return {"cars": cars, "slot": slot, "offset": slot_offset(slot), "s": 0.0, "v": 0.0, "stop": -1, "seg": 0, "f": 0.0, "snd": snd, "own": -1, "look": look, "kinds": kinds, "key": ""}

## the name of the company along the roof, the name of the train at its ends
func _letters(b: Node3D, look: Dictionary, i: int) -> void:
	if not i in [0, 2, 3, CARS - 1]:
		return
	var body := Color(String(look["body"]))
	var c := Color(String(look["band"]))
	if absf(c.get_luminance() - body.get_luminance()) < 0.18:
		c = Color(0.08, 0.09, 0.12) if body.get_luminance() > 0.5 else Color.WHITE
	for sd: float in [-1.0, 1.0]:
		var l := Label3D.new()
		UIStyle.theme()
		l.font = UIStyle.title_font
		l.text = String(look["name"] if i in [2, 3] else look["nm"]).to_upper()
		l.font_size = 96
		l.pixel_size = 0.0062
		l.outline_size = 0
		l.modulate = c
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(sd * 1.73, 1.98, 0.0 if i in [2, 3] else (4.5 if i == 0 else -4.5))
		l.rotation.y = sd * PI * 0.5
		l.visibility_range_end = 180.0
		b.add_child(l)

static var _gangway: ArrayMesh
## the dark folded bellows between two cars
func _gangway_mesh() -> ArrayMesh:
	if _gangway:
		return _gangway
	var mb := MeshBuilder.new()
	var n := 5
	for k in n:
		var z0 := -CAR_GAP * 0.5 - 0.15 + (CAR_GAP + 0.3) * k / n
		var z1 := -CAR_GAP * 0.5 - 0.15 + (CAR_GAP + 0.3) * (k + 1) / n
		var w := 1.35 if k % 2 == 0 else 1.28
		mb.col = Color(0.08, 0.08, 0.09) if k % 2 == 0 else Color(0.14, 0.14, 0.15)
		mb.add_box(Vector3(-w, 0.95, z0), Vector3(w, 3.95, z1), true)
	_gangway = mb.commit(null, Mats.get_mat("vcolor"))
	return _gangway

## cross-section of the car body (right half, from the roof down), mirrored for the left
const PROFILE := [Vector2(0.0, 4.15), Vector2(0.85, 4.1), Vector2(1.4, 3.85), Vector2(1.68, 3.3), Vector2(1.72, 2.3), Vector2(1.7, 1.5),
	Vector2(1.5, 1.05), Vector2(0.0, 0.95)]

func _ring(z: float, sx: float, sy: float, ymid: float) -> PackedVector3Array:
	var r := PackedVector3Array()
	for p in PROFILE:
		r.append(Vector3(p.x * sx, ymid + (p.y - 2.5) * sy, z))
	for i in range(PROFILE.size() - 2, 0, -1):
		var q: Vector2 = PROFILE[i]
		r.append(Vector3(-q.x * sx, ymid + (q.y - 2.5) * sy, z))
	return r

## colour of the band between profile points i and i+1 (both sides): white body, red waist stripe,
## a dark window band that lights up at night (COLOR.a 0, see train.gdshader), grey skirt
func _band_col(i: int, n: int, nose: bool, look := {}) -> Color:
	var j := i if i < PROFILE.size() - 1 else n - 1 - i
	if not look.is_empty():
		match j:
			1, 2:
				return Color(0.1, 0.12, 0.16) if nose else Color(String(look["body"]))
			3:
				return Color(String(look["nose"])) if nose else Color(0.12, 0.15, 0.2, 0.0)
			4:
				return Color(String(look["nose"])) if nose else Color(String(look["body"])).lerp(Color.WHITE, 0.1)
			5:
				return Color(String(look["band"]))
			6:
				return Color(0.3, 0.32, 0.36)
		return Color(String(look["body"]))
	match j:
		1, 2:
			return Color(0.1, 0.12, 0.16) if nose else Color(0.96, 0.96, 0.95)    # the cockpit glass on the nose
		3:
			return Color(0.96, 0.96, 0.95) if nose else Color(0.12, 0.15, 0.2, 0.0)   # passenger windows (lit at night)
		4:
			return Color(0.78, 0.1, 0.12)
		5, 6:
			return Color(0.62, 0.64, 0.68)
	return Color(0.96, 0.96, 0.95)

func _loft(mb: MeshBuilder, rings: Array, nose_from: int, look := {}) -> void:
	for k in rings.size() - 1:
		var a: PackedVector3Array = rings[k]
		var b: PackedVector3Array = rings[k + 1]
		var n := a.size()
		for i in n:
			var i2 := (i + 1) % n
			var p0 := a[i]
			var p1 := a[i2]
			var p2 := b[i2]
			var p3 := b[i]
			var nr := (p1 - p0).cross(p3 - p0)
			if nr.length() < 1e-6:
				nr = (p2 - p1).cross(p3 - p1)
			nr = nr.normalized()
			# outward: away from the car's centre line
			var ctr := Vector3(0, 2.5, (p0.z + p2.z) * 0.5)
			if nr.dot((p0 + p2) * 0.5 - ctr) < 0.0:
				nr = -nr
			mb.col = _band_col(i, n, k < nose_from, look)
			mb.add_quad(p0, p1, p2, p3, nr)

## one car modelled along z; the cab car has a long, very sharp nose at -z (a duck-bill wedge with the
## windscreen on top, like the fastest Chinese trains)
func _car_mesh(cab: bool, look := {}) -> ArrayMesh:
	var mb := MeshBuilder.new()
	var hl := CAR_LEN * 0.5
	var rings: Array = []
	var nose_rings := 0
	if cab:
		var steps := 14
		for k in steps + 1:
			var u := 1.0 - float(k) / steps          # 1 at the tip, 0 where the full body starts
			var z := -hl + NOSE * (1.0 - u)
			var sx := pow(1.0 - u, 0.55)
			var sy := pow(1.0 - u, 0.85)
			var ymid := lerpf(2.5, 1.35, pow(u, 1.4))
			rings.append(_ring(z, maxf(sx, 0.02), maxf(sy, 0.02), ymid))
		nose_rings = steps - 2
	else:
		rings.append(_ring(-hl, 1.0, 1.0, 2.5))
	rings.append(_ring(hl, 1.0, 1.0, 2.5))
	_loft(mb, rings, nose_rings, look)
	# end caps (gangway faces)
	mb.col = Color(0.25, 0.25, 0.27)
	mb.add_box(Vector3(-1.0, 1.1, hl - 0.05), Vector3(1.0, 3.7, hl + 0.4))
	if not cab:
		mb.add_box(Vector3(-1.0, 1.1, -hl - 0.4), Vector3(1.0, 3.7, -hl + 0.05))
	else:
		# headlights low on the nose, a lit marker at the tip
		mb.col = Color(1.0, 0.97, 0.85, 0.5)
		for sd: float in [-1.0, 1.0]:
			mb.add_box(Vector3(sd * 0.9 - 0.25, 1.35, -hl + NOSE * 0.42), Vector3(sd * 0.9 + 0.25, 1.55, -hl + NOSE * 0.42 + 0.15))
	# doors (lighter panels) and the pantograph
	mb.col = Color(0.85, 0.86, 0.88)
	for dz: float in [-hl + 3.0, hl - 3.0]:
		if cab and dz < 0.0:
			continue
		for sd2: float in [-1.0, 1.0]:
			mb.add_box(Vector3(sd2 * 1.73 - 0.02, 1.2, dz - 0.6), Vector3(sd2 * 1.73 + 0.02, 3.2, dz + 0.6))
	if not cab:
		mb.col = Color(0.3, 0.3, 0.32)
		mb.add_box(Vector3(-0.5, 4.15, -1.2), Vector3(0.5, 4.35, 1.2))
		mb.add_box(Vector3(-0.05, 4.35, -0.8), Vector3(0.05, 5.0, 0.8))
	# bogies
	for bz: float in [(-hl + NOSE + 2.2) if cab else (-hl + 3.5), hl - 3.5]:
		mb.col = Color(0.14, 0.14, 0.15)
		mb.add_box(Vector3(-1.15, 0.25, bz - 1.5), Vector3(1.15, 0.95, bz + 1.5))
		mb.col = Color(0.32, 0.32, 0.34)
		for wz: float in [-1.0, 1.0]:
			for wx: float in [-0.78, 0.78]:
				mb.add_cylinder(Vector3(wx - 0.08, 0.45, bz + wz), Vector3(wx + 0.08, 0.45, bz + wz), 0.45, 0.45, 10)
	if look.has("logo"):
		# the badge of the company at both ends of a car
		for sd3: float in [-1.0, 1.0]:
			var i := 0
			for q: Array in BrandLogo.polys(look["logo"]):
				i += 1
				mb.col = q[1]
				var pg: PackedVector2Array = q[0]
				var ids := Geometry2D.triangulate_polygon(pg)
				for t in range(0, ids.size(), 3):
					var v := []
					for o in 3:
						var pt := pg[ids[t + o]]
						v.append(Vector3(sd3 * (1.725 + 0.004 * i), 1.95 + pt.y * 0.36, hl - 5.4 - pt.x * 0.36 * sd3))
					mb.add_tri(v[0], v[1], v[2], Vector3(sd3, 0, 0))
	return mb.commit(null, null)

## rails across from one track to the other before the last platforms
func _build_switches() -> void:
	var mb := MeshBuilder.new()
	mb.col = Color(0.45, 0.43, 0.42)
	for e: int in [0, _st_s.size() - 1]:
		var sg := 1.0 if e == 0 else -1.0
		for from: float in [0.0, 1.0]:
			var pr := Vector3.INF
			var d := X_NEAR
			var last := []
			while d <= X_FAR + 0.1:
				var f := lerpf(from, 1.0 - from, smoothstep(X_NEAR, X_FAR, d))
				var x := track_xf(_st_s[e] + sg * d, f, DECK_Y + 0.21)
				var now := [x * Vector3(-0.75, 0, 0), x * Vector3(0.75, 0, 0)]
				if pr != Vector3.INF:
					for i in 2:
						var a: Vector3 = last[i]
						var b: Vector3 = now[i]
						mb.add_box_t(Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), (a + b) * 0.5), Vector3(0.1, 0.17, a.distance_to(b) + 0.05))
				pr = x.origin
				last = now
				d += 10.0
	_flush(mb, _mat, 500.0, false)

# ------------------------------------------------------------------ viaduct
func _near_station(s: float, r: float) -> int:
	for i in _st_s.size():
		if absf(s - _st_s[i]) < r:
			return i
	return -1

func _build_viaduct() -> void:
	var conc_mat := Mats.get_mat("concrete")
	var conc := MeshBuilder.new()
	var bed := MeshBuilder.new()
	conc.col = Color(1, 1, 1)
	var piece_start := 0.0
	var chunk_len := 0.0
	var pieces := 0
	for i in _pts.size() - 1:
		var a := _pts[i]
		var b := _pts[i + 1]
		var seg := a.distance_to(b)
		var n := maxi(1, int(ceil(seg / 40.0)))
		for k in n:
			var p0 := a.lerp(b, float(k) / n)
			var p1 := a.lerp(b, float(k + 1) / n)
			var c := (p0 + p1) * 0.5
			var l := p0.distance_to(p1) + 0.25
			var d := (p1 - p0).normalized()
			var basis := Basis(Vector3.UP, atan2(d.x, d.y))
			var sc := _cum[i] + a.distance_to(c)
			var at_station := _near_station(sc, PLAT_HALF) >= 0
			conc.add_box_t(Transform3D(basis, Vector3(c.x, DECK_Y - 0.75, c.y)), Vector3(DECK_HW * 2.0, 1.3, l))
			col.add_box(Transform3D(basis, Vector3(c.x, DECK_Y - 0.75, c.y)), Vector3(DECK_HW * 2.0, 1.3, l))
			if not at_station:
				for sd: float in [-1.0, 1.0]:
					var pc := basis * Vector3(sd * (DECK_HW - 0.15), 0, 0)
					conc.add_box_t(Transform3D(basis, Vector3(c.x, DECK_Y + 0.4, c.y) + pc), Vector3(0.3, 1.1, l))
					col.add_box(Transform3D(basis, Vector3(c.x, DECK_Y + 0.4, c.y) + pc), Vector3(0.3, 1.1, l))
			for t in TRACKS.size():
				var o := basis * Vector3(float(TRACKS[t]), 0, 0)
				bed.col = Color(0.33, 0.31, 0.29)
				bed.add_box_t(Transform3D(basis, Vector3(c.x, DECK_Y, c.y) + o), Vector3(3.0, 0.22, l))
				bed.col = Color(0.45, 0.43, 0.42)
				for rz: float in [-0.75, 0.75]:
					bed.add_box_t(Transform3D(basis, Vector3(c.x, DECK_Y + 0.2, c.y) + o + basis * Vector3(rz, 0, 0)), Vector3(0.1, 0.18, l))
			# lights along the parapets at night
			bed.col = Color(1.0, 0.86, 0.62, 0.5)
			bed.add_box_t(Transform3D(basis, Vector3(c.x, DECK_Y - 1.42, c.y)), Vector3(0.3, 0.06, 1.6))
			chunk_len += l
			pieces += 1
			if chunk_len > 600.0 or (i == _pts.size() - 2 and k == n - 1):
				_flush(conc, conc_mat, 3000.0, true)
				_flush(bed, _mat, 1200.0, false)
				conc = MeshBuilder.new()
				conc.col = Color(1, 1, 1)
				bed = MeshBuilder.new()
				chunk_len = 0.0
	# piers every 40 m (none under the platforms, the stations have their own), down to the ground or the sea floor
	var pc2 := MeshBuilder.new()
	pc2.col = Color(1, 1, 1)
	var s := 20.0
	while s < length - 10.0:
		if _near_station(s, PLAT_HALF + 6.0) < 0:
			var p := _off_the_road(s)
			var d2 := dir_at(s)
			var basis2 := Basis(Vector3.UP, atan2(d2.x, d2.y))
			var g := gen.height_at(p.x, p.y)
			var bottom := g - 1.5
			var top := DECK_Y - 1.4
			pc2.add_box_t(Transform3D(basis2, Vector3(p.x, (top + bottom) * 0.5, p.y)), Vector3(2.6, top - bottom, 2.2))
			col.add_box(Transform3D(basis2, Vector3(p.x, (top + bottom) * 0.5, p.y)), Vector3(2.6, top - bottom, 2.2))
			pc2.add_box_t(Transform3D(basis2, Vector3(p.x, DECK_Y - 1.7, p.y)), Vector3(7.0, 0.6, 2.6))
		s += PIER_STEP
	# buffer stops at both ends
	for e in [0.0, length]:
		var p3 := at(e)
		var d3 := dir_at(e)
		var basis3 := Basis(Vector3.UP, atan2(d3.x, d3.y))
		pc2.add_box_t(Transform3D(basis3, Vector3(p3.x, DECK_Y + 0.7, p3.y)), Vector3(DECK_HW * 2.0, 1.6, 1.2))
		col.add_box(Transform3D(basis3, Vector3(p3.x, DECK_Y + 0.7, p3.y)), Vector3(DECK_HW * 2.0, 1.6, 1.2))
	_flush(pc2, conc_mat, 3000.0, true)

## the place of a pier: a few metres up or down the line where it would stand in a carriageway
func _off_the_road(s: float) -> Vector2:
	for d: float in [0.0, 4.0, -4.0, 8.0, -8.0, 12.0, -12.0, 16.0, -16.0]:
		var p := at(clampf(s + d, 0.0, length))
		var r := gen.nearest_road_point(Vector3(p.x, 0, p.y))
		if int(r[0]) < 0 or bool(gen.edges[r[0]]["bridge"]) or Vector2((r[2] as Vector3).x, (r[2] as Vector3).z).distance_to(p) > float(gen.edges[r[0]]["width"]) * 0.5 + 2.4:
			return p
	return at(s)

func _flush(mb: MeshBuilder, mat: Material, vis: float, shadow: bool) -> void:
	if mb.vcount() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, mat)
	mi.visibility_range_end = vis
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ------------------------------------------------------------------ stations (on straight stretches along x)
func _build_stations() -> void:
	for k in _st_c.size():
		# one model per station: a single model for all three had its draw distance measured from its
		# middle, in the middle of the map, so the platforms far from it were never drawn
		var conc := MeshBuilder.new()
		var deco := MeshBuilder.new()
		conc.col = Color(1, 1, 1)
		var cx := _st_c[k].x
		var cz := _st_c[k].y
		for sd: float in [-1.0, 1.0]:
			var zi := cz + sd * PLAT_IN
			var zo := cz + sd * PLAT_OUT
			_solid(conc, Vector3(cx - PLAT_HALF, DECK_Y - 1.4, minf(zi, zo)), Vector3(cx + PLAT_HALF, PLAT_TOP, maxf(zi, zo)))
			deco.col = Color(0.95, 0.8, 0.1)
			deco.add_box(Vector3(cx - PLAT_HALF, PLAT_TOP, minf(zi, zi + sd * 0.4)), Vector3(cx + PLAT_HALF, PLAT_TOP + 0.01, maxf(zi, zi + sd * 0.4)))
			# back railing, open at the stair landing (east end)
			_solid(conc, Vector3(cx - PLAT_HALF, PLAT_TOP, minf(zo, zo - sd * 0.15)), Vector3(cx + PLAT_HALF - 9.0, PLAT_TOP + 1.1, maxf(zo, zo - sd * 0.15)))
			_solid(conc, Vector3(cx - PLAT_HALF - 0.15, PLAT_TOP, minf(zi, zo)), Vector3(cx - PLAT_HALF, PLAT_TOP + 1.1, maxf(zi, zo)))
			# supports under the platform
			var px := cx - PLAT_HALF + 6.0
			while px < cx + PLAT_HALF:
				var gz := cz + sd * 6.0
				var g := gen.height_at(px, gz)
				_solid(conc, Vector3(px - 0.7, g - 1.0, gz - 0.7), Vector3(px + 0.7, DECK_Y - 1.4, gz + 0.7))
				px += 20.0
			# canopy on posts with lamps, benches
			deco.col = Color(0.35, 0.37, 0.4)
			var qx := cx - PLAT_HALF + 4.0
			while qx < cx + PLAT_HALF:
				deco.add_box(Vector3(qx - 0.1, PLAT_TOP, cz + sd * (PLAT_OUT - 0.5) - 0.1), Vector3(qx + 0.1, PLAT_TOP + 3.6, cz + sd * (PLAT_OUT - 0.5) + 0.1))
				qx += 10.0
			deco.add_box(Vector3(cx - PLAT_HALF + 2.0, PLAT_TOP + 3.6, minf(cz + sd * 3.6, zo)), Vector3(cx + PLAT_HALF - 2.0, PLAT_TOP + 3.8, maxf(cz + sd * 3.6, zo)), true)
			deco.col = Color(1.0, 0.92, 0.75, 0.5)
			var lx := cx - PLAT_HALF + 6.0
			while lx < cx + PLAT_HALF - 4.0:
				deco.add_box(Vector3(lx - 1.0, PLAT_TOP + 3.54, cz + sd * 5.9 - 0.12), Vector3(lx + 1.0, PLAT_TOP + 3.6, cz + sd * 5.9 + 0.12), true)
				lx += 8.0
			deco.col = Color(0.45, 0.3, 0.2)
			for bx: float in [-50.0, -30.0, -10.0, 10.0, 30.0, 50.0]:
				deco.add_box(Vector3(cx + bx - 1.0, PLAT_TOP + 0.42, cz + sd * 7.1 - 0.25), Vector3(cx + bx + 1.0, PLAT_TOP + 0.5, cz + sd * 7.1 + 0.25))
				deco.add_box(Vector3(cx + bx - 1.0, PLAT_TOP, cz + sd * 7.1 - 0.05), Vector3(cx + bx + 1.0, PLAT_TOP + 0.42, cz + sd * 7.1 + 0.05))
			# landing and stairs down to the ground (east end, outside the platform)
			var zl0 := cz + sd * PLAT_OUT
			var zl1 := cz + sd * (PLAT_OUT + STAIR_W + 1.0)
			_solid(conc, Vector3(cx + PLAT_HALF - 9.0, DECK_Y - 1.2, minf(zl0, zl1)), Vector3(cx + PLAT_HALF - 3.0, PLAT_TOP, maxf(zl0, zl1)))
			_stairs(conc, cx + PLAT_HALF - 3.0, cz + sd * (PLAT_OUT + STAIR_W * 0.5 + 0.5))
			_sign(Vector3(cx - 20.0, PLAT_TOP + 2.8, cz + sd * (PLAT_OUT - 0.1)), _names[k], 130, false)
			# the ticket machine and the boards with the next trains
			var dk := desk(k, sd)
			deco.col = Color(0.12, 0.3, 0.55)
			deco.add_box(dk + Vector3(-0.45, 0, -0.25), dk + Vector3(0.45, 1.9, 0.25))
			col.add_aabb(dk + Vector3(-0.45, 0, -0.25), dk + Vector3(0.45, 1.9, 0.25))
			deco.col = Color(0.55, 0.85, 1.0, 0.5)
			deco.add_box(dk + Vector3(-0.32, 1.05, -0.27), dk + Vector3(0.32, 1.65, 0.27))
			for bx2: float in [-40.0, 30.0]:
				deco.col = Color(0.05, 0.06, 0.08)
				deco.add_box(Vector3(cx + bx2 - 0.06, PLAT_TOP + 2.35, cz + sd * 5.9 - 1.5), Vector3(cx + bx2 + 0.06, PLAT_TOP + 3.3, cz + sd * 5.9 + 1.5))
				for fc: float in [-1.0, 1.0]:
					var bl := Label3D.new()
					bl.font_size = 40
					bl.pixel_size = 0.0055
					bl.outline_size = 0
					bl.modulate = Color(1.0, 0.75, 0.25)
					bl.double_sided = false
					bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
					bl.width = 500.0
					bl.position = Vector3(cx + bx2 + fc * 0.07, PLAT_TOP + 2.83, cz + sd * 5.9)
					bl.rotation.y = fc * PI * 0.5
					bl.visibility_range_end = 60.0
					add_child(bl)
					_boards.append([bl, k, int(sd)])
			var foot := cx + PLAT_HALF - 3.0 + (PLAT_TOP - (gen.height_at(cx + PLAT_HALF + 10.0, cz + sd * 10.0) + 0.15)) / tan(STAIR_SLOPE)
			_sign(Vector3(foot + 2.5, gen.height_at(foot, cz + sd * 10.6) + 4.0, cz + sd * 10.6), "Вокзал «%s»\nскоростной поезд" % _names[k], 90, true)
		var mi := MeshInstance3D.new()
		mi.mesh = conc.commit(null, Mats.get_mat("concrete"))
		mi.visibility_range_end = 2400.0
		add_child(mi)
		var mi2 := MeshInstance3D.new()
		mi2.mesh = deco.commit(null, _mat)
		mi2.visibility_range_end = 900.0
		add_child(mi2)

func _solid(mb: MeshBuilder, mn: Vector3, mx: Vector3) -> void:
	mb.add_box(mn, mx)
	col.add_aabb(mn, mx)

## straight stairs going down eastwards from x_top (platform level) to the ground, centred on zc
func _stairs(mb: MeshBuilder, x_top: float, zc: float) -> void:
	var bottom := gen.height_at(x_top + 14.0, zc) + 0.15
	var rise := PLAT_TOP - bottom
	var run := rise / tan(STAIR_SLOPE)
	var n := int(ceil(rise / 0.18))
	var tread := run / n
	for i in n:
		var top := PLAT_TOP - (i + 1) * (rise / n)
		var x0 := x_top + i * tread
		mb.add_box(Vector3(x0, top - 0.3, zc - STAIR_W * 0.5), Vector3(x0 + tread, top, zc + STAIR_W * 0.5))
	var tp := Vector2(x_top, PLAT_TOP)
	var bp := Vector2(x_top + run, bottom)
	var d := (bp - tp).normalized()
	var nrm := Vector2(-d.y, d.x)
	if nrm.y < 0.0:
		nrm = -nrm
	var length2 := tp.distance_to(bp)
	var th := 0.4
	var c := (tp + bp) * 0.5 - nrm * th * 0.5
	var basis := Basis(Vector3(d.x, d.y, 0), Vector3(nrm.x, nrm.y, 0), Vector3(0, 0, 1))
	col.add_box(Transform3D(basis, Vector3(c.x, c.y, zc)), Vector3(length2, th, STAIR_W))
	for e: float in [-1.0, 1.0]:
		var z := zc + e * (STAIR_W * 0.5 + 0.05)
		mb.add_box_t(Transform3D(basis, Vector3((tp.x + bp.x) * 0.5, (tp.y + bp.y) * 0.5 + 0.9, z)), Vector3(length2, 0.06, 0.06))

## `facing`: turns fully to the camera (a sign seen from the platform high above stays readable
## instead of a squashed strip); otherwise it only turns round the vertical axis
func _sign(pos: Vector3, text: String, size: int, facing: bool) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.012
	l.outline_size = 12
	l.modulate = Color(1.0, 0.95, 0.75)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED if facing else BaseMaterial3D.BILLBOARD_FIXED_Y
	l.visibility_range_end = 220.0
	add_child(l)
