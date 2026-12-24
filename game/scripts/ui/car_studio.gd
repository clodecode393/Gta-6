class_name CarStudio
extends Control
## The design office of the player's own make: a turning 3D model, everything that can be chosen, the figures the
## car will really have, what it costs to build and to develop. Pages: brand, body, shape, front, rear, sides,
## wheels and tyres, colours, salon, engine, chassis, racing set-up, lettering, series.

const PAGES := [["brand", "Марка и логотип"], ["body", "Кузов"], ["shape", "Пропорции"], ["front", "Перед"], ["rear", "Зад"], ["sides", "Бока и крыша"], ["wheels", "Колёса и шины"], ["paint", "Цвета и раскраска"],
	["salon", "Салон"], ["engine", "Двигатель и коробка"], ["chassis", "Ходовая"], ["setup", "Гоночные настройки"], ["text", "Надписи и номер"], ["series", "Серия и цена"]]
const MODULE_NAMES := {"grille": "Решётка", "lights": "Фары", "fbump": "Передний бампер", "hood": "Капот", "tail": "Задние фонари", "rbump": "Задний бампер", "wing": "Спойлер", "exhaust": "Выхлоп",
	"skirts": "Пороги", "fenders": "Крылья и арки", "doors": "Двери", "roof": "Крыша", "stripe": "Раскраска", "rim": "Диски"}

var world: GameWorld
var hud: HUD
var d := {}                 # the design being drawn
var page := "body"
var on_close: Callable
var _logo := {}
var _bname := ""
var _slogan := ""
var _list: VBoxContainer
var _side: VBoxContainer
var _figs: VBoxContainer
var _title: Label
var _msg: Label
var _vp: SubViewport
var _turn: Node3D
var _model: Node3D
var _cam: Camera3D
var _yaw := 0.7
var _pitch := 0.24
var _dist := 6.4
var _spin := true
var _dirty := 0.0
var _logo_view: BrandLogo
var _save_b: Button

static func open(w: GameWorld, id := "", start := "", close_cb := Callable()) -> CarStudio:
	w.hud.close_menu()
	var o := w.hud._open_overlay(true)
	var s := CarStudio.new()
	s.world = w
	s.hud = w.hud
	s.on_close = close_cb
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.d = AutoBrand.new_design("sedan") if id == "" else AutoBrand.fix((AutoBrand.model(id) if not AutoBrand.model(id).is_empty() else AutoBrand.draft(id)).duplicate(true))
	s.page = start if start != "" else ("body" if AutoBrand.has_brand() else "brand")
	o.add_child(s)
	return s

func _enter_tree() -> void:
	add_to_group("wide")       # (a phone lies down for it, see UIFit)

