class_name AirPath
extends RefCounted
## The way of an aeroplane as a table: pushed back from the gate, along the taxiway, up from the runway, over the sea in
## gentle curves, down, along the taxiway and up to the other gate. Where it is after t seconds is only looked up, so any
## number of aeroplanes costs almost nothing and nothing can go wrong on the way.

enum {PUSH, TAXI, ROLL, CLIMB, CRUISE, DESCENT, BRAKE, TAXI_IN, DOCKED}
const PHASE_NAME := ["Буксировка", "Руление", "Взлёт", "Набор высоты", "Полёт", "Снижение", "Посадка", "Руление к выходу", "У выхода"]
const G := 9.81
const TAXI_Z := 255.0         # the taxiway of those that leave
const BACK_Z := 322.0         # and of those that come: nobody meets anybody
const RUN_Z := 400.0
const NOSE_Z := 102.0          # where the nose stands at a gate
const V_ROT := 76.0
const V_CRUISE := 235.0
const V_LAND := 68.0
const R_AIR := 1700.0
const FINAL := 2900.0

var p := PackedVector3Array()
var h := PackedFloat32Array()      # heading: the yaw of a node that looks along -Z
var v := PackedFloat32Array()
var s := PackedFloat32Array()
var t := PackedFloat32Array()
var k := PackedFloat32Array()      # curvature, + to the left
var pit := PackedFloat32Array()
var rol := PackedFloat32Array()
var ph := PackedByteArray()
var total := 0.0
var top := 0.0                     # cruising height
var low := 1e9                     # the least height over the ground on the way
var _vm := PackedFloat32Array()

static func ln(type: String) -> float:
	return float(Air.TYPES[type]["l"]) * 0.47

## the place of the aeroplane at a gate: the origin is on the ground between the main wheels
static func parked(a: Dictionary, g: int, type: String) -> Transform3D:
	return (a["frame"] as Transform3D) * Transform3D(Basis(), Vector3(float(Air.gates(a["id"])[g][0]), 0.05, NOSE_Z + ln(type)))

# ------------------------------------------------------------------ a pen that draws lines and arcs
var _at := Vector2.ZERO
var _dir := 0.0                    # angle of travel in the x-z plane
var _o := Vector2.ZERO             # where the drawing board lies
var _mx := 1.0                     # -1: mirrored (the runway is used towards the west)
var dx0 := 1.0                     # directions of take-off and landing
var dx1 := 1.0

func _pt(vmax: float, phase: int, curv: float, back := false) -> void:
	p.append(Vector3(_o.x + _at.x * _mx, 0.0, _o.y + _at.y))
	var d := _dir + (PI if back else 0.0)
	if _mx < 0.0:
		d = PI - d
	h.append(atan2(-cos(d), -sin(d)))
	_vm.append(vmax)
	ph.append(phase)
	k.append(curv * _mx)

## the board of an airport: x along the runway in the direction of travel, 0 at the middle of the terminal
func _board(a: Dictionary, dx: float) -> void:
	var q := (a["frame"] as Transform3D).origin
	_o = Vector2(q.x, q.z)
	_mx = dx

static func _run(a: Dictionary, dx: float) -> Vector2:
	return Vector2(a["run"][0], a["run"][1]) if dx > 0.0 else Vector2(-float(a["run"][1]), -float(a["run"][0]))

func _to_world() -> void:
	_at = Vector2(_o.x + _at.x * _mx, _o.y + _at.y)
	if _mx < 0.0:
		_dir = PI - _dir
	_o = Vector2.ZERO
	_mx = 1.0

func _line(l: float, vmax: float, phase: int, step: float, back := false) -> void:
	if l <= 0.01:
		return
	var n := maxi(1, roundi(l / step))
	for i in n:
		_at += Vector2(cos(_dir), sin(_dir)) * (l / n)
		_pt(vmax, phase, 0.0, back)

