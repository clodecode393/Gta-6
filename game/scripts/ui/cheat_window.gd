class_name CheatWindow
extends Control
## "Окно читера": a small movable, collapsible, resizable window (enabled in Settings).
## F8 — show / hide, F9 — cursor mode (mouse & keyboard work in the window; the game keeps running),
## Ctrl+F — function search. Every button calls Cheats and shows the result in the status line.

const MIN_SIZE := Vector2(330, 230)
const TABS := ["Главная", "Деньги", "NPC", "Транспорт", "Персонаж", "Телепортация", "Мир", "Полиция", "Боеприпасы", "Мои машины", "Завод и салон"]
## how the tabs stand side by side: the player's own cars right after the other vehicles
const ORDER := [0, 1, 2, 3, 9, 10, 4, 5, 6, 7, 8]

var world: GameWorld
var cheats: Cheats
var cursor_mode := false
var collapsed := false
var reopen_btn: Button
var tabs: TabContainer
var search: LineEdit
var results: VBoxContainer
var status_l: Label
var body: VBoxContainer
var bg: Panel
var title_l: Label
var collapse_btn: Button
var entries: Array = []           # [name, tab index, control]
var _drag := false
var _drag_off := Vector2.ZERO
var _resize := false
var _t := 0.0
var _money_l: Label
var _npc_list: ItemList
var _npc_ids: Array = []
var _npc_behavior: OptionButton
var _npc_count: SpinBox
var _npc_where: OptionButton
var _npc_info: Label
var _car_list: ItemList
var _car_ids: Array = []
var _car_count: SpinBox
var _car_where: OptionButton
var _car_enter: CheckBox
var _car_info: Label
var _time_slider: HSlider
var _time_l: Label
var _amount: LineEdit
var _toggles := {}                # name -> CheckButton (kept in sync with the game)
var _player_input_was := true

const WHERE := [["player", "Рядом со мной"], ["marker", "У метки GPS"], ["aim", "Куда смотрит камера"]]

func setup(w: GameWorld) -> void:
	world = w
	cheats = w.cheats
	theme = UIStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	cheats.message.connect(_on_message)
	_restore_rect()
	_ui_restore()
	refresh_enabled()
	Settings.changed.connect(refresh_enabled)

# ================================================================ layout
func _build() -> void:
	bg = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.09, 0.9)
	sb.border_color = Color(UIStyle.ACCENT.r, UIStyle.ACCENT.g, UIStyle.ACCENT.b, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 8
	bg.add_theme_stylebox_override("panel", sb)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 8
	v.offset_top = 6
	v.offset_right = -8
	v.offset_bottom = -8
	v.add_theme_constant_override("separation", 4)
	add_child(v)
	# title bar: drag to move
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.gui_input.connect(_on_head_input)
	v.add_child(head)
	title_l = UIStyle.label("◆ ОКНО ЧИТЕРА  (F9)", 17, UIStyle.ACCENT, true)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_l.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(title_l)
	title_l.clip_text = true
	collapse_btn = _small_btn("—", toggle_collapsed, "Свернуть / развернуть")
	head.add_child(collapse_btn)
	head.add_child(_small_btn("✕", close_window, "Закрыть (F8 — открыть снова)"))
	body = VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 4)
	v.add_child(body)
	search = LineEdit.new()
	search.placeholder_text = "🔍 Поиск функции (Ctrl+F)…"
	search.clear_button_enabled = true
	search.add_theme_font_size_override("font_size", 15)
	search.text_changed.connect(_on_search)
	body.add_child(search)
	tabs = TabContainer.new()
	tabs.clip_tabs = true          # 8 tabs scroll with arrows instead of widening the window
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_font_size_override("font_size", 14)
	body.add_child(tabs)
	for i: int in ORDER:
		var sc := ScrollContainer.new()
		sc.name = TABS[i]
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		sc.add_child(col)
		tabs.add_child(sc)
		call("_tab_%d" % i, col)
	tabs.tab_changed.connect(_fit_tab)
	status_l = UIStyle.label("Готово. F9 — курсор для работы с окном, F8 — скрыть.", 14, Color(0.75, 0.8, 0.9))
	status_l.clip_text = true
	status_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status_l.custom_minimum_size = Vector2(0, 20)
	body.add_child(status_l)
	# resize grip (bottom-right corner)
	var grip := Label.new()
	grip.text = "◢"
	grip.add_theme_font_size_override("font_size", 16)
	grip.add_theme_color_override("font_color", Color(UIStyle.ACCENT.r, UIStyle.ACCENT.g, UIStyle.ACCENT.b, 0.8))
	grip.mouse_filter = Control.MOUSE_FILTER_STOP
	grip.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	grip.anchor_left = 1.0
	grip.anchor_top = 1.0
	grip.anchor_right = 1.0
	grip.anchor_bottom = 1.0
	grip.offset_left = -18
	grip.offset_top = -22
	grip.offset_right = -2
	grip.offset_bottom = -2
	grip.gui_input.connect(_on_grip_input)
	grip.name = "Grip"
	add_child(grip)

func _small_btn(t: String, cb: Callable, tip: String) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(30, 26)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(cb)
	return b

func _section(col: VBoxContainer, t: String) -> void:
	var l := UIStyle.label(t, 15, UIStyle.ACCENT2, true)
	col.add_child(l)

func _btn(col: Control, tab: int, t: String, cb: Callable, search_name := "") -> Button:
	var b := UIStyle.button(t, cb, 15)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.clip_text = true
	col.add_child(b)
	entries.append([search_name if search_name != "" else t, tab, b])
	return b

