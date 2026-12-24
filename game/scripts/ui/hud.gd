class_name HUD
extends CanvasLayer
## In-game interface: minimap, stats, vehicle gauges, objectives, subtitles, menus, phone, map, pause.

var world: GameWorld
var root: Control
var minimap: Minimap
var map_tex: Texture2D
var map_renderer: MapRenderer
var money_l: Label
var bank_l: Label
var banner_box: VBoxContainer      # phone banners and achievements (top centre)
var call_box: PanelContainer        # somebody rings
var time_l: Label
var weather_l: Label
var weapon_l: Label
var stars: Array[Label] = []
var hp_bar: ProgressBar
var armor_bar: ProgressBar
var stamina_bar: ProgressBar
var veh_panel: PanelContainer
var speed_l: Label
var gear_l: Label
var fuel_bar: ProgressBar
var boost_bar: ProgressBar
var vhp_bar: ProgressBar
var veh_name_l: Label
var objective_l: Label
var subtitle_l: RichTextLabel
var prompt_l: Label
var big_l: Label
var notify_box: VBoxContainer
var fade_rect: ColorRect
var letterbox: Array[ColorRect] = []
var crosshair: Control
var blood_rect: TextureRect
var fps_l: Label
var district_l: Label
var timer_l: Label
var menu: MenuPanel
var overlay: Control      # map / phone / pause container
var waypoint := Vector3.INF
var waypoint_name := ""
var objective_target := Vector3.INF
## GPS navigation to the player's own map marker: "" (off), "route", "arrived"
var gps_state := ""
var gps_l: Label
var fuel_info_l: Label
var cheat_window: CheatWindow
var cheat_btn: Button
var map_pick := Callable()      # cheat teleport: next click on the world map picks a point
var _gps_arrive_t := 0.0
var _gps_msg_t := 0.0
const GPS_ARRIVE_FOOT := 7.0     # arrival radius on foot (m)
const GPS_ARRIVE_CAR := 15.0     # in a car / on a bike
const GPS_ARRIVE_AIR := 40.0     # helicopter / plane / boat
var _money_goal := 0
var _money_t := 0.0
var _money_shown := 0             # (whole numbers: a fraction stood still at 8 999 999 999 999 99… below nine quadrillion)
var _district_t := 0.0
var _last_district := -1
var _big_t := 0.0
var trick_l: Label
var trick_sub_l: Label
var _trick_t := 0.0
var _trick_live_t := 0.0
var _sub_t := 0.0
var extra_markers: Array = []   # [pos, color, label, name]
var cine := false
var _star_state := ""
var _markers_cache: Array = []
var _markers_t := 0.0

func setup(w: GameWorld) -> void:
	world = w
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIStyle.theme()
	add_child(root)
	map_renderer = MapRenderer.new()
	add_child(map_renderer)
	map_tex = map_renderer.build(w.gen, w.builder.height_tex)
	_build()
	Game.notify.connect(notify)
	Game.money_changed.connect(func(_m: int, d: int) -> void:
		if d != 0:
			notify(("+$" if d > 0 else "-$") + Life.fmt(absi(d)), 2.0, UIStyle.MONEY if d > 0 else Color(1, 0.4, 0.4)))
	_money_shown = Game.money
	if Device.mobile():
		edge = Control.new()
		edge.set_anchors_preset(Control.PRESET_FULL_RECT)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.draw.connect(_draw_edge)
		add_child(edge)
		move_child(edge, 0)
		touch = TouchControls.new()
		touch.world = w
		w.add_child(touch)
		get_viewport().size_changed.connect(arrange)
		arrange()
	Touch.capture()

## on a phone: the strips beside a notch belong to nothing, a menu paints them dark
func _draw_edge() -> void:
	if overlay == null or not overlay.visible or overlay.has_meta("phone"):
		return
	var s := edge.size
	var r := Device.safe()
	var c := Color(0.02, 0.02, 0.04, 0.92)
	edge.draw_rect(Rect2(0, 0, r.position.x, s.y), c)
	edge.draw_rect(Rect2(r.end.x, 0, s.x - r.end.x, s.y), c)
	edge.draw_rect(Rect2(r.position.x, 0, r.size.x, r.position.y), c)
	edge.draw_rect(Rect2(r.position.x, r.end.y, r.size.x, s.y - r.end.y), c)

