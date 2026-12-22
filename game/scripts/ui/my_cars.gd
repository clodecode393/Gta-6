class_name MyCars
extends VBoxContainer
## The tab «Мои машины» of the cheat window: every car the player has designed for the own make, with a picture and its
## figures, and buttons that put it into the world. The list is read from the constructor itself (AutoBrand), nothing is
## copied: what is made, changed or deleted there shows up here at once. Any number of cars: the cards are made as one
## scrolls down.

const STEP := 12
const SORTS := [["new", "Сначала новые"], ["name", "По названию"], ["hp", "По мощности"], ["top", "По макс. скорости"], ["z100", "По разгону 0–100"], ["type", "По типу"]]

var cheats: Cheats
var find: LineEdit
var sort: OptionButton
var again: Button
var only_fav: Button
var drive: Button
var info: Label
var list: VBoxContainer
var cards := {}                    # id -> {root, pic, call, off, sig}
var _scroll: ScrollContainer
var _ids: Array = []               # what matches, in order
var _rev := -1
var _brand := ""
var _shots: Array = []             # ids whose pictures are still to be taken
var _photo: CarPhoto
var _none: Label

func setup(c: Cheats, sc: ScrollContainer) -> void:
	cheats = c
	_scroll = sc
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 4)
	again = UIStyle.button("↻ Вызвать снова", func() -> void: cheats.call_own(String(AutoBrand.st().get("last_call", "")), drive.button_pressed), 15)
	again.clip_text = true
	again.alignment = HORIZONTAL_ALIGNMENT_CENTER
	again.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
	add_child(again)
	find = LineEdit.new()
	find.placeholder_text = "Поиск по названию…"
	find.clear_button_enabled = true
	find.add_theme_font_size_override("font_size", 14)
	find.text_changed.connect(func(_q: String) -> void: rebuild())
	add_child(find)
	var r := HBoxContainer.new()
	add_child(r)
	sort = OptionButton.new()
	for s: Array in SORTS:
		sort.add_item(s[1])
	sort.clip_text = true
	sort.fit_to_longest_item = false
	sort.custom_minimum_size = Vector2(120, 0)
	sort.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sort.add_theme_font_size_override("font_size", 14)
	sort.item_selected.connect(func(_i: int) -> void: rebuild())
	r.add_child(sort)
	only_fav = _switch("★", Color(1.0, 0.8, 0.2), "Только избранные")
	only_fav.toggled.connect(func(_on: bool) -> void: rebuild())
	r.add_child(only_fav)
	var r2 := HBoxContainer.new()
	add_child(r2)
	drive = _switch("Сразу за руль: нет", Color(0.55, 1.0, 0.65), "Вызвать машину и сразу сесть в неё")
	drive.toggled.connect(func(on: bool) -> void: drive.text = "Сразу за руль: да" if on else "Сразу за руль: нет")
	drive.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(drive)
	var off := UIStyle.button("Убрать все", func() -> void:
		cheats.remove_own()
		tick(), 14)
	off.alignment = HORIZONTAL_ALIGNMENT_CENTER
	r2.add_child(off)
	info = UIStyle.label("", 13, Color(0.7, 0.75, 0.85))
	info.clip_text = true
	add_child(info)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	add_child(list)
	_none = UIStyle.label("", 15, Color(0.8, 0.82, 0.9))
	_none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_none.custom_minimum_size = Vector2(200, 0)
	add_child(_none)
	_photo = CarPhoto.new()
	add_child(_photo)

## a button that stays on: its letters take the colour
func _switch(t: String, col: Color, tip: String) -> Button:
	var c := UIStyle.button(t, func() -> void: pass, 14)
	c.toggle_mode = true
	c.tooltip_text = tip
	c.alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.custom_minimum_size = Vector2(38, 0)
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		c.add_theme_color_override(k, Color(0.6, 0.63, 0.72))
	for k2 in ["font_pressed_color", "font_hover_pressed_color"]:
		c.add_theme_color_override(k2, col)
	return c

func look_for(name_: String) -> void:
	only_fav.set_pressed_no_signal(false)
	find.text = name_
	rebuild()

