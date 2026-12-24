class_name RaceAI
extends VehicleAI
## A racing driver: follows the racing line, knows how fast every corner goes and where to brake for it, looks for a
## way past slower cars and leaves room when somebody is beside. Weaker drivers use less of the grip and miss the
## best speed by a little in every corner.

var track: RaceLine
var lim := PackedFloat32Array()     # the speed at every point
var field: Array = []               # entries of the race: {v, i (point), …}
var me := {}
var skill := 0.95                   # 0.8 a beginner … 1.0 the best
var bold := 0.5                     # how early he tries to get past
var i := 0
var side := 0.0                     # beside the racing line, + right (moves slowly)
var side_want := 0.0
var top := 999.0                    # a limit from outside (formation, the safety car)
var stop_at := -1                   # come to a stand at this point (tests, the pit)
var _hold_side := 0.0
var _mood := 1.0                    # today, in this corner
var _mood_t := 0.0
var _slow_t := 0.0
var _back_t := 0.0
var _far_i := -1                    # the farthest point so far, and for how long it has been the farthest
var _far_t := 0.0
var _slog_i := -1
var _slog_t := 0.0
var _rng := RandomNumberGenerator.new()
var off_t := 0.0                    # seconds beside the asphalt
const WIDE := 0.8                  # how much of the drift off the line is steered against
var _k := {}

func _init() -> void:
	racer = true

func start(t: RaceLine, v: Vehicle, wet := 0.0, snow := 0.0) -> void:
	goal = Goal.RACE
	track = t
	_rng.seed = hash(v.get_instance_id())
	i = t.find(v.global_position)
	var k := RaceLine.sheet(v.spec, v.upgrades, wet, snow)
	lim = t.speeds(k, RaceLine.share(k))
	_k = k

