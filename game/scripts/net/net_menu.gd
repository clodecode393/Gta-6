class_name NetMenu
extends Control
## «Мультиплеер»: server, account and the eight sections. Everything shown comes from the server; a page asks again when
## something changes, so nothing here is invented or left over.

signal closed

const PAGES := [["find", "Найти игровые группы"], ["new", "Создать собственную группу"], ["mine", "Мои группы"], ["friends", "Друзья"], ["invites", "Приглашения"],
	["recent", "Недавние игроки"], ["me", "Мой онлайн-профиль"], ["prefs", "Настройки мультиплеера"], ["server", "Сервер"]]
const COLORS := ["ff5c8c", "ff8a3d", "ffd23f", "7ee787", "2bd9c0", "25d9ff", "4a7dff", "a06bff", "ffffff", "9aa3b5", "30343f", "101218"]
const LIFE := {"30": "30 минут", "120": "2 часа", "1440": "1 день", "10080": "7 дней"}
const WHO := {"all": "Все", "friends": "Только друзья", "none": "Никто"}
const ACTS := {"menu": "В меню", "solo": "Играет один", "group": "В общем мире"}
const DIM := Color(0.72, 0.74, 0.82)
const BADC := Color(1.0, 0.55, 0.45)

var first := ""
var page := ""
var arg: Variant = null
var body: VBoxContainer        # the page
var note: Label
var _nav: VBoxContainer
var _head: HBoxContainer
var _live := Callable()        # refreshes the part of the page that changes
var _live_t := 0.0
var _live_every := 5.0
var _busy := false
var _stamp := ""
var _find := {"q": "", "owner": "", "access": "", "region": "", "mode": "", "sort": "popular", "same": false, "fav": false, "free": false, "min": 0}

func _enter_tree() -> void:
	add_to_group("wide")       # (a phone lies down for it, see UIFit)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UIStyle.theme().duplicate()
	for st in ["normal", "focus", "read_only"]:          # (the fields of the common style melt into this dark page)
		var fs := StyleBoxFlat.new()
		fs.bg_color = Color(0.14, 0.15, 0.22)
		fs.border_color = UIStyle.ACCENT2 if st == "focus" else Color(0.36, 0.42, 0.55)
		fs.set_border_width_all(1)
		fs.set_corner_radius_all(4)
		fs.set_content_margin_all(6)
		fs.draw_center = st != "focus"
		theme.set_stylebox(st, "LineEdit", fs)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.035, 0.06, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var top := ColorRect.new()
	top.color = UIStyle.ACCENT2
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 3
	add_child(top)
	_head = HBoxContainer.new()
	_head.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_head.offset_left = 28
	_head.offset_right = -28
	_head.offset_top = 14
	_head.offset_bottom = 70
	_head.add_theme_constant_override("separation", 14)
	add_child(_head)
	var ns := ScrollContainer.new()
	ns.anchor_bottom = 1.0
	ns.offset_left = 28
	ns.offset_right = 318
	ns.offset_top = 84
	ns.offset_bottom = -20
	ns.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(ns)
	_nav = VBoxContainer.new()
	_nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nav.add_theme_constant_override("separation", 6)
	ns.add_child(_nav)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_left = 340
	sc.offset_right = -28
	sc.offset_top = 84
	sc.offset_bottom = -58
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 9)
	sc.add_child(body)
	note = UIStyle.label("", 19, UIStyle.MONEY)
	note.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	note.offset_left = 340
	note.offset_right = -28
	note.offset_top = -50
	note.offset_bottom = -14
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(note)
	Net.menu_open = true
	Net.changed.connect(_on_changed)
	Net.event.connect(_on_event)
	if not Net.in_session():
		if bool((Net.cfg["host"] as Dictionary).get("mine", false)) and NetHost.status().is_empty():
			var h: Dictionary = Net.cfg["host"]
			Net.host(bool(h.get("public", false)), bool(h.get("keep", false)))
		elif String(Net.cfg["server"]) != "":
			Net.start()
	open(first)

func _exit_tree() -> void:
	Net.menu_open = false
	Net.changed.disconnect(_on_changed)
	Net.event.disconnect(_on_event)

func close() -> void:
	closed.emit()
	queue_free()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func _process(delta: float) -> void:
	_live_t += delta
	if _live.is_valid() and _live_t > _live_every and is_visible_in_tree():
		_live_t = 0.0
		_run_live()

func _run_live() -> void:
	if _busy or not _live.is_valid():
		return
	_busy = true
	await _live.call()
	_busy = false

func _where() -> String:
	return "server" if String(Net.cfg["server"]) == "" else ("wait" if Net.state != Net.ONLINE and Net.me.is_empty() else ("auth" if Net.me.is_empty() else "in"))

func _on_changed() -> void:
	_draw_head()
	var s := _where()
	if s != _stamp:
		_stamp = s
		if page != "server":
			open(page if page != "auth" else first)

func _on_event(e: String, _d: Dictionary) -> void:
	_draw_nav()
	if e in ["friend_on", "friend_off", "friend_state", "friends_changed", "request", "accepted", "dm", "invite", "invite_no", "g_changed", "g_role", "g_joined", "g_closed", "g_kicked", "p_in", "p_out", "fund", "obj", "obj_gone", "tasks"]:
		_live_t = _live_every - 0.25

func say(txt: String, ok := true) -> void:
	note.text = txt
	note.add_theme_color_override("font_color", UIStyle.MONEY if ok else BADC)

## shows the error of an answer; true if it was fine
func good(r: Dictionary, ok := "") -> bool:
	if not is_inside_tree():
		return false
	if not r.has("err"):
		say(ok)
		return true
	say(error_text(r), false)
	return false

static func error_text(r: Dictionary) -> String:
	if r.has("text"):
		return r["text"]
	var d: Dictionary = r["d"] if r.get("d") is Dictionary else {}
	var t := String(TranslationServer.translate(NetProto.text(String(r["err"]))))
	if d.has("left"):
		t += ". " + String(TranslationServer.translate("Осталось попыток: %d")) % int(d["left"])
	if d.has("wait"):
		t += ". " + String(TranslationServer.translate("Попробуйте через %s")) % span(int(d["wait"]))
	return t

static func span(secs: int) -> String:
	if secs >= 172800:
		return String(TranslationServer.translate("%d дн.")) % ceili(secs / 86400.0)
	if secs >= 3600:
		return String(TranslationServer.translate("%d ч")) % ceili(secs / 3600.0)
	return String(TranslationServer.translate("%d мин")) % maxi(1, ceili(secs / 60.0))

static func date(t: int, clock := false) -> String:
	if t <= 0:
		return "—"
	var d := Time.get_datetime_dict_from_unix_time(t + int(Time.get_time_zone_from_system()["bias"]) * 60)
	return "%02d.%02d.%d" % [d["day"], d["month"], d["year"]] + (" %02d:%02d" % [d["hour"], d["minute"]] if clock else "")

# ------------------------------------------------------------------ building blocks
static func raw(txt: String, size := 18, col := Color.WHITE) -> Label:
	var l := UIStyle.label(txt, size, col)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED      # (names and messages of people are nobody's to translate)
	return l

func _title(txt: String, sub := "") -> void:
	body.add_child(UIStyle.label(txt, 30, UIStyle.ACCENT2, true))
	if sub != "":
		_text(sub)

func _text(txt: String, col := DIM, to: Node = null) -> Label:
	var l := UIStyle.label(txt, 18, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(to if to != null else body).add_child(l)
	return l

func _card(to: Node, col := Color(0.1, 0.105, 0.16, 0.95)) -> HBoxContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	to.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	return h

func _col(to: Node) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	to.add_child(v)
	return v

func _row(to: Node = null) -> HFlowContainer:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 8)
	h.add_theme_constant_override("v_separation", 6)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(to if to != null else body).add_child(h)
	return h

func _btn(to: Node, txt: String, cb: Callable, main := false) -> Button:
	var b := UIStyle.button(txt, cb, 18)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if main:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.42, 0.56)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 7
		sb.content_margin_bottom = 7
		b.add_theme_stylebox_override("normal", sb)
	to.add_child(b)
	return b

func _field(label: String, value := "", secret := false, maxlen := 64, to: Node = null) -> LineEdit:
	var h := HBoxContainer.new()
	(to if to != null else body).add_child(h)
	var l := UIStyle.label(label, 19)
	l.custom_minimum_size.x = 250
	h.add_child(l)
	var f := LineEdit.new()
	f.text = value
	f.secret = secret
	f.max_length = maxlen
	f.custom_minimum_size.x = 380
	h.add_child(f)
	return f