func _ready() -> void:
	theme = UIStyle.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_first()
	var b := AutoBrand.brand()
	_logo = (b.get("logo", {}) as Dictionary).duplicate()
	if _logo.is_empty():
		_logo = BrandLogo.standard()
	_bname = String(b.get("name", ""))
	_slogan = String(b.get("slogan", ""))
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.075, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14; row.offset_right = -14; row.offset_top = 12; row.offset_bottom = -12
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	# pages
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(212, 0)
	left.add_theme_constant_override("separation", 3)
	row.add_child(left)
	var head := UIStyle.label(_heading(), 24, UIStyle.ACCENT, true)
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	left.add_child(head)
	# (the pages scroll on a low screen, the buttons below them always stay in sight)
	var ps := ScrollContainer.new()
	ps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(ps)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_constant_override("separation", 3)
	ps.add_child(_side)
	for p: Array in _pages():
		var id: String = p[0]
		var pb := UIStyle.button(String(p[1]), func() -> void: _go(id), 16)
		pb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pb.set_meta("page", id)
		_side.add_child(pb)
	_save_b = UIStyle.button("Сохранить модель", _save, 17)
	left.add_child(_save_b)
	_more_buttons(left)
	_del_b = UIStyle.button("Удалить…", _ask_delete, 16)
	_del_b.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
	left.add_child(_del_b)
	left.add_child(UIStyle.button("Закрыть", close, 17))
	for b0 in left.get_children():
		if b0 is Button:
			(b0 as Button).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# preview
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	_title = UIStyle.label("", 26, Color.WHITE, true)
	_title.clip_text = true
	mid.add_child(_title)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.gui_input.connect(_orbit)
	mid.add_child(box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(_vp)
	_stage()
	_figs = VBoxContainer.new()
	_figs.add_theme_constant_override("separation", 2)
	mid.add_child(_figs)
	_msg = UIStyle.label("Мышь: вращать, колесо: ближе и дальше", 15, Color(0.7, 0.72, 0.8))
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(_msg)
	# options
	var pn := PanelContainer.new()
	pn.custom_minimum_size = Vector2(372, 0)
	row.add_child(pn)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pn.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	sc.add_child(_list)
	_go(page)
	_rebuild()

# (AtelierPanel draws other things than cars on the same board)
func _first() -> void:
	pass

func _heading() -> String:
	return "КОНСТРУКТОР"

func _pages() -> Array:
	return PAGES

func _more_buttons(left: VBoxContainer) -> void:
	left.add_child(UIStyle.button("В черновики", func() -> void: _tell(AutoBrand.save_draft(d), "Черновик сохранён"), 16))

func _fix_drawing() -> void:
	AutoBrand.fix(d)

func _stage() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.14, 0.18)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.95)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	_vp.add_child(we)
	for l in [[Vector3(-50, -35, 0), 1.25], [Vector3(-25, 140, 0), 0.55]]:
		var dl := DirectionalLight3D.new()
		dl.rotation_degrees = l[0]
		dl.light_energy = l[1]
		_vp.add_child(dl)
	var mb := MeshBuilder.new()
	mb.col = Color(0.22, 0.23, 0.27)
	mb.add_cylinder(Vector3(0, -0.12, 0), Vector3(0, 0, 0), 3.7, 3.6, 48, true)
	mb.col = Color(0.9, 0.35, 0.5)
	mb.add_cylinder(Vector3(0, -0.13, 0), Vector3(0, -0.06, 0), 3.76, 3.76, 48, false)
	var fl := MeshInstance3D.new()
	fl.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	_vp.add_child(fl)
	_turn = Node3D.new()
	_vp.add_child(_turn)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_vp.add_child(_cam)

func _process(delta: float) -> void:
	if _spin:
		_yaw += delta * 0.25
	var o := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch)) * _dist
	_cam.position = Vector3(0, 0.55, 0) + o
	_cam.look_at(Vector3(0, 0.55, 0))
	if _dirty > 0.0:
		_dirty -= delta
		if _dirty <= 0.0:
			_rebuild()

func _orbit(e: InputEvent) -> void:
	if e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask != 0:
		_spin = false
		_yaw -= (e as InputEventMouseMotion).relative.x * 0.008
		_pitch = clampf(_pitch + (e as InputEventMouseMotion).relative.y * 0.006, -0.05, 1.35)
	elif e is InputEventMouseButton and e.is_pressed():
		var b := (e as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(_dist - 0.4, 2.4)
		elif b == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(_dist + 0.4, 10.0)

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") or (e.is_action_pressed("ui_cancel") and not get_viewport().gui_get_focus_owner() is LineEdit):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	hud._close_overlay()
	if on_close.is_valid():
		on_close.call()

## something was changed: the model is redrawn a moment later (sliders would rebuild it 60 times a second)
func _changed(now := false) -> void:
	_fix_drawing()
	if now:
		_rebuild()
	else:
		_dirty = 0.08

func _rebuild() -> void:
	_dirty = 0.0
	if is_instance_valid(_model):
		_model.queue_free()
	var s := AutoBrand.spec(d)
	s["brand"] = _bname if _bname != "" else "МАРКА"
	_model = CustomCar.statue(s, Color(String(d["c1"])), Color(String(d["c2"])))
	_turn.add_child(_model)
	_del_b.visible = not AutoBrand.model(String(d["id"])).is_empty() or not AutoBrand.draft(String(d["id"])).is_empty()
	_title.text = "%s %s" % [_bname if _bname != "" else "Новая марка", d["name"]]
	for c in _figs.get_children():
		c.queue_free()
	var f := AutoBrand.figures(s)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 18)
	_figs.add_child(g)
	for q in [["Мощность", "%d л.с." % int(s["hp"])], ["Скорость", "%d км/ч" % int(f["top"])], ["0–100 км/ч", ("%.2f с" % float(f["z100"])) if float(f["z100"]) < 1.0 else "%.1f с" % float(f["z100"])], ["Масса", "%d кг" % int(s["mass"])],
			["Торможение", "%d м" % roundi(f["brake"])], ["Сцепление", "%.2f g" % float(f["grip"])], ["Прижим", "%d кг" % int(f["down"])], ["Мест", str(s["seats"])],
			["Себестоимость", "$" + Life.fmt(int(s["cost"]))], ["Цена", "$" + Life.fmt(int(s["price"]))], ["Разработка", "$" + Life.fmt(AutoBrand.develop_cost(d))], ["Деньги", "$" + Life.fmt(Game.funds())]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -4)
		v.custom_minimum_size = Vector2(128, 0)
		v.add_child(UIStyle.label(q[0], 13, Color(0.65, 0.68, 0.76)))
		v.add_child(UIStyle.label(q[1], 19, UIStyle.MONEY if q[0] in ["Цена", "Деньги"] else Color.WHITE, true))
		g.add_child(v)

