class_name PhotoMode
extends CanvasLayer
## The camera of the phone: one looks through it, zooms, turns it round for a picture of oneself, takes pictures. They are
## kept as files in the folder "photos" beside the saves and are to be seen in the app «Камера».

const MOST := 60
var world: GameWorld
var cam: Camera3D
var selfie := false
var _yaw := 0.0
var _pitch := 0.0
var _fov := 62.0
var _ui: Control
var _hint: Label
var _flash: ColorRect
var _busy := false
var _over := false

static func dir() -> String:
	return Settings.base_dir + "photos/"

static func list() -> Array:
	if not Game.life.has("photos"):
		Game.life["photos"] = []
	return Game.life["photos"]

## may one take the camera out now?
static func can(w: GameWorld) -> String:
	var pl := w.player
	if pl.dead or w.respawning or pl.vehicle != null or pl.ride != null or w.interactions.busy() or pl.cutscene:
		return "Сейчас нельзя: остановитесь и встаньте на ноги."
	return ""

static func open(w: GameWorld) -> PhotoMode:
	w.hud.close_all()
	var p := PhotoMode.new()
	p.world = w
	w.add_child(p)
	return p

func _ready() -> void:
	layer = 60
	var pl := world.player
	_yaw = pl.yaw
	_pitch = clampf(pl.pitch, -0.6, 0.6)
	cam = Camera3D.new()
	cam.set_meta("world", true)
	cam.fov = _fov
	world.add_child(cam)
	cam.make_current()
	pl.input_enabled = false
	world.hud.visible = false
	Touch.capture()
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_frame)
	add_child(_ui)
	_hint = UIStyle.label("", 18, Color.WHITE)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -64
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.add_child(_hint)
	_hint.text = "" if Device.mobile() else "ЛКМ — снять   •   колесо — ближе и дальше   •   C — селфи   •   Esc — убрать камеру"
	if Device.mobile():
		_hint.text = "Два пальца — ближе и дальше"
		_hint.offset_top = -30
		var bar := VBoxContainer.new()
		bar.theme = UIStyle.theme()
		bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
		bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		bar.grow_vertical = Control.GROW_DIRECTION_BOTH
		bar.add_theme_constant_override("separation", 14)
		_ui.add_child(bar)
		for q: Array in [["Снять", snap], ["Селфи", func() -> void: selfie = not selfie], ["Закрыть", close]]:
			var b := UIStyle.button(String(q[0]), q[1], 24)
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.custom_minimum_size = Vector2(150, 64)
			b.focus_mode = Control.FOCUS_NONE
			bar.add_child(b)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_place()

func _frame() -> void:
	var s := _ui.size
	var r := Rect2(s * 0.08, s * 0.84)
	var c := Color(1, 1, 1, 0.85)
	for k in 4:
		var p := Vector2(r.position.x if k % 2 == 0 else r.end.x, r.position.y if k < 2 else r.end.y)
		var d := Vector2(1.0 if k % 2 == 0 else -1.0, 1.0 if k < 2 else -1.0) * 46.0
		_ui.draw_line(p, p + Vector2(d.x, 0), c, 3.0)
		_ui.draw_line(p, p + Vector2(0, d.y), c, 3.0)
	for t in [1.0 / 3.0, 2.0 / 3.0]:
		_ui.draw_line(Vector2(s.x * t, r.position.y), Vector2(s.x * t, r.end.y), Color(1, 1, 1, 0.16), 1.0)
		_ui.draw_line(Vector2(r.position.x, s.y * t), Vector2(r.end.x, s.y * t), Color(1, 1, 1, 0.16), 1.0)

func _place() -> void:
	var pl := world.player
	var head := pl.global_position + Vector3(0, 1.62, 0)
	var b := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch)
	if selfie:
		# an arm's length away, looking back; a wall behind does not let the camera through
		var to := head - b.z * 1.5
		var q := PhysicsRayQueryParameters3D.create(head, to, Layers.WORLD)
		q.exclude = [pl.get_rid()]
		var h := world.get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty():
			to = head.lerp(h["position"], 0.85)
		cam.global_position = to + Vector3(0, 0.1, 0)
		if cam.global_position.distance_to(head) > 0.1:
			cam.look_at(head)
		pl.rotation.y = _yaw
	else:
		cam.global_transform = Transform3D(b, head - b.z * 0.35)
	pl.yaw = _yaw
	cam.fov = _fov

