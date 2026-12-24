class_name SetupPanel
extends Control
## The race engineer's sheet of one car of the player: every adjustable thing as a slider, five ready set-ups and any
## number of own ones that are kept with the car, tyres (bought once, then changed for free), and what the change
## does: the figures of the set-up in the car next to the ones being tried.

const KEEP := 12

var world: GameWorld
var hud: HUD
var rec := {}             # papers of the car (Game.owned_vehicles)
var car: Vehicle          # the car itself, when it stands in the world
var spec := {}
var su := {}              # being edited
var _was := {}
var _left: VBoxContainer
var _mid: VBoxContainer
var _figs: VBoxContainer
var _msg: Label
var _name: LineEdit
var on_close: Callable

static func open(w: GameWorld, record: Dictionary, vehicle: Vehicle = null, close_cb := Callable()) -> SetupPanel:
	w.hud.close_menu()
	var o := w.hud._open_overlay(true)
	var s := SetupPanel.new()
	s.world = w
	s.hud = w.hud
	s.rec = record
	s.car = vehicle
	s.on_close = close_cb
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(s)
	return s

func _enter_tree() -> void:
	add_to_group("wide")       # (a phone lies down for it, see UIFit)

func up() -> Dictionary:
	if is_instance_valid(car):
		return car.upgrades
	return rec["upgrades"]

func _ready() -> void:
	theme = UIStyle.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	spec = VehicleCatalog.spec(String(rec["model"]))
	su = RaceSetup.of(spec, up()).duplicate()
	_was = su.duplicate()
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.045, 0.065, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var all := VBoxContainer.new()
	all.set_anchors_preset(Control.PRESET_FULL_RECT)
	all.offset_left = 18; all.offset_right = -18; all.offset_top = 12; all.offset_bottom = -12
	add_child(all)
	all.add_child(UIStyle.label("ГОНОЧНЫЕ НАСТРОЙКИ: " + CarMarket.title(rec), 26, UIStyle.ACCENT, true))
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 14)
	all.add_child(row)
	_left = _column(row, 262)
	_mid = _column(row, 0)
	_figs = _column(row, 330)
	_msg = UIStyle.label("Изменения видны сразу, на машину они попадут по кнопке «Поставить на машину».", 16, Color(0.7, 0.72, 0.8))
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	all.add_child(_msg)
	_draw_all()

func _column(row: Control, w: float) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(w, 0)
	if w == 0.0:
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	sc.add_child(v)
	return v

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") or (e.is_action_pressed("ui_cancel") and not get_viewport().gui_get_focus_owner() is LineEdit):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	hud._close_overlay()
	if on_close.is_valid():
		on_close.call()

func _say(t: String, ok := true) -> void:
	_msg.text = t
	_msg.add_theme_color_override("font_color", Color(0.5, 0.95, 0.55) if ok else Color(1.0, 0.5, 0.45))

