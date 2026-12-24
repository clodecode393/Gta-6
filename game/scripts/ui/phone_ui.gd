class_name PhoneUI
extends Control
## The smartphone on the screen: a frame with a status bar, a home screen with app icons and badges, and a stack
## of pages. Mouse, or keyboard: arrows / W S - choose, Enter / E - press, Backspace / Esc - back, Tab - close.
## Communication (contacts, calls, messages, notifications, map) is here; everything else in PhoneApps.

const W := 400.0
const H := 660.0
const APPS := [
	# id, name, symbol, colour
	["contacts", "Контакты", "call", Color(0.25, 0.8, 0.4)], ["messages", "Сообщения", "msg", Color(0.3, 0.6, 1.0)],
	["map", "Карта", "pin", Color(0.95, 0.4, 0.35)], ["bank", "Банк", "dollar", Color(0.15, 0.65, 0.45)],
	["jobs", "Работа", "briefcase", Color(0.45, 0.6, 0.85)], ["cars", "Авто", "car", Color(0.9, 0.55, 0.2)],
	["firm", "Империя", "crown", Color(0.85, 0.62, 0.15)], ["empire", "Автоимперия", "badge", Color(0.85, 0.2, 0.3)], ["race", "Автоспорт", "flag", Color(0.95, 0.5, 0.1)], ["estate", "Жильё", "house", Color(0.6, 0.45, 0.85)], ["biz", "Бизнес", "tower", Color(0.75, 0.5, 0.95)], ["air", "Авиабилеты", "plane", Color(0.25, 0.6, 0.95)],
	["progress", "Развитие", "star", Color(0.95, 0.75, 0.2)], ["city", "Город", "police", Color(0.35, 0.5, 0.9)],
	["fun", "Отдых", "ball", Color(0.95, 0.45, 0.65)], ["news", "Новости", "news", Color(0.55, 0.65, 0.7)],
	["trips", "Поездки", "car", Color(0.2, 0.6, 0.9)], ["camera", "Камера", "ring", Color(0.75, 0.35, 0.8)],
	["notes", "Уведомления", "bell", Color(0.9, 0.35, 0.45)], ["snake", "Змейка", "snake", Color(0.35, 0.75, 0.3)],
	["stats", "Статистика", "chart", Color(0.3, 0.7, 0.75)], ["settings", "Настройки", "gear", Color(0.5, 0.52, 0.58)],
	["save", "Сохранить", "save", Color(0.4, 0.45, 0.95)],
]

var world: GameWorld
var hud: HUD
var apps: PhoneApps
var stack: Array = []           # [{title, build, scroll}]
var frame: PanelContainer
var bar_l: Label
var bar_r: Label
var title_l: Label
var back_b: Button
var head: HBoxContainer
var scroll: ScrollContainer
var body: VBoxContainer
var toast_l: Label
var _toast_t := 0.0
var _t := 0.0
var _call := {}                 # {who, text, opts}
var ringing_sound := 0.0
var page_id := 0                # grows with every page: a late timer knows whether its page is still there

func setup(w: GameWorld, h: HUD) -> void:
	world = w
	hud = h
	apps = PhoneApps.new()
	apps.ui = self
	apps.world = w
	theme = UIStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)     # (it is in the tree already)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame = PanelContainer.new()
	frame.anchor_left = 1.0
	frame.anchor_right = 1.0
	frame.anchor_top = 1.0
	frame.anchor_bottom = 1.0
	frame.offset_left = -W - 26.0
	frame.offset_right = -26.0
	frame.offset_top = -H - 22.0
	frame.offset_bottom = -22.0
	if Device.mobile():
		var room := get_viewport_rect().size
		frame.offset_bottom = -2.0
		frame.offset_top = -minf(H + 60.0, Device.safe().size.y - 4.0) - 2.0
		if Device.portrait():
			frame.offset_left = -minf(W * 1.4, Device.safe().size.x - 8.0) - (Device.safe().size.x - minf(W * 1.4, Device.safe().size.x - 8.0)) * 0.5
			frame.offset_right = frame.offset_left + minf(W * 1.4, Device.safe().size.x - 8.0)
			frame.offset_top = -minf(room.y * 0.72, 1000.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.06, 0.085, 1.0)
	sb.border_color = Color(0.2, 0.21, 0.25)
	sb.set_border_width_all(7)
	sb.set_corner_radius_all(34)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 14
	frame.add_theme_stylebox_override("panel", sb)
	add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	frame.add_child(v)
	var st := HBoxContainer.new()
	v.add_child(st)
	bar_l = UIStyle.label("", 15, Color(0.85, 0.87, 0.92))
	bar_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st.add_child(bar_l)
	bar_r = UIStyle.label("", 15, Color(0.85, 0.87, 0.92))
	st.add_child(bar_r)
	head = HBoxContainer.new()
	v.add_child(head)
	back_b = _flat_button("◂", 24)
	back_b.pressed.connect(back)
	head.add_child(back_b)
	title_l = UIStyle.label("", 23, Color.WHITE, true)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_l.clip_text = true
	head.add_child(title_l)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	v.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	scroll.add_child(body)
	toast_l = UIStyle.label("", 16, Color(1, 1, 1))
	toast_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_l.visible = false
	v.add_child(toast_l)
	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 26)
	v.add_child(nav)
	for n in [["◂ Назад", back], ["● Домой", home], ["✕ Закрыть", close]]:
		var b := _flat_button(String(n[0]), 15)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(n[1])
		nav.add_child(b)
	_status()

