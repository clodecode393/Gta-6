class_name AuctionPanel
extends Control
## The auction hall on the screen: the car on a turning stage, the price, who has bid, three buttons. The sale itself is
## AuctionSale, the panel only shows it and gives the player's bids to it.

var world: GameWorld
var hud: HUD
var sale: AuctionSale
var lot := {}
var _list: VBoxContainer
var _name: Label
var _about: Label
var _price: Label
var _who: Label
var _call: Label
var _bar: ProgressBar
var _log: VBoxContainer
var _btns: VBoxContainer
var _vp: SubViewport
var _stage: Node3D
var _seen := -1
var _last_call := ""

static func open(w: GameWorld, n := -1) -> AuctionPanel:
	w.hud.close_menu()
	var o := w.hud._open_overlay(true)
	var s := AuctionPanel.new()
	s.world = w
	s.hud = w.hud
	for l: Dictionary in Auction.lots():
		if int(l["n"]) == n:
			s.lot = l
	if s.lot.is_empty():
		s.lot = Auction.next_lot()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(s)
	return s

func _enter_tree() -> void:
	add_to_group("wide")       # (a phone lies down for it, see UIFit)

func _ready() -> void:
	theme = UIStyle.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.035, 0.04, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16; row.offset_right = -16; row.offset_top = 12; row.offset_bottom = -12
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	row.add_child(left)
	left.add_child(UIStyle.label("АУКЦИОН", 30, Color(1.0, 0.82, 0.4), true))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	sc.add_child(_list)
	left.add_child(UIStyle.button("Выйти", close, 18))
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	_name = UIStyle.label("", 28, Color.WHITE, true)
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.clip_text = true
	mid.add_child(_name)
	_about = UIStyle.label("", 16, Color(0.82, 0.8, 0.78))
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(_about)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	box.add_child(_vp)
	_hall()
	_call = UIStyle.label("", 26, Color(1.0, 0.86, 0.5), true)
	_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_call)
	_bar = ProgressBar.new()
	_bar.max_value = AuctionSale.WAIT
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 10)
	mid.add_child(_bar)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(312, 0)
	row.add_child(right)
	right.add_child(UIStyle.label("Цена", 18, Color(0.7, 0.68, 0.66)))
	_price = UIStyle.label("", 40, UIStyle.MONEY, true)
	right.add_child(_price)
	_who = UIStyle.label("", 18, Color(0.9, 0.88, 0.85))
	_who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_who.custom_minimum_size = Vector2(300, 48)
	right.add_child(_who)
	_btns = VBoxContainer.new()
	_btns.add_theme_constant_override("separation", 6)
	right.add_child(_btns)
	right.add_child(UIStyle.label("Ставки", 18, Color(0.7, 0.68, 0.66)))
	var sl := ScrollContainer.new()
	sl.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(sl)
	_log = VBoxContainer.new()
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.add_child(_log)
	show_lot(lot)

func _hall() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.045, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.78, 0.75)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	_vp.add_child(we)
	for l: Array in [[Vector3(-52, -140, 0), 1.3], [Vector3(-30, 55, 0), 0.6]]:
		var dl := DirectionalLight3D.new()
		dl.rotation_degrees = l[0]
		dl.light_energy = l[1]
		dl.light_color = Color(1.0, 0.94, 0.84)
		_vp.add_child(dl)
	var mb := MeshBuilder.new()
	mb.col = Color(0.3, 0.12, 0.12)
	mb.add_box(Vector3(-14, -0.4, -9), Vector3(14, -0.25, 9), true)
	mb.col = Color(0.14, 0.13, 0.15)
	mb.add_cylinder(Vector3(0, -0.25, 0), Vector3.ZERO, 3.6, 3.6, 48, true)
	mb.col = Color(0.62, 0.12, 0.14)
	for k in 15:
		mb.add_cylinder(Vector3(-10.5 + k * 1.5, -0.3, -5.6 - 0.25 * (k % 2)), Vector3(-10.5 + k * 1.5, 5.4, -5.6 - 0.25 * (k % 2)), 0.85, 0.85, 10, false)
	mb.col = Color(0.95, 0.74, 0.32)
	mb.add_box(Vector3(-11.5, 4.7, -4.9), Vector3(11.5, 4.95, -4.7), true)
	var fl := MeshInstance3D.new()
	fl.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	_vp.add_child(fl)
	_stage = Node3D.new()
	_vp.add_child(_stage)
	var cam := Camera3D.new()
	cam.fov = 34.0
	_vp.add_child(cam)
	cam.position = Vector3(0, 2.3, 8.6)
	cam.look_at_from_position(cam.position, Vector3(0, 0.75, 0))
	cam.current = true

func show_lot(l: Dictionary) -> void:
	lot = l
	sale = null
	_seen = -1
	for c in _stage.get_children():
		c.queue_free()
	if not l.is_empty():
		var n := EmpireWorld.car_node(l, false, false)
		_stage.add_child(n)
		_name.text = "%s %d: %s" % [Lang.t("Лот"), int(l["n"]), CarMarket.title(l)]
		_about.text = CarMarket.describe(l) + (" • " + Lang.t(String(l["note"])) if String(l["note"]) != "" else "") + "\n" + Lang.t("Оценка экспертов: %s") % ("$%s – $%s" % [Life.fmt(int(int(l["worth"]) * 0.85 / 100) * 100), Life.fmt(int(int(l["worth"]) * 1.15 / 100) * 100)])
	_draw_list()

