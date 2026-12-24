class_name AirPanel
extends Control
## Tickets on one screen: the flights of an airport with their times, delays and fares, the class and the seat on a plan
## of the cabin, check-in with luggage, the boarding pass, one's own tickets. At the counters, at the machines, in the
## telephone. Pages: "buy" ({al}), "seat" ({f}), "check" ({t, queue}), "mine".

signal closed

const DIM := Color(0.7, 0.75, 0.84)
const QUEUE := 0.15             # hours in the queue of the economy class

var world: GameWorld
var port := ""
var page := "buy"
var args := {}
var remote := false             # from the telephone: any airport can be chosen, no counter
var to := "*"
var day := -1
var cls := "eco"
var seat := ""
var f := {}
var _body: VBoxContainer
var _money: Label
var _head: HBoxContainer
var _plan: SeatPlan
var _bags := 1

static func open(w: GameWorld, id: String, pg := "buy", a := {}, from_phone := false) -> AirPanel:
	w.hud.close_menu()
	var o := w.hud._open_overlay(true)
	var p := AirPanel.new()
	p.world = w
	p.port = id
	p.page = pg
	p.args = a
	p.remote = from_phone
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	o.add_child(p)
	return p

func _enter_tree() -> void:
	add_to_group("wide")       # (a phone lies down for it, see UIFit)

func _ready() -> void:
	theme = UIStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for m in ["margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(m, 26)
	add_child(mc)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 1120
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.065, 0.1, 1.0)
	sb.border_color = Color(0.2, 0.36, 0.55)
	sb.border_width_top = 4
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	mc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	_head = HBoxContainer.new()
	_head.add_theme_constant_override("separation", 10)
	v.add_child(_head)
	_body = VBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	v.add_child(_body)
	show_page(page, args)

func close() -> void:
	world.hud._close_overlay()
	closed.emit()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if page == "seat":
			show_page("buy", {})
		else:
			close()

func show_page(pg: String, a: Dictionary) -> void:
	page = pg
	args = a
	for c in _head.get_children():
		c.queue_free()
	for c2 in _body.get_children():
		c2.queue_free()
	var tl := UIStyle.label("АВИАБИЛЕТЫ", 30, UIStyle.ACCENT, true)
	_head.add_child(tl)
	_head.add_child(UIStyle.label("%s (%s)   %s" % [tr(Air.PORT_NAME[port]), Air.PORT_CODE[port], Air.clock(Air.now())], 19, DIM))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.add_child(gap)
	_money = UIStyle.label("$" + Life.fmt(Game.funds()), 22, UIStyle.MONEY, true)
	_head.add_child(_money)
	_head.add_child(_tab("Рейсы", "buy"))
	_head.add_child(_tab("Мои билеты", "mine"))
	_head.add_child(UIStyle.button("Закрыть", close, 18))
	match pg:
		"buy": _buy()
		"seat": _seat()
		"check": _check()
		"mine": _mine()

func _tab(text: String, pg: String) -> Button:
	var b := UIStyle.button(text, func() -> void: show_page(pg, {}), 18)
	b.disabled = page == pg
	return b

