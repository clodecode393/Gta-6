extends Node
## Entry point: main menu, character creation, loading screen, game session lifecycle.

const TIPS := [
	"Совет: в режиме LOW-END PC игра использует OpenGL и минимальную нагрузку — для слабых видеокарт.",
	"Совет: оторваться от полиции проще в переулках и туннелях — уйдите из зоны поиска.",
	"Совет: перекраска в мастерской сбрасывает розыск, если полиция вас не видит.",
	"Совет: купленная недвижимость — новая точка сохранения, а бизнесы приносят доход каждый день.",
	"Совет: 30 золотых ракушек спрятаны по всему острову. Каждая — $500.",
	"Совет: положите свои MP3/OGG в папку assets/music рядом с игрой — это «Своё радио».",
	"Совет: в такси нажмите J, чтобы подработать таксистом.",
	"Совет: телефон (Tab) — вызов механика, такси, кошелёк и задания.",
]

var menu: Control
var world: GameWorld
var loading: Control
var load_bar: ProgressBar
var load_label: Label
var autotest := ""

func _ready() -> void:
	add_to_group("main")
	if OS.get_cmdline_user_args().has("--server"):
		var srv := NetServer.new()      # (the online server: the same program without a picture)
		srv.name = "NetServer"
		add_child(srv)
		get_tree().auto_accept_quit = false
		if not srv.start(OS.get_cmdline_user_args()):
			get_tree().quit(1)
		return
	get_tree().root.theme = UIStyle.theme()
	if Device.mobile():
		add_child(UIFit.new())
		add_child(Phone.new())
	var lowend_arg := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			autotest = a.split("=")[1]
			if autotest == "@file":      # (the test build for a telephone: which test comes next is written into its folder)
				autotest = FileAccess.get_file_as_string("user://autotest").strip_edges()
		elif a.begins_with("--lang="):
			Lang.use(a.split("=")[1])
		elif a == "--lowend":
			lowend_arg = true
	if lowend_arg:
		if Settings.g("preset") != "lowend":
			Settings.apply_preset("lowend")
		Settings.data["auto_lowend_checked"] = true
		Settings.save_config()
	elif Settings.first_run and not bool(Settings.g("auto_lowend_checked")):
		var p := Settings.auto_detect()
		print("[settings] first run, auto preset: ", p, " renderer: ", Settings.g("renderer"))
		if Settings.g("renderer") == "gl_compatibility" and Settings.current_renderer == "forward_plus" and not OS.has_feature("editor") and autotest == "":
			# override.cfg was written next to the exe: restart once so the faster renderer is used
			OS.set_restart_on_exit(true, OS.get_cmdline_args())
			get_tree().quit()
			return
	elif not SaveTransfer.taken.is_empty() and autotest == "" and Settings.renderer_restart_needed():
		# the settings of the older version came along with another renderer: the same once
		OS.set_restart_on_exit(true, OS.get_cmdline_args())
		get_tree().quit()
		return
	if autotest != "":
		var script := "res://scripts/core/autotest.gd"
		if autotest.begins_with("qa_"):
			script = "res://scripts/core/qa_test.gd"
		elif autotest.begins_with("life_"):
			script = "res://scripts/core/life_test.gd"
		elif autotest.begins_with("emp_"):
			script = "res://scripts/core/empire_test.gd"
		elif autotest.begins_with("race_"):
			script = "res://scripts/core/race_test.gd"
		elif autotest.begins_with("isle_") or autotest.begins_with("air_"):
			script = "res://scripts/core/isle_test.gd"
		elif autotest.begins_with("sky_"):
			script = "res://scripts/core/sky_test.gd"
		elif autotest.begins_with("cargo_"):
			script = "res://scripts/core/cargo_test.gd"
		elif autotest.begins_with("upd_"):
			script = "res://scripts/core/update_test.gd"
		elif autotest.begins_with("mob_"):
			script = "res://scripts/core/mobile_test.gd"
		elif autotest.begins_with("mega_"):
			script = "res://scripts/core/mega_test.gd"
		elif autotest.begins_with("energo_"):
			script = "res://scripts/core/energo_test.gd"
		elif autotest.begins_with("region_"):
			script = "res://scripts/core/region_test.gd"
		elif autotest.begins_with("coast_"):
			script = "res://scripts/core/coast_test.gd"
		elif autotest.begins_with("hq_"):
			script = "res://scripts/core/hq_test.gd"
		elif autotest.begins_with("nat_"):
			script = "res://scripts/core/natpark_test.gd"
		elif autotest.begins_with("resort_"):
			script = "res://scripts/core/resort_test.gd"
		elif autotest.begins_with("manor_"):
			script = "res://scripts/core/manor_test.gd"
		elif autotest.begins_with("expo_"):
			script = "res://scripts/core/expo_test.gd"
		elif autotest.begins_with("atl_"):
			script = "res://scripts/core/atelier_test.gd"
		elif autotest.begins_with("robo_"):
			script = "res://scripts/core/robo_test.gd"
		elif autotest.begins_with("ski_"):
			script = "res://scripts/core/ski_test.gd"
		elif autotest.begins_with("under_"):
			script = "res://scripts/core/under_test.gd"
		elif autotest.begins_with("space_"):
			script = "res://scripts/core/space_test.gd"
		elif autotest.begins_with("pile_"):
			script = "res://scripts/core/pile_test.gd"
		elif autotest.begins_with("town_"):
			script = "res://scripts/core/town_test.gd"
		elif autotest.begins_with("resc_"):
			script = "res://scripts/core/rescue_test.gd"
		elif autotest.begins_with("fix_"):
			script = "res://scripts/core/fix_test.gd"
		elif autotest.begins_with("x_"):
			script = "res://scripts/core/cross_test.gd"
		elif autotest.begins_with("net_"):
			script = "res://scripts/core/net_test.gd"
		elif autotest.begins_with("bus_"):
			script = "res://scripts/core/street_test.gd"
		elif autotest.begins_with("rail_"):
			script = "res://scripts/core/rail_test.gd"
		elif autotest.begins_with("sea_"):
			script = "res://scripts/core/sea_test.gd"
		elif autotest.begins_with("firm_"):
			script = "res://scripts/core/firm_test.gd"
		elif autotest == "monkey":
			script = "res://scripts/core/monkey_test.gd"
		elif autotest == "geom":
			script = "res://scripts/core/geom_test.gd"
		var t: Node = load(script).new()
		add_child(t)
		return
	var cw := CrashWatch.new()
	cw.name = "CrashWatch"
	add_child(cw)
	show_menu()
	_look_at_files()
	if CrashWatch.crashed_last_time:
		_crash_notice.call_deferred()
	elif UpdatesPanel.unseen():
		_updates(true)      # the first start after an update