## main action of a tab: stands out from the other buttons
func _accent(b: Button) -> void:
	b.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
	b.add_theme_color_override("font_hover_color", Color(0.75, 1.0, 0.8))
	b.add_theme_font_size_override("font_size", 16)

func _row(col: VBoxContainer) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	col.add_child(h)
	return h

func _toggle(col: Control, tab: int, t: String, key: String, cb: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.text = t
	c.add_theme_font_size_override("font_size", 15)
	c.toggled.connect(func(on: bool) -> void:
		Audio.play("ui_click", -6.0)
		cb.call(on)
		_sync_toggles())
	col.add_child(c)
	entries.append([t, tab, c])
	if _toggles.has(key):
		(_toggles[key] as Array).append(c)
	else:
		_toggles[key] = [c]
	return c

func _option(items: Array, sel := 0) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(String(it[1]))
	o.select(sel)
	o.clip_text = true
	o.fit_to_longest_item = false
	o.custom_minimum_size = Vector2(110, 0)
	o.add_theme_font_size_override("font_size", 14)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return o

## the cards of the cars need more height than buttons do: the window grows for this tab and shrinks again after it
var _short := Rect2()
func _fit_tab(at: int) -> void:
	if collapsed or not is_inside_tree():
		return
	if ORDER[at] in [9, 10]:
		if size.y < 480.0:
			_short = Rect2(position, size)
			size.y = minf(480.0, get_viewport_rect().size.y - 20.0)
			position.y = clampf(position.y, 0.0, maxf(0.0, get_viewport_rect().size.y - size.y - 10.0))
			_short.size.x = size.y          # (what it was made; a height the player drags stays)
	elif _short.size.y > 0.0:
		if absf(size.y - _short.size.x) < 1.0:
			size.y = _short.size.y
			position.y = _short.position.y
		_short = Rect2()

func show_tab(tab: int) -> void:
	tabs.current_tab = ORDER.find(tab)

# ---------------------------------------------------------------- the player's own make
var mine: MyCars

func _tab_9(col: VBoxContainer) -> void:
	mine = MyCars.new()
	mine.setup(cheats, col.get_parent() as ScrollContainer)
	col.add_child(mine)
	entries.append(["Мои машины: поиск", 9, mine.find])
	entries.append(["Мои машины: вызвать снова", 9, mine.again])
	entries.append(["Мои машины: сортировка", 9, mine.sort])

# ---------------------------------------------------------------- the player's works and dealerships
var _e_dealer: OptionButton
var _e_model: OptionButton
var _e_count: SpinBox
var _e_dealers: Array = [""]
var _e_models: Array = [""]
var _e_sig := 0
var _e_speed: Array = []
var _e_info: Label
var _e_gift: Array = []

func _tab_10(col: VBoxContainer) -> void:
	_section(col, "Машины своей марки — в автосалон")
	_e_dealer = _option([["", "Все мои автосалоны"]])
	col.add_child(_e_dealer)
	_e_model = _option([["", "Все мои модели по очереди"]])
	col.add_child(_e_model)
	var r := _row(col)
	_accent(_btn(r, 10, "▶ Поставить в салон", func() -> void: cheats.stock_dealers(_e_pick(_e_dealer, _e_dealers), _e_pick(_e_model, _e_models), int(_e_count.value)), "Поставить мои машины в автосалон"))
	_e_count = SpinBox.new()
	_e_count.min_value = 1
	_e_count.max_value = 1000
	_e_count.value = 10
	_e_count.tooltip_text = "Сколько машин поставить"
	r.add_child(_e_count)
	_btn(col, 10, "Привезти всё со склада завода", func() -> void: cheats.stock_from_works(_e_pick(_e_dealer, _e_dealers)), "Привезти машины с завода в автосалон")
	_section(col, "Скорость завода")
	var r2 := _row(col)
	for k: int in EmpireCheat.SPEEDS:
		var b := _btn(r2, 10, "×%d" % k, func() -> void:
			cheats.empire_speed(k)
			_e_tick(), "Скорость сборки машин ×%d" % k)
		b.custom_minimum_size.x = 44
		_e_speed.append(b)
	_section(col, "Без ограничений")
	_toggle(col, 10, "Бесконечные материалы и краска", "emp_mats", func(on: bool) -> void: cheats.empire_mats(on))
	_toggle(col, 10, "Бесконечное место на складах", "emp_room", func(on: bool) -> void: cheats.empire_room(on))
	_e_info = UIStyle.label("", 13, Color(0.7, 0.75, 0.85))
	_e_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_e_info.custom_minimum_size = Vector2(200, 0)
	col.add_child(_e_info)
	_section(col, "Здания")
	var r3 := _row(col)
	_e_gift = [_btn(r3, 10, "Подарить автосалон", func() -> void: cheats.gift_building("dealer")), _btn(r3, 10, "Подарить завод", func() -> void: cheats.gift_building("factory"))]
	_btn(col, 10, "Паркинг: все этажи и места", func() -> void: cheats.parking_max(), "Подземный паркинг: все этажи и места")
	_e_tick()

func _e_pick(o: OptionButton, ids: Array) -> String:
	return String(ids[o.selected]) if o.selected >= 0 and o.selected < ids.size() else ""

func _e_fill(o: OptionButton, ids: Array, first: String, now: Array, name_of: Callable) -> void:
	var was := _e_pick(o, ids)
	ids.clear()
	ids.append("")
	o.clear()
	o.add_item(first)
	for id: String in now:
		ids.append(id)
		o.add_item(String(name_of.call(id)))
	o.select(maxi(ids.find(was), 0))

## from the card of a car: this model is chosen, what is left is one button
func stock_model(id: String) -> void:
	_e_tick()
	_e_model.select(maxi(_e_models.find(id), 0))
	show_tab(10)

func _e_tick() -> void:
	var ds := Dealers.owned()
	var ms := Dealers.catalogue("own").filter(func(m: String) -> bool: return Dealers.fits_hall(m))
	var sig := hash([ds.map(func(d: String) -> String: return d + String(Dealers.st(d)["name"])), ms, AutoBrand.rev, AutoBrand.brand().get("name", "")])
	if sig != _e_sig:
		_e_sig = sig
		_e_fill(_e_dealer, _e_dealers, "Все мои автосалоны", ds, func(d: String) -> String: return "%s (%s)" % [Dealers.st(d)["name"], Land.plot_name(d)])
		_e_fill(_e_model, _e_models, "Все мои модели по очереди", ms, func(m: String) -> String: return String(VehicleCatalog.spec(m)["name"]))
	for i in _e_speed.size():
		var on: bool = EmpireCheat.SPEEDS[i] == EmpireCheat.speed()
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			(_e_speed[i] as Button).add_theme_color_override(c, Color(0.55, 1.0, 0.65) if on else Color(0.8, 0.82, 0.9))
	var hall := 0
	var yard := 0
	for d: String in ds:
		hall += Dealers.shown(Dealers.st(d))
		yard += (Dealers.st(d)["stock"] as Array).size()
	var works := 0
	var pace := 0.0
	var made := 0
	for f: String in Factory.owned():
		var b := Factory.st(f)
		made += Factory.stored(b)
		for l: Dictionary in b["lines"]:
			if Factory.why_idle(b, l) == "":
				works += 1
				pace += Factory.pace(b, l)
	_e_info.text = ("Автосалонов нет. " if ds.is_empty() else "В залах машин: %d, на складах: %d. " % [hall, yard]) + ("Завода нет." if Factory.owned().is_empty() else "Линий работает: %d, машин в час: %.1f, готовых на заводе: %d." % [works, pace, made])

# ---------------------------------------------------------------- tabs
func _tab_0(col: VBoxContainer) -> void:
	results = VBoxContainer.new()
	results.visible = false
	col.add_child(results)
	_accent(_btn(col, 0, "🚗 Мои машины", func() -> void: show_tab(9), "Мои машины: машины своей марки"))
	_section(col, "Быстрые действия")
	_toggle(col, 0, "Бессмертие", "god", func(on: bool) -> void: cheats.set_god(on))
	_toggle(col, 0, "Отключить полицию", "police_off", func(on: bool) -> void: cheats.set_police_off(on))
	var r := _row(col)
	_btn(r, 0, "Вылечить", func() -> void: cheats.heal(), "Восстановить здоровье")
	_btn(r, 0, "Снять розыск", func() -> void: cheats.clear_wanted())
	var r2 := _row(col)
	_btn(r2, 0, "+$100 000", func() -> void: cheats.add_money(100000), "Добавить 100 000")
	_btn(r2, 0, "К метке GPS", func() -> void: cheats.teleport_marker(), "Телепорт к метке GPS")
	var r3 := _row(col)
	_btn(r3, 0, "Ремонт машины", func() -> void: cheats.repair_vehicle(), "Мгновенный ремонт транспорта")
	_btn(r3, 0, "Заправить", func() -> void: cheats.refuel_vehicle(), "Заправить машину")
	var r4 := _row(col)
	_btn(r4, 0, "День", func() -> void: cheats.set_time(12.0), "Сделать день")
	_btn(r4, 0, "Ночь", func() -> void: cheats.set_time(23.0), "Сделать ночь")
	var help := UIStyle.label("F8 — окно, F9 — курсор/игра, Ctrl+F — поиск, Tab/стрелки/Enter — управление с клавиатуры", 13, Color(0.65, 0.68, 0.75))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD
	help.custom_minimum_size = Vector2(200, 0)
	col.add_child(help)

func _tab_1(col: VBoxContainer) -> void:
	_money_l = UIStyle.label("Баланс: $0", 15, UIStyle.MONEY, true)
	_money_l.clip_text = true      # quadrillions must not make the window wider
	col.add_child(_money_l)
	_section(col, "Добавить")
	var r := _row(col)
	for a in [1000, 10000]:
		var aa: int = a
		_btn(r, 1, "+" + Cheats._fmt(a), func() -> void: cheats.add_money(aa), "Добавить %s" % Cheats._fmt(a))
	var r2 := _row(col)
	for a in [100000, 1000000]:
		var aa: int = a
		_btn(r2, 1, "+" + Cheats._fmt(a), func() -> void: cheats.add_money(aa), "Добавить %s" % Cheats._fmt(a))
	var r4 := _row(col)
	_btn(r4, 1, "+1 миллиард", func() -> void: cheats.add_money(1_000_000_000), "Добавить 1 миллиард")
	_btn(r4, 1, "+1 триллион", func() -> void: cheats.add_money(1_000_000_000_000), "Добавить 1 триллион")
	_btn(col, 1, "Максимум денег", func() -> void: cheats.set_money(Game.MAX_MONEY), "Максимум денег")
	_section(col, "Своя сумма")
	_amount = LineEdit.new()
	_amount.placeholder_text = "Например: 250000"
	_amount.add_theme_font_size_override("font_size", 15)
	_amount.text_submitted.connect(func(_t: String) -> void: _give_amount())
	col.add_child(_amount)
	entries.append(["Ввести свою сумму", 1, _amount])
	var r3 := _row(col)
	_btn(r3, 1, "Выдать", _give_amount, "Выдать введённую сумму")
	_btn(r3, 1, "Установить", func() -> void:
		var n := Cheats.parse_amount(_amount.text)
		if n < 0:
			cheats.msg("Введите сумму цифрами", false)
		else:
			cheats.set_money(n), "Установить количество денег")
	_btn(col, 1, "Обнулить деньги", func() -> void: cheats.zero_money())

func _give_amount() -> void:
	var n := Cheats.parse_amount(_amount.text)
	if n <= 0:
		cheats.msg("Введите сумму цифрами (больше нуля)", false)
	else:
		cheats.add_money(n)

func _tab_2(col: VBoxContainer) -> void:
	var s := LineEdit.new()
	s.placeholder_text = "Поиск NPC по названию…"
	s.clear_button_enabled = true
	s.add_theme_font_size_override("font_size", 14)
	col.add_child(s)
	entries.append(["Поиск NPC", 2, s])
	# the action comes first: on a small window (1280×720) everything below the list is off-screen
	var act := _row(col)
	_accent(_btn(act, 2, "▶ Создать NPC", spawn_selected_npc, "Создать NPC"))
	_npc_count = SpinBox.new()
	_npc_count.min_value = 1
	_npc_count.max_value = 20
	_npc_count.value = 1
	_npc_count.tooltip_text = "Сколько NPC создать"
	act.add_child(_npc_count)
	var r := _row(col)
	_npc_behavior = _option(Cheats.BEHAVIORS, 1)
	_npc_behavior.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(_npc_behavior)
	_npc_where = _option(WHERE, 0)
	_npc_where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(_npc_where)
	col.add_child(UIStyle.label("Двойной клик или Enter по NPC — создать сразу", 12, Color(0.65, 0.7, 0.8)))
	_npc_list = ItemList.new()
	_npc_list.custom_minimum_size = Vector2(0, 120)
	_npc_list.add_theme_font_size_override("font_size", 14)
	_npc_list.item_activated.connect(func(_i: int) -> void: spawn_selected_npc())
	col.add_child(_npc_list)
	var fill := func(q: String) -> void:
		_npc_list.clear()
		_npc_ids.clear()
		for t in Cheats.NPC_TYPES:
			if q == "" or String(t[1]).to_lower().contains(q.to_lower()):
				_npc_list.add_item(String(t[1]))
				_npc_ids.append(t[0])
		if _npc_list.item_count > 0:
			_npc_list.select(0)
	fill.call("")
	s.text_changed.connect(func(q: String) -> void: fill.call(q))
	s.text_submitted.connect(func(_q: String) -> void: spawn_selected_npc())
	var r2 := _row(col)
	_btn(r2, 2, "Удалить созданных", func() -> void: cheats.delete_npcs(), "Удалить созданных NPC")
	_btn(r2, 2, "Удалить ближайшего", func() -> void: cheats.delete_nearest_npc(), "Удалить ближайшего NPC")
	_npc_info = UIStyle.label("", 13, Color(0.7, 0.75, 0.85))
	col.add_child(_npc_info)

func spawn_selected_npc() -> void:
	var sel := _npc_list.get_selected_items()
	if sel.is_empty():
		cheats.msg("Выберите NPC в списке", false)
		return
	cheats.spawn_npcs(_npc_ids[sel[0]], int(_npc_count.value), String(Cheats.BEHAVIORS[_npc_behavior.selected][0]), String(WHERE[_npc_where.selected][0]))

func _tab_3(col: VBoxContainer) -> void:
	var s := LineEdit.new()
	s.placeholder_text = "Поиск транспорта по названию…"
	s.clear_button_enabled = true
	s.add_theme_font_size_override("font_size", 14)
	col.add_child(s)
	entries.append(["Поиск машин", 3, s])
	# the action comes first: on a small window (1280×720) everything below the list is off-screen
	var act := _row(col)
	_accent(_btn(act, 3, "▶ Создать транспорт", spawn_selected_car, "Создать машину"))
	_car_count = SpinBox.new()
	_car_count.min_value = 1
	_car_count.max_value = 10
	_car_count.value = 1
	_car_count.tooltip_text = "Сколько машин создать"
	act.add_child(_car_count)
	var r := _row(col)
	_car_where = _option(WHERE, 0)
	_car_where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(_car_where)
	_car_enter = CheckBox.new()
	_car_enter.text = "Сесть за руль"
	_car_enter.button_pressed = true
	_car_enter.add_theme_font_size_override("font_size", 14)
	r.add_child(_car_enter)
	col.add_child(UIStyle.label("Двойной клик или Enter по машине — создать сразу", 12, Color(0.65, 0.7, 0.8)))
	_car_list = ItemList.new()
	_car_list.custom_minimum_size = Vector2(0, 130)
	_car_list.add_theme_font_size_override("font_size", 14)
	_car_list.item_activated.connect(func(_i: int) -> void: spawn_selected_car())
	col.add_child(_car_list)
	_btn(col, 3, "Машины своей марки → «Мои машины»", func() -> void: show_tab(9), "Транспорт: своя марка")
	var kinds := {"car": "авто", "bike": "мото/вело", "boat": "лодка", "heli": "вертолёт", "plane": "самолёт"}
	var fill := func(q: String) -> void:
		_car_list.clear()
		_car_ids.clear()
		for e in cheats.vehicle_list():
			if VehicleCatalog.spec(e[0]).has("own"):
				continue          # (those have their own tab)
			if q == "" or String(e[1]).to_lower().contains(q.to_lower()) or String(e[0]).contains(q.to_lower()):
				_car_list.add_item("%s  (%s)" % [e[1], kinds.get(e[2], e[2])])
				_car_ids.append(e[0])
		if _car_list.item_count > 0:
			_car_list.select(0)
	fill.call("")
	s.text_changed.connect(func(q: String) -> void: fill.call(q))
	s.text_submitted.connect(func(_q: String) -> void: spawn_selected_car())
	var r2 := _row(col)
	_btn(r2, 3, "Удалить созданный", func() -> void: cheats.delete_cars(), "Удалить созданный транспорт")
	_btn(r2, 3, "Удалить ближайший", func() -> void: cheats.delete_nearest_car(), "Удалить ближайшую машину")
	_car_info = UIStyle.label("", 13, Color(0.7, 0.75, 0.85))
	col.add_child(_car_info)
	_section(col, "Текущая машина")
	var r3 := _row(col)
	_btn(r3, 3, "Ремонт", func() -> void: cheats.repair_vehicle(), "Мгновенно отремонтировать транспорт")
	_btn(r3, 3, "Заправить", func() -> void: cheats.refuel_vehicle(), "Заправить машину")
	_toggle(col, 3, "Неуязвимость транспорта", "car_god", func(on: bool) -> void: cheats.set_car_god(on))
	var r4 := _row(col)
	r4.add_child(UIStyle.label("Скорость:", 14))
	for m in [[1.0, "×1"], [1.5, "×1.5"], [2.0, "×2"], [3.0, "×3"]]:
		var mm: float = m[0]
		var sb := _btn(r4, 3, String(m[1]), func() -> void:
			cheats.set_car_speed(mm)
			_sync_toggles(), "Скорость транспорта " + String(m[1]))
		sb.set_meta("x", mm)
		_car_speed.append(sb)

func spawn_selected_car() -> void:
	var sel := _car_list.get_selected_items()
	if sel.is_empty():
		cheats.msg("Выберите транспорт в списке", false)
		return
	cheats.spawn_vehicles(_car_ids[sel[0]], int(_car_count.value), String(WHERE[_car_where.selected][0]), _car_enter.button_pressed)

func _tab_4(col: VBoxContainer) -> void:
	_toggle(col, 4, "Бессмертие (нет урона)", "god", func(on: bool) -> void: cheats.set_god(on))
	_toggle(col, 4, "Бесконечная выносливость", "stamina", func(on: bool) -> void: cheats.set_inf_stamina(on))
	_toggle(col, 4, "Невидимость", "invisible", func(on: bool) -> void: cheats.set_invisible(on))
	_btn(col, 4, "Восстановить здоровье", func() -> void: cheats.heal())
	_btn(col, 4, "Макс. здоровье (200) и броня", func() -> void: cheats.max_health(), "Максимальный запас здоровья")
	_btn(col, 4, "Всё оружие и боеприпасы (РПГ, гранаты, C4…)", func() -> void: cheats.give_all_weapons(), "Выдать всё оружие")

func _tab_5(col: VBoxContainer) -> void:
	_btn(col, 5, "🗺 Выбрать точку на карте", func() -> void: cheats.teleport_pick_on_map(), "Телепорт в точку на карте")
	_btn(col, 5, "📍 К метке GPS", func() -> void: cheats.teleport_marker(), "Телепорт к метке GPS")
	_section(col, "Важные места")
	for p in Cheats.PLACES:
		var id: String = p[0]
		if world.gen.poi_by_id.has(id):
			_btn(col, 5, String(p[1]), func() -> void: cheats.teleport_place(id), "Телепорт: " + String(p[1]))

func _tab_6(col: VBoxContainer) -> void:
	_time_l = UIStyle.label("Время: 00:00", 16, Color.WHITE, true)
	col.add_child(_time_l)
	_time_slider = HSlider.new()
	_time_slider.min_value = 0.0
	_time_slider.max_value = 23.75
	_time_slider.step = 0.25
	_time_slider.value_changed.connect(func(v: float) -> void:
		if not _time_slider.has_meta("sync"):
			cheats.set_time(v))
	col.add_child(_time_slider)
	entries.append(["Время суток (ползунок)", 6, _time_slider])
	var r := _row(col)
	_btn(r, 6, "Утро", func() -> void: cheats.set_time(7.0), "Утро 7:00")
	_btn(r, 6, "День", func() -> void: cheats.set_time(12.0), "День 12:00")
	_btn(r, 6, "Вечер", func() -> void: cheats.set_time(19.5), "Вечер 19:30")
	_btn(r, 6, "Ночь", func() -> void: cheats.set_time(23.0), "Ночь 23:00")
	_toggle(col, 6, "Остановить время", "time_paused", func(on: bool) -> void: cheats.set_time_paused(on))
	_section(col, "Погода")
	var r2 := _row(col)
	var n := 0
	for w in SkyWeather.WEATHERS:
		var ww: String = w
		if n == 3:
			r2 = _row(col)
		_btn(r2, 6, SkyWeather.WEATHER_NAMES[w], func() -> void: cheats.set_weather(ww), "Погода: " + String(SkyWeather.WEATHER_NAMES[w]))
		n += 1

func _tab_7(col: VBoxContainer) -> void:
	_section(col, "Уровень розыска")
	var r := _row(col)
	for k in 6:
		var kk := k
		_btn(r, 7, ("%d★" % k) if k > 0 else "0", func() -> void: cheats.set_wanted(kk), "Розыск %d звезды" % k)
	_btn(col, 7, "Снять розыск", func() -> void: cheats.clear_wanted(), "Убрать уровень розыска")
	_toggle(col, 7, "Отключить полицию (нет преследования)", "police_off", func(on: bool) -> void: cheats.set_police_off(on))

# ================================================================ search
# ---------------------------------------------------------------- ammunition
const AMMO_AMOUNTS := [1, 10, 100, 1000]
var _ammo_amount: OptionButton
var _ammo_target: OptionButton
var _ammo_info: Label
var _ammo_ids: Array = []          # "" = all weapons, then weapon ids, as listed in _ammo_target

func _tab_8(col: VBoxContainer) -> void:
	_section(col, "Сколько добавить")
	_ammo_amount = _option([[0, "+1"], [1, "+10"], [2, "+100"], [3, "+1000"]], 3)
	col.add_child(_ammo_amount)
	entries.append(["Количество боеприпасов", 8, _ammo_amount])
	_section(col, "К чему")
	_ammo_target = _option([[0, "Ко всему оружию"]], 0)
	_ammo_target.item_selected.connect(func(_i: int) -> void: _ammo_show())
	_ammo_target.pressed.connect(_ammo_refresh)
	col.add_child(_ammo_target)
	entries.append(["Боеприпасы: ко всему или к одному оружию", 8, _ammo_target])
	_ammo_info = UIStyle.label("", 14, Color(0.75, 0.78, 0.85), false)
	_ammo_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_ammo_info)
	var b := _btn(col, 8, "Добавить боеприпасы", _ammo_give, "Добавить боеприпасы")
	_accent(b)
	_section(col, "Быстро")
	var r := _row(col)
	_btn(r, 8, "+1000 ко всему", func() -> void:
		cheats.add_ammo("", 1000)
		_ammo_refresh(), "+1000 боеприпасов ко всему оружию")
	_btn(r, 8, "+100 к текущему", func() -> void:
		cheats.add_ammo(Game.current_weapon if Cheats.uses_ammo(Game.current_weapon) else "", 100)
		_ammo_refresh(), "+100 боеприпасов к оружию в руках")
	_ammo_refresh()

