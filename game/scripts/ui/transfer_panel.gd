class_name TransferPanel
extends Control
## «Перенос сохранений»: the saves of other versions of the game found on this computer, one button to take each over,
## a copy of everything for another computer.

signal closed

var _list: VBoxContainer
var _note: Label
var _found := []

static func open(parent: Node) -> TransferPanel:
	var p := TransferPanel.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(p)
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
		mc.add_theme_constant_override(m, 40)
	add_child(mc)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 1000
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
	v.add_child(UIStyle.label("ПЕРЕНОС СОХРАНЕНИЙ", 32, UIStyle.ACCENT, true))
	var t := UIStyle.label("Игра ищет сохранения прошлых версий сама: рядом с собой, в загрузках, на рабочем столе. Ничего не стирается: то, что было в слоте, остаётся в папке saves/backup.", 17, Color(0.78, 0.78, 0.84))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	sc.add_child(_list)
	_note = UIStyle.label("", 18, UIStyle.ACCENT2)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_note)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	h.add_child(UIStyle.button("Копия для другого компьютера", _export, 18))
	h.add_child(UIStyle.button("Папка сохранений", func() -> void: OS.shell_open(ProjectSettings.globalize_path(Settings.saves_dir)), 18))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(gap)
	h.add_child(UIStyle.button("Закрыть", close, 18))
	fill()

func fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	_found = SaveTransfer.find(Settings.base_dir, SaveTransfer.usual_places())
	if _found.is_empty():
		var none := UIStyle.label("Других версий игры с сохранениями не найдено. Если они лежат в другом месте, положите папку старой игры рядом с этой и откройте окно снова.", 19)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_child(none)
		return
	for src: Dictionary in _found:
		var row := HBoxContainer.new()
		_list.add_child(row)
		var l := UIStyle.label("%s%s" % ["Личная копия сохранений" if src["mirror"] else "Папка с игрой", "  •  версия " + String(src["version"]) if String(src["version"]) != "" else ""], 22, Color.WHITE, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(UIStyle.button("Перенести всё", _all.bind(src), 18))
		var path := UIStyle.label(String(src["base"]), 14, Color(0.6, 0.6, 0.68))
		path.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		path.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		_list.add_child(path)
		for s in src["saves"]:
			var q: Dictionary = src["saves"][s]
			var r2 := HBoxContainer.new()
			_list.add_child(r2)
			var tx := UIStyle.label("%s  —  %s  —  $%s  —  %s  —  машин: %d" % ["Автосохранение" if int(s) == 0 else "Слот %d" % int(s), q["at"], Life.fmt(int(q["money"])), Game.save_progress_text({"story_index": q["story"]}), int(q["cars"])], 18, Color(0.86, 0.86, 0.9))
			tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r2.add_child(tx)
			r2.add_child(UIStyle.button("Перенести", _one.bind(String(q["path"])), 16))
		var gap := Control.new()
		gap.custom_minimum_size.y = 12
		_list.add_child(gap)

func _all(src: Dictionary) -> void:
	var r := SaveTransfer.take_all(src, Settings.saves_dir)
	SaveTransfer.take_config(String(src["base"]), Settings.base_dir)
	_note.text = "Перенесено сохранений: %d." % int(r[0]) if int(r[1]) == 0 else "Перенесено: %d. Не хватило свободных слотов: %d — перенесите их по одному." % [int(r[0]), int(r[1])]
	if int(r[0]) == 0 and int(r[1]) == 0:
		_note.text = "Эти сохранения уже здесь."

func _one(path: String) -> void:
	var slot := -1
	for k in range(1, SaveTransfer.SLOTS):
		if not FileAccess.file_exists(Game.save_path(k)):
			slot = k
			break
	if slot < 0:
		# all taken: the oldest of the five gives way (a copy of it stays in saves/backup)
		var t := INF
		for k2 in range(1, SaveTransfer.SLOTS):
			var m := float(FileAccess.get_modified_time(Game.save_path(k2)))
			if m < t:
				t = m
				slot = k2
	_note.text = ("Сохранение перенесено в слот %d." % slot) if SaveTransfer.take(path, Settings.saves_dir, slot) else "Не получилось: файл повреждён или диск полон."

func _export() -> void:
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	var out := SaveTransfer.export_to(dir if dir != "" else ProjectSettings.globalize_path("user://"), Settings.base_dir)
	_note.text = "Сначала сохраните игру хотя бы раз." if out == "" else "Готово: %s — эту папку положите рядом с игрой на другом компьютере." % out

func close() -> void:
	closed.emit()
	queue_free()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
