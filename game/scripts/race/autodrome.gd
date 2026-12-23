class_name Autodrome
extends RefCounted
## «Автодром Сан-Мирадо» at the end of the desert road: where everything is. A 3.7 km Grand Prix circuit with a short
## variant, pits and paddock; the 3.1 km speed line that runs out over the sea (drag races, 0-300, top speed); and
## the test ground: a skid pad, a slalom lane, a lane that is always wet and a hall with a lane of real snow.
## Only data and questions about places; AutodromeBuild makes it visible, RaceWorld runs it.

const Y := 4.0
const START_X := -3720.0

const GP := [[START_X, 1500, 0], [-4160, 1500, 50], [-4160, 1690, 45], [-4000, 1690, 35], [-4000, 1860, 60], [-4185, 1990, 70],
	[-4185, 2480, 110], [-3900, 2512, 300], [-3660, 2480, 55], [-3620, 2230, 140], [-3700, 2050, 120], [-3610, 1880, 90], [-3610, 1740, 50],
	[-3390, 1740, 45], [-3390, 1500, 45]]
const SHORT := [[START_X, 1500, 0], [-4160, 1500, 50], [-4160, 1690, 45], [-3890, 1690, 60], [-3790, 1745, 70], [-3390, 1740, 45], [-3390, 1500, 45]]
const HALF := 7.0               # half the width of the circuit

# the speed line: from the start line due west
const STRIP_Z := 1290.0
const STRIP_X0 := -3800.0       # its start line
const STRIP_LEN := 3110.0       # to the end of the braking zone
const STRIP_HALF := 11.0
const SHORE_X := -4290.0        # from here on it is a bridge

const PADDOCK := Rect2(-4120, 1330, 620, 108)
const PITS := Rect2(-3800, 1446, 160, 18)      # twenty boxes of eight metres
const PIT_LANE_Z := 1472.0
const BOXES := 20

# the test ground
const TEST := Rect2(-3692, 1118, 346, 284)
const PAD := Vector3(-3618, Y, 1338)            # the skid pad
const PAD_R := 38.0
const SLALOM_Z := 1258.0
const WET := Rect2(-3676, 1198, 322, 15)
const SNOW := Rect2(-3666, 1144, 312, 15)
const DIRT := Rect2(-4240, 1128, 520, 16)       # gravel and bumps, driven to the west
const HILL_Z := 1204.0                          # a hill to climb: foot, slope, top, the way down
const HILL_X := -3752.0
const HILL_L := 120.0
const HILL_H := 24.0
const HILL_TOP := 60.0
const CONES := 11
const CONE_GAP := 18.0

const BOUNDS := Rect2(-4320, 1100, 1010, 1470)
const AREA := Rect2(-6960, 1100, 3650, 1470)    # with the bridge

static var _lines := {}

## "gp" | "short" | "strip" as a RaceLine
static func track(id: String) -> RaceLine:
	if _lines.has(id):
		return _lines[id]
	var l := RaceLine.new()
	l.id = id
	match id:
		"short": l.build(RaceLine.fillet(SHORT, Y), HALF)
		"strip": l.build(PackedVector3Array([Vector3(STRIP_X0, Y, STRIP_Z), Vector3(STRIP_X0 - STRIP_LEN, Y, STRIP_Z)]), STRIP_HALF, false)
		_: l.build(RaceLine.fillet(GP, Y), HALF)
	_lines[id] = l
	return l

static func has_track(id: String) -> bool:
	return id in ["gp", "short", "strip"]

## what lies on the ground there: {wet, snow} on the lanes of the test ground, {} elsewhere
static func surface(x: float, z: float) -> Dictionary:
	if WET.has_point(Vector2(x, z)):
		return {"wet": 1.0, "snow": 0.0}
	if SNOW.has_point(Vector2(x, z)):
		return {"wet": 0.0, "snow": 1.0}
	return {}

static func near(p: Vector3, more := 0.0) -> bool:
	return AREA.grow(more).has_point(Vector2(p.x, p.z))

static func box_x(k: int) -> float:
	return PITS.position.x + 4.0 + k * 8.0

## levels the desert under all of it (WorldGen, after the heights are loaded); returns the mask of what stays clear
static func level(g: WorldGen) -> PackedByteArray:
	var n := WorldGen.HM_N
	var st := WorldGen.HM_STEP
	var mask := PackedByteArray()
	mask.resize(n * n)
	var b := BOUNDS.grow(80.0)
	var i0 := int((b.position.x + WorldGen.HALF) / st)
	var i1 := int((b.end.x + WorldGen.HALF) / st)
	var j0 := int((b.position.y + WorldGen.HALF) / st)
	var j1 := int((b.end.y + WorldGen.HALF) / st)
	var w := i1 - i0 + 1
	var dist := PackedFloat32Array()
	dist.resize(w * (j1 - j0 + 1))
	dist.fill(999.0)
	# distance to the asphalt of both circuits
	for id: String in ["gp", "short"]:
		var pts := RaceLine.fillet(GP if id == "gp" else SHORT, Y)
		pts.append(pts[0])
		for k in pts.size() - 1:
			var steps := maxi(1, int(pts[k].distance_to(pts[k + 1]) / 6.0))
			for s in steps:
				var p := pts[k].lerp(pts[k + 1], float(s) / steps)
				var ci := int((p.x + WorldGen.HALF) / st)
				var cj := int((p.z + WorldGen.HALF) / st)
				for j in range(maxi(cj - 9, j0), mini(cj + 10, j1) + 1):
					for i in range(maxi(ci - 9, i0), mini(ci + 10, i1) + 1):
						var q := (j - j0) * w + i - i0
						var d := Vector2(-WorldGen.HALF + i * st - p.x, -WorldGen.HALF + j * st - p.z).length() - HALF
						if d < dist[q]:
							dist[q] = d
	var rects := [PADDOCK.grow(6.0), TEST.grow(4.0), Rect2(-4286, 1104, 592, 170), Rect2(-3990, 1438, 600, 62), Rect2(SHORE_X, STRIP_Z - 20.0, -3700.0 - SHORE_X, 44.0), Rect2(-3920, 1516, 400, 42)]
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var q := (j - j0) * w + i - i0
			var x := -WorldGen.HALF + i * st
			var z := -WorldGen.HALF + j * st
			var d := dist[q] - 27.0             # run-off areas and barriers
			for r: Rect2 in rects:
				var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
				var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
				d = minf(d, sqrt(dx * dx + dz * dz))
			var k := j * n + i
			if d <= 9.0:
				g.height[k] = Y
				mask[k] = 1
			elif d < 40.0:
				g.height[k] = lerpf(Y, g.height[k], smoothstep(9.0, 40.0, d))
			# inside the circuit the dunes are low: one can see across
			if x > -4185.0 and x < -3390.0 and z > 1500.0 and z < 2500.0 and g.height[k] > Y and Vector2(x + 3950.0, z - 2250.0).length() > 185.0 and Vector2(x + 3420.0, z - 2050.0).length() > 130.0:
				g.height[k] = Y + (g.height[k] - Y) * 0.4
	return mask