## the list of the player's weapons (it changes as they buy or get them)
func _ammo_refresh() -> void:
	if _ammo_target == null:
		return
	var keep := String(_ammo_ids[_ammo_target.selected]) if _ammo_target.selected >= 0 and _ammo_target.selected < _ammo_ids.size() else ""
	_ammo_target.clear()
	_ammo_ids = [""]
	_ammo_target.add_item("Ко всему оружию")
	for w in cheats.ammo_weapons():
		_ammo_ids.append(w)
		_ammo_target.add_item("%s  (%d)" % [String(Weapons.DATA[w]["name"]), int(Game.ammo.get(w, 0))])
	var sel := maxi(0, _ammo_ids.find(keep))
	_ammo_target.select(sel)
	_ammo_show()

func _ammo_show() -> void:
	if _ammo_info == null:
		return
	var n := _ammo_ids.size() - 1
	if n <= 0:
		_ammo_info.text = "Оружия с боеприпасами пока нет: купите его в оружейном магазине или выдайте на вкладке «Персонаж»."
	elif _ammo_target.selected <= 0:
		_ammo_info.text = "Будет добавлено к каждому из %d видов оружия." % n
	else:
		var w := String(_ammo_ids[_ammo_target.selected])
		_ammo_info.text = "%s: сейчас %d." % [String(Weapons.DATA[w]["name"]), int(Game.ammo.get(w, 0))]

