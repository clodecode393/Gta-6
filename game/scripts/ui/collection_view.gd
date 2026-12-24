class_name CollectionView
extends Control
## Walk through a collection without walking: one car after the other on a turntable, with its papers; from here
## straight to the car in the car park.

var world: GameWorld
var list: Array = []
var at := 0
var _vp: SubViewport
var _turn: Node3D
var _car: Node3D
var _cam: Camera3D
var _yaw := 0.7
var _pitch := 0.2
var _dist := 7.0
var _spin := true
var _title: Label
var _info: Label
var _go_b: Button

static func open(w: GameWorld, cars: Array, start := 0) -> CollectionView:
	w.hud.close_menu()
	var o := w.hud._open_overlay(true)
	var s := CollectionView.new()
	s.world = w
	s.list = cars.duplicate()
	s.at = clampi(start, 0, maxi(cars.size() - 1, 0))
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(s)
	return s

func _enter_tree() -> void:
	add_to_group("wide")       # (a phone lies down for it, see UIFit)

func _ready() -> void:
	theme = UIStyle.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var box := SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.gui_input.connect(_orbit)
	add_child(box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(_vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.07, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.95)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	_vp.add_child(we)
	for l in [[Vector3(-50, -35, 0), 1.25], [Vector3(-25, 140, 0), 0.6]]:
		var dl := DirectionalLight3D.new()
		dl.rotation_degrees = l[0]
		dl.light_energy = l[1]
		_vp.add_child(dl)
	var mb := MeshBuilder.new()
	mb.col = Color(0.16, 0.165, 0.2)
	mb.add_cylinder(Vector3(0, -0.12, 0), Vector3.ZERO, 3.9, 3.8, 48, true)
	mb.col = Color(1.0, 0.7, 0.15)
	mb.add_cylinder(Vector3(0, -0.13, 0), Vector3(0, -0.06, 0), 3.96, 3.96, 48, false)
	var fl := MeshInstance3D.new()
	fl.mesh = mb.commit(null, Mats.get_mat("vcolor"))
	_vp.add_child(fl)
	_turn = Node3D.new()
	_vp.add_child(_turn)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_vp.add_child(_cam)
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -150
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	bar.add_child(h)
	h.add_child(UIStyle.button("◀", func() -> void: step(-1), 28))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	_title = UIStyle.label("", 28, Color.WHITE, true)
	v.add_child(_title)
	_info = UIStyle.label("", 17, Color(0.82, 0.85, 0.92))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_info)
	h.add_child(UIStyle.button("▶", func() -> void: step(1), 28))
	var r := VBoxContainer.new()
	h.add_child(r)
	_go_b = UIStyle.button("Перейти к машине", go_there, 18)
	r.add_child(_go_b)
	r.add_child(UIStyle.button("Закрыть", close, 18))
	step(0)

func step(n: int) -> void:
	if is_instance_valid(_car):
		_car.queue_free()
	if list.is_empty():
		_title.text = "Здесь пока нет машин"
		_go_b.disabled = true
		return
	at = posmod(at + n, list.size())
	var rec: Dictionary = list[at]
	var sp := VehicleCatalog.spec(String(rec["model"]))
	_car = EmpireWorld.car_node(rec)
	_turn.add_child(_car)
	var len_ := (VehicleCatalog.build(String(rec["model"]))["size"] as Vector3).z
	_dist = clampf(len_ * 1.55, 5.0, 16.0)
	_title.text = "%d/%d  %s" % [at + 1, list.size(), CarMarket.title(rec)]
	var pid := Parking.of_pid(String(rec.get("garage", "")))
	var b := Parking.st(pid)
	_info.text = "%s • номер %s • пробег %d км • стоит $%s\n%d км/ч • %d л.с. • %s" % [("%d год" % int(rec["year"])) if int(rec.get("year", 0)) > 0 else "новая", rec.get("plate", "нет"), int(CarMarket.km_of(rec)), Life.fmt(CarMarket.value(rec)), int(sp.get("top", 0)), int(sp.get("hp", 0)),
		Parking.place_text(b, int(rec["place"])) if not b.is_empty() else CarMarket.place_name(String(rec.get("garage", "")))]
	_go_b.disabled = b.is_empty()

func go_there() -> void:
	var rec: Dictionary = list[at]
	var id := Parking.of_pid(String(rec.get("garage", "")))
	close()
	if world.player.vehicle != null:
		world.hud.notify("Сначала выйдите из машины.", 3.0)
	else:
		world.empire.garage.go_to_car(id, rec)

func close() -> void:
	world.hud._close_overlay()

func _process(delta: float) -> void:
	if _spin:
		_yaw += delta * 0.3
	var o := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch)) * _dist
	_cam.position = Vector3(0, 0.4, 0) + o
	_cam.look_at(Vector3(0, 0.1, 0))

func _orbit(e: InputEvent) -> void:
	if e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask != 0:
		_spin = false
		_yaw -= (e as InputEventMouseMotion).relative.x * 0.008
		_pitch = clampf(_pitch + (e as InputEventMouseMotion).relative.y * 0.006, -0.02, 1.35)
	elif e is InputEventMouseButton and e.is_pressed():
		var k := (e as InputEventMouseButton).button_index
		if k == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(_dist - 0.5, 3.0)
		elif k == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(_dist + 0.5, 18.0)

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif e.is_action_pressed("ui_left") or e.is_action_pressed("move_left"):
		get_viewport().set_input_as_handled()
		step(-1)
	elif e.is_action_pressed("ui_right") or e.is_action_pressed("move_right"):
		get_viewport().set_input_as_handled()
		step(1)
