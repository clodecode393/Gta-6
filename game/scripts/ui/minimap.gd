class_name Minimap
extends Control
## Rotating minimap with blips, GPS route, police search area. Also used (full_map=true) for the world map.

const ICONS := {
	"food": ["Е", Color(1.0, 0.6, 0.2)], "store": ["24", Color(0.4, 0.9, 0.4)], "bar": ["Б", Color(0.7, 0.4, 1.0)], "club": ["К", Color(0.9, 0.3, 0.9)],
	"clothes": ["О", Color(0.4, 0.7, 1.0)], "guns": ["П", Color(1.0, 0.3, 0.3)], "dealer": ["А", Color(0.3, 0.9, 1.0)], "autoshop": ["Р", Color(1.0, 0.85, 0.2)],
	"gas": ["З", Color(0.85, 0.85, 0.85)], "hospital": ["+", Color(1.0, 0.35, 0.35)], "police": ["П", Color(0.3, 0.5, 1.0)], "hotel": ["Г", Color(0.8, 0.6, 0.4)],
	"bank": ["$", Color(0.3, 1.0, 0.5)], "mall": ["ТЦ", Color(1.0, 0.5, 0.8)], "property": ["Д", Color(0.9, 0.9, 0.9)], "airport": ["✈", Color(0.8, 0.9, 1.0)],
	"marina": ["Я", Color(0.4, 0.8, 1.0)], "hangar": ["В", Color(0.7, 0.8, 1.0)], "carwash": ["М", Color(0.5, 0.8, 1.0)], "taxi_co": ["Т", Color(1.0, 0.85, 0.1)],
	"tower": ["К", Color(1.0, 0.8, 0.4)],
}
var full_map := false
var world: GameWorld
var tex: Texture2D
var zoom := 1.6          # screen px per map px
var pan := Vector2.ZERO  # full map centre (map px)
var _blink := 0.0
var route := PackedVector3Array()
var _route_t := 0.0
var font: Font
var hover_text := ""
var _redraw_t := 0.0

func _ready() -> void:
	clip_contents = true
	font = UIStyle.body_font if UIStyle.body_font else get_theme_default_font()
	mouse_filter = Control.MOUSE_FILTER_STOP if full_map else Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	_blink += delta
	if world == null or world.player == null:
		return
	_route_t -= delta
	if _route_t <= 0.0:
		_route_t = 1.5
		var tgt := world.hud.gps_target()
		route = world.gen.route(world.player.global_position, tgt) if tgt != Vector3.INF else PackedVector3Array()
		if tgt != Vector3.INF and not route.is_empty():
			route.append(tgt)
	_redraw_t -= delta
	if _redraw_t <= 0.0 or full_map:
		_redraw_t = 1.0 / 30.0
		queue_redraw()

func _to_screen(p: Vector3, center_map: Vector2, rot: float) -> Vector2:
	var m := MapRenderer.world_to_map(p)
	return ((m - center_map) * zoom).rotated(rot) + size * 0.5