func _draw_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	for l: Dictionary in Auction.lots():
		var end := String(l["end"])
		var t := "%d. %s" % [int(l["n"]), CarMarket.title(l)]
		var b := UIStyle.button(t + "\n" + (("$" + Life.fmt(int(l["start"]))) if end == "" else (Lang.t("не продана") if end == "back" else "$%s • %s" % [Life.fmt(int(l["sold"])), Lang.t("вы") if end == "me" else end])), func() -> void: show_lot(l), 16)
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = sale != null and not sale.done
		if int(l["n"]) == int(lot.get("n", -1)):
			b.add_theme_color_override("font_color", Color(1.0, 0.82, 0.4))
		elif end != "":
			b.modulate = Color(1, 1, 1, 0.55)
		_list.add_child(b)

func _add(t: String, cb: Callable, on := true, c := Color(0.2, 0.45, 0.85)) -> void:
	var b := UIStyle.button(t, cb, 20)
	b.custom_minimum_size = Vector2(0, 44)
	b.disabled = not on
	b.self_modulate = c.lerp(Color.WHITE, 0.55)
	_btns.add_child(b)

func _refresh() -> void:
	for c in _btns.get_children():
		c.queue_free()
	for c2 in _log.get_children():
		c2.queue_free()
	if lot.is_empty():
		_call.text = "Сегодня торгов больше нет"
		return
	if sale == null:
		var over := String(lot["end"]) != ""
		_price.text = "$" + Life.fmt(int(lot["sold"]) if over else int(lot["start"]))
		_who.text = "Начальная цена" if not over else ("Продано" if String(lot["end"]) != "back" else "Не продана")
		_call.text = "" if not over else "Торги по этому лоту закончены"
		_bar.value = 0
		if not over:
			_add("Начать торги", begin)
			if int(lot["own"]) >= 0:
				_add("Снять с торгов", func() -> void:
					Auction.withdraw(lot)
					show_lot(Auction.next_lot()), true, Color(0.7, 0.2, 0.2))
		_add("Следующий лот", next)
		return
	_price.text = "$" + Life.fmt(sale.price)
	_who.text = "Ставок ещё нет" if sale.leader == "" else ("Ваша ставка выше всех!" if sale.leader == "me" else Lang.t("Впереди: %s") % Lang.t(sale.leader))
	if sale.done:
		_who.text = sale.result
		_add("Следующий лот", next)
	elif int(lot["own"]) < 0:
		_add("Поставить $%s" % Life.fmt(sale._mine(1.0)), bid.bind(1.0), sale.can_bid() == "")
		_add("Уверенно: $%s" % Life.fmt(sale._mine(3.0)), bid.bind(3.0), sale.can_bid(3.0) == "", Color(0.85, 0.55, 0.1))
		_add("Больше не ставлю", func() -> void:
			sale.play_out()
			_done(), sale.leader != "me", Color(0.5, 0.5, 0.55))
	for e: Array in sale.log.slice(0, 14):
		_log.add_child(UIStyle.label("$%s  %s" % [Life.fmt(int(e[1])), Lang.t("вы") if String(e[0]) == "me" else Lang.t(String(e[0]))], 16, UIStyle.MONEY if String(e[0]) == "me" else Color(0.85, 0.82, 0.8)))

func begin() -> void:
	sale = AuctionSale.new(lot)
	Audio.play("ui_click")
	_draw_list()
	_refresh()

func bid(more: float) -> void:
	var e := sale.bid(more)
	if e != "":
		_who.text = e
	else:
		Audio.play("cash", -8.0)
		_refresh()

func next() -> void:
	var l := Auction.lots()
	var at := l.find(lot)
	for k in l.size():
		var q: Dictionary = l[(at + 1 + k) % l.size()]
		if String(q["end"]) == "":
			show_lot(q)
			return
	show_lot(lot)

func _done() -> void:
	Audio.play("cash" if String(lot["end"]) == "me" else "ui_click")
	_draw_list()
	_refresh()

func _process(delta: float) -> void:
	if _stage != null:
		_stage.rotate_y(delta * 0.35)
	if _seen < 0:
		_seen = 0
		_refresh()
	if sale == null:
		return
	if not sale.done:
		var n := sale.log.size()
		sale.step(minf(delta, 0.1))
		if sale.done:
			_done()
		elif sale.log.size() != n:
			Audio.play("ui_click", -6.0)
			_refresh()
	_bar.value = clampf(sale.left, 0.0, AuctionSale.WAIT)
	var c := sale.call_out()
	if c != _last_call:
		_last_call = c
		_call.text = c

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	# whoever leaves in the middle lets the others finish; his own last bid stays
	if sale != null and not sale.done:
		sale.play_out()
		Game.notify.emit(sale.result, 4.0)
	hud._close_overlay()