func _flat_button(text: String, size_px: int) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.add_theme_font_size_override("font_size", size_px)
	return b

func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_status()
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			toast_l.visible = false

func _status() -> void:
	bar_l.text = "%s   день %d" % [Game.time_string(), Game.day]
	bar_r.text = "%s   %s" % [("не беспокоить  " if bool(PhoneData.st()["dnd"]) else "") + ("5G" if world.interactions.inside == null else "4G"), "$" + Life.fmt(Bank.balance())]

# ------------------------------------------------------------------ input
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey or event is InputEventJoypadButton):
		return
	if not event.is_pressed():
		return
	var key := (event as InputEventKey).physical_keycode if event is InputEventKey else KEY_NONE
	if event.is_action_pressed("phone") and not event is InputEventJoypadButton:      # (up on the cross goes up in the list)
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("pause") or key == KEY_BACKSPACE:
		get_viewport().set_input_as_handled()
		if stack.size() > 1:
			back()
		else:
			close()
	elif body.get_child_count() > 0 and body.get_child(0) is SnakeGame:
		return      # the game reads the arrows itself
	elif event.is_action_pressed("move_forward") or event.is_action_pressed("move_back"):
		get_viewport().set_input_as_handled()
		_move_focus(event.is_action_pressed("move_back"))
	elif event.is_action_pressed("interact"):
		var f := get_viewport().gui_get_focus_owner()
		if f is Button and is_ancestor_of(f):
			get_viewport().set_input_as_handled()
			(f as Button).pressed.emit()

func _move_focus(down: bool) -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f == null or not is_ancestor_of(f):
		_focus_first()
		return
	var n := f.find_valid_focus_neighbor(SIDE_BOTTOM if down else SIDE_TOP)
	if n != null and is_ancestor_of(n):
		n.grab_focus()

func _focus_first() -> void:
	for b in body.find_children("*", "Button", true, false):
		if not (b as Button).disabled and (b as Button).focus_mode == Control.FOCUS_ALL and not b.is_queued_for_deletion():
			(b as Button).grab_focus()
			return

# ------------------------------------------------------------------ pages
func close() -> void:
	hud._close_overlay()

func home() -> void:
	stack.clear()
	push("", _home)

func push(title: String, build: Callable) -> void:
	if not stack.is_empty():
		stack.back()["scroll"] = scroll.scroll_vertical
	stack.append({"title": title, "build": build, "scroll": 0})
	_show()

func back() -> void:
	if stack.size() <= 1:
		if stack.is_empty() or stack[0]["title"] != "":
			home()
		else:
			close()
		return
	stack.pop_back()
	_show()

## builds the page again (after something on it has changed), at the same place
func refresh() -> void:
	if stack.is_empty():
		return
	stack.back()["scroll"] = scroll.scroll_vertical
	_show()

func _show() -> void:
	page_id += 1
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var p: Dictionary = stack.back()
	title_l.text = String(p["title"])
	head.visible = String(p["title"]) != ""
	(p["build"] as Callable).call()
	_focus_first()
	var to := int(p["scroll"])
	var id := page_id
	await get_tree().process_frame
	if is_instance_valid(self) and id == page_id:
		scroll.scroll_vertical = to

