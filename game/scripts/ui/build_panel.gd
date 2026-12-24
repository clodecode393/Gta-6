class_name BuildPanel
extends Control
## The drawing office for own buildings: a dealership, a car works, an underground car park. A turning model of the
## real building on its plot, seen from outside, from inside or from above; every choice is shown at once. For a new
## building everything is chosen first and paid at the end, a standing one is changed on the spot.

const VIEWS := [["out", "Снаружи"], ["in", "Внутри"], ["top", "Сверху"]]
const PAGES := {
	"dealer": [["size", "Размер и стиль"], ["look", "Цвета и отделка"], ["light", "Освещение"], ["rooms", "Помещения"], ["name", "Название, продажа"]],
	"factory": [["size", "Размер завода"], ["look", "Цвета"], ["lines", "Сборочные линии"], ["rooms", "Пристройки"], ["name", "Название, продажа"]],
	"parking": [["size", "Этажи и места"], ["pav", "Въезд и павильон"], ["look", "Стены и пол"], ["light", "Свет и потолок"], ["marks", "Разметка и декор"], ["rooms", "Оборудование и залы"], ["name", "Название, продажа"]],
}

var world: GameWorld
var hud: HUD
var id := ""
var kind := ""
var fresh := true            # not built yet: b is only a plan
var b := {}
var page := "size"
var view := "out"
var _list: VBoxContainer
var _side: VBoxContainer
var _title: Label
var _figs: Label
var _msg: Label
var _vp: SubViewport
var _model: Node3D
var _cam: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _yaw := 0.55
var _pitch := 0.3
var _dist := 60.0
var _at := Vector3.ZERO
var _spin := true
var _dirty := 0.0
var _sure := ""
var _build_b: Button
var _info := {}
var _slot := -1

static func open(w: GameWorld, plot: String, what: String) -> BuildPanel:
	w.hud.close_menu()
	var o := w.hud._open_overlay(true)
	var s := BuildPanel.new()
	s.world = w
	s.hud = w.hud
	s.id = plot
	s.kind = what
	s.fresh = Land.kind_of(plot) == ""
	s.page = "parts" if Firm.is_kind(what) else "size"
	s.b = _plan(what) if s.fresh else Land.site(plot)
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(s)
	return s

static func _plan(what: String) -> Dictionary:
	match what:
		"dealer": return Dealers.new_building()
		"factory": return Factory.new_building()
		"parking": return Parking.new_building()
	return Firm.new_building(what)

static func pages(k: String) -> Array:
	if PAGES.has(k):
		return PAGES[k]
	var out := [["parts", "Что построить"]]
	if k == "park":
		out.append(["slots", "Расстановка"])
	return out + [["look", "Цвета и свет"], ["name", "Название, продажа"]]

func _enter_tree() -> void:
	add_to_group("wide")       # (a phone lies down for it, see UIFit)

func _ready() -> void:
	theme = UIStyle.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.075, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14; row.offset_right = -14; row.offset_top = 12; row.offset_bottom = -12
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(212, 0)
	left.add_theme_constant_override("separation", 3)
	row.add_child(left)
	var ht := Land.kind_name(kind).to_upper()
	var head := UIStyle.label(ht, 22 if ht.length() < 14 else 16, UIStyle.ACCENT, true)
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	left.add_child(head)
	var ps := ScrollContainer.new()
	ps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(ps)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_constant_override("separation", 3)
	ps.add_child(_side)
	_build_b = UIStyle.button("", build, 17)
	left.add_child(_build_b)
	left.add_child(UIStyle.button("Закрыть", close, 17))
	for q in left.get_children():
		if q is Button:
			(q as Button).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	_title = UIStyle.label("", 26, Color.WHITE, true)
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	var vb := HBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	mid.add_child(vb)
	for v in VIEWS:
		var vid: String = v[0]
		var bt := UIStyle.button(String(v[1]), func() -> void: look_from(vid), 16)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(bt)
	_figs = UIStyle.label("", 17, Color(0.86, 0.88, 0.94))
	_figs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(_figs)
	_msg = UIStyle.label("Мышь: вращать, колесо: ближе и дальше", 15, Color(0.7, 0.72, 0.8))
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(_msg)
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
	_pages()
	look_from("out")
	_go(page)