## turns by an angle (+: to the left, that is from +x towards -z)
func _arc(r: float, ang: float, vmax: float, phase: int, step: float, back := false) -> void:
	var n := maxi(1, roundi(absf(ang) * r / step))
	var da := -ang / n
	for i in n:
		var c := 2.0 * r * sin(absf(da) * 0.5)
		_at += Vector2(cos(_dir + da * 0.5), sin(_dir + da * 0.5)) * c
		_dir += da
		_pt(vmax, phase, (1.0 if ang > 0.0 else -1.0) / r * (-1.0 if back else 1.0), back)

func _start(at: Vector2, dir: float) -> void:
	_at = at
	_dir = dir

# ------------------------------------------------------------------ the whole way
## from the gate to the beginning of the runway
func leave(a: Dictionary, g: int, type: String, dx: float) -> void:
	_board(a, dx)
	var gx: float = float(Air.gates(a["id"])[g][0]) * dx
	var r := 42.0
	_start(Vector2(gx, NOSE_Z + ln(type)), PI * 0.5)
	_pt(0.0, PUSH, 0.0, true)
	# pushed straight back, then the tail swings round until it stands on the taxiway
	_line(TAXI_Z - r - NOSE_Z - ln(type), 4.4, PUSH, 3.0, true)
	_arc(r, PI * 0.5, 3.6, PUSH, 3.0, true)
	_dir = PI
	_vm[-1] = 0.0
	var x0 := _run(a, dx).x + 50.0
	_line(gx + r - (x0 + 36.0), 17.0, TAXI, 6.0)
	_arc(36.0, PI * 0.5, 9.0, TAXI, 3.0)
	_line(RUN_Z - TAXI_Z - 72.0, 13.0, TAXI, 5.0)
	_arc(36.0, PI * 0.5, 8.0, TAXI, 3.0)
	_vm[-1] = 1.5

## the run and the first kilometre straight on; returns the index at which it leaves the ground
func _take_off(a: Dictionary, dx: float) -> int:
	var run := _run(a, dx).y - _run(a, dx).x - 50.0 - 36.0
	var need := minf(V_ROT * V_ROT / (2.0 * 3.1), run - 60.0)
	_line(need, 90.0, ROLL, 8.0)
	var up_ := p.size() - 1
	_line(run - need + 500.0, V_CRUISE, CLIMB, 16.0)
	return up_

## from the touch-down to the gate
func _arrive(b: Dictionary, g: int, type: String, dx: float) -> void:
	var gx: float = float(Air.gates(b["id"])[g][0]) * dx
	var r := 42.0
	var xe := _run(b, dx).y - 60.0
	_line(xe - 36.0 - _at.x, 200.0, BRAKE, 8.0)
	_arc(36.0, PI * 0.5, 10.0, TAXI_IN, 3.0)
	_line(RUN_Z - BACK_Z - 72.0, 12.0, TAXI_IN, 5.0)
	_arc(36.0, PI * 0.5, 10.0, TAXI_IN, 3.0)
	_line(xe - 36.0 - (gx + r), 17.0, TAXI_IN, 6.0)
	_arc(r, -PI * 0.5, 7.0, TAXI_IN, 3.0)
	_line(BACK_Z - r - NOSE_Z - ln(type), 6.0, TAXI_IN, 3.0)
	_vm[-1] = 0.0