func open_app(id: String) -> void:
	Audio.play("ui_click", -8.0)
	match id:
		"contacts": push("Контакты", _contacts)
		"messages": push("Сообщения", _messages)
		"map": push("Карта", _map)
		"notes": push("Уведомления", _notes)
		"settings": push("Настройки", _settings)
		"snake": push("Змейка", _snake)
		"save":
			hud.open_save_menu()
		_:
			apps.open(id)

func toast(text: String, ok := true) -> void:
	toast_l.text = text
	toast_l.add_theme_color_override("font_color", Color(0.6, 1.0, 0.65) if ok else Color(1.0, 0.55, 0.5))
	toast_l.visible = true
	_toast_t = 4.0
	Audio.play("cash" if ok else "ui_error", -8.0)

## runs an action that returns "" or an error text, says how it went and shows the page again
func act(err: String, ok_text: String) -> void:
	toast(err if err != "" else ok_text, err == "")
	refresh()

# ------------------------------------------------------------------ building blocks
func info(text: String, size_px := 17, col := Color(0.85, 0.87, 0.92)) -> Label:
	var l := UIStyle.label(text, size_px, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(l)
	return l

func section(text: String) -> void:
	info(text.to_upper(), 14, UIStyle.ACCENT2)

static func card_style(col: Color, focus := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(11)
	s.content_margin_left = 13
	s.content_margin_right = 13
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	if focus:
		s.border_color = Color(1, 1, 1, 0.85)
		s.set_border_width_all(2)
	return s

## a line of a list: big text, small text under it, something on the right
func row(text: String, sub: String, cb: Callable, right := "", col := Color(0.12, 0.13, 0.18), enabled := true) -> Button:
	var b := Button.new()
	b.disabled = not enabled
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_stylebox_override("normal", card_style(col))
	b.add_theme_stylebox_override("hover", card_style(col.lightened(0.14)))
	b.add_theme_stylebox_override("pressed", card_style(col.darkened(0.2)))
	b.add_theme_stylebox_override("focus", card_style(Color(0, 0, 0, 0), true))
	b.add_theme_stylebox_override("disabled", card_style(col.darkened(0.25)))
	body.add_child(b)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 13
	hb.offset_right = -13
	hb.offset_top = 6
	hb.offset_bottom = -6
	b.add_child(hb)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	hb.add_child(vb)
	var tcol := Color.WHITE if enabled else Color(0.55, 0.56, 0.6)
	var width := W - 90.0 - (92.0 if right != "" else 0.0)
	var l := UIStyle.label(text, 18, tcol)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(l)
	var hgt := _text_height(text, 18, width)
	if sub != "":
		var s := UIStyle.label(sub, 14, Color(0.66, 0.69, 0.77))
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size.x = width
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(s)
		hgt += _text_height(sub, 14, width)
	if right != "":
		var r := UIStyle.label(right, 16, UIStyle.MONEY if right.begins_with("$") or right.begins_with("+") else Color(0.85, 0.87, 0.93))
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(r)
	b.custom_minimum_size.y = maxf(hgt + 15.0, 44.0)
	b.pressed.connect(func() -> void:
		Audio.play("ui_click", -8.0)
		cb.call())
	return b

func _text_height(text: String, size_px: int, width: float) -> float:
	var f: Font = UIStyle.body_font
	return f.get_multiline_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, width, size_px).y      # (the translation: it may be longer, its letters taller)

func button(text: String, cb: Callable, col := Color(0.2, 0.45, 0.85), enabled := true) -> Button:
	return row(text, "", cb, "", col if enabled else Color(0.2, 0.21, 0.25), enabled)

func gauge(text: String, value: float, top: float, col: Color, right := "") -> void:
	var h := HBoxContainer.new()
	body.add_child(h)
	var l := UIStyle.label(text, 15, Color(0.8, 0.83, 0.9))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	if right != "":
		h.add_child(UIStyle.label(right, 15, Color(0.8, 0.83, 0.9)))
	var b := UIStyle.bar(col, 10, 9)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.max_value = maxf(top, 0.001)
	b.value = value
	body.add_child(b)

## a sum chosen with a slider; the button does it. fn(sum) -> String error text or ""
func amount(label: String, top: int, step: int, start: int, button_text: String, fn: Callable, ok_text: String, low := 0) -> void:
	if top <= low:
		return
	var l := UIStyle.label("", 17)
	body.add_child(l)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = top
	s.step = step
	s.value = clampi(start, low, top)
	s.custom_minimum_size = Vector2(0, 26)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(s)
	var show_v := func(v: float) -> void: l.text = "%s: $%s" % [label, Life.fmt(int(v))]
	show_v.call(s.value)
	s.value_changed.connect(show_v)
	button(button_text, func() -> void: act(String(fn.call(int(s.value))), ok_text))

# ------------------------------------------------------------------ home screen
class AppIcon extends Button:
	var symbol := ""
	var col := Color.WHITE
	var badge := 0
	func _draw() -> void:
		var s := 58.0
		var o := Vector2((size.x - s) * 0.5, 2.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = col if not (is_hovered() or has_focus()) else col.lightened(0.22)
		sb.set_corner_radius_all(15)
		if has_focus() or is_hovered():
			sb.border_color = Color.WHITE
			sb.set_border_width_all(2)
		draw_style_box(sb, Rect2(o, Vector2(s, s)))
		PhoneUI.draw_app_symbol(self, symbol, o + Vector2(s, s) * 0.5, 17.0, Color(1, 1, 1), col)
		if badge > 0:
			draw_circle(o + Vector2(s - 5.0, 6.0), 11.0, Color(0.95, 0.2, 0.25))
			var f := UIStyle.body_font
			var t := str(mini(badge, 99))
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(f, o + Vector2(s - 5.0 - w * 0.5, 11.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

static func draw_app_symbol(ci: CanvasItem, kind: String, p: Vector2, s: float, c: Color, bg: Color) -> void:
	match kind:
		"call":
			ci.draw_arc(p + Vector2(0.55, -0.55) * s, 1.25 * s, PI * 0.5, PI, 12, c, 0.34 * s)
			ci.draw_circle(p + Vector2(-0.72, -0.62) * s, 0.36 * s, c)
			ci.draw_circle(p + Vector2(0.62, 0.72) * s, 0.36 * s, c)
		"ring":
			ci.draw_rect(Rect2(p + Vector2(-1.0, -0.6) * s, Vector2(2.0, 1.4) * s), c)
			ci.draw_rect(Rect2(p + Vector2(-0.4, -0.95) * s, Vector2(0.8, 0.4) * s), c)
			ci.draw_circle(p + Vector2(0, 0.1) * s, 0.5 * s, bg)
			ci.draw_circle(p + Vector2(0, 0.1) * s, 0.28 * s, c)
		"msg":
			ci.draw_rect(Rect2(p + Vector2(-0.95, -0.75) * s, Vector2(1.9, 1.2) * s), c)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-0.6, 0.4) * s, p + Vector2(0.0, 0.4) * s, p + Vector2(-0.6, 0.95) * s]), c)
			for x: float in [-0.5, 0.0, 0.5]:
				ci.draw_circle(p + Vector2(x, -0.15) * s, 0.13 * s, bg)
		"pin":
			ci.draw_circle(p + Vector2(0, -0.3) * s, 0.62 * s, c)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-0.55, -0.02) * s, p + Vector2(0.55, -0.02) * s, p + Vector2(0, 1.0) * s]), c)
			ci.draw_circle(p + Vector2(0, -0.3) * s, 0.26 * s, bg)
		"dollar", "@":
			var f := UIStyle.title_font
			var sz := int(s * 2.0)
			var w := f.get_string_size("$", HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			ci.draw_string(f, p + Vector2(-w * 0.5, s * 0.72), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)
		"star":
			var pts := PackedVector2Array()
			for k in 10:
				var a := -PI * 0.5 + k * PI / 5.0
				pts.append(p + Vector2(cos(a), sin(a)) * s * (1.0 if k % 2 == 0 else 0.44))
			ci.draw_colored_polygon(pts, c)
		"ball":
			ci.draw_circle(p, 0.9 * s, c)
			ci.draw_line(p + Vector2(-0.9, 0) * s, p + Vector2(0.9, 0) * s, bg, 0.13 * s)
			ci.draw_line(p + Vector2(0, -0.9) * s, p + Vector2(0, 0.9) * s, bg, 0.13 * s)
			ci.draw_arc(p + Vector2(-1.15, 0) * s, 0.85 * s, -0.9, 0.9, 10, bg, 0.13 * s)
			ci.draw_arc(p + Vector2(1.15, 0) * s, 0.85 * s, PI - 0.9, PI + 0.9, 10, bg, 0.13 * s)
		"news":
			ci.draw_rect(Rect2(p + Vector2(-0.9, -0.85) * s, Vector2(1.8, 1.7) * s), c)
			ci.draw_rect(Rect2(p + Vector2(-0.68, -0.62) * s, Vector2(0.62, 0.6) * s), bg)
			for k in 3:
				ci.draw_rect(Rect2(p + Vector2(0.08, -0.62 + k * 0.25) * s, Vector2(0.62, 0.11) * s), bg)
			for k in 3:
				ci.draw_rect(Rect2(p + Vector2(-0.68, 0.16 + k * 0.22) * s, Vector2(1.38, 0.1) * s), bg)
		"bell":
			ci.draw_circle(p + Vector2(0, -0.25) * s, 0.58 * s, c)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-0.58, -0.25) * s, p + Vector2(0.58, -0.25) * s, p + Vector2(0.88, 0.55) * s, p + Vector2(-0.88, 0.55) * s]), c)
			ci.draw_circle(p + Vector2(0, 0.74) * s, 0.2 * s, c)
		"snake":
			ci.draw_polyline(PackedVector2Array([p + Vector2(-0.85, 0.7) * s, p + Vector2(0.55, 0.7) * s, p + Vector2(0.55, 0.05) * s, p + Vector2(-0.55, 0.05) * s, p + Vector2(-0.55, -0.6) * s, p + Vector2(0.5, -0.6) * s]), c, 0.36 * s)
			ci.draw_circle(p + Vector2(0.62, -0.6) * s, 0.28 * s, c)
		"chart":
			for k in 4:
				var hh: float = [0.6, 1.1, 0.8, 1.7][k]
				ci.draw_rect(Rect2(p + Vector2(-0.9 + k * 0.48, 0.85 - hh) * s, Vector2(0.34, hh) * s), c)
		"gear":
			for k in 8:
				var a2 := k * PI / 4.0
				ci.draw_line(p, p + Vector2(cos(a2), sin(a2)) * s, c, 0.34 * s)
			ci.draw_circle(p, 0.68 * s, c)
			ci.draw_circle(p, 0.3 * s, bg)
		"crown":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-0.9, -0.55) * s, p + Vector2(-0.42, 0.02) * s, p + Vector2(0, -0.85) * s, p + Vector2(0.42, 0.02) * s, p + Vector2(0.9, -0.55) * s, p + Vector2(0.72, 0.75) * s, p + Vector2(-0.72, 0.75) * s]), c)
			ci.draw_rect(Rect2(p + Vector2(-0.6, 0.38) * s, Vector2(1.2, 0.14) * s), bg)
		"badge":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-0.8, -0.85) * s, p + Vector2(0.8, -0.85) * s, p + Vector2(0.8, 0.15) * s, p + Vector2(0, 1.0) * s, p + Vector2(-0.8, 0.15) * s]), c)
			ci.draw_circle(p + Vector2(0, -0.16) * s, 0.5 * s, bg)
			ci.draw_circle(p + Vector2(0, -0.16) * s, 0.3 * s, c)
			ci.draw_circle(p + Vector2(0, -0.16) * s, 0.12 * s, bg)
		"save":
			ci.draw_rect(Rect2(p + Vector2(-0.85, -0.85) * s, Vector2(1.7, 1.7) * s), c)
			ci.draw_rect(Rect2(p + Vector2(-0.45, -0.85) * s, Vector2(0.9, 0.6) * s), bg)
			ci.draw_rect(Rect2(p + Vector2(-0.55, 0.05) * s, Vector2(1.1, 0.8) * s), bg)
		_:
			Minimap.draw_symbol(ci, kind, p, s, c, bg)