func _draw_all() -> void:
	for c in [_left, _mid]:
		for x in c.get_children():
			x.queue_free()
	_left.add_child(UIStyle.label("Готовые", 20, UIStyle.ACCENT2, true))
	for n in RaceSetup.NAMES:
		var id: String = n[0]
		var b := UIStyle.button(("● " if String(su["name"]) == id else "") + String(n[1]) + " (" + String(n[2]) + ")", func() -> void:
			su = RaceSetup.preset(id, spec.get("design", {})) if id != "street" else RaceSetup.factory(spec)
			su["name"] = id
			_draw_all(), 16)
		_left.add_child(b)
	_left.add_child(UIStyle.label("Мои наборы", 20, UIStyle.ACCENT2, true))
	var sets: Dictionary = up().get("setups", {})
	for k: String in sets.keys():
		var h := HBoxContainer.new()
		_left.add_child(h)
		var b2 := UIStyle.button(("● " if String(su["name"]) == k else "") + k, func() -> void:
			su = RaceSetup.fix((sets[k] as Dictionary).duplicate())
			su["name"] = k
			_draw_all(), 16)
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b2)
		h.add_child(UIStyle.button("✕", func() -> void:
			drop(k)
			_draw_all(), 16))
	_name = LineEdit.new()
	_name.placeholder_text = "Имя набора"
	_name.max_length = 20
	_left.add_child(_name)
	_left.add_child(UIStyle.button("Сохранить набор", func() -> void:
		var e := keep(_name.text)
		if e == "":
			_draw_all()
		_say("Набор сохранён" if e == "" else e, e == ""), 17))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 14)
	_left.add_child(sp)
	_left.add_child(UIStyle.button("Поставить на машину", func() -> void:
		var e := apply()
		_say("Настройки стоят на машине" if e == "" else e, e == "")
		Audio.play("cash" if e == "" else "ui_error", -6.0)
		_draw_all(), 18))
	_left.add_child(UIStyle.button("Закрыть", close, 18))
	# tyres
	_mid.add_child(UIStyle.label("Шины", 20, UIStyle.ACCENT2, true))
	var g := GridContainer.new()
	g.columns = 3
	_mid.add_child(g)
	for t: String in Tyres.ORDER:
		var x: Dictionary = Tyres.DATA[t]
		var tt := t
		var tb := UIStyle.button("%s\n%s" % [x["name"], "есть" if has_tyres(t) else "$" + Life.fmt(int(x["price"]))], func() -> void:
			su["tyre"] = tt
			su["press"] = float(x["press"])
			su["width"] = float(x["width"])
			_draw_all(), 14)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if String(su["tyre"]) == t:
			tb.add_theme_color_override("font_color", UIStyle.ACCENT2)
		g.add_child(tb)
	var last := "Шины"
	for k in RaceSetup.KEYS:
		if String(k[1]) != last:
			last = String(k[1])
			_mid.add_child(UIStyle.label(last, 20, UIStyle.ACCENT2, true))
		var key: String = k[0]
		var h := HBoxContainer.new()
		_mid.add_child(h)
		var a := UIStyle.label(String(k[2]), 16)
		a.custom_minimum_size = Vector2(230, 0)
		h.add_child(a)
		var s := HSlider.new()
		s.min_value = float(k[3])
		s.max_value = float(k[4])
		s.step = (s.max_value - s.min_value) / 100.0
		s.value = float(su[key])
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(s)
		var val := UIStyle.label(CarStudio.setup_text(float(su[key]), key), 16, UIStyle.ACCENT2)
		val.custom_minimum_size = Vector2(70, 0)
		h.add_child(val)
		s.value_changed.connect(func(q: float) -> void:
			su[key] = q
			val.text = CarStudio.setup_text(q, key)
			_figures())
	var ab := CheckButton.new()
	ab.text = "Антиблокировка тормозов (ABS)"
	ab.button_pressed = bool(su["abs"])
	ab.toggled.connect(func(on: bool) -> void: su["abs"] = on)
	_mid.add_child(ab)
	_figures()

