class_name CloudPanel
extends PanelContainer
## Saved games of the account beside those of this device.

var box: VBoxContainer
var _say: Label

static func open(main: Node) -> CloudPanel:
	var p := CloudPanel.new()
	main._show_window(p)
	return p

func _ready() -> void:
	theme = UIStyle.theme()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.09, 0.98)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(18)
	add_theme_stylebox_override("panel", sb)
	var room := get_viewport_rect().size
	custom_minimum_size = Vector2(minf(860.0, room.x - 40.0), 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	v.add_child(UIStyle.label("СОХРАНЕНИЯ В АККАУНТЕ", 28, UIStyle.ACCENT, true))
	_say = UIStyle.label("", 17, Color(0.78, 0.8, 0.88))
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_say)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = minf(380.0, room.y - 220.0)
	v.add_child(sc)
	box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	v.add_child(UIStyle.button("Закрыть", queue_free))
	_place.call_deferred()
	_go()

func _place() -> void:
	size = Vector2.ZERO
	position = ((get_viewport_rect().size - size) * 0.5).max(Vector2(10, 10))

func _go() -> void:
	if not Net.logged_in():
		_say.text = "Войдите в аккаунт SanMirado: Мультиплеер → Мой онлайн-профиль. Тогда сохранения будут общими для компьютера и телефона."
		_place.call_deferred()
		return
	_say.text = "Сверяем сохранения…"
	await NetCloud.sync()
	if is_instance_valid(self) and is_inside_tree():
		_fill()

static func line(d: Dictionary) -> String:
	return Lang.t("день %d, $%s, %d ч %d мин в игре") % [int(d.get("day", 1)), Life.fmt(int(d.get("money", 0))), int(d.get("play", 0)) / 3600, int(d.get("play", 0)) / 60 % 60]

func _fill() -> void:
	for c in box.get_children():
		c.queue_free()
	if NetCloud.said != "" and NetCloud.list.is_empty():
		_say.text = NetProto.text(NetCloud.said)
	else:
		_say.text = "Сохранения этого устройства и аккаунта. Более новое никогда не затирается старым без вашего решения."
	for slot in NetCloud.SLOTS:
		var here := NetCloud.read(slot)
		var there: Dictionary = NetCloud.list.get(str(slot), {})
		if here.is_empty() and there.is_empty():
			continue
		box.add_child(UIStyle.label("Автосохранение" if slot == 0 else "Слот %d" % slot, 21, Color.WHITE, true))
		box.add_child(UIStyle.label("Здесь: %s" % (line(NetCloud.about(here)) if not here.is_empty() else Lang.t("пусто")), 17))
		box.add_child(UIStyle.label("В аккаунте: %s" % ("%s • %s" % [line(there), there.get("dev", "")] if not there.is_empty() else Lang.t("пусто")), 17))
		var pl := NetCloud.plan(slot)
		if pl == "newer":
			box.add_child(UIStyle.label("Сохранение в аккаунте сделано в более новой версии игры. Обновите игру.", 17, Color(1.0, 0.75, 0.4)))
		elif pl == "ask":
			box.add_child(UIStyle.label("На двух устройствах играли по-разному. Какое сохранение оставить?", 17, Color(1.0, 0.75, 0.4)))
			var h := HFlowContainer.new()
			box.add_child(h)
			var s := slot
			for q: Array in [["С этого устройства", func() -> String: return await NetCloud.put(s, true)], ["Из аккаунта", func() -> String: return await NetCloud.take(s)], ["Оба (второе в свободный слот)", func() -> String: return await NetCloud.both(s)]]:
				h.add_child(UIStyle.button(String(q[0]), func() -> void:
					_say.text = "Сверяем сохранения…"
					var e: String = await (q[1] as Callable).call()
					if is_instance_valid(self) and is_inside_tree():
						_fill()
						if e != "":
							_say.text = "Нет свободного слота." if e == "full" else NetProto.text(e), 18))
		else:
			box.add_child(UIStyle.label("Совпадает" if pl == "" else "Не отправлено", 16, Color(0.55, 0.9, 0.6) if pl == "" else Color(1.0, 0.75, 0.4)))
	_place.call_deferred()