func _tell(err: String, ok := "") -> void:
	_msg.text = err if err != "" else ok
	_msg.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45) if err != "" else Color(0.5, 0.95, 0.55))
	Audio.play("ui_error" if err != "" else "cash", -6.0)

func _save() -> void:
	if not AutoBrand.has_brand():
		_go("brand")
		_tell("Сначала придумайте марку: название и логотип.")
		return
	if String(d["name"]).strip_edges() == "":
		_go("text")
		_tell("Дайте модели имя.")
		return
	var draft := String(d["id"]).begins_with("draft_")
	var was := String(d["id"])
	if draft:
		d["id"] = ""
	var e := AutoBrand.save_model(d)
	if e == "" and draft:
		AutoBrand.drop_draft(was)
	elif e != "":
		d["id"] = was
	_tell(e, "Модель «%s» готова. Её можно выпускать на заводе или заказать сборку прототипа." % d["name"])
	if e == "":
		hud.notify("Новая модель: %s %s" % [_bname, d["name"]], 4.0, UIStyle.ACCENT2)
	_rebuild()

var _del_b: Button
var _ask: Control

## a saved model or draft goes only after a second question
func _ask_delete() -> void:
	if is_instance_valid(_ask):
		return
	_ask = ColorRect.new()
	(_ask as ColorRect).color = Color(0, 0, 0, 0.6)
	add_child(_ask)
	_ask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	_ask.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pn := PanelContainer.new()
	cc.add_child(pn)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(460, 0)
	v.add_theme_constant_override("separation", 10)
	pn.add_child(v)
	v.add_child(UIStyle.label("Удалить «%s»?" % String(d["name"]), 24, UIStyle.ACCENT, true))
	var t := UIStyle.label("Чертежи вернуть нельзя. Уже выпущенные машины останутся у владельцев.", 17)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	v.add_child(UIStyle.button("Да, удалить", func() -> void:
		var id := String(d["id"])
		if id.begins_with("draft_"):
			AutoBrand.drop_draft(id)
		else:
			AutoBrand.delete_model(id)
		hud.notify("Удалено из конструктора: %s" % d["name"], 3.0, UIStyle.ACCENT2)
		close(), 18))
	v.add_child(UIStyle.button("Нет, оставить", func() -> void: _ask.queue_free(), 18))

# ------------------------------------------------------------------ pages
func _go(id: String) -> void:
	page = id
	for b in _side.get_children():
		if b.has_meta("page"):
			(b as Button).add_theme_color_override("font_color", UIStyle.ACCENT2 if String(b.get_meta("page")) == id else Color(0.93, 0.93, 0.96))
	for c in _list.get_children():
		c.queue_free()
	call("_p_" + id)

