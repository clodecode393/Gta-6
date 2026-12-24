class_name Minimap
extends Control
## Rotating minimap with blips, GPS route, police search area. Also used (full_map=true) for the world map.

## map icon per POI type: [symbol, colour, legend name]
const ICONS := {
	"hospital": ["medical", Color(1.0, 0.3, 0.3), "Больница"], "autoshop": ["wrench", Color(1.0, 0.8, 0.2), "Автомастерская"],
	"police": ["police", Color(0.35, 0.55, 1.0), "Полиция"], "gas": ["fuel", Color(0.95, 0.55, 0.2), "Заправка"],
	"store": ["shop", Color(0.4, 0.9, 0.45), "Магазин"], "food": ["food", Color(1.0, 0.65, 0.25), "Кафе / ресторан"],
	"mall": ["shop", Color(1.0, 0.5, 0.8), "Торговый центр"], "clothes": ["shirt", Color(0.45, 0.75, 1.0), "Одежда"],
	"guns": ["gun", Color(1.0, 0.35, 0.35), "Оружие"], "dealer": ["car", Color(0.35, 0.9, 1.0), "Автосалон"],
	"bar": ["glass", Color(0.75, 0.45, 1.0), "Бар"], "club": ["glass", Color(0.95, 0.35, 0.95), "Клуб"],
	"hotel": ["bed", Color(0.85, 0.65, 0.45), "Отель"], "bank": ["$", Color(0.35, 1.0, 0.55), "Банк"],
	"property": ["house", Color(0.92, 0.92, 0.92), "Недвижимость"], "airport": ["plane", Color(0.8, 0.9, 1.0), "Аэропорт"],
	"marina": ["boat", Color(0.45, 0.8, 1.0), "Яхт-клуб"], "hangar": ["heli", Color(0.7, 0.8, 1.0), "Ангар"],
	"carwash": ["drop", Color(0.5, 0.8, 1.0), "Автомойка"], "taxi_co": ["taxi", Color(1.0, 0.85, 0.1), "Таксопарк"],
	"tower": ["tower", Color(1.0, 0.8, 0.45), "Башня Кейна"], "jobcenter": ["briefcase", Color(0.6, 0.85, 1.0), "Биржа труда"],
	"parking": ["P", Color(0.55, 0.7, 0.95), "Парковка"], "station": ["train", Color(0.98, 0.82, 0.35), "Скоростной поезд"],
	"metro": ["М", Color(1.0, 0.3, 0.3), "Метро"], "atm": ["$", Color(0.55, 0.85, 0.75), "Банкомат"],
	"office": ["briefcase", Color(0.85, 0.75, 1.0), "Офис"], "garage": ["car", Color(0.8, 0.8, 0.8), "Гараж"],
	"biz": ["tower", Color(0.8, 0.6, 1.0), "Бизнес"], "fun": ["glass", Color(1.0, 0.5, 0.7), "Развлечения"],
	"plot": ["tower", Color(0.95, 0.85, 0.3), "Участки и здания"], "race": ["flag", Color(1.0, 0.5, 0.35), "Автодром"],
}
const LEGEND := ["hospital", "autoshop", "police", "gas", "store", "food", "jobcenter", "parking", "clothes", "guns", "dealer", "bank", "hotel", "property", "station", "metro", "atm", "office", "garage", "biz", "fun", "plot", "race"]
## what stands on the player's plots
const PLOT_ICONS := {"dealer": "car", "factory": "wrench", "parking": "P", "hotel": "bed", "tower": "tower", "mall": "shop", "museum": "car", "park": "wheel", "cafe": "food", "spa": "drop",
	"villas": "house", "beach": "glass", "power": "bolt", "pad": "heli", "strip": "plane", "marina": "boat", "port": "boat", "yacht": "boat",
	"auction": "car", "lab": "bolt", "workshop": "wrench", "aqua": "drop", "garden": "house", "uni": "tower", "film": "wheel", "tv": "tower", "fashion": "shop", "tech": "tower", "hub": "truck", "station": "medical"}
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
var _route_target := Vector3.INF
var _hits: Array = []       # full map: [screen pos, world pos, name] of drawn icons
var _press_pos := Vector2.ZERO
var _dragged := false

