class_name CityPanel
extends Control
## The plan of the player's city: blocks and streets on a grid, what to build, what the people need, budget. Every press
## builds in the world at once.

const CELL := 58.0
const AT := Vector2(26, 112)
const COL := {"home": Color(0.36, 0.78, 0.45), "work": Color(0.3, 0.6, 0.95), "care": Color(0.95, 0.55, 0.45), "rest": Color(0.45, 0.85, 0.7), "move": Color(0.95, 0.78, 0.3)}
const MARK := {"houses": "К", "flats": "Ж", "tower": "Н", "shops": "М", "mall": "ТЦ", "office": "О", "sky": "ДН", "works": "Т", "hotel": "Г", "school": "Ш", "clinic": "+", "police": "П", "fire": "ПЧ", "power": "⚡", "park": "♣", "sport": "С", "station": "А"}
const GROUPS := [["home", "Жильё"], ["work", "Работа и торговля"], ["care", "Службы"], ["rest", "Отдых"], ["move", "Транспорт"]]

var world: GameWorld
var on_close: Callable
var tool := ""                       # "" look, "road0", "road1", "tear", "raze" or a kind
var sel := ""                        # chosen block
var layer := ""                      # need that is shown on the plan
var plan: Plan
var side: VBoxContainer
var head: Label
var sub: Label
var note: Label
var tab := "build"
var _t := 0.0
var _rev := -1
var _note_t := 0.0