func update(v: Vehicle, dt: float) -> void:
	v.reverse_request = false
	if goal == Goal.STOP or track == null:
		v.throttle = 0.0
		v.brake = 0.6
		v.steer = 0.0 if absf(v.speed) < 3.0 else clampf(_steer_to(v, _aim(v, 14.0)), -1.0, 1.0)
		v.handbrake = absf(v.speed) < 1.0
		return
	var p := v.global_position
	i = track.find(p, i)
	var sp := absf(v.speed)
	_mood_t -= dt
	if _mood_t <= 0.0:
		_mood_t = _rng.randf_range(2.0, 5.0)
		_mood = 1.0 - _rng.randf_range(0.0, 1.0 - clampf(skill, 0.7, 1.0)) * 0.7
	var at := track.side(p, i)
	off_t = off_t + dt if absf(at) > track.half[i] + 0.8 else 0.0
	# ---- how fast
	var want := 999.0
	var look := int(sp * 0.25 / track.ds) + 1
	for q in range(0, look + 1):
		want = minf(want, lim[track._ix(i + q)])
	want *= sqrt(clampf(skill, 0.5, 1.02)) * _mood
	want = minf(want, top)
	if off_t > 0.0:
		want = minf(want, 24.0)
	if stop_at >= 0:
		var left := float(posmod(stop_at - i, track.size()) if track.closed else stop_at - i) * track.ds
		want = minf(want, sqrt(maxf(left - 2.0, 0.0) * 2.0 * 6.0))
	# ---- the others
	want = _others(v, dt, p, at, sp, want)
	side = move_toward(side, side_want, dt * clampf(sp * 0.12, 1.0, 5.0))
	var aim := _aim(v, 7.0 + sp * 0.42)
	# a fast car runs wide of the line it steers for (over 300 km/h by two metres, on to the grass): it aims as
	# far to the other side of it
	var room := maxf(track.half[i] - _edge(sp), 0.0)
	var wide := clampf(at - clampf(track.off[i] + side, -room, room), -3.0, 3.0) * smoothstep(20.0, 60.0, sp)
	aim -= track.rt[i] * wide * WIDE
	var steer := _steer_to(v, aim)
	# what the corner takes of the grip is missing for the engine and the brakes
	var hold: float = float(_k["mu"]) * float(_k["corner"]) * (9.81 + float(_k["aero"]) * sp * sp)
	# pushed off the line, the way back is a tighter bend than the line itself: slow enough for that one
	var la := v.to_local(aim)
	var ld := maxf(Vector2(la.x, la.z).length(), 3.0)
	var back_k := 2.0 * absf(la.x) / (ld * ld)
	if back_k > 0.004 and stop_at < 0:
		want = minf(want, maxf(sqrt((0.95 if off_t <= 0.0 else 0.6) * hold / back_k), 7.0))
	# ---- no way forward for long (two cars locked together at a wall): lifted out
	var gone := i - _far_i
	if track.closed:
		gone = posmod(gone + track.size() / 2, track.size()) - track.size() / 2
	if _far_i < 0 or gone >= 3 or want < 3.0:
		_far_i = i
		_far_t = 0.0
	else:
		_far_t += dt
		if _far_t > 11.0:
			_far_t = 0.0
			_far_i = -1
			_back_t = 0.0
			put_back(v)
	# two that hang on to each other can crawl along like that for a minute: less than 45 m in ten seconds is not racing
	_slog_t += dt
	if _slog_i < 0 or stop_at >= 0:
		_slog_i = i
		_slog_t = 0.0
	elif _slog_t > 10.0:
		var made := i - _slog_i
		if track.closed:
			made = posmod(made + track.size() / 2, track.size()) - track.size() / 2
		_slog_i = i
		_slog_t = 0.0
		if made * track.ds < 45.0:
			_back_t = 0.0
			put_back(v)
	# ---- stuck: back up, and at last the marshals put the car on the road again
	if _back_t > 0.0:
		_back_t -= dt
		v.throttle = 0.0
		v.brake = 1.0
		v.reverse_request = true
		v.handbrake = false
		v.steer = -steer
		return
	if sp < 1.5 and want > 3.0:
		_slow_t += dt
		if _slow_t > 1.6 and fmod(_slow_t, 3.2) < dt * 1.5:
			_back_t = 1.3
		if _slow_t > 9.0:
			_slow_t = 0.0
			put_back(v)
	elif sp > 4.0:
		_slow_t = 0.0
	v.steer = clampf(steer, -1.0, 1.0)
	v.handbrake = false
	if want < 0.6:
		v.throttle = 0.0
		v.brake = 1.0
		return
	var use := maxf(absf(v.angular_velocity.y), sp * absf(track.bend[track._ix(i + 2)])) * sp / hold
	var free := sqrt(maxf(1.0 - use * use, 0.03))
	if v.speed < want - 0.4:
		v.throttle = clampf(free * hold * float(_k["driven"]) * float(_k["m"]) / float(_k["pw"]), 0.12, 1.0)
		v.brake = 0.0
		# wheels turned far: no full throttle out of a hairpin
		if absf(steer) > 0.85 and sp > 9.0:
			v.throttle = minf(v.throttle, 0.5)
	elif v.speed > want + 0.8:
		v.throttle = 0.0
		v.brake = clampf((v.speed - want) / 3.5, 0.15, 1.0) * maxf(free, 0.3)
	else:
		v.throttle = 0.45
		v.brake = 0.0

## how near to the edge of the road a car dares to go beside another one: the faster, the less
func _edge(sp: float) -> float:
	return 1.4 + clampf((sp - 35.0) * 0.04, 0.0, 1.6) + clampf((sp - 75.0) * 0.05, 0.0, 1.4)

## a point of the line some metres ahead
func _aim(_v: Vehicle, dist: float) -> Vector3:
	var f := dist / track.ds
	var a := track._ix(i + int(f))
	var b := track._ix(i + int(f) + 1)
	var p := track.line[a].lerp(track.line[b], f - int(f))
	# (beyond 270 km/h the line itself is too near to the grass: a prototype that ran wide there was lost)
	if absf(side) > 0.05 or absf(_v.speed) > 75.0:
		var lm := maxf(track.half[a] - _edge(absf(_v.speed)), 0.0)
		var o := clampf(track.off[a] + side, -lm, lm)
		p = track.c[a] + track.rt[a] * o + (track.c[b] - track.c[a]) * (f - int(f))
	return p