func _text(s: String, size_ := 17, col := Color(0.92, 0.94, 0.98), wrap := false) -> Label:
	var l := UIStyle.label(s, size_, col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _cell(s: String, w: float, size_ := 17, col := Color(0.92, 0.94, 0.98)) -> Label:
	var l := _text(s, size_, col)
	l.custom_minimum_size.x = w
	l.clip_text = true
	return l

# ------------------------------------------------------------------ the flights
func _buy() -> void:
	if remote:
		var hf := HBoxContainer.new()
		hf.add_child(_cell("Откуда", 90, 17, DIM))
		for id: String in Air.PORTS:
			var b := UIStyle.button(Air.PORT_NAME[id], func() -> void:
				port = id
				to = "*"
				show_page("buy", {}), 16)
			b.disabled = id == port
			hf.add_child(b)
		_body.add_child(hf)
	var h := HBoxContainer.new()
	h.add_child(_cell("Куда", 90, 17, DIM))
	for id2: String in ["*"] + Air.PORTS:
		if id2 == port:
			continue
		var b2 := UIStyle.button("Все" if id2 == "*" else String(Air.PORT_NAME[id2]), func() -> void:
			to = id2
			show_page("buy", {}), 16)
		b2.disabled = id2 == to
		h.add_child(b2)
	_body.add_child(h)
	var hd := HBoxContainer.new()
	hd.add_child(_cell("Когда", 90, 17, DIM))
	for d in range(-1, 7):
		var b3 := UIStyle.button("Ближайшие" if d < 0 else Air.day_text(Game.day + d), func() -> void:
			day = d
			show_page("buy", {}), 16)
		b3.disabled = d == day
		hd.add_child(b3)
	_body.add_child(hd)
	var top := HBoxContainer.new()
	for c: Array in [["Вылет", 150.0], ["Прилёт", 80.0], ["Рейс", 90.0], ["Куда", 170.0], ["Авиакомпания", 170.0], ["Самолёт", 190.0], ["Состояние", 130.0], ["Цена от", 90.0]]:
		top.add_child(_cell(c[0], c[1], 15, DIM))
	_body.add_child(top)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 3)
	sc.add_child(list)
	var from := Air.now() if day <= 0 else (Game.day + day) * 24.0
	var n := 0
	for q: Dictionary in Air.board(port, from, 40, false, to):
		if day >= 0 and int(q["day"]) != Game.day + day or args.has("al") and String(q["al"]) != String(args["al"]):
			continue
		if Air.now() > float(q["t0"]) + float(q["late"]) - Air.CLOSE:
			continue
		list.add_child(_flight_row(q))
		n += 1
		if n >= 24:
			break
	if n == 0:
		list.add_child(_text("На этот день рейсов нет. Выберите другой день.", 18, DIM))
	_body.add_child(_text("Чем раньше куплен билет, тем он дешевле: за три дня и больше — до 25 %%. Регистрация открывается за %d ч. и закрывается за %d мин. до вылета." % [int(Air.OPEN), int(Air.CLOSE * 60)], 15, DIM, true))

