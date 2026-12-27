class_name SettingsPanel
extends PanelContainer
## Settings UI: graphics (presets + LOW-END PC + every option), sound, controls (rebinding), game.

signal closed

const QUALITY_NAMES := ["Очень низк.", "Низк.", "Средн.", "Высок.", "Ультра"]
var _rebinding := ""
var _rebind_btn: Button
var _info: Label

func _ready() -> void:
	theme = UIStyle.theme()
	# never wider / taller than the window (at 1280x720 it ran off the right edge: LOW-END PC was cut off)
	var vp := get_viewport_rect().size
	custom_minimum_size = Vector2(minf(820.0, vp.x - 40.0), minf(560.0, vp.y - 40.0))
	_center.call_deferred()
	var v := VBoxContainer.new()
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := UIStyle.label("НАСТРОЙКИ", 34, UIStyle.ACCENT, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UIStyle.button("✕ Закрыть", close))
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tabs)
	tabs.add_child(_graphics_tab() if not Device.mobile() else _phone_graphics_tab())
	tabs.add_child(_audio_tab())
	if Device.mobile():
		tabs.add_child(_touch_tab())
	tabs.add_child(_controls_tab())
	tabs.add_child(_game_tab())
	_info = UIStyle.label("", 16, Color(1, 0.85, 0.4))
	v.add_child(_info)
	# very bottom of the settings: the cheat window switch (off by default, saved in settings.cfg)
	var cheat_row := HBoxContainer.new()
	v.add_child(cheat_row)
	var cw := CheckButton.new()
	cw.name = "CheatWindowToggle"
	cw.text = "Окно читера"
	cw.add_theme_font_size_override("font_size", 19)
	cw.button_pressed = bool(Settings.g("cheat_window"))
	cw.toggled.connect(func(on: bool) -> void:
		Settings.set_value("cheat_window", on, false)
		Settings.save_config()
		Settings.changed.emit())
	cheat_row.add_child(cw)
	cheat_row.add_child(UIStyle.label("  в игре: F8 — показать/скрыть окно, F9 — курсор для работы с ним", 15, Color(0.7, 0.72, 0.8)))
	_update_info()

func close() -> void:
	Settings.save_config()
	closed.emit()
	queue_free()

func _update_info() -> void:
	var s := "Видеокарта: %s | Рендер: %s" % [RenderingServer.get_video_adapter_name(), "Vulkan (Forward+)" if Settings.current_renderer == "forward_plus" else "OpenGL (совместимость)"]
	if Settings.renderer_restart_needed():
		s += "   ⚠ Смена рендера вступит в силу после перезапуска игры"
	_info.text = s

func _scroll_tab(name: String) -> Array:
	var sc := ScrollContainer.new()
	sc.name = name
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 8)
	sc.add_child(g)
	return [sc, g]

func _row(g: GridContainer, label: String, ctl: Control) -> void:
	var l := UIStyle.label(label, 19)
	l.custom_minimum_size = Vector2(300, 0)
	g.add_child(l)
	ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_child(ctl)

