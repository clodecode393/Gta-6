class_name CharCreator
extends Control
## New-game character creation with live 3D preview.

signal done(appearance: Dictionary, outfit: Dictionary)
signal cancelled

var app := {"body": "m", "skin": "d9a37a", "hair": "short", "hair_color": "1a120c", "height": 1.0}
var outf := {"shirt_color": "2a4fa0", "pants_color": "262a40", "shoes_color": "eeeeee", "hat": false, "hat_color": "151515", "sleeves": 1, "legs": 1}
var preview: Humanoid
var vp: SubViewport
var rot := 0.0

func _ready() -> void:
	theme = UIStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.anchor_right = 1.0
	svc.anchor_bottom = 1.0
	svc.offset_left = 560
	svc.offset_top = 20
	svc.offset_right = -20
	svc.offset_bottom = -100
	add_child(svc)
	vp = SubViewport.new()
	vp.size = Vector2i(620, 640)
	vp.own_world_3d = true
	vp.transparent_bg = true
	svc.add_child(vp)
	var root3d := Node3D.new()
	vp.add_child(root3d)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.15, 3.1)
	cam.rotation_degrees.x = -6
	cam.fov = 40
	root3d.add_child(cam)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-30, 30, 0)
	l.light_energy = 1.2
	root3d.add_child(l)
	var l2 := OmniLight3D.new()
	l2.position = Vector3(-2, 2, 2)
	l2.light_color = Color(1.0, 0.5, 0.7)
	l2.light_energy = 1.5
	root3d.add_child(l2)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.6)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	root3d.add_child(we)
	preview = Humanoid.new()
	root3d.add_child(preview)
	preview.play("idle", 0.0)
	# left panel: always fits the window (options scroll, buttons stay visible at the bottom)
	var panel := PanelContainer.new()
	panel.anchor_bottom = 1.0
	panel.offset_left = 30
	panel.offset_top = 20
	panel.offset_right = 540
	panel.offset_bottom = -20
	add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	panel.add_child(outer)
	outer.add_child(UIStyle.label("СОЗДАНИЕ ПЕРСОНАЖА", 30, UIStyle.ACCENT, true))
	outer.add_child(UIStyle.label("Алекс Вега — только что вышел(ла) на свободу.", 17, Color(0.8, 0.8, 0.85)))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	_choice(v, "Телосложение", [["Мужское", "m"], ["Женское", "f"]], func(x: String) -> void:
		app["body"] = x
		app["hair"] = "short" if x == "m" else "long")
	var skins := []
	for i in Humanoid.SKIN_TONES.size():
		skins.append(["%d" % (i + 1), Humanoid.SKIN_TONES[i].to_html(false)])
	_choice(v, "Тон кожи", skins, func(x: String) -> void: app["skin"] = x)
	_choice(v, "Причёска", [["Коротко", "short"], ["Длинные", "long"], ["Лысый", "bald"], ["Пучок", "bun"], ["Ёжик", "buzz"], ["Кудри", "curly"]], func(x: String) -> void: app["hair"] = x)
	var hcs := []
	for i in Humanoid.HAIR_COLORS.size():
		hcs.append(["%d" % (i + 1), Humanoid.HAIR_COLORS[i].to_html(false)])
	_choice(v, "Цвет волос", hcs, func(x: String) -> void: app["hair_color"] = x)
	var cols := [["Синий", "2a4fa0"], ["Красный", "b3261e"], ["Чёрный", "151515"], ["Белый", "eeeeee"], ["Зелёный", "2e7d32"], ["Розовый", "e05a9b"]]
	_choice(v, "Верх", cols, func(x: String) -> void: outf["shirt_color"] = x)
	_choice(v, "Фасон", [["Майка", "0"], ["Футболка", "1"], ["Рукава", "2"]], func(x: String) -> void: outf["sleeves"] = int(x))
	_choice(v, "Низ", [["Джинсы", "262a40"], ["Чёрные", "151515"], ["Бежевые", "c8b48a"], ["Серые", "777a80"]], func(x: String) -> void: outf["pants_color"] = x)
	_choice(v, "Обувь", [["Белые", "eeeeee"], ["Чёрные", "151515"], ["Красные", "b3261e"]], func(x: String) -> void: outf["shoes_color"] = x)
	_choice(v, "Кепка", [["Нет", "0"], ["Да", "1"]], func(x: String) -> void: outf["hat"] = x == "1")
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	outer.add_child(hb)
	hb.add_child(UIStyle.button("← Назад", func() -> void: cancelled.emit()))
	var go := UIStyle.button("НАЧАТЬ ИГРУ →", _start, 26)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb.add_child(go)
	# second, large start button under the 3D preview
	var big := UIStyle.button("▶  НАЧАТЬ ИГРУ  (Enter)", _start, 30)
	big.alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.anchor_left = 1.0
	big.anchor_right = 1.0
	big.anchor_top = 1.0
	big.anchor_bottom = 1.0
	big.offset_left = -470
	big.offset_right = -40
	big.offset_top = -90
	big.offset_bottom = -30
	add_child(big)
	_refresh()

var _started := false
func _start() -> void:
	if _started:
		return
	_started = true
	done.emit(app, outf)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_start()
	elif event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		cancelled.emit()

func _choice(parent: Control, label: String, opts: Array, cb: Callable) -> void:
	parent.add_child(UIStyle.label(label, 18, Color(0.85, 0.85, 0.9)))
	var h := HFlowContainer.new()
	parent.add_child(h)
	for o in opts:
		var val: String = o[1]
		var b := UIStyle.button(String(o[0]), func() -> void:
			cb.call(val)
			_refresh(), 16)
		if val.length() == 6 and val.is_valid_hex_number():
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(val)
			sb.set_corner_radius_all(4)
			b.add_theme_stylebox_override("normal", sb)
			b.custom_minimum_size = Vector2(38, 30)
			b.text = ""
		h.add_child(b)

func _refresh() -> void:
	preview.set_look({"body": app["body"], "skin": Color(String(app["skin"])), "hair": app["hair"], "hair_color": Color(String(app["hair_color"])),
		"shirt": Color(String(outf["shirt_color"])), "pants": Color(String(outf["pants_color"])), "shoes": Color(String(outf["shoes_color"])),
		"hat": outf["hat"], "hat_color": Color(String(outf["hat_color"])), "sleeves": outf["sleeves"], "legs": outf["legs"]})

func _process(delta: float) -> void:
	rot += delta * 0.5
	if preview:
		preview.rotation.y = PI + sin(rot) * 0.8