## Drops the drawn route immediately (arrival / cancel) and recomputes it on the next frame.
func refresh_route() -> void:
	_route_t = 0.0
	_route_target = Vector3.INF
	if world and world.hud and world.hud.gps_target() == Vector3.INF:
		route = PackedVector3Array()
	queue_redraw()

func _ready() -> void:
	clip_contents = true
	font = UIStyle.body_font if UIStyle.body_font else get_theme_default_font()
	mouse_filter = Control.MOUSE_FILTER_STOP if full_map else Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	_blink += delta
	if world == null or world.player == null:
		return
	_route_t -= delta
	var tgt := world.hud.gps_target()
	# recompute at once when the target appears, disappears or moves noticeably
	if (tgt == Vector3.INF) != (_route_target == Vector3.INF) or (tgt != Vector3.INF and tgt.distance_to(_route_target) > 25.0):
		_route_t = 0.0
	if _route_t <= 0.0:
		_route_t = 1.5
		_route_target = tgt
		route = world.gen.route(world.map_pos(), tgt) if tgt != Vector3.INF else PackedVector3Array()
		if tgt != Vector3.INF and not route.is_empty():
			route.append(tgt)
		_redraw_t = 0.0
	_redraw_t -= delta
	if _redraw_t <= 0.0 or full_map:
		_redraw_t = 1.0 / 20.0
		queue_redraw()

func _to_screen(p: Vector3, center_map: Vector2, rot: float) -> Vector2:
	var m := MapRenderer.world_to_map(p)
	return ((m - center_map) * zoom).rotated(rot) + size * 0.5

var _sky: Array = []
var _sky_t := -99999

## [place, icon, colour, name] of everything that flies; made anew every few seconds
func _sky_marks() -> Array:
	if Time.get_ticks_msec() - _sky_t < 4000 or world.air == null or world.air.heli == null:
		return _sky
	_sky_t = Time.get_ticks_msec()
	_sky = []
	for id: String in Rotor.pads():
		var p := Rotor.pad(id)
		if String(p["kind"]) == "own":
			continue
		var mine: bool = Rotor.ROOFS.has(id) and Rotor.open_pad(id)
		if Rotor.ROOFS.has(id) and not mine:
			continue
		_sky.append([world.air.heli.street(id) if String(p["kind"]) != "port" else p["pos"], "heli", Color(0.3, 1.0, 0.4) if mine else Color(0.65, 0.88, 1.0), tr("Вертолётная площадка") + ": " + tr(String(p["name"]))])
	for a: String in Air.PORTS:
		_sky.append([PhoneSky.vip_pos(a), "plane", Color(1.0, 0.85, 0.4), "VIP-терминал"])
	var fr: Transform3D = Air.airport("")["frame"]
	_sky.append([fr * Vector3(-320, 0, -36), "P", Color(0.55, 0.7, 0.95), "Крытая парковка аэропорта"])
	if Wings.hangar() > 0:
		_sky.append([fr * Vector3(-332, 0, 160), "plane", Color(0.3, 1.0, 0.4), "Частный ангар"])
	for q: String in Sea.PORTS:
		_sky.append([Late.of("PhoneSea").gate(q), "boat", Color(0.55, 0.9, 1.0), tr("Морской порт") + ": " + tr(Sea.port_name(q))])
	if world.streets != null:
		var had := {}
		for s: Array in world.streets.signs:
			if not had.has(s[0]):
				had[s[0]] = true
				_sky.append([s[1], "bus", Color(0.35, 0.95, 0.65), tr("Остановка") + ": " + tr(Transit.stop_name(int(s[0])))])
	for y: Dictionary in Fleet.yachts():
		var w := Sea.where("m%d" % int(y["id"]), Sea.now())
		if not w.is_empty():
			_sky.append([(w["xf"] as Transform3D).origin, "boat", Color(0.3, 1.0, 0.4), "«%s»" % y["nm"]])
	return _sky