func _pick(label: String, opts: Dictionary, now: String, cb: Callable, to: Node = null) -> OptionButton:
	var h := HBoxContainer.new()
	(to if to != null else body).add_child(h)
	if label != "":
		var l := UIStyle.label(label, 19)
		l.custom_minimum_size.x = 250
		h.add_child(l)
	var o := OptionButton.new()
	o.add_theme_font_size_override("font_size", 18)
	for k: String in opts:
		o.add_item(String(opts[k]))
		o.set_item_metadata(o.item_count - 1, k)
		if k == now:
			o.select(o.item_count - 1)
	o.item_selected.connect(func(i: int) -> void: cb.call(String(o.get_item_metadata(i))))
	h.add_child(o)
	return o

func _check(txt: String, on: bool, cb: Callable, to: Node = null) -> CheckBox:
	var c := CheckBox.new()
	c.text = txt
	c.button_pressed = on
	c.add_theme_font_size_override("font_size", 18)
	c.toggled.connect(cb)
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for st in ["normal", "pressed", "hover", "hover_pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.3, 0.4) if "pressed" in st else Color(0.1, 0.1, 0.15)
		sb.set_corner_radius_all(4)
		sb.set_content_margin_all(5)
		sb.content_margin_right = 12
		if st == "focus":
			sb.draw_center = false
		c.add_theme_stylebox_override(st, sb)
	c.add_theme_icon_override("unchecked", _empty_box())
	for cl in ["checkbox_checked_color", "checkbox_unchecked_color", "font_pressed_color", "font_hover_pressed_color"]:
		c.add_theme_color_override(cl, Color.WHITE)
	(to if to != null else body).add_child(c)
	return c

static var _box_icon: ImageTexture

## the box of a tick that is not set (the one of the engine is dark on dark)
static func _empty_box() -> ImageTexture:
	if _box_icon == null:
		var im := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
		im.fill_rect(Rect2i(1, 1, 14, 14), Color(0.7, 0.75, 0.85))
		im.fill_rect(Rect2i(3, 3, 10, 10), Color(0.08, 0.08, 0.12))
		_box_icon = ImageTexture.create_from_image(im)
	return _box_icon

static func _wipe(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _sure(txt: String, yes: String, cb: Callable) -> void:
	var cover := ColorRect.new()
	cover.color = Color(0, 0, 0, 0.65)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cover)
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	cover.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 520
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	_text(txt, Color.WHITE, v)
	var h := _row(v)
	_btn(h, yes, func() -> void:
		cover.queue_free()
		cb.call(), true)
	_btn(h, "Отмена", cover.queue_free)

func _avatar_picker(av: Dictionary, letter: String, cb: Callable) -> void:
	var h := _card(body)
	var show := NetAvatar.make(av, letter, 84)
	h.add_child(show)
	var v := _col(h)
	var draw := func() -> void:
		show.data = av
		show.queue_redraw()
		cb.call(av)
	var r1 := _row(v)
	for i in NetAvatar.SHAPES:
		var b := Button.new()
		b.custom_minimum_size = Vector2(44, 44)
		var pic := NetAvatar.make({"n": i, "a": "ffffff", "b": "2a2f45"}, "", 34)
		pic.position = Vector2(5, 5)
		b.add_child(pic)
		b.pressed.connect(func() -> void:
			av["n"] = i
			draw.call())
		r1.add_child(b)
	for key: String in ["a", "b"]:
		var r2 := _row(v)
		r2.add_theme_constant_override("h_separation", 4)
		for c: String in COLORS:
			var b2 := Button.new()
			b2.custom_minimum_size = Vector2(34, 24)
			for st in ["normal", "hover", "pressed", "focus"]:
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color.from_string(c, Color.WHITE)
				sb.set_corner_radius_all(4)
				sb.border_color = Color(1, 1, 1, 0.25 if st == "normal" else 0.9)
				sb.set_border_width_all(1 if st == "normal" else 2)
				b2.add_theme_stylebox_override(st, sb)
			b2.pressed.connect(func() -> void:
				av[key] = c
				draw.call())
			r2.add_child(b2)

# ------------------------------------------------------------------ frame
func _draw_head() -> void:
	_wipe(_head)
	_head.add_child(UIStyle.label("МУЛЬТИПЛЕЕР", 34, UIStyle.ACCENT, true))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.add_child(gap)
	if Net.state != Net.ONLINE:
		_head.add_child(UIStyle.label("Сервер не выбран" if String(Net.cfg["server"]) == "" else "Подключение к серверу…", 18, Color(1.0, 0.7, 0.4)))
	elif not Net.me.is_empty():
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		var n := raw(String(Net.me["name"]), 20)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_child(n)
		var i := raw("%s • %s" % [Net.me["id"], tr(String(NetProto.STATUS_NAMES[Net.me["status"]]))], 16, DIM)
		i.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_child(i)
		_head.add_child(v)
		_head.add_child(NetAvatar.make(Net.me["avatar"], String(Net.me["name"]), 50, String(Net.me["status"])))
	_btn(_head, "Закрыть", close)

func _draw_nav() -> void:
	_wipe(_nav)
	var l := []
	if Net.in_session():
		l.append(["session", "Мир группы"])
	l.append_array(PAGES)
	for q: Array in l:
		var id := String(q[0])
		var n := 0
		match id:
			"friends": n = (Net.friends["in"] as Array).size() + (Net.unread.values().reduce(func(s: int, x: Variant) -> int: return s + int(x), 0) as int)
			"invites": n = _invites_new
		var b := _btn(_nav, String(q[1]), open.bind(id), id == page or (id == "mine" and page == "group"))
		if n > 0:
			b.text = "%s  (%d)" % [tr(String(q[1])), n]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(282, 42)
		b.disabled = _where() != "in" and id != "server"

var _invites_new := 0

func open(p: String, a: Variant = null) -> void:
	_stamp = _where()
	if p == "":
		p = "session" if Net.in_session() else "find"
	first = p
	page = p
	arg = a
	_live = Callable()
	_live_t = 0.0
	note.text = ""
	_wipe(body)
	_draw_head()
	if _stamp != "in" and p != "server":
		if _stamp == "server":
			page = "server"
			_p_server()
		elif _stamp == "wait":
			_p_wait()
		else:
			page = "auth"
			_p_auth("login")
	else:
		call("_p_" + p)
	_draw_nav()
	(body.get_parent() as ScrollContainer).scroll_vertical = 0

## a part of the page that is filled again and again with news of the server
func _news(every: float, fill: Callable) -> void:
	_live_every = every
	_live = fill
	_live_t = 0.0
	_busy = false
	_run_live()

# ------------------------------------------------------------------ connection, server
func _p_wait() -> void:
	_title("Подключение")
	_text(tr("Сервер: %s") % String(Net.cfg["server"]).get_slice("#", 0))
	var l := _text("", BADC)
	_news(0.5, func() -> void: l.text = NetProto.text(Net.why))
	_text("Аккаунт, друзья и группы хранятся на сервере и никуда не пропадают, пока он недоступен. Одиночная игра работает без сервера.")
	_btn(_row(), "Выбрать другой сервер", open.bind("server"))

func _p_server() -> void:
	_title("Сервер", "Общий мир живёт на сервере. Его может запустить любой игрок прямо из игры: друзья подключаются по его адресу.")
	body.add_child(UIStyle.label("Подключиться по адресу", 22, Color.WHITE))
	var f := _field("Адрес сервера", String(Net.cfg["server"]), false, 160)
	f.placeholder_text = "203.0.113.5:24690#…"
	var r := _row()
	_btn(r, "Подключиться", func() -> void:
		if f.text.strip_edges() == "":
			say("Введите адрес, который дал хозяин сервера", false)
			return
		Net.use_server(f.text)
		open("find"), true)
	_btn(r, "Найти общий сервер", func() -> void:
		say("Ищу адрес…")
		var a: String = await Net.directory()
		if not is_inside_tree():
			return
		if a == "":
			say("Общего сервера сейчас нет: запустите свой или введите адрес друга", false)
		else:
			f.text = a
			say("Адрес найден. Нажмите «Подключиться»"))
	if Device.real():      # (a phone does not let a program run on in the background: the server lives on a computer)
		return
	body.add_child(HSeparator.new())
	body.add_child(UIStyle.label("Мой сервер на этом компьютере", 22, Color.WHITE))
	var h: Dictionary = Net.cfg["host"]
	var opt := {"public": bool(h.get("public", true)), "keep": bool(h.get("keep", false))}
	var box := _col(body)
	var state := {"k": ""}
	var draw := func() -> void:
		var s := NetHost.status()
		var k := "%s|%s|%s|%s" % [s.get("pid", 0), s.get("online", 0), s.get("inside", 0), s.get("upnp", "")]
		if k == state["k"]:
			return
		state["k"] = k
		_wipe(box)
		if s.is_empty() or s.has("error"):
			if s.has("error"):
				_text(String(s["error"]), BADC, box)
			_check("Открыть для игроков из интернета (роутер откроет порт сам, если умеет)", opt["public"], func(on: bool) -> void: opt["public"] = on, box)
			_check("Работать и после выхода из игры", opt["keep"], func(on: bool) -> void: opt["keep"] = on, box)
			_btn(_row(box), "Запустить сервер", func() -> void:
				say("Запускаю сервер…")
				var e: String = await Net.host(opt["public"], opt["keep"])
				if is_inside_tree():
					say(e if e != "" else "Сервер работает, вы подключены", e == ""), true)
		else:
			_text(tr("Работает • игроков на связи: %d • в общих мирах: %d • аккаунтов: %d • групп: %d") % [int(s["online"]), int(s["inside"]), int(s["accounts"]), int(s["groups"])], UIStyle.MONEY, box)
			_address(box, "Для вашей домашней сети", String(s["local"]))
			if String(s["public"]) != "":
				_address(box, "Для друзей из интернета", String(s["public"]))
			elif String(s["upnp"]) == "no":
				_text(tr("Роутер не открыл порт сам. Чтобы пускать друзей из интернета, пробросьте на роутере TCP-порт %d на этот компьютер.") % int(s["port"]), BADC, box)
			var r2 := _row(box)
			if String(Net.cfg["server"]) != String(s["self"]):
				_btn(r2, "Подключиться к нему", func() -> void:
					Net.use_server(String(NetHost.status().get("self", "")))
					open("find"), true)
			_btn(r2, "Остановить сервер", func() -> void: _sure("Все игроки отключатся. Аккаунты, группы и миры останутся в базе данных.", "Остановить", func() -> void:
				Net.host_stop()
				say("Сервер сохраняет данные и выключается")))
	_news(1.0, draw)
	_text("Данные сервера лежат отдельно от игры и переживают её обновления. Каждый день делается резервная копия.")

func _address(to: Node, label: String, a: String) -> void:
	var h := _card(to)
	var v := _col(h)
	v.add_child(UIStyle.label(label, 16, DIM))
	v.add_child(raw(a, 18))
	_btn(h, "Копировать", func() -> void:
		DisplayServer.clipboard_set(a)
		say("Адрес скопирован"))

# ------------------------------------------------------------------ account windows
func _p_auth(tab := "login") -> void:
	_wipe(body)
	_live = Callable()
	var r := _row()
	for q: Array in [["login", "Вход"], ["register", "Создание аккаунта"], ["reset", "Забыли пароль?"]]:
		_btn(r, q[1], _p_auth.bind(q[0]), tab == q[0])
	if Net.why == "token":
		_text(NetProto.text("token"), BADC)
	match tab:
		"login":
			_title("Вход в аккаунт")
			var n := _field("Никнейм", String(Net.cfg["name"]), false, 20)
			var p := _field("Пароль", "", true, 200)
			var keep := _check("Запомнить меня", bool(Net.cfg["keep"]), func(_on: bool) -> void: pass)
			var go := func(_t := "") -> void:
				say("Проверяю…")
				var a: Dictionary = await Net.login(n.text, p.text, keep.button_pressed)
				if not is_inside_tree():
					return
				p.text = ""
				if good(a):
					open(first if first != "auth" else "find")
			p.text_submitted.connect(go)
			_btn(_row(), "Войти", go, true)
			_text("С «Запомнить меня» игра хранит на этом компьютере зашифрованный ключ сеанса, а не пароль.")
		"register":
			_title("Создание аккаунта", "Один аккаунт для всех версий игры. Данные хранятся на сервере, а не в папке игры.")
			var n2 := _field("Никнейм", "", false, 20)
			var p2 := _field("Пароль", "", true, 200)
			var p3 := _field("Повторите пароль", "", true, 200)
			var keep2 := _check("Запомнить меня", true, func(_on: bool) -> void: pass)
			var go2 := func(_t := "") -> void:
				var e := NetProto.name_error(n2.text.strip_edges())
				if e == "" and p2.text != p3.text:
					e = "pw_same"
				if e == "":
					e = NetProto.password_error(p2.text, n2.text)
				if e != "":
					say(NetProto.text(e), false)
					return
				say("Создаю аккаунт…")
				var a: Dictionary = await Net.register(n2.text, p2.text, p3.text, keep2.button_pressed)
				if is_inside_tree() and good(a):
					_p_code(String(a["code"]))
			p3.text_submitted.connect(go2)
			_btn(_row(), "Создать аккаунт", go2, true)
			_text("Никнейм — от 3 до 20 символов. Пароль — не короче 8, с буквами и цифрами. На сервере хранится только его необратимый хеш с солью.")
		"reset":
			_title("Восстановление доступа", "Нужен код восстановления, показанный при регистрации. Одного никнейма недостаточно: иначе аккаунт мог бы забрать любой.")
			var n4 := _field("Никнейм", String(Net.cfg["name"]), false, 20)
			var c4 := _field("Код восстановления", "", false, 40)
			var p4 := _field("Новый пароль", "", true, 200)
			var p5 := _field("Повторите пароль", "", true, 200)
			_btn(_row(), "Сменить пароль и войти", func() -> void:
				say("Проверяю…")
				var a: Dictionary = await Net.reset(n4.text, c4.text, p4.text, p5.text)
				if is_inside_tree() and good(a):
					_p_code(String(a["code"])), true)
			_text("Письма на почту игра не отправляет: у сервера нет почтовой службы. Храните код там же, где другие важные пароли.")

## the recovery code, shown once
func _p_code(code: String) -> void:
	_wipe(body)
	_live = Callable()
	page = "code"
	_title("Ваш код восстановления", "Сохраните его: это единственный способ вернуть аккаунт, если забудете пароль. Больше он не покажется, но в профиле можно создать новый.")
	var h := _card(body, Color(0.05, 0.2, 0.26))
	var l := raw(code, 30, UIStyle.ACCENT2)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	_btn(h, "Копировать", func() -> void:
		DisplayServer.clipboard_set(code)
		say("Код скопирован"))
	_text(tr("Ваш ID: %s. Он не меняется вместе с никнеймом.") % Net.me.get("id", ""))
	_btn(_row(), "Код сохранён, продолжить", open.bind("me"), true)

# ------------------------------------------------------------------ groups
static func group_line(g: Dictionary) -> String:
	var t := TranslationServer
	return "%s • %s • %s" % [t.translate(String(NetProto.ACCESS_NAMES[g["access"]])), t.translate(String(NetProto.MODE_NAMES[g["mode"]])), t.translate(String(NetProto.REGION_NAMES[g["region"]]))]

func _group_card(to: Node, g: Dictionary) -> void:
	var h := _card(to)
	h.add_child(NetAvatar.make(g["avatar"], String(g["name"]), 68))
	var v := _col(h)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	top.add_child(raw(String(g["name"]), 22))
	var diff := NetProto.differs(NetProto.mine(), g["ver"])
	top.add_child(raw("v%s" % g["ver"].get("game", "?"), 17, DIM if diff == "" else BADC))
	if String(g["role"]) != "":
		top.add_child(UIStyle.label(NetProto.ROLE_NAMES[g["role"]], 17, UIStyle.ACCENT2))
	if String(g["desc"]) != "":
		var d := raw(String(g["desc"]), 17, DIM)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(d)
	v.add_child(raw(group_line(g), 17, Color(0.85, 0.87, 0.92)))
	v.add_child(raw(tr("Владелец: %s • создал: %s • создана %s") % [g["owner_name"], g["by_name"], date(int(g["created"]))], 16, DIM))
	var free := maxi(0, int(g["max"]) - int(g["in"]))
	v.add_child(raw(tr("Сейчас в мире: %d из %d • свободно мест: %d • участников: %d") % [int(g["in"]), int(g["max"]), free, int(g["members"])], 17, UIStyle.MONEY if int(g["in"]) > 0 else DIM))
	var b := VBoxContainer.new()
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	if not Net.in_session():
		_btn(b, "Войти" if free > 0 else "Мест нет", enter.bind(g), true).disabled = free <= 0
	_btn(b, "Подробнее", open.bind("group", String(g["id"])))
	_btn(b, "★" if bool(g["fav"]) else "☆", func() -> void:
		good(await Net.ask("g_fav", {"g": g["id"], "on": not bool(g["fav"])}))
		_run_live())

## joins: asks for the code first if there has to be one
func enter(g: Dictionary, code := "") -> void:
	if code == "" and String(g["access"]) == "code" and String(g["role"]) == "" and not bool(g["invited"]):
		_p_bycode()
		return
	say("Вхожу в группу…")
	var m: Array = get_tree().get_nodes_in_group("main")
	var r: Dictionary = await m[0].net_enter(String(g["id"]), code)
	if not is_inside_tree():
		return
	if String(r.get("err", "")) == "version":
		_p_version(r["d"])
	else:
		good(r)

## „Невозможно подключиться к группе": both versions and the reason
func _p_version(d: Dictionary) -> void:
	_wipe(body)
	_live = Callable()
	page = "version"
	_title("Невозможно подключиться к группе", "У вас разные версии SanMirado. Для совместной игры установите одинаковую версию.")
	for q: Array in [["Ваша версия", str(d.get("mine", "?"))], ["Версия группы", str(d.get("theirs", "?"))], ["Причина", tr(String(NetProto.DIFF_NAMES.get(d.get("why", ""), "разные версии игры")))]]:
		var h := _card(body)
		var l := UIStyle.label(q[0], 20, DIM)
		l.custom_minimum_size.x = 220
		h.add_child(l)
		h.add_child(raw(q[1], 22))
	_btn(_row(), "Назад к списку", open.bind("find"), true)

func _p_find() -> void:
	_title("Найти игровые группы")
	var r := _row()
	var q := LineEdit.new()
	q.placeholder_text = "Название или ID группы"
	q.custom_minimum_size.x = 230
	q.text = _find["q"]
	r.add_child(q)
	var o := LineEdit.new()
	o.placeholder_text = "Владелец"
	o.custom_minimum_size.x = 150
	o.text = _find["owner"]
	r.add_child(o)
	var box := VBoxContainer.new()
	var again := func(k: String, v: Variant) -> void:
		_find[k] = v
		_live_t = _live_every - 0.3
	q.text_changed.connect(func(t: String) -> void: again.call("q", t))
	o.text_changed.connect(func(t: String) -> void: again.call("owner", t))
	_btn(r, "Ввести код группы", _p_bycode, true)
	var r2 := _row()
	_pick("", {"": "Любой доступ"}.merged(NetProto.ACCESS_NAMES), _find["access"], func(k: String) -> void: again.call("access", k), r2)
	_pick("", {"": "Все режимы"}.merged(NetProto.MODE_NAMES), _find["mode"], func(k: String) -> void: again.call("mode", k), r2)
	_pick("", {"": "Все регионы"}.merged(NetProto.REGION_NAMES), _find["region"], func(k: String) -> void: again.call("region", k), r2)
	_pick("", {"popular": "Сначала популярные", "new": "Сначала новые", "most": "Больше игроков", "least": "Меньше игроков", "upd": "Недавно обновлённые"}, _find["sort"], func(k: String) -> void: again.call("sort", k), r2)
	_pick("", {"0": "Любое число игроков", "1": "Кто-то играет", "2": "От 2 игроков", "4": "От 4 игроков"}, str(_find["min"]), func(k: String) -> void: again.call("min", int(k)), r2)
	var r3 := _row()
	_check("Только моя версия", _find["same"], func(on: bool) -> void: again.call("same", on), r3)
	_check("Есть места", _find["free"], func(on: bool) -> void: again.call("free", on), r3)
	_check("Избранные", _find["fav"], func(on: bool) -> void: again.call("fav", on), r3)
	box.add_theme_constant_override("separation", 8)
	body.add_child(box)
	var st := {"k": ""}
	_news(5.0, func() -> void:
		var a: Dictionary = await Net.ask("g_list", _find)
		if not is_instance_valid(box) or not box.is_inside_tree() or a.has("err"):
			return
		if str(a) == st["k"]:
			return
		st["k"] = str(a)
		_wipe(box)
		box.add_child(raw(tr("Найдено групп: %d") % int(a["n"]), 17, DIM))
		if (a["list"] as Array).is_empty():
			_text("По этим условиям групп нет. Создайте свою: она сразу появится в списке у всех.", DIM, box)
		for g: Dictionary in a["list"]:
			_group_card(box, g))

func _p_bycode() -> void:
	_wipe(body)
	_live = Callable()
	page = "code_in"
	_title("Войти по коду", "Код выдаёт владелец группы.")
	var f := _field("Код группы", "", false, 12)
	f.placeholder_text = "ABCD2345"
	var box := _col(body)
	var go := func(_t := "") -> void:
		var a: Dictionary = await Net.ask("g_by_code", {"code": f.text})
		if is_inside_tree() and good(a):
			_wipe(box)
			var g: Dictionary = a["g"]
			_group_card(box, g)
			if not Net.in_session():
				_btn(_row(box), "Войти в эту группу", enter.bind(g, String(a["code"])), true)
	f.text_submitted.connect(go)
	_btn(_row(), "Найти группу", go, true)
	body.move_child(box, body.get_child_count() - 1)
	f.grab_focus.call_deferred()

func _group_form(d: Dictionary, can_access := true) -> void:
	var n := _field("Название группы", d["name"], false, 32)
	n.text_changed.connect(func(t: String) -> void: d["name"] = t)
	var t2 := _field("Описание", d["desc"], false, 200)
	t2.text_changed.connect(func(t: String) -> void: d["desc"] = t)
	_avatar_picker(d["avatar"], String(d["name"]), func(_a: Dictionary) -> void: pass)
	var sizes := {}
	for s: int in NetProto.SIZES:
		sizes[str(s)] = str(s)
	_pick("Максимум игроков", sizes, str(int(d["max"])), func(k: String) -> void: d["max"] = int(k))
	if can_access:
		_pick("Доступ", NetProto.ACCESS_NAMES, d["access"], func(k: String) -> void: d["access"] = k)
	_pick("Режим", NetProto.MODE_NAMES, d["mode"], func(k: String) -> void: d["mode"] = k)
	_pick("Регион", NetProto.REGION_NAMES, d["region"], func(k: String) -> void: d["region"] = k)
	for q: Array in [["join", "Новые игроки могут входить"], ["invite", "Участники могут приглашать друзей"], ["build", "Участники могут строить"], ["biz", "Общие предприятия группы"], ["pvp", "Игроки могут ранить друг друга"]]:
		_check(q[1], bool(d["opts"][q[0]]), func(on: bool) -> void: d["opts"][q[0]] = on)

func _p_new() -> void:
	_title("Создать собственную группу", "У группы свой общий мир на карте Сан-Мирадо. Вы станете её владельцем.")
	var d := {"name": "", "desc": "", "avatar": {"n": randi() % NetAvatar.SHAPES, "a": COLORS[randi() % 8], "b": "20304a"}, "max": 8, "access": "open", "mode": "free", "region": String(Net.cfg["region"]),
		"opts": {"join": true, "invite": true, "build": true, "biz": true, "pvp": false}}
	_group_form(d)
	_text("Код для группы «По коду» создаётся сам: он появится на её странице.")
	_btn(_row(), "Создать группу", func() -> void:
		if String(d["name"]).strip_edges().length() < 3:
			say("Название группы: не короче 3 символов", false)
			return
		var a: Dictionary = await Net.ask("g_create", d)
		if good(a):
			open("group", String(a["g"]["id"]))
			say("Группа создана"), true)

func _p_mine() -> void:
	_title("Мои группы")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	body.add_child(box)
	var st := {"k": ""}
	_news(5.0, func() -> void:
		var a: Dictionary = await Net.ask("g_mine")
		if not is_instance_valid(box) or a.has("err") or str(a) == st["k"]:
			return
		st["k"] = str(a)
		_wipe(box)
		if (a["list"] as Array).is_empty():
			_text("Вы пока не состоите ни в одной группе.", DIM, box)
			_btn(_row(box), "Создать собственную группу", open.bind("new"), true)
		for g: Dictionary in a["list"]:
			_group_card(box, g))

func _p_group() -> void:
	var gid := String(arg)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	body.add_child(box)
	var st := {"k": ""}
	_news(4.0, func() -> void:
		var a: Dictionary = await Net.ask("g_get", {"g": gid})
		if not is_instance_valid(box) or not box.is_inside_tree():
			return
		if a.has("err"):
			_wipe(box)
			_text(error_text(a), BADC, box)
			return
		if str(a) == st["k"]:
			return
		st["k"] = str(a)
		_wipe(box)
		_group_full(box, a["g"]))

func _act(cmd: String, a: Dictionary, ok := "") -> void:
	var r: Dictionary = await Net.ask(cmd, a)
	if good(r, ok):
		_live_t = _live_every - 0.05

func _group_full(box: Control, g: Dictionary) -> void:
	var gid := String(g["id"])
	var my := String(g["role"])
	_group_card(box, g)
	if my == "":
		_text("Участники видны тем, кто состоит в группе.", DIM, box)
		return
	if g.has("code") and String(g["access"]) == "code":
		var h := _card(box, Color(0.05, 0.2, 0.26))
		h.add_child(UIStyle.label("Код группы", 18, DIM))
		var cl := raw(String(g["code"]), 26, UIStyle.ACCENT2)
		cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(cl)
		_btn(h, "Копировать", func() -> void:
			DisplayServer.clipboard_set(String(g["code"]))
			say("Код скопирован"))
		_btn(h, "Новый код", func() -> void: _sure("Старый код перестанет работать.", "Сменить код", _act.bind("g_code", {"g": gid}, "Код изменён")))
	var r := _row(box)
	if g.has("invites"):
		_btn(r, "Пригласить друга", _p_invite.bind(g), true)
	if NetProto.may(my, "edit"):
		_btn(r, "Настройки группы", _p_edit.bind(g))
	if NetProto.may(my, "world"):
		_btn(r, "Общий мир и сохранения", _p_worlds.bind(g))
	if my == "owner":
		_btn(r, "Закрыть группу", func() -> void: _sure("Группа и её общий мир будут удалены для всех участников.", "Закрыть группу", func() -> void:
			if good(await Net.ask("g_close", {"g": gid}), "Группа закрыта"):
				open("mine")))
	else:
		_btn(r, "Покинуть группу", func() -> void: _sure("Вы перестанете быть участником группы.", "Покинуть", func() -> void:
			if good(await Net.ask("g_leave", {"g": gid})):
				open("mine")))
	box.add_child(UIStyle.label("Участники", 22, Color.WHITE))
	for p: Dictionary in g["people"]:
		var h2 := _card(box)
		h2.add_child(NetAvatar.make(p["avatar"], String(p["name"]), 46, "group" if bool(p["inside"]) else String(p["status"])))
		var v := _col(h2)
		var l1 := HBoxContainer.new()
		l1.add_theme_constant_override("separation", 10)
		v.add_child(l1)
		l1.add_child(raw(String(p["name"]), 20))
		l1.add_child(UIStyle.label(NetProto.ROLE_NAMES[p["role"]], 17, UIStyle.ACCENT2))
		var state := tr("Связь пропала") if bool(p["lost"]) else (tr("В мире группы уже %s") % span(int(p["here"])) if bool(p["inside"]) else tr(String(NetProto.STATUS_NAMES[p["status"]])))
		v.add_child(raw("%s • %s • %s" % [p["id"], state, tr("в группе с %s, наиграно %s") % [date(int(p["joined"])), span(int(p["secs"]) + int(p["here"]))]], 16, DIM))
		var uid := String(p["id"])
		if uid == String(Net.me["id"]):
			continue
		var hb := _row(v)
		_btn(hb, "Профиль", _p_player.bind(uid))
		if NetProto.ROLES.find(my) > NetProto.ROLES.find(p["role"]):
			if NetProto.may(my, "roles"):
				var roles := {}
				for i in NetProto.ROLES.find(my):
					roles[NetProto.ROLES[i]] = NetProto.ROLE_NAMES[NetProto.ROLES[i]]
				_pick("", roles, p["role"], func(k: String) -> void: _act("g_role", {"g": gid, "id": uid, "role": k}, "Роль изменена"), hb)
			if my == "owner":
				_btn(hb, "Передать группу", func() -> void: _sure(tr("%s станет владельцем, а вы — администратором.") % p["name"], "Передать", _act.bind("g_owner", {"g": gid, "id": uid}, "Владелец сменился")))
			if NetProto.may(my, "kick"):
				_btn(hb, "Исключить", func() -> void: _sure(tr("Исключить игрока %s?") % p["name"], "Исключить", _act.bind("g_kick", {"g": gid, "id": uid})))
			if NetProto.may(my, "ban"):
				_btn(hb, "Закрыть доступ", func() -> void: _sure(tr("%s больше не сможет войти в группу.") % p["name"], "Закрыть доступ", _act.bind("g_ban", {"g": gid, "id": uid, "on": true})))
	if g.has("invites") and not (g["invites"] as Array).is_empty():
		box.add_child(UIStyle.label("Приглашённые", 22, Color.WHITE))
		for q: Dictionary in g["invites"]:
			var h3 := _card(box)
			var il := raw(tr("%s • пригласил(а) %s • ещё %s") % [q["to_name"], q["by_name"], span(int(q["until"]) - int(Time.get_unix_time_from_system()))], 18)
			il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h3.add_child(il)
			if NetProto.may(my, "invite"):
				_btn(h3, "Отозвать", _act.bind("g_uninvite", {"g": gid, "id": q["to"]}))
	if g.has("banned") and not (g["banned"] as Array).is_empty():
		box.add_child(UIStyle.label("Доступ закрыт", 22, Color.WHITE))
		for b: Dictionary in g["banned"]:
			var h4 := _card(box)
			var bl := raw(String(b["name"]), 18)
			bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h4.add_child(bl)
			_btn(h4, "Разрешить", _act.bind("g_ban", {"g": gid, "id": b["id"], "on": false}))

func _p_edit(g: Dictionary) -> void:
	_wipe(body)
	_live = Callable()
	page = "group"
	_title("Настройки группы")
	var d := {"g": g["id"], "name": g["name"], "desc": g["desc"], "avatar": (g["avatar"] as Dictionary).duplicate(), "max": g["max"], "access": g["access"], "mode": g["mode"], "region": g["region"], "opts": (g["opts"] as Dictionary).duplicate()}
	_group_form(d, String(g["role"]) == "owner")
	var r := _row()
	_btn(r, "Сохранить", func() -> void:
		if good(await Net.ask("g_edit", d)):
			open("group", String(g["id"]))
			say("Настройки группы сохранены"), true)
	_btn(r, "Отмена", open.bind("group", String(g["id"])))

func _p_worlds(g: Dictionary, l: Array = []) -> void:
	_wipe(body)
	_live = Callable()
	page = "group"
	var gid := String(g["id"])
	_title("Общий мир и сохранения", "Мир группы сохраняется сам каждые 20 секунд. Здесь его копии: перед каждой заменой текущий мир тоже копируется.")
	var r := _row()
	_btn(r, "Сохранить копию сейчас", func() -> void:
		var a: Dictionary = await Net.ask("g_save", {"g": gid})
		if good(a):
			_p_worlds(g, a["list"])
			say("Копия мира сохранена"), true)
	if String(g["role"]) == "owner":
		_btn(r, "Начать мир заново", func() -> void: _sure("Постройки, машины и касса группы обнулятся. Прежний мир останется в копиях.", "Начать заново", func() -> void:
			var a: Dictionary = await Net.ask("g_restore", {"g": gid, "what": "new"})
			if good(a):
				_p_worlds(g, a["list"])
				say("Создан новый общий мир")))
	_btn(r, "Назад", open.bind("group", gid))
	if l.is_empty():
		var q: Dictionary = await Net.ask("g_worlds", {"g": gid})
		if not good(q):
			return
		l = q["list"]
	if l.is_empty():
		_text("Копий пока нет.")
	for s: Dictionary in l:
		var h := _card(body)
		var t := raw("%s • %s • %s" % [date(int(s["t"]), true), tr("построек: %d, касса $%s, день %d") % [int(s["objs"]), Life.fmt(int(s["fund"])), int(s["day"])], tr(String(s["tag"]))], 18)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		if String(g["role"]) == "owner":
			_btn(h, "Загрузить", func() -> void: _sure("Текущий мир группы заменится этой копией.", "Загрузить", func() -> void:
				var a: Dictionary = await Net.ask("g_restore", {"g": gid, "what": s["f"]})
				if good(a):
					_p_worlds(g, a["list"])
					say("Мир группы загружен")))

func _p_invite(g: Dictionary) -> void:
	_wipe(body)
	_live = Callable()
	page = "group"
	_title("Пригласить друга", tr("Группа «%s»") % g["name"])
	_pick("Срок приглашения", LIFE, str(int(Net.cfg["invite_mins"])), func(k: String) -> void:
		Net.cfg["invite_mins"] = int(k)
		Net.save_cfg())
	var f := _field("Никнейм или ID", "", false, 20)
	_btn(_row(), "Пригласить", func() -> void:
		var a: Dictionary = await Net.ask("find", {"q": f.text})
		var l: Array = a.get("list", [])
		if l.is_empty():
			say(NetProto.text("no_player"), false)
		else:
			good(await Net.ask("g_invite", {"g": g["id"], "id": l[0]["id"], "mins": Net.cfg["invite_mins"]}), tr("%s получит приглашение") % l[0]["name"]), true)
	await Net.refresh_friends()
	if page != "group":
		return
	for p: Dictionary in Net.friends["friends"]:
		var h := _card(body)
		_person(h, p)
		_btn(h, "Пригласить", func() -> void: good(await Net.ask("g_invite", {"g": g["id"], "id": p["id"], "mins": Net.cfg["invite_mins"]}), tr("%s получит приглашение") % p["name"]), true)
	_btn(_row(), "Назад", open.bind("group", String(g["id"])))

# ------------------------------------------------------------------ friends, players
static func doing(p: Dictionary) -> String:
	var t := TranslationServer
	var out := String(t.translate(String(NetProto.STATUS_NAMES.get(p.get("status", "offline"), "Офлайн"))))
	if String(p.get("gname", "")) != "":
		out += " • " + String(t.translate("Группа «%s»")) % p["gname"]
	elif ACTS.has(p.get("act", "")):
		out += " • " + String(t.translate(ACTS[p["act"]]))
	if p.has("ver"):
		out += " • v" + String(p["ver"])
	elif String(p.get("status", "")) == "offline" and int(p.get("seen", 0)) > 0:
		out += " • " + String(t.translate("был(а) в сети %s")) % date(int(p["seen"]), true)
	return out

func _person(h: Control, p: Dictionary) -> VBoxContainer:
	h.add_child(NetAvatar.make(p["avatar"], String(p["name"]), 48, String(p["status"])))
	var v := _col(h)
	v.add_child(raw(String(p["name"]), 20))
	v.add_child(raw("%s • %s" % [p["id"], doing(p)], 16, DIM))
	return v

func _p_friends() -> void:
	_title("Друзья")
	var r := _row()
	var add := LineEdit.new()
	add.placeholder_text = "Никнейм или ID (SM-…)"
	add.custom_minimum_size.x = 260
	r.add_child(add)
	var found := _col(body)
	_btn(r, "Добавить в друзья", func() -> void:
		var a: Dictionary = await Net.ask("add", {"who": add.text})
		if good(a, "Заявка отправлена" if a.has("who") else "Теперь вы друзья"):
			add.text = ""
			Net.refresh_friends()
			_live_t = 99.0, true)
	_btn(r, "Поиск игроков", func() -> void:
		var a: Dictionary = await Net.ask("find", {"q": add.text})
		if not is_instance_valid(found):
			return
		_wipe(found)
		if good(a) and (a["list"] as Array).is_empty():
			say(NetProto.text("no_player"), false)
		for p: Dictionary in a.get("list", []):
			var h := _card(found, Color(0.06, 0.16, 0.22))
			_person(h, p)
			_btn(h, "Профиль", _p_player.bind(String(p["id"]))))
	var filter := LineEdit.new()
	filter.placeholder_text = "Поиск по друзьям"
	filter.custom_minimum_size.x = 200
	filter.text_changed.connect(func(_t: String) -> void: _live_t = 99.0)
	r.add_child(filter)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	body.add_child(box)
	var st := {"k": ""}
	var draw := func() -> void:
		var k := str(Net.friends) + str(Net.unread) + filter.text
		if k == st["k"]:
			return
		st["k"] = k
		_wipe(box)
		var f: Dictionary = Net.friends
		for p: Dictionary in f["in"]:
			var h := _card(box, Color(0.05, 0.22, 0.16))
			_person(h, p).add_child(raw(tr("Игрок %s хочет добавить вас в друзья") % p["name"], 17))
			_btn(h, "Принять", _answer.bind(String(p["id"]), true), true)
			_btn(h, "Отклонить", _answer.bind(String(p["id"]), false))
			_btn(h, "Позже", func() -> void: (h.get_parent() as Control).visible = false)
		var list := (f["friends"] as Array).filter(func(p: Dictionary) -> bool: return filter.text == "" or String(p["name"]).to_lower().contains(filter.text.to_lower()) or String(p["id"]).to_lower().contains(filter.text.to_lower()))
		list.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return String(x["status"]) != "offline" and String(y["status"]) == "offline")
		box.add_child(raw(tr("Друзей: %d") % (f["friends"] as Array).size(), 18, DIM))
		for p2: Dictionary in list:
			var h2 := _card(box)
			_person(h2, p2)
			var n := int(Net.unread.get(p2["id"], 0))
			_btn(h2, tr("Написать") + (" (%d)" % n if n > 0 else ""), _p_dm.bind(p2), n > 0)
			_btn(h2, "Пригласить", _p_ask.bind(p2))
			_btn(h2, "Профиль", _p_player.bind(String(p2["id"])))
			_btn(h2, "Удалить", func() -> void: _sure(tr("Удалить игрока %s из друзей?") % p2["name"], "Удалить", func() -> void: _friend_cmd("unfriend", {"id": p2["id"]})))
		for q: Array in [["out", "Отправленные заявки", "Отозвать", "unfriend"], ["blocked", "Заблокированные", "Разблокировать", "block"]]:
			if not (f[q[0]] as Array).is_empty():
				box.add_child(UIStyle.label(q[1], 21, Color.WHITE))
				for p3: Dictionary in f[q[0]]:
					var h3 := _card(box)
					_person(h3, p3)
					_btn(h3, q[2], _friend_cmd.bind(q[3], {"id": p3["id"], "on": false}))
	_news(1.0, draw)
	Net.refresh_friends()