func _figures() -> void:
	for x in _figs.get_children():
		x.queue_free()
	_figs.add_child(UIStyle.label("Стоит сейчас → с новыми", 20, UIStyle.ACCENT2, true))
	var a := AutoBrand.figures(spec, _was)
	var b := AutoBrand.figures(spec, su)
	var a0 := AutoBrand.surfaces(spec, _was)
	var b0 := AutoBrand.surfaces(spec, su)
	for q in [["0–100 км/ч", a["z100"], b["z100"], "%.2f с", -1], ["Скорость", a["top"], b["top"], "%d км/ч", 1], ["Торможение со 100", a["brake"], b["brake"], "%.1f м", -1], ["Прижим на 200 км/ч", a["down"], b["down"], "%d кг", 1],
			["Сцепление: сухо", a0[0], b0[0], "%.2f g", 1], ["Сцепление: дождь", a0[1], b0[1], "%.2f g", 1], ["Сцепление: снег", a0[2], b0[2], "%.2f g", 1]]:
		var better := (float(q[2]) - float(q[1])) * int(q[4])
		_figs.add_child(UIStyle.label(String(q[0]), 15, Color(0.68, 0.71, 0.8)))
		_figs.add_child(UIStyle.label("%s → %s" % [String(q[3]) % q[1], String(q[3]) % q[2]], 20, Color(0.5, 0.95, 0.55) if better > 0.005 else (Color(1.0, 0.55, 0.5) if better < -0.005 else Color.WHITE), true))
	var t := Tyres.condition_text(float(up().get("tyre_wear", 0.0)))
	var l := UIStyle.label("Шины на машине: %s, %s%s" % [Tyres.name_of(String(_was["tyre"])).to_lower(), t, " • температура %d°" % int(car.tyre_t) if is_instance_valid(car) else ""], 15, Color(0.75, 0.78, 0.86))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_figs.add_child(l)
	if float(up().get("tyre_wear", 0.0)) > 0.1:
		var pr := int(float(Tyres.DATA[_was["tyre"]]["price"]) * 0.8)
		_figs.add_child(UIStyle.button("Новый комплект — $" + Life.fmt(pr), func() -> void:
			if Game.spend(pr, "Комплект шин"):
				up()["tyre_wear"] = 0.0
				_store()
				_say("Поставлены новые шины")
				_figures(), 16))

# ------------------------------------------------------------------ actions (also used by the tests)
## what a set of tyres costs a car with these parts: 0 when it has one
static func tyre_price(u: Dictionary, t: String) -> int:
	if t in (u.get("tyre_sets", []) as Array) or t == String(u.get("tyres", "road")) or (u.get("setup") is Dictionary and t == String(u["setup"].get("tyre", ""))):
		return 0
	return int(Tyres.DATA[t]["price"])

static func own_tyre(u: Dictionary, t: String) -> void:
	var l: Array = u.get("tyre_sets", [])
	for x: String in [t, String(u.get("tyres", "road"))]:
		if not x in l:
			l.append(x)
	u["tyre_sets"] = l

func has_tyres(t: String) -> bool:
	return t == String(_was["tyre"]) or t == String(RaceSetup.factory(spec)["tyre"]) or t in (up().get("tyre_sets", []) as Array)

func keep(title: String) -> String:
	var n := title.strip_edges()
	if n == "":
		n = "Набор %d" % ((up().get("setups", {}) as Dictionary).size() + 1)
	if not up().has("setups"):
		up()["setups"] = {}
	var sets: Dictionary = up()["setups"]
	if sets.size() >= KEEP and not sets.has(n):
		return "Уже %d наборов: удалите лишний." % KEEP
	var c := su.duplicate()
	c["name"] = n
	sets[n] = c
	su["name"] = n
	_store()
	return ""

func drop(n: String) -> void:
	(up().get("setups", {}) as Dictionary).erase(n)
	_store()

func apply() -> String:
	var t := String(su["tyre"])
	if not has_tyres(t):
		var pr := int(Tyres.DATA[t]["price"])
		if not Game.spend(pr, "Шины: " + Tyres.name_of(t)):
			return "Комплект «%s» стоит $%s." % [Tyres.name_of(t), Life.fmt(pr)]
	var u := up().duplicate(true)
	var own: Array = u.get("tyre_sets", [])
	for x in [t, String(_was["tyre"])]:
		if not x in own:
			own.append(x)
	u["tyre_sets"] = own
	RaceSetup.put(u, su)
	if is_instance_valid(car):
		car.apply_upgrades(u)
	else:
		rec["upgrades"] = u
	_was = su.duplicate()
	_store()
	return ""

func _store() -> void:
	if is_instance_valid(car):
		rec["upgrades"] = car.upgrades.duplicate(true)