func _pages() -> void:
	for c in _side.get_children():
		c.queue_free()
	for p in pages(kind):
		var pid: String = p[0]
		if fresh and pid in ["rooms", "lines"]:
			continue            # (extensions come when the building stands)
		var pb := UIStyle.button(String(p[1]), func() -> void: _go(pid), 16)
		pb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pb.set_meta("page", pid)
		_side.add_child(pb)
	_build_b.visible = fresh

func _stage() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.5, 0.66, 0.84)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.8, 0.84, 0.95)
	_env.ambient_light_energy = 0.7
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = _env
	_vp.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-48, 32, 0)
	_sun.light_energy = 1.15
	_vp.add_child(_sun)
	var p := Land.place(id)
	var mb := MeshBuilder.new()
	mb.col = Color(0.36, 0.42, 0.3)
	mb.add_box(Vector3(-260, -1.0, -260), Vector3(260, -0.02, 260), true)
	mb.col = Color(0.17, 0.175, 0.19)
	var z := float(p["d"]) * 0.5 + float(p["apron"])
	if kind == "marina":
		z = 900.0
	mb.add_box(Vector3(-260, -0.3, z), Vector3(260, 0.0, z + 14.0), true)
	mb.col = Color(0.85, 0.85, 0.8)
	for k in 26:
		mb.add_box(Vector3(-250 + k * 20.0, 0.0, z + 6.9), Vector3(-242 + k * 20.0, 0.01, z + 7.1), true)
	var fl := MeshInstance3D.new()
	fl.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	_vp.add_child(fl)
	_cam = Camera3D.new()
	_cam.fov = 48.0
	_cam.far = 900.0
	_vp.add_child(_cam)

func look_from(v: String) -> void:
	view = v
	var p := Land.place(id)
	_spin = v != "in"
	match v:
		"out":
			_yaw = 0.55
			_pitch = 0.3
			_dist = maxf(float(p["w"]), float(p["d"])) * (1.0 if kind == "factory" else 0.8)
			_at = Vector3(0, 3.0, float(p["d"]) * 0.12)
			if kind == "marina":
				_dist = 105.0
				_yaw = 2.4
				_at = Vector3(0, 0, 50)
			elif kind == "strip":
				_dist = 130.0
				_at = Vector3(0, 2, 24)
		"top":
			_yaw = 0.0
			_pitch = 1.3
			_dist = maxf(float(p["w"]), float(p["d"])) * 1.25
			_at = Vector3.ZERO
		"in":
			_yaw = 0.35
			_pitch = 0.05
			_dist = 0.1
	_rebuild()

func _process(delta: float) -> void:
	if _spin:
		_yaw += delta * 0.12
	var dir := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	if view == "in":
		_cam.position = _at
		_cam.look_at(_at + Vector3(-dir.x, -dir.y, -dir.z))
	else:
		_cam.position = _at + dir * _dist
		_cam.look_at(_at)
	if _info.has("rides"):
		(_info["rides"] as FirmRides).tick(delta)
	for e: Dictionary in _info.get("spin", []):
		(e["node"] as Node3D).rotate_z(delta)
	if _dirty > 0.0:
		_dirty -= delta
		if _dirty <= 0.0:
			_rebuild()

func _orbit(e: InputEvent) -> void:
	if e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask != 0:
		_spin = false
		var r := (e as InputEventMouseMotion).relative
		_yaw += (0.005 if view == "in" else -0.008) * r.x
		_pitch = clampf(_pitch + r.y * (-0.004 if view == "in" else 0.006), -0.6 if view == "in" else 0.04, 1.45)
	elif e is InputEventMouseButton and e.is_pressed():
		var k := (e as InputEventMouseButton).button_index
		if k == MOUSE_BUTTON_WHEEL_UP:
			_zoom(0.9)
		elif k == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.11)

func _zoom(f: float) -> void:
	if view == "in":
		_cam.fov = clampf(_cam.fov * f, 24.0, 90.0)
	else:
		_dist = clampf(_dist * f, 14.0, 260.0)

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") or (e.is_action_pressed("ui_cancel") and not get_viewport().gui_get_focus_owner() is LineEdit):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	hud._close_overlay()

func _changed(now := true) -> void:
	if now:
		_rebuild()
	else:
		_dirty = 0.1