func _draw() -> void:
	if world == null or tex == null or world.player == null:
		return
	var pl := world.player
	var ppos := pl.vehicle.global_position if pl.vehicle else world.map_pos()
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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.16, 0.34))
	draw_set_transform(size * 0.5, rot, Vector2.ONE)
	var reach := size.length() * 0.5
	if _near_box(Rect2(-center * zoom, Vector2(MapRenderer.SIZE, MapRenderer.SIZE) * zoom), reach):
		draw_texture_rect(tex, Rect2(-center * zoom, Vector2(MapRenderer.SIZE, MapRenderer.SIZE) * zoom), false)
	for q: Dictionary in world.hud.map_renderer.isles:
		var qr: Rect2 = q["rect"]
		var box := Rect2((MapRenderer.world_to_map(Vector3(qr.position.x, 0, qr.position.y)) - center) * zoom, qr.size / MapRenderer.M_PER_PX * zoom)
		if _near_box(box, reach):
			draw_texture_rect(q["tex"], box, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if full_map and zoom < 0.55:
		for q2: Dictionary in world.hud.map_renderer.isles:
			var qr2: Rect2 = q2["rect"]
			var at := _to_screen(Vector3(qr2.get_center().x, 0, qr2.end.y), center, 0.0)
			var nm := tr(String(q2["name"]))
			var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string_outline(font, at + Vector2(-nw * 0.5, 4.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0.03, 0.08, 0.16, 0.8))
			draw_string(font, at + Vector2(-nw * 0.5, 4.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.92, 0.95, 1.0))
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
	_hits.clear()
	var mouse := get_local_mouse_position()
	var parking_r := 300.0 if not full_map else (1e9 if zoom > 1.6 else 0.0)
	for poi in world.gen.pois:
		var t := String(poi["type"])
		var sym := ""
		var col := Color.WHITE
		if t == "job":
			var jd: Dictionary = Jobs.DEFS.get(String(poi.get("job", "")), {})
			if jd.is_empty():
				continue
			sym = jd["icon"]
			col = jd["color"]
			if world.jobs and world.jobs.job == String(poi["job"]):
				col = Color(1, 1, 1)
		elif ICONS.has(t):
			var ic: Array = ICONS[t]
			sym = ic[0]
			col = ic[1]
		else:
			continue
		var pp: Vector3 = poi["pos"]
		var dpp := pp.distance_to(ppos)
		if not full_map and dpp > vis_r:
			continue
		if t in ["parking", "atm"] and dpp > parking_r:
			continue
		if full_map and zoom < 0.24 and not t in ["airport", "marina", "station"]:
			continue        # the whole archipelago at once: only where one can leave from
		var s := _to_screen(pp, center, rot)
		if not Rect2(Vector2.ZERO, size).grow(10).has_point(s):
			continue
		if poi.has("price") and Game.has_property(String(poi["id"])):
			col = Color(0.3, 1.0, 0.4)
		if t == "plot":
			var pk := String(Land.building(String(poi["plot"])).get("kind", ""))
			sym = PLOT_ICONS.get(pk, sym)
			if Land.owned(String(poi["plot"])):
				col = Color(0.3, 1.0, 0.4)
		_icon(s, sym, col, (10.0 if t in ["hospital", "autoshop", "police", "gas", "job", "jobcenter"] else 8.5) if full_map else 8.0)
		if full_map:
			_hits.append([s, _route_point(poi), String(poi["name"])])
			if s.distance_to(mouse) < 11.0:
				hover_text = String(poi["name"]) + "  — клик: проложить маршрут"
	# the player's enterprises on the private islands
	for id: String in Firm.owned():
		var lot := Land.place(id)
		if not lot.has("isle") or (full_map and zoom < 0.24):
			continue
		var at: Vector3 = lot["pos"]
		if not full_map and at.distance_to(ppos) > vis_r:
			continue
		var s1 := _to_screen(at, center, rot)
		if not Rect2(Vector2.ZERO, size).grow(10).has_point(s1):
			continue
		_icon(s1, String(PLOT_ICONS.get(Land.kind_of(id), "tower")), Color(0.3, 1.0, 0.4), 8.5 if full_map else 8.0)
		if full_map:
			var nm := String(Firm.rec(id)["name"])
			_hits.append([s1, at, nm])
			if s1.distance_to(mouse) < 11.0:
				hover_text = nm + "  — клик: проложить маршрут"
	# the sky: pads of helicopters, the private terminal, the hangar, the car park
	if not full_map or zoom >= 0.3:
		for a: Array in _sky_marks():
			var s3 := _to_screen(a[0], center, rot)
			if not full_map and (a[0] as Vector3).distance_to(ppos) > vis_r or not Rect2(Vector2.ZERO, size).grow(10).has_point(s3):
				continue
			_icon(s3, a[1], a[2], 8.5 if full_map else 8.0)
			if full_map:
				_hits.append([s3, a[0], a[3]])
				if s3.distance_to(mouse) < 11.0:
					hover_text = String(a[3]) + "  — клик: проложить маршрут"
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
		if full_map and m.size() > 3:
			_hits.append([s2, m[0], String(m[3])])
			if s2.distance_to(mouse) < 11.0:
				hover_text = String(m[3]) + "  — клик: проложить маршрут"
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
		var ov: Variant = world.spawner.owned_spawned[id]
		if is_instance_valid(ov) and (ov as Vehicle).driver == null:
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

## is any of this box within r of the middle of the picture
static func _near_box(b: Rect2, r: float) -> bool:
	return b.grow(r).has_point(Vector2.ZERO)

func _icon(p: Vector2, txt: String, col: Color, r: float) -> void:
	draw_circle(p, r, Color(0.05, 0.05, 0.08, 0.9))
	draw_arc(p, r, 0, TAU, 16, col, 2.0, true)
	if draw_symbol(self, txt, p, r * 0.62, col, Color(0.05, 0.05, 0.08)):
		return
	var fs := int(r * 1.3)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, p + Vector2(-w * 0.5, fs * 0.38), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## where GPS should lead for a POI: its door / sidewalk point
func _route_point(poi: Dictionary) -> Vector3:
	var pp: Vector3 = poi["pos"]
	if poi.has("face") and String(poi["type"]) != "job":
		var f: Vector2 = poi["face"]
		pp += Vector3(f.x, 0, f.y) * 2.0
	return pp

static func _pts(p: Vector2, s: float, arr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for a in arr:
		out.append(p + (a as Vector2) * s)
	return out

## Vector map symbols (scale s ~ icon radius * 0.6). Returns false for unknown kinds (drawn as text).
static func draw_symbol(ci: CanvasItem, kind: String, p: Vector2, s: float, c: Color, bg: Color) -> bool:
	match kind:
		"flag":
			ci.draw_line(p + Vector2(-0.55, -0.8) * s, p + Vector2(-0.55, 0.85) * s, c, maxf(s * 0.16, 1.0))
			for k in 6:
				var q := p + Vector2(-0.5 + (k % 3) * 0.42, -0.8 + (k / 3) * 0.42) * s
				if k % 2 == 0:
					ci.draw_rect(Rect2(q, Vector2(0.42, 0.42) * s), c)
				else:
					ci.draw_rect(Rect2(q, Vector2(0.42, 0.42) * s), bg)
		"medical":
			ci.draw_rect(Rect2(p + Vector2(-0.28, -0.9) * s, Vector2(0.56, 1.8) * s), c)
			ci.draw_rect(Rect2(p + Vector2(-0.9, -0.28) * s, Vector2(1.8, 0.56) * s), c)
		"wrench":
			ci.draw_line(p + Vector2(-0.75, 0.75) * s, p + Vector2(0.25, -0.25) * s, c, maxf(0.42 * s, 1.5))
			ci.draw_circle(p + Vector2(0.4, -0.4) * s, 0.45 * s, c)
			ci.draw_circle(p + Vector2(0.62, -0.62) * s, 0.24 * s, bg)
		"police":
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.75, -0.8), Vector2(0.75, -0.8), Vector2(0.75, 0.1), Vector2(0.0, 0.95), Vector2(-0.75, 0.1)]), c)
			ci.draw_circle(p + Vector2(0, -0.05) * s, 0.28 * s, bg)
		"fuel":
			ci.draw_rect(Rect2(p + Vector2(-0.7, -0.8) * s, Vector2(0.95, 1.7) * s), c)
			ci.draw_rect(Rect2(p + Vector2(-0.5, -0.6) * s, Vector2(0.55, 0.45) * s), bg)
			ci.draw_polyline(_pts(p, s, [Vector2(0.25, -0.4), Vector2(0.7, -0.15), Vector2(0.7, 0.6)]), c, maxf(0.18 * s, 1.2))
		"shop":
			ci.draw_rect(Rect2(p + Vector2(-0.7, -0.25) * s, Vector2(1.4, 1.1) * s), c)
			ci.draw_arc(p + Vector2(0, -0.25) * s, 0.38 * s, PI, TAU, 8, c, maxf(0.18 * s, 1.2))
		"food":
			ci.draw_line(p + Vector2(-0.4, -0.85) * s, p + Vector2(-0.4, 0.85) * s, c, maxf(0.2 * s, 1.2))
			for fx: float in [-0.65, -0.15]:
				ci.draw_line(p + Vector2(fx, -0.85) * s, p + Vector2(fx, -0.3) * s, c, maxf(0.12 * s, 1.0))
			ci.draw_colored_polygon(_pts(p, s, [Vector2(0.3, -0.9), Vector2(0.65, -0.6), Vector2(0.6, 0.0), Vector2(0.45, 0.0), Vector2(0.45, 0.85), Vector2(0.3, 0.85)]), c)
		"glass":
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(0.0, 0.1)]), c)
			ci.draw_line(p + Vector2(0, 0.1) * s, p + Vector2(0, 0.75) * s, c, maxf(0.15 * s, 1.0))
			ci.draw_line(p + Vector2(-0.4, 0.8) * s, p + Vector2(0.4, 0.8) * s, c, maxf(0.15 * s, 1.0))
		"shirt":
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.35, -0.8), Vector2(0.35, -0.8), Vector2(0.9, -0.4), Vector2(0.65, -0.05), Vector2(0.45, -0.2),
				Vector2(0.45, 0.85), Vector2(-0.45, 0.85), Vector2(-0.45, -0.2), Vector2(-0.65, -0.05), Vector2(-0.9, -0.4)]), c)
		"gun":
			ci.draw_rect(Rect2(p + Vector2(-0.85, -0.45) * s, Vector2(1.6, 0.4) * s), c)
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.6, -0.05), Vector2(-0.1, -0.05), Vector2(-0.25, 0.8), Vector2(-0.7, 0.8)]), c)
		"car", "taxi":
			ci.draw_rect(Rect2(p + Vector2(-0.9, -0.1) * s, Vector2(1.8, 0.55) * s), c)
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.5, -0.1), Vector2(-0.3, -0.55), Vector2(0.35, -0.55), Vector2(0.55, -0.1)]), c)
			ci.draw_circle(p + Vector2(-0.5, 0.5) * s, 0.22 * s, c)
			ci.draw_circle(p + Vector2(0.5, 0.5) * s, 0.22 * s, c)
			if kind == "taxi":
				ci.draw_rect(Rect2(p + Vector2(-0.15, -0.85) * s, Vector2(0.3, 0.25) * s), c)
		"truck":
			ci.draw_rect(Rect2(p + Vector2(-0.95, -0.6) * s, Vector2(1.15, 1.0) * s), c)
			ci.draw_colored_polygon(_pts(p, s, [Vector2(0.3, -0.3), Vector2(0.7, -0.3), Vector2(0.95, 0.05), Vector2(0.95, 0.4), Vector2(0.3, 0.4)]), c)
			ci.draw_circle(p + Vector2(-0.55, 0.55) * s, 0.22 * s, c)
			ci.draw_circle(p + Vector2(0.55, 0.55) * s, 0.22 * s, c)
		"bus":
			ci.draw_rect(Rect2(p + Vector2(-0.95, -0.6) * s, Vector2(1.9, 1.05) * s), c)
			for wx: float in [-0.75, -0.25, 0.25]:
				ci.draw_rect(Rect2(p + Vector2(wx, -0.45) * s, Vector2(0.38, 0.35) * s), bg)
			ci.draw_circle(p + Vector2(-0.55, 0.55) * s, 0.2 * s, c)
			ci.draw_circle(p + Vector2(0.55, 0.55) * s, 0.2 * s, c)
		"box":
			ci.draw_rect(Rect2(p + Vector2(-0.75, -0.65) * s, Vector2(1.5, 1.4) * s), c)
			ci.draw_line(p + Vector2(0, -0.65) * s, p + Vector2(0, 0.75) * s, bg, maxf(0.14 * s, 1.0))
			ci.draw_line(p + Vector2(-0.75, -0.2) * s, p + Vector2(0.75, -0.2) * s, bg, maxf(0.14 * s, 1.0))
		"hardhat":
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.7, 0.25), Vector2(-0.6, -0.25), Vector2(-0.3, -0.6), Vector2(0.0, -0.7), Vector2(0.3, -0.6),
				Vector2(0.6, -0.25), Vector2(0.7, 0.25)]), c)
			ci.draw_rect(Rect2(p + Vector2(-0.95, 0.25) * s, Vector2(1.9, 0.3) * s), c)
		"hook":
			ci.draw_line(p + Vector2(0.2, -0.9) * s, p + Vector2(0.2, 0.15) * s, c, maxf(0.22 * s, 1.3))
			ci.draw_arc(p + Vector2(-0.15, 0.15) * s, 0.35 * s, 0.0, PI, 8, c, maxf(0.22 * s, 1.3))
			ci.draw_rect(Rect2(p + Vector2(-0.1, -0.95) * s, Vector2(0.6, 0.25) * s), c)
		"trash":
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.6, -0.45), Vector2(0.6, -0.45), Vector2(0.45, 0.85), Vector2(-0.45, 0.85)]), c)
			ci.draw_rect(Rect2(p + Vector2(-0.75, -0.7) * s, Vector2(1.5, 0.18) * s), c)
			ci.draw_rect(Rect2(p + Vector2(-0.2, -0.9) * s, Vector2(0.4, 0.18) * s), c)
		"wheel":
			ci.draw_arc(p, 0.72 * s, 0.0, TAU, 20, c, maxf(0.16 * s, 1.0))
			for i in 4:
				var d := Vector2.from_angle(PI * 0.25 * i) * 0.72 * s
				ci.draw_line(p - d, p + d, c, maxf(0.1 * s, 0.8))
			ci.draw_line(p, p + Vector2(-0.45, 0.95) * s, c, maxf(0.14 * s, 1.0))
			ci.draw_line(p, p + Vector2(0.45, 0.95) * s, c, maxf(0.14 * s, 1.0))
		"bolt":
			ci.draw_colored_polygon(_pts(p, s, [Vector2(0.25, -0.95), Vector2(-0.55, 0.15), Vector2(-0.05, 0.15)]), c)
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.25, 0.95), Vector2(0.55, -0.15), Vector2(0.05, -0.15)]), c)
		"heli":
			ci.draw_line(p + Vector2(-0.95, -0.6) * s, p + Vector2(0.95, -0.6) * s, c, maxf(0.14 * s, 1.0))
			ci.draw_circle(p + Vector2(-0.15, 0.0) * s, 0.45 * s, c)
			ci.draw_line(p + Vector2(0.2, 0.0) * s, p + Vector2(0.95, -0.15) * s, c, maxf(0.16 * s, 1.0))
			ci.draw_line(p + Vector2(0, -0.6) * s, p + Vector2(-0.15, -0.3) * s, c, maxf(0.14 * s, 1.0))
			ci.draw_line(p + Vector2(-0.6, 0.65) * s, p + Vector2(0.3, 0.65) * s, c, maxf(0.12 * s, 1.0))
		"briefcase":
			ci.draw_rect(Rect2(p + Vector2(-0.85, -0.35) * s, Vector2(1.7, 1.1) * s), c)
			ci.draw_rect(Rect2(p + Vector2(-0.35, -0.7) * s, Vector2(0.7, 0.4) * s), c, false, maxf(0.15 * s, 1.0))
		"house":
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.9, -0.05), Vector2(0.0, -0.9), Vector2(0.9, -0.05)]), c)
			ci.draw_rect(Rect2(p + Vector2(-0.6, -0.05) * s, Vector2(1.2, 0.85) * s), c)
		"bed":
			ci.draw_rect(Rect2(p + Vector2(-0.9, 0.0) * s, Vector2(1.8, 0.4) * s), c)
			ci.draw_rect(Rect2(p + Vector2(-0.9, -0.5) * s, Vector2(0.55, 0.5) * s), c)
			ci.draw_line(p + Vector2(-0.9, 0.4) * s, p + Vector2(-0.9, 0.8) * s, c, maxf(0.14 * s, 1.0))
			ci.draw_line(p + Vector2(0.9, 0.4) * s, p + Vector2(0.9, 0.8) * s, c, maxf(0.14 * s, 1.0))
		"train":
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.6, -0.9), Vector2(0.6, -0.9), Vector2(0.7, 0.55), Vector2(-0.7, 0.55)]), c)
			ci.draw_rect(Rect2(p + Vector2(-0.45, -0.7) * s, Vector2(0.9, 0.5) * s), bg)
			ci.draw_line(p + Vector2(-0.55, 0.85) * s, p + Vector2(-0.85, 1.05) * s, c, maxf(0.18 * s, 1.0))
			ci.draw_line(p + Vector2(0.55, 0.85) * s, p + Vector2(0.85, 1.05) * s, c, maxf(0.18 * s, 1.0))
		"plane":
			ci.draw_line(p + Vector2(0, -0.95) * s, p + Vector2(0, 0.95) * s, c, maxf(0.25 * s, 1.3))
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.95, 0.1), Vector2(0, -0.3), Vector2(0.95, 0.1), Vector2(0, 0.1)]), c)
			ci.draw_line(p + Vector2(-0.4, 0.8) * s, p + Vector2(0.4, 0.8) * s, c, maxf(0.18 * s, 1.0))
		"boat":
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.95, 0.2), Vector2(0.95, 0.2), Vector2(0.6, 0.75), Vector2(-0.6, 0.75)]), c)
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.1, -0.9), Vector2(-0.1, 0.1), Vector2(-0.75, 0.1)]), c)
		"drop":
			ci.draw_circle(p + Vector2(0, 0.25) * s, 0.55 * s, c)
			ci.draw_colored_polygon(_pts(p, s, [Vector2(-0.5, 0.05), Vector2(0, -0.9), Vector2(0.5, 0.05)]), c)
		"tower":
			ci.draw_rect(Rect2(p + Vector2(-0.3, -0.9) * s, Vector2(0.6, 1.8) * s), c)
			ci.draw_rect(Rect2(p + Vector2(-0.55, 0.2) * s, Vector2(1.1, 0.7) * s), c)
		_:
			return false
	return true