## four times a second while the window is open
func tick() -> void:
	if not is_inside_tree():
		return
	if _rev != AutoBrand.rev or _brand != String(AutoBrand.brand().get("name", "")):
		rebuild()
		cheats.drop_deleted()
	var last := String(AutoBrand.st().get("last_call", ""))
	again.visible = last != "" and not AutoBrand.model(last).is_empty()
	if again.visible:
		again.text = "↻ Вызвать снова: %s" % VehicleCatalog.spec(last)["name"]
	for id: String in cards:
		var here := cheats.called(id) != null
		(cards[id]["off"] as Button).visible = here
		(cards[id]["call"] as Button).text = "Вызвать заново" if here else "Заспавнить"
	info.text = "Машин: %d из %d • вызвано: %d" % [_ids.size(), AutoBrand.models().size(), cheats.called_count()]
	if not is_visible_in_tree():
		return
	# more cards when one nears the end of the list
	if list.get_child_count() < _ids.size():
		var bar := _scroll.get_v_scroll_bar()
		if bar.value + bar.page > bar.max_value - 260.0:
			_more()
	if not _photo.busy:
		for id2: String in _ids:
			if cards.has(id2) and (cards[id2]["pic"] as TextureRect).texture == null:
				var y := (cards[id2]["root"] as Control).get_global_rect()
				if y.intersects(_scroll.get_global_rect().grow(120.0)):
					_photo.take(id2, cards[id2]["pic"])
					break

func rebuild() -> void:
	_rev = AutoBrand.rev
	_brand = String(AutoBrand.brand().get("name", ""))
	var at := _scroll.scroll_vertical
	var had := list.get_child_count()
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	cards.clear()
	_ids = pick(find.text, String(SORTS[maxi(sort.selected, 0)][0]), only_fav.button_pressed)
	_none.visible = _ids.is_empty()
	if AutoBrand.models().is_empty():
		_none.text = "Здесь появятся машины вашей марки. Создайте первую: телефон → «Автоимперия» → «Новая модель», затем «Сохранить модель»."
	elif only_fav.button_pressed and find.text == "":
		_none.text = "В избранном пока пусто: нажмите ★ на карточке машины."
	else:
		_none.text = "Ничего не найдено."
	_more(maxi(STEP, had))
	_scroll.set_deferred("scroll_vertical", at)

## the ids of the player's models that match, sorted; favourites always come first
static func pick(q: String, by: String, fav_only := false) -> Array:
	q = q.strip_edges().to_lower()
	var fav := AutoBrand.favs()
	var rows := []
	var n := 0
	for m: Dictionary in AutoBrand.models():
		n += 1
		var id := String(m["id"])
		var s := VehicleCatalog.spec(id)
		if q != "" and not String(s["name"]).to_lower().contains(q) or fav_only and not fav.has(id):
			continue
		var key: Variant = -n
		match by:
			"name": key = String(m["name"]).to_lower()
			"hp": key = -int(s["hp"])
			"top": key = -float(figures(id)["top"])
			"z100": key = float(figures(id)["z100"])
			"type": key = "%s %s" % [AutoBrand.BODIES[m["body"]][0], String(m["name"]).to_lower()]
		rows.append([0 if fav.has(id) else 1, key, n, id])
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0] < b[0]
		return a[1] < b[1] if a[1] != b[1] else a[2] < b[2])
	return rows.map(func(r: Array) -> String: return r[3])

static var _figs := {}

## the same figures the constructor shows
static func figures(id: String) -> Dictionary:
	var s := VehicleCatalog.spec(id)
	var sig := hash(s["design"])
	if not _figs.has(id) or int(_figs[id][0]) != sig:
		_figs[id] = [sig, AutoBrand.figures(s)]
	return _figs[id][1]

func _more(count := STEP) -> void:
	for id: String in _ids.slice(list.get_child_count(), list.get_child_count() + count):
		_card(id)