func _draw() -> void:
	if world == null or tex == null or world.player == null:
		return
	var pl := world.player
	var ppos := pl.vehicle.global_position if pl.vehicle else pl.global_position
	var rot := 0.0
	var center := MapRenderer.world_to_map(ppos)
	if full_map:
		center = pan
	else:
		rot = -pl.yaw if pl.cam_pivot == null else -pl.cam_pivot.global_rotation.y
		var spd := absf(pl.vehicle.speed) if pl.vehicle else 0.0
		var target_zoom := lerpf(1.7, 0.75, clampf(spd / 40.0, 0.0, 1.0))
		if pl.vehicle and pl.vehicle.kind in ["heli", "plane"]:
			target_zoom = 0.5
		zoom = lerpf(zoom, target_zoom, 0.05)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.2, 0.35))
	draw_set_transform(size * 0.5, rot, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-center * zoom, Vector2(MapRenderer.SIZE, MapRenderer.SIZE) * zoom), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# police search area
	var police := world.police
	if Game.wanted > 0:
		var sc := _to_screen(police.last_seen, center, rot)
		var r := police.search_radius() / MapRenderer.M_PER_PX * zoom
		var a := 0.18 if police.flashing() else 0.08
		draw_circle(sc, r, Color(1, 0.2, 0.2, a) if fmod(_blink, 0.8) < 0.4 else Color(0.2, 0.4, 1, a))
	# route
	if route.size() > 1:
		var pts := PackedVector2Array()
		for p in route:
			pts.append(_to_screen(p, center, rot))
		draw_polyline(pts, Color(0.75, 0.35, 1.0, 0.9), 4.0 if not full_map else 3.0, true)
	# POIs
	var vis_r := 2000.0 if full_map else 450.0
	hover_text = ""
	var mouse := get_local_mouse_position()
	for poi in world.gen.pois:
		var t := String(poi["type"])
		if not ICONS.has(t):
			continue
		var pp: Vector3 = poi["pos"]
		if not full_map and pp.distance_to(ppos) > vis_r:
			continue
		var s := _to_screen(pp, center, rot)
		if not Rect2(Vector2.ZERO, size).grow(10).has_point(s):
			continue
		var ic: Array = ICONS[t]
		var col: Color = ic[1]
		if t == "property" and Game.has_property(String(poi["id"])):
			col = Color(0.3, 1.0, 0.4)
		_icon(s, String(ic[0]), col, 9.0 if full_map else 8.0)
		if full_map and s.distance_to(mouse) < 10.0:
			hover_text = String(poi["name"])
	# activity & mission markers
	for m in world.hud.markers():
		var s2 := _to_screen(m[0], center, rot)
		if not full_map:
			var off := s2 - size * 0.5
			var lim := size * 0.5 - Vector2(10, 10)
			if absf(off.x) > lim.x or absf(off.y) > lim.y:
				var k := minf(lim.x / maxf(absf(off.x), 0.001), lim.y / maxf(absf(off.y), 0.001))
				s2 = size * 0.5 + off * k
		_icon(s2, String(m[2]), m[1], 10.0)
		if full_map and s2.distance_to(mouse) < 11.0 and m.size() > 3:
			hover_text = String(m[3])
	# police units
	if Game.wanted > 0:
		var cblue := fmod(_blink, 0.5) < 0.25
		for v in police.cars:
			if is_instance_valid(v):
				draw_circle(_to_screen(v.global_position, center, rot), 4.0, Color(0.2, 0.4, 1.0) if cblue else Color(1, 0.2, 0.2))
		for c in police.cops:
			if is_instance_valid(c) and c.is_alive():
				draw_circle(_to_screen(c.global_position, center, rot), 3.0, Color(0.2, 0.4, 1.0) if not cblue else Color(1, 0.2, 0.2))
		if police.heli:
			_icon(_to_screen(police.heli.global_position, center, rot), "В", Color(0.4, 0.6, 1.0), 8.0)
	# owned vehicles
	for id in world.spawner.owned_spawned.keys():
		var ov: Vehicle = world.spawner.owned_spawned[id]
		if is_instance_valid(ov) and ov.driver == null:
			_icon(_to_screen(ov.global_position, center, rot), "М", Color(0.3, 0.8, 1.0), 7.0)
	# waypoint
	var wp: Vector3 = world.hud.waypoint
	if wp != Vector3.INF:
		var ws := _to_screen(wp, center, rot)
		draw_circle(ws, 7.0, Color(0.75, 0.35, 1.0))
		draw_circle(ws, 3.0, Color.WHITE)
	# player arrow
	var ps := _to_screen(ppos, center, rot)
	var heading := (pl.vehicle.global_rotation.y if pl.vehicle else pl.rotation.y)
	var ang := -heading + rot
	var f := Vector2(0, -1).rotated(ang)
	var r2 := f.rotated(PI * 0.5)
	var tri := PackedVector2Array([ps + f * 10, ps - f * 6 + r2 * 6, ps - f * 3, ps - f * 6 - r2 * 6])
	draw_colored_polygon(tri, Color.WHITE)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color(0, 0, 0, 0.8), 1.5)
	if not full_map:
		# north indicator
		var n := (Vector2(0, -1).rotated(rot)) * (minf(size.x, size.y) * 0.5 - 12) + size * 0.5
		_icon(n, "С", Color(0.9, 0.9, 0.9), 8.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.8), false, 3.0)
	elif hover_text != "":
		draw_string(font, mouse + Vector2(14, -6), hover_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

func _icon(p: Vector2, txt: String, col: Color, r: float) -> void:
	draw_circle(p, r, Color(0.05, 0.05, 0.08, 0.9))
	draw_arc(p, r, 0, TAU, 16, col, 2.0, true)
	var fs := int(r * 1.3)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, p + Vector2(-w * 0.5, fs * 0.38), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _gui_input(event: InputEvent) -> void:
	if not full_map:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom * 1.15, 0.3, 6.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom / 1.15, 0.3, 6.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
			var m := (mb.position - size * 0.5) / zoom + pan
			var wpos := MapRenderer.map_to_world(m)
			wpos.y = world.gen.height_at(wpos.x, wpos.z)
			world.hud.set_waypoint(wpos)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			world.hud.set_waypoint(Vector3.INF)
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		pan -= (event as InputEventMouseMotion).relative / zoom