func _rebuild() -> void:
	_dirty = 0.0
	if is_instance_valid(_model):
		_model.queue_free()
	var p := Land.place(id)
	var kit := BuildKit.new(Transform3D(), null)
	var info := {}
	var below := kind == "parking" and view == "in"
	match kind:
		"dealer": info = DealerBuild.build(kit, b, p, false, id)
		"factory": info = FactoryBuild.build(kit, b, p, false, id)
		"parking":
			if below:
				ParkBuild.floor_kit(kit, b, 0)
			else:
				info = ParkBuild.pavilion(kit, b, p, false, id)
		_: info = FirmBuild.build(kit, b, p, false, id)
	_info = info
	_model = kit.finish()
	for l: OmniLight3D in kit.lamps:
		l.visible = true
	_vp.add_child(_model)
	_env.background_color = Color(0.03, 0.03, 0.04) if below else Color(0.5, 0.66, 0.84)
	_env.ambient_light_energy = 0.75 if below else 0.7
	_sun.visible = not below
	_cam.fov = 70.0 if view == "in" else 48.0
	if below:
		_at = Vector3(ParkBuild.half(b) - 7.0, 2.3, 7.0)
		var c := Color(String(b["look"]["light"]))
		var spots: Array = kit.root.get_meta("spots")
		for k in range(0, spots.size(), maxi(1, spots.size() / 24)):
			var o := OmniLight3D.new()
			o.position = spots[k]
			o.omni_range = 16.0
			o.light_color = c
			o.light_energy = float(b["look"]["power"])
			_model.add_child(o)
		for k2 in 9:
			var col := Color.from_hsv(k2 * 0.11, 0.75, 0.75)
			var n := EmpireWorld.car_node({"model": Dealers.catalogue()[(k2 * 13 + 5) % Dealers.catalogue().size()], "color": col.to_html(false)}, true)
			n.transform = ParkBuild.place_xf(b, int(Parking.size_row(b)[1]) * (k2 % 4) + k2)
			_model.add_child(n)
	elif view == "in":
		var bx: AABB = kit.inside[0] if not kit.inside.is_empty() else AABB(Vector3(-10, 0, float(p["d"]) * 0.5 - 30.0), Vector3(20, 5, 24))
		_at = Vector3(bx.get_center().x + bx.size.x * 0.3, 2.4, bx.end.z - 2.5)
	if kind == "dealer":
		for w in DealerBuild.cars(b, p, info).slice(0, 14):
			var n2 := EmpireWorld.car_node(w["rec"], true)
			n2.position = w["pos"]
			n2.rotation.y = float(w["yaw"])
			_model.add_child(n2)
	if Firm.is_kind(kind):
		for w3: Dictionary in (info["cars"] as Array).slice(0, 27):
			if kind == "museum":
				var n3 := EmpireWorld.car_node(w3["rec"], true)
				n3.position = w3["pos"]
				n3.rotation.y = float(w3["yaw"])
				_model.add_child(n3)
		for e2: Dictionary in kit.moving:
			if e2.has("model"):
				var n4 := EmpireWorld.car_node({"model": e2["model"], "color": "f2f2f2"}, true)
				n4.position = e2["pos"]
				n4.rotation.y = float(e2["yaw"]) - float(p["yaw"])
				_model.add_child(n4)
	_title.text = "«%s» • %s" % [b["name"], Land.plot_name(id)]
	_text()

func price() -> int:
	match kind:
		"dealer": return Dealers.building_cost(b)
		"factory": return int(Factory.size_row(b)[3])
		"parking": pass
		_: return Firm.cost(b)
	return Parking.price_new(String(b["size"]), int(b["floors"]), int(b["places"]))