class Plan extends Control:
	var me: CityPanel
	var hover := Vector2(-1, -1)
	var _paint := false
	var _last := ""

	func _init(p: CityPanel) -> void:
		me = p
		clip_contents = true
		custom_minimum_size = Vector2(OwnCity.W, OwnCity.H) * CELL + Vector2(20, 20)

	func lot_at(p: Vector2) -> Vector2i:
		var q := (p - Vector2(10, 10)) / CELL
		return Vector2i(floori(q.x), floori(q.y))

	## the grid line that is nearest
	func road_at(p: Vector2) -> String:
		var q := (p - Vector2(10, 10)) / CELL
		var dx := absf(q.x - roundf(q.x))
		var dy := absf(q.y - roundf(q.y))
		if dx < dy:
			var j := clampi(floori(q.y), 0, OwnCity.H - 1)
			return OwnCity.road_key("v", clampi(roundi(q.x), 0, OwnCity.W), j)
		return OwnCity.road_key("h", clampi(floori(q.x), 0, OwnCity.W - 1), clampi(roundi(q.y), 0, OwnCity.H))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			hover = e.position
			if _paint and me.tool in ["road0", "road1"]:
				var r := road_at(hover)
				if r != _last:
					_last = r
					me.use_road(r, true)
			queue_redraw()
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_paint = e.pressed
			if e.pressed:
				if me.tool in ["road0", "road1", "tear"]:
					_last = road_at(e.position)
					me.use_road(_last)
				else:
					var q := lot_at(e.position)
					if OwnCity.inside(q.x, q.y):
						me.use_lot(q)
			queue_redraw()
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			me.pick("")

	func _notification(w: int) -> void:
		if w == NOTIFICATION_MOUSE_EXIT:
			hover = Vector2(-1, -1)
			queue_redraw()

	func _draw() -> void:
		var o := Vector2(10, 10)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.27, 0.2))
		var seen := OwnCity.reached()
		var f := UIStyle.title_font
		for j in OwnCity.H:
			for i in OwnCity.W:
				var r := Rect2(o + Vector2(i, j) * CELL, Vector2.ONE * CELL).grow(-5.0)
				var k := OwnCity.lot_key(i, j)
				var q := OwnCity.lot(k)
				if not OwnCity.mine(i, j):
					draw_rect(r.grow(5.0), Color(0.05, 0.1, 0.12, 0.75))
					continue
				if q.is_empty():
					draw_rect(r, Color(0.2, 0.42, 0.28) if OwnCity.linked(i, j, seen) else Color(0.15, 0.33, 0.23))
				else:
					var c: Color = COL[OwnCity.KINDS[q["k"]]["group"]]
					if not OwnCity.linked(i, j, seen):
						c = c.lerp(Color(0.4, 0.1, 0.1), 0.6)
					var done := OwnCity.ready(q)
					draw_rect(r, c.darkened(0.25 if done else 0.6))
					var t := String(MARK[q["k"]])
					var fs := 26 if t.length() == 1 else 20
					var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
					draw_string(f, r.get_center() + Vector2(-w * 0.5, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 1.0 if done else 0.6))
					for s in int(q["l"]):
						draw_circle(r.position + Vector2(8 + s * 9, r.size.y - 7), 3.0, Color(1, 1, 1, 0.9))
					var left := float(q["left"]) / maxf(float(q["all"]), 0.01) if not done else (float(q["grow"]) / maxf(float(OwnCity.KINDS[q["k"]]["h"]) * 0.8, 0.01) if q.has("grow") else 0.0)
					if left > 0.0:
						draw_rect(Rect2(r.position + Vector2(3, 3), Vector2((r.size.x - 6) * (1.0 - left), 5)), Color(1.0, 0.8, 0.25))
				if me.layer != "" and not q.is_empty():
					var by := me.serves(k)
					if by >= 0:
						draw_rect(Rect2(o + Vector2(i - by, j - by) * CELL, Vector2.ONE * CELL * (by * 2 + 1)), Color(1.0, 0.9, 0.3, 0.07))
						draw_rect(Rect2(o + Vector2(i - by, j - by) * CELL, Vector2.ONE * CELL * (by * 2 + 1)), Color(1.0, 0.9, 0.3, 0.6), false, 2.0)
				if k == me.sel:
					draw_rect(r, Color.WHITE, false, 3.0)
		for z in 9:
			var zr := Rect2(o + Vector2((z % 3) * 4, (z / 3) * 3) * CELL, Vector2(4, 3) * CELL)
			draw_rect(zr, Color(1, 1, 1, 0.16), false, 2.0)
			if not OwnCity.owned(z):
				var t2 := "%s: $%s" % [Lang.t(OwnCity.zone_name(z)), Life.fmt(OwnCity.MORE)]
				var bf := UIStyle.body_font
				draw_string(bf, zr.get_center() + Vector2(-bf.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x * 0.5, 0), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.8, 0.85, 0.9))
		for r2: String in OwnCity.st()["roads"]:
			_street(r2, Color(0.62, 0.64, 0.68) if seen.has(OwnCity.ends(r2)[0]) else Color(0.7, 0.3, 0.3), 9.0 if int(OwnCity.st()["roads"][r2]) == 1 else 5.0)
		var g := o + Vector2(OwnCity.GATE) * CELL
		draw_line(g, g + Vector2(0, 14), Color(0.62, 0.64, 0.68), 7.0)
		draw_circle(g, 7.0, UIStyle.ACCENT2)
		if hover.x >= 0.0:
			if me.tool in ["road0", "road1", "tear"]:
				_street(road_at(hover), Color(0.4, 0.95, 1.0, 0.85) if me.tool != "tear" else Color(1.0, 0.4, 0.35, 0.9), 8.0)
			else:
				var h := lot_at(hover)
				if OwnCity.inside(h.x, h.y):
					draw_rect(Rect2(o + Vector2(h) * CELL, Vector2.ONE * CELL).grow(-4.0), Color(0.4, 0.95, 1.0, 0.9), false, 2.0)

	func _street(r: String, c: Color, w: float) -> void:
		var e := OwnCity.ends(r)
		draw_line(Vector2(10, 10) + Vector2(e[0]) * CELL, Vector2(10, 10) + Vector2(e[1]) * CELL, c, w)

## how many blocks round it a building serves the chosen need; -1: not at all
func _enter_tree() -> void:
	add_to_group("wide")       # (a phone lies down for it, see UIFit)

func serves(k: String) -> int:
	var q := OwnCity.lot(k)
	if not OwnCity.ready(q):
		return -1
	var t := String(q["k"])
	var r := int(OwnCity.NEEDS[layer][2])
	if layer == t or (layer == "green" and t == "park") or (layer == "move" and t == "station") or (OwnCity.SERVE.has(layer) and (OwnCity.SERVE[layer] as Dictionary).has(t)):
		return r
	return -1