func _badge(id: String) -> int:
	match id:
		"messages": return PhoneData.unread()
		"notes": return PhoneData.new_notes()
		"city": return Law.fines().size()
		"progress": return Progress.points()
		"jobs": return (PhoneData.st()["orders"] as Array).size()
	return 0

func _home() -> void:
	var clock := UIStyle.label(Game.time_string(), 46, Color.WHITE, true)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(clock)
	var d := info("%s • %s • %s" % [["Воскресенье", "Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота"][Game.day % 7], world.sky.weather_name(),
		WorldGen.DISTRICT_NAMES[WorldGen.district_at(world.map_pos().x, world.map_pos().z)]], 15, Color(0.75, 0.79, 0.88))
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var m := info("Счёт $%s   •   наличные $%s   •   ур. %d" % [Life.fmt(Bank.balance()), Life.fmt(Game.money), Progress.level()], 15, UIStyle.MONEY)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not world.life.ringing.is_empty():
		var who := String(world.life.ringing["who"])
		row("Звонит " + PhoneData.name_of(who), "Нажмите, чтобы ответить", answer_incoming, "", Color(0.15, 0.5, 0.25))
	var g := GridContainer.new()
	g.columns = 4
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 8)
	body.add_child(g)
	for a in APPS:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		g.add_child(v)
		var ic := AppIcon.new()
		ic.flat = true
		ic.symbol = a[2]
		ic.col = a[3]
		ic.badge = _badge(String(a[0]))
		ic.custom_minimum_size = Vector2(80, 62)
		for sn in ["normal", "hover", "pressed", "focus"]:
			ic.add_theme_stylebox_override(sn, StyleBoxEmpty.new())
		ic.focus_entered.connect(ic.queue_redraw)
		ic.focus_exited.connect(ic.queue_redraw)
		ic.mouse_entered.connect(ic.queue_redraw)
		ic.mouse_exited.connect(ic.queue_redraw)
		var id: String = a[0]
		ic.pressed.connect(func() -> void: open_app(id))
		ic.set_meta("app", id)
		v.add_child(ic)
		var l := UIStyle.label(String(a[1]), 13, Color(0.88, 0.9, 0.95))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		v.add_child(l)