static func _box(c: Control, al: float, at: float, ar: float, ab: float, x0: float, y0: float, x1: float, y1: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = x0
	c.offset_top = y0
	c.offset_right = x1
	c.offset_bottom = y1

## a phone or a tablet: everything inside the part of the screen nothing covers, out of the way of the thumbs, the
## middle of the picture free. (The places _build() gives are those of a computer.)
func arrange() -> void:
	if not Device.mobile() or root == null:
		return
	var u := Device.mm()
	var full := root.get_viewport_rect().size
	var r := Device.safe()
	var tall := Device.portrait()
	_box(root, 0, 0, 1, 1, r.position.x, r.position.y, r.end.x - full.x, r.end.y - full.y)
	for c: Control in [blood_rect, fade_rect]:
		_box(c, 0, 0, 1, 1, -r.position.x, -r.position.y, full.x - r.end.x, full.y - r.end.y)
	for lb in letterbox:
		lb.offset_left = -r.position.x
		lb.offset_right = full.x - r.end.x
	if touch != null:
		root.visible = not touch.hidden_all
		(money_l.get_parent() as Control).modulate.a = 0.0 if touch.more_open else 1.0       # (the «…» panel opens there)
	edge.queue_redraw()
	var k := clampf(u / 9.0, 0.75, 1.15)
	var mw := clampf(27.0 * u, 170.0, 300.0)
	var mh := mw * 0.62
	_box(minimap, 0, 0, 0, 0, 0, 0, mw, mh)
	var bars := stamina_bar.get_parent() as Control
	_box(bars, 0, 0, 0, 0, 0, mh + 5, mw, mh + 30)
	hp_bar.custom_minimum_size.x = mw * 0.5 - 2.0
	armor_bar.custom_minimum_size.x = mw * 0.5 - 2.0
	stamina_bar.custom_minimum_size.x = mw
	_box(gps_l, 0, 0, 0, 0, 0, mh + 24, mw * 1.7, mh + 50)
	gps_l.add_theme_font_size_override("font_size", 17)
	gps_l.clip_text = true
	gps_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_box(district_l, 0, 0, 0, 0, mw + 12, mh - 28, mw + 400, mh)
	_box(notify_box, 0, 0, 0, 0, 0, mh + 52, minf(mw * 1.75, r.size.x * 0.4), mh + 60)
	# top right: under the row of buttons
	var tr := money_l.get_parent() as Control
	_box(tr, 1, 0, 1, 0, -300, 10.4 * u, 0, 10.4 * u)
	tr.add_theme_constant_override("separation", -2)
	for s in stars:
		s.add_theme_font_size_override("font_size", 22)
	money_l.add_theme_font_size_override("font_size", 27)
	bank_l.add_theme_font_size_override("font_size", 15)
	weapon_l.add_theme_font_size_override("font_size", 17)
	time_l.add_theme_font_size_override("font_size", 17)
	weather_l.visible = false
	timer_l.add_theme_font_size_override("font_size", 24)
	# the middle: orders above, what is said below them, both clear of the character
	var free := r.size.x - mw - 38.0 * u - 30.0
	var wide := clampf(free, 320.0, 760.0) if not tall else r.size.x
	var mid := (mw + r.size.x - 38.0 * u) * 0.5 if not tall else r.size.x * 0.5
	var top := 0.0 if not tall else mh + 60.0 + 24.0 * u
	_box(objective_l, 0, 0, 0, 0, mid - wide * 0.5, top, mid + wide * 0.5, top + 30)
	objective_l.add_theme_font_size_override("font_size", 20)
	_box(subtitle_l, 0, 0, 0, 0, mid - wide * 0.5, top + 8.0 * u, mid + wide * 0.5, top + 20.0 * u)
	subtitle_l.add_theme_font_size_override("normal_font_size", 21)
	_box(banner_box, 0, 0, 0, 0, mid - 200, top + 7.5 * u, mid + 200, top + 9.0 * u)
	for i in 2:
		var tl: Label = [trick_l, trick_sub_l][i]
		_box(tl, 0.5, 0, 0.5, 0, -wide * 0.5, top + 14.0 * u + i * 34, wide * 0.5, top + 14.0 * u + i * 34 + 30)
		tl.add_theme_font_size_override("font_size", [26, 18][i])
	big_l.add_theme_font_size_override("font_size", 46)
	_box(big_l, 0, 0.5, 1, 0.5, 10, -90, -10, -20)
	big_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_l.visible = false
	_box(fuel_info_l, 0.5, 1, 0.5, 1, -minf(260.0, r.size.x * 0.45), -31.0 * u, minf(260.0, r.size.x * 0.45), -23.0 * u)
	fuel_info_l.add_theme_font_size_override("font_size", 17)
	# speed: small, at the foot of the picture, or in the upper corner when the phone stands upright
	var vb := StyleBoxFlat.new()
	vb.bg_color = Color(0.04, 0.04, 0.07, 0.6)
	vb.set_corner_radius_all(10)
	vb.content_margin_left = 12
	vb.content_margin_right = 12
	vb.content_margin_top = 1
	vb.content_margin_bottom = 4
	veh_panel.add_theme_stylebox_override("panel", vb)
	(veh_panel.get_child(0) as VBoxContainer).add_theme_constant_override("separation", -4)
	speed_l.add_theme_font_size_override("font_size", 30)
	gear_l.add_theme_font_size_override("font_size", 18)
	veh_name_l.visible = false
	veh_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if tall:
		_box(veh_panel, 0.5, 0, 0.5, 0, -100, top + 5.0 * u, 100, top + 14.0 * u)
	else:
		_box(veh_panel, 0.5, 1, 0.5, 1, -100, -8.0 * u, 100, 0)
	if touch != null:
		touch.relayout()

func _build() -> void:
	# minimap (bottom-left)
	minimap = Minimap.new()
	minimap.world = world
	minimap.tex = map_tex
	minimap.size = Vector2(300, 190)
	minimap.anchor_top = 1.0
	minimap.anchor_bottom = 1.0
	minimap.position = Vector2(24, -250)
	minimap.offset_top = -250
	minimap.offset_bottom = -60
	minimap.offset_left = 24
	minimap.offset_right = 324
	root.add_child(minimap)
	gps_l = UIStyle.label("", 19, Color(0.85, 0.75, 1.0), false, 6)
	gps_l.anchor_top = 1.0
	gps_l.anchor_bottom = 1.0
	gps_l.offset_left = 24
	gps_l.offset_right = 520
	gps_l.offset_top = -284
	gps_l.offset_bottom = -254
	root.add_child(gps_l)
	var bars := VBoxContainer.new()
	bars.anchor_top = 1.0
	bars.anchor_bottom = 1.0
	bars.offset_left = 24
	bars.offset_top = -54
	bars.offset_right = 324
	bars.offset_bottom = -24
	bars.add_theme_constant_override("separation", 3)
	root.add_child(bars)
	var hb := HBoxContainer.new()
	bars.add_child(hb)
	hp_bar = UIStyle.bar(Color(0.3, 0.85, 0.35), 148, 10)
	armor_bar = UIStyle.bar(Color(0.35, 0.65, 1.0), 148, 10)
	hb.add_child(hp_bar)
	hb.add_child(armor_bar)
	stamina_bar = UIStyle.bar(Color(0.95, 0.85, 0.3), 300, 5)
	bars.add_child(stamina_bar)
	district_l = UIStyle.label("", 22, Color.WHITE, true, 6)
	district_l.anchor_top = 1.0
	district_l.anchor_bottom = 1.0
	district_l.offset_left = 336
	district_l.offset_top = -64
	root.add_child(district_l)
	# top-right stats
	var tr := VBoxContainer.new()
	tr.anchor_left = 1.0
	tr.anchor_right = 1.0
	tr.offset_left = -360
	tr.offset_right = -24
	tr.offset_top = 18
	tr.alignment = BoxContainer.ALIGNMENT_BEGIN
	tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # billions of dollars (cheats) widen it to the left, not off the screen
	root.add_child(tr)
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_END
	tr.add_child(star_row)
	for i in 5:
		var s := UIStyle.label("★", 34, Color(1, 1, 1, 0.15), false, 6)
		star_row.add_child(s)
		stars.append(s)
	money_l = UIStyle.label("$0", 40, UIStyle.MONEY, true, 8)
	money_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(money_l)
	bank_l = UIStyle.label("", 19, Color(0.55, 0.85, 0.75), false, 5)
	bank_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(bank_l)
	weapon_l = UIStyle.label("", 22, Color.WHITE, false, 6)
	weapon_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(weapon_l)
	time_l = UIStyle.label("", 24, Color.WHITE, true, 6)
	time_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(time_l)
	weather_l = UIStyle.label("", 18, Color(0.85, 0.9, 1.0), false, 5)
	weather_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(weather_l)
	timer_l = UIStyle.label("", 30, Color(1, 0.9, 0.4), true, 6)
	timer_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(timer_l)
	# vehicle panel (bottom-right)
	veh_panel = PanelContainer.new()
	veh_panel.anchor_left = 1.0
	veh_panel.anchor_right = 1.0
	veh_panel.anchor_top = 1.0
	veh_panel.anchor_bottom = 1.0
	veh_panel.offset_left = -290
	veh_panel.offset_right = -24
	veh_panel.offset_top = -170
	veh_panel.offset_bottom = -24
	veh_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	veh_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN   # the turbo row makes it taller: grow up, not off the screen
	root.add_child(veh_panel)
	var vv := VBoxContainer.new()
	veh_panel.add_child(vv)
	veh_name_l = UIStyle.label("", 18, Color(0.8, 0.85, 0.95))
	veh_name_l.clip_text = true                              # (a long name with a radio station pushed the panel off the screen)
	veh_name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vv.add_child(veh_name_l)
	var sp := HBoxContainer.new()
	vv.add_child(sp)
	speed_l = UIStyle.label("0", 54, Color.WHITE, true)
	sp.add_child(speed_l)
	var kmh := UIStyle.label(" км/ч", 20, Color(0.8, 0.8, 0.85))
	sp.add_child(kmh)
	gear_l = UIStyle.label("", 26, UIStyle.ACCENT2, true)
	gear_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sp.add_child(gear_l)
	var fr := HBoxContainer.new()
	vv.add_child(fr)
	fr.add_child(UIStyle.label("⛽", 16))
	fuel_bar = UIStyle.bar(Color(1.0, 0.7, 0.2), 90, 8)
	fr.add_child(fuel_bar)
	fr.add_child(UIStyle.label("  🔧", 16))
	vhp_bar = UIStyle.bar(Color(0.9, 0.3, 0.3), 90, 8)
	fr.add_child(vhp_bar)
	# turbo boost gauge (only for a car with a turbo)
	var tbr := HBoxContainer.new()
	vv.add_child(tbr)
	tbr.add_child(UIStyle.label("ТУРБО ", 14, Color(0.55, 0.85, 1.0), true))
	boost_bar = UIStyle.bar(Color(0.35, 0.8, 1.0), 176, 7)
	tbr.add_child(boost_bar)
	tbr.visible = false
	# objective (top-center)
	objective_l = UIStyle.label("", 24, Color(1, 0.95, 0.75), false, 7)
	objective_l.anchor_left = 0.5
	objective_l.anchor_right = 0.5
	objective_l.offset_left = -400
	objective_l.offset_right = 400
	objective_l.offset_top = 16
	objective_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective_l.autowrap_mode = TextServer.AUTOWRAP_WORD
	root.add_child(objective_l)
	# notifications (top-left)
	notify_box = VBoxContainer.new()
	notify_box.offset_left = 24
	notify_box.offset_top = 20
	notify_box.offset_right = 520
	root.add_child(notify_box)
	banner_box = VBoxContainer.new()
	banner_box.anchor_left = 0.5
	banner_box.anchor_right = 0.5
	banner_box.offset_left = -210
	banner_box.offset_right = 210
	banner_box.offset_top = 70
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner_box)
	# subtitle (bottom-center)
	subtitle_l = RichTextLabel.new()
	subtitle_l.bbcode_enabled = true
	subtitle_l.fit_content = true
	subtitle_l.scroll_active = false
	subtitle_l.anchor_left = 0.5
	subtitle_l.anchor_right = 0.5
	subtitle_l.anchor_top = 1.0
	subtitle_l.anchor_bottom = 1.0
	subtitle_l.offset_left = -520
	subtitle_l.offset_right = 520
	subtitle_l.offset_top = -150
	subtitle_l.offset_bottom = -60
	subtitle_l.add_theme_font_size_override("normal_font_size", 24)
	subtitle_l.add_theme_constant_override("outline_size", 7)
	subtitle_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	subtitle_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(subtitle_l)
	# interaction prompt
	prompt_l = UIStyle.label("", 22, Color.WHITE, false, 7)
	prompt_l.anchor_left = 0.5
	prompt_l.anchor_right = 0.5
	prompt_l.anchor_top = 1.0
	prompt_l.anchor_bottom = 1.0
	prompt_l.offset_left = -400
	prompt_l.offset_right = 400
	prompt_l.offset_top = -210
	prompt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(prompt_l)
	# gas station: level / litres / cost / pay hint
	fuel_info_l = UIStyle.label("", 20, Color(1.0, 0.9, 0.6), false, 7)
	fuel_info_l.anchor_left = 0.5
	fuel_info_l.anchor_right = 0.5
	fuel_info_l.anchor_top = 1.0
	fuel_info_l.anchor_bottom = 1.0
	fuel_info_l.offset_left = -480
	fuel_info_l.offset_right = 480
	fuel_info_l.offset_top = -300
	fuel_info_l.offset_bottom = -220
	fuel_info_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fuel_info_l.autowrap_mode = TextServer.AUTOWRAP_WORD
	root.add_child(fuel_info_l)
	# big centre message
	big_l = UIStyle.label("", 72, Color.WHITE, true, 14)
	big_l.anchor_left = 0.5
	big_l.anchor_right = 0.5
	big_l.anchor_top = 0.5
	big_l.anchor_bottom = 0.5
	big_l.offset_left = -600
	big_l.offset_right = 600
	big_l.offset_top = -80
	big_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(big_l)
	# bike tricks: name + details, upper middle of the screen
	trick_l = UIStyle.label("", 34, Color(1.0, 0.85, 0.3), true, 8)
	trick_sub_l = UIStyle.label("", 22, Color.WHITE, false, 6)
	for i in 2:
		var tl: Label = [trick_l, trick_sub_l][i]
		tl.anchor_left = 0.5
		tl.anchor_right = 0.5
		tl.offset_left = -560
		tl.offset_right = 560
		tl.offset_top = 118 + i * 44
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tl.modulate.a = 0.0
		root.add_child(tl)
	# crosshair: 4 ticks + centre dot with a dark outline, drawn exactly at the screen centre (the shot ray)
	crosshair = Control.new()
	crosshair.anchor_left = 0.5
	crosshair.anchor_top = 0.5
	crosshair.anchor_right = 0.5
	crosshair.anchor_bottom = 0.5
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(_draw_crosshair)
	root.add_child(crosshair)
	fps_l = UIStyle.label("", 16, Color(0.6, 1, 0.6), false, 4)
	fps_l.anchor_left = 0.5
	fps_l.offset_top = 2
	root.add_child(fps_l)
	for i in 2:
		var lb := ColorRect.new()
		lb.color = Color.BLACK
		lb.anchor_right = 1.0
		if i == 0:
			lb.offset_bottom = 0
		else:
			lb.anchor_top = 1.0
			lb.anchor_bottom = 1.0
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(lb)
		letterbox.append(lb)
	# red at the screen edges when the player is hurt (strength from the violence setting, see Blood)
	blood_rect = TextureRect.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.55, 0.0, 0.0, 0.0))
	gr.set_color(1, Color(0.5, 0.0, 0.0, 0.95))
	gr.add_point(0.55, Color(0.5, 0.0, 0.0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 0.5)
	gt.width = 256
	gt.height = 256
	blood_rect.texture = gt
	blood_rect.stretch_mode = TextureRect.STRETCH_SCALE
	blood_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	blood_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blood_rect.modulate.a = 0.0
	blood_rect.visible = false
	root.add_child(blood_rect)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.visible = false
	root.add_child(fade_rect)

func _process(delta: float) -> void:
	if blood_rect:
		Blood.screen = maxf(0.0, Blood.screen - delta * 0.3)
		blood_rect.visible = Blood.screen > 0.01
		blood_rect.modulate.a = Blood.screen
	var pl := world.player
	if pl == null:
		return
	var to_go := Game.money - _money_shown
	var step := int(float(to_go) * clampf(delta * 6.0, 0.0, 1.0))
	# the last thousandth of the way, or a step of less than a dollar: there it is
	_money_t = _money_t + delta if _money_goal == Game.money else 0.0
	_money_goal = Game.money
	_money_shown = Game.money if step == 0 or _money_t > 1.5 or absi(to_go) <= absi(Game.money) / 1000 else _money_shown + step
	var mt: String = "$" + world.interactions._fmt(_money_shown)
	if mt.length() != money_l.text.length():      # trillions: smaller, or they reach under the messages
		money_l.add_theme_font_size_override("font_size", (40 if mt.length() <= 15 else 29) if not Device.mobile() else (27 if mt.length() <= 15 else 20))
	money_l.text = mt
	bank_l.text = "счёт $" + Life.fmt(Bank.balance())
	_update_call()
	time_l.text = "%s  •  день %d" % [Game.time_string(), Game.day]
	weather_l.text = world.sky.weather_name()
	var w := Game.current_weapon
	var wd: Dictionary = Weapons.DATA[w]
	if Weapons.is_item(w):
		weapon_l.text = "%s  ×%d" % [wd["name"], int(Game.ammo.get(w, 0))]
	else:
		weapon_l.text = String(wd["name"]) + ("" if not wd.has("mag") else "   %d / %d" % [pl.mag_ammo(w), int(Game.ammo.get(w, 0))])
	var c4n := world.projectiles.c4_count() if world.projectiles else 0
	if c4n > 0:
		weapon_l.text += "\nЗаложено C4: %d — [%s] взорвать" % [c4n, Settings.binding_text("detonate")]
	if pl.rpg_lock != null:
		weapon_l.text += "\n" + ("🎯 ЦЕЛЬ ЗАХВАЧЕНА" if pl.rpg_locked() else "Захват цели…")
	weapon_l.visible = pl.vehicle == null
	var flashing := world.police.flashing() and fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.3
	var st := "%d%s" % [Game.wanted, "f" if flashing else ""]
	if st != _star_state:
		_star_state = st
		for i in 5:
			stars[i].add_theme_color_override("font_color", (Color(1, 0.85, 0.2) if not flashing else Color(1, 1, 1, 0.4)) if i < Game.wanted else Color(1, 1, 1, 0.12))
	hp_bar.max_value = Game.max_health
	hp_bar.value = Game.health
	armor_bar.value = Game.armor
	armor_bar.visible = Game.armor > 0.5
	stamina_bar.value = pl.stamina * 100.0
	stamina_bar.visible = pl.stamina < 0.99
	var v := pl.vehicle
	veh_panel.visible = v != null
	if v:
		veh_name_l.text = String(v.spec["name"]) + ("   📻 " + Audio.station_name(Audio.radio_station) if Audio.radio_on else "")
		if v.kind in ["heli", "plane"]:
			speed_l.text = str(int(v.linear_velocity.length() * 3.6))
			gear_l.text = "ВЫС %d м" % int(v.global_position.y)
			if v.kind == "plane":
				gear_l.text += "  ТЯГА %d%%" % int(v.plane_throttle * 100.0)
				veh_name_l.text = Lang.t(veh_name_l.text) + ("" if v.gear_down or not v.has_gear() else "   • " + Lang.t("шасси убрано")) + ("" if v.flaps == 0 else "   • " + Lang.t("закрылки %d") % v.flaps)
		else:
			speed_l.text = str(int(v.kmh()))
			gear_l.text = "R" if v.gear == -1 else ("N" if absf(v.speed) < 0.3 else str(v.gear))
		if Device.mobile():
			veh_name_l.visible = v.kind == "plane"
		fuel_bar.value = v.fuel_frac() * 100.0
		fuel_bar.get_parent().visible = true
		fuel_bar.modulate = Color(1, 0.35, 0.3) if v.tank_l > 0.0 and v.fuel_frac() < 0.12 else Color.WHITE
		vhp_bar.value = v.health / v.max_health * 100.0
		var has_turbo := int(v.upgrades.get("turbo", 0)) > 0 and v.kind in ["car", "bike"]
		boost_bar.get_parent().visible = has_turbo
		if has_turbo:
			boost_bar.value = v.boost * 100.0
	# always on with a firearm in hand; brighter while aiming
	crosshair.visible = pl.is_armed() and not pl.cutscene and not menu_open()
	crosshair.modulate.a = 1.0 if pl.aiming else 0.75
	if pl.rpg_lock != null or _lock_drawn:
		crosshair.queue_redraw()
	var gap := 4.0 if pl.aiming else 7.0
	if absf(gap - _xhair_gap) > 0.05:
		_xhair_gap = lerpf(_xhair_gap, gap, 0.35)
		crosshair.queue_redraw()
	fps_l.visible = bool(Settings.g("show_fps"))
	if fps_l.visible:
		fps_l.text = "FPS %d  |  %.1f мс  |  вызовов отрисовки %d  |  3D %d%%" % [Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), roundi(Settings.effective_render_scale() * 100.0)]
	# district name on entering a new district
	_district_t -= delta
	var d := WorldGen.district_at(pl.global_position.x, pl.global_position.z)
	if d != _last_district:
		_last_district = d
		district_l.text = WorldGen.DISTRICT_NAMES[d]
		_district_t = 4.0
	district_l.modulate.a = clampf(_district_t, 0.0, 1.0)
	_big_t -= delta
	big_l.modulate.a = clampf(_big_t, 0.0, 1.0)
	if _trick_t > 0.0 or _trick_live_t > 0.0:
		_trick_t -= delta
		_trick_live_t -= delta
		var a := clampf(maxf(_trick_t, _trick_live_t * 4.0), 0.0, 1.0)
		trick_l.modulate.a = a
		trick_sub_l.modulate.a = a
	if Device.mobile():       # (what is said moves down while a banner is there)
		subtitle_l.offset_top = banner_box.offset_top + (banner_box.size.y + 8.0 if banner_box.get_child_count() > 0 else 0.0)
	if not get_tree().paused:
		_sub_t -= delta
	if _sub_t <= 0.0:
		subtitle_l.text = ""
	var mission_timer := world.missions.timer_text() if world.missions else ""
	timer_l.text = mission_timer
	var indoor := world.interactions.inside != null
	minimap.visible = (overlay == null or not overlay.visible) and not indoor and not cine
	veh_panel.visible = veh_panel.visible and not cine
	if money_l.get_parent().visible == cine:
		money_l.get_parent().visible = not cine
	district_l.visible = not indoor
	_update_gps(delta)
	gps_l.visible = minimap.visible

