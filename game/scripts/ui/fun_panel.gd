class_name FunPanel
extends Control
## The strip of a mini-game at the bottom of the screen: name, score, moving gauges with their target zones,
## the key hint - and the dart board or the score sheet of the bowling when the game has one.

var title := ""
var score := ""
var hint := ""
var gauges: Array = []        # [{text, v (0..1), a, b (target zone; a >= b: none), col}]
var board := false            # the dart board
var cross := Vector2.INF      # the sight on the board, -1..1
var hits: Array = []          # Vector2 on the board
var frames: Array = []        # bowling: [[text of the throws, total]…]

const COL := Color(1.0, 0.55, 0.75)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_d: float) -> void:
	queue_redraw()

func _text(p: Vector2, t: String, s: int, c: Color, center := false, w := 0.0) -> void:
	var f := UIStyle.title_font if s > 20 else UIStyle.body_font
	var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var x := p.x + ((w - tw) * 0.5 if center else 0.0)
	draw_string_outline(f, Vector2(x, p.y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 5, Color(0, 0, 0, 0.8))
	draw_string(f, Vector2(x, p.y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)

func _draw() -> void:
	var w := 620.0
	var h := 96.0 + gauges.size() * 34.0 + (54.0 if not frames.is_empty() else 0.0)
	var o := Vector2((size.x - w) * 0.5, size.y - h - 34.0)
	if Device.mobile():        # (below are the thumbs)
		o.y = 6.0
	draw_style_box(_box(), Rect2(o, Vector2(w, h)))
	_text(o + Vector2(22, 36), title, 24, COL)
	var f := UIStyle.title_font
	var sw := f.get_string_size(score, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	_text(o + Vector2(w - 22 - sw, 36), score, 24, Color.WHITE)
	var y := o.y + 56.0
	if not frames.is_empty():
		var cw := (w - 44.0) / 10.0
		for i in 10:
			var r := Rect2(o.x + 22 + i * cw, y, cw - 3, 44)
			draw_rect(r, Color(1, 1, 1, 0.09))
			if i < frames.size():
				_text(r.position + Vector2(0, 18), str(frames[i][0]), 16, Color(0.8, 0.85, 1.0), true, cw - 3)
				_text(r.position + Vector2(0, 39), str(frames[i][1]), 18, Color.WHITE, true, cw - 3)
		y += 54.0
	for g in gauges:
		_text(Vector2(o.x + 22, y + 18), String(g["text"]), 17, Color(0.85, 0.87, 0.93))
		var r2 := Rect2(o.x + 170, y + 3, w - 192, 20)
		draw_rect(r2, Color(1, 1, 1, 0.12))
		if float(g["b"]) > float(g["a"]):
			draw_rect(Rect2(r2.position.x + r2.size.x * float(g["a"]), r2.position.y, r2.size.x * (float(g["b"]) - float(g["a"])), r2.size.y), Color(0.3, 0.9, 0.4, 0.55))
		if bool(g.get("fill", false)):
			draw_rect(Rect2(r2.position, Vector2(r2.size.x * clampf(float(g["v"]), 0.0, 1.0), r2.size.y)), g["col"])
		else:
			var mx := r2.position.x + r2.size.x * clampf(float(g["v"]), 0.0, 1.0)
			draw_rect(Rect2(mx - 3, r2.position.y - 5, 6, r2.size.y + 10), g["col"])
		y += 34.0
	_text(Vector2(o.x, y + 24), hint, 18, Color(0.9, 0.92, 0.6), true, w)
	if board:
		_draw_board(o.y + h if Device.mobile() else 0.0)

func _box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.09, 0.88)
	sb.border_color = COL
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(14)
	return sb

## top: the lower edge of the strip when that is above the board (phones)
func _draw_board(top: float) -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.4)
	var R := minf(size.y * 0.3, 230.0)
	if top > 0.0:
		R = minf(minf(R, size.x * 0.4), (size.y - top - 24.0) / 2.36)
		c.y = top + 12.0 + R * 1.18
	draw_circle(c, R * 1.18, Color(0.06, 0.06, 0.07))
	for i in 20:
		var a0 := (i - 0.5) * TAU / 20.0 - PI / 2.0
		var a1 := (i + 0.5) * TAU / 20.0 - PI / 2.0
		var dark := i % 2 == 0
		_ring(c, R * 0.1, R, a0, a1, Color(0.1, 0.1, 0.11) if dark else Color(0.93, 0.88, 0.72))
		var col := Color(0.8, 0.12, 0.15) if dark else Color(0.1, 0.5, 0.25)
		_ring(c, R * 0.94, R, a0, a1, col)
		_ring(c, R * 0.57, R * 0.63, a0, a1, col)
		var am := i * TAU / 20.0 - PI / 2.0
		_text(c + Vector2(cos(am), sin(am)) * R * 1.09 + Vector2(-20, 7), str(Fun.DARTS[i]), 18, Color.WHITE, true, 40.0)
	draw_circle(c, R * 0.1, Color(0.1, 0.5, 0.25))
	draw_circle(c, R * 0.045, Color(0.85, 0.12, 0.15))
	for q in hits:
		var p := c + (q as Vector2) * R
		draw_circle(p, 6.0, Color.BLACK)
		draw_circle(p, 4.0, Color(0.3, 0.8, 1.0))
	if cross != Vector2.INF:
		var p2 := c + cross * R
		draw_line(p2 - Vector2(R * 1.2, 0), p2 + Vector2(R * 1.2, 0), Color(1, 1, 0.4, 0.45), 2.0)
		draw_line(p2 - Vector2(0, R * 1.2), p2 + Vector2(0, R * 1.2), Color(1, 1, 0.4, 0.45), 2.0)
		draw_arc(p2, 11.0, 0, TAU, 20, Color(1, 1, 0.4), 2.5)

func _ring(c: Vector2, r0: float, r1: float, a0: float, a1: float, col: Color) -> void:
	var am := (a0 + a1) * 0.5
	draw_colored_polygon(PackedVector2Array([c + Vector2(cos(a0), sin(a0)) * r0, c + Vector2(cos(a0), sin(a0)) * r1, c + Vector2(cos(am), sin(am)) * r1,
		c + Vector2(cos(a1), sin(a1)) * r1, c + Vector2(cos(a1), sin(a1)) * r0]), col)