func _friend_cmd(cmd: String, a: Dictionary) -> void:
	var r: Dictionary = await Net.ask(cmd, a)
	Net.take_friends(r)
	good(r)

func _answer(id: String, yes: bool) -> void:
	var r: Dictionary = await Net.ask("answer", {"id": id, "yes": yes})
	Net.take_friends(r)
	good(r, "Теперь вы друзья" if yes else "Заявка отклонена")

## which of my groups to ask a friend into
func _p_ask(p: Dictionary) -> void:
	_wipe(body)
	_live = Callable()
	page = "ask"
	_title("Пригласить в группу", tr("Кого: %s") % p["name"])
	var a: Dictionary = await Net.ask("g_mine")
	if not good(a) or page != "ask":
		return
	if (a["list"] as Array).is_empty():
		_text("Вы пока не состоите ни в одной группе.")
	for g: Dictionary in a["list"]:
		var h := _card(body)
		h.add_child(NetAvatar.make(g["avatar"], String(g["name"]), 48))
		var v := _col(h)
		v.add_child(raw(String(g["name"]), 20))
		v.add_child(raw(tr("Сейчас в мире: %d из %d") % [int(g["in"]), int(g["max"])], 16, DIM))
		_btn(h, "Пригласить", func() -> void: good(await Net.ask("g_invite", {"g": g["id"], "id": p["id"], "mins": Net.cfg["invite_mins"]}), tr("%s получит приглашение") % p["name"]), true)
	_btn(_row(), "Назад", open.bind("friends"))