## GPS: detects arrival at the player's map marker (small radius, must actually stop / stay there,
## so driving past does not count), then clears the route everywhere and shows "Вы прибыли".
func _update_gps(delta: float) -> void:
	_gps_msg_t -= delta
	if waypoint == Vector3.INF:
		if gps_state == "arrived" and _gps_msg_t > 0.0:
			gps_l.text = "✔ GPS: Вы прибыли%s  •  двойной клик на карте (M) — новая метка" % ((" — " + waypoint_name) if waypoint_name != "" else "")
			gps_l.add_theme_color_override("font_color", Color(0.45, 1.0, 0.5))
		else:
			if gps_state == "arrived":
				gps_state = ""
			gps_l.text = ""
		return
	var pl := world.player
	if pl == null or pl.dead:
		return
	var v := pl.vehicle
	var pos := v.global_position if v else pl.global_position
	var flat := Vector2(pos.x - waypoint.x, pos.z - waypoint.z).length()
	var radius := GPS_ARRIVE_FOOT
	var speed := Vector2(pl.velocity.x, pl.velocity.z).length()
	if v:
		speed = v.linear_velocity.length()
		radius = GPS_ARRIVE_AIR if v.kind in ["heli", "plane", "boat"] else GPS_ARRIVE_CAR
	var near := flat < radius and (absf(pos.y - waypoint.y) < 20.0 or (v != null and v.kind in ["heli", "plane"] and pos.y - waypoint.y < 80.0))
	if near:
		_gps_arrive_t += delta
		# stopped (or walking) inside the radius, or stayed inside long enough
		var slow := speed < (7.0 if v else 9.0)
		if (slow and _gps_arrive_t > 0.35) or _gps_arrive_t > 3.0:
			_gps_arrived()
			return
	else:
		_gps_arrive_t = 0.0
	var dist := pos.distance_to(waypoint)
	gps_l.text = "GPS%s: %s  •  [%s] отменить маршрут" % [(" → " + waypoint_name) if waypoint_name != "" else "",
		("%.1f км" % (dist / 1000.0)) if dist >= 1000.0 else ("%d м" % int(dist)), Settings.binding_text("gps_cancel")]
	gps_l.add_theme_color_override("font_color", Color(0.85, 0.75, 1.0))