static func whole(a: Dictionary, g0: int, b: Dictionary, g1: int, type: String, gen: WorldGen) -> AirPath:
	# of all ways that lead there the shortest with free air under it: either end of either runway, curves to either side
	var best := []
	var bs := 1e18
	for da: float in [1.0, -1.0]:
		for db: float in [1.0, -1.0]:
			var qa := (a["frame"] as Transform3D).origin
			var qb := (b["frame"] as Transform3D).origin
			var a0 := Vector2(qa.x + (_run(a, da).y + 500.0) * da, qa.z + RUN_Z)
			var b0 := Vector2(qb.x + (_run(b, db).x + 410.0 - FINAL) * db, qb.z + RUN_Z)
			for w in 4:
				var d := _dubins(a0, 0.0 if da > 0.0 else PI, b0, 0.0 if db > 0.0 else PI, R_AIR, w)
				if d.is_empty():
					continue
				var l := (absf(d[0]) + absf(d[2])) * R_AIR + float(d[1])
				if l > bs:
					continue
				var cost := l + _hits(a0, 0.0 if da > 0.0 else PI, d, R_AIR, l, gen) * 700.0
				if cost < bs:
					bs = cost
					best = [d, da, db]
	var o := AirPath.new()
	o.dx0 = best[1]
	o.dx1 = best[2]
	o.leave(a, g0, type, o.dx0)
	var up_ := o._take_off(a, o.dx0)
	o._to_world()
	var dd: Array = best[0]
	if absf(dd[0]) > 0.001:
		o._arc(R_AIR, dd[0], V_CRUISE, CRUISE, 25.0)
	o._line(dd[1], V_CRUISE, CRUISE, 25.0)
	if absf(dd[2]) > 0.001:
		o._arc(R_AIR, dd[2], V_CRUISE, CRUISE, 25.0)
	o._board(b, o.dx1)
	o._start(Vector2(_run(b, o.dx1).x + 410.0 - FINAL, RUN_Z), 0.0)
	o._line(FINAL, 110.0, DESCENT, 16.0)
	var td := o.p.size() - 1
	o._arrive(b, g1, type, o.dx1)
	o._heights(up_, td)
	o._speeds()
	for i in range(up_ + 60, td - 40, 4):
		o.low = minf(o.low, o.p[i].y - maxf(gen.height_at(o.p[i].x, o.p[i].z), 0.0))
	return o

## only what is seen from the airport itself: up from the gate and away
static func away(a: Dictionary, g: int, type: String, dx := 1.0) -> AirPath:
	var o := AirPath.new()
	o.dx0 = dx
	o.leave(a, g, type, dx)
	var up_ := o._take_off(a, dx)
	o._line(5200.0, V_CRUISE, CLIMB, 25.0)
	o._heights(up_, -1)
	o._speeds()
	return o

## and the other way round: from the horizon to the gate
static func home(b: Dictionary, g: int, type: String, dx := 1.0) -> AirPath:
	var o := AirPath.new()
	o.dx1 = dx
	o._board(b, dx)
	o._start(Vector2(_run(b, dx).x + 410.0 - 6000.0, RUN_Z), 0.0)
	o._pt(130.0, DESCENT, 0.0)
	o._line(6000.0, 130.0, DESCENT, 20.0)
	var td := o.p.size() - 1
	o._arrive(b, g, type, dx)
	o._heights(-1, td)
	o._speeds()
	return o

# ------------------------------------------------------------------ curves over the sea
## [angle of the first curve (+ left), straight, angle of the last curve]; w: 0 LSL, 1 RSR, 2 LSR, 3 RSL
static func _dubins(a: Vector2, ha: float, b: Vector2, hb: float, r: float, w: int) -> Array:
	var l0 := w == 0 or w == 2
	var l1 := w == 0 or w == 3
	var ca := a + Vector2(sin(ha), -cos(ha)) * (r if l0 else -r)
	var cb := b + Vector2(sin(hb), -cos(hb)) * (r if l1 else -r)
	var d := cb - ca
	var dist := d.length()
	var base := atan2(d.y, d.x)
	var head := base
	var straight := dist
	if l0 != l1:
		if dist < 2.0 * r + 1.0:
			return []
		var off := asin(2.0 * r / dist)
		straight = sqrt(dist * dist - 4.0 * r * r)
		head = base - off if l0 else base + off
	# a curve to the left lowers the angle, one to the right raises it
	var t0 := fposmod(ha - head if l0 else head - ha, TAU)
	var t1 := fposmod(head - hb if l1 else hb - head, TAU)
	if t0 > TAU - 0.001:
		t0 = 0.0
	if t1 > TAU - 0.001:
		t1 = 0.0
	return [t0 if l0 else -t0, straight, t1 if l1 else -t1]