## pure pursuit: the wheel angle whose circle passes through the point
func _steer_to(v: Vehicle, p: Vector3) -> float:
	var l := v.to_local(p)
	var d := Vector2(l.x, l.z).length()
	if d < 0.5:
		return 0.0
	var ang := atan2(l.x, -l.z)
	var sz: Vector3 = v.data.get("size", Vector3(1.8, 1.4, 4.5))
	var wb := maxf(sz.z * 0.6, 0.9)
	var need := atan(2.0 * sin(clampf(ang, -PI * 0.5, PI * 0.5)) / d * wb)
	var most := 0.62 * lerpf(1.0, 0.28, clampf(absf(v.speed) / 42.0, 0.0, 1.0)) * (float(v.rs["steer"]) if not v.rs.is_empty() else 1.0)
	var s := need / most * 1.15
	return s if absf(ang) < PI * 0.5 else signf(ang)

## cars around: get past, make room, or stay behind
func _others(_v: Vehicle, dt: float, _p: Vector3, at: float, sp: float, want: float) -> float:
	_hold_side -= dt
	var n := track.size()
	var free := maxf(track.half[i] - 1.6, 0.0)
	var base := track.off[track._ix(i + 3)]
	var move := false
	for e in field:
		if is_same(e, me) or not is_instance_valid(e["v"]) or bool(e.get("out", false)):
			continue
		var ov: Vehicle = e["v"]
		var gap := float(e["i"]) - i
		if track.closed:
			gap = wrapf(gap, -n * 0.5, n * 0.5)
		gap *= track.ds
		if gap < -9.0 or gap > 12.0 + sp * 1.1:
			continue
		var op := ov.global_position
		var oi := int(e["i"])
		var oat := track.side(op, oi)
		var osp := maxf(ov.speed, 0.0)
		gap = track.fwd(i).dot(op - _p) if absf(gap) < 40.0 else gap
		# right behind him, whatever is planned: at speed a touch on his tail throws both off the road
		if sp > 32.0 and gap > 4.0 and absf(oat - at) < 2.2 and gap < 20.0:
			want = minf(want, maxf(osp + (gap - 6.3) * 1.2, 4.0))
		if absf(gap) < 5.5:
			# side by side: leave him a car's width
			if absf(oat - at) < 2.9:
				var way := signf(at - oat) if absf(at - oat) > 0.2 else (1.0 if oat < 0.0 else -1.0)
				side_want = clampf(oat + way * 3.2, -free, free) - base
				_hold_side = 0.7
				move = true
		elif gap > 0.0 and absf(oat - (base + side)) < 2.4:
			var closing := sp - osp
			var reach := 7.0 + maxf(closing, 0.0) * lerpf(1.0, 1.9, bold)
			if gap < reach + 6.0 and closing > -1.5:
				# to the side with more room
				var l := oat - 3.1
				var r := oat + 3.1
				var can_l := l > -free
				var can_r := r < free
				if can_l or can_r:
					var go := r
					if can_l and (not can_r or absf(l - (base + side)) < absf(r - (base + side))):
						go = l
					side_want = go - base
					_hold_side = 1.4
					move = true
			if gap < 5.8 + maxf(closing, 0.0) * 0.55:
				want = minf(want, maxf(osp - 1.0, 4.0))
	if not move and _hold_side <= 0.0:
		side_want = 0.0
	return want

## the marshals: back on the road, standing, the right way round
func put_back(v: Vehicle) -> void:
	var j := track._ix(i + 1)
	for t in 8:
		var q := track.c[track._ix(j - t * 2)]
		var clear := true
		for e in field:
			if is_instance_valid(e["v"]) and e["v"] != v and (e["v"] as Vehicle).global_position.distance_to(q) < 7.0:
				clear = false
		if clear:
			j = track._ix(j - t * 2)
			break
	v.global_transform = Transform3D(Basis(Vector3.UP, track.yaw(j)), track.c[j] + Vector3(0, 0.7, 0))
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	v.health = maxf(v.health, v.max_health * 0.5)