func _text() -> void:
	var t := ""
	match kind:
		"dealer":
			t = "Машин в зале: %d • на складе: %d • посетителей в час: до %d • содержание $%s в день" % [Dealers.slot_count(b), Dealers.yard(b), ceili(float(Dealers.size_row(b)[7]) * Land.traffic(id) * 2.2), Life.fmt(Dealers.costs(b))]
		"factory":
			t = "Линий: %d из %d • склад на %d машин • материалов до %d т • содержание $%s в день" % [(b["lines"] as Array).size(), int(Factory.size_row(b)[2]), Factory.store_room(b), int(Factory.size_row(b)[5]), Life.fmt(Factory.costs(b))]
		"parking":
			t = "Этажей: %d • мест: %d (на этих этажах поместится %d) • содержание $%s в день" % [int(b["floors"]), int(b["places"]), Parking.max_places(b), Life.fmt(Parking.costs(b))]
	if Firm.is_kind(kind):
		var e := int(Firm.gross(id, b) * (1.0 - Firm.TAX)) - Firm.wages(b) - Firm.upkeep(id, b)
		t = "%s: до %d в день • людей: %d • прогноз %s в день • вложено $%s" % [Firm.KINDS[kind]["who"], Firm.cap(b), Firm.staff_n(b), PhoneApps.m(e), Life.fmt(Firm.cost(b))]
	_figs.text = "%s\nДеньги: $%s%s" % [t, Life.fmt(Game.funds()), " • строительство $%s" % Life.fmt(price()) if fresh else ""]
	_build_b.text = "Построить: $%s" % Life.fmt(price())
	_build_b.disabled = Game.funds() < price()

func tell(err: String, ok := "") -> void:
	_msg.text = err if err != "" else ok
	_msg.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45) if err != "" else Color(0.5, 0.95, 0.55))
	Audio.play("ui_error" if err != "" else "cash", -8.0)

## the plan becomes a building
func build() -> void:
	if not fresh:
		return
	var plan := b
	var e := ""
	match kind:
		"dealer": e = Dealers.build(id, String(b["size"]), String(b["arch"]), String(b["name"]))
		"factory": e = Factory.build(id, String(b["size"]), String(b["name"]))
		"parking": e = Parking.build(id, String(b["size"]), int(b["floors"]), int(b["places"]), String(b["name"]))
		_: e = Firm.build(id, plan)
	if e != "":
		tell(e)
		return
	b = Land.site(id)
	b["look"] = plan["look"]
	for k in ["arch", "gate"]:
		if plan.has(k):
			b[k] = plan[k]
	fresh = false
	Land.changed(id)
	tell("", "Построено! Теперь можно пристраивать и менять всё прямо здесь.")
	_pages()
	_go("parts" if Firm.is_kind(kind) else "rooms")
	_rebuild()

# ------------------------------------------------------------------ building blocks of the pages
func _go(p: String) -> void:
	page = p
	_sure = ""
	for c in _side.get_children():
		if c.is_queued_for_deletion():
			continue
		if String(c.get_meta("page", "")) == p:
			(c as Button).add_theme_color_override("font_color", UIStyle.ACCENT2)
		else:
			(c as Button).remove_theme_color_override("font_color")
	for c2 in _list.get_children():
		_list.remove_child(c2)
		c2.queue_free()
	match kind:
		"dealer": _dealer(p)
		"factory": _factory(p)
		"parking": _parking(p)
		_: _firm(p)
	if p == "name":
		_name_page()

func _head(t: String) -> void:
	_list.add_child(UIStyle.label(t, 20, UIStyle.ACCENT2, true))

func _note(t: String) -> void:
	var l := UIStyle.label(t, 14, Color(0.7, 0.72, 0.8))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(l)

## [[value, name, note under it, enabled]…]
func _choice(title: String, rows: Array, now: Variant, cb: Callable, cols := 2) -> void:
	_head(title)
	var g := GridContainer.new()
	g.columns = cols
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(g)
	for r in rows:
		var v: Variant = r[0]
		var t := String(r[1]) + ("\n" + String(r[2]) if r.size() > 2 and String(r[2]) != "" else "")
		var bt := UIStyle.button(("● " if str(v) == str(now) else "") + t, func() -> void:
			cb.call(v)
			_changed()
			_go(page), 15)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bt.custom_minimum_size = Vector2(160 if cols == 2 else 330, 0)
		bt.disabled = r.size() > 3 and not bool(r[3])
		if str(v) == str(now):
			bt.add_theme_color_override("font_color", UIStyle.ACCENT2)
		g.add_child(bt)

func _apply(key: String, v: Variant) -> void:
	if fresh:
		if key in ["arch", "gate"]:
			b[key] = v
		else:
			b["look"][key] = v
		return
	match kind:
		"dealer": Dealers.set_look(id, key, v)
		"factory": Factory.set_look(id, key, v)
		"parking": Parking.set_look(id, key, v)
		_: Firm.set_look(id, key, v)