func _p_dm(p: Dictionary) -> void:
	_wipe(body)
	page = "dm"
	var uid := String(p["id"])
	_title(tr("Сообщения: %s") % p["name"])
	var box := _col(body)
	box.custom_minimum_size.y = 380
	(box as VBoxContainer).alignment = BoxContainer.ALIGNMENT_END
	var r := _row()
	var f := LineEdit.new()
	f.placeholder_text = "Сообщение"
	f.max_length = 300
	f.custom_minimum_size.x = 520
	r.add_child(f)
	var st := {"n": -1}
	var draw := func() -> void:
		var a: Dictionary = await Net.ask("dms", {"id": uid})
		if not is_instance_valid(box) or a.has("err"):
			return
		Net.unread.erase(uid)
		var l: Array = a["l"]
		var key: int = l.size() * 100000 + int(l[-1]["t"]) % 100000 if not l.is_empty() else 0
		if key == st["n"]:
			return
		st["n"] = key
		_wipe(box)
		for m: Dictionary in l.slice(-14):
			var mine := String(m["from"]) == String(Net.me["id"])
			var t := raw("%s  %s" % [date(int(m["t"]), true).get_slice(" ", 1), m["text"]], 19, UIStyle.ACCENT2 if mine else Color.WHITE)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if mine else HORIZONTAL_ALIGNMENT_LEFT
			box.add_child(t)
	var go := func(_t := "") -> void:
		if f.text.strip_edges() == "":
			return
		if good(await Net.ask("dm", {"id": uid, "text": f.text})):
			f.text = ""
			_run_live()
	f.text_submitted.connect(go)
	_btn(r, "Отправить", go, true)
	_btn(r, "Назад", open.bind("friends"))
	_news(4.0, draw)
	f.grab_focus.call_deferred()