# ------------------------------------------------------------------ contacts and calls
func _contacts() -> void:
	button("Недавние звонки", func() -> void: push("Недавние", _recent), Color(0.16, 0.18, 0.25))
	for g in [["Друзья", ["ray", "nina"] + PhoneData.FRIENDS], ["Службы", PhoneData.ORDER.filter(func(c: String) -> bool: return PhoneData.kind_of(c) == "service")]]:
		section(String(g[0]))
		for c in g[1]:
			var who: String = c
			row(PhoneData.name_of(who), String(PhoneData.CONTACTS[who][1]) + ("  •  дружба %d%%" % PhoneData.friendship(who) if PhoneData.kind_of(who) == "friend" else ""),
				func() -> void: push(PhoneData.name_of(who), _contact.bind(who)), "", PhoneData.color_of(who).darkened(0.72))

func _contact(who: String) -> void:
	info(String(PhoneData.CONTACTS[who][1]), 16, Color(0.7, 0.74, 0.82))
	if PhoneData.kind_of(who) == "friend":
		gauge("Дружба", PhoneData.friendship(who), 100, PhoneData.color_of(who), "%d%%" % PhoneData.friendship(who))
	button("Позвонить", func() -> void: dial(who), Color(0.15, 0.55, 0.3))
	button("Написать", func() -> void: open_thread(who))
	if not (PhoneData.kind_of(who) in ["service"]):
		info("Звоните друзьям, встречайтесь с ними, помогайте — близкие друзья помогают в ответ (с дружбы 50 %).", 14, Color(0.6, 0.63, 0.7))