## a colour out of the list or any other; rows: ["hex", …] or [["hex", name], …]
func _color(title: String, key: String, rows: Array) -> void:
	_head(title)
	var g := GridContainer.new()
	g.columns = 8
	_list.add_child(g)
	for r in rows:
		var h := String(r[0]) if r is Array else String(r)
		var bt := Button.new()
		bt.custom_minimum_size = Vector2(38, 30)
		if r is Array:
			bt.tooltip_text = String(r[1])
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(h)
		sb.set_corner_radius_all(4)
		if String(b["look"][key]) == h:
			sb.set_border_width_all(3)
			sb.border_color = Color.WHITE
		for s in ["normal", "hover", "pressed", "focus"]:
			bt.add_theme_stylebox_override(s, sb)
		bt.pressed.connect(func() -> void:
			_apply(key, h)
			_changed()
			_go(page))
		g.add_child(bt)
	var pick := ColorPickerButton.new()
	pick.text = "Любой цвет"
	pick.color = Color(String(b["look"][key]))
	pick.edit_alpha = false
	pick.custom_minimum_size = Vector2(0, 32)
	pick.color_changed.connect(func(c: Color) -> void:
		_apply(key, c.to_html(false))
		_changed(false))
	_list.add_child(pick)

func _slide(title: String, from: float, to: float, step: float, value: float, cb: Callable, fmt: Callable) -> void:
	var h := HBoxContainer.new()
	_list.add_child(h)
	var a := UIStyle.label(title, 16)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	var val := UIStyle.label(String(fmt.call(value)), 16, UIStyle.ACCENT2)
	h.add_child(val)
	var s := HSlider.new()
	s.min_value = from
	s.max_value = to
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(0, 24)
	s.value_changed.connect(func(x: float) -> void:
		cb.call(x)
		val.text = String(fmt.call(x))
		_text()
		_changed(false))
	_list.add_child(s)

## something that is paid and done at once
func _buy(text: String, note: String, cost: int, cb: Callable, ok: String, on := true) -> void:
	var bt := UIStyle.button(text + ("\n$%s" % Life.fmt(cost) if cost > 0 else ""), func() -> void:
		var e := String(cb.call())
		tell(e, ok)
		if e == "":
			_changed()
			_go(page), 16)
	bt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bt.custom_minimum_size = Vector2(330, 0)
	bt.disabled = not on
	_list.add_child(bt)
	if note != "":
		_note(note)

# ------------------------------------------------------------------ the pages
func _size_dealer(size: String, arch: String) -> void:
	if fresh:
		var n := Dealers.new_building(size, arch, String(b["name"]))
		n["look"] = b["look"]
		if not Dealers.fits(id, n):
			tell("На этом участке такое здание не поместится.")
			return
		b = n
	else:
		var e := Dealers.rebuild(id, size, arch)
		tell(e, "Перестроено.")

func _dealer(p: String) -> void:
	match p:
		"size":
			var rows := []
			for s: String in Dealers.SIZE_ORDER:
				var r: Array = Dealers.SIZES[s]
				var n := b.duplicate()
				n["size"] = s
				var diff := Dealers.building_cost(n) - Dealers.building_cost(b)
				rows.append([s, "%s: %d × %d м" % [r[0], int(r[1]), int(r[2])], ("$" + Life.fmt(Dealers.building_cost(n))) if fresh else ("" if diff == 0 else ("+$%s" % Life.fmt(diff) if diff > 0 else "вернётся $%s" % Life.fmt(-diff / 3))), Dealers.fits(id, n)])
			_choice("Размер", rows, b["size"], func(v: String) -> void: _size_dealer(v, String(b["arch"])), 1)
			var ar := []
			for a in Dealers.ARCHS:
				ar.append([a[0], a[1], "цена × %.2f" % float(a[2])])
			_choice("Архитектура", ar, b["arch"], func(v: String) -> void: _size_dealer(String(b["size"]), v))
		"look":
			_color("Фасад", "facade", Dealers.FACADES)
			_color("Стены внутри", "wall", Dealers.WALLS)
			_color("Пол", "floor", Dealers.FLOORS)
			_color("Цвет марки: вывески и детали", "accent", Dealers.ACCENTS)
		"light":
			_color("Цвет света", "light", Dealers.LIGHTS)
			_slide("Яркость", 0.4, 1.8, 0.1, float(b["look"]["power"]), func(x: float) -> void: _apply("power", x), func(x: float) -> String: return "%d %%" % roundi(x * 100.0))
		"rooms":
			for r2: String in Dealers.ROOM_ORDER:
				var q: Array = Dealers.ROOMS[r2]
				if Dealers.has_room(b, r2):
					_buy("%s: снести" % q[0], String(q[3]), 0, func() -> String: return Dealers.drop_room(id, r2), "Помещение снесено, треть цены вернулась.")
				else:
					_buy("%s (%d м)" % [q[0], int(q[1])], String(q[3]), int(q[2]), func() -> String: return Dealers.add_room(id, r2), "Пристроено!")