func _p_player(uid: String) -> void:
	_wipe(body)
	_live = Callable()
	page = "player"
	var a: Dictionary = await Net.ask("profile", {"id": uid})
	if not good(a) or page != "player":
		return
	var p: Dictionary = a["p"]
	_title("Профиль игрока")
	_profile(p)
	var r := _row()
	if not bool(p.get("friend", false)):
		_btn(r, "Добавить в друзья", func() -> void: good(await Net.ask("add", {"who": uid}), "Заявка отправлена"), true)
	else:
		_btn(r, "Написать", _p_dm.bind(p), true)
	_btn(r, "Пригласить", _p_ask.bind(p))
	_btn(r, "Разблокировать" if bool(p["blocked"]) else "Заблокировать", func() -> void:
		await _friend_cmd("block", {"id": uid, "on": not bool(p["blocked"])})
		_p_player(uid))
	_btn(r, "Назад", open.bind(first if first not in ["player", ""] else "friends", arg))
	var why := _field("Пожаловаться", "", false, 200)
	why.placeholder_text = "Что случилось"
	_btn(why.get_parent(), "Отправить", func() -> void:
		if why.text.strip_edges() != "" and good(await Net.ask("report", {"id": uid, "why": why.text}), "Жалоба передана хозяину сервера"):
			why.text = "")

