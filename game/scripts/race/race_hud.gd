class_name RaceHud
extends Control
## What a driver sees during a race: place and lap, times, the order with the gaps, a little plan of the track with
## everybody on it, the start lamps; on the test ground the figures as they are measured. Drawn by hand ten times a
## second: a dozen labels would cost more.

var rw: RaceWorld
var ev: RaceEvent
var tg: TestGround
var lamps := 0                    # start lamps that burn, -1 green
var tree := 0
var _t := 0.0
var _lap_text := ""
var _lap_ok := true
var _lap_t := 0.0
var _green_t := 0.0
var _plan := PackedVector2Array()
var _plan_id := ""
var _off := Vector2.ZERO
var _k := 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIStyle.theme()
	visible = false

func show_for(e: RaceEvent) -> void:
	ev = e
	tg = null
	lamps = 0
	tree = 0
	_lap_t = 0.0
	visible = true

func show_test(t: TestGround) -> void:
	tg = t
	ev = null
	visible = true

func hide_all() -> void:
	ev = null
	tg = null
	visible = false

func lap(t: float, ok: bool) -> void:
	_lap_text = Motorsport.time_text(t)
	_lap_ok = ok
	_lap_t = 5.0
	Audio.play("checkpoint", -8.0)

func _process(delta: float) -> void:
	if not visible:
		return
	_lap_t -= delta
	_green_t = _green_t + delta if lamps == -1 else 0.0
	_t -= delta
	if _t <= 0.0:
		_t = 0.1
		queue_redraw()

func _txt(p: Vector2, s: String, size_: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, title := false) -> void:
	var f: Font = UIStyle.title_font if title else UIStyle.body_font
	draw_string_outline(f, p, s, al, w, size_, 5, Color(0, 0, 0, 0.75))
	draw_string(f, p, s, al, w, size_, c)

func _draw() -> void:
	if rw == null or rw.world == null or rw.world.hud.cine or rw.world.hud.menu_open():
		return
	if tg != null:
		_draw_test()
	elif ev != null and not ev.me.is_empty():
		_draw_race()

func _panel(r: Rect2) -> void:
	draw_rect(r, Color(0.03, 0.035, 0.055, 0.72))
	draw_rect(Rect2(r.position, Vector2(3, r.size.y)), UIStyle.ACCENT)