func _factory(p: String) -> void:
	match p:
		"size":
			var rows := []
			for s: String in Factory.SIZE_ORDER:
				var r: Array = Factory.SIZES[s]
				var later := Factory.SIZE_ORDER.find(s) > Factory.SIZE_ORDER.find(String(b["size"]))
				rows.append([s, "%s: до %d линий, склад на %d машин" % [r[0], int(r[2]), int(r[4])], ("$" + Life.fmt(int(r[3]))) if fresh else ("+$%s" % Life.fmt(int(r[3]) - int(Factory.size_row(b)[3])) if later else ""), Factory.fits(id, s) and (fresh or later or s == String(b["size"]))])
			_choice("Размер", rows, b["size"], func(v: String) -> void:
				if fresh:
					b["size"] = v
				elif v != String(b["size"]):
					tell(Factory.enlarge(id, v), "Завод расширен."), 1)
		"look":
			_color("Стены", "wall", Factory.LOOKS["wall"])
			_color("Цвет завода", "accent", Factory.LOOKS["accent"])
		"lines":
			_buy("Новая сборочная линия", "Семь постов: %s." % ", ".join(PackedStringArray(Factory.STATIONS)).to_lower(), Factory.LINE_PRICE, func() -> String: return Factory.add_line(id), "Линия смонтирована.", (b["lines"] as Array).size() < int(Factory.size_row(b)[2]))
			for k in (b["lines"] as Array).size():
				var t := int(b["lines"][k]["tech"])
				_head("Линия %d: %s" % [k + 1, String(Factory.TECH[t][0]).to_lower()])
				_note("До %.1f машин в час, нужно рабочих: %d, брак %.1f %%" % [float(Factory.TECH[t][2]), int(Factory.TECH[t][3]), float(Factory.TECH[t][4]) * 100.0])
				if t + 1 < Factory.TECH.size():
					_buy("Модернизировать: %s" % String(Factory.TECH[t + 1][0]).to_lower(), "", int(Factory.TECH[t + 1][1]), func() -> String: return Factory.upgrade(id, k), "Линия обновлена.")
		"rooms":
			for r2: String in Factory.PLANT_ORDER:
				var q: Array = Factory.PLANTS[r2]
				_buy(String(q[0]) + (" ✓" if Factory.has(b, r2) else ""), String(q[2]), 0 if Factory.has(b, r2) else int(q[1]), func() -> String: return Factory.add_plant(id, r2), "Построено!", not Factory.has(b, r2))

