class_name MenuPanel
extends PanelContainer
## Generic keyboard/mouse list menu (shops, services, phone apps).
## items: [{text, price?, act: Callable, hover?: Callable, color?: Color, disabled?: bool}]

signal closed

var items: Array = []
var buttons: Array[Button] = []
var sel := 0
var on_close: Callable
var money_label: Label
var list: VBoxContainer
var scroll: ScrollContainer

func open(title: String, its: Array, close_cb := Callable()) -> void:
	items = its
	on_close = close_cb
	theme = UIStyle.theme()
	custom_minimum_size = Vector2(460, 0)
	var v := VBoxContainer.new()
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := UIStyle.label(title, 28, UIStyle.ACCENT, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	money_label = UIStyle.label(_funds(), 20, UIStyle.MONEY, true)
	head.add_child(money_label)
	if Device.mobile():
		var x := UIStyle.button("✕", close, 24)
		x.custom_minimum_size = Vector2(56, 44)
		x.alignment = HORIZONTAL_ALIGNMENT_CENTER
		x.focus_mode = Control.FOCUS_NONE
		head.add_child(x)
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(460, mini(its.size() * (40 if not Device.mobile() else 58) + 10, 450 if not Device.mobile() else int(get_viewport_rect().size.y) - 200))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for i in its.size():
		var it: Dictionary = its[i]
		var txt := String(it["text"])
		if it.has("price") and int(it["price"]) > 0:
			txt += "   —   $%d" % int(it["price"])
		var b := Button.new()
		b.text = txt
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 19)
		b.disabled = bool(it.get("disabled", false))
		if Device.mobile():
			b.custom_minimum_size.y = 52
		if it.has("color"):
			var sw := StyleBoxFlat.new()
			sw.bg_color = it["color"]
			var icon := Panel.new()
			icon.custom_minimum_size = Vector2(18, 18)
			icon.add_theme_stylebox_override("panel", sw)
			icon.position = Vector2(400, 9)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(icon)
		var idx := i
		b.pressed.connect(func() -> void: _activate(idx))
		b.mouse_entered.connect(func() -> void: _select(idx))
		list.add_child(b)
		buttons.append(b)
	var hint := UIStyle.label("↑↓ выбор   Enter/E купить   Esc закрыть", 15, Color(0.7, 0.7, 0.75))
	v.add_child(hint)
	hint.visible = not Device.mobile()
	Game.money_changed.connect(_on_money)
	Game.bank_changed.connect(_on_money)
	var first := 0
	while first < its.size() - 1 and bool((its[first] as Dictionary).get("disabled", false)):
		first += 1
	_select(first)

func _on_money(_m: int, _d: int) -> void:
	if is_instance_valid(money_label):
		money_label.text = _funds()

## cash and what is on the card
func _funds() -> String:
	return "$%s" % Life.fmt(Game.money) + ("  +  $%s" % Life.fmt(Bank.balance()) if Bank.card_ok() and Bank.balance() > 0 else "")

func _select(i: int) -> void:
	if buttons.is_empty():
		return
	sel = clampi(i, 0, buttons.size() - 1)
	buttons[sel].grab_focus()
	if scroll:
		scroll.ensure_control_visible(buttons[sel])
	var it: Dictionary = items[sel]
	if it.has("hover"):
		(it["hover"] as Callable).call()

func _activate(i: int) -> void:
	var it: Dictionary = items[i]
	if bool(it.get("disabled", false)):
		return
	Audio.play("ui_click", -6.0)
	(it["act"] as Callable).call()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_BACKSPACE):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("move_back") or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_DOWN):
		get_viewport().set_input_as_handled()
		_select(sel + 1)
	elif event.is_action_pressed("move_forward") or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_UP):
		get_viewport().set_input_as_handled()
		_select(sel - 1)
	elif event.is_action_pressed("interact") or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode in [KEY_ENTER, KEY_KP_ENTER]):
		get_viewport().set_input_as_handled()
		_activate(sel)

func close() -> void:
	if on_close.is_valid():
		on_close.call()
	if Game.money_changed.is_connected(_on_money):
		Game.money_changed.disconnect(_on_money)
		Game.bank_changed.disconnect(_on_money)
	closed.emit()
	queue_free()