func _gui_input(event: InputEvent) -> void:
	if not full_map:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom * 1.15, 0.1, 6.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom / 1.15, 0.1, 6.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and not _dragged and world.hud.map_pick.is_valid():
			var mp := (mb.position - size * 0.5) / zoom + pan
			var wp := MapRenderer.map_to_world(mp)
			wp.y = world.gen.height_at(wp.x, wp.z)
			var cb: Callable = world.hud.map_pick
			world.hud.map_pick = Callable()
			cb.call(wp)
			return
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
			var m := (mb.position - size * 0.5) / zoom + pan
			var wpos := MapRenderer.map_to_world(m)
			wpos.y = world.gen.height_at(wpos.x, wpos.z)
			world.hud.set_waypoint(wpos)
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_press_pos = mb.position
			_dragged = false
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and not _dragged:
			# single click on an icon: route to that place
			var best: Array = []
			var bd := 13.0 if not Device.mobile() else 30.0
			for h in _hits:
				var dd := (h[0] as Vector2).distance_to(mb.position)
				if dd < bd:
					bd = dd
					best = h
			if not best.is_empty():
				world.hud.set_waypoint(best[1], String(best[2]))
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			world.hud.cancel_route()
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		pan -= (event as InputEventMouseMotion).relative / zoom
		if (event as InputEventMouseMotion).position.distance_to(_press_pos) > 6.0:
			_dragged = true

## full map: centre on a world point
func focus(p: Vector3, z := 2.5) -> void:
	pan = MapRenderer.world_to_map(p)
	zoom = z
	queue_redraw()