func setup(w: GameWorld, done: Callable) -> void:
	world = w
	on_close = done
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.08, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	head = UIStyle.label("", 34, UIStyle.ACCENT2, true)
	head.position = Vector2(26, 14)
	add_child(head)
	sub = UIStyle.label("", 19)
	sub.position = Vector2(26, 62)
	add_child(sub)
	var x := UIStyle.button("Закрыть", close, 18)
	x.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	x.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	x.offset_right = -20
	x.offset_top = 16
	add_child(x)
	plan = Plan.new(self)
	plan.position = AT
	plan.size = plan.custom_minimum_size
	add_child(plan)
	note = UIStyle.label("", 18, Color(1.0, 0.75, 0.4))
	note.position = Vector2(26, AT.y + plan.size.y + 8)
	note.size = Vector2(plan.size.x, 30)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(note)
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(AT.x + plan.size.x + 20, 62)
	add_child(tabs)
	for q: Array in [["build", "Строить"], ["life", "Жители"], ["money", "Бюджет"]]:
		var id: String = q[0]
		tabs.add_child(UIStyle.button(q[1], func() -> void:
			tab = id
			draw_side(), 18))
	var sc := ScrollContainer.new()
	sc.position = Vector2(AT.x + plan.size.x + 20, 106)
	sc.anchor_right = 1.0
	sc.anchor_bottom = 1.0
	sc.offset_right = -14
	sc.offset_bottom = -14
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	side = VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 5)
	sc.add_child(side)
	say("Выберите, что строить, и нажмите на квартал. Правая кнопка мыши отменяет выбор.", true)
	draw_side()

func close() -> void:
	on_close.call()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if tool != "" or sel != "":
			sel = ""
			pick("")
		else:
			close()

func _process(d: float) -> void:
	_t -= d
	_note_t -= d
	if _note_t < 0.0 and note.text != "":
		note.text = ""
	if _t <= 0.0:
		_t = 0.5
		_header()
		plan.queue_redraw()
		if _rev != OwnCity.rev and tab != "build":
			draw_side()

func say(t: String, ok := false) -> void:
	note.text = t
	note.add_theme_color_override("font_color", Color(0.6, 0.95, 0.7) if ok else Color(1.0, 0.72, 0.4))
	_note_t = 6.0

func _header() -> void:
	head.text = OwnCity.title()
	var m := OwnCity.now()
	sub.text = "%s • жителей %s из %s • довольны %d %% • в день %s$%s • у вас $%s" % [Lang.t(String(OwnCity.RANKS[OwnCity.rank()][1])), Life.fmt(int(m["pop"])), Life.fmt(int(m["rooms"])), int(m["joy"]),
		"+" if float(m["net"]) >= 0.0 else "−", Life.fmt(absi(int(m["net"]))), Life.fmt(Game.funds())]

# ------------------------------------------------------------------ building
func pick(t: String) -> void:
	tool = t
	if t != "":
		sel = ""
	draw_side()
	plan.queue_redraw()

func use_road(r: String, quiet := false) -> void:
	var e := OwnCity.tear(r) if tool == "tear" else OwnCity.lay(r, 1 if tool == "road1" else 0)
	_after(e, "" if quiet else ("Улица убрана" if tool == "tear" else "Улица готова"), quiet)

func use_lot(q: Vector2i) -> void:
	var k := OwnCity.lot_key(q.x, q.y)
	if not OwnCity.mine(q.x, q.y):
		var z := OwnCity.zone_of(q.x, q.y)
		_ask("Купить территорию «%s» за $%s?" % [Lang.t(OwnCity.zone_name(z)), Life.fmt(OwnCity.MORE)], func() -> void: _after(OwnCity.buy_zone(z), "Территория ваша"))
		return
	if tool == "" or not OwnCity.lot(k).is_empty():
		sel = k if not OwnCity.lot(k).is_empty() else ""
		tab = "build"
		draw_side()
		return
	if OwnCity.KINDS.has(tool):
		_after(OwnCity.build(q.x, q.y, tool), "Стройка началась")

