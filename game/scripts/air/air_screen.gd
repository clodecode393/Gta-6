class_name AirScreen
extends Control
## The screen in the seat: the map of the flight, height, speed, time to go.

var flight: AirFlight
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -500
	offset_right = -20
	offset_top = 214
	offset_bottom = 486

func _process(delta: float) -> void:
	_t -= delta
	if visible and _t <= 0.0:
		_t = 0.1
		queue_redraw()

func _draw() -> void:
	if flight == null or not is_instance_valid(flight) or not is_instance_valid(flight.node):
		return
	var f := flight
	var font := get_theme_default_font()
	draw_style_box(_box(), Rect2(Vector2.ZERO, size))
	var a: Vector3 = f.aw.port(f.t["from"]).fr.origin
	var b: Vector3 = f.aw.port(f.t["to"]).fr.origin
	var here := f.node.global_position
	var box := Rect2(10, 34, size.x - 20, size.y - 84)
	draw_rect(box, Color(0.05, 0.16, 0.32))
	var mid := (a + b) * 0.5
	var k := minf(box.size.x / (absf(a.x - b.x) + 5200.0), box.size.y / (absf(a.z - b.z) + 4200.0))
	var pt := func(p: Vector3) -> Vector2: return box.get_center() + Vector2(p.x - mid.x, p.z - mid.z) * k
	# the lands, cut at the edge of the screen
	var hw := WorldGen.HALF
	_land(f.world.hud.map_tex, Rect2(pt.call(Vector3(-hw, 0, -hw)), Vector2(hw, hw) * 2.0 * k), box)
	for q: Dictionary in f.world.hud.map_renderer.isles:
		var r: Rect2 = q["rect"]
		_land(q["tex"], Rect2(pt.call(Vector3(r.position.x, 0, r.position.y)), r.size * k), box)
	# the way: flown and still to go
	var done := PackedVector2Array()
	var rest := PackedVector2Array()
	var n := f.way.p.size()
	for i in range(0, n, maxi(n / 160, 1)):
		var q2: Vector2 = pt.call(f.way.p[i])
		if f.way.t[i] <= f.x:
			done.append(q2)
		else:
			rest.append(q2)
	var me: Vector2 = pt.call(here)
	done.append(me)
	if rest.size() > 1:
		draw_polyline(rest, Color(1, 1, 1, 0.45), 2.0, true)
	if done.size() > 1:
		draw_polyline(done, Color(1.0, 0.7, 0.25), 3.0, true)
	var yaw := f.node.global_rotation.y
	draw_set_transform(me, -yaw, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -11), Vector2(2, -3), Vector2(11, 3), Vector2(11, 5), Vector2(2, 2), Vector2(1.5, 8), Vector2(5, 11), Vector2(-5, 11), Vector2(-1.5, 8), Vector2(-2, 2), Vector2(-11, 5), Vector2(-11, 3), Vector2(-2, -3)]), Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_string(font, Vector2(14, 24), "%s   %s — %s" % [f.t["no"], tr(Air.PORT_NAME[f.t["from"]]), tr(Air.PORT_NAME[f.t["to"]])], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.95, 0.97, 1.0))
	draw_string(font, Vector2(size.x - 214, 24), String(Air.TYPES[f.type]["name"]), HORIZONTAL_ALIGNMENT_RIGHT, 200, 15, Color(0.7, 0.8, 0.95))
	var left := maxi(int(f.way.total - maxf(f.x, 0.0)), 0)
	var cols := [["Высота", "%d м" % maxi(int(here.y - WorldGen.CITY_Y), 0)], ["Скорость", "%d км/ч" % int(f._v * 3.6)], ["До прилёта", "%d:%02d" % [left / 60, left % 60]], [tr(AirPath.PHASE_NAME[f.ph]), Air.clock(Air.now())]]
	for i2 in cols.size():
		var x0 := 16.0 + i2 * (size.x - 24.0) / 4.0
		draw_string(font, Vector2(x0, size.y - 32), tr(cols[i2][0]), HORIZONTAL_ALIGNMENT_LEFT, 122, 13, Color(0.65, 0.75, 0.9))
		draw_string(font, Vector2(x0, size.y - 11), cols[i2][1], HORIZONTAL_ALIGNMENT_LEFT, 122, 19, Color(1, 1, 1))

func _land(tex: Texture2D, r: Rect2, box: Rect2) -> void:
	var c := r.intersection(box)
	if c.size.x <= 1.0 or c.size.y <= 1.0:
		return
	var ts := tex.get_size()
	draw_texture_rect_region(tex, c, Rect2((c.position - r.position) / r.size * ts, c.size / r.size * ts))

func _box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.03, 0.05, 0.09, 0.96)
	s.border_color = Color(0.25, 0.3, 0.38)
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	return s