func _gps_arrived() -> void:
	waypoint = Vector3.INF
	gps_state = "arrived"
	_gps_msg_t = 5.0
	_gps_arrive_t = 0.0
	_refresh_routes()
	big_message("ВЫ ПРИБЫЛИ", Color(0.5, 1.0, 0.55), 2.0)
	Audio.play("pickup", -8.0)

## Removes the player's marker and its route (map, minimap) right away.
func cancel_route(silent := false) -> void:
	if waypoint == Vector3.INF:
		if not silent:
			notify("Маршрут не проложен", 1.5)
		return
	waypoint = Vector3.INF
	waypoint_name = ""
	gps_state = ""
	_gps_arrive_t = 0.0
	_refresh_routes()
	if not silent:
		notify("Маршрут отменён", 1.5)

func _refresh_routes() -> void:
	_markers_t = 0.0
	if minimap:
		minimap.refresh_route()
	if overlay and is_instance_valid(overlay):
		for c in overlay.get_children():
			if c is Minimap:
				(c as Minimap).refresh_route()

## creates the cheat window once Cheats exists (built after the HUD)
func attach_cheats() -> void:
	cheat_btn = UIStyle.button("◆ ЧИТ", func() -> void:
		if cheat_window:
			cheat_window.open_window(), 16)
	cheat_btn.anchor_left = 1.0
	cheat_btn.anchor_right = 1.0
	cheat_btn.anchor_top = 0.5
	cheat_btn.anchor_bottom = 0.5
	cheat_btn.offset_left = -86
	cheat_btn.offset_right = -10
	cheat_btn.offset_top = -18
	cheat_btn.offset_bottom = 18
	cheat_btn.tooltip_text = "Открыть окно читера (F8)"
	cheat_btn.visible = false
	root.add_child(cheat_btn)
	cheat_window = CheatWindow.new()
	cheat_window.name = "CheatWindow"
	cheat_window.reopen_btn = cheat_btn
	root.add_child(cheat_window)
	cheat_window.setup(world)