func _ammo_give() -> void:
	var amount: int = AMMO_AMOUNTS[clampi(_ammo_amount.selected, 0, AMMO_AMOUNTS.size() - 1)]
	var id := String(_ammo_ids[_ammo_target.selected]) if _ammo_target.selected > 0 and _ammo_target.selected < _ammo_ids.size() else ""
	cheats.add_ammo(id, amount)
	_ammo_refresh()

func _on_search(q: String) -> void:
	for c in results.get_children():
		c.queue_free()
	q = q.strip_edges().to_lower()
	results.visible = q != ""
	if q == "":
		return
	show_tab(0)
	var n := 0
	for e in entries:
		if String(e[0]).to_lower().contains(q) or TABS[int(e[1])].to_lower().contains(q):
			var ctl: Control = e[2]
			var tab: int = e[1]
			var b := Button.new()
			b.text = "→ %s   [%s]" % [e[0], TABS[tab]]
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 14)
			b.pressed.connect(func() -> void: goto_entry(tab, ctl))
			results.add_child(b)
			n += 1
			if n >= 12:
				break
	for m: Dictionary in AutoBrand.models():
		if n < 16 and String(m["name"]).to_lower().contains(q):
			var id := String(m["id"])
			var b2 := Button.new()
			b2.text = "🚗 %s   [Мои машины]" % VehicleCatalog.spec(id)["name"]
			b2.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b2.clip_text = true
			b2.add_theme_font_size_override("font_size", 14)
			b2.pressed.connect(func() -> void:
				show_tab(9)
				mine.look_for(String(AutoBrand.model(id).get("name", ""))))
			results.add_child(b2)
			n += 1
	if n == 0:
		results.add_child(UIStyle.label("Ничего не найдено", 14, Color(1, 0.6, 0.5)))