func _profile(p: Dictionary) -> void:
	var h := _card(body)
	h.add_child(NetAvatar.make(p["avatar"], String(p["name"]), 96, String(p.get("status", ""))))
	var v := _col(h)
	v.add_child(raw(String(p["name"]), 28))
	v.add_child(raw("%s • %s" % [p["id"], doing(p)], 18, DIM))
	if not p.has("stats"):
		v.add_child(UIStyle.label("Игрок скрыл остальное настройками приватности", 17, DIM))
		return
	v.add_child(raw(tr("В игре с %s • друзей: %d") % [date(int(p["created"])), int(p["friends"]) if not p["friends"] is Array else (p["friends"] as Array).size()], 17))
	if String(p["about"]) != "":
		var ab := raw(String(p["about"]), 18)
		ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(ab)
	if not (p["likes"] as Array).is_empty():
		v.add_child(raw(tr("Любимые занятия: %s") % ", ".join(PackedStringArray((p["likes"] as Array).map(func(k: String) -> String: return tr(String(NetProto.LIKES[k]))))), 17))
	var s: Dictionary = p["stats"]
	_text(tr("Игр: %d • вместе: %s • км: %d • гонок: %d, побед: %d • построек: %d • общих заданий: %d • сообщений: %d • групп создано: %d") % [int(s["sessions"]), span(int(s["secs"])), int(s["km"]), int(s["races"]), int(s["wins"]), int(s["built"]), int(s["tasks"]), int(s["msgs"]), int(s["made"])], Color.WHITE)
	if not (p.get("groups", []) as Array).is_empty():
		var gl := raw(tr("Созданные группы: %s") % ", ".join(PackedStringArray((p["groups"] as Array).map(func(g: Dictionary) -> String: return String(g["name"])))), 17, DIM)
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(gl)
	var got: Dictionary = p["ach"]
	body.add_child(raw(tr("Достижения: %d из %d") % [got.size(), NetProto.ACH.size()], 20))
	var fl := _row()
	for id: String in NetProto.ACH:
		var c := _card(fl, Color(0.06, 0.24, 0.2) if got.has(id) else Color(0.09, 0.09, 0.12))
		var cv := _col(c)
		cv.custom_minimum_size.x = 265
		cv.add_child(UIStyle.label(NetProto.ACH[id][0], 17, UIStyle.MONEY if got.has(id) else DIM))
		cv.add_child(UIStyle.label(NetProto.ACH[id][1], 15, DIM))