func _recent() -> void:
	var calls: Array = PhoneData.st()["calls"]
	if calls.is_empty():
		info("Звонков ещё не было.")
	for c in calls:
		var who := String(c["who"])
		row(PhoneData.name_of(who), {"in": "входящий", "out": "исходящий", "missed": "пропущенный"}.get(String(c["dir"]), "") + " • " + PhoneData.when_text(int(c["d"]), float(c["h"])),
			func() -> void: dial(who), "", Color(0.28, 0.12, 0.14) if String(c["dir"]) == "missed" else Color(0.12, 0.13, 0.18))

func dial(who: String) -> void:
	_call = {"who": who, "text": "Вызов…", "opts": []}
	push(PhoneData.name_of(who), _call_page)
	Audio.play("phone_beep", -8.0)
	var id := page_id
	await get_tree().create_timer(1.1).timeout
	if not is_instance_valid(self) or id != page_id:
		return
	_call_line(who, world.life.call_to(who))

## the next line of a call: text and answers, a menu of the game, an app - or the end
func _call_line(who: String, r: Dictionary) -> void:
	if r.is_empty():
		if stack.size() > 1:
			back()
		return
	if r.has("menu"):
		match String(r["menu"]):
			"mechanic": hud._phone_mechanic()
			"taxi": hud._phone_taxi()
		return
	if r.has("app"):
		stack.pop_back()
		open_app(String(r["app"]))
		return
	_call = {"who": who, "text": r["text"], "opts": r.get("opts", [["Пока!", "bye"]])}
	_show()

