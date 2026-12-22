class_name RaceLine
extends RefCounted
## A race track as a chain of points STEP metres apart: the middle of the road, how wide it is, the line fast drivers
## take through the corners (K1999: every point is moved across the road until the bend is spread evenly) and how
## tight that line is. From it come the speed a car can carry at every point, the lap time it is worth, the places
## on the grid and who is ahead of whom.

const STEP := 5.0

var id := ""
var closed := true
var c := PackedVector3Array()        # middle of the road
var rt := PackedVector3Array()       # to the right of the way
var half := PackedFloat32Array()     # half the width of the asphalt
var off := PackedFloat32Array()      # the racing line, metres to the right of the middle
var line := PackedVector3Array()     # the racing line itself
var bend := PackedFloat32Array()     # its curvature (1/radius), + turns right
var ds := STEP
var length := 0.0

# ------------------------------------------------------------------ making one
## corners [x, z, radius] joined by straights; the last joins the first when closed
static func fillet(pts: Array, y: float, loop := true) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := pts.size()
	for i in n:
		var p := Vector2(float(pts[i][0]), float(pts[i][1]))
		if not loop and (i == 0 or i == n - 1):
			out.append(Vector3(p.x, y, p.y))
			continue
		var a := Vector2(float(pts[(i + n - 1) % n][0]), float(pts[(i + n - 1) % n][1]))
		var b := Vector2(float(pts[(i + 1) % n][0]), float(pts[(i + 1) % n][1]))
		var da := (a - p).normalized()
		var db := (b - p).normalized()
		var ang := acos(clampf(da.dot(db), -1.0, 1.0))
		if ang > 3.10:
			out.append(Vector3(p.x, y, p.y))
			continue
		var cut := minf(float(pts[i][2]) / tan(ang * 0.5), minf(p.distance_to(a), p.distance_to(b)) * 0.48)
		var r := cut * tan(ang * 0.5)
		var o := p + (da + db).normalized() * (r / sin(ang * 0.5))
		var s0 := p + da * cut - o
		var turn := PI - ang
		var way := 1.0 if da.cross(db) < 0.0 else -1.0
		var k := maxi(3, int(turn * r / 4.0))
		for j in k + 1:
			var q := o + s0.rotated(way * turn * j / k)
			out.append(Vector3(q.x, y, q.y))
	return out

## from any chain of points; widths: one number, or a Callable(p) -> half width
func build(pts: PackedVector3Array, half_width: Variant, loop := true) -> RaceLine:
	closed = loop
	var chain := pts.duplicate()
	if loop:
		chain.append(pts[0])
	var total := 0.0
	for i in chain.size() - 1:
		total += chain[i].distance_to(chain[i + 1])
	length = total
	var n := maxi(8, int(round(total / STEP)))
	ds = total / n
	var cnt := n if loop else n + 1
	c.resize(cnt)
	var seg := 0
	var done := 0.0
	for i in cnt:
		var want := i * ds
		while seg < chain.size() - 2 and done + chain[seg].distance_to(chain[seg + 1]) < want:
			done += chain[seg].distance_to(chain[seg + 1])
			seg += 1
		var l := chain[seg].distance_to(chain[seg + 1])
		c[i] = chain[seg].lerp(chain[seg + 1], clampf((want - done) / maxf(l, 0.001), 0.0, 1.0))
	rt.resize(cnt)
	half.resize(cnt)
	off.resize(cnt)
	for i in cnt:
		var d := c[_ix(i + 1)] - c[_ix(i - 1)]
		d.y = 0.0
		d = d.normalized()
		rt[i] = Vector3(-d.z, 0, d.x)
		half[i] = float((half_width as Callable).call(c[i])) if half_width is Callable else float(half_width)
	_relax()
	line.resize(cnt)
	for i in cnt:
		line[i] = c[i] + rt[i] * off[i]
	bend.resize(cnt)
	for i in cnt:
		bend[i] = _curve(line[_ix(i - 2)], line[i], line[_ix(i + 2)])
	# a little smoothing: single points must not make the driver brake
	for r in 2:
		var b2 := bend.duplicate()
		for i in cnt:
			b2[i] = (bend[_ix(i - 1)] + bend[i] * 2.0 + bend[_ix(i + 1)]) * 0.25
		bend = b2
	return self

func size() -> int:
	return c.size()

func _ix(i: int) -> int:
	var n := c.size()
	return posmod(i, n) if closed else clampi(i, 0, n - 1)