func _head(t: String) -> void:
	_list.add_child(UIStyle.label(t, 20, UIStyle.ACCENT2, true))

func _note(t: String) -> void:
	var l := UIStyle.label(t, 14, Color(0.7, 0.72, 0.8))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(l)

## choice out of a table [[value, name, cost]…]
func _choice(title: String, key: String, rows: Array, cols := 2, cb := Callable()) -> void:
	_head(title)
	var g := GridContainer.new()
	g.columns = cols
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(g)
	for r in rows:
		var v: Variant = r[0]
		var cost := int(r[2]) if r.size() > 2 and (r[2] is int or r[2] is float) and float(r[2]) > 5.0 else 0
		var b := UIStyle.button(String(r[1]) + ("\n$%s" % Life.fmt(cost) if cost > 0 else ""), func() -> void:
			d[key] = v
			if cb.is_valid():
				cb.call()
			_changed(true)
			_go(page), 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(160 if cols == 2 else 100, 0)
		if str(d[key]) == str(v):
			b.add_theme_color_override("font_color", UIStyle.ACCENT2)
			b.text = "● " + b.text
		g.add_child(b)

func _slide(title: String, from: float, to: float, value: float, cb: Callable, fmt := Callable(), left := "", right := "") -> HSlider:
	var h := HBoxContainer.new()
	_list.add_child(h)
	var a := UIStyle.label(title, 16)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	var val := UIStyle.label(String(fmt.call(value)) if fmt.is_valid() else "", 16, UIStyle.ACCENT2)
	h.add_child(val)
	var s := HSlider.new()
	s.min_value = from
	s.max_value = to
	s.step = (to - from) / 100.0
	s.value = value
	s.custom_minimum_size = Vector2(0, 22)
	s.value_changed.connect(func(x: float) -> void:
		cb.call(x)
		if fmt.is_valid():
			val.text = String(fmt.call(x))
		_changed())
	_list.add_child(s)
	if left != "" or right != "":
		var e := HBoxContainer.new()
		var l1 := UIStyle.label(left, 12, Color(0.6, 0.62, 0.7))
		l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		e.add_child(l1)
		e.add_child(UIStyle.label(right, 12, Color(0.6, 0.62, 0.7)))
		_list.add_child(e)
	return s

func _colors(title: String, list: Array, get_c: Callable, set_c: Callable) -> void:
	_head(title)
	var g := GridContainer.new()
	g.columns = 8
	_list.add_child(g)
	for h: String in list:
		var b := Button.new()
		b.custom_minimum_size = Vector2(38, 30)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(h)
		sb.set_corner_radius_all(4)
		if String(get_c.call()) == h:
			sb.set_border_width_all(3)
			sb.border_color = Color.WHITE
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(func() -> void:
			set_c.call(h)
			_changed(true)
			_go(page))
		g.add_child(b)
	var pick := ColorPickerButton.new()
	pick.text = "Любой цвет"
	pick.color = Color(String(get_c.call()))
	pick.edit_alpha = false
	pick.custom_minimum_size = Vector2(0, 32)
	pick.color_changed.connect(func(c: Color) -> void:
		set_c.call(c.to_html(false))
		_changed())
	_list.add_child(pick)

func _dc(title: String, key: String, list: Array) -> void:
	_colors(title, list, func() -> String: return String(d[key]), func(h: String) -> void: d[key] = h)

func _edit(title: String, text: String, top: int, cb: Callable) -> void:
	_head(title)
	var e := LineEdit.new()
	e.text = text
	e.max_length = top
	e.text_changed.connect(func(t: String) -> void:
		cb.call(t)
		_changed())
	_list.add_child(e)

func _mods(keys: Array) -> void:
	for k: String in keys:
		_choice(MODULE_NAMES[k], k, AutoBrand.PARTS[k])

func _p_brand() -> void:
	_edit("Название марки", _bname, 18, func(t: String) -> void: _bname = t)
	_edit("Девиз", _slogan, 40, func(t: String) -> void: _slogan = t)
	_logo_view = BrandLogo.new()
	_logo_view.custom_minimum_size = Vector2(0, 150)
	_logo_view.logo = _logo
	_list.add_child(_logo_view)
	for q in [["Основа логотипа", "shape", BrandLogo.SHAPES], ["Знак", "sign", BrandLogo.SIGNS]]:
		_head(q[0])
		var g := GridContainer.new()
		g.columns = 3
		_list.add_child(g)
		for r in q[2]:
			var key: String = q[1]
			var v: String = r[0]
			var b := UIStyle.button(String(r[1]), func() -> void:
				_logo[key] = v
				_go("brand"), 14)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if String(_logo[key]) == v:
				b.add_theme_color_override("font_color", UIStyle.ACCENT2)
			g.add_child(b)
	_edit("Буквы на логотипе", String(_logo["text"]), 6, func(t: String) -> void:
		_logo["text"] = t.to_upper()
		_logo_view.queue_redraw())
	_colors("Первый цвет марки", AutoBrand.COLORS, func() -> String: return String(_logo["c1"]), func(h: String) -> void:
		_logo["c1"] = h
		_logo_view.queue_redraw())
	_colors("Второй цвет марки", AutoBrand.COLORS, func() -> String: return String(_logo["c2"]), func(h: String) -> void:
		_logo["c2"] = h
		_logo_view.queue_redraw())
	var fee := "" if AutoBrand.has_brand() else " — $" + Life.fmt(AutoBrand.BRAND_FEE)
	_list.add_child(UIStyle.button(("Сохранить марку" if AutoBrand.has_brand() else "Зарегистрировать марку") + fee, func() -> void:
		var e := AutoBrand.found(_bname, _logo, String(_logo["c1"]), String(_logo["c2"]), _slogan)
		_tell(e, "Марка «%s» зарегистрирована" % _bname)
		_rebuild(), 19))
	if AutoBrand.has_brand():
		_note("Известность марки: %s (%d из 100). Растёт от продаж, качества и побед в гонках." % [AutoBrand.rep_text(), int(AutoBrand.rep())])

func _p_body() -> void:
	var rows := []
	for b: String in AutoBrand.BODY_ORDER:
		rows.append([b, AutoBrand.BODIES[b][0], int(float(AutoBrand.BODIES[b][5]) * 0.42)])
	_note("Смена кузова оставляет ваши цвета, имя и детали.")
	_choice("Тип кузова", "body", rows)
	_head("Готовые наборы")
	for q in [["Семейная", "sedan"], ["Спортивная", "rear911"], ["Внедорожная", "boxy"], ["Гоночная", "proto"]]:
		var body: String = q[1]
		_list.add_child(UIStyle.button(String(q[0]), func() -> void:
			var n := AutoBrand.new_design(body)
			for k in ["id", "name", "c1", "c2", "made", "sold", "limit", "ed"]:
				n[k] = d[k]
			d = n
			_changed(true)
			_go("body"), 16))

func _p_shape() -> void:
	_note("Ползунки меняют саму форму кузова, массу и сопротивление воздуха.")
	for s in AutoBrand.SHAPE:
		var k: String = s[0]
		_slide(String(s[1]), -1.0, 1.0, float(d["shape"][k]), func(x: float) -> void: d["shape"][k] = x, func(x: float) -> String: return "%+d" % roundi(x * 100))
	_list.add_child(UIStyle.button("Вернуть стандартные", func() -> void:
		d["shape"] = {}
		_changed(true)
		_go("shape"), 16))

func _p_front() -> void:
	_mods(["grille", "lights", "fbump", "hood"])

func _p_rear() -> void:
	_mods(["tail", "rbump", "wing", "exhaust"])

func _p_sides() -> void:
	_mods(["fenders", "skirts", "doors", "roof"])
	_choice("Тонировка", "tint", [[0, "Нет"], [1, "Лёгкая"], [2, "Тёмная"], [3, "Зеркальная"]])

func _p_wheels() -> void:
	_mods(["rim"])
	_choice("Материал дисков", "rimm", AutoBrand.RIM_MATS)
	var sz := []
	for i: int in AutoBrand.RIM_SIZES:
		sz.append([i, "%d″" % i])
	_choice("Размер дисков", "rimd", sz, 4)
	_dc("Цвет дисков", "rimc", ["c8cad0", "26262a", "0a0a0a", "d9a62a", "b01418", "2b62c8", "e8e8ea", "7a5a3a"])
	_head("Шины")
	for t: String in Tyres.ORDER:
		var x: Dictionary = Tyres.DATA[t]
		var tt := t
		var b := UIStyle.button("%s — $%s\nсухо %d • мокро %d • снег %d • %s" % [x["name"], Life.fmt(int(x["price"])), int(float(x["dry"]) * 100), int(float(x["wet"]) * 100), int(float(x["snow"]) * 100), x["mix"]], func() -> void:
			d["tyres"] = tt
			d["setup"]["press"] = x["press"]
			d["setup"]["width"] = x["width"]
			_changed(true)
			_go("wheels"), 14)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(330, 0)
		if String(d["tyres"]) == t:
			b.add_theme_color_override("font_color", UIStyle.ACCENT2)
		_list.add_child(b)
	_set_slide("press")
	_set_slide("width")

func _p_paint() -> void:
	_dc("Основной цвет", "c1", AutoBrand.COLORS)
	_dc("Второй цвет", "c2", AutoBrand.COLORS)
	_choice("Покрытие", "finish", AutoBrand.FINISH)
	_mods(["stripe"])

func _p_salon() -> void:
	_choice("Кресла", "seat", AutoBrand.SEATS)
	_dc("Цвет кресел", "seatc", AutoBrand.SALON_COLORS)
	_choice("Отделка панели", "trim", AutoBrand.TRIMS)
	_dc("Цвет салона", "trimc", AutoBrand.SALON_COLORS)
	_list.add_child(UIStyle.button("Заглянуть в салон", func() -> void:
		_spin = false
		_yaw = 1.2
		_pitch = 0.75
		_dist = 2.6, 16))

func _p_engine() -> void:
	var last := ""
	for e: String in AutoBrand.ENGINE_ORDER:
		var r: Array = AutoBrand.ENGINES[e]
		if String(r[9]) != last:
			last = String(r[9])
			_head(last)
		var id := e
		var b := UIStyle.button("%s\n%d–%d л.с. • до %s об/мин • $%s" % [r[0], r[1], r[2], Life.fmt(int(r[10])), Life.fmt(int(r[4]))], func() -> void:
			d["engine"] = id
			d["hp"] = clampi(int(d["hp"]), int(r[1]), int(r[2]))
			_changed(true)
			_go("engine"), 14)
		b.custom_minimum_size = Vector2(330, 0)
		if String(d["engine"]) == e:
			b.add_theme_color_override("font_color", UIStyle.ACCENT2)
		_list.add_child(b)
	var en: Array = AutoBrand.ENGINES[d["engine"]]
	_head("Настройка мотора")
	_slide("Мощность", float(en[1]), float(en[2]), float(d["hp"]), func(x: float) -> void: d["hp"] = int(x), func(x: float) -> String: return "%d л.с." % int(x))
	_slide("Разгон (короткие передачи)", 0.0, 1.0, float(d["acc"]), func(x: float) -> void: d["acc"] = x, func(x: float) -> String: return "%d %%" % roundi(x * 100))
	_slide("Максимальная скорость", 0.0, 1.0, float(d["top"]), func(x: float) -> void: d["top"] = x, func(x: float) -> String:
		var q := d.duplicate()
		q["top"] = x
		return "%d км/ч" % int(AutoBrand.top_of(q)), "ограничитель", "предел мотора")
	for k in ["boost", "torque", "revs", "cool", "resp"]:
		_set_slide(k)
	_choice("Коробка передач", "box", AutoBrand.GEARBOX)
	_set_slide("final")
	_set_slide("spread")
	_choice("Звук мотора", "sound", AutoBrand.SOUNDS)

func _p_chassis() -> void:
	_choice("Привод", "drive", AutoBrand.DRIVES)
	_choice("Тормоза", "brakes", AutoBrand.BRAKES)
	_choice("Тормозные колодки", "pads", AutoBrand.PADS)
	_choice("Подвеска", "susp", AutoBrand.SUSPENSION)
	_slide("Управляемость", 0.0, 1.0, float(d["hand"]), func(x: float) -> void: d["hand"] = x, func(x: float) -> String: return "%d %%" % roundi(x * 100), "мягкий семейный", "как на рельсах")

func _set_slide(key: String) -> void:
	for k in RaceSetup.KEYS:
		if String(k[0]) == key:
			_slide(String(k[2]), float(k[3]), float(k[4]), float(d["setup"][key]), func(x: float) -> void: d["setup"][key] = x, setup_text.bind(key), String(k[6]), String(k[7]))

static func setup_text(x: float, key: String) -> String:
	match key:
		"press": return "%.1f бар" % x
		"width": return "%d мм" % (int(x / 5.0) * 5)
		"tc", "esc": return "%d" % roundi(x)
		"camber": return "−%.1f°" % (x * 4.0)
		"bbal", "pfront": return "%d %%" % roundi(x * 100)
	return "%d" % roundi(x * 100)

func _p_setup() -> void:
	_note("Готовые комплекты. Каждый можно подправить ниже; на своей машине комплекты сохраняют и меняют в гараже и на полигоне.")
	var g := GridContainer.new()
	g.columns = 2
	_list.add_child(g)
	for n in RaceSetup.NAMES:
		var id: String = n[0]
		var b := UIStyle.button("%s\n%s" % [n[1], n[2]], func() -> void:
			d["setup"] = RaceSetup.preset(id, d)
			if id != "street":
				d["tyres"] = d["setup"]["tyre"]
			_changed(true)
			_go("setup"), 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(160, 0)
		if String(d["setup"]["name"]) == id:
			b.add_theme_color_override("font_color", UIStyle.ACCENT2)
		g.add_child(b)
	var last := ""
	for k in RaceSetup.KEYS:
		if String(k[1]) in ["Шины", "Двигатель", "Коробка"]:
			continue
		if String(k[1]) != last:
			last = String(k[1])
			_head(last)
		_set_slide(String(k[0]))
	var ab := CheckButton.new()
	ab.text = "Антиблокировка тормозов (ABS)"
	ab.button_pressed = bool(d["setup"]["abs"])
	ab.toggled.connect(func(on: bool) -> void:
		d["setup"]["abs"] = on
		_changed())
	_list.add_child(ab)

func _p_text() -> void:
	_edit("Имя модели", String(d["name"]), 20, func(t: String) -> void: d["name"] = t)
	_choice("Эмблема спереди и сзади", "emblem", [[1, "Есть"], [0, "Нет"]])
	_choice("Название на корме", "script", [[1, "Есть"], [0, "Нет"]])
	_edit("Гоночный номер", String(d["number"]), 3, func(t: String) -> void: d["number"] = t)
	_dc("Цвет номера", "numc", ["ffffff", "101014", "ffd21f", "ff2a2a", "2f7bff", "39d353", "ff7a1a", "9a4dff"])
	_edit("Наклейка на дверях", String(d["sticker"]), 18, func(t: String) -> void: d["sticker"] = t)

func _p_series() -> void:
	_choice("Серия", "ed", AutoBrand.EDITIONS.map(func(e: Array) -> Array: return [e[0], e[1]]))
	if String(d["ed"]) == "limited":
		_slide("Сколько машин выпустить", 5.0, 500.0, float(maxi(int(d["limit"]), 5)), func(x: float) -> void: d["limit"] = int(x), func(x: float) -> String: return "%d шт." % int(x))
		_note("Чем меньше серия, тем дороже каждая машина. Больше этого числа завод не выпустит.")
	var s := AutoBrand.spec(d)
	_note("Себестоимость складывается из кузова, двигателя и деталей. Цена — сколько готовы платить покупатели: класс, мощность, отделка, известность марки.")
	_note("Прибыль с одной машины: $%s" % Life.fmt(int(s["price"]) - int(s["cost"])))
	if String(d["id"]) != "":
		_note("Выпущено: %d • продано: %d" % [int(d["made"]), int(d["sold"])])