func _after(e: String, ok: String, quiet := false) -> void:
	if e != "":
		if not quiet:
			say(Lang.t(e))
			Audio.play("ui_error", -8.0)
	else:
		if ok != "":
			say(Lang.t(ok), true)
		Audio.play("ui_click", -6.0)
	_t = 0.0
	if not quiet:
		draw_side()
	plan.queue_redraw()

func _ask(t: String, yes: Callable) -> void:
	var c := ConfirmationDialog.new()
	c.dialog_text = t
	c.ok_button_text = Lang.t("Да")
	c.cancel_button_text = Lang.t("Нет")
	c.theme = theme
	add_child(c)
	c.confirmed.connect(yes)
	c.visibility_changed.connect(func() -> void:
		if not c.visible:
			c.queue_free())
	c.popup_centered(Vector2i(440, 130))

# ------------------------------------------------------------------ the column on the right
func draw_side() -> void:
	_rev = OwnCity.rev
	for c in side.get_children():
		side.remove_child(c)
		c.queue_free()
	match tab:
		"life": _life()
		"money": _money()
		_:
			if sel != "" and not OwnCity.lot(sel).is_empty():
				_lot()
			else:
				_tools()

func _line(t: String, s := 18, c := Color(0.88, 0.9, 0.94)) -> Label:
	var l := UIStyle.label(t, s, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_child(l)
	return l

func _tool(id: String, t: String, price: String, c: Color, tip := "", on := true) -> void:
	var b := UIStyle.button("", pick.bind(id), 17)
	b.custom_minimum_size.y = 34
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "   " + Lang.t(t)
	b.tooltip_text = Lang.t(tip)
	b.disabled = not on
	var bar := ColorRect.new()
	bar.color = c
	bar.position = Vector2(5, 7)
	bar.size = Vector2(6, 20)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bar)
	var r := UIStyle.label(price, 17, UIStyle.MONEY if on else Color(0.6, 0.6, 0.65))
	r.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	r.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	r.grow_vertical = Control.GROW_DIRECTION_BOTH
	r.offset_right = -10
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(r)
	if tool == id:
		b.add_theme_stylebox_override("normal", b.get_theme_stylebox("hover"))
	side.add_child(b)

func _tools() -> void:
	if OwnCity.KINDS.has(tool):
		var kd: Dictionary = OwnCity.KINDS[tool]
		_line(String(kd["name"]), 22, UIStyle.ACCENT2)
		_line("%s. %s" % [Lang.t(String(kd["text"])), Lang.t("Строится %s ч, содержание $%s в день") % [str(kd["h"]), Life.fmt(int(kd["up"]))]], 16)
	_line("Улицы", 18, Color(0.7, 0.75, 0.85))
	_tool("road0", "Улица", "$" + Life.fmt(OwnCity.STREET[0]), Color(0.6, 0.6, 0.65), "Можно вести мышью")
	_tool("road1", "Проспект", "$" + Life.fmt(OwnCity.STREET[1]), Color(0.8, 0.8, 0.85), "Шире: меньше пробок")
	_tool("tear", "Убрать улицу", "", Color(0.9, 0.35, 0.3))
	for g: Array in GROUPS:
		_line(g[1], 18, Color(0.7, 0.75, 0.85))
		for k: String in OwnCity.ORDER:
			var kd2: Dictionary = OwnCity.KINDS[k]
			if String(kd2["group"]) != g[0]:
				continue
			var on := OwnCity.open_kind(k)
			_tool(k, kd2["name"], "$" + Life.fmt(int(kd2["price"])) if on else Lang.t("от %s жителей") % Life.fmt(int(kd2["from"])), COL[g[0]], kd2["text"], on)

