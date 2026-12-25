class_name TouchIcons
extends RefCounted
## The pictures on the touch buttons: drawn with lines, sharp at every size.

static func _p(c: Vector2, s: float, a: Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v: Vector2 in a:
		o.append(c + v * s)
	return o

static func draw(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(s * 0.17, 1.5)
	var dark := Color(0, 0, 0, 0.55 * col.a)
	match id:
		"jump":
			ci.draw_polyline(_p(c, s, [Vector2(-0.6, 0.0), Vector2(0, -0.65), Vector2(0.6, 0.0)]), col, w * 1.2, true)
			ci.draw_line(c + Vector2(0, -0.6) * s, c + Vector2(0, 0.45) * s, col, w * 1.2, true)
			ci.draw_line(c + Vector2(-0.6, 0.8) * s, c + Vector2(0.6, 0.8) * s, col, w, true)
		"run":
			ci.draw_circle(c + Vector2(0.28, -0.72) * s, 0.2 * s, col)
			ci.draw_polyline(_p(c, s, [Vector2(0.15, -0.42), Vector2(-0.1, 0.12), Vector2(0.32, 0.38), Vector2(0.2, 0.85)]), col, w * 1.15, true)
			ci.draw_polyline(_p(c, s, [Vector2(-0.1, 0.12), Vector2(-0.3, 0.5), Vector2(-0.8, 0.52)]), col, w * 1.15, true)
			ci.draw_polyline(_p(c, s, [Vector2(-0.62, -0.05), Vector2(-0.4, -0.38), Vector2(0.12, -0.36), Vector2(0.38, -0.05), Vector2(0.72, -0.12)]), col, w, true)
		"crouch":
			ci.draw_circle(c + Vector2(0.25, -0.45) * s, 0.21 * s, col)
			ci.draw_polyline(_p(c, s, [Vector2(0.05, -0.2), Vector2(-0.42, 0.22), Vector2(0.2, 0.32), Vector2(-0.12, 0.8)]), col, w * 1.15, true)
			ci.draw_line(c + Vector2(-0.6, 0.85) * s, c + Vector2(0.6, 0.85) * s, col, w, true)
		"hand":
			for k in 4:
				var x := -0.36 + k * 0.24
				ci.draw_line(c + Vector2(x, 0.0) * s, c + Vector2(x, [-0.55, -0.78, -0.72, -0.5][k]) * s, col, w * 1.05, true)
			ci.draw_line(c + Vector2(-0.45, 0.42) * s, c + Vector2(-0.72, -0.05) * s, col, w * 1.05, true)
			ci.draw_colored_polygon(_p(c, s, [Vector2(-0.47, -0.05), Vector2(0.46, -0.05), Vector2(0.42, 0.5), Vector2(0.2, 0.82), Vector2(-0.25, 0.82), Vector2(-0.52, 0.4)]), col)
		"fist":
			ci.draw_colored_polygon(_p(c, s, [Vector2(-0.6, -0.45), Vector2(0.55, -0.45), Vector2(0.62, 0.15), Vector2(0.4, 0.45), Vector2(0.35, 0.85), Vector2(-0.35, 0.85), Vector2(-0.35, 0.45), Vector2(-0.65, 0.2)]), col)
			for k in 3:
				ci.draw_line(c + Vector2(-0.32 + k * 0.29, -0.42) * s, c + Vector2(-0.32 + k * 0.29, 0.0) * s, dark, w * 0.55)
			ci.draw_line(c + Vector2(-0.55, 0.12) * s, c + Vector2(0.15, 0.12) * s, dark, w * 0.6)
		"fire":
			ci.draw_colored_polygon(_p(c, s, [Vector2(-0.24, 0.8), Vector2(-0.24, -0.3), Vector2(0.0, -0.85), Vector2(0.24, -0.3), Vector2(0.24, 0.8)]), col)
			ci.draw_line(c + Vector2(-0.24, 0.45) * s, c + Vector2(0.24, 0.45) * s, dark, w * 0.6)
		"aim":
			ci.draw_arc(c, 0.55 * s, 0, TAU, 24, col, w * 0.8, true)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				ci.draw_line(c + d * 0.35 * s, c + d * 0.9 * s, col, w * 0.8, true)
		"reload":
			ci.draw_arc(c, 0.6 * s, -0.3, PI * 1.45, 20, col, w, true)
			ci.draw_colored_polygon(_p(c, s, [Vector2(0.28, -0.32), Vector2(0.95, -0.28), Vector2(0.62, 0.2)]), col)
		"swap":
			for k in 2:
				var d := 1.0 if k == 0 else -1.0
				ci.draw_line(c + Vector2(-0.65 * d, -0.32 * d) * s, c + Vector2(0.45 * d, -0.32 * d) * s, col, w, true)
				ci.draw_colored_polygon(_p(c, s, [Vector2(0.38 * d, -0.66 * d), Vector2(0.85 * d, -0.32 * d), Vector2(0.38 * d, 0.02 * d)]), col)
		"in", "out":
			ci.draw_polyline(_p(c, s, [Vector2(0.05, -0.8), Vector2(0.7, -0.8), Vector2(0.7, 0.8), Vector2(0.05, 0.8)]), col, w, true)
			var f := 1.0 if id == "in" else -1.0
			var o := Vector2(-0.3, 0) * s
			ci.draw_line(c + o + Vector2(-0.5 * f, 0) * s, c + o + Vector2(0.4 * f, 0) * s, col, w, true)
			ci.draw_polyline(_p(c + o, s, [Vector2(0.08 * f, -0.36), Vector2(0.45 * f, 0), Vector2(0.08 * f, 0.36)]), col, w, true)
		"cam":
			ci.draw_rect(Rect2(c + Vector2(-0.8, -0.42) * s, Vector2(1.6, 1.05) * s), col, false, w * 0.85)
			ci.draw_rect(Rect2(c + Vector2(-0.3, -0.72) * s, Vector2(0.6, 0.3) * s), col)
			ci.draw_arc(c + Vector2(0, 0.1) * s, 0.28 * s, 0, TAU, 18, col, w * 0.85, true)
		"light":
			ci.draw_arc(c + Vector2(-0.25, 0) * s, 0.55 * s, -PI * 0.5, PI * 0.5, 14, col, w * 0.9, true)
			ci.draw_line(c + Vector2(-0.25, -0.55) * s, c + Vector2(-0.25, 0.55) * s, col, w * 0.9, true)
			for y: float in [-0.4, 0.0, 0.4]:
				ci.draw_line(c + Vector2(0.48, y) * s, c + Vector2(0.95, y + 0.12) * s, col, w * 0.75, true)
		"horn":
			ci.draw_colored_polygon(_p(c, s, [Vector2(-0.75, -0.2), Vector2(-0.35, -0.2), Vector2(0.15, -0.62), Vector2(0.15, 0.62), Vector2(-0.35, 0.2), Vector2(-0.75, 0.2)]), col)
			ci.draw_arc(c + Vector2(0.2, 0) * s, 0.35 * s, -0.9, 0.9, 10, col, w * 0.75, true)
			ci.draw_arc(c + Vector2(0.2, 0) * s, 0.68 * s, -0.9, 0.9, 12, col, w * 0.75, true)
		"left", "right":
			var k := -1.0 if id == "left" else 1.0
			ci.draw_colored_polygon(_p(c, s, [Vector2(-0.45 * k, -0.7), Vector2(0.7 * k, 0.0), Vector2(-0.45 * k, 0.7)]), col)
		"up", "down":
			var k := -1.0 if id == "up" else 1.0
			ci.draw_colored_polygon(_p(c, s, [Vector2(-0.7, -0.4 * k), Vector2(0.0, 0.7 * k), Vector2(0.7, -0.4 * k)]), col)
		"gas", "brake":
			var h := 0.85 if id == "gas" else 0.55
			var bw := 0.42 if id == "gas" else 0.72
			ci.draw_colored_polygon(_p(c, s, [Vector2(-bw * 0.85, -h), Vector2(bw * 0.85, -h), Vector2(bw, h), Vector2(-bw, h)]), col)
			var n := 4 if id == "gas" else 3
			for i in n:
				var y := lerpf(-h * 0.65, h * 0.65, float(i) / (n - 1))
				ci.draw_line(c + Vector2(-bw * 0.62, y) * s, c + Vector2(bw * 0.62, y) * s, dark, w * 0.7)
		"hand_brake":
			ci.draw_arc(c, 0.62 * s, 0, TAU, 26, col, w * 0.8, true)
			ci.draw_line(c + Vector2(0, -0.32) * s, c + Vector2(0, 0.08) * s, col, w, true)
			ci.draw_circle(c + Vector2(0, 0.32) * s, 0.1 * s, col)
			ci.draw_arc(c, 0.92 * s, -0.7, 0.7, 10, col, w * 0.7, true)
			ci.draw_arc(c, 0.92 * s, PI - 0.7, PI + 0.7, 10, col, w * 0.7, true)
		"back":              # the reverse gear, by the letter every gearbox has
			var fs := int(s * 1.75)
			var fw := UIStyle.title_font.get_string_size("R", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_string(UIStyle.title_font, c + Vector2(-fw * 0.5, s * 0.42), "R", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			ci.draw_colored_polygon(_p(c, s, [Vector2(-0.42, 0.72), Vector2(0.42, 0.72), Vector2(0.0, 1.22)]), col)
		"roll_l", "roll_r":
			var k := -1.0 if id == "roll_l" else 1.0
			var a0 := -PI * 0.5 - 1.1 * k
			var a1 := -PI * 0.5 + 0.95 * k
			ci.draw_arc(c + Vector2(0, 0.25) * s, 0.7 * s, a0, a1, 16, col, w, true)
			var e := c + Vector2(0, 0.25) * s + Vector2.from_angle(a1) * 0.7 * s
			var t := Vector2.from_angle(a1 + PI * 0.5 * k) * s
			var nrm := Vector2(-t.y, t.x)
			ci.draw_colored_polygon(PackedVector2Array([e + t * 0.42, e + nrm * 0.33, e - nrm * 0.33]), col)
		"lean_b", "lean_f":
			var k := 1.0 if id == "lean_b" else -1.0
			ci.draw_arc(c + Vector2(-0.45 * k, 0.5) * s, 0.27 * s, 0, TAU, 14, col, w * 0.75, true)
			ci.draw_arc(c + Vector2(0.35 * k, -0.1) * s, 0.27 * s, 0, TAU, 14, col, w * 0.75, true)
			ci.draw_line(c + Vector2(-0.45 * k, 0.5) * s, c + Vector2(0.35 * k, -0.1) * s, col, w, true)
			ci.draw_polyline(_p(c, s, [Vector2(-0.05 * k, -0.5), Vector2(0.3 * k, -0.85), Vector2(0.72 * k, -0.7)]), col, w * 0.75, true)
		"look_back":
			ci.draw_arc(c, 0.62 * s, PI * 0.15, PI * 1.6, 20, col, w, true)
			var e2 := c + Vector2.from_angle(PI * 0.15) * 0.62 * s
			ci.draw_colored_polygon(PackedVector2Array([e2 + Vector2(-0.35, 0.05) * s, e2 + Vector2(0.3, 0.12) * s, e2 + Vector2(0.05, -0.42) * s]), col)
		"radio":
			ci.draw_circle(c + Vector2(-0.35, 0.55) * s, 0.24 * s, col)
			ci.draw_circle(c + Vector2(0.45, 0.38) * s, 0.24 * s, col)
			ci.draw_polyline(_p(c, s, [Vector2(-0.14, 0.55), Vector2(-0.14, -0.62), Vector2(0.66, -0.8), Vector2(0.66, 0.38)]), col, w, true)
		"gear":
			ci.draw_line(c + Vector2(0, -0.8) * s, c + Vector2(0, 0.15) * s, col, w * 1.1, true)
			ci.draw_line(c + Vector2(-0.5, -0.8) * s, c + Vector2(0.5, -0.8) * s, col, w, true)
			ci.draw_circle(c + Vector2(-0.34, 0.45) * s, 0.3 * s, col)
			ci.draw_circle(c + Vector2(0.34, 0.45) * s, 0.3 * s, col)
		"flaps":
			ci.draw_line(c + Vector2(-0.85, -0.3) * s, c + Vector2(0.15, -0.2) * s, col, w * 1.7, true)
			ci.draw_line(c + Vector2(0.28, -0.1) * s, c + Vector2(0.8, 0.45) * s, col, w * 1.3, true)
		"pause":
			ci.draw_rect(Rect2(c + Vector2(-0.45, -0.6) * s, Vector2(0.3, 1.2) * s), col)
			ci.draw_rect(Rect2(c + Vector2(0.15, -0.6) * s, Vector2(0.3, 1.2) * s), col)
		"phone":
			ci.draw_rect(Rect2(c + Vector2(-0.42, -0.8) * s, Vector2(0.84, 1.6) * s), col, false, w * 0.9)
			ci.draw_line(c + Vector2(-0.12, 0.58) * s, c + Vector2(0.12, 0.58) * s, col, w * 0.8)
		"map":
			ci.draw_polyline(_p(c, s, [Vector2(-0.8, -0.5), Vector2(-0.27, -0.7), Vector2(0.27, -0.5), Vector2(0.8, -0.7), Vector2(0.8, 0.5), Vector2(0.27, 0.7), Vector2(-0.27, 0.5),
				Vector2(-0.8, 0.7), Vector2(-0.8, -0.5)]), col, w * 0.75, true)
			ci.draw_line(c + Vector2(-0.27, -0.7) * s, c + Vector2(-0.27, 0.5) * s, col, w * 0.6)
			ci.draw_line(c + Vector2(0.27, -0.5) * s, c + Vector2(0.27, 0.7) * s, col, w * 0.6)
		"more":
			for k in 3:
				ci.draw_circle(c + Vector2(-0.55 + k * 0.55, 0) * s, 0.17 * s, col)
		"eye":
			ci.draw_polyline(_p(c, s, [Vector2(-0.9, 0), Vector2(-0.45, -0.42), Vector2(0, -0.55), Vector2(0.45, -0.42), Vector2(0.9, 0), Vector2(0.45, 0.42), Vector2(0, 0.55),
				Vector2(-0.45, 0.42), Vector2(-0.9, 0)]), col, w * 0.8, true)
			ci.draw_circle(c, 0.25 * s, col)
		"save":
			ci.draw_rect(Rect2(c + Vector2(-0.65, -0.65) * s, Vector2(1.3, 1.3) * s), col, false, w * 0.9)
			ci.draw_rect(Rect2(c + Vector2(-0.32, 0.05) * s, Vector2(0.64, 0.6) * s), col)
			ci.draw_rect(Rect2(c + Vector2(-0.3, -0.6) * s, Vector2(0.6, 0.32) * s), col)
		"chat":
			ci.draw_rect(Rect2(c + Vector2(-0.8, -0.65) * s, Vector2(1.6, 1.0) * s), col, false, w * 0.85)
			ci.draw_colored_polygon(_p(c, s, [Vector2(-0.4, 0.35), Vector2(0.05, 0.35), Vector2(-0.45, 0.85)]), col)
		"group":
			for k: float in [-0.42, 0.42]:
				ci.draw_circle(c + Vector2(k, -0.35) * s, 0.24 * s, col)
				ci.draw_arc(c + Vector2(k, 0.62) * s, 0.4 * s, PI, TAU, 12, col, w * 1.3, true)
		"stop":
			ci.draw_line(c + Vector2(-0.5, -0.5) * s, c + Vector2(0.5, 0.5) * s, col, w * 1.2, true)
			ci.draw_line(c + Vector2(-0.5, 0.5) * s, c + Vector2(0.5, -0.5) * s, col, w * 1.2, true)
		"route":
			ci.draw_circle(c + Vector2(0, -0.3) * s, 0.42 * s, col)
			ci.draw_colored_polygon(_p(c, s, [Vector2(-0.38, -0.12), Vector2(0.38, -0.12), Vector2(0, 0.8)]), col)
			ci.draw_line(c + Vector2(-0.8, -0.75) * s, c + Vector2(0.8, 0.8) * s, dark, w * 1.1, true)
		"bomb":
			ci.draw_circle(c + Vector2(-0.1, 0.2) * s, 0.52 * s, col)
			ci.draw_polyline(_p(c, s, [Vector2(0.2, -0.2), Vector2(0.45, -0.55), Vector2(0.8, -0.6)]), col, w * 0.9, true)
		"skip":
			ci.draw_colored_polygon(_p(c, s, [Vector2(-0.7, -0.55), Vector2(0.0, 0.0), Vector2(-0.7, 0.55)]), col)
			ci.draw_colored_polygon(_p(c, s, [Vector2(-0.05, -0.55), Vector2(0.65, 0.0), Vector2(-0.05, 0.55)]), col)
		"walk":
			ci.draw_circle(c + Vector2(0.05, -0.72) * s, 0.2 * s, col)
			ci.draw_line(c + Vector2(0.03, -0.45) * s, c + Vector2(0.0, 0.15) * s, col, w * 1.15, true)
			ci.draw_line(c + Vector2(0.0, 0.15) * s, c + Vector2(0.3, 0.85) * s, col, w * 1.1, true)
			ci.draw_line(c + Vector2(0.0, 0.15) * s, c + Vector2(-0.3, 0.85) * s, col, w * 1.1, true)
