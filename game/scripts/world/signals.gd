class_name Signals
extends RefCounted
## Shared traffic-signal timing so the visuals, cars and pedestrians agree.
## Cycle: NS green 14s, NS yellow 3s, all-red 1.5s, EW green 14s, EW yellow 3s, all-red 1.5s.
const CYCLE := 37.0
static var clock := 0.0
static var race := false        # the streets are closed for a race: nobody walks across

static func phase(node_id: int) -> float:
	return fposmod(clock + float(node_id % 7) * 5.3, CYCLE)

## axis 0 = north/south approach, 1 = east/west approach. Returns 1 green, 0.5 yellow, 0 red.
static func state(node_id: int, axis: int) -> float:
	var p := phase(node_id)
	if axis == 1:
		p = fposmod(p - 18.5, CYCLE)
	if p < 14.0:
		return 1.0
	if p < 17.0:
		return 0.5
	return 0.0

static func axis_of(dir: Vector3) -> int:
	return 1 if absf(dir.x) > absf(dir.z) else 0

## pedestrians may cross a street running along `street_axis` when that street's traffic is red
## and stays red long enough to get over (`secs`): nobody steps out just before the cars start
static func ped_can_cross(node_id: int, street_axis: int, secs := 0.0) -> bool:
	if race:
		return false
	if state(node_id, street_axis) != 0.0:
		return false
	var p := phase(node_id)
	if street_axis == 1:
		p = fposmod(p - 18.5, CYCLE)
	return CYCLE - p >= minf(secs, 15.0)