var _cloud_asked := false
func _process(_d: float) -> void:
	if _cloud_asked or autotest != "" or not is_instance_valid(menu) or not NetCloud.on() or Net.me.is_empty():
		return
	_cloud_asked = true
	var n := Game.latest_slot()
	var ask := await NetCloud.sync()
	if not is_instance_valid(menu):
		return
	if not ask.is_empty():
		CloudPanel.open(self)
	elif n < 0 and Game.latest_slot() >= 0 and not is_instance_valid(_window):
		_clear_menu()       # (the saves of the other device are here: „Continue" appears)
		show_menu()

## the files of the game: their sizes at every start, their contents once for every version
func _look_at_files() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if Boot.note == "back" and is_instance_valid(menu):
		_text_panel("ОБНОВЛЕНИЯ", ["Обновление не запустилось. Возвращена прежняя версия игры."])
		Boot.note = ""
	Updater.fine()       # (the menu is on the screen: a new version has proved that it runs)
	var full := String(Settings.g("checked_files")) != Settings.game_version()
	var th := Thread.new()
	th.start(func() -> Array: return Integrity.check(full))
	while th.is_alive():
		await get_tree().process_frame
	var bad: Array = th.wait_to_finish()
	if bad.is_empty():
		if full:
			Settings.data["checked_files"] = Settings.game_version()
			Settings.save_config()
	elif is_instance_valid(menu):
		_text_panel("ПРОБЛЕМА С ФАЙЛАМИ ИГРЫ", Integrity.words(bad))