## how much of a way lies in mountains
static func _hits(a: Vector2, ha: float, d: Array, r: float, l: float, gen: WorldGen) -> float:
	var o := AirPath.new()
	o._start(a, ha)
	if absf(d[0]) > 0.001:
		o._arc(r, d[0], 1.0, 0, 200.0)
	o._line(d[1], 1.0, 0, 200.0)
	if absf(d[2]) > 0.001:
		o._arc(r, d[2], 1.0, 0, 200.0)
	var n := 0.0
	for i in o.p.size():
		var at_ := float(i) / o.p.size() * l
		var y := minf(120.0 + at_ * 0.13, 150.0 + (l - at_) * 0.08)
		n += clampf((gen.height_at(o.p[i].x, o.p[i].z) + 110.0 - y) / 100.0, 0.0, 1.0)
	return n

# ------------------------------------------------------------------ heights, speeds, time
func _heights(up_: int, td: int) -> void:
	var n := p.size()
	s.resize(n)
	s[0] = 0.0
	for i in range(1, n):
		s[i] = s[i - 1] + Vector2(p[i].x - p[i - 1].x, p[i].z - p[i - 1].z).length()
	var s0 := s[up_] if up_ >= 0 else -1e9
	var s1 := s[td] if td >= 0 else 1e9
	var ground := WorldGen.CITY_Y + 0.05
	if up_ >= 0 and td >= 0:
		top = clampf((s1 - s0) * 0.055, 420.0, 1650.0)
	else:
		top = 700.0
	for i2 in n:
		var y := ground
		if s[i2] > s0 and s[i2] < s1:
			# the climb begins gently, the descent ends gently
			var u := s[i2] - s0
			var d := s1 - s[i2]
			var up_y := u * u / 5200.0 if u < 420.0 else 420.0 * 420.0 / 5200.0 + (u - 420.0) * 0.1615
			var dn_y := d * d / 9000.0 if d < 280.0 else 280.0 * 280.0 / 9000.0 + (d - 280.0) * 0.0622
			if d > 2900.0:
				dn_y += (d - 2900.0) * 0.045
			y = ground + _soft(_soft(up_y, top, 160.0), dn_y, 90.0) if up_ >= 0 else ground + minf(dn_y, top)
			if up_ >= 0 and td < 0:
				y = ground + _soft(up_y, top, 160.0)
		p[i2].y = y
	pit.resize(n)
	rol.resize(n)
	for i3 in n:
		var a := maxi(i3 - 2, 0)
		var b := mini(i3 + 2, n - 1)
		var ds := maxf(s[b] - s[a], 0.01)
		pit[i3] = atan2(p[b].y - p[a].y, ds)
	for i4 in n:
		if ph[i4] in [CLIMB, CRUISE, DESCENT]:
			if s[i4] < s0 + 300.0:
				ph[i4] = CLIMB
			elif p[i4].y < ground + top - 25.0 and s[i4] - s0 < (s1 - s0) * 0.5:
				ph[i4] = CLIMB
			elif p[i4].y < ground + top - 25.0:
				ph[i4] = DESCENT
			else:
				ph[i4] = CRUISE

## the smaller of two, rounded where they meet
static func _soft(a: float, b: float, r: float) -> float:
	var d := clampf(0.5 + 0.5 * (b - a) / r, 0.0, 1.0)
	return lerpf(b, a, d) - r * d * (1.0 - d)

func _acc(i: int) -> float:
	return [0.6, 1.1, 3.1, 2.2, 2.2, 1.7, 3.0, 1.2, 1.0][ph[i]]

