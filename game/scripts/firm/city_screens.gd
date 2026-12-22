class_name CityScreens
extends Node3D
## The big screens on the house fronts of the city. They belong to the player's television: when a channel has built the
## part "screens", twelve of them come alight on the fronts of the centre, with its name and what is on the air now.

const COUNT := 12
const SIZE := Vector2(13.0, 7.0)
const APART := 230.0

var world: GameWorld
var labels: Array = []             # [Label3D of the name, Label3D of the programme]
var places: Array = []             # {pos, yaw}
var _t := 0.0

func _init(w: GameWorld) -> void:
	world = w

## the channel whose picture is shown, "" when there is none
static func channel() -> String:
	for id: String in Firm.owned():
		var b := Firm.rec(id)
		if String(b["kind"]) == "tv" and Firm.part(b, "screens") > 0:
			return id
	return ""

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or not world.ready_done:
		return
	_t = 2.0
	refresh()

func refresh() -> void:
	var id := channel()
	if id == "":
		for c in get_children():
			c.queue_free()
		labels.clear()
		places.clear()
		return
	if places.is_empty():
		_build()
	var name_ := String(Firm.rec(id)["name"])
	var line := TvShow.board_line(id)
	for l: Array in labels:
		if (l[0] as Label3D).text != name_:
			BuildKit.write(l[0], name_, 0.95, SIZE.x * 0.6)
		if (l[1] as Label3D).text != line:
			BuildKit.write(l[1], line, 0.62, SIZE.x - 1.0)

## wide fronts of tall houses that look on a street, well apart from each other
func pick() -> Array:
	var g := world.gen
	var out := []
	var home := Vector2(180, 60)
	var list: Array = g.buildings.filter(func(b: Dictionary) -> bool: return not b.get("gone", false) and float(b["h"]) > 26.0 and int(b["district"]) in [WorldGen.D.DOWNTOWN, WorldGen.D.BUSINESS, WorldGen.D.MIDTOWN])
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["rect"] as Rect2).get_center().distance_squared_to(home) < (b["rect"] as Rect2).get_center().distance_squared_to(home))
	for b: Dictionary in list:
		var r: Rect2 = b["rect"]
		var cell: Rect2 = g.cells[b["cell"]]["build"]
		# the side that stands at the edge of the block, by the street
		var best := {}
		for s: Array in [[Vector2(0, 1), cell.end.y - r.end.y, r.size.x], [Vector2(0, -1), r.position.y - cell.position.y, r.size.x], [Vector2(1, 0), cell.end.x - r.end.x, r.size.y], [Vector2(-1, 0), r.position.x - cell.position.x, r.size.y]]:
			if float(s[1]) < 6.0 and float(s[2]) > SIZE.x + 2.0 and (best.is_empty() or float(s[2]) > float(best["w"])):
				best = {"n": s[0], "w": s[2]}
		if best.is_empty():
			continue
		var n: Vector2 = best["n"]
		var c := r.get_center() + Vector2(n.x * r.size.x, n.y * r.size.y) * 0.5 + n * 0.45
		var pos := Vector3(c.x, float(b["y0"]) + 13.5, c.y)
		if out.any(func(q: Dictionary) -> bool: return (q["pos"] as Vector3).distance_to(pos) < APART):
			continue
		out.append({"pos": pos, "yaw": atan2(n.x, n.y)})
		if out.size() >= COUNT:
			break
	return out

func _build() -> void:
	places = pick()
	var kit := BuildKit.new(Transform3D(), null)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cinema.gdshader")
	var qm := QuadMesh.new()
	qm.size = Vector2(SIZE.x, SIZE.y - 1.8)
	for p: Dictionary in places:
		var f := Transform3D(Basis(Vector3.UP, float(p["yaw"])), p["pos"])
		kit.box_t(f * Transform3D(Basis(), Vector3(0, 0, -0.2)), Vector3(SIZE.x + 0.5, SIZE.y + 0.5, 0.35), Color(0.05, 0.05, 0.07), false)
		var scr := MeshInstance3D.new()
		scr.mesh = qm
		scr.material_override = mat
		scr.transform = f * Transform3D(Basis(), Vector3(0, 0.9, 0.02))
		scr.visibility_range_end = 420.0
		scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(scr)
		labels.append([kit.text("", f * Vector3(0, SIZE.y * 0.5 - 0.7, 0.06), 0.95, Color(1.0, 0.93, 0.75), float(p["yaw"]), 260.0, true, SIZE.x * 0.6),
			kit.text("", f * Vector3(0, -SIZE.y * 0.5 + 0.85, 0.06), 0.62, Color.WHITE, float(p["yaw"]), 260.0, true, SIZE.x - 1.0)])
	add_child(kit.finish(600.0))