static func _curve(a: Vector3, b: Vector3, d: Vector3) -> float:
	var x1 := b.x - a.x
	var z1 := b.z - a.z
	var x2 := d.x - b.x
	var z2 := d.z - b.z
	var x3 := d.x - a.x
	var z3 := d.z - a.z
	var q := sqrt((x1 * x1 + z1 * z1) * (x2 * x2 + z2 * z2) * (x3 * x3 + z3 * z3))
	return 2.0 * (x1 * z2 - z1 * x2) / q if q > 0.0001 else 0.0

func _spot(i: int) -> Vector3:
	return c[i] + rt[i] * off[i]

## the fast line: coarse steps first, then finer ones
func _relax() -> void:
	var n := c.size()
	for s: int in [16, 8, 4, 2]:
		if n < s * 6:
			continue
		var m := n / s
		var idx := PackedInt32Array()
		for k in m:
			idx.append(int(float(k) * n / m))
		if not closed:
			idx.append(n - 1)
		var cnt := idx.size()
		for it in (90 if s >= 8 else 40):
			for k in cnt:
				if not closed and (k < 2 or k > cnt - 3):
					continue
				var i := idx[k]
				var a := _spot(idx[posmod(k - 1, cnt)])
				var b := _spot(idx[posmod(k + 1, cnt)])
				var aa := _spot(idx[posmod(k - 2, cnt)])
				var bb := _spot(idx[posmod(k + 2, cnt)])
				var here := _spot(i)
				var r0 := _curve(aa, a, here)
				var r1 := _curve(here, b, bb)
				var la := here.distance_to(a)
				var lb := here.distance_to(b)
				var want := (lb * r0 + la * r1) / maxf(la + lb, 0.001)
				# where the road's cross-section meets the straight between the neighbours: curvature 0
				var ab := b - a
				var nrm := rt[i]
				var den := nrm.x * ab.z - nrm.z * ab.x
				if absf(den) < 0.001:
					continue
				var t0 := ((a.x - c[i].x) * ab.z - (a.z - c[i].z) * ab.x) / den
				var dr := _curve(a, c[i] + nrm * (t0 + 0.05), b) / 0.05
				if absf(dr) < 0.0000001:
					continue
				var lim := maxf(half[i] - 1.5, 0.0)
				off[i] = clampf(t0 + want / dr, -lim, lim)
		# the points in between
		for k in (cnt if closed else cnt - 1):
			var i0 := idx[k]
			var i1 := idx[(k + 1) % cnt]
			var span := posmod(i1 - i0, n) if closed else i1 - i0
			for j in range(1, span):
				var t := float(j) / span
				t = t * t * (3.0 - 2.0 * t) if s > 2 else t
				off[_ix(i0 + j)] = lerpf(off[i0], off[i1], t)

# ------------------------------------------------------------------ where am I
## the point of the track nearest to p; hint: where it was a moment ago (-1: look everywhere)
func find(p: Vector3, hint := -1) -> int:
	var n := c.size()
	var best := 0
	var bd := INF
	if hint >= 0:
		for k in range(-6, 26):
			var i := _ix(hint + k)
			var d := Vector2(c[i].x - p.x, c[i].z - p.z).length_squared()
			if d < bd:
				bd = d
				best = i
		if bd < 60.0 * 60.0:
			return best
		bd = INF
	for i in n:
		var d2 := Vector2(c[i].x - p.x, c[i].z - p.z).length_squared()
		if d2 < bd:
			bd = d2
			best = i
	return best

## metres to the right of the middle
func side(p: Vector3, i: int) -> float:
	return rt[i].x * (p.x - c[i].x) + rt[i].z * (p.z - c[i].z)

## metres along from the start line, finer than the points
func along(p: Vector3, i: int) -> float:
	var f := fwd(i)
	return i * ds + f.x * (p.x - c[i].x) + f.z * (p.z - c[i].z)

func fwd(i: int) -> Vector3:
	return Vector3(rt[i].z, 0, -rt[i].x)

func yaw(i: int) -> float:
	var f := fwd(i)
	return atan2(-f.x, -f.z)

## place k on the grid (0: pole), in front of the line; [position, yaw]
func grid(k: int, gap := 8.0) -> Array:
	var i := _ix(-2 - int((k * gap + 4.0) / ds)) if closed else 0
	var w := minf(half[i] * 0.5, 3.2)
	var p := c[i] + rt[i] * (w if k % 2 == 1 else -w)
	if not closed:
		p -= fwd(i) * (k * gap)
	return [p, yaw(i)]

