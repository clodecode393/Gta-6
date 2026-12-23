class_name AtelierPanel
extends CarStudio
## The drawing board of the design studio for everything that is not a car: motorcycles, buses, lorries, aeroplanes, motor
## boats, yachts. The same board as the car constructor, with its own pages.

const OWN_PAGES := [["brand", "Марка и логотип"], ["kind", "Техника и дизайн"], ["engine", "Двигатель"], ["mat", "Материалы"], ["trim", "Комплектация"], ["paint", "Цвета и покрытие"], ["text", "Имя и надписи"], ["series", "Цена и продажи"]]

var _far := 1.0          # how far away the camera stands for this size

static func draw_new(w: GameWorld, kind := "moto", id := "", close_cb := Callable()) -> AtelierPanel:
	w.hud.close_menu()
	var o := w.hud._open_overlay(true)
	var s := AtelierPanel.new()
	s.world = w
	s.hud = w.hud
	s.on_close = close_cb
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.d = Atelier.new_design(kind) if id == "" else Atelier.fix(Atelier.model(id).duplicate(true))
	s.page = "kind" if AutoBrand.has_brand() else "brand"
	o.add_child(s)
	return s

func _heading() -> String:
	return "СТУДИЯ"

func _pages() -> Array:
	return OWN_PAGES

func _more_buttons(left: VBoxContainer) -> void:
	left.add_child(UIStyle.button("Построить себе", func() -> void:
		var id := String(d["id"])
		if id == "" or Atelier.model(id).is_empty():
			_tell("Сначала сохраните модель.")
			return
		_tell(Atelier.build_one(id), "Готово! Техника в вашей коллекции: телефон → «Мои машины».")
		_rebuild(), 16))

func _fix_drawing() -> void:
	Atelier.fix(d)

func _process(delta: float) -> void:
	if _spin:
		_yaw += delta * 0.25
	var up := 0.55 * _far
	_cam.position = Vector3(0, up, 0) + Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch)) * _dist * _far
	_cam.far = 400.0
	_cam.look_at(Vector3(0, up, 0))
	if _dirty > 0.0:
		_dirty -= delta
		if _dirty <= 0.0:
			_rebuild()

func _rebuild() -> void:
	_dirty = 0.0
	if is_instance_valid(_model):
		_model.queue_free()
	var s := Atelier.spec(d)
	s["brand"] = _bname if _bname != "" else "МАРКА"
	_model = AtelierBuild.statue(s, Color(String(d["c1"])), Color(String(d["c2"])))
	_turn.add_child(_model)
	if String(s["kind"]) == "boat":
		_model.position.y = float(s["hgt"]) * 0.42
	_far = maxf(maxf(float(s["len"]), float(s["wid"]) * 0.9) / 4.6, 0.55)
	for f: Node in _vp.get_children():          # (the round stage grows with the thing that stands on it)
		if f is MeshInstance3D:
			(f as MeshInstance3D).scale = Vector3(_far, 1.0, _far)
	_del_b.visible = not Atelier.model(String(d["id"])).is_empty()
	_title.text = "%s %s" % [_bname if _bname != "" else Lang.t("Новая марка"), d["name"]]
	for c in _figs.get_children():
		c.queue_free()
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 18)
	_figs.add_child(g)
	for q: Array in [["Техника", Lang.t(String(Atelier.KINDS[d["kind"]][0]))], ["Скорость", "%d км/ч" % Atelier.top_kmh(s)], ["Масса", "%s кг" % Life.fmt(int(s["mass"]))], ["Длина", "%.1f м" % float(s["len"])],
			["Себестоимость", "$" + Life.fmt(int(s["cost"]))], ["Цена", "$" + Life.fmt(Atelier.price(d))], ["Разработка", "$" + Life.fmt(Atelier.develop_cost(d))], ["Деньги", "$" + Life.fmt(Game.funds())]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -4)
		v.custom_minimum_size = Vector2(128, 0)
		v.add_child(UIStyle.label(q[0], 13, Color(0.65, 0.68, 0.76)))
		v.add_child(UIStyle.label(q[1], 19, UIStyle.MONEY if q[0] in ["Цена", "Деньги"] else Color.WHITE, true))
		g.add_child(v)

func _save() -> void:
	if not AutoBrand.has_brand():
		_go("brand")
		_tell("Сначала придумайте марку: название и логотип.")
		return
	if String(d["name"]).strip_edges() == "":
		_go("text")
		_tell("Дайте модели имя.")
		return
	var e := Atelier.save_model(d)
	_tell(e, "Модель «%s» готова и уже продаётся. Постройте одну себе!" % d["name"])
	if e == "":
		hud.notify("Новая модель: %s %s" % [_bname, d["name"]], 4.0, UIStyle.ACCENT2)
		_go(page)
	_rebuild()

