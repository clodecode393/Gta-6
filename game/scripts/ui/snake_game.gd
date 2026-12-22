class_name SnakeGame
extends Control
## The little game on the phone (and on the arcade machine): arrows / WASD, eat, don't bite yourself.

const N := 15
var cells: Array[Vector2i] = []
var dir := Vector2i(1, 0)
var turns: Array[Vector2i] = []
var food := Vector2i(10, 7)
var score := 0
var over := false
var _t := 0.0

func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	restart()

func restart() -> void:
	cells = [Vector2i(5, 7), Vector2i(4, 7), Vector2i(3, 7)]
	dir = Vector2i(1, 0)
	turns.clear()
	score = 0
	over = false
	_place_food()
	queue_redraw()

func _place_food() -> void:
	for k in 200:
		food = Vector2i(randi() % N, randi() % N)
		if not food in cells:
			return

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.is_pressed():
		return
	var key := (event as InputEventKey).physical_keycode
	var d := Vector2i.ZERO
	match key:
		KEY_UP, KEY_W: d = Vector2i(0, -1)
		KEY_DOWN, KEY_S: d = Vector2i(0, 1)
		KEY_LEFT, KEY_A: d = Vector2i(-1, 0)
		KEY_RIGHT, KEY_D: d = Vector2i(1, 0)
		KEY_ENTER, KEY_SPACE, KEY_E:
			if over:
				restart()
			get_viewport().set_input_as_handled()
			return
	if d != Vector2i.ZERO:
		get_viewport().set_input_as_handled()
		turn(d)

func turn(d: Vector2i) -> void:
	var last := dir if turns.is_empty() else turns.back()
	if d != last and d != -last and turns.size() < 3:
		turns.append(d)

func _process(delta: float) -> void:
	if over or not is_visible_in_tree():
		return
	_t += delta
	if _t < maxf(0.075, 0.17 - score * 0.003):
		return
	_t = 0.0
	step()

func step() -> void:
	if not turns.is_empty():
		dir = turns.pop_front()
	var h := cells[0] + dir
	if h.x < 0 or h.y < 0 or h.x >= N or h.y >= N or h in cells.slice(0, cells.size() - 1):
		over = true
		Audio.play("ui_error", -8.0)
		if Progress.record("snake", score):
			PhoneData.note("fun", "Новый рекорд в «Змейке»: %d" % score, true)
		queue_redraw()
		return
	cells.push_front(h)
	if h == food:
		score += 1
		Audio.play("beep_high", -14.0)
		_place_food()
	else:
		cells.pop_back()
	queue_redraw()

func _draw() -> void:
	var s := minf(size.x, size.y - 60.0) / N
	var o := Vector2((size.x - s * N) * 0.5, 0)
	draw_rect(Rect2(o, Vector2(s, s) * N), Color(0.09, 0.14, 0.1))
	draw_circle(o + (Vector2(food) + Vector2(0.5, 0.5)) * s, s * 0.4, Color(1.0, 0.35, 0.3))
	for i in cells.size():
		draw_rect(Rect2(o + Vector2(cells[i]) * s + Vector2(1, 1), Vector2(s - 2, s - 2)), Color(0.55, 1.0, 0.5) if i == 0 else Color(0.3, 0.8, 0.35))
	var f: Font = UIStyle.body_font if UIStyle.body_font else get_theme_default_font()
	draw_string(f, Vector2(4, s * N + 26), Lang.t("Очки: %d     Рекорд: %d" % [score, Progress.best("snake")]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	draw_string(f, Vector2(4, s * N + 50), Lang.t("Enter — заново" if over else "Стрелки или WASD"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.75, 0.7))