# ------------------------------------------------------------------ how fast
## what matters of a car: {m, pw, top, mu, aero, brk, driven, rs}
static func sheet(spec: Dictionary, upgrades := {}, wet := 0.0, snow := 0.0) -> Dictionary:
	var tl := clampi(int(upgrades.get("turbo", 0)), 0, 3)
	var e := int(upgrades.get("engine", 0))
	var m := float(spec["mass"])
	var pw := float(spec["power"]) * (1.0 + 0.12 * e + float(Vehicle.TURBO_POWER[tl]))
	var top := float(spec["top"]) / 3.6 * (1.0 + 0.04 * e + float(Vehicle.TURBO_TOP[tl]))
	var mu := float(spec.get("grip", 1.4)) * (1.0 + 0.07 * clampi(int(upgrades.get("suspension", 0)), 0, 3)) * 0.9
	var aero := 0.0
	var brk := 9.0 * float(spec.get("brk", 1.0))
	var bl := clampi(int(upgrades.get("brakes", 0)), 0, 3)
	var bite := float(Vehicle.BRAKE_GRIP[bl])
	brk *= float(Vehicle.BRAKE_MULT[bl])
	var rs := {}
	var tyre := String(upgrades.get("tyres", "road"))
	var cond := {}
	if spec.has("eng") or upgrades.get("setup") is Dictionary:
		rs = RaceSetup.coeff(spec, RaceSetup.of(spec, upgrades))
		pw *= float(rs["pull"])
		top *= float(rs["top"])
		aero = float(rs["aero"]) * 0.8
		brk *= float(rs["bpow"])
		bite *= float(rs["brake_c"])
		tyre = String(rs["tyre"])
		cond = {"press": rs["press"], "width": rs["width"]}
	mu *= Tyres.grip(tyre, wet, snow, cond)
	return {"m": m, "pw": pw, "top": top, "mu": mu, "corner": float(rs.get("corner", 1.0)), "aero": aero / m, "brk": brk, "bite": bite,
		"driven": 1.0 if String(spec.get("drive", "rwd")) == "awd" else 0.54, "rs": rs}

## how much of the grip a good driver dares to use: less in a car that sticks to the road by its wings alone
static func share(k: Dictionary) -> float:
	return lerpf(0.8, 0.7, clampf(float(k["aero"]) / 0.005, 0.0, 1.0))

## the push of the engine at speed v, m/s²; free: the part of the grip that the corner leaves (0…1)
static func push(k: Dictionary, v: float, free := 1.0) -> float:
	var top: float = k["top"]
	var f: float = float(k["pw"]) * clampf(1.0 - pow(v / top, 3.0), 0.0, 1.0) * (1.0 + 0.6 * clampf(1.0 - v / 8.0, 0.0, 1.0)) / float(k["m"])
	f = minf(f, float(k["mu"]) * 1.05 * (9.81 + v * v * float(k["aero"])) * float(k["driven"]) * free)
	return f - v * v * float(k["pw"]) * 0.3 / (top * top) * 0.5 / float(k["m"]) - v * 0.02

## the speed the car can have at every point (m/s), corners and braking; share: how much of the grip is used
func speeds(k: Dictionary, share := 0.9) -> PackedFloat32Array:
	var n := c.size()
	var v := PackedFloat32Array()
	v.resize(n)
	var mu: float = float(k["mu"]) * float(k["corner"]) * share
	var aero: float = k["aero"]
	for i in n:
		var q := absf(bend[i])
		var den := q - mu * aero
		v[i] = minf(float(k["top"]), sqrt(mu * 9.81 / den)) if den > 0.00002 else float(k["top"])
	var dec := minf(float(k["brk"]), float(k["mu"]) * 1.05 * 9.81 * float(k["bite"])) * share * 0.92
	var full: float = float(k["mu"]) * float(k["corner"])
	for r in (2 if closed else 1):
		for j in n:
			var i := n - 1 - j
			if not closed and i == n - 1:
				continue
			var nx := v[_ix(i + 1)]
			if v[i] <= nx:
				continue
			# what the corner takes is missing for the brakes
			var use := nx * nx * absf(bend[i]) / (full * (9.81 + aero * nx * nx))
			v[i] = minf(v[i], sqrt(nx * nx + 2.0 * dec * sqrt(maxf(1.0 - use * use, 0.12)) * ds))
	return v

## seconds for one flying lap (or the whole way from a standstill on an open track)
func lap_time(k: Dictionary, share := 0.9) -> float:
	var lim := speeds(k, share)
	var n := c.size()
	var v := 0.5
	var t := 0.0
	var full: float = float(k["mu"]) * float(k["corner"])
	var aero: float = k["aero"]
	for r in (2 if closed else 1):
		t = 0.0
		for i in n:
			if v < lim[i]:
				var use := v * v * absf(bend[i]) / (full * (9.81 + aero * v * v))
				v = minf(sqrt(maxf(v * v + 2.0 * push(k, v, sqrt(maxf(1.0 - use * use, 0.05))) * ds, 0.25)), lim[i])
			else:
				v = lim[i]
			t += ds / maxf(v, 0.7)
	return t
