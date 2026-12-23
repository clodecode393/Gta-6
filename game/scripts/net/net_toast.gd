class_name NetToast
extends PanelContainer
## A short notice in the upper part of the screen: over the menu as well as over the game.

static var _layer: CanvasLayer

static func show_one(host: Node, title: String, text: String, who := {}) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(_layer):
		_layer = CanvasLayer.new()
		_layer.layer = 90
		_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		host.add_child(_layer)
		var v := VBoxContainer.new()
		v.name = "V"
		v.theme = UIStyle.theme()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(v)
	var list := _layer.get_node("V")
	# in the game on the left above the chat; over the menu in the gap of its head, one at a time (it covered the lists)
	var play := Game.playing and not Net.menu_open
	(list as Control).position = Vector2(20, 40) if play else Vector2(list.get_viewport().get_visible_rect().size.x * 0.5 - 200, 6)
	while list.get_child_count() >= (3 if play else 1):
		var o := list.get_child(0)
		list.remove_child(o)
		o.queue_free()
	var p := NetToast.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.1, 0.94)
	sb.border_color = UIStyle.ACCENT2
	sb.border_width_left = 4
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	if who.has("avatar"):
		h.add_child(NetAvatar.make(who["avatar"], String(who.get("name", "")), 40))
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 0)
	h.add_child(v2)
	v2.add_child(UIStyle.label(title, 18, UIStyle.ACCENT2))
	var l := UIStyle.label(text, 17)
	l.custom_minimum_size.x = 250
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v2.add_child(l)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(5.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)