var touch: TouchControls = null   # the buttons on the screen of a phone or tablet
var edge: Control
var prompt_raw := ""             # the same without its key: a touch screen shows it as a button
var prompt_act := "interact"

func set_prompt(text: String, action := "interact") -> void:
	prompt_raw = text
	prompt_act = action
	prompt_l.text = ("[%s] %s" % [Settings.binding_text(action), text]) if text != "" else ""

func notify(text: String, duration := 3.0, color := Color.WHITE) -> void:
	var l := UIStyle.label(text, 20, color, false, 6)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(480, 0)
	notify_box.add_child(l)
	if notify_box.get_child_count() > 5:
		notify_box.get_child(0).queue_free()
	var tw := l.create_tween()
	tw.tween_interval(duration)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)
	Audio.play("notify", -14.0)

## a banner of the phone: who wrote, the first words; Tab opens the phone
func phone_banner(kind: String, who: String, text: String, _urgent: bool) -> void:
	if overlay != null and overlay.visible and overlay.has_meta("phone"):
		return
	var title := PhoneData.name_of(who) if kind == "msg" else String({"bank": "Банк", "progress": "Развитие", "jobs": "Работа", "calls": "Звонки", "cars": "Авто", "city": "Город", "fun": "Отдых", "biz": "Бизнес", "estate": "Жильё"}.get(who, "Телефон"))
	text = Lang.t(text)      # (before it is cut: half a sentence cannot be translated)
	_banner(title, text if text.length() < 110 else text.substr(0, 107) + "…", PhoneData.color_of(who) if kind == "msg" else UIStyle.ACCENT2, 4.5)
	Audio.play("notify", -12.0)

func achievement_banner(title: String, text: String) -> void:
	_banner("★ " + title, text, Color(1.0, 0.82, 0.3), 5.5)
	Audio.play("mission_pass", -12.0)

func _banner(title: String, text: String, col: Color, secs: float) -> void:
	if banner_box.get_child_count() >= (3 if not Device.mobile() else 1):
		var old := banner_box.get_child(0)
		banner_box.remove_child(old)
		old.queue_free()
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.11, 0.94)
	sb.border_color = col
	sb.border_width_left = 4
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(UIStyle.label(title, 17, col))
	var l := UIStyle.label(text, 16)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 380
	v.add_child(l)
	var tw := p.create_tween()
	tw.tween_interval(secs)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

## the panel of an incoming call
func _update_call() -> void:
	var on := world.life != null and not world.life.ringing.is_empty() and not cine
	if on and call_box == null:
		call_box = PanelContainer.new()
		call_box.anchor_left = 1.0
		call_box.anchor_right = 1.0
		call_box.anchor_top = 0.5
		call_box.anchor_bottom = 0.5
		call_box.offset_left = -330
		call_box.offset_right = -24
		call_box.offset_top = -46
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.2, 0.11, 0.95)
		sb.border_color = Color(0.3, 0.95, 0.5)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(12)
		sb.set_content_margin_all(12)
		call_box.add_theme_stylebox_override("panel", sb)
		call_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := UIStyle.label("", 20)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.name = "T"
		call_box.add_child(l)
		root.add_child(call_box)
		l.text = "Звонит %s\n[%s] ответить" % [PhoneData.name_of(String(world.life.ringing["who"])), Settings.binding_text("phone")]
	elif not on and call_box != null:
		call_box.queue_free()
		call_box = null

func big_message(text: String, color := Color.WHITE, duration := 3.0) -> void:
	big_l.text = text
	big_l.add_theme_color_override("font_color", color)
	_big_t = duration

var _xhair_gap := 7.0
var _lock_drawn := false
func _draw_crosshair() -> void:
	# RPG lock-on: a box around the target, red once it is locked
	_lock_drawn = false
	var pl := world.player if world else null
	if pl and pl.rpg_lock != null and is_instance_valid(pl.rpg_lock) and pl.camera:
		var wp: Vector3 = pl.rpg_lock.global_position + Vector3(0, 1.2, 0)
		if not pl.camera.is_position_behind(wp):
			var sp := pl.camera.unproject_position(wp) - crosshair.get_global_rect().position
			var locked := pl.rpg_locked()
			var r := 26.0 if locked else 34.0
			var c := Color(1.0, 0.15, 0.1, 0.95) if locked else Color(1.0, 0.85, 0.2, 0.85)
			crosshair.draw_rect(Rect2(sp - Vector2(r, r), Vector2(r, r) * 2.0), c, false, 2.5)
			_lock_drawn = true
	var g := _xhair_gap
	var l := 9.0
	for pass_i in 2:
		var col := Color(0, 0, 0, 0.75) if pass_i == 0 else Color(1, 1, 1, 0.95)
		var wdt := 4.5 if pass_i == 0 else 2.5
		var ext := 1.0 if pass_i == 0 else 0.0
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			crosshair.draw_line(d * (g - ext), d * (g + l + ext), col, wdt)
		crosshair.draw_circle(Vector2.ZERO, 2.2 if pass_i == 0 else 1.2, col)