func _option(options: Array, cur: int, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	for x in options:
		o.add_item(String(x))
	o.select(clampi(cur, 0, options.size() - 1))
	o.item_selected.connect(func(i: int) -> void:
		cb.call(i)
		Settings.apply()
		_update_info())
	return o

func _slider(v0: float, mn: float, mx: float, step: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = v0
	s.custom_minimum_size = Vector2(260, 24)
	s.value_changed.connect(func(x: float) -> void:
		cb.call(x)
		Settings.apply())
	return s

## centred on the screen, whatever position the caller gave (callers placed it at a fixed x = 420)
func _center() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	size = Vector2(minf(size.x, vp.x - 20.0), minf(size.y, vp.y - 20.0))
	global_position = ((vp - size) * 0.5).max(Vector2(10, 10))

func _graphics_tab() -> Control:
	var r := _scroll_tab("Графика")
	var g: GridContainer = r[1]
	var presets := HFlowContainer.new()   # wraps to a second line on narrow windows
	presets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for p in Settings.PRESETS:
		var pp: String = p
		var b := UIStyle.button(String(Settings.PRESET_NAMES[p]), func() -> void:
			Settings.apply_preset(pp)
			_rebuild(), 17)
		if Settings.g("preset") == p:
			b.add_theme_color_override("font_color", UIStyle.ACCENT2)
		presets.add_child(b)
	g.add_child(UIStyle.label("Пресет:", 19))
	g.add_child(presets)
	_row(g, "Текущий пресет", UIStyle.label(String(Settings.PRESET_NAMES.get(Settings.g("preset"), "Свои")), 19, UIStyle.ACCENT2))
	_row(g, "Режим экрана", _option(["Окно", "Полный экран (окно без рамки)", "Эксклюзивный полный экран"], int(Settings.g("fullscreen")),
		func(i: int) -> void: Settings.set_value("fullscreen", i, false)))
	_row(g, "Разрешение окна", _option(Settings.RESOLUTIONS, Settings.RESOLUTIONS.find(Settings.g("resolution")),
		func(i: int) -> void: Settings.set_value("resolution", Settings.RESOLUTIONS[i], false)))
	var rs_names := ["50%", "60%", "70%", "75%", "85%", "100%"]
	var rs_vals := [0.5, 0.6, 0.7, 0.75, 0.85, 1.0]
	var cur_rs := rs_vals.find(snappedf(float(Settings.g("render_scale")), 0.05))
	_row(g, "Масштаб 3D-рендера (FSR)", _option(rs_names, cur_rs if cur_rs >= 0 else 5, func(i: int) -> void: Settings.set_value("render_scale", rs_vals[i])))
	_row(g, "Динамическое разрешение (держать FPS)", _option(["Выкл", "Вкл"], 1 if Settings.g("dynamic_resolution") else 0,
		func(i: int) -> void: Settings.set_value("dynamic_resolution", i == 1, false)))
	var fps_names := ["30", "45", "60", "75", "120", "144", "Без ограничения"]
	_row(g, "Ограничение FPS", _option(fps_names, Settings.FPS_LIMITS.find(int(Settings.g("fps_limit"))), func(i: int) -> void: Settings.set_value("fps_limit", Settings.FPS_LIMITS[i], false)))
	_row(g, "Вертикальная синхронизация", _option(["Выкл", "Вкл"], 1 if Settings.g("vsync") else 0, func(i: int) -> void: Settings.set_value("vsync", i == 1, false)))
	_row(g, "Рендерер (после перезапуска)", _option(["Vulkan Forward+ (красиво)", "OpenGL Совместимость (быстро)"], 0 if Settings.g("renderer") == "forward_plus" else 1,
		func(i: int) -> void: Settings.set_value("renderer", "forward_plus" if i == 0 else "gl_compatibility", false)))
	_row(g, "Качество теней", _option(["Выкл"] + QUALITY_NAMES.slice(1), int(Settings.g("shadow_quality")), func(i: int) -> void: Settings.set_value("shadow_quality", i)))
	_row(g, "Дальность прорисовки", _option(QUALITY_NAMES, int(Settings.g("draw_distance")), func(i: int) -> void: Settings.set_value("draw_distance", i)))
	_row(g, "Качество текстур", _option(QUALITY_NAMES.slice(0, 4), int(Settings.g("texture_quality")), func(i: int) -> void: Settings.set_value("texture_quality", i)))
	_row(g, "Количество пешеходов", _option(QUALITY_NAMES, int(Settings.g("npc_density")), func(i: int) -> void: Settings.set_value("npc_density", i)))
	_row(g, "Плотность трафика", _option(QUALITY_NAMES, int(Settings.g("traffic_density")), func(i: int) -> void: Settings.set_value("traffic_density", i)))
	_row(g, "Качество отражений", _option(["Выкл", "Низк.", "Средн.", "Высок. (SSR)"], int(Settings.g("reflection_quality")), func(i: int) -> void: Settings.set_value("reflection_quality", i)))
	_row(g, "Качество освещения", _option(QUALITY_NAMES, int(Settings.g("lighting_quality")), func(i: int) -> void: Settings.set_value("lighting_quality", i)))
	_row(g, "Эффекты (дождь, свечение, туман)", _option(QUALITY_NAMES, int(Settings.g("effects_quality")), func(i: int) -> void: Settings.set_value("effects_quality", i)))
	_row(g, "Плотность растительности", _option(QUALITY_NAMES, int(Settings.g("vegetation_density")), func(i: int) -> void: Settings.set_value("vegetation_density", i)))
	_row(g, "Сглаживание", _option(["Выкл", "FXAA", "MSAA 2x", "TAA / MSAA 4x"], int(Settings.g("antialiasing")), func(i: int) -> void: Settings.set_value("antialiasing", i)))
	_row(g, "Occlusion culling", _option(["Выкл", "Вкл"], 1 if Settings.g("occlusion_culling") else 0, func(i: int) -> void: Settings.set_value("occlusion_culling", i == 1, false)))
	_row(g, "Показывать FPS", _option(["Нет", "Да"], 1 if Settings.g("show_fps") else 0, func(i: int) -> void: Settings.set_value("show_fps", i == 1, false)))
	return r[0]

## phones and tablets: steps of their own, nothing of what only a computer has
func _phone_graphics_tab() -> Control:
	var r := _scroll_tab("Графика")
	var g: GridContainer = r[1]
	var presets := HFlowContainer.new()
	presets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for p: String in Settings.PHONE_PRESETS:
		var pp := p
		var b := UIStyle.button(String(Settings.PRESET_NAMES[p]), func() -> void:
			Settings.apply_preset(pp)
			_rebuild(), 18)
		if Settings.phone_choice() == p:
			b.add_theme_color_override("font_color", UIStyle.ACCENT2)
		presets.add_child(b)
	g.add_child(UIStyle.label("Пресет:", 19))
	g.add_child(presets)
	_row(g, "Устройство", UIStyle.label("%s • %d ГБ" % [RenderingServer.get_video_adapter_name(), roundi(Settings.ram_gb())], 17, Color(0.75, 0.77, 0.84)))
	_row(g, "Подходит этому устройству", UIStyle.label(String(Settings.PRESET_NAMES[Settings.phone_fit()]), 19, UIStyle.ACCENT2))
	var fps := [30, 45, 60, 90, 120]
	_row(g, "Ограничение FPS", _option(fps.map(func(x: int) -> String: return str(x)), maxi(fps.find(int(Settings.g("fps_limit"))), 0), func(i: int) -> void: Settings.set_value("fps_limit", fps[i], false)))
	if Phone.me != null:
		_row(g, "Нагрев телефона", UIStyle.label(["в норме", "чуть тёплый", "тёплый", "горячий"][clampi(Phone.me.warmth(), 0, 3)], 19, UIStyle.ACCENT2))
	_row(g, "Беречь батарею и не греться", _option(["Выкл", "Вкл"], 1 if Settings.g("phone_cool") else 0, func(i: int) -> void: Settings.set_value("phone_cool", i == 1, false)))
	var rs := [0.5, 0.6, 0.7, 0.75, 0.85, 1.0]
	_row(g, "Чёткость картинки", _option(["50%", "60%", "70%", "75%", "85%", "100%"], maxi(rs.find(snappedf(float(Settings.g("render_scale")), 0.05)), 0), func(i: int) -> void: Settings.set_value("render_scale", rs[i])))
	_row(g, "Динамическое разрешение (держать FPS)", _option(["Выкл", "Вкл"], 1 if Settings.g("dynamic_resolution") else 0, func(i: int) -> void: Settings.set_value("dynamic_resolution", i == 1, false)))
	var q := QUALITY_NAMES.slice(0, 4)
	_row(g, "Качество теней", _option(["Выкл"] + QUALITY_NAMES.slice(1, 4), int(Settings.g("shadow_quality")), func(i: int) -> void: Settings.set_value("shadow_quality", i)))
	_row(g, "Дальность прорисовки", _option(q, int(Settings.g("draw_distance")), func(i: int) -> void: Settings.set_value("draw_distance", i)))
	_row(g, "Качество текстур", _option(q, int(Settings.g("texture_quality")), func(i: int) -> void: Settings.set_value("texture_quality", i)))
	_row(g, "Количество пешеходов", _option(q, int(Settings.g("npc_density")), func(i: int) -> void: Settings.set_value("npc_density", i)))
	_row(g, "Плотность трафика", _option(q, int(Settings.g("traffic_density")), func(i: int) -> void: Settings.set_value("traffic_density", i)))
	_row(g, "Качество отражений", _option(["Выкл", "Низк.", "Средн."], int(Settings.g("reflection_quality")), func(i: int) -> void: Settings.set_value("reflection_quality", i)))
	_row(g, "Качество освещения", _option(q, int(Settings.g("lighting_quality")), func(i: int) -> void: Settings.set_value("lighting_quality", i)))
	_row(g, "Эффекты (дождь, свечение, туман)", _option(q, int(Settings.g("effects_quality")), func(i: int) -> void: Settings.set_value("effects_quality", i)))
	_row(g, "Плотность растительности", _option(q, int(Settings.g("vegetation_density")), func(i: int) -> void: Settings.set_value("vegetation_density", i)))
	_row(g, "Сглаживание", _option(["Выкл", "Вкл"], 1 if int(Settings.g("antialiasing")) > 1 else 0, func(i: int) -> void: Settings.set_value("antialiasing", i * 2)))
	_row(g, "Показывать FPS", _option(["Нет", "Да"], 1 if Settings.g("show_fps") else 0, func(i: int) -> void: Settings.set_value("show_fps", i == 1, false)))
	return r[0]

func _touch_slider(g: GridContainer, text: String, key: String, mn: float, mx: float) -> void:
	_row(g, text, _slider(float(Touch.cfg(key)), mn, mx, 0.05, func(x: float) -> void: Touch.put(key, x)))

func _touch_choice(g: GridContainer, text: String, key: String, names: Array, vals: Array) -> void:
	_row(g, text, _option(names, maxi(vals.find(Touch.cfg(key)), 0), func(i: int) -> void:
		Touch.put(key, vals[i])
		if key == "rotate":
			Phone.turn()))

func _touch_tab() -> Control:
	var r := _scroll_tab("Мобильное управление")
	var g: GridContainer = r[1]
	_row(g, "Расположение и размер кнопок", UIStyle.button("Настроить…", func() -> void: TouchEditor.open(self), 19))
	_touch_choice(g, "Руль", "steer", ["Кнопки ◂ ▸", "Рулевое колесо", "Наклон телефона"], ["buttons", "wheel", "tilt"])
	_row(g, "Наклон: держу телефон ровно", UIStyle.button("Запомнить положение", func() -> void: Touch.put("tilt_zero", TouchControls.tilt_angle()), 19))
	_touch_choice(g, "Наклон в другую сторону", "tilt_flip", ["Нет", "Да"], [false, true])
	_touch_slider(g, "Чувствительность наклона", "tilt_sens", 0.4, 2.5)
	_touch_slider(g, "Чувствительность руля", "steer_sens", 0.4, 2.5)
	_touch_slider(g, "Чувствительность педалей", "pedal_sens", 0.3, 3.0)
	_touch_slider(g, "Чувствительность камеры", "cam_sens", 0.3, 3.0)
	_touch_slider(g, "Чувствительность джойстика", "stick_sens", 0.5, 2.0)
	_touch_choice(g, "Джойстик", "stick_fixed", ["Появляется под пальцем", "Стоит на месте"], [false, true])
	_touch_choice(g, "Бег: отвести джойстик подальше", "auto_run", ["Нет", "Да"], [false, true])
	_touch_slider(g, "Размер кнопок", "size", 0.7, 1.5)
	_touch_slider(g, "Расстояние между кнопками", "spread", 0.85, 1.35)
	_row(g, "Прозрачность кнопок", _slider(1.0 - float(Touch.cfg("opacity")), 0.0, 0.85, 0.05, func(x: float) -> void: Touch.put("opacity", 1.0 - x)))
	_touch_choice(g, "Буквы клавиш на кнопках", "badges", ["Нет", "Да"], [false, true])
	_touch_choice(g, "Вибрация", "vibration", ["Нет", "Да"], [false, true])
	_touch_choice(g, "Чем играть", "input", ["Само: экран, геймпад или клавиатура", "Экран", "Геймпад", "Клавиатура и мышь"], ["auto", "touch", "pad", "keys"])
	_touch_choice(g, "Поворот экрана", "rotate", ["Только горизонтально", "Как держу телефон"], ["landscape", "any"])
	_row(g, "Размер интерфейса", _slider(float(Touch.cfg("ui_scale")), 0.8, 1.3, 0.05, func(x: float) -> void:
		Touch.put("ui_scale", x)
		UIFit.scale_now.call_deferred()))
	g.add_child(UIStyle.label("", 10))
	g.add_child(UIStyle.button("Сбросить управление", func() -> void:
		Touch.reset()
		UIFit.scale_now()
		_rebuild()))
	return r[0]

func _audio_tab() -> Control:
	var r := _scroll_tab("Звук")
	var g: GridContainer = r[1]
	for k in [["vol_master", "Общая громкость"], ["vol_music", "Музыка меню"], ["vol_radio", "Радио"], ["vol_sfx", "Эффекты"], ["vol_voice", "Голоса"], ["vol_ambient", "Окружение"]]:
		var key: String = k[0]
		_row(g, k[1], _slider(float(Settings.g(key)), 0.0, 1.0, 0.05, func(x: float) -> void: Settings.set_value(key, x, false)))
	_row(g, "Субтитры", _option(["Выкл", "Вкл"], 1 if Settings.g("subtitles") else 0, func(i: int) -> void: Settings.set_value("subtitles", i == 1, false)))
	return r[0]

func _controls_tab() -> Control:
	var r := _scroll_tab("Управление")
	var g: GridContainer = r[1]
	for a in Settings.ACTIONS:
		var action: String = a[0]
		var b := Button.new()
		b.text = Settings.binding_text(action)
		b.pressed.connect(func() -> void:
			_rebinding = action
			_rebind_btn = b
			b.text = "Нажмите клавишу...")
		_row(g, a[1], b)
	g.add_child(UIStyle.label("", 10))
	g.add_child(UIStyle.button("Сбросить управление", func() -> void:
		Settings.reset_bindings()
		_rebuild()))
	return r[0]

func _game_tab() -> Control:
	var r := _scroll_tab("Игра")
	var g: GridContainer = r[1]
	_row(g, "Язык / Language", UIStyle.button(Lang.name_of(), func() -> void: LanguagePanel.open(self), 19))
	_row(g, "Чувствительность мыши", _slider(float(Settings.g("mouse_sens")), 0.05, 1.0, 0.01, func(x: float) -> void: Settings.set_value("mouse_sens", x, false)))
	_row(g, "Инверсия оси Y", _option(["Нет", "Да"], 1 if Settings.g("invert_y") else 0, func(i: int) -> void: Settings.set_value("invert_y", i == 1, false)))
	_row(g, "Яркость ночи", _option(["Тёмная ночь", "Светлее", "Очень светло"], int(Settings.g("night_brightness")),
		func(i: int) -> void: Settings.set_value("night_brightness", i, false)))
	_row(g, "Поле зрения (FOV)", _slider(float(Settings.g("fov")), 55.0, 100.0, 1.0, func(x: float) -> void: Settings.set_value("fov", x, false)))
	_row(g, "Уровень жестокости", _option(["Минимальный (почти без крови)", "Низкий", "Средний", "Высокий", "Максимальный (очень много крови)"],
		int(Settings.g("violence")), func(i: int) -> void:
			Settings.set_value("violence", i, false)
			Blood.trim()))
	return r[0]

func _input(event: InputEvent) -> void:
	if _rebinding == "":
		return
	if event is InputEventKey and (event as InputEventKey).pressed:
		get_viewport().set_input_as_handled()
		if (event as InputEventKey).physical_keycode != KEY_ESCAPE:
			Settings.rebind(_rebinding, event)
		_rebind_btn.text = Settings.binding_text(_rebinding)
		_rebinding = ""
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		get_viewport().set_input_as_handled()
		Settings.rebind(_rebinding, event)
		_rebind_btn.text = Settings.binding_text(_rebinding)
		_rebinding = ""

func _rebuild() -> void:
	var p := get_parent()
	var np := SettingsPanel.new()
	for c in closed.get_connections():
		np.closed.connect(c["callable"])
	p.add_child(np)
	np.position = position
	np.anchors_preset = anchors_preset
	queue_free()