func _speeds() -> void:
	var n := p.size()
	v.resize(n)
	for i in n:
		var x := _vm[i]
		if absf(k[i]) > 0.0001 and ph[i] in [CLIMB, CRUISE, DESCENT]:
			x = minf(x, sqrt(G * tan(deg_to_rad(30.0)) / absf(k[i])) * 1.9)     # (tighter than a real one, the sea is small)
		v[i] = x
	for i2 in range(1, n):
		v[i2] = minf(v[i2], sqrt(v[i2 - 1] * v[i2 - 1] + 2.0 * _acc(i2) * (s[i2] - s[i2 - 1])))
	for i3 in range(n - 2, -1, -1):
		var dec: float = _acc(i3)
		v[i3] = minf(v[i3], sqrt(v[i3 + 1] * v[i3 + 1] + 2.0 * dec * (s[i3 + 1] - s[i3])))
		if ph[i3 + 1] == BRAKE and ph[i3] == DESCENT:
			v[i3] = minf(v[i3], V_LAND)
	t.resize(n)
	t[0] = 0.0
	for i4 in range(1, n):
		var m := (v[i4] + v[i4 - 1]) * 0.5
		t[i4] = t[i4 - 1] + (s[i4] - s[i4 - 1]) / maxf(m, 0.7)
	# the bank follows the curve, a little late and never suddenly
	var r := 0.0
	for i5 in n:
		var want := 0.0
		if ph[i5] in [CLIMB, CRUISE, DESCENT]:
			want = clampf(atan(v[i5] * v[i5] * k[i5] / G) * 0.62, -0.42, 0.42)
		var dt := t[i5] - t[maxi(i5 - 1, 0)]
		r = move_toward(r, want, dt * 0.09)
		rol[i5] = r
		if ph[i5] == CLIMB:
			pit[i5] += 0.045
		elif ph[i5] == DESCENT:
			pit[i5] += 0.035 + 0.05 * smoothstep(60.0, 8.0, p[i5].y - WorldGen.CITY_Y)
	# no jump in the nose at take-off and touch-down
	for q in 3:
		var c := pit.duplicate()
		for i6 in range(3, n - 3):
			pit[i6] = (c[i6 - 3] + c[i6 - 2] + c[i6 - 1] + c[i6] + c[i6 + 1] + c[i6 + 2] + c[i6 + 3]) / 7.0
	total = t[n - 1]

var _i := 0

## where it is after x seconds: {xf, v, ph, i}
func at(x: float) -> Dictionary:
	var n := p.size()
	x = clampf(x, 0.0, total)
	if _i >= n - 1 or t[_i] > x:
		_i = 0
	if _i == 0 and n > 2:
		_i = maxi(t.bsearch(x) - 1, 0)
	while _i < n - 2 and t[_i + 1] < x:
		_i += 1
	var a := _i
	var b := mini(a + 1, n - 1)
	var dt := t[b] - t[a]
	var f := 0.0
	if dt > 0.0001:
		# along the piece with an even change of speed
		var u := (x - t[a]) / dt
		var va := maxf(v[a], 0.0)
		var vb := maxf(v[b], 0.0)
		f = (va * u + (vb - va) * u * u * 0.5) / maxf((va + vb) * 0.5, 0.001) if va + vb > 0.01 else u
	var pos := p[a].lerp(p[b], f)
	var yaw := lerp_angle(h[a], h[b], f)
	var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lerpf(pit[a], pit[b], f)) * Basis(Vector3.BACK, lerpf(rol[a], rol[b], f))
	return {"xf": Transform3D(bs, pos), "v": lerpf(v[a], v[b], f), "ph": ph[b] if x < total - 0.01 else DOCKED, "i": a}

## seconds at which a phase begins (-1: there is none)
func begin(phase: int) -> float:
	for i in ph.size():
		if ph[i] == phase:
			return t[i]
	return -1.0