## a finished bike trick (name, details, reward)
func show_trick(title: String, sub: String, color: Color, duration := 3.0) -> void:
	trick_l.text = title
	trick_l.add_theme_color_override("font_color", color)
	trick_sub_l.text = sub
	_trick_t = duration
	_trick_live_t = 0.0

## running counter while the trick is in progress (wheelie time, rotation in the air)
func trick_live(text: String) -> void:
	if _trick_t > 0.6:
		return   # do not overwrite the result of the previous trick right away
	trick_l.text = text
	trick_l.add_theme_color_override("font_color", Color(0.75, 0.95, 1.0))
	trick_sub_l.text = ""
	_trick_live_t = 0.25

func subtitle(speaker: String, text: String, color: Color, duration: float) -> void:
	if not bool(Settings.g("subtitles")):
		return
	subtitle_l.text = "[center][color=#%s]%s:[/color] %s[/center]" % [color.to_html(false), speaker, text] if speaker != "" else "[center]%s[/center]" % text
	_sub_t = duration

func set_objective(text: String, target := Vector3.INF) -> void:
	objective_l.text = text
	objective_target = target

func gps_target() -> Vector3:
	if objective_target != Vector3.INF:
		return objective_target
	return waypoint

func set_waypoint(p: Vector3, name := "") -> void:
	if p == Vector3.INF:
		cancel_route(true)
		return
	# a marker dropped inside a built-up block is reached from the street in front of it
	var key := Vector2i(floori(p.x / WorldGen.GRID), floori(p.z / WorldGen.GRID))
	if world.gen.cells.has(key) and name == "":
		var cell: Dictionary = world.gen.cells[key]
		if String(cell["kind"]) == "block" and (cell["build"] as Rect2).grow(-2.0).has_point(Vector2(p.x, p.z)):
			var rp := world.gen.nearest_road_point(p)
			if int(rp[0]) >= 0:
				p = rp[2]
	if is_nan(p.y) or p.y == 0.0:
		p.y = world.gen.height_at(p.x, p.z)
	waypoint = p
	waypoint_name = name
	gps_state = "route"
	_gps_arrive_t = 0.0
	_gps_msg_t = 0.0
	_refresh_routes()
	if not Isles.same_land(p, world.map_pos()) and Isles.land(world.map_pos()) != "sea":
		notify("%s — за морем: туда летают самолёты, ходят лодки. Метка стоит." % (name if name != "" else WorldGen.DISTRICT_NAMES[WorldGen.district_at(p.x, p.z)]), 4.0)
		return
	notify(("Маршрут проложен: " + name) if name != "" else "Метка установлена, маршрут проложен", 2.0)

func markers() -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _markers_t < 0.25:
		return _markers_cache
	_markers_t = now
	var out: Array = extra_markers.duplicate()
	if world.missions:
		out.append_array(world.missions.map_markers())
	if world.activities:
		out.append_array(world.activities.map_markers())
	if world.jobs:
		out.append_array(world.jobs.map_markers())
	if world.life != null and world.life.city != null:
		out.append_array((world.life.city as CityLife).map_markers())
	if world.rescue != null:
		out.append_array(world.rescue.markers())
	if Net.world != null:
		out.append_array(Net.world.markers())
	_markers_cache = out
	return out

func letterbox_on(on: bool) -> void:
	cine = on
	set_prompt("")
	if on:
		notify("Пробел / E — пропустить реплику", 3.0, Color(0.8, 0.8, 0.85))
	for i in 2:
		var lb := letterbox[i]
		var tw := lb.create_tween()
		if i == 0:
			tw.tween_property(lb, "offset_bottom", (90.0 if not Device.mobile() else 46.0) if on else 0.0, 0.5)
		else:
			tw.tween_property(lb, "offset_top", (-90.0 if not Device.mobile() else -46.0) if on else 0.0, 0.5)
	for c in [minimap, veh_panel, prompt_l]:
		c.visible = not on
	if Device.mobile():
		prompt_l.visible = false

func fade(alpha: float, dur: float) -> void:
	fade_rect.visible = true
	var tw := fade_rect.create_tween()
	tw.tween_property(fade_rect, "color:a", alpha, dur)
	tw.tween_callback(func() -> void: fade_rect.visible = fade_rect.color.a > 0.01)   # a transparent full-screen rect still costs fill rate
	await tw.finished

# ---------------------------------------------------------------- menus / overlays
func menu_open() -> bool:
	return is_instance_valid(menu) or (overlay != null and overlay.visible)

func open_menu(title: String, items: Array, on_close := Callable()) -> void:
	close_menu()
	menu = MenuPanel.new()
	menu.anchor_left = 1.0
	menu.anchor_right = 1.0
	menu.offset_left = -520
	menu.offset_top = 110
	if Device.mobile():
		menu.offset_left = -500
		menu.offset_right = -4
		menu.offset_top = 8
		menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(menu)
	menu.open(title, items, on_close)
	menu.closed.connect(_on_menu_closed)
	world.player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_menu() -> void:
	if is_instance_valid(menu):
		menu.close()

func _on_menu_closed() -> void:
	menu = null
	if overlay == null or not overlay.visible:
		_release_player()

## no menu is open any more: the player moves again, unless a cutscene or an arrest holds him
func _release_player() -> void:
	if world and world.player:
		world.player.input_enabled = not world.player.cutscene and not world.respawning
	Touch.capture()

## every menu, the phone and the map away (death, arrest: a menu left open kept the controls blocked)
func close_all() -> void:
	close_menu()
	if overlay:
		_close_overlay()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(menu):
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if overlay and overlay.visible:
			_close_overlay()
		else:
			open_pause()
	elif event.is_action_pressed("map") and (overlay == null or not overlay.visible):
		get_viewport().set_input_as_handled()
		open_map()
	elif event.is_action_pressed("map") and overlay and overlay.has_meta("map"):
		_close_overlay()
	elif event.is_action_pressed("phone") and (overlay == null or not overlay.visible):
		get_viewport().set_input_as_handled()
		open_phone()
	elif event.is_action_pressed("quicksave"):
		if world.try_save(0):
			notify("Быстрое сохранение выполнено", 2.0)
	elif event.is_action_pressed("toggle_fps"):
		Settings.set_value("show_fps", not bool(Settings.g("show_fps")), false)
	elif event.is_action_pressed("gps_cancel"):
		get_viewport().set_input_as_handled()
		cancel_route()

func _open_overlay(pause_tree: bool) -> Control:
	_close_overlay()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(overlay)
	get_tree().paused = pause_tree and not Net.in_session()      # (a shared world does not stop for one player)
	world.player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	process_mode = Node.PROCESS_MODE_ALWAYS
	if edge != null:
		edge.queue_redraw.call_deferred()
	return overlay

func _close_overlay() -> void:
	map_pick = Callable()
	if overlay:
		overlay.queue_free()
		overlay = null
	if edge != null:
		edge.queue_redraw()
	get_tree().paused = false
	_release_player()