## jump to a function found by the search: open its tab, focus and highlight it
func goto_entry(tab: int, ctl: Control) -> void:
	show_tab(tab)
	await get_tree().process_frame
	if is_instance_valid(ctl):
		ctl.grab_focus()
		var sc := tabs.get_child(ORDER.find(tab)) as ScrollContainer
		if sc:
			sc.ensure_control_visible(ctl)
		var tw := ctl.create_tween()
		ctl.modulate = Color(1.0, 0.9, 0.4)
		tw.tween_property(ctl, "modulate", Color.WHITE, 1.2)

# ================================================================ window behaviour
func refresh_enabled() -> void:
	var on := bool(Settings.g("cheat_window"))
	if not on:
		visible = false
		set_cursor_mode(false)
	elif not has_meta("closed"):
		visible = true
	if reopen_btn:
		reopen_btn.visible = on and not visible
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

func open_window() -> void:
	if not bool(Settings.g("cheat_window")):
		return
	remove_meta("closed")
	visible = true
	reopen_btn.visible = false
	_ammo_refresh()
	mine.tick()

func close_window() -> void:
	set_meta("closed", true)
	visible = false
	set_cursor_mode(false)
	reopen_btn.visible = bool(Settings.g("cheat_window"))
	_save_rect()
	_ui_save()