func _flight_row(q: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = 38
	b.pressed.connect(func() -> void: pick(q))
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var li: Dictionary = Air.LINES[q["al"]]
	var st := Air.status(q)
	var lo := 1 << 30
	for c: String in Air.CLASSES:
		lo = mini(lo, Air.fare(q, c))
	for c2: Array in [["  %s, %s" % [Air.clock(q["t0"]), tr(Air.day_text(q["day"]))], 150.0, Color.WHITE], [Air.clock(q["t1"]), 80.0, Color.WHITE], [q["no"], 90.0, Color(0.98, 0.85, 0.4)],
			[Air.PORT_NAME[q["to"]], 170.0, Color.WHITE], [li["name"], 170.0, (li["line"] as Color).lerp(Color.WHITE, 0.35)], [Air.TYPES[q["type"]]["name"], 190.0, DIM], [st[0], 130.0, st[1]], ["$" + Life.fmt(lo), 90.0, UIStyle.MONEY]]:
		var l := _cell(c2[0], c2[1], 17, c2[2])
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
	return b

func pick(q: Dictionary) -> void:
	f = q
	if Air.free_seats(q, cls) == 0:
		for c: String in Air.CLASSES:
			if Air.free_seats(q, c) > 0:
				cls = c
	seat = Air.best_seat(q, cls)
	show_page("seat", {})

# ------------------------------------------------------------------ class and seat
func _seat() -> void:
	var li: Dictionary = Air.LINES[f["al"]]
	var ty: Dictionary = Air.TYPES[f["type"]]
	_body.add_child(_text("%s   %s → %s   %s, %s — %s" % [f["no"], tr(Air.PORT_NAME[f["from"]]), tr(Air.PORT_NAME[f["to"]]), tr(Air.day_text(f["day"])), Air.clock(f["t0"]), Air.clock(f["t1"])], 22, Color(0.98, 0.85, 0.4)))
	_body.add_child(_text("%s, %s.  %s: %s." % [tr(String(li["name"])), tr(String(li["text"])), ty["name"], tr(String(ty["text"]))], 16, DIM, true))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_body.add_child(h)
	for c: String in Air.CLASSES:
		var free := Air.free_seats(f, c)
		var b := Button.new()
		b.custom_minimum_size = Vector2(352, 128)
		b.toggle_mode = true
		b.button_pressed = c == cls
		b.disabled = free == 0
		b.pressed.connect(func() -> void:
			cls = c
			seat = Air.best_seat(f, c)
			show_page("seat", {}))
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		for l: Label in [_text("%s   $%s" % [tr(Air.CLASS_NAME[c]), Life.fmt(Air.fare(f, c))], 22, Air.CLASS_COLOR[c] if c != cls else Color.WHITE), _text(Air.CLASS_TEXT[c], 14, Color(0.85, 0.88, 0.93), true), _text("Свободно мест: %d" % free, 14, DIM)]:
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(l)
		h.add_child(b)
	_plan = SeatPlan.new()
	_plan.setup(f, seat)
	_plan.chosen.connect(func(id: String, c3: String) -> void:
		seat = id
		cls = c3
		show_page("seat", {}))
	var cc := CenterContainer.new()
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cc.add_child(_plan)
	_body.add_child(cc)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	_body.add_child(foot)
	foot.add_child(UIStyle.button("Назад", func() -> void: show_page("buy", {}), 20))
	var tx := _text("Место %s, %s" % [seat, tr(Air.CLASS_NAME[cls])] if seat != "" else "Выберите место на схеме", 20)
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(tx)
	var buy := UIStyle.button("Купить за $%s" % Life.fmt(Air.fare(f, cls)), purchase, 22)
	buy.disabled = seat == ""
	foot.add_child(buy)

func purchase() -> void:
	var err := Air.buy(f, cls, seat)
	if err != "":
		world.hud.notify(err, 4.0, Color(1.0, 0.6, 0.5))
		Audio.play("ui_error", -6.0)
		return
	Audio.play("cash", -4.0)
	var t: Dictionary = Air.tickets()[-1]
	PhoneData.message("air", "Билет куплен: рейс %s, %s, вылет %s в %s, место %s." % [t["no"], tr(Air.PORT_NAME[t["to"]]), tr(Air.day_text(int(float(t["t0"]) / 24.0))), Air.clock(t["t0"]), t["seat"]])
	show_page("check" if not remote and Air.can_check_in(t) == "" else "mine", {"t": t, "queue": false})

# ------------------------------------------------------------------ check-in
func _check() -> void:
	var t: Dictionary = args["t"]
	_pass_card(t)
	if String(t["state"]) == "checked":
		var dep := float(t["t0"]) + Air.late_of(t)
		_body.add_child(_text("Вы зарегистрированы. Пройдите контроль безопасности и поднимитесь к выходу %s. Посадка с %s." % [Air.gate_name(t["from"], t["g0"]), Air.clock(dep - Air.BOARD)], 20, Color(0.6, 1.0, 0.7), true))
		return
	var err := Air.can_check_in(t)
	if err != "":
		_body.add_child(_text(err, 20, Color(1.0, 0.7, 0.5)))
		return
	var free: int = Air.CLASS_BAGS[t["cls"]]
	_bags = clampi(_bags, 0, 5)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_body.add_child(h)
	h.add_child(_text("Багаж: %d" % _bags, 20))
	h.add_child(UIStyle.button("−", func() -> void:
		_bags = maxi(_bags - 1, 0)
		show_page("check", args), 20))
	h.add_child(UIStyle.button("+", func() -> void:
		_bags = mini(_bags + 1, 5)
		show_page("check", args), 20))
	var extra := maxi(_bags - free, 0) * Air.BAG_PRICE
	h.add_child(_text("бесплатно %d, сверх нормы — $%d за место%s" % [free, Air.BAG_PRICE, "   к оплате: $%d" % extra if extra > 0 else ""], 17, DIM))
	if Game.weapons.size() > int(Game.weapons.has("fists")):
		_body.add_child(_text("Оружие в салон нельзя: оно полетит в багаже, его вернут на ленте в аэропорту прилёта." if _bags > 0 else "Без багажа оружие не пропустят на контроле.", 17, Color(1.0, 0.8, 0.5), true))
	if bool(args.get("queue", false)):
		_body.add_child(_text("В очереди эконом-класса придётся постоять около %d мин. Бизнес, первый класс и карты участника — без очереди." % int(QUEUE * 60.0), 16, DIM, true))
	_body.add_child(UIStyle.button("Зарегистрироваться и получить посадочный талон", check_in, 22))

func check_in() -> void:
	var t: Dictionary = args["t"]
	var err := Air.can_check_in(t)
	if err == "":
		var extra := maxi(_bags - int(Air.CLASS_BAGS[t["cls"]]), 0) * Air.BAG_PRICE
		if extra > 0 and not Game.spend(extra, "Багаж сверх нормы"):
			err = "Не хватает денег за багаж"
	if err != "":
		world.hud.notify(err, 4.0, Color(1.0, 0.6, 0.5))
		return
	if bool(args.get("queue", false)):
		Game.skip_hours(QUEUE)
	t["state"] = "checked"
	if _bags > 0:
		t["bags"] = _bags
		Air.pack(t)
		world.player._update_weapon_mesh()
	Audio.play("beep_high", -4.0)
	args["queue"] = false
	show_page("check", args)

## the boarding pass
func _pass_card(t: Dictionary) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.95, 0.95, 0.93)
	sb.border_color = Air.LINES[t["al"]]["tail"]
	sb.border_width_top = 34
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(18)
	sb.content_margin_top = 46
	p.add_theme_stylebox_override("panel", sb)
	_body.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 34)
	p.add_child(h)
	var ink := Color(0.1, 0.12, 0.18)
	var add := func(v: VBoxContainer, a: String, b: String, size_ := 24) -> void:
		v.add_child(_text(a, 14, Color(0.42, 0.45, 0.52)))
		v.add_child(_text(b, size_, ink))
	var v1 := VBoxContainer.new()
	v1.custom_minimum_size.x = 420
	h.add_child(v1)
	v1.add_child(_text(String(Air.LINES[t["al"]]["name"]), 20, Air.LINES[t["al"]]["tail"]))
	v1.add_child(_text("%s → %s" % [Air.PORT_CODE[t["from"]], Air.PORT_CODE[t["to"]]], 44, ink))
	v1.add_child(_text("%s — %s" % [tr(Air.PORT_NAME[t["from"]]), tr(Air.PORT_NAME[t["to"]])], 18, ink))
	add.call(v1, "Самолёт", String(Air.TYPES[t["type"]]["name"]), 18)
	var dep := float(t["t0"]) + Air.late_of(t)
	var v2 := VBoxContainer.new()
	v2.custom_minimum_size.x = 170
	h.add_child(v2)
	add.call(v2, "Рейс", String(t["no"]))
	add.call(v2, "Вылет", "%s, %s" % [Air.clock(t["t0"]), tr(Air.day_text(int(float(t["t0"]) / 24.0)))], 20)
	add.call(v2, "Посадка с", Air.clock(dep - Air.BOARD), 20)
	var v3 := VBoxContainer.new()
	v3.custom_minimum_size.x = 150
	h.add_child(v3)
	add.call(v3, "Выход", Air.gate_name(t["from"], t["g0"]))
	add.call(v3, "Место", String(t["seat"]))
	add.call(v3, "Класс", tr(Air.CLASS_NAME[t["cls"]]), 18)
	var code := TicketCode.new()
	code.key = String(t["key"]) + String(t["seat"])
	h.add_child(code)
	if Air.late_of(t) > 0.0:
		_body.add_child(_text("Рейс задержан: новое время вылета %s." % Air.clock(dep), 19, Color(1.0, 0.6, 0.4)))