func _p_recent() -> void:
	_title("Недавние игроки", "Все, с кем вы были в одном общем мире.")
	var a: Dictionary = await Net.ask("recent")
	if not good(a) or page != "recent":
		return
	if (a["list"] as Array).is_empty():
		_text("Пока никого: сыграйте в группе.")
	for p: Dictionary in a["list"]:
		var h := _card(body)
		_person(h, p).add_child(raw("%s • %s" % [date(int(p["t"]), true), p["gname"]], 16, DIM))
		if not bool(p.get("friend", false)):
			_btn(h, "Добавить в друзья", func() -> void: good(await Net.ask("add", {"who": p["id"]}), "Заявка отправлена"))
		_btn(h, "Пригласить", _p_ask.bind(p))
		_btn(h, "Профиль", _p_player.bind(String(p["id"])))

func _p_invites() -> void:
	const STATES := {"new": "Ждёт ответа", "yes": "Принято", "no": "Отклонено", "old": "Срок истёк", "closed": "Группа закрыта"}
	_title("Приглашения")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	body.add_child(box)
	var st := {"k": ""}
	_news(5.0, func() -> void:
		var a: Dictionary = await Net.ask("g_invites")
		if not is_instance_valid(box) or a.has("err") or str(a) == st["k"]:
			return
		st["k"] = str(a)
		_wipe(box)
		_invites_new = (a["in"] as Array).filter(func(q: Dictionary) -> bool: return String(q["state"]) == "new").size()
		_draw_nav()
		if (a["in"] as Array).is_empty() and (a["out"] as Array).is_empty():
			_text("Приглашений нет.", DIM, box)
		for q: Dictionary in a["in"]:
			var fresh := String(q["state"]) == "new"
			var h := _card(box, Color(0.05, 0.2, 0.26) if fresh else Color(0.09, 0.09, 0.13))
			h.add_child(NetAvatar.make(q["who"]["avatar"], String(q["who"]["name"]), 48))
			var v := _col(h)
			v.add_child(raw(tr("%s приглашает в группу «%s»") % [q["who"]["name"], q["gname"]], 20))
			if fresh and not (q["card"] as Dictionary).is_empty():
				var c: Dictionary = q["card"]
				v.add_child(raw(tr("Владелец: %s • в мире %d из %d • версия %s • действует ещё %s") % [c["owner_name"], int(c["in"]), int(c["max"]), c["ver"].get("game", "?"), span(int(q["until"]) - int(Time.get_unix_time_from_system()))], 16, DIM))
				if not Net.in_session():
					_btn(h, "Принять", enter.bind(c), true)
				_btn(h, "Отклонить", _act.bind("g_reply", {"g": q["g"], "yes": false}, "Приглашение отклонено"))
			else:
				v.add_child(raw("%s • %s" % [date(int(q["t"]), true), tr(String(STATES[q["state"]]))], 16, DIM))
		if not (a["out"] as Array).is_empty():
			box.add_child(UIStyle.label("Отправленные", 21, Color.WHITE))
		for q2: Dictionary in a["out"]:
			var h2 := _card(box)
			h2.add_child(raw(tr("%s → «%s» • %s • %s") % [q2["who"]["name"], q2["gname"], date(int(q2["t"]), true), tr(String(STATES[q2["state"]]))], 17)))

# ------------------------------------------------------------------ my profile
func _p_me() -> void:
	_title("Мой онлайн-профиль")
	var a: Dictionary = await Net.ask("profile", {"id": Net.me["id"]})
	if not good(a) or page != "me":
		return
	var me: Dictionary = Net.me
	_profile(a["p"])
	_pick("Статус", {"online": "Онлайн", "away": "Отошёл", "dnd": "Не беспокоить", "hidden": "Невидимка"}, me["status"], func(k: String) -> void: _put_me({"status": k}))
	var n := _field("Никнейм", String(me["name"]), false, 20)
	_btn(n.get_parent(), "Сменить", func() -> void:
		var r: Dictionary = await Net.ask("rename", {"name": n.text})
		if good(r, "Никнейм изменён"):
			Net.me = r["me"]
			Net.cfg["name"] = r["me"]["name"]
			Net.save_cfg()
			Net.changed.emit())
	_text(tr("Менять никнейм можно раз в 7 дней. ID %s и всё остальное останется.") % me["id"])
	var ab := _field("О себе", String(me["about"]), false, 160)
	_btn(ab.get_parent(), "Сохранить", func() -> void: _put_me({"about": ab.text}))
	body.add_child(UIStyle.label("Любимые занятия (до четырёх)", 19, Color.WHITE))
	var likes: Array = (me["likes"] as Array).duplicate()
	var r1 := _row()
	for k2: String in NetProto.LIKES:
		_check(NetProto.LIKES[k2], k2 in likes, func(on: bool) -> void:
			likes.erase(k2)
			if on:
				likes.append(k2)
			_put_me({"likes": likes}), r1)
	body.add_child(UIStyle.label("Аватар", 19, Color.WHITE))
	_avatar_picker((me["avatar"] as Dictionary).duplicate(), String(me["name"]), func(av: Dictionary) -> void: _put_me({"avatar": av}))
	body.add_child(UIStyle.label("Последние сессии", 21, Color.WHITE))
	if (me["sess"] as Array).is_empty():
		_text("Вы ещё не играли в общем мире.")
	for s: Dictionary in (me["sess"] as Array).slice(0, 8):
		body.add_child(raw("%s • %s • %s • %.1f km" % [date(int(s["t"]), true), s["gname"], span(int(s["secs"])), float(s["km"])], 17, DIM))
	body.add_child(HSeparator.new())
	body.add_child(UIStyle.label("Безопасность", 24, Color.WHITE))
	var o := _field("Текущий пароль", "", true, 200)
	var p1 := _field("Новый пароль", "", true, 200)
	var p2 := _field("Повторите пароль", "", true, 200)
	var r2 := _row()
	_btn(r2, "Сменить пароль", func() -> void:
		var r: Dictionary = await Net.ask("password", {"old": o.text, "pw": p1.text, "pw2": p2.text}, 30.0)
		if good(r, "Пароль изменён, остальные устройства отключены"):
			for f: LineEdit in [o, p1, p2]:
				f.text = "")
	_btn(r2, "Новый код восстановления", func() -> void:
		if o.text == "":
			say("Введите текущий пароль", false)
			return
		var r: Dictionary = await Net.ask("recovery", {"pw": o.text}, 30.0)
		if good(r):
			_p_code(String(r["code"])))
	body.add_child(UIStyle.label("Устройства", 21, Color.WHITE))
	var box := _col(body)
	var show := func(d: Dictionary) -> void:
		if not is_instance_valid(box) or not good(d):
			return
		_wipe(box)
		for q: Dictionary in d["list"]:
			var h := _card(box)
			var l := raw("%s • %s%s" % [q["dev"], date(int(q["last"]), true), " • " + tr("это устройство") if bool(q["this"]) else ""], 18)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			if not bool(q["this"]):
				_btn(h, "Завершить сеанс", _device.bind(int(q["id"]), box))
	show.call(await Net.ask("devices"))
	var r3 := _row()
	_btn(r3, "Завершить все остальные сеансы", _device.bind(null, box))
	_btn(r3, "Выйти из аккаунта", func() -> void: _sure("Для следующего входа понадобится пароль.", "Выйти", func() -> void:
		if Net.in_session():
			get_tree().call_group("main", "return_to_menu")
		await Net.logout()
		if is_inside_tree():
			first = "find"
			open("find")))