func toggle_collapsed() -> void:
	collapsed = not collapsed
	body.visible = not collapsed
	collapse_btn.text = "□" if collapsed else "—"
	if collapsed:
		set_meta("full_h", size.y)
		size.y = 40
	else:
		size.y = maxf(float(get_meta("full_h", 380.0)), MIN_SIZE.y)
	_clamp()
	_save_rect()

func set_cursor_mode(on: bool) -> void:
	if on == cursor_mode:
		return
	cursor_mode = on
	var pl := world.player if world else null
	if on:
		if pl:
			_player_input_was = pl.input_enabled
			pl.input_enabled = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if visible and not collapsed:
			search.grab_focus.call_deferred()
	else:
		var f := get_viewport().gui_get_focus_owner()
		if f and is_ancestor_of(f):
			f.release_focus()
		if pl and not world.hud.menu_open():
			pl.input_enabled = true
			Touch.capture()
	title_l.text = "◆ ОКНО ЧИТЕРА • КУРСОР" if on else "◆ ОКНО ЧИТЕРА  (F9)"
	title_l.tooltip_text = "Esc / F9 — вернуться в игру" if on else "F9 — курсор для работы с окном"

func _input(event: InputEvent) -> void:
	if not bool(Settings.g("cheat_window")) or world == null:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_F8:
			get_viewport().set_input_as_handled()
			if visible:
				close_window()
			else:
				open_window()
		elif k == KEY_F9 and (visible or cursor_mode):
			get_viewport().set_input_as_handled()
			if not visible:
				open_window()
			set_cursor_mode(not cursor_mode)
		elif k == KEY_ESCAPE and cursor_mode:
			get_viewport().set_input_as_handled()
			set_cursor_mode(false)
		elif k == KEY_F and (event as InputEventKey).ctrl_pressed and cursor_mode and visible:
			get_viewport().set_input_as_handled()
			if collapsed:
				toggle_collapsed()
			search.grab_focus()