# ------------------------------------------------------------------ one's own tickets
func _mine() -> void:
	Air.tidy_told(world)
	var st := Air.st()
	var miles := int(st["miles"])
	var status := Air.status_of()
	var next: Array = {"": ["silver", 1500], "silver": ["gold", 5000], "gold": ["platinum", 12000], "platinum": []}[status]
	_body.add_child(_text("Карта участника: %s. Мили: %s. Полётов: %d, типов самолётов: %d из %d, аэропортов: %d из %d.%s" % [tr(Air.STATUS_NAME[status]), Life.fmt(miles), int(st["n"]), (st["types"] as Dictionary).size(), Air.TYPE_ORDER.size(), (st["ports"] as Dictionary).size(), Air.PORTS.size(),
		"" if next.is_empty() else "\n" + tr("До следующей ступени (%s) — %s миль. Она даёт скидку, посадку без очереди и бизнес-зал с золотой карты.") % [tr(Air.STATUS_NAME[next[0]]), Life.fmt(int(next[1]) - miles)]], 16, DIM, true))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	var mine := Air.tickets().duplicate()
	mine.reverse()
	if mine.is_empty():
		list.add_child(_text("Билетов пока нет. Выберите рейс на вкладке «Рейсы».", 19, DIM))
	for t: Dictionary in mine.slice(0, 30):
		var live := String(t["state"]) in ["paid", "checked"]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var state: Array = {"paid": ["Куплен", Color(0.6, 0.85, 1.0)], "checked": ["Зарегистрирован", Color(0.6, 1.0, 0.7)], "flying": ["В полёте", Color(0.6, 0.8, 1.0)], "done": ["Полёт завершён", DIM], "missed": ["Опоздание", Color(1.0, 0.5, 0.4)], "refunded": ["Возвращён", DIM]}[t["state"]]
		h.add_child(_cell(t["no"], 90, 19, Color(0.98, 0.85, 0.4)))
		h.add_child(_cell("%s — %s" % [tr(Air.PORT_NAME[t["from"]]), tr(Air.PORT_NAME[t["to"]])], 300, 18))
		h.add_child(_cell("%s, %s" % [tr(Air.day_text(int(float(t["t0"]) / 24.0))), Air.clock(float(t["t0"]) + (Air.late_of(t) if live else 0.0))], 150, 18))
		h.add_child(_cell("%s, %s" % [t["seat"], tr(Air.CLASS_NAME[t["cls"]])], 160, 17, Air.CLASS_COLOR[t["cls"]]))
		h.add_child(_cell(state[0], 150, 17, state[1]))
		if live:
			h.add_child(UIStyle.button("Талон", func() -> void: show_page("check", {"t": t, "queue": false}) if not remote or String(t["state"]) == "checked" else world.hud.notify("Регистрация — у стойки или в автомате аэропорта", 3.0), 16))
			h.add_child(UIStyle.button("Вернуть $%s" % Life.fmt(Air.back_money(t)), func() -> void:
				Air.refund(t)
				show_page("mine", {}), 16))
		list.add_child(h)
	if remote:
		_body.add_child(UIStyle.button("Маршрут до аэропорта", func() -> void:
			var nx := Air.next_ticket()
			var id := String(nx.get("from", port))
			close()
			world.hud.set_waypoint(world.air.port(id).fr * Vector3(0, 0, -30), "Аэропорт " + tr(Air.PORT_NAME[id])), 18))

