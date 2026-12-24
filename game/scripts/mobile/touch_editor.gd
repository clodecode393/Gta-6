class_name TouchEditor
extends CanvasLayer
## Moves and resizes the touch buttons: drag a button with a finger, its size with the slider. For every kind of vehicle
## on its own, lying down and standing upright too.

signal closed

var pads: TouchControls
var ctx := "foot"
var sel := ""
var _drag := -1
var _off := Vector2.ZERO
var _bar: PanelContainer
var _size: HSlider
var _name: Label
var _before: TouchControls

static func open(at: Node) -> TouchEditor:
	var e := TouchEditor.new()
	at.get_tree().root.add_child(e)
	return e

func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_before = Touch.view
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.17, 0.22, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# where the road and the character are: better left free
	var mid := Control.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.draw.connect(func() -> void:
		var s := mid.size
		var r := Rect2(s.x * 0.36, s.y * 0.3, s.x * 0.28, s.y * 0.55)
		mid.draw_rect(r, Color(1, 1, 1, 0.05))
		mid.draw_rect(r, Color(1, 1, 1, 0.18), false, 2.0))
	add_child(mid)
	pads = TouchControls.new()
	pads.editing = true
	pads.edit_ctx = ctx
	add_child(pads)
	pads.layer = 91
	_build_bar()
	show_ctx(ctx)

func _build_bar() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 92
	add_child(cl)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.theme = UIStyle.theme()
	cl.add_child(mc)
	_bar = PanelContainer.new()
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mc.add_child(_bar)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_bar.add_child(v)
	v.add_child(UIStyle.label("Перетащите кнопку пальцем", 19, UIStyle.ACCENT2))
	var o := OptionButton.new()
	var ids := TouchControls.CTX_NAMES.keys()
	for c: String in ids:
		o.add_item(String(TouchControls.CTX_NAMES[c]))
	o.custom_minimum_size = Vector2(250, 46)
	o.item_selected.connect(func(i: int) -> void: show_ctx(String(ids[i])))
	v.add_child(o)
	_name = UIStyle.label("Размер кнопки", 17)
	v.add_child(_name)
	_size = HSlider.new()
	_size.min_value = 0.6
	_size.max_value = 1.8
	_size.step = 0.05
	_size.value = 1.0
	_size.editable = false
	_size.custom_minimum_size = Vector2(250, 34)
	_size.value_changed.connect(func(x: float) -> void:
		if sel != "":
			var q := _mine(sel)
			q[2] = x
			_keep(sel, q))
	v.add_child(_size)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	h.add_child(UIStyle.button("Сбросить", func() -> void:
		var l: Dictionary = Touch.cfg("layout")
		var pre := ("p/" if Device.portrait() else "") + ctx + "/"
		for k: String in l.keys():
			if k.begins_with(pre):
				l.erase(k)
		Touch.put("layout", l)
		_pick(""), 18))
	h.add_child(UIStyle.button("Готово", close, 18))

func show_ctx(c: String) -> void:
	ctx = c
	pads.edit_ctx = c
	pads.ctx = c
	_pick("")
	pads.relayout()

func _pick(id: String) -> void:
	sel = id
	_size.editable = id != ""
	if id != "":
		_size.set_value_no_signal(float(_mine(id)[2]))
	for c: Dictionary in pads.all:
		c["lit"] = c["id"] == id
	pads.pad.queue_redraw()

func _key(id: String) -> String:
	return ("p/" if Device.portrait() else "") + ctx + "/" + id

func _mine(id: String) -> Array:
	return ((Touch.cfg("layout") as Dictionary).get(_key(id), [0.0, 0.0, 1.0]) as Array).duplicate()

func _keep(id: String, q: Array) -> void:
	var l: Dictionary = Touch.cfg("layout")
	l[_key(id)] = q
	Touch.put("layout", l, false)
	for c: Dictionary in pads.all:
		c["lit"] = c["id"] == id
	pads.pad.queue_redraw()

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed and _drag < 0:
			if _bar.get_global_rect().has_point(t.position):
				return
			var c := pads._hit(t.position)
			if not c.is_empty():
				_drag = t.index
				_off = (c["at"] as Vector2) - t.position
				_pick(String(c["id"]))
			get_viewport().set_input_as_handled()
		elif not t.pressed and t.index == _drag:
			_drag = -1
			Touch.save()
			get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and (e as InputEventScreenDrag).index == _drag:
		var c := pads._of(sel)
		if not c.is_empty():
			var q := _mine(sel)
			var d := ((e as InputEventScreenDrag).position + _off - (c["at"] as Vector2)) / Device.mm()
			q[0] = float(q[0]) + d.x
			q[1] = float(q[1]) + d.y
			_keep(sel, q)
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	Touch.save()
	Touch.view = _before
	if is_instance_valid(_before):
		_before.relayout()
	closed.emit()
	queue_free()