## the plan of the player's own city
func open_city() -> void:
	if not OwnCity.has():
		open_phone("firm", "city")
		return
	var o := _open_overlay(false)
	var p := CityPanel.new()
	o.add_child(p)
	p.setup(world, _close_overlay)

## the picture of an island on the map after something was built there
func redraw_isle(id: String) -> void:
	map_renderer.redraw(id)

func open_map() -> void:
	var o := _open_overlay(true)
	o.set_meta("map", true)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.85)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(bg)
	var m := Minimap.new()
	m.full_map = true
	m.world = world
	m.tex = map_tex
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.offset_left = 40
	m.offset_top = 70
	m.offset_right = -370
	m.offset_bottom = -40
	m.pan = MapRenderer.world_to_map(world.map_pos())
	m.zoom = 1.0
	m.process_mode = Node.PROCESS_MODE_ALWAYS
	o.add_child(m)
	var t := UIStyle.label("КАРТА САН-МИРАДО", 34, UIStyle.ACCENT, true, 6)
	t.position = Vector2(40, 18)
	o.add_child(t)
	# two lines: in one it ran off the right edge of a 1280-wide screen
	var h := UIStyle.label("Колесо — масштаб • Перетаскивание — сдвиг • Клик по значку или двойной клик — маршрут\nПКМ / K — отменить маршрут • M/Esc — закрыть", 16, Color(0.8, 0.8, 0.85))
	h.position = Vector2(420, 14)
	o.add_child(h)
	if Device.mobile():
		h.visible = not Device.portrait()
		h.text = "Два пальца — масштаб • Палец — сдвиг\nКасание значка или двойное касание — маршрут"
		_close_button(o)
	_map_legend(o, m)

## a phone has no Esc: whatever has no button of its own to close it gets one
func _close_button(o: Control) -> void:
	var x := UIStyle.button("✕ Закрыть", _close_overlay, 22)
	x.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	x.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	x.custom_minimum_size.y = 50
	x.process_mode = Node.PROCESS_MODE_ALWAYS
	o.add_child(x)

class LegendIcon extends Control:
	var kind := ""
	var col := Color.WHITE
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 11.0, Color(0.05, 0.05, 0.08, 0.9))
		draw_arc(c, 11.0, 0, TAU, 16, col, 2.0, true)
		if not Minimap.draw_symbol(self, kind, c, 7.0, col, Color(0.05, 0.05, 0.08)):
			var f := get_theme_default_font()
			draw_string(f, c + Vector2(-4, 5), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)