func _on_head_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		_drag = mb.pressed
		_drag_off = get_global_mouse_position() - position
		if mb.double_click:
			toggle_collapsed()
		if not mb.pressed:
			_save_rect()
	elif event is InputEventMouseMotion and _drag:
		position = get_global_mouse_position() - _drag_off
		_clamp()

func _on_grip_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_resize = (event as InputEventMouseButton).pressed and not collapsed
		if not _resize:
			_save_rect()
	elif event is InputEventMouseMotion and _resize:
		var vp := get_viewport_rect().size
		size = Vector2(clampf(get_global_mouse_position().x - position.x, MIN_SIZE.x, vp.x - position.x),
			clampf(get_global_mouse_position().y - position.y, MIN_SIZE.y, vp.y - position.y))

func content_min_width() -> float:
	return (get_child(1) as Control).get_combined_minimum_size().x + 16.0

# ---------------------------------------------------------------- what is chosen in the window stays chosen
var _ui_was := {}
var _car_speed: Array = []            # the buttons ×1 … ×3

func _picked(l: ItemList, ids: Array) -> String:
	var s := l.get_selected_items()
	return String(ids[s[0]]) if not s.is_empty() and s[0] < ids.size() else ""

func _ui_state() -> Dictionary:
	return {"tab": ORDER[tabs.current_tab], "small": collapsed, "closed": has_meta("closed"), "npc": _picked(_npc_list, _npc_ids), "npc_n": int(_npc_count.value), "npc_b": _npc_behavior.selected,
		"npc_w": _npc_where.selected, "car": _picked(_car_list, _car_ids), "car_n": int(_car_count.value), "car_w": _car_where.selected, "car_in": _car_enter.button_pressed,
		"ammo_n": _ammo_amount.selected, "ammo": String(_ammo_ids[_ammo_target.selected]) if _ammo_target.selected >= 0 and _ammo_target.selected < _ammo_ids.size() else "",
		"sum": _amount.text, "stock_n": int(_e_count.value), "sort": mine.sort.selected, "fav": mine.only_fav.button_pressed}

func _ui_save() -> void:
	if tabs == null or world == null:
		return
	var s := _ui_state()
	if s != _ui_was:
		_ui_was = s
		Settings.data["cheat_ui"] = s
		Settings.save_config()