# ------------------------------------------------------------------ the plan of the cabin
class SeatPlan extends Control:
	signal chosen(id: String, cls: String)
	var f: Dictionary
	var seat := ""
	var taken := {}
	var at := {}                  # id -> [Rect2, cls]
	var k := 14.0

	func setup(q: Dictionary, s: String) -> void:
		f = q
		seat = s
		taken = Air.taken(f)
		var plan: Dictionary = Cabin.layout(f["type"])
		var z0 := 1e9
		var z1 := -1e9
		for id: String in plan["seats"]:
			z0 = minf(z0, plan["seats"][id]["z"])
			z1 = maxf(z1, plan["seats"][id]["z"])
		var two := not (Air.TYPES[f["type"]]["up"] as Array).is_empty()
		k = minf(1060.0 / (z1 - z0 + 5.0), (138.0 if two else 250.0) / float(Air.TYPES[f["type"]]["w"]))
		var w: float = float(Air.TYPES[f["type"]]["w"]) * k
		custom_minimum_size = Vector2((z1 - z0 + 5.0) * k, w * (2.0 if two else 1.0) + (26.0 if two else 6.0))
		for id2: String in plan["seats"]:
			var q2: Dictionary = plan["seats"][id2]
			var sw := float(q2["w"]) * k - 1.5
			var c := Vector2((float(q2["z"]) - z0 + 2.4) * k, w * 0.5 - float(q2["x"]) * k + (0.0 if bool(q2["up"]) or not two else w + 22.0))
			at[id2] = [Rect2(c - Vector2(minf(sw, 0.62 * k), sw) * 0.5, Vector2(minf(sw, 0.62 * k), sw)), q2["cls"]]

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			for id: String in at:
				if (at[id][0] as Rect2).grow(1.0).has_point((e as InputEventMouseButton).position) and not taken.has(id):
					chosen.emit(id, at[id][1])
					return
		elif e is InputEventMouseMotion:
			var tip := ""
			for id2: String in at:
				if (at[id2][0] as Rect2).has_point((e as InputEventMouseMotion).position):
					tip = "%s%s" % [id2, tr(" — занято") if taken.has(id2) else ""]
			tooltip_text = tip

	func _draw() -> void:
		var font := get_theme_default_font()
		draw_string(font, Vector2(0, size.y + 2), tr("нос"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.6, 0.7))
		for id: String in at:
			var r: Rect2 = at[id][0]
			var c: Color = Air.CLASS_COLOR[at[id][1]]
			if taken.has(id):
				draw_rect(r, Color(0.2, 0.22, 0.27))
			else:
				draw_rect(r, c if id != seat else Color.WHITE)
			if id == seat:
				draw_rect(r.grow(2.5), Color(1.0, 0.55, 0.15), false, 2.5)
				draw_string_outline(font, r.position + Vector2(-6, -5), id, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.9))
				draw_string(font, r.position + Vector2(-6, -5), id, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

## a square of dots, different for every ticket (it only looks like a code)
class TicketCode extends Control:
	var key := ""

	func _init() -> void:
		custom_minimum_size = Vector2(150, 150)

	func _draw() -> void:
		var n := 21
		var s := 150.0 / n
		var ink := Color(0.08, 0.09, 0.13)
		for y in n:
			for x in n:
				var corner := (x < 7 and y < 7) or (x >= n - 7 and y < 7) or (x < 7 and y >= n - 7)
				var on := absi(hash([key, x, y])) % 100 < 48
				if corner:
					var a := x if x < 7 else x - n + 7
					var b := y if y < 7 else y - n + 7
					on = a == 0 or a == 6 or b == 0 or b == 6 or (a > 1 and a < 5 and b > 1 and b < 5)
				if on:
					draw_rect(Rect2(x * s, y * s, s + 0.4, s + 0.4), ink)