func _parking(p: String) -> void:
	match p:
		"size":
			var rows := []
			for s: String in Parking.SIZE_ORDER:
				var r: Array = Parking.SIZES[s]
				var later := Parking.SIZE_ORDER.find(s) > Parking.SIZE_ORDER.find(String(b["size"]))
				rows.append([s, "%s: %d мест на этаже" % [r[0], int(r[2])], ("$%s за этаж" % Life.fmt(int(r[3]))) if fresh else ("+$%s" % Life.fmt((int(r[3]) - int(Parking.size_row(b)[3])) * int(b["floors"])) if later else ""), fresh or later or s == String(b["size"])])
			_choice("Размер этажа", rows, b["size"], func(v: String) -> void:
				if fresh:
					b["size"] = v
					b["places"] = clampi(int(b["places"]), 4, Parking.max_places(b))
				elif v != String(b["size"]):
					tell(Parking.enlarge(id, v), "Этажи стали шире."), 1)
			if fresh:
				_head("Этажи и места")
				_slide("Этажей под землёй", 1, Parking.FLOORS_MAX, 1, float(b["floors"]), func(x: float) -> void:
					b["floors"] = int(x)
					b["places"] = mini(int(b["places"]), Parking.max_places(b)), func(x: float) -> String: return str(int(x)))
				_slide("Мест для начала", 0.0, 1.0, 0.01, float(b["places"]) / Parking.max_places(b), func(x: float) -> void: b["places"] = maxi(4, roundi(x * Parking.max_places(b))), func(x: float) -> String: return "%d из %d" % [maxi(4, roundi(x * Parking.max_places(b))), Parking.max_places(b)])
				_note("Место стоит $%s. Места и этажи можно докупить в любой день." % Life.fmt(Parking.PLACE_PRICE))
			else:
				_head("Расширение")
				_buy("Ещё один этаж вниз", "Сейчас этажей: %d из %d возможных" % [int(b["floors"]), Parking.FLOORS_MAX], Parking.floor_price(b, int(b["floors"])), func() -> String: return Parking.add_floor(id), "Этаж готов.", int(b["floors"]) < Parking.FLOORS_MAX)
				var left := Parking.max_places(b) - int(b["places"])
				for n: int in [5, 20, 100, left]:
					if n <= left and n > 0:
						_buy("Ещё %d мест" % n if n != left else "Все оставшиеся места: %d" % n, "", Parking.PLACE_PRICE * n, func() -> String: return Parking.buy_places(id, n), "Места готовы.")
		"pav":
			_choice("Павильон", Parking.ARCHS, b["arch"], func(v: String) -> void: _apply("arch", v))
			_choice("Въезд", Parking.GATES, b["gate"], func(v: String) -> void: _apply("gate", v), 2)
			_color("Цвет вывески и света", "accent", Parking.MARKS)
		"look":
			_color("Стены", "wall", Parking.WALLS)
			_color("Пол", "floor", Parking.FLOORS)
		"light":
			_color("Цвет света", "light", Parking.LIGHTS)
			_slide("Яркость", 0.4, 1.8, 0.1, float(b["look"]["power"]), func(x: float) -> void: _apply("power", x), func(x: float) -> String: return "%d %%" % roundi(x * 100.0))
			_choice("Лампы", Parking.LAMPS, b["look"]["lamps"], func(v: String) -> void: _apply("lamps", v), 1)
			_choice("Потолок", Parking.CEILS, b["look"]["ceil"], func(v: String) -> void: _apply("ceil", v))
		"marks":
			_color("Цвет разметки", "mark", Parking.MARKS)
			_choice("Номера мест", [[true, "Есть"], [false, "Нет"]], b["look"]["numbers"], func(v: bool) -> void: _apply("numbers", v))
			_choice("Украшения", Parking.DECORS, b["look"]["decor"], func(v: String) -> void: _apply("decor", v))
		"rooms":
			for r2: String in Parking.EXTRA_ORDER:
				var q: Array = Parking.EXTRAS[r2]
				_buy(String(q[0]) + (" ✓" if Parking.has(b, r2) else ""), String(q[2]), 0 if Parking.has(b, r2) else int(q[1]), func() -> String: return Parking.add_extra(id, r2), "Готово!", not Parking.has(b, r2))
	if p in ["look", "light", "marks"] and view == "out":
		look_from.call_deferred("in")
	elif p == "pav" and view == "in":
		look_from.call_deferred("out")

# ------------------------------------------------------------------ enterprises (Firm)
func _firm(p: String) -> void:
	match p:
		"parts": _firm_parts()
		"slots": _firm_slots()
		"look":
			_color("Стены", "wall", Firm.LOOKS["wall"])
			_color("Второй цвет", "accent", Firm.LOOKS["accent"])
			_color("Свет", "light", Firm.LOOKS["light"])

