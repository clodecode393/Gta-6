class_name NetAvatar
extends Control
## The picture of a player or a group: two colours, one of a dozen drawn signs and the first letter. {n, a, b}

const SHAPES := 12
var data := {}
var letter := ""
var dot := ""          # status: a coloured spot in the corner

const DOTS := {"online": Color(0.35, 0.95, 0.45), "game": Color(0.35, 0.95, 0.45), "group": Color(0.25, 0.85, 1.0), "away": Color(1.0, 0.8, 0.25), "dnd": Color(1.0, 0.3, 0.35), "offline": Color(0.45, 0.45, 0.5)}

static func make(d: Dictionary, name: String, size := 48.0, status := "") -> NetAvatar:
	var a := NetAvatar.new()
	a.data = d
	a.letter = name.substr(0, 1).to_upper()
	a.dot = status
	a.custom_minimum_size = Vector2(size, size)
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a

static func _poly(k: float, pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in pts:
		out.append(Vector2(p[0], p[1]) * k)
	return out

func _draw() -> void:
	var k := minf(size.x, size.y)
	var a := Color.from_string(String(data.get("a", "")), Color(0.5, 0.5, 0.55))
	var b := Color.from_string(String(data.get("b", "")), Color(0.15, 0.16, 0.22))
	var sb := StyleBoxFlat.new()
	sb.bg_color = b
	sb.set_corner_radius_all(int(k * 0.24))
	draw_style_box(sb, Rect2(0, 0, k, k))
	var c := Vector2(k, k) * 0.5
	match int(data.get("n", 0)):
		0: draw_circle(c, k * 0.36, a)
		1: draw_colored_polygon(_poly(k, [[0.5, 0.1], [0.62, 0.38], [0.92, 0.4], [0.69, 0.6], [0.77, 0.9], [0.5, 0.73], [0.23, 0.9], [0.31, 0.6], [0.08, 0.4], [0.38, 0.38]]), a)
		2: draw_colored_polygon(_poly(k, [[0.58, 0.08], [0.24, 0.56], [0.47, 0.56], [0.4, 0.92], [0.76, 0.42], [0.53, 0.42]]), a)
		3: draw_colored_polygon(_poly(k, [[0.12, 0.3], [0.32, 0.48], [0.5, 0.18], [0.68, 0.48], [0.88, 0.3], [0.8, 0.8], [0.2, 0.8]]), a)
		4: draw_colored_polygon(_poly(k, [[0.5, 0.1], [0.86, 0.24], [0.82, 0.62], [0.5, 0.92], [0.18, 0.62], [0.14, 0.24]]), a)
		5: draw_colored_polygon(_poly(k, [[0.08, 0.84], [0.36, 0.3], [0.52, 0.56], [0.66, 0.38], [0.92, 0.84]]), a)
		6:
			draw_circle(c, k * 0.37, a)
			draw_circle(c + Vector2(k * 0.15, -k * 0.06), k * 0.29, b)
		7:
			for i in 3:
				draw_rect(Rect2(k * (0.18 + 0.24 * i), k * (0.62 - 0.2 * i), k * 0.17, k * (0.22 + 0.2 * i)), a)
		8:
			draw_arc(c, k * 0.33, 0, TAU, 28, a, k * 0.1)
			draw_circle(c, k * 0.1, a)
		9: draw_colored_polygon(_poly(k, [[0.5, 0.1], [0.9, 0.5], [0.5, 0.9], [0.1, 0.5]]), a)
		10: draw_colored_polygon(_poly(k, [[0.5, 0.88], [0.12, 0.48], [0.14, 0.26], [0.32, 0.16], [0.5, 0.3], [0.68, 0.16], [0.86, 0.26], [0.88, 0.48]]), a)
		_:
			for i2 in 3:
				var y := k * (0.3 + 0.2 * i2)
				draw_polyline(PackedVector2Array([Vector2(k * 0.12, y), Vector2(k * 0.32, y - k * 0.1), Vector2(k * 0.5, y), Vector2(k * 0.68, y - k * 0.1), Vector2(k * 0.88, y)]), a, k * 0.07)
	if letter != "":
		UIStyle.theme()
		var fs := int(k * 0.42)
		var w := UIStyle.title_font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2((k - w) * 0.5, k * 0.65)
		draw_string_outline(UIStyle.title_font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(k * 0.1)), Color(0, 0, 0, 0.75))
		draw_string(UIStyle.title_font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if dot != "":
		draw_circle(Vector2(k * 0.88, k * 0.88), k * 0.16, Color(0.05, 0.05, 0.08))
		draw_circle(Vector2(k * 0.88, k * 0.88), k * 0.115, DOTS.get(dot, DOTS["offline"]))