func _device(id: Variant, _box: Node) -> void:
	if good(await Net.ask("drop_device", {"id": id}), "Сеанс завершён"):
		open("me")

func _put_me(a: Dictionary) -> void:
	var r: Dictionary = await Net.ask("set", a)
	if good(r, "Сохранено"):
		Net.me = r["me"]
		Net.changed.emit()

# ------------------------------------------------------------------ settings
func _p_prefs() -> void:
	_title("Настройки мультиплеера")
	var p: Dictionary = (Net.me["priv"] as Dictionary)
	body.add_child(UIStyle.label("Приватность", 21, Color.WHITE))
	for q: Array in [["online", "Показывать, что я в сети"], ["activity", "Показывать друзьям, чем я занят"], ["requests", "Принимать заявки в друзья"], ["auto", "Сразу входить по приглашению друга (из меню)"]]:
		_check(q[1], bool(p[q[0]]), func(on: bool) -> void: _put_me({"priv": {q[0]: on}}))
	for q2: Array in [["profile", "Кто видит мой профиль"], ["invites", "Кто может приглашать меня"], ["dm", "Кто может писать мне"]]:
		_pick(q2[1], WHO, p[q2[0]], func(k: String) -> void: _put_me({"priv": {q2[0]: k}}))
	_text("IP-адреса игроков видит только сервер: другим игрокам они не передаются.")
	body.add_child(UIStyle.label("Уведомления", 21, Color.WHITE))
	_check("Звук уведомлений и чата", bool(Net.cfg["sound"]), func(on: bool) -> void:
		Net.cfg["sound"] = on
		Net.save_cfg())
	var r := _row()
	for k: String in Net.TOASTS:
		_check(Net.TOASTS[k], bool((Net.cfg["toast"] as Dictionary).get(k, true)), func(on: bool) -> void:
			Net.cfg["toast"][k] = on
			Net.save_cfg(), r)
	body.add_child(UIStyle.label("Сеть", 21, Color.WHITE))
	_check("Показывать пинг и трафик в игре", bool(Net.cfg["stats"]), func(on: bool) -> void:
		Net.cfg["stats"] = on
		Net.save_cfg())
	_pick("Мой регион", NetProto.REGION_NAMES, Net.cfg["region"], func(k: String) -> void:
		Net.cfg["region"] = k
		Net.save_cfg())
	if not Net.notes.is_empty():
		body.add_child(UIStyle.label("Последние уведомления", 21, Color.WHITE))
		for n: Dictionary in Net.notes.slice(0, 12):
			var t: Array = Net.note_text(String(n["k"]), n["d"])
			body.add_child(raw("%s • %s • %s" % [date(int(n["t"]), true), tr(String(t[0])), tr(String(t[1]))], 17, DIM))

# ------------------------------------------------------------------ in the shared world
func _p_session() -> void:
	var w: NetWorld = Net.world
	if w == null:
		_text("Мир группы загружается…")
		return
	_title(String(Net.group["name"]))
	var r := _row()
	_btn(r, "Участники и настройки", open.bind("group", String(Net.group["id"])), true)
	_btn(r, "Гонка до метки на карте", func() -> void:
		if good(await w.start_race()):
			close())
	if not w.race.is_empty():
		_btn(r, "Отменить гонку", func() -> void: good(await Net.ask("w_race", {"stop": true})))
	_btn(r, "Сохранить мой прогресс", func() -> void:
		w.save_progress()
		say("Прогресс сохранён на сервере"))
	_btn(r, "Выйти в главное меню", func() -> void:
		close()
		get_tree().call_group("main", "return_to_menu"))
	var box := _col(body)
	(box as VBoxContainer).add_theme_constant_override("separation", 8)
	var st := {"k": ""}
	var give := {"n": 5000}
	_news(1.0, func() -> void:
		if not is_instance_valid(w):
			return
		var k := str(w.fund, w.tasks, w.objs.size(), w.puppets.keys(), w.done, w.earned)
		if k == st["k"]:
			return
		st["k"] = k
		_wipe(box)
		box.add_child(UIStyle.label("Игроки рядом с вами в мире", 21, Color.WHITE))
		if w.puppets.is_empty():
			_text("Пока здесь только вы. Пригласите друзей на странице группы.", DIM, box)
		for p: NetPuppet in w.puppets.values():
			var h := _card(box)
			h.add_child(NetAvatar.make(p.info["avatar"], p.pname, 46, "away" if p.lost else "group"))
			var v := _col(h)
			v.add_child(raw(p.pname, 20))
			v.add_child(raw(tr("%d м от вас") % int((p.st["pos"] as Vector3).distance_to(w.world.player.global_position)) if not p.st.is_empty() else "…", 16, DIM))
			var uid := p.uid
			_btn(h, "К игроку", func() -> void:
				if w.go_to_player(uid):
					close()
				else:
					say("Сейчас нельзя: закончите миссию, избавьтесь от полиции или выйдите из помещения", false))
			_btn(h, "Маршрут", func() -> void:
				w.world.hud.set_waypoint(p.global_position, p.pname)
				close())
			_btn(h, "Профиль", _p_player.bind(uid))
		box.add_child(UIStyle.label("Общие задания", 21, Color.WHITE))
		for t: Dictionary in w.tasks:
			box.add_child(raw("%s  →  $%s" % [NetHud.task_text(t), Life.fmt(int(t["pay"]))], 18, Color(1.0, 0.85, 0.5)))
		_text(tr("Выполнено вместе: %d. Награда идёт в кассу, половина суммы — каждому.") % w.done, DIM, box)
		box.add_child(UIStyle.label("Касса и строительство", 21, Color.WHITE))
		var h2 := _card(box)
		var fl := raw(tr("В кассе группы: $%s") % Life.fmt(w.fund), 20, UIStyle.MONEY)
		fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h2.add_child(fl)
		_pick("", {"1000": "$1 000", "5000": "$5 000", "25000": "$25 000", "100000": "$100 000", "1000000": "$1 000 000"}, str(give["n"]), func(s: String) -> void: give["n"] = int(s), h2)
		_btn(h2, "Положить свои", func() -> void:
			var n: int = give["n"]
			if Game.money < n:
				say("У вас нет столько наличных", false)
				return
			if good(await Net.ask("w_fund", {"sum": n})):
				Game.spend(n, "Касса группы"))
		_text("Поставить что-то в мир группы: выберите, подойдите к месту и нажмите «Действие».", DIM, box)
		var g := _row(box)
		for b: String in NetProto.BUILD:
			var q: Array = NetProto.BUILD[b]
			_btn(g, "%s • $%s" % [tr(String(q[0])), Life.fmt(int(q[1]))], func() -> void:
				close()
				w.build.start(b))
		_btn(g, "Убрать ближайшую постройку", func() -> void:
			var id := w.build.nearest()
			if id == "":
				say("Рядом нет построек группы", false)
			else:
				good(await Net.ask("w_remove", {"id": id}), "Убрано")))