func _lot() -> void:
	var q := OwnCity.lot(sel)
	var kd: Dictionary = OwnCity.KINDS[q["k"]]
	var lv: float = OwnCity.LV[int(q["l"]) - 1]
	_line(String(kd["name"]), 24, UIStyle.ACCENT2)
	_line(String(kd["text"]), 17)
	if not OwnCity.ready(q):
		_line(CityWorld._left(q), 19, Color(1.0, 0.8, 0.3))
	else:
		_line("Уровень %d из %d" % [int(q["l"]), 3], 18)
		if q.has("grow"):
			_line(Lang.t("Расширяется, ещё %d мин") % int(ceilf(float(q["grow"]) * 60.0)), 18, Color(1.0, 0.8, 0.3))
	var ij := OwnCity.lot_ij(sel)
	if not OwnCity.linked(ij.x, ij.y):
		_line("Сюда не ведёт улица от пристани: дом пустует.", 18, Color(1.0, 0.5, 0.4))
	if int(kd["res"]) > 0:
		_line("Квартиры: %s" % Life.fmt(int(int(kd["res"]) * lv)), 18)
	if int(kd["jobs"]) > 0:
		_line("Рабочие места: %s" % Life.fmt(int(int(kd["jobs"]) * lv)), 18)
	_line("Содержание: $%s в день" % Life.fmt(int(float(kd["up"]) * lv)), 18)
	if OwnCity.ready(q) and int(q["l"]) < 3 and not q.has("grow"):
		side.add_child(UIStyle.button("Расширить за $%s" % Life.fmt(OwnCity.up_price(q)), func() -> void: _after(OwnCity.upgrade(sel), "Расширение началось"), 18))
	side.add_child(UIStyle.button("Маршрут", func() -> void:
		var f := world.city.frame(ij)
		close()
		world.hud.set_waypoint(f * Vector3(0, 0, 56), Lang.t(String(kd["name"]))), 18))
	side.add_child(UIStyle.button("Снести, вернётся $%s" % Life.fmt(int(int(q["paid"]) * 0.5)), func() -> void:
		_ask("Снести постройку?", func() -> void:
			var e := OwnCity.raze(sel)
			sel = ""
			_after(e, "Снесено")), 18))
	side.add_child(UIStyle.button("Назад", func() -> void:
		sel = ""
		draw_side(), 18))

func _bar(t: String, v: float, right: String, id := "") -> void:
	var h := HBoxContainer.new()
	side.add_child(h)
	var b: Control
	if id != "":
		b = UIStyle.button(t, func() -> void:
			layer = "" if layer == id else id
			draw_side()
			plan.queue_redraw(), 16)
		(b as Button).alignment = HORIZONTAL_ALIGNMENT_LEFT
		if layer == id:
			b.add_theme_stylebox_override("normal", b.get_theme_stylebox("hover"))
	else:
		b = UIStyle.label(t, 17)
	b.custom_minimum_size.x = 178
	h.add_child(b)
	var c := Color(0.35, 0.85, 0.45) if v > 0.75 else (Color(0.95, 0.75, 0.25) if v > 0.4 else Color(0.95, 0.35, 0.3))
	var p := UIStyle.bar(c, 150, 12)
	p.max_value = 1.0
	p.step = 0.01
	p.value = v
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(p)
	h.add_child(UIStyle.label(right, 16))

func _life() -> void:
	var m := OwnCity.now()
	_line("Довольны городом: %d %%" % int(m["joy"]), 22, UIStyle.ACCENT2)
	var goal := int(m["goal"])
	_line("Жителей %s, приехать готовы ещё %s" % [Life.fmt(int(m["pop"])), Life.fmt(maxi(goal - int(m["pop"]), 0))] if goal >= int(m["pop"]) else "Жителей %s, уезжают: городу не хватает удобств" % Life.fmt(int(m["pop"])), 17)
	_line("Рабочих мест %s, без работы %s" % [Life.fmt(int(m["jobs"])), Life.fmt(int(m["idle"]))], 17)
	_line("Нажмите на строку, и план покажет, кого обслуживают здания.", 15, Color(0.65, 0.7, 0.8))
	for t: String in OwnCity.NEEDS:
		_bar(OwnCity.NEEDS[t][0], float(m["need"][t]), "%d %%" % int(float(m["need"][t]) * 100.0), t if int(OwnCity.NEEDS[t][2]) > 0 else "")
	_bar("Свободные дороги", 1.0 - float(m["jam"]), "%d %%" % int((1.0 - float(m["jam"])) * 100.0))
	_bar("Тишина", 1.0 - float(m["noise"]), "%d %%" % int((1.0 - float(m["noise"])) * 100.0))
	var r := OwnCity.rank()
	if r + 1 < OwnCity.RANKS.size():
		_line("Следующая ступень: %s, %s жителей, премия $%s" % [Lang.t(String(OwnCity.RANKS[r + 1][1])), Life.fmt(int(OwnCity.RANKS[r + 1][0])), Life.fmt(int(OwnCity.RANKS[r + 1][2]))], 16, Color(0.95, 0.85, 0.5))