func _process(_d: float) -> void:
	if _over:
		return
	var pl := world.player
	if pl.dead or world.respawning or pl.vehicle != null or pl.input_enabled:
		close()
		return
	_place()

func _input(e: InputEvent) -> void:
	if _over:
		return
	var done := true
	if e.device == InputEvent.DEVICE_ID_EMULATION and e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventScreenDrag:
		return           # (a finger: the buttons on the screen take the picture)
	if e is InputEventMouseMotion:
		var s := float(Settings.g("mouse_sens")) * 0.01 * _fov / 62.0
		_yaw -= (e as InputEventMouseMotion).relative.x * s
		_pitch = clampf(_pitch - (e as InputEventMouseMotion).relative.y * s * (-1.0 if Settings.g("invert_y") else 1.0), -1.3, 1.3)
	elif e is InputEventMouseButton and e.is_pressed():
		match (e as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: snap()
			MOUSE_BUTTON_RIGHT: close()
			MOUSE_BUTTON_WHEEL_UP: _fov = maxf(_fov - 5.0, 14.0)
			MOUSE_BUTTON_WHEEL_DOWN: _fov = minf(_fov + 5.0, 85.0)
	elif e.is_action_pressed("pause") or e.is_action_pressed("phone"):
		close()
	elif e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):
		snap()
	elif e is InputEventKey and e.is_pressed() and (e as InputEventKey).physical_keycode == KEY_C:
		selfie = not selfie
	elif not (e is InputEventMouseButton or e is InputEventKey or e is InputEventJoypadButton):
		done = false
	if done:
		get_viewport().set_input_as_handled()

func snap() -> void:
	if _busy or _over:
		return
	_busy = true
	_ui.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	if _over:
		return
	var img := get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else Image.create(64, 36, false, Image.FORMAT_RGB8)
	_ui.visible = true
	Audio.play("ui_click", -2.0)
	_flash.color.a = 0.8
	create_tween().tween_property(_flash, "color:a", 0.0, 0.35)
	if img != null and not img.is_empty():
		if img.get_width() > 1280:
			img.resize(1280, int(1280.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
		img.convert(Image.FORMAT_RGB8)
		_hint.text = "Снимок сохранён: %d" % (list().size() + 1) if _keep(img) else "Не удалось сохранить снимок"
	_busy = false

func _keep(img: Image) -> bool:
	DirAccess.make_dir_recursive_absolute(dir())
	var f := "mirado_%d_%03d.jpg" % [int(Time.get_unix_time_from_system()), randi() % 1000]
	if img.save_jpg(dir() + f, 0.88) != OK:
		return false
	var p := world.map_pos()
	list().push_front({"f": f, "d": Game.day, "h": Game.time_hours, "p": String(WorldGen.DISTRICT_NAMES[WorldGen.district_at(p.x, p.z)])})
	if list().size() > MOST:
		list().resize(MOST)
	Progress.count("photos")
	# a sight that has not been photographed yet: a magazine pays for it
	var q := Vector2(p.x, p.z)
	for r: String in Regions.ORDER:
		for i in (Regions.PLACES[r] as Array).size():
			var pl: Array = Regions.PLACES[r][i]
			var key := "%s%d" % [r, i]
			if q.distance_to(pl[1]) < float(pl[2]) * 1.5 and not selfie and not key in shot():
				shot().append(key)
				Bank.credit(1500, "Журнал «Мирадо»: снимок")
				Progress.count("sights_shot")
				Progress.add_xp(30, "explore")
				_hint.text = "Журнал купил снимок «%s»: +$1 500" % Lang.t(String(pl[0]))
	return true

static func shot() -> Array:
	if not Game.life.has("sights"):
		Game.life["sights"] = []
	return Game.life["sights"]

func close() -> void:
	if _over:
		return
	_over = true
	var pl := world.player
	world.hud.visible = true
	if is_instance_valid(cam):
		cam.queue_free()
	if is_instance_valid(pl):
		pl.camera.make_current()
		if not pl.dead and not world.respawning and not world.hud.menu_open():
			pl.input_enabled = true
			Touch.capture()
	queue_free()