func _firm_parts() -> void:
	_note("Сначала выберите, с чего начать: остальное можно пристроить потом." if fresh else "Каждая часть сразу видна на модели и в городе.")
	for q: String in Firm.PARTS[kind]:
		var part := q
		var r: Array = Firm.PARTS[kind][part]
		var have := Firm.part(b, part)
		_head("%s%s" % [r[0], " × %d" % have if have > 0 and int(r[2]) > 1 else (" ✓" if have > 0 else "")])
		_note(String(r[7]))
		var h := HBoxContainer.new()
		_list.add_child(h)
		var plus := UIStyle.button("+ $%s" % Life.fmt(int(r[1])), func() -> void: _firm_add(part, 1), 16)
		var minus := UIStyle.button("Убрать", func() -> void: _firm_add(part, -1), 16)
		plus.disabled = have >= int(r[2]) or kind == "hotel" and part in ["std", "lux", "suite"] and Firm.floors(b) >= Firm.max_floors(id) or kind == "park" and part != "coaster" and not "" in (b["slots"] as Array)
		minus.disabled = have <= 0
		for bt: Button in [plus, minus]:
			bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(bt)

func _firm_add(part: String, by: int) -> void:
	if not fresh:
		var e := Firm.add(id, part) if by > 0 else Firm.remove(id, part)
		tell(e, "Построено: %s" % Firm.PARTS[kind][part][0] if by > 0 else "Убрано.")
	else:
		var have := Firm.part(b, part)
		if by < 0 and (part in ["flat", "office"] and Firm.part(b, "flat") + Firm.part(b, "office") <= 1 or part in ["std", "lux", "suite"] and Firm.floors(b) <= 1 or part in ["hall", "villa"] and have <= 1):
			tell("Последнее убрать нельзя.")
			return
		b["parts"][part] = have + by
		if kind == "park" and part != "coaster":
			var sl: Array = b["slots"]
			sl[sl.find("" if by > 0 else part)] = part if by > 0 else ""
		b["staff"] = Firm.need(b)
	_changed()
	_go(page)

## where each ride stands: two clicks change places
func _firm_slots() -> void:
	_note("Нажмите на площадку, потом на другую: аттракционы поменяются местами. Нижний ряд — у входа.")
	var g := GridContainer.new()
	g.columns = 3
	_list.add_child(g)
	for i in 6:
		var s := String((b["slots"] as Array)[i])
		var k := i
		var bt := UIStyle.button(("▸ " if _slot == i else "") + (String(Firm.PARTS["park"][s][0]) if s != "" else "сквер"), func() -> void:
			if _slot < 0:
				_slot = k
			else:
				if _slot != k:
					if fresh:
						var t: Variant = b["slots"][_slot]
						b["slots"][_slot] = b["slots"][k]
						b["slots"][k] = t
					else:
						Firm.swap(id, _slot, k)
					_changed()
				_slot = -1
			_go(page), 14)
		bt.custom_minimum_size = Vector2(112, 92)
		bt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		g.add_child(bt)

func _name_page() -> void:
	_head("Название")
	var e := LineEdit.new()
	e.text = String(b["name"])
	e.max_length = 24
	_list.add_child(e)
	var put := func() -> void:
		if fresh:
			var t := e.text.strip_edges()
			if t.length() < 2:
				tell("Слишком короткое название.")
				return
			b["name"] = t
			tell("", "Название изменено.")
		else:
			var err := ""
			match kind:
				"dealer": err = Dealers.rename(id, e.text)
				"factory": err = Factory.rename(id, e.text)
				"parking": err = Parking.rename(id, e.text)
				_: err = Firm.rename(id, e.text)
			tell(err, "Название изменено.")
		_changed()
	e.text_submitted.connect(func(_t: String) -> void: put.call())
	_list.add_child(UIStyle.button("Сохранить название", put, 16))
	if fresh:
		return
	_head("Продажа")
	_note("За участок вместе со зданием дадут $%s." % Life.fmt(Land.value(id)))
	if not PrivateIsles.is_site(id):
		_ask("sell", "Продать участок со зданием", func() -> String: return Land.sell(id))
	_ask("demo", "Снести здание, землю оставить", func() -> String: return Land.demolish(id))

## asks once more before something is gone for good
func _ask(key: String, text: String, cb: Callable) -> void:
	var bt := UIStyle.button(text, func() -> void: pass, 16)
	bt.pressed.connect(func() -> void:
		if _sure != key:
			_sure = key
			bt.text = "Точно? Нажмите ещё раз"
			return
		var err := String(cb.call())
		if err != "":
			tell(err)
			return
		Audio.play("cash")
		close())
	_list.add_child(bt)