## right-hand legend of the world map: every category and every job, click = GPS route to the nearest one
func _map_legend(o: Control, m: Minimap) -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -350
	panel.offset_right = -20
	panel.offset_top = 70
	panel.offset_bottom = -40
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	o.add_child(panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	sc.add_child(v)
	var cancel := UIStyle.button("✖ Отменить маршрут", func() -> void:
		cancel_route()
		m.queue_redraw(), 17)
	cancel.process_mode = Node.PROCESS_MODE_ALWAYS
	v.add_child(cancel)
	v.add_child(UIStyle.label("ОБЪЕКТЫ (клик — маршрут к ближайшему)", 15, UIStyle.ACCENT2))
	for t in Minimap.LEGEND:
		var ic: Array = Minimap.ICONS[t]
		var tt: String = t
		_legend_row(v, ic[0], ic[1], String(ic[2]), func() -> void: _route_to_nearest(tt, "", m))
	v.add_child(UIStyle.label("РАБОТЫ (район Кастильо)", 15, UIStyle.ACCENT2))
	for id in Jobs.ORDER:
		var d: Dictionary = Jobs.DEFS[id]
		var jid: String = id
		_legend_row(v, d["icon"], d["color"], "%s — %s" % [d["name"], Jobs.LEVELS[Jobs.level(id)]], func() -> void: _route_to_nearest("job", jid, m))

func _legend_row(v: VBoxContainer, kind: String, col: Color, text: String, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.process_mode = Node.PROCESS_MODE_ALWAYS
	var ic := LegendIcon.new()
	ic.kind = kind
	ic.col = col
	ic.custom_minimum_size = Vector2(28, 28)
	row.add_child(ic)
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 16)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b.pressed.connect(cb)
	row.add_child(b)
	v.add_child(row)

func _route_to_nearest(type: String, job_id: String, m: Minimap) -> void:
	var best: Dictionary = {}
	var bd := 1e12
	var pp := world.map_pos()
	for poi in world.gen.pois_near(pp, type):
		if String(poi["type"]) != type or (job_id != "" and String(poi.get("job", "")) != job_id):
			continue
		var dd := (poi["pos"] as Vector3).distance_squared_to(pp)
		if dd < bd:
			bd = dd
			best = poi
	if best.is_empty():
		notify("Не найдено" if Isles.land(pp) in ["", "sea"] else "На этом острове такого места нет", 2.0)
		return
	set_waypoint(m._route_point(best), String(best["name"]))
	m.focus(best["pos"], 2.2)

## the smartphone; app: an app to open at once, arg: a page inside it
func open_phone(app := "", arg := "") -> void:
	if world.life == null:
		return
	if Law.jailed():
		notify("Телефон забрали на время заключения.", 3.0)
		return
	var ring := not world.life.ringing.is_empty()
	var o := _open_overlay(false)
	o.set_meta("phone", true)
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ph := PhoneUI.new()
	o.add_child(ph)
	ph.setup(world, self)
	ph.home()
	if ring and app == "":
		ph.answer_incoming()
	elif app != "":
		ph.open_app(app)
		if arg != "":
			ph.apps.open_page(app, arg)
	Audio.play("phone_beep", -6.0)

func _phone_mechanic() -> void:
	_close_overlay()
	var items := []
	for ov in Game.owned_vehicles:
		var id := int(ov["id"])
		var name := String(VehicleCatalog.spec(String(ov["model"]))["name"])
		var kind := String(VehicleCatalog.spec(String(ov["model"]))["kind"])
		if kind in ["boat", "heli", "plane"]:
			continue
		items.append({"text": "%s (%s)" % [name, ov.get("plate", "")], "price": 50, "act": func() -> void:
			var pv := world.player.vehicle
			if pv != null and pv.owned_id == id:
				notify("Механик: «Так вы же за её рулём!»", 3.0)
				return
			if not world.spawner.road_here(world.map_pos()):
				notify("Механик: «Там же нет дорог! Не довезу.»", 3.0)
				return
			if Game.spend(50, "Механик"):
				close_menu()
				world.spawner.deliver_owned(id, world.map_pos())
				notify("Механик: «Машина ждёт на ближайшей дороге!»", 4.0)})
	if items.is_empty():
		items.append({"text": "У вас пока нет своих машин", "act": func() -> void: close_menu()})
	open_menu("Механик", items)

func _phone_taxi() -> void:
	_close_overlay()
	if waypoint == Vector3.INF:
		notify("Сначала поставьте метку на карте (M)", 3.0)
		return
	if not Isles.same_land(world.map_pos(), waypoint) or not world.spawner.road_here(world.map_pos()):
		notify("Таксист: «По морю не езжу! До островов — самолётом, из аэропорта.»", 4.0)
		return
	var dist := world.map_pos().distance_to(waypoint)
	var cost := 20 + int(dist * 0.03)
	open_menu("Такси «Жёлтый»", [{"text": "Поехать к метке (%d м)" % int(dist), "price": cost, "act": func() -> void:
		if Game.wanted > 0:
			notify("Таксист: «С копами на хвосте не повезу!»", 3.0)
			return
		if world.interactions.busy() or waypoint == Vector3.INF:
			return
		var pv := world.player.vehicle
		if pv != null and (pv.kind in ["heli", "plane", "boat"] or absf(pv.speed) > 3.0):
			notify("Таксист: «Сначала остановитесь и выйдите!»", 3.0)
			return
		if Game.spend(cost, "Такси"):
			close_menu()
			world.interactions.set_busy(true)
			await fade(1.0, 0.5)
			if waypoint == Vector3.INF or world.respawning:
				await fade(0.0, 0.5)   # arrested or shot while getting in
				world.interactions.set_busy(false)
				return
			if world.player.vehicle:
				world.player.exit_vehicle(true)   # (still at the wheel, he paid and stayed where he was)
			var rp := world.gen.nearest_road_point(waypoint)
			world.teleport((rp[2] as Vector3) + Vector3(5, 0.5, 5), world.player.yaw)
			Game.skip_hours(dist / 8000.0)
			await fade(0.0, 0.5)
			world.interactions.set_busy(false)}])

func _phone_wallet() -> void:
	_close_overlay()
	var items := [{"text": "Баланс: $%s" % world.interactions._fmt(Game.money), "act": func() -> void: pass}]
	for t in Game.transactions.slice(0, 14):
		items.append({"text": "День %d  %s   %s$%d" % [int(t["d"]), String(t["r"]), "+" if int(t["a"]) > 0 else "-", absi(int(t["a"]))], "act": func() -> void: pass})
	open_menu("Кошелёк", items)

func _phone_jobs() -> void:
	_close_overlay()
	open_menu("Задания", world.missions.phone_items() + world.activities.phone_items())

func _phone_work() -> void:
	_close_overlay()
	open_menu("Работа (маршрут к месту работы)", world.jobs.phone_items())

func _phone_property() -> void:
	_close_overlay()
	var items := []
	for id in Game.owned_properties:
		var info := PropertyCatalog.info(String(id))
		items.append({"text": "%s%s" % [info.get("name", id), ("  (+$%d/день)" % int(info.get("income", 0))) if int(info.get("income", 0)) > 0 else ""],
			"act": func() -> void:
				close_menu()
				set_waypoint(info.get("pos", Vector3.INF))})
	for ov in Game.owned_vehicles:
		items.append({"text": "🚗 " + String(VehicleCatalog.spec(String(ov["model"]))["name"]), "act": func() -> void: pass})
	open_menu("Моя собственность", items)

func _phone_stats() -> void:
	_close_overlay()
	var s := Game.stats
	var items := []
	var lines := [["Сюжетных миссий", "%d / %d" % [Game.missions_done.filter(func(m: String) -> bool: return m.begins_with("story_")).size(), MissionManager.STORY.size()]],
		["Ракушек найдено", "%d / %d" % [Game.collectibles.size(), world.gen.collectibles.size()]], ["Трюков выполнено", "%d / %d" % [Game.stunts_done.size(), world.gen.stunt_jumps.size()]],
		["Выиграно гонок", str(Game.races_won.size())], ["Пройдено пешком, км", "%.1f" % (float(s["distance_walked"]) / 1000.0)],
		["Проехано, км", "%.1f" % (float(s["distance_driven"]) / 1000.0)], ["Угнано машин", str(int(s["cars_stolen"]))], ["Заработано всего", "$%d" % int(s["money_earned"])],
		["Макс. розыск", "%d★" % int(s["wanted_max"])], ["Смертей", str(int(s["deaths"]))], ["Арестов", str(int(s["arrests"]))], ["Время в игре", "%d мин" % int(float(s["play_time"]) / 60.0)]]
	for l in lines:
		items.append({"text": "%s: %s" % [l[0], l[1]], "act": func() -> void: pass})
	open_menu("Статистика", items)

func open_save_menu() -> void:
	_close_overlay()
	var items := []
	for slot in range(1, 6):
		var d := Game.read_save(slot)
		var desc := "пусто" if d.is_empty() else "%s, $%d, %s" % [String(d.get("saved_at", "")).replace("T", " "), int(d.get("money", 0)), Game.save_progress_text(d)]
		var sl := slot
		items.append({"text": "Слот %d: %s" % [slot, desc], "act": func() -> void:
			if world.try_save(sl):
				close_menu()})
	open_menu("Сохранение", items)

func open_pause() -> void:
	var o := _open_overlay(true)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.05, 0.75)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(bg)
	var v := VBoxContainer.new()
	v.position = Vector2(80, 70) if not Device.mobile() else Vector2(40, 12)
	v.add_theme_constant_override("separation", 8 if not Device.mobile() else 6)
	o.add_child(v)
	v.add_child(UIStyle.label("ПАУЗА", 52 if not Device.mobile() else 38, UIStyle.ACCENT, true, 8))
	v.add_child(UIStyle.label(WorldGen.DISTRICT_NAMES[WorldGen.district_at(world.map_pos().x, world.map_pos().z)] + "  •  " + Game.time_string(), 22))
	for b in ([["Продолжить", _close_overlay], ["Моя группа", func() -> void: Net.world.hud.open_group()]] if Net.world != null else [["Продолжить", _close_overlay]]) + [["Карта", func() -> void: open_map()], ["Сохранить игру", func() -> void:
				get_tree().paused = false
				open_save_menu()],
			["Настройки", func() -> void:
				var sp := SettingsPanel.new()
				sp.position = Vector2(420, 60)
				sp.process_mode = Node.PROCESS_MODE_ALWAYS
				# the pause list hides behind the settings window (its title and buttons stuck out from under it)
				v.visible = false
				sp.closed.connect(func() -> void:
					if is_instance_valid(v):
						v.visible = true)
				o.add_child(sp)],
			["Выйти в главное меню", func() -> void:
				_close_overlay()
				get_tree().paused = false
				get_tree().call_group("main", "return_to_menu")],
			["Выйти из игры", func() -> void: get_tree().call_group("main", "quit_game")]]:
		var cb: Callable = b[1]
		var btn := UIStyle.button(String(b[0]), cb, 24)
		btn.custom_minimum_size = Vector2(320, 44)
		btn.process_mode = Node.PROCESS_MODE_ALWAYS
		v.add_child(btn)
	var help := UIStyle.label(_controls_help(), 16, Color(0.85, 0.85, 0.9))
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.offset_left = 80
	help.offset_top = -92
	help.offset_bottom = -12
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN   # three lines: the last one ran off the bottom of the screen
	o.add_child(help)
	help.visible = not Device.mobile()

func _controls_help() -> String:
	return "WASD — движение/газ • Shift — бег • Пробел — прыжок/ручник • C — присесть • F — сесть/выйти • E — действие • ЛКМ/ПКМ — атака/прицел\nH — сигнал/сирена • L — фары • Z/X — поворотники • N/колесо — радио • V — камера • M — карта • K — отменить маршрут • J — закончить смену • Tab — телефон • F5 — сохранение\nНа байке: Shift/Ctrl — вилли/стоппи и сальто • A/D, Q/E в воздухе — повороты и бочка • Пробел на велосипеде — банни-хоп"
