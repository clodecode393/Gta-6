class_name LanguagePanel
extends Control
## The language of the game: all languages it brings along with a search field, packs of the player and a table for
## translating into any other language of the world.

signal closed

var _list: GridContainer
var _find: LineEdit
var _name: LineEdit
var _note: Label

static func open(parent: Node) -> LanguagePanel:
	var p := LanguagePanel.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	# over everything, also from the settings window inside the game
	var cl := CanvasLayer.new()
	cl.layer = 90
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(cl)
	cl.add_child(p)
	p.tree_exited.connect(cl.queue_free)
	return p

func _ready() -> void:
	theme = UIStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for m in ["margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(m, 36)
	add_child(mc)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = minf(1000.0, Device._view().x - 30.0)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.09, 1.0)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(20)
	p.add_theme_stylebox_override("panel", sb)
	mc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(UIStyle.label("ЯЗЫК / LANGUAGE", 32, UIStyle.ACCENT, true))
	_find = LineEdit.new()
	_find.placeholder_text = "Найти язык / Find a language"
	_find.text_changed.connect(func(_t: String) -> void: _fill())
	v.add_child(_find)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_list = GridContainer.new()
	_list.columns = 3 if Device._view().x > 900.0 else 2
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	_note = UIStyle.label("Перевод сделан программой, возможны неточности. Русский текст — оригинал.", 16, Color(0.7, 0.7, 0.76))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_note)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	_name = LineEdit.new()
	_name.placeholder_text = "Название языка"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_name)
	h.add_child(UIStyle.button("Добавить свой язык", _make, 18))
	h.add_child(UIStyle.button("Папка языков", func() -> void:
		DirAccess.make_dir_recursive_absolute(Lang.dir())
		OS.shell_open(ProjectSettings.globalize_path(Lang.dir())), 18))
	var b := UIStyle.button("Закрыть", close, 22)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	_fill()

func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	var rows := Lang.own() + Lang.built_in()
	var mine := Lang.system()
	rows.sort_custom(func(a: Array, b: Array) -> bool: return _rank(a, mine) < _rank(b, mine))
	var q := _find.text.strip_edges().to_lower()
	for x: Array in rows:
		var foreign := String(x[3]) if x.size() > 3 else "свой язык"
		if q != "" and not (" ".join(PackedStringArray(x)).to_lower().contains(q)):
			continue
		var c := String(x[0])
		var b := UIStyle.button("%s\n%s" % [x[1], foreign], choose.bind(c), 18)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("code", c)
		if c == Lang.code:
			b.add_theme_color_override("font_color", UIStyle.ACCENT2)
		_list.add_child(b)

func _rank(x: Array, mine: String) -> int:
	var c := String(x[0])
	if c == Lang.code:
		return 0
	return 1 if c == mine else (2 if c.begins_with("own_") else 3 + Lang.built_in().find(x))

func choose(c: String) -> void:
	Settings.set_value("language", c, false)
	Settings.save_config()
	Lang.use(c)
	_fill()

func _make() -> void:
	var err := Lang.make_template(_name.text)
	if err != "":
		_note.text = err
		return
	_note.text = "Готово: заполните третий столбец таблицы «%s.csv» (Excel или Блокнот) и выберите язык в списке." % _name.text.strip_edges().validate_filename()
	_fill()

func close() -> void:
	closed.emit()
	queue_free()

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