func _draw_race() -> void:
	var me := ev.me
	var kind := ev.kind()
	var cx := size.x * 0.5
	# the lamps
	if lamps != 0 and (lamps > 0 or _green_t < 1.2):
		_panel(Rect2(cx - 150, 84, 300, 64))
		for k in 5:
			draw_circle(Vector2(cx - 104 + k * 52, 116), 20, Color(0.1, 0.95, 0.25) if lamps == -1 else (Color(1, 0.08, 0.05) if k < lamps else Color(0.2, 0.05, 0.05)))
	if kind == "drag":
		_draw_drag(cx)
		return
	# place, lap, time
	var y := 250.0
	var h := 118.0 if kind in ["race", "elim"] else 150.0
	var small := Device.mobile()          # (a phone: under the little map, and the order beside it; the thumbs are where it is elsewhere)
	var map := rw.world.hud.minimap
	if small:
		draw_set_transform(Vector2(-24.0, 0) * 0.74 + Vector2(0, map.offset_bottom + 32.0 - y * 0.74), 0.0, Vector2(0.74, 0.74))
	_panel(Rect2(24, y, 252, h))
	if kind in ["race", "elim"]:
		_txt(Vector2(38, y + 50), str(int(me["pos"])), 50, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
		_txt(Vector2(38 + 34 * str(int(me["pos"])).length() + 6, y + 50), "/%d" % (ev.cars.size() if kind == "race" else ev.running()), 24, Color(0.75, 0.77, 0.85))
		_txt(Vector2(146, y + 32), Lang.t("КРУГ"), 16, Color(0.7, 0.72, 0.8))
		var lap_n := maxi(int(me["lap"]), 1)
		_txt(Vector2(146, y + 56), "%d / %d" % [mini(lap_n, ev.laps), ev.laps] if kind == "race" else str(lap_n), 24, Color.WHITE)
		_txt(Vector2(38, y + 82), Motorsport.time_text(float(me["lap_t"])) if int(me["lap"]) > 0 else "0,000", 22, Color(1, 0.9, 0.5))
		_txt(Vector2(146, y + 82), Motorsport.time_text(float(me["best"])), 22, Color(0.6, 1, 0.65))
		_txt(Vector2(38, y + 104), _gap_text(), 16, Color(0.8, 0.83, 0.9))
	else:
		_txt(Vector2(38, y + 26), Lang.t("Прогрев") if int(me["lap"]) <= 0 else "%s %d%s" % [Lang.t("КРУГ"), int(me["lap"]), " / %d" % ev.laps if kind == "trial" else ""], 18, Color(0.75, 0.77, 0.85))
		_txt(Vector2(38, y + 60), Motorsport.time_text(float(me["lap_t"])) if int(me["lap"]) > 0 else "0,000", 32, Color(1, 0.9, 0.5), HORIZONTAL_ALIGNMENT_LEFT, -1, true)
		_txt(Vector2(38, y + 84), "%s %s" % [Lang.t("Лучший"), Motorsport.time_text(float(me["best"]))], 18, Color(0.6, 1, 0.65))
		if not ev.ghost.is_empty() and int(me["lap"]) > 0:
			var g := ev.ghost_gap()
			_txt(Vector2(180, y + 84), "%+.2f" % g, 18, Color(0.4, 1, 0.5) if g <= 0.0 else Color(1, 0.5, 0.4))
		if kind == "trial" and ev.trial.size() == 3:
			for k in 3:
				draw_circle(Vector2(46 + k * 80, y + 108), 7, [Color(1, 0.82, 0.25), Color(0.82, 0.85, 0.9), Color(0.8, 0.5, 0.25)][k])
				_txt(Vector2(30 + k * 80, y + 138), Motorsport.time_text(float(ev.trial[k])), 15, Color(0.85, 0.87, 0.92))
	if small:
		draw_set_transform(Vector2.ZERO)
	if _lap_t > 0.0:
		_txt(Vector2(cx - 200, 190), ("" if _lap_ok else Lang.t("Не засчитан") + "  ") + _lap_text, 34, Color(0.6, 1, 0.65) if _lap_ok else Color(1, 0.5, 0.4), HORIZONTAL_ALIGNMENT_CENTER, 400, true)
	# the order
	if ev.cars.size() > 1:
		var ox := size.x - 276.0
		var ly := 222.0
		var n := mini(ev.cars.size(), 8 if not small else 4)
		if small:
			draw_set_transform(Vector2(map.offset_right + 12.0, 0) - Vector2(ox, ly) * 0.85, 0.0, Vector2(0.85, 0.85))
		draw_rect(Rect2(ox, ly, 252, n * 20 + 8), Color(0.03, 0.035, 0.055, 0.6))
		var lead: Dictionary = ev.cars[0]
		var from := clampi(int(me["pos"]) - (6 if not small else 3), 0, maxi(ev.cars.size() - n, 0))
		for k in n:
			var e: Dictionary = ev.cars[from + k]
			var mine := is_same(e, me)
			var yy := ly + 20 + k * 20
			draw_rect(Rect2(ox + 28, yy - 13, 4, 14), e["color"])
			_txt(Vector2(ox + 8, yy), str(from + k + 1), 15, Color.WHITE if mine else Color(0.75, 0.77, 0.85))
			_txt(Vector2(ox + 38, yy), Lang.t("ВЫ") if mine else String(e.get("show", e["name"])), 15, Color(1, 0.88, 0.4) if mine else Color(0.92, 0.93, 0.96), HORIZONTAL_ALIGNMENT_LEFT, 140)
			var g2 := ""
			if bool(e["out"]):
				g2 = Lang.t("сошёл")
			elif from + k > 0:
				g2 = _gap(lead, e)
			_txt(Vector2(ox + 172, yy), g2, 15, Color(0.75, 0.77, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, 72)
	if small:
		draw_set_transform(Vector2.ZERO)
	else:
		_draw_plan()
	if ev.state == "run" and (kind == "practice" or ev.clock < 8.0 or ev.quit_t > 0.0):
		_txt(Vector2(cx - 300, size.y - 26 if not small else size.y - 12.0 * Device.mm()), Lang.t("Держите [%s]: закончить заезд") % Settings.binding_text("interact"), 16, Color(0.85, 0.87, 0.92, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 600)
		if ev.quit_t > 0.0:
			draw_rect(Rect2(cx - 100, size.y - 18, 200.0 * minf(ev.quit_t / 1.1, 1.0), 4), UIStyle.ACCENT)

func _gap(a: Dictionary, b: Dictionary) -> String:
	if float(a["done"]) > 0.0 and float(b["done"]) > 0.0:
		var d := float(b["done"]) - float(a["done"])
		return "+%.1f" % d if d < 900.0 else Lang.t("+%d кр.") % int(d / 1000.0 + 0.5)
	var m := float(a["prog"]) - float(b["prog"])
	if m > ev.track.length:
		return Lang.t("+%d кр.") % int(m / ev.track.length)
	var v := maxf(absf((b["v"] as Vehicle).speed), 14.0) if is_instance_valid(b["v"]) else 40.0
	return "+%.1f" % (m / v)

func _gap_text() -> String:
	var k := int(ev.me["pos"]) - 1
	var out := ""
	if k > 0 and k < ev.cars.size():
		out = "▲ " + _gap(ev.cars[k - 1], ev.me).trim_prefix("+")
	if k + 1 < ev.cars.size() and k >= 0 and not bool(ev.cars[k + 1]["out"]):
		out += "   ▼ " + _gap(ev.me, ev.cars[k + 1]).trim_prefix("+")
	return out

## the plan of the track
func _draw_plan() -> void:
	var t := ev.track
	if not t.closed:
		return
	var box := Vector2(210, 130)
	if _plan_id != t.id:
		_plan_id = t.id
		var mn := Vector2(INF, INF)
		var mx := -mn
		for p in t.c:
			mn = mn.min(Vector2(p.x, p.z))
			mx = mx.max(Vector2(p.x, p.z))
		_k = minf(box.x / maxf(mx.x - mn.x, 1.0), box.y / maxf(mx.y - mn.y, 1.0))
		_off = mn + (mx - mn) * 0.5
		_plan = PackedVector2Array()
		for i in range(0, t.size(), 2):
			_plan.append((Vector2(t.c[i].x, t.c[i].z) - _off) * _k)
		_plan.append(_plan[0])
	var at := Vector2(size.x - 150.0, 470.0 if ev.cars.size() > 1 else 320.0)
	var pts := PackedVector2Array()
	for p in _plan:
		pts.append(p + at)
	draw_polyline(pts, Color(0, 0, 0, 0.7), 7.0, true)
	draw_polyline(pts, Color(0.9, 0.92, 0.96), 3.0, true)
	draw_circle(pts[0], 4.0, Color(1, 0.3, 0.3))
	for e in ev.cars:
		if is_same(e, ev.me) or bool(e["out"]) or not is_instance_valid(e["v"]):
			continue
		_dot(e, at, 4.5, e["color"])
	if is_instance_valid(ev.me["v"]):
		_dot(ev.me, at, 6.0, Color(1, 0.88, 0.3))

func _dot(e: Dictionary, at: Vector2, r: float, c: Color) -> void:
	var p := (e["v"] as Vehicle).global_position
	var q := at + (Vector2(p.x, p.z) - _off) * _k
	draw_circle(q, r + 1.5, Color(0, 0, 0, 0.8))
	draw_circle(q, r, c)

func _draw_drag(cx: float) -> void:
	_panel(Rect2(cx - 40, 84, 80, 190))
	for k in 5:
		var c := Color(0.2, 0.17, 0.08)
		if k < 3 and tree > k and tree <= 4:
			c = Color(1.0, 0.72, 0.1)
		elif k == 3 and tree == 5:
			c = Color(0.1, 1.0, 0.25)
		elif k == 4 and tree == -1:
			c = Color(1.0, 0.06, 0.04)
		draw_circle(Vector2(cx, 108 + k * 35), 14, c)
	if ev.cars.size() < 2:
		return
	var dist := float(ev.cfg.get("dist", 402.3))
	for k in 2:
		var e: Dictionary = ev.cars[0] if is_same(ev.cars[k], ev.me) == (k == 0) and k == 0 else ev.cars[k]
		var y := 300.0 + k * 34.0
		var f := clampf(float(e["prog"]) / dist, 0.0, 1.0)
		draw_rect(Rect2(cx - 200, y, 400, 10), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(cx - 200, y, 400 * f, 10), UIStyle.ACCENT2 if is_same(e, ev.me) else e["color"])
		_txt(Vector2(cx - 200, y - 3), Lang.t("ВЫ") if is_same(e, ev.me) else String(e.get("show", "")), 15, Color.WHITE)
		if float(e["done"]) > 0.0:
			_txt(Vector2(cx, y - 3), "%.2f" % float(e["done"]), 15, Color(1, 0.9, 0.5), HORIZONTAL_ALIGNMENT_RIGHT, 200)

func _draw_test() -> void:
	if tg.on == "" and tg.fig.is_empty():
		return
	var rows: Array = []
	for k: String in TestGround.FIG_ORDER:
		if tg.fig.has(k):
			rows.append([Lang.t(String(TestGround.FIGS[k][0])), TestGround.show_fig(k, float(tg.fig[k]))])
	var step := 22.0 if rows.size() < 12 else 15.5
	var h := 62.0 + rows.size() * step
	var ox := size.x - 324.0
	_panel(Rect2(ox, 222, 300, h))
	_txt(Vector2(ox + 14, 246), Lang.t(String(TestGround.PROGS[tg.on][0])) if tg.on != "" else "", 20, UIStyle.ACCENT2)
	_txt(Vector2(ox + 14, 270), "%.2f" % tg.t, 20, Color(1, 0.9, 0.5))
	for i in rows.size():
		_txt(Vector2(ox + 14, 292 + i * step), rows[i][0], 16 if step > 20.0 else 14, Color(0.8, 0.83, 0.9))
		_txt(Vector2(ox + 190, 292 + i * step), rows[i][1], 16 if step > 20.0 else 14, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 100)
	if tg.note != "" and tg.on != "" and not tg.auto:
		_txt(Vector2(size.x * 0.5 - 400, 110), Lang.t(tg.note), 22, Color(1, 0.95, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 800)
