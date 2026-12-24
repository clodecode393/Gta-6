class_name NetHud
extends Node
## The shared world on the screen: chat lines and the field to write in, the group's tasks and purse, the countdown of a
## race, and the group window (O).

const LINES := 7

var net: NetWorld
var box: VBoxContainer
var field: LineEdit
var side: VBoxContainer
var _t := 0.0
var _count := 0.0
var _side_key := ""

func setup(n: NetWorld) -> void:
	net = n
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root: Control = net.world.hud.root
	box = VBoxContainer.new()
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = 20
	box.offset_right = 470
	box.offset_top = -170
	box.offset_bottom = 60
	box.alignment = BoxContainer.ALIGNMENT_END
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	field = LineEdit.new()
	field.anchor_top = 0.5
	field.anchor_bottom = 0.5
	field.offset_left = 20
	field.offset_right = 470
	field.offset_top = 66
	field.max_length = 200
	field.placeholder_text = "Сообщение группе (Enter — отправить, Esc — закрыть)"
	field.visible = false
	field.text_submitted.connect(_send)
	field.gui_input.connect(func(e: InputEvent) -> void:
		if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
			field.accept_event()
			_shut())
	root.add_child(field)
	side = VBoxContainer.new()
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.offset_left = -330
	side.offset_right = -20
	side.offset_top = 272
	side.add_theme_constant_override("separation", 0)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(side)
	if Device.mobile():
		get_viewport().size_changed.connect(_arrange)
		_arrange()
	line("", tr("Вы в мире группы «%s». [%s] — чат, [%s] — группа") % [Net.group["name"], Settings.binding_text("chat"), Settings.binding_text("group")], UIStyle.ACCENT2)

func _exit_tree() -> void:
	for c: Control in [box, field, side]:
		if is_instance_valid(c):
			c.queue_free()

func line(who: String, txt: String, col: Color) -> void:
	var l := UIStyle.label("", 18, col, false, 5)
	if who != "":
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.text = "%s: %s" % [who, txt]
	else:
		l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("t", 0.0)
	box.add_child(l)
	while box.get_child_count() > LINES:
		var o := box.get_child(0)
		box.remove_child(o)
		o.queue_free()

## a phone: the chat under the little map, the line to type in at the top, where the keyboard does not reach
func _arrange() -> void:
	var m := net.world.hud.minimap
	var w := minf(330.0, m.get_parent_area_size().x * 0.4)
	HUD._box(box, 0, 0, 0, 0, 0, m.offset_bottom + 58.0, w, m.offset_bottom + 170.0)
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_END
	HUD._box(field, 0.5, 0, 0.5, 0, -300, 4, 300, 52)
	side.offset_left = -240
	side.offset_right = 0
	side.modulate.a = 0.9

func texts() -> Array:
	return box.get_children().map(func(l: Label) -> String: return l.text)

func _process(delta: float) -> void:
	for l: Control in box.get_children():
		var t := float(l.get_meta("t")) + delta
		l.set_meta("t", t)
		l.modulate.a = 1.0 if field.visible else clampf(12.0 - t, 0.0, 1.0)
	if _count > 0.0:
		var was := ceili(_count)
		_count -= delta
		if ceili(_count) != was and ceili(_count) in range(1, 6):
			net.world.hud.big_message(str(ceili(_count)), UIStyle.ACCENT2, 0.8)
			Audio.play("ui_click", 0.0, 0.8)
	_t += delta
	if _t > 0.5:
		_t = 0.0
		refresh()

func countdown(secs: float) -> void:
	_count = secs

func race_over(done: Array) -> void:
	if done.is_empty():
		line("", "Гонка окончена: до финиша не доехал никто", Color(0.8, 0.8, 0.85))
	else:
		line("", tr("Гонка окончена. Победитель: %s") % done[0]["name"], UIStyle.MONEY)

static func task_text(t: Dictionary) -> String:
	match String(t["k"]):
		"km": return TranslationServer.translate("Проехать вместе %d км: %.1f") % [int(t["goal"]), float(t["have"])]
		"tour": return TranslationServer.translate("Объехать отметки: %d из %d") % [int(t["have"]), int(t["goal"])]
	return TranslationServer.translate("Собраться всем у отметки: %d из %d") % [int(t["have"]), int(t["goal"])]

func refresh() -> void:
	side.visible = net.world.hud.overlay == null and (not Device.mobile() or net.world.player.vehicle == null)
	var rows := [["%s • %d/%d" % [Net.group.get("name", ""), net.puppets.size() + 1, int(Net.group.get("max", 8))], UIStyle.ACCENT2]]
	if Net.state != Net.ONLINE:
		rows.append([tr("Нет связи с сервером, подключаюсь…"), Color(1.0, 0.6, 0.4)])
	elif bool(Net.cfg["stats"]):
		rows.append(["%d ms • ↓ %d KB • ↑ %d KB" % [Net.ping, Net.down / 1024, Net.up / 1024], Color(0.75, 0.75, 0.8)])
	if Device.mobile():        # (right under the clock, wherever that ends)
		var top := net.world.hud.money_l.get_parent() as Control
		side.offset_top = top.position.y + top.size.y + 2.0
	# a phone has no room for the rest beside the buttons: it stands on the page of the group
	if not Device.mobile() or Device.tablet():
		rows.append([tr("Касса группы: $%s") % Life.fmt(net.fund), UIStyle.MONEY])
		for t: Dictionary in net.tasks:
			rows.append([task_text(t), Color(1.0, 0.85, 0.5)])
	var key := str(rows)
	if key == _side_key:
		return
	_side_key = key
	for c in side.get_children():
		side.remove_child(c)
		c.queue_free()
	for r: Array in rows:
		var l := UIStyle.label(r[0], 17, r[1], false, 5)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.add_child(l)

func _unhandled_input(e: InputEvent) -> void:
	if field.visible or net.world.hud.overlay != null or is_instance_valid(net.world.hud.menu) or not net.world.player.input_enabled:
		return
	if e.is_action_pressed("chat"):
		get_viewport().set_input_as_handled()
		write()
	elif e.is_action_pressed("group"):
		get_viewport().set_input_as_handled()
		open_group()

func write() -> void:
	field.visible = true
	field.text = ""
	net.world.player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	field.grab_focus.call_deferred()

func _shut() -> void:
	field.visible = false
	field.release_focus()
	net.world.hud._release_player()

func _send(txt: String) -> void:
	_shut()
	if txt.strip_edges() == "":
		return
	var r := await Net.ask("w_chat", {"text": txt})
	if r.has("err"):
		line("", NetProto.text(String(r["err"])), Color(1.0, 0.6, 0.5))

func open_group(page := "session") -> NetMenu:
	var o: Control = net.world.hud._open_overlay(false)
	var m := NetMenu.new()
	m.first = page
	m.closed.connect(func() -> void: net.world.hud._close_overlay())
	o.add_child(m)
	return m