## shown once after a session that ended abruptly
func _crash_notice() -> void:
	if not is_instance_valid(menu):
		return
	var p := _text_panel("ИГРА ЗАКРЫЛАСЬ АВАРИЙНО", [
		"В прошлый раз игра закрылась не через меню — скорее всего, сбой видеодрайвера или нехватка памяти.",
		"Подробности записаны в журналы (папка logs): godot.log — ошибки движка, status.log — что происходило в игре каждые 15 секунд.",
		"Если это повторяется: обновите драйвер видеокарты, выберите пресет «Низкие» или режим LOW-END PC (OpenGL) в настройках графики.",
		"Пришлите оба файла разработчику — по ним видно причину."])
	var b := UIStyle.button("Открыть папку с журналами", func() -> void: OS.shell_open(CrashWatch.log_dir()))
	var v := p.get_child(0) as VBoxContainer
	v.add_child(b)
	v.move_child(b, v.get_child_count() - 2)

func show_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.play_music("menu_theme", -6.0)
	Audio.stop_all_ambient()
	Audio.radio_enable(false)
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.theme = UIStyle.theme()
	add_child(menu)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	vec2 uv = UV;
	float t = TIME * 0.05;
	vec3 top = vec3(0.08, 0.03, 0.18);
	vec3 mid = vec3(0.95, 0.35, 0.45);
	vec3 low = vec3(1.0, 0.72, 0.35);
	vec3 c = mix(top, mid, smoothstep(0.0, 0.62, uv.y));
	c = mix(c, low, smoothstep(0.55, 0.75, uv.y));
	float sun = smoothstep(0.17, 0.16, length((uv - vec2(0.702, 0.62)) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0)));
	c = mix(c, vec3(1.0, 0.9, 0.6), sun * step(uv.y, 0.7));
	// skyline silhouette
	float x = uv.x * 40.0 + t * 8.0;
	float h = 0.55 + 0.12 * fract(sin(floor(x) * 12.9898) * 43758.5453) + 0.08 * step(0.85, fract(sin(floor(x * 0.5) * 78.233) * 43758.5453));
	float win = step(0.6, fract(sin(dot(floor(uv * vec2(160.0, 90.0)), vec2(12.9898, 78.233))) * 43758.5453)) * 0.6;
	if (uv.y > h && uv.y < 0.78) c = mix(vec3(0.05, 0.02, 0.09), vec3(1.0, 0.85, 0.5), win * step(0.0, sin(TIME * 0.3 + x)) * 0.25 + win * 0.15);
	// sea
	if (uv.y > 0.78) {
		float w = sin(uv.x * 80.0 + TIME * 2.0 + uv.y * 200.0) * 0.5 + 0.5;
		c = mix(vec3(0.1, 0.06, 0.2), vec3(0.95, 0.5, 0.45), w * 0.25 * (1.0 - (uv.y - 0.78) * 3.0));
	}
	COLOR = vec4(c, 1.0);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	bg.material = m
	menu.add_child(bg)
	var small := Device.mobile()
	var safe := Device.safe() if small else Rect2()
	var title := UIStyle.label("САН-МИРАДО", 110 if not small else 72, Color(1, 1, 1), true, 18 if not small else 12)
	title.position = Vector2(70, 50) if not small else safe.position + Vector2(24, 10)
	menu.add_child(title)
	var sub := UIStyle.label("ОТКРЫТЫЙ МИР  •  ГОРОД ВОЗМОЖНОСТЕЙ", 26, Color(1.0, 0.85, 0.6), false, 6)
	sub.position = Vector2(78, 185) if not small else safe.position + Vector2(28, 100)
	if small:
		sub.add_theme_font_size_override("font_size", 20)
	menu.add_child(sub)
	var v: Container = VBoxContainer.new()
	v.position = Vector2(80, 235)
	v.add_theme_constant_override("separation", 7)
	if small:                       # (two columns: large enough for a thumb, none of them under the edge)
		v.free()
		v = GridContainer.new()
		(v as GridContainer).columns = 2
		v.add_theme_constant_override("h_separation", 12)
		v.add_theme_constant_override("v_separation", 10)
		v.position = safe.position + Vector2(24, 142)
	menu.add_child(v)
	var has_save := Game.latest_slot() >= 0
	var btns := [["Новая игра", _new_game]]
	if has_save:
		btns.insert(0, ["Продолжить", func() -> void: _continue(Game.latest_slot())])
	btns.append(["Мультиплеер", open_multiplayer])
	btns.append(["Загрузить", _load_menu])
	btns.append(["Обновления", _updates])
	btns.append(["Настройки", _open_settings])
	btns.append(["Управление", _controls])
	btns.append(["Об игре", _about])
	btns.append(["Выход", quit_game])
	for b in btns:
		var cb: Callable = b[1]
		var btn := UIStyle.button(String(b[0]), cb, 23)      # (nine of them fit on a 720 px screen)
		btn.custom_minimum_size = Vector2(360, 42) if not small else Vector2(minf(330.0, safe.size.x * 0.5 - 36.0), 60)
		if String(b[0]) == "Мультиплеер":
			btn.add_theme_color_override("font_color", UIStyle.ACCENT2)
			btn.add_theme_font_size_override("font_size", 26)
		v.add_child(btn)
	# a language with tall letters (Burmese): a little smaller, so that the last button does not end up under the edge
	var fit := func() -> void:
		if is_instance_valid(v) and v.is_inside_tree():
			v.scale = Vector2.ONE * clampf((v.get_viewport_rect().size.y - v.position.y - 40.0) / maxf(v.get_combined_minimum_size().y, 1.0), 0.5, 1.0)
	v.minimum_size_changed.connect(fit)
	fit.call_deferred()
	var info := UIStyle.label("Версия %s  •  Графика: %s  •  %s" % [UpdatesPanel.version(), Settings.PRESET_NAMES.get(Settings.g("preset"), "?"), RenderingServer.get_video_adapter_name()], 16, Color(1, 1, 1, 0.7))
	info.anchor_top = 1.0
	info.offset_top = -36
	info.offset_left = 20 + safe.position.x
	menu.add_child(info)
	if not SaveTransfer.taken.is_empty():
		var tk := UIStyle.label("Сохранения прошлой версии перенесены сюда: %d. Настройки тоже." % int(SaveTransfer.taken["n"]), 18, UIStyle.ACCENT2)
		tk.anchor_top = 1.0
		tk.offset_top = -66
		tk.offset_left = 20
		menu.add_child(tk)
	var lang := UIStyle.button("Язык / Language: %s" % Lang.name_of(), func() -> void: LanguagePanel.open(menu), 20)
	lang.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	lang.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	menu.add_child(lang)