func _ask_delete() -> void:
	super()
	# the second question is the same, what is deleted is not
	for b: Button in _ask.find_children("*", "Button", true, false):
		if b.text == "Да, удалить":
			for c: Dictionary in b.pressed.get_connections():
				b.pressed.disconnect(c["callable"])
			b.pressed.connect(func() -> void:
				Atelier.drop(String(d["id"]))
				hud.notify("Удалено из студии: %s" % d["name"], 3.0, UIStyle.ACCENT2)
				close())

func _p_kind() -> void:
	if String(d["id"]) == "":
		_choice("Что рисуем", "kind", Atelier.KORDER.map(func(k: String) -> Array: return [k, Atelier.KINDS[k][0]]))
		_list.add_child(UIStyle.button("Автомобиль → конструктор", func() -> void:
			var w := world
			hud._close_overlay()
			CarStudio.open(w), 15))
	var st: Dictionary = Atelier.STYLES[d["kind"]]
	_choice("Дизайн", "style", st.keys().map(func(k: String) -> Array: return [k, st[k][0]]))
	_slide("Размер", -1.0, 1.0, float(d["size"]), func(x: float) -> void: d["size"] = x, func(x: float) -> String: return "%.1f м" % (float(Atelier.style(d)[1]) * (1.0 + 0.1 * x)), "короче", "длиннее")

func _p_engine() -> void:
	_choice("Двигатель", "engine", Atelier.ENGINES.keys().map(func(k: String) -> Array: return [k, Atelier.ENGINES[k][0]]))
	_note("Мощный двигатель быстрее, но дороже. Электрический тихий и не требует бензина.")
	var s := Atelier.spec(d)
	_note("Максимальная скорость: %d км/ч" % Atelier.top_kmh(s))

func _p_mat() -> void:
	_choice("Корпус из", "mat", Atelier.MATS.keys().map(func(k: String) -> Array: return [k, Atelier.MATS[k][0]]))
	_note("Лёгкий корпус разгоняется быстрее. За карбон и титан платят больше.")

func _p_trim() -> void:
	_choice("Комплектация", "trim", Atelier.TRIMS.keys().map(func(k: String) -> Array: return [k, Atelier.TRIMS[k][0]]))
	_head("Дополнительно")
	for k: String in Atelier.OPTIONS:
		var on: bool = k in d["opts"]
		var b := UIStyle.button("%s%s\n%s" % ["● " if on else "", Lang.t(String(Atelier.OPTIONS[k][0])), Lang.t(String(Atelier.OPTIONS[k][3]))], func() -> void:
			if k in d["opts"]:
				(d["opts"] as Array).erase(k)
			else:
				(d["opts"] as Array).append(k)
			_changed(true)
			_go(page), 15)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if on:
			b.add_theme_color_override("font_color", UIStyle.ACCENT2)
		_list.add_child(b)

func _p_paint() -> void:
	_dc("Основной цвет", "c1", AutoBrand.COLORS)
	_dc("Второй цвет", "c2", AutoBrand.COLORS)
	_choice("Покрытие", "finish", AutoBrand.FINISH.map(func(f: Array) -> Array: return [f[0], f[1]]))

func _p_text() -> void:
	_edit("Имя модели", String(d["name"]), 20, func(t: String) -> void: d["name"] = t)
	_choice("Эмблема", "emblem", [[1.0, "Есть"], [0.0, "Нет"]])
	_choice("Название марки на борту", "script", [[1.0, "Есть"], [0.0, "Нет"]])

func _p_series() -> void:
	_slide("Цена", 0.7, 1.6, float(d["price"]), func(x: float) -> void: d["price"] = x, func(x: float) -> String: return "$" + Life.fmt(int(Atelier.worth(d) * x / 100.0) * 100), "дешевле", "дороже")
	_note("Рынок считает честной ценой $%s. Дороже: больше с каждой продажи, но покупателей меньше." % Life.fmt(Atelier.worth(d)))
	var id := String(d["id"])
	var m := Atelier.model(id)
	if m.is_empty():
		_note("После сохранения модель начнут строить и продавать партнёры. Они появятся на дорогах, у причалов и на аэродроме.")
		return
	_note("Продано: %d • в день: %.1f • прибыль в день: $%s" % [int(m["sold"]), Atelier.orders(m), Life.fmt(Atelier.gain(m))])
	_list.add_child(UIStyle.button("Поставить эту цену", func() -> void:
		m["price"] = d["price"]
		_tell("", "Новая цена: $%s" % Life.fmt(Atelier.price(m)))
		_go("series"), 17))
	_list.add_child(UIStyle.button("Остановить продажи" if bool(m["on"]) else "Снова продавать", func() -> void:
		m["on"] = not bool(m["on"])
		d["on"] = m["on"]
		Atelier.rev += 1
		_go("series"), 17))