func _call_page() -> void:
	var who := String(_call["who"])
	var ic := CallFace.new()
	ic.col = PhoneData.color_of(who)
	ic.letter = PhoneData.name_of(who).substr(0, 1) if not PhoneData.name_of(who).begins_with("«") else PhoneData.name_of(who).substr(1, 1)
	ic.custom_minimum_size = Vector2(0, 120)
	body.add_child(ic)
	var l := info(String(_call["text"]), 20, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for o in _call["opts"]:
		var id := String(o[1])
		button(String(o[0]), func() -> void: _call_line(who, world.life.call_choice(who, id)), Color(0.55, 0.16, 0.18) if id == "bye" else Color(0.18, 0.4, 0.65))
	if (_call["opts"] as Array).is_empty():
		button("Отбой", back, Color(0.55, 0.16, 0.18))

class CallFace extends Control:
	var col := Color.WHITE
	var letter := "?"
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 48.0, col)
		var f := UIStyle.title_font
		var w := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		draw_string(f, c + Vector2(-w * 0.5, 17.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(0.08, 0.08, 0.1))

func answer_incoming() -> void:
	var r := world.life.answer_ring()
	if r.is_empty():
		return
	_call = {"who": r["who"], "text": r["text"], "opts": r["opts"]}
	push(PhoneData.name_of(String(r["who"])), _call_page)

# ------------------------------------------------------------------ messages
func _messages() -> void:
	var th: Dictionary = PhoneData.st()["threads"]
	var list := th.keys().filter(func(k: Variant) -> bool: return not (th[k] as Array).is_empty())
	list.sort_custom(func(a: Variant, b: Variant) -> bool:
		var x: Dictionary = (th[a] as Array).back()
		var y: Dictionary = (th[b] as Array).back()
		return int(x["d"]) * 24.0 + float(x["h"]) > int(y["d"]) * 24.0 + float(y["h"]))
	if list.is_empty():
		info("Сообщений пока нет.")
	for k in list:
		var who := String(k)
		var last: Dictionary = (th[k] as Array).back()
		var n := PhoneData.unread(who)
		var t := Lang.t(String(last["t"]))      # (before it is cut: half a sentence cannot be translated)
		row(PhoneData.name_of(who), ("Вы: " if bool(last["me"]) else "") + (t if t.length() < 62 else t.substr(0, 60) + "…"), func() -> void: open_thread(who),
			"● %d" % n if n > 0 else PhoneData.when_text(int(last["d"]), float(last["h"])), Color(0.14, 0.2, 0.32) if n > 0 else Color(0.12, 0.13, 0.18))

func open_thread(who: String) -> void:
	push(PhoneData.name_of(who), _thread.bind(who))

func _thread(who: String) -> void:
	PhoneData.read_thread(who)
	var th := PhoneData.thread(who)
	for m in th:
		var me := bool(m["me"])
		var mc := MarginContainer.new()
		mc.add_theme_constant_override("margin_left", 60 if me else 0)
		mc.add_theme_constant_override("margin_right", 0 if me else 40)
		body.add_child(mc)
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", card_style(Color(0.16, 0.38, 0.72) if me else Color(0.17, 0.18, 0.24)))
		mc.add_child(pc)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		pc.add_child(v)
		var l := UIStyle.label(String(m["t"]), 17)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
		v.add_child(UIStyle.label(PhoneData.when_text(int(m["d"]), float(m["h"])), 12, Color(0.65, 0.68, 0.76)))
		if m.has("opts"):
			for o in m["opts"]:
				var id := String(o[1])
				var text := String(o[0])
				button(text, func() -> void:
					world.life.reply(who, m, id, text)
					refresh()
					_to_end())
	if PhoneData.kind_of(who) == "friend":
		section("Написать")
		for q in ["Как дела?", "Может, встретимся?", "Спасибо тебе!"]:
			var text2: String = q
			button(text2, func() -> void: _write(who, text2), Color(0.16, 0.18, 0.25))
	elif PhoneData.kind_of(who) == "service":
		button("Позвонить", func() -> void: dial(who), Color(0.15, 0.55, 0.3))
	_to_end()

func _to_end() -> void:
	var id := page_id
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(self) and id == page_id:
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)

func _write(who: String, text: String) -> void:
	PhoneData.answer(who, text)
	refresh()
	await get_tree().create_timer(1.6).timeout
	if not is_instance_valid(world) or world.life == null:
		return
	if text.begins_with("Может"):
		if PhoneData.friendship(who) >= 10:
			world.life._start_meet(who)
		else:
			PhoneData.message(who, "Посмотрим…")
	else:
		var key := "write_" + who
		if int(PhoneData.st().get(key, -1)) != Game.day:
			PhoneData.st()[key] = Game.day
			PhoneData.befriend(who, 2)
		PhoneData.message(who, String(Life.CHAT[who][randi() % (Life.CHAT[who] as Array).size()]))
	if is_instance_valid(self) and not stack.is_empty() and String(stack.back()["title"]) == PhoneData.name_of(who):
		refresh()
		_to_end()

