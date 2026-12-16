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
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.position = Vector2(560, 40)
	svc.size = Vector2(620, 640)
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
	var panel := PanelContainer.new()
	panel.position = Vector2(40, 40)
	panel.custom_minimum_size = Vector2(480, 640)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(UIStyle.label("СОЗДАНИЕ ПЕРСОНАЖА", 30, UIStyle.ACCENT, true))
	v.add_child(UIStyle.label("Алекс Вега — только что вышел(ла) на свободу.", 17, Color(0.8, 0.8, 0.85)))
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
	v.add_child(hb)
	hb.add_child(UIStyle.button("← Назад", func() -> void: cancelled.emit()))
	var go := UIStyle.button("НАЧАТЬ ИГРУ →", func() -> void: done.emit(app, outf), 26)
	hb.add_child(go)
	_refresh()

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