func _card(id: String) -> void:
	var m := AutoBrand.model(id)
	var s := VehicleCatalog.spec(id)
	var f := figures(id)
	var pn := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.12, 0.18, 0.95)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(6)
	pn.add_theme_stylebox_override("panel", sb)
	list.add_child(pn)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	pn.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var lg := BrandLogo.new()
	lg.logo = AutoBrand.brand().get("logo", {})
	lg.custom_minimum_size = Vector2(34, 30)
	lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(lg)
	var nm := UIStyle.label(String(s["name"]) + (" (снята)" if bool(m.get("retired", false)) else ""), 17, Color.WHITE, true)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.tooltip_text = String(s["name"])
	nm.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(nm)
	var on := AutoBrand.favs().has(id)
	var star := UIStyle.button("★", func() -> void: AutoBrand.set_fav(id, not AutoBrand.favs().has(id)), 18)
	star.custom_minimum_size = Vector2(34, 28)
	star.alignment = HORIZONTAL_ALIGNMENT_CENTER
	star.tooltip_text = "Убрать из избранного" if on else "В избранное"
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		star.add_theme_color_override(k, Color(1.0, 0.8, 0.2) if on else Color(0.45, 0.47, 0.55))
	head.add_child(star)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(132, 78)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.texture = CarPhoto.known(id)
	row.add_child(pic)
	var z := float(f["z100"])
	var t := UIStyle.label("%s\n%d л.с. • %d км/ч\n0–100 км/ч: %s с" % [AutoBrand.BODIES[m["body"]][0], int(s["hp"]), int(f["top"]), ("%.2f" if z < 1.0 else "%.1f") % z], 14, Color(0.88, 0.9, 0.96))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.clip_text = true
	row.add_child(t)
	var w := UIStyle.label("Диски: %s, %s, R%d\nШины: %s" % [AutoBrand.option_name("rim", m["rim"]), String(AutoBrand.row(AutoBrand.RIM_MATS, m["rimm"])[1]).to_lower(), int(m["rimd"]),
		Tyres.DATA[m["tyres"]]["name"]], 13, Color(0.7, 0.74, 0.84))
	w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w.custom_minimum_size = Vector2(200, 0)
	v.add_child(w)
	var act := HBoxContainer.new()
	v.add_child(act)
	var call_b := UIStyle.button("Заспавнить", func() -> void:
		cheats.call_own(id, drive.button_pressed)
		tick(), 15)
	call_b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	call_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	call_b.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
	act.add_child(call_b)
	var edit := UIStyle.button("Изменить", func() -> void: CarStudio.open(cheats.world, id), 15)
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.tooltip_text = "Открыть в конструкторе (там же модель можно удалить)"
	act.add_child(edit)
	var off := UIStyle.button("Убрать", func() -> void:
		cheats.remove_own(id)
		tick(), 15)
	off.alignment = HORIZONTAL_ALIGNMENT_CENTER
	off.add_theme_color_override("font_color", Color(1.0, 0.6, 0.55))
	off.visible = cheats.called(id) != null
	act.add_child(off)
	if Dealers.fits_hall(id):
		var sell := UIStyle.button("Поставить в автосалон…", func() -> void: cheats.world.hud.cheat_window.stock_model(id), 14)
		sell.alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sell)
	cards[id] = {"root": pn, "pic": pic, "call": call_b, "off": off}


## Takes pictures of the cars, one after the other, in a small studio that is only lit for the moment of the shot.
class CarPhoto:
	extends Node
	var busy := false
	var _vp: SubViewport
	var _cam: Camera3D
	static var _album := {}            # id -> [design, picture]

	static func _sig(id: String) -> int:
		return hash(VehicleCatalog.spec(id).get("design", {}))

	static func known(id: String) -> Texture2D:
		return _album[id][1] if _album.has(id) and int(_album[id][0]) == _sig(id) else null

	func take(id: String, into: TextureRect) -> void:
		if known(id) != null:
			into.texture = known(id)
			return
		if DisplayServer.get_name() == "headless":
			return
		busy = true
		if _vp == null:
			_studio()
		var s := VehicleCatalog.spec(id)
		var d: Dictionary = s["design"]
		var car := CustomCar.statue(s, Color(String(d["c1"])), Color(String(d["c2"])))
		_vp.add_child(car)
		var l := float(s["len"])
		_cam.position = Vector3(-l * 0.92, l * 0.36, -l * 1.12)
		_cam.look_at(Vector3(0, float(s["hgt"]) * 0.36, 0))
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var sig := _sig(id)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := _vp.get_texture().get_image()
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		car.queue_free()
		if im != null and not im.is_empty():
			_album[id] = [sig, ImageTexture.create_from_image(im)]
			if is_instance_valid(into):
				into.texture = _album[id][1]
		busy = false

	func _studio() -> void:
		_vp = SubViewport.new()
		_vp.own_world_3d = true
		_vp.size = Vector2i(330, 196)
		_vp.msaa_3d = Viewport.MSAA_4X
		add_child(_vp)
		var we := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.17, 0.19, 0.26)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.78, 0.83, 0.97)
		env.ambient_light_energy = 0.9
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		we.environment = env
		_vp.add_child(we)
		for l: Array in [[Vector3(-50, -145, 0), 1.35], [Vector3(-25, 40, 0), 0.5]]:
			var dl := DirectionalLight3D.new()
			dl.rotation_degrees = l[0]
			dl.light_energy = l[1]
			_vp.add_child(dl)
		var mb := MeshBuilder.new()
		mb.col = Color(0.24, 0.26, 0.33)
		mb.add_cylinder(Vector3(0, -0.1, 0), Vector3.ZERO, 5.5, 5.5, 40, true)
		var fl := MeshInstance3D.new()
		fl.mesh = mb.commit(null, Mats.get_mat("vcolor"))
		_vp.add_child(fl)
		_cam = Camera3D.new()
		_cam.fov = 27.0
		_vp.add_child(_cam)
		_cam.current = true