# ------------------------------------------------------------------ map
func _map() -> void:
	var m := Minimap.new()
	m.full_map = true
	m.world = world
	m.tex = hud.map_tex
	m.custom_minimum_size = Vector2(0, 250)
	m.pan = MapRenderer.world_to_map(world.map_pos())
	m.zoom = 1.6
	body.add_child(m)
	info("Колесо — масштаб, клик по значку или двойной клик — маршрут.", 13, Color(0.6, 0.63, 0.7))
	if hud.waypoint != Vector3.INF:
		row("Маршрут: " + (hud.waypoint_name if hud.waypoint_name != "" else "метка"), "%d м по прямой" % int(world.map_pos().distance_to(hud.waypoint)), func() -> void:
			hud.cancel_route()
			refresh(), "отменить", Color(0.3, 0.18, 0.4))
		button("Вызвать роботакси до метки", func() -> void:
			var er := world.streets.call_cab(hud.waypoint)
			if er == "":
				hud.close_all()
			else:
				act(er, ""), Color(0.1, 0.42, 0.45))
		button("Вызвать такси до метки", func() -> void: hud._phone_taxi(), Color(0.6, 0.48, 0.05))
	button("Большая карта", func() -> void: hud.open_map(), Color(0.16, 0.18, 0.25))
	section("Ближайшие места")
	for t in ["atm", "food", "store", "gas", "hospital", "autoshop", "dealer", "bank", "police", "metro", "clothes", "fun"]:
		if not Minimap.ICONS.has(t):
			continue
		var best := nearest_poi(t)
		if best.is_empty():
			continue
		var b := best
		row(String(Minimap.ICONS[t][2]), String(b["name"]), func() -> void:
			hud.set_waypoint(b.get("shop", b["pos"]), String(b["name"]))
			refresh(), "%d м" % int((b["pos"] as Vector3).distance_to(world.map_pos())))

func nearest_poi(type: String, pred := Callable()) -> Dictionary:
	var best := {}
	var bd := 1e12
	for p in world.gen.pois_near(world.map_pos(), type):
		if String(p["type"]) == type and (not pred.is_valid() or bool(pred.call(p))):
			var d := (p["pos"] as Vector3).distance_squared_to(world.map_pos())
			if d < bd:
				bd = d
				best = p
	return best

func go_to(pos: Vector3, name_t: String) -> void:
	hud.set_waypoint(pos, name_t)
	toast("Маршрут проложен: " + name_t)

# ------------------------------------------------------------------ notifications, settings, snake
func _notes() -> void:
	var list: Array = PhoneData.st()["notes"]
	if list.is_empty():
		info("Уведомлений нет.")
	for n in list:
		var app := String(n["app"])
		row(String(n["t"]), PhoneData.when_text(int(n["d"]), float(n["h"])), func() -> void:
			if app in ["bank", "jobs", "progress", "city", "cars", "estate", "biz", "news", "fun"]:
				open_app(app), "новое" if bool(n.get("new", false)) else "")
	PhoneData.read_notes()
	if not list.is_empty():
		button("Очистить", func() -> void:
			(PhoneData.st()["notes"] as Array).clear()
			refresh(), Color(0.3, 0.14, 0.16))

func _settings() -> void:
	var toggles := [["Не беспокоить", "Только срочные уведомления", PhoneData.st(), "dnd"], ["Сначала платить картой", "Иначе — наличными, карта, если их не хватит", Bank.st(), "card_first"],
		["Дорожные камеры и штрафы ГАИ", "Выключите, если хотите ездить как угодно", Law.st(), "cams"]]
	for t in toggles:
		var d: Dictionary = t[2]
		var k: String = t[3]
		row(String(t[0]), String(t[1]), func() -> void:
			d[k] = not bool(d[k])
			refresh(), "ВКЛ" if bool(d[k]) else "ВЫКЛ", Color(0.12, 0.26, 0.17) if bool(d[k]) else Color(0.14, 0.15, 0.2))
	apps.season_setting()

func _snake() -> void:
	var s := SnakeGame.new()
	s.custom_minimum_size = Vector2(0, 470)
	body.add_child(s)
	s.grab_focus()