func _clear_menu() -> void:
	if is_instance_valid(menu):
		menu.queue_free()
	menu = null

func _open_settings() -> void:
	if is_instance_valid(_window):
		_window.queue_free()
	var sp := SettingsPanel.new()
	sp.position = Vector2(440, 60)
	# only the background stays behind the settings window (the title and the buttons showed through it)
	var hidden: Array[CanvasItem] = []
	for c in menu.get_children():
		if c is CanvasItem and (c as CanvasItem).visible and not c is ColorRect and not c is SettingsPanel:
			(c as CanvasItem).visible = false
			hidden.append(c)
	sp.closed.connect(func() -> void:
		for c in hidden:
			if is_instance_valid(c):
				c.visible = true)
	menu.add_child(sp)

var _window: Control

## a window over the main menu takes the place of the one that is open ("Загрузить" clicked five times gave five)
func _show_window(p: Control) -> void:
	if is_instance_valid(_window):
		_window.queue_free()
	_window = p
	menu.add_child(p)

## text panel centred on the screen, lines wrapped to the window width (fixed x = 460 ran off a 1280 px screen)
func _text_panel(title: String, lines: Array) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()   # opaque: the menu buttons showed through the text
	sb.bg_color = Color(0.06, 0.06, 0.09, 0.97)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(18)
	sb.border_color = Color(1.0, 0.35, 0.55, 0.6)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	_show_window(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(UIStyle.label(title, 30, UIStyle.ACCENT, true))
	var vp := get_viewport().get_visible_rect().size
	var into := v
	if Device.mobile():       # (long texts scroll, the button below them stays in sight)
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		v.add_child(sc)
		into = VBoxContainer.new()
		into.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(into)
		(func() -> void:
			if is_instance_valid(sc) and is_instance_valid(into):
				sc.custom_minimum_size = Vector2(into.get_combined_minimum_size().x + 14.0, minf(into.get_combined_minimum_size().y, get_viewport().get_visible_rect().size.y - 170.0))
				p.size = Vector2.ZERO).call_deferred()
	for l in lines:
		var lb := UIStyle.label(String(l), 19)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.custom_minimum_size = Vector2(minf(900.0, vp.x - 120.0), 0)
		into.add_child(lb)
	v.add_child(UIStyle.button("Закрыть", p.queue_free))
	(func() -> void:
		if is_instance_valid(p):
			var vs := get_viewport().get_visible_rect().size
			p.position = ((vs - p.size) * 0.5).max(Vector2(10, 10))).call_deferred()
	return p

func _controls() -> void:
	if Device.mobile():
		_text_panel("УПРАВЛЕНИЕ", ["Слева — джойстик: он появляется под пальцем. Отведите его подальше, чтобы бежать. Справа проведите пальцем, чтобы повернуть камеру.",
			"Кнопки меняются сами: пешком, с оружием, за рулём, в вертолёте, в самолёте, на лодке. Буква на кнопке — клавиша из подсказок: «[E] …» значит кнопка с буквой E.",
			"Когда рядом есть дело — дверь, магазин, работа, — внизу появляется большая кнопка с его названием.",
			"Машина: справа педали газа и тормоза. Держите тормоз после остановки — машина поедет назад, кнопка R едет назад сразу. Рядом ручник. Руль: кнопки, рулевое колесо или наклон телефона — выбирается в настройках.",
			"Вертолёт: джойстик — наклон, стрелки — выше и ниже. Самолёт: стрелки — тяга, джойстик — нос и крылья, рядом шасси и закрылки.",
			"«…» — остальное: радио, поворотники, сохранение, чат и «Скрыть всё» для красивых снимков. Касание экрана вернёт кнопки.",
			"Кнопки можно двигать и менять их размер: Настройки → Мобильное управление → Расположение и размер кнопок.",
			"Геймпад, клавиатура и мышь тоже подходят: как только вы их тронете, кнопки с экрана уйдут."])
		return
	_text_panel("УПРАВЛЕНИЕ", ["Пешком: WASD — ходьба, Shift — бег/спринт, Alt — шаг, Пробел — прыжок, C — присесть",
		"ЛКМ — атака/выстрел/бросок, ПКМ — прицел, R — перезарядка, колесо/1/3 — оружие. С огнестрельным оружием персонаж смотрит туда же, куда камера, прицел всегда на экране",
		"G — взорвать мины C4. РПГ: держите ПКМ на вертолёте или машине — рамка покраснеет, ракета сама наведётся. Гранаты летят туда, куда смотрит прицел",
		"Поезд: на платформе станции E — подождать/сесть, на следующих станциях E — выйти",
		"F — сесть/выйти из транспорта (угон, если внутри водитель), E — действие/разговор/вход",
		"Машина: W — газ, S — тормоз/назад, A/D — руль, Пробел — ручник, H — сигнал (сирена у полиции)",
		"L — фары, Z/X — поворотники, N/. — радио, V — камера (в т.ч. вид из салона), B — взгляд назад",
		"Мотоцикл/велосипед: Shift — вилли, в воздухе сальто назад; Ctrl — стоппи, в воздухе сальто вперёд; A/D и Q/E в воздухе — повороты и бочка; Пробел на велосипеде — банни-хоп",
		"Вертолёт: Shift/Ctrl — вверх/вниз, W/S — наклон, A/D — поворот, Q/E — крен",
		"Самолёт: Shift/Ctrl — тяга, W/S — тангаж, A/D — крен, Q/E — руль направления",
		"M — карта, Tab — телефон, Esc — пауза, F5 — быстрое сохранение, F3 — FPS, J — подработка",
		"Мультиплеер: T — чат, O — окно группы, F у машины друга — сесть пассажиром",
		"Геймпад: левый стик — движение, правый — камера, A — прыжок, Y — транспорт, X — действие, RT/LT — огонь и прицел, за рулём газ и тормоз, LB/RB — наклон на байке, крестовина — телефон, оружие, вид",
		"Переназначить клавиши: Настройки → Управление"])

func _updates(fresh := false) -> void:
	var p := UpdatesPanel.new()
	p.setup(fresh)
	_show_window(p)
	UpdatesPanel.mark_seen()

func _about() -> void:
	_text_panel("ОБ ИГРЕ", ["«Сан-Мирадо» — открытый мир на движке Godot 4 (бесплатно, MIT).",
		"Весь город, модели, текстуры, музыка и звуки сгенерированы процедурно.",
		"Озвучка: синтезатор речи RHVoice. Шрифты: Russo One, Oswald (SIL OFL).",
		"Перевод на другие языки: Firefox Translations (MPL 2.0) и MADLAD-400 от Google (Apache 2.0).",
		"Марки и модели автомобилей, мотоциклов и велосипедов — товарные знаки их владельцев; логотипы не используются, проект с производителями не связан.",
		"Названия самолётов, вертолётов и их изготовителей — товарные знаки их владельцев; авиакомпании в игре вымышлены.",
		"Персонажи и события вымышлены; совпадения с реальными людьми случайны."])

func _load_menu() -> void:
	var p := PanelContainer.new()
	p.position = Vector2(460, 200) if not Device.mobile() else Device.safe().position + Vector2(60, 40)
	_show_window(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(UIStyle.label("ЗАГРУЗКА", 30, UIStyle.ACCENT, true))
	for slot in range(0, 6):
		var d := Game.read_save(slot)
		if d.is_empty():
			continue
		var s := slot
		var txt := "%s  —  %s  —  $%d  —  %s" % ["Автосохранение" if slot == 0 else "Слот %d" % slot, String(d.get("saved_at", "")).replace("T", " "), int(d.get("money", 0)), Game.save_progress_text(d)]
		v.add_child(UIStyle.button(txt, func() -> void: _continue(s), 20))
	v.add_child(UIStyle.button("Сохранения в аккаунте", func() -> void: CloudPanel.open(self), 20))
	v.add_child(UIStyle.button("Перенос сохранений из другой версии", func() -> void:
		p.queue_free()
		# (with new saves the menu gets the button «Продолжить»)
		TransferPanel.open(menu).closed.connect(func() -> void:
			_clear_menu()
			show_menu()), 20))
	v.add_child(UIStyle.button("Закрыть", p.queue_free))

func _new_game() -> void:
	_clear_menu()
	var cc := CharCreator.new()
	add_child(cc)
	cc.cancelled.connect(func() -> void:
		cc.queue_free()
		show_menu())
	cc.done.connect(func(a: Dictionary, o: Dictionary) -> void:
		cc.queue_free()
		Game.reset_new_game(a, o)
		start_game())

func _continue(slot: int) -> void:
	if Game.load_game(slot):
		_clear_menu()
		start_game()

func start_game() -> void:
	_clear_menu()
	Audio.stop_music()
	_show_loading()
	world = GameWorld.new()
	world.name = "GameWorld"
	world.loading.connect(_on_loading)
	add_child(world)
	await world.build_world()
	if is_instance_valid(loading):
		var tw := loading.create_tween()
		tw.tween_property(loading, "modulate:a", 0.0, 0.6)
		tw.tween_callback(loading.queue_free)

func _show_loading() -> void:
	loading = Control.new()
	loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.theme = UIStyle.theme()
	var cl := CanvasLayer.new()
	cl.layer = 50
	add_child(cl)
	cl.add_child(loading)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.03, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.add_child(bg)
	var t := UIStyle.label("САН-МИРАДО", 80, UIStyle.ACCENT, true, 12)
	t.position = Vector2(70, 80)
	loading.add_child(t)
	load_label = UIStyle.label("Загрузка...", 24)
	load_label.anchor_top = 1.0
	load_label.offset_top = -130
	load_label.offset_left = 70
	loading.add_child(load_label)
	load_bar = UIStyle.bar(UIStyle.ACCENT, 600, 10)
	load_bar.anchor_top = 1.0
	load_bar.anchor_right = 1.0
	load_bar.offset_top = -90
	load_bar.offset_bottom = -80      # (it reached down to the edge of the screen, across the tip)
	load_bar.offset_left = 70
	load_bar.offset_right = -70
	load_bar.max_value = 1.0
	loading.add_child(load_bar)
	var tip := UIStyle.label(TIPS[randi() % TIPS.size()], 20, Color(0.85, 0.85, 0.9))
	tip.anchor_top = 1.0
	tip.offset_top = -60
	tip.offset_left = 70
	loading.add_child(tip)

func _on_loading(f: float, text: String) -> void:
	if is_instance_valid(load_bar):
		load_bar.value = f
		load_label.text = text

# ------------------------------------------------------------------ multiplayer
func open_multiplayer(page := "") -> NetMenu:
	var m := NetMenu.new()
	m.first = page
	_show_window(m)
	return m

## into the shared world of a group: with the character that belongs there, or a new one
func net_enter(gid: String, code := "") -> Dictionary:
	if Game.playing or is_instance_valid(world) or Net.in_session():
		return {"err": "busy", "d": {}}
	var r := await Net.enter(gid, code)
	if r.has("err"):
		return r
	var singles := []
	for slot in 6:
		var d := Game.read_save(slot)
		if not d.is_empty():
			singles.append([slot, d])
	NetProgress.open(gid)
	if await NetProgress.fetch(gid) and Game.load_game(0):
		_net_start(r)
		return r
	if not is_instance_valid(menu):
		show_menu()
	var p := _text_panel("ВАШ ПЕРСОНАЖ В ЭТОЙ ГРУППЕ", ["Прогресс в группе хранится отдельно. Одиночные сохранения не изменяются: если выбрать одно из них, игра возьмёт его копию."])
	var v := p.get_child(0) as VBoxContainer
	var last := v.get_child(v.get_child_count() - 1)
	v.remove_child(last)
	last.queue_free()
	v.add_child(UIStyle.button("Новый персонаж", _net_new.bind(r)))
	for q: Array in singles:
		var slot2 := int(q[0])
		v.add_child(UIStyle.button(tr("Копия сохранения: %s • $%s") % [tr("автосохранение") if slot2 == 0 else tr("слот %d") % slot2, Life.fmt(int(q[1].get("money", 0)))], func() -> void:
			DirAccess.copy_absolute(Settings.saves_dir + "/save_%d.json" % slot2, NetProgress.file(gid))
			if Game.load_game(0):
				_net_start(r), 20))
	v.add_child(UIStyle.button("Не входить", func() -> void:
		p.queue_free()
		NetProgress.close()
		Net.leave_world()))
	return r

func _net_new(r: Dictionary) -> void:
	_clear_menu()
	var cc := CharCreator.new()
	add_child(cc)
	cc.cancelled.connect(func() -> void:
		cc.queue_free()
		NetProgress.close()
		Net.leave_world()
		show_menu())
	cc.done.connect(func(a: Dictionary, o: Dictionary) -> void:
		cc.queue_free()
		Game.reset_new_game(a, o)
		_net_start(r))

func _net_start(r: Dictionary) -> void:
	Game.is_new_game = false       # (the story is for the single game; missions can be started by hand)
	Net.ask("activity", {"k": "group"})
	await start_game()
	if not is_instance_valid(world):
		return
	if not Net.in_session():       # (thrown out while the city was being built)
		net_thrown_out(Net.why)
		return
	var n := NetWorld.new()
	world.add_child(n)
	n.setup(world, r)

func net_thrown_out(code: String) -> void:
	if is_instance_valid(world):
		await return_to_menu()
	else:
		NetProgress.close()
	if is_instance_valid(menu):
		_text_panel("ВЫ ВЫШЛИ ИЗ ГРУППЫ", [NetProto.text(code)])

func _net_leave() -> void:
	if Net.in_session():
		if Net.world != null:
			Net.world.save_progress()
		await Net.leave_world()
	NetProgress.close()

func quit_game() -> void:
	await _net_leave()
	Net.goodbye()
	get_tree().quit()

func return_to_menu() -> void:
	await _net_leave()
	Game.playing = false
	Engine.time_scale = 1.0
	get_tree().paused = false
	if is_instance_valid(world):
		world.queue_free()
		world = null
	for c in get_children():
		if c is CanvasLayer:
			c.queue_free()
	Mats.clear()
	await get_tree().process_frame
	show_menu()