func _step(t: String, v: String, less: Callable, more: Callable) -> void:
	var h := HBoxContainer.new()
	side.add_child(h)
	var l := UIStyle.label(t, 18)
	l.custom_minimum_size.x = 200
	h.add_child(l)
	h.add_child(UIStyle.button("−", less, 18))
	var x := UIStyle.label(v, 20, Color.WHITE)
	x.custom_minimum_size.x = 70
	x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(x)
	h.add_child(UIStyle.button("+", more, 18))

func _money() -> void:
	var s := OwnCity.st()
	var m := OwnCity.now()
	_step("Налоги", "%d %%" % int(s["tax"]), func() -> void: _do(OwnCity.set_tax.bind(int(s["tax"]) - 1)), func() -> void: _do(OwnCity.set_tax.bind(int(s["tax"]) + 1)))
	_line("Выше 10 % жителям не нравится: люди начнут уезжать.", 15, Color(0.65, 0.7, 0.8))
	_step("Автобусы", "%d / %d" % [int(s["buses"]), OwnCity.bus_room()], func() -> void: _after(OwnCity.sell_bus(), "Автобус продан"), func() -> void: _after(OwnCity.buy_bus(), "Автобус вышел на улицы"))
	_line("Автобус стоит $%s и возит %d человек в день. Сейчас едут %s." % [Life.fmt(OwnCity.BUS), OwnCity.PER_BUS, Life.fmt(int(m["riders"]))], 15, Color(0.65, 0.7, 0.8))
	_step("Билет", "$%d" % int(s["fare"]), func() -> void: _do(OwnCity.set_fare.bind(int(s["fare"]) - 1)), func() -> void: _do(OwnCity.set_fare.bind(int(s["fare"]) + 1)))
	_line("Доходы в день", 19, UIStyle.ACCENT2)
	for q: Array in [["Налоги с жителей", m["in"]["home"]], ["Налоги с работы", m["in"]["work"]], ["Гостиницы", m["in"]["hotel"]], ["Билеты", m["in"]["fare"]], ["Побережье", m["in"]["coast"]]]:
		_pair(q[0], int(q[1]), UIStyle.MONEY)
	_line("Расходы в день", 19, UIStyle.ACCENT2)
	for q2: Array in [["Содержание зданий", m["out"]["up"]], ["Автобусы", m["out"]["bus"]], ["Улицы и освещение", m["out"]["road"]], ["Побережье", m["out"]["coast"]]]:
		_pair(q2[0], int(q2[1]), Color(1.0, 0.6, 0.5))
	_pair("Итого", int(m["net"]), Color.WHITE)
	if not (s["log"] as Array).is_empty():
		_line("Прошлые дни", 19, UIStyle.ACCENT2)
		for d: Dictionary in (s["log"] as Array).slice(0, 7):
			_line("День %d: %s$%s, жителей %s, приехали %d, уехали %d" % [int(d["d"]), "+" if int(d["profit"]) >= 0 else "−", Life.fmt(absi(int(d["profit"]))), Life.fmt(int(d["pop"])), int(d["came"]), int(d["left"])], 15)
	_line("Вложено в город: $%s" % Life.fmt(int(s["paid"])), 16)

func _do(f: Callable) -> void:
	f.call()
	_t = 0.0
	draw_side()

func _pair(t: String, n: int, c: Color) -> void:
	var h := HBoxContainer.new()
	side.add_child(h)
	var l := UIStyle.label(t, 17)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UIStyle.label("%s$%s" % ["−" if n < 0 else "", Life.fmt(absi(n))], 17, c))