func _ui_restore() -> void:
	var s: Variant = Settings.g("cheat_ui")
	if s is Dictionary and not (s as Dictionary).is_empty():
		var d: Dictionary = s
		var pick := func(o: OptionButton, key: String) -> void:
			if d.has(key) and int(d[key]) >= 0 and int(d[key]) < o.item_count:
				o.select(int(d[key]))
		if ORDER.has(int(d.get("tab", 0))):
			show_tab(int(d.get("tab", 0)))
		for q: Array in [[_npc_list, _npc_ids, "npc"], [_car_list, _car_ids, "car"]]:
			var at := (q[1] as Array).find(String(d.get(q[2], "")))
			if at >= 0:
				(q[0] as ItemList).select(at)
				(q[0] as ItemList).ensure_current_is_visible.call_deferred()
		_npc_count.value = int(d.get("npc_n", 1))
		_car_count.value = int(d.get("car_n", 1))
		_e_count.value = int(d.get("stock_n", 10))
		_car_enter.button_pressed = bool(d.get("car_in", true))
		_amount.text = String(d.get("sum", ""))
		pick.call(_npc_behavior, "npc_b")
		pick.call(_npc_where, "npc_w")
		pick.call(_car_where, "car_w")
		pick.call(_ammo_amount, "ammo_n")
		pick.call(mine.sort, "sort")
		mine.only_fav.set_pressed_no_signal(bool(d.get("fav", false)))
		if String(d.get("ammo", "")) != "" and _ammo_ids.has(String(d["ammo"])):
			_ammo_target.select(_ammo_ids.find(String(d["ammo"])))
			_ammo_show()
		if bool(d.get("small", false)) != collapsed:
			toggle_collapsed()
		if bool(d.get("closed", false)):
			set_meta("closed", true)
			visible = false
	_ui_was = _ui_state()

func _exit_tree() -> void:
	_ui_save()

func _clamp() -> void:
	var vp := (get_parent() as Control).size if get_parent() is Control else get_viewport_rect().size
	size.x = clampf(size.x, MIN_SIZE.x, maxf(MIN_SIZE.x, vp.x))
	position = Vector2(clampf(position.x, 0.0, maxf(0.0, vp.x - size.x)), clampf(position.y, 0.0, maxf(0.0, vp.y - 40.0)))

func _restore_rect() -> void:
	var vp := (get_parent() as Control).size if get_parent() is Control and Device.mobile() else get_viewport_rect().size
	var r: Array = Settings.g("cheat_rect") if Settings.g("cheat_rect") is Array else []
	if r.size() == 4:
		position = Vector2(float(r[0]), float(r[1]))
		size = Vector2(float(r[2]), float(r[3]))
	else:
		# free corner: right side, below money/time and above the vehicle panel
		size = Vector2(390, clampf(vp.y - 245.0 - 180.0, 290.0, 560.0))
		position = Vector2(vp.x - size.x - 20.0, 245.0)
	_clamp()

func _save_rect() -> void:
	Settings.set_value("cheat_rect", [position.x, position.y, size.x, size.y if not collapsed else float(get_meta("full_h", size.y))], false)
	Settings.save_config()

func _on_message(text: String, ok: bool) -> void:
	status_l.text = ("✔ " if ok else "✖ ") + text
	status_l.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6) if ok else Color(1.0, 0.5, 0.45))

## keep toggles in sync with the game (another tab / outside changes)
func _sync_toggles() -> void:
	var state := {"god": world.god_mode, "police_off": cheats.police_off, "car_god": Vehicle.cheat_god, "stamina": cheats.inf_stamina,
		"invisible": cheats.invisible, "time_paused": Game.paused_time, "emp_mats": EmpireCheat.mats(), "emp_room": EmpireCheat.room()}
	for key in _toggles.keys():
		for c in _toggles[key]:
			var cb := c as CheckButton
			if cb.button_pressed != bool(state.get(key, false)):
				cb.set_pressed_no_signal(bool(state.get(key, false)))
	for b: Button in _car_speed:                       # the speed that is on is green
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color(0.55, 1.0, 0.65) if is_equal_approx(float(b.get_meta("x")), Vehicle.cheat_speed) else Color(0.8, 0.82, 0.9))

func _process(delta: float) -> void:
	if world == null:
		return
	# never cover the map / pause menu
	var overlay_open := world.hud.overlay != null and world.hud.overlay.visible
	if overlay_open and visible:
		modulate.a = 0.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif visible:
		modulate.a = 1.0
		mouse_filter = Control.MOUSE_FILTER_STOP
		# a menu/map that was opened meanwhile may have recaptured the mouse
		if cursor_mode and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE and not world.hud.menu_open():
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			if world.player:
				world.player.input_enabled = false
	_t -= delta
	if _t > 0.0 or not visible:
		return
	_t = 0.25
	mine.tick()
	if ORDER[tabs.current_tab] == 10:
		_e_tick()
	_money_l.text = "Баланс: $%s" % Cheats._fmt(Game.money)
	_npc_info.text = "Создано NPC: %d / %d" % [cheats.peds.size(), Cheats.MAX_PEDS]
	_car_info.text = "Создано транспорта: %d / %d" % [cheats.cars.size(), Cheats.MAX_CARS]
	_time_l.text = "Время: %s%s" % [Game.time_string(), "  (остановлено)" if Game.paused_time else ""]
	if not _time_slider.has_focus():
		_time_slider.set_meta("sync", true)
		_time_slider.value = snappedf(Game.time_hours, 0.25)
		_time_slider.remove_meta("sync")
	_sync_toggles()
	_ui_save()
